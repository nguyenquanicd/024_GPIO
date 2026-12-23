// ============================================================================
// Testcase t_boot_caps  (TC-13)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-13, P1. Boot pin state through APB reset and its hardware load into the CSR fields, interacting with the per-pin capability masks (interrupt, debounce, counter) and the synchronizer depth. Target defects: pads not at the boot state during reset, glitch at release, fields not loaded, logic present on pins outside a mask, latency not following PARA_SYNC_STAGES. |
// | Specification trace and setup | TEST-021, TEST-022, REQ-PARAM-004, REQ-PARAM-005, REQ-PARAM-006, OP-017, WF-024, PERF-001. CFG-SAFE16 (OE/OUT/OD boot 0xC000/0xC000/0x4000, alt boot 0x5, IRQ 0x00FF, DBNC 0x00FF, CNT 0x000F, SYNC 3) and CFG-FULL (boot 0, masks all ones). |
// | Software / transaction sequence | Random alternate inputs; APB + AON reset with pad checks during reset, at release and after; read the boot fields; irq injection on all pins; rising edges on all pins with det_en = 1; debounce presc = 50, len = 15 on all pins with edges on a pin inside and outside PARA_DBNC_PINS; counting on a pin outside PARA_CNT_PINS; latency of a pin event. |
// | Verification method | Model of OP-017 (model_reset loads the boot values) and exp_pad(); APB reads; o_int_pin timing against lat_lo/lat_hi computed with PARA_SYNC_STAGES. |
// | Check inventory | C1 pads equal the boot state during reset (REQ-PARAM-005, OP-017). C2 gpio_oe/out/od/alt_sel0/alt_sel1 read the boot values after release (REQ-PARAM-005). C3 pads keep the boot state through the release and the hardware load (no glitch: sampled every cycle for 20 cycles) (OP-017, WF-024). C4 injection and pin events set only bits inside PARA_IRQ_PINS (REQ-PARAM-004). C5 a pin outside PARA_DBNC_PINS is not debounced; a pin inside is (REQ-PARAM-004). C6 a pin outside PARA_CNT_PINS does not count (REQ-PARAM-004). C7 pin-event latency inside the PERF-001 window computed with PARA_SYNC_STAGES (REQ-PARAM-006). C8 gpio_hwcfg.sync3 = (PARA_SYNC_STAGES = 3) (REQ-REG-002). |
// | Replay and evidence | python scripts/run_tb.py run --test t_boot_caps --cfg CFG-SAFE16 --branch synthesis --seed 1 --vcd |
// ============================================================================
task automatic t_boot_caps;
  integer k, pi, po, t;
  reg [31:0] v, tog;
  real t0, dt;
  reg ok;
  begin
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7"); ck_decl("C8");
    alt0_out = rnd32(0); alt0_oe = rnd32(0); alt1_out = rnd32(0); alt1_oe = rnd32(0);
    for (k = 0; k < N; k = k + 1) pad_set(k, 1'b0);
    fork
      test_begin("t_boot_caps");
      begin
        #(4.0 * T_AON);
        check_pads("C1", "during APB reset");
        wait (rst_n_apb === 1'b1);
        for (k = 0; k < 20; k = k + 1) begin
          @(posedge clk_apb); #0.2;
          check_pads("C3", $sformatf("cycle %0d after reset release", k));
        end
      end
    join
    rd_ck("C2", A_GPIO_OE,  32'hFFFF_FFFF, P_OE_BOOT & PINMASK,  "gpio_oe boot value");
    rd_ck("C2", A_GPIO_OUT, 32'hFFFF_FFFF, P_OUT_BOOT & PINMASK, "gpio_out boot value");
    rd_ck("C2", A_GPIO_OD,  32'hFFFF_FFFF, P_OD_BOOT & PINMASK,  "gpio_od boot value");
    rd_ck("C2", A_GPIO_ALT_SEL0, 32'hFFFF_FFFF, (P_ALT_NUM != 0) ? (P_ALT_BOOT_LO & lk2(PINMASK[15:0])) : 32'h0, "gpio_alt_sel0 boot value");
    rd_ck("C2", A_GPIO_ALT_SEL1, 32'hFFFF_FFFF, (P_ALT_NUM != 0) ? (P_ALT_BOOT_HI & lk2(PINMASK[31:16])) : 32'h0, "gpio_alt_sel1 boot value");
    rd(A_GPIO_HWCFG, v);
    ck("C8", v[27] === (P_SYNC_STAGES == 3), $sformatf("gpio_hwcfg.sync3 = %b with PARA_SYNC_STAGES = %0d", v[27], P_SYNC_STAGES));
    // the rest uses the pins as inputs
    wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0); wr(A_GPIO_OE, 32'h0);
    init_clear;
    // ---- interrupt mask ----
    wr(A_GPIO_DET_EN, 32'h0);
    wr(A_GPIO_IRQ_INJ, 32'h0); wr(A_GPIO_IRQ_INJ, 32'hFFFF_FFFF); cyc_n(3);
    rd(A_GPIO_IRQ_RAW, v);
    ck("C4", v === IRQ_M, $sformatf("injection on all pins: raw 0x%08h, PARA_IRQ_PINS 0x%08h", v, IRQ_M));
    wr(A_GPIO_IRQ_INJ, 32'h0); wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    wr(A_GPIO_DET_EN, 32'hFFFF_FFFF);
    for (k = 0; k < N; k = k + 1) pad_set(k, 1'b1);
    settle;
    rd(A_GPIO_IRQ_RAW, v);
    ck("C4", v === IRQ_M, $sformatf("rising edges on all pins: raw 0x%08h, PARA_IRQ_PINS 0x%08h", v, IRQ_M));
    for (k = 0; k < N; k = k + 1) pad_set(k, 1'b0);
    settle;
    wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    // ---- latency with PARA_SYNC_STAGES ----
    wr(A_GPIO_IRQ_EN, 32'h1);
    @(posedge clk_aon); #(T_AON * rnd(0, 99) / 100.0);
    t0 = $realtime; pad_set(0, 1'b1);
    wait_ip(0, 400, ok);
    dt = $realtime - t0;
    ck("C7", ok && dt >= lat_lo(0) && dt <= lat_hi(0), $sformatf("pin-event latency %0.1f ns, window [%0.1f, %0.1f] with SYNC = %0d", dt, lat_lo(0), lat_hi(0), SYNC));
    pad_set(0, 1'b0); settle;
    wr(A_GPIO_IRQ_EN, 32'h0); wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    // ---- debounce mask ----
    pi = 0; po = -1;
    for (k = N - 1; k >= 0; k = k - 1) if (!DBNC_M[k] && IRQ_M[k]) po = k;
    if (P_DBNC_EN != 0) begin
      wr(A_GPIO_DBNC_CFG, {4'h0, 4'd15, 4'h0, 20'd50});
      wr(A_GPIO_DBNC_EN, 32'hFFFF_FFFF);
      #(20 * T_AON);
      wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
      pad_set(pi, 1'b1); if (po >= 0) pad_set(po, 1'b1);
      settle; #(20 * T_AON);
      rd(A_GPIO_IRQ_RAW, v);
      ck("C5", v[pi] === 1'b0, $sformatf("pin %0d inside PARA_DBNC_PINS accepted before 765 AON cycles", pi));
      if (po >= 0) ck("C5", v[po] === 1'b1, $sformatf("pin %0d outside PARA_DBNC_PINS was debounced", po));
      else         ck("C5", 1'b1, "every interrupt pin is a debounce pin in this configuration");
      wr(A_GPIO_DBNC_EN, 32'h0);
      pad_set(pi, 1'b0); if (po >= 0) pad_set(po, 1'b0);
      settle; #(20 * T_AON);
    end else ck("C5", 1'b1, "not applicable: PARA_DBNC_EN = 0");
    // ---- counter mask ----
    po = -1;
    for (k = N - 1; k >= 0; k = k - 1) if (!CNT_M[k]) po = k;
    if (P_CNT_EN != 0 && po >= 0) begin
      wr(A_GPIO_CNT_EN, 32'hFFFF_FFFF);
      wr(A_GPIO_ECNT_0 + 4 * po, 32'hFFFF_FFFF);
      pulse_train(po, 3, 1'b1);
      rd(A_GPIO_ECNT_0 + 4 * po, v);
      ck("C6", v === 32'h0, $sformatf("pin %0d outside PARA_CNT_PINS counted %0d", po, v));
      wr(A_GPIO_CNT_EN, 32'h0);
    end else ck("C6", 1'b1, "no pin outside PARA_CNT_PINS or no counter in this configuration");
  end
endtask
