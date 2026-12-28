// Formal wrapper of the lock at the top level: APB pins to pad enable (REQ-FUNC-020, SVA-003).
// Configuration: 2 pins, lock, safe state and 2 alternate functions; the other options are off.
// Every top input is free in every cycle, also outside the APB protocol.  Both clock ports take
// one clock because no logic of this property is in the AON domain.  Names below u_dut are ports of
// u_ctrl (module file M02).
module gpio_lock_top_formal (
  input  logic       i_clk_apb,
  input  logic       i_rst_n_apb,
  input  logic       i_rst_n_aon,
  output logic [1:0] o_pad_oe
);

  fv_reset_start u_start (.i_rst_n(i_rst_n_apb));
  m_gpio_top #(.PARA_PIN_NUM(32'd2), .PARA_CNT_EN(32'd0), .PARA_DBNC_EN(32'd0), .PARA_WAKE_EN(32'd0),
    .PARA_EVT_EN(32'd0), .PARA_PM_NUM(32'd0), .PARA_CAP_EN(32'd0), .PARA_DOUT_EN(32'd0), .PARA_PDMA_NUM(32'd0),
    .PARA_LOCK_EN(32'd1), .PARA_ALT_NUM(32'd2), .PARA_SAFE_EN(32'd1), .PARA_OCHK_EN(32'd0),
    .PARA_APB_PAR_EN(32'd0), .PARA_CFG_CHK_EN(32'd0)) u_dut (
    .i_clk_apb(i_clk_apb), .i_rst_n_apb(i_rst_n_apb), .i_clk_aon(i_clk_apb), .i_rst_n_aon(i_rst_n_aon),
    .o_pad_oe(o_pad_oe));

  logic       w_rst_n;
  logic [1:0] w_lock, m_lock1, m_lock2, m_lock3, m_oe, m_od, m_fix, m_pad, w_dif_oe, w_dif_od, m_dif_oe, m_dif_od;
  logic [3:0] w_alt;
  logic [1:0] w_sen;

  assign w_rst_n = u_dut.u_core.u_ctrl.i_rst_n_apb;
  assign w_lock  = u_dut.u_core.u_ctrl.o_gpio_lock_sts_pin[1:0];
  assign w_alt   = u_dut.u_core.u_ctrl.o_alt_sel_nxt;
  assign w_sen   = u_dut.u_core.u_ctrl.o_safe_en;
  // A locked field bit that differs from its value at the moment of locking.
  // One flag per field: two violating writes to different fields may follow each other directly.
  assign w_dif_oe = w_lock & (u_dut.u_core.u_ctrl.i_gpio_oe_oe[1:0] ^ m_oe);
  assign w_dif_od = w_lock & (u_dut.u_core.u_ctrl.i_gpio_od_od[1:0] ^ m_od);

  always_ff @(posedge i_clk_apb, negedge w_rst_n)
    if (!w_rst_n) {m_lock1, m_lock2, m_lock3, m_oe, m_od, m_fix, m_pad, m_dif_oe, m_dif_od} <= '0;
    else begin
      m_lock1 <= w_lock; m_lock2 <= m_lock1; m_lock3 <= m_lock2;
      m_oe    <= (m_oe & w_lock) | (u_dut.u_core.u_ctrl.i_gpio_oe_oe[1:0] & ~w_lock);
      m_od    <= (m_od & w_lock) | (u_dut.u_core.u_ctrl.i_gpio_od_od[1:0] & ~w_lock);
      m_fix   <= {w_alt[3:2] == 2'b00 && !w_sen[1], w_alt[1:0] == 2'b00 && !w_sen[0]};
      m_pad   <= o_pad_oe;
      m_dif_oe <= w_dif_oe; m_dif_od <= w_dif_od;
    end

  // LTP-001 (SVA-003): o_pad_oe of a pin locked as push-pull GPIO without safe state never changes
  // and equals the enable at the moment of locking, whatever happens on the APB and other inputs.
  as_top_pad: assert property (@(posedge i_clk_apb)
      !w_rst_n || ((m_lock3 & m_fix & ~m_od & ((o_pad_oe ^ m_pad) | (o_pad_oe ^ m_oe))) == 2'b00));
  c_top_pad: cover property (@(posedge i_clk_apb) w_rst_n && m_lock3 == 2'b01 && m_fix[0] && !m_od[0] && o_pad_oe == 2'b01 && w_dif_oe[0]);
  // LTP-002: a write that changes a locked oe or od bit is undone in the next cycle.
  as_top_undo: assert property (@(posedge i_clk_apb) 
      !w_rst_n || (((w_dif_oe & m_dif_oe) | (w_dif_od & m_dif_od)) == 2'b00));
  c_top_undo: cover property (@(posedge i_clk_apb) w_rst_n && m_dif_oe == 2'b01 && w_dif_oe == 2'b00 && w_lock == 2'b01);
  c_top_undo_od: cover property (@(posedge i_clk_apb) w_rst_n && m_dif_od == 2'b01 && w_dif_od == 2'b00 && w_lock == 2'b01);
endmodule
