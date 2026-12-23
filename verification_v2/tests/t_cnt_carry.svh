// ============================================================================
// Testcase t_cnt_carry  (TC-17)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-17, P1. Carry into every bit of every event counter, wrap and partial clear, with a different start value on each pin. Target defects: a broken carry between bits or bytes, a stuck counter or read-data bit, two counters crossed, an increment without an edge. |
// | Specification trace and setup | TEST-006, REQ-FUNC-011, REQ-PARAM-004, DEC-021. CFG-FULL, CFG-SAFE16 (4 counters), CFG-MCU32, CFG-ALL32 (32 counters). |
// | Software / transaction sequence | Rising edge counted on all pins. For k = 0..31 load counter p with 2^n - 1, n = (k + p) mod 32, by a deposit (tb_deposit.svh), give one pulse on all pins, read all counters; the same with all ones except bit n. Load 0xFFFFFFFF, one pulse, read. Load 0xFFFFFFFF with counting off, read, one pulse, read, clear one bit per pin, read, clear all, read. |
// | Verification method | Expected value from the counting rule: start value + 1 modulo 2^32 for a pin in PARA_CNT_PINS, 0 for the others; APB reads. |
// | Check inventory | C1 2^n - 1 plus one edge reads 2^n on every pin and for every n (REQ-FUNC-011). C2 0xFFFFFFFF plus one edge reads 0 (REQ-FUNC-011). C3 with gpio_cnt_en = 0 an edge does not count (REQ-FUNC-011). C4 a write of one 1 bit clears this bit only, a write of 0xFFFFFFFF clears the counter (gpio_ecnt access type w1c). C5 the loaded start value is read back, pins without a counter read 0 (REQ-PARAM-004). C6 all ones except bit n plus one edge: the carry stops at bit n, the higher bits stay 1 (REQ-FUNC-011). |
// | Replay and evidence | python scripts/run_tb.py run --test t_cnt_carry --cfg CFG-ALL32 --branch synthesis --seed 1 |
// ============================================================================
task automatic t_cnt_carry;
  integer k, p, n;
  reg [31:0]   v;
  reg [1023:0] pre;
  begin
    test_begin("t_cnt_carry");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6");
    init_clear;
    apb_idle_min = 0; apb_idle_max = 0;
    for (p = 0; p < N; p = p + 1) pad_set(p, 1'b0);
    settle;
    wr(A_GPIO_CNT_FALL, 32'h0); wr(A_GPIO_CNT_BOTH, 32'h0); wr(A_GPIO_CNT_EN, 32'hFFFF_FFFF);
    for (k = 0; k < 32; k = k + 1) begin
      pre = 0;
      for (p = 0; p < N; p = p + 1) if (CNT_M[p]) pre[32*p +: 32] = (32'h1 << ((k + p) % 32)) - 32'h1;
      dep(8'd1, pre);
      if (!fault_is("F17_cnt_edge_lost") || k != 31) for (p = 0; p < N; p = p + 1) pad_set(p, 1'b1);
      settle;
      for (p = 0; p < N; p = p + 1) pad_set(p, 1'b0);
      settle;
      for (p = 0; p < N; p = p + 1) begin
        n = (k + p) % 32;
        rd(A_GPIO_ECNT_0 + 4 * p, v);
        ck("C1", v === (CNT_M[p] ? 32'h1 << n : 32'h0), $sformatf("pin %0d: 2^%0d - 1 plus one edge = 0x%08h (counter present %b)", p, n, v, CNT_M[p]));
      end
    end
    // one 0 at bit n: the carry must stop there although all higher bits are 1
    for (k = 0; k < 32; k = k + 1) begin
      pre = 0;
      for (p = 0; p < N; p = p + 1) if (CNT_M[p]) pre[32*p +: 32] = ~(32'h1 << ((k + p) % 32));
      dep(8'd1, pre);
      for (p = 0; p < N; p = p + 1) pad_set(p, 1'b1);
      settle;
      for (p = 0; p < N; p = p + 1) pad_set(p, 1'b0);
      settle;
      for (p = 0; p < N; p = p + 1) begin
        n = (k + p) % 32;
        rd(A_GPIO_ECNT_0 + 4 * p, v);
        ck("C6", v === (CNT_M[p] ? 32'hFFFF_FFFF << n : 32'h0), $sformatf("pin %0d: all ones except bit %0d plus one edge = 0x%08h", p, n, v));
      end
    end
    pre = 0;
    for (p = 0; p < N; p = p + 1) if (CNT_M[p]) pre[32*p +: 32] = 32'hFFFF_FFFF;
    dep(8'd1, pre);
    for (p = 0; p < N; p = p + 1) pad_set(p, 1'b1);
    settle;
    for (p = 0; p < N; p = p + 1) begin
      rd(A_GPIO_ECNT_0 + 4 * p, v);
      ck("C2", v === 32'h0, $sformatf("pin %0d: 0xFFFFFFFF plus one edge = 0x%08h", p, v));
    end
    for (p = 0; p < N; p = p + 1) pad_set(p, 1'b0);
    settle;
    wr(A_GPIO_CNT_EN, 32'h0);
    dep(8'd1, pre);
    for (p = 0; p < N; p = p + 1) begin
      rd(A_GPIO_ECNT_0 + 4 * p, v);
      ck("C5", v === pre[32*p +: 32], $sformatf("pin %0d: loaded value reads 0x%08h", p, v));
      pad_set(p, 1'b1);
    end
    settle;
    for (p = 0; p < N; p = p + 1) begin
      rd(A_GPIO_ECNT_0 + 4 * p, v);
      ck("C3", v === pre[32*p +: 32], $sformatf("pin %0d: gpio_cnt_en = 0, count changed to 0x%08h", p, v));
      wr(A_GPIO_ECNT_0 + 4 * p, 32'h1 << p);
      rd(A_GPIO_ECNT_0 + 4 * p, v);
      ck("C4", v === (pre[32*p +: 32] & ~(32'h1 << p)), $sformatf("pin %0d: clear of bit %0d gives 0x%08h", p, p, v));
      wr(A_GPIO_ECNT_0 + 4 * p, 32'hFFFF_FFFF);
      rd(A_GPIO_ECNT_0 + 4 * p, v);
      ck("C4", v === 32'h0, $sformatf("pin %0d: clear of all bits gives 0x%08h", p, v));
      pad_set(p, 1'b0);
    end
    apb_idle_min = 0; apb_idle_max = 2;
  end
endtask
