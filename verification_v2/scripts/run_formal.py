#!/usr/bin/env python3
"""Load or prove the formal properties of verification_v2/formal/sva.

  run_formal.py --build-dir <dir> load                 elaborate every run; no property is checked
  run_formal.py --build-dir <dir> prove [--jobs 4]     prove every assertion, search every cover
Options: --only <text> (property or run name), --timeout <s> per property, --rtl <copy of rtl_v2>
(fault check), --out <csv>, --skip-covers.

Flow: yosys (slang plugin) reads wrapper and RTL (synthesis branch), one AIGER file per property,
yosys-abc runs pdr (property directed reachability).  The wrappers keep the properties as concurrent
SVA of one clock cycle; slang reads no concurrent assertion, so this script rewrites
  L: assert property (@(posedge C) E);   to   always_ff @(posedge C) L: assert (E);
  L: cover property (@(posedge C) E);    to   always_ff @(posedge C) L: assert (!(E));
A cover is COVERED when pdr finds a trace to E and UNREACHABLE when it proves !(E).
Unconnected inputs and undriven nets are free values in every step.
Exit code: 0 all PROVEN and COVERED, 1 otherwise.  Tools on PATH: yosys, yosys-abc (OSS CAD Suite)."""
import argparse, concurrent.futures as cf, csv, pathlib, re, subprocess, sys, time
import run_tb as rt

SVA = rt.VDIR / "formal/sva"
LIB = rt.CELLS
# run: (wrapper, RTL files without m_gpio_top, top parameters, two clocks with cell models)
RUNS = {
    "HS": ("gpio_hs_formal", "", False),
    "DMA": ("gpio_dma_formal", "", False),
    "LOCK": ("gpio_lock_formal", "", False),
    "LTOP": ("gpio_lock_top_formal", "", False),
    "WAKE_S2": ("gpio_wake_formal", "-G P_S=2", True),
    "WAKE_S3": ("gpio_wake_formal", "-G P_S=3", True),
    "VLD_S2": ("gpio_valid_formal", "-G P_S=2 -G P_D=1", True),
    "VLD_S3": ("gpio_valid_formal", "-G P_S=3 -G P_D=1", True),
    "VLD_S2N": ("gpio_valid_formal", "-G P_S=2 -G P_D=0", True),
    "WAKE_S2D": ("gpio_wake_formal", "-G P_S=2 -G P_DU=1", True),
    "VLD_S2D": ("gpio_valid_formal", "-G P_S=2 -G P_D=1 -G P_DU=1", True),
    "SFS_S2": ("gpio_sfty_sync_formal", "-G P_S=2", True),
    "SFS_S3": ("gpio_sfty_sync_formal", "-G P_S=3", True),
    "SFD_S2": ("gpio_sfty_dcls_formal", "-G P_S=2", True),
    "SFD_S3": ("gpio_sfty_dcls_formal", "-G P_S=3", True),
    "SFE_S2": ("gpio_sfty_find_formal", "-G P_S=2", True),
    "SFE_S3": ("gpio_sfty_find_formal", "-G P_S=3", True),
    "SFP": ("gpio_sfty_safe_formal", "", False),
    "SFH": ("gpio_sfty_hold_formal", "", True),
    "SFR": ("gpio_sfty_race_formal", "", True),
    "SFH_L1": ("gpio_sfty_hold_formal", "-G P_L=1", True),
    "SFR_L1": ("gpio_sfty_race_formal", "-G P_L=1", True),
}
# Lemmas: assertions of the same run that a proof may assume.  The result counts only when every lemma is
# PROVEN in this run; a lemma may have lemmas itself, never in a circle (checked at the start).
BASE = ["as_wcl_req", "as_wcl_busy", "as_wcl_accept", "as_wcl_poll", "as_wcl_sts", "as_wcl_mask"]
LEMMAS = {("WAKE_S2D", "as_wcl_done"): BASE, ("WAKE_S2D", "as_wcl_held"): BASE + ["as_wcl_done"]}


def all_lemmas(name, lab, path=()):
    if lab in path:
        raise SystemExit(f"{name}: {lab} is its own lemma")
    out = set()
    for x in LEMMAS.get((name, lab), []):
        out |= {x} | all_lemmas(name, x, path + (lab,))
    return out


RX = re.compile(r"^( *)(as_\w+|am_\w+|c_\w+): (assert|assume|cover) property \(@\(posedge (\w+)\)(.*?)\);[ \t]*$", re.M | re.S)


def lower(text):
    def one(m):
        ind, lab, kind, clk, e = m.groups()
        e = " ".join(e.split())
        body = f"assert (!({e}))" if kind == "cover" else f"{kind} ({e})"
        return f"{ind}always_ff @(posedge {clk}) begin {lab}: {body}; end"
    out, n = RX.subn(one, text)
    if n != len(re.findall(r"\b(?:assert|assume|cover) property\b", text)):
        raise SystemExit("a property does not have the supported form")
    return out, [(m[2], m[3]) for m in RX.finditer(text)]


def sources(rtl, models):
    design, _ = rt.read_filelist(rt.RTL / "filelist.f")
    base = rt.RTL.resolve()
    design = [rtl / p.resolve().relative_to(base) if p.resolve().is_relative_to(base) else p for p in design]
    if models:                                       # fv_sync_cells.sv has its own reset synchronizer
        design = [p for p in design if p.name != "m_vlsit_rst_sync.sv"]
    cells = [p for p in sorted(LIB.glob("VLSIT_CELL_*.sv"))
             if not (models and p.name in ("VLSIT_CELL_SYNC_2FF_RN.sv", "VLSIT_CELL_SYNC_3FF_RN.sv"))]
    return cells + ([SVA / "fv_sync_cells.sv", SVA / "fv_sides.sv"] if models else []) + design


def load(bd, name, rtl):
    wrap, par, two = RUNS[name]
    d = bd / name
    d.mkdir(parents=True, exist_ok=True)
    text, props = lower((SVA / f"{wrap}.sv").read_text(encoding="utf-8"))
    (d / "wrap.sv").write_text(text + "\n(* blackbox *) module fv_reset_start (input logic i_rst_n); endmodule\n", encoding="utf-8")
    src = " ".join(p.as_posix() for p in sources(rtl, two) + [d / "wrap.sv"])
    ys = ["plugin -i slang", f"read_slang --top {wrap} {par} -D VLSIT_SYNTHESIS {src}",
          f"read_verilog -formal {(SVA / 'fv_reset_start.v').as_posix()}", f"hierarchy -check -top {wrap}", "proc", "flatten",
          "opt_clean", "setundef -undriven -anyseq", "clk2fflogic" if two else "async2sync", "chformal -lower", "opt_clean",
          "tee -q -o props.txt select -list t:$assert", "tee -q -o assume.txt select -list t:$assume", "write_rtlil design.il"]
    (d / "load.ys").write_text("\n".join(ys) + "\n")
    t = time.time()
    r = subprocess.run(["yosys", "-Q", "-T", "-l", "load.log", "-s", "load.ys"], cwd=d, capture_output=True, text=True)
    n = len((d / "props.txt").read_text().split()) if r.returncode == 0 else 0
    want = sum(k != "assume" for _, k in props)
    na = len((d / "assume.txt").read_text().split()) if r.returncode == 0 else 0
    wa = sum(k == "assume" for _, k in props) + len(re.findall(r"^\s*fv_reset_start ", text, re.M))
    ok = r.returncode == 0 and n == want and na == wa
    print(f"{'OK  ' if ok else 'FAIL'} load {name}: {n}/{want} assertions and covers, {na}/{wa} assumptions, {time.time()-t:.0f} s"
          + ("" if ok else "\n" + (r.stderr or r.stdout)[-1500:]), flush=True)
    return ok, props


def split(bd, name, labs):
    """One AIGER file per property.  Lowering drops the labels, so the cell is found by its source line."""
    d = bd / name
    lines = (d / "wrap.sv").read_text(encoding="utf-8").splitlines()
    # abc judges every AIGER output, so the design outputs must not be exported: only the property may stay
    ys = ["read_rtlil design.il", "delete -output o:*", "opt_clean", "techmap", "dffunmap", "opt_clean", "design -save all"]
    def line(lab):
        n = [i for i, s in enumerate(lines, 1) if f"begin {lab}: assert " in s]
        if len(n) != 1:
            raise SystemExit(f"{name}: {lab} is on {len(n)} lines")
        return n
    for lab in labs:
        (d / f"{lab}.aig").unlink(missing_ok=True)
        n = line(lab)
        ys += ["design -load all"]
        for x in LEMMAS.get((name, lab), []):
            ys += [f"select -assert-count 1 t:$assert a:src=wrap.sv:{line(x)[0]}.* %i",
                   f"chformal -assert2assume t:$assert a:src=wrap.sv:{line(x)[0]}.* %i"]
        ys += [f"select -assert-count 1 t:$assert a:src=wrap.sv:{n[0]}.* %i",
               f"delete t:$assert a:src=wrap.sv:{n[0]}.* %d", "select -assert-count 1 t:$assert", "opt_clean", "aigmap",
               "opt_clean", f"write_aiger -zinit {lab}.aig"]
    (d / "split.ys").write_text("\n".join(ys) + "\n")
    r = subprocess.run(["yosys", "-Q", "-T", "-q", "-s", "split.ys"], cwd=d, capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(f"{name}: no AIGER file\n{(r.stderr or r.stdout)[-800:]}")
    for lab in labs:
        with open(d / f"{lab}.aig", "rb") as h:
            f = h.readline().split()                     # aig M I L O A B C
        if [int(x) for x in f[4:5] + f[6:7]] != [0, 1]:
            raise SystemExit(f"{name}: {lab}.aig does not hold exactly one property: {f}")


def check(bd, name, lab, kind, timeout):
    d, t = bd / name, time.time()
    # scorr speeds up the proofs; it turns a constant output into "undecided", so that case runs again without it
    o = ""
    for pre in ("strash; scorr", "strash"):
        try:
            o += subprocess.run(["yosys-abc", "-c", f"read_aiger {lab}.aig; fold; {pre}; pdr -T {timeout}; write_cex -a {lab}.cex"],
                                cwd=d, capture_output=True, text=True, timeout=timeout + 60).stdout
        except subprocess.TimeoutExpired:
            pass
        if "asserted in frame" in o or "Property proved" in o:
            break
    (d / f"{lab}.log").write_text(o)
    f = re.search(r"asserted in frame (\d+)", o)
    res = "HIT" if f else "PROOF" if "Property proved" in o else "UNDECIDED"
    st = {"assert": {"HIT": "FAILED", "PROOF": "PROVEN"}, "cover": {"HIT": "COVERED", "PROOF": "UNREACHABLE"}}[kind].get(res, res)
    return name, lab, kind, st, f[1] if f else "", round(time.time() - t, 1), ""


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--build-dir", required=True)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--timeout", type=int, default=300)
    ap.add_argument("--only", default="")
    ap.add_argument("--skip-covers", action="store_true")
    ap.add_argument("--rtl", type=pathlib.Path, default=rt.RTL)
    ap.add_argument("--out")
    ap.add_argument("action", choices=("load", "prove"))
    a = ap.parse_args()
    bd = pathlib.Path(a.build_dir).resolve()
    names = [n for n in RUNS if a.only in n] or list(RUNS)
    with cf.ThreadPoolExecutor(a.jobs) as ex:
        loaded = dict(zip(names, ex.map(lambda n: load(bd, n, a.rtl.resolve()), names)))
        if not all(ok for ok, _ in loaded.values()):
            return 1
        if a.action == "load":
            return 0
        todo = [(n, lab, k) for n in names for lab, k in loaded[n][1] if k != "assume" and not (a.skip_covers and k == "cover")
                and (a.only in n or a.only in lab)]
        need = {(n, x) for n, lab, _ in todo for x in all_lemmas(n, lab)} - {(n, lab) for n, lab, _ in todo}
        todo += [(n, x, "assert") for n, x in sorted(need)]
        list(ex.map(lambda n: split(bd, n, [lab for m, lab, _ in todo if m == n]), {n for n, _, _ in todo}))
        rows = []
        for f in cf.as_completed([ex.submit(check, bd, *x, a.timeout) for x in todo]):
            rows.append(f.result())
            print("%-8s %-16s %-6s %-11s frame %-4s %6s s %s" % rows[-1], flush=True)
    done = {(r[0], r[1]): r[3] for r in rows}
    for i, r in enumerate(rows):
        lem = all_lemmas(r[0], r[1])
        if lem and r[3] == "PROVEN":
            bad = sorted(x for x in lem if done.get((r[0], x)) != "PROVEN")
            rows[i] = r[:3] + (("UNDECIDED",) if bad else (r[3],)) + r[4:6] + (
                ("lemma not proven: " + " ".join(bad)) if bad else "with lemmas " + " ".join(sorted(lem)),)
    rows.sort(key=lambda r: [(n, lab) for n, lab, _ in todo].index((r[0], r[1])))
    if a.out:
        with open(a.out, "w", newline="") as h:
            csv.writer(h).writerows([("run", "property", "kind", "status", "frame", "seconds", "note")] + rows)
    good = sum(r[3] in ("PROVEN", "COVERED") for r in rows)
    print(f"{good} of {len(rows)} as expected")
    return 0 if good == len(rows) else 1


if __name__ == "__main__":
    sys.exit(main())
