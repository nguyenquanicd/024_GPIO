# GPIO 2.0 clock and reset crossing review (structural, RTL only)

| Item | Value |
|---|---|
| Date | 2026-12-26 |
| Design | `m_gpio_top`, `rtl_v2`, commit `3c0f6ee` |
| Method | flattened Yosys netlist (synthesis branch); every data and enable pin of every flop traced back to flops and input ports, in seven configurations; findings read again in the RTL |
| Status | **Not a sign-off.** No CDC or RDC tool was run, and no constraint file (SDC) exists in the repository, so the RTL could not be compared with constraints |

## 1. Result

Five findings: three in the RTL (X-01 Medium, confirmed in simulation; X-02 Medium and X-03 Low, from the structure) and two in the specification (X-04 Medium, X-05 Low). The review changed no RTL. Afterwards the user decided to fix X-01 to X-03 (BUG-010 to BUG-012, 2026-12-26); X-04 and X-05 wait for a decision. Sections 2 to 5 and the appendix describe the RTL before the fixes. The work on the fixes found two more defects, BUG-013 and BUG-014, which this review had missed; both are fixed (DEC-031, 2026-12-27).

The reset path added for BUG-009 (`u_rst_sync_hs`, clear ready flag) has no finding: the flag crosses through its own synchronizer, driven directly by a flop.

## 2. Domains (configuration CFG-FULL, 2367 flops)

| Clock | Reset | Flops |
|---|---|---|
| CLK-APB | RST-APB, released in CLK-APB | 2128, plus 2 in the reset synchronizer |
| CLK-AON | RST-AON, released in CLK-AON | 230, plus 2 in the reset synchronizer |
| CLK-AON | either reset, released in CLK-AON (`u_rst_sync_hs`) | 3 (clear ready), plus 2 in the reset synchronizer |

No latch. No path between two flops of the same clock with different resets, in any configuration.

## 3. Crossings

Flop input bits by class. "Direct" means that one flop or one input port drives the synchronizer without logic.

| Class | ALL32 | BASE | CAM16 | FULL | MCU32 | MIN1 | SAFE16 | Finding |
|---|---|---|---|---|---|---|---|---|
| Synchronizer, direct | 254 | 25 | 74 | 86 | 252 | 4 | 141 | none |
| Synchronizer after logic (source and input pairs) | 96 | 0 | 0 | 24 | 96 | 0 | 24 | X-03 |
| Clear mask, no synchronizer | 64 | 0 | 0 | 16 | 64 | 0 | 32 | X-01 |
| `i_safe_req` into the loopback check, no synchronizer | 224 | 0 | 0 | 56 | 0 | 0 | 112 | X-02 |
| `i_altK_out`, `i_altK_oe` into the loopback check, no synchronizer | 768 | 0 | 0 | 192 | 0 | 0 | 384 | X-02 |
| `i_pad_in` into the readback register, no synchronizer | 32 | 8 | 24 | 8 | 32 | 1 | 16 | X-05 |

| Spec ID | Mechanism in the RTL | Assessment |
|---|---|---|
| CDC-001, 002, 007, 008, 009 | one synchronizer per bit, direct | as specified, except the direct readback path (X-05) and the loopback check (X-02) |
| CDC-003 | one synchronizer per bit; the valid flag is direct | the levels come from a multiplexer (X-03) |
| CDC-004 | toggle request and acknowledge, bundled mask | toggles, clear ready: as specified; mask: X-01, X-04 |
| CDC-005 | one synchronizer per bit, direct | correct for quasi-static settings; bits may arrive in different cycles |
| CDC-006 | one synchronizer per bit, direct | as specified |

## 4. Findings

### X-01 An APB reset can change the clear mask while the AON side uses it (Medium)

- **RTL:** the mask is cleared asynchronously by RST-APB (`m_gpio_ctrl.sv:1751`) and goes through logic into the wake status and `o_int_wake` flops of CLK-AON (`m_gpio_aon.sv:278`), which keep running.
- **Trigger:** an APB reset alone, close to the AON clock edge that applies a clear.
- **Evidence:** simulation of `m_gpio_ctrl` and `m_gpio_aon` with four pending wake bits. Reset 1 ps before the edge: status `1111`, `o_int_wake` 1. Reset 1 ps after it: status `0000`, `o_int_wake` 0. The flop inputs therefore change inside the setup and hold window.
- **Effect:** these flops can become metastable. `o_int_wake` leaves the IP directly. Some of the bits may be cleared and others kept.
- **Not a repeat of BUG-009:** that bug was a new clear accepted too early. The formal property `as_wcl_mask` excludes cycles in which the APB reset is active, so it does not cover this case.
- **Proposed fix (not implemented or verified):** synchronize the mask bits to CLK-AON as well, and delay the clear pulse by one AON cycle so that the mask always arrives first. Cost: `PARA_SYNC_STAGES` flops per pin and one AON cycle of clear latency; the bounds of DEC-028 and DEC-029 grow. Only removing the reset from the mask is not enough: the request toggle returning to 0 would then apply the old mask again and could delete a new wake event.

### X-02 The loopback check samples asynchronous pad values without a synchronizer (Medium)

- **RTL:** `i_safe_req` acts on the pads without a clock (`m_gpio_pad.sv:143`), as intended. The loopback check then loads the same pad values into CLK-APB flops (`m_gpio_pad.sv:294`) and uses them in the mismatch counters and report flops (`m_gpio_pad.sv:307`). The alternate function signals take the same path.
- **Condition:** `PARA_OCHK_EN` = 1 together with `PARA_SAFE_EN` = 1 or `PARA_ALT_NUM` > 0 (ALL32, FULL, SAFE16).
- **Effect:** possible metastability in the check. A false or missed loopback report is possible in principle; it was not reproduced. For a pin on an alternate function the counter is held at 0, so only the driven value copy is exposed.
- **Specification:** 7.2 calls the safe path "not a crossing", which is true for the pads but not for the check.
- **Proposed fix (not implemented or verified):** give the check its own copy of the driven value, built from the synchronized safe request and the GPIO values only. The clockless pad path stays as it is.

### X-03 Filtered levels pass a multiplexer before the synchronizer (Low)

- **RTL:** `m_gpio_aon.sv:235` selects the debounced or the filtered level, and the result goes to the APB synchronizers without a flop.
- **Condition:** `PARA_DBNC_EN` = 1 with debounce pins (ALL32, FULL, MCU32, SAFE16).
- **Effect:** a short glitch when the debounce enable changes could be captured and seen as a pin edge. With a stable enable the risk depends on how synthesis builds the multiplexer.
- **Proposed fix (not implemented or verified):** drive the output from a flop. The debounced level flop already follows the filtered level while debounce is off, so it can be used directly; cost: one AON cycle for pins with debounce off.

### X-04 The specified constraints cannot work as written, and the file is missing (Medium, specification)

- 17.1 names `syn/gpio.sdc`; the repository has no such file.
- EXC-001 (`set_clock_groups -asynchronous`) takes precedence over `set_max_delay` in common timing tools, so the limit of EXC-003 on the clear mask would be ignored. The mask would then reach CLK-AON without any delay check.
- **Proposed fix:** write the constraint file, and replace EXC-001 by a maximum delay on the paths of the crossings plus a false path for hold. `-datapath_only` is not accepted by every tool.

### X-05 The direct readback path is missing in the crossing table (Low, specification)

- **RTL:** with `gpio_sync_en` = 0 the pad goes straight to the readback register (`m_gpio_ctrl.sv:1385`). This is specified (REQ-FUNC-004, step I06: only for inputs of the same clock), and the reset value selects the synchronizer for every pin.
- **Proposed fix:** add the path to 7.2 with its condition, so that a CDC tool waiver has a source.

## 5. Observation

The reset source of the clear ready flag is an AND of both reset pins in the top (`m_gpio_top.sv:871`). If one reset is released at the moment the other is asserted, a short release pulse is possible at the synchronizer input. It is harmless: the first synchronizer stage may resolve either way, and the reset is active again right after it. The gate also is the known HIE-02 finding of the rule checker.

## 6. Findings register

| ID | Severity | Title | Evidence | Proposed verdict | Engineer Confirmation | Engineer | Date | Resolution |
|---|---|---|---|---|---|---|---|---|
| X-01 | Medium | APB reset changes the clear mask at the AON side | simulation, netlist trace | fix RTL | Fix RTL | user (IP owner) | 2026-12-26 | fixed, BUG-010, DEC-030 |
| X-02 | Medium | Loopback check samples asynchronous pad values | netlist trace | fix RTL | Fix RTL | user (IP owner) | 2026-12-26 | fixed, BUG-011, DEC-030 |
| X-03 | Low | Multiplexer before the level synchronizers | netlist trace | fix RTL | Fix RTL | user (IP owner) | 2026-12-26 | fixed, BUG-012, DEC-030 |
| X-04 | Medium | Constraints: EXC-001 cancels EXC-003, file missing | specification 17.1 | update document, add SDC | Pending | | | |
| X-05 | Low | Direct readback path not in 7.2 | netlist trace, REQ-FUNC-004 | update document | Pending | | | |

## 7. Limits

- A CDC tool also checks convergence of synchronized signals, protocol assumptions and constraints; this review did not check convergence systematically.
- Control of the method: in a copy with the strobe synchronizer removed and the valid flag moved to the other reset, both faults were reported.
- `PARA_SYNC_STAGES` = 3 was traced in CFG-SAFE16 only; the other six configurations use 2 stages.
- Clocks of the alternate functions are assumed asynchronous to CLK-APB. The APB inputs are assumed synchronous.
- The library synchronizers in `000_Common` were taken as correct.

## Appendix: reviewed files (SHA-256)

| File | SHA-256 |
|---|---|
| `rtl_v2/m_gpio_aon.sv` | `268345ac4751aac8167a1da8c112b11c7826379ff9b3c087463b8534a97f73e8` |
| `rtl_v2/m_gpio_cap.sv` | `ff10007b29dcf928575189161abd78c8ff78989cada9b32db5993cb750633515` |
| `rtl_v2/m_gpio_ctrl.sv` | `85724fb4db59529eb077218cc66de19dae67fae6761008af9e157fb7abc3a6dc` |
| `rtl_v2/m_gpio_hs.sv` | `345656bc7797930a6a2f86412d45d3f9bf0eedec679c72d23e1377bcb6166159` |
| `rtl_v2/m_gpio_pad.sv` | `828a0811af01c49872a319b47dc96e7061520c535bd577b7165586031d108df2` |
| `rtl_v2/m_gpio_top.sv` | `ccb5845e8e74e5f830f981a2bb1e82eb10e937e5b10b89619f8bbd7ab979f433` |
| `rtl_v2/csr/m_vlsit_csr_gpio.sv` | `5405b589b6038bc9de84a656fb5825d70056cf26fe57fc6531a48fc13bc013ff` |
| `rtl_v2/csr/m_vlsit_csr_sync.sv` | `5959671ea3b87d6ca103446156d8e56cf9b0aedc053bfefc29d95e4a0701410f` |
