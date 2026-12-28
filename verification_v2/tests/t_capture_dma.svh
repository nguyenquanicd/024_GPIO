// ============================================================================
// Testcase t_capture_dma  (TC-07)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-07, P1. Parallel capture (strobe synchronizer, delay pipeline, FIFO) interacting with the capture DMA handshake, the software pop path, and the system error bits. Target defects: words lost, duplicated or reordered, wrong bit slice, request raised while ack high, overflow/pipeline errors not flagged, flush on stop missing. |
// | Specification trace and setup | TEST-011, REQ-FUNC-016, REQ-FUNC-017, REQ-IF-002, REQ-IF-003, OP-011, WF-012, WF-013, WF-014, ERR-001, ERR-002, 11.2.11, SVA-001, SVA-004. CFG-FULL (8-bit, depth 4), CFG-CAM16 (16-bit from pin 8, depth 8). |
// | Software / transaction sequence | M701..M703 with rise = 1 and dly random 0..3; 12 strobes with random data and DMA responder delays 0..5 cycles; DMA off: DEPTH + 2 strobes (overflow), software drain M704; two strobe edges 4 cycles apart (pipeline error); falling-edge strobes; stop with words in the FIFO (flush); a software pop swept in 1-cycle steps over a strobe, first with 2 words stored, then with a full FIFO. |
// | Verification method | Scoreboard: queue of driven data words compared in order with the words the DMA responder reads from gpio_cap_data before each acknowledge; APB reads of gpio_cap_sts/gpio_sraw; SVA-001 (handshake) and SVA-004 (FIFO count) assertions. |
// | Check inventory | C1 DMA words equal the driven gpio_in slice in order, none lost or duplicated (REQ-FUNC-016, REQ-IF-003). C2 o_dma_cap_req rises within 3 + 1 + dly + 1 cycles (+ metastability allowance) of the strobe edge (OP-011, WF-012). C3 strobes on a full FIFO are dropped, full = 1, level = DEPTH, gpio_sraw.cap_ovf = 1 (REQ-FUNC-017, ERR-001). C4 software drain returns the first DEPTH words in order and empty = 1 afterwards (11.2.11 M704). C5 a strobe edge inside the delay pipeline sets cap_err and stores one word (REQ-FUNC-017, ERR-002). C6 rise = 0 captures on the falling edge only (REQ-FUNC-016). C7 en = 0 flushes the FIFO: empty = 1, level = 0, request low (11.2.11). C8 SVA-001 and SVA-004 exercised (hits > 0). C9 a pop at any cycle around a push, the same cycle included, keeps the count and the word order (OP-011, 10.3 read-during-write: both are performed). C10 the same sweep on a full FIFO: the strobe is either stored (level DEPTH, no cap_ovf) or dropped (level DEPTH - 1, cap_ovf = 1), and the stored words stay in order (REQ-FUNC-017, ERR-001). |
// | Replay and evidence | python scripts/run_tb.py run --test t_capture_dma --cfg CFG-CAM16 --branch metastable --seed 2 --vcd |
// ============================================================================
reg [31:0] cap_exp [0:255];
integer    cap_exp_n;
task automatic cap_set_data(input [31:0] d);
  integer i;
  begin for (i = 0; i < P_CAP_W; i = i + 1) pad_set(P_CAP_LSB + i, d[i]); end
endtask
// one strobe edge (rising when edge_rise) with the data stable around it
task automatic cap_one(input [31:0] d, input edge_rise, input record);
  begin
    cap_set_data(d);
    cyc_n(SYNC + 4 + msync_extra);                          // data through the gpio_in synchronizer
    @(posedge clk_apb); #0.3; cap_strb = edge_rise;
    if (record) begin cap_exp[cap_exp_n] = d; cap_exp_n = cap_exp_n + 1; end
    cyc_n(SYNC + 6 + msync_extra);                          // hold data past the delay pipeline
    @(posedge clk_apb); #0.3; cap_strb = ~edge_rise;
    cyc_n(SYNC + 6 + msync_extra);
  end
endtask

task automatic t_capture_dma;
  integer k, dly, t, off, pre, lvl;
  reg [31:0] v, d, cmask, nv_sts;
  real t0;
  begin
    test_begin("t_capture_dma");
    ck_decl("C1"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7");
    if (P_CAP_EN != 0) begin ck_decl("C2"); ck_decl("C8"); ck_decl("C9"); ck_decl("C10"); spec_require(0); spec_require(4); spec_require(7); end
    cmask = (P_CAP_W >= 32) ? 32'hFFFF_FFFF : ((32'h1 << P_CAP_W) - 1);
    init_clear;
    cap_strb = 1'b0;
    for (k = 0; k < N; k = k + 1) pad_set(k, 1'b0);
    if (P_CAP_EN == 0) begin
      wr(A_GPIO_CAP_CTRL, 32'h3);
      cap_one(32'h5A, 1'b1, 1'b0);
      rd(A_GPIO_CAP_STS, v); ck("C1", v === 32'h0, $sformatf("capture absent: gpio_cap_sts 0x%08h", v));
      ck("C3", cap_req === 1'b0, "capture absent: o_dma_cap_req high");
      ck("C4", 1'b1, "not applicable: PARA_CAP_EN = 0");
      ck("C5", 1'b1, "not applicable: PARA_CAP_EN = 0");
      ck("C6", 1'b1, "not applicable: PARA_CAP_EN = 0");
      ck("C7", 1'b1, "not applicable: PARA_CAP_EN = 0");
    end else begin
      // ---- DMA stream ----
      dly = rnd(0, 3);
      wr(A_GPIO_CAP_CTRL, {28'h0, dly[1:0], 2'b10});         // rise = 1, en = 0
      wr(A_GPIO_SRAW, 32'h3);
      wr(A_GPIO_CAP_CTRL, {28'h0, dly[1:0], 2'b11});         // start
      cap_exp_n = 0; cap_rx_n = 0;
      dma_dmin = 0; dma_dmax = 5; dma_cap_on = 1'b1;
      for (k = 0; k < 12; k = k + 1) begin
        d = rnd32(0) & cmask;
        cap_set_data(d);
        cyc_n(SYNC + 4 + msync_extra);
        @(posedge clk_apb); #0.3; cap_strb = 1'b1; t0 = $realtime;
        cap_exp[cap_exp_n] = d; cap_exp_n = cap_exp_n + 1;
        t = 0;
        while (cap_req !== 1'b1 && t < 40) begin @(posedge clk_apb); t = t + 1; end
        // t counts the edges until the request is visible after an edge; the request
        // set at edge k is seen at edge k + 1, hence t - 1 is the edge of the rise.
        // The strobe changes 0.3 ns after an edge, so the first edge that samples it is edge 1.
        ck("C2", cap_req === 1'b1 && (t - 1) <= 3 + 1 + dly + 1 + (SYNC - 2) + msync_extra,
           $sformatf("o_dma_cap_req rose at edge %0d after the strobe edge, limit %0d (OP-011 3 + 1 + dly to the write, +1 to the request; dly %0d)", t - 1, 5 + dly + (SYNC - 2) + msync_extra, dly));
        cyc_n(4);
        @(posedge clk_apb); #0.3; cap_strb = 1'b0;
        cyc_n(SYNC + 6 + msync_extra);
      end
      t = 0;
      while ((cap_rx_n < cap_exp_n) && t < 200) begin @(posedge clk_apb); t = t + 1; end
      cyc_n(10);
      ck("C1", cap_rx_n == cap_exp_n, $sformatf("DMA read %0d words, %0d strobes", cap_rx_n, cap_exp_n));
      for (k = 0; k < cap_exp_n && k < cap_rx_n; k = k + 1)
        ck("C1", cap_rx[k] === cap_exp[k], $sformatf("word %0d: DMA read 0x%08h, expected 0x%08h", k, cap_rx[k], cap_exp[k]));
      dma_cap_on = 1'b0;
      // ---- overflow and software drain ----
      cap_exp_n = 0;
      wr(A_GPIO_SRAW, 32'h3);
      for (k = 0; k < P_CAP_DEPTH + 2; k = k + 1) cap_one(rnd32(0) & cmask, 1'b1, 1'b1);
      rd(A_GPIO_CAP_STS, v);
      ck("C3", v[2] === 1'b1 && v[7:3] === P_CAP_DEPTH && v[1] === 1'b0,
         $sformatf("after %0d strobes without DMA: gpio_cap_sts 0x%08h (full, level %0d expected)", P_CAP_DEPTH + 2, v, P_CAP_DEPTH));
      rd(A_GPIO_SRAW, v);
      ck("C3", v[0] === 1'b1, $sformatf("overflow: gpio_sraw 0x%08h, cap_ovf expected", v));
      for (k = 0; k < P_CAP_DEPTH; k = k + 1) begin
        rd(A_GPIO_CAP_DATA, v);
        ck("C4", v === cap_exp[k], $sformatf("software drain word %0d: 0x%08h, expected 0x%08h", k, v, cap_exp[k]));
        wr(A_GPIO_CAP_POP, 32'h1);
      end
      cyc_n(2);
      rd(A_GPIO_CAP_STS, v);
      ck("C4", v[1] === 1'b1 && v[7:3] === 0, $sformatf("after the drain: gpio_cap_sts 0x%08h", v));
      // ---- pipeline error ----
      wr(A_GPIO_CAP_CTRL, {28'h0, 2'd3, 2'b11});
      wr(A_GPIO_SRAW, 32'h3);
      d = rnd32(0) & cmask;
      cap_set_data(d);
      cyc_n(SYNC + 4 + msync_extra);
      // phases of 2 APB cycles (minimum of the port table): rising edges 4 cycles apart
      @(posedge clk_apb); #0.3; cap_strb = 1'b1;
      repeat (2) @(posedge clk_apb); #0.3; cap_strb = 1'b0;
      repeat (2) @(posedge clk_apb); #0.3; cap_strb = 1'b1;
      cyc_n(SYNC + 10 + msync_extra);
      @(posedge clk_apb); #0.3; cap_strb = 1'b0;
      cyc_n(SYNC + 6 + msync_extra);
      rd(A_GPIO_SRAW, v);
      rd(A_GPIO_CAP_STS, nv_sts);
      // metastable branch: the synchronizer may stretch the spacing to 5 = 2 + dly (WF-019, both captured)
      ck("C5", (v[1] === 1'b1 && nv_sts[7:3] === 1) || (msync_extra > 0 && v[1] === 1'b0 && nv_sts[7:3] === 2),
         $sformatf("second edge 4 cycles after the first with dly = 3: gpio_sraw 0x%08h (cap_err expected), FIFO level %0d (1 expected)", v, nv_sts[7:3]));
      rd(A_GPIO_CAP_DATA, v);
      ck("C5", v === d, $sformatf("pipeline error: stored word 0x%08h, expected 0x%08h", v, d));
      wr(A_GPIO_CAP_POP, 32'h1);
      if (nv_sts[7:3] == 2) wr(A_GPIO_CAP_POP, 32'h1);
      // ---- falling edge ----
      wr(A_GPIO_CAP_CTRL, 32'h0);
      wr(A_GPIO_CAP_CTRL, 32'h1);                              // rise = 0, dly = 0, en = 1
      cap_strb = 1'b0;
      d = rnd32(0) & cmask;
      cap_set_data(d);
      cyc_n(SYNC + 4 + msync_extra);
      @(posedge clk_apb); #0.3; cap_strb = 1'b1;                // rising: no capture
      cyc_n(SYNC + 8 + msync_extra);
      rd(A_GPIO_CAP_STS, v);
      ck("C6", v[1] === 1'b1, $sformatf("rise = 0: rising strobe edge captured (gpio_cap_sts 0x%08h)", v));
      @(posedge clk_apb); #0.3; cap_strb = 1'b0;                // falling: capture
      cyc_n(SYNC + 8 + msync_extra);
      rd(A_GPIO_CAP_STS, v);
      ck("C6", v[7:3] === 1, $sformatf("rise = 0: falling edge gave FIFO level %0d", v[7:3]));
      rd(A_GPIO_CAP_DATA, v);
      ck("C6", v === d, $sformatf("falling-edge capture 0x%08h, expected 0x%08h", v, d));
      // ---- flush on stop ----
      cap_one(rnd32(0) & cmask, 1'b0, 1'b0);
      wr(A_GPIO_CAP_CTRL, 32'h0);
      cyc_n(3);
      rd(A_GPIO_CAP_STS, v);
      ck("C7", v[1] === 1'b1 && v[7:3] === 0 && cap_req === 1'b0, $sformatf("after en = 0: gpio_cap_sts 0x%08h, o_dma_cap_req %b", v, cap_req));
      ck("C8", u_spec_chk.hit[0] > 0 && u_spec_chk.hit[7] > 0,
         $sformatf("SVA-001a cap hits %0d, SVA-004 hits %0d", u_spec_chk.hit[0], u_spec_chk.hit[7]));
      wr(A_GPIO_SRAW, 32'h3);
      // ---- pop against push: the strobe is fixed, the pop moves one cycle per step ----
      apb_idle_min = 0; apb_idle_max = 0;
      for (pre = 2; pre <= P_CAP_DEPTH; pre = pre + P_CAP_DEPTH - 2)
        for (off = 0; off < 12 + msync_extra; off = off + 1) begin
          cap_strb = 1'b0;
          wr(A_GPIO_CAP_CTRL, 32'h0);                           // flush
          cyc_n(SYNC + 4 + msync_extra);
          wr(A_GPIO_CAP_CTRL, 32'h3);                           // rise = 1, dly = 0, en = 1
          wr(A_GPIO_SRAW, 32'h3);
          cap_exp_n = 0;
          for (k = 0; k < pre; k = k + 1) cap_one(rnd32(0) & cmask, 1'b1, 1'b1);
          cap_exp[pre] = rnd32(0) & cmask;
          cap_set_data(cap_exp[pre]);
          cyc_n(SYNC + 4 + msync_extra);
          @(posedge clk_apb); #0.3; cap_strb = 1'b1;
          repeat (off) @(posedge clk_apb);
          wr(A_GPIO_CAP_POP, 32'h1);
          cyc_n(SYNC + 10 + msync_extra);
          rd(A_GPIO_CAP_STS, v); rd(A_GPIO_SRAW, nv_sts);
          lvl = v[7:3];
          if (pre < P_CAP_DEPTH)
            ck("C9", lvl == pre && nv_sts[1:0] === 2'b00,
               $sformatf("pop %0d cycles after the strobe, %0d words before: level %0d, gpio_sraw 0x%08h", off, pre, lvl, nv_sts));
          else
            ck("C10", (lvl == pre && nv_sts[1:0] === 2'b00) || (lvl == pre - 1 && nv_sts[1:0] === 2'b01),
               $sformatf("pop %0d cycles after the strobe, FIFO full before: level %0d, gpio_sraw 0x%08h", off, lvl, nv_sts));
          for (k = 0; k < lvl && k < pre; k = k + 1) begin
            rd(A_GPIO_CAP_DATA, v);
            ck((pre < P_CAP_DEPTH) ? "C9" : "C10", v === cap_exp[k + 1],
               $sformatf("pop %0d cycles after the strobe: word %0d reads 0x%08h, expected 0x%08h", off, k, v, cap_exp[k + 1]));
            wr(A_GPIO_CAP_POP, 32'h1);
          end
        end
      apb_idle_min = 0; apb_idle_max = 2;
      cap_strb = 1'b0;
      wr(A_GPIO_CAP_CTRL, 32'h0);
      wr(A_GPIO_SRAW, 32'h3);
    end
  end
endtask
