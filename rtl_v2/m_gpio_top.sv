/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : GPIO 2.0 top (spec TOP section 14.2): reset synchronizers, the synchronizer
 *                banks u_sync_apb, u_sync_lvl and u_sync_wake, the bus logic u_bus, the
 *                register-clock core u_core, the always-on input path u_aon and the pad-side
 *                logic u_pad. With PARA_ASIL_TARGET = 1 or 2 it adds the lockstep copies of u_core
 *                and u_aon, the pad monitor and the alarm block; level 2 also adds the second bus
 *                logic. The clear ready flag of u_aon has the handshake reset of u_rst_lvl.
 *                The reset synchronizers use m_vlsit_rst_sync_scan, the library wrapper of
 *                m_vlsit_rst_sync with the scan-mode bypass that i_dft_scan_mode requires.
 */
`timescale 1ns/1ps

module m_gpio_top #(
  // Parameter Description: number of GPIO pins.
  // Parameter values: 1 to 32; default is 8.
  // Parameter unit: count
  parameter logic [31:0] PARA_PIN_NUM = 8,
  // Parameter Description: edge counters present (FEAT-008).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CNT_EN = 1,
  // Parameter Description: programmable debounce present (FEAT-009).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_DBNC_EN = 1,
  // Parameter Description: always-on wake-up present (FEAT-010).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_WAKE_EN = 1,
  // Parameter Description: event outputs present (FEAT-011).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EVT_EN = 1,
  // Parameter Description: number of pattern-match units (FEAT-012).
  // Parameter values: 0 to 2; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_PM_NUM = 2,
  // Parameter Description: parallel capture present (FEAT-013).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CAP_EN = 1,
  // Parameter Description: capture word width.
  // Parameter values: 8 or 16; default is 8.
  // Parameter unit: bit
  parameter logic [31:0] PARA_CAP_W = 8,
  // Parameter Description: capture buffer depth.
  // Parameter values: 2, 4, 8 or 16; default is 4.
  // Parameter unit: count
  parameter logic [31:0] PARA_CAP_DEPTH = 4,
  // Parameter Description: lowest captured pin.
  // Parameter values: 0 to PARA_PIN_NUM - PARA_CAP_W; default is 0.
  // Parameter unit: count
  parameter logic [31:0] PARA_CAP_LSB = 0,
  // Parameter Description: output DMA requester present (FEAT-014).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_DOUT_EN = 1,
  // Parameter Description: number of pin DMA requesters (FEAT-015).
  // Parameter values: 0 to 2; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_PDMA_NUM = 2,
  // Parameter Description: register lock present (FEAT-016).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_LOCK_EN = 1,
  // Parameter Description: number of alternate functions per pin (FEAT-017).
  // Parameter values: 0 to 2; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_ALT_NUM = 2,
  // Parameter Description: boot value of gpio_oe and reset value of the pad enables (FEAT-018).
  // Parameter values: any 32-bit vector; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_OE_BOOT = 0,
  // Parameter Description: boot value of gpio_out and reset value of the pad data (FEAT-018).
  // Parameter values: any 32-bit vector; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_OUT_BOOT = 0,
  // Parameter Description: boot value of gpio_od (FEAT-018).
  // Parameter values: any 32-bit vector; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_OD_BOOT = 0,
  // Parameter Description: boot selection of pins 0 to 15, 2 bits per pin (FEAT-018).
  // Parameter values: any 32-bit vector; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ALT_BOOT_LO = 0,
  // Parameter Description: boot selection of pins 16 to 31, 2 bits per pin (FEAT-018).
  // Parameter values: any 32-bit vector; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ALT_BOOT_HI = 0,
  // Parameter Description: pins with interrupt logic, bit i for pin i (FEAT-019).
  // Parameter values: any 32-bit vector; default all pins.
  // Parameter unit: none
  parameter logic [31:0] PARA_IRQ_PINS = 32'hFFFF_FFFF,
  // Parameter Description: pins with a debounce counter, bit i for pin i (FEAT-019).
  // Parameter values: any 32-bit vector; default all pins.
  // Parameter unit: none
  parameter logic [31:0] PARA_DBNC_PINS = 32'hFFFF_FFFF,
  // Parameter Description: pins with an edge counter incrementer, bit i for pin i (FEAT-019).
  // Parameter values: any 32-bit vector; default all pins.
  // Parameter unit: none
  parameter logic [31:0] PARA_CNT_PINS = 32'hFFFF_FFFF,
  // Parameter Description: safe-state override present (FEAT-020).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_SAFE_EN = 1,
  // Parameter Description: output loopback check present (FEAT-021).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_OCHK_EN = 1,
  // Parameter Description: APB5 interface parity present (FEAT-022).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_APB_PAR_EN = 1,
  // Parameter Description: configuration parity check present (FEAT-023).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CFG_CHK_EN = 1,
  // Parameter Description: safety level: no added mechanism, ASIL B or ASIL D.
  // Parameter values: 0, 1 (ASIL B) or 2 (ASIL D); default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ASIL_TARGET = 0,
  // Parameter Description: flops per synchronizer (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_RST_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2,
  localparam logic [31:0] LPARA_SRC_W = 3,
  localparam logic [31:0] LPARA_SYNC_W = 3 * PARA_PIN_NUM + 4,
  localparam logic [31:0] LPARA_LVLCFG_W = PARA_PIN_NUM + 24,
  localparam logic [31:0] LPARA_LVL_W = LPARA_LVLCFG_W + PARA_PIN_NUM,
  localparam logic [31:0] LPARA_WKCFG_W = 4 * PARA_PIN_NUM + 1,
  localparam logic [31:0] LPARA_DET_NUM = 12,
  localparam logic [31:0] LPARA_SFTY_EN = (PARA_ASIL_TARGET != 32'd0) ? 32'd1 : 32'd0,
  localparam logic [31:0] LPARA_BUS2_EN = (PARA_ASIL_TARGET >= 32'd2) ? 32'd1 : 32'd0,
  localparam logic [31:0] LPARA_LOCK_EN = (PARA_ASIL_TARGET != 32'd0) ? 32'd1 : PARA_LOCK_EN,
  localparam logic [31:0] LPARA_SAFE_EN = (PARA_ASIL_TARGET != 32'd0) ? 32'd1 : PARA_SAFE_EN,
  localparam logic [31:0] LPARA_OCHK_EN = (PARA_ASIL_TARGET != 32'd0) ? 32'd1 : PARA_OCHK_EN,
  localparam logic [31:0] LPARA_PAR_EN = (PARA_ASIL_TARGET != 32'd0) ? 32'd1 : PARA_APB_PAR_EN,
  localparam logic [31:0] LPARA_CCHK_EN = (PARA_ASIL_TARGET != 32'd0) ? 32'd1 : PARA_CFG_CHK_EN,
  localparam logic [31:0] LPARA_CIN_W = 2 * PARA_PIN_NUM + 2 * LPARA_SYNC_W + 82,
  localparam logic [31:0] LPARA_COUT_W = LPARA_SYNC_W + LPARA_LVLCFG_W + LPARA_WKCFG_W + 18 * PARA_PIN_NUM + 89,
  localparam logic [31:0] LPARA_REQ_W = (PARA_ASIL_TARGET >= 32'd2) ? 32'd11 : 32'd21,
  localparam logic [31:0] LPARA_RSP_W = (PARA_ASIL_TARGET >= 32'd2) ? 32'd40 : 32'd0,
  localparam logic [31:0] LPARA_RDY_W = 2,
  localparam logic [31:0] LPARA_AOUT_W = 2 * PARA_PIN_NUM + 3 + LPARA_RDY_W
) (
  // Clocks, resets and integration controls
  input  wire                     i_clk_apb,
  input  wire                     i_rst_n_apb,
  input  wire                     i_clk_aon,
  input  wire                     i_rst_n_aon,
  input  wire                     i_dft_scan_mode,
  input  wire                     i_ctrl_protect_en,
  input  wire                     i_ctrl_slverr_en,

  // APB completer
  input  wire                     i_apb_psel,
  input  wire                     i_apb_penable,
  input  wire                     i_apb_pwrite,
  input  wire  [15:0]             i_apb_paddr,
  input  wire  [31:0]             i_apb_pwdata,
  input  wire  [3:0]              i_apb_pstrb,
  input  wire  [2:0]              i_apb_pprot,
  output logic                    o_apb_pready,
  output logic [31:0]             o_apb_prdata,
  output logic                    o_apb_pslverr,

  // APB5 interface parity
  input  wire  [1:0]              i_apb_paddrchk,
  input  wire                     i_apb_pctrlchk,
  input  wire                     i_apb_pselchk,
  input  wire                     i_apb_penablechk,
  input  wire  [3:0]              i_apb_pwdatachk,
  input  wire                     i_apb_pstrbchk,
  output logic                    o_apb_preadychk,
  output logic [3:0]              o_apb_prdatachk,
  output logic                    o_apb_pslverrchk,

  // Pads
  input  wire  [PARA_PIN_NUM-1:0] i_pad_in,
  output logic [PARA_PIN_NUM-1:0] o_pad_out,
  output logic [PARA_PIN_NUM-1:0] o_pad_oe,

  // Interrupts and events
  output logic                    o_int_gpio,
  output logic [PARA_PIN_NUM-1:0] o_int_pin,
  output logic                    o_int_sys,
  output logic                    o_int_wake,
  output logic [PARA_PIN_NUM-1:0] o_evt_pin,

  // Capture and DMA
  input  wire                     i_cap_strb,
  output logic                    o_dma_cap_req,
  input  wire                     i_dma_cap_ack,
  input  wire                     i_dout_trig,
  output logic                    o_dma_out_req,
  input  wire                     i_dma_out_ack,
  output logic [1:0]              o_dma_pin_req,
  input  wire  [1:0]              i_dma_pin_ack,

  // Alternate functions
  input  wire  [PARA_PIN_NUM-1:0] i_alt0_out,
  input  wire  [PARA_PIN_NUM-1:0] i_alt0_oe,
  output logic [PARA_PIN_NUM-1:0] o_alt0_in,
  input  wire  [PARA_PIN_NUM-1:0] i_alt1_out,
  input  wire  [PARA_PIN_NUM-1:0] i_alt1_oe,
  output logic [PARA_PIN_NUM-1:0] o_alt1_in,

  // Safe state
  input  wire                     i_safe_req,

  // Safety alarm: 0 and 1 without an alarm; constant with PARA_ASIL_TARGET = 0
  output logic                    o_safety_alarm_p,
  output logic                    o_safety_alarm_n
);

  // Internal signal declarations: resets
  logic                              w_rst_n_apb;
  logic                              w_rst_n_aon;
  logic                              w_rst_n_lvl;
  logic                              w_rst_n_hs;

  // Internal signal declarations: synchronizer banks and the always-on path
  logic [LPARA_SYNC_W-1:0]           w_apb_a;
  logic [LPARA_SYNC_W-1:0]           w_apb_a_r;
  logic [LPARA_SYNC_W-1:0]           w_apb_s;
  logic [LPARA_LVL_W-1:0]            w_lvl_a;
  logic [LPARA_LVL_W-1:0]            w_lvl_s;
  logic [LPARA_WKCFG_W-1:0]          w_wake_s;
  logic [PARA_PIN_NUM-1:0]           w_lvl_aon;
  logic                              w_vld_aon;
  logic [PARA_PIN_NUM-1:0]           w_wake_sts;
  logic                              w_clr_ack_tgl;
  logic [1:0]                        w_clr_rdy;
  logic [LPARA_SYNC_W-1:0]           w_apb_r;
  logic [LPARA_SYNC_W-1:0]           w_sync_chk;
  logic [LPARA_LVL_W-1:0]            w_lvl_r;
  logic [LPARA_LVL_W-1:0]            w_lvl_chk;
  logic [LPARA_WKCFG_W-1:0]          w_wake_r;
  logic [LPARA_WKCFG_W-1:0]          w_wake_chk;
  logic                              w_err_sync_apb;
  logic                              w_err_sync_lvl;
  logic                              w_err_sync_wk;

  // Internal signal declarations: safety logic
  logic                              w_force_p;
  logic                              w_force_n;
  logic                              w_force_s;
  logic [LPARA_DET_NUM-1:0]          w_alarm_sts;
  logic                              w_run_apb;
  logic                              w_run_aon;
  logic                              w_busy;
  logic [PARA_PIN_NUM-1:0]           w_sfty_pin;
  logic [PARA_PIN_NUM-1:0]           w_sfty_pin_aon;
  logic [LPARA_DET_NUM-1:0]          w_sfty_clr;
  logic [LPARA_DET_NUM-1:0]          w_sfty_inj;
  logic [2:0]                        w_inj_aon;
  logic [PARA_PIN_NUM-1:0]           w_pad_dir;
  logic                              w_ochk_alm;
  logic                              w_dup_err;
  logic                              w_safe_hold_r;
  logic                              w_rst_n_core_r;
  logic [PARA_PIN_NUM-1:0]           w_safe_en_r;
  logic [PARA_PIN_NUM-1:0]           w_safe_oe_r;
  logic [PARA_PIN_NUM-1:0]           w_safe_val_r;
  logic                              w_safe_latch_r;
  logic                              w_safe_rel_we_r;

  // Internal signal declarations: core, bus and pad interconnect
  logic                              w_csr_psel;
  logic                              w_csr_pready;
  logic                              w_csr_pslverr;
  logic [31:0]                       w_csr_prdata;
  logic                              w_par_inj;
  logic                              w_par_err_evt;
  logic [15:0]                       w_par_sts_addr;
  logic [LPARA_SRC_W-1:0]            w_par_sts_src;
  logic [LPARA_LVLCFG_W-1:0]         w_lvl_cfg;
  logic [LPARA_WKCFG_W-1:0]          w_wake_cfg;
  logic [PARA_PIN_NUM-1:0]           w_gpio_out;
  logic [PARA_PIN_NUM-1:0]           w_gpio_oe;
  logic [2*PARA_PIN_NUM-1:0]         w_alt_sel_nxt;
  logic [PARA_PIN_NUM-1:0]           w_alt_idle;
  logic [PARA_PIN_NUM-1:0]           w_pad_sync;
  logic [PARA_PIN_NUM-1:0]           w_safe_en;
  logic [PARA_PIN_NUM-1:0]           w_safe_oe;
  logic [PARA_PIN_NUM-1:0]           w_safe_val;
  logic                              w_safe_latch;
  logic                              w_safe_rel_we;
  logic [PARA_PIN_NUM-1:0]           w_ochk_en;
  logic [7:0]                        w_ochk_presc;
  logic [3:0]                        w_ochk_len;
  logic                              w_cchk_en;
  logic                              w_cchk_inj;
  logic [PARA_PIN_NUM-1:0]           w_reg_oe;
  logic [PARA_PIN_NUM-1:0]           w_reg_od;
  logic [PARA_PIN_NUM-1:0]           w_reg_safe_en;
  logic [PARA_PIN_NUM-1:0]           w_reg_safe_oe;
  logic [PARA_PIN_NUM-1:0]           w_reg_safe_val;
  logic [7:0]                        w_cfg_upd;
  logic                              w_safe_req_s;
  logic                              w_safe_hold;
  logic [PARA_PIN_NUM-1:0]           w_ochk_set;
  logic                              w_cfg_err_evt;

  // Reset synchronizers: asynchronous assertion, synchronous release per clock domain; the
  // scan mode passes the reset input through (spec 7.2).
  m_vlsit_rst_sync_scan #(
    .PARA_RST_SYNC_TYPE (LPARA_RST_SYNC_TYPE)
  ) u_rst_sync_apb (
    .i_clk_dst   (i_clk_apb),
    .i_rst_n_src (i_rst_n_apb),
    .i_scan_mode (i_dft_scan_mode),
    .o_rst_n_dst (w_rst_n_apb)
  );

  m_vlsit_rst_sync_scan #(
    .PARA_RST_SYNC_TYPE (LPARA_RST_SYNC_TYPE)
  ) u_rst_sync_aon (
    .i_clk_dst   (i_clk_aon),
    .i_rst_n_src (i_rst_n_aon),
    .i_scan_mode (i_dft_scan_mode),
    .o_rst_n_dst (w_rst_n_aon)
  );

  // Resets of u_aon: the level path (DEC-031), delayed so that w_vld_aon falls first, and the clear
  // ready flag (DEC-029), asserted by a reset of either domain.
  m_gpio_rst_lvl #(
    .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
  ) u_rst_lvl (
    .i_clk_aon       (i_clk_aon),
    .i_rst_n_aon     (w_rst_n_aon),
    .i_rst_n_pin     (i_rst_n_aon),
    .i_rst_n_pin_apb (i_rst_n_apb),
    .i_dft_scan_mode (i_dft_scan_mode),
    .o_rst_n_lvl     (w_rst_n_lvl),
    .o_rst_n_hs      (w_rst_n_hs)
  );

  // Bus logic u_bus: interface parity and the APB response.
  m_gpio_bus #(
    .PARA_APB_PAR_EN (LPARA_PAR_EN)
  ) u_bus (
    .i_clk_apb         (i_clk_apb),
    .i_rst_n_apb       (w_rst_n_apb),
    .i_apb_psel        (i_apb_psel),
    .i_apb_penable     (i_apb_penable),
    .i_apb_pwrite      (i_apb_pwrite),
    .i_apb_paddr       (i_apb_paddr),
    .i_apb_pwdata      (i_apb_pwdata),
    .i_apb_pstrb       (i_apb_pstrb),
    .i_apb_pprot       (i_apb_pprot),
    .i_apb_paddrchk    (i_apb_paddrchk),
    .i_apb_pctrlchk    (i_apb_pctrlchk),
    .i_apb_pselchk     (i_apb_pselchk),
    .i_apb_penablechk  (i_apb_penablechk),
    .i_apb_pwdatachk   (i_apb_pwdatachk),
    .i_apb_pstrbchk    (i_apb_pstrbchk),
    .o_apb_pready      (o_apb_pready),
    .o_apb_prdata      (o_apb_prdata),
    .o_apb_pslverr     (o_apb_pslverr),
    .o_apb_preadychk   (o_apb_preadychk),
    .o_apb_prdatachk   (o_apb_prdatachk),
    .o_apb_pslverrchk  (o_apb_pslverrchk),
    .o_csr_psel        (w_csr_psel),
    .i_csr_pready      (w_csr_pready),
    .i_csr_pslverr     (w_csr_pslverr),
    .i_csr_prdata      (w_csr_prdata),
    .i_par_inj         (w_par_inj),
    .i_inj_chk         (w_sfty_inj[11]),
    .o_par_err_evt     (w_par_err_evt),
    .o_par_sts_addr    (w_par_sts_addr),
    .o_par_sts_src     (w_par_sts_src)
  );

  // Inputs of the CLK-APB bank.
  assign w_apb_a   = {i_cap_strb, w_clr_rdy[0], w_clr_ack_tgl, w_wake_sts, w_vld_aon, w_lvl_aon,
                      i_pad_in};
  // The second synchronizers get the second flop of the clear ready flag (DEC-049).
  assign w_apb_a_r = {i_cap_strb, w_clr_rdy[1], w_clr_ack_tgl, w_wake_sts, w_vld_aon, w_lvl_aon,
                      i_pad_in};

  // Synchronizer bank u_sync_apb (CDC-001, CDC-003, CDC-006, CDC-007).
  m_gpio_sync #(
    .PARA_WIDTH       (LPARA_SYNC_W),
    .PARA_DUAL_EN     (LPARA_SFTY_EN),
    .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
  ) u_sync_apb (
    .i_clk_dst   (i_clk_apb),
    .i_rst_n_dst (w_rst_n_apb),
    .i_d         (w_apb_a),
    .i_d_r       (w_apb_a_r),
    .o_q         (w_apb_s),
    .o_q_r       (w_apb_r),
    .i_chk       (w_sync_chk),
    .i_inj       (w_sfty_inj[4]),
    .o_err       (w_err_sync_apb)
  );

  // Register-clock core u_core.
  m_gpio_core #(
    .PARA_PIN_NUM     (PARA_PIN_NUM),
    .PARA_CNT_EN      (PARA_CNT_EN),
    .PARA_DBNC_EN     (PARA_DBNC_EN),
    .PARA_WAKE_EN     (PARA_WAKE_EN),
    .PARA_EVT_EN      (PARA_EVT_EN),
    .PARA_PM_NUM      (PARA_PM_NUM),
    .PARA_CAP_EN      (PARA_CAP_EN),
    .PARA_CAP_W       (PARA_CAP_W),
    .PARA_CAP_DEPTH   (PARA_CAP_DEPTH),
    .PARA_CAP_LSB     (PARA_CAP_LSB),
    .PARA_DOUT_EN     (PARA_DOUT_EN),
    .PARA_PDMA_NUM    (PARA_PDMA_NUM),
    .PARA_LOCK_EN     (LPARA_LOCK_EN),
    .PARA_ALT_NUM     (PARA_ALT_NUM),
    .PARA_OE_BOOT     (PARA_OE_BOOT),
    .PARA_OUT_BOOT    (PARA_OUT_BOOT),
    .PARA_OD_BOOT     (PARA_OD_BOOT),
    .PARA_ALT_BOOT_LO (PARA_ALT_BOOT_LO),
    .PARA_ALT_BOOT_HI (PARA_ALT_BOOT_HI),
    .PARA_IRQ_PINS    (PARA_IRQ_PINS),
    .PARA_DBNC_PINS   (PARA_DBNC_PINS),
    .PARA_CNT_PINS    (PARA_CNT_PINS),
    .PARA_SAFE_EN     (LPARA_SAFE_EN),
    .PARA_OCHK_EN     (LPARA_OCHK_EN),
    .PARA_APB_PAR_EN  (LPARA_PAR_EN),
    .PARA_CFG_CHK_EN  (LPARA_CCHK_EN),
    .PARA_ASIL_TARGET (PARA_ASIL_TARGET),
    .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
  ) u_core (
    .i_clk_apb          (i_clk_apb),
    .i_rst_n_apb        (w_rst_n_apb),
    .i_csr_psel         (w_csr_psel),
    .i_apb_penable      (i_apb_penable),
    .i_apb_pwrite       (i_apb_pwrite),
    .i_apb_paddr        (i_apb_paddr),
    .i_apb_pwdata       (i_apb_pwdata),
    .i_apb_pstrb        (i_apb_pstrb),
    .i_apb_pprot        (i_apb_pprot),
    .i_ctrl_protect_en  (i_ctrl_protect_en),
    .i_ctrl_slverr_en   (i_ctrl_slverr_en),
    .o_csr_pready       (w_csr_pready),
    .o_csr_pslverr      (w_csr_pslverr),
    .o_csr_prdata       (w_csr_prdata),
    .o_par_inj          (w_par_inj),
    .i_par_err_evt      (w_par_err_evt),
    .i_par_sts_addr     (w_par_sts_addr),
    .i_par_sts_src      (w_par_sts_src),
    .i_pad_dir          (w_pad_dir),
    .i_sync             (w_apb_s),
    .i_sync_r           (w_apb_r),
    .o_sync_chk         (w_sync_chk),
    .o_lvl_cfg          (w_lvl_cfg),
    .o_wake_cfg         (w_wake_cfg),
    .o_gpio_out         (w_gpio_out),
    .o_gpio_oe          (w_gpio_oe),
    .o_alt_sel_nxt      (w_alt_sel_nxt),
    .o_alt_idle         (w_alt_idle),
    .o_pad_sync         (w_pad_sync),
    .o_safe_en          (w_safe_en),
    .o_safe_oe          (w_safe_oe),
    .o_safe_val         (w_safe_val),
    .o_safe_latch       (w_safe_latch),
    .o_safe_rel_we      (w_safe_rel_we),
    .o_ochk_en          (w_ochk_en),
    .o_ochk_presc       (w_ochk_presc),
    .o_ochk_len         (w_ochk_len),
    .o_cchk_en          (w_cchk_en),
    .o_cchk_inj         (w_cchk_inj),
    .o_reg_oe           (w_reg_oe),
    .o_reg_od           (w_reg_od),
    .o_reg_safe_en      (w_reg_safe_en),
    .o_reg_safe_oe      (w_reg_safe_oe),
    .o_reg_safe_val     (w_reg_safe_val),
    .o_cfg_upd          (w_cfg_upd),
    .i_safe_req_s       (w_safe_req_s),
    .i_safe_hold        (w_safe_hold),
    .i_ochk_set         (w_ochk_set),
    .i_cfg_err_evt      (w_cfg_err_evt),
    .i_alarm_sts        (w_alarm_sts),
    .i_run_apb          (w_run_apb),
    .i_run_aon          (w_run_aon),
    .i_busy             (w_busy),
    .o_sfty_pin         (w_sfty_pin),
    .o_sfty_clr         (w_sfty_clr),
    .o_sfty_inj         (w_sfty_inj),
    .o_int_gpio         (o_int_gpio),
    .o_int_pin          (o_int_pin),
    .o_int_sys          (o_int_sys),
    .o_evt_pin          (o_evt_pin),
    .o_dma_cap_req      (o_dma_cap_req),
    .i_dma_cap_ack      (i_dma_cap_ack),
    .i_dout_trig        (i_dout_trig),
    .o_dma_out_req      (o_dma_out_req),
    .i_dma_out_ack      (i_dma_out_ack),
    .o_dma_pin_req      (o_dma_pin_req),
    .i_dma_pin_ack      (i_dma_pin_ack)
  );

  // Synchronizer bank u_sync_lvl of the level path: pad levels and debounce settings
  // (CDC-002, CDC-005), with the delayed reset of the level path.
  // The settings are always watched by the synchronizer check, the pads by gpio_sfty_pin.
  assign w_lvl_a    = {w_lvl_cfg, i_pad_in};
  assign w_lvl_chk  = {{LPARA_LVLCFG_W{1'b1}}, w_sfty_pin_aon};
  assign w_wake_chk = '1;
  m_gpio_sync #(
    .PARA_WIDTH       (LPARA_LVL_W),
    .PARA_DUAL_EN     (LPARA_SFTY_EN),
    .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
  ) u_sync_lvl (
    .i_clk_dst   (i_clk_aon),
    .i_rst_n_dst (w_rst_n_lvl),
    .i_d         (w_lvl_a),
    .i_d_r       (w_lvl_a),
    .o_q         (w_lvl_s),
    .o_q_r       (w_lvl_r),
    .i_chk       (w_lvl_chk),
    .i_inj       (w_inj_aon[2]),
    .o_err       (w_err_sync_lvl)
  );

  // Synchronizer bank u_sync_wake: wake settings and the clear handshake (CDC-004, CDC-005),
  // present with PARA_WAKE_EN = 1.
  if (PARA_WAKE_EN == 32'd1) begin : gen_sync_wake
    m_gpio_sync #(
      .PARA_WIDTH       (LPARA_WKCFG_W),
      .PARA_DUAL_EN     (LPARA_SFTY_EN),
      .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
    ) u_sync_wake (
      .i_clk_dst   (i_clk_aon),
      .i_rst_n_dst (w_rst_n_aon),
      .i_d         (w_wake_cfg),
      .i_d_r       (w_wake_cfg),
      .o_q         (w_wake_s),
      .o_q_r       (w_wake_r),
      .i_chk       (w_wake_chk),
      .i_inj       (1'b0),
      .o_err       (w_err_sync_wk)
    );
  end
  else begin : gen_no_sync_wake
    // Wake-up removed: no setting crosses.
    assign w_wake_s      = '0;
    assign w_wake_r      = '0;
    assign w_err_sync_wk = 1'b0;
  end

  // Always-on input path u_aon.
  m_gpio_aon #(
    .PARA_PIN_NUM     (PARA_PIN_NUM),
    .PARA_DBNC_EN     (PARA_DBNC_EN),
    .PARA_DBNC_PINS   (PARA_DBNC_PINS),
    .PARA_WAKE_EN     (PARA_WAKE_EN),
    .PARA_DUAL_EN     (LPARA_SFTY_EN),
    .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
  ) u_aon (
    .i_clk_aon     (i_clk_aon),
    .i_rst_n_aon   (w_rst_n_aon),
    .i_rst_n_lvl   (w_rst_n_lvl),
    .i_lvl_sync    (w_lvl_s),
    .i_lvl_sync_r  (w_lvl_r),
    .i_cfg_sync    (w_wake_s),
    .i_cfg_sync_r  (w_wake_r),
    .o_clr_ack_tgl (w_clr_ack_tgl),
    .i_rst_n_hs    (w_rst_n_hs),
    .o_clr_rdy     (w_clr_rdy),
    .o_lvl_aon     (w_lvl_aon),
    .o_vld_aon     (w_vld_aon),
    .o_wake_sts    (w_wake_sts),
    .o_int_wake    (o_int_wake)
  );

  // Pad-side logic u_pad.
  m_gpio_pad #(
    .PARA_PIN_NUM     (PARA_PIN_NUM),
    .PARA_ALT_NUM     (PARA_ALT_NUM),
    .PARA_ALT_BOOT_LO (PARA_ALT_BOOT_LO),
    .PARA_ALT_BOOT_HI (PARA_ALT_BOOT_HI),
    .PARA_SAFE_EN     (LPARA_SAFE_EN),
    .PARA_OCHK_EN     (LPARA_OCHK_EN),
    .PARA_CFG_CHK_EN  (LPARA_CCHK_EN),
    .PARA_ASIL_TARGET (PARA_ASIL_TARGET),
    .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
  ) u_pad (
    .i_clk_apb       (i_clk_apb),
    .i_rst_n_apb     (w_rst_n_apb),
    .i_gpio_out      (w_gpio_out),
    .i_gpio_oe       (w_gpio_oe),
    .i_alt_sel_nxt   (w_alt_sel_nxt),
    .i_alt0_out      (i_alt0_out),
    .i_alt0_oe       (i_alt0_oe),
    .i_alt1_out      (i_alt1_out),
    .i_alt1_oe       (i_alt1_oe),
    .i_alt_idle      (w_alt_idle),
    .o_alt0_in       (o_alt0_in),
    .o_alt1_in       (o_alt1_in),
    .i_pad_in        (i_pad_in),
    .i_pad_sync      (w_pad_sync),
    .i_safe_req      (i_safe_req),
    .i_safe_en       (w_safe_en),
    .i_safe_oe       (w_safe_oe),
    .i_safe_val      (w_safe_val),
    .i_safe_latch    (w_safe_latch),
    .i_safe_rel_we   (w_safe_rel_we),
    .o_safe_req_s    (w_safe_req_s),
    .o_safe_hold     (w_safe_hold),
    .i_force_p       (w_force_p),
    .i_force_n       (w_force_n),
    .i_force_s       (w_force_s),
    .i_rst_n_r       (w_rst_n_core_r),
    .i_safe_en_r     (w_safe_en_r),
    .i_safe_oe_r     (w_safe_oe_r),
    .i_safe_val_r    (w_safe_val_r),
    .i_safe_latch_r  (w_safe_latch_r),
    .i_safe_rel_we_r (w_safe_rel_we_r),
    .i_inj_dup       (w_sfty_inj[8]),
    .o_safe_hold_r   (w_safe_hold_r),
    .o_dup_err       (w_dup_err),
    .i_sfty_pin      (w_sfty_pin),
    .o_pad_dir       (w_pad_dir),
    .i_inj_ochk      (w_sfty_inj[9]),
    .o_ochk_alm      (w_ochk_alm),
    .i_ochk_en       (w_ochk_en),
    .i_ochk_presc    (w_ochk_presc),
    .i_ochk_len      (w_ochk_len),
    .o_ochk_set      (w_ochk_set),
    .i_cchk_en       (w_cchk_en),
    .i_cchk_inj      (w_cchk_inj),
    .i_reg_oe        (w_reg_oe),
    .i_reg_od        (w_reg_od),
    .i_reg_safe_en   (w_reg_safe_en),
    .i_reg_safe_oe   (w_reg_safe_oe),
    .i_reg_safe_val  (w_reg_safe_val),
    .i_reg_safe_ctrl (w_safe_latch),
    .i_cfg_upd       (w_cfg_upd),
    .o_cfg_err_evt   (w_cfg_err_evt),
    .o_pad_out       (o_pad_out),
    .o_pad_oe        (o_pad_oe)
  );

  // Safety logic of PARA_ASIL_TARGET = 1 and 2.
  if (PARA_ASIL_TARGET != 32'd0) begin : gen_sfty
    // Internal signal declarations: resets and bundles of the lockstep copies
    logic                              w_rst_n_apb_r;
    logic                              w_rst_n_aon_r;
    logic                              w_rst_n_aon_c;
    logic                              w_rst_n_lvl_c;
    logic                              w_rst_n_hs_c;
    logic [LPARA_CIN_W-1:0]            w_cin;
    logic [LPARA_CIN_W-1:0]            w_cin_d;
    logic [LPARA_REQ_W-1:0]            w_req;
    logic [LPARA_REQ_W-1:0]            w_req_d;
    logic [LPARA_COUT_W-1:0]           w_cout;
    logic [LPARA_COUT_W-1:0]           w_cout_r;
    logic [LPARA_COUT_W+LPARA_RSP_W-1:0] w_cmp;
    logic [LPARA_COUT_W+LPARA_RSP_W-1:0] w_cmp_r;
    logic [LPARA_AOUT_W-1:0]           w_aout;
    logic [LPARA_AOUT_W-1:0]           w_aout_r;
    logic                              w_err_dcls_apb;
    logic                              w_err_rst_apb;
    logic                              w_err_dcls_aon;
    logic                              w_err_rst_aon;
    logic                              w_run_aon_a;
    logic                              w_dead_apb;
    logic                              w_dead_aon;
    logic                              w_err_mon_pad;
    logic                              w_err_mon_alt;
    logic [LPARA_DET_NUM-1:0]          w_err_apb;
    logic [LPARA_LVL_W-1:0]            w_lvl_s_d;
    logic [LPARA_LVL_W-1:0]            w_lvl_r_d;
    logic [LPARA_WKCFG_W-1:0]          w_wake_s_d;
    logic [LPARA_WKCFG_W-1:0]          w_wake_r_d;

    // Internal signal declarations: delayed inputs of the core copy
    logic                              w_apb_penable_d;
    logic                              w_apb_pwrite_d;
    logic [15:0]                       w_apb_paddr_d;
    logic [31:0]                       w_apb_pwdata_d;
    logic [3:0]                        w_apb_pstrb_d;
    logic [2:0]                        w_apb_pprot_d;
    logic                              w_ctrl_protect_en_d;
    logic                              w_ctrl_slverr_en_d;
    logic [PARA_PIN_NUM-1:0]           w_pad_dir_d;
    logic [LPARA_SYNC_W-1:0]           w_sync_d;
    logic [LPARA_SYNC_W-1:0]           w_sync_r_d;
    logic                              w_safe_req_s_d;
    logic                              w_safe_hold_d;
    logic [PARA_PIN_NUM-1:0]           w_ochk_set_d;
    logic                              w_cfg_err_evt_d;
    logic [LPARA_DET_NUM-1:0]          w_alarm_sts_d;
    logic                              w_run_apb_d;
    logic                              w_run_aon_d;
    logic                              w_busy_d;
    logic                              w_dma_cap_ack_d;
    logic                              w_dout_trig_d;
    logic                              w_dma_out_ack_d;
    logic [1:0]                        w_dma_pin_ack_d;
    logic                              w_csr_psel_d;
    logic                              w_par_err_evt_d;
    logic [15:0]                       w_par_sts_addr_d;
    logic [LPARA_SRC_W-1:0]            w_par_sts_src_d;

    // Internal signal declarations: outputs of the core copy
    logic                              w_csr_pready_r;
    logic                              w_csr_pslverr_r;
    logic [31:0]                       w_csr_prdata_r;
    logic                              w_par_inj_r;
    logic [LPARA_SYNC_W-1:0]           w_sync_chk_r;
    logic [LPARA_LVLCFG_W-1:0]         w_lvl_cfg_r;
    logic [LPARA_WKCFG_W-1:0]          w_wake_cfg_r;
    logic [PARA_PIN_NUM-1:0]           w_gpio_out_r;
    logic [PARA_PIN_NUM-1:0]           w_gpio_oe_r;
    logic [2*PARA_PIN_NUM-1:0]         w_alt_sel_nxt_r;
    logic [PARA_PIN_NUM-1:0]           w_alt_idle_r;
    logic [PARA_PIN_NUM-1:0]           w_pad_sync_r;
    logic [PARA_PIN_NUM-1:0]           w_ochk_en_r;
    logic [7:0]                        w_ochk_presc_r;
    logic [3:0]                        w_ochk_len_r;
    logic                              w_cchk_en_r;
    logic                              w_cchk_inj_r;
    logic [PARA_PIN_NUM-1:0]           w_reg_oe_r;
    logic [PARA_PIN_NUM-1:0]           w_reg_od_r;
    logic [PARA_PIN_NUM-1:0]           w_reg_safe_en_r;
    logic [PARA_PIN_NUM-1:0]           w_reg_safe_oe_r;
    logic [PARA_PIN_NUM-1:0]           w_reg_safe_val_r;
    logic [7:0]                        w_cfg_upd_r;
    logic [PARA_PIN_NUM-1:0]           w_sfty_pin_r;
    logic [LPARA_DET_NUM-1:0]          w_sfty_clr_r;
    logic [LPARA_DET_NUM-1:0]          w_sfty_inj_r;
    logic                              w_int_gpio_r;
    logic [PARA_PIN_NUM-1:0]           w_int_pin_r;
    logic                              w_int_sys_r;
    logic [PARA_PIN_NUM-1:0]           w_evt_pin_r;
    logic                              w_dma_cap_req_r;
    logic                              w_dma_out_req_r;
    logic [1:0]                        w_dma_pin_req_r;

    // Internal signal declarations: outputs of the always-on copy
    logic [PARA_PIN_NUM-1:0]           w_lvl_aon_r;
    logic                              w_vld_aon_r;
    logic [PARA_PIN_NUM-1:0]           w_wake_sts_r;
    logic                              w_int_wake_r;
    logic                              w_clr_ack_tgl_r;
    logic [1:0]                        w_clr_rdy_r;

    // Reset synchronizers of the copies.
    m_vlsit_rst_sync_scan #(
      .PARA_RST_SYNC_TYPE (LPARA_RST_SYNC_TYPE)
    ) u_dont_touch_rst_sync_apb_r (
      .i_clk_dst   (i_clk_apb),
      .i_rst_n_src (i_rst_n_apb),
      .i_scan_mode (i_dft_scan_mode),
      .o_rst_n_dst (w_rst_n_apb_r)
    );

    m_vlsit_rst_sync_scan #(
      .PARA_RST_SYNC_TYPE (LPARA_RST_SYNC_TYPE)
    ) u_dont_touch_rst_sync_aon_r (
      .i_clk_dst   (i_clk_aon),
      .i_rst_n_src (i_rst_n_aon),
      .i_scan_mode (i_dft_scan_mode),
      .o_rst_n_dst (w_rst_n_aon_r)
    );

    // Lockstep in CLK-APB (SM-07): input and output bundles of u_core, in port order.
    assign w_cin  = {
        i_apb_penable, i_apb_pwrite, i_apb_paddr, i_apb_pwdata, i_apb_pstrb, i_apb_pprot,
        i_ctrl_protect_en, i_ctrl_slverr_en, w_pad_dir, w_apb_s, w_apb_r, w_safe_req_s,
        w_safe_hold, w_ochk_set, w_cfg_err_evt, w_alarm_sts,
        w_run_apb, w_run_aon, w_busy, i_dma_cap_ack, i_dout_trig, i_dma_out_ack,
        i_dma_pin_ack};
    // The same bundle two cycles later, for the core copy.
    assign {
        w_apb_penable_d, w_apb_pwrite_d, w_apb_paddr_d, w_apb_pwdata_d, w_apb_pstrb_d,
        w_apb_pprot_d, w_ctrl_protect_en_d, w_ctrl_slverr_en_d, w_pad_dir_d, w_sync_d,
        w_sync_r_d, w_safe_req_s_d, w_safe_hold_d, w_ochk_set_d,
        w_cfg_err_evt_d, w_alarm_sts_d, w_run_apb_d, w_run_aon_d, w_busy_d, w_dma_cap_ack_d,
        w_dout_trig_d, w_dma_out_ack_d, w_dma_pin_ack_d} = w_cin_d;
    // Output bundle of the main core.
    assign w_cout = {
        w_csr_pready, w_csr_pslverr, w_csr_prdata, w_par_inj, w_sync_chk, w_lvl_cfg,
        w_wake_cfg, w_gpio_out, w_gpio_oe, w_alt_sel_nxt, w_alt_idle, w_pad_sync, w_safe_en,
        w_safe_oe, w_safe_val, w_safe_latch, w_safe_rel_we, w_ochk_en, w_ochk_presc,
        w_ochk_len, w_cchk_en, w_cchk_inj, w_reg_oe, w_reg_od, w_reg_safe_en, w_reg_safe_oe,
        w_reg_safe_val, w_cfg_upd, w_sfty_pin, w_sfty_clr, w_sfty_inj, o_int_gpio,
        o_int_pin, o_int_sys, o_evt_pin, o_dma_cap_req, o_dma_out_req, o_dma_pin_req};
    // Output bundle of the core copy.
    assign w_cout_r = {
        w_csr_pready_r, w_csr_pslverr_r, w_csr_prdata_r, w_par_inj_r, w_sync_chk_r,
        w_lvl_cfg_r, w_wake_cfg_r, w_gpio_out_r, w_gpio_oe_r, w_alt_sel_nxt_r, w_alt_idle_r,
        w_pad_sync_r, w_safe_en_r, w_safe_oe_r, w_safe_val_r, w_safe_latch_r,
        w_safe_rel_we_r, w_ochk_en_r, w_ochk_presc_r, w_ochk_len_r, w_cchk_en_r,
        w_cchk_inj_r, w_reg_oe_r, w_reg_od_r, w_reg_safe_en_r, w_reg_safe_oe_r,
        w_reg_safe_val_r, w_cfg_upd_r, w_sfty_pin_r, w_sfty_clr_r, w_sfty_inj_r,
        w_int_gpio_r, w_int_pin_r, w_int_sys_r, w_evt_pin_r, w_dma_cap_req_r,
        w_dma_out_req_r, w_dma_pin_req_r};

    if (PARA_ASIL_TARGET >= 32'd2) begin : gen_bus2
      // Internal signal declarations: delayed bus request and the response of the bus copy
      logic                              w_apb_psel_d;
      logic [1:0]                        w_apb_paddrchk_d;
      logic                              w_apb_pctrlchk_d;
      logic                              w_apb_pselchk_d;
      logic                              w_apb_penablechk_d;
      logic [3:0]                        w_apb_pwdatachk_d;
      logic                              w_apb_pstrbchk_d;
      logic                              w_apb_pready_r;
      logic [31:0]                       w_apb_prdata_r;
      logic                              w_apb_pslverr_r;
      logic                              w_apb_preadychk_r;
      logic [3:0]                        w_apb_prdatachk_r;
      logic                              w_apb_pslverrchk_r;

      // Level 2 (SM-12): the bus copy gets the delayed request, and the bus response is compared.
      assign w_req = {
          i_apb_psel, i_apb_paddrchk, i_apb_pctrlchk, i_apb_pselchk, i_apb_penablechk,
          i_apb_pwdatachk, i_apb_pstrbchk};
      // The request for the bus copy, two cycles later.
      assign {
          w_apb_psel_d, w_apb_paddrchk_d, w_apb_pctrlchk_d, w_apb_pselchk_d,
          w_apb_penablechk_d, w_apb_pwdatachk_d, w_apb_pstrbchk_d} = w_req_d;
      // Compared bundle of the main logic with the bus response.
      assign w_cmp = {w_cout,
          o_apb_pready, o_apb_prdata, o_apb_pslverr, o_apb_preadychk, o_apb_prdatachk,
          o_apb_pslverrchk};
      // The same bundle of the copies.
      assign w_cmp_r = {w_cout_r,
          w_apb_pready_r, w_apb_prdata_r, w_apb_pslverr_r, w_apb_preadychk_r,
          w_apb_prdatachk_r, w_apb_pslverrchk_r};

      m_gpio_bus #(
        .PARA_APB_PAR_EN (LPARA_PAR_EN)
      ) u_dont_touch_bus_r (
        .i_clk_apb         (i_clk_apb),
        .i_rst_n_apb       (w_rst_n_core_r),
        .i_apb_psel        (w_apb_psel_d),
        .i_apb_penable     (w_apb_penable_d),
        .i_apb_pwrite      (w_apb_pwrite_d),
        .i_apb_paddr       (w_apb_paddr_d),
        .i_apb_pwdata      (w_apb_pwdata_d),
        .i_apb_pstrb       (w_apb_pstrb_d),
        .i_apb_pprot       (w_apb_pprot_d),
        .i_apb_paddrchk    (w_apb_paddrchk_d),
        .i_apb_pctrlchk    (w_apb_pctrlchk_d),
        .i_apb_pselchk     (w_apb_pselchk_d),
        .i_apb_penablechk  (w_apb_penablechk_d),
        .i_apb_pwdatachk   (w_apb_pwdatachk_d),
        .i_apb_pstrbchk    (w_apb_pstrbchk_d),
        .o_apb_pready      (w_apb_pready_r),
        .o_apb_prdata      (w_apb_prdata_r),
        .o_apb_pslverr     (w_apb_pslverr_r),
        .o_apb_preadychk   (w_apb_preadychk_r),
        .o_apb_prdatachk   (w_apb_prdatachk_r),
        .o_apb_pslverrchk  (w_apb_pslverrchk_r),
        .o_csr_psel        (w_csr_psel_d),
        .i_csr_pready      (w_csr_pready_r),
        .i_csr_pslverr     (w_csr_pslverr_r),
        .i_csr_prdata      (w_csr_prdata_r),
        .i_par_inj         (w_par_inj_r),
        .i_inj_chk         (w_sfty_inj_r[11]),
        .o_par_err_evt     (w_par_err_evt_d),
        .o_par_sts_addr    (w_par_sts_addr_d),
        .o_par_sts_src     (w_par_sts_src_d)
      );
    end
    else begin : gen_bus1
      // Level 1: the core copy gets the delayed results of the one bus logic.
      assign w_req = {
          w_csr_psel, w_par_err_evt, w_par_sts_addr, w_par_sts_src};
      // The bus results for the core copy, two cycles later.
      assign {
          w_csr_psel_d, w_par_err_evt_d, w_par_sts_addr_d, w_par_sts_src_d} = w_req_d;
      // The bus response is not compared at this level.
      assign w_cmp   = w_cout;
      assign w_cmp_r = w_cout_r;
    end

    m_gpio_dcls #(
      .PARA_IN_W   (LPARA_CIN_W + LPARA_REQ_W),
      .PARA_OUT_W  (LPARA_COUT_W + LPARA_RSP_W),
      .PARA_FILT_W (32'd0)
    ) u_dcls_core (
      .i_clk_cmp       (i_clk_apb),
      .i_rst_n_m       (w_rst_n_apb),
      .i_rst_n_c       (w_rst_n_apb_r),
      .i_dft_scan_mode (i_dft_scan_mode),
      .i_in            ({w_req, w_cin}),
      .o_in_d          ({w_req_d, w_cin_d}),
      .o_rst_n_copy    (w_rst_n_core_r),
      .i_out_m         (w_cmp),
      .i_out_c         (w_cmp_r),
      .i_inj_cmp       (w_sfty_inj[0]),
      .i_inj_rst       (w_sfty_inj[2]),
      .o_run           (w_run_apb),
      .o_dead          (w_dead_apb),
      .o_cmp_err       (w_err_dcls_apb),
      .o_rst_err       (w_err_rst_apb)
    );

    m_gpio_core #(
      .PARA_PIN_NUM     (PARA_PIN_NUM),
      .PARA_CNT_EN      (PARA_CNT_EN),
      .PARA_DBNC_EN     (PARA_DBNC_EN),
      .PARA_WAKE_EN     (PARA_WAKE_EN),
      .PARA_EVT_EN      (PARA_EVT_EN),
      .PARA_PM_NUM      (PARA_PM_NUM),
      .PARA_CAP_EN      (PARA_CAP_EN),
      .PARA_CAP_W       (PARA_CAP_W),
      .PARA_CAP_DEPTH   (PARA_CAP_DEPTH),
      .PARA_CAP_LSB     (PARA_CAP_LSB),
      .PARA_DOUT_EN     (PARA_DOUT_EN),
      .PARA_PDMA_NUM    (PARA_PDMA_NUM),
      .PARA_LOCK_EN     (LPARA_LOCK_EN),
      .PARA_ALT_NUM     (PARA_ALT_NUM),
      .PARA_OE_BOOT     (PARA_OE_BOOT),
      .PARA_OUT_BOOT    (PARA_OUT_BOOT),
      .PARA_OD_BOOT     (PARA_OD_BOOT),
      .PARA_ALT_BOOT_LO (PARA_ALT_BOOT_LO),
      .PARA_ALT_BOOT_HI (PARA_ALT_BOOT_HI),
      .PARA_IRQ_PINS    (PARA_IRQ_PINS),
      .PARA_DBNC_PINS   (PARA_DBNC_PINS),
      .PARA_CNT_PINS    (PARA_CNT_PINS),
      .PARA_SAFE_EN     (LPARA_SAFE_EN),
      .PARA_OCHK_EN     (LPARA_OCHK_EN),
      .PARA_APB_PAR_EN  (LPARA_PAR_EN),
      .PARA_CFG_CHK_EN  (LPARA_CCHK_EN),
      .PARA_ASIL_TARGET (PARA_ASIL_TARGET),
      .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
    ) u_dont_touch_core_r (
      .i_clk_apb          (i_clk_apb),
      .i_rst_n_apb        (w_rst_n_core_r),
      .i_apb_penable      (w_apb_penable_d),
      .i_apb_pwrite       (w_apb_pwrite_d),
      .i_apb_paddr        (w_apb_paddr_d),
      .i_apb_pwdata       (w_apb_pwdata_d),
      .i_apb_pstrb        (w_apb_pstrb_d),
      .i_apb_pprot        (w_apb_pprot_d),
      .i_ctrl_protect_en  (w_ctrl_protect_en_d),
      .i_ctrl_slverr_en   (w_ctrl_slverr_en_d),
      .i_pad_dir          (w_pad_dir_d),
      .i_sync             (w_sync_d),
      .i_sync_r           (w_sync_r_d),
      .i_safe_req_s       (w_safe_req_s_d),
      .i_safe_hold        (w_safe_hold_d),
      .i_ochk_set         (w_ochk_set_d),
      .i_cfg_err_evt      (w_cfg_err_evt_d),
      .i_alarm_sts        (w_alarm_sts_d),
      .i_run_apb          (w_run_apb_d),
      .i_run_aon          (w_run_aon_d),
      .i_busy             (w_busy_d),
      .i_dma_cap_ack      (w_dma_cap_ack_d),
      .i_dout_trig        (w_dout_trig_d),
      .i_dma_out_ack      (w_dma_out_ack_d),
      .i_dma_pin_ack      (w_dma_pin_ack_d),
      .i_csr_psel         (w_csr_psel_d),
      .i_par_err_evt      (w_par_err_evt_d),
      .i_par_sts_addr     (w_par_sts_addr_d),
      .i_par_sts_src      (w_par_sts_src_d),
      .o_csr_pready       (w_csr_pready_r),
      .o_csr_pslverr      (w_csr_pslverr_r),
      .o_csr_prdata       (w_csr_prdata_r),
      .o_par_inj          (w_par_inj_r),
      .o_sync_chk         (w_sync_chk_r),
      .o_lvl_cfg          (w_lvl_cfg_r),
      .o_wake_cfg         (w_wake_cfg_r),
      .o_gpio_out         (w_gpio_out_r),
      .o_gpio_oe          (w_gpio_oe_r),
      .o_alt_sel_nxt      (w_alt_sel_nxt_r),
      .o_alt_idle         (w_alt_idle_r),
      .o_pad_sync         (w_pad_sync_r),
      .o_safe_en          (w_safe_en_r),
      .o_safe_oe          (w_safe_oe_r),
      .o_safe_val         (w_safe_val_r),
      .o_safe_latch       (w_safe_latch_r),
      .o_safe_rel_we      (w_safe_rel_we_r),
      .o_ochk_en          (w_ochk_en_r),
      .o_ochk_presc       (w_ochk_presc_r),
      .o_ochk_len         (w_ochk_len_r),
      .o_cchk_en          (w_cchk_en_r),
      .o_cchk_inj         (w_cchk_inj_r),
      .o_reg_oe           (w_reg_oe_r),
      .o_reg_od           (w_reg_od_r),
      .o_reg_safe_en      (w_reg_safe_en_r),
      .o_reg_safe_oe      (w_reg_safe_oe_r),
      .o_reg_safe_val     (w_reg_safe_val_r),
      .o_cfg_upd          (w_cfg_upd_r),
      .o_sfty_pin         (w_sfty_pin_r),
      .o_sfty_clr         (w_sfty_clr_r),
      .o_sfty_inj         (w_sfty_inj_r),
      .o_int_gpio         (w_int_gpio_r),
      .o_int_pin          (w_int_pin_r),
      .o_int_sys          (w_int_sys_r),
      .o_evt_pin          (w_evt_pin_r),
      .o_dma_cap_req      (w_dma_cap_req_r),
      .o_dma_out_req      (w_dma_out_req_r),
      .o_dma_pin_req      (w_dma_pin_req_r)
    );

    // Lockstep in CLK-AON (SM-08): the clear ready flag can fall without a clock and
    // is in the bits 1:0.
    assign w_aout   = {w_lvl_aon, w_vld_aon, w_wake_sts, o_int_wake, w_clr_ack_tgl, w_clr_rdy};
    assign w_aout_r = {w_lvl_aon_r, w_vld_aon_r, w_wake_sts_r, w_int_wake_r, w_clr_ack_tgl_r,
                       w_clr_rdy_r};
    m_gpio_dcls #(
      .PARA_IN_W        (2 * LPARA_LVL_W + 2 * LPARA_WKCFG_W),
      .PARA_OUT_W       (LPARA_AOUT_W),
      .PARA_FILT_W      (LPARA_RDY_W),
      .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
    ) u_dcls_aon (
      .i_clk_cmp       (i_clk_aon),
      .i_rst_n_m       (w_rst_n_aon),
      .i_rst_n_c       (w_rst_n_aon_r),
      .i_dft_scan_mode (i_dft_scan_mode),
      .i_in            ({w_wake_r, w_wake_s, w_lvl_r, w_lvl_s}),
      .o_in_d          ({w_wake_r_d, w_wake_s_d, w_lvl_r_d, w_lvl_s_d}),
      .o_rst_n_copy    (w_rst_n_aon_c),
      .i_out_m         (w_aout),
      .i_out_c         (w_aout_r),
      .i_inj_cmp       (w_inj_aon[0]),
      .i_inj_rst       (w_inj_aon[1]),
      .o_run           (w_run_aon_a),
      .o_dead          (w_dead_aon),
      .o_cmp_err       (w_err_dcls_aon),
      .o_rst_err       (w_err_rst_aon)
    );

    m_gpio_rst_lvl #(
      .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
    ) u_dont_touch_rst_lvl_r (
      .i_clk_aon       (i_clk_aon),
      .i_rst_n_aon     (w_rst_n_aon_c),
      .i_rst_n_pin     (i_rst_n_aon),
      .i_rst_n_pin_apb (i_rst_n_apb),
      .i_dft_scan_mode (i_dft_scan_mode),
      .o_rst_n_lvl     (w_rst_n_lvl_c),
      .o_rst_n_hs      (w_rst_n_hs_c)
    );

    m_gpio_aon #(
      .PARA_PIN_NUM     (PARA_PIN_NUM),
      .PARA_DBNC_EN     (PARA_DBNC_EN),
      .PARA_DBNC_PINS   (PARA_DBNC_PINS),
      .PARA_WAKE_EN     (PARA_WAKE_EN),
      .PARA_DUAL_EN     (LPARA_SFTY_EN),
      .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
    ) u_dont_touch_aon_r (
      .i_clk_aon     (i_clk_aon),
      .i_rst_n_aon   (w_rst_n_aon_c),
      .i_rst_n_lvl   (w_rst_n_lvl_c),
      .i_lvl_sync    (w_lvl_s_d),
      .i_lvl_sync_r  (w_lvl_r_d),
      .i_cfg_sync    (w_wake_s_d),
      .i_cfg_sync_r  (w_wake_r_d),
      .o_clr_ack_tgl (w_clr_ack_tgl_r),
      .i_rst_n_hs    (w_rst_n_hs_c),
      .o_clr_rdy     (w_clr_rdy_r),
      .o_lvl_aon     (w_lvl_aon_r),
      .o_vld_aon     (w_vld_aon_r),
      .o_wake_sts    (w_wake_sts_r),
      .o_int_wake    (w_int_wake_r)
    );

    // Pad monitor u_mon (SM-09, SM-17) with the settings that u_pad uses.
    m_gpio_mon #(
      .PARA_PIN_NUM     (PARA_PIN_NUM),
      .PARA_ALT_NUM     (PARA_ALT_NUM),
      .PARA_ALT_BOOT_LO (PARA_ALT_BOOT_LO),
      .PARA_ALT_BOOT_HI (PARA_ALT_BOOT_HI),
      .PARA_ALT_CHK_EN  (LPARA_BUS2_EN),
      .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
    ) u_mon (
      .i_clk_apb     (i_clk_apb),
      .i_rst_n_apb   (w_rst_n_core_r),
      .i_sfty_pin    (w_sfty_pin),
      .i_gpio_out    (w_gpio_out),
      .i_gpio_oe     (w_gpio_oe),
      .i_alt_sel_nxt (w_alt_sel_nxt),
      .i_alt_idle    (w_alt_idle),
      .i_safe_en     (w_safe_en),
      .i_safe_oe     (w_safe_oe),
      .i_safe_val    (w_safe_val),
      .i_alt0_out    (i_alt0_out),
      .i_alt0_oe     (i_alt0_oe),
      .i_alt1_out    (i_alt1_out),
      .i_alt1_oe     (i_alt1_oe),
      .i_safe_req    (i_safe_req),
      .i_safe_hold   (w_safe_hold),
      .i_force_n     (w_force_n),
      .i_safe_en_r   (w_safe_en_r),
      .i_safe_oe_r   (w_safe_oe_r),
      .i_safe_val_r  (w_safe_val_r),
      .i_safe_hold_r (w_safe_hold_r),
      .i_pad_in      (i_pad_in),
      .i_pad_out     (o_pad_out),
      .i_pad_oe      (o_pad_oe),
      .i_alt0_in     (o_alt0_in),
      .i_alt1_in     (o_alt1_in),
      .i_inj_pad     (w_sfty_inj[6]),
      .i_inj_alt     (w_sfty_inj[7]),
      .o_pad_err     (w_err_mon_pad),
      .o_alt_err     (w_err_mon_alt)
    );

    // Alarm block u_alarm (SM-10): the errors in the bit order of gpio_sfty_sts; the bits 1, 3 and
    // 5 belong to CLK-AON.
    assign w_err_apb = {w_par_err_evt, w_cfg_err_evt, w_ochk_alm, w_dup_err, w_err_mon_alt,
                        w_err_mon_pad, 1'b0, w_err_sync_apb, 1'b0, w_err_rst_apb, 1'b0,
                        w_err_dcls_apb};
    m_gpio_alarm #(
      .PARA_PIN_NUM     (PARA_PIN_NUM),
      .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
    ) u_alarm (
      .i_clk_apb        (i_clk_apb),
      .i_rst_n_apb      (w_rst_n_apb_r),
      .i_clk_aon        (i_clk_aon),
      .i_rst_n_aon      (w_rst_n_aon_r),
      .i_rst_n_hs       (w_rst_n_hs_c),
      .i_err_apb        (w_err_apb),
      .i_err_aon        ({w_err_sync_wk, w_err_sync_lvl, w_err_rst_aon, w_err_dcls_aon}),
      .i_run_aon        (w_run_aon_a),
      .i_dead_apb       (w_dead_apb),
      .i_dead_aon       (w_dead_aon),
      .i_clr            (w_sfty_clr),
      .i_inj            (w_sfty_inj),
      .o_inj_aon        (w_inj_aon),
      .i_sfty_pin       (w_sfty_pin),
      .o_sfty_pin_aon   (w_sfty_pin_aon),
      .o_alarm_sts      (w_alarm_sts),
      .o_run_aon_s      (w_run_aon),
      .o_busy           (w_busy),
      .o_force_p        (w_force_p),
      .o_force_n        (w_force_n),
      .o_force_s        (w_force_s),
      .o_safety_alarm_p (o_safety_alarm_p),
      .o_safety_alarm_n (o_safety_alarm_n)
    );
  end
  else begin : gen_no_sfty
    // No safety level: no alarm, no copy, and the second safe path is not used.
    assign w_rst_n_core_r   = w_rst_n_apb;
    assign w_alarm_sts      = '0;
    assign w_run_apb        = 1'b0;
    assign w_run_aon        = 1'b0;
    assign w_busy           = 1'b0;
    assign w_sfty_pin_aon   = '0;
    assign w_inj_aon        = '0;
    assign w_force_p        = 1'b0;
    assign w_force_n        = 1'b1;
    assign w_force_s        = 1'b0;
    assign w_safe_en_r      = '0;
    assign w_safe_oe_r      = '0;
    assign w_safe_val_r     = '0;
    assign w_safe_latch_r   = 1'b0;
    assign w_safe_rel_we_r  = 1'b0;
    assign o_safety_alarm_p = 1'b0;
    assign o_safety_alarm_n = 1'b1;
  end

endmodule
