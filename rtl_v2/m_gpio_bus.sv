/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-28
 * Description  : GPIO 2.0 bus logic (spec TOP 4.1, REQ-IF-006, REQ-IF-007): APB5 interface
 *                parity check of the request, the error response of a blocked access and the
 *                parity of the response, between the APB port of the IP and the CSR block.
 */
`timescale 1ns/1ps

module m_gpio_bus #(
  // Parameter Description: APB5 interface parity present (FEAT-022).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_APB_PAR_EN = 1,
  localparam logic [31:0] LPARA_SRC_W = 3
) (
  // Clock and reset
  input  wire                    i_clk_apb,
  input  wire                    i_rst_n_apb,

  // APB request and its check bits
  input  wire                    i_apb_psel,
  input  wire                    i_apb_penable,
  input  wire                    i_apb_pwrite,
  input  wire  [15:0]            i_apb_paddr,
  input  wire  [31:0]            i_apb_pwdata,
  input  wire  [3:0]             i_apb_pstrb,
  input  wire  [2:0]             i_apb_pprot,
  input  wire  [1:0]             i_apb_paddrchk,
  input  wire                    i_apb_pctrlchk,
  input  wire                    i_apb_pselchk,
  input  wire                    i_apb_penablechk,
  input  wire  [3:0]             i_apb_pwdatachk,
  input  wire                    i_apb_pstrbchk,

  // APB response and its check bits
  output logic                   o_apb_pready,
  output logic [31:0]            o_apb_prdata,
  output logic                   o_apb_pslverr,
  output logic                   o_apb_preadychk,
  output logic [3:0]             o_apb_prdatachk,
  output logic                   o_apb_pslverrchk,

  // CSR select and response
  output logic                   o_csr_psel,
  input  wire                    i_csr_pready,
  input  wire                    i_csr_pslverr,
  input  wire  [31:0]            i_csr_prdata,

  // Read parity injection, request check injection, error event and status
  input  wire                    i_par_inj,
  input  wire                    i_inj_chk,
  output logic                   o_par_err_evt,
  output logic [15:0]            o_par_sts_addr,
  output logic [LPARA_SRC_W-1:0] o_par_sts_src
);

  // APB parity: odd-parity check of every check group; a setup-phase error blocks the CSR
  // select for the whole transfer and answers in the first access cycle with PREADY = 1,
  // PSLVERR = 1 and PRDATA = 0; it loads gpio_par_sts; a select or enable error outside the
  // setup phase sets gpio_sraw.par_err only. The response check bits carry the odd parity of
  // the response, with bit 0 of PRDATACHK inverted on reads while gpio_par_ctrl.inj = 1
  // (REQ-IF-006, REQ-IF-007).
  if (PARA_APB_PAR_EN == 32'd1) begin : gen_par
    logic                   w_setup;
    logic                   w_pselchk;
    logic                   reg_inj_pend;
    logic                   reg_inj_act;
    logic                   w_err_addr;
    logic                   w_err_ctrl;
    logic                   w_err_sel;
    logic                   w_err_en;
    logic                   w_err_wdata;
    logic                   w_err_strb;
    logic [LPARA_SRC_W-1:0] w_src;
    logic                   w_setup_err;
    logic                   w_blk_rsp;
    logic                   w_rd_rsp;
    logic                   reg_blk;
    logic [15:0]            reg_par_addr;
    logic [LPARA_SRC_W-1:0] reg_par_src;

    // Request check injection: a request is kept until no transfer is running, then the select
    // check bit of the next transfer is inverted; the error event ends the injection.
    assign w_pselchk = i_apb_pselchk ^ (reg_inj_act & i_apb_psel);
    // Waiting and active request check injection.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_inj
      if (!i_rst_n_apb) begin
        reg_inj_pend <= 1'b0;
        reg_inj_act  <= 1'b0;
      end
      else begin
        reg_inj_pend <= i_inj_chk | (reg_inj_pend & ~reg_inj_act);
        reg_inj_act  <= ~o_par_err_evt
                      & (reg_inj_act | (reg_inj_pend & (~i_apb_psel | (i_apb_penable & o_apb_pready))));
      end
    end

    // Check of each group: even parity over the signals and their check bit is an error.
    assign w_setup     = i_apb_psel & ~i_apb_penable;
    assign w_err_addr  = ~(^{i_apb_paddr[7:0], i_apb_paddrchk[0]})
                       | ~(^{i_apb_paddr[15:8], i_apb_paddrchk[1]});
    // Control check bit: PPROT and PWRITE.
    assign w_err_ctrl  = ~(^{i_apb_pprot, i_apb_pwrite, i_apb_pctrlchk});
    assign w_err_sel   = ~(^{i_apb_psel, w_pselchk});
    assign w_err_en    = ~(^{i_apb_penable, i_apb_penablechk});
    assign w_err_wdata = ~(^{i_apb_pwdata[7:0], i_apb_pwdatachk[0]})
                       | ~(^{i_apb_pwdata[15:8], i_apb_pwdatachk[1]})
                       | ~(^{i_apb_pwdata[23:16], i_apb_pwdatachk[2]})
                       | ~(^{i_apb_pwdata[31:24], i_apb_pwdatachk[3]});
    // Strobe check bit: PSTRB.
    assign w_err_strb  = ~(^{i_apb_pstrb, i_apb_pstrbchk});

    // Failing groups (bit 0 address/control/select, bit 1 write data/strobe, bit 2 enable),
    // the setup-phase error and the parity error event.
    assign w_src         = {w_err_en,
                            i_apb_pwrite & (w_err_wdata | w_err_strb),
                            w_err_addr | w_err_ctrl | w_err_sel};
    // Any error of the setup phase.
    assign w_setup_err   = w_setup & (|w_src);
    assign o_par_err_evt = w_setup_err | (~w_setup & (w_err_sel | w_err_en));

    // Block flag: set by a setup-phase error, cleared by the error response.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_par_blk
      if (!i_rst_n_apb)
        reg_blk <= 1'b0;
      else begin
        casez ({w_setup_err, w_blk_rsp})
          2'b1?:   reg_blk <= 1'b1;
          2'b01:   reg_blk <= 1'b0;
          default: reg_blk <= reg_blk;
        endcase
      end
    end

    // Parity status: address and failing groups of the last blocked access.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_par_sts
      if (!i_rst_n_apb) begin
        reg_par_addr <= '0;
        reg_par_src  <= '0;
      end
      else if (w_setup_err) begin
        reg_par_addr <= i_apb_paddr;
        reg_par_src  <= w_src;
      end
      else begin
        reg_par_addr <= reg_par_addr;
        reg_par_src  <= reg_par_src;
      end
    end

    // CSR select and the APB response: the error response or the CSR response.
    assign w_blk_rsp      = reg_blk & i_apb_psel & i_apb_penable;
    assign o_csr_psel     = i_apb_psel & ~w_setup_err & ~reg_blk;
    assign o_apb_pready   = w_blk_rsp | i_csr_pready;
    assign o_apb_pslverr  = w_blk_rsp | (i_csr_pslverr & ~reg_blk);
    assign o_apb_prdata   = reg_blk ? 32'h0 : i_csr_prdata;
    assign o_par_sts_addr = reg_par_addr;
    assign o_par_sts_src  = reg_par_src;

    // Response parity, with the read injection on bit 0 of PRDATACHK.
    assign w_rd_rsp         = o_apb_pready & i_apb_psel & i_apb_penable & ~i_apb_pwrite;
    assign o_apb_preadychk  = ~o_apb_pready;
    assign o_apb_pslverrchk = ~o_apb_pslverr;
    assign o_apb_prdatachk  = {~(^o_apb_prdata[31:24]),
                               ~(^o_apb_prdata[23:16]),
                               ~(^o_apb_prdata[15:8]),
                               ~(^o_apb_prdata[7:0]) ^ (i_par_inj & w_rd_rsp)};
  end
  else begin : gen_no_par
    // APB parity removed: the CSR answers every access and the check outputs are 0.
    assign o_csr_psel          = i_apb_psel;
    assign o_apb_pready        = i_csr_pready;
    assign o_apb_pslverr       = i_csr_pslverr;
    assign o_apb_prdata        = i_csr_prdata;
    assign o_par_err_evt       = 1'b0;
    assign o_par_sts_addr      = '0;
    assign o_par_sts_src       = '0;
    assign o_apb_preadychk     = 1'b0;
    assign o_apb_pslverrchk    = 1'b0;
    assign o_apb_prdatachk     = '0;
  end

endmodule
