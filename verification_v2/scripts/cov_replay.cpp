// cov_replay.cpp - replays the DUT boundary of an Icarus VCD into the Verilator model of
// m_gpio_top and compares every output (dv_spec 6.3).  Built and run by run_cov.py.
//   cov_replay <file.vcd> <coverage.dat>
// At each VCD time the clocks are applied first and the other inputs second, so an input that
// changes with a clock edge is sampled with its old value, as in the event-driven simulation.
// Unknown input bits are driven 0; output bits that are unknown in the VCD are not compared.
#include "Vm_gpio_top.h"
#include "verilated.h"
#include "verilated_cov.h"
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
  int depth = 0, dut_depth = -1;
  while (f >> tok && tok != "$enddefinitions") {
    if (tok == "$scope") { std::string k; f >> k >> scope; ++depth; if (scope == "dut" && dut_depth < 0) dut_depth = depth; }
    else if (tok == "$upscope") { if (depth == dut_depth) dut_depth = 0; --depth; }
    else if (tok == "$var") {
      std::string k, w, id, nm; f >> k >> w >> id >> nm;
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
    auto it = ids.find(id);
    if (it != ids.end()) for (int i : it->second) { sigs[i].val = v; sigs[i].changed = true; }
  }
  step();
  top.final();
  ctx.coveragep()->write(argv[2]);
  std::cout << "REPLAY compared " << cmp << " mismatched " << bad << " end " << t << "\nPORTS";
  for (auto& n : bad_ports) std::cout << " " << n;
  std::cout << "\n";
  return 0;
}
