# VLSIT GPIO 2.0 - Formal Verification Report

| Item | Value |
|---|---|
| Date | 2026-12-27 |
| Design | `rtl_v2` with the fixes of BUG-010 to BUG-014, based on commit `3deec93` |
| Plan | `gpio_formal_test_plan.md`, revision 5, approved 2026-12-27 |
| Tool | Yosys 0.72+51 with the slang plugin, engine ABC `pdr` (unbounded proof) |
| Overall result | **Passed: 80 of 80 as expected, 0 failed, 0 undecided** |

## 1. Summary

| Group | Runs | As expected | Result |
|---|---|---|---|
| HS, request/acknowledge handshake | 1 | 9 of 9 | proven |
| DMA channels | 1 | 8 of 8 | proven |
| LOCK, configuration lock in `m_gpio_ctrl` | 1 | 14 of 14 | proven |
| LTOP, lock at the pads of `m_gpio_top` | 1 | 5 of 5 | proven |
| WAKE, `PARA_SYNC_STAGES` = 2 | 1 | 16 of 16 | proven |
| WAKE, `PARA_SYNC_STAGES` = 3 | 1 | 16 of 16 | proven |
| VLD, level crossing after a reset (2 and 3 stages, 2 stages without debounce) | 3 | 12 of 12 | proven |

Every cover was reached, so no proven assertion is vacuous for lack of its scenario.

## 2. Earlier failures and their closure

The run of plan revision 2 (2026-12-25, commit `c287e4b`) gave 59 of 62 results as expected.

### 2.1 `as_wcl_mask` (WCL-007, CDC-004), `PARA_SYNC_STAGES` = 3 - cause class: RTL

An APB reset alone, during a wake clear, returned the request toggle to 0. The AON side took this as another request, and new clears were accepted on its late acknowledge changes, so the mask changed while a request was on its way. Recorded as **BUG-009** and fixed in the RTL (DEC-029). The original RTL still fails this property with the reset synchronizers of revision 3 in the wrapper; the fixed RTL passes it for both stage counts.

### 2.2 `as_wcl_poll` (WCL-004, 11.2.9), both stage counts - cause class: property

An AON reset that cleared the status was taken as the end of a poll. The property was corrected with the approval of revision 3 and is proven for both stage counts.

### 2.3 `as_wcl_sts` (WCL-006), both stage counts, during revision 4 - cause class: property

With the synchronized mask the old form compared the status with a newer mask than the one the clear uses. An AON reset next to a returning acknowledge, followed by two clears before the bound, reached this case; the RTL applied the mask of the first clear correctly. WCL-006 was corrected and WCL-008 added, both with the approval of revision 4.

### 2.4 Properties VLD-001 (REQ-RESET-002) on the RTL before DEC-031 - cause class: RTL

The old RTL fails the edge, level and wake properties: an AON reset alone gave a false pin edge or wake-up (**BUG-013**, **BUG-014**). The fixed RTL passes them in all three runs. A first version of the fix, not released, let the valid flag return for one cycle after a short reset; these properties found it.

## 3. Requirement verdicts

| Requirement | Verdict |
|---|---|
| REQ-IF-002 (request/acknowledge protocol), SVA-001 | verified |
| REQ-IF-005 (own acknowledge per channel) | verified |
| REQ-FUNC-019 (one request per pin edge) | verified for 2 channels |
| REQ-FUNC-020, OP-014, DEC-027 (configuration lock) | verified for 2 pins |
| REQ-FUNC-013, DEC-028, DEC-029, DEC-030 (status and wake clear) | verified, including the bound of the first clear after a reset. A clear accepted before an AON reset has settled has no guaranteed result (WCL-002, WCL-005) |
| REQ-RESET-002, CDC-003, DEC-031 (no pin edge or wake-up from a reset) | verified for one pin with a constant pad, both resets at any time, 2 and 3 stages, with and without debounce logic, under REQ-CLK-001 |
| CDC-004 (stable mask) | verified for 2 and 3 stages for every clear with a guarantee (WCL-007, WCL-008). The change of the mask by an APB reset itself is taken by the mask synchronizers and is not a subject of these properties |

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
| LTOP | `c_top_pad` | cover | COVERED | 17 |
| LTOP | `as_top_undo` | assert | PROVEN | - |
| LTOP | `c_top_undo` | cover | COVERED | 15 |
| LTOP | `c_top_undo_od` | cover | COVERED | 28 |
| WAKE_S2 | `as_wcl_req` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_req` | cover | COVERED | 38 |
| WAKE_S2 | `as_wcl_busy` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_busy` | cover | COVERED | 39 |
| WAKE_S2 | `as_wcl_accept` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_accept` | cover | COVERED | 43 |
| WAKE_S2 | `as_wcl_poll` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_poll` | cover | COVERED | 67 |
| WAKE_S2 | `as_wcl_done` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_done` | cover | COVERED | 40 |
| WAKE_S2 | `as_wcl_sts` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_sts` | cover | COVERED | 90 |
| WAKE_S2 | `as_wcl_mask` | assert | PROVEN | - |
| WAKE_S2 | `as_wcl_held` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_held` | cover | COVERED | 65 |
| WAKE_S2 | `c_wcl_mask` | cover | COVERED | 29 |
| WAKE_S3 | `as_wcl_req` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_req` | cover | COVERED | 43 |
| WAKE_S3 | `as_wcl_busy` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_busy` | cover | COVERED | 52 |
| WAKE_S3 | `as_wcl_accept` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_accept` | cover | COVERED | 55 |
| WAKE_S3 | `as_wcl_poll` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_poll` | cover | COVERED | 97 |
| WAKE_S3 | `as_wcl_done` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_done` | cover | COVERED | 101 |
| WAKE_S3 | `as_wcl_sts` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_sts` | cover | COVERED | 62 |
| WAKE_S3 | `as_wcl_mask` | assert | PROVEN | - |
| WAKE_S3 | `as_wcl_held` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_held` | cover | COVERED | 57 |
| WAKE_S3 | `c_wcl_mask` | cover | COVERED | 37 |
| VLD_S2 | `as_vld_edge` | assert | PROVEN | - |
| VLD_S2 | `as_vld_lvl` | assert | PROVEN | - |
| VLD_S2 | `as_vld_wake` | assert | PROVEN | - |
| VLD_S2 | `c_vld_again` | cover | COVERED | 76 |
| VLD_S3 | `as_vld_edge` | assert | PROVEN | - |
| VLD_S3 | `as_vld_lvl` | assert | PROVEN | - |
| VLD_S3 | `as_vld_wake` | assert | PROVEN | - |
| VLD_S3 | `c_vld_again` | cover | COVERED | 87 |
| VLD_S2N | `as_vld_edge` | assert | PROVEN | - |
| VLD_S2N | `as_vld_lvl` | assert | PROVEN | - |
| VLD_S2N | `as_vld_wake` | assert | PROVEN | - |
| VLD_S2N | `c_vld_again` | cover | COVERED | 66 |

## 5. Fault check

26 single faults in copies of the fixed RTL; 26 detected: WK1 to WK9 and VL1 to VL4 with revision 5, the other 13 with revision 3 (their RTL and properties are unchanged). No assertion fails on the unmodified RTL. The count is not verification evidence.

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
| WK1 | WAKE_S2 | request does not wait for the acknowledge | DETECTED | as_wcl_busy as_wcl_done as_wcl_mask as_wcl_held |
| WK2 | WAKE_S2 | no acknowledge | DETECTED | as_wcl_accept as_wcl_poll as_wcl_done as_wcl_sts |
| WK3 | WAKE_S2 | clear ignores the mask | DETECTED | as_wcl_sts |
| WK4 | WAKE_S3 | clear ready flag ignored (the old RTL) | DETECTED | as_wcl_busy as_wcl_done as_wcl_mask as_wcl_held |
| WK5 | WAKE_S3 | clear ready 2 cycles early | DETECTED | as_wcl_busy as_wcl_done |
| WK6 | WAKE_S3 | clear ready ignores an APB reset | DETECTED | as_wcl_busy as_wcl_done as_wcl_mask as_wcl_held |
| WK7 | WAKE_S3 | clear ready never returns | DETECTED | as_wcl_accept |
| WK8 | WAKE_S2 | clear one cycle early | DETECTED | as_wcl_held |
| WK9 | WAKE_S2 | acknowledge before the clear | DETECTED | as_wcl_sts as_wcl_held |
| VL1 | VLD | valid flag after one initialized cycle | DETECTED | as_vld_edge as_vld_lvl |
| VL2 | VLD | level reset not delayed | DETECTED | as_vld_edge as_vld_lvl |
| VL3 | VLD | debounce on before the levels are valid (BUG-013) | DETECTED | as_vld_edge as_vld_lvl |
| VL4 | VLD | valid flag 3 cycles early | DETECTED | as_vld_edge as_vld_lvl as_vld_wake |

DM1 was not detected in the previous run; `as_dma_once` (DMA-003) detects it. WK4 to WK7 test the fix of BUG-009, WK8 and WK9 the clear timing of DEC-030, VL1 to VL4 the reset order of DEC-031.

## 6. Changes since the previous run

- RTL: fixes of BUG-013 and BUG-014 (DEC-031).
- Properties: the additions of revision 5, listed in section 12 of the plan.
- `run_formal.py`: three runs added.

## 7. Limits

- 2 pins, 1 pin in VLD; debounce off in WAKE; counters, debounce and wake off in LTOP.
- Synchronizer cells are replaced by a model in which a changed bit may arrive one cycle late. Glitches are not modelled.
- VLD uses a constant pad. It does not check the event pulse of a level trigger or a pattern match, which an AON reset alone repeats while the pad keeps the condition true.
- Not covered: SVA-002 and SVA-004 to SVA-007, capture data path, debounce, parity and safe state.
- SR-002 and SR-003 of `gpio_spec_review.md` are open.
- No CDC or RDC tool was run on the reset paths `u_rst_sync_hs` and `u_rst_lvl`.

## 8. Related files

| File | Purpose |
|---|---|
| `gpio_formal_test_plan.md` | plan and approvals |
| `gpio_formal_inventory.csv` | properties and status |
| `gpio_formal_results.csv` | result per run and property |
| `gpio_spec_review.md` | specification findings |
| `sva/` | property code and models |
| `../scripts/run_formal.py` | runner: `python run_formal.py --build-dir <new folder> prove` |
| `../bug_report.md` | BUG-009 to BUG-014 |
| `../coverage_report.md` | simulation coverage |
