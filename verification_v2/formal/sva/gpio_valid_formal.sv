// Formal wrapper of the level crossing: m_gpio_aon (AON side) + m_gpio_ctrl (APB side)
// (REQ-RESET-002, REQ-CLK-001, CDC-003, DEC-031).
// The pad is constant 1, so every edge, low level or wake edge that the design reports comes from a
// reset. Both resets may fall and rise at any time and independently (7.2). The synchronizer cells
// are replaced by fv_sync_cells.sv, where a bit that changed since the last clock edge may arrive
// one cycle late. am_ratio is REQ-CLK-001: at most one CLK-AON edge between two CLK-APB edges.
// P_DU = 1 builds the doubled synchronizers of a safety level.
// P_S is PARA_SYNC_STAGES; with P_D = 1 debounce is present and on, with P_D = 0 it is removed.
module gpio_valid_formal #(parameter logic [31:0] P_S = 32'd2, parameter logic [31:0] P_D = 32'd1,
                           parameter logic [31:0] P_DU = 32'd0) (
  input  logic i_clk_apb,
  input  logic i_rst_apb_pin,
  input  logic i_clk_aon,
  input  logic i_rst_aon_pin
);

  logic       i_rst_n_apb, i_rst_n_aon, w_rst_lvl, w_lvl, w_vld, w_sts, w_int;
  logic [1:0] m_aon_cnt, m_aon_seen;
  logic       m_one, m_lost;

  // Resets as in m_gpio_top.
  m_vlsit_rst_sync_scan #(.PARA_RST_SYNC_TYPE(P_S)) u_rst_apb (
    .i_clk_dst(i_clk_apb), .i_rst_n_src(i_rst_apb_pin), .i_scan_mode(1'b0), .o_rst_n_dst(i_rst_n_apb));
  m_vlsit_rst_sync_scan #(.PARA_RST_SYNC_TYPE(P_S)) u_rst_aon (
    .i_clk_dst(i_clk_aon), .i_rst_n_src(i_rst_aon_pin), .i_scan_mode(1'b0), .o_rst_n_dst(i_rst_n_aon));
  m_gpio_rst_lvl #(.PARA_SYNC_STAGES(P_S)) u_rst_lvl (
    .i_clk_aon(i_clk_aon), .i_rst_n_aon(i_rst_n_aon), .i_rst_n_pin(i_rst_aon_pin), .i_rst_n_pin_apb(i_rst_apb_pin), .i_dft_scan_mode(1'b0), .o_rst_n_lvl(w_rst_lvl));
  fv_reset_start u_start0 (.i_rst_n(i_rst_apb_pin));
  fv_reset_start u_start1 (.i_rst_n(i_rst_aon_pin));

  fv_aon_side #(.PARA_PIN_NUM(32'd1), .PARA_DBNC_EN(P_D), .P_DU(P_DU), .PARA_SYNC_STAGES(P_S)) u_aon (
    .i_clk_aon(i_clk_aon), .i_rst_n_aon(i_rst_n_aon), .i_rst_n_lvl(w_rst_lvl), .i_pad_in(1'b1),
    .i_dbnc_en(1'b1), .i_dbnc_presc(20'd0), .i_dbnc_len(4'd2),
    .i_wake_en(1'b1), .i_wake_fall(1'b0), .i_wake_both(1'b1), .i_clr_req_tgl(1'b0), .i_clr_mask(1'b0),
    .i_rst_n_hs(i_rst_n_aon), .o_lvl_aon(w_lvl), .o_vld_aon(w_vld), .o_wake_sts(w_sts), .o_int_wake(w_int));
  fv_apb_side #(.PARA_PIN_NUM(32'd1), .PARA_WAKE_EN(32'd0), .P_DU(P_DU), .PARA_SYNC_STAGES(P_S)) u_apb (
    .i_clk_apb(i_clk_apb), .i_rst_n_apb(i_rst_n_apb), .i_lvl_aon(w_lvl), .i_vld_aon(w_vld));

  // CLK-AON edges between two CLK-APB edges (REQ-CLK-001); am_ratio_w keeps the count from wrapping.
  always_ff @(posedge i_clk_aon) m_aon_cnt <= m_aon_cnt + 2'd1;
  always_ff @(posedge i_clk_apb) m_aon_seen <= m_aon_cnt;
  am_ratio: assume property (@(posedge i_clk_apb) (m_aon_cnt - m_aon_seen) <= 2'd1);
  am_ratio_w: assume property (@(posedge i_clk_aon) (m_aon_cnt - m_aon_seen) <= 2'd1);

  // Valid flag seen, then lost by an AON reset while CLK-APB was not reset.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb)
    if (!i_rst_n_apb) begin m_one <= 1'b0; m_lost <= 1'b0; end
    else begin m_one <= m_one || u_apb.u_ctrl.w_gate; m_lost <= m_lost || (m_one && !u_apb.u_ctrl.i_vld_sync); end

  as_vld_edge: assert property (@(posedge i_clk_apb) !i_rst_n_apb || (!u_apb.u_ctrl.w_rise[0] && !u_apb.u_ctrl.w_fall[0]));
  as_vld_lvl: assert property (@(posedge i_clk_apb) !i_rst_n_apb || !u_apb.u_ctrl.i_vld_sync || u_apb.u_ctrl.i_lvl_sync[0]);
  as_vld_wake: assert property (@(posedge i_clk_aon) !i_rst_n_aon || (!w_sts && !w_int));
  c_vld_again: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_lost && u_apb.u_ctrl.w_gate && u_apb.u_ctrl.i_lvl_sync[0]);

endmodule
