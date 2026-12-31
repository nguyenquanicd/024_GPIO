// Formal wrapper of the two safe paths of m_gpio_pad without a fault (SM-13, DEC-045, DEC-048).  The request is free,
// also in the length of its pulses, and the latch setting and release write are free; the second path gets
// them two cycles later, as from the lockstep copy.  The three request synchronizers use the models of
// fv_sync_cells.sv, so each one decides on its own whether a change arrives one cycle late.  Both paths
// have one reset here; a reset distance is part of the reset compare (SFD).
module gpio_sfty_race_formal #(parameter logic [31:0] P_L = 32'd2) (
  input  logic i_clk,
  input  logic i_rst_n, i_safe_req, i_latch, i_rel
);
  logic       w_hold, w_hold_r, w_req_s, w_dup_err;
  logic [1:0] m_latch_d, m_rel_d;
  fv_reset_start u_start0 (.i_rst_n(i_rst_n));
  always_ff @(posedge i_clk, negedge i_rst_n)
    if (!i_rst_n) begin m_latch_d <= '0; m_rel_d <= '0; end
    else begin m_latch_d <= {m_latch_d[0], i_latch}; m_rel_d <= {m_rel_d[0], i_rel}; end
  m_gpio_pad #(.PARA_PIN_NUM(32'd2), .PARA_ASIL_TARGET(P_L)) u_dut (
    .i_clk_apb(i_clk), .i_rst_n_apb(i_rst_n), .i_rst_n_r(i_rst_n), .i_safe_req(i_safe_req), .i_safe_latch(i_latch), .i_safe_rel_we(i_rel),
    .i_safe_latch_r(m_latch_d[1]), .i_safe_rel_we_r(m_rel_d[1]), .i_inj_dup(1'b0), .o_safe_req_s(w_req_s), .o_safe_hold(w_hold),
    .o_safe_hold_r(w_hold_r), .o_dup_err(w_dup_err));
  // SFP-006: without a fault the two hold flags are equal in every cycle.
  as_sfp_same: assert property (@(posedge i_clk) !i_rst_n || w_hold == w_hold_r);
  c_sfp_same: cover property (@(posedge i_clk) i_rst_n && w_hold && w_hold_r && w_req_s != u_dut.gen_safe2.w_req2_s && m_rel_d[1]);
  // SFP-008: without a fault the compare gives no error, as long as the request keeps each level for two or
  // more cycles (6.2 asks for more); m_fast is set by a change in two cycles in a row.
  logic m_r1, m_c1, m_fast;
  always_ff @(posedge i_clk, negedge i_rst_n)
    if (!i_rst_n) begin m_r1 <= 1'b0; m_c1 <= 1'b0; m_fast <= 1'b0; end
    else begin m_r1 <= i_safe_req; m_c1 <= i_safe_req != m_r1; m_fast <= m_fast | (m_c1 && i_safe_req != m_r1); end
  as_sfp_noerr: assert property (@(posedge i_clk) !i_rst_n || m_fast || !w_dup_err);
  c_sfp_noerr: cover property (@(posedge i_clk) i_rst_n && w_hold && !m_fast && u_dut.gen_safe2.reg_dup_cnt == 2'd1);
endmodule
