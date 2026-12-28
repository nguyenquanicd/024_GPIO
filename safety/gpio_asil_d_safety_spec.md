# GPIO_ASIL_D Safety Specification

| Item | Value |
|---|---|
| Version / date | 0.2 / 2026-12-27 |
| Target | ASIL D |
| Source specification | VLSIT_GPIO_HDS 2.0 and RTL of commit b279336 |
| Development | SEooC |
| Selected configuration | CFG-D ASIL D set |
| Result | PASS (estimate), score 92.9 |
| Credited mechanisms at integration | SM-14, SM-15, SM-16 |
| Evidence level | ESTIMATE |
| Diagrams | gpio_asil_d_safety.drawio |
| FMEDA workbook | gpio_asil_d_fmeda.xlsx |

> This document supports an ISO 26262:2018 safety case. It is not a certificate, a confirmation review or a functional safety assessment. Failure rates or coverages are assumptions, so the verdict compares configurations and is not sign-off evidence.

## Tóm tắt tiếng Việt (Vietnamese summary)

**Kết quả là ước tính, chưa phải bằng chứng sign-off.** RTL hiện tại không đạt ASIL B hay ASIL D: SPFM chỉ khoảng 16 % (lỗi vĩnh viễn) và 15 % (lỗi thoáng qua). **Báo cáo này xét ASIL D (CFG-D, `PARA_ASIL_TARGET` = 2): đạt nhưng sát ngưỡng**, 99,3 % lỗi vĩnh viễn và 99,5 % lỗi thoáng qua so với ngưỡng 99 %.

**Hai cơ chế được duyệt thêm ngày 2026-12-27:** SM-11 cho ASIL B và SM-17 cho ASIL D. Bộ đầu tiên cho ASIL D (CFG-D0) chỉ đạt 98,9 %, dưới ngưỡng 99 %.

**Nếu chỉ tính phần cứng của GPIO** (không tính mạch an toàn thêm vào), ASIL B vẫn đạt (97,1 % và 98,8 %), còn ASIL D không đạt (98,6 % và 98,9 %). ASIL D cũng không đạt nếu lockstep chỉ bắt được 97 % lỗi thay vì 99 %.

**Việc bắt buộc của người tích hợp SoC:** giám sát clock (SM-14), giám sát reset (SM-15) và LBIST khi khởi động (SM-16) nằm ngoài IP. Nếu thiếu, kết quả đạt hay không đạt theo số liệu không đổi (CFG-BN, CFG-DN), nhưng một lỗi clock hoặc reset có thể làm sai cả hai bản lockstep.

**Lockstep:** hai vùng, mỗi vùng chỉ một miền clock, không có synchronizer bên trong.

**Rủi ro chính:**

1. Tỉ lệ lỗi là số giả định, độ bao phủ lấy theo cách hiểu thông thường của tiêu chuẩn, chưa tiêm lỗi thật.
2. Các cơ chế SM-06 đến SM-13, SM-17 và tham số `PARA_ASIL_TARGET` chưa có trong RTL.
3. Diện tích tăng khoảng 116 % cho ASIL B và 120 % cho ASIL D.
4. Cảnh báo của RTL hiện tại dùng chung `o_int_sys` với sự kiện thường và bị tắt sau reset (REC-04).

## 1. Scope and element description

The analysed design is the complete RTL of `rtl_v2` at commit b279336 with all options on and 32 pins. The 16-pin build CFG-SAFE16 is compared in the FMEDA section. The GPIO is a Safety Element out of Context: goals, FTTI and safe states are assumed. No RTL was changed.

This is the first safety analysis of the IP, so there is no earlier model to compare with.

This analysis describes the RTL below `m_gpio_top` (79 files, inventory `m_gpio_top_rtl_inventory.json`). Blocks, sizes and mechanisms come from the RTL; CFG-1 is the design as built.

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
| PARA_SYNC_STAGES | 2 |

| Block | Name | Parent | Function | Gates | Flops | Memory bits | Safety related |
|---|---|---|---|---|---|---|---|
| HOST | Bus host and DMA | - | reads and writes registers, serves DMA | - | - | - | external |
| PADS | Pads and board | - | pad cells, sensors, actuators | - | - | - | external |
| SOCF | SoC fault manager | - | collects alarms, raises the safe request | - | - | - | external |
| PERI | Peripherals | - | alternate functions behind the pad mux | - | - | - | external |
| TOP | m_gpio_top | - | GPIO 2.0 | - | - | - | yes |
| TOPL | APB parity and response | TOP | bus parity check, error response, read parity | 509 | 21 | 0 | yes |
| RSTS | Reset synchronizers | TOP | reset synchronizers of both clocks and the wake-up handshake | 62 | 9 | 0 | yes |
| CSR | u_csr | TOP | all registers, counters, interrupt status | 35268 | 2462 | 0 | yes |
| CTRL | u_ctrl | TOP | register-clock control | - | - | - | yes |
| CTRLS | Synchronizers to the bus clock | CTRL | pad readback, filtered levels, wake status | 1188 | 198 | 0 | yes |
| CTRLL | Control logic | CTRL | pad flops, lock, events, interrupts, counters, DMA | 13700 | 601 | 0 | yes |
| CAP | u_cap | TOP | parallel capture with buffer and DMA request | 637 | 59 | 0 | yes |
| AON | u_aon | TOP | always-on input path | - | - | - | yes |
| AONS | Synchronizers to the AON clock | AON | pad levels and settings | 2604 | 434 | 0 | yes |
| AONL | Filter, debounce, wake-up | AON | glitch filter, debounce, wake detector | 4616 | 323 | 0 | yes |
| PAD | u_pad | TOP | pad boundary logic | - | - | - | yes |
| PADS1 | Safe request synchronizer | PAD | request to the bus clock for hold and status | 12 | 2 | 0 | yes |
| PADL | Pad mux and checks | PAD | function mux, safe override, loopback and parity check | 6934 | 325 | 0 | yes |
| REGPAR | Register parity bits | TOP | one parity bit for each 32 register bits | 6500 | 77 | 0 | yes |
| LSA | Second copy, bus clock | TOP | copy of u_csr, control logic and u_cap, 2 cycles late | 49593 | 3120 | 0 | yes |
| LSAC | Compare and delay, bus clock | TOP | 2-cycle delay of about 170 inputs and 520 outputs, comparator | 10100 | 1380 | 0 | yes |
| LSN | Second copy, AON clock | AON | copy of filter, debounce and wake-up, 2 cycles late | 4616 | 323 | 0 | yes |
| LSNC | Compare and delay, AON clock | AON | 2-cycle delay of 217 inputs and 70 outputs, comparator | 3690 | 574 | 0 | yes |
| PMON | Pad output monitor | PAD | second pad mux fed by the copy, compare of level and enable | 1700 | 20 | 0 | yes |
| ALM | Alarm block | TOP | sticky alarms, two-wire output, keyed error injection, safe reaction | 900 | 80 | 0 | yes |
| AONS2 | Second synchronizers, AON | AON | second synchronizer for each bit, agreement logic | 3740 | 434 | 0 | yes |
| CTRLS2 | Second synchronizers, bus clock | CTRL | second synchronizer for each bit, agreement logic | 1600 | 200 | 0 | yes |
| TOPL2 | Second bus logic | TOP | copy of the bus parity and response logic, comparator | 700 | 21 | 0 | yes |
| SAFE2 | Second safe-state path | PAD | second synchronizer, hold flag and safe override | 800 | 8 | 0 | yes |
| PMON2 | Alternate input monitor | PAD | second input gate and compare for 64 signals | 900 | 4 | 0 | yes |

## 2. Assumptions and Assumptions of Use

| ID | Topic | Status | Assumption |
|---|---|---|---|
| AOU-01 | Safety goals | open | The goals, the FTTI of 10 ms and the safe states are assumed; the integrator confirms them for the item. An unneeded safe state is an availability problem only. |
| AOU-02 | Failure rates | open | The failure rates are assumed values, not foundry data, and the GPIO gets 10 % of the item failure budget over 10 000 h. Replace them before any use as evidence. |
| AOU-03 | Timing | open | Detection may use half of the FTTI. The programmed debounce time comes on top, up to about 157 ms. |
| AOU-04 | Clocks | open | The SoC monitors both clocks for stop and wrong frequency: coverage 90 %, detection within 1 ms, tested at start-up. |
| AOU-05 | Resets | open | The SoC monitors both reset inputs for an unintended or missing reset: coverage 90 %, detection within 1 ms, tested at start-up. |
| AOU-06 | Self-test | open | The SoC runs a logic self-test with at least 90 % stuck-at coverage at each start, before the pins are used. |
| AOU-07 | Supply, temperature, scan | open | The SoC monitors supply and temperature, and scan mode is locked in operation. |
| AOU-08 | Outside the GPIO | open | Pads, board, sensors and the data of alternate functions are outside; the GPIO is responsible only for their routing. |
| AOU-09 | Safety inputs | open | Pins with a safety function use gpio_sync_en = 1, because the direct readback path cannot be protected. |
| AOU-10 | Safety outputs | open | Software sets gpio_safe_en for each safety output, locks it, and switches on the loopback check; only this check reaches the pad. |
| AOU-11 | Alarm | open | The SoC evaluates both wires of o_safety_alarm_p/n, and each start-up runs the error injection sequence. |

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
| SG-01 | The GPIO shall not drive a pin with a wrong level, direction or source without an indication. | D | assumed | Safety pins at the programmed safe level, alarm raised | 10 | MF-01, MF-02 |
| SG-02 | The GPIO shall not fail to reach or hold the safe level on request, or release it early, without an indication. | D | assumed | Safety pins at the programmed safe level, alarm raised | 10 | MF-03, MF-04 |
| SG-03 | The GPIO shall not deliver a wrong pin level, captured word or edge count without an indication. | D | assumed | Alarm raised, data treated as invalid | 10 | MF-05, MF-06 |
| SG-04 | The GPIO shall not lose, delay or falsely create an enabled event without an indication. | D | assumed | Alarm raised | 10 | MF-07, MF-08, MF-09 |

## 5. Safety requirements

### Functional safety requirements (FSR)

| ID | Requirement | ASIL | Parents | Allocated to | Verification |
|---|---|---|---|---|---|
| FSR-01 | A wrong pin level, direction or source shall be detected and the safety pins shall reach the safe level within the FTTI. | D | SG-01 | - | - |
| FSR-02 | The safe level shall be reached and held on request in spite of one fault. | D | SG-02 | - | - |
| FSR-03 | A wrong level, captured word or count shall be detected and indicated within the FTTI. | D | SG-03 | - | - |
| FSR-04 | A lost, late or false event shall be detected and indicated within the FTTI. | D | SG-04 | - | - |

### Technical safety requirements (TSR)

| ID | Requirement | ASIL | Parents | Allocated to | Verification |
|---|---|---|---|---|---|
| TSR-01 | Registers, control, capture and input logic shall be checked by a second copy in the same clock. | D | FSR-01, FSR-03, FSR-04 | - | - |
| TSR-02 | The final pad outputs and the alternate inputs shall be compared with an independent expected value. | D | FSR-01, FSR-03 | - | - |
| TSR-03 | The safe-state path shall have two independent channels. | D | FSR-02 | - | - |
| TSR-04 | Bus transfers and the crossings between clocks shall be protected by redundancy. | D | FSR-01, FSR-03, FSR-04 | - | - |
| TSR-05 | Each detected fault shall reach the SoC through an alarm that software cannot mask, and shall start the safe reaction. | D | FSR-01, FSR-02, FSR-03, FSR-04 | - | - |
| TSR-06 | Software shall be able to test each detector in silicon. | D | FSR-01, FSR-02, FSR-03, FSR-04 | - | - |

### Hardware safety requirements (HSR)

| ID | Requirement | ASIL | Parents | Allocated to | Verification |
|---|---|---|---|---|---|
| HSR-01 | APB interface parity: Odd parity on request and response; a bad request is blocked with an error answer. Covers the wires between the bus host and the IP. | D | TSR-04 | SM-01 | simulation and fault injection |
| HSR-02 | Configuration parity: One stored parity bit for each of eight pad setting registers, compared every cycle. | D | TSR-01 | SM-02 | simulation and fault injection |
| HSR-03 | Output loopback check: Compares the synchronized pad level with the output flop for driven GPIO pins. | D | TSR-02 | SM-03 | simulation and fault injection |
| HSR-04 | Pin lock with restore: A locked pin keeps a copy of six settings; a field that differs is restored and reported. | D | TSR-01 | SM-04 | simulation and fault injection |
| HSR-05 | Hardware safe state: i_safe_req forces the selected pins to the programmed level without a clock; an optional flag holds it. It is a reaction and detects nothing. | D | TSR-03 | SM-05 | simulation and fault injection |
| HSR-06 | Parity on all registers: One parity bit for each 32 register bits, updated on each legal write. | D | TSR-01 | SM-06 | simulation and fault injection |
| HSR-07 | Register and control lockstep (DCLS): Second copy of u_csr, the control logic and u_cap in the bus clock. Synchronizers stay outside. Inputs of the copy are 2 cycles late; main outputs are delayed only for the compare. The copy has its own reset synchronizer. | D | TSR-01 | SM-07 | simulation and fault injection |
| HSR-08 | Always-on lockstep (DCLS): Second copy of filter, debounce and wake-up in the AON clock, 2 cycles late, behind the synchronizers and with its own reset synchronizer. | D | TSR-01 | SM-08 | simulation and fault injection |
| HSR-09 | Pad output monitor: A second pad mux, fed by the SM-07 copy, gives the expected level and enable; a filtered compare with o_pad_out and o_pad_oe. | D | TSR-02 | SM-09 | simulation and fault injection |
| HSR-10 | Alarm block and error injection: Sticky alarms that software cannot mask, a two-wire output with opposite levels, keyed one-shot injection for every detector, and the automatic safe level on pins with gpio_safe_en. | D | TSR-05 | SM-10 | simulation and fault injection |
| HSR-11 | Duplicate synchronizers: Second synchronizer for each input and crossing bit. The logic takes a new level only when both agree; a lasting difference is an alarm. | D | TSR-04 | SM-11 | simulation and fault injection |
| HSR-12 | Bus logic check: Second copy of the bus parity and response logic with a comparator. | D | TSR-04 | SM-12 | simulation and fault injection |
| HSR-13 | Duplicate safe-state path: Second request path, hold flag and override; either path alone reaches the safe level, a difference is an alarm. | D | TSR-03 | SM-13 | simulation and fault injection |
| HSR-17 | Alternate input gate check: Second alternate input gate fed by the SM-07 copy with a filtered compare. | D | TSR-02 | SM-17 | simulation and fault injection |
| HSR-20 | The present test functions (gpio_par_ctrl.inj, gpio_cchk_ctrl.inj, a write to a locked pin) shall make the detector report. | D | TSR-06 | SM-01, SM-02, SM-04 | simulation |
| HSR-21 | ERR_INJ shall inject one error into the chosen detector after a key write, clear itself, and be off after reset. | D | TSR-06 | SM-06, SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-13, SM-17 | simulation of each bit, with and without the key |

## 6. Safety mechanisms

SM-01 to SM-05 exist in the RTL. SM-06 to SM-13 are proposals; SM-06 was kept only as a low-cost comparison. SM-17 came out of the FMEDA and was approved for ASIL D on 2026-12-27, together with SM-11 for ASIL B.

- **SM-01 and SM-05 cover no FMEDA row.** SM-01 protects the wires between the bus host and the IP, which are outside the analysed hardware. SM-05 is a reaction, not a detector.
- **SM-14 and SM-15 cover no FMEDA row.** They watch clock and reset sources outside the IP and act on the common causes DFI-01 and DFI-02.
- **Lockstep:** each copy holds logic of one clock only. All synchronizers stay outside, and all inputs and outputs of a copy are in its clock.
- **With `PARA_ASIL_TARGET` = 0** none of the new hardware exists and the behavior is that of the present RTL.

| ID | Name | Type | Principle | Alarm | DC RF | DC latent | FDTI + FRTI (ms) | FTTI (ms) | Coverage basis | Confidence |
|---|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | information redundancy | Odd parity on request and response; a bad request is blocked with an error answer. Covers the wires between the bus host and the IP. | PSLVERR and gpio_sraw.par_err to o_int_sys | 60.00 % | 60.00 % | 1.001 | n/a | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | literature |
| SM-02 | Configuration parity | information redundancy | One stored parity bit for each of eight pad setting registers, compared every cycle. | gpio_sraw.cfg_err to o_int_sys, maskable | 60.00 % | 60.00 % | 1.001 | 10 | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | literature |
| SM-03 | Output loopback check | output monitoring | Compares the synchronized pad level with the output flop for driven GPIO pins. | gpio_sraw.ochk to o_int_sys, maskable | 60.00 % | 60.00 % | 2 | 10 | engineering judgment: low; it compares with the pad flop, not with the register, and stops for a pin whose enable is lost | literature |
| SM-04 | Pin lock with restore | redundant register copy | A locked pin keeps a copy of six settings; a field that differs is restored and reported. | gpio_sraw.lck_viol to o_int_sys, maskable | 60.00 % | 60.00 % | 1.001 | 10 | engineering judgment: low; only locked pins, and a wrong copy replaces a good field | literature |
| SM-05 | Hardware safe state | safe-state reaction | i_safe_req forces the selected pins to the programmed level without a clock; an optional flag holds it. It is a reaction and detects nothing. | gpio_sraw.safe | 0.00 % | 0.00 % | 0.002 | n/a | reaction, no diagnostic coverage claimed | literature |
| SM-06 | Parity on all registers | information redundancy | One parity bit for each 32 register bits, updated on each legal write. | alarm block | 60.00 % | 60.00 % | 0.011 | 10 | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | literature |
| SM-07 | Register and control lockstep (DCLS) | hardware redundancy | Second copy of u_csr, the control logic and u_cap in the bus clock. Synchronizers stay outside. Inputs of the copy are 2 cycles late; main outputs are delayed only for the compare. The copy has its own reset synchronizer. | alarm block, safe level on the safety pins | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm, so it is not latent | literature |
| SM-08 | Always-on lockstep (DCLS) | hardware redundancy | Second copy of filter, debounce and wake-up in the AON clock, 2 cycles late, behind the synchronizers and with its own reset synchronizer. | alarm block | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm, so it is not latent | literature |
| SM-09 | Pad output monitor | output monitoring | A second pad mux, fed by the SM-07 copy, gives the expected level and enable; a filtered compare with o_pad_out and o_pad_oe. | alarm block, safe level on the safety pins | 90.00 % | 90.00 % | 0.011 | 10 | ISO 26262-5 Annex D, output monitoring; set to medium because of the filter for unsynchronized signals | literature |
| SM-10 | Alarm block and error injection | fault collection | Sticky alarms that software cannot mask, a two-wire output with opposite levels, keyed one-shot injection for every detector, and the automatic safe level on pins with gpio_safe_en. | o_safety_alarm_p/n | 0.00 % | 90.00 % | 0.011 | n/a | start-up injection test of each detector: medium for latent faults; no credit against single faults | literature |
| SM-11 | Duplicate synchronizers | hardware redundancy | Second synchronizer for each input and crossing bit. The logic takes a new level only when both agree; a lasting difference is an alarm. | alarm block | 99.00 % | 99.00 % | 0.02 | 10 | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm, so it is not latent | literature |
| SM-12 | Bus logic check | hardware redundancy | Second copy of the bus parity and response logic with a comparator. | alarm block | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm, so it is not latent | literature |
| SM-13 | Duplicate safe-state path | hardware redundancy | Second request path, hold flag and override; either path alone reaches the safe level, a difference is an alarm. | alarm block, safe level on the safety pins | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm, so it is not latent | literature |
| SM-14 | External clock monitors (at integration, AOU-04) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Checks i_clk_apb and i_clk_aon for stop and frequency against an independent clock. | SoC alarm, not through the IP | 90.00 % | 90.00 % | 2 | n/a | ISO 26262-5 Annex D, clock monitoring: medium | literature |
| SM-15 | External reset monitor (at integration, AOU-05) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Checks i_rst_n_apb and i_rst_n_aon for reset without request and for missing release. | SoC alarm, not through the IP | 90.00 % | 90.00 % | 2 | n/a | ISO 26262-5 Annex D: medium | literature |
| SM-16 | External start-up LBIST (at integration, AOU-06) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Logic self-test of the IP at each start. | SoC alarm, not through the IP | 0.00 % | 90.00 % | 101 | n/a | assumed stuck-at coverage of at least 90 %, latent faults only | literature |
| SM-17 | Alternate input gate check | hardware redundancy | Second alternate input gate fed by the SM-07 copy with a filtered compare. | alarm block | 90.00 % | 90.00 % | 0.011 | 10 | as SM-09 | literature |

> **Note:** Mechanisms under `At integration` are implemented outside this element, by the integrator, and are credited in the metrics, score and verdict. The credit is valid only when the integrator fulfils the named Assumption of Use; `Element alone` shows the result without it. Their hardware, failure rate and area are not in this FMEDA.

| ID | Mechanism at integration | Assumption of Use | Text |
|---|---|---|---|
| SM-14 | External clock monitors | AOU-04 | The SoC monitors both clocks for stop and wrong frequency: coverage 90 %, detection within 1 ms, tested at start-up. |
| SM-15 | External reset monitor | AOU-05 | The SoC monitors both reset inputs for an unintended or missing reset: coverage 90 %, detection within 1 ms, tested at start-up. |
| SM-16 | External start-up LBIST | AOU-06 | The SoC runs a logic self-test with at least 90 % stuck-at coverage at each start, before the pins are used. |

### Error injection for software tests in silicon

Software uses these controls on the real chip to prove that each mechanism still detects an error and that its alarm arrives. Scope `detector`: the error enters before the check. Scope `alarm`: only the alarm is forced, so the detector stays untested.

| ID | Mechanism | State | Scope | Software control | Injected error | Expected reaction | Return to normal | Guard against unintended use | Hardware, evidence or reason |
|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | partial | detector | gpio_par_ctrl.inj | inverts one read parity bit, so only the checker of the host is tested | the bus host reports a read parity error | software writes 0 | reset value off; not protected by a key | m_gpio_top.sv:1041 |
| SM-02 | Configuration parity | implemented | detector | gpio_cchk_ctrl.inj | inverts the stored parity of gpio_oe | gpio_sraw.cfg_err | the stored parity reloads by itself; software clears the status bit | reset value off and edge triggered; no key; an unintended injection gives one false error report | m_gpio_pad.sv:378 |
| SM-03 | Output loopback check | absent | detector | none | none in the RTL | gpio_sraw.ochk | none | none needed without an injection | none |
| SM-04 | Pin lock with restore | implemented | detector | a write that changes a locked bit | the field differs from its copy for one cycle | gpio_sraw.lck_viol and the old value of the field | the field is restored by hardware; software clears the status bit | needs a register write by software; the pad value does not change | m_gpio_ctrl.sv:1287 |
| SM-05 | Hardware safe state | not applicable | - | - | - | - | - | - | it is a reaction, not a detector; the start-up test asserts i_safe_req from the SoC and reads gpio_safe_sts and the pins |
| SM-06 | Parity on all registers | planned | detector | ERR_INJ.reg_par (new register) | inverts one stored parity bit | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state | reset value off, one shot, accepted only after a key write; ERR_INJ_STAT shows an armed injection; an unintended injection changes only the check side and gives a false alarm (rows of the comparator and of the alarm block) | XOR in the comparator; control flops in the alarm block |
| SM-07 | Register and control lockstep (DCLS) | planned | detector | ERR_INJ.dcls_apb (new register) | inverts one comparator input of the chosen signal group | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state | reset value off, one shot, accepted only after a key write; ERR_INJ_STAT shows an armed injection; an unintended injection changes only the check side and gives a false alarm (rows of the comparator and of the alarm block) | XOR in the comparator; control flops in the alarm block |
| SM-08 | Always-on lockstep (DCLS) | planned | detector | ERR_INJ.dcls_aon (new register) | inverts one comparator input of the chosen signal group | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state | reset value off, one shot, accepted only after a key write; ERR_INJ_STAT shows an armed injection; an unintended injection changes only the check side and gives a false alarm (rows of the comparator and of the alarm block) | XOR in the comparator; control flops in the alarm block |
| SM-09 | Pad output monitor | planned | detector | ERR_INJ.pad_mon (new register) | inverts one expected bit | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state | reset value off, one shot, accepted only after a key write; ERR_INJ_STAT shows an armed injection; an unintended injection changes only the check side and gives a false alarm (rows of the comparator and of the alarm block) | XOR in the comparator; control flops in the alarm block |
| SM-10 | Alarm block and error injection | planned | detector | ERR_INJ.alarm (new register) | drives one wire of the two-wire alarm to the wrong level | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state | reset value off, one shot, accepted only after a key write; ERR_INJ_STAT shows an armed injection; an unintended injection changes only the check side and gives a false alarm (rows of the comparator and of the alarm block) | XOR in the comparator; control flops in the alarm block |
| SM-11 | Duplicate synchronizers | planned | detector | ERR_INJ.sync (new register) | inverts one bit of the second synchronizers | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state | reset value off, one shot, accepted only after a key write; ERR_INJ_STAT shows an armed injection; an unintended injection changes only the check side and gives a false alarm (rows of the comparator and of the alarm block) | XOR in the comparator; control flops in the alarm block |
| SM-12 | Bus logic check | planned | detector | ERR_INJ.bus (new register) | inverts one comparator input | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state | reset value off, one shot, accepted only after a key write; ERR_INJ_STAT shows an armed injection; an unintended injection changes only the check side and gives a false alarm (rows of the comparator and of the alarm block) | XOR in the comparator; control flops in the alarm block |
| SM-13 | Duplicate safe-state path | planned | detector | ERR_INJ.safe (new register) | inverts the request of the second path for the compare only | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state | reset value off, one shot, accepted only after a key write; ERR_INJ_STAT shows an armed injection; an unintended injection changes only the check side and gives a false alarm (rows of the comparator and of the alarm block) | XOR in the comparator; control flops in the alarm block |
| SM-14 | External clock monitors | by the integrator | - | - | - | SoC alarm, not through the IP | - | - | AOU-04 |
| SM-15 | External reset monitor | by the integrator | - | - | - | SoC alarm, not through the IP | - | - | AOU-05 |
| SM-16 | External start-up LBIST | by the integrator | - | - | - | SoC alarm, not through the IP | - | - | AOU-06 |
| SM-17 | Alternate input gate check | planned | detector | ERR_INJ.alt_in (new register) | inverts one expected bit | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state | reset value off, one shot, accepted only after a key write; ERR_INJ_STAT shows an armed injection; an unintended injection changes only the check side and gives a false alarm (rows of the comparator and of the alarm block) | XOR in the comparator; control flops in the alarm block |

Software test sequence, for each row: bring the element into the state that the guard requires, clear the status, activate the control, wait for the expected reaction within FDTI + FRTI, then return to normal and check that no alarm is left. A missing reaction is a failure of the mechanism.

| ID | Activate | Check | Return to normal |
|---|---|---|---|
| SM-01 | gpio_par_ctrl.inj | the bus host reports a read parity error | software writes 0 |
| SM-02 | gpio_cchk_ctrl.inj | gpio_sraw.cfg_err | the stored parity reloads by itself; software clears the status bit |
| SM-04 | a write that changes a locked bit | gpio_sraw.lck_viol and the old value of the field | the field is restored by hardware; software clears the status bit |
| SM-06 | ERR_INJ.reg_par (new register) | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state |
| SM-07 | ERR_INJ.dcls_apb (new register) | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state |
| SM-08 | ERR_INJ.dcls_aon (new register) | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state |
| SM-09 | ERR_INJ.pad_mon (new register) | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state |
| SM-10 | ERR_INJ.alarm (new register) | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state |
| SM-11 | ERR_INJ.sync (new register) | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state |
| SM-12 | ERR_INJ.bus (new register) | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state |
| SM-13 | ERR_INJ.safe (new register) | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state |
| SM-17 | ERR_INJ.alt_in (new register) | its bit in the alarm status, the two-wire alarm, and the safe level on the pins with gpio_safe_en | the bit clears itself; software clears the alarm status and releases the safe state |

### Mechanisms found in the RTL

| ID | Name | State in the RTL | Evidence | Note |
|---|---|---|---|---|
| SM-01 | APB interface parity | implemented | m_gpio_top.sv:977, m_gpio_top.sv:994, m_gpio_top.sv:1038 | no injection for the request checker |
| SM-02 | Configuration parity | partial | m_gpio_pad.sv:367, m_gpio_pad.sv:377, m_gpio_pad.sv:379 | gpio_out and the lock copies are not covered; the reference reloads after an error, so an error is reported once; the enable bit is not protected |
| SM-03 | Output loopback check | partial | m_gpio_pad.sv:323, m_gpio_pad.sv:326, m_gpio_pad.sv:287 | does not see a wrong output flop or a lost output enable; no error injection |
| SM-04 | Pin lock with restore | partial | m_gpio_ctrl.sv:1236, m_gpio_ctrl.sv:1287, m_gpio_ctrl.sv:1308 | a wrong copy cannot be told from a wrong field |
| SM-05 | Hardware safe state | implemented | m_gpio_pad.sv:154, m_gpio_pad.sv:130, m_gpio_pad.sv:178 |  |
| SM-06 | Parity on all registers | absent | - |  |
| SM-07 | Register and control lockstep (DCLS) | absent | - |  |
| SM-08 | Always-on lockstep (DCLS) | absent | - |  |
| SM-09 | Pad output monitor | absent | - |  |
| SM-10 | Alarm block and error injection | absent | - |  |
| SM-11 | Duplicate synchronizers | absent | - |  |
| SM-12 | Bus logic check | absent | - |  |
| SM-13 | Duplicate safe-state path | absent | - |  |
| SM-14 | External clock monitors | external | - |  |
| SM-15 | External reset monitor | external | - |  |
| SM-16 | External start-up LBIST | external | - |  |
| SM-17 | Alternate input gate check | absent | - |  |

### Answers to the mechanism candidates of the RTL scan

| ID | Answer |
|---|---|
| SC-001 | library synchronizer cell; no alarm |
| SC-002 | register fields of SM-05; system interrupt collection only, see REC-04 |
| SC-003 | interrupt test bits gpio_irq_inj and gpio_sinj: they set the status bit, not a detector |
| SC-004 | SM-01 |
| SC-005 | SM-04 |
| SC-006 | SM-05 |
| SC-007 | SM-02 |
| SC-008 | SM-02 |
| SC-009 | SM-02 |
| SC-010 | SM-05 |
| SC-011 | interrupt test bits, wiring only |
| SC-012 | SM-01 |
| SC-013 | SM-04 |
| SC-014 | register fields of SM-05 |
| SC-015 | register fields of the interrupt test bits |
| SC-016 | register fields of SM-01 |
| SC-017 | register fields of SM-04 |

### Protection of each block (CFG-D)

| Block | State | Protected by | Failure modes without a mechanism |
|---|---|---|---|
| m_gpio_top/APB parity and response | covered | SM-12 | - |
| m_gpio_top/Reset synchronizers | covered | SM-07, SM-08 | - |
| m_gpio_top/u_csr | covered | SM-02, SM-04, SM-07 | - |
| m_gpio_top/u_ctrl/Synchronizers to the bus clock | covered | SM-11 | - |
| m_gpio_top/u_ctrl/Control logic | covered | SM-04, SM-07 | - |
| m_gpio_top/u_cap | covered | SM-07, SM-11 | - |
| m_gpio_top/u_aon/Synchronizers to the AON clock | covered | SM-11 | - |
| m_gpio_top/u_aon/Filter, debounce, wake-up | covered | SM-08 | - |
| m_gpio_top/u_pad/Safe request synchronizer | covered | SM-13 | - |
| m_gpio_top/u_pad/Pad mux and checks | covered | SM-02, SM-03, SM-09, SM-13, SM-17 | - |
| m_gpio_top/Second copy, bus clock | safety mechanism | - | - |
| m_gpio_top/Compare and delay, bus clock | safety mechanism | - | - |
| m_gpio_top/u_aon/Second copy, AON clock | safety mechanism | - | - |
| m_gpio_top/u_aon/Compare and delay, AON clock | safety mechanism | - | - |
| m_gpio_top/u_pad/Pad output monitor | safety mechanism | - | - |
| m_gpio_top/Alarm block | safety mechanism | - | - |
| m_gpio_top/u_aon/Second synchronizers, AON | safety mechanism | - | - |
| m_gpio_top/u_ctrl/Second synchronizers, bus clock | safety mechanism | - | - |
| m_gpio_top/Second bus logic | safety mechanism | - | - |
| m_gpio_top/u_pad/Second safe-state path | safety mechanism | - | - |
| m_gpio_top/u_pad/Alternate input monitor | safety mechanism | - | - |

### Protection of each data route (CFG-D)

**R1 Programmed output**

| From | To | Protected by | Note |
|---|---|---|---|
| Bus host and DMA | APB parity and response | SM-01 |  |
| APB parity and response | u_csr | SM-12 |  |
| u_csr | Control logic | SM-02, SM-07 |  |
| Control logic | Pad mux and checks | SM-02, SM-09 |  |
| Pad mux and checks | Pads and board | SM-03 |  |

**R2 Pin level read by software**

| From | To | Protected by | Note |
|---|---|---|---|
| Pads and board | Synchronizers to the bus clock | UNPROTECTED | pads and board are outside the IP (AOU-08) |
| Synchronizers to the bus clock | Control logic | SM-11 |  |
| Control logic | u_csr | SM-07 |  |
| u_csr | APB parity and response | SM-12 |  |
| APB parity and response | Bus host and DMA | SM-01 |  |

**R3 Filtered level to interrupt**

| From | To | Protected by | Note |
|---|---|---|---|
| Pads and board | Synchronizers to the AON clock | UNPROTECTED | pads and board are outside the IP (AOU-08) |
| Synchronizers to the AON clock | Filter, debounce, wake-up | SM-11 |  |
| Filter, debounce, wake-up | Synchronizers to the bus clock | SM-08 |  |
| Synchronizers to the bus clock | Control logic | SM-11 |  |
| Control logic | Bus host and DMA | UNPROTECTED | SM-07 compares the interrupt and request lines at the IP output; the wires behind it belong to the SoC |

**R4 Wake-up**

| From | To | Protected by | Note |
|---|---|---|---|
| Pads and board | Synchronizers to the AON clock | UNPROTECTED | pads and board are outside the IP (AOU-08) |
| Synchronizers to the AON clock | Filter, debounce, wake-up | SM-11 |  |
| Filter, debounce, wake-up | SoC fault manager | UNPROTECTED | SM-08 compares o_int_wake at the IP output; the wire behind it belongs to the SoC |

**R5 Captured data**

| From | To | Protected by | Note |
|---|---|---|---|
| Pads and board | u_cap | UNPROTECTED | pads and board are outside the IP (AOU-08) |
| u_cap | u_csr | SM-07 |  |
| u_csr | APB parity and response | SM-12 |  |
| APB parity and response | Bus host and DMA | SM-01 |  |

**R6 Safe request to pins**

| From | To | Protected by | Note |
|---|---|---|---|
| SoC fault manager | Safe request synchronizer | SM-13 |  |
| Safe request synchronizer | Pad mux and checks | SM-13 |  |
| Pad mux and checks | Pads and board | SM-03 |  |

## 7. Dependent failure analysis

| ID | Initiator | Elements | Coupling mechanism | Measure | Residual |
|---|---|---|---|---|---|
| DFI-01 | Common clock | both copies of SM-07 and of SM-08, both channels of SM-11 and SM-13 | one clock feeds main and copy | copies run 2 cycles late on their own clock branch; clock monitors SM-14 (AOU-04) | low with SM-14, open without it |
| DFI-02 | Common reset | both copies of SM-07 and of SM-08 | one reset input | own reset synchronizer for each copy; reset monitor SM-15 (AOU-05) | low with SM-15, open without it |
| DFI-03 | Supply and temperature | IP and all its mechanisms | one supply | SoC supply and temperature monitor (AOU-07) | depends on the SoC |
| DFI-04 | Placement | main logic and its copy | neighbouring cells, shared well | spacing between the copies, no merging by synthesis (keep constraint) | low when checked after layout |
| DFI-05 | Shared comparator and alarm | SM-07 to SM-13, SM-17 | one alarm block | two-wire alarm, error injection at start-up, SM-16 | latent faults counted in ALM and in the comparators |
| DFI-06 | Shared inputs | both copies | the delayed inputs come from one synchronizer | SM-11 for ASIL B and ASIL D | low with SM-11 |
| DFI-07 | Test logic | whole IP | scan mode active in operation | scan mode locked by the SoC (AOU-07) | depends on the SoC |
| DFI-08 | Systematic fault | both copies | the same RTL error in both | verification with an independent model, formal proofs, code coverage | not covered by any mechanism |

## 8. FMEDA results

### Two ways of counting

The method counts the hardware of the mechanisms in the total failure rate. This raises the percentage, because a fault in a second copy cannot violate a goal alone. The second column counts only the hardware of the GPIO itself. The gates use the first column. Bold values miss the limit of the level in the first cell.

| Configuration | SPFM permanent / transient as counted | GPIO hardware only | With lockstep coverage 97 % |
|---|---|---|---|
| CFG-B0, limit 90 % | 95.8 % / 93.1 % | 91.4 % / **84.7 %** | 95.0 % / 92.4 % |
| CFG-B, limit 90 % | 98.6 % / 99.5 % | 97.1 % / 98.8 % | 97.9 % / 98.8 % |
| CFG-D0, limit 99 % | **98.9 %** / 99.5 % | **97.6 %** / **98.9 %** | **98.1 %** / **98.9 %** |
| CFG-D, limit 99 % | 99.3 % / 99.5 % | **98.6 %** / **98.9 %** | **98.6 %** / **98.9 %** |

Values are cut, not rounded. In the second column no design that rests on 99 % coverage can pass 99 % clearly; a higher coverage needs a fault injection campaign.

### Each goal alone

SPFM permanent / transient as counted by the method:

| Configuration | SG-01 output | SG-02 safe state | SG-03 input | SG-04 events |
|---|---|---|---|---|
| CFG-1, as built | 48.0 % / 48.0 % | 42.4 % / 41.1 % | 0.5 % / 0.6 % | 0.7 % / 0.8 % |
| CFG-B | 99.3 % / 99.7 % | 99.3 % / 99.8 % | 98.7 % / 99.6 % | 99.4 % / 99.7 % |
| CFG-D | 99.6 % / 99.7 % | 99.7 % / 99.8 % | 99.5 % / 99.6 % | 99.7 % / 99.7 % |

The present RTL has almost no protection for input data and events.

### The 16-pin build CFG-SAFE16

Measured size: 42,443 gates and 3,092 flops. The shares inside the blocks are those of the 32-pin build.

| Configuration | SPFM permanent / transient | Added area |
|---|---|---|
| CFG-1 | 14.9 % / 13.7 % | 0 % |
| CFG-B0 | 95.2 % / 92.0 % | 104 % |
| CFG-B | 98.6 % / 99.4 % | 113 % |
| CFG-D0 | 99.02 % / 99.5 % | 115 % |
| CFG-D | 99.4 % / 99.5 % | 116 % |

CFG-D0 passes here with a margin of 0.02 points, which is no real margin.

### Inputs

- **Sizes:** generic-gate synthesis in two-input NAND equivalents, no library. The new hardware is an estimate.
- **Shares:** transient shares are flop counts from the RTL; permanent shares inside u_ctrl, u_aon and u_pad are estimates (OI-02).
- **Safe faults:** none were claimed, although many register bits belong to unused pins or functions. This is on the safe side.

Limits for ASIL D: SPFM >= 99 %, LFM >= 90 %, PMHF < 1 FIT (10 % share of the item target).

Selected configuration, failure modes ranked by residual failure rate:

| Row | Block | Type | Failure mode | Lambda (FIT) | DC RF | Residual (FIT) |
|---|---|---|---|---|---|---|
| FM-016 | CSR | transient | Count bit wrong or stuck | 0.51200 | 99.00 % | 0.005120 |
| FM-017 | CSR | transient | Setting bit wrong or stuck | 0.33400 | 99.00 % | 0.003340 |
| FM-069 | PADL | transient | Selection bit wrong or stuck | 0.03200 | 90.00 % | 0.003200 |
| FM-052 | AONS | transient | Setting bit wrong or stuck | 0.18510 | 99.00 % | 0.001851 |
| FM-019 | CSR | transient | Wrong address, data or command | 0.17900 | 99.00 % | 0.001790 |
| FM-037 | CTRLL | transient | Copy bit wrong, or restore of a good field | 0.12800 | 99.00 % | 0.001280 |
| FM-020B | CSR | transient | Setting or output bit wrong or stuck | 0.11250 | 99.00 % | 0.001125 |
| FM-058 | AONL | transient | Counter or prescaler wrong or stuck | 0.09000 | 99.00 % | 0.000900 |
| FM-041 | CTRLL | transient | Edge or level missed or false | 0.04950 | 99.00 % | 0.000495 |
| FM-042 | CTRLL | transient | Output stuck, lost or false | 0.03850 | 99.00 % | 0.000385 |
| FM-060 | AONL | transient | Wake status or request wrong | 0.03650 | 99.00 % | 0.000365 |
| FM-027 | CTRLS | transient | Bit wrong or stuck | 0.03406 | 99.00 % | 0.000341 |
| FM-025 | CTRLS | transient | Level wrong, stuck or late | 0.03297 | 99.00 % | 0.000330 |
| FM-039 | CTRLL | transient | Level or enable flop wrong or stuck | 0.03200 | 99.00 % | 0.000320 |
| FM-057 | AONL | transient | Level wrong or stuck | 0.03200 | 99.00 % | 0.000320 |

The complete tables are in the workbook.

## 9. Safety score of each configuration

CFG-B and CFG-D are the approved sets. CFG-B0 and CFG-D0 are the first proposals, kept to show what SM-11 and SM-17 bring. The added area of the approved sets is about 116 % and 120 %.

The `suggest` command reaches ASIL B with SM-07 and SM-11 alone. This analysis keeps SM-08 and SM-09 for ASIL B as well, because otherwise the wake-up path and the final pad outputs would have no check. It also keeps SM-10, because without it no alarm reaches the SoC reliably; the metrics do not show this.

| Config | Name | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Verdict | Failed gates | Worst row | At integration | Element alone |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| CFG-0 | No mechanism | 7.89 % | 8.02 % | 0.00 % | 2.1597 | 0.00 % | 26.2 | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF | FM-016 | - | same |
| CFG-1 | As built | 16.64 % | 15.40 % | 64.89 % | 1.9847 | 0.00 % | 41.2 | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF | FM-016 | SM-14, SM-15, SM-16 | FAIL (estimate), 38.6 |
| CFG-2 | As built with register parity | 46.31 % | 41.82 % | 70.16 % | 1.4138 | 11.29 % | 48.4 | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF | FM-016 | SM-14, SM-15, SM-16 | FAIL (estimate), 46.9 |
| CFG-B | ASIL B set | 98.68 % | 99.51 % | 97.81 % | 0.0291 | 115.88 % | 85.8 | FAIL (estimate) | SPFM permanent | FM-016 | SM-14, SM-15, SM-16 | FAIL (estimate), 85.8 |
| CFG-BN | ASIL B set, SoC part missing | 98.68 % | 99.51 % | 95.65 % | 0.0291 | 115.88 % | 85.8 | FAIL (estimate) | SPFM permanent | FM-016 | - | same |
| CFG-B0 | First ASIL B set, without SM-11 | 95.86 % | 93.16 % | 97.72 % | 0.3505 | 107.73 % | 67.6 | FAIL (estimate) | SPFM permanent, SPFM transient | FM-052 | SM-14, SM-15, SM-16 | FAIL (estimate), 67.6 |
| CFG-D | ASIL D set | 99.39 % | 99.56 % | 97.69 % | 0.0250 | 119.54 % | 92.9 | PASS (estimate) | - | FM-016 | SM-14, SM-15, SM-16 | PASS (estimate), 92.9 |
| CFG-DN | ASIL D set, SoC part missing | 99.39 % | 99.56 % | 95.58 % | 0.0250 | 119.54 % | 92.9 | PASS (estimate) | - | FM-016 | - | same |
| CFG-D0 | First ASIL D set, without SM-17 | 98.90 % | 99.56 % | 97.78 % | 0.0264 | 118.17 % | 90.5 | FAIL (estimate) | SPFM permanent | FM-016 | SM-14, SM-15, SM-16 | FAIL (estimate), 90.5 |

> **Note:** Mechanisms under `At integration` are implemented outside this element, by the integrator, and are credited in the metrics, score and verdict. The credit is valid only when the integrator fulfils the named Assumption of Use; `Element alone` shows the result without it. Their hardware, failure rate and area are not in this FMEDA.

| ID | Mechanism at integration | Assumption of Use | Text |
|---|---|---|---|
| SM-14 | External clock monitors | AOU-04 | The SoC monitors both clocks for stop and wrong frequency: coverage 90 %, detection within 1 ms, tested at start-up. |
| SM-15 | External reset monitor | AOU-05 | The SoC monitors both reset inputs for an unintended or missing reset: coverage 90 %, detection within 1 ms, tested at start-up. |
| SM-16 | External start-up LBIST | AOU-06 | The SoC runs a logic self-test with at least 90 % stuck-at coverage at each start, before the pins are used. |

A configuration passes only when every gate passes. The score ranks configurations and never offsets a failed gate.

| Config | Mechanisms | Note |
|---|---|---|
| CFG-0 | none | reference point |
| CFG-1 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-14, SM-15, SM-16 | the present RTL with all options on, and the SoC part |
| CFG-2 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-10, SM-14, SM-15, SM-16 | low-cost comparison |
| CFG-B | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-14, SM-15, SM-16 | approved proposal, PARA_ASIL_TARGET = 1 |
| CFG-BN | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11 | when the integrator leaves out SM-14 to SM-16 |
| CFG-B0 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-14, SM-15, SM-16 | first proposal, replaced by CFG-B |
| CFG-D | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-13, SM-17, SM-14, SM-15, SM-16 | approved proposal, PARA_ASIL_TARGET = 2 |
| CFG-DN | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-13, SM-17 | when the integrator leaves out SM-14 to SM-16 |
| CFG-D0 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-13, SM-14, SM-15, SM-16 | first proposal, misses the ASIL D target, replaced by CFG-D |

## 10. Verification and fault injection plan

No fault injection was run. The plan below gives the campaigns that have to confirm the coverage values.

| ID | Target | Fault model | Mechanism | Pass criterion |
|---|---|---|---|---|
| FI-01 | registers, control, capture | bit flip and stuck-at | SM-07 | measured coverage not below the FMEDA value, alarm within the FDTI |
| FI-02 | filter, debounce, wake-up | bit flip and stuck-at | SM-08 | measured coverage not below the FMEDA value, alarm within the FDTI |
| FI-03 | pad mux and selection | bit flip and stuck-at | SM-09 | measured coverage not below the FMEDA value, alarm within the FDTI |
| FI-04 | synchronizers | bit flip and stuck-at | SM-11 | measured coverage not below the FMEDA value, alarm within the FDTI |
| FI-05 | bus response logic | bit flip and stuck-at | SM-12 | measured coverage not below the FMEDA value, alarm within the FDTI |
| FI-06 | safe-state path | bit flip and stuck-at | SM-13 | measured coverage not below the FMEDA value, alarm within the FDTI |
| FI-07 | alternate input gate | bit flip and stuck-at | SM-17 | measured coverage not below the FMEDA value, alarm within the FDTI |

## 11. Open issues

| ID | Issue | Owner | Impact |
|---|---|---|---|
| OI-01 | Foundry failure rates and a library synthesis are missing. | integrator | all FIT values and the area are estimates |
| OI-02 | The shares of permanent faults inside u_ctrl, u_aon and u_pad are engineering estimates; the shares of transient faults are flop counts. | safety engineer | small for ASIL B and D, because one mechanism covers most of each block |
| OI-03 | Coverage values come from the usual reading of ISO 26262-5 Annex D; no fault injection was run. | verification | coverage is not proven |
| OI-04 | Specification section 12 says only that a configuration error is reported; it does not say that the reference reloads after an error, so an error is reported once. | designer | software may clear the error without repair |
| OI-05 | SM-14 and SM-15 have no FMEDA row: the failure rate of clock and reset sources is outside the IP. They act on common causes (DFI-01, DFI-02). | integrator | no effect on the metrics, needed for the lockstep argument |

## 12. Improvement recommendations

Priority `must` marks what the ASIL B or ASIL D target, or the alarm concept, needs. Status `accepted` means that the mechanism was approved for this analysis on 2026-12-27; the RTL change itself needs its own approval.

The effect is that of the recommendation alone, added to CFG-1.

| ID | Priority | Finding | Change | Mechanisms | Blocks | Effect | Alternative | Verification | Status |
|---|---|---|---|---|---|---|---|---|---|
| REC-01 | must | Registers and control logic hold about 75 % of the gates and have no complete check; output data, counters, events and interrupts have none. | Add SM-07 in one new module: second copy of u_csr, control logic and u_cap, with own reset synchronizer. Move the synchronizers of u_ctrl and u_cap out of the copied logic first. | SM-07 | u_csr, Control logic, u_cap, Reset synchronizers | 1.9847 -> 0.5348 FIT, score 41.2 -> 66.5, area 91.09 % | SM-06, parity on all registers: about 10 % area, but it misses two wrong bits and all logic. | Fault injection in each register and each control function; present regression with PARA_ASIL_TARGET = 0. | accepted |
| REC-02 | must | Filter, debounce and wake-up have no check. | Add SM-08: second copy in the AON clock behind the synchronizers. | SM-08 | Filter, debounce, wake-up, Reset synchronizers | 1.9847 -> 1.8130 FIT, score 41.2 -> 48.4, area 12.67 % | Software compares the filtered level with gpio_in: slow and no help while asleep. | Fault injection in each filter, debounce and wake flop. | accepted |
| REC-03 | must | The loopback check compares with the output flop (m_gpio_pad.sv:323), so a wrong flop passes, and it stops when the enable flop is lost. | Add SM-09: compare o_pad_out and o_pad_oe with the value from the copy. | SM-09 | Pad mux and checks | 1.9847 -> 1.9722 FIT, score 41.2 -> 42.9, area 2.59 % | Loopback against the register value: covers GPIO pins only, not alternate functions. | Force each mux output and selection bit. | accepted |
| REC-04 | must | All present errors share o_int_sys with normal events and are masked after reset; there is no automatic reaction. | Add SM-10: sticky alarm that cannot be masked, two-wire output, keyed error injection, automatic safe level. | SM-10 | Alarm block | 1.9847 -> 1.9847 FIT, score 41.2 -> 41.5, area 1.37 % | Route each alarm to its own interrupt: still depends on software. | Inject each error and check status, both wires and the pins. | accepted |
| REC-05 | must | One synchronizer for each input and crossing bit; one wrong bit gives a wrong level or a false event. Needed for ASIL D. Without it the ASIL B set (CFG-B0) stays below 90 % when only the hardware of the GPIO itself is counted. | Add SM-11: second synchronizer, new level only when both agree. | SM-11 | Synchronizers to the AON clock, Synchronizers to the bus clock, u_cap | 1.9847 -> 1.6634 FIT, score 41.2 -> 48.7, area 8.14 % | Read safety inputs on two pins in software: uses pins and software time. | Fault injection in each synchronizer flop; metastability model. | accepted |
| REC-06 | must | Bus response and parity logic have no check behind the parity check. Needed for ASIL D. | Add SM-12: second copy with comparator. | SM-12 | APB parity and response | 1.9847 -> 1.9832 FIT, score 41.2 -> 41.6, area 1.06 % | Read back each write in software: does not protect reads. | Fault injection on each response signal. | accepted |
| REC-07 | must | The safe-state path is a single channel (m_gpio_pad.sv:154). Needed for ASIL D. | Add SM-13: second request path, hold flag and override. | SM-13 | Safe request synchronizer, Pad mux and checks | 1.9847 -> 1.9820 FIT, score 41.2 -> 41.6, area 1.22 % | The SoC cuts the supply of the outputs instead. | Force each term of one path; the pins must still reach the safe level. | accepted |
| REC-12 | must | The gate for alternate inputs has no check; a stuck gate gives a peripheral a wrong level (m_gpio_pad.sv, alternate input gate). It was half of the remaining permanent faults of the first ASIL D set (CFG-D0), which misses the 99 % target. | Add SM-17: second input gate with a filtered compare. | SM-17 | Pad mux and checks, Alternate input monitor | 1.9847 -> 1.9834 FIT, score 41.2 -> 41.7, area 1.37 % | End-to-end protection of the peripheral data by the SoC (AOU-08). | Force each gated input. | accepted |
| REC-08 | should | The configuration parity loads its reference again after an error, so an error is reported once, and it does not cover gpio_out or the lock copies. | Keep the reference until software writes the register, and add gpio_out. SM-07 makes this unnecessary for ASIL B and D. | SM-02, SM-04 | Pad mux and checks, Control logic | not visible in the metrics | Accept it and rely on SM-07. | Flip one stored bit, clear the status, and check that the error returns. | proposed |
| REC-09 | should | The loopback check has no error injection, so a dead check is found only by the SoC self-test. | Add an injection that inverts the compared pad level of one pin. | SM-03 | Pad mux and checks | not visible in the metrics | Test with an external short at production only. | Inject and check gpio_ochk_sts. | proposed |
| REC-10 | should | The parity injection acts only on read data (m_gpio_top.sv:1041); the request checker cannot be tested by software. | Add an injection that inverts one received check bit. | SM-01 | APB parity and response | not visible in the metrics | The bus host sends a wrong check bit, if it can. | Inject and check PSLVERR and gpio_par_sts. | proposed |
| REC-11 | could | SM-06 was examined as a low-cost solution. | Do not build SM-06; SM-07 covers the same registers better. | SM-06 | Register parity bits | 1.9847 -> 1.4138 FIT, score 41.2 -> 48.3, area 9.91 % | SM-07 | none | rejected |

### Effect of further mechanisms

Start: CFG-1 As built

| SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Failed gates |
|---|---|---|---|---|---|---|
| 16.64 % | 15.40 % | 64.89 % | 1.9847 | 0.00 % | 41.2 | SPFM permanent, SPFM transient, LFM, PMHF |

Each further mechanism alone:

| Add | Name | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Failed gates |
|---|---|---|---|---|---|---|---|---|
| SM-07 | Register and control lockstep (DCLS) | 91.19 % | 88.52 % | 97.66 % | 0.5348 | 91.09 % | 66.5 | SPFM permanent, SPFM transient |
| SM-06 | Parity on all registers | 45.64 % | 40.78 % | 69.62 % | 1.4138 | 9.91 % | 48.3 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-11 | Duplicate synchronizers | 28.23 % | 38.37 % | 80.41 % | 1.6634 | 8.14 % | 48.7 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-08 | Always-on lockstep (DCLS) | 32.25 % | 35.73 % | 82.40 % | 1.8130 | 12.67 % | 48.4 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-09 | Pad output monitor | 19.92 % | 16.27 % | 72.54 % | 1.9722 | 2.59 % | 42.9 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-13 | Duplicate safe-state path | 17.87 % | 15.66 % | 67.20 % | 1.9820 | 1.22 % | 41.6 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-12 | Bus logic check | 17.94 % | 15.84 % | 67.50 % | 1.9832 | 1.06 % | 41.6 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-17 | Alternate input gate check | 18.80 % | 15.47 % | 68.08 % | 1.9834 | 1.37 % | 41.7 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-10 | Alarm block and error injection | 17.77 % | 16.90 % | 66.80 % | 1.9847 | 1.37 % | 41.5 | SPFM permanent, SPFM transient, LFM, PMHF |

Step by step, largest gain first:

| Step | Add | Name | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Failed gates |
|---|---|---|---|---|---|---|---|---|---|
| 1 | SM-07 | Register and control lockstep (DCLS) | 91.19 % | 88.52 % | 97.66 % | 0.5348 | 91.09 % | 66.5 | SPFM permanent, SPFM transient |
| 2 | SM-11 | Duplicate synchronizers | 94.44 % | 95.84 % | 97.76 % | 0.2134 | 99.24 % | 68.9 | SPFM permanent, SPFM transient |
| 3 | SM-08 | Always-on lockstep (DCLS) | 98.09 % | 99.30 % | 97.71 % | 0.0416 | 111.91 % | 78.8 | SPFM permanent |
| 4 | SM-09 | Pad output monitor | 98.67 % | 99.51 % | 97.86 % | 0.0291 | 114.51 % | 85.7 | SPFM permanent |
| 5 | SM-17 | Alternate input gate check | 99.17 % | 99.51 % | 97.77 % | 0.0277 | 115.88 % | 93.0 | none |

CFG-1+SM-07+SM-11+SM-08+SM-09+SM-17 reaches every gate (estimate).

Largest residual failure modes that remain at the end of the path:

| Row | Block | Type | Failure mode | DC RF | Residual (FIT) |
|---|---|---|---|---|---|
| FM-016 | u_csr | transient | Count bit wrong or stuck | 99.00 % | 0.005120 |
| FM-017 | u_csr | transient | Setting bit wrong or stuck | 99.00 % | 0.003340 |
| FM-069 | Pad mux and checks | transient | Selection bit wrong or stuck | 90.00 % | 0.003200 |
| FM-052 | Synchronizers to the AON clock | transient | Setting bit wrong or stuck | 99.00 % | 0.001851 |
| FM-019 | u_csr | transient | Wrong address, data or command | 99.00 % | 0.001790 |
| FM-037 | Control logic | transient | Copy bit wrong, or restore of a good field | 99.00 % | 0.001280 |
| FM-020B | u_csr | transient | Setting or output bit wrong or stuck | 99.00 % | 0.001125 |
| FM-062 | Safe request synchronizer | transient | Request lost or false in the bus clock | 0.00 % | 0.001000 |

## 13. Abbreviations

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
