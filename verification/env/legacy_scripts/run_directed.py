#!/usr/bin/env python3
"""Run the directed testbenches of verification/tests/directed/<suite>/tests.json on the current RTL.

Purpose : compile each self-contained testbench with the RTL of rtl/ (Icarus Verilog), run it and read its TB_RESULT line.
          These suites were written for the DMA step (dma_gpio_to_mem, 13 tests) and the bug-fix step (bugfix, 9 tests); the
          baseline snapshots of those steps no longer exist, so only the current RTL is run (every test is expected to pass).
Usage   : python run_directed.py [--suite dma_gpio_to_mem|bugfix|all] [--run-id <id>]   (any working folder)
Inputs  : verification/tests/directed/<suite>/tests.json and its testbenches; rtl/*.sv; iverilog/vvp on PATH or in C:/Tools/oss-cad-suite/bin.
Outputs : sim/runs/<run-id>/<suite>/<test>/ (compile.log, sim.log), sim/runs/<run-id>/results.json; a table on stdout.
Exit    : 0 all pass, 1 a test failed, 2 bad input or tool missing.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
VER = os.path.abspath(os.path.join(HERE, '..', '..'))
IP = os.path.abspath(os.path.join(VER, '..'))
DIRECTED = os.path.join(VER, 'tests', 'directed')
RTL_FILES = ['m_legacy_lib_dff_rising_edge_async_reset_n.sv', 'm_legacy_lib_sync_rising_edge_async_reset_n.sv', 'm_legacy_gpio_misc.sv',
             'm_legacy_gpio_int.sv', 'm_legacy_gpio_csr.sv', 'm_legacy_gpio_wrap.sv']

ap = argparse.ArgumentParser()
ap.add_argument('--suite', default='all')
ap.add_argument('--run-id', default='directed')
a = ap.parse_args()
iv = shutil.which('iverilog') or r'C:\Tools\oss-cad-suite\bin\iverilog.exe'
vvp = shutil.which('vvp') or r'C:\Tools\oss-cad-suite\bin\vvp.exe'
if not os.path.exists(iv):
    print('NOT RUN: iverilog not found')
    sys.exit(2)
env = dict(os.environ)
env['PATH'] = os.path.dirname(iv) + os.pathsep + os.path.join(os.path.dirname(os.path.dirname(iv)), 'lib') + os.pathsep + env.get('PATH', '')
suites = sorted(d for d in os.listdir(DIRECTED) if os.path.isfile(os.path.join(DIRECTED, d, 'tests.json'))) if a.suite == 'all' else [a.suite]
out_root = os.path.join(VER, 'sim', 'runs', a.run_id)
results = []
for suite in suites:
    sdir = os.path.join(DIRECTED, suite)
    for t in json.load(open(os.path.join(sdir, 'tests.json'), encoding='utf-8')):
        d = os.path.join(out_root, suite, t['name'])
        os.makedirs(d, exist_ok=True)
        exe = os.path.join(d, 'sim.vvp')
        cmd = [iv, '-g2012', '-s', t['tb_top'], '-o', exe] + ['-D' + x for x in t.get('defines', [])] + \
              [os.path.join(IP, 'rtl', f) for f in RTL_FILES] + [os.path.normpath(os.path.join(sdir, t['tb']))]
        c = subprocess.run(cmd, capture_output=True, text=True, env=env, cwd=sdir)
        open(os.path.join(d, 'compile.log'), 'w', encoding='utf-8').write('# ' + ' '.join(cmd) + '\n# exit %d\n' % c.returncode + c.stdout + c.stderr)
        status, line = 'compile_error', ''
        if c.returncode == 0:
            r = subprocess.run([vvp, exe], capture_output=True, text=True, env=env, cwd=sdir, timeout=600)
            open(os.path.join(d, 'sim.log'), 'w', encoding='utf-8').write(r.stdout + r.stderr)
            lines = [l for l in r.stdout.splitlines() if l.startswith('TB_RESULT')]
            line = lines[-1] if lines else ''
            status = 'pass' if line.startswith('TB_RESULT: PASS') and not any('FAIL' in l for l in lines) else 'fail'
            os.remove(exe)
        results.append({'suite': suite, 'test': t['name'], 'status': status, 'result_line': line})
        print('%-16s %-36s %s' % (suite, t['name'], status.upper()))
json.dump({'run_id': a.run_id, 'rtl': 'rtl', 'tests': results}, open(os.path.join(out_root, 'results.json'), 'w'), indent=1)
bad = [x for x in results if x['status'] != 'pass']
print('RESULT: %s (%d tests, %d not passing)' % ('PASS' if not bad else 'FAIL', len(results), len(bad)))
sys.exit(1 if bad else 0)
