#!/usr/bin/env python3
"""run_cov.py - RTL line coverage of the GPIO 2.0 regression (dv_spec 6.3).

Icarus Verilog has no coverage and Verilator cannot compile the whole testbench in reasonable time.
This script therefore
  1. runs each synthesis-branch test (seed 1) in Icarus and dumps the DUT ports (VCD scope "port"),
  2. compiles only the DUT of each configuration with Verilator --coverage-line,
  3. replays the port activity into that model (cov_replay.cpp) and compares every DUT output,
  4. merges the coverage of all runs and writes logs/coverage/line_coverage.md and .csv.

A run whose replayed outputs differ from Icarus is reported.  Differences are expected only in the
tests that force a DUT-internal signal (FORCED); any other difference makes the script fail and
the coverage of that run is not used.

Usage: run_cov.py --build-dir DIR [--jobs N] [--verilator-root DIR] [--gxx PATH]
Tools: iverilog/vvp and verilator_bin on PATH (OSS CAD Suite), g++ with C++20.
"""
import argparse, collections, concurrent.futures as cf, csv, os, pathlib, re, shutil, subprocess, sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import run_tb as rt

# Tests with a force on a DUT-internal signal and the only outputs that may differ because of it
FORCED = {"t_lock_cfgchk": {"o_apb_prdata", "o_apb_prdatachk", "o_int_sys"},
          "t_sys_irq_counters": {"o_apb_prdata", "o_apb_prdatachk"}}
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
    shutil.rmtree(mdir, ignore_errors=True)
    mdir.mkdir(parents=True)
    design, _ = rt.read_filelist(rt.RTL / "filelist.f")
    src = sorted(rt.CELLS.glob("VLSIT_CELL_*.sv")) + design
    gen = [f"-GPARA_{k}={v}" for k, v in rt.CFGS[cfg].items()]
    sh(["verilator_bin", "--cc", "--coverage-line", "-Wno-fatal", "-Wno-lint", "-Wno-style",
        "--x-assign", "0", "--x-initial", "0", "-DVLSIT_SYNTHESIS", "--top-module", "m_gpio_top",
        *gen, "--Mdir", mdir.as_posix(), *[p.as_posix() for p in src]], env, mdir / "verilate.log")
    ports_inc(mdir)
    return mdir, sorted(mdir.glob("*.cpp")) + [rt.VDIR / "scripts" / "cov_replay.cpp"]


def compile_all(a, models, env, vroot, ex):
    """compile every C++ file in parallel (the runtime once), then link one replay per configuration"""
    rdir = a.bd / "cov_runtime"
    rdir.mkdir(exist_ok=True)
    flags = ["-std=c++20", "-O1", "-w", "-DVM_COVERAGE=1", f"-I{vroot}/include", f"-I{vroot}/include/vltstd"]

    def cc(src, odir, inc):
        obj = odir / (src.stem + ".o")
        sh([a.gxx, *flags, *inc, "-c", src, "-o", obj], env, obj.with_suffix(".log"))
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
                ports=set(re.search(r"PORTS(.*)", out2)[1].split()),
                first=next((l for l in out2.splitlines() if l.startswith("MISMATCH")), ""))


def read_dat(path):
    """yield (file, line, column, kind, lines, count) of one coverage file"""
    for l in path.read_text(encoding="latin-1").splitlines():
        m = re.match(r"C '(.*)' (\d+)$", l)
        if not m:
            continue
        kv = dict(x.split("\x02", 1) for x in m[1].split("\x01") if "\x02" in x)
        lines = set()
        for part in filter(None, kv.get("S", "").split(",")):
            lo, _, hi = part.partition("-")
            lines.update(range(int(lo), int(hi or lo) + 1))
        yield (pathlib.Path(kv["f"]).name, int(kv["l"]), int(kv.get("n", 0)), kv.get("o", ""),
               frozenset(lines or {int(kv["l"])}), int(m[2]))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--build-dir", required=True)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--verilator-root", default=os.environ.get("VERILATOR_ROOT"))
    ap.add_argument("--gxx", default="g++")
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
        [x.result() for x in sims]
        exes = compile_all(a, {c: g.result() for c, g in gen.items()}, cenv, vroot, ex)
        runs = list(ex.map(lambda j: one(a, j[0], j[1], exes[j[0]], env),
                           [(c, t) for c in cfgs for t in rt.CFG_TESTS[c]]))
    failed = False
    pts = collections.Counter()
    for r in runs:
        ok = r["sim"] and r["ports"] <= FORCED.get(r["test"], set())
        failed |= not ok
        print(f"{'ok  ' if ok else 'FAIL'} {r['cfg']:10} {r['test']:24} outputs compared {r['cmp']:>9} mismatched {r['bad']:>5} {r['first']}")
        if ok:
            for f, l, n, o, ls, c in read_dat(r["dat"]):
                pts[(f, l, n, o, ls)] += c

    # Merge: a point is hit when any run of any configuration hits it.  A source line is hit when
    # every point that contains it is hit (the strict reading for one-line if/else).
    files = collections.defaultdict(lambda: dict(p=0, ph=0, all=set(), miss=set(), pm=[]))
    # An unconditional always_comb body runs at time 0 by definition (IEEE 1800 9.2.2.2.1).  Verilator
    # counts some of them only in its first evaluation, which the warm-up clears: count them as hit.
    where = {p.name: p for p in rt.read_filelist(rt.RTL / "filelist.f")[0]}
    text = {n: p.read_text(encoding="utf-8").splitlines() for n, p in where.items()}
    ntime0 = 0
    for (f, l, n, o, ls), c in pts.items():
        if f.startswith("VLSIT_CELL"):
            continue
        if c == 0 and o == "block" and "always_comb" in text[f][l - 1]:
            c = 1; ntime0 += 1
        d = files[f]
        d["p"] += 1; d["ph"] += c > 0; d["all"] |= ls
        if c == 0:
            d["miss"] |= ls; d["pm"].append((l, n, o, sorted(ls)))
    odir = rt.VDIR / "logs" / "coverage"
    odir.mkdir(parents=True, exist_ok=True)
    pct = lambda h, t: f"{100 * h / t:.1f}" if t else "-"
    rows, tot = [], [0] * 4
    for f in sorted(files):
        d = files[f]
        v = [len(d["all"]), len(d["all"] - d["miss"]), d["p"], d["ph"]]
        tot = [x + y for x, y in zip(tot, v)]
        rows.append(f"| {f} | {v[1]} / {v[0]} | {pct(v[1], v[0])} | {v[3]} / {v[2]} | {pct(v[3], v[2])} |")
    rows.append(f"| **total** | {tot[1]} / {tot[0]} | {pct(tot[1], tot[0])} | {tot[3]} / {tot[2]} | {pct(tot[3], tot[2])} |")
    txt = ["| File | Lines hit | % | Points hit | % |", "|---|---|---|---|---|", *rows]
    (odir / "line_coverage.md").write_text("\n".join(txt) + "\n")
    with open(odir / "line_coverage_misses.csv", "w", newline="") as fh:
        w = csv.writer(fh); w.writerow(["file", "line", "column", "kind", "lines"])
        for f in sorted(files):
            for l, n, o, ls in sorted(files[f]["pm"]):
                w.writerow([f, l, n, o, " ".join(map(str, ls))])
    print("\n".join(txt))
    print(f"always_comb bodies counted by the time-0 rule: {ntime0}")
    print(f"runs: {len(runs)}; misses: {odir / 'line_coverage_misses.csv'}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
