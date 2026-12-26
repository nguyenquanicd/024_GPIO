# Formal test plan: GPIO 2.0, lock, wake clear and DMA handshakes

## 1. Summary

Design `m_gpio_top` with `m_gpio_ctrl`, `m_gpio_aon`, `m_gpio_hs`. Specification `spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md` 2.0-draft1 (DEC-001 to DEC-029). Tool: Yosys 0.72+51 with the slang plugin and ABC `pdr` (Property Directed Reachability) of the OSS CAD Suite. Properties: 22 assertions, 28 covers, 2 assumptions, in 5 wrappers and 6 runs. A PROVEN result is an unbounded proof for the stated configuration. It says nothing about analog behavior, timing or other parameter values.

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

Reset: in HS, DMA, LOCK and LTOP the reset is sampled at the clock edge, so a reset pulse between two edges is not covered; in WAKE every reset and clock edge is a separate step, so it is covered.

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
| WAKE: cells `VLSIT_CELL_SYNC_2FF_RN`, `_3FF_RN` replaced by `sva/fv_sync_cells.sv` | a changed bit may arrive one cycle late | includes the library cell behavior and adds the late sample |
| Inputs that the wrappers do not connect | not part of the property | free in every cycle, so nothing is excluded |
| LTOP: `i_clk_aon` connected to `i_clk_apb` | no AON logic in the property | the AON side cannot reach the lock or the pad enable |

## 6. Environment assumptions

| Assumption | Source | Why it is legal | Constrains | Guaranteed by |
|---|---|---|---|---|
| start state | 7.2 | every run begins with the reset | both resets, first step only | system power-on |
| `am_apb_gap` | 6.3 | a transfer has a setup and an access cycle | `i_reg_wr_en` never in adjacent cycles (WAKE) | `m_vlsit_csr_gpio`, outside this plan |
| `am_first_access` | 7.2 RST-APB | first access 4 cycles after release, minus the reset synchronizer | `i_reg_wr_en` (WAKE) | integration rule |

HS, DMA, LOCK and LTOP have no assumption except the start state.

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
| WCL-003 | REQ-FUNC-013 | SR-001 | A write after the bound is accepted; after a reset of either domain the AON part is `PARA_SYNC_STAGES` + 4 cycles | `as_wcl_accept` | DEC-028, DEC-029 | WAKE_S2, WAKE_S3 |
| WCL-004 | REQ-FUNC-013 | none | A write after the poll read 0 is accepted | `as_wcl_poll` | 11.2.9 | WAKE_S2, WAKE_S3 |
| WCL-005 | REQ-FUNC-013 | SR-003 | A clear written after the bound has passed once since the last AON reset is applied within the AON bound | `as_wcl_done` | DEC-028, DEC-029 | WAKE_S2, WAKE_S3 |
| WCL-006 | REQ-FUNC-013 | none | Status falls only by a clear; a new edge wins; `o_int_wake` is its OR | `as_wcl_sts` | WF-020 | WAKE_S2, WAKE_S3 |
| WCL-007 | REQ-FUNC-013 | none | The mask is stable when the AON side uses it | `as_wcl_mask` | CDC-004 | WAKE_S2, WAKE_S3 |

Not in this plan, although the specification names a formal check: SVA-002, SVA-004, SVA-005, SVA-006, SVA-007 (REQ-FUNC-003, 016, 023, REQ-IF-006, 007). They keep their simulation evidence. The user asked for the lock, wake-clear and DMA handshakes.

## 8. Cover plan

Every assertion has at least one cover with the same plan ID in the inventory (`c_` properties). A cover is COVERED when `pdr` finds a trace to it. An assertion whose cover is UNREACHABLE is not counted as evidence.

## 9. Proof strategy

One AIGER file per property; `pdr` with 300 s per property, 4 in parallel; a property without an answer is reported UNDECIDED and not as a pass. Then a fault check on copies of the RTL: at least one injected fault per plan group; a fault that no property detects is reported.

Command: `verification_v2/scripts/run_formal.py --build-dir BUILD_FOLDER prove`

## 10. Acceptance criteria

Every assertion PROVEN and every cover COVERED in every run of its configuration. A failure is analyzed and shown to the user; no property, assumption or RTL file is changed for it without a decision.

## 11. Open questions

| ID | Question | Options offered | User's answer | Decision |
|---|---|---|---|---|
| Q-001 | Approve this plan, the property code and the Yosys profile | approve, approve with changes, do not approve | "Approve the plan" (user, 2026-12-25) | approved without changes |
| Q-002 | Approve the property changes of revision 2 (section 12) | approve, approve with changes, do not approve | "Approve the changes" (user, 2026-12-25) | approved without changes |
| Q-003 | Apply the RTL fix of BUG-009, the property changes of revision 3 (section 12) and the specification update | apply, do not apply | "Approve and apply" (user, 2026-12-26) | approved without changes |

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
