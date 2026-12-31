# VLSIT GPIO 2.0 - Bug Report

| Item | Value |
|---|---|
| Document | `024_GPIO/verification_v2/bug_report.md` |
| IP | VLSIT GPIO 2.0 (VLSIT-GPIO-SPEC 2.0-draft1), top module `m_gpio_top`, RTL `024_GPIO/rtl_v2` as on disk 2026-12-23 (working tree, no commit hash recorded). The analysis rows describe the RTL and specification before the decisions; the Resolution rows describe the change |
| Version | 0.9 |
| Date | 2026-12-31 |
| Status | All 24 bugs are closed. BUG-022 to BUG-024 (fault injection at the safety levels) decided (Fix RTL) and applied on 2026-12-31. BUG-019 to BUG-021 (crossing review of the safety levels) decided (Fix RTL) and applied on 2026-12-29. BUG-015 to BUG-018 decided (Fix RTL) and applied on 2026-12-28; BUG-001 to BUG-005 decided by the user on 2026-12-23 (answer "do as proposed") and applied; BUG-006 decided (Fix RTL) and applied the same day; BUG-007 decided (Update document) and applied the same day; BUG-008 decided (Update document) and applied on 2026-12-25; BUG-009 to BUG-012 decided (Fix RTL) and applied on 2026-12-26; BUG-013 and BUG-014 decided (Fix RTL) and applied on 2026-12-27. |
| Author | AI agent (Claude Opus 5.5, model ID claude-opus-5-5), specification-based testbench of `verification_v2/` |
| Companion documents | `verification_v2/dv_spec.md`, `verification_v2/logs/regression_summary.csv`, `verification_v2/faults/fault_table.csv`, `verification_v2/faults/review_ledger.csv` |

**How to read this report.** This is the only list of defects of the IP (R-310): every defect found by a test, a checker, a review or a tool run is here, and the design verification specification and the verification report refer to it by bug ID. Each bug has one table (R-311). The analysis columns are filled by the author; the last four rows (`Engineer Confirmation`, `Engineer`, `Date`, `Resolution`) are filled only by the engineer who decides (R-312). The author writes `Pending` and leaves the other three empty.

Each table also carries the R-026 analysis rows: what the specification says (with its section), what the RTL does (`file:line`), what the test does, the candidates (A RTL wrong, B test wrong, C specification silent or contradictory), the impact, the options and the recommendation. The tests were written from the specification only (R-023); the RTL was read only after the failures, to diagnose them. No RTL file was changed and no check was weakened to obtain a pass.

Allowed `Engineer Confirmation` values: `Pending` (author), `Fix RTL`, `Update document`, `Ignore (waive)`, `Need more info`.

Allowed `Classification` values: `RTL defect`, `Specification defect`, `Specification ambiguity`, `Testbench defect`, `Tool or flow issue`, `Not a defect`.

Allowed `Status` values: `Open`, `Fixed - awaiting regression`, `Closed`.

---

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-001 | Partial-PSTRB write with i_ctrl_slverr_en = 0 writes only the strobed bytes | Medium | RTL defect | Fix RTL | Update document | Closed |
| BUG-002 | Register writes take effect one cycle earlier than WF-001 / WF-003 / OP-015 | Low | Specification ambiguity | Update document | Update document | Closed |
| BUG-003 | o_evt_pin stays high for the whole active level of a level trigger | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-004 | Pin DMA request rises one cycle after o_evt_pin, WF-016 shows the same cycle | Low | Specification ambiguity | Need more info | Update document | Closed |
| BUG-005 | gpio_sinj sets gpio_sraw bits of absent options | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-006 | Configuration check window is 4 cycles, the specification says 3 | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-007 | A second key write while the lock is armed: REQ-FUNC-020 and the FSM table disagree | Low | Specification ambiguity | Update document | Update document | Closed |
| BUG-008 | A wake clear written before the previous one is acknowledged is ignored, and the specification does not say so | Low | Specification ambiguity | Update document | Update document | Closed |
| BUG-009 | After an APB reset during a wake clear, early new clears can change the clear mask while the AON side uses it | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-010 | An APB reset can change the wake clear mask next to the AON edge that uses it | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-011 | The loopback check samples asynchronous pad values without a synchronizer | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-012 | The levels to CLK-APB pass a multiplexer in front of the synchronizers | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-013 | An AON reset alone gives a false rising event on a high pin with debounce on | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-014 | An AON reset alone can give a false event when the valid flag and the level arrive in different APB cycles | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-015 | A fault of the safe-state event is not detected at the safety levels | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-016 | A stuck reset of a lockstep copy switches the checks of its domain off without an alarm | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-017 | A fault of the loopback error event is not detected at the safety levels | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-018 | The loopback test injection is too deep for the frequency target at 32 pins | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-019 | A request that changes next to a release or latch write gives a false alarm at ASIL D | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-020 | A clear or test injection of an always-on detector can be lost after an APB reset | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-021 | The clear ready flag of the lockstep copy reaches the always-on compare without a synchronizer | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-022 | The safe control has no check at ASIL B | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-023 | One upset of a request synchronizer latches the safe state without an alarm at ASIL D | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-024 | An upset of the clear ready flag loses a wake clear without an alarm | Medium | RTL defect | Fix RTL | Fix RTL | Closed |

## 2. Summary

| Item | Count |
|---|---|
| Bugs | 24 |
| Critical | 0 |
| High | 0 |
| Medium | 15 |
| Low | 9 |
| Pending confirmation | 0 |
| Engineer confirmed | 24 |
| Closed | 24 |

---

## 3. Bugs

### BUG-001 Partial-PSTRB write with i_ctrl_slverr_en = 0 writes only the strobed bytes

| Field | Value |
|---|---|
| ID | BUG-001 |
| Title | With `i_ctrl_slverr_en` = 0 a write with PSTRB not all ones updates only the strobed byte lanes instead of the whole word |
| Level | system |
| Found by | check C9 of `t_reg_apb_access` |
| Testcase | t_reg_apb_access, CFG-FULL (also fails in CFG-BASE, CFG-MIN1, CFG-CAM16, CFG-SAFE16, both branches) |
| Seed | 1 (directed; the failure does not depend on the seed) |
| Log | `verification_v2/logs/t_reg_apb_access__CFG-FULL__synthesis__s1.log:10` |
| Reproduction | `python scripts/run_tb.py run --test t_reg_apb_access --cfg CFG-FULL --branch synthesis --seed 1` (from `024_GPIO/verification_v2`) |
| Symptom | Failure: write of 0x5A3CC3A5 to gpio_out (0x14) with PSTRB = 0x1 and slverr_en = 0 completes OKAY, then gpio_out reads 0x000000A5 instead of 0x5A3CC3A5 (time 3625 ns, cycle 1812). Test does: drives the write through the APB BFM, reads gpio_out back and compares with the whole word. |
| Expected | Spec says: section 11.4 table row "Write with PSTRB not all ones: PSLVERR and no change when `i_ctrl_slverr_en` = 1; whole-word write when 0" (`spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md:2086`); DEC-003 (`VLSIT_GPIO_HDS.md:2379`) states that software writes full words. |
| Root-cause analysis | RTL does: the write-strobe flop is captured on every write independently of `i_slverr_en` and masks the written byte lanes: `rtl_v2/csr/m_vlsit_csr_gpio.sv:1541` (comment "Capture PSTRB independently of i_slverr_en; it always masks the bytes updated by a write"), `rtl_v2/csr/m_vlsit_csr_gpio.sv:1546` and the mask `rtl_v2/csr/m_vlsit_csr_gpio.sv:1550`; `rtl_v2/csr/m_vlsit_csr_gpio.sv:1513` says "When disabled, PSTRB still selects the bytes written". Candidates: A (RTL wrong) - the generated CSR follows the APB byte-strobe convention, not 11.4; B (test wrong) - no, the test follows the 11.4 row literally; C (spec) - the spec is explicit, but the row may have been written without knowing the generator behaviour (DEC-003 calls the reject "generator behavior"). |
| Evidence | log line above; waveform `verification_v2/waveforms_tc/t_reg_apb_access__CFG-FULL__synthesis__s1.vcd`, signals pstrb, pwdata, psel/penable/pready around 3600-3625 ns |
| Classification | RTL defect |
| Confidence | FACT (shown by the run and the RTL lines) |
| Severity | Medium: firmware that relies on 11.4 (slverr disabled, sub-word store from a byte/halfword C access) gets a byte merge instead of a whole-word write; the register then holds a mix of old and new bytes. No effect when firmware writes full words (DEC-003). |
| Proposed action | Fix RTL: options (1) mask the strobe with `i_slverr_en` in the CSR generator so that slverr_en = 0 writes all lanes (matches 11.4); (2) keep the RTL and change the 11.4 row to "strobed bytes only when 0" (Update document). Recommendation: option 1 if 11.4 reflects the system intent, because the spec is explicit; the fail-before / pass-after test is t_reg_apb_access C9. |
| Conclusion | The CSR applies PSTRB as a byte mask even with error responses disabled, contradicting 11.4; recommend fixing the CSR generator output (or, if the byte-lane behaviour is wanted, updating 11.4). |
| Spec says | 11.4: whole-word write when `i_ctrl_slverr_en` = 0 |
| RTL does | byte-lane write per PSTRB (`rtl_v2/csr/m_vlsit_csr_gpio.sv:1546`) |
| Test does | writes 0x5A3CC3A5 with PSTRB 0x1, expects 0x5A3CC3A5 (`verification_v2/tests/t_reg_apb_access.svh:156`) |
| Candidates | A RTL (likely), C spec unaware of the generator behaviour |
| Impact | wrong register contents for sub-word writes when slverr is disabled |
| Options | Fix RTL (generator) / Update document 11.4 |
| Recommendation | Fix RTL, unless the system architect prefers byte-lane writes |
| Engineer Confirmation | Update document |
| Engineer | VLSI Technology (user) |
| Date | 2026-12-23 |
| Resolution | `spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md` 2.0-draft1, update of 2026-12-23: row "Write with PSTRB not all ones" of 11.4, AMBA APB row, DEC-003, new DEC-022. RTL unchanged. t_reg_apb_access C9 now expects only the strobed bytes and passes in the 12 runs of `logs/regression_summary.csv`. The author's recommendation changed from Fix RTL to Update document before the decision, because byte strobes are the standard APB meaning. |
| Status | Closed |

### BUG-002 Register writes take effect one cycle earlier than WF-001 / WF-003 / OP-015

| Field | Value |
|---|---|
| ID | BUG-002 |
| Title | CSR fields update at the first access edge (with PREADY), so pads and the pad-source selection change one cycle earlier than the waveforms of the specification |
| Level | system |
| Found by | checks C4, C5 of `t_out_drive_atomic`; check C3 of `t_alt_safe` |
| Testcase | t_out_drive_atomic (CFG-FULL, CFG-BASE, CFG-MIN1), t_alt_safe (CFG-FULL, CFG-SAFE16), both branches |
| Seed | 1 (directed timing checks; independent of the seed) |
| Log | `verification_v2/logs/t_out_drive_atomic__CFG-FULL__synthesis__s1.log:10`, `verification_v2/logs/t_out_drive_atomic__CFG-FULL__synthesis__s1.log:11`, `verification_v2/logs/t_alt_safe__CFG-FULL__synthesis__s1.log:10` |
| Reproduction | `python scripts/run_tb.py run --test t_out_drive_atomic --cfg CFG-FULL --branch synthesis --seed 1 --vcd` |
| Symptom | Failure: after a gpio_oe write the BFM returns at the completion edge (the edge that samples PREADY = 1); o_pad_oe[0] has already changed 0.1 ns after that edge (1825 ns); after gpio_out_set, o_pad_out[0] has changed 1 cycle after the completion edge (1815 ns); after gpio_alt_sel0 the pad source has changed in the completion cycle (451 ns). Test does: samples the pads 0.1 ns after the completion edge and one / two cycles later. |
| Expected | Spec says: WF-001 (`spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md:1301`) shows `gpio_oe.oe` changing at the completion edge and `o_pad_oe` one cycle later ("the field changes after the write edge, o_pad_oe one cycle later"); WF-003 (`VLSIT_GPIO_HDS.md:1317`) shows the atomic set reaching `o_pad_out` two cycles after the completion edge; OP-001 "Registered: 1 cycle after the register update" (`VLSIT_GPIO_HDS.md:1228`); OP-015 "selection: 1 cycle after the register update" (`VLSIT_GPIO_HDS.md:1242`). |
| Root-cause analysis | RTL does: the synchronous CSR front end captures the SETUP phase (`rtl_v2/csr/m_vlsit_csr_gpio.sv:1817` to `rtl_v2/csr/m_vlsit_csr_gpio.sv:1827`), so `w_wr_en` is active in the first access cycle and the field flop (`rtl_v2/csr/m_vlsit_csr_gpio.sv:1890`) loads at the edge that also raises PREADY (`rtl_v2/csr/m_vlsit_csr_gpio.sv:1831`); the pad flops then load from the field one cycle later (`rtl_v2/m_gpio_ctrl.sv:1324`), i.e. at the completion edge. The pad is still one register after the field (OP-001 holds), but the field is one cycle earlier than WF-001. Candidates: A (RTL) - the CSR timing differs from the waveforms; B (test) - no, the test reads the waveforms literally; C (spec) - the spec itself flags the CSR timing as unconfirmed: ASM-003 (`VLSIT_GPIO_HDS.md:2367`) and open item MOI-01 "Confirm the cycle of o_reg_wr_en against the generated CSR (ASM-003) before RTL" (`spec/VLSIT_GPIO_HDS/modules/M02_m_gpio_ctrl.md:1148`). |
| Evidence | waveform `verification_v2/waveforms_tc/t_out_drive_atomic__CFG-FULL__synthesis__s1.vcd` around 1805-1830 ns (psel, penable, dut_pready, pad_out, pad_oe); `verification_v2/waveforms_tc/t_alt_safe__CFG-FULL__synthesis__s1.vcd` around 440-455 ns |
| Classification | Specification ambiguity |
| Confidence | FACT (timing shown by the runs and the RTL lines) |
| Severity | Low: the pads change one APB cycle (2 ns) earlier than drawn; no functional loss, but any SoC timing budget or software assumption built from WF-001/WF-003 is off by one cycle; OP-002 serialisation still holds. |
| Proposed action | Update document: redraw WF-001, WF-003, WF-017, WF-023, WF-024 and the 10.3 cycle table with the field update at the PREADY edge, and close MOI-01/ASM-003; or Fix RTL if the drawn timing is a requirement (delay the write enable one cycle). Recommendation: update the specification; the tests t_out_drive_atomic C4/C5 and t_alt_safe C3 then change their expected edge, which needs the engineer's decision first. |
| Conclusion | The RTL writes CSR fields in the PREADY cycle, one cycle before the field timing drawn in WF-001; the specification marks this cycle as unconfirmed, so the author recommends updating the waveforms. |
| Spec says | WF-001 field at the completion edge, pad one cycle later; WF-003 pad two cycles after completion |
| RTL does | field at the PREADY edge, pad at the completion edge (direct) or one cycle after (atomic) |
| Test does | expects the WF-001/WF-003 edges exactly (`verification_v2/tests/t_out_drive_atomic.svh:51`, `verification_v2/tests/t_alt_safe.svh:47`) |
| Candidates | C spec unconfirmed (MOI-01), A RTL |
| Impact | one-cycle difference in documented timing |
| Options | Update document (waveforms, cycle table) / Fix RTL (delay write enable) |
| Recommendation | Update document |
| Engineer Confirmation | Update document |
| Engineer | VLSI Technology (user) |
| Date | 2026-12-23 |
| Resolution | `spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md` 2.0-draft1, update of 2026-12-23: APB write rows in the 10.3 cycle table, WF-001, 003, 004, 005, 009, 015, 017, 021, 022, 023, 028 and 030 redrawn from sampled waveforms, OP-021 latency, new DEC-023. WF-024 already matched the RTL. RTL unchanged. t_out_drive_atomic C4/C5 and t_alt_safe C3 follow 10.3 and pass. |
| Status | Closed |

### BUG-003 o_evt_pin stays high for the whole active level of a level trigger

| Field | Value |
|---|---|
| ID | BUG-003 |
| Title | With a high-level or low-level trigger, `o_evt_pin[i]` is high in every cycle while the level is active instead of giving one pulse |
| Level | system |
| Found by | assertion INV-002 (gpio_spec_chk), check C4 of `t_irq_trigger_types` |
| Testcase | t_irq_trigger_types, CFG-FULL and CFG-SAFE16, both branches |
| Seed | 1 (also 2 and 3 in the metastable branch) |
| Log | `verification_v2/logs/t_irq_trigger_types__CFG-FULL__synthesis__s1.log:10` (INV-002), `verification_v2/logs/t_irq_trigger_types__CFG-FULL__synthesis__s1.log:15` (C4) |
| Reproduction | `python scripts/run_tb.py run --test t_irq_trigger_types --cfg CFG-FULL --branch synthesis --seed 1 --vcd` |
| Symptom | Failure: high-level trigger on pin 3: 12 event cycles for one activation before the clear and 23 in total (type 3), low-level type 4: 14 and 26; INV-002 fails from 1375 ns on every cycle of the level. Test does: counts o_evt_pin cycles from the pin change until the level is removed and checks one pulse per activation. |
| Expected | Spec says: 11.2.14 Limitations "a level trigger gives one pulse when the level becomes active" (`spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md:1969`); port table o_evt_pin "Pulse (1 cycle per event)" (`VLSIT_GPIO_HDS.md:864`); REQ-FUNC-014 one-APB-cycle pulse per pin event (`VLSIT_GPIO_HDS.md:181`). |
| Root-cause analysis | RTL does: `w_evt` includes the level term `i_gpio_int_lvl_lvl & w_lvl_act`, true in every cycle of the active level (`rtl_v2/m_gpio_ctrl.sv:1423`), and the event flop loads `w_evt & evt_en` every cycle (`rtl_v2/m_gpio_ctrl.sv:1435`), so o_evt_pin follows the level. The same `w_evt` correctly re-sets gpio_irq_raw every cycle (REQ-FUNC-009), but the event output needs the rising edge of the level condition. Candidates: A (RTL) - shares the raw-set term with the event output; B (test) - no; C (spec) - REQ-FUNC-014 says "each pin event" and REQ-FUNC-009 treats every active cycle as a level event, so read alone it allows a pulse per cycle, but 11.2.14 resolves this explicitly. |
| Evidence | waveform `verification_v2/waveforms_tc/t_irq_trigger_types__CFG-FULL__synthesis__s1.vcd`, evt_pin32 and pad_in32 from 1370 ns to 1420 ns |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Medium: an event fabric that starts an ADC conversion or a DMA transfer per event (FEAT-011) receives one trigger per APB cycle (500 M/s) for as long as the level stays active. |
| Proposed action | Fix RTL: drive o_evt_pin from the level-active edge for level triggers (for example `w_lvl_act & ~prev_lvl_act` for the level term) while keeping the per-cycle raw set; fail-before / pass-after: t_irq_trigger_types C4 and INV-002. Alternative: Update document (REQ-FUNC-014 and 11.2.14) if a continuous level output is wanted. |
| Conclusion | The event output reuses the per-cycle level term of the raw register and so is continuous for level triggers; 11.2.14 asks for one pulse; recommend fixing the RTL. |
| Spec says | one pulse when the level becomes active (11.2.14) |
| RTL does | high every cycle while the level is active (`rtl_v2/m_gpio_ctrl.sv:1423`) |
| Test does | counts pulses per activation (`verification_v2/tests/t_irq_trigger_types.svh:79`); INV-002 checks pulse width 1 |
| Candidates | A RTL (likely), C REQ-FUNC-014 wording |
| Impact | event storm on the SoC event fabric for level triggers |
| Options | Fix RTL / Update document |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | VLSI Technology (user) |
| Date | 2026-12-23 |
| Resolution | `rtl_v2/m_gpio_ctrl.sv:1455` to `:1473` (block gen_evt): one event pulse when the level becomes active; the raw bit is still set every cycle. DEC-025. Fail before: `logs/before_fix/t_irq_trigger_types__CFG-FULL__synthesis__s1.log` and the CFG-SAFE16 log (C4, INV-002). Pass after: run IDs t_irq_trigger_types__CFG-FULL__synthesis__s1 and t_irq_trigger_types__CFG-SAFE16__synthesis__s1, test source unchanged; full regression 96/96. Commit `7c5d513`. |
| Status | Closed |

### BUG-004 Pin DMA request rises one cycle after o_evt_pin, WF-016 shows the same cycle

| Field | Value |
|---|---|
| ID | BUG-004 |
| Title | `o_dma_pin_req[k]` rises two cycles after the synchronized pin change (one cycle after o_evt_pin), WF-016 draws it one cycle after the change |
| Level | system |
| Found by | check C5 of `t_dout_pin_dma` |
| Testcase | t_dout_pin_dma, CFG-FULL, both branches (seeds 1, 2, 3) |
| Seed | 1 |
| Log | `verification_v2/logs/t_dout_pin_dma__CFG-FULL__synthesis__s1.log:10` |
| Reproduction | `python scripts/run_tb.py run --test t_dout_pin_dma --cfg CFG-FULL --branch synthesis --seed 1 --vcd` |
| Symptom | Failure: pin 2 rising with channel 0 enabled and event output enabled: o_evt_pin[2] rises at cycle 481, o_dma_pin_req[0] at cycle 482 (1009 ns). The handshake itself completes and SVA-001 passes. Test does: stamps the rising cycles of both outputs with one monitor and expects them equal. |
| Expected | Spec says: OP-013 "pending set on edge; FSM hs ... 1 cycle after detection" (`spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md:1240`) and OP-009 event output "1 cycle after detection" (`VLSIT_GPIO_HDS.md:1236`); WF-016 draws o_dma_pin_req rising one cycle after w_lvl_apb changes (`VLSIT_GPIO_HDS.md:1421`), the same delay WF-010 shows for o_evt_pin; MFN-10 latency 1 (`spec/VLSIT_GPIO_HDS/modules/M02_m_gpio_ctrl.md:52`). |
| Root-cause analysis | RTL does: the edge sets the pending flag `reg_pd_pend` (`rtl_v2/m_gpio_ctrl.sv:1632`), and the handshake FSM `u_hs_dma` (`rtl_v2/m_gpio_ctrl.sv:1636`) enters its REQ state from the pending flag one cycle later and decodes o_req from that state (`rtl_v2/m_gpio_hs.sv:80`): two flops in series. Candidates: A (RTL) - one register more than WF-016; B (test) - no; C (spec) - OP-013 lists "pending set on edge; FSM hs" which implies two registers, while WF-016 and MFN-10 give 1 cycle. |
| Evidence | waveform `verification_v2/waveforms_tc/t_dout_pin_dma__CFG-FULL__synthesis__s1.vcd`, evt_pin32[2] and pin_req[0] around 960-970 ns |
| Classification | Specification ambiguity |
| Confidence | FACT |
| Severity | Low: one APB cycle (2 ns) of extra latency on a DMA trigger; the FEAT-015 use case has 33 us between samples. |
| Proposed action | Need more info: the engineer states whether the 1-cycle latency of WF-016/MFN-10 is a requirement. If yes, Fix RTL (request from the pending set term, or bypass); if not, Update document (WF-016, MFN-10 latency 2). The fail-before / pass-after test is t_dout_pin_dma C5. |
| Conclusion | The pin DMA request is one cycle later than WF-016 because of the pending flag plus the handshake register; the specification is not consistent with itself, so the author asks for a decision. |
| Spec says | request 1 cycle after detection (WF-016, MFN-10) |
| RTL does | request 2 cycles after detection (`rtl_v2/m_gpio_ctrl.sv:1632`, `rtl_v2/m_gpio_hs.sv:80`) |
| Test does | compares the request cycle with the o_evt_pin cycle (`verification_v2/tests/t_dout_pin_dma.svh:82`) |
| Candidates | C spec (likely), A RTL |
| Impact | 2 ns latency |
| Options | Fix RTL / Update document |
| Recommendation | Update document unless the latency is a requirement |
| Engineer Confirmation | Update document |
| Engineer | VLSI Technology (user) |
| Date | 2026-12-23 |
| Resolution | `spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md` 2.0-draft1, update of 2026-12-23: OP-013 and M02 MFN-10 latency 2 cycles after detection, WF-016 redrawn, WF-015 output DMA request moved the same way, new DEC-024. RTL unchanged. t_dout_pin_dma C5 expects the request 1 cycle after o_evt_pin and passes. |
| Status | Closed |

### BUG-005 gpio_sinj sets gpio_sraw bits of absent options

| Field | Value |
|---|---|
| ID | BUG-005 |
| Title | A 0-to-1 write of a gpio_sinj bit sets the gpio_sraw bit even when the option of that bit is absent, and o_int_sys follows it |
| Level | system |
| Found by | check C1 and C2 of `t_sys_irq_counters`; check C12 of `t_reg_apb_access` |
| Testcase | t_sys_irq_counters CFG-SAFE16 (also CFG-BASE in a direct run); t_reg_apb_access CFG-BASE, CFG-MIN1, CFG-CAM16, CFG-SAFE16; both branches |
| Seed | 1 |
| Log | `verification_v2/logs/t_sys_irq_counters__CFG-SAFE16__synthesis__s1.log:8`, `verification_v2/logs/t_reg_apb_access__CFG-BASE__synthesis__s1.log:8` |
| Reproduction | `python scripts/run_tb.py run --test t_sys_irq_counters --cfg CFG-SAFE16 --branch synthesis --seed 1` |
| Symptom | Failure: in CFG-SAFE16 (PARA_CAP_EN = 0) gpio_sinj.cap_ovf 0-to-1 gives gpio_sraw = 0x00000001 and, with gpio_sen.cap_ovf = 1, o_int_sys = 1 (245 ns); in CFG-BASE gpio_sraw reads 0xFFF after the register sweep. Test does: injects each bit and expects gpio_sraw = (bit AND present options). |
| Expected | Spec says: REQ-PARAM-002 "status fields [of an absent option] shall read 0" (`spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md:163`); every gpio_sraw field description "Bits of absent options stay 0" (`spec/VLSIT_GPIO_HDS/gpio_regs.json:1316`); FEAT-007 "bits of absent options stay 0" (`VLSIT_GPIO_HDS.md:78`). |
| Root-cause analysis | RTL does: the hardware event vector gates absent options (`rtl_v2/m_gpio_ctrl.sv:1457` to `rtl_v2/m_gpio_ctrl.sv:1463`), but the injection term `w_sinj & ~reg_inj_d` is ORed in without the presence mask (`rtl_v2/m_gpio_ctrl.sv:1464`) and drives the raw-bit hardware write enables (`rtl_v2/m_gpio_ctrl.sv:995`). Candidates: A (RTL) - missing presence mask on the injection; B (test) - no, the expectation is the workbook text; C (spec) - DEC-001 (`VLSIT_GPIO_HDS.md:2377`) lets fields of absent options store writes, but gpio_sraw is a status (w1c, hardware-set) register and its description is explicit. |
| Evidence | waveform of a direct run with `--vcd`; log lines above |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Low: only software injection (a test feature) can set the bits; a driver that injects every bit in a self-test sees events of options that do not exist and o_int_sys can assert for them. |
| Proposed action | Fix RTL: AND the injection term with a parameter-derived presence mask (the same conditions as the hardware events) at `rtl_v2/m_gpio_ctrl.sv:1464`; fail-before / pass-after: t_sys_irq_counters C1 in CFG-SAFE16 and t_reg_apb_access C12 in CFG-BASE. |
| Conclusion | Injection bypasses the option presence gating of gpio_sraw; recommend masking it with the option parameters. |
| Spec says | bits of absent options stay 0 |
| RTL does | injection sets them (`rtl_v2/m_gpio_ctrl.sv:1464`) |
| Test does | expects raw = injected bit AND present (`verification_v2/tests/t_sys_irq_counters.svh:40`) |
| Candidates | A RTL (likely), C DEC-001 reading |
| Impact | spurious system events for absent options in self-test |
| Options | Fix RTL / Update document (allow injection of absent bits) |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | VLSI Technology (user) |
| Date | 2026-12-23 |
| Resolution | `rtl_v2/m_gpio_ctrl.sv:114` (presence mask `LPARA_SYS_PRES`) and `:1504`; three option parameters added to `m_gpio_ctrl` and connected in `m_gpio_top`. DEC-026. Fail before: `logs/before_fix/t_sys_irq_counters__CFG-SAFE16__synthesis__s1.log` (C1, C2) and `logs/before_fix/t_reg_apb_access__CFG-BASE__synthesis__s1.log` (C12). Pass after: the same run IDs in `logs/`, checks unchanged; full regression 96/96. Commit `7c5d513`. |
| Status | Closed |

### BUG-006 Configuration check window is 4 cycles, the specification says 3

| Field | Value |
|---|---|
| ID | BUG-006 |
| Title | The update window of the configuration check lasts 4 cycles (the `i_cfg_upd` cycle plus 3 counted cycles) instead of the 3 cycles of DEC-012 |
| Level | module |
| Found by | review of the sampled waveforms while WF-028 was redrawn for BUG-002; check C9 of `t_lock_cfgchk` was then added and fails on the unfixed RTL |
| Testcase | t_lock_cfgchk, CFG-FULL and CFG-SAFE16 |
| Seed | 1 |
| Log | `verification_v2/logs/before_fix/t_lock_cfgchk__CFG-FULL__synthesis__s1.log:8` |
| Reproduction | `python scripts/run_tb.py run --test t_lock_cfgchk --cfg CFG-FULL --branch synthesis --seed 1 --vcd --vcd-scope all`, signals `gen_ent[0].reg_upd_win`, `w_in_win`, `i_cfg_upd` of u_pad after the first `gpio_oe` write |
| Symptom | Failure: `w_in_win[0]` is 1 for 4 cycles: the first cycle with the new `gpio_oe` value, then `reg_upd_win` = 3, 2, 1. Test does: C9 writes `gpio_od`, forces a bit flip at the check input in cycle 3 (absorbed) and in cycle 4 (cfg_err expected, 0 read). |
| Expected | Spec says: "stored parity reloads during the 3-cycle update window" (`spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md:1248`), DEC-012 (`VLSIT_GPIO_HDS.md:2392`), and DEC-017: the 3-cycle window starts in the first cycle of the new value. |
| Root-cause analysis | RTL does: the counter loads `LPARA_UPD_WIN` = 3 (`rtl_v2/m_gpio_pad.sv:55`, `rtl_v2/m_gpio_pad.sv:393`) at the end of the `i_cfg_upd` cycle, and the window also covers that cycle (`rtl_v2/m_gpio_pad.sv:385`), 1 + 3 cycles. Candidates: A (RTL) - the load value must be 2; B (test) - no, C9 follows DEC-012 and DEC-017; C (spec) - the text is consistent. |
| Evidence | waveform of the reproduction command, sampled 2026-12-23 |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Low: a flip of a protected flop in the fourth cycle after an update is absorbed by the reload and not reported. |
| Proposed action | Fix RTL: `LPARA_UPD_WIN` = 2, and add a check of the window length to t_lock_cfgchk; or Update document: 4-cycle window in OP-021, DEC-012, DEC-017, 11.2 and M05. |
| Conclusion | The window is one cycle longer than specified; recommend loading 2. |
| Spec says | 3 cycles, starting with the first cycle of the new value |
| RTL does | 4 cycles (`rtl_v2/m_gpio_pad.sv:385`, `rtl_v2/m_gpio_pad.sv:393`) |
| Test does | flips a protected bit in cycles 3 and 4 of the new value and reads `gpio_sraw.cfg_err` |
| Candidates | A RTL |
| Impact | 2 ns longer blind time per register update |
| Options | Fix RTL / Update document |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | VLSI Technology (user) |
| Date | 2026-12-23 |
| Resolution | `rtl_v2/m_gpio_pad.sv:55`: `LPARA_UPD_WIN` = 2, so the update cycle plus 2 counted cycles give the 3-cycle window; specification unchanged. Fail before: `logs/before_fix/t_lock_cfgchk__CFG-FULL__synthesis__s1.log` and the CFG-SAFE16 log (C9). Pass after: run IDs t_lock_cfgchk__CFG-FULL__synthesis__s1 and t_lock_cfgchk__CFG-SAFE16__synthesis__s1, same test source; full regression 96/96. Commit `7c5d513`. |
| Status | Closed |

### BUG-007 A second key write while the lock is armed: REQ-FUNC-020 and the FSM table disagree

| Field | Value |
|---|---|
| ID | BUG-007 |
| Title | The specification gives two answers for a valid key write to `gpio_lock_key` while FSM lock is already armed |
| Level | module |
| Found by | line coverage (`m_gpio_ctrl.sv:1217` not hit) and the check written for it, C10 of `t_lock_cfgchk`; the reference model had the other reading |
| Testcase | t_lock_cfgchk, CFG-FULL, CFG-SAFE16, CFG-MCU32 |
| Seed | 1 |
| Log | none; the RTL passes C10, which follows REQ-FUNC-020 |
| Reproduction | `python scripts/run_tb.py run --test t_lock_cfgchk --cfg CFG-FULL --branch synthesis --seed 1` |
| Symptom | No failure. Sequence: key write, key write, `gpio_lock_set` = 0x4. The RTL locks pin 2 without `lck_viol`. Test does: C10 expects this result. |
| Expected | Spec says: REQ-FUNC-020 "a write of `gpio_lock_set` directly after the key write shall lock" (`spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md:187`), so the second key write counts. The FSM table says ARMED -> IDLE on "any read or write event of the CSR" (`VLSIT_GPIO_HDS.md:1222`) and M02 says "to IDLE on any read or write event" (`spec/VLSIT_GPIO_HDS/modules/M02_m_gpio_ctrl.md:1084`), so the second key write would disarm. |
| Root-cause analysis | RTL does: a valid key write in state ARMED keeps ARMED (`rtl_v2/m_gpio_ctrl.sv:1217`). Candidates: A (RTL) - no, it meets the requirement; B (test) - the model disarmed and was corrected to REQ-FUNC-020 (`verification_v2/tb/tb_model.svh`); C (spec) - the FSM table omits the exception for the key write. |
| Evidence | log lines C10 of `logs/t_lock_cfgchk__CFG-FULL__synthesis__s1.log` |
| Classification | Specification ambiguity |
| Confidence | FACT |
| Severity | Low: software that writes the key once is not affected. |
| Proposed action | Update document: add "except a valid key write, which keeps ARMED" to the FSM table and diagram text of 10.1 and to M02. Or Fix RTL: disarm on the second key write, change REQ-FUNC-020, C10 and the model. |
| Conclusion | The RTL follows the requirement; the FSM table needs the exception. |
| Spec says | REQ-FUNC-020: locks; FSM table: disarms |
| RTL does | stays armed (`rtl_v2/m_gpio_ctrl.sv:1217`) |
| Test does | expects the lock (REQ-FUNC-020) |
| Candidates | C spec |
| Impact | none on the documented software sequence |
| Options | Update document / Fix RTL |
| Recommendation | Update document |
| Engineer Confirmation | Update document |
| Engineer | VLSI Technology (user) |
| Date | 2026-12-23 |
| Resolution | `spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md` 2.0-draft1, update of 2026-12-23: the FSM lock tables and figure of 10.1 and M02 state the exception for a valid key write, new DEC-027. RTL unchanged. t_lock_cfgchk C10 passes. |
| Status | Closed |

### BUG-008 A wake clear written before the previous one is acknowledged is ignored, and the specification does not say so

| Field | Value |
|---|---|
| ID | BUG-008 |
| Title | The effect of a second write of `gpio_wake_clr` while a clear is in flight is not specified; the RTL ignores it without a status or an error |
| Level | module |
| Found by | an RTL mutant (request sent without waiting for the acknowledge) that no test detected, then C7 of `t_clk_ratio` |
| Testcase | t_clk_ratio, CFG-FULL, CFG-SAFE16 |
| Seed | 1; the same result at all seven clock pairs |
| Log | `verification_v2/logs/t_clk_ratio__CFG-FULL__synthesis__s1.log`, check C7 (before the decision: lines "INFO APB ... a clear written while one is in flight is ignored") |
| Reproduction | `python scripts/run_tb.py run --test t_clk_ratio --cfg CFG-FULL --branch synthesis --seed 1` |
| Symptom | No failure. Sequence: all wake status bits set, write 0x1, then at once 0x2 to `gpio_wake_clr`. Pin 0 is cleared, pin 1 keeps its status until the write is repeated. |
| Expected | Spec says: 11.2.9 tells the software to wait for `gpio_wake_sts` to clear after each clear write (`spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md:1905`), but step M506 of the same sequence has no poll; CDC-004 (`VLSIT_GPIO_HDS.md:930`) requires a stable mask until the acknowledge; M02 says "the next request waits for the acknowledge toggle" (`spec/VLSIT_GPIO_HDS/modules/M02_m_gpio_ctrl.md:67`), which can be read as ignored or as kept until then. |
| Root-cause analysis | RTL does: a write event with a request in flight changes nothing (`rtl_v2/m_gpio_ctrl.sv:1744`). Candidates: A (RTL) - only if the second write shall be kept; B (test) - no; C (spec) - the result is not stated. |
| Evidence | log lines above; after the decision C7 and C8 of `t_clk_ratio` |
| Classification | Specification ambiguity |
| Confidence | FACT |
| Severity | Low: software that follows 11.2.9 is not affected. Software that clears pins one after the other leaves a status bit set and `o_int_wake` high; with a 32.768 kHz clock the window is several times 30 us. |
| Proposed action | Update document: state that a write before the acknowledge is ignored, in the register description, 11.2.9 and M02, and add the poll to step M506. Or Fix RTL: keep the bits of the second write and send them after the acknowledge (one more mask register, PARA_PIN_NUM flops). |
| Conclusion | The RTL is consistent with CDC-004 and with the software rule; the specification should state the result. |
| Spec says | wait after each clear write; result of not waiting not stated |
| RTL does | ignores the second write |
| Test does | at the time of the report: requires the first clear and a repeated second clear to work, prints what the second write did; since DEC-028: C7 requires that the second write is ignored, C8 that a clear at the specified distance works |
| Candidates | C spec |
| Impact | a wake status bit that software believes to be cleared |
| Options | Update document / Fix RTL |
| Recommendation | Update document |
| Engineer Confirmation | Update document |
| Engineer | VLSI Technology (user) |
| Date | 2026-12-25 |
| Resolution | `spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md` 2.0-draft1, update of 2026-12-25: REQ-FUNC-013, CDC-004, 11.2.9 (limitation, M502, M506), 11.3, TEST-008, new DEC-028; M01 and M02; description of `gpio_wake_clr.clr` in `VLSIT_GPIO_CSR.xlsx`. RTL logic unchanged; `rtl_v2/csr` generated again, its SystemVerilog differs only in the date of the header. t_clk_ratio C7 and C8 check the text; two RTL mutants (request sent without waiting, late acknowledge) are detected. |
| Status | Closed |

### BUG-009 After an APB reset during a wake clear, early new clears can change the clear mask while the AON side uses it

| Field | Value |
|---|---|
| ID | BUG-009 |
| Title | After an APB reset during a wake clear, early new clears can change the clear mask while the AON side uses it |
| Level | module |
| Found by | formal property `as_wcl_mask` (WCL-007) of `verification_v2/formal/`, plan revision 2, 2026-12-25 |
| Testcase | formal run WAKE_S3 (`PARA_SYNC_STAGES` = 3); the same property was proven for `PARA_SYNC_STAGES` = 2 in run WAKE_S2. Simulation of the fix: `t_reset_events` C8, C9 |
| Seed | Not applicable (formal) |
| Log | build folder of the run, not kept in the repository; the reproduction command creates it again |
| Reproduction | on the RTL of commit `46a1e23`: `python scripts/run_formal.py --build-dir NEW_FOLDER --only WAKE_S3 prove`, property `as_wcl_mask` of plan revision 2; the wrapper of revision 3 needs the ports of the fix |
| Symptom | 1. A clear is in progress. 2. An APB reset alone returns the request toggle to 0; the AON side sees this as another request and toggles its acknowledge. 3. Software writes `gpio_wake_clr` again before these changes have settled. The late acknowledge changes are taken as answers to new requests, so the next writes are accepted at once: four more clears are accepted while the first is still on its way, and the mask changes from 0x3 to 0x0. The AON side acts on a request while the mask is no longer the mask of that request. |
| Expected | Spec says: CDC-004 (`spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md:930`): "Bundled data held stable until the synchronized acknowledge toggle returns". No exception for the time after a reset is stated; 7.2 makes the two resets independent. |
| Root-cause analysis | RTL does: a request is accepted when `reg_req_tgl == w_ack_s` (`rtl_v2/m_gpio_ctrl.sv:1744`). After an APB reset alone the two toggles can be equal while a request or an acknowledge change is still inside the synchronizers, so the comparison does not mean "idle". Candidates: A (RTL) yes; B (property) no, the property follows CDC-004; C (spec) partly, SR-001: the text gives no wait time after a reset. |
| Evidence | counterexample of the ABC engine, reproduced with a second engine (yosys-smtbmc, bitwuzla) at the same shortest length |
| Classification | RTL defect |
| Confidence | FACT for the mask change; INFERENCE for the effect on the status bits (not simulated) |
| Severity | Medium: needs an APB reset alone during a clear and several clear writes within `PARA_SYNC_STAGES` + 2 AON plus `PARA_SYNC_STAGES` + 2 APB cycles after it. An AON reset alone during a clear was not separately examined. The mask bits are then sampled while they change, so a wake status that software did not clear may be lost, or a clear may be lost, without a flag. |
| Proposed action | Fix RTL: after an APB reset, block new clears until the handshake has settled, and check the AON reset alone in the same way. Or Update document: require the software to wait the time of DEC-028 after a reset of either domain before the first `gpio_wake_clr` write; this also answers SR-001. |
| Conclusion | Fixed in the RTL. The effect on the status bits was not simulated; the simulation shows the early acceptance of a clear, the formal run the unstable mask. |
| Spec says | mask stable until the acknowledge |
| RTL does | can accept a new mask early after an APB reset alone |
| Test does | checks at the acknowledge that the mask is the mask of the previous AON cycle |
| Candidates | A RTL, C spec |
| Impact | lost wake status or lost clear after an APB reset alone |
| Options | Fix RTL / Update document |
| Recommendation | Fix RTL if the APB domain is reset alone in the product; otherwise Update document |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-26 |
| Resolution | Clear ready flag (DEC-029). `m_gpio_aon.sv`: 3-flop flag `reg_rdy_dly`, cleared by a reset of either domain. `m_gpio_top.sv`: reset synchronizer `u_rst_sync_hs` in CLK-AON. `m_gpio_ctrl.sv`: a clear is accepted only while the synchronized flag is 1. Before: `t_reset_events` C8 fails on the RTL of commit `46a1e23` in CFG-FULL and CFG-SAFE16, synthesis and metastable branch, and `as_wcl_mask` fails for 3 stages. After: C8 and C9 pass in every run, regression 270 of 270, formal 64 of 64 as expected. Open: no CDC or RDC tool was run on the new reset path; the AND of the two resets in the top is one more HIE-02 finding of the rule checker |
| Status | Closed |

### BUG-010 An APB reset can change the wake clear mask next to the AON edge that uses it

| Field | Value |
|---|---|
| ID | BUG-010 |
| Title | An APB reset can change the wake clear mask next to the AON edge that uses it |
| Level | module |
| Found by | clock and reset crossing review, finding X-01 of `review/GPIO_v2_cdc_rdc_review_2026-12-26.md` |
| Testcase | simulation of `m_gpio_ctrl` with `m_gpio_aon`; formal WCL-006 and WCL-008 |
| Seed | Not applicable |
| Log | session folder of the review, not kept in the repository |
| Reproduction | four pending wake bits, clear in progress, APB reset 1 ps before and 1 ps after the AON edge that applies the clear |
| Symptom | Reset 1 ps before the edge: status `1111`, `o_int_wake` 1. Reset 1 ps after it: status `0000`, `o_int_wake` 0. The flop inputs change inside the setup and hold window. |
| Expected | Spec says: CDC-004: the mask is stable when the AON side uses it |
| Root-cause analysis | the mask flops are cleared asynchronously by RST-APB and went through logic into the wake status and `o_int_wake` flops of CLK-AON (`m_gpio_aon.sv:278` of commit `3c0f6ee`) |
| Evidence | simulation and netlist trace |
| Classification | RTL defect |
| Confidence | FACT for the change at the edge; metastability itself is not simulated |
| Severity | Medium: needs an APB reset alone next to one AON edge |
| Proposed action | Fix RTL: synchronize the mask bits, clear one AON cycle later |
| Conclusion | Fixed in the RTL. |
| Spec says | stable mask |
| RTL does | uses the mask flops of CLK-APB directly |
| Test does | moves the reset around the edge |
| Candidates | A RTL |
| Impact | metastable wake status or `o_int_wake` |
| Options | Fix RTL / Ignore (waive) |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-26 |
| Resolution | `m_gpio_aon.sv`: one synchronizer per mask bit, clear pulse one AON cycle later, clear ready flag of 4 flops (DEC-030). After: both reset positions give status `0000`, `o_int_wake` 0. After, on the working tree of 2026-12-26: regression 270 of 270, formal 68 of 68 as expected, crossing trace of the seven configurations without this path. The bounds of DEC-028 and DEC-029 grew by one AON cycle. |
| Status | Closed |

### BUG-011 The loopback check samples asynchronous pad values without a synchronizer

| Field | Value |
|---|---|
| ID | BUG-011 |
| Title | The loopback check samples asynchronous pad values without a synchronizer |
| Level | module |
| Found by | clock and reset crossing review, finding X-02 of `review/GPIO_v2_cdc_rdc_review_2026-12-26.md` |
| Testcase | crossing trace of the netlist; regression for the function |
| Seed | Not applicable |
| Log | session folder of the review, not kept in the repository |
| Reproduction | netlist trace of a configuration with `PARA_OCHK_EN` = 1 and `PARA_SAFE_EN` = 1 or `PARA_ALT_NUM` > 0 |
| Symptom | `i_safe_req` and the alternate function inputs reach the CLK-APB flops of the loopback check without a synchronizer. No wrong report was reproduced. |
| Expected | Spec says: 7.2 requires a synchronizer for every asynchronous input that a flop samples; it calls only the pad path "not a crossing" |
| Root-cause analysis | the check sampled `o_pad_out` and `o_pad_oe`, which are combinational from these inputs (`m_gpio_pad.sv:294` of commit `3c0f6ee`) |
| Evidence | netlist trace |
| Classification | RTL defect |
| Confidence | FACT for the structure; INFERENCE for the effect |
| Severity | Medium: possible metastability in a safety check |
| Proposed action | Fix RTL: build the compared value from CLK-APB flops |
| Conclusion | Fixed in the RTL. The effect was never reproduced in simulation. |
| Spec says | synchronized inputs |
| RTL does | samples the pads |
| Test does | checks the function only |
| Candidates | A RTL |
| Impact | false or missed loopback report |
| Options | Fix RTL / Ignore (waive) |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-26 |
| Resolution | `m_gpio_pad.sv`: the check uses `w_drv_out` and `w_drv_oe`, built with the synchronized safe request; the pads are unchanged (DEC-030). After, on the working tree of 2026-12-26: regression 270 of 270, formal 68 of 68 as expected, crossing trace of the seven configurations without this path. |
| Status | Closed |

### BUG-012 The levels to CLK-APB pass a multiplexer in front of the synchronizers

| Field | Value |
|---|---|
| ID | BUG-012 |
| Title | The levels to CLK-APB pass a multiplexer in front of the synchronizers |
| Level | module |
| Found by | clock and reset crossing review, finding X-03 of `review/GPIO_v2_cdc_rdc_review_2026-12-26.md` |
| Testcase | crossing trace of the netlist; regression for the function |
| Seed | Not applicable |
| Log | session folder of the review, not kept in the repository |
| Reproduction | netlist trace of a configuration with `PARA_DBNC_EN` = 1 |
| Symptom | `o_lvl_aon` came from a multiplexer of the debounced and the filtered level. No wrong event was reproduced. |
| Expected | Spec says: CDC-003: independent single-bit levels |
| Root-cause analysis | the enable selected the source behind the flops (`m_gpio_aon.sv:235` of commit `3c0f6ee`) |
| Evidence | netlist trace |
| Classification | RTL defect |
| Confidence | FACT for the structure; INFERENCE for the effect |
| Severity | Low: a glitch needs a change of the debounce enable or an unfavorable multiplexer |
| Proposed action | Fix RTL: drive the output from a flop |
| Conclusion | Fixed in the RTL. The effect was never reproduced in simulation. |
| Spec says | single-bit levels |
| RTL does | multiplexer in front of the synchronizer |
| Test does | checks the function only |
| Candidates | A RTL |
| Impact | possible false pin edge |
| Options | Fix RTL / Ignore (waive) |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-26 |
| Resolution | `m_gpio_aon.sv`: the accepted-level flop drives the output; with debounce off it loads the next filtered level, so the latency is unchanged (DEC-030). After, on the working tree of 2026-12-26: regression 270 of 270, formal 68 of 68 as expected, crossing trace of the seven configurations without this path. |
| Status | Closed |

### BUG-013 An AON reset alone gives a false rising event on a high pin with debounce on

| Field | Value |
|---|---|
| ID | BUG-013 |
| Title | An AON reset alone gives a false rising event on a high pin with debounce on |
| Level | module |
| Found by | analysis during the fix of BUG-012, 2026-12-26 |
| Testcase | `t_reset_events` C10 (added with the fix) |
| Seed | Not applicable |
| Log | session folder of the review, not kept in the repository |
| Reproduction | debounce on (presc 3, len 2), pad constant 1; assert and release `i_rst_n_aon` alone, both-edge detection on |
| Symptom | One rising event although the pad never changed. The top-level run also showed a false wake status and `o_int_wake`. |
| Expected | Spec says: 7.2 and 7.3 (REQ-RESET-002): an AON reset alone creates no event; pin events are detected only after the valid flag |
| Root-cause analysis | the debounced level restarts at 0 and the valid flag `reg_vld` follows the filtered level only, so the flag is set before the debounce time is over; the later 0 to 1 change looks like a pin edge. The wake detector uses the same flag; C10 shows the false wake-up at the top level. (`m_gpio_aon.sv:134`, `m_gpio_aon.sv:209` of commit `3c0f6ee`) |
| Evidence | simulation with ideal timing |
| Classification | RTL defect |
| Confidence | FACT: also reproduced at the top level by C10 on the old RTL in the synthesis, metastable and netlist branches |
| Severity | Medium: happens in every such reset, no special timing needed |
| Proposed action | Fix RTL, for example load the debounced level from the filtered level until the valid flag is set |
| Conclusion | Fixed in the RTL. The behavior was the same before and after the fixes of BUG-010 to BUG-012. |
| Spec says | no event from an AON reset alone |
| RTL does | sets the valid flag before the debounced level is valid |
| Test does | C2 does not turn debounce on |
| Candidates | A RTL |
| Impact | false interrupt, event, count or DMA request after an AON reset alone |
| Options | Fix RTL / Update document / Ignore (waive) |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-27 |
| Resolution | `m_gpio_aon.sv`: the debounced level tracks the filtered level until the level path is initialized, and the valid flag rises 2 AON cycles after the levels hold the pad values (DEC-031). Before: C10 fails on the old RTL (raw 0xff, false `gpio_wake_sts` and `o_int_wake`). After, on 2026-12-27: regression 270 of 270, formal 80 of 80 as expected. |
| Status | Closed |

### BUG-014 An AON reset alone can give a false event when the valid flag and the level arrive in different APB cycles

| Field | Value |
|---|---|
| ID | BUG-014 |
| Title | An AON reset alone can give a false event when the valid flag and the level arrive in different APB cycles |
| Level | module |
| Found by | analysis during the fix of BUG-012, 2026-12-26 |
| Testcase | `t_reset_events` C11 (added with the fix; effective in the metastable branch); formal VLD-001 |
| Seed | Not applicable |
| Log | session folder of the review, not kept in the repository |
| Reproduction | debounce off, pad constant 1; `i_rst_n_aon` asserted alone next to an APB edge, valid flag delayed by 100 ps against the level |
| Symptom | One false falling event. The formal check with synchronizers that may be one cycle late also finds a false rising event at the release. |
| Expected | Spec says: 7.2 and 7.3 (REQ-RESET-002): an AON reset alone creates no event; pin events are detected only after the valid flag |
| Root-cause analysis | level and valid flag change at the same time and cross through separate synchronizers, so one can arrive a cycle before the other; the event detector then sees the reset level as valid (`m_gpio_aon.sv:130`, `m_gpio_ctrl.sv:1439` of commit `3c0f6ee`) |
| Evidence | simulation (falling event), formal counterexample (falling and rising event); 40 seeds of `t_reset_events` in the metastable branch did not show it |
| Classification | RTL defect |
| Confidence | FACT: also reproduced at the top level by C11 on the old RTL in the metastable branch |
| Severity | Medium: random, needs a skew of one APB cycle |
| Proposed action | Fix RTL: set the valid flag later than the level and ignore edges around its change |
| Conclusion | Fixed in the RTL. The behavior was the same before and after the fixes of BUG-010 to BUG-012. |
| Spec says | no event from an AON reset alone |
| RTL does | lets the level change in the same cycle as its valid flag |
| Test does | C2 did not hit the skew in 40 seeds |
| Candidates | A RTL |
| Impact | false interrupt, event, count or DMA request after an AON reset alone |
| Options | Fix RTL / Update document / Ignore (waive) |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-27 |
| Resolution | `m_gpio_rst_lvl.sv` (new) delays the reset of the level path, so the valid flag falls before the levels and rises after them (DEC-031). Before: C11 fails on the old RTL in the metastable branch, and the old RTL fails the new properties. After, on 2026-12-27: regression 270 of 270, formal 80 of 80 as expected. |
| Status | Closed |

---

### BUG-015 A fault of the safe-state event is not detected at the safety levels

| Field | Value |
|---|---|
| ID | BUG-015 |
| Title | A fault of the safe-state event is not detected at the safety levels |
| Level | top |
| Found by | fault injection campaign on the gate netlist of the safety levels, 2026-12-28 |
| Testcase | `t_sfty_fault` fault 13 (added with the fix) |
| Seed | 1 and 2 |
| Log | `verification_v2/logs/fault_injection.csv` |
| Reproduction | `PARA_ASIL_TARGET` = 1 or 2; event flop in `u_pad` stuck or flipped |
| Symptom | the system interrupt of the safe state is lost or false, no alarm |
| Expected | Spec says: REQ-FUNC-027: a difference of the register-clock logic raises the alarm `dcls_apb` |
| Root-cause analysis | the event pulse was made once in `u_pad` and given to both lockstep copies, so both copies saw the same wrong value (`m_gpio_pad.sv:202`, `m_gpio_top.sv:772` of commit `64cc5ae`) |
| Evidence | undetected faults with the first wrong output `o_int_sys` |
| Classification | RTL defect |
| Confidence | FACT: named fault sites of the netlist, reproduced again after the fix |
| Severity | Medium: `PARA_ASIL_TARGET` 1 and 2 only, needs a random hardware fault; level 0 has no such check |
| Proposed action | Fix RTL |
| Conclusion | Fixed in the RTL and confirmed on 2026-12-28: regression 548 of 548 runs, 29 of 29 planted faults detected, fault injection repeated on the new netlist without this gap (`dv_spec.md` 6.5). |
| Spec says | REQ-FUNC-027: a difference of the register-clock logic raises the alarm `dcls_apb` |
| RTL does | see root-cause analysis |
| Test does | the directed tests before 2026-12-28 did not force this place |
| Candidates | A RTL |
| Impact | lost or false safe-state interrupt (SG-04) |
| Options | Fix RTL / Update document / Ignore (waive) |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-28 |
| Resolution | The edge detector is in `m_gpio_ctrl.sv`, so each copy makes the event (DEC-042). |
| Status | Closed |

---

### BUG-016 A stuck reset of a lockstep copy switches the checks of its domain off without an alarm

| Field | Value |
|---|---|
| ID | BUG-016 |
| Title | A stuck reset of a lockstep copy switches the checks of its domain off without an alarm |
| Level | top |
| Found by | fault injection campaign on the gate netlist of the safety levels, 2026-12-28 |
| Testcase | `t_sfty_fault` faults 10 to 12 (added with the fix) |
| Seed | 1 and 2 |
| Log | `verification_v2/logs/fault_injection.csv` |
| Reproduction | `PARA_ASIL_TARGET` = 1 or 2; reset synchronizer of a copy held at 0 |
| Symptom | no alarm; only `gpio_sfty_sts.run_apb` or `run_aon` reads 0 |
| Expected | Spec says: REQ-FUNC-029: a difference of the two resets of a domain raises `rst_apb` or `rst_aon` |
| Root-cause analysis | the compare, the reset compare and the alarm flops all had the reset that is stuck (`m_gpio_dcls.sv:188` of commit `64cc5ae`) |
| Evidence | coverage of the reset synchronizers of the copies 53.3 percent for permanent faults |
| Classification | RTL defect |
| Confidence | FACT: named fault sites of the netlist, reproduced again after the fix |
| Severity | Medium: `PARA_ASIL_TARGET` 1 and 2 only, needs a random hardware fault; level 0 has no such check |
| Proposed action | Fix RTL |
| Conclusion | Fixed in the RTL and confirmed on 2026-12-28: regression 548 of 548 runs, 29 of 29 planted faults detected, fault injection repeated on the new netlist without this gap (`dv_spec.md` 6.5). |
| Spec says | REQ-FUNC-029: a difference of the two resets of a domain raises `rst_apb` or `rst_aon` |
| RTL does | see root-cause analysis |
| Test does | the directed tests before 2026-12-28 did not force this place |
| Candidates | A RTL |
| Impact | a second fault in the main logic stays without an alarm (latent fault, all goals) |
| Options | Fix RTL / Update document / Ignore (waive) |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-28 |
| Resolution | A watchdog with the main reset in `m_gpio_dcls.sv` drives the alarm wires and the safe level past the alarm flops (DEC-043). Before: `t_sfty_fault` fails with 15 errors on the RTL of commit `64cc5ae` at both levels. After: it passes in the four safety configurations; SFD-004 is proven for 2 and 3 flops; coverage 100 percent (14 of 14 per level). |
| Status | Closed |

---

### BUG-017 A fault of the loopback error event is not detected at the safety levels

| Field | Value |
|---|---|
| ID | BUG-017 |
| Title | A fault of the loopback error event is not detected at the safety levels |
| Level | top |
| Found by | fault injection campaign on the gate netlist of the safety levels, 2026-12-28 |
| Testcase | none: the place is a net that the simulator cannot force; netlist fault injection |
| Seed | 1 and 2 |
| Log | `verification_v2/logs/fault_injection.csv` |
| Reproduction | `PARA_ASIL_TARGET` = 1 or 2; gate of the OR of all loopback errors stuck at 1 |
| Symptom | false loopback interrupt at `o_int_sys`, no alarm |
| Expected | Spec says: REQ-FUNC-027: a difference of the register-clock logic raises the alarm `dcls_apb` |
| Root-cause analysis | the OR of the pin errors was made once in `u_pad` and given to both lockstep copies (`m_gpio_pad.sv:425` of commit `64cc5ae`) |
| Evidence | undetected stuck-at-1 fault with the first wrong output `o_int_sys`, found again after the fix of BUG-015 |
| Classification | RTL defect |
| Confidence | FACT: named fault sites of the netlist, reproduced again after the fix |
| Severity | Medium: `PARA_ASIL_TARGET` 1 and 2 only, needs a random hardware fault; level 0 has no such check |
| Proposed action | Fix RTL |
| Conclusion | Fixed in the RTL and confirmed on 2026-12-28: regression 548 of 548 runs, 29 of 29 planted faults detected, fault injection repeated on the new netlist without this gap (`dv_spec.md` 6.5). |
| Spec says | REQ-FUNC-027: a difference of the register-clock logic raises the alarm `dcls_apb` |
| RTL does | see root-cause analysis |
| Test does | the directed tests before 2026-12-28 did not force this place |
| Candidates | A RTL |
| Impact | false loopback interrupt (SG-04) |
| Options | Fix RTL / Update document / Ignore (waive) |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-28 |
| Resolution | The OR is in `m_gpio_core.sv`, so each copy makes it (DEC-042). |
| Status | Closed |

---

### BUG-018 The loopback test injection is too deep for the frequency target at 32 pins

| Field | Value |
|---|---|
| ID | BUG-018 |
| Title | The loopback test injection is too deep for the frequency target at 32 pins |
| Level | top |
| Found by | measurement of the combinational depth, yosys generic gates, 2026-12-28 |
| Testcase | none: a timing estimate, the function is correct |
| Seed | not applicable |
| Log | synthesis log of the working session, not in the repository |
| Reproduction | synthesis to generic gates with `PARA_ASIL_TARGET` = 2 and `PARA_PIN_NUM` = 32, then the longest topological path |
| Symptom | 47 levels from an alarm flop (`reg_apb_p`) to a mismatch counter of the last pin (`reg_ochk_cnt`); 46 levels before BUG-015 to BUG-017 were fixed |
| Expected | Spec says: section 13.1 FREQ-001: at most 30 levels on CLK-APB at 500 MHz |
| Root-cause analysis | `m_gpio_pad.sv:425` before the fix: the lowest watched pin under check is found with `w_cand & (~w_cand + 1)`. The `+ 1` is a carry chain over all pins, and it stands behind the safe level and the pad enable in the same cycle |
| Evidence | path list of the synthesis log: levels 13 to 44 are the carry chain. At 8 pins the longest path of the IP is 25 levels, so the measurements at the default pin count did not show it |
| Classification | RTL defect |
| Confidence | FACT for the level count of the generic netlist; INFERENCE for the timing, because no target library and no STA were used |
| Severity | Medium: levels 1 and 2 with many pins only; a synthesis tool with timing constraints can restructure the chain |
| Proposed action | Fix RTL |
| Conclusion | Fixed in the RTL and confirmed on 2026-12-29: the longest path of the whole IP is 30 levels (level 2, 32 pins, same synthesis script), exactly the limit, with no margin, and it is still the path of this report. The new pad module is formally equivalent to the previous one at 1, 2, 7 and 32 pins (level 2). Regression 548 of 548 runs, 29 of 29 planted faults detected, 32 of 32 formal results of the safety logic as expected, and the fault detection of the pad logic is unchanged (`dv_spec.md` 6.5). Level 1 at 32 pins was not measured. |
| Spec says | section 13.1 FREQ-001: at most 30 levels |
| RTL does | see root-cause analysis |
| Test does | no functional test can show it |
| Candidates | A RTL |
| Impact | 500 MHz can be missed at 32 pins with a safety level; the function is not affected |
| Options | Fix RTL: select the lowest group of 4 pins and then the lowest pin in it, same function / Ignore (waive): rely on the timing optimization of synthesis |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-28 |
| Resolution | `m_gpio_pad.sv` selects the lowest pin in two stages, first the lowest group of 4 pins with a candidate, then the lowest pin in this group; no carry chain (DEC-044). |
| Status | Closed |

---

### BUG-019 A request that changes next to a release or latch write gives a false alarm at ASIL D

| Field | Value |
|---|---|
| ID | BUG-019 |
| Title | A request that changes next to a release or latch write gives a false alarm at ASIL D |
| Level | top |
| Found by | clock and reset crossing review with the safety level on, `review/GPIO_v2_cdc_rdc_review_2026-12-29.md`, 2026-12-29 (X-06) |
| Testcase | temporary probe of the review, not in the repository; CFG-ASILD, both branches |
| Seed | 1 (synthesis), 1 to 3 (metastable) |
| Log | summary in `review/GPIO_v2_cdc_rdc_review_2026-12-29.md` section 4 |
| Reproduction | `PARA_ASIL_TARGET` = 2, latch on, hold set and request 0: write `gpio_safe_rel.rel` = 1 and raise `i_safe_req` for 3 APB cycles at the start of the write |
| Symptom | `o_safety_alarm_p` = 1 with `gpio_sfty_sts` bit 8, hold flags 1 and 0. A clear alone does not end it; a release write and then a clear does |
| Expected | Spec says: section 5.4: without a fault no alarm is raised, whatever the phase of the clocks and resets |
| Root-cause analysis | (RTL before the fix) `m_gpio_pad.sv:201-210` uses the latch bit and release write of the main logic, `m_gpio_pad.sv:256-266` those of the copy 2 cycles later, both with the live synchronized requests. A request that changes in between is taken by one hold flag only. The 2 cycles also use up half of the 4-cycle filter, so an accepted release followed by a new request can reach the limit without a lasting difference |
| Evidence | false alarms at ASIL D, synthesis branch: 8 of 48 for a release while the request falls, 4 of 40 for the release after the request was read as 0, 8 of 48 for the latch bit; metastable branch: 24 of 144, 3 of 120 and 25 of 144; 0 at ASIL B in all cases |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Medium: false alarm and safe state without a fault; level 2 only; the pins stay safe |
| Proposed action | Fix RTL |
| Conclusion | Confirmed in simulation; fixed on 2026-12-29 |
| Spec says | REQ-FUNC-024 (release rule) and the rule under Expected |
| RTL does | see root-cause analysis |
| Test does | `t_sfty_quiet` pulses the request and writes the release at random times and did not hit the case |
| Candidates | A RTL |
| Impact | an availability problem: an inverter or motor can stop without a fault, and software must write the release again |
| Options | Fix RTL: both paths use the settings of the same cycle, set the hold when either request rises and release it only when both are 0, about 4 flops / Update document: a release write is repeated when the alarm bit 8 appears |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-29 |
| Resolution | `m_gpio_pad.sv`, level 2: the first safe path gets the latch setting and the release write 2 cycles late like the second one, a rising edge of either request sets both hold flags, and both requests must be 0 for a release (DEC-045). `t_sfty_race` (TC-29) at CFG-ASILD, seed 1: fails before the fix (synthesis: C1 8 times, C2 4, C3 8; metastable: C1 7, C3 9) and passes after it in both branches. SFP-006 is proven on the new RTL and fails on the old one. Full regression 2026-12-29 to 2026-12-30: 560 of 560 runs pass, 290 of them with a safety level and 22 on the gate netlist. |
| Status | Closed |

---

### BUG-020 A clear or test injection of an always-on detector can be lost after an APB reset

| Field | Value |
|---|---|
| ID | BUG-020 |
| Title | A clear or test injection of an always-on detector can be lost after an APB reset |
| Level | top |
| Found by | clock and reset crossing review with the safety level on, `review/GPIO_v2_cdc_rdc_review_2026-12-29.md`, 2026-12-29 (X-07) |
| Testcase | temporary probe of the review, not in the repository; CFG-ASILB and CFG-ASILD |
| Seed | 1 |
| Log | summary in `review/GPIO_v2_cdc_rdc_review_2026-12-29.md` section 4 |
| Reproduction | write `gpio_sfty_clr`, reset CLK-APB alone a few CLK-AON cycles later, wait for `gpio_sfty_sts.busy` = 0, write `gpio_sfty_clr` again |
| Symptom | no clear pulse in CLK-AON for the second write |
| Expected | Spec says: OP-023 and step M1604: `busy` = 0 means that the request is done |
| Root-cause analysis | (RTL before the fix) `m_gpio_alarm.sv:172-192`: the APB reset sets the request and the synchronized acknowledge to 0 while CLK-AON still holds the old request. A new request joins it, so CLK-AON sees no new edge, and the old acknowledge ends it |
| Evidence | lost requests at ASIL D: 4 of 60 at 100 MHz, 7 of 60 at 25 MHz, 1 of 60 at 5 MHz CLK-AON |
| Classification | RTL defect |
| Confidence | FACT for the clear; INFERENCE for the injection, which uses the same circuit |
| Severity | Low: the alarm stays or a detector test must be repeated; both are on the safe side |
| Proposed action | Fix RTL |
| Conclusion | Confirmed in simulation; fixed on 2026-12-29 |
| Spec says | nothing about a request that an APB reset interrupts |
| RTL does | see root-cause analysis |
| Test does | no test resets CLK-APB during a request |
| Candidates | A RTL |
| Impact | software sees an alarm that does not clear, or a detector test that fails without a fault |
| Options | Fix RTL: ready flag of CLK-AON as in DEC-029, `busy` = 1 until it is seen / Update document: wait after an APB reset and repeat a request without effect |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-29 |
| Resolution | `m_gpio_alarm.sv`, `m_gpio_top.sv`, levels 1 and 2: ready flag in CLK-AON; `busy` stays 1 and new requests are ignored until it is back (DEC-046). `t_sfty_race` C6, synthesis branch, seed 1: before the fix 4 of 60 clears were lost at CFG-ASILB and 5 of 60 at CFG-ASILD, after it none. The metastable branch does not show the bug, because its reset model makes the test wait longer. Full regression 2026-12-29 to 2026-12-30: 560 of 560 runs pass, 290 of them with a safety level and 22 on the gate netlist. |
| Status | Closed |

---

### BUG-021 The clear ready flag of the lockstep copy reaches the always-on compare without a synchronizer

| Field | Value |
|---|---|
| ID | BUG-021 |
| Title | The clear ready flag of the lockstep copy reaches the always-on compare without a synchronizer |
| Level | top |
| Found by | clock and reset crossing review with the safety level on, `review/GPIO_v2_cdc_rdc_review_2026-12-29.md`, 2026-12-29 (X-08) |
| Testcase | none: structural finding, simulation cannot show it |
| Seed | not applicable |
| Log | not applicable |
| Reproduction | netlist trace at level 1 or 2 with `PARA_WAKE_EN` = 1: `w_clr_rdy_r` to `reg_filt_cnt` of `u_dcls_aon` |
| Symptom | a flop of CLK-AON has a data input that an APB reset can change at any time |
| Expected | Spec says: section 7.2: signals between the domains use a synchronizer |
| Root-cause analysis | (RTL before the fix) the flag falls without a clock (`m_gpio_aon.sv:349-357`) and goes through logic into the filter counter (`m_gpio_dcls.sv:163`, `m_gpio_dcls.sv:177-187`), which has the reset of CLK-AON only |
| Evidence | netlist trace; the filter counted up to 3 cycles after an APB reset, an alarm needs a fourth cycle |
| Classification | RTL defect |
| Confidence | FACT for the structure; INFERENCE for the effect |
| Severity | Low: possible metastability in front of a 4-cycle filter, no false alarm seen |
| Proposed action | Fix RTL |
| Conclusion | Confirmed in the netlist; fixed on 2026-12-29 |
| Spec says | the path is not listed in 7.2 |
| RTL does | see root-cause analysis |
| Test does | no functional test can show it |
| Candidates | A RTL |
| Impact | a CDC or RDC tool will report the path; a false alarm is not expected |
| Options | Fix RTL: two flops for this bit of the copy and two for the main logic, about 4 flops / Ignore (waive): the filter hides the effect |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-29 |
| Resolution | `m_gpio_dcls.sv`, `m_gpio_top.sv`, levels 1 and 2: the filtered output of the copy passes a synchronizer, and the main side has one flop more than it (DEC-047, CDC-015). In simulation the filter count after a reset of either domain is at most 2 (3 before the fix). A stuck ready flag of the main logic or of the copy still raises the alarm, 1 to 2 CLK-AON cycles later than before. Full regression 2026-12-29 to 2026-12-30: 560 of 560 runs pass, 290 of them with a safety level and 22 on the gate netlist. |
| Status | Closed |

---

### BUG-022 The safe control has no check at ASIL B

| Field | Value |
|---|---|
| ID | BUG-022 |
| Title | The safe control has no check at ASIL B |
| Level | top |
| Found by | fault injection on the gate netlist, `scripts/run_fi.py`, 2026-12-30 |
| Testcase | `t_sfty_safe_ctl` (TC-30), written after the finding |
| Seed | 1 (synthesis), 1 to 3 (metastable) |
| Log | `logs/fault_injection_summary.csv` (block PADL, part safe) and the logs of `t_sfty_safe_ctl` |
| Reproduction | `PARA_ASIL_TARGET` = 1, latch on: flip one flop of the request synchronizer, flip the hold flag, or hold the request synchronizer at 0 during a request |
| Symptom | the pads go to the safe level without a request, or a latched safe level is lost, and `o_safety_alarm_p` stays 0 |
| Expected | Spec says: nothing for this case. REQ-FUNC-034 asked for a second safe control at level 2 only. Safety goal SG-02 of the safety analysis needs a report when the safe state is lost |
| Root-cause analysis | (RTL before the fix) at level 1 there is one request synchronizer, one edge detect and one hold flag (`m_gpio_pad.sv:190-215`). The pad monitor takes the same hold flag for its expected value, so it agrees with a wrong one |
| Evidence | fault injection on CFG-ASILB: all 24 faults of the safe control with a wrong output raised no alarm (18 stuck-at faults, 6 flips). `t_sfty_safe_ctl` on the old RTL: C1 to C4 fail 2 times each and C5 once |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Medium: a second fault is not needed, but the logic is small and only the latched safe state is affected; level 1 only |
| Proposed action | Fix RTL |
| Conclusion | Confirmed in simulation; fixed on 2026-12-31 |
| Spec says | the second safe control was specified for level 2 only; no section named the missing check at level 1 |
| RTL does | see root-cause analysis |
| Test does | `t_sfty_fault` forced faults into the pad paths, not into the safe control of level 1 |
| Candidates | A RTL |
| Impact | a latched safe level can end without a release, or the function stops without a request, and the SoC is not told |
| Options | Fix RTL: second hold flag and voted request at level 1 too / Update document: accept the gap in the safety analysis, or use level 2 |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-31 |
| Resolution | `m_gpio_pad.sv`, blocks `gen_safe` and `gen_safe2`: three request synchronizers with a majority vote and a second hold flag at levels 1 and 2, compared for 4 cycles, reported as detector 8 `safe_dup` (DEC-048). The fixes of BUG-022 to BUG-024 together add 33 flops at ASIL B and 21 at ASIL D (8 pins). `t_sfty_safe_ctl`: CFG-ASILB, CFG-ASILD and CFG-ASILB1; the old RTL fails all 10 runs (CFG-ASILB and CFG-ASILD 4 each, CFG-ASILB1 2), the new RTL passes all 12 runs, CFG-ASILD32 included. In the repeated fault injection 0 of the 27 faults with a wrong output stay without an alarm. SFP-004 to SFP-008 are proven at level 1 (runs SFH_L1 and SFR_L1). Regression 2026-12-30 to 2026-12-31: 572 of 572 runs pass, 302 of them with a safety level and 22 on the gate netlist. |
| Status | Closed |

---

### BUG-023 One upset of a request synchronizer latches the safe state without an alarm at ASIL D

| Field | Value |
|---|---|
| ID | BUG-023 |
| Title | One upset of a request synchronizer latches the safe state without an alarm at ASIL D |
| Level | top |
| Found by | fault injection on the gate netlist, `scripts/run_fi.py`, 2026-12-30 |
| Testcase | `t_sfty_safe_ctl` (TC-30), written after the finding |
| Seed | 1 (synthesis), 1 to 3 (metastable) |
| Log | `logs/fault_injection_summary.csv` (block PADL, parts safe and second) and the logs of `t_sfty_safe_ctl` |
| Reproduction | `PARA_ASIL_TARGET` = 2, latch on, no request: flip one flop of one of the two request synchronizers |
| Symptom | both hold flags are set, the pads stay at the safe level until software releases them, and `o_safety_alarm_p` stays 0 |
| Expected | Spec says: REQ-FUNC-034: the safe control exists twice and a difference is reported; one fault in one of the two must not act on both |
| Root-cause analysis | (RTL before the fix) since DEC-045, the fix of BUG-019, a rising edge of either synchronized request sets both hold flags (`m_gpio_pad.sv:209`). One upset therefore acts on both paths, they agree, and the compare sees a difference of one cycle only |
| Evidence | fault injection on CFG-ASILD: 8 of 12 flips and 4 of 28 stuck-at faults of the safe control with a wrong output raised no alarm. `t_sfty_safe_ctl` on the old RTL: C1 and C2 fail 2 times each |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Medium: the pads are at their safe level and `gpio_safe_sts` shows the hold, but the function stops without a report; level 2 only |
| Proposed action | Fix RTL |
| Conclusion | Confirmed in simulation; fixed on 2026-12-31 |
| Spec says | REQ-FUNC-034 and DEC-045 |
| RTL does | see root-cause analysis |
| Test does | `t_sfty_race` moves real requests; it does not upset a synchronizer |
| Candidates | A RTL |
| Impact | an actuator stops without a request, and the SoC is not told why |
| Options | Fix RTL: third synchronizer and majority vote / Update document: software reads `gpio_safe_sts` at an interval |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-31 |
| Resolution | same change as BUG-022: both hold flags use the majority of three request synchronizers, so one wrong synchronizer changes nothing and is reported when it stays wrong (DEC-048 replaces the rule of DEC-045 about the edge of either request; the 2-cycle delay of the settings stays). `t_sfty_safe_ctl`: CFG-ASILB, CFG-ASILD and CFG-ASILB1; the old RTL fails all 10 runs (CFG-ASILB and CFG-ASILD 4 each, CFG-ASILB1 2), the new RTL passes all 12 runs. In the repeated fault injection none of the faults of the safe control with a wrong output (18 stuck-at, 3 flips) stays without an alarm. SFP-006 and SFP-008 show that the change brings back no false alarm for a request that keeps each level for at least 2 APB cycles. Regression 2026-12-30 to 2026-12-31: 572 of 572 runs pass, 302 of them with a safety level and 22 on the gate netlist. |
| Status | Closed |

---

### BUG-024 An upset of the clear ready flag loses a wake clear without an alarm

| Field | Value |
|---|---|
| ID | BUG-024 |
| Title | An upset of the clear ready flag loses a wake clear without an alarm |
| Level | top |
| Found by | fault injection on the gate netlist, `scripts/run_fi.py`, 2026-12-30 |
| Testcase | `t_sfty_safe_ctl` (TC-30), written after the finding |
| Seed | 1 (synthesis), 1 to 3 (metastable) |
| Log | `logs/fault_injection_summary.csv` (block AONL) and the logs of `t_sfty_safe_ctl` |
| Reproduction | `PARA_ASIL_TARGET` = 1 or 2: flip the last flop of the clear ready flag (`reg_rdy_dly` in `m_gpio_aon`) and write `gpio_wake_clr` while the flag is read as 0 |
| Symptom | the write is ignored, `gpio_wake_sts` keeps the bit, and `o_safety_alarm_p` stays 0 |
| Expected | Spec says: REQ-FUNC-013: a `gpio_wake_clr` write is ignored only while the previous clear is in progress or in the wait time after a reset |
| Root-cause analysis | (RTL before the fix) one flop drives the flag to both synchronizers of CLK-APB (`m_gpio_aon.sv:349-357`), so their agreement does not mask an upset. The always-on compare reports a difference of this output only after 4 cycles in a row, because the flag may fall without a clock |
| Evidence | fault injection on CFG-ASILD: one flip gave two wrong bus reads without an alarm. `t_sfty_safe_ctl` on the old RTL: C6 fails for 24 of 96 combinations of flop and distance at CFG-ASILB and at CFG-ASILD |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Medium: a lost wake clear without a report; software sees the bit still set when it reads the status |
| Proposed action | Fix RTL |
| Conclusion | Confirmed in simulation; fixed on 2026-12-31 |
| Spec says | REQ-FUNC-013, CDC-004 and DEC-029 |
| RTL does | see root-cause analysis |
| Test does | `t_reset_events` and `t_clk_ratio` check the clear without an upset |
| Candidates | A RTL |
| Impact | the wake interrupt stays active until the clear is written again |
| Options | Fix RTL: two flops, one for each synchronizer / Update document: software reads the status back after each clear |
| Recommendation | Fix RTL |
| Engineer Confirmation | Fix RTL |
| Engineer | user (IP owner) |
| Date | 2026-12-31 |
| Resolution | `m_gpio_aon.sv`, block `gen_rdy2`: at a safety level two flops of opposite polarity hold the flag, one for each synchronizer of CLK-APB, and either one keeps the other set (DEC-049; new input `i_d_r` of `m_gpio_sync`). Level 0 is unchanged and was proven equivalent. `t_sfty_safe_ctl` C6: 24 lost clears on the old RTL, 0 on the new one. Regression 2026-12-30 to 2026-12-31: 572 of 572 runs pass, 302 of them with a safety level and 22 on the gate netlist. |
| Status | Closed |

---

## 4. Testbench corrections made during bring-up (not DUT defects)

Each correction was made after checking the specification; none relaxes a requirement of the specification.

| # | Failure seen | Decision | Change |
|---|---|---|---|
| T1 | APB-18 "PSLVERR low unless completing" failed after error responses | Test stricter than the spec: o_apb_pslverr is "Data (valid with o_apb_pready)" (`spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md:856`); IHI 0024D only recommends LOW outside the completing cycle | APB-18 now requires a known 0/1 value every cycle (`verification_v2/tb/gpio_apb_chk.sv:191`) |
| T2 | Transfers without PREADY (bounded wait 32) | BFM race: a caller waking at the exact clock-edge time drove SETUP and ACCESS in one cycle | BFM drives just after an edge (`verification_v2/tb/tb_apb_bfm.svh:37`) |
| T3 | SVA-003 fired at an APB reset | reset asserted in the same time step as a clock edge | reset_dut asserts 0.3 cycle after an edge (`verification_v2/tb/tb_drivers.svh:11`) |
| T4 | Capture pipeline error not seen | test spaced the strobe edges 6 cycles apart, not 4 | strobe phases of 2 cycles; metastable branch accepts the 2 + dly spacing of WF-019 |
| T5 | o_dma_cap_req latency 1 cycle over the limit | measurement counted the edge after the visible change | limit applied to the edge of the rise |
| T6 | gpio_hwcfg_dbnc / cnt = 0 with the option absent | section 8: PARA_DBNC_PINS / PARA_CNT_PINS "no effect when PARA_*_EN = 0"; REQ-PARAM-002 status fields read 0 | expectation follows the option enable |
| T7 | SVA-003 zero hits in CFG-SAFE16 | locked pins 0..1 boot on alternate function 0 (PARA_ALT_BOOT_LO = 0x5), outside SVA-003 | test selects GPIO before locking |
| T8 | First access 4 cycles after reset hung in the metastable branch | the reset-synchronizer model adds 0..2 cycles on release | metastable branch starts 4 + 2 cycles after release; synthesis branch keeps 4 |
| T9 | C9 passed with data only in byte 0 | test too weak to see a byte-lane write | C9 writes data in every byte (this exposed BUG-001) |
| T10 | Event-output checks on pin 0 with gpio_evt_en of another pin | test programming error | gpio_evt_en written for pin 0 |
| T11 | t_reg_apb_access C9 read 0xC0A5 in CFG-SAFE16 after the DEC-022 update | test error: `gpio_out` holds the boot value 0xC000 before the partial write | expectation keeps the unwritten bytes of `PARA_OUT_BOOT` (`verification_v2/tests/t_reg_apb_access.svh:156`) |
| T12 | The first version of t_lock_cfgchk C9 passed on the RTL with BUG-006 | test error: the BFM adds 0 to 2 random idle cycles after a write, so the flip came in the wrong cycle | C9 runs with zero idle cycles and then fails on the unfixed RTL |
| T13 | SVA-005 failed in t_opt_cross in the PREADY cycle of a write to a safe state register | checker error: the reference value changed next to the old mask, and DEC-023 lets the new value act in the PREADY cycle, before the model is updated | values and mask change together, and SVA-005 pauses during a write of `gpio_safe_en`, `gpio_safe_oe` or `gpio_safe_val` (`verification_v2/tb/tb_model.svh`); the final value is checked by C1 and by SVA-005 after the write. F10 is still detected by SVA-005 |
| T14 | t_upset_sweep C1 failed for flips of bits 8 to 31 on 8 pins | test error: the check covers the present pins only (M05 4.1, `i_reg_*` is PARA_PIN_NUM wide) | the sweep flips the bits of the present pins |
| T15 | t_clk_ratio C5 failed in CFG-SAFE16 for pin 15 | test error: pins boot as outputs (PARA_OE_BOOT) | the test turns all outputs off first |
| T16 | t_capture_dma C2 failed in CFG-ASILD32: the DMA request rose at edge 8, limit 7 | test error: with `PARA_SYNC_STAGES` = 3 each latency is one cycle longer per crossing (REQ-PARAM-006) | the limit has the extra cycle (`verification_v2/tests/t_capture_dma.svh:72`) |

---

### 4.1 Corrections of the safety level during its implementation

These errors were in the new RTL of the safety level (`PARA_ASIL_TARGET` 1 and 2) before its first delivery. They were never in a committed version, and level 0 was not affected.

| # | Failure seen | Cause | Change |
|---|---|---|---|
| R1 | False alarm of the pad monitor with 32 pins and random synchronizer delays (metastable branch) | the monitor used the settings of the lockstep copy, which are 2 cycles late, so every change of a setting gave a difference that came close to the limit of the filter | the monitor uses the settings that `u_pad` uses, and those of the copy only for the second safe path |
| R2 | A reset of CLK-APB showed an alarm in `gpio_sfty_sts` for some cycles | the synchronizers of the inverted alarm wires had the reset value 0, which means alarm | reset value 1 for the inverted wires in `m_gpio_alarm` |

A third false alarm came from the stimulus and not from the RTL: the always-on compare after a reset, with levels of a watched pin shorter than one cycle of both clocks and with the two reset synchronizers of a pair released two cycles apart. The test and the reset model now keep the integration limits of the safety level (ASM-014 to ASM-016 of the specification). A system that does not keep these limits can get a false alarm.

---

## 5. Closing rules

- `Fix RTL`: the bug closes when the Resolution names the commit and the run IDs of the test failing before and passing after the fix (R-311, R-312).
- `Update document`: the bug closes when the Resolution names the document and its new revision.
- `Ignore (waive)`: the bug closes when the Resolution names the waiver ID with its reason, risk and the condition that would reopen it (R-115).
- `Need more info`: the bug stays open; the Resolution states the question and to whom it was asked.
