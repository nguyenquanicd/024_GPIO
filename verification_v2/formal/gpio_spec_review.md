# Specification review for the formal properties: GPIO 2.0

Scope: configuration lock, wake-clear handshake, Direct Memory Access (DMA) request handshakes. Specification: `spec/VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md` revision 2.0-draft1 with DEC-001 to DEC-028, module files M01, M02, M04. Date: 2026-12-25. No Blocker. SVA: SystemVerilog Assertions.

## Findings

### SR-001 [Minor] A clear write shortly after an APB reset alone

- Category: Clock and reset
- Locator: 7.2 (the two resets are independent), DEC-028, 11.2.9
- Finding: an APB reset returns the request toggle to 0. When the toggle was 1, the AON side sees a change and runs a clear with an empty mask. A `gpio_wake_clr` write during that time is ignored. The specification gives the bound only for a clear after a write, not after a reset.
- Why it matters for the SVA: WCL-003 says from which cycle a write must be accepted; without a rule for the time after a reset the assertion would either fail or leave this time unchecked.
- Risk if the specification is not updated: software that writes `gpio_wake_clr` directly after an APB reset can lose the write without any flag, and the loss reads as correct because no text forbids it.
- Information requested: does the bound of DEC-028 also apply after the release of either reset?
- Owner: spec
- Suggested specification text: "After a reset of one domain the same bound applies before the first `gpio_wake_clr` write."
- Interim handling: the bound of WCL-003 restarts at every reset; a write inside it is allowed to be ignored, and WCL-002 and WCL-005 apply only after it.
- Resolution: RESOLVED 2026-12-26 by DEC-029 (user, "Approve and apply"): after a reset of either domain a write is ignored until `PARA_SYNC_STAGES` + 4 AON cycles plus `PARA_SYNC_STAGES` + 2 APB cycles after the release of the internal resets. The RTL enforces it with the clear ready flag (BUG-009). DEC-030 (2026-12-26) made the AON part one cycle longer: `PARA_SYNC_STAGES` + 5 AON cycles.

### SR-002 [Minor] Cycle of the violation flag

- Category: Timing
- Locator: REQ-FUNC-020, OP-014
- Finding: OP-014 gives one cycle for the reload of a locked field; for `gpio_sraw.lck_viol` no cycle is given.
- Why it matters for the SVA: LCK-006 compares the load strobe of the flag in one exact cycle, so it needs the cycle in which the strobe is expected.
- Risk if the specification is not updated: a design that sets the flag one cycle later would fail LCK-006 although no text calls it wrong.
- Information requested: is the flag set in the same cycle as the reload?
- Owner: spec
- Suggested specification text: "`gpio_sraw.lck_viol` is loaded in the same cycle as the reload."
- Interim handling: LCK-006 expects the flag strobe in the cycle of the reload.
- Resolution: OPEN

### SR-003 [Minor] Latency of the AON clear for three synchronizer stages

- Category: Timing
- Locator: module file M01, MFN-05 ("3 AON after the request toggle"); DEC-028 (at most PARA_SYNC_STAGES + 2)
- Finding: 3 AON cycles is the value for two stages without a late first flop. DEC-028 gives the upper bound for both stage counts.
- Why it matters for the SVA: WCL-005 needs one number of AON cycles that holds for PARA_SYNC_STAGES 2 and 3 and for a late synchronizer sample.
- Risk if the specification is not updated: an assertion written from the M01 text would fail a correct design with three stages, or with a late sample.
- Information requested: confirm that MFN-05 is the typical value and DEC-028 the bound.
- Owner: spec
- Suggested specification text: "PARA_SYNC_STAGES + 1 AON cycles after the request toggle, one more when the first flop samples late."
- Interim handling: WCL-005 uses the bound of DEC-028.
- Resolution: OPEN
