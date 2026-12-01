# LEGACY/LEGACY GPIO IP: consolidated change and review record

Date of this record: 2026-11-22. One file that merges, in time order, everything that is recorded in the folders `review/`, `change_dma/`, `change_bugfix/` and `change_fix_f001_f003/`, and points to the verification work in `sim/` and `verification/`. It is a synthesis: where a detail matters, the source file named in each section holds the full text, logs and numbers. Nothing was deleted or moved when this record was written; the source folders stay as the evidence behind it.

> **Layout update 2026-11-23.** The IP folder was reorganized (`../REORGANIZATION_REPORT.md`): the verification workspace is now `verification/`, the review testbench `review/reference/tb/`, the specification `spec/` (only the latest version, v2.6, is kept), the delivered zip `archive/source_packages/GPIO.zip`. The folders `change_dma/`, `change_bugfix/` and `change_fix_f001_f003/` are no longer on disk: their snapshots, logs, register JSON files, CSR workbooks (`GPIO_CSR_*.xlsx`), the RTL IP report and `SoC_DMA_mux_proposal.md` are not available any more, and the references to them below are historical. This record keeps their content. The register description used by the verification remains as `verification/env/regs_description.json` (byte-identical to the former `change_dma/regs_bugfix.json`).

## 1. Sources merged

| Folder or file | Content | Role in this record |
|---|---|---|
| `review/GPIO_spec_and_RTL_review_2026-11-21.md` (+ `review/reference/tb/`) | Review of spec v2.4 and the delivered RTL (`GPIO.zip`), with a scratch simulation | Section 3 |
| `change_dma/rtl_ip_report.md` | RTL IP report: analysis, plan version 3, DMA step (section 9.1 to 9.4), bug-fix step (9.5) | Sections 4 and 5 |
| `change_dma/` (other files) | `snapshot/` (original RTL), `baseline_regs.json`, `regs.json`, `regs_bugfix.json`, `GPIO_CSR_baseline.xlsx`, `GPIO_CSR_dma_step.xlsx`, `GPIO_CSR_modified.xlsx`, `scan.json`, `mermaid/`, `logs/`, `SoC_DMA_mux_proposal.md` | Sections 4 to 7 |
| `change_bugfix/` | `snapshot/` (RTL after the DMA step), `logs/` (lint, slang, test matrices) | Section 5 |
| `change_fix_f001_f003/` | `report.md`, `snapshot/` (RTL before the request fix), `logs/` (lint before/after) | Section 8 |
| `verification/reports/` | Verification plan, findings F-001 to F-003, verification report, independent review `review/GPIO_independent_verification_review_2026-11-22.md`, closure attempt `verification/closure/` | Sections 7 and 8 |
| `verification/tests/directed/dma_gpio_to_mem/`, `verification/tests/directed/bugfix/` | Self-contained testbenches of the DMA step (13 tests) and the bug-fix step (9 tests) | Sections 4 and 5 |

## 2. Timeline

| Date | Step | Result |
|---|---|---|
| 2026-11-21 | Review of the delivered package (spec v2.4 PDF and `GPIO.zip`) | Findings G1 to G4, V1, V2, D1 to D10 (section 3); no file changed |
| 2026-11-21 | DMA pixel capture added in place (plan version 3, approved with D-1, D-2, D-3) | RTL +165 -1 lines (14.66 %), 3 new registers, 3 new ports (section 4) |
| 2026-11-21 | "Fix all bugs": BUG-001 to BUG-004 | RTL +68 -35 lines in the corrective step (section 5) |
| 2026-11-21 | Three Verilator warnings masked with pragmas | Lint difference empty (section 5.4) |
| 2026-11-21 | Spec v2.5, SoC proposal, skill rule changes | Section 6 |
| 2026-11-21 | Verification of the whole IP (plan G0, environment, formal, mutation) | Findings F-001 to F-003 (section 7) |
| 2026-11-22 | Fix of F-001/F-002 in RTL; F-003 closed as an oracle error; independent review; closure attempt; follow-up tests | Sections 7 and 8 |

## 3. Review of the delivered package (2026-11-21)

Scope: spec v2.4 (23 pages) and the six RTL files; Verilator `-Wall`, a rule check, Yosys generic synthesis (511 flops, 3311 generic cells, no latch), and a scratch Icarus testbench with the asynchronous CSR branch pointed at a stub. Not done: CDC/RDC tools, timing, formal, gate level, the DOCX. The spec and RTL agreed on everything the sampled stimuli exercised (APB timing, strobes, W1C, level-interrupt rule, injection order, filter, latency).

### 3.1 Findings and what became of each

| ID | Severity | Finding | Later status |
|---|---|---|---|
| G1 | High | CSR instantiates the synchronizer with parameter `PARA_LEVELS` and ports `i_clk_dst, i_rst_n_dst, i_d, o_q`; the shipped cell has none of them. Verilator: 20 errors even in synchronous mode | **Fixed** (BUG-001, section 5) |
| G2 | High | Names differ between spec and RTL (`m_legacy_*` / `LEGACY_SIGNOFF` against `m_legacy_*` / `LEGACY_SIGNOFF`); polarity of the `RESET` pin of the signoff flop cell unconfirmed | **Open**, not part of any step; the names were kept |
| G3 | Medium | Three version numbers and several dates (document V2.4, wrapper header 2.0, `GPIO_VERSION` 0x0001_0000) | **Partly**: `GPIO_VERSION` minor is now 1 (0x0001_0001) and the wrapper header row is 2.1; dates and naming not reconciled |
| G4 | Medium | Spec unfinished (copied text, broken bookmarks, section 10 template text, empty SDC and acronym sections, clock ratio and `o_gpio_pad_oe` polarity TBD, no maximum event rate) | **Open** (v2.5 adds the new function; the unfinished parts were not completed). Later review item S-1: the v2.5 text still says 0x03C to 0x0FC is unmapped although 0x03C, 0x040, 0x044 are now mapped |
| V1 | Medium to high | A reset of the OSC domain alone creates a false rising and a false falling count | **Fixed** (BUG-002, section 5) |
| V2 | Low | Counter clear in the same cycle as a count event: the count wins and the clear is lost (spec 6.6); not reproduced in simulation then | **Kept as specified** (section 7.2, F-003): the RTL matches the spec |
| D1 | | `GPIO_CTL.SYNC_EN` resets to 0 (single-flop sampling of the pad by default) | **Fixed** (BUG-003, reset 0xFF) |
| D2 | | `o_gpio_wake_int` is the same OR as `o_gpio_int`, PCLK domain, not wake-capable | **Documented** as an alias in spec v2.5 (BUG-004), no RTL change |
| D3 to D10 | | Event rate limits undefined; no set/clear/toggle registers; no PSLVERR or access control; counters dominate the area; fixed width, W1C counters; INT_MODE reset default needs a clear step; pad control outside the IP; about 110 rule-check findings against the VLSIT rules | **Open**, design weaknesses, not worked on. The user asked to keep the original coding style |
| T1 to T9 | | Spec statements confirmed by simulation (one wait state, strobes, reset-high pad event, filter, level mode priority, latency 4 OSC + 3 PCLK + 1, INJ order, SYNC_EN stages) | Confirmed; later the event latency grew by one cycle (BUG-002) |

Section 7 of the review proposed DMA mechanisms for the GPIO output (mask-guarded DMA write, set/clear/toggle aliases, pin event to a DMA request, event fabric). The change that was actually made is a different function: DMA pixel capture from the pins into memory (section 4). The review items D4 and the mask-guarded write were not implemented; patent notes of the review (US 8,943,238 and US 10,515,036, claims not read) stay open for any reuse of the DMA-mask idea.

## 4. Change step 1: DMA pixel capture (plan version 3)

**Requirement (2026-11-21).** Keep every existing feature; add DMA for the data flow Camera DVP, GPIO, FU3, OFDM, AD936, RF. The camera register `COM10[5]` = 1 gives `PCLK` only while `HREF` is active; a board gate forms `G` = `PCLK` OR NOT `HREF`; each falling edge of `G` is a pixel event and the eight data pins D7..D0 carry the pixel; capture and DMA read must be independent (small FIFO); the IP itself generates a 4-phase request/acknowledge; byte per pixel; one GPIO-to-memory channel is enough.

**Names (user decision).** `i_gpio_cap_strb` for `G` (a data-sampled strobe, not a clock, no `_n`); registers `gpio_cap_ctl`, `gpio_cap_sts`, `gpio_cap_data`; DMA ports `o_gpio_dma_req`, `i_gpio_dma_ack`. Only the GPIO specification may be edited; original coding style kept in each file.

**Strategy.** F was chosen out of three (F: trigger port + 4x8 FIFO + request while not empty + pop on acknowledge; A: no FIFO, DMA reads the live `GPIO_IN`; P: pack four pixels per 32-bit entry). F: about 15 % change, no new module; A about 9 % but no jitter tolerance; P about 19 % and needs a 32-bit DMA transfer. The ninth input (G) is a dedicated port, because the 8 pins carry the data.

**Decisions at the gate (2026-11-21, "APPROVE plan version 3").** D-1 FIFO depth 4 bytes; D-2 the entry is removed when the acknowledge rises (a register read has no side effect); D-3 programmable strobe delay `dly` (0 to 3 PCLK cycles) included. Assumptions ASM-1 to ASM-5 accepted (G on its own port; acknowledge synchronous to PCLK; DMA reads `gpio_cap_data` at 0x044 and the acknowledge means transfer complete, `SYNC_EN` = 1 for the data pins; sustained DMA rate at least the pixel rate; software starts and stops capture, disabling flushes the FIFO). The numeric inputs (pixel clock, PCLK, DMA latency, longest stall, line and frame size) were not supplied, so ASM-4 stays an acceptance condition at system level and is not claimed as verified.

### 4.1 Design as implemented (all in `m_legacy_gpio_wrap.sv`, registers in `m_legacy_gpio_csr.sv`)

* `G` goes through an instance of the existing 2-flop synchronizer on PCLK (`u_cap_strb_sync`); a delayed copy gives the falling-edge strobe. The write strobe passes a pipeline of four stages cleared while `en` = 0; the stage selected by `dly` writes the FIFO, so the byte is `w_gpio_in[7:0]`, the pin sample taken at the same clock edge as the sample of `G` (hence `SYNC_EN` = 1 for the data pins).
* FIFO: 4 entries of 8 bits, pointers with a wrap bit, write dropped when full and `ovr` set (sticky, W1C, hardware set wins), flushed when `en` = 0.
* Handshake: three states IDLE, REQ, WAIT_LOW; `o_gpio_dma_req` is a flop output (state bit 0); pop = state bit 0 AND acknowledge; request while the FIFO is not empty. (Step 8 later added the "acknowledge low" condition on the IDLE to REQ transition.)
* Not touched: `m_legacy_gpio_misc.sv` (in this step), `m_legacy_gpio_int.sv`, both library cells, every existing register and field, the interrupt and counter behaviour.

### 4.2 Interface and register delta

| Item | Definition |
|---|---|
| New ports | `i_gpio_cap_strb` (input, async to PCLK), `i_gpio_dma_ack` (input, PCLK domain), `o_gpio_dma_req` (output) |
| `GPIO_CAP_CTL` 0x03C | `en` [0] rw reset 0; `dly` [3:2] rw reset 0; other bits reserved |
| `GPIO_CAP_STS` 0x040 | `req` [0] ro; `ovr` [1] w1c; `empty` [2] ro (reset 1); `full` [3] ro |
| `GPIO_CAP_DATA` 0x044 | `data` [7:0] ro, head of the FIFO, 0 when empty, no side effect on read |
| `GPIO_VERSION` | minor 0 to 1 (tied in the wrapper), reads 0x0001_0001 |
| Software sequence | unchanged with the function off; added steps: set `SYNC_EN`, program the DMA channel (source base+0x044, fixed address, 8 bit per request, destination RAM buffer with increment, count = pixels), set `dly`, set `en`; at the end wait for `empty` = 1, clear `en`, read and clear `ovr` |

### 4.3 Metrics and checks

| Item | Value |
|---|---|
| Change size | +165 -1 lines of 1132 baseline code lines = 14.66 % (budget 18 %); `m_legacy_gpio_wrap.sv` +98 -1, `m_legacy_gpio_csr.sv` +67 |
| Lint (Verilator, slang, Icarus) | no new diagnostic against the baseline (43/43, 5/5, 0/0) |
| Tests | 13 self-contained testbenches in `verification/tests/directed/dma_gpio_to_mem/`: 3 basic (pass on baseline and modified), 10 feature tests (compile error on the baseline, pass on the modified): version minor, default idle, 4-phase at ACK_LAT 1/3/6, 16-pixel stream (FF D8 FF E0 ...), FIFO decoupling (stall of 3 pixel periods), overrun, abort on enable clear, `dly` against data lag 0 to 3, register access, pop on acknowledge |
| Extra evidence | eight deliberate faults applied to copies of the RTL (delay ignored, overwrite when full, pop after the acknowledge falls, combinational request, rising instead of falling edge, no flush, overrun never set, data from the pad instead of the synchronized readback); each made at least one test fail |
| CSR workbook | `GPIO_CSR_dma_step.xlsx` (23 registers), delta against the baseline: 3 added, 19 unchanged, version minor 0 to 1 |

## 5. Change step 2: corrective items BUG-001 to BUG-004

The four defects of the review stayed PENDING in step 1. On 2026-11-21 the user said "fix all bugs" and chose: BUG-002 event-valid hold, BUG-003 reset value 0xFF, BUG-004 define the output as an alias (text only). Baseline of this step: `change_bugfix/snapshot` (the RTL after step 1).

### 5.1 Fixes

| Item | File | Change |
|---|---|---|
| BUG-001 | `m_legacy_gpio_csr.sv` | the four synchronizer instances of the asynchronous branch use the ports of the shipped cell (`.i_clk`, `.i_async_reset_n`, `.i_async`, `.o_sync`), parameter dropped; unused `LPARA_SYNC_STAGES` removed |
| BUG-002 | `m_legacy_gpio_misc.sv` | OSC domain: warm-up shift register (3 cycles) and valid flag `reg_event_vld`; bus domain: synchronizer and two flops of the valid flag, `w_event_run` = all three valid bits, a third event flop `reg_event_in_sync2` that holds its value while the event path is not valid; edges and levels from E1/E2 gated by `w_event_run`; header row 2.1 |
| BUG-003 | `m_legacy_gpio_csr.sv` | `reg_gpio_ctl_sync_en` resets to `8'hff` |
| BUG-004 | none | spec v2.5 defines `o_gpio_wake_int` as an alias of `o_gpio_int` in the PCLK domain, not usable while PCLK is gated |

### 5.2 Effects software and integration must know

1. An OSC-only reset with a steady pad no longer gives an event or a count; a reset of both domains still gives the documented rising event for a pad that is high.
2. Event, interrupt and counter latency grows by one PCLK cycle (4 OSC plus 4 PCLK cycles).
3. `GPIO_CTL` resets to 0xFF: `GPIO_IN` is synchronized by default (3 PCLK stages).
4. The asynchronous CSR mode now elaborates with the shipped synchronizer; the wrapper still ties it to 0 and there is no CDC review.
5. Cost of BUG-002: nine flops per pin (72 in the IP).

### 5.3 Metrics and checks

| Item | Corrective step | Whole task against the original RTL (steps 1 and 2) |
|---|---|---|
| Baseline code lines | 1296 | 1132 |
| Added / deleted | 68 / 35 | 232 / 35 |
| Change percentage | 7.95 % | 23.59 % (above the 18 % budget of step 1; each step has its own figure) |
| Files | `m_legacy_gpio_csr.sv` +21 -30, `m_legacy_gpio_misc.sv` +45 -4, `m_legacy_gpio_wrap.sv` +2 -1 | `m_legacy_gpio_wrap.sv` +99 -1, `m_legacy_gpio_csr.sv` +88 -30, `m_legacy_gpio_misc.sv` +45 -4 |

Tests (`verification/tests/directed/bugfix/`): 9 tests, 0 expectations not met; the five basic tests pass before and after; `feature_osc_reset_no_false_event`, `feature_osc_reset_level_mode`, `feature_sync_en_default` and `feature_async_csr` fail before and pass after. The 13 DMA tests were rerun against the final RTL and pass (`basic_reset_regs` no longer checks the `GPIO_CTL` reset value). A first version of the valid flag was set too early; the test caught it and the warm-up stage was added. Lint: Verilator baseline 43 diagnostics with 21 errors, modified 4 with 0 errors (new 0); slang 5/5.

Remaining risks of this step: the valid hold assumes each synchronizer resolves within one PCLK cycle; a real edge during an OSC-only reset is expected to be reported afterwards but is not tested by the step tests; the asynchronous CSR mode has a basic access test only; software relying on the direct sample or the old latency sees the changes above.

### 5.4 Lint pragmas

After the errors were fixed Verilator finished and showed three unused-signal warnings never reached before: `w_gpio_cap_ovr`, `i_apb_pprot` bits 0 and 2, `w_rd_ack_fall`. On request they were masked with `verilator lint_off/lint_on UNUSEDSIGNAL` around the declarations (five lines); an empty pin connection was tried first and gave `PINCONNECTEMPTY`, so it was not kept. The tests and lint were rerun: 9 and 13 tests pass, slang unchanged.

## 6. Other deliverables of the change steps

| Deliverable | Content |
|---|---|
| Specification v2.5 (now replaced by `spec/LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.6.docx`) | New section Pixel Capture and DMA Request, ports, registers, sequence, version history, alias definition of `o_gpio_wake_int`, `SYNC_EN` reset 0xFF; v2.4 kept; the PDF was not regenerated; table of contents and list of figures need a field update in Word |
| `change_dma/SoC_DMA_mux_proposal.md` | Proposal only (SoC spec not edited): one request/acknowledge pair in the SoC DMA map, acknowledge synchronous to PCLK, channel setup (source base+0x044, 8 bit, no increment), route G to `i_gpio_cap_strb` through the pad mux (G needs its own pad), `COM10[5]` = 1, rate check (about 5 PCLK per pixel plus DMA latency; FIFO tolerates 3 pixel periods), constraints for `i_gpio_cap_strb` like `i_gpio_pad_in`, frame-done interrupt from the DMA count |
| Register workbooks | `GPIO_CSR_baseline.xlsx`, `GPIO_CSR_dma_step.xlsx`, final `GPIO_CSR_modified.xlsx` (built from `regs_bugfix.json`; `gpio_ctl.sync_en` reset 0xFF) |
| Skill changes (mirrored to `.claude`, `.codex`, `.dsh`) | rule `RSC-121` (defects stay pending until the user decides), checker `vlsit_ip_report_check.py`, analysis guide and improvement log |
| Block diagrams | Mermaid diagrams in `change_dma/mermaid/` and in the report; the draw.io diagram was not produced |

## 7. Verification of release 2.5 and its findings (2026-11-21 to 2026-11-22)

Workspace `verification/` (plan, independent Python model, vector generators, Icarus replay testbenches with always-on assertions, SymbiYosys/Z3 bounded formal, mutation runner, evidence bundles, report). G0 of the plan was approved by the user in the session (approver name not supplied). No code coverage tool works on this machine.

### 7.1 Results (latest campaign `c004`, RTL as of step 8)

| Item | Result |
|---|---|
| Regression | 39 tests x 5 seeds = 195 runs, 0 fail |
| Formal (wrapper, register bank) | BMC depth 25 to 30 pass, covers 6/6 and 3/3; k-induction base case passes, the induction step is inconclusive, so all formal results are bounded |
| Mutation | 38 of 39 killed (97 %); survivor MC15 (documented, EX-002) |
| vplan | 44 rows: 36 passing, 7 implemented, 1 planned (`t_cnt_wrap`); plan check pass |
| Functional bins | 36 of 39 instrumented bins hit; the plan lists more bins than are instrumented |

### 7.2 Findings F-001 to F-003 and their resolution

| ID | Finding | Resolution |
|---|---|---|
| F-001 | `o_gpio_dma_req` rose while `i_gpio_dma_ack` was high (a fault at the DMA input); the entry was popped without a DMA read | **Fixed in RTL** (section 8) |
| F-002 | Formal counterexample with a legal DMA: abort during the handshake, the DMA holds the acknowledge, software re-enables and a new pixel arrives: request rises with the acknowledge still high, one pixel lost | **Fixed in RTL** (same cause); `a_req_rise_ack_low` is now a permanent property |
| F-003 | Clear of `GPIO_EDGE_COUNT_0` in the same cycle as a count event read 6, the oracle expected 0 or 1 | **Closed as a verification-model error, no RTL change.** The spec (v2.4 and v2.5) says: the count event wins, the new value is old + 1, the clear is lost; the RTL does that, and decision Q-003 "increment wins" says the same. The oracle had read it as "count restarts at 1". The proposal to change the RTL was therefore not applied. The first review (V2 above) had suggested a clear-wins variant as an option; that remains a possible specification change if the owner wants it, and is not done |

### 7.3 Independent review (2026-11-22)

An AI agent (`claude-sonnet-5-5`, fresh session, same model family as the author, so independence is limited; no engineer review) reviewed the model, the 37 requirement rows and the findings: 35 rows agree; F-001, F-002, F-003 agree; EX-002 agrees with the exclusion but not the wording (the mutant raises the next request one PCLK earlier). Two disagreements were raised and then worked on by the author (the reviewer has not re-checked them):

| Item | Reviewer | Action |
|---|---|---|
| REQ-GPIO-008 | the input readback not gated by the output enable was never observed (mutant `w_gpio_in & ~o_gpio_pad_oe` survived all tests) | `t_pad_out_oe` now reads `GPIO_IN` after every pad change and with OE = 0xFF on six pad patterns; new mutant MC19 is killed |
| EX-001 (mutant MC16) | not equivalent: the overrun flag also uses the ungated strobe; with a full FIFO and EN cleared while an event sits in the strobe pipeline `GPIO_CAP_STS` reads 0x4 on the RTL and 0x6 on the mutant | Decision "as proposed" (user, 2026-11-22): an event flushed by EN = 0 is not a drop (the RTL already does this; the spec says EN = 0 flushes the strobe pipeline but does not say it explicitly). New directed test `t_cap_disable_pipe` and always-on assertion `a_cap_disabled_quiet` (no FIFO push, no overrun while EN = 0); MC16 is killed. The exclusion EX-001 was withdrawn |

Other review outputs, not worked on: weaknesses W-02 to W-10 (an extra latency flop passes the latency test; RAW_INT/OVR "clear wins" mutants survive in simulation and only formal kills them; no back-to-back APB transfers; no address above 0x1FF; no 32-bit wrap test; the counter half of the reset-event requirement is not run; the plan tests `t_ovr_w1c_race` and `t_cnt_wrap` do not exist) and specification defects S-1 (unmapped-range text, see G4) and S-2 (an acknowledge high with no pending request is unspecified; a spec sentence is proposed in the review file).

### 7.4 Closure

`vlsit_verify_closure.py` was run (`verification/closure/`) and stops with exit 2: the closure contract has no named human approver and no qualified result producer exists. No closure verdict; closure is not met and not claimed. Still missing: approval of the contract and scope matrix, qualified producer and its qualification tests, model and checker qualification, per-obligation run receipts, unbounded formal proofs, code coverage. G1, G3, G5 and G6 are not approved; the package is not sealed and has no cold replay.

## 8. Change step 3: request fix (2026-11-22)

State IDLE of the DMA handshake in `m_legacy_gpio_wrap.sv`:

```systemverilog
// before
if (!w_gpio_cap_empty)
  reg_gpio_dma_state <= LPARA_DMA_ST_REQ;
// after
// 4-phase rule: a new request starts only while the acknowledge is low (findings F-001, F-002).
if (!w_gpio_cap_empty && !i_gpio_dma_ack)
  reg_gpio_dma_state <= LPARA_DMA_ST_REQ;
```

| Item | Value |
|---|---|
| Size | one condition changed and one comment line added; no new state, port or register |
| Spec | the DMA handshake paragraph already says the request rises again only after the acknowledge is low; the reviewer notes the sentence is overstated for the very first request with the acknowledge high (S-2) |
| Lint | Verilator before/after: 3 warnings each, difference empty (`change_fix_f001_f003/logs/`) |
| Behaviour | a stuck-high acknowledge now never produces a request; the FIFO fills and `OVR` is set, so the DMA fault is visible; the reviewer replayed the abort and quick re-enable scenario with a manual DMA at 0 to 3 cycles: the original lost the pixel, the fixed RTL keeps it and re-raises the request after the acknowledge falls; no deadlock found |
| Original file | `change_fix_f001_f003/snapshot/` |

## 9. Current RTL state

| File | State against the delivered package |
|---|---|
| `m_legacy_gpio_wrap.sv` | + capture, FIFO, handshake (with the acknowledge-low condition), 3 ports, version tie 1, lint pragma |
| `m_legacy_gpio_csr.sv` | + 3 registers, async-branch synchronizer ports fixed, `SYNC_EN` reset 0xFF, lint pragmas |
| `m_legacy_gpio_misc.sv` | event-valid hold (BUG-002) |
| `m_legacy_gpio_int.sv`, two library cells | unchanged |

Snapshots for diffs: `change_dma/snapshot` (delivered), `change_bugfix/snapshot` (after step 1), `change_fix_f001_f003/snapshot` (before step 3 for the wrapper and CSR). Nothing is committed (the folder is not a git repository).

## 10. Consolidated open items

| # | Item | Owner decision or action |
|---|---|---|
| 1 | ASM-4: DMA sustained rate and stall length at system level; numeric clock and latency inputs were never supplied | provide numbers, check S-6 of the SoC proposal |
| 2 | Board skew between `G` and the data pins | pad timing review; `dly` covers 0 to 3 cycles |
| 3 | Specification: G2 naming, G3 dates, G4 unfinished sections, S-1 unmapped text, S-2 acknowledge without request, wording of the flush rule (EX-001), PDF/TOC refresh | spec edit on the owner's request |
| 4 | Not verified: synthesis, timing, gate level, metastability model of the new path, asynchronous CSR mode (basic access test only, wrapper ties it off), the real SoC DMA and mux | separate work |
| 5 | Review design weaknesses D3 to D10 (set/clear/toggle registers, error response, counter cost and parameters, pad control contract) | owner priority |
| 6 | Counter clear-versus-event rule: kept as the spec says (event wins, clear lost); a "clear wins, event counted as 1" rule is a spec change | owner decision |
| 7 | Verification: engineer review, re-review of the two worked disagreements, weaknesses W-02 to W-10, missing tests, closure inputs, sealing and cold replay, G1/G3/G5/G6 | see `verification/closure/README.md` and the verification report |
| 8 | Author field of the wrapper header row is the placeholder "Claude (AI flow)" | user to replace |
| 9 | SoC DMA and mux specification not edited; patent legal review for the DMA-mask idea | separate |

## 11. Where to find the detail

| Question | File |
|---|---|
| Original review text, tables and traps | `review/GPIO_spec_and_RTL_review_2026-11-21.md`, `review/reference/tb/` |
| Hierarchy, block diagrams, interfaces, CSR map, plan, traceability, metrics, test matrices | `change_dma/rtl_ip_report.md` |
| Register definitions and workbooks | `change_dma/regs*.json`, `change_dma/GPIO_CSR_*.xlsx` |
| Lint and test logs | `change_dma/logs/`, `change_bugfix/logs/`, `change_fix_f001_f003/logs/` |
| Step 3 change record | `change_fix_f001_f003/report.md` |
| Verification plan, findings, report | `verification/plan/`, `verification/reports/findings.md`, `verification/reports/verification_report.md` |
| Independent review | `review/GPIO_independent_verification_review_2026-11-22.md` |
| Closure attempt | `verification/closure/README.md` |
| Specification | `spec/LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.7.docx` (the only version kept; v2.4 and v2.5 were deleted on 2026-11-23 and v2.6 on 2026-11-25, see sections 12 and 13); delivered package `archive/source_packages/GPIO.zip` |

## 12. Specification v2.6 (2026-11-23)

The specification check of 2026-11-23 found five text defects in v2.5; they are corrected in `spec/LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.6.docx` (SHA-256 `55c2e58ad0814fd4f584e9c3811faafb16f59dd2f42fb661d4fd24020e28c685`):

| # | v2.5 text | v2.6 text |
|---|---|---|
| 1 | Unmapped offsets include 0x03C to 0x0FC (contradicts the capture registers at 0x03C, 0x040, 0x044) | Unmapped offsets include 0x048 to 0x0FC and 0x120 and above |
| 2 | "The UART IP complies with the following standards" (copied text, review G4) | "The GPIO IP complies with the following standards" |
| 3 | Module and define names `m_legacy_*`, `LEGACY_SIGNOFF`, `legacy_gpio` (review G2) | `m_legacy_*`, `LEGACY_SIGNOFF` as in the RTL; "the GPIO IP" in prose |
| 4 | Flush rule silent about an event in the strobe pipeline (EX-001) | A strobe event still in the strobe pipeline when EN is cleared is flushed: not written, not a drop, does not set OVR |
| 5 | Acknowledge-low rule stated only for the next request (S-2, F-001) | The rule also holds for the first request after reset and after EN is set again; an acknowledge without a pending request is ignored and keeps the FIFO, so a stuck acknowledge fills the FIFO and sets OVR |

Also corrected: the page header carried the title and version of another document ("FU3 SOC Hardware Architecture Specification V2.4", "March 20, 2026"); it now reads "GPIO IP Hardware Design Specification V2.6", November 23, 2026. The version table has a V2.6 row. Not changed: the three TBD items (clock ratio OSC/PCLK, polarity of `o_gpio_pad_oe`, SoC rate figures) and the table of contents and list of figures, which need a field update in Word. Only v2.6 is kept: the v2.4 `.docx` and `.pdf` and the v2.5 `.docx` were deleted at the owner's request. The verification of `verification/` was run against v2.5; v2.6 changes text only and states the behaviour that the RTL and the checks already have.

## 13. Specification v2.7 (2026-11-25)

Two statements were added so that the two remaining "specification is silent" mutants of the testcase audit become checkable (`spec/LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.7.docx`, SHA-256 `c29359a7e3c563234d92d8482fcef92d83c055cfa98ededb5bf97af6575bc768`; v2.6 deleted):

| Section | Added statement | Checked by | Mutant now killed |
|---|---|---|---|
| DMA handshake | the request falls at the first PCLK edge that samples the acknowledge high and rises again at the edge after the first edge that samples it low (one PCLK cycle low after the acknowledge is seen low) | `t_dma_pop_ack` | MC15 (WAIT_LOW skipped) |
| Edge counter | a counted edge is counted at the same PCLK edge at which the same edge event sets RAW_INT; no extra counter pipeline stage | `t_cnt_clear_race` (time reference = RAW_INT set) | AU2 (count one PCLK later) |

