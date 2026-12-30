// Formal wrapper of the two safe paths of m_gpio_pad without a fault (SM-13, DEC-045).  The request is free,
// also in the length of its pulses, and the latch setting and release write are free; the second path gets
// them two cycles later, as from the lockstep copy.  The two request synchronizers use the models of
// fv_sync_cells.sv, so each one decides on its own whether a change arrives one cycle late.  Both paths
// have one reset here; a reset distance is part of the reset compare (SFD).
module gpio_sfty_race_formal (
  input  logic i_clk,
  input  logic i_rst_n, i_safe_req, i_latch, i_rel
);
  logic       w_hold, w_hold_r, w_req_s, w_dup_err;
  logic [1:0] m_latch_d, m_rel_d;
  fv_reset_start u_start0 (.i_rst_n(i_rst_n));
  always_ff @(posedge i_clk, negedge i_rst_n)
    if (!i_rst_n) begin m_latch_d <= '0; m_rel_d <= '0; end
    else begin m_latch_d <= {m_latch_d[0], i_latch}; m_rel_d <= {m_rel_d[0], i_rel}; end
  m_gpio_pad #(.PARA_PIN_NUM(32'd2), .PARA_ASIL_TARGET(32'd2)) u_dut (
    .i_clk_apb(i_clk), .i_rst_n_apb(i_rst_n), .i_rst_n_r(i_rst_n), .i_safe_req(i_safe_req), .i_safe_latch(i_latch), .i_safe_rel_we(i_rel),
    .i_safe_latch_r(m_latch_d[1]), .i_safe_rel_we_r(m_rel_d[1]), .i_inj_dup(1'b0), .o_safe_req_s(w_req_s), .o_safe_hold(w_hold),
    .o_safe_hold_r(w_hold_r), .o_dup_err(w_dup_err));
  // SFP-006: without a fault the two hold flags are equal in every cycle.
  as_sfp_same: assert property (@(posedge i_clk) !i_rst_n || w_hold == w_hold_r);
  c_sfp_same: cover property (@(posedge i_clk) i_rst_n && w_hold && w_hold_r && w_req_s != u_dut.w_req2_s && m_rel_d[1]);
endmodule
