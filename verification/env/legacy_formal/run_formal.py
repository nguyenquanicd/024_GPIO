#!/usr/bin/env python3
"""Formal runner (plan section 7).

Purpose : copy the RTL, insert the property file into a copy of the wrapper, write a SymbiYosys file and run it.
Usage   : python run_formal.py <rtl_dir> <work_dir> [--depth N] [--task bmc|prove|cover] [--props FILE]
Inputs  : formal/props_wrap.svh and the RTL directory; tools on PATH: sby, yosys, z3.
Outputs : <work_dir>/ with job.sby, the copied RTL and <task>.log; the result lines are printed.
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
ap.add_argument('--depth', type=int, default=24)
ap.add_argument('--task', default='bmc', choices=['bmc', 'prove', 'cover'])
ap.add_argument('--define', default='', help='extra verilog define, e.g. NO_ACK_LOW (property under triage is switched off)')
ap.add_argument('--props', default=os.path.join(os.path.dirname(os.path.abspath(__file__)), 'props_wrap.svh'))
a = ap.parse_args()
if not shutil.which('sby'):
    print('NOT RUN: sby not found')
    sys.exit(2)
os.makedirs(a.work, exist_ok=True)
files = ['m_legacy_lib_dff_rising_edge_async_reset_n.sv', 'm_legacy_lib_sync_rising_edge_async_reset_n.sv', 'm_legacy_gpio_misc.sv',
         'm_legacy_gpio_int.sv', 'm_legacy_gpio_csr.sv', 'm_legacy_gpio_wrap.sv']
for f in files:
    shutil.copy(os.path.join(a.rtl, f), os.path.join(a.work, f))
shutil.copy(a.props, os.path.join(a.work, 'props.svh'))
p = os.path.join(a.work, 'm_legacy_gpio_wrap.sv')
s = open(p, encoding='utf-8').read()
s = s.replace('endmodule : m_legacy_gpio_wrap', '`ifdef FORMAL\n`include "props.svh"\n`endif\nendmodule : m_legacy_gpio_wrap')
open(p, 'w', encoding='utf-8', newline='\n').write(s)
sby = '[options]\nmode %s\ndepth %d\nmulticlock on\n\n[engines]\nsmtbmc z3\n\n[script]\n' % (a.task, a.depth)
sby += 'read_verilog -sv -formal -DFORMAL ' + ('-D%s ' % a.define if a.define else '') + ' '.join(files) + '\nprep -top m_legacy_gpio_wrap\n\n[files]\n' + '\n'.join(files) + '\nprops.svh\n'
open(os.path.join(a.work, 'job.sby'), 'w', encoding='utf-8', newline='\n').write(sby)
r = subprocess.run(['sby', '-f', '-d', 'run_' + a.task, 'job.sby'], cwd=a.work, capture_output=True, text=True)
out = r.stdout + r.stderr
open(os.path.join(a.work, a.task + '.log'), 'w', encoding='utf-8').write(out)
lines = [l for l in out.splitlines() if re.search(r'(DONE|Assert failed|Reached cover|Unreached|FAIL|PASS|ERROR)', l)]
print('\n'.join(lines[-12:]))
sys.exit(0 if r.returncode == 0 else 1)
