#!/usr/bin/env python3
"""run_cov.py - line, toggle and functional coverage of the GPIO 2.0 regression (dv_spec 6.3).

Icarus Verilog has no coverage and Verilator cannot compile the whole testbench in reasonable time.
This script therefore
  1. runs each synthesis-branch test (seed 1) in Icarus and dumps the DUT ports (VCD scope "port"),
  2. compiles only the DUT of each configuration with Verilator --coverage-line --coverage-toggle,
  3. replays the port activity into that model (cov_replay.cpp) and compares every DUT output,
  4. merges the coverage of all runs and writes logs/coverage/line_coverage* and
     toggle_coverage*; toggle points that Yosys proves constant are counted separately,
  5. merges the functional bins that tb_cov.svh prints (COV-001 to COV-004 of the specification, XCOV-001 to
     XCOV-004 of dv_spec 6.3) and writes
     coverage_report.md; the script fails when a total or a module is below the goal.

A flop loaded by tb_deposit.svh in Icarus is loaded in the model at the same time.

A run whose replayed outputs differ from Icarus makes the script fail and its coverage is not used.

Usage: run_cov.py --build-dir DIR [--jobs N] [--verilator-root DIR] [--gxx PATH] [--goal PCT]
Tools: iverilog/vvp, verilator_bin and yosys (slang plugin) on PATH (OSS CAD Suite), g++ with C++20.
"""
import argparse, collections, concurrent.futures as cf, csv, hashlib, json, os, pathlib, re, shutil, subprocess, sys, time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import run_tb as rt

MODEL = "Vm_gpio_top"


def sh(cmd, env, log, **kw):
    r = subprocess.run([str(c) for c in cmd], capture_output=True, text=True, env=env, **kw)
    pathlib.Path(log).write_text(" ".join(map(str, cmd)) + "\n" + r.stdout + r.stderr)
    if r.returncode:
        raise SystemExit(f"failed ({r.returncode}), see {log}\n" + (r.stdout + r.stderr)[-1500:])
    return r.stdout


def ports_inc(mdir):
    txt = (mdir / f"{MODEL}.h").read_text()
    out = []
    for d, kind, name, msb, lsb, words in re.findall(
            r"VL_(IN|OUT)(8|16|64|W|)\(&(\w+),(\d+),(\d+)(?:,(\d+))?\);", txt):
        size = {"8": 1, "16": 2, "": 4, "64": 8}.get(kind) or 4 * int(words)
        out.append(f'{{"{name}", {"true" if d == "IN" else "false"}, {int(msb) - int(lsb) + 1}, &top.{name}, {size}}},')
    (mdir / "ports.inc").write_text("\n".join(out) + "\n")


def verilate(a, cfg, env):
    """Verilog to C++ of one configuration; returns (model folder, C++ files)"""
    mdir = a.bd / f"cov_{cfg}"
    mdir.mkdir(parents=True, exist_ok=True)
    for p in mdir.iterdir():
        if p.suffix not in (".o", ".key"):      # objects stay: compile_all reuses unchanged ones
            p.unlink()
    design, _ = rt.read_filelist(rt.RTL / "filelist.f")
    src = sorted(rt.CELLS.glob("VLSIT_CELL_*.sv")) + design
    gen = [f"-GPARA_{k}={v}" for k, v in rt.CFGS[cfg].items()]
    sh(["verilator_bin", "--cc", "--coverage-line", "--coverage-toggle",
        "--coverage-max-width", "1024", "-Wno-fatal", "-Wno-lint", "-Wno-style",
        "--x-assign", "0", "--x-initial", "0", "-DVLSIT_SYNTHESIS", "--top-module", "m_gpio_top",
        *gen, "--Mdir", mdir.as_posix(), (rt.VDIR / "scripts" / "cov_public.vlt").as_posix(), *[p.as_posix() for p in src]], env, mdir / "verilate.log")
    ports_inc(mdir)
    return mdir, sorted(mdir.glob("*.cpp")) + [rt.VDIR / "scripts" / "cov_replay.cpp"]


def compile_all(a, models, env, vroot, ex):
    """compile every C++ file in parallel (the runtime once), then link one replay per configuration"""
    rdir = a.bd / "cov_runtime"
    rdir.mkdir(exist_ok=True)
    flags = ["-std=c++20", "-O1", "-w", "-DVM_COVERAGE=1", f"-I{vroot}/include", f"-I{vroot}/include/vltstd"]

    def digest(d):
        """hash of the sources of a folder, the compiler and the flags: an unchanged object is reused"""
        h = hashlib.sha256(repr((a.gxx, flags)).encode())
        for p in sorted([*pathlib.Path(d).glob("*.h"), *pathlib.Path(d).glob("*.cpp")]):
            h.update(p.name.encode() + p.read_bytes())
        return h.hexdigest()
    base = digest(f"{vroot}/include") + digest(rt.VDIR / "scripts")
    keys = {m: base + digest(m) for m, _ in models.values()}

    def cc(src, odir, inc):
        obj = odir / (src.stem + ".o")
        key, kf = keys.get(odir, base), obj.with_suffix(".key")
        if not (obj.exists() and kf.exists() and kf.read_text() == key):
            sh([a.gxx, *flags, *(["-O0"] if src.stem.endswith("Slow") else []), *inc, "-c", src, "-o", obj],
               env, obj.with_suffix(".log"))
            kf.write_text(key)
        return obj
    rtc = [ex.submit(cc, pathlib.Path(vroot) / "include" / f"{x}.cpp", rdir, [])
           for x in ("verilated", "verilated_cov", "verilated_threads")]
    objs = {c: [ex.submit(cc, s, m, [f"-I{m}"]) for s in srcs] for c, (m, srcs) in models.items()}

    def link(c):
        exe = models[c][0] / "cov_replay.exe"
        sh([a.gxx, *[o.result() for o in objs[c] + rtc], "-o", exe, "-static", "-pthread", "-lpsapi", "-lbcrypt"],
           env, models[c][0] / "link.log")
        return exe
    return {c: link(c) for c in models}


def one(a, cfg, test, exe, env):
    name = rt.log_name(test, cfg, "synthesis", 1)
    vcd, dat = a.bd / f"{name}.vcd", a.bd / f"{name}.dat"
    vvp = rt.build_dir(a, cfg, "synthesis") / "sim.vvp"
    out = sh(["vvp", "-n", vvp, f"+TEST={test}", "+SEED=1", f"+VCD={vcd.as_posix()}", "+VCD_SCOPE=port"],
             env, a.bd / f"{name}.sim.log", cwd=str(rt.VDIR))
    out2 = sh([exe, vcd, dat], env, a.bd / f"{name}.replay.log")
    vcd.unlink()
    m = re.search(r"REPLAY compared (\d+) mismatched (\d+)", out2)
    return dict(test=test, cfg=cfg, dat=dat, sim="RESULT: PASS" in out, cmp=int(m[1]), bad=int(m[2]),
                dep=int(re.search(r"deposits (\d+)", out2)[1]),
                cov=re.findall(r"^COV (\S+) (\S+) (\d+)$", out, re.M),
                first=next((l for l in out2.splitlines() if l.startswith("MISMATCH")), ""))


def read_dat(path):
    """yield (file, line, column, kind, lines, count) of each line point and
    ("toggle", instance, file, line, signal[bit]:direction, count) of each toggle point"""
    for l in path.read_text(encoding="latin-1").splitlines():
        m = re.match(r"C '(.*)' (\d+)$", l)
        if not m:
            continue
        kv = dict(x.split("\x02", 1) for x in m[1].split("\x01") if "\x02" in x)
        lines = set()
        for part in filter(None, kv.get("S", "").split(",")):
            lo, _, hi = part.partition("-")
            lines.update(range(int(lo), int(hi or lo) + 1))
        if kv.get("page", "").startswith("v_toggle"):
            yield "toggle", kv.get("h", ""), pathlib.Path(kv["f"]).name, int(kv["l"]), kv["o"], int(m[2])
            continue
        yield (pathlib.Path(kv["f"]).name, int(kv["l"]), int(kv.get("n", 0)), kv.get("o", ""),
               frozenset(lines or {int(kv["l"])}), int(m[2]))


def constants(a, cfg, env):
    """net name -> bit list of the flattened, constant-propagated netlist (yosys-slang); a bit that
    is not an integer is constant in this configuration.  Only opt_expr: opt -full also uses
    don't-care conditions and then calls nets constant that do toggle."""
    design, _ = rt.read_filelist(rt.RTL / "filelist.f")
    src = [p.as_posix() for p in sorted(rt.CELLS.glob("VLSIT_CELL_*.sv")) + design]
    gen = [f"-G PARA_{k}={v}" for k, v in rt.CFGS[cfg].items()]
    js, ys = a.bd / f"const_{cfg}.json", a.bd / f"const_{cfg}.ys"
    ys.write_text(f"plugin -i slang\nread_slang --top m_gpio_top -D VLSIT_SYNTHESIS {' '.join(gen + src)}\n"
                  f"proc\nflatten\nopt_expr\nopt_clean\nwrite_json {js.as_posix()}\n")
    sh(["yosys", "-q", "-s", ys], env, a.bd / f"const_{cfg}.log")
    return {n: v["bits"] for n, v in json.loads(js.read_text())["modules"]["m_gpio_top"]["netnames"].items()}


def is_const(nets, inst, point, cache, width):
    """True: constant, False: can change, None: the net or bit was not found"""
    sig = point.rsplit(":", 1)[0]
    m = re.match(r"(.*?)((?:\[\d+\])*)$", sig)
    path = inst.removeprefix("TOP.m_gpio_top").lstrip(".")
    key = (path, m[1])
    if key not in cache:
        name = f"{path}.{m[1]}" if path else m[1]
        rx = re.compile(re.escape(name).replace(r"\*", "[^.]*") + "$")
        cache[key] = [b for n, b in nets.items() if n == name or ("*" in name and rx.match(n))]
    if not cache[key]:
        return None
    idx = [int(x) for x in re.findall(r"\d+", m[2])]
    i = idx[0] * width[inst, m[1]] + idx[1] if len(idx) == 2 else (idx[0] if idx else 0)
    if any(i >= len(b) for b in cache[key]):
        return None
    return all(not isinstance(b[i], int) for b in cache[key])


def exclusions(metric):
    """{(instance, file, point, index): id} of the rows of one metric of coverage_exclusions.csv; point
    and index are signal and bit (toggle) or kind and line (line).  Every row needs an approval"""
    out = {}
    for r in csv.DictReader(open(rt.VDIR / "coverage_exclusions.csv", newline="")):
        if not (r["approved_by"].strip() and r["approved_on"].strip()):
            raise SystemExit(f"{r['id']}: exclusion without an approval")
        if r["metric"] not in ("toggle", "line"):
            raise SystemExit(f"{r['id']}: metric {r['metric']} not known")
        if r["metric"] != metric:
            continue
        for part in r["index"].split():
            lo, _, hi = part.partition("-")
            for b in range(int(lo), int(hi or lo) + 1):
                out[r["instance"], r["file"], r["point"], b] = r["id"]
    return out


def line_report(pts, odir):
    """Lines and line points per file.  An approved exclusion leaves the totals; one that was hit or
    that does not match exactly one point is an error."""
    # Merge: a point is hit when any run of any configuration hits it.  A source line is hit when
    # every point that contains it is hit (the strict reading for one-line if/else).
    files = collections.defaultdict(lambda: dict(p=0, ph=0, all=set(), miss=set(), pm=[]))
    # An unconditional always_comb body runs at time 0 by definition (IEEE 1800 9.2.2.2.1).  Verilator
    # counts some of them only in its first evaluation, which the warm-up clears: count them as hit.
    where = {p.name: p for p in rt.read_filelist(rt.RTL / "filelist.f")[0]}
    text = {n: p.read_text(encoding="utf-8").splitlines() for n, p in where.items()}
    ntime0 = nexc = 0
    exc, used, wrong = exclusions("line"), collections.Counter(), []
    for (f, l, n, o, ls), c in pts.items():
        if f.startswith("VLSIT_CELL"):
            continue
        if c == 0 and o == "block" and "always_comb" in text[f][l - 1]:
            c = 1; ntime0 += 1
        d = files[f]
        eid = exc.get(("all", f, o, l), "")
        if eid:
            used["all", f, o, l] += 1
            if c:
                wrong.append(f"{eid} {f}:{l} ({o}) was hit")
            else:                   # leaves the totals; its lines count only through other points
                nexc += 1; d["pm"].append((l, n, o, sorted(ls), eid))
                continue
        d["p"] += 1; d["ph"] += c > 0; d["all"] |= ls
        if c == 0:
            d["miss"] |= ls; d["pm"].append((l, n, o, sorted(ls), ""))
    wrong += [f"{e} {k[1]}:{k[3]} ({k[2]}) found {used[k]} times" for k, e in exc.items() if used[k] != 1]
    pct = lambda h, t: f"{100 * h / t:.1f}" if t else "-"
    rows, tot, line = [], [0] * 4, {}
    for f in sorted(files):
        d = files[f]
        v = [len(d["all"]), len(d["all"] - d["miss"]), d["p"], d["ph"]]
        tot = [x + y for x, y in zip(tot, v)]
        line[f] = (v[1], v[0], v[3], v[2])
        rows.append(f"| {f} | {v[1]} / {v[0]} | {pct(v[1], v[0])} | {v[3]} / {v[2]} | {pct(v[3], v[2])} |")
    rows.append(f"| **total** | {tot[1]} / {tot[0]} | {pct(tot[1], tot[0])} | {tot[3]} / {tot[2]} | {pct(tot[3], tot[2])} |")
    txt = ["| File | Lines hit | % | Points hit | % |", "|---|---|---|---|---|", *rows]
    (odir / "line_coverage.md").write_text("\n".join(txt) + "\n")
    with open(odir / "line_coverage_misses.csv", "w", newline="") as fh:
        w = csv.writer(fh); w.writerow(["file", "line", "column", "kind", "lines", "exclusion"])
        for f in sorted(files):
            for l, n, o, ls, eid in sorted(files[f]["pm"]):
                w.writerow([f, l, n, o, " ".join(map(str, ls)), eid])
    print("\n".join(txt))
    print(f"always_comb bodies counted by the time-0 rule: {ntime0}")
    print(f"excluded line points: {nexc}; wrong exclusions: {len(wrong)} {wrong[:5]}")
    return not wrong, line, nexc


def toggle_report(tgl, nets, odir):
    """One point per instance, signal bit and direction; hit when any configuration toggles it.
    A point is constant when it is constant in every configuration that has it.  An approved
    exclusion leaves the total; one that was hit or that matches no open point is an error."""
    exc, used, wrong = exclusions("toggle"), collections.Counter(), []
    tot = collections.defaultdict(lambda: [0, 0, 0, 0])
    caches, clash, unknown = {c: {} for c in nets}, [], 0
    width = collections.defaultdict(int)        # element width of the two-dimensional nets
    for h, _, _, o in tgl:
        m = re.match(r"(.*)\[\d+\]\[(\d+)\]:", o)
        if m:
            width[h, m[1]] = max(width[h, m[1]], int(m[2]) + 1)
    with open(odir / "toggle_coverage_misses.csv", "w", newline="") as fh:
        w = csv.writer(fh); w.writerow(["instance", "file", "line", "point", "configurations", "exclusion"])
        for (h, f, l, o), d in sorted(tgl.items()):
            if f.startswith("VLSIT_CELL"):
                continue
            k = {c: is_const(nets[c], h, o, caches[c], width) for c in d}
            clash += [(c, h, o) for c, n in d.items() if n and k[c]]
            unknown += None in k.values()
            const = all(v is True for v in k.values())
            hit = any(d.values())
            m = re.fullmatch(r"(\w+)\[(\d+)\]:.*", o)
            key = (h, f, m[1], int(m[2])) if m else None
            eid = exc.get(key, "")
            if eid:
                used[key] += 1
                if hit or const:
                    wrong.append(f"{eid} {h}.{o} {'was hit' if hit else 'is constant'}")
            tot[f][0] += 1; tot[f][1] += const and not hit; tot[f][2] += hit
            tot[f][3] += bool(eid) and not hit and not const
            if not hit and not const:
                w.writerow([h, f, l, o, " ".join(sorted(d)), eid])
    wrong += [f"{e} {k[0]}.{k[2]}[{k[3]}] not found" for k, e in exc.items() if used[k] != 2]
    tot["**total**"] = [sum(v[i] for v in tot.values()) for i in range(4)]
    txt = ["| File | Points | Constant | Excluded | Counted | Hit | % |", "|---|---|---|---|---|---|---|"]
    txt += [f"| {f} | {n} | {c} | {x} | {n - c - x} | {h} | {f'{100 * h / (n - c - x):.1f}' if n > c + x else '-'} |"
            for f, (n, c, h, x) in tot.items()]
    (odir / "toggle_coverage.md").write_text("\n".join(txt) + "\n")
    print("\n".join(txt))
    print(f"points not found in the netlist (counted as able to toggle): {unknown}; "
          f"toggled points that the netlist calls constant: {len(clash)} {clash[:5]}")
    print(f"excluded points: {tot['**total**'][3]}; wrong exclusions: {len(wrong)} {wrong[:5]}")
    return not clash and not wrong, {f: (h, n - c - x) for f, (n, c, h, x) in tot.items() if n > c + x}, \
        tot["**total**"][3]


def functional(runs):
    """bins of tb_cov.svh summed over the runs: {item: {bin: count}}"""
    items = collections.defaultdict(collections.Counter)
    for r in runs:
        for item, b, n in r["cov"]:
            items[item][b] += int(n)
    return items


def write_report(a, runs, line, tgl, fun, below, nexc, lexc):
    """coverage_report.md: the result of this run, for the repository"""
    pc = lambda h, t: f"{100 * h / t:.1f}"
    row = lambda n, h, t: f"| {n} | {h} / {t} | {pc(h, t)} |"
    ft = [sum(n > 0 for c in fun.values() for n in c.values()), sum(len(c) for c in fun.values())]
    mods = sorted(set(line) | set(tgl) - {"**total**"})
    cell = lambda d, f: f"{d[f][0]} / {d[f][1]} | {pc(*d[f])}" if f in d else "- | -"
    out = ["# GPIO 2.0 coverage report", "",
           f"Written by `scripts/run_cov.py` on {time.strftime('%Y-%m-%d')}. Do not edit. Method: `dv_spec.md` 6.3; "
           "remaining holes and limits: `dv_spec.md` section 11.", "",
           f"Runs merged: {len(runs)} (synthesis branch, seed 1, {len({r['cfg'] for r in runs})} configurations). "
           f"Output mismatches between the simulation and the coverage model: {sum(r['bad'] for r in runs)}. "
           f"Approved exclusions (`coverage_exclusions.csv`): {nexc} toggle points ({tgl['**total**'][1] + nexc} points without them) "
           f"and {lexc} line points ({sum(v[3] for v in line.values()) + lexc} points without them); "
           "bits that Yosys proves constant are not counted.", "",
           f"Goal: {a.goal:g} percent for every total and every module. "
           f"Result: **{'NOT REACHED: ' + ', '.join(below) if below else 'REACHED'}**.", "",
           "## Totals", "", "| Metric | Hit | % |", "|---|---|---|",
           row("Lines", *[sum(v[i] for v in line.values()) for i in (0, 1)]),
           row("Line points (blocks and branches)", *[sum(v[i] for v in line.values()) for i in (2, 3)]),
           row("Toggle", *tgl["**total**"]), row("Functional bins", *ft), "",
           "## Modules", "", "| File | Lines | % | Line points | % | Toggle | % |", "|---|---|---|---|---|---|---|"]
    lp = {f: v[:2] for f, v in line.items()}, {f: v[2:] for f, v in line.items()}
    out += [f"| {f} | {cell(lp[0], f)} | {cell(lp[1], f)} | {cell(tgl, f)} |" for f in mods]
    out += ["", "A module without line points has no procedural code.", "",
            "## Functional coverage (COV: specification 15.3, XCOV: dv_spec 6.3)", "", "| Item | Bins hit | % | Bins not hit |", "|---|---|---|---|"]
    out += [f"| {i} | {sum(n > 0 for n in c.values())} / {len(c)} | {pc(sum(n > 0 for n in c.values()), len(c))} | "
            f"{', '.join(b for b, n in c.items() if not n) or 'none'} |" for i, c in sorted(fun.items())]
    out += ["", "## Runs", "", "| Configuration | Tests |", "|---|---|"]
    out += [f"| {c} | {', '.join(r['test'] for r in runs if r['cfg'] == c)} |" for c in dict.fromkeys(r["cfg"] for r in runs)]
    (rt.VDIR / "coverage_report.md").write_text("\n".join(out) + "\n")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--build-dir", required=True)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--verilator-root", default=os.environ.get("VERILATOR_ROOT"))
    ap.add_argument("--gxx", default="g++")
    ap.add_argument("--goal", type=float, default=95.0, help="percent, every total and every module")
    a = ap.parse_args()
    a.bd = pathlib.Path(a.build_dir).resolve()
    a.bd.mkdir(parents=True, exist_ok=True)
    vroot = a.verilator_root or str(pathlib.Path(shutil.which("verilator_bin")).parent.parent / "share" / "verilator")
    vroot = pathlib.Path(vroot).as_posix()
    env = dict(os.environ, VERILATOR_ROOT=vroot)
    gx = shutil.which(a.gxx)
    if not gx:
        raise SystemExit(f"C++ compiler not found: {a.gxx}")
    # only the compiler sees its own DLL folder first: the simulator has other versions of them
    cenv = dict(env, PATH=str(pathlib.Path(gx).parent) + os.pathsep + env["PATH"])
    a.gxx = gx

    cfgs = list(rt.CFG_TESTS)
    with cf.ThreadPoolExecutor(a.jobs) as ex:
        sims = [ex.submit(rt.build, a, c, "synthesis") for c in cfgs]
        gen = {c: ex.submit(verilate, a, c, env) for c in cfgs}
        con = {c: ex.submit(constants, a, c, env) for c in cfgs}
        t0 = time.time()
        [x.result() for x in sims]
        exes = compile_all(a, {c: g.result() for c, g in gen.items()}, cenv, vroot, ex)
        nets = {c: x.result() for c, x in con.items()}
        t1 = time.time()
        runs = list(ex.map(lambda j: one(a, j[0], j[1], exes[j[0]], env),
                           [(c, t) for c in cfgs for t in rt.CFG_TESTS[c]]))
    print(f"build {t1 - t0:.0f} s, simulation and replay {time.time() - t1:.0f} s")
    failed = False
    pts, tgl = collections.Counter(), {}
    for r in runs:
        ok = r["sim"] and not r["bad"]
        failed |= not ok
        print(f"{'ok  ' if ok else 'FAIL'} {r['cfg']:10} {r['test']:24} outputs compared {r['cmp']:>9} mismatched {r['bad']:>5} deposits {r['dep']:>3} {r['first']}")
        if ok:
            for p in read_dat(r["dat"]):
                if p[0] == "toggle":
                    d = tgl.setdefault(p[1:5], {})
                    d[r["cfg"]] = d.get(r["cfg"], 0) + p[5]
                else:
                    pts[p[:5]] += p[5]

    odir = rt.VDIR / "logs" / "coverage"
    odir.mkdir(parents=True, exist_ok=True)
    lclean, line, lexc = line_report(pts, odir)
    print(f"runs: {len(runs)}; misses: {odir / 'line_coverage_misses.csv'}")
    clean, tr, nexc = toggle_report(tgl, nets, odir)
    fun = functional([r for r in runs if r["sim"]])
    low = lambda h, t: 100 * h < a.goal * t
    below = [f"{f} lines" for f, v in line.items() if low(*v[:2])] + \
            [f"{f} line points" for f, v in line.items() if low(*v[2:])] + \
            [f"{f} toggle" for f, v in tr.items() if low(*v)] + \
            [f"{i} bins" for i, c in fun.items() if low(sum(n > 0 for n in c.values()), len(c))] + \
            [f"{r['cfg']} {r['test']} failed or mismatched, not merged" for r in runs if not r["sim"] or r["bad"]]
    write_report(a, runs, line, tr, fun, below, nexc, lexc)
    for i, c in sorted(fun.items()):
        print(f"{i}: {sum(n > 0 for n in c.values())} of {len(c)} bins")
    print(f"goal {a.goal:g} percent: {'below in ' + ', '.join(below) if below else 'reached'}")
    return 1 if failed or below or not clean or not lclean else 0


if __name__ == "__main__":
    sys.exit(main())
