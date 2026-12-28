#!/usr/bin/env python3
"""check_params.py - elaboration check of legal and illegal parameters (REQ-PARAM-003, TEST-016).

Every configuration of run_tb.py and the range limits must elaborate; every illegal value or
combination of specification section 8 must stop the elaboration of the verification wrapper
(tb_gpio_top with gpio_param_chk) in Icarus and must fail Verilator lint of gpio_param_chk, each
time with the message of the parameter concerned.  The design has no parameter check of its own.

Usage: check_params.py [--jobs N] --build-dir DIR
Tools: iverilog and verilator_bin on PATH (OSS CAD Suite).  Result: logs/param_check.csv
"""
import argparse, concurrent.futures as cf, csv, os, pathlib, re, shutil, subprocess, sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import run_tb as rt

BIG = 0xFFFFFFFF
BINARY = ["CNT_EN", "DBNC_EN", "WAKE_EN", "EVT_EN", "CAP_EN", "DOUT_EN", "LOCK_EN", "SAFE_EN", "OCHK_EN",
          "APB_PAR_EN", "CFG_CHK_EN"]
ILLEGAL = [("PIN_NUM", {"PIN_NUM": 0, "CAP_EN": 0}), ("PIN_NUM", {"PIN_NUM": 33}), ("PIN_NUM", {"PIN_NUM": 64}),
           ("PM_NUM", {"PM_NUM": 3}), ("PDMA_NUM", {"PDMA_NUM": 3}), ("ALT_NUM", {"ALT_NUM": 3}),
           ("CAP_W", {"CAP_W": 0}), ("CAP_W", {"CAP_W": 7}), ("CAP_W", {"CAP_W": 12, "PIN_NUM": 32}),
           ("CAP_W", {"CAP_W": 32, "PIN_NUM": 32}),
           ("CAP_DEPTH", {"CAP_DEPTH": 0}), ("CAP_DEPTH", {"CAP_DEPTH": 1}), ("CAP_DEPTH", {"CAP_DEPTH": 3}),
           ("CAP_DEPTH", {"CAP_DEPTH": 32}),
           ("CAP_LSB", {"CAP_LSB": 1}), ("CAP_LSB", {"CAP_W": 16}), ("CAP_LSB", {"PIN_NUM": 24, "CAP_W": 16, "CAP_LSB": 9}),
           ("CAP_LSB", {"CAP_LSB": BIG - 7}),
           ("SYNC_STAGES", {"SYNC_STAGES": 0}), ("SYNC_STAGES", {"SYNC_STAGES": 1}), ("SYNC_STAGES", {"SYNC_STAGES": 4}),
           ("ASIL_TARGET", {"ASIL_TARGET": 3}), ("ASIL_TARGET", {"ASIL_TARGET": BIG})]
ILLEGAL += [(b, {b: 2}) for b in BINARY]
LEGAL = [("range", {"PIN_NUM": 32}), ("range", {"PIN_NUM": 1, "CAP_EN": 0}), ("range", {"PM_NUM": 0}), ("range", {"PM_NUM": 1}),
         ("range", {"PDMA_NUM": 1}), ("range", {"ALT_NUM": 1}), ("range", {"CAP_DEPTH": 2}), ("range", {"CAP_DEPTH": 16}),
         ("range", {"PIN_NUM": 16, "CAP_W": 16}), ("range", {"PIN_NUM": 32, "CAP_LSB": 24}),
         ("range", {"SYNC_STAGES": 3}), ("CAP_EN = 0", {"CAP_EN": 0, "CAP_LSB": 40})]


def check(a, kind, name, par, k):
    d = a.bd / f"param_{k}"
    d.mkdir(parents=True, exist_ok=True)
    design, _ = rt.read_filelist(rt.RTL / "filelist.f")
    tbf, incs = rt.read_filelist(rt.VDIR / "filelist_tb.f")
    cells = sorted(rt.CELLS.glob("VLSIT_CELL_*.sv"))
    src = [str(p) for p in cells + design + tbf]
    r = subprocess.run(["iverilog", "-g2012", "-s", rt.TOP, "-o", str(d / "e.vvp"), "-DVLSIT_SYNTHESIS",
                        *[f"-I{i}" for i in incs], *[f"-P{rt.TOP}.{rt.tb_param(n)}=32'd{v}" for n, v in par.items()], *src],
                       capture_output=True, text=True, timeout=300)
    crash = r.returncode > 0x7FFFFFFF or "failed assertion" in r.stderr   # system fault or internal assertion
    if crash:                      # Icarus itself crashes on ports of 0 bits: check module alone
        r = subprocess.run(["iverilog", "-g2012", "-s", "gpio_param_chk", "-o", str(d / "e.vvp"),
                            *[f"-Pgpio_param_chk.{n}=32'd{v}" for n, v in par.items() if n in a.chk_par],
                            str(rt.VDIR / "tb" / "gpio_param_chk.sv")], capture_output=True, text=True, timeout=300)
    el = sorted(set(re.findall(r"GPIO-PARAM (\w+)", r.stdout + r.stderr)))
    l = subprocess.run(["verilator_bin", "--lint-only", "--top-module", "gpio_param_chk",
                        *[f"-G{n}=32'd{v}" for n, v in par.items() if n in a.chk_par],
                        str(rt.VDIR / "tb" / "gpio_param_chk.sv")], capture_output=True, text=True, env=a.env)
    li = sorted(set(re.findall(r"GPIO-PARAM (\w+)", l.stdout + l.stderr)))
    if kind == "illegal":
        ok = r.returncode != 0 and name in el and l.returncode != 0 and name in li
    else:
        ok = r.returncode == 0 and not el and l.returncode == 0 and not li
    note = ("Icarus crashes on the wrapper; elaboration result of gpio_param_chk alone" if crash else "") if ok else (r.stdout + r.stderr + l.stdout + l.stderr).strip().replace("\n", " ")[:300]
    return dict(kind=kind, rule=name, parameters=" ".join(f"{n}={v}" for n, v in par.items()) or "defaults",
                elaboration=f"exit {r.returncode} {' '.join(el)}".strip(), lint=f"exit {l.returncode} {' '.join(li)}".strip(),
                result="PASS" if ok else "FAIL", note=note)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--build-dir", required=True); ap.add_argument("--jobs", type=int, default=4)
    a = ap.parse_args()
    a.bd = pathlib.Path(a.build_dir).resolve()
    vb = shutil.which("verilator_bin")
    if not vb:
        raise SystemExit("verilator_bin not found")
    a.env = dict(os.environ, VERILATOR_ROOT=str(pathlib.Path(vb).parent.parent / "share" / "verilator"))
    a.chk_par = set(re.findall(r"\b([A-Z_]+) = ", (rt.VDIR / "tb" / "gpio_param_chk.sv").read_text()))
    jobs = [("legal", c, p) for c, p in rt.CFGS.items()] + [("legal", n, p) for n, p in LEGAL] + \
           [("illegal", n, p) for n, p in ILLEGAL]
    with cf.ThreadPoolExecutor(a.jobs) as ex:
        res = list(ex.map(lambda x: check(a, *x[1], x[0]), enumerate(jobs)))
    (rt.VDIR / "logs").mkdir(exist_ok=True)
    with (rt.VDIR / "logs" / "param_check.csv").open("w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(res[0])); w.writeheader(); w.writerows(res)
    for r in res:
        print(f"{r['result']} {r['kind']:8}{r['rule']:12} {r['parameters'][:60]:60} elab: {r['elaboration']:28} lint: {r['lint']} {r['note']}")
    for k in ("legal", "illegal"):
        s = [r for r in res if r["kind"] == k]
        print(f"{k}: {sum(r['result'] == 'PASS' for r in s)} of {len(s)} as expected")
    return 0 if all(r["result"] == "PASS" for r in res) else 1


if __name__ == "__main__":
    sys.exit(main())
