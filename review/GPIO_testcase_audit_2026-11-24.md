# GPIO testcase audit before expert review / Rà soát testcase trước khi review chuyên gia

Date 2026-11-24. Author: the AI agent that wrote the legacy verification environment (Claude), auditing its own work; independence is therefore limited and an expert must re-check every item. Scope: the 39 legacy regression tests (`verification/tests/gen_vectors.py`, `gen_events.py`, testbench `verification/env/legacy_tb/tb_gpio_replay.sv`, `tb_csr_async.sv`), the 22 directed tests (`verification/tests/directed/*.tar`) and the claims made for them in the legacy plan and report (`verification/docs/legacy_plan*`, `legacy_reports*`). The G3 directed bench added on 2026-11-24 by another session (`verification/env/tb/tb_gpio_g3.sv`) was not audited in depth.

## 1. Verdict

The legacy tests are real simulations with real comparisons: every test executes checks (4 to 323 per seed), every comparison is against a value computed by the Python model or a constant from the specification, and no test prints PASS without checks. **But several tests are weaker than the plan and report state, one test inflates its check count with comparisons that check nothing, and the reported mutation score overstates the test strength.** Measured evidence: of 9 independent "audit" mutants (realistic RTL bugs aimed at suspected weak points, not taken from the original mutant list), **7 survived all 39 tests** (2 seeds each). Several vplan rows marked `passing` rest on checks that cannot detect the bug class they claim to cover.

## 2. Measured evidence: audit mutants

Script and per-mutant results: `reference/testcase_audit_2026-11-24/` (`audit_mutants.py`, `audit_summary.json`, `audit_*/results.json`). Each mutant was applied to a copy of `rtl/`; the full suite ran in a temporary copy of the legacy layout; the production RTL was not changed.

| Mutant | Realistic bug | Result | Claim it undermines |
|---|---|---|---|
| AU1 | A read of GPIO_CAP_DATA pops the FIFO | killed (14 tests) | none: read side effects are well checked |
| AU8 | DMA request also high in WAIT_LOW | killed (11 tests) | none: 4-phase handshake well checked |
| **AU2** | Count events one PCLK later (**correction 2026-11-25**: this mutant only delays the counter path, not the interrupt path as first written here) | **survived** | the interrupt latency claim was tested with AU2B on 2026-11-25 (killed); the counter path delay is not specified to the cycle (see resolution) |
| **AU3** | A count event one cycle after a counter clear is lost | **survived** | REQ-GPIO-019 (`passing`): `t_cnt_clear_race` accepts 0 or 1 outside the same-cycle case, so a lost count reads 0 and passes |
| **AU4** | Software W1C wins over hardware set of RAW_INT | **survived** | REQ-GPIO-013 (`passing`, formal+simulation): simulation reads only settled values; a level/injection source sets the bit again the next cycle, so the priority is invisible. Only the formal property covers it |
| **AU5** | Software W1C wins over hardware set of OVR | **survived** | REQ-GPIO-027 (`implemented`, formal only): no simulation check of the race exists (`t_ovr_w1c_race` was never written) |
| **AU6** | Register decode uses PADDR[8:0] only (aliasing) | **survived** | REQ-GPIO-003 (`passing`): `t_apb_unmapped` draws addresses below 0x200 only |
| **AU7** | Counter W1C clears only byte 0 | **survived** | REQ-GPIO-018/019: counts never exceed 255 in any test, so upper bytes are never cleared or compared |
| **AU9** | Counter saturates at 0xFFFF_FFFF instead of wrapping | **survived** | REQ-GPIO-018 wrap: `t_cnt_wrap` does not exist (row honestly `planned`) |

The reported mutation result "38 of 39 killed (97 %)" is correct for the author's own mutant list, but that list avoided these points. It must not be presented as evidence of test strength without this audit.

## 3. Findings on the tests themselves

| ID | Severity | Finding | Evidence |
|---|---|---|---|
| A-01 | High (inflated result) | `t_combined_apb_background` issues background reads of GPIO_CAP_STS, GPIO_CAP_DATA and GPIO_IN with **mask 0**; each is counted as a check but compares nothing. About half of its "74 checks" per seed are vacuous (181 of 226 reads over 5 seeds). The real checks of this test are the DMA byte stream, pads, counters and final status at the end (AU1 confirms the byte check works) | `gen_events.py` `t_combined_apb_background`; `vec.txt` op 3 with mask 0 |
| A-02 | High (plan overstates) | Plan/vplan say the APB BFM drives transfers **back to back**; the BFM always deasserts PSEL for at least one cycle between transfers, so no zero-idle transfer was ever run | `tb_gpio_replay.sv` task `apb`; vplan REQ-GPIO-001 stimulus. The G3 bench of 2026-11-24 reports four completion-to-SETUP pairs |
| A-03 | High | REQ-GPIO-013 hardware-over-software priority is not observable by the simulation checks (AU4). Row `passing` is supported by formal `a_raw_int_hw_priority` only | §2 |
| A-04 | High | REQ-GPIO-019 check accepts a range (0..1) for 35 of 36 alignments per seed; it detects a lost clear but not a lost count (AU3) | `gen_events.py` `t_cnt_clear_race`, op 0x1a |
| A-05 | Medium | REQ-GPIO-011 latency window is about 5 PCLK wide (e.g. 7..11 at ratio 1); an extra pipeline stage passes (AU2). The window was widened during development (finding T-002) | `gen_events.py` `t_event_latency` |
| A-06 | Medium | Counter upper bytes and 32-bit wrap never exercised (AU7, AU9) | all counter tests |
| A-07 | Medium | No address above 0x1FF is generated (AU6) | `t_apb_unmapped` |
| A-08 | Medium | Expected value of the same-cycle counter race is selected from DUT-internal nets (`race_pending` from `dut.w_gpio_count_event` and the CSR write enable); latency of GPIO_IN is measured on internal net `dut.w_gpio_in`. Observation only, but the oracle adapts to what the DUT does in that cycle | `tb_gpio_replay.sv` lines with `dut.` |
| A-09 | Low | Assertion non-vacuity is enforced per run only for the APB assertions; DMA and wake assertion hit counters are printed but not required to be non-zero | end of `tb_gpio_replay.sv` |
| A-10 | Low | `a_dma_4phase` is disabled (`ABORTOK`) during abort windows of up to 20 cycles in `t_cap_abort`, `t_cap_disable_pipe` | vectors op 0xf |
| A-11 | Low | Interrupt outputs are compared at settled points only (no cycle-by-cycle check around W1C) | `chk_irq` in `gen_events.py` |
| A-12 | Info (history) | One expected value was changed after the test failed (F-003, counter race): the first oracle contradicted the specification; the change is recorded with the specification quote in `legacy_reportsfindings.md`. No other oracle was changed after a failure; testbench timing fixes T-001..T-004 were made before the baseline | findings T-001..T-005 |
| A-13 | Info | The 22 directed tests compare against specification constants and fail on any mismatch; they look sound, but their original before/after evidence (baseline snapshots) was deleted, so they now only show "pass on current RTL" | `verification/tests/directed/*.tar` |

## 4. What remains trustworthy

- APB read/write data, strobes, PSLVERR, PREADY timing (with idle gaps), register reset values and map: checked against the model on every access (except A-01, A-02, A-07).
- Capture data path, FIFO order, overrun drop, flush, 4-phase handshake, pop on acknowledge: strong (AU1, AU8, original MC mutants killed; byte-by-byte DMA compare).
- Event filter, edge/level modes, masking, injection order at settled points; OSC-only reset; synchronous readback latency (exact 3 and 1 cycles).
- Bounded formal (BMC) for FIFO/handshake and CSR hardware priority; it covers A-03 and AU5 within its depth.

## 5. Required corrections before claiming results

1. Remove or replace the mask-0 reads (A-01): compare CAP_STS and GPIO_IN against the model, or do not count them as checks; report the corrected check count.
2. Change vplan statuses: REQ-GPIO-013 simulation part, REQ-GPIO-019, REQ-GPIO-011, REQ-GPIO-003 from `passing` to `implemented` (weak oracle) until the checks are strengthened; correct the REQ-GPIO-001 stimulus text (no back-to-back) or rely on the G3 bench for it.
3. Strengthen: exact expected count for every clear alignment (compute the alignment from the vector timing), a cycle-accurate latency expectation per clock ratio, addresses above 0x1FF, counters above 255 and a wrap test (preload is not possible through W1C, so formal or a long run is needed), a cycle-level RAW_INT/OVR race check.
4. Add AU2..AU9 to the mutant list and report the score on the combined list.
5. Keep this audit and the G3 results together when presenting to the expert team; the legacy report alone overstates coverage.

## Tóm tắt tiếng Việt

Các test cũ là mô phỏng thật, có so sánh thật với model hoặc hằng số từ spec, không có test nào in PASS mà không kiểm. Nhưng: (1) `t_combined_apb_background` có khoảng một nửa số "check" là đọc với mask 0, không kiểm gì; (2) plan ghi APB back-to-back nhưng BFM chưa bao giờ chạy như vậy; (3) 7/9 mutant kiểm toán độc lập sống sót qua cả 39 test: trễ thêm 1 chu kỳ, mất count sau clear, clear thắng hardware set (RAW_INT, OVR), alias địa chỉ, clear thiếu byte cao, counter bão hòa thay vì wrap; (4) điểm mutation 97% chỉ đúng với bộ mutant do chính tác giả chọn. Các dòng vplan REQ-GPIO-003/011/013/019 đang `passing` cần hạ xuống cho đến khi check được làm chặt. Phần capture, FIFO, DMA handshake và dữ liệu APB thì mạnh (mutant tương ứng bị bắt).

## 6. Resolution (2026-11-24 / 2026-11-25)

All findings were worked on in the testcases and testbench (RTL unchanged); campaign c007 measured the result. Details: `../verification/docs/verification_report_2026-11-25.md`.

| Item | Status |
|---|---|
| A-01 vacuous checks | fixed: background reads are no longer checks; real settled checks added; 0 mask-0 reads in c007 |
| A-02 back-to-back APB | fixed: B2B chains in `t_apb_timing` |
| A-03, A-04, AU3, AU4, AU5 | fixed: exact per-timing-class checks (`t_cnt_clear_race`, `t_raw_int_race`, `t_ovr_w1c_race`); all killed |
| A-05 latency, AU2B | fixed: stage-exact latency check; AU2B (interrupt +1 PCLK) killed |
| A-06, AU7, AU9 | fixed: `t_cnt_upper_bytes` (AU7 killed); formal wrap proof (AU9 killed by formal) |
| A-07, AU6 | fixed: `t_apb_alias_high` (AU6 killed) |
| A-09 | fixed: REQDMA non-vacuity check |
| A-10 | fixed: abort rule based on the capture enable |
| A-08 | kept and documented (observation of internal timing, not of expected values) |
| A-11 | partly: interrupt still compared at settled points outside the race tests |
| A-12, A-13 | unchanged (history; directed baseline evidence lost) |
| AU2 (counter path +1 PCLK) | survives; counter latency is not specified to the cycle |
| Original mutants | MC16 now killed (`t_cap_disable_pipe`); MC15 survives (EX-002) |

c007: 215/215 regression, 22/22 directed, mutation 46/49 (94 %) on 49 mutants including the 10 audit mutants, counter wrap proven by k-induction, BMC and covers pass. vplan statuses were reset and re-derived from c007: 41 passing, 6 implemented (formal part never written). Every testcase now has a header with purpose, software flow and checkpoints (`../verification/docs/testcase_catalog_2026-11-24.md`).

Addendum 2026-11-25: HDS v2.7 states the DMA request timing and the counter update cycle; `t_dma_pop_ack` and `t_cnt_clear_race` check them exactly. Campaign c008: 215/215 regression, 22/22 directed, mutation **48/49 (98 %)**; MC15 and AU2 are now killed, the only survivor AU9 is killed by the formal wrap proof.
