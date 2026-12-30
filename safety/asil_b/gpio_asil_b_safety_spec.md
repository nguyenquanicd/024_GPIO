# GPIO_ASIL_B Safety Specification

| Item | Value |
|---|---|
| Version / date | 0.3 / 2026-12-29 |
| Target | ASIL B |
| Source specification | VLSIT_GPIO_HDS 2.1 and RTL of commit 5e2bec2 |
| Development | SEooC |
| Selected configuration | CFG-B As built, level 1 |
| Result | PASS (estimate), score 92.8 |
| Credited mechanisms at integration | SM-14, SM-15, SM-16 |
| Evidence level | ESTIMATE |
| Diagrams | gpio_asil_b_safety.drawio |
| FMEDA workbook | gpio_asil_b_fmeda.xlsx |
| Safety manual | gpio_asil_b_safety_manual.md |

> This document supports an ISO 26262:2018 safety case. It is not a certificate, a confirmation review or a functional safety assessment. Failure rates or coverages are assumptions, so the verdict compares configurations and is not sign-off evidence.

## Tóm tắt tiếng Việt (Vietnamese summary)

**Kết quả vẫn là ước tính, chưa phải bằng chứng sign-off.** Khác với bản 0.2, các cơ chế đã có trong RTL và độ bao phủ của lockstep, bộ giám sát chân và synchronizer kép lấy từ phép tiêm lỗi trên netlist, dùng cận dưới 95 %.

**ASIL B (CFG-B, `PARA_ASIL_TARGET` = 1): đạt**: 99,43 % lỗi vĩnh viễn, 99,25 % lỗi thoáng qua (ngưỡng 90 %), lỗi tiềm ẩn 93,41 % (ngưỡng 60 %).

**Nếu chỉ tính phần cứng của GPIO** (không tính mạch an toàn thêm vào): 98,87 % và 98,17 %: vẫn đạt 90 %.

**Việc bắt buộc của người tích hợp SoC:** LBIST khi khởi động (SM-16), giám sát clock (SM-14), giám sát reset (SM-15). Nếu thiếu LBIST, chỉ số lỗi tiềm ẩn còn 70,66 %, vẫn trên 60 %.

**Giả định mới, người dùng đã duyệt ngày 2026-12-29 (cùng với giới hạn 12 giờ của AOU-06):** AOU-12 (bus host kiểm tra parity của phản hồi), AOU-13 (giữ và đặt cách xa các bản sao), AOU-14 (điều kiện tín hiệu của chân được giám sát), AOU-15 (reset lại sau cảnh báo lockstep thật).

**Rủi ro chính:**

1. Tỉ lệ lỗi cơ bản, FTTI và độ bao phủ của ba cơ chế ngoài IP là số giả định.
2. Phép tiêm lỗi dùng bản 8 chân, cổng logic chung, một kịch bản với hai seed; kết quả được áp cho bản 32 chân.
3. Lỗi thoáng qua trong mạch tổ hợp chưa được tính (OI-07).
4. Diện tích thêm khoảng 123 % so với phần chức năng của cùng cấu hình.

## 1. Scope and element description

The analysed design is the RTL of `rtl_v2` at commit 5e2bec2 with `PARA_ASIL_TARGET` = 1, all options on and 32 pins. The GPIO is a Safety Element out of Context: goals, FTTI and safe states are assumed and were approved for this analysis on 2026-12-27. This analysis changed no RTL.

This version replaces 0.2, which was written before the mechanisms existed in the RTL. What changed:

- **Mechanisms:** SM-07 to SM-11 are now built. SM-06 was never built and is gone, with the comparison sets that used it, the first proposals (CFG-B0, CFG-D0) and REC-11.
- **Coverage:** 99 % and 90 % by judgement are replaced by the lower 95 % bound of a fault injection campaign, for each part of the design.
- **Sizes:** all blocks are measured by synthesis; in 0.2 the new hardware was an estimate.
- **Campaign numbers:** FI-01 and the following are new numbers; the plan of 0.2 used the same names for other targets.
- **Second synchronizers** can cause a wrong output alone, because the logic uses both channels. Version 0.2 called them multiple-point; they are now single-point rows.
- **Latent faults** of the check logic now have measured values, and the result depends on SM-16.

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
| TOPL | Bus logic u_bus | TOP | bus parity check, error response, read parity | 504 | 22 | 0 | yes |
| RSTS | Reset synchronizers | TOP | reset synchronizers of both clocks and the delayed AON reset | 64 | 9 | 0 | yes |
| CORE | u_core | TOP | register-clock core | - | - | - | yes |
| CSR | u_csr | CORE | all registers, counters, interrupt status | 36406 | 2542 | 0 | yes |
| CTRLL | u_ctrl and agreement logic | CORE | pad flops, lock, events, interrupts, DMA, level agreement | 15435 | 769 | 0 | yes |
| CAP | u_cap | CORE | parallel capture with buffer and DMA request | 626 | 57 | 0 | yes |
| CTRLS | u_sync_apb, first channel | TOP | synchronizers to the bus clock, difference filter | 2728 | 202 | 0 | yes |
| CTRLS2 | u_sync_apb, second channel | TOP | second synchronizer of each bit | 1200 | 200 | 0 | yes |
| AONS | u_sync_lvl, u_sync_wake, first | TOP | synchronizers to the AON clock, difference filter | 5920 | 438 | 0 | yes |
| AONS2 | u_sync_lvl, u_sync_wake, second | TOP | second synchronizer of each bit | 2604 | 434 | 0 | yes |
| AONL | u_aon | TOP | glitch filter, debounce, wake detector | 6695 | 507 | 0 | yes |
| PAD | u_pad | TOP | pad boundary logic | - | - | - | yes |
| PADS1 | Safe request synchronizer | PAD | request to the bus clock for hold and status | 12 | 2 | 0 | yes |
| PADL | Pad mux and checks | PAD | function mux, safe override, loopback and parity check | 7069 | 357 | 0 | yes |
| LSA | Core copy | TOP | copy of u_core, 2 cycles late, with its own reset synchronizer | 52456 | 3370 | 0 | yes |
| LSAC | u_dcls_core | TOP | 2-cycle delays, comparator, watchdog, reset compare | 19763 | 2651 | 0 | yes |
| LSN | AON copy | TOP | copy of u_aon, 2 cycles late, with its own reset synchronizers | 6746 | 514 | 0 | yes |
| LSNC | u_dcls_aon | TOP | 2-cycle delays, comparator, watchdog, reset compare | 6491 | 1023 | 0 | yes |
| PMON | u_mon | TOP | second pad mux fed by the copy, filtered compare | 2689 | 194 | 0 | yes |
| ALM | u_alarm | TOP | sticky alarms, two-wire output, error injection, safe reaction | 993 | 140 | 0 | yes |

## 2. Assumptions and Assumptions of Use

AOU-12 to AOU-15 are new in this version. They follow from the built hardware and from the measurements, and were approved for this analysis on 2026-12-29, together with the limit of 12 h in AOU-06. The status "open" means that the integrator still has to confirm the assumption for the item.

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
| TSR-03 | The safe-state path shall be checked at the pad output. | B | FSR-02 | - | - |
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
| HSR-20 | gpio_cchk_ctrl.inj and a write to a locked pin shall make their detector report. | B | TSR-06 | SM-02, SM-04 | simulation |
| HSR-21 | gpio_sfty_inj shall inject one error into the chosen detector after a key write, end by itself, and be off after reset. | B | TSR-06 | SM-01, SM-03, SM-07, SM-08, SM-09, SM-10, SM-11 | simulation of each bit, with and without the key |

## 6. Safety mechanisms

All mechanisms of the IP are built. SM-14 to SM-16 belong to the SoC.

- **SM-02 to SM-04 give no measured credit.** Their 60 % is a judgement; in each row the better mechanism counts, so they do not change the result.
- **SM-05** is a reaction, not a detector. **SM-14 and SM-15** act on the common causes DFI-01 and DFI-02 and cover no row.
- **SM-01** is the only check of the bus response at this level, together with the lockstep. Its measured value counts the parity check at the bus host (AOU-12).
- **SM-07:** the watchdog of the comparator has no error injection (DEC-043 of the specification).
- **Lockstep:** each copy holds logic of one clock only. All synchronizers stay outside.

| ID | Name | Type | Principle | Alarm | DC RF | DC latent | FDTI + FRTI (ms) | FTTI (ms) | Coverage basis | Confidence |
|---|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | information redundancy | Odd parity on request and response; a bad request is blocked with an error answer. Covers the wires between the bus host and the IP. | error answer, gpio_sraw.par_err, gpio_sfty_sts bit 11 | 29.99 % | 60.00 % | 1.001 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-02 | Configuration parity | information redundancy | One stored parity bit for each of eight pad setting registers, compared every cycle. | gpio_sraw, and gpio_sfty_sts bit 10 with the safe level | 60.00 % | 60.00 % | 1.001 | 10 | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | literature |
| SM-03 | Output loopback check | output monitoring | Compares the synchronized pad level with the output flop for driven GPIO pins. | gpio_sraw, and gpio_sfty_sts bit 9 with the safe level | 60.00 % | 60.00 % | 2 | 10 | engineering judgment: low; it compares with the pad flop, not with the register, and stops for a pin whose enable is lost | literature |
| SM-04 | Pin lock with restore | redundant register copy | A locked pin keeps a copy of six settings; a field that differs is restored and reported. | gpio_sraw.lck_viol to o_int_sys, maskable | 60.00 % | 60.00 % | 1.001 | 10 | engineering judgment: low; only locked pins, and a wrong copy replaces a good field | literature |
| SM-05 | Hardware safe state | safe-state reaction | i_safe_req forces the selected pins to the programmed level without a clock; an optional flag holds it. It is a reaction and detects nothing. | gpio_sraw.safe | 0.00 % | 0.00 % | 0.002 | n/a | reaction, no diagnostic coverage claimed | literature |
| SM-07 | Register and control lockstep (DCLS) | hardware redundancy | Second copy of u_csr, the control logic and u_cap in the bus clock. Synchronizers stay outside. Inputs of the copy are 2 cycles late; main outputs are delayed only for the compare. The copy has its own reset synchronizer. | alarm block, safe level on the safety pins | 99.41 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-08 | Always-on lockstep (DCLS) | hardware redundancy | Second copy of filter, debounce and wake-up in the AON clock, 2 cycles late, behind the synchronizers and with its own reset synchronizer. | alarm block | 95.00 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-09 | Pad output monitor | output monitoring | A second pad mux, fed by the SM-07 copy, gives the expected level and enable; a filtered compare with o_pad_out and o_pad_oe. | alarm block, safe level on the safety pins | 81.39 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-10 | Alarm block and error injection | fault collection | Sticky alarms that software cannot mask, a two-wire output with opposite levels, keyed one-shot injection for every detector, and the automatic safe level on pins with gpio_safe_en. | o_safety_alarm_p/n | 0.00 % | 78.18 % | 0.011 | n/a | measured with the software self-test in the netlist: 441 of 540 stuck-at faults of the alarm block are found, lower 95 % bound; no credit against single faults | literature |
| SM-11 | Duplicate synchronizers | hardware redundancy | Second synchronizer for each input and crossing bit. The logic takes a new level only when both agree; a difference of 4 cycles is an alarm. | alarm block | 92.29 % | 99.00 % | 0.02 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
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
| SM-01 | APB interface parity | continuous | 29.99 % | 29.99 % | 60.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-08, FI-16 | measured |
| SM-02 | Configuration parity | continuous | 60.00 % | 60.00 % | 60.00 % | expert | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | - | literature |
| SM-03 | Output loopback check | continuous | 60.00 % | 60.00 % | 60.00 % | expert | engineering judgment: low; it compares with the pad flop, not with the register, and stops for a pin whose enable is lost | - | literature |
| SM-04 | Pin lock with restore | continuous | 60.00 % | 60.00 % | 60.00 % | expert | engineering judgment: low; only locked pins, and a wrong copy replaces a good field | - | literature |
| SM-05 | Hardware safe state | continuous | 0.00 % | 0.00 % | 0.00 % | expert | reaction, no diagnostic coverage claimed | - | literature |
| SM-07 | Register and control lockstep (DCLS) | continuous | 99.41 % | 99.41 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-01, FI-09 | measured |
| SM-08 | Always-on lockstep (DCLS) | continuous | 95.00 % | 95.00 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-02, FI-10 | measured |
| SM-09 | Pad output monitor | continuous | 81.39 % | 81.39 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-03, FI-11 | measured |
| SM-10 | Alarm block and error injection | continuous | 0.00 % | 0.00 % | 78.18 % | expert | measured with the software self-test in the netlist: 441 of 540 stuck-at faults of the alarm block are found, lower 95 % bound; no credit against single faults | - | literature |
| SM-11 | Duplicate synchronizers | continuous | 92.29 % | 98.10 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-04, FI-05, FI-06, FI-07, FI-12, FI-13, FI-14, FI-15 | measured |
| SM-14 | External clock monitors | continuous | 90.00 % | 90.00 % | 90.00 % | expert | ISO 26262-5 Annex D, clock monitoring: medium | - | literature |
| SM-15 | External reset monitor | continuous | 90.00 % | 90.00 % | 90.00 % | expert | ISO 26262-5 Annex D: medium | - | literature |
| SM-16 | External start-up LBIST | startup | 0.00 % | 0.00 % | 90.00 % | expert | assumed stuck-at coverage of at least 90 %, latent faults only | - | literature |

### Error injection for software tests in silicon

Software uses these controls on the real chip to prove that each mechanism still detects an error and that its alarm arrives. Scope `detector`: the error enters before the check. Scope `alarm`: only the alarm is forced, so the detector stays untested.

| ID | Mechanism | State | Scope | Software control | Injected error | Expected reaction | Return to normal | Guard against unintended use | Hardware, evidence or reason |
|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | implemented | detector | gpio_sfty_inj.det = 11 | inverts the select check bit of the next access | the access is answered with an error, gpio_sfty_sts bit 11, both alarm wires; no safe level | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_bus.sv:88 |
| SM-02 | Configuration parity | implemented | detector | gpio_cchk_ctrl.inj | inverts the stored parity of gpio_oe | gpio_sraw.cfg_err and gpio_sfty_sts bit 10 | the stored parity reloads by itself; software clears the status bit | reset value off and edge triggered; no key; an unintended injection gives one false error report | m_gpio_pad.sv:560 |
| SM-03 | Output loopback check | implemented | detector | gpio_sfty_inj.det = 9 | inverts the compared pad level of the lowest watched pin | gpio_sfty_sts bit 9, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_pad.sv:457 |
| SM-04 | Pin lock with restore | implemented | detector | a write that changes a locked bit | the field differs from its copy for one cycle | gpio_sraw.lck_viol and the old value of the field | the field is restored by hardware; software clears the status bit | needs a register write by software; the pad value does not change | m_gpio_ctrl.sv:1327 |
| SM-05 | Hardware safe state | not applicable | - | - | - | - | - | - | it is a reaction, not a detector; the start-up test asserts i_safe_req from the SoC and reads gpio_safe_sts and the pins |
| SM-07 | Register and control lockstep (DCLS) | implemented | detector | gpio_sfty_inj.det = 0 | inverts one bit at the comparator u_dcls_core | gpio_sfty_sts bit 0, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_dcls.sv:217 |
| SM-08 | Always-on lockstep (DCLS) | implemented | detector | gpio_sfty_inj.det = 1 | inverts one bit at the comparator u_dcls_aon | gpio_sfty_sts bit 1, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_dcls.sv:217 |
| SM-09 | Pad output monitor | implemented | detector | gpio_sfty_inj.det = 6 | inverts one expected bit until the filter reports | gpio_sfty_sts bit 6, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_mon.sv:224 |
| SM-10 | Alarm block and error injection | implemented | detector | gpio_sfty_inj.det = 0 to 11 | each detector in turn; the test reads the status and both wires and clears them | the bit of each detector, both alarm wires, then no alarm after the clear | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_alarm.sv:169 |
| SM-11 | Duplicate synchronizers | implemented | detector | gpio_sfty_inj.det = 4 or 5 | makes one bit of the two channels differ | gpio_sfty_sts bit 4 or 5, both alarm wires, safe level | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_sync.sv:108 |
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

### Mechanisms found in the RTL

| ID | Name | State in the RTL | Evidence | Note |
|---|---|---|---|---|
| SM-01 | APB interface parity | implemented | m_gpio_bus.sv:104, m_gpio_bus.sv:127, m_gpio_bus.sv:166 |  |
| SM-02 | Configuration parity | implemented | m_gpio_pad.sv:539, m_gpio_pad.sv:559 |  |
| SM-03 | Output loopback check | implemented | m_gpio_pad.sv:403, m_gpio_pad.sv:429 |  |
| SM-04 | Pin lock with restore | implemented | m_gpio_ctrl.sv:1212, m_gpio_ctrl.sv:1265, m_gpio_ctrl.sv:1327 |  |
| SM-05 | Hardware safe state | implemented | m_gpio_pad.sv:161, m_gpio_pad.sv:186 |  |
| SM-07 | Register and control lockstep (DCLS) | implemented | m_gpio_top.sv:879, m_gpio_top.sv:926, m_gpio_dcls.sv:163 |  |
| SM-08 | Always-on lockstep (DCLS) | implemented | m_gpio_top.sv:1010, m_gpio_dcls.sv:163 |  |
| SM-09 | Pad output monitor | implemented | m_gpio_mon.sv:121, m_gpio_mon.sv:151, m_gpio_mon.sv:200 |  |
| SM-10 | Alarm block and error injection | implemented | m_gpio_alarm.sv:112, m_gpio_alarm.sv:146 |  |
| SM-11 | Duplicate synchronizers | implemented | m_gpio_sync.sv:59, m_gpio_sync.sv:81, m_gpio_sync.sv:101 |  |
| SM-14 | External clock monitors | external | - |  |
| SM-15 | External reset monitor | external | - |  |
| SM-16 | External start-up LBIST | external | - |  |

### Answers to the mechanism candidates of the RTL scan

| ID | Answer |
|---|---|
| SC-001 | SM-10 or its status wiring |
| SC-002 | SM-07, SM-08 |
| SC-003 | SM-09; no clock or reset monitor exists in the RTL |
| SC-004 | library synchronizer cell; no alarm |
| SC-005 | injection of the detectors, gpio_sfty_inj |
| SC-006 | injection of the detectors, gpio_sfty_inj |
| SC-007 | SM-01 and SM-02 |
| SC-008 | SM-10 or its status wiring |
| SC-009 | SM-09; no clock or reset monitor exists in the RTL |
| SC-010 | injection of the detectors, gpio_sfty_inj |
| SC-011 | SM-07, SM-08 |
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
| SC-025 | SM-07, SM-08 |
| SC-026 | SM-01 and SM-02 |
| SC-027 | injection of the detectors, gpio_sfty_inj |
| SC-028 | SM-10 or its status wiring |
| SC-029 | SM-09; no clock or reset monitor exists in the RTL |
| SC-030 | injection of the detectors, gpio_sfty_inj |
| SC-031 | SM-07, SM-08 |
| SC-032 | SM-01 and SM-02 |
| SC-033 | SM-04 |
| SC-034 | SM-10 or its status wiring |
| SC-035 | SM-09; no clock or reset monitor exists in the RTL |
| SC-036 | injection of the detectors, gpio_sfty_inj |
| SC-037 | SM-07, SM-08 |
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
| m_gpio_top/u_pad/Safe request synchronizer | covered | SM-09 | - |
| m_gpio_top/u_pad/Pad mux and checks | partly covered | SM-02, SM-03, SM-09 | FM-083, FM-084, FM-092 |
| m_gpio_top/Core copy | safety mechanism | - | - |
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
| SoC fault manager | Safe request synchronizer | UNPROTECTED | one safe path at this level; SM-09 sees a wrong pad level |
| Safe request synchronizer | Pad mux and checks | UNPROTECTED | one safe path at this level; SM-09 sees a wrong pad level |
| Pad mux and checks | Pads and board | SM-03 |  |

## 7. Dependent failure analysis

The two copies share the clock, the supply and the layout. No measurement of this analysis covers these causes; they rest on the SoC monitors and on the physical separation (AOU-04, AOU-05, AOU-07, AOU-13).

| ID | Class | Initiator | Redundancy | Elements | Coupling | Avoid or control | Mechanisms | Measure checked against the same initiator | Verification | Result |
|---|---|---|---|---|---|---|---|---|---|---|
| DFI-01 | clock source and tree | Common clock | SM-07, SM-08, SM-09 | main logic and copies | one clock feeds both | copies run 2 cycles late; clock monitor SM-14 (AOU-04) | - | - | stop and slow each clock in the SoC test | open until the integrator confirms AOU-04 |
| DFI-02 | reset | Common reset | SM-07, SM-08 | main logic and copies | one reset input | own reset synchronizer for each copy, compared with the main one; reset monitor SM-15 (AOU-05) | - | - | fault injection in all reset synchronizers | every injected reset fault that changed an output raised an alarm; reset source open (AOU-05) |
| DFI-03 | supply voltage | Supply and temperature | SM-07, SM-08, SM-09, SM-11 | IP and all its mechanisms | one supply | SoC supply and temperature monitor (AOU-07) | - | - | SoC test of the monitors | open until the integrator confirms AOU-07 |
| DFI-04 | short circuit between signals | Placement | SM-07, SM-08, SM-09, SM-11 | main logic and copies | neighbouring cells | spacing and preserved instances (AOU-13) | - | - | distance check in the layout | open, no layout |
| DFI-05 | shared bus or resource | Shared comparator and alarm | SM-07, SM-08, SM-09, SM-11 | all detectors | one alarm block, one comparator in each clock domain | two alarm wires with own flops; self-test of each detector | - | - | fault injection with the self-test | measured, see section FMEDA |
| DFI-06 | common configuration | Shared settings | SM-09, SM-11 | monitor and pad logic | one setting selects the watched pins (gpio_sfty_pin) | the register is inside the lockstep; writes need a key | - | - | simulation of the key, fault injection in u_csr | no undetected fault found |
| DFI-07 | test and debug logic | Test logic | SM-07, SM-08, SM-09, SM-11 | whole IP | scan mode active in operation | scan mode locked by the SoC (AOU-07) | - | - | review of the SoC test control | open until the integrator confirms AOU-07 |
| DFI-08 | clock glitch | Clock glitch | SM-07, SM-08 | main logic and copies | one short clock pulse reaches both | 2 cycles of delay: the same pulse hits different states; SM-14 | - | - | glitch injection in the SoC | open, no glitch was injected |
| DFI-09 | latch-up or local heating | Latch-up | SM-07, SM-08, SM-09, SM-11 | main logic and copies | shared substrate and wells | spacing (AOU-13), latch-up rules of the library, supply monitor (AOU-07) | - | - | physical verification | open, no layout |

## 8. FMEDA results

### Result with other ways of counting

The method counts the hardware of the mechanisms in the total failure rate. This raises the percentage, because a fault in a copy cannot violate a goal alone. The second row counts only the hardware of the GPIO itself. The gates use the first row. Bold values miss the limit of ASIL B (90 %, 90 %, 60 %). Each value is that of the weakest goal, cut and not rounded.

| Case | SPFM permanent | SPFM transient | LFM |
|---|---|---|---|
| As counted by the method | 99.43 % | 99.25 % | 93.41 % |
| GPIO hardware only | 98.87 % | 98.17 % | 98.54 % |
| Bus host does not check the response parity (AOU-12 not met) | 99.36 % | 99.25 % | 93.44 % |
| Direct readback flops not used by any safety pin (AOU-09), counted as safe | 99.52 % | 99.38 % | 93.41 % |
| SM-16 finds 80 % instead of 90 % | 99.43 % | 99.25 % | 87.02 % |
| SM-16 finds 60 % | 99.43 % | 99.25 % | 75.64 % |
| No SM-14 to SM-16 in the SoC | 99.43 % | 99.25 % | 70.66 % |

All four goals together in one sum, which the gates do not use: 99.38 % permanent and 98.89 % transient.

### Measured faults

Faults with a wrong output, given as: alarm / only the response parity at the host / not detected. The reaction from the alarm to the pads was cut, so a wrong pad is a real failure and not the safe level.

| Part | Permanent | Transient |
|---|---|---|
| Registers u_csr | 1118 / 0 / 0 | 525 / 0 / 0 |
| Pin control u_ctrl | 2782 / 0 / 0 | 96 / 0 / 0 |
| Capture u_cap | 371 / 0 / 0 | 23 / 0 / 0 |
| Always-on logic u_aon | 1265 / 0 / 0 | 63 / 0 / 0 |
| Bus reset synchronizer | 3 / 0 / 0 | 4 / 0 / 0 |
| AON reset synchronizers | 11 / 0 / 0 | 10 / 0 / 0 |
| Synchronizers to the bus clock, first channel | 46 / 0 / 0 | 0 / 0 / 0 |
| Synchronizers to the bus clock, second channel | 158 / 0 / 0 | 0 / 0 / 1 |
| Synchronizers to the AON clock, first channel | 113 / 0 / 0 | 0 / 0 / 1 |
| Synchronizers to the AON clock, second channel | 135 / 0 / 0 | 0 / 0 / 2 |
| Pad mux | 324 / 0 / 0 | - |
| Pad function selection | 63 / 0 / 0 | 28 / 0 / 1 |
| Safe control | 18 / 0 / 0 | 5 / 0 / 1 |
| Alternate input gates | 0 / 0 / 32 | - |
| Direct readback flops | 0 / 0 / 16 | 0 / 0 / 0 |
| Bus response and access gate | 122 / 96 / 4 | 4 / 0 / 2 |

- **Direct readback flops** have no check. They matter only for pins with `gpio_sync_en` = 0, which AOU-09 excludes for safety inputs. The model still counts them as undetected.
- **Alternate input gates** have no check at ASIL B; SM-17 exists at level 2 only.
- **Few faults, low bound:** a part with four detected faults and none missed gets only 51 %. The low values of the reset and safe control rows come mainly from this, not from missed faults.

### Self-test

Stuck-at faults that the software self-test finds in the check logic:

| Part | Found |
|---|---|
| Alarm block | 441 of 540 |
| Comparator of the bus clock | 2195 of 3902 |
| Comparator of the AON clock | 253 of 900 |
| Pad monitor | 329 of 656 |
| AON copy | 402 of 2310 |

The self-test finds 82 % of the faults in the alarm block. It reaches only part of the comparators, because it cannot make each compared bit differ. SM-16 has to find the rest.

### Inputs

- **Shares:** pad and bus logic from the netlist, by the outputs that each cell can reach. Shares inside the other blocks are estimates; one coverage applies to all modes of such a block, so they hardly matter.
- **Safe faults:** none are claimed. Many injected faults had no effect in the test, but another test could show an effect.
- **Synchronizer upsets:** nearly all have no effect, because the logic waits for both channels. Their coverage is the share of all upsets that caused no undetected wrong output.

Limits for ASIL B: SPFM >= 90 %, LFM >= 60 %, PMHF < 10 FIT (10 % share of the item target).

Selected configuration, failure modes ranked by residual failure rate:

| Row | Block | Type | Failure mode | Lambda (FIT) | DC RF | Residual (FIT) |
|---|---|---|---|---|---|---|
| FM-092 | PADL | transient | Bit wrong or stuck | 0.01200 | 0.00 % | 0.012000 |
| FM-037 | AONL | transient | Counter or prescaler wrong or stuck | 0.14127 | 94.25 % | 0.008123 |
| FM-024 | CTRLL | transient | Copy bit wrong, or restore of a good field | 0.16378 | 96.15 % | 0.006306 |
| FM-125 | AONS2 | transient | Level wrong, late or stuck | 0.21700 | 98.10 % | 0.004123 |
| FM-008 | CSR | transient | Count bit wrong or stuck | 0.52864 | 99.27 % | 0.003859 |
| FM-039 | AONL | transient | Wake status or request wrong | 0.05729 | 94.25 % | 0.003294 |
| FM-036 | AONL | transient | Level wrong or stuck | 0.05023 | 94.25 % | 0.002888 |
| FM-086 | PADL | transient | Selection bit wrong | 0.01680 | 82.82 % | 0.002886 |
| FM-009 | CSR | transient | Setting bit wrong or stuck | 0.34485 | 99.27 % | 0.002517 |
| FM-028 | CTRLL | transient | Edge or level missed or false | 0.06334 | 96.15 % | 0.002438 |
| FM-048 | CAP | transient | Word wrong | 0.01425 | 85.68 % | 0.002041 |
| FM-090 | PADL | transient | Hold flag or request lost | 0.00360 | 43.64 % | 0.002029 |
| FM-029 | CTRLL | transient | Output stuck, lost or false | 0.04926 | 96.15 % | 0.001897 |
| FM-026 | CTRLL | transient | Level or enable flop wrong or stuck | 0.04095 | 96.15 % | 0.001576 |
| FM-072 | AONS | transient | Setting bit wrong | 0.15615 | 99.04 % | 0.001499 |

The complete tables are in the workbook.

### Result of each safety goal (CFG-B)

| Goal | Text | ASIL | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Limits (SPFM, LFM, PMHF) | Unused allowance | Own modes controlled | Verdict | Failed gates |
|---|---|---|---|---|---|---|---|---|---|---|---|
| SG-01 | The GPIO shall not drive a pin with a wrong level, direction or source without an indication. | B | 99.93 % | 99.71 % | 93.41 % | 0.0169 | >= 90 %, >= 60 %, < 10 FIT | 83.54 % | 99.64 % | PASS | - |
| SG-02 | The GPIO shall not fail to reach or hold the safe level on request, or release it early, without an indication. | B | 99.94 % | 99.74 % | 93.43 % | 0.0148 | >= 90 %, >= 60 %, < 10 FIT | 83.58 % | 99.68 % | PASS | - |
| SG-03 | The GPIO shall not deliver a wrong pin level, captured word or edge count without an indication. | B | 99.43 % | 99.25 % | 94.27 % | 0.0521 | >= 90 %, >= 60 %, < 10 FIT | 85.69 % | 99.16 % | PASS | - |
| SG-04 | The GPIO shall not lose, delay or falsely create an enabled event without an indication. | B | 99.61 % | 99.38 % | 94.12 % | 0.0413 | >= 90 %, >= 60 %, < 10 FIT | 85.31 % | 99.28 % | PASS | - |

Each safety goal is judged on its own and the weakest one decides. A goal counts all failure modes of the blocks that can violate it; modes without effect on it are safe faults. `Own modes controlled` leaves these safe faults out: a low value next to a PASS means that the logic of this goal is weak and only small compared with its blocks. `Unused allowance` is the part of the permitted uncovered failure rate that is still free.

### Result of each block (CFG-B)

A block without protection stays visible here, also when the total passes.

| Block | Name | SPFM perm. | SPFM trans. | Residual (FIT) | Part of all residual | Note |
|---|---|---|---|---|---|---|
| PADL | Pad mux and checks | 95.41 % | 89.07 % | 0.020153 | 26.35 % | below the target |
| CTRLL | u_ctrl and agreement logic | 99.86 % | 96.15 % | 0.014846 | 19.41 % | - |
| AONL | u_aon | 99.69 % | 94.25 % | 0.014618 | 19.11 % | - |
| CSR | u_csr | 99.66 % | 99.29 % | 0.009227 | 12.06 % | - |
| AONS2 | u_sync_lvl, u_sync_wake, second | 97.23 % | 98.10 % | 0.004267 | 5.57 % | mechanism, counted in the LFM |
| CAP | u_cap | 98.97 % | 85.68 % | 0.004094 | 5.35 % | below the target |
| AONS | u_sync_lvl, u_sync_wake, first | 96.71 % | 99.04 % | 0.002492 | 3.25 % | - |
| CTRLS | u_sync_apb, first channel | 92.29 % | 98.34 % | 0.002097 | 2.74 % | - |
| CTRLS2 | u_sync_apb, second channel | 97.62 % | 98.52 % | 0.001537 | 2.00 % | mechanism, counted in the LFM |
| RSTS | Reset synchronizers | 67.40 % | 67.52 % | 0.001503 | 1.96 % | below the target |
| TOPL | Bus logic u_bus | 97.76 % | 90.45 % | 0.001073 | 1.40 % | - |
| PADS1 | Safe request synchronizer | 82.41 % | 43.64 % | 0.000568 | 0.74 % | weak |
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
| As modelled | 99.43 % | 99.25 % | 93.41 % | 0.0521 | SG-01 | PASS |
| Equal shares for all failure modes of a block | 98.78 % | 99.09 % | 93.63 % | 0.0646 | SG-01 | PASS |
| No safe faults | 99.43 % | 99.25 % | 93.41 % | 0.0521 | SG-01 | PASS |
| All base failure rates doubled | 99.43 % | 99.25 % | 93.41 % | 0.1043 | SG-01 | PASS |

Coverage of one mechanism that may be lost, as a fraction of its value, while every gate still passes. A mechanism that decides the verdict needs evidence first:

| Mechanism | Name | Coverage that may be lost | Meaning | Coverage method |
|---|---|---|---|---|
| SM-07 | Register and control lockstep (DCLS) | 42.06 % | - | fault_injection |
| SM-11 | Duplicate synchronizers | 97.75 % | - | fault_injection |
| SM-01 | APB interface parity | none is needed | - | fault_injection |
| SM-02 | Configuration parity | none is needed | - | expert |
| SM-03 | Output loopback check | none is needed | - | expert |
| SM-04 | Pin lock with restore | none is needed | - | expert |
| SM-05 | Hardware safe state | none is needed | - | expert |
| SM-08 | Always-on lockstep (DCLS) | none is needed | - | fault_injection |
| SM-09 | Pad output monitor | none is needed | - | fault_injection |
| SM-10 | Alarm block and error injection | none is needed | - | expert |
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

The added area is 123 % of the functional logic of the same build. That logic already contains the difference filters of the synchronizers; compared with the build of level 0 the total grows by about 152 %.

| Config | Name | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Verdict | Failed gates | Weakest goal | Worst row | At integration | Element alone |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| CFG-0 | No mechanism | 31.33 % | 30.33 % | 83.28 % | 1.8114 | 0.00 % | 64.3 | FAIL (estimate) | SPFM permanent, SPFM transient | SG-03 | FM-008 | - | same |
| CFG-1 | PARA_ASIL_TARGET = 0 | 31.64 % | 30.35 % | 90.76 % | 1.8105 | 0.00 % | 74.3 | FAIL (estimate) | SPFM permanent, SPFM transient | SG-03 | FM-008 | SM-14, SM-15, SM-16 | FAIL (estimate), 74.3 |
| CFG-B | As built, level 1 | 99.43 % | 99.25 % | 93.41 % | 0.0521 | 123.16 % | 92.8 | PASS (estimate) | - | SG-01 | FM-092 | SM-14, SM-15, SM-16 | PASS (estimate), 92.8 |
| CFG-BN | As built, SoC part missing | 99.43 % | 99.25 % | 70.66 % | 0.0521 | 123.16 % | 92.8 | PASS (estimate) | - | SG-01 | FM-092 | - | same |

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
| CFG-B | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-14, SM-15, SM-16 | PARA_ASIL_TARGET = 1, with the SoC part |
| CFG-BN | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11 | when the integrator leaves out SM-14 to SM-16 |

### Least hardware for ASIL B

Designs that reach every gate:

| Design | Aim | Mechanisms | Area | Latency (cycles) | Unused allowance | Weakest goal | Verdict | Proof |
|---|---|---|---|---|---|---|---|---|
| Selected: CFG-B | choice of the user | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-14, SM-15, SM-16 | 123.16 % | 0 | 83.54 % | SG-01 | PASS | - |
| Smallest area | least added area that passes | SM-07, SM-10, SM-11 | 102.06 % | 0 | 30.17 % | SG-01 | PASS | proven minimum |
| Balanced | least added area that keeps 25 % of every allowance unused | SM-07, SM-10, SM-11 | 102.06 % | 0 | 30.17 % | SG-01 | PASS | proven minimum |
| Largest margin | largest margin that was found | SM-07, SM-08, SM-09, SM-10, SM-11, SM-16 | 123.16 % | 0 | 83.67 % | SG-01 | PASS | best found |

The search obeys every gate of every goal, the fault tolerant time, the alarm path, `requires` and `excludes`, the measures against dependent failures, and the limits in `optimize`. It cannot know a reason that is missing in the model: a mechanism that serves availability, debug or a customer requirement belongs in `optimize.must`.

What each mechanism of CFG-B buys:

| Mechanism | Name | Added kgate | Latency (cycles) | Power | Verification effort | Residual FIT it removes | FIT per kgate | What fails without it |
|---|---|---|---|---|---|---|---|---|
| SM-07 | Register and control lockstep (DCLS) | 72.22 | 0 | low | done in simulation, see dv_spec | 1.540658 | 0.021333 | SPFM permanent, SPFM transient, SM-09 needs it |
| SM-08 | Always-on lockstep (DCLS) | 13.24 | 0 | low | done in simulation, see dv_spec | 0.254874 | 0.019255 | extra: without it the wake-up path has no check |
| SM-11 | Duplicate synchronizers | 3.80 | 0 | low | done in simulation, see dv_spec | 0.326902 | 0.085936 | SM-07 needs it, SM-08 needs it |
| SM-09 | Pad output monitor | 2.69 | 0 | low | done in simulation, see dv_spec | 0.009525 | 0.003542 | extra: the lockstep ends before the pad mux |
| SM-10 | Alarm block and error injection | 0.99 | 0 | low | done in simulation, see dv_spec | 0.000000 | 0.000000 | SM-07 needs it, SM-08 needs it, SM-09 needs it, alarm path |
| SM-01 | APB interface parity | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000922 | no gates | extra: the error answer blocks a bad access |
| SM-02 | Configuration parity | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: watches the pad settings in the main logic |
| SM-03 | Output loopback check | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: the only check that reaches the pad |
| SM-04 | Pin lock with restore | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: protects locked settings against software |
| SM-05 | Hardware safe state | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: the reaction itself |
| SM-14 | External clock monitors | 0.00 | 0 | low | by the integrator | 0.000000 | no gates | extra: common cause: clock |
| SM-15 | External reset monitor | 0.00 | 0 | low | by the integrator | 0.000000 | no gates | extra: common cause: reset |
| SM-16 | External start-up LBIST | 0.00 | 0 | low | by the integrator | 0.000000 | no gates | extra: latent faults |

## 10. Verification and fault injection plan

The campaigns ran on 2026-12-29 on a generic gate netlist of the 8-pin build (CFG-ASILB). Every gate and flop of the functional blocks was tested with both stuck-at faults; u_csr and the copies by random samples. The sample sizes were fixed before the run. The script is `verification_v2/scripts/run_fi.py`, the results are in `verification_v2/logs/fault_injection_summary.csv`.

An earlier campaign, which `verification_v2/dv_spec.md` reported until 2026-12-29, counted pins that the alarm itself had put into the safe state as wrong outputs. It showed too many detected faults. None of its values is used here.

The coverage values do not contain faults in the clock tree, in the reset source, in the supply, or between wires.

| ID | Target | Fault model | Level | Mechanism | Faults / fault list | Faults needed | Confidence | Workload | Observation points | Diagnostic points | Window (ms) | Pass criterion | Measured coverage |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| FI-01 | u_csr, u_ctrl, u_cap, bus reset | stuck-at 0 and 1 | netlist | SM-07 | 7910 / 7910 | 367 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | u_csr: random sample of 2000, size fixed before the run; other blocks: every fault of the list | 100.00 %, lower bound 99.91 % |
| FI-02 | u_aon, AON resets | stuck-at 0 and 1 | netlist | SM-08 | 2332 / 2332 | 330 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 99.69 % |
| FI-03 | pad mux and selection, safe control | stuck-at 0 and 1 | netlist | SM-09 | 410 / 410 | 199 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 99.06 % |
| FI-04 | first synchronizers AONS | stuck-at 0 and 1 | netlist | SM-11 | 2252 / 2252 | 329 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 96.71 % |
| FI-05 | first synchronizers CTRLS | stuck-at 0 and 1 | netlist | SM-11 | 832 / 832 | 264 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 92.29 % |
| FI-06 | second synchronizers AONS2 | stuck-at 0 and 1 | netlist | SM-11 | 380 / 292 | 167 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | random sample, size fixed before the run | 100.00 %, lower bound 97.23 % |
| FI-07 | second synchronizers CTRLS2 | stuck-at 0 and 1 | netlist | SM-11 | 380 / 112 | 87 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | random sample, size fixed before the run | 100.00 %, lower bound 97.62 % |
| FI-08 | bus response and access gate | stuck-at 0 and 1 | netlist | SM-01 | 298 / 298 | 169 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n or the response parity at the bus host | 0.018 | every fault of the list once | 98.19 %, lower bound 95.45 % |
| FI-09 | u_csr, u_ctrl, u_cap, bus reset | bit flip in a flop | netlist | SM-07 | 2318 / 2318 | 330 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | u_csr: random sample of 1726, size fixed before the run; other blocks: every fault of the list | 100.00 %, lower bound 99.41 % |
| FI-10 | u_aon, AON resets | bit flip in a flop | netlist | SM-08 | 356 / 356 | 186 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every flop at least twice at random times | 100.00 %, lower bound 95.00 % |
| FI-11 | pad mux and selection, safe control | bit flip in a flop | netlist | SM-09 | 40 / 40 | 37 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every flop at least twice at random times | 94.28 %, lower bound 81.39 % |
| FI-12 | first synchronizers AONS | bit flip in a flop | netlist | SM-11 | 592 / 592 | 234 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; every flop at least twice at random times | 99.83 %, lower bound 99.04 % |
| FI-13 | first synchronizers CTRLS | bit flip in a flop | netlist | SM-11 | 228 / 228 | 144 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; every flop at least twice at random times | 100.00 %, lower bound 98.34 % |
| FI-14 | second synchronizers AONS2 | bit flip in a flop | netlist | SM-11 | 380 / 146 | 106 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; random sample, size fixed before the run | 99.47 %, lower bound 98.10 % |
| FI-15 | second synchronizers CTRLS2 | bit flip in a flop | netlist | SM-11 | 380 / 56 | 49 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; random sample, size fixed before the run | 99.73 %, lower bound 98.52 % |
| FI-16 | bus response and access gate | bit flip in a flop | netlist | SM-01 | 6 / 6 | 6 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n or the response parity at the bus host | 0.018 | every flop at least twice at random times | 66.66 %, lower bound 29.99 % |

The coverage counts detected faults against all dangerous faults; safe faults are left out. The model may claim at most the lower bound.

## 11. Open issues

| ID | Issue | Owner | Impact |
|---|---|---|---|
| OI-01 | Foundry failure rates and a library synthesis are missing. | integrator | all FIT values and the area are estimates |
| OI-02 | The mode shares inside u_ctrl, u_aon, u_cap and the synchronizers are estimates; those of the pad and bus logic come from the netlist. | safety engineer | small: one measured coverage applies to all modes of a block |
| OI-03 | The campaigns used the 8-pin build, one workload with two seeds and a zero-delay netlist of generic gates. | verification | coverage must be confirmed with the final library netlist and the pin count of the product |
| OI-04 | Specification section 12 says only that a configuration error is reported; it does not say that the reference reloads after an error, so an error is reported once. | designer | software may clear the error without repair |
| OI-05 | SM-14 and SM-15 have no FMEDA row: the failure rate of clock and reset sources is outside the IP. They act on common causes (DFI-01, DFI-02). | integrator | no effect on the metrics, needed for the lockstep argument |
| OI-06 | Bit flips in small groups (pad selection, safe control, resets) gave few dangerous faults, so their lower bounds are low although almost all were detected. | verification | pessimistic; more flips can raise the bound |
| OI-07 | Upsets in combinational logic were not injected and have no failure rate in the model. | safety engineer | transient failure rate is too low if pulses are captured often |
| OI-08 | The size of the 32-pin build was measured before the last small change of the pad logic, which removed 12 cells. | designer | none on the verdict |
| OI-09 | The sizes and the measured fault coverage are from the RTL before the fixes of BUG-019 to BUG-021 (2026-12-29). They add a ready flag, a synchronizer and a compare delay to the check logic (about 9 flops). | verification | expected to be small, not measured; repeat the fault injection before sign-off |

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
| REC-08 | should | The configuration parity loads its reference again after an error, so an error is reported once, and it does not cover gpio_out or the lock copies. | Keep the reference until software writes the register, and add gpio_out. SM-07 makes this unnecessary for ASIL B and D. | SM-02, SM-04 | Pad mux and checks, u_ctrl and agreement logic | not visible in the metrics | Accept it and rely on SM-07. | Flip one stored bit, clear the status, and check that the error returns. | proposed |
| REC-09 | should | The loopback check has no error injection, so a dead check is found only by the SoC self-test. | Add an injection that inverts the compared pad level of one pin. | SM-03 | Pad mux and checks | not visible in the metrics | Test with an external short at production only. | Inject and check gpio_ochk_sts. | done |
| REC-10 | should | The parity injection acts only on read data (m_gpio_top.sv:1041); the request checker cannot be tested by software. | Add an injection that inverts one received check bit. | SM-01 | Bus logic u_bus | not visible in the metrics | The bus host sends a wrong check bit, if it can. | Inject and check PSLVERR and gpio_par_sts. | done |
| REC-13 | should | Measured alarm coverage of the bus logic without a second copy is low at ASIL B; the result needs the parity check of the host (AOU-12). | If the host cannot check the response parity, build with PARA_ASIL_TARGET = 2, which has the second bus logic. | SM-01 | Bus logic u_bus | not visible in the metrics | Software reads back each safety setting; this does not protect status reads. | campaign on u_bus | proposed |

### Effect of further mechanisms

Start: CFG-B As built, level 1

| SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Failed gates |
|---|---|---|---|---|---|---|
| 99.43 % | 99.25 % | 93.41 % | 0.0521 | 123.16 % | 92.8 | none |

CFG-B reaches every gate (estimate).

Largest residual failure modes that remain at the end of the path:

| Row | Block | Type | Failure mode | DC RF | Residual (FIT) |
|---|---|---|---|---|---|
| FM-092 | Pad mux and checks | transient | Bit wrong or stuck | 0.00 % | 0.012000 |
| FM-037 | u_aon | transient | Counter or prescaler wrong or stuck | 94.25 % | 0.008123 |
| FM-024 | u_ctrl and agreement logic | transient | Copy bit wrong, or restore of a good field | 96.15 % | 0.006306 |
| FM-125 | u_sync_lvl, u_sync_wake, second | transient | Level wrong, late or stuck | 98.10 % | 0.004123 |
| FM-008 | u_csr | transient | Count bit wrong or stuck | 99.27 % | 0.003859 |
| FM-039 | u_aon | transient | Wake status or request wrong | 94.25 % | 0.003294 |
| FM-036 | u_aon | transient | Level wrong or stuck | 94.25 % | 0.002888 |
| FM-086 | Pad mux and checks | transient | Selection bit wrong | 82.82 % | 0.002886 |

## 13. Systematic faults and freedom from interference

Open items need an owner in the project before a safety case can use this analysis.

Random hardware metrics say nothing about design errors. These activities control them:

| Activity | Status | Evidence or reason | Owner |
|---|---|---|---|
| Requirements are traced to design and tests | done | specification sections 4 and 19 | - |
| Robust design principles are kept: synchronous, modular, defined after reset | open | - | designer |
| RTL coding rules are checked | done | RTL rule check of rtl_v2: PASS | - |
| Lint is clean or every finding is explained | done | parameter check with Icarus and Verilator lint, verification_v2/dv_spec.md | - |
| Clock domain crossings are reviewed | open | - | designer: review of 2026-12-26 is older than the safety logic |
| Reset domain crossings are reviewed | open | - | designer: review of 2026-12-26 is older than the safety logic |
| Third-party macros are validated and used within their constraints | open | - | designer |
| Functional verification covers every requirement | done | verification_v2/dv_spec.md: 548 of 548 runs, 29 of 29 planted faults found; engineer sign-off open | - |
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
| Versions of specification, RTL, model and evidence are recorded | done | git, commit 5e2bec2 | - |
| Confidence in the tools is assessed | open | - | safety engineer: no tool qualification |

### Redundancy in the netlist

An equivalence check does not find a merged copy; the cells have to be counted in the netlist.

| ID | Mechanism | Kept through synthesis, test insertion and layout by |
|---|---|---|
| SM-07 | Register and control lockstep (DCLS) | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-08 | Always-on lockstep (DCLS) | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-09 | Pad output monitor | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-11 | Duplicate synchronizers | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |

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
