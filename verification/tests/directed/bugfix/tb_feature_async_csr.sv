`timescale 1ns/1ps
// Testcase     : tb_feature_async_csr
// Purpose      : BUG-001: the CSR in asynchronous mode (PARA_ASYNCHRONOUS = 1) elaborates with the shipped synchronizer and its APB access works.
// Software flow:
//   1. Instantiate m_legacy_gpio_csr with PARA_ASYNCHRONOUS = 1, APB clock 100 MHz and register clock about 38 MHz.
//   2. Write GPIO_OUT = 0xA5 and GPIO_OE = 0x3C over APB; observe the register outputs; read both back.
// Checkpoints  :
//   - register outputs in the register clock domain hold 0xA5 and 0x3C
//   - APB readback through the asynchronous path returns the written values
// Requirements : REQ-GPIO-023
// Expected values come from the HDS v2.6 / register table, never from the RTL.
// Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
// Header added 2026-11-24 (testcase audit); the original one-line description was:
//   Feature: BUG-001: the CSR in asynchronous mode (PARA_ASYNCHRONOUS = 1) compiles against the shipped synchronizer and its APB access works.
module tb_feature_async_csr;
  logic apb_clk = 0, reg_clk = 0, apb_rst_n = 0, reg_rst_n = 0;
  always #5 apb_clk = ~apb_clk;                        // 100 MHz
  always #13 reg_clk = ~reg_clk;                       // about 38 MHz, asynchronous to the APB clock
  logic psel = 0, penable = 0, pwrite = 0; logic [15:0] paddr = 0; logic [31:0] pwdata = 0; logic [3:0] pstrb = 4'hF;
  logic pready, pslverr; logic [31:0] prdata; logic [7:0] out_q, oe_q;
  int fails = 0, checks = 0;
  m_legacy_gpio_csr #(.PARA_ASYNCHRONOUS(32'd1)) dut (
    .i_clk_apb(apb_clk), .i_rst_n_apb(apb_rst_n), .i_clk_reg(reg_clk), .i_rst_n_reg(reg_rst_n),
    .i_apb_psel(psel), .i_apb_penable(penable), .i_apb_pwrite(pwrite), .i_apb_paddr(paddr), .i_apb_pwdata(pwdata),
    .i_apb_pstrb(pstrb), .i_apb_pprot(3'b000), .o_apb_pready(pready), .o_apb_pslverr(pslverr), .o_apb_prdata(prdata),
    .i_protect_en(1'b0), .i_slverr_en(1'b0), .o_gpio_out_out(out_q), .o_gpio_oe_en(oe_q));
  task automatic chk(input string n, input logic [31:0] got, input logic [31:0] exp);
    checks++;
    if (got !== exp) begin $display("TB_RESULT: FAIL %s got %h expected %h", n, got, exp); fails++; end
    else $display("TB_RESULT: PASS %s = %h", n, got);
  endtask
  int guard;
  task automatic apb(input logic wr, input logic [15:0] a, input logic [31:0] d, output logic [31:0] rd);
    @(posedge apb_clk); #1; psel = 1; penable = 0; pwrite = wr; paddr = a; pwdata = d;
    @(posedge apb_clk); #1; penable = 1; guard = 0;
    while (1) begin
      @(posedge apb_clk);
      if (pready || guard > 200) break;
      guard++; #1;
    end
    rd = prdata; if (guard > 200) begin $display("TB_RESULT: FAIL no_pready_timeout"); fails++; end
    #1; psel = 0; penable = 0; pwrite = 0;
  endtask
  logic [31:0] r;
  initial begin
    repeat (4) @(posedge apb_clk); apb_rst_n = 1; reg_rst_n = 1; repeat (10) @(posedge apb_clk);
    apb(1, 16'h014, 32'hA5, r); repeat (10) @(posedge apb_clk);
    chk("out_register_in_reg_domain", out_q, 8'hA5);
    apb(0, 16'h014, 0, r); chk("out_readback_through_async_path", r, 32'hA5);
    apb(1, 16'h010, 32'h3C, r); repeat (10) @(posedge apb_clk);
    chk("oe_register_in_reg_domain", oe_q, 8'h3C);
    apb(0, 16'h010, 0, r); chk("oe_readback_through_async_path", r, 32'h3C);
    if (fails == 0 && checks > 0) $display("TB_RESULT: PASS feature_async_csr (%0d checks)", checks);
    else $display("TB_RESULT: FAIL feature_async_csr (%0d of %0d checks failed)", fails, checks);
    $finish;
  end
endmodule
