# GPIO_ASIL_B Safety Specification

| Item | Value |
|---|---|
| Version / date | 0.5 / 2026-12-31 |
| Target | ASIL B |
| Source specification | VLSIT_GPIO_HDS 2.1 and RTL of commit 1787d7f |
| Development | SEooC |
| Selected configuration | CFG-B As built, level 1 |
| Result | PASS (estimate), score 93.0 |
| Credited mechanisms at integration | SM-14, SM-15, SM-16 |
| Evidence level | ESTIMATE |
| Diagrams | gpio_asil_b_safety.drawio |
| FMEDA workbook | gpio_asil_b_fmeda.xlsx |
| Safety manual | gpio_asil_b_safety_manual.md |

> This document supports an ISO 26262:2018 safety case. It is not a certificate, a confirmation review or a functional safety assessment. Failure rates or coverages are assumptions, so the verdict compares configurations and is not sign-off evidence.

## Tóm tắt tiếng Việt (Vietnamese summary)

**Kết quả vẫn là ước tính, chưa phải bằng chứng sign-off.** Bản 0.5 đo lại trên RTL đã sửa BUG-022 đến BUG-024 (đóng OI-10, OI-11, OI-12). Độ bao phủ của lockstep, bộ giám sát chân và synchronizer kép lấy từ phép tiêm lỗi trên netlist, dùng cận dưới 95 %.

**ASIL B (CFG-B, `PARA_ASIL_TARGET` = 1): đạt**: 99,36 % lỗi vĩnh viễn, 99,24 % lỗi thoáng qua (ngưỡng 90 %), lỗi tiềm ẩn 93,39 % (ngưỡng 60 %).

**Nếu chỉ tính phần cứng của GPIO** (không tính mạch an toàn thêm vào): 98,74 % và 98,30 %: vẫn đạt 90 %.

**Việc bắt buộc của người tích hợp SoC:** LBIST khi khởi động (SM-16), giám sát clock (SM-14), giám sát reset (SM-15). Nếu thiếu LBIST, chỉ số lỗi tiềm ẩn còn 70,83 %, vẫn trên 60 %.

**Giả định mới, người dùng đã duyệt ngày 2026-12-29 (cùng với giới hạn 12 giờ của AOU-06):** AOU-12 (bus host kiểm tra parity của phản hồi), AOU-13 (giữ và đặt cách xa các bản sao), AOU-14 (điều kiện tín hiệu của chân được giám sát), AOU-15 (reset lại sau cảnh báo lockstep thật).

**Rủi ro chính:**

1. Tỉ lệ lỗi cơ bản, FTTI và độ bao phủ của ba cơ chế ngoài IP là số giả định.
2. Phép tiêm lỗi dùng bản 8 chân, cổng logic chung, một kịch bản với hai seed; kết quả được áp cho bản 32 chân.
3. Lỗi thoáng qua trong mạch tổ hợp chưa được tính (OI-07).
4. Hai trong ba bộ đồng bộ của yêu cầu an toàn dùng chung reset của bản sao. Lỗi reset này được phát hiện trong mọi lần tiêm có ngõ ra sai (46 lần kẹt, 1 lần lật bit), nhưng số mẫu lật bit rất ít.
5. Diện tích thêm khoảng 117 % so với phần chức năng của cùng cấu hình.

## 1. Scope and element description

The analysed design is the RTL of `rtl_v2` at commit 1787d7f with `PARA_ASIL_TARGET` = 1, all options on and 32 pins. The GPIO is a Safety Element out of Context: goals, FTTI and safe states are assumed and were approved for this analysis on 2026-12-27. This analysis changed no RTL.

This version replaces 0.4. What changed:

- **RTL:** the fixes of BUG-022 to BUG-024 (DEC-048 and DEC-049 of the specification) are in the analysed code. The user approved them on 2026-12-31.
- **OI-12 closed:** the control of the safe state now has its check at ASIL B too. SM-13 is therefore part of both configurations.
- **OI-11 closed:** the safe control uses the majority of three request synchronizers, so one wrong synchronizer changes nothing.
- **OI-10 closed:** two flops of opposite polarity hold the clear ready flag of the wake logic.
- **Coverage:** the whole fault injection campaign was repeated on the new RTL, with the same selection rules and sample sizes.
- **New rows:** the reset synchronizer of the copies on the bus clock is a block of its own. Two of the three request synchronizers use it, so it is no longer check logic only.
- **More exact rows:** the second safe control has its own measured coverage. In version 0.4 the permanent faults of the whole second path used the coverage of the pad mux.

This analysis describes the RTL below `m_gpio_top` (85 files, inventory `m_gpio_top_rtl_inventory.json`). Blocks, sizes and mechanisms come from the RTL; CFG-B is the design as built.

| Top parameter | Value |
|---|---|
| PARA_PIN_NUM | 32 |
| PARA_CNT_EN | 1 |
| PARA_DBNC_EN | 1 |
| PARA_WAKE_EN | 1 |
| PARA_EVT_EN | 1 |
| PARA_PM_NUM | 2 |
| PARA_CAP_EN | 1 |
| PARA_CAP_W | 8 |
| PARA_CAP_DEPTH | 4 |
| PARA_CAP_LSB | 0 |
| PARA_DOUT_EN | 1 |
| PARA_PDMA_NUM | 2 |
| PARA_LOCK_EN | 1 |
| PARA_ALT_NUM | 2 |
| PARA_OE_BOOT | 0 |
| PARA_OUT_BOOT | 0 |
| PARA_OD_BOOT | 0 |
| PARA_ALT_BOOT_LO | 0 |
| PARA_ALT_BOOT_HI | 0 |
| PARA_IRQ_PINS | 4294967295 |
| PARA_DBNC_PINS | 4294967295 |
| PARA_CNT_PINS | 4294967295 |
| PARA_SAFE_EN | 1 |
| PARA_OCHK_EN | 1 |
| PARA_APB_PAR_EN | 1 |
| PARA_CFG_CHK_EN | 1 |
| PARA_ASIL_TARGET | 1 |
| PARA_SYNC_STAGES | 2 |

| Block | Name | Parent | Function | Gates | Flops | Memory bits | Safety related |
|---|---|---|---|---|---|---|---|
| HOST | Bus host and DMA | - | reads and writes registers, serves DMA | - | - | - | external |
| PADS | Pads and board | - | pad cells, sensors, actuators | - | - | - | external |
| SOCF | SoC fault manager | - | collects alarms, raises the safe request | - | - | - | external |
| PERI | Peripherals | - | alternate functions behind the pad mux | - | - | - | external |
| TOP | m_gpio_top | - | GPIO 2.0 | - | - | - | yes |
| TOPL | Bus logic u_bus | TOP | bus parity check, error response, read parity | 561 | 22 | 0 | yes |
| RSTS | Reset synchronizers | TOP | reset synchronizers of both clocks and the delayed AON reset | 65 | 9 | 0 | yes |
| CORE | u_core | TOP | register-clock core | - | - | - | yes |
| CSR | u_csr | CORE | all registers, counters, interrupt status | 35939 | 2542 | 0 | yes |
| CTRLL | u_ctrl and agreement logic | CORE | pad flops, lock, events, interrupts, DMA, level agreement | 16127 | 766 | 0 | yes |
| CAP | u_cap | CORE | parallel capture with buffer and DMA request | 624 | 56 | 0 | yes |
| CTRLS | u_sync_apb, first channel | TOP | synchronizers to the bus clock, difference filter | 3815 | 402 | 0 | yes |
| CTRLS2 | u_sync_apb, second channel | TOP | second synchronizer of each bit | 1200 | 200 | 0 | yes |
| AONS | u_sync_lvl, u_sync_wake, first | TOP | synchronizers to the AON clock, difference filter | 8375 | 872 | 0 | yes |
| AONS2 | u_sync_lvl, u_sync_wake, second | TOP | second synchronizer of each bit | 2604 | 434 | 0 | yes |
| AONL | u_aon | TOP | glitch filter, debounce, wake detector | 7322 | 508 | 0 | yes |
| PAD | u_pad | TOP | pad boundary logic | - | - | - | yes |
| PADS1 | Safe request synchronizer | PAD | request to the bus clock for hold and status | 12 | 2 | 0 | yes |
| PADL | Pad mux and checks | PAD | function mux, safe override, loopback and parity check | 7819 | 357 | 0 | yes |
| SAFE2 | Second safe-state path | PAD | second and third request synchronizer, vote, second hold flag, compare | 87 | 14 | 0 | yes |
| LSA | Core copy | TOP | copy of u_core, 2 cycles late | 52690 | 3364 | 0 | yes |
| RSTS2 | Bus reset synchronizer of the copies | TOP | reset of the core copy and of the second safe control | 14 | 2 | 0 | yes |
| LSAC | u_dcls_core | TOP | 2-cycle delays, comparator, watchdog, reset compare | 20209 | 2647 | 0 | yes |
| LSN | AON copy | TOP | copy of u_aon, 2 cycles late, with its own reset synchronizers | 7373 | 515 | 0 | yes |
| LSNC | u_dcls_aon | TOP | 2-cycle delays, comparator, watchdog, reset compare | 6574 | 1031 | 0 | yes |
| PMON | u_mon | TOP | second pad mux fed by the copy, filtered compare | 2695 | 194 | 0 | yes |
| ALM | u_alarm | TOP | sticky alarms, two-wire output, error injection, safe reaction | 1090 | 146 | 0 | yes |

## 2. Assumptions and Assumptions of Use

AOU-12 to AOU-15 were added in version 0.3. They follow from the built hardware and from the measurements, and were approved for this analysis on 2026-12-29, together with the limit of 12 h in AOU-06. The status "open" means that the integrator still has to confirm the assumption for the item.

| ID | Topic | Status | Assumption |
|---|---|---|---|
| AOU-01 | Safety goals | open | The goals, the FTTI of 10 ms and the safe states are assumed; the integrator confirms them for the item. An unneeded safe state is an availability problem only. |
| AOU-02 | Failure rates | open | The failure rates are assumed values, not foundry data, and the GPIO gets 10 % of the item failure budget over 10 000 h. Replace them before any use as evidence. |
| AOU-03 | Timing | open | Detection may use half of the FTTI. The programmed debounce time comes on top, up to about 157 ms. |
| AOU-04 | Clocks | open | The SoC monitors both clocks for stop and wrong frequency: coverage 90 %, detection within 1 ms, tested at start-up. |
| AOU-05 | Resets | open | The SoC monitors both reset inputs for an unintended or missing reset: coverage 90 %, detection within 1 ms, tested at start-up. |
| AOU-06 | Self-test | open | The SoC runs a logic self-test with at least 90 % stuck-at coverage at each start, before the pins are used. The time between two starts is at most 12 h (assumed, approved 2026-12-29). |
| AOU-07 | Supply, temperature, scan | open | The SoC monitors supply and temperature, and scan mode is locked in operation. |
| AOU-08 | Outside the GPIO | open | Pads, board, sensors and the data of alternate functions are outside; the GPIO is responsible only for their routing. |
| AOU-09 | Safety inputs | open | Pins with a safety function use gpio_sync_en = 1, because the direct readback path cannot be protected. |
| AOU-10 | Safety outputs | open | Software selects each safety pin in gpio_sfty_pin, sets gpio_safe_en for each safety output, locks it, and switches on the loopback check; only this check reaches the pad. |
| AOU-11 | Alarm | open | The SoC evaluates both wires of o_safety_alarm_p/n. Each start runs the self-test of all 12 detectors (sequence in section 11.2 of the specification) before the pins are used. |
| AOU-12 | Response parity | open | The bus host checks the parity of ready, read data and error answer, and treats a parity error as a safety fault. The coverage of the bus logic at ASIL B rests on it. |
| AOU-13 | Preserved copies | open | Synthesis, test insertion and layout keep all instances u_dont_touch_*, and the copies are placed apart from the main logic (specification ASM-016). |
| AOU-14 | Watched pins | open | A watched pin holds each level for at least 1.5 periods of the slower destination clock, and an alternate function on it holds each level for at least 8 bus cycles (specification ASM-014, ASM-015). |
| AOU-15 | After a lockstep alarm | open | After a real lockstep alarm the SoC resets the domain and configures the GPIO again; a clear alone does not repair two copies that differ. |

## 3. Malfunctions

| ID | Function | Guide word | Malfunction | Effect at the element boundary |
|---|---|---|---|---|
| MF-01 | Drive a pin | incorrect | Wrong level, direction or source on a pin | an actuator is switched wrongly |
| MF-02 | Drive a pin | unintended | Pin changes without a command | an actuator moves without request |
| MF-03 | Reach the safe state | no | Safe level not reached on request | the actuator stays active after a fault |
| MF-04 | Hold the safe state | too early | Safe level released before the release command | the actuator restarts |
| MF-05 | Deliver input data | incorrect | Wrong level, captured word or edge count | the system decides on wrong data |
| MF-06 | Deliver input data | stuck | Input value no longer follows the pin | the system decides on old data |
| MF-07 | Report events | no | Enabled interrupt, wake-up, event or request lost | an input is not served |
| MF-08 | Report events | unintended | Event without a cause | a false reaction |
| MF-09 | Report events | too late | Event later than the filter time allows | a late reaction |
| MF-10 | Reach the safe state | unintended | Safe level without a request | availability only; no safety goal, see AOU-01 |

## 4. Safety goals

| ID | Safety goal | ASIL | Status | Safe state | FTTI (ms) | Malfunctions |
|---|---|---|---|---|---|---|
| SG-01 | The GPIO shall not drive a pin with a wrong level, direction or source without an indication. | B | assumed | Safety pins at the programmed safe level, alarm raised | 10 | MF-01, MF-02 |
| SG-02 | The GPIO shall not fail to reach or hold the safe level on request, or release it early, without an indication. | B | assumed | Safety pins at the programmed safe level, alarm raised | 10 | MF-03, MF-04 |
| SG-03 | The GPIO shall not deliver a wrong pin level, captured word or edge count without an indication. | B | assumed | Alarm raised, data treated as invalid | 10 | MF-05, MF-06 |
| SG-04 | The GPIO shall not lose, delay or falsely create an enabled event without an indication. | B | assumed | Alarm raised | 10 | MF-07, MF-08, MF-09 |

## 5. Safety requirements

### Functional safety requirements (FSR)

| ID | Requirement | ASIL | Parents | Allocated to | Verification |
|---|---|---|---|---|---|
| FSR-01 | A wrong pin level, direction or source shall be detected and the safety pins shall reach the safe level within the FTTI. | B | SG-01 | - | - |
| FSR-02 | The safe level shall be reached and held on request in spite of one fault. | B | SG-02 | - | - |
| FSR-03 | A wrong level, captured word or count shall be detected and indicated within the FTTI. | B | SG-03 | - | - |
| FSR-04 | A lost, late or false event shall be detected and indicated within the FTTI. | B | SG-04 | - | - |

### Technical safety requirements (TSR)

| ID | Requirement | ASIL | Parents | Allocated to | Verification |
|---|---|---|---|---|---|
| TSR-01 | Registers, control, capture and input logic shall be checked by a second copy in the same clock. | B | FSR-01, FSR-03, FSR-04 | - | - |
| TSR-02 | The final pad outputs and the alternate inputs shall be compared with an independent expected value. | B | FSR-01, FSR-03 | - | - |
| TSR-03 | The control of the safe state shall exist twice and be compared, and the pad output shall be checked. | B | FSR-02 | - | - |
| TSR-04 | Bus transfers and the crossings between clocks shall be protected by redundancy. | B | FSR-01, FSR-03, FSR-04 | - | - |
| TSR-05 | Each detected fault shall reach the SoC through an alarm that software cannot mask, and shall start the safe reaction. | B | FSR-01, FSR-02, FSR-03, FSR-04 | - | - |
| TSR-06 | Software shall be able to test each detector in silicon. | B | FSR-01, FSR-02, FSR-03, FSR-04 | - | - |

### Hardware safety requirements (HSR)

| ID | Requirement | ASIL | Parents | Allocated to | Verification |
|---|---|---|---|---|---|
| HSR-01 | APB interface parity: Odd parity on request and response; a bad request is blocked with an error answer. Covers the wires between the bus host and the IP. | B | TSR-04 | SM-01 | simulation and fault injection |
| HSR-02 | Configuration parity: One stored parity bit for each of eight pad setting registers, compared every cycle. | B | TSR-01 | SM-02 | simulation and fault injection |
| HSR-03 | Output loopback check: Compares the synchronized pad level with the output flop for driven GPIO pins. | B | TSR-02 | SM-03 | simulation and fault injection |
| HSR-04 | Pin lock with restore: A locked pin keeps a copy of six settings; a field that differs is restored and reported. | B | TSR-01 | SM-04 | simulation and fault injection |
| HSR-05 | Hardware safe state: i_safe_req forces the selected pins to the programmed level without a clock; an optional flag holds it. It is a reaction and detects nothing. | B | TSR-03 | SM-05 | simulation and fault injection |
| HSR-07 | Register and control lockstep (DCLS): Second copy of u_csr, the control logic and u_cap in the bus clock. Synchronizers stay outside. Inputs of the copy are 2 cycles late; main outputs are delayed only for the compare. The copy has its own reset synchronizer. | B | TSR-01 | SM-07 | simulation and fault injection |
| HSR-08 | Always-on lockstep (DCLS): Second copy of filter, debounce and wake-up in the AON clock, 2 cycles late, behind the synchronizers and with its own reset synchronizer. | B | TSR-01 | SM-08 | simulation and fault injection |
| HSR-09 | Pad output monitor: A second pad mux, fed by the SM-07 copy, gives the expected level and enable; a filtered compare with o_pad_out and o_pad_oe. | B | TSR-02, TSR-03 | SM-09 | simulation and fault injection |
| HSR-10 | Alarm block and error injection: Sticky alarms that software cannot mask, a two-wire output with opposite levels, keyed one-shot injection for every detector, and the automatic safe level on pins with gpio_safe_en. | B | TSR-05 | SM-10 | simulation and fault injection |
| HSR-11 | Duplicate synchronizers: Second synchronizer for each input and crossing bit. The logic takes a new level only when both agree; a lasting difference is an alarm. | B | TSR-04 | SM-11 | simulation and fault injection |
| HSR-13 | Duplicate safe-state path: Three request synchronizers with a majority vote and two hold flags; one wrong synchronizer changes nothing, a lasting difference is an alarm. | B | TSR-03 | SM-13 | simulation and fault injection |
| HSR-20 | gpio_cchk_ctrl.inj and a write to a locked pin shall make their detector report. | B | TSR-06 | SM-02, SM-04 | simulation |
| HSR-21 | gpio_sfty_inj shall inject one error into the chosen detector after a key write, end by itself, and be off after reset. | B | TSR-06 | SM-01, SM-03, SM-07, SM-08, SM-09, SM-10, SM-11, SM-13 | simulation of each bit, with and without the key |

## 6. Safety mechanisms

All mechanisms of the IP are built. SM-14 to SM-16 belong to the SoC.

- **SM-02 to SM-04 give no measured credit.** Their 60 % is a judgement; in each row the better mechanism counts, so they do not change the result.
- **SM-05** is a reaction, not a detector. **SM-14 and SM-15** act on the common causes DFI-01 and DFI-02 and cover no row.
- **SM-01** is the only check of the bus response at this level, together with the lockstep. Its measured value counts the parity check at the bus host (AOU-12).
- **SM-07:** the watchdog of the comparator has no error injection (DEC-043 of the specification).
- **SM-13** is built at both levels since DEC-048. The second override on the pads exists at level 2 only.
- **Lockstep:** each copy holds logic of one clock only. All synchronizers stay outside.

| ID | Name | Type | Principle | Alarm | DC RF | DC latent | FDTI + FRTI (ms) | FTTI (ms) | Coverage basis | Confidence |
|---|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | information redundancy | Odd parity on request and response; a bad request is blocked with an error answer. Covers the wires between the bus host and the IP. | error answer, gpio_sraw.par_err, gpio_sfty_sts bit 11 | 29.99 % | 60.00 % | 1.001 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-02 | Configuration parity | information redundancy | One stored parity bit for each of eight pad setting registers, compared every cycle. | gpio_sraw, and gpio_sfty_sts bit 10 with the safe level | 60.00 % | 60.00 % | 1.001 | 10 | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | literature |
| SM-03 | Output loopback check | output monitoring | Compares the synchronized pad level with the output flop for driven GPIO pins. | gpio_sraw, and gpio_sfty_sts bit 9 with the safe level | 60.00 % | 60.00 % | 2 | 10 | engineering judgment: low; it compares with the pad flop, not with the register, and stops for a pin whose enable is lost | literature |
| SM-04 | Pin lock with restore | redundant register copy | A locked pin keeps a copy of six settings; a field that differs is restored and reported. | gpio_sraw.lck_viol to o_int_sys, maskable | 60.00 % | 60.00 % | 1.001 | 10 | engineering judgment: low; only locked pins, and a wrong copy replaces a good field | literature |
| SM-05 | Hardware safe state | safe-state reaction | i_safe_req forces the selected pins to the programmed level without a clock; an optional flag holds it. It is a reaction and detects nothing. | gpio_sraw.safe | 0.00 % | 0.00 % | 0.002 | n/a | reaction, no diagnostic coverage claimed | literature |
| SM-07 | Register and control lockstep (DCLS) | hardware redundancy | Second copy of u_csr, the control logic and u_cap in the bus clock. Synchronizers stay outside. Inputs of the copy are 2 cycles late; main outputs are delayed only for the compare. The copy has its own reset synchronizer. | alarm block, safe level on the safety pins | 99.40 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-08 | Always-on lockstep (DCLS) | hardware redundancy | Second copy of filter, debounce and wake-up in the AON clock, 2 cycles late, behind the synchronizers and with its own reset synchronizer. | alarm block | 95.12 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-09 | Pad output monitor | output monitoring | A second pad mux, fed by the SM-07 copy, gives the expected level and enable; a filtered compare with o_pad_out and o_pad_oe. | alarm block, safe level on the safety pins | 88.64 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-10 | Alarm block and error injection | fault collection | Sticky alarms that software cannot mask, a two-wire output with opposite levels, keyed one-shot injection for every detector, and the automatic safe level on pins with gpio_safe_en. | o_safety_alarm_p/n | 0.00 % | 79.98 % | 0.011 | n/a | measured with the software self-test in the netlist: 473 of 568 stuck-at faults of the alarm block are found, lower 95 % bound; no credit against single faults | literature |
| SM-11 | Duplicate synchronizers | hardware redundancy | Second synchronizer for each input and crossing bit. The logic takes a new level only when both agree; a difference of 4 cycles is an alarm. | alarm block | 92.99 % | 99.00 % | 0.02 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-13 | Duplicate safe-state path | hardware redundancy | Three request synchronizers with a majority vote and two hold flags; one wrong synchronizer changes nothing, a lasting difference is an alarm. | alarm block, safe level on the safety pins | 43.85 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-14 | External clock monitors (at integration, AOU-04) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Checks i_clk_apb and i_clk_aon for stop and frequency against an independent clock. | SoC alarm, not through the IP | 90.00 % | 90.00 % | 2 | n/a | ISO 26262-5 Annex D, clock monitoring: medium | literature |
| SM-15 | External reset monitor (at integration, AOU-05) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Checks i_rst_n_apb and i_rst_n_aon for reset without request and for missing release. | SoC alarm, not through the IP | 90.00 % | 90.00 % | 2 | n/a | ISO 26262-5 Annex D: medium | literature |
| SM-16 | External start-up LBIST (at integration, AOU-06) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Logic self-test of the IP at each start. | SoC alarm, not through the IP | 0.00 % | 90.00 % | 101 | n/a | assumed stuck-at coverage of at least 90 %, latent faults only | literature |

> **Note:** Mechanisms under `At integration` are implemented outside this element, by the integrator, and are credited in the metrics, score and verdict. The credit is valid only when the integrator fulfils the named Assumption of Use; `Element alone` shows the result without it. Their hardware, failure rate and area are not in this FMEDA.

| ID | Mechanism at integration | Assumption of Use | Text |
|---|---|---|---|
| SM-14 | External clock monitors | AOU-04 | The SoC monitors both clocks for stop and wrong frequency: coverage 90 %, detection within 1 ms, tested at start-up. |
| SM-15 | External reset monitor | AOU-05 | The SoC monitors both reset inputs for an unintended or missing reset: coverage 90 %, detection within 1 ms, tested at start-up. |
| SM-16 | External start-up LBIST | AOU-06 | The SoC runs a logic self-test with at least 90 % stuck-at coverage at each start, before the pins are used. The time between two starts is at most 12 h (assumed, approved 2026-12-29). |

### Evidence of the coverage

A mechanism that runs only at start-up or on demand gets no credit for transient faults.

| ID | Name | Runs | DC permanent | DC transient | DC latent | Method | Formula or basis | Campaigns | Confidence |
|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | continuous | 29.99 % | 29.99 % | 60.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-09, FI-18 | measured |
| SM-02 | Configuration parity | continuous | 60.00 % | 60.00 % | 60.00 % | expert | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | - | literature |
| SM-03 | Output loopback check | continuous | 60.00 % | 60.00 % | 60.00 % | expert | engineering judgment: low; it compares with the pad flop, not with the register, and stops for a pin whose enable is lost | - | literature |
| SM-04 | Pin lock with restore | continuous | 60.00 % | 60.00 % | 60.00 % | expert | engineering judgment: low; only locked pins, and a wrong copy replaces a good field | - | literature |
| SM-05 | Hardware safe state | continuous | 0.00 % | 0.00 % | 0.00 % | expert | reaction, no diagnostic coverage claimed | - | literature |
| SM-07 | Register and control lockstep (DCLS) | continuous | 99.40 % | 99.40 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-01, FI-10 | measured |
| SM-08 | Always-on lockstep (DCLS) | continuous | 95.12 % | 95.12 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-02, FI-11 | measured |
| SM-09 | Pad output monitor | continuous | 88.64 % | 88.64 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-03, FI-12 | measured |
| SM-10 | Alarm block and error injection | continuous | 0.00 % | 0.00 % | 79.98 % | expert | measured with the software self-test in the netlist: 473 of 568 stuck-at faults of the alarm block are found, lower 95 % bound; no credit against single faults | - | literature |
| SM-11 | Duplicate synchronizers | continuous | 92.99 % | 97.70 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-05, FI-06, FI-07, FI-08, FI-14, FI-15, FI-16, FI-17 | measured |
| SM-13 | Duplicate safe-state path | continuous | 43.85 % | 43.85 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-04, FI-13 | measured |
| SM-14 | External clock monitors | continuous | 90.00 % | 90.00 % | 90.00 % | expert | ISO 26262-5 Annex D, clock monitoring: medium | - | literature |
| SM-15 | External reset monitor | continuous | 90.00 % | 90.00 % | 90.00 % | expert | ISO 26262-5 Annex D: medium | - | literature |
| SM-16 | External start-up LBIST | startup | 0.00 % | 0.00 % | 90.00 % | expert | assumed stuck-at coverage of at least 90 %, latent faults only | - | literature |

### Error injection for software tests in silicon

Software uses these controls on the real chip to prove that each mechanism still detects an error and that its alarm arrives. Scope `detector`: the error enters before the check. Scope `alarm`: only the alarm is forced, so the detector stays untested.

| ID | Mechanism | State | Scope | Software control | Injected error | Expected reaction | Return to normal | Guard against unintended use | Hardware, evidence or reason |
|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | implemented | detector | gpio_sfty_inj.det = 11 | inverts the select check bit of the next access | the access is answered with an error, gpio_sfty_sts bit 11, both alarm wires; no safe level | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_bus.sv:88 |
| SM-02 | Configuration parity | implemented | detector | gpio_cchk_ctrl.inj | inverts the stored parity of gpio_oe | gpio_sraw.cfg_err and gpio_sfty_sts bit 10 | the stored parity reloads by itself; software clears the status bit | reset value off and edge triggered; no key; an unintended injection gives one false error report | m_gpio_pad.sv:614 |
| SM-03 | Output loopback check | implemented | detector | gpio_sfty_inj.det = 9 | inverts the compared pad level of the lowest watched pin | gpio_sfty_sts bit 9, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_pad.sv:511 |
| SM-04 | Pin lock with restore | implemented | detector | a write that changes a locked bit | the field differs from its copy for one cycle | gpio_sraw.lck_viol and the old value of the field | the field is restored by hardware; software clears the status bit | needs a register write by software; the pad value does not change | m_gpio_ctrl.sv:1327 |
| SM-05 | Hardware safe state | not applicable | - | - | - | - | - | - | it is a reaction, not a detector; the start-up test asserts i_safe_req from the SoC and reads gpio_safe_sts and the pins |
| SM-07 | Register and control lockstep (DCLS) | implemented | detector | gpio_sfty_inj.det = 0 | inverts one bit at the comparator u_dcls_core | gpio_sfty_sts bit 0, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_dcls.sv:250 |
| SM-08 | Always-on lockstep (DCLS) | implemented | detector | gpio_sfty_inj.det = 1 | inverts one bit at the comparator u_dcls_aon | gpio_sfty_sts bit 1, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_dcls.sv:250 |
| SM-09 | Pad output monitor | implemented | detector | gpio_sfty_inj.det = 6 | inverts one expected bit until the filter reports | gpio_sfty_sts bit 6, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_mon.sv:224 |
| SM-10 | Alarm block and error injection | implemented | detector | gpio_sfty_inj.det = 0 to 11 | each detector in turn; the test reads the status and both wires and clears them | the bit of each detector, both alarm wires, then no alarm after the clear | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_alarm.sv:176 |
| SM-11 | Duplicate synchronizers | implemented | detector | gpio_sfty_inj.det = 4 or 5 | makes one bit of the two channels differ | gpio_sfty_sts bit 4 or 5, both alarm wires, safe level | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_sync.sv:110 |
| SM-13 | Duplicate safe-state path | implemented | detector | gpio_sfty_inj.det = 8 | inverts the compare of the two hold flags | gpio_sfty_sts bit 8, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_pad.sv:327 |
| SM-14 | External clock monitors | by the integrator | - | - | - | SoC alarm, not through the IP | - | - | AOU-04 |
| SM-15 | External reset monitor | by the integrator | - | - | - | SoC alarm, not through the IP | - | - | AOU-05 |
| SM-16 | External start-up LBIST | by the integrator | - | - | - | SoC alarm, not through the IP | - | - | AOU-06 |

Software test sequence, for each row: bring the element into the state that the guard requires, clear the status, activate the control, wait for the expected reaction within FDTI + FRTI, then return to normal and check that no alarm is left. A missing reaction is a failure of the mechanism.

| ID | Activate | Check | Return to normal |
|---|---|---|---|
| SM-01 | gpio_sfty_inj.det = 11 | the access is answered with an error, gpio_sfty_sts bit 11, both alarm wires; no safe level | the injection ends by itself; software clears the bit with gpio_sfty_clr |
| SM-02 | gpio_cchk_ctrl.inj | gpio_sraw.cfg_err and gpio_sfty_sts bit 10 | the stored parity reloads by itself; software clears the status bit |
| SM-03 | gpio_sfty_inj.det = 9 | gpio_sfty_sts bit 9, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr |
| SM-04 | a write that changes a locked bit | gpio_sraw.lck_viol and the old value of the field | the field is restored by hardware; software clears the status bit |
| SM-07 | gpio_sfty_inj.det = 0 | gpio_sfty_sts bit 0, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr |
| SM-08 | gpio_sfty_inj.det = 1 | gpio_sfty_sts bit 1, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr |
| SM-09 | gpio_sfty_inj.det = 6 | gpio_sfty_sts bit 6, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr |
| SM-10 | gpio_sfty_inj.det = 0 to 11 | the bit of each detector, both alarm wires, then no alarm after the clear | the injection ends by itself; software clears the bit with gpio_sfty_clr |
| SM-11 | gpio_sfty_inj.det = 4 or 5 | gpio_sfty_sts bit 4 or 5, both alarm wires, safe level | the injection ends by itself; software clears the bit with gpio_sfty_clr |
| SM-13 | gpio_sfty_inj.det = 8 | gpio_sfty_sts bit 8, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr |

### Mechanisms found in the RTL

| ID | Name | State in the RTL | Evidence | Note |
|---|---|---|---|---|
| SM-01 | APB interface parity | implemented | m_gpio_bus.sv:104, m_gpio_bus.sv:127, m_gpio_bus.sv:166 |  |
| SM-02 | Configuration parity | implemented | m_gpio_pad.sv:593, m_gpio_pad.sv:613 |  |
| SM-03 | Output loopback check | implemented | m_gpio_pad.sv:457, m_gpio_pad.sv:483 |  |
| SM-04 | Pin lock with restore | implemented | m_gpio_ctrl.sv:1212, m_gpio_ctrl.sv:1265, m_gpio_ctrl.sv:1327 |  |
| SM-05 | Hardware safe state | implemented | m_gpio_pad.sv:167, m_gpio_pad.sv:192 |  |
| SM-07 | Register and control lockstep (DCLS) | implemented | m_gpio_top.sv:887, m_gpio_top.sv:934, m_gpio_dcls.sv:163 |  |
| SM-08 | Always-on lockstep (DCLS) | implemented | m_gpio_top.sv:1014, m_gpio_dcls.sv:163 |  |
| SM-09 | Pad output monitor | implemented | m_gpio_mon.sv:121, m_gpio_mon.sv:151, m_gpio_mon.sv:200 |  |
| SM-10 | Alarm block and error injection | implemented | m_gpio_alarm.sv:118, m_gpio_alarm.sv:152 |  |
| SM-11 | Duplicate synchronizers | implemented | m_gpio_sync.sv:61, m_gpio_sync.sv:83, m_gpio_sync.sv:103 |  |
| SM-13 | Duplicate safe-state path | implemented | m_gpio_pad.sv:241, m_gpio_pad.sv:293, m_gpio_pad.sv:296, m_gpio_pad.sv:313 |  |
| SM-14 | External clock monitors | external | - |  |
| SM-15 | External reset monitor | external | - |  |
| SM-16 | External start-up LBIST | external | - |  |

### Answers to the findings of the RTL scan

| ID | Answer |
|---|---|
| RF-001 | no redundant pair: the synchronizer of the filtered output of the copy (DEC-047) and the reset level synchronizer use the same library cell for different signals |
| RF-002 | no redundant pair: the synchronizer of the filtered output of the copy (DEC-047) and the reset level synchronizer use the same library cell for different signals |

### Answers to the mechanism candidates of the RTL scan

| ID | Answer |
|---|---|
| SC-001 | SM-10 or its status wiring |
| SC-002 | SM-07, SM-08, SM-13 |
| SC-003 | SM-09; no clock or reset monitor exists in the RTL |
| SC-004 | library synchronizer cell; no alarm |
| SC-005 | injection of the detectors, gpio_sfty_inj |
| SC-006 | injection of the detectors, gpio_sfty_inj |
| SC-007 | SM-01 and SM-02 |
| SC-008 | SM-10 or its status wiring |
| SC-009 | SM-09; no clock or reset monitor exists in the RTL |
| SC-010 | injection of the detectors, gpio_sfty_inj |
| SC-011 | SM-07, SM-08, SM-13 |
| SC-012 | SM-01 and SM-02 |
| SC-013 | SM-04 |
| SC-014 | SM-10 or its status wiring |
| SC-015 | injection of the detectors, gpio_sfty_inj |
| SC-016 | SM-01 and SM-02 |
| SC-017 | SM-04 |
| SC-018 | comparator of SM-07 and SM-08 |
| SC-019 | injection of the detectors, gpio_sfty_inj |
| SC-020 | SM-10 or its status wiring |
| SC-021 | injection of the detectors, gpio_sfty_inj |
| SC-022 | SM-10 or its status wiring |
| SC-023 | SM-09; no clock or reset monitor exists in the RTL |
| SC-024 | injection of the detectors, gpio_sfty_inj |
| SC-025 | SM-07, SM-08, SM-13 |
| SC-026 | SM-01 and SM-02 |
| SC-027 | injection of the detectors, gpio_sfty_inj |
| SC-028 | SM-10 or its status wiring |
| SC-029 | SM-09; no clock or reset monitor exists in the RTL |
| SC-030 | injection of the detectors, gpio_sfty_inj |
| SC-031 | SM-07, SM-08, SM-13 |
| SC-032 | SM-01 and SM-02 |
| SC-033 | SM-04 |
| SC-034 | SM-10 or its status wiring |
| SC-035 | SM-09; no clock or reset monitor exists in the RTL |
| SC-036 | injection of the detectors, gpio_sfty_inj |
| SC-037 | SM-07, SM-08, SM-13 |
| SC-038 | SM-01 and SM-02 |
| SC-039 | SM-04 |

### Protection of each block (CFG-B)

| Block | State | Protected by | Failure modes without a mechanism |
|---|---|---|---|
| m_gpio_top/Bus logic u_bus | covered | SM-01 | - |
| m_gpio_top/Reset synchronizers | covered | SM-07, SM-08 | - |
| m_gpio_top/u_core/u_csr | covered | SM-02, SM-04, SM-07 | - |
| m_gpio_top/u_core/u_ctrl and agreement logic | covered | SM-04, SM-07 | - |
| m_gpio_top/u_core/u_cap | covered | SM-07 | - |
| m_gpio_top/u_sync_apb, first channel | covered | SM-11 | - |
| m_gpio_top/u_sync_apb, second channel | safety mechanism | - | - |
| m_gpio_top/u_sync_lvl, u_sync_wake, first | covered | SM-11 | - |
| m_gpio_top/u_sync_lvl, u_sync_wake, second | safety mechanism | - | - |
| m_gpio_top/u_aon | covered | SM-08 | - |
| m_gpio_top/u_pad/Safe request synchronizer | covered | SM-13 | - |
| m_gpio_top/u_pad/Pad mux and checks | partly covered | SM-02, SM-03, SM-09, SM-13 | FM-083, FM-084, FM-092 |
| m_gpio_top/u_pad/Second safe-state path | safety mechanism | - | - |
| m_gpio_top/Core copy | safety mechanism | - | - |
| m_gpio_top/Bus reset synchronizer of the copies | safety mechanism | - | - |
| m_gpio_top/u_dcls_core | safety mechanism | - | - |
| m_gpio_top/AON copy | safety mechanism | - | - |
| m_gpio_top/u_dcls_aon | safety mechanism | - | - |
| m_gpio_top/u_mon | safety mechanism | - | - |
| m_gpio_top/u_alarm | safety mechanism | - | - |

### Protection of each data route (CFG-B)

**R1 Programmed output**

| From | To | Protected by | Note |
|---|---|---|---|
| Bus host and DMA | Bus logic u_bus | SM-01 |  |
| Bus logic u_bus | u_csr | UNPROTECTED | no second bus logic at this level; the measured remaining faults are counted in the row of TOPL |
| u_csr | u_ctrl and agreement logic | SM-02, SM-07 |  |
| u_ctrl and agreement logic | Pad mux and checks | SM-02, SM-09 |  |
| Pad mux and checks | Pads and board | SM-03 |  |

**R2 Pin level read by software**

| From | To | Protected by | Note |
|---|---|---|---|
| Pads and board | u_sync_apb, first channel | UNPROTECTED | pads and board are outside the IP (AOU-08) |
| u_sync_apb, first channel | u_ctrl and agreement logic | SM-11 |  |
| u_ctrl and agreement logic | u_csr | SM-07 |  |
| u_csr | Bus logic u_bus | UNPROTECTED | no second bus logic at this level; the measured remaining faults are counted in the row of TOPL |
| Bus logic u_bus | Bus host and DMA | SM-01 |  |

**R3 Filtered level to interrupt**

| From | To | Protected by | Note |
|---|---|---|---|
| Pads and board | u_sync_lvl, u_sync_wake, first | UNPROTECTED | pads and board are outside the IP (AOU-08) |
| u_sync_lvl, u_sync_wake, first | u_aon | SM-11 |  |
| u_aon | u_sync_apb, first channel | SM-08 |  |
| u_sync_apb, first channel | u_ctrl and agreement logic | SM-11 |  |
| u_ctrl and agreement logic | Bus host and DMA | UNPROTECTED | SM-07 compares the interrupt and request lines at the IP output; the wires behind it belong to the SoC |

**R4 Wake-up**

| From | To | Protected by | Note |
|---|---|---|---|
| Pads and board | u_sync_lvl, u_sync_wake, first | UNPROTECTED | pads and board are outside the IP (AOU-08) |
| u_sync_lvl, u_sync_wake, first | u_aon | SM-11 |  |
| u_aon | SoC fault manager | UNPROTECTED | SM-08 compares o_int_wake at the IP output; the wire behind it belongs to the SoC |

**R5 Captured data**

| From | To | Protected by | Note |
|---|---|---|---|
| Pads and board | u_cap | UNPROTECTED | pads and board are outside the IP (AOU-08) |
| u_cap | u_csr | SM-07 |  |
| u_csr | Bus logic u_bus | UNPROTECTED | no second bus logic at this level; the measured remaining faults are counted in the row of TOPL |
| Bus logic u_bus | Bus host and DMA | SM-01 |  |

**R6 Safe request to pins**

| From | To | Protected by | Note |
|---|---|---|---|
| SoC fault manager | Safe request synchronizer | SM-13 |  |
| Safe request synchronizer | Pad mux and checks | SM-13 |  |
| Pad mux and checks | Pads and board | SM-03 |  |

## 7. Dependent failure analysis

The two copies share the clock, the supply and the layout. No measurement of this analysis covers these causes; they rest on the SoC monitors and on the physical separation (AOU-04, AOU-05, AOU-07, AOU-13).

| ID | Class | Initiator | Redundancy | Elements | Coupling | Avoid or control | Mechanisms | Measure checked against the same initiator | Verification | Result |
|---|---|---|---|---|---|---|---|---|---|---|
| DFI-01 | clock source and tree | Common clock | SM-07, SM-08, SM-09 | main logic and copies | one clock feeds both | copies run 2 cycles late; clock monitor SM-14 (AOU-04) | - | - | stop and slow each clock in the SoC test | open until the integrator confirms AOU-04 |
| DFI-02 | reset | Common reset | SM-07, SM-08 | main logic and copies | one reset input | own reset synchronizer for each copy, compared with the main one; reset monitor SM-15 (AOU-05) | - | - | fault injection in all reset synchronizers | every injected reset fault that changed an output raised an alarm; reset source open (AOU-05) |
| DFI-03 | supply voltage | Supply and temperature | SM-07, SM-08, SM-09, SM-11, SM-13 | IP and all its mechanisms | one supply | SoC supply and temperature monitor (AOU-07) | - | - | SoC test of the monitors | open until the integrator confirms AOU-07 |
| DFI-04 | short circuit between signals | Placement | SM-07, SM-08, SM-09, SM-11, SM-13 | main logic and copies | neighbouring cells | spacing and preserved instances (AOU-13) | - | - | distance check in the layout | open, no layout |
| DFI-05 | shared bus or resource | Shared comparator and alarm | SM-07, SM-08, SM-09, SM-11, SM-13 | all detectors | one alarm block, one comparator in each clock domain | two alarm wires with own flops; self-test of each detector | - | - | fault injection with the self-test | measured, see section FMEDA |
| DFI-06 | common configuration | Shared settings | SM-09, SM-11 | monitor and pad logic | one setting selects the watched pins (gpio_sfty_pin) | the register is inside the lockstep; writes need a key | - | - | simulation of the key, fault injection in u_csr | no undetected fault found |
| DFI-10 | reset | Reset of the copies | SM-13 | second and third request synchronizer, second hold flag | one reset synchronizer feeds two of the three votes | reset compare of SM-07 (detector rst_apb) | - | - | fault injection in the reset synchronizers of the copies | every fault with a wrong output raised an alarm (46 stuck-at injections and 1 flip) |
| DFI-07 | test and debug logic | Test logic | SM-07, SM-08, SM-09, SM-11, SM-13 | whole IP | scan mode active in operation | scan mode locked by the SoC (AOU-07) | - | - | review of the SoC test control | open until the integrator confirms AOU-07 |
| DFI-08 | clock glitch | Clock glitch | SM-07, SM-08 | main logic and copies | one short clock pulse reaches both | 2 cycles of delay: the same pulse hits different states; SM-14 | - | - | glitch injection in the SoC | open, no glitch was injected |
| DFI-09 | latch-up or local heating | Latch-up | SM-07, SM-08, SM-09, SM-11, SM-13 | main logic and copies | shared substrate and wells | spacing (AOU-13), latch-up rules of the library, supply monitor (AOU-07) | - | - | physical verification | open, no layout |

## 8. FMEDA results

### Result with other ways of counting

The method counts the hardware of the mechanisms in the total failure rate. This raises the percentage, because a fault in a copy cannot violate a goal alone. The second row counts only the hardware of the GPIO itself. The gates use the first row. Bold values miss the limit of ASIL B (90 %, 90 %, 60 %). Each value is that of the weakest goal, cut and not rounded.

| Case | SPFM permanent | SPFM transient | LFM |
|---|---|---|---|
| As counted by the method | 99.36 % | 99.24 % | 93.39 % |
| GPIO hardware only | 98.74 % | 98.30 % | 98.48 % |
| Bus host does not check the response parity (AOU-12 not met) | 99.29 % | 99.24 % | 93.42 % |
| Direct readback flops not used by any safety pin (AOU-09), counted as safe | 99.45 % | 99.36 % | 93.39 % |
| SM-16 finds 80 % instead of 90 % | 99.36 % | 99.24 % | 86.97 % |
| SM-16 finds 60 % | 99.36 % | 99.24 % | 75.57 % |
| No SM-14 to SM-16 in the SoC | 99.36 % | 99.24 % | 70.83 % |

All four goals together in one sum, which the gates do not use: 99.26 % permanent and 98.66 % transient.

### Measured faults

Faults with a wrong output, given as: alarm / only the response parity at the host / not detected. The reaction from the alarm to the pads was cut, so a wrong pad is a real failure and not the safe level.

| Part | Permanent | Transient |
|---|---|---|
| Registers u_csr | 1113 / 0 / 0 | 518 / 0 / 0 |
| Pin control u_ctrl | 2765 / 0 / 0 | 97 / 0 / 0 |
| Capture u_cap | 368 / 0 / 0 | 23 / 0 / 0 |
| Always-on logic u_aon | 1297 / 0 / 0 | 65 / 0 / 0 |
| Bus reset synchronizer | 3 / 0 / 0 | 4 / 0 / 0 |
| AON reset synchronizers | 10 / 0 / 0 | 10 / 0 / 0 |
| Synchronizers to the bus clock, first channel | 51 / 0 / 0 | 0 / 0 / 0 |
| Synchronizers to the bus clock, second channel | 149 / 0 / 0 | 0 / 0 / 0 |
| Synchronizers to the AON clock, first channel | 110 / 0 / 0 | 0 / 0 / 1 |
| Synchronizers to the AON clock, second channel | 137 / 0 / 0 | 0 / 0 / 3 |
| Pad mux | 323 / 0 / 0 | - |
| Pad function selection | 63 / 0 / 0 | 30 / 0 / 0 |
| Safe control | 18 / 0 / 0 | 2 / 0 / 0 |
| Second safe control | 6 / 0 / 0 | 1 / 0 / 0 |
| Reset synchronizers of the copies | 46 / 0 / 0 | 1 / 0 / 0 |
| Alternate input gates | 0 / 0 / 32 | - |
| Direct readback flops | 0 / 0 / 16 | 0 / 0 / 0 |
| Bus response and access gate | 113 / 96 / 13 | 4 / 0 / 2 |

- **Direct readback flops** have no check. They matter only for pins with `gpio_sync_en` = 0, which AOU-09 excludes for safety inputs. The model still counts them as undetected.
- **Alternate input gates** have no check at ASIL B; SM-17 exists at level 2 only.
- **Safe control:** every fault with a wrong output raised an alarm. The low bounds of these rows come from the small number of such faults.
- **Few faults, low bound:** a part with four detected faults and none missed gets only 51 %. The low values of the reset rows come mainly from this, not from missed faults.

### Self-test

Stuck-at faults that the software self-test finds in the check logic:

| Part | Found |
|---|---|
| Alarm block | 473 of 568 |
| Comparator of the bus clock | 2197 of 3902 |
| Comparator of the AON clock | 277 of 936 |
| Pad monitor | 329 of 656 |
| AON copy | 412 of 2332 |
| Reset synchronizers of the copies | 20 of 28 |

The self-test finds 83 % of the faults in the alarm block. It reaches only part of the comparators, because it cannot make each compared bit differ. SM-16 has to find the rest.

### Inputs

- **Shares:** pad and bus logic from the netlist, by the outputs that each cell can reach. Shares inside the other blocks are estimates; one coverage applies to all modes of such a block, so they hardly matter.
- **Safe faults:** none are claimed. Many injected faults had no effect in the test, but another test could show an effect.
- **Synchronizer upsets:** nearly all have no effect, because the logic waits for both channels. Their coverage is the share of all upsets that caused no undetected wrong output.

Limits for ASIL B: SPFM >= 90 %, LFM >= 60 %, PMHF < 10 FIT (10 % share of the item target).

Selected configuration, failure modes ranked by residual failure rate:

| Row | Block | Type | Failure mode | Lambda (FIT) | DC RF | Residual (FIT) |
|---|---|---|---|---|---|---|
| FM-092 | PADL | transient | Bit wrong or stuck | 0.01074 | 0.00 % | 0.010737 |
| FM-090 | PADL | transient | Hold flag or request lost | 0.01449 | 34.23 % | 0.009533 |
| FM-037 | AONL | transient | Counter or prescaler wrong or stuck | 0.14155 | 94.41 % | 0.007913 |
| FM-091 | PADL | transient | Safe level without request | 0.00966 | 34.23 % | 0.006355 |
| FM-024 | CTRLL | transient | Copy bit wrong, or restore of a good field | 0.16314 | 96.19 % | 0.006216 |
| FM-133 | AONS2 | transient | Level wrong, late or stuck | 0.21700 | 97.70 % | 0.004991 |
| FM-008 | CSR | transient | Count bit wrong or stuck | 0.52864 | 99.26 % | 0.003912 |
| FM-106 | SAFE2 | transient | Hold flag or vote lost | 0.00420 | 20.65 % | 0.003333 |
| FM-039 | AONL | transient | Wake status or request wrong | 0.05741 | 94.41 % | 0.003209 |
| FM-072 | AONS | transient | Setting bit wrong | 0.31087 | 99.04 % | 0.002984 |
| FM-036 | AONL | transient | Level wrong or stuck | 0.05033 | 94.41 % | 0.002813 |
| FM-009 | CSR | transient | Setting bit wrong or stuck | 0.34485 | 99.26 % | 0.002552 |
| FM-028 | CTRLL | transient | Edge or level missed or false | 0.06309 | 96.19 % | 0.002404 |
| FM-107 | SAFE2 | transient | Hold flag or vote set falsely | 0.00280 | 20.65 % | 0.002222 |
| FM-048 | CAP | transient | Word wrong | 0.01400 | 85.68 % | 0.002005 |

The complete tables are in the workbook.

### Result of each safety goal (CFG-B)

| Goal | Text | ASIL | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Limits (SPFM, LFM, PMHF) | Unused allowance | Own modes controlled | Verdict | Failed gates |
|---|---|---|---|---|---|---|---|---|---|---|---|
| SG-01 | The GPIO shall not drive a pin with a wrong level, direction or source without an indication. | B | 99.90 % | 99.64 % | 93.39 % | 0.0207 | >= 90 %, >= 60 %, < 10 FIT | 83.48 % | 99.56 % | PASS | - |
| SG-02 | The GPIO shall not fail to reach or hold the safe level on request, or release it early, without an indication. | B | 99.87 % | 99.42 % | 93.40 % | 0.0339 | >= 90 %, >= 60 %, < 10 FIT | 83.51 % | 99.27 % | PASS | - |
| SG-03 | The GPIO shall not deliver a wrong pin level, captured word or edge count without an indication. | B | 99.36 % | 99.24 % | 94.38 % | 0.0550 | >= 90 %, >= 60 %, < 10 FIT | 85.95 % | 99.16 % | PASS | - |
| SG-04 | The GPIO shall not lose, delay or falsely create an enabled event without an indication. | B | 99.52 % | 99.36 % | 94.21 % | 0.0453 | >= 90 %, >= 60 %, < 10 FIT | 85.53 % | 99.25 % | PASS | - |

Each safety goal is judged on its own and the weakest one decides. A goal counts all failure modes of the blocks that can violate it; modes without effect on it are safe faults. `Own modes controlled` leaves these safe faults out: a low value next to a PASS means that the logic of this goal is weak and only small compared with its blocks. `Unused allowance` is the part of the permitted uncovered failure rate that is still free.

### Result of each block (CFG-B)

A block without protection stays visible here, also when the total passes.

| Block | Name | SPFM perm. | SPFM trans. | Residual (FIT) | Part of all residual | Note |
|---|---|---|---|---|---|---|
| PADL | Pad mux and checks | 95.14 % | 83.71 % | 0.029825 | 30.87 % | below the target |
| CTRLL | u_ctrl and agreement logic | 99.86 % | 96.19 % | 0.014637 | 15.15 % | - |
| AONL | u_aon | 99.70 % | 94.41 % | 0.014243 | 14.74 % | - |
| CSR | u_csr | 99.66 % | 99.28 % | 0.009347 | 9.67 % | - |
| SAFE2 | Second safe-state path | 60.96 % | 20.65 % | 0.005622 | 5.82 % | mechanism, counted in the LFM |
| AONS2 | u_sync_lvl, u_sync_wake, second | 97.27 % | 97.70 % | 0.005133 | 5.31 % | mechanism, counted in the LFM |
| AONS | u_sync_lvl, u_sync_wake, first | 96.62 % | 99.04 % | 0.004752 | 4.91 % | - |
| CAP | u_cap | 98.96 % | 85.68 % | 0.004023 | 4.16 % | below the target |
| CTRLS | u_sync_apb, first channel | 92.99 % | 98.34 % | 0.003871 | 4.00 % | - |
| RSTS | Reset synchronizers | 65.94 % | 67.52 % | 0.001506 | 1.55 % | below the target |
| TOPL | Bus logic u_bus | 95.20 % | 90.45 % | 0.001104 | 1.14 % | - |
| CTRLS2 | u_sync_apb, second channel | 97.48 % | 98.99 % | 0.001070 | 1.10 % | mechanism, counted in the LFM |
| RSTS2 | Bus reset synchronizer of the copies | 92.29 % | 20.65 % | 0.000796 | 0.82 % | mechanism, counted in the LFM |
| PADS1 | Safe request synchronizer | 82.41 % | 34.23 % | 0.000662 | 0.68 % | weak |
| LSA | Core copy | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| LSAC | u_dcls_core | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| LSN | AON copy | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| LSNC | u_dcls_aon | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| PMON | u_mon | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| ALM | u_alarm | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |

### Sensitivity of the verdict (CFG-B)

Verdict of CFG-B with other inputs:

| Changed input | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Weakest goal | Verdict |
|---|---|---|---|---|---|---|
| As modelled | 99.36 % | 99.24 % | 93.39 % | 0.0550 | SG-01 | PASS |
| Equal shares for all failure modes of a block | 98.64 % | 99.08 % | 93.63 % | 0.0691 | SG-01 | PASS |
| No safe faults | 99.36 % | 99.24 % | 93.39 % | 0.0550 | SG-01 | PASS |
| All base failure rates doubled | 99.36 % | 99.24 % | 93.39 % | 0.1101 | SG-01 | PASS |

Coverage of one mechanism that may be lost, as a fraction of its value, while every gate still passes. A mechanism that decides the verdict needs evidence first:

| Mechanism | Name | Coverage that may be lost | Meaning | Coverage method |
|---|---|---|---|---|
| SM-07 | Register and control lockstep (DCLS) | 43.48 % | - | fault_injection |
| SM-11 | Duplicate synchronizers | 68.21 % | - | fault_injection |
| SM-01 | APB interface parity | none is needed | - | fault_injection |
| SM-02 | Configuration parity | none is needed | - | expert |
| SM-03 | Output loopback check | none is needed | - | expert |
| SM-04 | Pin lock with restore | none is needed | - | expert |
| SM-05 | Hardware safe state | none is needed | - | expert |
| SM-08 | Always-on lockstep (DCLS) | none is needed | - | fault_injection |
| SM-09 | Pad output monitor | none is needed | - | fault_injection |
| SM-10 | Alarm block and error injection | none is needed | - | expert |
| SM-13 | Duplicate safe-state path | none is needed | - | fault_injection |
| SM-14 | External clock monitors | none is needed | - | expert |
| SM-15 | External reset monitor | none is needed | - | expert |
| SM-16 | External start-up LBIST | none is needed | - | expert |

### Base failure rates

| Item | Value and source |
|---|---|
| Method | placeholder values, not a prediction method |
| Technology | none chosen |
| Mission profile | 10 000 h, assumed |
| Junction temperature (C) | not defined |
| Confidence level | none |
| Soft error conditions | assumed 500 FIT for one million flops |
| Package | not included |
| Scaling to the target conditions | none |
| Transients of combinational logic | upsets in logic have no value yet (OI-07) |
| logic_permanent_per_mgate = 2 FIT | placeholder, same value as the QSPI and I2C analyses; replace with foundry data (assumed) |
| memory_permanent_per_mbit = 1 FIT | placeholder, same value as the QSPI and I2C analyses; replace with foundry data (assumed) |
| flop_transient_per_mflop = 500 FIT | placeholder, same value as the QSPI and I2C analyses; replace with foundry data (assumed) |
| memory_transient_per_mbit = 700 FIT | placeholder, same value as the QSPI and I2C analyses; replace with foundry data (assumed) |

## 9. Safety score of each configuration

CFG-B is the design as built and the approved set. CFG-1 is the same RTL with `PARA_ASIL_TARGET` = 0. CFG-BN shows the result when the SoC part is missing.

The added area is 117 % of the functional logic of the same build. That logic already contains the difference filters of the synchronizers; compared with the build of level 0 the total grows by about 161 %.

| Config | Name | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Verdict | Failed gates | Weakest goal | Worst row | At integration | Element alone |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| CFG-0 | No mechanism | 30.88 % | 26.88 % | 82.56 % | 2.1345 | 0.00 % | 64.1 | FAIL (estimate) | SPFM permanent, SPFM transient | SG-03 | FM-008 | - | same |
| CFG-1 | PARA_ASIL_TARGET = 0 | 31.19 % | 26.90 % | 90.77 % | 2.1336 | 0.00 % | 74.1 | FAIL (estimate) | SPFM permanent, SPFM transient | SG-03 | FM-008 | SM-14, SM-15, SM-16 | FAIL (estimate), 74.1 |
| CFG-B | As built, level 1 | 99.36 % | 99.24 % | 93.39 % | 0.0550 | 117.20 % | 93.0 | PASS (estimate) | - | SG-01 | FM-092 | SM-14, SM-15, SM-16 | PASS (estimate), 93.0 |
| CFG-BN | As built, SoC part missing | 99.36 % | 99.24 % | 70.83 % | 0.0550 | 117.20 % | 93.0 | PASS (estimate) | - | SG-01 | FM-092 | - | same |

> **Note:** Mechanisms under `At integration` are implemented outside this element, by the integrator, and are credited in the metrics, score and verdict. The credit is valid only when the integrator fulfils the named Assumption of Use; `Element alone` shows the result without it. Their hardware, failure rate and area are not in this FMEDA.

| ID | Mechanism at integration | Assumption of Use | Text |
|---|---|---|---|
| SM-14 | External clock monitors | AOU-04 | The SoC monitors both clocks for stop and wrong frequency: coverage 90 %, detection within 1 ms, tested at start-up. |
| SM-15 | External reset monitor | AOU-05 | The SoC monitors both reset inputs for an unintended or missing reset: coverage 90 %, detection within 1 ms, tested at start-up. |
| SM-16 | External start-up LBIST | AOU-06 | The SoC runs a logic self-test with at least 90 % stuck-at coverage at each start, before the pins are used. The time between two starts is at most 12 h (assumed, approved 2026-12-29). |

A configuration passes only when every gate passes. The score ranks configurations and never offsets a failed gate.

| Config | Mechanisms | Note |
|---|---|---|
| CFG-0 | none | reference point |
| CFG-1 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-14, SM-15, SM-16 | safety level off: only the checks that existed before |
| CFG-B | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-13, SM-14, SM-15, SM-16 | PARA_ASIL_TARGET = 1, with the SoC part |
| CFG-BN | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-13 | when the integrator leaves out SM-14 to SM-16 |

### Least hardware for ASIL B

Designs that reach every gate:

| Design | Aim | Mechanisms | Area | Latency (cycles) | Unused allowance | Weakest goal | Verdict | Proof |
|---|---|---|---|---|---|---|---|---|
| Selected: CFG-B | choice of the user | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-13, SM-14, SM-15, SM-16 | 117.20 % | 0 | 83.48 % | SG-01 | PASS | - |
| Smallest area | least added area that passes | SM-07, SM-10, SM-11 | 96.46 % | 0 | 30.33 % | SG-01 | PASS | proven minimum |
| Balanced | least added area that keeps 25 % of every allowance unused | SM-07, SM-10, SM-11 | 96.46 % | 0 | 30.33 % | SG-01 | PASS | proven minimum |
| Largest margin | largest margin that was found | SM-07, SM-08, SM-09, SM-10, SM-11, SM-13, SM-16 | 117.20 % | 0 | 83.62 % | SG-01 | PASS | best found |

The search obeys every gate of every goal, the fault tolerant time, the alarm path, `requires` and `excludes`, the measures against dependent failures, and the limits in `optimize`. It cannot know a reason that is missing in the model: a mechanism that serves availability, debug or a customer requirement belongs in `optimize.must`.

What each mechanism of CFG-B buys:

| Mechanism | Name | Added kgate | Latency (cycles) | Power | Verification effort | Residual FIT it removes | FIT per kgate | What fails without it |
|---|---|---|---|---|---|---|---|---|
| SM-07 | Register and control lockstep (DCLS) | 72.91 | 0 | low | done in simulation, see dv_spec | 1.538684 | 0.021103 | SPFM permanent, SPFM transient, SM-09 needs it, SM-13 needs it |
| SM-08 | Always-on lockstep (DCLS) | 13.95 | 0 | low | done in simulation, see dv_spec | 0.257003 | 0.018427 | extra: without it the wake-up path has no check |
| SM-11 | Duplicate synchronizers | 3.80 | 0 | low | done in simulation, see dv_spec | 0.646553 | 0.169967 | SPFM transient, SM-07 needs it, SM-08 needs it |
| SM-09 | Pad output monitor | 2.69 | 0 | low | done in simulation, see dv_spec | 0.006961 | 0.002583 | extra: the lockstep ends before the pad mux |
| SM-10 | Alarm block and error injection | 1.09 | 0 | low | done in simulation, see dv_spec | 0.000000 | 0.000000 | SM-07 needs it, SM-08 needs it, SM-09 needs it, SM-13 needs it, alarm path |
| SM-13 | Duplicate safe-state path | 0.09 | 0 | low | done in simulation, see dv_spec | 0.003677 | 0.042268 | extra: approved on 2026-12-31 (DEC-048): the only check of the safe control |
| SM-01 | APB interface parity | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000947 | no gates | extra: the error answer blocks a bad access |
| SM-02 | Configuration parity | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: watches the pad settings in the main logic |
| SM-03 | Output loopback check | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: the only check that reaches the pad |
| SM-04 | Pin lock with restore | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: protects locked settings against software |
| SM-05 | Hardware safe state | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: the reaction itself |
| SM-14 | External clock monitors | 0.00 | 0 | low | by the integrator | 0.000000 | no gates | extra: common cause: clock |
| SM-15 | External reset monitor | 0.00 | 0 | low | by the integrator | 0.000000 | no gates | extra: common cause: reset |
| SM-16 | External start-up LBIST | 0.00 | 0 | low | by the integrator | 0.000000 | no gates | extra: latent faults |

## 10. Verification and fault injection plan

The campaigns ran on 2026-12-30 on a generic gate netlist of the 8-pin build (CFG-ASILB). Every gate and flop of the functional blocks was tested with both stuck-at faults; u_csr and the copies by random samples. The sample sizes were fixed before the run. The script is `verification_v2/scripts/run_fi.py`, the results are in `verification_v2/logs/fault_injection_summary.csv`.

An earlier campaign, which `verification_v2/dv_spec.md` reported until 2026-12-29, counted pins that the alarm itself had put into the safe state as wrong outputs. It showed too many detected faults. None of its values is used here.

The coverage values do not contain faults in the clock tree, in the reset source, in the supply, or between wires.

| ID | Target | Fault model | Level | Mechanism | Faults / fault list | Faults needed | Confidence | Workload | Observation points | Diagnostic points | Window (ms) | Pass criterion | Measured coverage |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| FI-01 | u_csr, u_ctrl, u_cap, bus reset, resets of the copies | stuck-at 0 and 1 | netlist | SM-07 | 8320 / 8320 | 368 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | u_csr: random sample of 2000, size fixed before the run; resets of the copies: random sample of 380; other blocks: every fault of the list | 100.00 %, lower bound 99.91 % |
| FI-02 | u_aon, AON resets | stuck-at 0 and 1 | netlist | SM-08 | 2354 / 2354 | 331 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 99.70 % |
| FI-03 | pad mux and selection | stuck-at 0 and 1 | netlist | SM-09 | 388 / 388 | 194 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 99.01 % |
| FI-04 | safe control, both copies | stuck-at 0 and 1 | netlist | SM-13 | 64 / 64 | 55 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 86.20 % |
| FI-05 | first synchronizers AONS | stuck-at 0 and 1 | netlist | SM-11 | 2252 / 2252 | 329 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 96.62 % |
| FI-06 | first synchronizers CTRLS | stuck-at 0 and 1 | netlist | SM-11 | 832 / 832 | 264 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 92.99 % |
| FI-07 | second synchronizers AONS2 | stuck-at 0 and 1 | netlist | SM-11 | 380 / 292 | 167 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | random sample, size fixed before the run | 100.00 %, lower bound 97.27 % |
| FI-08 | second synchronizers CTRLS2 | stuck-at 0 and 1 | netlist | SM-11 | 380 / 112 | 87 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | random sample, size fixed before the run | 100.00 %, lower bound 97.48 % |
| FI-09 | bus response and access gate | stuck-at 0 and 1 | netlist | SM-01 | 298 / 298 | 169 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n or the response parity at the bus host | 0.018 | every fault of the list once | 94.14 %, lower bound 90.24 % |
| FI-10 | u_csr, u_ctrl, u_cap, bus reset, resets of the copies | bit flip in a flop | netlist | SM-07 | 2698 / 2698 | 337 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | u_csr: random sample of 1726, size fixed before the run; resets of the copies: random sample of 380; other blocks: every fault of the list | 100.00 %, lower bound 99.40 % |
| FI-11 | u_aon, AON resets | bit flip in a flop | netlist | SM-08 | 358 / 358 | 186 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every flop at least twice at random times | 100.00 %, lower bound 95.12 % |
| FI-12 | pad mux and selection | bit flip in a flop | netlist | SM-09 | 32 / 32 | 30 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every flop at least twice at random times | 100.00 %, lower bound 88.64 % |
| FI-13 | safe control, both copies | bit flip in a flop | netlist | SM-13 | 36 / 36 | 33 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every flop at least twice at random times | 100.00 %, lower bound 43.85 % |
| FI-14 | first synchronizers AONS | bit flip in a flop | netlist | SM-11 | 592 / 592 | 234 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; every flop at least twice at random times | 99.83 %, lower bound 99.04 % |
| FI-15 | first synchronizers CTRLS | bit flip in a flop | netlist | SM-11 | 228 / 228 | 144 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; every flop at least twice at random times | 100.00 %, lower bound 98.34 % |
| FI-16 | second synchronizers AONS2 | bit flip in a flop | netlist | SM-11 | 380 / 146 | 106 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; random sample, size fixed before the run | 99.21 %, lower bound 97.70 % |
| FI-17 | second synchronizers CTRLS2 | bit flip in a flop | netlist | SM-11 | 380 / 56 | 49 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; random sample, size fixed before the run | 100.00 %, lower bound 98.99 % |
| FI-18 | bus response and access gate | bit flip in a flop | netlist | SM-01 | 6 / 6 | 6 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n or the response parity at the bus host | 0.018 | every flop at least twice at random times | 66.66 %, lower bound 29.99 % |

The coverage counts detected faults against all dangerous faults; safe faults are left out. The model may claim at most the lower bound.

## 11. Open issues

| ID | Issue | Owner | Impact |
|---|---|---|---|
| OI-01 | Foundry failure rates and a library synthesis are missing. | integrator | all FIT values and the area are estimates |
| OI-02 | The mode shares inside u_ctrl, u_aon, u_cap and the synchronizers are estimates; those of the pad and bus logic come from the netlist. | safety engineer | small: one measured coverage applies to all modes of a block |
| OI-03 | The campaigns used the 8-pin build, one workload with two seeds and a zero-delay netlist of generic gates. | verification | coverage must be confirmed with the final library netlist and the pin count of the product |
| OI-04 | Specification section 12 says only that a configuration error is reported; it does not say that the reference reloads after an error, so an error is reported once. | designer | software may clear the error without repair |
| OI-05 | SM-14 and SM-15 have no FMEDA row: the failure rate of clock and reset sources is outside the IP. They act on common causes (DFI-01, DFI-02). | integrator | no effect on the metrics, needed for the lockstep argument |
| OI-06 | Bit flips in small groups (pad selection, safe control, resets) gave few dangerous faults, so their lower bounds are low. | verification | pessimistic; more flips can raise the bound |
| OI-07 | Upsets in combinational logic were not injected and have no failure rate in the model. | safety engineer | transient failure rate is too low if pulses are captured often |
| OI-08 | A fault of the safe control stays hidden while it does not change the behavior, for example a delayed latch setting stuck at 1 while the latch is on. | safety engineer | latent; no output is wrong without a second fault |

## 12. Improvement recommendations

Status `done` means that the change is in the RTL and passed the regression.

The effect is that of the recommendation alone, added to CFG-B.

| ID | Priority | Finding | Change | Mechanisms | Blocks | Effect | Alternative | Verification | Status |
|---|---|---|---|---|---|---|---|---|---|
| REC-01 | must | Registers and control logic hold about 75 % of the gates and have no complete check; output data, counters, events and interrupts have none. | Add SM-07 in one new module: second copy of u_csr, control logic and u_cap, with own reset synchronizer. Move the synchronizers of u_ctrl and u_cap out of the copied logic first. | SM-07 | u_csr, u_ctrl and agreement logic, u_cap, Reset synchronizers | not visible in the metrics | SM-06, parity on all registers: about 10 % area, but it misses two wrong bits and all logic. | Fault injection in each register and each control function; present regression with PARA_ASIL_TARGET = 0. | done |
| REC-02 | must | Filter, debounce and wake-up have no check. | Add SM-08: second copy in the AON clock behind the synchronizers. | SM-08 | u_aon, Reset synchronizers | not visible in the metrics | Software compares the filtered level with gpio_in: slow and no help while asleep. | Fault injection in each filter, debounce and wake flop. | done |
| REC-03 | must | The loopback check compares with the output flop (m_gpio_pad.sv:323), so a wrong flop passes, and it stops when the enable flop is lost. | Add SM-09: compare o_pad_out and o_pad_oe with the value from the copy. | SM-09 | Pad mux and checks | not visible in the metrics | Loopback against the register value: covers GPIO pins only, not alternate functions. | Force each mux output and selection bit. | done |
| REC-04 | must | All present errors share o_int_sys with normal events and are masked after reset; there is no automatic reaction. | Add SM-10: sticky alarm that cannot be masked, two-wire output, keyed error injection, automatic safe level. | SM-10 | u_alarm | not visible in the metrics | Route each alarm to its own interrupt: still depends on software. | Inject each error and check status, both wires and the pins. | done |
| REC-05 | must | One synchronizer for each input and crossing bit; one wrong bit gives a wrong level or a false event. Needed for ASIL D. Without it the ASIL B set (CFG-B0) stays below 90 % when only the hardware of the GPIO itself is counted. | Add SM-11: second synchronizer, new level only when both agree. | SM-11 | u_sync_lvl, u_sync_wake, first, u_sync_apb, first channel, u_cap | not visible in the metrics | Read safety inputs on two pins in software: uses pins and software time. | Fault injection in each synchronizer flop; metastability model. | done |
| REC-07 | must | The control of the safe state had no check at this level; the fault injection of 2026-12-30 showed it (BUG-022). | Voted request and compared second hold flag at level 1 too (DEC-048). | SM-13 | Safe request synchronizer, Pad mux and checks | not visible in the metrics | The SoC cuts the supply of the outputs instead. | Force one request synchronizer or one hold flag; the pins must still reach the safe level, or an alarm must follow. | done |
| REC-08 | should | The configuration parity loads its reference again after an error, so an error is reported once, and it does not cover gpio_out or the lock copies. | Keep the reference until software writes the register, and add gpio_out. SM-07 makes this unnecessary for ASIL B and D. | SM-02, SM-04 | Pad mux and checks, u_ctrl and agreement logic | not visible in the metrics | Accept it and rely on SM-07. | Flip one stored bit, clear the status, and check that the error returns. | proposed |
| REC-09 | should | The loopback check has no error injection, so a dead check is found only by the SoC self-test. | Add an injection that inverts the compared pad level of one pin. | SM-03 | Pad mux and checks | not visible in the metrics | Test with an external short at production only. | Inject and check gpio_ochk_sts. | done |
| REC-10 | should | The parity injection acts only on read data (m_gpio_top.sv:1041); the request checker cannot be tested by software. | Add an injection that inverts one received check bit. | SM-01 | Bus logic u_bus | not visible in the metrics | The bus host sends a wrong check bit, if it can. | Inject and check PSLVERR and gpio_par_sts. | done |
| REC-13 | should | Measured alarm coverage of the bus logic without a second copy is low at ASIL B; the result needs the parity check of the host (AOU-12). | If the host cannot check the response parity, build with PARA_ASIL_TARGET = 2, which has the second bus logic. | SM-01 | Bus logic u_bus | not visible in the metrics | Software reads back each safety setting; this does not protect status reads. | campaign on u_bus | proposed |

### Effect of further mechanisms

Start: CFG-B As built, level 1

| SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Failed gates |
|---|---|---|---|---|---|---|
| 99.36 % | 99.24 % | 93.39 % | 0.0550 | 117.20 % | 93.0 | none |

CFG-B reaches every gate (estimate).

Largest residual failure modes that remain at the end of the path:

| Row | Block | Type | Failure mode | DC RF | Residual (FIT) |
|---|---|---|---|---|---|
| FM-092 | Pad mux and checks | transient | Bit wrong or stuck | 0.00 % | 0.010737 |
| FM-090 | Pad mux and checks | transient | Hold flag or request lost | 34.23 % | 0.009533 |
| FM-037 | u_aon | transient | Counter or prescaler wrong or stuck | 94.41 % | 0.007913 |
| FM-091 | Pad mux and checks | transient | Safe level without request | 34.23 % | 0.006355 |
| FM-024 | u_ctrl and agreement logic | transient | Copy bit wrong, or restore of a good field | 96.19 % | 0.006216 |
| FM-133 | u_sync_lvl, u_sync_wake, second | transient | Level wrong, late or stuck | 97.70 % | 0.004991 |
| FM-008 | u_csr | transient | Count bit wrong or stuck | 99.26 % | 0.003912 |
| FM-106 | Second safe-state path | transient | Hold flag or vote lost | 20.65 % | 0.003333 |

## 13. Systematic faults and freedom from interference

Open items need an owner in the project before a safety case can use this analysis.

Random hardware metrics say nothing about design errors. These activities control them:

| Activity | Status | Evidence or reason | Owner |
|---|---|---|---|
| Requirements are traced to design and tests | done | specification sections 4 and 19 | - |
| Robust design principles are kept: synchronous, modular, defined after reset | open | - | designer |
| RTL coding rules are checked | done | RTL rule check of rtl_v2: PASS | - |
| Lint is clean or every finding is explained | done | parameter check with Icarus and Verilator lint, verification_v2/dv_spec.md | - |
| Clock domain crossings are reviewed | open | - | designer: review of 2026-12-29 covers the safety logic; findings X-04 and X-05 wait for a decision |
| Reset domain crossings are reviewed | open | - | designer: review of 2026-12-29 covers the safety logic; findings X-04 and X-05 wait for a decision |
| Third-party macros are validated and used within their constraints | open | - | designer |
| Functional verification covers every requirement | done | verification_v2/dv_spec.md: 572 of 572 runs, 33 of 33 planted faults found; engineer sign-off open | - |
| Code and functional coverage are closed | open | - | verification: code coverage with the safety level on |
| Timing constraints and timing are reviewed | open | - | designer: no SDC |
| Netlist is equivalent to the RTL, safety logic is not optimised away | open | - | integrator |
| Production test and its isolation in operation are reviewed | open | - | integrator |
| Equivalence, timing and clock crossings are checked again after test insertion and after layout | open | - | integrator, AOU-13 |
| Physical independence is checked in the layout | open | - | integrator, AOU-13 |
| Voltage drop, electromigration and crosstalk are signed off | open | - | integrator |
| Design rules and layout against schematic are clean | open | - | integrator |
| Manufacturing test coverage and screening of early failures are defined | open | - | integrator |
| Characterisation, error injection and qualification are done on silicon | open | - | integrator |
| Versions of specification, RTL, model and evidence are recorded | done | git, commit 1787d7f | - |
| Confidence in the tools is assessed | open | - | safety engineer: no tool qualification |

### Redundancy in the netlist

An equivalence check does not find a merged copy; the cells have to be counted in the netlist.

| ID | Mechanism | Kept through synthesis, test insertion and layout by |
|---|---|---|
| SM-07 | Register and control lockstep (DCLS) | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-08 | Always-on lockstep (DCLS) | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-09 | Pad output monitor | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-11 | Duplicate synchronizers | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-13 | Duplicate safe-state path | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |

## 14. Abbreviations

| Term | Meaning |
|---|---|
| ASIL | Automotive Safety Integrity Level |
| SM | Safety Mechanism |
| SG | Safety Goal |
| FSR / TSR / HSR | Functional / Technical / Hardware Safety Requirement |
| SEooC | Safety Element out of Context |
| FTTI | Fault Tolerant Time Interval |
| FDTI / FRTI | Fault Detection / Fault Reaction Time Interval |
| DC | Diagnostic Coverage |
| SPFM / LFM | Single-Point / Latent Fault Metric |
| PMHF | Probabilistic Metric for random Hardware Failures |
| FIT | Failures In Time, 1 per 1e9 hours |
| DFA | Dependent Failure Analysis |
| FMEDA | Failure Modes, Effects and Diagnostic Analysis |
| AON | Always-on: the clock that runs during sleep |
| AoU | Assumption of Use: a condition the integrator must meet |
| APB | Advanced Peripheral Bus |
| CSR | Control and Status Register |
| DCLS | Dual-Core Lockstep: two copies of the same logic with compared outputs |
| DMA | Direct Memory Access |
| LBIST | Logic Built-In Self-Test |
