// ============================================================================
// Testcase t_sfty_race  (TC-29)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-29, P1. Writes and resets that meet a change of the other clock domain. Target defects: false alarm of the two safe paths (BUG-019), clear or injection request lost after a reset of CLK-APB (BUG-020). |
// | Specification trace and setup | SM-10, SM-13; REQ-FUNC-024, REQ-FUNC-034; DEC-045, DEC-046. CFG-ASILB, CFG-ASILD, CFG-ASILD32, CFG-ASILB1; synthesis branch and metastable branch. |
// | Software / transaction sequence | All pins in the safe state with latch; the request falls at 48 offsets around a release write; a new request of SYNC + 1 cycles comes at 40 offsets around a legal release; the request rises at 48 offsets around the write of the latch bit; 60 short resets of CLK-APB alone while a clear request is open, each followed by a new clear as soon as busy reads 0; last an injection after such a reset. |
// | Verification method | Alarm lines and monitor of tb_sfty.svh, APB reads, count of the request pulses in CLK-AON. |
// | Check inventory | C1 no alarm when the request falls next to a release write. C2 no alarm when a new request comes next to a release. C3 no alarm when the latch bit is set next to a rising request. C4 both hold flags are equal after each race and a held pin stays in the safe state. C5 busy returns to 0 after a reset of CLK-APB. C6 a clear written after busy = 0 reaches CLK-AON exactly once. C7 an injection after a reset raises the alarm and can be cleared. |
// | Replay and evidence | python scripts/run_tb.py run --test t_sfty_race --cfg CFG-ASILD --branch metastable --seed 1 --vcd |
// ============================================================================
`ifndef TB_NETLIST
integer rc_pls = 0;                                    // clear requests of detector 1 seen in CLK-AON
generate
  if (P_ASIL_TARGET != 0) begin : g_rc
    always @(posedge clk_aon) if (dut.gen_sfty.u_alarm.w_req_pls[0]) rc_pls = rc_pls + 1;
  end
endgenerate

// one race is over: compare the alarm and the hold flags, then back to no request and no hold
task automatic rc_end(input string c, input integer k);
  reg [31:0] v;
  begin
    cyc_n(24);
    ck(c, alarm_p === 1'b0 && alarm_n === 1'b1, $sformatf("offset %0d: alarm %b/%b status 0x%03h", k, alarm_p, alarm_n, probe_alarm_sts));
    if (P_ASIL_TARGET != 0)
      ck("C4", dut.u_pad.o_safe_hold === dut.u_pad.o_safe_hold_r, $sformatf("offset %0d: hold flags %b %b", k, dut.u_pad.o_safe_hold, dut.u_pad.o_safe_hold_r));
    rd(A_GPIO_SAFE_STS, v);
    if (v != 32'h0) ck("C4", ((pad_oe32 & pad_out32) & PINMASK) === PINMASK, $sformatf("offset %0d: gpio_safe_sts 0x%08h, pads oe 0x%08h out 0x%08h", k, v, pad_oe32, pad_out32));
    #0.2; safe_req = 1'b0; cyc_n(12);
    wr(A_GPIO_SAFE_REL, 32'h1); cyc_n(12);
    rd(A_GPIO_SAFE_STS, v);
    ck("C4", v === 32'h0, $sformatf("offset %0d: gpio_safe_sts 0x%08h after the release", k, v));
    if (alarm_p !== 1'b0) sfty_clear(v);                 // each offset is judged on its own
  end
endtask

// short reset of CLK-APB alone, 3 cycles long, at a free phase
task automatic rc_reset;
  begin
    @(posedge clk_apb); #((0.3 + 0.1 * (rnd(0, 4))) * T_APB);      // not on a clock edge, for the clocked checkers
    tb_ready = 1'b0; rst_n_apb = 1'b0; psel <= 1'b0; penable <= 1'b0; apb_busy = 1'b0; model_reset;
    #(3.1 * T_APB); rst_n_apb = 1'b1; chg_cyc = cyc;
    cyc_n(SYNC + 2 + msync_extra); tb_ready = 1'b1;
  end
endtask

task automatic t_sfty_race;
  reg [31:0] v;
  integer k, n0;
  reg ok;
  real t;
  begin
    test_begin("t_sfty_race");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7");
    init_clear;
    wr(A_GPIO_SAFE_VAL, PINMASK); wr(A_GPIO_SAFE_OE, PINMASK); wr(A_GPIO_SAFE_EN, PINMASK);
    wr(A_GPIO_SAFE_CTRL, 32'h1); cyc_n(20);
    // the offsets step by a quarter of a cycle; 0.2 ns keeps the change away from the clock edge in the
    // synthesis branch, 1.95 ns puts it into the sampling window of the metastable branch
`ifdef VLSIT_SYNTHESIS
    t = 0.2;
`else
    t = 1.95;
`endif
    for (k = 0; k < 48; k = k + 1) begin
      #(t); safe_req = 1'b1; cyc_n(20); #(t);
      fork wr(A_GPIO_SAFE_REL, 32'h1); begin #(k * 0.25 * T_APB); safe_req = 1'b0; end join
      if (k == 10 && fault_is("F29_hold_skew")) begin sf_id = 21; sf_on = 1'b1; cyc_n(8); sf_on = 1'b0; end
      rc_end("C1", k);
    end
    for (k = 0; k < 40; k = k + 1) begin
      #(t); safe_req = 1'b1; cyc_n(20); #(t); safe_req = 1'b0; cyc_n(12);
      rd(A_GPIO_SAFE_STS, v); #(t);
      fork wr(A_GPIO_SAFE_REL, 32'h1);
           begin #(k * 0.25 * T_APB); safe_req = 1'b1; #((SYNC + 1) * T_APB); safe_req = 1'b0; end join
      rc_end("C2", k);
    end
    for (k = 0; k < 48; k = k + 1) begin
      wr(A_GPIO_SAFE_CTRL, 32'h0); cyc_n(12); #(t);
      fork wr(A_GPIO_SAFE_CTRL, 32'h1); begin #(k * 0.25 * T_APB); safe_req = 1'b1; end join
      rc_end("C3", k);
    end
    // ---- requests of the alarm block after a reset of CLK-APB alone ----
    apb_idle_min = 0; apb_idle_max = 0;                  // back-to-back: the window of a lost request is short
    for (k = 0; k < 60; k = k + 1) begin
      aon_n(8); cyc_n(8);
      sfty_wr(A_GPIO_SFTY_CLR, 32'hFFF);
      #(0.2 + 0.061 * k * T_AON); rc_reset;
      v = 32'h4_0000; n0 = 0;
      while (v[18] && n0 < 200) begin rd(A_GPIO_SFTY_STS, v); n0 = n0 + 1; end
      ck("C5", v[18] === 1'b0, $sformatf("reset %0d: busy stays 1", k));
      // at once: an old request may still be in the synchronizers of CLK-AON
      if (!(k == 5 && fault_is("F30_clear_lost"))) sfty_wr(A_GPIO_SFTY_CLR, 32'hFFF);
      n0 = rc_pls;
      aon_n(10 + msync_extra);
      ck("C6", rc_pls == n0 + 1, $sformatf("reset %0d: %0d clear pulses in CLK-AON, 1 expected", k, rc_pls - n0));
    end
    apb_idle_max = 2;
    alm_allow = 12'h002;
    sfty_wr(A_GPIO_SFTY_INJ, 32'd1);
    wait_alarm(1'b1, alm_lim(0), ok, t);
    ck("C7", ok, "injection after the resets: no alarm");
    #(4 * T_AON + (SYNC + 4) * T_APB);
    sfty_clear(v);
    ck("C7", v === 32'h0003_0000 && alarm_p === 1'b0, $sformatf("status after the clear 0x%08h", v));
    alm_allow = 12'h0;
  end
endtask
`else
task automatic t_sfty_race; test_begin("t_sfty_race"); endtask
`endif
