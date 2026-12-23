// ============================================================================
// Testcase t_pin_sweep_in  (TC-15)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-15, P1. Input side of every pin, one pin at a time while all other pins stay quiet or bounce: interrupt and event, edge counter, wake-up, debounce. Target defects: a pin without its logic, two pins crossed, one pin disturbing another, a counter or debounce bit stuck. |
// | Specification trace and setup | TEST-004, TEST-006, TEST-007, TEST-008, TEST-009, TEST-022, REQ-FUNC-006..009, REQ-FUNC-011..014, REQ-PARAM-004, OP-007. CFG-FULL, CFG-SAFE16 (pin masks), CFG-MCU32 (32 pins). |
// | Software / transaction sequence | For rising edge, high level, falling edge and low level: select the type on all pins, then for each pin activate, read raw and status, deactivate, clear. Counters: pin i gets i + 1 pulses, all pins in parallel. Wake-up: rising edge per pin, clear of all other pins, clear of the pin. Debounce len = 15: one pin changes for good while all others give a pulse of 8 AON cycles; then presc = 1023, len = 2 on all pins. |
// | Verification method | Pad model; expected value = the bit of the active pin under PARA_IRQ_PINS, PARA_CNT_PINS and PARA_DBNC_PINS; APB reads, o_int_pin, o_int_wake and o_evt_pin monitors. |
// | Check inventory | C1 gpio_irq_raw and gpio_irq_sts show exactly the active pin if it is in PARA_IRQ_PINS, else nothing (REQ-FUNC-006..009, REQ-PARAM-004). C2 o_int_pin shows the same pin only (REQ-FUNC-008). C3 one o_evt_pin pulse on the active pin and none on the others (REQ-FUNC-014; the pulse is required only for pins in PARA_IRQ_PINS). C4 raw is 0 after the pin is inactive and cleared (REQ-FUNC-009). C5 gpio_ecnt_i = i + 1 for pins in PARA_CNT_PINS, else 0 (REQ-FUNC-011, REQ-PARAM-004). C6 gpio_wake_sts shows exactly the woken pin and o_int_wake is 1 (REQ-FUNC-013). C7 clearing all other pins keeps the status; clearing the pin removes it and o_int_wake (REQ-FUNC-013). C8 with debounce only the stable pin is accepted, an 8-AON pulse on the others is not (REQ-FUNC-012); pins outside PARA_DBNC_PINS are not filtered (REQ-PARAM-004). C9 with presc = 1023, len = 2 nothing is accepted before 1024 AON cycles and every pin is accepted after 2 x 1024 AON cycles plus the path latency (REQ-FUNC-012, OP-007). |
// | Replay and evidence | python scripts/run_tb.py run --test t_pin_sweep_in --cfg CFG-MCU32 --branch synthesis --seed 1 |
// ============================================================================
task automatic t_pin_sweep_in;
  integer m, p, k, t, oth;
  reg [31:0] v, s, b, e;
  reg act;
  begin
    test_begin("t_pin_sweep_in");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C4");
    if (P_EVT_EN != 0) ck_decl("C3");
    if (P_CNT_EN != 0) ck_decl("C5");
    if (P_WAKE_EN != 0) begin ck_decl("C6"); ck_decl("C7"); end
    if (P_DBNC_EN != 0) begin ck_decl("C8"); ck_decl("C9"); end
    init_clear;
    wr(A_GPIO_OE, 32'h0);
    // ---- interrupt and event: rising, high, falling, low ----
    for (m = 0; m < 4; m = m + 1) begin
      act = (m < 2);
      for (k = 0; k < N; k = k + 1) pad_set(k, ~act);
      settle;
      wr(A_GPIO_IRQ_EN, 32'hFFFF_FFFF); wr(A_GPIO_DET_EN, 32'hFFFF_FFFF); wr(A_GPIO_EVT_EN, 32'hFFFF_FFFF);
      wr(A_GPIO_INT_BOTH, 32'h0);
      wr(A_GPIO_INT_POL, act ? 32'h0 : 32'hFFFF_FFFF);
      wr(A_GPIO_INT_LVL, (m % 2 == 1) ? 32'hFFFF_FFFF : 32'h0);
      cyc_n(4);
      wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
      for (p = 0; p < N; p = p + 1) begin
        b = 32'h1 << p; e = b & IRQ_M;
        cyc_n(3); evt_clear_counts;
        pad_set(p, act); settle;
        rd(A_GPIO_IRQ_RAW, v); rd(A_GPIO_IRQ_STS, s);
        ck("C1", v === e && s === e, $sformatf("type %0d pin %0d: raw 0x%08h sts 0x%08h, expected 0x%08h", m, p, v, s, e));
        ck("C2", int_pin32 === e && int_gpio === (e != 0), $sformatf("type %0d pin %0d: o_int_pin 0x%08h o_int_gpio %b", m, p, int_pin32, int_gpio));
        pad_set(p, ~act); settle;
        if (P_EVT_EN != 0) begin
          oth = 0;
          for (k = 0; k < N; k = k + 1) if (k != p) oth = oth + evt_cnt[k];
          ck("C3", oth == 0 && (evt_cnt[p] == 1 || (!IRQ_M[p] && evt_cnt[p] == 0)),
             $sformatf("type %0d pin %0d: %0d event pulses, %0d on other pins", m, p, evt_cnt[p], oth));
        end
        wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF); cyc_n(2);
        rd(A_GPIO_IRQ_RAW, v);
        ck("C4", v === 32'h0 && int_pin32 === 32'h0, $sformatf("type %0d pin %0d inactive and cleared: raw 0x%08h", m, p, v));
      end
    end
    for (k = 0; k < N; k = k + 1) pad_set(k, 1'b0);
    settle;
    wr(A_GPIO_INT_LVL, 32'h0); wr(A_GPIO_INT_POL, 32'h0); wr(A_GPIO_EVT_EN, 32'h0);
    // ---- edge counters: a different count on every pin ----
    if (P_CNT_EN != 0) begin
      wr(A_GPIO_CNT_FALL, 32'h0); wr(A_GPIO_CNT_BOTH, 32'h0);
      wr(A_GPIO_CNT_EN, 32'hFFFF_FFFF);
      for (p = 0; p < N; p = p + 1) wr(A_GPIO_ECNT_0 + 4 * p, 32'hFFFF_FFFF);
      for (k = 0; k < N; k = k + 1) begin
        for (p = k; p < N; p = p + 1) pad_set(p, 1'b1);
        #(4 * T_AON);
        for (p = k; p < N; p = p + 1) pad_set(p, 1'b0);
        #(4 * T_AON);
      end
      settle;
      for (p = 0; p < N; p = p + 1) begin
        rd(A_GPIO_ECNT_0 + 4 * p, v);
        ck("C5", v === (CNT_M[p] ? p + 1 : 0), $sformatf("pin %0d: count %0d after %0d pulses (counter present %b)", p, v, p + 1, CNT_M[p]));
      end
      wr(A_GPIO_CNT_EN, 32'h0);
    end
    // ---- wake-up ----
    if (P_WAKE_EN != 0) begin
      wr(A_GPIO_WAKE_FALL, 32'h0); wr(A_GPIO_WAKE_BOTH, 32'h0);
      wr(A_GPIO_WAKE_EN, 32'hFFFF_FFFF);
      settle; wr(A_GPIO_WAKE_CLR, 32'hFFFF_FFFF); cyc_n(60);
      for (p = 0; p < N; p = p + 1) begin
        b = 32'h1 << p;
        pad_set(p, 1'b1); settle;
        rd(A_GPIO_WAKE_STS, v);
        ck("C6", v === b && int_wake === 1'b1, $sformatf("wake on pin %0d: gpio_wake_sts 0x%08h o_int_wake %b", p, v, int_wake));
        wr(A_GPIO_WAKE_CLR, ~b); cyc_n(60);
        rd(A_GPIO_WAKE_STS, v);
        ck("C7", v === b && int_wake === 1'b1, $sformatf("pin %0d after a clear of the other pins: 0x%08h", p, v));
        wr(A_GPIO_WAKE_CLR, b); cyc_n(60);
        rd(A_GPIO_WAKE_STS, v);
        ck("C7", v === 32'h0 && int_wake === 1'b0, $sformatf("pin %0d after its clear: 0x%08h o_int_wake %b", p, v, int_wake));
        pad_set(p, 1'b0); settle;
      end
      wr(A_GPIO_WAKE_EN, 32'h0);
    end
    // ---- debounce ----
    if (P_DBNC_EN != 0) begin
      wr(A_GPIO_DBNC_CFG, {4'h0, 4'd15, 4'h0, 20'd0});
      wr(A_GPIO_DBNC_EN, 32'hFFFF_FFFF);
      #(30 * T_AON); settle;
      wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
      for (p = 0; p < N; p = p + 1) begin
        b = 32'h1 << p;
        for (k = 0; k < N; k = k + 1) pad_set(k, 1'b1);
        #(8 * T_AON);
        for (k = 0; k < N; k = k + 1) if (k != p) pad_set(k, 1'b0);
        #(22 * T_AON); settle;
        rd(A_GPIO_IRQ_RAW, v);
        e = (b | ~DBNC_M) & IRQ_M;
        ck("C8", v === e, $sformatf("pin %0d stable, others 8 AON: raw 0x%08h, expected 0x%08h", p, v, e));
        pad_set(p, 1'b0);
        #(22 * T_AON); settle;
        wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
      end
      wr(A_GPIO_DBNC_CFG, {4'h0, 4'd2, 4'h0, 20'd1023});
      #(20 * T_AON);
      for (k = 0; k < N; k = k + 1) pad_set(k, 1'b1);
      #(1023 * T_AON);
      rd(A_GPIO_IRQ_RAW, v);
      ck("C9", (v & DBNC_M) === 32'h0, $sformatf("presc 1023, len 2: accepted before 1024 AON cycles, raw 0x%08h", v));
      #(1038 * T_AON); settle;
      rd(A_GPIO_IRQ_RAW, v);
      ck("C9", v === IRQ_M, $sformatf("presc 1023, len 2: raw 0x%08h after 2 x 1024 AON cycles, expected 0x%08h", v, IRQ_M));
      wr(A_GPIO_DBNC_EN, 32'h0); wr(A_GPIO_DBNC_CFG, 32'h0);
    end
    wr(A_GPIO_IRQ_EN, 32'h0);
  end
endtask
