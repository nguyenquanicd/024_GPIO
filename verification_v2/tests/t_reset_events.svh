// ============================================================================
// Testcase t_reset_events  (TC-14)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-14, P1. Reset behavior of both domains with pads held high: no false event before the AON level is valid, AON-only and APB-only resets with the other domain running, first access timing, and quiet interrupt outputs through reset. Target defects: event from the reset level, state lost in the domain that was not reset, wake status cleared by APB reset, interrupt glitch at release, first access refused. |
// | Specification trace and setup | TEST-015, REQ-RESET-001, REQ-RESET-002, 7.3, 11.2.2, M02 event detect ("first valid cycle loads the previous level without an event"), REQ-FUNC-013 (wake status cleared only by gpio_wake_clr or AON reset), DEC-029. All configurations. |
// | Software / transaction sequence | Pads high; both resets; read raw; program both-edge triggers, irq_en, evt_en and gpio_oe; AON-only reset with pads high; read; wake on pin 0 then APB-only reset; read wake status; APB-only reset during a clear, with a new clear directly after it and one after the wait time; manual APB reset with a gpio_version read 4 cycles after release. |
// | Verification method | APB reads; monitor of o_int_gpio/o_int_pin/o_evt_pin over each reset window; INV-001. |
// | Check inventory | C1 after both resets with pads high gpio_irq_raw = 0 and no o_int_pin/o_evt_pin activity (REQ-RESET-002, M02 event detect). C2 AON-only reset with pads high gives no event although both edges are enabled (REQ-RESET-002). C3 APB registers keep their values through an AON-only reset (REQ-RESET-001: domain reset). C4 gpio_wake_sts and o_int_wake survive an APB-only reset (REQ-FUNC-013). C5 APB-only reset returns the APB registers to their reset values (REQ-RESET-001). C6 the first APB access 4 cycles after APB reset release (4 + 2 in the metastable branch, whose reset synchronizer model adds 0 to 2 cycles) completes with OKAY and correct data (7.3). C7 o_int_gpio stays 0 through every reset window (REQ-RESET-002, INV-001). C8 a gpio_wake_clr write in the wait time after an APB-only reset that struck during a clear is ignored: the wake status stays (DEC-029, CDC-004; BUG-009). C9 the first gpio_wake_clr write after the wait time of DEC-029 is accepted. C10 AON-only reset with debounce and wake detection on and pads high gives no event and no wake status (REQ-RESET-002; BUG-013). C11 40 AON-only resets of different length that fall just before an APB edge give no event (REQ-RESET-002; BUG-014; effective in the metastable branch). |
// | Replay and evidence | python scripts/run_tb.py run --test t_reset_events --cfg CFG-FULL --branch metastable --seed 1 |
// ============================================================================
integer rst_gpio_hi = 0;
reg     rst_mon = 1'b0;
always @(posedge clk_apb) if (rst_mon && (int_gpio === 1'b1 || int_pin32 !== 32'h0 || evt_pin32 !== 32'h0)) rst_gpio_hi = rst_gpio_hi + 1;

task automatic t_reset_events;
  integer k;
  reg [31:0] v;
  reg e;
  real t_apb0, t_aon0;
  begin
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7"); ck_decl("C8"); ck_decl("C9"); ck_decl("C10"); ck_decl("C11");
    for (k = 0; k < N; k = k + 1) pad_set(k, 1'b1);
    rst_mon = 1'b1; rst_gpio_hi = 0;
    test_begin("t_reset_events");
    if (fault_is("F14_int_gpio_glitch")) begin f_gpio_m = 1'b1; f_gpio_v = 1'b1; cyc_n(2); f_gpio_m = 1'b0; end
    cyc_n(20);
    rd(A_GPIO_IRQ_RAW, v);
    ck("C1", v === 32'h0 && rst_gpio_hi == 0, $sformatf("after both resets with pads high: raw 0x%08h, %0d cycles of interrupt/event activity", v, rst_gpio_hi));
    ck("C7", rst_gpio_hi == 0, $sformatf("o_int_gpio/o_int_pin/o_evt_pin active for %0d cycles around reset", rst_gpio_hi));
    // program and AON-only reset
    rst_mon = 1'b0;
    wr(A_GPIO_INT_BOTH, 32'hFFFF_FFFF); wr(A_GPIO_IRQ_EN, 32'hFFFF_FFFF); wr(A_GPIO_EVT_EN, 32'hFFFF_FFFF);
    wr(A_GPIO_OE, 32'h0); wr(A_GPIO_OUT, 32'h0000_00A5 & PINMASK);
    wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    cyc_n(5);
    rst_mon = 1'b1; rst_gpio_hi = 0;
    reset_dut(1'b0, 1'b1);
    cyc_n(20);
    rd(A_GPIO_IRQ_RAW, v);
    ck("C2", v === 32'h0 && rst_gpio_hi == 0, $sformatf("AON-only reset with pads high: raw 0x%08h, %0d active cycles", v, rst_gpio_hi));
    ck("C7", rst_gpio_hi == 0, $sformatf("interrupt/event outputs active for %0d cycles around the AON reset", rst_gpio_hi));
    rst_mon = 1'b0;
    rd_ck("C3", A_GPIO_OUT, 32'hFFFF_FFFF, 32'h0000_00A5 & PINMASK, "gpio_out after an AON-only reset");
    rd_ck("C3", A_GPIO_INT_BOTH, 32'hFFFF_FFFF, 32'hFFFF_FFFF, "gpio_int_both after an AON-only reset");
    // AON-only reset with debounce and wake detection on: the pads stay high (BUG-013)
    wr(A_GPIO_DBNC_CFG, 32'h0200_0003); wr(A_GPIO_DBNC_EN, 32'hFFFF_FFFF);
    wr(A_GPIO_WAKE_BOTH, 32'hFFFF_FFFF); wr(A_GPIO_WAKE_EN, 32'hFFFF_FFFF);
    #(20 * T_AON); wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF); cyc_n(5);
    rst_mon = 1'b1; rst_gpio_hi = 0;
    reset_dut(1'b0, 1'b1);
    #(30 * T_AON); @(posedge clk_apb);
    rd(A_GPIO_IRQ_RAW, v);
    ck("C10", v === 32'h0 && rst_gpio_hi == 0, $sformatf("AON-only reset, debounce on, pads high: raw 0x%08h, %0d active cycles", v, rst_gpio_hi));
    rd(A_GPIO_WAKE_STS, v);
    ck("C10", v === 32'h0 && int_wake === 1'b0, $sformatf("AON-only reset, debounce on, pads high: gpio_wake_sts 0x%08h, o_int_wake %b", v, int_wake));
    rst_mon = 1'b0;
    wr(A_GPIO_DBNC_EN, 32'h0); wr(A_GPIO_WAKE_EN, 32'h0); wr(A_GPIO_WAKE_BOTH, 32'h0);
    #(20 * T_AON); wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    // AON-only resets that fall just before an APB edge, with a drifting clock phase and short to long
    // pulses: level and valid flag may arrive one APB cycle apart (BUG-014)
    t_apb0 = T_APB; t_aon0 = T_AON;
    set_clocks(t_apb0, 0.99 * t_aon0);
    rst_mon = 1'b1; rst_gpio_hi = 0;
    for (k = 0; k < 40; k = k + 1) begin
      @(posedge clk_apb); #(0.95 * T_APB); rst_n_aon = 1'b0;
      #((0.3 + rnd(0, 27) / 10.0) * T_AON); rst_n_aon = 1'b1;
      #((3 * SYNC + 6 + 2 * msync_extra) * T_AON + (SYNC + 4) * T_APB);
    end
    rst_mon = 1'b0;
    set_clocks(t_apb0, t_aon0);
    rd(A_GPIO_IRQ_RAW, v);
    ck("C11", v === 32'h0 && rst_gpio_hi == 0, $sformatf("40 AON-only resets next to an APB edge, pads high: raw 0x%08h, %0d active cycles", v, rst_gpio_hi));
    // wake status through an APB-only reset
    if (P_WAKE_EN != 0) begin
      pad_set(0, 1'b0); settle;
      wr(A_GPIO_WAKE_CLR, 32'hFFFF_FFFF); cyc_n(30);
      wr(A_GPIO_WAKE_EN, 32'h1);
      pad_set(0, 1'b1); settle; cyc_n(5);
    end
    reset_dut(1'b1, 1'b0);
    if (P_WAKE_EN != 0) begin
      rd(A_GPIO_WAKE_STS, v);
      ck("C4", v[0] === 1'b1 && int_wake === 1'b1, $sformatf("after an APB-only reset: gpio_wake_sts 0x%08h, o_int_wake %b", v, int_wake));
      // DEC-029: k = 0 clear written in the wait time, k = 1 after it.  The empty clear is in progress at the reset.
      for (k = 0; k < 2; k = k + 1) begin
        wr(A_GPIO_WAKE_CLR, 32'h0);
        @(posedge clk_apb); #0.3; tb_ready = 1'b0; rst_n_apb = 1'b0; model_reset;
        cyc_n(5);
        #0.3; rst_n_apb = 1'b1; chg_cyc = cyc;
        repeat (3 + msync_extra) @(posedge clk_apb);
        tb_ready = 1'b1;
        // from the reset pin: SYNC cycles of each clock for the internal release, then the wait time
        if (k == 1) begin
          #((2 * SYNC + 5 + 2 * msync_extra) * T_AON + (2 * SYNC + 2 + 2 * msync_extra) * T_APB); @(posedge clk_apb);
        end
        apb_idle_max = 0;
        wr(A_GPIO_WAKE_CLR, 32'h1);
        apb_idle_max = 2;
        #((2 * SYNC + 8 + 2 * msync_extra) * T_AON + (2 * SYNC + 8 + 2 * msync_extra) * T_APB); @(posedge clk_apb);
        rd(A_GPIO_WAKE_STS, v);
        if (k == 0) ck("C8", v[0] === 1'b1 && int_wake === 1'b1, $sformatf("clear written in the wait time after an APB-only reset: gpio_wake_sts 0x%08h, o_int_wake %b", v, int_wake));
        else        ck("C9", v[0] === 1'b0 && int_wake === 1'b0, $sformatf("clear written after the wait time: gpio_wake_sts 0x%08h, o_int_wake %b", v, int_wake));
      end
    end else begin
      ck("C8", int_wake === 1'b0, "wake absent: o_int_wake high");
      ck("C9", int_wake === 1'b0, "wake absent: o_int_wake high");
    end
    if (P_WAKE_EN == 0) ck("C4", int_wake === 1'b0, "wake absent: o_int_wake high");
    rd_ck("C5", A_GPIO_OUT, 32'hFFFF_FFFF, P_OUT_BOOT & PINMASK, "gpio_out after an APB-only reset");
    rd_ck("C5", A_GPIO_INT_BOTH, 32'hFFFF_FFFF, 32'h0, "gpio_int_both after an APB-only reset");
    rd_ck("C5", A_GPIO_SYNC_EN, 32'hFFFF_FFFF, 32'hFFFF_FFFF, "gpio_sync_en after an APB-only reset");
    // first access 4 cycles after release
    rst_mon = 1'b1; rst_gpio_hi = 0;
    tb_ready = 1'b0;
    @(posedge clk_apb); #0.3; rst_n_apb = 1'b0; model_reset;
    cyc_n(5);
    #0.3; rst_n_apb = 1'b1; chg_cyc = cyc;
    // metastable branch: the reset synchronizer model adds 0..2 cycles on release
    repeat (3 + msync_extra) @(posedge clk_apb);
    apb_idle_min = 0; apb_idle_max = 0;
    apb_xfer(1'b0, A_GPIO_VERSION, 32'h0, 4'h0, 3'b000, 10'h0, v, e);
    apb_idle_max = 2;
    ck("C6", e === 1'b0 && v === 32'h0002_0000, $sformatf("access starting 4 cycles after release: err %b data 0x%08h", e, v));
    tb_ready = 1'b1;
    cyc_n(20);
    ck("C7", rst_gpio_hi == 0, $sformatf("interrupt/event outputs active for %0d cycles around the APB reset", rst_gpio_hi));
    rst_mon = 1'b0;
  end
endtask
