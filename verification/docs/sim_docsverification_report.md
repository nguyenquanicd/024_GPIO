# GPIO v2.6 verification pilot / Mô phỏng pilot GPIO v2.6

Date 2026-11-24. Block level. G1 and pilot approved by the project user. [Decision record](00_plan/pilot_approval_2026-11-24.md).

| Configuration | Test | Seed | Checks reported by the harness | Result |
|---|---|---:|---:|---|
| cfg_default | t_combined_pixel_stream | 1 | 44 | PASS |
| cfg_default | t_combined_apb_background | 1 | 74 | PASS |
| cfg_default | t_combined_reset_in_flight | 1 | 33 | PASS |
| cfg_async_csr | t_csr_async_access | 1 | 93 | PASS |

The successful run compiled both configurations with Icarus Verilog 14.0 development build (s20260301-541-gb25510638-dirty), generated vectors for the wrapper and ran each case to a zero exit and a harness PASS. The three generated vectors match campaign c006 byte for byte. The normalized test result, coverage counter and latency lines match for all four cases. The input build manifest hashes remained unchanged. See [invocation](../runs/gpio_v26_pilot_20261124_05/invocation.json), [subprocess records](../runs/gpio_v26_pilot_20261124_05/subprocesses.jsonl), [comparison](../runs/gpio_v26_pilot_20261124_05/pilot_comparison.json) and [artifact hashes](../runs/gpio_v26_pilot_20261124_05/artifact_hashes.json).

The Windows Job Object limited the entire process tree to 128 MiB committed memory. The peak was **26,439,680 bytes (25.2 MiB)**. The sampled available host RAM stayed above its 1 GiB reserve, with a minimum of **1,591,332,864 bytes (1.48 GiB)**. Run outputs occupied approximately 0.54 MiB before the resource record and integrity files. No waveform was collected per the approved policy. [Measured resource usage](../runs/gpio_v26_pilot_20261124_05/resource_usage.json).

## Triage and scope

- Attempts 01–04 stopped at compiler exit. Attempt 03 recorded Windows exit `0xC0000005` at Icarus. A workspace-local temporary directory and verbose compile did not correct it. One admission check for attempt 04 also briefly rejected insufficient host RAM before a later attempt ran. Attempt 05 completed outside the sandbox with the same resource limits. This establishes a working execution path. The internal cause of the Windows exception is unconfirmed.
- The four pilot cases do not hit a full FIFO. The maximum observed occupancy in the three wrapper cases was one entry. They provide no coverage credit for option A, overrun priority or full-at-pop behavior.
- FIFO option A is approved. Its cycle-aware checker and directed DUT case are proposed for G3. APB zero-idle, modulo-2^32 wrap and the other previously reported open obligations remain open.
- No new mutation, formal, per-obligation closure, code coverage or sealed cold replay was executed. The previous formal and mutation results remain historical. Existing report and coverage history are in [the earlier verification report](../../verification/reports/verification_report.md). No waiver or exclusion was credited in this pilot.

| Rule / Gate | Pilot status |
|---|---|
| R-100, R-109, R-111 | Four test executions recorded with configuration, seed, timeout and raw outcomes. |
| R-104, R-105, R-113, R-230 | G1 and FIFO option A recorded. Named-owner model/coverage and sign-off decisions remain open. |
| R-112, R-117, R-118, R-234 | Raw per-case logs and file hashes retained. AI generated the supervisor, recorder and this report. A schema v2 result producer and complete provenance package remain open. |
| R-200–R-207, R-267–R-270 | Diagnostic comparison only. Counter lines are not a reviewed denominator or qualified per-property coverage. |
| R-218 | Compiler crash classified as a tool/environment failure for the pilot. |
| R-272–R-280 | Fresh run folders, exact command receipts, measured memory, waveform decision and hashes retained. Immutable snapshot and full cold replay remain open. |

## Tóm tắt tiếng Việt

Pilot **PASS 4/4** trên hai cấu hình, với đỉnh RAM **25,2 MiB** và RAM máy thấp nhất đo được **1,48 GiB**. So sánh các kết quả quan sát với c006 đều khớp. Đây là bằng chứng pilot. Trường hợp FIFO đầy và pop đồng thời theo phương án A, các nghĩa vụ còn mở và sign-off vẫn cần kiểm chứng. Xem [hồ sơ duyệt G3](00_plan/g3_model_coverage_review_2026-11-24.md).

## G3 follow-up, 2026-11-24

[Human decision](00_plan/g3_approval_2026-11-24.md). The G3 directed run passed **214 checks** on cfg_default. Testbench: [tb_gpio_g3.sv](../tb/tb_gpio_g3.sv). Every run was serialized under a 128 MiB Windows Job Object cap and a 1 GiB host reserve.

| Scope | Measured result |
|---|---|
| FIFO option A, REQ-GPIO-026/027/030 | From [A,B,C,D], simultaneous DMA pop and capture E set OVR. [B,C,D] drained in order and the subsequent head was zero. Early pop and simultaneous pop with a nonfull FIFO both retained E. |
| APB REQ-GPIO-001/004, PROTO-APB-3.1/3.3; pads REQ-GPIO-008 | Four consecutive completion-to-SETUP pairs with no idle. Wait and completion cycles, address/data, readback with OE asserted and PPROT changes checked. |
| IRQ and OVR REQ-GPIO-013/014/027 | Ten sampled IRQ cycles around W1C while injection was active. A coincident FIFO drop dominated W1C. Normal W1C cleared OVR on a separate transfer. |
| Checker qualification | Four isolated RTL mutants killed with the intended failure: accept E during full pop, software clear priority for OVR, software clear priority for RAW_INT, and early PREADY. No production RTL was changed. |
| Counter, REQ-GPIO-018/019, OB-021 | Count-event cover reached on eight pins in the original formal harness. All-eight counter proof remains open after a checker reset-history failure. Event cover isn't a proof or a wrap witness. |

[Directed log](../runs/gpio_g3_directed_02/supervisor.log) · [Run index and artifact hashes](g3_run_index_2026-11-24.json).

### Triage

- Directed attempt 01 observed 0x5B in RAW_INT after the preceding pad test. The test had left legitimate pad events pending. The rerun reset the DUT before the interrupt scenario and retained the original expected value. Attempt 01 remains available. The OVR and IRQ priority mutations confirm the relevant W1C races.
- Formal attempt 01 hit duplicate Yosys assertion labels in a generate loop. Labels were removed with the expressions unchanged. The second attempt launched two Z3 jobs concurrently and hit the hard memory cap. The same compiled model was rerun with separate base and induction jobs. Those stayed within the cap but exposed the reset-history issue.
- In [the retained counterexample](../runs/gpio_g3_counter_trace_01/counterexample.vcd), the old sample captures a valid count and a counted event while bus reset is high at solver trace time 0. At time 10 bus reset asserts and the count legally becomes zero. The checker history stays valid, then compares the post-reset zero against the pre-reset count plus one when reset is high again at 20/30. HDS v2.6 section 6.1 and REQ-GPIO-022 require reset to clear the count. This is a verification-checker defect for the shown counterexample.
- Proposed checker-only correction: clear g3_past_valid on asynchronous assertion of i_gpio_pclk_rst_n, then set it on the first enabled PCLK edge. Keep the same modulo expressions and trigger, and add a cover for the first pair of valid samples after reset. Preserve the original counterexample and rerun base, induction and cover. Human review is pending under R-243. This is not a waiver.
- Formal counter cover used 112.77 MiB peak. Directed verification used 25.03 MiB, and the largest directed mutant used 25.12 MiB. No general RTL waveform dump or new full campaign coverage was produced. The formal trace was retained for targeted failure triage. No G5/G6 or schema v2 closure is claimed.
