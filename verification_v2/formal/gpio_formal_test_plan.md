# Formal test plan: GPIO 2.1, lock, wake clear, DMA handshakes, level crossing and safety blocks

## 1. Summary

Design `m_gpio_top` with `m_gpio_ctrl`, `m_gpio_aon`, `m_gpio_rst_lvl`, `m_gpio_hs`; for the safety level also `m_gpio_sync`, `m_gpio_dcls` and the doubled safe control of `m_gpio_pad`. Specification `spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md` 2.0-draft1 (DEC-001 to DEC-049). Tool: Yosys 0.72+51 with the slang plugin and ABC `pdr` (Property Directed Reachability) of the OSS CAD Suite. Properties: 43 assertions, 46 covers, 5 assumptions, in 12 wrappers and 22 runs. A PROVEN result is an unbounded proof for the stated configuration. It says nothing about analog behavior, timing or other parameter values.

Terms: SystemVerilog Assertions (SVA); Register-Transfer Level (RTL); Clock-Domain Crossing (CDC); Always-On domain (AON); Advanced Peripheral Bus (APB); Direct Memory Access (DMA).

## 2. Specification facts

### 2.1 Interfaces
Ports from section 6.2 and the port tables of M01, M02 and M04 (section 5.1 of each). The wrappers use these port names.

### 2.2 Clocks, resets, parameters
CLK-APB and CLK-AON are asynchronous (7.2). Both resets are active low, assert asynchronously, are independent, and may be asserted at any time (7.2). The first APB access comes 4 cycles after the release (7.2). `PARA_SYNC_STAGES` is 2 or 3.

### 2.3 Requirements in scope
| Requirement | Behavior | Locator |
|---|---|---|
| REQ-FUNC-020 | Lock of oe, od, alternate selection and safe settings | 4, 10.1 FSM lock, OP-014, DEC-027 |
| REQ-FUNC-013 | Wake status and wake clear | 4, CDC-004, DEC-028, DEC-029, 11.2.9, WF-020 |
| REQ-IF-002 | 4-phase DMA handshake | 4, 10.1 FSM hs, M04 |
| REQ-IF-005 | Pin DMA acknowledge belongs to its channel | 4 |
| REQ-FUNC-019 | One pin edge gives one DMA request | 4, M02 MFN-10 |
| REQ-RESET-002 | No pin event before the AON input pipeline is valid | 4, 7.2, 7.3, CDC-003, DEC-031 |
| REQ-FUNC-028 | Lockstep copy: start after a reset and compare | 4, OP-022 |
| REQ-FUNC-029 | Reset compare and compare watchdog | 4, OP-022 |
| REQ-FUNC-030 | Doubled synchronizers with filtered compare | 4, CDC-010, ASM-014 |
| REQ-FUNC-034 | Two safe paths | 4, REQ-FUNC-021, REQ-FUNC-023 |

### 2.4 Stated limitations
Wake settings change only while the wake enable of the pin is 0 (11.2.9): the exact status rule of WCL-006 applies after the settings were stable for 8 AON cycles; the rule that a status bit falls only by a clear applies always.

## 3. Specification review

[gpio_spec_review.md](gpio_spec_review.md): no Blocker, no Major, 3 Minor: SR-001 resolved by DEC-029, SR-002 and SR-003 open, each with an interim assumption. Used in: SR-001 in WCL-002, WCL-003 and WCL-005, SR-002 in LCK-006, SR-003 in WCL-005.

## 4. Standards and compliance matrix

| Standard | Revision | Claim | Document | Rule | Property | Verdict plan |
|---|---|---|---|---|---|---|
| AMBA APB | IHI 0024 Issue D | 3.1 | Not provided (OPEN-001) | none in scope | none | Not verified: APB compliance is outside this plan |

## 5. Formal configuration

| Config | Parameter values | Start state | Why this size | Not checked in this size |
|---|---|---|---|---|
| HS | none | reset asserted in the first step | the module has no parameter | none |
| DMA | 2 pins, output DMA, 2 pin channels, others default | same | all 3 requesters of `m_gpio_ctrl` | capture DMA: the same module as HS, instantiated in `m_gpio_cap` |
| LOCK | 2 pins, lock, safe state, 2 alternate functions, others default | same | one locked and one unlocked pin show the interaction | pins 2 to 31 (same generated logic per pin) |
| LTOP | 2 pins, lock, safe state, 2 alternate functions, other options off | same | complete path from APB pins to `o_pad_oe` | other options, parity check |
| WAKE_S2, WAKE_S3 | 2 pins, debounce off, `PARA_SYNC_STAGES` 2 and 3 | both resets asserted in the first step | both legal stage counts | debounce path, pins 2 to 31 |
| VLD_S2, VLD_S3, VLD_S2N | 1 pin, pad constant 1, `PARA_SYNC_STAGES` 2, 3 and 2; debounce on (presc 0, len 2), VLD_S2N without debounce logic | same as WAKE | with a constant pad every reported edge comes from a reset | other pins (same logic per pin), other debounce settings, a moving pad |
| WAKE_S2D, VLD_S2D | as WAKE_S2 and VLD_S2, with doubled synchronizers (`PARA_ASIL_TARGET` 1 or 2) | same as WAKE | the agreement of two synchronizers changes the arrival time of a bit | 3 stages with doubled synchronizers |
| SFS_S2, SFS_S3 | 1 bit, doubled, `PARA_SYNC_STAGES` 2 and 3 | reset pin asserted in the first step | every bit has the same logic | the agreement logic is a copy in the wrapper, not the lines of `m_gpio_core` and `m_gpio_aon`; injection input tied to 0 |
| SFD_S2, SFD_S3 | `m_gpio_dcls` with a small state machine in place of the core, `PARA_SYNC_STAGES` 2 and 3 | same | start, compare and watchdog do not depend on the content of the core | the real core and its copy; the filtered output bits; injection inputs |
| SFP | `m_gpio_pad` with 2 pins, `PARA_ASIL_TARGET` = 2 | none needed, the checked path has no clock | either path must work alone | hold flags, compare of the two paths, pad monitor |
| SFE_S2, SFE_S3 | `m_gpio_sync`, 2 bits, doubled, free watch mask, `PARA_SYNC_STAGES` 2 and 3 | reset pin asserted in the first step | without `am_width` every pattern of differences occurs, a stuck synchronizer included; two bits show the watch mask | injection input tied to 0 |
| SFH, SFH_L1 | `m_gpio_pad` with 2 pins, `PARA_ASIL_TARGET` = 2 and 1, late sampling model of the synchronizers | both resets asserted in the first step | the three synchronized requests can differ by one cycle, as in silicon | 3 stages; the compare after an injection |
| SFR, SFR_L1 | `m_gpio_pad` with 2 pins, `PARA_ASIL_TARGET` = 2 and 1, late sampling model, settings of the second control 2 cycles late as from the copy | both resets asserted in the first step | any request, latch setting and release write, at any distance | a reset distance of the two controls; 3 stages |

Reset: in HS, DMA, LOCK and LTOP the reset is sampled at the clock edge, so a reset pulse between two edges is not covered; in WAKE and VLD every reset and clock edge is a separate step, so it is covered.

Reference models (all start in the reset state, all driven from ports and other models):

| Model | What it remembers | Locator | Driven from |
|---|---|---|---|
| `gpio_hs_formal`: `m_wait`, `m_open` | FSM hs waits for acknowledge low; acknowledge already used | 10.1 FSM hs, M04 12 | `i_en`, `i_ack`, `o_req`, `o_done` |
| `gpio_dma_formal`: `m_open` | same, per channel | REQ-IF-002 | enables, acknowledges, requests |
| `gpio_lock_formal`: `m_armed`, `m_lock` | FSM lock and locked pins | 10.1 FSM lock, DEC-027 | access strobes, address, key and set fields |
| `gpio_lock_formal`: `m_c0`, `m_c1`, `m_oe_exp` | settings at the moment of locking | REQ-FUNC-020 | register fields |
| `gpio_lock_top_formal`: `m_oe`, `m_od`, `m_fix`, `m_dif_oe`, `m_dif_od` | same at the top level | REQ-FUNC-020 | ports of `u_ctrl` |
| `gpio_wake_formal`: `m_aon_cnt`, `m_apb_cnt`, `m_rst_cnt` | cycles of the bound since the last clear or reset | DEC-028, DEC-029 | clocks, resets, request toggle |
| `gpio_wake_formal`: `m_acc`, `m_due`, `m_void`, `m_applied` | accepted clear, still due, applied | DEC-028, 7.2 | request and acknowledge toggles |
| `gpio_wake_formal`: `m_settled` | the bound passed once since the last reset of either domain | DEC-028, 7.2 (SR-001) | the two counters above |
| `gpio_wake_formal`: `m_settled_aon` | the bound passed once since the last AON reset | DEC-029 | `m_settled`, AON reset |
| `gpio_dma_formal`: model of DMA-003 | an edge event that was not served yet | REQ-FUNC-019, M02 MFN-10 | pin events, enables, requests, acknowledges |
| `gpio_wake_formal`: `m_poll_arm`, `m_poll` | software read a cleared status as 0 | 11.2.9 | `o_gpio_wake_sts_pin`, mask |
| `gpio_wake_formal`: `m_set_p`, `m_stable_p` | new wake edges, settled settings | 11.2.9, M01 | wake settings, `o_lvl_aon`, `o_vld_aon` |

Tool profile (R-038): `vlsit_formal_rtl_profile.py` names the Event Mask profile of Q3AFORMAL (asynchronous reset); that tool is not installed. The Yosys profile is [tool_profile_yosys_abc.json](tool_profile_yosys_abc.json); it needs the user's confirmation. The slang plugin reads no concurrent assertion, so every property is one cycle on reference registers and `run_formal.py` rewrites it to an immediate assertion with the same clock and expression.

Loaded project (R-048): `run_formal.py load` on 2026-12-25, 6 of 6 runs loaded, all properties and assumptions present, no property checked. No separate stub was compiled; the load on the real RTL shows that the code compiles.

| Difference | Reason | Why the behavior is unchanged |
|---|---|---|
| define `VLSIT_SYNTHESIS` | synthesizable branch of the synchronizer wrapper | the branch that synthesis uses |
| WAKE, VLD: cells `VLSIT_CELL_SYNC_2FF_RN`, `_3FF_RN` replaced by `sva/fv_sync_cells.sv` | a changed bit may arrive one cycle late | includes the library cell behavior and adds the late sample |
| Inputs that the wrappers do not connect | not part of the property | free in every cycle, so nothing is excluded |
| LTOP: `i_clk_aon` connected to `i_clk_apb` | no AON logic in the property | the AON side cannot reach the lock or the pad enable |

## 6. Environment assumptions

| Assumption | Source | Why it is legal | Constrains | Guaranteed by |
|---|---|---|---|---|
| start state | 7.2 | every run begins with the reset | both resets, first step only | system power-on |
| `am_apb_gap` | 6.3 | a transfer has a setup and an access cycle | `i_reg_wr_en` never in adjacent cycles (WAKE) | `m_vlsit_csr_gpio`, outside this plan |
| `am_first_access` | 7.2 RST-APB | first access 4 cycles after release, minus the reset synchronizer | `i_reg_wr_en` (WAKE) | integration rule |
| `am_ratio`, `am_ratio_w` | REQ-CLK-001 | f(CLK-APB) is at least f(CLK-AON) while both run | at most one CLK-AON edge between two CLK-APB edges (VLD); the second one keeps the edge count from wrapping | integration rule |
| `am_width` | ASM-014, AOU-14 | a watched level lasts longer than one period of the destination clock | `i_d` does not change before two consecutive clock edges (SFS) | integration rule |

HS, DMA, LOCK, LTOP, SFD, SFE, SFH and SFR have no assumption except the start state; SFP has none.

## 7. Property plan

All: engine `pdr`, unbounded.

| Plan ID | Requirement | Finding | Behavior | Property | Clause | Config |
|---|---|---|---|---|---|---|
| HS-001 | REQ-IF-002 | none | Request rises exactly after enable, work pending, acknowledge low and no wait | `as_hs_rise` | 10.1, SVA-001 | HS |
| HS-002 | REQ-IF-002 | none | Request holds until acknowledge or loss of enable, then falls in the next cycle | `as_hs_fall` | 10.1, M04 11 | HS |
| HS-003 | REQ-IF-002 | none | One completion pulse per acknowledge | `as_hs_done` | 10.1, M04 12 | HS |
| HS-004 | REQ-IF-002 | none | Outputs are 0 in reset | `as_hs_reset` | M04 5.1 | HS |
| DMA-001 | REQ-IF-005 | none | Each channel request rises only with its own acknowledge low | `as_dma_rise` | REQ-IF-002 | DMA |
| DMA-002 | REQ-IF-005 | none | Each channel request reacts only to its own acknowledge and enable | `as_dma_fall` | REQ-IF-005 | DMA |
| DMA-003 | REQ-FUNC-019 | none | A pin request rises only for an edge event not served yet | `as_dma_once` | M02 MFN-10 | DMA |
| LCK-001 | REQ-FUNC-020 | none | A pin locks exactly by key then set, until reset | `as_lock_state` | 10.1, DEC-027 | LOCK |
| LCK-002 | REQ-FUNC-020 | none | Selection and safe settings of a locked pin never change at the module outputs | `as_lock_out` | M02 12 | LOCK |
| LCK-003 | REQ-FUNC-020 | none | Pad enable of a locked pin follows the locked settings | `as_lock_oe` | SVA-003 | LOCK |
| LCK-004 | REQ-FUNC-020 | none | A changed locked bit is reloaded; other pins keep their bits | `as_lock_undo` | OP-014 | LOCK |
| LCK-005 | REQ-FUNC-020 | none | No reload without a violation | `as_lock_quiet` | OP-014 | LOCK |
| LCK-006 | REQ-FUNC-020 | SR-002 | Violation flag exactly for its causes | `as_lock_viol` | ERR-005 | LOCK |
| LTP-001 | REQ-FUNC-020 | none | `o_pad_oe` of a locked push-pull GPIO pin never changes, for any top input | `as_top_pad` | SVA-003 | LTOP |
| LTP-002 | REQ-FUNC-020 | none | A violating write is undone in the next cycle | `as_top_undo` | OP-014 | LTOP |
| WCL-001 | REQ-FUNC-013 | none | Request toggles only for a write, with its mask; mask otherwise stable | `as_wcl_req` | CDC-004 | WAKE_S2, WAKE_S3 |
| WCL-002 | REQ-FUNC-013 | none | No new clear before the acknowledge returned, once the bound has passed after an AON reset; checked directly after an APB reset | `as_wcl_busy` | DEC-028, DEC-029 | WAKE_S2, WAKE_S3 |
| WCL-003 | REQ-FUNC-013 | SR-001 | A write after the bound is accepted; after a reset of either domain the AON part is `PARA_SYNC_STAGES` + 5 cycles | `as_wcl_accept` | DEC-028, DEC-029 | WAKE_S2, WAKE_S3 |
| WCL-004 | REQ-FUNC-013 | none | A write after the poll read 0 is accepted | `as_wcl_poll` | 11.2.9 | WAKE_S2, WAKE_S3 |
| WCL-005 | REQ-FUNC-013 | SR-003 | A clear written after the bound has passed once since the last AON reset is applied within the AON bound | `as_wcl_done` | DEC-028, DEC-029 | WAKE_S2, WAKE_S3 |
| WCL-006 | REQ-FUNC-013 | none | Status falls only by a clear and only for pins of a mask of the last 7 AON cycles; with a mask held during the handshake the value is exact and a new edge wins; `o_int_wake` is its OR | `as_wcl_sts` | WF-020 | WAKE_S2, WAKE_S3 |
| WCL-007 | REQ-FUNC-013 | none | The mask is stable when the AON side uses it | `as_wcl_mask` | CDC-004 | WAKE_S2, WAKE_S3 |
| WCL-008 | REQ-FUNC-013 | none | The mask of a clear accepted after the bound is the same at the last `PARA_SYNC_STAGES` + 2 AON edges before the acknowledge; it shows that the exact part of WCL-006 applies to every such clear | `as_wcl_held` | CDC-004, DEC-030 | WAKE_S2, WAKE_S3 |
| VLD-001 | REQ-RESET-002 | none | With a constant pad, no reset of either domain gives a rising or falling pin edge | `as_vld_edge` | CDC-003, DEC-031 | VLD_S2, VLD_S3, VLD_S2N |
| VLD-001 | REQ-RESET-002 | none | Whenever CLK-APB sees the valid flag, it sees the real pad level | `as_vld_lvl` | CDC-003, DEC-031 | VLD_S2, VLD_S3, VLD_S2N |
| VLD-001 | REQ-RESET-002 | none | With a constant pad, no reset gives a wake status or a wake request | `as_vld_wake` | DEC-031 | VLD_S2, VLD_S3, VLD_S2N |
| SFS-001 | REQ-FUNC-030 | none | Two synchronizers that decide differently give no error, for every level that lasts longer than the filter | `as_sfs_quiet` | CDC-010 | SFS_S2, SFS_S3 |
| SFS-002 | REQ-FUNC-030 | none | The agreed level is not later than one synchronizer in its worst case | `as_sfs_late` | CDC-010 | SFS_S2, SFS_S3 |
| SFS-003 | REQ-FUNC-030 | none | A difference of 4 cycles in a row on a watched bit is reported in the next cycle, and nothing else is | `as_sfs_find` | CDC-010 | SFE_S2, SFE_S3 |
| SFD-001 | REQ-FUNC-028 | none | The reset of the copy is released exactly 2 cycles after the main reset, for every release of the two reset synchronizers | `as_sfd_dist` | OP-022 | SFD_S2, SFD_S3 |
| SFD-002 | REQ-FUNC-028 | none | No compare error without a fault and no reset error | `as_sfd_quiet`, `as_sfd_rst` | OP-022 | SFD_S2, SFD_S3 |
| SFD-003 | REQ-FUNC-028 | none | A wrong output bit of the copy is reported at the next clock edge | `as_sfd_find` | OP-022 | SFD_S2, SFD_S3 |
| SFD-004 | REQ-FUNC-029 | none | The compare watchdog is quiet without a fault for every release of the two reset synchronizers, and a stuck reset of the copy is reported at most 18 cycles later (added 2026-12-28 with the fix of BUG-016) | `as_sfd_dead`, `as_sfd_stuck`, cover `c_sfd_stuck` | OP-022 | SFD_S2, SFD_S3 |
| SFP-001 | REQ-FUNC-034 | none | The first safe path alone gives the safe level | `as_sfp_path1` | REQ-FUNC-023 | SFP |
| SFP-002 | REQ-FUNC-034 | none | The second safe path gives the safe level whatever the first one does | `as_sfp_path2` | REQ-FUNC-034 | SFP |
| SFP-003 | REQ-FUNC-034 | none | With neither path active the pad follows the pad multiplexer | `as_sfp_off` | REQ-FUNC-021 | SFP |
| SFP-004 | REQ-FUNC-034 | none | The second hold flag is set by a rising edge of the voted request with the latch setting and cleared only by a release while the voted request is 0; the set wins | `as_sfp_hold` | REQ-FUNC-024, DEC-048 | SFH, SFH_L1 |
| SFP-005 | REQ-FUNC-034 | none | A synchronizer that differs from the vote, or two different hold flags, for 4 cycles in a row is reported in the next cycle, and nothing else is | `as_sfp_dup` | ERR-015, DEC-048 | SFH, SFH_L1 |
| SFP-006 | REQ-FUNC-034 | none | Without a fault the two hold flags are equal in every cycle | `as_sfp_same` | DEC-045, DEC-048 | SFR, SFR_L1 |
| SFP-007 | REQ-FUNC-034 | none | The voted request is the majority of the three synchronized requests | `as_sfp_vote` | DEC-048 | SFH, SFH_L1 |
| SFP-008 | REQ-FUNC-034 | none | Without a fault there is no alarm, for every request that keeps each level for at least 2 cycles | `as_sfp_noerr` | DEC-048 | SFR, SFR_L1 |

The properties WCL-001 to WCL-008 and VLD-001 also run with doubled synchronizers (WAKE_S2D, VLD_S2D), because the agreement of two synchronizers changes the time at which a bit arrives.

Not in this plan, although the specification names a formal check: SVA-002, SVA-004, SVA-005, SVA-006, SVA-007 (REQ-FUNC-003, 016, 023, REQ-IF-006, 007). They keep their simulation evidence. The user asked for the lock, wake-clear and DMA handshakes.

## 8. Cover plan

Every assertion has at least one cover with the same plan ID in the inventory (`c_` properties). A cover is COVERED when `pdr` finds a trace to it. An assertion whose cover is UNREACHABLE is not counted as evidence.

## 9. Proof strategy

One AIGER file per property; `pdr` with 300 s per property, 4 in parallel; a property without an answer is reported UNDECIDED and not as a pass. A cover that `pdr` does not reach may be searched with ABC `bmc3`, because a trace is a trace whichever engine finds it. Then a fault check on copies of the RTL: at least one injected fault per plan group; a fault that no property detects is reported.

Lemmas (WAKE_S2D only): `as_wcl_done` and `as_wcl_held` may use other assertions of the same run as assumptions (table `LEMMAS` of `run_formal.py`). Such a result counts only when every lemma is itself PROVEN in that run; no lemma depends on the property that uses it. A property that is undecided after 300 s is repeated alone with a longer limit.

Command: `verification_v2/scripts/run_formal.py --build-dir BUILD_FOLDER prove`

## 10. Acceptance criteria

Every assertion PROVEN and every cover COVERED in every run of its configuration. A failure is analyzed and shown to the user; no property, assumption or RTL file is changed for it without a decision.

## 11. Open questions

| ID | Question | Options offered | User's answer | Decision |
|---|---|---|---|---|
| Q-001 | Approve this plan, the property code and the Yosys profile | approve, approve with changes, do not approve | "Approve the plan" (user, 2026-12-25) | approved without changes |
| Q-002 | Approve the property changes of revision 2 (section 12) | approve, approve with changes, do not approve | "Approve the changes" (user, 2026-12-25) | approved without changes |
| Q-003 | Apply the RTL fix of BUG-009, the property changes of revision 3 (section 12) and the specification update | apply, do not apply | "Approve and apply" (user, 2026-12-26) | approved without changes |
| Q-004 | Apply the RTL fixes of BUG-010 to BUG-012, the two longer bounds and the property changes of revision 4 (section 12) | approve, do not approve | "yes" (user, 2026-12-26) | approved without changes |
| Q-005 | Apply the RTL fixes of BUG-013 and BUG-014 with their tests and proofs (revision 5, section 12) | approve, do not approve | "Apply the fixes" (user, 2026-12-27) | approved without changes |
| Q-006 | Review the property code of revision 6 (safety level: SFS, SFD with SFD-004, SFP, WAKE_S2D, VLD_S2D) | approve, approve with changes | "Approve and add them" (user, 2026-12-29) | approved without changes; SFS-003, SFP-004 and SFP-005 to be added |
| Q-007 | Review the connection of `i_d_r` in the wrappers of SFS and SFE (revision 8) | approve, do not approve | "Approve the connection" (user, 2026-12-31) | approved without changes |

## 12. Approval record

Revision 1: approved by the user (engineer of this repository) on 2026-12-25, plan SHA-256 b667c063696896f6a3b9e52685a2a2b7bd1482657da54f72eba86091e3b77db6 (the text before this record was added). The approval covers this plan, the files in `sva/`, `gpio_formal_inventory.csv`, `run_formal.py` and the Yosys profile.

Revision 2 (2026-12-25): the first run of revision 1 showed errors in the property code, not in the design. Approved by the user (engineer of this repository) on 2026-12-25, plan SHA-256 012a75d40a0c4ff1594f87a29dac35b253d406d0de5052f7d2c027bf8dbf9de7 (the text before this approval was added), including that WCL-002 and WCL-005 do not check a clear written during the wait time after a reset. The changed properties were run in the proof tool only after this approval.

| Change | Cause found in the first run |
|---|---|
| `am_first_access`: the compare no longer overflows | `m_apb_age + 1` wrapped at 7, so the assumption forbade every later write. It made `c_wcl_poll` UNREACHABLE. All WAKE results of revision 1 are void |
| WCL-003: `w_cnt` restarts with a clear or an AON reset | the APB counter kept its old value when no APB edge fell into the AON part |
| WCL-002, WCL-005: only after `m_settled` | after a reset of one domain the toggles still settle; SR-001 already allows a write in this time to be ignored |
| WCL-004: a write in the cycle after a new clear is not counted as a poll | the poll of the previous clear was still marked done for one cycle |
| LTP-002: one flag for `gpio_oe`, one for `gpio_od`; cover `c_top_undo_od` added | two violating writes to different fields in adjacent cycles looked like one that was not undone |

The two errors of `run_formal.py` found in the same run (the design outputs were judged as properties; a constant output was reported as undecided) are corrected, and the export maps the logic with `aigmap` instead of `abc -g AND` to save run time; none of this changes a property. The groups with unchanged properties (HS, DMA, LOCK) were run again with the corrected script: 29 of 29 as expected. The corrected WAKE properties hold in 30 random simulations (15 per stage count, independent resets) in which every cover was hit.

Revision 3 (2026-12-26): approved by the user (engineer of this repository) on 2026-12-26 with "Approve and apply". The user approved the list of changes shown in the review; this text was written afterwards. SHA-256 of the approved property files: `gpio_wake_formal.sv` 9c013c0b8e3ef185d5a209422df9fd69552f1ee97e2ccade6cdacbb07a990288, `gpio_dma_formal.sv` 9c911d08714a14fcfe3c912400c3b380de87312d0ca0a2fd1e765abd05dee89a.

| Change | Reason |
|---|---|
| WAKE wrapper: both resets pass through `m_vlsit_rst_sync_scan`, as in `m_gpio_top` | without them the tool used an internal reset shorter than the design can produce; the start-state assumption now holds on the reset pins |
| WAKE wrapper: `u_rst_hs` and the clear ready flag connected | new ports of the BUG-009 fix |
| WCL-002, WCL-005: excluded only until the bound has passed after an AON reset, no longer after an APB reset | stricter check; an AON reset clears the status itself, so a clear that meets it has no result to guarantee |
| WCL-003: after a reset of either domain the AON part of the bound is `PARA_SYNC_STAGES` + 4 cycles | DEC-029 |
| WCL-004: a poll counts only after `m_settled` | an AON reset that cleared the status was taken as a finished poll |
| DMA-003 `as_dma_once`, `c_dma_once` added | the fault check of revision 2 showed that no property detects a request that repeats |

Revision 4 (2026-12-26): approved by the user (engineer of this repository) on 2026-12-26 with "yes" to the question whether to apply the three RTL fixes, the two longer timing limits and the formal property change. The user approved the description shown in the chat; this text was written afterwards. SHA-256 of `gpio_wake_formal.sv` (LF line ends): c44b0ed33b6eab1be78af58d7f40b9d4733b374ba031e863ad016976d07cf762. The other property files are unchanged.

| Change | Reason |
|---|---|
| WCL-003, WCL-005: AON part of the bound `PARA_SYNC_STAGES` + 3, after a reset `PARA_SYNC_STAGES` + 5 cycles | DEC-030 |
| WCL-006: a pin may fall only if a mask of the last 7 AON cycles contains it (before: the mask of the last cycle) | the clear uses the synchronized mask, which is older than the mask of the last cycle |
| WCL-006: the exact value is not checked for a clear that an APB reset interrupted, nor for a mask that changed during the handshake | an interrupted clear may lose pins (7.2). A mask can change during the handshake only for clears without a guarantee, written before the bound after an AON reset; the old form compared such a clear with the mask of the next one |
| WCL-008 `as_wcl_held`, `c_wcl_held` added | proves that the exact part of WCL-006 covers every clear with a guarantee |

Revision 5 (2026-12-27): approved by the user (engineer of this repository) on 2026-12-27 with "Apply the fixes" to the question whether to apply the fixes of BUG-013 and BUG-014. The new proofs had already run on a separate copy of the design to prepare that question. The user approved the description shown in the chat; this text was written afterwards. SHA-256 (LF line ends): `gpio_valid_formal.sv` 364f570f73cc1803eaa8734062fba39072dccfdead0188f7b149c46ff4a07aff, `gpio_wake_formal.sv` 4a5204aff609bed23dc42b2d6054d67536021b0fe08ab1aafce73df8d6e4d5bb. The other property files are unchanged.

| Change | Reason |
|---|---|
| VLD-001, wrapper `gpio_valid_formal`, runs VLD_S2, VLD_S3, VLD_S2N added | no property covered the level crossing after a reset (BUG-013, BUG-014) |
| `am_ratio`, `am_ratio_w` added for VLD only | REQ-CLK-001: the fix relies on one APB cycle per AON cycle |
| WAKE wrapper: `m_gpio_rst_lvl` and `i_rst_n_lvl` connected | new module and port of DEC-031; no WAKE property changed |

Revision 6 (2026-12-29): approved by the user (engineer of this repository) on 2026-12-29 with "Approve and add them" (Q-006), without changes. The runs are step 7 of the change plan of the safety level, approved by the user on 2026-12-28. SHA-256 (LF line ends): `gpio_sfty_sync_formal.sv` 065ecca102c3b2f83919aed602cb74181a49745d55b30dc0081be8f50a1f114e, `gpio_sfty_dcls_formal.sv` 2f9f6bbf8f1f844fdc8a4c6b1b0b8ac479d5c759b92bfbbd714aa2a2bd965460, `gpio_sfty_safe_formal.sv` ee4a97b4071a234d6b65a544742707f9b17c7cafe8e63353c7deb7dc2410ef80, `gpio_wake_formal.sv` 5ea5bab840f31c4290a0e99f31491cc1532b7ba860dd38591595647a52c4b265, `gpio_valid_formal.sv` c6595b86bb939958a9ded156d68522d0256f5ccfab25234a84a218025c6e9af3.

| Change | Reason |
|---|---|
| Wrappers SFS, SFD and SFP with SFS-001, SFS-002, SFD-001 to SFD-004, SFP-001 to SFP-003 | safety level of GPIO 2.1; SFD-004 added with the fix of BUG-016 |
| WAKE and VLD wrappers: doubled synchronizers through `fv_sides.sv`; runs WAKE_S2D and VLD_S2D | the agreement logic changes the arrival time of a bit |
| `am_width` for SFS only | integration limit ASM-014: without it two correct synchronizers may differ for longer than the filter |
| Lemmas for `as_wcl_done` and `as_wcl_held` in WAKE_S2D | both had no answer after 2 hours without them |
| Comments of `gpio_sfty_safe_formal.sv` (SM-13) and `fv_sync_cells.sv` corrected after the run | wrong mechanism number and an outdated list of runs; no property changed |

Added with the same approval: SFS-003 (wrapper `gpio_sfty_find_formal`), SFP-004 and SFP-005 (wrapper `gpio_sfty_hold_formal`). The user approved the descriptions shown in the chat; the code was written afterwards. SHA-256 (LF line ends): `gpio_sfty_find_formal.sv` 651dbec6176f0d0bafa746b3f595cec37d4c06654c62d2f0bea491fc24cc4659, `gpio_sfty_hold_formal.sv` d255a3009afa2534932cad7c27a098095bbdb94a2c198fee65b7c569c9e9110c.

| Change | Reason |
|---|---|
| SFS-003 in a wrapper without `am_width` | with that limit two correct synchronizers never differ for 4 cycles, so the property would be vacuous |
| SFP-004, SFP-005 in a wrapper of their own | they need a reset in the first step; the approved SFP properties hold without one |
| Late sampling model in SFH | with ideal synchronizers the fault check did not detect a release that ignores the first request (SP7) |

Revision 7 (2026-12-29): approved by the user (engineer of this repository) on 2026-12-29 with "Apply the fixes" to the question whether to apply the fixes of BUG-019 to BUG-021 with the proof property changes. The proofs had already run on a separate copy of the design to prepare that question. The user approved the description shown in the chat. SHA-256 (LF line ends): `gpio_sfty_hold_formal.sv` a584ccb6c9b3b0973a1c87b06cd81876e0856b4f4918c560ec5b0ea448bab903, `gpio_sfty_race_formal.sv` 93c94c2a7af00314136e91f3987415e172302835680946d89e595146935026fc.

| Change | Reason |
|---|---|
| Reference model of SFP-004 and SFP-005: a rising edge of either request sets the hold flag | DEC-045 changed the rule; the old model fails on the fixed RTL |
| SFP-006, wrapper `gpio_sfty_race_formal`, run SFR added | no property compared the two paths while a request changes next to a write (BUG-019) |

Revision 8 (2026-12-31): approved by the user (engineer of this repository) on 2026-12-31 with "Apply the fixes" to the question whether to apply the fixes of BUG-022 to BUG-024. The proofs of the changed blocks had already run on a separate copy of the design to prepare that question. The user approved the description shown in the chat. SHA-256 (LF line ends): `gpio_sfty_hold_formal.sv` b0c99e3d2d0ee700df53210b924602602924d2081de4fbfa78ed56e7b8991b08, `gpio_sfty_race_formal.sv` c43d5bf1c4e3257788edf31fd3f32c2b41fd170a41e6be64482150bbcfe2757b, `gpio_wake_formal.sv` 6e66e577e10e07cb6203d97382fa0322c7bef5779faa82a4c2d47ab8e159d497, `fv_sides.sv` 28a3cb6b53891c9dd12723051b92aa6f9605d0227513cc65609af71f2efa5065.

| Change | Reason |
|---|---|
| Reference model of SFP-004 and SFP-005: majority of three synchronized requests | DEC-048 changed the rule |
| SFP-007 (run SFH) and SFP-008 (run SFR) added | the vote is new; no property checked that the safe control raises no alarm without a fault |
| Runs SFH_L1 and SFR_L1 added | the doubled safe control exists at level 1 too since DEC-048 |
| WAKE wrapper and `fv_sides.sv`: clear ready flag with two bits, `i_d_r` connected | DEC-049; no WAKE property changed |

Added after this approval (2026-12-31): approved by the user (engineer of this repository) on 2026-12-31 with "Approve the connection" (Q-007), after the runs. The wrappers of SFS and SFE now connect the new input `i_d_r` of `m_gpio_sync` to the same signal as `i_d`. Without it the tool takes any value for the second synchronizer, which is not the design. No property and no assumption changed. SHA-256 (LF line ends): `gpio_sfty_sync_formal.sv` 45b2c4db49833f93a5d6cf02b6f5e2bbd988546dd14e6cff3cda6c6b03066cb0, `gpio_sfty_find_formal.sv` dee078476a901fbc77bfdae6ac9cca755fa3eafc7b701bf61eb2de228077a5ba.
