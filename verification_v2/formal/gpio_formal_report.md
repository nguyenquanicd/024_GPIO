# VLSIT GPIO 2.0 - Formal Verification Report

| Item | Value |
|---|---|
| Date | 2026-12-26 |
| Design | `rtl_v2` with the fix of BUG-009, based on commit `c287e4b` |
| Plan | `gpio_formal_test_plan.md`, revision 3, approved 2026-12-26 |
| Tool | Yosys 0.72+51 with the slang plugin, engine ABC `pdr` (unbounded proof) |
| Overall result | **Passed: 64 of 64 as expected, 0 failed, 0 undecided** |

## 1. Summary

| Group | Runs | As expected | Result |
|---|---|---|---|
| HS, request/acknowledge handshake | 1 | 9 of 9 | proven |
| DMA channels | 1 | 8 of 8 | proven |
| LOCK, configuration lock in `m_gpio_ctrl` | 1 | 14 of 14 | proven |
| LTOP, lock at the pads of `m_gpio_top` | 1 | 5 of 5 | proven |
| WAKE, `PARA_SYNC_STAGES` = 2 | 1 | 14 of 14 | proven |
| WAKE, `PARA_SYNC_STAGES` = 3 | 1 | 14 of 14 | proven |

Every cover was reached, so no proven assertion is vacuous for lack of its scenario.

## 2. Failures of the previous run and their closure

The run of plan revision 2 (2026-12-25, commit `c287e4b`) gave 59 of 62 results as expected.

### 2.1 `as_wcl_mask` (WCL-007, CDC-004), `PARA_SYNC_STAGES` = 3 - cause class: RTL

An APB reset alone, during a wake clear, returned the request toggle to 0. The AON side took this as another request, and new clears were accepted on its late acknowledge changes, so the mask changed while a request was on its way. Recorded as **BUG-009** and fixed in the RTL (DEC-029). The original RTL still fails this property with the reset synchronizers of revision 3 in the wrapper; the fixed RTL passes it for both stage counts.

### 2.2 `as_wcl_poll` (WCL-004, 11.2.9), both stage counts - cause class: property

An AON reset that cleared the status was taken as the end of a poll. The property was corrected with the approval of revision 3 and is proven for both stage counts.

## 3. Requirement verdicts

| Requirement | Verdict |
|---|---|
| REQ-IF-002 (request/acknowledge protocol), SVA-001 | verified |
| REQ-IF-005 (own acknowledge per channel) | verified |
| REQ-FUNC-019 (one request per pin edge) | verified for 2 channels |
| REQ-FUNC-020, OP-014, DEC-027 (configuration lock) | verified for 2 pins |
| REQ-FUNC-013, DEC-028, DEC-029 (status and wake clear) | verified, including the bound of the first clear after a reset. A clear accepted before an AON reset has settled has no guaranteed result (WCL-002, WCL-005) |
| CDC-004 (stable mask) | verified for 2 and 3 stages, with resets of either domain at any time |

## 4. Results per property

`frame` is the step of the trace that reaches a cover or breaks an assertion.

| Run | Property | Kind | Status | Frame |
|---|---|---|---|---|
| HS | `as_hs_rise` | assert | PROVEN | - |
| HS | `c_hs_rise` | cover | COVERED | 3 |
| HS | `as_hs_fall` | assert | PROVEN | - |
| HS | `c_hs_fall` | cover | COVERED | 4 |
| HS | `c_hs_withdraw` | cover | COVERED | 4 |
| HS | `as_hs_done` | assert | PROVEN | - |
| HS | `c_hs_done` | cover | COVERED | 4 |
| HS | `as_hs_reset` | assert | PROVEN | - |
| HS | `c_hs_reset` | cover | COVERED | 1 |
| DMA | `as_dma_rise` | assert | PROVEN | - |
| DMA | `c_dma_rise` | cover | COVERED | 8 |
| DMA | `as_dma_fall` | assert | PROVEN | - |
| DMA | `c_dma_fall0` | cover | COVERED | 13 |
| DMA | `c_dma_fall1` | cover | COVERED | 8 |
| DMA | `c_dma_fall2` | cover | COVERED | 11 |
| DMA | `as_dma_once` | assert | PROVEN | - |
| DMA | `c_dma_once` | cover | COVERED | 7 |
| LOCK | `as_lock_state` | assert | PROVEN | - |
| LOCK | `c_lock_state` | cover | COVERED | 9 |
| LOCK | `c_lock_rekey` | cover | COVERED | 4 |
| LOCK | `c_lock_disarm` | cover | COVERED | 3 |
| LOCK | `as_lock_out` | assert | PROVEN | - |
| LOCK | `c_lock_out` | cover | COVERED | 5 |
| LOCK | `as_lock_oe` | assert | PROVEN | - |
| LOCK | `c_lock_oe` | cover | COVERED | 6 |
| LOCK | `as_lock_undo` | assert | PROVEN | - |
| LOCK | `c_lock_undo` | cover | COVERED | 5 |
| LOCK | `as_lock_quiet` | assert | PROVEN | - |
| LOCK | `c_lock_quiet` | cover | COVERED | 5 |
| LOCK | `as_lock_viol` | assert | PROVEN | - |
| LOCK | `c_lock_viol` | cover | COVERED | 6 |
| LTOP | `as_top_pad` | assert | PROVEN | - |
| LTOP | `c_top_pad` | cover | COVERED | 26 |
| LTOP | `as_top_undo` | assert | PROVEN | - |
| LTOP | `c_top_undo` | cover | COVERED | 16 |
| LTOP | `c_top_undo_od` | cover | COVERED | 16 |
| WAKE_S2 | `as_wcl_req` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_req` | cover | COVERED | 32 |
| WAKE_S2 | `as_wcl_busy` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_busy` | cover | COVERED | 42 |
| WAKE_S2 | `as_wcl_accept` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_accept` | cover | COVERED | 45 |
| WAKE_S2 | `as_wcl_poll` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_poll` | cover | COVERED | 51 |
| WAKE_S2 | `as_wcl_done` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_done` | cover | COVERED | 31 |
| WAKE_S2 | `as_wcl_sts` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_sts` | cover | COVERED | 36 |
| WAKE_S2 | `as_wcl_mask` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_mask` | cover | COVERED | 27 |
| WAKE_S3 | `as_wcl_req` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_req` | cover | COVERED | 43 |
| WAKE_S3 | `as_wcl_busy` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_busy` | cover | COVERED | 48 |
| WAKE_S3 | `as_wcl_accept` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_accept` | cover | COVERED | 47 |
| WAKE_S3 | `as_wcl_poll` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_poll` | cover | COVERED | 60 |
| WAKE_S3 | `as_wcl_done` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_done` | cover | COVERED | 42 |
| WAKE_S3 | `as_wcl_sts` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_sts` | cover | COVERED | 56 |
| WAKE_S3 | `as_wcl_mask` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_mask` | cover | COVERED | 31 |

## 5. Fault check

20 single faults in copies of the fixed RTL; 20 detected. No assertion fails on the unmodified RTL. The count is not verification evidence.

| Fault | Group | Change | Result | Failing assertions |
|---|---|---|---|---|
| HS1 | HS | request does not wait for ack low | DETECTED | as_hs_rise as_hs_done |
| HS2 | HS | done without enable | DETECTED | as_hs_done |
| HS3 | HS | wait state left only by disable | DETECTED | as_hs_rise |
| HS4 | HS | request not withdrawn on disable | DETECTED | as_hs_fall |
| DM1 | DMA | pending flag never cleared by done | DETECTED | as_dma_once |
| DM2 | DMA | request does not wait for ack low | DETECTED | as_dma_rise |
| LK1 | LOCK | lock is not permanent | DETECTED | as_lock_state as_lock_out as_lock_oe as_lock_undo as_lock_quiet as_lock_viol |
| LK2 | LOCK | access does not disarm | DETECTED | as_lock_state as_lock_out as_lock_oe as_lock_undo as_lock_quiet as_lock_viol |
| LK3 | LOCK | lock set without key | DETECTED | as_lock_state as_lock_out as_lock_oe as_lock_undo as_lock_quiet as_lock_viol |
| LK4 | LOCK | unarmed lock set not flagged | DETECTED | as_lock_viol |
| LK5 | LOCK | safe enable not restored | DETECTED | as_lock_undo |
| LT1 | LTOP | open drain not restored | DETECTED | as_top_undo |
| LT2 | LTOP | output enable not restored | DETECTED | as_top_undo |
| WK1 | WAKE_S2 | request does not wait for the acknowledge | DETECTED | as_wcl_busy as_wcl_done as_wcl_mask |
| WK2 | WAKE_S2 | no acknowledge | DETECTED | as_wcl_accept as_wcl_poll as_wcl_done as_wcl_sts |
| WK3 | WAKE_S2 | clear ignores the mask | DETECTED | as_wcl_sts |
| WK4 | WAKE_S3 | clear ready flag ignored (the old RTL) | DETECTED | as_wcl_busy as_wcl_done as_wcl_mask |
| WK5 | WAKE_S3 | clear ready 2 cycles early | DETECTED | as_wcl_busy as_wcl_done undecided: as_wcl_poll |
| WK6 | WAKE_S3 | clear ready ignores an APB reset | DETECTED | as_wcl_busy as_wcl_done as_wcl_mask |
| WK7 | WAKE_S3 | clear ready never returns | DETECTED | as_wcl_accept |

DM1 was not detected in the previous run; `as_dma_once` (DMA-003) detects it. WK4 to WK7 test the fix of BUG-009.

## 6. Changes since the previous run

- RTL: fix of BUG-009.
- Properties: the changes of revision 3, listed in section 12 of the plan.
- `run_formal.py`: unchanged.

## 7. Limits

- 2 pins; debounce off in WAKE; counters, debounce and wake off in LTOP.
- Synchronizer cells are replaced by a model in which a changed bit may arrive one cycle late. Glitches and a mask bus with different bit delays are not modelled.
- Not covered: SVA-002 and SVA-004 to SVA-007, capture data path, debounce, parity and safe state.
- SR-002 and SR-003 of `gpio_spec_review.md` are open.
- No CDC or RDC tool was run on the new reset path (`u_rst_sync_hs`).

## 8. Related files

| File | Purpose |
|---|---|
| `gpio_formal_test_plan.md` | plan and approvals |
| `gpio_formal_inventory.csv` | properties and status |
| `gpio_formal_results.csv` | result per run and property |
| `gpio_spec_review.md` | specification findings |
| `sva/` | property code and models |
| `../scripts/run_formal.py` | runner: `python run_formal.py --build-dir <new folder> prove` |
| `../bug_report.md` | BUG-009 |
| `../coverage_report.md` | simulation coverage |
