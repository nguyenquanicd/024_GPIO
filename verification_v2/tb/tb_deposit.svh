// tb_deposit.svh - backdoor load of DUT flops (counter start values, emulated bit upsets)
// A deposit replaces the value of a flop between two clock edges; the flop then runs on by its
// own logic.  Reasons: bit n of a 32-bit event counter needs 2^n events from 0, and a flipped
// flop (REQ-FUNC-026, TEST-026) has no stimulus at the ports.  Every deposit is published on
// dep_id / dep_val / dep_tgl, so scripts/cov_replay.cpp repeats it in the coverage model.
// The table of dep_id and DUT paths exists twice: here and in cov_replay.cpp (dep_tab).
//   1 event counters of all pins    2 gpio_od        3 alt_sel0 pin 0   4 alt_sel1 pin 16
//   5 gpio_safe_en  6 gpio_safe_oe  7 gpio_safe_val  8 gpio_safe_ctrl   9 gpio_oe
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

`TB_DEP(8'd1, dut.u_csr.reg_gpio_ecnt_cnt)
`TB_DEP(8'd2, dut.u_csr.reg_gpio_od_od)
`TB_DEP(8'd3, dut.u_csr.reg_gpio_alt_sel0_p0)
`TB_DEP(8'd4, dut.u_csr.reg_gpio_alt_sel1_p16)
`TB_DEP(8'd5, dut.u_csr.reg_gpio_safe_en_en)
`TB_DEP(8'd6, dut.u_csr.reg_gpio_safe_oe_oe)
`TB_DEP(8'd7, dut.u_csr.reg_gpio_safe_val_val)
`TB_DEP(8'd8, dut.u_csr.reg_gpio_safe_ctrl_latch)
`TB_DEP(8'd9, dut.u_csr.reg_gpio_oe_oe)
wire probe_rst_apb = dut.w_rst_n_apb;     // REQ-DFT-001: synchronized resets
wire probe_rst_aon = dut.w_rst_n_aon;
generate
  if (P_CAP_EN != 0) begin : g_dep_cap
    `TB_DEP(8'd10, dut.gen_cap.u_cap.u_hs_cap.reg_fsm_hs_current_state[1:0])
  end
  if (P_DOUT_EN != 0) begin : g_dep_dout
    `TB_DEP(8'd11, dut.u_ctrl.gen_dout.u_hs_dma.reg_fsm_hs_current_state[1:0])
  end
  if (P_PDMA_NUM >= 1) begin : g_dep_pd0
    `TB_DEP(8'd12, dut.u_ctrl.gen_pdma[0].gen_ch.u_hs_dma.reg_fsm_hs_current_state[1:0])
  end
  if (P_PDMA_NUM >= 2) begin : g_dep_pd1
    `TB_DEP(8'd13, dut.u_ctrl.gen_pdma[1].gen_ch.u_hs_dma.reg_fsm_hs_current_state[1:0])
  end
endgenerate
