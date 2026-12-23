// ============================================================================
// gpio_spec_chk.sv - clocked checks of the specification assertions
// ----------------------------------------------------------------------------
// Project : VLSIT_OPEN_IP_CORE / 024_GPIO release 2.0, verification_v2
// Role    : passive checker of VLSIT-GPIO-SPEC 15.3 SVA-001 .. SVA-007 plus
//           port-level invariants of 5.4, 6.2 and REQ-PARAM-002.  Inputs are
//           DUT ports, testbench reference-model vectors (expected register
//           state written by software, derived from the specification, never
//           from the RTL) and three specification-named internal probes
//           (10.3/M03/M05 names: w_csr_psel, reg_fifo_cnt, reg_safe_hold).
// Method  : clocked checks with hit and fail counters (Icarus: no concurrent
//           assertions); SVA-005 additionally checks the clockless safe path on
//           every change of i_safe_req (REQ-FUNC-023 "no clock edge").
// ============================================================================
`timescale 1ns/1ps
module gpio_spec_chk #(
  parameter integer PIN_NUM   = 8,
  parameter integer CAP_EN    = 1,
  parameter integer CAP_DEPTH = 4,
  parameter integer DOUT_EN   = 1,
  parameter integer PDMA_NUM  = 2,
  parameter integer PAR_EN    = 1,
  parameter integer SAFE_EN   = 1,
  parameter integer EVT_EN    = 1,
  parameter integer WAKE_EN   = 1
) (
  input  wire        clk,
  input  wire        rst_n,
  // DMA handshakes
  input  wire        cap_req,  input wire cap_ack,
  input  wire        out_req,  input wire out_ack,
  input  wire [1:0]  pin_req,  input wire [1:0] pin_ack,
  // pads and interrupts
  input  wire [31:0] pad_out,
  input  wire [31:0] pad_oe,
  input  wire [31:0] int_pin,
  input  wire        int_gpio,
  input  wire [31:0] evt_pin,
  input  wire        int_wake,
  input  wire        safe_req,
  // APB response parity
  input  wire        psel, input wire penable, input wire pwrite,
  input  wire        pready, input wire pslverr, input wire [31:0] prdata,
  input  wire        preadychk, input wire [3:0] prdatachk, input wire pslverrchk,
  // reference model (expected state from the specification)
  input  wire [31:0] m_od_gpio,     // pin: GPIO source, od = 1, settings stable
  input  wire [31:0] m_lock_pp,     // pin: locked, GPIO source, push-pull, stable
  input  wire [31:0] m_lock_oe,     // locked oe value of those pins
  input  wire [31:0] m_safe_on,     // pin: safe_en = 1 and settings stable
  input  wire [31:0] m_safe_oe,
  input  wire [31:0] m_safe_val,
  input  wire        m_rd_inj,      // gpio_par_ctrl.inj
  input  wire        m_xfer_par_err,// running transfer carries a setup-phase error
  input  wire        m_safe_ignore, // testbench fault-window mask (never set in a normal run)
  // specification-named internal probes
  input  wire        p_csr_psel,    // m_gpio_top.w_csr_psel (WF-027)
  input  wire [7:0]  p_fifo_cnt,    // u_cap.reg_fifo_cnt (M03 4.1)
  input  wire        p_safe_hold,   // u_pad.reg_safe_hold (M05 4.1)
  input  wire [63:0] i_req_mask
);
  localparam integer NA = 18;
  integer hit [0:NA-1];
  integer bad [0:NA-1];
  reg [8*72-1:0] nm [0:NA-1];
  integer k, i;

  initial begin
    for (k = 0; k < NA; k = k + 1) begin hit[k] = 0; bad[k] = 0; end
    nm[0]  = "SVA-001a cap req never rises while ack high (REQ-IF-002)";
    nm[1]  = "SVA-001a out req never rises while ack high (REQ-IF-002)";
    nm[2]  = "SVA-001a pin0 req never rises while ack high (REQ-IF-002)";
    nm[3]  = "SVA-001a pin1 req never rises while ack high (REQ-IF-002)";
    nm[4]  = "SVA-001b req falls 1 cycle after ack seen high (REQ-IF-002)";
    nm[5]  = "SVA-002 open-drain pin never driven high (REQ-FUNC-003)";
    nm[6]  = "SVA-003 locked o_pad_oe bit never changes (REQ-FUNC-020)";
    nm[7]  = "SVA-004 FIFO count within 0..PARA_CAP_DEPTH (REQ-FUNC-016)";
    nm[8]  = "SVA-005 safe pin shows safe state, clocked (REQ-FUNC-023)";
    nm[9]  = "SVA-005 safe pin shows safe state, no clock (REQ-FUNC-023)";
    nm[10] = "SVA-006 parity-error access never selects u_csr (REQ-IF-006)";
    nm[11] = "SVA-007 PREADYCHK/PSLVERRCHK odd parity (REQ-IF-007)";
    nm[12] = "SVA-007 PRDATACHK odd parity outside injection (REQ-IF-007)";
    nm[13] = "SVA-007 PRDATACHK[0] inverted on injected read (REQ-IF-007)";
    nm[14] = "INV-001 o_int_gpio = OR of o_int_pin (REQ-FUNC-008)";
    nm[15] = "INV-002 o_evt_pin pulse lasts 1 cycle (6.2, 6.4)";
    nm[16] = "INV-003 absent-option outputs tied to 0 (REQ-PARAM-002)";
    nm[17] = "INV-004 o_int_pin/o_evt_pin 0 above PARA_PIN_NUM (REQ-PARAM-001)";
  end

  task automatic chk(input integer id, input ante, input cons);
    begin
      if (ante === 1'b1) begin
        hit[id] = hit[id] + 1;
        if (cons !== 1'b1) begin
          bad[id] = bad[id] + 1;
          if (bad[id] <= 5)
            $display("ASSERT FAIL @%0t: %0s", $time, nm[id]);
        end
      end
    end
  endtask

  reg        cap_req_d, out_req_d, cap_ack_d, out_ack_d;
  reg [1:0]  pin_req_d, pin_ack_d;
  reg [31:0] evt_d;
  reg        rst_seen;
  reg        in_par_xfer;
  wire [31:0] pinmask = (PIN_NUM >= 32) ? 32'hFFFF_FFFF : ((32'h1 << PIN_NUM) - 1);
  initial begin
    cap_req_d = 0; out_req_d = 0; cap_ack_d = 0; out_ack_d = 0; pin_req_d = 0; pin_ack_d = 0;
    evt_d = 0; rst_seen = 0; in_par_xfer = 0;
  end

  always @(posedge clk) begin
    if (rst_n !== 1'b1) begin
      rst_seen <= 1'b1;
      cap_req_d <= 0; out_req_d <= 0; pin_req_d <= 0; cap_ack_d <= 0; out_ack_d <= 0; pin_ack_d <= 0;
      evt_d <= 0;
    end else if (rst_seen) begin
      // SVA-001a: a rise of the request is preceded by a low acknowledge
      chk(0, cap_req && !cap_req_d, !cap_ack_d);
      chk(1, out_req && !out_req_d, !out_ack_d);
      chk(2, pin_req[0] && !pin_req_d[0], !pin_ack_d[0]);
      chk(3, pin_req[1] && !pin_req_d[1], !pin_ack_d[1]);
      // SVA-001b: one cycle after the acknowledge is seen high the request is low
      chk(4, cap_req_d && cap_ack_d, !cap_req);
      chk(4, out_req_d && out_ack_d, !out_req);
      chk(4, pin_req_d[0] && pin_ack_d[0], !pin_req[0]);
      chk(4, pin_req_d[1] && pin_ack_d[1], !pin_req[1]);
      // SVA-002 / SVA-003 / SVA-005 per pin
      for (i = 0; i < PIN_NUM; i = i + 1) begin
        chk(5, m_od_gpio[i] && !(safe_req || p_safe_hold), pad_out[i] === 1'b0);
        chk(6, m_lock_pp[i] && !(safe_req || p_safe_hold), pad_oe[i] === m_lock_oe[i]);
        chk(8, (SAFE_EN != 0) && m_safe_on[i] && (safe_req || p_safe_hold) && !m_safe_ignore,
            (pad_oe[i] === m_safe_oe[i]) && (pad_out[i] === (m_safe_val[i] & m_safe_oe[i])));
      end
      // SVA-004
      chk(7, CAP_EN != 0, p_fifo_cnt <= CAP_DEPTH);
      // SVA-006: the CSR select stays low through a transfer with a setup-phase error
      chk(10, (PAR_EN != 0) && psel && m_xfer_par_err, p_csr_psel === 1'b0);
      // SVA-007
      if (PAR_EN != 0) begin
        chk(11, 1'b1, (preadychk === ~pready) && (pslverrchk === ~pslverr));
        chk(12, !(m_rd_inj && psel && penable && pready && !pwrite),
            (prdatachk[0] === ~^prdata[7:0]) && (prdatachk[1] === ~^prdata[15:8]) &&
            (prdatachk[2] === ~^prdata[23:16]) && (prdatachk[3] === ~^prdata[31:24]));
        chk(13, m_rd_inj && psel && penable && pready && !pwrite,
            (prdatachk[0] === ^prdata[7:0]) && (prdatachk[1] === ~^prdata[15:8]) &&
            (prdatachk[2] === ~^prdata[23:16]) && (prdatachk[3] === ~^prdata[31:24]));
      end
      // invariants
      chk(14, 1'b1, int_gpio === (|(int_pin & pinmask)));
      for (i = 0; i < PIN_NUM; i = i + 1)
        chk(15, evt_d[i] === 1'b1, evt_pin[i] === 1'b0);
      chk(16, 1'b1, ((CAP_EN != 0)  || cap_req === 1'b0) &&
                    ((DOUT_EN != 0) || out_req === 1'b0) &&
                    ((PDMA_NUM >= 1) || pin_req[0] === 1'b0) &&
                    ((PDMA_NUM >= 2) || pin_req[1] === 1'b0) &&
                    ((EVT_EN != 0)  || evt_pin === 32'h0) &&
                    ((WAKE_EN != 0) || int_wake === 1'b0));
      chk(17, PIN_NUM < 32, ((int_pin & ~pinmask) === 32'h0) && ((evt_pin & ~pinmask) === 32'h0));
      cap_req_d <= cap_req; out_req_d <= out_req; pin_req_d <= pin_req;
      cap_ack_d <= cap_ack; out_ack_d <= out_ack; pin_ack_d <= pin_ack;
      evt_d <= evt_pin;
    end
  end

  // SVA-005 without a clock: 0.5 ns after any change of the safe request
  always @(safe_req) begin
    #0.5;
    if (rst_n === 1'b1 && SAFE_EN != 0 && safe_req === 1'b1 && !m_safe_ignore)
      for (i = 0; i < PIN_NUM; i = i + 1)
        chk(9, m_safe_on[i], (pad_oe[i] === m_safe_oe[i]) &&
                             (pad_out[i] === (m_safe_val[i] & m_safe_oe[i])));
  end

  task automatic report(output integer fails, output integer unexercised);
    integer j;
    begin
      fails = 0; unexercised = 0;
      $display("---------------- Specification assertions (gpio_spec_chk) --------------");
      $display("%-66s %8s %6s %s", "assertion", "hits", "fails", "status");
      for (j = 0; j < NA; j = j + 1) begin
        fails = fails + bad[j];
        if (hit[j] == 0 && i_req_mask[j]) unexercised = unexercised + 1;
        $display("%-66s %8d %6d %0s", nm[j], hit[j], bad[j],
                 (bad[j] != 0) ? "FAIL" : (hit[j] != 0) ? "ok" :
                 i_req_mask[j] ? "NEVER-EXERCISED (required)" : "not required in this scenario");
      end
    end
  endtask
endmodule
