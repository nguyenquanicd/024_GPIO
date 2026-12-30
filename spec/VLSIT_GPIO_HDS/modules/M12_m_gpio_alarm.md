---
module: "m_gpio_alarm"
top_specification: "../VLSIT_GPIO_HDS.md"
revision: "2.1"
---

# M12. m_gpio_alarm module specification

This file is one section of the IP specification (rules R-081 to R-084). The TOP specification `../VLSIT_GPIO_HDS.md` holds the IP-level requirements, interfaces, registers and PPA targets; this file narrows them to one module and adds only what the module needs. Every behavior traces to a requirement of the TOP specification (`REQ-...`).

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_gpio_alarm` |
| Parent and instance names | `m_gpio_top` / `gen_sfty.u_alarm` |
| Purpose | Collects the errors of all detectors, drives the two alarm wires and the safe level request, and carries clear and test requests to CLK-AON (SM-10) |
| TOP requirements implemented | REQ-FUNC-032, REQ-FUNC-033 |
| Clock and reset domains | CLK-APB and CLK-AON, each with the reset synchronizer of the copy |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Sticky alarm bit per detector, without an enable | Always | REQ-FUNC-032 |
| MF-02 | Two alarm wires from separate flops | Always | REQ-FUNC-032 |
| MF-03 | Alarm of the always-on detectors without CLK-APB | Always | REQ-FUNC-032 |
| MF-04 | Alarm of a dead compare without the alarm flops | Always | REQ-FUNC-029, REQ-FUNC-032 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Raise the alarm | error pulse of a detector | `o_safety_alarm_p` = 1, `o_safety_alarm_n` = 0 | 1 | REQ-FUNC-032 |
| MFN-02 | Request the safe level | alarm of any detector except the bus parity | `o_force_p` = 1, `o_force_n` = 0 | 1 | REQ-FUNC-032 |
| MFN-03 | Clear | `i_clr` bit | the bit ends, unless an error arrives in the same cycle | 1; CLK-AON bits after the handshake | REQ-FUNC-032 |
| MFN-04 | Carry a request to CLK-AON | `i_clr` or `i_inj` of an always-on detector | one-cycle pulse in CLK-AON; `o_busy` until the acknowledge. Accepted only while the ready flag is 1 (TOP DEC-046) | 2 x (`PARA_SYNC_STAGES` + 1) | REQ-FUNC-033 |
| MFN-05 | Report a dead compare | `i_dead_apb` or `i_dead_aon` | alarm wires, safe level and the bits `rst_apb`, `rst_aon` of the status, also while the alarm flops are in reset | 0; status of CLK-AON after a synchronizer | REQ-FUNC-029 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Alarm bits APB | function | Two flops per detector of CLK-APB, one for each wire | 2 per detector | `i_err_apb`, `i_clr` | Outputs |
| Alarm bits AON | function | Two flops per detector of CLK-AON | 2 per detector | `i_err_aon`, Request handshake | Outputs, u_sync_sts |
| Request handshake | function | Level request per bit until the acknowledge returns; ready flag, 0 from a reset of either domain until 4 CLK-AON cycles after the release | 6 requests, 6 acknowledges, 4 flops of the ready flag | `i_clr`, `i_inj` | `o_inj_aon`, `o_busy` |
| Outputs | function | OR of the positive bits, AND of the negative bits, each with the two watchdog levels | none | alarm bits, `i_dead_apb`, `i_dead_aon` | alarm wires, `o_force_*` |
| u_sync_sts | instance (`m_vlsit_afifo_cell_sync`) | Alarm bits, acknowledges, compare state and watchdog level into CLK-APB | `PARA_SYNC_STAGES` flops per bit | CLK-AON bits | `o_alarm_sts` |
| u_sync_ctl | instance (`m_vlsit_afifo_cell_sync`) | Requests and watched pins into CLK-AON | `PARA_SYNC_STAGES` flops per bit | Request handshake, `i_sfty_pin` | CLK-AON logic |

### 4.2 Block diagram

![m_gpio_alarm block diagram](figures/M12_alarm_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "M12_alarm_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 170,
    "gap_v": 110,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "ALARM",
      "(m_gpio_alarm)"
    ],
    "block_label": [
      "ALARM",
      "(m_gpio_alarm)"
    ],
    "block_row": [
      "m_gpio_alarm",
      "Module drawn in this figure.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_gpio_alarm frame",
    "Module drawn in this figure.",
    "Section 1"
  ],
  "frame_interfaces": [
    "EAPB",
    "CTLR",
    "EAON",
    "ALM",
    "STAT"
  ],
  "blocks": [
    {
      "key": "APB",
      "label": [
        "Alarm bits APB",
        "(function)"
      ],
      "width": 160,
      "row": 0,
      "col": 0,
      "row_name": "Alarm bits APB (function)",
      "function": "Sticky bits of the detectors of CLK-APB.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "OUT",
      "label": [
        "Outputs",
        "(function)"
      ],
      "width": 140,
      "row": 0,
      "col": 1,
      "row_name": "Outputs (function)",
      "function": "Alarm wires and safe level request.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "REQ",
      "label": [
        "Request handshake",
        "(function)"
      ],
      "width": 180,
      "row": 1,
      "col": 0,
      "row_name": "Request handshake (function)",
      "function": "Clear and test requests to the always-on clock.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "CTL",
      "label": [
        "u_sync_ctl",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 240,
      "row": 2,
      "col": 0,
      "row_name": "u_sync_ctl (m_vlsit_afifo_cell_sync)",
      "function": "Requests and watched pins into CLK-AON.",
      "source": "Section 4.1"
    },
    {
      "key": "AON",
      "label": [
        "Alarm bits AON",
        "(function)"
      ],
      "width": 160,
      "row": 2,
      "col": 1,
      "row_name": "Alarm bits AON (function)",
      "function": "Sticky bits of the detectors of CLK-AON.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "STS",
      "label": [
        "u_sync_sts",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 240,
      "row": 1,
      "col": 1,
      "row_name": "u_sync_sts (m_vlsit_afifo_cell_sync)",
      "function": "Alarm bits and acknowledges into CLK-APB.",
      "source": "Section 4.1"
    }
  ],
  "connectors": [
    {
      "id": "BA",
      "src": "APB",
      "src_side": "R",
      "dst": "OUT",
      "dst_side": "L"
    },
    {
      "id": "RQ",
      "src": "REQ",
      "src_side": "B",
      "dst": "CTL",
      "dst_side": "T"
    },
    {
      "id": "CL",
      "src": "CTL",
      "src_side": "R",
      "dst": "AON",
      "dst_side": "L"
    },
    {
      "id": "AS",
      "src": "AON",
      "src_side": "T",
      "dst": "STS",
      "dst_side": "B"
    },
    {
      "id": "AK",
      "src": "STS",
      "src_side": "L",
      "dst": "REQ",
      "dst_side": "R"
    }
  ],
  "externals": [
    {
      "id": "EAPB",
      "block": "APB",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "EAPB",
        "Errors of CLK-APB"
      ]
    },
    {
      "id": "CTLR",
      "block": "REQ",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CTLR",
        "Clear and test requests"
      ]
    },
    {
      "id": "EAON",
      "block": "AON",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "EAON",
        "Errors of CLK-AON"
      ]
    },
    {
      "id": "ALM",
      "block": "OUT",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "ALM",
        "Alarm, safe level"
      ]
    },
    {
      "id": "STAT",
      "block": "STS",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "STAT",
        "Status"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "BA",
      "name": "Alarm bits of CLK-APB",
      "category": "custom",
      "active": "Alarm bits APB -> Outputs",
      "signals": "reg_apb_p, reg_apb_n"
    },
    {
      "id": "RQ",
      "name": "Requests",
      "category": "custom",
      "active": "Request handshake -> u_sync_ctl",
      "signals": "reg_req"
    },
    {
      "id": "CL",
      "name": "Request pulses",
      "category": "custom",
      "active": "u_sync_ctl -> Alarm bits AON",
      "signals": "w_req_pls"
    },
    {
      "id": "AS",
      "name": "Alarm bits of CLK-AON",
      "category": "custom",
      "active": "Alarm bits AON -> u_sync_sts",
      "signals": "reg_aon_p, reg_aon_n"
    },
    {
      "id": "AK",
      "name": "Acknowledges",
      "category": "custom",
      "active": "u_sync_sts -> Request handshake",
      "signals": "w_ack_s"
    },
    {
      "id": "EAPB",
      "name": "Errors of CLK-APB",
      "category": "custom",
      "active": "detectors -> Alarm bits APB",
      "signals": "i_err_apb, i_clr"
    },
    {
      "id": "CTLR",
      "name": "Clear and test requests",
      "category": "custom",
      "active": "u_core -> Request handshake",
      "signals": "i_clr, i_inj"
    },
    {
      "id": "EAON",
      "name": "Errors of CLK-AON",
      "category": "custom",
      "active": "detectors -> Alarm bits AON",
      "signals": "i_err_aon, i_run_aon, i_dead_apb, i_dead_aon"
    },
    {
      "id": "ALM",
      "name": "Alarm, safe level",
      "category": "custom",
      "active": "Outputs -> SoC, u_pad",
      "signals": "o_safety_alarm_p, o_safety_alarm_n, o_force_p, o_force_n, o_force_s"
    },
    {
      "id": "STAT",
      "name": "Status",
      "category": "custom",
      "active": "u_sync_sts -> u_core",
      "signals": "o_alarm_sts, o_run_aon_s"
    }
  ],
  "legend_note": "Dashed blocks are function blocks written directly in the module RTL; solid blocks are child module instances.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. m_gpio_alarm block diagram. Source: `figures/M12_alarm_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_apb | input | 1 | clock | CLK-APB | N/A: clock | Clocks and resets of the two domains | detectors, u_core, u_pad, alarm ports |
| i_rst_n_apb | input | 1 | reset | CLK-APB | N/A: input | Clocks and resets of the two domains | detectors, u_core, u_pad, alarm ports |
| i_clk_aon | input | 1 | clock | CLK-AON | N/A: clock | Clocks and resets of the two domains | detectors, u_core, u_pad, alarm ports |
| i_rst_n_aon | input | 1 | reset | CLK-AON | N/A: input | Clocks and resets of the two domains | detectors, u_core, u_pad, alarm ports |
| i_rst_n_hs | input | 1 | reset | CLK-AON | N/A: input | Handshake reset: asserted by the reset pin of either domain, released in CLK-AON | u_dont_touch_rst_lvl_r |
| i_err_apb | input | LPARA_DET_NUM | level | CLK-APB | N/A: input | Errors of the detectors of CLK-APB; the bits 1, 3 and 5 are not used | detectors, u_core, u_pad, alarm ports |
| i_err_aon | input | LPARA_AON_NUM + 1 | level | CLK-AON | N/A: input | Errors of the detectors of CLK-AON {wake synchronizers, level synchronizers, resets, lockstep} and its compare state | detectors, u_core, u_pad, alarm ports |
| i_run_aon | input | 1 | level | CLK-AON | N/A: input | Errors of the detectors of CLK-AON {wake synchronizers, level synchronizers, resets, lockstep} and its compare state | detectors, u_core, u_pad, alarm ports |
| i_dead_apb | input | 1 | level | CLK-APB | N/A: input | The compare of CLK-APB does not run; flop with the main reset | u_dcls_core |
| i_dead_aon | input | 1 | level | CLK-AON | N/A: input | The compare of CLK-AON does not run; flop with the main reset | u_dcls_aon |
| i_clr | input | LPARA_DET_NUM | level | CLK-APB | N/A: input | Clear and injection requests of software, one bit per detector | detectors, u_core, u_pad, alarm ports |
| i_inj | input | LPARA_DET_NUM | pulse | CLK-APB | N/A: input | Clear and injection requests of software, one bit per detector | detectors, u_core, u_pad, alarm ports |
| o_inj_aon | output | LPARA_AON_NUM | pulse | CLK-AON | 0 | Clear and injection requests of software, one bit per detector | detectors, u_core, u_pad, alarm ports |
| i_sfty_pin | input | PARA_PIN_NUM | level | CLK-APB | N/A: input | Watched pins for the synchronizer check in CLK-AON | detectors, u_core, u_pad, alarm ports |
| o_sfty_pin_aon | output | PARA_PIN_NUM | level | CLK-AON | 0 | Watched pins for the synchronizer check in CLK-AON | detectors, u_core, u_pad, alarm ports |
| o_alarm_sts | output | LPARA_DET_NUM | level | CLK-APB | 0 | Status for gpio_sfty_sts | detectors, u_core, u_pad, alarm ports |
| o_run_aon_s | output | 1 | level | CLK-APB | 0 | Status for gpio_sfty_sts | detectors, u_core, u_pad, alarm ports |
| o_busy | output | 1 | level | CLK-APB | 1 until the ready flag returns | Status for gpio_sfty_sts | detectors, u_core, u_pad, alarm ports |
| o_force_p | output | 1 | level | CLK-AON and CLK-APB | 0 | Safe level request to u_pad: both polarities, and synchronous to CLK-APB | detectors, u_core, u_pad, alarm ports |
| o_force_n | output | 1 | level | CLK-AON and CLK-APB | 1 | Safe level request to u_pad: both polarities, and synchronous to CLK-APB | detectors, u_core, u_pad, alarm ports |
| o_force_s | output | 1 | level | CLK-APB | 0 | Safe level request to u_pad: both polarities, and synchronous to CLK-APB | detectors, u_core, u_pad, alarm ports |
| o_safety_alarm_p | output | 1 | level | CLK-AON and CLK-APB | 0 | Alarm outputs of the IP | detectors, u_core, u_pad, alarm ports |
| o_safety_alarm_n | output | 1 | level | CLK-AON and CLK-APB | 1 | Alarm outputs of the IP | detectors, u_core, u_pad, alarm ports |

### 5.2 Interface groups and protocol

An error is a pulse of one cycle or longer. The status register shows a detector when either of its two flops shows the alarm, so a stuck flop is visible. The bits of CLK-AON drive the alarm wires and the safe level directly, also while CLK-APB is stopped.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| PARA_PIN_NUM | 8 | 1 to 32 | Number of GPIO pins |
| PARA_SYNC_STAGES | 2 | 2 or 3 | Flops per synchronizer (FEAT-024) |

## 7. FSMs

None: the request handshake is one flop per request bit and its acknowledge.

## 8. Waveforms

None: the module adds no timing of its own to the waveforms of TOP section 10.3; the cycle numbers are in section 3.

## 9. Registers used

`gpio_sfty_sts`, `gpio_sfty_clr`, `gpio_sfty_inj` and `gpio_sfty_pin` through `u_core`.

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB, CLK-AON | 500 MHz, 100 MHz | 30 levels | OR over 12 bits | Within target |

Area: below 1 kGE without the synchronizers of the watched pins.

## 11. Reset, errors and corner cases

After reset there is no alarm. The negative wires reset to 1, and their synchronizers too, so a reset of one domain shows no alarm in the status. A reset of a domain clears the alarm bits of this domain. `o_busy` is 1 until the ready flag of the request handshake returns, also after a reset of one domain alone (DEC-046). The alarm flops have the reset of the lockstep copy; when this reset sticks, the watchdog levels raise the alarm without them (DEC-043).

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 to MFN-04 | simulation | `t_sfty_ctrl`: every detector with and without key, clear, status; `t_sfty_quiet`: alarm in sleep |
| MFN-05 | simulation | `t_sfty_fault`: stuck reset of each copy |
| One wire stuck | planted fault | F25: both wires held idle; C4 of `t_sfty_ctrl` fails |

## 13. Open items

None.
