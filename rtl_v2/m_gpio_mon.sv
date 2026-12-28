/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-28
 * Description  : GPIO 2.1 pad monitor (SM-09, SM-17): it computes the expected level and enable of
 *                each pin, and optionally the expected alternate inputs, from the settings that
 *                u_pad uses, and compares them with the outputs of u_pad. The settings themselves
 *                are compared by the lockstep, so both together cover the whole path. The
 *                alternate functions and the safe request reach the pads without a clock, so the
 *                difference of each pin passes a synchronizer and a filter of 4 cycles. With two
 *                safe paths the expected level follows both, as in u_pad.
 */
`timescale 1ns/1ps

module m_gpio_mon #(
  // Parameter Description: number of GPIO pins.
  // Parameter values: 1 to 32; default is 8.
  // Parameter unit: count
  parameter logic [31:0] PARA_PIN_NUM = 8,
  // Parameter Description: number of alternate functions per pin (FEAT-017).
  // Parameter values: 0, 1 or 2; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_ALT_NUM = 2,
  // Parameter Description: reset selection of pins 0 to 15, 2 bits per pin (gpio_alt_sel0).
  // Parameter values: any 32-bit vector; default is 0 (all pins GPIO).
  // Parameter unit: none
  parameter logic [31:0] PARA_ALT_BOOT_LO = 0,
  // Parameter Description: reset selection of pins 16 to 31, 2 bits per pin (gpio_alt_sel1).
  // Parameter values: any 32-bit vector; default is 0 (all pins GPIO).
  // Parameter unit: none
  parameter logic [31:0] PARA_ALT_BOOT_HI = 0,
  // Parameter Description: check of the alternate inputs and second safe path present (SM-17).
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ALT_CHK_EN = 0,
  // Parameter Description: flops per synchronizer (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2,
  localparam logic [31:0] LPARA_SEL_W = 2 * PARA_PIN_NUM,
  localparam logic [31:0] LPARA_SEL_ALT0 = 1,
  localparam logic [31:0] LPARA_SEL_ALT1 = 2,
  localparam logic [31:0] LPARA_LIMIT = 3,
  localparam logic [31:0] LPARA_CHK_W = (PARA_ALT_CHK_EN == 32'd1) ? LPARA_SEL_W : PARA_PIN_NUM
) (
  // Clock and reset of the copy
  input  wire                     i_clk_apb,
  input  wire                     i_rst_n_apb,

  // Watched pins
  input  wire  [PARA_PIN_NUM-1:0] i_sfty_pin,

  // Settings of the main logic
  input  wire  [PARA_PIN_NUM-1:0] i_gpio_out,
  input  wire  [PARA_PIN_NUM-1:0] i_gpio_oe,
  input  wire  [LPARA_SEL_W-1:0]  i_alt_sel_nxt,
  input  wire  [PARA_PIN_NUM-1:0] i_alt_idle,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_en,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_oe,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_val,

  // Alternate functions and the sources of the safe level
  input  wire  [PARA_PIN_NUM-1:0] i_alt0_out,
  input  wire  [PARA_PIN_NUM-1:0] i_alt0_oe,
  input  wire  [PARA_PIN_NUM-1:0] i_alt1_out,
  input  wire  [PARA_PIN_NUM-1:0] i_alt1_oe,
  input  wire                     i_safe_req,
  input  wire                     i_safe_hold,
  input  wire                     i_force_n,

  // Second safe path: settings of the lockstep copy and its hold flag
  input  wire  [PARA_PIN_NUM-1:0] i_safe_en_r,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_oe_r,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_val_r,
  input  wire                     i_safe_hold_r,

  // Observed pads and alternate inputs
  input  wire  [PARA_PIN_NUM-1:0] i_pad_in,
  input  wire  [PARA_PIN_NUM-1:0] i_pad_out,
  input  wire  [PARA_PIN_NUM-1:0] i_pad_oe,
  input  wire  [PARA_PIN_NUM-1:0] i_alt0_in,
  input  wire  [PARA_PIN_NUM-1:0] i_alt1_in,

  // One-cycle error injection and the errors of the pad and of the alternate inputs
  input  wire                     i_inj_pad,
  input  wire                     i_inj_alt,
  output logic                    o_pad_err,
  output logic                    o_alt_err
);

  logic [LPARA_SEL_W-1:0]  reg_alt_sel;
  logic [63:0]             w_alt_boot;
  logic [PARA_PIN_NUM-1:0] w_is_alt0;
  logic [PARA_PIN_NUM-1:0] w_is_alt1;
  logic [PARA_PIN_NUM-1:0] w_safe_pin;
  logic [PARA_PIN_NUM-1:0] w_safe_pin2;
  logic [PARA_PIN_NUM-1:0] w_src_out;
  logic [PARA_PIN_NUM-1:0] w_src_oe;
  logic [PARA_PIN_NUM-1:0] w_exp_out;
  logic [PARA_PIN_NUM-1:0] w_exp_oe;
  logic [LPARA_CHK_W-1:0]  w_diff;
  logic [LPARA_CHK_W-1:0]  w_diff_s;
  logic [LPARA_CHK_W-1:0]  w_inj;
  logic [LPARA_CHK_W-1:0]  w_hit;
  logic                    reg_pad_err;
  logic                    reg_pad_inj;

  // Selection of the copy, one cycle after its next value as in u_pad.
  assign w_alt_boot = {PARA_ALT_BOOT_HI, PARA_ALT_BOOT_LO};
  // Copy of the pad selection with the reset selection of the parameters.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_alt_sel
    if (!i_rst_n_apb)
      reg_alt_sel <= w_alt_boot[LPARA_SEL_W-1:0];
    else
      reg_alt_sel <= i_alt_sel_nxt;
  end

  for (genvar gen_idx = 0; gen_idx < PARA_PIN_NUM; gen_idx++) begin : gen_pin
    // Selected alternate function of one pin; a function that does not exist selects GPIO.
    assign w_is_alt0[gen_idx] = (reg_alt_sel[2*gen_idx +: 2] == LPARA_SEL_ALT0[1:0])
                              & (PARA_ALT_NUM >= 32'd1);
    // Function 1 exists only with two alternate functions.
    assign w_is_alt1[gen_idx] = (reg_alt_sel[2*gen_idx +: 2] == LPARA_SEL_ALT1[1:0])
                              & (PARA_ALT_NUM >= 32'd2);
  end

  // Expected pad: the selected source, or the safe level while any source of the safe state is on.
  // The second safe path has priority over the first one.
  assign w_safe_pin  = {PARA_PIN_NUM{i_safe_req | i_safe_hold | ~i_force_n}} & i_safe_en
                     & ~w_safe_pin2;
  // Second safe path: request, hold flag of the copy or alarm.
  assign w_safe_pin2 = {PARA_PIN_NUM{(i_safe_req | i_safe_hold_r | ~i_force_n)
                                     & (PARA_ALT_CHK_EN == 32'd1)}} & i_safe_en_r;
  // Data of the selected source.
  assign w_src_out  = (w_is_alt0 & i_alt0_out) | (w_is_alt1 & i_alt1_out)
                    | (~w_is_alt0 & ~w_is_alt1 & i_gpio_out);
  // Output enable of the selected source.
  assign w_src_oe   = (w_is_alt0 & i_alt0_oe) | (w_is_alt1 & i_alt1_oe)
                    | (~w_is_alt0 & ~w_is_alt1 & i_gpio_oe);
  // Expected output enable: safe setting of the active path, otherwise the source.
  assign w_exp_oe   = (w_safe_pin & i_safe_oe) | (w_safe_pin2 & i_safe_oe_r)
                    | (~w_safe_pin & ~w_safe_pin2 & w_src_oe);
  // Expected output data, 0 for a safe pin with its output off.
  assign w_exp_out  = (w_safe_pin & i_safe_val & i_safe_oe)
                    | (w_safe_pin2 & i_safe_val_r & i_safe_oe_r)
                    | (~w_safe_pin & ~w_safe_pin2 & w_src_out);
  // Difference of a watched pin.
  assign w_diff[PARA_PIN_NUM-1:0] = i_sfty_pin & ((i_pad_out ^ w_exp_out)
                                                  | (i_pad_oe ^ w_exp_oe));

  // Alternate input check: the pad level for the selected function, otherwise the idle level.
  if (PARA_ALT_CHK_EN == 32'd1) begin : gen_alt_chk
    logic [PARA_PIN_NUM-1:0] w_exp_alt0;
    logic [PARA_PIN_NUM-1:0] w_exp_alt1;
    logic                    reg_alt_err;
    logic                    reg_alt_inj;

    // Expected inputs of both functions and the difference per pin.
    assign w_exp_alt0 = (w_is_alt0 & i_pad_in) | (~w_is_alt0 & i_alt_idle);
    assign w_exp_alt1 = (w_is_alt1 & i_pad_in) | (~w_is_alt1 & i_alt_idle);
    assign w_diff[PARA_PIN_NUM +: PARA_PIN_NUM] = i_sfty_pin & ((i_alt0_in ^ w_exp_alt0)
                                                                | (i_alt1_in ^ w_exp_alt1));

    // Registered error of the alternate inputs and its pending injection.
    assign o_alt_err = reg_alt_err;
    assign w_inj[PARA_PIN_NUM +: PARA_PIN_NUM] = PARA_PIN_NUM'(reg_alt_inj);
    // Error and pending injection of the alternate inputs.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_alt_err
      if (!i_rst_n_apb) begin
        reg_alt_err <= 1'b0;
        reg_alt_inj <= 1'b0;
      end
      else begin
        reg_alt_err <= |w_hit[PARA_PIN_NUM +: PARA_PIN_NUM];
        reg_alt_inj <= i_inj_alt | (reg_alt_inj & ~(|w_hit[PARA_PIN_NUM +: PARA_PIN_NUM]));
      end
    end
  end
  else begin : gen_no_alt_chk
    // Alternate inputs are not checked at this level.
    assign o_alt_err = 1'b0;
  end

  // Synchronizers of the differences, one per watched output.
  for (genvar gen_idx = 0; gen_idx < LPARA_CHK_W; gen_idx++) begin : gen_sync
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL (32'd0),
      .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
    ) u_sync_diff (
      .i_clk_dst   (i_clk_apb),
      .i_rst_n_dst (i_rst_n_apb),
      .i_d         (w_diff[gen_idx]),
      .o_q         (w_diff_s[gen_idx])
    );
  end

  for (genvar gen_idx = 0; gen_idx < LPARA_CHK_W; gen_idx++) begin : gen_filt
    logic [1:0] reg_diff_cnt;
    logic       w_mis;

    // Difference of one output and its fourth cycle in a row. An injection inverts the compare of
    // the lowest pin until it is found, so it tests the filter too.
    assign w_mis          = w_diff_s[gen_idx] ^ w_inj[gen_idx];
    assign w_hit[gen_idx] = w_mis & (reg_diff_cnt == LPARA_LIMIT[1:0]);

    // Cycle counter of the difference: restarts without a difference, stops at 3.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_diff
      if (!i_rst_n_apb)
        reg_diff_cnt <= '0;
      else begin
        casez ({w_mis, w_hit[gen_idx]})
          2'b0?:   reg_diff_cnt <= '0;
          2'b10:   reg_diff_cnt <= reg_diff_cnt + 2'd1;
          default: reg_diff_cnt <= reg_diff_cnt;
        endcase
      end
    end
  end

  // Registered error of the pads and its pending injection.
  assign w_inj[PARA_PIN_NUM-1:0] = PARA_PIN_NUM'(reg_pad_inj);
  assign o_pad_err               = reg_pad_err;
  // Error flop and injection flop of the pads.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_pad_err
    if (!i_rst_n_apb) begin
      reg_pad_err <= 1'b0;
      reg_pad_inj <= 1'b0;
    end
    else begin
      reg_pad_err <= |w_hit[PARA_PIN_NUM-1:0];
      reg_pad_inj <= i_inj_pad | (reg_pad_inj & ~(|w_hit[PARA_PIN_NUM-1:0]));
    end
  end

endmodule
