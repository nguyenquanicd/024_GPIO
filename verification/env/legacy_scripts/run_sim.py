#!/usr/bin/env python3
"""Simulation runner for the GPIO verification plan (R-109, R-216).

Purpose : compile the RTL with the replay harness once, generate vectors per test and seed, run vvp, record the exact
          commands, logs, timing and the parsed results in sim/runs/<run_id>/.
Usage   : python run_sim.py --rtl <rtl dir> --regs <regs.json> --run-id <id> [--tests t_a,t_b | --all] [--seeds N]
                            [--osc-half-ns N] [--timeout-s N]
Inputs  : RTL directory (original or a mutant copy), register description JSON, test ids of gen_vectors.py.
Outputs : <run_dir>/commands.txt, <run_dir>/<test>_s<seed>/{vec.txt,run.log}, <run_dir>/results.json, <run_dir>/resource_usage.json.
Exit    : 0 all tests passed, 1 at least one test failed, 2 bad input or tool missing.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))           # verification/scripts
VER = os.path.abspath(os.path.join(HERE, '..', '..'))        # verification (scripts live in verification/env/legacy_scripts)
IP = os.path.abspath(os.path.join(VER, '..'))                # the IP folder
TESTS = os.path.join(VER, 'tests')                           # testcase generators
TBDIR = os.path.join(VER, 'env', 'legacy_tb')                # testbenches
RUNS = os.path.join(VER, 'sim', 'runs')                      # run outputs
RTL_FILES = ['m_legacy_lib_dff_rising_edge_async_reset_n.sv', 'm_legacy_lib_sync_rising_edge_async_reset_n.sv', 'm_legacy_gpio_misc.sv',
             'm_legacy_gpio_int.sv', 'm_legacy_gpio_csr.sv', 'm_legacy_gpio_wrap.sv']


def tool(name):
    p = shutil.which(name)
    if p:
        return p
    for d in (r'C:\Tools\oss-cad-suite\bin',):
        q = os.path.join(d, name + '.exe')
        if os.path.exists(q):
            return q
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--rtl', required=True)
    ap.add_argument('--regs', required=True)
    ap.add_argument('--run-id', required=True)
    ap.add_argument('--tests', default='')
    ap.add_argument('--all', action='store_true')
    ap.add_argument('--seeds', type=int, default=1)
    ap.add_argument('--osc-half-ns', type=float, default=0, help='0 = the generator chooses per test and seed')
    ap.add_argument('--timeout-s', type=int, default=300)
    ap.add_argument('--out-root', default=RUNS)
    a = ap.parse_args()
    iv, vvp = tool('iverilog'), tool('vvp')
    if not iv or not vvp:
        print('NOT RUN: iverilog or vvp not found')
        return 2
    env = dict(os.environ)
    env['PATH'] = os.path.dirname(iv) + os.pathsep + r'C:\Tools\oss-cad-suite\lib' + os.pathsep + env.get('PATH', '')
    import importlib.util
    spec = importlib.util.spec_from_file_location('gen_vectors', os.path.join(TESTS, 'gen_vectors.py'))
    gv = importlib.util.module_from_spec(spec)
    sys.path.insert(0, TESTS)
    spec.loader.exec_module(gv)
    ASYNC = 't_csr_async_access'
    tests = (sorted(gv.TESTS) + [ASYNC]) if a.all else [t for t in a.tests.split(',') if t]
    if not tests or any(t not in gv.TESTS and t != ASYNC for t in tests):
        print('ERROR: unknown or missing test ids; known: ' + ','.join(sorted(gv.TESTS)), file=sys.stderr)
        return 2
    run_dir = os.path.join(a.out_root, a.run_id)
    os.makedirs(run_dir, exist_ok=True)
    cmds = []
    vvp_file = os.path.join(run_dir, 'sim.vvp')
    c1 = [iv, '-g2012', '-s', 'tb_gpio_replay', '-o', vvp_file] + [os.path.join(a.rtl, f) for f in RTL_FILES] + [os.path.join(TBDIR, 'tb_gpio_replay.sv')]
    cmds.append(' '.join(c1))
    t0 = time.time()
    r = subprocess.run(c1, capture_output=True, text=True, env=env)
    if r.returncode != 0:
        open(os.path.join(run_dir, 'compile.log'), 'w', encoding='utf-8').write(r.stdout + r.stderr)
        print('COMPILE ERROR (see compile.log)')
        return 2
    results, cov = [], []
    async_vvp = os.path.join(run_dir, 'async.vvp')
    if ASYNC in tests:
        c2 = [iv, '-g2012', '-s', 'tb_csr_async', '-o', async_vvp] + [os.path.join(a.rtl, f) for f in ('m_legacy_lib_dff_rising_edge_async_reset_n.sv', 'm_legacy_lib_sync_rising_edge_async_reset_n.sv', 'm_legacy_gpio_csr.sv')] + [os.path.join(TBDIR, 'tb_csr_async.sv')]
        cmds.append(' '.join(c2))
        r2 = subprocess.run(c2, capture_output=True, text=True, env=env)
        if r2.returncode != 0:
            open(os.path.join(run_dir, 'compile_async.log'), 'w', encoding='utf-8').write(r2.stdout + r2.stderr)
    for t in tests:
        for seed in range(1, a.seeds + 1):
            d = os.path.join(run_dir, '%s_s%d' % (t, seed))
            os.makedirs(d, exist_ok=True)
            if t == ASYNC:
                half = [1.6, 3.0, 6.5, 15.0, 8.1][(seed - 1) % 5]
                cmd = [vvp, async_vvp, '+SEED=%d' % seed, '+REGHALF=%g' % half]
                cmds.append(' '.join(cmd))
                s0 = time.time()
                if not os.path.exists(async_vvp):
                    out, rc = 'TB_RESULT: FAIL %s compile error\n' % t, 2
                else:
                    p = subprocess.run(cmd, capture_output=True, text=True, env=env, timeout=a.timeout_s)
                    out, rc = p.stdout + p.stderr, p.returncode
                open(os.path.join(d, 'run.log'), 'w', encoding='utf-8').write(out)
                ok = rc == 0 and 'TB_RESULT: FAIL' not in out and 'TB_RESULT: PASS' in out
                results.append({'test': t, 'seed': seed, 'status': 'pass' if ok else 'fail', 'rc': rc, 'seconds': round(time.time() - s0, 2),
                                'first_fail': next((l for l in out.splitlines() if 'TB_RESULT: FAIL' in l), '')})
                continue
            vec = os.path.join(d, 'vec.txt')
            g = [sys.executable, '-I', os.path.join(TESTS, 'gen_vectors.py'), '--regs', a.regs, '--test', t, '--seed', str(seed), '--out', vec]
            subprocess.run(g, check=True, env=env)
            half = gv.osc_half_ns(t, seed) if a.osc_half_ns <= 0 else a.osc_half_ns
            cmd = [vvp, vvp_file, '+VEC=' + vec, '+NAME=' + t, '+OSCHALF=%g' % half]
            cmds.append(' '.join(g)); cmds.append(' '.join(cmd))
            s0 = time.time()
            try:
                p = subprocess.run(cmd, capture_output=True, text=True, env=env, timeout=a.timeout_s)
                out, rc = p.stdout + p.stderr, p.returncode
            except subprocess.TimeoutExpired as e:
                out, rc = (e.stdout or '') if isinstance(e.stdout, str) else '', -9
                out += '\nTB_RESULT: FAIL %s runner timeout %d s\n' % (t, a.timeout_s)
            dt = time.time() - s0
            open(os.path.join(d, 'run.log'), 'w', encoding='utf-8').write(out)
            fails = [l for l in out.splitlines() if 'TB_RESULT: FAIL' in l]
            passes = [l for l in out.splitlines() if 'TB_RESULT: PASS' in l]
            ok = rc == 0 and not fails and len(passes) >= 1
            results.append({'test': t, 'seed': seed, 'status': 'pass' if ok else 'fail', 'rc': rc, 'seconds': round(dt, 2),
                            'first_fail': fails[0] if fails else ''})
            cov += [l for l in out.splitlines() if l.startswith('COV')]
    open(os.path.join(run_dir, 'commands.txt'), 'w', encoding='utf-8').write('\n'.join(cmds) + '\n')
    open(os.path.join(run_dir, 'coverage_lines.txt'), 'w', encoding='utf-8').write('\n'.join(cov) + '\n')
    total = time.time() - t0
    json.dump({'run_id': a.run_id, 'rtl': a.rtl, 'tests': results}, open(os.path.join(run_dir, 'results.json'), 'w'), indent=1)
    json.dump({'run_id': a.run_id, 'wall_seconds': round(total, 1), 'concurrent_jobs': 1, 'ram_peak_mb': 'not_measured',
               'ram_reason': 'no portable measurement in the runner', 'waveform': 'not captured (no waveform needed, R-278)'},
              open(os.path.join(run_dir, 'resource_usage.json'), 'w'), indent=1)
    bad = [x for x in results if x['status'] != 'pass']
    for x in results:
        print('%-26s seed %-2d %s  %.1fs %s' % (x['test'], x['seed'], x['status'].upper(), x['seconds'], x['first_fail'][:110]))
    print('RESULT: %s (%d runs, %d failed, %.1fs)' % ('PASS' if not bad else 'FAIL', len(results), len(bad), total))
    return 0 if not bad else 1


if __name__ == '__main__':
    sys.exit(main())
