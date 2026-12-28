// tb_deposit.svh - backdoor load of DUT flops (counter start values, emulated bit upsets)
// A deposit replaces the value of a flop between two clock edges; the flop then runs on by its
// own logic.  Reasons: bit n of a 32-bit event counter needs 2^n events from 0, and a flipped
// flop (REQ-FUNC-026, TEST-026) has no stimulus at the ports.  Every deposit is published on
// dep_id / dep_val / dep_tgl, so scripts/cov_replay.cpp repeats it in the coverage model.
// The table of dep_id and DUT paths exists twice: here and in cov_replay.cpp (dep_tab).
//   1 event counters of all pins    2 gpio_od        3 alt_sel0 pin 0   4 alt_sel1 pin 16
//   5 gpio_safe_en  6 gpio_safe_oe  7 gpio_safe_val  8 gpio_safe_ctrl   9 gpio_oe
//   14 stored parity   15 to 20 lock copies of oe, od, alt_sel, safe_en, safe_oe, safe_val
//   21 lock state       32 to 63 pad selection field of pin 0 to 31
//   10 requester state of the capture DMA, 11 output DMA, 12 and 13 pin DMA channels 0 and 1
reg          dep_tgl = 1'b0;
reg [7:0]    dep_id  = 8'd0;
reg [1023:0] dep_val = 1024'd0;
event        dep_ev;

task automatic dep_now(input [7:0] id, input [1023:0] val);
  begin
    dep_id = id; dep_val = val; dep_tgl = ~dep_tgl;
    -> dep_ev;
    #0.01;
  end
endtask
// between two edges, in a cycle without a register write: the last access ended 8 cycles ago
task automatic dep(input [7:0] id, input [1023:0] val);
  begin cyc_n(8); #0.3; dep_now(id, val); cyc_n(1); end
endtask

`define TB_DEP(ID, PATH) \
  always @(dep_ev) if (dep_id == ID) begin force PATH = dep_val; release PATH; end

// A netlist has no such paths: scripts/run_tb.py runs only tests without deposits on it.
`ifdef TB_NETLIST
reg  dep_mirror = 1'b1;
always @(dep_ev) tb_err("deposit on a netlist");
wire probe_rst_apb = 1'b0;
wire probe_rst_aon = 1'b0;
`else
`TB_DEP(8'd1, dut.u_core.u_csr.reg_gpio_ecnt_cnt)
`TB_DEP(8'd2, dut.u_core.u_csr.reg_gpio_od_od)
`TB_DEP(8'd3, dut.u_core.u_csr.reg_gpio_alt_sel0_p0)
`TB_DEP(8'd4, dut.u_core.u_csr.reg_gpio_alt_sel1_p16)
`TB_DEP(8'd5, dut.u_core.u_csr.reg_gpio_safe_en_en)
`TB_DEP(8'd6, dut.u_core.u_csr.reg_gpio_safe_oe_oe)
`TB_DEP(8'd7, dut.u_core.u_csr.reg_gpio_safe_val_val)
`TB_DEP(8'd8, dut.u_core.u_csr.reg_gpio_safe_ctrl_latch)
`TB_DEP(8'd9, dut.u_core.u_csr.reg_gpio_oe_oe)
`TB_DEP(8'd32, dut.u_core.u_csr.reg_gpio_alt_sel0_p0)
`TB_DEP(8'd33, dut.u_core.u_csr.reg_gpio_alt_sel0_p1)
`TB_DEP(8'd34, dut.u_core.u_csr.reg_gpio_alt_sel0_p2)
`TB_DEP(8'd35, dut.u_core.u_csr.reg_gpio_alt_sel0_p3)
`TB_DEP(8'd36, dut.u_core.u_csr.reg_gpio_alt_sel0_p4)
`TB_DEP(8'd37, dut.u_core.u_csr.reg_gpio_alt_sel0_p5)
`TB_DEP(8'd38, dut.u_core.u_csr.reg_gpio_alt_sel0_p6)
`TB_DEP(8'd39, dut.u_core.u_csr.reg_gpio_alt_sel0_p7)
`TB_DEP(8'd40, dut.u_core.u_csr.reg_gpio_alt_sel0_p8)
`TB_DEP(8'd41, dut.u_core.u_csr.reg_gpio_alt_sel0_p9)
`TB_DEP(8'd42, dut.u_core.u_csr.reg_gpio_alt_sel0_p10)
`TB_DEP(8'd43, dut.u_core.u_csr.reg_gpio_alt_sel0_p11)
`TB_DEP(8'd44, dut.u_core.u_csr.reg_gpio_alt_sel0_p12)
`TB_DEP(8'd45, dut.u_core.u_csr.reg_gpio_alt_sel0_p13)
`TB_DEP(8'd46, dut.u_core.u_csr.reg_gpio_alt_sel0_p14)
`TB_DEP(8'd47, dut.u_core.u_csr.reg_gpio_alt_sel0_p15)
`TB_DEP(8'd48, dut.u_core.u_csr.reg_gpio_alt_sel1_p16)
`TB_DEP(8'd49, dut.u_core.u_csr.reg_gpio_alt_sel1_p17)
`TB_DEP(8'd50, dut.u_core.u_csr.reg_gpio_alt_sel1_p18)
`TB_DEP(8'd51, dut.u_core.u_csr.reg_gpio_alt_sel1_p19)
`TB_DEP(8'd52, dut.u_core.u_csr.reg_gpio_alt_sel1_p20)
`TB_DEP(8'd53, dut.u_core.u_csr.reg_gpio_alt_sel1_p21)
`TB_DEP(8'd54, dut.u_core.u_csr.reg_gpio_alt_sel1_p22)
`TB_DEP(8'd55, dut.u_core.u_csr.reg_gpio_alt_sel1_p23)
`TB_DEP(8'd56, dut.u_core.u_csr.reg_gpio_alt_sel1_p24)
`TB_DEP(8'd57, dut.u_core.u_csr.reg_gpio_alt_sel1_p25)
`TB_DEP(8'd58, dut.u_core.u_csr.reg_gpio_alt_sel1_p26)
`TB_DEP(8'd59, dut.u_core.u_csr.reg_gpio_alt_sel1_p27)
`TB_DEP(8'd60, dut.u_core.u_csr.reg_gpio_alt_sel1_p28)
`TB_DEP(8'd61, dut.u_core.u_csr.reg_gpio_alt_sel1_p29)
`TB_DEP(8'd62, dut.u_core.u_csr.reg_gpio_alt_sel1_p30)
`TB_DEP(8'd63, dut.u_core.u_csr.reg_gpio_alt_sel1_p31)
wire probe_rst_apb = dut.w_rst_n_apb;     // REQ-DFT-001: synchronized resets
wire probe_rst_aon = dut.w_rst_n_aon;
generate
  if (P_CFG_CHK_EN != 0) begin : g_dep_par
    `TB_DEP(8'd14, dut.u_pad.gen_cchk.reg_par)
  end
  if (P_LOCK_EN != 0) begin : g_dep_lock
    `TB_DEP(8'd15, dut.u_core.u_ctrl.gen_lock.reg_lock_oe)
    `TB_DEP(8'd16, dut.u_core.u_ctrl.gen_lock.reg_lock_od)
    `TB_DEP(8'd17, dut.u_core.u_ctrl.gen_lock.reg_lock_alt)
    `TB_DEP(8'd18, dut.u_core.u_ctrl.gen_lock.reg_lock_safe_en)
    `TB_DEP(8'd19, dut.u_core.u_ctrl.gen_lock.reg_lock_safe_oe)
    `TB_DEP(8'd20, dut.u_core.u_ctrl.gen_lock.reg_lock_safe_val)
    `TB_DEP(8'd21, dut.u_core.u_ctrl.gen_lock.reg_lock_pin)
  end
  if (P_CAP_EN != 0) begin : g_dep_cap
    `TB_DEP(8'd10, dut.u_core.gen_cap.u_cap.u_hs_cap.reg_fsm_hs_current_state[1:0])
  end
  if (P_DOUT_EN != 0) begin : g_dep_dout
    `TB_DEP(8'd11, dut.u_core.u_ctrl.gen_dout.u_hs_dma.reg_fsm_hs_current_state[1:0])
  end
  if (P_PDMA_NUM >= 1) begin : g_dep_pd0
    `TB_DEP(8'd12, dut.u_core.u_ctrl.gen_pdma[0].gen_ch.u_hs_dma.reg_fsm_hs_current_state[1:0])
  end
  if (P_PDMA_NUM >= 2) begin : g_dep_pd1
    `TB_DEP(8'd13, dut.u_core.u_ctrl.gen_pdma[1].gen_ch.u_hs_dma.reg_fsm_hs_current_state[1:0])
  end
endgenerate

// The lockstep copy runs two cycles later: the same load reaches it two cycles later, so the two
// copies stay equal and the load is not a fault. dep_mirror = 0 loads the main logic alone.
reg          dep_mirror = 1'b1;
reg          dep2_tgl = 1'b0;
reg [7:0]    dep2_id  = 8'd0;
reg [1023:0] dep2_val = 1024'd0;
always @(dep_ev) if (dep_mirror) {dep2_id, dep2_val, dep2_tgl} <= #(2.0 * T_APB) {dep_id, dep_val, dep_tgl};
`define TB_DEP_R(ID, PATH) \
  always @(dep2_tgl) if (dep2_id == ID) begin force PATH = dep2_val; release PATH; end
generate
  if (P_ASIL_TARGET != 0) begin : g_dep_r
    `TB_DEP_R(8'd1, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_ecnt_cnt)
    `TB_DEP_R(8'd2, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_od_od)
    `TB_DEP_R(8'd3, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p0)
    `TB_DEP_R(8'd4, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p16)
    `TB_DEP_R(8'd5, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_safe_en_en)
    `TB_DEP_R(8'd6, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_safe_oe_oe)
    `TB_DEP_R(8'd7, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_safe_val_val)
    `TB_DEP_R(8'd8, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_safe_ctrl_latch)
    `TB_DEP_R(8'd9, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_oe_oe)
    `TB_DEP_R(8'd32, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p0)
    `TB_DEP_R(8'd33, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p1)
    `TB_DEP_R(8'd34, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p2)
    `TB_DEP_R(8'd35, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p3)
    `TB_DEP_R(8'd36, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p4)
    `TB_DEP_R(8'd37, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p5)
    `TB_DEP_R(8'd38, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p6)
    `TB_DEP_R(8'd39, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p7)
    `TB_DEP_R(8'd40, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p8)
    `TB_DEP_R(8'd41, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p9)
    `TB_DEP_R(8'd42, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p10)
    `TB_DEP_R(8'd43, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p11)
    `TB_DEP_R(8'd44, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p12)
    `TB_DEP_R(8'd45, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p13)
    `TB_DEP_R(8'd46, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p14)
    `TB_DEP_R(8'd47, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel0_p15)
    `TB_DEP_R(8'd48, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p16)
    `TB_DEP_R(8'd49, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p17)
    `TB_DEP_R(8'd50, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p18)
    `TB_DEP_R(8'd51, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p19)
    `TB_DEP_R(8'd52, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p20)
    `TB_DEP_R(8'd53, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p21)
    `TB_DEP_R(8'd54, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p22)
    `TB_DEP_R(8'd55, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p23)
    `TB_DEP_R(8'd56, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p24)
    `TB_DEP_R(8'd57, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p25)
    `TB_DEP_R(8'd58, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p26)
    `TB_DEP_R(8'd59, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p27)
    `TB_DEP_R(8'd60, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p28)
    `TB_DEP_R(8'd61, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p29)
    `TB_DEP_R(8'd62, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p30)
    `TB_DEP_R(8'd63, dut.gen_sfty.u_dont_touch_core_r.u_csr.reg_gpio_alt_sel1_p31)
    `TB_DEP_R(8'd15, dut.gen_sfty.u_dont_touch_core_r.u_ctrl.gen_lock.reg_lock_oe)
    `TB_DEP_R(8'd16, dut.gen_sfty.u_dont_touch_core_r.u_ctrl.gen_lock.reg_lock_od)
    `TB_DEP_R(8'd17, dut.gen_sfty.u_dont_touch_core_r.u_ctrl.gen_lock.reg_lock_alt)
    `TB_DEP_R(8'd18, dut.gen_sfty.u_dont_touch_core_r.u_ctrl.gen_lock.reg_lock_safe_en)
    `TB_DEP_R(8'd19, dut.gen_sfty.u_dont_touch_core_r.u_ctrl.gen_lock.reg_lock_safe_oe)
    `TB_DEP_R(8'd20, dut.gen_sfty.u_dont_touch_core_r.u_ctrl.gen_lock.reg_lock_safe_val)
    `TB_DEP_R(8'd21, dut.gen_sfty.u_dont_touch_core_r.u_ctrl.gen_lock.reg_lock_pin)
    if (P_CAP_EN != 0) begin : g_r10
      `TB_DEP_R(8'd10, dut.gen_sfty.u_dont_touch_core_r.gen_cap.u_cap.u_hs_cap.reg_fsm_hs_current_state[1:0])
    end
    if (P_DOUT_EN != 0) begin : g_r11
      `TB_DEP_R(8'd11, dut.gen_sfty.u_dont_touch_core_r.u_ctrl.gen_dout.u_hs_dma.reg_fsm_hs_current_state[1:0])
    end
    if (P_PDMA_NUM >= 1) begin : g_r12
      `TB_DEP_R(8'd12, dut.gen_sfty.u_dont_touch_core_r.u_ctrl.gen_pdma[0].gen_ch.u_hs_dma.reg_fsm_hs_current_state[1:0])
    end
    if (P_PDMA_NUM >= 2) begin : g_r13
      `TB_DEP_R(8'd13, dut.gen_sfty.u_dont_touch_core_r.u_ctrl.gen_pdma[1].gen_ch.u_hs_dma.reg_fsm_hs_current_state[1:0])
    end
  end
endgenerate
`endif
