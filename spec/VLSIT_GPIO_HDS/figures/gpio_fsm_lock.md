# FSM: lock

Initial state: `ENUM_ST_LOCK_IDLE`

Reset entry: `i_rst_n_apb` active-low.

![FSM: lock](<gpio_fsm_lock.svg>)

Sources: [gpio_fsm_lock.drawio](<gpio_fsm_lock.drawio>) | [gpio_fsm_lock.json](<gpio_fsm_lock.json>) | [gpio_fsm_lock_layout_report.txt](<gpio_fsm_lock_layout_report.txt>)

## Transition and global state control mapping

| Kind | Label / effect | Boolean expression |
|---|---|---|
| Transition | key written | `w_wr_evt & (w_wr_addr == 0x0F0) & (gpio_lock_key.key == 0xC0DE5AFE)` |
| Transition | other access | `(w_wr_evt \| w_rd_evt) & ~key written` |
