---
module: "m_gpio_dcls"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.1"
---

# M09. m_gpio_dcls module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_dcls` |
| Parent and instance names | `m_gpio_top` / `gen_sfty.u_dcls_core`, `gen_sfty.u_dcls_aon` |
| Purpose | Lockstep support for one clock domain: input delay and reset of the copy, output compare, reset compare (SM-07, SM-08) |
| TOP requirements implemented | REQ-FUNC-027, REQ-FUNC-028, REQ-FUNC-029, REQ-FUNC-033 |
| Clock and reset domains | One clock (`i_clk_cmp`): CLK-APB for `u_dcls_core`, CLK-AON for `u_dcls_aon`. The two resets come from two reset synchronizers of the same domain |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Copy runs two cycles behind the main logic | Always | REQ-FUNC-027, REQ-FUNC-028 |
| MF-02 | Compare of all outputs in every cycle | from 8 cycles after the reset | REQ-FUNC-027, REQ-FUNC-028 |
| MF-03 | Compare of the two reset synchronizers | Always | REQ-FUNC-029 |
| MF-04 | Filtered compare for outputs that fall without a clock | `PARA_FILT_W` above 0 | REQ-FUNC-028 |
| MF-05 | Watchdog of the compare, with the reset of the main logic | Always | REQ-FUNC-029 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Delay the inputs | every clock | `o_in_d` = `i_in` of two cycles before | 2 | REQ-FUNC-027 |
| MFN-02 | Release the copy | both synchronizers released | `o_rst_n_copy` rises exactly 2 cycles after the main reset | 2 | REQ-FUNC-027 |
| MFN-03 | Report a difference | `i_out_c` differs from `i_out_m` of two cycles before | `o_cmp_err` pulse | 1 after the compare | REQ-FUNC-027 |
| MFN-04 | Report a reset difference | the resets differ in 4 cycles in a row | `o_rst_err` pulse | 5 | REQ-FUNC-029 |
| MFN-05 | Test the checks | `i_inj_cmp`, `i_inj_rst` | one error pulse; the copies are not changed | 1 and 5 | REQ-FUNC-033 |
| MFN-06 | Report a compare that does not run | no `o_run` for 16 cycles while the main reset is released, for example a stuck reset of the copy | `o_dead` = 1 until the compare runs, and `o_rst_err` when the copy is out of reset | 16 (at most 18 after the fault) | REQ-FUNC-029 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Copy interface | function | Two flops per input bit; releases the copy two cycles after the main logic; only the reset synchronizer of the copy asserts its reset; bypassed in scan mode | 2 x `PARA_IN_W` + 3 flops | `i_in`, `i_rst_n_m`, `i_rst_n_c` | `o_in_d`, `o_rst_n_copy`, Compare |
| Compare | function | Two flops per main output, compare with the copy, start counter, synchronizer of the copy and one flop more on the main side for the lowest `PARA_FILT_W` bits (TOP DEC-047) and their filter, compare of the two reset synchronizers with a filter of 4 cycles, test injection, watchdog counter with the reset of the main logic | 2 x `PARA_OUT_W`, counters, 5 watchdog flops | `i_out_m`, `i_out_c`, Copy interface | `o_cmp_err`, `o_rst_err`, `o_run`, `o_dead` |

### 4.2 Block diagram

![m_gpio_dcls block diagram](figures/M09_dcls_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M09_dcls_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 170,
    "gap_v": 110,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "DCLS",
      "(m_gpio_dcls)"
    ],
    "block_label": [
      "DCLS",
      "(m_gpio_dcls)"
    ],
    "block_row": [
      "m_gpio_dcls",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_dcls frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "frame_interfaces": [
    "IN",
    "RST",
    "COPY",
    "OUTS",
    "CINJ",
    "ERR"
  ],
  "blocks": [
    {
      "key": "REL",
      "label": [
        "Copy interface",
        "(function)"
      ],
      "width": 160,
      "row": 0,
      "col": 0,
      "row_name": "Copy interface (function)",
      "function": "Delays the inputs and releases the reset of the copy two cycles after the main logic.",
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
      "function": "Compares the copy with the main outputs of two cycles before, and the two reset synchronizers.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "SEEN",
      "src": "REL",
      "src_side": "R",
      "dst": "CMP",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "IN",
      "block": "REL",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "IN",
        "Main inputs"
      ]
    },
    {
      "id": "RST",
      "block": "REL",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "RST",
        "Two resets"
      ]
    },
    {
      "id": "COPY",
      "block": "REL",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "COPY",
        "Inputs and reset of the copy"
      ]
    },
    {
      "id": "OUTS",
      "block": "CMP",
      "side": "R",
      "dir": "in",
      "pos": 1,
      "text": [
        "OUTS",
        "Outputs of both"
      ]
    },
    {
      "id": "CINJ",
      "block": "CMP",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "CINJ",
        "Test injections"
      ]
    },
    {
      "id": "ERR",
      "block": "CMP",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "ERR",
        "Errors and state"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "SEEN",
      "name": "Release state of both resets",
      "category": "custom",
      "active": "Copy interface -> Compare",
      "signals": "reg_seen_m, reg_seen_c"
    },
    {
      "id": "IN",
      "name": "Main inputs",
      "category": "custom",
      "active": "top -> Copy interface",
      "signals": "i_in"
    },
    {
      "id": "RST",
      "name": "Two resets",
      "category": "custom",
      "active": "reset synchronizers -> Copy interface",
      "signals": "i_rst_n_m, i_rst_n_c"
    },
    {
      "id": "COPY",
      "name": "Inputs and reset of the copy",
      "category": "custom",
      "active": "Copy interface -> copy",
      "signals": "o_in_d, o_rst_n_copy"
    },
    {
      "id": "OUTS",
      "name": "Outputs of both",
      "category": "custom",
      "active": "main logic, copy -> Compare",
      "signals": "i_out_m, i_out_c"
    },
    {
      "id": "CINJ",
      "name": "Test injections",
      "category": "custom",
      "active": "u_alarm, u_core -> Compare",
      "signals": "i_inj_cmp, i_inj_rst"
    },
    {
      "id": "ERR",
      "name": "Errors and state",
      "category": "custom",
      "active": "Compare -> u_alarm",
      "signals": "o_cmp_err, o_rst_err, o_run, o_dead"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. m_gpio_dcls block diagram. Source: `figures/M09_dcls_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_cmp | input | 1 | clock | i_clk_cmp | N/A: clock | Clock of the main logic and of the copy | main logic, copy, u_alarm |
| i_rst_n_m | input | 1 | reset | i_clk_cmp | N/A: input | Reset of the main logic, from its synchronizer | main logic, copy, u_alarm |
| i_rst_n_c | input | 1 | reset | i_clk_cmp | N/A: input | Reset from the second synchronizer, for the copy and the compare | main logic, copy, u_alarm |
| i_dft_scan_mode | input | 1 | static | static | N/A: input | Scan mode: the copy reset comes directly from i_rst_n_c | main logic, copy, u_alarm |
| i_in | input | PARA_IN_W | level | i_clk_cmp | N/A: input | Input bundle of the main logic | main logic, copy, u_alarm |
| o_in_d | output | PARA_IN_W | level | i_clk_cmp | 0 | Input bundle two cycles later, for the copy | main logic, copy, u_alarm |
| o_rst_n_copy | output | 1 | reset | i_clk_cmp | 0 in reset | Reset of the copy, released two cycles after the main logic | main logic, copy, u_alarm |
| i_out_m | input | PARA_OUT_W | level | i_clk_cmp | N/A: input | Output bundle of the main logic | main logic, copy, u_alarm |
| i_out_c | input | PARA_OUT_W | level | i_clk_cmp | N/A: input | Output bundle of the copy | main logic, copy, u_alarm |
| i_inj_cmp | input | 1 | pulse | i_clk_cmp | N/A: input | Test request of the output compare | main logic, copy, u_alarm |
| i_inj_rst | input | 1 | pulse | i_clk_cmp | N/A: input | Test request of the reset compare | main logic, copy, u_alarm |
| o_run | output | 1 | level | i_clk_cmp | 0 | The output compare is running | main logic, copy, u_alarm |
| o_dead | output | 1 | level | i_clk_cmp | 0 | The compare did not start or stopped for 16 cycles; flop with the reset i_rst_n_m | u_alarm |
| o_cmp_err | output | 1 | level | i_clk_cmp | 0 | The outputs differ | main logic, copy, u_alarm |
| o_rst_err | output | 1 | level | i_clk_cmp | 0 | The two resets differ | main logic, copy, u_alarm |

### 5.2 Interface groups and protocol

All inputs and outputs belong to `i_clk_cmp`. The module contains no synchronizer. The two reset synchronizers may release one cycle apart; the reset pin must reach both with a skew below one clock period (TOP ASM-016).

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_IN_W | 1 | 1 or more | Width of the input bundle of the copy |
| PARA_OUT_W | 2 | 2 or more | Width of the compared output bundle |
| PARA_FILT_W | 0 | 0 to PARA_OUT_W - 1 | Number of compared outputs with the filter, from bit 0 |
| PARA_SYNC_STAGES | 2 | 2 or 3 | Flops of the synchronizers of the filtered outputs (used with PARA_FILT_W above 0) |

## 7. FSMs

None: the module holds delay flops and counters.

## 8. Waveforms

None: the module adds no timing of its own to the waveforms of TOP section 10.3; the cycle numbers are in section 3.

## 9. Registers used

None.

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB, CLK-AON | 500 MHz, 100 MHz | 30 levels | XOR and an OR over all compared bits | Within target |

Area: 2 flops per input bit and 2 flops plus one XOR per output bit; the largest block after the copy itself (TOP 13).

## 11. Reset, errors and corner cases

Flops of the delay line that have no value before the first clock reset to 0. The compare starts 8 cycles after the release, when all delays hold values. After a real difference the two copies can stay different, so the alarm comes back until the domain is reset. A normal release starts the compare before the 16 cycles of the watchdog end, for every release order of the two synchronizers (SFD-004, DEC-043). The watchdog needs its clock and has no injection.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 to MFN-04 | formal | SFD-001 to SFD-003 with 2 and 3 flops: exact distance, no false error, every flipped output found |
| MFN-06 | formal, simulation | SFD-004: quiet without a fault for every release order, a stuck reset found within 18 cycles; `t_sfty_fault`: stuck reset of each copy, start counter held |
| MFN-05 | simulation | `t_sfty_ctrl` |
| Coverage | fault injection | Campaigns FI-01 and FI-02 |

## 13. Open items

None.
