import subprocess, sys, os, glob, json
os.chdir(r'C:\HQuan\102_MyGithub\VLSIT_OPEN_IP_CORE\024_GPIO\verification')
py = sys.executable
doc = subprocess.run([py, 'tests/gen_vectors.py', '--doc'], capture_output=True, text=True).stdout
out = ['# GPIO testcase catalog (2026-11-24)', '',
       'Generated from the testcase headers in the code: `verification/tests/gen_vectors.py --doc` (main regression, replayed by '
       '`verification/env/legacy_tb/tb_gpio_replay.sv`; `t_csr_async_access` by `tb_csr_async.sv`) and the header block of every '
       'directed testbench in `verification/tests/directed/`. The code is the source; this file is a copy for review. Regenerate it '
       'after any testcase change.', '',
       '## 1. Main regression (model-based vectors)', '']
n = 0
for block in doc.strip().split('\n## '):
    block = block.lstrip('# ').strip()
    if not block:
        continue
    name, _, body = block.partition('\n')
    out += ['### %s' % name.strip(), '', '```text', body.strip(), '```', '']
    n += 1
L = open('env/legacy_tb/tb_csr_async.sv', encoding='utf-8').read().splitlines()
out += ['### t_csr_async_access', '', '```text'] + [l[3:] for l in L[1:13] if l.startswith('// ')] + ['```', '']
out += ['## 2. Directed testbenches (13 of the capture change, 9 of the bug-fix step)', '']
for f in sorted(glob.glob('tests/directed/*/tb_*.sv')):
    L = open(f, encoding='utf-8').read().split('\n')
    hdr = [l[3:] if l.startswith('// ') else l[2:] for l in L[1:40] if l.startswith('//')]
    stop = [i for i, l in enumerate(hdr) if l.startswith('Header added')]
    hdr = hdr[:stop[0]] if stop else hdr
    out += ['### %s' % f.replace(os.sep, '/').replace('tests/directed/', ''), '', '```text'] + hdr + ['```', '']
for t in json.load(open('tests/directed/bugfix/tests.json')):
    if t['tb'].startswith('../'):
        out.append('- `bugfix/%s` reuses `%s` (same header).' % (t['name'], t['tb'][3:]))
open('docs/testcase_catalog_2026-11-24.md', 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')
print('main tests documented:', n + 1)
