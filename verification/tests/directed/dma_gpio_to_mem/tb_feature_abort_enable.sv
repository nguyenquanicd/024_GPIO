`timescale 1ns/1ps
// Testcase     : tb_feature_abort_enable
// Purpose      : Clearing EN flushes the FIFO and the request, keeps OVR, and leaves no stale pixel for the next enable.
// Software flow:
//   1. Enable capture; DMA stalled; send 5 pixels (FIFO full, OVR set).
//   2. Clear EN (abort); check; clear OVR.
//   3. Enable again and send 2 pixels with the DMA running.
// Checkpoints  :
//   - status before abort 0xB
//   - after abort: request low, CAP_STS empty with OVR kept, CAP_DATA = 0, no stale request
//   - OVR cleared by W1C
//   - after the restart exactly the 2 new pixels arrive; no protocol error
// Requirements : REQ-GPIO-028, REQ-GPIO-027
// Expected values come from the HDS v2.6 / register table, never from the RTL.
// Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
// Header added 2026-11-24 (testcase audit); the original one-line description was:
//   Feature: clearing the enable flushes the FIFO and the request, keeps the overrun flag, and leaves no stale pixel.
module tb_feature_abort_enable;
  // ---- common part of the GPIO DMA testbenches (the same text is in every file): clocks, DUT, APB master, checker, camera model, DMA model.
// Expected values in the tests come from the change request (plan version 3, section 8 of rtl_ip_report.md),
// never from the modified RTL. `HAS_CAP` selects the connection of the three new ports.
  localparam int LPARA_PCLK_HALF = 5;
  logic pclk = 0, osc = 0, prst_n = 0, orst_n = 0;
  always #(LPARA_PCLK_HALF) pclk = ~pclk;      // 100 MHz bus clock
  always #10 osc = ~osc;                       // 50 MHz filter clock

  logic [15:0] paddr = 0; logic psel = 0, penable = 0, pwrite = 0; logic [31:0] pwdata = 0; logic [3:0] pstrb = 0;
  logic [31:0] prdata; logic pready, pslverr;
  logic [7:0] pad_in = 0; logic [7:0] pad_out, pad_oe; logic gint, gwake;
  logic cap_strb = 1'b1, dma_ack = 1'b0, dma_req;
  int fails = 0;
  int checks = 0;

  m_legacy_gpio_wrap dut (
    .i_gpio_osc_clk(osc), .i_gpio_osc_clk_rst_n(orst_n), .i_gpio_pclk(pclk), .i_gpio_pclk_rst_n(prst_n),
    .i_gpio_apb_paddr(paddr), .i_gpio_apb_penable(penable), .i_gpio_apb_pprot(3'b000), .i_gpio_apb_psel(psel),
    .i_gpio_apb_pstrb(pstrb), .i_gpio_apb_pwdata(pwdata), .i_gpio_apb_pwrite(pwrite), .o_gpio_apb_prdata(prdata),
    .o_gpio_apb_pready(pready), .o_gpio_apb_pslverr(pslverr), .i_gpio_pad_in(pad_in), .o_gpio_pad_oe(pad_oe),
`ifdef HAS_CAP
    .i_gpio_cap_strb(cap_strb), .i_gpio_dma_ack(dma_ack), .o_gpio_dma_req(dma_req),
`endif
    .o_gpio_pad_out(pad_out), .o_gpio_int(gint), .o_gpio_wake_int(gwake));

  // ---- checker: one TB_RESULT line per check
  task automatic chk(input string n, input logic [31:0] got, input logic [31:0] exp);
    checks++;
    if (got !== exp) begin $display("TB_RESULT: FAIL %s got %h expected %h", n, got, exp); fails++; end
    else $display("TB_RESULT: PASS %s = %h", n, got);
  endtask

  // ---- APB master (a flag keeps two processes from using the bus together)
  bit apb_busy = 0;
  task automatic apb(input logic wr, input logic [15:0] a, input logic [31:0] d, input logic [3:0] s, output logic [31:0] rd);
    while (apb_busy) @(posedge pclk);
    apb_busy = 1;
    @(posedge pclk); #1; psel = 1; penable = 0; pwrite = wr; paddr = a; pwdata = d; pstrb = s;
    @(posedge pclk); #1; penable = 1;
    while (1) begin
      @(posedge pclk);
      if (pready) break;
      #1;
    end
    rd = prdata; #1; psel = 0; penable = 0; pwrite = 0;
    apb_busy = 0;
  endtask
  task automatic wr(input logic [15:0] a, input logic [31:0] d); logic [31:0] r; apb(1, a, d, 4'hF, r); endtask
  task automatic rd(input logic [15:0] a, output logic [31:0] r); apb(0, a, 0, 4'h0, r); endtask

  task automatic do_reset();
    prst_n = 0; orst_n = 0; repeat (4) @(posedge pclk);
    prst_n = 1; orst_n = 1; repeat (20) @(posedge pclk);
  endtask

  task automatic finish(input string n);
    if (fails == 0 && checks > 0) $display("TB_RESULT: PASS %s (%0d checks)", n, checks);
    else $display("TB_RESULT: FAIL %s (%0d of %0d checks failed)", n, fails, checks);
    $finish;
  endtask

  // ---- camera model: G = PCLK OR NOT HREF; every falling edge of G is one pixel event.
  // The data change at the falling edge plus lag_cycles; they stay valid for tp_cycles (one pixel period).
  logic [7:0] pix [0:63];
  int tp_cycles = 24;
  int lag_cycles = 0;
  task automatic send_pixels(input int first, input int n);
    for (int i = first; i < first + n; i++) begin
      @(posedge pclk); #1;
      cap_strb = 1'b0;                                   // falling edge of G
      if (lag_cycles == 0) pad_in[7:0] = pix[i];
      else begin repeat (lag_cycles) @(posedge pclk); #1; pad_in[7:0] = pix[i]; end
      repeat (tp_cycles / 2 - lag_cycles) @(posedge pclk); #1;
      cap_strb = 1'b1;                                   // rising edge of G (PCLK high)
      repeat (tp_cycles - tp_cycles / 2) @(posedge pclk);
    end
  endtask

  // ---- DMA model: on a request it reads gpio_cap_data over the APB, then runs the 4-phase handshake.
  int ack_lat = 2;
  bit dma_on = 0;
  bit dma_stall = 0;
  int got_n = 0;
  logic [7:0] got [0:63];
  int req_rises = 0;
  int proto_err = 0;
  bit abort_now = 0;                           // set by a test around a deliberate abort (enable cleared)
  always @(posedge dma_req) req_rises++;
  // protocol monitors: request stays up until the acknowledge rises; a new request needs the acknowledge low
  logic req_q = 0;
  always @(posedge pclk) begin
    req_q <= dma_req;
    if (prst_n && !abort_now && req_q && !dma_req && !dma_ack) begin proto_err++; $display("monitor: request fell before the acknowledge"); end
    if (prst_n && !req_q && dma_req && dma_ack) begin proto_err++; $display("monitor: request rose while the acknowledge was high"); end
  end
  initial begin : p_dma
    logic [31:0] r;
    forever begin
      @(posedge pclk);
      if (dma_on && dma_req && !dma_stall) begin
        rd(16'h044, r);
        got[got_n] = r[7:0]; got_n++;
        repeat (ack_lat) @(posedge pclk);
        #1; dma_ack = 1'b1;
        while (dma_req) @(posedge pclk);
        repeat (ack_lat) @(posedge pclk);
        #1; dma_ack = 1'b0;
      end
    end
  end

  // ---- helpers for the capture tests
  task automatic init_pix();
    logic [7:0] t [0:15];
    t[0] = 8'hFF; t[1] = 8'hD8; t[2] = 8'hFF; t[3] = 8'hE0; t[4] = 8'h00; t[5] = 8'h10; t[6] = 8'h4A; t[7] = 8'h46;
    t[8] = 8'h49; t[9] = 8'h46; t[10] = 8'h00; t[11] = 8'h01; t[12] = 8'h01; t[13] = 8'h00; t[14] = 8'h00; t[15] = 8'h01;
    for (int i = 0; i < 64; i++) pix[i] = t[i % 16] ^ (i / 16 * 8'h11);
  endtask
  // reset, SYNC_EN = 1 on the data pins (assumption ASM-5), capture enabled with the given strobe delay
  task automatic setup_cap(input int dly, input bit en);
    do_reset();
    wr(16'h01C, 32'h0000_00FF);
    wr(16'h03C, {28'h0, dly[1:0], 1'b0, en});
    repeat (4) @(posedge pclk);
  endtask
  task automatic cmp_pixels(input string n, input int first, input int count);
    chk({n, "_count"}, got_n, count);
    for (int i = 0; i < count; i++) chk($sformatf("%s_pixel_%0d", n, i), got[i], pix[first + i]);
  endtask
  logic [31:0] r;
  initial begin
    init_pix(); tp_cycles = 8; ack_lat = 2; lag_cycles = 0; pad_in = 8'h00;
    setup_cap(0, 1); dma_on = 1; dma_stall = 1;
    send_pixels(0, 5);
    repeat (6) @(posedge pclk);
    rd(16'h040, r); chk("before_abort_sts", r, 32'hB);
    abort_now = 1; wr(16'h03C, 32'h0); repeat (6) @(posedge pclk); abort_now = 0;
    chk("req_low_after_abort", dma_req, 1'b0);
    rd(16'h040, r); chk("sts_after_abort_empty_ovr_kept", r, 32'h6);
    rd(16'h044, r); chk("data_zero_after_abort", r, 32'h0);
    wr(16'h040, 32'h2); rd(16'h040, r); chk("ovr_cleared", r, 32'h4);
    got_n = 0; req_rises = 0; proto_err = 0; dma_stall = 0;
    wr(16'h03C, 32'h1); repeat (4) @(posedge pclk);
    chk("no_stale_request", dma_req, 1'b0);
    send_pixels(8, 2); repeat (100) @(posedge pclk);
    chk("after_restart_count", got_n, 2);
    chk("after_restart_pixel_0", got[0], pix[8]);
    chk("after_restart_pixel_1", got[1], pix[9]);
    chk("protocol_errors", proto_err, 0);
    finish("feature_abort_enable");
  end
endmodule
