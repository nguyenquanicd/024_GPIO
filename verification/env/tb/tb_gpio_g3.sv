`timescale 1ns/1ps
module tb_gpio_g3;
  logic pclk=0, osc=0, rst=0;
  always #5 pclk=~pclk;
  always #10 osc=~osc;
  logic sel=0, en=0, wr=0;
  logic [15:0] addr=0;
  logic [31:0] wd=0, rd;
  logic [3:0] strb=0;
  logic [2:0] prot=0;
  logic ready, err;
  logic [7:0] pad=0, pad_out,pad_oe;
  logic stb=1, ack=0, req, irq, wake;
  int checks=0, errors=0, pairs=0, pins_checked=0;
  bit check_irq=0;
  int cycle=0;
  logic previous_completion=0;

  m_legacy_gpio_wrap dut (
    .i_gpio_osc_clk(osc), .i_gpio_osc_clk_rst_n(rst),
    .i_gpio_pclk(pclk), .i_gpio_pclk_rst_n(rst),
    .i_gpio_apb_psel(sel), .i_gpio_apb_penable(en), .i_gpio_apb_pwrite(wr),
    .i_gpio_apb_paddr(addr), .i_gpio_apb_pwdata(wd), .i_gpio_apb_pstrb(strb),
    .i_gpio_apb_pprot(prot), .o_gpio_apb_prdata(rd), .o_gpio_apb_pready(ready),
    .o_gpio_apb_pslverr(err), .i_gpio_pad_in(pad), .o_gpio_pad_out(pad_out),
    .o_gpio_pad_oe(pad_oe), .o_gpio_int(irq), .o_gpio_wake_int(wake),
    .i_gpio_cap_strb(stb), .i_gpio_dma_ack(ack), .o_gpio_dma_req(req));

  task automatic check_value(input string label_text, input logic [31:0] got, want);
    checks++;
    if (got !== want) begin
      errors++;
      $display("CHECK_FAIL %s got=%08x expected=%08x edge=%0d",label_text,got,want,cycle);
    end
  endtask

  always @(posedge pclk) begin
    cycle++;
    if (rst && previous_completion && sel && !en) pairs++;
    previous_completion = rst && sel && en && ready;
    if (rst && sel && en && ready) check_value("APB PSLVERR at completion",err,0);
    if (rst && check_irq) begin
      #1;
      pins_checked++;
      check_value("IRQ remains set while injection is active",irq,1);
      check_value("wake IRQ aliases IRQ",wake,irq);
    end
  end

  // Caller begins on a falling edge; the next call can replace SETUP on the
  // falling edge immediately after completion, with PSEL held high.
  task automatic transfer(input bit write_sel, input logic [15:0] a,
      input logic [31:0] data, input logic [2:0] protection, output logic [31:0] val);
    sel=1; en=0; wr=write_sel; addr=a; wd=data;
    strb=write_sel ? 4'hf : 4'h0; prot=protection;
    @(negedge pclk); en=1;
    @(posedge pclk); check_value("APB first ACCESS is wait",ready,0);
    @(posedge pclk); check_value("APB second ACCESS completes",ready,1); val=rd;
    @(negedge pclk); en=0;
  endtask

  task automatic write_reg(input logic [15:0] a, input logic [31:0] data);
    logic [31:0] ignored;
    transfer(1,a,data,0,ignored); sel=0;
  endtask
  task automatic read_reg(input logic [15:0] a, output logic [31:0] val);
    transfer(0,a,0,0,val); sel=0;
  endtask
  task automatic reset_dut;
    rst=0; sel=0; en=0; ack=0; stb=1; pad=0;
    repeat (5) @(negedge pclk);
    rst=1;
    repeat (14) @(negedge pclk);
  endtask
  task automatic pixel(input logic [7:0] data);
    stb=0; pad=data;
    repeat (5) @(negedge pclk);
    stb=1;
    repeat (5) @(negedge pclk);
  endtask
  task automatic unacknowledge;
    check_value("request released while acknowledge stays high",req,0);
    ack=0;
    repeat (4) @(negedge pclk);
  endtask
  task automatic drain(input logic [7:0] expected);
    logic [31:0] val;
    check_value("request present before consuming byte",req,1);
    read_reg(16'h044,val);
    check_value("ordered FIFO head",val,{24'b0,expected});
    ack=1;
    repeat (4) @(negedge pclk);
    unacknowledge();
  endtask

  // Capture commit is four PCLK edges after driving a falling strobe at
  // the falling edge: two synchronizer stages, edge pipeline, then commit.
  task automatic collision(input bit full_before, input int ack_after_samples,
                           input bit expect_drop);
    logic [31:0] val;
    reset_dut();
    write_reg(16'h03c,1);
    pixel(8'ha1); pixel(8'hb2); pixel(8'hc3);
    if (full_before) pixel(8'hd4);
    read_reg(16'h040,val);
    check_value("pre-collision status",val,full_before ? 9 : 1);
    read_reg(16'h044,val);
    check_value("DMA reads A before acknowledging",val,32'ha1);
    stb=0; pad=8'he5;
    repeat (ack_after_samples) @(negedge pclk);
    ack=1;
    repeat (5) @(negedge pclk);
    stb=1;
    read_reg(16'h040,val);
    check_value("post-collision status",val,expect_drop ? 2 : (full_before ? 8 : 0));
    $display("COV_COLLISION pre_full=%0d ack_after_samples=%0d expected_drop=%0d observed_ovr=%0d",
             full_before,ack_after_samples,expect_drop,val[1]);
    unacknowledge();
    drain(8'hb2); drain(8'hc3);
    if (full_before) drain(8'hd4);
    if (!expect_drop) drain(8'he5);
    read_reg(16'h040,val);
    check_value("FIFO empty after exact number of retained bytes",val,expect_drop ? 6 : 4);
    read_reg(16'h044,val); check_value("head reads zero when empty",val,0);
  endtask

  task automatic overrun_clear_race;
    logic [31:0] val;
    reset_dut(); write_reg(16'h03c,1);
    pixel(8'h11); pixel(8'h22); pixel(8'h33); pixel(8'h44);
    read_reg(16'h040,val); check_value("OVR clear and FIFO full before race",val,9);
    stb=0; pad=8'h55;
    // APB write commits on the second sampled edge after SETUP begins.
    repeat (2) @(negedge pclk);
    write_reg(16'h040,2);
    stb=1;
    read_reg(16'h040,val); check_value("overrun must win over concurrent W1C",val,11);
    write_reg(16'h040,2);
    read_reg(16'h040,val); check_value("W1C without drop clears OVR",val,9);
    $display("COV_OVR_W1C external_schedule=1");
  endtask

  initial begin
    logic [31:0] val;
    reset_dut();
    // REQ-GPIO-001/004/008 and APB 3.1/3.3.
    transfer(1,16'h010,32'hff,3'b111,val);
    transfer(1,16'h014,32'ha5,3'b001,val);
    pad=8'h5a;
    transfer(0,16'h010,0,3'b100,val); check_value("PPROT does not change GPIO_OE read",val,32'hff);
    transfer(0,16'h014,0,3'b010,val); check_value("PPROT does not change GPIO_OUT read",val,32'ha5);
    transfer(0,16'h018,0,3'b111,val); check_value("input readback while OE asserted",val,32'h5a);
    sel=0;
    check_value("pad output",pad_out,32'ha5);
    check_value("pad output enable",pad_oe,32'hff);
    check_value("zero-idle APB transfer pairs",pairs,4);
    $display("COV_APB_BACK_TO_BACK pairs=%0d",pairs);

    // Isolate interrupt stimulus from the preceding pad transition.
    reset_dut();
    write_reg(16'h028,1); write_reg(16'h02c,1);
    repeat (5) @(negedge pclk);
    check_irq=1;
    write_reg(16'h020,1);
    read_reg(16'h020,val); check_value("RAW_INT remains set across W1C",val,1);
    repeat (4) @(negedge pclk);
    check_irq=0;
    write_reg(16'h02c,0); write_reg(16'h020,1);
    repeat (4) @(negedge pclk);
    check_value("IRQ clears after injection disabled and RAW_INT cleared",irq,0);
    $display("COV_IRQ_CLEAR samples=%0d",pins_checked);

    collision(1,3,1); // G3 option A.
    collision(1,2,0); // Early-pop control.
    collision(0,3,0); // Same-edge nonfull control.
    overrun_clear_race();
    if (errors) $fatal(1,"TB_RESULT: FAIL gpio_g3 (%0d/%0d checks failed)",errors,checks);
    $display("TB_RESULT: PASS gpio_g3 (%0d checks)",checks);
    $finish;
  end
  initial #20000 $fatal(1,"TB_RESULT: FAIL gpio_g3 timeout");
endmodule
