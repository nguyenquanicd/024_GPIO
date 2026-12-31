---
module: "m_gpio_pad"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.1"
---

# M05. m_gpio_pad module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_pad` |
| Parent and instance names | `m_gpio_top` / `u_pad` |
| Purpose | Pad boundary of the IP: selects the pad source of each pin (GPIO, alternate function 0 or 1), forces the safe state without a clock, gives each alternate function its input or idle level, checks the pad level against the driven level and checks the parity of the pad configuration |
| TOP requirements implemented | REQ-FUNC-021 to REQ-FUNC-026, REQ-FUNC-032 and REQ-FUNC-034 (safe level), REQ-PARAM-005 (selection copy), REQ-PARAM-006 (request synchronizers) |
| Clock and reset domains | CLK-APB with RST-APB; the safe override and the alternate paths are combinational and need no clock |
| Hierarchy decision | DEC-009 of the TOP specification: about 300 RTL lines in five function blocks; kept apart from `m_gpio_ctrl` (10 function blocks) so that the feedthrough paths of EXC-004 and EXC-005 sit at one module boundary |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Pad source selection per pin from a registered copy with the boot value as reset value | `PARA_ALT_NUM` >= 1; GPIO only otherwise | REQ-FUNC-021, REQ-PARAM-005 |
| MF-02 | Alternate input with idle level | `PARA_ALT_NUM` >= 1 | REQ-FUNC-022 |
| MF-03 | Clockless safe override with optional hold | `PARA_SAFE_EN` = 1 | REQ-FUNC-023, REQ-FUNC-024 |
| MF-04 | Output loopback check | `PARA_OCHK_EN` = 1 | REQ-FUNC-025 |
| MF-05 | Configuration parity check with injection | `PARA_CFG_CHK_EN` = 1 | REQ-FUNC-026 |
| MF-06 | Safe level on an alarm, without a clock | PARA_ASIL_TARGET >= 1 | REQ-FUNC-032 |
| MF-07 | Second control of the safe state: majority of three request synchronizers, second hold flag, compare | PARA_ASIL_TARGET = 1 or 2 | REQ-FUNC-034 |
| MF-08 | Second override on the pads from the settings of the lockstep copy | PARA_ASIL_TARGET = 2 | REQ-FUNC-034 |
| MF-08 | Loopback alarm of the watched pins and its test injection | PARA_ASIL_TARGET >= 1 | REQ-FUNC-032, REQ-FUNC-033 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Select pad source | Change of `i_alt_sel_nxt` | `o_pad_out`, `o_pad_oe` follow the new source | 1 (selection copy) | REQ-FUNC-021 |
| MFN-02 | Pass alternate signals | Change of `i_alt0_out`, `i_alt0_oe`, `i_alt1_out`, `i_alt1_oe` | Pads follow | 0 (combinational) | REQ-FUNC-021 |
| MFN-03 | Alternate input | Change of `i_pad_in` or of the selection | `o_alt0_in`, `o_alt1_in` show the pad or `i_alt_idle` | 0 (combinational) | REQ-FUNC-022 |
| MFN-04 | Safe override | `i_safe_req` = 1 or hold = 1 | Safe pins show `i_safe_oe`, `i_safe_val` | 0 (combinational) | REQ-FUNC-023 |
| MFN-05 | Safe hold | Rising edge of the synchronized request; with a safety level of the majority of three synchronizers (TOP DEC-048) | hold set when `i_safe_latch` = 1; with a safety level both hold flags, with the setting of 2 cycles before (TOP DEC-045) | PARA_SYNC_STAGES + 1 | REQ-FUNC-024 |
| MFN-06 | Safe release | `i_safe_rel_we` with the synchronized request 0; with a safety level the majority | Hold cleared | 1; 3 with a safety level (TOP DEC-045, DEC-048) | REQ-FUNC-024 |
| MFN-07 | Loopback check | Mismatch on `i_ochk_len` consecutive ticks | `o_ochk_set` bit, one cycle; the event of all pins is formed in u_core (DEC-042) | len x (presc + 1) + 1 | REQ-FUNC-025 |
| MFN-08 | Configuration check | Parity of a protected value differs from its stored parity outside its update window | `o_cfg_err_evt` pulse | 1 | REQ-FUNC-026 |
| MFN-09 | Safe level on an alarm | `i_force_p` = 1 | Pins with `i_safe_en` = 1 go to their safe state | 0 (combinational) | REQ-FUNC-032 |
| MFN-10 | Second override (level 2) | `i_safe_req` = 1, second hold flag, or `i_force_n` = 0 | Pins with `i_safe_en_r` = 1 go to the safe state of the copy settings, also when the first override fails | 0 (combinational) | REQ-FUNC-034 |
| MFN-11 | Compare of the safe control (level 1 and 2) | One of the three synchronizers differs from the majority, the two hold flags differ, or `i_inj_dup` | `o_dup_err` = 1 for as long as the difference lasts; one cycle for an injection | 4 cycles of difference in a row + 1 | REQ-FUNC-034 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| u_sync_safe | child instance (`m_vlsit_afifo_cell_sync`) | Synchronizes `i_safe_req` to CLK-APB with PARA_SYNC_STAGES flops (CDC-008) | PARA_SYNC_STAGES flops | `i_safe_req` (port) | `w_req1_s` (Safe control, Safe path 2) |
| u_dont_touch_sync_safe_r, u_dont_touch_sync_safe_v | child instances (`m_vlsit_afifo_cell_sync`), inside Safe path 2 in the diagram | Second and third synchronizer of `i_safe_req`, in the reset of the copy; present with PARA_ASIL_TARGET = 1 or 2 (TOP DEC-048) | PARA_SYNC_STAGES flops each | `i_safe_req` (port) | `w_req2_s`, `w_req3_s` (Safe path 2) |
| Safe control | function | Edge detect of the synchronized request, hold flag with latch and release, clockless active term `w_safe_act` = (`i_safe_req` OR `reg_safe_hold`) AND PARA_SAFE_EN | `reg_safe_req_d`, `reg_safe_hold` | `w_req_v` (the majority from Safe path 2, or `w_req1_s` without a safety level), `i_safe_req`, `i_safe_latch`, `i_safe_rel_we` | `w_safe_act` (Pad mux); `o_safe_req_s`, `o_safe_hold` (port) |
| Safe path 2 | function | Level 1 and 2: majority `w_req_v` of the three synchronizers, second hold flag from the settings of the lockstep copy in the reset of the copy, delay of the latch setting and the release write of Safe control by 2 cycles, compare of the majority with each synchronizer and of the two hold flags. Level 2 also: second override on the pads with the settings of the copy and `i_force_n` | hold flag, edge flop, filter (2), error, injection, 4 delay flops | `w_req1_s`, `i_safe_req`, `i_safe_*_r`, `i_rst_n_r`, `i_force_n`, Safe control | `w_req_v` (Safe control), Pad mux, `o_safe_hold_r`, `o_dup_err` |
| Pad mux | function | Selection copy `reg_alt_sel` (reset value {`PARA_ALT_BOOT_HI`, `PARA_ALT_BOOT_LO`} cut to 2 x PARA_PIN_NUM bits, loads `i_alt_sel_nxt` every cycle); per pin 3-way source mux, then the safe override per pin with `i_safe_en` | `reg_alt_sel` (2 x PARA_PIN_NUM) | `i_gpio_out`, `i_gpio_oe`, alternate inputs, `w_safe_act`, `i_safe_en`, `i_safe_oe`, `i_safe_val` | `o_pad_out`, `o_pad_oe` (port); `reg_alt_sel` (Alt input gate, Config check); `w_chk_ok`, `w_drv_out`, `w_drv_oe` (Loopback check): the driven value from `i_gpio_*` and the safe state with `w_req_v` or the hold flag, CLK-APB flops only (TOP DEC-030) |
| Alt input gate | function | Per pin and function: `o_altK_in` = selected ? `i_pad_in` : `i_alt_idle` | none | `reg_alt_sel`, `i_pad_in`, `i_alt_idle` | `o_alt0_in`, `o_alt1_in` (port) |
| Loopback check | function | Tick prescaler, per-pin mismatch counter restarted by any change of the driven value or of the enable, report at `i_ochk_len` (0 treated as 1), saturating; at safety level 1 and 2 the test injection acts on the lowest watched pin under check, found in two stages: lowest group of 4 pins, then lowest pin in it (TOP DEC-044) | `reg_ochk_presc_cnt` (8 bits), `reg_ochk_cnt` (4 x PARA_PIN_NUM), `reg_drv_d` (2 x PARA_PIN_NUM) | `w_chk_ok`, `w_drv_out`, `w_drv_oe`, `i_pad_sync`, `i_ochk_en`, `i_ochk_presc`, `i_ochk_len` | `o_ochk_set` (port) |
| Config check | function | Parity of 8 protected values (`i_reg_oe`, `i_reg_od`, `reg_alt_sel` low and high half, `i_reg_safe_en`, `i_reg_safe_oe`, `i_reg_safe_val`, `i_reg_safe_ctrl`); stored parity reloads while the check is off, during the 3-cycle window that starts with `i_cfg_upd[k]` (registered in `m_gpio_ctrl`, high in the first cycle with the new value, DEC-017) and in the cycle after a mismatch, so one corruption gives one `o_cfg_err_evt` pulse (DEC-016); injection inverts entry 0 on a rising edge of `i_cchk_inj` | `reg_par` (8), `reg_upd_win` (8 x 2-bit counters), `reg_inj_d` | `i_cchk_en`, `i_cchk_inj`, protected values, `i_cfg_upd`, `reg_alt_sel` | `o_cfg_err_evt` (port) |

Each disabled option keeps its ports; its function block is in a generate branch whose other branch ties the outputs to 0 (safe, loopback, configuration check) or makes the pads equal the GPIO values (`PARA_ALT_NUM` = 0), so every register has a load in every build (R-100 of the RTL rules).

### 4.2 Block diagram

![m_gpio_pad block diagram](figures/M05_pad_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M05_pad_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 120,
    "gap_v": 160,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "PAD",
      "(m_gpio_pad)"
    ],
    "block_label": [
      "PAD",
      "(m_gpio_pad)"
    ],
    "block_row": [
      "m_gpio_pad",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_pad frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "blocks": [
    {
      "key": "SSYN",
      "label": [
        "u_sync_safe",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 280,
      "row": 0,
      "col": 0,
      "row_name": "u_sync_safe (m_vlsit_afifo_cell_sync)",
      "function": "Synchronizes the safe request to the register clock with PARA_SYNC_STAGES flops.",
      "source": "Section 4.1"
    },
    {
      "key": "SAFE",
      "label": [
        "Safe control",
        "(function)"
      ],
      "width": 180,
      "row": 0,
      "col": 1,
      "row_name": "Safe control (function)",
      "function": "Detects the rising edge of the synchronized request, keeps the hold flag and forms the clockless safe active term.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "MUX",
      "label": [
        "Pad mux",
        "(function)"
      ],
      "width": 120,
      "row": 0,
      "col": 2,
      "row_name": "Pad mux (function)",
      "function": "Holds the registered pad selection and drives each pad from GPIO, an alternate function or the safe state.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "AIN",
      "label": [
        "Alt input gate",
        "(function)"
      ],
      "width": 160,
      "row": 0,
      "col": 3,
      "row_name": "Alt input gate (function)",
      "function": "Gives each alternate function the pad level when it owns the pin and the idle level otherwise.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "CCHK",
      "label": [
        "Config check",
        "(function)"
      ],
      "width": 140,
      "row": 1,
      "col": 0,
      "row_name": "Config check (function)",
      "function": "Compares the parity of the protected configuration with the parity stored at its last legal update.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "OCHK",
      "label": [
        "Loopback check",
        "(function)"
      ],
      "width": 160,
      "row": 1,
      "col": 2,
      "row_name": "Loopback check (function)",
      "function": "Counts check ticks with a pad level different from the driven level and reports the pin at the programmed length.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "SAF2",
      "label": [
        "Safe path 2",
        "(function)"
      ],
      "width": 140,
      "row": 2,
      "col": 1,
      "row_name": "Safe path 2 (function)",
      "function": "Second control of the safe state with vote and compare (level 1 and 2); second override (level 2).",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "SSY",
      "src": "SSYN",
      "src_side": "R",
      "dst": "SAFE",
      "dst_side": "L"
    },
    {
      "id": "ACT",
      "src": "SAFE",
      "src_side": "R",
      "dst": "MUX",
      "dst_side": "L"
    },
    {
      "id": "SEL",
      "src": "MUX",
      "src_side": "R",
      "dst": "AIN",
      "dst_side": "L"
    },
    {
      "id": "DRV",
      "src": "MUX",
      "src_side": "B",
      "dst": "OCHK",
      "dst_side": "T"
    },
    {
      "id": "ACT2",
      "src": "SAF2",
      "src_side": "R",
      "dst": "MUX",
      "dst_side": "B"
    },
    {
      "id": "SCP",
      "src": "MUX",
      "src_side": "B",
      "dst": "CCHK",
      "dst_side": "R"
    }
  ],
  "externals": [
    {
      "id": "SAFR",
      "block": "SSYN",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "SAFR",
        "i_safe_req"
      ]
    },
    {
      "id": "SCF",
      "block": "SAFE",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "SCF",
        "i_safe_*"
      ]
    },
    {
      "id": "SST",
      "block": "SAFE",
      "side": "T",
      "dir": "out",
      "pos": 1,
      "text": [
        "SST",
        "o_safe_*"
      ]
    },
    {
      "id": "SRC",
      "block": "MUX",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "SRC",
        "i_gpio_*, i_alt*"
      ]
    },
    {
      "id": "PADO",
      "block": "MUX",
      "side": "T",
      "dir": "out",
      "pos": 1,
      "text": [
        "PADO",
        "o_pad_*"
      ]
    },
    {
      "id": "PADI",
      "block": "AIN",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "PADI",
        "i_pad_in"
      ]
    },
    {
      "id": "ALTO",
      "block": "AIN",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "ALTO",
        "o_alt*_in"
      ]
    },
    {
      "id": "CFG",
      "block": "CCHK",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CFG",
        "i_cchk_*"
      ]
    },
    {
      "id": "CER",
      "block": "CCHK",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "o_cfg_err_evt"
      ]
    },
    {
      "id": "OCF",
      "block": "OCHK",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "OCF",
        "i_ochk_*"
      ]
    },
    {
      "id": "OCK",
      "block": "OCHK",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "OCK",
        "o_ochk_*"
      ]
    },
    {
      "id": "CPY",
      "block": "SAF2",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CPY"
      ]
    },
    {
      "id": "DUP",
      "block": "SAF2",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "DUP"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "SAFR",
      "name": "Safe request",
      "category": "custom",
      "active": "SoC fault logic -> u_pad",
      "signals": "i_safe_req"
    },
    {
      "id": "SCF",
      "name": "Safe settings and release",
      "category": "custom",
      "active": "u_ctrl, u_csr -> u_pad",
      "signals": "i_safe_en, i_safe_oe, i_safe_val, i_safe_latch, i_safe_rel_we, i_force_p, i_force_s"
    },
    {
      "id": "SST",
      "name": "Safe status and event",
      "category": "custom",
      "active": "u_pad -> u_csr, u_ctrl",
      "signals": "o_safe_req_s, o_safe_hold"
    },
    {
      "id": "SRC",
      "name": "Pad sources",
      "category": "custom",
      "active": "u_ctrl, peripherals -> u_pad",
      "signals": "i_gpio_out, i_gpio_oe, i_alt_sel_nxt, i_alt0_out, i_alt0_oe, i_alt1_out, i_alt1_oe"
    },
    {
      "id": "PADO",
      "name": "Pad outputs",
      "category": "custom",
      "active": "u_pad -> pad ring",
      "signals": "o_pad_out, o_pad_oe, o_pad_dir"
    },
    {
      "id": "PADI",
      "name": "Pad inputs and idle levels",
      "category": "custom",
      "active": "pad ring, u_csr -> u_pad",
      "signals": "i_pad_in, i_alt_idle"
    },
    {
      "id": "ALTO",
      "name": "Alternate inputs",
      "category": "custom",
      "active": "u_pad -> peripherals",
      "signals": "o_alt0_in, o_alt1_in"
    },
    {
      "id": "CFG",
      "name": "Protected configuration",
      "category": "custom",
      "active": "u_csr, u_ctrl -> u_pad",
      "signals": "i_cchk_en, i_cchk_inj, i_reg_oe, i_reg_od, i_reg_safe_en, i_reg_safe_oe, i_reg_safe_val, i_reg_safe_ctrl, i_cfg_upd"
    },
    {
      "id": "CER",
      "name": "Configuration error",
      "category": "custom",
      "active": "u_pad -> u_ctrl",
      "signals": "o_cfg_err_evt"
    },
    {
      "id": "OCF",
      "name": "Loopback settings and pad levels",
      "category": "custom",
      "active": "u_csr, u_ctrl -> u_pad",
      "signals": "i_ochk_en, i_ochk_presc, i_ochk_len, i_pad_sync, i_sfty_pin, i_inj_ochk"
    },
    {
      "id": "OCK",
      "name": "Loopback result",
      "category": "custom",
      "active": "u_pad -> u_csr, u_ctrl",
      "signals": "o_ochk_set, o_ochk_alm"
    },
    {
      "id": "SSY",
      "name": "Synchronized request",
      "category": "custom",
      "active": "u_sync_safe -> Safe control",
      "signals": "w_safe_req_s"
    },
    {
      "id": "ACT",
      "name": "Safe active term",
      "category": "custom",
      "active": "Safe control -> Pad mux",
      "signals": "w_safe_act"
    },
    {
      "id": "SEL",
      "name": "Pad selection",
      "category": "custom",
      "active": "Pad mux -> Alt input gate",
      "signals": "reg_alt_sel"
    },
    {
      "id": "DRV",
      "name": "Driven values",
      "category": "custom",
      "active": "Pad mux -> Loopback check",
      "signals": "o_pad_out, o_pad_oe, w_chk_ok"
    },
    {
      "id": "SCP",
      "name": "Selection copy",
      "category": "custom",
      "active": "Pad mux -> Config check",
      "signals": "reg_alt_sel"
    },
    {
      "id": "CPY",
      "name": "Settings of the lockstep copy",
      "category": "custom",
      "active": "u_dont_touch_core_r, u_alarm -> u_pad",
      "signals": "i_rst_n_r, i_safe_en_r, i_safe_oe_r, i_safe_val_r, i_safe_latch_r, i_safe_rel_we_r, i_inj_dup, i_force_n"
    },
    {
      "id": "DUP",
      "name": "Compare result of the safe paths",
      "category": "custom",
      "active": "u_pad -> u_alarm, u_mon",
      "signals": "o_dup_err, o_safe_hold_r"
    },
    {
      "id": "ACT2",
      "name": "Second safe active term",
      "category": "custom",
      "active": "Safe path 2 -> Pad mux",
      "signals": "w_safe_pin2, w_safe_pin_s2"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances.",
  "frame_interfaces": [
    "SAFR",
    "SCF",
    "SST",
    "SRC",
    "PADO",
    "PADI",
    "ALTO",
    "CFG",
    "CER",
    "OCF",
    "OCK",
    "CPY",
    "DUP"
  ]
}
```

*Figure 4-2. m_gpio_pad block diagram. Source: `figures/M05_pad_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_apb | input | 1 | clock | CLK-APB | N/A: clock | Register clock | top clock |
| i_rst_n_apb | input | 1 | reset | CLK-APB | 0 in reset | Synchronized register reset | top reset synchronizer |
| i_gpio_out | input | PARA_PIN_NUM | level | CLK-APB | boot value | GPIO pad data after the open-drain rule (flop outputs) | u_ctrl Output and lock |
| i_gpio_oe | input | PARA_PIN_NUM | level | CLK-APB | boot value | GPIO pad enable after the open-drain rule (flop outputs) | u_ctrl Output and lock |
| i_alt_sel_nxt | input | 2 x PARA_PIN_NUM | level | CLK-APB | boot value | Next pad selection, lock-filtered | u_ctrl Output and lock |
| i_alt0_out | input | PARA_PIN_NUM | level | peripheral clock | 0 | Pad data of alternate function 0 | top port |
| i_alt0_oe | input | PARA_PIN_NUM | level | peripheral clock | 0 | Pad enable of alternate function 0 | top port |
| i_alt1_out | input | PARA_PIN_NUM | level | peripheral clock | 0 | Pad data of alternate function 1 | top port |
| i_alt1_oe | input | PARA_PIN_NUM | level | peripheral clock | 0 | Pad enable of alternate function 1 | top port |
| i_alt_idle | input | PARA_PIN_NUM | static | CLK-APB | 0 | `gpio_alt_idle.idle` | u_csr |
| i_pad_in | input | PARA_PIN_NUM | level | async | N/A: pad | Pad input levels | top port |
| i_pad_sync | input | PARA_PIN_NUM | level | CLK-APB | 0 | Pad levels after the readback synchronizer | u_core agreement |
| i_safe_req | input | 1 | level (glitch-free) | async | 0 | Safe request | top port |
| i_safe_en | input | PARA_PIN_NUM | static | CLK-APB | 0 | `gpio_safe_en.en`, lock-filtered | u_ctrl Output and lock |
| i_safe_oe | input | PARA_PIN_NUM | static | CLK-APB | 0 | `gpio_safe_oe.oe`, lock-filtered | u_ctrl Output and lock |
| i_safe_val | input | PARA_PIN_NUM | static | CLK-APB | 0 | `gpio_safe_val.val`, lock-filtered | u_ctrl Output and lock |
| i_safe_latch | input | 1 | static | CLK-APB | 0 | `gpio_safe_ctrl.latch` | u_csr |
| i_safe_rel_we | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Write of 1 to `gpio_safe_rel.rel` | u_csr write event |
| o_safe_req_s | output | 1 | level | CLK-APB | 0 | `gpio_safe_sts.req` | u_csr |
| o_safe_hold | output | 1 | level | CLK-APB | 0 | `gpio_safe_sts.hold` | u_csr |
| i_force_p | input | 1 | level | CLK-APB and CLK-AON | 0 | Safe level request of the alarm block, 1 = active; direct from flops | u_alarm |
| i_force_n | input | 1 | level | CLK-APB and CLK-AON | 1 | Safe level request, 0 = active; second override (level 2) | u_alarm |
| i_force_s | input | 1 | level | CLK-APB | 0 | Safe level request synchronous to CLK-APB, for the loopback check | u_alarm |
| i_rst_n_r | input | 1 | reset | CLK-APB | 0 in reset | Reset of the second safe control and of its two synchronizers | second reset synchronizer |
| i_safe_en_r | input | PARA_PIN_NUM | static | CLK-APB | 0 | Safe enable of the lockstep copy | u_dont_touch_core_r |
| i_safe_oe_r | input | PARA_PIN_NUM | static | CLK-APB | 0 | Safe output enable of the copy | u_dont_touch_core_r |
| i_safe_val_r | input | PARA_PIN_NUM | static | CLK-APB | 0 | Safe value of the copy | u_dont_touch_core_r |
| i_safe_latch_r | input | 1 | static | CLK-APB | 0 | Hold selection of the copy | u_dont_touch_core_r |
| i_safe_rel_we_r | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Release event of the copy | u_dont_touch_core_r |
| i_inj_dup | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Test request of the compare of the safe control | u_core |
| o_safe_hold_r | output | 1 | level | CLK-APB | 0 | Second hold flag; equal to `o_safe_hold` without a safety level | u_mon |
| o_dup_err | output | 1 | level | CLK-APB | 0 | The safe control has a difference (MFN-11) | u_alarm |
| i_sfty_pin | input | PARA_PIN_NUM | level | CLK-APB | 0 | Watched pins | u_core |
| o_pad_dir | output | PARA_PIN_NUM | level | CLK-APB; async at level 0 | 0; pad at level 0 | Pad levels for the direct readback; one flop at a safety level, the pad itself at level 0 | u_core |
| i_inj_ochk | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Test request of the loopback check | u_core |
| o_ochk_alm | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Loopback error of a watched pin | u_alarm |
| i_ochk_en | input | PARA_PIN_NUM | static | CLK-APB | 0 | `gpio_ochk_en.en` | u_csr |
| i_ochk_presc | input | 8 | static | CLK-APB | 0 | `gpio_ochk_cfg.presc` | u_csr |
| i_ochk_len | input | 4 | static | CLK-APB | 0 | `gpio_ochk_cfg.len` | u_csr |
| o_ochk_set | output | PARA_PIN_NUM | pulse (1 cycle) | CLK-APB | 0 | Hardware set of `gpio_ochk_sts` bits | u_csr hardware load |
| i_cchk_en | input | 1 | static | CLK-APB | 0 | `gpio_cchk_ctrl.en` | u_csr |
| i_cchk_inj | input | 1 | static | CLK-APB | 0 | `gpio_cchk_ctrl.inj` | u_csr |
| i_reg_oe | input | PARA_PIN_NUM | static | CLK-APB | 0 | `gpio_oe.oe` field | u_csr |
| i_reg_od | input | PARA_PIN_NUM | static | CLK-APB | 0 | `gpio_od.od` field | u_csr |
| i_reg_safe_en | input | PARA_PIN_NUM | static | CLK-APB | 0 | `gpio_safe_en.en` field | u_csr |
| i_reg_safe_oe | input | PARA_PIN_NUM | static | CLK-APB | 0 | `gpio_safe_oe.oe` field | u_csr |
| i_reg_safe_val | input | PARA_PIN_NUM | static | CLK-APB | 0 | `gpio_safe_val.val` field | u_csr |
| i_reg_safe_ctrl | input | 1 | static | CLK-APB | 0 | `gpio_safe_ctrl.latch` field | u_csr |
| i_cfg_upd | input | 8 | pulse (1 cycle) | CLK-APB | 0 | Write event or hardware load of each protected register | u_ctrl (write events, boot load, lock restore) |
| o_cfg_err_evt | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Set of `gpio_sraw.cfg_err` | u_ctrl Interrupts |
| o_pad_out | output | PARA_PIN_NUM | level | CLK-APB; combinational from alternate and safe inputs | boot value | Pad output data | top port |
| o_pad_oe | output | PARA_PIN_NUM | level | CLK-APB; combinational from alternate and safe inputs | boot value | Pad output enable | top port |
| o_alt0_in | output | PARA_PIN_NUM | level | async (combinational) | `i_alt_idle` | Input of alternate function 0 | top port |
| o_alt1_in | output | PARA_PIN_NUM | level | async (combinational) | `i_alt_idle` | Input of alternate function 1 | top port |

### 5.2 Interface groups and protocol

The lock-filtered inputs come from `m_gpio_ctrl`: for a locked pin they carry the lock copy, so a write that the lock undoes one cycle later never reaches the pads (REQ-FUNC-020). The alternate and safe paths are feedthroughs (TOP 7.2 FT-001, EXC-004, EXC-005). `i_safe_req` must be glitch-free (ASM-012).

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_PIN_NUM | 8 | 1 to 32 | Width of the pin vectors |
| PARA_ALT_NUM | 2 | 0 to 2 | 0: no selection copy, pads equal the GPIO values, `o_altK_in` = `i_alt_idle`; 1: function 1 behaves as GPIO |
| PARA_ALT_BOOT_LO | 0 | 32 bits | Reset value of `reg_alt_sel` for pins 0 to 15 (2 bits per pin), from the top parameter of the same name (DEC-020) |
| PARA_ALT_BOOT_HI | 0 | 32 bits | Reset value of `reg_alt_sel` for pins 16 to 31, used up to PARA_PIN_NUM (DEC-020) |
| PARA_SAFE_EN | 1 | 0, 1 | 0: no `u_sync_safe`, no hold, `w_safe_act` = 0 |
| PARA_OCHK_EN | 1 | 0, 1 | 0: no counters, `o_ochk_set` = 0 |
| PARA_CFG_CHK_EN | 1 | 0, 1 | 0: no stored parity, `o_cfg_err_evt` = 0 |
| PARA_SYNC_STAGES | 2 | 2, 3 | Flops of each request synchronizer; status latency |
| PARA_ASIL_TARGET | 0 | 0, 1, 2 | 1 or more: Safe level on an alarm and the loopback alarm, second control of the safe state with vote and compare; 2: also the second override; 0: the ports of these functions are unused and the outputs 0 |

## 7. FSMs

None: the safe hold is a single flag and the loopback check uses counters; no state machine.

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01 to MFN-03 | success: hand-over to alternate function 0 | `reg_alt_sel`, `o_pad_out`, `o_alt0_in` | ![MWF-01](../figures/gpio_wf23_alt.svg) |
| MWF-02 | MFN-01 | corner: boot value of the pads | `o_pad_oe`, `o_pad_out` | ![MWF-02](../figures/gpio_wf24_boot.svg) |
| MWF-03 | MFN-04 to MFN-06 | success and corner: safe request with the clock stopped, hold | `i_safe_req`, `o_pad_out`, hold | ![MWF-03](../figures/gpio_wf25_safe.svg) |
| MWF-04 | MFN-07 | error: stuck pad, restart on a change | `reg_ochk_cnt`, `o_ochk_set` | ![MWF-04](../figures/gpio_wf26_ochk.svg) |
| MWF-05 | MFN-08 | error: injection after a legal write | `reg_par`, `o_cfg_err_evt` | ![MWF-05](../figures/gpio_wf28_cfg_chk.svg) |

## 9. Registers used

`gpio_alt_idle`, `gpio_safe_en`, `gpio_safe_oe`, `gpio_safe_val`, `gpio_safe_ctrl`, `gpio_safe_sts`, `gpio_safe_rel`, `gpio_ochk_en`, `gpio_ochk_cfg`, `gpio_ochk_sts`, `gpio_cchk_ctrl`, and the values of `gpio_oe`, `gpio_od`, `gpio_alt_sel0`, `gpio_alt_sel1` (through `m_gpio_ctrl`); see TOP 11.3.

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB | 500 MHz | 30 FO4 | Config check: 32-input XOR tree 5 levels and compare, about 10 FO4 (DP-010); pad mux 6 FO4 (DP-009) | Within target |

Area estimate at 8 pins, all options: about 70 flops (16 selection, 2 safe, 8 + 32 + 16 loopback, 8 + 16 + 1 configuration) and about 900 gates.

## 11. Reset, errors and corner cases

Reset gives the boot selection, no hold, cleared counters and stored parities equal to the reset values. A safe request during reset acts on the pads only after `gpio_safe_en` is written, because the enable resets to 0. A safe request shorter than PARA_SYNC_STAGES + 1 cycles changes the pads but may set no status (ASM-012). The loopback filter time must exceed the pad round trip plus PARA_SYNC_STAGES cycles, otherwise a level change is reported; the restart on a change already covers the synchronizer latency when len x (presc + 1) > PARA_SYNC_STAGES + 1. A flip of a protected flop inside its update window is not detected (DEC-012).

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 to MFN-03 | simulation | TEST-020: every source x drive type (COV-003) |
| MFN-04 to MFN-06 | simulation and formal | TEST-023 with the clock stopped; SVA-005 |
| MFN-07 | simulation | TEST-024 with forced pad levels |
| MFN-08 | simulation | TEST-026 with injection and a forced flop flip |

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Confirm with the SoC team the timing budget of EXC-004 and EXC-005 | SoC integrator | open |
