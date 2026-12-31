---
module: "m_gpio_sync"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.1"
---

# M08. m_gpio_sync module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_sync` |
| Parent and instance names | `m_gpio_top` / `u_sync_apb`, `u_sync_lvl`, `gen_sync_wake.u_sync_wake` |
| Purpose | Bank of synchronizers with an optional second synchronizer per bit and a difference check (SM-11) |
| TOP requirements implemented | REQ-CLK-001, REQ-PARAM-006, REQ-FUNC-030 |
| Clock and reset domains | The destination clock (`i_clk_dst`): CLK-APB or CLK-AON |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | One library synchronizer per bit | Always | REQ-PARAM-006 |
| MF-02 | Second synchronizer per bit and difference check | `PARA_DUAL_EN` = 1 | REQ-FUNC-030 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Synchronize a bit | `i_d` or `i_d_r` changes | `o_q` follows `i_d`; `o_q_r` follows `i_d_r`, or equals `o_q` with one synchronizer per bit | `PARA_SYNC_STAGES`, one more when metastable | REQ-PARAM-006 |
| MFN-02 | Report a difference | `o_q` and `o_q_r` of a watched bit differ in 4 cycles in a row | `o_err` = 1 from the next cycle for as long as the difference lasts | 5 | REQ-FUNC-030 |
| MFN-03 | Test the check | `i_inj` pulse | the compare of bit 0 is inverted until the check reports | 5 | REQ-FUNC-033 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| u_sync | instance (`m_vlsit_afifo_cell_sync`) | First synchronizer of each bit | `PARA_SYNC_STAGES` flops per bit | `i_d` | `o_q` |
| u_dont_touch_sync_r | instance (`m_vlsit_afifo_cell_sync`) | Second synchronizer of each bit | `PARA_SYNC_STAGES` flops per bit | `i_d_r` | `o_q_r` |
| Difference check | function | Counts the cycles in which a watched bit differs; error in the fourth; one test injection | 2 flops per bit, error, injection | both synchronizers, `i_chk`, `i_inj` | `o_err` |

### 4.2 Block diagram

![m_gpio_sync block diagram](figures/M08_sync_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M08_sync_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 170,
    "gap_v": 110,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "SYNC",
      "(m_gpio_sync)"
    ],
    "block_label": [
      "SYNC",
      "(m_gpio_sync)"
    ],
    "block_row": [
      "m_gpio_sync",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_sync frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "frame_interfaces": [
    "DA",
    "DB",
    "WCH",
    "ERR"
  ],
  "blocks": [
    {
      "key": "SA",
      "label": [
        "u_sync",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 240,
      "row": 0,
      "col": 0,
      "row_name": "u_sync (m_vlsit_afifo_cell_sync)",
      "function": "First synchronizer of each bit.",
      "source": "Section 4.1"
    },
    {
      "key": "SB",
      "label": [
        "u_dont_touch_sync_r",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 240,
      "row": 1,
      "col": 0,
      "row_name": "u_dont_touch_sync_r (m_vlsit_afifo_cell_sync)",
      "function": "Second synchronizer of each bit.",
      "source": "Section 4.1"
    },
    {
      "key": "CHK",
      "label": [
        "Difference check",
        "(function)"
      ],
      "width": 160,
      "row": 1,
      "col": 1,
      "row_name": "Difference check (function)",
      "function": "Reports a watched bit that differs in 4 cycles in a row.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "QA",
      "src": "SA",
      "src_side": "R",
      "dst": "CHK",
      "dst_side": "T"
    },
    {
      "id": "QB",
      "src": "SB",
      "src_side": "R",
      "dst": "CHK",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "DA",
      "block": "SA",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "DA",
        "Asynchronous bits"
      ]
    },
    {
      "id": "DB",
      "block": "SB",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "DB",
        "Asynchronous bits, second branch"
      ]
    },
    {
      "id": "WCH",
      "block": "CHK",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "WCH",
        "Watched bits and test"
      ]
    },
    {
      "id": "ERR",
      "block": "CHK",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "ERR",
        "Error flag"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "QA",
      "name": "First result",
      "category": "custom",
      "active": "u_sync -> Difference check",
      "signals": "o_q"
    },
    {
      "id": "QB",
      "name": "Second result",
      "category": "custom",
      "active": "u_dont_touch_sync_r -> Difference check",
      "signals": "o_q_r"
    },
    {
      "id": "DA",
      "name": "Asynchronous bits",
      "category": "custom",
      "active": "source domain -> u_sync",
      "signals": "i_d"
    },
    {
      "id": "DB",
      "name": "Asynchronous bits, second branch",
      "category": "custom",
      "active": "source domain -> u_dont_touch_sync_r",
      "signals": "i_d"
    },
    {
      "id": "WCH",
      "name": "Watched bits and test",
      "category": "custom",
      "active": "top -> Difference check",
      "signals": "i_chk, i_inj"
    },
    {
      "id": "ERR",
      "name": "Error flag",
      "category": "custom",
      "active": "Difference check -> u_alarm",
      "signals": "o_err"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. m_gpio_sync block diagram. Source: `figures/M08_sync_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_dst | input | 1 | clock | destination clock | N/A: clock | Destination clock and reset | TOP: source signals, u_core or u_aon, u_alarm |
| i_rst_n_dst | input | 1 | reset | destination clock | N/A: input | Destination clock and reset | TOP: source signals, u_core or u_aon, u_alarm |
| i_d | input | PARA_WIDTH | level | async | N/A: input | Asynchronous input bits and the result of both synchronizers (equal with one per bit) | TOP: source signals, u_core or u_aon, u_alarm |
| i_d_r | input | PARA_WIDTH | level | async | N/A: input | Input bits of the second synchronizers: the same signals as `i_d`, except the clear ready flag, which has its own flop (TOP DEC-049); not used with one synchronizer per bit | TOP: as `i_d` |
| o_q | output | PARA_WIDTH | level | destination clock | 0 | Asynchronous input bits and the result of both synchronizers (equal with one per bit) | TOP: source signals, u_core or u_aon, u_alarm |
| o_q_r | output | PARA_WIDTH | level | destination clock | 0 | Asynchronous input bits and the result of both synchronizers (equal with one per bit) | TOP: source signals, u_core or u_aon, u_alarm |
| i_chk | input | PARA_WIDTH | level | destination clock | N/A: input | Difference check: watched bits, one-cycle error injection and the error | TOP: source signals, u_core or u_aon, u_alarm |
| i_inj | input | 1 | pulse | destination clock | N/A: input | Difference check: watched bits, one-cycle error injection and the error | TOP: source signals, u_core or u_aon, u_alarm |
| o_err | output | 1 | level | destination clock | 0 | Difference check: watched bits, one-cycle error injection and the error | TOP: source signals, u_core or u_aon, u_alarm |

### 5.2 Interface groups and protocol

Each bit is an independent level. The users take a new level only when `o_q` and `o_q_r` agree. A watched bit must hold each level longer than one period of `i_clk_dst`; a pin that changes in every cycle can differ 4 times in a row without a fault (TOP ASM-014).

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_WIDTH | 1 | 1 or more | Number of synchronized bits |
| PARA_DUAL_EN | 0 | 0 or 1 | Second synchronizer per bit and the difference check present |
| PARA_SYNC_STAGES | 2 | 2 or 3 | Flops per synchronizer (FEAT-024) |

## 7. FSMs

None: the module holds synchronizers and counters.

## 8. Waveforms

None: the module adds no timing of its own to the waveforms of TOP section 10.3; the cycle numbers are in section 3.

## 9. Registers used

None: the watched pins come from `gpio_sfty_pin` through the top.

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB, CLK-AON | 500 MHz, 100 MHz | 30 levels | XOR, 2-bit compare and an OR over the bits, about 10 levels | Within target |

Area: `PARA_SYNC_STAGES` flops per bit, twice with `PARA_DUAL_EN` = 1, and about 25 gates per bit for the check.

## 11. Reset, errors and corner cases

All flops reset to 0. Metastability can delay one of the two results by one cycle; this gives at most one cycle of difference per input change and never an error (formal SFS-001).

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01, MFN-02 | formal | SFS-001 and SFS-002 with 2 and 3 flops |
| MFN-02, MFN-03 | simulation | `t_sfty_ctrl`, `t_sfty_fault`, `t_sfty_quiet` with random synchronizer delay |
| Instances | netlist review | `u_dont_touch_sync_r` must stay in the netlist (integrator) |

## 13. Open items

None.
