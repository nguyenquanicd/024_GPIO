module m_legacy_gpio_int (
    input  logic  [7:0] i_gpio_int_in,   // Interrupt inputs from GPIO pins
    output logic   o_gpio_int_out,   // Synchronized interrupt outputs
    output logic        o_gpio_wake_int    // Combined interrupt signal for CPU
);

assign o_gpio_int_out = |i_gpio_int_in;  // OR all GPIO interrupt inputs
assign o_gpio_wake_int = |i_gpio_int_in; // For simplicity, use the same

endmodule