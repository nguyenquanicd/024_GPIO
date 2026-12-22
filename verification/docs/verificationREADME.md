# GPIO IP verification / Kiểm chứng GPIO IP

DUT: `m_gpio_wrap` (and `m_gpio_csr` alone for the asynchronous CSR mode), RTL in `../rtl`, specification `../../spec/GPIO_HDS_legacy_v2.8.docx` (the RTL implements v2.7; the new GPIO 2.0 specification `../../spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md` is not implemented yet). Layout follows the standard tree of the repository README (2026-11-23). / Cấu trúc theo cây chuẩn của README gốc.

## Layout / Cấu trúc

```text
verification/
  plan/           verification_plan.md, vplan.csv (44 obligations), requirements.txt (+ requirements_text.md), functional_matrix.md, signoff.md
  tests/          gen_vectors.py, gen_events.py   testcase generators: 39 tests (38 replayed by tb_gpio_replay, t_csr_async_access by tb_csr_async)
  tests/directed/ dma_gpio_to_mem/ (13 testbenches), bugfix/ (9 tests): self-contained testbenches of the RTL change steps, each with tests.json
  models/         gpio_model.py   independent register, event, counter and capture models (expected values)
  tb/             tb_gpio_replay.sv (APB/camera/DMA BFMs, always-on assertions, coverage counters), tb_csr_async.sv
  env/            regs_description.json (register description used by the model), build_inputs.json, replay_manifest.json
  formal/         props_wrap.svh, props_csr.svh, run_formal.py, run_formal_csr.py (SymbiYosys with Z3)
  scripts/        run_sim.py, run_mutants.py, campaign.sh, run_directed.py, update_vplan.py, make_report.py, make_evidence.py,
                  make_provenance.py, make_closure.py, vlsit_sim_workspace.py
  reports/        verification_report.md (single report), findings.md (failure triage)
  closure/        closure inputs and the last checker result
  ai/             provenance.json (AI provenance of the generated artifacts)
../sim/runs/      all run outputs (kept: passing and failing): c00N_base, c00N_mut*, formal_*, ev_* evidence bundles, directed runs
../sim/mutants/   RTL copies of the mutation campaigns
../review/        GPIO_independent_verification_review_2026-11-22.md and the other review records
```

## Tools / Công cụ

Python 3 (standard library only); Icarus Verilog, Yosys, SymbiYosys and Z3 of OSS CAD Suite (`C:\Tools\oss-cad-suite\bin`, the scripts also look there). No code-coverage tool is available (Verilator does not link on this machine). / Python 3, Icarus Verilog, Yosys/SymbiYosys/Z3; chưa có tool đo code coverage.

## Commands / Lệnh chạy (from `024_GPIO`)

```sh
sh verification/scripts/campaign.sh <python> c00N                     # 39 tests x 5 seeds, then the mutation campaign (39 mutants x 3 seeds)
python verification/scripts/run_sim.py --rtl rtl --regs verification/env/regs_description.json --run-id <id> --tests t_cap_stream --seeds 1
python verification/scripts/run_directed.py --run-id <id>             # 22 directed tests of tests/directed
python verification/formal/run_formal.py rtl sim/runs/<dir> --depth 30 --task bmc     # also --task cover (depth 45) or prove
python verification/formal/run_formal_csr.py rtl sim/runs/<dir> --depth 25 --task bmc # also --task cover
python verification/scripts/update_vplan.py --vplan verification/plan/vplan.csv --sim-results sim/runs/<base>/results.json --sim-evidence ev_block_gpio_<base> --formal <assertion>=<ev id> ...
python verification/scripts/make_provenance.py
python verification/scripts/make_evidence.py --run <base> --mut <mut> --skill <vlsit-verification-generator folder>
python verification/scripts/make_report.py --base <base> --mut <mut> --date <yyyy-mm-dd>
python verification/scripts/make_closure.py --skill <vlsit-verification-generator folder> --base <base>
```

`run_mutants.py` (and therefore `campaign.sh`) exits 1 when a mutant survives; that is a result, not a tool failure.

## Results and limits / Kết quả và giới hạn

See `reports/verification_report.md`. Latest campaign and the open items (no code coverage, bounded formal only, closure not met because the contract has no named approver, no engineer review) are listed there. / Xem báo cáo; các giới hạn được ghi rõ trong đó.
