// Start state of every run: the reset is asserted in the first step.
module fv_reset_start (input i_rst_n);
  initial assume (!i_rst_n);
endmodule
