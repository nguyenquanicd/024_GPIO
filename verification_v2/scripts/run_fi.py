#!/usr/bin/env python3
"""run_fi.py - fault injection campaign FI-01 to FI-07 (safety analysis chapter 10, dv_spec 6.8).

  run_fi.py --build-dir DIR [--gxx PATH] [--jobs N] [--num 380] [--cfgs CFG-ASILB,CFG-ASILD]
For each configuration:
  1. yosys (slang plugin) makes a gate netlist (NOT, AND, OR, XOR, MUX, flop) of m_gpio_top; every module
     is optimized on its own and flattened last, so no copy is merged with its main logic;
  2. Icarus runs t_sfty_load on the RTL and records the ports; the netlist must repeat every output;
  3. fi_sim.cpp injects stuck-at-0/1 (permanent) and flop bit flips (transient) at a random time in the
     first 60 % of the test, 63 faults per pass.
Faults are drawn per block with a probability proportional to the area of the cell (GE below), because
the failure rate follows the area.  Result of a fault:
  detected      an alarm line changed (o_safety_alarm_p/n), or the host sees a wrong APB response parity
  undetected    an output of the IP is wrong and nothing detected it until the end of the test
  no effect     no output is wrong and no alarm: the test did not use the faulty place, or it is redundant
Measured coverage = detected faults with a wrong output / faults with a wrong output (Wilson interval, 95 %).
first_wrong names the first wrong output bit; wrong_ns is the time with a wrong output outside the bus,
wrong_accesses the number of bus accesses with a wrong response, last_wrong_ps the last of both.
Outputs: logs/fault_injection.csv (one row per fault), logs/fault_injection_summary.csv."""
import argparse, concurrent.futures as cf, csv, json, math, pathlib, random, subprocess, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import run_tb as rt

GE = {"NOT": 0.67, "AND": 1.33, "OR": 1.33, "XOR": 2.67, "MUX": 2.33, "BUF": 1.0, "DFF": 6.0}
OPS = {"$_NOT_": 0, "$_AND_": 1, "$_OR_": 2, "$_XOR_": 3, "$_MUX_": 4, "$_BUF_": 5}
DET = ["dcls_apb", "dcls_aon", "rst_apb", "rst_aon", "sync_apb", "sync_aon", "mon_pad", "mon_alt", "safe_dup", "ochk", "cchk", "par"]
# FMEDA block of a cell by its path; the first match counts
BLOCKS = [("gen_sfty.gen_bus2.", "TOPL2"), ("gen_sfty.u_dont_touch_core_r.", "LSA"), ("gen_sfty.u_dont_touch_aon_r.", "LSN"),
          ("gen_sfty.u_dont_touch_rst", "RSTS2"), ("gen_sfty.u_dcls_core.", "LSAC"), ("gen_sfty.u_dcls_aon.", "LSNC"),
          ("gen_sfty.u_mon.", "PMON"), ("gen_sfty.u_alarm.", "ALM"), ("gen_sfty.", "ALM"), ("u_rst", "RSTS"), ("u_bus.", "TOPL"),
          ("u_core.u_csr.", "CSR"), ("u_core.gen_cap.", "CAP"), ("u_core.", "CTRLL"), ("u_aon.", "AONL"),
          ("u_pad.gen_safe2.", "SAFE2"), ("u_pad.u_sync", "PADS1"), ("u_pad.", "PADL"),
          ("u_sync_apb.gen_dual.", "CTRLS2"), ("u_sync_apb.", "CTRLS"), ("u_sync_lvl.gen_dual.", "AONS2"),
          ("gen_sync_wake.u_sync_wake.gen_dual.", "AONS2"), ("u_sync_lvl.", "AONS"), ("gen_sync_wake.", "AONS")]
# campaign: blocks, and the coverage that the FMEDA uses for the mechanism of these blocks
FI = {"FI-01": (("CSR", "CTRLL", "CAP"), "SM-07"), "FI-02": (("AONL",), "SM-08"), "FI-03": (("PADL",), "SM-09"),
      "FI-04": (("CTRLS", "AONS", "CTRLS2", "AONS2"), "SM-11"), "FI-05": (("TOPL",), "SM-12"),
      "FI-06": (("PADS1", "SAFE2"), "SM-13"), "FI-08": (("RSTS",), "SM-07"),
      "FI-09": (("LSA", "LSN", "LSAC", "LSNC", "TOPL2", "RSTS2", "PMON", "ALM"), "-")}


def sh(cmd, log, **kw):
    r = subprocess.run([str(c) for c in cmd], capture_output=True, text=True, **kw)
    log.write_text(" ".join(map(str, cmd))[:4000] + "\n" + r.stdout + r.stderr, encoding="utf-8")
    if r.returncode:
        raise SystemExit(f"FAILED {log}\n{(r.stdout + r.stderr)[-1200:]}")
    return r.stdout


def netlist(d, cfg):
    design, _ = rt.read_filelist(rt.RTL / "filelist.f")
    src = [p.as_posix() for p in sorted(rt.CELLS.glob("VLSIT_CELL_*.sv")) + design]
    par = " ".join(f"-G PARA_{k}={v}" for k, v in rt.CFGS[cfg].items())
    opt = "opt -nodffe -nosdff"
    (d / "net.ys").write_text(f"plugin -i slang\nread_slang --keep-hierarchy --top m_gpio_top {par} -D VLSIT_SYNTHESIS {' '.join(src)}\n"
        f"hierarchy -check -top m_gpio_top\nproc\n{opt}\nmemory_map\n{opt}\ntechmap\n{opt}\ndffunmap\nsimplemap\n"
        "abc -g AND,OR,XOR,MUX\nclean\nflatten\nclean\nwrite_json net.json\n", encoding="utf-8")
    js = d / "net.json"                              # made again only when a source changed
    if not js.exists() or js.stat().st_mtime < max(p.stat().st_mtime for p in map(pathlib.Path, src)):
        sh(["yosys", "-Q", "-T", "-s", "net.ys"], d / "net.log", cwd=d)
    m = json.loads((d / "net.json").read_text(encoding="utf-8"))["modules"]["m_gpio_top"]
    idx = {"0": 0, "1": 1, "x": 0, "z": 0}

    def net(b):
        return idx.setdefault(b, len(idx) - 2)
    ports, L = m["ports"], []
    clk = {ports["i_clk_apb"]["bits"][0]: 0, ports["i_clk_aon"]["bits"][0]: 1}
    ready = {"0", "1", "x", "z"} | {b for p in ports.values() if p["direction"] == "input" for b in p["bits"]}
    comb, flops = [], []
    second = {b for n, v in m["netnames"].items() if "gen_safe2" in n for b in v["bits"]}   # second safe path of u_pad
    for n, c in m["cells"].items():
        n = n.replace("$flatten", "").replace("\\", "").lstrip(".")
        if n.startswith("u_pad.") and c["connections"].get("Q", c["connections"].get("Y", [""]))[0] in second:
            n = n.replace("u_pad.", "u_pad.gen_safe2.", 1)
        k, t = {a: b[0] for a, b in c["connections"].items()}, c["type"]
        if t in OPS:
            comb.append([n, t, k])
        elif t in ("$_DFF_P_", "$_DFF_PN0_", "$_DFF_PN1_"):
            flops.append((n, t, k)); ready.add(k["Q"])
        elif t != "$scopeinfo":
            raise SystemExit(f"cell {n}: type {t}")
    order, use, need = [], {}, {}
    for i, (n, t, k) in enumerate(comb):
        w = {k[a] for a in ("A", "B", "S") if a in k and k[a] not in ready}
        need[i] = len(w)
        for b in w:
            use.setdefault(b, []).append(i)
    stack = [i for i in need if need[i] == 0]
    while stack:
        i = stack.pop(); order.append(i)
        for j in use.get(comb[i][2]["Y"], ()):
            need[j] -= 1
            if need[j] == 0:
                stack.append(j)
    if len(order) != len(comb):
        raise SystemExit(f"combinational loop: {len(comb) - len(order)} gates")
    cells = []                                       # name, GE, output net, position (gates >= 0, flops < 0)
    for pos, i in enumerate(order):
        n, t, k = comb[i]
        a = [net(k[x]) if x in k else 0 for x in "ABS"]
        L.append(f"G {OPS[t]} {a[0]} {a[1]} {a[2]} {net(k['Y'])}")
        cells.append((n, GE[t[2:-1]], net(k["Y"]), pos))
    for f, (n, t, k) in enumerate(flops):
        L.append(f"F {net(k['D'])} {net(k['Q'])} {net(k['R']) if 'R' in k else -1} {int(t == '$_DFF_PN1_')} {clk[k['C']]}")
        cells.append((n, GE["DFF"], net(k["Q"]), -1 - f))
    for n, p in ports.items():
        L.append(f"{'I' if p['direction'] == 'input' else 'O'} {n} {len(p['bits'])} " + " ".join(str(net(b)) for b in p["bits"]))
    sts = m["netnames"]["w_alarm_sts"]["bits"]
    L.append(f"D {len(sts)} " + " ".join(str(net(b)) for b in sts))
    (d / "net.txt").write_text(f"NETS {len(idx)}\n" + "\n".join(L) + "\n")
    return cells


def block(name):
    return next((b for p, b in BLOCKS if name.startswith(p)), "TOP")


def wilson(k, n):
    if not n:
        return 0.0, 1.0
    z, p = 1.96, k / n
    c, h = p + z * z / (2 * n), z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n))
    return (c - h) / (1 + z * z / n), (c + h) / (1 + z * z / n)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--build-dir", required=True); ap.add_argument("--gxx", default="g++")
    ap.add_argument("--jobs", type=int, default=4); ap.add_argument("--num", type=int, default=380, help="faults per block and type")
    ap.add_argument("--cfgs", default="CFG-ASILB,CFG-ASILD"); ap.add_argument("--seeds", default="1,2")
    ap.add_argument("--good-only", action="store_true", help="netlist against RTL, no fault")
    a = ap.parse_args()
    bd = pathlib.Path(a.build_dir).resolve(); bd.mkdir(parents=True, exist_ok=True); a.build_dir = str(bd); a.defines = None
    exe = bd / "fi_sim.exe"
    sh([a.gxx, "-std=c++17", "-O3", "-march=native", "-static", rt.VDIR / "scripts" / "fi_sim.cpp", "-o", exe], bd / "cc.log")
    rows, summ = [], []
    for cfg in a.cfgs.split(","):
        d = bd / cfg; d.mkdir(exist_ok=True)
        cells = netlist(d, cfg)
        by = {}
        for c in cells:
            by.setdefault(block(c[0]), []).append(c)
        print(cfg, "GE per block:", {b: round(sum(x[1] for x in l)) for b, l in sorted(by.items())}, flush=True)
        rng = random.Random(20261228)
        faults, meta = [], {}
        for b, l in sorted(by.items()):
            for typ in ("permanent", "transient"):
                pool = [c for c in l if typ == "permanent" or c[3] < 0]
                if not pool:
                    continue
                cand = [(c, s) for c in pool for s in ((0, 1) if typ == "permanent" else (2,))]
                num = min(a.num, len(cand) if typ == "permanent" else 8 * len(cand))
                pick = rng.choices(cand, weights=[c[1] for c, _ in cand], k=num)
                for c, s in pick:
                    i = len(faults)
                    faults.append((i, s, c[2], c[3], 0.08 + 0.52 * rng.random())); meta[i] = (b, typ, c[0], s)
        seeds = [int(x) for x in a.seeds.split(",")]
        vvp = rt.build(a, cfg, "synthesis")
        def trace(s):
            vcd = d / f"load{s}.vcd"
            o = sh(["vvp", "-n", rt.build_dir(a, cfg, "synthesis") / "sim.vvp", "+TEST=t_sfty_load", f"+SEED={s}",
                    f"+VCD={vcd.as_posix()}", "+VCD_SCOPE=port"], d / f"load{s}.log", cwd=str(rt.VDIR))
            if "RESULT: PASS" not in o:
                raise SystemExit(f"{cfg}: t_sfty_load seed {s} fails on the RTL")
            return vcd
        with cf.ThreadPoolExecutor(a.jobs) as ex:
            vcds = list(ex.map(trace, seeds))
            jobs = []
            for s, vcd in zip(seeds, vcds):
                fl = [] if a.good_only else [f for f in faults if f[0] % len(seeds) == seeds.index(s)]
                ff = d / f"faults{s}.txt"; ff.write_text("".join("%d %d %d %d %.6f\n" % f for f in fl))
                parts = 1 if a.good_only else a.jobs
                jobs += [(s, p, ex.submit(sh, [exe, d / "net.txt", vcd, ff, d / f"r{s}_{p}.csv", p, parts], d / f"fi{s}_{p}.log")) for p in range(parts)]
            for s, p, j in jobs:
                o = j.result()
                if p == 0:
                    print(cfg, "seed", s, o.strip().splitlines()[-1], flush=True)
                    if " mismatched 0 " not in o or not o.strip().endswith("alarm 0"):
                        raise SystemExit("the netlist does not repeat the RTL:\n" + o)
        for v in vcds:
            v.unlink()
        for s, p, _ in jobs:
            for x in csv.reader((d / f"r{s}_{p}.csv").open()):
                i, t, tf, c, td, tb, d1, da = int(x[0]), int(x[1]), int(x[2]), x[3], int(x[4]), int(x[5]), int(x[6]), int(x[7])
                b, typ, nm, kind = meta[i]
                tdet = min([y for y in (td, tb) if y], default=0)
                res = ("detected" if tdet else "undetected") if tf else ("alarm only" if td else "no effect")
                rows.append(dict(config=cfg, block=b, type=typ, fault=("stuck-at-0", "stuck-at-1", "bit flip")[kind], cell=nm, seed=s,
                                 t_inject_ps=t, t_output_wrong_ps=tf, output=c, t_alarm_ps=td, t_bus_parity_ps=tb,
                                 detectors=" ".join(n for k, n in enumerate(DET) if da >> k & 1), result=res,
                                 first_wrong=x[8], wrong_ns=round(int(x[9]) / 1000, 1), wrong_accesses=int(x[10]), last_wrong_ps=int(x[11]),
                                 latency_ns=round(max(0, tdet - tf) / 1000, 1) if tf and tdet else ""))
    if a.good_only:
        return 0
    rows.sort(key=lambda r: (r["config"], r["block"], r["type"], r["cell"], r["fault"], r["t_inject_ps"]))
    log = rt.VDIR / "logs"
    with (log / "fault_injection.csv").open("w", newline="", encoding="utf-8") as h:
        w = csv.DictWriter(h, rows[0].keys()); w.writeheader(); w.writerows(rows)
    of = {b: f for f, (bl, _) in FI.items() for b in bl}
    for cfg in a.cfgs.split(","):
        for b in sorted({r["block"] for r in rows if r["config"] == cfg}):
            for typ in ("permanent", "transient"):
                x = [r for r in rows if (r["config"], r["block"], r["type"]) == (cfg, b, typ)]
                if not x:
                    continue
                n = {k: sum(r["result"] == k for r in x) for k in ("detected", "undetected", "alarm only", "no effect")}
                w = n["detected"] + n["undetected"]; lo, hi = wilson(n["detected"], w)
                lat = max((r["latency_ns"] for r in x if r["latency_ns"] != ""), default="")
                summ.append(dict(config=cfg, campaign=of.get(b, "-"), block=b, type=typ, faults=len(x), output_wrong=w, **{k.replace(" ", "_"): v for k, v in n.items()},
                                 coverage_pct=round(100 * n["detected"] / w, 2) if w else "", low_95_pct=round(100 * lo, 2) if w else "", max_latency_ns=lat))
    with (log / "fault_injection_summary.csv").open("w", newline="", encoding="utf-8") as h:
        w = csv.DictWriter(h, summ[0].keys()); w.writeheader(); w.writerows(summ)
    for s in summ:
        print(" ".join(str(v) for v in s.values()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
