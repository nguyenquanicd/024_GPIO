---
module: "m_gpio_hs"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.0-draft1"
---

# M04. m_gpio_hs module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_hs` |
| Parent and instance names | `m_gpio_cap` / `u_hs_cap`; `m_gpio_ctrl` / `u_hs_dma` (generate loop: output DMA and pin DMA channels 0 and 1) |
| Purpose | Four-phase DMA request handshake: raises a request while work is pending and the acknowledge is low, and reports completion when the acknowledge rises |
| TOP requirements implemented | REQ-IF-002 |
| Clock and reset domains | CLK-APB with RST-APB |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Four-phase request and acknowledge | Always (instantiated by the options that use DMA) | REQ-IF-002 |
| MF-02 | One-cycle completion pulse | Always | REQ-IF-003, REQ-IF-004, REQ-IF-005 |
| MF-03 | Flush on disable | Always | REQ-IF-002 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Request | `i_en` and `i_pend` with `i_ack` low | `o_req` rises | 1 | REQ-IF-002 |
| MFN-02 | Complete | `i_ack` high in ENUM_ST_HS_REQ | `o_done` pulse, `o_req` falls | 1 | REQ-IF-002 |
| MFN-03 | Return to idle | `i_ack` low in ENUM_ST_HS_WAIT_LOW | Ready for the next request | 1 | REQ-IF-002 |
| MFN-04 | Flush | `i_en` low | ENUM_ST_HS_IDLE, `o_req` low | 1 | REQ-IF-002 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Handshake FSM | function | FSM hs of TOP 10.1 with the request decoded from ENUM_ST_HS_REQ and the completion pulse on the transition to ENUM_ST_HS_WAIT_LOW | `reg_fsm_hs_current_state` (2 bits) | `i_en`, `i_pend`, `i_ack` | `o_req`, `o_done` |

The module has one function block, so no block diagram is drawn (rule R-083 needs it from two blocks).

### 4.2 Block diagram

Not drawn: one function block only (see 4.1).

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_apb | input | 1 | clock | CLK-APB | N/A: clock | Register clock | parent clock |
| i_rst_n_apb | input | 1 | reset | CLK-APB | 0 in reset | Synchronized register reset | parent reset |
| i_en | input | 1 | level | CLK-APB | 0 | Requester enable | feature enable of the parent |
| i_pend | input | 1 | level | CLK-APB | 0 | Work pending | buffer not empty, or pending flag of the parent |
| i_ack | input | 1 | level (held until o_req falls) | CLK-APB | 0 | DMA acknowledge | top acknowledge port |
| o_req | output | 1 | level (held until i_ack) | CLK-APB | 0 | DMA request | top request port |
| o_done | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Completion | parent pop or pending clear |

### 5.2 Interface groups and protocol

DMA handshake (TOP 6.3): the request rises only while the acknowledge is low, stays high until the acknowledge is seen high and falls in the next cycle; the next request waits for the acknowledge to return low.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| none | N/A: no parameter | N/A: no parameter | The module is fixed |

## 7. FSMs

FSM hs, specified in TOP section 10.1 (state table and abstract transition mapping):

![FSM hs](../figures/gpio_fsm_hs.svg)

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_HS_IDLE | Wait for pending work | `o_req` = 0 | to REQ when `i_en & i_pend & !i_ack` |
| ENUM_ST_HS_REQ | Request | `o_req` = 1 | to WAIT_LOW when `i_en & i_ack` (`o_done` = 1 in that cycle); to IDLE when `!i_en` |
| ENUM_ST_HS_WAIT_LOW | Wait for acknowledge low | `o_req` = 0 | to IDLE when `!i_ack | !i_en` |

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01 to MFN-03 | success: three handshakes | `o_dma_cap_req`, `i_dma_cap_ack` | ![MWF-01](../figures/gpio_wf12_cap_dma.svg) |
| MWF-02 | MFN-01 to MFN-03 | success and error: request with a trigger that is missed by the parent | `o_dma_out_req`, `i_dma_out_ack` | ![MWF-02](../figures/gpio_wf15_dout.svg) |
| MWF-03 | MFN-01 to MFN-03 | success and error: pin DMA with a missed edge in the parent | `o_dma_pin_req`, `i_dma_pin_ack` | ![MWF-03](../figures/gpio_wf16_pin_dma.svg) |

## 9. Registers used

None: the enable and pending inputs come from the parent.

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB | 500 MHz | 30 FO4 | Next-state logic of 3 inputs, about 4 FO4 | Within target |

Area and power estimate: 2 flops and about 15 gates per instance.

## 11. Reset, errors and corner cases

Reset and `i_en` = 0 give ENUM_ST_HS_IDLE with `o_req` = 0. An acknowledge that is high in ENUM_ST_HS_IDLE (left over or spurious) blocks a new request until it falls. A dropped enable during ENUM_ST_HS_REQ withdraws the request; the DMA must tolerate a withdrawn request (integration rule, TOP 6.3).

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 to MFN-04 | formal | SVA-001: no request rise while the acknowledge is high; one `o_done` per acknowledge rise |
| Handshake | simulation | Acknowledge delays 0 to 20 cycles in all three users |

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Confirm that the SoC DMA tolerates a withdrawn request when software disables a feature | SoC integrator | open |
