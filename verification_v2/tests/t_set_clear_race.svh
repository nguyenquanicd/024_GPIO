// ============================================================================
// Testcase t_set_clear_race  (TC-21)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-21, P1. A software clear swept in 1-cycle steps over a hardware event of the same status bit. Target defects: an event lost when it meets the clear, a clear that is ignored, a clear that removes the bit of another pin. |
// | Specification trace and setup | HDS 11.3 "A hardware load to a w1c field wins over a software clear, so a new event is kept", WF-020 (wake status, set wins), WF-026, REQ-FUNC-008, 010, 013, 025. CFG-FULL, CFG-SAFE16, CFG-ALL32. |
// | Software / transaction sequence | For each status bit: set it by injection (or by a first event), then start a clear write k cycles after a fixed point and the hardware event at a fixed point; read the bit; repeat for all k. Events: strobe on a full FIFO, second strobe in the delay pipeline, pattern match, edge of a pending pin DMA channel, trigger of a pending output DMA, safe request, stuck pad, flipped flop of gpio_od with the check on, flipped flop of a locked pin, rising edge on all pins, wake edge. |
// | Verification method | Port signature: the bit is 1 before the race, so the interrupt output stays high without a gap only when the event and the clear meet in the same cycle and the event wins. A gap and a final 1 means the clear came first, a final 0 means the clear came last. A design that lets the clear win never shows the first signature. |
// | Check inventory | C1 every gpio_sraw bit with a port event: the same-cycle case is reached and the event is kept (11.3). C2 a clear before the event: gap, then the bit is 1 again (11.3). C3 a clear after the event leaves 0 (w1c). C4 the same-cycle case for gpio_irq_raw of every pin in PARA_IRQ_PINS (REQ-FUNC-008, 11.3). C5 the same-cycle case for gpio_wake_sts of the first and the last pin (WF-020). C6 the bit is 1 and its interrupt is high before every race, and no final 0 without a gap. C7 gpio_ochk_sts keeps the event for the same clear positions as gpio_sraw.ochk, which is set in the same cycle (WF-026). |
// | Limits | gpio_sraw.par_err has no case: its event comes from the APB bus itself, before the clear access can reach the register. |
// | Replay and evidence | python scripts/run_tb.py run --test t_set_clear_race --cfg CFG-FULL --branch synthesis --seed 1 |
// ============================================================================
reg [31:0] rc_lo_pin = 0;                 // interrupt outputs seen low since the start of a race
reg        rc_lo_sys = 0, rc_lo_wake = 0;
reg [31:0] rc_od = 0;
always @(posedge clk_apb) begin rc_lo_pin = rc_lo_pin | ~int_pin32; rc_lo_sys = rc_lo_sys | ~int_sys; end
always @(posedge clk_aon) rc_lo_wake = rc_lo_wake | ~int_wake;

// hardware event of gpio_sraw bit b
task automatic rc_fire(input integer b);
  begin
    #0.3;
    if (!fault_is("F21_race_no_event")) case (b)
      0: cap_strb = 1'b1;
      1: begin
        cap_strb = 1'b1; repeat (2) @(posedge clk_apb); #0.3; cap_strb = 1'b0;
        repeat (2) @(posedge clk_apb); #0.3; cap_strb = 1'b1;
      end
      2, 3, 5, 6: pad_set(0, 1'b1);
      7: dout_pulse;
      8: safe_req = 1'b1;
      9: begin stuck_val[0] = 1'b0; stuck_en[0] = 1'b1; end
      11: begin rc_od = rc_od ^ 32'h2; dep_now(8'd2, rc_od); end
      4: dep_now(8'd2, 32'h1);
      default: ;
    endcase
  end
endtask
task automatic rc_quiet;
  begin
    #0.3; cap_strb = 1'b0; safe_req = 1'b0; stuck_en[0] = 1'b0; pad_set(0, 1'b0);
    settle; cyc_n(12);
  end
endtask

// sweep of one gpio_sraw bit; last = last clear position that leaves the bit at 1
task automatic rc_sweep(input integer b, output integer last);
  integer k, rep, same, first, late, d0, kmax;
  reg [31:0] bm, v;
  begin
    bm = 32'h1 << b; same = 0; first = 0; late = 0; last = -1;
    d0 = 12; kmax = (b == 2 || b == 3 || b == 5 || b == 6) ? 60 : 36;
    wr(A_GPIO_SEN, bm);
    for (rep = 0; rep < 6 && (rep == 0 || same == 0); rep = rep + 1)
      for (k = 0; k < kmax; k = k + 1) begin
        rc_quiet; cyc_n(rnd(0, 4));                   // moves the phase between the clocks
        wr(A_GPIO_SRAW, 32'hFFF); wr(A_GPIO_SINJ, bm); wr(A_GPIO_SINJ, 32'h0); cyc_n(4);
        ck("C6", int_sys === 1'b1, $sformatf("gpio_sraw bit %0d not set before the race", b));
        rc_lo_sys = 1'b0;
        fork
          begin cyc_n(d0); rc_fire(b); end
          begin cyc_n(k); wr(A_GPIO_SRAW, bm); end
        join
        settle; cyc_n(12);
        rd(A_GPIO_SRAW, v);
        if (v[b] === 1'b1) begin
          last = k;
          if (rc_lo_sys) first = first + 1; else same = same + 1;
        end else begin
          late = late + 1;
          ck("C6", rc_lo_sys, $sformatf("gpio_sraw bit %0d is 0 but o_int_sys never fell", b));
        end
      end
    ck("C1", same > 0, $sformatf("gpio_sraw bit %0d: event and clear in the same cycle never kept the bit, %0d sweeps", b, rep));
    ck("C2", first > 0, $sformatf("gpio_sraw bit %0d: no event kept after an earlier clear", b));
    ck("C3", late > 0, $sformatf("gpio_sraw bit %0d: never cleared", b));
    $display("INFO race gpio_sraw bit %0d: same cycle %0d, clear first %0d, clear last %0d, %0d sweeps", b, same, first, late, rep);
    rc_quiet;
    wr(A_GPIO_SEN, 32'h0); wr(A_GPIO_SRAW, 32'hFFF);
  end
endtask

task automatic t_set_clear_race;
  integer k, p, j, rep, ls, lo, same, first, late;
  reg [31:0] v, hit, clr, was;
  begin
    test_begin("t_set_clear_race");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C6");
    if (P_WAKE_EN != 0) ck_decl("C5");
    if (P_OCHK_EN != 0) ck_decl("C7");
    init_clear;
    apb_idle_min = 0; apb_idle_max = 0;
    wr(A_GPIO_OE, 32'h0); wr(A_GPIO_OD, 32'h0); wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0);
    for (p = 0; p < N; p = p + 1) pad_set(p, 1'b0);
    settle;
    // ---- gpio_sraw ----
    if (P_CAP_EN != 0) begin
      wr(A_GPIO_CAP_CTRL, 32'h2); wr(A_GPIO_CAP_CTRL, 32'h3);
      for (k = 0; k < P_CAP_DEPTH; k = k + 1) cap_one(rnd32(0), 1'b1, 1'b0);
      rc_sweep(0, ls);
      if (vcd_scope == "top") $dumpoff;            // evidence file: this sweep and parts of the later ones
      wr(A_GPIO_CAP_CTRL, 32'hF);
      rc_sweep(1, ls);
      wr(A_GPIO_CAP_CTRL, 32'h0);
    end
    if (P_PM_NUM >= 1) begin
      wr(A_GPIO_PM_MASK_0, 32'h1); wr(A_GPIO_PM_VAL_0, 32'h1); wr(A_GPIO_PM_CTRL_0, 32'h1);
      rc_sweep(2, ls);
      wr(A_GPIO_PM_CTRL_0, 32'h0);
    end
    if (P_PM_NUM >= 2) begin
      wr(A_GPIO_PM_MASK_1, 32'h1); wr(A_GPIO_PM_VAL_1, 32'h1); wr(A_GPIO_PM_CTRL_1, 32'h1);
      rc_sweep(3, ls);
      wr(A_GPIO_PM_CTRL_1, 32'h0);
    end
    for (j = 0; j < P_PDMA_NUM; j = j + 1) begin       // one edge leaves the request pending: no acknowledge
      wr(j ? A_GPIO_PDMA_CTRL_1 : A_GPIO_PDMA_CTRL_0, 32'h1);
      pad_set(0, 1'b1); settle; cyc_n(12);
      ck("C6", pin_req[j] === 1'b1, $sformatf("pin DMA channel %0d not pending", j));
      rc_sweep(5 + j, ls);
      dma_pin_on[j] = 1'b1; cyc_n(30); dma_pin_on[j] = 1'b0;
      wr(j ? A_GPIO_PDMA_CTRL_1 : A_GPIO_PDMA_CTRL_0, 32'h0);
    end
    if (P_DOUT_EN != 0) begin
      for (k = 0; k < 256; k = k + 1) dout_tx[k] = 32'h0;
      wr(A_GPIO_DOUT_CTRL, 32'h2); wr(A_GPIO_DOUT_CTRL, 32'h3);
      dout_pulse; cyc_n(6);
      ck("C6", out_req === 1'b1, "output DMA not pending");
      rc_sweep(7, ls);
      wr(A_GPIO_DOUT_MASK, 32'h0);
      dma_out_on = 1'b1; cyc_n(40); dma_out_on = 1'b0;
      wr(A_GPIO_DOUT_CTRL, 32'h0);
    end
    if (P_SAFE_EN != 0) rc_sweep(8, ls);
    if (P_OCHK_EN != 0) begin
      wr(A_GPIO_OUT, 32'h1); wr(A_GPIO_OE, 32'h1);
      wr(A_GPIO_OCHK_CFG, {20'h0, 4'd2, 8'd0}); wr(A_GPIO_OCHK_EN, 32'h1);
      rc_sweep(9, ls);
      lo = -1; late = 0;
      for (k = 0; k < 36; k = k + 1) begin
        rc_quiet; wr(A_GPIO_SRAW, 32'hFFF);
        rc_fire(9); cyc_n(20); rc_quiet;              // a first report sets the status bit
        fork
          begin cyc_n(12); rc_fire(9); end
          begin cyc_n(k); wr(A_GPIO_OCHK_STS, 32'h1); end
        join
        cyc_n(30);
        rd(A_GPIO_OCHK_STS, v);
        if (v[0] === 1'b1) lo = k; else late = late + 1;
      end
      ck("C7", lo >= 0 && late > 0 && (msync_extra != 0 || lo == ls),
         $sformatf("gpio_ochk_sts keeps the event up to clear position %0d, gpio_sraw.ochk up to %0d", lo, ls));
      rc_quiet;
      wr(A_GPIO_OCHK_EN, 32'h0); wr(A_GPIO_OE, 32'h0); wr(A_GPIO_OCHK_STS, 32'hFFFF_FFFF);
    end
    if (P_CFG_CHK_EN != 0) begin
      rc_od = 0; wr(A_GPIO_CCHK_CTRL, 32'h1); cyc_n(10);
      rc_sweep(11, ls);
      wr(A_GPIO_CCHK_CTRL, 32'h0); wr(A_GPIO_OD, 32'h0);
    end
    // ---- gpio_irq_raw, all pins at once ----
    wr(A_GPIO_IRQ_EN, 32'hFFFF_FFFF); wr(A_GPIO_DET_EN, 32'hFFFF_FFFF);
    hit = 0; clr = 0;
    for (rep = 0; rep < 8 && (rep == 0 || hit != IRQ_M); rep = rep + 1)
      for (k = 0; k < 60; k = k + 1) begin
        if (vcd_scope == "top" && rep == 0 && k == 9) $dumpon;
        if (vcd_scope == "top" && rep == 0 && k == 18) $dumpoff;
        for (p = 0; p < N; p = p + 1) pad_set(p, 1'b0);
        settle; cyc_n(rnd(0, 4));
        wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF); wr(A_GPIO_IRQ_INJ, 32'hFFFF_FFFF); wr(A_GPIO_IRQ_INJ, 32'h0); cyc_n(4);
        ck("C6", int_pin32 === IRQ_M, $sformatf("before the race: o_int_pin 0x%08h", int_pin32));
        rc_lo_pin = 0;
        fork
          begin cyc_n(12); #0.3; for (p = 0; p < N; p = p + 1) pad_set(p, 1'b1); end
          begin cyc_n(k); wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF); end
        join
        settle; cyc_n(4);
        rd(A_GPIO_IRQ_RAW, v);
        hit = hit | (v & ~rc_lo_pin); clr = clr | (IRQ_M & ~v);
        ck("C6", (~v & ~rc_lo_pin & IRQ_M) === 32'h0, $sformatf("gpio_irq_raw 0x%08h without a gap on o_int_pin, gaps 0x%08h", v, rc_lo_pin));
      end
    ck("C4", hit === IRQ_M, $sformatf("gpio_irq_raw: event kept in the same cycle as the clear for pins 0x%08h of 0x%08h", hit, IRQ_M));
    ck("C3", clr === IRQ_M, $sformatf("gpio_irq_raw: pins cleared after the event 0x%08h", clr));
    $display("INFO race gpio_irq_raw: %0d sweeps", rep);
    // ---- gpio_wake_sts ----
    if (P_WAKE_EN != 0) for (j = 0; j < 2; j = j + 1) begin
      p = j ? N - 1 : 0;
      for (k = 0; k < N; k = k + 1) pad_set(k, 1'b0);
      wr(A_GPIO_WAKE_CLR, 32'hFFFF_FFFF); #(14 * T_AON); @(posedge clk_apb);
      wr(A_GPIO_WAKE_EN, 32'h1 << p); #(10 * T_AON); @(posedge clk_apb);
      same = 0; first = 0; late = 0;
      for (rep = 0; rep < 6 && (rep == 0 || same == 0); rep = rep + 1)
        for (k = 0; k < 60; k = k + 1) begin
          if (vcd_scope == "top" && j == 0 && rep == 0 && k == 24) $dumpon;
          if (vcd_scope == "top" && j == 0 && rep == 0 && k == 36) $dumpoff;
          pad_set(p, 1'b1); #((8 + msync_extra) * T_AON); pad_set(p, 1'b0); #((8 + msync_extra) * T_AON); @(posedge clk_apb);
          ck("C6", int_wake === 1'b1, $sformatf("gpio_wake_sts pin %0d not set before the race", p));
          rc_lo_wake = 1'b0;
          fork
            begin cyc_n(24); #0.3; pad_set(p, 1'b1); end
            begin cyc_n(k); wr(A_GPIO_WAKE_CLR, 32'h1 << p); end
          join
          #((14 + msync_extra) * T_AON); @(posedge clk_apb);
          rd(A_GPIO_WAKE_STS, v);
          if (v[p] === 1'b1) begin if (rc_lo_wake) first = first + 1; else same = same + 1; end
          else late = late + 1;
          pad_set(p, 1'b0); #((8 + msync_extra) * T_AON);
        end
      ck("C5", same > 0 && first > 0 && late > 0,
         $sformatf("gpio_wake_sts pin %0d: same cycle %0d, clear first %0d, clear last %0d", p, same, first, late));
      $display("INFO race gpio_wake_sts pin %0d: same cycle %0d, clear first %0d, clear last %0d", p, same, first, late);
    end
    wr(A_GPIO_IRQ_EN, 32'h0); wr(A_GPIO_DET_EN, 32'h0);
    // ---- lck_viol: a flipped flop of a locked pin, last because only reset unlocks ----
    if (P_LOCK_EN != 0) begin
      if (vcd_scope == "top") $dumpon;
      wr(A_GPIO_OD, 32'h0);
      wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE); wr(A_GPIO_LOCK_SET, 32'h1);
      rc_sweep(4, ls);
    end
    apb_idle_min = 0; apb_idle_max = 2;
  end
endtask
