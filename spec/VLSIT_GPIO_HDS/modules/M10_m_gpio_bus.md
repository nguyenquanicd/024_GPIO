---
module: "m_gpio_bus"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.1"
---

# M10. m_gpio_bus module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_bus` |
| Parent and instance names | `m_gpio_top` / `u_bus`; level 2 also `gen_sfty.gen_bus2.u_dont_touch_bus_r` |
| Purpose | Checks the APB5 parity of a request, blocks a wrong access and generates the parity of the response (SM-01, SM-12) |
| TOP requirements implemented | REQ-IF-006, REQ-IF-007, REQ-FUNC-033, REQ-FUNC-034 |
| Clock and reset domains | CLK-APB with RST-APB |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Request parity check and access block | `PARA_APB_PAR_EN` = 1 or a safety level | REQ-IF-006 |
| MF-02 | Response parity | as above | REQ-IF-007 |
| MF-03 | Pass-through without parity | `PARA_APB_PAR_EN` = 0 | REQ-PARAM-002 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Block a wrong access | a check bit is wrong in the setup phase | no select to `u_csr`; `o_apb_pslverr` = 1 at the end of the access | as a normal access | REQ-IF-006 |
| MFN-02 | Report the error | as above, or a wrong check bit outside a transfer | `o_par_err_evt` pulse, address and group | 1 | REQ-IF-006 |
| MFN-03 | Generate the response parity | every cycle | `o_apb_*chk` have odd parity | 0 | REQ-IF-007 |
| MFN-04 | Test the check | `i_inj_chk` pulse | the next access is treated as wrong | next access | REQ-FUNC-033 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Request check | function | Parity of all request signals, block flag | block flag, error address and group, injection | APB request | Response, `o_csr_psel`, status |
| Response | function | Response of `u_csr` or the error response, with its parity | none | `i_csr_*`, Request check | `o_apb_*` |

### 4.2 Block diagram

![m_gpio_bus block diagram](figures/M10_bus_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M10_bus_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 170,
    "gap_v": 110,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "BUS",
      "(m_gpio_bus)"
    ],
    "block_label": [
      "BUS",
      "(m_gpio_bus)"
    ],
    "block_row": [
      "m_gpio_bus",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_bus frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "frame_interfaces": [
    "APBQ",
    "SEL",
    "STS",
    "CRSP",
    "APBR"
  ],
  "blocks": [
    {
      "key": "REQ",
      "label": [
        "Request check",
        "(function)"
      ],
      "width": 140,
      "row": 0,
      "col": 0,
      "row_name": "Request check (function)",
      "function": "Checks the request parity and blocks a wrong access.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "RSP",
      "label": [
        "Response",
        "(function)"
      ],
      "width": 140,
      "row": 0,
      "col": 1,
      "row_name": "Response (function)",
      "function": "Selects the response and generates its parity.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "BLK",
      "src": "REQ",
      "src_side": "R",
      "dst": "RSP",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "APBQ",
      "block": "REQ",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "APBQ",
        "APB request"
      ]
    },
    {
      "id": "SEL",
      "block": "REQ",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "SEL",
        "Checked select"
      ]
    },
    {
      "id": "STS",
      "block": "REQ",
      "side": "L",
      "dir": "out",
      "pos": 0,
      "text": [
        "STS",
        "Error status"
      ]
    },
    {
      "id": "CRSP",
      "block": "RSP",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "CRSP",
        "Register block response"
      ]
    },
    {
      "id": "APBR",
      "block": "RSP",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "APBR",
        "APB response"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "BLK",
      "name": "Block flag",
      "category": "custom",
      "active": "Request check -> Response",
      "signals": "reg_block"
    },
    {
      "id": "APBQ",
      "name": "APB request",
      "category": "custom",
      "active": "requester -> Request check",
      "signals": "i_apb_psel, i_apb_penable, i_apb_pwrite, i_apb_paddr, i_apb_pwdata, i_apb_pstrb, i_apb_pprot, i_apb_paddrchk, i_apb_pctrlchk, i_apb_pselchk, i_apb_penablechk, i_apb_pwdatachk, i_apb_pstrbchk"
    },
    {
      "id": "SEL",
      "name": "Checked select",
      "category": "custom",
      "active": "Request check -> u_csr",
      "signals": "o_csr_psel"
    },
    {
      "id": "STS",
      "name": "Error status",
      "category": "custom",
      "active": "Request check -> u_core",
      "signals": "o_par_err_evt, o_par_sts_addr, o_par_sts_src"
    },
    {
      "id": "CRSP",
      "name": "Register block response",
      "category": "custom",
      "active": "u_csr -> Response",
      "signals": "i_csr_pready, i_csr_pslverr, i_csr_prdata"
    },
    {
      "id": "APBR",
      "name": "APB response",
      "category": "custom",
      "active": "Response -> requester",
      "signals": "o_apb_pready, o_apb_prdata, o_apb_pslverr, o_apb_preadychk, o_apb_prdatachk, o_apb_pslverrchk"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. m_gpio_bus block diagram. Source: `figures/M10_bus_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_apb | input | 1 | clock | CLK-APB | N/A: clock | Clock and reset | APB port, u_core |
| i_rst_n_apb | input | 1 | reset | CLK-APB | N/A: input | Clock and reset | APB port, u_core |
| i_apb_psel | input | 1 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_penable | input | 1 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_pwrite | input | 1 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_paddr | input | 16 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_pwdata | input | 32 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_pstrb | input | 4 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_pprot | input | 3 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_paddrchk | input | 2 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_pctrlchk | input | 1 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_pselchk | input | 1 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_penablechk | input | 1 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_pwdatachk | input | 4 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| i_apb_pstrbchk | input | 1 | level | CLK-APB | N/A: input | APB request and its check bits | APB port, u_core |
| o_apb_pready | output | 1 | level | CLK-APB | 0 | APB response and its check bits | APB port, u_core |
| o_apb_prdata | output | 32 | level | CLK-APB | 0 | APB response and its check bits | APB port, u_core |
| o_apb_pslverr | output | 1 | level | CLK-APB | 0 | APB response and its check bits | APB port, u_core |
| o_apb_preadychk | output | 1 | level | CLK-APB | 1 | APB response and its check bits | APB port, u_core |
| o_apb_prdatachk | output | 4 | level | CLK-APB | 0xF | APB response and its check bits | APB port, u_core |
| o_apb_pslverrchk | output | 1 | level | CLK-APB | 1 | APB response and its check bits | APB port, u_core |
| o_csr_psel | output | 1 | level | CLK-APB | 0 | CSR select and response | APB port, u_core |
| i_csr_pready | input | 1 | level | CLK-APB | N/A: input | CSR select and response | APB port, u_core |
| i_csr_pslverr | input | 1 | level | CLK-APB | N/A: input | CSR select and response | APB port, u_core |
| i_csr_prdata | input | 32 | level | CLK-APB | N/A: input | CSR select and response | APB port, u_core |
| i_par_inj | input | 1 | pulse | CLK-APB | N/A: input | Read parity injection, request check injection, error event and status | APB port, u_core |
| i_inj_chk | input | 1 | pulse | CLK-APB | N/A: input | Read parity injection, request check injection, error event and status | APB port, u_core |
| o_par_err_evt | output | 1 | pulse | CLK-APB | 0 | Read parity injection, request check injection, error event and status | APB port, u_core |
| o_par_sts_addr | output | 16 | level | CLK-APB | 0 | Read parity injection, request check injection, error event and status | APB port, u_core |
| o_par_sts_src | output | LPARA_SRC_W | level | CLK-APB | 0 | Read parity injection, request check injection, error event and status | APB port, u_core |

### 5.2 Interface groups and protocol

APB as in TOP 6.3. The second instance of level 2 gets the request two cycles late and serves the register copy; its response is compared by `u_dcls_core`.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_APB_PAR_EN | 1 | 0 or 1 | APB5 interface parity present (FEAT-022) |

## 7. FSMs

None: one block flag.

## 8. Waveforms

None: the module adds no timing of its own to the waveforms of TOP section 10.3; the cycle numbers are in section 3.

## 9. Registers used

`gpio_par_ctrl`, `gpio_par_sts` through `u_core`.

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB | 500 MHz | 30 levels (input budget) | DP-008 of TOP 13.2 | Within target |

Area: about 500 gates per instance.

## 11. Reset, errors and corner cases

The block flag is cleared at the end of the access and by reset. An injection stays pending until the next access starts; the access that shall see it must start at least 4 cycles after the write of `gpio_sfty_inj`.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 to MFN-03 | simulation | `t_apb_parity`, checkers SVA-006 and SVA-007 |
| MFN-04 | simulation | `t_sfty_ctrl` detector 11 |
| Second instance | fault injection | Campaign FI-05 |

## 13. Open items

None.
