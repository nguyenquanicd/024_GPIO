/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-27
 * Description  : Level path reset of the GPIO always-on input path (DEC-031): the synchronized AON
 *                reset delayed by a synchronizer of CLK-AON. Its output falls at least one AON
 *                cycle after i_rst_n_aon, so the valid flag of u_aon falls before the levels are
 *                cleared; both edges are synchronous to i_clk_aon. The synchronizer has no reset:
 *                before its first clock edges after power-up the level path is undefined, and
 *                u_ctrl ignores it while the valid flag is 0. In scan mode the output is the
 *                reset input pin, so the reset stays controllable (RST-04).
 */
`timescale 1ns/1ps

module m_gpio_rst_lvl #(
  // Parameter Description: flops of the reset delay, the same as per synchronizer (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2
) (
  // Clock and the synchronized AON reset
  input  wire  i_clk_aon,
  input  wire  i_rst_n_aon,

  // Reset input pin and scan mode
  input  wire  i_rst_n_pin,
  input  wire  i_dft_scan_mode,

  // Delayed reset of the level path
  output logic o_rst_n_lvl
);

  logic reg_rst_seen;
  logic w_rst_n_dly;

  // Scan bypass: the reset input pin controls the level path directly in scan mode.
  assign o_rst_n_lvl = i_dft_scan_mode ? i_rst_n_pin : w_rst_n_dly;

  // Reset copy: 0 at once when the AON reset asserts, 1 one cycle after it is released. The
  // synchronizer samples this flop, so the reset net itself is used only as a reset.
  always_ff @(posedge i_clk_aon, negedge i_rst_n_aon) begin : p_ff_rst_seen
    if (!i_rst_n_aon) begin
      reg_rst_seen <= 1'b0;
    end else begin
      reg_rst_seen <= 1'b1;
    end
  end

  // Reset delay u_sync_rst: the reset copy is its data; its own reset is off.
  m_vlsit_afifo_cell_sync #(
    .PARA_AFIFO_CELL_RST_VAL (32'd0),
    .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
  ) u_sync_rst (
    .i_clk_dst   (i_clk_aon),
    .i_rst_n_dst (1'b1),
    .i_d         (reg_rst_seen),
    .o_q         (w_rst_n_dly)
  );

endmodule
