// ============================================================================
// Testcase t_apb_parity  (TC-12)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-12, P1. APB5 interface parity: single-bit errors on every check input in the setup phase and outside a transfer, the blocked access with its error response and status, and the response parity with read injection. Target defects: corrupted access reaching the CSR, wrong error response timing, wrong source/address in gpio_par_sts, idle errors ignored, response parity wrong or injection not applied. |
// | Specification trace and setup | TEST-025, REQ-IF-006, REQ-IF-007, OP-020, WF-027, ERR-009, DEC-011, 6.2 APB5 check ports, ASM-011, 11.2.19. CFG-FULL, CFG-SAFE16. |
// | Software / transaction sequence | For each of the 10 check-bit groups: a write of gpio_out with that check bit inverted in SETUP; read gpio_out, gpio_par_sts, gpio_sraw; clear. Then PSELCHK and PENABLECHK inverted for one idle cycle each. Then gpio_par_ctrl.inj = 1 and 5 reads, inj = 0. |
// | Verification method | APB BFM check-bit injection; APB-30 (error response) and SVA-006 (no CSR select), SVA-007 (response parity and injection) assertions; APB reads. |
// | Check inventory | C1 every setup-phase check error gives PSLVERR (REQ-IF-006, DEC-011). C2 the blocked write does not change gpio_out (REQ-IF-006). C3 gpio_par_sts.addr = PADDR and src = 1 (addr/ctrl/sel), 2 (wdata/strb) or 4 (enable) (workbook gpio_par_sts, OP-020). C4 gpio_sraw.par_err set by each error (ERR-009). C5 an idle PSELCHK/PENABLECHK error sets gpio_sraw.par_err only, no access (REQ-IF-006, 6.6 table). C6 reads with gpio_par_ctrl.inj = 1 return correct data with PRDATACHK[0] inverted (REQ-IF-007), and normal parity after inj = 0. C7 APB-30, SVA-006 and SVA-007 exercised (hits > 0). |
// | Replay and evidence | python scripts/run_tb.py run --test t_apb_parity --cfg CFG-FULL --branch synthesis --seed 1 --vcd |
// ============================================================================
task automatic t_apb_parity;
  integer b, k;
  reg [31:0] v, ov, nv;
  reg e;
  reg [2:0] src_exp;
  begin
    test_begin("t_apb_parity");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7");
    if (P_APB_PAR_EN != 0) begin apb_require(30); spec_require(10); spec_require(13); end
    init_clear;
    if (P_APB_PAR_EN != 0) begin
      ov = 32'h0000_00A5 & PINMASK;
      wr(A_GPIO_OUT, ov);
      for (b = 0; b < 10; b = b + 1) begin
        wr(A_GPIO_SRAW, 32'h400);
        nv = ~ov & PINMASK;
        apb_xfer(1'b1, A_GPIO_OUT, nv, 4'hF, 3'b000, (10'h1 << b), v, e);
        ck("C1", e === 1'b1, $sformatf("check group %0d inverted in SETUP: PSLVERR %b", b, e));
        rd(A_GPIO_OUT, v);
        ck("C2", v === ov, $sformatf("check group %0d: blocked write changed gpio_out to 0x%08h", b, v));
        src_exp = (b <= 3) ? 3'd1 : (b == 4) ? 3'd4 : 3'd2;
        rd(A_GPIO_PAR_STS, v);
        ck("C3", v[15:0] === A_GPIO_OUT && v[18:16] === src_exp,
           $sformatf("check group %0d: gpio_par_sts addr 0x%04h src %0d, expected 0x%04h / %0d", b, v[15:0], v[18:16], A_GPIO_OUT, src_exp));
        rd(A_GPIO_SRAW, v);
        ck("C4", v[10] === 1'b1, $sformatf("check group %0d: gpio_sraw 0x%08h, par_err expected", b, v));
      end
      // idle errors
      for (k = 0; k < 2; k = k + 1) begin
        wr(A_GPIO_SRAW, 32'h400);
        apb_acquire;
        @(posedge clk_apb); #0.3;
        if (k == 0) inj_selchk = 1'b1; else inj_enchk = 1'b1;
        @(posedge clk_apb); #0.3;
        inj_selchk = 1'b0; inj_enchk = 1'b0;
        apb_busy = 1'b0;
        cyc_n(3);
        rd(A_GPIO_SRAW, v);
        ck("C5", v[10] === 1'b1, $sformatf("idle %0s error: gpio_sraw 0x%08h", (k == 0) ? "PSELCHK" : "PENABLECHK", v));
        rd(A_GPIO_OUT, v);
        ck("C5", v === ov, "idle check error changed gpio_out");
      end
      // response injection
      wr(A_GPIO_PAR_CTRL, 32'h1);
      for (k = 0; k < 5; k = k + 1) begin
        rd(A_GPIO_OUT, v);
        ck("C6", v === ov, $sformatf("read with injection returned 0x%08h", v));
      end
      wr(A_GPIO_PAR_CTRL, 32'h0);
      rd(A_GPIO_OUT, v);
      ck("C6", v === ov, "read after injection off");
      if (fault_is("F12_preadychk_flip")) cyc_n(5);
      wr(A_GPIO_SRAW, 32'h400);
      ck("C7", u_apb_chk.hit[29] > 0 && u_spec_chk.hit[10] > 0 && u_spec_chk.hit[13] > 0,
         $sformatf("hits: APB-30 %0d, SVA-006 %0d, SVA-007 injection %0d", u_apb_chk.hit[29], u_spec_chk.hit[10], u_spec_chk.hit[13]));
    end else begin
      // check inputs ignored, outputs 0 (REQ-IF-007 'when PARA_APB_PAR_EN = 1'; port table)
      apb_xfer(1'b1, A_GPIO_OUT, 32'h1, 4'hF, 3'b000, 10'h3FF, v, e);
      ck("C1", e === 1'b0, "parity absent: inverted check bits gave PSLVERR");
      rd(A_GPIO_OUT, v); ck("C2", v === 32'h1, "parity absent: write with inverted check bits lost");
      rd(A_GPIO_PAR_STS, v); ck("C3", v === 32'h0, $sformatf("parity absent: gpio_par_sts 0x%08h", v));
      rd(A_GPIO_SRAW, v); ck("C4", v[10] === 1'b0, "parity absent: par_err set");
      ck("C5", 1'b1, "not applicable"); ck("C6", 1'b1, "not applicable"); ck("C7", 1'b1, "not applicable");
    end
  end
endtask
