// Two halves of m_gpio_top around the clock crossings, as the wrappers of the level crossing and of the
// wake clear need them: the synchronizer banks of the top with the module behind them.
// P_DU = 1 builds the doubled synchronizers of a safety level (SM-11); o_err is their difference error.

// CLK-AON half: u_sync_lvl, u_sync_wake and u_aon, bundles in the packing order of m_gpio_top.
module fv_aon_side #(parameter logic [31:0] PARA_PIN_NUM = 1, parameter logic [31:0] PARA_DBNC_EN = 1,
                     parameter logic [31:0] PARA_SYNC_STAGES = 2, parameter logic [31:0] P_DU = 0) (
  input  logic                    i_clk_aon, i_rst_n_aon, i_rst_n_lvl, i_rst_n_hs,
  input  logic [PARA_PIN_NUM-1:0] i_pad_in, i_dbnc_en, i_wake_en, i_wake_fall, i_wake_both, i_clr_mask,
  input  logic [19:0]             i_dbnc_presc,
  input  logic [3:0]              i_dbnc_len,
  input  logic                    i_clr_req_tgl,
  output logic [1:0]              o_clr_rdy,
  output logic                    o_clr_ack_tgl, o_vld_aon, o_int_wake, o_err,
  output logic [PARA_PIN_NUM-1:0] o_lvl_aon, o_wake_sts
);
  localparam logic [31:0] LPARA_L = 2 * PARA_PIN_NUM + 24;
  localparam logic [31:0] LPARA_C = 4 * PARA_PIN_NUM + 1;
  logic [LPARA_L-1:0] w_l, w_l_r;
  logic [LPARA_C-1:0] w_c, w_c_r;
  logic               w_err_l, w_err_c;

  m_gpio_sync #(.PARA_WIDTH(LPARA_L), .PARA_DUAL_EN(P_DU), .PARA_SYNC_STAGES(PARA_SYNC_STAGES)) u_sync_lvl (
    .i_clk_dst(i_clk_aon), .i_rst_n_dst(i_rst_n_lvl), .i_d({i_dbnc_len, i_dbnc_presc, i_dbnc_en, i_pad_in}),
    .i_d_r({i_dbnc_len, i_dbnc_presc, i_dbnc_en, i_pad_in}),
    .o_q(w_l), .o_q_r(w_l_r), .i_chk('1), .i_inj(1'b0), .o_err(w_err_l));
  m_gpio_sync #(.PARA_WIDTH(LPARA_C), .PARA_DUAL_EN(P_DU), .PARA_SYNC_STAGES(PARA_SYNC_STAGES)) u_sync_wake (
    .i_clk_dst(i_clk_aon), .i_rst_n_dst(i_rst_n_aon),
    .i_d({i_clr_mask, i_clr_req_tgl, i_wake_both, i_wake_fall, i_wake_en}),
    .i_d_r({i_clr_mask, i_clr_req_tgl, i_wake_both, i_wake_fall, i_wake_en}),
    .o_q(w_c), .o_q_r(w_c_r), .i_chk('1), .i_inj(1'b0), .o_err(w_err_c));
  m_gpio_aon #(.PARA_PIN_NUM(PARA_PIN_NUM), .PARA_DBNC_EN(PARA_DBNC_EN), .PARA_WAKE_EN(32'd1),
               .PARA_DUAL_EN(P_DU), .PARA_SYNC_STAGES(PARA_SYNC_STAGES)) u_aon (
    .i_clk_aon(i_clk_aon), .i_rst_n_aon(i_rst_n_aon), .i_rst_n_lvl(i_rst_n_lvl),
    .i_lvl_sync(w_l), .i_lvl_sync_r(w_l_r), .i_cfg_sync(w_c), .i_cfg_sync_r(w_c_r),
    .o_clr_ack_tgl(o_clr_ack_tgl), .i_rst_n_hs(i_rst_n_hs), .o_clr_rdy(o_clr_rdy),
    .o_lvl_aon(o_lvl_aon), .o_vld_aon(o_vld_aon), .o_wake_sts(o_wake_sts), .o_int_wake(o_int_wake));
  assign o_err = w_err_l | w_err_c;
endmodule

// CLK-APB half: u_sync_apb, the agreement of u_core and u_ctrl.
module fv_apb_side #(parameter logic [31:0] PARA_PIN_NUM = 1, parameter logic [31:0] PARA_WAKE_EN = 1,
                     parameter logic [31:0] PARA_SYNC_STAGES = 2, parameter logic [31:0] P_DU = 0) (
  input  logic                    i_clk_apb, i_rst_n_apb, i_vld_aon, i_clr_ack_tgl, i_reg_wr_en,
  input  logic [1:0]              i_clr_rdy,
  input  logic [15:0]             i_reg_wr_addr,
  input  logic [31:0]             i_gpio_wake_clr_clr,
  input  logic [PARA_PIN_NUM-1:0] i_lvl_aon, i_wake_sts,
  output logic                    o_clr_req_tgl, o_err,
  output logic [PARA_PIN_NUM-1:0] o_clr_mask,
  output logic [31:0]             o_gpio_wake_sts_pin
);
  localparam logic [31:0] LPARA_W = 2 * PARA_PIN_NUM + 3;
  logic [LPARA_W-1:0] w_q, w_q_r, w_s, reg_old;

  m_gpio_sync #(.PARA_WIDTH(LPARA_W), .PARA_DUAL_EN(P_DU), .PARA_SYNC_STAGES(PARA_SYNC_STAGES)) u_sync_apb (
    .i_clk_dst(i_clk_apb), .i_rst_n_dst(i_rst_n_apb),
    .i_d({i_clr_rdy[0], i_clr_ack_tgl, i_wake_sts, i_vld_aon, i_lvl_aon}),
    .i_d_r({i_clr_rdy[1], i_clr_ack_tgl, i_wake_sts, i_vld_aon, i_lvl_aon}),
    .o_q(w_q), .o_q_r(w_q_r), .i_chk('1), .i_inj(1'b0), .o_err(o_err));
  // Agreement as in m_gpio_core.
  assign w_s = (P_DU == 32'd0) ? w_q : ((w_q & w_q_r) | ((w_q | w_q_r) & reg_old));
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) if (!i_rst_n_apb) reg_old <= '0; else reg_old <= w_s;
  m_gpio_ctrl #(.PARA_PIN_NUM(PARA_PIN_NUM), .PARA_WAKE_EN(PARA_WAKE_EN)) u_ctrl (
    .i_clk_apb(i_clk_apb), .i_rst_n_apb(i_rst_n_apb), .i_reg_wr_en(i_reg_wr_en), .i_reg_wr_addr(i_reg_wr_addr),
    .i_gpio_wake_clr_clr(i_gpio_wake_clr_clr), .i_lvl_sync(w_s[PARA_PIN_NUM-1:0]), .i_vld_sync(w_s[PARA_PIN_NUM]),
    .i_wake_sync(w_s[PARA_PIN_NUM+1 +: PARA_PIN_NUM]), .i_ack_sync(w_s[2*PARA_PIN_NUM+1]), .i_rdy_sync(w_s[2*PARA_PIN_NUM+2]),
    .o_clr_req_tgl(o_clr_req_tgl), .o_clr_mask(o_clr_mask), .o_gpio_wake_sts_pin(o_gpio_wake_sts_pin));
endmodule
