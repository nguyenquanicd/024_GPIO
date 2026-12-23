// ============================================================================
// Testcase t_lock_cfgchk  (TC-09)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-09, P1. Configuration lock (key sequence, violation restore, wrong order, reset release) interacting with the configuration integrity check of the same protected registers. Target defects: locked bit reaching the pad for a cycle, lock without the key, lock surviving reset, restore raising a false integrity error, injection not detected. |
// | Specification trace and setup | TEST-014, TEST-026, REQ-FUNC-020, REQ-FUNC-026, OP-014, OP-021, WF-017, WF-022, WF-028, ERR-005, ERR-010, 11.2.15, 11.2.19, SVA-003. CFG-FULL, CFG-SAFE16. |
// | Software / transaction sequence | gpio_cchk_ctrl.en = 1; gpio_oe = 0x0F, gpio_od = 0x01; M1101 key, M1102 lock_set = 0x03; write gpio_oe = 0xF0 and gpio_od = 0x00 (violations); key, read, lock_set (disarmed); lock_set without key; APB reset; then cchk injection, rewrite, clear; two gpio_od writes, each followed by a forced bit flip at the check input; key, key, lock_set; key, wrong key, lock_set. |
// | Verification method | Model of the lock rule (tb_model.svh); SVA-003 continuous assertion on o_pad_oe of locked pins; APB reads of gpio_oe/gpio_od/gpio_lock_sts/gpio_sraw. |
// | Check inventory | C1 gpio_lock_sts = selected pins after key + lock_set (REQ-FUNC-020). C2 a write changing locked bits leaves them unchanged, unlocked bits written (REQ-FUNC-020, OP-014). C3 gpio_sraw.lck_viol set by the violating write (ERR-005). C4 key followed by another access disarms; lock_set without key locks nothing and sets lck_viol (WF-022, ERR-005). C5 APB reset releases the lock (REQ-FUNC-020). C6 legal writes and lock restores raise no cfg_err (REQ-FUNC-026, TEST-026). C7 cchk injection sets cfg_err; after a rewrite and clear it stays 0 (REQ-FUNC-026, ERR-010). C8 SVA-003 exercised with locked pins (hits > 0). C9 update window of 3 cycles (OP-021, DEC-012, DEC-017): a flip of a gpio_od bit at the check input in the third cycle of the new value is absorbed, a flip in the fourth cycle sets cfg_err (BUG-006). C10 a lock_set directly after a second key write locks its pins without lck_viol; after a key write with a wrong value it locks nothing and sets lck_viol (REQ-FUNC-020, ERR-005). |
// | Replay and evidence | python scripts/run_tb.py run --test t_lock_cfgchk --cfg CFG-FULL --branch synthesis --seed 1 --vcd |
// ============================================================================
task automatic t_lock_cfgchk;
  integer k;
  reg [31:0] v, oe0, od0;
  begin
    test_begin("t_lock_cfgchk");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7"); ck_decl("C8"); ck_decl("C9"); ck_decl("C10");
    if (P_LOCK_EN != 0) spec_require(6);
    init_clear;
    if (P_CFG_CHK_EN != 0) wr(A_GPIO_CCHK_CTRL, 32'h1);
    wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0);   // GPIO source (CFG-SAFE16 boots pins 0..1 on alt 0)
    oe0 = (32'h0F | P_OE_BOOT) & PINMASK; od0 = (32'h01 | P_OD_BOOT) & PINMASK;
    wr(A_GPIO_OE, oe0); wr(A_GPIO_OD, od0);
    cyc_n(4);
    wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE);
    wr(A_GPIO_LOCK_SET, 32'h3);
    rd(A_GPIO_LOCK_STS, v);
    ck("C1", v === ((P_LOCK_EN != 0) ? (32'h3 & PINMASK) : 32'h0), $sformatf("gpio_lock_sts after key + set = 0x%08h", v));
    if (fault_is("F09_lock_oe_leak"))  begin f_poe_m[0] = 1'b1; f_poe_v[0] = 1'b0; end   // open-drain locked pin
    if (fault_is("F09b_lock_oe1_leak")) begin f_poe_m[1] = 1'b1; f_poe_v[1] = 1'b0; end  // push-pull locked pin
    wr(A_GPIO_SRAW, 32'h10);
    wr(A_GPIO_OE, 32'hF0 & PINMASK);
    wr(A_GPIO_OD, 32'h0);
    cyc_n(3);
    rd_ck("C2", A_GPIO_OE, PINMASK, sh_oe, "gpio_oe after a write to locked bits");
    rd_ck("C2", A_GPIO_OD, PINMASK, sh_od, "gpio_od after a write to locked bits");
    check_pads("C2", "after violating writes");
    rd(A_GPIO_SRAW, v);
    ck("C3", v[4] === (P_LOCK_EN != 0), $sformatf("violating write: gpio_sraw 0x%08h", v));
    // disarm by another access, and lock_set without the key
    wr(A_GPIO_SRAW, 32'h10);
    wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE);
    rd(A_GPIO_VERSION, v);
    wr(A_GPIO_LOCK_SET, 32'hC);
    rd(A_GPIO_LOCK_STS, v);
    ck("C4", v === ((P_LOCK_EN != 0) ? (32'h3 & PINMASK) : 32'h0), $sformatf("lock_set after a disarming read locked more pins: 0x%08h", v));
    rd(A_GPIO_SRAW, v);
    ck("C4", v[4] === (P_LOCK_EN != 0), $sformatf("lock_set without an armed key: gpio_sraw 0x%08h", v));
    wr(A_GPIO_SRAW, 32'h10);
    if (P_CFG_CHK_EN != 0) begin
      cyc_n(5);
      rd(A_GPIO_SRAW, v);
      ck("C6", v[11] === 1'b0, $sformatf("legal writes and lock restores raised cfg_err: gpio_sraw 0x%08h", v));
    end else ck("C6", 1'b1, "not applicable: PARA_CFG_CHK_EN = 0");
    ck("C8", P_LOCK_EN == 0 || u_spec_chk.hit[6] > 0, $sformatf("SVA-003 hits %0d", u_spec_chk.hit[6]));
    // APB reset releases the lock
    reset_dut(1'b1, 1'b0);
    rd(A_GPIO_LOCK_STS, v);
    ck("C5", v === 32'h0, $sformatf("gpio_lock_sts after APB reset = 0x%08h", v));
    wr(A_GPIO_OE, 32'h0);
    rd_ck("C5", A_GPIO_OE, PINMASK, 32'h0, "gpio_oe writable after APB reset");
    // configuration check injection
    if (P_CFG_CHK_EN != 0) begin
      wr(A_GPIO_CCHK_CTRL, 32'h1);
      wr(A_GPIO_OE, 32'h5 & PINMASK);
      cyc_n(5);
      wr(A_GPIO_SRAW, 32'h800);
      wr(A_GPIO_CCHK_CTRL, 32'h3);
      cyc_n(3);
      rd(A_GPIO_SRAW, v);
      ck("C7", v[11] === 1'b1, $sformatf("cchk injection: gpio_sraw 0x%08h, cfg_err expected", v));
      wr(A_GPIO_CCHK_CTRL, 32'h1);
      wr(A_GPIO_OE, 32'h5 & PINMASK);
      cyc_n(5);
      wr(A_GPIO_SRAW, 32'h800);
      cyc_n(5);
      rd(A_GPIO_SRAW, v);
      ck("C7", v[11] === 1'b0, $sformatf("after rewrite and clear: gpio_sraw 0x%08h", v));
      // update window: wr() returns in cycle 2 of the new value (cycle 1 is the PREADY cycle)
      apb_idle_min = 0; apb_idle_max = 0;
      for (k = 3; k <= 4; k = k + 1) begin
        wr(A_GPIO_OD, 32'h0);
        repeat (k - 2) @(posedge clk_apb);
        #0.1;
        force dut.u_pad.i_reg_od = 1;
        cyc_n(5);
        rd(A_GPIO_SRAW, v);
        ck("C9", v[11] === (k == 4), $sformatf("flip in cycle %0d of the new gpio_od value: gpio_sraw 0x%08h, cfg_err expected %0d", k, v, k == 4));
        release dut.u_pad.i_reg_od;
        cyc_n(5);
        wr(A_GPIO_SRAW, 32'h800);
        rd(A_GPIO_SRAW, v);
        ck("C9", v[11] === 1'b0, $sformatf("after the release and clear: gpio_sraw 0x%08h", v));
      end
      apb_idle_min = 0; apb_idle_max = 2;
      wr(A_GPIO_CCHK_CTRL, 32'h0);
    end else begin
      ck("C7", 1'b1, "not applicable: PARA_CFG_CHK_EN = 0");
      ck("C9", 1'b1, "not applicable: PARA_CFG_CHK_EN = 0");
    end
    // key written twice, then a wrong key after the right one
    wr(A_GPIO_SRAW, 32'h10);
    wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE);
    wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE);
    wr(A_GPIO_LOCK_SET, 32'h4);
    rd(A_GPIO_LOCK_STS, v);
    ck("C10", v === ((P_LOCK_EN != 0) ? (32'h4 & PINMASK) : 32'h0), $sformatf("key, key, lock_set: gpio_lock_sts 0x%08h", v));
    rd(A_GPIO_SRAW, v);
    ck("C10", v[4] === 1'b0, $sformatf("key, key, lock_set: gpio_sraw 0x%08h, no lck_viol expected", v));
    wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE);
    wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFF);
    wr(A_GPIO_LOCK_SET, 32'h8);
    rd(A_GPIO_LOCK_STS, v);
    ck("C10", v === ((P_LOCK_EN != 0) ? (32'h4 & PINMASK) : 32'h0), $sformatf("key, wrong key, lock_set: gpio_lock_sts 0x%08h", v));
    rd(A_GPIO_SRAW, v);
    ck("C10", v[4] === (P_LOCK_EN != 0), $sformatf("key, wrong key, lock_set: gpio_sraw 0x%08h", v));
    f_poe_m = 0;
  end
endtask
