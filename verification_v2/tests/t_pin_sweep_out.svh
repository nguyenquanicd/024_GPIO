// ============================================================================
// Testcase t_pin_sweep_out  (TC-16)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-16, P1. Output side and protection of every pin, one pin or bit at a time: atomic writes, alternate selection, safe state, loopback check, lock key bits, locked fields, parity error address. Target defects: a pin without its logic, two pins crossed, a key bit not compared, a locked field of one pin writable, an address bit not captured. |
// | Specification trace and setup | TEST-002, TEST-014, TEST-020, TEST-023, TEST-024, TEST-025, REQ-FUNC-002, REQ-FUNC-020..025, REQ-IF-006, OP-019, ERR-005. CFG-FULL, CFG-SAFE16, CFG-MCU32. |
// | Software / transaction sequence | For each bit: gpio_out_set, tgl, tgl, clr from 0; clr and set from all ones. For each pin, with random gpio_od: alternate codes 1..3; safe state enabled on this pin only with a request; pad stuck against the driven level for 40 cycles while all other pads are stuck for 6 cycles. Lock: key with one inverted bit, for all 32 bits; then all pins locked and one bit changed in each protected register. Parity: blocked reads with a walking address bit. One read with PPROT[2] = 1. |
// | Verification method | Pad and lock model of tb_model.svh (check_pads, check_alt_in); pad stuck-at injection; APB reads. |
// | Check inventory | C1 gpio_out and the pads follow each single-bit set, toggle and clear, other bits unchanged (REQ-FUNC-002). C2 the pad source and the alternate inputs follow the code of the selected pin only (REQ-FUNC-021, REQ-FUNC-022). C3 the safe request overrides only the enabled pin, and the pads return after it (REQ-FUNC-023). C4 only the pin with the long mismatch is reported (REQ-FUNC-025). C5 a key with one wrong bit does not arm: nothing is locked, lck_viol is set (REQ-FUNC-020, ERR-005). C6 with all pins locked a change of one bit of gpio_oe, gpio_od, gpio_alt_sel0/1, gpio_safe_en/oe/val is undone and sets lck_viol (REQ-FUNC-020, ERR-005). C7 a blocked access loads its address and source into gpio_par_sts (REQ-IF-006). C8 an access with PPROT[2] = 1 is accepted (11.4: only PPROT[1] is checked). |
// | Replay and evidence | python scripts/run_tb.py run --test t_pin_sweep_out --cfg CFG-SAFE16 --branch synthesis --seed 1 |
// ============================================================================
task automatic sweep_alt(input integer p, input [1:0] code);
  begin
    wr(A_GPIO_ALT_SEL0, (p < 16) ? ({30'h0, code} << (2 * p)) : 32'h0);
    wr(A_GPIO_ALT_SEL1, (p < 16) ? 32'h0 : ({30'h0, code} << (2 * (p - 16))));
  end
endtask

// change bits x of a locked register: the value must stay and lck_viol must be set
task automatic sweep_locked(input [15:0] a, input [31:0] x, input [31:0] m);
  reg [31:0] v0, v, s;
  begin
    rd(a, v0);
    wr(A_GPIO_SRAW, 32'h10);
    wr(a, v0 ^ x);
    cyc_n(3);
    rd(a, v); rd(A_GPIO_SRAW, s);
    ck("C6", ((v ^ v0) & m) === 32'h0 && s[4] === 1'b1,
       $sformatf("locked 0x%04h: bits 0x%08h changed, 0x%08h -> 0x%08h, gpio_sraw 0x%08h", a, x, v0, v, s));
  end
endtask

task automatic t_pin_sweep_out;
  integer p, k;
  reg [31:0] v, s, b;
  reg e;
  begin
    test_begin("t_pin_sweep_out");
    ck_decl("C1"); ck_decl("C8");
    if (P_ALT_NUM != 0) ck_decl("C2");
    if (P_SAFE_EN != 0) ck_decl("C3");
    if (P_OCHK_EN != 0) ck_decl("C4");
    if (P_LOCK_EN != 0) begin ck_decl("C5"); ck_decl("C6"); end
    if (P_APB_PAR_EN != 0) ck_decl("C7");
    init_clear;
    wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0);
    wr(A_GPIO_OD, 32'h0); wr(A_GPIO_OUT, 32'h0); wr(A_GPIO_OE, PINMASK);
    // ---- atomic writes ----
    for (p = 0; p < 32; p = p + 1) begin
      b = 32'h1 << p;
      for (k = 0; k < 6; k = k + 1) begin
        case (k)
          0: wr(A_GPIO_OUT_SET, b);
          1, 2: wr(A_GPIO_OUT_TGL, b);
          3: wr(A_GPIO_OUT_CLR, b);
          4: begin wr(A_GPIO_OUT, 32'hFFFF_FFFF); wr(A_GPIO_OUT_CLR, b); end
          default: wr(A_GPIO_OUT_SET, b);
        endcase
        cyc_n(3);
        rd(A_GPIO_OUT, v);
        ck("C1", (v & PINMASK) === (sh_out & PINMASK), $sformatf("bit %0d step %0d: gpio_out 0x%08h, expected 0x%08h", p, k, v, sh_out));
        check_pads("C1", $sformatf("bit %0d step %0d", p, k));
      end
      wr(A_GPIO_OUT, 32'h0);
    end
    wr(A_GPIO_OUT_CLR, 32'h0); cyc_n(3);
    rd(A_GPIO_OUT, v);
    ck("C1", (v & PINMASK) === 32'h0, $sformatf("clear write of 0: gpio_out 0x%08h", v));
    // ---- alternate functions ----
    if (P_ALT_NUM != 0) begin
      for (k = 0; k < N; k = k + 1) pad_set(k, rnd(0, 1));
      for (p = 0; p < N; p = p + 1) for (k = 1; k < 4; k = k + 1) begin
        v = rnd32(0);
        wr(A_GPIO_OUT, v & PINMASK); wr(A_GPIO_ALT_IDLE, rnd32(0) & PINMASK);
        wr(A_GPIO_OD, rnd32(0) & PINMASK);        // the drive type acts on the GPIO source only
        // both sources drive the opposite level of gpio_out, then no source drives this pin
        alt0_out = ~v; alt1_out = ~v; alt0_oe = 32'hFFFF_FFFF; alt1_oe = 32'hFFFF_FFFF;
        sweep_alt(p, k); cyc_n(6);
        check_pads("C2", $sformatf("pin %0d code %0d", p, k));
        check_alt_in("C2", $sformatf("pin %0d code %0d", p, k));
        alt0_oe[p] = 1'b0; alt1_oe[p] = 1'b0; cyc_n(1);
        check_pads("C2", $sformatf("pin %0d code %0d, alternate output off", p, k));
        check_alt_in("C2", $sformatf("pin %0d code %0d, alternate output off", p, k));
      end
      wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0); wr(A_GPIO_OD, 32'h0);
    end
    // ---- safe state ----
    if (P_SAFE_EN != 0) begin
      wr(A_GPIO_SAFE_CTRL, 32'h0);
      for (p = 0; p < N; p = p + 1) begin
        v = rnd32(0) & PINMASK;
        wr(A_GPIO_OUT, v); wr(A_GPIO_SAFE_VAL, ~v & PINMASK); wr(A_GPIO_SAFE_OE, PINMASK);
        wr(A_GPIO_OD, rnd32(0) & PINMASK);
        wr(A_GPIO_SAFE_EN, 32'h1 << p);
        cyc_n(3);
        @(posedge clk_apb); #0.3; safe_req = 1'b1;
        cyc_n(SYNC + 3);
        check_pads("C3", $sformatf("safe request, pin %0d enabled", p));
        @(posedge clk_apb); #0.3; safe_req = 1'b0;
        cyc_n(SYNC + 3);
        check_pads("C3", $sformatf("safe request released, pin %0d enabled", p));
      end
      wr(A_GPIO_SAFE_EN, 32'h0); wr(A_GPIO_OD, 32'h0); wr(A_GPIO_SRAW, 32'h100);
    end
    // ---- loopback check: len = 15, presc = 0 ----
    if (P_OCHK_EN != 0) begin
      wr(A_GPIO_OCHK_CFG, {20'h0, 4'd15, 8'd0});
      wr(A_GPIO_OCHK_EN, 32'hFFFF_FFFF);
      for (p = 0; p < N; p = p + 1) begin
        wr(A_GPIO_OUT, p[0] ? PINMASK : 32'h0);
        cyc_n(20);
        wr(A_GPIO_OCHK_STS, 32'hFFFF_FFFF);
        stuck_val = p[0] ? 32'h0 : 32'hFFFF_FFFF;
        stuck_en = PINMASK;
        cyc_n(6);
        stuck_en = 32'h1 << p;
        cyc_n(34);
        stuck_en = 32'h0;
        cyc_n(SYNC + 4);
        rd(A_GPIO_OCHK_STS, v);
        ck("C4", v === (32'h1 << p), $sformatf("pin %0d stuck for 40 cycles, others for 6: gpio_ochk_sts 0x%08h", p, v));
      end
      wr(A_GPIO_OCHK_EN, 32'h0); wr(A_GPIO_OCHK_STS, 32'hFFFF_FFFF); wr(A_GPIO_SRAW, 32'h200);
    end
    // ---- parity error address and source ----
    if (P_APB_PAR_EN != 0) begin
      for (k = 0; k < 17; k = k + 1) begin
        b = (k == 16) ? 32'h0 : (32'h1 << k);
        apb_xfer(1'b1, ~b[15:0], 32'h0, 4'hF, 3'b000, 10'h020, v, e);      // write data check bit
        rd(A_GPIO_PAR_STS, v);
        ck("C7", e === 1'b1 && v[15:0] === ~b[15:0] && v[18:16] === 3'd2, $sformatf("blocked write 0x%04h: err %b gpio_par_sts 0x%08h", ~b[15:0], e, v));
        apb_xfer(1'b0, b[15:0], 32'h0, 4'h0, 3'b000, 10'h001, v, e);       // address check bit
        rd(A_GPIO_PAR_STS, v);
        ck("C7", e === 1'b1 && v[15:0] === b[15:0] && v[18:16] === 3'd1, $sformatf("blocked read 0x%04h: err %b gpio_par_sts 0x%08h", b[15:0], e, v));
      end
      wr(A_GPIO_SRAW, 32'h400);
    end
    apb_xfer(1'b0, A_GPIO_VERSION, 32'h0, 4'h0, 3'b100, 10'h0, v, e);
    ck("C8", e === 1'b0 && v === 32'h0002_0000, $sformatf("read with PPROT[2] = 1: err %b data 0x%08h", e, v));
    // ---- lock: key bits, then every protected field (last: only reset releases the lock) ----
    if (P_LOCK_EN != 0) begin
      for (k = 0; k < 32; k = k + 1) begin
        wr(A_GPIO_SRAW, 32'h10);
        wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE ^ (32'h1 << k));
        wr(A_GPIO_LOCK_SET, 32'hFFFF_FFFF);
        rd(A_GPIO_LOCK_STS, v); rd(A_GPIO_SRAW, s);
        ck("C5", v === 32'h0 && s[4] === 1'b1, $sformatf("key with bit %0d inverted: gpio_lock_sts 0x%08h gpio_sraw 0x%08h", k, v, s));
      end
      wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE); wr(A_GPIO_LOCK_SET, 32'hFFFF_FFFF);
      rd(A_GPIO_LOCK_STS, v);
      ck("C6", v === PINMASK, $sformatf("all pins locked: gpio_lock_sts 0x%08h", v));
      for (p = 0; p < N; p = p + 1) begin
        b = 32'h1 << p;
        sweep_locked(A_GPIO_OE, b, PINMASK);
        sweep_locked(A_GPIO_OD, b, PINMASK);
        if (P_ALT_NUM != 0) for (k = 1; k < 3; k = k + 1)
          sweep_locked((p < 16) ? A_GPIO_ALT_SEL0 : A_GPIO_ALT_SEL1, k << (2 * (p % 16)),
                       lk2((p < 16) ? PINMASK[15:0] : PINMASK[31:16]));
        if (P_SAFE_EN != 0) begin
          sweep_locked(A_GPIO_SAFE_EN, b, PINMASK);
          sweep_locked(A_GPIO_SAFE_OE, b, PINMASK);
          sweep_locked(A_GPIO_SAFE_VAL, b, PINMASK);
        end
      end
      check_pads("C6", "after the writes to locked fields");
    end
  end
endtask
