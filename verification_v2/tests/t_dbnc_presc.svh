// ============================================================================
// Testcase t_dbnc_presc  (TC-19)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-19, P2. Long debounce ticks: every upper bit of the tick prescaler and its maximum. Target defects: a prescale bit lost on the way to the counter, a broken borrow, a tick decoded from fewer bits, a period off by one cycle, a level accepted between two ticks. |
// | Specification trace and setup | REQ-FUNC-012, OP-007, FEAT-009 (tick up to 10.49 ms at 100 MHz), REQ-FUNC-013, 11.2 limitation: gpio_dbnc_cfg changes only while gpio_dbnc_en = 0. CFG-FULL, CFG-SAFE16 (3 synchronizer stages). The counter runs all periods; no deposit. The full range (21 ms) runs once, on CFG-FULL in the synthesis branch; the other runs stop at 2^15. |
// | Software / transaction sequence | Pin 0 with debounce length 1 and wake on both edges. A tick accepts the level and loads the next period. After each acceptance: read and clear the wake status, debounce off, write the next prescale value, debounce on, change the pad, stop the APB clock, wait for o_int_wake. Values 2^10 to 2^19, then 0xFFFFF; then length 2; then a pulse between two ticks. |
// | Verification method | Distance of two acceptances = distance of two ticks, measured at o_int_wake in AON cycles: length x (presc + 1), no tolerance. The delay from the tick to o_int_wake is the same for both and cancels. |
// | Check inventory | C1 period = 2^n + 1 for n = 10 to 19, or 10 to 15 (REQ-FUNC-012). C2 period = 2^20 for presc = 0xFFFFF, full range only (FEAT-009, REQ-FUNC-012). C3 at half of the period the new level is not accepted (REQ-FUNC-012). C4 length 2 takes two periods (OP-007). C5 a pulse that starts and ends between two ticks is not accepted (REQ-FUNC-012). C6 after the restart of the APB clock gpio_wake_sts shows pin 0 and the clear works (REQ-FUNC-013). |
// | Replay and evidence | python scripts/run_tb.py run --test t_dbnc_presc --cfg CFG-FULL --branch synthesis --seed 1 |
// ============================================================================
// change the pad and wait for the acceptance cyc AON cycles after the previous one (t0)
task automatic dbnc_accept(input integer cyc_exp, input real t0, output real t1, output ok_half);
  integer t;
  begin
    pad_set(0, ~pad_in[0]);
    @(negedge clk_apb); apb_run = 1'b0;
    if (vcd_scope == "top") $dumpoff;             // the idle time would fill the evidence file
    #(t0 + 0.5 * cyc_exp * T_AON - $realtime);
    ok_half = (int_wake === 1'b0);
    #(t0 + (cyc_exp - 20.0) * T_AON - $realtime);
    if (vcd_scope == "top") $dumpon;
    t = 0;
    while (int_wake !== 1'b1 && t < 200) begin #(T_AON); t = t + 1; end
    t1 = (int_wake === 1'b1) ? wake_rise_t : 0.0;
    apb_run = 1'b1; cyc_n(4);
  end
endtask
// status read and clear, then the next setting with the debounce switched off
task automatic dbnc_next(input [19:0] presc, input [3:0] len);
  reg [31:0] v; integer t;
  begin
    cyc_n(10);
    rd(A_GPIO_WAKE_STS, v);
    ck("C6", v[0] === 1'b1, $sformatf("after an acceptance: gpio_wake_sts 0x%08h", v));
    wr(A_GPIO_WAKE_CLR, 32'h1);
    t = 0;
    while (v[0] !== 1'b0 && t < 40) begin rd(A_GPIO_WAKE_STS, v); t = t + 1; end
    ck("C6", v[0] === 1'b0 && int_wake === 1'b0, $sformatf("after the clear: gpio_wake_sts 0x%08h o_int_wake %b", v, int_wake));
    wr(A_GPIO_DBNC_EN, 32'h0); #(8 * T_AON);
    wr(A_GPIO_DBNC_CFG, {4'h0, len, 4'h0, presc}); #(8 * T_AON);
    wr(A_GPIO_DBNC_EN, 32'h1); #(8 * T_AON); @(posedge clk_apb);
  end
endtask

task automatic t_dbnc_presc;
  integer n;
  real    t0, t1;
  reg     half, full;
  reg [31:0] v, pr, nx;
  begin
    test_begin("t_dbnc_presc");
    full = 1'b0;
`ifdef VLSIT_SYNTHESIS
    full = (SYNC == 2);                            // 21 ms of simulated time: one run is enough
`endif
    if (full) ck_decl("C2");
    ck_decl("C1"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6");
    init_clear;
    pad_set(0, 1'b0); settle;
    wr(A_GPIO_WAKE_FALL, 32'h0); wr(A_GPIO_WAKE_BOTH, 32'h1); wr(A_GPIO_WAKE_CLR, 32'hFFFF_FFFF); cyc_n(100);
    wr(A_GPIO_WAKE_EN, 32'h1); #(8 * T_AON);
    // reference: a first acceptance, which also loads the first measured period
    wr(A_GPIO_DBNC_CFG, {4'h0, 4'd1, 4'h0, 20'h00400}); #(8 * T_AON);
    wr(A_GPIO_DBNC_EN, 32'h1); #(8 * T_AON); @(posedge clk_apb);
    pad_set(0, 1'b1);
    n = 0;
    while (int_wake !== 1'b1 && n < 1200) begin #(T_AON); n = n + 1; end
    t0 = wake_rise_t;
    // the period loaded at t0 is pr; the setting written now is loaded at the next acceptance
    pr = 32'h400;
    for (n = 10; n <= (full ? 20 : 15); n = n + 1) begin
      nx = (n < (full ? 19 : 15)) ? (32'h2 << n) : (n == 19) ? 32'hF_FFFF : 32'd1499;
      dbnc_next((fault_is("F19_presc_bit19_lost") && n == 18) ? 20'h0 : nx[19:0], 4'd1);
      dbnc_accept(pr + 1, t0, t1, half);
      ck((n == 20) ? "C2" : "C1", (t1 - t0) > (pr + 0.99) * T_AON && (t1 - t0) < (pr + 1.01) * T_AON,
         $sformatf("presc 0x%05h: tick period %0.2f AON cycles, expected %0d", pr, (t1 - t0) / T_AON, pr + 1));
      ck("C3", half, $sformatf("presc 0x%05h: new level accepted in the first half of the period", pr));
      t0 = (t1 > 0.0) ? t1 : $realtime;
      pr = nx;
    end
    dbnc_next(20'd1499, 4'd2);
    dbnc_accept(2 * 1500, t0, t1, half);
    ck("C4", (t1 - t0) > 2999.99 * T_AON && (t1 - t0) < 3000.01 * T_AON,
       $sformatf("length 2, presc 1499: accepted after %0.2f AON cycles, expected 3000", (t1 - t0) / T_AON));
    ck("C3", half, "length 2: new level accepted at the first tick or before");
    dbnc_next(20'd1499, 4'd1);
    pad_set(0, ~pad_in[0]); #(1000 * T_AON); pad_set(0, ~pad_in[0]);
    #(3000 * T_AON); @(posedge clk_apb);
    rd(A_GPIO_WAKE_STS, v);
    ck("C5", v[0] === 1'b0 && int_wake === 1'b0, $sformatf("pulse of 1000 AON cycles between two ticks: gpio_wake_sts 0x%08h", v));
    wr(A_GPIO_WAKE_EN, 32'h0); wr(A_GPIO_WAKE_BOTH, 32'h0); wr(A_GPIO_DBNC_EN, 32'h0);
  end
endtask
