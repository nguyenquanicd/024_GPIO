---
module: "m_gpio_rst_lvl"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.1"
---

# M06. m_gpio_rst_lvl module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_rst_lvl` |
| Parent and instance names | `m_gpio_top` / `u_rst_lvl` |
| Purpose | Delays the synchronized always-on reset for the level path of `m_gpio_aon`, so that the valid flag falls before the levels are cleared and rises after they hold the pad values (TOP DEC-031) |
| TOP requirements implemented | REQ-RESET-002, REQ-PARAM-006 |
| Clock and reset domains | CLK-AON (`i_clk_aon`) with RST-AON released by `u_rst_sync_aon` |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Delay of both edges of the always-on reset | Always | REQ-RESET-002 |
| MF-02 | Scan bypass | `i_dft_scan_mode` = 1 | REQ-RESET-002 |
| MF-03 | Handshake reset from the two reset pins | Always | REQ-FUNC-013 (DEC-029) |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Delay the assertion | `i_rst_n_aon` falls | `o_rst_n_lvl` falls at an edge of `i_clk_aon` | PARA_SYNC_STAGES AON edges | REQ-RESET-002 |
| MFN-02 | Delay the release | `i_rst_n_aon` rises | `o_rst_n_lvl` rises at an edge of `i_clk_aon` | PARA_SYNC_STAGES + 1 AON | REQ-RESET-002 |
| MFN-03 | Scan bypass | `i_dft_scan_mode` = 1 | `o_rst_n_lvl` = `i_rst_n_pin` | 0 | REQ-RESET-002 |
| MFN-04 | Handshake reset | `i_rst_n_pin` or `i_rst_n_pin_apb` falls; both high for the release | `o_rst_n_hs` falls at once and rises at an edge of `i_clk_aon` | 0 to assert, PARA_SYNC_STAGES AON to release | REQ-FUNC-013 (DEC-029) |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Reset copy | function | 0 at once while the reset is asserted, 1 one cycle after its release. The synchronizer samples this flop, so the reset net itself is used only as a reset | `reg_rst_seen` (1) | `i_rst_n_aon` | u_sync_rst |
| u_sync_rst | instance (`m_vlsit_afifo_cell_sync`) | Delays the reset copy; its own reset input is tied inactive, because it carries the reset as data | PARA_SYNC_STAGES flops | Reset copy | Scan bypass |
| Scan bypass | function | Selects the reset input pin in scan mode, otherwise the delayed reset | none | u_sync_rst, `i_rst_n_pin`, `i_dft_scan_mode` | `o_rst_n_lvl` |
| Reset combine | function | AND of the two reset pins | none | `i_rst_n_pin`, `i_rst_n_pin_apb` | u_rst_sync_hs |
| u_rst_sync_hs | instance (`m_vlsit_rst_sync_scan`) | Asserted without a clock, released synchronously to `i_clk_aon`; bypassed in scan mode | PARA_SYNC_STAGES flops | Reset combine, `i_dft_scan_mode` | `o_rst_n_hs` |

### 4.2 Block diagram

![Block diagram of the module](figures/M06_rst_lvl_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M06_rst_lvl_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "RSTL",
      "(m_gpio_rst_lvl)"
    ],
    "block_label": [
      "RSTL",
      "(m_gpio_rst_lvl)"
    ],
    "block_row": [
      "m_gpio_rst_lvl",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_rst_lvl frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "frame_interfaces": [
    "CRA",
    "SCAN",
    "RLVL"
  ],
  "blocks": [
    {
      "key": "SEEN",
      "label": [
        "Reset copy",
        "(function)"
      ],
      "width": 140,
      "row": 0,
      "col": 0,
      "row_name": "Reset copy (function)",
      "function": "One flop that is 0 while the synchronized always-on reset is asserted and 1 one cycle after its release.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "SYN",
      "label": [
        "u_sync_rst",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 280,
      "row": 0,
      "col": 1,
      "row_name": "u_sync_rst (m_vlsit_afifo_cell_sync)",
      "function": "Delays the reset copy by PARA_SYNC_STAGES cycles of the always-on clock; has no reset of its own.",
      "source": "Section 4.1"
    },
    {
      "key": "BYP",
      "label": [
        "Scan bypass",
        "(function)"
      ],
      "width": 140,
      "row": 1,
      "col": 1,
      "row_name": "Scan bypass (function)",
      "function": "Passes the reset input pin in scan mode, otherwise the delayed reset.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "CPY",
      "src": "SEEN",
      "src_side": "R",
      "dst": "SYN",
      "dst_side": "L"
    },
    {
      "id": "DLY",
      "src": "SYN",
      "src_side": "B",
      "dst": "BYP",
      "dst_side": "T"
    }
  ],
  "externals": [
    {
      "id": "CRA",
      "block": "SEEN",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CRA",
        "i_clk_aon, i_rst_n_aon"
      ]
    },
    {
      "id": "SCAN",
      "block": "BYP",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "SCAN",
        "i_rst_n_pin, i_dft_scan_mode"
      ]
    },
    {
      "id": "RLVL",
      "block": "BYP",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "o_rst_n_lvl"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "CRA",
      "name": "Always-on clock and synchronized reset",
      "category": "custom",
      "active": "u_rst_sync_aon -> u_rst_lvl",
      "signals": "i_clk_aon, i_rst_n_aon"
    },
    {
      "id": "SCAN",
      "name": "Reset pin and scan mode",
      "category": "custom",
      "active": "top ports -> u_rst_lvl",
      "signals": "i_rst_n_pin, i_dft_scan_mode"
    },
    {
      "id": "RLVL",
      "name": "Delayed reset of the level path",
      "category": "custom",
      "active": "u_rst_lvl -> u_aon",
      "signals": "o_rst_n_lvl"
    },
    {
      "id": "CPY",
      "name": "Reset copy",
      "category": "custom",
      "active": "Reset copy -> u_sync_rst",
      "signals": "reg_rst_seen"
    },
    {
      "id": "DLY",
      "name": "Delayed reset",
      "category": "custom",
      "active": "u_sync_rst -> Scan bypass",
      "signals": "w_rst_n_dly"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. m_gpio_rst_lvl block diagram. Source: `figures/M06_rst_lvl_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_aon | input | 1 | clock | CLK-AON | N/A: clock | Always-on clock | top `i_clk_aon` |
| i_rst_n_aon | input | 1 | reset | CLK-AON | 0 in reset | Synchronized always-on reset | u_rst_sync_aon |
| i_rst_n_pin | input | 1 | reset | async | 0 in reset | Reset input pin, used in scan mode only | top `i_rst_n_aon` |
| i_rst_n_pin_apb | input | 1 | reset | async | 0 in reset | Register reset input pin; asserts the handshake reset | top `i_rst_n_apb` |
| i_dft_scan_mode | input | 1 | static | static | 0 | Scan mode | top `i_dft_scan_mode` |
| o_rst_n_lvl | output | 1 | reset | CLK-AON | 0 in reset | Reset of the level path | u_aon `i_rst_n_lvl` |
| o_rst_n_hs | output | 1 | reset | CLK-AON | 0 in reset | Handshake reset of the clear ready flag: asserted by a reset of either domain, released by CLK-AON (TOP DEC-029) | u_aon `i_rst_n_hs` |

### 5.2 Interface groups and protocol

`i_rst_n_aon` comes from a reset synchronizer, so it stays 0 for at least one edge of `i_clk_aon` and the reset copy is sampled at 0. `o_rst_n_lvl` changes only after an edge of `i_clk_aon`, except in scan mode.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_SYNC_STAGES | 2 | 2, 3 | Flops of `u_sync_rst`; both delays + 1 with 3 |

## 7. FSMs

None: the module holds one flop and one synchronizer.

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-02 | corner: reset release with a high pad | resets, levels, valid flags | ![MWF-01](../figures/gpio_wf18_reset.svg) |

## 9. Registers used

None: the module has no register interface.

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-AON | 100 MHz | 60 FO4 | One 2-to-1 multiplexer on the reset net | Within target |

Area and power estimate: PARA_SYNC_STAGES + 1 flops and one multiplexer.

## 11. Reset, errors and corner cases

`u_sync_rst` has no reset. After power-up `o_rst_n_lvl` is undefined until PARA_SYNC_STAGES edges of `i_clk_aon` have passed with the reset asserted; the valid flag of u_aon is 0 in this time, so nothing uses the levels. `reg_rst_seen` is cleared only by the reset: that is its function (TOP DEC-031), and the set-only finding of rule R-100 on it is intended. If `i_clk_aon` is stopped, the assertion of `o_rst_n_lvl` waits for the clock; the valid flag and the wake status are still cleared at once.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01, MFN-02 | formal | Properties VLD-001: no pin edge, no invalid level and no wake status after any reset, with 2 and 3 stages |
| MFN-01, MFN-02 | simulation | `t_reset_events` C10 and C11 |
| MFN-03 | review | Scan operation is not simulated; DFT checks belong to the SoC flow |

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | The reset output drives the whole level path; the SoC flow must buffer it like the other synchronized resets | SoC implementation | open |
