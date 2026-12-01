# Failure triage records (R-218, R-243)

Each record shows the requirement, the evidence, the candidate causes and the decision. Records of 2026-11-21 (triage, campaign `c002`); resolution of 2026-11-22 (campaign `c003`): the owner asked to fix the three findings "as proposed". F-001 and F-002 were fixed in the RTL. F-003 was closed on the verification side after the specification was re-read (see below); no waiver exists. Classification is the verification engineer's proposal (AI-generated, R-117); the root-cause decision is human (R-238).

## F-001 Request raised while the DMA acknowledge is high (simulation)

| Field | Content |
|---|---|
| Test | `t_dma_fault_ack`, seeds 1 to 5 (5 of 5 fail), run `c001_base` |
| Requirement | REQ-GPIO-029: `o_gpio_dma_req` rises again only after `i_gpio_dma_ack` is low |
| Observation | Acknowledge forced high before any request (fault injected at the DMA input port), capture enabled, one pixel stored: `o_gpio_dma_req` rises while the acknowledge is still high; assertion `a_dma_4phase` fires (`run.log`, time 615 ns) |
| Behaviour around the failure | The FSM leaves IDLE when the FIFO is not empty and does not look at the acknowledge; in the next state the high acknowledge is taken as the response and the entry is removed without a DMA read |
| Candidate causes | (a) DUT: the IDLE state has no "acknowledge low" qualifier. (b) Specification: behaviour for an acknowledge without a request is not defined; the fault is outside the 4-phase contract. Evidence for (a): the requirement text says "only after the acknowledge is low". Evidence for (b): a DMA that follows 4-phase never drives this case |
| Classification | specification ambiguity with a DUT robustness weakness; not a testbench fault (the BFM only drives the input port) |
| Impact | one pixel can be lost silently when the acknowledge is high at the moment a request would start (see F-002 for a case with a legal DMA) |
| Proposed decision (owner) | require "acknowledge low" in the IDLE-to-REQUEST transition; or declare the case illegal in the specification and drop the test |
| Status | **closed 2026-11-22**: fixed in `rtl/m_legacy_gpio_wrap.sv`, state IDLE: `if (!w_gpio_cap_empty && !i_gpio_dma_ack)` (the specification, DMA handshake paragraph, already says the request rises only after the acknowledge is low). `t_dma_fault_ack` passes 5/5 seeds (`c003_base`); lint difference empty; reviewer: none yet |

## F-002 Formal counterexample with a legal DMA: abort during the handshake, quick re-enable (formal)

| Field | Content |
|---|---|
| Check | `a_req_rise_ack_low`, run `formal_wrap_prove` (base case, depth 30, SymbiYosys with Z3); bounded 16-cycle BMC without that assertion passes; a second run `formal_wrap_bmc30` (depth 28, assertion switched off with `-DNO_ACK_LOW`) passes the other properties |
| Requirement | REQ-GPIO-029 |
| Counterexample | (1) request high, acknowledge rises, the same cycle software clears `GPIO_CAP_CTL.EN` (abort: FSM goes to IDLE, FIFO flushed); (2) the DMA keeps the acknowledge high for several cycles (legal: it drops it only after it sees the request low); (3) software sets `EN` again and a new pixel arrives; (4) the FSM raises the request while the acknowledge is still high. Assumptions used: the acknowledge rises only while the request is high and falls only after the request fell; APB master legal; reset in the first cycle only |
| Candidate causes | same root as F-001: the IDLE state ignores the acknowledge. The window is a few cycles (DMA release latency against re-enable plus a new pixel), narrow but reachable |
| Classification | DUT defect for a legal environment (the same missing qualifier) |
| Impact | a spurious pop without a DMA read, so one pixel is lost; no flag reports it |
| Proposed decision (owner) | the fix of F-001 removes it; add `a_req_rise_ack_low` as a permanent property after the fix |
| Status | **closed 2026-11-22**: same fix as F-001. `a_req_rise_ack_low` is now unconditional (the `NO_ACK_LOW` switch was removed); BMC depth 30 passes (`formal_wrap_bmc30_c003`), base case of `formal_wrap_prove_c003` passes (depth 30); the induction step stays inconclusive; reviewer: none yet |

## F-003 Software clear lost when it coincides with a count event (simulation)

| Field | Content |
|---|---|
| Test | `t_cnt_clear_race` (clear of `GPIO_EDGE_COUNT_0` swept over every cycle against the count event, two OSC phases), run `c001_base` |
| Requirement | REQ-GPIO-019 (decision Q-003: an edge in the same cycle as a clear is counted: after the clear the count is 1) |
| Observation | counter = 5, sixth edge, clear aligned with the count event: the counter reads **6**; every other alignment reads 0 (clear after the event) or 1 (clear before the event) |
| Evidence | the coverage counter `cnt_race` is 1 in that run (the same-cycle case was exercised); formal `a_cnt_hw_priority` passes on the register bank (hardware update wins), so the register bank follows the priority and the value comes from the wrapper |
| Candidate causes | the wrapper drives the hardware value as the current count plus 1, so "hardware wins" keeps the old count instead of restarting at 1 |
| Classification | DUT defect against decision Q-003 (the clear is lost completely) |
| Impact | software that clears a counter while edges arrive can see a counter that does not restart |
| Proposed decision (owner) | hardware value for the same-cycle case = 1 (count restarts), or change decision Q-003 to "clear wins" and the expected value to 0 |
| Resolution 2026-11-22 | The specification v2.4 and v2.5 (section on GPIO_EDGE_COUNT) states: "If a count event and a software clear happen in the same cycle, the count event wins and the new value is old value + 1 (the clear is lost)." The RTL does exactly this, and the user decision Q-003 ("increment wins") says the same. The oracle of this work had read "increment wins" as "count restarts at 1", which the specification does not say. The finding was therefore a **verification model error**, not a DUT defect: the proposal "hardware value = 1" would have changed documented behaviour and was **not** applied. The testbench now expects exactly 6 when the same-cycle race is hit and 0 or 1 for the other alignments; the RTL is unchanged for F-003 |
| Status | **closed 2026-11-22** (oracle corrected, `c003_base` passes 5/5 seeds). If the owner wants the "restart at 1" behaviour, it is a specification change with an RTL change (the register bank would export the post-clear value, +1 in the wrapper); not done |

## Verification-side corrections made during development (not DUT findings)

| ID | What | Why it is not a DUT issue |
|---|---|---|
| T-001 | latency measurement sampled the output before the flop update and counted one cycle too many | testbench race; corrected to sample one time unit after the clock edge (`gpio_in` latency now measures 3 and 1) |
| T-002 | first window of `t_event_latency` assumed 4 to 5 OSC cycles; the pad change falls at a random OSC phase so the OSC part is between 3 and 4 cycles | refinement of Q-006 from the requirement wording ("approximately"); window is now 3r + 4 to 4r + 6 PCLK cycles (r = OSC period / PCLK period) |
| T-003 | the first version of the counter race sweep never aligned the clear with the count event (cov counter 0) | the test now fails when the same-cycle race was not exercised |
| T-004 | formal: the acknowledge was allowed to be high in the first cycle | environment assumption; added "acknowledge low in the first cycle" |
| T-005 | F-003: the expected value of `t_cnt_clear_race` for the same-cycle case was "0 or 1" | the specification says old value + 1; the testbench now checks exactly 6 for that case (triage record above, R-243) |

## Independent review of 2026-11-22

Reviewer: AI agent `claude-sonnet-5-5` in a fresh session (same model family as the author, so independence is limited); file `review/GPIO_independent_verification_review_2026-11-22.md`. F-001, F-002 and F-003: **agree** (F-003 closed correctly as an oracle error; the F-001 fix is minimal, no deadlock). Two **disagree** remain open: REQ-GPIO-008 (input readback not gated by OE is never observed) and EX-001 (mutant MC16 is not equivalent: `ovr_we` uses the ungated strobe; the specification does not say whether a pixel in the strobe pipeline at the disable is a drop; owner decision). EX-002 wording corrected. Weaknesses W-01 to W-10 and specification defects S-1 (v2.5 text says 0x03C to 0x0FC unmapped but 0x03C, 0x040, 0x044 are mapped) and S-2 (acknowledge high without a pending request is unspecified) are in the review file and are not worked on.

### Follow-up of 2026-11-22 (user: "Fix REQ-GPIO-008 và EX-001 như đề xuất")

* **REQ-GPIO-008 (W-01):** `t_pad_out_oe` now reads GPIO_IN (0x018) after every pad change and with OE = 0xFF and six pad patterns. New mutant MC19 (readback gated by OE) is killed by `t_pad_out_oe`.
* **EX-001 (MC16):** decision as proposed: a strobe event flushed by EN = 0 is not a drop (the specification says EN = 0 flushes the strobe pipeline; the RTL does exactly this, so no RTL change). New directed test `t_cap_disable_pipe` (EN cleared 0 to 10 cycles after a falling edge of G, DLY 0 and 1, FIFO with 4 and 2 entries) and the always-on assertion `a_cap_disabled_quiet` (no FIFO push and no overrun while EN = 0, white-box on three internal nets) kill MC16. Requirement text of REQ-GPIO-028 records that the interpretation is the verification engineer's, accepted by the user; the specification does not state it explicitly.
* Campaign `c004`: 195 runs, 0 fail; mutation 38 of 39 killed (survivor MC15, EX-002); formal runs `_c003` stay valid (RTL unchanged). The reviewer has not re-reviewed these two items.
