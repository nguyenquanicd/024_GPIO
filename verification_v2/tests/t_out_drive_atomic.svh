// ============================================================================
// Testcase t_out_drive_atomic  (TC-02)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-02, P1. Output data path with atomic set/clear/toggle and masked writes, open-drain drive with an external pull-up and readback of the resulting pad level through both readback paths. Target defects: read-modify-write in the merge, a set touching other pins, open-drain driving high, wrong pad latency, readback without synchronizer latency. |
// | Specification trace and setup | TEST-002, TEST-003 (readback part), REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-003, REQ-FUNC-004, OP-001, OP-002, OP-003, WF-001, WF-003, 11.2.2, 11.2.5. All configurations. Pin 0 open-drain with pull-up; every pin an output. |
// | Software / transaction sequence | I03 preset gpio_out, I04 gpio_od pin 0, I05 gpio_oe all pins; 40 random operations (set, clear, toggle, direct write, masked gpio_dout_data with random gpio_dout_mask, od change) each followed by pad, gpio_out and gpio_in checks; timed single writes for latency; release the pads (M105) and read external levels with gpio_sync_en = 1 and 0. |
// | Verification method | Reference model tb_model.svh (OP-001/OP-002) updated from the BFM write responses; check_pads(); APB reads; SVA-002 continuous open-drain assertion; cycle-exact sampling after the write completion edge. |
// | Check inventory | C1 pads = OP-001 model after every operation (REQ-FUNC-001/003), deadline 3 cycles after the write. C2 gpio_out = OP-002 model (REQ-FUNC-002), read after the operation. C3 gpio_in = pad level (pull-up for released open-drain) (REQ-FUNC-004), read 6 cycles after. C4 atomic write: o_pad_out unchanged right after the completion edge, changed 1 cycle later (10.3 cycle s + 4, WF-003). C5 direct gpio_oe write: o_pad_oe unchanged in the PREADY cycle and changed at the completion edge (10.3 cycle s + 3, WF-001). C6 readback latency: direct path (sync = 0) shows a new pad level in a read issued right after the change, synchronized path does not (OP-003: 1 vs 3 cycles); both show it 6 cycles later. C7 open-drain pin never driven high (SVA-002 hits > 0, REQ-FUNC-003). |
// | Replay and evidence | python scripts/run_tb.py run --test t_out_drive_atomic --cfg CFG-FULL --branch synthesis --seed 1 --vcd |
// ============================================================================
task automatic t_out_drive_atomic;
  integer k, op, i;
  reg [31:0] d, m, v, old_out;
  begin
    test_begin("t_out_drive_atomic");
    spec_require(5);
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7");
    init_clear;
    wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0);
    pull_up[0] = 1'b1;
    // I03..I05
    wr(A_GPIO_OUT, 32'h0);
    wr(A_GPIO_OD, 32'h0000_0001);
    wr(A_GPIO_OE, PINMASK);
    cyc_n(3);
    check_pads("C1", "after I05");
    for (k = 0; k < 40; k = k + 1) begin
      op = rnd(0, 5);
      d = rnd32(0) & PINMASK;
      case (op)
        0: wr(A_GPIO_OUT_SET, d);
        1: wr(A_GPIO_OUT_CLR, d);
        2: wr(A_GPIO_OUT_TGL, d);
        3: wr(A_GPIO_OUT, d);
        4: begin m = rnd32(0); wr(A_GPIO_DOUT_MASK, m); wr(A_GPIO_DOUT_DATA, d); end
        5: wr(A_GPIO_OD, d | 32'h1);
      endcase
      cyc_n(3);
      check_pads("C1", $sformatf("operation %0d (type %0d, data 0x%08h)", k, op, d));
      rd_ck("C2", A_GPIO_OUT, 32'hFFFF_FFFF, sh_out, "gpio_out after an atomic/masked write (OP-002)");
      cyc_n(4);
      rd_ck("C3", A_GPIO_IN, PINMASK, pads_exp(0), "gpio_in after the pads settled (REQ-FUNC-004)");
    end
    // C4: atomic set timing (WF-003)
    wr(A_GPIO_OD, 32'h0); wr(A_GPIO_OUT, 32'h0); cyc_n(3);
    apb_idle_min = 0; apb_idle_max = 0;
    wr(A_GPIO_OUT_SET, 32'h1);           // returns right after the completion edge
    #0.1;
    ck("C4", pad_out[0] === 1'b0, "o_pad_out[0] changed at the completion edge of an atomic set (WF-003: 1 cycle later)");
    @(posedge clk_apb); #0.1;
    ck("C4", pad_out[0] === 1'b1, "o_pad_out[0] not set 1 cycle after the completion edge (WF-003)");
    // C5: direct gpio_oe write (WF-001)
    fork
      wr(A_GPIO_OE, 32'h0);
      begin
        wait (pready === 1'b1);
        #0.1;
        ck("C5", pad_oe[0] === 1'b1, "o_pad_oe[0] changed before the completion edge of a gpio_oe write (WF-001)");
      end
    join
    #0.1;
    ck("C5", pad_oe[0] === 1'b0, "o_pad_oe[0] did not follow gpio_oe at the completion edge (WF-001)");
    apb_idle_min = 0; apb_idle_max = 2;
    // C6: readback latency of the two paths (OP-003), pins released (M105)
    cyc_n(4);
    if (N >= 2) begin
      wr(A_GPIO_SYNC_EN, 32'hFFFF_FFFE);      // pin 0 direct, pin 1 synchronized
      pad_set(0, 1'b0); pad_set(1, 1'b0); cyc_n(6);
      @(posedge clk_apb); #0.3;
      pad_set(0, 1'b1); pad_set(1, 1'b1);
      rd(A_GPIO_IN, v);
      ck("C6", v[0] === 1'b1, "direct readback (sync=0) does not show the pad level after 1 cycle (OP-003)");
      ck("C6", v[1] === 1'b0, "synchronized readback shows the pad level before 3 cycles (OP-003)");
      cyc_n(6);
      rd(A_GPIO_IN, v);
      ck("C6", v[1:0] === 2'b11, $sformatf("gpio_in[1:0] = %b 6 cycles after the change", v[1:0]));
    end else begin
      wr(A_GPIO_SYNC_EN, 32'h0);
      pad_set(0, 1'b0); cyc_n(6);
      @(posedge clk_apb); #0.3;
      pad_set(0, 1'b1);
      rd(A_GPIO_IN, v);
      ck("C6", v[0] === 1'b1, "direct readback (sync=0) does not show the pad level after 1 cycle (OP-003)");
      wr(A_GPIO_SYNC_EN, 32'hFFFF_FFFF);
      pad_set(0, 1'b0); cyc_n(6);
      @(posedge clk_apb); #0.3;
      pad_set(0, 1'b1);
      rd(A_GPIO_IN, v);
      ck("C6", v[0] === 1'b0, "synchronized readback shows the pad level before 3 cycles (OP-003)");
    end
    wr(A_GPIO_SYNC_EN, 32'hFFFF_FFFF);
    ck("C7", u_spec_chk.hit[5] > 0, $sformatf("SVA-002 open-drain assertion fired %0d times", u_spec_chk.hit[5]));
  end
endtask
