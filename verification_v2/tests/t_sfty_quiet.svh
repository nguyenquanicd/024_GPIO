// ============================================================================
// Testcase t_sfty_quiet  (TC-27)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-27, P1. No alarm without a fault under the hardest legal use, and an alarm in sleep. Target defects: false alarm of a filter at a high pin rate or with random synchronizer behaviour, false alarm after a reset of one domain or a stopped clock, alarm lost while CLK-APB is stopped. |
// | Specification trace and setup | SM-07 to SM-13, SM-17; change plan steps 3 to 5. CFG-ASILB, CFG-ASILD, CFG-ASILD32, CFG-ASILB1; synthesis branch and metastable branch. |
// | Software / transaction sequence | All pins watched, loopback check on; 40 rounds of random pin, alternate function and safe request activity with register traffic, each level of a watched pin longer than one cycle of both clocks (integration limit of SM-11); reset of CLK-APB alone and of CLK-AON alone; CLK-APB stopped with pin activity; injection into the always-on compare, then CLK-APB stopped before the alarm; clear after the clock runs again. |
// | Verification method | Alarm monitor of tb_sfty.svh in every half cycle, APB reads, pads. |
// | Check inventory | C1 no alarm during the random activity. C2 no alarm after a reset of one domain, and both compares run again. C3 no alarm with CLK-APB stopped. C4 an alarm of CLK-AON reaches the alarm lines and the pads while CLK-APB is stopped. C5 it can be read and cleared after the wake-up. C6 the monitor compared the lines in every round. |
// | Replay and evidence | python scripts/run_tb.py run --test t_sfty_quiet --cfg CFG-ASILD --branch metastable --seed 1 --vcd |
// ============================================================================
task automatic t_sfty_quiet;
  reg [31:0] v;
  integer k, j, i, n0;
  reg ok;
  real t;
  begin
    test_begin("t_sfty_quiet");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6");
    init_clear;
    sfty_wr(A_GPIO_SFTY_PIN, PINMASK);
    wr(A_GPIO_SAFE_OE, rnd32(0)); wr(A_GPIO_SAFE_VAL, rnd32(0)); wr(A_GPIO_SAFE_EN, rnd32(0) | 32'h1);
    wr(A_GPIO_SAFE_CTRL, 32'h1); wr(A_GPIO_CCHK_CTRL, 32'h1);
    wr(A_GPIO_OCHK_CFG, 32'h0000_0A00);     // 10 cycles: longer than the synchronized read-back
    wr(A_GPIO_OCHK_EN, PINMASK);
    n0 = alm_n_mon;
    for (k = 0; k < 40; k = k + 1) begin
      wr(A_GPIO_OE, rnd32(0)); wr(A_GPIO_OUT, rnd32(0));
      if (k % 4 == 0) begin wr(A_GPIO_ALT_SEL0, rnd32(0)); wr(A_GPIO_ALT_SEL1, rnd32(0)); wr(A_GPIO_ALT_IDLE, rnd32(0)); end
      if (k % 5 == 0) begin wr(A_GPIO_WAKE_EN, rnd32(0)); wr(A_GPIO_SYNC_EN, rnd32(0)); end
      fork
        for (j = 0; j < 14; j = j + 1) begin
          i = rnd(0, N - 1);
          pad_set(i, rnd(0, 1));
          alt0_out = rnd32(0); alt1_out = rnd32(0); alt0_oe = rnd32(0); alt1_oe = rnd32(0);
          #(rnd(11, 25) * T_AON / 10.0);     // a level of a watched pin lasts longer than one cycle of both clocks
        end
        begin
          #((rnd(0, 30) + 0.5) * T_APB / 10.0);
          if (rnd(0, 2) == 0) begin safe_req = 1'b1; #((rnd(1, 60) + 0.2) * T_APB / 10.0); safe_req = 1'b0; end
        end
        begin rd(A_GPIO_IN, rdv); rd(A_GPIO_IRQ_RAW, rdv); wr(A_GPIO_IRQ_RAW, rdv); wr(A_GPIO_SAFE_REL, 32'h1); end
      join
      cyc_n(SYNC + 2);
      if (k == 20 && fault_is("F27_false_alarm")) begin sf_id = 1; sf_on = 1'b1; cyc_n(3); sf_on = 1'b0; cyc_n(8); end
      ck("C1", alarm_p === 1'b0 && alarm_n === 1'b1,
         $sformatf("round %0d: alarm %b/%b status 0x%03h", k, alarm_p, alarm_n, probe_alarm_sts));
    end
    ck("C6", alm_n_mon - n0 > 40 * 20, $sformatf("monitor compares: %0d", alm_n_mon - n0));
    // ---- reset of one domain ----
    for (k = 0; k < 6; k = k + 1) begin
      reset_dut(k[0] == 1'b0, k[0] == 1'b1);
      if (k[0] == 1'b0) sfty_wr(A_GPIO_SFTY_PIN, PINMASK);
      for (j = 0; j < 20; j = j + 1) begin pad_set(rnd(0, N - 1), rnd(0, 1)); #(rnd(11, 25) * T_AON / 10.0); end
      aon_n(3 * SYNC + 14);
      rd(A_GPIO_SFTY_STS, v);
      ck("C2", v === 32'h0003_0000 && alarm_p === 1'b0,
         $sformatf("reset of %0s alone: status 0x%08h", k[0] ? "CLK-AON" : "CLK-APB", v));
    end
    // ---- CLK-APB stopped ----
    for (i = 0; i < N; i = i + 1) pad_set(i, 1'b0);
    wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0); wr(A_GPIO_OUT, 32'h0); wr(A_GPIO_OE, PINMASK);
    wr(A_GPIO_SAFE_VAL, PINMASK); wr(A_GPIO_SAFE_OE, PINMASK); wr(A_GPIO_SAFE_EN, PINMASK);
    cyc_n(8);
    @(negedge clk_apb); apb_run = 1'b0;
    for (j = 0; j < 40; j = j + 1) begin pad_set(rnd(0, N - 1), rnd(0, 1)); #(rnd(11, 30) * T_AON / 10.0); end
    ck("C3", alarm_p === 1'b0, "alarm while CLK-APB is stopped");
    apb_run = 1'b1; cyc_n(2 * SYNC + 8);
    ck("C3", alarm_p === 1'b0, "alarm after CLK-APB runs again");
    alm_allow = 12'h002;
    sfty_wr(A_GPIO_SFTY_INJ, 32'd1);
    cyc_n(3);                              // the request has left the register, the alarm is not yet there
    @(negedge clk_apb); apb_run = 1'b0;
    wait_alarm(1'b1, alm_lim(0), ok, t);
    ck("C4", ok, "always-on alarm with CLK-APB stopped");
    #0.5;
    ck("C4", ((pad_oe32 & pad_out32) & PINMASK) === PINMASK,
       $sformatf("pads oe 0x%08h out 0x%08h in sleep, safe level expected", pad_oe32, pad_out32));
    #(5 * T_AON); apb_run = 1'b1; cyc_n(SYNC + 4);
    rd(A_GPIO_SFTY_STS, v);
    ck("C5", v[11:0] === 12'h002, $sformatf("status after the wake-up 0x%08h", v));
    sfty_clear(v);
    ck("C5", v === 32'h0003_0000 && alarm_p === 1'b0, $sformatf("status after the clear 0x%08h", v));
    alm_allow = 12'h0;
  end
endtask
