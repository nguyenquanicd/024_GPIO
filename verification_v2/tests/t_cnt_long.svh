// ============================================================================
// Testcase t_cnt_long  (TC-22)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-22, P2. A long count of real pad edges with no loaded value. Target defects: an edge lost or counted twice now and then, a carry that fails only while counting, crosstalk between running and stopped counters. |
// | Specification trace and setup | TEST-006, REQ-FUNC-011, REQ-CLK-001 (f(APB) = f(AON), both 100 MHz), REQ-PARAM-004. CFG-FULL, CFG-SAFE16, CFG-MCU32. More than 2^16 edges per pin on CFG-FULL in the synthesis branch, more than 2^12 in the other runs. |
// | Software / transaction sequence | Both edges counted. All pads toggle every 3 AON cycles (metastable branch 5); pin p stops after its own number of edges, base + 37 p. The counters are read while they run, at 2^8, 2^12 and 2^16, and at the end; then clear and 3 more edges. |
// | Verification method | The number of edges driven by the testbench is the reference. No deposit is used. |
// | Check inventory | C1 at every stop gpio_ecnt_i equals the number of edges driven on pin i (REQ-FUNC-011). C2 the values 2^n - 1, 2^n and 2^n + 1 are read around every reached power of two from 2^8 (REQ-FUNC-011). C3 a stopped pin keeps its count while the others run (REQ-FUNC-011). C4 pins outside PARA_CNT_PINS and a pin with gpio_cnt_en = 0 read 0 (REQ-PARAM-004). C5 after the long count a clear gives 0 and 3 more edges give 3 (w1c, REQ-FUNC-011). |
// | Replay and evidence | python scripts/run_tb.py run --test t_cnt_long --cfg CFG-FULL --branch synthesis --seed 1 |
// ============================================================================
task automatic t_cnt_long;
  integer e, p, base, last, off, hold;
  reg [31:0] v;
  integer n [0:31];
  reg stop;
  begin
    test_begin("t_cnt_long");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5");
    init_clear;
    wr(A_GPIO_OE, 32'h0); wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0);
    set_clocks(10.0, 10.0);
    apb_idle_min = 0; apb_idle_max = 0;
    base = 4200; hold = 3 + msync_extra;
`ifdef VLSIT_SYNTHESIS
    if (P_CFG_NAME == "CFG-FULL") base = 65700;
`endif
    off = (N > 4) ? 3 : N;                             // this pin has its counter switched off
    for (p = 0; p < 32; p = p + 1) n[p] = 0;
    for (p = 0; p < N; p = p + 1) pad_set(p, 1'b0);
    settle; settle;
    wr(A_GPIO_CNT_FALL, 32'h0); wr(A_GPIO_CNT_BOTH, 32'hFFFF_FFFF);
    wr(A_GPIO_CNT_EN, (off < N) ? ~(32'h1 << off) : 32'hFFFF_FFFF);
    last = base + 37 * (N - 1);
    if (vcd_scope == "top") $dumpoff;                  // the evidence file keeps the last edges only
    for (e = 1; e <= last; e = e + 1) begin
      if (e == last - 300 && vcd_scope == "top") $dumpon;
      for (p = 0; p < N; p = p + 1) if (e <= base + 37 * p) begin
        if (!fault_is("F22_long_edge_lost") || e != 40001 || p != 0) ext_val[p] = ~ext_val[p];
        n[p] = n[p] + 1;
      end
      stop = 1'b0;
      for (p = 8; p <= 16; p = p + 1) if (e >= (1 << p) - 1 && e <= (1 << p) + 1) stop = 1'b1;
      if (stop) begin
        settle; settle;
        rd(A_GPIO_ECNT_0, v);
        ck("C2", v === (CNT_M[0] ? e : 0), $sformatf("after %0d edges: count %0d", e, v));
      end else #(hold * T_AON);
      if (e == base + 20 || (e % 16384) == 5000 || e == last) begin
        settle; settle;
        for (p = 0; p < N; p = p + 1) begin
          rd(A_GPIO_ECNT_0 + 4 * p, v);
          if (p == off || !CNT_M[p]) ck("C4", v === 32'h0, $sformatf("pin %0d does not count: 0x%08h", p, v));
          else ck((e > base + 37 * p) ? "C3" : "C1", v === n[p], $sformatf("pin %0d after %0d edges: count %0d", p, n[p], v));
        end
      end
    end
    for (p = 0; p < N; p = p + 1) if (CNT_M[p] && p != off) begin
      wr(A_GPIO_ECNT_0 + 4 * p, 32'hFFFF_FFFF);
      rd(A_GPIO_ECNT_0 + 4 * p, v);
      ck("C5", v === 32'h0, $sformatf("pin %0d after the clear: %0d", p, v));
    end
    for (e = 0; e < 3; e = e + 1) begin ext_val = ~ext_val; settle; end
    for (p = 0; p < N; p = p + 1) if (CNT_M[p] && p != off) begin
      rd(A_GPIO_ECNT_0 + 4 * p, v);
      ck("C5", v === 32'd3, $sformatf("pin %0d: 3 edges after the clear, count %0d", p, v));
    end
    apb_idle_min = 0; apb_idle_max = 2;
  end
endtask
