/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-28
 * Description  : GPIO 2.0 register-clock control (spec M02): GPIO pad flops with open drain,
 *                atomic and masked output writes, boot load, FSM lock with lock copies and
 *                restore, readback, event detection, pin and system interrupts, edge counters,
 *                pattern match, output and pin DMA requesters, wake clear request and the
 *                configuration update events for the configuration check of u_pad.
 *                Write-only fields are read one cycle after the write event of u_csr, when they
 *                hold the written value (ASM-003); their hardware clears are tied to 0.
 *                Deviation: the readback has no separate direct-sample flop; the direct path
 *                loads the pad level into reg_in in one cycle (REQ-FUNC-004 latency 1).
 */
`timescale 1ns/1ps

module m_gpio_ctrl #(
  // Parameter Description: number of GPIO pins.
  // Parameter values: 1 to 32; default is 8.
  // Parameter unit: count
  parameter logic [31:0] PARA_PIN_NUM = 8,
  // Parameter Description: edge counters present (FEAT-008).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CNT_EN = 1,
  // Parameter Description: event outputs present (FEAT-011).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EVT_EN = 1,
  // Parameter Description: number of pattern-match units (FEAT-012).
  // Parameter values: 0 to 2; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_PM_NUM = 2,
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
  // Parameter Description: wake-up detector present (FEAT-010).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_WAKE_EN = 1,
  // Parameter Description: parallel capture present (FEAT-013).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CAP_EN = 1,
  // Parameter Description: pins with interrupt logic, bit i for pin i (FEAT-019).
  // Parameter values: any 32-bit vector; default all pins.
  // Parameter unit: none
  parameter logic [31:0] PARA_IRQ_PINS = 32'hFFFF_FFFF,
  // Parameter Description: pins with an edge counter incrementer, bit i for pin i (FEAT-019).
  // Parameter values: any 32-bit vector; default all pins.
  // Parameter unit: none
  parameter logic [31:0] PARA_CNT_PINS = 32'hFFFF_FFFF,
  // Parameter Description: boot value of gpio_oe and reset value of the pad enable flops.
  // Parameter values: any 32-bit vector; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_OE_BOOT = 0,
  // Parameter Description: boot value of gpio_out and reset value of the pad data flops.
  // Parameter values: any 32-bit vector; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_OUT_BOOT = 0,
  // Parameter Description: boot value of gpio_od.
  // Parameter values: any 32-bit vector; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_OD_BOOT = 0,
  // Parameter Description: boot value of gpio_alt_sel0 (pins 0 to 15, 2 bits per pin).
  // Parameter values: any 32-bit vector; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ALT_BOOT_LO = 0,
  // Parameter Description: boot value of gpio_alt_sel1 (pins 16 to 31, 2 bits per pin).
  // Parameter values: any 32-bit vector; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ALT_BOOT_HI = 0,
  // Parameter Description: number of alternate functions per pin (FEAT-017).
  // Parameter values: 0 to 2; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_ALT_NUM = 2,
  // Parameter Description: safe-state override present (FEAT-020).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_SAFE_EN = 1,
  // Parameter Description: output loopback check present (FEAT-021).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_OCHK_EN = 1,
  // Parameter Description: APB interface parity present (FEAT-022).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_APB_PAR_EN = 1,
  // Parameter Description: configuration integrity check present (FEAT-023).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CFG_CHK_EN = 1,
  // Parameter Description: safety level: no added mechanism, ASIL B or ASIL D.
  // Parameter values: 0, 1 (ASIL B) or 2 (ASIL D); default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ASIL_TARGET = 0,
  localparam logic [31:0] LPARA_PIN_MASK = (PARA_PIN_NUM >= 32'd32) ? 32'hFFFF_FFFF
                                         : ((32'd1 << PARA_PIN_NUM) - 32'd1),
  localparam logic [31:0] LPARA_IRQ_PINS = PARA_IRQ_PINS & LPARA_PIN_MASK,
  localparam logic [31:0] LPARA_CNT_PINS = PARA_CNT_PINS & LPARA_PIN_MASK,
  localparam logic [31:0] LPARA_SYS_NUM = 12,
  localparam logic [31:0] LPARA_SYS_PRES = {20'd0,
                                            PARA_CFG_CHK_EN == 32'd1,
                                            PARA_APB_PAR_EN == 32'd1,
                                            PARA_OCHK_EN == 32'd1,
                                            PARA_SAFE_EN == 32'd1,
                                            PARA_DOUT_EN == 32'd1,
                                            PARA_PDMA_NUM >= 32'd2,
                                            PARA_PDMA_NUM >= 32'd1,
                                            PARA_LOCK_EN == 32'd1,
                                            PARA_PM_NUM >= 32'd2,
                                            PARA_PM_NUM >= 32'd1,
                                            PARA_CAP_EN == 32'd1,
                                            PARA_CAP_EN == 32'd1},
  localparam logic [31:0] LPARA_LOCK_KEY = 32'hC0DE_5AFE,
  localparam logic [31:0] LPARA_SFTY_KEY = 32'h5AFE_C0DE,
  localparam logic [31:0] LPARA_DET_NUM = 12,
  localparam logic [31:0] LPARA_ADR_OE = 32'h0000_0010,
  localparam logic [31:0] LPARA_ADR_OUT_SET = 32'h0000_0018,
  localparam logic [31:0] LPARA_ADR_OUT_CLR = 32'h0000_001C,
  localparam logic [31:0] LPARA_ADR_OUT_TGL = 32'h0000_0020,
  localparam logic [31:0] LPARA_ADR_OD = 32'h0000_0024,
  localparam logic [31:0] LPARA_ADR_WAKE_CLR = 32'h0000_00B0,
  localparam logic [31:0] LPARA_ADR_LOCK_KEY = 32'h0000_00F0,
  localparam logic [31:0] LPARA_ADR_LOCK_SET = 32'h0000_00F4,
  localparam logic [31:0] LPARA_ADR_DOUT_DATA = 32'h0000_0118,
  localparam logic [31:0] LPARA_ADR_ALT_SEL0 = 32'h0000_0130,
  localparam logic [31:0] LPARA_ADR_ALT_SEL1 = 32'h0000_0134,
  localparam logic [31:0] LPARA_ADR_SAFE_EN = 32'h0000_0140,
  localparam logic [31:0] LPARA_ADR_SAFE_OE = 32'h0000_0144,
  localparam logic [31:0] LPARA_ADR_SAFE_VAL = 32'h0000_0148,
  localparam logic [31:0] LPARA_ADR_SAFE_CTRL = 32'h0000_014C,
  localparam logic [31:0] LPARA_ADR_SFTY_PIN = 32'h0000_0190,
  localparam logic [31:0] LPARA_ADR_SFTY_CLR = 32'h0000_0198,
  localparam logic [31:0] LPARA_ADR_SFTY_KEY = 32'h0000_019C,
  localparam logic [31:0] LPARA_ADR_SFTY_INJ = 32'h0000_01A0,
  localparam logic [31:0] LPARA_PM_UNITS = 2,
  localparam logic [31:0] LPARA_PDMA_UNITS = 2
) (
  // Clock and reset
  input  wire                           i_clk_apb,
  input  wire                           i_rst_n_apb,

  // Pad levels for readback: direct (a flop of u_pad at a safety level) and synchronized
  input  wire  [PARA_PIN_NUM-1:0]       i_pad_dir,
  input  wire  [PARA_PIN_NUM-1:0]       i_pad_sync,

  // Synchronized levels of the always-on domain and the wake clear handshake
  input  wire  [PARA_PIN_NUM-1:0]       i_lvl_sync,
  input  wire                           i_vld_sync,
  input  wire  [PARA_PIN_NUM-1:0]       i_wake_sync,
  input  wire                           i_ack_sync,
  input  wire                           i_rdy_sync,
  output logic                          o_clr_req_tgl,
  output logic [PARA_PIN_NUM-1:0]       o_clr_mask,

  // Safety registers: fields of u_csr, watched pins, clear and injection pulses per detector
  input  wire  [31:0]                   i_gpio_sfty_pin_pin,
  output logic [31:0]                   o_hw_wdata_gpio_sfty_pin_pin,
  output logic                          o_hw_we_gpio_sfty_pin_pin,
  input  wire  [LPARA_DET_NUM-1:0]      i_gpio_sfty_clr_clr,
  input  wire  [31:0]                   i_gpio_sfty_key_key,
  input  wire  [3:0]                    i_gpio_sfty_inj_det,
  output logic                          o_hw_clr_gpio_sfty_clr_clr,
  output logic                          o_hw_clr_gpio_sfty_key_key,
  output logic                          o_hw_clr_gpio_sfty_inj_det,
  output logic [PARA_PIN_NUM-1:0]       o_sfty_pin,
  output logic [LPARA_DET_NUM-1:0]      o_sfty_clr,
  output logic [LPARA_DET_NUM-1:0]      o_sfty_inj,

  // Readback levels and capture events
  output logic [PARA_PIN_NUM-1:0]       o_in_apb,
  input  wire                           i_cap_ovf,
  input  wire                           i_cap_err,

  // Pad values, selection and safe settings to u_pad
  output logic [PARA_PIN_NUM-1:0]       o_gpio_out,
  output logic [PARA_PIN_NUM-1:0]       o_gpio_oe,
  output logic [2*PARA_PIN_NUM-1:0]     o_alt_sel_nxt,
  output logic [PARA_PIN_NUM-1:0]       o_safe_en,
  output logic [PARA_PIN_NUM-1:0]       o_safe_oe,
  output logic [PARA_PIN_NUM-1:0]       o_safe_val,
  output logic [7:0]                    o_cfg_upd,

  // Synchronized safe request, and safety events
  input  wire                           i_safe_req_s,
  input  wire                           i_ochk_evt,
  input  wire                           i_cfg_err_evt,
  input  wire                           i_par_err_evt,

  // Interrupts and event outputs
  output logic                          o_int_gpio,
  output logic [PARA_PIN_NUM-1:0]       o_int_pin,
  output logic                          o_int_sys,
  output logic [PARA_PIN_NUM-1:0]       o_evt_pin,

  // DMA handshakes
  input  wire                           i_dout_trig,
  output logic                          o_dma_out_req,
  input  wire                           i_dma_out_ack,
  output logic [1:0]                    o_dma_pin_req,
  input  wire  [1:0]                    i_dma_pin_ack,

  // Register events of u_csr
  input  wire                           i_reg_rd_en,
  input  wire                           i_reg_wr_en,
  input  wire  [15:0]                   i_reg_wr_addr,

  // Register gpio_oe
  input  wire  [31:0]                   i_gpio_oe_oe,
  output logic [31:0]                   o_hw_wdata_gpio_oe_oe,
  output logic                          o_hw_we_gpio_oe_oe,

  // Register gpio_out
  input  wire  [31:0]                   i_gpio_out_out,
  output logic [31:0]                   o_hw_wdata_gpio_out_out,
  output logic                          o_hw_we_gpio_out_out,

  // Register gpio_out_set
  input  wire  [31:0]                   i_gpio_out_set_set,
  output logic                          o_hw_clr_gpio_out_set_set,

  // Register gpio_out_clr
  input  wire  [31:0]                   i_gpio_out_clr_clr,
  output logic                          o_hw_clr_gpio_out_clr_clr,

  // Register gpio_out_tgl
  input  wire  [31:0]                   i_gpio_out_tgl_tgl,
  output logic                          o_hw_clr_gpio_out_tgl_tgl,

  // Register gpio_od
  input  wire  [31:0]                   i_gpio_od_od,
  output logic [31:0]                   o_hw_wdata_gpio_od_od,
  output logic                          o_hw_we_gpio_od_od,

  // Register gpio_in
  output logic [31:0]                   o_gpio_in_in,

  // Register gpio_sync_en
  input  wire  [31:0]                   i_gpio_sync_en_sync,

  // Register gpio_irq_raw
  input  wire                           i_gpio_irq_raw_p0,
  output logic                          o_hw_wdata_gpio_irq_raw_p0,
  output logic                          o_hw_we_gpio_irq_raw_p0,
  input  wire                           i_gpio_irq_raw_p1,
  output logic                          o_hw_wdata_gpio_irq_raw_p1,
  output logic                          o_hw_we_gpio_irq_raw_p1,
  input  wire                           i_gpio_irq_raw_p2,
  output logic                          o_hw_wdata_gpio_irq_raw_p2,
  output logic                          o_hw_we_gpio_irq_raw_p2,
  input  wire                           i_gpio_irq_raw_p3,
  output logic                          o_hw_wdata_gpio_irq_raw_p3,
  output logic                          o_hw_we_gpio_irq_raw_p3,
  input  wire                           i_gpio_irq_raw_p4,
  output logic                          o_hw_wdata_gpio_irq_raw_p4,
  output logic                          o_hw_we_gpio_irq_raw_p4,
  input  wire                           i_gpio_irq_raw_p5,
  output logic                          o_hw_wdata_gpio_irq_raw_p5,
  output logic                          o_hw_we_gpio_irq_raw_p5,
  input  wire                           i_gpio_irq_raw_p6,
  output logic                          o_hw_wdata_gpio_irq_raw_p6,
  output logic                          o_hw_we_gpio_irq_raw_p6,
  input  wire                           i_gpio_irq_raw_p7,
  output logic                          o_hw_wdata_gpio_irq_raw_p7,
  output logic                          o_hw_we_gpio_irq_raw_p7,
  input  wire                           i_gpio_irq_raw_p8,
  output logic                          o_hw_wdata_gpio_irq_raw_p8,
  output logic                          o_hw_we_gpio_irq_raw_p8,
  input  wire                           i_gpio_irq_raw_p9,
  output logic                          o_hw_wdata_gpio_irq_raw_p9,
  output logic                          o_hw_we_gpio_irq_raw_p9,
  input  wire                           i_gpio_irq_raw_p10,
  output logic                          o_hw_wdata_gpio_irq_raw_p10,
  output logic                          o_hw_we_gpio_irq_raw_p10,
  input  wire                           i_gpio_irq_raw_p11,
  output logic                          o_hw_wdata_gpio_irq_raw_p11,
  output logic                          o_hw_we_gpio_irq_raw_p11,
  input  wire                           i_gpio_irq_raw_p12,
  output logic                          o_hw_wdata_gpio_irq_raw_p12,
  output logic                          o_hw_we_gpio_irq_raw_p12,
  input  wire                           i_gpio_irq_raw_p13,
  output logic                          o_hw_wdata_gpio_irq_raw_p13,
  output logic                          o_hw_we_gpio_irq_raw_p13,
  input  wire                           i_gpio_irq_raw_p14,
  output logic                          o_hw_wdata_gpio_irq_raw_p14,
  output logic                          o_hw_we_gpio_irq_raw_p14,
  input  wire                           i_gpio_irq_raw_p15,
  output logic                          o_hw_wdata_gpio_irq_raw_p15,
  output logic                          o_hw_we_gpio_irq_raw_p15,
  input  wire                           i_gpio_irq_raw_p16,
  output logic                          o_hw_wdata_gpio_irq_raw_p16,
  output logic                          o_hw_we_gpio_irq_raw_p16,
  input  wire                           i_gpio_irq_raw_p17,
  output logic                          o_hw_wdata_gpio_irq_raw_p17,
  output logic                          o_hw_we_gpio_irq_raw_p17,
  input  wire                           i_gpio_irq_raw_p18,
  output logic                          o_hw_wdata_gpio_irq_raw_p18,
  output logic                          o_hw_we_gpio_irq_raw_p18,
  input  wire                           i_gpio_irq_raw_p19,
  output logic                          o_hw_wdata_gpio_irq_raw_p19,
  output logic                          o_hw_we_gpio_irq_raw_p19,
  input  wire                           i_gpio_irq_raw_p20,
  output logic                          o_hw_wdata_gpio_irq_raw_p20,
  output logic                          o_hw_we_gpio_irq_raw_p20,
  input  wire                           i_gpio_irq_raw_p21,
  output logic                          o_hw_wdata_gpio_irq_raw_p21,
  output logic                          o_hw_we_gpio_irq_raw_p21,
  input  wire                           i_gpio_irq_raw_p22,
  output logic                          o_hw_wdata_gpio_irq_raw_p22,
  output logic                          o_hw_we_gpio_irq_raw_p22,
  input  wire                           i_gpio_irq_raw_p23,
  output logic                          o_hw_wdata_gpio_irq_raw_p23,
  output logic                          o_hw_we_gpio_irq_raw_p23,
  input  wire                           i_gpio_irq_raw_p24,
  output logic                          o_hw_wdata_gpio_irq_raw_p24,
  output logic                          o_hw_we_gpio_irq_raw_p24,
  input  wire                           i_gpio_irq_raw_p25,
  output logic                          o_hw_wdata_gpio_irq_raw_p25,
  output logic                          o_hw_we_gpio_irq_raw_p25,
  input  wire                           i_gpio_irq_raw_p26,
  output logic                          o_hw_wdata_gpio_irq_raw_p26,
  output logic                          o_hw_we_gpio_irq_raw_p26,
  input  wire                           i_gpio_irq_raw_p27,
  output logic                          o_hw_wdata_gpio_irq_raw_p27,
  output logic                          o_hw_we_gpio_irq_raw_p27,
  input  wire                           i_gpio_irq_raw_p28,
  output logic                          o_hw_wdata_gpio_irq_raw_p28,
  output logic                          o_hw_we_gpio_irq_raw_p28,
  input  wire                           i_gpio_irq_raw_p29,
  output logic                          o_hw_wdata_gpio_irq_raw_p29,
  output logic                          o_hw_we_gpio_irq_raw_p29,
  input  wire                           i_gpio_irq_raw_p30,
  output logic                          o_hw_wdata_gpio_irq_raw_p30,
  output logic                          o_hw_we_gpio_irq_raw_p30,
  input  wire                           i_gpio_irq_raw_p31,
  output logic                          o_hw_wdata_gpio_irq_raw_p31,
  output logic                          o_hw_we_gpio_irq_raw_p31,

  // Register gpio_irq_en
  input  wire                           i_gpio_irq_en_p0,
  input  wire                           i_gpio_irq_en_p1,
  input  wire                           i_gpio_irq_en_p2,
  input  wire                           i_gpio_irq_en_p3,
  input  wire                           i_gpio_irq_en_p4,
  input  wire                           i_gpio_irq_en_p5,
  input  wire                           i_gpio_irq_en_p6,
  input  wire                           i_gpio_irq_en_p7,
  input  wire                           i_gpio_irq_en_p8,
  input  wire                           i_gpio_irq_en_p9,
  input  wire                           i_gpio_irq_en_p10,
  input  wire                           i_gpio_irq_en_p11,
  input  wire                           i_gpio_irq_en_p12,
  input  wire                           i_gpio_irq_en_p13,
  input  wire                           i_gpio_irq_en_p14,
  input  wire                           i_gpio_irq_en_p15,
  input  wire                           i_gpio_irq_en_p16,
  input  wire                           i_gpio_irq_en_p17,
  input  wire                           i_gpio_irq_en_p18,
  input  wire                           i_gpio_irq_en_p19,
  input  wire                           i_gpio_irq_en_p20,
  input  wire                           i_gpio_irq_en_p21,
  input  wire                           i_gpio_irq_en_p22,
  input  wire                           i_gpio_irq_en_p23,
  input  wire                           i_gpio_irq_en_p24,
  input  wire                           i_gpio_irq_en_p25,
  input  wire                           i_gpio_irq_en_p26,
  input  wire                           i_gpio_irq_en_p27,
  input  wire                           i_gpio_irq_en_p28,
  input  wire                           i_gpio_irq_en_p29,
  input  wire                           i_gpio_irq_en_p30,
  input  wire                           i_gpio_irq_en_p31,

  // Register gpio_irq_inj
  input  wire                           i_gpio_irq_inj_p0,
  input  wire                           i_gpio_irq_inj_p1,
  input  wire                           i_gpio_irq_inj_p2,
  input  wire                           i_gpio_irq_inj_p3,
  input  wire                           i_gpio_irq_inj_p4,
  input  wire                           i_gpio_irq_inj_p5,
  input  wire                           i_gpio_irq_inj_p6,
  input  wire                           i_gpio_irq_inj_p7,
  input  wire                           i_gpio_irq_inj_p8,
  input  wire                           i_gpio_irq_inj_p9,
  input  wire                           i_gpio_irq_inj_p10,
  input  wire                           i_gpio_irq_inj_p11,
  input  wire                           i_gpio_irq_inj_p12,
  input  wire                           i_gpio_irq_inj_p13,
  input  wire                           i_gpio_irq_inj_p14,
  input  wire                           i_gpio_irq_inj_p15,
  input  wire                           i_gpio_irq_inj_p16,
  input  wire                           i_gpio_irq_inj_p17,
  input  wire                           i_gpio_irq_inj_p18,
  input  wire                           i_gpio_irq_inj_p19,
  input  wire                           i_gpio_irq_inj_p20,
  input  wire                           i_gpio_irq_inj_p21,
  input  wire                           i_gpio_irq_inj_p22,
  input  wire                           i_gpio_irq_inj_p23,
  input  wire                           i_gpio_irq_inj_p24,
  input  wire                           i_gpio_irq_inj_p25,
  input  wire                           i_gpio_irq_inj_p26,
  input  wire                           i_gpio_irq_inj_p27,
  input  wire                           i_gpio_irq_inj_p28,
  input  wire                           i_gpio_irq_inj_p29,
  input  wire                           i_gpio_irq_inj_p30,
  input  wire                           i_gpio_irq_inj_p31,

  // Register gpio_irq_sts
  output logic                          o_gpio_irq_sts_p0,
  output logic                          o_gpio_irq_sts_p1,
  output logic                          o_gpio_irq_sts_p2,
  output logic                          o_gpio_irq_sts_p3,
  output logic                          o_gpio_irq_sts_p4,
  output logic                          o_gpio_irq_sts_p5,
  output logic                          o_gpio_irq_sts_p6,
  output logic                          o_gpio_irq_sts_p7,
  output logic                          o_gpio_irq_sts_p8,
  output logic                          o_gpio_irq_sts_p9,
  output logic                          o_gpio_irq_sts_p10,
  output logic                          o_gpio_irq_sts_p11,
  output logic                          o_gpio_irq_sts_p12,
  output logic                          o_gpio_irq_sts_p13,
  output logic                          o_gpio_irq_sts_p14,
  output logic                          o_gpio_irq_sts_p15,
  output logic                          o_gpio_irq_sts_p16,
  output logic                          o_gpio_irq_sts_p17,
  output logic                          o_gpio_irq_sts_p18,
  output logic                          o_gpio_irq_sts_p19,
  output logic                          o_gpio_irq_sts_p20,
  output logic                          o_gpio_irq_sts_p21,
  output logic                          o_gpio_irq_sts_p22,
  output logic                          o_gpio_irq_sts_p23,
  output logic                          o_gpio_irq_sts_p24,
  output logic                          o_gpio_irq_sts_p25,
  output logic                          o_gpio_irq_sts_p26,
  output logic                          o_gpio_irq_sts_p27,
  output logic                          o_gpio_irq_sts_p28,
  output logic                          o_gpio_irq_sts_p29,
  output logic                          o_gpio_irq_sts_p30,
  output logic                          o_gpio_irq_sts_p31,

  // Register gpio_det_en
  input  wire  [31:0]                   i_gpio_det_en_det,

  // Register gpio_int_lvl
  input  wire  [31:0]                   i_gpio_int_lvl_lvl,

  // Register gpio_int_pol
  input  wire  [31:0]                   i_gpio_int_pol_pol,

  // Register gpio_int_both
  input  wire  [31:0]                   i_gpio_int_both_both,

  // Register gpio_sraw
  input  wire                           i_gpio_sraw_cap_ovf,
  output logic                          o_hw_wdata_gpio_sraw_cap_ovf,
  output logic                          o_hw_we_gpio_sraw_cap_ovf,
  input  wire                           i_gpio_sraw_cap_err,
  output logic                          o_hw_wdata_gpio_sraw_cap_err,
  output logic                          o_hw_we_gpio_sraw_cap_err,
  input  wire                           i_gpio_sraw_pm0,
  output logic                          o_hw_wdata_gpio_sraw_pm0,
  output logic                          o_hw_we_gpio_sraw_pm0,
  input  wire                           i_gpio_sraw_pm1,
  output logic                          o_hw_wdata_gpio_sraw_pm1,
  output logic                          o_hw_we_gpio_sraw_pm1,
  input  wire                           i_gpio_sraw_lck_viol,
  output logic                          o_hw_wdata_gpio_sraw_lck_viol,
  output logic                          o_hw_we_gpio_sraw_lck_viol,
  input  wire                           i_gpio_sraw_pd0_miss,
  output logic                          o_hw_wdata_gpio_sraw_pd0_miss,
  output logic                          o_hw_we_gpio_sraw_pd0_miss,
  input  wire                           i_gpio_sraw_pd1_miss,
  output logic                          o_hw_wdata_gpio_sraw_pd1_miss,
  output logic                          o_hw_we_gpio_sraw_pd1_miss,
  input  wire                           i_gpio_sraw_dout_mis,
  output logic                          o_hw_wdata_gpio_sraw_dout_mis,
  output logic                          o_hw_we_gpio_sraw_dout_mis,
  input  wire                           i_gpio_sraw_safe,
  output logic                          o_hw_wdata_gpio_sraw_safe,
  output logic                          o_hw_we_gpio_sraw_safe,
  input  wire                           i_gpio_sraw_ochk,
  output logic                          o_hw_wdata_gpio_sraw_ochk,
  output logic                          o_hw_we_gpio_sraw_ochk,
  input  wire                           i_gpio_sraw_par_err,
  output logic                          o_hw_wdata_gpio_sraw_par_err,
  output logic                          o_hw_we_gpio_sraw_par_err,
  input  wire                           i_gpio_sraw_cfg_err,
  output logic                          o_hw_wdata_gpio_sraw_cfg_err,
  output logic                          o_hw_we_gpio_sraw_cfg_err,

  // Register gpio_sen
  input  wire                           i_gpio_sen_cap_ovf,
  input  wire                           i_gpio_sen_cap_err,
  input  wire                           i_gpio_sen_pm0,
  input  wire                           i_gpio_sen_pm1,
  input  wire                           i_gpio_sen_lck_viol,
  input  wire                           i_gpio_sen_pd0_miss,
  input  wire                           i_gpio_sen_pd1_miss,
  input  wire                           i_gpio_sen_dout_mis,
  input  wire                           i_gpio_sen_safe,
  input  wire                           i_gpio_sen_ochk,
  input  wire                           i_gpio_sen_par_err,
  input  wire                           i_gpio_sen_cfg_err,

  // Register gpio_sinj
  input  wire                           i_gpio_sinj_cap_ovf,
  input  wire                           i_gpio_sinj_cap_err,
  input  wire                           i_gpio_sinj_pm0,
  input  wire                           i_gpio_sinj_pm1,
  input  wire                           i_gpio_sinj_lck_viol,
  input  wire                           i_gpio_sinj_pd0_miss,
  input  wire                           i_gpio_sinj_pd1_miss,
  input  wire                           i_gpio_sinj_dout_mis,
  input  wire                           i_gpio_sinj_safe,
  input  wire                           i_gpio_sinj_ochk,
  input  wire                           i_gpio_sinj_par_err,
  input  wire                           i_gpio_sinj_cfg_err,

  // Register gpio_ssts
  output logic                          o_gpio_ssts_cap_ovf,
  output logic                          o_gpio_ssts_cap_err,
  output logic                          o_gpio_ssts_pm0,
  output logic                          o_gpio_ssts_pm1,
  output logic                          o_gpio_ssts_lck_viol,
  output logic                          o_gpio_ssts_pd0_miss,
  output logic                          o_gpio_ssts_pd1_miss,
  output logic                          o_gpio_ssts_dout_mis,
  output logic                          o_gpio_ssts_safe,
  output logic                          o_gpio_ssts_ochk,
  output logic                          o_gpio_ssts_par_err,
  output logic                          o_gpio_ssts_cfg_err,

  // Register gpio_cnt_en
  input  wire  [31:0]                   i_gpio_cnt_en_en,

  // Register gpio_cnt_fall
  input  wire  [31:0]                   i_gpio_cnt_fall_fall,

  // Register gpio_cnt_both
  input  wire  [31:0]                   i_gpio_cnt_both_both,

  // Register gpio_wake_sts
  output logic [31:0]                   o_gpio_wake_sts_pin,

  // Register gpio_wake_clr
  input  wire  [31:0]                   i_gpio_wake_clr_clr,
  output logic                          o_hw_clr_gpio_wake_clr_clr,

  // Register gpio_evt_en
  input  wire  [31:0]                   i_gpio_evt_en_en,

  // Register gpio_pm_mask
  input  wire  [31:0]                   i_gpio_pm_mask_0_mask,
  input  wire  [31:0]                   i_gpio_pm_mask_1_mask,

  // Register gpio_pm_val
  input  wire  [31:0]                   i_gpio_pm_val_0_val,
  input  wire  [31:0]                   i_gpio_pm_val_1_val,

  // Register gpio_pm_ctrl
  input  wire                           i_gpio_pm_ctrl_0_en,
  input  wire                           i_gpio_pm_ctrl_0_any,
  input  wire                           i_gpio_pm_ctrl_1_en,
  input  wire                           i_gpio_pm_ctrl_1_any,

  // Register gpio_pm_sts
  output logic                          o_gpio_pm_sts_m0,
  output logic                          o_gpio_pm_sts_m1,

  // Register gpio_lock_key
  input  wire  [31:0]                   i_gpio_lock_key_key,
  output logic                          o_hw_clr_gpio_lock_key_key,

  // Register gpio_lock_set
  input  wire  [31:0]                   i_gpio_lock_set_pin,
  output logic                          o_hw_clr_gpio_lock_set_pin,

  // Register gpio_lock_sts
  output logic [31:0]                   o_gpio_lock_sts_pin,

  // Register gpio_dout_ctrl
  input  wire                           i_gpio_dout_ctrl_en,
  input  wire                           i_gpio_dout_ctrl_trig,

  // Register gpio_dout_mask
  input  wire  [31:0]                   i_gpio_dout_mask_mask,

  // Register gpio_dout_data
  input  wire  [31:0]                   i_gpio_dout_data_data,
  output logic                          o_hw_clr_gpio_dout_data_data,

  // Register gpio_pdma_ctrl
  input  wire                           i_gpio_pdma_ctrl_0_en,
  input  wire                           i_gpio_pdma_ctrl_0_fall,
  input  wire  [4:0]                    i_gpio_pdma_ctrl_0_pin,
  input  wire                           i_gpio_pdma_ctrl_1_en,
  input  wire                           i_gpio_pdma_ctrl_1_fall,
  input  wire  [4:0]                    i_gpio_pdma_ctrl_1_pin,

  // Register gpio_alt_sel0
  input  wire  [1:0]                    i_gpio_alt_sel0_p0,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p0,
  output logic                          o_hw_we_gpio_alt_sel0_p0,
  input  wire  [1:0]                    i_gpio_alt_sel0_p1,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p1,
  output logic                          o_hw_we_gpio_alt_sel0_p1,
  input  wire  [1:0]                    i_gpio_alt_sel0_p2,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p2,
  output logic                          o_hw_we_gpio_alt_sel0_p2,
  input  wire  [1:0]                    i_gpio_alt_sel0_p3,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p3,
  output logic                          o_hw_we_gpio_alt_sel0_p3,
  input  wire  [1:0]                    i_gpio_alt_sel0_p4,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p4,
  output logic                          o_hw_we_gpio_alt_sel0_p4,
  input  wire  [1:0]                    i_gpio_alt_sel0_p5,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p5,
  output logic                          o_hw_we_gpio_alt_sel0_p5,
  input  wire  [1:0]                    i_gpio_alt_sel0_p6,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p6,
  output logic                          o_hw_we_gpio_alt_sel0_p6,
  input  wire  [1:0]                    i_gpio_alt_sel0_p7,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p7,
  output logic                          o_hw_we_gpio_alt_sel0_p7,
  input  wire  [1:0]                    i_gpio_alt_sel0_p8,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p8,
  output logic                          o_hw_we_gpio_alt_sel0_p8,
  input  wire  [1:0]                    i_gpio_alt_sel0_p9,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p9,
  output logic                          o_hw_we_gpio_alt_sel0_p9,
  input  wire  [1:0]                    i_gpio_alt_sel0_p10,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p10,
  output logic                          o_hw_we_gpio_alt_sel0_p10,
  input  wire  [1:0]                    i_gpio_alt_sel0_p11,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p11,
  output logic                          o_hw_we_gpio_alt_sel0_p11,
  input  wire  [1:0]                    i_gpio_alt_sel0_p12,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p12,
  output logic                          o_hw_we_gpio_alt_sel0_p12,
  input  wire  [1:0]                    i_gpio_alt_sel0_p13,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p13,
  output logic                          o_hw_we_gpio_alt_sel0_p13,
  input  wire  [1:0]                    i_gpio_alt_sel0_p14,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p14,
  output logic                          o_hw_we_gpio_alt_sel0_p14,
  input  wire  [1:0]                    i_gpio_alt_sel0_p15,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel0_p15,
  output logic                          o_hw_we_gpio_alt_sel0_p15,

  // Register gpio_alt_sel1
  input  wire  [1:0]                    i_gpio_alt_sel1_p16,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p16,
  output logic                          o_hw_we_gpio_alt_sel1_p16,
  input  wire  [1:0]                    i_gpio_alt_sel1_p17,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p17,
  output logic                          o_hw_we_gpio_alt_sel1_p17,
  input  wire  [1:0]                    i_gpio_alt_sel1_p18,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p18,
  output logic                          o_hw_we_gpio_alt_sel1_p18,
  input  wire  [1:0]                    i_gpio_alt_sel1_p19,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p19,
  output logic                          o_hw_we_gpio_alt_sel1_p19,
  input  wire  [1:0]                    i_gpio_alt_sel1_p20,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p20,
  output logic                          o_hw_we_gpio_alt_sel1_p20,
  input  wire  [1:0]                    i_gpio_alt_sel1_p21,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p21,
  output logic                          o_hw_we_gpio_alt_sel1_p21,
  input  wire  [1:0]                    i_gpio_alt_sel1_p22,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p22,
  output logic                          o_hw_we_gpio_alt_sel1_p22,
  input  wire  [1:0]                    i_gpio_alt_sel1_p23,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p23,
  output logic                          o_hw_we_gpio_alt_sel1_p23,
  input  wire  [1:0]                    i_gpio_alt_sel1_p24,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p24,
  output logic                          o_hw_we_gpio_alt_sel1_p24,
  input  wire  [1:0]                    i_gpio_alt_sel1_p25,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p25,
  output logic                          o_hw_we_gpio_alt_sel1_p25,
  input  wire  [1:0]                    i_gpio_alt_sel1_p26,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p26,
  output logic                          o_hw_we_gpio_alt_sel1_p26,
  input  wire  [1:0]                    i_gpio_alt_sel1_p27,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p27,
  output logic                          o_hw_we_gpio_alt_sel1_p27,
  input  wire  [1:0]                    i_gpio_alt_sel1_p28,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p28,
  output logic                          o_hw_we_gpio_alt_sel1_p28,
  input  wire  [1:0]                    i_gpio_alt_sel1_p29,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p29,
  output logic                          o_hw_we_gpio_alt_sel1_p29,
  input  wire  [1:0]                    i_gpio_alt_sel1_p30,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p30,
  output logic                          o_hw_we_gpio_alt_sel1_p30,
  input  wire  [1:0]                    i_gpio_alt_sel1_p31,
  output logic [1:0]                    o_hw_wdata_gpio_alt_sel1_p31,
  output logic                          o_hw_we_gpio_alt_sel1_p31,

  // Register gpio_safe_en
  input  wire  [31:0]                   i_gpio_safe_en_en,
  output logic [31:0]                   o_hw_wdata_gpio_safe_en_en,
  output logic                          o_hw_we_gpio_safe_en_en,

  // Register gpio_safe_oe
  input  wire  [31:0]                   i_gpio_safe_oe_oe,
  output logic [31:0]                   o_hw_wdata_gpio_safe_oe_oe,
  output logic                          o_hw_we_gpio_safe_oe_oe,

  // Register gpio_safe_val
  input  wire  [31:0]                   i_gpio_safe_val_val,
  output logic [31:0]                   o_hw_wdata_gpio_safe_val_val,
  output logic                          o_hw_we_gpio_safe_val_val,

  // Register gpio_ecnt
  input  wire  [PARA_PIN_NUM-1:0][31:0] i_gpio_ecnt_cnt,
  output logic [PARA_PIN_NUM-1:0][31:0] o_hw_wdata_gpio_ecnt_cnt,
  output logic [PARA_PIN_NUM-1:0]       o_hw_we_gpio_ecnt_cnt
);

  // Internal signal declarations: packed CSR fields
  logic [31:0]                  w_irq_raw32;
  logic [31:0]                  w_irq_en32;
  logic [31:0]                  w_irq_inj32;
  logic [63:0]                  w_alt_fld64;
  logic [LPARA_SYS_NUM-1:0]     w_sraw;
  logic [LPARA_SYS_NUM-1:0]     w_sen;
  logic [LPARA_SYS_NUM-1:0]     w_sinj;

  // Internal signal declarations: write events and boot load
  logic                         reg_wr_evt;
  logic [15:0]                  reg_wr_addr_d;
  logic                         reg_rd_evt;
  logic                         reg_boot_pend;
  logic                         w_ev_set;
  logic                         w_ev_clr;
  logic                         w_ev_tgl;
  logic                         w_ev_dout;
  logic                         w_ev_wclr;
  logic                         w_ev_key;
  logic                         w_ev_lset;
  logic [7:0]                   w_wr_raw;
  logic [7:0]                   w_cfg_upd_nxt;
  logic [7:0]                   reg_cfg_upd;

  // Internal signal declarations: output, lock and pad values
  logic [PARA_PIN_NUM-1:0]      w_oe_eff;
  logic [PARA_PIN_NUM-1:0]      w_od_eff;
  logic [2*PARA_PIN_NUM-1:0]    w_alt_eff;
  logic [PARA_PIN_NUM-1:0]      w_safe_en_eff;
  logic [PARA_PIN_NUM-1:0]      w_safe_oe_eff;
  logic [PARA_PIN_NUM-1:0]      w_safe_val_eff;
  logic [31:0]                  w_oe_rst;
  logic [31:0]                  w_od_rst;
  logic [63:0]                  w_alt_rst;
  logic [31:0]                  w_safe_en_rst;
  logic [31:0]                  w_safe_oe_rst;
  logic [31:0]                  w_safe_val_rst;
  logic                         w_viol_oe;
  logic                         w_viol_od;
  logic [31:0]                  w_viol_alt;
  logic                         w_viol_sen;
  logic                         w_viol_soe;
  logic                         w_viol_sval;
  logic                         w_lck_viol;
  logic [31:0]                  w_out_new;
  logic                         w_out_we;
  logic [31:0]                  w_alt_we32;
  logic [63:0]                  w_alt_wdata64;
  logic [63:0]                  w_alt_boot64;
  logic [PARA_PIN_NUM-1:0]      reg_pad_out;
  logic [PARA_PIN_NUM-1:0]      reg_pad_oe;

  // Internal signal declarations: readback and event detection
  logic [PARA_PIN_NUM-1:0]      w_in;
  logic [PARA_PIN_NUM-1:0]      reg_lvl_d;
  logic                         reg_vld_d;
  logic                         w_gate;
  logic [PARA_PIN_NUM-1:0]      w_rise;
  logic [PARA_PIN_NUM-1:0]      w_fall;
  logic [PARA_PIN_NUM-1:0]      w_edge_sel;
  logic [PARA_PIN_NUM-1:0]      w_lvl_act;
  logic [PARA_PIN_NUM-1:0]      w_evt;

  // Internal signal declarations: interrupts
  logic [31:0]                  w_raw_set32;
  logic [31:0]                  w_irq_sts32;
  logic [LPARA_SYS_NUM+31:0]    reg_inj_d;
  logic [LPARA_SYS_NUM-1:0]     w_sys_evt;
  logic                         w_safe_evt;
  logic [LPARA_SYS_NUM-1:0]     w_sys_set;
  logic [LPARA_SYS_NUM-1:0]     w_ssts;
  logic [PARA_PIN_NUM-1:0]      reg_int_pin;
  logic                         reg_int_sys;

  // Internal signal declarations: pattern match and DMA events
  logic [LPARA_PM_UNITS-1:0]    w_pm_evt;
  logic [LPARA_PM_UNITS-1:0]    w_pm_sts;
  logic [LPARA_PDMA_UNITS-1:0]  w_pd_miss;
  logic                         w_dout_mis;
  logic [31:0]                  w_rise32;
  logic [31:0]                  w_fall32;

  // Field views: pin-width slices of the CSR fields used by the pad and event logic.
  assign w_alt_boot64 = {PARA_ALT_BOOT_HI, PARA_ALT_BOOT_LO};
  assign w_rise32     = 32'(w_rise);
  assign w_fall32     = 32'(w_fall);

  // Packing of the per-pin CSR field ports into vectors (generated from the port table).
  assign w_irq_raw32 = {i_gpio_irq_raw_p31, i_gpio_irq_raw_p30, i_gpio_irq_raw_p29,
                 i_gpio_irq_raw_p28, i_gpio_irq_raw_p27, i_gpio_irq_raw_p26,
                 i_gpio_irq_raw_p25, i_gpio_irq_raw_p24, i_gpio_irq_raw_p23,
                 i_gpio_irq_raw_p22, i_gpio_irq_raw_p21, i_gpio_irq_raw_p20,
                 i_gpio_irq_raw_p19, i_gpio_irq_raw_p18, i_gpio_irq_raw_p17,
                 i_gpio_irq_raw_p16, i_gpio_irq_raw_p15, i_gpio_irq_raw_p14,
                 i_gpio_irq_raw_p13, i_gpio_irq_raw_p12, i_gpio_irq_raw_p11,
                 i_gpio_irq_raw_p10, i_gpio_irq_raw_p9, i_gpio_irq_raw_p8, i_gpio_irq_raw_p7,
                 i_gpio_irq_raw_p6, i_gpio_irq_raw_p5, i_gpio_irq_raw_p4, i_gpio_irq_raw_p3,
                 i_gpio_irq_raw_p2, i_gpio_irq_raw_p1, i_gpio_irq_raw_p0};
  assign w_irq_en32  = {i_gpio_irq_en_p31, i_gpio_irq_en_p30, i_gpio_irq_en_p29, i_gpio_irq_en_p28,
                 i_gpio_irq_en_p27, i_gpio_irq_en_p26, i_gpio_irq_en_p25, i_gpio_irq_en_p24,
                 i_gpio_irq_en_p23, i_gpio_irq_en_p22, i_gpio_irq_en_p21, i_gpio_irq_en_p20,
                 i_gpio_irq_en_p19, i_gpio_irq_en_p18, i_gpio_irq_en_p17, i_gpio_irq_en_p16,
                 i_gpio_irq_en_p15, i_gpio_irq_en_p14, i_gpio_irq_en_p13, i_gpio_irq_en_p12,
                 i_gpio_irq_en_p11, i_gpio_irq_en_p10, i_gpio_irq_en_p9, i_gpio_irq_en_p8,
                 i_gpio_irq_en_p7, i_gpio_irq_en_p6, i_gpio_irq_en_p5, i_gpio_irq_en_p4,
                 i_gpio_irq_en_p3, i_gpio_irq_en_p2, i_gpio_irq_en_p1, i_gpio_irq_en_p0};
  assign w_irq_inj32 = {i_gpio_irq_inj_p31, i_gpio_irq_inj_p30, i_gpio_irq_inj_p29,
                 i_gpio_irq_inj_p28, i_gpio_irq_inj_p27, i_gpio_irq_inj_p26,
                 i_gpio_irq_inj_p25, i_gpio_irq_inj_p24, i_gpio_irq_inj_p23,
                 i_gpio_irq_inj_p22, i_gpio_irq_inj_p21, i_gpio_irq_inj_p20,
                 i_gpio_irq_inj_p19, i_gpio_irq_inj_p18, i_gpio_irq_inj_p17,
                 i_gpio_irq_inj_p16, i_gpio_irq_inj_p15, i_gpio_irq_inj_p14,
                 i_gpio_irq_inj_p13, i_gpio_irq_inj_p12, i_gpio_irq_inj_p11,
                 i_gpio_irq_inj_p10, i_gpio_irq_inj_p9, i_gpio_irq_inj_p8, i_gpio_irq_inj_p7,
                 i_gpio_irq_inj_p6, i_gpio_irq_inj_p5, i_gpio_irq_inj_p4, i_gpio_irq_inj_p3,
                 i_gpio_irq_inj_p2, i_gpio_irq_inj_p1, i_gpio_irq_inj_p0};
  assign w_alt_fld64 = {i_gpio_alt_sel1_p31, i_gpio_alt_sel1_p30, i_gpio_alt_sel1_p29,
                 i_gpio_alt_sel1_p28, i_gpio_alt_sel1_p27, i_gpio_alt_sel1_p26,
                 i_gpio_alt_sel1_p25, i_gpio_alt_sel1_p24, i_gpio_alt_sel1_p23,
                 i_gpio_alt_sel1_p22, i_gpio_alt_sel1_p21, i_gpio_alt_sel1_p20,
                 i_gpio_alt_sel1_p19, i_gpio_alt_sel1_p18, i_gpio_alt_sel1_p17,
                 i_gpio_alt_sel1_p16,
                         i_gpio_alt_sel0_p15, i_gpio_alt_sel0_p14, i_gpio_alt_sel0_p13,
                 i_gpio_alt_sel0_p12, i_gpio_alt_sel0_p11, i_gpio_alt_sel0_p10,
                 i_gpio_alt_sel0_p9, i_gpio_alt_sel0_p8, i_gpio_alt_sel0_p7,
                 i_gpio_alt_sel0_p6, i_gpio_alt_sel0_p5, i_gpio_alt_sel0_p4,
                 i_gpio_alt_sel0_p3, i_gpio_alt_sel0_p2, i_gpio_alt_sel0_p1,
                 i_gpio_alt_sel0_p0};
  assign w_sraw = {i_gpio_sraw_cfg_err, i_gpio_sraw_par_err, i_gpio_sraw_ochk, i_gpio_sraw_safe,
                i_gpio_sraw_dout_mis, i_gpio_sraw_pd1_miss, i_gpio_sraw_pd0_miss,
                i_gpio_sraw_lck_viol, i_gpio_sraw_pm1, i_gpio_sraw_pm0, i_gpio_sraw_cap_err,
                i_gpio_sraw_cap_ovf};
  assign w_sen = {i_gpio_sen_cfg_err, i_gpio_sen_par_err, i_gpio_sen_ochk, i_gpio_sen_safe,
                i_gpio_sen_dout_mis, i_gpio_sen_pd1_miss, i_gpio_sen_pd0_miss,
                i_gpio_sen_lck_viol, i_gpio_sen_pm1, i_gpio_sen_pm0, i_gpio_sen_cap_err,
                i_gpio_sen_cap_ovf};
  assign w_sinj = {i_gpio_sinj_cfg_err, i_gpio_sinj_par_err, i_gpio_sinj_ochk, i_gpio_sinj_safe,
                i_gpio_sinj_dout_mis, i_gpio_sinj_pd1_miss, i_gpio_sinj_pd0_miss,
                i_gpio_sinj_lck_viol, i_gpio_sinj_pm1, i_gpio_sinj_pm0, i_gpio_sinj_cap_err,
                i_gpio_sinj_cap_ovf};

  // Unpacking of the vectors onto the per-pin and per-bit CSR ports.
  assign o_gpio_irq_sts_p0 = w_irq_sts32[0];
  assign o_hw_we_gpio_irq_raw_p0 = w_raw_set32[0];
  assign o_hw_wdata_gpio_irq_raw_p0 = 1'b1;
  assign o_gpio_irq_sts_p1 = w_irq_sts32[1];
  assign o_hw_we_gpio_irq_raw_p1 = w_raw_set32[1];
  assign o_hw_wdata_gpio_irq_raw_p1 = 1'b1;
  assign o_gpio_irq_sts_p2 = w_irq_sts32[2];
  assign o_hw_we_gpio_irq_raw_p2 = w_raw_set32[2];
  assign o_hw_wdata_gpio_irq_raw_p2 = 1'b1;
  assign o_gpio_irq_sts_p3 = w_irq_sts32[3];
  assign o_hw_we_gpio_irq_raw_p3 = w_raw_set32[3];
  assign o_hw_wdata_gpio_irq_raw_p3 = 1'b1;
  assign o_gpio_irq_sts_p4 = w_irq_sts32[4];
  assign o_hw_we_gpio_irq_raw_p4 = w_raw_set32[4];
  assign o_hw_wdata_gpio_irq_raw_p4 = 1'b1;
  assign o_gpio_irq_sts_p5 = w_irq_sts32[5];
  assign o_hw_we_gpio_irq_raw_p5 = w_raw_set32[5];
  assign o_hw_wdata_gpio_irq_raw_p5 = 1'b1;
  assign o_gpio_irq_sts_p6 = w_irq_sts32[6];
  assign o_hw_we_gpio_irq_raw_p6 = w_raw_set32[6];
  assign o_hw_wdata_gpio_irq_raw_p6 = 1'b1;
  assign o_gpio_irq_sts_p7 = w_irq_sts32[7];
  assign o_hw_we_gpio_irq_raw_p7 = w_raw_set32[7];
  assign o_hw_wdata_gpio_irq_raw_p7 = 1'b1;
  assign o_gpio_irq_sts_p8 = w_irq_sts32[8];
  assign o_hw_we_gpio_irq_raw_p8 = w_raw_set32[8];
  assign o_hw_wdata_gpio_irq_raw_p8 = 1'b1;
  assign o_gpio_irq_sts_p9 = w_irq_sts32[9];
  assign o_hw_we_gpio_irq_raw_p9 = w_raw_set32[9];
  assign o_hw_wdata_gpio_irq_raw_p9 = 1'b1;
  assign o_gpio_irq_sts_p10 = w_irq_sts32[10];
  assign o_hw_we_gpio_irq_raw_p10 = w_raw_set32[10];
  assign o_hw_wdata_gpio_irq_raw_p10 = 1'b1;
  assign o_gpio_irq_sts_p11 = w_irq_sts32[11];
  assign o_hw_we_gpio_irq_raw_p11 = w_raw_set32[11];
  assign o_hw_wdata_gpio_irq_raw_p11 = 1'b1;
  assign o_gpio_irq_sts_p12 = w_irq_sts32[12];
  assign o_hw_we_gpio_irq_raw_p12 = w_raw_set32[12];
  assign o_hw_wdata_gpio_irq_raw_p12 = 1'b1;
  assign o_gpio_irq_sts_p13 = w_irq_sts32[13];
  assign o_hw_we_gpio_irq_raw_p13 = w_raw_set32[13];
  assign o_hw_wdata_gpio_irq_raw_p13 = 1'b1;
  assign o_gpio_irq_sts_p14 = w_irq_sts32[14];
  assign o_hw_we_gpio_irq_raw_p14 = w_raw_set32[14];
  assign o_hw_wdata_gpio_irq_raw_p14 = 1'b1;
  assign o_gpio_irq_sts_p15 = w_irq_sts32[15];
  assign o_hw_we_gpio_irq_raw_p15 = w_raw_set32[15];
  assign o_hw_wdata_gpio_irq_raw_p15 = 1'b1;
  assign o_gpio_irq_sts_p16 = w_irq_sts32[16];
  assign o_hw_we_gpio_irq_raw_p16 = w_raw_set32[16];
  assign o_hw_wdata_gpio_irq_raw_p16 = 1'b1;
  assign o_gpio_irq_sts_p17 = w_irq_sts32[17];
  assign o_hw_we_gpio_irq_raw_p17 = w_raw_set32[17];
  assign o_hw_wdata_gpio_irq_raw_p17 = 1'b1;
  assign o_gpio_irq_sts_p18 = w_irq_sts32[18];
  assign o_hw_we_gpio_irq_raw_p18 = w_raw_set32[18];
  assign o_hw_wdata_gpio_irq_raw_p18 = 1'b1;
  assign o_gpio_irq_sts_p19 = w_irq_sts32[19];
  assign o_hw_we_gpio_irq_raw_p19 = w_raw_set32[19];
  assign o_hw_wdata_gpio_irq_raw_p19 = 1'b1;
  assign o_gpio_irq_sts_p20 = w_irq_sts32[20];
  assign o_hw_we_gpio_irq_raw_p20 = w_raw_set32[20];
  assign o_hw_wdata_gpio_irq_raw_p20 = 1'b1;
  assign o_gpio_irq_sts_p21 = w_irq_sts32[21];
  assign o_hw_we_gpio_irq_raw_p21 = w_raw_set32[21];
  assign o_hw_wdata_gpio_irq_raw_p21 = 1'b1;
  assign o_gpio_irq_sts_p22 = w_irq_sts32[22];
  assign o_hw_we_gpio_irq_raw_p22 = w_raw_set32[22];
  assign o_hw_wdata_gpio_irq_raw_p22 = 1'b1;
  assign o_gpio_irq_sts_p23 = w_irq_sts32[23];
  assign o_hw_we_gpio_irq_raw_p23 = w_raw_set32[23];
  assign o_hw_wdata_gpio_irq_raw_p23 = 1'b1;
  assign o_gpio_irq_sts_p24 = w_irq_sts32[24];
  assign o_hw_we_gpio_irq_raw_p24 = w_raw_set32[24];
  assign o_hw_wdata_gpio_irq_raw_p24 = 1'b1;
  assign o_gpio_irq_sts_p25 = w_irq_sts32[25];
  assign o_hw_we_gpio_irq_raw_p25 = w_raw_set32[25];
  assign o_hw_wdata_gpio_irq_raw_p25 = 1'b1;
  assign o_gpio_irq_sts_p26 = w_irq_sts32[26];
  assign o_hw_we_gpio_irq_raw_p26 = w_raw_set32[26];
  assign o_hw_wdata_gpio_irq_raw_p26 = 1'b1;
  assign o_gpio_irq_sts_p27 = w_irq_sts32[27];
  assign o_hw_we_gpio_irq_raw_p27 = w_raw_set32[27];
  assign o_hw_wdata_gpio_irq_raw_p27 = 1'b1;
  assign o_gpio_irq_sts_p28 = w_irq_sts32[28];
  assign o_hw_we_gpio_irq_raw_p28 = w_raw_set32[28];
  assign o_hw_wdata_gpio_irq_raw_p28 = 1'b1;
  assign o_gpio_irq_sts_p29 = w_irq_sts32[29];
  assign o_hw_we_gpio_irq_raw_p29 = w_raw_set32[29];
  assign o_hw_wdata_gpio_irq_raw_p29 = 1'b1;
  assign o_gpio_irq_sts_p30 = w_irq_sts32[30];
  assign o_hw_we_gpio_irq_raw_p30 = w_raw_set32[30];
  assign o_hw_wdata_gpio_irq_raw_p30 = 1'b1;
  assign o_gpio_irq_sts_p31 = w_irq_sts32[31];
  assign o_hw_we_gpio_irq_raw_p31 = w_raw_set32[31];
  assign o_hw_wdata_gpio_irq_raw_p31 = 1'b1;
  assign o_hw_we_gpio_alt_sel0_p0 = w_alt_we32[0];
  assign o_hw_wdata_gpio_alt_sel0_p0 = w_alt_wdata64[1:0];
  assign o_hw_we_gpio_alt_sel0_p1 = w_alt_we32[1];
  assign o_hw_wdata_gpio_alt_sel0_p1 = w_alt_wdata64[3:2];
  assign o_hw_we_gpio_alt_sel0_p2 = w_alt_we32[2];
  assign o_hw_wdata_gpio_alt_sel0_p2 = w_alt_wdata64[5:4];
  assign o_hw_we_gpio_alt_sel0_p3 = w_alt_we32[3];
  assign o_hw_wdata_gpio_alt_sel0_p3 = w_alt_wdata64[7:6];
  assign o_hw_we_gpio_alt_sel0_p4 = w_alt_we32[4];
  assign o_hw_wdata_gpio_alt_sel0_p4 = w_alt_wdata64[9:8];
  assign o_hw_we_gpio_alt_sel0_p5 = w_alt_we32[5];
  assign o_hw_wdata_gpio_alt_sel0_p5 = w_alt_wdata64[11:10];
  assign o_hw_we_gpio_alt_sel0_p6 = w_alt_we32[6];
  assign o_hw_wdata_gpio_alt_sel0_p6 = w_alt_wdata64[13:12];
  assign o_hw_we_gpio_alt_sel0_p7 = w_alt_we32[7];
  assign o_hw_wdata_gpio_alt_sel0_p7 = w_alt_wdata64[15:14];
  assign o_hw_we_gpio_alt_sel0_p8 = w_alt_we32[8];
  assign o_hw_wdata_gpio_alt_sel0_p8 = w_alt_wdata64[17:16];
  assign o_hw_we_gpio_alt_sel0_p9 = w_alt_we32[9];
  assign o_hw_wdata_gpio_alt_sel0_p9 = w_alt_wdata64[19:18];
  assign o_hw_we_gpio_alt_sel0_p10 = w_alt_we32[10];
  assign o_hw_wdata_gpio_alt_sel0_p10 = w_alt_wdata64[21:20];
  assign o_hw_we_gpio_alt_sel0_p11 = w_alt_we32[11];
  assign o_hw_wdata_gpio_alt_sel0_p11 = w_alt_wdata64[23:22];
  assign o_hw_we_gpio_alt_sel0_p12 = w_alt_we32[12];
  assign o_hw_wdata_gpio_alt_sel0_p12 = w_alt_wdata64[25:24];
  assign o_hw_we_gpio_alt_sel0_p13 = w_alt_we32[13];
  assign o_hw_wdata_gpio_alt_sel0_p13 = w_alt_wdata64[27:26];
  assign o_hw_we_gpio_alt_sel0_p14 = w_alt_we32[14];
  assign o_hw_wdata_gpio_alt_sel0_p14 = w_alt_wdata64[29:28];
  assign o_hw_we_gpio_alt_sel0_p15 = w_alt_we32[15];
  assign o_hw_wdata_gpio_alt_sel0_p15 = w_alt_wdata64[31:30];
  assign o_hw_we_gpio_alt_sel1_p16 = w_alt_we32[16];
  assign o_hw_wdata_gpio_alt_sel1_p16 = w_alt_wdata64[33:32];
  assign o_hw_we_gpio_alt_sel1_p17 = w_alt_we32[17];
  assign o_hw_wdata_gpio_alt_sel1_p17 = w_alt_wdata64[35:34];
  assign o_hw_we_gpio_alt_sel1_p18 = w_alt_we32[18];
  assign o_hw_wdata_gpio_alt_sel1_p18 = w_alt_wdata64[37:36];
  assign o_hw_we_gpio_alt_sel1_p19 = w_alt_we32[19];
  assign o_hw_wdata_gpio_alt_sel1_p19 = w_alt_wdata64[39:38];
  assign o_hw_we_gpio_alt_sel1_p20 = w_alt_we32[20];
  assign o_hw_wdata_gpio_alt_sel1_p20 = w_alt_wdata64[41:40];
  assign o_hw_we_gpio_alt_sel1_p21 = w_alt_we32[21];
  assign o_hw_wdata_gpio_alt_sel1_p21 = w_alt_wdata64[43:42];
  assign o_hw_we_gpio_alt_sel1_p22 = w_alt_we32[22];
  assign o_hw_wdata_gpio_alt_sel1_p22 = w_alt_wdata64[45:44];
  assign o_hw_we_gpio_alt_sel1_p23 = w_alt_we32[23];
  assign o_hw_wdata_gpio_alt_sel1_p23 = w_alt_wdata64[47:46];
  assign o_hw_we_gpio_alt_sel1_p24 = w_alt_we32[24];
  assign o_hw_wdata_gpio_alt_sel1_p24 = w_alt_wdata64[49:48];
  assign o_hw_we_gpio_alt_sel1_p25 = w_alt_we32[25];
  assign o_hw_wdata_gpio_alt_sel1_p25 = w_alt_wdata64[51:50];
  assign o_hw_we_gpio_alt_sel1_p26 = w_alt_we32[26];
  assign o_hw_wdata_gpio_alt_sel1_p26 = w_alt_wdata64[53:52];
  assign o_hw_we_gpio_alt_sel1_p27 = w_alt_we32[27];
  assign o_hw_wdata_gpio_alt_sel1_p27 = w_alt_wdata64[55:54];
  assign o_hw_we_gpio_alt_sel1_p28 = w_alt_we32[28];
  assign o_hw_wdata_gpio_alt_sel1_p28 = w_alt_wdata64[57:56];
  assign o_hw_we_gpio_alt_sel1_p29 = w_alt_we32[29];
  assign o_hw_wdata_gpio_alt_sel1_p29 = w_alt_wdata64[59:58];
  assign o_hw_we_gpio_alt_sel1_p30 = w_alt_we32[30];
  assign o_hw_wdata_gpio_alt_sel1_p30 = w_alt_wdata64[61:60];
  assign o_hw_we_gpio_alt_sel1_p31 = w_alt_we32[31];
  assign o_hw_wdata_gpio_alt_sel1_p31 = w_alt_wdata64[63:62];
  assign o_gpio_ssts_cap_ovf = w_ssts[0];
  assign o_hw_we_gpio_sraw_cap_ovf = w_sys_set[0];
  assign o_hw_wdata_gpio_sraw_cap_ovf = 1'b1;
  assign o_gpio_ssts_cap_err = w_ssts[1];
  assign o_hw_we_gpio_sraw_cap_err = w_sys_set[1];
  assign o_hw_wdata_gpio_sraw_cap_err = 1'b1;
  assign o_gpio_ssts_pm0 = w_ssts[2];
  assign o_hw_we_gpio_sraw_pm0 = w_sys_set[2];
  assign o_hw_wdata_gpio_sraw_pm0 = 1'b1;
  assign o_gpio_ssts_pm1 = w_ssts[3];
  assign o_hw_we_gpio_sraw_pm1 = w_sys_set[3];
  assign o_hw_wdata_gpio_sraw_pm1 = 1'b1;
  assign o_gpio_ssts_lck_viol = w_ssts[4];
  assign o_hw_we_gpio_sraw_lck_viol = w_sys_set[4];
  assign o_hw_wdata_gpio_sraw_lck_viol = 1'b1;
  assign o_gpio_ssts_pd0_miss = w_ssts[5];
  assign o_hw_we_gpio_sraw_pd0_miss = w_sys_set[5];
  assign o_hw_wdata_gpio_sraw_pd0_miss = 1'b1;
  assign o_gpio_ssts_pd1_miss = w_ssts[6];
  assign o_hw_we_gpio_sraw_pd1_miss = w_sys_set[6];
  assign o_hw_wdata_gpio_sraw_pd1_miss = 1'b1;
  assign o_gpio_ssts_dout_mis = w_ssts[7];
  assign o_hw_we_gpio_sraw_dout_mis = w_sys_set[7];
  assign o_hw_wdata_gpio_sraw_dout_mis = 1'b1;
  assign o_gpio_ssts_safe = w_ssts[8];
  assign o_hw_we_gpio_sraw_safe = w_sys_set[8];
  assign o_hw_wdata_gpio_sraw_safe = 1'b1;
  assign o_gpio_ssts_ochk = w_ssts[9];
  assign o_hw_we_gpio_sraw_ochk = w_sys_set[9];
  assign o_hw_wdata_gpio_sraw_ochk = 1'b1;
  assign o_gpio_ssts_par_err = w_ssts[10];
  assign o_hw_we_gpio_sraw_par_err = w_sys_set[10];
  assign o_hw_wdata_gpio_sraw_par_err = 1'b1;
  assign o_gpio_ssts_cfg_err = w_ssts[11];
  assign o_hw_we_gpio_sraw_cfg_err = w_sys_set[11];
  assign o_hw_wdata_gpio_sraw_cfg_err = 1'b1;

  // Write events: the u_csr event delayed one cycle, when the written field holds its value
  // (ASM-003); decoded per write-only register. The undelayed events mark the updates of the
  // protected registers for the configuration check.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_wr_evt
    if (!i_rst_n_apb) begin
      reg_wr_evt    <= 1'b0;
      reg_wr_addr_d <= '0;
      reg_rd_evt    <= 1'b0;
    end
    else begin
      reg_wr_evt    <= i_reg_wr_en;
      reg_wr_addr_d <= i_reg_wr_addr;
      reg_rd_evt    <= i_reg_rd_en;
    end
  end

  // Delayed write events of the write-only registers.
  assign w_ev_set  = reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_OUT_SET[15:0]);
  assign w_ev_clr  = reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_OUT_CLR[15:0]);
  assign w_ev_tgl  = reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_OUT_TGL[15:0]);
  assign w_ev_dout = reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_DOUT_DATA[15:0]);
  assign w_ev_wclr = reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_WAKE_CLR[15:0]);
  assign w_ev_key  = reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_LOCK_KEY[15:0]);
  assign w_ev_lset = reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_LOCK_SET[15:0]);

  // Undelayed write events of the eight protected registers (entry order of u_pad).
  assign w_wr_raw[0] = i_reg_wr_en & (i_reg_wr_addr == LPARA_ADR_OE[15:0]);
  assign w_wr_raw[1] = i_reg_wr_en & (i_reg_wr_addr == LPARA_ADR_OD[15:0]);
  assign w_wr_raw[2] = i_reg_wr_en & (i_reg_wr_addr == LPARA_ADR_ALT_SEL0[15:0]);
  assign w_wr_raw[3] = i_reg_wr_en & (i_reg_wr_addr == LPARA_ADR_ALT_SEL1[15:0]);
  assign w_wr_raw[4] = i_reg_wr_en & (i_reg_wr_addr == LPARA_ADR_SAFE_EN[15:0]);
  assign w_wr_raw[5] = i_reg_wr_en & (i_reg_wr_addr == LPARA_ADR_SAFE_OE[15:0]);
  assign w_wr_raw[6] = i_reg_wr_en & (i_reg_wr_addr == LPARA_ADR_SAFE_VAL[15:0]);
  assign w_wr_raw[7] = i_reg_wr_en & (i_reg_wr_addr == LPARA_ADR_SAFE_CTRL[15:0]);

  // Boot load: one-shot flag set by reset; the first cycle after the release loads the boot
  // values into gpio_oe, gpio_out, gpio_od, gpio_alt_sel0 and gpio_alt_sel1 (MFN-13).
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_boot
    if (!i_rst_n_apb)
      reg_boot_pend <= 1'b1;
    else
      reg_boot_pend <= 1'b0;
  end

  // Output merge: set, clear, toggle and masked data writes give the new gpio_out (OP-002).
  always_comb begin : p_com_out_new
    w_out_new = i_gpio_out_out;
    case ({w_ev_dout, w_ev_tgl, w_ev_clr, w_ev_set})
      4'b0001: w_out_new = i_gpio_out_out | i_gpio_out_set_set;
      4'b0010: w_out_new = i_gpio_out_out & ~i_gpio_out_clr_clr;
      4'b0100: w_out_new = i_gpio_out_out ^ i_gpio_out_tgl_tgl;
      4'b1000: w_out_new = (i_gpio_out_out & ~i_gpio_dout_mask_mask)
                         | (i_gpio_dout_data_data & i_gpio_dout_mask_mask);
      default: w_out_new = i_gpio_out_out;
    endcase
  end

  // Hardware loads of gpio_out, gpio_oe and gpio_od: the boot load has priority over the
  // atomic writes and the lock restore.
  assign w_out_we                 = reg_boot_pend | w_ev_set | w_ev_clr | w_ev_tgl | w_ev_dout;
  assign o_hw_we_gpio_out_out     = w_out_we;
  assign o_hw_wdata_gpio_out_out  = reg_boot_pend ? PARA_OUT_BOOT : w_out_new;
  assign o_hw_we_gpio_oe_oe       = reg_boot_pend | w_viol_oe;
  assign o_hw_wdata_gpio_oe_oe    = reg_boot_pend ? PARA_OE_BOOT : w_oe_rst;
  assign o_hw_we_gpio_od_od       = reg_boot_pend | w_viol_od;
  assign o_hw_wdata_gpio_od_od    = reg_boot_pend ? PARA_OD_BOOT : w_od_rst;

  // Hardware loads of the selection fields (boot load of all 32 pin fields, or lock restore of
  // a violated pin) and of the safe settings (lock restore only).
  assign w_alt_we32               = {32{reg_boot_pend}} | w_viol_alt;
  assign w_alt_wdata64            = reg_boot_pend ? w_alt_boot64 : w_alt_rst;
  assign o_hw_we_gpio_safe_en_en  = w_viol_sen;
  assign o_hw_wdata_gpio_safe_en_en = w_safe_en_rst;
  assign o_hw_we_gpio_safe_oe_oe  = w_viol_soe;
  assign o_hw_wdata_gpio_safe_oe_oe = w_safe_oe_rst;
  assign o_hw_we_gpio_safe_val_val = w_viol_sval;
  assign o_hw_wdata_gpio_safe_val_val = w_safe_val_rst;

  // Write-only fields keep their value; no hardware clear is used.
  assign o_hw_clr_gpio_out_set_set   = 1'b0;
  assign o_hw_clr_gpio_out_clr_clr   = 1'b0;
  assign o_hw_clr_gpio_out_tgl_tgl   = 1'b0;
  assign o_hw_clr_gpio_wake_clr_clr  = 1'b0;
  assign o_hw_clr_gpio_lock_key_key  = 1'b0;
  assign o_hw_clr_gpio_lock_set_pin  = 1'b0;
  assign o_hw_clr_gpio_dout_data_data = 1'b0;
  assign o_hw_clr_gpio_sfty_clr_clr  = 1'b0;
  assign o_hw_clr_gpio_sfty_key_key  = 1'b0;
  assign o_hw_clr_gpio_sfty_inj_det  = 1'b0;

  // Configuration update events: write event or hardware load of each protected register. The
  // event is registered, so o_cfg_upd is high in the first cycle that the field holds the new
  // value; this also keeps the address decode out of the u_pad check path (DP-010).
  assign w_cfg_upd_nxt[0] = w_wr_raw[0] | o_hw_we_gpio_oe_oe;
  assign w_cfg_upd_nxt[1] = w_wr_raw[1] | o_hw_we_gpio_od_od;
  assign w_cfg_upd_nxt[2] = w_wr_raw[2] | (|w_alt_we32[15:0]);
  assign w_cfg_upd_nxt[3] = w_wr_raw[3] | (|w_alt_we32[31:16]);
  assign w_cfg_upd_nxt[4] = w_wr_raw[4] | w_viol_sen;
  assign w_cfg_upd_nxt[5] = w_wr_raw[5] | w_viol_soe;
  assign w_cfg_upd_nxt[6] = w_wr_raw[6] | w_viol_sval;
  assign w_cfg_upd_nxt[7] = w_wr_raw[7];

  // Registered update event, a one-cycle pulse per update.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_cfg_upd
    if (!i_rst_n_apb)
      reg_cfg_upd <= '0;
    else
      reg_cfg_upd <= w_cfg_upd_nxt;
  end

  assign o_cfg_upd = reg_cfg_upd;

  // Lock: FSM lock arms on the key and accepts one gpio_lock_set write; locked pins keep a copy
  // of gpio_oe, gpio_od, the selection and the safe settings; a field that differs from its
  // copy on a locked pin is restored by a hardware load and sets gpio_sraw.lck_viol (MFN-11).
  if (PARA_LOCK_EN == 32'd1) begin : gen_lock
    // FSM lock states: IDLE (not armed), ARMED (one gpio_lock_set write accepted).
    typedef enum logic {
      ENUM_ST_LOCK_IDLE  = 1'b0,
      ENUM_ST_LOCK_ARMED = 1'b1
    } lock_state_type_def;

    lock_state_type_def        reg_fsm_lock_current_state;
    lock_state_type_def        w_fsm_lock_nxt_state;
    logic [PARA_PIN_NUM-1:0]   reg_lock_pin;
    logic [PARA_PIN_NUM-1:0]   reg_lock_oe;
    logic [PARA_PIN_NUM-1:0]   reg_lock_od;
    logic [2*PARA_PIN_NUM-1:0] reg_lock_alt;
    logic [PARA_PIN_NUM-1:0]   reg_lock_safe_en;
    logic [PARA_PIN_NUM-1:0]   reg_lock_safe_oe;
    logic [PARA_PIN_NUM-1:0]   reg_lock_safe_val;
    logic [2*PARA_PIN_NUM-1:0] w_lock_pin2;
    logic                      w_armed;
    logic [PARA_PIN_NUM-1:0]   w_lock_new;
    logic                      w_key_ok;

    // Lock state and the 2-bit-per-pin mask of the selection field.
    assign w_armed    = (reg_fsm_lock_current_state == ENUM_ST_LOCK_ARMED);
    assign w_key_ok   = w_ev_key & (i_gpio_lock_key_key == LPARA_LOCK_KEY);
    assign w_lock_new = (w_armed & w_ev_lset) ? i_gpio_lock_set_pin[PARA_PIN_NUM-1:0] : '0;
    for (genvar gen_idx = 0; gen_idx < PARA_PIN_NUM; gen_idx++) begin : gen_pin2
      // Both bits of the selection field of a locked pin are locked.
      assign w_lock_pin2[2*gen_idx +: 2] = {2{reg_lock_pin[gen_idx]}};
    end

    // Current state register of FSM lock.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_fsm_lock
      if (!i_rst_n_apb)
        reg_fsm_lock_current_state <= ENUM_ST_LOCK_IDLE;
      else
        reg_fsm_lock_current_state <= w_fsm_lock_nxt_state;
    end

    // Next state: IDLE -> ARMED on a key write of the key value; ARMED -> IDLE on any read or
    // write event (the lock-set write is accepted in that cycle); a key write re-arms.
    always_comb begin : p_com_fsm_lock_nxt
      w_fsm_lock_nxt_state = reg_fsm_lock_current_state;
      case (reg_fsm_lock_current_state)
        ENUM_ST_LOCK_IDLE: begin
          if (w_key_ok)
            w_fsm_lock_nxt_state = ENUM_ST_LOCK_ARMED;
        end
        ENUM_ST_LOCK_ARMED: begin
          casez ({w_key_ok, reg_wr_evt | reg_rd_evt})
            2'b1?:   w_fsm_lock_nxt_state = ENUM_ST_LOCK_ARMED;
            2'b01:   w_fsm_lock_nxt_state = ENUM_ST_LOCK_IDLE;
            default: w_fsm_lock_nxt_state = ENUM_ST_LOCK_ARMED;
          endcase
        end
        default: w_fsm_lock_nxt_state = ENUM_ST_LOCK_IDLE;
      endcase
    end

    // Locked pins: an accepted lock-set write ORs its pins; only APB reset unlocks.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_lock_pin
      if (!i_rst_n_apb)
        reg_lock_pin <= '0;
      else
        reg_lock_pin <= reg_lock_pin | w_lock_new;
    end

    // Lock copies: an unlocked pin follows its field, a locked pin keeps the copied value.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_lock_copy
      if (!i_rst_n_apb) begin
        reg_lock_oe       <= '0;
        reg_lock_od       <= '0;
        reg_lock_alt      <= '0;
        reg_lock_safe_en  <= '0;
        reg_lock_safe_oe  <= '0;
        reg_lock_safe_val <= '0;
      end
      else begin
        reg_lock_oe       <= (reg_lock_oe & reg_lock_pin)
                           | (i_gpio_oe_oe[PARA_PIN_NUM-1:0] & ~reg_lock_pin);
        reg_lock_od       <= (reg_lock_od & reg_lock_pin)
                           | (i_gpio_od_od[PARA_PIN_NUM-1:0] & ~reg_lock_pin);
        reg_lock_alt      <= (reg_lock_alt & w_lock_pin2)
                           | (w_alt_fld64[2*PARA_PIN_NUM-1:0] & ~w_lock_pin2);
        reg_lock_safe_en  <= (reg_lock_safe_en & reg_lock_pin)
                           | (i_gpio_safe_en_en[PARA_PIN_NUM-1:0] & ~reg_lock_pin);
        reg_lock_safe_oe  <= (reg_lock_safe_oe & reg_lock_pin)
                           | (i_gpio_safe_oe_oe[PARA_PIN_NUM-1:0] & ~reg_lock_pin);
        reg_lock_safe_val <= (reg_lock_safe_val & reg_lock_pin)
                           | (i_gpio_safe_val_val[PARA_PIN_NUM-1:0] & ~reg_lock_pin);
      end
    end

    // Lock-filtered values: the copy for locked pins, the field for the other pins.
    assign w_oe_eff       = (reg_lock_oe & reg_lock_pin)
                          | (i_gpio_oe_oe[PARA_PIN_NUM-1:0] & ~reg_lock_pin);
    assign w_od_eff       = (reg_lock_od & reg_lock_pin)
                          | (i_gpio_od_od[PARA_PIN_NUM-1:0] & ~reg_lock_pin);
    assign w_alt_eff      = (reg_lock_alt & w_lock_pin2)
                          | (w_alt_fld64[2*PARA_PIN_NUM-1:0] & ~w_lock_pin2);
    assign w_safe_en_eff  = (reg_lock_safe_en & reg_lock_pin)
                          | (i_gpio_safe_en_en[PARA_PIN_NUM-1:0] & ~reg_lock_pin);
    assign w_safe_oe_eff  = (reg_lock_safe_oe & reg_lock_pin)
                          | (i_gpio_safe_oe_oe[PARA_PIN_NUM-1:0] & ~reg_lock_pin);
    assign w_safe_val_eff = (reg_lock_safe_val & reg_lock_pin)
                          | (i_gpio_safe_val_val[PARA_PIN_NUM-1:0] & ~reg_lock_pin);

    // Restore values: the field with the locked pins replaced by the copy (upper bits kept).
    assign w_oe_rst       = (i_gpio_oe_oe & ~32'(reg_lock_pin)) | 32'(w_oe_eff & reg_lock_pin);
    assign w_od_rst       = (i_gpio_od_od & ~32'(reg_lock_pin)) | 32'(w_od_eff & reg_lock_pin);
    assign w_alt_rst      = (w_alt_fld64 & ~64'(w_lock_pin2)) | 64'(w_alt_eff & w_lock_pin2);
    assign w_safe_en_rst  = (i_gpio_safe_en_en & ~32'(reg_lock_pin))
                          | 32'(w_safe_en_eff & reg_lock_pin);
    assign w_safe_oe_rst  = (i_gpio_safe_oe_oe & ~32'(reg_lock_pin))
                          | 32'(w_safe_oe_eff & reg_lock_pin);
    assign w_safe_val_rst = (i_gpio_safe_val_val & ~32'(reg_lock_pin))
                          | 32'(w_safe_val_eff & reg_lock_pin);

    // Violations: a locked field bit that differs from its copy.
    assign w_viol_oe   = |((i_gpio_oe_oe[PARA_PIN_NUM-1:0] ^ reg_lock_oe) & reg_lock_pin);
    assign w_viol_od   = |((i_gpio_od_od[PARA_PIN_NUM-1:0] ^ reg_lock_od) & reg_lock_pin);
    assign w_viol_sen  = |((i_gpio_safe_en_en[PARA_PIN_NUM-1:0] ^ reg_lock_safe_en)
                         & reg_lock_pin);
    assign w_viol_soe  = |((i_gpio_safe_oe_oe[PARA_PIN_NUM-1:0] ^ reg_lock_safe_oe)
                         & reg_lock_pin);
    assign w_viol_sval = |((i_gpio_safe_val_val[PARA_PIN_NUM-1:0] ^ reg_lock_safe_val)
                         & reg_lock_pin);
    for (genvar gen_idx = 0; gen_idx < 32; gen_idx++) begin : gen_viol_alt
      if (gen_idx < PARA_PIN_NUM) begin : gen_pin
        // A locked pin whose selection field differs from its copy.
        assign w_viol_alt[gen_idx] = reg_lock_pin[gen_idx]
                                   & (|(w_alt_fld64[2*gen_idx +: 2] ^ reg_lock_alt[2*gen_idx +: 2]));
      end
      else begin : gen_no_pin
        // No pin: never locked.
        assign w_viol_alt[gen_idx] = 1'b0;
      end
    end

    // Lock violation event and lock status.
    assign w_lck_viol = w_viol_oe | w_viol_od | (|w_viol_alt) | w_viol_sen | w_viol_soe
                      | w_viol_sval | (w_ev_lset & ~w_armed);
    assign o_gpio_lock_sts_pin = 32'(reg_lock_pin);
  end
  else begin : gen_no_lock
    // Lock removed: the fields drive the pads directly and nothing is restored.
    assign w_oe_eff       = i_gpio_oe_oe[PARA_PIN_NUM-1:0];
    assign w_od_eff       = i_gpio_od_od[PARA_PIN_NUM-1:0];
    assign w_alt_eff      = w_alt_fld64[2*PARA_PIN_NUM-1:0];
    assign w_safe_en_eff  = i_gpio_safe_en_en[PARA_PIN_NUM-1:0];
    assign w_safe_oe_eff  = i_gpio_safe_oe_oe[PARA_PIN_NUM-1:0];
    assign w_safe_val_eff = i_gpio_safe_val_val[PARA_PIN_NUM-1:0];
    assign w_oe_rst       = i_gpio_oe_oe;
    assign w_od_rst       = i_gpio_od_od;
    assign w_alt_rst      = w_alt_fld64;
    assign w_safe_en_rst  = i_gpio_safe_en_en;
    assign w_safe_oe_rst  = i_gpio_safe_oe_oe;
    assign w_safe_val_rst = i_gpio_safe_val_val;
    assign w_viol_oe      = 1'b0;
    assign w_viol_od      = 1'b0;
    assign w_viol_alt     = '0;
    assign w_viol_sen     = 1'b0;
    assign w_viol_soe     = 1'b0;
    assign w_viol_sval    = 1'b0;
    assign w_lck_viol     = 1'b0;
    assign o_gpio_lock_sts_pin = '0;
  end

  // GPIO pad flops: push-pull drives out and oe; open drain drives 0 and enables the pad only
  // for a 0 (REQ-FUNC-003). They reset to the boot values and hold during the boot load, so
  // the pads do not see the reset values of the fields (OP-017).
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_pad
    if (!i_rst_n_apb) begin
      reg_pad_out <= PARA_OUT_BOOT[PARA_PIN_NUM-1:0] & ~PARA_OD_BOOT[PARA_PIN_NUM-1:0];
      reg_pad_oe  <= PARA_OE_BOOT[PARA_PIN_NUM-1:0]
                   & ~(PARA_OD_BOOT[PARA_PIN_NUM-1:0] & PARA_OUT_BOOT[PARA_PIN_NUM-1:0]);
    end
    else if (reg_boot_pend) begin
      reg_pad_out <= reg_pad_out;
      reg_pad_oe  <= reg_pad_oe;
    end
    else begin
      reg_pad_out <= i_gpio_out_out[PARA_PIN_NUM-1:0] & ~w_od_eff;
      reg_pad_oe  <= w_oe_eff & ~(w_od_eff & i_gpio_out_out[PARA_PIN_NUM-1:0]);
    end
  end

  // Pad-side outputs: pad flops, the next selection (boot value during the boot load) and the
  // lock-filtered safe settings; without the option the value is 0.
  assign o_gpio_out    = reg_pad_out;
  assign o_gpio_oe     = reg_pad_oe;
  assign o_alt_sel_nxt = (PARA_ALT_NUM == 32'd0) ? '0
                       : (reg_boot_pend ? w_alt_boot64[2*PARA_PIN_NUM-1:0] : w_alt_eff);
  assign o_safe_en     = (PARA_SAFE_EN == 32'd1) ? w_safe_en_eff : '0;
  assign o_safe_oe     = (PARA_SAFE_EN == 32'd1) ? w_safe_oe_eff : '0;
  assign o_safe_val    = (PARA_SAFE_EN == 32'd1) ? w_safe_val_eff : '0;

  // Readback register: the synchronized (3 cycles) or the direct level (1 cycle) per pin, by
  // gpio_sync_en (REQ-FUNC-004). The synchronizers are in the bank u_sync_apb of the top.
  if (PARA_ASIL_TARGET != 32'd0) begin : gen_in_sfty
    logic [PARA_PIN_NUM-1:0] reg_in_sync;
    logic [PARA_PIN_NUM-1:0] reg_in_sel;

    // Synchronized level and selection. The flop of the direct level is in u_pad, outside the
    // lockstep, because two flops could sample a pin differently; the latency stays the same.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_in
      if (!i_rst_n_apb) begin
        reg_in_sync <= '0;
        reg_in_sel  <= '1;
      end
      else begin
        reg_in_sync <= i_pad_sync;
        reg_in_sel  <= i_gpio_sync_en_sync[PARA_PIN_NUM-1:0];
      end
    end
    assign w_in = (reg_in_sel & reg_in_sync) | (~reg_in_sel & i_pad_dir);
  end
  else begin : gen_in
    logic [PARA_PIN_NUM-1:0] reg_in;

    // One readback flop per pin.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_in
      if (!i_rst_n_apb)
        reg_in <= '0;
      else
        reg_in <= (i_gpio_sync_en_sync[PARA_PIN_NUM-1:0] & i_pad_sync)
                | (~i_gpio_sync_en_sync[PARA_PIN_NUM-1:0] & i_pad_dir);
    end
    assign w_in = reg_in;
  end

  // Readback outputs.
  assign o_gpio_in_in = 32'(w_in);
  assign o_in_apb     = w_in;

  // Event detection: the previous level and valid flag; the first valid cycle only loads the
  // previous level (WF-018). Per pin: edge by gpio_int_both / gpio_int_pol, level by
  // gpio_int_pol, chosen by gpio_int_lvl (REQ-FUNC-006).
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_lvl_d
    if (!i_rst_n_apb) begin
      reg_lvl_d <= '0;
      reg_vld_d <= 1'b0;
    end
    else begin
      reg_lvl_d <= i_lvl_sync;
      reg_vld_d <= i_vld_sync;
    end
  end

  // Edge and level terms and the selected pin event.
  assign w_gate     = i_vld_sync & reg_vld_d;
  assign w_rise     = {PARA_PIN_NUM{w_gate}} & i_lvl_sync & ~reg_lvl_d;
  assign w_fall     = {PARA_PIN_NUM{w_gate}} & ~i_lvl_sync & reg_lvl_d;
  assign w_edge_sel = (i_gpio_int_both_both[PARA_PIN_NUM-1:0] & (w_rise | w_fall))
                    | (~i_gpio_int_both_both[PARA_PIN_NUM-1:0]
                       & ~i_gpio_int_pol_pol[PARA_PIN_NUM-1:0] & w_rise)
                    | (~i_gpio_int_both_both[PARA_PIN_NUM-1:0]
                       & i_gpio_int_pol_pol[PARA_PIN_NUM-1:0] & w_fall);
  assign w_lvl_act  = {PARA_PIN_NUM{w_gate}}
                    & (i_lvl_sync ^ i_gpio_int_pol_pol[PARA_PIN_NUM-1:0]);
  assign w_evt      = (i_gpio_int_lvl_lvl[PARA_PIN_NUM-1:0] & w_lvl_act)
                    | (~i_gpio_int_lvl_lvl[PARA_PIN_NUM-1:0] & w_edge_sel);

  // Event outputs: one registered pulse per selected pin event of an enabled pin (MFN-07). A
  // level trigger gives one pulse, when its level becomes active (11.2.14), while the raw bit
  // of the pin is set in every cycle of the active level (REQ-FUNC-009).
  if (PARA_EVT_EN == 32'd1) begin : gen_evt
    logic [PARA_PIN_NUM-1:0] w_lvl_evt;
    logic [PARA_PIN_NUM-1:0] w_evt_start;
    logic [PARA_PIN_NUM-1:0] reg_lvl_evt_d;
    logic [PARA_PIN_NUM-1:0] reg_evt_pin;

    // Start of an event: the first cycle of an active level trigger, or the selected edge.
    assign w_lvl_evt   = i_gpio_int_lvl_lvl[PARA_PIN_NUM-1:0] & w_lvl_act;
    assign w_evt_start = (w_lvl_evt & ~reg_lvl_evt_d)
                       | (~i_gpio_int_lvl_lvl[PARA_PIN_NUM-1:0] & w_edge_sel);

    // Previous level event and event pulse flops.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_evt
      if (!i_rst_n_apb) begin
        reg_lvl_evt_d <= '0;
        reg_evt_pin   <= '0;
      end
      else begin
        reg_lvl_evt_d <= w_lvl_evt;
        reg_evt_pin   <= w_evt_start & i_gpio_evt_en_en[PARA_PIN_NUM-1:0];
      end
    end

    // Event output.
    assign o_evt_pin = reg_evt_pin;
  end
  else begin : gen_no_evt
    // Event outputs removed.
    assign o_evt_pin = '0;
  end

  // Safe-state event: one pulse for each rising edge of the synchronized request. It is made here,
  // so the lockstep copy checks it (SM-07).
  if (PARA_SAFE_EN == 32'd1) begin : gen_safe_evt
    logic reg_safe_req_d;
    logic reg_safe_evt;

    // Request delay and event pulse flops.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_safe_evt
      if (!i_rst_n_apb) begin
        reg_safe_req_d <= 1'b0;
        reg_safe_evt   <= 1'b0;
      end
      else begin
        reg_safe_req_d <= i_safe_req_s;
        reg_safe_evt   <= i_safe_req_s & ~reg_safe_req_d;
      end
    end

    // Event to the system interrupts.
    assign w_safe_evt = reg_safe_evt;
  end
  else begin : gen_no_safe_evt
    // Safe state removed: no event.
    assign w_safe_evt = 1'b0;
  end

  // Pin interrupts: raw set by a detected event or an injection rising edge, only for pins of
  // LPARA_IRQ_PINS; status = raw AND enable; registered per-pin outputs (MFN-04).
  assign w_raw_set32 = (32'(w_evt & i_gpio_det_en_det[PARA_PIN_NUM-1:0])
                       | (w_irq_inj32 & ~reg_inj_d[31:0])) & LPARA_IRQ_PINS;
  assign w_irq_sts32 = w_irq_raw32 & w_irq_en32 & LPARA_IRQ_PINS;

  // System interrupts: events in gpio_sraw bit order, injection rising edges, status and the
  // combined output (MFN-05, MFN-14). LPARA_SYS_PRES keeps the bits of absent options at 0,
  // also for an injection (REQ-PARAM-002).
  assign w_sys_evt = {i_cfg_err_evt,
                      i_par_err_evt,
                      i_ochk_evt,
                      w_safe_evt,
                      w_dout_mis,
                      w_pd_miss,
                      w_lck_viol,
                      w_pm_evt,
                      i_cap_err,
                      i_cap_ovf};
  assign w_sys_set = (w_sys_evt | (w_sinj & ~reg_inj_d[LPARA_SYS_NUM+31:32]))
                   & LPARA_SYS_PRES[LPARA_SYS_NUM-1:0];
  assign w_ssts    = w_sraw & w_sen;

  // Injection delay and interrupt output flops.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_int
    if (!i_rst_n_apb) begin
      reg_inj_d   <= '0;
      reg_int_pin <= '0;
      reg_int_sys <= 1'b0;
    end
    else begin
      reg_inj_d   <= {w_sinj, w_irq_inj32};
      reg_int_pin <= w_irq_sts32[PARA_PIN_NUM-1:0];
      reg_int_sys <= |w_ssts;
    end
  end

  // Interrupt outputs.
  assign o_int_pin  = reg_int_pin;
  assign o_int_gpio = |reg_int_pin;
  assign o_int_sys  = reg_int_sys;

  // Edge counters: per pin of LPARA_CNT_PINS, the selected edge loads count + 1 (wraps at
  // 0xFFFFFFFF); the hardware load wins over a same-cycle software clear (MFN-06).
  for (genvar gen_idx = 0; gen_idx < PARA_PIN_NUM; gen_idx++) begin : gen_cnt
    if ((PARA_CNT_EN == 32'd1) && (LPARA_CNT_PINS[gen_idx] == 1'b1)) begin : gen_inc
      logic            w_cnt_edge;
      logic [3:0][7:0] w_byte_inc;
      logic [2:0]      w_byte_ones;
      logic [3:0]      w_byte_cy;

      // Selected counting edge of one pin.
      assign w_cnt_edge = i_gpio_cnt_en_en[gen_idx]
                        & ((i_gpio_cnt_both_both[gen_idx] & (w_rise[gen_idx] | w_fall[gen_idx]))
                        | (~i_gpio_cnt_both_both[gen_idx] & ~i_gpio_cnt_fall_fall[gen_idx]
                           & w_rise[gen_idx])
                        | (~i_gpio_cnt_both_both[gen_idx] & i_gpio_cnt_fall_fall[gen_idx]
                           & w_fall[gen_idx]));
      assign o_hw_we_gpio_ecnt_cnt[gen_idx]    = w_cnt_edge;

      // Count + 1 as a carry-select incrementer of 4 bytes: each byte computes its own + 1,
      // and takes it when every lower byte is all ones (DP-002, DEC-021).
      for (genvar gen_byte = 0; gen_byte < 4; gen_byte++) begin : gen_byte_inc
        assign w_byte_inc[gen_byte] = i_gpio_ecnt_cnt[gen_idx][8*gen_byte+:8] + 8'd1;
      end

      // All-ones flag of the three lower bytes (no byte follows the top byte).
      for (genvar gen_byte = 0; gen_byte < 3; gen_byte++) begin : gen_byte_ones
        assign w_byte_ones[gen_byte] = &i_gpio_ecnt_cnt[gen_idx][8*gen_byte+:8];
      end

      // Byte k takes its + 1 when bytes 0 to k-1 are all ones.
      assign w_byte_cy = {&w_byte_ones, &w_byte_ones[1:0], w_byte_ones[0], 1'b1};

      // Per byte, the incremented or the held value.
      for (genvar gen_byte = 0; gen_byte < 4; gen_byte++) begin : gen_sel
        assign o_hw_wdata_gpio_ecnt_cnt[gen_idx][8*gen_byte+:8] =
          w_byte_cy[gen_byte] ? w_byte_inc[gen_byte] : i_gpio_ecnt_cnt[gen_idx][8*gen_byte+:8];
      end
    end
    else begin : gen_no_inc
      // No incrementer for this pin.
      assign o_hw_we_gpio_ecnt_cnt[gen_idx]    = 1'b0;
      assign o_hw_wdata_gpio_ecnt_cnt[gen_idx] = '0;
    end
  end

  // Pattern match: per unit below PARA_PM_NUM, the masked pins compared with the value in AND
  // or OR mode, a registered match and an event on its false-to-true change (MFN-08).
  for (genvar gen_idx = 0; gen_idx < LPARA_PM_UNITS; gen_idx++) begin : gen_pm
    if (gen_idx < PARA_PM_NUM) begin : gen_unit
      logic [PARA_PIN_NUM-1:0] w_mask;
      logic [PARA_PIN_NUM-1:0] w_eq;
      logic                    w_en;
      logic                    w_any;
      logic                    w_match;
      logic                    reg_pm_match;

      // Settings of the unit; unit 1 uses the second register of each group.
      assign w_mask  = (gen_idx == 0) ? i_gpio_pm_mask_0_mask[PARA_PIN_NUM-1:0]
                                      : i_gpio_pm_mask_1_mask[PARA_PIN_NUM-1:0];
      assign w_eq    = ~(i_lvl_sync ^ ((gen_idx == 0) ? i_gpio_pm_val_0_val[PARA_PIN_NUM-1:0]
                                                     : i_gpio_pm_val_1_val[PARA_PIN_NUM-1:0]));
      assign w_en    = (gen_idx == 0) ? i_gpio_pm_ctrl_0_en : i_gpio_pm_ctrl_1_en;
      assign w_any   = (gen_idx == 0) ? i_gpio_pm_ctrl_0_any : i_gpio_pm_ctrl_1_any;
      assign w_match = w_en & i_vld_sync
                     & (w_any ? (|(w_eq & w_mask)) : (&(w_eq | ~w_mask)));

      // Registered match.
      always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_pm
        if (!i_rst_n_apb)
          reg_pm_match <= 1'b0;
        else
          reg_pm_match <= w_match;
      end

      // Match status and the event on a false-to-true change.
      assign w_pm_sts[gen_idx] = reg_pm_match;
      assign w_pm_evt[gen_idx] = w_match & ~reg_pm_match;
    end
    else begin : gen_no_unit
      // Absent unit.
      assign w_pm_sts[gen_idx] = 1'b0;
      assign w_pm_evt[gen_idx] = 1'b0;
    end
  end

  // Pattern-match status outputs.
  assign o_gpio_pm_sts_m0 = w_pm_sts[0];
  assign o_gpio_pm_sts_m1 = w_pm_sts[1];

  // Output DMA: pending flag (always set in free-running mode, set per trigger in triggered
  // mode, cleared by a completed handshake) and the requester u_hs_dma; a trigger that finds
  // the flag set is a missed trigger (MFN-09).
  if (PARA_DOUT_EN == 32'd1) begin : gen_dout
    logic reg_dout_pend;
    logic w_dout_done;
    logic w_dout_trig;

    // Trigger of the selected mode.
    assign w_dout_trig = i_gpio_dout_ctrl_trig ? i_dout_trig : 1'b1;
    assign w_dout_mis  = i_gpio_dout_ctrl_en & i_gpio_dout_ctrl_trig & i_dout_trig
                       & reg_dout_pend & ~w_dout_done;

    // Pending flag: off while disabled; set by the trigger; cleared on completion.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_dout_pend
      if (!i_rst_n_apb)
        reg_dout_pend <= 1'b0;
      else
        reg_dout_pend <= i_gpio_dout_ctrl_en & ((reg_dout_pend & ~w_dout_done) | w_dout_trig);
    end

    // Output DMA requester.
    m_gpio_hs u_hs_dma (
      .i_clk_apb   (i_clk_apb),
      .i_rst_n_apb (i_rst_n_apb),
      .i_en        (i_gpio_dout_ctrl_en),
      .i_pend      (reg_dout_pend),
      .o_done      (w_dout_done),
      .o_req       (o_dma_out_req),
      .i_ack       (i_dma_out_ack)
    );
  end
  else begin : gen_no_dout
    // Output DMA removed.
    assign o_dma_out_req = 1'b0;
    assign w_dout_mis    = 1'b0;
  end

  // Pin DMA: per channel below PARA_PDMA_NUM, the selected edge of the selected pin sets the
  // pending flag; an edge that finds it set is a miss; the requester u_hs_dma (MFN-10).
  for (genvar gen_idx = 0; gen_idx < LPARA_PDMA_UNITS; gen_idx++) begin : gen_pdma
    if (gen_idx < PARA_PDMA_NUM) begin : gen_ch
      logic       w_en;
      logic       w_fall_sel;
      logic [4:0] w_pin;
      logic       w_edge;
      logic       w_done;
      logic       reg_pd_pend;

      // Settings of the channel; the 5-bit pin index always addresses the 32-bit edge vectors.
      assign w_en       = (gen_idx == 0) ? i_gpio_pdma_ctrl_0_en : i_gpio_pdma_ctrl_1_en;
      assign w_fall_sel = (gen_idx == 0) ? i_gpio_pdma_ctrl_0_fall : i_gpio_pdma_ctrl_1_fall;
      assign w_pin      = (gen_idx == 0) ? i_gpio_pdma_ctrl_0_pin : i_gpio_pdma_ctrl_1_pin;
      assign w_edge     = w_en & (w_fall_sel ? w_fall32[w_pin] : w_rise32[w_pin]);
      assign w_pd_miss[gen_idx] = w_edge & reg_pd_pend & ~w_done;

      // Pending flag: off while disabled; set by the edge; cleared on completion.
      always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_pd_pend
        if (!i_rst_n_apb)
          reg_pd_pend <= 1'b0;
        else
          reg_pd_pend <= w_en & ((reg_pd_pend & ~w_done) | w_edge);
      end

      // Pin DMA requester of the channel.
      m_gpio_hs u_hs_dma (
        .i_clk_apb   (i_clk_apb),
        .i_rst_n_apb (i_rst_n_apb),
        .i_en        (w_en),
        .i_pend      (reg_pd_pend),
        .o_done      (w_done),
        .o_req       (o_dma_pin_req[gen_idx]),
        .i_ack       (i_dma_pin_ack[gen_idx])
      );
    end
    else begin : gen_no_ch
      // Absent channel.
      assign o_dma_pin_req[gen_idx] = 1'b0;
      assign w_pd_miss[gen_idx]     = 1'b0;
    end
  end

  // Wake clear: a delayed gpio_wake_clr write with no request in flight stores the mask and
  // toggles the request; the request is in flight until the synchronized acknowledge toggle
  // equals it (MFN-12). After a reset of either domain no write is accepted until the
  // synchronized clear ready flag is 1 (DEC-029). gpio_wake_sts shows the synchronized AON
  // wake status.
  if (PARA_WAKE_EN == 32'd1) begin : gen_wake
    logic                    reg_req_tgl;
    logic [PARA_PIN_NUM-1:0] reg_clr_mask;

    // Request toggle and bundled mask: loaded together when no request is in flight.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_wclr
      if (!i_rst_n_apb) begin
        reg_req_tgl  <= 1'b0;
        reg_clr_mask <= '0;
      end
      else if (w_ev_wclr && i_rdy_sync && (reg_req_tgl == i_ack_sync)) begin
        reg_req_tgl  <= ~reg_req_tgl;
        reg_clr_mask <= i_gpio_wake_clr_clr[PARA_PIN_NUM-1:0];
      end
      else begin
        reg_req_tgl  <= reg_req_tgl;
        reg_clr_mask <= reg_clr_mask;
      end
    end

    // Wake clear outputs and the synchronized status.
    assign o_clr_req_tgl        = reg_req_tgl;
    assign o_clr_mask           = reg_clr_mask;
    assign o_gpio_wake_sts_pin  = 32'(i_wake_sync);
  end
  else begin : gen_no_wake
    // Wake clear removed.
    assign o_clr_req_tgl        = 1'b0;
    assign o_clr_mask           = '0;
    assign o_gpio_wake_sts_pin  = '0;
  end

  // Safety registers (SM-10): a write of the key arms the next access; only then a write of the
  // watched pins, a clear or an injection is accepted. The watched pins keep a copy, and a field
  // that differs from it is restored, as for the lock.
  if (PARA_ASIL_TARGET != 32'd0) begin : gen_sfty
    logic                    reg_arm;
    logic [PARA_PIN_NUM-1:0] reg_sfty_pin;
    logic                    w_arm_nxt;
    logic                    w_ev_pin;
    logic                    w_ev_sclr;
    logic                    w_ev_inj;

    // Accepted writes: the event of the register while armed. Any access disarms.
    assign w_ev_pin  = reg_arm & reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_SFTY_PIN[15:0]);
    assign w_ev_sclr = reg_arm & reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_SFTY_CLR[15:0]);
    assign w_ev_inj  = reg_arm & reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_SFTY_INJ[15:0]);
    assign w_arm_nxt = (reg_wr_evt & (reg_wr_addr_d == LPARA_ADR_SFTY_KEY[15:0])
                        & (i_gpio_sfty_key_key == LPARA_SFTY_KEY))
                     | (reg_arm & ~reg_wr_evt & ~reg_rd_evt);

    // Armed flag and the accepted watched pins.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_sfty
      if (!i_rst_n_apb) begin
        reg_arm      <= 1'b0;
        reg_sfty_pin <= '0;
      end
      else begin
        reg_arm      <= w_arm_nxt;
        reg_sfty_pin <= w_ev_pin ? i_gpio_sfty_pin_pin[PARA_PIN_NUM-1:0] : reg_sfty_pin;
      end
    end

    // Restore of the field after a write without the key (upper bits kept).
    assign o_hw_we_gpio_sfty_pin_pin    = ~w_ev_pin
                                        & (|(i_gpio_sfty_pin_pin[PARA_PIN_NUM-1:0] ^ reg_sfty_pin));
    assign o_hw_wdata_gpio_sfty_pin_pin = (i_gpio_sfty_pin_pin & ~LPARA_PIN_MASK)
                                        | 32'(reg_sfty_pin);
    assign o_sfty_pin                   = reg_sfty_pin;
    assign o_sfty_clr                   = {LPARA_DET_NUM{w_ev_sclr}} & i_gpio_sfty_clr_clr;
    for (genvar gen_idx = 0; gen_idx < LPARA_DET_NUM; gen_idx++) begin : gen_det
      // Injection pulse of the selected detector.
      assign o_sfty_inj[gen_idx] = w_ev_inj & (32'(i_gpio_sfty_inj_det) == gen_idx);
    end
  end
  else begin : gen_no_sfty
    // No safety level: the safety registers have no effect.
    assign o_hw_we_gpio_sfty_pin_pin    = 1'b0;
    assign o_hw_wdata_gpio_sfty_pin_pin = '0;
    assign o_sfty_pin                   = '0;
    assign o_sfty_clr                   = '0;
    assign o_sfty_inj                   = '0;
  end

endmodule
