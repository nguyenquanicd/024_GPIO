// Formal properties for the register bank (plan section 7): hardware priority and write-1-to-clear semantics.
// Inserted into a copy of m_legacy_gpio_csr.sv (PARA_ASYNCHRONOUS = 0). REQ-GPIO-013 (RAW_INT), REQ-GPIO-019 (counter), REQ-GPIO-027 (OVR).
  reg f_past_valid = 1'b0;
  always @(posedge i_clk_apb) f_past_valid <= 1'b1;

  // assumptions: reset in the first cycle only; APB master follows APB 3.1/3.3
  always @(*) begin
    if (!f_past_valid) assume(!i_rst_n_apb);
    else               assume(i_rst_n_apb);
  end
  always @(posedge i_clk_apb) begin
    assume(!(i_apb_penable && !i_apb_psel));
    if (f_past_valid && $past(i_apb_psel && !i_apb_penable)) begin
      assume(i_apb_psel && i_apb_penable);
      assume($stable(i_apb_paddr) && $stable(i_apb_pwrite) && $stable(i_apb_pwdata) && $stable(i_apb_pstrb));
    end
    if (f_past_valid && $past(i_apb_psel && i_apb_penable && !o_apb_pready)) begin
      assume(i_apb_psel && i_apb_penable);
      assume($stable(i_apb_paddr) && $stable(i_apb_pwrite) && $stable(i_apb_pwdata) && $stable(i_apb_pstrb));
    end
    if (f_past_valid && $past(i_apb_psel && i_apb_penable && o_apb_pready))
      assume(!i_apb_penable);
  end

  always @(posedge i_clk_apb) if (f_past_valid && i_rst_n_apb && $past(i_rst_n_apb)) begin
    // hardware update wins over software (REQ-GPIO-013, 019, 027)
    if ($past(i_hw_we_gpio_cap_sts_ovr))   a_ovr_hw_priority: assert(reg_gpio_cap_sts_ovr == $past(i_hw_wdata_gpio_cap_sts_ovr));
    if ($past(i_hw_we_gpio_raw_int_intr0)) a_raw_int_hw_priority: assert(reg_gpio_raw_int_intr0 == $past(i_hw_wdata_gpio_raw_int_intr0));
    if ($past(i_hw_we_gpio_edge_count_0_count)) a_cnt_hw_priority: assert(reg_gpio_edge_count_0_count == $past(i_hw_wdata_gpio_edge_count_0_count));
    // write-1-to-clear when hardware is idle, hold otherwise
    if (!$past(i_hw_we_gpio_cap_sts_ovr) && $past(w_we_gpio_cap_sts && reg_wmask[1] && reg_wdata[1]))
      a_ovr_w1c: assert(!reg_gpio_cap_sts_ovr);
    if (!$past(i_hw_we_gpio_cap_sts_ovr) && !$past(w_we_gpio_cap_sts))
      a_ovr_hold: assert(reg_gpio_cap_sts_ovr == $past(reg_gpio_cap_sts_ovr));
    if (!$past(i_hw_we_gpio_raw_int_intr0) && $past(w_we_gpio_raw_int && reg_wmask[0] && reg_wdata[0]))
      a_raw_w1c: assert(!reg_gpio_raw_int_intr0);
    if (!$past(i_hw_we_gpio_raw_int_intr0) && !$past(w_we_gpio_raw_int))
      a_raw_hold: assert(reg_gpio_raw_int_intr0 == $past(reg_gpio_raw_int_intr0));
  end

  // covers (non-vacuity): hardware set and software clear in the same cycle
  always @(posedge i_clk_apb) if (f_past_valid && i_rst_n_apb) begin
    c_ovr_race: cover(i_hw_we_gpio_cap_sts_ovr && w_we_gpio_cap_sts && reg_wmask[1] && reg_wdata[1]);
    c_raw_race: cover(i_hw_we_gpio_raw_int_intr0 && w_we_gpio_raw_int && reg_wmask[0] && reg_wdata[0]);
    c_cnt_race: cover(i_hw_we_gpio_edge_count_0_count && w_we_gpio_edge_count_0);
  end
