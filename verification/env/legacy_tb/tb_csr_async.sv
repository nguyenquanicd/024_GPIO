`timescale 1ns/1ps
// Testcase     : t_csr_async_access (configuration cfg_async_csr)
// Purpose      : the CSR in asynchronous mode (PARA_ASYNCHRONOUS = 1) is accessible over APB across an asynchronous register clock.
// Software flow:
//   1. Instantiate m_legacy_gpio_csr alone; APB clock 100 MHz, register clock from +REGHALF (asynchronous); reset both.
//   2. Read every read/write register (reset values).
//   3. 80 times: write a random word with a random PSTRB to a random read/write register, wait 0..6 cycles, read it back.
// Checkpoints  :
//   - reset value of every read/write register (register description)
//   - every readback equals the last written value, masked by the byte strobes and the field widths
// Requirements : REQ-GPIO-023
// Expected values come from the register description, never from the RTL. Pass rule: any mismatch prints TB_RESULT: FAIL.
// Original description: CSR in asynchronous mode (PARA_ASYNCHRONOUS = 1), configuration cfg_async_csr (plan test t_csr_async_access, REQ-GPIO-023). Random APB reads and writes of the read/write registers across an asynchronous register clock; the expected value is the last written value masked by the byte strobes and the field widths of the register description. +SEED, +REGHALF (ns).
module tb_csr_async;
  integer seed = 1;
  real reg_half = 6.5;
  logic apb_clk = 0, reg_clk = 0, apb_rst_n = 0, reg_rst_n = 0;
  always #5 apb_clk = ~apb_clk;
  initial begin if ($value$plusargs("REGHALF=%f", reg_half)) ; end
  always #(reg_half) reg_clk = ~reg_clk;
  logic psel = 0, penable = 0, pwrite = 0; logic [15:0] paddr = 0; logic [31:0] pwdata = 0; logic [3:0] pstrb = 4'hF;
  logic pready, pslverr; logic [31:0] prdata;
  logic [7:0] oe_q, out_q, ctl_q, en_q, inj_q, cnt_en_q, cnt_fall_q; logic [15:0] mode_q; logic [1:0] dly_q; logic cap_en_q;
  m_legacy_gpio_csr #(.PARA_ASYNCHRONOUS(32'd1)) dut (
    .i_clk_apb(apb_clk), .i_rst_n_apb(apb_rst_n), .i_clk_reg(reg_clk), .i_rst_n_reg(reg_rst_n),
    .i_apb_psel(psel), .i_apb_penable(penable), .i_apb_pwrite(pwrite), .i_apb_paddr(paddr), .i_apb_pwdata(pwdata),
    .i_apb_pstrb(pstrb), .i_apb_pprot(3'b000), .o_apb_pready(pready), .o_apb_pslverr(pslverr), .o_apb_prdata(prdata),
    .i_protect_en(1'b0), .i_slverr_en(1'b0), .o_gpio_oe_en(oe_q), .o_gpio_out_out(out_q), .o_gpio_ctl_sync_en(ctl_q),
    .o_gpio_int_en_intr_a(en_q), .o_gpio_int_inj_intr_a(inj_q), .o_gpio_int_mode_mode(mode_q), .o_gpio_cnt_en_en(cnt_en_q),
    .o_gpio_cnt_fall_fall(cnt_fall_q), .o_gpio_cap_ctl_dly(dly_q), .o_gpio_cap_ctl_en(cap_en_q));

  integer fails = 0, checks = 0, guard;
  task automatic chk(input string what, input logic [31:0] got, input logic [31:0] exp);
    checks++;
    if (got !== exp) begin fails++; $display("TB_RESULT: FAIL t_csr_async_access %s got %h expected %h", what, got, exp); end
  endtask
  task automatic apb(input logic wr, input logic [15:0] a, input logic [31:0] d, input logic [3:0] s, output logic [31:0] rd);
    @(posedge apb_clk); #1; psel = 1; penable = 0; pwrite = wr; paddr = a; pwdata = d; pstrb = s;
    @(posedge apb_clk); #1; penable = 1; guard = 0;
    while (1) begin
      @(posedge apb_clk);
      if (pready || guard > 400) break;
      guard++; #1;
    end
    rd = prdata;
    if (guard > 400) begin fails++; $display("TB_RESULT: FAIL t_csr_async_access no PREADY within 400 cycles"); end
    #1; psel = 0; penable = 0; pwrite = 0;
  endtask

  // registers under test: address, width in bits, mask of the readable field bits, shadow value
  localparam int NREG = 9;
  logic [15:0] ra [0:NREG-1];
  logic [31:0] rm [0:NREG-1];
  logic [31:0] sh [0:NREG-1];
  logic [31:0] r, d;
  logic [3:0] s;
  integer i, k, n;
  initial begin
    ra[0] = 16'h010; rm[0] = 32'h000000FF; sh[0] = 32'h0;    // OE
    ra[1] = 16'h014; rm[1] = 32'h000000FF; sh[1] = 32'h0;    // OUT
    ra[2] = 16'h01C; rm[2] = 32'h000000FF; sh[2] = 32'hFF;   // CTL (reset 0xFF)
    ra[3] = 16'h028; rm[3] = 32'h000000FF; sh[3] = 32'h0;    // INT_EN
    ra[4] = 16'h02C; rm[4] = 32'h000000FF; sh[4] = 32'h0;    // INT_INJ
    ra[5] = 16'h030; rm[5] = 32'h0000FFFF; sh[5] = 32'h0;    // INT_MODE
    ra[6] = 16'h034; rm[6] = 32'h000000FF; sh[6] = 32'h0;    // CNT_EN
    ra[7] = 16'h038; rm[7] = 32'h000000FF; sh[7] = 32'h0;    // CNT_FALL
    ra[8] = 16'h03C; rm[8] = 32'h0000000D; sh[8] = 32'h0;    // CAP_CTL (DLY[3:2], EN[0])
    if ($value$plusargs("SEED=%d", seed)) ;
    n = $urandom(seed);
    repeat (6) @(posedge apb_clk);
    apb_rst_n = 1; reg_rst_n = 1;
    repeat (12) @(posedge apb_clk);
    for (i = 0; i < NREG; i++) begin apb(0, ra[i], 0, 4'h0, r); chk($sformatf("reset value %h", ra[i]), r & rm[i], sh[i]); end
    for (k = 0; k < 80; k++) begin
      i = $urandom_range(NREG - 1, 0);
      d = $urandom; s = $urandom_range(15, 0);
      apb(1, ra[i], d, s, r);
      for (n = 0; n < 4; n++) if (s[n]) sh[i][n*8 +: 8] = d[n*8 +: 8];
      repeat ($urandom_range(6, 0)) @(posedge apb_clk);
      apb(0, ra[i], 0, 4'h0, r);
      chk($sformatf("readback %h", ra[i]), r & rm[i], sh[i] & rm[i]);
    end
    repeat (20) @(posedge apb_clk);
    // the register-clock outputs follow the written values
    chk("oe flops", oe_q, sh[0] & 32'hFF); chk("out flops", out_q, sh[1] & 32'hFF); chk("mode flops", mode_q, sh[5] & 32'hFFFF);
    chk("cap_ctl flops", {28'h0, dly_q, 1'b0, cap_en_q}, sh[8] & 32'hD);
    if (fails == 0 && checks > 0) $display("TB_RESULT: PASS t_csr_async_access (%0d checks)", checks);
    else $display("TB_RESULT: FAIL t_csr_async_access (%0d of %0d checks failed)", fails, checks);
    $finish;
  end
  initial begin #50000000; $display("TB_RESULT: FAIL t_csr_async_access timeout"); $finish; end
endmodule
