// Formal property for the 32-bit edge counter of pin 0 (REQ-GPIO-018 wrap, REQ-GPIO-019 priority). Inserted into a copy of
// m_legacy_gpio_wrap.sv by run_formal.py --props. Added 2026-11-24 after the testcase audit (mutant AU9: a counter that
// saturates instead of wrapping survived every simulation test, because 2^32 events cannot be simulated).
// Statement from HDS v2.6: "The counter is 32 bits and wraps from 0xFFFF_FFFF to 0" and "If a count event and a software
// clear happen in the same cycle, the count event wins and the new value is old value + 1".
// Run with --task prove: k-induction starts from ARBITRARY register values, so the state 0xFFFF_FFFF is covered without
// simulating 2^32 events. Internal names are observed only.
// The runner uses "multiclock on", where $past() means the previous solver step, not the previous clock edge; the history
// is therefore kept in registers clocked by i_gpio_pclk and the assertions compare against them.
  reg f_past_valid = 1'b0;
  always @(posedge i_gpio_pclk) f_past_valid <= 1'b1;

  // reset: asserted until the first clock edge, released afterwards
  always @(*) begin
    if (!f_past_valid) assume(!i_gpio_pclk_rst_n);
    else               assume(i_gpio_pclk_rst_n);
  end

  wire [31:0] f_cnt0 = w_gpio_edge_count[31:0];
  reg  [31:0] f_prev_cnt;
  reg         f_prev_ev;
  reg         f_hist_valid = 1'b0;
  always @(posedge i_gpio_pclk) begin
    f_prev_cnt   <= f_cnt0;                  // counter value before this edge
    f_prev_ev    <= w_gpio_count_event[0];   // count event in the cycle before this edge
    f_hist_valid <= i_gpio_pclk_rst_n;
  end

  always @(*) if (f_hist_valid && i_gpio_pclk_rst_n && f_prev_ev) begin
    // a count event adds exactly 1 modulo 2^32, whatever software writes in the same cycle (event wins)
    a_cnt_wrap_incr: assert(f_cnt0 == f_prev_cnt + 32'd1);
    // in particular 0xFFFF_FFFF + 1 = 0 (stated separately so a saturating or sticky counter is reported by name)
    if (f_prev_cnt == 32'hFFFF_FFFF) a_cnt_wrap_zero: assert(f_cnt0 == 32'h0);
  end
  // (hold without event and clear by W1C are checked in simulation: t_cnt_basic, t_cnt_upper_bytes, t_cnt_clear_race)
