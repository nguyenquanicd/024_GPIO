# GPIO verification report after the testcase audit (campaigns c007 and c008)

Date 2026-11-25. Block level, DUT `m_legacy_gpio_wrap` (and `m_legacy_gpio_csr` alone for `cfg_async_csr`), RTL `../../rtl` (unchanged by this work), specification `../../spec/LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.7.docx` (v2.7 of 2026-11-25 adds the exact DMA request timing and the counter update cycle; v2.6 deleted). This report supersedes the result tables of `legacy_reportsverification_report.md` (campaigns up to c006), which were produced before the audit and overstate several checks. AI-generated (Claude); no engineer has reviewed these results yet.

## 1. Why this campaign exists

The audit `../../review/GPIO_testcase_audit_2026-11-24.md` found vacuous checks (mask-0 reads counted as checks), a plan claim the testbench did not perform (back-to-back APB), range checks that accepted wrong values, and 7 of 9 independent audit mutants surviving all tests. Every finding was worked on in the testcases and the testbench; the RTL was not changed.

## 2. Results

| Item | Result | Evidence (`verification/sim/runs/`) |
|---|---|---|
| Main regression (c008) | **215 / 215 pass** (43 tests x 5 seeds); 4 to 323 checks per run, every test with at least one check | `c008_base/results.json`, `c008_base/<test>_s<n>/run.log` |
| Directed testbenches (c008) | **22 / 22 pass** (13 capture-change tests, 9 bug-fix tests), current RTL only | `c008_directed/results.json` |
| Mutation (c008, 49 mutants x 3 seeds, 39 original + 10 audit mutants) | **48 / 49 killed (98 %)**; the only survivor AU9 is killed by the formal wrap proof (section 4). c007 before the v2.7 tests: 46 / 49 | `c008_mut.out`, `c008_mut_mutation_report.json` |
| Counter wrap, formal k-induction (unbounded) | **PASS** (base case and induction); the saturating mutant AU9 fails it | `formal_cnt_wrap_prove_c007/` |
| Wrapper BMC depth 30 (FIFO, handshake incl. acknowledge-low rule, wake alias) | PASS (bounded) | `formal_wrap_bmc30_c007/` |
| Wrapper covers depth 45 | 6 / 6 reached | `formal_wrap_cover_c007/` |
| Register bank BMC depth 25 (hardware priority OVR, RAW_INT, counter) | PASS (bounded) | `formal_csr_bmc_c007/` |
| Register bank covers | 3 / 3 reached | `formal_csr_cover_c007/` |
| vplan (`legacy_planvplan.csv`) | 47 rows: **41 passing, 6 implemented**, 0 planned; plan check 0 errors. Statuses re-derived from c008 simulation and c007 formal (RTL and properties unchanged between them) | `docs/legacy_planvplan.csv` |

The 6 `implemented` rows (OB-001, 005, 010, 016, 040, 042) have method formal+simulation; their simulation part passes, their formal properties (APB timing, PSLVERR, pad flops, interrupt output) were never written. They are not claimed as passing.

## 3. What changed in the tests (audit item, change, measured effect)

| Audit item | Change | Measured effect |
|---|---|---|
| A-01 vacuous checks | `t_combined_apb_background`: background reads now use op RDNC (read, not a check, not counted); after every pixel GPIO_IN, GPIO_CAP_STS and the pads are compared with the model | 0 mask-0 reads in all c007 vectors (scan); 134 real checks per seed |
| A-02 no back-to-back APB | new B2B operation (SETUP in the cycle after PREADY); `t_apb_timing` runs 12 chains of 2..8 transfers | 60 chains per 5 seeds; coverage counter b2b about 46 per seed |
| A-03 / AU4 RAW_INT priority | new `t_raw_int_race`: single edge event against a W1C at 30 offsets x 2 phases, exact value per timing class, all classes required | AU4 killed |
| A-04 / AU3 counter race | `t_cnt_clear_race`: exact value per class (before 0, same 6, after 1) instead of the range 0..1 | AU3 killed |
| A-05 / AU2B latency | `t_event_latency`: exactly 4 OSC edges, then 5 PCLK edges (4..5 only for OSC/PCLK ratios with coincident edges) | AU2B (interrupt one PCLK later) killed on all seeds |
| AU5 OVR priority | new `t_ovr_w1c_race` (exact CAP_STS per class, all classes required) | AU5 killed |
| A-06 / AU7, AU9 counter | new `t_cnt_upper_bytes` (>255 edges on pin 0 and a random pin, W1C masks on every byte); formal `props_cnt_wrap.svh` | AU7 killed (simulation), AU9 killed (formal only) |
| A-07 / AU6 aliasing | new `t_apb_alias_high` (images at offset + k*0x200 and offset|0x8000) | AU6 killed |
| A-09 non-vacuity | REQDMA: tests with DMA transfers fail unless the request rose and fell after an acknowledge | in 13 tests |
| A-10 abort masking | ABORTOK flag removed; a request may fall without acknowledge only when EN is low now or in the previous cycle | all tests pass under the stricter rule |
| Headers | every testcase documents Purpose, Software flow, Checkpoints, Requirements | `testcase_catalog_2026-11-24.md` (62 testcases, 0 without header) |

## 4. Surviving mutants and remaining limits

| Mutant | Why it survives | Position |
|---|---|---|
| AU9 counter saturates | 2^32 events cannot be simulated | killed by the formal wrap proof; simulation survival is expected |
| MC15, AU2 | survived c007 because the HDS did not state the request spacing or the counter update cycle | **killed in c008** after HDS v2.7 stated both: `t_dma_pop_ack` checks the request cycle by cycle, `t_cnt_clear_race` uses the RAW_INT set of the same edge as time reference |

Other limits that stay open:
- Expected values come from the Python model and HDS constants. Internal DUT nets are **read** (never driven) for: race timing class, the OSC-domain stage of the latency check, the capture enable in the abort rule, and coverage counters. A reviewer should judge whether these observations are acceptable.
- `t_event_filter_pulse` accepts 0 or 1 for pulses of 1.5..2.5 OSC periods (22 checks), because the HDS says "about two OSC cycles". `t_cap_disable_pipe` does not compare OVR when the FIFO was full (110 reads), because OVR legally depends on whether the 5th event reached the write stage before EN fell; the always-on assertion covers the forbidden case.
- No code coverage tool is available. Formal results other than the counter wrap are bounded. Closure is not met (the closure contract has no named approver). The directed tests have no baseline (before/after) evidence any more.
- The G3 bench added by another session (`../env/tb/tb_gpio_g3.sv`) was not rerun in c007.

## 5. How to reproduce (from `024_GPIO`)

```sh
sh verification/env/legacy_scripts/campaign.sh <python> c00N            # regression and mutation
python verification/env/legacy_scripts/run_directed.py --run-id <id>     # 22 directed tests
python verification/env/legacy_formal/run_formal.py rtl verification/sim/runs/<dir> --depth 4 --task prove --props verification/env/legacy_formal/props_cnt_wrap.svh
python verification/tests/gen_vectors.py --doc                           # all testcase headers
python verification/env/legacy_scripts/make_testcase_catalog.py          # regenerates docs/testcase_catalog_2026-11-24.md
```
