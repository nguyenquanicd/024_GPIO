// ============================================================================
// Testcase t_clk_ratio  (TC-24)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-24, P1. Pin events at the corners of the legal clock range and at several phases. Target defects: a level lost or seen twice in the crossing from the always-on clock to the APB clock, a filter or latency that works at one ratio only, a wake clear lost when a second one is written before the acknowledge. |
// | Specification trace and setup | TEST-017 (simulation part), REQ-CLK-001, CDC-003, CDC-004, REQ-FUNC-005, 008, 011, 013, 014, PERF-001. CFG-FULL, CFG-SAFE16. APB / AON periods in ns: 2 / 10, 10 / 10, 9.7 / 10, 5 / 12.5, 20 / 20, 3.3 / 1000 and 30 / 30518 (32.768 kHz, ratio 1017). The widest legal ratio, 500 MHz with 32.768 kHz, is not run: it needs 15259 APB cycles per AON cycle. |
// | Software / transaction sequence | For each ratio and 3 random phases (1 phase from 1000 ns): clear, a train of pulses on all pins with levels of 3 to 5 AON cycles, read; then two wake clears back to back, and pulses shorter than one AON cycle. |
// | Verification method | The number of pulses is the reference; event pulses counted at the port; latency of the first edge measured at o_int_pin against the window of PERF-001 (lat_lo, lat_hi). |
// | Check inventory | C1 every counter equals the number of rising edges: no level lost or doubled (REQ-CLK-001, REQ-FUNC-011). C2 one o_evt_pin pulse per rising edge (REQ-FUNC-014). C3 o_int_pin and gpio_irq_raw set for every pin in PARA_IRQ_PINS (REQ-FUNC-008). C4 latency of the first edge inside the window (PERF-001). C5 gpio_wake_sts and o_int_wake set for every pin (REQ-FUNC-013). C6 a pulse shorter than one AON cycle is not counted (REQ-FUNC-005). C7 a wake clear written while the previous one is in progress is ignored: the pin of the first is cleared, the pin of the second keeps its status until the write is repeated, no other pin changes (REQ-FUNC-013, CDC-004, DEC-028). C8 a clear written PARA_SYNC_STAGES + 2 AON plus PARA_SYNC_STAGES + 2 APB cycles after the previous one is accepted (DEC-028). |
// | Replay and evidence | python scripts/run_tb.py run --test t_clk_ratio --cfg CFG-FULL --branch synthesis --seed 1 |
// ============================================================================
task automatic t_clk_ratio;
  integer r, ph, k, p, n, bad;
  reg [31:0] v;
  real ta, to, t0;
  begin
    test_begin("t_clk_ratio");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7"); ck_decl("C8");
    init_clear;
    wr(A_GPIO_OE, 32'h0); wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0);   // CFG-SAFE16 boots with outputs
    apb_idle_min = 0; apb_idle_max = 0;
    ext_en = PINMASK; ext_val = 32'h0;
    settle;
    wr(A_GPIO_DET_EN, 32'hFFFF_FFFF); wr(A_GPIO_IRQ_EN, 32'hFFFF_FFFF); wr(A_GPIO_EVT_EN, 32'hFFFF_FFFF);
    wr(A_GPIO_CNT_EN, 32'hFFFF_FFFF); wr(A_GPIO_WAKE_EN, 32'hFFFF_FFFF);
    for (r = 0; r < 7; r = r + 1) begin
      if (vcd_scope == "top" && r == 5) $dumpoff;        // the slow clocks would fill the evidence file
      case (r)
        0: begin ta = 2.0;  to = 10.0;  end
        1: begin ta = 10.0; to = 10.0;  end
        2: begin ta = 9.7;  to = 10.0;  end
        3: begin ta = 5.0;  to = 12.5;  end
        4: begin ta = 20.0; to = 20.0;  end
        5: begin ta = 3.3;  to = 1000.0; end
        default: begin ta = 30.0; to = 30518.0; end
      endcase
      for (ph = 0; ph < ((r >= 5) ? 1 : 3); ph = ph + 1) begin
        set_clocks(ta, to);
        n = (r >= 6) ? 1 : (r == 5) ? 3 : 12;
        #(6 * T_AON); @(posedge clk_apb);
        wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF); wr(A_GPIO_WAKE_CLR, 32'hFFFF_FFFF);
        for (p = 0; p < N; p = p + 1) wr(A_GPIO_ECNT_0 + 4 * p, 32'hFFFF_FFFF);
        #((6 + msync_extra) * T_AON + (6 + msync_extra) * T_APB); @(posedge clk_apb);
        evt_clear_counts;
        #(rnd(0, 99) * T_AON / 100.0);
        t0 = $realtime;
        for (k = 0; k < n; k = k + 1) begin
          if (!fault_is("F24_ratio_pulse_lost") || r != 2 || k != 5) ext_val = 32'hFFFF_FFFF;
          #((3 + msync_extra + rnd(0, 20) / 10.0) * T_AON); ext_val = 32'h0;
          #((3 + msync_extra + rnd(0, 20) / 10.0) * T_AON);
        end
        #((SYNC + 2 + msync_extra) * T_AON + (SYNC + 6 + msync_extra) * T_APB); @(posedge clk_apb);
        bad = 0;
        for (p = 0; p < N; p = p + 1) begin
          rd(A_GPIO_ECNT_0 + 4 * p, v);
          ck("C1", v === (CNT_M[p] ? n : 0), $sformatf("APB %.1f ns, AON %.1f ns, pin %0d: count %0d, %0d pulses", ta, to, p, v, n));
          if (IRQ_M[p]) begin
            if (evt_cnt[p] != n) bad = bad + 1;
            ck("C4", ip_rise_t[p] - t0 >= lat_lo(0) - 0.5 && ip_rise_t[p] - t0 <= lat_hi(0) + 0.5,
               $sformatf("APB %.1f ns, AON %.1f ns, pin %0d: latency %.1f ns, window %.1f to %.1f", ta, to, p, ip_rise_t[p] - t0, lat_lo(0), lat_hi(0)));
          end
        end
        ck("C2", bad == 0, $sformatf("APB %.1f ns, AON %.1f ns: %0d pins without %0d event pulses", ta, to, bad, n));
        rd(A_GPIO_IRQ_RAW, v);
        ck("C3", v === IRQ_M && int_pin32 === IRQ_M, $sformatf("APB %.1f ns, AON %.1f ns: raw 0x%08h o_int_pin 0x%08h", ta, to, v, int_pin32));
        rd(A_GPIO_WAKE_STS, v);
        ck("C5", v === PINMASK && int_wake === 1'b1, $sformatf("APB %.1f ns, AON %.1f ns: wake status 0x%08h o_int_wake %b", ta, to, v, int_wake));
        wr(A_GPIO_WAKE_CLR, 32'h1); wr(A_GPIO_WAKE_CLR, 32'h2);
        #((2 * SYNC + 4 + 2 * msync_extra) * T_AON + (SYNC + 6 + msync_extra) * T_APB); @(posedge clk_apb);
        rd(A_GPIO_WAKE_STS, v);
        ck("C7", v === (PINMASK & ~32'h1), $sformatf("APB %.1f ns, AON %.1f ns: status 0x%08h after a clear of pin 0 and, during it, of pin 1", ta, to, v));
        wr(A_GPIO_WAKE_CLR, 32'h2);
        #((2 * SYNC + 4 + 2 * msync_extra) * T_AON + (SYNC + 6 + msync_extra) * T_APB); @(posedge clk_apb);
        rd(A_GPIO_WAKE_STS, v);
        ck("C7", v === (PINMASK & ~32'h3), $sformatf("APB %.1f ns, AON %.1f ns: status 0x%08h after the repeated clear of pin 1", ta, to, v));
        wr(A_GPIO_WAKE_CLR, 32'h4);
        #((SYNC + 2 + msync_extra) * T_AON + (SYNC + 2 + msync_extra) * T_APB); @(posedge clk_apb);
        wr(A_GPIO_WAKE_CLR, 32'h8);
        #((2 * SYNC + 4 + 2 * msync_extra) * T_AON + (SYNC + 6 + msync_extra) * T_APB); @(posedge clk_apb);
        rd(A_GPIO_WAKE_STS, v);
        ck("C8", v === (PINMASK & ~32'hF), $sformatf("APB %.1f ns, AON %.1f ns: status 0x%08h after clears of pins 2 and 3 at the specified distance", ta, to, v));
        // glitches: at most one AON edge inside each
        for (k = 0; k < ((r >= 6) ? 1 : 5); k = k + 1) begin
          ext_val = 32'hFFFF_FFFF; #((10 + rnd(0, 80)) * T_AON / 100.0); ext_val = 32'h0;
          #((4 + msync_extra + rnd(0, 9) / 10.0) * T_AON);
        end
        #((SYNC + 2 + msync_extra) * T_AON + (SYNC + 6 + msync_extra) * T_APB); @(posedge clk_apb);
        for (p = 0; p < N; p = p + 1) begin
          rd(A_GPIO_ECNT_0 + 4 * p, v);
          ck("C6", v === (CNT_M[p] ? n : 0), $sformatf("APB %.1f ns, AON %.1f ns, pin %0d: a pulse below one AON cycle counted, count %0d after %0d", ta, to, p, v, n));
        end
      end
    end
    if (vcd_scope == "top") $dumpon;
    set_clocks(2.0, 10.0);
    apb_idle_min = 0; apb_idle_max = 2;
  end
endtask
