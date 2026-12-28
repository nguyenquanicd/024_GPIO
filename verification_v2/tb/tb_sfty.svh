// tb_sfty.svh - alarm monitor, safety register access and real faults (PARA_ASIL_TARGET)
// Monitor: the two alarm lines are complementary, and an alarm without a cause is an error in
// every test. A cause is a parity error of the requester, a flipped or loaded configuration, an
// injection into the configuration check, or a detector that the test allows in alm_allow.
reg [11:0]  alm_allow = 12'h0;
reg         par_seen = 1'b0, cfg_seen = 1'b0;
reg         alm_mon_en = 1'b1;
integer     alm_n_mon = 0;
wire [11:0] alm_ok = alm_allow | {par_seen, cfg_seen, 10'h0};
always @(inj_any) if (inj_any) par_seen = 1'b1;
always @(dep_tgl) cfg_seen = 1'b1;
always @(posedge clk_apb) if (psel && pwrite && paddr == A_GPIO_CCHK_CTRL && pwdata[1]) cfg_seen = 1'b1;

// The lines are read at the falling edges, half a cycle after their flops can change.
`ifndef VLSIT_SYNTHESIS
// The two reset synchronizers of a pair hang on one pin with a skew below one clock period
// (integration limit), so their releases are at most one cycle apart.  The library model draws 0 to 2
// extra cycles for each one on its own: when a pair would be two cycles apart, the copy draws again.
function automatic [31:0] rs_next(input [31:0] x);
  reg [31:0] y;
  begin y = x; y = y ^ (y << 13); y = y ^ (y >> 17); y = y ^ (y << 5); rs_next = y; end
endfunction
function automatic [31:0] rs_pair(input [31:0] m, input [31:0] c);
  reg [31:0] x;
  integer em, ec;
  begin
    em = (rs_next(m) >> 7) % 3; x = c; ec = (rs_next(x) >> 7) % 3;
    while (em - ec > 1 || ec - em > 1) begin x = rs_next(x); ec = (rs_next(x) >> 7) % 3; end
    rs_pair = x;
  end
endfunction
`define TB_RS u_rst_sync.gen_sim_msync.sim_rs
`define TB_PAIR(PIN, M, C) always @(negedge PIN) begin #0.01; C.`TB_RS = rs_pair(M.`TB_RS, C.`TB_RS); end
generate
  if (P_ASIL_TARGET != 0) begin : g_rst_pair
    initial begin                                  // first release after power-up
      #0.02;
      dut.gen_sfty.u_dont_touch_rst_sync_apb_r.`TB_RS = rs_pair(dut.u_rst_sync_apb.`TB_RS, dut.gen_sfty.u_dont_touch_rst_sync_apb_r.`TB_RS);
      dut.gen_sfty.u_dont_touch_rst_sync_aon_r.`TB_RS = rs_pair(dut.u_rst_sync_aon.`TB_RS, dut.gen_sfty.u_dont_touch_rst_sync_aon_r.`TB_RS);
      dut.gen_sfty.u_dont_touch_rst_lvl_r.u_rst_sync_hs.`TB_RS = rs_pair(dut.u_rst_lvl.u_rst_sync_hs.`TB_RS, dut.gen_sfty.u_dont_touch_rst_lvl_r.u_rst_sync_hs.`TB_RS);
    end
    `TB_PAIR(rst_n_apb, dut.u_rst_sync_apb, dut.gen_sfty.u_dont_touch_rst_sync_apb_r)
    `TB_PAIR(rst_n_aon, dut.u_rst_sync_aon, dut.gen_sfty.u_dont_touch_rst_sync_aon_r)
    `TB_PAIR(dut.u_rst_lvl.w_rst_n_hs_src, dut.u_rst_lvl.u_rst_sync_hs, dut.gen_sfty.u_dont_touch_rst_lvl_r.u_rst_sync_hs)
  end
endgenerate
`endif

task automatic alarm_mon;
  begin
    if (rst_n_apb === 1'b1 && rst_n_aon === 1'b1 && alm_mon_en) begin
      alm_n_mon = alm_n_mon + 1;
      if (alarm_p !== ~alarm_n) tb_err($sformatf("alarm lines not complementary: p %b n %b", alarm_p, alarm_n));
      if (alarm_p !== 1'b0 && (P_ASIL_TARGET == 0 || alm_ok == 12'h0)) begin
        tb_err($sformatf("alarm without a cause: p %b, gpio_sfty_sts 0x%03h", alarm_p, probe_alarm_sts));
        alm_mon_en = 1'b0;            // one report per run
      end
      if ((probe_alarm_sts & ~alm_ok) !== 12'h0) begin
        tb_err($sformatf("unexpected detector: gpio_sfty_sts 0x%03h, allowed 0x%03h", probe_alarm_sts, alm_ok));
        alm_mon_en = 1'b0;
      end
    end
  end
endtask
always @(negedge clk_apb) alarm_mon;
always @(negedge clk_aon) alarm_mon;

// Real faults inside the DUT: flops held at a wrong value while sf_on = 1. Icarus can force a flop,
// not a net with a continuous driver, so every fault sits at a flop. The names are those of the
// delivered RTL; a level or a configuration without the logic ignores the number.
integer sf_id = 0;
reg     sf_on = 1'b0;
`define TB_SF(ID, PATH, VAL) \
  always @(sf_on) if (sf_on && sf_id == ID) force PATH = VAL; else release PATH;
`ifdef VLSIT_SYNTHESIS
  `define TB_CELL2 gen_sync2.gen_rn.u_dont_touch_sync2ff.reg_chain
  `define TB_CELL3 gen_sync3.gen_rn.u_dont_touch_sync3ff.reg_chain
  `define TB_RCELL2 u_rst_sync.gen_sync2.u_dont_touch_sync2ff.reg_chain
  `define TB_RCELL3 u_rst_sync.gen_sync3.u_dont_touch_sync3ff.reg_chain
`else
  `define TB_CELL2 gen_sim_msync.sim_ch
  `define TB_CELL3 gen_sim_msync.sim_ch
  `define TB_RCELL2 u_rst_sync.gen_sim_msync.sim_cur
  `define TB_RCELL3 u_rst_sync.gen_sim_msync.sim_cur
`endif
`ifndef TB_NETLIST
generate
  if (P_ASIL_TARGET != 0) begin : g_sf
    `TB_SF(0, dut.u_core.u_csr.reg_gpio_out_out, 32'h1)                         // output flop, main logic
    `TB_SF(1, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_out_out, 32'h1)   // output flop, copy
    if (P_DBNC_EN != 0 && P_DBNC_PINS[0]) begin : g_db                          // always-on level of pin 0, main logic
      `TB_SF(2, dut.u_aon.gen_dbnc.gen_pin[0].gen_cnt.reg_lvl_dbnc, 1'b1)
    end else begin : g_ndb
      `TB_SF(2, dut.u_aon.reg_lvl_flt, {N{1'b1}})
    end
    if (P_WAKE_EN != 0) begin : g_wk
      `TB_SF(3, dut.gen_sfty.u_dont_touch_aon_r.gen_wake.reg_wake_sts, {N{1'b1}})   // wake status, copy
    end
    if (SYNC == 2) begin : g_c2
      `TB_SF(4, dut.u_rst_sync_apb.`TB_RCELL2, 2'b00)                           // reset synchronizers, main logic
      `TB_SF(5, dut.u_rst_sync_aon.`TB_RCELL2, 2'b00)
      `TB_SF(10, dut.gen_sfty.u_dont_touch_rst_sync_apb_r.`TB_RCELL2, 2'b00)    // reset synchronizers of the copies
      `TB_SF(11, dut.gen_sfty.u_dont_touch_rst_sync_aon_r.`TB_RCELL2, 2'b00)
      `TB_SF(6, dut.u_sync_apb.gen_bit[0].u_sync.`TB_CELL2, 2'b11)              // one synchronizer of pin 0
      `TB_SF(7, dut.u_sync_lvl.gen_bit[0].u_sync.`TB_CELL2, 2'b11)
      if (P_WAKE_EN != 0) begin : g_wk2
        `TB_SF(8, dut.gen_sync_wake.u_sync_wake.gen_bit[0].u_sync.`TB_CELL2, 2'b11)
      end
    end else begin : g_c3
      `TB_SF(4, dut.u_rst_sync_apb.`TB_RCELL3, 3'b000)
      `TB_SF(5, dut.u_rst_sync_aon.`TB_RCELL3, 3'b000)
      `TB_SF(10, dut.gen_sfty.u_dont_touch_rst_sync_apb_r.`TB_RCELL3, 3'b000)
      `TB_SF(11, dut.gen_sfty.u_dont_touch_rst_sync_aon_r.`TB_RCELL3, 3'b000)
      `TB_SF(6, dut.u_sync_apb.gen_bit[0].u_sync.`TB_CELL3, 3'b111)
      `TB_SF(7, dut.u_sync_lvl.gen_bit[0].u_sync.`TB_CELL3, 3'b111)
      if (P_WAKE_EN != 0) begin : g_wk3
        `TB_SF(8, dut.gen_sync_wake.u_sync_wake.gen_bit[0].u_sync.`TB_CELL3, 3'b111)
      end
    end
    if (P_ALT_NUM != 0) begin : g_alt
      `TB_SF(9, dut.u_pad.gen_alt.reg_alt_sel, 1)                               // selection of pin 0: function 0
    end
    `TB_SF(12, dut.gen_sfty.u_dcls_core.reg_start_cnt, 4'd0)                    // compare never starts
    `TB_SF(13, dut.u_core.u_ctrl.gen_safe_evt.reg_safe_evt, 1'b1)               // false safe-state event
    // one path of the safe state without its enable bits
    `TB_SF(30, dut.u_core.u_csr.reg_gpio_safe_en_en, 32'h0)
    `TB_SF(31, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_safe_en_en, 32'h0)
  end
  if (P_ASIL_TARGET >= 2) begin : g_sf2
    `TB_SF(21, dut.u_pad.gen_safe.reg_safe_hold, 1'b1)                          // hold flag of the first path
  end
endgenerate
`endif

// key, then one write to a safety register
task automatic sfty_wr(input [15:0] a, input [31:0] d);
  begin wr(A_GPIO_SFTY_KEY, 32'h5AFE_C0DE); wr(a, d); end
endtask
// wait for a level of the alarm lines; t is the time in ns
task automatic wait_alarm(input exp, input real maxns, output ok, output real t);
  real t0;
  begin
    t0 = $realtime;
    while (alarm_p !== exp && $realtime - t0 < maxns) #0.1;
    #0.01;
    ok = (alarm_p === exp) && (alarm_n === ~exp); t = $realtime - t0;
  end
endtask
// clear all alarms and wait for the end of the handshake with CLK-AON
task automatic sfty_clear(output [31:0] s);
  integer k;
  begin
    sfty_wr(A_GPIO_SFTY_CLR, 32'hFFF);
    s = 32'h4_0000; k = 0;
    while ((s[18] || s[11:0] != 0) && k < 60) begin rd(A_GPIO_SFTY_STS, s); k = k + 1; aon_n(1); end
  end
endtask
// longest detection time that the tests accept in ns: filter, two crossings and margin
function automatic real alm_lim(input integer dummy);
  begin alm_lim = (3 * SYNC + 14 + msync_extra) * (T_APB + T_AON); end
endfunction
