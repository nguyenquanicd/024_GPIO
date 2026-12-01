//------------------------------------------------------------------------------
// Copyright (c) 2026 [original rights holder]. All rights reserved.
//
// This RTL source code and the associated design are the proprietary
// and confidential information of [original rights holder].
// Any unauthorized use, reproduction, or disclosure is strictly prohibited.
//------------------------------------------------------------------------------
// Author          : Tan Luc
// Email           : [contact removed]
// Created Date    : 2026-03-24
// Description     : GPIO wrapper with APB CSR, interrupts and edge counters.
//
// Evolution History:
// Date         Version    Author           Description
// 2026-04-16   1.3        Duy Truong       Update APB for ticket #1429363.
// 2026-11-10   2.0        Luc Duy Tan      Add interrupt modes and edge counters.
// 2026-11-21   2.1        Claude (AI flow) Add pixel capture FIFO and DMA request.
//------------------------------------------------------------------------------
module m_legacy_gpio_wrap (
  /*AUTOINPUT("^i_gpio_osc_")*/
  // Beginning of automatic inputs (from unused autoinst inputs)
  input logic		i_gpio_osc_clk,		// To u_gpio_misc_0 of m_legacy_gpio_misc.v, ...
  input logic		i_gpio_osc_clk_rst_n,	// To u_gpio_misc_0 of m_legacy_gpio_misc.v, ...
  // End of automatics
  /*AUTOINPUT("^i_gpio_pclk")*/
  // Beginning of automatic inputs (from unused autoinst inputs)
  input logic		i_gpio_pclk,		// To u_gpio_csr of m_legacy_gpio_csr.v, ...
  input logic		i_gpio_pclk_rst_n,	// To u_gpio_csr of m_legacy_gpio_csr.v, ...
  // End of automatics

  input  logic [15:0] i_gpio_apb_paddr,
  input  logic        i_gpio_apb_penable,
  input  logic [2:0]  i_gpio_apb_pprot,
  input  logic        i_gpio_apb_psel,
  input  logic [3:0]  i_gpio_apb_pstrb,
  input  logic [31:0] i_gpio_apb_pwdata,
  input  logic        i_gpio_apb_pwrite,
  output logic [31:0] o_gpio_apb_prdata,
  output logic        o_gpio_apb_pready,
  output logic        o_gpio_apb_pslverr,

  input  logic        i_gpio_cap_strb,
  input  logic        i_gpio_dma_ack,
  output logic        o_gpio_dma_req,

  /*AUTOINPUT("^i_gpio_pad_")*/
  // Beginning of automatic inputs (from unused autoinst inputs)
  input logic [7:0]	i_gpio_pad_in,		// To u_gpio_misc_0 of m_legacy_gpio_misc.v, ...
  // End of automatics
  /*AUTOOUTPUT("^o_gpio_pad_")*/
  // Beginning of automatic outputs (from unused autoinst outputs)
  output logic [7:0]	o_gpio_pad_oe,		// From u_gpio_csr of m_legacy_gpio_csr.v
  output logic [7:0]	o_gpio_pad_out,		// From u_gpio_csr of m_legacy_gpio_csr.v
  // End of automatics

  /*AUTOOUTPUT("^o_gpio_int$")*/
  // Beginning of automatic outputs (from unused autoinst outputs)
  output logic		o_gpio_int,		// From u_gpio_int of m_legacy_gpio_int.v
  // End of automatics
  /*AUTOOUTPUT("^o_gpio_wake_int$")*/
  // Beginning of automatic outputs (from unused autoinst outputs)
  output logic		o_gpio_wake_int	// From u_gpio_int of m_legacy_gpio_int.v
  // End of automatics
  /*AUTOINPUT*/
  /*AUTOOUTPUT*/
  /*AUTOINOUT*/
);

  // tanld16: "Bus nội bộ nối CSR với tám khối misc và khối gom ngắt."
  wire [7:0]   w_gpio_cnt_en, w_gpio_cnt_fall, w_gpio_ctl_sync_en;
  wire [7:0]   w_gpio_in, w_gpio_int_sta, w_gpio_interrupt;
  wire [7:0]   w_gpio_int_en_intr, w_gpio_int_inj_intr, w_gpio_raw_int_intr;
  wire [7:0]   w_gpio_raw_int_we, w_gpio_raw_int_wdata, w_gpio_count_event;
  wire [15:0]  w_gpio_int_mode;
  wire [255:0] w_gpio_edge_count;
  wire         w_gpio_cap_ctl_en, w_gpio_cap_strb_sync, w_gpio_cap_fall, w_gpio_cap_wr;
  wire         w_gpio_cap_push, w_gpio_cap_empty, w_gpio_cap_full, w_gpio_cap_ovr_we;
  wire         w_gpio_dma_pop;
  /* verilator lint_off UNUSEDSIGNAL */
  wire         w_gpio_cap_ovr;
  /* verilator lint_on UNUSEDSIGNAL */
  wire [1:0]   w_gpio_cap_ctl_dly;
  wire [7:0]   w_gpio_cap_data;
  logic        reg_gpio_cap_strb_d;
  logic [3:0]  reg_gpio_cap_wr_pipe;
  logic [7:0]  reg_gpio_cap_fifo [0:3];
  logic [2:0]  reg_gpio_cap_wptr, reg_gpio_cap_rptr;
  logic [1:0]  reg_gpio_dma_state;
  /*AUTOWIRE*/
  /*AUTOREG*/

  /* AUTO_LISP(setq verilog-auto-input-ignore-regexp "^w_gpio_") */
  /* AUTO_LISP(setq verilog-auto-output-ignore-regexp "^w_gpio_") */

  /* m_legacy_gpio_csr AUTO_TEMPLATE (
    .i_clk_apb                              (i_gpio_pclk),
    .i_rst_n_apb                            (i_gpio_pclk_rst_n),
    .i_clk_reg                              (i_gpio_pclk),
    .i_rst_n_reg                            (i_gpio_pclk_rst_n),
    .i_apb_\(.*\)                           (i_gpio_apb_\1),
    .o_apb_\(.*\)                           (o_gpio_apb_\1),
    .i_protect_en                           (1'b0),
    .i_slverr_en                            (1'b0),
    .i_gpio_version_major                  (16'h0001),
    .i_gpio_version_minor                  (16'h0001),
    .i_gpio_in_in                           (w_gpio_in[]),
    .i_gpio_int_sta_intr_a                 (w_gpio_int_sta[]),
    .o_gpio_oe_en                           (o_gpio_pad_oe[]),
    .o_gpio_out_out                         (o_gpio_pad_out[]),
    .o_gpio_ctl_sync_en                    (w_gpio_ctl_sync_en[]),
    .o_gpio_int_en_intr_a                  (w_gpio_int_en_intr[]),
    .o_gpio_int_inj_intr_a                 (w_gpio_int_inj_intr[]),
    .o_gpio_int_mode_mode                  (w_gpio_int_mode[]),
    .o_gpio_cnt_en_en                      (w_gpio_cnt_en[]),
    .o_gpio_cnt_fall_fall                  (w_gpio_cnt_fall[]),
    .o_gpio_cap_ctl_dly                    (w_gpio_cap_ctl_dly[]),
    .o_gpio_cap_ctl_en                     (w_gpio_cap_ctl_en),
    .i_gpio_cap_sts_full                   (w_gpio_cap_full),
    .i_gpio_cap_sts_empty                  (w_gpio_cap_empty),
    .o_gpio_cap_sts_ovr                    (w_gpio_cap_ovr),
    .i_hw_wdata_gpio_cap_sts_ovr           (1'b1),
    .i_hw_we_gpio_cap_sts_ovr              (w_gpio_cap_ovr_we),
    .i_gpio_cap_sts_req                    (o_gpio_dma_req),
    .i_gpio_cap_data_data                  (w_gpio_cap_data[]),
    .o_gpio_raw_int_intr\([0-7]\)          (w_gpio_raw_int_intr[\1]),
    .i_hw_we_gpio_raw_int_intr\([0-7]\)    (w_gpio_raw_int_we[\1]),
    .i_hw_wdata_gpio_raw_int_intr\([0-7]\) (w_gpio_raw_int_wdata[\1]),
    .o_gpio_edge_count_\([0-7]\)_count         (w_gpio_edge_count[32*\1 +: 32]),
    .i_hw_we_gpio_edge_count_\([0-7]\)_count   (w_gpio_count_event[\1]),
    .i_hw_wdata_gpio_edge_count_\([0-7]\)_count (w_gpio_edge_count[32*\1 +: 32] + 32'd1),
  ); */
  m_legacy_gpio_csr u_gpio_csr (/*AUTOINST*/
			     // Outputs
			     .o_apb_pready	(o_gpio_apb_pready), // Templated
			     .o_apb_pslverr	(o_gpio_apb_pslverr), // Templated
			     .o_apb_prdata	(o_gpio_apb_prdata), // Templated
			     .o_gpio_oe_en	(o_gpio_pad_oe[7:0]), // Templated
			     .o_gpio_out_out	(o_gpio_pad_out[7:0]), // Templated
			     .o_gpio_ctl_sync_en(w_gpio_ctl_sync_en[7:0]), // Templated
			     .o_gpio_raw_int_intr7(w_gpio_raw_int_intr[7]), // Templated
			     .o_gpio_raw_int_intr6(w_gpio_raw_int_intr[6]), // Templated
			     .o_gpio_raw_int_intr5(w_gpio_raw_int_intr[5]), // Templated
			     .o_gpio_raw_int_intr4(w_gpio_raw_int_intr[4]), // Templated
			     .o_gpio_raw_int_intr3(w_gpio_raw_int_intr[3]), // Templated
			     .o_gpio_raw_int_intr2(w_gpio_raw_int_intr[2]), // Templated
			     .o_gpio_raw_int_intr1(w_gpio_raw_int_intr[1]), // Templated
			     .o_gpio_raw_int_intr0(w_gpio_raw_int_intr[0]), // Templated
			     .o_gpio_int_en_intr_a(w_gpio_int_en_intr[7:0]), // Templated
			     .o_gpio_int_inj_intr_a(w_gpio_int_inj_intr[7:0]), // Templated
			     .o_gpio_int_mode_mode(w_gpio_int_mode[15:0]), // Templated
			     .o_gpio_cnt_en_en	(w_gpio_cnt_en[7:0]), // Templated
			     .o_gpio_cnt_fall_fall(w_gpio_cnt_fall[7:0]), // Templated
			     .o_gpio_cap_ctl_dly(w_gpio_cap_ctl_dly[1:0]), // Templated
			     .o_gpio_cap_ctl_en(w_gpio_cap_ctl_en), // Templated
			     .o_gpio_cap_sts_ovr(w_gpio_cap_ovr), // Templated
			     .o_gpio_edge_count_0_count(w_gpio_edge_count[32*0 +: 32]), // Templated
			     .o_gpio_edge_count_1_count(w_gpio_edge_count[32*1 +: 32]), // Templated
			     .o_gpio_edge_count_2_count(w_gpio_edge_count[32*2 +: 32]), // Templated
			     .o_gpio_edge_count_3_count(w_gpio_edge_count[32*3 +: 32]), // Templated
			     .o_gpio_edge_count_4_count(w_gpio_edge_count[32*4 +: 32]), // Templated
			     .o_gpio_edge_count_5_count(w_gpio_edge_count[32*5 +: 32]), // Templated
			     .o_gpio_edge_count_6_count(w_gpio_edge_count[32*6 +: 32]), // Templated
			     .o_gpio_edge_count_7_count(w_gpio_edge_count[32*7 +: 32]), // Templated
			     // Inputs
			     .i_clk_apb		(i_gpio_pclk),	 // Templated
			     .i_rst_n_apb	(i_gpio_pclk_rst_n), // Templated
			     .i_clk_reg		(i_gpio_pclk),	 // Templated
			     .i_rst_n_reg	(i_gpio_pclk_rst_n), // Templated
			     .i_apb_psel	(i_gpio_apb_psel), // Templated
			     .i_apb_penable	(i_gpio_apb_penable), // Templated
			     .i_apb_pwrite	(i_gpio_apb_pwrite), // Templated
			     .i_apb_paddr	(i_gpio_apb_paddr), // Templated
			     .i_apb_pwdata	(i_gpio_apb_pwdata), // Templated
			     .i_apb_pstrb	(i_gpio_apb_pstrb), // Templated
			     .i_apb_pprot	(i_gpio_apb_pprot), // Templated
			     .i_protect_en	(1'b0),		 // Templated
			     .i_slverr_en	(1'b0),		 // Templated
			     .i_gpio_version_major(16'h0001),	 // Templated
			     .i_gpio_version_minor(16'h0001),	 // Templated
			     .i_gpio_in_in	(w_gpio_in[7:0]), // Templated
			     .i_hw_wdata_gpio_raw_int_intr7(w_gpio_raw_int_wdata[7]), // Templated
			     .i_hw_we_gpio_raw_int_intr7(w_gpio_raw_int_we[7]), // Templated
			     .i_hw_wdata_gpio_raw_int_intr6(w_gpio_raw_int_wdata[6]), // Templated
			     .i_hw_we_gpio_raw_int_intr6(w_gpio_raw_int_we[6]), // Templated
			     .i_hw_wdata_gpio_raw_int_intr5(w_gpio_raw_int_wdata[5]), // Templated
			     .i_hw_we_gpio_raw_int_intr5(w_gpio_raw_int_we[5]), // Templated
			     .i_hw_wdata_gpio_raw_int_intr4(w_gpio_raw_int_wdata[4]), // Templated
			     .i_hw_we_gpio_raw_int_intr4(w_gpio_raw_int_we[4]), // Templated
			     .i_hw_wdata_gpio_raw_int_intr3(w_gpio_raw_int_wdata[3]), // Templated
			     .i_hw_we_gpio_raw_int_intr3(w_gpio_raw_int_we[3]), // Templated
			     .i_hw_wdata_gpio_raw_int_intr2(w_gpio_raw_int_wdata[2]), // Templated
			     .i_hw_we_gpio_raw_int_intr2(w_gpio_raw_int_we[2]), // Templated
			     .i_hw_wdata_gpio_raw_int_intr1(w_gpio_raw_int_wdata[1]), // Templated
			     .i_hw_we_gpio_raw_int_intr1(w_gpio_raw_int_we[1]), // Templated
			     .i_hw_wdata_gpio_raw_int_intr0(w_gpio_raw_int_wdata[0]), // Templated
			     .i_hw_we_gpio_raw_int_intr0(w_gpio_raw_int_we[0]), // Templated
			     .i_gpio_int_sta_intr_a(w_gpio_int_sta[7:0]), // Templated
			     .i_gpio_cap_sts_full(w_gpio_cap_full), // Templated
			     .i_gpio_cap_sts_empty(w_gpio_cap_empty), // Templated
			     .i_hw_wdata_gpio_cap_sts_ovr(1'b1), // Templated
			     .i_hw_we_gpio_cap_sts_ovr(w_gpio_cap_ovr_we), // Templated
			     .i_gpio_cap_sts_req(o_gpio_dma_req), // Templated
			     .i_gpio_cap_data_data(w_gpio_cap_data[7:0]), // Templated
			     .i_hw_wdata_gpio_edge_count_0_count(w_gpio_edge_count[32*0 +: 32] + 32'd1), // Templated
			     .i_hw_we_gpio_edge_count_0_count(w_gpio_count_event[0]), // Templated
			     .i_hw_wdata_gpio_edge_count_1_count(w_gpio_edge_count[32*1 +: 32] + 32'd1), // Templated
			     .i_hw_we_gpio_edge_count_1_count(w_gpio_count_event[1]), // Templated
			     .i_hw_wdata_gpio_edge_count_2_count(w_gpio_edge_count[32*2 +: 32] + 32'd1), // Templated
			     .i_hw_we_gpio_edge_count_2_count(w_gpio_count_event[2]), // Templated
			     .i_hw_wdata_gpio_edge_count_3_count(w_gpio_edge_count[32*3 +: 32] + 32'd1), // Templated
			     .i_hw_we_gpio_edge_count_3_count(w_gpio_count_event[3]), // Templated
			     .i_hw_wdata_gpio_edge_count_4_count(w_gpio_edge_count[32*4 +: 32] + 32'd1), // Templated
			     .i_hw_we_gpio_edge_count_4_count(w_gpio_count_event[4]), // Templated
			     .i_hw_wdata_gpio_edge_count_5_count(w_gpio_edge_count[32*5 +: 32] + 32'd1), // Templated
			     .i_hw_we_gpio_edge_count_5_count(w_gpio_count_event[5]), // Templated
			     .i_hw_wdata_gpio_edge_count_6_count(w_gpio_edge_count[32*6 +: 32] + 32'd1), // Templated
			     .i_hw_we_gpio_edge_count_6_count(w_gpio_count_event[6]), // Templated
			     .i_hw_wdata_gpio_edge_count_7_count(w_gpio_edge_count[32*7 +: 32] + 32'd1), // Templated
			     .i_hw_we_gpio_edge_count_7_count(w_gpio_count_event[7])); // Templated

  /* m_legacy_gpio_misc AUTO_TEMPLATE (
    .i_osc_clk          (i_gpio_osc_clk),
    .i_osc_rstn         (i_gpio_osc_clk_rst_n),
    .i_bus_clk          (i_gpio_pclk),
    .i_bus_rstn         (i_gpio_pclk_rst_n),
    .i_gpio_pad_di      (i_gpio_pad_in[@]),
    .i_gpio_ctl_sync_en (w_gpio_ctl_sync_en[@]),
    .i_gpio_int_mode    (w_gpio_int_mode[2*@ +: 2]),
    .i_gpio_cnt_en      (w_gpio_cnt_en[@]),
    .i_gpio_cnt_fall    (w_gpio_cnt_fall[@]),
    .i_gpio_\(.*\)      (w_gpio_\1_intr[@]),
    .o_gpio_count_event (w_gpio_count_event[@]),
    .o_gpio_\(.*\)      (w_gpio_\1[@]),
  ); */
  m_legacy_gpio_misc u_gpio_misc_0 (/*AUTOINST*/
				 // Outputs
				 .o_gpio_raw_int_we	(w_gpio_raw_int_we[0]), // Templated
				 .o_gpio_raw_int_wdata	(w_gpio_raw_int_wdata[0]), // Templated
				 .o_gpio_int_sta	(w_gpio_int_sta[0]), // Templated
				 .o_gpio_interrupt	(w_gpio_interrupt[0]), // Templated
				 .o_gpio_in		(w_gpio_in[0]),	 // Templated
				 .o_gpio_count_event	(w_gpio_count_event[0]), // Templated
				 // Inputs
				 .i_osc_clk		(i_gpio_osc_clk), // Templated
				 .i_osc_rstn		(i_gpio_osc_clk_rst_n), // Templated
				 .i_bus_clk		(i_gpio_pclk),	 // Templated
				 .i_bus_rstn		(i_gpio_pclk_rst_n), // Templated
				 .i_gpio_pad_di		(i_gpio_pad_in[0]), // Templated
				 .i_gpio_ctl_sync_en	(w_gpio_ctl_sync_en[0]), // Templated
				 .i_gpio_int_en		(w_gpio_int_en_intr[0]), // Templated
				 .i_gpio_raw_int	(w_gpio_raw_int_intr[0]), // Templated
				 .i_gpio_int_inj	(w_gpio_int_inj_intr[0]), // Templated
				 .i_gpio_int_mode	(w_gpio_int_mode[2*0 +: 2]), // Templated
				 .i_gpio_cnt_en		(w_gpio_cnt_en[0]), // Templated
				 .i_gpio_cnt_fall	(w_gpio_cnt_fall[0])); // Templated
  m_legacy_gpio_misc u_gpio_misc_1 (/*AUTOINST*/
				 // Outputs
				 .o_gpio_raw_int_we	(w_gpio_raw_int_we[1]), // Templated
				 .o_gpio_raw_int_wdata	(w_gpio_raw_int_wdata[1]), // Templated
				 .o_gpio_int_sta	(w_gpio_int_sta[1]), // Templated
				 .o_gpio_interrupt	(w_gpio_interrupt[1]), // Templated
				 .o_gpio_in		(w_gpio_in[1]),	 // Templated
				 .o_gpio_count_event	(w_gpio_count_event[1]), // Templated
				 // Inputs
				 .i_osc_clk		(i_gpio_osc_clk), // Templated
				 .i_osc_rstn		(i_gpio_osc_clk_rst_n), // Templated
				 .i_bus_clk		(i_gpio_pclk),	 // Templated
				 .i_bus_rstn		(i_gpio_pclk_rst_n), // Templated
				 .i_gpio_pad_di		(i_gpio_pad_in[1]), // Templated
				 .i_gpio_ctl_sync_en	(w_gpio_ctl_sync_en[1]), // Templated
				 .i_gpio_int_en		(w_gpio_int_en_intr[1]), // Templated
				 .i_gpio_raw_int	(w_gpio_raw_int_intr[1]), // Templated
				 .i_gpio_int_inj	(w_gpio_int_inj_intr[1]), // Templated
				 .i_gpio_int_mode	(w_gpio_int_mode[2*1 +: 2]), // Templated
				 .i_gpio_cnt_en		(w_gpio_cnt_en[1]), // Templated
				 .i_gpio_cnt_fall	(w_gpio_cnt_fall[1])); // Templated
  m_legacy_gpio_misc u_gpio_misc_2 (/*AUTOINST*/
				 // Outputs
				 .o_gpio_raw_int_we	(w_gpio_raw_int_we[2]), // Templated
				 .o_gpio_raw_int_wdata	(w_gpio_raw_int_wdata[2]), // Templated
				 .o_gpio_int_sta	(w_gpio_int_sta[2]), // Templated
				 .o_gpio_interrupt	(w_gpio_interrupt[2]), // Templated
				 .o_gpio_in		(w_gpio_in[2]),	 // Templated
				 .o_gpio_count_event	(w_gpio_count_event[2]), // Templated
				 // Inputs
				 .i_osc_clk		(i_gpio_osc_clk), // Templated
				 .i_osc_rstn		(i_gpio_osc_clk_rst_n), // Templated
				 .i_bus_clk		(i_gpio_pclk),	 // Templated
				 .i_bus_rstn		(i_gpio_pclk_rst_n), // Templated
				 .i_gpio_pad_di		(i_gpio_pad_in[2]), // Templated
				 .i_gpio_ctl_sync_en	(w_gpio_ctl_sync_en[2]), // Templated
				 .i_gpio_int_en		(w_gpio_int_en_intr[2]), // Templated
				 .i_gpio_raw_int	(w_gpio_raw_int_intr[2]), // Templated
				 .i_gpio_int_inj	(w_gpio_int_inj_intr[2]), // Templated
				 .i_gpio_int_mode	(w_gpio_int_mode[2*2 +: 2]), // Templated
				 .i_gpio_cnt_en		(w_gpio_cnt_en[2]), // Templated
				 .i_gpio_cnt_fall	(w_gpio_cnt_fall[2])); // Templated
  m_legacy_gpio_misc u_gpio_misc_3 (/*AUTOINST*/
				 // Outputs
				 .o_gpio_raw_int_we	(w_gpio_raw_int_we[3]), // Templated
				 .o_gpio_raw_int_wdata	(w_gpio_raw_int_wdata[3]), // Templated
				 .o_gpio_int_sta	(w_gpio_int_sta[3]), // Templated
				 .o_gpio_interrupt	(w_gpio_interrupt[3]), // Templated
				 .o_gpio_in		(w_gpio_in[3]),	 // Templated
				 .o_gpio_count_event	(w_gpio_count_event[3]), // Templated
				 // Inputs
				 .i_osc_clk		(i_gpio_osc_clk), // Templated
				 .i_osc_rstn		(i_gpio_osc_clk_rst_n), // Templated
				 .i_bus_clk		(i_gpio_pclk),	 // Templated
				 .i_bus_rstn		(i_gpio_pclk_rst_n), // Templated
				 .i_gpio_pad_di		(i_gpio_pad_in[3]), // Templated
				 .i_gpio_ctl_sync_en	(w_gpio_ctl_sync_en[3]), // Templated
				 .i_gpio_int_en		(w_gpio_int_en_intr[3]), // Templated
				 .i_gpio_raw_int	(w_gpio_raw_int_intr[3]), // Templated
				 .i_gpio_int_inj	(w_gpio_int_inj_intr[3]), // Templated
				 .i_gpio_int_mode	(w_gpio_int_mode[2*3 +: 2]), // Templated
				 .i_gpio_cnt_en		(w_gpio_cnt_en[3]), // Templated
				 .i_gpio_cnt_fall	(w_gpio_cnt_fall[3])); // Templated
  m_legacy_gpio_misc u_gpio_misc_4 (/*AUTOINST*/
				 // Outputs
				 .o_gpio_raw_int_we	(w_gpio_raw_int_we[4]), // Templated
				 .o_gpio_raw_int_wdata	(w_gpio_raw_int_wdata[4]), // Templated
				 .o_gpio_int_sta	(w_gpio_int_sta[4]), // Templated
				 .o_gpio_interrupt	(w_gpio_interrupt[4]), // Templated
				 .o_gpio_in		(w_gpio_in[4]),	 // Templated
				 .o_gpio_count_event	(w_gpio_count_event[4]), // Templated
				 // Inputs
				 .i_osc_clk		(i_gpio_osc_clk), // Templated
				 .i_osc_rstn		(i_gpio_osc_clk_rst_n), // Templated
				 .i_bus_clk		(i_gpio_pclk),	 // Templated
				 .i_bus_rstn		(i_gpio_pclk_rst_n), // Templated
				 .i_gpio_pad_di		(i_gpio_pad_in[4]), // Templated
				 .i_gpio_ctl_sync_en	(w_gpio_ctl_sync_en[4]), // Templated
				 .i_gpio_int_en		(w_gpio_int_en_intr[4]), // Templated
				 .i_gpio_raw_int	(w_gpio_raw_int_intr[4]), // Templated
				 .i_gpio_int_inj	(w_gpio_int_inj_intr[4]), // Templated
				 .i_gpio_int_mode	(w_gpio_int_mode[2*4 +: 2]), // Templated
				 .i_gpio_cnt_en		(w_gpio_cnt_en[4]), // Templated
				 .i_gpio_cnt_fall	(w_gpio_cnt_fall[4])); // Templated
  m_legacy_gpio_misc u_gpio_misc_5 (/*AUTOINST*/
				 // Outputs
				 .o_gpio_raw_int_we	(w_gpio_raw_int_we[5]), // Templated
				 .o_gpio_raw_int_wdata	(w_gpio_raw_int_wdata[5]), // Templated
				 .o_gpio_int_sta	(w_gpio_int_sta[5]), // Templated
				 .o_gpio_interrupt	(w_gpio_interrupt[5]), // Templated
				 .o_gpio_in		(w_gpio_in[5]),	 // Templated
				 .o_gpio_count_event	(w_gpio_count_event[5]), // Templated
				 // Inputs
				 .i_osc_clk		(i_gpio_osc_clk), // Templated
				 .i_osc_rstn		(i_gpio_osc_clk_rst_n), // Templated
				 .i_bus_clk		(i_gpio_pclk),	 // Templated
				 .i_bus_rstn		(i_gpio_pclk_rst_n), // Templated
				 .i_gpio_pad_di		(i_gpio_pad_in[5]), // Templated
				 .i_gpio_ctl_sync_en	(w_gpio_ctl_sync_en[5]), // Templated
				 .i_gpio_int_en		(w_gpio_int_en_intr[5]), // Templated
				 .i_gpio_raw_int	(w_gpio_raw_int_intr[5]), // Templated
				 .i_gpio_int_inj	(w_gpio_int_inj_intr[5]), // Templated
				 .i_gpio_int_mode	(w_gpio_int_mode[2*5 +: 2]), // Templated
				 .i_gpio_cnt_en		(w_gpio_cnt_en[5]), // Templated
				 .i_gpio_cnt_fall	(w_gpio_cnt_fall[5])); // Templated
  m_legacy_gpio_misc u_gpio_misc_6 (/*AUTOINST*/
				 // Outputs
				 .o_gpio_raw_int_we	(w_gpio_raw_int_we[6]), // Templated
				 .o_gpio_raw_int_wdata	(w_gpio_raw_int_wdata[6]), // Templated
				 .o_gpio_int_sta	(w_gpio_int_sta[6]), // Templated
				 .o_gpio_interrupt	(w_gpio_interrupt[6]), // Templated
				 .o_gpio_in		(w_gpio_in[6]),	 // Templated
				 .o_gpio_count_event	(w_gpio_count_event[6]), // Templated
				 // Inputs
				 .i_osc_clk		(i_gpio_osc_clk), // Templated
				 .i_osc_rstn		(i_gpio_osc_clk_rst_n), // Templated
				 .i_bus_clk		(i_gpio_pclk),	 // Templated
				 .i_bus_rstn		(i_gpio_pclk_rst_n), // Templated
				 .i_gpio_pad_di		(i_gpio_pad_in[6]), // Templated
				 .i_gpio_ctl_sync_en	(w_gpio_ctl_sync_en[6]), // Templated
				 .i_gpio_int_en		(w_gpio_int_en_intr[6]), // Templated
				 .i_gpio_raw_int	(w_gpio_raw_int_intr[6]), // Templated
				 .i_gpio_int_inj	(w_gpio_int_inj_intr[6]), // Templated
				 .i_gpio_int_mode	(w_gpio_int_mode[2*6 +: 2]), // Templated
				 .i_gpio_cnt_en		(w_gpio_cnt_en[6]), // Templated
				 .i_gpio_cnt_fall	(w_gpio_cnt_fall[6])); // Templated
  m_legacy_gpio_misc u_gpio_misc_7 (/*AUTOINST*/
				 // Outputs
				 .o_gpio_raw_int_we	(w_gpio_raw_int_we[7]), // Templated
				 .o_gpio_raw_int_wdata	(w_gpio_raw_int_wdata[7]), // Templated
				 .o_gpio_int_sta	(w_gpio_int_sta[7]), // Templated
				 .o_gpio_interrupt	(w_gpio_interrupt[7]), // Templated
				 .o_gpio_in		(w_gpio_in[7]),	 // Templated
				 .o_gpio_count_event	(w_gpio_count_event[7]), // Templated
				 // Inputs
				 .i_osc_clk		(i_gpio_osc_clk), // Templated
				 .i_osc_rstn		(i_gpio_osc_clk_rst_n), // Templated
				 .i_bus_clk		(i_gpio_pclk),	 // Templated
				 .i_bus_rstn		(i_gpio_pclk_rst_n), // Templated
				 .i_gpio_pad_di		(i_gpio_pad_in[7]), // Templated
				 .i_gpio_ctl_sync_en	(w_gpio_ctl_sync_en[7]), // Templated
				 .i_gpio_int_en		(w_gpio_int_en_intr[7]), // Templated
				 .i_gpio_raw_int	(w_gpio_raw_int_intr[7]), // Templated
				 .i_gpio_int_inj	(w_gpio_int_inj_intr[7]), // Templated
				 .i_gpio_int_mode	(w_gpio_int_mode[2*7 +: 2]), // Templated
				 .i_gpio_cnt_en		(w_gpio_cnt_en[7]), // Templated
				 .i_gpio_cnt_fall	(w_gpio_cnt_fall[7])); // Templated

  /* m_legacy_gpio_int AUTO_TEMPLATE (
    .i_gpio_int_in   (w_gpio_interrupt[]),
    .o_gpio_int_out  (o_gpio_int),
    .o_gpio_wake_int (o_gpio_wake_int),
  ); */
  m_legacy_gpio_int u_gpio_int (/*AUTOINST*/
			     // Outputs
			     .o_gpio_int_out	(o_gpio_int),	 // Templated
			     .o_gpio_wake_int	(o_gpio_wake_int), // Templated
			     // Inputs
			     .i_gpio_int_in	(w_gpio_interrupt[7:0])); // Templated

  // Capture strobe: synchronize the pad on PCLK; the pixel event is its falling edge.
  m_legacy_lib_sync_rising_edge_async_reset_n u_cap_strb_sync (
    .i_clk           (i_gpio_pclk),
    .i_async         (i_gpio_cap_strb),
    .i_async_reset_n (i_gpio_pclk_rst_n),
    .o_sync          (w_gpio_cap_strb_sync)
  );

  localparam logic [1:0] LPARA_DMA_ST_IDLE     = 2'd0;
  localparam logic [1:0] LPARA_DMA_ST_REQ      = 2'd1;
  localparam logic [1:0] LPARA_DMA_ST_WAIT_LOW = 2'd2;

  // Delayed copy of the synchronized strobe, used to detect the falling edge.
  always_ff @(posedge i_gpio_pclk or negedge i_gpio_pclk_rst_n) begin
    if (!i_gpio_pclk_rst_n)
      reg_gpio_cap_strb_d <= 1'b0;
    else
      reg_gpio_cap_strb_d <= w_gpio_cap_strb_sync;
  end
  assign w_gpio_cap_fall = reg_gpio_cap_strb_d & ~w_gpio_cap_strb_sync;

  // Write strobe pipeline: one fixed stage plus dly extra stages; cleared while the capture is disabled.
  always_ff @(posedge i_gpio_pclk or negedge i_gpio_pclk_rst_n) begin
    if (!i_gpio_pclk_rst_n)
      reg_gpio_cap_wr_pipe <= 4'b0000;
    else if (!w_gpio_cap_ctl_en)
      reg_gpio_cap_wr_pipe <= 4'b0000;
    else
      reg_gpio_cap_wr_pipe <= {reg_gpio_cap_wr_pipe[2:0], w_gpio_cap_fall};
  end
  assign w_gpio_cap_wr = reg_gpio_cap_wr_pipe[w_gpio_cap_ctl_dly] & w_gpio_cap_ctl_en;

  // Pixel FIFO, 4 entries of 8 bit; each pointer has one wrap bit; a write into a full FIFO is dropped.
  assign w_gpio_cap_empty = (reg_gpio_cap_wptr == reg_gpio_cap_rptr);
  assign w_gpio_cap_full = (reg_gpio_cap_wptr[1:0] == reg_gpio_cap_rptr[1:0]) & (reg_gpio_cap_wptr[2] != reg_gpio_cap_rptr[2]);
  assign w_gpio_cap_push = w_gpio_cap_wr & ~w_gpio_cap_full;
  assign w_gpio_cap_ovr_we = w_gpio_cap_wr & w_gpio_cap_full;
  assign w_gpio_dma_pop = (reg_gpio_dma_state[0] & i_gpio_dma_ack) | (i_gpio_apb_psel & i_gpio_apb_penable & ~i_gpio_apb_pwrite & (i_gpio_apb_paddr == 16'h0044) & o_gpio_apb_pready);
  assign w_gpio_cap_data = w_gpio_cap_empty ? 8'h00 : reg_gpio_cap_fifo[reg_gpio_cap_rptr[1:0]];

  // FIFO storage and pointers; a disabled capture flushes the FIFO, the entry is removed on the DMA acknowledge.
  always_ff @(posedge i_gpio_pclk or negedge i_gpio_pclk_rst_n) begin
    if (!i_gpio_pclk_rst_n) begin
      reg_gpio_cap_wptr <= 3'd0;
      reg_gpio_cap_rptr <= 3'd0;
      reg_gpio_cap_fifo[0] <= 8'h00;
      reg_gpio_cap_fifo[1] <= 8'h00;
      reg_gpio_cap_fifo[2] <= 8'h00;
      reg_gpio_cap_fifo[3] <= 8'h00;
    end else if (!w_gpio_cap_ctl_en) begin
      reg_gpio_cap_wptr <= 3'd0;
      reg_gpio_cap_rptr <= 3'd0;
    end else begin
      if (w_gpio_cap_push) begin
        reg_gpio_cap_fifo[reg_gpio_cap_wptr[1:0]] <= w_gpio_in[7:0];
        reg_gpio_cap_wptr <= reg_gpio_cap_wptr + 3'd1;
      end
      if (w_gpio_dma_pop)
        reg_gpio_cap_rptr <= reg_gpio_cap_rptr + 3'd1;
    end
  end

  // DMA 4-phase handshake: request while the FIFO is not empty, wait for the acknowledge, release, wait for its fall.
  always_ff @(posedge i_gpio_pclk or negedge i_gpio_pclk_rst_n) begin
    if (!i_gpio_pclk_rst_n)
      reg_gpio_dma_state <= LPARA_DMA_ST_IDLE;
    else if (!w_gpio_cap_ctl_en)
      reg_gpio_dma_state <= LPARA_DMA_ST_IDLE;
    else begin
      case (reg_gpio_dma_state)
        LPARA_DMA_ST_IDLE: begin
          // 4-phase rule: a new request starts only while the acknowledge is low (findings F-001, F-002).
          if (!w_gpio_cap_empty && !i_gpio_dma_ack)
            reg_gpio_dma_state <= LPARA_DMA_ST_REQ;
        end
        LPARA_DMA_ST_REQ: begin
          if (i_gpio_dma_ack)
            reg_gpio_dma_state <= LPARA_DMA_ST_WAIT_LOW;
        end
        LPARA_DMA_ST_WAIT_LOW: begin
          if (!i_gpio_dma_ack)
            reg_gpio_dma_state <= LPARA_DMA_ST_IDLE;
        end
        default: reg_gpio_dma_state <= LPARA_DMA_ST_IDLE;
      endcase
    end
  end
  assign o_gpio_dma_req = reg_gpio_dma_state[0];

endmodule : m_legacy_gpio_wrap

// Local Variables:
// verilog-library-directories: ("." "..")
// verilog-library-extensions: (".v" ".sv" ".svh")
// verilog-auto-read-includes: t
// verilog-auto-star-expand: nil
// End:
