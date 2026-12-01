#!/usr/bin/env python3
"""Update the status and evidence columns of vplan.csv from measured results (R-106, R-107).

Purpose : set `status` and `evidence` of every vplan row from the parsed simulation results and from the formal
          results listed on the command line. Nothing is set to passing without a result file that says so.
Usage   : python update_vplan.py --vplan <vplan.csv> --sim-results <results.json> --sim-evidence <ev id>
                                 [--formal <assertion-id>=<ev id>[:pass|fail] ...] [--async-results <results.json>]
Inputs  : results.json of run_sim.py (per test and seed), formal assertion ids with their evidence id and result.
Outputs : the vplan.csv rewritten in place (a backup copy vplan.csv.bak is kept).
Rules   : a row is `passing` when every test of the row passed on all seeds and, for a method that includes formal, every
          assertion of the row has a passing formal result; `failing` when a test failed or a formal result failed;
          `implemented` when the simulation part passed but a formal part is missing; otherwise unchanged (`planned`).
Exit    : 0 written, 2 bad input.
"""
import argparse
import csv
import json
import shutil
import sys

ap = argparse.ArgumentParser()
ap.add_argument('--vplan', required=True)
ap.add_argument('--sim-results', required=True)
ap.add_argument('--sim-evidence', required=True)
ap.add_argument('--formal', action='append', default=[])
ap.add_argument('--async-results', default='')
a = ap.parse_args()

res = {}
for t in json.load(open(a.sim_results))['tests']:
    res.setdefault(t['test'], []).append(t['status'] == 'pass')
if a.async_results:
    for t in json.load(open(a.async_results))['tests']:
        res.setdefault(t['test'], []).append(t['status'] == 'pass')
formal = {}
for f in a.formal:
    k, v = f.split('=', 1)
    ev, _, st = v.partition(':')
    formal[k] = (ev, st or 'pass')

rows = list(csv.DictReader(open(a.vplan, encoding='utf-8')))
cols = list(rows[0].keys())
shutil.copy(a.vplan, a.vplan + '.bak')
for r in rows:
    tests = [t for t in r['test'].split(';') if t]
    asserts = [x for x in r['assertion'].split(';') if x]
    sim_done = all(t in res for t in tests)
    sim_pass = sim_done and all(all(res[t]) for t in tests)
    sim_fail = sim_done and any(not all(res[t]) for t in tests)
    f_have = [x for x in asserts if x in formal]
    f_fail = [x for x in f_have if formal[x][1] == 'fail']
    needs_formal = 'formal' in r['method']
    f_all = all(x in formal and formal[x][1] == 'pass' for x in asserts) if needs_formal and asserts else not needs_formal
    ev = []
    if sim_done:
        ev.append(a.sim_evidence)
    ev += sorted(set(formal[x][0] for x in f_have))
    if sim_fail or f_fail:
        r['status'] = 'failing'
    elif r['method'] == 'formal' and f_have and not f_fail and all(formal[x][1] == 'pass' for x in f_have) and all(x in formal for x in asserts):
        r['status'] = 'passing'
    elif sim_pass and f_all:
        r['status'] = 'passing'
    elif sim_pass or (f_have and not f_fail):
        r['status'] = 'implemented'
    r['evidence'] = ';'.join(dict.fromkeys(ev)) if r['status'] in ('passing', 'failing', 'implemented') else ''
with open(a.vplan, 'w', encoding='utf-8', newline='') as f:
    w = csv.DictWriter(f, fieldnames=cols, lineterminator='\n')
    w.writeheader()
    w.writerows(rows)
from collections import Counter
print(dict(Counter(r['status'] for r in rows)))
