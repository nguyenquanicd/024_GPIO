/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : GPIO 2.1 synchronizer bank: one library synchronizer cell for each bit, or two
 *                (SM-11). All synchronizers of the control, capture and always-on logic are in
 *                such banks, outside the logic that uses them. With two cells a difference of 4
 *                cycles in a row on a watched bit is an error; the users of the bank take a new
 *                level only when both results agree.
 */
`timescale 1ns/1ps

module m_gpio_sync #(
  // Parameter Description: number of synchronized bits.
  // Parameter values: 1 or more; default is 1.
  // Parameter unit: bit
  parameter logic [31:0] PARA_WIDTH = 1,
  // Parameter Description: second synchronizer per bit and the difference check present.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_DUAL_EN = 0,
  // Parameter Description: flops per synchronizer (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2,
  localparam logic [31:0] LPARA_LIMIT = 3
) (
  // Destination clock and reset
  input  wire                   i_clk_dst,
  input  wire                   i_rst_n_dst,

  // Asynchronous input bits of the first and of the second synchronizers (i_d_r is not used with
  // one per bit) and the result of both (equal with one per bit)
  input  wire  [PARA_WIDTH-1:0] i_d,
  input  wire  [PARA_WIDTH-1:0] i_d_r,
  output logic [PARA_WIDTH-1:0] o_q,
  output logic [PARA_WIDTH-1:0] o_q_r,

  // Difference check: watched bits, one-cycle error injection and the error
  input  wire  [PARA_WIDTH-1:0] i_chk,
  input  wire                   i_inj,
  output logic                  o_err
);

  // Synchronizers u_sync: one library cell per bit.
  for (genvar gen_idx = 0; gen_idx < PARA_WIDTH; gen_idx++) begin : gen_bit
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL (32'd0),
      .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
    ) u_sync (
      .i_clk_dst   (i_clk_dst),
      .i_rst_n_dst (i_rst_n_dst),
      .i_d         (i_d[gen_idx]),
      .o_q         (o_q[gen_idx])
    );
  end

  if (PARA_DUAL_EN == 32'd1) begin : gen_dual
    logic [PARA_WIDTH-1:0] w_hit;
    logic                  reg_err;
    logic                  reg_inj;

    for (genvar gen_idx = 0; gen_idx < PARA_WIDTH; gen_idx++) begin : gen_bit_r
      logic [1:0] reg_diff_cnt;
      logic       w_diff;

      // Second synchronizer of the bit.
      m_vlsit_afifo_cell_sync #(
        .PARA_AFIFO_CELL_RST_VAL (32'd0),
        .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
      ) u_dont_touch_sync_r (
        .i_clk_dst   (i_clk_dst),
        .i_rst_n_dst (i_rst_n_dst),
        .i_d         (i_d_r[gen_idx]),
        .o_q         (o_q_r[gen_idx])
      );

      // Difference of a watched bit, and its fourth cycle in a row. An injection inverts the
      // compare of bit 0 until it is found, so it tests the filter too.
      assign w_diff         = (i_chk[gen_idx] & (o_q[gen_idx] ^ o_q_r[gen_idx]))
                            ^ ((gen_idx == 0) & reg_inj);
      // Error of the bit in the fourth cycle.
      assign w_hit[gen_idx] = w_diff & (reg_diff_cnt == LPARA_LIMIT[1:0]);

      // Cycle counter of the difference: restarts without a difference, stops at 3.
      always_ff @(posedge i_clk_dst, negedge i_rst_n_dst) begin : p_ff_diff
        if (!i_rst_n_dst)
          reg_diff_cnt <= '0;
        else begin
          casez ({w_diff, w_hit[gen_idx]})
            2'b0?:   reg_diff_cnt <= '0;
            2'b10:   reg_diff_cnt <= reg_diff_cnt + 2'd1;
            default: reg_diff_cnt <= reg_diff_cnt;
          endcase
        end
      end
    end

    // Registered error of the bank and the pending injection, which ends with the error.
    always_ff @(posedge i_clk_dst, negedge i_rst_n_dst) begin : p_ff_err
      if (!i_rst_n_dst) begin
        reg_err <= 1'b0;
        reg_inj <= 1'b0;
      end
      else begin
        reg_err <= |w_hit;
        reg_inj <= i_inj | (reg_inj & ~(|w_hit));
      end
    end
    // Error output of the bank.
    assign o_err = reg_err;
  end
  else begin : gen_single
    // One synchronizer per bit: both results are the same and no error exists.
    assign o_q_r = o_q;
    assign o_err = 1'b0;
  end

endmodule
