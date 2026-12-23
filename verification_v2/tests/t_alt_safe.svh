// ============================================================================
// Testcase t_alt_safe  (TC-10)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-10, P1. Pad source selection (GPIO, alternate functions 0 and 1, absent function and code 3) and alternate input gating, overridden by the clockless safe state with hold, latch and release. Target defects: wrong source per code, selection not registered, alternate input not idled, safe override needing a clock, hold released while the request is still high, safe status missing. |
// | Specification trace and setup | TEST-020, TEST-023, REQ-FUNC-021, REQ-FUNC-022, REQ-FUNC-023, REQ-FUNC-024, OP-015, OP-016, OP-018, WF-023, 11.2.16, 11.2.17, SVA-005. CFG-FULL, CFG-SAFE16. |
// | Software / transaction sequence | gpio_oe/out random; per pin a random code 0..3 in gpio_alt_sel0/1; 20 random changes of i_alt0/1_out/oe and pad inputs with pad and alternate-input checks; gpio_alt_idle random; safe_en/oe/val random; i_safe_req = 1 with i_clk_apb stopped; release; latch = 1 with a request pulse of SYNC + 3 cycles; gpio_safe_rel while the request is high, then low. |
// | Verification method | Reference function exp_pad()/exp_alt_in() of tb_model.svh (OP-015, OP-016, OP-018); SVA-005 clocked and clockless assertions; APB reads of gpio_safe_sts and gpio_sraw. |
// | Check inventory | C1 pads follow the selected source for every code, codes of absent functions and 3 behave as GPIO (REQ-FUNC-021). C2 o_alt0_in/o_alt1_in = pad input when selected, gpio_alt_idle otherwise (REQ-FUNC-022). C3 the selection change reaches the pads at the completion edge of the write (10.3 cycle s + 3), not in the PREADY cycle (OP-015, WF-023). C4 i_safe_req forces the safe state with i_clk_apb stopped (REQ-FUNC-023). C5 gpio_safe_sts.req and gpio_sraw.safe after the request (REQ-FUNC-024). C6 with latch = 1 the pads stay safe after the request falls (hold) (REQ-FUNC-024). C7 gpio_safe_rel while the request is high keeps hold; with the request low it clears hold and restores the pads (REQ-FUNC-024). C8 SVA-005 exercised (hits > 0). |
// | Replay and evidence | python scripts/run_tb.py run --test t_alt_safe --cfg CFG-SAFE16 --branch metastable --seed 1 --vcd |
// ============================================================================
task automatic t_alt_safe;
  integer k, i;
  reg [31:0] v, sel_lo, sel_hi, se;
  begin
    test_begin("t_alt_safe");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7"); ck_decl("C8");
    if (P_SAFE_EN != 0) begin spec_require(8); spec_require(9); end
    init_clear;
    wr(A_GPIO_OUT, rnd32(0) & PINMASK);
    wr(A_GPIO_OE, rnd32(0) & PINMASK);
    wr(A_GPIO_OD, 32'h0);
    wr(A_GPIO_ALT_IDLE, rnd32(0) & PINMASK);
    for (i = 0; i < N; i = i + 1) pad_set(i, rnd(0, 1));
    // ---- alternate functions ----
    for (k = 0; k < 20; k = k + 1) begin
      if (k % 5 == 0) begin
        sel_lo = rnd32(0); sel_hi = rnd32(0);
        wr(A_GPIO_ALT_SEL0, sel_lo); wr(A_GPIO_ALT_SEL1, sel_hi);
      end
      alt0_out = rnd32(0); alt0_oe = rnd32(0); alt1_out = rnd32(0); alt1_oe = rnd32(0);
      for (i = 0; i < N; i = i + 1) if (rnd(0, 3) == 0) pad_set(i, rnd(0, 1));
      cyc_n(3);
      check_pads("C1", $sformatf("alternate step %0d", k));
      check_alt_in("C2", $sformatf("alternate step %0d", k));
    end
    // selection timing: pin 0 from GPIO to alternate function 0 (OP-015)
    if (P_ALT_NUM >= 1) begin
      wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0);
      wr(A_GPIO_OE, 32'h1); wr(A_GPIO_OUT, 32'h0);
      alt0_out[0] = 1'b1; alt0_oe[0] = 1'b1;
      cyc_n(3);
      apb_idle_min = 0; apb_idle_max = 0;
      fork
        wr(A_GPIO_ALT_SEL0, 32'h1);
        begin
          wait (pready === 1'b1);
          #0.1;
          ck("C3", pad_out[0] === 1'b0, "pad source changed before the completion edge of the gpio_alt_sel0 write (WF-023)");
        end
      join
      #0.1;
      ck("C3", pad_out[0] === 1'b1, "pad source not switched at the completion edge of the gpio_alt_sel0 write (OP-015, WF-023)");
      apb_idle_min = 0; apb_idle_max = 2;
    end else ck("C3", 1'b1, "not applicable: PARA_ALT_NUM = 0");
    // ---- safe state ----
    if (P_SAFE_EN != 0) begin
      se = rnd32(0) & PINMASK | 32'h1;
      wr(A_GPIO_SAFE_EN, se); wr(A_GPIO_SAFE_OE, rnd32(0) & PINMASK); wr(A_GPIO_SAFE_VAL, rnd32(0) & PINMASK);
      wr(A_GPIO_SAFE_CTRL, 32'h0);
      wr(A_GPIO_SRAW, 32'h100);
      cyc_n(3);
      @(negedge clk_apb); apb_run = 1'b0;
      #(3.3 * T_APB);
      safe_req = 1'b1;
      #1.0;
      check_pads("C4", "i_safe_req = 1 with i_clk_apb stopped");
      #(4 * T_APB);
      apb_run = 1'b1;
      cyc_n(SYNC + 3);
      rd(A_GPIO_SAFE_STS, v);
      ck("C5", v[0] === 1'b1, $sformatf("gpio_safe_sts with the request high: 0x%08h", v));
      rd(A_GPIO_SRAW, v);
      ck("C5", v[8] === 1'b1, $sformatf("gpio_sraw after the request: 0x%08h, safe expected", v));
      safe_req = 1'b0;
      cyc_n(SYNC + 3);
      check_pads("C4", "request released without latch");
      // latch and hold
      wr(A_GPIO_SAFE_CTRL, 32'h1);
      wr(A_GPIO_SRAW, 32'h100);
      @(posedge clk_apb); #0.3; safe_req = 1'b1;
      cyc_n(SYNC + 3);
      @(posedge clk_apb); #0.3; safe_req = 1'b0;
      cyc_n(SYNC + 4);
      rd(A_GPIO_SAFE_STS, v);
      ck("C6", v[1] === 1'b1, $sformatf("latch = 1: gpio_safe_sts 0x%08h after the request fell, hold expected", v));
      check_pads("C6", "hold after the request fell");
      if (fault_is("F10_safe_hold_lost")) begin f_poe_m[0] = 1'b1; f_poe_v[0] = ~sh_safe_oe[0]; end
      cyc_n(3);
      safe_req = 1'b1; cyc_n(SYNC + 3);
      wr(A_GPIO_SAFE_REL, 32'h1);
      rd(A_GPIO_SAFE_STS, v);
      ck("C7", v[1] === 1'b1, $sformatf("gpio_safe_rel with the request high cleared hold: 0x%08h", v));
      safe_req = 1'b0; cyc_n(SYNC + 3);
      wr(A_GPIO_SAFE_REL, 32'h1);
      cyc_n(2);
      rd(A_GPIO_SAFE_STS, v);
      ck("C7", v[1:0] === 2'b00, $sformatf("gpio_safe_rel with the request low: gpio_safe_sts 0x%08h", v));
      cyc_n(3);
      check_pads("C7", "after release");
      f_poe_m = 0;
      ck("C8", u_spec_chk.hit[8] > 0 && u_spec_chk.hit[9] > 0, $sformatf("SVA-005 hits %0d / %0d", u_spec_chk.hit[8], u_spec_chk.hit[9]));
      wr(A_GPIO_SAFE_CTRL, 32'h0); wr(A_GPIO_SRAW, 32'h100);
    end else begin
      safe_req = 1'b1; cyc_n(SYNC + 3);
      check_pads("C4", "safe option absent: request ignored");
      rd(A_GPIO_SAFE_STS, v); ck("C5", v === 32'h0, $sformatf("safe absent: gpio_safe_sts 0x%08h", v));
      safe_req = 1'b0;
      ck("C6", 1'b1, "not applicable"); ck("C7", 1'b1, "not applicable"); ck("C8", 1'b1, "not applicable");
    end
  end
endtask
