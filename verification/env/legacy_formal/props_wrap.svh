// Formal properties for the capture FIFO and the DMA handshake (plan section 7). Inserted into a copy of m_legacy_gpio_wrap.sv.
// Statements come from REQ-GPIO-026..032; internal names are used only to observe the state (white-box view for formal).
  reg f_past_valid = 1'b0;
  always @(posedge i_gpio_pclk) f_past_valid <= 1'b1;

  // ---- environment assumptions (each one is listed in the plan, section 7)
  // reset: asserted in the first cycle, released afterwards (reset in the middle of activity is covered by simulation)
  always @(*) begin
    if (!f_past_valid) assume(!i_gpio_pclk_rst_n);
    else               assume(i_gpio_pclk_rst_n);
  end
  // APB master follows APB 3.1/3.3 (the DUT is an APB completer)
  always @(posedge i_gpio_pclk) begin
    assume(!(i_gpio_apb_penable && !i_gpio_apb_psel));
    if (f_past_valid && $past(i_gpio_apb_psel && !i_gpio_apb_penable)) begin
      assume(i_gpio_apb_psel && i_gpio_apb_penable);
      assume($stable(i_gpio_apb_paddr) && $stable(i_gpio_apb_pwrite) && $stable(i_gpio_apb_pwdata) && $stable(i_gpio_apb_pstrb));
    end
    if (f_past_valid && $past(i_gpio_apb_psel && i_gpio_apb_penable && !o_gpio_apb_pready)) begin
      assume(i_gpio_apb_psel && i_gpio_apb_penable);
      assume($stable(i_gpio_apb_paddr) && $stable(i_gpio_apb_pwrite) && $stable(i_gpio_apb_pwdata) && $stable(i_gpio_apb_pstrb));
    end
    if (f_past_valid && $past(i_gpio_apb_psel && i_gpio_apb_penable && o_gpio_apb_pready))
      assume(!i_gpio_apb_penable);
  end
  // the acknowledge is low in the first cycle (no transfer is in progress after reset)
  always @(*) if (!f_past_valid) assume(!i_gpio_dma_ack);
  // DMA side follows the 4-phase protocol: the acknowledge rises only while the request is high and falls only after the request fell
  always @(posedge i_gpio_pclk) if (f_past_valid) begin
    if (!$past(i_gpio_dma_ack) && i_gpio_dma_ack) assume(o_gpio_dma_req);
    if ($past(i_gpio_dma_ack) && !i_gpio_dma_ack) assume(!$past(o_gpio_dma_req));
  end

  // ---- REQ-GPIO-026: FIFO of 4 entries, a push into a full FIFO changes nothing
  wire [2:0] f_occ = reg_gpio_cap_wptr - reg_gpio_cap_rptr;
  always @(posedge i_gpio_pclk) if (f_past_valid && i_gpio_pclk_rst_n) begin
    a_fifo_occupancy: assert(f_occ <= 3'd4);
    if ($past(w_gpio_cap_wr && w_gpio_cap_full && w_gpio_cap_ctl_en) && !$past(w_gpio_dma_pop) && w_gpio_cap_ctl_en) begin
      a_fifo_no_overwrite: assert(reg_gpio_cap_wptr == $past(reg_gpio_cap_wptr));
      a_fifo_keep0: assert(reg_gpio_cap_fifo[0] == $past(reg_gpio_cap_fifo[0]));
      a_fifo_keep1: assert(reg_gpio_cap_fifo[1] == $past(reg_gpio_cap_fifo[1]));
      a_fifo_keep2: assert(reg_gpio_cap_fifo[2] == $past(reg_gpio_cap_fifo[2]));
      a_fifo_keep3: assert(reg_gpio_cap_fifo[3] == $past(reg_gpio_cap_fifo[3]));
    end
    // REQ-GPIO-027: a dropped pixel is reported
    a_drop_reported: assert(!(w_gpio_cap_wr && w_gpio_cap_full && !w_gpio_cap_ovr_we));
  end

  // ---- REQ-GPIO-029: 4-phase handshake
  always @(posedge i_gpio_pclk) if (f_past_valid && i_gpio_pclk_rst_n) begin
    // the request is never raised for an empty FIFO
    a_req_needs_entry: assert(!o_gpio_dma_req || !w_gpio_cap_empty);
    // the request stays high until the acknowledge is seen (unless the capture was disabled)
    if ($past(o_gpio_dma_req) && !$past(i_gpio_dma_ack) && $past(w_gpio_cap_ctl_en) && w_gpio_cap_ctl_en)
      a_req_held: assert(o_gpio_dma_req);
    // the request falls after the acknowledge rose
    if ($past(o_gpio_dma_req) && $past(i_gpio_dma_ack) && $past(w_gpio_cap_ctl_en))
      a_req_falls: assert(!o_gpio_dma_req);
    // a new request needs the acknowledge to have been low at the decision cycle
    if (!$past(o_gpio_dma_req) && o_gpio_dma_req)
      a_req_rise_ack_low: assert(!$past(i_gpio_dma_ack));
  end

  // ---- REQ-GPIO-030: one pop per acknowledge rise, no pop otherwise
  always @(posedge i_gpio_pclk) if (f_past_valid && i_gpio_pclk_rst_n) begin
    if ($past(w_gpio_dma_pop) && $past(w_gpio_cap_ctl_en) && w_gpio_cap_ctl_en)
      a_pop_moves_head: assert(reg_gpio_cap_rptr == $past(reg_gpio_cap_rptr) + 3'd1);
    if (!$past(w_gpio_dma_pop) && $past(w_gpio_cap_ctl_en) && w_gpio_cap_ctl_en)
      a_no_pop_no_move: assert(reg_gpio_cap_rptr == $past(reg_gpio_cap_rptr));
    a_pop_once: assert(!(w_gpio_dma_pop && $past(w_gpio_dma_pop)));
    a_head_zero_when_empty: assert(!w_gpio_cap_empty || w_gpio_cap_data == 8'h00);
  end

  // ---- REQ-GPIO-028: disabling the capture flushes everything
  always @(posedge i_gpio_pclk) if (f_past_valid && i_gpio_pclk_rst_n && $past(!w_gpio_cap_ctl_en)) begin
    a_flush_empty: assert(w_gpio_cap_empty);
    a_flush_req: assert(!o_gpio_dma_req);
    a_flush_pipe: assert(reg_gpio_cap_wr_pipe == 4'b0000);
  end

  // ---- REQ-GPIO-017: the wake output equals the interrupt output
  always @(*) a_wake_alias: assert(o_gpio_wake_int == o_gpio_int);

  // ---- covers (non-vacuity)
  always @(posedge i_gpio_pclk) if (f_past_valid && i_gpio_pclk_rst_n) begin
    c_fifo_full_push: cover(w_gpio_cap_wr && w_gpio_cap_full);
    c_req_ack_cycle: cover($past(o_gpio_dma_req) && $past(i_gpio_dma_ack) && !o_gpio_dma_req);
    c_pop: cover(w_gpio_dma_pop);
    c_abort_with_entries: cover($past(!w_gpio_cap_ctl_en) && $past(!w_gpio_cap_empty));
    c_four_entries: cover(f_occ == 3'd4);
    c_int_high: cover(o_gpio_int);
  end
