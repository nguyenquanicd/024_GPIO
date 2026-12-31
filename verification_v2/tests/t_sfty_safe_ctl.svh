// ============================================================================
// Testcase t_sfty_safe_ctl  (TC-30)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-30, P1. Single upsets and stuck flops in the control of the safe state and in the clear ready flag. Target defects: safe level latched without a request and without an alarm, latched safe level lost without an alarm, wake clear lost by one upset. |
// | Specification trace and setup | SM-11, SM-13; REQ-FUNC-024, REQ-FUNC-034; DEC-048, DEC-049. CFG-ASILB, CFG-ASILD, CFG-ASILD32, CFG-ASILB1; synthesis branch and metastable branch. |
// | Software / transaction sequence | Pins driven at the inverse of their safe level. Flip each flop of each request synchronizer with the latch on and off; flip each hold flag without a request and while the safe level is latched; hold each request synchronizer at 0 and at 1; one request of SYNC + 1 cycles with each synchronizer held at 0; flip each flop of the clear ready flag at 24 times before a write of gpio_wake_clr. |
// | Verification method | Deposits and forces at the flops, pads against the driven values, APB reads, alarm lines. |
// | Check inventory | C1 a flip in a request synchronizer with the latch on changes nothing, or an alarm comes. C2 the same with the latch off, with the safe-state event. C3 a flipped hold flag raises the alarm safe_dup. C4 a stuck request synchronizer raises the alarm safe_dup. C5 a request is latched, or an alarm comes, with one synchronizer held at 0. C6 a wake clear works, or an alarm comes, after an upset of the ready flag. |
// | Replay and evidence | python scripts/run_tb.py run --test t_sfty_safe_ctl --cfg CFG-ASILB --branch synthesis --seed 1 --vcd |
// ============================================================================
`ifndef TB_NETLIST
// one upset: the flop gets the inverted value between two edges and runs on by its own logic
integer   fl_id = 0;
reg [3:0] fl_mask = 4'h0;
reg [3:0] fl_new;
event     fl_ev;
`define TB_FL(ID, PATH) \
  always @(fl_ev) if (fl_id == ID) begin fl_new = PATH ^ fl_mask; force PATH = fl_new; release PATH; end
// synchronizer ID held at 0 (sf_id = 40 + ID) or at 1 (sf_id = 50 + ID); one process for each force
`define TB_STUCK(ID, PATH, W) \
  always @(sf_on) if (sf_on && (sf_id == 40 + ID || sf_id == 50 + ID)) force PATH = {W{sf_id >= 50}}; else release PATH;
generate
  if (P_ASIL_TARGET != 0) begin : g_fl
    if (SYNC == 2) begin : g_s2
      `TB_FL(1, dut.u_pad.gen_safe.u_sync_safe.`TB_CELL2)
      `TB_STUCK(1, dut.u_pad.gen_safe.u_sync_safe.`TB_CELL2, 2)
    end else begin : g_s3
      `TB_FL(1, dut.u_pad.gen_safe.u_sync_safe.`TB_CELL3)
      `TB_STUCK(1, dut.u_pad.gen_safe.u_sync_safe.`TB_CELL3, 3)
    end
    `TB_FL(4, dut.u_pad.gen_safe.reg_safe_hold)
`ifndef TB_PRE_FIX
    if (SYNC == 2) begin : g_r2
      `TB_FL(2, dut.u_pad.gen_safe2.u_dont_touch_sync_safe_r.`TB_CELL2)
      `TB_FL(3, dut.u_pad.gen_safe2.u_dont_touch_sync_safe_v.`TB_CELL2)
      `TB_STUCK(2, dut.u_pad.gen_safe2.u_dont_touch_sync_safe_r.`TB_CELL2, 2)
      `TB_STUCK(3, dut.u_pad.gen_safe2.u_dont_touch_sync_safe_v.`TB_CELL2, 2)
    end else begin : g_r3
      `TB_FL(2, dut.u_pad.gen_safe2.u_dont_touch_sync_safe_r.`TB_CELL3)
      `TB_FL(3, dut.u_pad.gen_safe2.u_dont_touch_sync_safe_v.`TB_CELL3)
      `TB_STUCK(2, dut.u_pad.gen_safe2.u_dont_touch_sync_safe_r.`TB_CELL3, 3)
      `TB_STUCK(3, dut.u_pad.gen_safe2.u_dont_touch_sync_safe_v.`TB_CELL3, 3)
    end
    `TB_FL(5, dut.u_pad.gen_safe2.reg_hold2)
`endif
    if (P_WAKE_EN != 0) begin : g_rdy
`ifdef TB_PRE_FIX
      `TB_FL(6, dut.u_aon.gen_wake.reg_rdy_dly)
`else
      `TB_FL(6, dut.u_aon.gen_wake.gen_rdy2.reg_rdy_dly)
      `TB_FL(7, dut.u_aon.gen_wake.gen_rdy2.reg_rdy)
      `TB_FL(8, dut.u_aon.gen_wake.gen_rdy2.reg_rdy_n)
`endif
    end
  end
endgenerate
`ifdef TB_PRE_FIX
localparam integer SC_PATHS = 1;                                 // only the paths that both versions of the RTL have
localparam integer SC_RDY_W = 4;
localparam integer SC_RDY_IDS = 6;
`else
localparam integer SC_PATHS = 3;
localparam integer SC_RDY_W = 3;
localparam integer SC_RDY_IDS = 8;
`endif

task automatic sc_flip(input integer id, input [3:0] mask);
  begin @(negedge clk_apb); #0.1; fl_id = id; fl_mask = mask; -> fl_ev; #0.01; end
endtask
// back to no request, no hold and no alarm
task automatic sc_idle;
  reg [31:0] v;
  begin
    safe_req = 1'b0; cyc_n(12);
    wr(A_GPIO_SAFE_REL, 32'h1); cyc_n(10);
    if (alarm_p !== 1'b0) begin sfty_clear(v); cyc_n(8); end
    wr(A_GPIO_SRAW, 32'hFFF);
  end
endtask
function automatic sc_drive(input [31:0] o);              // the pads follow the output registers
  begin sc_drive = ((pad_oe32 & PINMASK) === PINMASK) && ((pad_out32 & PINMASK) === o); end
endfunction
function automatic sc_safe(input [31:0] o);               // the pads have their safe level
  begin sc_safe = ((pad_oe32 & PINMASK) === PINMASK) && ((pad_out32 & PINMASK) === (~o & PINMASK)); end
endfunction

task automatic t_sfty_safe_ctl;
  reg [31:0] v, w, o;
  integer p, b, k, n;
  reg ok;
  real t;
  begin
    test_begin("t_sfty_safe_ctl");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5");
    if (P_WAKE_EN != 0) ck_decl("C6");
    init_clear;
    alm_allow = 12'h340;                                  // pad monitor, compare of the paths, loopback check
    o = rnd32(0) & PINMASK;
    wr(A_GPIO_OUT, o); wr(A_GPIO_OE, PINMASK);
    wr(A_GPIO_SAFE_VAL, ~o & PINMASK); wr(A_GPIO_SAFE_OE, PINMASK); wr(A_GPIO_SAFE_EN, PINMASK);
    cyc_n(12);
    // ---- one flip in one request synchronizer: latch on, then off ----
    for (k = 1; k >= 0; k = k - 1) begin
      wr(A_GPIO_SAFE_CTRL, k); sc_idle;
      for (p = 1; p <= SC_PATHS; p = p + 1)
        for (b = 0; b < SYNC; b = b + 1) begin
          sc_flip(p, 4'h1 << b);
          if (k == 1 && p == 1 && b == 0 && fault_is("F31_double_flip")) begin fl_id = 2; -> fl_ev; #0.01; end
          cyc_n(16);
          ok = alarm_p; rd(A_GPIO_SAFE_STS, v); rd(A_GPIO_SRAW, w);
          ck(k ? "C1" : "C2", ok || (sc_drive(o) && v === 32'h0 && !w[8]),
             $sformatf("synchronizer %0d flop %0d: no alarm, gpio_safe_sts 0x%08h, event %b, pads oe 0x%08h out 0x%08h", p, b, v, w[8], pad_oe32, pad_out32));
          sc_idle;
        end
    end
    // ---- one flipped hold flag: without a request, then while the safe level is latched ----
    wr(A_GPIO_SAFE_CTRL, 32'h1);
    for (p = 4; p <= ((SC_PATHS == 3) ? 5 : 4); p = p + 1)
      for (k = 0; k < 2; k = k + 1) begin
        sc_idle;
        if (k == 1) begin
          #0.2; safe_req = 1'b1; cyc_n(12); #0.2; safe_req = 1'b0; cyc_n(12);
          rd(A_GPIO_SAFE_STS, v);
          ck("C3", sc_safe(o) && v !== 32'h0 && alarm_p === 1'b0, $sformatf("request not latched: gpio_safe_sts 0x%08h alarm %b", v, alarm_p));
        end
        sc_flip(p, 4'h1);
        wait_alarm(1'b1, alm_lim(0), ok, t);
        #(4 * T_AON + (SYNC + 4) * T_APB);
        rd(A_GPIO_SFTY_STS, v);
        ck("C3", ok && v[8] && sc_safe(o), $sformatf("hold flag %0d %0s: alarm %b gpio_sfty_sts 0x%08h", p - 3, k ? "lost" : "set", ok, v));
        sc_idle;
      end
    // ---- one stuck synchronizer, and the shortest request with one synchronizer at 0 ----
    for (p = 1; p <= SC_PATHS; p = p + 1)
      for (k = 0; k < 3; k = k + 1) begin
        sc_idle;
        sf_id = ((k == 1) ? 50 : 40) + p; sf_on = 1'b1;
        if (k < 2) begin
          cyc_n(8); #0.2; safe_req = (k == 0); 
          wait_alarm(1'b1, alm_lim(0), ok, t);
          #(4 * T_AON + (SYNC + 4) * T_APB);
          rd(A_GPIO_SFTY_STS, v);
          ck("C4", ok && v[8], $sformatf("synchronizer %0d stuck at %0d: alarm %b gpio_sfty_sts 0x%08h", p, k, ok, v));
        end else begin
          cyc_n(8); #0.2; safe_req = 1'b1; #((SYNC + 1) * T_APB); safe_req = 1'b0; cyc_n(20);
          ck("C5", alarm_p === 1'b1 || sc_safe(o), $sformatf("synchronizer %0d at 0: request not latched, no alarm, pads out 0x%08h", p, pad_out32));
        end
        safe_req = 1'b0; sf_on = 1'b0;
      end
    sc_idle;
    // ---- one flip of the clear ready flag before a wake clear ----
    if (P_WAKE_EN != 0) begin
      alm_allow = 12'h370; n = 0;                         // a slow CLK-AON also shows the flip in the synchronizer checks
      wr(A_GPIO_OE, 32'h0);
      wr(A_GPIO_SAFE_EN, 32'h0);
      wr(A_GPIO_WAKE_FALL, 32'h0); wr(A_GPIO_WAKE_BOTH, 32'h1);
      pad_set(0, 1'b0); aon_n(4 * SYNC + 12);
      wr(A_GPIO_WAKE_CLR, 32'h1); aon_n(4 * SYNC + 12);
      wr(A_GPIO_WAKE_EN, 32'h1); aon_n(2 * SYNC + 6);
      for (p = 6; p <= SC_RDY_IDS; p = p + 1)
        for (b = 0; b < ((p == 6) ? SC_RDY_W : 1); b = b + 1)
          for (k = 0; k < 24; k = k + 1) begin
            pad_set(0, ~ext_val[0]); aon_n(2 * SYNC + 10 + msync_extra);
            rd(A_GPIO_WAKE_STS, v);
            @(negedge clk_aon); #0.1; fl_id = p; fl_mask = 4'h1 << b; -> fl_ev; #0.01;
            #(k * 0.5 * T_APB + 0.03);
            if (!(k == 3 && fault_is("F32_clear_dropped"))) wr(A_GPIO_WAKE_CLR, 32'h1);
            aon_n(3 * SYNC + 10 + msync_extra); cyc_n(2 * SYNC + 4);
            rd(A_GPIO_WAKE_STS, w);
            if (v[0] && w[0] && alarm_p === 1'b0) n = n + 1;
            ck("C6", v[0] && (!w[0] || alarm_p === 1'b1), $sformatf("flop %0d.%0d, delay %0d: gpio_wake_sts %b before and %b after the clear, no alarm", p, b, k, v[0], w[0]));
            if (alarm_p !== 1'b0) sfty_clear(v);
            if (w[0]) begin wr(A_GPIO_WAKE_CLR, 32'h1); aon_n(3 * SYNC + 10); end
          end
      $display("INFO wake clears lost without an alarm: %0d", n);
    end
    alm_allow = 12'h0;
  end
endtask
`else
task automatic t_sfty_safe_ctl; test_begin("t_sfty_safe_ctl"); endtask
`endif
