// ============================================================================
// Testcase t_sfty_load  (TC-28)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-28, P1. Mixed load of every function with all pins watched and all checks on. Target defects: false alarm under normal software use. The port activity of this test is also the stimulus of the fault injection campaign (scripts/run_fi.py). |
// | Specification trace and setup | SM-01 to SM-13, SM-17; change plan steps 5 and 6. CFG-ASILB, CFG-ASILD, CFG-ASILD32, CFG-ASILB1. |
// | Software / transaction sequence | Watch all pins, checks on; 48 rounds: random settings of the pads, interrupts, counters, debounce, wake-up, pattern match, capture, output DMA, pin DMA and safe state, back to back; pins and alternate functions change, each level longer than one cycle of both clocks; capture strobes, output triggers, DMA answers, safe requests; read and clear of the status registers, read of random settings. |
// | Verification method | Alarm monitor of tb_sfty.svh, APB protocol and specification checkers, APB reads. |
// | Check inventory | C1 no alarm line in any round. C2 gpio_sfty_sts shows no detector. C3 every access of the load ends with OKAY. C4 no DMA timeout. C5 the monitor compared the alarm lines in every round. |
// | Replay and evidence | python scripts/run_tb.py run --test t_sfty_load --cfg CFG-ASILD --branch synthesis --seed 1 --vcd |
// ============================================================================
task automatic t_sfty_load;
  reg [31:0] v;
  reg        e;
  integer    k, j, n0, bad;
  begin
    test_begin("t_sfty_load");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5");
    init_clear;
    apb_idle_min = 0; apb_idle_max = 1;
    sfty_wr(A_GPIO_SFTY_PIN, 32'hFFFF_FFFF);
    wr(A_GPIO_OCHK_CFG, 32'h0000_0A00); wr(A_GPIO_OCHK_EN, 32'hFFFF_FFFF); wr(A_GPIO_CCHK_CTRL, 32'h1);
    wr(A_GPIO_SAFE_CTRL, 32'h1);
    for (k = 0; k < 256; k = k + 1) dout_tx[k] = rnd32(0);
    dma_cap_on = 1'b1; dma_out_on = 1'b1; dma_pin_on = 2'b11;
    n0 = alm_n_mon; bad = 0;
    for (k = 0; k < 48; k = k + 1) begin
      wr(A_GPIO_OUT, rnd32(0)); wr(A_GPIO_OE, rnd32(0) | rnd32(0)); wr(A_GPIO_OD, rnd32(0) & rnd32(0));
      wr(A_GPIO_ALT_SEL0, rnd32(0)); wr(A_GPIO_ALT_SEL1, rnd32(0)); wr(A_GPIO_ALT_IDLE, rnd32(0));
      wr(A_GPIO_SAFE_EN, rnd32(0) | rnd32(0)); wr(A_GPIO_SAFE_OE, rnd32(0) | rnd32(0)); wr(A_GPIO_SAFE_VAL, rnd32(0));
      wr(A_GPIO_SYNC_EN, rnd32(0) | rnd32(0));
      // the trigger type changes while the event outputs are off (11.2.14, step M1001 before M1002)
      if (P_EVT_EN != 0) wr(A_GPIO_EVT_EN, 32'h0);
      wr(A_GPIO_IRQ_EN, rnd32(0) | rnd32(0)); wr(A_GPIO_DET_EN, rnd32(0) | rnd32(0));
      wr(A_GPIO_INT_LVL, rnd32(0) & rnd32(0)); wr(A_GPIO_INT_POL, rnd32(0)); wr(A_GPIO_INT_BOTH, rnd32(0));
      wr(A_GPIO_SEN, rnd32(0) | rnd32(0));
      if (P_EVT_EN != 0) wr(A_GPIO_EVT_EN, rnd32(0) | rnd32(0));
      if (P_CNT_EN != 0) begin
        wr(A_GPIO_CNT_EN, rnd32(0) | rnd32(0)); wr(A_GPIO_CNT_FALL, rnd32(0)); wr(A_GPIO_CNT_BOTH, rnd32(0));
      end
      if (P_DBNC_EN != 0 && k % 4 == 0) begin
        wr(A_GPIO_DBNC_CFG, {4'h0, 4'(rnd(0, 3)), 4'h0, 20'(rnd(0, 2))}); wr(A_GPIO_DBNC_EN, rnd32(0));
      end
      if (P_WAKE_EN != 0) begin
        wr(A_GPIO_WAKE_EN, rnd32(0) | rnd32(0)); wr(A_GPIO_WAKE_FALL, rnd32(0)); wr(A_GPIO_WAKE_BOTH, rnd32(0));
      end
      if (P_PM_NUM >= 1) begin
        wr(A_GPIO_PM_MASK_0, rnd32(0) & rnd32(0) & rnd32(0)); wr(A_GPIO_PM_VAL_0, rnd32(0)); wr(A_GPIO_PM_CTRL_0, rnd(0, 3));
      end
      if (P_PM_NUM >= 2) begin
        wr(A_GPIO_PM_MASK_1, rnd32(0) & rnd32(0) & rnd32(0)); wr(A_GPIO_PM_VAL_1, rnd32(0)); wr(A_GPIO_PM_CTRL_1, rnd(0, 3));
      end
      if (P_CAP_EN != 0 && k % 6 == 0) wr(A_GPIO_CAP_CTRL, {28'h0, 2'(rnd(0, 3)), 2'b11});
      if (P_DOUT_EN != 0 && k % 6 == 1) begin wr(A_GPIO_DOUT_MASK, rnd32(0)); wr(A_GPIO_DOUT_CTRL, 32'h3); end
      if (P_PDMA_NUM >= 1 && k % 6 == 2) wr(A_GPIO_PDMA_CTRL_0, rnd32(0) | 32'h1);
      if (P_PDMA_NUM >= 2 && k % 6 == 2) wr(A_GPIO_PDMA_CTRL_1, rnd32(0) | 32'h1);
      fork
        // offsets of 0.05 and 0.1 ns keep asynchronous changes away from the clock edges
        begin #0.1; for (j = 0; j < 10; j = j + 1) begin
          pad_set(rnd(0, N - 1), rnd(0, 1)); pad_set(rnd(0, N - 1), rnd(0, 1));
          alt0_out = rnd32(0); alt1_out = rnd32(0); alt0_oe = rnd32(0); alt1_oe = rnd32(0);
          #(rnd(12, 25) * T_AON / 10.0);
        end end
        for (j = 0; j < 4; j = j + 1) begin
          @(negedge clk_apb); cap_strobe_set(~cap_strb); dout_pulse; cyc_n(rnd(4, 9));
        end
        begin
          #(rnd(0, 30) * T_APB / 10.0 + 0.05);
          if (k % 3 == 0) begin safe_req = 1'b1; #(rnd(10, 90) * T_APB / 10.0); safe_req = 1'b0; end
        end
        begin
          for (j = 0; j < 6; j = j + 1) begin
            v = 4 * rnd(0, 41);                      // version to gpio_wake_en block
            if (v[7:0] != 8'h34 && v[7:0] != 8'h38 && v[7:0] != 8'h3C) rd(v[15:0], v);
            rd(A_GPIO_ECNT_0 + 4 * rnd(0, N - 1), v);
          end
          rd(A_GPIO_IRQ_RAW, v); wr(A_GPIO_IRQ_RAW, v); rd(A_GPIO_SRAW, v); wr(A_GPIO_SRAW, v & ~32'h600);
          if (P_WAKE_EN != 0) begin rd(A_GPIO_WAKE_STS, v); wr(A_GPIO_WAKE_CLR, v); end
          rd(A_GPIO_IN, v); rd(A_GPIO_OUT, v); wr(A_GPIO_OUT_TGL, rnd32(0));
          rd(16'h0100 + 4 * rnd(0, 1), v); rd(16'h0130 + 4 * rnd(0, 8), v);
          wr(A_GPIO_SAFE_REL, 32'h1);
        end
      join
      if (k == 5 && fault_is("F28_load_false_alarm")) begin sf_id = 1; sf_on = 1'b1; cyc_n(3); sf_on = 1'b0; end
      cyc_n(SYNC + 4);
      wr(A_GPIO_SAFE_REL, 32'h1);
      ck("C1", alarm_p === 1'b0 && alarm_n === 1'b1, $sformatf("round %0d: alarm %b/%b status 0x%03h", k, alarm_p, alarm_n, probe_alarm_sts));
    end
    dma_cap_on = 1'b0; dma_out_on = 1'b0; dma_pin_on = 2'b00;
    cyc_n(20);
    rd(A_GPIO_SFTY_STS, v);
    ck("C2", v === 32'h0003_0000, $sformatf("gpio_sfty_sts 0x%08h", v));
    apb_xfer(1'b0, A_GPIO_SRAW, 32'h0, 4'h0, 3'b000, 10'h0, v, e);
    ck("C3", e === 1'b0 && v[10:9] === 2'b00, $sformatf("gpio_sraw 0x%08h: loopback or parity event", v));
    ck("C4", dma_timeouts == 0, $sformatf("%0d DMA timeouts", dma_timeouts));
    ck("C5", alm_n_mon - n0 > 48 * 20, $sformatf("monitor compares: %0d", alm_n_mon - n0));
    apb_idle_min = 0; apb_idle_max = 2;
  end
endtask
