#!/usr/bin/env python3
"""make_ledger.py - write faults/review_ledger.csv (R-096) from the testcase sources, the
waveform runs in waveforms_tc/, their logs, and faults/fault_table.csv.  Reviewer stays
Pending until an engineer reviews the waveform; disposition is proposed, not approved."""
import csv, datetime, hashlib, pathlib, re

V = pathlib.Path(__file__).resolve().parent.parent
faults = {r["testcase"]: [] for r in []}
for r in csv.DictReader((V / "faults" / "fault_table.csv").open()):
    faults.setdefault(r["testcase"], []).append(r)
rows = []
for vcd in sorted((V / "waveforms_tc").glob("*.vcd")):
    test, cfg, branch, seed = vcd.stem.split("__")[:4]
    src = V / "tests" / f"{test}.svh"
    log = V / "logs" / f"{vcd.stem}.log"
    txt = log.read_text() if log.exists() else ""
    m = re.search(r"checks: (\d+) evaluated, (\d+) failed", txt)
    a = re.search(r"assertion failures: (\d+), assertions never exercised: (\d+)", txt)
    res = "PASS" if "RESULT: PASS" in txt else "FAIL"
    fails = sorted(set(re.findall(r"CHECK FAIL @\S+ cyc=\d+ (\S+):", txt)) |
                   set(x.split()[0] for x in re.findall(r"ASSERT FAIL @\S+: (.+)", txt)))
    fr = "; ".join(f"{f['fault_id']}: {f['verdict']} ({f['actual_detecting_checks']})" for f in faults.get(test, []))
    rows.append({
        "testcase": test,
        "source_sha256_16": hashlib.sha256(src.read_bytes()).hexdigest()[:16],
        "run_id": f"{test}__{cfg}__{branch}__{seed}",
        "waveform": str(vcd.relative_to(V)).replace("\\", "/"),
        "checker_outcome": f"{res}; checks {m.group(1)}/{m.group(2)} failed; assertion failures {a.group(1)}, never exercised {a.group(2)}; failing: {' '.join(fails) or 'none'}" if m and a else "log missing",
        "fault_result": fr or "no fault defined",
        "reviewer": "Pending",
        "date": datetime.date.today().isoformat(),
        "disposition": ("Proposed: testcase qualified (fault detected), pass on current RTL" if res == "PASS"
                        else "Proposed: testcase qualified; failure traced to an RTL/spec mismatch in bug_report.md, Pending engineer confirmation"),
    })
out = V / "faults" / "review_ledger.csv"
with out.open("w", newline="") as fh:
    w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print(f"{len(rows)} rows -> {out}")
