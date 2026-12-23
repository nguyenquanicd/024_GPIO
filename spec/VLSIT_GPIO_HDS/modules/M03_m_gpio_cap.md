---
module: "m_gpio_cap"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.0-draft2"
---

# M03. m_gpio_cap module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_cap` |
| Parent and instance names | `m_gpio_top` / `u_cap` (generated when PARA_CAP_EN = 1) |
| Purpose | Captures a PARA_CAP_W-bit word of the pins on each selected strobe edge into a buffer and hands it to the DMA with a four-phase handshake |
| TOP requirements implemented | REQ-FUNC-016, REQ-FUNC-017, REQ-IF-002, REQ-IF-003, REQ-PARAM-006 |
| Clock and reset domains | CLK-APB with RST-APB; `i_cap_strb` is asynchronous (CDC-007) |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Strobe synchronizer and edge select | PARA_CAP_EN = 1 | REQ-FUNC-016 |
| MF-02 | Strobe delay of 1 + dly cycles with busy detection | PARA_CAP_EN = 1 | REQ-FUNC-016, REQ-FUNC-017 |
| MF-03 | Capture buffer of PARA_CAP_DEPTH words with overflow detection | PARA_CAP_EN = 1 | REQ-FUNC-016, REQ-FUNC-017 |
| MF-04 | Capture DMA request through `u_hs_cap` | PARA_CAP_EN = 1 | REQ-IF-002, REQ-IF-003 |
| MF-05 | Software drain through `gpio_cap_pop` | PARA_CAP_EN = 1 | REQ-FUNC-016 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Capture a word | Selected strobe edge while enabled and not busy | Buffer count + 1, `o_dma_cap_req` rises when the requester is idle | 3 + 1 + dly to the write | REQ-FUNC-016 |
| MFN-02 | Hand a word to the DMA | `i_dma_cap_ack` high | Oldest word removed, request falls | 1 after the acknowledge | REQ-IF-002, REQ-IF-003 |
| MFN-03 | Drop on full | Write while count = PARA_CAP_DEPTH | `o_cap_ovf` pulse | 1 | REQ-FUNC-017 |
| MFN-04 | Drop on busy | Strobe edge while the delay pipeline is busy | `o_cap_err` pulse | 1 | REQ-FUNC-017 |
| MFN-05 | Flush | `i_cap_en` = 0 | Count 0, pipeline idle, request low | 1 | REQ-FUNC-016 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| u_sync_strb | instance (`m_vlsit_afifo_cell_sync`) | Synchronizer of the strobe, PARA_SYNC_STAGES flops | PARA_SYNC_STAGES flops | `i_cap_strb` | Strobe delay |
| Strobe delay | function | Keeps the previous synchronized strobe, detects the selected edge, counts 1 + dly cycles and issues one write; flags an edge that arrives while counting | `reg_strb_d` (1), `reg_dly_cnt` (2), `reg_dly_busy` (1) | u_sync_strb, `i_cap_en`, `i_cap_rise`, `i_cap_dly` | Capture buffer |
| Capture buffer | function | Flip-flop array with write and read pointers and a fill count; writes `i_cap_in` bits PARA_CAP_LSB upward; pops on the handshake completion or a software pop; flags a write on full; flushes when disabled | `reg_fifo_mem` (PARA_CAP_DEPTH x PARA_CAP_W), `reg_wr_ptr`, `reg_rd_ptr` (LPARA_CAP_PTR_W), `reg_fifo_cnt` (LPARA_CAP_CNT_W) | Strobe delay, u_hs_cap, `i_cap_in`, software pop | u_hs_cap, `o_cap_*` |
| u_hs_cap | instance (`m_gpio_hs`) | Four-phase capture DMA requester | FSM hs | Capture buffer, `i_dma_cap_ack` | `o_dma_cap_req`, Capture buffer |

The software pop is the write event `i_reg_wr_en` AND (`i_reg_wr_addr` = 0x10C), delayed by one cycle in `reg_pop_evt`, AND `i_cap_pop`: the generated `wo` field holds the written value from the cycle after the event (ASM-003, confirmed). A write and a pop in the same cycle keep the count. The head word `o_cap_data` is registered so that it does not add to the CSR read path (DP-006).

### 4.2 Block diagram

![m_gpio_cap block diagram](figures/M03_cap_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M03_cap_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 120,
    "gap_v": 100,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "CAP",
      "(m_gpio_cap)"
    ],
    "block_label": [
      "CAP",
      "(m_gpio_cap)"
    ],
    "block_row": [
      "m_gpio_cap",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_cap frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "frame_interfaces": [
    "STRB",
    "CCFG",
    "CIN",
    "CSTS",
    "CDMA"
  ],
  "blocks": [
    {
      "key": "SSYN",
      "label": [
        "u_sync_strb",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 280,
      "row": 0,
      "col": 0,
      "row_name": "u_sync_strb (m_vlsit_afifo_cell_sync)",
      "function": "Synchronizes the capture strobe to the register clock.",
      "source": "Section 4.1"
    },
    {
      "key": "EDG",
      "label": [
        "Strobe delay",
        "(function)"
      ],
      "width": 140,
      "row": 0,
      "col": 1,
      "row_name": "Strobe delay (function)",
      "function": "Detects the selected strobe edge, runs the delay pipeline and flags a strobe that arrives while it is busy.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "FIFO",
      "label": [
        "Capture buffer",
        "(function)"
      ],
      "width": 160,
      "row": 1,
      "col": 1,
      "row_name": "Capture buffer (function)",
      "function": "Stores captured words, counts the fill level and flags a write on a full buffer.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "HS",
      "label": [
        "u_hs_cap",
        "(m_gpio_hs)"
      ],
      "width": 120,
      "row": 1,
      "col": 2,
      "row_name": "u_hs_cap (m_gpio_hs)",
      "function": "Raises the capture DMA request with the four-phase handshake and reports when the acknowledge arrives.",
      "source": "Section 4.1"
    }
  ],
  "connectors": [
    {
      "id": "SST",
      "src": "SSYN",
      "src_side": "R",
      "dst": "EDG",
      "dst_side": "L"
    },
    {
      "id": "WE",
      "src": "EDG",
      "src_side": "B",
      "dst": "FIFO",
      "dst_side": "T"
    },
    {
      "id": "PND",
      "src": "FIFO",
      "src_side": "R",
      "dst": "HS",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "STRB",
      "block": "SSYN",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "i_cap_strb"
      ]
    },
    {
      "id": "CCFG",
      "block": "EDG",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "CCFG",
        "i_cap_en, i_cap_rise, i_cap_dly"
      ]
    },
    {
      "id": "CIN",
      "block": "FIFO",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CIN",
        "i_cap_in, i_cap_pop"
      ]
    },
    {
      "id": "CSTS",
      "block": "FIFO",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "CSTS",
        "o_cap_sts_*, o_cap_data, o_cap_ovf, o_cap_err"
      ]
    },
    {
      "id": "CDMA",
      "block": "HS",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "CDMA",
        "*_dma_cap_*"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "STRB",
      "name": "Capture strobe",
      "category": "custom",
      "active": "camera -> u_cap",
      "signals": "i_cap_strb"
    },
    {
      "id": "CCFG",
      "name": "Capture control",
      "category": "custom",
      "active": "u_csr -> u_cap",
      "signals": "i_cap_en, i_cap_rise, i_cap_dly"
    },
    {
      "id": "CIN",
      "name": "Capture data and pop",
      "category": "custom",
      "active": "u_ctrl, u_csr -> u_cap",
      "signals": "i_cap_in, i_cap_pop, i_reg_wr_en, i_reg_wr_addr"
    },
    {
      "id": "CSTS",
      "name": "Capture status and errors",
      "category": "custom",
      "active": "u_cap -> u_csr, u_ctrl",
      "signals": "o_cap_sts_req, o_cap_sts_empty, o_cap_sts_full, o_cap_sts_level, o_cap_data, o_cap_ovf, o_cap_err"
    },
    {
      "id": "CDMA",
      "name": "Capture DMA handshake",
      "category": "handshake",
      "active": "u_cap -> DMA",
      "signals": "o_dma_cap_req, i_dma_cap_ack"
    },
    {
      "id": "SST",
      "name": "Synchronized strobe",
      "category": "custom",
      "active": "u_sync_strb -> Strobe delay",
      "signals": "w_strb_sync"
    },
    {
      "id": "WE",
      "name": "Capture write",
      "category": "custom",
      "active": "Strobe delay -> Capture buffer",
      "signals": "w_cap_we, w_cap_err"
    },
    {
      "id": "PND",
      "name": "Pending word and completion",
      "category": "custom",
      "active": "Capture buffer -> u_hs_cap",
      "signals": "Capture buffer -> u_hs_cap: w_cap_pend; u_hs_cap -> Capture buffer: w_cap_done"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances."
}
```

*Figure 4-2. m_gpio_cap block diagram. Source: `figures/M03_cap_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_apb | input | 1 | clock | CLK-APB | N/A: clock | Register clock | top `i_clk_apb` |
| i_rst_n_apb | input | 1 | reset | CLK-APB | 0 in reset | Synchronized register reset | u_rst_sync_apb |
| i_cap_strb | input | 1 | level (each phase at least 2 cycles) | async | 0 | Capture strobe | top `i_cap_strb` |
| i_cap_en | input | 1 | static | CLK-APB | 0 | Capture enable | u_csr `o_gpio_cap_ctrl_en` |
| i_cap_rise | input | 1 | static | CLK-APB | 0 | Strobe edge select | u_csr `o_gpio_cap_ctrl_rise` |
| i_cap_dly | input | 2 | static | CLK-APB | 0 | Strobe delay | u_csr `o_gpio_cap_ctrl_dly` |
| i_cap_pop | input | 1 | data (valid in the cycle after i_reg_wr_en) | CLK-APB | 0 | Software pop field | u_csr `o_gpio_cap_pop_pop` |
| i_reg_wr_en | input | 1 | pulse (1 cycle) | CLK-APB | 0 | Register write event | u_csr `o_reg_wr_en` |
| i_reg_wr_addr | input | 16 | data (valid with i_reg_wr_en) | CLK-APB | 0 | Register write address | u_csr `o_reg_wr_addr` |
| i_cap_in | input | PARA_PIN_NUM | level | CLK-APB | 0 | Readback levels | u_ctrl `o_in_apb` |
| o_cap_sts_req | output | 1 | level | CLK-APB | 0 | Copy of the request | u_csr `i_gpio_cap_sts_req` |
| o_cap_sts_empty | output | 1 | level | CLK-APB | 1 | Buffer empty | u_csr `i_gpio_cap_sts_empty` |
| o_cap_sts_full | output | 1 | level | CLK-APB | 0 | Buffer full | u_csr `i_gpio_cap_sts_full` |
| o_cap_sts_level | output | 5 | data (always valid) | CLK-APB | 0 | Fill level | u_csr `i_gpio_cap_sts_level` |
| o_cap_data | output | 16 | data (valid when not empty) | CLK-APB | 0 | Head word, zero-extended | u_csr `i_gpio_cap_data_data` |
| o_cap_ovf | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Write on full | u_ctrl `i_cap_ovf` |
| o_cap_err | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Strobe while busy | u_ctrl `i_cap_err` |
| o_dma_cap_req | output | 1 | level (held until the acknowledge) | CLK-APB | 0 | Capture DMA request | top `o_dma_cap_req` |
| i_dma_cap_ack | input | 1 | level (held until the request falls) | CLK-APB | 0 | Capture DMA acknowledge | top `i_dma_cap_ack` |

### 5.2 Interface groups and protocol

- Capture DMA: four-phase handshake of FSM hs (TOP 6.3, 10.1); the DMA reads `gpio_cap_data` before raising the acknowledge (REQ-IF-003).
- Capture strobe: asynchronous level; each phase at least 2 APB cycles and edges at least 2 + dly cycles apart (TOP 10.4).
- Register fields and events: from u_csr (TOP 11.3).

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_PIN_NUM | 8 | 1 to 32 | Width of `i_cap_in` |
| PARA_CAP_W | 8 | 8, 16 | Buffer word width; bits of `o_cap_data` above it are 0 |
| PARA_CAP_DEPTH | 4 | 2, 4, 8, 16 | Buffer depth; LPARA_CAP_PTR_W = log2, LPARA_CAP_CNT_W = log2 + 1 |
| PARA_CAP_LSB | 0 | 0 to PARA_PIN_NUM - PARA_CAP_W | Lowest captured pin |
| PARA_SYNC_STAGES | 2 | 2, 3 | Flops of `u_sync_strb`; strobe latency + 1 with 3 |

## 7. FSMs

None: the module itself has no state machine; its child `u_hs_cap` holds FSM hs, specified in [M04](M04_m_gpio_hs.md).

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01, MFN-02 | success: three words with DMA | strobe, write, count, data, request, acknowledge | ![MWF-01](../figures/gpio_wf12_cap_dma.svg) |
| MWF-02 | MFN-03 | error: write on full | write, count, full, `cap_ovf` | ![MWF-02](../figures/gpio_wf13_cap_ovf.svg) |
| MWF-03 | MFN-04 | error: strobe while busy | edge, busy, write, `cap_err` | ![MWF-03](../figures/gpio_wf14_cap_err.svg) |
| MWF-04 | MFN-01 | corner: minimum strobe spacing | edge, busy, write | ![MWF-04](../figures/gpio_wf19_cap_b2b.svg) |

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| gpio_cap_ctrl.en, rise, dly | rw | Enable, edge and delay |
| gpio_cap_sts.req, empty, full, level | ro | Driven by this module |
| gpio_cap_data.data | ro | Head word |
| gpio_cap_pop.pop | wo | Software pop with the write event |
| gpio_sync_en.sync | rw | Selects the readback path of `i_cap_in` (in u_ctrl) |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB | 500 MHz | 30 FO4 | Head mux of 16 words of 16 bits, about 8 FO4, registered (DP-006); count update about 8 FO4 | Within target |

Area and power estimate: PARA_CAP_DEPTH x PARA_CAP_W data flops plus about 20 control flops; about 0.8 kGE for CFG-FULL (4 x 8). Data flops toggle only on captures.

## 11. Reset, errors and corner cases

Reset empties the buffer and idles the pipeline and requester. Disabling (`i_cap_en` = 0) flushes them in one cycle. A write on full is dropped with `o_cap_ovf`; an edge while busy is dropped with `o_cap_err`; both become `gpio_sraw` bits in u_ctrl (TOP ERR-001, ERR-002). A software pop on an empty buffer has no effect.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01, MFN-02 | simulation | Random strobe and acknowledge delays; scoreboard of captured words in order |
| MFN-03, MFN-04 | simulation | Stalled DMA and strobes inside the delay |
| Buffer bounds | formal | SVA-004: count within 0 to PARA_CAP_DEPTH |
| Parameters | elaboration | CAP_W 8 and 16, DEPTH 2 and 16, LSB at the upper limit |

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Confirm with the SoC DMA owner that the acknowledge follows the read of `gpio_cap_data` (ASM-004) | SoC integrator | open |
