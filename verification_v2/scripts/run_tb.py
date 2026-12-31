#!/usr/bin/env python3
"""run_tb.py - build and run the GPIO 2.0 specification-based testbench (Icarus Verilog).

Commands
  build   --cfg CFG --branch synthesis|metastable|netlist
  run     --test T --cfg CFG --branch B --seed S [--fault F] [--vcd] [--vcd-scope all|dut|port|top]
  regress [--tests T1,T2] [--cfgs C1,C2] [--jobs N]     full regression of dv_spec 6.4
  faults  [--jobs N]                                    fault qualification of faults/fault_table.csv

Paths: every source path is relative to this verification folder (filelist_tb.f) or to
../rtl_v2 (filelist.f of the design); logs go to ./logs; build products go to --build-dir
(default ./build).  Tools: iverilog/vvp on PATH (OSS CAD Suite).
"""
import argparse, concurrent.futures as cf, csv, datetime, hashlib, os, pathlib, re, subprocess, sys

VDIR = pathlib.Path(__file__).resolve().parent.parent          # verification_v2
IPDIR = VDIR.parent                                             # 024_GPIO
RTL = IPDIR / "rtl_v2"
CELLS = IPDIR.parent / "000_Common" / "rtl_cells"
TOP = "tb_gpio_top"

# Configurations of VLSIT-GPIO-SPEC section 8 (parameter overrides of the second table)
BASE_OFF = dict(CNT_EN=0, DBNC_EN=0, WAKE_EN=0, EVT_EN=0, CAP_EN=0, DOUT_EN=0, LOCK_EN=0,
                SAFE_EN=0, OCHK_EN=0, APB_PAR_EN=0, CFG_CHK_EN=0, PM_NUM=0, PDMA_NUM=0, ALT_NUM=0)
CFGS = {
    "CFG-FULL": {},
    "CFG-BASE": dict(BASE_OFF),
    "CFG-MCU32": dict(PIN_NUM=32, CAP_EN=0, DOUT_EN=0, PDMA_NUM=0, SAFE_EN=0, OCHK_EN=0,
                      APB_PAR_EN=0, CFG_CHK_EN=0),
    "CFG-CAM16": dict(PIN_NUM=24, CAP_W=16, CAP_LSB=8, CAP_DEPTH=8, CNT_EN=0, DBNC_EN=0, WAKE_EN=0,
                      EVT_EN=0, DOUT_EN=0, LOCK_EN=0, SAFE_EN=0, OCHK_EN=0, APB_PAR_EN=0,
                      CFG_CHK_EN=0, PM_NUM=0, ALT_NUM=0),
    "CFG-MIN1": dict(BASE_OFF, PIN_NUM=1),
    # verification only, not in specification section 8: every option on 32 pins
    "CFG-ALL32": dict(PIN_NUM=32),
    "CFG-SAFE16": dict(PIN_NUM=16, CAP_EN=0, DOUT_EN=0, PDMA_NUM=0, IRQ_PINS=0x00FF, DBNC_PINS=0x00FF,
                       CNT_PINS=0x000F, OE_BOOT=0xC000, OUT_BOOT=0xC000, OD_BOOT=0x4000,
                       ALT_BOOT_LO=0x00000005, SYNC_STAGES=3),
}
# Safety levels (PARA_ASIL_TARGET): the five options of FORCED are built whatever their parameter says
CFGS["CFG-ASILB"] = dict(ASIL_TARGET=1)
CFGS["CFG-ASILD"] = dict(ASIL_TARGET=2)
CFGS["CFG-ASILD32"] = dict(ASIL_TARGET=2, PIN_NUM=32, SYNC_STAGES=3, LOCK_EN=0, SAFE_EN=0, OCHK_EN=0,
                           APB_PAR_EN=0, CFG_CHK_EN=0)
CFGS["CFG-ASILB1"] = dict(BASE_OFF, PIN_NUM=1, ASIL_TARGET=1)
FORCED = ("LOCK_EN", "SAFE_EN", "OCHK_EN", "APB_PAR_EN", "CFG_CHK_EN")


def tb_param(k):
    """Testbench parameter that carries PARA_<k>."""
    return f"P_{k}_SET" if k in FORCED else f"P_{k}"


ALL_TESTS = ["t_reg_apb_access", "t_out_drive_atomic", "t_irq_trigger_types", "t_sys_irq_counters",
             "t_glitch_debounce_wake", "t_pattern_match", "t_capture_dma", "t_dout_pin_dma",
             "t_lock_cfgchk", "t_alt_safe", "t_ochk_loopback", "t_apb_parity", "t_boot_caps",
             "t_reset_events", "t_pin_sweep_in", "t_pin_sweep_out", "t_cnt_carry", "t_upset_recovery",
             "t_dbnc_presc", "t_opt_cross", "t_set_clear_race", "t_cnt_long", "t_upset_sweep", "t_clk_ratio"]
# configuration-specific tests (dv_spec 6.4)
CFG_TESTS = {
    "CFG-FULL": ALL_TESTS,
    "CFG-SAFE16": ["t_boot_caps", "t_alt_safe", "t_apb_parity", "t_lock_cfgchk", "t_glitch_debounce_wake",
                   "t_irq_trigger_types", "t_sys_irq_counters", "t_reg_apb_access", "t_reset_events",
                   "t_pin_sweep_in", "t_pin_sweep_out", "t_cnt_carry", "t_upset_recovery",
                   "t_dbnc_presc", "t_opt_cross", "t_set_clear_race", "t_cnt_long", "t_upset_sweep",
                   "t_clk_ratio"],
    "CFG-MCU32": ["t_reg_apb_access", "t_out_drive_atomic", "t_irq_trigger_types", "t_sys_irq_counters",
                  "t_glitch_debounce_wake", "t_pattern_match", "t_lock_cfgchk", "t_alt_safe", "t_boot_caps",
                  "t_reset_events", "t_pin_sweep_in", "t_pin_sweep_out", "t_cnt_carry", "t_opt_cross",
                  "t_cnt_long"],
    "CFG-CAM16": ["t_capture_dma", "t_dout_pin_dma", "t_reg_apb_access", "t_reset_events"],
    "CFG-BASE": ["t_reg_apb_access", "t_out_drive_atomic", "t_irq_trigger_types", "t_reset_events"],
    "CFG-MIN1": ["t_reg_apb_access", "t_out_drive_atomic", "t_irq_trigger_types", "t_reset_events"],
    "CFG-ALL32": ["t_reg_apb_access", "t_boot_caps", "t_alt_safe", "t_ochk_loopback", "t_lock_cfgchk",
                  "t_apb_parity", "t_capture_dma", "t_dout_pin_dma", "t_reset_events", "t_pin_sweep_out",
                  "t_cnt_carry", "t_upset_recovery", "t_opt_cross", "t_set_clear_race", "t_upset_sweep"],
}
SFTY_TESTS = ["t_sfty_ctrl", "t_sfty_fault", "t_sfty_quiet", "t_sfty_load", "t_sfty_race",
              "t_sfty_safe_ctl"]
CFG_TESTS["CFG-ASILB"] = ALL_TESTS + SFTY_TESTS
CFG_TESTS["CFG-ASILD"] = ALL_TESTS + SFTY_TESTS
CFG_TESTS["CFG-ASILD32"] = CFG_TESTS["CFG-ALL32"] + SFTY_TESTS
CFG_TESTS["CFG-ASILB1"] = CFG_TESTS["CFG-MIN1"] + SFTY_TESTS
META_SEEDS = [1, 2, 3]
# gate-level netlist (yosys, generic gates, no delays): the tests that need no deposit into a flop
NETLIST_TESTS = {
    "CFG-FULL": ["t_reg_apb_access", "t_out_drive_atomic", "t_irq_trigger_types", "t_glitch_debounce_wake",
                 "t_pattern_match", "t_capture_dma", "t_dout_pin_dma", "t_alt_safe", "t_ochk_loopback",
                 "t_apb_parity", "t_boot_caps", "t_reset_events", "t_pin_sweep_in", "t_pin_sweep_out",
                 "t_opt_cross", "t_clk_ratio"],
    "CFG-SAFE16": ["t_boot_caps", "t_alt_safe", "t_apb_parity", "t_reg_apb_access", "t_reset_events",
                   "t_opt_cross"],
}


def read_filelist(path):
    out, incs = [], []
    for line in path.read_text().splitlines():
        line = line.split("//")[0].strip()
        if not line:
            continue
        if line.startswith("+incdir+"):
            incs.append((path.parent / line[len("+incdir+"):]).resolve())
        else:
            out.append((path.parent / line).resolve())
    return out, incs


def build_dir(args, cfg, branch):
    d = pathlib.Path(args.build_dir).resolve() / f"{cfg}__{branch}"
    d.mkdir(parents=True, exist_ok=True)
    return d


def build(args, cfg, branch):
    d = build_dir(args, cfg, branch)
    vvp = d / "sim.vvp"
    design, _ = read_filelist(RTL / "filelist.f")
    tbf, incs = read_filelist(VDIR / "filelist_tb.f")
    if branch == "netlist":
        net, ys = d / "netlist.v", d / "netlist.ys"
        src = [p.as_posix() for p in sorted(CELLS.glob("VLSIT_CELL_*.sv")) + design]
        ys.write_text(f"plugin -i slang\nread_slang --top m_gpio_top -D VLSIT_SYNTHESIS "
                      f"{' '.join(f'-G PARA_{k}={v}' for k, v in CFGS[cfg].items())} {' '.join(src)}\n"
                      f"synth -flatten -top m_gpio_top\nstat\nwrite_verilog -noattr {net.as_posix()}\n")
        r = subprocess.run(["yosys", "-q", "-l", str(d / "netlist.log"), "-s", str(ys)], capture_output=True, text=True)
        if r.returncode != 0:
            raise SystemExit(f"synthesis failed: {cfg} (see {d / 'netlist.log'})\n{r.stderr[-1500:]}")
        design = [net]
    cmd = ["iverilog", "-g2012", "-s", TOP, "-o", str(vvp)]
    for i in incs:
        cmd.append(f"-I{i}")
    for k, v in CFGS[cfg].items():
        cmd.append(f"-P{TOP}.{tb_param(k)}={v}")
    cmd.append(f'-P{TOP}.P_CFG_NAME="{cfg}"')
    if branch == "synthesis":
        cmd.append("-DVLSIT_SYNTHESIS")
        cmd += [str(p) for p in sorted(CELLS.glob("VLSIT_CELL_*.sv"))]
    if branch == "netlist":
        cmd += ["-DVLSIT_SYNTHESIS", "-DTB_NETLIST", "-DTB_NO_PROBES"]
    cmd += [str(p) for p in design] + [str(p) for p in tbf]
    if getattr(args, "defines", None):
        cmd += [f"-D{x}" for x in args.defines]
    r = subprocess.run(cmd, capture_output=True, text=True)
    (d / "build.log").write_text(" ".join(cmd) + "\n" + r.stdout + r.stderr)
    if r.returncode != 0:
        print(r.stdout + r.stderr)
        raise SystemExit(f"build failed: {cfg} {branch} (see {d / 'build.log'})")
    return vvp


def log_name(test, cfg, branch, seed, fault=None):
    s = f"{test}__{cfg}__{branch}__s{seed}"
    if fault:
        s += f"__{fault}"
    return s


def run_one(args, test, cfg, branch, seed, fault=None, vcd=False, vcd_scope="all", logdir=None):
    vvp = build_dir(args, cfg, branch) / "sim.vvp"
    logdir = pathlib.Path(logdir or (VDIR / "logs"))
    logdir.mkdir(parents=True, exist_ok=True)
    name = log_name(test, cfg, branch, seed, fault)
    cmd = ["vvp", "-n", str(vvp), f"+TEST={test}", f"+SEED={seed}"]
    if branch == "metastable":
        cmd += [f"+AFIFO_MSYNC_SEED={seed}", "+AFIFO_MSYNC_EN=1", f"+RSTSYNC_MSYNC_SEED={seed}", "+RSTSYNC_MSYNC_EN=1"]
    if fault:
        cmd.append(f"+FAULT={fault}")
    if vcd:
        wdir = VDIR / "waveforms_tc"
        wdir.mkdir(exist_ok=True)
        cmd += [f"+VCD={wdir / (name + '.vcd')}", f"+VCD_SCOPE={vcd_scope}"]
    cmd += list(getattr(args, "plusargs", None) or [])
    t0 = datetime.datetime.now()
    r = subprocess.run(cmd, capture_output=True, text=True, cwd=str(VDIR))
    txt = r.stdout + r.stderr
    hdr = f"# command: {' '.join(cmd)}\n# date: {t0.isoformat(timespec='seconds')}\n# exit: {r.returncode}\n"
    (logdir / (name + ".log")).write_text(hdr + txt)
    lines = [l for l in txt.splitlines() if l.strip()]
    passed = (r.returncode == 0 and any("RESULT: PASS" in l for l in lines)
              and any(l.startswith("assertion failures: 0, assertions never exercised: 0") for l in lines))
    first_fail = next((l for l in lines if "CHECK FAIL" in l or "ASSERT FAIL" in l or "TB ERROR" in l
                       or "NEVER-EXERCISED" in l or "NOT-EXECUTED" in l), "")
    return dict(test=test, cfg=cfg, branch=branch, seed=seed, fault=fault or "", passed=passed,
                rc=r.returncode, log=str((logdir / (name + ".log")).relative_to(VDIR)) if str(logdir).startswith(str(VDIR)) else str(logdir / (name + ".log")),
                first_fail=first_fail, text=txt)


def jobs_for_regression(args):
    cfgs = args.cfgs.split(",") if args.cfgs else list(CFG_TESTS)
    jobs = []
    for cfg in cfgs:
        tests = CFG_TESTS[cfg]
        if args.tests:
            tests = [t for t in tests if t in args.tests.split(",")]
        for t in tests:
            jobs.append((t, cfg, "synthesis", 1))
            seeds = META_SEEDS if cfg in ("CFG-FULL", "CFG-MCU32", "CFG-ASILB", "CFG-ASILD") or args.all_seeds else [1]
            for s in seeds:
                jobs.append((t, cfg, "metastable", s))
    for cfg, tests in NETLIST_TESTS.items():
        if cfg in cfgs:
            jobs += [(t, cfg, "netlist", 1) for t in tests if not args.tests or t in args.tests.split(",")]
    return jobs


def cmd_regress(args):
    jobs = jobs_for_regression(args)
    with cf.ThreadPoolExecutor(max_workers=args.jobs) as ex:
        for b in [ex.submit(build, args, c, br) for c, br in sorted({(j[1], j[2]) for j in jobs})]:
            b.result()
    res = []
    with cf.ThreadPoolExecutor(max_workers=args.jobs) as ex:
        futs = [ex.submit(run_one, args, *j) for j in jobs]
        for f in cf.as_completed(futs):
            r = f.result()
            res.append(r)
            print(f"{'PASS' if r['passed'] else 'FAIL'} {r['test']:24s} {r['cfg']:11s} {r['branch']:10s} s{r['seed']}  {r['first_fail'][:110]}")
    res.sort(key=lambda r: (r["cfg"], r["test"], r["branch"], r["seed"]))
    out = VDIR / "logs" / "regression_summary.csv"
    with out.open("w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["test", "config", "branch", "seed", "result", "exit", "log", "first_failure"])
        for r in res:
            w.writerow([r["test"], r["cfg"], r["branch"], r["seed"], "PASS" if r["passed"] else "FAIL",
                        r["rc"], r["log"], r["first_fail"]])
    n = sum(r["passed"] for r in res)
    print(f"regression: {n}/{len(res)} passed; summary {out}")
    return 0 if n == len(res) else 1


def sha(p):
    return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()[:16]


def cmd_faults(args):
    tab = VDIR / "faults" / "fault_table.csv"
    rows = list(csv.DictReader(tab.open()))
    for cfg in sorted({r["config"] for r in rows}):
        build(args, cfg, "synthesis")
    flog = VDIR / "logs" / "faults"
    res = {}
    with cf.ThreadPoolExecutor(max_workers=args.jobs) as ex:
        futs = {ex.submit(run_one, args, r["testcase"], r["config"], "synthesis", 1, r["fault_id"], False,
                          "all", flog): r for r in rows}
        for f in cf.as_completed(futs):
            r = futs[f]
            res[r["fault_id"]] = f.result()
    for r in rows:
        o = res[r["fault_id"]]
        hits = sorted(set(re.findall(r"CHECK FAIL @\S+ cyc=\d+ (\S+):", o["text"])) |
                      set(m.split(":")[0].strip() for m in re.findall(r"ASSERT FAIL @\S+: (.+)", o["text"])))
        exp = r["expected_detecting_check"]
        detected = (not o["passed"]) and any(exp.split()[0] in h for h in hits)
        r["actual_detecting_checks"] = "; ".join(hits) if hits else ("none" if o["passed"] else o["first_fail"][:80])
        r["run_result"] = "FAIL (fault detected)" if not o["passed"] else "PASS (fault survived)"
        r["verdict"] = "DETECTED by expected check" if detected else ("DETECTED by other check" if not o["passed"] else "SURVIVED")
        r["log"] = o["log"]
        print(f"{r['fault_id']:22s} {r['testcase']:24s} expected {exp:10s} -> {r['verdict']}")
    with tab.open("w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["build", "run", "regress", "faults"])
    ap.add_argument("--test"); ap.add_argument("--cfg", default="CFG-FULL")
    ap.add_argument("--branch", default="synthesis", choices=["synthesis", "metastable", "netlist"])
    ap.add_argument("--seed", type=int, default=1); ap.add_argument("--fault")
    ap.add_argument("--vcd", action="store_true"); ap.add_argument("--vcd-scope", default="all")
    ap.add_argument("--tests"); ap.add_argument("--cfgs"); ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--all-seeds", action="store_true")
    ap.add_argument("--build-dir", default=str(VDIR / "build"))
    ap.add_argument("--define", dest="defines", action="append")
    ap.add_argument("--plusarg", dest="plusargs", action="append")
    ap.add_argument("--no-build", action="store_true")
    a = ap.parse_args()
    if a.cmd == "build":
        build(a, a.cfg, a.branch); return 0
    if a.cmd == "run":
        if not a.no_build:
            build(a, a.cfg, a.branch)
        r = run_one(a, a.test, a.cfg, a.branch, a.seed, a.fault, a.vcd, a.vcd_scope)
        print(r["text"][-3000:])
        print(f"{'PASS' if r['passed'] else 'FAIL'}: {r['log']}")
        return 0 if r["passed"] else 1
    if a.cmd == "regress":
        return cmd_regress(a)
    if a.cmd == "faults":
        return cmd_faults(a)


if __name__ == "__main__":
    sys.exit(main())
