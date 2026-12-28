---
module: "m_gpio_mon"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.1"
---

# M11. m_gpio_mon module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_mon` |
| Parent and instance names | `m_gpio_top` / `gen_sfty.u_mon` |
| Purpose | Computes the expected pad outputs and alternate inputs a second time and compares them with the outputs of `u_pad` (SM-09, SM-17) |
| TOP requirements implemented | REQ-FUNC-031, REQ-FUNC-033 |
| Clock and reset domains | CLK-APB with the reset synchronizer of the copy |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Check of `o_pad_out` and `o_pad_oe` | Always | REQ-FUNC-031 |
| MF-02 | Check of `o_alt0_in` and `o_alt1_in` | `PARA_ALT_CHK_EN` = 1 (level 2) | REQ-FUNC-031 |
| MF-03 | Only the pins of `gpio_sfty_pin` | Always | REQ-FUNC-031 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Report a wrong pad | level or enable of a watched pin differs in 4 cycles in a row | `o_pad_err` pulse | `PARA_SYNC_STAGES` + 5 | REQ-FUNC-031 |
| MFN-02 | Report a wrong alternate input | as above for the alternate inputs | `o_alt_err` pulse | `PARA_SYNC_STAGES` + 5 | REQ-FUNC-031 |
| MFN-03 | Test the check | `i_inj_pad`, `i_inj_alt` | the compare of pin 0 is inverted until the check reports | `PARA_SYNC_STAGES` + 5 | REQ-FUNC-033 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Expected level | function | Selection of the source of each pin with the safe level of one or two paths | selection copy | settings, alternate functions, safe request | Compare |
| Compare | function | Difference per watched pin | none | Expected level, observed pads | u_sync_diff |
| Synchronizer | instance (`m_vlsit_afifo_cell_sync`) | Synchronizes the difference, because the alternate functions and the safe request have no clock | `PARA_SYNC_STAGES` flops per bit | Compare | Filter |
| Filter | function | Error in the fourth cycle in a row; test injection | 2 flops per bit, error | Synchronizer | `o_pad_err`, `o_alt_err` |

### 4.2 Block diagram

![m_gpio_mon block diagram](figures/M11_mon_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M11_mon_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 170,
    "gap_v": 110,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "MON",
      "(m_gpio_mon)"
    ],
    "block_label": [
      "MON",
      "(m_gpio_mon)"
    ],
    "block_row": [
      "m_gpio_mon",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_mon frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "frame_interfaces": [
    "SET",
    "OBS",
    "ERR"
  ],
  "blocks": [
    {
      "key": "EXP",
      "label": [
        "Expected level",
        "(function)"
      ],
      "width": 160,
      "row": 0,
      "col": 0,
      "row_name": "Expected level (function)",
      "function": "Computes the expected level and enable of each pin.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "CMP",
      "label": [
        "Compare",
        "(function)"
      ],
      "width": 140,
      "row": 0,
      "col": 1,
      "row_name": "Compare (function)",
      "function": "Difference of each watched pin.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "SYN",
      "label": [
        "Synchronizer",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 240,
      "row": 1,
      "col": 1,
      "row_name": "Synchronizer (m_vlsit_afifo_cell_sync)",
      "function": "Synchronizes the difference.",
      "source": "Section 4.1"
    },
    {
      "key": "FLT",
      "label": [
        "Filter",
        "(function)"
      ],
      "width": 140,
      "row": 1,
      "col": 0,
      "row_name": "Filter (function)",
      "function": "Error after four cycles in a row.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "XP",
      "src": "EXP",
      "src_side": "R",
      "dst": "CMP",
      "dst_side": "L"
    },
    {
      "id": "DF",
      "src": "CMP",
      "src_side": "B",
      "dst": "SYN",
      "dst_side": "T"
    },
    {
      "id": "DS",
      "src": "SYN",
      "src_side": "L",
      "dst": "FLT",
      "dst_side": "R"
    }
  ],
  "externals": [
    {
      "id": "SET",
      "block": "EXP",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "SET",
        "Settings"
      ]
    },
    {
      "id": "OBS",
      "block": "CMP",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "OBS",
        "Observed pads"
      ]
    },
    {
      "id": "ERR",
      "block": "FLT",
      "side": "L",
      "dir": "out",
      "pos": 0,
      "text": [
        "ERR",
        "Errors"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "XP",
      "name": "Expected values",
      "category": "custom",
      "active": "Expected level -> Compare",
      "signals": "w_exp_out, w_exp_oe"
    },
    {
      "id": "DF",
      "name": "Difference",
      "category": "custom",
      "active": "Compare -> Synchronizer",
      "signals": "w_diff"
    },
    {
      "id": "DS",
      "name": "Synchronized difference",
      "category": "custom",
      "active": "Synchronizer -> Filter",
      "signals": "w_diff_s"
    },
    {
      "id": "SET",
      "name": "Settings",
      "category": "custom",
      "active": "u_core, top -> Expected level",
      "signals": "i_gpio_out, i_gpio_oe, i_alt_sel_nxt, i_alt_idle, i_alt?_out, i_alt?_oe, i_safe_en, i_safe_oe, i_safe_val, i_safe_req, i_safe_hold, i_safe_en_r, i_safe_oe_r, i_safe_val_r, i_safe_hold_r, i_force_n"
    },
    {
      "id": "OBS",
      "name": "Observed pads",
      "category": "custom",
      "active": "u_pad -> Compare",
      "signals": "i_pad_in, i_pad_out, i_pad_oe, i_alt0_in, i_alt1_in"
    },
    {
      "id": "ERR",
      "name": "Errors",
      "category": "custom",
      "active": "Filter -> u_alarm",
      "signals": "o_pad_err, o_alt_err"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. m_gpio_mon block diagram. Source: `figures/M11_mon_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_apb | input | 1 | clock | CLK-APB | N/A: clock | Clock and reset of the copy | u_core, u_pad, alternate functions, u_alarm |
| i_rst_n_apb | input | 1 | reset | CLK-APB | N/A: input | Clock and reset of the copy | u_core, u_pad, alternate functions, u_alarm |
| i_sfty_pin | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Watched pins | u_core, u_pad, alternate functions, u_alarm |
| i_gpio_out | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Settings of the main logic | u_core, u_pad, alternate functions, u_alarm |
| i_gpio_oe | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Settings of the main logic | u_core, u_pad, alternate functions, u_alarm |
| i_alt_sel_nxt | input | LPARA_SEL_W | level | CLK-APB | N/A: input | Settings of the main logic | u_core, u_pad, alternate functions, u_alarm |
| i_alt_idle | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Settings of the main logic | u_core, u_pad, alternate functions, u_alarm |
| i_safe_en | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Settings of the main logic | u_core, u_pad, alternate functions, u_alarm |
| i_safe_oe | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Settings of the main logic | u_core, u_pad, alternate functions, u_alarm |
| i_safe_val | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Settings of the main logic | u_core, u_pad, alternate functions, u_alarm |
| i_alt0_out | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Alternate functions and the sources of the safe level | u_core, u_pad, alternate functions, u_alarm |
| i_alt0_oe | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Alternate functions and the sources of the safe level | u_core, u_pad, alternate functions, u_alarm |
| i_alt1_out | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Alternate functions and the sources of the safe level | u_core, u_pad, alternate functions, u_alarm |
| i_alt1_oe | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Alternate functions and the sources of the safe level | u_core, u_pad, alternate functions, u_alarm |
| i_safe_req | input | 1 | level | async | N/A: input | Alternate functions and the sources of the safe level | u_core, u_pad, alternate functions, u_alarm |
| i_safe_hold | input | 1 | level | CLK-APB | N/A: input | Alternate functions and the sources of the safe level | u_core, u_pad, alternate functions, u_alarm |
| i_force_n | input | 1 | level | CLK-APB | N/A: input | Alternate functions and the sources of the safe level | u_core, u_pad, alternate functions, u_alarm |
| i_safe_en_r | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Second safe path: settings of the lockstep copy and its hold flag | u_core, u_pad, alternate functions, u_alarm |
| i_safe_oe_r | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Second safe path: settings of the lockstep copy and its hold flag | u_core, u_pad, alternate functions, u_alarm |
| i_safe_val_r | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Second safe path: settings of the lockstep copy and its hold flag | u_core, u_pad, alternate functions, u_alarm |
| i_safe_hold_r | input | 1 | level | CLK-APB | N/A: input | Second safe path: settings of the lockstep copy and its hold flag | u_core, u_pad, alternate functions, u_alarm |
| i_pad_in | input | PARA_PIN_NUM | level | async | N/A: input | Observed pads and alternate inputs | u_core, u_pad, alternate functions, u_alarm |
| i_pad_out | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Observed pads and alternate inputs | u_core, u_pad, alternate functions, u_alarm |
| i_pad_oe | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Observed pads and alternate inputs | u_core, u_pad, alternate functions, u_alarm |
| i_alt0_in | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Observed pads and alternate inputs | u_core, u_pad, alternate functions, u_alarm |
| i_alt1_in | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Observed pads and alternate inputs | u_core, u_pad, alternate functions, u_alarm |
| i_inj_pad | input | 1 | pulse | CLK-APB | N/A: input | One-cycle error injection and the errors of the pad and of the alternate inputs | u_core, u_pad, alternate functions, u_alarm |
| i_inj_alt | input | 1 | pulse | CLK-APB | N/A: input | One-cycle error injection and the errors of the pad and of the alternate inputs | u_core, u_pad, alternate functions, u_alarm |
| o_pad_err | output | 1 | level | CLK-APB | 0 | One-cycle error injection and the errors of the pad and of the alternate inputs | u_core, u_pad, alternate functions, u_alarm |
| o_alt_err | output | 1 | level | CLK-APB | 0 | One-cycle error injection and the errors of the pad and of the alternate inputs | u_core, u_pad, alternate functions, u_alarm |

### 5.2 Interface groups and protocol

The settings are those that `u_pad` uses, in the same cycle; the lockstep compares these settings, so both checks together cover the path from the register to the pad. A source without a clock must hold each level of a watched pin for at least 8 APB cycles (TOP ASM-015).

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_PIN_NUM | 8 | 1 to 32 | Number of GPIO pins |
| PARA_ALT_NUM | 2 | 0, 1 or 2 | Number of alternate functions per pin (FEAT-017) |
| PARA_ALT_BOOT_LO | 0 | any 32-bit vector | Reset selection of pins 0 to 15, 2 bits per pin (gpio_alt_sel0) |
| PARA_ALT_BOOT_HI | 0 | any 32-bit vector | Reset selection of pins 16 to 31, 2 bits per pin (gpio_alt_sel1) |
| PARA_ALT_CHK_EN | 0 | 0 or 1 | Check of the alternate inputs and second safe path present (SM-17) |
| PARA_SYNC_STAGES | 2 | 2 or 3 | Flops per synchronizer (FEAT-024) |

## 7. FSMs

None: the module holds a selection copy, synchronizers and counters.

## 8. Waveforms

None: the module adds no timing of its own to the waveforms of TOP section 10.3; the cycle numbers are in section 3.

## 9. Registers used

None: `gpio_sfty_pin` comes from `u_core`.

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB | 500 MHz | 30 levels | Two multiplexers, XOR and the 2-bit filter | Within target |

Area: about 50 gates per pin, more with the alternate input check.

## 11. Reset, errors and corner cases

With two safe paths the expected level follows both, with the priority of `u_pad`. A pin that is not in `gpio_sfty_pin` never raises an error.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01, MFN-02 | simulation | `t_sfty_fault`, `t_sfty_quiet`, `t_sfty_load` |
| MFN-03 | simulation | `t_sfty_ctrl` detectors 6 and 7 |
| Coverage | fault injection | Campaigns FI-03 and FI-07 |

## 13. Open items

None.
