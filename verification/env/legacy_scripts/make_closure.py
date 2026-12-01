#!/usr/bin/env python3
"""Build the closure input files of the GPIO verification and run the closure checker (R-260 to R-271).

Purpose : write sim/closure/ (frozen inventory copy, specification snapshot, build manifest, scope matrix, closure contract
          draft, approval record, observations) from facts that exist (vplan, hashes of the real files, results of the baseline),
          then run vlsit_verify_closure.py and keep its output. Nothing is invented: where a fact does not exist (approval,
          qualified producer, per-obligation receipts, unbounded formal proof, code coverage) the file says so and the checker
          reports it.
Usage   : python make_closure.py --python <python> --skill <skill folder> --base <baseline run id>   (any working folder)
Inputs  : sim/docs/00_plan/{vplan.csv,requirements.txt}, rtl/*.sv, sim/tb, sim/models, the specification .docx.
Outputs : sim/closure/*.json, closure_result.txt (checker output) and the printed verdict.
Exit    : exit code of the checker.
"""
import argparse
import csv
import hashlib
import json
import os
import shutil
import subprocess
import sys

ap = argparse.ArgumentParser()
ap.add_argument('--python', default=sys.executable)
ap.add_argument('--skill', required=True)
ap.add_argument('--base', required=True)
a = ap.parse_args()

HERE = os.path.dirname(os.path.abspath(__file__))           # verification/scripts
IP = os.path.abspath(os.path.join(HERE, '..', '..'))         # the IP folder (024_GPIO)
os.chdir(IP)
VR = 'verification'                                         # plan, tests, models, tb, env, formal, closure, ai
RR = 'sim/runs'                                             # run outputs
CL = os.path.join(VR, 'closure')
os.makedirs(CL, exist_ok=True)
SPEC = os.path.join('spec', 'LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.7.docx')


def sha(path):
    return hashlib.sha256(open(path, 'rb').read()).hexdigest()


def canon(d):
    return hashlib.sha256(json.dumps(d, sort_keys=True, separators=(',', ':'), ensure_ascii=False, allow_nan=False).encode('utf-8')).hexdigest()


def dump(name, d):
    p = os.path.join(CL, name)
    json.dump(d, open(p, 'w', encoding='utf-8', newline='\n'), indent=1)
    return p


shutil.copy(SPEC, os.path.join(CL, 'spec_v2.7.docx'))
shutil.copy(os.path.join(VR, 'plan', 'requirements.txt'), os.path.join(CL, 'requirements.txt'))
vplan = list(csv.DictReader(open(os.path.join(VR, 'plan', 'vplan.csv'), encoding='utf-8')))
reqs = [l.strip() for l in open(os.path.join(CL, 'requirements.txt'), encoding='utf-8') if l.strip() and not l.startswith('#')]
configs = sorted(set(r['configuration'] for r in vplan))
DIMS = ['normal', 'boundary', 'error', 'recovery', 'reset', 'backpressure', 'concurrency']

# ---- build manifest (real files, real hashes)
files = []
for f in sorted(os.listdir('rtl')):
    if f.endswith('.sv'):
        files.append(('rtl/' + f, 'rtl'))
files += [(VR + '/tb/tb_gpio_replay.sv', 'verification'), (VR + '/tb/tb_csr_async.sv', 'verification'), (VR + '/models/gpio_model.py', 'model'),
          (VR + '/tests/gen_vectors.py', 'verification'), (VR + '/tests/gen_events.py', 'verification'), (VR + '/scripts/run_sim.py', 'verification'),
          (VR + '/env/regs_description.json', 'configuration')]
tool = 'Icarus Verilog (OSS CAD Suite)'
manifest = {'schema_version': 2, 'source_root': os.path.relpath(IP, os.path.join(IP, CL)).replace(os.sep, '/'), 'top': 'm_legacy_gpio_wrap',
            'files': [{'path': p, 'sha256': sha(p), 'role': r} for p, r in files],
            'configurations': [{'id': c, 'parameters': {}, 'defines': {}, 'options': ['-g2012'], 'tool': tool} for c in configs]}
dump('rtl_manifest.json', manifest)

# ---- scope matrix: required where the vplan has an obligation, otherwise not_applicable with an explicit, reviewable reason
ob_by = {}
for r in vplan:
    ob_by.setdefault((r['req_id'], r['configuration'], r['dimension']), []).append(r['obligation_id'])
cells = []
for q in reqs:
    for c in configs:
        dims = []
        for d in DIMS:
            o = ob_by.get((q, c, d), [])
            if o:
                dims.append({'dimension': d, 'applicability': 'required', 'obligations': o})
            else:
                dims.append({'dimension': d, 'applicability': 'not_applicable', 'obligations': [],
                             'reason': 'DRAFT, needs review: the plan defines no obligation of this dimension for this requirement and configuration'})
        cells.append({'req_id': q, 'configuration': c, 'dimensions': dims})
dump('scope_matrix.json', {'schema_version': 2, 'cells': cells})

# ---- contract draft from the vplan
obls = []
cat_bins, cat_asr = [], []
for r in vplan:
    bins = [x for x in r['coverage_bin'].split(';') if x]
    asr = [x for x in r['assertion'].split(';') if x]
    obls.append({'id': r['obligation_id'], 'req_id': r['req_id'], 'configuration': r['configuration'], 'dimension': r['dimension'],
                 'checks': [x for x in r['checker'].split(';') if x], 'bins': bins, 'assertions': [{'id': x, 'kind': 'implication'} for x in asr]})
    cat_bins += bins
    cat_asr += asr
cat_bins = sorted(set(cat_bins))
cat_asr = sorted(set(cat_asr))
mut = json.load(open(os.path.join(RR, a.base.replace('_base', '_mut') + '_mutation_report.json'), encoding='utf-8'))
mut_ids = [m['id'] for m in mut]
checks = sorted(set(c for o in obls for c in o['checks']))
contract = {
    'schema_version': 2,
    'baseline': {'specification': {'path': 'spec_v2.7.docx', 'sha256': sha(os.path.join(CL, 'spec_v2.7.docx'))},
                 'rtl_manifest': {'path': 'rtl_manifest.json', 'sha256': sha(os.path.join(CL, 'rtl_manifest.json'))}},
    'configurations': configs,
    'scope_matrix': {'path': 'scope_matrix.json', 'sha256': sha(os.path.join(CL, 'scope_matrix.json'))},
    'obligations': obls,
    'checkers': [], 'models': [], 'producers': [],
    'metric_policy': [{'configuration': c, 'family': f, 'applicable': not (f == 'code')} for c in configs for f in ('functional', 'code', 'assertion', 'mutation')],
    'metrics': [],
}
for c in configs:
    contract['metrics'].append({'id': 'functional_' + c, 'configuration': c, 'family': 'functional', 'scope': 'plan bins cg_* of vplan.csv',
                                'total': len(cat_bins), 'bin_ids': cat_bins, 'target_percent': 100})
    contract['metrics'].append({'id': 'assertion_' + c, 'configuration': c, 'family': 'assertion', 'scope': 'assertion ids of vplan.csv',
                                'total': len(cat_asr), 'bin_ids': cat_asr, 'target_percent': 100})
    contract['metrics'].append({'id': 'mutation_' + c, 'configuration': c, 'family': 'mutation', 'scope': 'mutants of run_mutants.py',
                                'total': len(mut_ids), 'bin_ids': mut_ids, 'target_percent': 90})
for m in contract['metric_policy']:
    if m['family'] == 'code':
        m['reason'] = 'No code-coverage tool is available on this machine (Verilator link fails, Icarus has none); mutation and assertion evidence are used instead (R-201). Needs review.'
approval = {'review': {'decision': 'pending', 'approver': 'not yet named', 'date': '2026-11-22'},
            'contract_sha256': 'pending', 'requirements_sha256': sha(os.path.join(CL, 'requirements.txt'))}
contract['approval'] = {'path': 'approval.json', 'sha256': 'pending'}
approval['contract_sha256'] = canon({k: v for k, v in contract.items() if k != 'approval'})
dump('approval.json', approval)
contract['approval']['sha256'] = sha(os.path.join(CL, 'approval.json'))
dump('closure_contract.json', contract)

# ---- observations: the baseline run is real, but no producer-qualified receipt per run exists, so no run is accepted
obs = {'schema_version': 2, 'baseline': {'specification': contract['baseline']['specification']['sha256'], 'rtl_manifest': contract['baseline']['rtl_manifest']['sha256']},
       'sources': [], 'runs': [], 'metrics': [], 'waivers': []}
dump('closure_observations.json', obs)

out = os.path.join(CL, 'closure_result.txt')
cmd = [a.python, os.path.join(a.skill, 'scripts', 'vlsit_verify_closure.py'), '--vplan', os.path.join(VR, 'plan', 'vplan.csv'),
       '--spec-index', os.path.join(CL, 'requirements.txt'), '--contract', os.path.join(CL, 'closure_contract.json'),
       '--observations', os.path.join(CL, 'closure_observations.json'), '--output', os.path.join(CL, 'closure_result.json'), '--force']
p = subprocess.run(cmd, capture_output=True, text=True)
open(out, 'w', encoding='utf-8', newline='\n').write('# ' + ' '.join(cmd) + '\n# exit %d\n' % p.returncode + p.stdout + p.stderr)
print(p.stdout[-3000:], p.stderr[-3000:])
print('exit', p.returncode)
sys.exit(p.returncode)
