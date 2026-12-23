// ============================================================================
// Testcase t_glitch_debounce_wake  (TC-05)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-05, P1. AON input path end to end: two-sample glitch filter, programmable debounce feeding the pin interrupt and event, and wake-up with the APB clock stopped followed by the clear handshake. Target defects: glitch passed, debounce accepting a bouncing level or accepting it twice, wake needing the APB clock, wake status not clearing or clearing without a write. |
// | Specification trace and setup | TEST-003 (glitch), TEST-007, TEST-008, REQ-FUNC-005, REQ-FUNC-012, REQ-FUNC-013, REQ-CLK-003, OP-007, OP-008, WF-007, WF-008, 11.2.8, 11.2.9. CFG-FULL, CFG-SAFE16 (debounce and wake parts skipped when the option is absent). |
// | Software / transaction sequence | Pin 0 rising trigger: 5 glitches shorter than one AON period at random phases, then a 4-AON pulse; debounce presc = 1, len = 4 (8 AON cycles): a burst of 10 toggles every 3 AON cycles ending high, then a 5-AON low pulse; wake: M501..M503, stop i_clk_apb, rising edge, restart, M506 read and clear, then falling-edge mode with the non-selected edge first. |
// | Verification method | Pad model stimulus; APB reads of gpio_irq_raw, gpio_wake_sts; o_evt_pin counter; o_int_wake monitored while i_clk_apb is held low. |
// | Check inventory | C1 a pulse shorter than one AON period never sets raw (REQ-FUNC-005). C2 a 4-AON pulse sets raw (REQ-FUNC-005). C3 a bouncing burst followed by a stable level gives exactly one accepted change (REQ-FUNC-012, TEST-007). C4 the change is accepted no earlier than (len - 1) x (presc + 1) AON cycles after the last bounce (OP-007, tick phase allowed). C5 a level shorter than len ticks is never accepted (REQ-FUNC-012). C6 o_int_wake rises while i_clk_apb is stopped, within (SYNC + 4) AON cycles plus the metastability allowance (REQ-FUNC-013, OP-008). C7 gpio_wake_sts shows the pin after the clock restarts and o_int_wake stays high until cleared (REQ-FUNC-013). C8 gpio_wake_clr clears gpio_wake_sts and o_int_wake within 40 APB cycles (11.2.9 M502/M506). C9 falling-edge wake mode: the rising edge does not wake, the falling edge does (REQ-FUNC-013). |
// | Replay and evidence | python scripts/run_tb.py run --test t_glitch_debounce_wake --cfg CFG-FULL --branch metastable --seed 3 --vcd |
// ============================================================================
task automatic t_glitch_debounce_wake;
  integer k, t;
  reg [31:0] v;
  real t_last, t_ip;
  begin
    test_begin("t_glitch_debounce_wake");
    ck_decl("C1"); ck_decl("C2");
    if (P_DBNC_EN != 0 && DBNC_M[0]) begin ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); end
    if (P_WAKE_EN != 0) begin ck_decl("C6"); ck_decl("C7"); ck_decl("C8"); ck_decl("C9"); end
    init_clear;
    pad_set(0, 1'b0); settle;
    wr(A_GPIO_INT_LVL, 32'h0); wr(A_GPIO_INT_POL, 32'h0); wr(A_GPIO_INT_BOTH, 32'h0);
    wr(A_GPIO_DET_EN, 32'h1); wr(A_GPIO_IRQ_EN, 32'h1); wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    // ---- glitch filter ----
    for (k = 0; k < 5; k = k + 1) begin
      #(T_AON * rnd(0, 99) / 100.0);
      pad_pulse(0, 1'b1, 0.7 * T_AON);
      settle;
      rd(A_GPIO_IRQ_RAW, v);
      ck("C1", v[0] === 1'b0, $sformatf("glitch %0d of 0.7 AON period set gpio_irq_raw", k));
    end
    pad_pulse(0, 1'b1, 4.0 * T_AON);
    settle;
    rd(A_GPIO_IRQ_RAW, v);
    ck("C2", v[0] === 1'b1, "4-AON pulse did not set gpio_irq_raw");
    wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    // ---- debounce ----
    if (P_DBNC_EN != 0 && DBNC_M[0]) begin
      wr(A_GPIO_DBNC_CFG, {4'h0, 4'd4, 4'h0, 20'd1});
      wr(A_GPIO_DBNC_EN, 32'h1);
      wr(A_GPIO_INT_BOTH, 32'h1);
      wr(A_GPIO_EVT_EN, 32'h1);
      #(20 * T_AON);
      wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
      evt_clear_counts;
      for (k = 0; k < 10; k = k + 1) begin pad_set(0, (k % 2 == 0)); #(3 * T_AON); end
      pad_set(0, 1'b1);
      t_last = $realtime;
      t = 0;
      while (int_pin[0] !== 1'b1 && t < 400) begin @(posedge clk_apb); t = t + 1; end
      t_ip = $realtime;
      #(30 * T_AON);
      ck("C3", int_pin[0] === 1'b1 && (P_EVT_EN == 0 || evt_cnt[0] == 1),
         $sformatf("bouncing burst: o_int_pin %b, %0d event pulses, expected one accepted change", int_pin[0], evt_cnt[0]));
      ck("C4", (t_ip - t_last) >= 3.0 * 2.0 * T_AON,
         $sformatf("debounced change accepted %0.1f ns after the last bounce, OP-007 needs >= %0.1f", t_ip - t_last, 6.0 * T_AON));
      wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
      evt_clear_counts;
      pad_pulse(0, 1'b0, 5.0 * T_AON);
      #(30 * T_AON); @(posedge clk_apb);
      rd(A_GPIO_IRQ_RAW, v);
      ck("C5", v[0] === 1'b0 && (P_EVT_EN == 0 || evt_cnt[0] == 0),
         $sformatf("5-AON low pulse accepted by a 4 x 2 AON debounce (raw %b)", v[0]));
      wr(A_GPIO_DBNC_EN, 32'h0); wr(A_GPIO_INT_BOTH, 32'h0); wr(A_GPIO_EVT_EN, 32'h0);
    end
    // ---- wake-up ----
    if (P_WAKE_EN != 0) begin
      pad_set(0, 1'b0); settle;
      wr(A_GPIO_WAKE_FALL, 32'h0); wr(A_GPIO_WAKE_BOTH, 32'h0);
      wr(A_GPIO_WAKE_CLR, 32'hFFFF_FFFF);
      cyc_n(20);
      wr(A_GPIO_WAKE_EN, 32'h1);
      cyc_n(4);
      @(negedge clk_apb); apb_run = 1'b0;
      #(5 * T_AON);
      pad_set(0, 1'b1);
      t_last = $realtime;
      t = 0;
      while (int_wake !== 1'b1 && t < 400) begin #(T_AON / 10.0); t = t + 1; end
      ck("C6", int_wake === 1'b1 && clk_apb === 1'b0 && ($realtime - t_last) <= (SYNC + 4 + msync_extra) * T_AON,
         $sformatf("o_int_wake %b after %0.1f ns with i_clk_apb stopped (limit %0.1f)", int_wake, $realtime - t_last, (SYNC + 4 + msync_extra) * T_AON));
      #(10 * T_AON);
      apb_run = 1'b1;
      cyc_n(10);
      rd(A_GPIO_WAKE_STS, v);
      ck("C7", v[0] === 1'b1 && int_wake === 1'b1, $sformatf("after restart: gpio_wake_sts 0x%08h o_int_wake %b", v, int_wake));
      wr(A_GPIO_WAKE_CLR, 32'h1);
      t = 0; v = 1;
      while (v[0] !== 1'b0 && t < 40) begin rd(A_GPIO_WAKE_STS, v); t = t + 3; end
      ck("C8", v[0] === 1'b0 && int_wake === 1'b0, $sformatf("after gpio_wake_clr: gpio_wake_sts 0x%08h o_int_wake %b", v, int_wake));
      // falling-edge mode
      wr(A_GPIO_WAKE_EN, 32'h0);
      wr(A_GPIO_WAKE_FALL, 32'h1);
      wr(A_GPIO_WAKE_EN, 32'h1);
      pad_set(0, 1'b0); settle;
      cyc_n(4);
      rd(A_GPIO_WAKE_STS, v);
      ck("C9", v[0] === 1'b1, $sformatf("falling-edge wake mode: falling edge gave gpio_wake_sts 0x%08h", v));
      wr(A_GPIO_WAKE_CLR, 32'h1); cyc_n(30);
      pad_set(0, 1'b1); settle; cyc_n(4);
      rd(A_GPIO_WAKE_STS, v);
      ck("C9", v[0] === 1'b0 && int_wake === 1'b0, $sformatf("falling-edge wake mode: rising edge gave gpio_wake_sts 0x%08h", v));
      wr(A_GPIO_WAKE_EN, 32'h0); wr(A_GPIO_WAKE_FALL, 32'h0);
    end
  end
endtask
