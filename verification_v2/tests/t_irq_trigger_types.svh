// ============================================================================
// Testcase t_irq_trigger_types  (TC-03)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-03, P1. The five trigger types interacting with detect enable, interrupt mask, injection, the level re-set rule, the event output and the pin-event latency through both clock domains. Target defects: wrong edge decode, level not re-set after a clear, clear of one pin undone by another pin's event, event output tied to the mask, latency outside PERF-001. |
// | Specification trace and setup | TEST-004, TEST-009, REQ-FUNC-006..009, REQ-FUNC-014, PERF-001, OP-004, OP-005, OP-009, WF-004, WF-005, WF-010, WF-021, 11.2.3, 11.2.14, DEC-007. All configurations (event checks only when PARA_EVT_EN = 1). Pins are inputs driven by the pad model; trigger type k on pin k mod PARA_PIN_NUM. |
// | Software / transaction sequence | Q01 trigger type, Q02 detect enable, Q03 clear raw, Q04 unmask (+ M1002 gpio_evt_en); pad edge or level; Q05 read raw/status; Q07 clear; opposite edge; then detect disabled with injection (Q08); then interrupt masked; then two pins cleared in one write while one has an active level. |
// | Verification method | Pad model, o_int_pin/o_evt_pin monitors with cycle stamps, APB reads, INV-001/INV-002 assertions. Expected values from the trigger table of the gpio_int_* fields and REQ-FUNC-006..009. |
// | Check inventory | C1 pad change to o_int_pin rise within the PERF-001 window [lat_lo, lat_hi] (4 AON + 4 APB + 1 with synchronizer phase and the metastability allowance), deadline lat_hi. C2 gpio_irq_raw/gpio_irq_sts bit set by the selected event (REQ-FUNC-007/008). C3 o_int_pin and o_int_gpio follow raw AND en, fall after the clear (REQ-FUNC-008, Q07). C4 one o_evt_pin pulse per event and o_int_pin rises exactly 1 APB cycle after it (OP-005, OP-009, WF-010). C5 the non-selected edge sets nothing (REQ-FUNC-006). C6 a level trigger re-sets raw while the level is active, and stays clear after the level is removed (REQ-FUNC-009, WF-005). C7 detect enable 0 blocks pin events, injection 0->1 still sets raw (REQ-FUNC-007). C8 mask 0: raw set, status and o_int_pin 0, event output still pulses (REQ-FUNC-008, REQ-FUNC-014). C9 clear of two pins while one has an active level keeps only that one (DEC-007, WF-021; needs 2 pins). C10 for each trigger type and each setting of gpio_det_en and gpio_irq_en: raw = event AND detect, status and outputs = raw AND enable, one event pulse always (REQ-FUNC-006..008, REQ-FUNC-014, COV-001). |
// | Replay and evidence | python scripts/run_tb.py run --test t_irq_trigger_types --cfg CFG-FULL --branch metastable --seed 2 --vcd |
// ============================================================================
task automatic t_irq_trigger_types;
  integer k, p, q;
  reg act, ok;
  real t0, dt;
  reg [31:0] v, bit_p;
  begin
    test_begin("t_irq_trigger_types");
    if (P_EVT_EN != 0) spec_require(15);
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7"); ck_decl("C8");
    if (P_EVT_EN != 0) ck_decl("C4");
    if (N >= 2) ck_decl("C9");
    ck_decl("C10");
    for (k = 0; k < N; k = k + 1) pad_set(k, 1'b0);
    settle;
    init_clear;
    for (k = 0; k < 5; k = k + 1) begin
      p = k % N;
      bit_p = 32'h1 << p;
      // inactive starting level: rise 0, fall 1, both 0, high 0, low 1
      act = (k == 1 || k == 4) ? 1'b0 : 1'b1;
      pad_set(p, ~act);
      settle;
      wr(A_GPIO_IRQ_EN, 32'h0);
      wr(A_GPIO_INT_LVL,  (k >= 3) ? bit_p : 32'h0);
      wr(A_GPIO_INT_POL,  (k == 1 || k == 4) ? bit_p : 32'h0);
      wr(A_GPIO_INT_BOTH, (k == 2) ? bit_p : 32'h0);
      wr(A_GPIO_DET_EN, bit_p);
      wr(A_GPIO_EVT_EN, bit_p);
      wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
      wr(A_GPIO_IRQ_EN, bit_p);
      evt_clear_counts;
      // selected edge / active level
      t0 = $realtime;
      pad_set(p, act);
      wait_ip(p, 400, ok);
      dt = $realtime - t0;
      ck("C1", ok && dt >= lat_lo(0) && dt <= lat_hi(0),
         $sformatf("type %0d pin %0d: pad to o_int_pin %0.1f ns, window [%0.1f, %0.1f] (PERF-001)", k, p, dt, lat_lo(0), lat_hi(0)));
      cyc_n(2);
      rd(A_GPIO_IRQ_RAW, v); ck("C2", v === bit_p, $sformatf("type %0d: gpio_irq_raw = 0x%08h, expected 0x%08h", k, v, bit_p));
      rd(A_GPIO_IRQ_STS, v); ck("C2", v === bit_p, $sformatf("type %0d: gpio_irq_sts = 0x%08h", k, v));
      ck("C3", int_pin[p] === 1'b1 && int_gpio === 1'b1, "o_int_pin/o_int_gpio not high with raw AND en");
      if (P_EVT_EN != 0)
        ck("C4", evt_cnt[p] == 1 && ip_rise_cyc[p] == evt_rise_cyc[p] + 1,
           $sformatf("type %0d: %0d event pulses, evt cycle %0d, o_int_pin cycle %0d", k, evt_cnt[p], evt_rise_cyc[p], ip_rise_cyc[p]));
      if (k < 3) begin
        // edge: clear, then the opposite edge
        wr(A_GPIO_IRQ_RAW, bit_p);
        cyc_n(2);
        ck("C3", int_pin[p] === 1'b0 && int_gpio === 1'b0, "o_int_pin/o_int_gpio still high 2 cycles after the clear");
        evt_clear_counts;
        pad_set(p, ~act);
        settle;
        rd(A_GPIO_IRQ_RAW, v);
        if (k == 2) begin
          ck("C2", v === bit_p, $sformatf("both edges: second edge did not set raw (0x%08h)", v));
          if (P_EVT_EN != 0) ck("C4", evt_cnt[p] == 1, $sformatf("both edges: %0d pulses for one edge", evt_cnt[p]));
        end else begin
          ck("C5", v === 32'h0, $sformatf("type %0d: non-selected edge set raw (0x%08h)", k, v));
          if (P_EVT_EN != 0) ck("C5", evt_cnt[p] == 0, "non-selected edge produced an event pulse");
        end
      end else begin
        // level: the clear is overridden while the level is active (WF-005)
        wr(A_GPIO_IRQ_RAW, bit_p);
        cyc_n(2);
        rd(A_GPIO_IRQ_RAW, v);
        ck("C6", v === bit_p && int_pin[p] === 1'b1, $sformatf("level type %0d: raw 0x%08h after a clear with the level active", k, v));
        if (P_EVT_EN != 0) ck("C4", evt_cnt[p] == 1, $sformatf("level: %0d event pulses for one activation (11.2.14)", evt_cnt[p]));
        pad_set(p, ~act);
        settle;
        wr(A_GPIO_IRQ_RAW, bit_p);
        cyc_n(4);
        rd(A_GPIO_IRQ_RAW, v);
        ck("C6", v === 32'h0 && int_pin[p] === 1'b0, $sformatf("level removed: raw 0x%08h after the clear", v));
      end
    end
    // ---- detect enable 0 and injection (REQ-FUNC-007), mask 0 (REQ-FUNC-008) ----
    p = 0; bit_p = 32'h1;
    wr(A_GPIO_INT_LVL, 32'h0); wr(A_GPIO_INT_POL, 32'h0); wr(A_GPIO_INT_BOTH, 32'h1);
    pad_set(0, 1'b0); settle;
    wr(A_GPIO_DET_EN, 32'h0); wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF); wr(A_GPIO_IRQ_EN, 32'h1);
    wr(A_GPIO_EVT_EN, 32'h1);
    evt_clear_counts;
    pad_set(0, 1'b1); settle;
    rd(A_GPIO_IRQ_RAW, v);
    ck("C7", v === 32'h0 && int_pin[0] === 1'b0, $sformatf("det_en = 0: pin event set raw 0x%08h", v));
    if (P_EVT_EN != 0) ck("C8", evt_cnt[0] == 1, $sformatf("det_en = 0: %0d event pulses, REQ-FUNC-014 says 1", evt_cnt[0]));
    wr(A_GPIO_IRQ_INJ, 32'h0); wr(A_GPIO_IRQ_INJ, 32'h1); cyc_n(3);
    rd(A_GPIO_IRQ_RAW, v);
    ck("C7", v === 32'h1 && int_pin[0] === 1'b1, $sformatf("injection with det_en = 0: raw 0x%08h", v));
    wr(A_GPIO_IRQ_RAW, 32'h1); cyc_n(3);
    rd(A_GPIO_IRQ_RAW, v);
    ck("C7", v === 32'h0, "injection bit held at 1 set raw again (needs a 0 to 1 change)");
    wr(A_GPIO_IRQ_INJ, 32'h0);
    wr(A_GPIO_DET_EN, 32'h1); wr(A_GPIO_IRQ_EN, 32'h0);
    evt_clear_counts;
    pad_set(0, 1'b0); settle;
    rd(A_GPIO_IRQ_RAW, v); ck("C8", v === 32'h1, $sformatf("masked pin: raw 0x%08h", v));
    rd(A_GPIO_IRQ_STS, v); ck("C8", v === 32'h0 && int_pin[0] === 1'b0 && int_gpio === 1'b0, "masked pin: status or output set");
    if (P_EVT_EN != 0) ck("C8", evt_cnt[0] == 1, "masked pin: event output did not pulse (REQ-FUNC-014)");
    wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    // ---- C9: per-pin raw fields (DEC-007) ----
    if (N >= 2) begin
      pad_set(0, 1'b0); pad_set(1, 1'b0); settle;
      wr(A_GPIO_INT_LVL, 32'h1); wr(A_GPIO_INT_POL, 32'h0); wr(A_GPIO_INT_BOTH, 32'h2);
      wr(A_GPIO_DET_EN, 32'h3); wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
      pad_set(1, 1'b1); settle;            // edge on pin 1 sets raw[1]
      pad_set(0, 1'b1); settle;            // level high on pin 0 sets raw[0] every cycle
      wr(A_GPIO_IRQ_RAW, 32'h3);
      cyc_n(2);
      rd(A_GPIO_IRQ_RAW, v);
      ck("C9", v[1:0] === 2'b01, $sformatf("clear of pins 0 and 1 with pin 0 level active: raw[1:0] = %b, expected 01", v[1:0]));
      pad_set(0, 1'b0); settle; wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    end
    // ---- C10: every trigger type with every detect and interrupt enable setting (COV-001) ----
    for (k = 0; k < 20; k = k + 1) begin
      q = k / 4; p = q % N; bit_p = 32'h1 << p;
      act = (q == 1 || q == 4) ? 1'b0 : 1'b1;
      wr(A_GPIO_IRQ_EN, 32'h0); wr(A_GPIO_DET_EN, 32'h0); wr(A_GPIO_EVT_EN, 32'h0);
      pad_set(p, ~act); settle;
      wr(A_GPIO_INT_LVL,  (q >= 3) ? bit_p : 32'h0);
      wr(A_GPIO_INT_POL,  (q == 1 || q == 4) ? bit_p : 32'h0);
      wr(A_GPIO_INT_BOTH, (q == 2) ? bit_p : 32'h0);
      wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
      wr(A_GPIO_DET_EN, (k / 2) % 2 ? bit_p : 32'h0);
      wr(A_GPIO_IRQ_EN, k % 2 ? bit_p : 32'h0);
      wr(A_GPIO_EVT_EN, bit_p);
      cyc_n(10); evt_clear_counts;
      pad_set(p, act); settle; cyc_n(2);
      rd(A_GPIO_IRQ_RAW, v);
      ck("C10", v === ((k / 2) % 2 ? bit_p : 32'h0), $sformatf("type %0d det %0d en %0d: raw 0x%08h", q, (k / 2) % 2, k % 2, v));
      rd(A_GPIO_IRQ_STS, v);
      ck("C10", v === (k % 4 == 3 ? bit_p : 32'h0) && int_pin32 === v && int_gpio === (k % 4 == 3),
         $sformatf("type %0d det %0d en %0d: sts 0x%08h o_int_pin 0x%08h", q, (k / 2) % 2, k % 2, v, int_pin32));
      if (P_EVT_EN != 0) ck("C10", evt_cnt[p] == 1, $sformatf("type %0d det %0d en %0d: %0d event pulses", q, (k / 2) % 2, k % 2, evt_cnt[p]));
    end
  end
endtask
