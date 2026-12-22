# General-Purpose Input/Output (GPIO) with Direct Memory Access (DMA) and parallel pixel capture: feature research report, extended study

Status: **READY** for the mechanical evidence gate of the `full` profile (datasheets 19/10, peer-reviewed full-text papers 11/10, licensed register-transfer level (RTL) repositories 6/5). The gate checks counts, keys, files and hashes only; it does not check the truth of the claims (section 3).
Search dates: 2026-11-21 (first study) and 2026-12-22 (this extension and batch 3 with nine ST and Microchip families). Version v3 of 2026-12-22. Output directory: `VLSIT_OPEN_IP_CORE/024_GPIO/research`.
Profile: `full`. Source mode: `search`, user-approved batch by batch. Evidence register: `vlsit_source_manifest.csv`. Retained sources: `vlsit_sources/`, kept for internal research only; the folder is excluded from Git and must not be redistributed.
This report supersedes `gpio_dma_feature_research_report.md` (2026-11-21) and the v1 and v2 drafts of 2026-12-22, which are kept unchanged.

## 1. Executive summary

**Target and question.** The target is the 024_GPIO intellectual-property (IP) block. It is an 8-pin input and event GPIO with an Advanced Peripheral Bus (APB) slave, edge and level interrupts, edge counters, and a camera-style parallel pixel capture path with a 4-entry first-in, first-out (FIFO) buffer and a DMA request handshake. The question is which GPIO, GPIO-DMA and parallel-capture features microcontroller (MCU) and system-on-chip (SoC) products, open RTL designs and research papers document, and what that implies for the next revision of 024_GPIO.

**What changed from the first study.** The first study (2026-11-21) covered only GPIO-DMA coupling (F1 to F4) and was `INCOMPLETE`, with 0 of 10 papers. This extension makes four changes:
- It adds the basic GPIO feature set (interrupt modes, atomic output write, synchroniser and filter) and parallel capture (C1, C2).
- It closes the paper gap with 11 new peer-reviewed full-text papers; P1 stays excluded because the manifest records it as not peer-reviewed.
- It adds six licensed RTL repositories at pinned commits.
- It replaces the withdrawn SLAU846F manual with SLAU846G.
- Batch 3 (v3) adds nine families from two further vendors: STM32F4, STM32H7, STM32U5, STM32G0 and STM32G4 (STMicroelectronics), and SAM D5x/E5x, SAM D21/DA1, AVR DA and XMEGA AU (Microchip). The product corpus grows from 10 to 19 families and from 3 to 5 vendors.

**Top findings.** All rates below are for this corpus only. They are not market share (section 5).
1. **Per-pin edge interrupts are universal.** All 19 product families and all 5 assessable RTL designs have them. 024_GPIO has them too.
2. **A both-edge interrupt is documented in 18 of 19 families**, but in only 2 of 5 open RTL designs. 024_GPIO lacks it; this is the documented basis for review finding F-018.
3. **Atomic set, clear or masked output write appears in 18 of 19 families.** It does not apply to 024_GPIO today, because 024_GPIO has no output path.
4. **Level-sensitive interrupts split by vendor.** They appear in 11 of 18 families. All five STM32 families detect edges only, while the Microchip families and most others offer level modes.
5. **An input glitch filter or debounce appears in only 6 of 19 families** (ESP32-C6, ESP32-P4, MSPM0G, SAM D5x/E5x, SAM D21/DA1, XMEGA AU) **and 2 of 5 RTL designs** (OpenTitan, GPIO-Bank-32). The 024_GPIO one-oscillator-cycle filter (S0 == S1) is a minimal form of this. SAM D5x/E5x adds a separate debouncer per input (D16 p273). User reference U1 (context only) shows a slow-clock debounce variant.
6. **Parallel capture into DMA is more common than the first ten families suggested.** A dedicated camera or parallel capture interface appears in 6 of 18 families: ESP32-S3, ESP32-P4, STM32F4, STM32H7 and STM32U5 (camera interface), and SAM D5x/E5x (parallel capture controller). A programmable parallel engine appears in 4 of 18. All dedicated designs are separate controllers; none of the five assessable open GPIO RTL designs has capture. 024_GPIO, with a GPIO-integrated capture path and a DMA handshake, combines the two; no product in the corpus documents the same combination.
7. **A pin can pace DMA in about a third of the families.** This happens either directly through a DMA request multiplexer, in 6 of 17 families (four STM32 families with EXTI-triggered DMA request generators, TM4C123, MSP430FR5994), or through an event system, also in 6 of 17.
8. **Research attention points the other way.** 7 of 11 papers study autonomous DMA or I/O offload, and 3 of 11 study event-driven triggering or camera capture. No paper studies GPIO interrupt modes in hardware.

**Confidence.** It is high for the interrupt and output-write rows, which rest on several explicit register tables from five vendors. It is medium for the capture and event rows, which rest on few sources and contain inferences. It is low for anything outside this corpus (section 12).

## 2. Scope and method

**Research question (frozen 2026-12-22).** Which documented GPIO, GPIO-DMA and parallel-capture features exist in products, open RTL and papers? How are they organised, and which of them should 024_GPIO add or keep?

**Profile and why.** The `full` profile was chosen by the user. It is needed because the result feeds both a specification update (products) and an RTL update (repositories).

**Inclusion criteria.**
- Products: manufacturer datasheets or reference manuals of MCUs or SoCs that describe GPIO, DMA or parallel capture.
- Papers: peer-reviewed full-text papers (journal or conference, or the accepted manuscript) that substantively discuss GPIO, DMA-based I/O, event-driven peripherals, pin interrupts or camera capture.
- RTL: public repositories with a declared licence, hardware description language (HDL) source, and a GPIO controller or GPIO pad-control block.

**Exclusion criteria.** Vendor application notes, forum posts, preprints without a peer-reviewed venue, abstracts, and files only reachable through sign-in, a bot wall or a third-party upload site.

**Catalogs and queries (2026-12-22, web search in standard and extended mode; GitHub through the skill search script).**
1. `microcontroller DMA GPIO parallel camera interface capture peer-reviewed open access`
2. `DMA-driven GPIO high-speed data acquisition microcontroller journal article Sensors MDPI`
3. `peripheral event system DMA trigger without CPU low-power microcontroller IEEE paper`
4. `open access journal "GPIO" "DMA" microcontroller parallel interface implementation`
5. `peer-reviewed open access paper camera DVP OV7670 FPGA capture pixel clock synchronizer FIFO DMA`
6. `Raspberry Pi RP2040 PIO programmable I/O DMA paper journal open access`
7. `autonomous peripheral operation event-driven microcontroller DMA energy paper open access`
8. `MDPI Electronics OR Sensors FPGA camera interface DVP OV7670 OV5640 capture FIFO real-time image acquisition`
9. `Vega OR PULPissimo OR "Mr. Wolf" uDMA I/O subsystem IoT processor IEEE JSSC open access arXiv`
10. `switch debounce glitch filter GPIO interrupt synchronizer metastability peer-reviewed open access paper hardware`
11. `MDPI Sensors microcontroller DMA timer GPIO high-speed parallel data acquisition logic analyzer`
12. `site:mdpi.com camera image sensor parallel interface microcontroller DMA low-power capture`
13. `site:mdpi.com GPIO interrupt latency microcontroller event-driven peripheral FPGA open-source SoC peripheral`
14. Batch 3 (2026-12-22): `STM32 reference manual pdf DCMI DMAMUX EXTI GPIO`; `NXP reference manual pdf PORT pin DMA request edge FlexIO camera`; `Microchip SAM D5x E5x datasheet PCC parallel capture controller DMA EVSYS EIC`; and a follow-up NXP FlexIO reference-manual query.
15. GitHub: `gpio apb interrupt` and `gpio dma` (limit 15), plus direct inspection of known repositories (OpenTitan, NEORV32, Caravel, core_soc, PULP GPIO, olofk GPIO, FreeCores GPIO, LiteX).

The 2026-11-21 queries are listed in section 2 of the first report.

**Limits of the search.** Searches were in English only, with no date limit. Product families come from five vendors (Raspberry Pi with Broadcom, Espressif, Texas Instruments, STMicroelectronics, Microchip). NXP documents could not be retrieved: the nxp.com server refused the script client for every URL tried, including public application notes, and many reference manuals there need an account. Third-party copies were not used.

**Deduplication.** Datasheets count once per family key. Papers are keyed by Digital Object Identifier (DOI) or arXiv identifier; an arXiv accepted version and its journal version count once. Repositories are keyed by normalised URL; forks count once.

**Batches and decisions (R-031).** Each batch was approved by the user before it ran:
- Batch 0 restored the 11 registered files: 10 hashes matched, and MSPM0G was replaced by revision G.
- Batch 1 had 9 paper candidates (3 qualified) and 6 repositories (all recorded).
- Batch 2 had 11 paper candidates (8 qualified).
- Batch 3 had 9 ST and Microchip manuals (all retrieved and registered). PIC32MZ EF returned HTTP 403, and NXP was not reachable.

**Assessability rule.** A source is assessable for a feature when it states the feature, or when it has a complete register map or exhaustive peripheral, request or event table for the block concerned. In that case a missing entry is read as absence, and this is labelled an inference. A source that is silent without such a table is not assessable (R-011).

The first study used a stricter rule for F3. It is widened here (section 5 notes).

## 3. Evidence inventory and quality

Checker result (`vlsit_asic_ip_feature_research.py check`, 2026-12-22): see section 13. It checks presence, keys and hashes only.

### 3.1 Product documents

| ID | Family key | Document | Revision | Quality note |
|---|---|---|---|---|
| D1 | raspberrypi_rp2040 | RP2040 Datasheet | RP-008371-DS-2 | High authority and relevance; register map complete |
| D2 | raspberrypi_rp2350 | RP2350 Datasheet | RP-008373-DS-4 | High and high |
| D3 | broadcom_bcm2835 | BCM2835 ARM Peripherals | RP-008249-DS-1 (2012) | High authority; old; covers only part of the SoC (no camera or video) |
| D4 | espressif_esp32c6 | ESP32-C6 Technical Reference Manual | v1.2 | High and high |
| D5 | espressif_esp32s3 | ESP32-S3 Technical Reference Manual | v1.8 | High and high |
| D6 | espressif_esp32p4 | ESP32-P4 Technical Reference Manual | v1.0 | High and high |
| D7 | ti_tm4c123 | TM4C123GH6PM Datasheet | 2014 | High authority; older generation |
| D8 | ti_mspm0g | MSPM0 G-Series Technical Reference Manual | **SLAU846G (2026-12-09)** | High and high. Page numbers here are for revision G; the first report cited revision F |
| D9 | ti_msp430fr5994 | MSP430FR5994 Datasheet | not read | Device datasheet only; the family user's guide is not in the corpus |
| D10 | ti_cc13x2_cc26x2 | CC13x2/CC26x2 Technical Reference Manual | SWCU185G | High authority, medium relevance |
| D11 | st_stm32f4 | RM0090 STM32F405/415, F407/417, F427/437, F429/439 Reference Manual | as downloaded 2026-12-22 | High and high; mature family |
| D12 | st_stm32h7 | RM0433 STM32H742, H743/753, H750 Reference Manual | as downloaded 2026-12-22 | High and high |
| D13 | st_stm32u5 | RM0456 STM32U5 Series Reference Manual | as downloaded 2026-12-22 | High and high; current low-power family |
| D14 | st_stm32g0 | RM0444 STM32G0x1 Reference Manual | as downloaded 2026-12-22 | High and high |
| D15 | st_stm32g4 | RM0440 STM32G4 Series Reference Manual | as downloaded 2026-12-22 | High and high |
| D16 | microchip_samd5x_e5x | SAM D5x/E5x Family Data Sheet DS60001507 | as downloaded 2026-12-22 | High and high; includes register maps |
| D17 | microchip_samd21_da1 | SAM D21/DA1 Family Data Sheet DS40001882 | as downloaded 2026-12-22 | High and high |
| D18 | microchip_avr_da | AVR128DA28/32/48/64 Data Sheet DS40002183 | as downloaded 2026-12-22 | High and medium; 8-bit family without DMA |
| D19 | microchip_xmega_au | XMEGA AU Manual (Atmel-8331) | 2013 | High authority; older 8/16-bit family |

Each vendor's documents (Texas Instruments 4, STMicroelectronics 5, Espressif 3, Microchip 4) share vocabulary and design approach. The 19 families are not 19 independent viewpoints. The five STM32 families in particular share one external-interrupt controller design.

### 3.2 Papers (full text retained; P2 to P12 peer-reviewed and counted, P1 context only)

| ID | Paper | Venue | Topic used |
|---|---|---|---|
| P1 | Ahmed et al., DMA controller for embedded applications | Int. J. Technology 10(2), 2019 | DMA controller design |
| P2 | Ottaviano et al., PELS (Peripheral Event Linking System) | Design, Automation and Test in Europe (DATE) 2024, accepted version arXiv:2311.09645v2 | Event linking, I/O DMA, latency |
| P3 | Benz et al., iDMA modular DMA engine | IEEE Transactions on Computers, accepted version arXiv:2305.05240v2 | DMA engine architecture |
| P4 | Rusci et al., sub-mW IoT endnode for always-on visual monitoring | IEEE Internet of Things Journal 4(5), 2017, DOI 10.1109/JIOT.2017.2731301 (arXiv version) | Event-driven camera interface and wake-up |
| P5 | Pullini et al., Mr.Wolf | IEEE Journal of Solid-State Circuits 54(7), 2019, DOI 10.1109/JSSC.2019.2912307 | Autonomous I/O DMA (µDMA), event unit |
| P6 | da Silva et al., manycore vision processor for smart cameras | Sensors 21(21):7137, 2021 | Parallel camera capture with DMA |
| P7 | Teixidó et al., red peach detection with OV7670 and Cortex-M4 | Sensors 12(10):14129, 2012 | Camera FIFO capture |
| P8 | Dobrescu et al., DMA-based data storage for wearables | Sensors 24(15):4982, 2024 | DMA offload and CPU sleep |
| P9 | Guarnieri Calò Carducci et al., SMU open-source platform | Sensors 22(14):5074, 2022 | DMA state machine, external trigger |
| P10 | Turkmanovic et al., software architectures for high-speed data acquisition | Electronics 12(20):4206, 2023 | DMA, timer and GPIO drivers |
| P11 | Alonso et al., interrupt latency measurement circuit | Electronics 13(9):1626, 2024 | Interrupt latency in hardware |
| P12 | Bañuelos García et al., ESP32 phase-angle control timing | Electronics 15(9):1970, 2026 | GPIO interrupt jitter, debounce |

P1 was registered in the first study with peer-review status `no`, because the review state was not established. It stays outside the paper population (N = 11) and is used as DMA context only.

The following candidates were not counted:
- Reverter, IEEE Transactions on Instrumentation and Measurement: CORE returned HTTP 403.
- Pullini et al., µDMA (PATMOS 2017): only a third-party upload exists.
- Wang et al., Procedia Engineering 24: ScienceDirect returned HTTP 403.
- Rossi et al., Vega (JSSC): the repository returned HTTP 403.
- Two items available only on ResearchGate.
- One paper not found on IOP.
- Two candidates that are not relevant: the photogrammetry paper, and the GVSoC paper, a simulator.

### 3.3 RTL repositories (pinned commits, not downloaded into the bundle)

| ID | Repository@commit | Licence (SPDX) | HDL / testbench | GPIO files read |
|---|---|---|---|---|
| R1 | lowRISC/opentitan@eb251c4 | Apache-2.0 | SystemVerilog / yes | `hw/ip_templates/gpio/rtl/gpio.sv.tpl`, `data/gpio.hjson.tpl` |
| R2 | stnolting/neorv32@5b5dba4 | BSD-3-Clause | VHDL / yes | `rtl/core/neorv32_gpio.vhd` |
| R3 | efabless/caravel@27cbe49 | Apache-2.0 | Verilog / yes | `verilog/rtl/gpio_control_block.v` (pad control only) |
| R4 | ultraembedded/core_soc@9fceff0 | GPL-2.0 | Verilog / no | `src_v/gpio.v`, `src_v/gpio_defs.v` |
| R5 | noammalca1/GPIO-Bank-32-bit-with-Debounce-Interrupts@9606375 | MIT | Verilog / yes | `Verilog_Code/gpio_32_*.v` |
| R6 | NguyenDinhNhatNguyen/uvm-apb-peripherals@ac5b57e | MIT | SystemVerilog / yes (UVM) | `apb_gpio/dut/apb_gpio.sv` |

R3 is a pad-configuration shift-register block without interrupts or an input datapath. It counts for the threshold but is **not assessable** for the GPIO-controller rows, so the repository denominator is 5.

PULP `apb_gpio` and `gpio`, olofk `gpio`, FreeCores `gpio` and LiteX declare no licence the script recognises (NOASSERTION or none). They were neither counted nor read.

### 3.4 User-supplied reference U1 (context only)

U1 is a licensed commercial APB GPIO databook supplied by the user. At the user's request its origin is withheld, and only notable features were extracted, as paraphrase, into `u1_reference_feature_extract.md`. The file is not stored in the repository and is not counted in any rate. It is used only as prior art in sections 6 and 10.

## 4. Feature/function taxonomy

| Group | Features |
|---|---|
| Interrupt and event | G1 per-pin edge interrupt; G2 both-edge interrupt; G3 level-sensitive interrupt; F3 GPIO event to DMA through an event fabric |
| Input conditioning | G4 configurable input synchroniser; G5 input glitch filter or debounce |
| Output | G6 atomic or masked output write |
| GPIO and DMA | F1 DMA writes GPIO output with a per-bit mask; F2 pin requests DMA; F4 DMA-fed pin engine |
| Parallel capture | C1 dedicated camera (DVP-style) capture with DMA; C2 programmable parallel capture into DMA |

Here the digital video port (DVP) is the parallel camera bus of pixel clock, line-valid, frame-valid and 8-bit data.

## 5. Feature ranking by corpus occurrence (R-032)

### 5.1 How to read and score the table

| Column | Meaning | How it is scored | Allowed values |
|---|---|---|---|
| Rank | Position of the feature in the ranking | Rows sorted by Ranking % from high to low; equal percentages keep the higher usefulness first | 1, 2, 3 ... without gaps |
| Feature/function | Normalised feature name from the taxonomy (section 4) | Synonyms in the sources are merged under one name; the name is explained in table 14.2 | text |
| Products n/N (%) | How many studied product families document the feature | n = families whose document explicitly states it; N = families assessable under the rule of section 2 (R-011); p = round(100 x n / N) | `n/N (p%)` or `n/a` |
| IP/RTL repos n/N (%) | How many studied RTL repositories implement the feature | n = repositories whose code implements it (cited file and line); N = repositories that implement a GPIO controller (5; R3 excluded) | `n/N (p%)` or `n/a` |
| Papers n/N (%) | How much research attention the feature receives | n = eligible papers that substantively discuss it; N = 11 eligible papers analysed (P2 to P12) | `n/N (p%)` or `n/a` |
| Ranking % | The value used to sort the rows | p of the product population (profile `full`); an estimate from this corpus, not a market share | 0-100 |
| Usefulness (1-5) | Value of the feature for the user of the IP or SoC | Level from the usefulness scale below, judged from the application needs and the sources | integer 1-5 |
| Why useful | The reason for the usefulness level | One sentence naming the application need or the consequence of leaving the feature out | text, cited when possible |
| Area/resource (1-5) | Cost of adding the feature to the IP | Level from the area/resource scale below, relative to the 024_GPIO base without the feature | integer 1-5 |
| Area basis | Where the area level comes from | `measured` (cited synthesis or datasheet figure), `documented` (the source states the cost) or `estimated` (engineering estimate, with the structure named) | text |
| Confidence | How far the row can be trusted | `high`: several independent explicit sources agree; `medium`: few sources or some inference; `low`: one source, conflict or mostly inference | high, medium, low |

Cell rules:

- A rate cell is `n/N (p%)` with `p` = round(100 x n / N), or `n/a` when that population was not studied; `N` counts only the sources able to show the feature (R-011).
- Ranking % equals `p` of the primary population; rows are sorted by ranking % from high to low and ranks run 1, 2, 3 ...
- Usefulness and area/resource are integers from 1 to 5 on the scales below, each with its reason.

**Usefulness scale** (value for the user of the IP or SoC):

| Level | Meaning |
|---:|---|
| 5 | Essential: the IP cannot serve its main applications without it |
| 4 | High: expected by most users; its absence needs a workaround in software or another block |
| 3 | Medium: valuable in a clear subset of applications |
| 2 | Low: convenience, or needed only by a niche application |
| 1 | Marginal: rarely used, or superseded by another feature |

**Area/resource scale** (cost of designing the feature into the IP, relative to the base IP without it):

| Level | Meaning | Typical content |
|---:|---|---|
| 1 | Very small, below about 1% | a few flip-flops, a control bit, a comparator |
| 2 | Small, about 1-5% | counters, a small FSM, a few configuration registers |
| 3 | Moderate, about 5-15% | a small FIFO or buffer, a CRC or checksum unit, an extra datapath |
| 4 | Large, about 15-40% | memories, wide datapaths, multipliers, a second protocol engine |
| 5 | Very large, above about 40% | large memories, cryptographic or DSP engines, a PHY or analog block |

### 5.2 Feature ranking table

| Rank | Feature/function | Products n/N (%) | IP/RTL repos n/N (%) | Papers n/N (%) | Ranking % | Usefulness (1-5) | Why useful | Area/resource (1-5) | Area basis | Confidence |
|---:|---|---:|---:|---:|---:|---:|---|---:|---|---|
| 1 | G1 Per-pin edge interrupt | 19/19 (100%) | 5/5 (100%) | 1/11 (9%) | 100 | 5 | Without it, software must poll the pins; every family and design has it | 1 | estimated: one edge-detect flop and gate per pin | high |
| 2 | G2 Both-edge interrupt | 18/19 (95%) | 2/5 (40%) | 0/11 (0%) | 95 | 4 | Encoders, pulse-width measurement and change detection need both edges; without it software must flip the polarity after each event and can miss fast pulses (review finding F-018) | 1 | estimated: one OR gate and one enable bit per pin | high |
| 3 | G6 Atomic or masked output write | 18/19 (95%) | 2/5 (40%) | 0/11 (0%) | 95 | 4 | Lets several software contexts or a DMA change single pins without a read-modify-write race | 1 | estimated: set and clear decode on the existing output register | high |
| 4 | G3 Level-sensitive interrupt | 11/18 (61%) | 4/5 (80%) | 0/11 (0%) | 61 | 4 | Needed for shared or wired-OR interrupt lines from external devices that hold their request until served | 1 | estimated: one multiplexer input per pin | high |
| 5 | F2 Pin requests DMA | 6/17 (35%) | 0/5 (0%) | 1/11 (9%) | 35 | 3 | A pin edge paces a DMA transfer, for example a data-ready strobe | 1 | estimated: request and acknowledge handshake per pin group | medium |
| 6 | F3 GPIO event to DMA through an event fabric | 6/17 (35%) | 0/5 (0%) | 3/11 (27%) | 35 | 3 | Lets a pin start a transfer or another peripheral while the CPU sleeps (P2 p1) | 3 | estimated: event output, routing matrix outside the GPIO, small task interface | medium |
| 7 | G4 Configurable input synchroniser | 6/18 (33%) | 1/5 (20%) | 0/11 (0%) | 33 | 3 | Bypassing or edge-selecting the synchroniser cuts latency for synchronous inputs; the default synchroniser itself is universal | 1 | estimated: one bypass multiplexer per pin | medium |
| 8 | C1 Dedicated camera or parallel capture with DMA | 6/18 (33%) | 0/5 (0%) | 3/11 (27%) | 33 | 3 | Low-cost image sensors use the 8-bit parallel camera bus; a dedicated path avoids per-pixel CPU work (P6 p5) | 3 | estimated: strobe synchroniser, edge detect, FIFO and DMA handshake, as in 024_GPIO | medium |
| 9 | F1 DMA writes GPIO output with per-bit mask | 1/3 (33%) | 0/5 (0%) | 0/11 (0%) | 33 | 2 | Allows DMA waveform output without disturbing other pins; niche | 1 | estimated: one mask register and AND-OR per bit | low |
| 10 | G5 Input glitch filter or debounce | 6/19 (32%) | 2/5 (40%) | 1/11 (9%) | 32 | 4 | Removes noise and switch bounce that cause false interrupts and false counts; otherwise software must debounce (P12 p5) | 2 | estimated: per-pin counter of a few bits and compare logic | medium |
| 11 | F4 DMA-fed pin engine | 4/15 (27%) | 0/5 (0%) | 0/11 (0%) | 27 | 3 | Generates or emulates parallel and serial protocols without CPU timing; valuable for display, LED and custom buses | 4 | documented: state-machine engines with instruction memory and FIFOs (D1 p99, D4 p1335) | medium |
| 12 | C2 Programmable parallel capture into DMA | 4/18 (22%) | 0/5 (0%) | 0/11 (0%) | 22 | 3 | Captures a parallel bus such as a camera or logic samples without a dedicated controller | 4 | documented: same engines as F4 used in receive direction (D1 p305, D4 p1335) | medium |

**Notes on the table.**

*Families D1 to D10* (evidence from versions v1 and v2, unchanged):
- **G1:**
  - Products: D1 p242 (INTR0 register); D2 p623; D3 p90 (rising and falling detect enables); D4 p277; D5 p507; D6 p1031; D7 p664 (GPIOIS); D8 p760; D9 p131 (P1IES); D10 p1134.
  - Repositories:
    - R1 `gpio.sv.tpl:60-61`, `:479`
    - R2 `neorv32_gpio.vhd:163-166`
    - R4 `gpio.v:516-524`
    - R5 `gpio_32_interrupts.v:47-53`
    - R6 `apb_gpio.sv:45`
  - Papers: P12 p6.
- **G2:**
  - Explicit "any or both edges" statements: D4 p277, D5 p507, D6 p1031, D7 p665 (GPIOIBE), D8 p760, D10 p1134.
  - Inferred from independent rising and falling enable bits: D1 p242, D2 p623, D3 p90.
  - Absent: D9 has one edge-select bit per pin (p131), so absence is an inference.
  - Repositories: R1 `gpio.sv.tpl:60`; R5 `gpio_32_interrupts.v:51-53`.
- **G6:**
  - Products: D1 p41, D2 p50, D3 p90, D4 p250, D5 p477, D6 p983, D7 p63, D8 p670, D10 p23.
  - Absent: D9 lists only PxOUT (p86, p131); this is an inference.
  - Repositories: R1 `gpio.sv.tpl:353-367`; R4 `gpio_defs.v:59-67`.
- **G3:**
  - Products: D1 p242, D2 p623, D3 p91 (GPHEN), D4 p274, D5 p507, D6 p980, D7 p664.
  - Absent by inference, edge-only registers: D9 p131 and D10 p1134.
  - D8 was not assessed and is excluded from N.
  - Repositories: R1 `:61`, R2 `:163-164`, R4 `:516-521`, R5 `gpio_32_interrupts.v:56`.
- **G4:**
  - Products: D1 p299, D2 p825, D4 p247, D5 p475, D6 p979.
  - D3, D7, D8, D9 and D10 are absent by inference from complete GPIO register maps.
  - Repositories: R1 `gpio.sv.tpl:17-18`.
- **G5:**
  - Products: D4 p244, D6 p979, D8 p666. The others are absent by inference.
  - Repositories: R1 `gpio.sv.tpl:75-76`; R5 `gpio_32_debounce.v:37-53`.
  - Papers: P12 p5 (software debounce).
- **F1 to F4 (first study):**
  - Evidence: D1 p28, D8 p668 (DMAMASK, revision G), D7 p691, D9 p21, D4 p264, D6 p1009, D8 p648, and D1 p99 with D2 p1017.
  - F3 denominator for D1 to D10: 3/8 (D3 and D10 excluded).
  - Papers for F3: P2 p1 and p5, P4 p1-2, P5 p4. Paper for F2: P9 p4.
- **C1:**
  - Products: D5 p1078 and p1100, D6 p2299.
  - Absent: D1, D2, D4, D7, D8, D9, D10. D3 is not assessable.
  - Papers: P4 p2, P6 p5, P7 p4.
- **C2:** D1 p305 with p99, D2 p793, D4 p1335, D6 p3598.

*Families D11 to D19* (batch 3). PDF page numbers of the retained files:

| Feature | D11 STM32F4 | D12 STM32H7 | D13 STM32U5 | D14 STM32G0 | D15 STM32G4 | D16 SAM D5x/E5x | D17 SAM D21/DA1 | D18 AVR DA | D19 XMEGA AU |
|---|---|---|---|---|---|---|---|---|---|
| G1 edge interrupt | yes p387 (EXTI_RTSR) | yes p763 | yes p930 | yes p322 | yes p447 | yes p440 (SENSE) | yes p347 | yes p166 | yes p139 |
| G2 both edges | yes, inferred from independent RTSR/FTSR p387 | yes, inferred p763 | yes, inferred p930 | yes, inferred p322 | yes, inferred p447 | yes p440 (SENSE BOTH) | yes p347 | yes p166 | yes p139 |
| G3 level | no: edge detectors only (p373) | no, inferred | no, inferred | no, inferred | no, inferred | yes p440 | yes p347 | yes p166 (low level) | yes p139 |
| G4 configurable synchroniser | no, inferred | no, inferred | no, inferred | no, inferred | no, inferred | not assessed (excluded) | yes p382 (continuous sampling control) | no, inferred | no, inferred |
| G5 filter or debounce | no (glitch filters only in I2C) | no | no | no | no | yes p423 (FILTEN), p273 (debouncer) | yes p341 (FILTEN) | no, inferred | yes p75 (event-channel digital filter of pin events) |
| G6 atomic output | yes p286 (BSRR) | yes p544 | yes p640 | yes p241 | yes p358 | yes p824 (OUTSET/OUTCLR/OUTTGL) | yes p382 | yes p168 | yes p149 |
| F1 DMA masked GPIO write | not assessed | not assessed | not assessed | not assessed | not assessed | not assessed | not assessed | no: no DMA controller | not assessed |
| F2 pin requests DMA | no: DMA request map has no EXTI (p309) | yes p588-589 (EXTI as trigger) | yes p927 (EXTI outputs trigger other blocks) | yes p298 (DMAMUX trigger EXTI LINE0-15) | yes p422 | no, events only | no, events only | no: no DMA | no, events only |
| F3 event fabric to DMA | no, inferred | no, inferred | no, inferred | no, inferred | no, inferred | yes p365 (DMAC event input actions) | yes p281, p293 | no: event system but no DMA | yes p63-64 (event-system DMA triggers) |
| F4 DMA-fed pin engine | no, inferred | no, inferred | no, inferred | no, inferred | no, inferred | no, inferred | no, inferred | no | no, inferred |
| C1 dedicated capture | yes p457 (DCMI) | yes p1180 (DCMI) | yes p1682 (DCMI), p1704 (PSSI) | no, inferred | no, inferred | yes p28, p67 (parallel capture controller) | no, inferred | no | no, inferred |
| C2 programmable capture | no | no | no | no | no | no | no | no | no |

- **Inferred absences.** "No, inferred" means the manual has a complete register map or peripheral list without the feature. The STM32 manuals describe the external-interrupt controller as edge detectors (D11 p373).
- **Denominator changes.**
  - F1 is assessable only where the source states it or where no DMA exists (D18).
  - F2 and F3 add D11 to D19 (9 each).
  - F4 and C2 add all 9.
  - C1 adds all 9.
  - G3 adds all 9.
  - G4 adds 8, because D16 is excluded.
- **024_GPIO position:**
  - It has G1, G3, a fixed form of G5 and G4, F2 (the pixel FIFO DMA request) and a C1-like path.
  - It lacks G2, G6 (no outputs), F1, F3 and F4.
  - Its C1 path sits inside the GPIO. In D5, D6, D11 to D13 and D16, capture is a separate controller beside the GPIO.
- **Limits:**
  - The rates are corpus occurrence among five vendors and five open designs. They are not market share.
  - No paper studies GPIO register features as such, so 0/11 in the paper column means "no research attention found", not "unimportant".

## 6. System architecture and microarchitecture

**Interrupt and input path (products and RTL).** Every documented design follows the same chain:
1. Pad.
2. Synchroniser, two flip-flops, bypassable in D1, D2 and R1.
3. Optional filter or debounce, as in D4, D6, D8, R1 and R5.
4. Edge or level detection with polarity.
5. Sticky raw status.
6. Enable or mask.
7. A per-pin or combined interrupt output.

R1 places the filter before the synchroniser output and gates it per pin (`gpio.sv.tpl:72-76`). R5 runs a programmable counter debounce on the bus clock (`gpio_32_debounce.v:37-53`). U1, as context, runs its debounce on a separate slow clock and adds a free-running interrupt clock, so detection continues while the bus clock is gated.

024_GPIO differs in two ways. Its event path runs in a separate oscillator (OSC) clock domain and crosses to the APB clock (PCLK) as a 3-flop event and valid handshake. Its filter is a one-cycle S0 == S1 compare.

**Output path.** Products give atomic set, clear or toggle aliases (D1 p41) or address-masked writes (D7 p63), so that concurrent writers do not race. R1 combines a 16-bit mask with 16-bit data (`gpio.sv.tpl:364-367`).

**GPIO-DMA coupling.** The first study described four couplings:
- F1: the DMA writes the output register, gated by DMAMASK (D8 p668).
- F2: a pin edge raises a DMA request (D7 p691, D9 p21).
- F3: a GPIO event is routed by a fabric to a DMA task (D4 p264, D6 p1009, D8 p648).
- F4: an engine fed by the DMA drives the pins (D1 p99, D4 p1335).

**Parallel capture.**
- **C1.** A dedicated camera receiver samples data on the pixel clock while line-valid is high, packs it, and pushes it into a DMA receive FIFO. It stops when the FIFO is full (D5 p1100).
- **C2.** A programmable engine runs the same protocol in microcode (D1 p305).
- **Papers.** P7 decouples the camera from the MCU with an external FIFO memory and signals frame-ready from VSYNC (p4). P6 moves frames by DMA (p5). P4 builds a power-optimised camera interface on a low-power field-programmable gate array (FPGA) that wakes the processor only on change (p2).

In the STM32 families (D11 p457, D12 p1180, D13 p1682) the camera interface is a separate peripheral with its own FIFO and DMA request. In D16 a parallel capture controller samples up to 14 data bits on an external clock (p67).

024_GPIO implements C1 in its own way. Its strobe goes through a synchroniser, then a falling-edge detect, a programmable delay pipeline, a 4x8 FIFO with an overflow flag, and a 4-phase DMA request finite-state machine (FSM).

**Autonomous I/O (research).**
- P5 gives each peripheral of an ultra-low-power SoC an I/O DMA channel into L2 memory (p3), plus a hardware event unit (p4).
- P2 adds a 7-kilogate event-linking unit, which cuts the power of a linking event by about 2.5 times (p1).
- P3 splits a DMA engine into front, mid and back ends (p1).
- P8 shows that DMA offload lets the CPU sleep (p15).

These results point to the system context in which a GPIO with a DMA request is most valuable.

The draw.io figure `gpio_dma_architecture.drawio` from the first study still shows F1 to F4. No new figure was drawn (section 13).

## 7. Integration and physical interface requirements

| Item | Evidence | 024_GPIO implication |
|---|---|---|
| Pad control (drive, slew, input mode, hold-over, trip level) | R3 `gpio_control_block.v:88-126` keeps these in a separate pad-control block, not in the GPIO controller | Pad electrical options belong to the pad ring or I/O mux; keep them out of 024_GPIO |
| Input synchroniser and metastability | D1 p299, D4 p247, R1 `gpio.sv.tpl:17-18` | 024_GPIO's 2-flop OSC synchroniser matches common practice; its reliability figure is unknown (no source in this corpus gives one) |
| Camera bus electrical and timing (pixel clock rate, setup and hold) | D5 p1078 onward, P7 p4; values not extracted | Unknown for 024_GPIO; the maximum strobe rate versus OSC and PCLK must be specified (review findings F-004, PB-04) |
| Clock gating and low-power wake | P2 p1, P5 p4; U1 (context) free-running interrupt clock | 024_GPIO must state which domain stays clocked during sleep |
| Reset | not compared across sources | Not assessed |
| Package and pins | not in scope | Not assessed |

**Integration matrix (R-014).**
- **Power, performance and area (PPA):** see the area column of section 5.
- **Clock and reset:** OSC/PCLK ratio (review F-004).
- **Bandwidth and latency:** pixel capture bounded by the 4-entry FIFO and the DMA handshake.
- **Memory:** none inside the GPIO.
- **Security:** not documented by the sources for GPIO.
- **Safety:** U1 context shows parity, duplicated debounce and lock-step options; no counted source covers safety.
- **Test (DFT):** filter-clock bypass in scan, from U1 context only.
- **Software:** interrupt programming order (U1 context) and W1C status.
- **Backward compatibility:** a new mode bit must keep the existing encodings.
- **Process:** not applicable.

## 8. Configuration, registers and software usability

- **Interrupt type registers.** Products use either one encoded field (D5 p507 values 0-5) or separate enable bits per condition (D1 p242, R1). Separate bits let both edges be enabled with no new encoding; an encoded field needs a new value.
- **Clearing.** Edge status is cleared by write-1-to-clear (W1C) or by a clear register. Level status follows the pin (R4 `gpio.v:531-540`, U1 context). 024_GPIO already uses W1C where hardware wins.
- **Interrupt injection.** R4 offers a software set register (`gpio_defs.v:83`), matching 024_GPIO INT_INJ.

## 9. Licensing, patent and dependency review

This is technical research, not legal advice and not a freedom-to-operate opinion.

**Document rights.**
- D1 to D10: as recorded in the manifest `license_notice` column and in the first report, section 9.
- Papers P6 to P12: open access under a Creative Commons Attribution licence (article page 1).
- P3: IEEE copyright on the accepted version, personal use only (p1).
- P2 and P4: arXiv author deposits.
- P5: IEEE copyright, a copy hosted on the authors' site.
- U1: proprietary and licensed to the user. It is not redistributed, and its origin is withheld.

**Implementation licences (R-028).**
- R1 and R3: Apache-2.0.
- R2: BSD-3-Clause.
- R5 and R6: MIT.
- R4: GPL-2.0. This is a copyleft licence: reusing its code in 024_GPIO would impose GPL terms.

No code was copied into 024_GPIO; the repositories were read for comparison only.

**Patent evidence (identified; claims not read).** Lookup date: 2026-12-22. Source: United States Patent and Trademark Office (USPTO) full-text records reached through web search. Jurisdiction: United States only. Other registers were not searched.

| Number | Title as shown | Possible relevance | Status |
|---|---|---|---|
| US 8,953,070 | Randomly accessing pixel data from streaming image sensor data | C1 | Unresolved; claims not read |
| US 8,502,593 | Balanced debounce circuit with noise filter for digital system | G5 | Unresolved; claims not read |
| US 9,673,819 | Metastability glitch detection | G4 and G5 | Unresolved; claims not read |
| US 10,942,492 | Autonomous process control peripheral | F3 | Unresolved; claims not read |
| US 12,298,922 B2 | Appeared in the PELS search (title not read) | F3 | Unresolved |

The four patents of the first study (US 6,931,466; US 8,127,070; US 8,943,238; US 10,515,036) remain relevant to F1 and F4. No statement is made that any feature is unpatented, free to implement or cleared.

**Standards.** No feature here is defined by a public standard. The 8-bit camera bus is a de facto interface; no standard text was obtained.

## 10. Opportunities for new or improved features

Every proposal is a hypothesis pending a broader prior-art and legal review.

| ID | Proposal for 024_GPIO | Unmet need and evidence | Benefit | Cost and risk | Alternatives | Validation experiment |
|---|---|---|---|---|---|---|
| O1 | Add both-edge interrupt mode | 9/10 families and 2/5 RTL designs have it (section 5); 024_GPIO lacks it (review finding F-018) | Change detection without software polarity flipping | Area 1. The existing 2-bit mode encoding is full, so this needs a new bit or a wider field (a compatibility risk) | Software polarity flip (misses pulses shorter than the interrupt latency, P11 and P12) | Directed test: pulse train on one pin, count = 2 x pulses; and a test that the legacy modes are unchanged |
| O2 | Programmable debounce length (counter of a few bits per pin, or shared prescaler) | 3/10 families and 2/5 designs have a filter longer than one cycle (D4 p244, R5); 024_GPIO filters one OSC cycle only | Switch and noisy-line inputs without false counts | Area 2. Adds latency equal to the filter length, so it must be documented against the counter semantics | External RC filter; software debounce (P12 p5) | Inject bounce of N cycles; check one event at every setting, and none for glitches shorter than the setting |
| O3 | Separate interrupt mask from enable, plus a masked-status register | Raw and masked status exist in R4 (`gpio_defs.v:75,99`) and U1 (context); 024_GPIO has RAW_INT and INT_EN only | Polling a pin's events without raising an interrupt | Area 1. Only a register-map change | Keep INT_EN only | Register test |
| O4 | Specify the camera strobe limits and add a capture-error flag for strobe too fast or glitch | C1 products stop on a full FIFO (D5 p1100); review PB-04 shows silent loss in 024_GPIO | Detectable instead of silent pixel loss | Area 1 | Leave it to SoC integration | Narrow-pulse and glitch directed tests (review T6) |
| O5 | Optional event output per pin for an SoC event fabric (F3) | 3/8 families have it; P2 reports a 2.5x energy gain per linking event (p1) | CPU-free triggering | Area 1 inside the GPIO; the fabric is outside it | Use the DMA request only | System test with an event-fabric model |
| O6 | Atomic output set and clear, if an output path is ever added | 9/10 families (G6) | Race-free pin updates | Area 1 | Read-modify-write in software | Concurrent-writer test |

Rejected for now:
- F4 and C2 programmable engines: area 4, and outside the scope of a small GPIO.
- Functional-safety options (parity, lock-step): U1 context only, with no counted source.

## 11. Trade-offs and recommendation

Recommendation, at medium confidence:
- **Add first:** O1 (both-edge) and O3 (mask/status). They are cheap, near-universal in products (18 of 19 families have both-edge), and address an open review finding.
- **Add next:** O2 (debounce) and O4 (capture limits and error flag), which close silent-failure paths.
- **Offer as an option:** O5.
- **Keep:** the capture path of 024_GPIO. Dedicated capture appears in 6 of 18 families, always as a separate controller, and it suits low-cost camera sensors (P6, P7).

Its specification must state the strobe rate limits. These recommendations rest on a five-vendor product corpus and small open designs, so they are not a market survey.

## 12. Risks, gaps and next research steps

- **Corpus bias.** Five vendors, with ST and Microchip added in batch 3. NXP is missing because nxp.com refused the script client. Silicon Labs, Nordic and Renesas were not searched. Five open designs, two of them student or hobby projects (R5, R6).
- **Inferred absences.** Several absences rest on complete register maps (marked in the notes). An absence is weaker evidence than a statement.
- **Papers.** None studies GPIO interrupt or filter hardware directly. Rates for G2, G3, G4 and G6 have no research signal.
- **Patents.** Only United States records were checked, and no claims were read.
- **Not done:**
  - Pixel-clock timing values were not extracted from D5 and D6.
  - The safety features (U1) were not checked in counted sources.
  - Vega (JSSC 2022) could not be retrieved (HTTP 403).
- **Next steps:**
  - Ask the user to supply NXP reference manuals (for example i.MX RT, MCX N, K32L2B), downloaded under their own account, and register them as user-authorized. Optionally search Silicon Labs, Nordic and Renesas.
  - Search for papers on synchroniser mean time between failures and debounce circuits.
  - Read the pixel-timing chapters of D5 and D6.

## 13. Deliverables

| Deliverable | Status | Path | Content |
|---|---|---|---|
| Research report | final | `gpio_dma_capture_research_report_2026-12-22_v3.md` | This report (v3: 19 product families) |
| Research report v2 | superseded | `gpio_dma_capture_research_report_2026-12-22_v2.md` | 10 families, paper population corrected to 11 |
| Research report, first draft | superseded | `gpio_dma_capture_research_report_2026-12-22.md` | Counted P1 by mistake |
| Earlier research report | superseded | `gpio_dma_feature_research_report.md` | First study, 2026-11-21, GPIO-DMA only |
| Source manifest | final | `vlsit_source_manifest.csv` | 19 datasheets, 12 papers (11 counted), 6 repositories |
| Superseded source rows | final | `vlsit_superseded_sources.csv` | SLAU846F row, replaced by SLAU846G |
| U1 feature extract | final | `u1_reference_feature_extract.md` | Notable features of the user reference, origin withheld |
| Architecture diagram | final (from the first study) | `gpio_dma_architecture.drawio` | F1 to F4 couplings |
| New capture diagram | not produced | none | The 024_GPIO specification already documents its capture path, and no counted source documents a GPIO-integrated capture block to draw from |

Bundle checker on 2026-12-22: see the completion notice; the report and the deliverable register are recorded before the final check.

## 14. Abbreviations and feature glossary (R-033)

### 14.1 Abbreviations

| Abbreviation | Full term | Meaning in this report |
|---|---|---|
| APB | Advanced Peripheral Bus | Simple register bus used by 024_GPIO and U1 |
| ARM | Arm (processor architecture and company) | Architecture of the D3 peripheral document and of P7's Cortex-M4 |
| BCM2835 | Broadcom BCM2835 SoC | Product family D3 |
| AU | AU sub-family suffix | XMEGA AU device line (D19) |
| DA | DA sub-family suffix | AVR DA device line (D18) and SAM DA1 (D17) |
| DS40001882 | Microchip document number | SAM D21/DA1 data sheet (D17) |
| DS40002183 | Microchip document number | AVR DA data sheet (D18) |
| DS60001507 | Microchip document number | SAM D5x/E5x data sheet (D16) |
| EF | EF sub-family suffix | PIC32MZ EF device line, not retrieved |
| K32L2B | NXP K32 L2B MCU family | Suggested NXP family for a user-supplied batch |
| MCX | NXP MCX MCU series | Suggested NXP family for a user-supplied batch |
| MX | i.MX (NXP processor brand) | Part of the name i.MX RT |
| PORT | Port peripheral | Microchip and NXP GPIO port block |
| RM0090 | ST reference manual number | STM32F4 manual (D11) |
| RM0433 | ST reference manual number | STM32H7 manual (D12) |
| RM0440 | ST reference manual number | STM32G4 manual (D15) |
| RM0444 | ST reference manual number | STM32G0 manual (D14) |
| RM0456 | ST reference manual number | STM32U5 manual (D13) |
| RT | i.MX RT crossover MCU series | Suggested NXP family for a user-supplied batch |
| STM32F4 | STM32 F4 series | Family D11 |
| STM32G0 | STM32 G0 series | Family D14 |
| STM32G4 | STM32 G4 series | Family D15 |
| STM32H7 | STM32 H7 series | Family D12 |
| STM32H742 | STM32H742 device | Device covered by RM0433 |
| STM32U5 | STM32 U5 series | Family D13 |
| DA1 | SAM DA1 sub-family | Automotive variant of SAM D21 (D17) |
| L2B | L2B sub-family suffix | Part of the NXP K32L2B family name |
| AVR | AVR 8-bit microcontroller architecture | Architecture of D18 and D19 |
| BOTH | Both-edges sense value | SAM EIC sense setting for both edges |
| BSRR | Bit set/reset register | STM32 atomic GPIO output register |
| CTRL | Control register | SAM PORT control register with the sampling setting |
| DCMI | Digital Camera Interface | STM32 camera capture peripheral |
| DMAC | DMA Controller | SAM DMA controller with event inputs |
| DMAMUX | DMA request multiplexer | STM32 block routing requests and triggers, including EXTI, to DMA channels |
| EIC | External Interrupt Controller | SAM block for pin interrupts with sense and filter settings |
| EVSYS | Event System | Microchip peripheral-to-peripheral event routing |
| EXTI | Extended interrupt and event controller | STM32 pin interrupt and event controller |
| EXTI_RTSR | EXTI rising trigger selection register | STM32 rising-edge enable register |
| FILTEN | Filter enable bit | SAM EIC majority filter enable |
| FTSR | Falling trigger selection register | STM32 falling-edge enable register |
| GPDMA | General-purpose DMA | STM32U5 DMA controller |
| I2C | Inter-Integrated Circuit bus | Serial bus whose glitch filters are not GPIO filters |
| LINE0 | EXTI line 0 | First STM32 external interrupt line |
| OUTCLR | Output clear register | Microchip atomic clear register |
| OUTSET | Output set register | Microchip atomic set register |
| OUTTGL | Output toggle register | Microchip atomic toggle register |
| PCC | Parallel Capture Controller | SAM D5x/E5x parallel data and camera capture block |
| PIC32MZ | Microchip PIC32MZ MCU family | Family not retrieved (HTTP 403) |
| PSSI | Parallel Synchronous Slave Interface | STM32U5 generic parallel capture interface |
| RTSR | Rising trigger selection register | STM32 rising-edge enable register |
| SAM | Microchip SAM MCU series | Families D16 and D17 |
| SENSE | Sense configuration field | SAM EIC field selecting edge or level detection |
| STM32 | STMicroelectronics STM32 MCU series | Families D11 to D15 |
| XMEGA | AVR XMEGA MCU series | Family D19 |
| BSD | Berkeley Software Distribution (licence) | Permissive licence family of R2 |
| CORE | CORE open-access aggregator | Repository that refused the download of one candidate paper |
| CRC | Cyclic Redundancy Check | Checksum unit, named only in the area scale |
| DSP | Digital Signal Processing | Signal-processing engine, named only in the area scale |
| ESP32 | Espressif ESP32 MCU series | Product families D4 to D6 (C6, S3, P4) and the MCU of P12 |
| GNU | GNU's Not Unix project | Author of the GPL licence |
| IO | Input/Output | Pin or data path in or out of the chip |
| IOP | IOP Publishing | Publisher where one candidate paper was not found |
| LED | Light-Emitting Diode | Example load driven by a pin engine |
| MSPM0 | Texas Instruments MSPM0 MCU series | Product family D8 |
| NEORV32 | NEORV32 RISC-V processor project | Repository R2 |
| OR | Logical OR | Combining two detections into one |
| OV7670 | OmniVision OV7670 image sensor | Low-cost camera with the 8-bit parallel bus, used in P6 and P7 |
| PDF | Portable Document Format | Retained source file format; locators are PDF page numbers |
| PHY | Physical-layer interface | Analog interface block, named only in the area scale |
| RP2040 | Raspberry Pi RP2040 MCU | Product family D1 |
| RP2350 | Raspberry Pi RP2350 MCU | Product family D2 |
| US | United States | Patent jurisdiction searched |
| VHSIC | Very High Speed Integrated Circuit | Program name inside the VHDL acronym |
| C1 | Feature code C1 | Dedicated camera capture with DMA |
| C2 | Feature code C2 | Programmable parallel capture into DMA |
| CAM | Camera | Camera part of the LCD_CAM block in D5 and D6 |
| CC13x2 | Texas Instruments wireless MCU family | Product family D10 |
| CLR | Clear | Register alias that clears selected output bits |
| CPU | Central Processing Unit | The processor core that DMA and event fabrics offload |
| D1 | Source code D1 to D10 | Product document identifiers of section 3.1 |
| D10 | Source code D10 | CC13x2/CC26x2 manual |
| D11 | Source code D11 to D19 | ST and Microchip documents of batch 3 (section 3.1) |
| D12 | Source code D12 | STM32H7 manual |
| D13 | Source code D13 | STM32U5 manual |
| D16 | Source code D16 | SAM D5x/E5x data sheet |
| D17 | Source code D17 | SAM D21/DA1 data sheet |
| D18 | Source code D18 | AVR DA data sheet |
| D19 | Source code D19 | XMEGA AU manual |
| DATE | Design, Automation and Test in Europe | Conference of P2 |
| DFT | Design for Test | Scan and test structures |
| DMA | Direct Memory Access | Hardware that moves data without the CPU |
| DMAMASK | DMA mask register | D8 register that limits which GPIO bits a DMA write may change |
| DOI | Digital Object Identifier | Persistent paper identifier used for deduplication |
| DOUTSET | Data output set register | D8 and D10 register for atomic set |
| DOUTTGL | Data output toggle register | D8 and D10 register for atomic toggle |
| DVP | Digital Video Port | 8-bit parallel camera bus with pixel clock and sync signals |
| F1 | Feature code F1 | DMA writes GPIO output with a per-bit mask |
| F2 | Feature code F2 | Pin requests DMA |
| F3 | Feature code F3 | GPIO event to DMA through an event fabric |
| F4 | Feature code F4 | DMA-fed pin engine |
| FIFO | First-In, First-Out buffer | Queue that stores data words in arrival order |
| FPGA | Field-Programmable Gate Array | Reconfigurable logic device used in P4 |
| FSM | Finite-State Machine | Sequential controller, such as the 024_GPIO DMA request handshake |
| G1 | Feature code G1 to G6 | Basic GPIO features of section 4 |
| G2 | Feature code G2 | Both-edge interrupt |
| G3 | Feature code G3 | Level-sensitive interrupt |
| G4 | Feature code G4 | Configurable input synchroniser |
| G5 | Feature code G5 | Input glitch filter or debounce |
| G6 | Feature code G6 | Atomic or masked output write |
| GPHEN | GPIO pin high detect enable | D3 register for high-level detection |
| GPIO | General-Purpose Input/Output | Software-controlled digital pins and their controller |
| GPIOIBE | GPIO interrupt both edges register | D7 register enabling both-edge interrupts |
| GPIOIS | GPIO interrupt sense register | D7 register selecting edge or level |
| GPL | GNU General Public License | Copyleft licence of R4 |
| GPSET | GPIO pin output set register | D3 atomic set register |
| GPCLR | GPIO pin output clear register | D3 atomic clear register |
| HDL | Hardware Description Language | Verilog, SystemVerilog or VHDL |
| HTTP | Hypertext Transfer Protocol | Web protocol; HTTP 403 means access refused |
| ID | Identifier | Row key in the tables |
| IEEE | Institute of Electrical and Electronics Engineers | Publisher of P3, P4, P5 |
| INTR0 | Interrupt register 0 | D1 and D2 raw interrupt register |
| INT_EN | Interrupt enable register | 024_GPIO interrupt enable |
| INT_INJ | Interrupt injection register | 024_GPIO software interrupt set |
| IP | Intellectual Property block | Reusable hardware block such as 024_GPIO |
| IoT | Internet of Things | Connected low-power devices targeted by P2, P4, P5 |
| JSSC | IEEE Journal of Solid-State Circuits | Journal of P5 |
| LCD | Liquid-Crystal Display | Display part of the LCD_CAM block |
| LCD_CAM | LCD and camera controller | D5 and D6 block with camera capture |
| MCU | Microcontroller Unit | Single-chip processor with peripherals |
| MIT | Massachusetts Institute of Technology (licence) | Permissive licence of R5 and R6 |
| MSPM0G | Texas Instruments MSPM0 G-series | Product family D8 |
| NOASSERTION | No licence assertion | GitHub value when no licence is recognised |
| NXP | NXP Semiconductors | Vendor not in the corpus |
| O1 | Opportunity code O1 to O6 | Proposals of section 10 |
| O2 | Opportunity code O2 | Programmable debounce |
| O3 | Opportunity code O3 | Separate mask and masked status |
| O4 | Opportunity code O4 | Capture limits and error flag |
| O5 | Opportunity code O5 | Event output per pin |
| O6 | Opportunity code O6 | Atomic output set and clear |
| OSC | Oscillator clock domain | The 024_GPIO event-path clock |
| P1 | Paper code P1 to P12 | Paper identifiers of section 3.2 |
| P2 | Paper code P2 | PELS |
| P3 | Paper code P3 | iDMA |
| P4 | Paper code P4 | Rusci et al. |
| P5 | Paper code P5 | Mr.Wolf |
| P6 | Paper code P6 | Manycore vision processor |
| P7 | Paper code P7 | Red peach detection |
| P8 | Paper code P8 | DMA wearable storage |
| P9 | Paper code P9 | SMU platform |
| P10 | Paper code P10 | High-speed data acquisition software |
| P11 | Paper code P11 | Interrupt latency circuit |
| P12 | Paper code P12 | ESP32 timing and jitter |
| P1IES | Port 1 interrupt edge select register | D9 register selecting one edge |
| PARL_IO | Parallel IO controller | D4 and D6 programmable parallel engine |
| PATMOS | Power and Timing Modeling, Optimization and Simulation workshop | Venue of the µDMA candidate |
| PB-04 | Potential bug 04 of the 024_GPIO implementation review | Narrow strobe or glitch causes silent pixel loss |
| PCLK | APB clock | Bus clock of 024_GPIO |
| PELS | Peripheral Event Linking System | Event-linking unit of P2 |
| PIO | Programmable Input/Output | D1 and D2 state-machine pin engines |
| PPA | Power, Performance and Area | Integration cost triad |
| PULP | Parallel Ultra-Low Power platform | Open hardware project of P2, P3, P5 |
| PxOUT | Port x output register | D9 output data register |
| R1 | Repository code R1 to R6 | Repository identifiers of section 3.3 |
| R3 | Repository code R3 | Caravel pad-control block |
| R4 | Repository code R4 | core_soc |
| R5 | Repository code R5 | GPIO-Bank-32 |
| R6 | Repository code R6 | uvm-apb-peripherals |
| RAW_INT | Raw interrupt status register | 024_GPIO sticky status |
| RC | Resistor-capacitor | External analog filter |
| RTL | Register-Transfer Level | Synthesizable hardware description |
| S0 | Synchroniser stage 0 | First sampled value in the 024_GPIO filter |
| S1 | Synchroniser stage 1 | Second sampled value in the 024_GPIO filter |
| SET | Set | Register alias that sets selected output bits |
| SLAU846F | TI document number, revision F | Withdrawn MSPM0G manual revision |
| SLAU846G | TI document number, revision G | Current MSPM0G manual revision |
| SMU | Synchronised Measurement Unit | Measurement platform of P9 |
| SoC | System-on-Chip | Integrated circuit with processor and peripherals |
| SPDX | Software Package Data Exchange | Standard licence identifiers |
| ST | STMicroelectronics | Vendor not in the corpus |
| SWCU185G | TI document number | CC13x2/CC26x2 manual revision |
| T6 | Test 6 of the 024_GPIO review test plan | Narrow strobe and glitch test |
| TI | Texas Instruments | Vendor of D7 to D10 |
| TM4C123 | Texas Instruments Tiva C MCU | Product family D7 |
| U1 | User reference 1 | Licensed GPIO databook supplied by the user, context only |
| URL | Uniform Resource Locator | Web address |
| USPTO | United States Patent and Trademark Office | Patent database used |
| UVM | Universal Verification Methodology | Testbench methodology of R6 |
| VHDL | VHSIC Hardware Description Language | HDL of R2 |
| VSYNC | Vertical synchronisation | Camera frame-start signal |
| W1C | Write 1 to clear | Status bit cleared by writing 1 |
| W1TC | Write 1 to clear (alias register) | D4 to D6 atomic clear register |
| W1TS | Write 1 to set (alias register) | D4 to D6 atomic set register |
| XOR | Exclusive OR | Toggle alias of D1 and D2 |

### 14.2 Feature/function glossary

| Feature/function | Definition | How it works | Why a user needs it | Related features |
|---|---|---|---|---|
| G1 Per-pin edge interrupt | An interrupt raised when one pin changes in a chosen direction | The synchronised pin is compared with its previous value; a rising or falling change sets a sticky status bit that drives the interrupt when enabled | Event-driven firmware instead of polling | G2, G3, G4, G5 |
| G2 Both-edge interrupt | An interrupt on any change of a pin | Rising and falling detections are ORed, by two enable bits or by one mode value | Encoders, pulse-width measurement and change detection without reprogramming the polarity | G1 |
| G6 Atomic or masked output write | A write that changes only selected output bits | Separate set, clear and toggle registers, or a mask field next to the data, update the output register in one bus write | Avoids read-modify-write races between interrupt handlers, cores or DMA | F1 |
| G3 Level-sensitive interrupt | An interrupt that stays active while the pin holds a level | The synchronised level, after polarity, drives the status directly; the status follows the pin and is not latched | Shared or wired-OR request lines that hold until served | G1 |
| F4 DMA-fed pin engine | A small programmable engine that drives pins from data supplied by DMA | State machines or a parallel transmit unit read a FIFO refilled by DMA and shift the data out with programmed timing | Custom or parallel protocols without CPU timing | C2, F1 |
| G4 Configurable input synchroniser | A synchroniser that can be bypassed or switched to the other clock edge | A multiplexer selects the raw, single-flop or two-flop sampled input per pin | Lower latency for inputs already synchronous to the GPIO clock | G5 |
| F1 DMA writes GPIO output with per-bit mask | A DMA write to the GPIO output that changes only permitted bits | A mask register gates which bits a DMA write may modify | Waveform output on some pins while software controls the rest | G6, F4 |
| C2 Programmable parallel capture into DMA | Capturing a parallel bus with a general-purpose engine | A state machine or parallel receive unit samples the pins on a clock or strobe, fills a FIFO and requests DMA | Camera, logic-analyser or custom bus input without a dedicated controller | C1, F4 |
| F3 GPIO event to DMA through an event fabric | A pin event that triggers a DMA task or another peripheral through a routing matrix | The GPIO emits an event pulse; a programmable matrix routes it to a task input, such as a DMA channel start | CPU-free reaction to pin events in low-power modes | F2, G1 |
| G5 Input glitch filter or debounce | Rejection of pulses shorter than a set length | A counter or sampler requires the input to be stable for N clock cycles before the filtered value changes | Prevents false interrupts and counts from noise and switch bounce | G4, G1 |
| F2 Pin requests DMA | A pin edge that raises a DMA request directly | Edge detection on a pin, or a group of pins, drives the DMA request line, with or without an acknowledge | Pacing transfers by an external data-ready strobe | F3, C1 |
| C1 Dedicated camera or parallel capture with DMA | A fixed-function receiver for the parallel camera bus or a generic parallel data bus | It samples data on the pixel clock while sync is valid, buffers the data in a FIFO and requests DMA; it stops or flags on overflow | Low-cost image sensors with no per-pixel CPU work | C2, F2 |

## 15. References

- **D1 to D19:** see `vlsit_source_manifest.csv` for the URL, revision, SHA-256 and access basis. The locators are PDF page numbers of the retained files.
- **P1:** DOI 10.14716/ijtech.v10i2.795.
- **P2:** arXiv:2311.09645v2 (DATE 2024).
- **P3:** arXiv:2305.05240v2 (IEEE Transactions on Computers).
- **P4:** DOI 10.1109/JIOT.2017.2731301 (arXiv:1705.00221v1).
- **P5:** DOI 10.1109/JSSC.2019.2912307.
- **P6:** DOI 10.3390/s21217137.
- **P7:** DOI 10.3390/s121014129.
- **P8:** DOI 10.3390/s24154982.
- **P9:** DOI 10.3390/s22145074.
- **P10:** DOI 10.3390/electronics12204206.
- **P11:** DOI 10.3390/electronics13091626.
- **P12:** DOI 10.3390/electronics15091970.
- **R1 to R6:** see section 3.3. Repository files are cited as `file:line` at the pinned commits.
- **First study:** `gpio_dma_feature_research_report.md` (2026-11-21).
- **024_GPIO implementation review:** `024_GPIO/review/vlsit_impl_2026-12-22.md`. It is the source of F-004, F-018 and PB-04.
