// ============================================================================
// gpio_apb_chk.sv - APB4 completer protocol checker with APB5 interface parity
// ----------------------------------------------------------------------------
// Project : VLSIT_OPEN_IP_CORE / 024_GPIO release 2.0, verification_v2
// Role    : passive, bind-able checker of IF-001 (AMBA APB4 completer) and
//           IF-011 (APB5 check signals) of m_gpio_top.  Reads only port
//           signals and static configuration inputs; never drives the DUT.
// Source  : authored from VLSIT-GPIO-SPEC 2.0-draft1 only (R-023): 6.2 port
//           table, 6.3, 11.4 (APB access behaviour), REQ-IF-001, REQ-IF-006,
//           REQ-IF-007, ASM-011, DEC-003, DEC-011, and the APB clauses the
//           specification relies on (REF-001 = AMBA APB IHI 0024 Issue D):
//           sec. 3.1 write transfers, 3.3 read transfers, 3.4 error response,
//           3.5 write strobes, 3.6 protection, 4.1 operating states
//           (IDLE / SETUP / ACCESS), and the APB5 interface protection
//           (odd parity per signal group).  The converted standard is not in
//           the repository (OPEN-001), so the clause numbers are the ones the
//           specification cites and must be confirmed against the document.
// Method  : clocked checks sampled at the rising edge of the APB clock before
//           the flops update (Icarus has no concurrent assertions); every
//           assertion counts hits (antecedent true) and fails.  report() prints
//           the table and returns the number of failures and the number of
//           REQUIRED assertions that never fired (R-025).
// Masks   : i_req_mask selects the assertions that the running scenario must
//           exercise; i_skip_req_par masks APB-28 (requester parity legality)
//           in the cycles where the testbench injects a parity error on purpose.
// ============================================================================
`timescale 1ns/1ps
module gpio_apb_chk #(
  parameter integer PIN_NUM = 8,
  parameter integer PAR_EN  = 1
) (
  input  wire        clk,
  input  wire        rst_n,             // APB reset as seen at the port
  input  wire        protect_en,
  input  wire        slverr_en,
  input  wire        psel,
  input  wire        penable,
  input  wire        pwrite,
  input  wire [15:0] paddr,
  input  wire [31:0] pwdata,
  input  wire [3:0]  pstrb,
  input  wire [2:0]  pprot,
  input  wire        pready,
  input  wire [31:0] prdata,
  input  wire        pslverr,
  input  wire [1:0]  paddrchk,
  input  wire        pctrlchk,
  input  wire        pselchk,
  input  wire        penablechk,
  input  wire [3:0]  pwdatachk,
  input  wire        pstrbchk,
  input  wire        preadychk,
  input  wire [3:0]  prdatachk,
  input  wire        pslverrchk,
  input  wire        i_skip_req_par,    // testbench injects a check-bit error now
  input  wire        i_xfer_par_err,    // current transfer carries a setup-phase error
  input  wire        i_rd_inj,          // gpio_par_ctrl.inj = 1 (testbench model)
  input  wire [63:0] i_req_mask         // assertions required by the scenario
);
  localparam integer NA = 30;
  integer acc_cyc;               // access cycles of the running transfer
  integer hit [0:NA-1];
  integer bad [0:NA-1];
  reg [8*72-1:0] nm [0:NA-1];
  integer k;

  initial begin
    for (k = 0; k < NA; k = k + 1) begin hit[k] = 0; bad[k] = 0; end
    nm[0]  = "APB-01 PENABLE only with PSEL (IHI0024D 4.1; spec 6.3)";
    nm[1]  = "APB-02 SETUP lasts one cycle, then ACCESS (IHI0024D 4.1)";
    nm[2]  = "APB-03 PENABLE low after completion (IHI0024D 4.1)";
    nm[3]  = "APB-04 PADDR stable SETUP..completion (IHI0024D 3.1,3.3)";
    nm[4]  = "APB-05 PWRITE stable SETUP..completion (IHI0024D 3.1)";
    nm[5]  = "APB-06 PWDATA stable on write (IHI0024D 3.1)";
    nm[6]  = "APB-07 PSTRB stable on write (IHI0024D 3.5)";
    nm[7]  = "APB-08 PPROT stable (IHI0024D 3.6)";
    nm[8]  = "APB-09 PSEL held through wait states (IHI0024D 3.1.2)";
    nm[9]  = "APB-10 PSTRB zero on read (IHI0024D 3.5)";
    nm[10] = "APB-11 PSEL/PENABLE never X after reset (IHI0024D 4.1)";
    nm[11] = "APB-12 PADDR/PWRITE/PPROT known with PSEL (spec 6.2)";
    nm[12] = "APB-13 PWDATA/PSTRB known on write (spec 6.2)";
    nm[13] = "APB-14 PREADY known in ACCESS (spec 6.2)";
    nm[14] = "APB-15 PSLVERR known at completion (spec 6.2)";
    nm[15] = "APB-16 PRDATA known at read completion (IHI0024D 3.3)";
    nm[16] = "APB-17 PREADY only in ACCESS, 1 cycle/transfer (spec 6.2)";
    nm[17] = "APB-18 PSLVERR known (0/1) every cycle (6.2 valid with PREADY)";
    nm[18] = "APB-19 Wait states: 1 normal, 0 for an error (6.2,11.4)";
    nm[19] = "APB-20 Bounded progress: transfer ends <=16 cycles (11.4)";
    nm[20] = "APB-21 Reset: PREADY,PSLVERR,PRDATA = 0 (spec 6.2,11.4)";
    nm[21] = "APB-22 Partial PSTRB write -> PSLVERR (11.4, DEC-003)";
    nm[22] = "APB-23 Misaligned address -> PSLVERR (11.4)";
    nm[23] = "APB-24 PPROT[1] with protect_en -> PSLVERR (11.4)";
    nm[24] = "APB-25 Legal access -> OKAY (11.4, IHI0024D 3.4)";
    nm[25] = "APB-26 slverr_en=0, no parity error -> OKAY (11.4)";
    nm[26] = "APB-27 Unmapped aligned read -> OKAY, PRDATA 0 (11.4)";
    nm[27] = "APB-28 Requester check bits odd parity (ASM-011, APB5)";
    nm[28] = "APB-29 Check outputs 0 when PARA_APB_PAR_EN=0 (REQ-IF-007)";
    nm[29] = "APB-30 Parity error: PSLVERR=1, PRDATA=0 1st ACCESS (REQ-IF-006)";
  end

  task automatic chk(input integer id, input ante, input cons);
    begin
      if (ante === 1'b1) begin
        hit[id] = hit[id] + 1;
        if (cons !== 1'b1) begin
          bad[id] = bad[id] + 1;
          if (bad[id] <= 5)
            $display("ASSERT FAIL @%0t: %0s | psel=%b pen=%b pwr=%b paddr=%h pstrb=%h pready=%b pslverr=%b prdata=%h acc=%0d",
                     $time, nm[id], psel, penable, pwrite, paddr, pstrb, pready, pslverr, prdata, acc_cyc);
        end
      end
    end
  endtask

  // register-map membership of an aligned address (spec REF-005 / gpio_regs.json)
  function automatic is_reg(input [15:0] a);
    begin
      is_reg = 1'b0;
      if (a[1:0] == 2'b00) begin
        if (a <= 16'h0030 && a != 16'h0034) is_reg = 1'b1;          // 0x00..0x30
        if (a >= 16'h0040 && a <= 16'h006C) is_reg = 1'b1;
        if (a >= 16'h0080 && a <= 16'h0088) is_reg = 1'b1;
        if (a == 16'h0090 || a == 16'h0094) is_reg = 1'b1;
        if (a >= 16'h00A0 && a <= 16'h00B0) is_reg = 1'b1;
        if (a == 16'h00C0) is_reg = 1'b1;
        if (a >= 16'h00D0 && a <= 16'h00E8) is_reg = 1'b1;
        if (a >= 16'h00F0 && a <= 16'h00F8) is_reg = 1'b1;
        if (a >= 16'h0100 && a <= 16'h0118) is_reg = 1'b1;
        if (a == 16'h0120 || a == 16'h0124) is_reg = 1'b1;
        if (a >= 16'h0130 && a <= 16'h0138) is_reg = 1'b1;
        if (a >= 16'h0140 && a <= 16'h0154) is_reg = 1'b1;
        if (a >= 16'h0160 && a <= 16'h0168) is_reg = 1'b1;
        if (a == 16'h0170 || a == 16'h0174 || a == 16'h0180) is_reg = 1'b1;
        if (a >= 16'h0190 && a <= 16'h01A0) is_reg = 1'b1;          // safety registers
        if (a >= 16'h0200 && a < 16'h0200 + 4*PIN_NUM) is_reg = 1'b1;
      end
    end
  endfunction

  // previous-cycle samples
  reg        psel_d, penable_d, pwrite_d, pready_d, inxfer_d;
  reg [15:0] paddr_d;
  reg [31:0] pwdata_d;
  reg [3:0]  pstrb_d;
  reg [2:0]  pprot_d;
  reg        rst_seen;
  wire       xfer_done = psel & penable & pready;
  wire       legal = (paddr[1:0] == 2'b00) && (!pwrite || pstrb == 4'hF) &&
                     !(protect_en && pprot[1]) && !i_xfer_par_err;

  initial begin
    psel_d = 0; penable_d = 0; pwrite_d = 0; pready_d = 0; inxfer_d = 0;
    paddr_d = 0; pwdata_d = 0; pstrb_d = 0; pprot_d = 0; acc_cyc = 0; rst_seen = 0;
  end

  always @(posedge clk) begin
    if (rst_n === 1'b0) begin
      chk(20, 1'b1, (pready === 1'b0) && (pslverr === 1'b0) && (prdata === 32'h0));
      psel_d <= 1'b0; penable_d <= 1'b0; inxfer_d <= 1'b0; acc_cyc <= 0; rst_seen <= 1'b1;
    end else if (rst_seen) begin
      // ---- requester (testbench) rules ----
      chk(10, 1'b1, (psel !== 1'bx) && (penable !== 1'bx));
      chk(0,  penable, psel);
      chk(1,  psel_d && !penable_d, psel && penable);
      chk(2,  psel_d && penable_d && pready_d, !penable);
      chk(3,  inxfer_d && psel_d && !(penable_d && pready_d), paddr == paddr_d);
      chk(4,  inxfer_d && psel_d && !(penable_d && pready_d), pwrite == pwrite_d);
      chk(5,  inxfer_d && psel_d && pwrite_d && !(penable_d && pready_d), pwdata == pwdata_d);
      chk(6,  inxfer_d && psel_d && pwrite_d && !(penable_d && pready_d), pstrb == pstrb_d);
      chk(7,  inxfer_d && psel_d && !(penable_d && pready_d), pprot == pprot_d);
      chk(8,  psel_d && penable_d && !pready_d, psel && penable);
      chk(9,  psel && !pwrite, pstrb == 4'h0);
      chk(11, psel, (^{paddr, pwrite, pprot}) !== 1'bx);
      chk(12, psel && pwrite, (^{pwdata, pstrb}) !== 1'bx);
      if (PAR_EN != 0) begin
        chk(27, !i_skip_req_par, (pselchk == ~psel) && (penablechk == ~penable));
        chk(27, psel && !i_skip_req_par,
            (paddrchk[0] == ~^paddr[7:0]) && (paddrchk[1] == ~^paddr[15:8]) &&
            (pctrlchk == ~^{pprot, pwrite}));
        chk(27, psel && pwrite && !i_skip_req_par,
            (pwdatachk[0] == ~^pwdata[7:0]) && (pwdatachk[1] == ~^pwdata[15:8]) &&
            (pwdatachk[2] == ~^pwdata[23:16]) && (pwdatachk[3] == ~^pwdata[31:24]) &&
            (pstrbchk == ~^pstrb));
      end else begin
        chk(28, 1'b1, (preadychk === 1'b0) && (prdatachk === 4'h0) && (pslverrchk === 1'b0));
      end
      // ---- completer (DUT) rules ----
      chk(13, psel && penable, pready !== 1'bx);
      chk(16, pready === 1'b1, psel && penable);
      // 6.2 o_apb_pslverr "Data (valid with o_apb_pready)": the value outside the completing cycle is not
      // specified (IHI0024D 3.4 only recommends LOW), so only a known value is required here.
      chk(17, 1'b1, (pslverr === 1'b0) || (pslverr === 1'b1));
      chk(14, xfer_done, pslverr !== 1'bx);
      chk(15, xfer_done && !pwrite, (^prdata) !== 1'bx);
      chk(18, xfer_done, acc_cyc == ((i_xfer_par_err || pslverr) ? 0 : 1));   // 6.2: 1 wait state, 0 for an error
      chk(19, psel && penable, acc_cyc <= 16);
      chk(21, xfer_done && slverr_en && pwrite && pstrb != 4'hF, pslverr);
      chk(22, xfer_done && slverr_en && paddr[1:0] != 2'b00, pslverr);
      chk(23, xfer_done && slverr_en && protect_en && pprot[1], pslverr);
      chk(24, xfer_done && legal, !pslverr);
      chk(25, xfer_done && !slverr_en && !i_xfer_par_err, !pslverr);
      chk(26, xfer_done && !pwrite && legal && !is_reg(paddr), prdata == 32'h0);
      chk(29, xfer_done && i_xfer_par_err, pslverr && (prdata == 32'h0) && (acc_cyc == 0));
      // ---- state ----
      if (psel && penable && !pready) acc_cyc <= acc_cyc + 1;
      else if (!(psel && penable))     acc_cyc <= 0;
      else                             acc_cyc <= 0;   // completing now
      psel_d <= psel; penable_d <= penable; pwrite_d <= pwrite; pready_d <= pready;
      paddr_d <= paddr; pwdata_d <= pwdata; pstrb_d <= pstrb; pprot_d <= pprot;
      inxfer_d <= psel && !(penable && pready);
    end
  end

  // R-025 report: table, failures, required assertions never exercised
  task automatic report(output integer fails, output integer unexercised);
    integer i;
    begin
      fails = 0; unexercised = 0;
      $display("---------------- APB protocol assertions (gpio_apb_chk) ----------------");
      $display("%-66s %8s %6s %s", "assertion", "hits", "fails", "status");
      for (i = 0; i < NA; i = i + 1) begin
        fails = fails + bad[i];
        if (hit[i] == 0 && i_req_mask[i])
          unexercised = unexercised + 1;
        $display("%-66s %8d %6d %0s", nm[i], hit[i], bad[i],
                 (bad[i] != 0) ? "FAIL" :
                 (hit[i] != 0) ? "ok" :
                 i_req_mask[i] ? "NEVER-EXERCISED (required)" :
                 "not required in this scenario");
      end
    end
  endtask
endmodule
