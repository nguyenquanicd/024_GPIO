// Formal wrapper of one watched bit of m_gpio_sync with two synchronizers (SM-11): no false error.
// The data bit is free; each synchronizer decides on its own whether a change arrives one cycle late
// (fv_sync_cells.sv).  am_width is the integration limit of a watched pin: a level lasts longer than
// one destination clock period, so the bit does not change before two consecutive clock edges.
module gpio_sfty_sync_formal #(parameter logic [31:0] P_S = 32'd2) (
  input  logic i_clk_dst,
  input  logic i_rst_pin,
  input  logic i_d
);
  logic       w_rst_n, w_q, w_q_r, w_err, m_d1, m_d2, m_old, w_s;
  logic [4:0] m_h;
  logic [3:0] m_run;
  m_vlsit_rst_sync_scan #(.PARA_RST_SYNC_TYPE(P_S)) u_rst (
    .i_clk_dst(i_clk_dst), .i_rst_n_src(i_rst_pin), .i_scan_mode(1'b0), .o_rst_n_dst(w_rst_n));
  fv_reset_start u_start0 (.i_rst_n(i_rst_pin));
  m_gpio_sync #(.PARA_WIDTH(32'd1), .PARA_DUAL_EN(32'd1), .PARA_SYNC_STAGES(P_S)) u_dut (
    .i_clk_dst(i_clk_dst), .i_rst_n_dst(w_rst_n), .i_d(i_d), .i_d_r(i_d), .o_q(w_q), .o_q_r(w_q_r), .i_chk(1'b1), .i_inj(1'b0), .o_err(w_err));
  always_ff @(posedge i_clk_dst) begin m_d1 <= i_d; m_d2 <= m_d1; m_h <= {m_h[3:0], i_d}; end
  am_width: assume property (@(posedge i_clk_dst) i_d == m_d1 || m_d1 == m_d2);
  // Agreement of the two results as in m_gpio_core and m_gpio_aon.
  assign w_s = (w_q & w_q_r) | ((w_q | w_q_r) & m_old);
  always_ff @(posedge i_clk_dst, negedge w_rst_n)
    if (!w_rst_n) begin m_old <= 1'b0; m_run <= '0; end
    else begin m_old <= w_s; m_run <= m_run == 4'd8 ? 4'd8 : m_run + 4'd1; end
  // SFS-001: no error, whatever the two synchronizers decide.
  as_sfs_quiet: assert property (@(posedge i_clk_dst) !w_rst_n || !w_err);
  c_sfs_differ: cover property (@(posedge i_clk_dst) w_rst_n && m_run == 4'd8 && w_q != w_q_r);
  // SFS-002: the agreed value is never later than the worst case of one synchronizer: P_S edges and one.
  as_sfs_late: assert property (@(posedge i_clk_dst) !w_rst_n || m_run != 4'd8 || !(m_h[P_S-1] == m_h[P_S]) || w_s == m_h[P_S-1]);
  c_sfs_late: cover property (@(posedge i_clk_dst) w_rst_n && m_run == 4'd8 && w_s && !m_h[P_S+1] && m_h[P_S] && m_h[P_S-1]);
endmodule
