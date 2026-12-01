// REQ-GPIO-018/019: all eight 32-bit counters increment modulo 2^32.
reg g3_past_valid = 0;
always @(posedge i_gpio_pclk) g3_past_valid <= 1;
for (genvar g3_pin=0; g3_pin<8; g3_pin=g3_pin+1) begin : g3_counter
  wire [31:0] count = w_gpio_edge_count[32*g3_pin +: 32];
  always @(posedge i_gpio_pclk) if (g3_past_valid && i_gpio_pclk_rst_n &&
                                    $past(i_gpio_pclk_rst_n)) begin
    if ($past(w_gpio_count_event[g3_pin])) begin
      assert(count == ($past(count) + 32'd1));
      if ($past(count)==32'hffff_ffff) assert(count==32'd0);
    end
    cover($past(w_gpio_count_event[g3_pin]));
  end
end
