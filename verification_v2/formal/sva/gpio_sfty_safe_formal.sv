// Formal wrapper of the two safe paths of m_gpio_pad with PARA_ASIL_TARGET = 2 (SM-13, SG-02).
// Every input is free, so the settings of the two paths need not agree: each property holds for a path
// whatever the other one does with its request, hold flag and settings.
module gpio_sfty_safe_formal (
  input  logic       i_clk,
  input  logic       i_rst_n, i_rst_n_r, i_safe_req, i_force_p, i_force_n,
  input  logic [1:0] i_safe_en, i_safe_oe, i_safe_val, i_safe_en_r, i_safe_oe_r, i_safe_val_r,
  output logic [1:0] o_pad_out, o_pad_oe
);
  logic       w_hold, w_hold_r;
  logic [1:0] w_p1, w_p2;
  m_gpio_pad #(.PARA_PIN_NUM(32'd2), .PARA_ASIL_TARGET(32'd2)) u_dut (
    .i_clk_apb(i_clk), .i_rst_n_apb(i_rst_n), .i_rst_n_r(i_rst_n_r), .i_safe_req(i_safe_req), .i_force_p(i_force_p), .i_force_n(i_force_n),
    .i_safe_en(i_safe_en), .i_safe_oe(i_safe_oe), .i_safe_val(i_safe_val), .i_safe_en_r(i_safe_en_r), .i_safe_oe_r(i_safe_oe_r),
    .i_safe_val_r(i_safe_val_r), .o_safe_hold(w_hold), .o_safe_hold_r(w_hold_r), .o_pad_out(o_pad_out), .o_pad_oe(o_pad_oe));
  assign w_p1 = {2{i_safe_req | w_hold | i_force_p}} & i_safe_en;
  assign w_p2 = {2{i_safe_req | w_hold_r | ~i_force_n}} & i_safe_en_r;
  // SFP-001: the first path alone (second path without its enable) gives the safe level.
  as_sfp_path1: assert property (@(posedge i_clk) ((o_pad_oe ^ i_safe_oe) & w_p1 & ~w_p2) == 2'b00 && ((o_pad_out ^ (i_safe_val & i_safe_oe)) & w_p1 & ~w_p2) == 2'b00);
  c_sfp_path1: cover property (@(posedge i_clk) w_p1 == 2'b01 && w_p2 == 2'b00 && o_pad_oe == 2'b01 && o_pad_out == 2'b01);
  // SFP-002: the second path gives the safe level whatever the first one does.
  as_sfp_path2: assert property (@(posedge i_clk) ((o_pad_oe ^ i_safe_oe_r) & w_p2) == 2'b00 && ((o_pad_out ^ (i_safe_val_r & i_safe_oe_r)) & w_p2) == 2'b00);
  c_sfp_path2: cover property (@(posedge i_clk) w_p2 == 2'b10 && w_p1 == 2'b00 && o_pad_oe == 2'b10 && o_pad_out == 2'b10);
  // SFP-003: with neither path active the pad follows the pad multiplexer.
  as_sfp_off: assert property (@(posedge i_clk) ((o_pad_oe ^ u_dut.w_mux_oe) & ~w_p1 & ~w_p2) == 2'b00 && ((o_pad_out ^ u_dut.w_mux_out) & ~w_p1 & ~w_p2) == 2'b00);
  c_sfp_off: cover property (@(posedge i_clk) w_p1 == 2'b00 && w_p2 == 2'b00 && o_pad_oe == 2'b11 && o_pad_out == 2'b01);
endmodule
