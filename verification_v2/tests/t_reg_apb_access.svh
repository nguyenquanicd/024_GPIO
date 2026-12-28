// ============================================================================
// Testcase t_reg_apb_access  (TC-01)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-01, P1. Register map, reset values and every APB response case of 11.4 interacting with the static controls i_ctrl_slverr_en / i_ctrl_protect_en and APB reset. Target defects: wrong reset or hwcfg value, error response missing or a register changed by a rejected access, wo fields readable, status bits above PARA_PIN_NUM. Risk: every driver depends on these. |
// | Specification trace and setup | VLSIT-GPIO-SPEC 2.0-draft1: TEST-001, TEST-015 (reset values), REQ-REG-001, REQ-REG-002, REQ-IF-001, REQ-RESET-001, REQ-PARAM-001, REQ-PARAM-002, ERR-006, DEC-001, DEC-003, 11.4, workbook gpio_regs.json. All configurations. Initial state: both resets applied, pads undriven. |
// | Software / transaction sequence | 1 read gpio_version, gpio_hwcfg* ; 2 read every register (reset values); 3 write/read pattern and its inverse on every rw/rwi register, then restore; write wo and ro registers and read back; 4 partial-strobe write, misaligned read/write, unmapped accesses with slverr_en = 1; 5 irq_inj on all 32 pins (bits above N); 6 absent-option stimulus and status reads; 7 APB reset with protect_en = 1: PPROT[1] access; 8 APB reset with slverr_en = 0: partial strobe and misaligned accesses. |
// | Verification method | Register oracle generated from gpio_regs.json (scripts/gen_regmap.py) plus the parameter-derived values of section 8; APB checker gpio_apb_chk (APB-22..APB-27 response rules); per-check comparisons below. |
// | Check inventory | C1 gpio_version = 0x00020001 (REQ-REG-001), trigger read after reset, deadline: first read. C2 hwcfg, hwcfg_irq/dbnc/cnt = parameters (REQ-REG-002, REQ-PARAM-004). C3 every register = workbook reset value or boot/parameter value (REQ-RESET-001, REQ-PARAM-005, OP-017). C4 rw/rwi fields read what was written, reserved bits 0, wo fields read 0, ro constants unchanged by writes (11.4, DEC-001). C5 partial PSTRB write -> PSLVERR, register unchanged (11.4, DEC-003). C6 misaligned access -> PSLVERR, no change (11.4). C7 unmapped aligned address -> OKAY, read 0, write ignored (11.4), gpio_ecnt_i of every absent pin included. C8 PPROT[1]=1 with protect_en -> PSLVERR and no change; PPROT[1]=0 -> OKAY (11.4). C9 slverr_en=0: partial strobe writes only the strobed bytes (DEC-022); misaligned -> OKAY, no match (11.4). C10 one wait state per normal transfer (11.4, REQ-IF-001). C11 irq bits at and above PARA_PIN_NUM and outside PARA_IRQ_PINS stay 0 after injection (REQ-PARAM-001, REQ-PARAM-004). C12 status fields of absent options read 0 after stimulus (REQ-PARAM-002). Every check: failure = mismatch printed with expected value; deadline = the read of the same step. |
// | Replay and evidence | python scripts/run_tb.py run --test t_reg_apb_access --cfg CFG-FULL --branch synthesis --seed 1 [--vcd]; logs/t_reg_apb_access__CFG-FULL__synthesis__s1.log |
// ============================================================================
task automatic t_reg_apb_access;
  integer idx, ei, k;
  reg [15:0] a;
  reg [31:0] wrst, rwm, wom, w1cm, rom, rsvm, v, p, ex, d0;
  reg [8*24-1:0] nm;
  reg e;
  reg [15:0] unm [0:6];
  begin
    test_begin("t_reg_apb_access");
    apb_require(22); apb_require(23); apb_require(24); apb_require(26); apb_require(27);
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6");
    ck_decl("C7"); ck_decl("C8"); ck_decl("C9"); ck_decl("C10"); ck_decl("C11"); ck_decl("C12");

    // ---- 1: identification ----
    rd_ck("C1", A_GPIO_VERSION, 32'hFFFF_FFFF, 32'h0002_0001, "REQ-REG-001 gpio_version");
    ck("C10", apb_last_wait == 1, $sformatf("read took %0d wait states, 11.4 says 1", apb_last_wait));
    rd_ck("C2", A_GPIO_HWCFG,      32'hFFFF_FFFF, hwcfg_exp(0), "REQ-REG-002 gpio_hwcfg");
    rd_ck("C2", A_GPIO_HWCFG_IRQ,  32'hFFFF_FFFF, IRQ_M,  "REQ-PARAM-004 gpio_hwcfg_irq");
    rd_ck("C2", A_GPIO_HWCFG_DBNC, 32'hFFFF_FFFF, reset_exp(A_GPIO_HWCFG_DBNC, 0), "REQ-PARAM-004 gpio_hwcfg_dbnc");
    rd_ck("C2", A_GPIO_HWCFG_CNT,  32'hFFFF_FFFF, reset_exp(A_GPIO_HWCFG_CNT, 0),  "REQ-PARAM-004 gpio_hwcfg_cnt");

    // ---- 2: reset values ----
    for (idx = 0; idx < REGMAP_N; idx = idx + 1) begin
      regmap_get(idx, a, wrst, rwm, wom, w1cm, rom, rsvm, ei, nm);
      if (ei < 0 || ei < N) begin
        rd(a, v);
        ex = reset_exp(a, wrst);
        ck("C3", v === ex, $sformatf("reset value of %0s (0x%04h) = 0x%08h, expected 0x%08h", nm, a, v, ex));
      end
    end

    // ---- 3: write / read back ----
    for (idx = 0; idx < REGMAP_N; idx = idx + 1) begin
      regmap_get(idx, a, wrst, rwm, wom, w1cm, rom, rsvm, ei, nm);
      if (ei >= 0 && ei >= N) begin
        // not a register in this configuration: covered by C7
      end else if (rwm != 0) begin
        p = 32'hA5C3_5A3C ^ (idx * 32'h0101_0107);
        if (a == A_GPIO_SFTY_PIN) wr(A_GPIO_SFTY_KEY, 32'h5AFE_C0DE);   // the key arms the next access
        wr(a, p);
        rd(a, v);
        ck("C4", ((v & rwm) === (p & rwm)) && ((v & rsvm) === 32'h0),
           $sformatf("%0s: wrote 0x%08h read 0x%08h (rw mask 0x%08h, reserved 0x%08h)", nm, p, v, rwm, rsvm));
        if (a == A_GPIO_SFTY_PIN) wr(A_GPIO_SFTY_KEY, 32'h5AFE_C0DE);   // the key arms the next access
        wr(a, ~p);
        rd(a, v);
        ck("C4", ((v & rwm) === (~p & rwm)) && ((v & rsvm) === 32'h0),
           $sformatf("%0s: wrote 0x%08h read 0x%08h", nm, ~p, v));
        if (a == A_GPIO_SFTY_PIN) wr(A_GPIO_SFTY_KEY, 32'h5AFE_C0DE);   // the key arms the next access
        wr(a, wrst & rwm | (reset_exp(a, wrst) & rwm));
      end else if (wom != 0) begin
        p = (a == A_GPIO_LOCK_KEY) ? 32'h1234_5678 : 32'h0000_0000 | (32'h5A5A_A5A5 & wom);
        if (a == A_GPIO_OUT_SET || a == A_GPIO_OUT_CLR || a == A_GPIO_OUT_TGL || a == A_GPIO_DOUT_DATA ||
            a == A_GPIO_LOCK_SET || a == A_GPIO_WAKE_CLR) p = 32'h0000_0001;
        wr(a, p);
        rd(a, v);
        ck("C4", v === 32'h0, $sformatf("wo register %0s reads 0x%08h, 11.4 says 0", nm, v));
      end else if (a == A_GPIO_VERSION || a == A_GPIO_HWCFG || a == A_GPIO_HWCFG_IRQ ||
                   a == A_GPIO_HWCFG_DBNC || a == A_GPIO_HWCFG_CNT) begin
        wr(a, 32'hFFFF_FFFF);
        rd(a, v);
        ck("C4", v === reset_exp(a, wrst), $sformatf("ro register %0s changed by a write: 0x%08h", nm, v));
      end
    end
    wr(A_GPIO_OE, 32'h0); wr(A_GPIO_OUT, 32'h0); wr(A_GPIO_OD, 32'h0);
    wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0);

    // ---- 4: error responses with slverr_en = 1 ----
    wr(A_GPIO_OE, 32'h0000_0003);
    apb_xfer(1'b1, A_GPIO_OE, 32'h0000_00FC, 4'h3, 3'b000, 10'h0, v, e);
    ck("C5", e === 1'b1, "partial PSTRB write gave OKAY, 11.4 / DEC-003 say PSLVERR");
    rd_ck("C5", A_GPIO_OE, 32'hFFFF_FFFF, 32'h0000_0003, "register changed by a rejected partial write");
    apb_xfer(1'b0, A_GPIO_OE + 16'h2, 32'h0, 4'h0, 3'b000, 10'h0, v, e);
    ck("C6", e === 1'b1, "misaligned read gave OKAY, 11.4 says PSLVERR");
    apb_xfer(1'b1, A_GPIO_OE + 16'h1, 32'h0000_00F0, 4'hF, 3'b000, 10'h0, v, e);
    ck("C6", e === 1'b1, "misaligned write gave OKAY, 11.4 says PSLVERR");
    rd_ck("C6", A_GPIO_OE, 32'hFFFF_FFFF, 32'h0000_0003, "register changed by a misaligned write");
    unm[0] = 16'h0034; unm[1] = 16'h0070; unm[2] = 16'h018C; unm[3] = 16'h01FC;
    unm[4] = 16'h0300; unm[5] = 16'hFFFC; unm[6] = (N < 32) ? (16'h0200 + 4 * N) : 16'h0284;
    for (k = 0; k < 7; k = k + 1) begin
      apb_xfer(1'b1, unm[k], 32'hFFFF_FFFF, 4'hF, 3'b000, 10'h0, v, e);
      ck("C7", e === 1'b0, $sformatf("write to unmapped 0x%04h gave PSLVERR", unm[k]));
      apb_xfer(1'b0, unm[k], 32'h0, 4'h0, 3'b000, 10'h0, v, e);
      ck("C7", (e === 1'b0) && (v === 32'h0), $sformatf("read of unmapped 0x%04h: err %b data 0x%08h", unm[k], e, v));
    end
    for (k = N; k < 32; k = k + 1) begin
      apb_xfer(1'b0, A_GPIO_ECNT_0 + 4 * k, 32'h0, 4'h0, 3'b000, 10'h0, v, e);
      ck("C7", (e === 1'b0) && (v === 32'h0), $sformatf("read of gpio_ecnt_%0d of an absent pin: err %b data 0x%08h", k, e, v));
    end
    rd_ck("C7", A_GPIO_OE, 32'hFFFF_FFFF, 32'h0000_0003, "register changed by an unmapped write");
    wr(A_GPIO_OE, 32'h0);

    // ---- 5: pins at and above PARA_PIN_NUM and outside PARA_IRQ_PINS ----
    wr(A_GPIO_DET_EN, 32'h0);
    wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    wr(A_GPIO_IRQ_INJ, 32'h0);
    wr(A_GPIO_IRQ_INJ, 32'hFFFF_FFFF);
    cyc_n(3);
    rd(A_GPIO_IRQ_RAW, v);
    ck("C11", v === IRQ_M, $sformatf("gpio_irq_raw after injection on 32 pins = 0x%08h, expected 0x%08h", v, IRQ_M));
    rd(A_GPIO_IN, v);
    ck("C11", (v & ~PINMASK) === 32'h0, $sformatf("gpio_in bits above PARA_PIN_NUM = 0x%08h", v));
    wr(A_GPIO_IRQ_INJ, 32'h0); wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF); wr(A_GPIO_DET_EN, 32'hFFFF_FFFF);

    // ---- 6: absent options read 0 (or the status of present options above N) ----
    wr(A_GPIO_CAP_CTRL, 32'h3);
    rd(A_GPIO_CAP_STS, v);
    ck("C12", (P_CAP_EN != 0) ? (v[2:0] === 3'b010) : (v === 32'h0), $sformatf("gpio_cap_sts = 0x%08h", v));
    wr(A_GPIO_CAP_CTRL, 32'h0);
    wr(A_GPIO_PM_MASK_0, 32'h0); wr(A_GPIO_PM_CTRL_0, 32'h1); wr(A_GPIO_PM_CTRL_1, 32'h1);
    cyc_n(3);
    rd(A_GPIO_PM_STS, v);
    // AND over an empty mask is a match for a present unit (OP-010); an absent unit reads 0
    ck("C12", (v[1] === 1'b0 || P_PM_NUM >= 2) && (v[0] === 1'b0 || P_PM_NUM >= 1),
       $sformatf("gpio_pm_sts of absent units = 0x%08h (PARA_PM_NUM=%0d)", v, P_PM_NUM));
    wr(A_GPIO_PM_CTRL_0, 32'h0); wr(A_GPIO_PM_CTRL_1, 32'h0);
    wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE); wr(A_GPIO_LOCK_SET, 32'hFFFF_FFFF);
    rd(A_GPIO_LOCK_STS, v);
    ck("C12", v === ((P_LOCK_EN != 0) ? PINMASK : 32'h0), $sformatf("gpio_lock_sts = 0x%08h", v));
    safe_req = 1'b1; cyc_n(SYNC + 4);
    rd(A_GPIO_SAFE_STS, v);
    ck("C12", v[0] === ((P_SAFE_EN != 0) ? 1'b1 : 1'b0), $sformatf("gpio_safe_sts.req = %b (PARA_SAFE_EN=%0d)", v[0], P_SAFE_EN));
    safe_req = 1'b0; cyc_n(SYNC + 4);
    rd(A_GPIO_SRAW, v);
    ck("C12", ((v & ~32'h0000_0FFF) === 32'h0) &&
              (P_SAFE_EN != 0 || v[8] === 1'b0) && (P_LOCK_EN != 0 || v[4] === 1'b0) &&
              (P_CAP_EN != 0 || v[1:0] === 2'b00) && (P_PM_NUM >= 1 || v[2] === 1'b0) &&
              (P_PM_NUM >= 2 || v[3] === 1'b0),
       $sformatf("gpio_sraw bits of absent options = 0x%08h", v));
    rd(A_GPIO_OCHK_STS, v);
    ck("C12", (P_OCHK_EN != 0) || v === 32'h0, $sformatf("gpio_ochk_sts = 0x%08h without the option", v));

    // ---- 7: protection check with i_ctrl_protect_en = 1 ----
    protect_en = 1'b1;
    reset_dut(1'b1, 1'b0);
    apb_xfer(1'b1, A_GPIO_OUT, 32'h0000_0001, 4'hF, 3'b010, 10'h0, v, e);
    ck("C8", e === 1'b1, "PPROT[1]=1 write with protect_en gave OKAY, 11.4 says PSLVERR");
    apb_xfer(1'b0, A_GPIO_VERSION, 32'h0, 4'h0, 3'b010, 10'h0, v, e);
    ck("C8", e === 1'b1, "PPROT[1]=1 read with protect_en gave OKAY");
    rd_ck("C8", A_GPIO_OUT, 32'hFFFF_FFFF, P_OUT_BOOT & PINMASK, "gpio_out changed by a non-secure write");
    apb_xfer(1'b1, A_GPIO_OUT, 32'h0000_0001, 4'hF, 3'b001, 10'h0, v, e);
    ck("C8", e === 1'b0, "PPROT[1]=0 write with protect_en gave PSLVERR");
    rd_ck("C8", A_GPIO_OUT, 32'hFFFF_FFFF, 32'h0000_0001, "secure write did not land");

    // ---- 8: i_ctrl_slverr_en = 0 ----
    protect_en = 1'b0; slverr_en = 1'b0;
    reset_dut(1'b1, 1'b0);
    // gpio_out has 32 stored bits: data in every byte shows which byte lanes were written
    apb_xfer(1'b1, A_GPIO_OUT, 32'h5A3C_C3A5, 4'h1, 3'b000, 10'h0, v, e);
    ck("C9", e === 1'b0, "partial write with slverr_en=0 gave PSLVERR");
    rd_ck("C9", A_GPIO_OUT, 32'hFFFF_FFFF, (P_OUT_BOOT & PINMASK & 32'hFFFF_FF00) | 32'h0000_00A5, "partial write with slverr_en=0 must write only the strobed bytes (11.4, DEC-022)");
    wr(A_GPIO_OUT, 32'h0);
    apb_xfer(1'b1, A_GPIO_OE, 32'h0000_00A5, 4'hF, 3'b000, 10'h0, v, e);
    apb_xfer(1'b0, A_GPIO_OE + 16'h2, 32'h0, 4'h0, 3'b000, 10'h0, v, e);
    ck("C9", (e === 1'b0) && (v === 32'h0), $sformatf("misaligned read with slverr_en=0: err %b data 0x%08h", e, v));
    apb_xfer(1'b1, A_GPIO_OE + 16'h1, 32'h0000_0000, 4'hF, 3'b000, 10'h0, v, e);
    ck("C9", e === 1'b0, "misaligned write with slverr_en=0 gave PSLVERR");
    rd_ck("C9", A_GPIO_OE, 32'hFFFF_FFFF, 32'h0000_00A5, "misaligned write with slverr_en=0 changed a register");
    wr(A_GPIO_OE, 32'h0);
    slverr_en = 1'b1;
    ck("C10", apb_last_wait == 1, $sformatf("write took %0d wait states", apb_last_wait));
  end
endtask
