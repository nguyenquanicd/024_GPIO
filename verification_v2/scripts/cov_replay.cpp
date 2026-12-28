// cov_replay.cpp - replays the DUT boundary of an Icarus VCD into the Verilator model of
// m_gpio_top and compares every output (dv_spec 6.3).  Built and run by run_cov.py.
//   cov_replay <file.vcd> <coverage.dat>
// At each VCD time the clocks are applied first and the other inputs second, so an input that
// changes with a clock edge is sampled with its old value, as in the event-driven simulation.
// Unknown input bits are driven 0; output bits that are unknown in the VCD are not compared.
#include "Vm_gpio_top.h"
#include "verilated.h"
#include "verilated_cov.h"
#include "verilated_syms.h"
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <iostream>
#include <set>
#include <string>
#include <unordered_map>
#include <vector>

double sc_time_stamp() { return 0; }   // referenced by the Verilator runtime

struct Port { const char* name; bool in; int width; void* ptr; int bytes; };
struct Sig  { Port* p; std::string val; bool changed; };

static int bit_get(const Port* p, int b) {
  return (static_cast<const uint8_t*>(p->ptr)[b / 8] >> (b % 8)) & 1;   // little-endian host
}
static void drive(const Port* p, const std::string& v) {
  uint8_t* d = static_cast<uint8_t*>(p->ptr);
  std::memset(d, 0, p->bytes);
  for (int b = 0; b < p->width && b < (int)v.size(); ++b)
    if (v[v.size() - 1 - b] == '1') d[b / 8] |= uint8_t(1u << (b % 8));
}

// Flops loaded by tb/tb_deposit.svh, by dep_id: scope and variable of the model (cov_public.vlt)
struct Dep { const char* scope; const char* var; int width; };   // width 0: 32 bits per pin, -n: n bits per pin
static const std::unordered_map<int, Dep> dep_tab = {
  {1, {"u_core.u_csr", "reg_gpio_ecnt_cnt", 0}},        {2, {"u_core.u_csr", "reg_gpio_od_od", 32}},
  {3, {"u_core.u_csr", "reg_gpio_alt_sel0_p0", 2}},     {4, {"u_core.u_csr", "reg_gpio_alt_sel1_p16", 2}},
  {5, {"u_core.u_csr", "reg_gpio_safe_en_en", 32}},     {6, {"u_core.u_csr", "reg_gpio_safe_oe_oe", 32}},
  {7, {"u_core.u_csr", "reg_gpio_safe_val_val", 32}},   {8, {"u_core.u_csr", "reg_gpio_safe_ctrl_latch", 1}},
  {9, {"u_core.u_csr", "reg_gpio_oe_oe", 32}},
  {10, {"u_core.gen_cap.u_cap.u_hs_cap", "reg_fsm_hs_current_state", 2}},
  {11, {"u_core.u_ctrl.gen_dout.u_hs_dma", "reg_fsm_hs_current_state", 2}},
  {12, {"u_core.u_ctrl.gen_pdma[0].gen_ch.u_hs_dma", "reg_fsm_hs_current_state", 2}},
  {13, {"u_core.u_ctrl.gen_pdma[1].gen_ch.u_hs_dma", "reg_fsm_hs_current_state", 2}},
  {14, {"u_pad.gen_cchk", "reg_par", 8}},
  {15, {"u_core.u_ctrl.gen_lock", "reg_lock_oe", -1}},      {16, {"u_core.u_ctrl.gen_lock", "reg_lock_od", -1}},
  {17, {"u_core.u_ctrl.gen_lock", "reg_lock_alt", -2}},     {18, {"u_core.u_ctrl.gen_lock", "reg_lock_safe_en", -1}},
  {19, {"u_core.u_ctrl.gen_lock", "reg_lock_safe_oe", -1}}, {20, {"u_core.u_ctrl.gen_lock", "reg_lock_safe_val", -1}},
  {21, {"u_core.u_ctrl.gen_lock", "reg_lock_pin", -1}}};

static bool deposit(VerilatedContext& ctx, int id, const std::string& v, int pins) {
  Dep e;
  std::string alt;                                   // 32 to 63: pad selection field of one pin
  auto d = dep_tab.find(id);
  if (d != dep_tab.end()) e = d->second;
  else if (id >= 32 && id < 64) {
    alt = "reg_gpio_alt_sel" + std::to_string((id - 32) / 16) + "_p" + std::to_string(id - 32);
    e = {"u_core.u_csr", alt.c_str(), 2};
  }
  else { std::cerr << "unknown deposit " << id << "\n"; return false; }
  const VerilatedScope* sc = ctx.scopeFind((std::string("TOP.m_gpio_top.") + e.scope).c_str());
  VerilatedVar* var = sc ? sc->varFind(e.var) : nullptr;
  if (!var) { std::cerr << "deposit target not found: " << e.scope << "." << e.var << "\n"; return false; }
  int w = e.width > 0 ? e.width : e.width < 0 ? -e.width * pins : 32 * pins;
  Port p{"", true, w, var->datap(), w <= 8 ? 1 : w <= 16 ? 2 : w <= 32 ? 4 : w <= 64 ? 8 : (w + 31) / 32 * 4};
  drive(&p, v);
  return true;
}

int main(int argc, char** argv) {
  if (argc != 3) { std::cerr << "usage: cov_replay in.vcd out.dat\n"; return 2; }
  VerilatedContext ctx;
  Vm_gpio_top top{&ctx};
  std::vector<Port> ports = {
#include "ports.inc"
  };
  std::ifstream f(argv[1]);
  if (!f) { std::cerr << "cannot open " << argv[1] << "\n"; return 2; }
  std::unordered_map<std::string, std::vector<int>> ids;
  std::vector<Sig> sigs;
  std::string tok, scope;
  int depth = 0, dut_depth = -1, pins = 0;
  std::unordered_map<std::string, int> dep_ids;         // VCD code -> 0 toggle, 1 id, 2 value
  std::string dep_v[3] = {"0", "0", "0"};
  bool dep_ev = false;
  uint64_t ndep = 0;
  for (auto& p : ports) if (!std::strcmp(p.name, "i_pad_in")) pins = p.width;
  while (f >> tok && tok != "$enddefinitions") {
    if (tok == "$scope") { std::string k; f >> k >> scope; ++depth; if (scope == "dut" && dut_depth < 0) dut_depth = depth; }
    else if (tok == "$upscope") { if (depth == dut_depth) dut_depth = 0; --depth; }
    else if (tok == "$var") {
      std::string k, w, id, nm; f >> k >> w >> id >> nm;
      if (depth == 1 && nm.rfind("dep_", 0) == 0) dep_ids[id] = nm == "dep_tgl" ? 0 : nm == "dep_id" ? 1 : 2;
      if (dut_depth > 0 && depth == dut_depth)
        for (auto& p : ports) if (nm == p.name) {
          if (std::stoi(w) != p.width) { std::cerr << "width of " << nm << "\n"; return 2; }
          ids[id].push_back((int)sigs.size()); sigs.push_back({&p, "", false});
        }
    }
  }
  if (sigs.size() != ports.size()) { std::cerr << "ports found " << sigs.size() << " of " << ports.size() << "\n"; return 2; }
  // An asynchronous reset needs a falling edge in the model, also behind the reset synchronizers:
  // clock the model with the resets inactive, then clear the coverage of this warm-up.
  for (auto& p : ports) if (std::strstr(p.name, "rst_n")) drive(&p, "1");
  for (int k = 0; k < 16; ++k) {
    for (auto& p : ports) if (std::strstr(p.name, "i_clk_")) drive(&p, (k & 1) ? "0" : "1");
    top.eval();
  }
  ctx.coveragep()->zero();
  uint64_t t = 0, cmp = 0, bad = 0;
  std::set<std::string> bad_ports;
  auto step = [&]() {
    bool any = false;
    if (dep_ev) {
      dep_ev = false;
      if (t > 0) {
        if (!deposit(ctx, (int)std::stoul(dep_v[1], nullptr, 2), dep_v[2], pins)) std::exit(3);
        top.eval(); any = true; ++ndep;
      }
    }
    for (int clk = 1; clk >= 0; --clk) {
      bool ch = false;
      for (auto& s : sigs)
        if (s.changed && s.p->in && (std::strstr(s.p->name, "i_clk_") != nullptr) == (clk == 1)) { drive(s.p, s.val); ch = true; }
      if (ch) { top.eval(); any = true; }
    }
    for (auto& s : sigs) {
      if (!s.p->in && !s.val.empty() && (any || s.changed))
        for (int b = 0; b < s.p->width; ++b) {
          char c = b < (int)s.val.size() ? s.val[s.val.size() - 1 - b] : (s.val[0] == 'x' || s.val[0] == 'z' ? s.val[0] : '0');
          if (c != '0' && c != '1') continue;
          ++cmp;
          if (bit_get(s.p, b) != c - '0') {
            if (bad++ < 5) std::cout << "MISMATCH t=" << t << " " << s.p->name << "[" << b << "] vcd " << c << "\n";
            bad_ports.insert(s.p->name);
            break;
          }
        }
      s.changed = false;
    }
  };
  while (f >> tok) {
    if (tok[0] == '#') { step(); t = std::stoull(tok.substr(1)); ctx.time(t); continue; }
    if (tok[0] == '$') continue;
    std::string v, id;
    if (tok[0] == 'b' || tok[0] == 'B') { v = tok.substr(1); f >> id; }
    else if (tok[0] == 'r' || tok[0] == 'R') { f >> id; continue; }
    else { v = tok.substr(0, 1); id = tok.substr(1); }
    auto de = dep_ids.find(id);
    if (de != dep_ids.end()) { dep_ev |= de->second == 0 && t > 0 && v != dep_v[0]; dep_v[de->second] = v; }
    auto it = ids.find(id);
    if (it != ids.end()) for (int i : it->second) { sigs[i].val = v; sigs[i].changed = true; }
  }
  step();
  top.final();
  ctx.coveragep()->write(argv[2]);
  std::cout << "REPLAY compared " << cmp << " mismatched " << bad << " end " << t << " deposits " << ndep << "\nPORTS";
  for (auto& n : bad_ports) std::cout << " " << n;
  std::cout << "\n";
  return 0;
}
