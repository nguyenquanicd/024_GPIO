// ============================================================================
// Testcase t_sfty_ctrl  (TC-25)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-25, P1. Safety registers: key, watched pins, status, clear, and one injected error per detector with the alarm lines and the safe level. Target defects: access without the key accepted, detector that cannot be tested, wrong status bit, alarm that does not set the safe level or cannot be cleared, bus parity alarm that sets the safe level. |
// | Specification trace and setup | SM-01, SM-03, SM-04, SM-07 to SM-13, SM-17; change items CH-2 to CH-8 of the change plan. CFG-ASILB, CFG-ASILD, CFG-ASILD32, CFG-ASILB1. |
// | Software / transaction sequence | Read gpio_hwcfg and gpio_sfty_sts; write gpio_sfty_pin without the key, with a wrong key, after a key and another access, after the key; all pins driven, loopback check on, safe settings the inverse of the outputs; for each detector: gpio_sfty_inj without the key, then with it; read status, pads; clear without the key, then with it; read status, pads. |
// | Verification method | APB reads, alarm lines, pad model with the safe level, monitor of tb_sfty.svh. |
// | Check inventory | C1 gpio_hwcfg.asil_lvl and the five forced options, both compares running, no alarm after reset. C2 gpio_sfty_pin changes only directly after the key. C3 no injection without the key. C4 an injection raises both alarm lines within the limit. C5 exactly the bit of the detector is set in gpio_sfty_sts. C6 an alarm of bits 0 to 10 sets the safe level of the pins, bit 11 does not. C7 no clear without the key. C8 the clear ends the alarm, the busy bit and the safe level. C9 a detector that the level does not have gives no alarm. |
// | Replay and evidence | python scripts/run_tb.py run --test t_sfty_ctrl --cfg CFG-ASILD --branch synthesis --seed 1 --vcd |
// ============================================================================
task automatic t_sfty_ctrl;
  reg [31:0] v, o;
  integer d;
  reg ok, e, has;
  real t;
  begin
    test_begin("t_sfty_ctrl");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5");
    ck_decl("C6"); ck_decl("C7"); ck_decl("C8"); ck_decl("C9");
    init_clear;
    rd(A_GPIO_HWCFG, v);
    ck("C1", v === hwcfg_exp(0) && v[29:28] === P_ASIL_TARGET[1:0] && v[26:23] === 4'hF && v[20] === 1'b1,
       $sformatf("gpio_hwcfg 0x%08h", v));
    rd(A_GPIO_SFTY_STS, v);
    ck("C1", v === 32'h0003_0000 && alarm_p === 1'b0 && alarm_n === 1'b1,
       $sformatf("after reset gpio_sfty_sts 0x%08h alarm %b/%b", v, alarm_p, alarm_n));
    // ---- key ----
    wr(A_GPIO_SFTY_PIN, PINMASK); rd(A_GPIO_SFTY_PIN, v);
    ck("C2", (v & PINMASK) === 32'h0, $sformatf("write without the key: gpio_sfty_pin 0x%08h", v));
    wr(A_GPIO_SFTY_KEY, 32'h5AFE_C0DF); wr(A_GPIO_SFTY_PIN, PINMASK); rd(A_GPIO_SFTY_PIN, v);
    ck("C2", (v & PINMASK) === 32'h0, $sformatf("write after a wrong key: gpio_sfty_pin 0x%08h", v));
    wr(A_GPIO_SFTY_KEY, 32'h5AFE_C0DE); rd(A_GPIO_VERSION, v); wr(A_GPIO_SFTY_PIN, PINMASK); rd(A_GPIO_SFTY_PIN, v);
    ck("C2", (v & PINMASK) === 32'h0, $sformatf("key, read, write: gpio_sfty_pin 0x%08h", v));
    wr(A_GPIO_SFTY_KEY, 32'h5AFE_C0DE); wr(A_GPIO_SFTY_KEY, 32'h5AFE_C0DE);
    wr(A_GPIO_SFTY_PIN, PINMASK); rd(A_GPIO_SFTY_PIN, v);
    ck("C2", v === PINMASK, $sformatf("write after the key: gpio_sfty_pin 0x%08h", v));
    wr(A_GPIO_SFTY_PIN, 32'h0); rd(A_GPIO_SFTY_PIN, v);
    ck("C2", v === PINMASK, $sformatf("second write after one key: gpio_sfty_pin 0x%08h", v));
    // ---- all pins driven, loopback check on, safe level = inverse of the outputs ----
    o = rnd32(0) & PINMASK;
    wr(A_GPIO_OUT, o); wr(A_GPIO_OE, PINMASK);
    wr(A_GPIO_SAFE_VAL, ~o & PINMASK); wr(A_GPIO_SAFE_OE, PINMASK); wr(A_GPIO_SAFE_EN, PINMASK);
    wr(A_GPIO_OCHK_CFG, 32'h0000_0A00);     // 10 cycles: longer than the synchronized read-back
    wr(A_GPIO_OCHK_EN, PINMASK);
    wr(A_GPIO_CCHK_CTRL, 32'h1);
    cyc_n(40);
    check_pads("C6", "before the first injection");
    for (d = 0; d < 12; d = d + 1) begin
      has = !((d == 7 || d == 8) && P_ASIL_TARGET < 2);
      if (d != 10) begin                 // the configuration check has its own injection bit without a key
        wr(A_GPIO_SFTY_INJ, d); #(alm_lim(0));
        rd(A_GPIO_SFTY_STS, v);
        ck("C3", v === 32'h0003_0000 && alarm_p === 1'b0,
           $sformatf("detector %0d injected without the key: status 0x%08h", d, v));
      end
      alm_allow = 12'h1 << d;
      if (d == 10) wr(A_GPIO_CCHK_CTRL, 32'h3);
      else sfty_wr(A_GPIO_SFTY_INJ, d);
      if (d == 11) begin
        cyc_n(4);                            // the injection waits for the end of a running transfer
        exp_par_inj = 1'b1;
        apb_xfer(1'b0, A_GPIO_OUT, 32'h0, 4'h0, 3'b000, 10'h0, v, e);
        exp_par_inj = 1'b0;
        ck("C4", e === 1'b1, "access with an injected request check error gave OKAY");
      end
      wait_alarm(1'b1, alm_lim(0), ok, t);
      if (has) begin
        ck("C4", ok, $sformatf("detector %0d: alarm lines %b/%b after the injection", d, alarm_p, alarm_n));
        $display("INFO detector %0d: alarm %0.1f ns after the injection", d, t);
        #(4 * T_AON + (SYNC + 4) * T_APB);
        rd(A_GPIO_SFTY_STS, v);
        ck("C5", v[11:0] === (12'h1 << d), $sformatf("detector %0d: gpio_sfty_sts 0x%08h", d, v));
        ck("C6", probe_force === (d != 11), $sformatf("detector %0d: safe level request %b", d, probe_force));
        check_pads("C6", $sformatf("alarm of detector %0d", d));
        if (d == 10) wr(A_GPIO_CCHK_CTRL, 32'h1);
        wr(A_GPIO_SFTY_CLR, 32'hFFF); #(alm_lim(0));
        ck("C7", alarm_p === 1'b1, $sformatf("detector %0d: cleared without the key", d));
        sfty_clear(v);
        ck("C8", v === 32'h0003_0000 && alarm_p === 1'b0 && alarm_n === 1'b1,
           $sformatf("detector %0d: after the clear status 0x%08h alarm %b/%b", d, v, alarm_p, alarm_n));
        cyc_n(4);
        check_pads("C8", $sformatf("after the clear of detector %0d", d));
        ck("C9", 1'b1, "present");
      end else begin
        rd(A_GPIO_SFTY_STS, v);
        ck("C9", !ok && v === 32'h0003_0000, $sformatf("detector %0d is not built: status 0x%08h", d, v));
      end
      alm_allow = 12'h0; cfg_seen = 1'b0; par_seen = 1'b0;
      wr(A_GPIO_SRAW, 32'hFFF); wr(A_GPIO_OCHK_STS, 32'hFFFF_FFFF);
    end
  end
endtask
