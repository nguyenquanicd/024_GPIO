# VLSIT GPIO 2.0 - Formal Verification Report

| Item | Value |
|---|---|
| Date | 2026-12-31 |
| Design | `rtl_v2` at commit `1787d7f` (GPIO 2.1 with `PARA_ASIL_TARGET`, fixes up to BUG-024). All 22 runs were done on this RTL |
| Plan | `gpio_formal_test_plan.md`, revision 8 (SFP-004 and SFP-005 follow DEC-048, SFP-007 and SFP-008 added; approved by the user on 2026-12-31). The connection of `i_d_r` in the wrappers of SFS and SFE came after this approval and was approved by the user on the same day, after the runs (Q-007) |
| Tool | Yosys 0.72+51 with the slang plugin, engine ABC `pdr` (unbounded proof); one cover found with ABC `bmc3` |
| Overall result | **Not complete: 158 of 160 as expected, 0 failed, 2 undecided** |

## 1. Summary

| Group | Runs | As expected | Result |
|---|---|---|---|
| HS, request/acknowledge handshake | 1 | 9 of 9 | proven |
| DMA channels | 1 | 8 of 8 | proven |
| LOCK, configuration lock in `m_gpio_ctrl` | 1 | 14 of 14 | proven |
| LTOP, lock at the pads of `m_gpio_top` | 1 | 5 of 5 | proven |
| WAKE, wake clear, 2 and 3 stages | 2 | 32 of 32 | proven |
| VLD, level crossing after a reset, 2 and 3 stages, 2 stages without debounce | 3 | 12 of 12 | proven |
| **Safety:** WAKE with doubled synchronizers | 1 | 14 of 16 | `as_wcl_done` UNDECIDED, `as_wcl_held` UNDECIDED |
| **Safety:** VLD with doubled synchronizers | 1 | 4 of 4 | proven |
| **Safety:** SFS, duplicate synchronizers (SM-11), 2 and 3 stages | 2 | 8 of 8 | proven |
| **Safety:** SFD, lockstep start, compare and watchdog (SM-07, SM-08), 2 and 3 stages | 2 | 18 of 18 | proven |
| **Safety:** SFP, two overrides at the pads (SM-13) | 1 | 6 of 6 | proven |
| **Safety:** SFE, a lasting difference of two synchronizers is reported (SM-11), 2 and 3 stages | 2 | 4 of 4 | proven |
| **Safety:** SFH, vote of three requests, second hold flag and compare (SM-13), levels 2 and 1 | 2 | 16 of 16 | proven |
| **Safety:** SFR, without a fault both hold flags are equal and there is no alarm (SM-13, DEC-048), levels 2 and 1 | 2 | 8 of 8 | proven |

Every cover was reached, so no proven assertion is vacuous for lack of its scenario. SFD-002 has no cover of its own; `c_sfd_dist` and `c_sfd_find` of the same runs show that both resets are released and the compare runs.

**Undecided is not a pass.** The engine gave no answer within its time limit, and it found no counterexample either: WAKE_S2D `as_wcl_done` and `as_wcl_held` (10 min each on this RTL; 120 min each on the RTL before BUG-019, also without an answer).

Three other results needed more than the normal time limit: WAKE_S3 `as_wcl_held` was proven in a run of its own with a limit of 2 h (2597 s; 1938 s on the earlier RTL); WAKE_S2D `as_wcl_poll` was proven in a run of its own with a limit of 1 h (310 s), and WAKE_S2D `c_wcl_poll` was reached by the bounded search `bmc3` at step 49.

## 2. Earlier failures and their closure

The run of plan revision 2 (2026-12-25, commit `46a1e23`) gave 59 of 62 results as expected.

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
| REQ-FUNC-013, DEC-028, DEC-029, DEC-030 (status and wake clear) | verified, including the bound of the first clear after a reset. A clear accepted before an AON reset has settled has no guaranteed result (WCL-002, WCL-005). With doubled synchronizers (safety level), `as_wcl_done`, `as_wcl_held` have no answer, so that part is **not proven at the safety levels** |
| REQ-RESET-002, CDC-003, DEC-031 (no pin edge or wake-up from a reset) | verified for one pin with a constant pad, both resets at any time, 2 and 3 stages, with and without debounce logic, under REQ-CLK-001 |
| CDC-004 (stable mask) | verified for 2 and 3 stages for every clear with a guarantee (WCL-007, WCL-008). The change of the mask by an APB reset itself is taken by the mask synchronizers and is not a subject of these properties. WCL-008 has no answer in WAKE_S2D |
| REQ-FUNC-028 (compare with the copy, start after a reset) | verified in part: `m_gpio_dcls` with a small state machine in place of the core, 2 and 3 stages, resets at any time. The real core and its copy are compared in simulation and fault injection |
| REQ-FUNC-029 (reset compare and watchdog) | verified for: no false alarm, and a stuck reset of the copy is reported within 18 cycles. The report of a stuck main reset synchronizer is a simulation result |
| REQ-FUNC-030 (doubled synchronizers) | verified for: no false alarm and no added delay, for a level longer than one destination clock period (AOU-14); and for: a difference of 4 cycles in a row on a watched bit is reported in the next cycle, a shorter one and an unwatched bit are not |
| REQ-FUNC-034 (doubled safe control) | verified at both levels: the request is the majority of three synchronizers, the second hold flag follows its rules, both hold flags are equal without a fault, a difference of 4 cycles in a row is reported and a shorter one is not, and there is no alarm without a fault while the request keeps each level for at least 2 cycles. Verified at level 2: either override alone gives the safe level at the pads. **Not verified here:** the second bus logic and the error injection |
| REQ-FUNC-027, 031, 032, 033 | no formal property; evidence by simulation and fault injection (`../dv_spec.md`, section 6.5) |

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
| DMA | `c_dma_rise` | cover | COVERED | 5 |
| DMA | `as_dma_fall` | assert | PROVEN | - |
| DMA | `c_dma_fall0` | cover | COVERED | 6 |
| DMA | `c_dma_fall1` | cover | COVERED | 6 |
| DMA | `c_dma_fall2` | cover | COVERED | 6 |
| DMA | `as_dma_once` | assert | PROVEN | - |
| DMA | `c_dma_once` | cover | COVERED | 6 |
| LOCK | `as_lock_state` | assert | PROVEN | - |
| LOCK | `c_lock_state` | cover | COVERED | 9 |
| LOCK | `c_lock_rekey` | cover | COVERED | 4 |
| LOCK | `c_lock_disarm` | cover | COVERED | 3 |
| LOCK | `as_lock_out` | assert | PROVEN | - |
| LOCK | `c_lock_out` | cover | COVERED | 5 |
| LOCK | `as_lock_oe` | assert | PROVEN | - |
| LOCK | `c_lock_oe` | cover | COVERED | 6 |
| LOCK | `as_lock_undo` | assert | PROVEN | - |
| LOCK | `c_lock_undo` | cover | COVERED | 6 |
| LOCK | `as_lock_quiet` | assert | PROVEN | - |
| LOCK | `c_lock_quiet` | cover | COVERED | 5 |
| LOCK | `as_lock_viol` | assert | PROVEN | - |
| LOCK | `c_lock_viol` | cover | COVERED | 6 |
| LTOP | `as_top_pad` | assert | PROVEN | - |
| LTOP | `c_top_pad` | cover | COVERED | 19 |
| LTOP | `as_top_undo` | assert | PROVEN | - |
| LTOP | `c_top_undo` | cover | COVERED | 15 |
| LTOP | `c_top_undo_od` | cover | COVERED | 16 |
| WAKE_S2 | `as_wcl_req` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_req` | cover | COVERED | 36 |
| WAKE_S2 | `as_wcl_busy` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_busy` | cover | COVERED | 42 |
| WAKE_S2 | `as_wcl_accept` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_accept` | cover | COVERED | 52 |
| WAKE_S2 | `as_wcl_poll` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_poll` | cover | COVERED | 55 |
| WAKE_S2 | `as_wcl_done` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_done` | cover | COVERED | 35 |
| WAKE_S2 | `as_wcl_sts` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_sts` | cover | COVERED | 91 |
| WAKE_S2 | `as_wcl_mask` | assert | PROVEN | - |
| WAKE_S2 | `as_wcl_held` | assert | PROVEN | - |
| WAKE_S2 | `c_wcl_held` | cover | COVERED | 52 |
| WAKE_S2 | `c_wcl_mask` | cover | COVERED | 30 |
| WAKE_S3 | `as_wcl_req` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_req` | cover | COVERED | 41 |
| WAKE_S3 | `as_wcl_busy` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_busy` | cover | COVERED | 51 |
| WAKE_S3 | `as_wcl_accept` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_accept` | cover | COVERED | 48 |
| WAKE_S3 | `as_wcl_poll` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_poll` | cover | COVERED | 72 |
| WAKE_S3 | `as_wcl_done` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_done` | cover | COVERED | 61 |
| WAKE_S3 | `as_wcl_sts` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_sts` | cover | COVERED | 100 |
| WAKE_S3 | `as_wcl_mask` | assert | PROVEN | - |
| WAKE_S3 | `as_wcl_held` | assert | PROVEN | - |
| WAKE_S3 | `c_wcl_held` | cover | COVERED | 73 |
| WAKE_S3 | `c_wcl_mask` | cover | COVERED | 36 |
| WAKE_S2D | `as_wcl_req` | assert | PROVEN | - |
| WAKE_S2D | `c_wcl_req` | cover | COVERED | 34 |
| WAKE_S2D | `as_wcl_busy` | assert | PROVEN | - |
| WAKE_S2D | `c_wcl_busy` | cover | COVERED | 43 |
| WAKE_S2D | `as_wcl_accept` | assert | PROVEN | - |
| WAKE_S2D | `c_wcl_accept` | cover | COVERED | 46 |
| WAKE_S2D | `as_wcl_poll` | assert | PROVEN | - |
| WAKE_S2D | `c_wcl_poll` | cover | COVERED | 49 |
| WAKE_S2D | `as_wcl_done` | assert | UNDECIDED | - |
| WAKE_S2D | `c_wcl_done` | cover | COVERED | 31 |
| WAKE_S2D | `as_wcl_sts` | assert | PROVEN | - |
| WAKE_S2D | `c_wcl_sts` | cover | COVERED | 81 |
| WAKE_S2D | `as_wcl_mask` | assert | PROVEN | - |
| WAKE_S2D | `as_wcl_held` | assert | UNDECIDED | - |
| WAKE_S2D | `c_wcl_held` | cover | COVERED | 55 |
| WAKE_S2D | `c_wcl_mask` | cover | COVERED | 30 |
| VLD_S2 | `as_vld_edge` | assert | PROVEN | - |
| VLD_S2 | `as_vld_lvl` | assert | PROVEN | - |
| VLD_S2 | `as_vld_wake` | assert | PROVEN | - |
| VLD_S2 | `c_vld_again` | cover | COVERED | 64 |
| VLD_S3 | `as_vld_edge` | assert | PROVEN | - |
| VLD_S3 | `as_vld_lvl` | assert | PROVEN | - |
| VLD_S3 | `as_vld_wake` | assert | PROVEN | - |
| VLD_S3 | `c_vld_again` | cover | COVERED | 73 |
| VLD_S2N | `as_vld_edge` | assert | PROVEN | - |
| VLD_S2N | `as_vld_lvl` | assert | PROVEN | - |
| VLD_S2N | `as_vld_wake` | assert | PROVEN | - |
| VLD_S2N | `c_vld_again` | cover | COVERED | 66 |
| VLD_S2D | `as_vld_edge` | assert | PROVEN | - |
| VLD_S2D | `as_vld_lvl` | assert | PROVEN | - |
| VLD_S2D | `as_vld_wake` | assert | PROVEN | - |
| VLD_S2D | `c_vld_again` | cover | COVERED | 65 |
| SFS_S2 | `as_sfs_quiet` | assert | PROVEN | - |
| SFS_S2 | `c_sfs_differ` | cover | COVERED | 22 |
| SFS_S2 | `as_sfs_late` | assert | PROVEN | - |
| SFS_S2 | `c_sfs_late` | cover | COVERED | 22 |
| SFS_S3 | `as_sfs_quiet` | assert | PROVEN | - |
| SFS_S3 | `c_sfs_differ` | cover | COVERED | 24 |
| SFS_S3 | `as_sfs_late` | assert | PROVEN | - |
| SFS_S3 | `c_sfs_late` | cover | COVERED | 26 |
| SFD_S2 | `as_sfd_dist` | assert | PROVEN | - |
| SFD_S2 | `c_sfd_dist` | cover | COVERED | 12 |
| SFD_S2 | `as_sfd_quiet` | assert | PROVEN | - |
| SFD_S2 | `as_sfd_rst` | assert | PROVEN | - |
| SFD_S2 | `as_sfd_find` | assert | PROVEN | - |
| SFD_S2 | `c_sfd_find` | cover | COVERED | 26 |
| SFD_S2 | `as_sfd_dead` | assert | PROVEN | - |
| SFD_S2 | `as_sfd_stuck` | assert | PROVEN | - |
| SFD_S2 | `c_sfd_stuck` | cover | COVERED | 38 |
| SFD_S3 | `as_sfd_dist` | assert | PROVEN | - |
| SFD_S3 | `c_sfd_dist` | cover | COVERED | 14 |
| SFD_S3 | `as_sfd_quiet` | assert | PROVEN | - |
| SFD_S3 | `as_sfd_rst` | assert | PROVEN | - |
| SFD_S3 | `as_sfd_find` | assert | PROVEN | - |
| SFD_S3 | `c_sfd_find` | cover | COVERED | 28 |
| SFD_S3 | `as_sfd_dead` | assert | PROVEN | - |
| SFD_S3 | `as_sfd_stuck` | assert | PROVEN | - |
| SFD_S3 | `c_sfd_stuck` | cover | COVERED | 40 |
| SFP | `as_sfp_path1` | assert | PROVEN | - |
| SFP | `c_sfp_path1` | cover | COVERED | 1 |
| SFP | `as_sfp_path2` | assert | PROVEN | - |
| SFP | `c_sfp_path2` | cover | COVERED | 1 |
| SFP | `as_sfp_off` | assert | PROVEN | - |
| SFP | `c_sfp_off` | cover | COVERED | 1 |
| SFE_S2 | `as_sfs_find` | assert | PROVEN | - |
| SFE_S2 | `c_sfs_find` | cover | COVERED | 20 |
| SFE_S3 | `as_sfs_find` | assert | PROVEN | - |
| SFE_S3 | `c_sfs_find` | cover | COVERED | 24 |
| SFH | `as_sfp_dup` | assert | PROVEN | - |
| SFH | `c_sfp_dup` | cover | COVERED | 15 |
| SFH | `as_sfp_hold` | assert | PROVEN | - |
| SFH | `c_sfp_hold` | cover | COVERED | 8 |
| SFH | `c_sfp_rel` | cover | COVERED | 10 |
| SFH | `c_sfp_wait` | cover | COVERED | 10 |
| SFH | `as_sfp_vote` | assert | PROVEN | - |
| SFH | `c_sfp_vote` | cover | COVERED | 7 |
| SFH_L1 | `as_sfp_hold` | assert | PROVEN | - |
| SFH_L1 | `c_sfp_hold` | cover | COVERED | 8 |
| SFH_L1 | `c_sfp_wait` | cover | COVERED | 10 |
| SFH_L1 | `c_sfp_rel` | cover | COVERED | 10 |
| SFH_L1 | `as_sfp_vote` | assert | PROVEN | - |
| SFH_L1 | `c_sfp_vote` | cover | COVERED | 7 |
| SFH_L1 | `as_sfp_dup` | assert | PROVEN | - |
| SFH_L1 | `c_sfp_dup` | cover | COVERED | 14 |
| SFR | `as_sfp_same` | assert | PROVEN | - |
| SFR | `c_sfp_same` | cover | COVERED | 16 |
| SFR | `as_sfp_noerr` | assert | PROVEN | - |
| SFR | `c_sfp_noerr` | cover | COVERED | 9 |
| SFR_L1 | `as_sfp_same` | assert | PROVEN | - |
| SFR_L1 | `c_sfp_same` | cover | COVERED | 16 |
| SFR_L1 | `as_sfp_noerr` | assert | PROVEN | - |
| SFR_L1 | `c_sfp_noerr` | cover | COVERED | 9 |

## 5. Fault check

**Functions of release 2.0** (run on 2026-12-27, not repeated): 26 single faults in copies of the fixed RTL; 26 detected: WK1 to WK9 and VL1 to VL4 with revision 5, the other 13 with revision 3 (their RTL and properties are unchanged). No assertion fails on the unmodified RTL. The count is not verification evidence.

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

**Safety blocks** (run on 2026-12-29): 17 single faults in copies of the RTL, 15 detected, 2 not detected. The runs use 2 synchronizer stages.

| Fault | Run | Change | Result | Failing assertions |
|---|---|---|---|---|
| SY1 | SFS_S2 | difference filter removed | DETECTED | as_sfs_quiet |
| SY2 | SFS_S2 | second synchronizer one stage longer | DETECTED | as_sfs_quiet as_sfs_late |
| SY3 | SFS_S2 | difference is never reported | NOT DETECTED | none |
| DC1 | SFD_S2 | reset of the copy does not wait for the main reset | DETECTED | as_sfd_dist as_sfd_quiet as_sfd_find |
| DC2 | SFD_S2 | inputs of the copy one cycle early | DETECTED | as_sfd_quiet as_sfd_find |
| DC3 | SFD_S2 | one output bit is not compared | DETECTED | as_sfd_find |
| DC4 | SFD_S2 | compare starts too early | DETECTED | as_sfd_quiet |
| DC5 | SFD_S2 | watchdog never reports | DETECTED | as_sfd_stuck |
| DC6 | SFD_S2 | watchdog reports too early | DETECTED | as_sfd_dead as_sfd_stuck |
| DC7 | SFD_S2 | watchdog on the reset of the copy (BUG-016) | DETECTED | as_sfd_stuck |
| DC8 | SFD_S2 | reset compare without filter | DETECTED | as_sfd_rst |
| SP1 | SFP | first path ignores the alarm | DETECTED | as_sfp_path1 |
| SP2 | SFP | second path ignores the alarm | DETECTED | as_sfp_path2 |
| SP3 | SFP | second path uses the settings of the first one | DETECTED | as_sfp_path2 |
| SP4 | SFP | first path: level not gated by the enable | DETECTED | as_sfp_path1 |
| SP5 | SFP | second path always active | DETECTED | as_sfp_path1 as_sfp_off |
| SP6 | SFP | second hold flag is never set | NOT DETECTED | none |

The two undetected faults showed gaps of the property set, not errors of the RTL. SFS-003, SFP-004 and SFP-005 close them (approved and added on 2026-12-29). Fault check of these three: 9 single faults, 9 detected.

| Fault | Run | Change | Result | Failing assertions |
|---|---|---|---|---|
| SY3 | SFE_S2 | difference is never reported | DETECTED | as_sfs_find |
| SY4 | SFE_S2 | watch mask ignored | DETECTED | as_sfs_find |
| SY5 | SFE_S2 | difference filter one cycle short | DETECTED | as_sfs_find |
| SY6 | SFE_S2 | second bit is not reported | DETECTED | as_sfs_find |
| SP6 | SFH | second hold flag is never set | DETECTED | as_sfp_hold as_sfp_dup |
| SP7 | SFH | release does not wait for the first request | DETECTED | as_sfp_hold as_sfp_dup |
| SP8 | SFH | hold flags are not compared | DETECTED | as_sfp_dup |
| SP9 | SFH | compare of the two paths without filter | DETECTED | as_sfp_dup |
| SP10 | SFH | difference of the two paths is never reported | DETECTED | as_sfp_dup |

A first version of SFH used ideal synchronizers and did not detect SP7, because both synchronized requests then change in the same cycle. The delivered version uses the late sampling model, and `c_sfp_wait` shows that the case is reached.

**After DEC-045** the safe-path faults were repeated with the changed reference model, and five new ones were added: 10 single faults, 10 detected. The RTL before the fix of BUG-019 fails `as_sfp_same`.

| Fault | Run | Change | Result | Failing assertions |
|---|---|---|---|---|
| SP6 | SFH, SFR | second hold flag is never set | DETECTED | as_sfp_dup as_sfp_hold as_sfp_same |
| SP7 | SFH, SFR | release of the second flag does not wait for the first request | DETECTED | as_sfp_dup as_sfp_hold as_sfp_same |
| SP8 | SFH, SFR | hold flags are not compared | DETECTED | as_sfp_dup |
| SP9 | SFH, SFR | compare of the two paths without filter | DETECTED | as_sfp_dup |
| SP10 | SFH, SFR | difference of the two paths is never reported | DETECTED | as_sfp_dup |
| SP11 | SFH, SFR | first flag ignores the second request edge | DETECTED | as_sfp_same |
| SP12 | SFH, SFR | second flag ignores the first request edge | DETECTED | as_sfp_dup as_sfp_hold as_sfp_same |
| SP13 | SFH, SFR | latch setting of the first path not delayed | DETECTED | as_sfp_same |
| SP14 | SFH, SFR | release write of the first path not delayed | DETECTED | as_sfp_same |
| SP15 | SFH, SFR | release of the first flag does not wait for the second request | DETECTED | as_sfp_same |

**After DEC-048** the safe control has a new structure, so SP6 to SP15 above no longer describe the RTL. New fault check of the changed block: 11 single faults, 11 detected. The faults of the other groups were not repeated; the clear ready flag with two flops (DEC-049) has no fault of its own here and is covered by the fault injection.

| Fault | Run | Change | Result | Failing assertions |
|---|---|---|---|---|
| SV1 | SFH, SFR | second hold flag is never set | DETECTED | as_sfp_dup as_sfp_hold as_sfp_noerr as_sfp_same |
| SV2 | SFH, SFR | vote uses the first synchronizer only | DETECTED | as_sfp_dup as_sfp_hold as_sfp_vote |
| SV3 | SFH, SFR | one synchronizer is enough for the vote | DETECTED | as_sfp_dup as_sfp_hold as_sfp_vote |
| SV4 | SFH, SFR | hold flags are not compared | DETECTED | as_sfp_dup |
| SV5 | SFH, SFR | third synchronizer is not compared | DETECTED | as_sfp_dup |
| SV6 | SFH, SFR | compare without filter | DETECTED | as_sfp_dup as_sfp_noerr |
| SV7 | SFH, SFR | difference is never reported | DETECTED | as_sfp_dup |
| SV8 | SFH, SFR | latch setting of the first control not delayed | DETECTED | as_sfp_noerr as_sfp_same |
| SV9 | SFH, SFR | release write of the first control not delayed | DETECTED | as_sfp_noerr as_sfp_same |
| SV10 | SFH, SFR | release of the first flag ignores the request | DETECTED | as_sfp_noerr as_sfp_same |
| SV11 | SFH, SFR | release of the second flag ignores the request | DETECTED | as_sfp_dup as_sfp_hold as_sfp_noerr as_sfp_same |

## 6. Changes since the previous run

- 2026-12-31, fixes of BUG-022 to BUG-024: the reference model of SFH uses the majority of three requests; SFP-007 and SFP-008 added; SFH and SFR also at level 1; clear ready flag with two flops in the WAKE wrapper. All 22 runs repeated. The two undecided results did not change.
- 2026-12-31, wrappers of SFS and SFE: the new input `i_d_r` is connected. No property changed.
- 2026-12-29, fixes of BUG-019 to BUG-021: the reference model of SFH sets the hold flag on a rising edge of either request; SFP-006 (run SFR) added. The two undecided results of WAKE_S2D did not change.
- RTL: GPIO 2.1 with the safety level, new modules `m_gpio_sync`, `m_gpio_dcls` and `m_gpio_core`, fixes of BUG-015 to BUG-018. All runs were repeated on this RTL, the 9 earlier ones too.
- Properties: SFS, SFD and SFP added; WAKE and VLD also with doubled synchronizers. The earlier property texts are unchanged except for the connection of the new modules in the WAKE and VLD wrappers (`fv_sides.sv`).
- SFS-003 (run SFE) and SFP-004, SFP-005 (run SFH) added after the fault check, in wrappers of their own; the other wrappers did not change.
- `run_formal.py`: ten runs added; an assertion may use other proven assertions of its run as lemmas, and counts only when all of them are proven.

## 7. Limits

- 2 pins, 1 pin in VLD; debounce off in WAKE; counters, debounce and wake off in LTOP.
- Synchronizer cells are replaced by a model in which a changed bit may arrive one cycle late. Glitches are not modelled.
- VLD uses a constant pad. It does not check the event pulse of a level trigger or a pattern match, which an AON reset alone repeats while the pad keeps the condition true.
- Safety level: the agreement of two synchronizers in SFS is a copy of the logic in the wrapper, not the lines of `m_gpio_core` and `m_gpio_aon`. SFD uses a small state machine instead of the core, SFS one bit, SFP 2 pins. The alarm block, the pad monitor, the second bus logic and the injection inputs have no formal property. SFP-005 is not checked after an injection. SFP-008 needs a request that keeps each level for at least 2 cycles; the specification asks for `PARA_SYNC_STAGES` + 1.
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
| `../bug_report.md` | BUG-009 to BUG-024 |
| `../../safety/` | safety analysis that uses these results |
| `../coverage_report.md` | simulation coverage |
