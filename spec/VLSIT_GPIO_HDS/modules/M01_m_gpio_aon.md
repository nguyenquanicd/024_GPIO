---
module: "m_gpio_aon"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.0-draft2"
---

# M01. m_gpio_aon module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_aon` |
| Parent and instance names | `m_gpio_top` / `u_aon` |
| Purpose | Always-on input path of every pin: pad synchronizer, two-sample glitch filter, optional debounce and optional wake-up detector with sticky status, working while the register clock is stopped |
| TOP requirements implemented | REQ-FUNC-005, REQ-FUNC-012, REQ-FUNC-013, REQ-CLK-002, REQ-CLK-003, REQ-RESET-002, REQ-PARAM-004 (debounce pins), REQ-PARAM-006 |
| Clock and reset domains | CLK-AON (`i_clk_aon`) with RST-AON released by `u_rst_sync_aon`; the level path is reset by `i_rst_n_lvl`, the same reset delayed by `u_rst_lvl` (TOP DEC-031); the clear ready flag is reset by `i_rst_n_hs`, which a reset of either domain asserts (TOP DEC-029); inputs from CLK-APB are quasi-static settings and the clear toggle (TOP 7.2, CDC-004, CDC-005) |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Pad synchronizer of PARA_SYNC_STAGES flops per pin | Always | REQ-CLK-002, REQ-PARAM-006 |
| MF-02 | Two-sample glitch filter and valid flag after reset | Always | REQ-FUNC-005, REQ-RESET-002 |
| MF-03 | Debounce with shared tick prescaler and per-pin stable counter | PARA_DBNC_EN = 1, pins of PARA_DBNC_PINS | REQ-FUNC-012 |
| MF-04 | Wake-up edge detector with sticky status and wake request | PARA_WAKE_EN = 1 | REQ-FUNC-013, REQ-CLK-003 |
| MF-05 | Toggle handshake for the wake status clear | PARA_WAKE_EN = 1 | REQ-FUNC-013 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Filter a pad level | Pad level change held 2 AON cycles | `o_lvl_aon[i]` follows | PARA_SYNC_STAGES + 2 AON (4 with 2 stages) | REQ-FUNC-005 |
| MFN-02 | Reject a glitch | Pad pulse shorter than 2 AON cycles | `o_lvl_aon[i]` unchanged | none | REQ-FUNC-005 |
| MFN-03 | Debounce a level | Filtered level stable for len ticks | `o_lvl_aon[i]` follows the debounced level | len x (presc + 1) + 4 AON | REQ-FUNC-012 |
| MFN-04 | Detect a wake edge | Selected edge of the debounced level of an enabled pin | `o_wake_sts[i]` and `o_int_wake` set | 1 AON after the filtered edge | REQ-FUNC-013 |
| MFN-05 | Clear wake status | Change of the synchronized request toggle | Masked status bits cleared, acknowledge toggles | PARA_SYNC_STAGES + 2 AON after the request toggle (4 with 2 stages) | REQ-FUNC-013 |
| MFN-06 | Report validity after reset | RST-AON released | `o_vld_aon` set 2 cycles after the levels hold the pad values; it falls at once with `i_rst_n_aon`, before the levels are cleared | PARA_SYNC_STAGES + 4 AON after `i_rst_n_lvl` is released; 3 x PARA_SYNC_STAGES + 5 AON after the reset pin | REQ-RESET-002 (DEC-031) |
| MFN-07 | Report that the clear handshake is idle after a reset | `i_rst_n_hs` released | `o_clr_rdy` set | 4 AON | REQ-FUNC-013 (DEC-029) |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| u_sync_pad | instance (`m_vlsit_afifo_cell_sync`) | Synchronizer of `i_pad_in` per pin, PARA_SYNC_STAGES flops | PARA_SYNC_STAGES x PARA_PIN_NUM flops | `i_pad_in` | Glitch filter |
| Glitch filter | function | Keeps the previous synchronized sample; loads the filtered level when the current and previous samples are equal. After `i_rst_n_lvl` it counts until the synchronizers hold the pad level and marks the level path as initialized with the first load; the valid flag needs two initialized cycles in a row, because after a short reset the first one may still show the time before it (TOP DEC-031) | `reg_pad_d`, `reg_lvl_flt` (PARA_PIN_NUM each), `reg_vld_cnt` (3), `reg_lvl_init` (1), `reg_init_d` (1), `reg_vld` (1) | u_sync_pad, u_sync_cfg | Debounce |
| Debounce | function | Down-counting tick prescaler shared by all pins; per pin a candidate level and a 4-bit stable counter that restarts on every change and accepts the candidate after len ticks; when the pin's debounce enable is 0, and after a reset until the level path is initialized, the accepted level loads the next filtered level, so it equals the filtered level in every cycle; the output is always the accepted-level flop, without logic behind it (TOP CDC-003, DEC-030); the counter exists only for pins of `LPARA_DBNC_PINS`, other pins pass the glitch-filtered level | `reg_presc_cnt` (20), `reg_dbnc_cnt` (4 x PARA_PIN_NUM), `reg_lvl_dbnc` (PARA_PIN_NUM) | Glitch filter, u_sync_cfg | Wake detector, `o_lvl_aon`, `o_vld_aon` |
| u_sync_cfg | instance (`m_vlsit_afifo_cell_sync`) | Synchronizes the debounce and wake settings, the clear request toggle and, per pin, the clear mask (RTL instances `u_sync_mask`, TOP DEC-030); the debounce settings are reset by `i_rst_n_lvl`, the others by `i_rst_n_aon` | PARA_SYNC_STAGES flops per bit | `i_dbnc_*`, `i_wake_*`, `i_clr_req_tgl`, `i_clr_mask` | Glitch filter, Debounce, Wake detector, Clear handshake |
| Clear handshake | function | Detects a change of the synchronized request toggle and one cycle later pulses the clear with the synchronized mask and toggles the acknowledge; the extra cycle covers a mask bit that arrives one cycle after the toggle (TOP DEC-030). After a reset of either domain the clear ready flag, a shift register that loads 1, stays 0 until 4 AON cycles after the synchronous release, when an old request toggle has left u_sync_cfg and the acknowledge has settled (TOP DEC-029) | `reg_req_d` (1), `reg_req_d2` (1), `reg_ack_tgl` (1), `reg_rdy_dly` (4) | u_sync_cfg, `i_rst_n_hs` | Wake detector, `o_clr_ack_tgl`, `o_clr_rdy` |
| Wake detector | function | Keeps the previous debounced level, detects the selected edge of enabled pins once valid, sets the sticky status (a set wins over a clear in the same cycle) and drives the wake request | `reg_lvl_wd` (PARA_PIN_NUM), `reg_wake_sts` (PARA_PIN_NUM), `reg_int_wake` (1) | Debounce, Clear handshake, u_sync_cfg | `o_wake_sts`, `o_int_wake` |

Update, hold, reset and priority: every register resets to 0. `i_rst_n_lvl` resets the level path (`u_sync_pad`, the debounce settings of `u_sync_cfg`, `reg_pad_d`, `reg_lvl_flt`, `reg_vld_cnt`, `reg_lvl_init`, `reg_presc_cnt`, `reg_dbnc_cnt`, `reg_lvl_dbnc`), `i_rst_n_hs` resets `reg_rdy_dly`, and `i_rst_n_aon` resets the rest. The prescaler reloads `presc` when it reaches 0 and gives one tick. A wake set has priority over a clear of the same bit (WF-020).

### 4.2 Block diagram

![m_gpio_aon block diagram](figures/M01_aon_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M01_aon_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "AON",
      "(m_gpio_aon)"
    ],
    "block_label": [
      "AON",
      "(m_gpio_aon)"
    ],
    "block_row": [
      "m_gpio_aon",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_aon frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "frame_interfaces": [
    "PADI",
    "ACFG",
    "CREQ",
    "LVL",
    "WSTS",
    "CACK"
  ],
  "blocks": [
    {
      "key": "PSYN",
      "label": [
        "u_sync_pad",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 280,
      "row": 0,
      "col": 0,
      "row_name": "u_sync_pad (m_vlsit_afifo_cell_sync)",
      "function": "Two-flop synchronizer per pin from the pad to the always-on clock.",
      "source": "Section 4.1"
    },
    {
      "key": "GLF",
      "label": [
        "Glitch filter",
        "(function)"
      ],
      "width": 140,
      "row": 0,
      "col": 1,
      "row_name": "Glitch filter (function)",
      "function": "Accepts a new level when two consecutive synchronized samples are equal; holds the valid flag after reset.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "DBN",
      "label": [
        "Debounce",
        "(function)"
      ],
      "width": 120,
      "row": 0,
      "col": 2,
      "row_name": "Debounce (function)",
      "function": "Shared tick prescaler and a stable-length counter per pin; passes the filtered level unchanged when disabled.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "CSYN",
      "label": [
        "u_sync_cfg",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 280,
      "row": 1,
      "col": 0,
      "row_name": "u_sync_cfg (m_vlsit_afifo_cell_sync)",
      "function": "Synchronizes the quasi-static settings and the clear request toggle to the always-on clock.",
      "source": "Section 4.1"
    },
    {
      "key": "CLR",
      "label": [
        "Clear handshake",
        "(function)"
      ],
      "width": 160,
      "row": 1,
      "col": 1,
      "row_name": "Clear handshake (function)",
      "function": "Turns a request toggle change into one clear pulse with the mask, returns the acknowledge toggle, and reports clear ready 4 cycles after a reset is released.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "WAKE",
      "label": [
        "Wake detector",
        "(function)"
      ],
      "width": 140,
      "row": 1,
      "col": 2,
      "row_name": "Wake detector (function)",
      "function": "Detects the selected edges of enabled pins, keeps the sticky wake status and drives the wake-up request.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "PSY",
      "src": "PSYN",
      "src_side": "R",
      "dst": "GLF",
      "dst_side": "L"
    },
    {
      "id": "FLT",
      "src": "GLF",
      "src_side": "R",
      "dst": "DBN",
      "dst_side": "L"
    },
    {
      "id": "DBL",
      "src": "DBN",
      "src_side": "B",
      "dst": "WAKE",
      "dst_side": "T"
    },
    {
      "id": "CTG",
      "src": "CSYN",
      "src_side": "R",
      "dst": "CLR",
      "dst_side": "L"
    },
    {
      "id": "CMSK",
      "src": "CLR",
      "src_side": "R",
      "dst": "WAKE",
      "dst_side": "L"
    },
    {
      "id": "SCFG",
      "src": "CSYN",
      "src_side": "T",
      "dst": "GLF",
      "dst_side": "B"
    }
  ],
  "externals": [
    {
      "id": "PADI",
      "block": "PSYN",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "i_pad_in"
      ]
    },
    {
      "id": "ACFG",
      "block": "CSYN",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "ACFG",
        "i_dbnc_*, i_wake_*"
      ]
    },
    {
      "id": "CREQ",
      "block": "CSYN",
      "side": "L",
      "dir": "in",
      "pos": 1,
      "text": [
        "CREQ",
        "i_clr_req_tgl, i_clr_mask"
      ]
    },
    {
      "id": "LVL",
      "block": "DBN",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "LVL",
        "o_lvl_aon"
      ]
    },
    {
      "id": "WSTS",
      "block": "WAKE",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "WSTS",
        "o_int_wake"
      ]
    },
    {
      "id": "CACK",
      "block": "CLR",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "o_clr_ack_tgl, o_clr_rdy"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "PADI",
      "name": "Pad inputs",
      "category": "custom",
      "active": "pad ring -> u_aon",
      "signals": "i_pad_in"
    },
    {
      "id": "ACFG",
      "name": "Always-on settings",
      "category": "custom",
      "active": "u_csr -> u_aon",
      "signals": "i_dbnc_en, i_dbnc_presc, i_dbnc_len, i_wake_en, i_wake_fall, i_wake_both"
    },
    {
      "id": "CREQ",
      "name": "Wake clear request",
      "category": "custom",
      "active": "u_ctrl -> u_aon",
      "signals": "i_clr_req_tgl, i_clr_mask"
    },
    {
      "id": "LVL",
      "name": "Filtered levels",
      "category": "custom",
      "active": "u_aon -> u_ctrl",
      "signals": "o_lvl_aon, o_vld_aon"
    },
    {
      "id": "WSTS",
      "name": "Wake status and request",
      "category": "custom",
      "active": "u_aon -> u_ctrl, power controller",
      "signals": "o_wake_sts, o_int_wake"
    },
    {
      "id": "CACK",
      "name": "Wake clear acknowledge and ready",
      "category": "custom",
      "active": "u_aon -> u_ctrl",
      "signals": "o_clr_ack_tgl, o_clr_rdy"
    },
    {
      "id": "PSY",
      "name": "Synchronized pad levels",
      "category": "custom",
      "active": "u_sync_pad -> Glitch filter",
      "signals": "w_pad_sync"
    },
    {
      "id": "FLT",
      "name": "Filtered levels",
      "category": "custom",
      "active": "Glitch filter -> Debounce",
      "signals": "w_lvl_flt, reg_vld"
    },
    {
      "id": "DBL",
      "name": "Debounced levels",
      "category": "custom",
      "active": "Debounce -> Wake detector",
      "signals": "w_lvl_dbnc, reg_vld"
    },
    {
      "id": "SCFG",
      "name": "Synchronized settings",
      "category": "custom",
      "active": "u_sync_cfg -> Glitch filter, Debounce, Wake detector",
      "signals": "w_dbnc_en_s, w_dbnc_presc_s, w_dbnc_len_s, w_wake_en_s, w_wake_fall_s, w_wake_both_s"
    },
    {
      "id": "CTG",
      "name": "Synchronized request toggle",
      "category": "custom",
      "active": "u_sync_cfg -> Clear handshake",
      "signals": "w_clr_req_tgl_s"
    },
    {
      "id": "CMSK",
      "name": "Clear pulse",
      "category": "custom",
      "active": "Clear handshake -> Wake detector",
      "signals": "w_wake_clr, w_wake_clr_mask"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. m_gpio_aon block diagram. Source: `figures/M01_aon_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_aon | input | 1 | clock | CLK-AON | N/A: clock | Always-on clock | top `i_clk_aon` |
| i_rst_n_aon | input | 1 | reset | CLK-AON | 0 in reset | Synchronized always-on reset | u_rst_sync_aon |
| i_rst_n_lvl | input | 1 | reset | CLK-AON | 0 in reset | Reset of the level path: `i_rst_n_aon` delayed in CLK-AON, both edges synchronous | u_rst_lvl |
| i_rst_n_hs | input | 1 | reset | CLK-AON | 0 in reset | Reset of the clear ready flag: asserted by a reset of either domain, released in CLK-AON | u_rst_sync_hs |
| i_pad_in | input | PARA_PIN_NUM | level | async | pad | Pad levels | top `i_pad_in` |
| i_dbnc_en | input | PARA_PIN_NUM | static | CLK-APB (quasi-static) | 0 | Debounce enable per pin | u_csr `o_gpio_dbnc_en_en` |
| i_dbnc_presc | input | 20 | static | CLK-APB (quasi-static) | 0 | Tick prescaler | u_csr `o_gpio_dbnc_cfg_presc` |
| i_dbnc_len | input | 4 | static | CLK-APB (quasi-static) | 0 | Stable length | u_csr `o_gpio_dbnc_cfg_len` |
| i_wake_en | input | PARA_PIN_NUM | static | CLK-APB (quasi-static) | 0 | Wake enable per pin | u_csr `o_gpio_wake_en_en` |
| i_wake_fall | input | PARA_PIN_NUM | static | CLK-APB (quasi-static) | 0 | Wake falling-edge select | u_csr `o_gpio_wake_fall_fall` |
| i_wake_both | input | PARA_PIN_NUM | static | CLK-APB (quasi-static) | 0 | Wake both-edge select | u_csr `o_gpio_wake_both_both` |
| i_clr_req_tgl | input | 1 | level (toggle) | CLK-APB | 0 | Wake clear request toggle | u_ctrl `o_clr_req_tgl` |
| i_clr_mask | input | PARA_PIN_NUM | data (valid while the request toggle differs from the acknowledge) | CLK-APB | 0 | Pins to clear | u_ctrl `o_clr_mask` |
| o_lvl_aon | output | PARA_PIN_NUM | level | CLK-AON | 0 | Filtered and debounced levels | u_ctrl `i_lvl_aon` |
| o_vld_aon | output | 1 | level | CLK-AON | 0 | Levels valid after reset | u_ctrl `i_vld_aon` |
| o_wake_sts | output | PARA_PIN_NUM | level | CLK-AON | 0 | Sticky wake status | u_ctrl `i_wake_sts` |
| o_int_wake | output | 1 | level | CLK-AON | 0 | Wake-up request | top `o_int_wake` |
| o_clr_ack_tgl | output | 1 | level (toggle) | CLK-AON | 0 | Wake clear acknowledge toggle | u_ctrl `i_clr_ack_tgl` |
| o_clr_rdy | output | 1 | level | CLK-AON | 0 | Clear ready: 1 when no request from before a reset is left in the handshake | u_ctrl `i_clr_rdy` |

### 5.2 Interface groups and protocol

- Pad input: asynchronous; TOP 6.2.
- Settings: quasi-static; software changes them only while the feature is disabled (TOP 11.2.8, 11.2.9, CDC-005).
- Wake clear: toggle handshake with a synchronized mask (TOP CDC-004): u_ctrl holds `i_clr_mask` stable and toggles `i_clr_req_tgl`; this module clears the masked bits one cycle after the synchronized toggle changes and toggles `o_clr_ack_tgl` at the same clock edge. u_ctrl ignores clear writes until the acknowledge returns (TOP DEC-028) and, after a reset of either domain, until it sees `o_clr_rdy` = 1 (TOP DEC-029).
- Levels and status to u_ctrl: independent single-bit levels, synchronized by u_ctrl (CDC-003, CDC-006).

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_PIN_NUM | 8 | 1 to 32 | Width of the per-pin ports and logic |
| PARA_DBNC_EN | 1 | 0, 1 | 0 removes Debounce; `o_lvl_aon` is the glitch-filtered level |
| PARA_DBNC_PINS | 0xFFFFFFFF | 32-bit vector | Pins with a debounce counter (`LPARA_DBNC_PINS` = mask AND the pin mask) |
| PARA_SYNC_STAGES | 2 | 2, 3 | Flops of `u_sync_pad`, `u_sync_cfg` and the mask synchronizers; filtered-level latency + 1 with 3 |
| PARA_WAKE_EN | 1 | 0, 1 | 0 removes Wake detector and Clear handshake; `o_wake_sts`, `o_int_wake`, `o_clr_ack_tgl` and `o_clr_rdy` tied to 0 |

## 7. FSMs

None: the module holds filters, counters and status flags only; the wake clear handshake is a toggle pair, not a state machine.

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-02 | error: glitch rejected | `i_clk_aon`, `i_pad_in`, synchronizer, `w_lvl_aon` | ![MWF-01](../figures/gpio_wf06_glitch.svg) |
| MWF-02 | MFN-03 | success: bouncing key | tick, filtered level, stable count, debounced level | ![MWF-02](../figures/gpio_wf07_debounce.svg) |
| MWF-03 | MFN-01, MFN-04, MFN-05 | success: wake and clear with the register clock stopped | clocks, pad, status, `o_int_wake`, toggles | ![MWF-03](../figures/gpio_wf08_wake.svg) |
| MWF-04 | MFN-04, MFN-05 | corner: clear and new edge in one cycle | clear pulse, wake edges, status | ![MWF-04](../figures/gpio_wf20_wake_race.svg) |
| MWF-05 | MFN-06 | corner: reset release with a high pad | resets, levels, valid flags | ![MWF-05](../figures/gpio_wf18_reset.svg) |

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| gpio_dbnc_en.en | rw | Debounce enable per pin |
| gpio_dbnc_cfg.presc, gpio_dbnc_cfg.len | rw | Tick period and stable length |
| gpio_wake_en.en, gpio_wake_fall.fall, gpio_wake_both.both | rw | Wake enable and edge |
| gpio_wake_sts.pin | ro | Reports `o_wake_sts` after synchronization in u_ctrl |
| gpio_wake_clr.clr | wo | Source of the clear mask (through u_ctrl) |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-AON | 100 MHz | 60 FO4 | DP-007: 20-bit prescaler decrement and zero detect, about 14 FO4 (prefix decrement) | Within target; no pipeline |

Area and power estimate: about 9 flops per pin plus 26 shared flops and the setting and mask synchronizers (PARA_SYNC_STAGES flops per bit); about 1.5 kGE at 8 pins. Activity is limited to the prescaler and pins that toggle, which keeps sleep power low (PPA-003).

## 11. Reset, errors and corner cases

All state resets to 0 on RST-AON, the level path a few cycles later (`i_rst_n_lvl`), the clear ready flag on a reset of either domain. `o_vld_aon` falls before the levels are cleared and rises after they hold the pad values, so neither u_ctrl nor the wake detector sees a reset level as an edge (REQ-RESET-002, TOP DEC-031, WF-018). A pad pulse shorter than two AON cycles is ignored (WF-006). A wake edge in the cycle of a clear keeps the bit set (WF-020). A change of a setting while the feature is enabled may give one spurious event; the software sequences forbid it (TOP 11.2).

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01, MFN-02 | simulation | Pulses of 1, 2 and 3 AON cycles at clock ratios 1, 5 and 3000 |
| MFN-03 | simulation | Bounce bursts shorter and longer than len ticks; presc 0 and max |
| MFN-04, MFN-05 | simulation | Wake with `i_clk_apb` stopped; clear race of WF-020 |
| MFN-06 | simulation, formal | AON-only and APB-only resets with pads high, debounce on and off, next to an APB clock edge |
| MFN-07 | formal, simulation | Mask stable and bound of the first clear after a reset of either domain; clear written in and after the wait time |
| CDC | CDC tool | CDC-002, CDC-004, CDC-005 structures recognized |

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Confirm that PARA_SYNC_STAGES = 2 meets the MTBF target at 100 MHz in the target library, or select 3 (DEP-002, FEAT-024) | SoC library owner | open |
