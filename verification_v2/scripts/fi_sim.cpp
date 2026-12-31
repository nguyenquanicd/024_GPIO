// fi_sim.cpp - bit-parallel fault simulation of a gate netlist (dv_spec 6.5).  Built and run by run_fi.py.
//   fi_sim <netlist.txt> <file.vcd> <faults.txt> <result.csv> <part> <parts>
// Lane 0 of each 64-bit word is the fault-free design, lanes 1 to 63 carry one fault each.  The port
// activity of an Icarus VCD drives the inputs: at each time the clocks first, then the other inputs, so
// an input that changes with a clock edge is sampled with its old value.  Unknown bits are driven 0.
// A pad follows the level that a faulty design drives, as in the testbench; a pad that is not driven keeps
// the recorded level.  Without this the loopback check would report every wrong pad level, which it cannot
// do on a chip when the expected level is wrong as well.  All other inputs do not react to a fault.
#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <map>
#include <string>
#include <unordered_map>
#include <vector>
typedef uint64_t W;
struct Gate { int op, a, b, s, y; };          // 0 NOT, 1 AND, 2 OR, 3 XOR, 4 MUX (s ? b : a), 5 BUF
struct Flop { int d, q, r, rv, clk; };        // r < 0: no reset, rv: reset value, clk: 0 APB, 1 AON
struct Fault { int id, kind, net, pos; uint64_t t; };   // kind 0/1 stuck-at, 2 flip; pos: gate index or -1-flop
struct Bit { int net; char val; };
static std::vector<Gate> g; static std::vector<Flop> ff; static std::vector<W> v;
static std::map<std::string, std::vector<int>> in, out;
static std::vector<int> det;                  // nets of the detector status bits

int main(int ac, char** av) {
  if (ac != 7) return 2;
  std::ifstream n(av[1]); std::string k; int nets = 0;
  while (n >> k) {
    if (k == "NETS") { n >> nets; }
    else if (k == "G") { Gate x; n >> x.op >> x.a >> x.b >> x.s >> x.y; g.push_back(x); }
    else if (k == "F") { Flop x; n >> x.d >> x.q >> x.r >> x.rv >> x.clk; ff.push_back(x); }
    else if (k == "I" || k == "O") { std::string nm; int w; n >> nm >> w; auto& p = (k == "I" ? in : out)[nm]; p.resize(w); for (int& b : p) n >> b; }
    else if (k == "D") { int w; n >> w; det.resize(w); for (int& b : det) n >> b; }
    else { std::cerr << "netlist: " << k << "\n"; return 2; }
  }
  // ---- stimulus: one record per VCD time ----
  struct Rec { uint64_t t; std::vector<std::pair<int, char>> clk, dat, chk; };
  std::vector<Rec> rec;
  {
    std::ifstream f(av[2]); std::string tok; int depth = 0, dut = 0;
    struct P { std::vector<int>* nets; int kind; }; std::unordered_map<std::string, std::vector<P>> ids;
    size_t seen = 0;
    while (f >> tok && tok != "$enddefinitions") {
      if (tok == "$scope") { std::string a, b; f >> a >> b; ++depth; if (b == "dut" && !dut) dut = depth; }
      else if (tok == "$upscope") { if (depth == dut) dut = -1; --depth; }
      else if (tok == "$var") {
        std::string a, w, id, nm; f >> a >> w >> id >> nm;
        if (dut > 0 && depth == dut) {
          auto i = in.find(nm); auto o = out.find(nm);
          if (i != in.end()) { ids[id].push_back({&i->second, nm.rfind("i_clk_", 0) == 0 ? 0 : 1}); ++seen; }
          else if (o != out.end()) { ids[id].push_back({&o->second, 2}); ++seen; }
        }
      }
    }
    if (seen != in.size() + out.size()) { std::cerr << "ports in the VCD: " << seen << " of " << in.size() + out.size() << "\n"; return 2; }
    rec.push_back({});
    while (f >> tok) {
      if (tok[0] == '#') { uint64_t t = std::stoull(tok.substr(1)); if (t != rec.back().t) { rec.push_back({}); rec.back().t = t; } continue; }
      if (tok[0] == '$') continue;
      std::string val, id;
      if (tok[0] == 'b' || tok[0] == 'B') { val = tok.substr(1); f >> id; }
      else if (tok[0] == 'r' || tok[0] == 'R') { f >> id; continue; }
      else { val = tok.substr(0, 1); id = tok.substr(1); }
      auto it = ids.find(id); if (it == ids.end()) continue;
      for (auto& p : it->second) for (size_t b = 0; b < p.nets->size(); ++b) {
        char c = b < val.size() ? val[val.size() - 1 - b] : (val[0] == 'x' || val[0] == 'z' ? val[0] : '0');
        auto& l = p.kind == 0 ? rec.back().clk : p.kind == 1 ? rec.back().dat : rec.back().chk;
        l.push_back({(*p.nets)[b], c});
      }
    }
  }
  const uint64_t tend = rec.back().t;
  std::vector<Fault> all; { std::ifstream f(av[3]); Fault x; double fr; while (f >> x.id >> x.kind >> x.net >> x.pos >> fr) { x.t = uint64_t(fr * tend); all.push_back(x); } }
  std::ofstream r(av[4]);
  const int part = atoi(av[5]), parts = atoi(av[6]);
  auto net1 = [&](const char* s) { return out.at(s)[0]; };
  auto i1 = [&](const char* s) { return in.at(s)[0]; };
  const int alm_p = net1("o_safety_alarm_p"), alm_n = net1("o_safety_alarm_n");
  const int psel = i1("i_apb_psel"), pen = i1("i_apb_penable"), pwr = i1("i_apb_pwrite"), rdy = net1("o_apb_pready");
  const int rn_apb = i1("i_rst_n_apb"), rn_aon = i1("i_rst_n_aon");
  const int ck[2] = {i1("i_clk_apb"), i1("i_clk_aon")};
  enum { C_PAD, C_ALT, C_INT, C_DMA, C_BUS, C_N };
  std::vector<int> cls[C_N];
  for (auto& o : out) {
    int c = o.first.rfind("o_pad_", 0) == 0 ? C_PAD : o.first.rfind("o_alt", 0) == 0 ? C_ALT : o.first.rfind("o_dma", 0) == 0 ? C_DMA
          : o.first.rfind("o_apb", 0) == 0 ? C_BUS : o.first.rfind("o_safety", 0) == 0 ? -1 : C_INT;
    if (c >= 0) for (int b : o.second) if (b != rdy) cls[c].push_back(b);
  }
  const char* cn[] = {"pad", "alt", "int", "dma", "bus"};
  uint64_t cmp = 0, bad = 0;
  for (size_t base = 63 * part; base < all.size() || (all.empty() && base == 0); base += 63 * size_t(parts)) {
    std::vector<Fault> fl(all.begin() + base, all.begin() + std::min(all.size(), base + 63));
    std::map<int, std::pair<W, W>> gm;          // gate position -> stuck at 0 / 1 masks
    std::map<int, std::pair<W, W>> fm;          // flop index -> masks
    v.assign(nets, 0); v[1] = ~W(0);            // net 0 = constant 0, net 1 = constant 1
    std::vector<W> nx(ff.size()); std::vector<char> st(ff.size(), 0);
    W live = 0; std::vector<char> on(fl.size(), 0);
    std::vector<uint64_t> t_fail(64, 0), t_det(64, 0), t_bus(64, 0); std::vector<int> c_fail(64, -1); std::vector<uint64_t> t_wrong(64, 0), t_last(64, 0); std::vector<int> n_acc(64, 0); std::vector<std::string> o_fail(64); W wrong = 0; uint64_t t_prev = 0; std::vector<uint32_t> d_first(64, 0), d_all(64, 0);
    auto comb = [&]() {
      size_t i = 0; auto it = gm.begin();
      for (;;) {
        size_t e = it == gm.end() ? g.size() : size_t(it->first) + 1;
        for (; i < e; ++i) {
          const Gate& x = g[i]; W y;
          switch (x.op) { case 0: y = ~v[x.a]; break; case 1: y = v[x.a] & v[x.b]; break; case 2: y = v[x.a] | v[x.b]; break;
            case 3: y = v[x.a] ^ v[x.b]; break; case 4: y = (v[x.s] & v[x.b]) | (~v[x.s] & v[x.a]); break; default: y = v[x.a]; }
          v[x.y] = y;
        }
        if (it == gm.end()) break;
        W& y = v[g[it->first].y]; y = (y & ~it->second.first) | it->second.second; ++it;
      }
    };
    auto settle0 = [&]() {
      for (int k = 0; k < 12; ++k) {
        comb();
        bool ch = false;                        // asynchronous resets, then the stuck flops
        for (size_t i = 0; i < ff.size(); ++i) {
          const Flop& f = ff[i]; W q = v[f.q];
          if (f.r >= 0) q = (q & v[f.r]) | (f.rv ? ~v[f.r] : 0);
          if (st[i]) { auto& m = fm[int(i)]; q = (q & ~m.first) | m.second; }
          if (q != v[f.q]) { v[f.q] = q; ch = true; }
        }
        if (!ch) return;
      }
      std::cerr << "the netlist does not settle\n"; std::exit(3);
    };
    const std::vector<int> &pin = in.at("i_pad_in"), &pout = out.at("o_pad_out"), &poe = out.at("o_pad_oe");
    std::vector<W> prec(pin.size(), 0);         // recorded pad levels
    auto settle = [&]() {
      for (int k = 0; k < 8; ++k) {
        settle0();
        bool ch = false;
        for (size_t b = 0; b < pin.size(); ++b) {
          const W o = v[pout[b]], oe = v[poe[b]], rr = prec[b];
          // the fault-free design drives another level: the pad still changes or the test forces it
          const W nv = (oe & 1) && ((o ^ rr) & 1) ? rr : (oe & o) | (~oe & rr);
          if (nv != v[pin[b]]) { v[pin[b]] = nv; ch = true; }
        }
        if (!ch) return;
      }
      std::cerr << "the pads do not settle\n"; std::exit(3);
    };
    settle();
    for (auto& e : rec) {
      bool any = false;
      if (!e.clk.empty()) {
        int pos = 0;
        for (auto& c : e.clk) { W nv = c.second == '1' ? ~W(0) : 0; if (nv && !v[c.first]) pos |= c.first == ck[0] ? 1 : 2; v[c.first] = nv; }
        if (pos) {
          for (size_t i = 0; i < ff.size(); ++i) if (pos >> ff[i].clk & 1) nx[i] = v[ff[i].d];
          for (size_t i = 0; i < ff.size(); ++i) if (pos >> ff[i].clk & 1) { const Flop& f = ff[i]; v[f.q] = f.r < 0 ? nx[i] : (nx[i] & v[f.r]) | (f.rv ? ~v[f.r] : 0); }
          settle(); any = true;
        }
      }
      if (!e.dat.empty()) { for (auto& c : e.dat) {
          const W nv = c.second == '1' ? ~W(0) : 0; bool pad = false;
          for (size_t b = 0; b < pin.size(); ++b) if (pin[b] == c.first) { prec[b] = nv; pad = true; }
          if (!pad) v[c.first] = nv;
        }
        settle(); any = true;
      }
      bool inj = false;
      for (size_t i = 0; i < fl.size(); ++i) if (!on[i] && e.t >= fl[i].t) {
        W m = W(1) << (i + 1); on[i] = 1; live |= m; inj = true;
        if (fl[i].kind == 2) v[ff[-1 - fl[i].pos].q] ^= m;
        else { if (fl[i].pos < 0) st[-1 - fl[i].pos] = 1; auto& x = fl[i].pos >= 0 ? gm[fl[i].pos] : fm[-1 - fl[i].pos]; (fl[i].kind ? x.second : x.first) |= m; }
      }
      if (inj) { settle(); any = true; }
      for (auto& c : e.chk) if (base == 0 && e.t > 0 && (c.second == '0' || c.second == '1')) { ++cmp; if ((v[c.first] & 1) != W(c.second - '0')) { if (bad++ < 5) std::cout << "MISMATCH net " << c.first << " t " << e.t << "\n"; } }
      if (!any || !live) continue;
      auto diff = [&](int x) { return (v[x] ^ (0 - (v[x] & 1))) & live; };
      W al = diff(alm_p) | diff(alm_n);
      for (W m = al; m; m &= m - 1) { int l = __builtin_ctzll(m); if (!t_det[l]) t_det[l] = e.t; }
      for (size_t b = 0; b < det.size(); ++b) for (W m = v[det[b]] & live; m; m &= m - 1) { int l = __builtin_ctzll(m); if (!d_all[l]) d_first[l] |= 1u << b; d_all[l] |= 1u << b; }
      if (!((v[rn_apb] & v[rn_aon]) & 1)) continue;
      // name of the first wrong output bit, time with a wrong output outside the bus, wrong bus accesses
      auto first = [&](int l, int c) {
        for (auto& o : out) for (size_t b = 0; b < o.second.size(); ++b) {
          const bool in_c = o.second[b] == rdy ? c == C_BUS : std::find(cls[c].begin(), cls[c].end(), o.second[b]) != cls[c].end();
          if (in_c && diff(o.second[b]) >> l & 1) { o_fail[l] = o.first + ":" + std::to_string(b); return; }
        }
      };
      for (W m = wrong; m; m &= m - 1) { int l = __builtin_ctzll(m); t_wrong[l] += e.t - t_prev; t_last[l] = e.t; }
      wrong = 0; t_prev = e.t;
      for (int c = 0; c < C_N; ++c) {
        if (c == C_BUS) {                          // the host samples the response when it ends an access
          if (!(v[psel] & v[pen] & 1)) continue;
          W d = diff(rdy);
          if (v[rdy] & 1) {
            W dd = 0; for (int b : cls[c]) { if (v[pwr] & 1) { bool rdat = false; for (int x : out.at("o_apb_prdata")) rdat |= x == b; for (int x : out.at("o_apb_prdatachk")) rdat |= x == b; if (rdat) continue; } dd |= diff(b); }
            d |= dd;
            // APB response parity seen by the host (SM-01, AOU of the host)
            W pe = ~(v[out.at("o_apb_preadychk")[0]] ^ v[rdy]) | ~(v[out.at("o_apb_pslverrchk")[0]] ^ v[net1("o_apb_pslverr")]);
            if (!(v[pwr] & 1)) for (int y = 0; y < 4; ++y) { W x = v[out.at("o_apb_prdatachk")[y]]; for (int b = 0; b < 8; ++b) x ^= v[out.at("o_apb_prdata")[8 * y + b]]; pe |= ~x; }
            for (W m = pe & live & ~W(1); m; m &= m - 1) { int l = __builtin_ctzll(m); if (!t_bus[l]) t_bus[l] = e.t; }
          }
          for (W m = d; m; m &= m - 1) { int l = __builtin_ctzll(m); ++n_acc[l]; t_last[l] = e.t; if (!t_fail[l]) { t_fail[l] = e.t; c_fail[l] = c; first(l, c); } }
        } else {
          W d = 0; for (int b : cls[c]) d |= diff(b);
          wrong |= d;
          for (W m = d; m; m &= m - 1) { int l = __builtin_ctzll(m); if (!t_fail[l]) { t_fail[l] = e.t; c_fail[l] = c; first(l, c); } }
        }
      }
    }
    for (size_t i = 0; i < fl.size(); ++i)
      r << fl[i].id << "," << fl[i].t << "," << t_fail[i + 1] << "," << (c_fail[i + 1] < 0 ? "" : cn[c_fail[i + 1]]) << "," << t_det[i + 1] << "," << t_bus[i + 1]
        << "," << d_first[i + 1] << "," << d_all[i + 1] << "," << o_fail[i + 1] << "," << t_wrong[i + 1] << "," << n_acc[i + 1] << "," << t_last[i + 1] << "\n";
    r.flush();
    if (base == 0 && part == 0) std::cout << "GOOD compared " << cmp << " mismatched " << bad << " end " << tend << " alarm " << ((v[alm_p] & 1) | (~v[alm_n] & 1)) << std::endl;
    if (all.empty()) break;
  }
  return 0;
}
