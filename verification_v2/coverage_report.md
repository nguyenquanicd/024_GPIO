# GPIO 2.0 coverage report

Written by `scripts/run_cov.py` on 2026-12-27. Do not edit. Method: `dv_spec.md` 6.3; remaining holes and limits: `dv_spec.md` section 11.

Runs merged: 85 (synthesis branch, seed 1, 7 configurations). Output mismatches between the simulation and the coverage model: 0. Approved exclusions (`coverage_exclusions.csv`): 88 toggle points (55682 points without them) and 2 line points (629 points without them); bits that Yosys proves constant are not counted.

Goal: 95 percent for every total and every module. Result: **REACHED**.

## Totals

| Metric | Hit | % |
|---|---|---|
| Lines | 1761 / 1761 | 100.0 |
| Line points (blocks and branches) | 627 / 627 | 100.0 |
| Toggle | 55594 / 55594 | 100.0 |
| Functional bins | 360 / 360 | 100.0 |

## Modules

| File | Lines | % | Line points | % | Toggle | % |
|---|---|---|---|---|---|---|
| m_gpio_aon.sv | 73 / 73 | 100.0 | 28 / 28 | 100.0 | 2858 / 2858 | 100.0 |
| m_gpio_cap.sv | 70 / 70 | 100.0 | 29 / 29 | 100.0 | 492 / 492 | 100.0 |
| m_gpio_ctrl.sv | 127 / 127 | 100.0 | 61 / 61 | 100.0 | 15548 / 15548 | 100.0 |
| m_gpio_hs.sv | 29 / 29 | 100.0 | 18 / 18 | 100.0 | 22 / 22 | 100.0 |
| m_gpio_pad.sv | 82 / 82 | 100.0 | 43 / 43 | 100.0 | 3680 / 3680 | 100.0 |
| m_gpio_rst_lvl.sv | 5 / 5 | 100.0 | 3 / 3 | 100.0 | 14 / 14 | 100.0 |
| m_gpio_top.sv | 22 / 22 | 100.0 | 13 / 13 | 100.0 | 10068 / 10068 | 100.0 |
| m_vlsit_afifo_cell_sync.sv | - | - | - | - | 16 / 16 | 100.0 |
| m_vlsit_csr_gpio.sv | 1353 / 1353 | 100.0 | 432 / 432 | 100.0 | 22880 / 22880 | 100.0 |
| m_vlsit_rst_sync.sv | - | - | - | - | 6 / 6 | 100.0 |
| m_vlsit_rst_sync_scan.sv | - | - | - | - | 10 / 10 | 100.0 |

A module without line points has no procedural code.

## Functional coverage (COV: specification 15.3, XCOV: dv_spec 6.3)

| Item | Bins hit | % | Bins not hit |
|---|---|---|---|
| COV-001 | 20 / 20 | 100.0 | none |
| COV-002 | 24 / 24 | 100.0 | none |
| COV-003 | 8 / 8 | 100.0 | none |
| COV-004 | 12 / 12 | 100.0 | none |
| XCOV-001 | 128 / 128 | 100.0 | none |
| XCOV-002 | 128 / 128 | 100.0 | none |
| XCOV-003 | 24 / 24 | 100.0 | none |
| XCOV-004 | 16 / 16 | 100.0 | none |

## Runs

| Configuration | Tests |
|---|---|
| CFG-FULL | t_reg_apb_access, t_out_drive_atomic, t_irq_trigger_types, t_sys_irq_counters, t_glitch_debounce_wake, t_pattern_match, t_capture_dma, t_dout_pin_dma, t_lock_cfgchk, t_alt_safe, t_ochk_loopback, t_apb_parity, t_boot_caps, t_reset_events, t_pin_sweep_in, t_pin_sweep_out, t_cnt_carry, t_upset_recovery, t_dbnc_presc, t_opt_cross, t_set_clear_race, t_cnt_long, t_upset_sweep, t_clk_ratio |
| CFG-SAFE16 | t_boot_caps, t_alt_safe, t_apb_parity, t_lock_cfgchk, t_glitch_debounce_wake, t_irq_trigger_types, t_sys_irq_counters, t_reg_apb_access, t_reset_events, t_pin_sweep_in, t_pin_sweep_out, t_cnt_carry, t_upset_recovery, t_dbnc_presc, t_opt_cross, t_set_clear_race, t_cnt_long, t_upset_sweep, t_clk_ratio |
| CFG-MCU32 | t_reg_apb_access, t_out_drive_atomic, t_irq_trigger_types, t_sys_irq_counters, t_glitch_debounce_wake, t_pattern_match, t_lock_cfgchk, t_alt_safe, t_boot_caps, t_reset_events, t_pin_sweep_in, t_pin_sweep_out, t_cnt_carry, t_opt_cross, t_cnt_long |
| CFG-CAM16 | t_capture_dma, t_dout_pin_dma, t_reg_apb_access, t_reset_events |
| CFG-BASE | t_reg_apb_access, t_out_drive_atomic, t_irq_trigger_types, t_reset_events |
| CFG-MIN1 | t_reg_apb_access, t_out_drive_atomic, t_irq_trigger_types, t_reset_events |
| CFG-ALL32 | t_reg_apb_access, t_boot_caps, t_alt_safe, t_ochk_loopback, t_lock_cfgchk, t_apb_parity, t_capture_dma, t_dout_pin_dma, t_reset_events, t_pin_sweep_out, t_cnt_carry, t_upset_recovery, t_opt_cross, t_set_clear_race, t_upset_sweep |
