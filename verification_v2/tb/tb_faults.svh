// tb_faults.svh - fault injection for testcase qualification (R-096)
// +FAULT=<id> injects one plausible fault from the testbench side only: an override
// of one DUT output as the environment sees it (equivalent to a stuck or wrong DUT
// output), a corruption of one stimulus, or a force of one specification-named
// internal flop.  The DUT source is never edited.  The expected detecting check of
// every fault is recorded in faults/fault_table.csv before the negative run.
string fault_id;
reg    fault_on = 1'b0;
initial begin
  if ($value$plusargs("FAULT=%s", fault_id)) begin
    fault_on = 1'b1;
    $display("FAULT INJECTION: %0s", fault_id);
    case (fault_id)
      // boot-state fault: pin 15 output enable lost during reset (t_boot_caps)
      "F13_boot_oe15_low": begin f_poe_m[N-1] = 1'b1; f_poe_v[N-1] = 1'b0; end
      default: ;
    endcase
    wait (tb_ready === 1'b1);
    case (fault_id)
      "F01_pslverr_stuck0":  begin f_slv_m = 1'b1; f_slv_v = 1'b0; end          // no error response
      "F02_od_drive_high":   begin f_po_m[0] = 1'b1; f_po_v[0] = 1'b1; end      // open-drain pin 0 drives 1
      "F03_int_pin0_stuck0": begin f_ip_m[0] = 1'b1; f_ip_v[0] = 1'b0; end      // pin interrupt 0 lost
      "F04_int_sys_stuck0":  begin f_sys_m = 1'b1; f_sys_v = 1'b0; end          // system interrupt lost
      "F05_wake_stuck0":     begin f_wake_m = 1'b1; f_wake_v = 1'b0; end        // wake request lost
      "F06_pm_pin1_inverted":begin f_pad_inv[1] = 1'b1; end                     // stimulus: pin 1 inverted
      "F07_cap_bit_flip":    begin f_pad_inv[P_CAP_LSB] = 1'b1; end             // stimulus: capture bit 0 inverted
      "F08_out_req_stuck0":  begin f_outreq_m = 1'b1; f_outreq_v = 1'b0; end    // output DMA request lost
      "F09b_lock_oe1_leak":  ;                                                  // applied by t_lock_cfgchk after the lock (pin 1)
      "F09_lock_oe_leak":    ;                                                  // applied by t_lock_cfgchk after the lock
      "F10_safe_hold_lost":  ;                                                  // applied by t_alt_safe (force of reg_safe_hold)
      "F11_ochk_no_stuck":   ;                                                  // read by t_ochk_loopback (stuck fault not applied)
      "F15_int_pin_last_stuck0": begin f_ip_m[N-1] = 1'b1; f_ip_v[N-1] = 1'b0; end  // interrupt of the last pin lost
      "F16_pad_out_last_stuck0": begin f_po_m[N-1] = 1'b1; f_po_v[N-1] = 1'b0; end  // output of the last pin stuck
      "F17_cnt_edge_lost":  ;                                                  // read by t_cnt_carry (last pulse not applied)
      "F18_flip_not_applied": ;                                                // read by t_upset_recovery (one flip not applied)
      "F19_presc_bit19_lost": ;                                                // read by t_dbnc_presc (prescale value written without bit 19)
      "F20_alt_oe3_low":    ;                                                  // applied by t_opt_cross (output enable of pin 3)
      "F21_race_no_event":  ;                                                  // read by t_set_clear_race (hardware event left out)
      "F22_long_edge_lost": ;                                                  // read by t_cnt_long (edge 40001 not applied)
      "F23_flip_lost":      ;                                                  // read by t_upset_sweep (one flip not applied)
      "F24_ratio_pulse_lost": ;                                                // read by t_clk_ratio (one pulse not applied)
      "F12_preadychk_flip":  begin f_rdychk_inv = 1'b1; end                     // response parity wrong
      "F13_boot_oe15_low":   ;
      "F25_alarm_stuck_idle": begin f_alm_m = 1'b1; f_alm_v = 1'b0; end         // alarm lines never leave the idle state
      "F26_real_fault_lost":  ;                                                // read by t_sfty_fault (first fault not applied)
      "F27_false_alarm":      ;                                                // applied by t_sfty_quiet (compare of the core copy)
      "F28_load_false_alarm": ;                                                // applied by t_sfty_load (compare of the core copy)
      "F31_double_flip":      ;                                                // applied by t_sfty_safe_ctl (two synchronizers at once)
      "F32_clear_dropped":    ;                                                // read by t_sfty_safe_ctl (one wake clear not written)
      "F14_int_gpio_glitch": ;                                                  // applied by t_reset_events after release
      default: $display("FAULT INJECTION: unknown fault id %0s (no fault applied)", fault_id);
    endcase
  end
end
function automatic fault_is(input string id);
  begin fault_is = fault_on && (fault_id == id); end
endfunction
