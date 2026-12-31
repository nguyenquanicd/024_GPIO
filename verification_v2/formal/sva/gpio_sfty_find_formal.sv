// Formal wrapper of the difference check of m_gpio_sync (SM-11): a lasting difference is reported.
// There is no width limit on the data here: a bit that changes at every edge, with one synchronizer late
// and the other not, gives every pattern of differences, so a stuck synchronizer is one case of it.
// Two bits with a free watch mask: a bit that is not watched must not report.
module gpio_sfty_find_formal #(parameter logic [31:0] P_S = 32'd2) (
  input  logic       i_clk_dst,
  input  logic       i_rst_pin,
  input  logic [1:0] i_d, i_chk
);
  logic       w_rst_n, w_err;
  logic [1:0] w_q, w_q_r, w_dif;
  logic [3:0] m_h0, m_h1;
  m_vlsit_rst_sync_scan #(.PARA_RST_SYNC_TYPE(P_S)) u_rst (
    .i_clk_dst(i_clk_dst), .i_rst_n_src(i_rst_pin), .i_scan_mode(1'b0), .o_rst_n_dst(w_rst_n));
  fv_reset_start u_start0 (.i_rst_n(i_rst_pin));
  m_gpio_sync #(.PARA_WIDTH(32'd2), .PARA_DUAL_EN(32'd1), .PARA_SYNC_STAGES(P_S)) u_dut (
    .i_clk_dst(i_clk_dst), .i_rst_n_dst(w_rst_n), .i_d(i_d), .i_d_r(i_d), .o_q(w_q), .o_q_r(w_q_r), .i_chk(i_chk), .i_inj(1'b0), .o_err(w_err));
  // Reference: the last four samples of the watched difference of each bit.
  assign w_dif = i_chk & (w_q ^ w_q_r);
  always_ff @(posedge i_clk_dst, negedge w_rst_n)
    if (!w_rst_n) begin m_h0 <= '0; m_h1 <= '0; end
    else begin m_h0 <= {m_h0[2:0], w_dif[0]}; m_h1 <= {m_h1[2:0], w_dif[1]}; end
  // SFS-003: the error is there in the cycle after four differences in a row of one watched bit, and only then.
  as_sfs_find: assert property (@(posedge i_clk_dst) !w_rst_n || w_err == (m_h0 == 4'd15 || m_h1 == 4'd15));
  c_sfs_find: cover property (@(posedge i_clk_dst) w_rst_n && w_err && m_h1 == 4'd15 && m_h0 == 4'd0);
endmodule
