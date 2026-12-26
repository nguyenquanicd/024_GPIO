// Formal wrapper of m_gpio_hs: FSM hs of specification 10.1 (REQ-IF-002, SVA-001, module file M04).
// All inputs are free.  Models: m_req, m_ack, m_en, m_pend (previous cycle), m_wait (the state
// "wait for acknowledge low" of the FSM table), m_open (acknowledge not yet seen low after o_done).
module gpio_hs_formal (
  input  logic i_clk_apb,
  input  logic i_rst_n_apb,
  input  logic i_en,
  input  logic i_pend,
  input  logic i_ack,
  output logic o_done,
  output logic o_req
);

  logic m_req, m_ack, m_en, m_pend, m_wait, m_wait_d, m_open;

  fv_reset_start u_start (.i_rst_n(i_rst_n_apb));
  m_gpio_hs u_dut (.i_clk_apb(i_clk_apb), .i_rst_n_apb(i_rst_n_apb), .i_en(i_en), .i_pend(i_pend),
                   .o_done(o_done), .o_req(o_req), .i_ack(i_ack));

  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb)
    if (!i_rst_n_apb) {m_req, m_ack, m_en, m_pend, m_wait, m_wait_d, m_open} <= '0;
    else begin
      m_req <= o_req; m_ack <= i_ack; m_en <= i_en; m_pend <= i_pend; m_wait_d <= m_wait;
      m_wait <= i_en && i_ack && (o_req || m_wait);
      m_open <= i_ack && (o_done || m_open);
    end

  // HS-001: the request rises only after a cycle with enable, pending work and acknowledge low,
  // and it does rise then unless the FSM still waits for the acknowledge to fall.
  as_hs_rise: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || m_req || (o_req == (m_en && m_pend && !m_ack && !m_wait_d)));
  c_hs_rise: cover property (@(posedge i_clk_apb) i_rst_n_apb && !m_req && o_req);
  // HS-002: the request holds while the acknowledge is low; it falls in the cycle after the
  // acknowledge is seen high, or after the enable is dropped.
  as_hs_fall: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || !m_req || (o_req == (m_en && !m_ack)));
  c_hs_fall: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_req && !o_req && m_ack && m_en);
  c_hs_withdraw: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_req && !o_req && !m_ack && !m_en);
  // HS-003: o_done exactly when an enabled request sees the acknowledge, once per acknowledge.
  as_hs_done: assert property (@(posedge i_clk_apb)
      (o_done == (o_req && i_en && i_ack)) && !(o_done && m_open));
  c_hs_done: cover property (@(posedge i_clk_apb) i_rst_n_apb && o_done && !m_open && m_req);
  // HS-004: reset value of both outputs (M04 port table).
  as_hs_reset: assert property (@(posedge i_clk_apb) i_rst_n_apb || (!o_req && !o_done));
  c_hs_reset: cover property (@(posedge i_clk_apb) !i_rst_n_apb && m_open == 1'b0 && !o_req && i_ack);
endmodule
