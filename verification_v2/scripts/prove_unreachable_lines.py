#!/usr/bin/env python3
"""Prove that the line points no test hits cannot be hit.

Input: logs/coverage/line_coverage_misses.csv of run_cov.py.  Every point of that file must match
one of the proofs below, otherwise the script fails.

Method: a marker output is added to a COPY of the RTL (build folder) in the branch of the point; SAT
(yosys-slang) proves that the marker is 0 for every input and EVERY two-state value of every flop,
reachable or not, without any assumption.  Markers in the neighbour branches are controls: the
solver must find a value 1 for each of them in the same run.
  ecnt  m_vlsit_csr_gpio.sv, else of the range check of counter 0 in the read mux: proven for each
        legal PARA_GPIO_ECNT_COUNT, 1 to 32.  The top connects PARA_PIN_NUM (legal 1 to 32) to it,
        which is checked in the source.  Controls: the then branch for 1 to 32, and the else
        branch for the illegal counts 0 and 33
  fsm   m_gpio_ctrl.sv, default branch of the lock FSM.  Controls: the branches IDLE and ARMED

Usage: prove_unreachable_lines.py --build-dir <dir> [--jobs 4] [--rtl <copy of rtl_v2>] [--only ecnt|fsm]
Exit code: 0 every point proven and every control refuted, 1 otherwise.
Tool: yosys (slang plugin) on PATH (OSS CAD Suite)."""
import argparse, concurrent.futures as cf, csv, pathlib, re, sys
import run_tb as rt
from prove_unreachable import yosys

CHUNKS = [range(0, 9), range(9, 18), range(18, 26), range(26, 34)]     # counts 0 to 33


def edit(text, rx, new, what):
    out, n = re.subn(rx, new, text, flags=re.M)
    if n != 1:
        raise SystemExit(f"{what}: {n} matches in the RTL, expected 1")
    return out


def line_of(text, rx, group):
    return text[:re.search(rx, text, re.M).start(group)].count("\n") + 1


def sat(bd, name, top, src, checks):
    """checks: {net[bit]: True when it must be proven 0, False when it must be refuted}"""
    ys = ["plugin -i slang", f"read_slang --top {top} -D VLSIT_SYNTHESIS " + " ".join(p.as_posix() for p in src),
          "proc", "flatten", "opt_clean", "setundef -undriven -anyseq", f"cd {top}"]
    for j, n in enumerate(checks):
        ys += [f"log @@{j}", f"sat -ignore_unknown_cells -prove {n} 1'0"]
    out, res = yosys(bd, name, "\n".join(ys) + "\n"), {}
    for part in re.split(r"^@@", out, flags=re.M)[1:]:
        n = list(checks)[int(re.match(r"\d+", part)[0])]
        res[n] = "proven" if "no model found: SUCCESS" in part else "refuted" if "model found: FAIL" in part else "?"
    return [(n, "proven" if want else "refuted", res.get(n, "?")) for n, want in checks.items()]


def sources(rtl, repl):
    design, _ = rt.read_filelist(rt.RTL / "filelist.f")
    base = rt.RTL.resolve()
    design = [rtl / p.resolve().relative_to(base) if p.resolve().is_relative_to(base) else p for p in design]
    return sorted(rt.CELLS.glob("VLSIT_CELL_*.sv")) + [repl.get(p.name, p) for p in design]


RX_ECNT = (r"^( *)if \(\(PARA_GPIO_ECNT_COUNT > 32'd0\) && \(PARA_GPIO_ECNT_COUNT <= LPARA_GPIO_ECNT_MAX_COUNT\)\)\n"
           r" *(w_rdata_nxt = w_gpio_ecnt_value\[0\];)\n")
RX_FSM = r"^ *(default): (w_fsm_lock_nxt_state = ENUM_ST_LOCK_IDLE;)$"


def ecnt(bd, rtl):
    """instrumented copy, line of the point, one (name, function) job per group of counts"""
    top = (rtl / "m_gpio_top.sv").read_text(encoding="utf-8")
    if len(re.findall(r"\bm_vlsit_csr_gpio\s*#", top)) != 1 or \
            not re.search(r"\bm_vlsit_csr_gpio\s*#\([^;]*?\.PARA_GPIO_ECNT_COUNT\s*\(PARA_PIN_NUM\)", top):
        raise SystemExit("ecnt: the top does not connect PARA_PIN_NUM to PARA_GPIO_ECNT_COUNT")
    t = (rtl / "csr/m_vlsit_csr_gpio.sv").read_text(encoding="utf-8")
    line = line_of(t, RX_ECNT, 1)
    t = edit(t, RX_ECNT, r"""\1if ((PARA_GPIO_ECNT_COUNT > 32'd0) && (PARA_GPIO_ECNT_COUNT <= LPARA_GPIO_ECNT_MAX_COUNT)) begin
\1  \2
\1  o_mark_then = 1'b1;
\1end
\1else
\1  o_mark_else = 1'b1;
""", "ecnt branch")
    t = edit(t, r"^( *w_rdata_nxt = '0;)$", r"\1 o_mark_then = 1'b0; o_mark_else = 1'b0;", "ecnt default")
    t = edit(t, r"^module m_vlsit_csr_gpio #\(([\s\S]*?)^\) *\(", lambda m: m[0] +
             "\n  output logic o_mark_then,\n  output logic o_mark_else,", "ecnt ports")
    new = bd / "mark_m_vlsit_csr_gpio.sv"
    new.write_text(t, encoding="utf-8")
    src = [p for p in sources(rtl, {"m_vlsit_csr_gpio.sv": new}) if not p.name.startswith("m_gpio_")]
    jobs = []
    for k, ch in enumerate(CHUNKS):
        w = bd / f"wrap{k}.sv"
        w.write_text(f"module wrap(output logic [33:0] o_then, o_else);\n" + "".join(
            f"  m_vlsit_csr_gpio #(.PARA_GPIO_ECNT_COUNT(32'd{c})) u{c} (.o_mark_then(o_then[{c}]), .o_mark_else(o_else[{c}]));\n"
            for c in ch) + "endmodule\n")
        chk = {f"o_else[{c}]": 1 <= c <= 32 for c in ch} | {f"o_then[{c}]": False for c in ch if 1 <= c <= 32}
        jobs.append((f"ecnt counts {ch[0]} to {ch[-1]}", lambda k=k, w=w, chk=chk: sat(bd, f"ecnt{k}", "wrap", src + [w], chk)))
    return ("m_vlsit_csr_gpio.sv", line, "else"), jobs


def fsm(bd, rtl):
    t = (rtl / "m_gpio_ctrl.sv").read_text(encoding="utf-8")
    line = line_of(t, RX_FSM, 1)
    t = edit(t, RX_FSM, r"default: begin \2 o_mark_default = 1'b1; end", "fsm default")
    for s in ("IDLE", "ARMED"):
        t = edit(t, rf"^( *ENUM_ST_LOCK_{s}: begin)$", rf"\1 o_mark_{s.lower()} = 1'b1;", f"fsm {s}")
    t = edit(t, r"^( *w_fsm_lock_nxt_state = reg_fsm_lock_current_state;)$",
             r"\1 o_mark_idle = 1'b0; o_mark_armed = 1'b0; o_mark_default = 1'b0;", "fsm first line")
    t = edit(t, r"^module m_gpio_ctrl #\(([\s\S]*?)^\) *\(", lambda m: m[0] +
             "\n  output logic o_mark_idle,\n  output logic o_mark_armed,\n  output logic o_mark_default,", "fsm ports")
    new = bd / "mark_m_gpio_ctrl.sv"
    new.write_text(t, encoding="utf-8")
    src = [p for p in sources(rtl, {"m_gpio_ctrl.sv": new}) if p.name not in ("m_gpio_top.sv", "m_vlsit_csr_gpio.sv")]
    chk = {"o_mark_default": True, "o_mark_idle": False, "o_mark_armed": False}
    return ("m_gpio_ctrl.sv", line, "case"), [("fsm lock", lambda: sat(bd, "fsm", "m_gpio_ctrl", src, chk))]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--build-dir", required=True)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--rtl", type=pathlib.Path, default=rt.RTL, help="RTL folder, for a mutant copy")
    ap.add_argument("--only", choices=("ecnt", "fsm"), help="one proof, for a mutant copy")
    a = ap.parse_args()
    bd = pathlib.Path(a.build_dir).resolve(); bd.mkdir(parents=True, exist_ok=True)
    open_pts = {(r["file"], int(r["line"]), r["kind"]) for r in
                csv.DictReader(open(rt.VDIR / "logs/coverage/line_coverage_misses.csv", newline=""))}
    bad, jobs, have = 0, [], set()
    for f in (ecnt, fsm):
        if a.only in (None, f.__name__):
            pt, js = f(bd, a.rtl.resolve())
            have.add(pt); jobs += js
    if not a.only and have != open_pts:
        bad += 1
        print(f"FAIL points without a proof: {sorted(open_pts - have)}; proofs without a point: {sorted(have - open_pts)}")
    with cf.ThreadPoolExecutor(a.jobs) as ex:
        for name, fut in [(n, ex.submit(j)) for n, j in jobs]:
            res = fut.result()
            wrong = [r for r in res if r[1] != r[2]]
            bad += len(wrong)
            print(f"{'FAIL' if wrong else 'ok  '} {name}: proven 0 {sum(r[1] == r[2] == 'proven' for r in res)} of "
                  f"{sum(r[1] == 'proven' for r in res)}, controls refuted {sum(r[1] == r[2] == 'refuted' for r in res)} of "
                  f"{sum(r[1] == 'refuted' for r in res)}")
            for n, want, got in wrong:
                print(f"       {n}: expected {want}, got {got}")
    print(f"points {len(open_pts)}: " + ", ".join(f"{f}:{l} ({k})" for f, l, k in sorted(open_pts)))
    print("RESULT: " + ((f"proof {a.only} only: proven" if a.only else "every point proven unreachable") if not bad else f"{bad} FAILURES"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
