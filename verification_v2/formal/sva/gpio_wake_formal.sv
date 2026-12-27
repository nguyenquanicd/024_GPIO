// Formal wrapper of the wake-clear handshake: m_gpio_ctrl (APB side) + m_gpio_aon (AON side)
// (REQ-FUNC-013, CDC-004, CDC-006, DEC-028, 11.2.9, WF-020).
// The two clocks are free inputs: every order and ratio of their edges, and a stopped clock, is
// included.  The synchronizer cells are replaced by fv_sync_cells.sv, where a bit that changed
// since the last clock edge may arrive one cycle late (metastability).  Both resets may fall and
// rise at any time and independently (7.2); P_S is PARA_SYNC_STAGES.
module gpio_wake_formal #(parameter logic [31:0] P_S = 32'd2) (
  input  logic        i_clk_apb,
  input  logic        i_rst_apb_pin,
  input  logic        i_clk_aon,
  input  logic        i_rst_aon_pin,
  input  logic        i_reg_wr_en,
  input  logic [15:0] i_reg_wr_addr,
  input  logic [31:0] i_gpio_wake_clr_clr,
  input  logic [1:0]  i_pad_in,
  input  logic [1:0]  i_wake_en,
  input  logic [1:0]  i_wake_fall,
  input  logic [1:0]  i_wake_both,
  output logic [31:0] o_gpio_wake_sts_pin,
  output logic [1:0]  o_wake_sts,
  output logic        o_int_wake
);

  localparam logic [15:0] LPARA_ADR_CLR = 16'h00B0;      // specification 11.3, gpio_wake_clr
  localparam logic [2:0]  LPARA_AON     = P_S[2:0] + 3'd3;  // AON cycles of a clear (DEC-028)
  localparam logic [3:0]  LPARA_RST     = {1'b0, P_S[2:0]} + 4'd5;  // AON cycles after a reset of either domain
  localparam logic [2:0]  LPARA_APB     = P_S[2:0];         // APB cycles after the AON part, before the next access edge

  // Resets as in m_gpio_top: asserted at once, released by the reset synchronizer of the domain.
  logic i_rst_n_apb, i_rst_n_aon;
  m_vlsit_rst_sync_scan #(.PARA_RST_SYNC_TYPE(P_S)) u_rst_apb (
    .i_clk_dst(i_clk_apb), .i_rst_n_src(i_rst_apb_pin), .i_scan_mode(1'b0), .o_rst_n_dst(i_rst_n_apb));
  m_vlsit_rst_sync_scan #(.PARA_RST_SYNC_TYPE(P_S)) u_rst_aon (
    .i_clk_dst(i_clk_aon), .i_rst_n_src(i_rst_aon_pin), .i_scan_mode(1'b0), .o_rst_n_dst(i_rst_n_aon));

  logic       w_req, w_ack, w_vld, w_rdy, w_rst_hs, w_rst_lvl;
  logic [1:0] w_mask, w_lvl;

  fv_reset_start u_start0 (.i_rst_n(i_rst_apb_pin));
  fv_reset_start u_start1 (.i_rst_n(i_rst_aon_pin));
  m_vlsit_rst_sync_scan #(.PARA_RST_SYNC_TYPE(P_S)) u_rst_hs (
    .i_clk_dst(i_clk_aon), .i_rst_n_src(i_rst_apb_pin & i_rst_aon_pin), .i_scan_mode(1'b0), .o_rst_n_dst(w_rst_hs));
  m_gpio_rst_lvl #(.PARA_SYNC_STAGES(P_S)) u_rst_lvl (
    .i_clk_aon(i_clk_aon), .i_rst_n_aon(i_rst_n_aon), .i_rst_n_pin(i_rst_aon_pin), .i_dft_scan_mode(1'b0), .o_rst_n_lvl(w_rst_lvl));
  m_gpio_ctrl #(.PARA_PIN_NUM(32'd2), .PARA_WAKE_EN(32'd1), .PARA_SYNC_STAGES(P_S)) u_ctrl (
    .i_clk_apb(i_clk_apb), .i_rst_n_apb(i_rst_n_apb), .i_reg_wr_en(i_reg_wr_en), .i_reg_wr_addr(i_reg_wr_addr),
    .i_gpio_wake_clr_clr(i_gpio_wake_clr_clr), .i_wake_sts(o_wake_sts), .i_clr_ack_tgl(w_ack), .i_clr_rdy(w_rdy),
    .o_clr_req_tgl(w_req), .o_clr_mask(w_mask), .o_gpio_wake_sts_pin(o_gpio_wake_sts_pin));
  m_gpio_aon #(.PARA_PIN_NUM(32'd2), .PARA_DBNC_EN(32'd0), .PARA_WAKE_EN(32'd1), .PARA_SYNC_STAGES(P_S)) u_aon (
    .i_clk_aon(i_clk_aon), .i_rst_n_aon(i_rst_n_aon), .i_rst_n_lvl(w_rst_lvl), .i_pad_in(i_pad_in),
    .i_wake_en(i_wake_en), .i_wake_fall(i_wake_fall), .i_wake_both(i_wake_both),
    .i_clr_req_tgl(w_req), .i_clr_mask(w_mask), .o_clr_ack_tgl(w_ack), .i_rst_n_hs(w_rst_hs), .o_clr_rdy(w_rdy), .o_lvl_aon(w_lvl), .o_vld_aon(w_vld),
    .o_wake_sts(o_wake_sts), .o_int_wake(o_int_wake));

  // ---- CLK-APB models ----
  logic       m_evt, m_evt_d, m_req_d, m_ok, m_ok_d, m_due, w_wr, w_tgl, w_ok, m_wr_d;
  logic [1:0] m_mask_d, m_wmask, m_acc, m_poll_arm, m_poll_pin;
  logic       m_poll, m_poll_d, m_pok, m_pok_d, w_poll_ok;
  logic [2:0] m_apb_cnt, m_apb_age, m_aon_quiet, w_cnt;
  logic       m_settled, m_settled_aon;
  logic [3:0] m_rst_cnt;
  logic       w_aon_done, m_ack_d, m_ack_d2;
  // ---- CLK-AON models ----
  logic       m_req_aon, m_applied, m_void, m_ack_p, m_vld_d, m_run, w_new, w_start;
  logic [1:0] m_acc_aon, m_sts_p, m_mask_p, m_set_p, m_lvl_d, w_rise, w_fall, w_set;
  logic [5:0] m_cfg_d;
  logic [2:0] m_aon_cnt, m_cfg_cnt;
  logic       m_stable_p;
  logic [13:0] m_mask_h;                                 // mask of the last 7 AON cycles
  logic [1:0]  w_mask_seen;
  logic        w_mask_held;                              // same mask in the last P_S + 2 AON cycles
  logic        m_clr_ok;                                 // the clear in progress was accepted after the bound

  assign w_wr  = i_reg_wr_en && i_reg_wr_addr == LPARA_ADR_CLR;
  assign w_tgl = w_req != m_req_d;                         // a clear was accepted at the last edge
  // The AON part of the last clear, or of the last reset, is over (at most P_S + 3 AON cycles).
  assign w_aon_done = m_rst_cnt == LPARA_RST && m_aon_cnt == LPARA_AON && w_req == m_req_aon && !w_new;
  // A write access now is later than the bound of DEC-028.
  // The count restarts with an accepted clear or an AON reset, also when no APB edge saw the AON part.
  assign w_cnt = (w_tgl || m_aon_quiet == 3'd0) ? 3'd0 : m_apb_cnt;
  assign w_ok = w_wr && w_aon_done && w_cnt >= LPARA_APB;
  // A write access now is made after software has read the cleared status as 0 (11.2.9).
  assign w_poll_ok = w_wr && m_poll_d && !w_tgl;

  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb)
    if (!i_rst_n_apb) begin
      {m_evt, m_evt_d, m_req_d, m_ok, m_ok_d, m_due, m_wr_d, m_pok, m_pok_d, m_ack_d, m_ack_d2} <= '0;
      m_mask_d <= '0; m_wmask <= '0; m_apb_cnt <= '0; m_apb_age <= '0;
    end
    else begin
      m_wr_d <= i_reg_wr_en; m_evt <= w_wr; m_evt_d <= m_evt; m_req_d <= w_req; m_mask_d <= w_mask;
      m_ok <= w_ok; m_ok_d <= m_ok; m_pok <= w_poll_ok; m_pok_d <= m_pok;
      m_wmask <= i_gpio_wake_clr_clr[1:0]; m_ack_d <= w_ack; m_ack_d2 <= m_ack_d;
      m_due <= m_due || w_tgl;
      m_apb_cnt <= !w_aon_done ? 3'd0 : (w_cnt == 3'd7 ? 3'd7 : w_cnt + 3'd1);
      m_apb_age <= m_apb_age == 3'd7 ? 3'd7 : m_apb_age + 3'd1;
    end
  // Number of accepted clears; not cleared by a reset, so that the AON side sees each one.
  always_ff @(posedge i_clk_apb) if (i_rst_n_apb && w_tgl) m_acc <= m_acc + 2'd1;
  // APB cycles since the last AON reset.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_aon)
    if (!i_rst_n_aon) m_aon_quiet <= '0;
    else m_aon_quiet <= m_aon_quiet == 3'd7 ? 3'd7 : m_aon_quiet + 3'd1;

  // Status poll of software: armed by a clear accepted after the bound, for its pins that read 1;
  // done when such a pin reads 0.  A reset of either side ends the poll.
  logic w_rst_any;
  assign w_rst_any = i_rst_n_apb && i_rst_n_aon;
  always_ff @(posedge i_clk_apb, negedge w_rst_any)
    if (!w_rst_any) {m_poll_arm, m_poll_pin, m_poll, m_poll_d} <= '0;
    else begin
      m_poll_arm <= (m_ok_d && w_tgl && m_settled) ? (w_mask & o_gpio_wake_sts_pin[1:0]) : (w_tgl ? 2'b00 : m_poll_arm);
      m_poll_pin <= o_gpio_wake_sts_pin[1:0];
      m_poll     <= !w_tgl && (m_poll || |(m_poll_arm & ~o_gpio_wake_sts_pin[1:0]));
      m_poll_d   <= !w_tgl && m_poll;
    end

  // The bound has passed once since the last reset of either domain.  Before that the toggles may
  // still settle, and a clear written then has no guarantee (SR-001, 11.2.9).
  always_ff @(posedge i_clk_apb, negedge w_rst_any)
    if (!w_rst_any) m_settled <= 1'b0;
    else m_settled <= m_settled || (w_aon_done && w_cnt >= LPARA_APB);

  // The same since the last AON reset alone.  An AON reset may fall between a returned acknowledge
  // and the acceptance of the next clear; it clears the status itself, so that clear has no guarantee.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_aon)
    if (!i_rst_n_aon) m_settled_aon <= 1'b0;
    else m_settled_aon <= m_settled_aon || m_settled;

  // AON cycles since the last reset of either domain.
  always_ff @(posedge i_clk_aon, negedge w_rst_any)
    if (!w_rst_any) m_rst_cnt <= '0;
    else m_rst_cnt <= m_rst_cnt == LPARA_RST ? LPARA_RST : m_rst_cnt + 4'd1;

  // Start of a clear as the AON side counts it.
  assign w_new   = (m_due || w_tgl) && ((m_acc + {1'b0, w_tgl}) != m_acc_aon);
  assign w_start = w_new || w_req != m_req_aon;
  // Wake edges by specification 11.2.9 and module file M01: enabled pin, selected edge, valid level.
  assign w_rise  = w_lvl & ~m_lvl_d;
  assign w_fall  = ~w_lvl & m_lvl_d;
  assign w_set   = {2{m_vld_d}} & i_wake_en & ((i_wake_both & (w_rise | w_fall)) | (~i_wake_both & i_wake_fall & w_fall) | (~i_wake_both & ~i_wake_fall & w_rise));

  always_ff @(posedge i_clk_aon, negedge i_rst_n_aon)
    if (!i_rst_n_aon) begin
      {m_ack_p, m_vld_d, m_run, m_stable_p} <= '0;
      m_sts_p <= '0; m_mask_p <= '0; m_set_p <= '0; m_lvl_d <= '0; m_aon_cnt <= '0; m_cfg_cnt <= '0;
      m_applied <= 1'b1; m_req_aon <= 1'b0;
    end
    else begin
      m_run <= 1'b1; m_ack_p <= w_ack; m_vld_d <= w_vld; m_sts_p <= o_wake_sts; m_mask_p <= w_mask;
      m_lvl_d <= w_lvl; m_set_p <= w_set; m_req_aon <= w_req;
      m_aon_cnt <= w_start ? 3'd1 : (m_aon_cnt == LPARA_AON ? LPARA_AON : m_aon_cnt + 3'd1);
      m_applied <= w_new ? !m_settled_aon : (m_applied || w_ack != m_ack_p);
      m_cfg_cnt <= {i_wake_en, i_wake_fall, i_wake_both} != m_cfg_d ? 3'd0 : (m_cfg_cnt == 3'd7 ? 3'd7 : m_cfg_cnt + 3'd1);
      m_stable_p <= m_cfg_cnt == 3'd7 && {i_wake_en, i_wake_fall, i_wake_both} == m_cfg_d;
    end
  // Every mask value that the synchronizers can still hold.
  always_ff @(posedge i_clk_aon) m_mask_h <= {m_mask_h[11:0], w_mask};
  assign w_mask_seen = m_mask_h[1:0] | m_mask_h[3:2] | m_mask_h[5:4] | m_mask_h[7:6] | m_mask_h[9:8] | m_mask_h[11:10] | m_mask_h[13:12];
  assign w_mask_held = m_mask_h[3:2] == m_mask_h[1:0] && m_mask_h[5:4] == m_mask_h[1:0] && m_mask_h[7:6] == m_mask_h[1:0]
                    && (P_S == 32'd2 || m_mask_h[9:8] == m_mask_h[1:0]);
  always_ff @(posedge i_clk_aon, negedge i_rst_n_aon)
    if (!i_rst_n_aon) m_clr_ok <= 1'b0;
    else if (w_new) m_clr_ok <= m_settled_aon;
  always_ff @(posedge i_clk_aon) begin
    m_cfg_d   <= {i_wake_en, i_wake_fall, i_wake_both};
    m_acc_aon <= m_acc + {1'b0, w_tgl && i_rst_n_apb};
  end
  // A clear that an APB reset interrupts is not due any more.
  always_ff @(posedge i_clk_aon, negedge i_rst_n_apb)
    if (!i_rst_n_apb) m_void <= 1'b1;
    else if (w_new) m_void <= 1'b0;

  // ---- Assumptions (APB side of u_csr, specification 6.3 and 7.2) ----
  // An APB transfer takes at least two cycles, so two write strobes are never in adjacent cycles.
  am_apb_gap: assume property (@(posedge i_clk_apb) !i_rst_n_apb || !(i_reg_wr_en && m_wr_d));
  // The first access is made 4 cycles after the release of i_rst_n_apb at the top; the reset
  // synchronizer uses P_S of them.
  am_first_access: assume property (@(posedge i_clk_apb) !i_rst_n_apb || !i_reg_wr_en || (m_apb_age >= 3'd5 - P_S[2:0]));

  // ---- Assertions ----
  // WCL-001 (CDC-004): the request toggles only for a gpio_wake_clr write and with its pins; the
  // mask is stable in every other cycle.
  as_wcl_req: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || (w_tgl ? (m_evt_d && w_mask == m_wmask) : (w_mask == m_mask_d)));
  c_wcl_req: cover property (@(posedge i_clk_apb) i_rst_n_apb && w_tgl && w_mask == 2'b10 && m_mask_d == 2'b01);
  // WCL-002 (DEC-028): a write is not accepted before the acknowledge of the previous clear returned.
  as_wcl_busy: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || !w_tgl || !m_settled_aon || m_ack_d2 == m_req_d);
  c_wcl_busy: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_evt_d && !w_tgl && m_settled && m_wmask == 2'b11 && w_req);
  // WCL-003 (DEC-028): a write after the bound of P_S + 3 AON and P_S + 2 APB cycles is accepted.
  as_wcl_accept: assert property (@(posedge i_clk_apb) !i_rst_n_apb || !m_ok_d || (w_tgl && w_mask == m_wmask));
  c_wcl_accept: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_ok_d && w_tgl && m_acc == 2'd2);
  // WCL-004 (11.2.9): a write made after the status of a cleared pin was read as 0 is accepted.
  as_wcl_poll: assert property (@(posedge i_clk_apb) !w_rst_any || !m_pok_d || (w_tgl && w_mask == m_wmask));
  c_wcl_poll: cover property (@(posedge i_clk_apb) w_rst_any && m_pok_d && w_tgl && w_mask == 2'b01);
  // WCL-005: an accepted clear is applied and acknowledged within P_S + 3 AON cycles.
  as_wcl_done: assert property (@(posedge i_clk_aon)
      !i_rst_n_aon || !i_rst_n_apb || m_void || w_start || m_aon_cnt != LPARA_AON || (w_ack == w_req && (m_applied || w_ack != m_ack_p)));
  c_wcl_done: cover property (@(posedge i_clk_aon) i_rst_n_aon && i_rst_n_apb && !m_void && !w_start && m_aon_cnt == LPARA_AON && m_applied && w_ack && o_wake_sts == 2'b10);
  // WCL-006 (REQ-FUNC-013, WF-020): the status falls only for the pins of a clear in the cycle in
  // which the acknowledge toggles; with settled wake settings it is exactly
  // (status without the cleared pins) or new wake edges, and o_int_wake is the OR of the status.
  // No pin outside a mask of the last 7 AON cycles is ever cleared.  The exact value is checked for a
  // mask held during the handshake; as_wcl_held proves that for every clear with a guarantee.
  as_wcl_sts: assert property (@(posedge i_clk_aon)
      !i_rst_n_aon || !m_run ||
      ((m_sts_p & ~({2{w_ack != m_ack_p}} & w_mask_seen) & ~o_wake_sts) == 2'b00 &&
       (m_void || !w_mask_held || !m_stable_p || o_wake_sts == ((m_sts_p & ~({2{w_ack != m_ack_p}} & m_mask_p)) | m_set_p)) &&
       o_int_wake == (o_wake_sts != 2'b00)));
  c_wcl_sts: cover property (@(posedge i_clk_aon) i_rst_n_aon && m_stable_p && w_ack != m_ack_p && m_mask_p == 2'b11 && m_sts_p == 2'b11 && m_set_p == 2'b01 && o_wake_sts == 2'b01);
  // WCL-007 (CDC-004): the mask that the AON side uses did not change since the clear was accepted.
  as_wcl_mask: assert property (@(posedge i_clk_aon)
      !i_rst_n_aon || !i_rst_n_apb || !m_run || m_void || w_ack == m_ack_p || w_start || w_mask == m_mask_p);
  // WCL-008 (CDC-004): the mask of a clear accepted after the bound is held for P_S + 2 AON cycles.
  as_wcl_held: assert property (@(posedge i_clk_aon)
      !i_rst_n_aon || !i_rst_n_apb || !m_run || m_void || !m_clr_ok || w_ack == m_ack_p || w_mask_held);
  c_wcl_held: cover property (@(posedge i_clk_aon) i_rst_n_aon && i_rst_n_apb && m_run && !m_void && m_clr_ok && w_ack != m_ack_p && m_mask_p == 2'b01 && m_mask_h[11:10] == 2'b10);
  c_wcl_mask: cover property (@(posedge i_clk_aon) i_rst_n_aon && i_rst_n_apb && !m_void && w_ack != m_ack_p && w_mask == 2'b10 && m_mask_p == 2'b10);
endmodule
