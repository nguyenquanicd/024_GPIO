// Formal wrapper of the hold flag of the second safe path of m_gpio_pad and of the compare of the two paths
// (SM-13).  Both resets, the request, the settings and the release writes of the two paths are free and
// need not agree; both resets are asserted in the first step.  P_L is the safety level.  The three request synchronizers use the models
// of fv_sync_cells.sv, so each one decides on its own whether a change arrives one cycle late.
module gpio_sfty_hold_formal #(parameter logic [31:0] P_L = 32'd2) (
  input  logic       i_clk,
  input  logic       i_rst_n, i_rst_n_r, i_safe_req, i_latch, i_rel, i_latch_r, i_rel_r, i_inj
);
  logic       w_hold, w_hold_r, w_req_s, w_dup_err, w_v, m_v_d, m_hold, m_inj, m_was;
  logic [2:0] w_s;
  logic [3:0] m_dif;
  fv_reset_start u_start0 (.i_rst_n(i_rst_n));
  fv_reset_start u_start1 (.i_rst_n(i_rst_n_r));
  m_gpio_pad #(.PARA_PIN_NUM(32'd2), .PARA_ASIL_TARGET(P_L)) u_dut (
    .i_clk_apb(i_clk), .i_rst_n_apb(i_rst_n), .i_rst_n_r(i_rst_n_r), .i_safe_req(i_safe_req), .i_safe_latch(i_latch), .i_safe_rel_we(i_rel),
    .i_safe_latch_r(i_latch_r), .i_safe_rel_we_r(i_rel_r), .i_inj_dup(i_inj), .o_safe_req_s(w_req_s), .o_safe_hold(w_hold),
    .o_safe_hold_r(w_hold_r), .o_dup_err(w_dup_err));
  assign w_s = {u_dut.gen_safe2.w_req3_s, u_dut.gen_safe2.w_req2_s, u_dut.w_req1_s};
  assign w_v = ({1'b0, w_s[0]} + {1'b0, w_s[1]} + {1'b0, w_s[2]}) >= 2'd2;
  // Reference of the second path (REQ-FUNC-024, REQ-FUNC-034): the hold flag, set by
  // a rising edge of the majority of the three requests with the latch setting (DEC-048), cleared by a
  // release while the majority is 0; m_dif holds the last four samples of "one synchronizer differs from
  // the majority or the two hold flags differ", m_inj an injection since the reset.
  always_ff @(posedge i_clk, negedge i_rst_n_r)
    if (!i_rst_n_r) begin m_v_d <= 1'b0; m_hold <= 1'b0; m_was <= 1'b0; m_inj <= 1'b0; m_dif <= '0; end
    else begin
      m_v_d <= w_v;
      if (w_v && !m_v_d && i_latch_r) m_hold <= 1'b1;
      else if (i_rel_r && !w_v) m_hold <= 1'b0;
      m_was <= m_was | m_hold;
      m_inj <= m_inj | i_inj;
      m_dif <= {m_dif[2:0], (w_s != {3{w_v}}) || (m_hold != w_hold)};
    end
  // SFP-004: the second hold flag follows its rules.
  as_sfp_hold: assert property (@(posedge i_clk) !i_rst_n_r || w_hold_r == m_hold);
  c_sfp_hold: cover property (@(posedge i_clk) i_rst_n_r && w_hold_r && !i_safe_req && !w_v);
  c_sfp_wait: cover property (@(posedge i_clk) i_rst_n && i_rst_n_r && w_hold_r && i_rel_r && w_v && !w_s[1]);
  c_sfp_rel: cover property (@(posedge i_clk) i_rst_n_r && m_was && !w_hold_r);
  // SFP-007: the voted request of the status is the majority of the three synchronizers.
  as_sfp_vote: assert property (@(posedge i_clk) w_req_s == w_v);
  c_sfp_vote: cover property (@(posedge i_clk) i_rst_n && i_rst_n_r && w_req_s && !w_s[0]);
  // SFP-005: without an injection the error is there after four differences of the two paths in a row, and only then.
  as_sfp_dup: assert property (@(posedge i_clk) !i_rst_n_r || m_inj || w_dup_err == (m_dif == 4'd15));
  c_sfp_dup: cover property (@(posedge i_clk) i_rst_n && i_rst_n_r && !m_inj && w_dup_err && w_hold && !w_hold_r && w_s == 3'b000);
endmodule
