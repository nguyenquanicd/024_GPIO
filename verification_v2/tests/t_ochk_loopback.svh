// ============================================================================
// Testcase t_ochk_loopback  (TC-11)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-11, P2. Output loopback check of driven pins (GPIO source) against the synchronized pad level, with the restart rule and the exclusions (released open-drain, alternate function), reported through the system interrupt group. Target defects: false report on a short disturbance, report missing on a stuck pad, count not restarted on a driven change, check running on excluded pins. |
// | Specification trace and setup | TEST-024, REQ-FUNC-025, REQ-FUNC-010, OP-019, WF-026, ERR-008, 11.2.18. CFG-FULL. Pin 0 push-pull driven 1; check presc = 1, len = 4 (8 APB cycles). |
// | Software / transaction sequence | gpio_ochk_cfg, gpio_ochk_en = pins 0..1; pad 0 stuck at 0 for 4 cycles (short), then for 40 cycles (long); clear; stuck again with a toggle of gpio_out after 6 cycles (restart); pin 1 open-drain released high with the pad pulled low; pin 0 handed to alternate function 0 with the pad stuck against it. |
// | Verification method | Pad model stuck-at injection (stimulus, not a DUT change); APB reads of gpio_ochk_sts and gpio_sraw; o_int_sys. |
// | Check inventory | C1 a mismatch shorter than len ticks is not reported (REQ-FUNC-025). C2 a mismatch longer than len ticks sets gpio_ochk_sts[0] and gpio_sraw.ochk (REQ-FUNC-025, ERR-008). C3 gpio_ochk_sts is cleared by writing 1 (workbook W1C). C4 a change of o_pad_out restarts the count: no report len ticks after the first mismatch when a change occurred in between, report after a full new count (REQ-FUNC-025, OP-019). C5 an open-drain pin released high is not checked (REQ-FUNC-025 'driven'). C6 a pin on an alternate function is not checked (REQ-FUNC-025). C7 o_int_sys follows gpio_sraw.ochk with gpio_sen.ochk = 1 (REQ-FUNC-010). |
// | Replay and evidence | python scripts/run_tb.py run --test t_ochk_loopback --cfg CFG-FULL --branch synthesis --seed 1 --vcd |
// ============================================================================
task automatic ochk_stuck(input integer p, input v, input integer ncyc);
  begin
    if (!fault_is("F11_ochk_no_stuck")) begin stuck_val[p] = v; stuck_en[p] = 1'b1; end
    cyc_n(ncyc);
    stuck_en[p] = 1'b0;
  end
endtask

task automatic t_ochk_loopback;
  reg [31:0] v;
  begin
    test_begin("t_ochk_loopback");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7");
    init_clear;
    if (P_OCHK_EN != 0 && N >= 2) begin
      wr(A_GPIO_OUT, 32'h3); wr(A_GPIO_OE, 32'h3); wr(A_GPIO_OD, 32'h0);
      wr(A_GPIO_OCHK_CFG, {20'h0, 4'd4, 8'd1});
      wr(A_GPIO_SEN, 32'h200);
      wr(A_GPIO_OCHK_EN, 32'h3);
      cyc_n(20);
      wr(A_GPIO_OCHK_STS, 32'hFFFF_FFFF); wr(A_GPIO_SRAW, 32'h200);
      // short
      ochk_stuck(0, 1'b0, 4);
      cyc_n(20);
      rd(A_GPIO_OCHK_STS, v);
      ck("C1", v === 32'h0, $sformatf("4-cycle mismatch reported: gpio_ochk_sts 0x%08h", v));
      // long
      ochk_stuck(0, 1'b0, 40);
      cyc_n(SYNC + 4);
      rd(A_GPIO_OCHK_STS, v);
      ck("C2", v[0] === 1'b1, $sformatf("40-cycle mismatch not reported: gpio_ochk_sts 0x%08h", v));
      rd(A_GPIO_SRAW, v);
      ck("C2", v[9] === 1'b1, $sformatf("gpio_sraw after the mismatch 0x%08h, ochk expected", v));
      ck("C7", int_sys === 1'b1, "o_int_sys low with gpio_sraw.ochk and gpio_sen.ochk set");
      wr(A_GPIO_OCHK_STS, 32'h1); wr(A_GPIO_SRAW, 32'h200);
      cyc_n(3);
      rd(A_GPIO_OCHK_STS, v);
      ck("C3", v === 32'h0, $sformatf("gpio_ochk_sts after write 1: 0x%08h", v));
      ck("C7", int_sys === 1'b0, "o_int_sys high after the clear");
      // restart on a change of the driven value: stuck pad at 0 while out toggles 1 -> 0 -> 1
      if (!fault_is("F11_ochk_no_stuck")) begin stuck_val[0] = 1'b0; stuck_en[0] = 1'b1; end
      cyc_n(1);
      wr(A_GPIO_OUT_CLR, 32'h1);         // driven 0 = pad: no mismatch, count restarts
      wr(A_GPIO_OUT_SET, 32'h1);         // driven 1 again: new count
      cyc_n(1);
      rd(A_GPIO_OCHK_STS, v);
      ck("C4", v[0] === 1'b0, $sformatf("count not restarted by the driven change: gpio_ochk_sts 0x%08h", v));
      cyc_n(20);
      rd(A_GPIO_OCHK_STS, v);
      ck("C4", v[0] === 1'b1, $sformatf("no report after a full new count: gpio_ochk_sts 0x%08h", v));
      stuck_en[0] = 1'b0;
      wr(A_GPIO_OCHK_STS, 32'h3); wr(A_GPIO_SRAW, 32'h200);
      // open-drain released high on pin 1, pad pulled low externally
      wr(A_GPIO_OD, 32'h2); wr(A_GPIO_OUT, 32'h3);
      cyc_n(5); wr(A_GPIO_OCHK_STS, 32'h3);
      pad_set(1, 1'b0);
      cyc_n(40);
      rd(A_GPIO_OCHK_STS, v);
      ck("C5", v[1] === 1'b0, $sformatf("released open-drain pin reported: gpio_ochk_sts 0x%08h", v));
      pad_release(1); wr(A_GPIO_OD, 32'h0);
      // alternate function on pin 0
      if (P_ALT_NUM >= 1) begin
        alt0_out[0] = 1'b1; alt0_oe[0] = 1'b1;
        wr(A_GPIO_ALT_SEL0, 32'h1);
        cyc_n(5); wr(A_GPIO_OCHK_STS, 32'h3);
        stuck_val[0] = 1'b0; stuck_en[0] = 1'b1;
        cyc_n(40);
        stuck_en[0] = 1'b0;
        rd(A_GPIO_OCHK_STS, v);
        ck("C6", v[0] === 1'b0, $sformatf("alternate-function pin reported: gpio_ochk_sts 0x%08h", v));
        wr(A_GPIO_ALT_SEL0, 32'h0);
      end else ck("C6", 1'b1, "not applicable: PARA_ALT_NUM = 0");
      wr(A_GPIO_OCHK_EN, 32'h0); wr(A_GPIO_OCHK_STS, 32'hFFFF_FFFF); wr(A_GPIO_SRAW, 32'h200); wr(A_GPIO_SEN, 32'h0);
    end else begin
      wr(A_GPIO_OUT, 32'h1); wr(A_GPIO_OE, 32'h1); wr(A_GPIO_OCHK_EN, 32'hFFFF_FFFF);
      stuck_val[0] = 1'b0; stuck_en[0] = 1'b1; cyc_n(60); stuck_en[0] = 1'b0;
      rd(A_GPIO_OCHK_STS, v);
      ck("C1", v === 32'h0, $sformatf("loopback check absent: gpio_ochk_sts 0x%08h", v));
      ck("C2", 1'b1, "not applicable"); ck("C3", 1'b1, "not applicable"); ck("C4", 1'b1, "not applicable");
      ck("C5", 1'b1, "not applicable"); ck("C6", 1'b1, "not applicable"); ck("C7", int_sys === 1'b0, "o_int_sys high");
    end
  end
endtask
