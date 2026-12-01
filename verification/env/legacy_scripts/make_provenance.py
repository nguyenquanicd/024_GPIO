#!/usr/bin/env python3
"""Write verification/ai/provenance.json (R-117, R-118) for the AI-generated verification artifacts.

Purpose : record the model, the context files, the tool runs and the review state; hash the generated sources.
Usage   : python make_provenance.py [--out verification/ai/provenance.json]   (any working folder)
Inputs  : files under verification/tb, verification/models, verification/scripts, verification/formal, verification/plan; the specification hash.
Outputs : the provenance JSON file.
Exit    : 0 written.
"""
import argparse
import hashlib
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))           # verification/scripts
IP = os.path.abspath(os.path.join(HERE, '..', '..'))         # the IP folder (024_GPIO)
os.chdir(IP)
VR = 'verification'                                         # plan, tests, models, tb, env, formal, closure, ai
RR = 'sim/runs'                                             # run outputs
ap = argparse.ArgumentParser()
ap.add_argument('--out', default=VR + '/ai/provenance.json')
a = ap.parse_args()
files = []
for d in tuple(VR + '/' + x for x in ('tb', 'models', 'tests', 'scripts', 'formal', 'plan')):
    for r, _, fs in os.walk(d):
        for f in sorted(fs):
            if f.endswith(('.sv', '.svh', '.py', '.sh', '.csv', '.md', '.txt')) and 'vlsit_sim_workspace' not in f:
                files.append(os.path.join(r, f).replace(os.sep, '/'))
h = hashlib.sha256()
for f in sorted(files):
    h.update(f.encode())
    h.update(hashlib.sha256(open(f, 'rb').read()).digest())
prov = {
    'artifact_id': 'gpio_verification_environment',
    'artifact_path': VR + '/ (tb, models, tests, scripts, formal, plan)',
    'artifact_sha256': h.hexdigest(),
    'files_hashed': len(files),
    'model': {'provider': 'Anthropic', 'id': 'claude-sonnet-5-5', 'version': 'session of 2026-11-21', 'temperature': 'not controlled', 'seed': 'not applicable'},
    'prompt': {'template_id': 'vlsit-verification-generator skill (SKILL.md, rule.md) and the session conversation', 'sha256': 'not recorded',
               'context_files': [
                   {'path': 'spec/LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.7.docx', 'sha256': 'c29359a7e3c563234d92d8482fcef92d83c055cfa98ededb5bf97af6575bc768'},
                   {'path': VR + '/env/regs_description.json', 'sha256': hashlib.sha256(open(VR + '/env/regs_description.json', 'rb').read()).hexdigest()}],
               'spec_ids': ['REQ-GPIO-001..033'], 'protocol_clauses': ['APB 3.1', 'APB 3.2', 'APB 3.3', 'APB 3.4']},
    'tool_runs': [
        {'command': 'run_sim.py --all --seeds 5 (c006_base)', 'version': 'Icarus Verilog (OSS CAD Suite)', 'result': 'pass (195 runs)', 'log': RR + '/c006_base/'},
        {'command': 'run_mutants.py (c006_mut)', 'version': 'same', 'result': 'see ' + VR + '/reports/verification_report.md 5.3', 'log': RR + '/c006_mut_mutants/'},
        {'command': 'sby bmc/cover (wrapper and register bank)', 'version': 'SymbiYosys with Z3 (OSS CAD Suite)', 'result': 'pass (bounded, rerun c006); induction step inconclusive (c003)', 'log': RR + '/formal_*_c006/'}],
    'validation': {'compile': 'pass', 'simulation': 'pass (F-001/F-002 fixed in RTL, F-003 closed as oracle error)', 'assertions': {'total': 4, 'fired': 4, 'failed': 0},
                   'mutation': 'see verification_report.md section 5.3', 'coverage': {'functional': 'partial, instrumented bins only', 'code': 'not measured'}},
    'review': {'reviewer': 'not reviewed', 'date': '', 'decision': 'pending', 'notes': 'an engineer or an independent agent must review (R-244)'},
    'label': 'AI-generated; independence limited: the author knows the RTL (plan RISK-001)',
}
os.makedirs(os.path.dirname(a.out), exist_ok=True)
json.dump(prov, open(a.out, 'w'), indent=1)
print('provenance written, %d files hashed' % len(files))
