# GPIO 2.1 clock and reset crossing review with the safety level on

| Item | Value |
|---|---|
| Date | 2026-12-29 |
| Design | `m_gpio_top`, `rtl_v2`, commit `b694e8b`, `PARA_ASIL_TARGET` = 1 (ASIL B) and 2 (ASIL D) |
| Method | flattened Yosys netlist (synthesis branch), every data and enable pin of every flop traced back to flops and input ports in CFG-ASILB, CFG-ASILB1, CFG-ASILD and CFG-ASILD32, with CFG-FULL (level 0) as reference; reading of the RTL; simulation of the whole IP for the doubtful cases |
| Status | **Not a sign-off.** No CDC or RDC tool was run, and no constraint file (SDC) exists in the repository |
| Earlier review | `GPIO_v2_cdc_rdc_review_2026-12-26.md` (level 0). X-04 and X-05 of that review are still open and apply here too |

## 1. Result

Four findings: three in the RTL (X-06 Medium, X-07 and X-08 Low) and one in the specification (X-09 Low). X-06 and X-07 were reproduced in simulation. No finding makes the pins less safe: X-06 gives a false alarm and keeps the safe level, X-07 keeps an alarm that software wanted to clear. This review changed no RTL.

Except for the readback path (X-05) and the clear ready flag of the copy (X-08), every crossing between the two clocks goes through a synchronizer. Level 0 (CFG-FULL) has no such exception other than X-05.

## 2. Domains (configuration CFG-ASILD, 6787 flops)

| Clock | Reset | Flops |
|---|---|---|
| CLK-APB | RST-APB, released in CLK-APB: main logic, compare, alarms | 3452 |
| CLK-APB | the same pin, released 2 cycles later: lockstep copy | 2126 |
| CLK-APB | reset synchronizers of the main logic and of the copy | 4 |
| CLK-AON | RST-AON, released in CLK-AON: main logic, compare, alarms | 646 |
| CLK-AON | the same pin, released 2 cycles later: lockstep copy | 57 |
| CLK-AON | level reset (`m_gpio_rst_lvl`), falls some AON edges after the pin | 482 |
| CLK-AON | either reset (`u_rst_sync_hs`), clear ready flag, both copies | 8 |
| CLK-AON | reset synchronizers | 8, and 4 flops without a reset in the level reset path |

No latch in any configuration. CFG-ASILB has 6655 flops, CFG-ASILB1 4071, CFG-ASILD32 15036, CFG-FULL 2365.

## 3. Crossings

Source and destination pairs by class, counted in flop input bits. "Direct" means that one flop or one input port drives the synchronizer without logic.

| Class | ASILB1 | ASILB | ASILD | ASILD32 | Finding |
|---|---|---|---|---|---|
| Synchronizer, direct | 82 | 231 | 232 | 688 | none |
| Synchronizer after logic: pad monitor | 8 | 96 | 104 | 416 | none, CDC-014 |
| `i_pad_in` into the readback register, no synchronizer | 1 | 8 | 8 | 32 | X-05 |

| Spec ID | Mechanism in the RTL | Assessment |
|---|---|---|
| CDC-001 to CDC-009 | main synchronizers | as in the earlier review, with its fixes X-01 to X-03 in place |
| CDC-010 | second synchronizer per bit, driven by the same flop or pin as the first | as specified; the logic waits until both agree, and a difference must last 4 cycles before it is an alarm |
| CDC-011 | request level per bit with acknowledge; `gpio_sfty_pin` per bit | synchronizers as specified; the handshake is not safe against an APB reset (X-07) |
| CDC-012 | alarm wires, acknowledges, compare state, each directly from a flop; inverted wires reset to 1 | as specified |
| CDC-013 | sticky alarm flops of both clocks act on the pads without a clock | as specified; needs EXC-004 in the constraint file |
| CDC-014 | combinational compare, one synchronizer per watched pin, then the 4-cycle filter | as specified; short glitches are removed by the filter |
| SM-13 (level 2) | second request synchronizer, hold flag and override in `m_gpio_pad` | both requests directly from the pin; the decisions of the two paths use settings of different cycles (X-06) |

### Paths between different resets of the same clock

| Path | Assessment |
|---|---|
| main logic and copy, both clocks | the copy starts exactly 2 cycles after the main logic and the compare 8 cycles after the reset; either order of the two reset synchronizers gives the same start |
| level reset to the logic of RST-AON | synchronous to CLK-AON at both edges (DEC-031) |
| clear ready flag of the main logic to the compare | 2 delay flops in front of the compare, which work as a synchronizer |
| clear ready flag of the copy to the compare | no flop in between (X-08) |

## 4. Simulation of the doubtful cases

Whole IP, 500 MHz and 100 MHz, with the timing of the request or the reset moved in small steps. "Synthesis" uses the library synchronizers; "metastable" adds a random delay of the synchronizers, 3 seeds; the edges of the request are placed inside the window in which this delay acts, and the model counted captures in this window in every run of the first five rows (not checked for the two reset rows). The numbers are runs with a false alarm.

| Case | ASIL B, synthesis | ASIL B, metastable | ASIL D, synthesis | ASIL D, metastable |
|---|---|---|---|---|
| Release write while the request falls | 0 of 48 | 0 of 144 | 8 of 48 | 24 of 144 |
| Release after software read the request as 0, and a new request of 3 cycles | 0 of 40 | 0 of 120 | 4 of 40 | 3 of 120 |
| The same with a new request of 4 cycles | 0 of 40 | 0 of 120 | 0 of 40 | 0 of 120 |
| Latch bit set while the request rises | 0 of 48 | 0 of 144 | 8 of 48 | 25 of 144 |
| Control: request changes, settings stable | 0 of 40 | 0 of 120 | 0 of 40 | 0 of 120 |
| Request active through an APB reset | not applicable | not applicable | 0 of 60 | 0 of 180 |
| APB reset alone | 0 of 200 | 0 of 600 | 0 of 200 | 0 of 600 |

The compare of the two safe paths and the compare of CLK-AON report a difference only in its fourth cycle in a row. The largest number of cycles counted was 2 for a request that is active through an APB reset and 3 for an APB reset alone. Three is the last count before an alarm, so the always-on compare has no cycle to spare in this case; by analysis three is also the maximum.

Clear requests that never reached CLK-AON, when an APB reset hit an earlier clear and software then wrote the new clear after it had read `gpio_sfty_sts.busy` = 0:

| CLK-AON | ASIL B | ASIL D |
|---|---|---|
| 100 MHz | 4 of 60 | 4 of 60 |
| 25 MHz | 7 of 60 | 7 of 60 |
| 5 MHz | 1 of 60 | 1 of 60 |

The numbers depend on the chosen steps. They show that a case exists, not how often it happens in a system.

## 5. Findings

### X-06 A release at the wrong moment gives a false alarm at ASIL D (Medium)

- **RTL:** the first hold flag uses the release write and the latch bit of the main logic (`m_gpio_pad.sv:201-210`), the second one those of the copy, which come 2 cycles later (`m_gpio_pad.sv:256-266`). Both look at the live synchronized request. When the request changes inside these 2 cycles, one flag takes the change and the other does not.
- **Cases:** a release write while the request falls; a release that follows the specified sequence M1306 while a new, short request arrives; the latch bit set while the request rises.
- **Second form:** the request rises shortly after an accepted release and the two request synchronizers take it one cycle apart. The normal 2 cycles between the two releases, one cycle of different requests and one cycle of different hold flags add up to 4 cycles, and the alarm comes although both flags are equal afterwards. Seen in the metastable branch (row 2 of the table) and traced cycle by cycle.
- **Effect:** in the first form the two hold flags stay different. After 4 cycles the detector "safe path" (`gpio_sfty_sts` bit 8) raises the alarm and the pins stay in their safe state. A clear alone does not help: the alarm returns. A new release write followed by a clear ends it.
- **Contradicts:** specification 5.4: "Without a fault no alarm is raised, whatever the phase of the clocks and resets".
- **Level 1:** not affected, it has one safe path.
- **Proposed fix (not implemented or verified):** delay the release write and the latch bit of the main logic by 2 cycles for the first path, so that both paths decide in the same cycle, and let both use the same condition of the two synchronized requests: set when either one rises, release only when both are 0. Cost: about 4 flops at level 2 and 2 cycles more until a release acts. The safe reaction to the request itself has no clock and does not change.

### X-07 A clear or a test injection can be lost after an APB reset (Low)

- **RTL:** the request to CLK-AON is a level that waits for its acknowledge (`m_gpio_alarm.sv:172-192`). An APB reset sets the request and the synchronized acknowledge to 0, also when CLK-AON has not finished. `busy` then reads 0 although the old request is still on its way.
- **Trigger:** an APB reset alone, within a few CLK-AON cycles of a clear or injection, followed at once by a new clear or injection.
- **Effect:** the new request joins the old one, CLK-AON sees no new edge, and the old acknowledge ends the request. The alarm stays, or a detector test finds no alarm. Both are on the safe side, and a repeated write works.
- **Specification:** step M1604 trusts `busy` = 0.
- **Proposed fix (not implemented or verified):** the method of DEC-029: a ready flag of CLK-AON that falls with either reset and returns when no old request is left; `busy` is 1 until it is seen. Alternative without RTL: specify that software waits after an APB reset and repeats a clear or a test that had no effect.

### X-08 The clear ready flag of the copy reaches the compare without a synchronizer (Low)

- **RTL:** the flag falls without a clock on a reset of either domain (`m_gpio_aon.sv:349-357`). The flag of the copy goes through logic into the filter counter of the always-on compare (`m_gpio_dcls.sv:163`, `m_gpio_dcls.sv:177-187`), which an APB reset does not reset. The flag of the main logic passes two delay flops first.
- **Trigger:** an APB reset alone, close to an edge of CLK-AON.
- **Effect:** the counter flops can become metastable. The value is used in a filter that needs 4 cycles in a row, and 3 cycles, the last count before an alarm, were reached; no false alarm was seen, and the analysis gives none. This is the only path without a synchronizer that the safety level adds.
- **Proposed fix (not implemented or verified):** two flops for this one bit of the copy, and two more for the bit of the main logic, so that the difference stays as short as now. Cost: about 4 flops at levels 1 and 2.

### X-09 The crossing rules of the safety level have gaps (Low, specification)

- Section 7.2 does not list the clear ready path of X-08, nor the readback register at the safety levels (`m_gpio_pad.sv:316-328`), which belongs to X-05. EXC-001 names only CDC-001 to CDC-007.
- ASM-014 asks for levels "longer than one period" on a watched pin. Exactly one period is the limit at which the two synchronizers of a pin could differ in each of 4 cycles. A margin for setup, hold and jitter is missing; 1.5 periods would be a simple rule.
- With `gpio_sync_en` = 0 on an asynchronous pin, the readback register can become metastable and the two lockstep copies could read different values. That is a false alarm, not only a wrong reading. AOU-09 forbids the setting for safety pins, but an alarm would come from any pin.
- **Proposed fix:** complete 7.2, ASM-014 and the text of `gpio_sync_en`.

## 6. Checked without a finding

- An AON reset alone clears the always-on alarms and their safe level; the alarms of CLK-APB stay. This is specified.
- After an AON reset alone, a clear or injection that was not finished is carried out again. For an injection this gives a second test alarm at most.
- The pads are driven by alarm flops of both clocks through an OR. The flops are sticky, so no pulse shorter than a cycle can come from them.
- The start of the second safe path after a reset differs by at most 2 cycles from the first one, below the 4 cycles of its compare.

## 7. Findings register

| ID | Severity | Title | Evidence | Proposed verdict | Engineer Confirmation | Engineer | Date | Resolution |
|---|---|---|---|---|---|---|---|---|
| X-06 | Medium | False alarm when a request changes next to a release or latch write (ASIL D) | simulation of the whole IP | fix RTL (BUG-019) | Fix RTL | user (IP owner) | 2026-12-29 | done: BUG-019, DEC-045 |
| X-07 | Low | Clear or injection lost after an APB reset | simulation of the whole IP | fix RTL (BUG-020) | Fix RTL | user (IP owner) | 2026-12-29 | done: BUG-020, DEC-046 |
| X-08 | Low | Clear ready flag of the copy without a synchronizer | netlist trace | fix RTL (BUG-021) | Fix RTL | user (IP owner) | 2026-12-29 | done: BUG-021, DEC-047 |
| X-09 | Low | Gaps in 7.2, ASM-014 and the text of `gpio_sync_en` | specification, netlist trace | update document | Update document | user (IP owner) | 2026-12-29 | done: specification 7.2, 12.2, ASM-014, REQ-FUNC-004 |

## 8. Limits

- No CDC or RDC tool and no constraint file. Constraints, glitches made by synthesis and convergence were not checked systematically; the cases of section 4 came from reading.
- The metastable branch delays a synchronizer by whole cycles. It cannot show metastability of a flop without a synchronizer, so X-08 rests on the structure.
- The simulations ran at 8 pins and 2 synchronizer stages. CFG-ASILD32 (32 pins, 3 stages) was only traced.
- The library synchronizers in `000_Common` were taken as correct. The alternate functions are assumed asynchronous to CLK-APB, the APB inputs synchronous.
- The probes reset CLK-APB without the reset model of the testbench. Two assertions (SVA-005 and APB-21) therefore reported in some reset cases: the model still held the old settings, or the reset fell on a clock edge. They were judged as errors of the probe.
- The probes are not part of the repository. A regression test for X-06 and X-07 belongs to their fixes.

## Appendix: reviewed files (SHA-256)

| File | SHA-256 |
|---|---|
| `rtl_v2/m_gpio_alarm.sv` | `d8d4d913a59e60fb72aac4fa6ec6eb91c52202020b28482b0d7ec7ac7d03a79a` |
| `rtl_v2/m_gpio_aon.sv` | `5b0050912c083d10b96b290b58e405508cfbb22aaae7ffd454acfa9d6dc3500e` |
| `rtl_v2/m_gpio_bus.sv` | `aa081201382b5bc8d7ce4d7d0ba5676c8c6b0df07a860ef43ca73241cf7932b2` |
| `rtl_v2/m_gpio_cap.sv` | `d353c3c8b8cf1445e264c4021503a30140d7e1f35ef966bd40db881a666cd8c6` |
| `rtl_v2/m_gpio_core.sv` | `5caa0f1a3fb1c378a3cf35afebf220022ababed23e5b201d44e9606e2c61ea9d` |
| `rtl_v2/m_gpio_ctrl.sv` | `f2263030102ecfda4f74760708127b7ddec62ff58e3fa29c7ea62159b4d9793e` |
| `rtl_v2/m_gpio_dcls.sv` | `21500b9519a805cc7a87c23d8ccc8687569f7f7f5fefa2a9cafa8943db13f142` |
| `rtl_v2/m_gpio_hs.sv` | `345656bc7797930a6a2f86412d45d3f9bf0eedec679c72d23e1377bcb6166159` |
| `rtl_v2/m_gpio_mon.sv` | `fd8aaf6b54f1570642583d8f868d77bf02bd86b186ac250f6be5ba21fdd984fd` |
| `rtl_v2/m_gpio_pad.sv` | `32f006263ce53618bb8e932b302f0c3b07ada604bec6aa729e9ad4ecce23981f` |
| `rtl_v2/m_gpio_rst_lvl.sv` | `1e671e0588c5ccb59f6dd9d6862aff5a055196ad580e1ebc26da55fa41fff1d7` |
| `rtl_v2/m_gpio_sync.sv` | `2a835c0f8f9dc57306a1db40e75d38d4c5f1f649e113aa37dbf8759c8a15a29c` |
| `rtl_v2/m_gpio_top.sv` | `5d7e30d39038e69b49ed501a48284855c814ed558aeda16bdfd2d6c0a7f0fb81` |
| `rtl_v2/csr/m_vlsit_csr_gpio.sv` | `ba3d6b456957e6ff3f339bfefedebc34920c39e3e5a56e50a4dcb727da743837` |
| `rtl_v2/csr/m_vlsit_csr_sync.sv` | `333384a697e4a621ac48baf276c16da97cdba8c8a4bdc6dfaedec87fbb9f8c9d` |
