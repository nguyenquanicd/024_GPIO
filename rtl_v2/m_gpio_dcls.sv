/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-28
 * Description  : GPIO 2.1 lockstep support (SM-07, SM-08): it delays the inputs of the copy by two
 *                cycles, releases the reset of the copy exactly two cycles after the main logic,
 *                and compares the outputs of the copy with the main outputs of two cycles before.
 *                All signals belong to one clock domain; the two reset inputs come from two
 *                independent reset synchronizers of that domain. The lowest PARA_FILT_W outputs
 *                can fall without a clock: they pass synchronizers and are compared with a filter
 *                of 4 cycles (DEC-047).
 */
`timescale 1ns/1ps

module m_gpio_dcls #(
  // Parameter Description: width of the input bundle of the copy.
  // Parameter values: 1 or more; default is 1.
  // Parameter unit: bit
  parameter logic [31:0] PARA_IN_W = 1,
  // Parameter Description: width of the compared output bundle.
  // Parameter values: 2 or more; default is 2.
  // Parameter unit: bit
  parameter logic [31:0] PARA_OUT_W = 2,
  // Parameter Description: number of compared outputs with the filter, from bit 0.
  // Parameter values: 0 to PARA_OUT_W - 1; default is 0.
  // Parameter unit: bit
  parameter logic [31:0] PARA_FILT_W = 0,
  // Parameter Description: flops per synchronizer of the filtered outputs (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2,
  localparam logic [31:0] LPARA_DLY_W = (LPARA_SYNC_TYPE - 32'd1) * PARA_FILT_W,
  localparam logic [31:0] LPARA_LIMIT = 3,
  localparam logic [31:0] LPARA_CMP_W = PARA_OUT_W - PARA_FILT_W
) (
  // Clock, reset of the main logic and of the copy, scan mode
  input  wire                   i_clk_cmp,
  input  wire                   i_rst_n_m,
  input  wire                   i_rst_n_c,
  input  wire                   i_dft_scan_mode,

  // Input bundle of the main logic, and the same two cycles later for the copy
  input  wire  [PARA_IN_W-1:0]  i_in,
  output logic [PARA_IN_W-1:0]  o_in_d,

  // Reset of the copy, released two cycles after the main logic
  output logic                  o_rst_n_copy,

  // Output bundles of the main logic and of the copy
  input  wire  [PARA_OUT_W-1:0] i_out_m,
  input  wire  [PARA_OUT_W-1:0] i_out_c,

  // One-cycle requests: error injection into the output compare and into the reset compare
  input  wire                   i_inj_cmp,
  input  wire                   i_inj_rst,

  // Compare running, compare not started in time (level, not reset by the copy), output difference
  // and reset difference
  output logic                  o_run,
  output logic                  o_dead,
  output logic                  o_cmp_err,
  output logic                  o_rst_err
);

  logic [PARA_IN_W-1:0]   reg_in_d1;
  logic [PARA_IN_W-1:0]   reg_in_d2;
  logic [PARA_OUT_W-1:0]  reg_out_d1;
  logic [PARA_OUT_W-1:0]  reg_out_d2;
  logic [LPARA_CMP_W-1:0] w_diff;
  logic                   reg_seen_m;
  logic                   reg_seen_c;
  logic                   reg_rel;
  logic [3:0]             reg_start_cnt;
  logic                   w_run;
  logic [4:0]             reg_dead_cnt;
  logic [1:0]             reg_rst_cnt;
  logic                   w_rst_diff;
  logic                   w_filt_err;
  logic                   reg_cmp_err;
  logic                   reg_rst_err;
  logic                   reg_inj_rst;
  logic                   w_rst_hit;

  // Input delay of the copy: two flops, released together with the main logic, so the copy gets
  // the first input of the main logic in its own first cycle.
  always_ff @(posedge i_clk_cmp, negedge i_rst_n_m) begin : p_ff_in_dly
    if (!i_rst_n_m) begin
      reg_in_d1 <= '0;
      reg_in_d2 <= '0;
    end
    else begin
      reg_in_d1 <= i_in;
      reg_in_d2 <= reg_in_d1;
    end
  end

  // Release seen by the main reset synchronizer.
  always_ff @(posedge i_clk_cmp, negedge i_rst_n_m) begin : p_ff_seen_m
    if (!i_rst_n_m)
      reg_seen_m <= 1'b0;
    else
      reg_seen_m <= 1'b1;
  end

  // Release of the copy: two cycles after the main logic. Only the reset synchronizer of the copy
  // can assert it again, so a wrong reset of the main logic alone is seen as a difference.
  always_ff @(posedge i_clk_cmp, negedge i_rst_n_c) begin : p_ff_rel
    if (!i_rst_n_c) begin
      reg_seen_c <= 1'b0;
      reg_rel    <= 1'b0;
    end
    else begin
      reg_seen_c <= 1'b1;
      reg_rel    <= reg_rel | reg_seen_m;
    end
  end

  // Copy interface: delayed inputs, and the reset with the scan bypass (RST-04).
  assign o_in_d       = reg_in_d2;
  assign o_rst_n_copy = i_dft_scan_mode ? i_rst_n_c : reg_rel;

  // Output delay of the main logic.
  always_ff @(posedge i_clk_cmp, negedge i_rst_n_c) begin : p_ff_out_dly
    if (!i_rst_n_c) begin
      reg_out_d1 <= '0;
      reg_out_d2 <= '0;
    end
    else begin
      reg_out_d1 <= i_out_m;
      reg_out_d2 <= reg_out_d1;
    end
  end

  // Compare enable: bit 3 of the counter, on after 8 cycles, when all delays hold values after
  // the reset. It is a flop, so it can cross to another domain.
  assign w_run = reg_start_cnt[3];
  assign o_run = w_run;
  // Start counter: counts the cycles after the reset and stops at 8.
  always_ff @(posedge i_clk_cmp, negedge i_rst_n_c) begin : p_ff_start
    if (!i_rst_n_c)
      reg_start_cnt <= '0;
    else if (w_run)
      reg_start_cnt <= reg_start_cnt;
    else
      reg_start_cnt <= reg_start_cnt + 4'd1;
  end

  // Watchdog of the compare: a stuck reset of the copy holds the compare and the alarm flops in
  // reset, so this counter has the reset of the main logic. It counts the cycles without a running
  // compare and stops at 16; the compare starts 8 cycles after a normal release.
  assign o_dead = reg_dead_cnt[4];
  // Cycle counter without a running compare.
  always_ff @(posedge i_clk_cmp, negedge i_rst_n_m) begin : p_ff_dead
    if (!i_rst_n_m)
      reg_dead_cnt <= '0;
    else begin
      casez ({w_run, reg_dead_cnt[4]})
        2'b1?:   reg_dead_cnt <= '0;
        2'b00:   reg_dead_cnt <= reg_dead_cnt + 5'd1;
        default: reg_dead_cnt <= reg_dead_cnt;
      endcase
    end
  end

  // Differences of the outputs and of the two reset synchronizers. An injection inverts the
  // reset compare until its filter reports it.
  assign w_diff     = reg_out_d2[PARA_FILT_W +: LPARA_CMP_W] ^ i_out_c[PARA_FILT_W +: LPARA_CMP_W];
  assign w_rst_diff = reg_seen_m ^ reg_seen_c ^ reg_inj_rst;
  assign w_rst_hit  = w_rst_diff & (reg_rst_cnt == LPARA_LIMIT[1:0]);

  // Filter for the outputs that can fall without a clock: 4 cycles of difference in a row.
  if (PARA_FILT_W != 32'd0) begin : gen_filt
    logic [LPARA_DLY_W-1:0] reg_filt_m;
    logic [PARA_FILT_W-1:0] w_filt_m;
    logic [PARA_FILT_W-1:0] w_filt_c;
    logic [1:0]             reg_filt_cnt;
    logic                   w_filt_diff;

    // Synchronizers for the outputs of the copy.
    for (genvar gen_idx = 0; gen_idx < PARA_FILT_W; gen_idx++) begin : gen_sync
      m_vlsit_afifo_cell_sync #(
        .PARA_AFIFO_CELL_RST_VAL (32'd0),
        .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
      ) u_sync_filt (
        .i_clk_dst   (i_clk_cmp),
        .i_rst_n_dst (i_rst_n_c),
        .i_d         (i_out_c[gen_idx]),
        .o_q         (w_filt_c[gen_idx])
      );
    end

    // The main side continues its output delay: one flop more in total than the synchronizer. The
    // copy starts together with the main logic or 2 cycles later, so both cases are 1 cycle apart.
    always_ff @(posedge i_clk_cmp, negedge i_rst_n_c) begin : p_ff_filt_m
      if (!i_rst_n_c)
        reg_filt_m <= '0;
      else
        reg_filt_m <= LPARA_DLY_W'({reg_filt_m, reg_out_d2[PARA_FILT_W-1:0]});
    end
    // Oldest stage of the main side.
    assign w_filt_m = reg_filt_m[LPARA_DLY_W-1 -: PARA_FILT_W];

    // Any difference of the filtered outputs, and its fourth cycle.
    assign w_filt_diff = |(w_filt_m ^ w_filt_c);
    assign w_filt_err  = w_filt_diff & (reg_filt_cnt == LPARA_LIMIT[1:0]);

    // Cycle counter of the difference: restarts without a difference, stops at 3.
    always_ff @(posedge i_clk_cmp, negedge i_rst_n_c) begin : p_ff_filt
      if (!i_rst_n_c)
        reg_filt_cnt <= '0;
      else begin
        casez ({w_filt_diff, w_filt_err})
          2'b0?:   reg_filt_cnt <= '0;
          2'b10:   reg_filt_cnt <= reg_filt_cnt + 2'd1;
          default: reg_filt_cnt <= reg_filt_cnt;
        endcase
      end
    end
  end
  else begin : gen_no_filt
    // All outputs are compared in every cycle.
    assign w_filt_err = 1'b0;
  end

  // Reset compare: counts the cycles in which the two synchronizers differ, stops at 3.
  always_ff @(posedge i_clk_cmp, negedge i_rst_n_c) begin : p_ff_rst_cnt
    if (!i_rst_n_c)
      reg_rst_cnt <= '0;
    else begin
      casez ({w_rst_diff, w_rst_hit})
        2'b0?:   reg_rst_cnt <= '0;
        2'b10:   reg_rst_cnt <= reg_rst_cnt + 2'd1;
        default: reg_rst_cnt <= reg_rst_cnt;
      endcase
    end
  end

  // Registered results; an injection acts here only and changes no state of the two copies. The
  // watchdog level lasts longer than the release of the copy, so it also sets the sticky alarm.
  always_ff @(posedge i_clk_cmp, negedge i_rst_n_c) begin : p_ff_err
    if (!i_rst_n_c) begin
      reg_cmp_err <= 1'b0;
      reg_rst_err <= 1'b0;
      reg_inj_rst <= 1'b0;
    end
    else begin
      reg_cmp_err <= w_run & ((|(w_diff ^ {{(LPARA_CMP_W-1){1'b0}}, i_inj_cmp})) | w_filt_err);
      reg_rst_err <= w_rst_hit | reg_dead_cnt[4];
      reg_inj_rst <= i_inj_rst | (reg_inj_rst & ~w_rst_hit);
    end
  end

  // Alarm requests to u_alarm.
  assign o_cmp_err = reg_cmp_err;
  assign o_rst_err = reg_rst_err;

endmodule
