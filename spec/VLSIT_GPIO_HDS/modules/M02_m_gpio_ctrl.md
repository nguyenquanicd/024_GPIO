---
module: "m_gpio_ctrl"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.1"
---

# M02. m_gpio_ctrl module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_ctrl` |
| Parent and instance names | `m_gpio_top` / `u_ctrl` |
| Purpose | All register-clock pin logic: readback, event detection, pin and system interrupts, output drive with open-drain and lock, edge counters, pattern match, event outputs, wake clear request, output DMA and pin DMA control |
| TOP requirements implemented | REQ-FUNC-001 to REQ-FUNC-004, REQ-FUNC-006 to REQ-FUNC-011, REQ-FUNC-014, REQ-FUNC-015, REQ-FUNC-018 to REQ-FUNC-020, REQ-PARAM-004 (interrupt and counter pins), REQ-PARAM-005, REQ-PARAM-006, REQ-IF-004, REQ-IF-005, REQ-RESET-002 |
| Clock and reset domains | CLK-APB with RST-APB; inputs from CLK-AON and the pads arrive synchronized by the bank `u_sync_apb` of the top (CDC-001, CDC-003, CDC-006) |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Readback with selectable synchronizer | Always | REQ-FUNC-004 |
| MF-02 | Edge, both-edge and level event detection | Always | REQ-FUNC-006 |
| MF-03 | Pin interrupts with detect enable, mask, status and injection; system interrupts | Always | REQ-FUNC-007 to REQ-FUNC-010 |
| MF-04 | Output data with set, clear, toggle and masked write; open-drain | Always | REQ-FUNC-001 to REQ-FUNC-003 |
| MF-05 | Configuration lock with key | PARA_LOCK_EN = 1 | REQ-FUNC-020 |
| MF-06 | Edge counters | PARA_CNT_EN = 1 | REQ-FUNC-011 |
| MF-07 | Pattern-match units | PARA_PM_NUM >= 1 | REQ-FUNC-015 |
| MF-08 | Event outputs | PARA_EVT_EN = 1 | REQ-FUNC-014 |
| MF-09 | Output DMA and pin DMA control | PARA_DOUT_EN = 1, PARA_PDMA_NUM >= 1 | REQ-FUNC-018, REQ-FUNC-019 |
| MF-10 | Wake clear request | PARA_WAKE_EN = 1 | REQ-FUNC-013 |
| MF-11 | Boot load of the pad configuration fields | Always (values from the boot parameters) | REQ-PARAM-005 |
| MF-12 | Lock-filtered pad selection and safe settings to `m_gpio_pad` | Always | REQ-FUNC-020, REQ-FUNC-021, REQ-FUNC-023 |
| MF-13 | System events of the safety mechanisms | PARA_SAFE_EN, PARA_OCHK_EN, PARA_APB_PAR_EN, PARA_CFG_CHK_EN | REQ-FUNC-024 to REQ-FUNC-026, REQ-IF-006 |
| MF-14 | Safety key, pin selection, clear and injection requests | PARA_ASIL_TARGET >= 1 | REQ-FUNC-033 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Drive GPIO pad values | Field change of `gpio_oe`, `gpio_out`, `gpio_od` | `o_gpio_out`, `o_gpio_oe` (to `m_gpio_pad`) | 1 | REQ-FUNC-001, REQ-FUNC-003 |
| MFN-02 | Atomic and masked output update | Write event of `gpio_out_set`, `_clr`, `_tgl`, `gpio_dout_data` | `gpio_out` loaded | 1 after the event | REQ-FUNC-002 |
| MFN-03 | Readback | Pad change | `gpio_in` | 3 or 1 | REQ-FUNC-004 |
| MFN-04 | Pin interrupt | Pin event with detect enable, or injection edge | Raw bit, status, `o_int_pin`, `o_int_gpio` | 1 to raw, +1 to outputs | REQ-FUNC-006 to REQ-FUNC-009 |
| MFN-05 | System interrupt | Capture, match, lock or missed-trigger event | `gpio_sraw` bit, `o_int_sys` | 1, +1 | REQ-FUNC-010 |
| MFN-06 | Count edges | Selected edge with counter enabled | `gpio_ecnt_i` + 1 | 1 | REQ-FUNC-011 |
| MFN-07 | Event output | Selected edge, or a level trigger becoming active, with event enable | `o_evt_pin` pulse | 1 | REQ-FUNC-014 |
| MFN-08 | Pattern match | Match condition becomes true | `gpio_pm_sts`, `gpio_sraw.pm0` or `pm1` | 1 | REQ-FUNC-015 |
| MFN-09 | Output DMA | Free-running or `i_dout_trig` | `o_dma_out_req`; data applied by MFN-02 | 1 | REQ-FUNC-018 |
| MFN-10 | Pin DMA | Selected edge of the selected pin | `o_dma_pin_req` | 2 | REQ-FUNC-019 |
| MFN-11 | Lock | Key write then lock-set write | `gpio_lock_sts`; locked bits restored and pads unchanged on violation | 1 | REQ-FUNC-020 |
| MFN-12 | Wake clear request | Write event of `gpio_wake_clr` | Request toggle with mask | 1 | REQ-FUNC-013 |
| MFN-13 | Boot load | First cycle after RST-APB release (`reg_boot_pend` = 1) | `gpio_oe`, `gpio_out`, `gpio_od`, `gpio_alt_sel0`, `gpio_alt_sel1` loaded with the boot values; pads unchanged | 1 | REQ-PARAM-005 |
| MFN-14 | Safety events | rising edge of `i_safe_req_s`, `i_ochk_evt`, `i_par_err_evt`, `i_cfg_err_evt` | `gpio_sraw.safe`, `.ochk`, `.par_err`, `.cfg_err` | 1 | REQ-FUNC-024 to REQ-FUNC-026, REQ-IF-006 |
| MFN-15 | Safety key | Write of 0x5AFEC0DE to `gpio_sfty_key` | The next access may write `gpio_sfty_pin`, `gpio_sfty_clr` or `gpio_sfty_inj`; any access disarms the key | 1 after the write event | REQ-FUNC-033 |
| MFN-16 | Refuse a write without the key | Write event of `gpio_sfty_pin` while the key is not armed | Old selection loaded back, no request | 2 | REQ-FUNC-033 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Event detect | function | Keeps the previous synchronized level; while valid, forms rising, falling, both-edge and level events per the trigger type; the first valid cycle loads the previous level without an event; drives `o_evt_pin` (registered) for enabled pins, with one pulse per edge or level activation (DEC-025); pins outside `LPARA_IRQ_PINS` give no interrupt event | `reg_lvl_d` (PARA_PIN_NUM), `reg_lvl_evt_d` (PARA_PIN_NUM), `reg_evt_pin` (PARA_PIN_NUM) | u_sync_lvl, trigger fields | Interrupts, Count and match, DMA control, `o_evt_pin` |
| Interrupts | function | Pin raw set from detected events (detect enable) and injection rising edges; status = raw AND enable; registered `o_int_pin` and OR into `o_int_gpio`; system raw set from capture, match, lock, missed-trigger and safety events (rising edge of `i_safe_req_s`, `i_ochk_evt`, `i_par_err_evt`, `i_cfg_err_evt`) and injection, limited to the bits of present options by `LPARA_SYS_PRES` (DEC-026), `o_int_sys`; raw, injection and `o_int_pin` logic exist only for pins of `LPARA_IRQ_PINS` | `reg_inj_d` (32 + 12), `reg_int_pin` (PARA_PIN_NUM), `reg_int_sys` (1), `reg_safe_req_d` (1), `reg_safe_evt` (1) | Event detect, Count and match, DMA control, Output and lock, `i_cap_ovf`, `i_cap_err` | u_csr hardware loads, `o_int_*` |
| Wake clear | function | On a write event of `gpio_wake_clr` with no request in flight, stores the mask and toggles the request; a write event before the synchronized acknowledge toggle returns is ignored and not kept (TOP DEC-028), and so is a write event while the synchronized clear ready flag is 0 after a reset of either domain (TOP DEC-029) | `reg_clr_mask` (PARA_PIN_NUM), `reg_req_tgl` (1) | synchronized acknowledge and ready, write events | `o_clr_req_tgl`, `o_clr_mask` |
| Count and match | function | Per-pin 32-bit increment loaded into `gpio_ecnt_i` for pins of `LPARA_CNT_PINS` only (other counters get no load enable); per unit, masked compare with AND or OR and a registered match with rising-edge event | `reg_pm_match` (PARA_PM_NUM) | Event detect, count and pattern fields | u_csr hardware loads and status, Interrupts |
| DMA control | function | Output DMA pending flag (free running or per trigger) and pin DMA pending flags from the selected pin edge; flags a trigger or edge that finds the flag set | `reg_dout_pend` (1), `reg_pd_pend` (PARA_PDMA_NUM) | Event detect, `i_dout_trig`, DMA fields, u_hs_dma | u_hs_dma, Interrupts |
| u_hs_dma | instance (`m_gpio_hs`) | Four-phase requesters: output DMA and pin DMA channels (generate loop) | FSM hs per instance | DMA control, acknowledges | requests, DMA control |
| Output and lock | function | Readback: per pin `reg_in` takes the synchronized level (`gpio_sync_en` = 1) or the direct pad level (`gpio_sync_en` = 0, one flop, lowest latency, DEC-019); at a safety level the flop of the direct level is in `u_pad`, outside the lockstep. Output: Merges set, clear, toggle and masked data write events into a `gpio_out` hardware load; one-shot `reg_boot_pend` (reset 1) loads the boot values into `gpio_oe`, `gpio_out`, `gpio_od`, `gpio_alt_sel0` and `gpio_alt_sel1` in the first cycle after reset (MFN-13); FSM lock with locked-pin and locked-value registers for `gpio_oe`, `gpio_od`, the pad selection and the three safe settings; reloads a locked field one cycle after a write changes it and drives the lock-filtered values (`o_alt_sel_nxt`, `o_safe_en`, `o_safe_oe`, `o_safe_val`) so the pads never see the undone value; GPIO pad flops `reg_pad_out` = out AND NOT od, `reg_pad_oe` = oe_eff AND NOT (od_eff AND out), reset to the boot values; `o_cfg_upd` per protected register = its write event OR hardware load | `reg_boot_pend` (1), `reg_lock_st` (1), `reg_lock_pin`, `reg_lock_oe`, `reg_lock_od`, `reg_lock_safe_en`, `reg_lock_safe_oe`, `reg_lock_safe_val` (PARA_PIN_NUM each), `reg_lock_alt` (2 x PARA_PIN_NUM), `reg_pad_out`, `reg_pad_oe` (PARA_PIN_NUM each) | write events, output, selection and safe fields | u_csr hardware loads, `o_gpio_*`, `o_alt_sel_nxt`, `o_safe_*`, `o_cfg_upd`, Interrupts |
| Safety control | function | Key flag, armed by a valid key write and cleared by the next access; copy of the pin selection with the load of the old value after a write without the key; one-cycle clear and injection requests, one bit per detector | `reg_key_ok`, pin selection copy, requests | write events, `i_gpio_sfty_*` | `o_sfty_pin`, `o_sfty_clr`, `o_sfty_inj` |

Priority: a hardware set of a raw bit wins over a same-cycle software clear (one field per pin, DEC-007); a counter increment wins over a same-cycle clear (WF-009). Write events are decoded from `i_reg_wr_en` and `i_reg_wr_addr`; the FSM lock leaves ENUM_ST_LOCK_ARMED on any read or write event except a valid key write.

### 4.2 Block diagram

![m_gpio_ctrl block diagram](figures/M02_ctrl_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M02_ctrl_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "CTRL",
      "(m_gpio_ctrl)"
    ],
    "block_label": [
      "CTRL",
      "(m_gpio_ctrl)"
    ],
    "block_row": [
      "m_gpio_ctrl",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_ctrl frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "frame_interfaces": [
    "LVL",
    "CREQ",
    "PADI",
    "FLD",
    "EVT",
    "INT",
    "DMA",
    "RBO",
    "PADO"
  ],
  "blocks": [
    {
      "key": "LSYN",
      "label": [
        "u_sync_lvl",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 280,
      "row": 0,
      "col": 0,
      "row_name": "u_sync_lvl (m_vlsit_afifo_cell_sync)",
      "function": "Synchronizes the filtered levels, the valid flag, the wake status and the clear acknowledge toggle from the always-on clock.",
      "source": "Section 4.1"
    },
    {
      "key": "INP",
      "label": [
        "Event detect",
        "(function)"
      ],
      "width": 140,
      "row": 0,
      "col": 1,
      "row_name": "Event detect (function)",
      "function": "Builds the per-pin rising, falling, both-edge and level events from the synchronized levels and drives the event output pulses.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "IRQ",
      "label": [
        "Interrupts",
        "(function)"
      ],
      "width": 120,
      "row": 0,
      "col": 2,
      "row_name": "Interrupts (function)",
      "function": "Sets the pin and system raw bits from events and injection, masks them and drives the interrupt outputs.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "WCLR",
      "label": [
        "Wake clear",
        "(function)"
      ],
      "width": 120,
      "row": 1,
      "col": 0,
      "row_name": "Wake clear (function)",
      "function": "Starts the wake clear request toggle on a clear write and holds the bundled mask until the acknowledge returns.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "CPM",
      "label": [
        "Count and match",
        "(function)"
      ],
      "width": 160,
      "row": 1,
      "col": 1,
      "row_name": "Count and match (function)",
      "function": "Increments the per-pin edge counts and compares the masked pin levels with the programmed patterns.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "DMAC",
      "label": [
        "DMA control",
        "(function)"
      ],
      "width": 120,
      "row": 1,
      "col": 2,
      "row_name": "DMA control (function)",
      "function": "Turns output triggers and pin edges into pending requests, applies DMA output writes and flags missed triggers.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "HS",
      "label": [
        "u_hs_dma",
        "(m_gpio_hs)"
      ],
      "width": 120,
      "row": 1,
      "col": 3,
      "row_name": "u_hs_dma (m_gpio_hs)",
      "function": "Four-phase handshake requesters of the output DMA and of the pin DMA channels.",
      "source": "Section 4.1"
    },
    {
      "key": "RSYN",
      "label": [
        "u_sync_rb",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 280,
      "row": 2,
      "col": 0,
      "row_name": "u_sync_rb (m_vlsit_afifo_cell_sync)",
      "function": "Two-flop synchronizer per pin from the pad to the register clock for readback.",
      "source": "Section 4.1"
    },
    {
      "key": "RB",
      "label": [
        "Readback",
        "(function)"
      ],
      "width": 120,
      "row": 2,
      "col": 1,
      "row_name": "Readback (function)",
      "function": "Selects the synchronized or the direct sample per pin and registers the input levels.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "OUTL",
      "label": [
        "Output and lock",
        "(function)"
      ],
      "width": 160,
      "row": 2,
      "col": 2,
      "row_name": "Output and lock (function)",
      "function": "Builds the GPIO pad values, applies the boot load and the lock, and passes the lock-filtered pad selection and safe settings to u_pad.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "LV",
      "src": "LSYN",
      "src_side": "R",
      "dst": "INP",
      "dst_side": "L"
    },
    {
      "id": "ACK",
      "src": "LSYN",
      "src_side": "B",
      "dst": "WCLR",
      "dst_side": "T"
    },
    {
      "id": "EVI",
      "src": "INP",
      "src_side": "R",
      "dst": "IRQ",
      "dst_side": "L"
    },
    {
      "id": "EVC",
      "src": "INP",
      "src_side": "B",
      "dst": "CPM",
      "dst_side": "T"
    },
    {
      "id": "TRG",
      "src": "INP",
      "src_side": "B",
      "dst": "DMAC",
      "dst_side": "T"
    },
    {
      "id": "CMEV",
      "src": "CPM",
      "src_side": "R",
      "dst": "IRQ",
      "dst_side": "B"
    },
    {
      "id": "MISS",
      "src": "DMAC",
      "src_side": "T",
      "dst": "IRQ",
      "dst_side": "B"
    },
    {
      "id": "PEND",
      "src": "DMAC",
      "src_side": "R",
      "dst": "HS",
      "dst_side": "L"
    },
    {
      "id": "RSY",
      "src": "RSYN",
      "src_side": "R",
      "dst": "RB",
      "dst_side": "L"
    },
    {
      "id": "LKV",
      "src": "OUTL",
      "src_side": "R",
      "dst": "IRQ",
      "dst_side": "R"
    }
  ],
  "externals": [
    {
      "id": "LVL",
      "block": "LSYN",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "LVL",
        "i_lvl_aon"
      ]
    },
    {
      "id": "CREQ",
      "block": "WCLR",
      "side": "L",
      "dir": "out",
      "pos": 0,
      "text": [
        "CREQ",
        "o_clr_*"
      ]
    },
    {
      "id": "PADI",
      "block": "RSYN",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "i_pad_in"
      ]
    },
    {
      "id": "FLD",
      "block": "INP",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "FLD",
        "i_reg_*"
      ]
    },
    {
      "id": "EVT",
      "block": "INP",
      "side": "T",
      "dir": "out",
      "pos": 1,
      "text": [
        "o_evt_pin"
      ]
    },
    {
      "id": "INT",
      "block": "IRQ",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "INT",
        "o_int_*"
      ]
    },
    {
      "id": "DMA",
      "block": "HS",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "DMA",
        "*_dma_*"
      ]
    },
    {
      "id": "RBO",
      "block": "RB",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "RBO",
        "o_in_*"
      ]
    },
    {
      "id": "PADO",
      "block": "OUTL",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "PADO",
        "o_gpio_*, o_safe_*"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "LVL",
      "name": "Always-on levels and wake status",
      "category": "custom",
      "active": "u_aon -> u_ctrl",
      "signals": "i_lvl_aon, i_vld_aon, i_wake_sts, i_clr_ack_tgl, i_clr_rdy"
    },
    {
      "id": "CREQ",
      "name": "Wake clear request",
      "category": "custom",
      "active": "u_ctrl -> u_aon",
      "signals": "o_clr_req_tgl, o_clr_mask"
    },
    {
      "id": "PADI",
      "name": "Pad inputs",
      "category": "custom",
      "active": "pad ring -> u_ctrl",
      "signals": "i_pad_in"
    },
    {
      "id": "FLD",
      "name": "Register fields and events",
      "category": "custom",
      "active": "u_csr -> u_ctrl",
      "signals": "i_reg_wr_en, i_reg_wr_addr, i_reg_rd_en, and every control field of section 9 of this file"
    },
    {
      "id": "EVT",
      "name": "Event outputs",
      "category": "custom",
      "active": "u_ctrl -> event fabric",
      "signals": "o_evt_pin"
    },
    {
      "id": "INT",
      "name": "Interrupts",
      "category": "custom",
      "active": "u_ctrl -> interrupt controller",
      "signals": "o_int_gpio, o_int_pin, o_int_sys"
    },
    {
      "id": "DMA",
      "name": "Output and pin DMA handshakes",
      "category": "handshake",
      "active": "u_ctrl -> DMA",
      "signals": "u_ctrl -> DMA: o_dma_out_req, o_dma_pin_req; DMA -> u_ctrl: i_dma_out_ack, i_dout_trig, i_dma_pin_ack"
    },
    {
      "id": "RBO",
      "name": "Readback levels and status",
      "category": "custom",
      "active": "u_ctrl -> u_csr, u_cap",
      "signals": "o_in_apb, o_in_sts, and every status and hardware-load input of section 9 of this file"
    },
    {
      "id": "PADO",
      "name": "GPIO pad values and safety links",
      "category": "custom",
      "active": "u_ctrl <-> u_pad",
      "signals": "u_ctrl -> u_pad: o_gpio_out, o_gpio_oe, o_alt_sel_nxt, o_safe_en, o_safe_oe, o_safe_val, o_pad_sync, o_cfg_upd; u_pad -> u_ctrl: i_safe_req_s, i_ochk_evt (OR of o_ochk_set in u_core), i_cfg_err_evt; top -> u_ctrl: i_par_err_evt"
    },
    {
      "id": "LV",
      "name": "Synchronized levels",
      "category": "custom",
      "active": "u_sync_lvl -> Event detect",
      "signals": "w_lvl_apb, w_vld_apb"
    },
    {
      "id": "ACK",
      "name": "Synchronized acknowledge",
      "category": "custom",
      "active": "u_sync_lvl -> Wake clear",
      "signals": "w_clr_ack_tgl_s, w_clr_rdy_s, w_wake_sts_apb"
    },
    {
      "id": "EVI",
      "name": "Pin events",
      "category": "custom",
      "active": "Event detect -> Interrupts",
      "signals": "w_evt, w_lvl_d"
    },
    {
      "id": "EVC",
      "name": "Edges and levels",
      "category": "custom",
      "active": "Event detect -> Count and match",
      "signals": "w_rise, w_fall, w_lvl_apb"
    },
    {
      "id": "TRG",
      "name": "DMA trigger edges",
      "category": "custom",
      "active": "Event detect -> DMA control",
      "signals": "w_rise, w_fall"
    },
    {
      "id": "CMEV",
      "name": "Match events",
      "category": "custom",
      "active": "Count and match -> Interrupts",
      "signals": "w_pm_rise"
    },
    {
      "id": "MISS",
      "name": "Missed triggers",
      "category": "custom",
      "active": "DMA control -> Interrupts",
      "signals": "w_pd_miss, w_dout_miss"
    },
    {
      "id": "PEND",
      "name": "Pending requests and completion",
      "category": "custom",
      "active": "DMA control -> u_hs_dma",
      "signals": "DMA control -> u_hs_dma: w_dout_pend, w_pd_pend; u_hs_dma -> DMA control: w_dout_done, w_pd_done"
    },
    {
      "id": "RSY",
      "name": "Synchronized pad levels",
      "category": "custom",
      "active": "u_sync_rb -> Readback",
      "signals": "w_pad_sync_apb"
    },
    {
      "id": "LKV",
      "name": "Lock violation and safety events",
      "category": "custom",
      "active": "Output and lock -> Interrupts",
      "signals": "w_lck_viol, w_safety_evt"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. m_gpio_ctrl block diagram. Source: `figures/M02_ctrl_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

The rows after the first block connect the register block; their names are the generated CSR port names with the direction prefix swapped (TOP 11.3).

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_apb | input | 1 | clock | CLK-APB | N/A: clock | Register clock | top `i_clk_apb` |
| i_rst_n_apb | input | 1 | reset | CLK-APB | 0 in reset | Synchronized register reset | u_rst_sync_apb |
| i_pad_dir | input | PARA_PIN_NUM | level | async | pad | Pad levels for the direct readback, registered in `reg_in`; `gpio_sync_en` = 0 | u_pad `o_pad_dir` |
| i_pad_sync | input | PARA_PIN_NUM | level | CLK-APB | 0 | Synchronized pad levels | u_core agreement |
| i_lvl_sync | input | PARA_PIN_NUM | level | CLK-APB | 0 | Synchronized filtered levels | u_core agreement |
| i_vld_sync | input | 1 | level | CLK-APB | 0 | Synchronized levels-valid flag | u_core agreement |
| i_wake_sync | input | PARA_PIN_NUM | level | CLK-APB | 0 | Synchronized wake status | u_core agreement |
| i_ack_sync | input | 1 | level | CLK-APB | 0 | Synchronized wake clear acknowledge | u_core agreement |
| i_rdy_sync | input | 1 | level | CLK-APB | 0 | Synchronized clear ready flag | u_core agreement |
| o_clr_req_tgl | output | 1 | level (toggle) | CLK-APB | 0 | Wake clear request | u_aon `i_clr_req_tgl` |
| o_clr_mask | output | PARA_PIN_NUM | data (valid while the toggles differ) | CLK-APB | 0 | Pins to clear | u_aon `i_clr_mask` |
| o_in_apb | output | PARA_PIN_NUM | level | CLK-APB | 0 | Readback levels | u_cap `i_cap_in` |
| i_cap_ovf | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Capture overflow | u_cap `o_cap_ovf` |
| i_cap_err | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Capture strobe error | u_cap `o_cap_err` |
| o_gpio_out | output | PARA_PIN_NUM | level | CLK-APB | boot value | GPIO pad data (flop output) | u_pad `i_gpio_out` |
| o_gpio_oe | output | PARA_PIN_NUM | level | CLK-APB | boot value | GPIO pad enable (flop output) | u_pad `i_gpio_oe` |
| o_alt_sel_nxt | output | 2 x PARA_PIN_NUM | level | CLK-APB | boot value | Lock-filtered pad selection | u_pad `i_alt_sel_nxt` |
| o_safe_en | output | PARA_PIN_NUM | level | CLK-APB | 0 | Lock-filtered `gpio_safe_en` | u_pad `i_safe_en` |
| o_safe_oe | output | PARA_PIN_NUM | level | CLK-APB | 0 | Lock-filtered `gpio_safe_oe` | u_pad `i_safe_oe` |
| o_safe_val | output | PARA_PIN_NUM | level | CLK-APB | 0 | Lock-filtered `gpio_safe_val` | u_pad `i_safe_val` |
| o_cfg_upd | output | 8 | pulse (1 cycle) | CLK-APB | 0 | Update event per protected register, registered: high in the first cycle the field holds the new value (DEC-017) | u_pad `i_cfg_upd` |
| i_gpio_sfty_pin_pin | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sfty_pin_pin` |
| o_hw_wdata_gpio_sfty_pin_pin | output | 32 | data (valid with the load enable) | CLK-APB | 0 | Old selection, loaded after a write without the key | u_csr `i_hw_wdata_gpio_sfty_pin_pin` |
| o_hw_we_gpio_sfty_pin_pin | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sfty_pin_pin` |
| i_gpio_sfty_clr_clr | input | 12 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sfty_clr_clr` |
| i_gpio_sfty_key_key | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sfty_key_key` |
| i_gpio_sfty_inj_det | input | 4 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sfty_inj_det` |
| o_hw_clr_gpio_sfty_clr_clr | output | 1 | static | CLK-APB | 0 | Hardware clear of the write-only field, tied to 0 | u_csr |
| o_hw_clr_gpio_sfty_key_key | output | 1 | static | CLK-APB | 0 | Hardware clear of the write-only field, tied to 0 | u_csr |
| o_hw_clr_gpio_sfty_inj_det | output | 1 | static | CLK-APB | 0 | Hardware clear of the write-only field, tied to 0 | u_csr |
| o_sfty_pin | output | PARA_PIN_NUM | level | CLK-APB | 0 | Watched pins | u_mon, u_sync_apb, u_alarm, u_pad |
| o_sfty_clr | output | 12 | pulse (1 cycle) | CLK-APB | 0 | Clear request per detector | u_alarm `i_clr` |
| o_sfty_inj | output | 12 | pulse (1 cycle) | CLK-APB | 0 | Injection request per detector | u_alarm `i_inj` and the detectors |
| i_safe_req_s | input | 1 | level | CLK-APB | 0 | Synchronized safe request; its rising edge makes the event of `gpio_sraw.safe` (DEC-042) | u_pad `o_safe_req_s` |
| i_ochk_evt | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Loopback mismatch event | u_core: OR of `i_ochk_set` (DEC-042) |
| i_cfg_err_evt | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Configuration error event | u_pad `o_cfg_err_evt` |
| i_par_err_evt | input | 1 | pulse (1 cycle) | CLK-APB | 0 | APB parity error event | u_bus `o_par_err_evt` |
| o_int_gpio | output | 1 | level | CLK-APB | 0 | Combined pin interrupt | top `o_int_gpio` |
| o_int_pin | output | PARA_PIN_NUM | level | CLK-APB | 0 | Per-pin interrupts | top `o_int_pin` |
| o_int_sys | output | 1 | level | CLK-APB | 0 | System interrupt | top `o_int_sys` |
| o_evt_pin | output | PARA_PIN_NUM | pulse (1 cycle) | CLK-APB | 0 | Event outputs | top `o_evt_pin` |
| i_dout_trig | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Output DMA trigger | top `i_dout_trig` |
| o_dma_out_req | output | 1 | level (held until i_dma_out_ack) | CLK-APB | 0 | Output DMA request | top `o_dma_out_req` |
| i_dma_out_ack | input | 1 | level (held until o_dma_out_req falls) | CLK-APB | 0 | Output DMA acknowledge | top `i_dma_out_ack` |
| o_dma_pin_req | output | 2 | level (held until i_dma_pin_ack) | CLK-APB | 0 | Pin DMA requests | top `o_dma_pin_req` |
| i_dma_pin_ack | input | 2 | level (held until o_dma_pin_req falls) | CLK-APB | 0 | Pin DMA acknowledges | top `i_dma_pin_ack` |
| i_reg_rd_en | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Register event sideband | u_csr `o_reg_rd_en` |
| i_reg_wr_en | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Register event sideband | u_csr `o_reg_wr_en` |
| i_reg_wr_addr | input | 16 | data (valid with i_reg_wr_en) | CLK-APB | 0 | Register event sideband | u_csr `o_reg_wr_addr` |
| i_gpio_oe_oe | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_oe_oe` |
| o_hw_wdata_gpio_oe_oe | output | 32 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_oe_oe` |
| o_hw_we_gpio_oe_oe | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_oe_oe` |
| i_gpio_out_out | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_out_out` |
| o_hw_wdata_gpio_out_out | output | 32 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_out_out` |
| o_hw_we_gpio_out_out | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_out_out` |
| i_gpio_out_set_set | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_out_set_set` |
| o_hw_clr_gpio_out_set_set | output | 1 | static | CLK-APB | 0 | Hardware clear of the write-only field, tied to 0 | u_csr `i_hw_clr_gpio_out_set_set` |
| i_gpio_out_clr_clr | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_out_clr_clr` |
| o_hw_clr_gpio_out_clr_clr | output | 1 | static | CLK-APB | 0 | Hardware clear of the write-only field, tied to 0 | u_csr `i_hw_clr_gpio_out_clr_clr` |
| i_gpio_out_tgl_tgl | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_out_tgl_tgl` |
| o_hw_clr_gpio_out_tgl_tgl | output | 1 | static | CLK-APB | 0 | Hardware clear of the write-only field, tied to 0 | u_csr `i_hw_clr_gpio_out_tgl_tgl` |
| i_gpio_od_od | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_od_od` |
| o_hw_wdata_gpio_od_od | output | 32 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_od_od` |
| o_hw_we_gpio_od_od | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_od_od` |
| o_gpio_in_in | output | 32 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_in_in` |
| i_gpio_sync_en_sync | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sync_en_sync` |
| i_gpio_irq_raw_p0 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p0` |
| o_hw_wdata_gpio_irq_raw_p0 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p0` |
| o_hw_we_gpio_irq_raw_p0 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p0` |
| i_gpio_irq_raw_p1 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p1` |
| o_hw_wdata_gpio_irq_raw_p1 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p1` |
| o_hw_we_gpio_irq_raw_p1 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p1` |
| i_gpio_irq_raw_p2 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p2` |
| o_hw_wdata_gpio_irq_raw_p2 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p2` |
| o_hw_we_gpio_irq_raw_p2 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p2` |
| i_gpio_irq_raw_p3 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p3` |
| o_hw_wdata_gpio_irq_raw_p3 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p3` |
| o_hw_we_gpio_irq_raw_p3 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p3` |
| i_gpio_irq_raw_p4 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p4` |
| o_hw_wdata_gpio_irq_raw_p4 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p4` |
| o_hw_we_gpio_irq_raw_p4 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p4` |
| i_gpio_irq_raw_p5 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p5` |
| o_hw_wdata_gpio_irq_raw_p5 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p5` |
| o_hw_we_gpio_irq_raw_p5 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p5` |
| i_gpio_irq_raw_p6 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p6` |
| o_hw_wdata_gpio_irq_raw_p6 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p6` |
| o_hw_we_gpio_irq_raw_p6 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p6` |
| i_gpio_irq_raw_p7 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p7` |
| o_hw_wdata_gpio_irq_raw_p7 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p7` |
| o_hw_we_gpio_irq_raw_p7 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p7` |
| i_gpio_irq_raw_p8 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p8` |
| o_hw_wdata_gpio_irq_raw_p8 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p8` |
| o_hw_we_gpio_irq_raw_p8 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p8` |
| i_gpio_irq_raw_p9 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p9` |
| o_hw_wdata_gpio_irq_raw_p9 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p9` |
| o_hw_we_gpio_irq_raw_p9 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p9` |
| i_gpio_irq_raw_p10 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p10` |
| o_hw_wdata_gpio_irq_raw_p10 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p10` |
| o_hw_we_gpio_irq_raw_p10 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p10` |
| i_gpio_irq_raw_p11 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p11` |
| o_hw_wdata_gpio_irq_raw_p11 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p11` |
| o_hw_we_gpio_irq_raw_p11 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p11` |
| i_gpio_irq_raw_p12 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p12` |
| o_hw_wdata_gpio_irq_raw_p12 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p12` |
| o_hw_we_gpio_irq_raw_p12 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p12` |
| i_gpio_irq_raw_p13 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p13` |
| o_hw_wdata_gpio_irq_raw_p13 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p13` |
| o_hw_we_gpio_irq_raw_p13 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p13` |
| i_gpio_irq_raw_p14 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p14` |
| o_hw_wdata_gpio_irq_raw_p14 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p14` |
| o_hw_we_gpio_irq_raw_p14 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p14` |
| i_gpio_irq_raw_p15 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p15` |
| o_hw_wdata_gpio_irq_raw_p15 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p15` |
| o_hw_we_gpio_irq_raw_p15 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p15` |
| i_gpio_irq_raw_p16 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p16` |
| o_hw_wdata_gpio_irq_raw_p16 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p16` |
| o_hw_we_gpio_irq_raw_p16 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p16` |
| i_gpio_irq_raw_p17 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p17` |
| o_hw_wdata_gpio_irq_raw_p17 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p17` |
| o_hw_we_gpio_irq_raw_p17 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p17` |
| i_gpio_irq_raw_p18 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p18` |
| o_hw_wdata_gpio_irq_raw_p18 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p18` |
| o_hw_we_gpio_irq_raw_p18 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p18` |
| i_gpio_irq_raw_p19 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p19` |
| o_hw_wdata_gpio_irq_raw_p19 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p19` |
| o_hw_we_gpio_irq_raw_p19 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p19` |
| i_gpio_irq_raw_p20 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p20` |
| o_hw_wdata_gpio_irq_raw_p20 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p20` |
| o_hw_we_gpio_irq_raw_p20 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p20` |
| i_gpio_irq_raw_p21 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p21` |
| o_hw_wdata_gpio_irq_raw_p21 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p21` |
| o_hw_we_gpio_irq_raw_p21 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p21` |
| i_gpio_irq_raw_p22 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p22` |
| o_hw_wdata_gpio_irq_raw_p22 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p22` |
| o_hw_we_gpio_irq_raw_p22 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p22` |
| i_gpio_irq_raw_p23 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p23` |
| o_hw_wdata_gpio_irq_raw_p23 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p23` |
| o_hw_we_gpio_irq_raw_p23 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p23` |
| i_gpio_irq_raw_p24 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p24` |
| o_hw_wdata_gpio_irq_raw_p24 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p24` |
| o_hw_we_gpio_irq_raw_p24 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p24` |
| i_gpio_irq_raw_p25 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p25` |
| o_hw_wdata_gpio_irq_raw_p25 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p25` |
| o_hw_we_gpio_irq_raw_p25 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p25` |
| i_gpio_irq_raw_p26 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p26` |
| o_hw_wdata_gpio_irq_raw_p26 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p26` |
| o_hw_we_gpio_irq_raw_p26 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p26` |
| i_gpio_irq_raw_p27 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p27` |
| o_hw_wdata_gpio_irq_raw_p27 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p27` |
| o_hw_we_gpio_irq_raw_p27 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p27` |
| i_gpio_irq_raw_p28 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p28` |
| o_hw_wdata_gpio_irq_raw_p28 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p28` |
| o_hw_we_gpio_irq_raw_p28 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p28` |
| i_gpio_irq_raw_p29 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p29` |
| o_hw_wdata_gpio_irq_raw_p29 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p29` |
| o_hw_we_gpio_irq_raw_p29 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p29` |
| i_gpio_irq_raw_p30 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p30` |
| o_hw_wdata_gpio_irq_raw_p30 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p30` |
| o_hw_we_gpio_irq_raw_p30 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p30` |
| i_gpio_irq_raw_p31 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_raw_p31` |
| o_hw_wdata_gpio_irq_raw_p31 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_irq_raw_p31` |
| o_hw_we_gpio_irq_raw_p31 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_irq_raw_p31` |
| i_gpio_irq_en_p0 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p0` |
| i_gpio_irq_en_p1 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p1` |
| i_gpio_irq_en_p2 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p2` |
| i_gpio_irq_en_p3 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p3` |
| i_gpio_irq_en_p4 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p4` |
| i_gpio_irq_en_p5 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p5` |
| i_gpio_irq_en_p6 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p6` |
| i_gpio_irq_en_p7 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p7` |
| i_gpio_irq_en_p8 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p8` |
| i_gpio_irq_en_p9 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p9` |
| i_gpio_irq_en_p10 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p10` |
| i_gpio_irq_en_p11 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p11` |
| i_gpio_irq_en_p12 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p12` |
| i_gpio_irq_en_p13 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p13` |
| i_gpio_irq_en_p14 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p14` |
| i_gpio_irq_en_p15 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p15` |
| i_gpio_irq_en_p16 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p16` |
| i_gpio_irq_en_p17 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p17` |
| i_gpio_irq_en_p18 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p18` |
| i_gpio_irq_en_p19 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p19` |
| i_gpio_irq_en_p20 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p20` |
| i_gpio_irq_en_p21 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p21` |
| i_gpio_irq_en_p22 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p22` |
| i_gpio_irq_en_p23 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p23` |
| i_gpio_irq_en_p24 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p24` |
| i_gpio_irq_en_p25 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p25` |
| i_gpio_irq_en_p26 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p26` |
| i_gpio_irq_en_p27 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p27` |
| i_gpio_irq_en_p28 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p28` |
| i_gpio_irq_en_p29 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p29` |
| i_gpio_irq_en_p30 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p30` |
| i_gpio_irq_en_p31 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_en_p31` |
| i_gpio_irq_inj_p0 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p0` |
| i_gpio_irq_inj_p1 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p1` |
| i_gpio_irq_inj_p2 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p2` |
| i_gpio_irq_inj_p3 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p3` |
| i_gpio_irq_inj_p4 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p4` |
| i_gpio_irq_inj_p5 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p5` |
| i_gpio_irq_inj_p6 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p6` |
| i_gpio_irq_inj_p7 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p7` |
| i_gpio_irq_inj_p8 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p8` |
| i_gpio_irq_inj_p9 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p9` |
| i_gpio_irq_inj_p10 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p10` |
| i_gpio_irq_inj_p11 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p11` |
| i_gpio_irq_inj_p12 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p12` |
| i_gpio_irq_inj_p13 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p13` |
| i_gpio_irq_inj_p14 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p14` |
| i_gpio_irq_inj_p15 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p15` |
| i_gpio_irq_inj_p16 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p16` |
| i_gpio_irq_inj_p17 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p17` |
| i_gpio_irq_inj_p18 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p18` |
| i_gpio_irq_inj_p19 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p19` |
| i_gpio_irq_inj_p20 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p20` |
| i_gpio_irq_inj_p21 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p21` |
| i_gpio_irq_inj_p22 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p22` |
| i_gpio_irq_inj_p23 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p23` |
| i_gpio_irq_inj_p24 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p24` |
| i_gpio_irq_inj_p25 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p25` |
| i_gpio_irq_inj_p26 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p26` |
| i_gpio_irq_inj_p27 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p27` |
| i_gpio_irq_inj_p28 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p28` |
| i_gpio_irq_inj_p29 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p29` |
| i_gpio_irq_inj_p30 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p30` |
| i_gpio_irq_inj_p31 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_irq_inj_p31` |
| o_gpio_irq_sts_p0 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p0` |
| o_gpio_irq_sts_p1 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p1` |
| o_gpio_irq_sts_p2 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p2` |
| o_gpio_irq_sts_p3 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p3` |
| o_gpio_irq_sts_p4 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p4` |
| o_gpio_irq_sts_p5 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p5` |
| o_gpio_irq_sts_p6 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p6` |
| o_gpio_irq_sts_p7 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p7` |
| o_gpio_irq_sts_p8 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p8` |
| o_gpio_irq_sts_p9 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p9` |
| o_gpio_irq_sts_p10 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p10` |
| o_gpio_irq_sts_p11 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p11` |
| o_gpio_irq_sts_p12 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p12` |
| o_gpio_irq_sts_p13 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p13` |
| o_gpio_irq_sts_p14 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p14` |
| o_gpio_irq_sts_p15 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p15` |
| o_gpio_irq_sts_p16 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p16` |
| o_gpio_irq_sts_p17 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p17` |
| o_gpio_irq_sts_p18 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p18` |
| o_gpio_irq_sts_p19 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p19` |
| o_gpio_irq_sts_p20 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p20` |
| o_gpio_irq_sts_p21 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p21` |
| o_gpio_irq_sts_p22 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p22` |
| o_gpio_irq_sts_p23 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p23` |
| o_gpio_irq_sts_p24 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p24` |
| o_gpio_irq_sts_p25 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p25` |
| o_gpio_irq_sts_p26 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p26` |
| o_gpio_irq_sts_p27 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p27` |
| o_gpio_irq_sts_p28 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p28` |
| o_gpio_irq_sts_p29 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p29` |
| o_gpio_irq_sts_p30 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p30` |
| o_gpio_irq_sts_p31 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_irq_sts_p31` |
| i_gpio_det_en_det | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_det_en_det` |
| i_gpio_int_lvl_lvl | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_int_lvl_lvl` |
| i_gpio_int_pol_pol | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_int_pol_pol` |
| i_gpio_int_both_both | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_int_both_both` |
| i_gpio_sraw_cap_ovf | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_cap_ovf` |
| o_hw_wdata_gpio_sraw_cap_ovf | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_cap_ovf` |
| o_hw_we_gpio_sraw_cap_ovf | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_cap_ovf` |
| i_gpio_sraw_cap_err | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_cap_err` |
| o_hw_wdata_gpio_sraw_cap_err | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_cap_err` |
| o_hw_we_gpio_sraw_cap_err | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_cap_err` |
| i_gpio_sraw_pm0 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_pm0` |
| o_hw_wdata_gpio_sraw_pm0 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_pm0` |
| o_hw_we_gpio_sraw_pm0 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_pm0` |
| i_gpio_sraw_pm1 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_pm1` |
| o_hw_wdata_gpio_sraw_pm1 | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_pm1` |
| o_hw_we_gpio_sraw_pm1 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_pm1` |
| i_gpio_sraw_lck_viol | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_lck_viol` |
| o_hw_wdata_gpio_sraw_lck_viol | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_lck_viol` |
| o_hw_we_gpio_sraw_lck_viol | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_lck_viol` |
| i_gpio_sraw_pd0_miss | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_pd0_miss` |
| o_hw_wdata_gpio_sraw_pd0_miss | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_pd0_miss` |
| o_hw_we_gpio_sraw_pd0_miss | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_pd0_miss` |
| i_gpio_sraw_pd1_miss | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_pd1_miss` |
| o_hw_wdata_gpio_sraw_pd1_miss | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_pd1_miss` |
| o_hw_we_gpio_sraw_pd1_miss | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_pd1_miss` |
| i_gpio_sraw_dout_mis | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_dout_mis` |
| o_hw_wdata_gpio_sraw_dout_mis | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_dout_mis` |
| o_hw_we_gpio_sraw_dout_mis | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_dout_mis` |
| i_gpio_sraw_safe | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_safe` |
| o_hw_wdata_gpio_sraw_safe | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_safe` |
| o_hw_we_gpio_sraw_safe | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_safe` |
| i_gpio_sraw_ochk | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_ochk` |
| o_hw_wdata_gpio_sraw_ochk | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_ochk` |
| o_hw_we_gpio_sraw_ochk | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_ochk` |
| i_gpio_sraw_par_err | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_par_err` |
| o_hw_wdata_gpio_sraw_par_err | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_par_err` |
| o_hw_we_gpio_sraw_par_err | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_par_err` |
| i_gpio_sraw_cfg_err | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sraw_cfg_err` |
| o_hw_wdata_gpio_sraw_cfg_err | output | 1 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_sraw_cfg_err` |
| o_hw_we_gpio_sraw_cfg_err | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_sraw_cfg_err` |
| i_gpio_sen_cap_ovf | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_cap_ovf` |
| i_gpio_sen_cap_err | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_cap_err` |
| i_gpio_sen_pm0 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_pm0` |
| i_gpio_sen_pm1 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_pm1` |
| i_gpio_sen_lck_viol | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_lck_viol` |
| i_gpio_sen_pd0_miss | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_pd0_miss` |
| i_gpio_sen_pd1_miss | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_pd1_miss` |
| i_gpio_sen_dout_mis | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_dout_mis` |
| i_gpio_sen_safe | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_safe` |
| i_gpio_sen_ochk | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_ochk` |
| i_gpio_sen_par_err | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_par_err` |
| i_gpio_sen_cfg_err | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sen_cfg_err` |
| i_gpio_sinj_cap_ovf | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_cap_ovf` |
| i_gpio_sinj_cap_err | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_cap_err` |
| i_gpio_sinj_pm0 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_pm0` |
| i_gpio_sinj_pm1 | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_pm1` |
| i_gpio_sinj_lck_viol | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_lck_viol` |
| i_gpio_sinj_pd0_miss | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_pd0_miss` |
| i_gpio_sinj_pd1_miss | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_pd1_miss` |
| i_gpio_sinj_dout_mis | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_dout_mis` |
| i_gpio_sinj_safe | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_safe` |
| i_gpio_sinj_ochk | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_ochk` |
| i_gpio_sinj_par_err | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_par_err` |
| i_gpio_sinj_cfg_err | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_sinj_cfg_err` |
| o_gpio_ssts_cap_ovf | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_cap_ovf` |
| o_gpio_ssts_cap_err | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_cap_err` |
| o_gpio_ssts_pm0 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_pm0` |
| o_gpio_ssts_pm1 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_pm1` |
| o_gpio_ssts_lck_viol | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_lck_viol` |
| o_gpio_ssts_pd0_miss | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_pd0_miss` |
| o_gpio_ssts_pd1_miss | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_pd1_miss` |
| o_gpio_ssts_dout_mis | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_dout_mis` |
| o_gpio_ssts_safe | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_safe` |
| o_gpio_ssts_ochk | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_ochk` |
| o_gpio_ssts_par_err | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_par_err` |
| o_gpio_ssts_cfg_err | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_ssts_cfg_err` |
| i_gpio_cnt_en_en | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_cnt_en_en` |
| i_gpio_cnt_fall_fall | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_cnt_fall_fall` |
| i_gpio_cnt_both_both | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_cnt_both_both` |
| o_gpio_wake_sts_pin | output | 32 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_wake_sts_pin` |
| i_gpio_wake_clr_clr | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_wake_clr_clr` |
| o_hw_clr_gpio_wake_clr_clr | output | 1 | static | CLK-APB | 0 | Hardware clear of the write-only field, tied to 0 | u_csr `i_hw_clr_gpio_wake_clr_clr` |
| i_gpio_evt_en_en | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_evt_en_en` |
| i_gpio_pm_mask_0_mask | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pm_mask_0_mask` |
| i_gpio_pm_mask_1_mask | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pm_mask_1_mask` |
| i_gpio_pm_val_0_val | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pm_val_0_val` |
| i_gpio_pm_val_1_val | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pm_val_1_val` |
| i_gpio_pm_ctrl_0_en | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pm_ctrl_0_en` |
| i_gpio_pm_ctrl_0_any | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pm_ctrl_0_any` |
| i_gpio_pm_ctrl_1_en | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pm_ctrl_1_en` |
| i_gpio_pm_ctrl_1_any | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pm_ctrl_1_any` |
| o_gpio_pm_sts_m0 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_pm_sts_m0` |
| o_gpio_pm_sts_m1 | output | 1 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_pm_sts_m1` |
| i_gpio_lock_key_key | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_lock_key_key` |
| o_hw_clr_gpio_lock_key_key | output | 1 | static | CLK-APB | 0 | Hardware clear of the write-only field, tied to 0 | u_csr `i_hw_clr_gpio_lock_key_key` |
| i_gpio_lock_set_pin | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_lock_set_pin` |
| o_hw_clr_gpio_lock_set_pin | output | 1 | static | CLK-APB | 0 | Hardware clear of the write-only field, tied to 0 | u_csr `i_hw_clr_gpio_lock_set_pin` |
| o_gpio_lock_sts_pin | output | 32 | level | CLK-APB | 0 | Status input of the field | u_csr `i_gpio_lock_sts_pin` |
| i_gpio_dout_ctrl_en | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_dout_ctrl_en` |
| i_gpio_dout_ctrl_trig | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_dout_ctrl_trig` |
| i_gpio_dout_mask_mask | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_dout_mask_mask` |
| i_gpio_dout_data_data | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_dout_data_data` |
| o_hw_clr_gpio_dout_data_data | output | 1 | static | CLK-APB | 0 | Hardware clear of the write-only field, tied to 0 | u_csr `i_hw_clr_gpio_dout_data_data` |
| i_gpio_pdma_ctrl_0_en | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pdma_ctrl_0_en` |
| i_gpio_pdma_ctrl_0_fall | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pdma_ctrl_0_fall` |
| i_gpio_pdma_ctrl_0_pin | input | 5 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pdma_ctrl_0_pin` |
| i_gpio_pdma_ctrl_1_en | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pdma_ctrl_1_en` |
| i_gpio_pdma_ctrl_1_fall | input | 1 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pdma_ctrl_1_fall` |
| i_gpio_pdma_ctrl_1_pin | input | 5 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_pdma_ctrl_1_pin` |
| i_gpio_alt_sel0_p0 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p0` |
| o_hw_wdata_gpio_alt_sel0_p0 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p0` |
| o_hw_we_gpio_alt_sel0_p0 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p0` |
| i_gpio_alt_sel0_p1 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p1` |
| o_hw_wdata_gpio_alt_sel0_p1 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p1` |
| o_hw_we_gpio_alt_sel0_p1 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p1` |
| i_gpio_alt_sel0_p2 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p2` |
| o_hw_wdata_gpio_alt_sel0_p2 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p2` |
| o_hw_we_gpio_alt_sel0_p2 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p2` |
| i_gpio_alt_sel0_p3 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p3` |
| o_hw_wdata_gpio_alt_sel0_p3 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p3` |
| o_hw_we_gpio_alt_sel0_p3 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p3` |
| i_gpio_alt_sel0_p4 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p4` |
| o_hw_wdata_gpio_alt_sel0_p4 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p4` |
| o_hw_we_gpio_alt_sel0_p4 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p4` |
| i_gpio_alt_sel0_p5 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p5` |
| o_hw_wdata_gpio_alt_sel0_p5 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p5` |
| o_hw_we_gpio_alt_sel0_p5 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p5` |
| i_gpio_alt_sel0_p6 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p6` |
| o_hw_wdata_gpio_alt_sel0_p6 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p6` |
| o_hw_we_gpio_alt_sel0_p6 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p6` |
| i_gpio_alt_sel0_p7 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p7` |
| o_hw_wdata_gpio_alt_sel0_p7 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p7` |
| o_hw_we_gpio_alt_sel0_p7 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p7` |
| i_gpio_alt_sel0_p8 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p8` |
| o_hw_wdata_gpio_alt_sel0_p8 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p8` |
| o_hw_we_gpio_alt_sel0_p8 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p8` |
| i_gpio_alt_sel0_p9 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p9` |
| o_hw_wdata_gpio_alt_sel0_p9 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p9` |
| o_hw_we_gpio_alt_sel0_p9 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p9` |
| i_gpio_alt_sel0_p10 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p10` |
| o_hw_wdata_gpio_alt_sel0_p10 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p10` |
| o_hw_we_gpio_alt_sel0_p10 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p10` |
| i_gpio_alt_sel0_p11 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p11` |
| o_hw_wdata_gpio_alt_sel0_p11 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p11` |
| o_hw_we_gpio_alt_sel0_p11 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p11` |
| i_gpio_alt_sel0_p12 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p12` |
| o_hw_wdata_gpio_alt_sel0_p12 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p12` |
| o_hw_we_gpio_alt_sel0_p12 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p12` |
| i_gpio_alt_sel0_p13 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p13` |
| o_hw_wdata_gpio_alt_sel0_p13 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p13` |
| o_hw_we_gpio_alt_sel0_p13 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p13` |
| i_gpio_alt_sel0_p14 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p14` |
| o_hw_wdata_gpio_alt_sel0_p14 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p14` |
| o_hw_we_gpio_alt_sel0_p14 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p14` |
| i_gpio_alt_sel0_p15 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel0_p15` |
| o_hw_wdata_gpio_alt_sel0_p15 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel0_p15` |
| o_hw_we_gpio_alt_sel0_p15 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel0_p15` |
| i_gpio_alt_sel1_p16 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p16` |
| o_hw_wdata_gpio_alt_sel1_p16 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p16` |
| o_hw_we_gpio_alt_sel1_p16 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p16` |
| i_gpio_alt_sel1_p17 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p17` |
| o_hw_wdata_gpio_alt_sel1_p17 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p17` |
| o_hw_we_gpio_alt_sel1_p17 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p17` |
| i_gpio_alt_sel1_p18 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p18` |
| o_hw_wdata_gpio_alt_sel1_p18 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p18` |
| o_hw_we_gpio_alt_sel1_p18 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p18` |
| i_gpio_alt_sel1_p19 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p19` |
| o_hw_wdata_gpio_alt_sel1_p19 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p19` |
| o_hw_we_gpio_alt_sel1_p19 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p19` |
| i_gpio_alt_sel1_p20 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p20` |
| o_hw_wdata_gpio_alt_sel1_p20 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p20` |
| o_hw_we_gpio_alt_sel1_p20 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p20` |
| i_gpio_alt_sel1_p21 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p21` |
| o_hw_wdata_gpio_alt_sel1_p21 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p21` |
| o_hw_we_gpio_alt_sel1_p21 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p21` |
| i_gpio_alt_sel1_p22 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p22` |
| o_hw_wdata_gpio_alt_sel1_p22 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p22` |
| o_hw_we_gpio_alt_sel1_p22 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p22` |
| i_gpio_alt_sel1_p23 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p23` |
| o_hw_wdata_gpio_alt_sel1_p23 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p23` |
| o_hw_we_gpio_alt_sel1_p23 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p23` |
| i_gpio_alt_sel1_p24 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p24` |
| o_hw_wdata_gpio_alt_sel1_p24 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p24` |
| o_hw_we_gpio_alt_sel1_p24 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p24` |
| i_gpio_alt_sel1_p25 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p25` |
| o_hw_wdata_gpio_alt_sel1_p25 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p25` |
| o_hw_we_gpio_alt_sel1_p25 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p25` |
| i_gpio_alt_sel1_p26 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p26` |
| o_hw_wdata_gpio_alt_sel1_p26 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p26` |
| o_hw_we_gpio_alt_sel1_p26 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p26` |
| i_gpio_alt_sel1_p27 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p27` |
| o_hw_wdata_gpio_alt_sel1_p27 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p27` |
| o_hw_we_gpio_alt_sel1_p27 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p27` |
| i_gpio_alt_sel1_p28 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p28` |
| o_hw_wdata_gpio_alt_sel1_p28 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p28` |
| o_hw_we_gpio_alt_sel1_p28 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p28` |
| i_gpio_alt_sel1_p29 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p29` |
| o_hw_wdata_gpio_alt_sel1_p29 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p29` |
| o_hw_we_gpio_alt_sel1_p29 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p29` |
| i_gpio_alt_sel1_p30 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p30` |
| o_hw_wdata_gpio_alt_sel1_p30 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p30` |
| o_hw_we_gpio_alt_sel1_p30 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p30` |
| i_gpio_alt_sel1_p31 | input | 2 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_alt_sel1_p31` |
| o_hw_wdata_gpio_alt_sel1_p31 | output | 2 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_alt_sel1_p31` |
| o_hw_we_gpio_alt_sel1_p31 | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_alt_sel1_p31` |
| i_gpio_safe_en_en | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_safe_en_en` |
| o_hw_wdata_gpio_safe_en_en | output | 32 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_safe_en_en` |
| o_hw_we_gpio_safe_en_en | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_safe_en_en` |
| i_gpio_safe_oe_oe | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_safe_oe_oe` |
| o_hw_wdata_gpio_safe_oe_oe | output | 32 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_safe_oe_oe` |
| o_hw_we_gpio_safe_oe_oe | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_safe_oe_oe` |
| i_gpio_safe_val_val | input | 32 | static | CLK-APB | 0 | Control field | u_csr `o_gpio_safe_val_val` |
| o_hw_wdata_gpio_safe_val_val | output | 32 | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_safe_val_val` |
| o_hw_we_gpio_safe_val_val | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_safe_val_val` |
| i_gpio_ecnt_cnt | input | 32 x PARA_PIN_NUM | static | CLK-APB | 0 | Control field | u_csr `o_gpio_ecnt_cnt` |
| o_hw_wdata_gpio_ecnt_cnt | output | 32 x PARA_PIN_NUM | data (valid with the load enable) | CLK-APB | 0 | Hardware load value of the field | u_csr `i_hw_wdata_gpio_ecnt_cnt` |
| o_hw_we_gpio_ecnt_cnt | output | PARA_PIN_NUM | pulse (1 cycle) | CLK-APB | 0 | Hardware load enable of the field | u_csr `i_hw_we_gpio_ecnt_cnt` |

### 5.2 Interface groups and protocol

- Register fields and events: generated CSR (TOP 11.3, 11.4); events are one-cycle pulses after the write edge (ASM-003).
- Always-on levels and wake clear: CDC-003, CDC-004, CDC-006 of TOP 7.2.
- Pads, interrupts and events: TOP 6.2 and 6.4.
- Output DMA and pin DMA: four-phase handshakes through `u_hs_dma` (TOP 6.3).

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_PIN_NUM | 8 | 1 to 32 | Width of pin ports and logic |
| PARA_CNT_EN | 1 | 0, 1 | 0 removes the counters; counter loads tied to 0 |
| PARA_EVT_EN | 1 | 0, 1 | 0 ties `o_evt_pin` to 0 |
| PARA_PM_NUM | 2 | 0 to 2 | Number of match units; absent units read 0 |
| PARA_DOUT_EN | 1 | 0, 1 | 0 removes the output DMA requester; masked data writes still work |
| PARA_PDMA_NUM | 2 | 0 to 2 | Number of pin DMA requesters |
| PARA_LOCK_EN | 1 | 0, 1 | 0 removes FSM lock and the lock registers |
| PARA_WAKE_EN | 1 | 0, 1 | 0 removes Wake clear |
| PARA_CAP_EN | 1 | 0, 1 | 0 ties the capture event inputs to 0 |
| PARA_IRQ_PINS | 0xFFFFFFFF | 32-bit vector | Pins with interrupt logic (`LPARA_IRQ_PINS`) |
| PARA_CNT_PINS | 0xFFFFFFFF | 32-bit vector | Pins with counter incrementers (`LPARA_CNT_PINS`) |
| PARA_OE_BOOT, PARA_OUT_BOOT, PARA_OD_BOOT | 0 | 32-bit vectors | Reset values of the GPIO pad flops and boot load values |
| PARA_ALT_BOOT_LO, PARA_ALT_BOOT_HI | 0 | 32-bit vectors | Boot load values of `gpio_alt_sel0`, `gpio_alt_sel1` |
| PARA_ALT_NUM | 2 | 0 to 2 | 0 removes the lock copy of the pad selection |
| PARA_SAFE_EN | 1 | 0, 1 | 0 removes the lock copies of the safe settings; safe event input ignored |
| PARA_OCHK_EN, PARA_APB_PAR_EN, PARA_CFG_CHK_EN | 1 | 0, 1 | 0 keeps the `ochk`, `par_err` or `cfg_err` bit of `gpio_sraw` at 0, also for an injection |
| PARA_ASIL_TARGET | 0 | 0, 1, 2 | 0 removes Safety control and ties its outputs to 0 |

## 7. FSMs

FSM lock, specified in TOP section 10.1:

![FSM lock](../figures/gpio_fsm_lock.svg)

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_LOCK_IDLE | Lock not armed | A `gpio_lock_set` write sets `gpio_sraw.lck_viol` | to ARMED on a key write of 0xC0DE5AFE |
| ENUM_ST_LOCK_ARMED | Accept one `gpio_lock_set` write | A `gpio_lock_set` write ORs its pins into the lock | to IDLE on any read or write event except a further key write of 0xC0DE5AFE, which keeps ARMED (TOP DEC-027) |

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01, MFN-02, MFN-03 | success: atomic writes, open-drain, readback | APB, events, `gpio_out`, pads, `gpio_in` | ![MWF-01](../figures/gpio_wf03_out_atomic.svg) |
| MWF-02 | MFN-04 | success: both-edge interrupt and clear | levels, events, raw, outputs | ![MWF-02](../figures/gpio_wf04_irq_both.svg) |
| MWF-03 | MFN-04 | corner: level interrupt set again | level, raw, APB clear | ![MWF-03](../figures/gpio_wf05_irq_level.svg) |
| MWF-04 | MFN-04 | corner: clear and set of raw in one cycle | APB, events, raw | ![MWF-04](../figures/gpio_wf21_raw_race.svg) |
| MWF-05 | MFN-06 | corner: count and clear in one cycle | edges, APB, count | ![MWF-05](../figures/gpio_wf09_edge_cnt.svg) |
| MWF-06 | MFN-07 | success: event output with masked interrupt | level, event, `o_evt_pin` | ![MWF-06](../figures/gpio_wf10_event.svg) |
| MWF-07 | MFN-05, MFN-08 | success: pattern match | levels, match, `o_int_sys` | ![MWF-07](../figures/gpio_wf11_pm.svg) |
| MWF-08 | MFN-09 | success and error: output DMA with a missed trigger | trigger, request, DMA write, `gpio_out` | ![MWF-08](../figures/gpio_wf15_dout.svg) |
| MWF-09 | MFN-10 | success and error: pin DMA with a missed edge | pin, request, acknowledge, miss | ![MWF-09](../figures/gpio_wf16_pin_dma.svg) |
| MWF-10 | MFN-11 | success and error: lock and violation | APB, FSM lock, `gpio_oe`, `o_pad_oe` | ![MWF-10](../figures/gpio_wf17_lock.svg) |
| MWF-11 | MFN-11 | error: key followed by another access | APB, events, FSM lock | ![MWF-11](../figures/gpio_wf22_lock_disarm.svg) |
| MWF-12 | MFN-12 | success: wake clear request | request and acknowledge toggles | ![MWF-12](../figures/gpio_wf08_wake.svg) |
| MWF-13 | MFN-04 | corner: reset release | valid flags, raw | ![MWF-13](../figures/gpio_wf18_reset.svg) |

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| gpio_oe.oe, gpio_od.od | rwi | Pad drive; reloaded for locked pins |
| gpio_out.out | rwi | Pad data; loaded by atomic and masked writes |
| gpio_out_set.set, gpio_out_clr.clr, gpio_out_tgl.tgl, gpio_dout_data.data | wo | Atomic and masked updates with the write event |
| gpio_in.in, gpio_sync_en.sync | ro, rw | Readback |
| gpio_irq_raw.p0 to p31, gpio_irq_en, gpio_irq_inj, gpio_irq_sts | w1c, rw, rw, ro | Pin interrupts |
| gpio_det_en.det, gpio_int_lvl.lvl, gpio_int_pol.pol, gpio_int_both.both | rw | Trigger type and detection |
| gpio_sraw, gpio_sen, gpio_sinj, gpio_ssts (all fields) | w1c, rw, rw, ro | System interrupts |
| gpio_cnt_en.en, gpio_cnt_fall.fall, gpio_cnt_both.both, gpio_ecnt_i.cnt | rw, w1c | Edge counters |
| gpio_evt_en.en | rw | Event outputs |
| gpio_pm_mask_K, gpio_pm_val_K, gpio_pm_ctrl_K, gpio_pm_sts | rw, ro | Pattern match |
| gpio_lock_key.key, gpio_lock_set.pin, gpio_lock_sts.pin | wo, wo, ro | Lock |
| gpio_dout_ctrl, gpio_dout_mask, gpio_pdma_ctrl_K | rw | DMA control |
| gpio_wake_sts.pin, gpio_wake_clr.clr | ro, wo | Wake status and clear |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB | 500 MHz | 30 FO4 | DP-002: 32-bit edge-count increment with a logarithmic carry, about 16 FO4; DP-003 pattern match 12 FO4; DP-004 output merge 10 FO4 | Within target; no pipeline |

Area and power estimate: about 6 kGE for CFG-FULL at 8 pins, dominated by the 8 x 32 incrementers (shared hardware is not possible because counters update in the same cycle). Counters toggle only when enabled.

## 11. Reset, errors and corner cases

Reset clears every register of this module; event detection waits for the synchronized valid flag (WF-018). Errors are reported as `gpio_sraw` bits (TOP section 12). Simultaneous events: raw set wins over clear per pin; increment wins over clear; any access after the key write disarms the lock, except another valid key write (TOP DEC-027); a trigger while pending is counted as missed.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 to MFN-03 | simulation and formal | SVA-002 open-drain; random atomic writes against a model |
| MFN-04, MFN-05 | simulation | Five trigger types x detect enable x mask x injection (COV-001, COV-002) |
| MFN-06 to MFN-10 | simulation | WF-009 to WF-016 scenarios with random timing |
| MFN-11 | formal | SVA-003: locked `o_gpio_oe`, `o_alt_sel_nxt` and `o_safe_*` never change |
| MFN-13 | simulation | TEST-021: boot load with CFG-SAFE16 |
| MFN-14 | simulation | TEST-023 to TEST-026: one system event per safety source |

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Confirm the cycle of `o_reg_wr_en` against the generated CSR (ASM-003) before RTL | RTL designer | closed 2026-12-23: confirmed from the generated RTL, see ASM-003 of the TOP file |
