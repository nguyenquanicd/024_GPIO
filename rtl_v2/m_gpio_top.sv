/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-23
 * Description  : GPIO 2.0 top (spec TOP section 14.2): reset synchronizers, version and
 *                hardware-configuration tie cells, the APB5 interface parity function block,
 *                the safe release event, the generated CSR block u_csr and the modules u_aon,
 *                u_ctrl, u_cap and u_pad.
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
  // Parameter Description: flops per synchronizer (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_RST_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2,
  localparam logic [31:0] LPARA_PIN_MASK = (PARA_PIN_NUM >= 32'd32) ? 32'hFFFF_FFFF
                                         : ((32'd1 << PARA_PIN_NUM) - 32'd1),
  localparam logic [31:0] LPARA_VERSION = 32'h0002_0000,
  localparam logic [31:0] LPARA_CAP_DPTH = (PARA_CAP_DEPTH <= 32'd2) ? 32'd1
                                         : (PARA_CAP_DEPTH <= 32'd4) ? 32'd2
                                         : (PARA_CAP_DEPTH <= 32'd8) ? 32'd3 : 32'd4,
  localparam logic [31:0] LPARA_HWCFG = {4'h0,
                                         (PARA_SYNC_STAGES == 32'd3),
                                         PARA_CFG_CHK_EN[0],
                                         PARA_APB_PAR_EN[0],
                                         PARA_OCHK_EN[0],
                                         PARA_SAFE_EN[0],
                                         PARA_ALT_NUM[1:0],
                                         PARA_LOCK_EN[0],
                                         PARA_PDMA_NUM[1:0],
                                         PARA_DOUT_EN[0],
                                         LPARA_CAP_DPTH[2:0],
                                         (PARA_CAP_W == 32'd16),
                                         PARA_CAP_EN[0],
                                         PARA_PM_NUM[1:0],
                                         PARA_EVT_EN[0],
                                         PARA_WAKE_EN[0],
                                         PARA_DBNC_EN[0],
                                         PARA_CNT_EN[0],
                                         PARA_PIN_NUM[5:0]},
  localparam logic [31:0] LPARA_HW_IRQ = PARA_IRQ_PINS & LPARA_PIN_MASK,
  localparam logic [31:0] LPARA_HW_DBNC = (PARA_DBNC_EN == 32'd1)
                                        ? (PARA_DBNC_PINS & LPARA_PIN_MASK) : 32'h0,
  localparam logic [31:0] LPARA_HW_CNT = (PARA_CNT_EN == 32'd1)
                                       ? (PARA_CNT_PINS & LPARA_PIN_MASK) : 32'h0,
  localparam logic [31:0] LPARA_ADR_SAFE_REL = 32'h0000_0154,
  localparam logic [31:0] LPARA_SRC_W = 3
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
  input  wire                     i_safe_req
);

  // Internal signal declarations: resets, APB to the CSR and parity
  logic                          w_rst_n_apb;
  logic                          w_rst_n_aon;
  logic                          w_rst_n_lvl;
  logic                          w_csr_psel;
  logic                          w_csr_pready;
  logic                          w_csr_pslverr;
  logic [31:0]                   w_csr_prdata;
  logic                          w_par_err_evt;
  logic [31:0]                   w_tie_ver;
  logic [31:0]                   w_tie_hw;
  logic [31:0]                   w_tie_irq;
  logic [31:0]                   w_tie_dbnc;
  logic [31:0]                   w_tie_cnt;
  logic                          reg_rel_evt;
  logic                          w_safe_rel_we;

  // Internal signal declarations: module interconnect
  logic [PARA_PIN_NUM-1:0]       w_lvl_aon;
  logic                          w_vld_aon;
  logic [PARA_PIN_NUM-1:0]       w_wake_sts;
  logic                          w_clr_ack_tgl;
  logic                          w_clr_rdy;
  logic                          w_rst_n_hs;
  logic                          w_rst_n_hs_src;
  logic                          w_clr_req_tgl;
  logic [PARA_PIN_NUM-1:0]       w_clr_mask;
  logic [PARA_PIN_NUM-1:0]       w_in_apb;
  logic                          w_cap_ovf;
  logic                          w_cap_err;
  logic [PARA_PIN_NUM-1:0]       w_gpio_out;
  logic [PARA_PIN_NUM-1:0]       w_gpio_oe;
  logic [2*PARA_PIN_NUM-1:0]     w_alt_sel_nxt;
  logic [PARA_PIN_NUM-1:0]       w_safe_en;
  logic [PARA_PIN_NUM-1:0]       w_safe_oe;
  logic [PARA_PIN_NUM-1:0]       w_safe_val;
  logic [PARA_PIN_NUM-1:0]       w_pad_sync;
  logic [7:0]                    w_cfg_upd;
  logic                          w_safe_evt;
  logic                          w_safe_req_s;
  logic                          w_safe_hold;
  logic                          w_ochk_evt;
  logic                          w_cfg_err_evt;
  logic [PARA_PIN_NUM-1:0]       w_ochk_set;
  logic [31:0]                   w_ochk_set32;

  // Internal signal declarations: CSR ports (generated from the port list of u_csr)
  logic w_reg_rd_en;
  logic [15:0] w_reg_rd_addr;
  logic w_reg_wr_en;
  logic [15:0] w_reg_wr_addr;
  logic w_gpio_hwcfg_sync3;
  logic w_gpio_hwcfg_cchk_en;
  logic w_gpio_hwcfg_par_en;
  logic w_gpio_hwcfg_ochk_en;
  logic w_gpio_hwcfg_safe_en;
  logic [1:0] w_gpio_hwcfg_alt_num;
  logic w_gpio_hwcfg_lock_en;
  logic [1:0] w_gpio_hwcfg_pdma_num;
  logic w_gpio_hwcfg_dout_en;
  logic [2:0] w_gpio_hwcfg_cap_dpth;
  logic w_gpio_hwcfg_cap_w16;
  logic w_gpio_hwcfg_cap_en;
  logic [1:0] w_gpio_hwcfg_pm_num;
  logic w_gpio_hwcfg_evt_en;
  logic w_gpio_hwcfg_wake_en;
  logic w_gpio_hwcfg_dbnc_en;
  logic w_gpio_hwcfg_cnt_en;
  logic [5:0] w_gpio_hwcfg_pin_num;
  logic [31:0] w_gpio_hwcfg_irq_pin;
  logic [31:0] w_gpio_hwcfg_dbnc_pin;
  logic [31:0] w_gpio_oe_oe;
  logic [31:0] w_hw_wdata_gpio_oe_oe;
  logic w_hw_we_gpio_oe_oe;
  logic [31:0] w_gpio_out_out;
  logic [31:0] w_hw_wdata_gpio_out_out;
  logic w_hw_we_gpio_out_out;
  logic [31:0] w_gpio_out_set_set;
  logic w_hw_clr_gpio_out_set_set;
  logic [31:0] w_gpio_out_clr_clr;
  logic w_hw_clr_gpio_out_clr_clr;
  logic [31:0] w_gpio_out_tgl_tgl;
  logic w_hw_clr_gpio_out_tgl_tgl;
  logic [31:0] w_gpio_od_od;
  logic [31:0] w_hw_wdata_gpio_od_od;
  logic w_hw_we_gpio_od_od;
  logic [31:0] w_gpio_in_in;
  logic [31:0] w_gpio_sync_en_sync;
  logic [31:0] w_gpio_hwcfg_cnt_pin;
  logic w_gpio_irq_raw_p31;
  logic w_hw_wdata_gpio_irq_raw_p31;
  logic w_hw_we_gpio_irq_raw_p31;
  logic w_gpio_irq_raw_p30;
  logic w_hw_wdata_gpio_irq_raw_p30;
  logic w_hw_we_gpio_irq_raw_p30;
  logic w_gpio_irq_raw_p29;
  logic w_hw_wdata_gpio_irq_raw_p29;
  logic w_hw_we_gpio_irq_raw_p29;
  logic w_gpio_irq_raw_p28;
  logic w_hw_wdata_gpio_irq_raw_p28;
  logic w_hw_we_gpio_irq_raw_p28;
  logic w_gpio_irq_raw_p27;
  logic w_hw_wdata_gpio_irq_raw_p27;
  logic w_hw_we_gpio_irq_raw_p27;
  logic w_gpio_irq_raw_p26;
  logic w_hw_wdata_gpio_irq_raw_p26;
  logic w_hw_we_gpio_irq_raw_p26;
  logic w_gpio_irq_raw_p25;
  logic w_hw_wdata_gpio_irq_raw_p25;
  logic w_hw_we_gpio_irq_raw_p25;
  logic w_gpio_irq_raw_p24;
  logic w_hw_wdata_gpio_irq_raw_p24;
  logic w_hw_we_gpio_irq_raw_p24;
  logic w_gpio_irq_raw_p23;
  logic w_hw_wdata_gpio_irq_raw_p23;
  logic w_hw_we_gpio_irq_raw_p23;
  logic w_gpio_irq_raw_p22;
  logic w_hw_wdata_gpio_irq_raw_p22;
  logic w_hw_we_gpio_irq_raw_p22;
  logic w_gpio_irq_raw_p21;
  logic w_hw_wdata_gpio_irq_raw_p21;
  logic w_hw_we_gpio_irq_raw_p21;
  logic w_gpio_irq_raw_p20;
  logic w_hw_wdata_gpio_irq_raw_p20;
  logic w_hw_we_gpio_irq_raw_p20;
  logic w_gpio_irq_raw_p19;
  logic w_hw_wdata_gpio_irq_raw_p19;
  logic w_hw_we_gpio_irq_raw_p19;
  logic w_gpio_irq_raw_p18;
  logic w_hw_wdata_gpio_irq_raw_p18;
  logic w_hw_we_gpio_irq_raw_p18;
  logic w_gpio_irq_raw_p17;
  logic w_hw_wdata_gpio_irq_raw_p17;
  logic w_hw_we_gpio_irq_raw_p17;
  logic w_gpio_irq_raw_p16;
  logic w_hw_wdata_gpio_irq_raw_p16;
  logic w_hw_we_gpio_irq_raw_p16;
  logic w_gpio_irq_raw_p15;
  logic w_hw_wdata_gpio_irq_raw_p15;
  logic w_hw_we_gpio_irq_raw_p15;
  logic w_gpio_irq_raw_p14;
  logic w_hw_wdata_gpio_irq_raw_p14;
  logic w_hw_we_gpio_irq_raw_p14;
  logic w_gpio_irq_raw_p13;
  logic w_hw_wdata_gpio_irq_raw_p13;
  logic w_hw_we_gpio_irq_raw_p13;
  logic w_gpio_irq_raw_p12;
  logic w_hw_wdata_gpio_irq_raw_p12;
  logic w_hw_we_gpio_irq_raw_p12;
  logic w_gpio_irq_raw_p11;
  logic w_hw_wdata_gpio_irq_raw_p11;
  logic w_hw_we_gpio_irq_raw_p11;
  logic w_gpio_irq_raw_p10;
  logic w_hw_wdata_gpio_irq_raw_p10;
  logic w_hw_we_gpio_irq_raw_p10;
  logic w_gpio_irq_raw_p9;
  logic w_hw_wdata_gpio_irq_raw_p9;
  logic w_hw_we_gpio_irq_raw_p9;
  logic w_gpio_irq_raw_p8;
  logic w_hw_wdata_gpio_irq_raw_p8;
  logic w_hw_we_gpio_irq_raw_p8;
  logic w_gpio_irq_raw_p7;
  logic w_hw_wdata_gpio_irq_raw_p7;
  logic w_hw_we_gpio_irq_raw_p7;
  logic w_gpio_irq_raw_p6;
  logic w_hw_wdata_gpio_irq_raw_p6;
  logic w_hw_we_gpio_irq_raw_p6;
  logic w_gpio_irq_raw_p5;
  logic w_hw_wdata_gpio_irq_raw_p5;
  logic w_hw_we_gpio_irq_raw_p5;
  logic w_gpio_irq_raw_p4;
  logic w_hw_wdata_gpio_irq_raw_p4;
  logic w_hw_we_gpio_irq_raw_p4;
  logic w_gpio_irq_raw_p3;
  logic w_hw_wdata_gpio_irq_raw_p3;
  logic w_hw_we_gpio_irq_raw_p3;
  logic w_gpio_irq_raw_p2;
  logic w_hw_wdata_gpio_irq_raw_p2;
  logic w_hw_we_gpio_irq_raw_p2;
  logic w_gpio_irq_raw_p1;
  logic w_hw_wdata_gpio_irq_raw_p1;
  logic w_hw_we_gpio_irq_raw_p1;
  logic w_gpio_irq_raw_p0;
  logic w_hw_wdata_gpio_irq_raw_p0;
  logic w_hw_we_gpio_irq_raw_p0;
  logic w_gpio_irq_en_p31;
  logic w_gpio_irq_en_p30;
  logic w_gpio_irq_en_p29;
  logic w_gpio_irq_en_p28;
  logic w_gpio_irq_en_p27;
  logic w_gpio_irq_en_p26;
  logic w_gpio_irq_en_p25;
  logic w_gpio_irq_en_p24;
  logic w_gpio_irq_en_p23;
  logic w_gpio_irq_en_p22;
  logic w_gpio_irq_en_p21;
  logic w_gpio_irq_en_p20;
  logic w_gpio_irq_en_p19;
  logic w_gpio_irq_en_p18;
  logic w_gpio_irq_en_p17;
  logic w_gpio_irq_en_p16;
  logic w_gpio_irq_en_p15;
  logic w_gpio_irq_en_p14;
  logic w_gpio_irq_en_p13;
  logic w_gpio_irq_en_p12;
  logic w_gpio_irq_en_p11;
  logic w_gpio_irq_en_p10;
  logic w_gpio_irq_en_p9;
  logic w_gpio_irq_en_p8;
  logic w_gpio_irq_en_p7;
  logic w_gpio_irq_en_p6;
  logic w_gpio_irq_en_p5;
  logic w_gpio_irq_en_p4;
  logic w_gpio_irq_en_p3;
  logic w_gpio_irq_en_p2;
  logic w_gpio_irq_en_p1;
  logic w_gpio_irq_en_p0;
  logic w_gpio_irq_inj_p31;
  logic w_gpio_irq_inj_p30;
  logic w_gpio_irq_inj_p29;
  logic w_gpio_irq_inj_p28;
  logic w_gpio_irq_inj_p27;
  logic w_gpio_irq_inj_p26;
  logic w_gpio_irq_inj_p25;
  logic w_gpio_irq_inj_p24;
  logic w_gpio_irq_inj_p23;
  logic w_gpio_irq_inj_p22;
  logic w_gpio_irq_inj_p21;
  logic w_gpio_irq_inj_p20;
  logic w_gpio_irq_inj_p19;
  logic w_gpio_irq_inj_p18;
  logic w_gpio_irq_inj_p17;
  logic w_gpio_irq_inj_p16;
  logic w_gpio_irq_inj_p15;
  logic w_gpio_irq_inj_p14;
  logic w_gpio_irq_inj_p13;
  logic w_gpio_irq_inj_p12;
  logic w_gpio_irq_inj_p11;
  logic w_gpio_irq_inj_p10;
  logic w_gpio_irq_inj_p9;
  logic w_gpio_irq_inj_p8;
  logic w_gpio_irq_inj_p7;
  logic w_gpio_irq_inj_p6;
  logic w_gpio_irq_inj_p5;
  logic w_gpio_irq_inj_p4;
  logic w_gpio_irq_inj_p3;
  logic w_gpio_irq_inj_p2;
  logic w_gpio_irq_inj_p1;
  logic w_gpio_irq_inj_p0;
  logic w_gpio_irq_sts_p31;
  logic w_gpio_irq_sts_p30;
  logic w_gpio_irq_sts_p29;
  logic w_gpio_irq_sts_p28;
  logic w_gpio_irq_sts_p27;
  logic w_gpio_irq_sts_p26;
  logic w_gpio_irq_sts_p25;
  logic w_gpio_irq_sts_p24;
  logic w_gpio_irq_sts_p23;
  logic w_gpio_irq_sts_p22;
  logic w_gpio_irq_sts_p21;
  logic w_gpio_irq_sts_p20;
  logic w_gpio_irq_sts_p19;
  logic w_gpio_irq_sts_p18;
  logic w_gpio_irq_sts_p17;
  logic w_gpio_irq_sts_p16;
  logic w_gpio_irq_sts_p15;
  logic w_gpio_irq_sts_p14;
  logic w_gpio_irq_sts_p13;
  logic w_gpio_irq_sts_p12;
  logic w_gpio_irq_sts_p11;
  logic w_gpio_irq_sts_p10;
  logic w_gpio_irq_sts_p9;
  logic w_gpio_irq_sts_p8;
  logic w_gpio_irq_sts_p7;
  logic w_gpio_irq_sts_p6;
  logic w_gpio_irq_sts_p5;
  logic w_gpio_irq_sts_p4;
  logic w_gpio_irq_sts_p3;
  logic w_gpio_irq_sts_p2;
  logic w_gpio_irq_sts_p1;
  logic w_gpio_irq_sts_p0;
  logic [31:0] w_gpio_det_en_det;
  logic [31:0] w_gpio_int_lvl_lvl;
  logic [31:0] w_gpio_int_pol_pol;
  logic [31:0] w_gpio_int_both_both;
  logic w_gpio_sraw_cfg_err;
  logic w_hw_wdata_gpio_sraw_cfg_err;
  logic w_hw_we_gpio_sraw_cfg_err;
  logic w_gpio_sraw_par_err;
  logic w_hw_wdata_gpio_sraw_par_err;
  logic w_hw_we_gpio_sraw_par_err;
  logic w_gpio_sraw_ochk;
  logic w_hw_wdata_gpio_sraw_ochk;
  logic w_hw_we_gpio_sraw_ochk;
  logic w_gpio_sraw_safe;
  logic w_hw_wdata_gpio_sraw_safe;
  logic w_hw_we_gpio_sraw_safe;
  logic w_gpio_sraw_dout_mis;
  logic w_hw_wdata_gpio_sraw_dout_mis;
  logic w_hw_we_gpio_sraw_dout_mis;
  logic w_gpio_sraw_pd1_miss;
  logic w_hw_wdata_gpio_sraw_pd1_miss;
  logic w_hw_we_gpio_sraw_pd1_miss;
  logic w_gpio_sraw_pd0_miss;
  logic w_hw_wdata_gpio_sraw_pd0_miss;
  logic w_hw_we_gpio_sraw_pd0_miss;
  logic w_gpio_sraw_lck_viol;
  logic w_hw_wdata_gpio_sraw_lck_viol;
  logic w_hw_we_gpio_sraw_lck_viol;
  logic w_gpio_sraw_pm1;
  logic w_hw_wdata_gpio_sraw_pm1;
  logic w_hw_we_gpio_sraw_pm1;
  logic w_gpio_sraw_pm0;
  logic w_hw_wdata_gpio_sraw_pm0;
  logic w_hw_we_gpio_sraw_pm0;
  logic w_gpio_sraw_cap_err;
  logic w_hw_wdata_gpio_sraw_cap_err;
  logic w_hw_we_gpio_sraw_cap_err;
  logic w_gpio_sraw_cap_ovf;
  logic w_hw_wdata_gpio_sraw_cap_ovf;
  logic w_hw_we_gpio_sraw_cap_ovf;
  logic w_gpio_sen_cfg_err;
  logic w_gpio_sen_par_err;
  logic w_gpio_sen_ochk;
  logic w_gpio_sen_safe;
  logic w_gpio_sen_dout_mis;
  logic w_gpio_sen_pd1_miss;
  logic w_gpio_sen_pd0_miss;
  logic w_gpio_sen_lck_viol;
  logic w_gpio_sen_pm1;
  logic w_gpio_sen_pm0;
  logic w_gpio_sen_cap_err;
  logic w_gpio_sen_cap_ovf;
  logic w_gpio_sinj_cfg_err;
  logic w_gpio_sinj_par_err;
  logic w_gpio_sinj_ochk;
  logic w_gpio_sinj_safe;
  logic w_gpio_sinj_dout_mis;
  logic w_gpio_sinj_pd1_miss;
  logic w_gpio_sinj_pd0_miss;
  logic w_gpio_sinj_lck_viol;
  logic w_gpio_sinj_pm1;
  logic w_gpio_sinj_pm0;
  logic w_gpio_sinj_cap_err;
  logic w_gpio_sinj_cap_ovf;
  logic w_gpio_ssts_cfg_err;
  logic w_gpio_ssts_par_err;
  logic w_gpio_ssts_ochk;
  logic w_gpio_ssts_safe;
  logic w_gpio_ssts_dout_mis;
  logic w_gpio_ssts_pd1_miss;
  logic w_gpio_ssts_pd0_miss;
  logic w_gpio_ssts_lck_viol;
  logic w_gpio_ssts_pm1;
  logic w_gpio_ssts_pm0;
  logic w_gpio_ssts_cap_err;
  logic w_gpio_ssts_cap_ovf;
  logic [31:0] w_gpio_cnt_en_en;
  logic [31:0] w_gpio_cnt_fall_fall;
  logic [31:0] w_gpio_cnt_both_both;
  logic [31:0] w_gpio_dbnc_en_en;
  logic [3:0] w_gpio_dbnc_cfg_len;
  logic [19:0] w_gpio_dbnc_cfg_presc;
  logic [31:0] w_gpio_wake_en_en;
  logic [31:0] w_gpio_wake_fall_fall;
  logic [31:0] w_gpio_wake_both_both;
  logic [31:0] w_gpio_wake_sts_pin;
  logic [31:0] w_gpio_wake_clr_clr;
  logic w_hw_clr_gpio_wake_clr_clr;
  logic [31:0] w_gpio_evt_en_en;
  logic [31:0] w_gpio_pm_mask_0_mask;
  logic [31:0] w_gpio_pm_mask_1_mask;
  logic [31:0] w_gpio_pm_val_0_val;
  logic [31:0] w_gpio_pm_val_1_val;
  logic w_gpio_pm_ctrl_0_any;
  logic w_gpio_pm_ctrl_0_en;
  logic w_gpio_pm_ctrl_1_any;
  logic w_gpio_pm_ctrl_1_en;
  logic w_gpio_pm_sts_m1;
  logic w_gpio_pm_sts_m0;
  logic [31:0] w_gpio_lock_key_key;
  logic w_hw_clr_gpio_lock_key_key;
  logic [31:0] w_gpio_lock_set_pin;
  logic w_hw_clr_gpio_lock_set_pin;
  logic [31:0] w_gpio_lock_sts_pin;
  logic [1:0] w_gpio_cap_ctrl_dly;
  logic w_gpio_cap_ctrl_rise;
  logic w_gpio_cap_ctrl_en;
  logic [4:0] w_gpio_cap_sts_level;
  logic w_gpio_cap_sts_full;
  logic w_gpio_cap_sts_empty;
  logic w_gpio_cap_sts_req;
  logic [15:0] w_gpio_cap_data_data;
  logic w_gpio_cap_pop_pop;
  logic w_hw_clr_gpio_cap_pop_pop;
  logic w_gpio_dout_ctrl_trig;
  logic w_gpio_dout_ctrl_en;
  logic [31:0] w_gpio_dout_mask_mask;
  logic [31:0] w_gpio_dout_data_data;
  logic w_hw_clr_gpio_dout_data_data;
  logic [4:0] w_gpio_pdma_ctrl_0_pin;
  logic w_gpio_pdma_ctrl_0_fall;
  logic w_gpio_pdma_ctrl_0_en;
  logic [4:0] w_gpio_pdma_ctrl_1_pin;
  logic w_gpio_pdma_ctrl_1_fall;
  logic w_gpio_pdma_ctrl_1_en;
  logic [1:0] w_gpio_alt_sel0_p15;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p15;
  logic w_hw_we_gpio_alt_sel0_p15;
  logic [1:0] w_gpio_alt_sel0_p14;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p14;
  logic w_hw_we_gpio_alt_sel0_p14;
  logic [1:0] w_gpio_alt_sel0_p13;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p13;
  logic w_hw_we_gpio_alt_sel0_p13;
  logic [1:0] w_gpio_alt_sel0_p12;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p12;
  logic w_hw_we_gpio_alt_sel0_p12;
  logic [1:0] w_gpio_alt_sel0_p11;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p11;
  logic w_hw_we_gpio_alt_sel0_p11;
  logic [1:0] w_gpio_alt_sel0_p10;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p10;
  logic w_hw_we_gpio_alt_sel0_p10;
  logic [1:0] w_gpio_alt_sel0_p9;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p9;
  logic w_hw_we_gpio_alt_sel0_p9;
  logic [1:0] w_gpio_alt_sel0_p8;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p8;
  logic w_hw_we_gpio_alt_sel0_p8;
  logic [1:0] w_gpio_alt_sel0_p7;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p7;
  logic w_hw_we_gpio_alt_sel0_p7;
  logic [1:0] w_gpio_alt_sel0_p6;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p6;
  logic w_hw_we_gpio_alt_sel0_p6;
  logic [1:0] w_gpio_alt_sel0_p5;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p5;
  logic w_hw_we_gpio_alt_sel0_p5;
  logic [1:0] w_gpio_alt_sel0_p4;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p4;
  logic w_hw_we_gpio_alt_sel0_p4;
  logic [1:0] w_gpio_alt_sel0_p3;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p3;
  logic w_hw_we_gpio_alt_sel0_p3;
  logic [1:0] w_gpio_alt_sel0_p2;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p2;
  logic w_hw_we_gpio_alt_sel0_p2;
  logic [1:0] w_gpio_alt_sel0_p1;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p1;
  logic w_hw_we_gpio_alt_sel0_p1;
  logic [1:0] w_gpio_alt_sel0_p0;
  logic [1:0] w_hw_wdata_gpio_alt_sel0_p0;
  logic w_hw_we_gpio_alt_sel0_p0;
  logic [1:0] w_gpio_alt_sel1_p31;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p31;
  logic w_hw_we_gpio_alt_sel1_p31;
  logic [1:0] w_gpio_alt_sel1_p30;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p30;
  logic w_hw_we_gpio_alt_sel1_p30;
  logic [1:0] w_gpio_alt_sel1_p29;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p29;
  logic w_hw_we_gpio_alt_sel1_p29;
  logic [1:0] w_gpio_alt_sel1_p28;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p28;
  logic w_hw_we_gpio_alt_sel1_p28;
  logic [1:0] w_gpio_alt_sel1_p27;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p27;
  logic w_hw_we_gpio_alt_sel1_p27;
  logic [1:0] w_gpio_alt_sel1_p26;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p26;
  logic w_hw_we_gpio_alt_sel1_p26;
  logic [1:0] w_gpio_alt_sel1_p25;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p25;
  logic w_hw_we_gpio_alt_sel1_p25;
  logic [1:0] w_gpio_alt_sel1_p24;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p24;
  logic w_hw_we_gpio_alt_sel1_p24;
  logic [1:0] w_gpio_alt_sel1_p23;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p23;
  logic w_hw_we_gpio_alt_sel1_p23;
  logic [1:0] w_gpio_alt_sel1_p22;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p22;
  logic w_hw_we_gpio_alt_sel1_p22;
  logic [1:0] w_gpio_alt_sel1_p21;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p21;
  logic w_hw_we_gpio_alt_sel1_p21;
  logic [1:0] w_gpio_alt_sel1_p20;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p20;
  logic w_hw_we_gpio_alt_sel1_p20;
  logic [1:0] w_gpio_alt_sel1_p19;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p19;
  logic w_hw_we_gpio_alt_sel1_p19;
  logic [1:0] w_gpio_alt_sel1_p18;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p18;
  logic w_hw_we_gpio_alt_sel1_p18;
  logic [1:0] w_gpio_alt_sel1_p17;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p17;
  logic w_hw_we_gpio_alt_sel1_p17;
  logic [1:0] w_gpio_alt_sel1_p16;
  logic [1:0] w_hw_wdata_gpio_alt_sel1_p16;
  logic w_hw_we_gpio_alt_sel1_p16;
  logic [31:0] w_gpio_alt_idle_idle;
  logic [31:0] w_gpio_safe_en_en;
  logic [31:0] w_hw_wdata_gpio_safe_en_en;
  logic w_hw_we_gpio_safe_en_en;
  logic [31:0] w_gpio_safe_oe_oe;
  logic [31:0] w_hw_wdata_gpio_safe_oe_oe;
  logic w_hw_we_gpio_safe_oe_oe;
  logic [31:0] w_gpio_safe_val_val;
  logic [31:0] w_hw_wdata_gpio_safe_val_val;
  logic w_hw_we_gpio_safe_val_val;
  logic w_gpio_safe_ctrl_latch;
  logic w_gpio_safe_sts_hold;
  logic w_gpio_safe_sts_req;
  logic w_gpio_safe_rel_rel;
  logic w_hw_clr_gpio_safe_rel_rel;
  logic [31:0] w_gpio_ochk_en_en;
  logic [3:0] w_gpio_ochk_cfg_len;
  logic [7:0] w_gpio_ochk_cfg_presc;
  logic w_gpio_ochk_sts_p31;
  logic w_hw_wdata_gpio_ochk_sts_p31;
  logic w_hw_we_gpio_ochk_sts_p31;
  logic w_gpio_ochk_sts_p30;
  logic w_hw_wdata_gpio_ochk_sts_p30;
  logic w_hw_we_gpio_ochk_sts_p30;
  logic w_gpio_ochk_sts_p29;
  logic w_hw_wdata_gpio_ochk_sts_p29;
  logic w_hw_we_gpio_ochk_sts_p29;
  logic w_gpio_ochk_sts_p28;
  logic w_hw_wdata_gpio_ochk_sts_p28;
  logic w_hw_we_gpio_ochk_sts_p28;
  logic w_gpio_ochk_sts_p27;
  logic w_hw_wdata_gpio_ochk_sts_p27;
  logic w_hw_we_gpio_ochk_sts_p27;
  logic w_gpio_ochk_sts_p26;
  logic w_hw_wdata_gpio_ochk_sts_p26;
  logic w_hw_we_gpio_ochk_sts_p26;
  logic w_gpio_ochk_sts_p25;
  logic w_hw_wdata_gpio_ochk_sts_p25;
  logic w_hw_we_gpio_ochk_sts_p25;
  logic w_gpio_ochk_sts_p24;
  logic w_hw_wdata_gpio_ochk_sts_p24;
  logic w_hw_we_gpio_ochk_sts_p24;
  logic w_gpio_ochk_sts_p23;
  logic w_hw_wdata_gpio_ochk_sts_p23;
  logic w_hw_we_gpio_ochk_sts_p23;
  logic w_gpio_ochk_sts_p22;
  logic w_hw_wdata_gpio_ochk_sts_p22;
  logic w_hw_we_gpio_ochk_sts_p22;
  logic w_gpio_ochk_sts_p21;
  logic w_hw_wdata_gpio_ochk_sts_p21;
  logic w_hw_we_gpio_ochk_sts_p21;
  logic w_gpio_ochk_sts_p20;
  logic w_hw_wdata_gpio_ochk_sts_p20;
  logic w_hw_we_gpio_ochk_sts_p20;
  logic w_gpio_ochk_sts_p19;
  logic w_hw_wdata_gpio_ochk_sts_p19;
  logic w_hw_we_gpio_ochk_sts_p19;
  logic w_gpio_ochk_sts_p18;
  logic w_hw_wdata_gpio_ochk_sts_p18;
  logic w_hw_we_gpio_ochk_sts_p18;
  logic w_gpio_ochk_sts_p17;
  logic w_hw_wdata_gpio_ochk_sts_p17;
  logic w_hw_we_gpio_ochk_sts_p17;
  logic w_gpio_ochk_sts_p16;
  logic w_hw_wdata_gpio_ochk_sts_p16;
  logic w_hw_we_gpio_ochk_sts_p16;
  logic w_gpio_ochk_sts_p15;
  logic w_hw_wdata_gpio_ochk_sts_p15;
  logic w_hw_we_gpio_ochk_sts_p15;
  logic w_gpio_ochk_sts_p14;
  logic w_hw_wdata_gpio_ochk_sts_p14;
  logic w_hw_we_gpio_ochk_sts_p14;
  logic w_gpio_ochk_sts_p13;
  logic w_hw_wdata_gpio_ochk_sts_p13;
  logic w_hw_we_gpio_ochk_sts_p13;
  logic w_gpio_ochk_sts_p12;
  logic w_hw_wdata_gpio_ochk_sts_p12;
  logic w_hw_we_gpio_ochk_sts_p12;
  logic w_gpio_ochk_sts_p11;
  logic w_hw_wdata_gpio_ochk_sts_p11;
  logic w_hw_we_gpio_ochk_sts_p11;
  logic w_gpio_ochk_sts_p10;
  logic w_hw_wdata_gpio_ochk_sts_p10;
  logic w_hw_we_gpio_ochk_sts_p10;
  logic w_gpio_ochk_sts_p9;
  logic w_hw_wdata_gpio_ochk_sts_p9;
  logic w_hw_we_gpio_ochk_sts_p9;
  logic w_gpio_ochk_sts_p8;
  logic w_hw_wdata_gpio_ochk_sts_p8;
  logic w_hw_we_gpio_ochk_sts_p8;
  logic w_gpio_ochk_sts_p7;
  logic w_hw_wdata_gpio_ochk_sts_p7;
  logic w_hw_we_gpio_ochk_sts_p7;
  logic w_gpio_ochk_sts_p6;
  logic w_hw_wdata_gpio_ochk_sts_p6;
  logic w_hw_we_gpio_ochk_sts_p6;
  logic w_gpio_ochk_sts_p5;
  logic w_hw_wdata_gpio_ochk_sts_p5;
  logic w_hw_we_gpio_ochk_sts_p5;
  logic w_gpio_ochk_sts_p4;
  logic w_hw_wdata_gpio_ochk_sts_p4;
  logic w_hw_we_gpio_ochk_sts_p4;
  logic w_gpio_ochk_sts_p3;
  logic w_hw_wdata_gpio_ochk_sts_p3;
  logic w_hw_we_gpio_ochk_sts_p3;
  logic w_gpio_ochk_sts_p2;
  logic w_hw_wdata_gpio_ochk_sts_p2;
  logic w_hw_we_gpio_ochk_sts_p2;
  logic w_gpio_ochk_sts_p1;
  logic w_hw_wdata_gpio_ochk_sts_p1;
  logic w_hw_we_gpio_ochk_sts_p1;
  logic w_gpio_ochk_sts_p0;
  logic w_hw_wdata_gpio_ochk_sts_p0;
  logic w_hw_we_gpio_ochk_sts_p0;
  logic w_gpio_par_ctrl_inj;
  logic [2:0] w_gpio_par_sts_src;
  logic [15:0] w_gpio_par_sts_addr;
  logic w_gpio_cchk_ctrl_inj;
  logic w_gpio_cchk_ctrl_en;
  logic [PARA_PIN_NUM-1:0][31:0] w_gpio_ecnt_cnt;
  logic [PARA_PIN_NUM-1:0][31:0] w_hw_wdata_gpio_ecnt_cnt;
  logic [PARA_PIN_NUM-1:0] w_hw_we_gpio_ecnt_cnt;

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

  // Level path reset of u_aon (DEC-031): the delayed AON reset, so that w_vld_aon falls first.
  m_gpio_rst_lvl #(
    .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
  ) u_rst_lvl (
    .i_clk_aon       (i_clk_aon),
    .i_rst_n_aon     (w_rst_n_aon),
    .i_rst_n_pin     (i_rst_n_aon),
    .i_dft_scan_mode (i_dft_scan_mode),
    .o_rst_n_lvl     (w_rst_n_lvl)
  );

  // Reset of the clear ready flag of u_aon (DEC-029): a reset of either domain asserts it,
  // CLK-AON releases it.
  assign w_rst_n_hs_src = i_rst_n_apb & i_rst_n_aon;
  m_vlsit_rst_sync_scan #(
    .PARA_RST_SYNC_TYPE (LPARA_RST_SYNC_TYPE)
  ) u_rst_sync_hs (
    .i_clk_dst   (i_clk_aon),
    .i_rst_n_src (w_rst_n_hs_src),
    .i_scan_mode (i_dft_scan_mode),
    .o_rst_n_dst (w_rst_n_hs)
  );

  // Version and hardware configuration: library tie cells driven by local parameters (R-067).
  m_vlsit_tie #(
    .PARA_TIE_WIDTH (32'd32),
    .PARA_TIE_VALUE (LPARA_VERSION)
  ) u_dont_touch_tie_ver (
    .o_tie (w_tie_ver)
  );

  m_vlsit_tie #(
    .PARA_TIE_WIDTH (32'd32),
    .PARA_TIE_VALUE (LPARA_HWCFG)
  ) u_dont_touch_tie_hw (
    .o_tie (w_tie_hw)
  );

  m_vlsit_tie #(
    .PARA_TIE_WIDTH (32'd32),
    .PARA_TIE_VALUE (LPARA_HW_IRQ)
  ) u_dont_touch_tie_irq (
    .o_tie (w_tie_irq)
  );

  m_vlsit_tie #(
    .PARA_TIE_WIDTH (32'd32),
    .PARA_TIE_VALUE (LPARA_HW_DBNC)
  ) u_dont_touch_tie_dbnc (
    .o_tie (w_tie_dbnc)
  );

  m_vlsit_tie #(
    .PARA_TIE_WIDTH (32'd32),
    .PARA_TIE_VALUE (LPARA_HW_CNT)
  ) u_dont_touch_tie_cnt (
    .o_tie (w_tie_cnt)
  );

  // Read-only identification fields of u_csr from the tie cells (the version fields connect
  // the tie output directly on the u_csr instance).
  assign w_gpio_hwcfg_pin_num     = w_tie_hw[5:0];
  assign w_gpio_hwcfg_cnt_en      = w_tie_hw[6];
  assign w_gpio_hwcfg_dbnc_en     = w_tie_hw[7];
  assign w_gpio_hwcfg_wake_en     = w_tie_hw[8];
  assign w_gpio_hwcfg_evt_en      = w_tie_hw[9];
  assign w_gpio_hwcfg_pm_num      = w_tie_hw[11:10];
  assign w_gpio_hwcfg_cap_en      = w_tie_hw[12];
  assign w_gpio_hwcfg_cap_w16     = w_tie_hw[13];
  assign w_gpio_hwcfg_cap_dpth    = w_tie_hw[16:14];
  assign w_gpio_hwcfg_dout_en     = w_tie_hw[17];
  assign w_gpio_hwcfg_pdma_num    = w_tie_hw[19:18];
  assign w_gpio_hwcfg_lock_en     = w_tie_hw[20];
  assign w_gpio_hwcfg_alt_num     = w_tie_hw[22:21];
  assign w_gpio_hwcfg_safe_en     = w_tie_hw[23];
  assign w_gpio_hwcfg_ochk_en     = w_tie_hw[24];
  assign w_gpio_hwcfg_par_en      = w_tie_hw[25];
  assign w_gpio_hwcfg_cchk_en     = w_tie_hw[26];
  assign w_gpio_hwcfg_sync3       = w_tie_hw[27];
  assign w_gpio_hwcfg_irq_pin     = w_tie_irq;
  assign w_gpio_hwcfg_dbnc_pin    = w_tie_dbnc;
  assign w_gpio_hwcfg_cnt_pin     = w_tie_cnt;

  // APB parity: odd-parity check of every check group; a setup-phase error blocks the CSR
  // select for the whole transfer and answers in the first access cycle with PREADY = 1,
  // PSLVERR = 1 and PRDATA = 0; it loads gpio_par_sts; a select or enable error outside the
  // setup phase sets gpio_sraw.par_err only. The response check bits carry the odd parity of
  // the response, with bit 0 of PRDATACHK inverted on reads while gpio_par_ctrl.inj = 1
  // (REQ-IF-006, REQ-IF-007).
  if (PARA_APB_PAR_EN == 32'd1) begin : gen_par
    logic                   w_setup;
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

    // Check of each group: even parity over the signals and their check bit is an error.
    assign w_setup     = i_apb_psel & ~i_apb_penable;
    assign w_err_addr  = ~(^{i_apb_paddr[7:0], i_apb_paddrchk[0]})
                       | ~(^{i_apb_paddr[15:8], i_apb_paddrchk[1]});
    assign w_err_ctrl  = ~(^{i_apb_pprot, i_apb_pwrite, i_apb_pctrlchk});
    assign w_err_sel   = ~(^{i_apb_psel, i_apb_pselchk});
    assign w_err_en    = ~(^{i_apb_penable, i_apb_penablechk});
    assign w_err_wdata = ~(^{i_apb_pwdata[7:0], i_apb_pwdatachk[0]})
                       | ~(^{i_apb_pwdata[15:8], i_apb_pwdatachk[1]})
                       | ~(^{i_apb_pwdata[23:16], i_apb_pwdatachk[2]})
                       | ~(^{i_apb_pwdata[31:24], i_apb_pwdatachk[3]});
    assign w_err_strb  = ~(^{i_apb_pstrb, i_apb_pstrbchk});

    // Failing groups (bit 0 address/control/select, bit 1 write data/strobe, bit 2 enable),
    // the setup-phase error and the parity error event.
    assign w_src         = {w_err_en,
                            i_apb_pwrite & (w_err_wdata | w_err_strb),
                            w_err_addr | w_err_ctrl | w_err_sel};
    assign w_setup_err   = w_setup & (|w_src);
    assign w_par_err_evt = w_setup_err | (~w_setup & (w_err_sel | w_err_en));

    // Block flag: set by a setup-phase error, cleared by the error response.
    always_ff @(posedge i_clk_apb, negedge w_rst_n_apb) begin : p_ff_par_blk
      if (!w_rst_n_apb)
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
    always_ff @(posedge i_clk_apb, negedge w_rst_n_apb) begin : p_ff_par_sts
      if (!w_rst_n_apb) begin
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
    assign w_csr_psel     = i_apb_psel & ~w_setup_err & ~reg_blk;
    assign o_apb_pready   = w_blk_rsp | w_csr_pready;
    assign o_apb_pslverr  = w_blk_rsp | (w_csr_pslverr & ~reg_blk);
    assign o_apb_prdata   = reg_blk ? 32'h0 : w_csr_prdata;
    assign w_gpio_par_sts_addr = reg_par_addr;
    assign w_gpio_par_sts_src  = reg_par_src;

    // Response parity, with the read injection on bit 0 of PRDATACHK.
    assign w_rd_rsp         = o_apb_pready & i_apb_psel & i_apb_penable & ~i_apb_pwrite;
    assign o_apb_preadychk  = ~o_apb_pready;
    assign o_apb_pslverrchk = ~o_apb_pslverr;
    assign o_apb_prdatachk  = {~(^o_apb_prdata[31:24]),
                               ~(^o_apb_prdata[23:16]),
                               ~(^o_apb_prdata[15:8]),
                               ~(^o_apb_prdata[7:0]) ^ (w_gpio_par_ctrl_inj & w_rd_rsp)};
  end
  else begin : gen_no_par
    // APB parity removed: the CSR answers every access and the check outputs are 0.
    assign w_csr_psel          = i_apb_psel;
    assign o_apb_pready        = w_csr_pready;
    assign o_apb_pslverr       = w_csr_pslverr;
    assign o_apb_prdata        = w_csr_prdata;
    assign w_par_err_evt       = 1'b0;
    assign w_gpio_par_sts_addr = '0;
    assign w_gpio_par_sts_src  = '0;
    assign o_apb_preadychk     = 1'b0;
    assign o_apb_pslverrchk    = 1'b0;
    assign o_apb_prdatachk     = '0;
  end

  // Safe release event: the write event of gpio_safe_rel delayed one cycle, when the
  // write-only field holds the written value (ASM-003).
  always_ff @(posedge i_clk_apb, negedge w_rst_n_apb) begin : p_ff_rel_evt
    if (!w_rst_n_apb)
      reg_rel_evt <= 1'b0;
    else
      reg_rel_evt <= w_reg_wr_en & (w_reg_wr_addr == LPARA_ADR_SAFE_REL[15:0]);
  end

  // Safe release write and the unused hardware clears of the write-only fields of the top.
  assign w_safe_rel_we                = reg_rel_evt & w_gpio_safe_rel_rel;
  assign w_hw_clr_gpio_safe_rel_rel   = 1'b0;
  assign w_hw_clr_gpio_cap_pop_pop    = 1'b0;

  // Status fields of u_pad and the loopback report vector.
  assign w_gpio_safe_sts_req  = w_safe_req_s;
  assign w_gpio_safe_sts_hold = w_safe_hold;
  assign w_ochk_set32         = 32'(w_ochk_set);

  // Loopback mismatch reports of u_pad as hardware sets of gpio_ochk_sts (one bit per pin).
  assign w_hw_we_gpio_ochk_sts_p0    = w_ochk_set32[0];
  assign w_hw_wdata_gpio_ochk_sts_p0 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p1    = w_ochk_set32[1];
  assign w_hw_wdata_gpio_ochk_sts_p1 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p2    = w_ochk_set32[2];
  assign w_hw_wdata_gpio_ochk_sts_p2 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p3    = w_ochk_set32[3];
  assign w_hw_wdata_gpio_ochk_sts_p3 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p4    = w_ochk_set32[4];
  assign w_hw_wdata_gpio_ochk_sts_p4 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p5    = w_ochk_set32[5];
  assign w_hw_wdata_gpio_ochk_sts_p5 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p6    = w_ochk_set32[6];
  assign w_hw_wdata_gpio_ochk_sts_p6 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p7    = w_ochk_set32[7];
  assign w_hw_wdata_gpio_ochk_sts_p7 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p8    = w_ochk_set32[8];
  assign w_hw_wdata_gpio_ochk_sts_p8 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p9    = w_ochk_set32[9];
  assign w_hw_wdata_gpio_ochk_sts_p9 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p10    = w_ochk_set32[10];
  assign w_hw_wdata_gpio_ochk_sts_p10 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p11    = w_ochk_set32[11];
  assign w_hw_wdata_gpio_ochk_sts_p11 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p12    = w_ochk_set32[12];
  assign w_hw_wdata_gpio_ochk_sts_p12 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p13    = w_ochk_set32[13];
  assign w_hw_wdata_gpio_ochk_sts_p13 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p14    = w_ochk_set32[14];
  assign w_hw_wdata_gpio_ochk_sts_p14 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p15    = w_ochk_set32[15];
  assign w_hw_wdata_gpio_ochk_sts_p15 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p16    = w_ochk_set32[16];
  assign w_hw_wdata_gpio_ochk_sts_p16 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p17    = w_ochk_set32[17];
  assign w_hw_wdata_gpio_ochk_sts_p17 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p18    = w_ochk_set32[18];
  assign w_hw_wdata_gpio_ochk_sts_p18 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p19    = w_ochk_set32[19];
  assign w_hw_wdata_gpio_ochk_sts_p19 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p20    = w_ochk_set32[20];
  assign w_hw_wdata_gpio_ochk_sts_p20 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p21    = w_ochk_set32[21];
  assign w_hw_wdata_gpio_ochk_sts_p21 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p22    = w_ochk_set32[22];
  assign w_hw_wdata_gpio_ochk_sts_p22 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p23    = w_ochk_set32[23];
  assign w_hw_wdata_gpio_ochk_sts_p23 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p24    = w_ochk_set32[24];
  assign w_hw_wdata_gpio_ochk_sts_p24 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p25    = w_ochk_set32[25];
  assign w_hw_wdata_gpio_ochk_sts_p25 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p26    = w_ochk_set32[26];
  assign w_hw_wdata_gpio_ochk_sts_p26 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p27    = w_ochk_set32[27];
  assign w_hw_wdata_gpio_ochk_sts_p27 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p28    = w_ochk_set32[28];
  assign w_hw_wdata_gpio_ochk_sts_p28 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p29    = w_ochk_set32[29];
  assign w_hw_wdata_gpio_ochk_sts_p29 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p30    = w_ochk_set32[30];
  assign w_hw_wdata_gpio_ochk_sts_p30 = 1'b1;
  assign w_hw_we_gpio_ochk_sts_p31    = w_ochk_set32[31];
  assign w_hw_wdata_gpio_ochk_sts_p31 = 1'b1;

  // Register block u_csr, generated from the workbook (never edited by hand).
  m_vlsit_csr_gpio #(
    .PARA_ASYNCHRONOUS    (32'd0),
    .PARA_GPIO_ECNT_COUNT (PARA_PIN_NUM)
  ) u_csr (
    .i_clk_apb                     (i_clk_apb),
    .i_rst_n_apb                   (w_rst_n_apb),
    .i_clk_reg                     (i_clk_apb),
    .i_rst_n_reg                   (w_rst_n_apb),
    .i_apb_psel                    (w_csr_psel),
    .i_apb_penable                 (i_apb_penable),
    .i_apb_pwrite                  (i_apb_pwrite),
    .i_apb_paddr                   (i_apb_paddr),
    .i_apb_pwdata                  (i_apb_pwdata),
    .i_apb_pstrb                   (i_apb_pstrb),
    .i_apb_pprot                   (i_apb_pprot),
    .o_apb_pready                  (w_csr_pready),
    .o_apb_pslverr                 (w_csr_pslverr),
    .o_apb_prdata                  (w_csr_prdata),
    .i_protect_en                  (i_ctrl_protect_en),
    .i_slverr_en                   (i_ctrl_slverr_en),
    .o_reg_rd_en                   (w_reg_rd_en),
    .o_reg_rd_addr                 (w_reg_rd_addr),
    .o_reg_wr_en                   (w_reg_wr_en),
    .o_reg_wr_addr                 (w_reg_wr_addr),
    .i_gpio_version_ver_major      (w_tie_ver[31:16]),
    .i_gpio_version_ver_minor      (w_tie_ver[15:0]),
    .i_gpio_hwcfg_sync3            (w_gpio_hwcfg_sync3),
    .i_gpio_hwcfg_cchk_en          (w_gpio_hwcfg_cchk_en),
    .i_gpio_hwcfg_par_en           (w_gpio_hwcfg_par_en),
    .i_gpio_hwcfg_ochk_en          (w_gpio_hwcfg_ochk_en),
    .i_gpio_hwcfg_safe_en          (w_gpio_hwcfg_safe_en),
    .i_gpio_hwcfg_alt_num          (w_gpio_hwcfg_alt_num),
    .i_gpio_hwcfg_lock_en          (w_gpio_hwcfg_lock_en),
    .i_gpio_hwcfg_pdma_num         (w_gpio_hwcfg_pdma_num),
    .i_gpio_hwcfg_dout_en          (w_gpio_hwcfg_dout_en),
    .i_gpio_hwcfg_cap_dpth         (w_gpio_hwcfg_cap_dpth),
    .i_gpio_hwcfg_cap_w16          (w_gpio_hwcfg_cap_w16),
    .i_gpio_hwcfg_cap_en           (w_gpio_hwcfg_cap_en),
    .i_gpio_hwcfg_pm_num           (w_gpio_hwcfg_pm_num),
    .i_gpio_hwcfg_evt_en           (w_gpio_hwcfg_evt_en),
    .i_gpio_hwcfg_wake_en          (w_gpio_hwcfg_wake_en),
    .i_gpio_hwcfg_dbnc_en          (w_gpio_hwcfg_dbnc_en),
    .i_gpio_hwcfg_cnt_en           (w_gpio_hwcfg_cnt_en),
    .i_gpio_hwcfg_pin_num          (w_gpio_hwcfg_pin_num),
    .i_gpio_hwcfg_irq_pin          (w_gpio_hwcfg_irq_pin),
    .i_gpio_hwcfg_dbnc_pin         (w_gpio_hwcfg_dbnc_pin),
    .o_gpio_oe_oe                  (w_gpio_oe_oe),
    .i_hw_wdata_gpio_oe_oe         (w_hw_wdata_gpio_oe_oe),
    .i_hw_we_gpio_oe_oe            (w_hw_we_gpio_oe_oe),
    .o_gpio_out_out                (w_gpio_out_out),
    .i_hw_wdata_gpio_out_out       (w_hw_wdata_gpio_out_out),
    .i_hw_we_gpio_out_out          (w_hw_we_gpio_out_out),
    .o_gpio_out_set_set            (w_gpio_out_set_set),
    .i_hw_clr_gpio_out_set_set     (w_hw_clr_gpio_out_set_set),
    .o_gpio_out_clr_clr            (w_gpio_out_clr_clr),
    .i_hw_clr_gpio_out_clr_clr     (w_hw_clr_gpio_out_clr_clr),
    .o_gpio_out_tgl_tgl            (w_gpio_out_tgl_tgl),
    .i_hw_clr_gpio_out_tgl_tgl     (w_hw_clr_gpio_out_tgl_tgl),
    .o_gpio_od_od                  (w_gpio_od_od),
    .i_hw_wdata_gpio_od_od         (w_hw_wdata_gpio_od_od),
    .i_hw_we_gpio_od_od            (w_hw_we_gpio_od_od),
    .i_gpio_in_in                  (w_gpio_in_in),
    .o_gpio_sync_en_sync           (w_gpio_sync_en_sync),
    .i_gpio_hwcfg_cnt_pin          (w_gpio_hwcfg_cnt_pin),
    .o_gpio_irq_raw_p31            (w_gpio_irq_raw_p31),
    .i_hw_wdata_gpio_irq_raw_p31   (w_hw_wdata_gpio_irq_raw_p31),
    .i_hw_we_gpio_irq_raw_p31      (w_hw_we_gpio_irq_raw_p31),
    .o_gpio_irq_raw_p30            (w_gpio_irq_raw_p30),
    .i_hw_wdata_gpio_irq_raw_p30   (w_hw_wdata_gpio_irq_raw_p30),
    .i_hw_we_gpio_irq_raw_p30      (w_hw_we_gpio_irq_raw_p30),
    .o_gpio_irq_raw_p29            (w_gpio_irq_raw_p29),
    .i_hw_wdata_gpio_irq_raw_p29   (w_hw_wdata_gpio_irq_raw_p29),
    .i_hw_we_gpio_irq_raw_p29      (w_hw_we_gpio_irq_raw_p29),
    .o_gpio_irq_raw_p28            (w_gpio_irq_raw_p28),
    .i_hw_wdata_gpio_irq_raw_p28   (w_hw_wdata_gpio_irq_raw_p28),
    .i_hw_we_gpio_irq_raw_p28      (w_hw_we_gpio_irq_raw_p28),
    .o_gpio_irq_raw_p27            (w_gpio_irq_raw_p27),
    .i_hw_wdata_gpio_irq_raw_p27   (w_hw_wdata_gpio_irq_raw_p27),
    .i_hw_we_gpio_irq_raw_p27      (w_hw_we_gpio_irq_raw_p27),
    .o_gpio_irq_raw_p26            (w_gpio_irq_raw_p26),
    .i_hw_wdata_gpio_irq_raw_p26   (w_hw_wdata_gpio_irq_raw_p26),
    .i_hw_we_gpio_irq_raw_p26      (w_hw_we_gpio_irq_raw_p26),
    .o_gpio_irq_raw_p25            (w_gpio_irq_raw_p25),
    .i_hw_wdata_gpio_irq_raw_p25   (w_hw_wdata_gpio_irq_raw_p25),
    .i_hw_we_gpio_irq_raw_p25      (w_hw_we_gpio_irq_raw_p25),
    .o_gpio_irq_raw_p24            (w_gpio_irq_raw_p24),
    .i_hw_wdata_gpio_irq_raw_p24   (w_hw_wdata_gpio_irq_raw_p24),
    .i_hw_we_gpio_irq_raw_p24      (w_hw_we_gpio_irq_raw_p24),
    .o_gpio_irq_raw_p23            (w_gpio_irq_raw_p23),
    .i_hw_wdata_gpio_irq_raw_p23   (w_hw_wdata_gpio_irq_raw_p23),
    .i_hw_we_gpio_irq_raw_p23      (w_hw_we_gpio_irq_raw_p23),
    .o_gpio_irq_raw_p22            (w_gpio_irq_raw_p22),
    .i_hw_wdata_gpio_irq_raw_p22   (w_hw_wdata_gpio_irq_raw_p22),
    .i_hw_we_gpio_irq_raw_p22      (w_hw_we_gpio_irq_raw_p22),
    .o_gpio_irq_raw_p21            (w_gpio_irq_raw_p21),
    .i_hw_wdata_gpio_irq_raw_p21   (w_hw_wdata_gpio_irq_raw_p21),
    .i_hw_we_gpio_irq_raw_p21      (w_hw_we_gpio_irq_raw_p21),
    .o_gpio_irq_raw_p20            (w_gpio_irq_raw_p20),
    .i_hw_wdata_gpio_irq_raw_p20   (w_hw_wdata_gpio_irq_raw_p20),
    .i_hw_we_gpio_irq_raw_p20      (w_hw_we_gpio_irq_raw_p20),
    .o_gpio_irq_raw_p19            (w_gpio_irq_raw_p19),
    .i_hw_wdata_gpio_irq_raw_p19   (w_hw_wdata_gpio_irq_raw_p19),
    .i_hw_we_gpio_irq_raw_p19      (w_hw_we_gpio_irq_raw_p19),
    .o_gpio_irq_raw_p18            (w_gpio_irq_raw_p18),
    .i_hw_wdata_gpio_irq_raw_p18   (w_hw_wdata_gpio_irq_raw_p18),
    .i_hw_we_gpio_irq_raw_p18      (w_hw_we_gpio_irq_raw_p18),
    .o_gpio_irq_raw_p17            (w_gpio_irq_raw_p17),
    .i_hw_wdata_gpio_irq_raw_p17   (w_hw_wdata_gpio_irq_raw_p17),
    .i_hw_we_gpio_irq_raw_p17      (w_hw_we_gpio_irq_raw_p17),
    .o_gpio_irq_raw_p16            (w_gpio_irq_raw_p16),
    .i_hw_wdata_gpio_irq_raw_p16   (w_hw_wdata_gpio_irq_raw_p16),
    .i_hw_we_gpio_irq_raw_p16      (w_hw_we_gpio_irq_raw_p16),
    .o_gpio_irq_raw_p15            (w_gpio_irq_raw_p15),
    .i_hw_wdata_gpio_irq_raw_p15   (w_hw_wdata_gpio_irq_raw_p15),
    .i_hw_we_gpio_irq_raw_p15      (w_hw_we_gpio_irq_raw_p15),
    .o_gpio_irq_raw_p14            (w_gpio_irq_raw_p14),
    .i_hw_wdata_gpio_irq_raw_p14   (w_hw_wdata_gpio_irq_raw_p14),
    .i_hw_we_gpio_irq_raw_p14      (w_hw_we_gpio_irq_raw_p14),
    .o_gpio_irq_raw_p13            (w_gpio_irq_raw_p13),
    .i_hw_wdata_gpio_irq_raw_p13   (w_hw_wdata_gpio_irq_raw_p13),
    .i_hw_we_gpio_irq_raw_p13      (w_hw_we_gpio_irq_raw_p13),
    .o_gpio_irq_raw_p12            (w_gpio_irq_raw_p12),
    .i_hw_wdata_gpio_irq_raw_p12   (w_hw_wdata_gpio_irq_raw_p12),
    .i_hw_we_gpio_irq_raw_p12      (w_hw_we_gpio_irq_raw_p12),
    .o_gpio_irq_raw_p11            (w_gpio_irq_raw_p11),
    .i_hw_wdata_gpio_irq_raw_p11   (w_hw_wdata_gpio_irq_raw_p11),
    .i_hw_we_gpio_irq_raw_p11      (w_hw_we_gpio_irq_raw_p11),
    .o_gpio_irq_raw_p10            (w_gpio_irq_raw_p10),
    .i_hw_wdata_gpio_irq_raw_p10   (w_hw_wdata_gpio_irq_raw_p10),
    .i_hw_we_gpio_irq_raw_p10      (w_hw_we_gpio_irq_raw_p10),
    .o_gpio_irq_raw_p9             (w_gpio_irq_raw_p9),
    .i_hw_wdata_gpio_irq_raw_p9    (w_hw_wdata_gpio_irq_raw_p9),
    .i_hw_we_gpio_irq_raw_p9       (w_hw_we_gpio_irq_raw_p9),
    .o_gpio_irq_raw_p8             (w_gpio_irq_raw_p8),
    .i_hw_wdata_gpio_irq_raw_p8    (w_hw_wdata_gpio_irq_raw_p8),
    .i_hw_we_gpio_irq_raw_p8       (w_hw_we_gpio_irq_raw_p8),
    .o_gpio_irq_raw_p7             (w_gpio_irq_raw_p7),
    .i_hw_wdata_gpio_irq_raw_p7    (w_hw_wdata_gpio_irq_raw_p7),
    .i_hw_we_gpio_irq_raw_p7       (w_hw_we_gpio_irq_raw_p7),
    .o_gpio_irq_raw_p6             (w_gpio_irq_raw_p6),
    .i_hw_wdata_gpio_irq_raw_p6    (w_hw_wdata_gpio_irq_raw_p6),
    .i_hw_we_gpio_irq_raw_p6       (w_hw_we_gpio_irq_raw_p6),
    .o_gpio_irq_raw_p5             (w_gpio_irq_raw_p5),
    .i_hw_wdata_gpio_irq_raw_p5    (w_hw_wdata_gpio_irq_raw_p5),
    .i_hw_we_gpio_irq_raw_p5       (w_hw_we_gpio_irq_raw_p5),
    .o_gpio_irq_raw_p4             (w_gpio_irq_raw_p4),
    .i_hw_wdata_gpio_irq_raw_p4    (w_hw_wdata_gpio_irq_raw_p4),
    .i_hw_we_gpio_irq_raw_p4       (w_hw_we_gpio_irq_raw_p4),
    .o_gpio_irq_raw_p3             (w_gpio_irq_raw_p3),
    .i_hw_wdata_gpio_irq_raw_p3    (w_hw_wdata_gpio_irq_raw_p3),
    .i_hw_we_gpio_irq_raw_p3       (w_hw_we_gpio_irq_raw_p3),
    .o_gpio_irq_raw_p2             (w_gpio_irq_raw_p2),
    .i_hw_wdata_gpio_irq_raw_p2    (w_hw_wdata_gpio_irq_raw_p2),
    .i_hw_we_gpio_irq_raw_p2       (w_hw_we_gpio_irq_raw_p2),
    .o_gpio_irq_raw_p1             (w_gpio_irq_raw_p1),
    .i_hw_wdata_gpio_irq_raw_p1    (w_hw_wdata_gpio_irq_raw_p1),
    .i_hw_we_gpio_irq_raw_p1       (w_hw_we_gpio_irq_raw_p1),
    .o_gpio_irq_raw_p0             (w_gpio_irq_raw_p0),
    .i_hw_wdata_gpio_irq_raw_p0    (w_hw_wdata_gpio_irq_raw_p0),
    .i_hw_we_gpio_irq_raw_p0       (w_hw_we_gpio_irq_raw_p0),
    .o_gpio_irq_en_p31             (w_gpio_irq_en_p31),
    .o_gpio_irq_en_p30             (w_gpio_irq_en_p30),
    .o_gpio_irq_en_p29             (w_gpio_irq_en_p29),
    .o_gpio_irq_en_p28             (w_gpio_irq_en_p28),
    .o_gpio_irq_en_p27             (w_gpio_irq_en_p27),
    .o_gpio_irq_en_p26             (w_gpio_irq_en_p26),
    .o_gpio_irq_en_p25             (w_gpio_irq_en_p25),
    .o_gpio_irq_en_p24             (w_gpio_irq_en_p24),
    .o_gpio_irq_en_p23             (w_gpio_irq_en_p23),
    .o_gpio_irq_en_p22             (w_gpio_irq_en_p22),
    .o_gpio_irq_en_p21             (w_gpio_irq_en_p21),
    .o_gpio_irq_en_p20             (w_gpio_irq_en_p20),
    .o_gpio_irq_en_p19             (w_gpio_irq_en_p19),
    .o_gpio_irq_en_p18             (w_gpio_irq_en_p18),
    .o_gpio_irq_en_p17             (w_gpio_irq_en_p17),
    .o_gpio_irq_en_p16             (w_gpio_irq_en_p16),
    .o_gpio_irq_en_p15             (w_gpio_irq_en_p15),
    .o_gpio_irq_en_p14             (w_gpio_irq_en_p14),
    .o_gpio_irq_en_p13             (w_gpio_irq_en_p13),
    .o_gpio_irq_en_p12             (w_gpio_irq_en_p12),
    .o_gpio_irq_en_p11             (w_gpio_irq_en_p11),
    .o_gpio_irq_en_p10             (w_gpio_irq_en_p10),
    .o_gpio_irq_en_p9              (w_gpio_irq_en_p9),
    .o_gpio_irq_en_p8              (w_gpio_irq_en_p8),
    .o_gpio_irq_en_p7              (w_gpio_irq_en_p7),
    .o_gpio_irq_en_p6              (w_gpio_irq_en_p6),
    .o_gpio_irq_en_p5              (w_gpio_irq_en_p5),
    .o_gpio_irq_en_p4              (w_gpio_irq_en_p4),
    .o_gpio_irq_en_p3              (w_gpio_irq_en_p3),
    .o_gpio_irq_en_p2              (w_gpio_irq_en_p2),
    .o_gpio_irq_en_p1              (w_gpio_irq_en_p1),
    .o_gpio_irq_en_p0              (w_gpio_irq_en_p0),
    .o_gpio_irq_inj_p31            (w_gpio_irq_inj_p31),
    .o_gpio_irq_inj_p30            (w_gpio_irq_inj_p30),
    .o_gpio_irq_inj_p29            (w_gpio_irq_inj_p29),
    .o_gpio_irq_inj_p28            (w_gpio_irq_inj_p28),
    .o_gpio_irq_inj_p27            (w_gpio_irq_inj_p27),
    .o_gpio_irq_inj_p26            (w_gpio_irq_inj_p26),
    .o_gpio_irq_inj_p25            (w_gpio_irq_inj_p25),
    .o_gpio_irq_inj_p24            (w_gpio_irq_inj_p24),
    .o_gpio_irq_inj_p23            (w_gpio_irq_inj_p23),
    .o_gpio_irq_inj_p22            (w_gpio_irq_inj_p22),
    .o_gpio_irq_inj_p21            (w_gpio_irq_inj_p21),
    .o_gpio_irq_inj_p20            (w_gpio_irq_inj_p20),
    .o_gpio_irq_inj_p19            (w_gpio_irq_inj_p19),
    .o_gpio_irq_inj_p18            (w_gpio_irq_inj_p18),
    .o_gpio_irq_inj_p17            (w_gpio_irq_inj_p17),
    .o_gpio_irq_inj_p16            (w_gpio_irq_inj_p16),
    .o_gpio_irq_inj_p15            (w_gpio_irq_inj_p15),
    .o_gpio_irq_inj_p14            (w_gpio_irq_inj_p14),
    .o_gpio_irq_inj_p13            (w_gpio_irq_inj_p13),
    .o_gpio_irq_inj_p12            (w_gpio_irq_inj_p12),
    .o_gpio_irq_inj_p11            (w_gpio_irq_inj_p11),
    .o_gpio_irq_inj_p10            (w_gpio_irq_inj_p10),
    .o_gpio_irq_inj_p9             (w_gpio_irq_inj_p9),
    .o_gpio_irq_inj_p8             (w_gpio_irq_inj_p8),
    .o_gpio_irq_inj_p7             (w_gpio_irq_inj_p7),
    .o_gpio_irq_inj_p6             (w_gpio_irq_inj_p6),
    .o_gpio_irq_inj_p5             (w_gpio_irq_inj_p5),
    .o_gpio_irq_inj_p4             (w_gpio_irq_inj_p4),
    .o_gpio_irq_inj_p3             (w_gpio_irq_inj_p3),
    .o_gpio_irq_inj_p2             (w_gpio_irq_inj_p2),
    .o_gpio_irq_inj_p1             (w_gpio_irq_inj_p1),
    .o_gpio_irq_inj_p0             (w_gpio_irq_inj_p0),
    .i_gpio_irq_sts_p31            (w_gpio_irq_sts_p31),
    .i_gpio_irq_sts_p30            (w_gpio_irq_sts_p30),
    .i_gpio_irq_sts_p29            (w_gpio_irq_sts_p29),
    .i_gpio_irq_sts_p28            (w_gpio_irq_sts_p28),
    .i_gpio_irq_sts_p27            (w_gpio_irq_sts_p27),
    .i_gpio_irq_sts_p26            (w_gpio_irq_sts_p26),
    .i_gpio_irq_sts_p25            (w_gpio_irq_sts_p25),
    .i_gpio_irq_sts_p24            (w_gpio_irq_sts_p24),
    .i_gpio_irq_sts_p23            (w_gpio_irq_sts_p23),
    .i_gpio_irq_sts_p22            (w_gpio_irq_sts_p22),
    .i_gpio_irq_sts_p21            (w_gpio_irq_sts_p21),
    .i_gpio_irq_sts_p20            (w_gpio_irq_sts_p20),
    .i_gpio_irq_sts_p19            (w_gpio_irq_sts_p19),
    .i_gpio_irq_sts_p18            (w_gpio_irq_sts_p18),
    .i_gpio_irq_sts_p17            (w_gpio_irq_sts_p17),
    .i_gpio_irq_sts_p16            (w_gpio_irq_sts_p16),
    .i_gpio_irq_sts_p15            (w_gpio_irq_sts_p15),
    .i_gpio_irq_sts_p14            (w_gpio_irq_sts_p14),
    .i_gpio_irq_sts_p13            (w_gpio_irq_sts_p13),
    .i_gpio_irq_sts_p12            (w_gpio_irq_sts_p12),
    .i_gpio_irq_sts_p11            (w_gpio_irq_sts_p11),
    .i_gpio_irq_sts_p10            (w_gpio_irq_sts_p10),
    .i_gpio_irq_sts_p9             (w_gpio_irq_sts_p9),
    .i_gpio_irq_sts_p8             (w_gpio_irq_sts_p8),
    .i_gpio_irq_sts_p7             (w_gpio_irq_sts_p7),
    .i_gpio_irq_sts_p6             (w_gpio_irq_sts_p6),
    .i_gpio_irq_sts_p5             (w_gpio_irq_sts_p5),
    .i_gpio_irq_sts_p4             (w_gpio_irq_sts_p4),
    .i_gpio_irq_sts_p3             (w_gpio_irq_sts_p3),
    .i_gpio_irq_sts_p2             (w_gpio_irq_sts_p2),
    .i_gpio_irq_sts_p1             (w_gpio_irq_sts_p1),
    .i_gpio_irq_sts_p0             (w_gpio_irq_sts_p0),
    .o_gpio_det_en_det             (w_gpio_det_en_det),
    .o_gpio_int_lvl_lvl            (w_gpio_int_lvl_lvl),
    .o_gpio_int_pol_pol            (w_gpio_int_pol_pol),
    .o_gpio_int_both_both          (w_gpio_int_both_both),
    .o_gpio_sraw_cfg_err           (w_gpio_sraw_cfg_err),
    .i_hw_wdata_gpio_sraw_cfg_err  (w_hw_wdata_gpio_sraw_cfg_err),
    .i_hw_we_gpio_sraw_cfg_err     (w_hw_we_gpio_sraw_cfg_err),
    .o_gpio_sraw_par_err           (w_gpio_sraw_par_err),
    .i_hw_wdata_gpio_sraw_par_err  (w_hw_wdata_gpio_sraw_par_err),
    .i_hw_we_gpio_sraw_par_err     (w_hw_we_gpio_sraw_par_err),
    .o_gpio_sraw_ochk              (w_gpio_sraw_ochk),
    .i_hw_wdata_gpio_sraw_ochk     (w_hw_wdata_gpio_sraw_ochk),
    .i_hw_we_gpio_sraw_ochk        (w_hw_we_gpio_sraw_ochk),
    .o_gpio_sraw_safe              (w_gpio_sraw_safe),
    .i_hw_wdata_gpio_sraw_safe     (w_hw_wdata_gpio_sraw_safe),
    .i_hw_we_gpio_sraw_safe        (w_hw_we_gpio_sraw_safe),
    .o_gpio_sraw_dout_mis          (w_gpio_sraw_dout_mis),
    .i_hw_wdata_gpio_sraw_dout_mis (w_hw_wdata_gpio_sraw_dout_mis),
    .i_hw_we_gpio_sraw_dout_mis    (w_hw_we_gpio_sraw_dout_mis),
    .o_gpio_sraw_pd1_miss          (w_gpio_sraw_pd1_miss),
    .i_hw_wdata_gpio_sraw_pd1_miss (w_hw_wdata_gpio_sraw_pd1_miss),
    .i_hw_we_gpio_sraw_pd1_miss    (w_hw_we_gpio_sraw_pd1_miss),
    .o_gpio_sraw_pd0_miss          (w_gpio_sraw_pd0_miss),
    .i_hw_wdata_gpio_sraw_pd0_miss (w_hw_wdata_gpio_sraw_pd0_miss),
    .i_hw_we_gpio_sraw_pd0_miss    (w_hw_we_gpio_sraw_pd0_miss),
    .o_gpio_sraw_lck_viol          (w_gpio_sraw_lck_viol),
    .i_hw_wdata_gpio_sraw_lck_viol (w_hw_wdata_gpio_sraw_lck_viol),
    .i_hw_we_gpio_sraw_lck_viol    (w_hw_we_gpio_sraw_lck_viol),
    .o_gpio_sraw_pm1               (w_gpio_sraw_pm1),
    .i_hw_wdata_gpio_sraw_pm1      (w_hw_wdata_gpio_sraw_pm1),
    .i_hw_we_gpio_sraw_pm1         (w_hw_we_gpio_sraw_pm1),
    .o_gpio_sraw_pm0               (w_gpio_sraw_pm0),
    .i_hw_wdata_gpio_sraw_pm0      (w_hw_wdata_gpio_sraw_pm0),
    .i_hw_we_gpio_sraw_pm0         (w_hw_we_gpio_sraw_pm0),
    .o_gpio_sraw_cap_err           (w_gpio_sraw_cap_err),
    .i_hw_wdata_gpio_sraw_cap_err  (w_hw_wdata_gpio_sraw_cap_err),
    .i_hw_we_gpio_sraw_cap_err     (w_hw_we_gpio_sraw_cap_err),
    .o_gpio_sraw_cap_ovf           (w_gpio_sraw_cap_ovf),
    .i_hw_wdata_gpio_sraw_cap_ovf  (w_hw_wdata_gpio_sraw_cap_ovf),
    .i_hw_we_gpio_sraw_cap_ovf     (w_hw_we_gpio_sraw_cap_ovf),
    .o_gpio_sen_cfg_err            (w_gpio_sen_cfg_err),
    .o_gpio_sen_par_err            (w_gpio_sen_par_err),
    .o_gpio_sen_ochk               (w_gpio_sen_ochk),
    .o_gpio_sen_safe               (w_gpio_sen_safe),
    .o_gpio_sen_dout_mis           (w_gpio_sen_dout_mis),
    .o_gpio_sen_pd1_miss           (w_gpio_sen_pd1_miss),
    .o_gpio_sen_pd0_miss           (w_gpio_sen_pd0_miss),
    .o_gpio_sen_lck_viol           (w_gpio_sen_lck_viol),
    .o_gpio_sen_pm1                (w_gpio_sen_pm1),
    .o_gpio_sen_pm0                (w_gpio_sen_pm0),
    .o_gpio_sen_cap_err            (w_gpio_sen_cap_err),
    .o_gpio_sen_cap_ovf            (w_gpio_sen_cap_ovf),
    .o_gpio_sinj_cfg_err           (w_gpio_sinj_cfg_err),
    .o_gpio_sinj_par_err           (w_gpio_sinj_par_err),
    .o_gpio_sinj_ochk              (w_gpio_sinj_ochk),
    .o_gpio_sinj_safe              (w_gpio_sinj_safe),
    .o_gpio_sinj_dout_mis          (w_gpio_sinj_dout_mis),
    .o_gpio_sinj_pd1_miss          (w_gpio_sinj_pd1_miss),
    .o_gpio_sinj_pd0_miss          (w_gpio_sinj_pd0_miss),
    .o_gpio_sinj_lck_viol          (w_gpio_sinj_lck_viol),
    .o_gpio_sinj_pm1               (w_gpio_sinj_pm1),
    .o_gpio_sinj_pm0               (w_gpio_sinj_pm0),
    .o_gpio_sinj_cap_err           (w_gpio_sinj_cap_err),
    .o_gpio_sinj_cap_ovf           (w_gpio_sinj_cap_ovf),
    .i_gpio_ssts_cfg_err           (w_gpio_ssts_cfg_err),
    .i_gpio_ssts_par_err           (w_gpio_ssts_par_err),
    .i_gpio_ssts_ochk              (w_gpio_ssts_ochk),
    .i_gpio_ssts_safe              (w_gpio_ssts_safe),
    .i_gpio_ssts_dout_mis          (w_gpio_ssts_dout_mis),
    .i_gpio_ssts_pd1_miss          (w_gpio_ssts_pd1_miss),
    .i_gpio_ssts_pd0_miss          (w_gpio_ssts_pd0_miss),
    .i_gpio_ssts_lck_viol          (w_gpio_ssts_lck_viol),
    .i_gpio_ssts_pm1               (w_gpio_ssts_pm1),
    .i_gpio_ssts_pm0               (w_gpio_ssts_pm0),
    .i_gpio_ssts_cap_err           (w_gpio_ssts_cap_err),
    .i_gpio_ssts_cap_ovf           (w_gpio_ssts_cap_ovf),
    .o_gpio_cnt_en_en              (w_gpio_cnt_en_en),
    .o_gpio_cnt_fall_fall          (w_gpio_cnt_fall_fall),
    .o_gpio_cnt_both_both          (w_gpio_cnt_both_both),
    .o_gpio_dbnc_en_en             (w_gpio_dbnc_en_en),
    .o_gpio_dbnc_cfg_len           (w_gpio_dbnc_cfg_len),
    .o_gpio_dbnc_cfg_presc         (w_gpio_dbnc_cfg_presc),
    .o_gpio_wake_en_en             (w_gpio_wake_en_en),
    .o_gpio_wake_fall_fall         (w_gpio_wake_fall_fall),
    .o_gpio_wake_both_both         (w_gpio_wake_both_both),
    .i_gpio_wake_sts_pin           (w_gpio_wake_sts_pin),
    .o_gpio_wake_clr_clr           (w_gpio_wake_clr_clr),
    .i_hw_clr_gpio_wake_clr_clr    (w_hw_clr_gpio_wake_clr_clr),
    .o_gpio_evt_en_en              (w_gpio_evt_en_en),
    .o_gpio_pm_mask_0_mask         (w_gpio_pm_mask_0_mask),
    .o_gpio_pm_mask_1_mask         (w_gpio_pm_mask_1_mask),
    .o_gpio_pm_val_0_val           (w_gpio_pm_val_0_val),
    .o_gpio_pm_val_1_val           (w_gpio_pm_val_1_val),
    .o_gpio_pm_ctrl_0_any          (w_gpio_pm_ctrl_0_any),
    .o_gpio_pm_ctrl_0_en           (w_gpio_pm_ctrl_0_en),
    .o_gpio_pm_ctrl_1_any          (w_gpio_pm_ctrl_1_any),
    .o_gpio_pm_ctrl_1_en           (w_gpio_pm_ctrl_1_en),
    .i_gpio_pm_sts_m1              (w_gpio_pm_sts_m1),
    .i_gpio_pm_sts_m0              (w_gpio_pm_sts_m0),
    .o_gpio_lock_key_key           (w_gpio_lock_key_key),
    .i_hw_clr_gpio_lock_key_key    (w_hw_clr_gpio_lock_key_key),
    .o_gpio_lock_set_pin           (w_gpio_lock_set_pin),
    .i_hw_clr_gpio_lock_set_pin    (w_hw_clr_gpio_lock_set_pin),
    .i_gpio_lock_sts_pin           (w_gpio_lock_sts_pin),
    .o_gpio_cap_ctrl_dly           (w_gpio_cap_ctrl_dly),
    .o_gpio_cap_ctrl_rise          (w_gpio_cap_ctrl_rise),
    .o_gpio_cap_ctrl_en            (w_gpio_cap_ctrl_en),
    .i_gpio_cap_sts_level          (w_gpio_cap_sts_level),
    .i_gpio_cap_sts_full           (w_gpio_cap_sts_full),
    .i_gpio_cap_sts_empty          (w_gpio_cap_sts_empty),
    .i_gpio_cap_sts_req            (w_gpio_cap_sts_req),
    .i_gpio_cap_data_data          (w_gpio_cap_data_data),
    .o_gpio_cap_pop_pop            (w_gpio_cap_pop_pop),
    .i_hw_clr_gpio_cap_pop_pop     (w_hw_clr_gpio_cap_pop_pop),
    .o_gpio_dout_ctrl_trig         (w_gpio_dout_ctrl_trig),
    .o_gpio_dout_ctrl_en           (w_gpio_dout_ctrl_en),
    .o_gpio_dout_mask_mask         (w_gpio_dout_mask_mask),
    .o_gpio_dout_data_data         (w_gpio_dout_data_data),
    .i_hw_clr_gpio_dout_data_data  (w_hw_clr_gpio_dout_data_data),
    .o_gpio_pdma_ctrl_0_pin        (w_gpio_pdma_ctrl_0_pin),
    .o_gpio_pdma_ctrl_0_fall       (w_gpio_pdma_ctrl_0_fall),
    .o_gpio_pdma_ctrl_0_en         (w_gpio_pdma_ctrl_0_en),
    .o_gpio_pdma_ctrl_1_pin        (w_gpio_pdma_ctrl_1_pin),
    .o_gpio_pdma_ctrl_1_fall       (w_gpio_pdma_ctrl_1_fall),
    .o_gpio_pdma_ctrl_1_en         (w_gpio_pdma_ctrl_1_en),
    .o_gpio_alt_sel0_p15           (w_gpio_alt_sel0_p15),
    .i_hw_wdata_gpio_alt_sel0_p15  (w_hw_wdata_gpio_alt_sel0_p15),
    .i_hw_we_gpio_alt_sel0_p15     (w_hw_we_gpio_alt_sel0_p15),
    .o_gpio_alt_sel0_p14           (w_gpio_alt_sel0_p14),
    .i_hw_wdata_gpio_alt_sel0_p14  (w_hw_wdata_gpio_alt_sel0_p14),
    .i_hw_we_gpio_alt_sel0_p14     (w_hw_we_gpio_alt_sel0_p14),
    .o_gpio_alt_sel0_p13           (w_gpio_alt_sel0_p13),
    .i_hw_wdata_gpio_alt_sel0_p13  (w_hw_wdata_gpio_alt_sel0_p13),
    .i_hw_we_gpio_alt_sel0_p13     (w_hw_we_gpio_alt_sel0_p13),
    .o_gpio_alt_sel0_p12           (w_gpio_alt_sel0_p12),
    .i_hw_wdata_gpio_alt_sel0_p12  (w_hw_wdata_gpio_alt_sel0_p12),
    .i_hw_we_gpio_alt_sel0_p12     (w_hw_we_gpio_alt_sel0_p12),
    .o_gpio_alt_sel0_p11           (w_gpio_alt_sel0_p11),
    .i_hw_wdata_gpio_alt_sel0_p11  (w_hw_wdata_gpio_alt_sel0_p11),
    .i_hw_we_gpio_alt_sel0_p11     (w_hw_we_gpio_alt_sel0_p11),
    .o_gpio_alt_sel0_p10           (w_gpio_alt_sel0_p10),
    .i_hw_wdata_gpio_alt_sel0_p10  (w_hw_wdata_gpio_alt_sel0_p10),
    .i_hw_we_gpio_alt_sel0_p10     (w_hw_we_gpio_alt_sel0_p10),
    .o_gpio_alt_sel0_p9            (w_gpio_alt_sel0_p9),
    .i_hw_wdata_gpio_alt_sel0_p9   (w_hw_wdata_gpio_alt_sel0_p9),
    .i_hw_we_gpio_alt_sel0_p9      (w_hw_we_gpio_alt_sel0_p9),
    .o_gpio_alt_sel0_p8            (w_gpio_alt_sel0_p8),
    .i_hw_wdata_gpio_alt_sel0_p8   (w_hw_wdata_gpio_alt_sel0_p8),
    .i_hw_we_gpio_alt_sel0_p8      (w_hw_we_gpio_alt_sel0_p8),
    .o_gpio_alt_sel0_p7            (w_gpio_alt_sel0_p7),
    .i_hw_wdata_gpio_alt_sel0_p7   (w_hw_wdata_gpio_alt_sel0_p7),
    .i_hw_we_gpio_alt_sel0_p7      (w_hw_we_gpio_alt_sel0_p7),
    .o_gpio_alt_sel0_p6            (w_gpio_alt_sel0_p6),
    .i_hw_wdata_gpio_alt_sel0_p6   (w_hw_wdata_gpio_alt_sel0_p6),
    .i_hw_we_gpio_alt_sel0_p6      (w_hw_we_gpio_alt_sel0_p6),
    .o_gpio_alt_sel0_p5            (w_gpio_alt_sel0_p5),
    .i_hw_wdata_gpio_alt_sel0_p5   (w_hw_wdata_gpio_alt_sel0_p5),
    .i_hw_we_gpio_alt_sel0_p5      (w_hw_we_gpio_alt_sel0_p5),
    .o_gpio_alt_sel0_p4            (w_gpio_alt_sel0_p4),
    .i_hw_wdata_gpio_alt_sel0_p4   (w_hw_wdata_gpio_alt_sel0_p4),
    .i_hw_we_gpio_alt_sel0_p4      (w_hw_we_gpio_alt_sel0_p4),
    .o_gpio_alt_sel0_p3            (w_gpio_alt_sel0_p3),
    .i_hw_wdata_gpio_alt_sel0_p3   (w_hw_wdata_gpio_alt_sel0_p3),
    .i_hw_we_gpio_alt_sel0_p3      (w_hw_we_gpio_alt_sel0_p3),
    .o_gpio_alt_sel0_p2            (w_gpio_alt_sel0_p2),
    .i_hw_wdata_gpio_alt_sel0_p2   (w_hw_wdata_gpio_alt_sel0_p2),
    .i_hw_we_gpio_alt_sel0_p2      (w_hw_we_gpio_alt_sel0_p2),
    .o_gpio_alt_sel0_p1            (w_gpio_alt_sel0_p1),
    .i_hw_wdata_gpio_alt_sel0_p1   (w_hw_wdata_gpio_alt_sel0_p1),
    .i_hw_we_gpio_alt_sel0_p1      (w_hw_we_gpio_alt_sel0_p1),
    .o_gpio_alt_sel0_p0            (w_gpio_alt_sel0_p0),
    .i_hw_wdata_gpio_alt_sel0_p0   (w_hw_wdata_gpio_alt_sel0_p0),
    .i_hw_we_gpio_alt_sel0_p0      (w_hw_we_gpio_alt_sel0_p0),
    .o_gpio_alt_sel1_p31           (w_gpio_alt_sel1_p31),
    .i_hw_wdata_gpio_alt_sel1_p31  (w_hw_wdata_gpio_alt_sel1_p31),
    .i_hw_we_gpio_alt_sel1_p31     (w_hw_we_gpio_alt_sel1_p31),
    .o_gpio_alt_sel1_p30           (w_gpio_alt_sel1_p30),
    .i_hw_wdata_gpio_alt_sel1_p30  (w_hw_wdata_gpio_alt_sel1_p30),
    .i_hw_we_gpio_alt_sel1_p30     (w_hw_we_gpio_alt_sel1_p30),
    .o_gpio_alt_sel1_p29           (w_gpio_alt_sel1_p29),
    .i_hw_wdata_gpio_alt_sel1_p29  (w_hw_wdata_gpio_alt_sel1_p29),
    .i_hw_we_gpio_alt_sel1_p29     (w_hw_we_gpio_alt_sel1_p29),
    .o_gpio_alt_sel1_p28           (w_gpio_alt_sel1_p28),
    .i_hw_wdata_gpio_alt_sel1_p28  (w_hw_wdata_gpio_alt_sel1_p28),
    .i_hw_we_gpio_alt_sel1_p28     (w_hw_we_gpio_alt_sel1_p28),
    .o_gpio_alt_sel1_p27           (w_gpio_alt_sel1_p27),
    .i_hw_wdata_gpio_alt_sel1_p27  (w_hw_wdata_gpio_alt_sel1_p27),
    .i_hw_we_gpio_alt_sel1_p27     (w_hw_we_gpio_alt_sel1_p27),
    .o_gpio_alt_sel1_p26           (w_gpio_alt_sel1_p26),
    .i_hw_wdata_gpio_alt_sel1_p26  (w_hw_wdata_gpio_alt_sel1_p26),
    .i_hw_we_gpio_alt_sel1_p26     (w_hw_we_gpio_alt_sel1_p26),
    .o_gpio_alt_sel1_p25           (w_gpio_alt_sel1_p25),
    .i_hw_wdata_gpio_alt_sel1_p25  (w_hw_wdata_gpio_alt_sel1_p25),
    .i_hw_we_gpio_alt_sel1_p25     (w_hw_we_gpio_alt_sel1_p25),
    .o_gpio_alt_sel1_p24           (w_gpio_alt_sel1_p24),
    .i_hw_wdata_gpio_alt_sel1_p24  (w_hw_wdata_gpio_alt_sel1_p24),
    .i_hw_we_gpio_alt_sel1_p24     (w_hw_we_gpio_alt_sel1_p24),
    .o_gpio_alt_sel1_p23           (w_gpio_alt_sel1_p23),
    .i_hw_wdata_gpio_alt_sel1_p23  (w_hw_wdata_gpio_alt_sel1_p23),
    .i_hw_we_gpio_alt_sel1_p23     (w_hw_we_gpio_alt_sel1_p23),
    .o_gpio_alt_sel1_p22           (w_gpio_alt_sel1_p22),
    .i_hw_wdata_gpio_alt_sel1_p22  (w_hw_wdata_gpio_alt_sel1_p22),
    .i_hw_we_gpio_alt_sel1_p22     (w_hw_we_gpio_alt_sel1_p22),
    .o_gpio_alt_sel1_p21           (w_gpio_alt_sel1_p21),
    .i_hw_wdata_gpio_alt_sel1_p21  (w_hw_wdata_gpio_alt_sel1_p21),
    .i_hw_we_gpio_alt_sel1_p21     (w_hw_we_gpio_alt_sel1_p21),
    .o_gpio_alt_sel1_p20           (w_gpio_alt_sel1_p20),
    .i_hw_wdata_gpio_alt_sel1_p20  (w_hw_wdata_gpio_alt_sel1_p20),
    .i_hw_we_gpio_alt_sel1_p20     (w_hw_we_gpio_alt_sel1_p20),
    .o_gpio_alt_sel1_p19           (w_gpio_alt_sel1_p19),
    .i_hw_wdata_gpio_alt_sel1_p19  (w_hw_wdata_gpio_alt_sel1_p19),
    .i_hw_we_gpio_alt_sel1_p19     (w_hw_we_gpio_alt_sel1_p19),
    .o_gpio_alt_sel1_p18           (w_gpio_alt_sel1_p18),
    .i_hw_wdata_gpio_alt_sel1_p18  (w_hw_wdata_gpio_alt_sel1_p18),
    .i_hw_we_gpio_alt_sel1_p18     (w_hw_we_gpio_alt_sel1_p18),
    .o_gpio_alt_sel1_p17           (w_gpio_alt_sel1_p17),
    .i_hw_wdata_gpio_alt_sel1_p17  (w_hw_wdata_gpio_alt_sel1_p17),
    .i_hw_we_gpio_alt_sel1_p17     (w_hw_we_gpio_alt_sel1_p17),
    .o_gpio_alt_sel1_p16           (w_gpio_alt_sel1_p16),
    .i_hw_wdata_gpio_alt_sel1_p16  (w_hw_wdata_gpio_alt_sel1_p16),
    .i_hw_we_gpio_alt_sel1_p16     (w_hw_we_gpio_alt_sel1_p16),
    .o_gpio_alt_idle_idle          (w_gpio_alt_idle_idle),
    .o_gpio_safe_en_en             (w_gpio_safe_en_en),
    .i_hw_wdata_gpio_safe_en_en    (w_hw_wdata_gpio_safe_en_en),
    .i_hw_we_gpio_safe_en_en       (w_hw_we_gpio_safe_en_en),
    .o_gpio_safe_oe_oe             (w_gpio_safe_oe_oe),
    .i_hw_wdata_gpio_safe_oe_oe    (w_hw_wdata_gpio_safe_oe_oe),
    .i_hw_we_gpio_safe_oe_oe       (w_hw_we_gpio_safe_oe_oe),
    .o_gpio_safe_val_val           (w_gpio_safe_val_val),
    .i_hw_wdata_gpio_safe_val_val  (w_hw_wdata_gpio_safe_val_val),
    .i_hw_we_gpio_safe_val_val     (w_hw_we_gpio_safe_val_val),
    .o_gpio_safe_ctrl_latch        (w_gpio_safe_ctrl_latch),
    .i_gpio_safe_sts_hold          (w_gpio_safe_sts_hold),
    .i_gpio_safe_sts_req           (w_gpio_safe_sts_req),
    .o_gpio_safe_rel_rel           (w_gpio_safe_rel_rel),
    .i_hw_clr_gpio_safe_rel_rel    (w_hw_clr_gpio_safe_rel_rel),
    .o_gpio_ochk_en_en             (w_gpio_ochk_en_en),
    .o_gpio_ochk_cfg_len           (w_gpio_ochk_cfg_len),
    .o_gpio_ochk_cfg_presc         (w_gpio_ochk_cfg_presc),
    .o_gpio_ochk_sts_p31           (w_gpio_ochk_sts_p31),
    .i_hw_wdata_gpio_ochk_sts_p31  (w_hw_wdata_gpio_ochk_sts_p31),
    .i_hw_we_gpio_ochk_sts_p31     (w_hw_we_gpio_ochk_sts_p31),
    .o_gpio_ochk_sts_p30           (w_gpio_ochk_sts_p30),
    .i_hw_wdata_gpio_ochk_sts_p30  (w_hw_wdata_gpio_ochk_sts_p30),
    .i_hw_we_gpio_ochk_sts_p30     (w_hw_we_gpio_ochk_sts_p30),
    .o_gpio_ochk_sts_p29           (w_gpio_ochk_sts_p29),
    .i_hw_wdata_gpio_ochk_sts_p29  (w_hw_wdata_gpio_ochk_sts_p29),
    .i_hw_we_gpio_ochk_sts_p29     (w_hw_we_gpio_ochk_sts_p29),
    .o_gpio_ochk_sts_p28           (w_gpio_ochk_sts_p28),
    .i_hw_wdata_gpio_ochk_sts_p28  (w_hw_wdata_gpio_ochk_sts_p28),
    .i_hw_we_gpio_ochk_sts_p28     (w_hw_we_gpio_ochk_sts_p28),
    .o_gpio_ochk_sts_p27           (w_gpio_ochk_sts_p27),
    .i_hw_wdata_gpio_ochk_sts_p27  (w_hw_wdata_gpio_ochk_sts_p27),
    .i_hw_we_gpio_ochk_sts_p27     (w_hw_we_gpio_ochk_sts_p27),
    .o_gpio_ochk_sts_p26           (w_gpio_ochk_sts_p26),
    .i_hw_wdata_gpio_ochk_sts_p26  (w_hw_wdata_gpio_ochk_sts_p26),
    .i_hw_we_gpio_ochk_sts_p26     (w_hw_we_gpio_ochk_sts_p26),
    .o_gpio_ochk_sts_p25           (w_gpio_ochk_sts_p25),
    .i_hw_wdata_gpio_ochk_sts_p25  (w_hw_wdata_gpio_ochk_sts_p25),
    .i_hw_we_gpio_ochk_sts_p25     (w_hw_we_gpio_ochk_sts_p25),
    .o_gpio_ochk_sts_p24           (w_gpio_ochk_sts_p24),
    .i_hw_wdata_gpio_ochk_sts_p24  (w_hw_wdata_gpio_ochk_sts_p24),
    .i_hw_we_gpio_ochk_sts_p24     (w_hw_we_gpio_ochk_sts_p24),
    .o_gpio_ochk_sts_p23           (w_gpio_ochk_sts_p23),
    .i_hw_wdata_gpio_ochk_sts_p23  (w_hw_wdata_gpio_ochk_sts_p23),
    .i_hw_we_gpio_ochk_sts_p23     (w_hw_we_gpio_ochk_sts_p23),
    .o_gpio_ochk_sts_p22           (w_gpio_ochk_sts_p22),
    .i_hw_wdata_gpio_ochk_sts_p22  (w_hw_wdata_gpio_ochk_sts_p22),
    .i_hw_we_gpio_ochk_sts_p22     (w_hw_we_gpio_ochk_sts_p22),
    .o_gpio_ochk_sts_p21           (w_gpio_ochk_sts_p21),
    .i_hw_wdata_gpio_ochk_sts_p21  (w_hw_wdata_gpio_ochk_sts_p21),
    .i_hw_we_gpio_ochk_sts_p21     (w_hw_we_gpio_ochk_sts_p21),
    .o_gpio_ochk_sts_p20           (w_gpio_ochk_sts_p20),
    .i_hw_wdata_gpio_ochk_sts_p20  (w_hw_wdata_gpio_ochk_sts_p20),
    .i_hw_we_gpio_ochk_sts_p20     (w_hw_we_gpio_ochk_sts_p20),
    .o_gpio_ochk_sts_p19           (w_gpio_ochk_sts_p19),
    .i_hw_wdata_gpio_ochk_sts_p19  (w_hw_wdata_gpio_ochk_sts_p19),
    .i_hw_we_gpio_ochk_sts_p19     (w_hw_we_gpio_ochk_sts_p19),
    .o_gpio_ochk_sts_p18           (w_gpio_ochk_sts_p18),
    .i_hw_wdata_gpio_ochk_sts_p18  (w_hw_wdata_gpio_ochk_sts_p18),
    .i_hw_we_gpio_ochk_sts_p18     (w_hw_we_gpio_ochk_sts_p18),
    .o_gpio_ochk_sts_p17           (w_gpio_ochk_sts_p17),
    .i_hw_wdata_gpio_ochk_sts_p17  (w_hw_wdata_gpio_ochk_sts_p17),
    .i_hw_we_gpio_ochk_sts_p17     (w_hw_we_gpio_ochk_sts_p17),
    .o_gpio_ochk_sts_p16           (w_gpio_ochk_sts_p16),
    .i_hw_wdata_gpio_ochk_sts_p16  (w_hw_wdata_gpio_ochk_sts_p16),
    .i_hw_we_gpio_ochk_sts_p16     (w_hw_we_gpio_ochk_sts_p16),
    .o_gpio_ochk_sts_p15           (w_gpio_ochk_sts_p15),
    .i_hw_wdata_gpio_ochk_sts_p15  (w_hw_wdata_gpio_ochk_sts_p15),
    .i_hw_we_gpio_ochk_sts_p15     (w_hw_we_gpio_ochk_sts_p15),
    .o_gpio_ochk_sts_p14           (w_gpio_ochk_sts_p14),
    .i_hw_wdata_gpio_ochk_sts_p14  (w_hw_wdata_gpio_ochk_sts_p14),
    .i_hw_we_gpio_ochk_sts_p14     (w_hw_we_gpio_ochk_sts_p14),
    .o_gpio_ochk_sts_p13           (w_gpio_ochk_sts_p13),
    .i_hw_wdata_gpio_ochk_sts_p13  (w_hw_wdata_gpio_ochk_sts_p13),
    .i_hw_we_gpio_ochk_sts_p13     (w_hw_we_gpio_ochk_sts_p13),
    .o_gpio_ochk_sts_p12           (w_gpio_ochk_sts_p12),
    .i_hw_wdata_gpio_ochk_sts_p12  (w_hw_wdata_gpio_ochk_sts_p12),
    .i_hw_we_gpio_ochk_sts_p12     (w_hw_we_gpio_ochk_sts_p12),
    .o_gpio_ochk_sts_p11           (w_gpio_ochk_sts_p11),
    .i_hw_wdata_gpio_ochk_sts_p11  (w_hw_wdata_gpio_ochk_sts_p11),
    .i_hw_we_gpio_ochk_sts_p11     (w_hw_we_gpio_ochk_sts_p11),
    .o_gpio_ochk_sts_p10           (w_gpio_ochk_sts_p10),
    .i_hw_wdata_gpio_ochk_sts_p10  (w_hw_wdata_gpio_ochk_sts_p10),
    .i_hw_we_gpio_ochk_sts_p10     (w_hw_we_gpio_ochk_sts_p10),
    .o_gpio_ochk_sts_p9            (w_gpio_ochk_sts_p9),
    .i_hw_wdata_gpio_ochk_sts_p9   (w_hw_wdata_gpio_ochk_sts_p9),
    .i_hw_we_gpio_ochk_sts_p9      (w_hw_we_gpio_ochk_sts_p9),
    .o_gpio_ochk_sts_p8            (w_gpio_ochk_sts_p8),
    .i_hw_wdata_gpio_ochk_sts_p8   (w_hw_wdata_gpio_ochk_sts_p8),
    .i_hw_we_gpio_ochk_sts_p8      (w_hw_we_gpio_ochk_sts_p8),
    .o_gpio_ochk_sts_p7            (w_gpio_ochk_sts_p7),
    .i_hw_wdata_gpio_ochk_sts_p7   (w_hw_wdata_gpio_ochk_sts_p7),
    .i_hw_we_gpio_ochk_sts_p7      (w_hw_we_gpio_ochk_sts_p7),
    .o_gpio_ochk_sts_p6            (w_gpio_ochk_sts_p6),
    .i_hw_wdata_gpio_ochk_sts_p6   (w_hw_wdata_gpio_ochk_sts_p6),
    .i_hw_we_gpio_ochk_sts_p6      (w_hw_we_gpio_ochk_sts_p6),
    .o_gpio_ochk_sts_p5            (w_gpio_ochk_sts_p5),
    .i_hw_wdata_gpio_ochk_sts_p5   (w_hw_wdata_gpio_ochk_sts_p5),
    .i_hw_we_gpio_ochk_sts_p5      (w_hw_we_gpio_ochk_sts_p5),
    .o_gpio_ochk_sts_p4            (w_gpio_ochk_sts_p4),
    .i_hw_wdata_gpio_ochk_sts_p4   (w_hw_wdata_gpio_ochk_sts_p4),
    .i_hw_we_gpio_ochk_sts_p4      (w_hw_we_gpio_ochk_sts_p4),
    .o_gpio_ochk_sts_p3            (w_gpio_ochk_sts_p3),
    .i_hw_wdata_gpio_ochk_sts_p3   (w_hw_wdata_gpio_ochk_sts_p3),
    .i_hw_we_gpio_ochk_sts_p3      (w_hw_we_gpio_ochk_sts_p3),
    .o_gpio_ochk_sts_p2            (w_gpio_ochk_sts_p2),
    .i_hw_wdata_gpio_ochk_sts_p2   (w_hw_wdata_gpio_ochk_sts_p2),
    .i_hw_we_gpio_ochk_sts_p2      (w_hw_we_gpio_ochk_sts_p2),
    .o_gpio_ochk_sts_p1            (w_gpio_ochk_sts_p1),
    .i_hw_wdata_gpio_ochk_sts_p1   (w_hw_wdata_gpio_ochk_sts_p1),
    .i_hw_we_gpio_ochk_sts_p1      (w_hw_we_gpio_ochk_sts_p1),
    .o_gpio_ochk_sts_p0            (w_gpio_ochk_sts_p0),
    .i_hw_wdata_gpio_ochk_sts_p0   (w_hw_wdata_gpio_ochk_sts_p0),
    .i_hw_we_gpio_ochk_sts_p0      (w_hw_we_gpio_ochk_sts_p0),
    .o_gpio_par_ctrl_inj           (w_gpio_par_ctrl_inj),
    .i_gpio_par_sts_src            (w_gpio_par_sts_src),
    .i_gpio_par_sts_addr           (w_gpio_par_sts_addr),
    .o_gpio_cchk_ctrl_inj          (w_gpio_cchk_ctrl_inj),
    .o_gpio_cchk_ctrl_en           (w_gpio_cchk_ctrl_en),
    .o_gpio_ecnt_cnt               (w_gpio_ecnt_cnt),
    .i_hw_wdata_gpio_ecnt_cnt      (w_hw_wdata_gpio_ecnt_cnt),
    .i_hw_we_gpio_ecnt_cnt         (w_hw_we_gpio_ecnt_cnt)
  );

  // Always-on input path u_aon.
  m_gpio_aon #(
    .PARA_PIN_NUM     (PARA_PIN_NUM),
    .PARA_DBNC_EN     (PARA_DBNC_EN),
    .PARA_DBNC_PINS   (PARA_DBNC_PINS),
    .PARA_WAKE_EN     (PARA_WAKE_EN),
    .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
  ) u_aon (
    .i_clk_aon     (i_clk_aon),
    .i_rst_n_aon   (w_rst_n_aon),
    .i_rst_n_lvl   (w_rst_n_lvl),
    .i_pad_in      (i_pad_in),
    .i_dbnc_en     (w_gpio_dbnc_en_en[PARA_PIN_NUM-1:0]),
    .i_dbnc_presc  (w_gpio_dbnc_cfg_presc),
    .i_dbnc_len    (w_gpio_dbnc_cfg_len),
    .i_wake_en     (w_gpio_wake_en_en[PARA_PIN_NUM-1:0]),
    .i_wake_fall   (w_gpio_wake_fall_fall[PARA_PIN_NUM-1:0]),
    .i_wake_both   (w_gpio_wake_both_both[PARA_PIN_NUM-1:0]),
    .i_clr_req_tgl (w_clr_req_tgl),
    .i_clr_mask    (w_clr_mask),
    .o_clr_ack_tgl (w_clr_ack_tgl),
    .i_rst_n_hs    (w_rst_n_hs),
    .o_clr_rdy     (w_clr_rdy),
    .o_lvl_aon     (w_lvl_aon),
    .o_vld_aon     (w_vld_aon),
    .o_wake_sts    (w_wake_sts),
    .o_int_wake    (o_int_wake)
  );

  // Register-clock control u_ctrl.
  m_gpio_ctrl #(
    .PARA_PIN_NUM     (PARA_PIN_NUM),
    .PARA_CNT_EN      (PARA_CNT_EN),
    .PARA_EVT_EN      (PARA_EVT_EN),
    .PARA_PM_NUM      (PARA_PM_NUM),
    .PARA_DOUT_EN     (PARA_DOUT_EN),
    .PARA_PDMA_NUM    (PARA_PDMA_NUM),
    .PARA_LOCK_EN     (PARA_LOCK_EN),
    .PARA_WAKE_EN     (PARA_WAKE_EN),
    .PARA_CAP_EN      (PARA_CAP_EN),
    .PARA_IRQ_PINS    (PARA_IRQ_PINS),
    .PARA_CNT_PINS    (PARA_CNT_PINS),
    .PARA_OE_BOOT     (PARA_OE_BOOT),
    .PARA_OUT_BOOT    (PARA_OUT_BOOT),
    .PARA_OD_BOOT     (PARA_OD_BOOT),
    .PARA_ALT_BOOT_LO (PARA_ALT_BOOT_LO),
    .PARA_ALT_BOOT_HI (PARA_ALT_BOOT_HI),
    .PARA_ALT_NUM     (PARA_ALT_NUM),
    .PARA_SAFE_EN     (PARA_SAFE_EN),
    .PARA_OCHK_EN     (PARA_OCHK_EN),
    .PARA_APB_PAR_EN  (PARA_APB_PAR_EN),
    .PARA_CFG_CHK_EN  (PARA_CFG_CHK_EN),
    .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
  ) u_ctrl (
    .i_clk_apb     (i_clk_apb),
    .i_rst_n_apb   (w_rst_n_apb),
    .i_pad_in      (i_pad_in),
    .i_lvl_aon     (w_lvl_aon),
    .i_vld_aon     (w_vld_aon),
    .i_wake_sts    (w_wake_sts),
    .i_clr_ack_tgl (w_clr_ack_tgl),
    .i_clr_rdy     (w_clr_rdy),
    .o_clr_req_tgl (w_clr_req_tgl),
    .o_clr_mask    (w_clr_mask),
    .o_in_apb      (w_in_apb),
    .i_cap_ovf     (w_cap_ovf),
    .i_cap_err     (w_cap_err),
    .o_gpio_out    (w_gpio_out),
    .o_gpio_oe     (w_gpio_oe),
    .o_alt_sel_nxt (w_alt_sel_nxt),
    .o_safe_en     (w_safe_en),
    .o_safe_oe     (w_safe_oe),
    .o_safe_val    (w_safe_val),
    .o_pad_sync    (w_pad_sync),
    .o_cfg_upd     (w_cfg_upd),
    .i_safe_evt    (w_safe_evt),
    .i_ochk_evt    (w_ochk_evt),
    .i_cfg_err_evt (w_cfg_err_evt),
    .i_par_err_evt (w_par_err_evt),
    .o_int_gpio    (o_int_gpio),
    .o_int_pin     (o_int_pin),
    .o_int_sys     (o_int_sys),
    .o_evt_pin     (o_evt_pin),
    .i_dout_trig   (i_dout_trig),
    .o_dma_out_req (o_dma_out_req),
    .i_dma_out_ack (i_dma_out_ack),
    .o_dma_pin_req (o_dma_pin_req),
    .i_dma_pin_ack (i_dma_pin_ack),
    .i_reg_rd_en                   (w_reg_rd_en),
    .i_reg_wr_en                   (w_reg_wr_en),
    .i_reg_wr_addr                 (w_reg_wr_addr),
    .i_gpio_oe_oe                  (w_gpio_oe_oe),
    .o_hw_wdata_gpio_oe_oe         (w_hw_wdata_gpio_oe_oe),
    .o_hw_we_gpio_oe_oe            (w_hw_we_gpio_oe_oe),
    .i_gpio_out_out                (w_gpio_out_out),
    .o_hw_wdata_gpio_out_out       (w_hw_wdata_gpio_out_out),
    .o_hw_we_gpio_out_out          (w_hw_we_gpio_out_out),
    .i_gpio_out_set_set            (w_gpio_out_set_set),
    .o_hw_clr_gpio_out_set_set     (w_hw_clr_gpio_out_set_set),
    .i_gpio_out_clr_clr            (w_gpio_out_clr_clr),
    .o_hw_clr_gpio_out_clr_clr     (w_hw_clr_gpio_out_clr_clr),
    .i_gpio_out_tgl_tgl            (w_gpio_out_tgl_tgl),
    .o_hw_clr_gpio_out_tgl_tgl     (w_hw_clr_gpio_out_tgl_tgl),
    .i_gpio_od_od                  (w_gpio_od_od),
    .o_hw_wdata_gpio_od_od         (w_hw_wdata_gpio_od_od),
    .o_hw_we_gpio_od_od            (w_hw_we_gpio_od_od),
    .o_gpio_in_in                  (w_gpio_in_in),
    .i_gpio_sync_en_sync           (w_gpio_sync_en_sync),
    .i_gpio_irq_raw_p0             (w_gpio_irq_raw_p0),
    .o_hw_wdata_gpio_irq_raw_p0    (w_hw_wdata_gpio_irq_raw_p0),
    .o_hw_we_gpio_irq_raw_p0       (w_hw_we_gpio_irq_raw_p0),
    .i_gpio_irq_raw_p1             (w_gpio_irq_raw_p1),
    .o_hw_wdata_gpio_irq_raw_p1    (w_hw_wdata_gpio_irq_raw_p1),
    .o_hw_we_gpio_irq_raw_p1       (w_hw_we_gpio_irq_raw_p1),
    .i_gpio_irq_raw_p2             (w_gpio_irq_raw_p2),
    .o_hw_wdata_gpio_irq_raw_p2    (w_hw_wdata_gpio_irq_raw_p2),
    .o_hw_we_gpio_irq_raw_p2       (w_hw_we_gpio_irq_raw_p2),
    .i_gpio_irq_raw_p3             (w_gpio_irq_raw_p3),
    .o_hw_wdata_gpio_irq_raw_p3    (w_hw_wdata_gpio_irq_raw_p3),
    .o_hw_we_gpio_irq_raw_p3       (w_hw_we_gpio_irq_raw_p3),
    .i_gpio_irq_raw_p4             (w_gpio_irq_raw_p4),
    .o_hw_wdata_gpio_irq_raw_p4    (w_hw_wdata_gpio_irq_raw_p4),
    .o_hw_we_gpio_irq_raw_p4       (w_hw_we_gpio_irq_raw_p4),
    .i_gpio_irq_raw_p5             (w_gpio_irq_raw_p5),
    .o_hw_wdata_gpio_irq_raw_p5    (w_hw_wdata_gpio_irq_raw_p5),
    .o_hw_we_gpio_irq_raw_p5       (w_hw_we_gpio_irq_raw_p5),
    .i_gpio_irq_raw_p6             (w_gpio_irq_raw_p6),
    .o_hw_wdata_gpio_irq_raw_p6    (w_hw_wdata_gpio_irq_raw_p6),
    .o_hw_we_gpio_irq_raw_p6       (w_hw_we_gpio_irq_raw_p6),
    .i_gpio_irq_raw_p7             (w_gpio_irq_raw_p7),
    .o_hw_wdata_gpio_irq_raw_p7    (w_hw_wdata_gpio_irq_raw_p7),
    .o_hw_we_gpio_irq_raw_p7       (w_hw_we_gpio_irq_raw_p7),
    .i_gpio_irq_raw_p8             (w_gpio_irq_raw_p8),
    .o_hw_wdata_gpio_irq_raw_p8    (w_hw_wdata_gpio_irq_raw_p8),
    .o_hw_we_gpio_irq_raw_p8       (w_hw_we_gpio_irq_raw_p8),
    .i_gpio_irq_raw_p9             (w_gpio_irq_raw_p9),
    .o_hw_wdata_gpio_irq_raw_p9    (w_hw_wdata_gpio_irq_raw_p9),
    .o_hw_we_gpio_irq_raw_p9       (w_hw_we_gpio_irq_raw_p9),
    .i_gpio_irq_raw_p10            (w_gpio_irq_raw_p10),
    .o_hw_wdata_gpio_irq_raw_p10   (w_hw_wdata_gpio_irq_raw_p10),
    .o_hw_we_gpio_irq_raw_p10      (w_hw_we_gpio_irq_raw_p10),
    .i_gpio_irq_raw_p11            (w_gpio_irq_raw_p11),
    .o_hw_wdata_gpio_irq_raw_p11   (w_hw_wdata_gpio_irq_raw_p11),
    .o_hw_we_gpio_irq_raw_p11      (w_hw_we_gpio_irq_raw_p11),
    .i_gpio_irq_raw_p12            (w_gpio_irq_raw_p12),
    .o_hw_wdata_gpio_irq_raw_p12   (w_hw_wdata_gpio_irq_raw_p12),
    .o_hw_we_gpio_irq_raw_p12      (w_hw_we_gpio_irq_raw_p12),
    .i_gpio_irq_raw_p13            (w_gpio_irq_raw_p13),
    .o_hw_wdata_gpio_irq_raw_p13   (w_hw_wdata_gpio_irq_raw_p13),
    .o_hw_we_gpio_irq_raw_p13      (w_hw_we_gpio_irq_raw_p13),
    .i_gpio_irq_raw_p14            (w_gpio_irq_raw_p14),
    .o_hw_wdata_gpio_irq_raw_p14   (w_hw_wdata_gpio_irq_raw_p14),
    .o_hw_we_gpio_irq_raw_p14      (w_hw_we_gpio_irq_raw_p14),
    .i_gpio_irq_raw_p15            (w_gpio_irq_raw_p15),
    .o_hw_wdata_gpio_irq_raw_p15   (w_hw_wdata_gpio_irq_raw_p15),
    .o_hw_we_gpio_irq_raw_p15      (w_hw_we_gpio_irq_raw_p15),
    .i_gpio_irq_raw_p16            (w_gpio_irq_raw_p16),
    .o_hw_wdata_gpio_irq_raw_p16   (w_hw_wdata_gpio_irq_raw_p16),
    .o_hw_we_gpio_irq_raw_p16      (w_hw_we_gpio_irq_raw_p16),
    .i_gpio_irq_raw_p17            (w_gpio_irq_raw_p17),
    .o_hw_wdata_gpio_irq_raw_p17   (w_hw_wdata_gpio_irq_raw_p17),
    .o_hw_we_gpio_irq_raw_p17      (w_hw_we_gpio_irq_raw_p17),
    .i_gpio_irq_raw_p18            (w_gpio_irq_raw_p18),
    .o_hw_wdata_gpio_irq_raw_p18   (w_hw_wdata_gpio_irq_raw_p18),
    .o_hw_we_gpio_irq_raw_p18      (w_hw_we_gpio_irq_raw_p18),
    .i_gpio_irq_raw_p19            (w_gpio_irq_raw_p19),
    .o_hw_wdata_gpio_irq_raw_p19   (w_hw_wdata_gpio_irq_raw_p19),
    .o_hw_we_gpio_irq_raw_p19      (w_hw_we_gpio_irq_raw_p19),
    .i_gpio_irq_raw_p20            (w_gpio_irq_raw_p20),
    .o_hw_wdata_gpio_irq_raw_p20   (w_hw_wdata_gpio_irq_raw_p20),
    .o_hw_we_gpio_irq_raw_p20      (w_hw_we_gpio_irq_raw_p20),
    .i_gpio_irq_raw_p21            (w_gpio_irq_raw_p21),
    .o_hw_wdata_gpio_irq_raw_p21   (w_hw_wdata_gpio_irq_raw_p21),
    .o_hw_we_gpio_irq_raw_p21      (w_hw_we_gpio_irq_raw_p21),
    .i_gpio_irq_raw_p22            (w_gpio_irq_raw_p22),
    .o_hw_wdata_gpio_irq_raw_p22   (w_hw_wdata_gpio_irq_raw_p22),
    .o_hw_we_gpio_irq_raw_p22      (w_hw_we_gpio_irq_raw_p22),
    .i_gpio_irq_raw_p23            (w_gpio_irq_raw_p23),
    .o_hw_wdata_gpio_irq_raw_p23   (w_hw_wdata_gpio_irq_raw_p23),
    .o_hw_we_gpio_irq_raw_p23      (w_hw_we_gpio_irq_raw_p23),
    .i_gpio_irq_raw_p24            (w_gpio_irq_raw_p24),
    .o_hw_wdata_gpio_irq_raw_p24   (w_hw_wdata_gpio_irq_raw_p24),
    .o_hw_we_gpio_irq_raw_p24      (w_hw_we_gpio_irq_raw_p24),
    .i_gpio_irq_raw_p25            (w_gpio_irq_raw_p25),
    .o_hw_wdata_gpio_irq_raw_p25   (w_hw_wdata_gpio_irq_raw_p25),
    .o_hw_we_gpio_irq_raw_p25      (w_hw_we_gpio_irq_raw_p25),
    .i_gpio_irq_raw_p26            (w_gpio_irq_raw_p26),
    .o_hw_wdata_gpio_irq_raw_p26   (w_hw_wdata_gpio_irq_raw_p26),
    .o_hw_we_gpio_irq_raw_p26      (w_hw_we_gpio_irq_raw_p26),
    .i_gpio_irq_raw_p27            (w_gpio_irq_raw_p27),
    .o_hw_wdata_gpio_irq_raw_p27   (w_hw_wdata_gpio_irq_raw_p27),
    .o_hw_we_gpio_irq_raw_p27      (w_hw_we_gpio_irq_raw_p27),
    .i_gpio_irq_raw_p28            (w_gpio_irq_raw_p28),
    .o_hw_wdata_gpio_irq_raw_p28   (w_hw_wdata_gpio_irq_raw_p28),
    .o_hw_we_gpio_irq_raw_p28      (w_hw_we_gpio_irq_raw_p28),
    .i_gpio_irq_raw_p29            (w_gpio_irq_raw_p29),
    .o_hw_wdata_gpio_irq_raw_p29   (w_hw_wdata_gpio_irq_raw_p29),
    .o_hw_we_gpio_irq_raw_p29      (w_hw_we_gpio_irq_raw_p29),
    .i_gpio_irq_raw_p30            (w_gpio_irq_raw_p30),
    .o_hw_wdata_gpio_irq_raw_p30   (w_hw_wdata_gpio_irq_raw_p30),
    .o_hw_we_gpio_irq_raw_p30      (w_hw_we_gpio_irq_raw_p30),
    .i_gpio_irq_raw_p31            (w_gpio_irq_raw_p31),
    .o_hw_wdata_gpio_irq_raw_p31   (w_hw_wdata_gpio_irq_raw_p31),
    .o_hw_we_gpio_irq_raw_p31      (w_hw_we_gpio_irq_raw_p31),
    .i_gpio_irq_en_p0              (w_gpio_irq_en_p0),
    .i_gpio_irq_en_p1              (w_gpio_irq_en_p1),
    .i_gpio_irq_en_p2              (w_gpio_irq_en_p2),
    .i_gpio_irq_en_p3              (w_gpio_irq_en_p3),
    .i_gpio_irq_en_p4              (w_gpio_irq_en_p4),
    .i_gpio_irq_en_p5              (w_gpio_irq_en_p5),
    .i_gpio_irq_en_p6              (w_gpio_irq_en_p6),
    .i_gpio_irq_en_p7              (w_gpio_irq_en_p7),
    .i_gpio_irq_en_p8              (w_gpio_irq_en_p8),
    .i_gpio_irq_en_p9              (w_gpio_irq_en_p9),
    .i_gpio_irq_en_p10             (w_gpio_irq_en_p10),
    .i_gpio_irq_en_p11             (w_gpio_irq_en_p11),
    .i_gpio_irq_en_p12             (w_gpio_irq_en_p12),
    .i_gpio_irq_en_p13             (w_gpio_irq_en_p13),
    .i_gpio_irq_en_p14             (w_gpio_irq_en_p14),
    .i_gpio_irq_en_p15             (w_gpio_irq_en_p15),
    .i_gpio_irq_en_p16             (w_gpio_irq_en_p16),
    .i_gpio_irq_en_p17             (w_gpio_irq_en_p17),
    .i_gpio_irq_en_p18             (w_gpio_irq_en_p18),
    .i_gpio_irq_en_p19             (w_gpio_irq_en_p19),
    .i_gpio_irq_en_p20             (w_gpio_irq_en_p20),
    .i_gpio_irq_en_p21             (w_gpio_irq_en_p21),
    .i_gpio_irq_en_p22             (w_gpio_irq_en_p22),
    .i_gpio_irq_en_p23             (w_gpio_irq_en_p23),
    .i_gpio_irq_en_p24             (w_gpio_irq_en_p24),
    .i_gpio_irq_en_p25             (w_gpio_irq_en_p25),
    .i_gpio_irq_en_p26             (w_gpio_irq_en_p26),
    .i_gpio_irq_en_p27             (w_gpio_irq_en_p27),
    .i_gpio_irq_en_p28             (w_gpio_irq_en_p28),
    .i_gpio_irq_en_p29             (w_gpio_irq_en_p29),
    .i_gpio_irq_en_p30             (w_gpio_irq_en_p30),
    .i_gpio_irq_en_p31             (w_gpio_irq_en_p31),
    .i_gpio_irq_inj_p0             (w_gpio_irq_inj_p0),
    .i_gpio_irq_inj_p1             (w_gpio_irq_inj_p1),
    .i_gpio_irq_inj_p2             (w_gpio_irq_inj_p2),
    .i_gpio_irq_inj_p3             (w_gpio_irq_inj_p3),
    .i_gpio_irq_inj_p4             (w_gpio_irq_inj_p4),
    .i_gpio_irq_inj_p5             (w_gpio_irq_inj_p5),
    .i_gpio_irq_inj_p6             (w_gpio_irq_inj_p6),
    .i_gpio_irq_inj_p7             (w_gpio_irq_inj_p7),
    .i_gpio_irq_inj_p8             (w_gpio_irq_inj_p8),
    .i_gpio_irq_inj_p9             (w_gpio_irq_inj_p9),
    .i_gpio_irq_inj_p10            (w_gpio_irq_inj_p10),
    .i_gpio_irq_inj_p11            (w_gpio_irq_inj_p11),
    .i_gpio_irq_inj_p12            (w_gpio_irq_inj_p12),
    .i_gpio_irq_inj_p13            (w_gpio_irq_inj_p13),
    .i_gpio_irq_inj_p14            (w_gpio_irq_inj_p14),
    .i_gpio_irq_inj_p15            (w_gpio_irq_inj_p15),
    .i_gpio_irq_inj_p16            (w_gpio_irq_inj_p16),
    .i_gpio_irq_inj_p17            (w_gpio_irq_inj_p17),
    .i_gpio_irq_inj_p18            (w_gpio_irq_inj_p18),
    .i_gpio_irq_inj_p19            (w_gpio_irq_inj_p19),
    .i_gpio_irq_inj_p20            (w_gpio_irq_inj_p20),
    .i_gpio_irq_inj_p21            (w_gpio_irq_inj_p21),
    .i_gpio_irq_inj_p22            (w_gpio_irq_inj_p22),
    .i_gpio_irq_inj_p23            (w_gpio_irq_inj_p23),
    .i_gpio_irq_inj_p24            (w_gpio_irq_inj_p24),
    .i_gpio_irq_inj_p25            (w_gpio_irq_inj_p25),
    .i_gpio_irq_inj_p26            (w_gpio_irq_inj_p26),
    .i_gpio_irq_inj_p27            (w_gpio_irq_inj_p27),
    .i_gpio_irq_inj_p28            (w_gpio_irq_inj_p28),
    .i_gpio_irq_inj_p29            (w_gpio_irq_inj_p29),
    .i_gpio_irq_inj_p30            (w_gpio_irq_inj_p30),
    .i_gpio_irq_inj_p31            (w_gpio_irq_inj_p31),
    .o_gpio_irq_sts_p0             (w_gpio_irq_sts_p0),
    .o_gpio_irq_sts_p1             (w_gpio_irq_sts_p1),
    .o_gpio_irq_sts_p2             (w_gpio_irq_sts_p2),
    .o_gpio_irq_sts_p3             (w_gpio_irq_sts_p3),
    .o_gpio_irq_sts_p4             (w_gpio_irq_sts_p4),
    .o_gpio_irq_sts_p5             (w_gpio_irq_sts_p5),
    .o_gpio_irq_sts_p6             (w_gpio_irq_sts_p6),
    .o_gpio_irq_sts_p7             (w_gpio_irq_sts_p7),
    .o_gpio_irq_sts_p8             (w_gpio_irq_sts_p8),
    .o_gpio_irq_sts_p9             (w_gpio_irq_sts_p9),
    .o_gpio_irq_sts_p10            (w_gpio_irq_sts_p10),
    .o_gpio_irq_sts_p11            (w_gpio_irq_sts_p11),
    .o_gpio_irq_sts_p12            (w_gpio_irq_sts_p12),
    .o_gpio_irq_sts_p13            (w_gpio_irq_sts_p13),
    .o_gpio_irq_sts_p14            (w_gpio_irq_sts_p14),
    .o_gpio_irq_sts_p15            (w_gpio_irq_sts_p15),
    .o_gpio_irq_sts_p16            (w_gpio_irq_sts_p16),
    .o_gpio_irq_sts_p17            (w_gpio_irq_sts_p17),
    .o_gpio_irq_sts_p18            (w_gpio_irq_sts_p18),
    .o_gpio_irq_sts_p19            (w_gpio_irq_sts_p19),
    .o_gpio_irq_sts_p20            (w_gpio_irq_sts_p20),
    .o_gpio_irq_sts_p21            (w_gpio_irq_sts_p21),
    .o_gpio_irq_sts_p22            (w_gpio_irq_sts_p22),
    .o_gpio_irq_sts_p23            (w_gpio_irq_sts_p23),
    .o_gpio_irq_sts_p24            (w_gpio_irq_sts_p24),
    .o_gpio_irq_sts_p25            (w_gpio_irq_sts_p25),
    .o_gpio_irq_sts_p26            (w_gpio_irq_sts_p26),
    .o_gpio_irq_sts_p27            (w_gpio_irq_sts_p27),
    .o_gpio_irq_sts_p28            (w_gpio_irq_sts_p28),
    .o_gpio_irq_sts_p29            (w_gpio_irq_sts_p29),
    .o_gpio_irq_sts_p30            (w_gpio_irq_sts_p30),
    .o_gpio_irq_sts_p31            (w_gpio_irq_sts_p31),
    .i_gpio_det_en_det             (w_gpio_det_en_det),
    .i_gpio_int_lvl_lvl            (w_gpio_int_lvl_lvl),
    .i_gpio_int_pol_pol            (w_gpio_int_pol_pol),
    .i_gpio_int_both_both          (w_gpio_int_both_both),
    .i_gpio_sraw_cap_ovf           (w_gpio_sraw_cap_ovf),
    .o_hw_wdata_gpio_sraw_cap_ovf  (w_hw_wdata_gpio_sraw_cap_ovf),
    .o_hw_we_gpio_sraw_cap_ovf     (w_hw_we_gpio_sraw_cap_ovf),
    .i_gpio_sraw_cap_err           (w_gpio_sraw_cap_err),
    .o_hw_wdata_gpio_sraw_cap_err  (w_hw_wdata_gpio_sraw_cap_err),
    .o_hw_we_gpio_sraw_cap_err     (w_hw_we_gpio_sraw_cap_err),
    .i_gpio_sraw_pm0               (w_gpio_sraw_pm0),
    .o_hw_wdata_gpio_sraw_pm0      (w_hw_wdata_gpio_sraw_pm0),
    .o_hw_we_gpio_sraw_pm0         (w_hw_we_gpio_sraw_pm0),
    .i_gpio_sraw_pm1               (w_gpio_sraw_pm1),
    .o_hw_wdata_gpio_sraw_pm1      (w_hw_wdata_gpio_sraw_pm1),
    .o_hw_we_gpio_sraw_pm1         (w_hw_we_gpio_sraw_pm1),
    .i_gpio_sraw_lck_viol          (w_gpio_sraw_lck_viol),
    .o_hw_wdata_gpio_sraw_lck_viol (w_hw_wdata_gpio_sraw_lck_viol),
    .o_hw_we_gpio_sraw_lck_viol    (w_hw_we_gpio_sraw_lck_viol),
    .i_gpio_sraw_pd0_miss          (w_gpio_sraw_pd0_miss),
    .o_hw_wdata_gpio_sraw_pd0_miss (w_hw_wdata_gpio_sraw_pd0_miss),
    .o_hw_we_gpio_sraw_pd0_miss    (w_hw_we_gpio_sraw_pd0_miss),
    .i_gpio_sraw_pd1_miss          (w_gpio_sraw_pd1_miss),
    .o_hw_wdata_gpio_sraw_pd1_miss (w_hw_wdata_gpio_sraw_pd1_miss),
    .o_hw_we_gpio_sraw_pd1_miss    (w_hw_we_gpio_sraw_pd1_miss),
    .i_gpio_sraw_dout_mis          (w_gpio_sraw_dout_mis),
    .o_hw_wdata_gpio_sraw_dout_mis (w_hw_wdata_gpio_sraw_dout_mis),
    .o_hw_we_gpio_sraw_dout_mis    (w_hw_we_gpio_sraw_dout_mis),
    .i_gpio_sraw_safe              (w_gpio_sraw_safe),
    .o_hw_wdata_gpio_sraw_safe     (w_hw_wdata_gpio_sraw_safe),
    .o_hw_we_gpio_sraw_safe        (w_hw_we_gpio_sraw_safe),
    .i_gpio_sraw_ochk              (w_gpio_sraw_ochk),
    .o_hw_wdata_gpio_sraw_ochk     (w_hw_wdata_gpio_sraw_ochk),
    .o_hw_we_gpio_sraw_ochk        (w_hw_we_gpio_sraw_ochk),
    .i_gpio_sraw_par_err           (w_gpio_sraw_par_err),
    .o_hw_wdata_gpio_sraw_par_err  (w_hw_wdata_gpio_sraw_par_err),
    .o_hw_we_gpio_sraw_par_err     (w_hw_we_gpio_sraw_par_err),
    .i_gpio_sraw_cfg_err           (w_gpio_sraw_cfg_err),
    .o_hw_wdata_gpio_sraw_cfg_err  (w_hw_wdata_gpio_sraw_cfg_err),
    .o_hw_we_gpio_sraw_cfg_err     (w_hw_we_gpio_sraw_cfg_err),
    .i_gpio_sen_cap_ovf            (w_gpio_sen_cap_ovf),
    .i_gpio_sen_cap_err            (w_gpio_sen_cap_err),
    .i_gpio_sen_pm0                (w_gpio_sen_pm0),
    .i_gpio_sen_pm1                (w_gpio_sen_pm1),
    .i_gpio_sen_lck_viol           (w_gpio_sen_lck_viol),
    .i_gpio_sen_pd0_miss           (w_gpio_sen_pd0_miss),
    .i_gpio_sen_pd1_miss           (w_gpio_sen_pd1_miss),
    .i_gpio_sen_dout_mis           (w_gpio_sen_dout_mis),
    .i_gpio_sen_safe               (w_gpio_sen_safe),
    .i_gpio_sen_ochk               (w_gpio_sen_ochk),
    .i_gpio_sen_par_err            (w_gpio_sen_par_err),
    .i_gpio_sen_cfg_err            (w_gpio_sen_cfg_err),
    .i_gpio_sinj_cap_ovf           (w_gpio_sinj_cap_ovf),
    .i_gpio_sinj_cap_err           (w_gpio_sinj_cap_err),
    .i_gpio_sinj_pm0               (w_gpio_sinj_pm0),
    .i_gpio_sinj_pm1               (w_gpio_sinj_pm1),
    .i_gpio_sinj_lck_viol          (w_gpio_sinj_lck_viol),
    .i_gpio_sinj_pd0_miss          (w_gpio_sinj_pd0_miss),
    .i_gpio_sinj_pd1_miss          (w_gpio_sinj_pd1_miss),
    .i_gpio_sinj_dout_mis          (w_gpio_sinj_dout_mis),
    .i_gpio_sinj_safe              (w_gpio_sinj_safe),
    .i_gpio_sinj_ochk              (w_gpio_sinj_ochk),
    .i_gpio_sinj_par_err           (w_gpio_sinj_par_err),
    .i_gpio_sinj_cfg_err           (w_gpio_sinj_cfg_err),
    .o_gpio_ssts_cap_ovf           (w_gpio_ssts_cap_ovf),
    .o_gpio_ssts_cap_err           (w_gpio_ssts_cap_err),
    .o_gpio_ssts_pm0               (w_gpio_ssts_pm0),
    .o_gpio_ssts_pm1               (w_gpio_ssts_pm1),
    .o_gpio_ssts_lck_viol          (w_gpio_ssts_lck_viol),
    .o_gpio_ssts_pd0_miss          (w_gpio_ssts_pd0_miss),
    .o_gpio_ssts_pd1_miss          (w_gpio_ssts_pd1_miss),
    .o_gpio_ssts_dout_mis          (w_gpio_ssts_dout_mis),
    .o_gpio_ssts_safe              (w_gpio_ssts_safe),
    .o_gpio_ssts_ochk              (w_gpio_ssts_ochk),
    .o_gpio_ssts_par_err           (w_gpio_ssts_par_err),
    .o_gpio_ssts_cfg_err           (w_gpio_ssts_cfg_err),
    .i_gpio_cnt_en_en              (w_gpio_cnt_en_en),
    .i_gpio_cnt_fall_fall          (w_gpio_cnt_fall_fall),
    .i_gpio_cnt_both_both          (w_gpio_cnt_both_both),
    .o_gpio_wake_sts_pin           (w_gpio_wake_sts_pin),
    .i_gpio_wake_clr_clr           (w_gpio_wake_clr_clr),
    .o_hw_clr_gpio_wake_clr_clr    (w_hw_clr_gpio_wake_clr_clr),
    .i_gpio_evt_en_en              (w_gpio_evt_en_en),
    .i_gpio_pm_mask_0_mask         (w_gpio_pm_mask_0_mask),
    .i_gpio_pm_mask_1_mask         (w_gpio_pm_mask_1_mask),
    .i_gpio_pm_val_0_val           (w_gpio_pm_val_0_val),
    .i_gpio_pm_val_1_val           (w_gpio_pm_val_1_val),
    .i_gpio_pm_ctrl_0_en           (w_gpio_pm_ctrl_0_en),
    .i_gpio_pm_ctrl_0_any          (w_gpio_pm_ctrl_0_any),
    .i_gpio_pm_ctrl_1_en           (w_gpio_pm_ctrl_1_en),
    .i_gpio_pm_ctrl_1_any          (w_gpio_pm_ctrl_1_any),
    .o_gpio_pm_sts_m0              (w_gpio_pm_sts_m0),
    .o_gpio_pm_sts_m1              (w_gpio_pm_sts_m1),
    .i_gpio_lock_key_key           (w_gpio_lock_key_key),
    .o_hw_clr_gpio_lock_key_key    (w_hw_clr_gpio_lock_key_key),
    .i_gpio_lock_set_pin           (w_gpio_lock_set_pin),
    .o_hw_clr_gpio_lock_set_pin    (w_hw_clr_gpio_lock_set_pin),
    .o_gpio_lock_sts_pin           (w_gpio_lock_sts_pin),
    .i_gpio_dout_ctrl_en           (w_gpio_dout_ctrl_en),
    .i_gpio_dout_ctrl_trig         (w_gpio_dout_ctrl_trig),
    .i_gpio_dout_mask_mask         (w_gpio_dout_mask_mask),
    .i_gpio_dout_data_data         (w_gpio_dout_data_data),
    .o_hw_clr_gpio_dout_data_data  (w_hw_clr_gpio_dout_data_data),
    .i_gpio_pdma_ctrl_0_en         (w_gpio_pdma_ctrl_0_en),
    .i_gpio_pdma_ctrl_0_fall       (w_gpio_pdma_ctrl_0_fall),
    .i_gpio_pdma_ctrl_0_pin        (w_gpio_pdma_ctrl_0_pin),
    .i_gpio_pdma_ctrl_1_en         (w_gpio_pdma_ctrl_1_en),
    .i_gpio_pdma_ctrl_1_fall       (w_gpio_pdma_ctrl_1_fall),
    .i_gpio_pdma_ctrl_1_pin        (w_gpio_pdma_ctrl_1_pin),
    .i_gpio_alt_sel0_p0            (w_gpio_alt_sel0_p0),
    .o_hw_wdata_gpio_alt_sel0_p0   (w_hw_wdata_gpio_alt_sel0_p0),
    .o_hw_we_gpio_alt_sel0_p0      (w_hw_we_gpio_alt_sel0_p0),
    .i_gpio_alt_sel0_p1            (w_gpio_alt_sel0_p1),
    .o_hw_wdata_gpio_alt_sel0_p1   (w_hw_wdata_gpio_alt_sel0_p1),
    .o_hw_we_gpio_alt_sel0_p1      (w_hw_we_gpio_alt_sel0_p1),
    .i_gpio_alt_sel0_p2            (w_gpio_alt_sel0_p2),
    .o_hw_wdata_gpio_alt_sel0_p2   (w_hw_wdata_gpio_alt_sel0_p2),
    .o_hw_we_gpio_alt_sel0_p2      (w_hw_we_gpio_alt_sel0_p2),
    .i_gpio_alt_sel0_p3            (w_gpio_alt_sel0_p3),
    .o_hw_wdata_gpio_alt_sel0_p3   (w_hw_wdata_gpio_alt_sel0_p3),
    .o_hw_we_gpio_alt_sel0_p3      (w_hw_we_gpio_alt_sel0_p3),
    .i_gpio_alt_sel0_p4            (w_gpio_alt_sel0_p4),
    .o_hw_wdata_gpio_alt_sel0_p4   (w_hw_wdata_gpio_alt_sel0_p4),
    .o_hw_we_gpio_alt_sel0_p4      (w_hw_we_gpio_alt_sel0_p4),
    .i_gpio_alt_sel0_p5            (w_gpio_alt_sel0_p5),
    .o_hw_wdata_gpio_alt_sel0_p5   (w_hw_wdata_gpio_alt_sel0_p5),
    .o_hw_we_gpio_alt_sel0_p5      (w_hw_we_gpio_alt_sel0_p5),
    .i_gpio_alt_sel0_p6            (w_gpio_alt_sel0_p6),
    .o_hw_wdata_gpio_alt_sel0_p6   (w_hw_wdata_gpio_alt_sel0_p6),
    .o_hw_we_gpio_alt_sel0_p6      (w_hw_we_gpio_alt_sel0_p6),
    .i_gpio_alt_sel0_p7            (w_gpio_alt_sel0_p7),
    .o_hw_wdata_gpio_alt_sel0_p7   (w_hw_wdata_gpio_alt_sel0_p7),
    .o_hw_we_gpio_alt_sel0_p7      (w_hw_we_gpio_alt_sel0_p7),
    .i_gpio_alt_sel0_p8            (w_gpio_alt_sel0_p8),
    .o_hw_wdata_gpio_alt_sel0_p8   (w_hw_wdata_gpio_alt_sel0_p8),
    .o_hw_we_gpio_alt_sel0_p8      (w_hw_we_gpio_alt_sel0_p8),
    .i_gpio_alt_sel0_p9            (w_gpio_alt_sel0_p9),
    .o_hw_wdata_gpio_alt_sel0_p9   (w_hw_wdata_gpio_alt_sel0_p9),
    .o_hw_we_gpio_alt_sel0_p9      (w_hw_we_gpio_alt_sel0_p9),
    .i_gpio_alt_sel0_p10           (w_gpio_alt_sel0_p10),
    .o_hw_wdata_gpio_alt_sel0_p10  (w_hw_wdata_gpio_alt_sel0_p10),
    .o_hw_we_gpio_alt_sel0_p10     (w_hw_we_gpio_alt_sel0_p10),
    .i_gpio_alt_sel0_p11           (w_gpio_alt_sel0_p11),
    .o_hw_wdata_gpio_alt_sel0_p11  (w_hw_wdata_gpio_alt_sel0_p11),
    .o_hw_we_gpio_alt_sel0_p11     (w_hw_we_gpio_alt_sel0_p11),
    .i_gpio_alt_sel0_p12           (w_gpio_alt_sel0_p12),
    .o_hw_wdata_gpio_alt_sel0_p12  (w_hw_wdata_gpio_alt_sel0_p12),
    .o_hw_we_gpio_alt_sel0_p12     (w_hw_we_gpio_alt_sel0_p12),
    .i_gpio_alt_sel0_p13           (w_gpio_alt_sel0_p13),
    .o_hw_wdata_gpio_alt_sel0_p13  (w_hw_wdata_gpio_alt_sel0_p13),
    .o_hw_we_gpio_alt_sel0_p13     (w_hw_we_gpio_alt_sel0_p13),
    .i_gpio_alt_sel0_p14           (w_gpio_alt_sel0_p14),
    .o_hw_wdata_gpio_alt_sel0_p14  (w_hw_wdata_gpio_alt_sel0_p14),
    .o_hw_we_gpio_alt_sel0_p14     (w_hw_we_gpio_alt_sel0_p14),
    .i_gpio_alt_sel0_p15           (w_gpio_alt_sel0_p15),
    .o_hw_wdata_gpio_alt_sel0_p15  (w_hw_wdata_gpio_alt_sel0_p15),
    .o_hw_we_gpio_alt_sel0_p15     (w_hw_we_gpio_alt_sel0_p15),
    .i_gpio_alt_sel1_p16           (w_gpio_alt_sel1_p16),
    .o_hw_wdata_gpio_alt_sel1_p16  (w_hw_wdata_gpio_alt_sel1_p16),
    .o_hw_we_gpio_alt_sel1_p16     (w_hw_we_gpio_alt_sel1_p16),
    .i_gpio_alt_sel1_p17           (w_gpio_alt_sel1_p17),
    .o_hw_wdata_gpio_alt_sel1_p17  (w_hw_wdata_gpio_alt_sel1_p17),
    .o_hw_we_gpio_alt_sel1_p17     (w_hw_we_gpio_alt_sel1_p17),
    .i_gpio_alt_sel1_p18           (w_gpio_alt_sel1_p18),
    .o_hw_wdata_gpio_alt_sel1_p18  (w_hw_wdata_gpio_alt_sel1_p18),
    .o_hw_we_gpio_alt_sel1_p18     (w_hw_we_gpio_alt_sel1_p18),
    .i_gpio_alt_sel1_p19           (w_gpio_alt_sel1_p19),
    .o_hw_wdata_gpio_alt_sel1_p19  (w_hw_wdata_gpio_alt_sel1_p19),
    .o_hw_we_gpio_alt_sel1_p19     (w_hw_we_gpio_alt_sel1_p19),
    .i_gpio_alt_sel1_p20           (w_gpio_alt_sel1_p20),
    .o_hw_wdata_gpio_alt_sel1_p20  (w_hw_wdata_gpio_alt_sel1_p20),
    .o_hw_we_gpio_alt_sel1_p20     (w_hw_we_gpio_alt_sel1_p20),
    .i_gpio_alt_sel1_p21           (w_gpio_alt_sel1_p21),
    .o_hw_wdata_gpio_alt_sel1_p21  (w_hw_wdata_gpio_alt_sel1_p21),
    .o_hw_we_gpio_alt_sel1_p21     (w_hw_we_gpio_alt_sel1_p21),
    .i_gpio_alt_sel1_p22           (w_gpio_alt_sel1_p22),
    .o_hw_wdata_gpio_alt_sel1_p22  (w_hw_wdata_gpio_alt_sel1_p22),
    .o_hw_we_gpio_alt_sel1_p22     (w_hw_we_gpio_alt_sel1_p22),
    .i_gpio_alt_sel1_p23           (w_gpio_alt_sel1_p23),
    .o_hw_wdata_gpio_alt_sel1_p23  (w_hw_wdata_gpio_alt_sel1_p23),
    .o_hw_we_gpio_alt_sel1_p23     (w_hw_we_gpio_alt_sel1_p23),
    .i_gpio_alt_sel1_p24           (w_gpio_alt_sel1_p24),
    .o_hw_wdata_gpio_alt_sel1_p24  (w_hw_wdata_gpio_alt_sel1_p24),
    .o_hw_we_gpio_alt_sel1_p24     (w_hw_we_gpio_alt_sel1_p24),
    .i_gpio_alt_sel1_p25           (w_gpio_alt_sel1_p25),
    .o_hw_wdata_gpio_alt_sel1_p25  (w_hw_wdata_gpio_alt_sel1_p25),
    .o_hw_we_gpio_alt_sel1_p25     (w_hw_we_gpio_alt_sel1_p25),
    .i_gpio_alt_sel1_p26           (w_gpio_alt_sel1_p26),
    .o_hw_wdata_gpio_alt_sel1_p26  (w_hw_wdata_gpio_alt_sel1_p26),
    .o_hw_we_gpio_alt_sel1_p26     (w_hw_we_gpio_alt_sel1_p26),
    .i_gpio_alt_sel1_p27           (w_gpio_alt_sel1_p27),
    .o_hw_wdata_gpio_alt_sel1_p27  (w_hw_wdata_gpio_alt_sel1_p27),
    .o_hw_we_gpio_alt_sel1_p27     (w_hw_we_gpio_alt_sel1_p27),
    .i_gpio_alt_sel1_p28           (w_gpio_alt_sel1_p28),
    .o_hw_wdata_gpio_alt_sel1_p28  (w_hw_wdata_gpio_alt_sel1_p28),
    .o_hw_we_gpio_alt_sel1_p28     (w_hw_we_gpio_alt_sel1_p28),
    .i_gpio_alt_sel1_p29           (w_gpio_alt_sel1_p29),
    .o_hw_wdata_gpio_alt_sel1_p29  (w_hw_wdata_gpio_alt_sel1_p29),
    .o_hw_we_gpio_alt_sel1_p29     (w_hw_we_gpio_alt_sel1_p29),
    .i_gpio_alt_sel1_p30           (w_gpio_alt_sel1_p30),
    .o_hw_wdata_gpio_alt_sel1_p30  (w_hw_wdata_gpio_alt_sel1_p30),
    .o_hw_we_gpio_alt_sel1_p30     (w_hw_we_gpio_alt_sel1_p30),
    .i_gpio_alt_sel1_p31           (w_gpio_alt_sel1_p31),
    .o_hw_wdata_gpio_alt_sel1_p31  (w_hw_wdata_gpio_alt_sel1_p31),
    .o_hw_we_gpio_alt_sel1_p31     (w_hw_we_gpio_alt_sel1_p31),
    .i_gpio_safe_en_en             (w_gpio_safe_en_en),
    .o_hw_wdata_gpio_safe_en_en    (w_hw_wdata_gpio_safe_en_en),
    .o_hw_we_gpio_safe_en_en       (w_hw_we_gpio_safe_en_en),
    .i_gpio_safe_oe_oe             (w_gpio_safe_oe_oe),
    .o_hw_wdata_gpio_safe_oe_oe    (w_hw_wdata_gpio_safe_oe_oe),
    .o_hw_we_gpio_safe_oe_oe       (w_hw_we_gpio_safe_oe_oe),
    .i_gpio_safe_val_val           (w_gpio_safe_val_val),
    .o_hw_wdata_gpio_safe_val_val  (w_hw_wdata_gpio_safe_val_val),
    .o_hw_we_gpio_safe_val_val     (w_hw_we_gpio_safe_val_val),
    .i_gpio_ecnt_cnt               (w_gpio_ecnt_cnt),
    .o_hw_wdata_gpio_ecnt_cnt      (w_hw_wdata_gpio_ecnt_cnt),
    .o_hw_we_gpio_ecnt_cnt         (w_hw_we_gpio_ecnt_cnt)
  );

  // Parallel capture u_cap, present with PARA_CAP_EN = 1.
  if (PARA_CAP_EN == 32'd1) begin : gen_cap
    m_gpio_cap #(
      .PARA_PIN_NUM     (PARA_PIN_NUM),
      .PARA_CAP_W       (PARA_CAP_W),
      .PARA_CAP_DEPTH   (PARA_CAP_DEPTH),
      .PARA_CAP_LSB     (PARA_CAP_LSB),
      .PARA_SYNC_STAGES (PARA_SYNC_STAGES)
    ) u_cap (
      .i_clk_apb       (i_clk_apb),
      .i_rst_n_apb     (w_rst_n_apb),
      .i_cap_strb      (i_cap_strb),
      .i_cap_in        (w_in_apb),
      .i_cap_en        (w_gpio_cap_ctrl_en),
      .i_cap_rise      (w_gpio_cap_ctrl_rise),
      .i_cap_dly       (w_gpio_cap_ctrl_dly),
      .i_cap_pop       (w_gpio_cap_pop_pop),
      .i_reg_wr_en     (w_reg_wr_en),
      .i_reg_wr_addr   (w_reg_wr_addr),
      .o_cap_sts_req   (w_gpio_cap_sts_req),
      .o_cap_sts_empty (w_gpio_cap_sts_empty),
      .o_cap_sts_full  (w_gpio_cap_sts_full),
      .o_cap_sts_level (w_gpio_cap_sts_level),
      .o_cap_data      (w_gpio_cap_data_data),
      .o_cap_ovf       (w_cap_ovf),
      .o_cap_err       (w_cap_err),
      .o_dma_cap_req   (o_dma_cap_req),
      .i_dma_cap_ack   (i_dma_cap_ack)
    );
  end
  else begin : gen_no_cap
    // Capture removed: the capture registers read 0 and no request is raised.
    assign w_gpio_cap_sts_req   = 1'b0;
    assign w_gpio_cap_sts_empty = 1'b0;
    assign w_gpio_cap_sts_full  = 1'b0;
    assign w_gpio_cap_sts_level = '0;
    assign w_gpio_cap_data_data = '0;
    assign w_cap_ovf            = 1'b0;
    assign w_cap_err            = 1'b0;
    assign o_dma_cap_req        = 1'b0;
  end

  // Pad-side logic u_pad.
  m_gpio_pad #(
    .PARA_PIN_NUM     (PARA_PIN_NUM),
    .PARA_ALT_NUM     (PARA_ALT_NUM),
    .PARA_ALT_BOOT_LO (PARA_ALT_BOOT_LO),
    .PARA_ALT_BOOT_HI (PARA_ALT_BOOT_HI),
    .PARA_SAFE_EN     (PARA_SAFE_EN),
    .PARA_OCHK_EN     (PARA_OCHK_EN),
    .PARA_CFG_CHK_EN  (PARA_CFG_CHK_EN),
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
    .i_alt_idle      (w_gpio_alt_idle_idle[PARA_PIN_NUM-1:0]),
    .o_alt0_in       (o_alt0_in),
    .o_alt1_in       (o_alt1_in),
    .i_pad_in        (i_pad_in),
    .i_pad_sync      (w_pad_sync),
    .i_safe_req      (i_safe_req),
    .i_safe_en       (w_safe_en),
    .i_safe_oe       (w_safe_oe),
    .i_safe_val      (w_safe_val),
    .i_safe_latch    (w_gpio_safe_ctrl_latch),
    .i_safe_rel_we   (w_safe_rel_we),
    .o_safe_req_s    (w_safe_req_s),
    .o_safe_hold     (w_safe_hold),
    .o_safe_evt      (w_safe_evt),
    .i_ochk_en       (w_gpio_ochk_en_en[PARA_PIN_NUM-1:0]),
    .i_ochk_presc    (w_gpio_ochk_cfg_presc),
    .i_ochk_len      (w_gpio_ochk_cfg_len),
    .o_ochk_set      (w_ochk_set),
    .o_ochk_evt      (w_ochk_evt),
    .i_cchk_en       (w_gpio_cchk_ctrl_en),
    .i_cchk_inj      (w_gpio_cchk_ctrl_inj),
    .i_reg_oe        (w_gpio_oe_oe[PARA_PIN_NUM-1:0]),
    .i_reg_od        (w_gpio_od_od[PARA_PIN_NUM-1:0]),
    .i_reg_safe_en   (w_gpio_safe_en_en[PARA_PIN_NUM-1:0]),
    .i_reg_safe_oe   (w_gpio_safe_oe_oe[PARA_PIN_NUM-1:0]),
    .i_reg_safe_val  (w_gpio_safe_val_val[PARA_PIN_NUM-1:0]),
    .i_reg_safe_ctrl (w_gpio_safe_ctrl_latch),
    .i_cfg_upd       (w_cfg_upd),
    .o_cfg_err_evt   (w_cfg_err_evt),
    .o_pad_out       (o_pad_out),
    .o_pad_oe        (o_pad_oe)
  );

endmodule
