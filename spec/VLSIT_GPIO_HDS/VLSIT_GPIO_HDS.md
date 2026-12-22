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

> **Purpose:** Normative design contract for architecture, RTL, verification, DFT, and physical integration of the GPIO IP, release 2.0.
>
> Requirement terms: **shall** = mandatory and testable; **should** = recommended; **may** = optional. Every mandatory requirement has a REQ-<AREA>-<NNN> identifier and a verification method.
>
> **Revision history.** 2.0-draft1 (2026-12-22, Claude, AI flow): complete rewrite of the GPIO IP specification. It replaces `../GPIO_HDS_legacy_v2.8.docx` (release 1.x register map, kept for reference). The register map is not compatible with release 1.x; the version register reads 2.0.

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

**Included:** pin output data and direction with atomic set, clear and toggle; open-drain drive; input readback with a selectable synchronizer; two-sample glitch filter; per-pin edge (rising, falling, both) and level (high, low) interrupts with detect enable, mask, masked status and injection; system interrupt group; hardware configuration register; optional edge counters, programmable debounce, AON wake-up, event outputs, pattern-match units, parallel capture with DMA, DMA masked output, pin-triggered DMA and configuration lock.

**Excluded:** pad cells, pull-up and pull-down resistors, drive strength, slew rate and pin multiplexing (owned by the SoC pad ring and the I/O multiplexer); a DMA master port (the SoC DMA controller performs every transfer); the SoC event fabric; analog functions.

### 1.2 Deployment assumptions

| Item | Specification |
|---|---|
| Target SoC / product class | Microcontroller-class SoC for IoT sensor nodes, industrial controllers and camera front ends, with one GPIO instance per port of 1 to 32 pins |
| Technology / library assumptions | Technology independent; timing targets in FO4 (ASM-002); library tie cells, synchronizer and reset-synchronizer cells come from the SoC library wrappers `m_vlsit_tie`, `m_vlsit_sync` and `m_vlsit_rst_sync` |
| Operating modes and workload | Run (both clocks on), sleep (APB clock stopped, AON clock on, wake-up armed) |
| Security / privilege context | Optional APB protection check (`PPROT[1]`) of the generated CSR, enabled by `i_ctrl_protect_en`; configuration lock against firmware faults (FEAT-016) |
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

### 1.4 Real-world applications of the features

The applications were proposed with the feature options and selected by the user on 2026-12-22; the typical values are assumptions ASM-010 unless another source is named.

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

## 2. Normative references and precedence

### 2.1 Normative references

| Ref ID | Document and revision | Applicable clauses | Authority / notes |
|---|---|---|---|
| REF-001 | AMBA APB Protocol Specification, Arm IHI 0024 Issue D (APB4 profile) | Transfers, PREADY, PSLVERR, PSTRB, PPROT | Protocol authority. The converted Markdown is not present on this machine; protocol statements are limited to the generated CSR behavior and listed as OPEN-001 |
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
| AMBA APB | IHI 0024 Issue D, APB4 | Completer (slave) | PSTRB, PPROT[1] check, PSLVERR | Partial-strobe writes are rejected with PSLVERR (generator behavior, DEC-003) |

## 3. Requirements and traceability

| ID | Requirement using shall/should/may | Source | Applies to | Verification method |
|---|---|---|---|---|
| REQ-PARAM-001 | The IP shall implement `PARA_PIN_NUM` pins (1 to 32); register bits at and above `PARA_PIN_NUM` shall have no effect on pads, interrupts, events or DMA, and status bits at and above it shall read 0. | User 2026-12-22 | All | Simulation at 1, 8 and 32 pins |
| REQ-PARAM-002 | Each optional feature shall be absent from the netlist when its parameter disables it; its outputs shall be tied to 0, its inputs ignored and its status fields shall read 0. | User 2026-12-22 | All | Elaboration, synthesis and simulation of CFG-BASE |
| REQ-PARAM-003 | An illegal parameter combination of section 8 shall stop elaboration in the verification wrapper and lint. | REQ-PARAM-001 | All | Elaboration test |
| REQ-FUNC-001 | `o_pad_out[i]` and `o_pad_oe[i]` shall follow `gpio_out.out[i]`, `gpio_oe.oe[i]` and `gpio_od.od[i]` as defined in 10.2 OP-001, from register flops without combinational paths from inputs. | REF-002 | All | Simulation, inspection |
| REQ-FUNC-002 | A write of `gpio_out_set`, `gpio_out_clr`, `gpio_out_tgl` or `gpio_dout_data` shall update only the selected bits of `gpio_out`, one APB cycle after the write completes. | REF-002 G6 | All | Simulation |
| REQ-FUNC-003 | With `gpio_od.od[i]` = 1, the IP shall never drive pin i high: `o_pad_oe[i]` = `gpio_oe.oe[i]` AND NOT `gpio_out.out[i]` and `o_pad_out[i]` = 0. | ASM-010 | All | Simulation, formal property |
| REQ-FUNC-004 | `gpio_in.in[i]` shall be the pad level through a two-flop synchronizer when `gpio_sync_en.sync[i]` = 1, or through one register when 0. | Release 1.x | All | Simulation |
| REQ-FUNC-005 | The AON input path shall accept a new pin level only when two consecutive synchronized AON samples are equal. | Release 1.x | All | Simulation |
| REQ-FUNC-006 | The pin event shall be selected per pin by `gpio_int_lvl`, `gpio_int_pol` and `gpio_int_both` as rising edge, falling edge, both edges, high level or low level. | REF-002 G1 to G3 | All | Simulation of the five trigger types |
| REQ-FUNC-007 | Hardware shall set bit i of `gpio_irq_raw` when the pin event occurs and `gpio_det_en.det[i]` = 1, or on a rising edge of bit i of `gpio_irq_inj`; a hardware set shall win over a same-cycle software clear. | REF-002 O3, R-040 | All | Simulation |
| REQ-FUNC-008 | bit i of `gpio_irq_sts` shall equal bit i of `gpio_irq_raw` AND bit i of `gpio_irq_en`; `o_int_pin[i]` shall be its registered copy and `o_int_gpio` the OR of `o_int_pin`. | Release 1.x | All | Simulation |
| REQ-FUNC-009 | A level event shall set bit i of `gpio_irq_raw` in every APB cycle while the level is active and detected. | Release 1.x | All | Simulation |
| REQ-FUNC-010 | The system events of `gpio_sraw` shall be set by the conditions of section 12, masked by `gpio_sen`, reported in `gpio_ssts` and combined into `o_int_sys`. | R-040 pattern | All | Simulation |
| REQ-FUNC-011 | When `PARA_CNT_EN` = 1 and `gpio_cnt_en.en[i]` = 1, `gpio_edge_cnt_i.cnt` shall increment by one on each edge selected by `gpio_cnt_fall` and `gpio_cnt_both` and wrap from 0xFFFFFFFF to 0; an increment shall win over a same-cycle clear. | Release 1.x | PARA_CNT_EN = 1 | Simulation |
| REQ-FUNC-012 | When `PARA_DBNC_EN` = 1 and `gpio_dbnc_en.en[i]` = 1, a new level of pin i shall be accepted only after it was sampled equal on `gpio_dbnc_cfg.len` consecutive debounce ticks of `gpio_dbnc_cfg.presc` + 1 AON cycles. | User 2026-12-22 | PARA_DBNC_EN = 1 | Simulation |
| REQ-FUNC-013 | When `PARA_WAKE_EN` = 1, an enabled wake edge shall set the AON wake status of the pin and assert `o_int_wake` with `i_clk_apb` stopped; the status shall clear only by `gpio_wake_clr` or AON reset. | User 2026-12-22 | PARA_WAKE_EN = 1 | Simulation with the APB clock stopped |
| REQ-FUNC-014 | When `PARA_EVT_EN` = 1 and `gpio_evt_en.en[i]` = 1, each pin event selected by the trigger type shall produce a one-APB-cycle pulse on `o_evt_pin[i]`, independent of `gpio_det_en` and `gpio_irq_en`. | User 2026-12-22 | PARA_EVT_EN = 1 | Simulation |
| REQ-FUNC-015 | Pattern-match unit K (k below `PARA_PM_NUM`) shall evaluate its AND or OR condition every APB cycle and set `gpio_sraw.pmK` when the condition changes from false to true. | User 2026-12-22 | PARA_PM_NUM >= 1 | Simulation |
| REQ-FUNC-016 | When `PARA_CAP_EN` = 1 and `gpio_cap_ctrl.en` = 1, each selected edge of `i_cap_strb` shall store `PARA_CAP_W` bits of `gpio_in` from pin `PARA_CAP_LSB` upward into the capture FIFO after 1 + `gpio_cap_ctrl.dly` APB cycles. | Release 1.x | PARA_CAP_EN = 1 | Simulation |
| REQ-FUNC-017 | A strobe on a full FIFO shall be dropped and set `gpio_sraw.cap_ovf`; a strobe while the previous one is in the delay pipeline shall be dropped and set `gpio_sraw.cap_err`. | REF-002 O4 | PARA_CAP_EN = 1 | Simulation |
| REQ-FUNC-018 | When `PARA_DOUT_EN` = 1 and `gpio_dout_ctrl.en` = 1, the IP shall request one DMA write of `gpio_dout_data` per completed handshake (free running) or per `i_dout_trig` pulse (triggered). | User 2026-12-22 | PARA_DOUT_EN = 1 | Simulation |
| REQ-FUNC-019 | Pin DMA channel K (k below `PARA_PDMA_NUM`) shall raise `o_dma_pin_req[k]` on the selected edge of the selected pin and set `gpio_sraw.pdK_miss` for an edge that arrives while the previous request is pending. | User 2026-12-22 | PARA_PDMA_NUM >= 1 | Simulation |
| REQ-FUNC-020 | When `PARA_LOCK_EN` = 1, a write of `gpio_lock_set` directly after the key write shall lock `gpio_oe` and `gpio_od` of the selected pins until APB reset; writes that change a locked bit shall be undone in the next cycle and set `gpio_sraw.lck_viol`. | User 2026-12-22 | PARA_LOCK_EN = 1 | Simulation |
| REQ-IF-001 | The APB slave shall behave as listed in section 11.4 (generated CSR, one wait state, full-word writes). | REF-006 | All | APB protocol checker |
| REQ-IF-002 | Every DMA request output shall follow the 4-phase handshake of FSM hs (10.1): the request rises only while the acknowledge is low and falls one cycle after the acknowledge is seen high. | Release 1.x | Options with DMA | Simulation, assertion |
| REQ-IF-003 | The capture DMA shall read `gpio_cap_data` before it raises `i_dma_cap_ack`; the oldest word shall be removed when the acknowledge is seen high. | Release 1.x | PARA_CAP_EN = 1 | Simulation |
| REQ-IF-004 | The output DMA shall write `gpio_dout_data` before it raises `i_dma_out_ack`. | User 2026-12-22 | PARA_DOUT_EN = 1 | Simulation |
| REQ-IF-005 | The pin DMA acknowledge `i_dma_pin_ack[k]` shall complete the handshake of channel K only; the IP moves no data for this channel. | User 2026-12-22 | PARA_PDMA_NUM >= 1 | Simulation |
| REQ-CLK-001 | `i_clk_apb` shall run at up to 500 MHz and `i_clk_aon` at 32.768 kHz to 100 MHz; while both run, f(`i_clk_apb`) shall be at least f(`i_clk_aon`). | User 2026-12-22 | All | STA, simulation at clock corners |
| REQ-CLK-002 | Every crossing between the two clock domains shall use one of the structures of section 7.2. | REF-003 CLK-01 | All | CDC analysis |
| REQ-CLK-003 | The AON domain shall need no APB clock edge to detect, filter, debounce and report a wake edge. | User 2026-12-22 | PARA_WAKE_EN = 1 | Simulation, CDC analysis |
| REQ-RESET-001 | Each reset input shall assert asynchronously and release synchronously to its own clock through `m_vlsit_rst_sync`; every register shall take the reset value of the workbook or of section 10. | REF-003 RST-02 | All | Reset test, RDC analysis |
| REQ-RESET-002 | After reset release, no pin event shall be reported before the AON input pipeline is valid. | Release 1.x | All | Simulation |
| REQ-REG-001 | The register map shall be generated from REF-005 by REF-006 with `gpio_version` at offset 0x0 reading 0x00020000. | R-067 | All | Register test |
| REQ-REG-002 | `gpio_hwcfg` shall report the elaboration parameters of section 8. | User 2026-12-22 | All | Register test for each configuration |
| REQ-PPA-001 | The IP shall meet FREQ-001 and FREQ-002 of section 13.1 with the depth targets listed there. | User 2026-12-22 | All | STA |
| REQ-DFT-001 | All flip-flops shall be scan-insertable; `i_dft_scan_mode` shall bypass the reset synchronizers in scan mode. | REF-003 RST-04 | All | DFT rule check |

## 4. Features and configurations

| Configuration ID | Enabled features | Disabled features | Interfaces / widths | Intended use | Verification target |
|---|---|---|---|---|---|
| CFG-FULL (default) | FEAT-001 to FEAT-016 | None | 8 pins, capture 8 bit, FIFO 4, 2 pattern units, 2 pin DMA channels | Delivered default; full regression | All tests |
| CFG-BASE | FEAT-001 to FEAT-007 | FEAT-008 to FEAT-016 | 8 pins | Smallest port of a low-cost MCU | Common tests, REQ-PARAM-002 |
| CFG-MCU32 | FEAT-001 to FEAT-012, FEAT-016 | FEAT-013 to FEAT-015 | 32 pins | Wide port with keypad, encoder and wake-up | Common and input tests at 32 pins |
| CFG-CAM16 | FEAT-001 to FEAT-007, FEAT-013, FEAT-015 | FEAT-008 to FEAT-012, FEAT-014, FEAT-016 | 24 pins, capture 16 bit at LSB 8, FIFO 8 | Camera or parallel ADC front end | Capture and DMA tests |
| CFG-MIN1 | FEAT-001 to FEAT-007 | FEAT-008 to FEAT-016 | 1 pin | Boundary of `PARA_PIN_NUM` | Elaboration and smoke test |

An optional feature disabled by its parameter is **absent**: its logic is not generated; its ports remain (static port list, REF-003) with outputs tied to 0 and inputs unused; its register fields still exist in the generated CSR and store writes, but have no effect, and its status fields read 0 (DEC-001). There is no runtime-disabled hardware other than the enable fields of the workbook.

## 5. Architecture

### 5.1 Overview and block responsibilities

The APB domain holds the register block, the pin output logic, interrupt and event logic, counters, pattern matching, lock and every DMA handshake. The AON domain holds only what must work without the APB clock: the input synchronizers, the glitch filter, the debounce filter and the wake-up detector. The capture path is a separate module because it is optional, has its own FIFO and is sized by three parameters.

| Block | Responsibility | Inputs / outputs | Clock/reset domain | State or storage |
|---|---|---|---|---|
| u_csr (`m_vlsit_csr_gpio`) | APB slave, register storage and decode, write and read events | APB, register fields, sideband events | CLK-APB / RST-APB | All workbook registers |
| u_aon (`m_gpio_aon`) | Pad synchronizer, glitch filter, debounce, wake-up detector, AON side of the clear handshake | `i_pad_in`, AON settings; filtered levels, `o_int_wake`, wake status | CLK-AON / RST-AON | 4 to 9 flops per pin, prescaler |
| u_ctrl (`m_gpio_ctrl`) | Readback, event detection, pin and system interrupts, output data and drive, lock, counters, pattern match, event outputs, output DMA and pin DMA | Filtered levels, register fields; pads out, interrupts, events, DMA | CLK-APB / RST-APB | Output, interrupt, counter and lock state |
| u_cap (`m_gpio_cap`) | Strobe synchronizer, strobe delay, capture FIFO, capture DMA handshake | `i_cap_strb`, capture data, `i_dma_cap_ack`; `o_dma_cap_req`, FIFO status | CLK-APB / RST-APB | FIFO of `PARA_CAP_DEPTH` x `PARA_CAP_W` |
| `m_gpio_hs` (4 instances) | 4-phase DMA request handshake requester | pending, acknowledge; request, done | CLK-APB / RST-APB | FSM hs |
| `m_vlsit_sync`, `m_vlsit_rst_sync`, `m_vlsit_tie` | Library synchronizer, reset synchronizer, tie cells | | per use | |

Fixed trade-offs: (1) pin events are detected in the APB domain from AON-filtered levels, so the interrupt latency includes one crossing; (2) all register storage is in the generated CSR, so unused pin bits of a 32-bit field remain as flops (DEC-001); (3) the capture data reuse the readback path of `gpio_in`.

### 5.2 Block diagram

![GPIO top block diagram (m_gpio_top)](figures/gpio_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "gpio_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 140,
    "gap_v": 110,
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
    "APB",
    "CTLS",
    "PADI",
    "PADO",
    "INT",
    "WAKE",
    "CAPS",
    "CDMA",
    "DMA",
    "CRAPB",
    "CRAON"
  ],
  "blocks": [
    {
      "key": "RSTN",
      "label": [
        "u_rst_sync_aon",
        "(m_vlsit_rst_sync)"
      ],
      "width": 220,
      "row": 0,
      "col": 0,
      "row_name": "u_rst_sync_aon (m_vlsit_rst_sync)",
      "function": "Releases the always-on reset synchronously to the always-on clock; bypassed in scan mode.",
      "source": "Section 14.2"
    },
    {
      "key": "CSR",
      "label": [
        "u_csr",
        "(m_vlsit_csr_gpio)"
      ],
      "width": 220,
      "row": 0,
      "col": 1,
      "row_name": "u_csr (m_vlsit_csr_gpio)",
      "function": "Generated APB slave: stores every register field, decodes reads and writes and reports write and read events.",
      "source": "Section 14.2"
    },
    {
      "key": "TIE",
      "label": [
        "u_dont_touch_tie",
        "(m_vlsit_tie)"
      ],
      "width": 220,
      "row": 0,
      "col": 2,
      "row_name": "u_dont_touch_tie (m_vlsit_tie)",
      "function": "Library tie cells that drive the version number and the configuration report.",
      "source": "Section 14.2"
    },
    {
      "key": "AON",
      "label": [
        "u_aon",
        "(m_gpio_aon)"
      ],
      "width": 180,
      "row": 1,
      "col": 0,
      "row_name": "u_aon (m_gpio_aon)",
      "function": "Always-on input path: pad synchronizer, glitch filter, debounce, wake-up detection and sticky wake status.",
      "source": "Section 14.2"
    },
    {
      "key": "CTRL",
      "label": [
        "u_ctrl",
        "(m_gpio_ctrl)"
      ],
      "width": 180,
      "row": 1,
      "col": 1,
      "row_name": "u_ctrl (m_gpio_ctrl)",
      "function": "Register-clock pin logic: readback, event detection, interrupts, output drive, lock, counters, pattern match, event output and two DMA requesters.",
      "source": "Section 14.2"
    },
    {
      "key": "CAP",
      "label": [
        "u_cap",
        "(m_gpio_cap)"
      ],
      "width": 180,
      "row": 1,
      "col": 2,
      "row_name": "u_cap (m_gpio_cap)",
      "function": "Optional parallel capture: strobe synchronizer, strobe delay, capture buffer and capture DMA requester.",
      "source": "Section 14.2"
    },
    {
      "key": "RSTA",
      "label": [
        "u_rst_sync_apb",
        "(m_vlsit_rst_sync)"
      ],
      "width": 220,
      "row": 2,
      "col": 0,
      "row_name": "u_rst_sync_apb (m_vlsit_rst_sync)",
      "function": "Releases the register-clock reset synchronously to the register clock; bypassed in scan mode.",
      "source": "Section 14.2"
    }
  ],
  "connectors": [
    {
      "id": "RAON",
      "src": "RSTN",
      "src_side": "B",
      "dst": "AON",
      "dst_side": "T"
    },
    {
      "id": "ACFG",
      "src": "CSR",
      "src_side": "L",
      "dst": "AON",
      "dst_side": "R"
    },
    {
      "id": "VER",
      "src": "TIE",
      "src_side": "L",
      "dst": "CSR",
      "dst_side": "R"
    },
    {
      "id": "FLD",
      "src": "CSR",
      "src_side": "B",
      "dst": "CTRL",
      "dst_side": "T"
    },
    {
      "id": "CFLD",
      "src": "CSR",
      "src_side": "R",
      "dst": "CAP",
      "dst_side": "T"
    },
    {
      "id": "LVL",
      "src": "AON",
      "src_side": "B",
      "dst": "CTRL",
      "dst_side": "L"
    },
    {
      "id": "CDAT",
      "src": "CTRL",
      "src_side": "R",
      "dst": "CAP",
      "dst_side": "L"
    },
    {
      "id": "RAPB",
      "src": "RSTA",
      "src_side": "R",
      "dst": "CTRL",
      "dst_side": "B"
    }
  ],
  "externals": [
    {
      "id": "APB",
      "block": "CSR",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "APB",
        "i_apb_*, o_apb_*"
      ]
    },
    {
      "id": "CTLS",
      "block": "CSR",
      "side": "T",
      "dir": "in",
      "pos": 1,
      "text": [
        "CTLS",
        "i_ctrl_*"
      ]
    },
    {
      "id": "CRAON",
      "block": "RSTN",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CRAON",
        "i_clk_aon, i_rst_n_aon"
      ]
    },
    {
      "id": "PADI",
      "block": "AON",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "PADI",
        "i_pad_in"
      ]
    },
    {
      "id": "WAKE",
      "block": "AON",
      "side": "L",
      "dir": "out",
      "pos": 1,
      "text": [
        "o_int_wake"
      ]
    },
    {
      "id": "PADO",
      "block": "CTRL",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "PADO",
        "o_pad_out, o_pad_oe"
      ]
    },
    {
      "id": "INT",
      "block": "CTRL",
      "side": "B",
      "dir": "out",
      "pos": 1,
      "text": [
        "INT",
        "o_int_gpio, o_int_pin,",
        "o_int_sys, o_evt_pin"
      ]
    },
    {
      "id": "DMA",
      "block": "CTRL",
      "side": "B",
      "dir": "out",
      "pos": 3,
      "text": [
        "DMA",
        "*_dma_out_*, *_dma_pin_*"
      ]
    },
    {
      "id": "CAPS",
      "block": "CAP",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "i_cap_strb"
      ]
    },
    {
      "id": "CDMA",
      "block": "CAP",
      "side": "R",
      "dir": "out",
      "pos": 1,
      "text": [
        "CDMA",
        "*_dma_cap_*"
      ]
    },
    {
      "id": "CRAPB",
      "block": "RSTA",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CRAPB",
        "i_clk_apb, i_rst_n_apb"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "APB",
      "name": "APB4 completer",
      "category": "handshake",
      "active": "external -> TOP",
      "signals": "external -> TOP: i_apb_psel, i_apb_penable, i_apb_pwrite, i_apb_paddr, i_apb_pwdata, i_apb_pstrb, i_apb_pprot; TOP -> external: o_apb_pready, o_apb_prdata, o_apb_pslverr"
    },
    {
      "id": "CTLS",
      "name": "Static controls",
      "category": "custom",
      "active": "external -> TOP",
      "signals": "i_ctrl_protect_en, i_ctrl_slverr_en, i_dft_scan_mode"
    },
    {
      "id": "CRAON",
      "name": "Always-on clock and reset",
      "category": "custom",
      "active": "SoC -> TOP",
      "signals": "i_clk_aon, i_rst_n_aon"
    },
    {
      "id": "CRAPB",
      "name": "Register clock and reset",
      "category": "custom",
      "active": "SoC -> TOP",
      "signals": "i_clk_apb, i_rst_n_apb"
    },
    {
      "id": "PADI",
      "name": "Pad inputs",
      "category": "custom",
      "active": "pad ring -> TOP",
      "signals": "i_pad_in (to u_aon and to the readback synchronizers of u_ctrl)"
    },
    {
      "id": "WAKE",
      "name": "Wake-up request",
      "category": "custom",
      "active": "TOP -> power controller",
      "signals": "o_int_wake"
    },
    {
      "id": "PADO",
      "name": "Pad outputs",
      "category": "custom",
      "active": "TOP -> pad ring",
      "signals": "o_pad_out, o_pad_oe"
    },
    {
      "id": "INT",
      "name": "Interrupts and events",
      "category": "custom",
      "active": "TOP -> interrupt controller and event fabric",
      "signals": "o_int_gpio, o_int_pin, o_int_sys, o_evt_pin"
    },
    {
      "id": "DMA",
      "name": "Output and pin DMA handshakes",
      "category": "handshake",
      "active": "TOP -> DMA",
      "signals": "TOP -> DMA: o_dma_out_req, o_dma_pin_req; DMA -> TOP: i_dma_out_ack, i_dout_trig, i_dma_pin_ack"
    },
    {
      "id": "CAPS",
      "name": "Capture strobe",
      "category": "custom",
      "active": "camera -> TOP",
      "signals": "i_cap_strb"
    },
    {
      "id": "CDMA",
      "name": "Capture DMA handshake",
      "category": "handshake",
      "active": "TOP -> DMA",
      "signals": "TOP -> DMA: o_dma_cap_req; DMA -> TOP: i_dma_cap_ack"
    },
    {
      "id": "RAON",
      "name": "Synchronized always-on reset",
      "category": "custom",
      "active": "u_rst_sync_aon -> u_aon",
      "signals": "w_rst_n_aon"
    },
    {
      "id": "RAPB",
      "name": "Synchronized register reset",
      "category": "custom",
      "active": "u_rst_sync_apb -> u_ctrl, u_csr, u_cap",
      "signals": "w_rst_n_apb"
    },
    {
      "id": "ACFG",
      "name": "Always-on settings",
      "category": "custom",
      "active": "u_csr -> u_aon",
      "signals": "o_gpio_dbnc_en_en, o_gpio_dbnc_cfg_presc, o_gpio_dbnc_cfg_len, o_gpio_wake_en_en, o_gpio_wake_fall_fall, o_gpio_wake_both_both"
    },
    {
      "id": "VER",
      "name": "Version and configuration ties",
      "category": "custom",
      "active": "u_dont_touch_tie -> u_csr",
      "signals": "i_gpio_version_ver_major, i_gpio_version_ver_minor, i_gpio_hwcfg_pin_num, i_gpio_hwcfg_cnt_en, i_gpio_hwcfg_dbnc_en, i_gpio_hwcfg_wake_en, i_gpio_hwcfg_evt_en, i_gpio_hwcfg_pm_num, i_gpio_hwcfg_cap_en, i_gpio_hwcfg_cap_w16, i_gpio_hwcfg_cap_dpth, i_gpio_hwcfg_dout_en, i_gpio_hwcfg_pdma_num, i_gpio_hwcfg_lock_en"
    },
    {
      "id": "CFLD",
      "name": "Capture register fields",
      "category": "custom",
      "active": "u_csr -> u_cap",
      "signals": "o_gpio_cap_ctrl_en, o_gpio_cap_ctrl_rise, o_gpio_cap_ctrl_dly, i_gpio_cap_sts_req, i_gpio_cap_sts_empty, i_gpio_cap_sts_full, i_gpio_cap_sts_level, i_gpio_cap_data_data, o_gpio_cap_pop_pop, i_hw_clr_gpio_cap_pop_pop, o_reg_wr_en, o_reg_wr_addr"
    },
    {
      "id": "FLD",
      "name": "Register fields and events",
      "category": "custom",
      "active": "u_csr -> u_ctrl",
      "signals": "o_reg_rd_en, o_reg_rd_addr, o_reg_wr_en, o_reg_wr_addr, o_gpio_oe_oe, i_hw_wdata_gpio_oe_oe, i_hw_we_gpio_oe_oe, o_gpio_out_out, i_hw_wdata_gpio_out_out, i_hw_we_gpio_out_out, o_gpio_out_set_set, i_hw_clr_gpio_out_set_set, o_gpio_out_clr_clr, i_hw_clr_gpio_out_clr_clr, o_gpio_out_tgl_tgl, i_hw_clr_gpio_out_tgl_tgl, o_gpio_od_od, i_hw_wdata_gpio_od_od, i_hw_we_gpio_od_od, i_gpio_in_in, o_gpio_sync_en_sync, o_gpio_irq_raw_p0, i_hw_wdata_gpio_irq_raw_p0, i_hw_we_gpio_irq_raw_p0, o_gpio_irq_raw_p1, i_hw_wdata_gpio_irq_raw_p1, i_hw_we_gpio_irq_raw_p1, o_gpio_irq_raw_p2, i_hw_wdata_gpio_irq_raw_p2, i_hw_we_gpio_irq_raw_p2, o_gpio_irq_raw_p3, i_hw_wdata_gpio_irq_raw_p3, i_hw_we_gpio_irq_raw_p3, o_gpio_irq_raw_p4, i_hw_wdata_gpio_irq_raw_p4, i_hw_we_gpio_irq_raw_p4, o_gpio_irq_raw_p5, i_hw_wdata_gpio_irq_raw_p5, i_hw_we_gpio_irq_raw_p5, o_gpio_irq_raw_p6, i_hw_wdata_gpio_irq_raw_p6, i_hw_we_gpio_irq_raw_p6, o_gpio_irq_raw_p7, i_hw_wdata_gpio_irq_raw_p7, i_hw_we_gpio_irq_raw_p7, o_gpio_irq_raw_p8, i_hw_wdata_gpio_irq_raw_p8, i_hw_we_gpio_irq_raw_p8, o_gpio_irq_raw_p9, i_hw_wdata_gpio_irq_raw_p9, i_hw_we_gpio_irq_raw_p9, o_gpio_irq_raw_p10, i_hw_wdata_gpio_irq_raw_p10, i_hw_we_gpio_irq_raw_p10, o_gpio_irq_raw_p11, i_hw_wdata_gpio_irq_raw_p11, i_hw_we_gpio_irq_raw_p11, o_gpio_irq_raw_p12, i_hw_wdata_gpio_irq_raw_p12, i_hw_we_gpio_irq_raw_p12, o_gpio_irq_raw_p13, i_hw_wdata_gpio_irq_raw_p13, i_hw_we_gpio_irq_raw_p13, o_gpio_irq_raw_p14, i_hw_wdata_gpio_irq_raw_p14, i_hw_we_gpio_irq_raw_p14, o_gpio_irq_raw_p15, i_hw_wdata_gpio_irq_raw_p15, i_hw_we_gpio_irq_raw_p15, o_gpio_irq_raw_p16, i_hw_wdata_gpio_irq_raw_p16, i_hw_we_gpio_irq_raw_p16, o_gpio_irq_raw_p17, i_hw_wdata_gpio_irq_raw_p17, i_hw_we_gpio_irq_raw_p17, o_gpio_irq_raw_p18, i_hw_wdata_gpio_irq_raw_p18, i_hw_we_gpio_irq_raw_p18, o_gpio_irq_raw_p19, i_hw_wdata_gpio_irq_raw_p19, i_hw_we_gpio_irq_raw_p19, o_gpio_irq_raw_p20, i_hw_wdata_gpio_irq_raw_p20, i_hw_we_gpio_irq_raw_p20, o_gpio_irq_raw_p21, i_hw_wdata_gpio_irq_raw_p21, i_hw_we_gpio_irq_raw_p21, o_gpio_irq_raw_p22, i_hw_wdata_gpio_irq_raw_p22, i_hw_we_gpio_irq_raw_p22, o_gpio_irq_raw_p23, i_hw_wdata_gpio_irq_raw_p23, i_hw_we_gpio_irq_raw_p23, o_gpio_irq_raw_p24, i_hw_wdata_gpio_irq_raw_p24, i_hw_we_gpio_irq_raw_p24, o_gpio_irq_raw_p25, i_hw_wdata_gpio_irq_raw_p25, i_hw_we_gpio_irq_raw_p25, o_gpio_irq_raw_p26, i_hw_wdata_gpio_irq_raw_p26, i_hw_we_gpio_irq_raw_p26, o_gpio_irq_raw_p27, i_hw_wdata_gpio_irq_raw_p27, i_hw_we_gpio_irq_raw_p27, o_gpio_irq_raw_p28, i_hw_wdata_gpio_irq_raw_p28, i_hw_we_gpio_irq_raw_p28, o_gpio_irq_raw_p29, i_hw_wdata_gpio_irq_raw_p29, i_hw_we_gpio_irq_raw_p29, o_gpio_irq_raw_p30, i_hw_wdata_gpio_irq_raw_p30, i_hw_we_gpio_irq_raw_p30, o_gpio_irq_raw_p31, i_hw_wdata_gpio_irq_raw_p31, i_hw_we_gpio_irq_raw_p31, o_gpio_irq_en_p0, o_gpio_irq_en_p1, o_gpio_irq_en_p2, o_gpio_irq_en_p3, o_gpio_irq_en_p4, o_gpio_irq_en_p5, o_gpio_irq_en_p6, o_gpio_irq_en_p7, o_gpio_irq_en_p8, o_gpio_irq_en_p9, o_gpio_irq_en_p10, o_gpio_irq_en_p11, o_gpio_irq_en_p12, o_gpio_irq_en_p13, o_gpio_irq_en_p14, o_gpio_irq_en_p15, o_gpio_irq_en_p16, o_gpio_irq_en_p17, o_gpio_irq_en_p18, o_gpio_irq_en_p19, o_gpio_irq_en_p20, o_gpio_irq_en_p21, o_gpio_irq_en_p22, o_gpio_irq_en_p23, o_gpio_irq_en_p24, o_gpio_irq_en_p25, o_gpio_irq_en_p26, o_gpio_irq_en_p27, o_gpio_irq_en_p28, o_gpio_irq_en_p29, o_gpio_irq_en_p30, o_gpio_irq_en_p31, o_gpio_irq_inj_p0, o_gpio_irq_inj_p1, o_gpio_irq_inj_p2, o_gpio_irq_inj_p3, o_gpio_irq_inj_p4, o_gpio_irq_inj_p5, o_gpio_irq_inj_p6, o_gpio_irq_inj_p7, o_gpio_irq_inj_p8, o_gpio_irq_inj_p9, o_gpio_irq_inj_p10, o_gpio_irq_inj_p11, o_gpio_irq_inj_p12, o_gpio_irq_inj_p13, o_gpio_irq_inj_p14, o_gpio_irq_inj_p15, o_gpio_irq_inj_p16, o_gpio_irq_inj_p17, o_gpio_irq_inj_p18, o_gpio_irq_inj_p19, o_gpio_irq_inj_p20, o_gpio_irq_inj_p21, o_gpio_irq_inj_p22, o_gpio_irq_inj_p23, o_gpio_irq_inj_p24, o_gpio_irq_inj_p25, o_gpio_irq_inj_p26, o_gpio_irq_inj_p27, o_gpio_irq_inj_p28, o_gpio_irq_inj_p29, o_gpio_irq_inj_p30, o_gpio_irq_inj_p31, i_gpio_irq_sts_p0, i_gpio_irq_sts_p1, i_gpio_irq_sts_p2, i_gpio_irq_sts_p3, i_gpio_irq_sts_p4, i_gpio_irq_sts_p5, i_gpio_irq_sts_p6, i_gpio_irq_sts_p7, i_gpio_irq_sts_p8, i_gpio_irq_sts_p9, i_gpio_irq_sts_p10, i_gpio_irq_sts_p11, i_gpio_irq_sts_p12, i_gpio_irq_sts_p13, i_gpio_irq_sts_p14, i_gpio_irq_sts_p15, i_gpio_irq_sts_p16, i_gpio_irq_sts_p17, i_gpio_irq_sts_p18, i_gpio_irq_sts_p19, i_gpio_irq_sts_p20, i_gpio_irq_sts_p21, i_gpio_irq_sts_p22, i_gpio_irq_sts_p23, i_gpio_irq_sts_p24, i_gpio_irq_sts_p25, i_gpio_irq_sts_p26, i_gpio_irq_sts_p27, i_gpio_irq_sts_p28, i_gpio_irq_sts_p29, i_gpio_irq_sts_p30, i_gpio_irq_sts_p31, o_gpio_det_en_det, o_gpio_int_lvl_lvl, o_gpio_int_pol_pol, o_gpio_int_both_both, o_gpio_sraw_cap_ovf, i_hw_wdata_gpio_sraw_cap_ovf, i_hw_we_gpio_sraw_cap_ovf, o_gpio_sraw_cap_err, i_hw_wdata_gpio_sraw_cap_err, i_hw_we_gpio_sraw_cap_err, o_gpio_sraw_pm0, i_hw_wdata_gpio_sraw_pm0, i_hw_we_gpio_sraw_pm0, o_gpio_sraw_pm1, i_hw_wdata_gpio_sraw_pm1, i_hw_we_gpio_sraw_pm1, o_gpio_sraw_lck_viol, i_hw_wdata_gpio_sraw_lck_viol, i_hw_we_gpio_sraw_lck_viol, o_gpio_sraw_pd0_miss, i_hw_wdata_gpio_sraw_pd0_miss, i_hw_we_gpio_sraw_pd0_miss, o_gpio_sraw_pd1_miss, i_hw_wdata_gpio_sraw_pd1_miss, i_hw_we_gpio_sraw_pd1_miss, o_gpio_sraw_dout_mis, i_hw_wdata_gpio_sraw_dout_mis, i_hw_we_gpio_sraw_dout_mis, o_gpio_sen_cap_ovf, o_gpio_sen_cap_err, o_gpio_sen_pm0, o_gpio_sen_pm1, o_gpio_sen_lck_viol, o_gpio_sen_pd0_miss, o_gpio_sen_pd1_miss, o_gpio_sen_dout_mis, o_gpio_sinj_cap_ovf, o_gpio_sinj_cap_err, o_gpio_sinj_pm0, o_gpio_sinj_pm1, o_gpio_sinj_lck_viol, o_gpio_sinj_pd0_miss, o_gpio_sinj_pd1_miss, o_gpio_sinj_dout_mis, i_gpio_ssts_cap_ovf, i_gpio_ssts_cap_err, i_gpio_ssts_pm0, i_gpio_ssts_pm1, i_gpio_ssts_lck_viol, i_gpio_ssts_pd0_miss, i_gpio_ssts_pd1_miss, i_gpio_ssts_dout_mis, o_gpio_cnt_en_en, o_gpio_cnt_fall_fall, o_gpio_cnt_both_both, i_gpio_wake_sts_pin, o_gpio_wake_clr_clr, i_hw_clr_gpio_wake_clr_clr, o_gpio_evt_en_en, o_gpio_pm_mask_0_mask, o_gpio_pm_mask_1_mask, o_gpio_pm_val_0_val, o_gpio_pm_val_1_val, o_gpio_pm_ctrl_0_en, o_gpio_pm_ctrl_0_any, o_gpio_pm_ctrl_1_en, o_gpio_pm_ctrl_1_any, i_gpio_pm_sts_m0, i_gpio_pm_sts_m1, o_gpio_lock_key_key, i_hw_clr_gpio_lock_key_key, o_gpio_lock_set_pin, i_hw_clr_gpio_lock_set_pin, i_gpio_lock_sts_pin, o_gpio_dout_ctrl_en, o_gpio_dout_ctrl_trig, o_gpio_dout_mask_mask, o_gpio_dout_data_data, i_hw_clr_gpio_dout_data_data, o_gpio_pdma_ctrl_0_en, o_gpio_pdma_ctrl_0_fall, o_gpio_pdma_ctrl_0_pin, o_gpio_pdma_ctrl_1_en, o_gpio_pdma_ctrl_1_fall, o_gpio_pdma_ctrl_1_pin, o_gpio_edge_cnt_cnt, i_hw_wdata_gpio_edge_cnt_cnt, i_hw_we_gpio_edge_cnt_cnt"
    },
    {
      "id": "LVL",
      "name": "Filtered levels and wake status",
      "category": "custom",
      "active": "u_aon -> u_ctrl",
      "signals": "u_aon -> u_ctrl: w_lvl_aon, w_vld_aon, w_wake_sts_aon, w_clr_ack_tgl; u_ctrl -> u_aon: w_clr_req_tgl, w_clr_mask"
    },
    {
      "id": "CDAT",
      "name": "Capture data and events",
      "category": "custom",
      "active": "u_ctrl -> u_cap",
      "signals": "u_ctrl -> u_cap: w_in_apb (readback levels); u_cap -> u_ctrl: w_cap_ovf, w_cap_err"
    }
  ],
  "legend_note": "The enclosing frame is the top module; blocks inside are its instances. u_cap exists only when PARA_CAP_EN = 1."
}
```

*Figure 5-1. GPIO top block diagram (m_gpio_top). Source: `figures/gpio_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

### 5.3 Transaction and dataflow

1. **Input:** pad, AON synchronizer, glitch filter, optional debounce, AON-to-APB synchronizer (`w_lvl_apb`), edge and level detection, interrupt raw bit, mask, `o_int_pin`. The same detected event feeds the edge counter, the event output and the pin DMA trigger; the synchronized level feeds the pattern-match units.
2. **Output:** APB write, CSR field (`gpio_out`, `gpio_oe`, `gpio_od`), open-drain logic, `o_pad_out` and `o_pad_oe`. Atomic and masked writes are APB writes to write-only registers; the write event loads the new value into `gpio_out` one cycle later.
3. **Capture:** strobe synchronizer, edge detect, delay pipeline, FIFO write of `gpio_in` bits, request, DMA read of `gpio_cap_data`, acknowledge, FIFO pop.
4. **Wake-up:** filtered level in AON, edge detector, sticky status, `o_int_wake`; software clears through a toggle handshake.

### 5.4 Invariants

- `o_pad_out[i]` = 0 whenever `gpio_od.od[i]` = 1 (REQ-FUNC-003).
- At most one register update source acts on `gpio_out` in one cycle, because APB transfers are serialized and take at least 3 cycles (setup, access, wait state).
- A DMA request output is never high while its acknowledge has not returned low since the previous transfer (REQ-IF-002).
- The capture FIFO never holds more than `PARA_CAP_DEPTH` words; a write on full never overwrites.
- A locked pin's `o_pad_oe` and open-drain selection never change until APB reset.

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
| i_pad_in | Input | N | Pad input levels | async; `m_vlsit_sync` to CLK-APB and CLK-AON | Level (held at least 2 AON cycles to be seen) | Pad dependent | Asynchronous | All |
| o_pad_out | Output | N | Pad output data | CLK-APB | Level | 0 | Flop output | All |
| o_pad_oe | Output | N | Pad output enable, active high | CLK-APB | Level | 0 | Flop output | All |
| o_int_gpio | Output | 1 | Combined pin interrupt, OR of o_int_pin | CLK-APB | Level (held until cleared) | 0 | OR of flops | All |
| o_int_pin | Output | N | Per-pin interrupt | CLK-APB | Level (held until cleared) | 0 | Flop outputs | All |
| o_int_sys | Output | 1 | System interrupt, OR of `gpio_ssts` | CLK-APB | Level (held until cleared) | 0 | Flop output | All |
| o_int_wake | Output | 1 | Wake-up request to the power controller | CLK-AON | Level (held until gpio_wake_clr) | 0 | Flop output | All; 0 when PARA_WAKE_EN = 0 |
| o_evt_pin | Output | N | Per-pin event pulse to the SoC event fabric | CLK-APB | Pulse (1 cycle per event) | 0 | Flop outputs | All; 0 when PARA_EVT_EN = 0 |
| i_cap_strb | Input | 1 | Capture strobe | async; `m_vlsit_sync` to CLK-APB | Level (each phase held at least 2 APB cycles) | 0 | Selected edge captures | All; unused when PARA_CAP_EN = 0 |
| o_dma_cap_req | Output | 1 | Capture DMA request | CLK-APB | Level (held until i_dma_cap_ack) | 0 | 4-phase | All; 0 when PARA_CAP_EN = 0 |
| i_dma_cap_ack | Input | 1 | Capture DMA acknowledge | CLK-APB | Level (held until o_dma_cap_req falls) | 0 | 4-phase | All |
| i_dout_trig | Input | 1 | Output DMA trigger | CLK-APB | Pulse (1 cycle per trigger) | 0 | Sampled each cycle | All; unused when PARA_DOUT_EN = 0 |
| o_dma_out_req | Output | 1 | Output DMA request | CLK-APB | Level (held until i_dma_out_ack) | 0 | 4-phase | All; 0 when PARA_DOUT_EN = 0 |
| i_dma_out_ack | Input | 1 | Output DMA acknowledge | CLK-APB | Level (held until o_dma_out_req falls) | 0 | 4-phase | All |
| o_dma_pin_req | Output | 2 | Pin DMA requests, one per channel | CLK-APB | Level (held until i_dma_pin_ack) | 0 | 4-phase | All; channel K is 0 when K is not below PARA_PDMA_NUM |
| i_dma_pin_ack | Input | 2 | Pin DMA acknowledges | CLK-APB | Level (held until o_dma_pin_req falls) | 0 | 4-phase | All |

### 6.3 Protocol behavior

APB transfers are handled entirely by the generated CSR (REF-006); the cases are listed in 11.4. The DMA interfaces use one 4-phase handshake (FSM hs, 10.1):

| Case | Legal behavior | Illegal / unsupported case | IP response | Requirement IDs |
|---|---|---|---|---|
| DMA request | Request rises when work is pending and the acknowledge is low | Acknowledge high while no request | Ignored; FSM stays in its state until the acknowledge is low | REQ-IF-002 |
| DMA acknowledge | Acknowledge rises after the DMA read (capture) or write (output), held until the request falls | Acknowledge pulse shorter than the request fall | Request falls one cycle after the acknowledge is seen high; next request waits for acknowledge low | REQ-IF-002 to REQ-IF-005 |
| Capture strobe | Each phase held at least 2 APB cycles | Shorter phase | Edge may be missed by the synchronizer; not detectable (DEC-005) | REQ-FUNC-016 |
| Output trigger | One-cycle pulse | Pulse while a request is pending | Pulse counted as missed, `gpio_sraw.dout_mis` set | REQ-FUNC-018 |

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
| CDC-001 | pad → CLK-APB | `i_pad_in` readback | `m_vlsit_sync` per pin (2 flops) | RST-APB | Single-bit levels; CDC tool |
| CDC-002 | pad → CLK-AON | `i_pad_in` event path | `m_vlsit_sync` per pin | RST-AON | Single-bit levels |
| CDC-003 | CLK-AON → CLK-APB | filtered levels and a valid flag | `m_vlsit_sync` per bit; event detection waits for the synchronized valid flag | RST-APB | Independent single-bit levels, each held at least 2 AON cycles (REQ-CLK-001) |
| CDC-004 | CLK-APB → CLK-AON | wake clear mask with toggle request; toggle acknowledge back | Bundled data held stable until the synchronized acknowledge toggle returns | Both resets clear the toggles | Data stable 3 AON cycles before use; CDC tool |
| CDC-005 | CLK-APB → CLK-AON | debounce and wake settings (`gpio_dbnc_*`, `gpio_wake_en`, `_fall`, `_both`) | `m_vlsit_sync` per bit; quasi-static | RST-AON | Software changes them only while the feature is disabled (11.2); waived as static in CDC |
| CDC-006 | CLK-AON → CLK-APB | wake status bits | `m_vlsit_sync` per bit | RST-APB | Sticky single-bit levels |
| CDC-007 | async → CLK-APB | `i_cap_strb` | `m_vlsit_sync` | RST-APB | Single bit |

RDC: the two resets are independent. An AON reset alone clears the AON valid flag; CDC-003 then holds the APB-side levels, so no event is created (REQ-RESET-002). An APB reset alone restarts the APB side, which waits for the synchronized valid flag before detecting events.

### 7.3 Reset domains and sequencing

| Reset ID | Port | Polarity / assertion | Sync or async | Scope | Deassertion | Reset value |
|---|---|---|---|---|---|---|
| RST-APB | i_rst_n_apb | Active low | Async assertion, release synchronized by `m_vlsit_rst_sync` | CSR, u_ctrl, u_cap, handshakes | Any time; first APB access 4 cycles after release | Workbook values; section 10 for design state |
| RST-AON | i_rst_n_aon | Active low | Async assertion, release synchronized by `m_vlsit_rst_sync` | u_aon | Any time | Filter and debounce state 0, valid flag 0, wake status 0 |

`i_dft_scan_mode` = 1 routes the reset inputs around the synchronizers (REF-003 RST-04). After reset release the AON valid flag sets after three AON cycles and one stable sample; pin events are detected only afterwards (REQ-RESET-002).

### 7.4 Power intent (if applicable)

The IP has no internal power switch. The SoC may place `m_gpio_aon` in an always-on power domain and the rest in a switchable domain; the boundary signals are then `w_lvl_aon` and the wake status (AON to APB, need isolation to 0) and the CDC-004/CDC-005 signals (APB to AON, need isolation to their reset value). UPF ownership: SoC (DEP-004).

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

Derived local parameters: `LPARA_CAP_PTR_W` = log2(`PARA_CAP_DEPTH`), `LPARA_CAP_CNT_W` = `LPARA_CAP_PTR_W` + 1. In RTL every parameter is `parameter logic [31:0] PARA_*` with the three comment lines of REF-003 PAR-02. The CSR parameter `PARA_GPIO_EDGE_CNT_COUNT` of the counter bank is driven by `PARA_PIN_NUM`.

| Configuration | Parameter overrides | Features/interfaces | Expected hierarchy | Elaboration/lint/synthesis target |
|---|---|---|---|---|
| CFG-FULL | defaults | all | all modules, 4 `m_gpio_hs` | lint, synthesis, full regression |
| CFG-BASE | CNT/DBNC/WAKE/EVT/CAP/DOUT/LOCK_EN = 0, PM_NUM = 0, PDMA_NUM = 0 | common | no u_cap, no `m_gpio_hs` | lint, synthesis, common tests |
| CFG-MCU32 | PIN_NUM = 32, CAP_EN = 0, DOUT_EN = 0, PDMA_NUM = 0 | input options | no u_cap | lint, synthesis, input tests |
| CFG-CAM16 | PIN_NUM = 24, CAP_W = 16, CAP_LSB = 8, CAP_DEPTH = 8, CNT/DBNC/WAKE/EVT/DOUT/LOCK_EN = 0, PM_NUM = 0 | capture, pin DMA | u_cap, 3 `m_gpio_hs` | capture tests |
| CFG-MIN1 | PIN_NUM = 1, as CFG-BASE | common | as CFG-BASE | elaboration, smoke test |

Illegal configurations (any value outside the ranges, or `PARA_CAP_EN` = 1 with `PARA_CAP_LSB` + `PARA_CAP_W` > `PARA_PIN_NUM`) stop elaboration of the verification wrapper and fail lint (REQ-PARAM-003).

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
      "label": "any access",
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
      "label": "any access",
      "expression": "w_wr_evt | w_rd_evt"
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
| ENUM_ST_LOCK_IDLE | Reset; any access after arming | Lock not armed | Hold until the key is written | Write of `gpio_lock_set` sets `gpio_sraw.lck_viol` |
| ENUM_ST_LOCK_ARMED | Key 0xC0DE5AFE written to `gpio_lock_key` | Accept one `gpio_lock_set` write | Hold while no APB access | Write of `gpio_lock_set` ORs its pins into the lock state |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_LOCK_IDLE | ENUM_ST_LOCK_ARMED | key written | write event to `gpio_lock_key` with `gpio_lock_key.key` = 0xC0DE5AFE |
| ENUM_ST_LOCK_ARMED | ENUM_ST_LOCK_IDLE | next access | any read or write event of the CSR; when it is a write of `gpio_lock_set`, the lock state is updated in the same cycle |

### 10.2 Operations

| Operation ID | Inputs / preconditions | Processing semantics | Result / completion | Latency / ordering |
|---|---|---|---|---|
| OP-001 Pin drive | `gpio_oe`, `gpio_out`, `gpio_od` | push-pull: `o_pad_oe[i]` = oe[i], `o_pad_out[i]` = out[i]; open-drain: `o_pad_oe[i]` = oe[i] AND NOT out[i], `o_pad_out[i]` = 0 | Pad level | Registered: 1 cycle after the register update |
| OP-002 Atomic and masked output write | write event of `gpio_out_set`, `_clr`, `_tgl` or `gpio_dout_data` | new out = out OR set; out AND NOT clr; out XOR tgl; (out AND NOT mask) OR (data AND mask) | `gpio_out` loaded through `i_hw_we_gpio_out_out` | 1 cycle after the write event |
| OP-003 Readback | `i_pad_in`, `gpio_sync_en` | sync or direct sample | `gpio_in` | 3 or 1 APB cycles |
| OP-004 Event detection | `w_lvl_apb` (AON-filtered, synchronized), valid flag, trigger type | rise = lvl AND NOT lvl_d; fall = NOT lvl AND lvl_d; level = lvl XOR pol | per-pin event vector `w_evt` | 4 AON + 4 APB cycles from the pad |
| OP-005 Pin interrupt | `w_evt`, `gpio_det_en`, `gpio_irq_inj` rising edge | set raw; sts = raw AND en; `o_int_pin` registered | `gpio_irq_raw`, `o_int_pin`, `o_int_gpio` | +1 cycle for `o_int_pin` |
| OP-006 Edge count | edge per `gpio_cnt_fall`/`_both`, `gpio_cnt_en` | cnt + 1 loaded into `gpio_edge_cnt_i` | count | same cycle as the raw set of the same edge |
| OP-007 Debounce | filtered AON level, `gpio_dbnc_*` | per-pin stable counter counts ticks while sample equals candidate; accept at len | debounced level | len x (presc + 1) AON cycles |
| OP-008 Wake-up | debounced AON level, wake settings | edge sets sticky AON status; `o_int_wake` = OR of status | `o_int_wake`, `gpio_wake_sts` | 1 AON cycle after the filtered edge |
| OP-009 Event output | `w_evt` edge, `gpio_evt_en` | pulse | `o_evt_pin` | 1 cycle after detection |
| OP-010 Pattern match | `w_lvl_apb`, `gpio_pm_*` | AND: all masked bits equal val; OR: any masked bit equals val | `gpio_pm_sts`, `gpio_sraw.pmK` on false-to-true | 1 cycle |
| OP-011 Capture | strobe edge, `gpio_cap_ctrl` | sync, edge detect, delay 1 + dly, FIFO write of `gpio_in` bits | FIFO word, request | 3 + 1 + dly cycles from the strobe edge |
| OP-012 Output DMA | `gpio_dout_ctrl`, `i_dout_trig` | pending in free mode or after a trigger; FSM hs | `o_dma_out_req`; data applied by OP-002 | request 1 cycle after pending |
| OP-013 Pin DMA | edge of selected pin, `gpio_pdma_ctrl_K` | pending set on edge; FSM hs; miss if pending | `o_dma_pin_req[k]` | 1 cycle after detection |
| OP-014 Lock | FSM lock, write events of `gpio_oe`, `gpio_od` | locked bits reloaded from the lock copy; violation flag | `gpio_lock_sts`, `gpio_sraw.lck_viol` | reload 1 cycle after the write |

### 10.3 Cycle-level behavior

**Waveform plan (rule R-024).** Confirmed by the user on 2026-12-23: the proposed list of 18 waveforms plus the corner cases WF-019 to WF-022. Signals named `w_*` and `reg_*` are internal and use the names the RTL shall use.

| Waveform ID | Function / operation | Scenario (success / error / corner) | Signals shown | Figure | Confirmed by user |
|---|---|---|---|---|---|
| WF-001 | APB write and read of a register (IF-001) | success | APB signals, `gpio_oe`, `o_pad_oe` | figures/gpio_wf01_apb_wr_rd.svg | 2026-12-23 |
| WF-002 | APB write with partial strobe and misaligned read (IF-001, ERR-006) | error | APB signals, `o_apb_pslverr` | figures/gpio_wf02_apb_error.svg | 2026-12-23 |
| WF-003 | OP-001, OP-002, OP-003 atomic set and toggle, open-drain, readback | success | APB write, `o_reg_wr_en`, `gpio_out`, pads, `gpio_in` | figures/gpio_wf03_out_atomic.svg | 2026-12-23 |
| WF-004 | OP-004, OP-005 both-edge interrupt and clear | success | `i_pad_in`, `w_lvl_aon`, `w_lvl_apb`, `gpio_irq_raw`, `o_int_pin`, `o_int_gpio` | figures/gpio_wf04_irq_both.svg | 2026-12-23 |
| WF-005 | OP-005 level interrupt set again until the cause is removed | corner | `w_lvl_apb`, raw bit, APB clear | figures/gpio_wf05_irq_level.svg | 2026-12-23 |
| WF-006 | Glitch filter rejecting a 1-cycle AON pulse (REQ-FUNC-005) | error | `i_clk_aon`, `i_pad_in`, synchronizer, `w_lvl_aon` | figures/gpio_wf06_glitch.svg | 2026-12-23 |
| WF-007 | OP-007 debounce of a bouncing key | success | debounce tick, filtered level, stable count, debounced level | figures/gpio_wf07_debounce.svg | 2026-12-23 |
| WF-008 | OP-008 wake-up with `i_clk_apb` stopped and clear handshake | success | clocks, pad, `o_int_wake`, clear toggles, `gpio_wake_sts` | figures/gpio_wf08_wake.svg | 2026-12-23 |
| WF-009 | OP-006 edge count and same-cycle clear | corner | edge, APB clear, `gpio_edge_cnt_0` | figures/gpio_wf09_edge_cnt.svg | 2026-12-23 |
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

| Cycle / event | Input condition | State/action | Output condition |
|---|---|---|---|
| AON t0 | pad changes | first synchronizer flop samples | none |
| AON t2 | two equal samples | filtered level updates (`w_lvl_aon`) | none |
| APB t0..t1 | `w_lvl_aon` changed | two-flop synchronizer | none |
| APB t2 | synchronized level differs from its delayed copy | `w_evt` computed | none |
| APB t3 | event, det = 1 | `gpio_irq_raw` set (hardware load) | `gpio_irq_sts` |
| APB t4 | raw AND en | `o_int_pin` flop set | `o_int_pin`, `o_int_gpio` high |

#### Waveform figures

![WF-001 APB write and read of gpio_oe](figures/gpio_wf01_apb_wr_rd.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p........"},["APB",{"name":"i_apb_psel","wave":"01..01..0"},{"name":"i_apb_penable","wave":"0.1.0.1.0"},{"name":"i_apb_pwrite","wave":"x1..x0..x"},{"name":"i_apb_paddr","wave":"x=..x=..x","data":["0x010","0x010"]},{"name":"i_apb_pwdata","wave":"x=..x....","data":["0x0F"]},{"name":"o_apb_pready","wave":"0..10..10"},{"name":"o_apb_prdata","wave":"0......=0","data":["0x0F"]},{"name":"o_apb_pslverr","wave":"0........"}],["Design",{"name":"gpio_oe.oe","wave":"=...=....","data":["0x00","0x0F"]},{"name":"o_pad_oe[3:0]","wave":"=....=...","data":["0x0","0xF"]}]],"head":{"text":"WF-001 APB write and read of gpio_oe"},"foot":{"text":"One wait state per transfer; the field changes after the write edge, o_pad_oe one cycle later"},"config":{"hscale":2}}
```

*Figure 10-3. WF-001 APB write and read of gpio_oe (source: `figures/gpio_wf01_apb_wr_rd.json`).*

![WF-002 APB partial strobe and misaligned address](figures/gpio_wf02_apb_error.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p........"},{"name":"i_ctrl_slverr_en","wave":"1........"},["APB",{"name":"i_apb_psel","wave":"01..01..0"},{"name":"i_apb_penable","wave":"0.1.0.1.0"},{"name":"i_apb_pwrite","wave":"x1..x0..x"},{"name":"i_apb_paddr","wave":"x=..x=..x","data":["0x014","0x012"]},{"name":"i_apb_pwdata","wave":"x=..x....","data":["0x0F"]},{"name":"o_apb_pready","wave":"0..10..10"},{"name":"o_apb_pslverr","wave":"0..10..10"},{"name":"i_apb_pstrb","wave":"x=..x....","data":["0011"]}],["Design",{"name":"gpio_out.out","wave":"=........","data":["0x00"]}]],"head":{"text":"WF-002 APB partial strobe and misaligned address"},"foot":{"text":"i_ctrl_slverr_en = 1: PSLVERR in the PREADY cycle and no register change"},"config":{"hscale":2}}
```

*Figure 10-4. WF-002 APB partial strobe and misaligned address (source: `figures/gpio_wf02_apb_error.json`).*

![WF-003 Atomic set and toggle, open-drain pin 0, readback](figures/gpio_wf03_out_atomic.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p............."},["APB",{"name":"i_apb_psel","wave":"01..01..0....."},{"name":"i_apb_penable","wave":"0.1.0.1.0....."},{"name":"i_apb_pwrite","wave":"x1..x1..x....."},{"name":"i_apb_paddr","wave":"x=..x=..x.....","data":["set","tgl"]},{"name":"i_apb_pwdata","wave":"x=..x=..x.....","data":["0x05","0x03"]},{"name":"o_apb_pready","wave":"0..10..10....."}],["CSR",{"name":"o_reg_wr_en","wave":"0...10..10...."},{"name":"gpio_out.out","wave":"=....=...=....","data":["0x00","0x05","0x06"]}],["Pads",{"name":"o_pad_out[3:0]","wave":"=.....=...=...","data":["0x0","0x4","0x6"]},{"name":"o_pad_oe[3:0]","wave":"=.....=...=...","data":["0xF","0xE","0xF"]},{"name":"i_pad_in[3:0]","wave":"=.....=...=...","data":["0x0","0x5","0x6"]},{"name":"gpio_in.in","wave":"=........=...=","data":["0x00","0x05","0x06"]}]],"head":{"text":"WF-003 Atomic set and toggle, open-drain pin 0, readback"},"foot":{"text":"gpio_oe = 0x0F, gpio_od = 0x01, pull-up on pin 0; set 0x05 then toggle 0x03; gpio_in with synchronizer"},"config":{"hscale":2}}
```

*Figure 10-5. WF-003 Atomic set and toggle, open-drain pin 0, readback (source: `figures/gpio_wf03_out_atomic.json`).*

![WF-004 Both-edge interrupt of pin 0 and its clear](figures/gpio_wf04_irq_both.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..................."},{"name":"i_clk_aon","wave":"p..................."},{"name":"i_pad_in[0]","wave":"0.1.......0........."},{"name":"w_lvl_aon[0]","wave":"0.....1.......0....."},{"name":"w_lvl_apb[0]","wave":"0.......1.......0..."},{"name":"w_evt[0]","wave":"0.......10......10.."},["APB",{"name":"i_apb_psel","wave":"0.........1..0......"},{"name":"i_apb_penable","wave":"0..........1.0......"},{"name":"i_apb_pwrite","wave":"x.........1..x......"},{"name":"i_apb_paddr","wave":"x.........=..x......","data":["0x040"]},{"name":"i_apb_pwdata","wave":"x.........=..x......","data":["0x01"]},{"name":"o_apb_pready","wave":"0...........10......"}],["Interrupt",{"name":"gpio_irq_raw.p0","wave":"0........1...0...1.."},{"name":"o_int_pin[0]","wave":"0.........1...0...1."},{"name":"o_int_gpio","wave":"0.........1...0...1."}]],"head":{"text":"WF-004 Both-edge interrupt of pin 0 and its clear"},"foot":{"text":"gpio_int_both[0] = 1, gpio_det_en[0] = 1, gpio_irq_en[0] = 1; clocks drawn at the same rate"},"config":{"hscale":1}}
```

*Figure 10-6. WF-004 Both-edge interrupt of pin 0 and its clear (source: `figures/gpio_wf04_irq_both.json`).*

![WF-005 Low-level interrupt set again until the cause is removed](figures/gpio_wf05_irq_level.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..................."},{"name":"w_lvl_apb[0]","wave":"1.0.........1......."},{"name":"w_evt[0]","wave":"0.1.........0......."},["APB",{"name":"i_apb_psel","wave":"0...1..0......1..0.."},{"name":"i_apb_penable","wave":"0....1.0.......1.0.."},{"name":"i_apb_pwrite","wave":"x...1..x......1..x.."},{"name":"i_apb_paddr","wave":"x...=..x......=..x..","data":["0x040","0x040"]},{"name":"i_apb_pwdata","wave":"x...=..x......=..x..","data":["0x01","0x01"]},{"name":"o_apb_pready","wave":"0.....10........10.."}],["Interrupt",{"name":"gpio_irq_raw.p0","wave":"0..1.............0.."},{"name":"o_int_pin[0]","wave":"0...1.............0."}]],"head":{"text":"WF-005 Low-level interrupt set again until the cause is removed"},"foot":{"text":"gpio_int_lvl[0] = 1, gpio_int_pol[0] = 1: the first clear is overridden while the level is active"},"config":{"hscale":1}}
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
{"signal":[{"name":"i_clk_aon","wave":"p..................."},{"name":"i_clk_apb","wave":"l.......p..........."},{"name":"i_pad_in[0]","wave":"0.1................."},{"name":"w_lvl_aon[0]","wave":"0....1.............."},["AON",{"name":"reg_wake_sts[0]","wave":"0.....1.........0..."},{"name":"o_int_wake","wave":"0.....1.........0..."},{"name":"reg_clr_ack_tgl","wave":"0................1.."}],["APB",{"name":"gpio_wake_sts.pin[0]","wave":"0.........1........0"},{"name":"i_apb_psel (wake_clr)","wave":"0..........1..0....."},{"name":"o_apb_pready","wave":"0.............10...."},{"name":"reg_clr_req_tgl","wave":"0.............1....."}]],"head":{"text":"WF-008 Wake-up with i_clk_apb stopped, then status clear"},"foot":{"text":"Drawn in AON cycles; the clear request crosses as a toggle and the acknowledge toggle returns"},"config":{"hscale":1}}
```

*Figure 10-10. WF-008 Wake-up with i_clk_apb stopped, then status clear (source: `figures/gpio_wf08_wake.json`).*

![WF-009 Edge counter with a clear in the cycle of an increment](figures/gpio_wf09_edge_cnt.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..........."},{"name":"w_evt_cnt[0]","wave":"0.1.1..1...."},["APB",{"name":"i_apb_psel","wave":"0....1.....0"},{"name":"i_apb_penable","wave":"0.....1.0.10"},{"name":"i_apb_pwrite","wave":"x....1.....x"},{"name":"i_apb_paddr","wave":"x....=.....x","data":["0x200"]},{"name":"i_apb_pwdata","wave":"x....=.....x","data":["0xFFFFFFFF"]},{"name":"o_apb_pready","wave":"0......10.10"}],{"name":"gpio_edge_cnt_0.cnt","wave":"=..=.=..=..=","data":["5","6","7","8","0"]}],"head":{"text":"WF-009 Edge counter with a clear in the cycle of an increment"},"foot":{"text":"Clear and increment in cycle 7: increment wins (8). Clear in cycle 10 without an edge: 0"},"config":{"hscale":2}}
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
{"signal":[{"name":"i_clk_apb","wave":"p.............."},{"name":"i_dout_trig","wave":"0.10.10...10..."},{"name":"o_dma_out_req","wave":"0..1....0..1..."},["APB",{"name":"i_apb_psel","wave":"0...1..0......."},{"name":"i_apb_penable","wave":"0....1.0......."},{"name":"i_apb_pwrite","wave":"x...1..x......."},{"name":"i_apb_paddr","wave":"x...=..x.......","data":["0x118"]},{"name":"i_apb_pwdata","wave":"x...=..x.......","data":["0xA5"]},{"name":"o_apb_pready","wave":"0.....10......."}],{"name":"o_reg_wr_en","wave":"0......10......"},{"name":"i_dma_out_ack","wave":"0......10......"},{"name":"gpio_out.out","wave":"=.......=......","data":["0x00","0x05"]},{"name":"gpio_sraw.dout_mis","wave":"0.....1........"}],"head":{"text":"WF-015 Triggered DMA output with a missed trigger"},"foot":{"text":"trig = 1, gpio_dout_mask = 0x0F: gpio_out = (0x00 AND NOT 0x0F) OR (0xA5 AND 0x0F)"},"config":{"hscale":1}}
```

*Figure 10-17. WF-015 Triggered DMA output with a missed trigger (source: `figures/gpio_wf15_dout.json`).*

![WF-016 Pin DMA channel 0 on falling edges of pin 3](figures/gpio_wf16_pin_dma.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p............."},{"name":"w_lvl_apb[3]","wave":"1.0.10....10.."},{"name":"o_dma_pin_req[0]","wave":"0..1...0....1."},{"name":"i_dma_pin_ack[0]","wave":"0.....10......"},{"name":"gpio_sraw.pd0_miss","wave":"0.....1......."}],"head":{"text":"WF-016 Pin DMA channel 0 on falling edges of pin 3"},"foot":{"text":"gpio_pdma_ctrl_0: en = 1, fall = 1, pin = 3; the edge in cycle 5 finds a pending request"},"config":{"hscale":2}}
```

*Figure 10-18. WF-016 Pin DMA channel 0 on falling edges of pin 3 (source: `figures/gpio_wf16_pin_dma.json`).*

![WF-017 Lock sequence of pin 0 and a violating write](figures/gpio_wf17_lock.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..............."},["APB",{"name":"i_apb_psel","wave":"01..01..01..0..."},{"name":"i_apb_penable","wave":"0.1.0.1.0.1.0..."},{"name":"i_apb_pwrite","wave":"x1..x1..x1..x..."},{"name":"i_apb_paddr","wave":"x=..x=..x=..x...","data":["key","set","oe"]},{"name":"i_apb_pwdata","wave":"x=..x=..x=..x...","data":["C0DE5AFE","0x01","0x00"]},{"name":"o_apb_pready","wave":"0..10..10..10..."}],{"name":"o_reg_wr_en","wave":"0...10..10..10.."},{"name":"reg_lock_st","wave":"=....=...=......","data":["IDLE","ARMED","IDLE"]},{"name":"gpio_lock_sts.pin","wave":"=........=......","data":["0x00","0x01"]},{"name":"gpio_oe.oe","wave":"=...........==..","data":["0x01","0x00","0x01"]},{"name":"o_pad_oe[0]","wave":"1..............."},{"name":"gpio_sraw.lck_viol","wave":"0............1.."}],"head":{"text":"WF-017 Lock sequence of pin 0 and a violating write"},"foot":{"text":"gpio_oe = 0x01 before the sequence; o_pad_oe uses the locked copy, so the pad never changes"},"config":{"hscale":1.5}}
```

*Figure 10-19. WF-017 Lock sequence of pin 0 and a violating write (source: `figures/gpio_wf17_lock.json`).*

![WF-018 Reset release with a pad already high](figures/gpio_wf18_reset.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p..........."},{"name":"i_rst_n_aon","wave":"0.1........."},{"name":"i_rst_n_apb","wave":"0.1........."},{"name":"i_pad_in[0]","wave":"1..........."},{"name":"w_lvl_aon[0]","wave":"0......1...."},{"name":"reg_aon_vld","wave":"0......1...."},{"name":"w_lvl_apb[0]","wave":"0........1.."},{"name":"w_vld_apb","wave":"0........1.."},{"name":"gpio_irq_raw.p0","wave":"0..........."}],"head":{"text":"WF-018 Reset release with a pad already high"},"foot":{"text":"The first valid level loads the delayed copy without an event; clocks drawn at the same rate"},"config":{"hscale":2}}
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
{"signal":[{"name":"i_clk_apb","wave":"p......."},["APB",{"name":"i_apb_psel","wave":"01..0..."},{"name":"i_apb_penable","wave":"0.1.0..."},{"name":"i_apb_pwrite","wave":"x1..x..."},{"name":"i_apb_paddr","wave":"x=..x...","data":["0x040"]},{"name":"i_apb_pwdata","wave":"x=..x...","data":["0x03"]},{"name":"o_apb_pready","wave":"0..10..."}],{"name":"w_evt[1:0]","wave":"=..==...","data":["0","1","0"]},{"name":"gpio_irq_raw[1:0]","wave":"=...=...","data":["0x03","0x01"]}],"head":{"text":"WF-021 Software clear and hardware set of gpio_irq_raw in one cycle"},"foot":{"text":"Write 1 to clear pins 0 and 1 while pin 0 has a new event: pin 0 stays set"},"config":{"hscale":2}}
```

*Figure 10-23. WF-021 Software clear and hardware set of gpio_irq_raw in one cycle (source: `figures/gpio_wf21_raw_race.json`).*

![WF-022 Lock key followed by another access](figures/gpio_wf22_lock_disarm.svg)

```wavedrom
{"signal":[{"name":"i_clk_apb","wave":"p.............."},["APB",{"name":"i_apb_psel","wave":"01..01..01..0.."},{"name":"i_apb_penable","wave":"0.1.0.1.0.1.0.."},{"name":"i_apb_pwrite","wave":"x1..x0..x1..x.."},{"name":"i_apb_paddr","wave":"x=..x=..x=..x..","data":["key","in","set"]},{"name":"i_apb_pwdata","wave":"x=..x...x=..x..","data":["C0DE5AFE","0x01"]},{"name":"o_apb_pready","wave":"0..10..10..10.."}],{"name":"o_reg_wr_en","wave":"0...10......10."},{"name":"o_reg_rd_en","wave":"0.......10....."},{"name":"reg_lock_st","wave":"=....=...=.....","data":["IDLE","ARMED","IDLE"]},{"name":"gpio_lock_sts.pin","wave":"=..............","data":["0x00"]},{"name":"gpio_sraw.lck_viol","wave":"0............1."}],"head":{"text":"WF-022 Lock key followed by another access"},"foot":{"text":"The read of gpio_in disarms the lock; the later gpio_lock_set write is ignored and flagged"},"config":{"hscale":1.5}}
```

*Figure 10-24. WF-022 Lock key followed by another access (source: `figures/gpio_wf22_lock_disarm.json`).*

### 10.4 Arbitration, buffering, and throughput

- `gpio_out` has four hardware update sources (set, clear, toggle, masked data); they cannot coincide because each needs its own APB write. The `rwi` priority (software write first) is therefore never exercised between them.
- Capture throughput: one word per handshake; the request falls one cycle after the acknowledge and rises again one cycle after the acknowledge is low, so the DMA path allows one word per 3 APB cycles plus the DMA latency. The strobe phases must each last at least 2 APB cycles (strobe below f(CLK-APB)/4, 125 MHz at 500 MHz) and successive strobe edges must be at least 2 + `gpio_cap_ctrl.dly` cycles apart. The FIFO absorbs a DMA stall of `PARA_CAP_DEPTH` - 1 strobe periods.
- Edge counting rate per pin: at most one edge per 2 AON cycles (glitch filter), at most 50 M edges/s at 100 MHz.
- Pin DMA and output DMA have one outstanding request each; extra triggers set a miss flag and are not queued.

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
| Workbook revision / date | 2.0-draft1, 2026-12-22 |
| CSR generator | APB-CSR-Generator v3.3 (`https://github.com/nguyenquanicd/APB-CSR-Generator`); register event sideband enabled |
| CSR module name | `m_vlsit_csr_gpio` |
| Register prefix | `gpio` |
| IP version | 2.0 (`gpio_version` = 0x00020000) |
| Asynchronous | 0 (one clock, `i_clk_apb`) |
| APB clock and register clock | CLK-APB for both; `i_clk_reg` and `i_rst_n_reg` of the CSR are tied to `i_clk_apb` and the synchronized APB reset |
| Source of `i_protect_en` and `i_slverr_en` | Top ports `i_ctrl_protect_en` and `i_ctrl_slverr_en`, constant after reset |
| Repeated registers | `gpio_pm_mask`, `gpio_pm_val`, `gpio_pm_ctrl`, `gpio_pdma_ctrl`: FIXED, 2 copies; `gpio_edge_cnt`: PARAMETERIZED, `PARA_GPIO_EDGE_CNT_COUNT` = `PARA_PIN_NUM` (max 32) |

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
| S03 | Configure outputs | O (pins used as outputs) | APB write | `gpio_out`, `gpio_od`, then `gpio_oe` | Sets a defined level before the driver turns on |
| S04 | Configure input filters | O (debounce present and needed) | APB write | `gpio_dbnc_cfg`, `gpio_dbnc_en` | Removes switch bounce |
| S05 | Configure interrupts | O (pins used as interrupts) | APB write | `gpio_int_lvl`, `gpio_int_pol`, `gpio_int_both`, `gpio_det_en`, clear `gpio_irq_raw`, `gpio_irq_en` | Arms pin interrupts |
| S06 | Configure options | O (per option) | APB write | sequences 11.2.5 to 11.2.15 | Starts counters, wake-up, events, pattern match, capture, DMA output, pin DMA |
| S07 | Lock configuration | O (PARA_LOCK_EN = 1) | APB write | `gpio_lock_key`, `gpio_lock_set` | Protects the pin configuration |
| S08 | Operate | M | APB read/write, interrupts, DMA | `gpio_in`, `gpio_out_set`, `gpio_irq_sts`, ... | Normal use |

#### 11.2.2 Initialization

**Scope and prerequisites:** all configurations; both clocks running; resets released.

**Limitations:** the first 4 APB cycles after reset release are not accessed; pin events are reported only after the AON valid flag (about 4 AON + 3 APB cycles).

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| I01 | Read version | M | APB read | `gpio_version` = 0x00020000 | Selects the version 2 driver |
| I02 | Read configuration | M | APB read | `gpio_hwcfg` all fields | Sizes pin masks and skips absent options |
| I03 | Preset output data | O (output pins) | APB write | `gpio_out.out` | Defines the level before the driver is enabled |
| I04 | Select drive type | O (open-drain pins) | APB write | `gpio_od.od` = 1 for open-drain pins | Avoids driving a shared line high |
| I05 | Enable drivers | O (output pins) | APB write | `gpio_oe.oe` | Turns the pad drivers on |
| I06 | Select readback path | O (same-clock inputs) | APB write | `gpio_sync_en.sync` = 0 for those pins | Cuts readback latency to 1 cycle |
| I07 | Clear reset events | M | APB write | `gpio_irq_raw` = 0xFFFFFFFF, `gpio_sraw` = 0xFF | Removes events created while the inputs settled |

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
| M302 | Clear | M | APB write | `gpio_edge_cnt_i.cnt` = 0xFFFFFFFF | Starts from 0 |
| M303 | Start | M | APB write | `gpio_cnt_en.en` = 1 | Counts |
| M304 | Read | M | APB read | `gpio_edge_cnt_i.cnt` | Gets the count |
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

**Limitations:** wake settings are changed only while `gpio_wake_en` of the pin is 0; wait for `gpio_wake_sts` to clear after each clear write.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| M501 | Select edge | M | APB write | `gpio_wake_fall`, `gpio_wake_both` | Chooses the wake edge |
| M502 | Clear status | M | APB write and poll | `gpio_wake_clr.clr` = pins; poll `gpio_wake_sts.pin` = 0 | Starts from a clean status |
| M503 | Arm | M | APB write | `gpio_wake_en.en` = pins | Enables detection |
| M504 | Enter sleep | M | Power controller (SoC) | N/A: SoC stops `i_clk_apb` | AON keeps detecting |
| M505 | Wake | M | `o_int_wake` to power controller | N/A: AON hardware | Power controller restarts the clocks |
| M506 | Read cause and clear | M | APB read and write | `gpio_wake_sts.pin`, `gpio_wake_clr.clr` | Releases `o_int_wake` |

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

**Limitations:** the event uses the interrupt trigger type of the pin; a level trigger gives one pulse when the level becomes active.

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

### 11.3 CSR connection to the design

| Workbook register.field | Direction at the CSR | Design signal | Clock domain of the signal | Behavior notes |
|---|---|---|---|---|
| gpio_version.ver_major, ver_minor | status in | `m_vlsit_tie` cells, 0x0002 and 0x0000 | constant | One tie cell per bit (R-067) |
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
| gpio_cnt_*, gpio_edge_cnt_i.cnt | out / hardware load | u_ctrl counters | CLK-APB | Increment loads cnt + 1 |
| gpio_dbnc_*, gpio_wake_en, _fall, _both | control out | u_aon through CDC-005 | CLK-APB to CLK-AON | Quasi-static |
| gpio_wake_sts.pin | status in | u_aon status through CDC-006 | CLK-AON to CLK-APB | |
| gpio_wake_clr.clr | control out (wo) | u_ctrl toggle request, CDC-004 | CLK-APB | Write event starts the handshake |
| gpio_evt_en.en | control out | u_ctrl event output | CLK-APB | |
| gpio_pm_mask_K, gpio_pm_val_K, gpio_pm_ctrl_K, gpio_pm_sts | out / in | u_ctrl pattern match | CLK-APB | |
| gpio_lock_key.key, gpio_lock_set.pin, gpio_lock_sts.pin | out / out / in | u_ctrl FSM lock | CLK-APB | Write and read events advance FSM lock |
| gpio_cap_ctrl.*, gpio_cap_sts.*, gpio_cap_data.data, gpio_cap_pop.pop | out / in / in / out | u_cap | CLK-APB | Pop by write event |
| gpio_dout_ctrl.*, gpio_dout_mask.mask | control out | u_ctrl output DMA | CLK-APB | |
| gpio_pdma_ctrl_K.* | control out | u_ctrl pin DMA | CLK-APB | |

The version and configuration fields are driven by library tie cells through `m_vlsit_tie`, never by constants on ports or by registers. A hardware load to a `w1c` field wins over a software clear, so a new event is kept. A software write to an `rwi` field wins over a hardware load in the same cycle; this cannot happen for `gpio_out`, `gpio_oe` and `gpio_od` because their loads follow a write event by one cycle and APB transfers last at least 3 cycles.

### 11.4 APB access behavior of the CSR

| Case | Behavior |
|---|---|
| Normal read or write | `PREADY` after 1 wait state (Asynchronous = 0) |
| Write with PSTRB not all ones | PSLVERR and no change when `i_ctrl_slverr_en` = 1; whole-word write when 0 |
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

Simultaneous errors set their own bits; there is no precedence between bits.

## 13. Performance, power, and area

| Metric ID | Metric | Target / limit | Conditions | Measurement method | Hard / goal |
|---|---|---|---|---|---|
| PPA-001 | Maximum frequency | CLK-APB 500 MHz, CLK-AON 100 MHz | worst corner of the target library | STA | Hard |
| PPA-002 | Area | below 15 kGE for CFG-FULL at 8 pins; below 6 kGE for CFG-BASE | NAND2-equivalent | Synthesis | Goal |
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
| DP-002 | u_ctrl edge counter | `gpio_edge_cnt_i` -> same | about 16 FO4: 32-bit parallel-prefix incrementer 12 FO4 plus load mux 4 FO4 | FREQ-001 | meets target; the RTL shall use an incrementer with logarithmic carry (no ripple) | none | REQ-FUNC-011 |
| DP-003 | u_ctrl pattern match | `w_lvl_apb` flops -> `gpio_sraw.pmK` | about 12 FO4: XNOR, 32-input AND/OR tree 8 FO4, edge detect | FREQ-001 | meets target | none | REQ-FUNC-015 |
| DP-004 | u_ctrl output merge | write event flop -> `gpio_out` | about 10 FO4: 4-way merge and hardware-load mux | FREQ-001 | meets target | none | REQ-FUNC-002 |
| DP-005 | u_ctrl interrupt OR | `o_int_pin` flops -> `o_int_gpio` | 5 FO4 (32-input OR) | FREQ-001 output budget | meets target | none | REQ-FUNC-008 |
| DP-006 | u_cap FIFO head mux | read pointer -> `gpio_cap_data` in the CSR read mux | about 8 FO4 (16-way mux) plus DP-001 | FREQ-001 | the head mux is registered as a status input; meets target | none | REQ-FUNC-016 |
| DP-007 | u_aon debounce | stable counter -> same | about 10 FO4 (4-bit compare and increment, 20-bit prescaler decrement 14 FO4) | FREQ-002 | meets target | none | REQ-FUNC-012 |

## 14. RTL implementation contract

### 14.1 Required coding baseline

The VLSIT RTL Design Rules v2 (REF-003) are the mandatory RTL coding authority; no project-local exception is allowed. Parameters are `parameter logic [31:0] PARA_*` with the three PAR-02 comment lines; derived values are `LPARA_*`. Every CDC uses `m_vlsit_sync`; every reset release uses `m_vlsit_rst_sync`; tie cells use `m_vlsit_tie`. Each RTL file header contains Project, Author (the name of the RTL designer, user), AI Flow, AI Flow Page, Date and Description. The remainder or wrap behaviors of section 9 are implemented by dropping the carry of power-of-two widths; no `%` operator is used.

### 14.2 RTL hierarchy

| Module | Responsibility | Parent / instance | Clock/reset domains | Interface | Source | Module specification |
|---|---|---|---|---|---|---|
| m_gpio_top | IP top: instances, reset synchronizers, tie cells, port mapping | none | both | all ports of 6.2 | top | N/A: described by this file |
| m_vlsit_csr_gpio | APB slave and registers | m_gpio_top / u_csr | CLK-APB | APB, fields, sideband | generated | [VLSIT_GPIO_CSR.xlsx](VLSIT_GPIO_CSR.xlsx) |
| m_gpio_aon | AON input path, debounce, wake-up | m_gpio_top / u_aon | CLK-AON, CDC to CLK-APB | pads, levels, wake | new | [M01](modules/M01_m_gpio_aon.md) |
| m_gpio_ctrl | APB-domain pin logic: readback, events, interrupts, outputs, lock, counters, pattern match, events, output and pin DMA | m_gpio_top / u_ctrl | CLK-APB | CSR fields, pads, interrupts, DMA | new | [M02](modules/M02_m_gpio_ctrl.md) |
| m_gpio_cap | Capture strobe, delay, FIFO | m_gpio_top / u_cap (generated when PARA_CAP_EN = 1) | CLK-APB | strobe, capture CSR fields, DMA | new | [M03](modules/M03_m_gpio_cap.md) |
| m_gpio_hs | 4-phase DMA requester (FSM hs) | u_cap / u_hs; u_ctrl / u_hs_out, u_hs_pin_0, u_hs_pin_1 | CLK-APB | pending, request, acknowledge | new | [M04](modules/M04_m_gpio_hs.md) |
| m_vlsit_sync | 2-flop synchronizer cell wrapper | several | destination clock | 1 bit | reused | SoC library documentation (DEP-002) |
| m_vlsit_rst_sync | Reset synchronizer | m_gpio_top / u_rst_sync_apb, u_rst_sync_aon | per domain | reset | reused | SoC library documentation (DEP-002) |
| m_vlsit_tie | Tie cells | m_gpio_top / u_dont_touch_tie_* | none | constants | reused | SoC library documentation (DEP-002) |

Why each separate module: `m_vlsit_csr_gpio` is generated; `m_gpio_aon` is the only AON-domain logic and may sit in an always-on power domain; `m_gpio_ctrl` holds all APB-domain pin logic (estimated above 200 lines, ten function blocks); `m_gpio_cap` is optional and parameterized by three parameters (estimated about 180 lines, kept separate because it is absent in most configurations and owns its own FIFO); `m_gpio_hs` is shared by four instances in two modules. The library wrappers are technology boundaries.

### 14.3 Synthesis assumptions

| Item | Value / source |
|---|---|
| Top / source file list | `rtl/filelist.f` of release 2.0 (to be written) |
| Frontend version and options | Yosys of OSS CAD Suite 2026-12-20 for checks; production synthesis tool of the SoC |
| Parameters/configuration | CFG-FULL, CFG-BASE, CFG-MCU32, CFG-CAM16, CFG-MIN1 |
| Libraries/corners | SoC library, worst corner (DEP-002) |
| Memory flow | Flip-flop FIFO; no memory macro |
| Lint rule configuration | VLSIT rule checker and Verilator lint |

## 15. Verification specification

### 15.1 Scope and strategy

Block-level simulation of `m_gpio_top` in the five configurations with an APB bus functional model, pad drivers, a DMA responder and a reference model; formal properties for FSM hs, open-drain and the lock; CDC and RDC analysis; lint and synthesis checks. Seeds are recorded per run. The release 1.x verification environment under `verification/` does not apply to release 2.0 (DEC-006).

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
| TEST-008 | REQ-FUNC-013, REQ-CLK-003 | Wake edge with `i_clk_apb` stopped; clear handshake | `o_int_wake` set and cleared | Directed | CFG-FULL |
| TEST-009 | REQ-FUNC-014 | Events with interrupt masked | one pulse per event | Directed | CFG-FULL |
| TEST-010 | REQ-FUNC-015 | AND and OR patterns entering and leaving | one event per entry | Directed and random | CFG-FULL, CFG-MCU32 |
| TEST-011 | REQ-FUNC-016, REQ-FUNC-017, REQ-IF-002, REQ-IF-003 | Strobe streams with DMA delays; overflow; pipeline error | words in order; flags | Directed and random | CFG-FULL, CFG-CAM16 |
| TEST-012 | REQ-FUNC-018, REQ-IF-004 | Free and triggered output DMA; missed trigger | masked updates; flag | Directed | CFG-FULL |
| TEST-013 | REQ-FUNC-019, REQ-IF-005 | Pin DMA edges with slow acknowledge | requests; miss flags | Directed | CFG-FULL, CFG-CAM16 |
| TEST-014 | REQ-FUNC-020 | Lock sequence, violation, wrong order | lock state; restore; flag | Directed | CFG-FULL |
| TEST-015 | REQ-RESET-001, REQ-RESET-002 | Reset with pads high; AON-only and APB-only resets | no event before valid; reset values | Directed | all |
| TEST-016 | REQ-PARAM-001, REQ-PARAM-002, REQ-PARAM-003 | Elaborate all configurations and illegal ones | ports, tie-offs, elaboration stop | Elaboration and smoke | all |
| TEST-017 | REQ-CLK-001, REQ-CLK-002 | Clock ratio sweep; CDC tool run | no lost level; clean CDC | Simulation, CDC | CFG-FULL |
| TEST-018 | REQ-PPA-001 | Synthesis and STA at 500 MHz / 100 MHz | timing met | STA | CFG-FULL, CFG-MCU32 |
| TEST-019 | REQ-DFT-001 | Scan insertion check | all flops scannable | DFT rule check | CFG-FULL |

### 15.3 Assertions and coverage

| Property / coverage ID | Intent | Requirements | Checker / source set | Acceptance criterion |
|---|---|---|---|---|
| SVA-001 | Request never rises while acknowledge is high | REQ-IF-002 | verification | proven for all `m_gpio_hs` |
| SVA-002 | Open-drain pin never driven high | REQ-FUNC-003 | verification | proven |
| SVA-003 | Locked `o_pad_oe` bit never changes | REQ-FUNC-020 | verification | proven |
| SVA-004 | FIFO count within 0 to PARA_CAP_DEPTH | REQ-FUNC-016 | verification | proven |
| COV-001 | Every trigger type x detect enable x mask | REQ-FUNC-006 to REQ-FUNC-009 | verification | 100 percent |
| COV-002 | Every system event set and cleared | REQ-FUNC-010 | verification | 100 percent |

### 15.4 Formal, CDC, and RDC

| Analysis | Scope | Assumptions / constraints | Evaluation method |
|---|---|---|---|
| Formal | `m_gpio_hs`, open-drain, lock | acknowledge synchronous | bounded proof depth 30, then full proof |
| CDC / RDC | CDC-001 to CDC-007, two resets | CDC-005 waived as static with the 11.2 rule | CDC tool report reviewed |

## 16. DFT and testability

| Topic | Requirement / decision |
|---|---|
| Scan architecture and scan eligibility | All flops scannable; the FIFO data flops are scannable |
| Scan/test clocks, controls, reset behavior | `i_dft_scan_mode` bypasses `m_vlsit_rst_sync` so resets are controllable |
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
| `i_pad_in`, `i_cap_strb` | Input | async | none | SoC | synchronizer | all | syn/gpio.sdc |

#### 17.1.3 Timing exception inventory

| Exception ID | Type / SDC command | From | Through | To | Value and setup/hold/min/max meaning | Mode / condition | Technical rationale |
|---|---|---|---|---|---|---|---|
| EXC-001 | set_clock_groups -asynchronous | CLK-APB | - | CLK-AON | no timing between the groups | all | Crossings use CDC-001 to CDC-007 |
| EXC-002 | set_max_delay -datapath_only | `i_pad_in`, `i_cap_strb` | - | first synchronizer flops | one destination period | all | Bounds skew between bits of asynchronous inputs |
| EXC-003 | set_max_delay -datapath_only | CDC-004 bundled data flops | - | AON capture flops | one CLK-AON period | all | Data must arrive before the synchronized toggle |

### 17.2 Physical assumptions

| Topic | Requirement / assumption |
|---|---|
| Hard/memory macros and views | none |
| Floorplan, placement region, pin placement | Place `m_gpio_aon` in the always-on region when the SoC uses one |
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
| ECC/parity and fault detection | None, by decision DEC-004 | none |
| Safety goal / integrity level | No integrity level assigned; the lock supports firmware-fault protection | TEST-014 |
| Diagnostics, fail-safe state, recovery | Error flags of section 12; reset releases the lock | TEST-005 |

## 19. Requirement-to-verification traceability

| Requirement ID | RTL module/location | Test/property | Verification method / analysis | Configuration |
|---|---|---|---|---|
| REQ-PARAM-001 | m_gpio_top | TEST-016 | Elaboration and simulation | all |
| REQ-PARAM-002 | m_gpio_top, m_gpio_ctrl | TEST-016 | Elaboration and synthesis | CFG-BASE |
| REQ-PARAM-003 | verification wrapper | TEST-016 | Elaboration | illegal |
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
| REQ-FUNC-013 | m_gpio_aon | TEST-008 | Simulation | CFG-FULL |
| REQ-FUNC-014 | m_gpio_ctrl | TEST-009 | Simulation | CFG-FULL |
| REQ-FUNC-015 | m_gpio_ctrl | TEST-010 | Simulation | CFG-FULL |
| REQ-FUNC-016 | m_gpio_cap | TEST-011, SVA-004 | Simulation, formal | CFG-FULL, CFG-CAM16 |
| REQ-FUNC-017 | m_gpio_cap | TEST-011 | Simulation | CFG-FULL |
| REQ-FUNC-018 | m_gpio_ctrl | TEST-012 | Simulation | CFG-FULL |
| REQ-FUNC-019 | m_gpio_ctrl | TEST-013 | Simulation | CFG-FULL |
| REQ-FUNC-020 | m_gpio_ctrl | TEST-014, SVA-003 | Simulation, formal | CFG-FULL |
| REQ-IF-001 | m_vlsit_csr_gpio | TEST-001 | Simulation with protocol checker | all |
| REQ-IF-002 | m_gpio_hs | TEST-011, SVA-001 | Simulation, formal | CFG-FULL |
| REQ-IF-003 | m_gpio_cap | TEST-011 | Simulation | CFG-FULL |
| REQ-IF-004 | m_gpio_ctrl | TEST-012 | Simulation | CFG-FULL |
| REQ-IF-005 | m_gpio_ctrl | TEST-013 | Simulation | CFG-FULL |
| REQ-CLK-001 | m_gpio_aon, m_gpio_ctrl | TEST-017 | Simulation, STA | CFG-FULL |
| REQ-CLK-002 | all | TEST-017 | CDC analysis | CFG-FULL |
| REQ-CLK-003 | m_gpio_aon | TEST-008 | Simulation | CFG-FULL |
| REQ-RESET-001 | m_gpio_top | TEST-015 | Simulation, RDC | all |
| REQ-RESET-002 | m_gpio_aon, m_gpio_ctrl | TEST-015 | Simulation | all |
| REQ-REG-001 | m_vlsit_csr_gpio | TEST-001 | Simulation | all |
| REQ-REG-002 | m_gpio_top | TEST-001 | Simulation | all |
| REQ-PPA-001 | all | TEST-018 | STA | CFG-FULL |
| REQ-DFT-001 | m_gpio_top | TEST-019 | DFT check | CFG-FULL |

## 20. Assumptions, dependencies, and decisions

| ID | Type | Assumption / dependency / unresolved decision | Technical impact / version / configuration | Resolution / status |
|---|---|---|---|---|
| ASM-002 | Assumption | Depth targets 30 FO4 (CLK-APB) and 60 FO4 (CLK-AON) derived from the user frequencies with 25 percent overhead and FO4 up to 50 ps | Architecture sizing of 13.2 | Proposed by Claude 2026-12-22; confirm with the library |
| ASM-003 | Assumption | The register event sideband pulse `o_reg_wr_en` of the generator is valid in the cycle the `wo` field is written, so the design may use the field value one cycle later | OP-002, FSM lock, wake clear, capture pop | Confirm with generator v3.3 simulation before RTL |
| ASM-004 | Assumption | The SoC DMA controller and its acknowledges run in CLK-APB | IF-005 to IF-007 | Integration check |
| ASM-010 | Assumption | Typical values of section 1.4 come from public device data and the research report, not from a named customer | Parameter ranges and test corners | Review with product owner |
| DEP-001 | Dependency | SoC DMA controller with 4-phase request/acknowledge pairs | DMA features | SoC |
| DEP-002 | Dependency | Library wrappers `m_vlsit_sync`, `m_vlsit_rst_sync`, `m_vlsit_tie` | CDC, reset, version | SoC library |
| DEP-003 | Dependency | SoC event fabric for `o_evt_pin` | FEAT-011 | SoC |
| DEP-004 | Dependency | UPF owned by the SoC when `m_gpio_aon` is in an always-on domain | 7.4 | SoC |
| DEC-007 | Decision | `gpio_irq_raw`, `gpio_irq_en`, `gpio_irq_inj` and `gpio_irq_sts` have one 1-bit field per pin (`p0` to `p31`), because a hardware load of the generator replaces the whole field: with one 32-bit `w1c` field, an event of one pin in the cycle of a software clear would undo the clear of every other pin | 128 field ports instead of 4 vectors; the RTL concatenates them | Decided by Claude 2026-12-23 from the generator reference (R-049); R-040 kept (identical fields) |
| DEC-001 | Decision | The generator builds 32-bit per-pin fields; bits at and above `PARA_PIN_NUM` and fields of absent options store writes but have no effect, and status inputs for them are tied to 0 | Area of unused flops; software sees written values | Accepted 2026-12-22 (generator limit, R-049) |
| DEC-002 | Decision | Atomic set, clear, toggle and masked writes use `wo` registers plus the register event sideband, because the generator has no set-only or write-event field type | Needs generator with sideband (v3.0 or later) | Accepted 2026-12-22 (R-049) |
| DEC-003 | Decision | Writes with a partial PSTRB are rejected (generator behavior); software writes full words | Driver | Accepted 2026-12-22 (R-049) |
| DEC-004 | Decision | No ECC or parity on registers | Safety | Accepted 2026-12-22 |
| DEC-005 | Decision | A capture strobe phase shorter than 2 APB cycles is outside the specification and not detected | Integration must meet 10.4 | Accepted 2026-12-22 |
| DEC-006 | Decision | Release 2.0 is a new register map; the release 1.x RTL and verification stay in the repository until the 2.0 RTL replaces them | Migration | User request 2026-12-22 (rewrite) |
| OPEN-001 | Open item | APB statements are not checked against the converted IHI 0024 (file not present; R-006) | Section 6.3, 11.4 | Supply the standard Markdown or accept the generator reference |
| OPEN-002 | Open item | Waveform plan (10.3), module list for module specifications (14.2), block diagram, FSM figures and 11.2 flowchart wait for the user's confirmation (R-024, R-082) | Figures and module files | Closed 2026-12-23: plan WF-001 to WF-022 and the 4-module hierarchy confirmed by the user; all figures and module files written |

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

## 22. References used to shape this template

1. Arm, *Introducing the Arm architecture*: architecture specifications, TRMs and integration manuals.
   [developer.arm.com](https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/Learn%20the%20Architecture/Introducing%20the%20Arm%20architecture.pdf)
2. Arm, *CoreLink SIE-200 System IP for Embedded Technical Reference Manual*, DDI 0571: functional description, port list, bus properties and timing.
   [developer.arm.com](https://developer.arm.com/documentation/ddi0571/latest/functional-description/ahb5-to-internal-sram-interface-module)
3. Synopsys, *What Is Static Timing Analysis?*: false-path and multicycle-path concepts.
   [synopsys.com](https://www.synopsys.com/glossary/what-is-static-timing-analysis.html)
4. GPIO feature research report `../../research/gpio_dma_capture_research_report_2026-12-22_v3.md` (REF-002).
