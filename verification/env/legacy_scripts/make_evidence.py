#!/usr/bin/env python3
"""Assemble the evidence bundle of a baseline run (R-112) and write its manifest with vlsit_verify_evidence.py.

Purpose : create sim/runs/ev_block_gpio_<run>/ with compile.log, sim.log (all run logs), assertions.csv, resource_usage.json,
          ai/provenance.json, then call the manifest and check commands of the verification-generator skill.
Usage   : python make_evidence.py --run <baseline run id> --python <python> --skill <skill folder>   (any working folder)
Inputs  : sim/runs/<run>/ (results.json, run logs), verification/ai/provenance.json, the RTL and the testbench for the compile log.
Outputs : the bundle folder; the printed result of `vlsit_verify_evidence.py check`.
Exit    : exit code of the check (0 pass, 1 findings, 2 bad input).
"""
import argparse
import csv
import json
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))           # verification/scripts
IP = os.path.abspath(os.path.join(HERE, '..', '..'))         # the IP folder (024_GPIO)
os.chdir(IP)
VR = 'verification'                                         # plan, tests, models, tb, env, formal, closure, ai
RR = 'sim/runs'                                             # run outputs
ap = argparse.ArgumentParser()
ap.add_argument('--run', required=True)
ap.add_argument('--python', default=sys.executable)
ap.add_argument('--skill', required=True)
ap.add_argument('--mut', default='', help='mutation run id (reads sim/runs/<id>_mutation_report.json)')
a = ap.parse_args()
run = os.path.join(RR, a.run)
ev = os.path.join(RR, 'ev_block_gpio_' + a.run)
os.makedirs(os.path.join(ev, 'ai'), exist_ok=True)
res = json.load(open(os.path.join(run, 'results.json')))['tests']

# compile log: compile once more into the bundle (the runner keeps the log only on error)
iv = shutil.which('iverilog') or r'C:\Tools\oss-cad-suite\bin\iverilog.exe'
env = dict(os.environ)
env['PATH'] = os.path.dirname(iv) + os.pathsep + r'C:\Tools\oss-cad-suite\lib' + os.pathsep + env.get('PATH', '')
files = ['m_legacy_lib_dff_rising_edge_async_reset_n.sv', 'm_legacy_lib_sync_rising_edge_async_reset_n.sv', 'm_legacy_gpio_misc.sv', 'm_legacy_gpio_int.sv', 'm_legacy_gpio_csr.sv', 'm_legacy_gpio_wrap.sv']
cmd = [iv, '-g2012', '-s', 'tb_gpio_replay', '-o', os.path.join(ev, 'sim.vvp')] + [os.path.join('rtl', f) for f in files] + [os.path.join(VR, 'tb', 'tb_gpio_replay.sv')]
ver = subprocess.run([iv, '-V'], capture_output=True, text=True, env=env)
ver_line = (ver.stdout or ver.stderr).splitlines()[0] if (ver.stdout or ver.stderr) else 'unknown'
r = subprocess.run(cmd, capture_output=True, text=True, env=env)
open(os.path.join(ev, 'compile.log'), 'w', encoding='utf-8').write('# ' + ' '.join(cmd) + '\n# exit %d\n# %s\n' % (r.returncode, ver_line) + r.stdout + r.stderr)
if os.path.exists(os.path.join(ev, 'sim.vvp')):
    os.remove(os.path.join(ev, 'sim.vvp'))

# sim.log and assertions.csv
rows = []
with open(os.path.join(ev, 'sim.log'), 'w', encoding='utf-8') as log:
    for t in res:
        d = os.path.join(run, '%s_s%d' % (t['test'], t['seed']))
        txt = open(os.path.join(d, 'run.log'), encoding='utf-8', errors='replace').read()
        log.write('===== %s seed %d =====\n%s\n' % (t['test'], t['seed'], txt))
        rows.append((t['test'], t['seed'], t['status'], len(re.findall(r'assertion a_', txt)), 0 if t['status'] == 'pass' else 1))
with open(os.path.join(ev, 'assertions.csv'), 'w', encoding='utf-8', newline='') as f:
    w = csv.writer(f, lineterminator='\n')
    w.writerow(['test', 'seed', 'status', 'assertion_failures_in_log', 'run_failed'])
    w.writerows(rows)
shutil.copy(os.path.join(run, 'resource_usage.json'), os.path.join(ev, 'resource_usage.json'))
shutil.copy(os.path.join(run, 'commands.txt'), os.path.join(ev, 'commands.txt'))
shutil.copy(os.path.join(VR, 'ai', 'provenance.json'), os.path.join(ev, 'ai', 'provenance.json'))
NL = chr(10)
open(os.path.join(ev, 'review.md'), 'w', encoding='utf-8').write(
    '# Review' + NL + NL + 'No review has been done. The artifacts of this bundle are AI-generated; an engineer or an independent AI agent '
    '(named with its model version) must review the results before G5 (R-244). Findings F-001 to F-003 are closed (verification/reports/findings.md); an AI review exists (review/GPIO_independent_verification_review_2026-11-22.md), no engineer review.' + NL)
os.makedirs(os.path.join(ev, 'coverage'), exist_ok=True)
tot = {}
for t in res:
    txt = open(os.path.join(run, '%s_s%d' % (t['test'], t['seed']), 'run.log'), encoding='utf-8', errors='replace').read()
    for l in txt.splitlines():
        if l.startswith('COV test'):
            for k, v in re.findall(r'(\w+)=(\d+)', l):
                tot[k] = tot.get(k, 0) + int(v)
with open(os.path.join(ev, 'coverage', 'functional.xml'), 'w', encoding='utf-8') as f:
    f.write('<coverage kind="functional-counters" note="testbench counters only; code coverage not measured; the plan bins are not all instrumented">' + NL)
    for k in sorted(tot):
        f.write('  <counter name="%s" hits="%d"/>' % (k, tot[k]) + NL)
    f.write('</coverage>' + NL)
if a.mut:
    mp = os.path.join(RR, a.mut + '_mutation_report.json')
    if os.path.exists(mp):
        mj = json.load(open(mp))
        os.makedirs(os.path.join(ev, 'mutation'), exist_ok=True)
        with open(os.path.join(ev, 'mutation', 'report.md'), 'w', encoding='utf-8') as f:
            f.write('# Mutation report' + NL + NL + '| Mutant | Fault | Status | Killed by |' + NL + '|---|---|---|---|' + NL)
            for x in mj:
                f.write('| %s | %s | %s | %s |' % (x['id'], x['desc'], x['status'], ', '.join(sorted(set(x['killed_by'])))) + NL)
            k = sum(1 for x in mj if x['status'] == 'killed')
            f.write(NL + 'Killed %d of %d.' % (k, len(mj)) + NL)
n_fail = sum(1 for t in res if t['status'] != 'pass')
sk = os.path.join(a.skill, 'scripts', 'vlsit_verify_evidence.py')
m = [a.python, sk, 'manifest', ev, '--level', 'block', '--project', 'VLSIT_OPEN_IP_CORE GPIO', '--artifact', 'm_legacy_gpio_wrap', '--version', '2.5',
     '--spec', 'spec/LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.7.docx', '--test', 'regression_' + a.run, '--simulator', 'Icarus Verilog',
     '--simulator-version', ver_line, '--uvm', 'N/A (no UVM)', '--os', 'Windows 11 (10.0.26300)', '--compile-option=-g2012', '--run-option=+VEC', '--run-option=+NAME',
     '--run-option=+OSCHALF', '--no-vip-reason', 'no qualified APB or DMA VIP available; local BFMs and an independent Python model (reference/vlsit_large_ip_verification.md)',
     '--seed', '1..5 per test', '--timeout-s', '300', '--compile', 'pass' if r.returncode == 0 else 'fail', '--simulation', 'fail' if n_fail else 'pass',
     '--assertions-total', '4', '--assertions-fired', '4', '--assertions-failed', str(sum(1 for x in rows if x[3] > 0)),
     '--coverage', 'functional=partial (instrumented bins only)', '--coverage', 'code=not measured', '--ai-used', '--ai-provenance', 'ai/provenance.json',
     '--ai-artifact', 'ai/provenance.json', '--reviewer', 'none yet (review pending, R-244)', '--force']
p = subprocess.run(m, capture_output=True, text=True)
print(p.stdout.strip()[-600:], p.stderr.strip()[-600:])
c = subprocess.run([a.python, sk, 'check', os.path.join(ev, 'manifest.json')], capture_output=True, text=True)
print(c.stdout.strip()[-1200:], c.stderr.strip()[-600:])
sys.exit(c.returncode)
