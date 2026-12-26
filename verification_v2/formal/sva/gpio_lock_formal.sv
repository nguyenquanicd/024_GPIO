// Formal wrapper of the configuration lock of m_gpio_ctrl (REQ-FUNC-020, OP-014, DEC-027).
// Configuration: 2 pins, lock, safe state and 2 alternate functions present.  The register fields
// are free inputs that may change in every cycle, which includes every write software can make.
module gpio_lock_formal (
  input  logic        i_clk_apb,
  input  logic        i_rst_n_apb,
  input  logic        i_reg_wr_en,
  input  logic        i_reg_rd_en,
  input  logic [15:0] i_reg_wr_addr,
  input  logic [31:0] i_gpio_lock_key_key,
  input  logic [31:0] i_gpio_lock_set_pin,
  input  logic [31:0] i_gpio_oe_oe,
  input  logic [31:0] i_gpio_od_od,
  input  logic [31:0] i_gpio_out_out,
  input  logic [31:0] i_gpio_safe_en_en,
  input  logic [31:0] i_gpio_safe_oe_oe,
  input  logic [31:0] i_gpio_safe_val_val,
  input  logic [1:0]  i_gpio_alt_sel0_p0,
  input  logic [1:0]  i_gpio_alt_sel0_p1,
  input  logic        i_gpio_sinj_lck_viol,
  output logic [31:0] o_gpio_lock_sts_pin,
  output logic [1:0]  o_gpio_oe,
  output logic [3:0]  o_alt_sel_nxt,
  output logic [1:0]  o_safe_en,
  output logic [1:0]  o_safe_oe,
  output logic [1:0]  o_safe_val
);

  localparam logic [15:0] LPARA_ADR_KEY = 16'h00F0;     // specification 11.3, gpio_lock_key
  localparam logic [15:0] LPARA_ADR_SET = 16'h00F4;     // specification 11.3, gpio_lock_set
  localparam logic [31:0] LPARA_KEY     = 32'hC0DE_5AFE;

  logic [31:0] w_d_oe, w_d_od, w_d_sen, w_d_soe, w_d_sval;
  logic [1:0]  w_d_alt0, w_d_alt1;
  logic        w_we_oe, w_we_od, w_we_alt0, w_we_alt1, w_we_sen, w_we_soe, w_we_sval, w_we_viol, w_d_viol;

  fv_reset_start u_start (.i_rst_n(i_rst_n_apb));
  m_gpio_ctrl #(.PARA_PIN_NUM(32'd2), .PARA_LOCK_EN(32'd1), .PARA_SAFE_EN(32'd1), .PARA_ALT_NUM(32'd2)) u_dut (
    .i_clk_apb(i_clk_apb), .i_rst_n_apb(i_rst_n_apb),
    .i_reg_wr_en(i_reg_wr_en), .i_reg_rd_en(i_reg_rd_en), .i_reg_wr_addr(i_reg_wr_addr),
    .i_gpio_lock_key_key(i_gpio_lock_key_key), .i_gpio_lock_set_pin(i_gpio_lock_set_pin),
    .i_gpio_oe_oe(i_gpio_oe_oe), .i_gpio_od_od(i_gpio_od_od), .i_gpio_out_out(i_gpio_out_out),
    .i_gpio_safe_en_en(i_gpio_safe_en_en), .i_gpio_safe_oe_oe(i_gpio_safe_oe_oe),
    .i_gpio_safe_val_val(i_gpio_safe_val_val),
    .i_gpio_alt_sel0_p0(i_gpio_alt_sel0_p0), .i_gpio_alt_sel0_p1(i_gpio_alt_sel0_p1),
    .i_gpio_sinj_lck_viol(i_gpio_sinj_lck_viol),
    .o_gpio_lock_sts_pin(o_gpio_lock_sts_pin), .o_gpio_oe(o_gpio_oe), .o_alt_sel_nxt(o_alt_sel_nxt),
    .o_safe_en(o_safe_en), .o_safe_oe(o_safe_oe), .o_safe_val(o_safe_val),
    .o_hw_wdata_gpio_oe_oe(w_d_oe), .o_hw_we_gpio_oe_oe(w_we_oe),
    .o_hw_wdata_gpio_od_od(w_d_od), .o_hw_we_gpio_od_od(w_we_od),
    .o_hw_wdata_gpio_alt_sel0_p0(w_d_alt0), .o_hw_we_gpio_alt_sel0_p0(w_we_alt0),
    .o_hw_wdata_gpio_alt_sel0_p1(w_d_alt1), .o_hw_we_gpio_alt_sel0_p1(w_we_alt1),
    .o_hw_wdata_gpio_safe_en_en(w_d_sen), .o_hw_we_gpio_safe_en_en(w_we_sen),
    .o_hw_wdata_gpio_safe_oe_oe(w_d_soe), .o_hw_we_gpio_safe_oe_oe(w_we_soe),
    .o_hw_wdata_gpio_safe_val_val(w_d_sval), .o_hw_we_gpio_safe_val_val(w_we_sval),
    .o_hw_wdata_gpio_sraw_lck_viol(w_d_viol), .o_hw_we_gpio_sraw_lck_viol(w_we_viol));

  // Models: write and read events (one cycle after the access), FSM lock (10.1), locked pins and
  // the settings as they were when their pin was locked.  Packed per pin: {val,oe,en,alt,od,oe}.
  logic        m_wr, m_rd, m_armed, m_inj, m_run;
  logic [15:0] m_adr;
  logic [1:0]  m_lock, m_lock_d, m_oe_exp;
  logic [6:0]  w_f0, w_f1, m_c0, m_c1;
  logic        w_key, w_set, w_dif0, w_dif1;

  assign w_key = m_wr && m_adr == LPARA_ADR_KEY && i_gpio_lock_key_key == LPARA_KEY;
  assign w_set = m_wr && m_adr == LPARA_ADR_SET;
  assign w_f0  = {i_gpio_safe_val_val[0], i_gpio_safe_oe_oe[0], i_gpio_safe_en_en[0], i_gpio_alt_sel0_p0, i_gpio_od_od[0], i_gpio_oe_oe[0]};
  assign w_f1  = {i_gpio_safe_val_val[1], i_gpio_safe_oe_oe[1], i_gpio_safe_en_en[1], i_gpio_alt_sel0_p1, i_gpio_od_od[1], i_gpio_oe_oe[1]};
  assign w_dif0 = m_lock[0] && w_f0 != m_c0;
  assign w_dif1 = m_lock[1] && w_f1 != m_c1;

  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb)
    if (!i_rst_n_apb) begin
      {m_wr, m_rd, m_armed, m_inj, m_run} <= '0;
      m_adr <= '0; m_lock <= '0; m_lock_d <= '0; m_oe_exp <= '0; m_c0 <= '0; m_c1 <= '0;
    end
    else begin
      m_wr <= i_reg_wr_en; m_rd <= i_reg_rd_en; m_adr <= i_reg_wr_addr; m_inj <= i_gpio_sinj_lck_viol; m_run <= 1'b1;
      m_armed  <= w_key || (m_armed && !m_wr && !m_rd);
      m_lock   <= m_lock | ({2{w_set && m_armed}} & i_gpio_lock_set_pin[1:0]);
      m_lock_d <= m_lock;
      if (!m_lock[0]) m_c0 <= w_f0;
      if (!m_lock[1]) m_c1 <= w_f1;
      m_oe_exp <= {m_c1[0] && !(m_c1[1] && i_gpio_out_out[1]), m_c0[0] && !(m_c0[1] && i_gpio_out_out[0])};
    end

  // LCK-001: a pin is locked exactly by a gpio_lock_set write directly after a valid key write, and
  // stays locked until reset; an access in between, a wrong key or no key locks nothing.
  as_lock_state: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || (o_gpio_lock_sts_pin == {30'd0, m_lock} && (m_lock_d & ~o_gpio_lock_sts_pin[1:0]) == 2'b00));
  c_lock_state: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_lock_d == 2'b01 && o_gpio_lock_sts_pin == 32'd3);
  c_lock_rekey: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_armed && w_key && o_gpio_lock_sts_pin == 32'd0);
  c_lock_disarm: cover property (@(posedge i_clk_apb) i_rst_n_apb && w_set && !m_armed && w_we_viol && o_gpio_lock_sts_pin == 32'd0);
  // LCK-002: the selection and the safe settings of a locked pin that leave the module keep the
  // values of the moment of locking in every cycle, also in the cycle of a violating write.
  as_lock_out: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || ((!m_lock[0] || {o_safe_val[0], o_safe_oe[0], o_safe_en[0], o_alt_sel_nxt[1:0]} == m_c0[6:2]) &&
                       (!m_lock[1] || {o_safe_val[1], o_safe_oe[1], o_safe_en[1], o_alt_sel_nxt[3:2]} == m_c1[6:2])));
  c_lock_out: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_lock == 2'b11 && w_f0[6:2] == ~m_c0[6:2] && w_f1[6:2] == ~m_c1[6:2] && o_safe_en == 2'b10);
  // LCK-003: o_gpio_oe of a locked pin follows the locked enable and open-drain settings; only the
  // output data of an open-drain pin moves it (SVA-003).
  as_lock_oe: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || ((m_lock_d & (o_gpio_oe ^ m_oe_exp)) == 2'b00));
  c_lock_oe: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_lock_d == 2'b11 && w_f0[1:0] == ~m_c0[1:0] && o_gpio_oe == 2'b01);
  // LCK-004: a changed locked field is reloaded in the cycle in which the change is visible: the
  // locked bits return to their value and the bits of unlocked pins are kept.
  as_lock_undo: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || !m_run ||
      ((!(m_lock[0] && w_f0[0] != m_c0[0]) || (w_we_oe && w_d_oe[0] == m_c0[0] && w_d_oe[31:2] == i_gpio_oe_oe[31:2] && w_d_oe[1] == (m_lock[1] ? m_c1[0] : i_gpio_oe_oe[1]))) &&
       (!(m_lock[0] && w_f0[1] != m_c0[1]) || (w_we_od && w_d_od[0] == m_c0[1] && w_d_od[31:2] == i_gpio_od_od[31:2] && w_d_od[1] == (m_lock[1] ? m_c1[1] : i_gpio_od_od[1]))) &&
       (!(m_lock[0] && w_f0[3:2] != m_c0[3:2]) || (w_we_alt0 && w_d_alt0 == m_c0[3:2])) &&
       (!(m_lock[1] && w_f1[3:2] != m_c1[3:2]) || (w_we_alt1 && w_d_alt1 == m_c1[3:2])) &&
       (!(m_lock[0] && w_f0[4] != m_c0[4]) || (w_we_sen && w_d_sen[0] == m_c0[4] && w_d_sen[31:2] == i_gpio_safe_en_en[31:2] && w_d_sen[1] == (m_lock[1] ? m_c1[4] : i_gpio_safe_en_en[1]))) &&
       (!(m_lock[0] && w_f0[5] != m_c0[5]) || (w_we_soe && w_d_soe[0] == m_c0[5] && w_d_soe[31:2] == i_gpio_safe_oe_oe[31:2] && w_d_soe[1] == (m_lock[1] ? m_c1[5] : i_gpio_safe_oe_oe[1]))) &&
       (!(m_lock[0] && w_f0[6] != m_c0[6]) || (w_we_sval && w_d_sval[0] == m_c0[6] && w_d_sval[31:2] == i_gpio_safe_val_val[31:2] && w_d_sval[1] == (m_lock[1] ? m_c1[6] : i_gpio_safe_val_val[1])))));
  c_lock_undo: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_lock == 2'b01 && w_f0 == ~m_c0 && w_we_oe && w_we_od && w_we_alt0 && w_we_sen && w_we_soe && w_we_sval);
  // LCK-005: without a violation no field of an unlocked configuration is reloaded.
  as_lock_quiet: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || !m_run || w_dif0 || w_dif1 || !(w_we_oe || w_we_od || w_we_alt0 || w_we_alt1 || w_we_sen || w_we_soe || w_we_sval));
  c_lock_quiet: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_run && m_lock == 2'b01 && w_f1 != m_c1 && !w_dif0 && !w_we_oe);
  // LCK-006: the violation flag is set for a changed locked bit, for a gpio_lock_set write without
  // the key and for a rising injection bit, and for nothing else.
  as_lock_viol: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || (w_we_viol == (w_dif0 || w_dif1 || (w_set && !m_armed) || (i_gpio_sinj_lck_viol && !m_inj)) && (!w_we_viol || w_d_viol)));
  c_lock_viol: cover property (@(posedge i_clk_apb) i_rst_n_apb && w_dif1 && !w_set && !i_gpio_sinj_lck_viol && w_we_viol);
endmodule
