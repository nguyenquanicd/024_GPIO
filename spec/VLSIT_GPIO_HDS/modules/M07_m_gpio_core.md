---
module: "m_gpio_core"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.1"
---

# M07. m_gpio_core module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_core` |
| Parent and instance names | `m_gpio_top` / `u_core`; with a safety level also `gen_sfty.u_dont_touch_core_r` |
| Purpose | Holds all logic of the register clock behind the synchronizers: registers, pin control, capture and the version and configuration constants. It has one clock and no synchronizer, so it can be built twice for the lockstep compare |
| TOP requirements implemented | REQ-REG-001, REQ-REG-002, REQ-PARAM-004, REQ-PARAM-007, REQ-FUNC-027, REQ-FUNC-030 |
| Clock and reset domains | CLK-APB (`i_clk_apb`) with RST-APB; the copy uses the reset of `u_dcls_core` |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Register block, pin control and capture in one module | Always; capture when `PARA_CAP_EN` = 1 | REQ-REG-001, REQ-FUNC-027 |
| MF-02 | Agreement of the two synchronizer results | `PARA_DUAL_EN` = 1 | REQ-FUNC-030 |
| MF-03 | Version and configuration constants from tie cells | Always | REQ-REG-002, REQ-PARAM-004 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Take a new synchronized level | both results equal, or `PARA_DUAL_EN` = 0 | the new level is used; otherwise the old one stays | 0 | REQ-FUNC-030 |
| MFN-02 | Report the safe release event | write to `gpio_safe_rel` | one-cycle pulse to `u_pad` | 1 | REQ-FUNC-024 |
| MFN-03 | Report the hardware configuration | constant | `gpio_hwcfg` shows the options really built and the safety level | 0 | REQ-REG-002, REQ-PARAM-007 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Agreement | function | New level when both results agree, else the old level; a pass-through with one synchronizer | one flop per synchronized bit when `PARA_DUAL_EN` = 1 | `i_sync`, `i_sync_r` | u_ctrl, u_cap |
| u_csr | instance (`m_vlsit_csr_gpio`) | Generated register block | all registers | APB, status from u_ctrl and u_cap | register fields |
| u_ctrl | instance (`m_gpio_ctrl`) | Pin logic of the register clock (M02) | see M02 | u_csr, Agreement | pads, interrupts, DMA |
| u_cap | instance (`m_gpio_cap`) | Capture (M03), only with `PARA_CAP_EN` = 1 | see M03 | u_ctrl, Agreement | capture DMA, status |
| u_dont_touch_tie_* | instance (`m_vlsit_tie`) | Version and configuration constants | none | constants | u_csr |

### 4.2 Block diagram

![m_gpio_core block diagram](figures/M07_core_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M07_core_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 170,
    "gap_v": 110,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "CORE",
      "(m_gpio_core)"
    ],
    "block_label": [
      "CORE",
      "(m_gpio_core)"
    ],
    "block_row": [
      "m_gpio_core",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_core frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "frame_interfaces": [
    "SYNC",
    "APB",
    "OUT",
    "CDMA"
  ],
  "blocks": [
    {
      "key": "AGR",
      "label": [
        "Agreement",
        "(function)"
      ],
      "width": 140,
      "row": 1,
      "col": 0,
      "row_name": "Agreement (function)",
      "function": "Takes a new synchronized level only when both synchronizers show it.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "TIE",
      "label": [
        "u_dont_touch_tie_*",
        "(m_vlsit_tie)"
      ],
      "width": 180,
      "row": 0,
      "col": 0,
      "row_name": "u_dont_touch_tie_* (m_vlsit_tie)",
      "function": "Constants of the version and configuration registers.",
      "source": "Section 4.1"
    },
    {
      "key": "CSR",
      "label": [
        "u_csr",
        "(m_vlsit_csr_gpio)"
      ],
      "width": 180,
      "row": 0,
      "col": 1,
      "row_name": "u_csr (m_vlsit_csr_gpio)",
      "function": "Generated register block.",
      "source": "Section 4.1"
    },
    {
      "key": "CTRL",
      "label": [
        "u_ctrl",
        "(m_gpio_ctrl)"
      ],
      "width": 140,
      "row": 1,
      "col": 1,
      "row_name": "u_ctrl (m_gpio_ctrl)",
      "function": "Pin logic of the register clock.",
      "source": "Section 4.1"
    },
    {
      "key": "CAP",
      "label": [
        "u_cap",
        "(m_gpio_cap)"
      ],
      "width": 140,
      "row": 1,
      "col": 2,
      "row_name": "u_cap (m_gpio_cap)",
      "function": "Optional parallel capture.",
      "source": "Section 4.1"
    }
  ],
  "connectors": [
    {
      "id": "VER",
      "src": "TIE",
      "src_side": "R",
      "dst": "CSR",
      "dst_side": "L"
    },
    {
      "id": "FLD",
      "src": "CSR",
      "src_side": "B",
      "dst": "CTRL",
      "dst_side": "T"
    },
    {
      "id": "LVL",
      "src": "AGR",
      "src_side": "R",
      "dst": "CTRL",
      "dst_side": "L"
    },
    {
      "id": "CDAT",
      "src": "CTRL",
      "src_side": "R",
      "dst": "CAP",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "SYNC",
      "block": "AGR",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "SYNC",
        "Synchronizer results"
      ]
    },
    {
      "id": "APB",
      "block": "CSR",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "APB",
        "APB access behind the bus logic"
      ]
    },
    {
      "id": "OUT",
      "block": "CTRL",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "OUT",
        "Pads, interrupts, events and DMA"
      ]
    },
    {
      "id": "CDMA",
      "block": "CAP",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "CDMA",
        "Capture DMA"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "VER",
      "name": "Constants",
      "category": "custom",
      "active": "u_dont_touch_tie_* -> u_csr",
      "signals": "version, configuration"
    },
    {
      "id": "FLD",
      "name": "Register fields and status",
      "category": "custom",
      "active": "u_csr -> u_ctrl",
      "signals": "fields, events"
    },
    {
      "id": "LVL",
      "name": "Agreed levels",
      "category": "custom",
      "active": "Agreement -> u_ctrl",
      "signals": "w_sync_s"
    },
    {
      "id": "CDAT",
      "name": "Capture data",
      "category": "custom",
      "active": "u_ctrl -> u_cap",
      "signals": "w_in_apb"
    },
    {
      "id": "SYNC",
      "name": "Synchronizer results",
      "category": "custom",
      "active": "u_sync_apb -> u_core",
      "signals": "i_sync, i_sync_r"
    },
    {
      "id": "APB",
      "name": "APB access behind the bus logic",
      "category": "custom",
      "active": "u_bus -> u_core",
      "signals": "i_csr_psel"
    },
    {
      "id": "OUT",
      "name": "Pads, interrupts, events and DMA",
      "category": "custom",
      "active": "u_core -> top, u_pad",
      "signals": "o_gpio_out, o_gpio_oe, o_int_gpio, o_int_pin, o_int_sys, o_dma_cap_req, o_dma_out_req, o_dma_pin_req"
    },
    {
      "id": "CDMA",
      "name": "Capture DMA",
      "category": "custom",
      "active": "u_core -> DMA",
      "signals": "o_dma_cap_req"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. m_gpio_core block diagram. Source: `figures/M07_core_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_apb | input | 1 | clock | CLK-APB | N/A: clock | Clock and reset | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_rst_n_apb | input | 1 | reset | CLK-APB | N/A: input | Clock and reset | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_csr_psel | input | 1 | level | CLK-APB | N/A: input | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_apb_penable | input | 1 | level | CLK-APB | N/A: input | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_apb_pwrite | input | 1 | level | CLK-APB | N/A: input | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_apb_paddr | input | 16 | level | CLK-APB | N/A: input | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_apb_pwdata | input | 32 | level | CLK-APB | N/A: input | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_apb_pstrb | input | 4 | level | CLK-APB | N/A: input | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_apb_pprot | input | 3 | level | CLK-APB | N/A: input | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_ctrl_protect_en | input | 1 | level | CLK-APB | N/A: input | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_ctrl_slverr_en | input | 1 | level | CLK-APB | N/A: input | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_csr_pready | output | 1 | level | CLK-APB | 0 | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_csr_pslverr | output | 1 | level | CLK-APB | 0 | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_csr_prdata | output | 32 | level | CLK-APB | 0 | APB access from u_bus and its response | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_par_inj | output | 1 | pulse | CLK-APB | 0 | Bus parity injection, event and status | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_par_err_evt | input | 1 | pulse | CLK-APB | N/A: input | Bus parity injection, event and status | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_par_sts_addr | input | 16 | level | CLK-APB | N/A: input | Bus parity injection, event and status | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_par_sts_src | input | LPARA_SRC_W | level | CLK-APB | N/A: input | Bus parity injection, event and status | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_pad_dir | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Direct pad level and the synchronized bundle {strobe, clear ready, clear acknowledge, wake status, level valid, level, pad level}, with the result of the second synchronizers and the watched bits | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_sync | input | LPARA_SYNC_W | level | CLK-APB | N/A: input | Direct pad level and the synchronized bundle {strobe, clear ready, clear acknowledge, wake status, level valid, level, pad level}, with the result of the second synchronizers and the watched bits | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_sync_r | input | LPARA_SYNC_W | level | CLK-APB | N/A: input | Direct pad level and the synchronized bundle {strobe, clear ready, clear acknowledge, wake status, level valid, level, pad level}, with the result of the second synchronizers and the watched bits | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_sync_chk | output | LPARA_SYNC_W | level | CLK-APB | 0 | Direct pad level and the synchronized bundle {strobe, clear ready, clear acknowledge, wake status, level valid, level, pad level}, with the result of the second synchronizers and the watched bits | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_lvl_cfg | output | LPARA_LVLCFG_W | level | CLK-APB | 0 | Settings to the always-on domain: {debounce length, prescale, debounce enable} and {clear mask, clear request, both, fall, enable} | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_wake_cfg | output | LPARA_WKCFG_W | level | CLK-APB | 0 | Settings to the always-on domain: {debounce length, prescale, debounce enable} and {clear mask, clear request, both, fall, enable} | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_gpio_out | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_gpio_oe | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_alt_sel_nxt | output | 2*PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_alt_idle | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_pad_sync | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_safe_en | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_safe_oe | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_safe_val | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_safe_latch | output | 1 | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_safe_rel_we | output | 1 | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_ochk_en | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_ochk_presc | output | 8 | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_ochk_len | output | 4 | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_cchk_en | output | 1 | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_cchk_inj | output | 1 | pulse | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_reg_oe | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_reg_od | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_reg_safe_en | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_reg_safe_oe | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_reg_safe_val | output | PARA_PIN_NUM | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_cfg_upd | output | 8 | level | CLK-APB | 0 | Pad values, selection and settings to u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_safe_req_s | input | 1 | level | CLK-APB | N/A: input | Status and events of u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_safe_hold | input | 1 | level | CLK-APB | N/A: input | Status and events of u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_safe_evt | input | 1 | pulse | CLK-APB | N/A: input | Status and events of u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_ochk_set | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Status and events of u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_ochk_evt | input | 1 | pulse | CLK-APB | N/A: input | Status and events of u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_cfg_err_evt | input | 1 | pulse | CLK-APB | N/A: input | Status and events of u_pad | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_alarm_sts | input | LPARA_DET_NUM | level | CLK-APB | N/A: input | Safety: alarm status, watched pins, clear and injection pulses per detector | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_run_apb | input | 1 | level | CLK-APB | N/A: input | Safety: alarm status, watched pins, clear and injection pulses per detector | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_run_aon | input | 1 | level | CLK-APB | N/A: input | Safety: alarm status, watched pins, clear and injection pulses per detector | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_busy | input | 1 | level | CLK-APB | N/A: input | Safety: alarm status, watched pins, clear and injection pulses per detector | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_sfty_pin | output | PARA_PIN_NUM | level | CLK-APB | 0 | Safety: alarm status, watched pins, clear and injection pulses per detector | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_sfty_clr | output | LPARA_DET_NUM | level | CLK-APB | 0 | Safety: alarm status, watched pins, clear and injection pulses per detector | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_sfty_inj | output | LPARA_DET_NUM | pulse | CLK-APB | 0 | Safety: alarm status, watched pins, clear and injection pulses per detector | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_int_gpio | output | 1 | level | CLK-APB | 0 | Interrupts and events | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_int_pin | output | PARA_PIN_NUM | level | CLK-APB | 0 | Interrupts and events | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_int_sys | output | 1 | level | CLK-APB | 0 | Interrupts and events | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_evt_pin | output | PARA_PIN_NUM | level | CLK-APB | 0 | Interrupts and events | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_dma_cap_req | output | 1 | level | CLK-APB | 0 | DMA handshakes | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_dma_cap_ack | input | 1 | level | CLK-APB | N/A: input | DMA handshakes | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_dout_trig | input | 1 | level | CLK-APB | N/A: input | DMA handshakes | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_dma_out_req | output | 1 | level | CLK-APB | 0 | DMA handshakes | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_dma_out_ack | input | 1 | level | CLK-APB | N/A: input | DMA handshakes | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| o_dma_pin_req | output | 2 | level | CLK-APB | 0 | DMA handshakes | TOP 5.2: u_bus, u_pad, u_sync_apb or port |
| i_dma_pin_ack | input | 2 | level | CLK-APB | N/A: input | DMA handshakes | TOP 5.2: u_bus, u_pad, u_sync_apb or port |

### 5.2 Interface groups and protocol

The ports are the ports of `u_csr`, `u_ctrl` and `u_cap` that leave the core. With `PARA_DUAL_EN` = 0 `i_sync_r` equals `i_sync`. The copy gets every input two cycles late from `u_dcls_core` and drives only the comparator, and with level 2 the second safe path.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_PIN_NUM | 8 | 1 to 32 | Number of GPIO pins |
| PARA_CNT_EN | 1 | 0 or 1 | Edge counters present (FEAT-008) |
| PARA_DBNC_EN | 1 | 0 or 1 | Programmable debounce present (FEAT-009) |
| PARA_WAKE_EN | 1 | 0 or 1 | Always-on wake-up present (FEAT-010) |
| PARA_EVT_EN | 1 | 0 or 1 | Event outputs present (FEAT-011) |
| PARA_PM_NUM | 2 | 0 to 2 | Number of pattern-match units (FEAT-012) |
| PARA_CAP_EN | 1 | 0 or 1 | Parallel capture present (FEAT-013) |
| PARA_CAP_W | 8 | 8 or 16 | Capture word width |
| PARA_CAP_DEPTH | 4 | 2, 4, 8 or 16 | Capture buffer depth |
| PARA_CAP_LSB | 0 | 0 to PARA_PIN_NUM - PARA_CAP_W | Lowest captured pin |
| PARA_DOUT_EN | 1 | 0 or 1 | Output DMA requester present (FEAT-014) |
| PARA_PDMA_NUM | 2 | 0 to 2 | Number of pin DMA requesters (FEAT-015) |
| PARA_LOCK_EN | 1 | 0 or 1 | Register lock present (FEAT-016) |
| PARA_ALT_NUM | 2 | 0 to 2 | Number of alternate functions per pin (FEAT-017) |
| PARA_OE_BOOT | 0 | any 32-bit vector | Boot value of gpio_oe and reset value of the pad enables (FEAT-018) |
| PARA_OUT_BOOT | 0 | any 32-bit vector | Boot value of gpio_out and reset value of the pad data (FEAT-018) |
| PARA_OD_BOOT | 0 | any 32-bit vector | Boot value of gpio_od (FEAT-018) |
| PARA_ALT_BOOT_LO | 0 | any 32-bit vector | Boot selection of pins 0 to 15, 2 bits per pin (FEAT-018) |
| PARA_ALT_BOOT_HI | 0 | any 32-bit vector | Boot selection of pins 16 to 31, 2 bits per pin (FEAT-018) |
| PARA_IRQ_PINS | 32'hFFFF_FFFF | any 32-bit vector; default all pins | Pins with interrupt logic, bit i for pin i (FEAT-019) |
| PARA_DBNC_PINS | 32'hFFFF_FFFF | any 32-bit vector; default all pins | Pins with a debounce counter, bit i for pin i (FEAT-019) |
| PARA_CNT_PINS | 32'hFFFF_FFFF | any 32-bit vector; default all pins | Pins with an edge counter incrementer, bit i for pin i (FEAT-019) |
| PARA_SAFE_EN | 1 | 0 or 1 | Safe-state override present (FEAT-020) |
| PARA_OCHK_EN | 1 | 0 or 1 | Output loopback check present (FEAT-021) |
| PARA_APB_PAR_EN | 1 | 0 or 1 | APB5 interface parity present (FEAT-022) |
| PARA_CFG_CHK_EN | 1 | 0 or 1 | Configuration parity check present (FEAT-023) |
| PARA_ASIL_TARGET | 0 | 0, 1 (ASIL B) or 2 (ASIL D) | Safety level: no added mechanism, ASIL B or ASIL D |
| PARA_SYNC_STAGES | 2 | 2 or 3 | Flops per synchronizer (FEAT-024) |

## 7. FSMs

None: the FSMs hs and lock are in the child modules.

## 8. Waveforms

None: the module adds no timing of its own to the waveforms of TOP section 10.3; the cycle numbers are in section 3.

## 9. Registers used

All registers of the workbook, through `u_csr`.

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB | 500 MHz | 30 levels | See TOP 13.2; the agreement adds two gates to the event path | Within target |

Area: the sum of M02, M03 and the register block; one flop and three gates per synchronized bit for the agreement.

## 11. Reset, errors and corner cases

The agreement flops reset to 0, as the synchronizers do. A bit on which the two synchronizers stay different keeps its old level, and `m_gpio_sync` reports the difference after 4 cycles.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| Restructure | simulation | Old and new RTL give the same outputs in every cycle at level 0 (85 runs) |
| MFN-01 | formal | SFS-001, SFS-002, VLD-001 and the wake clear proofs with doubled synchronizers |
| Lockstep | simulation, fault injection | `t_sfty_fault`, `t_sfty_quiet`, campaign FI-01 |

## 13. Open items

None.
