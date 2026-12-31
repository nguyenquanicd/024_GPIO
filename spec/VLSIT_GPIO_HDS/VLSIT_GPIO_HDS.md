---
document_type: asic_ip_design_specification
document_id: "VLSIT-GPIO-SPEC"
title: "GPIO Design Specification"
ip_name: "GPIO"
version: "2.0-draft1"
status: "Draft"
language: "SystemVerilog IEEE 1800-2017"
rtl_rules: "VLSIT_RTL_Design_Rule.md"
csr_spec: "VLSIT_GPIO_CSR.xlsx"
---

# GPIO Design Specification

> **Purpose:** Normative design contract for architecture, RTL, verification, DFT, and physical integration of the GPIO IP, release 2.1.
>
> Requirement terms: **shall** = mandatory and testable; **should** = recommended; **may** = optional. Every mandatory requirement has a REQ-<AREA>-<NNN> identifier and a verification method.
>
> **Revision history.** 2.0-draft1 (2026-12-22, Claude, AI flow): complete rewrite of the GPIO IP specification. It replaces `../GPIO_HDS_legacy_v2.8.docx` (release 1.x register map, kept for reference). The register map is not compatible with release 1.x; the version register reads 2.0. Update 2026-12-23 after the first RTL regression: DEC-022 to DEC-027 (partial strobe, register write timing, DMA request latency, level event pulse, injection of absent options, repeated lock key). Update 2026-12-25: DEC-028 (wake clear written while the previous one is in progress); WF-008 redrawn to the RTL timing of the clear handshake. Update 2026-12-26: DEC-029 (clear ready flag of the wake clear handshake after a reset of either domain, BUG-009); DEC-030 (own synchronizers for the clear mask, one AON cycle more for a clear and for the clear ready flag, loopback check on the synchronized safe request, levels to CLK-APB directly from a flop; BUG-010 to BUG-012), WF-008 redrawn. Update 2026-12-27: DEC-031 (own delayed reset for the level path of `m_gpio_aon`, so an AON reset alone gives no false pin edge or wake-up; new module `m_gpio_rst_lvl`; pin events start later after an AON reset; BUG-013, BUG-014), WF-018 redrawn. Update 2026-12-28, release 2.1: DEC-032 to DEC-041 (safety levels ASIL B and ASIL D by `PARA_ASIL_TARGET`, five safety registers, alarm outputs, modules M07 to M12; with the default value 0 the behavior is the one of release 2.0); DEC-042 and DEC-043 (safe-state and loopback events formed in both lockstep copies, watchdog of the lockstep compare; BUG-015 to BUG-017); DEC-044 (two-stage selection of the pin for the loopback test injection, BUG-018). Update 2026-12-29: DEC-045 to DEC-047 (both safe paths decide in the same cycle, ready flag of the clear and injection requests, synchronizer in front of the always-on compare; BUG-019 to BUG-021), CDC-015 and CDC-016 added, ASM-014 with 1.5 periods. Update 2026-12-31: DEC-048 (vote of three request synchronizers and a compared second hold flag at both safety levels, second override at level 2 only) and DEC-049 (two flops for the clear ready flag at a safety level); BUG-022 to BUG-024 found by the fault injection.

## Document map

1. [Purpose, scope, and product context](#1-purpose-scope-and-product-context)
2. [Normative references and precedence](#2-normative-references-and-precedence)
3. [Requirements and traceability](#3-requirements-and-traceability)
4. [Features and configurations](#4-features-and-configurations)
5. [Architecture](#5-architecture)
6. [External interfaces and ports](#6-external-interfaces-and-ports)
7. [Clock, reset, and power](#7-clock-reset-and-power)
8. [Parameters and elaboration configurations](#8-parameters-and-elaboration-configurations)
9. [Data representation and arithmetic](#9-data-representation-and-arithmetic)
10. [Detailed functional behavior](#10-detailed-functional-behavior)
11. [Register and programming model (CSR from workbook)](#11-register-and-programming-model)
12. [Error handling and recovery](#12-error-handling-and-recovery)
13. [Performance, power, and area](#13-performance-power-and-area)
14. [RTL implementation contract](#14-rtl-implementation-contract)
15. [Verification specification](#15-verification-specification)
16. [DFT and testability](#16-dft-and-testability)
17. [Physical design and timing integration](#17-physical-design-and-timing-integration)
18. [Security, safety, and reliability](#18-security-safety-and-reliability)
19. [Requirement-to-verification traceability](#19-requirement-to-verification-traceability)
20. [Assumptions, dependencies, and decisions](#20-assumptions-dependencies-and-decisions)
21. [Glossary](#21-glossary)
22. [References used to shape this template](#22-references-used-to-shape-this-template)

## 1. Purpose, scope, and product context

### 1.1 Purpose and scope

The GPIO IP connects up to 32 chip pads to the software of a System-on-Chip (SoC) through an Advanced Peripheral Bus (APB) slave. Software drives and reads pins, receives per-pin interrupts, counts edges and wakes the SoC from an always-on (AON) clock domain while the APB clock is stopped. Hardware blocks of the SoC use the pins without CPU work through event outputs, pin-triggered Direct Memory Access (DMA) requests, a DMA-paced masked output and a DMA-paced parallel capture of a camera or data bus.

The feature set follows the corpus study `../../research/gpio_dma_capture_research_report_2026-12-22_v3.md` (19 commercial product families, 5 open RTL designs, 11 peer-reviewed papers): features present in most product families are always built; less common features are elaboration options with a `PARA_*` parameter so that an SoC pays area only for what it uses.

**Included:** pin output data and direction with atomic set, clear and toggle; open-drain drive; input readback with a selectable synchronizer; two-sample glitch filter; per-pin edge (rising, falling, both) and level (high, low) interrupts with detect enable, mask, masked status and injection; system interrupt group; hardware configuration register; optional edge counters, programmable debounce, AON wake-up, event outputs, pattern-match units, parallel capture with DMA, DMA masked output, pin-triggered DMA and configuration lock; optional pad-level functions added on 2026-12-23: up to two alternate hardware functions per pin, a parameter-defined boot pin state, per-pin capability masks, a hardware safe state, an output loopback check, APB5 interface parity, a configuration integrity check and a selectable synchronizer depth; optional safety levels for ASIL B and ASIL D, added on 2026-12-28.

**Excluded:** pad cells, pull-up and pull-down resistors, drive strength, slew rate and SoC-level pin multiplexing beyond two alternate functions per pin (owned by the SoC pad ring and the I/O multiplexer); a DMA master port (the SoC DMA controller performs every transfer); the SoC event fabric; analog functions.

### 1.2 Deployment assumptions

| Item | Specification |
|---|---|
| Target SoC / product class | Microcontroller-class SoC for IoT sensor nodes, industrial controllers and camera front ends, with one GPIO instance per port of 1 to 32 pins |
| Technology / library assumptions | Technology independent; timing targets in FO4 (ASM-002); library tie cells, synchronizer and reset-synchronizer cells come from the SoC library wrappers `m_vlsit_tie`, `m_vlsit_afifo_cell_sync` and `m_vlsit_rst_sync` |
| Operating modes and workload | Run (both clocks on), sleep (APB clock stopped, AON clock on, wake-up armed) |
| Security / privilege context | Optional APB protection check (`PPROT[1]`) of the generated CSR, enabled by `i_ctrl_protect_en`; configuration lock against firmware faults (FEAT-016); optional safety mechanisms for functional-safety SoCs: hardware safe state, output loopback check, APB5 interface parity and configuration integrity check (FEAT-020 to FEAT-023); safety levels with lockstep, doubled synchronizers, pad monitor and alarm outputs (FEAT-025) |
| External dependencies | SoC DMA controller with 4-phase request/acknowledge pairs in the APB clock domain; SoC event fabric for `o_evt_pin`; SoC interrupt controller; AON clock source of 32.768 kHz to 100 MHz; pad ring |

### 1.3 Feature summary

| Feature ID | Feature | Required / optional | Configuration condition | Requirements |
|---|---|---|---|---|
| FEAT-001 | Parameterized pin count with hardware configuration register | Required | Always present; `PARA_PIN_NUM` 1 to 32 | REQ-PARAM-001, REQ-REG-002 |
| FEAT-002 | Output data and direction with atomic set, clear and toggle | Required | Always present | REQ-FUNC-001, REQ-FUNC-002 |
| FEAT-003 | Open-drain drive per pin | Required | Always present | REQ-FUNC-003 |
| FEAT-004 | Input readback with selectable synchronizer | Required | Always present | REQ-FUNC-004 |
| FEAT-005 | Two-sample glitch filter in the AON domain | Required | Always present | REQ-FUNC-005 |
| FEAT-006 | Per-pin interrupt: rising, falling, both edges, high, low level; detect enable, mask, masked status, injection | Required | Always present | REQ-FUNC-006, REQ-FUNC-007, REQ-FUNC-008, REQ-FUNC-009 |
| FEAT-007 | System interrupt group for capture, pattern-match, lock and DMA events | Required | Always present; bits of absent options stay 0 | REQ-FUNC-010 |
| FEAT-008 | 32-bit edge counter per pin | Optional | `PARA_CNT_EN` = 1 | REQ-FUNC-011 |
| FEAT-009 | Programmable debounce filter | Optional | `PARA_DBNC_EN` = 1 | REQ-FUNC-012 |
| FEAT-010 | AON wake-up while the APB clock is stopped | Optional | `PARA_WAKE_EN` = 1 | REQ-FUNC-013, REQ-CLK-003 |
| FEAT-011 | Per-pin event output to the SoC event fabric | Optional | `PARA_EVT_EN` = 1 | REQ-FUNC-014 |
| FEAT-012 | Pattern-match units with AND or OR combination | Optional | `PARA_PM_NUM` = 1 or 2 | REQ-FUNC-015 |
| FEAT-013 | Parallel capture into a FIFO with DMA request | Optional | `PARA_CAP_EN` = 1 | REQ-FUNC-016, REQ-FUNC-017, REQ-IF-003 |
| FEAT-014 | DMA-paced masked output | Optional | `PARA_DOUT_EN` = 1 | REQ-FUNC-018, REQ-IF-004 |
| FEAT-015 | Pin-triggered DMA request channels | Optional | `PARA_PDMA_NUM` = 1 or 2 | REQ-FUNC-019, REQ-IF-005 |
| FEAT-016 | Configuration lock with key | Optional | `PARA_LOCK_EN` = 1 | REQ-FUNC-020 |
| FEAT-017 | Up to two alternate hardware functions per pin with registered selection, lock coverage and idle level of the alternate input | Optional | `PARA_ALT_NUM` = 1 or 2 | REQ-FUNC-021, REQ-FUNC-022 |
| FEAT-018 | Parameter-defined boot pin state (output enable, data, open-drain, pad function) during and after reset | Optional | `PARA_OE_BOOT`, `PARA_OUT_BOOT`, `PARA_OD_BOOT`, `PARA_ALT_BOOT_LO`, `PARA_ALT_BOOT_HI` not 0 | REQ-PARAM-005 |
| FEAT-019 | Per-pin capability masks for interrupt, debounce and counter logic, reported to software | Optional | `PARA_IRQ_PINS`, `PARA_DBNC_PINS`, `PARA_CNT_PINS` not all ones | REQ-PARAM-004 |
| FEAT-020 | Hardware safe state forced by `i_safe_req` without a clock, with optional hold until software release | Optional | `PARA_SAFE_EN` = 1 | REQ-FUNC-023, REQ-FUNC-024 |
| FEAT-021 | Output loopback check of the pad level against the driven level | Optional | `PARA_OCHK_EN` = 1 | REQ-FUNC-025 |
| FEAT-022 | APB5 interface parity on the completer port, with read parity injection | Optional | `PARA_APB_PAR_EN` = 1 | REQ-IF-006, REQ-IF-007 |
| FEAT-023 | Configuration integrity check of the pad configuration registers, with injection | Optional | `PARA_CFG_CHK_EN` = 1 | REQ-FUNC-026 |
| FEAT-024 | Selectable synchronizer depth of two or three flops | Optional | `PARA_SYNC_STAGES` = 3 | REQ-PARAM-006 |
| FEAT-025 | Safety level: lockstep copies, doubled synchronizers, pad monitor, alarm outputs and error injection for ASIL B or ASIL D | Optional | `PARA_ASIL_TARGET` = 1 or 2 | REQ-FUNC-027 to REQ-FUNC-034, REQ-PARAM-007 |

### 1.4 Real-world applications of the features

The applications were proposed with the feature options and selected by the user on 2026-12-22 (FEAT-001 to FEAT-016) and 2026-12-23 (FEAT-017 to FEAT-024); the typical values are assumptions ASM-010 unless another source is named.

| Feature ID | Real-world application (named system, example product) | What the application needs from the feature | Typical values | Consequence if missing or wrong | Requirements | Source |
|---|---|---|---|---|---|---|
| FEAT-001 | One microcontroller die sold in a 32-pin QFN and a 64-pin LQFP package, with ports of 16, 8 and 6 pins | One RTL serves every port width, and one driver finds the width at run time | 1 to 32 pins per instance; driver reads `gpio_hwcfg` once | A separate RTL per port width, or a driver that writes pins that do not exist | REQ-PARAM-001, REQ-REG-002 | User selection 2026-12-22 (pin range 1 to 32, default 8) |
| FEAT-002 | Bit-banged SPI chip select in an IoT sensor node, where an interrupt routine and the main loop drive pins of the same port | Change one pin without a read-modify-write that can overwrite a pin changed by the other context | 2 software contexts; 3 APB cycles per write, 6 ns at 500 MHz | A chip-select glitch corrupts an SPI flash transfer | REQ-FUNC-001, REQ-FUNC-002 | Research report G6 (18 of 19 families); ASM-010 |
| FEAT-003 | Bit-banged I2C bus to an EEPROM, and a wired-OR interrupt line shared by three sensors | The pin may only pull low; an external pull-up sets the high level | I2C 100 kHz to 400 kHz; pull-up 2.2 kOhm to 4.7 kOhm | Two drivers fight on the line; bus contention and possible pad damage | REQ-FUNC-003 | ASM-010 |
| FEAT-004 | Reading a board strap pin and a sensor data-ready line asynchronous to the APB clock | Metastability-free readback, with a low-latency bypass for signals of the same clock | 3 APB cycles (6 ns at 500 MHz) with synchronizer, 1 cycle without | A metastable value propagates into software decisions | REQ-FUNC-004 | ASM-010 |
| FEAT-005 | 24 V industrial digital input through an optocoupler on a long cable of a PLC input card | Reject nanosecond spikes coupled from motor drives | Pulses shorter than 2 AON cycles rejected (20 ns at 100 MHz) | Spurious interrupts and false counts | REQ-FUNC-005 | Research report G5; ASM-010 |
| FEAT-006 | Quadrature rotary encoder of a motor-speed knob (both edges) and an accelerometer interrupt line held low until read (low level) | An event on every edge of channel A and B; a level interrupt that stays until the sensor is served | Edge rate up to 10 kHz; latency 4 AON + 4 APB cycles | Missed encoder steps; lost sensor interrupt when an edge is missed | REQ-FUNC-006 to REQ-FUNC-009 | Research report G1 to G3 (both edges 18 of 19 families) |
| FEAT-007 | Camera capture and DMA-paced I/O of a smart doorbell, where data loss must be reported | Firmware learns about a dropped pixel or a missed DMA trigger | One status bit per event; latency 1 APB cycle | Silent frame corruption | REQ-FUNC-010 | Review finding PB-04 (silent capture loss); ASM-010 |
| FEAT-008 | Hall-effect water flow sensor of a smart water meter, and a 4-wire fan tachometer | Count pulses without an interrupt per pulse | 450 pulses per litre; up to 1 kHz; 32 bits do not wrap within 49 days at 1 kHz | CPU load of one interrupt per pulse; lost counts during sleep of the CPU | REQ-FUNC-011 | ASM-010 |
| FEAT-009 | Mechanical push buttons and a 4 x 4 membrane keypad of a home-appliance control panel | Accept a new level only after the contact stopped bouncing | Bounce 1 ms to 20 ms; tick up to 10.49 ms at 100 MHz, 1 to 15 ticks | One key press seen as several presses | REQ-FUNC-012 | Research report G5 (SAM D5x/E5x debouncer, D16 p273) |
| FEAT-010 | Battery IoT sensor node that sleeps until a PIR motion sensor output rises | Wake the SoC while the APB clock and the CPU are stopped | Sleep current target below 10 uA; AON clock 32.768 kHz | No wake-up, or a higher sleep current to keep the APB clock running | REQ-FUNC-013, REQ-CLK-003 | User selection 2026-12-22; ASM-010 |
| FEAT-011 | Electricity meter where an external SYNC pin starts an ADC conversion on the zero crossing of the mains voltage | Trigger the ADC in hardware with a fixed delay | Trigger jitter below 2 APB cycles (4 ns at 500 MHz), against microseconds for an interrupt routine | Phase error of the measured power | REQ-FUNC-014 | Research report F3 (6 of 17 families); ASM-010 |
| FEAT-012 | Brushless DC motor driver board where FAULT_n and OTW_n low together require a shutdown, and a keypad where any key wakes the scanner | Detect a combination of pin levels in hardware | Detection within 4 AON + 4 APB cycles (below 100 ns at 100 MHz and 500 MHz) | Late shutdown of an overheated bridge; CPU polling of the keypad | REQ-FUNC-015 | User selection 2026-12-22; ASM-010 |
| FEAT-013 | Camera module with an 8-bit DVP port (OV7670) in a doorbell, QVGA 15 frames/s | Store one byte per pixel-clock edge and hand it to the DMA | 320 x 240 x 2 bytes x 15 frames/s = 2.3 MB/s; pixel clock up to 24 MHz | Lost pixels and torn frames | REQ-FUNC-016, REQ-FUNC-017 | Release 1.x capture feature; research report C1 (6 of 18 families) |
| FEAT-014 | 8-bit 8080-style parallel LCD controller (ILI9341) and a stepper-motor micro-step pattern | Write a pattern to a group of pins from memory without CPU work and without disturbing the other pins | LCD write cycle 66 ns minimum (15 MHz); 4 to 16 pins in the mask | CPU fully loaded by a display refresh; corrupted pins outside the bus | REQ-FUNC-018 | Research report F1 (MSPM0G DMAMASK); ASM-010 |
| FEAT-015 | External 24-bit delta-sigma ADC (ADS1256) whose DRDY pin falls when a sample is ready | Start the DMA read of the sample on the DRDY edge | 30 kSPS, 33 us between samples | Dropped samples when the interrupt latency is long | REQ-FUNC-019 | Research report F2 (6 of 17 families); ASM-010 |
| FEAT-016 | Enable pin of an H-bridge in an industrial conveyor drive | Firmware faults must not turn the pin into an input or an open-drain output after start-up | 1 lock sequence of 2 APB writes after initialization; up to 32 pins locked; cleared only by reset | A floating enable pin starts the motor unexpectedly | REQ-FUNC-020 | STM32 LCKR (research D11 to D15); ASM-010 |
| FEAT-017 | Bluetooth Low Energy sensor SoC whose pin 4 is the UART0 transmit line in production firmware and a GPIO in board test, and a timer PWM that borrows an LED pin | Hand a pin to a peripheral and back without a separate pin-multiplexer IP, and keep the peripheral input quiet while it does not own the pin | 2 alternate functions per pin; switch by one APB write; UART receive idles high (`gpio_alt_idle` = 1) | A pin-mux IP per port, or a UART that sees a break while its pin is a GPIO | REQ-FUNC-021, REQ-FUNC-022 | Pin multiplexing of every surveyed product family (REF-002); user selection 2026-12-23 |
| FEAT-018 | Active-low reset line of an external Wi-Fi module and an active-low status LED that must stay inactive from power-up until the firmware runs | Drive a defined level from the first clock of reset, before the boot ROM and firmware start | Boot ROM time 1 ms to 50 ms; levels fixed per product by parameter | The module resets or the LED flashes during boot; an external pull resistor per pin is needed | REQ-PARAM-005 | User selection 2026-12-23; ASM-010 |
| FEAT-019 | 32-pin keypad and remote-control port where only 8 pins need interrupts, 8 need debounce and 4 need edge counters | Pay area only for the pins that use a feature, while one driver reads which pins have it | Interrupt, debounce and counter logic on 8, 8 and 4 of 32 pins | Logic of 24 unused interrupt and debounce channels and 28 counters stays in the netlist | REQ-PARAM-004 | User selection 2026-12-23; ASM-010 |
| FEAT-020 | Gate-driver enable pins of a three-phase brushless DC inverter that must turn off on an over-current comparator output even when the CPU is stalled | Force the pins to a safe level within the combinational delay of the IP, without software and without a running clock | Response below 2 ns (gate delay); hold until firmware has read the fault | Shoot-through current destroys the power stage before an interrupt routine runs | REQ-FUNC-023, REQ-FUNC-024 | User selection 2026-12-23; ASM-010 |
| FEAT-021 | Relay and indicator outputs of an industrial controller output card that needs a diagnostic for a pin stuck high or low (IEC 61508 diagnostic coverage) | Detect that the pad level does not follow the driven level | Report within len x (presc + 1) cycles, for example 15 x 256 x 2 ns = 7.7 us at 500 MHz | A shorted output is not detected and the machine acts on a wrong state | REQ-FUNC-025 | User selection 2026-12-23; ASM-010 |
| FEAT-022 | Automotive body controller with an APB5 interconnect that carries interface parity (ISO 26262 hardware metrics) | Detect a single-bit fault on the APB wires before a register is written | One check bit per 8 bits; error response in the same transfer | A corrupted write turns a pin into an output without detection | REQ-IF-006, REQ-IF-007 | AMBA APB5 interface protection (REF-001, ASM-011); user selection 2026-12-23 |
| FEAT-023 | Heater and valve control pins of the same controller, exposed to soft errors in the configuration flops | Detect a flipped configuration flop without duplicating the logic | 8 parity flops for 8 protected registers; detection 1 cycle after the flip | A single-event upset turns a pin into an input or changes its safe state silently | REQ-FUNC-026 | User selection 2026-12-23; ASM-010 |
| FEAT-024 | SoC in an advanced node at 500 MHz APB clock, where two synchronizer flops do not meet the mean time between failures target | Add a third synchronizer flop on every crossing | 3 flops instead of 2; one extra cycle (2 ns at 500 MHz) per crossing | Metastability failures of pad readback and interrupts in the field | REQ-PARAM-006 | User selection 2026-12-23; DEP-002 |
| FEAT-025 | Brake-light, valve and relay control pins of an automotive body or chassis controller (ISO 26262, ASIL B or ASIL D) | Detect a random hardware fault that changes a pin, a safe state, an input value or an event, and bring the pins to a safe level without software | Detection and safe level within the assumed fault tolerant time interval of 10 ms; single-point fault metric 90 percent (ASIL B) or 99 percent (ASIL D) | A stuck flop keeps an actuator on, and nothing reports it | REQ-FUNC-027 to REQ-FUNC-034 | User selection 2026-12-28; safety analysis in `../../safety/`; ASM-013 |

## 2. Normative references and precedence

### 2.1 Normative references

| Ref ID | Document and revision | Applicable clauses | Authority / notes |
|---|---|---|---|
| REF-001 | AMBA APB Protocol Specification, Arm IHI 0024 Issue D (APB4 profile; APB5 interface parity for FEAT-022) | Transfers, PREADY, PSLVERR, PSTRB, PPROT; APB5 interface protection check signals | Protocol authority. The converted Markdown is not present on this machine; protocol statements are limited to the generated CSR behavior and listed as OPEN-001 |
| REF-002 | `../../research/gpio_dma_capture_research_report_2026-12-22_v3.md` | Sections 5 and 10 | Feature prevalence and proposals O1 to O6 |
| REF-003 | VLSIT RTL Design Rules v2, `VLSIT_RTL_Design_Rule.md` (skill vlsit-rtl-generator) | All applicable rules | Mandatory RTL coding, hierarchy, reset, CDC, and naming baseline |
| REF-004 | IEEE 1800-2017 SystemVerilog | Synthesizable subset | Subject to REF-003 |
| REF-005 | `VLSIT_GPIO_CSR.xlsx` (this folder), sheet `CSR` | All registers | Sole authority for the register map, fields, access types and reset values |
| REF-006 | APB-CSR-Generator, `https://github.com/nguyenquanicd/APB-CSR-Generator`, canonical v3.3 | Generated module behavior | CSR RTL generator |

**Naming rule:** VLSIT RTL Design Rules v2, section 2 (default naming rule of vlsit-rtl-generator), path `vlsit-rtl-generator/VLSIT_RTL_Design_Rule.md`, version v2 (rule R-026; selected by the user on 2026-12-22).

### 2.2 Source-of-truth and conflict handling

1. REF-001 defines APB protocol behavior for the APB4 slave profile.
2. User decisions recorded in section 20 define product behavior.
3. This specification defines the IP contract and remains consistent with REF-001 and REF-003.
4. REF-003 is the mandatory RTL baseline; a conflicting requirement is revised, not waived locally.
5. REF-005 is the only place where registers are specified. Sections 10 and 11 name registers and fields only.
6. Conflicts are resolved through a decision in section 20.

### 2.3 Compliance declaration

| Standard | Revision / profile | Role implemented | Options | Deviations |
|---|---|---|---|---|
| AMBA APB | IHI 0024 Issue D, APB4 with the APB5 interface parity option | Completer (slave) | PSTRB, PPROT[1] check, PSLVERR; interface parity when `PARA_APB_PAR_EN` = 1 | Partial-strobe writes are rejected with PSLVERR when `i_ctrl_slverr_en` = 1 and write only the strobed bytes when 0 (generator behavior, DEC-003); no PNSE, PWAKEUP or user signals, so their check signals are absent (ASM-011) |

## 3. Requirements and traceability

| ID | Requirement using shall/should/may | Source | Applies to | Verification method |
|---|---|---|---|---|
| REQ-PARAM-001 | The IP shall implement `PARA_PIN_NUM` pins (1 to 32); register bits at and above `PARA_PIN_NUM` shall have no effect on pads, interrupts, events or DMA, and status bits at and above it shall read 0. | User 2026-12-22 | All | Simulation at 1, 8 and 32 pins |
| REQ-PARAM-002 | Each optional feature shall be absent from the netlist when its parameter disables it; its outputs shall be tied to 0, its inputs ignored and its status fields shall read 0. | User 2026-12-22 | All | Elaboration, synthesis and simulation of CFG-BASE |
| REQ-PARAM-003 | An illegal parameter combination of section 8 shall stop elaboration in the verification wrapper and lint. | REQ-PARAM-001 | All | Elaboration test |
| REQ-PARAM-004 | Interrupt, debounce and edge-counter logic shall exist only for pins whose bit is 1 in `PARA_IRQ_PINS`, `PARA_DBNC_PINS` and `PARA_CNT_PINS` and below `PARA_PIN_NUM`; `gpio_hwcfg_irq`, `gpio_hwcfg_dbnc` and `gpio_hwcfg_cnt` shall report these pin sets; register bits of the other pins shall have no effect and their status bits shall read 0. | User 2026-12-23 | All | Simulation of CFG-SAFE16 |
| REQ-PARAM-005 | From the assertion of the APB reset, the pads shall show the boot state of `PARA_OE_BOOT`, `PARA_OUT_BOOT`, `PARA_OD_BOOT`, `PARA_ALT_BOOT_LO` and `PARA_ALT_BOOT_HI` (with the open-drain rule of OP-001); `gpio_oe`, `gpio_out`, `gpio_od`, `gpio_alt_sel0` and `gpio_alt_sel1` shall read these values from the second APB cycle after reset release, with no pad change. | User 2026-12-23 | All | Simulation of CFG-SAFE16 |
| REQ-PARAM-006 | Every synchronizer of the IP shall have `PARA_SYNC_STAGES` flops (2 or 3); each latency of section 10.2 shall grow by one cycle per crossing when the value is 3. | User 2026-12-23 | All | Simulation of CFG-SAFE16 |
| REQ-PARAM-007 | `PARA_ASIL_TARGET` shall select no safety level (0), the ASIL B set (1) or the ASIL D set (2). With 1 or 2 the options lock, safe state, loopback check, bus parity and configuration check shall be built whatever their own parameters say, and `gpio_hwcfg` shall report what is built. With 0 the behavior shall be the one of release 2.0 except the version, the new registers without effect, and the constant alarm outputs. | User 2026-12-28 (safety plan) | All | Elaboration, simulation, comparison with release 2.0 |
| REQ-FUNC-001 | `o_pad_out[i]` and `o_pad_oe[i]` shall follow `gpio_out.out[i]`, `gpio_oe.oe[i]` and `gpio_od.od[i]` as defined in 10.2 OP-001, from register flops without combinational paths from inputs, except the alternate-function paths of REQ-FUNC-021 and the safe-state path of REQ-FUNC-023. | REF-002 | All | Simulation, inspection |
| REQ-FUNC-002 | A write of `gpio_out_set`, `gpio_out_clr`, `gpio_out_tgl` or `gpio_dout_data` shall update only the selected bits of `gpio_out`, one APB cycle after the write completes. | REF-002 G6 | All | Simulation |
| REQ-FUNC-003 | With `gpio_od.od[i]` = 1, the IP shall never drive pin i high: `o_pad_oe[i]` = `gpio_oe.oe[i]` AND NOT `gpio_out.out[i]` and `o_pad_out[i]` = 0. | ASM-010 | All | Simulation, formal property |
| REQ-FUNC-004 | `gpio_in.in[i]` shall be the pad level through a two-flop synchronizer when `gpio_sync_en.sync[i]` = 1, or through one register when 0. The value 0 is allowed only for a pin that is synchronous to CLK-APB: on an asynchronous pin the register can become metastable, which gives a wrong reading and, at safety level 1 or 2, also a false alarm of the lockstep compare. | Release 1.x | All | Simulation |
| REQ-FUNC-005 | The AON input path shall accept a new pin level only when two consecutive synchronized AON samples are equal. | Release 1.x | All | Simulation |
| REQ-FUNC-006 | The pin event shall be selected per pin by `gpio_int_lvl`, `gpio_int_pol` and `gpio_int_both` as rising edge, falling edge, both edges, high level or low level. | REF-002 G1 to G3 | All | Simulation of the five trigger types |
| REQ-FUNC-007 | Hardware shall set bit i of `gpio_irq_raw` when the pin event occurs and `gpio_det_en.det[i]` = 1, or on a rising edge of bit i of `gpio_irq_inj`; a hardware set shall win over a same-cycle software clear. | REF-002 O3, R-040 | All | Simulation |
| REQ-FUNC-008 | bit i of `gpio_irq_sts` shall equal bit i of `gpio_irq_raw` AND bit i of `gpio_irq_en`; `o_int_pin[i]` shall be its registered copy and `o_int_gpio` the OR of `o_int_pin`. | Release 1.x | All | Simulation |
| REQ-FUNC-009 | A level event shall set bit i of `gpio_irq_raw` in every APB cycle while the level is active and detected. | Release 1.x | All | Simulation |
| REQ-FUNC-010 | The system events of `gpio_sraw` shall be set by the conditions of section 12, masked by `gpio_sen`, reported in `gpio_ssts` and combined into `o_int_sys`. | R-040 pattern | All | Simulation |
| REQ-FUNC-011 | When `PARA_CNT_EN` = 1 and `gpio_cnt_en.en[i]` = 1, `gpio_ecnt_i.cnt` shall increment by one on each edge selected by `gpio_cnt_fall` and `gpio_cnt_both` and wrap from 0xFFFFFFFF to 0; an increment shall win over a same-cycle clear. | Release 1.x | PARA_CNT_EN = 1 | Simulation |
| REQ-FUNC-012 | When `PARA_DBNC_EN` = 1 and `gpio_dbnc_en.en[i]` = 1, a new level of pin i shall be accepted only after it was sampled equal on `gpio_dbnc_cfg.len` consecutive debounce ticks of `gpio_dbnc_cfg.presc` + 1 AON cycles. | User 2026-12-22 | PARA_DBNC_EN = 1 | Simulation |
| REQ-FUNC-013 | When `PARA_WAKE_EN` = 1, an enabled wake edge shall set the AON wake status of the pin and assert `o_int_wake` with `i_clk_apb` stopped; the status shall clear only by `gpio_wake_clr` or AON reset. A `gpio_wake_clr` write while the previous clear is in progress shall be ignored (DEC-028), and so shall a write in the wait time after a reset of either domain (DEC-029). | User 2026-12-22 | PARA_WAKE_EN = 1 | Simulation with the APB clock stopped |
| REQ-FUNC-014 | When `PARA_EVT_EN` = 1 and `gpio_evt_en.en[i]` = 1, each pin event selected by the trigger type shall produce a one-APB-cycle pulse on `o_evt_pin[i]` (a level trigger gives one pulse each time its level becomes active), independent of `gpio_det_en` and `gpio_irq_en`. | User 2026-12-22 | PARA_EVT_EN = 1 | Simulation |
| REQ-FUNC-015 | Pattern-match unit K (k below `PARA_PM_NUM`) shall evaluate its AND or OR condition every APB cycle and set `gpio_sraw.pmK` when the condition changes from false to true. | User 2026-12-22 | PARA_PM_NUM >= 1 | Simulation |
| REQ-FUNC-016 | When `PARA_CAP_EN` = 1 and `gpio_cap_ctrl.en` = 1, each selected edge of `i_cap_strb` shall store `PARA_CAP_W` bits of `gpio_in` from pin `PARA_CAP_LSB` upward into the capture FIFO after 1 + `gpio_cap_ctrl.dly` APB cycles. | Release 1.x | PARA_CAP_EN = 1 | Simulation |
| REQ-FUNC-017 | A strobe on a full FIFO shall be dropped and set `gpio_sraw.cap_ovf`; a strobe while the previous one is in the delay pipeline shall be dropped and set `gpio_sraw.cap_err`. | REF-002 O4 | PARA_CAP_EN = 1 | Simulation |
| REQ-FUNC-018 | When `PARA_DOUT_EN` = 1 and `gpio_dout_ctrl.en` = 1, the IP shall request one DMA write of `gpio_dout_data` per completed handshake (free running) or per `i_dout_trig` pulse (triggered). | User 2026-12-22 | PARA_DOUT_EN = 1 | Simulation |
| REQ-FUNC-019 | Pin DMA channel K (k below `PARA_PDMA_NUM`) shall raise `o_dma_pin_req[k]` on the selected edge of the selected pin and set `gpio_sraw.pdK_miss` for an edge that arrives while the previous request is pending. | User 2026-12-22 | PARA_PDMA_NUM >= 1 | Simulation |
| REQ-FUNC-020 | When `PARA_LOCK_EN` = 1, a write of `gpio_lock_set` directly after the key write shall lock `gpio_oe`, `gpio_od`, the `gpio_alt_sel0`/`gpio_alt_sel1` field, `gpio_safe_en`, `gpio_safe_oe` and `gpio_safe_val` of the selected pins until APB reset; writes that change a locked bit shall be undone in the next cycle and set `gpio_sraw.lck_viol`. | User 2026-12-22; HSR-04, HSR-20 | PARA_LOCK_EN = 1 | Simulation |
| REQ-FUNC-021 | When `PARA_ALT_NUM` >= 1, field `p0` to `p31` of `gpio_alt_sel0`/`gpio_alt_sel1` (2 bits per pin) shall select the pad source of the pin: 0 GPIO (OP-001), 1 alternate function 0 (`o_pad_out[i]` = `i_alt0_out[i]`, `o_pad_oe[i]` = `i_alt0_oe[i]`), 2 alternate function 1; a value of an absent function, and 3, shall behave as GPIO. The selection shall come from a register; the alternate signals shall reach the pads through combinational logic only. | User 2026-12-23 | PARA_ALT_NUM >= 1 | Simulation |
| REQ-FUNC-022 | `o_alt0_in[i]` (`o_alt1_in[i]`) shall equal `i_pad_in[i]` while pin i selects alternate function 0 (1), and `gpio_alt_idle.idle[i]` otherwise. | User 2026-12-23 | PARA_ALT_NUM >= 1 | Simulation |
| REQ-FUNC-023 | When `PARA_SAFE_EN` = 1, while `i_safe_req` = 1 or `gpio_safe_sts.hold` = 1, every pin with `gpio_safe_en.en[i]` = 1 shall have `o_pad_oe[i]` = `gpio_safe_oe.oe[i]` and `o_pad_out[i]` = `gpio_safe_val.val[i]` AND `gpio_safe_oe.oe[i]`, overriding GPIO and alternate functions; the path from `i_safe_req` to the pads shall need no clock edge. | User 2026-12-23; HSR-05 | PARA_SAFE_EN = 1 | Simulation with the APB clock stopped, formal property |
| REQ-FUNC-024 | A rising edge of the synchronized safe request shall set `gpio_sraw.safe` and, when `gpio_safe_ctrl.latch` = 1, `gpio_safe_sts.hold`; hold shall clear only by a write of 1 to `gpio_safe_rel.rel` while the synchronized request is 0, or by APB reset. | User 2026-12-23 | PARA_SAFE_EN = 1 | Simulation |
| REQ-FUNC-025 | When `PARA_OCHK_EN` = 1, for a pin with `gpio_ochk_en.en[i]` = 1 whose pad is driven (`o_pad_oe[i]` = 1) from the GPIO source or the safe state, the IP shall set bit i of `gpio_ochk_sts` and `gpio_sraw.ochk` when the synchronized pad level differs from `o_pad_out[i]` on `gpio_ochk_cfg.len` consecutive check ticks of `gpio_ochk_cfg.presc` + 1 APB cycles; any change of `o_pad_out[i]` or `o_pad_oe[i]` shall restart the count. | User 2026-12-23; HSR-03 | PARA_OCHK_EN = 1 | Simulation |
| REQ-FUNC-026 | When `PARA_CFG_CHK_EN` = 1 and `gpio_cchk_ctrl.en` = 1, the IP shall set `gpio_sraw.cfg_err` when the parity of a protected register (`gpio_oe`, `gpio_od`, `gpio_alt_sel0`, `gpio_alt_sel1`, `gpio_safe_en`, `gpio_safe_oe`, `gpio_safe_val`, `gpio_safe_ctrl`) differs from the parity stored at its last legal update; a rising edge of `gpio_cchk_ctrl.inj` shall invert the stored parity of `gpio_oe` once. | User 2026-12-23; HSR-02, HSR-20 | PARA_CFG_CHK_EN = 1 | Simulation with injection |
| REQ-FUNC-027 | The register-clock logic (registers, pin control, capture) and the bus logic response shall be compared in every cycle with a copy that runs 2 cycles later; a difference shall raise the alarm `dcls_apb`. | User 2026-12-28 (safety plan); HSR-07, HSR-12 | PARA_ASIL_TARGET >= 1 | Simulation, formal, fault injection |
| REQ-FUNC-028 | The always-on logic (glitch filter, debounce, wake-up, level path reset) shall be compared in every cycle with a copy that runs 2 cycles later, also while `i_clk_apb` is stopped; a difference shall raise the alarm `dcls_aon`. | User 2026-12-28 (safety plan); HSR-08 | PARA_ASIL_TARGET >= 1 | Simulation, formal, fault injection |
| REQ-FUNC-029 | Each clock domain shall have a second reset synchronizer for its copy; a difference of the two for 4 cycles in a row shall raise `rst_apb` or `rst_aon`. A compare that does not run within 16 cycles after the release of the main reset, or that stops for 16 cycles, shall raise the same alarm by flops that have the reset of the main logic. | User 2026-12-28 (safety plan) | PARA_ASIL_TARGET >= 1 | Simulation, formal, fault injection |
| REQ-FUNC-030 | Every data synchronizer shall exist twice. The logic shall take a new level only when both results agree; a difference of 4 cycles in a row on a bit of a pin in `gpio_sfty_pin` shall raise `sync_apb` or `sync_aon`. | User 2026-12-28 (safety plan); HSR-11 | PARA_ASIL_TARGET >= 1 | Formal, simulation, fault injection |
| REQ-FUNC-031 | For the pins of `gpio_sfty_pin`, `o_pad_out` and `o_pad_oe` shall be compared with a second computation from the settings, the alternate functions and the safe request; a difference of 4 cycles in a row shall raise `mon_pad`. With level 2, `o_alt0_in` and `o_alt1_in` shall be compared as well (`mon_alt`). | User 2026-12-28 (safety plan); HSR-09, HSR-17 | PARA_ASIL_TARGET >= 1 | Simulation, fault injection |
| REQ-FUNC-032 | Each alarm shall be sticky, shall have no enable, shall drive `o_safety_alarm_p` = 1 and `o_safety_alarm_n` = 0 from separate flops, and, except the bus parity alarm, shall force the pins with `gpio_safe_en.en` = 1 to their safe state. The alarms of the always-on domain shall need no APB clock. | User 2026-12-28 (safety plan); HSR-10 | PARA_ASIL_TARGET >= 1 | Simulation, fault injection |
| REQ-FUNC-033 | Software shall be able to inject one error into each detector through `gpio_sfty_inj`; a write of `gpio_sfty_pin`, `gpio_sfty_clr` or `gpio_sfty_inj` shall act only as the next access after the key 0x5AFEC0DE in `gpio_sfty_key`. | User 2026-12-28 (safety plan); HSR-21 | PARA_ASIL_TARGET >= 1 | Simulation |
| REQ-FUNC-034 | The control of the safe state shall exist twice, each with its own hold flag, and shall use the majority of three request synchronizers: one wrong synchronizer shall change no pin. A synchronizer that differs from the majority, or a difference of the two hold flags, in 4 cycles in a row shall raise `safe_dup`. With level 2 the bus logic shall exist twice, with the second one serving the register copy, and a second override shall bring the pins to their safe state from the settings of the copy; either override alone shall be enough. | User 2026-12-28 (safety plan), user 2026-12-31 (DEC-048); HSR-13 | PARA_ASIL_TARGET >= 1; second bus logic and second override PARA_ASIL_TARGET = 2 | Simulation, formal, fault injection |
| REQ-IF-001 | The APB slave shall behave as listed in section 11.4 (generated CSR, one wait state, full-word writes). | REF-006 | All | APB protocol checker |
| REQ-IF-002 | Every DMA request output shall follow the 4-phase handshake of FSM hs (10.1): the request rises only while the acknowledge is low and falls one cycle after the acknowledge is seen high. | Release 1.x | Options with DMA | Simulation, assertion |
| REQ-IF-003 | The capture DMA shall read `gpio_cap_data` before it raises `i_dma_cap_ack`; the oldest word shall be removed when the acknowledge is seen high. | Release 1.x | PARA_CAP_EN = 1 | Simulation |
| REQ-IF-004 | The output DMA shall write `gpio_dout_data` before it raises `i_dma_out_ack`. | User 2026-12-22 | PARA_DOUT_EN = 1 | Simulation |
| REQ-IF-005 | The pin DMA acknowledge `i_dma_pin_ack[k]` shall complete the handshake of channel K only; the IP moves no data for this channel. | User 2026-12-22 | PARA_PDMA_NUM >= 1 | Simulation |
| REQ-IF-006 | When `PARA_APB_PAR_EN` = 1, the IP shall check the odd parity of every APB5 check input; an access with a check error in its setup phase shall not reach the CSR, shall complete in its first access cycle with `o_apb_pready` = 1, `o_apb_pslverr` = 1 and `o_apb_prdata` = 0, shall set `gpio_sraw.par_err` and shall load `gpio_par_sts`; an error of `i_apb_pselchk` or `i_apb_penablechk` outside a transfer shall set `gpio_sraw.par_err` only. | AMBA APB5 interface protection (REF-001, ASM-011); user 2026-12-23; HSR-01 | PARA_APB_PAR_EN = 1 | Simulation with single-bit errors on every check group |
| REQ-IF-007 | When `PARA_APB_PAR_EN` = 1, `o_apb_prdatachk`, `o_apb_preadychk` and `o_apb_pslverrchk` shall carry the odd parity of `o_apb_prdata` (per byte), `o_apb_pready` and `o_apb_pslverr` in every cycle; bit 0 of `o_apb_prdatachk` shall be inverted on read responses while `gpio_par_ctrl.inj` = 1. When `PARA_APB_PAR_EN` = 0 the check outputs shall be 0. | REF-001, ASM-011 | All | Simulation |
| REQ-CLK-001 | `i_clk_apb` shall run at up to 500 MHz and `i_clk_aon` at 32.768 kHz to 100 MHz; while both run, f(`i_clk_apb`) shall be at least f(`i_clk_aon`). | User 2026-12-22 | All | STA, simulation at clock corners |
| REQ-CLK-002 | Every crossing between the two clock domains shall use one of the structures of section 7.2. | REF-003 CLK-01 | All | CDC analysis |
| REQ-CLK-003 | The AON domain shall need no APB clock edge to detect, filter, debounce and report a wake edge. | User 2026-12-22 | PARA_WAKE_EN = 1 | Simulation, CDC analysis |
| REQ-RESET-001 | Each reset input shall assert asynchronously and release synchronously to its own clock through `m_vlsit_rst_sync`; every register shall take the reset value of the workbook or of section 10. | REF-003 RST-02 | All | Reset test, RDC analysis |
| REQ-RESET-002 | After reset release, no pin event shall be reported before the AON input pipeline is valid. | Release 1.x | All | Simulation, formal |
| REQ-REG-001 | The register map shall be generated from REF-005 by REF-006 with `gpio_version` at offset 0x0 reading 0x00020001. | R-067 | All | Register test |
| REQ-REG-002 | `gpio_hwcfg` shall report the elaboration parameters of section 8. | User 2026-12-22 | All | Register test for each configuration |
| REQ-PPA-001 | The IP shall meet FREQ-001 and FREQ-002 of section 13.1 with the depth targets listed there. | User 2026-12-22 | All | STA |
| REQ-DFT-001 | All flip-flops shall be scan-insertable; `i_dft_scan_mode` shall bypass the reset synchronizers in scan mode. | REF-003 RST-04 | All | DFT rule check |

## 4. Features and configurations

| Configuration ID | Enabled features | Disabled features | Interfaces / widths | Intended use | Verification target |
|---|---|---|---|---|---|
| CFG-FULL (default) | FEAT-001 to FEAT-017, FEAT-020 to FEAT-023 | FEAT-018, FEAT-019 and FEAT-024 at their neutral values (boot state 0, all capabilities, 2 synchronizer flops); FEAT-025 | 8 pins, capture 8 bit, FIFO 4, 2 pattern units, 2 pin DMA channels, 2 alternate functions | Delivered default; full regression | All tests |
| CFG-BASE | FEAT-001 to FEAT-007 | FEAT-008 to FEAT-025 | 8 pins | Smallest port of a low-cost MCU | Common tests, REQ-PARAM-002 |
| CFG-MCU32 | FEAT-001 to FEAT-012, FEAT-016, FEAT-017 | FEAT-013 to FEAT-015, FEAT-018 to FEAT-025 | 32 pins, 2 alternate functions | Wide port with keypad, encoder, wake-up and peripheral pins | Common and input tests at 32 pins |
| CFG-CAM16 | FEAT-001 to FEAT-007, FEAT-013, FEAT-015 | FEAT-008 to FEAT-012, FEAT-014, FEAT-016 to FEAT-025 | 24 pins, capture 16 bit at LSB 8, FIFO 8 | Camera or parallel ADC front end | Capture and DMA tests |
| CFG-MIN1 | FEAT-001 to FEAT-007 | FEAT-008 to FEAT-025 | 1 pin | Boundary of `PARA_PIN_NUM` | Elaboration and smoke test |
| CFG-SAFE16 | FEAT-001 to FEAT-012, FEAT-016 to FEAT-024 | FEAT-013 to FEAT-015, FEAT-025 | 16 pins; interrupts on pins 0 to 7, debounce on pins 0 to 7, counters on pins 0 to 3; boot state: pin 15 driven high, pin 14 open-drain released, pins 0 and 1 on alternate function 0; 3 synchronizer flops | Functional-safety motor or body controller | Safety, boot and capability tests |
| CFG-ASILB | as CFG-FULL, FEAT-025 at level 1 | FEAT-018, FEAT-019, FEAT-024 at their neutral values | as CFG-FULL | ASIL B controller | All tests, safety tests |
| CFG-ASILD | as CFG-FULL, FEAT-025 at level 2 | as CFG-ASILB | as CFG-FULL | ASIL D controller | All tests, safety tests, planted faults |
| CFG-ASILD32 | FEAT-025 at level 2 with the five forced options set to 0 | none | 32 pins, 3 synchronizer flops | Largest safety build; proves that level 2 forces the options | Tests of the 32-pin build, safety tests |
| CFG-ASILB1 | FEAT-001 to FEAT-007 and the forced options, FEAT-025 at level 1 | other options | 1 pin | Smallest safety build | Smoke test, safety tests |

An optional feature disabled by its parameter is **absent**: its logic is not generated; its ports remain (static port list, REF-003) with outputs tied to 0 and inputs unused; its register fields still exist in the generated CSR and store writes, but have no effect, and its status fields read 0 (DEC-001). There is no runtime-disabled hardware other than the enable fields of the workbook.

## 5. Architecture

### 5.1 Overview and block responsibilities

The APB domain holds the register block, the pin output logic, interrupt and event logic, counters, pattern matching, lock and every DMA handshake. The AON domain holds only what must work without the APB clock: the input synchronizers, the glitch filter, the debounce filter and the wake-up detector. The capture path is a separate module because it is optional, has its own FIFO and is sized by three parameters. All logic of the register clock behind the synchronizers is in `m_gpio_core` and all synchronizers are in banks outside the logic, so each clock domain can be built twice for a lockstep compare without a synchronizer inside the compared logic (DEC-033).

| Block | Responsibility | Inputs / outputs | Clock/reset domain | State or storage |
|---|---|---|---|---|
| u_csr (`m_vlsit_csr_gpio`) | APB slave, register storage and decode, write and read events | APB, register fields, sideband events | CLK-APB / RST-APB | All workbook registers |
| u_aon (`m_gpio_aon`) | Pad synchronizer, glitch filter, debounce, wake-up detector, AON side of the clear handshake | `i_pad_in`, AON settings; filtered levels, `o_int_wake`, wake status | CLK-AON / RST-AON | 4 to 9 flops per pin, prescaler |
| u_rst_lvl (`m_gpio_rst_lvl`) | Delayed AON reset for the level path of u_aon (DEC-031) | `w_rst_n_aon`, reset pin, scan mode; `w_rst_n_lvl` | CLK-AON / RST-AON | `PARA_SYNC_STAGES` + 1 flops |
| u_ctrl (`m_gpio_ctrl`) | Readback, event detection, pin and system interrupts, output data and drive, lock, counters, pattern match, event outputs, output DMA and pin DMA | Filtered levels, register fields; pads out, interrupts, events, DMA | CLK-APB / RST-APB | Output, interrupt, counter and lock state |
| u_cap (`m_gpio_cap`) | Strobe synchronizer, strobe delay, capture FIFO, capture DMA handshake | `i_cap_strb`, capture data, `i_dma_cap_ack`; `o_dma_cap_req`, FIFO status | CLK-APB / RST-APB | FIFO of `PARA_CAP_DEPTH` x `PARA_CAP_W` |
| `m_gpio_hs` (4 instances) | 4-phase DMA request handshake requester | pending, acknowledge; request, done | CLK-APB / RST-APB | FSM hs |
| u_pad (`m_gpio_pad`) | Pad source selection (GPIO, alternate functions), alternate input gating, safe-state override and hold, output loopback check, configuration integrity check | GPIO pad values from u_ctrl, alternate signals, `i_safe_req`, configuration fields; `o_pad_out`, `o_pad_oe`, `o_alt*_in`, safety events | CLK-APB / RST-APB, plus the clockless safe path | Registered pad selection, safe hold flag, loopback counters, stored parities |
| u_core (`m_gpio_core`) | Holds u_csr, u_ctrl, u_cap and the tie cells; takes a synchronized level when both synchronizers agree | Checked APB, synchronized levels; pads, interrupts, DMA | CLK-APB / RST-APB | One flop per synchronized bit with a safety level |
| u_bus (`m_gpio_bus`) | APB5 check of the request signals, access blocking with error response, parity generation of the response | APB ports and check signals; APB signals to u_core; parity status | CLK-APB / RST-APB | Block flag, error address and group |
| u_sync_apb, u_sync_lvl, u_sync_wake (`m_gpio_sync`) | Synchronizer banks, one or two synchronizers per bit, difference check | Asynchronous levels; synchronized levels | destination clock | 2 or 3 flops per bit and synchronizer |
| u_dcls_core, u_dcls_aon (`m_gpio_dcls`) | Input delay, reset and compare of the copy of u_core and u_aon (level 1 and 2) | Inputs and outputs of the main logic, outputs of the copy; errors | CLK-APB or CLK-AON | 2 flops per input and output |
| u_mon (`m_gpio_mon`) | Second computation and compare of the pad outputs and, at level 2, of the alternate inputs | Settings, alternate functions, pads; errors | CLK-APB / RST-APB | Synchronizer and filter per pin |
| u_alarm (`m_gpio_alarm`) | Sticky alarm per detector, alarm outputs, safe level request, clear and test requests | Errors, watchdog levels, clear, injection; alarm wires, status | CLK-APB and CLK-AON | 2 flops per detector |
| `m_vlsit_afifo_cell_sync`, `m_vlsit_rst_sync`, `m_vlsit_tie` | Library synchronizer, reset synchronizer, tie cells | | per use | |

Fixed trade-offs: (0) the alternate-function and safe-state paths are combinational through `m_gpio_pad`, so the pads leave the flop-output rule of REQ-FUNC-001 only for these two paths; (1) pin events are detected in the APB domain from AON-filtered levels, so the interrupt latency includes one crossing; (2) all register storage is in the generated CSR, so unused pin bits of a 32-bit field remain as flops (DEC-001); (3) the capture data reuse the readback path of `gpio_in`.

### 5.2 Block diagram

![Block diagram of the top module](figures/gpio_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "gpio_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 200,
    "gap_v": 120,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "TOP",
      "(m_gpio_top)"
    ],
    "block_label": [
      "TOP",
      "(m_gpio_top)"
    ],
    "block_row": [
      "TOP (m_gpio_top)",
      "Structural top of the GPIO IP: ports, parameters, instances and interconnect.",
      "Section 14.2"
    ]
  },
  "frame_row": [
    "TOP (m_gpio_top) frame",
    "Structural top of the GPIO IP.",
    "Section 14.2"
  ],
  "frame_interfaces": [
    "CRST",
    "APB",
    "PADI",
    "WAKE",
    "INT",
    "ALM",
    "PADO",
    "ALT",
    "SAFR"
  ],
  "blocks": [
    {
      "key": "RSTN",
      "label": [
        "u_rst_sync_*",
        "(m_vlsit_rst_sync_scan)"
      ],
      "width": 220,
      "row": 0,
      "col": 0,
      "row_name": "u_rst_sync_* (m_vlsit_rst_sync_scan)",
      "function": "Reset synchronizers of both clocks, bypassed in scan mode; u_rst_lvl (m_gpio_rst_lvl) delays the always-on reset for the level path. With a safety level each domain has a second one.",
      "source": "Section 14.2"
    },
    {
      "key": "BUS",
      "label": [
        "u_bus",
        "(m_gpio_bus)"
      ],
      "width": 140,
      "row": 0,
      "col": 1,
      "row_name": "u_bus (m_gpio_bus)",
      "function": "Checks the APB5 parity of the request, blocks a failing access and generates the parity of the response. Twice at level 2.",
      "source": "Section 14.2"
    },
    {
      "key": "DCLS",
      "label": [
        "u_dcls_core, _aon",
        "(m_gpio_dcls)"
      ],
      "width": 160,
      "row": 2,
      "col": 2,
      "row_name": "u_dcls_core, _aon (m_gpio_dcls)",
      "function": "Level 1 and 2: delays the inputs of the lockstep copies, releases their reset and compares their outputs with the main logic.",
      "source": "Section 14.2"
    },
    {
      "key": "SYNC",
      "label": [
        "u_sync_*",
        "(m_gpio_sync)"
      ],
      "width": 140,
      "row": 1,
      "col": 0,
      "row_name": "u_sync_* (m_gpio_sync)",
      "function": "Synchronizer banks into both clocks, with an optional second synchronizer per bit and a difference check.",
      "source": "Section 14.2"
    },
    {
      "key": "CORE",
      "label": [
        "u_core",
        "(m_gpio_core)"
      ],
      "width": 140,
      "row": 1,
      "col": 1,
      "row_name": "u_core (m_gpio_core)",
      "function": "Registers, pin control, interrupts, capture and DMA handshakes of the register clock. Copied at level 1 and 2.",
      "source": "Section 14.2"
    },
    {
      "key": "ALARM",
      "label": [
        "u_alarm",
        "(m_gpio_alarm)"
      ],
      "width": 140,
      "row": 1,
      "col": 3,
      "row_name": "u_alarm (m_gpio_alarm)",
      "function": "Level 1 and 2: sticky alarm of each detector, alarm wires, safe level request, clear and test requests.",
      "source": "Section 14.2"
    },
    {
      "key": "AON",
      "label": [
        "u_aon",
        "(m_gpio_aon)"
      ],
      "width": 140,
      "row": 2,
      "col": 0,
      "row_name": "u_aon (m_gpio_aon)",
      "function": "Always-on input path: glitch filter, debounce, wake-up detection and sticky status. Copied at level 1 and 2.",
      "source": "Section 14.2"
    },
    {
      "key": "PAD",
      "label": [
        "u_pad",
        "(m_gpio_pad)"
      ],
      "width": 140,
      "row": 0,
      "col": 2,
      "row_name": "u_pad (m_gpio_pad)",
      "function": "Pad source selection, alternate inputs, safe state, loopback check and configuration check.",
      "source": "Section 14.2"
    },
    {
      "key": "MON",
      "label": [
        "u_mon",
        "(m_gpio_mon)"
      ],
      "width": 140,
      "row": 1,
      "col": 2,
      "row_name": "u_mon (m_gpio_mon)",
      "function": "Level 1 and 2: computes the pad outputs a second time and compares them with u_pad.",
      "source": "Section 14.2"
    }
  ],
  "connectors": [
    {
      "id": "RSY",
      "src": "RSTN",
      "src_side": "B",
      "dst": "SYNC",
      "dst_side": "T"
    },
    {
      "id": "APBI",
      "src": "BUS",
      "src_side": "B",
      "dst": "CORE",
      "dst_side": "T"
    },
    {
      "id": "LVLS",
      "src": "SYNC",
      "src_side": "R",
      "dst": "CORE",
      "dst_side": "L"
    },
    {
      "id": "LVA",
      "src": "AON",
      "src_side": "T",
      "dst": "SYNC",
      "dst_side": "B"
    },
    {
      "id": "PADV",
      "src": "CORE",
      "src_side": "R",
      "dst": "PAD",
      "dst_side": "L"
    },
    {
      "id": "CERR",
      "src": "DCLS",
      "src_side": "R",
      "dst": "ALARM",
      "dst_side": "B"
    },
    {
      "id": "CPY",
      "src": "CORE",
      "src_side": "B",
      "dst": "DCLS",
      "dst_side": "L"
    },
    {
      "id": "MERR",
      "src": "MON",
      "src_side": "R",
      "dst": "ALARM",
      "dst_side": "L"
    },
    {
      "id": "PMON",
      "src": "PAD",
      "src_side": "B",
      "dst": "MON",
      "dst_side": "T"
    }
  ],
  "externals": [
    {
      "id": "CRST",
      "block": "RSTN",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CRST",
        "clocks, resets"
      ]
    },
    {
      "id": "APB",
      "block": "BUS",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "APB",
        "APB5"
      ]
    },
    {
      "id": "PADI",
      "block": "SYNC",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "i_pad_in"
      ]
    },
    {
      "id": "WAKE",
      "block": "AON",
      "side": "L",
      "dir": "out",
      "pos": 0,
      "text": [
        "WAKE",
        "o_int_wake"
      ]
    },
    {
      "id": "INT",
      "block": "CORE",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "INT, DMA"
      ]
    },
    {
      "id": "ALM",
      "block": "ALARM",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "ALM",
        "o_safety_alarm_*"
      ]
    },
    {
      "id": "PADO",
      "block": "PAD",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "PADO"
      ]
    },
    {
      "id": "ALT",
      "block": "PAD",
      "side": "T",
      "dir": "in",
      "pos": 1,
      "text": [
        "ALT"
      ]
    },
    {
      "id": "SAFR",
      "block": "PAD",
      "side": "T",
      "dir": "in",
      "pos": 2,
      "text": [
        "i_safe_req"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "CRST",
      "name": "Clocks and resets",
      "category": "custom",
      "active": "SoC -> TOP",
      "signals": "i_clk_aon, i_rst_n_aon, i_clk_apb, i_rst_n_apb"
    },
    {
      "id": "APB",
      "name": "APB4 completer with APB5 parity",
      "category": "handshake",
      "active": "external -> TOP",
      "signals": "external -> TOP: i_apb_psel, i_apb_penable, i_apb_pwrite, i_apb_paddr, i_apb_pwdata, i_apb_pstrb, i_apb_pprot, i_apb_paddrchk, i_apb_pctrlchk, i_apb_pselchk, i_apb_penablechk, i_apb_pwdatachk, i_apb_pstrbchk; TOP -> external: o_apb_pready, o_apb_prdata, o_apb_pslverr, o_apb_preadychk, o_apb_prdatachk, o_apb_pslverrchk, i_ctrl_protect_en, i_ctrl_slverr_en, i_dft_scan_mode"
    },
    {
      "id": "PADI",
      "name": "Pad inputs and capture strobe",
      "category": "custom",
      "active": "pad ring, camera -> TOP",
      "signals": "i_pad_in (to u_aon and to the readback synchronizers of u_ctrl), i_cap_strb"
    },
    {
      "id": "WAKE",
      "name": "Wake-up request",
      "category": "custom",
      "active": "TOP -> power controller",
      "signals": "o_int_wake"
    },
    {
      "id": "INT",
      "name": "Interrupts, events and DMA handshakes",
      "category": "custom",
      "active": "TOP -> interrupt controller, event fabric, DMA",
      "signals": "o_int_gpio, o_int_pin, o_int_sys, o_evt_pin, TOP -> DMA: o_dma_out_req, o_dma_pin_req; DMA -> TOP: i_dma_out_ack, i_dout_trig, i_dma_pin_ack, TOP -> DMA: o_dma_cap_req; DMA -> TOP: i_dma_cap_ack"
    },
    {
      "id": "ALM",
      "name": "Safety alarm",
      "category": "custom",
      "active": "TOP -> SoC error collector",
      "signals": "o_safety_alarm_p, o_safety_alarm_n"
    },
    {
      "id": "PADO",
      "name": "Pad outputs",
      "category": "custom",
      "active": "TOP -> pad ring",
      "signals": "o_pad_out, o_pad_oe"
    },
    {
      "id": "ALT",
      "name": "Alternate function pins",
      "category": "custom",
      "active": "peripherals <-> TOP",
      "signals": "peripherals -> TOP: i_alt0_out, i_alt0_oe, i_alt1_out, i_alt1_oe; TOP -> peripherals: o_alt0_in, o_alt1_in"
    },
    {
      "id": "SAFR",
      "name": "Safe request",
      "category": "custom",
      "active": "SoC fault logic -> TOP",
      "signals": "i_safe_req"
    },
    {
      "id": "RSY",
      "name": "Synchronized resets",
      "category": "custom",
      "active": "u_rst_sync_* -> all blocks",
      "signals": "w_rst_n_apb, w_rst_n_aon, w_rst_n_lvl"
    },
    {
      "id": "APBI",
      "name": "Checked APB request",
      "category": "custom",
      "active": "u_bus -> u_core",
      "signals": "o_csr_psel, i_csr_pready, i_csr_pslverr, i_csr_prdata"
    },
    {
      "id": "LVLS",
      "name": "Synchronized pads, levels and wake status",
      "category": "custom",
      "active": "u_sync_apb -> u_core",
      "signals": "i_sync, i_sync_r"
    },
    {
      "id": "LVA",
      "name": "Pads to u_aon, levels back",
      "category": "custom",
      "active": "u_aon <-> u_sync_lvl, u_sync_apb",
      "signals": "i_lvl_sync, i_lvl_sync_r, o_lvl_aon, o_vld_aon, o_wake_sts"
    },
    {
      "id": "PADV",
      "name": "GPIO pad values, lock-filtered settings and pad levels",
      "category": "custom",
      "active": "u_ctrl -> u_pad",
      "signals": "u_ctrl -> u_pad: w_gpio_out, w_gpio_oe, w_alt_sel_nxt, w_safe_en, w_safe_oe, w_safe_val, w_pad_sync, w_cfg_upd; u_pad -> u_ctrl: w_safe_req_s, w_ochk_set, w_cfg_err_evt; u_csr fields of u_pad pass beside u_ctrl (gpio_alt_idle, gpio_safe_ctrl, gpio_safe_rel, gpio_ochk_en, gpio_ochk_cfg, gpio_ochk_sts, gpio_cchk_ctrl)"
    },
    {
      "id": "CPY",
      "name": "Inputs and outputs of the lockstep copies",
      "category": "custom",
      "active": "u_core, u_aon -> u_dcls_core, u_dcls_aon",
      "signals": "i_in, i_out_m, i_out_c"
    },
    {
      "id": "CERR",
      "name": "Lockstep and reset errors",
      "category": "custom",
      "active": "u_dcls_core, u_dcls_aon -> u_alarm",
      "signals": "o_cmp_err, o_rst_err, o_run, o_dead"
    },
    {
      "id": "PMON",
      "name": "Pads and settings",
      "category": "custom",
      "active": "u_pad, u_core -> u_mon",
      "signals": "i_pad_out, i_pad_oe, i_alt0_in, i_alt1_in"
    },
    {
      "id": "MERR",
      "name": "Monitor errors",
      "category": "custom",
      "active": "u_mon -> u_alarm",
      "signals": "o_pad_err, o_alt_err"
    }
  ],
  "legend_note": "Every block is a child module instance; the top holds connections only. The blocks u_dcls_*, u_mon and u_alarm exist with PARA_ASIL_TARGET = 1 or 2."
}
```

*Figure 5-1. Block diagram of the top module. Source: `figures/gpio_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

### 5.3 Transaction and dataflow

1. **Input:** pad, AON synchronizer, glitch filter, optional debounce, AON-to-APB synchronizer (`w_lvl_apb`), edge and level detection, interrupt raw bit, mask, `o_int_pin`. The same detected event feeds the edge counter, the event output and the pin DMA trigger; the synchronized level feeds the pattern-match units.
2. **Output:** APB write, CSR field (`gpio_out`, `gpio_oe`, `gpio_od`), open-drain logic and GPIO pad flops in u_ctrl, pad source selection and safe-state override in u_pad, `o_pad_out` and `o_pad_oe`. Atomic and masked writes are APB writes to write-only registers; the write event loads the new value into `gpio_out` one cycle later.
3. **Capture:** strobe synchronizer, edge detect, delay pipeline, FIFO write of `gpio_in` bits, request, DMA read of `gpio_cap_data`, acknowledge, FIFO pop.
4. **Wake-up:** filtered level in AON, edge detector, sticky status, `o_int_wake`; software clears through a toggle handshake.
5. **Safe state:** `i_safe_req` (or the hold flag) selects the safe values in u_pad without a clock; the synchronized request sets `gpio_sraw.safe` and, when latched, the hold flag.
6. **APB parity:** APB inputs, odd-parity check, block flag, either u_csr or the error response, response parity generation.
7. **Safety level:** the main logic drives the outputs. The copy gets the same inputs 2 cycles later, and `m_gpio_dcls` compares its outputs with the main outputs of 2 cycles before. Every detector sends a pulse to `m_gpio_alarm`; its alarm bit drives the alarm wires and, through the safe state of u_pad, the safe level of the selected pins.

### 5.4 Invariants

- `o_pad_out[i]` = 0 whenever `gpio_od.od[i]` = 1 and pin i uses the GPIO source outside the safe state (REQ-FUNC-003).
- While the safe request or the hold flag is active, a pin with `gpio_safe_en.en[i]` = 1 shows its safe state, whatever its source (REQ-FUNC-023).
- An access with an APB parity error never changes a register (REQ-IF-006).
- At most one register update source acts on `gpio_out` in one cycle, because APB transfers are serialized and take at least 3 cycles (setup, access, wait state).
- A DMA request output is never high while its acknowledge has not returned low since the previous transfer (REQ-IF-002).
- The capture FIFO never holds more than `PARA_CAP_DEPTH` words; a write on full never overwrites.
- A locked pin's output enable, open-drain selection, pad function and safe-state settings never change until APB reset.
- The copy of the safety logic never drives an output of the IP, except the second safe-state path of level 2 (REQ-FUNC-034).
- Without a fault no alarm is raised, whatever the phase of the clocks and resets and the resolution of the synchronizers (REQ-FUNC-027 to REQ-FUNC-031, with ASM-013 to ASM-016).

## 6. External interfaces and ports

### 6.1 Interface inventory

| Interface ID | Type and revision | Role | Direction at IP boundary | Clock domain | Required / optional | Configurations |
|---|---|---|---|---|---|---|
| IF-001 | AMBA APB4 (REF-001) | Completer | In/out | CLK-APB | Required | All |
| IF-002 | Pad interface (custom) | Pin driver and receiver | In/out | async in, CLK-APB out | Required | All |
| IF-003 | Interrupts (level) | Interrupt source | Out | CLK-APB, CLK-AON (`o_int_wake`) | Required | All |
| IF-004 | Event outputs (pulse) | Event source | Out | CLK-APB | Ports always; active with PARA_EVT_EN = 1 | All |
| IF-005 | Capture strobe and capture DMA handshake | DMA requester | In/out | async strobe, CLK-APB | Ports always; active with PARA_CAP_EN = 1 | All |
| IF-006 | Output DMA handshake and trigger | DMA requester | In/out | CLK-APB | Ports always; active with PARA_DOUT_EN = 1 | All |
| IF-007 | Pin DMA handshakes | DMA requester | In/out | CLK-APB | Ports always; active with PARA_PDMA_NUM >= 1 | All |
| IF-008 | Clocks, resets, DFT and static controls | Sink | In | per port | Required | All |
| IF-009 | Alternate function pins (custom) | Pad source and input for two SoC peripherals | In/out | peripheral clocks; combinational through the IP | Ports always; active with PARA_ALT_NUM >= 1 | All |
| IF-010 | Safe request (level) | Fault input from the SoC safety logic | In | async | Port always; active with PARA_SAFE_EN = 1 | All |
| IF-011 | APB5 interface parity check signals | Completer side of IF-001 | In/out | CLK-APB | Ports always; active with PARA_APB_PAR_EN = 1 | All |
| IF-012 | Safety alarm (two wires, level) | Alarm source for the SoC error collector | Out | CLK-APB and CLK-AON flops | Ports always; active with PARA_ASIL_TARGET >= 1 | All |

### 6.2 Complete port list

`N` = `PARA_PIN_NUM`. Port widths depend on `N` only; no parameter adds or removes a port.

| Port | Direction | Width | Meaning (function) | Clock domain | Signal type | Reset / idle value | Timing / sampling | Configurations |
|---|---|---|---|---|---|---|---|---|
| i_clk_apb | Input | 1 | APB and register clock | CLK-APB | Clock | N/A: a clock has no reset value | Rising edge | All |
| i_rst_n_apb | Input | 1 | APB domain reset, active low | async, released by `m_vlsit_rst_sync` to CLK-APB | Reset (asynchronous assertion, level) | 0 during reset | Release synchronized inside the IP | All |
| i_clk_aon | Input | 1 | Always-on clock for filter, debounce and wake-up | CLK-AON | Clock | N/A: a clock has no reset value | Rising edge | All |
| i_rst_n_aon | Input | 1 | AON domain reset, active low | async, released by `m_vlsit_rst_sync` to CLK-AON | Reset (asynchronous assertion, level) | 0 during reset | Release synchronized inside the IP | All |
| i_dft_scan_mode | Input | 1 | Scan mode; bypasses the reset synchronizers | async | Static (0 in functional mode) | 0 | Constant during a test pattern | All |
| i_ctrl_protect_en | Input | 1 | Enables the PPROT[1] check of the CSR | CLK-APB | Static (tie-off) | SoC constant | Constant after reset | All |
| i_ctrl_slverr_en | Input | 1 | Enables PSLVERR responses of the CSR | CLK-APB | Static (tie-off) | SoC constant | Constant after reset | All |
| i_apb_psel | Input | 1 | APB select | CLK-APB | Level (held for the transfer) | 0 | APB4 setup/access | All |
| i_apb_penable | Input | 1 | APB enable | CLK-APB | Level (held until o_apb_pready) | 0 | APB4 access phase | All |
| i_apb_pwrite | Input | 1 | APB write | CLK-APB | Data (valid with i_apb_psel) | 0 | Stable during the transfer | All |
| i_apb_paddr | Input | 16 | APB byte address | CLK-APB | Data (valid with i_apb_psel) | 0 | Stable during the transfer | All |
| i_apb_pwdata | Input | 32 | APB write data | CLK-APB | Data (valid with i_apb_psel and i_apb_pwrite) | 0 | Stable during the transfer | All |
| i_apb_pstrb | Input | 4 | APB write strobes | CLK-APB | Data (valid with i_apb_psel and i_apb_pwrite) | 0 | Must be 0xF for a write | All |
| i_apb_pprot | Input | 3 | APB protection; bit 1 checked | CLK-APB | Data (valid with i_apb_psel) | 0 | Stable during the transfer | All |
| o_apb_pready | Output | 1 | APB ready | CLK-APB | Level (one cycle per transfer) | 0 | 1 wait state, 0 for an error | All |
| o_apb_prdata | Output | 32 | APB read data | CLK-APB | Data (valid with o_apb_pready on a read) | 0 | Registered | All |
| o_apb_pslverr | Output | 1 | APB error | CLK-APB | Data (valid with o_apb_pready) | 0 | Registered | All |
| i_pad_in | Input | N | Pad input levels | async; `m_vlsit_afifo_cell_sync` to CLK-APB and CLK-AON | Level (held at least 2 AON cycles to be seen) | Pad dependent | Asynchronous | All |
| o_pad_out | Output | N | Pad output data | CLK-APB; combinational from IF-009 and `i_safe_req` | Level | boot value (REQ-PARAM-005) | GPIO: flop output; alternate and safe paths combinational | All |
| o_pad_oe | Output | N | Pad output enable, active high | CLK-APB; combinational from IF-009 and `i_safe_req` | Level | boot value (REQ-PARAM-005) | GPIO: flop output; alternate and safe paths combinational | All |
| o_int_gpio | Output | 1 | Combined pin interrupt, OR of o_int_pin | CLK-APB | Level (held until cleared) | 0 | OR of flops | All |
| o_int_pin | Output | N | Per-pin interrupt | CLK-APB | Level (held until cleared) | 0 | Flop outputs | All |
| o_int_sys | Output | 1 | System interrupt, OR of `gpio_ssts` | CLK-APB | Level (held until cleared) | 0 | Flop output | All |
| o_int_wake | Output | 1 | Wake-up request to the power controller | CLK-AON | Level (held until gpio_wake_clr) | 0 | Flop output | All; 0 when PARA_WAKE_EN = 0 |
| o_evt_pin | Output | N | Per-pin event pulse to the SoC event fabric | CLK-APB | Pulse (1 cycle per event) | 0 | Flop outputs | All; 0 when PARA_EVT_EN = 0 |
| i_cap_strb | Input | 1 | Capture strobe | async; `m_vlsit_afifo_cell_sync` to CLK-APB | Level (each phase held at least 2 APB cycles) | 0 | Selected edge captures | All; unused when PARA_CAP_EN = 0 |
| o_dma_cap_req | Output | 1 | Capture DMA request | CLK-APB | Level (held until i_dma_cap_ack) | 0 | 4-phase | All; 0 when PARA_CAP_EN = 0 |
| i_dma_cap_ack | Input | 1 | Capture DMA acknowledge | CLK-APB | Level (held until o_dma_cap_req falls) | 0 | 4-phase | All |
| i_dout_trig | Input | 1 | Output DMA trigger | CLK-APB | Pulse (1 cycle per trigger) | 0 | Sampled each cycle | All; unused when PARA_DOUT_EN = 0 |
| o_dma_out_req | Output | 1 | Output DMA request | CLK-APB | Level (held until i_dma_out_ack) | 0 | 4-phase | All; 0 when PARA_DOUT_EN = 0 |
| i_dma_out_ack | Input | 1 | Output DMA acknowledge | CLK-APB | Level (held until o_dma_out_req falls) | 0 | 4-phase | All |
| o_dma_pin_req | Output | 2 | Pin DMA requests, one per channel | CLK-APB | Level (held until i_dma_pin_ack) | 0 | 4-phase | All; channel K is 0 when K is not below PARA_PDMA_NUM |
| i_dma_pin_ack | Input | 2 | Pin DMA acknowledges | CLK-APB | Level (held until o_dma_pin_req falls) | 0 | 4-phase | All |
| i_alt0_out | Input | N | Pad data of alternate function 0 | peripheral clock (combinational to `o_pad_out`) | Level | 0 | Passed when the pin selects function 0 | All; unused when PARA_ALT_NUM = 0 |
| i_alt0_oe | Input | N | Pad output enable of alternate function 0 | peripheral clock (combinational to `o_pad_oe`) | Level | 0 | Passed when the pin selects function 0 | All; unused when PARA_ALT_NUM = 0 |
| o_alt0_in | Output | N | Pad input level for alternate function 0 | async (combinational from `i_pad_in`) | Level | `gpio_alt_idle` | Pad level when selected, idle level otherwise | All; idle level when PARA_ALT_NUM = 0 |
| i_alt1_out | Input | N | Pad data of alternate function 1 | peripheral clock (combinational to `o_pad_out`) | Level | 0 | Passed when the pin selects function 1 | All; unused when PARA_ALT_NUM < 2 |
| i_alt1_oe | Input | N | Pad output enable of alternate function 1 | peripheral clock (combinational to `o_pad_oe`) | Level | 0 | Passed when the pin selects function 1 | All; unused when PARA_ALT_NUM < 2 |
| o_alt1_in | Output | N | Pad input level for alternate function 1 | async (combinational from `i_pad_in`) | Level | `gpio_alt_idle` | Pad level when selected, idle level otherwise | All; idle level when PARA_ALT_NUM < 2 |
| i_safe_req | Input | 1 | Safe-state request from the SoC fault logic | async; `m_vlsit_afifo_cell_sync` to CLK-APB for status | Level (glitch-free; held at least PARA_SYNC_STAGES + 1 APB cycles to be recorded) | 0 | Combinational override of the pads; synchronized copy for status | All; ignored when PARA_SAFE_EN = 0 |
| i_apb_paddrchk | Input | 2 | Odd parity of `i_apb_paddr`, one bit per byte | CLK-APB | Data (valid with i_apb_psel) | 0 | Checked in the setup phase | All; ignored when PARA_APB_PAR_EN = 0 |
| i_apb_pctrlchk | Input | 1 | Odd parity of `i_apb_pprot` and `i_apb_pwrite` | CLK-APB | Data (valid with i_apb_psel) | 0 | Checked in the setup phase | All; ignored when PARA_APB_PAR_EN = 0 |
| i_apb_pselchk | Input | 1 | Odd parity of `i_apb_psel` | CLK-APB | Level | 1 (parity of psel = 0) | Checked every cycle | All; ignored when PARA_APB_PAR_EN = 0 |
| i_apb_penablechk | Input | 1 | Odd parity of `i_apb_penable` | CLK-APB | Level | 1 (parity of penable = 0) | Checked every cycle | All; ignored when PARA_APB_PAR_EN = 0 |
| i_apb_pwdatachk | Input | 4 | Odd parity of `i_apb_pwdata`, one bit per byte | CLK-APB | Data (valid with i_apb_psel and i_apb_pwrite) | 0 | Checked in the setup phase of a write | All; ignored when PARA_APB_PAR_EN = 0 |
| i_apb_pstrbchk | Input | 1 | Odd parity of `i_apb_pstrb` | CLK-APB | Data (valid with i_apb_psel and i_apb_pwrite) | 0 | Checked in the setup phase of a write | All; ignored when PARA_APB_PAR_EN = 0 |
| o_apb_preadychk | Output | 1 | Odd parity of `o_apb_pready` | CLK-APB | Level | 1 | Every cycle | All; 0 when PARA_APB_PAR_EN = 0 |
| o_apb_prdatachk | Output | 4 | Odd parity of `o_apb_prdata`, one bit per byte | CLK-APB | Data (valid with o_apb_pready on a read) | 0xF | Every cycle; bit 0 inverted on reads while `gpio_par_ctrl.inj` = 1 | All; 0 when PARA_APB_PAR_EN = 0 |
| o_apb_pslverrchk | Output | 1 | Odd parity of `o_apb_pslverr` | CLK-APB | Level | 1 | Every cycle | All; 0 when PARA_APB_PAR_EN = 0 |
| o_safety_alarm_p | Output | 1 | Safety alarm, 1 = alarm | async: OR of CLK-APB and CLK-AON flops | Level (sticky until cleared) | 0 | Synchronize at the receiver | All; constant 0 when PARA_ASIL_TARGET = 0 |
| o_safety_alarm_n | Output | 1 | Safety alarm, 0 = alarm; own flops, separate from o_safety_alarm_p | async: AND of CLK-APB and CLK-AON flops | Level (sticky until cleared) | 1 | Synchronize at the receiver | All; constant 1 when PARA_ASIL_TARGET = 0 |

### 6.3 Protocol behavior

APB transfers are handled entirely by the generated CSR (REF-006); the cases are listed in 11.4. The DMA interfaces use one 4-phase handshake (FSM hs, 10.1):

| Case | Legal behavior | Illegal / unsupported case | IP response | Requirement IDs |
|---|---|---|---|---|
| DMA request | Request rises when work is pending and the acknowledge is low | Acknowledge high while no request | Ignored; FSM stays in its state until the acknowledge is low | REQ-IF-002 |
| DMA acknowledge | Acknowledge rises after the DMA read (capture) or write (output), held until the request falls | Acknowledge pulse shorter than the request fall | Request falls one cycle after the acknowledge is seen high; next request waits for acknowledge low | REQ-IF-002 to REQ-IF-005 |
| Capture strobe | Each phase held at least 2 APB cycles | Shorter phase | Edge may be missed by the synchronizer; not detectable (DEC-005) | REQ-FUNC-016 |
| Output trigger | One-cycle pulse | Pulse while a request is pending | Pulse counted as missed, `gpio_sraw.dout_mis` set | REQ-FUNC-018 |
| APB parity | Every check input has odd parity over its signal group (ASM-011) | A check bit with even parity | Setup-phase error: access blocked, PSLVERR in the first access cycle, `gpio_sraw.par_err`, `gpio_par_sts`; select or enable error outside a transfer: `gpio_sraw.par_err` only | REQ-IF-006 |
| Safe request | Glitch-free level from the SoC fault logic | Glitch or pulse shorter than PARA_SYNC_STAGES + 1 APB cycles | The pads follow the request combinationally; a short pulse may not be recorded in `gpio_sraw.safe` or the hold flag | REQ-FUNC-023, REQ-FUNC-024 |
| Safety alarm | `o_safety_alarm_p` = NOT `o_safety_alarm_n`; the SoC treats equal levels as an alarm after synchronization and a short filter | Single-wire use | A fault of one wire is not seen | REQ-FUNC-032 |
| Alternate function | Peripheral drives `i_altK_out`/`i_altK_oe` in its own clock domain | Switching `gpio_alt_sel` while the peripheral drives | One glitch of the pad at the register update is possible; software switches with the peripheral idle (11.2) | REQ-FUNC-021 |

### 6.4 Interrupts and events

| Signal/event | Polarity | Assert condition | Clear/deassert condition | Mask/priority | Crossing | Reset state |
|---|---|---|---|---|---|---|
| o_int_pin[i] | High | bit i of `gpio_irq_raw` AND bit i of `gpio_irq_en`, registered | Software clears bit i of `gpio_irq_raw` or bit i of `gpio_irq_en` | `gpio_irq_en` | Event from CLK-AON synchronized before detection | 0 |
| o_int_gpio | High | Any `o_int_pin` | All `o_int_pin` low | Per pin | None | 0 |
| o_int_sys | High | Any `gpio_ssts` bit | All clear | `gpio_sen` | None | 0 |
| o_int_wake | High | AON wake status not zero | `gpio_wake_clr` handshake completes, or AON reset | `gpio_wake_en` | Clear request APB to AON (CDC-004) | 0 |
| o_evt_pin[i] | High, 1 cycle | Pin event with `gpio_evt_en.en[i]` = 1 | Next cycle | `gpio_evt_en` | None | 0 |

## 7. Clock, reset, and power

### 7.1 Clock domains

| Domain | Clock port | Edge | Frequency range | Source | Relationship to other clocks | Gating policy |
|---|---|---|---|---|---|---|
| CLK-APB | i_clk_apb | Rising | up to 500 MHz; at least f(CLK-AON) while both run | SoC APB clock | Asynchronous to CLK-AON | May stop in sleep; wake-up does not need it |
| CLK-AON | i_clk_aon | Rising | 32.768 kHz to 100 MHz | RTC crystal or RC oscillator | Asynchronous to CLK-APB | Never stopped while wake-up is armed |

### 7.2 CDC and RDC

| Crossing ID | From → to | Signals | Structure | Reset handling | Constraints / verification |
|---|---|---|---|---|---|
| CDC-001 | pad → CLK-APB | `i_pad_in` readback | `m_vlsit_afifo_cell_sync` per pin (2 flops) | RST-APB | Single-bit levels; CDC tool |
| CDC-002 | pad → CLK-AON | `i_pad_in` event path | `m_vlsit_afifo_cell_sync` per pin | RST-AON | Single-bit levels |
| CDC-003 | CLK-AON → CLK-APB | filtered levels and a valid flag | `m_vlsit_afifo_cell_sync` per bit; event detection waits for the synchronized valid flag | RST-APB | Independent single-bit levels, each held at least 2 AON cycles (REQ-CLK-001); each one comes directly from a flop (DEC-030). The valid flag and the levels never change in the same AON cycle around a reset: the flag falls at least one AON cycle before the levels and rises 2 AON cycles after them, so one synchronizer that is a cycle late does no harm (DEC-031) |
| CDC-004 | CLK-APB → CLK-AON | wake clear mask with toggle request; toggle acknowledge and clear ready flag back | Every mask bit and the toggle have their own `m_vlsit_afifo_cell_sync`; the mask is held stable until the synchronized acknowledge toggle returns and is used one AON cycle after the synchronized toggle changes, so a mask bit that arrives one cycle late is still in time (DEC-030); a clear write before that is ignored (DEC-028); no clear is accepted until the synchronized clear ready flag is 1 (DEC-029); at a safety level two flops hold this flag (DEC-049) | RST-APB clears the request, RST-AON the acknowledge; either one clears the clear ready flag | Mask held at `PARA_SYNC_STAGES` + 2 AON edges up to its use, formal WCL-008; CDC tool |
| CDC-005 | CLK-APB → CLK-AON | debounce and wake settings (`gpio_dbnc_*`, `gpio_wake_en`, `_fall`, `_both`) | `m_vlsit_afifo_cell_sync` per bit; quasi-static | RST-AON | Software changes them only while the feature is disabled (11.2); waived as static in CDC |
| CDC-006 | CLK-AON → CLK-APB | wake status bits | `m_vlsit_afifo_cell_sync` per bit | RST-APB | Sticky single-bit levels |
| CDC-007 | async → CLK-APB | `i_cap_strb` | `m_vlsit_afifo_cell_sync` | RST-APB | Single bit |
| CDC-008 | async → CLK-APB | `i_safe_req` status | `m_vlsit_afifo_cell_sync` (PARA_SYNC_STAGES flops); with a safety level three of them, `u_sync_safe`, `u_dont_touch_sync_safe_r` and `u_dont_touch_sync_safe_v`, and only the majority of the three is used (DEC-048) | RST-APB, the second and third with the reset of the copy | Single-bit level; the three results can differ by one cycle, and the majority then changes at most one cycle late; the override path itself is combinational and not a crossing. The loopback check uses this synchronized copy, not the pads (DEC-030) |
| CDC-009 | pad → CLK-APB | `i_pad_in` loopback compare | Shares the CDC-001 synchronizer output | RST-APB | Single-bit levels |
| CDC-010 | as CDC-001 to CDC-008 | second synchronizer of each bit (level 1 and 2) | Second `m_vlsit_afifo_cell_sync` per bit in `m_gpio_sync`, `u_dont_touch_sync_r`; both sample the same source flop or pin, except the clear ready flag, where each samples its own flop of the pair (DEC-049) | as the first synchronizer | The two results can differ by one cycle; the users wait for agreement, so no reconvergence reaches the logic (SFS-001) |
| CDC-011 | CLK-APB → CLK-AON | clear and injection requests, `gpio_sfty_pin` (level 1 and 2) | Request level per bit held until its acknowledge returns; `m_vlsit_afifo_cell_sync` per bit in `m_gpio_alarm`; `gpio_sfty_pin` quasi-static | RST-AON of the copy; after a reset of either domain a new request waits for the ready flag (DEC-046) | Independent single-bit levels |
| CDC-012 | CLK-AON → CLK-APB | alarm bits (two wires per detector), request acknowledges, compare state, ready flag of the request handshake (level 1 and 2) | `m_vlsit_afifo_cell_sync` per bit; negative wires reset to 1 | RST-APB of the copy | Sticky or handshake levels |
| CDC-013 | CLK-APB, CLK-AON → pads | safe level request of `m_gpio_alarm` | Combinational override in u_pad, as `i_safe_req` | none | Direct from flops; sticky (EXC-004) |
| CDC-014 | combinational pads → CLK-APB | difference of the pad monitor | `m_vlsit_afifo_cell_sync` per watched pin, then a filter of 4 cycles | RST-APB of the copy | A glitch of the unregistered compare is filtered |
| CDC-015 | asynchronous reset → CLK-AON | clear ready flag of the lockstep copy (both flops), which falls without a clock (level 1 and 2) | `m_vlsit_afifo_cell_sync` per bit in `m_gpio_dcls`; the main side has one flop more than the synchronizer, then a filter of 4 cycles (DEC-047) | RST-AON of the copy | Single-bit level; the difference without a fault lasts at most 2 cycles |
| CDC-016 | pad → CLK-APB | `i_pad_in` direct readback with `gpio_sync_en.sync` = 0 (all levels) | One register without a synchronizer: in `m_gpio_ctrl` at level 0, in `m_gpio_pad` at level 1 and 2 | RST-APB | Allowed only for pins synchronous to CLK-APB (REQ-FUNC-004, AOU-09) |
| FT-001 | peripheral → pad (feedthrough) | `i_altK_out`, `i_altK_oe` to `o_pad_*`; `i_pad_in` to `o_altK_in` | Combinational mux, selection from a CLK-APB register (static while the peripheral runs) | none | Constrained by the SoC as a feedthrough (EXC-005); the selection is a quasi-static crossing |

RDC: `i_safe_req` comes from the SoC fault logic, which may be in another reset domain; it acts on the pads only through `gpio_safe_en`, which is 0 while RST-APB is asserted, and its synchronized copy is reset by RST-APB. The two resets are independent. An AON reset alone clears the AON valid flag at once. The levels are cleared `PARA_SYNC_STAGES` AON edges later by their own reset (`u_rst_lvl`), when CLK-APB has at least one more cycle to see the flag at 0, so the cleared levels create no pin edge and no wake edge (REQ-RESET-002, DEC-031). This path from the reset to the levels is synchronous to CLK-AON at both edges. An APB reset alone restarts the APB side, which waits for the synchronized valid flag before detecting events. A reset of one domain alone during a wake clear returns only one of the two handshake toggles to 0, so their comparison does not show whether a request is still on its way. The clear ready flag in CLK-AON covers this time: `u_rst_sync_hs` clears it asynchronously on a reset of either domain and releases it synchronously to CLK-AON, the flag returns 4 AON cycles after that release, and the APB side accepts no clear until it sees the flag through a synchronizer (DEC-029). An APB reset during a clear may start one more pass of the handshake with the mask 0, which clears nothing. The reset may change the mask at any time, also next to an edge of CLK-AON; the synchronizers of the mask bits take this change (DEC-030). A clear that an APB reset interrupts may then act on some of its pins only, but never on another pin.

### 7.3 Reset domains and sequencing

| Reset ID | Port | Polarity / assertion | Sync or async | Scope | Deassertion | Reset value |
|---|---|---|---|---|---|---|
| RST-APB | i_rst_n_apb | Active low | Async assertion, release synchronized by `m_vlsit_rst_sync` | CSR, u_ctrl, u_cap, handshakes | Any time; first APB access 4 cycles after release | Workbook values; section 10 for design state |
| RST-AON | i_rst_n_aon | Active low | Async assertion, release synchronized by `m_vlsit_rst_sync` | u_aon | Any time | Filter and debounce state 0, valid flag 0, wake status 0 |
| RST-APB copy, RST-AON copy | i_rst_n_apb, i_rst_n_aon | Active low | Async assertion, release synchronized by a second `m_vlsit_rst_sync` (level 1 and 2) | Copies, `m_gpio_dcls`, `m_gpio_mon`, `m_gpio_alarm` | The copy starts exactly 2 cycles after the main logic, whichever of the two synchronizers is released first; the compare starts 8 cycles after the release | Alarm bits: no alarm |

`i_dft_scan_mode` = 1 routes the reset inputs around the synchronizers (REF-003 RST-04). After the release of `i_rst_n_aon` the levels hold the pad values after 3 x `PARA_SYNC_STAGES` + 3 AON cycles and the AON valid flag rises 2 cycles later (11 AON cycles with 2 stages, 14 with 3); pin events are detected `PARA_SYNC_STAGES` + 2 APB cycles after that (REQ-RESET-002, DEC-031, WF-018). Until the levels are initialized, a pin with debounce on follows the filtered level without the debounce time.

### 7.4 Power intent (if applicable)

The IP has no internal power switch. The SoC may place `m_gpio_aon` and `m_gpio_rst_lvl` in an always-on power domain and the rest in a switchable domain; the boundary signals are then `w_lvl_aon` and the wake status (AON to APB, need isolation to 0) and the CDC-004/CDC-005 signals (APB to AON, need isolation to their reset value). UPF ownership: SoC (DEP-004).

## 8. Parameters and elaboration configurations

| Parameter | Purpose | Default | Legal values / range | Dependencies / invalid combinations | Effect |
|---|---|---|---|---|---|
| PARA_PIN_NUM | Number of pins | 8 | 1 to 32 | none | Width of pad, interrupt and event ports; counter bank size |
| PARA_CNT_EN | Edge counters present | 1 | 0, 1 | none | FEAT-008 |
| PARA_DBNC_EN | Debounce present | 1 | 0, 1 | none | FEAT-009 |
| PARA_WAKE_EN | AON wake-up present | 1 | 0, 1 | none | FEAT-010 |
| PARA_EVT_EN | Event outputs present | 1 | 0, 1 | none | FEAT-011 |
| PARA_PM_NUM | Pattern-match units | 2 | 0 to 2 | none | FEAT-012 |
| PARA_CAP_EN | Capture present | 1 | 0, 1 | needs PARA_CAP_LSB + PARA_CAP_W <= PARA_PIN_NUM | FEAT-013 |
| PARA_CAP_W | Capture word width | 8 | 8, 16 | as above | FIFO width |
| PARA_CAP_DEPTH | Capture FIFO depth | 4 | 2, 4, 8, 16 | power of two | FIFO depth |
| PARA_CAP_LSB | Lowest capture pin | 0 | 0 to PARA_PIN_NUM - PARA_CAP_W | as above | Data pin selection |
| PARA_DOUT_EN | Output DMA present | 1 | 0, 1 | none | FEAT-014 |
| PARA_PDMA_NUM | Pin DMA channels | 2 | 0 to 2 | none | FEAT-015 |
| PARA_LOCK_EN | Configuration lock present | 1 | 0, 1 | none | FEAT-016 |
| PARA_ALT_NUM | Alternate functions per pin | 2 | 0 to 2 | none | FEAT-017 |
| PARA_OE_BOOT | Boot output enable, bit i for pin i | 0 | 32-bit vector | bits at and above PARA_PIN_NUM ignored | FEAT-018 |
| PARA_OUT_BOOT | Boot output data | 0 | 32-bit vector | as above | FEAT-018 |
| PARA_OD_BOOT | Boot open-drain select | 0 | 32-bit vector | as above | FEAT-018 |
| PARA_ALT_BOOT_LO | Boot pad function of pins 0 to 15, 2 bits per pin as `gpio_alt_sel0` | 0 | 32-bit vector | values above PARA_ALT_NUM behave as GPIO | FEAT-018 |
| PARA_ALT_BOOT_HI | Boot pad function of pins 16 to 31, as `gpio_alt_sel1` | 0 | 32-bit vector | as above | FEAT-018 |
| PARA_IRQ_PINS | Pins with interrupt logic | 0xFFFFFFFF | 32-bit vector | bits at and above PARA_PIN_NUM ignored | FEAT-019 |
| PARA_DBNC_PINS | Pins with debounce logic | 0xFFFFFFFF | 32-bit vector | as above; no effect when PARA_DBNC_EN = 0 | FEAT-019 |
| PARA_CNT_PINS | Pins with edge-counter logic | 0xFFFFFFFF | 32-bit vector | as above; no effect when PARA_CNT_EN = 0 | FEAT-019 |
| PARA_SAFE_EN | Safe state present | 1 | 0, 1 | none | FEAT-020 |
| PARA_OCHK_EN | Output loopback check present | 1 | 0, 1 | none | FEAT-021 |
| PARA_APB_PAR_EN | APB5 interface parity present | 1 | 0, 1 | none | FEAT-022 |
| PARA_CFG_CHK_EN | Configuration integrity check present | 1 | 0, 1 | none | FEAT-023 |
| PARA_SYNC_STAGES | Flops per synchronizer | 2 | 2, 3 | none | FEAT-024; selects the cell type SYNC2 or SYNC3 of `m_vlsit_afifo_cell_sync` |
| PARA_ASIL_TARGET | Safety level | 0 | 0 = none, 1 = ASIL B set, 2 = ASIL D set | 1 and 2 build FEAT-016, FEAT-020, FEAT-021, FEAT-022 and FEAT-023 whatever their parameters say | FEAT-025 |

Derived local parameters: `LPARA_CAP_PTR_W` = log2(`PARA_CAP_DEPTH`), `LPARA_CAP_CNT_W` = `LPARA_CAP_PTR_W` + 1. In RTL every parameter is `parameter logic [31:0] PARA_*` with the three comment lines of REF-003 PAR-02. The CSR parameter `PARA_GPIO_ECNT_COUNT` of the counter bank is driven by `PARA_PIN_NUM`. Derived pin sets: `LPARA_IRQ_PINS` = `PARA_IRQ_PINS` AND the mask of `PARA_PIN_NUM` pins, and likewise `LPARA_DBNC_PINS` and `LPARA_CNT_PINS`; they drive `gpio_hwcfg_irq`, `gpio_hwcfg_dbnc` and `gpio_hwcfg_cnt` through tie cells. A disabled option keeps its ports (6.2); the counter registers of pins outside `LPARA_CNT_PINS` remain as CSR flops (DEC-001) but have no incrementer.

| Configuration | Parameter overrides | Features/interfaces | Expected hierarchy | Elaboration/lint/synthesis target |
|---|---|---|---|---|
| CFG-FULL | defaults | all | all modules, 4 `m_gpio_hs` | lint, synthesis, full regression |
| CFG-BASE | CNT/DBNC/WAKE/EVT/CAP/DOUT/LOCK/SAFE/OCHK/APB_PAR/CFG_CHK_EN = 0, PM_NUM = 0, PDMA_NUM = 0, ALT_NUM = 0 | common | no u_cap, no `m_gpio_hs`; u_pad passes the GPIO pad values | lint, synthesis, common tests |
| CFG-MCU32 | PIN_NUM = 32, CAP_EN = 0, DOUT_EN = 0, PDMA_NUM = 0, SAFE/OCHK/APB_PAR/CFG_CHK_EN = 0 | input options, alternate functions | no u_cap | lint, synthesis, input tests |
| CFG-CAM16 | PIN_NUM = 24, CAP_W = 16, CAP_LSB = 8, CAP_DEPTH = 8, CNT/DBNC/WAKE/EVT/DOUT/LOCK/SAFE/OCHK/APB_PAR/CFG_CHK_EN = 0, PM_NUM = 0, ALT_NUM = 0 | capture, pin DMA | u_cap, 3 `m_gpio_hs` | capture tests |
| CFG-MIN1 | PIN_NUM = 1, as CFG-BASE | common | as CFG-BASE | elaboration, smoke test |
| CFG-SAFE16 | PIN_NUM = 16, CAP_EN = 0, DOUT_EN = 0, PDMA_NUM = 0, IRQ_PINS = 0x00FF, DBNC_PINS = 0x00FF, CNT_PINS = 0x000F, OE_BOOT = 0xC000, OUT_BOOT = 0xC000, OD_BOOT = 0x4000, ALT_BOOT_LO = 0x00000005, SYNC_STAGES = 3 | safety, boot, capability masks | no u_cap, no `m_gpio_hs` | safety tests |
| CFG-ASILB | ASIL_TARGET = 1 | all, safety level 1 | second u_core, u_aon and u_rst_lvl, u_dcls_core, u_dcls_aon, u_mon, u_alarm | lint, synthesis, full regression |
| CFG-ASILD | ASIL_TARGET = 2 | all, safety level 2 | as CFG-ASILB plus the second u_bus | lint, synthesis, full regression |
| CFG-ASILD32 | ASIL_TARGET = 2, PIN_NUM = 32, SYNC_STAGES = 3, LOCK/SAFE/OCHK/APB_PAR/CFG_CHK_EN = 0 | all, safety level 2 | as CFG-ASILD | lint, synthesis, area reference |
| CFG-ASILB1 | as CFG-MIN1 with ASIL_TARGET = 1 | common, forced options | as CFG-ASILB without u_cap | elaboration, safety tests |

Illegal configurations (any value outside the ranges, `PARA_SYNC_STAGES` other than 2 or 3, `PARA_ASIL_TARGET` above 2, or `PARA_CAP_EN` = 1 with `PARA_CAP_LSB` + `PARA_CAP_W` > `PARA_PIN_NUM`) stop elaboration of the verification wrapper and fail lint (REQ-PARAM-003).

## 9. Data representation and arithmetic

| Quantity | Width | Encoding / range | Extension / truncation | Overflow / invalid behavior |
|---|---|---|---|---|
| Pin vector | N in the design, 32 in registers | bit i = pin i | Register bits at and above N ignored or read 0 | none |
| Edge count | 32 | unsigned | none | wraps from 0xFFFFFFFF to 0 (modulo 2^32 by the natural carry-out drop of a 32-bit incrementer) |
| Debounce prescaler | 20 | unsigned, tick = presc + 1 cycles | none | down-counter reloads at 0; no wrap issue |
| Debounce length | 4 | 0 treated as 1 | none | counter saturates at len |
| Capture word | PARA_CAP_W | pins PARA_CAP_LSB + j at bit j | zero-extended to 16 bits in `gpio_cap_data` | none |
| Capture FIFO pointers | LPARA_CAP_PTR_W | binary | wrap by dropping the carry of a power-of-two pointer | count in LPARA_CAP_CNT_W bits, 0 to PARA_CAP_DEPTH |
| Pin index of pin DMA | 5 | 0 to 31 | index not below N selects a constant 0 level, so no trigger | none |
| Pad function select | 2 per pin | 0 GPIO, 1 alternate function 0, 2 alternate function 1, 3 reserved (GPIO) | values of absent functions behave as GPIO | none |
| Loopback mismatch count | 4 per pin | 0 to `gpio_ochk_cfg.len` | len 0 treated as 1 | saturates; restarts on a change of the driven value |
| APB check bit | 1 per byte or group | odd parity: the check bit makes the number of ones of the group and the check bit odd | none | even parity is an error |
| Stored configuration parity | 1 per protected register | XOR of the 32 register bits | none | none |

## 10. Detailed functional behavior

### 10.1 Modes and state transitions

The design has two FSM types: FSM hs (module `m_gpio_hs`, four instances: capture, output DMA, pin DMA 0 and 1) and FSM lock (function block of `m_gpio_ctrl`). Counters and filters are not FSMs.

#### FSM hs

Purpose, owning block, clock and reset: 4-phase DMA requester in `m_gpio_hs`; CLK-APB, RST-APB. Input `i_pend` means work is pending; `i_ack` is the DMA acknowledge; output `o_req` is the request; `o_done` is a one-cycle pulse when the acknowledge is first seen high.

<!-- FSM-DIAGRAM:hs -->
![FSM hs: 4-phase DMA request handshake of m_gpio_hs](figures/gpio_fsm_hs.svg)

```json
{
  "page_name": "FSM_HS",
  "out_name": "gpio_fsm_hs.drawio",
  "function": "hs",
  "initial": "ENUM_ST_HS_IDLE",
  "state_pattern": "^ENUM_ST_HS_[A-Z0-9_]+$",
  "reset": {
    "signal": "i_rst_n_apb",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_HS_IDLE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_HS_REQ",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_HS_WAIT_LOW",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_HS_IDLE",
      "dst": "ENUM_ST_HS_REQ",
      "label": "work pending",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HS_REQ",
      "dst": "ENUM_ST_HS_WAIT_LOW",
      "label": "ack high",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_HS_REQ",
      "dst": "ENUM_ST_HS_IDLE",
      "label": "disabled",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HS_WAIT_LOW",
      "dst": "ENUM_ST_HS_IDLE",
      "label": "ack low or disabled",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HS_IDLE",
      "dst": "ENUM_ST_HS_IDLE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HS_REQ",
      "dst": "ENUM_ST_HS_REQ",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HS_WAIT_LOW",
      "dst": "ENUM_ST_HS_WAIT_LOW",
      "label": "",
      "route_type": "curved"
    }
  ],
  "condition_aliases": [
    {
      "label": "work pending",
      "expression": "i_en & i_pend & !i_ack"
    },
    {
      "label": "ack high",
      "expression": "i_en & i_ack"
    },
    {
      "label": "disabled",
      "expression": "!i_en"
    },
    {
      "label": "ack low or disabled",
      "expression": "!i_ack | !i_en"
    }
  ],
  "layout": {
    "margin": 40
  }
}
```

*Figure 10-1. FSM hs: 4-phase DMA request handshake of m_gpio_hs. Source: `figures/gpio_fsm_hs.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:hs -->

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_HS_IDLE | Reset; acknowledge returned low | Wait for pending work | Hold while `i_pend` = 0 or `i_ack` = 1 | `o_req` = 0 |
| ENUM_ST_HS_REQ | Pending work with acknowledge low | Request a DMA transfer | Hold while `i_ack` = 0 | `o_req` = 1 |
| ENUM_ST_HS_WAIT_LOW | Acknowledge seen high | Wait for the acknowledge to return low | Hold while `i_ack` = 1 | `o_req` = 0; `o_done` = 1 in the entry cycle |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_HS_IDLE | ENUM_ST_HS_REQ | work pending | `i_pend` = 1 AND `i_ack` = 0 AND `i_en` = 1 |
| ENUM_ST_HS_REQ | ENUM_ST_HS_WAIT_LOW | acknowledge high | `i_ack` = 1 |
| ENUM_ST_HS_WAIT_LOW | ENUM_ST_HS_IDLE | acknowledge low | `i_ack` = 0 |
| any | ENUM_ST_HS_IDLE | feature disabled | `i_en` = 0 (highest priority, flushes the request) |

#### FSM lock

Purpose, owning block, clock and reset: key sequence of the configuration lock in `m_gpio_ctrl`; CLK-APB, RST-APB; present when `PARA_LOCK_EN` = 1.

<!-- FSM-DIAGRAM:lock -->
![FSM lock: key sequence of the configuration lock in m_gpio_ctrl](figures/gpio_fsm_lock.svg)

```json
{
  "page_name": "FSM_LOCK",
  "out_name": "gpio_fsm_lock.drawio",
  "function": "lock",
  "initial": "ENUM_ST_LOCK_IDLE",
  "state_pattern": "^ENUM_ST_LOCK_[A-Z0-9_]+$",
  "reset": {
    "signal": "i_rst_n_apb",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_LOCK_IDLE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_LOCK_ARMED",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_LOCK_IDLE",
      "dst": "ENUM_ST_LOCK_ARMED",
      "label": "key written",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_LOCK_ARMED",
      "dst": "ENUM_ST_LOCK_IDLE",
      "label": "other access",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_LOCK_IDLE",
      "dst": "ENUM_ST_LOCK_IDLE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_LOCK_ARMED",
      "dst": "ENUM_ST_LOCK_ARMED",
      "label": "",
      "route_type": "curved"
    }
  ],
  "condition_aliases": [
    {
      "label": "key written",
      "expression": "w_wr_evt & (w_wr_addr == 0x0F0) & (gpio_lock_key.key == 0xC0DE5AFE)"
    },
    {
      "label": "other access",
      "expression": "(w_wr_evt | w_rd_evt) & ~key written"
    }
  ],
  "layout": {
    "margin": 40
  }
}
```

*Figure 10-2. FSM lock: key sequence of the configuration lock in m_gpio_ctrl. Source: `figures/gpio_fsm_lock.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:lock -->

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_LOCK_IDLE | Reset; any access after arming except a valid key write | Lock not armed | Hold until the key is written | Write of `gpio_lock_set` sets `gpio_sraw.lck_viol` |
| ENUM_ST_LOCK_ARMED | Key 0xC0DE5AFE written to `gpio_lock_key` | Accept one `gpio_lock_set` write | Hold while no APB access; a further valid key write also holds the state (DEC-027) | Write of `gpio_lock_set` ORs its pins into the lock state |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_LOCK_IDLE | ENUM_ST_LOCK_ARMED | key written | write event to `gpio_lock_key` with `gpio_lock_key.key` = 0xC0DE5AFE |
| ENUM_ST_LOCK_ARMED | ENUM_ST_LOCK_IDLE | other access | any read or write event of the CSR except a write of 0xC0DE5AFE to `gpio_lock_key`, which keeps ENUM_ST_LOCK_ARMED (DEC-027); when it is a write of `gpio_lock_set`, the lock state is updated in the same cycle |

### 10.2 Operations

| Operation ID | Inputs / preconditions | Processing semantics | Result / completion | Latency / ordering |
|---|---|---|---|---|
| OP-001 Pin drive | `gpio_oe`, `gpio_out`, `gpio_od`; pin in GPIO mode and not in the safe state | push-pull: `o_pad_oe[i]` = oe[i], `o_pad_out[i]` = out[i]; open-drain: `o_pad_oe[i]` = oe[i] AND NOT out[i], `o_pad_out[i]` = 0 | Pad level | Registered: 1 cycle after the register update |
| OP-002 Atomic and masked output write | write event of `gpio_out_set`, `_clr`, `_tgl` or `gpio_dout_data` | new out = out OR set; out AND NOT clr; out XOR tgl; (out AND NOT mask) OR (data AND mask) | `gpio_out` loaded through `i_hw_we_gpio_out_out` | 1 cycle after the write event |
| OP-003 Readback | `i_pad_in`, `gpio_sync_en` | sync or direct sample | `gpio_in` | 3 or 1 APB cycles |
| OP-004 Event detection | `w_lvl_apb` (AON-filtered, synchronized), valid flag, trigger type | rise = lvl AND NOT lvl_d; fall = NOT lvl AND lvl_d; level = lvl XOR pol | per-pin event vector `w_evt` | 4 AON + 4 APB cycles from the pad |
| OP-005 Pin interrupt | `w_evt`, `gpio_det_en`, `gpio_irq_inj` rising edge | set raw; sts = raw AND en; `o_int_pin` registered | `gpio_irq_raw`, `o_int_pin`, `o_int_gpio` | +1 cycle for `o_int_pin` |
| OP-006 Edge count | edge per `gpio_cnt_fall`/`_both`, `gpio_cnt_en` | cnt + 1 loaded into `gpio_ecnt_i` | count | same cycle as the raw set of the same edge |
| OP-007 Debounce | filtered AON level, `gpio_dbnc_*` | per-pin stable counter counts ticks while sample equals candidate; accept at len | debounced level | len x (presc + 1) AON cycles |
| OP-008 Wake-up | debounced AON level, wake settings | edge sets sticky AON status; `o_int_wake` = OR of status | `o_int_wake`, `gpio_wake_sts` | 1 AON cycle after the filtered edge |
| OP-009 Event output | selected edge, or the first cycle of an active level trigger; `gpio_evt_en` | one pulse per edge or level activation | `o_evt_pin` | 1 cycle after detection |
| OP-010 Pattern match | `w_lvl_apb`, `gpio_pm_*` | AND: all masked bits equal val; OR: any masked bit equals val | `gpio_pm_sts`, `gpio_sraw.pmK` on false-to-true | 1 cycle |
| OP-011 Capture | strobe edge, `gpio_cap_ctrl` | sync, edge detect, delay 1 + dly, FIFO write of `gpio_in` bits | FIFO word, request | 3 + 1 + dly cycles from the strobe edge |
| OP-012 Output DMA | `gpio_dout_ctrl`, `i_dout_trig` | pending in free mode or after a trigger; FSM hs | `o_dma_out_req`; data applied by OP-002 | request 1 cycle after pending |
| OP-013 Pin DMA | edge of selected pin, `gpio_pdma_ctrl_K` | pending set on edge; FSM hs; miss if pending | `o_dma_pin_req[k]` | 2 cycles after detection (pending flag, then the request flop of FSM hs); miss flag 1 cycle after detection |
| OP-014 Lock | FSM lock, write events of `gpio_oe`, `gpio_od`, `gpio_alt_sel0`, `gpio_alt_sel1`, `gpio_safe_en`, `gpio_safe_oe`, `gpio_safe_val` | locked bits reloaded from the lock copy; violation flag | `gpio_lock_sts`, `gpio_sraw.lck_viol` | reload 1 cycle after the write |
| OP-015 Pad source selection | registered copy of `gpio_alt_sel0`/`gpio_alt_sel1` | per pin: GPIO pad flops, alternate function 0 or 1 | `o_pad_out`, `o_pad_oe` | selection: 1 cycle after the register update; alternate signals: combinational |
| OP-016 Alternate input | selection, `gpio_alt_idle` | `o_altK_in[i]` = selected ? `i_pad_in[i]` : idle[i] | `o_alt0_in`, `o_alt1_in` | combinational |
| OP-017 Boot state | APB reset | GPIO pad flops and the selection copy reset to the boot parameters; one hardware load writes the boot values into the CSR fields in the first cycle after reset release | pads during and after reset; CSR fields | fields valid from the second cycle after release |
| OP-018 Safe state | `i_safe_req`, hold flag, `gpio_safe_*` | override = (req OR hold) AND safe_en; `o_pad_oe` = safe_oe, `o_pad_out` = safe_val AND safe_oe; synchronized rising edge sets `gpio_sraw.safe` and, with latch, hold | pads, `gpio_safe_sts` | pads: combinational; status: PARA_SYNC_STAGES + 1 cycles. With a safety level a write of the latch setting or of the release acts 2 cycles later (DEC-045, DEC-048) |
| OP-019 Loopback check | `gpio_ochk_*`, synchronized pad level, driven level | tick every presc + 1 cycles; per pin count of ticks with mismatch, restart on a change of the driven value or enable, report at len | bit of `gpio_ochk_sts`, `gpio_sraw.ochk` | len x (presc + 1) cycles after the last change |
| OP-020 APB parity | APB inputs and check bits | odd-parity check in the setup phase; on error block u_csr and answer with PSLVERR; generate response parity | APB response, `gpio_sraw.par_err`, `gpio_par_sts` | error response in the first access cycle |
| OP-021 Configuration check | protected registers, write events, hardware loads | stored parity reloads during the 3-cycle update window of a register and whenever the check is off; outside the window a parity difference sets the error | `gpio_sraw.cfg_err` | 2 cycles after the flip (registered error pulse, then the raw bit) |
| OP-022 Safety compare | level 1 or 2, domain out of reset for 8 cycles | outputs of the copy compared with the main outputs of 2 cycles before; reset synchronizers, doubled synchronizers and pads compared with a filter of 4 cycles; a watchdog per domain counts the cycles without a running compare | alarm bit of `gpio_sfty_sts`, alarm wires, safe level | lockstep: 2 + 2 cycles after the fault reaches an output; filtered checks: 6 to 9 cycles; compare not running: at most 18 cycles |
| OP-023 Safety key and injection | `gpio_sfty_key` = 0x5AFEC0DE, then one write | the key arms exactly the next access; without the key the write has no effect and `gpio_sfty_pin` returns to its old value after 2 cycles | clear, pin selection or one injected error | CLK-AON detectors: after a request handshake, `gpio_sfty_sts.busy` = 1 meanwhile. `busy` is also 1 after a reset of either domain until the ready flag returns (at most 2 x `PARA_SYNC_STAGES` + 6 AON cycles); requests of CLK-AON detectors written in this time are ignored |

### 10.3 Cycle-level behavior

**Waveform plan (rule R-024).** Confirmed by the user on 2026-12-23: the proposed list of 18 waveforms plus the corner cases WF-019 to WF-022. WF-023 to WF-028 (FEAT-017 to FEAT-023) and the extra corner cases WF-029 and WF-030 were confirmed by the user on 2026-12-23 (answer: the proposed list plus extra corner cases). Signals named `w_*` and `reg_*` are internal and use the names the RTL shall use.

| Waveform ID | Function / operation | Scenario (success / error / corner) | Signals shown | Figure | Confirmed by user |
|---|---|---|---|---|---|
| WF-001 | APB write and read of a register (IF-001) | success | APB signals, `gpio_oe`, `o_pad_oe` | figures/gpio_wf01_apb_wr_rd.svg | 2026-12-23 |
| WF-002 | APB write with partial strobe and misaligned read (IF-001, ERR-006) | error | APB signals, `o_apb_pslverr` | figures/gpio_wf02_apb_error.svg | 2026-12-23 |
| WF-003 | OP-001, OP-002, OP-003 atomic set and toggle, open-drain, readback | success | APB write, `o_reg_wr_en`, `gpio_out`, pads, `gpio_in` | figures/gpio_wf03_out_atomic.svg | 2026-12-23 |
| WF-004 | OP-004, OP-005 both-edge interrupt and clear | success | `i_pad_in`, `w_lvl_aon`, `w_lvl_apb`, `gpio_irq_raw`, `o_int_pin`, `o_int_gpio` | figures/gpio_wf04_irq_both.svg | 2026-12-23 |
| WF-005 | OP-005 level interrupt set again until the cause is removed; OP-009 one event pulse per activation | corner | `w_lvl_apb`, raw bit, APB clear, `o_evt_pin` | figures/gpio_wf05_irq_level.svg | 2026-12-23 |
| WF-006 | Glitch filter rejecting a 1-cycle AON pulse (REQ-FUNC-005) | error | `i_clk_aon`, `i_pad_in`, synchronizer, `w_lvl_aon` | figures/gpio_wf06_glitch.svg | 2026-12-23 |
| WF-007 | OP-007 debounce of a bouncing key | success | debounce tick, filtered level, stable count, debounced level | figures/gpio_wf07_debounce.svg | 2026-12-23 |
| WF-008 | OP-008 wake-up with `i_clk_apb` stopped and clear handshake | success | clocks, pad, `o_int_wake`, clear toggles, `gpio_wake_sts` | figures/gpio_wf08_wake.svg | 2026-12-23 |
| WF-009 | OP-006 edge count and same-cycle clear | corner | edge, APB clear, `gpio_ecnt_0` | figures/gpio_wf09_edge_cnt.svg | 2026-12-23 |
| WF-010 | OP-009 event output pulse with interrupt masked | success | level, event, `o_evt_pin`, `o_int_pin` | figures/gpio_wf10_event.svg | 2026-12-23 |
| WF-011 | OP-010 pattern match AND unit | success | pins, `gpio_pm_sts`, `gpio_sraw.pm0`, `o_int_sys` | figures/gpio_wf11_pm.svg | 2026-12-23 |
| WF-012 | OP-011 capture of back-to-back strobes with DMA handshake (IF-005) | success | `i_cap_strb`, FIFO count, `gpio_cap_data`, `o_dma_cap_req`, `i_dma_cap_ack` | figures/gpio_wf12_cap_dma.svg | 2026-12-23 |
| WF-013 | OP-011 capture overflow on a full FIFO (ERR-001) | error | write, FIFO count, full, `gpio_sraw.cap_ovf` | figures/gpio_wf13_cap_ovf.svg | 2026-12-23 |
| WF-014 | OP-011 strobe inside the delay pipeline (ERR-002) | error | strobe edge, pipeline busy, `gpio_sraw.cap_err` | figures/gpio_wf14_cap_err.svg | 2026-12-23 |
| WF-015 | OP-012 triggered output DMA with a missed trigger (IF-006, ERR-003) | success and error | `i_dout_trig`, `o_dma_out_req`, DMA write, `i_dma_out_ack`, `gpio_out`, `gpio_sraw.dout_mis` | figures/gpio_wf15_dout.svg | 2026-12-23 |
| WF-016 | OP-013 pin DMA request and missed edge (IF-007, ERR-004) | success and error | pin, `o_dma_pin_req`, `i_dma_pin_ack`, `gpio_sraw.pd0_miss` | figures/gpio_wf16_pin_dma.svg | 2026-12-23 |
| WF-017 | OP-014 lock sequence and a violating write (ERR-005) | success and error | APB writes, FSM lock, `gpio_lock_sts`, `gpio_oe`, `o_pad_oe`, `gpio_sraw.lck_viol` | figures/gpio_wf17_lock.svg | 2026-12-23 |
| WF-018 | Reset release: no event before the valid flag (REQ-RESET-002) | corner | resets, valid flags, levels, `gpio_irq_raw` | figures/gpio_wf18_reset.svg | 2026-12-23 |
| WF-019 | OP-011 capture edges at the minimum spacing 2 + dly | corner | strobe edge, pipeline busy, capture write | figures/gpio_wf19_cap_b2b.svg | 2026-12-23 |
| WF-020 | OP-008 wake clear in the cycle of a new wake edge | corner | clear pulse, wake edges, AON status, `o_int_wake` | figures/gpio_wf20_wake_race.svg | 2026-12-23 |
| WF-021 | OP-005 software clear and hardware set of `gpio_irq_raw` in one cycle | corner | APB clear, events, `gpio_irq_raw` | figures/gpio_wf21_raw_race.svg | 2026-12-23 |
| WF-022 | OP-014 lock key followed by another access (ERR-005) | error | APB accesses, read and write events, FSM lock, `gpio_sraw.lck_viol` | figures/gpio_wf22_lock_disarm.svg | 2026-12-23 |
| WF-023 | OP-015, OP-016 pin hand-over from GPIO to alternate function 0 and back | success | APB write, selection copy, `i_alt0_out`, `o_pad_out`, `i_pad_in`, `o_alt0_in` | figures/gpio_wf23_alt.svg | 2026-12-23 |
| WF-024 | OP-017 boot state through reset release | corner | `i_rst_n_apb`, reset, pads, boot load, `gpio_oe` | figures/gpio_wf24_boot.svg | 2026-12-23 |
| WF-025 | OP-018 safe request with the APB clock stopped, hold and release | success and corner | `i_clk_apb`, `i_safe_req`, synchronized request, `o_pad_oe`, `o_pad_out`, hold, `gpio_sraw.safe` | figures/gpio_wf25_safe.svg | 2026-12-23 |
| WF-026 | OP-019 loopback mismatch detected after len ticks, with restart on a change | error | tick, driven level, pad level, count, `gpio_ochk_sts`, `gpio_sraw.ochk` | figures/gpio_wf26_ochk.svg | 2026-12-23 |
| WF-027 | OP-020 APB write with a write-data parity error, then a read with injection | error | APB signals and check bits, block flag, `o_apb_pslverr`, `gpio_sraw.par_err` | figures/gpio_wf27_apb_par.svg | 2026-12-23 |
| WF-028 | OP-021 configuration check: legal write, then injection | error | write event, update window, stored parity, `gpio_sraw.cfg_err` | figures/gpio_wf28_cfg_chk.svg | 2026-12-23 |
| WF-029 | OP-018 with OP-015: safe request while the pin is on an alternate function | corner | selection copy, `i_alt0_out`, `i_safe_req`, `o_pad_out`, `o_pad_oe` | figures/gpio_wf29_safe_alt.svg | 2026-12-23 |
| WF-030 | OP-014 with OP-015: write of a locked pad selection | corner | APB write, `gpio_alt_sel0.p0`, lock reload, lock-filtered selection, `gpio_sraw.lck_viol` | figures/gpio_wf30_lock_alt.svg | 2026-12-23 |

| Cycle / event | Input condition | State/action | Output condition |
|---|---|---|---|
| AON t0 | pad changes | first synchronizer flop samples | none |
| AON t2 | two equal samples | filtered level updates (`w_lvl_aon`) | none |
| APB t0..t1 | `w_lvl_aon` changed | two-flop synchronizer | none |
| APB t2 | synchronized level differs from its delayed copy | `w_evt` computed | none |
| APB t3 | event, det = 1 | `gpio_irq_raw` set (hardware load) | `gpio_irq_sts` |
| APB t4 | raw AND en | `o_int_pin` flop set | `o_int_pin`, `o_int_gpio` high |
| APB write s | SETUP cycle (`i_apb_psel` = 1, `i_apb_penable` = 0) | u_csr samples address, data and strobes | none |
| APB write s + 1 | first ACCESS cycle, `o_apb_pready` = 0 | `o_reg_wr_en` = 1; the field flop loads at the end of the cycle | none |
| APB write s + 2 | `o_apb_pready` = 1 | field holds the new value; a `w1c` bit is cleared; a write to a `wo` register takes effect at the end of the cycle | CSR field outputs |
| APB write s + 3 | cycle after the transfer | pad flops, selection copy; `gpio_out` after an atomic or masked write; FSM lock state; lock restore | `o_pad_oe`, `o_pad_out` after a direct write |
| APB write s + 4 | second cycle after the transfer | pad flops after an atomic or masked write | `o_pad_out` |

#### Waveform figures

![WF-001 APB write and read of gpio_oe](figures/gpio_wf01_apb_wr_rd.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p........"},["APB",{"name":"i_apb_psel","wave":"01..01..0"},{"name":"i_apb_penable","wave":"0.1.0.1.0"},{"name":"i_apb_pwrite","wave":"x1..x0..x"},{"name":"i_apb_paddr","wave":"x=..x=..x","data":["0x010","0x010"]},{"name":"i_apb_pwdata","wave":"x=..x....","data":["0x0F"]},{"name":"o_apb_pready","wave":"0..10..10"},{"name":"o_apb_prdata","wave":"0......=0","data":["0x0F"]},{"name":"o_apb_pslverr","wave":"0........"}],["Design",{"name":"gpio_oe.oe","wave":"=..=.....","data":["0x00","0x0F"]},{"name":"o_pad_oe[3:0]","wave":"=...=....","data":["0x0","0xF"]}]],"head":{"text":"WF-001 APB write and read of gpio_oe"},"foot":{"text":"One wait state per transfer; the field shows the new value in the PREADY cycle, o_pad_oe one cycle later"},"config":{"hscale":2}}
```

*Figure 10-3. WF-001 APB write and read of gpio_oe (source: `figures/gpio_wf01_apb_wr_rd.json`).*

![WF-002 APB partial strobe and misaligned address](figures/gpio_wf02_apb_error.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p........"},{"name":"i_ctrl_slverr_en","wave":"1........"},["APB",{"name":"i_apb_psel","wave":"01..01..0"},{"name":"i_apb_penable","wave":"0.1.0.1.0"},{"name":"i_apb_pwrite","wave":"x1..x0..x"},{"name":"i_apb_paddr","wave":"x=..x=..x","data":["0x014","0x012"]},{"name":"i_apb_pwdata","wave":"x=..x....","data":["0x0F"]},{"name":"o_apb_pready","wave":"0..10..10"},{"name":"o_apb_pslverr","wave":"0..10..10"},{"name":"i_apb_pstrb","wave":"x=..x....","data":["0011"]}],["Design",{"name":"gpio_out.out","wave":"=........","data":["0x00"]}]],"head":{"text":"WF-002 APB partial strobe and misaligned address"},"foot":{"text":"i_ctrl_slverr_en = 1: PSLVERR in the PREADY cycle and no register change"},"config":{"hscale":2}}
```

*Figure 10-4. WF-002 APB partial strobe and misaligned address (source: `figures/gpio_wf02_apb_error.json`).*

![WF-003 Atomic set and toggle, open-drain pin 0, readback](figures/gpio_wf03_out_atomic.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p............."},["APB",{"name":"i_apb_psel","wave":"01..01..0....."},{"name":"i_apb_penable","wave":"0.1.0.1.0....."},{"name":"i_apb_pwrite","wave":"x1..x1..x....."},{"name":"i_apb_paddr","wave":"x=..x=..x.....","data":["set","tgl"]},{"name":"i_apb_pwdata","wave":"x=..x=..x.....","data":["0x05","0x03"]},{"name":"o_apb_pready","wave":"0..10..10....."}],["CSR",{"name":"o_reg_wr_en","wave":"0.10..10......"},{"name":"gpio_out.out","wave":"=...=...=.....","data":["0x00","0x05","0x06"]}],["Pads",{"name":"o_pad_out[3:0]","wave":"=....=...=....","data":["0x0","0x4","0x6"]},{"name":"o_pad_oe[3:0]","wave":"=....=...=....","data":["0xF","0xE","0xF"]},{"name":"i_pad_in[3:0]","wave":"=....=...=....","data":["0x0","0x5","0x6"]},{"name":"gpio_in.in","wave":"=.......=...=.","data":["0x00","0x05","0x06"]}]],"head":{"text":"WF-003 Atomic set and toggle, open-drain pin 0, readback"},"foot":{"text":"gpio_oe = 0x0F, gpio_od = 0x01, pull-up on pin 0; set 0x05 then toggle 0x03; gpio_in with synchronizer"},"config":{"hscale":2}}
```

*Figure 10-5. WF-003 Atomic set and toggle, open-drain pin 0, readback (source: `figures/gpio_wf03_out_atomic.json`).*

![WF-004 Both-edge interrupt of pin 0 and its clear](figures/gpio_wf04_irq_both.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..................."},{"name":"i_clk_aon","wave":"p..................."},{"name":"i_pad_in[0]","wave":"0.1.......0........."},{"name":"w_lvl_aon[0]","wave":"0.....1.......0....."},{"name":"w_lvl_apb[0]","wave":"0.......1.......0..."},{"name":"w_evt[0]","wave":"0.......10......10.."},["APB",{"name":"i_apb_psel","wave":"0.........1..0......"},{"name":"i_apb_penable","wave":"0..........1.0......"},{"name":"i_apb_pwrite","wave":"x.........1..x......"},{"name":"i_apb_paddr","wave":"x.........=..x......","data":["0x040"]},{"name":"i_apb_pwdata","wave":"x.........=..x......","data":["0x01"]},{"name":"o_apb_pready","wave":"0...........10......"}],["Interrupt",{"name":"gpio_irq_raw.p0","wave":"0........1..0....1.."},{"name":"o_int_pin[0]","wave":"0.........1..0....1."},{"name":"o_int_gpio","wave":"0.........1..0....1."}]],"head":{"text":"WF-004 Both-edge interrupt of pin 0 and its clear"},"foot":{"text":"gpio_int_both[0] = 1, gpio_det_en[0] = 1, gpio_irq_en[0] = 1; clocks drawn at the same rate"},"config":{"hscale":1}}
```

*Figure 10-6. WF-004 Both-edge interrupt of pin 0 and its clear (source: `figures/gpio_wf04_irq_both.json`).*

![WF-005 Low-level interrupt set again until the cause is removed](figures/gpio_wf05_irq_level.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..................."},{"name":"w_lvl_apb[0]","wave":"1.0.........1......."},{"name":"w_evt[0]","wave":"0.1.........0......."},["APB",{"name":"i_apb_psel","wave":"0...1..0......1..0.."},{"name":"i_apb_penable","wave":"0....1.0.......1.0.."},{"name":"i_apb_pwrite","wave":"x...1..x......1..x.."},{"name":"i_apb_paddr","wave":"x...=..x......=..x..","data":["0x040","0x040"]},{"name":"i_apb_pwdata","wave":"x...=..x......=..x..","data":["0x01","0x01"]},{"name":"o_apb_pready","wave":"0.....10........10.."}],["Interrupt",{"name":"gpio_irq_raw.p0","wave":"0..1............0..."},{"name":"o_int_pin[0]","wave":"0...1............0.."},{"name":"o_evt_pin[0]","wave":"0..10..............."}]],"head":{"text":"WF-005 Low-level interrupt set again until the cause is removed"},"foot":{"text":"gpio_int_lvl[0] = 1, gpio_int_pol[0] = 1: the first clear is overridden while the level is active; gpio_evt_en[0] = 1: one event pulse"},"config":{"hscale":1}}
```

*Figure 10-7. WF-005 Low-level interrupt set again until the cause is removed (source: `figures/gpio_wf05_irq_level.json`).*

![WF-006 Glitch filter rejects a one-cycle pulse](figures/gpio_wf06_glitch.svg)

```wavedrom
{"signal":[{"name":"i_clk_aon","wave":"p.........."},{"name":"i_pad_in[0]","wave":"0.10.1....."},{"name":"w_pad_sync[0]","wave":"0...10.1..."},{"name":"w_pad_sync_d[0]","wave":"0....10.1.."},{"name":"w_lvl_aon[0]","wave":"0........1."}],"head":{"text":"WF-006 Glitch filter rejects a one-cycle pulse"},"foot":{"text":"Only a level seen on two consecutive synchronized AON samples reaches w_lvl_aon"},"config":{"hscale":2}}
```

*Figure 10-8. WF-006 Glitch filter rejects a one-cycle pulse (source: `figures/gpio_wf06_glitch.json`).*

![WF-007 Debounce of a bouncing key](figures/gpio_wf07_debounce.svg)

```wavedrom
{"signal":[{"name":"i_clk_aon","wave":"p..............."},{"name":"w_dbnc_tick","wave":"0101010101010101"},{"name":"w_lvl_flt[0]","wave":"0.1.0.1........."},{"name":"reg_dbnc_cnt_0","wave":"=...==..=.=.=...","data":["0","1","0","1","2","0"]},{"name":"w_lvl_dbnc[0]","wave":"0...........1..."}],"head":{"text":"WF-007 Debounce of a bouncing key"},"foot":{"text":"presc = 0x00001 (tick every 2 AON cycles), len = 0x3; the count restarts on every change"},"config":{"hscale":1}}
```

*Figure 10-9. WF-007 Debounce of a bouncing key (source: `figures/gpio_wf07_debounce.json`).*

![WF-008 Wake-up with i_clk_apb stopped, then status clear](figures/gpio_wf08_wake.svg)

```wavedrom
{"signal":[{"name":"i_clk_aon","wave":"p...................."},{"name":"i_clk_apb","wave":"l.......p............"},{"name":"i_pad_in[0]","wave":"0.1.................."},{"name":"w_lvl_aon[0]","wave":"0....1..............."},["AON",{"name":"reg_wake_sts[0]","wave":"0.....1...........0.."},{"name":"o_int_wake","wave":"0.....1...........0.."},{"name":"reg_ack_tgl","wave":"0.................1.."}],["APB",{"name":"gpio_wake_sts.pin[0]","wave":"0........1..........0"},{"name":"i_apb_psel (wake_clr)","wave":"0..........1..0......"},{"name":"o_apb_pready","wave":"0............10......"},{"name":"reg_req_tgl","wave":"0.............1......"}]],"head":{"text":"WF-008 Wake-up with i_clk_apb stopped, then status clear"},"foot":{"text":"Drawn with equal, aligned clock periods; status and acknowledge toggle change at the same AON edge"},"config":{"hscale":1}}
```

*Figure 10-10. WF-008 Wake-up with i_clk_apb stopped, then status clear (source: `figures/gpio_wf08_wake.json`).*

![WF-009 Edge counter with a clear in the cycle of an increment](figures/gpio_wf09_edge_cnt.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..........."},{"name":"w_evt_cnt[0]","wave":"0.101010...."},["APB",{"name":"i_apb_psel","wave":"0....1.....0"},{"name":"i_apb_penable","wave":"0.....1.01.0"},{"name":"i_apb_pwrite","wave":"x....1.....x"},{"name":"i_apb_paddr","wave":"x....=.....x","data":["0x200"]},{"name":"i_apb_pwdata","wave":"x....=.....x","data":["0xFFFFFFFF"]},{"name":"o_apb_pready","wave":"0......10.10"}],{"name":"gpio_ecnt_0.cnt","wave":"=..=.=.=..=.","data":["5","6","7","8","0"]}],"head":{"text":"WF-009 Edge counter with a clear in the cycle of an increment"},"foot":{"text":"Clear and increment in cycle 6: increment wins (8). Clear in cycle 9 without an edge: 0"},"config":{"hscale":2}}
```

*Figure 10-11. WF-009 Edge counter with a clear in the cycle of an increment (source: `figures/gpio_wf09_edge_cnt.json`).*

![WF-010 Event output pulses while the interrupt is masked](figures/gpio_wf10_event.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p........"},{"name":"w_lvl_apb[0]","wave":"0.1...0.."},{"name":"w_evt[0]","wave":"0.10..10."},{"name":"o_evt_pin[0]","wave":"0..10..10"},{"name":"gpio_irq_raw.p0","wave":"0..1....."},{"name":"o_int_pin[0]","wave":"0........"}],"head":{"text":"WF-010 Event output pulses while the interrupt is masked"},"foot":{"text":"gpio_int_both[0] = 1, gpio_evt_en[0] = 1, gpio_irq_en[0] = 0"},"config":{"hscale":2}}
```

*Figure 10-12. WF-010 Event output pulses while the interrupt is masked (source: `figures/gpio_wf10_event.json`).*

![WF-011 Pattern-match unit 0, AND of two low pins](figures/gpio_wf11_pm.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p.........."},{"name":"w_lvl_apb[1:0]","wave":"=.=...=..=.","data":["3","2","0","1"]},{"name":"w_pm_match_0","wave":"0.....1..0."},{"name":"gpio_pm_sts.m0","wave":"0......1..0"},{"name":"gpio_sraw.pm0","wave":"0......1..."},{"name":"o_int_sys","wave":"0.......1.."}],"head":{"text":"WF-011 Pattern-match unit 0, AND of two low pins"},"foot":{"text":"gpio_pm_mask_0 = 0x3, gpio_pm_val_0 = 0x0, any = 0, gpio_sen.pm0 = 1"},"config":{"hscale":2}}
```

*Figure 10-13. WF-011 Pattern-match unit 0, AND of two low pins (source: `figures/gpio_wf11_pm.json`).*

![WF-012 Capture of three words with the DMA handshake](figures/gpio_wf12_cap_dma.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p....................."},{"name":"i_cap_strb","wave":"0.1.0.1.0.1.0........."},{"name":"w_strb_sync","wave":"0...1.0.1.0.1.0......."},{"name":"w_cap_we","wave":"0....10..10..10......."},{"name":"reg_fifo_cnt","wave":"=.....=.......==....=.","data":["0","1","2","1","0"]},{"name":"gpio_cap_data.data","wave":"=.....=...=....=....=.","data":["0","D0","D1","D2","0"]},{"name":"o_dma_cap_req","wave":"0......1..0.1..0.1..0."},{"name":"i_dma_cap_ack","wave":"0........10...10...10."}],"head":{"text":"WF-012 Capture of three words with the DMA handshake"},"foot":{"text":"rise = 1, dly = 0; D0 to D2 are gpio_in[7:0] in the w_cap_we cycles"},"config":{"hscale":1}}
```

*Figure 10-14. WF-012 Capture of three words with the DMA handshake (source: `figures/gpio_wf12_cap_dma.json`).*

![WF-013 Capture overflow on a full FIFO](figures/gpio_wf13_cap_ovf.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p......."},{"name":"w_cap_we","wave":"0.10.10."},{"name":"reg_fifo_cnt","wave":"=..=....","data":["3","4"]},{"name":"gpio_cap_sts.full","wave":"0..1...."},{"name":"gpio_sraw.cap_ovf","wave":"0.....1."},{"name":"o_dma_cap_req","wave":"1......."},{"name":"i_dma_cap_ack","wave":"0......."}],"head":{"text":"WF-013 Capture overflow on a full FIFO"},"foot":{"text":"PARA_CAP_DEPTH = 4; the DMA is stalled, the strobe in cycle 5 is dropped"},"config":{"hscale":2}}
```

*Figure 10-15. WF-013 Capture overflow on a full FIFO (source: `figures/gpio_wf13_cap_ovf.json`).*

![WF-014 Strobe inside the delay pipeline](figures/gpio_wf14_cap_err.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p........."},{"name":"w_cap_edge","wave":"0.1010...."},{"name":"reg_dly_busy","wave":"0..1...0.."},{"name":"w_cap_we","wave":"0.....10.."},{"name":"gpio_sraw.cap_err","wave":"0....1...."}],"head":{"text":"WF-014 Strobe inside the delay pipeline"},"foot":{"text":"dly = 3: the pipeline is busy for 4 cycles after an edge; the edge in cycle 4 is dropped"},"config":{"hscale":2}}
```

*Figure 10-16. WF-014 Strobe inside the delay pipeline (source: `figures/gpio_wf14_cap_err.json`).*

![WF-015 Triggered DMA output with a missed trigger](figures/gpio_wf15_dout.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p.............."},{"name":"i_dout_trig","wave":"0.10.10...10..."},{"name":"o_dma_out_req","wave":"0...1....0..1.."},["APB",{"name":"i_apb_psel","wave":"0....1..0......"},{"name":"i_apb_penable","wave":"0.....1.0......"},{"name":"i_apb_pwrite","wave":"x....1..x......"},{"name":"i_apb_paddr","wave":"x....=..x......","data":["0x118"]},{"name":"i_apb_pwdata","wave":"x....=..x......","data":["0xA5"]},{"name":"o_apb_pready","wave":"0......10......"}],{"name":"o_reg_wr_en","wave":"0.....10......."},{"name":"i_dma_out_ack","wave":"0.......10....."},{"name":"gpio_out.out","wave":"=.......=......","data":["0x00","0x05"]},{"name":"gpio_sraw.dout_mis","wave":"0.....1........"}],"head":{"text":"WF-015 Triggered DMA output with a missed trigger"},"foot":{"text":"trig = 1, gpio_dout_mask = 0x0F: gpio_out = (0x00 AND NOT 0x0F) OR (0xA5 AND 0x0F)"},"config":{"hscale":1}}
```

*Figure 10-17. WF-015 Triggered DMA output with a missed trigger (source: `figures/gpio_wf15_dout.json`).*

![WF-016 Pin DMA channel 0 on falling edges of pin 3](figures/gpio_wf16_pin_dma.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p............."},{"name":"w_lvl_apb[3]","wave":"1.0.10....10.."},{"name":"o_dma_pin_req[0]","wave":"0...1..0.....1"},{"name":"i_dma_pin_ack[0]","wave":"0.....10......"},{"name":"gpio_sraw.pd0_miss","wave":"0.....1......."}],"head":{"text":"WF-016 Pin DMA channel 0 on falling edges of pin 3"},"foot":{"text":"gpio_pdma_ctrl_0: en = 1, fall = 1, pin = 3; the request rises 2 cycles after the edge; the edge in cycle 5 finds a pending request"},"config":{"hscale":2}}
```

*Figure 10-18. WF-016 Pin DMA channel 0 on falling edges of pin 3 (source: `figures/gpio_wf16_pin_dma.json`).*

![WF-017 Lock sequence of pin 0 and a violating write](figures/gpio_wf17_lock.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..............."},["APB",{"name":"i_apb_psel","wave":"01..01..01..0..."},{"name":"i_apb_penable","wave":"0.1.0.1.0.1.0..."},{"name":"i_apb_pwrite","wave":"x1..x1..x1..x..."},{"name":"i_apb_paddr","wave":"x=..x=..x=..x...","data":["key","set","oe"]},{"name":"i_apb_pwdata","wave":"x=..x=..x=..x...","data":["C0DE5AFE","0x01","0x00"]},{"name":"o_apb_pready","wave":"0..10..10..10..."}],{"name":"o_reg_wr_en","wave":"0.10..10..10...."},{"name":"reg_lock_st","wave":"=...=...=.......","data":["IDLE","ARMED","IDLE"]},{"name":"gpio_lock_sts.pin","wave":"=.......=.......","data":["0x00","0x01"]},{"name":"gpio_oe.oe","wave":"=..........==...","data":["0x01","0x00","0x01"]},{"name":"o_pad_oe[0]","wave":"1..............."},{"name":"gpio_sraw.lck_viol","wave":"0...........1..."}],"head":{"text":"WF-017 Lock sequence of pin 0 and a violating write"},"foot":{"text":"gpio_oe = 0x01 before the sequence; o_pad_oe uses the locked copy, so the pad never changes"},"config":{"hscale":1.5}}
```

*Figure 10-19. WF-017 Lock sequence of pin 0 and a violating write (source: `figures/gpio_wf17_lock.json`).*

![WF-018 Reset release with a pad already high](figures/gpio_wf18_reset.svg)

```wavedrom
{"signal":[{"name":"i_clk_aon","wave":"p................."},{"name":"i_clk_apb","wave":"p................."},{"name":"i_rst_n_aon","wave":"01................"},{"name":"i_rst_n_apb","wave":"01................"},{"name":"w_rst_n_aon","wave":"0..1.............."},{"name":"w_rst_n_lvl","wave":"0.....1..........."},{"name":"i_pad_in[0]","wave":"1................."},{"name":"w_lvl_aon[0]","wave":"0.........1......."},{"name":"w_vld_aon","wave":"0...........1....."},{"name":"w_lvl_apb[0]","wave":"0...........1....."},{"name":"w_vld_apb","wave":"0.............1..."},{"name":"gpio_irq_raw.p0","wave":"0................."}],"head":{"text":"WF-018 Reset release with a pad already high"},"foot":{"text":"The levels are valid 2 AON cycles before the valid flag; 2-stage synchronizers, clocks drawn at the same rate"},"config":{"hscale":2}}
```

*Figure 10-20. WF-018 Reset release with a pad already high (source: `figures/gpio_wf18_reset.json`).*

![WF-019 Capture edges at the minimum spacing](figures/gpio_wf19_cap_b2b.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p.........."},{"name":"w_cap_edge","wave":"0.1..1..1.."},{"name":"reg_dly_busy","wave":"0..1.01.01."},{"name":"w_cap_we","wave":"0...10.10.1"},{"name":"gpio_sraw.cap_err","wave":"0.........."}],"head":{"text":"WF-019 Capture edges at the minimum spacing"},"foot":{"text":"dly = 1: edges 2 + dly = 3 cycles apart are all captured, no cap_err"},"config":{"hscale":2}}
```

*Figure 10-21. WF-019 Capture edges at the minimum spacing (source: `figures/gpio_wf19_cap_b2b.json`).*

![WF-020 Wake clear in the cycle of a new wake edge](figures/gpio_wf20_wake_race.svg)

```wavedrom
{"signal":[{"name":"i_clk_aon","wave":"p......."},{"name":"w_wake_clr_aon","wave":"0..10..."},{"name":"w_wake_edge[1:0]","wave":"=..==.==","data":["0","1","0","2","0"]},{"name":"reg_wake_sts","wave":"=.....=.","data":["0x1","0x3"]},{"name":"o_int_wake","wave":"1......."}],"head":{"text":"WF-020 Wake clear in the cycle of a new wake edge"},"foot":{"text":"The edge of pin 0 in cycle 3 wins over the clear; pin 1 then adds its bit"},"config":{"hscale":2}}
```

*Figure 10-22. WF-020 Wake clear in the cycle of a new wake edge (source: `figures/gpio_wf20_wake_race.json`).*

![WF-021 Software clear and hardware set of gpio_irq_raw in one cycle](figures/gpio_wf21_raw_race.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p......."},["APB",{"name":"i_apb_psel","wave":"01..0..."},{"name":"i_apb_penable","wave":"0.1.0..."},{"name":"i_apb_pwrite","wave":"x1..x..."},{"name":"i_apb_paddr","wave":"x=..x...","data":["0x040"]},{"name":"i_apb_pwdata","wave":"x=..x...","data":["0x03"]},{"name":"o_apb_pready","wave":"0..10..."}],{"name":"w_evt[1:0]","wave":"=.==....","data":["0","1","0"]},{"name":"gpio_irq_raw[1:0]","wave":"=..=....","data":["0x03","0x01"]}],"head":{"text":"WF-021 Software clear and hardware set of gpio_irq_raw in one cycle"},"foot":{"text":"Write 1 to clear pins 0 and 1 while pin 0 has a new event: pin 0 stays set"},"config":{"hscale":2}}
```

*Figure 10-23. WF-021 Software clear and hardware set of gpio_irq_raw in one cycle (source: `figures/gpio_wf21_raw_race.json`).*

![WF-022 Lock key followed by another access](figures/gpio_wf22_lock_disarm.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p.............."},["APB",{"name":"i_apb_psel","wave":"01..01..01..0.."},{"name":"i_apb_penable","wave":"0.1.0.1.0.1.0.."},{"name":"i_apb_pwrite","wave":"x1..x0..x1..x.."},{"name":"i_apb_paddr","wave":"x=..x=..x=..x..","data":["key","in","set"]},{"name":"i_apb_pwdata","wave":"x=..x...x=..x..","data":["C0DE5AFE","0x01"]},{"name":"o_apb_pready","wave":"0..10..10..10.."}],{"name":"o_reg_wr_en","wave":"0.10......10..."},{"name":"o_reg_rd_en","wave":"0.....10......."},{"name":"reg_lock_st","wave":"=...=...=......","data":["IDLE","ARMED","IDLE"]},{"name":"gpio_lock_sts.pin","wave":"=..............","data":["0x00"]},{"name":"gpio_sraw.lck_viol","wave":"0...........1.."}],"head":{"text":"WF-022 Lock key followed by another access"},"foot":{"text":"The read of gpio_in disarms the lock; the later gpio_lock_set write is ignored and flagged"},"config":{"hscale":1.5}}
```

*Figure 10-24. WF-022 Lock key followed by another access (source: `figures/gpio_wf22_lock_disarm.json`).*

![WF-023 Pin 0 handed from GPIO to alternate function 0](figures/gpio_wf23_alt.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..........."},["APB",{"name":"i_apb_psel","wave":"01..0......."},{"name":"i_apb_penable","wave":"0.1.0......."},{"name":"i_apb_pwrite","wave":"x1..x......."},{"name":"i_apb_paddr","wave":"x=..x.......","data":["0x130"]},{"name":"i_apb_pwdata","wave":"x=..x.......","data":["0x1"]},{"name":"o_apb_pready","wave":"0..10......."}],{"name":"gpio_alt_sel0.p0","wave":"=..=........","data":["0","1"]},{"name":"reg_alt_sel[0]","wave":"=...=.......","data":["0","1"]},{"name":"gpio_out[0]","wave":"0..........."},{"name":"i_alt0_out[0]","wave":"0......1.0.."},{"name":"o_pad_out[0]","wave":"0......1.0.."},{"name":"i_pad_in[0]","wave":"0......1.0.."},{"name":"o_alt0_in[0]","wave":"1...0..1.0.."}],"head":{"text":"WF-023 Pin 0 handed from GPIO to alternate function 0"},"foot":{"text":"gpio_alt_idle.p0 = 1: o_alt0_in reads 1 until the selection copy changes, then follows the pad"},"config":{"hscale":2}}
```

*Figure 10-25. WF-023 Pin 0 handed from GPIO to alternate function 0 (source: `figures/gpio_wf23_alt.json`).*

![WF-024 Boot state through APB reset release](figures/gpio_wf24_boot.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p........."},{"name":"i_rst_n_apb","wave":"0...1....."},{"name":"w_rst_n_apb","wave":"0.....1..."},{"name":"o_pad_oe[15]","wave":"1........."},{"name":"o_pad_out[15]","wave":"1........."},{"name":"reg_boot_pend","wave":"1......0.."},{"name":"w_boot_we","wave":"0.....10.."},{"name":"gpio_oe.oe","wave":"=......=..","data":["0x0000","0xC000"]}],"head":{"text":"WF-024 Boot state through APB reset release"},"foot":{"text":"PARA_OE_BOOT = PARA_OUT_BOOT = 0xC000: pin 15 drives 1 from reset; the CSR fields load the boot values once"},"config":{"hscale":2}}
```

*Figure 10-26. WF-024 Boot state through APB reset release (source: `figures/gpio_wf24_boot.json`).*

![WF-025 Safe request while the APB clock is stopped](figures/gpio_wf25_safe.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p...l......p...."},{"name":"i_safe_req","wave":"0.....1......0.."},{"name":"gpio_safe_en.en[0]","wave":"1..............."},{"name":"gpio_out[0]","wave":"1..............."},{"name":"o_pad_out[0]","wave":"1.....0........."},{"name":"o_pad_oe[0]","wave":"1..............."},{"name":"w_safe_sync","wave":"0...........1..0"},{"name":"gpio_safe_sts.hold","wave":"0............1.."},{"name":"gpio_sraw.safe","wave":"0............1.."}],"head":{"text":"WF-025 Safe request while the APB clock is stopped"},"foot":{"text":"Safe level 0 on pin 0 without a clock; latch = 1 keeps it after i_safe_req ends"},"config":{"hscale":2}}
```

*Figure 10-27. WF-025 Safe request while the APB clock is stopped (source: `figures/gpio_wf25_safe.json`).*

![WF-026 Loopback mismatch with restart on a change](figures/gpio_wf26_ochk.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..............."},{"name":"w_ochk_tick","wave":"1..............."},{"name":"o_pad_out[0]","wave":"0...1..0..1....."},{"name":"w_pad_sync[0]","wave":"0..............."},{"name":"reg_ochk_cnt[0]","wave":"=....===...===..","data":["0","1","2","0","1","2","3"]},{"name":"gpio_ochk_sts.p0","wave":"0.............1."},{"name":"gpio_sraw.ochk","wave":"0.............1."}],"head":{"text":"WF-026 Loopback mismatch with restart on a change"},"foot":{"text":"presc = 0, len = 3: pad stuck low; each change of o_pad_out restarts the count"},"config":{"hscale":2}}
```

*Figure 10-28. WF-026 Loopback mismatch with restart on a change (source: `figures/gpio_wf26_ochk.json`).*

![WF-027 APB write with a data parity error, then a read with injection](figures/gpio_wf27_apb_par.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p........."},["APB",{"name":"i_apb_psel","wave":"01.0.1..0."},{"name":"i_apb_penable","wave":"0.10..1.0."},{"name":"i_apb_pwrite","wave":"x1.x.0..x."},{"name":"i_apb_paddr","wave":"x=.x.=..x.","data":["oe","in"]},{"name":"i_apb_pwdata","wave":"x=.x......","data":["0x01"]},{"name":"o_apb_pready","wave":"0.10...10."},{"name":"o_apb_prdata","wave":"x......=x.","data":["data"]},{"name":"o_apb_pslverr","wave":"0.10......"}],{"name":"i_apb_pwdatachk[0]","wave":"x=.x......","data":["bad"]},{"name":"w_par_err","wave":"0.10......"},{"name":"w_csr_psel","wave":"0....1..0."},{"name":"gpio_par_ctrl.inj","wave":"1........."},{"name":"o_apb_prdatachk[0]","wave":"=......==.","data":["ok","inv","ok"]},{"name":"gpio_sraw.par_err","wave":"0..1......"},{"name":"gpio_par_sts.addr","wave":"=..=......","data":["0x0000","oe"]}],"head":{"text":"WF-027 APB write with a data parity error, then a read with injection"},"foot":{"text":"The write is blocked and answered in its first access cycle; the read returns inverted PRDATACHK[0]"},"config":{"hscale":2.5}}
```

*Figure 10-29. WF-027 APB write with a data parity error, then a read with injection (source: `figures/gpio_wf27_apb_par.json`).*

![WF-028 Configuration check: legal write, then injection](figures/gpio_wf28_cfg_chk.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..........."},{"name":"gpio_cchk_ctrl.en","wave":"1..........."},{"name":"w_oe_we","wave":"0...10......"},{"name":"gpio_oe.oe","wave":"=....=......","data":["0x00","0x01"]},{"name":"w_in_win[0]","wave":"0....1..0..."},{"name":"w_par_oe","wave":"0....1......"},{"name":"reg_par_oe","wave":"0.....1..01."},{"name":"gpio_cchk_ctrl.inj","wave":"0.......1..."},{"name":"gpio_sraw.cfg_err","wave":"0..........1"}],"head":{"text":"WF-028 Configuration check: legal write, then injection"},"foot":{"text":"The stored parity tracks during the update window; the injection makes the parity differ and sets cfg_err; the stored parity then reloads (DEC-016)"},"config":{"hscale":2}}
```

*Figure 10-30. WF-028 Configuration check: legal write, then injection (source: `figures/gpio_wf28_cfg_chk.json`).*

![WF-029 Safe request while pin 0 is on alternate function 0](figures/gpio_wf29_safe_alt.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p........."},{"name":"reg_alt_sel[0]","wave":"=.........","data":["1"]},{"name":"gpio_safe_en.en[0]","wave":"1........."},{"name":"gpio_safe_val.val[0]","wave":"0........."},{"name":"i_alt0_out[0]","wave":"01.0.1..0."},{"name":"i_safe_req","wave":"0..1...0.."},{"name":"o_pad_out[0]","wave":"01.0...10."},{"name":"o_pad_oe[0]","wave":"1........."}],"head":{"text":"WF-029 Safe request while pin 0 is on alternate function 0"},"foot":{"text":"Safe state wins over the alternate function; latch = 0, so the pad follows i_alt0_out again after the request"},"config":{"hscale":2}}
```

*Figure 10-31. WF-029 Safe request while pin 0 is on alternate function 0 (source: `figures/gpio_wf29_safe_alt.json`).*

![WF-030 Write of a locked pad selection](figures/gpio_wf30_lock_alt.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p........."},["APB",{"name":"i_apb_psel","wave":"01..0....."},{"name":"i_apb_penable","wave":"0.1.0....."},{"name":"i_apb_pwrite","wave":"x1..x....."},{"name":"i_apb_paddr","wave":"x=..x.....","data":["0x130"]},{"name":"i_apb_pwdata","wave":"x=..x.....","data":["0x0"]},{"name":"o_apb_pready","wave":"0..10....."}],{"name":"gpio_lock_sts.pin[0]","wave":"1........."},{"name":"gpio_alt_sel0.p0","wave":"=..==.....","data":["1","0","1"]},{"name":"w_lock_we","wave":"0..10....."},{"name":"o_alt_sel_nxt[1:0]","wave":"=.........","data":["1"]},{"name":"reg_alt_sel[0]","wave":"=.........","data":["1"]},{"name":"gpio_sraw.lck_viol","wave":"0...1....."}],"head":{"text":"WF-030 Write of a locked pad selection"},"foot":{"text":"The field changes for one cycle and is restored; the lock-filtered selection and the pad never change"},"config":{"hscale":2}}
```

*Figure 10-32. WF-030 Write of a locked pad selection (source: `figures/gpio_wf30_lock_alt.json`).*

### 10.4 Arbitration, buffering, and throughput

- `gpio_out` has four hardware update sources (set, clear, toggle, masked data); they cannot coincide because each needs its own APB write. The `rwi` priority (software write first) is therefore never exercised between them.
- Capture throughput: one word per handshake; the request falls one cycle after the acknowledge and rises again one cycle after the acknowledge is low, so the DMA path allows one word per 3 APB cycles plus the DMA latency. The strobe phases must each last at least 2 APB cycles (strobe below f(CLK-APB)/4, 125 MHz at 500 MHz) and successive strobe edges must be at least 2 + `gpio_cap_ctrl.dly` cycles apart. The FIFO absorbs a DMA stall of `PARA_CAP_DEPTH` - 1 strobe periods.
- Edge counting rate per pin: at most one edge per 2 AON cycles (glitch filter), at most 50 M edges/s at 100 MHz.
- Pin DMA and output DMA have one outstanding request each; extra triggers set a miss flag and are not queued.
- Pad source priority per pin, highest first: safe state (request or hold, with `gpio_safe_en`), selected alternate function, GPIO.

### 10.5 Memories and storage

| Storage ID | Kind | Depth × width | Ports | Read latency | Write mask | Reset/init | ECC/parity | Implementation |
|---|---|---|---|---|---|---|---|---|
| MEM-001 | Capture FIFO | PARA_CAP_DEPTH x PARA_CAP_W | 1 write, 1 read (combinational head) | 0 (head visible) | none | pointers reset; data resetless, guarded by the count | none | Flip-flop array |

Read-during-write: a write and a pop in the same cycle are both performed; the count is unchanged. Data of an empty FIFO is not visible (`gpio_cap_data` reads 0 when the count is 0).

## 11. Register and programming model

### 11.1 CSR specification source

The CSR specification of this IP is defined only in the workbook `VLSIT_GPIO_CSR.xlsx`. This document does not restate offsets, widths, access types or reset values.

| Item | Specification |
|---|---|
| CSR workbook file | `VLSIT_GPIO_CSR.xlsx` (this folder), generated from `gpio_regs.json` by `vlsit_csr_tool.py fill` |
| Sheet used for this IP | CSR |
| Workbook revision / date | 2.1, 2026-12-28 (72 registers; `gpio_sfty_*` and `gpio_hwcfg.asil_lvl` of FEAT-025 added) |
| CSR generator | APB-CSR-Generator v3.3 (`https://github.com/nguyenquanicd/APB-CSR-Generator`); register event sideband enabled |
| CSR module name | `m_vlsit_csr_gpio` |
| Register prefix | `gpio` |
| IP version | 2.1 (`gpio_version` = 0x00020001) |
| Asynchronous | 0 (one clock, `i_clk_apb`) |
| APB clock and register clock | CLK-APB for both; `i_clk_reg` and `i_rst_n_reg` of the CSR are tied to `i_clk_apb` and the synchronized APB reset |
| Source of `i_protect_en` and `i_slverr_en` | Top ports `i_ctrl_protect_en` and `i_ctrl_slverr_en`, constant after reset |
| Repeated registers | `gpio_pm_mask`, `gpio_pm_val`, `gpio_pm_ctrl`, `gpio_pdma_ctrl`: FIXED, 2 copies; `gpio_ecnt`: PARAMETERIZED, `PARA_GPIO_ECNT_COUNT` = `PARA_PIN_NUM` (max 32) |

### 11.2 Software sequences

Software writes full 32-bit words only (11.4). Register and field names are those of the workbook.

#### 11.2.1 Programming and use overview

**Scope and prerequisites:** overview of the normal bring-up and use for every configuration; detailed sequences follow.

**Limitations:** the flow shows the order of the groups; each group is detailed in its own subsection.

<!-- FLOW-DIAGRAM:gpio_programming_flow -->
![GPIO programming and use flow](figures/gpio_programming_flow.svg)

```json
{
  "title": "GPIO programming and use flow",
  "out_name": "gpio_programming_flow.drawio",
  "nodes": [
    {
      "id": "B",
      "kind": "start",
      "text": "Start"
    },
    {
      "id": "S01",
      "kind": "step",
      "option": "M",
      "text": "Release resets"
    },
    {
      "id": "S02",
      "kind": "step",
      "option": "M",
      "text": "Read gpio_version and gpio_hwcfg"
    },
    {
      "id": "D01",
      "kind": "decision",
      "option": "M",
      "text": "Pins used as outputs?"
    },
    {
      "id": "S03",
      "kind": "step",
      "option": "O",
      "text": "Write gpio_out, gpio_od, then gpio_oe"
    },
    {
      "id": "D02",
      "kind": "decision",
      "option": "M",
      "text": "Debounce present and needed?"
    },
    {
      "id": "S04",
      "kind": "step",
      "option": "O",
      "text": "Write gpio_dbnc_cfg and gpio_dbnc_en"
    },
    {
      "id": "S05",
      "kind": "step",
      "option": "O",
      "text": "Program trigger type, clear raw, enable interrupts"
    },
    {
      "id": "S06",
      "kind": "step",
      "option": "O",
      "text": "Start options (sequences 11.2.5 to 11.2.15)"
    },
    {
      "id": "D03",
      "kind": "decision",
      "option": "M",
      "text": "Lock the pin configuration?"
    },
    {
      "id": "S07",
      "kind": "step",
      "option": "O",
      "text": "Write gpio_lock_key, then gpio_lock_set"
    },
    {
      "id": "S08",
      "kind": "step",
      "option": "M",
      "text": "Operate: data, interrupts, DMA"
    },
    {
      "id": "E",
      "kind": "end",
      "text": "End"
    }
  ],
  "edges": [
    {
      "src": "B",
      "dst": "S01"
    },
    {
      "src": "S01",
      "dst": "S02"
    },
    {
      "src": "S02",
      "dst": "D01"
    },
    {
      "src": "D01",
      "dst": "S03",
      "label": "yes",
      "exit": "right",
      "entry": "left"
    },
    {
      "src": "D01",
      "dst": "D02",
      "label": "no",
      "exit": "bottom",
      "entry": "top"
    },
    {
      "src": "S03",
      "dst": "D02",
      "exit": "bottom",
      "entry": "right"
    },
    {
      "src": "D02",
      "dst": "S04",
      "label": "yes",
      "exit": "right",
      "entry": "left"
    },
    {
      "src": "D02",
      "dst": "S05",
      "label": "no",
      "exit": "bottom",
      "entry": "top"
    },
    {
      "src": "S04",
      "dst": "S05",
      "exit": "bottom",
      "entry": "right"
    },
    {
      "src": "S05",
      "dst": "S06"
    },
    {
      "src": "S06",
      "dst": "D03"
    },
    {
      "src": "D03",
      "dst": "S07",
      "label": "yes",
      "exit": "right",
      "entry": "left"
    },
    {
      "src": "D03",
      "dst": "S08",
      "label": "no",
      "exit": "bottom",
      "entry": "top"
    },
    {
      "src": "S07",
      "dst": "S08",
      "exit": "bottom",
      "entry": "right"
    },
    {
      "src": "S08",
      "dst": "E"
    }
  ],
  "layout": {
    "columns": {
      "S03": 1,
      "S04": 1,
      "S07": 1
    },
    "ranks": {
      "B": 0,
      "S01": 1,
      "S02": 2,
      "D01": 3,
      "S03": 3,
      "D02": 4,
      "S04": 4,
      "S05": 5,
      "S06": 6,
      "D03": 7,
      "S07": 7,
      "S08": 8,
      "E": 9
    }
  }
}
```

*Figure 11-1. GPIO programming and use flow. Source: `figures/gpio_programming_flow.drawio` (draw.io, VLSIT library, generated by `vlsit_flow_diagram.py`).*
<!-- /FLOW-DIAGRAM:gpio_programming_flow -->

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| S01 | Release resets | M | N/A: reset controller drives `i_rst_n_apb`, `i_rst_n_aon` | N/A: no register access during reset | Starts both domains |
| S02 | Identify IP | M | APB read | Read `gpio_version`, `gpio_hwcfg` | Confirms version 2.0 and the available options |
| S03 | Configure outputs | O (pins used as outputs) | APB write | `gpio_out`, `gpio_od`, then `gpio_oe`; `gpio_alt_idle` and `gpio_alt_sel0`/`gpio_alt_sel1` for peripheral pins (11.2.16); `gpio_safe_*` for safety pins (11.2.17) | Sets a defined level before the driver turns on |
| S04 | Configure input filters | O (debounce present and needed) | APB write | `gpio_dbnc_cfg`, `gpio_dbnc_en` | Removes switch bounce |
| S05 | Configure interrupts | O (pins used as interrupts) | APB write | `gpio_int_lvl`, `gpio_int_pol`, `gpio_int_both`, `gpio_det_en`, clear `gpio_irq_raw`, `gpio_irq_en` | Arms pin interrupts |
| S06 | Configure options | O (per option) | APB write | sequences 11.2.5 to 11.2.19 | Starts counters, wake-up, events, pattern match, capture, DMA output, pin DMA, loopback check and configuration check |
| S07 | Lock configuration | O (PARA_LOCK_EN = 1) | APB write | `gpio_lock_key`, `gpio_lock_set` | Protects the pin configuration |
| S08 | Operate | M | APB read/write, interrupts, DMA | `gpio_in`, `gpio_out_set`, `gpio_irq_sts`, ... | Normal use |

#### 11.2.2 Initialization

**Scope and prerequisites:** all configurations; both clocks running; resets released.

**Limitations:** the first 4 APB cycles after reset release are not accessed; pin events are reported only after the AON valid flag: 3 x `PARA_SYNC_STAGES` + 5 AON cycles plus `PARA_SYNC_STAGES` + 2 APB cycles after the release of `i_rst_n_aon` (11 AON + 4 APB with 2 stages). A pad change before that gives no event (DEC-031).

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| I01 | Read version | M | APB read | `gpio_version` = 0x00020000 | Selects the version 2 driver |
| I02 | Read configuration | M | APB read | `gpio_hwcfg` all fields | Sizes pin masks and skips absent options |
| I03 | Preset output data | O (output pins) | APB write | `gpio_out.out` | Defines the level before the driver is enabled |
| I04 | Select drive type | O (open-drain pins) | APB write | `gpio_od.od` = 1 for open-drain pins | Avoids driving a shared line high |
| I05 | Enable drivers | O (output pins) | APB write | `gpio_oe.oe` | Turns the pad drivers on |
| I06 | Select readback path | O (same-clock inputs) | APB write | `gpio_sync_en.sync` = 0 for those pins | Cuts readback latency to 1 cycle |
| I07 | Clear reset events | M | APB write | `gpio_irq_raw` = 0xFFFFFFFF, `gpio_sraw` = 0xFFF | Removes events created while the inputs settled |

#### 11.2.3 Interrupt service

**Scope and prerequisites:** pin interrupts through `o_int_pin`/`o_int_gpio` and system interrupts through `o_int_sys`; trigger types already programmed.

**Limitations:** a level interrupt sets the raw bit again until its cause is removed; injection needs a 0 then 1 write.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| Q01 | Select trigger | M | APB write | `gpio_int_lvl`, `gpio_int_pol`, `gpio_int_both` | Chooses edge or level and polarity |
| Q02 | Enable detection | M | APB write | `gpio_det_en.det` = 1 for the pins | Allows events to set the raw bits |
| Q03 | Clear stale events | M | APB write | `gpio_irq_raw` = pins | Prevents an immediate false interrupt |
| Q04 | Unmask | M | APB write | `gpio_irq_en` = pins; `gpio_sen` for system events | Routes events to the interrupt outputs |
| Q05 | Find the cause | M | Interrupt entry, APB read | Read `gpio_irq_sts` or `gpio_ssts` | Identifies the pins or events |
| Q06 | Serve level cause | O (level pins) | Device access outside the IP | N/A: the external device releases the line | Removes the level before clearing |
| Q07 | Acknowledge | M | APB write | `gpio_irq_raw` or `gpio_sraw` = served bits | Clears the raw bits; the outputs fall 1 cycle later |
| Q08 | Test by injection | O (self-test) | APB write | `gpio_irq_inj` = 0 then 1 | Raises one event without a pin change |

#### 11.2.4 DMA

**Scope and prerequisites:** the three DMA uses (capture, output, pin trigger); the SoC DMA owns the transfer descriptors and is configured before the IP enable.

**Limitations:** one outstanding request per interface; the acknowledge must be synchronous to `i_clk_apb`; the DMA reads or writes full words.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| D01 | Program DMA channel | M | DMA controller registers (SoC, DEP-001) | N/A: DMA controller registers | Source or destination address, count, request pair |
| D02 | Enable IP request | M | APB write | `gpio_cap_ctrl.en`, `gpio_dout_ctrl.en` or `gpio_pdma_ctrl_K.en` = 1 | Starts requests |
| D03 | Transfer | M | DMA read or write, 4-phase handshake | `gpio_cap_data` (read) or `gpio_dout_data` (write) | Moves data per request |
| D04 | Completion | M | DMA interrupt (SoC) | Poll `gpio_cap_sts.empty` for capture | Confirms all data moved |
| D05 | Disable | M | APB write | same enable field = 0 | Flushes the request |
| D06 | Error check | M | APB read/write | `gpio_sraw.cap_ovf`, `cap_err`, `dout_mis`, `pd0_miss`, `pd1_miss`; write 1 to clear | Detects lost data or triggers |

#### 11.2.5 Mode 1: output control with atomic writes

**Scope and prerequisites:** pins configured as outputs (11.2.2).

**Limitations:** a locked pin keeps its `gpio_oe` and `gpio_od`; its output data remain writable.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M101 | Set pins | O (pins to drive high) | APB write | `gpio_out_set.set` = pins | Sets only those pins |
| M102 | Clear pins | O (pins to drive low) | APB write | `gpio_out_clr.clr` = pins | Clears only those pins |
| M103 | Toggle pins | O (pins to invert) | APB write | `gpio_out_tgl.tgl` = pins | Inverts only those pins |
| M104 | Read back | O (verify) | APB read | `gpio_out.out`, `gpio_in.in` | Confirms data and pad level |
| M105 | Exit | O | APB write | `gpio_oe.oe` = 0 | Releases the pads |

#### 11.2.6 Mode 2: polled input without interrupt

**Scope and prerequisites:** detection enabled (`gpio_det_en` = 1), output mask off.

**Limitations:** an event that occurs twice between polls is reported once.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M201 | Mask outputs | M | APB write | `gpio_irq_en` = 0 for the pins | Keeps interrupts low |
| M202 | Poll | M | APB read | `gpio_irq_raw` | Sees recorded events |
| M203 | Acknowledge | M | APB write | `gpio_irq_raw` = seen bits | Arms the next event |
| M204 | Read level | O | APB read | `gpio_in.in` | Reads the present level |

#### 11.2.7 Mode 3: edge counting

**Scope and prerequisites:** `gpio_hwcfg.cnt_en` = 1.

**Limitations:** counting rate below one edge per 2 AON cycles; a clear in the cycle of an increment is lost (increment wins).

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M301 | Select edge | M | APB write | `gpio_cnt_fall`, `gpio_cnt_both` | Chooses the counted edges |
| M302 | Clear | M | APB write | `gpio_ecnt_i.cnt` = 0xFFFFFFFF | Starts from 0 |
| M303 | Start | M | APB write | `gpio_cnt_en.en` = 1 | Counts |
| M304 | Read | M | APB read | `gpio_ecnt_i.cnt` | Gets the count |
| M305 | Stop | O | APB write | `gpio_cnt_en.en` = 0 | Freezes the count |

#### 11.2.8 Mode 4: debounced key input

**Scope and prerequisites:** `gpio_hwcfg.dbnc_en` = 1; AON clock frequency known.

**Limitations:** `gpio_dbnc_cfg` is shared by all pins and is changed only while every `gpio_dbnc_en` bit is 0.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M401 | Set tick and length | M | APB write | `gpio_dbnc_cfg.presc`, `gpio_dbnc_cfg.len` | For 20 ms at 32.768 kHz: presc = 0x00051 (82 cycles, 2.5 ms), len = 0x8 |
| M402 | Enable on key pins | M | APB write | `gpio_dbnc_en.en` = pins | Inserts the filter |
| M403 | Clear events | M | APB write | `gpio_irq_raw` = pins | Removes the event of the change |
| M404 | Use interrupts | M | sequence 11.2.3 | `gpio_int_both` = 1 for press and release | One event per accepted change |

#### 11.2.9 Mode 5: sleep and wake-up

**Scope and prerequisites:** `gpio_hwcfg.wake_en` = 1; AON clock running in sleep.

**Limitations:** wake settings are changed only while `gpio_wake_en` of the pin is 0; write all pins to clear in one `gpio_wake_clr` write and wait for `gpio_wake_sts` to clear before the next one. A clear write while the previous one is in progress is ignored: its pins keep their status, `o_int_wake` stays high, and no error or status bit reports it (DEC-028). A clear is in progress for at most `PARA_SYNC_STAGES` + 3 AON cycles plus `PARA_SYNC_STAGES` + 2 APB cycles after its write; use this time instead of the poll when the pins may already read 0, because the poll then ends at once. After a reset of either domain, also of one alone, a clear write is ignored in the same way until `PARA_SYNC_STAGES` + 5 AON cycles plus `PARA_SYNC_STAGES` + 2 APB cycles have passed after the release of the internal resets, which follows the release of the reset pin by up to `PARA_SYNC_STAGES` cycles of its clock (DEC-029). A pin that gets a new wake edge during the clear keeps its status (WF-020); repeat the clear for it after the same time.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M501 | Select edge | M | APB write | `gpio_wake_fall`, `gpio_wake_both` | Chooses the wake edge |
| M502 | Clear status | M | APB write and poll | After a reset, first wait the time of DEC-029; `gpio_wake_clr.clr` = pins; wait the time given above, then poll `gpio_wake_sts.pin` = 0 | Starts from a clean status; the wait covers pins that already read 0 |
| M503 | Arm | M | APB write | `gpio_wake_en.en` = pins | Enables detection |
| M504 | Enter sleep | M | Power controller (SoC) | N/A: SoC stops `i_clk_apb` | AON keeps detecting |
| M505 | Wake | M | `o_int_wake` to power controller | N/A: AON hardware | Power controller restarts the clocks |
| M506 | Read cause and clear | M | APB read, write and poll | Read `gpio_wake_sts.pin`; `gpio_wake_clr.clr` = the pins read as 1; poll `gpio_wake_sts.pin` = 0 for them | Releases `o_int_wake`; the poll ends before the next clear write |

#### 11.2.10 Mode 6: pattern match

**Scope and prerequisites:** `gpio_hwcfg.pm_num` > k.

**Limitations:** the match event is edge-triggered on the condition; a condition that stays true raises one event.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M601 | Program pattern | M | APB write | `gpio_pm_mask_K.mask`, `gpio_pm_val_K.val`, `gpio_pm_ctrl_K.any` | FAULT_n and OTW_n low: mask = both pins, val = 0, any = 0 |
| M602 | Clear and enable event | M | APB write | `gpio_sraw.pmK` = 1, `gpio_sen.pmK` = 1 | Arms the system interrupt |
| M603 | Enable unit | M | APB write | `gpio_pm_ctrl_K.en` = 1 | Starts comparison |
| M604 | Serve | M | sequence 11.2.3 | `gpio_ssts.pmK`, `gpio_pm_sts.mK` | Reacts and checks the live condition |

#### 11.2.11 Mode 7: parallel capture

**Scope and prerequisites:** `gpio_hwcfg.cap_en` = 1; data pins with `gpio_sync_en.sync` = 1; DMA programmed (11.2.4).

**Limitations:** strobe and rate limits of 10.4; a capture stop flushes the FIFO.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M701 | Select edge and delay | M | APB write | `gpio_cap_ctrl.rise`, `gpio_cap_ctrl.dly` | Matches the camera data valid window |
| M702 | Clear errors | M | APB write | `gpio_sraw.cap_ovf`, `cap_err` = 1 | Starts clean |
| M703 | Start | M | APB write | `gpio_cap_ctrl.en` = 1 | Captures |
| M704 | Drain without DMA | O (no DMA) | APB read/write | `gpio_cap_sts.level`, `gpio_cap_data`, `gpio_cap_pop.pop` = 1 | Software reads words |
| M705 | Stop | M | APB poll and write | `gpio_cap_sts.empty` = 1, then `gpio_cap_ctrl.en` = 0 | Ends the frame |
| M706 | Check | M | APB read | `gpio_sraw.cap_ovf`, `cap_err` | Detects lost pixels |

#### 11.2.12 Mode 8: DMA masked output

**Scope and prerequisites:** `gpio_hwcfg.dout_en` = 1; pins of the mask are outputs.

**Limitations:** one request outstanding; triggered mode drops triggers that arrive while a request is pending.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M801 | Set mask | M | APB write | `gpio_dout_mask.mask` | Pins of the parallel bus |
| M802 | Select trigger | M | APB write | `gpio_dout_ctrl.trig` | Free running or timer paced |
| M803 | Start | M | APB write | `gpio_dout_ctrl.en` = 1 | Requests DMA writes of `gpio_dout_data` |
| M804 | Software masked write | O (no DMA) | APB write | `gpio_dout_data.data` | Same masked update without DMA |
| M805 | Stop and check | M | APB write/read | `gpio_dout_ctrl.en` = 0; `gpio_sraw.dout_mis` | Ends and checks for missed triggers |

#### 11.2.13 Mode 9: pin-triggered DMA

**Scope and prerequisites:** `gpio_hwcfg.pdma_num` > k.

**Limitations:** one request outstanding per channel; the IP moves no data (the DMA reads another peripheral).

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M901 | Select pin and edge | M | APB write | `gpio_pdma_ctrl_K.pin`, `gpio_pdma_ctrl_K.fall` | DRDY falling edge |
| M902 | Enable | M | APB write | `gpio_pdma_ctrl_K.en` = 1 | Starts triggering |
| M903 | Check misses | M | APB read/write | `gpio_sraw.pdK_miss` | Detects dropped samples |

#### 11.2.14 Mode 10: event output

**Scope and prerequisites:** `gpio_hwcfg.evt_en` = 1; the SoC event fabric routes `o_evt_pin[i]`.

**Limitations:** the event uses the interrupt trigger type of the pin; a level trigger gives one pulse when the level becomes active. Change the trigger type of a pin only while its `gpio_evt_en` bit is 0; otherwise the change itself can count as an event, and two pulses can follow each other without a gap.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M1001 | Select trigger | M | APB write | `gpio_int_lvl`, `gpio_int_pol`, `gpio_int_both` | Chooses the event edge |
| M1002 | Enable | M | APB write | `gpio_evt_en.en` = pins | Starts pulses |

#### 11.2.15 Mode 11: configuration lock

**Scope and prerequisites:** `gpio_hwcfg.lock_en` = 1; final `gpio_oe` and `gpio_od` written.

**Limitations:** only an APB reset unlocks; the key write must be immediately followed by the `gpio_lock_set` write with no other APB access.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M1101 | Arm | M | APB write | `gpio_lock_key.key` = 0xC0DE5AFE | Arms the lock |
| M1102 | Lock | M | APB write | `gpio_lock_set.pin` = pins | Freezes the configuration |
| M1103 | Verify | M | APB read | `gpio_lock_sts.pin` | Confirms the lock |

#### 11.2.16 Mode 12: alternate function hand-over

**Scope and prerequisites:** `gpio_hwcfg.alt_num` >= 1; the peripheral of the function is configured but idle; the pin is not locked.

**Limitations:** the pad may glitch for one cycle at the selection update if the peripheral already drives a different level; the loopback check does not run on alternate pins (DEC-010).

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M1201 | Set idle input level | O (input functions that idle high) | APB write | `gpio_alt_idle.idle` | The peripheral sees its idle level while it does not own the pin |
| M1202 | Prepare GPIO fallback | O (function given back later) | APB write | `gpio_out`, `gpio_oe` | Level the pin takes when it returns to GPIO |
| M1203 | Select function | M | APB write | `gpio_alt_sel0`/`gpio_alt_sel1` field of the pin (`p0` to `p31`) = 1 or 2 | Hands the pin to the peripheral |
| M1204 | Start peripheral | M | Peripheral registers | N/A: register of the peripheral, not of this IP | The peripheral drives `i_altK_out`/`i_altK_oe` |
| M1205 | Return pin | O (test or low-power mode) | APB write | field of the pin = 0 after the peripheral is idle | The pin takes the GPIO level of M1202 |

#### 11.2.17 Mode 13: safe state

**Scope and prerequisites:** `gpio_hwcfg.safe_en` = 1; `i_safe_req` connected to the SoC fault logic.

**Limitations:** a request shorter than PARA_SYNC_STAGES + 1 APB cycles acts on the pads but may not be recorded; the hold flag needs `i_clk_apb` to be set and released.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M1301 | Program safe levels | M | APB write | `gpio_safe_oe`, `gpio_safe_val` | Defines the level or high impedance of each safety pin |
| M1302 | Select hold | O (fault must be analyzed before restart) | APB write | `gpio_safe_ctrl.latch` = 1 | Keeps the safe state after the request ends |
| M1303 | Enable pins | M | APB write | `gpio_safe_en.en` | Arms the override |
| M1304 | Enable event | O (interrupt wanted) | APB write | clear `gpio_sraw.safe`, set `gpio_sen.safe` | Reports the request on `o_int_sys` |
| M1305 | Lock | O (lock present) | APB write | sequence 11.2.15 | Freezes the safe-state settings of the pins |
| M1306 | Release after a fault | O (hold used) | APB read, APB write | read `gpio_safe_sts.req` = 0, write `gpio_safe_rel.rel` = 1 | Ends the safe state |

#### 11.2.18 Mode 14: output loopback check

**Scope and prerequisites:** `gpio_hwcfg.ochk_en` = 1; output pins configured; the pad input buffer of each checked pin is enabled by the pad ring.

**Limitations:** pins on an alternate function and open-drain pins released high are not checked (DEC-010); the filter time must exceed the pad round trip and the load settling time.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M1401 | Set filter time | M | APB write | `gpio_ochk_cfg.presc`, `gpio_ochk_cfg.len` | len x (presc + 1) APB cycles |
| M1402 | Clear status | M | APB write | `gpio_ochk_sts` = 0xFFFFFFFF, `gpio_sraw.ochk` = 1 | Removes stale results |
| M1403 | Enable checks | M | APB write | `gpio_ochk_en.en`, `gpio_sen.ochk` | Starts the comparison |
| M1404 | Serve a mismatch | M | APB read, APB write | read `gpio_ochk_sts`, clear the bits and `gpio_sraw.ochk` | Names the failing pins |

#### 11.2.19 Mode 15: bus and configuration integrity

**Scope and prerequisites:** `gpio_hwcfg.par_en` = 1 with an APB5 requester that drives the check signals, and/or `gpio_hwcfg.cchk_en` = 1; configuration written.

**Limitations:** a flip inside the 3-cycle update window of a register is not detected; after a configuration error software rewrites the register to reload its stored parity.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M1501 | Enable error events | M | APB write | clear `gpio_sraw.par_err`, `gpio_sraw.cfg_err`; set the `gpio_sen` bits | Reports integrity errors on `o_int_sys` |
| M1502 | Test bus parity | O (start-up self test) | APB write, APB read | `gpio_par_ctrl.inj` = 1, one read, `gpio_par_ctrl.inj` = 0 | The requester must report the read parity error |
| M1503 | Start configuration check | O (configuration check present) | APB write | `gpio_cchk_ctrl.en` = 1 | Compares the stored parities from now on |
| M1504 | Test configuration check | O (start-up self test) | APB write, APB read | `gpio_cchk_ctrl.inj` 0 then 1; read `gpio_sraw.cfg_err` = 1; rewrite `gpio_oe`; clear the bit | Proves the checker |
| M1505 | Serve an error | M | APB read, APB write | `gpio_par_sts`, `gpio_sraw` | Logs the address or rewrites the configuration |

#### 11.2.20 Mode 16: safety level

**Scope and prerequisites:** `gpio_hwcfg.asil_lvl` = 1 or 2; safe-state settings written (11.2.17); the SoC error collector watches both alarm wires.

**Limitations:** the key write and the write it arms must follow each other without another access to the IP. Select in `gpio_sfty_pin` only pins that meet ASM-014 and ASM-015. The loopback filter `gpio_ochk_cfg.len` must be longer than the synchronized readback, at least `PARA_SYNC_STAGES` + 2 ticks at `presc` = 0; the reset value reports a false error. An injection is a real alarm: the pins with `gpio_safe_en.en` = 1 go to their safe state until the clear.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M1601 | Select the watched pins | M | APB write | `gpio_sfty_key` = 0x5AFEC0DE, then `gpio_sfty_pin` | Filtered checks run on these pins |
| M1602 | Start the other checks | M | APB write | `gpio_ochk_cfg`, `gpio_ochk_en`, `gpio_cchk_ctrl.en` = 1 | Loopback and configuration check take part in the alarm |
| M1603 | Wait for the compare | M | APB read | `gpio_sfty_sts.run_apb`, `run_aon` = 1 | Both lockstep compares run |
| M1604 | Test a detector | O (start-up self test) | APB write, APB read | key, `gpio_sfty_inj.det`; wait for `gpio_sfty_sts.busy` = 0; read `gpio_sfty_sts` and the alarm wires | Repeat for each detector; for detector 11 start the test access at least 4 cycles after the injection write |
| M1605 | Clear the test alarm | O (after M1604) | APB write | key, `gpio_sfty_clr` | The alarm wires return and the pins leave the safe state |
| M1606 | Serve an alarm | M | APB read | `gpio_sfty_sts` | A lockstep alarm that returns after the clear needs a reset of the domain, because the two copies stay different |

### 11.3 CSR connection to the design

| Workbook register.field | Direction at the CSR | Design signal | Clock domain of the signal | Behavior notes |
|---|---|---|---|---|
| gpio_version.ver_major, ver_minor | status in | `m_vlsit_tie` cells, 0x0002 and 0x0001 | constant | One tie cell per bit (R-067) |
| gpio_hwcfg.* | status in | `m_vlsit_tie` cells driven from the parameters | constant | Reports section 8 |
| gpio_oe.oe, gpio_od.od | control out, hardware load | u_ctrl output and lock logic | CLK-APB | Hardware load restores locked bits |
| gpio_out.out | control out, hardware load | u_ctrl output merge (OP-002) | CLK-APB | Loaded 1 cycle after a set, clear, toggle or masked-data write event |
| gpio_out_set.set, _clr.clr, _tgl.tgl, gpio_dout_data.data | control out (wo) | u_ctrl output merge, with `o_reg_wr_en`/`o_reg_wr_addr` | CLK-APB | Hardware clear inputs tied to 0 |
| gpio_in.in | status in | u_ctrl readback flops | CLK-APB | |
| gpio_sync_en.sync | control out | u_ctrl readback mux, u_cap data | CLK-APB | |
| gpio_irq_raw.p0 to p31 | hardware load | u_ctrl pin interrupt | CLK-APB | one 1-bit field per pin, so a load of one pin never undoes the software clear of another; load value 1 with load enable on event (w1c, hardware first) |
| gpio_irq_en.p0 to p31, gpio_irq_inj.p0 to p31, gpio_det_en, gpio_int_* | control out | u_ctrl | CLK-APB | |
| gpio_irq_sts.p0 to p31 | status in | raw AND en, per pin | CLK-APB | |
| gpio_sraw.*, gpio_sen.*, gpio_sinj.*, gpio_ssts.* | load / out / out / in | u_ctrl system interrupt; event sources in u_ctrl and u_cap | CLK-APB | |
| gpio_cnt_*, gpio_ecnt_i.cnt | out / hardware load | u_ctrl counters | CLK-APB | Increment loads cnt + 1 |
| gpio_dbnc_*, gpio_wake_en, _fall, _both | control out | u_aon through CDC-005 | CLK-APB to CLK-AON | Quasi-static |
| gpio_wake_sts.pin | status in | u_aon status through CDC-006 | CLK-AON to CLK-APB | |
| gpio_wake_clr.clr | control out (wo) | u_ctrl toggle request, CDC-004 | CLK-APB | Write event starts the handshake; ignored while a handshake is in progress (DEC-028) and in the wait time after a reset (DEC-029) |
| gpio_evt_en.en | control out | u_ctrl event output | CLK-APB | |
| gpio_pm_mask_K, gpio_pm_val_K, gpio_pm_ctrl_K, gpio_pm_sts | out / in | u_ctrl pattern match | CLK-APB | |
| gpio_lock_key.key, gpio_lock_set.pin, gpio_lock_sts.pin | out / out / in | u_ctrl FSM lock | CLK-APB | Write and read events advance FSM lock |
| gpio_cap_ctrl.*, gpio_cap_sts.*, gpio_cap_data.data, gpio_cap_pop.pop | out / in / in / out | u_cap | CLK-APB | Pop by write event |
| gpio_dout_ctrl.*, gpio_dout_mask.mask | control out | u_ctrl output DMA | CLK-APB | |
| gpio_pdma_ctrl_K.* | control out | u_ctrl pin DMA | CLK-APB | |
| gpio_hwcfg_irq.pin, gpio_hwcfg_dbnc.pin, gpio_hwcfg_cnt.pin | status in | `m_vlsit_tie` cells from `LPARA_IRQ_PINS`, `LPARA_DBNC_PINS`, `LPARA_CNT_PINS` | constant | Reports REQ-PARAM-004 |
| gpio_oe, gpio_out, gpio_od, gpio_alt_sel0, gpio_alt_sel1 | hardware load | u_ctrl boot load (OP-017) and lock restore | CLK-APB | Boot load in the first cycle after reset release |
| gpio_alt_sel0.p0 to p15, gpio_alt_sel1.p16 to p31, gpio_alt_idle.idle | control out | u_pad selection copy and input gating | CLK-APB | One 2-bit field per pin |
| gpio_safe_en, gpio_safe_oe, gpio_safe_val | control out, hardware load | u_pad override; u_ctrl lock restore | CLK-APB | `rwi` for the lock restore |
| gpio_safe_ctrl.latch, gpio_safe_sts.*, gpio_safe_rel.rel | out / in / out (wo) | u_pad safe control | CLK-APB | Release by write event |
| gpio_ochk_en, gpio_ochk_cfg.*, gpio_ochk_sts.p0 to p31 | out / out / hardware load | u_pad loopback check | CLK-APB | `w1c` per pin (DEC-007 pattern) |
| gpio_par_ctrl.inj, gpio_par_sts.* | out / in | u_bus | CLK-APB | Status loaded on a parity error |
| gpio_cchk_ctrl.* | control out | u_pad configuration check | CLK-APB | |
| gpio_sfty_key.key, gpio_sfty_clr.clr, gpio_sfty_inj.det | control out (wo) | u_ctrl key logic, then u_alarm and the detectors | CLK-APB | Write events; act only as the next access after the key |
| gpio_sfty_pin.pin | control out, hardware load | u_ctrl; u_sync_*, u_mon and the loopback alarm | CLK-APB, CDC-011 | Old value restored after a write without the key |
| gpio_sfty_sts.* | status in | u_alarm | CLK-APB, CDC-012 | 0 at level 0 |
| gpio_sraw.safe, .ochk, .par_err, .cfg_err | hardware load | u_ctrl system interrupt from u_pad and top event pulses | CLK-APB | |

The version and configuration fields are driven by library tie cells through `m_vlsit_tie`, never by constants on ports or by registers. A hardware load to a `w1c` field wins over a software clear, so a new event is kept. A software write to an `rwi` field wins over a hardware load in the same cycle; this cannot happen for `gpio_out`, `gpio_oe` and `gpio_od` because their loads follow a write event by one cycle and APB transfers last at least 3 cycles.

### 11.4 APB access behavior of the CSR

| Case | Behavior |
|---|---|
| Normal read or write | `PREADY` after 1 wait state (Asynchronous = 0) |
| Write with PSTRB not all ones | PSLVERR and no change when `i_ctrl_slverr_en` = 1; OKAY and only the strobed bytes are written when 0 (DEC-003) |
| Address not word aligned | PSLVERR when `i_ctrl_slverr_en` = 1; no register matches when 0 |
| Aligned address that is not a register | OKAY; read returns 0; write is ignored |
| Non-secure access (PPROT[1] = 1) | PSLVERR when `i_ctrl_protect_en` = 1 and `i_ctrl_slverr_en` = 1 |
| Reserved bits | read as 0; write ignored |
| `wo` fields | read as 0 |
| Reset | registers take the workbook reset values; asynchronous assertion, release synchronous to `i_clk_apb` |

## 12. Error handling and recovery

| Error ID | Detection condition | Observable response/status | Interrupt | Clear/recovery | Reset behavior |
|---|---|---|---|---|---|
| ERR-001 | Capture strobe with FIFO full | Word dropped | `gpio_sraw.cap_ovf` → `o_int_sys` | Write 1; raise DMA priority or FIFO depth | cleared |
| ERR-002 | Capture strobe while the previous strobe is in the delay pipeline | Word dropped | `gpio_sraw.cap_err` | Write 1; reduce `dly` or the strobe rate | cleared |
| ERR-003 | Output trigger while a request is pending | Trigger dropped | `gpio_sraw.dout_mis` | Write 1; slow the timer | cleared |
| ERR-004 | Pin DMA edge while channel K is pending | Edge dropped | `gpio_sraw.pdK_miss` | Write 1 | cleared |
| ERR-005 | Write that changes a locked bit, or `gpio_lock_set` without key | Bits restored or write ignored | `gpio_sraw.lck_viol` | Write 1; fix firmware | cleared, lock released |
| ERR-006 | APB partial strobe, misaligned or protected access | PSLVERR | none | software retries correctly | N/A: no state is changed |
| ERR-007 | Safe request from the SoC fault logic | Selected pins in their safe state | `gpio_sraw.safe` | Remove the fault; write `gpio_safe_rel` when held | cleared; override off until `gpio_safe_en` is written |
| ERR-008 | Pad level differs from the driven level for len ticks | Pin named in `gpio_ochk_sts` | `gpio_sraw.ochk` | Clear the bits; check the board | cleared |
| ERR-009 | APB check bit with even parity | Access blocked with PSLVERR; `gpio_par_sts` | `gpio_sraw.par_err` | Write 1; requester retries | cleared |
| ERR-010 | Protected register parity differs from the stored parity | none on the pads; configuration may be wrong | `gpio_sraw.cfg_err` | Rewrite the configuration, then write 1 | cleared |
| ERR-011 | Main logic and copy differ | `gpio_sfty_sts.dcls_apb` or `dcls_aon`, alarm wires, safe level | none; alarm wires | Reset the domain, then configure again; a clear alone is enough after a transient that left no state | cleared by the reset of the domain |
| ERR-012 | The two reset synchronizers of a domain differ | `rst_apb` or `rst_aon`, alarm wires, safe level. At level 1 a permanently active reset of the main logic also clears the safe settings, so the pads go to high impedance; level 2 keeps the safe level through the second path | none; alarm wires | Reset the domain; permanent fault: replace the part | cleared by the reset of the domain |
| ERR-013 | The two synchronizers of a watched bit differ | `sync_apb` or `sync_aon`, alarm wires, safe level; the logic keeps the old level | none; alarm wires | Clear with the key | cleared by the reset of the domain |
| ERR-014 | A watched pad or alternate input has a wrong level | `mon_pad` or `mon_alt`, alarm wires, safe level | none; alarm wires | Clear with the key | cleared by the reset of the domain |
| ERR-015 | A request synchronizer of the safe state differs from the majority, or the two hold flags differ (level 1 and 2) | `safe_dup`, alarm wires, safe level | none; alarm wires | Reset the APB domain | cleared by the reset of the domain |
| ERR-016 | ERR-008 on a watched pin, or ERR-010, with a safety level | `ochk` or `cchk` besides the bits of ERR-008 and ERR-010, alarm wires, safe level | none; alarm wires | As ERR-008 and ERR-010, then clear with the key | cleared by the reset of the domain |
| ERR-017 | ERR-009 with a safety level | `par` besides the bits of ERR-009, alarm wires; no safe level (DEC-035) | none; alarm wires | As ERR-009, then clear with the key | cleared by the reset of the domain |

Simultaneous errors set their own bits; there is no precedence between bits.

## 13. Performance, power, and area

| Metric ID | Metric | Target / limit | Conditions | Measurement method | Hard / goal |
|---|---|---|---|---|---|
| PPA-001 | Maximum frequency | CLK-APB 500 MHz, CLK-AON 100 MHz | worst corner of the target library | STA | Hard |
| PPA-002 | Area | below 18 kGE for CFG-FULL at 8 pins (15 kGE before FEAT-017 to FEAT-024); below 6 kGE for CFG-BASE | NAND2-equivalent | Synthesis | Goal |
| PPA-003 | Sleep power | AON domain only toggles; no APB-domain activity while `i_clk_apb` is stopped | AON 32.768 kHz | Power analysis | Goal |
| PERF-001 | Pin event latency | 4 AON + 4 APB cycles to `gpio_irq_raw`, +1 to `o_int_pin` | debounce off | Simulation | Hard |
| PERF-002 | Capture throughput | one word per 3 APB cycles plus DMA latency | DMA acknowledge in 1 cycle | Simulation | Goal |

### 13.1 Frequency and combinational logic depth targets

| Target ID | Clock domain | Target frequency (period) | Hard / goal | Usable logic time per stage | Maximum combinational depth per register-to-register stage | Input and output logic budget | Technology basis | Source |
|---|---|---|---|---|---|---|---|---|
| FREQ-001 | CLK-APB | 500 MHz (2.0 ns) | Hard | about 1.5 ns (2.0 ns minus 25 percent for clock-to-Q, setup and uncertainty) | 30 FO4 | 40 percent of the period for logic before the first and after the last register on APB inputs and DMA acknowledges; outputs are flop outputs | Technology-independent FO4; 30 FO4 fit 1.5 ns at FO4 up to 50 ps | User answer 2026-12-22 (frequency); ASM-002 (depth) |
| FREQ-002 | CLK-AON | 100 MHz (10 ns) | Hard | about 7.5 ns | 60 FO4 | Pad inputs go straight to synchronizers | Technology-independent FO4 | User answer 2026-12-22 (frequency); ASM-002 (depth) |

### 13.2 Deep combinational paths and architecture decisions

| Path ID | Block / function | Start register -> end register | Estimated depth (method) | Target | Decision | Latency or interface impact | Requirement |
|---|---|---|---|---|---|---|---|
| DP-001 | u_csr read data mux | APB address flops -> `o_apb_prdata` flops | about 22 FO4: 16-bit decode 8 FO4 plus a 64-way 32-bit mux tree 14 FO4 | FREQ-001 | meets target; generator samples read data in the wait-state cycle | none | REQ-IF-001 |
| DP-002 | u_ctrl edge counter | `gpio_ecnt_i` -> same | about 16 FO4: 4-byte carry-select incrementer 12 FO4 plus load mux 4 FO4 | FREQ-001 | meets target; the RTL uses a carry-select incrementer (DEC-021), measured 25 generic gate levels for the whole design | none | REQ-FUNC-011 |
| DP-003 | u_ctrl pattern match | `w_lvl_apb` flops -> `gpio_sraw.pmK` | about 12 FO4: XNOR, 32-input AND/OR tree 8 FO4, edge detect | FREQ-001 | meets target | none | REQ-FUNC-015 |
| DP-004 | u_ctrl output merge | write event flop -> `gpio_out` | about 10 FO4: 4-way merge and hardware-load mux | FREQ-001 | meets target | none | REQ-FUNC-002 |
| DP-005 | u_ctrl interrupt OR | `o_int_pin` flops -> `o_int_gpio` | 5 FO4 (32-input OR) | FREQ-001 output budget | meets target | none | REQ-FUNC-008 |
| DP-006 | u_cap FIFO head mux | read pointer -> `gpio_cap_data` in the CSR read mux | about 8 FO4 (16-way mux) plus DP-001 | FREQ-001 | the head mux is registered as a status input; meets target | none | REQ-FUNC-016 |
| DP-007 | u_aon debounce | stable counter -> same | about 10 FO4 (4-bit compare and increment, 20-bit prescaler decrement 14 FO4) | FREQ-002 | meets target | none | REQ-FUNC-012 |
| DP-008 | u_bus parity check | APB inputs -> u_csr setup sampling | about 12 FO4: 8-input XOR per byte 6 FO4, OR of 9 error bits 3 FO4, select gating 2 FO4 | FREQ-001 input budget (40 percent, about 16 FO4) | meets target; blocks the CSR select in the setup cycle | none | REQ-IF-006 |
| DP-009 | u_pad pad selection | selection copy and GPIO pad flops -> `o_pad_*` | about 6 FO4: 3-way mux and safe override | FREQ-001 output budget | flop outputs plus a small mux; alternate and safe paths are feedthroughs constrained by the SoC (EXC-004, EXC-005) | none | REQ-FUNC-021, REQ-FUNC-023 |
| DP-010 | u_pad configuration check | protected register flops -> stored parity compare | about 10 FO4: 32-input XOR tree and compare | FREQ-001 | meets target | none | REQ-FUNC-026 |
| DP-011 | u_alarm and u_pad, test injection of the loopback check (safety level 1 and 2) | alarm flops -> `o_force_s` -> pad enable -> lowest watched pin -> mismatch counter flops | measured 30 generic gate levels at 32 pins and level 2 (47 with the carry chain that selected the lowest pin before DEC-044) | FREQ-001 | meets the target with no margin at 32 pins; the lowest pin is selected in two stages (DEC-044); logic must not be added to this path | none | REQ-FUNC-033 |

### 13.3 Measured area and depth

Yosys with generic gates, `VLSIT_SYNTHESIS` branch, 2026-12-28. The area is in NAND2 equivalents and the depth is the longest register-to-register path in generic gate levels. Both are early estimates and not results of the target library or of STA. The level 0 row was measured before the fixes of BUG-015 to BUG-017, which do not change level 0 (formal equivalence at 8 pins). The areas of levels 1 and 2 were measured before the fix of BUG-018, which makes the pad module 12 cells smaller at 32 pins and level 2 (4 045 to 4 033); the depth at 32 pins was measured with this fix. The fixes of BUG-022 to BUG-024 were measured on 2026-12-30 against the RTL before them, with the netlist flow of the fault injection: at 32 pins 55 more cells and 33 more flops at level 1, 50 more cells and 21 more flops at level 2; the areas in the table do not contain them. The depths in the table are those after these fixes.

| `PARA_ASIL_TARGET` | Area at 32 pins | Flops at 32 pins | Depth at 8 pins | Depth at 32 pins | Limit |
|---|---|---|---|---|---|
| 0 | 66 699 GE | 4 516 | 25 | not measured | 30 |
| 1 (ASIL B) | 168 401 GE | 13 431 | 25 | 28 | 30 |
| 2 (ASIL D) | 172 087 GE | 13 651 | 25 | 30, no margin (DP-011) | 30 |

## 14. RTL implementation contract

### 14.1 Required coding baseline

The VLSIT RTL Design Rules v2 (REF-003) are the mandatory RTL coding authority; no project-local exception is allowed. Parameters are `parameter logic [31:0] PARA_*` with the three PAR-02 comment lines; derived values are `LPARA_*`. Every CDC uses `m_vlsit_afifo_cell_sync`; every reset release uses `m_vlsit_rst_sync`; tie cells use `m_vlsit_tie`. Each RTL file header contains Project, Author (the name of the RTL designer, user), AI Flow, AI Flow Page, Date and Description. The remainder or wrap behaviors of section 9 are implemented by dropping the carry of power-of-two widths; no `%` operator is used.

### 14.2 RTL hierarchy

| Module | Responsibility | Parent / instance | Clock/reset domains | Interface | Source | Module specification |
|---|---|---|---|---|---|---|
| m_gpio_top | Structural IP top: parameters, instances and interconnect, with the generate branch of the safety level | none | both | all ports of 6.2 | top | N/A: described by this file |
| m_vlsit_csr_gpio | APB slave and registers | m_gpio_core / u_csr | CLK-APB | APB, fields, sideband | generated | [VLSIT_GPIO_CSR.xlsx](VLSIT_GPIO_CSR.xlsx) |
| m_gpio_aon | AON input path, debounce, wake-up | m_gpio_top / u_aon | CLK-AON, CDC to CLK-APB | pads, levels, wake | new | [M01](modules/M01_m_gpio_aon.md) |
| m_gpio_ctrl | APB-domain pin logic: readback, events, interrupts, outputs, lock, counters, pattern match, events, output and pin DMA | m_gpio_core / u_ctrl | CLK-APB | CSR fields, pads, interrupts, DMA | new | [M02](modules/M02_m_gpio_ctrl.md) |
| m_gpio_cap | Capture strobe, delay, FIFO | m_gpio_core / u_cap (generated when PARA_CAP_EN = 1) | CLK-APB | strobe, capture CSR fields, DMA | new | [M03](modules/M03_m_gpio_cap.md) |
| m_gpio_hs | 4-phase DMA requester (FSM hs) | u_cap / u_hs; u_ctrl / u_hs_out, u_hs_pin_0, u_hs_pin_1 | CLK-APB | pending, request, acknowledge | new | [M04](modules/M04_m_gpio_hs.md) |
| m_gpio_pad | Pad source selection, alternate inputs, safe state, loopback check, configuration check | m_gpio_top / u_pad | CLK-APB, clockless safe path | GPIO pad values, alternate pins, safe request, fields, pads | new | [M05](modules/M05_m_gpio_pad.md) |
| m_gpio_rst_lvl | Delayed AON reset of the level path (DEC-031) | m_gpio_top / u_rst_lvl | CLK-AON | AON reset, reset pin, scan mode; level path reset | new | [M06](modules/M06_m_gpio_rst_lvl.md) |
| m_gpio_core | Register-clock core: registers, pin control, capture, tie cells, agreement of the synchronizers | m_gpio_top / u_core, u_dont_touch_core_r (level 1 and 2) | CLK-APB | checked APB, synchronized levels, fields to u_pad and u_aon | new | [M07](modules/M07_m_gpio_core.md) |
| m_gpio_sync | Synchronizer bank with optional second synchronizer and difference check | m_gpio_top / u_sync_apb, u_sync_lvl, u_sync_wake | destination clock | asynchronous levels, synchronized levels, error | new | [M08](modules/M08_m_gpio_sync.md) |
| m_gpio_dcls | Lockstep support of one clock domain | m_gpio_top / u_dcls_core, u_dcls_aon (level 1 and 2) | CLK-APB or CLK-AON | input and output bundles, resets, errors | new | [M09](modules/M09_m_gpio_dcls.md) |
| m_gpio_bus | APB5 parity check, access blocking, response parity | m_gpio_top / u_bus, u_dont_touch_bus_r (level 2) | CLK-APB | APB with check signals, checked select, status | new | [M10](modules/M10_m_gpio_bus.md) |
| m_gpio_mon | Pad monitor and alternate input check | m_gpio_top / u_mon (level 1 and 2) | CLK-APB | settings, alternate functions, pads, errors | new | [M11](modules/M11_m_gpio_mon.md) |
| m_gpio_alarm | Alarm bits, alarm outputs, safe level request, clear and test handshake | m_gpio_top / u_alarm (level 1 and 2) | CLK-APB, CLK-AON | errors, clear, injection, alarm wires, status | new | [M12](modules/M12_m_gpio_alarm.md) |
| m_vlsit_afifo_cell_sync | 1-bit synchronizer cell of the 000_Common library (types DFF2, SYNC2, SYNC3; `VLSIT_SYNTHESIS` branch and metastability model), one instance per bit in a generate loop; PARA_SYNC_STAGES 2 or 3 selects SYNC2 or SYNC3 | several | destination clock | 1 bit | reused | 000_Common `rtl_lib` (DEP-002, DEC-014) |
| m_vlsit_rst_sync | Reset synchronizer | m_gpio_top / u_rst_sync_apb, u_rst_sync_aon, u_rst_sync_hs (clear ready flag, asserted by either reset) | per domain | reset | reused | SoC library documentation (DEP-002) |
| m_vlsit_tie | Tie cells | m_gpio_top / u_dont_touch_tie_* | none | constants | reused | SoC library documentation (DEP-002) |

Why each separate module: `m_gpio_core` and `m_gpio_bus` are built twice with a safety level; `m_gpio_sync` keeps every synchronizer outside the compared logic and is used three times; `m_gpio_dcls` is used for two clock domains; `m_gpio_mon` and `m_gpio_alarm` exist only with a safety level and must be independent of the logic they check; `m_vlsit_csr_gpio` is generated; `m_gpio_aon` holds the AON-domain function and, with its reset delay `m_gpio_rst_lvl`, may sit in an always-on power domain; `m_gpio_ctrl` holds all APB-domain pin logic (estimated above 200 lines, ten function blocks); `m_gpio_cap` is optional and parameterized by three parameters (estimated about 180 lines, kept separate because it is absent in most configurations and owns its own FIFO); `m_gpio_hs` is shared by four instances in two modules; `m_gpio_rst_lvl` holds the reset delay and its scan bypass, because the top holds connections and instances only and `m_gpio_aon` uses its resets without producing them (DEC-031); `m_gpio_pad` holds the pad-boundary logic added with FEAT-017 to FEAT-023 (estimated about 300 lines, six function blocks) because `m_gpio_ctrl` already has ten function blocks and the pad boundary carries the combinational feedthrough paths that the SoC constrains separately (DEC-009). The APB parity check (about 120 lines) is a function block of `m_gpio_top`, where the APB ports are. The library wrappers are technology boundaries.

### 14.3 Synthesis assumptions

| Item | Value / source |
|---|---|
| Top / source file list | `rtl/filelist.f` of release 2.0 (to be written) |
| Frontend version and options | Yosys of OSS CAD Suite 2026-12-20 for checks; production synthesis tool of the SoC |
| Parameters/configuration | CFG-FULL, CFG-BASE, CFG-MCU32, CFG-CAM16, CFG-MIN1, CFG-SAFE16, CFG-ASILB, CFG-ASILD, CFG-ASILD32, CFG-ASILB1 |
| Libraries/corners | SoC library, worst corner (DEP-002) |
| Memory flow | Flip-flop FIFO; no memory macro |
| Preserved instances | Every instance named `u_dont_touch_*` keeps its logic; synthesis must not merge a copy with the main logic, a second synchronizer with the first one, or the two flops of an alarm bit (ASM-016) |
| Lint rule configuration | VLSIT rule checker and Verilator lint |

## 15. Verification specification

### 15.1 Scope and strategy

Block-level simulation of `m_gpio_top` in the configurations of section 4 with an APB bus functional model, pad drivers, a DMA responder and a reference model; formal properties for FSM hs, open-drain and the lock; CDC and RDC analysis; lint and synthesis checks. Seeds are recorded per run. The release 1.x verification environment under `verification/` does not apply to release 2.0 (DEC-006).

### 15.2 Requirement-based test plan

| Test ID | Requirements | Scenario / stimulus | Expected result | Test type | Configuration |
|---|---|---|---|---|---|
| TEST-001 | REQ-REG-001, REQ-REG-002, REQ-IF-001 | Read every register after reset; write and read back; error accesses | Workbook values; PSLVERR cases of 11.4 | Directed | all |
| TEST-002 | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-003 | Set, clear, toggle, masked writes; open-drain | Pad outputs of OP-001 and OP-002 | Directed and random | CFG-FULL, CFG-MCU32 |
| TEST-003 | REQ-FUNC-004, REQ-FUNC-005 | Readback with and without synchronizer; 1-cycle AON glitch | Latencies of OP-003; glitch rejected | Directed | CFG-FULL |
| TEST-004 | REQ-FUNC-006 to REQ-FUNC-009 | Five trigger types, detect enable, mask, injection | Raw, status and outputs of OP-005 | Directed and random | all |
| TEST-005 | REQ-FUNC-010 | Every system event with enable, injection and clear | `o_int_sys` behavior | Directed | CFG-FULL |
| TEST-006 | REQ-FUNC-011 | Counting both edges; clear during increment; wrap | count and wrap | Directed | CFG-FULL, CFG-MCU32 |
| TEST-007 | REQ-FUNC-012 | Bounce bursts shorter and longer than len ticks | one change accepted | Directed | CFG-FULL |
| TEST-008 | REQ-FUNC-013, REQ-CLK-003 | Wake edge with `i_clk_apb` stopped; clear handshake; second clear write during and after the first | `o_int_wake` set and cleared; the write during the first clear is ignored, the one after it works | Directed | CFG-FULL |
| TEST-009 | REQ-FUNC-014 | Events with interrupt masked | one pulse per event | Directed | CFG-FULL |
| TEST-010 | REQ-FUNC-015 | AND and OR patterns entering and leaving | one event per entry | Directed and random | CFG-FULL, CFG-MCU32 |
| TEST-011 | REQ-FUNC-016, REQ-FUNC-017, REQ-IF-002, REQ-IF-003 | Strobe streams with DMA delays; overflow; pipeline error | words in order; flags | Directed and random | CFG-FULL, CFG-CAM16 |
| TEST-012 | REQ-FUNC-018, REQ-IF-004 | Free and triggered output DMA; missed trigger | masked updates; flag | Directed | CFG-FULL |
| TEST-013 | REQ-FUNC-019, REQ-IF-005 | Pin DMA edges with slow acknowledge | requests; miss flags | Directed | CFG-FULL, CFG-CAM16 |
| TEST-014 | REQ-FUNC-020 | Lock sequence, violation, wrong order | lock state; restore; flag | Directed | CFG-FULL |
| TEST-015 | REQ-RESET-001, REQ-RESET-002 | Reset with pads high; AON-only and APB-only resets | no event and no wake status before valid, also with debounce on and with AON-only resets next to an APB clock edge; reset values | Directed | all |
| TEST-016 | REQ-PARAM-001, REQ-PARAM-002, REQ-PARAM-003 | Elaborate all configurations and illegal ones | ports, tie-offs, elaboration stop | Elaboration and smoke | all |
| TEST-017 | REQ-CLK-001, REQ-CLK-002 | Clock ratio sweep; CDC tool run | no lost level; clean CDC | Simulation, CDC | CFG-FULL |
| TEST-018 | REQ-PPA-001 | Synthesis and STA at 500 MHz / 100 MHz | timing met | STA | CFG-FULL, CFG-MCU32 |
| TEST-019 | REQ-DFT-001 | Scan insertion check | all flops scannable | DFT rule check | CFG-FULL |
| TEST-020 | REQ-FUNC-021, REQ-FUNC-022 | Hand pins to alternate functions 0 and 1 and back; idle levels | pad source and alternate inputs of OP-015 and OP-016 | Directed | CFG-FULL, CFG-MCU32 |
| TEST-021 | REQ-PARAM-005 | Reset with non-zero boot parameters; read the fields after release | pads at boot values during and after reset; fields equal the parameters | Directed | CFG-SAFE16 |
| TEST-022 | REQ-PARAM-004, REQ-PARAM-006 | Events, debounce and counts on pins inside and outside the masks; latency with 3 synchronizer flops | no logic outside the masks; latencies + 1 | Directed | CFG-SAFE16 |
| TEST-023 | REQ-FUNC-023, REQ-FUNC-024, REQ-FUNC-020 | Safe request with the APB clock stopped; hold and release; short pulse; lock of safe settings | override, hold, release rule | Directed | CFG-FULL, CFG-SAFE16 |
| TEST-024 | REQ-FUNC-025 | Pad forced against the driven level for shorter and longer than the filter; level changes during the count | one report after len ticks; restart on change | Directed | CFG-FULL |
| TEST-025 | REQ-IF-006, REQ-IF-007 | Single-bit errors on every check input in setup and idle; read with injection | access blocked, PSLVERR, status; response parity | Directed and random | CFG-FULL, CFG-SAFE16 |
| TEST-026 | REQ-FUNC-026 | Legal writes, lock restores and boot load without error; injection; forced flop flip | error only on illegal change | Directed | CFG-FULL |
| TEST-027 | REQ-FUNC-030 to REQ-FUNC-033, REQ-PARAM-007 | Every detector injected with and without the key; status, clear and alarm wires; alarm of the always-on detectors with the APB clock stopped | one alarm for each injection with the key, none without | Directed | CFG-ASILB, CFG-ASILD, CFG-ASILD32, CFG-ASILB1 |
| TEST-028 | REQ-FUNC-027 to REQ-FUNC-034 | One fault forced into the main logic, the copy, a synchronizer, a reset, a pad path and each safe path | the right alarm and the safe level | Directed | as TEST-027 |
| TEST-029 | REQ-FUNC-027 to REQ-FUNC-031 | Clock and reset phases, reset of one domain, sleep, random synchronizer behavior, pins at their highest allowed rates | no alarm without a fault | Directed and random | as TEST-027 |
| TEST-030 | REQ-FUNC-027 to REQ-FUNC-031 | Mixed random load of all functions with all pins watched; also the stimulus of the fault injection campaign | reference model matches, no alarm | Random | as TEST-027 |
| TEST-031 | REQ-FUNC-024, REQ-FUNC-029, REQ-FUNC-033, REQ-FUNC-034 | Request, latch setting and release write moved past each other cycle by cycle; clear during a short reset of CLK-APB | no alarm without a fault, both hold flags equal, no clear lost | Directed | as TEST-027 |
| TEST-032 | REQ-FUNC-013, REQ-FUNC-024, REQ-FUNC-034 | One flop of a request synchronizer, of a hold flag or of the clear ready flag flipped; each request synchronizer held at 0 and at 1; shortest request with one synchronizer held at 0 | no change of a pin or an alarm; a request is latched and a wake clear works, or an alarm comes | Directed | as TEST-027 |

### 15.3 Assertions and coverage

| Property / coverage ID | Intent | Requirements | Checker / source set | Acceptance criterion |
|---|---|---|---|---|
| SVA-001 | Request never rises while acknowledge is high | REQ-IF-002 | verification | proven for all `m_gpio_hs` |
| SVA-002 | Open-drain pin never driven high | REQ-FUNC-003 | verification | proven |
| SVA-003 | Locked `o_pad_oe` bit never changes | REQ-FUNC-020 | verification | proven |
| SVA-004 | FIFO count within 0 to PARA_CAP_DEPTH | REQ-FUNC-016 | verification | proven |
| SVA-005 | Safe-enabled pin shows its safe state whenever the request or hold is active | REQ-FUNC-023 | verification | proven |
| SVA-006 | An access with a setup-phase parity error never selects u_csr | REQ-IF-006 | verification | proven |
| SVA-007 | Response check bits always have odd parity outside injection | REQ-IF-007 | verification | proven |
| SVA-008 | The two synchronizers of a bit never differ long enough for an alarm without a fault, and a stuck one is reported | REQ-FUNC-030 | verification (SFS-001 to SFS-003) | proven |
| SVA-009 | The copy starts exactly 2 cycles after the main logic for every release order, every flipped output is reported, and the compare watchdog is quiet without a fault and reports a stuck reset of the copy within 18 cycles | REQ-FUNC-027 to REQ-FUNC-029 | verification (SFD-001 to SFD-004) | proven |
| SVA-010 | Each safe path alone brings a pin to its safe state; without a request neither acts; the second hold flag follows its rules, and a lasting difference of the two paths is reported | REQ-FUNC-034 | verification (SFP-001 to SFP-008) | proven |
| COV-001 | Every trigger type x detect enable x mask | REQ-FUNC-006 to REQ-FUNC-009 | verification | 100 percent |
| COV-002 | Every system event set and cleared | REQ-FUNC-010 | verification | 100 percent |
| COV-003 | Every pad source (GPIO, function 0, function 1, safe) x drive type | REQ-FUNC-021, REQ-FUNC-023 | verification | 100 percent |
| COV-004 | Every APB check group with an error in setup and outside a transfer | REQ-IF-006 | verification | 100 percent |

### 15.4 Formal, CDC, and RDC

| Analysis | Scope | Assumptions / constraints | Evaluation method |
|---|---|---|---|
| Formal | `m_gpio_hs`, open-drain, lock, safe override, APB parity blocking, doubled synchronizers, lockstep start, two safe paths | acknowledge synchronous | bounded proof depth 30, then full proof |
| CDC / RDC | CDC-001 to CDC-016, FT-001, two resets, `i_safe_req` | CDC-005 and the FT-001 selection waived as static with the 11.2 rules | CDC tool report reviewed |

## 16. DFT and testability

| Topic | Requirement / decision |
|---|---|
| Scan architecture and scan eligibility | All flops scannable; the FIFO data flops are scannable |
| Scan/test clocks, controls, reset behavior | `i_dft_scan_mode` bypasses `m_vlsit_rst_sync` so resets are controllable; in scan mode the SoC supplies the scan clock on both `i_clk_apb` and `i_clk_aon` and holds `i_safe_req` at 0 |
| Test-mode entry/exit and safe state | Pads keep `o_pad_oe` from scan flops; the SoC pad ring forces safe pad states in test |
| MBIST, memory repair, LBIST | N/A: no memory macro |
| Test access, wrappers, test points | none |
| Clock-gating test enable | N/A: no clock gating inside the IP |
| ATPG constraints and exclusions | Synchronizer first stages are excluded from at-speed capture across domains |
| DFT insertion architecture and generated test artifacts | SoC flow |

## 17. Physical design and timing integration

### 17.1 Timing constraints and budgets

The IP delivers `syn/gpio.sdc` (to be written with the RTL). The SoC supplies clock sources, I/O delays of pads and DMA.

#### 17.1.1 Clock and analysis scenarios

| Clock ID | Port / source object | Primary/generated and master | Period, waveform, phase / ratio | Latency / uncertainty / transition | Clock group / mode | Constraint source |
|---|---|---|---|---|---|---|
| CLK-APB | i_clk_apb | primary | 2.0 ns, 50 percent | SoC | asynchronous to CLK-AON | syn/gpio.sdc |
| CLK-AON | i_clk_aon | primary | 10 ns (fastest), 50 percent | SoC | asynchronous to CLK-APB | syn/gpio.sdc |

#### 17.1.2 Interface timing budgets

| Interface / port group | Direction | Reference clock | External min / max delay | Input transition / output load | IP timing budget | Mode / condition | Constraint source |
|---|---|---|---|---|---|---|---|
| APB inputs | Input | CLK-APB | max 60 percent of the period | SoC | 40 percent | run | syn/gpio.sdc |
| APB outputs, interrupts, events, DMA requests | Output | CLK-APB | flop outputs | SoC | clock-to-Q only | run | syn/gpio.sdc |
| DMA acknowledges, `i_dout_trig` | Input | CLK-APB | max 60 percent | SoC | 40 percent | run | syn/gpio.sdc |
| `i_pad_in`, `i_cap_strb`, `i_safe_req` | Input | async | none | SoC | synchronizer; `i_safe_req` also combinational to the pads (EXC-004) | all | syn/gpio.sdc |
| `i_altK_out`, `i_altK_oe` to `o_pad_*`; `i_pad_in` to `o_altK_in` | Feedthrough | peripheral clock | SoC | SoC | combinational mux (EXC-005) | all | syn/gpio.sdc |
| APB check signals | Input / output | CLK-APB | as APB inputs and outputs | SoC | inputs inside the 40 percent budget (DP-008); outputs one XOR level after flops | run | syn/gpio.sdc |

#### 17.1.3 Timing exception inventory

| Exception ID | Type / SDC command | From | Through | To | Value and setup/hold/min/max meaning | Mode / condition | Technical rationale |
|---|---|---|---|---|---|---|---|
| EXC-001 | set_clock_groups -asynchronous | CLK-APB | - | CLK-AON | no timing between the groups | all | Crossings use CDC-001 to CDC-016 |
| EXC-002 | set_max_delay -datapath_only | `i_pad_in`, `i_cap_strb` | - | first synchronizer flops | one destination period | all | Bounds skew between bits of asynchronous inputs |
| EXC-003 | set_max_delay -datapath_only | CDC-004 mask flops | - | first flops of the mask synchronizers | one CLK-AON period | all | A mask bit must arrive at most one cycle after the request toggle |
| EXC-004 | set_max_delay (combinational) | `i_safe_req` | u_pad override | `o_pad_out`, `o_pad_oe` | SoC budget, for example 2 ns | all | Clockless safe path (REQ-FUNC-023) |
| EXC-005 | set_max_delay (feedthrough) | `i_altK_out`, `i_altK_oe`, `i_pad_in` | u_pad mux | `o_pad_*`, `o_altK_in` | budget of the peripheral clock domain, set by the SoC | all | Alternate-function feedthrough (FT-001) |

### 17.2 Physical assumptions

| Topic | Requirement / assumption |
|---|---|
| Hard/memory macros and views | none |
| Floorplan, placement region, pin placement | Place `m_gpio_aon` and `m_gpio_rst_lvl` in the always-on region when the SoC uses one |
| Utilization/congestion target | SoC default |
| Power intent, clock/reset trees | 2 clock trees, 2 reset trees |
| High-fanout controls, physical-only cells | `i_dft_scan_mode` |
| ECO/spare cells | Tie cells of `gpio_version` allow a metal-only version change |
| Extraction and timing-analysis corners | SoC |
| Delivery form: RTL/netlist/hardened layout | Soft RTL |

## 18. Security, safety, and reliability

| Topic | Requirement / rationale | Verification method / expected behavior |
|---|---|---|
| Security boundary and threat assumptions | Firmware faults and non-secure masters | Lock test, protection test |
| Access control / privilege | Optional PPROT[1] check of the CSR | TEST-001 |
| Secure clearing / zeroization | N/A: the IP stores no secret | none |
| Information leakage / side channels | N/A: pin levels are public | none |
| ECC/parity and fault detection | APB5 interface parity (FEAT-022), configuration parity of the pad configuration registers (FEAT-023), output loopback check (FEAT-021); with a safety level also lockstep, doubled synchronizers and pad monitor (FEAT-025); no ECC on data registers (DEC-004) | TEST-024 to TEST-030 |
| Safety goal / integrity level | Assumed goals of a safety element out of context, assumed fault tolerant time interval 10 ms: SG-01 no wrong output, SG-02 the safe state is reached and kept, SG-03 no wrong input data, SG-04 no lost, late or false event. `PARA_ASIL_TARGET` = 2 is built for ASIL D and 1 for ASIL B; 0 has no assigned level. The metrics of version 0.5, based on the built RTL, are in [ASIL B](../../safety/asil_b/gpio_asil_b_safety_spec.md) and [ASIL D](../../safety/asil_d/gpio_asil_d_safety_spec.md); the conditions of use are in the safety manuals for [ASIL B](../../safety/asil_b/gpio_asil_b_safety_manual.md) and [ASIL D](../../safety/asil_d/gpio_asil_d_safety_manual.md); the fault injection results are in `../../verification_v2/dv_spec.md` section 6.5. Evidence level: estimate. ASIL B result (level 1), weakest goal: single-point fault metric 99.36 % permanent and 99.24 % transient, latent fault metric 93.39 %; section 18.1 shows level 2 | TEST-027 to TEST-030, fault injection |
| Diagnostics, fail-safe state, recovery | Error flags of section 12; clockless safe state with hold (FEAT-020); reset releases the lock | TEST-005, TEST-023 |

<!-- VLSIT_SAFETY_START model=../../safety/asil_d/gpio_asil_d_safety.json sha256=709b32d3b411712b239e1725b099e995e693e2612ce569a5de65a5fd7826cdb4 -->
### 18.1 Functional safety analysis

Generated by `vlsit_safety_link.py` from the safety model; change the model, not this subsection. Target **ASIL D**, selected configuration **CFG-D As built, level 2**, evidence level **ESTIMATE**.

The values are estimates from assumed sizes, failure rates or coverages. They support the choice of the architecture and are not evidence for a sign-off.

| Configuration | SPFM permanent | SPFM transient | LFM | PMHF (FIT) | Area | Result | Failed gates |
|---|---|---|---|---|---|---|---|
| CFG-0 No mechanism | 30.91 % | 26.89 % | 82.82 % | 2.1344 | 0.00 % | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF |
| CFG-1 PARA_ASIL_TARGET = 0 | 30.91 % | 26.89 % | 90.21 % | 2.1344 | 0.00 % | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF |
| CFG-D As built, level 2 (selected) | 99.44 % | 99.27 % | 93.44 % | 0.0539 | 121.98 % | PASS (estimate) | none |
| CFG-DN As built, SoC part missing | 99.44 % | 99.27 % | 70.44 % | 0.0539 | 121.98 % | FAIL (estimate) | LFM |

SPFM is the single-point fault metric, LFM the latent fault metric, PMHF the probabilistic metric for random hardware failures.

| Safety goal | Text | Safe state | FTTI (ms) |
|---|---|---|---|
| SG-01 | The GPIO shall not drive a pin with a wrong level, direction or source without an indication. | Safety pins at the programmed safe level, alarm raised | 10 |
| SG-02 | The GPIO shall not fail to reach or hold the safe level on request, or release it early, without an indication. | Safety pins at the programmed safe level, alarm raised | 10 |
| SG-03 | The GPIO shall not deliver a wrong pin level, captured word or edge count without an indication. | Alarm raised, data treated as invalid | 10 |
| SG-04 | The GPIO shall not lose, delay or falsely create an enabled event without an indication. | Alarm raised | 10 |

| Mechanism | Name | Protects | Hardware | Alarm | Error injection by software | Hardware safety requirement | HDS requirement |
|---|---|---|---|---|---|---|---|
| SM-01 | APB interface parity | latent faults only | no block of its own | error answer, gpio_sraw.par_err, gpio_sfty_sts bit 11 | gpio_sfty_inj.det = 11 (implemented) | HSR-01, HSR-21 | REQ-FUNC-033, REQ-IF-006 |
| SM-02 | Configuration parity | Pad mux and checks, u_csr | no block of its own | gpio_sraw, and gpio_sfty_sts bit 10 with the safe level | gpio_cchk_ctrl.inj (implemented) | HSR-02, HSR-20 | REQ-FUNC-020, REQ-FUNC-026 |
| SM-03 | Output loopback check | Pad mux and checks | no block of its own | gpio_sraw, and gpio_sfty_sts bit 9 with the safe level | gpio_sfty_inj.det = 9 (implemented) | HSR-03, HSR-21 | REQ-FUNC-025, REQ-FUNC-033 |
| SM-04 | Pin lock with restore | u_csr, u_ctrl and agreement logic | no block of its own | gpio_sraw.lck_viol to o_int_sys, maskable | a write that changes a locked bit (implemented) | HSR-04, HSR-20 | REQ-FUNC-020, REQ-FUNC-026 |
| SM-05 | Hardware safe state | latent faults only | no block of its own | gpio_sraw.safe | not applicable | HSR-05 | REQ-FUNC-023 |
| SM-07 | Register and control lockstep (DCLS) | Bus reset synchronizer of the copies, Reset synchronizers, u_cap, u_csr, u_ctrl and agreement logic | Core copy, Bus reset synchronizer of the copies, u_dcls_core | alarm block, safe level on the safety pins | gpio_sfty_inj.det = 0 (implemented) | HSR-07, HSR-21 | REQ-FUNC-027, REQ-FUNC-033 |
| SM-08 | Always-on lockstep (DCLS) | Reset synchronizers, u_aon | AON copy, u_dcls_aon | alarm block | gpio_sfty_inj.det = 1 (implemented) | HSR-08, HSR-21 | REQ-FUNC-028, REQ-FUNC-033 |
| SM-09 | Pad output monitor | Pad mux and checks, Second safe-state path | u_mon | alarm block, safe level on the safety pins | gpio_sfty_inj.det = 6 (implemented) | HSR-09, HSR-21 | REQ-FUNC-031, REQ-FUNC-033 |
| SM-10 | Alarm block and error injection | latent faults only | u_alarm | o_safety_alarm_p/n | gpio_sfty_inj.det = 0 to 11 (implemented) | HSR-10, HSR-21 | REQ-FUNC-032, REQ-FUNC-033 |
| SM-11 | Duplicate synchronizers | u_sync_apb, first channel, u_sync_apb, second channel, u_sync_lvl, u_sync_wake, first, u_sync_lvl, u_sync_wake, second | u_sync_apb, second channel, u_sync_lvl, u_sync_wake, second | alarm block | gpio_sfty_inj.det = 4 or 5 (implemented) | HSR-11, HSR-21 | REQ-FUNC-030, REQ-FUNC-033 |
| SM-12 | Bus logic check | Bus logic u_bus | Second bus logic | alarm block | gpio_sfty_inj.det = 0 (implemented) | HSR-12, HSR-21 | REQ-FUNC-027, REQ-FUNC-033 |
| SM-13 | Duplicate safe-state path | Pad mux and checks, Safe request synchronizer, Second safe-state path | Second safe-state path | alarm block, safe level on the safety pins | gpio_sfty_inj.det = 8 (implemented) | HSR-13, HSR-21 | REQ-FUNC-033, REQ-FUNC-034 |
| SM-14 | External clock monitors | latent faults only | no block of its own | SoC alarm, not through the IP | by the integrator (AOU-04) | - | assumption of use AOU-04 |
| SM-15 | External reset monitor | latent faults only | no block of its own | SoC alarm, not through the IP | by the integrator (AOU-05) | - | assumption of use AOU-05 |
| SM-16 | External start-up LBIST | latent faults only | no block of its own | SoC alarm, not through the IP | by the integrator (AOU-06) | - | assumption of use AOU-06 |
| SM-17 | Alternate input gate check | Pad mux and checks | no block of its own | alarm block | gpio_sfty_inj.det = 7 (implemented) | HSR-17, HSR-21 | REQ-FUNC-031, REQ-FUNC-033 |

**Implemented at integration, outside this IP, and credited in the result above:** SM-14 External clock monitors (AOU-04), SM-15 External reset monitor (AOU-05), SM-16 External start-up LBIST (AOU-06). The credit is valid only when the integrator fulfils the named assumption of use. Without it the IP alone has the result FAIL, score 79.6.

| Hardware safety requirement | Text | HDS requirement |
|---|---|---|
| HSR-01 | APB interface parity: Odd parity on request and response; a bad request is blocked with an error answer. Covers the wires between the bus host and the IP. | REQ-IF-006 |
| HSR-02 | Configuration parity: One stored parity bit for each of eight pad setting registers, compared every cycle. | REQ-FUNC-026 |
| HSR-03 | Output loopback check: Compares the synchronized pad level with the output flop for driven GPIO pins. | REQ-FUNC-025 |
| HSR-04 | Pin lock with restore: A locked pin keeps a copy of six settings; a field that differs is restored and reported. | REQ-FUNC-020 |
| HSR-05 | Hardware safe state: i_safe_req forces the selected pins to the programmed level without a clock; an optional flag holds it. It is a reaction and detects nothing. | REQ-FUNC-023 |
| HSR-07 | Register and control lockstep (DCLS): Second copy of u_csr, the control logic and u_cap in the bus clock. Synchronizers stay outside. Inputs of the copy are 2 cycles late; main outputs are delayed only for the compare. The copy has its own reset synchronizer. | REQ-FUNC-027 |
| HSR-08 | Always-on lockstep (DCLS): Second copy of filter, debounce and wake-up in the AON clock, 2 cycles late, behind the synchronizers and with its own reset synchronizer. | REQ-FUNC-028 |
| HSR-09 | Pad output monitor: A second pad mux, fed by the SM-07 copy, gives the expected level and enable; a filtered compare with o_pad_out and o_pad_oe. | REQ-FUNC-031 |
| HSR-10 | Alarm block and error injection: Sticky alarms that software cannot mask, a two-wire output with opposite levels, keyed one-shot injection for every detector, and the automatic safe level on pins with gpio_safe_en. | REQ-FUNC-032 |
| HSR-11 | Duplicate synchronizers: Second synchronizer for each input and crossing bit. The logic takes a new level only when both agree; a lasting difference is an alarm. | REQ-FUNC-030 |
| HSR-12 | Bus logic check: Second copy of the bus parity and response logic with a comparator. | REQ-FUNC-027 |
| HSR-13 | Duplicate safe-state path: Three request synchronizers with a majority vote and two hold flags; one wrong synchronizer changes nothing, a lasting difference is an alarm. A second override brings the pads to the safe level by itself. | REQ-FUNC-034 |
| HSR-17 | Alternate input gate check: Second alternate input gate fed by the SM-07 copy with a filtered compare. | REQ-FUNC-031 |
| HSR-20 | gpio_cchk_ctrl.inj and a write to a locked pin shall make their detector report. | REQ-FUNC-020, REQ-FUNC-026 |
| HSR-21 | gpio_sfty_inj shall inject one error into the chosen detector after a key write, end by itself, and be off after reset. | REQ-FUNC-033 |

Assumptions of use for the integrator:

| ID | Assumption |
|---|---|
| AOU-01 | The goals, the FTTI of 10 ms and the safe states are assumed; the integrator confirms them for the item. An unneeded safe state is an availability problem only. |
| AOU-02 | The failure rates are assumed values, not foundry data, and the GPIO gets 10 % of the item failure budget over 10 000 h. Replace them before any use as evidence. |
| AOU-03 | Detection may use half of the FTTI. The programmed debounce time comes on top, up to about 157 ms. |
| AOU-04 | The SoC monitors both clocks for stop and wrong frequency: coverage 90 %, detection within 1 ms, tested at start-up. |
| AOU-05 | The SoC monitors both reset inputs for an unintended or missing reset: coverage 90 %, detection within 1 ms, tested at start-up. |
| AOU-06 | The SoC runs a logic self-test with at least 90 % stuck-at coverage at each start, before the pins are used. The time between two starts is at most 12 h (assumed, approved 2026-12-29). |
| AOU-07 | The SoC monitors supply and temperature, and scan mode is locked in operation. |
| AOU-08 | Pads, board, sensors and the data of alternate functions are outside; the GPIO is responsible only for their routing. |
| AOU-09 | Pins with a safety function use gpio_sync_en = 1, because the direct readback path cannot be protected. |
| AOU-10 | Software selects each safety pin in gpio_sfty_pin, sets gpio_safe_en for each safety output, locks it, and switches on the loopback check; only this check reaches the pad. |
| AOU-11 | The SoC evaluates both wires of o_safety_alarm_p/n. Each start runs the self-test of all 12 detectors (sequence in section 11.2 of the specification) before the pins are used. |
| AOU-12 | The bus host checks the parity of ready, read data and error answer, and treats a parity error as a safety fault. Not needed for the result at ASIL D. |
| AOU-13 | Synthesis, test insertion and layout keep all instances u_dont_touch_*, and the copies are placed apart from the main logic (specification ASM-016). |
| AOU-14 | A watched pin holds each level for at least 1.5 periods of the slower destination clock, and an alternate function on it holds each level for at least 8 bus cycles (specification ASM-014, ASM-015). |
| AOU-15 | After a real lockstep alarm the SoC resets the domain and configures the GPIO again; a clear alone does not repair two copies that differ. |

Open recommendations:

| ID | Priority | Finding | Change | Status |
|---|---|---|---|---|
| REC-08 | should | The configuration parity loads its reference again after an error, so an error is reported once, and it does not cover gpio_out or the lock copies. | Keep the reference until software writes the register, and add gpio_out. SM-07 makes this unnecessary for ASIL B and D. | proposed |

Details: [Safety model](../../safety/asil_d/gpio_asil_d_safety.json), [Safety specification](../../safety/asil_d/gpio_asil_d_safety_spec.md), [FMEDA workbook](../../safety/asil_d/gpio_asil_d_fmeda.xlsx), [Protection diagrams](../../safety/asil_d/gpio_asil_d_safety.drawio).
<!-- VLSIT_SAFETY_END -->

## 19. Requirement-to-verification traceability

| Requirement ID | RTL module/location | Test/property | Verification method / analysis | Configuration |
|---|---|---|---|---|
| REQ-PARAM-001 | m_gpio_top | TEST-016 | Elaboration and simulation | all |
| REQ-PARAM-002 | m_gpio_top, m_gpio_ctrl | TEST-016 | Elaboration and synthesis | CFG-BASE |
| REQ-PARAM-003 | verification wrapper | TEST-016 | Elaboration | illegal |
| REQ-PARAM-004 | m_gpio_ctrl, m_gpio_aon | TEST-022 | Simulation | CFG-SAFE16 |
| REQ-PARAM-005 | m_gpio_ctrl, m_gpio_pad | TEST-021 | Simulation | CFG-SAFE16 |
| REQ-PARAM-006 | all synchronizer instances | TEST-022 | Simulation | CFG-SAFE16 |
| REQ-PARAM-007 | m_gpio_top | TEST-016, TEST-027 | Elaboration, simulation, comparison with release 2.0 | all |
| REQ-FUNC-001 | m_gpio_ctrl | TEST-002 | Simulation | CFG-FULL |
| REQ-FUNC-002 | m_gpio_ctrl | TEST-002 | Simulation | CFG-FULL |
| REQ-FUNC-003 | m_gpio_ctrl | TEST-002, SVA-002 | Simulation, formal | CFG-FULL |
| REQ-FUNC-004 | m_gpio_ctrl | TEST-003 | Simulation | CFG-FULL |
| REQ-FUNC-005 | m_gpio_aon | TEST-003 | Simulation | CFG-FULL |
| REQ-FUNC-006 | m_gpio_ctrl | TEST-004, COV-001 | Simulation | all |
| REQ-FUNC-007 | m_gpio_ctrl | TEST-004 | Simulation | all |
| REQ-FUNC-008 | m_gpio_ctrl | TEST-004 | Simulation | all |
| REQ-FUNC-009 | m_gpio_ctrl | TEST-004 | Simulation | all |
| REQ-FUNC-010 | m_gpio_ctrl | TEST-005, COV-002 | Simulation | CFG-FULL |
| REQ-FUNC-011 | m_gpio_ctrl | TEST-006 | Simulation | CFG-FULL |
| REQ-FUNC-012 | m_gpio_aon | TEST-007 | Simulation | CFG-FULL |
| REQ-FUNC-013 | m_gpio_aon | TEST-008, TEST-032 | Simulation | CFG-FULL; TEST-032 with a safety level |
| REQ-FUNC-014 | m_gpio_ctrl | TEST-009 | Simulation | CFG-FULL |
| REQ-FUNC-015 | m_gpio_ctrl | TEST-010 | Simulation | CFG-FULL |
| REQ-FUNC-016 | m_gpio_cap | TEST-011, SVA-004 | Simulation, formal | CFG-FULL, CFG-CAM16 |
| REQ-FUNC-017 | m_gpio_cap | TEST-011 | Simulation | CFG-FULL |
| REQ-FUNC-018 | m_gpio_ctrl | TEST-012 | Simulation | CFG-FULL |
| REQ-FUNC-019 | m_gpio_ctrl | TEST-013 | Simulation | CFG-FULL |
| REQ-FUNC-020 | m_gpio_ctrl | TEST-014, SVA-003 | Simulation, formal | CFG-FULL |
| REQ-FUNC-021 | m_gpio_pad | TEST-020, COV-003 | Simulation | CFG-FULL, CFG-MCU32 |
| REQ-FUNC-022 | m_gpio_pad | TEST-020 | Simulation | CFG-FULL |
| REQ-FUNC-023 | m_gpio_pad | TEST-023, SVA-005 | Simulation, formal | CFG-FULL, CFG-SAFE16 |
| REQ-FUNC-024 | m_gpio_pad | TEST-023, TEST-031, TEST-032 | Simulation | CFG-FULL; TEST-031 and TEST-032 with a safety level |
| REQ-FUNC-025 | m_gpio_pad | TEST-024 | Simulation | CFG-FULL |
| REQ-FUNC-026 | m_gpio_pad | TEST-026 | Simulation | CFG-FULL |
| REQ-FUNC-027 | m_gpio_core, m_gpio_dcls, m_gpio_top | TEST-028 to TEST-030, SVA-009 | Simulation, formal, fault injection | CFG-ASILB, CFG-ASILD |
| REQ-FUNC-028 | m_gpio_aon, m_gpio_dcls, m_gpio_top | TEST-028 to TEST-030, SVA-009 | Simulation, formal, fault injection | CFG-ASILB, CFG-ASILD |
| REQ-FUNC-029 | m_gpio_dcls, m_gpio_alarm, m_gpio_top | TEST-028, TEST-029, SVA-009 | Simulation, formal, fault injection | CFG-ASILB, CFG-ASILD |
| REQ-FUNC-030 | m_gpio_sync, m_gpio_core | TEST-027 to TEST-030, SVA-008 | Simulation, formal, fault injection | CFG-ASILB, CFG-ASILD |
| REQ-FUNC-031 | m_gpio_mon | TEST-027 to TEST-030 | Simulation, fault injection | CFG-ASILB, CFG-ASILD |
| REQ-FUNC-032 | m_gpio_alarm, m_gpio_pad | TEST-027, TEST-028 | Simulation, fault injection | CFG-ASILB, CFG-ASILD |
| REQ-FUNC-033 | m_gpio_ctrl, m_gpio_alarm | TEST-027, TEST-031 | Simulation | CFG-ASILB, CFG-ASILD |
| REQ-FUNC-034 | m_gpio_bus, m_gpio_pad, m_gpio_top | TEST-028, TEST-031, TEST-032, SVA-010 | Simulation, formal, fault injection | CFG-ASILB, CFG-ASILD, CFG-ASILD32 |
| REQ-IF-001 | m_vlsit_csr_gpio | TEST-001 | Simulation with protocol checker | all |
| REQ-IF-002 | m_gpio_hs | TEST-011, SVA-001 | Simulation, formal | CFG-FULL |
| REQ-IF-003 | m_gpio_cap | TEST-011 | Simulation | CFG-FULL |
| REQ-IF-004 | m_gpio_ctrl | TEST-012 | Simulation | CFG-FULL |
| REQ-IF-005 | m_gpio_ctrl | TEST-013 | Simulation | CFG-FULL |
| REQ-IF-006 | m_gpio_bus | TEST-025, SVA-006, COV-004 | Simulation, formal | CFG-FULL, CFG-SAFE16 |
| REQ-IF-007 | m_gpio_bus | TEST-025, SVA-007 | Simulation, formal | CFG-FULL |
| REQ-CLK-001 | m_gpio_aon, m_gpio_ctrl | TEST-017 | Simulation, STA | CFG-FULL |
| REQ-CLK-002 | all | TEST-017 | CDC analysis | CFG-FULL |
| REQ-CLK-003 | m_gpio_aon | TEST-008 | Simulation | CFG-FULL |
| REQ-RESET-001 | m_gpio_top | TEST-015 | Simulation, RDC | all |
| REQ-RESET-002 | m_gpio_aon, m_gpio_ctrl, m_gpio_rst_lvl | TEST-015 | Simulation, formal | all |
| REQ-REG-001 | m_vlsit_csr_gpio | TEST-001 | Simulation | all |
| REQ-REG-002 | m_gpio_core | TEST-001 | Simulation | all |
| REQ-PPA-001 | all | TEST-018 | STA | CFG-FULL |
| REQ-DFT-001 | m_gpio_top | TEST-019 | DFT check | CFG-FULL |

## 20. Assumptions, dependencies, and decisions

| ID | Type | Assumption / dependency / unresolved decision | Technical impact / version / configuration | Resolution / status |
|---|---|---|---|---|
| ASM-002 | Assumption | Depth targets 30 FO4 (CLK-APB) and 60 FO4 (CLK-AON) derived from the user frequencies with 25 percent overhead and FO4 up to 50 ps | Architecture sizing of 13.2 | Proposed by Claude 2026-12-22; confirm with the library |
| ASM-003 | Assumption | The register event sideband pulse `o_reg_wr_en` of the generator is valid in the cycle the `wo` field is written, so the design may use the field value one cycle later | OP-002, FSM lock, wake clear, capture pop | Confirmed 2026-12-23 from the generated RTL (generator v3.7): `o_reg_wr_en` is combinational in the write cycle and the field flop loads at its end; consumers delay the event one cycle |
| ASM-004 | Assumption | The SoC DMA controller and its acknowledges run in CLK-APB | IF-005 to IF-007 | Integration check |
| ASM-010 | Assumption | Typical values of section 1.4 come from public device data and the research report, not from a named customer | Parameter ranges and test corners | Review with product owner |
| ASM-011 | Assumption | The APB5 check signal set (PADDRCHK, PCTRLCHK, PSELxCHK, PENABLECHK, PWDATACHK, PSTRBCHK, PREADYCHK, PRDATACHK, PSLVERRCHK), the grouping per byte and the odd parity are taken from the interface protection of IHI 0024 Issue D without the converted document (OPEN-001); PCTRLCHK covers PPROT and PWRITE because the IP has no PNSE | FEAT-022 ports and checks | Confirm against IHI 0024 Issue D before RTL sign-off |
| ASM-012 | Assumption | `i_safe_req` is glitch-free and held at least PARA_SYNC_STAGES + 1 APB cycles when it must be recorded | FEAT-020 | SoC integration |
| ASM-013 | Assumption | Safety goals, fault tolerant time interval of 10 ms and failure rates are assumed for a safety element out of context; the integrator confirms them for the item | FEAT-025 | Approved by the user 2026-12-28; integrator |
| ASM-014 | Assumption | A pin in `gpio_sfty_pin` holds each level for at least 1.5 periods of the slower destination clock of its synchronizers (one period is the theoretical limit, the rest covers setup, hold, skew and jitter); a faster pin is not selected, because its two synchronizers can differ 4 times in a row without a fault | REQ-FUNC-030 | SoC integration |
| ASM-015 | Assumption | An alternate function on a pin in `gpio_sfty_pin` holds each level at least 8 APB cycles | REQ-FUNC-031 | SoC integration |
| ASM-016 | Assumption | The skew of a reset input between its two reset synchronizers is below one period of their clock; synthesis and layout keep the `u_dont_touch_*` instances and place a copy apart from the main logic | REQ-FUNC-027 to REQ-FUNC-029 | SoC integration |
| DEP-001 | Dependency | SoC DMA controller with 4-phase request/acknowledge pairs | DMA features | SoC |
| DEP-002 | Dependency | Library wrappers `m_vlsit_afifo_cell_sync`, `m_vlsit_rst_sync`, `m_vlsit_rst_sync_scan`, `m_vlsit_tie` | CDC, reset, version | SoC library |
| DEP-003 | Dependency | SoC event fabric for `o_evt_pin` | FEAT-011 | SoC |
| DEP-004 | Dependency | UPF owned by the SoC when `m_gpio_aon` is in an always-on domain | 7.4 | SoC |
| DEC-007 | Decision | `gpio_irq_raw`, `gpio_irq_en`, `gpio_irq_inj` and `gpio_irq_sts` have one 1-bit field per pin (`p0` to `p31`), because a hardware load of the generator replaces the whole field: with one 32-bit `w1c` field, an event of one pin in the cycle of a software clear would undo the clear of every other pin | 128 field ports instead of 4 vectors; the RTL concatenates them | Decided by Claude 2026-12-23 from the generator reference (R-049); R-040 kept (identical fields) |
| DEC-001 | Decision | The generator builds 32-bit per-pin fields; bits at and above `PARA_PIN_NUM` and fields of absent options store writes but have no effect, and status inputs for them are tied to 0 | Area of unused flops; software sees written values | Accepted 2026-12-22 (generator limit, R-049) |
| DEC-002 | Decision | Atomic set, clear, toggle and masked writes use `wo` registers plus the register event sideband, because the generator has no set-only or write-event field type | Needs generator with sideband (v3.0 or later) | Accepted 2026-12-22 (R-049) |
| DEC-003 | Decision | With `i_ctrl_slverr_en` = 1 a write with a partial PSTRB is rejected; with 0 it writes only the strobed bytes (generator behavior); software writes full words | Driver | Accepted 2026-12-22 (R-049); the case `i_ctrl_slverr_en` = 0 added 2026-12-23 by DEC-022 |
| DEC-004 | Decision | No ECC on data registers; parity is limited to the APB interface (FEAT-022) and the pad configuration registers (FEAT-023) | Safety | Accepted 2026-12-22; narrowed 2026-12-23 by DEC-008 |
| DEC-005 | Decision | A capture strobe phase shorter than 2 APB cycles is outside the specification and not detected | Integration must meet 10.4 | Accepted 2026-12-22 |
| DEC-006 | Decision | Release 2.0 is a new register map; the release 1.x RTL and verification stay in the repository until the 2.0 RTL replaces them | Migration | User request 2026-12-22 (rewrite) |
| DEC-008 | Decision | Add FEAT-017 to FEAT-024. Question (2026-12-23): which functional and safety features to add after a comparison with a licensed commercial APB GPIO reference, without duplicating its structure. Options: alternate function per pin, boot pin state, capability masks, hardware safe state, output loopback check, APB5 parity, configuration integrity check, synchronizer depth. Answer: all eight. Reason: each closes a gap of section 1.4 and differs from the reference (two functions per pin with lock and safe priority instead of one per port; boot load without pad glitch; any pin subset instead of the first port only; clockless safe state; loopback diagnostic instead of a duplicated debounce; standard APB5 check signals instead of a private parity; register parity instead of lock-step) | Sections 1 to 20; workbook 2.0-draft2 | Confirmed by the designer (user) 2026-12-23 |
| DEC-009 | Decision | The pad-boundary logic of FEAT-017, FEAT-020, FEAT-021 and FEAT-023 is a new module `m_gpio_pad`; the APB parity check is a function block of `m_gpio_top` | Hierarchy of 14.2 | Decided by Claude 2026-12-23 (R-086: `m_gpio_ctrl` has 10 function blocks; feedthrough paths kept at the boundary) |
| DEC-010 | Decision | The loopback check runs only on pins driven from the GPIO source or the safe state, and not on an open-drain pin released high, because an alternate source belongs to another clock domain and a released line is set by other drivers | REQ-FUNC-025 | Decided by Claude 2026-12-23 |
| DEC-011 | Decision | An APB parity error always answers PSLVERR, independent of `i_ctrl_slverr_en`, because a corrupted access must never complete silently | REQ-IF-006 | Decided by Claude 2026-12-23 |
| DEC-012 | Decision | The stored parity of a protected register reloads during a 3-cycle window after its write event or hardware load (ASM-003 timing) and while the check is off; a flip inside the window is not detected | REQ-FUNC-026 | Decided by Claude 2026-12-23 |
| DEC-014 | Decision | Synchronizers reuse `m_vlsit_afifo_cell_sync` of 000_Common, one instance per bit, cell type from PARA_SYNC_STAGES; the earlier placeholder name `m_vlsit_sync` is replaced. Question (2026-12-23): reuse the library cell, write a new multi-bit synchronizer, or add a wrapper to 000_Common. Answer: reuse the library cell | Sections 6.2, 7.2, 14 and module files | Confirmed by the designer (user) 2026-12-23 |
| DEC-015 | Decision | RTL of release 2.0 goes to `024_GPIO/rtl_v2/` with header Project `VLSIT_OPEN_IP_CORE`, Author `VLSI Technology`; this specification is edited in place, with the original kept in the working folder | RTL delivery | Confirmed by the designer (user) 2026-12-23 |
| DEC-013 | Decision | The boot state is applied by the reset values of the GPIO pad flops and the selection copy, and copied into the CSR fields by one hardware load in the first cycle after reset release, because the generated CSR takes fixed reset values from the workbook | REQ-PARAM-005 | Decided by Claude 2026-12-23 |
| DEC-016 | Decision | The configuration check reloads the stored parity in the cycle after a mismatch, so one corruption gives one `o_cfg_err_evt` pulse and a later corruption is detected again | REQ-FUNC-026, M05 MFN-08 | Decided by Claude 2026-12-23 (RTL) |
| DEC-017 | Decision | `o_cfg_upd` of `m_gpio_ctrl` is registered: it is high in the first cycle a protected field holds its new value, and the 3-cycle window of DEC-012 starts there. This removes the address decode from the check path (DP-010) | REQ-FUNC-026, 13.2 | Decided by Claude 2026-12-23 (RTL, logic depth) |
| DEC-018 | Decision | The top reset synchronizers are `m_vlsit_rst_sync_scan`, the library wrapper of `m_vlsit_rst_sync` with the scan bypass that REQ-DFT-001 needs | REQ-RESET-001, REQ-DFT-001 | Decided by Claude 2026-12-23 (RTL) |
| DEC-019 | Decision | Readback with `gpio_sync_en` = 0 registers the pad level in `reg_in` directly (one flop) instead of a separate `reg_pad_dir` stage, the lowest latency the direct mode exists for | M02 Readback, REQ-FUNC-004 | Decided by Claude 2026-12-23 (RTL) |
| DEC-020 | Decision | `m_gpio_pad` takes the boot selection as `PARA_ALT_BOOT_LO` and `PARA_ALT_BOOT_HI` (as the top) instead of one 2 x PARA_PIN_NUM parameter, because a parameter width cannot depend on another parameter under the 32-bit parameter rule | M05 parameters | Decided by Claude 2026-12-23 (RTL) |
| DEC-021 | Decision | The edge-counter increment of `m_gpio_ctrl` is a carry-select incrementer of 4 bytes (each byte adds 1 and is taken when every lower byte is all ones), without an added pipeline stage; the counter latency of 10.2 and WF-009 is unchanged | 13.2 DP-002, REQ-FUNC-011 | Confirmed by the designer (user) 2026-12-23: question on the depth finding of OPEN-004, options accept, pipeline or keep open; the designer chose pipeline, then, after the carry-select alone measured 25 levels, chose to drop the pipeline stage |
| DEC-022 | Decision | A partial-strobe write with `i_ctrl_slverr_en` = 0 writes only the strobed bytes, as the APB strobes define and the generator builds; the earlier text of 11.4 (whole-word write) is replaced | 11.4, DEC-003 | Confirmed by the designer (user) 2026-12-23: BUG-001, options fix RTL or update document, answer update document |
| DEC-023 | Decision | A CSR field shows a written value in the PREADY cycle and the pad follows one cycle later; the cycle table of 10.3 and the waveforms with APB writes (WF-001, 003, 004, 005, 009, 015, 017, 021, 022, 023, 028, 030) follow the timing of the generated CSR | 10.3, ASM-003 | Confirmed by the designer (user) 2026-12-23: BUG-002, answer update document |
| DEC-024 | Decision | `o_dma_pin_req[k]` rises 2 cycles after the detection of the edge (pending flag, then the request flop); WF-015 shows the same request flop for the output DMA | OP-013, WF-015, WF-016, M02 MFN-10 | Confirmed by the designer (user) 2026-12-23: BUG-004, answer update document |
| DEC-025 | Decision | `o_evt_pin` gives one pulse when a level trigger becomes active, while the raw bit is still set in every cycle of the active level | REQ-FUNC-014, 11.2.14, WF-005 | Confirmed by the designer (user) 2026-12-23: BUG-003, answer fix RTL |
| DEC-026 | Decision | An injection through `gpio_sinj` sets only the `gpio_sraw` bits of present options; `m_gpio_ctrl` gets the parameters `PARA_OCHK_EN`, `PARA_APB_PAR_EN` and `PARA_CFG_CHK_EN` for this mask | REQ-PARAM-002, REQ-FUNC-010, M02 | Confirmed by the designer (user) 2026-12-23: BUG-005, answer fix RTL |
| DEC-027 | Decision | A valid key write to `gpio_lock_key` while FSM lock is armed keeps it armed, so a `gpio_lock_set` write directly after any valid key write locks its pins | REQ-FUNC-020, 10.1 FSM lock, M02 | Confirmed by the designer (user) 2026-12-23: BUG-007, answer keep the RTL and update the specification |
| DEC-028 | Decision | A `gpio_wake_clr` write while the previous clear is in progress is ignored, without an error or a status bit; software writes all pins at once and waits for the clear, at most `PARA_SYNC_STAGES` + 3 AON cycles (2 before DEC-030) plus `PARA_SYNC_STAGES` + 2 APB cycles | REQ-FUNC-013, CDC-004, 11.2.9, M02 Wake clear | Confirmed by the designer (user) 2026-12-25: BUG-008, answer update the specification; RTL unchanged |
| DEC-029 | Decision | After a reset of either domain the APB side accepts no `gpio_wake_clr` write until the clear ready flag of `m_gpio_aon` is 1. A reset of either domain clears the flag through `u_rst_sync_hs`; it returns 4 AON cycles (3 before DEC-030) after the synchronous release, when no old request is left in the synchronizers. The first write is accepted at most `PARA_SYNC_STAGES` + 5 AON cycles (4 before DEC-030) plus `PARA_SYNC_STAGES` + 2 APB cycles after the release of the internal resets; an earlier write is ignored, without an error or a status bit | REQ-FUNC-013, CDC-004, 7.2, 11.2.9, M01 Clear handshake, M02 Wake clear | Confirmed by the designer (user) 2026-12-26: BUG-009, answer fix RTL |
| DEC-030 | Decision | (1) Each bit of the wake clear mask has its own synchronizer in CLK-AON and the clear acts one AON cycle later, because an APB reset can change the mask next to an AON clock edge; the bounds of DEC-028 and DEC-029 grow by one AON cycle. (2) The loopback check compares the pad with a driven value built from CLK-APB flops only, with the synchronized safe request; the clockless pad path is unchanged. (3) The levels to CLK-APB come directly from a flop: the accepted-level flop equals the filtered level while debounce is off, without extra latency. Cost: `PARA_SYNC_STAGES` flops per pin plus 2 | CDC-003, CDC-004, CDC-008, 7.2, 11.2.9, EXC-003, M01, M05 | Confirmed by the designer (user) 2026-12-26: BUG-010 to BUG-012, answer fix RTL |
| DEC-031 | Decision | The level path of `m_gpio_aon` (pad synchronizers, debounce-setting synchronizers, glitch filter, prescaler, debounce) has its own reset: the AON reset delayed in CLK-AON by one flop and a synchronizer (`m_gpio_rst_lvl`). The valid flag keeps the AON reset, so it falls before the levels are cleared and rises 2 AON cycles after they hold the pad values; until then the debounced level tracks the filtered level. Pin events start 3 x `PARA_SYNC_STAGES` + 5 AON cycles after the release of `i_rst_n_aon` (about 4 before); the pin event latency of PERF-001 is unchanged. The flop `reg_rst_seen` is cleared only by the reset, as intended (rule R-100). Not chosen: one more flop per pin in CLK-APB, which breaks PERF-001 | REQ-RESET-002, CDC-003, 7.2, 7.3, 11.2.2, WF-018, M01, M06 | Confirmed by the designer (user) 2026-12-27: BUG-013 and BUG-014, answer apply the fixes |
| DEC-032 | Decision | Safety levels by one parameter `PARA_ASIL_TARGET`: 0 none, 1 ASIL B, 2 ASIL D. The levels force the five present mechanisms, so a wrong parameter set cannot weaken a level | REQ-PARAM-007, section 8 | Approved by the user 2026-12-28 (safety change plan) |
| DEC-033 | Decision | The hierarchy gets `m_gpio_core` around registers, control and capture, and all synchronizers move into banks of `m_gpio_sync` outside the logic, because a lockstep compare is valid only inside one clock domain. The bus logic moves from the top into `m_gpio_bus` | 5.1, 14.2 | Approved by the user 2026-12-28 (safety change plan) |
| DEC-034 | Decision | The filtered checks (synchronizer difference, pad monitor, alternate inputs, loopback alarm) watch only the pins of `gpio_sfty_pin`; the lockstep compares always run. A fast signal on a pin would otherwise give a false alarm | REQ-FUNC-030, REQ-FUNC-031 | Approved by the user 2026-12-28 (safety change plan) |
| DEC-035 | Decision | The loopback check of watched pins and the configuration parity raise the alarm and the safe level; the bus parity raises the alarm only; the lock violation stays an interrupt, because it reports a software write and not a fault | REQ-FUNC-032 | Approved by the user 2026-12-28 (safety change plan) |
| DEC-036 | Decision | The safety registers are in the register block, so the lockstep covers them; the version register reads 2.1 | 11.1 | Approved by the user 2026-12-28 (safety change plan) |
| DEC-037 | Decision | The loopback check and the request parity check have their own injection (detectors 9 and 11) | REQ-FUNC-033 | Approved by the user 2026-12-28 (safety change plan) |
| DEC-038 | Decision | The key arms exactly the next access of any kind; `gpio_sfty_pin` returns to its old value after a write without the key | REQ-FUNC-033, M02 | Decided by Claude 2026-12-28 (RTL) |
| DEC-039 | Decision | The pad monitor uses the settings that u_pad uses, in the same cycle, and not the settings of the copy: a delayed copy of the settings gave a false alarm at each change. The lockstep compares the settings | REQ-FUNC-031, M11 | Decided by Claude 2026-12-28 (RTL) |
| DEC-040 | Decision | The copy is released 2 cycles after the main logic by `m_gpio_dcls`, not by a delayed reset pin, so the distance is exact for each order in which the two reset synchronizers release | REQ-FUNC-027, M09 | Decided by Claude 2026-12-28 (RTL) |
| DEC-041 | Decision | The negative alarm wires and their synchronizers reset to 1, so a reset of one domain is not shown as an alarm | REQ-FUNC-032, M12 | Decided by Claude 2026-12-28 (RTL) |
| DEC-042 | Decision | The safe-state event and the loopback error event are formed in `m_gpio_core` from the synchronized request and the error bits of the pins, so both lockstep copies form them and a fault of an event is found. The timing of `gpio_sraw` does not change | REQ-FUNC-024, REQ-FUNC-025, REQ-FUNC-027, M02, M05, M07 | Approved by the user 2026-12-28 (BUG-015, BUG-017) |
| DEC-043 | Decision | A watchdog in `m_gpio_dcls` has the reset of the main logic and acts on the alarm wires and the safe level without the alarm flops, because a stuck reset of the copy holds these flops in reset. It shows in `rst_apb` or `rst_aon` and has no error injection of its own | REQ-FUNC-029, REQ-FUNC-032, M09, M12 | Approved by the user 2026-12-28 (BUG-016) |
| DEC-044 | Decision | The test injection of the loopback check finds the lowest watched pin in two stages: the lowest group of 4 pins with a candidate, then the lowest pin in this group. It has no carry chain over all pins; the selected pin is the same as before | REQ-FUNC-033, 13.2 DP-011, M05 | Approved by the user 2026-12-28 (BUG-018) |
| DEC-045 | Decision | At safety level 2 the first safe path gets the latch setting and the release write 2 cycles late, like the settings of the copy, and a rising edge of either synchronized request sets both hold flags. Both paths then decide in the same cycle, so a request that changes next to a write gives no false alarm. `gpio_safe_sts.hold` changes 2 cycles later at level 2; the pads do not change, because they already waited for the second path. Since 2026-12-31 DEC-048 replaces the rule about the edge of either request; the delay of 2 cycles stays and also applies at level 1 | REQ-FUNC-024, REQ-FUNC-034, M05 | Approved by the user 2026-12-29 (BUG-019) |
| DEC-046 | Decision | The request handshake of `m_gpio_alarm` has a ready flag like DEC-029: it falls with a reset of either domain and returns 4 CLK-AON cycles after the synchronous release. `gpio_sfty_sts.busy` is 1 until then, and a request is accepted only when the flag is 1, so no request is lost against an old one | REQ-FUNC-033, CDC-011, CDC-012, M12 | Approved by the user 2026-12-29 (BUG-020) |
| DEC-047 | Decision | The filtered outputs of the copy pass a synchronizer in `m_gpio_dcls` before the compare, and the main side has one flop more, so a reset of either domain gives a difference of at most 2 cycles against the filter of 4 | REQ-FUNC-028, CDC-015, M09 | Approved by the user 2026-12-29 (BUG-021) |
| DEC-048 | Decision | At safety level 1 and 2 three synchronizers sample `i_safe_req`, and their majority is the synchronized request of both hold flags and of the status. The second hold flag also exists at level 1. `safe_dup` compares the majority with each synchronizer and the two hold flags with each other, 4 cycles in a row. One upset or one stuck synchronizer changes no pin; a lasting fault is reported. The second override on the pads stays at level 2. The latch setting and the release write act 2 cycles later at level 1 too, as at level 2 since DEC-045 | REQ-FUNC-024, REQ-FUNC-034, CDC-008, ERR-015, M05 | Approved by the user 2026-12-31 (BUG-022, BUG-023) |
| DEC-049 | Decision | At safety level 1 and 2 two flops of opposite polarity hold the clear ready flag, one for each synchronizer of CLK-APB. Either flop keeps the other one set, so one upset lasts one CLK-AON cycle in one flop only, and the agreement of the two synchronizers masks it. A reset of either domain still clears both flops without a clock | REQ-FUNC-013, CDC-004, CDC-010, CDC-015, M01, M08 | Approved by the user 2026-12-31 (BUG-024) |
| OPEN-004 | Open item | The logic-depth estimate of `vlsit_logic_depth.py` for CLK-APB was 40 generic gate levels (target 30): the generic area-oriented gate mapping turned the 32-bit `+ 1` of the edge counter into a ripple chain | 13.2 DP-002 | Closed 2026-12-23 by DEC-021: 25 levels on CLK-APB and CLK-AON |
| OPEN-001 | Open item | APB statements are not checked against the converted IHI 0024 (file not present; R-006) | Section 6.3, 11.4 | Supply the standard Markdown or accept the generator reference |
| OPEN-002 | Open item | Waveform plan (10.3), module list for module specifications (14.2), block diagram, FSM figures and 11.2 flowchart wait for the user's confirmation (R-024, R-082) | Figures and module files | Closed 2026-12-23: plan WF-001 to WF-022 and the 4-module hierarchy confirmed by the user; all figures and module files written |
| OPEN-003 | Open item | Waveform plan rows WF-023 to WF-028 of FEAT-017 to FEAT-023 wait for the user's confirmation (R-024) | Figures of 10.3 | Closed 2026-12-23: confirmed with the extra corner cases WF-029, WF-030 |
| OPEN-005 | Open item | The safety operations OP-022 and OP-023 have no waveform. Proposed: WF-031 fault in the main logic, compare, alarm and safe level (error); WF-032 key, clear and injection (success); WF-033 write without the key (error) (R-024) | Figures of 10.3 | Open: the user chooses the waveforms before they are drawn |
| OPEN-006 | Open item | The path DP-011 has 47 generic gate levels at 32 pins and safety level 2 (limit 30). The RTL before BUG-015 to BUG-017 had 46, so the path came with the safety level and not with these fixes | 13.2 DP-011, 13.3 | Closed 2026-12-29 by DEC-044 (BUG-018): 30 levels in the same measurement, exactly the limit; the frequency has to be confirmed by STA with the target library |

## 21. Glossary

| Term / acronym | Definition |
|---|---|
| AON | Always-on clock and logic domain that runs while the APB clock is stopped |
| APB | AMBA Advanced Peripheral Bus |
| CDC / RDC | Clock-domain crossing / reset-domain crossing |
| CSR | Control and Status Register |
| DMA | Direct Memory Access |
| DVP | Digital Video Port, the 8-bit parallel camera interface |
| FIFO | First-in first-out buffer |
| FO4 | Delay of an inverter driving four copies of itself |
| GPIO | General-Purpose Input/Output |
| ISR | Interrupt service routine |
| PIR | Passive infrared motion sensor |
| SoC | System on Chip |
| `wo`, `rwi`, `w1c` | Generator field types: write-only, read-write with hardware load, write-1-to-clear |
| K | Index of a repeated unit or channel (pattern-match unit, pin DMA channel), 0 or 1 |
| Alternate function | A SoC peripheral that drives or reads a pin in place of the GPIO registers |
| Boot state | Pad state given by parameters from the assertion of reset until software changes it |
| Safe state | Pad state forced by `i_safe_req` for functional safety |
| Loopback check | Comparison of the pad input level with the level the IP drives |
| SEU | Single-event upset, a flop flipped by radiation or noise |
| APB5 interface parity | Odd-parity check signals of the AMBA APB5 interface protection option |
| ASIL | Automotive Safety Integrity Level of ISO 26262, A to D |
| DCLS | Dual-core lockstep: a delayed copy of the logic whose outputs are compared in every cycle |
| Watched pin | Pin with its bit set in `gpio_sfty_pin` |

## 22. References used to shape this template

1. Arm, *Introducing the Arm architecture*: architecture specifications, TRMs and integration manuals.
   [developer.arm.com](https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/Learn%20the%20Architecture/Introducing%20the%20Arm%20architecture.pdf)
2. Arm, *CoreLink SIE-200 System IP for Embedded Technical Reference Manual*, DDI 0571: functional description, port list, bus properties and timing.
   [developer.arm.com](https://developer.arm.com/documentation/ddi0571/latest/functional-description/ahb5-to-internal-sram-interface-module)
3. Synopsys, *What Is Static Timing Analysis?*: false-path and multicycle-path concepts.
   [synopsys.com](https://www.synopsys.com/glossary/what-is-static-timing-analysis.html)
4. GPIO feature research report `../../research/gpio_dma_capture_research_report_2026-12-22_v3.md` (REF-002).
