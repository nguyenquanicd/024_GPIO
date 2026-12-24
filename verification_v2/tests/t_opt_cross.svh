// ============================================================================
// Testcase t_opt_cross  (TC-20)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-20, P1. Options crossed on every pin at the same time: pad source, open-drain, safe state, lock, pin interrupt, event output, edge counter, wake-up, loopback check and configuration check. Target defects: an option that works alone but disturbs another one, an option wired to the wrong pin, a false error report while other options run. |
// | Specification trace and setup | TEST-001, 003, 006, 008, 014, 020, 022, 023 in combination; REQ-FUNC-001, 003, 008, 011, 013, 014, 020..023, 025, 026, REQ-PARAM-004. CFG-FULL, CFG-SAFE16, CFG-MCU32, CFG-ALL32. |
// | Software / transaction sequence | 36 rounds. Each round writes random gpio_oe, gpio_out, gpio_od, gpio_alt_sel0/1, gpio_alt_idle, gpio_safe_en/oe/val and drives a random safe request; clears all status; then changes the alternate outputs, the external drivers and gpio_out once, so every pin has at most one edge. From round 12 half of the pins are locked, from round 24 all pins; the writes continue. |
// | Verification method | Pad and lock model of tb_model.svh; expected edges from the pad level before and after the change; register reads and output ports. Passive cross bins XCOV-001 to XCOV-004 (tb_cov.svh). |
// | Check inventory | C1 every pad follows the source priority safe, alternate, GPIO (REQ-FUNC-001, 021, 023). C2 o_altK_in follows the selection or the idle level (REQ-FUNC-022). C3 o_int_pin and gpio_irq_raw show exactly the pins with a rising edge in PARA_IRQ_PINS (REQ-FUNC-008, REQ-PARAM-004). C4 one o_evt_pin pulse on these pins, none on a pin without an edge (REQ-FUNC-014). C5 every counter in PARA_CNT_PINS reads 1 after a rising edge, else 0 (REQ-FUNC-011). C6 gpio_wake_sts shows exactly the pins with a rising edge (REQ-FUNC-013). C7 the protected registers equal the lock model (REQ-FUNC-020). C8 neither gpio_sraw.cfg_err nor gpio_sraw.ochk is set (REQ-FUNC-025, 026). |
// | Replay and evidence | python scripts/run_tb.py run --test t_opt_cross --cfg CFG-ALL32 --branch synthesis --seed 1 |
// ============================================================================
task automatic t_opt_cross;
  integer it, p, bad;
  reg [31:0] v, oldv, newv, rise, n_ext, n_a0, n_e0, n_a1, n_e1, chg, x_od, x_lo, x_hi, x_sen, x_oe;
  begin
    test_begin("t_opt_cross");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C7"); ck_decl("C8");
    if (P_EVT_EN  != 0) ck_decl("C4");
    if (P_CNT_EN  != 0) ck_decl("C5");
    if (P_WAKE_EN != 0) ck_decl("C6");
    init_clear;
    apb_idle_min = 0; apb_idle_max = 0;
    for (p = 0; p < N; p = p + 1) pad_set(p, 1'b0);
    settle;
    wr(A_GPIO_DET_EN, 32'hFFFF_FFFF); wr(A_GPIO_IRQ_EN, 32'hFFFF_FFFF); wr(A_GPIO_EVT_EN, 32'hFFFF_FFFF);
    wr(A_GPIO_CNT_EN, 32'hFFFF_FFFF); wr(A_GPIO_WAKE_EN, 32'hFFFF_FFFF);
    if (P_OCHK_EN != 0) begin wr(A_GPIO_OCHK_CFG, {20'h0, 4'd15, 8'd3}); wr(A_GPIO_OCHK_EN, 32'hFFFF_FFFF); end
    if (P_CFG_CHK_EN != 0) wr(A_GPIO_CCHK_CTRL, 32'h1);
    if (fault_is("F20_alt_oe3_low")) begin f_poe_m[3] = 1'b1; f_poe_v[3] = 1'b0; end
    for (it = 0; it < 36; it = it + 1) begin
      x_od = rnd32(0) & PINMASK; x_oe = rnd32(0) | rnd32(0); x_sen = rnd32(0) | rnd32(0);
      for (p = 0; p < 16; p = p + 1) begin x_lo[2*p +: 2] = rnd(0, 3); x_hi[2*p +: 2] = rnd(0, 3); end
      if (it == 11 || it == 23) begin                // values that the next lock keeps: every combination
        x_oe = 32'hFFFF_FFFF; x_sen = 32'hFFFF_FFFF;
        for (p = 0; p < 32; p = p + 1) begin
          if (p < 16) x_lo[2*p +: 2] = p % 3; else x_hi[2*(p-16) +: 2] = p % 3;
          x_od[p] = (p / 3) % 2;
        end
      end
      #0.3; safe_req = rnd(0, 1);               // not at a clock edge: the pads follow without a clock
      wr(A_GPIO_OUT, rnd32(0) & PINMASK);
      wr(A_GPIO_OE, x_oe & PINMASK); wr(A_GPIO_OD, x_od & PINMASK);
      wr(A_GPIO_ALT_SEL0, x_lo & lk2(PINMASK[15:0])); wr(A_GPIO_ALT_SEL1, x_hi & lk2(PINMASK[31:16]));
      wr(A_GPIO_ALT_IDLE, rnd32(0) & PINMASK);
      wr(A_GPIO_SAFE_EN, x_sen & PINMASK); wr(A_GPIO_SAFE_OE, rnd32(0) & PINMASK); wr(A_GPIO_SAFE_VAL, rnd32(0) & PINMASK);
      alt0_out = rnd32(0); alt0_oe = rnd32(0) | rnd32(0); alt1_out = rnd32(0); alt1_oe = rnd32(0) | rnd32(0);
      for (p = 0; p < N; p = p + 1) pad_set(p, rnd(0, 1));
      settle; settle;
      if (it == 11 || it == 23) begin
        wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE);
        wr(A_GPIO_LOCK_SET, (it == 11) ? 32'h3333_3333 & PINMASK : PINMASK);
        cyc_n(4);
      end
      check_pads("C1", $sformatf("round %0d before the change", it));
      check_alt_in("C2", $sformatf("round %0d before the change", it));
      rd_ck("C7", A_GPIO_OE, PINMASK, sh_oe, "gpio_oe"); rd_ck("C7", A_GPIO_OD, PINMASK, sh_od, "gpio_od");
      if (P_ALT_NUM != 0) begin
        rd_ck("C7", A_GPIO_ALT_SEL0, lk2(PINMASK[15:0]), sh_alt_lo, "gpio_alt_sel0");
        rd_ck("C7", A_GPIO_ALT_SEL1, lk2(PINMASK[31:16]), sh_alt_hi, "gpio_alt_sel1");
      end
      if (P_SAFE_EN != 0) begin
        rd_ck("C7", A_GPIO_SAFE_EN, PINMASK, sh_safe_en, "gpio_safe_en");
        rd_ck("C7", A_GPIO_SAFE_OE, PINMASK, sh_safe_oe, "gpio_safe_oe");
        rd_ck("C7", A_GPIO_SAFE_VAL, PINMASK, sh_safe_val, "gpio_safe_val");
      end
      // ---- all status to 0 ----
      wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
      if (P_CNT_EN != 0) for (p = 0; p < N; p = p + 1) wr(A_GPIO_ECNT_0 + 4 * p, 32'hFFFF_FFFF);
      wr(A_GPIO_WAKE_CLR, 32'hFFFF_FFFF);
      #(14 * T_AON); @(posedge clk_apb);
      evt_clear_counts;
      // ---- one change: at most one edge per pin ----
      oldv = pads_exp(0);
      n_ext = rnd32(0); n_a0 = rnd32(0); n_e0 = rnd32(0) | rnd32(0); n_a1 = rnd32(0); n_e1 = rnd32(0) | rnd32(0);
      chg = 0;
      for (p = 0; p < N; p = p + 1) begin
        if (src_of(p) == 0 && !safe_act(p)) n_ext[p] = ext_val[p];   // a GPIO pin changes by gpio_out only
        if (safe_act(p) || src_of(p) != 0) chg[p] = 1'b0; else chg[p] = rnd(0, 1);
      end
      #0.3;
      ext_val = n_ext; alt0_out = n_a0; alt0_oe = n_e0; alt1_out = n_a1; alt1_oe = n_e1;
      wr(A_GPIO_OUT_TGL, chg);
      settle; settle;
      newv = pads_exp(0);
      rise = newv & ~oldv & PINMASK;
      check_pads("C1", $sformatf("round %0d after the change", it));
      check_alt_in("C2", $sformatf("round %0d after the change", it));
      ck("C3", int_pin32 === (rise & IRQ_M), $sformatf("round %0d: o_int_pin 0x%08h, rising pins 0x%08h", it, int_pin32, rise));
      rd_ck("C3", A_GPIO_IRQ_RAW, 32'hFFFF_FFFF, rise & IRQ_M, "gpio_irq_raw");
      if (P_EVT_EN != 0) begin
        bad = 0;
        for (p = 0; p < N; p = p + 1)
          if ((IRQ_M[p] && evt_cnt[p] != rise[p]) || (!rise[p] && evt_cnt[p] != 0)) bad = bad + 1;
        ck("C4", bad == 0, $sformatf("round %0d: %0d pins with a wrong number of event pulses, rising pins 0x%08h", it, bad, rise));
      end
      if (P_CNT_EN != 0) for (p = 0; p < N; p = p + 1) begin
        rd(A_GPIO_ECNT_0 + 4 * p, v);
        ck("C5", v === {31'h0, rise[p] & CNT_M[p]}, $sformatf("round %0d pin %0d: count %0d, rising edge %b", it, p, v, rise[p]));
      end
      if (P_WAKE_EN != 0) rd_ck("C6", A_GPIO_WAKE_STS, 32'hFFFF_FFFF, rise, "gpio_wake_sts");
      rd(A_GPIO_SRAW, v);
      ck("C8", v[11] === 1'b0 && v[9] === 1'b0, $sformatf("round %0d: gpio_sraw 0x%08h, no cfg_err and no ochk expected", it, v));
    end
    #0.3; f_poe_m = 0; safe_req = 1'b0;
    apb_idle_min = 0; apb_idle_max = 2;
  end
endtask
