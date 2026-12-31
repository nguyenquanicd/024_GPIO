# GPIO_ASIL_D Safety Manual

For the integrator of this element. The analysis behind it is in the safety specification and the FMEDA workbook.

| Item | Value |
|---|---|
| Version / date | 0.4 / 2026-12-30 |
| Capability | ASIL D |
| Development | SEooC |
| Configuration | CFG-D As built, level 2 |
| Result | PASS (estimate, not for sign-off) |
| PMHF of the weakest goal | 0.0590 FIT |
| Share of the item target used as budget | 10.00 % |
| Operating hours | 10000 |
| Multiple-point fault detection interval | 12 h |

## 1. Safety goals and safe states

| Goal | Text | ASIL | Status | Safe state | FTTI (ms) |
|---|---|---|---|---|---|
| SG-01 | The GPIO shall not drive a pin with a wrong level, direction or source without an indication. | D | assumed | Safety pins at the programmed safe level, alarm raised | 10 |
| SG-02 | The GPIO shall not fail to reach or hold the safe level on request, or release it early, without an indication. | D | assumed | Safety pins at the programmed safe level, alarm raised | 10 |
| SG-03 | The GPIO shall not deliver a wrong pin level, captured word or edge count without an indication. | D | assumed | Alarm raised, data treated as invalid | 10 |
| SG-04 | The GPIO shall not lose, delay or falsely create an enabled event without an indication. | D | assumed | Alarm raised | 10 |

## 2. What the integrator must do

The capability above is valid only when every row is confirmed for the target system.

| ID | Topic | Assumption of Use | How to confirm it | Status |
|---|---|---|---|---|
| AOU-01 | Safety goals | The goals, the FTTI of 10 ms and the safe states are assumed; the integrator confirms them for the item. An unneeded safe state is an availability problem only. | compare with the item HARA | open |
| AOU-02 | Failure rates | The failure rates are assumed values, not foundry data, and the GPIO gets 10 % of the item failure budget over 10 000 h. Replace them before any use as evidence. | replace the values and run the model again | open |
| AOU-03 | Timing | Detection may use half of the FTTI. The programmed debounce time comes on top, up to about 157 ms. | add the programmed debounce time to the reaction time | open |
| AOU-04 | Clocks | The SoC monitors both clocks for stop and wrong frequency: coverage 90 %, detection within 1 ms, tested at start-up. | stop and slow each clock in the SoC test | open |
| AOU-05 | Resets | The SoC monitors both reset inputs for an unintended or missing reset: coverage 90 %, detection within 1 ms, tested at start-up. | pulse and hold each reset in the SoC test | open |
| AOU-06 | Self-test | The SoC runs a logic self-test with at least 90 % stuck-at coverage at each start, before the pins are used. The time between two starts is at most 12 h (assumed, approved 2026-12-29). | fault simulation report of the self-test | open |
| AOU-07 | Supply, temperature, scan | The SoC monitors supply and temperature, and scan mode is locked in operation. | review of the SoC monitors and of the scan lock | open |
| AOU-08 | Outside the GPIO | Pads, board, sensors and the data of alternate functions are outside; the GPIO is responsible only for their routing. | review of the pad and board analysis | open |
| AOU-09 | Safety inputs | Pins with a safety function use gpio_sync_en = 1, because the direct readback path cannot be protected. | read gpio_sync_en after configuration | open |
| AOU-10 | Safety outputs | Software selects each safety pin in gpio_sfty_pin, sets gpio_safe_en for each safety output, locks it, and switches on the loopback check; only this check reaches the pad. | read gpio_safe_en, gpio_lock_sts, gpio_ochk_en and gpio_sfty_pin after configuration | open |
| AOU-11 | Alarm | The SoC evaluates both wires of o_safety_alarm_p/n. Each start runs the self-test of all 12 detectors (sequence in section 11.2 of the specification) before the pins are used. | run the self-test and drop each alarm wire in the SoC test | open |
| AOU-12 | Response parity | The bus host checks the parity of ready, read data and error answer, and treats a parity error as a safety fault. Not needed for the result at ASIL D. | invert each response check bit at the host (gpio_par_ctrl.inj for bit 0) | open |
| AOU-13 | Preserved copies | Synthesis, test insertion and layout keep all instances u_dont_touch_*, and the copies are placed apart from the main logic (specification ASM-016). | count the flops of both copies in the final netlist; measure the distance in the layout | open |
| AOU-14 | Watched pins | A watched pin holds each level for at least 1.5 periods of the slower destination clock, and an alternate function on it holds each level for at least 8 bus cycles (specification ASM-014, ASM-015). | compare the signal timing of each watched pin | open |
| AOU-15 | After a lockstep alarm | After a real lockstep alarm the SoC resets the domain and configures the GPIO again; a clear alone does not repair two copies that differ. | inject a real difference in simulation of the SoC | open |

These mechanisms are outside the element, but the result counts them. Without them the element has the result FAIL.

| ID | Mechanism to provide | Coverage needed | Detection and reaction (ms) | Assumption of Use |
|---|---|---|---|---|
| SM-14 | External clock monitors | 90.00 % | 2 | AOU-04 |
| SM-15 | External reset monitor | 90.00 % | 2 | AOU-05 |
| SM-16 | External start-up LBIST | 90.00 % of the latent stuck-at faults | 101 | AOU-06 |

## 3. Alarms and reaction

Collector: ALM (u_alarm). Output: o_safety_alarm_p/n. Reaction: Each detector sets a sticky bit that software cannot mask. The alarm drives two opposite wires and puts the pins with gpio_safe_en to the safe level without software; a bus parity error raises the alarm only. SM-14 to SM-16 report to the SoC directly.

| ID | Mechanism | Alarm | Detection (ms) | Reaction (ms) | Corrected error visible through |
|---|---|---|---|---|---|
| SM-01 | APB interface parity | error answer, gpio_sraw.par_err, gpio_sfty_sts bit 11 | 0.001 | 1 | - |
| SM-02 | Configuration parity | gpio_sraw, and gpio_sfty_sts bit 10 with the safe level | 0.001 | 1 | - |
| SM-03 | Output loopback check | gpio_sraw, and gpio_sfty_sts bit 9 with the safe level | 1 | 1 | - |
| SM-04 | Pin lock with restore | gpio_sraw.lck_viol to o_int_sys, maskable | 0.001 | 1 | - |
| SM-05 | Hardware safe state | gpio_sraw.safe | 0.001 | 0.001 | - |
| SM-07 | Register and control lockstep (DCLS) | alarm block, safe level on the safety pins | 0.001 | 0.01 | - |
| SM-08 | Always-on lockstep (DCLS) | alarm block | 0.001 | 0.01 | - |
| SM-09 | Pad output monitor | alarm block, safe level on the safety pins | 0.001 | 0.01 | - |
| SM-10 | Alarm block and error injection | o_safety_alarm_p/n | 0.001 | 0.01 | - |
| SM-11 | Duplicate synchronizers | alarm block | 0.01 | 0.01 | a lasting difference sets gpio_sfty_sts bit 4 or 5; one short upset leaves no wrong level and is not counted |
| SM-12 | Bus logic check | alarm block | 0.001 | 0.01 | - |
| SM-13 | Duplicate safe-state path | alarm block, safe level on the safety pins | 0.001 | 0.01 | - |
| SM-14 | External clock monitors | SoC alarm, not through the IP | 1 | 1 | - |
| SM-15 | External reset monitor | SoC alarm, not through the IP | 1 | 1 | - |
| SM-16 | External start-up LBIST | SoC alarm, not through the IP | 100 | 1 | - |
| SM-17 | Alternate input gate check | alarm block | 0.001 | 0.01 | - |

## 4. Tests that software runs

| ID | Mechanism | Runs | Longest interval (h) | Error injection | Expected reaction | Return to normal | Guard |
|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | continuous | - | gpio_sfty_inj.det = 11 | the access is answered with an error, gpio_sfty_sts bit 11, both alarm wires; no safe level | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key |
| SM-02 | Configuration parity | continuous | - | gpio_cchk_ctrl.inj | gpio_sraw.cfg_err and gpio_sfty_sts bit 10 | the stored parity reloads by itself; software clears the status bit | reset value off and edge triggered; no key; an unintended injection gives one false error report |
| SM-03 | Output loopback check | continuous | - | gpio_sfty_inj.det = 9 | gpio_sfty_sts bit 9, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key |
| SM-04 | Pin lock with restore | continuous | - | a write that changes a locked bit | gpio_sraw.lck_viol and the old value of the field | the field is restored by hardware; software clears the status bit | needs a register write by software; the pad value does not change |
| SM-05 | Hardware safe state | continuous | - | - | - | - | - |
| SM-07 | Register and control lockstep (DCLS) | continuous | - | gpio_sfty_inj.det = 0 | gpio_sfty_sts bit 0, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key |
| SM-08 | Always-on lockstep (DCLS) | continuous | - | gpio_sfty_inj.det = 1 | gpio_sfty_sts bit 1, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key |
| SM-09 | Pad output monitor | continuous | - | gpio_sfty_inj.det = 6 | gpio_sfty_sts bit 6, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key |
| SM-10 | Alarm block and error injection | continuous | - | gpio_sfty_inj.det = 0 to 11 | the bit of each detector, both alarm wires, then no alarm after the clear | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key |
| SM-11 | Duplicate synchronizers | continuous | - | gpio_sfty_inj.det = 4 or 5 | gpio_sfty_sts bit 4 or 5, both alarm wires, safe level | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key |
| SM-12 | Bus logic check | continuous | - | gpio_sfty_inj.det = 0 | gpio_sfty_sts bit 0, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key |
| SM-13 | Duplicate safe-state path | continuous | - | gpio_sfty_inj.det = 8 | gpio_sfty_sts bit 8, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key |
| SM-17 | Alternate input gate check | continuous | - | gpio_sfty_inj.det = 7 | gpio_sfty_sts bit 7, both alarm wires, safe level on pins with gpio_safe_en | the injection ends by itself; software clears the bit with gpio_sfty_clr | reset value 0, one shot, accepted only as the next access after the key 0x5AFEC0DE in gpio_sfty_key |

For each row with an error injection: bring the element into the state that the guard requires, clear the status, activate the control, wait for the expected reaction, return to normal and check that no alarm is left. Treat a missing reaction as a failure of the mechanism.

## 5. Configurations

| Config | Mechanisms | Result | Area | PMHF (FIT) | Note |
|---|---|---|---|---|---|
| CFG-0 | none | FAIL | 0.00 % | 2.1343 | reference point |
| CFG-1 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-14, SM-15, SM-16 | FAIL | 0.00 % | 2.1343 | safety level off: only the checks that existed before |
| CFG-D (this manual) | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-13, SM-17, SM-14, SM-15, SM-16 | PASS | 122.04 % | 0.0590 | PARA_ASIL_TARGET = 2, with the SoC part |
| CFG-DN | SM-01, SM-02, SM-03, SM-04, SM-05, SM-07, SM-08, SM-09, SM-10, SM-11, SM-12, SM-13, SM-17 | FAIL | 122.04 % | 0.0591 | when the integrator leaves out SM-14 to SM-16 |

## 6. Failure modes at the boundary

The rate is the total of the goals that the failure can violate. It must not be added over the rows.

| Port | Failure mode | Goals | Residual rate of these goals (FIT, upper bound) | How the integrator sees it |
|---|---|---|---|---|
| o_pad_out, o_pad_oe | wrong level or direction | SG-01, SG-02 | 0.0371 | o_safety_alarm_p/n and the safe level |
| APB response | wrong data or no answer | SG-01, SG-02, SG-03, SG-04 | 0.0590 | alarm |
| o_int_*, o_evt_pin, DMA requests | lost, late or false | SG-04 | 0.0509 | o_safety_alarm_p/n |
| o_int_wake | lost or false | SG-04 | 0.0509 | o_safety_alarm_p/n, also in sleep |
| o_alt0_in, o_alt1_in | wrong level | SG-03 | 0.0590 | o_safety_alarm_p/n |
| o_safety_alarm_p/n | one wire stuck | SG-01, SG-02, SG-03, SG-04 | 0.0590 | wires not opposite, or the self-test |

## 7. Failure rate assumptions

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

The integrator scales the rates when the mission profile, the package or the technology differs.

## 8. Responsibilities

| Activity | Supplier of the element | Integrator |
|---|---|---|
| Safety goals, ASIL and FTTI | assumes them (SEooC) | confirms them for the item |
| Clock, reset, supply monitors and LBIST | states the needed coverage | builds and tests them |
| Self-test of the detectors | delivers hardware and sequence | runs it at each start and reacts |
| Preserved copies | names the instances | checks netlist and layout |
