// ============================================================================
// Testcase t_upset_recovery  (TC-18)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-18, P2. Flipped flops and the scan bypass: one flipped bit in each protected register is reported by the configuration check, a requester state machine in its unused code returns to normal service, the scan mode bypasses the reset synchronizers. Target defects: a register outside the check, an error reported again after the clear, a requester that hangs, a reset that needs a clock in scan mode. |
// | Specification trace and setup | TEST-026 (forced flop flip), REQ-FUNC-026, OP-021, DEC-016, ERR-010, REQ-FUNC-017..019, REQ-IF-002, REQ-DFT-001 (7.3). CFG-FULL, CFG-SAFE16, CFG-ALL32. |
// | Software / transaction sequence | Zero in the eight protected registers, check on; for each register flip its bit 0 by a deposit (tb_deposit.svh), read gpio_sraw, clear, read, rewrite the register. Check off, flip gpio_oe, read. For each requester present: load state 2'b11 while idle, then one normal request. Clocks stopped: reset asserted and released with scan mode 0 and 1. |
// | Verification method | APB reads of gpio_sraw; handshake counters of the DMA responders; probes of the two synchronized resets (REQ-DFT-001 has no port effect). |
// | Check inventory | C1 a flipped bit in each of the eight protected registers sets gpio_sraw.cfg_err (REQ-FUNC-026, TEST-026). C2 after the clear cfg_err stays 0 with the flipped value still in place (one report per change, DEC-016). C3 with the check off a flip is not reported (REQ-FUNC-026). C4 a requester loaded with the unused state raises no request and serves the next event with one handshake (REQ-IF-002, REQ-FUNC-018, REQ-FUNC-019). C5 with stopped clocks both resets assert and stay asserted after the release in functional mode (REQ-RESET-001). C6 in scan mode both follow the release without a clock (REQ-DFT-001). |
// | Replay and evidence | python scripts/run_tb.py run --test t_upset_recovery --cfg CFG-ALL32 --branch synthesis --seed 1 |
// ============================================================================
task automatic t_upset_recovery;
  integer k, h, s;
  reg [31:0] v;
  reg [15:0] a;
  begin
    test_begin("t_upset_recovery");
    ck_decl("C5"); ck_decl("C6");
    if (P_CFG_CHK_EN != 0) begin ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); end
    if (P_DOUT_EN != 0 || P_PDMA_NUM != 0 || P_CAP_EN != 0) ck_decl("C4");
    init_clear;
    for (k = 0; k < N; k = k + 1) pad_set(k, 1'b0);
    // ---- protected registers ----
    if (P_CFG_CHK_EN != 0) begin
      wr(A_GPIO_OE, 32'h0); wr(A_GPIO_OD, 32'h0); wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0);
      wr(A_GPIO_SAFE_EN, 32'h0); wr(A_GPIO_SAFE_OE, 32'h0); wr(A_GPIO_SAFE_VAL, 32'h0); wr(A_GPIO_SAFE_CTRL, 32'h0);
      wr(A_GPIO_CCHK_CTRL, 32'h1);
      cyc_n(10); wr(A_GPIO_SRAW, 32'hFFF);
      for (k = 2; k <= 9; k = k + 1) begin
        a = (k == 2) ? A_GPIO_OD : (k == 3) ? A_GPIO_ALT_SEL0 : (k == 4) ? A_GPIO_ALT_SEL1 :
            (k == 5) ? A_GPIO_SAFE_EN : (k == 6) ? A_GPIO_SAFE_OE : (k == 7) ? A_GPIO_SAFE_VAL :
            (k == 8) ? A_GPIO_SAFE_CTRL : A_GPIO_OE;
        if ((k != 4 || N > 16) && (k < 5 || k == 9 || P_SAFE_EN != 0) && ((k != 3 && k != 4) || P_ALT_NUM != 0)) begin
          rd(A_GPIO_SRAW, v);
          ck("C2", v[11] === 1'b0, $sformatf("before the flip in 0x%04h: gpio_sraw 0x%08h", a, v));
          if (!fault_is("F18_flip_not_applied") || k != 6) dep(k, 1);
          cyc_n(3);
          rd(A_GPIO_SRAW, v);
          ck("C1", v[11] === 1'b1, $sformatf("flip of bit 0 in register 0x%04h: gpio_sraw 0x%08h, cfg_err expected", a, v));
          wr(A_GPIO_SRAW, 32'h800); cyc_n(10);
          rd(A_GPIO_SRAW, v);
          ck("C2", v[11] === 1'b0, $sformatf("after the clear, flipped value still in 0x%04h: gpio_sraw 0x%08h", a, v));
          wr(a, 32'h0); cyc_n(8);
        end
      end
      wr(A_GPIO_CCHK_CTRL, 32'h0);
      dep(8'd9, 1); cyc_n(3);
      rd(A_GPIO_SRAW, v);
      ck("C3", v[11] === 1'b0, $sformatf("check off: flip in gpio_oe reported, gpio_sraw 0x%08h", v));
      wr(A_GPIO_OE, 32'h0);
    end
    // ---- requesters ----
    if (P_DOUT_EN != 0) begin
      for (k = 0; k < 256; k = k + 1) dout_tx[k] = rnd32(0);
      dma_out_on = 1'b1; dma_dmin = 0; dma_dmax = 2;
      wr(A_GPIO_DOUT_CTRL, 32'h3); cyc_n(4);
      h = n_out_hs;
      dep(8'd11, 3); cyc_n(4);
      ck("C4", out_req === 1'b0 && n_out_hs == h, "output DMA: request after the upset without a trigger");
      dout_pulse; cyc_n(40);
      ck("C4", n_out_hs == h + 1, $sformatf("output DMA after the upset: %0d handshakes for one trigger", n_out_hs - h));
      dma_out_on = 1'b0; wr(A_GPIO_DOUT_CTRL, 32'h0);
    end
    if (P_PDMA_NUM != 0) begin
      dma_pin_dly = 1; dma_pin_on = 2'b11;
      wr(A_GPIO_PDMA_CTRL_0, 32'h1);
      if (P_PDMA_NUM >= 2) wr(A_GPIO_PDMA_CTRL_1, {25'h0, 5'd1, 2'b01});
      settle;
      for (k = 0; k < P_PDMA_NUM; k = k + 1) begin
        h = (k == 0) ? n_pin_hs0 : n_pin_hs1;
        dep(12 + k, 3); cyc_n(4);
        ck("C4", pin_req === 2'b00, $sformatf("pin DMA %0d: request after the upset without an edge", k));
        pad_set(k, 1'b1); settle; cyc_n(20);
        s = (k == 0) ? n_pin_hs0 : n_pin_hs1;
        ck("C4", s == h + 1, $sformatf("pin DMA %0d after the upset: %0d handshakes for one edge", k, s - h));
        pad_set(k, 1'b0); settle;
      end
      wr(A_GPIO_PDMA_CTRL_0, 32'h0); wr(A_GPIO_PDMA_CTRL_1, 32'h0); dma_pin_on = 2'b00;
    end
    if (P_CAP_EN != 0) begin
      dep(8'd10, 3); cyc_n(4);
      ck("C4", cap_req === 1'b0, "capture DMA: request after the upset with an empty FIFO");
    end
    // ---- scan bypass of the reset synchronizers, clocks stopped ----
    for (s = 0; s < 2; s = s + 1) begin
      cyc_n(4); tb_ready = 1'b0;
      apb_run = 1'b0; aon_run = 1'b0; #(3 * T_AON);
      scan_mode = s;
      #1 rst_n_apb = 1'b0; rst_n_aon = 1'b0; model_reset;
      #5 ck("C5", probe_rst_apb === 1'b0 && probe_rst_aon === 1'b0, $sformatf("scan mode %0d: resets not asserted", s));
      rst_n_apb = 1'b1; rst_n_aon = 1'b1;
      #5 ck(s ? "C6" : "C5", probe_rst_apb === s[0] && probe_rst_aon === s[0],
            $sformatf("scan mode %0d, no clock after the release: APB reset %b AON reset %b", s, probe_rst_apb, probe_rst_aon));
      scan_mode = 1'b0;
      apb_run = 1'b1; aon_run = 1'b1;
      reset_dut(1'b1, 1'b1);
    end
    rd(A_GPIO_VERSION, v);
    ck("C5", v === 32'h0002_0000, $sformatf("after the scan sequence: version 0x%08h", v));
  end
endtask
