# GPIO_ASIL_D Safety Specification

| Item | Value |
|---|---|
| Version / date | 0.4 / 2026-12-30 |
| Target | ASIL D |
| Source specification | VLSIT_GPIO_HDS 2.1 and RTL of commit 5319dea |
| Development | SEooC |
| Selected configuration | CFG-D As built, level 2 |
| Result | PASS (estimate), score 92.9 |
| Credited mechanisms at integration | SM-14, SM-15, SM-16 |
| Evidence level | ESTIMATE |
| Diagrams | gpio_asil_d_safety.drawio |
| FMEDA workbook | gpio_asil_d_fmeda.xlsx |
| Safety manual | gpio_asil_d_safety_manual.md |

> This document supports an ISO 26262:2018 safety case. It is not a certificate, a confirmation review or a functional safety assessment. Failure rates or coverages are assumptions, so the verdict compares configurations and is not sign-off evidence.

## Tóm tắt tiếng Việt (Vietnamese summary)

**Kết quả vẫn là ước tính, chưa phải bằng chứng sign-off.** Bản 0.4 đo lại trên RTL đã sửa BUG-019 đến BUG-021. Độ bao phủ của lockstep, bộ giám sát chân và synchronizer kép lấy từ phép tiêm lỗi trên netlist, dùng cận dưới 95 %.

**ASIL D (CFG-D, `PARA_ASIL_TARGET` = 2): đạt nhưng sát ngưỡng**: 99,46 % lỗi vĩnh viễn, 99,19 % lỗi thoáng qua (ngưỡng 99 %), lỗi tiềm ẩn 93,45 % (ngưỡng 90 %).

**Nếu chỉ tính phần cứng của GPIO** (không tính mạch an toàn thêm vào): 98,93 % và 98,12 %: lỗi thoáng qua **không đạt** 99 %.

**Việc bắt buộc của người tích hợp SoC:** LBIST khi khởi động (SM-16), giám sát clock (SM-14), giám sát reset (SM-15). Nếu thiếu LBIST, chỉ số lỗi tiềm ẩn còn 71,20 %, **không đạt** 90 %. Ở bản 0.2, ASIL D vẫn đạt khi thiếu phần này.

**Giả định mới, người dùng đã duyệt ngày 2026-12-29 (cùng với giới hạn 12 giờ của AOU-06):** AOU-12 (bus host kiểm tra parity của phản hồi; không cần cho kết quả ASIL D), AOU-13 (giữ và đặt cách xa các bản sao), AOU-14 (điều kiện tín hiệu của chân được giám sát), AOU-15 (reset lại sau cảnh báo lockstep thật).

**Rủi ro chính:**

1. Tỉ lệ lỗi cơ bản, FTTI và độ bao phủ của ba cơ chế ngoài IP là số giả định.
2. Phép tiêm lỗi dùng bản 8 chân, cổng logic chung, một kịch bản với hai seed; kết quả được áp cho bản 32 chân.
3. Lỗi thoáng qua trong mạch tổ hợp chưa được tính (OI-07).
4. Một lỗi thoáng qua ở mạch đồng bộ yêu cầu an toàn có thể chốt trạng thái an toàn mà không có cảnh báo (OI-11).
5. Diện tích thêm khoảng 122 % so với phần chức năng của cùng cấu hình.

## 1. Scope and element description

The analysed design is the RTL of `rtl_v2` at commit 5319dea with `PARA_ASIL_TARGET` = 2, all options on and 32 pins. The GPIO is a Safety Element out of Context: goals, FTTI and safe states are assumed and were approved for this analysis on 2026-12-27. This analysis changed no RTL.

This version replaces 0.3. What changed:

- **RTL:** the fixes of BUG-019 to BUG-021 (DEC-045 to DEC-047 of the specification) are in the analysed code.
- **Coverage:** the whole fault injection campaign was repeated on the new RTL, with the same fault selection and sample sizes. OI-09 is closed.
- **Method corrected:** in the earlier campaign the pads kept their recorded level when a fault drove them wrongly, so the loopback check reported faults that it cannot see on a chip. Now a driven pad follows the driven level. The coverage of the safe control in version 0.3 was too high for this reason; see OI-11.
- **Sizes corrected:** version 0.3 took the sizes from a synthesis that merged the two channels of each double synchronizer. The new sizes keep both channels, so the failure rate of the synchronizers is higher. This corrects the analysis and does not come from the fixes.
- **New finding OI-10:** an upset of the clear ready flag of the wake logic can pass the comparator without an alarm. The weakness was already in the earlier RTL; the earlier campaign did not hit it.

This analysis describes the RTL below `m_gpio_top` (85 files, inventory `m_gpio_top_rtl_inventory.json`). Blocks, sizes and mechanisms come from the RTL; CFG-D is the design as built.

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
| PARA_ASIL_TARGET | 2 |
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
| CTRLL | u_ctrl and agreement logic | CORE | pad flops, lock, events, interrupts, DMA, level agreement | 16125 | 766 | 0 | yes |
| CAP | u_cap | CORE | parallel capture with buffer and DMA request | 624 | 56 | 0 | yes |
| CTRLS | u_sync_apb, first channel | TOP | synchronizers to the bus clock, difference filter | 3815 | 402 | 0 | yes |
| CTRLS2 | u_sync_apb, second channel | TOP | second synchronizer of each bit | 1200 | 200 | 0 | yes |
| AONS | u_sync_lvl, u_sync_wake, first | TOP | synchronizers to the AON clock, difference filter | 8375 | 872 | 0 | yes |
| AONS2 | u_sync_lvl, u_sync_wake, second | TOP | second synchronizer of each bit | 2604 | 434 | 0 | yes |
| AONL | u_aon | TOP | glitch filter, debounce, wake detector | 7312 | 507 | 0 | yes |
| PAD | u_pad | TOP | pad boundary logic | - | - | - | yes |
| PADS1 | Safe request synchronizer | PAD | request to the bus clock for hold and status | 12 | 2 | 0 | yes |
| PADL | Pad mux and checks | PAD | function mux, safe override, loopback and parity check | 7851 | 357 | 0 | yes |
| SAFE2 | Second safe-state path | PAD | second synchronizer, hold flag and safe override | 1016 | 12 | 0 | yes |
| LSA | Core copy | TOP | copy of u_core, 2 cycles late, with its own reset synchronizer | 52703 | 3366 | 0 | yes |
| LSAC | u_dcls_core | TOP | 2-cycle delays, comparator, watchdog, reset compare | 20782 | 2711 | 0 | yes |
| LSN | AON copy | TOP | copy of u_aon, 2 cycles late, with its own reset synchronizers | 7363 | 514 | 0 | yes |
| LSNC | u_dcls_aon | TOP | 2-cycle delays, comparator, watchdog, reset compare | 6518 | 1026 | 0 | yes |
| PMON | u_mon | TOP | second pad mux fed by the copy, filtered compare, also for the alternate inputs | 4629 | 324 | 0 | yes |
| TOPL2 | Second bus logic | TOP | copy of u_bus; its response goes to the comparator u_dcls_core | 561 | 22 | 0 | yes |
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
| AOU-12 | Response parity | open | The bus host checks the parity of ready, read data and error answer, and treats a parity error as a safety fault. Not needed for the result at ASIL D. |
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
| HSR-07 | Register and control lockstep (DCLS): Second copy of u_csr, the control logic and u_cap in the bus clock. Synchronizers stay outside. Inputs of the copy are 2 cycles late; main outputs are delayed only for the compare. The copy has its own reset synchronizer. | D | TSR-01 | SM-07 | simulation and fault injection |
| HSR-08 | Always-on lockstep (DCLS): Second copy of filter, debounce and wake-up in the AON clock, 2 cycles late, behind the synchronizers and with its own reset synchronizer. | D | TSR-01 | SM-08 | simulation and fault injection |
| HSR-09 | Pad output monitor: A second pad mux, fed by the SM-07 copy, gives the expected level and enable; a filtered compare with o_pad_out and o_pad_oe. | D | TSR-02 | SM-09 | simulation and fault injection |
| HSR-10 | Alarm block and error injection: Sticky alarms that software cannot mask, a two-wire output with opposite levels, keyed one-shot injection for every detector, and the automatic safe level on pins with gpio_safe_en. | D | TSR-05 | SM-10 | simulation and fault injection |
| HSR-11 | Duplicate synchronizers: Second synchronizer for each input and crossing bit. The logic takes a new level only when both agree; a lasting difference is an alarm. | D | TSR-04 | SM-11 | simulation and fault injection |
| HSR-12 | Bus logic check: Second copy of the bus parity and response logic with a comparator. | D | TSR-04 | SM-12 | simulation and fault injection |
| HSR-13 | Duplicate safe-state path: Second request path, hold flag and override; either path alone reaches the safe level, a difference is an alarm. | D | TSR-03 | SM-13 | simulation and fault injection |
| HSR-17 | Alternate input gate check: Second alternate input gate fed by the SM-07 copy with a filtered compare. | D | TSR-02 | SM-17 | simulation and fault injection |
| HSR-20 | gpio_cchk_ctrl.inj and a write to a locked pin shall make their detector report. | D | TSR-06 | SM-02, SM-04 | simulation |
| HSR-21 | gpio_sfty_inj shall inject one error into the chosen detector after a key write, end by itself, and be off after reset. | D | TSR-06 | SM-01, SM-03, SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-13, SM-17 | simulation of each bit, with and without the key |

## 6. Safety mechanisms

All mechanisms of the IP are built. SM-14 to SM-16 belong to the SoC.

- **SM-02 to SM-04 give no measured credit.** Their 60 % is a judgement; in each row the better mechanism counts, so they do not change the result.
- **SM-05** is a reaction, not a detector. **SM-14 and SM-15** act on the common causes DFI-01 and DFI-02 and cover no row.
- **SM-01** covers no row at this level, because SM-12 checks the bus logic.
- **SM-07:** the watchdog of the comparator has no error injection (DEC-043 of the specification).
- **Lockstep:** each copy holds logic of one clock only. All synchronizers stay outside.

| ID | Name | Type | Principle | Alarm | DC RF | DC latent | FDTI + FRTI (ms) | FTTI (ms) | Coverage basis | Confidence |
|---|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | information redundancy | Odd parity on request and response; a bad request is blocked with an error answer. Covers the wires between the bus host and the IP. | error answer, gpio_sraw.par_err, gpio_sfty_sts bit 11 | 60.00 % | 60.00 % | 1.001 | n/a | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | literature |
| SM-02 | Configuration parity | information redundancy | One stored parity bit for each of eight pad setting registers, compared every cycle. | gpio_sraw, and gpio_sfty_sts bit 10 with the safe level | 60.00 % | 60.00 % | 1.001 | 10 | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | literature |
| SM-03 | Output loopback check | output monitoring | Compares the synchronized pad level with the output flop for driven GPIO pins. | gpio_sraw, and gpio_sfty_sts bit 9 with the safe level | 60.00 % | 60.00 % | 2 | 10 | engineering judgment: low; it compares with the pad flop, not with the register, and stops for a pin whose enable is lost | literature |
| SM-04 | Pin lock with restore | redundant register copy | A locked pin keeps a copy of six settings; a field that differs is restored and reported. | gpio_sraw.lck_viol to o_int_sys, maskable | 60.00 % | 60.00 % | 1.001 | 10 | engineering judgment: low; only locked pins, and a wrong copy replaces a good field | literature |
| SM-05 | Hardware safe state | safe-state reaction | i_safe_req forces the selected pins to the programmed level without a clock; an optional flag holds it. It is a reaction and detects nothing. | gpio_sraw.safe | 0.00 % | 0.00 % | 0.002 | n/a | reaction, no diagnostic coverage claimed | literature |
| SM-07 | Register and control lockstep (DCLS) | hardware redundancy | Second copy of u_csr, the control logic and u_cap in the bus clock. Synchronizers stay outside. Inputs of the copy are 2 cycles late; main outputs are delayed only for the compare. The copy has its own reset synchronizer. | alarm block, safe level on the safety pins | 99.40 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-08 | Always-on lockstep (DCLS) | hardware redundancy | Second copy of filter, debounce and wake-up in the AON clock, 2 cycles late, behind the synchronizers and with its own reset synchronizer. | alarm block | 93.08 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-09 | Pad output monitor | output monitoring | A second pad mux, fed by the SM-07 copy, gives the expected level and enable; a filtered compare with o_pad_out and o_pad_oe. | alarm block, safe level on the safety pins | 87.93 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-10 | Alarm block and error injection | fault collection | Sticky alarms that software cannot mask, a two-wire output with opposite levels, keyed one-shot injection for every detector, and the automatic safe level on pins with gpio_safe_en. | o_safety_alarm_p/n | 0.00 % | 81.48 % | 0.011 | n/a | measured with the software self-test in the netlist: 481 of 568 stuck-at faults of the alarm block are found, lower 95 % bound; no credit against single faults | literature |
| SM-11 | Duplicate synchronizers | hardware redundancy | Second synchronizer for each input and crossing bit. The logic takes a new level only when both agree; a difference of 4 cycles is an alarm. | alarm block | 93.12 % | 99.00 % | 0.02 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-12 | Bus logic check | hardware redundancy | Second copy of the bus parity and response logic with a comparator. | alarm block | 60.96 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-13 | Duplicate safe-state path | hardware redundancy | Second request path, hold flag and override; either path alone reaches the safe level, a difference is an alarm. | alarm block, safe level on the safety pins | 13.81 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |
| SM-14 | External clock monitors (at integration, AOU-04) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Checks i_clk_apb and i_clk_aon for stop and frequency against an independent clock. | SoC alarm, not through the IP | 90.00 % | 90.00 % | 2 | n/a | ISO 26262-5 Annex D, clock monitoring: medium | literature |
| SM-15 | External reset monitor (at integration, AOU-05) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Checks i_rst_n_apb and i_rst_n_aon for reset without request and for missing release. | SoC alarm, not through the IP | 90.00 % | 90.00 % | 2 | n/a | ISO 26262-5 Annex D: medium | literature |
| SM-16 | External start-up LBIST (at integration, AOU-06) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Logic self-test of the IP at each start. | SoC alarm, not through the IP | 0.00 % | 90.00 % | 101 | n/a | assumed stuck-at coverage of at least 90 %, latent faults only | literature |
| SM-17 | Alternate input gate check | hardware redundancy | Second alternate input gate fed by the SM-07 copy with a filtered compare. | alarm block | 89.28 % | 99.00 % | 0.011 | 10 | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | measured |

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
| SM-01 | APB interface parity | continuous | 60.00 % | 60.00 % | 60.00 % | expert | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | - | literature |
| SM-02 | Configuration parity | continuous | 60.00 % | 60.00 % | 60.00 % | expert | ISO 26262-5 Annex D, one parity bit: low; it misses an even number of wrong bits | - | literature |
| SM-03 | Output loopback check | continuous | 60.00 % | 60.00 % | 60.00 % | expert | engineering judgment: low; it compares with the pad flop, not with the register, and stops for a pin whose enable is lost | - | literature |
| SM-04 | Pin lock with restore | continuous | 60.00 % | 60.00 % | 60.00 % | expert | engineering judgment: low; only locked pins, and a wrong copy replaces a good field | - | literature |
| SM-05 | Hardware safe state | continuous | 0.00 % | 0.00 % | 0.00 % | expert | reaction, no diagnostic coverage claimed | - | literature |
| SM-07 | Register and control lockstep (DCLS) | continuous | 99.40 % | 99.40 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-01, FI-11 | measured |
| SM-08 | Always-on lockstep (DCLS) | continuous | 93.08 % | 93.08 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-02, FI-12 | measured |
| SM-09 | Pad output monitor | continuous | 87.93 % | 87.93 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-03, FI-13 | measured |
| SM-10 | Alarm block and error injection | continuous | 0.00 % | 0.00 % | 81.48 % | expert | measured with the software self-test in the netlist: 481 of 568 stuck-at faults of the alarm block are found, lower 95 % bound; no credit against single faults | - | literature |
| SM-11 | Duplicate synchronizers | continuous | 93.12 % | 98.10 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-04, FI-05, FI-06, FI-07, FI-14, FI-15, FI-16, FI-17 | measured |
| SM-12 | Bus logic check | continuous | 60.96 % | 60.96 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-08, FI-18 | measured |
| SM-13 | Duplicate safe-state path | continuous | 13.81 % | 13.81 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-09, FI-19 | measured |
| SM-14 | External clock monitors | continuous | 90.00 % | 90.00 % | 90.00 % | expert | ISO 26262-5 Annex D, clock monitoring: medium | - | literature |
| SM-15 | External reset monitor | continuous | 90.00 % | 90.00 % | 90.00 % | expert | ISO 26262-5 Annex D: medium | - | literature |
| SM-16 | External start-up LBIST | startup | 0.00 % | 0.00 % | 90.00 % | expert | assumed stuck-at coverage of at least 90 %, latent faults only | - | literature |
| SM-17 | Alternate input gate check | continuous | 89.28 % | 89.28 % | 99.00 % | fault_injection | lowest 95 % lower bound of the campaigns of this mechanism; the rows carry the value of their own part. Latent: a detected fault sets a sticky alarm that software cannot mask, so it is not latent | FI-10 | measured |

### Error injection for software tests in silicon

Software uses these controls on the real chip to prove that each mechanism still detects an error and that its alarm arrives. Scope `detector`: the error enters before the check. Scope `alarm`: only the alarm is forced, so the detector stays untested.

| ID | Mechanism | State | Scope | Software control | Injected error | Expected reaction | Return to normal | Guard against unintended use | Hardware, evidence or reason |
|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | implemented | detector | gpio_sfty_inj.det = 11 | inverts the select check bit of the next access | the access is answered with an error, gpio_sfty_sts bit 11, both alarm wires; no safe level | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_bus.sv:88 |
| SM-02 | Configuration parity | implemented | detector | gpio_cchk_ctrl.inj | inverts the stored parity of gpio_oe | gpio_sraw.cfg_err and gpio_sfty_sts bit 10 | the stored parity reloads by itself; software clears the status bit | reset value off and edge triggered; no key; an unintended injection gives one false error report | m_gpio_pad.sv:589 |
| SM-03 | Output loopback check | implemented | detector | gpio_sfty_inj.det = 9 | inverts the compared pad level of the lowest watched pin | gpio_sfty_sts bit 9, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_pad.sv:486 |
| SM-04 | Pin lock with restore | implemented | detector | a write that changes a locked bit | the field differs from its copy for one cycle | gpio_sraw.lck_viol and the old value of the field | the field is restored by hardware; software clears the status bit | needs a register write by software; the pad value does not change | m_gpio_ctrl.sv:1327 |
| SM-05 | Hardware safe state | not applicable | - | - | - | - | - | - | it is a reaction, not a detector; the start-up test asserts i_safe_req from the SoC and reads gpio_safe_sts and the pins |
| SM-07 | Register and control lockstep (DCLS) | implemented | detector | gpio_sfty_inj.det = 0 | inverts one bit at the comparator u_dcls_core | gpio_sfty_sts bit 0, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_dcls.sv:250 |
| SM-08 | Always-on lockstep (DCLS) | implemented | detector | gpio_sfty_inj.det = 1 | inverts one bit at the comparator u_dcls_aon | gpio_sfty_sts bit 1, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_dcls.sv:250 |
| SM-09 | Pad output monitor | implemented | detector | gpio_sfty_inj.det = 6 | inverts one expected bit until the filter reports | gpio_sfty_sts bit 6, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_mon.sv:224 |
| SM-10 | Alarm block and error injection | implemented | detector | gpio_sfty_inj.det = 0 to 11 | each detector in turn; the test reads the status and both wires and clears them | the bit of each detector, both alarm wires, then no alarm after the clear | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_alarm.sv:176 |
| SM-11 | Duplicate synchronizers | implemented | detector | gpio_sfty_inj.det = 4 or 5 | makes one bit of the two channels differ | gpio_sfty_sts bit 4 or 5, both alarm wires, safe level | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_sync.sv:108 |
| SM-12 | Bus logic check | implemented | detector | gpio_sfty_inj.det = 0 | inverts one bit at the comparator u_dcls_core, which also compares the bus response | gpio_sfty_sts bit 0, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_dcls.sv:250 |
| SM-13 | Duplicate safe-state path | implemented | detector | gpio_sfty_inj.det = 8 | inverts the difference of the two safe paths | gpio_sfty_sts bit 8, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_pad.sv:319 |
| SM-14 | External clock monitors | by the integrator | - | - | - | SoC alarm, not through the IP | - | - | AOU-04 |
| SM-15 | External reset monitor | by the integrator | - | - | - | SoC alarm, not through the IP | - | - | AOU-05 |
| SM-16 | External start-up LBIST | by the integrator | - | - | - | SoC alarm, not through the IP | - | - | AOU-06 |
| SM-17 | Alternate input gate check | implemented | detector | gpio_sfty_inj.det = 7 | inverts one expected bit until the filter reports | gpio_sfty_sts bit 7, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key | m_gpio_mon.sv:224 |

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
| SM-12 | gpio_sfty_inj.det = 0 | gpio_sfty_sts bit 0, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr |
| SM-13 | gpio_sfty_inj.det = 8 | gpio_sfty_sts bit 8, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr |
| SM-17 | gpio_sfty_inj.det = 7 | gpio_sfty_sts bit 7, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr |

### Mechanisms found in the RTL

| ID | Name | State in the RTL | Evidence | Note |
|---|---|---|---|---|
| SM-01 | APB interface parity | implemented | m_gpio_bus.sv:104, m_gpio_bus.sv:127, m_gpio_bus.sv:166 |  |
| SM-02 | Configuration parity | implemented | m_gpio_pad.sv:568, m_gpio_pad.sv:588 |  |
| SM-03 | Output loopback check | implemented | m_gpio_pad.sv:432, m_gpio_pad.sv:458 |  |
| SM-04 | Pin lock with restore | implemented | m_gpio_ctrl.sv:1212, m_gpio_ctrl.sv:1265, m_gpio_ctrl.sv:1327 |  |
| SM-05 | Hardware safe state | implemented | m_gpio_pad.sv:166, m_gpio_pad.sv:191 |  |
| SM-07 | Register and control lockstep (DCLS) | implemented | m_gpio_top.sv:879, m_gpio_top.sv:926, m_gpio_dcls.sv:163 |  |
| SM-08 | Always-on lockstep (DCLS) | implemented | m_gpio_top.sv:1011, m_gpio_dcls.sv:163 |  |
| SM-09 | Pad output monitor | implemented | m_gpio_mon.sv:121, m_gpio_mon.sv:151, m_gpio_mon.sv:200 |  |
| SM-10 | Alarm block and error injection | implemented | m_gpio_alarm.sv:118, m_gpio_alarm.sv:152 |  |
| SM-11 | Duplicate synchronizers | implemented | m_gpio_sync.sv:59, m_gpio_sync.sv:81, m_gpio_sync.sv:101 |  |
| SM-12 | Bus logic check | implemented | m_gpio_top.sv:830, m_gpio_top.sv:879 |  |
| SM-13 | Duplicate safe-state path | implemented | m_gpio_pad.sv:240, m_gpio_pad.sv:296, m_gpio_pad.sv:307 |  |
| SM-14 | External clock monitors | external | - |  |
| SM-15 | External reset monitor | external | - |  |
| SM-16 | External start-up LBIST | external | - |  |
| SM-17 | Alternate input gate check | implemented | m_gpio_mon.sv:155 |  |

### Answers to the findings of the RTL scan

| ID | Answer |
|---|---|
| RF-001 | no redundant pair: the synchronizer of the filtered output of the copy (DEC-047) and the reset level synchronizer use the same library cell for different signals |

### Answers to the mechanism candidates of the RTL scan

| ID | Answer |
|---|---|
| SC-001 | SM-10 or its status wiring |
| SC-002 | SM-07, SM-08, SM-12, SM-13 |
| SC-003 | SM-09; no clock or reset monitor exists in the RTL |
| SC-004 | library synchronizer cell; no alarm |
| SC-005 | injection of the detectors, gpio_sfty_inj |
| SC-006 | injection of the detectors, gpio_sfty_inj |
| SC-007 | SM-01 and SM-02 |
| SC-008 | SM-10 or its status wiring |
| SC-009 | SM-09; no clock or reset monitor exists in the RTL |
| SC-010 | injection of the detectors, gpio_sfty_inj |
| SC-011 | SM-07, SM-08, SM-12, SM-13 |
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
| SC-025 | SM-07, SM-08, SM-12, SM-13 |
| SC-026 | SM-01 and SM-02 |
| SC-027 | injection of the detectors, gpio_sfty_inj |
| SC-028 | SM-10 or its status wiring |
| SC-029 | SM-09; no clock or reset monitor exists in the RTL |
| SC-030 | injection of the detectors, gpio_sfty_inj |
| SC-031 | SM-07, SM-08, SM-12, SM-13 |
| SC-032 | SM-01 and SM-02 |
| SC-033 | SM-04 |
| SC-034 | SM-10 or its status wiring |
| SC-035 | SM-09; no clock or reset monitor exists in the RTL |
| SC-036 | injection of the detectors, gpio_sfty_inj |
| SC-037 | SM-07, SM-08, SM-12, SM-13 |
| SC-038 | SM-01 and SM-02 |
| SC-039 | SM-04 |

### Protection of each block (CFG-D)

| Block | State | Protected by | Failure modes without a mechanism |
|---|---|---|---|
| m_gpio_top/Bus logic u_bus | covered | SM-12 | - |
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
| m_gpio_top/u_pad/Pad mux and checks | partly covered | SM-02, SM-03, SM-09, SM-13, SM-17 | FM-084, FM-092 |
| m_gpio_top/u_pad/Second safe-state path | safety mechanism | - | - |
| m_gpio_top/Core copy | safety mechanism | - | - |
| m_gpio_top/u_dcls_core | safety mechanism | - | - |
| m_gpio_top/AON copy | safety mechanism | - | - |
| m_gpio_top/u_dcls_aon | safety mechanism | - | - |
| m_gpio_top/u_mon | safety mechanism | - | - |
| m_gpio_top/Second bus logic | safety mechanism | - | - |
| m_gpio_top/u_alarm | safety mechanism | - | - |

### Protection of each data route (CFG-D)

**R1 Programmed output**

| From | To | Protected by | Note |
|---|---|---|---|
| Bus host and DMA | Bus logic u_bus | SM-01 |  |
| Bus logic u_bus | u_csr | SM-12 |  |
| u_csr | u_ctrl and agreement logic | SM-02, SM-07 |  |
| u_ctrl and agreement logic | Pad mux and checks | SM-02, SM-09 |  |
| Pad mux and checks | Pads and board | SM-03 |  |

**R2 Pin level read by software**

| From | To | Protected by | Note |
|---|---|---|---|
| Pads and board | u_sync_apb, first channel | UNPROTECTED | pads and board are outside the IP (AOU-08) |
| u_sync_apb, first channel | u_ctrl and agreement logic | SM-11 |  |
| u_ctrl and agreement logic | u_csr | SM-07 |  |
| u_csr | Bus logic u_bus | SM-12 |  |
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
| u_csr | Bus logic u_bus | SM-12 |  |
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
| DFI-03 | supply voltage | Supply and temperature | SM-07, SM-08, SM-09, SM-11, SM-12, SM-13, SM-17 | IP and all its mechanisms | one supply | SoC supply and temperature monitor (AOU-07) | - | - | SoC test of the monitors | open until the integrator confirms AOU-07 |
| DFI-04 | short circuit between signals | Placement | SM-07, SM-08, SM-09, SM-11, SM-12, SM-13, SM-17 | main logic and copies | neighbouring cells | spacing and preserved instances (AOU-13) | - | - | distance check in the layout | open, no layout |
| DFI-05 | shared bus or resource | Shared comparator and alarm | SM-07, SM-08, SM-09, SM-11, SM-12, SM-13, SM-17 | all detectors | one alarm block, one comparator in each clock domain | two alarm wires with own flops; self-test of each detector | - | - | fault injection with the self-test | measured, see section FMEDA |
| DFI-06 | common configuration | Shared settings | SM-09, SM-11 | monitor and pad logic | one setting selects the watched pins (gpio_sfty_pin) | the register is inside the lockstep; writes need a key | - | - | simulation of the key, fault injection in u_csr | no undetected fault found |
| DFI-07 | test and debug logic | Test logic | SM-07, SM-08, SM-09, SM-11, SM-12, SM-13, SM-17 | whole IP | scan mode active in operation | scan mode locked by the SoC (AOU-07) | - | - | review of the SoC test control | open until the integrator confirms AOU-07 |
| DFI-08 | clock glitch | Clock glitch | SM-07, SM-08 | main logic and copies | one short clock pulse reaches both | 2 cycles of delay: the same pulse hits different states; SM-14 | - | - | glitch injection in the SoC | open, no glitch was injected |
| DFI-09 | latch-up or local heating | Latch-up | SM-07, SM-08, SM-09, SM-11, SM-12, SM-13, SM-17 | main logic and copies | shared substrate and wells | spacing (AOU-13), latch-up rules of the library, supply monitor (AOU-07) | - | - | physical verification | open, no layout |

## 8. FMEDA results

### Result with other ways of counting

The method counts the hardware of the mechanisms in the total failure rate. This raises the percentage, because a fault in a copy cannot violate a goal alone. The second row counts only the hardware of the GPIO itself. The gates use the first row. Bold values miss the limit of ASIL D (99 %, 99 %, 90 %). Each value is that of the weakest goal, cut and not rounded.

| Case | SPFM permanent | SPFM transient | LFM |
|---|---|---|---|
| As counted by the method | 99.46 % | 99.19 % | 93.45 % |
| GPIO hardware only | **98.93 %** | **98.12 %** | 98.71 % |
| Direct readback flops not used by any safety pin (AOU-09), counted as safe | 99.54 % | 99.29 % | 93.45 % |
| SM-16 finds 80 % instead of 90 % | 99.46 % | 99.19 % | **87.04 %** |
| SM-16 finds 60 % | 99.46 % | 99.19 % | **76.16 %** |
| No SM-14 to SM-16 in the SoC | 99.46 % | 99.19 % | **71.20 %** |

All four goals together in one sum, which the gates do not use: 99.33 % permanent and **98.54 %** transient.

### Measured faults

Faults with a wrong output, given as: alarm / only the response parity at the host / not detected. The reaction from the alarm to the pads was cut, so a wrong pad is a real failure and not the safe level.

| Part | Permanent | Transient |
|---|---|---|
| Registers u_csr | 1107 / 0 / 0 | 522 / 0 / 0 |
| Pin control u_ctrl | 2733 / 0 / 0 | 91 / 0 / 0 |
| Capture u_cap | 371 / 0 / 0 | 25 / 0 / 0 |
| Always-on logic u_aon | 1261 / 0 / 0 | 67 / 0 / 1 |
| Bus reset synchronizer | 3 / 0 / 0 | 4 / 0 / 0 |
| AON reset synchronizers | 10 / 0 / 0 | 10 / 0 / 0 |
| Synchronizers to the bus clock, first channel | 52 / 0 / 0 | 0 / 0 / 0 |
| Synchronizers to the bus clock, second channel | 154 / 0 / 0 | 0 / 0 / 0 |
| Synchronizers to the AON clock, first channel | 117 / 0 / 0 | 0 / 0 / 2 |
| Synchronizers to the AON clock, second channel | 144 / 0 / 0 | 0 / 0 / 2 |
| Pad mux | 389 / 0 / 0 | - |
| Pad function selection | 63 / 0 / 0 | 28 / 0 / 0 |
| Safe control | 19 / 0 / 4 | 2 / 0 / 4 |
| Second safe path | 5 / 0 / 0 | 2 / 0 / 4 |
| Alternate input gates | 32 / 0 / 0 | - |
| Direct readback flops | 0 / 0 / 16 | 0 / 0 / 0 |
| Bus response and access gate | 187 / 0 / 0 | 6 / 0 / 0 |

- **Direct readback flops** have no check. They matter only for pins with `gpio_sync_en` = 0, which AOU-09 excludes for safety inputs. The model still counts them as undetected.
- **Alternate input gates** are checked by SM-17.
- **Safe control:** an upset in one request synchronizer can latch the safe level on both paths, which then agree (OI-11).
- **Few faults, low bound:** a part with four detected faults and none missed gets only 51 %. The low values of the reset rows come mainly from this, not from missed faults.

### Self-test

Stuck-at faults that the software self-test finds in the check logic:

| Part | Found |
|---|---|
| Alarm block | 481 of 568 |
| Comparator of the bus clock | 2495 of 4230 |
| Comparator of the AON clock | 250 of 890 |
| Pad monitor | 566 of 1144 |
| AON copy | 402 of 2310 |
| Second bus logic | 381 of 572 |

The self-test finds 85 % of the faults in the alarm block. It reaches only part of the comparators, because it cannot make each compared bit differ. SM-16 has to find the rest.

### Inputs

- **Shares:** pad and bus logic from the netlist, by the outputs that each cell can reach. Shares inside the other blocks are estimates; one coverage applies to all modes of such a block, so they hardly matter.
- **Safe faults:** none are claimed. Many injected faults had no effect in the test, but another test could show an effect.
- **Synchronizer upsets:** nearly all have no effect, because the logic waits for both channels. Their coverage is the share of all upsets that caused no undetected wrong output.

Limits for ASIL D: SPFM >= 99 %, LFM >= 90 %, PMHF < 1 FIT (10 % share of the item target).

Selected configuration, failure modes ranked by residual failure rate:

| Row | Block | Type | Failure mode | Lambda (FIT) | DC RF | Residual (FIT) |
|---|---|---|---|---|---|---|
| FM-090 | PADL | transient | Hold flag or request lost | 0.01308 | 9.67 % | 0.011816 |
| FM-037 | AONL | transient | Counter or prescaler wrong or stuck | 0.14127 | 92.12 % | 0.011132 |
| FM-092 | PADL | transient | Bit wrong or stuck | 0.01090 | 0.00 % | 0.010901 |
| FM-091 | PADL | transient | Safe level without request | 0.00872 | 9.67 % | 0.007877 |
| FM-024 | CTRLL | transient | Copy bit wrong, or restore of a good field | 0.16314 | 95.94 % | 0.006624 |
| FM-039 | AONL | transient | Wake status or request wrong | 0.05729 | 92.12 % | 0.004515 |
| FM-133 | AONS2 | transient | Level wrong, late or stuck | 0.21700 | 98.10 % | 0.004123 |
| FM-036 | AONL | transient | Level wrong or stuck | 0.05023 | 92.12 % | 0.003958 |
| FM-008 | CSR | transient | Count bit wrong or stuck | 0.52864 | 99.26 % | 0.003912 |
| FM-072 | AONS | transient | Setting bit wrong | 0.31087 | 98.77 % | 0.003824 |
| FM-105 | SAFE2 | transient | Override wrong | 0.00360 | 9.67 % | 0.003252 |
| FM-028 | CTRLL | transient | Edge or level missed or false | 0.06309 | 95.94 % | 0.002561 |
| FM-009 | CSR | transient | Setting bit wrong or stuck | 0.34485 | 99.26 % | 0.002552 |
| FM-029 | CTRLL | transient | Output stuck, lost or false | 0.04907 | 95.94 % | 0.001992 |
| FM-048 | CAP | transient | Word wrong | 0.01400 | 86.68 % | 0.001865 |

The complete tables are in the workbook.

### Result of each safety goal (CFG-D)

| Goal | Text | ASIL | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Limits (SPFM, LFM, PMHF) | Unused allowance | Own modes controlled | Verdict | Failed gates |
|---|---|---|---|---|---|---|---|---|---|---|---|
| SG-01 | The GPIO shall not drive a pin with a wrong level, direction or source without an indication. | D | 99.93 % | 99.65 % | 93.45 % | 0.0208 | >= 99 %, >= 90 %, < 1 FIT | 34.53 % | 99.57 % | PASS | - |
| SG-02 | The GPIO shall not fail to reach or hold the safe level on request, or release it early, without an indication. | D | 99.85 % | 99.37 % | 93.46 % | 0.0371 | >= 99 %, >= 90 %, < 1 FIT | 34.62 % | 99.22 % | PASS | - |
| SG-03 | The GPIO shall not deliver a wrong pin level, captured word or edge count without an indication. | D | 99.46 % | 99.19 % | 94.38 % | 0.0590 | >= 99 %, >= 90 %, < 1 FIT | 19.96 % | 99.10 % | PASS | - |
| SG-04 | The GPIO shall not lose, delay or falsely create an enabled event without an indication. | D | 99.56 % | 99.29 % | 94.21 % | 0.0509 | >= 99 %, >= 90 %, < 1 FIT | 29.03 % | 99.17 % | PASS | - |

Each safety goal is judged on its own and the weakest one decides. A goal counts all failure modes of the blocks that can violate it; modes without effect on it are safe faults. `Own modes controlled` leaves these safe faults out: a low value next to a PASS means that the logic of this goal is weak and only small compared with its blocks. `Unused allowance` is the part of the permitted uncovered failure rate that is still free.

### Result of each block (CFG-D)

A block without protection stays visible here, also when the total passes.

| Block | Name | SPFM perm. | SPFM trans. | Residual (FIT) | Part of all residual | Note |
|---|---|---|---|---|---|---|
| PADL | Pad mux and checks | 95.66 % | 81.38 % | 0.033906 | 31.94 % | below the target |
| AONL | u_aon | 99.69 % | 92.12 % | 0.020021 | 18.86 % | below the target |
| CTRLL | u_ctrl and agreement logic | 99.85 % | 95.94 % | 0.015598 | 14.69 % | below the target |
| CSR | u_csr | 99.66 % | 99.28 % | 0.009347 | 8.80 % | - |
| AONS | u_sync_lvl, u_sync_wake, first | 96.82 % | 98.77 % | 0.005895 | 5.55 % | below the target |
| SAFE2 | Second safe-state path | 99.02 % | 9.67 % | 0.005440 | 5.12 % | mechanism, counted in the LFM |
| AONS2 | u_sync_lvl, u_sync_wake, second | 97.40 % | 98.10 % | 0.004258 | 4.01 % | mechanism, counted in the LFM |
| CTRLS | u_sync_apb, first channel | 93.12 % | 98.34 % | 0.003862 | 3.63 % | below the target |
| CAP | u_cap | 98.97 % | 86.68 % | 0.003742 | 3.52 % | below the target |
| RSTS | Reset synchronizers | 65.94 % | 67.52 % | 0.001506 | 1.41 % | below the target |
| CTRLS2 | u_sync_apb, second channel | 97.56 % | 98.99 % | 0.001069 | 1.00 % | mechanism, counted in the LFM |
| PADS1 | Safe request synchronizer | 62.86 % | 9.67 % | 0.000912 | 0.85 % | weak |
| TOPL | Bus logic u_bus | 99.00 % | 94.67 % | 0.000597 | 0.56 % | below the target |
| LSA | Core copy | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| LSAC | u_dcls_core | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| LSN | AON copy | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| LSNC | u_dcls_aon | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| PMON | u_mon | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| TOPL2 | Second bus logic | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| ALM | u_alarm | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |

### Sensitivity of the verdict (CFG-D)

Verdict of CFG-D with other inputs:

| Changed input | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Weakest goal | Verdict |
|---|---|---|---|---|---|---|
| As modelled | 99.46 % | 99.19 % | 93.45 % | 0.0590 | SG-03 | PASS |
| Equal shares for all failure modes of a block | 99.09 % | 99.02 % | 93.70 % | 0.0681 | SG-02 | PASS |
| No safe faults | 99.46 % | 99.19 % | 93.45 % | 0.0590 | SG-03 | PASS |
| All base failure rates doubled | 99.46 % | 99.19 % | 93.45 % | 0.1181 | SG-03 | PASS |

Coverage of one mechanism that may be lost, as a fraction of its value, while every gate still passes. A mechanism that decides the verdict needs evidence first:

| Mechanism | Name | Coverage that may be lost | Meaning | Coverage method |
|---|---|---|---|---|
| SM-07 | Register and control lockstep (DCLS) | 1.22 % | DECIDES THE VERDICT | fault_injection |
| SM-11 | Duplicate synchronizers | 1.51 % | DECIDES THE VERDICT | fault_injection |
| SM-16 | External start-up LBIST | 5.98 % | DECIDES THE VERDICT | expert |
| SM-08 | Always-on lockstep (DCLS) | 7.95 % | DECIDES THE VERDICT | fault_injection |
| SM-01 | APB interface parity | none is needed | - | expert |
| SM-02 | Configuration parity | none is needed | - | expert |
| SM-03 | Output loopback check | none is needed | - | expert |
| SM-04 | Pin lock with restore | none is needed | - | expert |
| SM-05 | Hardware safe state | none is needed | - | expert |
| SM-09 | Pad output monitor | none is needed | - | fault_injection |
| SM-10 | Alarm block and error injection | none is needed | - | expert |
| SM-12 | Bus logic check | none is needed | - | fault_injection |
| SM-13 | Duplicate safe-state path | none is needed | - | fault_injection |
| SM-14 | External clock monitors | none is needed | - | expert |
| SM-15 | External reset monitor | none is needed | - | expert |
| SM-17 | Alternate input gate check | none is needed | - | fault_injection |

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

CFG-D is the design as built and the approved set. CFG-1 is the same RTL with `PARA_ASIL_TARGET` = 0. CFG-DN shows the result when the SoC part is missing.

The added area is 122 % of the functional logic of the same build. That logic already contains the difference filters of the synchronizers; compared with the build of level 0 the total grows by about 167 %.

| Config | Name | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Verdict | Failed gates | Weakest goal | Worst row | At integration | Element alone |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| CFG-0 | No mechanism | 30.91 % | 26.88 % | 82.89 % | 2.1343 | 0.00 % | 36.2 | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF | SG-03 | FM-008 | - | same |
| CFG-1 | PARA_ASIL_TARGET = 0 | 30.91 % | 26.88 % | 90.13 % | 2.1343 | 0.00 % | 54.5 | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF | SG-03 | FM-008 | SM-14, SM-15, SM-16 | FAIL (estimate), 44.1 |
| CFG-D | As built, level 2 | 99.46 % | 99.19 % | 93.45 % | 0.0590 | 122.04 % | 92.9 | PASS (estimate) | - | SG-03 | FM-090 | SM-14, SM-15, SM-16 | FAIL (estimate), 79.8 |
| CFG-DN | As built, SoC part missing | 99.46 % | 99.19 % | 71.20 % | 0.0591 | 122.04 % | 79.8 | FAIL (estimate) | LFM | SG-02 | FM-090 | - | same |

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
| CFG-D | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-13, SM-17, SM-14, SM-15, SM-16 | PARA_ASIL_TARGET = 2, with the SoC part |
| CFG-DN | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-13, SM-17 | when the integrator leaves out SM-14 to SM-16 |

### Least hardware for ASIL D

Designs that reach every gate:

| Design | Aim | Mechanisms | Area | Latency (cycles) | Unused allowance | Weakest goal | Verdict | Proof |
|---|---|---|---|---|---|---|---|---|
| Selected: CFG-D | choice of the user | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-13, SM-17, SM-14, SM-15, SM-16 | 122.04 % | 0 | 19.96 % | SG-03 | PASS | - |
| Smallest area | least added area that passes | SM-03, SM-07, SM-08, SM-10, SM-11, SM-16 | 114.35 % | 0 | 16.66 % | SG-03 | PASS | proven minimum |
| Balanced | least added area that keeps 25 % of every allowance unused | no set found | - | - | - | - | FAIL | proven: none exists |
| Largest margin | largest margin that was found | SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-16 | 120.78 % | 0 | 19.96 % | SG-03 | PASS | best found |

The search obeys every gate of every goal, the fault tolerant time, the alarm path, `requires` and `excludes`, the measures against dependent failures, and the limits in `optimize`. It cannot know a reason that is missing in the model: a mechanism that serves availability, debug or a customer requirement belongs in `optimize.must`.

What each mechanism of CFG-D buys:

| Mechanism | Name | Added kgate | Latency (cycles) | Power | Verification effort | Residual FIT it removes | FIT per kgate | What fails without it |
|---|---|---|---|---|---|---|---|---|
| SM-07 | Register and control lockstep (DCLS) | 73.48 | 0 | low | done in simulation, see dv_spec | 1.538796 | 0.020940 | SPFM permanent, SPFM transient, PMHF, SM-09 needs it, SM-12 needs it, SM-13 needs it, SM-17 needs it |
| SM-08 | Always-on lockstep (DCLS) | 13.88 | 0 | low | done in simulation, see dv_spec | 0.250704 | 0.018061 | SPFM permanent, SPFM transient |
| SM-09 | Pad output monitor | 4.63 | 0 | low | done in simulation, see dv_spec | 0.007087 | 0.001531 | extra: the lockstep ends before the pad mux |
| SM-11 | Duplicate synchronizers | 3.80 | 0 | low | done in simulation, see dv_spec | 0.646296 | 0.169899 | SPFM permanent, SPFM transient, SM-07 needs it, SM-08 needs it |
| SM-10 | Alarm block and error injection | 1.09 | 0 | low | done in simulation, see dv_spec | 0.000000 | 0.000000 | SM-07 needs it, SM-08 needs it, SM-09 needs it, SM-12 needs it, SM-13 needs it, SM-17 needs it, alarm path |
| SM-13 | Duplicate safe-state path | 1.02 | 0 | low | done in simulation, see dv_spec | -0.002736 | -0.002693 | extra: approved for ASIL D |
| SM-12 | Bus logic check | 0.56 | 0 | low | done in simulation, see dv_spec | 0.001454 | 0.002593 | extra: approved for ASIL D |
| SM-01 | APB interface parity | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: the error answer blocks a bad access |
| SM-02 | Configuration parity | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: watches the pad settings in the main logic |
| SM-03 | Output loopback check | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: the only check that reaches the pad |
| SM-04 | Pin lock with restore | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: protects locked settings against software |
| SM-05 | Hardware safe state | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000000 | no gates | extra: the reaction itself |
| SM-14 | External clock monitors | 0.00 | 0 | low | by the integrator | 0.000000 | no gates | extra: common cause: clock |
| SM-15 | External reset monitor | 0.00 | 0 | low | by the integrator | 0.000000 | no gates | extra: common cause: reset |
| SM-16 | External start-up LBIST | 0.00 | 0 | low | by the integrator | 0.000000 | no gates | LFM |
| SM-17 | Alternate input gate check | 0.00 | 0 | low | done in simulation, see dv_spec | 0.000212 | no gates | extra: approved for ASIL D |

## 10. Verification and fault injection plan

The campaigns ran on 2026-12-30 on a generic gate netlist of the 8-pin build (CFG-ASILD). Every gate and flop of the functional blocks was tested with both stuck-at faults; u_csr and the copies by random samples. The sample sizes were fixed before the run. The script is `verification_v2/scripts/run_fi.py`, the results are in `verification_v2/logs/fault_injection_summary.csv`.

An earlier campaign, which `verification_v2/dv_spec.md` reported until 2026-12-29, counted pins that the alarm itself had put into the safe state as wrong outputs. It showed too many detected faults. None of its values is used here.

The coverage values do not contain faults in the clock tree, in the reset source, in the supply, or between wires.

| ID | Target | Fault model | Level | Mechanism | Faults / fault list | Faults needed | Confidence | Workload | Observation points | Diagnostic points | Window (ms) | Pass criterion | Measured coverage |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| FI-01 | u_csr, u_ctrl, u_cap, bus reset | stuck-at 0 and 1 | netlist | SM-07 | 7974 / 7974 | 367 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | u_csr: random sample of 2000, size fixed before the run; other blocks: every fault of the list | 100.00 %, lower bound 99.90 % |
| FI-02 | u_aon, AON resets | stuck-at 0 and 1 | netlist | SM-08 | 2332 / 2332 | 330 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 99.69 % |
| FI-03 | pad mux and selection | stuck-at 0 and 1 | netlist | SM-09 | 506 / 506 | 219 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 99.15 % |
| FI-04 | first synchronizers AONS | stuck-at 0 and 1 | netlist | SM-11 | 2252 / 2252 | 329 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 96.82 % |
| FI-05 | first synchronizers CTRLS | stuck-at 0 and 1 | netlist | SM-11 | 832 / 832 | 264 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 93.12 % |
| FI-06 | second synchronizers AONS2 | stuck-at 0 and 1 | netlist | SM-11 | 380 / 292 | 167 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | random sample, size fixed before the run | 100.00 %, lower bound 97.40 % |
| FI-07 | second synchronizers CTRLS2 | stuck-at 0 and 1 | netlist | SM-11 | 380 / 112 | 87 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | random sample, size fixed before the run | 100.00 %, lower bound 97.56 % |
| FI-08 | bus response and access gate | stuck-at 0 and 1 | netlist | SM-12 | 298 / 298 | 169 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 97.98 % |
| FI-09 | safe control, both paths | stuck-at 0 and 1 | netlist | SM-13 | 76 / 76 | 64 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 85.71 %, lower bound 68.51 % |
| FI-10 | alternate input gates | stuck-at 0 and 1 | netlist | SM-17 | 32 / 32 | 30 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every fault of the list once | 100.00 %, lower bound 89.28 % |
| FI-11 | u_csr, u_ctrl, u_cap, bus reset | bit flip in a flop | netlist | SM-07 | 2318 / 2318 | 330 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | u_csr: random sample of 1726, size fixed before the run; other blocks: every fault of the list | 100.00 %, lower bound 99.40 % |
| FI-12 | u_aon, AON resets | bit flip in a flop | netlist | SM-08 | 356 / 356 | 186 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every flop at least twice at random times | 98.71 %, lower bound 93.08 % |
| FI-13 | pad mux and selection | bit flip in a flop | netlist | SM-09 | 32 / 32 | 30 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every flop at least twice at random times | 100.00 %, lower bound 87.93 % |
| FI-14 | first synchronizers AONS | bit flip in a flop | netlist | SM-11 | 592 / 592 | 234 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; every flop at least twice at random times | 99.66 %, lower bound 98.77 % |
| FI-15 | first synchronizers CTRLS | bit flip in a flop | netlist | SM-11 | 228 / 228 | 144 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; every flop at least twice at random times | 100.00 %, lower bound 98.34 % |
| FI-16 | second synchronizers AONS2 | bit flip in a flop | netlist | SM-11 | 380 / 146 | 106 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; random sample, size fixed before the run | 99.47 %, lower bound 98.10 % |
| FI-17 | second synchronizers CTRLS2 | bit flip in a flop | netlist | SM-11 | 380 / 56 | 49 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | controlled: no wrong output, or an alarm; random sample, size fixed before the run | 100.00 %, lower bound 98.99 % |
| FI-18 | bus response and access gate | bit flip in a flop | netlist | SM-12 | 6 / 6 | 6 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every flop at least twice at random times | 100.00 %, lower bound 60.96 % |
| FI-19 | safe control, both paths | bit flip in a flop | netlist | SM-13 | 32 / 32 | 30 | 95 %, +/- 5 % | t_sfty_load at 8 pins, seeds 1 and 2: bus, pins, events, capture, wake-up and safe request, fault at a random time | all functional outputs, against the fault-free netlist; the reaction from the alarm to the pads is cut | o_safety_alarm_p/n | 0.018 | every flop at least twice at random times | 33.33 %, lower bound 13.81 % |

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
| OI-10 | A single upset of the clear ready flag of the wake logic (reg_rdy_dly in m_gpio_aon, 4 flops) makes the output fall for one AON cycle. The comparator reports a difference of this output only after 4 cycles in a row, because the output may fall without a clock. One such upset gave two wrong bus reads without an alarm. | RTL designer | counted as undetected in the transient coverage of the always-on logic; decide whether to change the RTL |
| OI-11 | An upset in one request synchronizer of the safe control while the latch is on sets both hold flags, because since DEC-045 (fix of BUG-019) a rising edge of either request sets both. The pads go to the safe level without a request, the two safe paths agree and no alarm comes. In the campaign 8 of 12 flips in the safe control with a wrong output and 4 of 28 stuck-at faults raised no alarm. | RTL designer | the pads are at their safe level and gpio_safe_sts shows the hold, but the function stops until software releases it; counted as undetected; decide whether to change the RTL |
| OI-08 | Some faults of the first safe path stay hidden: a delayed latch setting stuck at 1 while the latch is on, and a lost edge of one request, because the edge of the other request sets both hold flags (DEC-045). | safety engineer | latent; no output is wrong without a second fault |

## 12. Improvement recommendations

Status `done` means that the change is in the RTL and passed the regression.

The effect is that of the recommendation alone, added to CFG-D.

| ID | Priority | Finding | Change | Mechanisms | Blocks | Effect | Alternative | Verification | Status |
|---|---|---|---|---|---|---|---|---|---|
| REC-01 | must | Registers and control logic hold about 75 % of the gates and have no complete check; output data, counters, events and interrupts have none. | Add SM-07 in one new module: second copy of u_csr, control logic and u_cap, with own reset synchronizer. Move the synchronizers of u_ctrl and u_cap out of the copied logic first. | SM-07 | u_csr, u_ctrl and agreement logic, u_cap, Reset synchronizers | not visible in the metrics | SM-06, parity on all registers: about 10 % area, but it misses two wrong bits and all logic. | Fault injection in each register and each control function; present regression with PARA_ASIL_TARGET = 0. | done |
| REC-02 | must | Filter, debounce and wake-up have no check. | Add SM-08: second copy in the AON clock behind the synchronizers. | SM-08 | u_aon, Reset synchronizers | not visible in the metrics | Software compares the filtered level with gpio_in: slow and no help while asleep. | Fault injection in each filter, debounce and wake flop. | done |
| REC-03 | must | The loopback check compares with the output flop (m_gpio_pad.sv:323), so a wrong flop passes, and it stops when the enable flop is lost. | Add SM-09: compare o_pad_out and o_pad_oe with the value from the copy. | SM-09 | Pad mux and checks | not visible in the metrics | Loopback against the register value: covers GPIO pins only, not alternate functions. | Force each mux output and selection bit. | done |
| REC-04 | must | All present errors share o_int_sys with normal events and are masked after reset; there is no automatic reaction. | Add SM-10: sticky alarm that cannot be masked, two-wire output, keyed error injection, automatic safe level. | SM-10 | u_alarm | not visible in the metrics | Route each alarm to its own interrupt: still depends on software. | Inject each error and check status, both wires and the pins. | done |
| REC-05 | must | One synchronizer for each input and crossing bit; one wrong bit gives a wrong level or a false event. Needed for ASIL D. Without it the ASIL B set (CFG-B0) stays below 90 % when only the hardware of the GPIO itself is counted. | Add SM-11: second synchronizer, new level only when both agree. | SM-11 | u_sync_lvl, u_sync_wake, first, u_sync_apb, first channel, u_cap | not visible in the metrics | Read safety inputs on two pins in software: uses pins and software time. | Fault injection in each synchronizer flop; metastability model. | done |
| REC-06 | must | Bus response and parity logic have no check behind the parity check. Needed for ASIL D. | Add SM-12: second copy with comparator. | SM-12 | Bus logic u_bus | not visible in the metrics | Read back each write in software: does not protect reads. | Fault injection on each response signal. | done |
| REC-07 | must | The safe-state path is a single channel (m_gpio_pad.sv:154). Needed for ASIL D. | Add SM-13: second request path, hold flag and override. | SM-13 | Safe request synchronizer, Pad mux and checks | not visible in the metrics | The SoC cuts the supply of the outputs instead. | Force each term of one path; the pins must still reach the safe level. | done |
| REC-12 | must | The gate for alternate inputs has no check; a stuck gate gives a peripheral a wrong level (m_gpio_pad.sv, alternate input gate). It was half of the remaining permanent faults of the first ASIL D set (CFG-D0), which misses the 99 % target. | Add SM-17: second input gate with a filtered compare. | SM-17 | Pad mux and checks | not visible in the metrics | End-to-end protection of the peripheral data by the SoC (AOU-08). | Force each gated input. | done |
| REC-08 | should | The configuration parity loads its reference again after an error, so an error is reported once, and it does not cover gpio_out or the lock copies. | Keep the reference until software writes the register, and add gpio_out. SM-07 makes this unnecessary for ASIL B and D. | SM-02, SM-04 | Pad mux and checks, u_ctrl and agreement logic | not visible in the metrics | Accept it and rely on SM-07. | Flip one stored bit, clear the status, and check that the error returns. | proposed |
| REC-09 | should | The loopback check has no error injection, so a dead check is found only by the SoC self-test. | Add an injection that inverts the compared pad level of one pin. | SM-03 | Pad mux and checks | not visible in the metrics | Test with an external short at production only. | Inject and check gpio_ochk_sts. | done |
| REC-10 | should | The parity injection acts only on read data (m_gpio_top.sv:1041); the request checker cannot be tested by software. | Add an injection that inverts one received check bit. | SM-01 | Bus logic u_bus | not visible in the metrics | The bus host sends a wrong check bit, if it can. | Inject and check PSLVERR and gpio_par_sts. | done |

### Effect of further mechanisms

Start: CFG-D As built, level 2

| SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Failed gates |
|---|---|---|---|---|---|---|
| 99.46 % | 99.19 % | 93.45 % | 0.0590 | 122.04 % | 92.9 | none |

CFG-D reaches every gate (estimate).

Largest residual failure modes that remain at the end of the path:

| Row | Block | Type | Failure mode | DC RF | Residual (FIT) |
|---|---|---|---|---|---|
| FM-090 | Pad mux and checks | transient | Hold flag or request lost | 9.67 % | 0.011816 |
| FM-037 | u_aon | transient | Counter or prescaler wrong or stuck | 92.12 % | 0.011132 |
| FM-092 | Pad mux and checks | transient | Bit wrong or stuck | 0.00 % | 0.010901 |
| FM-091 | Pad mux and checks | transient | Safe level without request | 9.67 % | 0.007877 |
| FM-024 | u_ctrl and agreement logic | transient | Copy bit wrong, or restore of a good field | 95.94 % | 0.006624 |
| FM-039 | u_aon | transient | Wake status or request wrong | 92.12 % | 0.004515 |
| FM-133 | u_sync_lvl, u_sync_wake, second | transient | Level wrong, late or stuck | 98.10 % | 0.004123 |
| FM-036 | u_aon | transient | Level wrong or stuck | 92.12 % | 0.003958 |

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
| Functional verification covers every requirement | done | verification_v2/dv_spec.md: 560 of 560 runs, 31 of 31 planted faults found; engineer sign-off open | - |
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
| Versions of specification, RTL, model and evidence are recorded | done | git, commit 5319dea | - |
| Confidence in the tools is assessed | open | - | safety engineer: no tool qualification |

### Redundancy in the netlist

An equivalence check does not find a merged copy; the cells have to be counted in the netlist.

| ID | Mechanism | Kept through synthesis, test insertion and layout by |
|---|---|---|
| SM-07 | Register and control lockstep (DCLS) | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-08 | Always-on lockstep (DCLS) | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-09 | Pad output monitor | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-11 | Duplicate synchronizers | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-12 | Bus logic check | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-13 | Duplicate safe-state path | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |
| SM-17 | Alternate input gate check | instances u_dont_touch_* keep their name in synthesis, test insertion and layout; the netlist check counts the flops of both copies (AOU-13) |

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
