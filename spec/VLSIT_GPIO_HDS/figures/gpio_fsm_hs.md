# FSM: hs

Initial state: `ENUM_ST_HS_IDLE`

Reset entry: `i_rst_n_apb` active-low.

![FSM: hs](<gpio_fsm_hs.svg>)

Sources: [gpio_fsm_hs.drawio](<gpio_fsm_hs.drawio>) | [gpio_fsm_hs.json](<gpio_fsm_hs.json>) | [gpio_fsm_hs_layout_report.txt](<gpio_fsm_hs_layout_report.txt>)

## Transition and global state control mapping

| Kind | Label / effect | Boolean expression |
|---|---|---|
| Transition | work pending | `i_en & i_pend & !i_ack` |
| Transition | ack high | `i_en & i_ack` |
| Transition | disabled | `!i_en` |
| Transition | ack low or disabled | `!i_ack \| !i_en` |
