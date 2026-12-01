# Verification plan: GPIO IP (024_GPIO), release 2.5

The readable plan for gate G0 (R-245). `vplan.csv` holds the machine-checked traceability; this document holds the strategy, the environment, the test plan and the closure criteria. Status: **G0 approved by the user on 2026-11-21** (approver name not supplied). Execution state and results: `../verification_report.md` and `../findings.md`.

## 1. Identification and approval

| Field | Value |
|---|---|
| Project / artifact / version | VLSIT_OPEN_IP_CORE / 024_GPIO GPIO IP (8 pins, APB4, event filter, interrupts, edge counters, pixel capture FIFO and DMA request) / release 2.5 |
| Level | block (standalone IP; R-261) |
| Specification | `LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.5.docx` (replaced by v2.6 on 2026-11-23, text only; see review/GPIO_change_and_review_record.md section 12), release 2.5, SHA-256 `740417b303ac4652f498e834bb4ceba9b52cb2fbb884f74cb5aafb80dfd7ac32`; register description `change_dma/GPIO_CSR_modified.xlsx`; change decisions in `change_dma/rtl_ip_report.md` sections 8 and 9.5 |
| Protocol standards | AMBA APB Protocol Specification, Arm IHI 0024 Issue D (APB4 subset), converted copy in the skill `vlsit-asic-ip-microspec` reference/md_doc |
| RTL baseline | top `m_legacy_gpio_wrap`; 6 files in `024_GPIO/rtl` (hashes recorded at snapshot time, step 4b); CSR also as `m_legacy_gpio_csr` with PARA_ASYNCHRONOUS = 1 |
| Machine-readable plan | `verification/plan/vplan.csv`, `requirements.txt`, `requirements_text.md`, `functional_matrix.md` |
| Author / reviewer | AI-generated draft (Claude), reviewer: to be named / to be named |
| G0 decision | approved, the user of the session, 2026-11-21 ("Approve G0, làm như đề xuất"); name not supplied |

Independence note (R-103, R-232): release 2.5 of the specification was written in this session from the approved change plan and from the RTL behaviour observed in tests. Where a requirement came only from the specification text of 2.5, the checks below are derived from the requirement text and not from the RTL bodies; the reviewer should confirm requirements REQ-GPIO-024 to REQ-GPIO-033 against the approved plan (report section 8), which is the user-approved source.

## 2. Scope

### 2.1 Configurations under verification

| Config ID | Parameters and defines | Why it is in scope |
|---|---|---|
| cfg_default | `m_legacy_gpio_wrap` as shipped (CSR PARA_ASYNCHRONOUS = 0, library cells as RTL models, no LEGACY_SIGNOFF) | the product configuration |
| cfg_async_csr | `m_legacy_gpio_csr` alone with PARA_ASYNCHRONOUS = 1 | fix of BUG-001; the wrapper does not use this mode, so only the CSR is verified |

### 2.2 Out of scope

| Item | Reason | Where it is verified instead | Approver |
|---|---|---|---|
| Pad cell, pad wrapper, pad polarity of o_gpio_pad_oe | outside the IP; polarity is [TBD] in the specification | SoC pad verification | to be named |
| SoC DMA, mux, camera device, FU3 | outside the IP; SoC specification not edited | SoC level | to be named |
| Gate-level, timing, CDC and RDC sign-off, LEGACY_SIGNOFF library cell netlist | other flows | CDC/RDC/SDC reviews, synthesis flow | to be named |
| Code coverage (line, branch, toggle, FSM) | no working coverage tool on this machine (Q-002 decision) | reported as not measured | to be named |
| Pixel clock, PCLK frequency and DMA latency of the SoC (ASM-4) | numbers are not specified (TBD) | SoC integration; plan uses the rule 5 PCLK + ack latency per pixel | to be named |

## 3. Features, requirements and method

| Feature | Requirement IDs | Priority | Method | Reason for the method |
|---|---|---|---|---|
| apb_access | PROTO-APB-3.1; PROTO-APB-3.2; PROTO-APB-3.3; PROTO-APB-3.4; REQ-GPIO-001; REQ-GPIO-002; REQ-GPIO-003; REQ-GPIO-004; REQ-GPIO-005 | high/medium | formal+simulation/simulation | protocol timing: formal for the handshake assertions, simulation for traffic |
| register_map | REQ-GPIO-006; REQ-GPIO-007; REQ-GPIO-008 | high/low | formal+simulation/simulation | generated read/write tests from the register description |
| gpio_input | REQ-GPIO-009 | high | simulation | multi-clock data path against an independent model |
| event_filter | REQ-GPIO-010; REQ-GPIO-011 | high | simulation | two asynchronous clocks and ratios: simulation |
| interrupt | REQ-GPIO-012; REQ-GPIO-013; REQ-GPIO-014; REQ-GPIO-015; REQ-GPIO-016; REQ-GPIO-017 | high/low/medium | formal+simulation/simulation | W1C/priority logic by formal, event behaviour by simulation |
| edge_counter | REQ-GPIO-018; REQ-GPIO-019 | high/medium | formal/simulation | model compare; wrap by formal (2^32 not reachable in simulation) |
| reset_domains | REQ-GPIO-020; REQ-GPIO-021; REQ-GPIO-022 | high/medium | simulation | asynchronous resets at random phase: simulation |
| csr_async | REQ-GPIO-023 | medium | simulation | two clocks: simulation |
| capture_fifo | REQ-GPIO-024; REQ-GPIO-026; REQ-GPIO-027; REQ-GPIO-028; REQ-GPIO-031; REQ-GPIO-033 | high | formal+simulation/simulation | bounded control logic: formal plus data compare in simulation |
| strobe_delay | REQ-GPIO-025 | high | simulation | sampling instant against a pixel model: simulation |
| dma_handshake | REQ-GPIO-029; REQ-GPIO-030; REQ-GPIO-032 | high | formal+simulation/simulation | FSM and handshake: formal plus simulation |

### 3.1 Function inventory and functional verification matrix (R-246)

The full matrix is in `functional_matrix.md` (output of `vlsit_verify_plan.py matrix`). Combined tests, widest first: `t_combined_pixel_stream` (6 functions), `t_combined_apb_background` (5), `t_combined_reset_in_flight` (4). `csr_async` has no combined test (reason in the vplan: it exists only in the CSR-only configuration).

## 4. Failure-mode list (R-242)

| FM ID | Feature | Failure mode | Trigger condition | Expected detection | Test | Checker | Bin |
|---|---|---|---|---|---|---|---|
| FM-001 | apb_access | extra, missing or variable wait state; PREADY held or double pulse | any register access | protocol assertion fires | t_apb_prdata_hold; t_apb_proto_random; t_apb_pslverr_pprot; t_apb_timing; t_combined_apb_background | chk_apb_ref; chk_cap_model; chk_evt_model; chk_reg_model | cg_apb_pprot; cg_apb_strb; cg_apb_xfer; cg_cross_apb_cap |
| FM-002 | register_map | wrong reset value, wrong access type, field aliasing, reserved bit not 0 | reset and every register access | register model mismatch | t_apb_strobe; t_apb_unmapped; t_cap_regs; t_pad_out_oe; t_reg_map_generated; t_reg_reset_reserved; t_version | chk_apb_ref; chk_cap_model; chk_pad_out; chk_reg_model | cg_apb_addr; cg_apb_strb; cg_cap_sts; cg_pad_out; cg_reg_access |
| FM-003 | gpio_input | wrong number of synchronizer stages for a SYNC_EN value; SYNC_EN switch glitch | pad change with SYNC_EN 0/1, switching SYNC_EN | latency compare | t_gpio_in_path | chk_in_model | cg_in_path |
| FM-004 | event_filter | short pulse accepted, valid change lost, latency off by one for some clock ratio | pulse widths 1 to 4 OSC cycles over OSC:PCLK ratios | event model mismatch | t_combined_pixel_stream; t_event_filter_pulse; t_event_latency | chk_cap_model; chk_cnt_model; chk_evt_model; chk_in_model | cg_cap_stream; cg_clock_ratio; cg_cross_cap_int; cg_filter_width |
| FM-005 | interrupt | RAW_INT lost on a same-cycle software clear, INT_STA mask wrong, level mode not re-set | clear and event in the same cycle; level held | RAW_INT / o_gpio_int model mismatch | t_int_inject; t_int_level; t_int_mask; t_int_modes; t_raw_int_w1c; t_wake_alias | chk_evt_model; chk_reg_model | cg_int_mask; cg_int_mode; cg_raw_int_race |
| FM-006 | edge_counter | wrap error, count lost on clear race, count with CNT_EN = 0, wrong edge | 2^32 wrap, clear and edge in one cycle | counter model mismatch | t_cnt_basic; t_cnt_clear_race; t_cnt_wrap; t_combined_pixel_stream | chk_cap_model; chk_cnt_model; chk_evt_model; chk_in_model | cg_cap_stream; cg_cnt_cfg; cg_cnt_clear_race; cg_cnt_wrap; cg_cross_cap_int |
| FM-007 | reset_domains | false event after an OSC-only reset; event lost during OSC reset | OSC-only reset with steady pad and with a changing pad | event model mismatch | t_osc_reset_only; t_reset_event | chk_cnt_model; chk_evt_model | cg_osc_reset; cg_reset_event |
| FM-008 | csr_async | wrong data across the async register clock; hang with no PREADY | clock ratios of PCLK to register clock | read-back mismatch, timeout | t_csr_async_access | chk_apb_ref; chk_reg_model | cg_async_ratio |
| FM-009 | capture_fifo | wrong byte (shifted, previous pixel), reorder, duplicate, lost pixel | strobe with data skew 0 to 3 cycles | pixel model mismatch | t_cap_stream; t_combined_apb_background; t_combined_pixel_stream; t_dma_stall_stream | chk_apb_ref; chk_cap_model; chk_cnt_model; chk_evt_model; chk_in_model; chk_reg_model | cg_apb_xfer; cg_cap_stream; cg_cross_apb_cap; cg_cross_cap_int; cg_stall |
| FM-010 | capture_fifo | overflow overwrites a stored entry or wraps the pointer | more than 4 strobes while stalled | FIFO content / OVR mismatch | t_cap_fifo_full; t_dma_stall_stream | chk_cap_model | cg_fifo_level; cg_stall |
| FM-011 | capture_fifo | OVR lost on a same-cycle clear, cleared by EN = 0 | OVR set and software clear in one cycle | OVR model mismatch | t_ovr_w1c_race | chk_cap_model; chk_reg_model | cg_ovr_race |
| FM-012 | dma_handshake | request dropped before the acknowledge, new request while ack high, double pop, request with empty FIFO | ack latency 0 to 8, ack stuck, ack early | handshake assertions | t_combined_apb_background; t_dma_4phase; t_dma_fault_ack | chk_apb_ref; chk_cap_model; chk_dma_proto; chk_evt_model; chk_reg_model | cg_ack_latency; cg_apb_xfer; cg_cross_apb_cap; cg_dma_fault |
| FM-013 | dma_handshake | pop at the wrong time (after ack falls) or two pops per request | ack held high for many cycles | FIFO head / status mismatch | t_dma_pop_ack | chk_cap_model | cg_pop_time |
| FM-014 | capture_fifo | stale pixel after EN = 0 / 1, abort leaves req high, flushed event counted as a drop | clear EN with entries, mid-handshake and with an event in the pipeline | flush compare, a_cap_disabled_quiet | t_cap_abort; t_cap_disable_pipe; t_combined_reset_in_flight | chk_cap_model; chk_evt_model; chk_reg_model | cg_abort_phase; cg_reset_in_flight |
| FM-015 | capture_fifo | false capture from strobe state at reset or enable | enable while G low, while G high, reset with G low | no entry, no request | t_cap_disabled; t_cap_enable_levels | chk_cap_model | cg_cap_enable |
| FM-016 | strobe_delay | DLY off by one, wrong entry for the combination of DLY and data lag | DLY 0 to 3 x lag 0 to 4 | pixel model mismatch | t_cap_dly | chk_cap_model | cg_dly_lag |
| FM-017 | dma_handshake | deadlock when ack never returns; livelock with FIFO full | ack stuck low / high | watchdog; abort recovers | t_dma_fault_ack | chk_cap_model; chk_dma_proto | cg_dma_fault |
| FM-018 | reset_domains | reset in the middle of a capture or handshake leaves state | asynchronous reset at random cycles | reset-state compare | t_combined_reset_in_flight | chk_cap_model; chk_evt_model; chk_reg_model | cg_reset_in_flight |

## 5. Environment architecture

### 5.1 Block diagram

Batch-vector architecture for a block without a qualified VIP (reference/vlsit_large_ip_verification.md): an independent Python model produces the stimulus files and the expected traces; an SV harness replays the stimulus through BFMs and records DUT traces; the comparators and assertions judge.

```text
gpio_model.py (independent, from the spec)  --writes-->  vectors/<test>_<seed>.hex  +  expected/<test>_<seed>.trace
                                                              |                                |
tb_gpio_replay.sv (Icarus)                                   v                                |
  env_clk_rst (PCLK, OSC ratio, async resets) --------------> DUT m_legacy_gpio_wrap             |
  env_apb_master_bfm  --APB--> DUT ... DUT --APB read data--> mon_apb (passive) --> trace     |
  env_pad_bfm  --i_gpio_pad_in--> DUT  ... DUT --pad_out/oe/int/wake--> mon_out (passive) --> trace
  env_camera_bfm --i_gpio_cap_strb--> DUT                                                     |
  env_dma_bfm <--o_gpio_dma_req / --i_gpio_dma_ack--> DUT (latency, stall, fault knobs)       |
  assertion modules bound to the APB and DMA interfaces (chk_apb_ref protocol part, chk_dma_proto)
  coverage collectors (counters in the TB) fed by the monitors                                |
compare_trace.py: DUT trace vs expected trace (timing windows from the requirements) ---------+
formal/: yosys + SymbiYosys + z3 on formal wrappers (FIFO, handshake, W1C priority, counter, wake alias)
```

### 5.2 Components

| Component | Kind | Responsibility (one) | Interface / transaction | Source | Independence from the RTL | Qualification evidence |
|---|---|---|---|---|---|---|
| gpio_model.py | model | predict registers, pad outputs, events, interrupts, counters and the capture FIFO from the requirements | vector and trace files | new | REQ text only, no RTL bodies | known-answer cases and injected faults (Section 5.6) |
| env_clk_rst.sv | BFM | generate PCLK, OSC (ratio knob), register clock and asynchronous resets at chosen phases | clock/reset ports | new | interface facts only | self-test with a stub DUT |
| env_apb_master_bfm.sv | driver BFM | drive APB4 transfers with idle gaps from the vector file | APB signals | new (no qualified APB VIP on this machine, R-254) | APB IHI 0024D 3.1 to 3.4 | self-test against the APB assertion module |
| env_pad_bfm.sv | driver BFM | drive i_gpio_pad_in with pulse widths and phases from the vector file | pad port | new | REQ-GPIO-009..011 | self-test |
| env_camera_bfm.sv | driver BFM | drive G and D7..D0 as the DVP camera (COM10[5] = 1 gate), data skew knob | cap_strb and pad pins | new | report section 8.1 | self-test with a reference capture |
| env_dma_bfm.sv | driver BFM | implement the 4-phase DMA side with latency, stall and fault knobs; reads GPIO_CAP_DATA through the APB BFM | req/ack, APB read | new | REQ-GPIO-029, 030 | self-test |
| mon_apb.sv, mon_out.sv | passive monitors | record APB, outputs and handshake into the DUT trace | all ports (read only) | new | interface facts only | checked by the self-test and by mutation |
| chk_apb_ref (assertions) | assertion module | APB protocol and timing rules | APB | new | PROTO-APB-3.1..3.4 | injected protocol faults |
| chk_dma_proto (assertions) | assertion module | 4-phase rules, one pop per request | req/ack, internal-free | new | REQ-GPIO-029, 030 | injected handshake faults |
| compare_trace.py | scoreboard | compare DUT trace and expected trace, report the first mismatch with the requirement ID | trace files | new | timing windows from the requirements | known-answer pairs and mismatches |
| formal wrappers | formal | prove control properties | RTL copy with assumptions | new | REQ text | cover for each antecedent, injected bugs |

### 5.3 Checkers (always on, R-241)

| Checker ID | Kind | Requirements | Enabled by default | Qualification |
|---|---|---|---|---|
| chk_apb_ref | assertions + scoreboard (APB) | PROTO-APB-3.1; PROTO-APB-3.2; PROTO-APB-3.3; PROTO-APB-3.4; REQ-GPIO-001; REQ-GPIO-002; REQ-GPIO-003; REQ-GPIO-004; REQ-GPIO-005; REQ-GPIO-023 | yes in every test | known answer + injected fault (to run at G2/G3) |
| chk_reg_model | model compare (registers) | REQ-GPIO-001; REQ-GPIO-002; REQ-GPIO-006; REQ-GPIO-007; REQ-GPIO-013; REQ-GPIO-022; REQ-GPIO-023; REQ-GPIO-027; REQ-GPIO-031 | yes in every test | known answer + injected fault (to run at G2/G3) |
| chk_cap_model | model compare (capture FIFO and pixels) | REQ-GPIO-001; REQ-GPIO-022; REQ-GPIO-024; REQ-GPIO-025; REQ-GPIO-026; REQ-GPIO-027; REQ-GPIO-028; REQ-GPIO-029; REQ-GPIO-030; REQ-GPIO-031; REQ-GPIO-032; REQ-GPIO-033 | yes in every test | known answer + injected fault (to run at G2/G3) |
| chk_evt_model | model compare (events and interrupts) | REQ-GPIO-001; REQ-GPIO-010; REQ-GPIO-011; REQ-GPIO-012; REQ-GPIO-013; REQ-GPIO-014; REQ-GPIO-015; REQ-GPIO-016; REQ-GPIO-017; REQ-GPIO-020; REQ-GPIO-021; REQ-GPIO-022; REQ-GPIO-024 | yes in every test | known answer + injected fault (to run at G2/G3) |
| chk_pad_out | model compare (pad outputs) | REQ-GPIO-008 | yes in every test | known answer + injected fault (to run at G2/G3) |
| chk_in_model | model compare (GPIO_IN latency) | REQ-GPIO-009; REQ-GPIO-024 | yes in every test | known answer + injected fault (to run at G2/G3) |
| chk_cnt_model | model compare (counters) | REQ-GPIO-018; REQ-GPIO-019; REQ-GPIO-021; REQ-GPIO-024 | yes in every test | known answer + injected fault (to run at G2/G3) |
| chk_dma_proto | assertions (4-phase) | REQ-GPIO-029 | yes in every test | known answer + injected fault (to run at G2/G3) |

### 5.4 Clocks, resets and configuration knobs

| Item | Values or range | Source |
|---|---|---|
| i_gpio_pclk | 100 MHz base; OSC:PCLK ratios 1:3, 1:1.7, 1:1, 2.3:1, 3:1 (non-integer ratios give all phases) | verification choice, Q-005 |
| i_gpio_osc_clk | asynchronous to PCLK | spec 6.1 Clock |
| i_clk_reg (cfg_async_csr) | 0.3x to 3x of the APB clock | verification choice |
| resets | asynchronous active low; both together at power-up; OSC only; PCLK only; at random cycles in busy tests | spec 6.1 RESET, REQ-GPIO-020..022 |
| pixel period tp | 8 to 64 PCLK cycles; stall 0 to 3 tp | report 8.1; REQ-GPIO-032 |
| DMA acknowledge latency | 0 to 8 PCLK cycles | verification choice; rate rule needs 5 + latency <= tp |
| data lag L against G | 0 to 4 PCLK cycles; DLY 0 to 3 | REQ-GPIO-025 |

### 5.5 Workspace and tools

Workspace `024_GPIO/sim/` (initialized, schema 2; no tool has been executed). Tools found on this machine: Icarus Verilog and vvp (simulation), Yosys, SymbiYosys and Z3 (formal), Python 3.12 (model, generators, comparators). Verilator is present but its link step fails here, so it is not used for simulation; no coverage tool works (Q-002). The tool baseline will be recorded with the versions at step 7. Runtime budget: one job at a time until `resource_budget.json` is reviewed; the pilot run measures simulated time per second before any campaign (R-271). Existing tests of `verification/tests/directed/dma_gpio_to_mem` and `verification/tests/directed/bugfix` (22 testbenches) are reused as smoke seeds and are not counted as evidence of this plan.

### 5.6 Oracle qualification (R-125, R-263)

Before any stimulus campaign: (1) known-answer cases for `gpio_model.py` written from the requirement text; (2) injected-fault library applied to a copy of the RTL under `sim/mutants/` (about 30 mutants, for example: wait state off by one, strobe lane ignored, reserved bit writable, SYNC_EN latency wrong, filter accepts a short pulse, W1C priority swapped, counter clear wins, wrap wrong, FIFO depth 3 or 5, overflow overwrites, OVR cleared by EN = 0, pop on ack fall, double pop, request without entry, DLY off by one, flush missing, strobe edge polarity, OSC-only reset produces an event, async CSR data path wrong); (3) each checker must reject at least the mutants of its feature, and a surviving mutant is reviewed (equivalent or checker gap).

## 6. Test plan

### 6.1 Test list

Revised 2026-11-24 after the testcase audit (review/GPIO_testcase_audit_2026-11-24.md): new tests t_ovr_w1c_race, t_raw_int_race, t_cnt_upper_bytes, t_apb_alias_high and the formal wrap proof; t_cnt_clear_race and t_event_latency use exact expectations; every testcase has a header with purpose, software flow and checkpoints (verification/tests/gen_vectors.py --doc).

| Test ID | Type | Purpose: what the test proves | Functions / requirements | Scenario outline | Stimulus and constraints (source) | Failure modes | Expected bins | Method | Tier | Priority |
|---|---|---|---|---|---|---|---|---|---|---|
| t_combined_pixel_stream | combined | The capture path, the event path and the counters share the pad input; checks that pixel values stay exact while interrupts and counts stay correct | capture_fifo+interrupt+edge_counter+gpio_input+event_filter+strobe_delay; REQ-GPIO-024 | Pixel stream together with interrupts, counters and GPIO_IN readback on the same pins | Camera data toggles the pins while INT_MODE, CNT_EN and SYNC_EN are random and APB reads GPIO_IN | FM-009;FM-004;FM-006 | cg_cap_stream;cg_cross_cap_int | simulation | nightly | high |
| t_combined_apb_background | combined | APB accesses to the capture registers never disturb the FIFO, and events never disturb APB timing | apb_access+register_map+capture_fifo+dma_handshake+edge_counter; REQ-GPIO-001 | Random APB traffic mixed with capture, events and counters | Random register accesses, gaps 0 to 8, while the camera and DMA models run and pad pins toggle | FM-001;FM-009;FM-012 | cg_apb_xfer;cg_cross_apb_cap | simulation | nightly | high |
| t_combined_reset_in_flight | combined | Every state element returns to its reset value and no stale request or entry survives | reset_domains+capture_fifo+dma_handshake+interrupt; REQ-GPIO-022 | Reset at random cycles during capture, handshake and interrupt activity | Asynchronous reset of both domains at a random cycle in a busy test | FM-018;FM-014 | cg_reset_in_flight | simulation | nightly | high |
| t_apb_prdata_hold | directed | PRDATA holds until the next read | apb_access; REQ-GPIO-005 | PRDATA validity and hold | Read then idle and next read; PRDATA sampled at PREADY and later | FM-001 | cg_apb_xfer | simulation | nightly | medium |
| t_apb_proto_random | constrained_random | Write sequence follows APB 3.1 | apb_access; PROTO-APB-3.1 | Write transfer sequence checked by assertions on every cycle | All write transfers of all tests | FM-001 | cg_apb_xfer | formal+simulation | smoke | high |
| t_apb_pslverr_pprot | directed | No error response and no PPROT dependence | apb_access; REQ-GPIO-004 | PSLVERR stays 0 and PPROT is ignored | All accesses with PPROT 0..7 | FM-001 | cg_apb_pprot | formal+simulation | smoke | medium |
| t_apb_strobe | constrained_random | Only selected lanes change; PSTRB = 0 changes nothing | apb_access; REQ-GPIO-002 | Byte-lane writes for every register and every strobe pattern | PSTRB 0..15 on each register with data patterns | FM-002 | cg_apb_strb | simulation | smoke | high |
| t_apb_timing | directed | PREADY timing and effect time of a write are exactly as specified | apb_access; REQ-GPIO-001 | Write and read of every register with the fixed one wait state | APB master BFM drives SETUP/ACCESS back to back and with idle gaps 0 to 5 | FM-001 | cg_apb_xfer | formal+simulation | smoke | high |
| t_apb_unmapped | constrained_random | Unmapped reads return 0, writes change nothing | apb_access; REQ-GPIO-003 | Reads and writes to unmapped and unaligned addresses | All 16-bit addresses by sampling: gaps, offsets +1/+2/+3, above 0x11C | FM-002 | cg_apb_addr | simulation | nightly | medium |
| t_cap_abort | constrained_random | FIFO, pipeline and request are cleared; next enable starts clean | capture_fifo; REQ-GPIO-028 | Abort with entries and mid-handshake | Clear EN at every phase of the handshake and with 0 to 4 entries | FM-014 | cg_abort_phase | formal+simulation | nightly | high |
| t_cap_disable_pipe | directed | A strobe event in the pipeline when EN is cleared is flushed, not a drop: no push, no overrun, FIFO EMPTY (review of 2026-11-22, EX-001) | capture_fifo; REQ-GPIO-028 | EN cleared with an event in the strobe pipeline | One more falling edge of G, EN = 0 after 0 to 10 cycles, DLY 0 and 1, FIFO with 4 and 2 entries | FM-014 | cg_abort_phase; a_cap_disabled_quiet | simulation | nightly | high |
| t_ovr_w1c_race | directed | OVR hardware set against a W1C in the same cycle: hardware wins; exact CAP_STS per timing class, all classes required | capture_fifo; REQ-GPIO-027 | Drop and W1C at 24 offsets x 2 phases | FIFO full, 5th pixel, W1C of OVR after k cycles | FM-013 | cg_ovr_race | simulation+formal | nightly | high |
| t_raw_int_race | directed | RAW_INT hardware set against a W1C in the same cycle: hardware wins; exact value per timing class, all classes required | interrupt; REQ-GPIO-013 | Single edge event and W1C at 30 offsets x 2 phases | Pin 0 rising edge, W1C of bit 0 after k cycles | FM-007 | cg_raw_int_race | simulation+formal | nightly | high |
| t_cnt_upper_bytes | directed | Counter values above 255; partial W1C masks on every byte | edge_counter; REQ-GPIO-018/019 | 300+ edges on pin 0 and a random pin | Pulses, then W1C masks 0x100, 0x84, random|0xFF00, all ones | FM-006 | cg_cnt_cfg | simulation | nightly | high |
| t_apb_alias_high | directed | Images of registers at and above 0x200 are unmapped; no aliasing | apb_access; REQ-GPIO-003 | offset + k*0x200 and offset or 0x8000 | Read and write every image, then read all registers | FM-002 | cg_apb_addr | simulation | smoke | high |
| t_cnt_wrap (formal) | formal | 32-bit wrap and event-wins increment proven by k-induction from arbitrary states | edge_counter; REQ-GPIO-018/019 | count event at any counter value, including 0xFFFF_FFFF | props_cnt_wrap.svh, prove mode | FM-006 | - | formal | nightly | high |
| t_cap_disabled | directed | No entry and no request without enable | capture_fifo; REQ-GPIO-024 | No capture with EN = 0 and on the rising edge; line gaps | Strobe activity with EN = 0, HREF gaps (G high), then enable | FM-015 | cg_cap_enable | simulation | smoke | high |
| t_cap_dly | constrained_random | The sampling instant moves later by DLY cycles | strobe_delay; REQ-GPIO-025 | DLY 0 to 3 against data lag 0 to 4 | Random lag and DLY, constrained by the spec: lag <= DLY expected exact, lag > DLY expected previous pixel | FM-016 | cg_dly_lag | simulation | nightly | high |
| t_cap_enable_levels | constrained_random | No entry and no request from the strobe state | capture_fifo; REQ-GPIO-033 | Strobe level at reset and at enable; asynchronous strobe phase | Reset with G low/high, enable with G low/high, strobe edges at random phase to PCLK | FM-015 | cg_cap_enable | simulation | nightly | high |
| t_cap_fifo_full | directed | Full FIFO drops the new pixel and keeps the stored ones | capture_fifo; REQ-GPIO-026 | FIFO depth 4: fill, overflow, drain | DMA stalled, 1 to 8 strobes, then drain | FM-010 | cg_fifo_level | formal+simulation | smoke | high |
| t_cap_regs | directed | FULL, EMPTY, REQ and access types are as specified | capture_fifo; REQ-GPIO-031 | Status flags and register access types | Read GPIO_CAP_STS at every FIFO level and handshake state; write to every field | FM-002 | cg_cap_sts | simulation | smoke | high |
| t_cap_stream | directed | One byte per falling edge, in order, values equal the sent pixels | capture_fifo; REQ-GPIO-024 | Pixel stream with the camera model (FF D8 FF E0 ... pattern and random bytes) | Camera BFM: G = PCLK OR NOT HREF, data change at the falling edge, pixel period tp 8 to 64 PCLK, DMA BFM latency 0 to 6 | FM-009 | cg_cap_stream | simulation | smoke | high |
| t_cnt_basic | constrained_random | Counts equal the model for every setting | edge_counter; REQ-GPIO-018 | Counting, edge select, independence from interrupt settings | Random CNT_EN, CNT_FALL, INT_MODE, INT_EN, INT_INJ with pad edges | FM-006 | cg_cnt_cfg | simulation | nightly | high |
| t_cnt_clear_race | directed | Exact value per timing class: event before clear 0, same cycle 6 (old + 1, clear lost), clear before event 1; all classes required | edge_counter; REQ-GPIO-019 | Edge and clear in the same cycle | Software clear aligned with an event at every phase of the 3 PCLK sync latency | FM-006 | cg_cnt_clear_race | simulation | nightly | high |
| t_cnt_wrap | formal | Counter wraps at 2^32 (formal property on the counter flops) | edge_counter; REQ-GPIO-018 | 32-bit wrap | Formal property on the counter flops: count + 1 modulo 2^32 on every counted event, no change otherwise | FM-006 | cg_cnt_wrap | formal | full | medium |
| t_csr_async_access | constrained_random | Data and PREADY are correct for every clock ratio and nothing hangs | csr_async; REQ-GPIO-023 | CSR in PARA_ASYNCHRONOUS = 1: reads and writes across asynchronous clocks | Random accesses, register clock 0.3x to 3x of the APB clock | FM-008 | cg_async_ratio | simulation | nightly | medium |
| t_dma_4phase | constrained_random | req/ack follow the 4-phase rules for every latency | dma_handshake; REQ-GPIO-029 | Handshake with acknowledge latency 0 to 8 and holds | DMA BFM random latency and random ack hold | FM-012 | cg_ack_latency | formal+simulation | smoke | high |
| t_dma_fault_ack | fault_injection | No double pop, no spurious request, no deadlock that EN = 0 cannot clear | dma_handshake; REQ-GPIO-029 | Fault: acknowledge asserted without a request, stuck high, stuck low | ack high before the first request; ack stuck high from the first request; ack never returns | FM-012;FM-017 | cg_dma_fault | simulation | nightly | high |
| t_dma_pop_ack | directed | One pop per request exactly at the acknowledge rise; APB reads never pop | dma_handshake; REQ-GPIO-030 | Pop at the rising edge of the acknowledge; side-effect-free reads | Manual acknowledge control: read head, raise ack, read again, hold ack, drop ack | FM-013 | cg_pop_time | formal+simulation | smoke | high |
| t_dma_stall_stream | constrained_random | No pixel lost for a stall up to the specified tolerance | dma_handshake; REQ-GPIO-032 | DMA stall of three pixel periods and long random streams | Stall of 0 to 3 tp at tp >= 8; random streams with ack latency bounded by the rate rule (5 + latency <= tp) | FM-010;FM-009 | cg_stall | simulation | nightly | high |
| t_event_filter_pulse | constrained_random | Short pulses are removed and valid changes pass for every clock ratio | event_filter; REQ-GPIO-010 | Pulse widths 1 to 4 OSC cycles over several OSC:PCLK ratios | Pad pulses of random width and phase; ratios 1:3, 1:1.7, 1:1, 2.3:1, 3:1 | FM-004 | cg_filter_width;cg_clock_ratio | simulation | nightly | high |
| t_event_latency | constrained_random | Per stage: exactly 4 OSC edges to the OSC-domain event flop and 5 PCLK edges to o_gpio_int (4..5 when OSC and PCLK edges coincide) | event_filter; REQ-GPIO-011 | Event latency over the clock ratios | Isolated edges at random phase | FM-004 | cg_clock_ratio | simulation | nightly | high |
| t_gpio_in_path | constrained_random | Latency is 3 PCLK with SYNC_EN = 1 and 1 with SYNC_EN = 0 | gpio_input; REQ-GPIO-009 | GPIO_IN latency for SYNC_EN 0 and 1 and when SYNC_EN changes | Pad change at random PCLK phase; SYNC_EN toggled per pin including during a change | FM-003 | cg_in_path | simulation | nightly | high |
| t_int_inject | directed | Injection sets RAW_INT every cycle | interrupt; REQ-GPIO-015 | Software injection | INT_INJ set and clear sequences with the RAW_INT clear order | FM-005 | cg_int_mode | simulation | nightly | medium |
| t_int_level | directed | RAW_INT is set again every cycle while the level is active | interrupt; REQ-GPIO-016 | Level mode held and released | High and low level held for N cycles, clear while active, release | FM-005 | cg_int_mode | simulation | nightly | high |
| t_int_mask | constrained_random | INT_STA, per-pin register and o_gpio_int equal the model | interrupt; REQ-GPIO-014 | INT_EN mask, INT_STA and the combined output | Random INT_EN and RAW_INT sets | FM-005 | cg_int_mask | formal+simulation | smoke | high |
| t_int_modes | directed | Each mode selects the specified event | interrupt; REQ-GPIO-012 | Four INT_MODE values on all pins | Per-pin mode, rising, falling, high, low waveforms | FM-005 | cg_int_mode | simulation | smoke | high |
| t_osc_reset_only | constrained_random | No false event; a real change during the reset is reported afterwards | reset_domains; REQ-GPIO-021 | OSC-only reset with a steady and with a changing pad | OSC reset of 1 to 8 OSC cycles at random phase, pad steady, then a real edge before, during and after the reset | FM-007 | cg_osc_reset | simulation | nightly | high |
| t_ovr_w1c_race | directed | Hardware set wins over a same-cycle clear; EN = 0 keeps OVR | capture_fifo; REQ-GPIO-027 | OVR set, clear, race and keep on abort | Overflow and software clear in the same cycle; EN cleared with OVR set | FM-011 | cg_ovr_race | formal+simulation | smoke | high |
| t_pad_out_oe | constrained_random | o_gpio_pad_oe/out equal the register values every cycle | register_map; REQ-GPIO-008 | Pad outputs follow OE/OUT; input not gated by OE | Random OE/OUT writes with pad input toggling; GPIO_IN read after each change; OE = 0xFF with six pad patterns | FM-002 | cg_pad_out | formal+simulation | smoke | high |
| t_raw_int_w1c | directed | Hardware set wins over a same-cycle clear; no lost event | interrupt; REQ-GPIO-013 | RAW_INT set, W1C clear and hardware priority | Event, injection and clear in the same cycle, before and after | FM-005 | cg_raw_int_race | formal+simulation | smoke | high |
| t_reg_map_generated | directed | Register map matches the table | register_map; REQ-GPIO-006 | Reset value, access type and field width of every register, generated from the register table | Generated read-after-write sequences per register and field from the CSR workbook | FM-002 | cg_reg_access | simulation | smoke | high |
| t_reg_reset_reserved | directed | Reset values and reserved bits | register_map; REQ-GPIO-006 | Reset values read after reset, reserved bits | Read all registers after reset; write ones to reserved bits and read | FM-002 | cg_reg_access | simulation | smoke | high |
| t_reset_event | directed | A high pad at release gives a rising event | reset_domains; REQ-GPIO-020 | Pad high at the release of both resets | Pad high or low at release for each pin, rising and falling modes | FM-007 | cg_reset_event | simulation | smoke | medium |
| t_version | directed | GPIO_VERSION = 0x0001_0001 | register_map; REQ-GPIO-007 | Version register | Read GPIO_VERSION | FM-002 | cg_reg_access | simulation | smoke | low |
| t_wake_alias | directed | o_gpio_wake_int == o_gpio_int always | interrupt; REQ-GPIO-017 | Wake output equals the interrupt output | All interrupt activity | FM-005 | cg_int_mask | formal+simulation | smoke | low |

Every test runs with all applicable checkers enabled (R-241). Seeds and timeouts are recorded per run (R-109).

### 6.1a Functional verification matrix (R-246)

See `functional_matrix.md`; the test with the most functions runs first (`t_combined_pixel_stream`).

### 6.2 Regression tiers

| Tier | Tests | Seeds | Timeout per test | Pass criterion |
|---|---|---|---|---|
| smoke | tests with tier smoke | 1 each | 120 s | all pass, no vacuous assertion, formal smoke proofs pass |
| nightly | smoke + tier nightly | 5 each | 600 s | all pass, every failure triaged (R-218) |
| full | all tests + formal full + mutants | 20 each for random tests | 1800 s | clean regression, coverage merged, mutation target met |

Timeouts are initial values; the pilot run measures real time and the plan is updated before the campaign.

## 7. Formal plan

| Property ID | Kind | Statement | Requirement | Assumptions (each reviewed) | Bound or proof target | Cover for non-vacuity |
|---|---|---|---|---|---|---|
| a_fifo_no_overwrite | assert | a push while full never changes a stored entry; occupancy stays 0..4 | REQ-GPIO-026 | APB writes to GPIO_CAP_CTL arbitrary; DMA ack arbitrary but synchronous | unbounded (induction) or depth 24 | c_fifo_full_push |
| a_dma_4phase | assert | req stays high until ack; req low while ack high after a pop; no req while empty | REQ-GPIO-029 | ack input synchronous to PCLK | unbounded or depth 24 | c_req_ack_cycle |
| a_pop_once | assert | exactly one pop per ack rise; no pop otherwise | REQ-GPIO-030 | same | unbounded or depth 24 | c_pop |
| a_flush | assert | EN low next cycle empties FIFO and drops req | REQ-GPIO-028 | none | unbounded or depth 24 | c_abort_with_entries |
| a_ovr_hw_priority | assert | drop and a same-cycle software clear leave OVR = 1 | REQ-GPIO-027 | none | depth 12 | c_ovr_race |
| a_raw_int_hw_priority | assert | event and a same-cycle W1C leave RAW_INT = 1 | REQ-GPIO-013 | event input arbitrary | depth 12 | c_raw_race |
| a_wake_alias | assert | o_gpio_wake_int == o_gpio_int | REQ-GPIO-017 | none | depth 8 | c_int_high |
| a_pad_out_flop | assert | pad out/oe equal the register flops and follow a write one cycle after PREADY | REQ-GPIO-008 | APB master protocol-legal | depth 12 | c_write_oe |
| a_cnt_wrap | assert | a counted event gives count + 1 modulo 2^32; no change otherwise | REQ-GPIO-018 | event input arbitrary | unbounded (flop relation) | c_cnt_event |
| a_apb_timing / a_apb_3_x_01 | assert | APB rules: PREADY exactly one cycle after the ACCESS cycle, PSLVERR 0, strobe rules | REQ-GPIO-001, PROTO-APB-3.1..3.4 | master follows APB | unbounded or depth 16 | c_apb_write, c_apb_read |

Clock-domain crossing behaviour (OSC, async strobe, async CSR) is not proved by formal here; it is covered by multi-clock simulation. Proofs use `sby` with `smtbmc` and Z3 (or `abc pdr` when available).

## 8. Coverage model

| Covergroup or cross | Requirement | Why the bin is not trivial | Illegal or ignore bins |
|---|---|---|---|
| cg_apb_xfer | PROTO-APB-3.1; PROTO-APB-3.3; REQ-GPIO-001; REQ-GPIO-005 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_cross_apb_cap | REQ-GPIO-001 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_apb_strb | PROTO-APB-3.2; REQ-GPIO-002 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_apb_addr | REQ-GPIO-003 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_apb_pprot | PROTO-APB-3.4; REQ-GPIO-004 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_reg_access | REQ-GPIO-006; REQ-GPIO-007 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_pad_out | REQ-GPIO-008 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_in_path | REQ-GPIO-009 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_filter_width | REQ-GPIO-010 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_clock_ratio | REQ-GPIO-010; REQ-GPIO-011 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_int_mode | REQ-GPIO-012; REQ-GPIO-015; REQ-GPIO-016 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_raw_int_race | REQ-GPIO-013 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_int_mask | REQ-GPIO-014; REQ-GPIO-017 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_cnt_cfg | REQ-GPIO-018 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_cnt_wrap | REQ-GPIO-018 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_cnt_clear_race | REQ-GPIO-019 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_reset_event | REQ-GPIO-020 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_osc_reset | REQ-GPIO-021 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_reset_in_flight | REQ-GPIO-022 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_async_ratio | REQ-GPIO-023 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_cap_stream | REQ-GPIO-024 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_cap_enable | REQ-GPIO-024; REQ-GPIO-033 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_cross_cap_int | REQ-GPIO-024 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_dly_lag | REQ-GPIO-025 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_fifo_level | REQ-GPIO-026 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_ovr_race | REQ-GPIO-027 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_abort_phase | REQ-GPIO-028 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_ack_latency | REQ-GPIO-029 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_dma_fault | REQ-GPIO-029 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_pop_time | REQ-GPIO-030 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_cap_sts | REQ-GPIO-031 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |
| cg_stall | REQ-GPIO-032 | counts scenarios of the linked requirement under its boundary and race cases (bins listed in `verification/tb/coverage_bins.md` at G1) | illegal: bins that need a protocol violation by the BFM |

Functional coverage is counted by the testbench monitors (no coverage tool, Q-002). Every bin is reviewed for triviality before G1 (R-236).

## 9. Closure criteria

Targets fixed before any run (R-200); each metric reported separately (R-206). The targets are proposals for G0.

| Metric | Target | Measured by | Notes |
|---|---|---|---|
| Vplan obligations met | 100 % (43 obligations), no waiver | vlsit_verify_closure.py | waivers need an owner, reason and expiry |
| Functional coverage | 100 % of the bins of section 8, reviewed exclusions only | TB counters merged by script | not a tool database |
| Code coverage (line, branch, toggle, FSM) | not measured | none available | reported as not measured; residual risk stated |
| Assertions: proven or active, non-vacuous | 100 %; every antecedent covered | formal covers; TB hit counters |  |
| Mutation kill rate | >= 90 % of about 30 mutants, survivors reviewed | mutant runner script | equivalent mutants excluded with a reason |
| Regression | clean on tier full, seeds as in 6.2 | runner | failed runs preserved |

## 10. Risks, assumptions and open questions

| ID | Item | Impact on verification | Owner | Due |
|---|---|---|---|---|
| Q-004 | Pixel clock, PCLK and DMA latency of the SoC are not specified (ASM-4) | the rate rule is a verification assumption; real SoC rates are not verified | to be named | before G5 |
| Q-005 | OSC frequency requirement is [TBD] in the specification | clock ratios of 5.4 are my choice; the proof holds for those ratios only | to be named | G0 |
| Q-006 | Event latency is "approximate" in the specification | decided at G0 as proposed; refined during execution: the OSC part is 3 to 4 OSC cycles because the pad change has a random OSC phase, window 3r + 4 to 4r + 6 PCLK (findings T-002) | to be named | G0 |
| Q-007 | Pad polarity of o_gpio_pad_oe is [TBD] | only equality with GPIO_OE is checked | to be named | none |
| Q-008 | Verilator coverage is not usable; no code coverage | structural completeness is not measured; mutation and functional coverage are the substitutes | to be named | G5 |
| RISK-001 | Release 2.5 text was written by the same AI that changed the RTL | REQ-GPIO-021, 024..033 need a human check against the approved plan | reviewer | G0 |
| RISK-002 | Metastability model: library cells are plain flops in RTL, so crossing failures are not modelled | CDC correctness relies on the CDC review, not on this plan | to be named | G5 |

### 10.1 Protocol deviations (R-255)

| Clause | Standard | Design | Intended | Decision |
|---|---|---|---|---|
| APB 3.4 | PSLVERR optional for a completer | PSLVERR tied to 0 | yes (spec 6.7) | no deviation; slave never reports errors |
| APB 3.1 | wait states are allowed | exactly one wait state per access | yes (spec 6.7) | no deviation |
| APB PPROT | completer may use PPROT | PPROT ignored | yes (spec 6.7) | no deviation |

### 10.2 AI provenance (R-117..119)

This plan, the requirement inventory and the generators are AI-generated (model Claude Sonnet 5.5, 2026-11-21) and labelled so in the evidence bundle; no data was sent to an external AI service beyond this session. Autonomy level A2; no gate is signed by the AI (R-230).

## 11. Consistency check

```sh
python vlsit_verify_plan.py check verification/plan/vplan.csv --spec-index verification/plan/requirements.txt
```

Result: RESULT: PASS, 43 rows, 0 errors, 0 findings (2026-11-21). Plan validation only; closure is not established.
