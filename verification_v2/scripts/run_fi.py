#!/usr/bin/env python3
"""run_fi.py - fault injection campaign for the safety analysis (FMEDA of version 0.3, dv_spec 6.5).

  run_fi.py --build-dir DIR [--gxx PATH] [--jobs N] [--cfgs CFG-ASILB,CFG-ASILD] [--modes main,self]
For each configuration:
  1. yosys (slang plugin) makes a gate netlist (NOT, AND, OR, XOR, MUX, flop) of m_gpio_top; every module
     is optimized on its own and flattened last, so no copy is merged with its main logic;
  2. Icarus runs the stimulus on the RTL and records the ports; the netlist must repeat every output;
  (finished results in the build folder are used again when netlist and fault list are unchanged; same --jobs)
  3. fi_sim.cpp injects stuck-at-0/1 (permanent) and flop bit flips (transient), 63 faults per pass.
Mode main: t_sfty_load, fault at a random time in the first 60 % of the test. The reaction from the alarm to the
  pads is cut in u_pad and u_mon; without the cut the safe level that follows an alarm counts as a wrong output.
  Main blocks: every gate and flop with both stuck-at faults once, every flop flipped twice.  u_csr: 2000 and 1726
  random faults, redundant blocks: 380 of each type, drawn with a probability proportional to the area (GE below).
Mode self: the software self-test t_sfty_ctrl on the check blocks, every gate and flop with both stuck-at faults from
  the start, reaction not cut.  Found: any answer or alarm wire differs from the good design.
Result of a fault in mode main:
  detected      an output is wrong and an alarm line changed (o_safety_alarm_p/n)
  host          an output is wrong, no alarm, but the host sees a wrong APB response parity
  undetected    an output is wrong and nothing detected it until the end of the test
  no effect     no output is wrong.  Reading gpio_sfty_sts after an alarm gives other data; this is the report of the
                alarm and not a failure, so a fault whose first wrong output is this read counts here
Coverage = detected / faults with a wrong output, with the lower limit of the Wilson interval (95 %).
part: u_pad and u_bus are divided by the outputs that a cell can reach (function part), the reset synchronizers by clock.
Outputs: logs/fault_injection.csv (one row per fault with a wrong output), logs/fault_injection_summary.csv."""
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
MAIN = ("CTRLL", "CAP", "AONL", "AONS", "CTRLS", "RSTS", "TOPL", "PADL", "PADS1", "SAFE2")      # tested completely
SELF = ("ALM", "LSAC", "LSNC", "PMON", "TOPL2", "SAFE2", "AONS2", "CTRLS2", "RSTS2", "LSN")   # tested with the self-test


def sh(cmd, log, **kw):
    r = subprocess.run([str(c) for c in cmd], capture_output=True, text=True, **kw)
    log.write_text(" ".join(map(str, cmd))[:4000] + "\n" + r.stdout + r.stderr, encoding="utf-8")
    if r.returncode:
        raise SystemExit(f"FAILED {log}\n{(r.stdout + r.stderr)[-1200:]}")
    return r.stdout


def update(path, text):
    """write only a changed file: finished results that are newer than their inputs are used again."""
    if not path.exists() or path.read_text() != text:
        path.write_text(text)


def simulate(exe, net, vcd, ff, out, p, n, log):
    """The result file gets its name only after a run without an error, so an existing one is complete."""
    if out.exists() and log.exists() and out.stat().st_mtime >= max(net.stat().st_mtime, ff.stat().st_mtime):
        return log.read_text(encoding="utf-8")
    tmp = out.with_suffix(".part")
    text = sh([exe, net, vcd, ff, tmp, p, n], log)
    tmp.replace(out)
    return text


def cut_reaction(m):
    """u_pad and u_mon see "no alarm": a wrong output is then a real failure."""
    n, val = 0, {m["netnames"][w]["bits"][0]: v for w, v in (("w_force_p", "0"), ("w_force_s", "0"), ("w_force_n", "1"))}
    for name, c in m["cells"].items():
        if name.replace("$flatten", "").replace("\\", "").lstrip(".").startswith(("u_pad.", "gen_sfty.u_mon.")):
            for p, b in c["connections"].items():
                if p not in ("Y", "Q") and b[0] in val:
                    c["connections"][p] = [val[b[0]]]; n += 1
    if n < 3:
        raise SystemExit("the reaction of the alarm was not found in the netlist")


def parts(m):
    """cell of u_pad and u_bus -> function part, from the outputs of the block that the cell can reach."""
    out, second = {}, {b for n, v in m["netnames"].items() if "gen_safe2" in n or "gen_ovr2" in n for b in v["bits"]}
    for pre in ("u_pad.", "u_bus."):
        cells, port, use = [], {}, {}
        for n, c in m["cells"].items():
            n = n.replace("$flatten", "").replace("\\", "").lstrip(".")
            if n.startswith(pre) and c["type"] != "$scopeinfo":
                k = {a: b[0] for a, b in c["connections"].items()}
                cells.append((n, [v for a, v in k.items() if a not in ("Q", "Y", "C")], k.get("Q", k.get("Y"))))
        for n, v in m["netnames"].items():
            if n.startswith(pre + "o_") and "." not in n[len(pre):]:
                for b in v["bits"]:
                    port.setdefault(b, set()).add(n[len(pre):].split("[")[0])
        for i, (_, a, _) in enumerate(cells):
            for b in a:
                use.setdefault(b, []).append(i)
        for i, (n, _, y) in enumerate(cells):
            seen, st, r = {i}, [i], set()
            while st:
                j = st.pop(); r |= port.get(cells[j][2], set())
                for q in use.get(cells[j][2], ()):
                    if q not in seen:
                        seen.add(q); st.append(q)
            if pre == "u_bus.":
                p = "path" if r & {"o_apb_prdata", "o_apb_pready", "o_apb_pslverr", "o_csr_psel"} else "check"
            elif n.startswith("u_pad.gen_safe.u_sync_safe"):
                p = "safe"
            elif y in second:
                p = "second"
            elif r & {"o_pad_out", "o_pad_oe"}:
                p = "safe" if r & {"o_safe_hold", "o_safe_req_s", "o_safe_hold_r", "o_dup_err"} else "select" if "o_cfg_err_evt" in r else "mux"
            else:
                p = "alt_in" if r & {"o_alt0_in", "o_alt1_in"} else "direct" if "o_pad_dir" in r else "check"
            out[n.replace("u_pad.", "u_pad.gen_safe2.", 1) if y in second else n] = p
    return out


def netlist(d, cfg, syn, cut=False):
    design, _ = rt.read_filelist(rt.RTL / "filelist.f")
    src = [p.as_posix() for p in sorted(rt.CELLS.glob("VLSIT_CELL_*.sv")) + design]
    par = " ".join(f"-G PARA_{k}={v}" for k, v in rt.CFGS[cfg].items())
    opt = "opt -nodffe -nosdff"
    syn.mkdir(exist_ok=True)
    (syn / "net.ys").write_text(f"plugin -i slang\nread_slang --keep-hierarchy --top m_gpio_top {par} -D VLSIT_SYNTHESIS {' '.join(src)}\n"
        f"hierarchy -check -top m_gpio_top\nproc\n{opt}\nmemory_map\n{opt}\ntechmap\n{opt}\ndffunmap\nsimplemap\n"
        "abc -g AND,OR,XOR,MUX\nclean\nflatten\nclean\nwrite_json net.json\n", encoding="utf-8")
    js = syn / "net.json"                            # one for both modes, made again only when a source changed
    if not js.exists() or js.stat().st_mtime < max(p.stat().st_mtime for p in map(pathlib.Path, src)):
        sh(["yosys", "-Q", "-T", "-s", "net.ys"], syn / "net.log", cwd=syn)
    m = json.loads(js.read_text(encoding="utf-8"))["modules"]["m_gpio_top"]
    part = parts(m)
    if cut:
        cut_reaction(m)
    idx = {"0": 0, "1": 1, "x": 0, "z": 0}

    def net(b):
        return idx.setdefault(b, len(idx) - 2)
    ports, L = m["ports"], []
    clk = {ports["i_clk_apb"]["bits"][0]: 0, ports["i_clk_aon"]["bits"][0]: 1}
    ready = {"0", "1", "x", "z"} | {b for p in ports.values() if p["direction"] == "input" for b in p["bits"]}
    comb, flops = [], []
    second = {b for n, v in m["netnames"].items() if "gen_safe2" in n or "gen_ovr2" in n for b in v["bits"]}   # second safe path of u_pad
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
    update(d / "net.txt", f"NETS {len(idx)}\n" + "\n".join(L) + "\n")
    return cells, part


def block(name):
    return next((b for p, b in BLOCKS if name.startswith(p)), "TOP")


def wilson(k, n):
    if not n:
        return 0.0, 1.0
    z, p = 1.96, k / n
    c, h = p + z * z / (2 * n), z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n))
    return (c - h) / (1 + z * z / n), (c + h) / (1 + z * z / n)


def draw(mode, cells):
    """[block, type, cell, kind]; the sample sizes are fixed here, before any result is known."""
    rng, by, F = random.Random(20261229), {}, []
    for c in cells:
        by.setdefault(block(c[0]), []).append(c)
    if mode == "self":
        F = [(b, "permanent", c, s) for b in SELF for c in by.get(b, []) for s in (0, 1)]
    else:
        for b, l in sorted(by.items()):
            fl = [c for c in l if c[3] < 0]
            if b in MAIN:
                F += [(b, "permanent", c, s) for c in l for s in (0, 1)] + [(b, "transient", c, 2) for c in fl for _ in (0, 1)]
            else:
                n, t = (2000, 1726) if b == "CSR" else (380, 380)
                F += [(b, "permanent", c, rng.randrange(2)) for c in rng.choices(l, weights=[c[1] for c in l], k=n)]
                F += [(b, "transient", c, 2) for c in rng.choices(fl, k=t)] if fl else []
    rng.shuffle(F)
    return F, rng


def campaign(a, cfg, mode, exe):
    d = pathlib.Path(a.build_dir) / f"{cfg}_{mode}"; d.mkdir(exist_ok=True)
    cells, part = netlist(d, cfg, d.parent / f"{cfg}_net", cut=mode == "main")
    F, rng = draw(mode, cells)
    test, seeds = ("t_sfty_load", (1, 2)) if mode == "main" else ("t_sfty_ctrl", (1,))
    vvp = rt.build_dir(a, cfg, "synthesis") / "sim.vvp"

    def trace(s):
        vcd = d / f"t{s}.vcd"
        o = sh(["vvp", "-n", vvp, "+TEST=" + test, f"+SEED={s}", f"+VCD={vcd.as_posix()}", "+VCD_SCOPE=port"], d / f"t{s}.log", cwd=str(rt.VDIR))
        if "RESULT: PASS" not in o:
            raise SystemExit(f"{cfg}: {test} seed {s} fails on the RTL")
        return vcd
    rows = []
    with cf.ThreadPoolExecutor(a.jobs) as ex:
        vcds, jobs = list(ex.map(trace, seeds)), []
        for s, vcd in zip(seeds, vcds):
            ff = d / f"f{s}.txt"
            update(ff, "" if a.good_only else "".join("%d %d %d %d %.6f\n" % (i, f[3], f[2][2], f[2][3], 0.08 + 0.52 * rng.random() if mode == "main" else 0.0)
                                                         for i, f in enumerate(F) if i % len(seeds) == seeds.index(s)))
            n = 1 if a.good_only else a.jobs
            jobs += [(s, p, ex.submit(simulate, exe, d / "net.txt", vcd, ff, d / f"r{s}_{p}.csv", p, n, d / f"l{s}_{p}.log")) for p in range(n)]
        for s, p, j in jobs:
            o = j.result()
            if p == 0:
                print(cfg, mode, "seed", s, o.strip().splitlines()[-1], flush=True)
                if " mismatched 0 " not in o or not o.strip().endswith("alarm 0"):
                    raise SystemExit("the netlist does not repeat the RTL:\n" + o)
    for v in vcds:
        v.unlink()
    for s, p, _ in jobs:
        for x in csv.reader((d / f"r{s}_{p}.csv").open()):
            b, typ, c, kind = F[int(x[0])]
            t, tf, td, tb, da = int(x[1]), int(x[2]), int(x[4]), int(x[5]), int(x[7])
            if mode == "self":
                res = "found" if tf or td or tb else "not found"
            elif not tf or (td and td < tf and x[8].split(":")[0] == "o_apb_prdata"):
                res = "no effect"
            else:
                res = "detected" if td else "host" if tb else "undetected"
            q = ("apb" if c[0].startswith("u_rst_sync_apb") else "aon") if b == "RSTS" else part.get(c[0], "")
            rows.append(dict(config=cfg, mode=mode, block={"PADS1": "PADL", "SAFE2": "PADL"}.get(b, b), part=q, type=typ, fault=("stuck-at-0", "stuck-at-1", "bit flip")[kind],
                             cell=c[0], seed=s, t_inject_ps=t, t_output_wrong_ps=tf, first_wrong=x[8], t_alarm_ps=td, t_bus_parity_ps=tb,
                             detectors=" ".join(n for k, n in enumerate(DET) if da >> k & 1), result=res, wrong_ns=round(int(x[9]) / 1000, 1),
                             wrong_accesses=int(x[10]), latency_ns=round(max(0, td - tf) / 1000, 1) if res == "detected" else ""))
    return rows


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--build-dir", required=True); ap.add_argument("--gxx", default="g++")
    ap.add_argument("--jobs", type=int, default=4); ap.add_argument("--cfgs", default="CFG-ASILB,CFG-ASILD")
    ap.add_argument("--modes", default="main,self"); ap.add_argument("--good-only", action="store_true", help="netlist against RTL, no fault")
    a = ap.parse_args()
    bd = pathlib.Path(a.build_dir).resolve(); bd.mkdir(parents=True, exist_ok=True); a.build_dir = str(bd); a.defines = None
    exe = bd / "fi_sim.exe"
    sh([a.gxx, "-std=c++17", "-O3", "-march=native", "-static", rt.VDIR / "scripts" / "fi_sim.cpp", "-o", exe], bd / "cc.log")
    rows = []
    for cfg in a.cfgs.split(","):
        rt.build(a, cfg, "synthesis")
        for mode in a.modes.split(","):
            rows += campaign(a, cfg, mode, exe)
    if a.good_only:
        return 0
    key = lambda r: (r["config"], r["mode"], r["block"], r["part"], r["type"])  # noqa: E731
    rows.sort(key=lambda r: key(r) + (r["cell"], r["fault"], r["t_inject_ps"]))
    log, groups, summ = rt.VDIR / "logs", {}, []
    for r in rows:
        groups.setdefault(key(r), []).append(r)
    for k, x in groups.items():
        n = {q: sum(r["result"] == q for r in x) for q in ("detected", "host", "undetected", "no effect", "found")}
        w = n["detected"] + n["host"] + n["undetected"]
        ok, of = (n["found"], len(x)) if k[1] == "self" else (n["detected"], w)
        summ.append(dict(zip(("config", "mode", "block", "part", "type"), k), faults=len(x), output_wrong=w if k[1] == "main" else "",
                         detected=n["detected"] if k[1] == "main" else n["found"], host_only=n["host"], undetected=n["undetected"], any_alarm=sum(r["t_alarm_ps"] > 0 for r in x),
                         coverage_pct=round(100 * ok / of, 2) if of else "", low_95_pct=round(100 * wilson(ok, of)[0], 2) if of else "",
                         max_latency_ns=max((r["latency_ns"] for r in x if r["latency_ns"] != ""), default="")))
    for name, data in (("fault_injection.csv", [r for r in rows if r["result"] in ("detected", "host", "undetected")]), ("fault_injection_summary.csv", summ)):
        with (log / name).open("w", newline="", encoding="utf-8") as h:
            w = csv.DictWriter(h, summ[0].keys() if data is summ else rows[0].keys()); w.writeheader(); w.writerows(data)
    for s in summ:
        print(" ".join(str(v) for v in s.values()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
