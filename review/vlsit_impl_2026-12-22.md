# Implementation review of m_gpio_wrap (024_GPIO) - 2026-12-22

Specification: `spec/GPIO_HDS_legacy_v2.7.docx` (V2.7, 2026-11-25, SHA-256 prefix `c29359a7e3c56323`), read through a Markdown conversion. RTL: `rtl/filelist.f` (6 files, top `m_gpio_wrap`, git `d0f5880`). The RTL, the specification and the existing logs were not changed (R-024). Companion bilingual report with the scorecard and the consistency matrix: `review/reference/impl_review_2026-12-22/REVIEW_GPIO_IMPL.md`.

**Tóm tắt (VI).** RTL hiện tại khớp với spec v2.7 ở mọi điểm chức năng đã đọc: port list (22/22), APB timing một wait state, decode 16 bit, W1C với hardware ưu tiên, bốn interrupt mode, bộ đếm cạnh 32 bit, capture FIFO 4x8 và handshake DMA 4 pha. Không tìm thấy bug RTL nào vi phạm spec. Các vấn đề nằm ở: (1) bằng chứng sign-off gần như không có trong repo (không có lint, CDC, RDC, SDC, synthesis; log regression c008 mà verification report trích dẫn không còn trong `verification/sim/runs/`); (2) spec còn thiếu ràng buộc tần số OSC/PCLK và độ rộng xung strobe, khiến event hoặc pixel có thể mất mà không báo; (3) một số góc cạnh chưa được spec quy định (đổi DLY khi đang capture, tắt EN khi REQ đang lên); (4) nhiều lỗi văn bản trong spec. Kết luận: **Conditional**.

## 1. Summary

| Item | Value |
|---|---|
| Design | `m_gpio_wrap` |
| Review | Implementation review |
| Date | 2026-12-22 |
| Review items | 17 |
| Items with issues | 10 |
| Potential bugs | 6 |
| Findings | 19 |
| Critical | 0 |
| High | 4 |
| Medium | 10 |
| Low | 5 |
| Waivable | 3 |
| Fixable | 16 |
| Engineer confirmed | 0 |
| Pending confirmation | 25 |

Verdict: **Conditional** (weighted score 2.95 of 5, no Blocker; see the scorecard in the companion report). The RTL implements the specification as written; what is missing is sign-off evidence (lint, CDC, RDC, SDC, synthesis, reproducible regression logs) and four specification rules whose absence lets data be lost silently.

Severity mapping between the two reports: Blocker = Critical, Major = High, Minor = Medium, Observation = Low.

## 2. Review items

Every review point is checked one by one. Each item names its scope, the behaviour
analysed in detail, what is expected, the result and the related findings.

| Item | Title | Result | Related |
|---|---|---|---|
| RI-01 | Port and parameter contract | pass | none |
| RI-02 | APB transfer timing, PREADY and PRDATA | pass | none |
| RI-03 | Address decode, PSTRB, PSLVERR and PPROT | pass | F-018 |
| RI-04 | Pad output and output enable | pass | none |
| RI-05 | GPIO_IN readback and SYNC_EN | pass | none |
| RI-06 | OSC event path: synchronizer, filter, crossing to PCLK | issue | PB-01, F-004 |
| RI-07 | Reset domains: OSC-only, PCLK-only, both | issue | F-016 |
| RI-08 | Interrupt modes and RAW_INT W1C priority | issue | F-005 |
| RI-09 | INT_STA, per-pin interrupt, o_gpio_int and o_gpio_wake_int | pass | none |
| RI-10 | Edge counter: enable, edge select, wrap, W1C race | issue | PB-06, F-013 |
| RI-11 | Capture strobe synchronizer, falling edge and DLY pipeline | issue | PB-02, PB-04, F-009, F-011 |
| RI-12 | Pixel FIFO: full, empty, overrun, flush | issue | PB-05, F-014 |
| RI-13 | DMA 4-phase handshake FSM | issue | PB-03, F-010 |
| RI-14 | Register reset values against the specification | issue | F-007 |
| RI-15 | Synchronizer primitives and the sign-off cell | issue | F-006, F-012 |
| RI-16 | Asynchronous CSR mode (PARA_ASYNCHRONOUS = 1) | not-assessable | F-015 |
| RI-17 | Sign-off evidence: verification, lint, CDC, RDC, SDC, synthesis, DFT, documentation | issue | F-001, F-002, F-003, F-008, F-015, F-017, F-019 |

### RI-01 Port and parameter contract

- Scope: spec §5 Parameters (Table 5-1), §7.1 APB Interface, §7.2 GPIO, Interrupt Interface; REQ-GPIO-006.
- RTL: `m_gpio_wrap.sv:19-67` port list; `m_gpio_csr.sv:15-46` parameters and local parameters.
- Behaviour: `vlsit_crosscheck.py` compared the 22 ports of the two specification tables with the 22 ports of `m_gpio_wrap`: 0 missing, 0 extra, 0 direction or width difference (`i_gpio_apb_paddr` 16, `pwdata`/`prdata` 32, `pstrb` 4, `pprot` 3, `i_gpio_pad_in`/`o_gpio_pad_out`/`o_gpio_pad_oe` 8, the rest 1). The wrapper has no parameter, as Table 5-1 states. The CSR has `PARA_ASYNCHRONOUS` default 0 and local parameters ADDR_W 16, DATA_W 32, STRB_W 4; the wrapper never overrides `PARA_ASYNCHRONOUS`, so the synchronous branch elaborates. Table 5-1 still lists `LPARA_SYNC_STAGES = 2`, which the RTL no longer declares (removed by BUG-001); this is part of F-008.
- Expected: one-to-one port and parameter contract (R-020).
- Result: `pass`
- Related: none

### RI-02 APB transfer timing, PREADY and PRDATA

- Scope: spec §6.8 APB Behavior; REQ-GPIO-001, REQ-GPIO-005; AMBA APB4 (IHI 0024C) §3.1, §3.3.
- RTL: `m_gpio_csr.sv:315-332` SETUP decode and address capture, `m_gpio_csr.sv:335-353` write data and strobe capture, `m_gpio_csr.sv:492-523` synchronous capture and PREADY, `m_gpio_csr.sv:1081-1089` read data register.
- Behaviour: in the SETUP cycle T (PSEL = 1, PENABLE = 0) `w_apb_setup` is 1; at edge T+1 the address, the write data and PSTRB are stored and `reg_wr_capture`/`reg_rd_capture` load 1. During the first ACCESS cycle `w_wr_en` or `w_rd_en` is 1, so at edge T+2 the register is written or `reg_rdata` loads the read mux, and `reg_pready` loads 1. PREADY is therefore 0 in the first ACCESS cycle and 1 in the second, for one cycle; the write is visible when PREADY = 1 and PRDATA is valid in the same cycle and held until the next read (it is loaded only on `w_rd_en`). Back-to-back transfers (SETUP in the cycle after PREADY) work because the capture flops are reloaded each SETUP. PREADY is 0 outside a transfer, which APB4 allows.
- Expected: exactly one wait state, registered PRDATA, write visible at PREADY = 1 (§6.8).
- Result: `pass`
- Related: none

### RI-03 Address decode, PSTRB, PSLVERR and PPROT

- Scope: spec §6.8, §8.1, §8.2; REQ-GPIO-002, -003, -004; PROTO-APB-3.2, -3.4.
- RTL: `m_gpio_csr.sv:315-319` error decode, `m_gpio_csr.sv:356-364` PSLVERR flop, `m_gpio_csr.sv:366-385` write enables, `m_gpio_csr.sv:535` lane-masked RW update, `m_gpio_csr.sv:1027-1058` read mux, `m_gpio_wrap.sv:176-177` tie-offs.
- Behaviour: every write enable and the read mux compare the full 16-bit `reg_addr` with the offset, so an address with PADDR[1:0] != 0, an alias above 0x1FF or an unmapped offset matches nothing: the write changes nothing and the read returns 0 (default branch). Each RW field updates only when `|reg_wmask` over its bits is 1, and the new value is merged lane by lane, so PSTRB = 0 changes nothing and GPIO_INT_MODE bits [15:8] need PSTRB[1]. `i_slverr_en` and `i_protect_en` are tied to 0, so `w_apb_slverr` is 0, `reg_slverr` keeps its reset value 0 and PPROT is ignored. Read-only registers have no write enable.
- Expected: §6.8 and §8.1 as written; the absence of an error response and of access control is a documented unsupported feature, recorded as the observation F-018.
- Result: `pass`
- Related: F-018

### RI-04 Pad output and output enable

- Scope: spec §6.4; REQ-GPIO-008.
- RTL: `m_gpio_csr.sv:535-547` GPIO_OE, `m_gpio_csr.sv:556-568` GPIO_OUT, `m_gpio_wrap.sv:137-138` connection to `o_gpio_pad_oe`/`o_gpio_pad_out`, `m_gpio_misc.sv:79-84` readback path.
- Behaviour: both outputs come straight from the register flops (reset 0) with no logic after them; a write changes them at the edge that ends the first ACCESS cycle. The readback flop samples `i_gpio_pad_di` (or its synchronized copy) whatever `o_gpio_pad_oe` is, so a driven pin reads back the pad value. OUT and OE are separate registers, so software must write OUT before OE to avoid a glitch, as §9.1 says. The OE polarity remains a TBD of §6.4 (integration item of F-008).
- Expected: `o_gpio_pad_oe = GPIO_OE`, `o_gpio_pad_out = GPIO_OUT`, readback not gated (§6.4).
- Result: `pass`
- Related: none

### RI-05 GPIO_IN readback and SYNC_EN

- Scope: spec §6.3 readback path, §8.3 GPIO_CTL; REQ-GPIO-009.
- RTL: `m_gpio_misc.sv:71-84`, `m_gpio_csr.sv:583-595` (`reg_gpio_ctl_sync_en` reset `8'hff` at line 588).
- Behaviour: with SYNC_EN[i] = 1 the pad passes the two flops of `u_pad_di_sync` and the `o_gpio_in` flop, three PCLK stages; with SYNC_EN[i] = 0 the `o_gpio_in` flop samples the asynchronous pad directly, one stage, and can go metastable, as the specification warns. SYNC_EN is per pin and affects only `o_gpio_in`; the event path takes `i_gpio_pad_di` separately. After reset SYNC_EN = 0xFF, so the synchronized path is the default. Switching SYNC_EN changes the readback latency by two cycles at once, so one switch can show a stale or a repeated sample; this is not a defect.
- Expected: 3 or 1 PCLK stage, reset 0xFF (§6.3).
- Result: `pass`
- Related: none

### RI-06 OSC event path: synchronizer, filter, crossing to PCLK

- Scope: spec §6.1 Clock (`[TBD: frequency requirement from SoC]`), §6.3 event path; REQ-GPIO-010, REQ-GPIO-011.
- RTL: `m_gpio_misc.sv:89-112` OSC synchronizer, S1 flop and filter, `m_gpio_misc.sv:133-145` crossing of `reg_event_in` to PCLK (E0, E1), `m_gpio_misc.sv:165-178` RUN, E2 and edge detection.
- Behaviour: the pad is synchronized in OSC (S0), delayed once (S1) and `reg_event_in` loads S1 only when S0 == S1. A one-cycle OSC pulse never makes S0 == S1 at the new level, so it is removed; a two-cycle pulse passes. Once `reg_event_in` changes it cannot change back before S0 and S1 agree on the opposite level, so its shortest high or low time is two OSC periods. That level then crosses to PCLK through a plain two-flop synchronizer (E0) and E1/E2, and an edge is the difference E1 vs E2. Nothing in the RTL guarantees that two OSC periods are longer than one PCLK period: when OSC is faster than PCLK (two OSC periods shorter than one PCLK period plus the synchronizer setup and hold window) the PCLK side can miss a pulse completely, and a high-low-high sequence can collapse into no edge. Latency at matched clocks: 4 OSC edges to `reg_event_in`, then 4 PCLK edges to RAW_INT (E0 at 2, E1 at 3, RAW_INT at 4), matching §6.3.
- Expected: every filtered pad change produces exactly one event; the specification states the latency but leaves the OSC/PCLK ratio TBD, so the condition under which events are complete is unstated.
- Result: `issue`
- Related: PB-01, F-004

### RI-07 Reset domains: OSC-only, PCLK-only, both

- Scope: spec §6.2 RESET; REQ-GPIO-020, REQ-GPIO-021, REQ-GPIO-022.
- RTL: `m_gpio_misc.sv:115-128` warm-up and valid flag, `m_gpio_misc.sv:147-173` crossing of the valid flag, RUN and E2 hold.
- Behaviour: OSC reset asserted alone: `reg_event_in` and `reg_event_vld` drop asynchronously together; both cross through two-flop synchronizers of equal depth. If V0 falls one cycle after E0 (metastability skew), E1 still holds the old value in the cycle where E0 has already fallen, and in the next cycle V0 = 0 forces RUN = 0, so no false edge or level is produced; the margin is exactly one PCLK cycle. E2 is frozen while RUN = 0. OSC release: `reg_event_warm` fills in 3 OSC edges; at the 4th edge `reg_event_in` loads the first real stable sample and `reg_event_vld` sets in the same edge; RUN needs V0, V1 and V2, so E1 already holds the new sample when RUN returns, and an edge is reported only if the pad changed during the reset. Both domains reset: E2 resets to 0, so a pad high at release gives the documented rising event. PCLK reset alone (OSC running): the PCLK flops, RAW_INT and the counters reset; V0..V2 refill from the still-set `reg_event_vld`, E2 is 0, so a high pad gives a rising event exactly as in a full reset. The specification describes the OSC-only and the full reset, not the PCLK-only reset (F-016).
- Expected: §6.2: OSC-only reset makes no event; full reset makes a rising event for a high pad.
- Result: `issue`
- Related: F-016

### RI-08 Interrupt modes and RAW_INT W1C priority

- Scope: spec §6.3 (definition of edges and levels from E1/E2), §6.5 (mode table), §8.3 GPIO_RAW_INT, GPIO_INT_INJ; REQ-GPIO-012, -013, -015, -016.
- RTL: `m_gpio_misc.sv:176-190` mode multiplexer, `m_gpio_misc.sv:204-205` hardware write enable and data, `m_gpio_csr.sv:603-656` W1C next-value logic and flops.
- Behaviour: mode 00 selects `RUN & E1 & ~E2`, 01 `RUN & ~E1 & E2`, 10 `RUN & E1`, 11 `RUN & ~E1`. `o_gpio_raw_int_we` = `o_gpio_raw_int_wdata` = event OR INT_INJ, and the CSR next value takes the hardware data first, so a set always beats a W1C in the same cycle; level modes and INJ re-set the bit every cycle while active. Edge events last one cycle. This matches §6.3 exactly. The table of §6.5 gives the sources as `E0 & ~E1`, `~E0 & E1`, `E0` and `~E0`, a description of the pre-2.5 RTL without RUN and E2; it contradicts §6.3 and the RTL (F-005).
- Expected: one consistent definition across the specification; RTL equal to it.
- Result: `issue`
- Related: F-005

### RI-09 INT_STA, per-pin interrupt, o_gpio_int and o_gpio_wake_int

- Scope: spec §6.5; REQ-GPIO-014, REQ-GPIO-017.
- RTL: `m_gpio_misc.sv:210-218`, `m_gpio_int.sv:7-8`, `m_gpio_wrap.sv:409-414`.
- Behaviour: `o_gpio_int_sta` = RAW_INT & INT_EN combinational and read through GPIO_INT_STA; `o_gpio_interrupt` registers the same product, so the output rises one PCLK cycle after RAW_INT is set and falls one cycle after the W1C or the INT_EN clear. `o_gpio_int` and `o_gpio_wake_int` are the same OR of the eight registered bits, glitch-free because each input is a flop. INT_EN does not stop RAW_INT from being set. The wake output is the documented PCLK-domain alias.
- Expected: §6.5 as written.
- Result: `pass`
- Related: none

### RI-10 Edge counter: enable, edge select, wrap, W1C race

- Scope: spec §6.6 Edge Counter, §8.3 GPIO_EDGE_COUNT_i; REQ-GPIO-018, REQ-GPIO-019.
- RTL: `m_gpio_misc.sv:194-197` count pulse, `m_gpio_wrap.sv:204-219` increment `count + 32'd1`, `m_gpio_csr.sv:851-870` next value and flop of counter 0 (counters 1 to 7 identical).
- Behaviour: the count pulse is `CNT_EN & (CNT_FALL ? fall : rise)`, built from the same `w_event_in_sync`/`w_event_fall` as the interrupt, so a counted edge updates the counter at the same PCLK edge that sets RAW_INT, as v2.7 states. The increment is a 32-bit add that wraps from 0xFFFF_FFFF to 0. The CSR next value takes the hardware value (old + 1) whenever the pulse is 1, so a W1C in the same cycle is lost completely; a partial W1C clears only the written bits (write 0x1 to a count of 5 gives 4). Both are what §6.6 states. With an event every few cycles a software clear can be lost and software cannot tell, which makes the documented "write 0xFFFF_FFFF to clear" unreliable under traffic (PB-06, F-013).
- Expected: §6.6 as written; a clear that software can trust.
- Result: `issue`
- Related: PB-06, F-013

### RI-11 Capture strobe synchronizer, falling edge and DLY pipeline

- Scope: spec §6.7 Pixel Capture (capture path, rate), §8.3 GPIO_CAP_CTL.DLY; REQ-GPIO-024, -025, -033.
- RTL: `m_gpio_wrap.sv:417-422` `u_cap_strb_sync`, `m_gpio_wrap.sv:429-435` delayed copy and falling-edge detect, `m_gpio_wrap.sv:438-446` write strobe pipeline and DLY select.
- Behaviour: G sampled at edge t0 reaches the synchronizer output at t0+1; `w_gpio_cap_fall` is 1 for one cycle after t0+1; `reg_gpio_cap_wr_pipe[0]` holds it after t0+2 and, with DLY = 0, the FIFO write happens at t0+3 with `w_gpio_in`, which then holds the pad sampled at t0 by the SYNC_EN path. That is the alignment §6.7 claims. DLY selects `pipe[DLY]`, adding DLY cycles. The pipeline clears while EN = 0. There is no filter on G: any high or low phase that the two-flop synchronizer samples counts as a phase, and a phase shorter than one PCLK period can be missed. If DLY is rewritten while EN = 1 and an event sits in the pipeline, the select moves under the event: increasing DLY writes the same event twice, decreasing it skips the event (PB-02). Narrow G phases and glitches lose or add pixels without any status (PB-04).
- Expected: one FIFO write per falling edge of G; §6.7 states neither a rule for changing DLY nor the minimum G phase width.
- Result: `issue`
- Related: PB-02, PB-04, F-009, F-011

### RI-12 Pixel FIFO: full, empty, overrun, flush

- Scope: spec §6.7 FIFO paragraph, §8.3 GPIO_CAP_STS, GPIO_CAP_DATA; REQ-GPIO-026, -027, -028, -030, -031, -032.
- RTL: `m_gpio_wrap.sv:449-454` flags, push, overrun and read data, `m_gpio_wrap.sv:457-476` storage and pointers, `m_gpio_csr.sv:820-842` OVR flop and CAP_STS read value.
- Behaviour: 3-bit pointers with a wrap bit; empty when equal, full when the low bits are equal and the wrap bits differ, correct for depth 4. A write when full is not pushed and raises `w_gpio_cap_ovr_we`, which sets OVR with hardware priority over a W1C. `w_gpio_cap_full` is the registered state, so with four entries stored a write arriving in the cycle in which the DMA pops is still dropped although a slot frees at the same edge (PB-05); §6.7 ("arrives while the FIFO is full") allows this. EN = 0 resets both pointers (storage keeps stale bytes, never visible because empty reads 0) and forces `w_gpio_cap_wr` low, so a flushed event never sets OVR, as v2.6 states. CAP_DATA is a pure mux: a read has no side effect. Reset: pointers 0, CAP_STS = 0x4.
- Expected: §6.7 and §8.3 as written.
- Result: `issue`
- Related: PB-05, F-014

### RI-13 DMA 4-phase handshake FSM

- Scope: spec §6.7 DMA handshake, request timing (v2.7); REQ-GPIO-029, -030.
- RTL: `m_gpio_wrap.sv:424-426` state encoding, `m_gpio_wrap.sv:453` pop, `m_gpio_wrap.sv:479-503` FSM and request output.
- Behaviour: IDLE (0) goes to REQ (1) when the FIFO is not empty and the acknowledge is low; REQ goes to WAIT_LOW (2) at the edge that samples the acknowledge high, and the same edge pops the head (`pop = state[0] & ack`); WAIT_LOW returns to IDLE at the edge that samples the acknowledge low, and the next edge can raise the request again, so the request is low for exactly one cycle after the acknowledge is seen low (v2.7). The request is state bit 0, a flop. Encoding 3 is unreachable and recovers through the default branch. An acknowledge without a request (IDLE, WAIT_LOW) pops nothing. EN = 0 forces IDLE from any state: when that happens in REQ, the request falls without an acknowledge, which breaks the 4-phase rule from the point of view of a DMA that has already sampled it (PB-03); §6.7 says EN = 0 "flushes the handshake" but not what the DMA must do.
- Expected: §6.7 as written, plus a defined abort contract.
- Result: `issue`
- Related: PB-03, F-010

### RI-14 Register reset values against the specification

- Scope: spec §6.2 ("All registers ... reset to 0"), §8.2 Register Table, §8.3 fields; REQ-GPIO-006, -007, -022.
- RTL: `m_gpio_csr.sv:538-544`, `m_gpio_csr.sv:586-592` (SYNC_EN `8'hff`), `m_gpio_csr.sv:636-656`, `m_gpio_csr.sv:837-842` (CAP_STS read value), `m_gpio_wrap.sv:178-179` (version tie 0x0001/0x0001).
- Behaviour: every flop resets to 0 except `reg_gpio_ctl_sync_en` (0xFF); GPIO_VERSION reads 0x0001_0001; GPIO_CAP_STS reads 0x0000_0004 because EMPTY is computed from equal pointers. All values equal Table 8-2. Section 6.2 still says all registers reset to 0, which is false for GPIO_CTL and for the EMPTY flag (F-007).
- Expected: one consistent statement of reset values.
- Result: `issue`
- Related: F-007

### RI-15 Synchronizer primitives and the sign-off cell

- Scope: spec §11.1 Primitive Modules table; CDC structure.
- RTL: `m_lib_sync_rising_edge_async_reset_n.sv:21-42`, `m_lib_dff_rising_edge_async_reset_n.sv:28-36`, `m_gpio_misc.sv:71`, `m_gpio_misc.sv:89`, `m_gpio_misc.sv:133`, `m_gpio_misc.sv:147`, `m_gpio_wrap.sv:417`.
- Behaviour: each pin instantiates four synchronizers (`u_pad_di_sync`, `u_osc_clk_sync`, `u_event_in_sync`, `u_event_vld_sync`) and the wrapper adds `u_cap_strb_sync`, 33 in total. §11.1 lists three per pin and omits both the valid-flag and the capture-strobe synchronizer (F-006), so dont-touch and CDC constraints written from the specification would miss nine of them. With `GPIO_SIGNOFF` the flop becomes `SC7P5T_DFFRQX4_CSC20L` with pin `RESET` connected to the active-low `i_reset_n`; the pin polarity cannot be checked without the library (F-012). If the pin were active-high, every synchronizer would sit in reset during operation.
- Expected: the specification names every synchronizer; the sign-off cell has an active-low reset pin.
- Result: `issue`
- Related: F-006, F-012

### RI-16 Asynchronous CSR mode (PARA_ASYNCHRONOUS = 1)

- Scope: spec §3 Unsupported Features, §5; REQ-GPIO-023.
- RTL: `m_gpio_csr.sv:388-491` request/acknowledge crossing, `m_gpio_csr.sv:1061-1080` read data crossing.
- Behaviour: the branch uses toggle-free level request/acknowledge pairs crossed with the shipped synchronizer and a bundled-data transfer of address, data and mask held stable by the APB side. The wrapper ties the parameter to 0, so this branch is never elaborated in the product; the specification declares it unsupported. Only a basic access test exists and no CDC analysis was run. The hardware-update inputs of the register bank (`i_hw_we_*` from the PCLK-domain misc blocks) would cross into `i_clk_reg` unsynchronized in this mode, which is one more reason it must stay unsupported.
- Expected: unsupported, tied off.
- Result: `not-assessable`
- Related: F-015

### RI-17 Sign-off evidence: verification, lint, CDC, RDC, SDC, synthesis, DFT, documentation

- Scope: R-022, R-023; spec §10 Verification Notes, §11.2 / SDC chapter, Appendix A.
- RTL: `m_gpio_wrap.sv:19` top of the evidence set; artefacts under `verification/`, `review/`.
- Behaviour: `vlsit_artifact_scan.py` found no lint, RDC or synthesis artefact and no SDC file; the folders `lint/`, `cdc/`, `rdc/`, `sdc/`, `syn/` do not exist. `verification/docs/verification_report_2026-11-25.md` §2 claims c008: 215/215 regression, 22/22 directed, 48/49 mutants killed, an unbounded counter-wrap proof and bounded BMC, citing `verification/sim/runs/c008_base/`, `c008_directed/`, `formal_cnt_wrap_prove_c007/`, `formal_wrap_bmc30_c007/` and `formal_csr_bmc_c007/`; only `formal_csr_cover_c007/` and `formal_wrap_cover_c007/` exist in the repository. The RTL is unchanged since the campaign (last RTL change 2026-11-22, spec v2.7 2026-11-25, report 2026-11-25), so the claims are not stale, but they cannot be reproduced from the repository. Tests and their audit were written by the same AI flow, closure is not met and no engineer has reviewed them. No DFT statement exists. The specification has empty SDC and acronym chapters and several copied fragments.
- Expected: current, reproducible evidence for each sign-off area.
- Result: `issue`
- Related: F-001, F-002, F-003, F-008, F-015, F-017, F-019

## 3. Potential bugs

Each potential bug found by the item analysis: the scenario that triggers it, what
happens, what should happen, the consequence and how to confirm it. No potential bug violates the specification as written; each one is a scenario the specification does not cover.

### PB-01 Event lost when the OSC clock is faster than PCLK

- Location: `m_gpio_misc.sv:107-112` filter register, `m_gpio_misc.sv:133-145` crossing to PCLK
- Trigger: f_osc greater than about 1.5 x f_pclk (for example OSC 100 MHz, PCLK 50 MHz) and a pad pulse of 2 to 3 OSC periods, or a burst of pad toggles each lasting about 2 OSC periods; CNT_EN = 1 or an edge interrupt mode.
- Behaviour: the filter accepts a level after two equal OSC samples, so `reg_event_in` can be high for only 2 OSC periods (20 ns at 100 MHz). The PCLK two-flop synchronizer samples every 20 ns at 50 MHz; a 20 ns pulse can fall between two PCLK edges or inside the setup/hold window of both, so E0 never sees it and neither RAW_INT nor the counter changes. A high-low-high toggle of 2+2 OSC periods can likewise be seen as a constant high.
- Expected: every pulse that passes the filter is counted once (§6.6 "increments by one" per filtered event), or the specification limits the clock ratio and the pulse rate so that this holds.
- Impact: silent undercount of GPIO_EDGE_COUNT_i and missed edge interrupts; the counter is advertised as a measurement feature.
- Severity: `High`
- Confidence: `INFERENCE`
- Confirm: directed simulation with OSC 100 MHz, PCLK 50 MHz and 1000 pulses of 2, 3 and 4 OSC periods, comparing GPIO_EDGE_COUNT_0 with the number of pulses; or a formal cover of a `reg_event_in` pulse with no `w_event_in_sync`.
- Verdict: `fix`
- Fix: specification first: state f_osc <= f_pclk (or the derived minimum: 2 x T_osc >= T_pclk + t_setup + t_hold, with margin) and the resulting maximum event rate in §6.1 and §6.6; RTL only if a faster OSC is a product requirement (then stretch `reg_event_in` or cross a toggle per event instead of the level).
- Why: with the ratio bounded the shortest `reg_event_in` phase spans at least one full PCLK period, so the two-flop synchronizer is guaranteed to capture every phase.

### PB-02 Rewriting GPIO_CAP_CTL.DLY during capture duplicates or drops a pixel

- Location: `m_gpio_wrap.sv:438-446`
- Trigger: GPIO_CAP_CTL.EN = 1, a pixel event is in `reg_gpio_cap_wr_pipe[k]`, and software writes a new DLY in the same cycle window (for example to tune the alignment while the camera streams).
- Behaviour: the write strobe is `pipe[DLY]`. DLY 0 to 2 with the event at pipe[0]: the event writes the FIFO from pipe[0] in cycle c, the new DLY = 2 takes effect at the end of c, and in cycle c+2 the same event reaches pipe[2] and writes again: one pixel stored twice. DLY 2 to 0 with the event at pipe[1]: pipe[0] no longer holds it and pipe[2] is no longer selected: the pixel is never written and OVR stays 0.
- Expected: exactly one FIFO write per falling edge of G (§6.7), or a rule that DLY may change only while EN = 0.
- Impact: a duplicated or missing byte shifts every following pixel of the frame by one position; no status reports it.
- Severity: `Medium`
- Confidence: `FACT`
- Confirm: directed test: EN = 1, one strobe event, a GPIO_CAP_CTL write changing DLY 0 to 2 timed one cycle after the fall detect; check that the FIFO count increases by 2 (bug) instead of 1; and the 2 to 0 case increases by 0.
- Verdict: `fix`
- Fix: add to §6.7 and §8.3 "change DLY only while EN = 0"; optionally in RTL clear `reg_gpio_cap_wr_pipe` when DLY changes, or register DLY only while EN = 0.
- Why: with DLY constant while events are in flight, each event is selected exactly once as it passes stage DLY.

### PB-03 Clearing EN while the request is high withdraws it without an acknowledge

- Location: `m_gpio_wrap.sv:479-503`
- Trigger: `o_gpio_dma_req` = 1 (state REQ) and software writes GPIO_CAP_CTL.EN = 0 (abort, frame error handling, or a driver that disables capture before the DMA has drained the FIFO).
- Behaviour: at the next edge the FSM is forced to IDLE and the request falls without an acknowledge; the FIFO is flushed in the same edge. A DMA that has already accepted the request may still read GPIO_CAP_DATA (now 0) and raise the acknowledge; the acknowledge is ignored in IDLE, so the IP is safe, but the DMA writes a 0 byte to memory and counts one transfer.
- Expected: a 4-phase request, once raised, stays high until acknowledged; §6.7 says only that EN = 0 flushes the handshake. The operation sequence §9.4 waits for EMPTY before EN = 0, which avoids the case in normal flow.
- Impact: one bogus byte and a wrong DMA count on abort; some DMA controllers treat a withdrawn request as a protocol error.
- Severity: `Medium`
- Confidence: `FACT`
- Confirm: directed test: fill one entry, wait for the request, clear EN before the acknowledge, then raise the acknowledge from the DMA model; check `a_dma_4phase` (request falls with ack low) and the byte the DMA model receives.
- Verdict: `fix`
- Fix: specification: add an abort rule ("disable or abort the DMA channel before clearing EN; a request pending at EN = 0 is withdrawn"); optional RTL: let REQ complete (hold the request until the acknowledge, pop nothing) before IDLE.
- Why: either the DMA is stopped before the request disappears, or the request is never withdrawn, so the 4-phase contract holds in both cases.

### PB-04 Narrow phases or glitches of the capture strobe lose or add pixels silently

- Location: `m_gpio_wrap.sv:417-435`
- Trigger: the high or low phase of G is shorter than one PCLK period plus the synchronizer window (for example a camera PCLK close to the GPIO PCLK, or a glitch on G = PCLK OR NOT HREF when HREF and PCLK change together).
- Behaviour: the two-flop synchronizer samples G once per PCLK; a low phase shorter than a PCLK period may never be sampled, so no falling edge is detected and the pixel is not written; a short high glitch inside a low phase produces an extra high sample and therefore an extra falling edge and an extra pixel. Neither case sets OVR or any other flag.
- Expected: §6.7 "Rate" says about 5 PCLK cycles per pixel but gives no minimum high and low time of G; every falling edge should be one pixel.
- Impact: missing or extra bytes shift the image; the failure is invisible to software.
- Severity: `Medium`
- Confidence: `INFERENCE`
- Confirm: directed test sweeping the low phase of G from 0.5 to 2 PCLK periods at random phase, comparing pixels written with strobe edges; plus a test injecting a 0.3-period high glitch inside a low phase.
- Verdict: `fix`
- Fix: specification: state t_high(G) >= 2 T_pclk and t_low(G) >= 2 T_pclk and a board rule that G is glitch-free; optional RTL: count strobe edges in a 16-bit register or add a strobe-error flag when two edges arrive closer than the pipeline allows.
- Why: phases of two PCLK periods are always sampled at least once by the synchronizer, and a documented glitch-free G removes the extra edges.

### PB-05 A pixel is dropped when the FIFO is full even if the DMA pops in the same cycle

- Location: `m_gpio_wrap.sv:449-453`
- Trigger: four entries stored, the DMA acknowledge rises (pop) in the same cycle as a write strobe.
- Behaviour: `w_gpio_cap_push = w_gpio_cap_wr & ~w_gpio_cap_full` uses the current full flag, so the write is dropped and OVR is set, while the pop frees a slot at the same edge.
- Expected: §6.7: "A strobe event that arrives while the FIFO is full is dropped" - the RTL complies; a FIFO that accepts the write when a pop happens in the same cycle would lose one pixel less.
- Impact: effective depth under back-to-back load is 4 minus one cycle of slack; a DMA that answers exactly at the limit sees an overrun one pixel earlier than the FIFO depth suggests.
- Severity: `Low`
- Confidence: `FACT`
- Confirm: directed test: fill 4 entries, align a strobe write with the acknowledge rise, check OVR = 1 and the stored sequence.
- Verdict: `waive`
- Why: the behaviour is the specified one and costs at most one pixel of margin at the overrun boundary; changing it would alter a verified, documented rule.

### PB-06 A software clear of an edge counter is lost when an edge is counted in the same cycle

- Location: `m_gpio_csr.sv:851-853` (counter 0; counters 1 to 7 identical)
- Trigger: CNT_EN[i] = 1, pad events at a high rate, and software writes 0xFFFF_FFFF to GPIO_EDGE_COUNT_i in the cycle in which a count pulse arrives.
- Behaviour: the hardware branch of the next-value mux wins, the counter becomes old + 1 and the clear is discarded; software cannot detect it because no flag records it.
- Expected: §6.6 states exactly this rule (count wins, clear lost); the decision Q-003 of the change record kept it.
- Impact: a measurement that relies on "clear then count for a window" starts from the old value with a small probability per clear; the result is wrong by the full old count.
- Severity: `Low`
- Confidence: `FACT`
- Confirm: `t_cnt_clear_race` in `verification/tests/gen_events.py` already shows old + 1 for the same-cycle class (verification report §3, A-04).
- Verdict: `fix`
- Fix: specification decision: "clear wins and the same-cycle event counts as 1" (next value = clear ? event : (event ? old + 1 : old)), or document that software must stop counting (CNT_EN = 0), clear, then restart.
- Why: either rule makes the result of a clear deterministic: the counter restarts from 0 or 1, never from the old value.

## 4. Findings

Each finding has an assessment, a verdict and, when it can be fixed, the RTL change
and the reason it works.

**Findings register.** One row per finding and per potential bug. The AI fills the first five columns
and writes `Pending` in `Engineer Confirmation`; the engineer replaces it with one of
`Fix RTL`, `Update document`, `Waive`, `Need more info` and fills Engineer, Date (YYYY-MM-DD) and Resolution
(commit, document revision or waiver ID).

| ID | Severity | Title | Evidence | Proposed verdict | Engineer Confirmation | Engineer | Date | Resolution |
|---|---|---|---|---|---|---|---|---|
| F-001 | High | Regression, mutation and formal run evidence cited by the verification report is absent | `verification/docs/verification_report_2026-11-25.md` §2; `verification/sim/runs/` | fix | Pending |  |  |  |
| F-002 | High | No SDC; the SDC chapter of the specification is empty | spec "SDC Constraints" chapter; no `sdc/` folder | fix | Pending |  |  |  |
| F-003 | High | No current lint, CDC, RDC or synthesis evidence | no `lint/`, `cdc/`, `rdc/`, `syn/`; `m_gpio_wrap.sv:19` | fix | Pending |  |  |  |
| F-004 | High | OSC/PCLK frequency relation and maximum event rate unspecified | spec §6.1 TBD; `m_gpio_misc.sv:107-145` | fix | Pending |  |  |  |
| F-005 | Medium | Interrupt mode table of §6.5 contradicts §6.3 and the RTL | spec §6.5 table; `m_gpio_misc.sv:176-190` | fix | Pending |  |  |  |
| F-006 | Medium | Primitive table lists 3 synchronizers per pin; RTL has 4 plus the strobe synchronizer | spec §11.1; `m_gpio_misc.sv:147`, `m_gpio_wrap.sv:417` | fix | Pending |  |  |  |
| F-007 | Medium | §6.2 says all registers reset to 0 | spec §6.2; `m_gpio_csr.sv:588` | fix | Pending |  |  |  |
| F-008 | Medium | Broken cross-references and copied fragments in the specification | spec §2, §5, §6.4, §10, Appendix A/B | fix | Pending |  |  |  |
| F-009 | Medium | No rule for changing DLY during capture | spec §6.7; `m_gpio_wrap.sv:446` | fix | Pending |  |  |  |
| F-010 | Medium | No abort contract when EN is cleared with the request high | spec §6.7; `m_gpio_wrap.sv:482-483` | fix | Pending |  |  |  |
| F-011 | Medium | Minimum high/low time of the capture strobe unspecified | spec §6.7 Rate; `m_gpio_wrap.sv:417-435` | fix | Pending |  |  |  |
| F-012 | Medium | Reset pin polarity of the sign-off flop cell unconfirmed | `m_lib_dff_rising_edge_async_reset_n.sv:28-31` | fix | Pending |  |  |  |
| F-013 | Low | Counter clear can be lost silently (specified behaviour) | spec §6.6; `m_gpio_csr.sv:852` | fix | Pending |  |  |  |
| F-014 | Low | Write to a full FIFO dropped despite a same-cycle pop (specified behaviour) | spec §6.7; `m_gpio_wrap.sv:451` | waive | Pending |  |  |  |
| F-015 | Medium | Verification independence and closure not established | `verification/docs/verification_report_2026-11-25.md` §4; `review/GPIO_testcase_audit_2026-11-24.md` §1 | fix | Pending |  |  |  |
| F-016 | Low | PCLK-only reset behaviour not specified | spec §6.2; `m_gpio_misc.sv:168-173` | fix | Pending |  |  |  |
| F-017 | Medium | No DFT statement; asynchronous resets and synchronizers have no test-mode control | spec (no DFT section); `m_gpio_misc.sv:96-128` | fix | Pending |  |  |  |
| F-018 | Low | No error response, access control or atomic set/clear (documented as unsupported) | spec §3; `m_gpio_wrap.sv:176-177` | waive | Pending |  |  |  |
| F-019 | Low | No current area figure; last proxy predates the capture and bug-fix changes | `review/GPIO_spec_and_RTL_review_2026-11-21.md` §1 | waive | Pending |  |  |  |
| PB-01 | High | Event lost when OSC is faster than PCLK | `m_gpio_misc.sv:107-145` | fix | Pending |  |  |  |
| PB-02 | Medium | DLY rewrite during capture duplicates or drops a pixel | `m_gpio_wrap.sv:438-446` | fix | Pending |  |  |  |
| PB-03 | Medium | EN clear withdraws the request without an acknowledge | `m_gpio_wrap.sv:479-503` | fix | Pending |  |  |  |
| PB-04 | Medium | Narrow strobe phases or glitches lose or add pixels | `m_gpio_wrap.sv:417-435` | fix | Pending |  |  |  |
| PB-05 | Low | Full FIFO drops a write despite a same-cycle pop | `m_gpio_wrap.sv:449-453` | waive | Pending |  |  |  |
| PB-06 | Low | Counter clear lost on a same-cycle count | `m_gpio_csr.sv:851-853` | fix | Pending |  |  |  |

### F-001 Regression, mutation and formal run evidence cited by the verification report is absent

- Severity: `High`
- Evidence: `verification/docs/verification_report_2026-11-25.md` §2 cites `verification/sim/runs/c008_base/results.json`, `c008_directed/results.json`, `c008_mut_mutation_report.json`, `formal_cnt_wrap_prove_c007/`, `formal_wrap_bmc30_c007/`, `formal_csr_bmc_c007/`; the folder holds only `formal_csr_cover_c007/` and `formal_wrap_cover_c007/`.
- Assessment: FACT. The pass claims (215/215, 22/22, 48/49, unbounded wrap proof) cannot be checked or reproduced from the repository; an unreadable log is evidence of nothing (R-022). The test sources exist (`verification/tests/`, `verification/env/`), so the campaign can be rerun.
- Verdict: `fix`
- Fix: rerun `campaign.sh`, `run_directed.py` and the formal scripts on the current RTL and commit the result files (or a sealed archive with hashes) under `verification/sim/runs/`.
- Why: a committed, dated result tied to the RTL hash turns the report claims into checkable evidence.

### F-002 No SDC; the SDC chapter of the specification is empty

- Severity: `High`
- Evidence: specification chapter "SDC Constraints" has no content; no `*.sdc` in the IP; §11.1 only says "constrain it like i_gpio_pad_in".
- Assessment: FACT. The IP has two asynchronous clocks, 33 synchronizers, an asynchronous pad bus and an asynchronous strobe; without clock definitions, clock groups, input delays and max-delay or false-path exceptions on the synchronizer inputs, timing sign-off and CDC sign-off cannot start.
- Verdict: `fix`
- Fix: write `sdc/m_gpio_wrap.sdc`: `create_clock` for i_gpio_pclk and i_gpio_osc_clk, `set_clock_groups -asynchronous`, `set_input_delay`/`set_output_delay` for APB and DMA ports relative to PCLK, `set_false_path` or `set_max_delay -datapath_only` to the first flop of each synchronizer and of the asynchronous pad and strobe inputs, and fill the specification chapter from it.
- Why: the constraints define what timing must close and which paths are intentionally asynchronous.

### F-003 No current lint, CDC, RDC or synthesis evidence

- Severity: `High`
- Evidence: `vlsit_artifact_scan.py`: MISSING lint, rdc, synthesis; no `cdc/` report; last tool runs are the 2026-11-21 Verilator and Yosys runs of the previous review, made on the RTL before the capture and bug-fix changes.
- Assessment: FACT. The RTL changed by 23.6 % after those runs; no lint, CDC, RDC or synthesis result exists for the current code.
- Verdict: `fix`
- Fix: run Verilator `--lint-only -Wall` and a second linter, a CDC and RDC tool with the SDC of F-002, and synthesis with the target library (`GPIO_SIGNOFF` defined); store the logs in `lint/`, `cdc/`, `rdc/`, `syn/`.
- Why: these runs are the only evidence of synthesizability, crossing safety and timing feasibility.

### F-004 OSC/PCLK frequency relation and maximum event rate unspecified

- Severity: `High`
- Evidence: spec §6.1 "[TBD: frequency requirement from SoC]"; `m_gpio_misc.sv:107-145`; potential bug PB-01.
- Assessment: INFERENCE (mechanism read from the code, not simulated). If the SoC clocks OSC faster than PCLK, filtered pulses of two OSC periods can be missed by the PCLK synchronizer and counts are lost silently.
- Verdict: `fix`
- Fix: replace the TBD with a bound (f_osc <= f_pclk, or the derived minimum pulse width) and a maximum counted event rate per pin; add a test at the bound.
- Why: the bound guarantees that every filtered phase lasts at least one PCLK period.

### F-005 Interrupt mode table of §6.5 contradicts §6.3 and the RTL

- Severity: `Medium`
- Evidence: spec §6.5 table: `E0 & ~E1`, `~E0 & E1`, `E0`, `~E0`; spec §6.3: `RUN & E1 & ~E2`, `RUN & ~E1 & E2`, `RUN & E1`, `RUN & ~E1`; `m_gpio_misc.sv:176-190` implements §6.3.
- Assessment: FACT. The table describes the RTL before BUG-002; a verification engineer or a model built from the table gets the wrong latency and misses the RUN gating.
- Verdict: `fix`
- Fix: update the §6.5 table to the §6.3 expressions (document change only).
- Why: one definition removes the ambiguity.

### F-006 Primitive table lists 3 synchronizers per pin; RTL has 4 plus the strobe synchronizer

- Severity: `Medium`
- Evidence: spec §11.1 "three instances per pin (u_pad_di_sync, u_osc_clk_sync, u_event_in_sync)"; RTL `m_gpio_misc.sv:147` `u_event_vld_sync`, `m_gpio_wrap.sv:417` `u_cap_strb_sync`.
- Assessment: FACT. Dont-touch, placement and CDC waiver lists written from the specification miss 9 of the 33 synchronizers.
- Verdict: `fix`
- Fix: list all four per-pin instances and `u_cap_strb_sync` in §11.1.
- Why: the integration and CDC flows use this list.

### F-007 §6.2 says all registers reset to 0

- Severity: `Medium`
- Evidence: spec §6.2 "All registers ... reset to 0"; `m_gpio_csr.sv:588` `reg_gpio_ctl_sync_en <= 8'hff`; Table 8-2 GPIO_CTL 0x0000_00FF, GPIO_CAP_STS 0x0000_0004.
- Assessment: FACT. Internal contradiction of the specification; the RTL follows Table 8-2.
- Verdict: `fix`
- Fix: "All flops reset to 0 except GPIO_CTL.SYNC_EN (0xFF); GPIO_CAP_STS.EMPTY reads 1 after reset."
- Why: aligns §6.2 with Table 8-2 and the RTL.

### F-008 Broken cross-references and copied fragments in the specification

- Severity: `Medium`
- Evidence: §2 "PREADY wait-state handshake (see 6.7)" points to Pixel Capture, the APB section is 6.8; §3 "see 11.1" for the asynchronous CSR, 11.1 is the primitive table; the table of contents lists only §6.1 to §6.5; list of figures "Figure 111. Max Delay Constraint of JTAG-to-AXI Bridge"; Table 5-1 lists `LPARA_SYNC_STAGES`, removed from the RTL; §10 cites `verification/dma_gpio_to_mem` and `verification/bugfix`, now `verification/tests/directed/`; Appendix A empty; Appendix B holds a secure-boot review of another document; "Table 7-2. GPIO, Interrup Interface"; §6.4 OE polarity still TBD.
- Assessment: FACT. None changes the hardware, but each misleads a reader and the TBD blocks the pad-wrapper integration.
- Verdict: `fix`
- Fix: correct the references, remove the copied fragments, refresh the fields of the DOCX, fill Appendix A and close the OE-polarity TBD with the pad-wrapper owner.
- Why: a specification used for integration must be self-consistent.

### F-009 No rule for changing DLY during capture

- Severity: `Medium`
- Evidence: spec §6.7, §8.3 GPIO_CAP_CTL.DLY; `m_gpio_wrap.sv:446`; PB-02.
- Assessment: FACT. A DLY write with EN = 1 duplicates or drops the event in flight.
- Verdict: `fix`
- Fix: specification rule "write DLY only while EN = 0"; optional RTL guard:

```systemverilog
else if (!w_gpio_cap_ctl_en || w_gpio_cap_dly_chg)   // w_gpio_cap_dly_chg: DLY differs from its registered copy
  reg_gpio_cap_wr_pipe <= 4'b0000;
```

- Why: a constant DLY selects each in-flight event exactly once.

### F-010 No abort contract when EN is cleared with the request high

- Severity: `Medium`
- Evidence: spec §6.7, §9.4; `m_gpio_wrap.sv:482-483`; PB-03.
- Assessment: FACT. The request can fall without an acknowledge; the DMA side behaviour is undefined.
- Verdict: `fix`
- Fix: specification: "abort the DMA channel before clearing EN; a request pending at EN = 0 is withdrawn and its entry discarded".
- Why: the DMA is stopped before the request disappears, so no bogus transfer completes.

### F-011 Minimum high/low time of the capture strobe unspecified

- Severity: `Medium`
- Evidence: spec §6.7 Rate "[TBD: pixel clock, PCLK frequency ...]"; `m_gpio_wrap.sv:417-435`; PB-04.
- Assessment: INFERENCE. G phases shorter than one PCLK period, or glitches, lose or add pixels without a flag.
- Verdict: `fix`
- Fix: state t_high, t_low >= 2 T_pclk and a glitch-free G as integration requirements; consider a strobe-edge counter for diagnosis.
- Why: phases of two PCLK periods are always sampled.

### F-012 Reset pin polarity of the sign-off flop cell unconfirmed

- Severity: `Medium`
- Evidence: `m_lib_dff_rising_edge_async_reset_n.sv:28-31`: `SC7P5T_DFFRQX4_CSC20L` pin `.RESET(i_reset_n)`; open since review item G2 of 2026-11-21.
- Assessment: INFERENCE. The pin name suggests active-high; the net is active-low. If the cell resets on RESET = 1, every synchronizer is held in reset in mission mode and the IP produces no event, no readback and no capture. The library was not available.
- Verdict: `fix`
- Fix: read the Liberty or datasheet of the cell; if RESET is active-high, connect `.RESET(~i_reset_n)` or choose the active-low variant.
- Why: the cell must reset when the RTL reset is asserted (low), as the behavioural branch does.

### F-013 Counter clear can be lost silently (specified behaviour)

- Severity: `Low`
- Evidence: spec §6.6; `m_gpio_csr.sv:852`; PB-06.
- Assessment: FACT. Compliant, but makes a clear unreliable under traffic.
- Verdict: `fix`
- Fix: owner decision between "clear wins, event counts 1" and documenting the stop-clear-restart sequence in §9.3.
- Why: either way the result of a clear becomes deterministic.

### F-014 Write to a full FIFO dropped despite a same-cycle pop (specified behaviour)

- Severity: `Low`
- Evidence: spec §6.7; `m_gpio_wrap.sv:451`; PB-05.
- Assessment: FACT. Compliant; one pixel less margin at the overrun boundary.
- Verdict: `waive`
- Why: documented and verified rule; changing it buys one cycle of slack only.

### F-015 Verification independence and closure not established

- Severity: `Medium`
- Evidence: `verification/docs/verification_report_2026-11-25.md` §4 ("Closure is not met", oracle reads internal nets, no code coverage tool); `review/GPIO_testcase_audit_2026-11-24.md` §1 (author audits own work); REQ-GPIO-023 asynchronous mode basic test only.
- Assessment: FACT. The test set is strong on paper (mutation 48/49 claimed) but written and audited by the same AI flow, without engineer review, code coverage or a closure approver.
- Verdict: `fix`
- Fix: engineer review of the vplan and the oracle; code coverage with a commercial or Verilator coverage run; named closure approver.
- Why: independent review and measured coverage are the missing closure inputs.

### F-016 PCLK-only reset behaviour not specified

- Severity: `Low`
- Evidence: spec §6.2; `m_gpio_misc.sv:168-173`.
- Assessment: FACT. A PCLK-only reset with a high pad gives a rising event (same as a full reset); the specification is silent.
- Verdict: `fix`
- Fix: add one sentence to §6.2.
- Why: software that resets only the bus domain knows to repeat the clear step of §9.1.

### F-017 No DFT statement; asynchronous resets and synchronizers have no test-mode control

- Severity: `Medium`
- Evidence: no DFT chapter in the specification; asynchronous resets drive flops directly (`m_gpio_misc.sv:96-128`, `m_gpio_wrap.sv:429-503`); `000_Common` provides `m_vlsit_rst_sync_scan` and `m_vlsit_icg` (commit 4c5705f) but the IP does not use them.
- Assessment: INFERENCE. Scan insertion needs the reset inputs controllable in test mode and the OSC domain clocked by a test clock; nothing states how.
- Verdict: `fix`
- Fix: add a DFT section (scan mode, reset bypass at SoC level or a scan-aware reset synchronizer, OSC test clock) and check it with the DFT tool.
- Why: a stated DFT contract lets the SoC team insert scan without editing the IP.

### F-018 No error response, access control or atomic set/clear (documented as unsupported)

- Severity: `Low`
- Evidence: spec §3; `m_gpio_wrap.sv:176-177`.
- Assessment: FACT. Accepted product decisions; listed for software and market awareness.
- Verdict: `waive`
- Why: explicitly unsupported in the specification.

### F-019 No current area figure; last proxy predates the capture and bug-fix changes

- Severity: `Low`
- Evidence: `review/GPIO_spec_and_RTL_review_2026-11-21.md` §1 (Yosys generic, 511 flops, before the changes).
- Assessment: FACT. Proxy only: about 511 + 72 (BUG-002) + about 50 (capture) flops, INFERENCE; the 256 counter flops dominate.
- Verdict: `waive`
- Why: area is covered by the synthesis run of F-003; no separate action.

## 5. Actions

| Action | Owner | Blocks sign-off |
|---|---|---|
| Rerun and commit the regression, directed, mutation and formal results (F-001) | verification | yes |
| Write the SDC and fill the specification chapter (F-002) | SDC/timing | yes |
| Run lint, CDC, RDC and synthesis on the current RTL (F-003) | verification / synthesis environment | yes |
| Confirm the reset polarity of `SC7P5T_DFFRQX4_CSC20L` (F-012) | synthesis environment | yes |
| Bound the OSC/PCLK ratio, event rate and strobe phase width in the specification (F-004, F-011) | specification / SoC | yes |
| Add the DLY and EN-abort rules (F-009, F-010) | specification | no |
| Fix the specification text (F-005, F-006, F-007, F-008, F-016) | specification | no |
| Decide the counter clear rule (F-013) | design owner | no |
| DFT section and check (F-017) | DFT / SoC | yes |
| Engineer review, coverage and closure (F-015) | verification | yes |

## 6. Limits

- Gate (`vlsit_review_gate.py metrics`): `RESULT: PASS, 19 finding(s)`; Critical 0, waivers 3/10 (F-014, F-018, F-019), 25 register rows `Pending` until the engineer decides. Audit sample (R-028): F-009 tp, F-003 tp; false-positive rate 0/2, false-negative rate not measurable. All findings traced in depth; the largest root-cause group has 5 members, so nothing was aggregated (R-029). Details: `review/reference/impl_review_2026-12-22/run_report.md`.
- No tool was run on the RTL in this review: the additional tests of the plan in `review/reference/impl_review_2026-12-22/run_report.md` wait for approval (R-024). Every potential bug is from reading the code; PB-01 and PB-04 are INFERENCE.
- The specification DOCX was read through a stdlib conversion; figures (block diagram) were extracted but not inspected for wiring detail.
- The asynchronous CSR mode was not analysed in depth (unsupported, tied off).
- The library of `SC7P5T_DFFRQX4_CSC20L` was not available.
- Market comparison: no new web search; see the companion report §19.
