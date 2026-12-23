// ============================================================================
// Testcase t_dout_pin_dma  (TC-08)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-08, P2. DMA-paced masked output (free running and triggered) driving the pads through OP-002, together with the pin-triggered DMA channels fed by the pin event path. Target defects: write outside the mask, request not re-raised after a handshake, trigger miss not flagged, pin request on the wrong edge or pin, miss flag missing, handshake rule violations. |
// | Specification trace and setup | TEST-012, TEST-013, REQ-FUNC-018, REQ-FUNC-019, REQ-IF-002, REQ-IF-004, REQ-IF-005, OP-012, OP-013, WF-015, WF-016, ERR-003, ERR-004, 11.2.12, 11.2.13, SVA-001. CFG-FULL. All pins outputs except the pin-DMA source pins. |
// | Software / transaction sequence | M801 mask = random, M802 trig = 0, M803 en = 1 with 10 data words served by the DMA responder (random delays); stop; trig = 1 with 3 i_dout_trig pulses (one per handshake); responder off, two triggers (miss); pin DMA channel 0 on pin 2 rising, channel 1 on pin 3 falling; edges with a fast acknowledge, then an edge while the request is pending (slow acknowledge), on each channel. |
// | Verification method | Reference model of OP-002 updated by the DMA writes; pad comparison; handshake counters of the DMA responders; APB reads of gpio_sraw; SVA-001 handshake assertions. |
// | Check inventory | C1 free-running mode completes one handshake per data word within a bounded time (REQ-FUNC-018), deadline 400 cycles. C2 pads and gpio_out equal the masked model after the stream; pins outside the mask unchanged (REQ-FUNC-018, OP-002). C3 triggered mode: no request without a trigger, one handshake per trigger (REQ-FUNC-018, OP-012). C4 a trigger while a request is pending sets gpio_sraw.dout_mis (ERR-003). C5 pin DMA request rises on the selected edge of the selected pin only, 1 cycle after the event output = 2 cycles after detection (REQ-FUNC-019, OP-013, WF-016). C6 an edge while the pin request is pending sets gpio_sraw.pdK_miss of this channel only (ERR-004). C7 SVA-001 exercised on the out and pin channels (hits > 0). |
// | Replay and evidence | python scripts/run_tb.py run --test t_dout_pin_dma --cfg CFG-FULL --branch synthesis --seed 1 --vcd |
// ============================================================================
task automatic t_dout_pin_dma;
  integer k, t, h0;
  reg [31:0] v, m;
  begin
    test_begin("t_dout_pin_dma");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7");
    if (P_DOUT_EN != 0) begin spec_require(1); end
    if (P_PDMA_NUM >= 1) spec_require(2);
    if (P_PDMA_NUM >= 2) spec_require(3);
    init_clear;
    wr(A_GPIO_OUT, 32'h0);
    wr(A_GPIO_OE, PINMASK & ~32'h0C);
    if (P_DOUT_EN != 0) begin
      // ---- free running ----
      m = rnd32(0) & PINMASK & ~32'h0C;
      if (m == 0) m = 32'h1;
      wr(A_GPIO_DOUT_MASK, m);
      for (k = 0; k < 256; k = k + 1) dout_tx[k] = rnd32(0);
      dout_tx_i = 0; n_out_hs = 0;
      dma_dmin = 0; dma_dmax = 4; dma_out_on = 1'b1;
      wr(A_GPIO_DOUT_CTRL, 32'h1);
      t = 0;
      while (n_out_hs < 10 && t < 400) begin @(posedge clk_apb); t = t + 1; end
      ck("C1", n_out_hs >= 10, $sformatf("free running: %0d handshakes in %0d cycles", n_out_hs, t));
      wr(A_GPIO_DOUT_CTRL, 32'h0);
      cyc_n(20);
      dma_out_on = 1'b0;
      cyc_n(5);
      check_pads("C2", "after the free-running stream");
      rd_ck("C2", A_GPIO_OUT, 32'hFFFF_FFFF, sh_out, "gpio_out after the stream (masked writes only)");
      ck("C2", (sh_out & ~m) === 32'h0, $sformatf("model wrote outside the mask: 0x%08h", sh_out & ~m));
      // ---- triggered ----
      wr(A_GPIO_DOUT_CTRL, 32'h2);
      wr(A_GPIO_DOUT_CTRL, 32'h3);
      cyc_n(20);
      ck("C3", out_req === 1'b0, "triggered mode: request without a trigger");
      h0 = n_out_hs;
      dma_out_on = 1'b1;
      for (k = 0; k < 3; k = k + 1) begin
        dout_pulse;
        t = 0;
        while (n_out_hs < h0 + k + 1 && t < 100) begin @(posedge clk_apb); t = t + 1; end
        cyc_n(5);
      end
      ck("C3", n_out_hs == h0 + 3, $sformatf("triggered mode: %0d handshakes for 3 triggers", n_out_hs - h0));
      // ---- missed trigger ----
      dma_out_on = 1'b0;
      wr(A_GPIO_SRAW, 32'h80);
      dout_pulse; cyc_n(3); dout_pulse; cyc_n(3);
      rd(A_GPIO_SRAW, v);
      ck("C4", v[7] === 1'b1, $sformatf("second trigger while pending: gpio_sraw 0x%08h, dout_mis expected", v));
      dma_out_on = 1'b1; cyc_n(30); dma_out_on = 1'b0;
      wr(A_GPIO_DOUT_CTRL, 32'h0); wr(A_GPIO_SRAW, 32'h80);
    end else begin
      wr(A_GPIO_DOUT_CTRL, 32'h1); cyc_n(10);
      ck("C1", out_req === 1'b0, "output DMA absent: request high");
      ck("C2", 1'b1, "not applicable: PARA_DOUT_EN = 0"); ck("C3", 1'b1, "not applicable"); ck("C4", 1'b1, "not applicable");
      wr(A_GPIO_DOUT_CTRL, 32'h0);
    end
    // ---- pin DMA ----
    if (P_PDMA_NUM >= 1 && N >= 4) begin
      pad_set(2, 1'b0); pad_set(3, 1'b1); settle;
      wr(A_GPIO_EVT_EN, 32'h0C);
      wr(A_GPIO_INT_BOTH, 32'h0C);
      wr(A_GPIO_PDMA_CTRL_0, {25'h0, 5'd2, 1'b0, 1'b1});
      if (P_PDMA_NUM >= 2) wr(A_GPIO_PDMA_CTRL_1, {25'h0, 5'd3, 1'b1, 1'b1});
      dma_pin_dly = 1; dma_pin_on = 2'b11; n_pin_hs0 = 0; n_pin_hs1 = 0;
      pinreq_rise_cyc[0] = -1;
      pad_set(2, 1'b1); settle; cyc_n(5);
      ck("C5", n_pin_hs0 == 1 && pinreq_rise_cyc[0] == evt_rise_cyc[2] + 1 || (P_EVT_EN == 0 && n_pin_hs0 == 1),
         $sformatf("pin 2 rising: %0d handshakes, request cycle %0d, event cycle %0d", n_pin_hs0, pinreq_rise_cyc[0], evt_rise_cyc[2]));
      pad_set(2, 1'b0); settle; cyc_n(5);
      ck("C5", n_pin_hs0 == 1, $sformatf("pin 2 falling edge raised channel 0 (rising selected): %0d handshakes", n_pin_hs0));
      if (P_PDMA_NUM >= 2) begin
        pad_set(3, 1'b0); settle; cyc_n(5);
        ck("C5", n_pin_hs1 == 1, $sformatf("pin 3 falling: channel 1 handshakes %0d", n_pin_hs1));
        pad_set(3, 1'b1); settle; cyc_n(5);
        ck("C5", n_pin_hs1 == 1, "pin 3 rising raised channel 1 (falling selected)");
      end
      // miss: slow acknowledge
      wr(A_GPIO_SRAW, 32'h60);
      dma_pin_dly = 300;
      pad_set(2, 1'b1); settle;
      pad_set(2, 1'b0); settle;
      pad_set(2, 1'b1); settle;
      rd(A_GPIO_SRAW, v);
      ck("C6", v[6:5] === 2'b01, $sformatf("edge while channel 0 pending: gpio_sraw 0x%08h, only pd0_miss expected", v));
      t = 0; while (pin_req[0] === 1'b1 && t < 600) begin @(posedge clk_apb); t = t + 1; end
      if (P_PDMA_NUM >= 2) begin
        // same on channel 1 (falling edge of pin 3)
        cyc_n(10); wr(A_GPIO_SRAW, 32'h60);
        pad_set(3, 1'b0); settle;
        rd(A_GPIO_SRAW, v);
        ck("C6", v[6:5] === 2'b00 && pin_req === 2'b10, $sformatf("first edge of channel 1: gpio_sraw 0x%08h requests %b, no miss expected", v, pin_req));
        pad_set(3, 1'b1); settle;
        pad_set(3, 1'b0); settle;
        rd(A_GPIO_SRAW, v);
        ck("C6", v[6:5] === 2'b10, $sformatf("edge while channel 1 pending: gpio_sraw 0x%08h, only pd1_miss expected", v));
        t = 0; while (pin_req[1] === 1'b1 && t < 600) begin @(posedge clk_apb); t = t + 1; end
      end
      dma_pin_dly = 0; cyc_n(10);
      wr(A_GPIO_PDMA_CTRL_0, 32'h0); wr(A_GPIO_PDMA_CTRL_1, 32'h0);
      wr(A_GPIO_SRAW, 32'h60);
      dma_pin_on = 2'b00;
    end else begin
      ck("C5", pin_req === 2'b00, "pin DMA absent: request high"); ck("C6", 1'b1, "not applicable: PARA_PDMA_NUM = 0");
    end
    ck("C7", (P_DOUT_EN == 0 || u_spec_chk.hit[1] > 0) && (P_PDMA_NUM == 0 || u_spec_chk.hit[2] > 0),
       $sformatf("SVA-001a hits: out %0d, pin0 %0d", u_spec_chk.hit[1], u_spec_chk.hit[2]));
  end
endtask
