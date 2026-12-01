#!/usr/bin/env python3
"""Formal runner for the register bank (plan section 7), top module m_legacy_gpio_csr.

Purpose : copy the RTL, insert props_csr.svh before the last endmodule of the CSR copy, write a SymbiYosys file and run it.
Usage   : python run_formal_csr.py <rtl_dir> <work_dir> [--depth N] [--task bmc|cover]
Inputs  : formal/props_csr.svh and the RTL directory; tools on PATH: sby, yosys, z3.
Outputs : <work_dir>/ with job.sby and <task>.log; result lines are printed.
Exit    : 0 pass, 1 property failed, 2 bad input or tool missing.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

ap = argparse.ArgumentParser()
ap.add_argument('rtl')
ap.add_argument('work')
ap.add_argument('--depth', type=int, default=20)
ap.add_argument('--task', default='bmc', choices=['bmc', 'cover'])
a = ap.parse_args()
if not shutil.which('sby'):
    print('NOT RUN: sby not found')
    sys.exit(2)
os.makedirs(a.work, exist_ok=True)
files = ['m_legacy_gpio_csr.sv']
for f in files:
    shutil.copy(os.path.join(a.rtl, f), os.path.join(a.work, f))
shutil.copy(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'props_csr.svh'), os.path.join(a.work, 'props.svh'))
p = os.path.join(a.work, 'm_legacy_gpio_csr.sv')
s = open(p, encoding='utf-8').read()
i = s.rindex('endmodule')
s = s[:i] + '`ifdef FORMAL\n`include "props.svh"\n`endif\n' + s[i:]
open(p, 'w', encoding='utf-8', newline='\n').write(s)
sby = '[options]\nmode %s\ndepth %d\nmulticlock off\n\n[engines]\nsmtbmc z3\n\n[script]\n' % (a.task, a.depth)
sby += 'read_verilog -sv -formal -DFORMAL m_legacy_gpio_csr.sv\nprep -top m_legacy_gpio_csr\n\n[files]\nm_legacy_gpio_csr.sv\nprops.svh\n'
open(os.path.join(a.work, 'job.sby'), 'w', encoding='utf-8', newline='\n').write(sby)
r = subprocess.run(['sby', '-f', '-d', 'run_' + a.task, 'job.sby'], cwd=a.work, capture_output=True, text=True)
out = r.stdout + r.stderr
open(os.path.join(a.work, a.task + '.log'), 'w', encoding='utf-8').write(out)
lines = [l for l in out.splitlines() if re.search(r'(DONE|Assert failed|Reached cover|Unreached|FAIL|PASS|ERROR)', l)]
print('\n'.join(lines[-12:]))
sys.exit(0 if r.returncode == 0 else 1)
