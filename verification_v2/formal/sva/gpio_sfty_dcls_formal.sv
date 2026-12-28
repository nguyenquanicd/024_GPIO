// Formal wrapper of m_gpio_dcls (SM-07, SM-09) with a small state machine and its copy in place of the
// core.  Both reset synchronizers hang on one pin that falls and rises at any time, and each may
// release one cycle late on its own (fv_sync_cells.sv).  i_flip makes one output bit of the copy wrong.
module gpio_sfty_dcls_formal #(parameter logic [31:0] P_S = 32'd2) (
  input  logic       i_clk,
  input  logic       i_rst_pin,
  input  logic [1:0] i_in,
  input  logic       i_flip,
  input  logic       i_hold     // reset of the copy stuck asserted, until the main reset
);
  logic       w_rst_c_s, w_dead, m_hold;
  logic [5:0] m_hold_cnt;
  logic       w_rst_m, w_rst_c, w_rst_copy, w_run, w_cmp_err, w_rst_err, m_flip, m_flip_d;
  logic [1:0] w_in_d;
  logic [2:0] reg_m, reg_c, m_m1, m_m2;
  logic       m_act_m1, m_act_m2, m_act_c, m_act_m;
  m_vlsit_rst_sync_scan #(.PARA_RST_SYNC_TYPE(P_S)) u_rst_m (
    .i_clk_dst(i_clk), .i_rst_n_src(i_rst_pin), .i_scan_mode(1'b0), .o_rst_n_dst(w_rst_m));
  m_vlsit_rst_sync_scan #(.PARA_RST_SYNC_TYPE(P_S)) u_rst_c (
    .i_clk_dst(i_clk), .i_rst_n_src(i_rst_pin), .i_scan_mode(1'b0), .o_rst_n_dst(w_rst_c_s));
  assign w_rst_c = w_rst_c_s & ~m_hold;
  fv_reset_start u_start0 (.i_rst_n(i_rst_pin));
  m_gpio_dcls #(.PARA_IN_W(32'd2), .PARA_OUT_W(32'd3), .PARA_FILT_W(32'd0)) u_dut (
    .i_clk_cmp(i_clk), .i_rst_n_m(w_rst_m), .i_rst_n_c(w_rst_c), .i_dft_scan_mode(1'b0), .i_in(i_in), .o_in_d(w_in_d),
    .o_rst_n_copy(w_rst_copy), .i_out_m(reg_m), .i_out_c(reg_c ^ {2'b00, m_flip}), .i_inj_cmp(1'b0), .i_inj_rst(1'b0),
    .o_run(w_run), .o_dead(w_dead), .o_cmp_err(w_cmp_err), .o_rst_err(w_rst_err));
  // Main state machine and the copy: next state from the state and the inputs, reset value 1.
  always_ff @(posedge i_clk, negedge w_rst_m) if (!w_rst_m) reg_m <= 3'd1; else reg_m <= {reg_m[1:0], reg_m[2]} ^ {1'b0, i_in} ^ {2'b00, &reg_m[1:0]};
  always_ff @(posedge i_clk, negedge w_rst_copy) if (!w_rst_copy) reg_c <= 3'd1; else reg_c <= {reg_c[1:0], reg_c[2]} ^ {1'b0, w_in_d} ^ {2'b00, &reg_c[1:0]};
  // First active edges: the copy starts exactly two clock edges after the main logic.
  always_ff @(posedge i_clk, negedge w_rst_m) if (!w_rst_m) {m_act_m, m_act_m1, m_act_m2} <= '0; else {m_act_m, m_act_m1, m_act_m2} <= {1'b1, m_act_m, m_act_m1};
  always_ff @(posedge i_clk, negedge w_rst_copy) if (!w_rst_copy) m_act_c <= 1'b0; else m_act_c <= 1'b1;
  always_ff @(posedge i_clk, negedge w_rst_c) if (!w_rst_c) {m_flip, m_flip_d} <= '0; else begin m_flip <= i_flip && w_run; m_flip_d <= m_flip; end
  // Fault model: the reset of the copy sticks at its active level; m_hold_cnt counts the cycles since.
  always_ff @(posedge i_clk, negedge w_rst_m) if (!w_rst_m) m_hold <= 1'b0; else m_hold <= m_hold | i_hold;
  always_ff @(posedge i_clk, negedge w_rst_m) if (!w_rst_m) m_hold_cnt <= '0; else if (m_hold && !m_hold_cnt[5]) m_hold_cnt <= m_hold_cnt + 6'd1;
  // SFD-001: reset release distance of two cycles, for every release of the two synchronizers.
  as_sfd_dist: assert property (@(posedge i_clk) !w_rst_m || !w_rst_c || m_act_c == m_act_m2);
  c_sfd_dist: cover property (@(posedge i_clk) w_rst_m && w_rst_c && m_act_c && u_dut.reg_seen_m && !w_run);
  // SFD-002: no compare error without a fault, no reset error at all.
  as_sfd_quiet: assert property (@(posedge i_clk) !w_rst_c || m_flip_d || !w_cmp_err);
  as_sfd_rst: assert property (@(posedge i_clk) !w_rst_c || !w_rst_err);
  // SFD-003: a wrong output bit of the copy is reported at the next clock edge.
  as_sfd_find: assert property (@(posedge i_clk) !w_rst_c || !m_flip_d || w_cmp_err);
  c_sfd_find: cover property (@(posedge i_clk) w_rst_c && w_rst_m && m_flip_d && w_cmp_err && reg_m == 3'd6);
  // SFD-004: the watchdog is quiet without a fault, for every release of the two synchronizers, and
  // reports a stuck reset of the copy within 18 cycles.
  as_sfd_dead: assert property (@(posedge i_clk) !w_rst_m || m_hold || !w_dead);
  as_sfd_stuck: assert property (@(posedge i_clk) !w_rst_m || m_hold_cnt < 6'd18 || w_dead);
  c_sfd_stuck: cover property (@(posedge i_clk) w_rst_m && m_hold && w_dead);
endmodule
