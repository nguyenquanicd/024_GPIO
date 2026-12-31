/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : GPIO 2.0 pad-side logic (spec M05): alternate-function pad mux and input gate,
 *                safe-state override with hold and release, output loopback check and the
 *                configuration parity check. The safe override path from i_safe_req to the pads
 *                is combinational on purpose (clockless safe state, REQ-FUNC-023); its status
 *                path uses the library synchronizer u_sync_safe (CDC-008).
 *                Decisions: DEC-012 (update window), DEC-016 (one error pulse per mismatch:
 *                the stored parity reloads after a reported error), DEC-045 (both safe controls
 *                decide in the same cycle), DEC-048 (vote of three request synchronizers and a
 *                compared second hold flag at both safety levels).
 */
`timescale 1ns/1ps

module m_gpio_pad #(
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
  // Parameter Description: safe-state override present (FEAT-020).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_SAFE_EN = 1,
  // Parameter Description: output loopback check present (FEAT-021).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_OCHK_EN = 1,
  // Parameter Description: configuration parity check present (FEAT-023).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CFG_CHK_EN = 1,
  // Parameter Description: safety level: no added mechanism, ASIL B (checked safe control) or
  // ASIL D (also a second override on the pads).
  // Parameter values: 0, 1 (ASIL B) or 2 (ASIL D); default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ASIL_TARGET = 0,
  // Parameter Description: flops per synchronizer (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2,
  localparam logic [31:0] LPARA_SEL_W = 2 * PARA_PIN_NUM,
  localparam logic [31:0] LPARA_GRP_NUM = (PARA_PIN_NUM + 32'd3) / 32'd4,
  localparam logic [31:0] LPARA_SEL_ALT0 = 1,
  localparam logic [31:0] LPARA_SEL_ALT1 = 2,
  localparam logic [31:0] LPARA_CHK_NUM = 8,
  localparam logic [31:0] LPARA_UPD_WIN = 2,
  localparam logic [31:0] LPARA_LIMIT = 3
) (
  // Clock and reset
  input  wire                     i_clk_apb,
  input  wire                     i_rst_n_apb,

  // GPIO pad values and the next selection from u_ctrl
  input  wire  [PARA_PIN_NUM-1:0] i_gpio_out,
  input  wire  [PARA_PIN_NUM-1:0] i_gpio_oe,
  input  wire  [LPARA_SEL_W-1:0]  i_alt_sel_nxt,

  // Alternate functions
  input  wire  [PARA_PIN_NUM-1:0] i_alt0_out,
  input  wire  [PARA_PIN_NUM-1:0] i_alt0_oe,
  input  wire  [PARA_PIN_NUM-1:0] i_alt1_out,
  input  wire  [PARA_PIN_NUM-1:0] i_alt1_oe,
  input  wire  [PARA_PIN_NUM-1:0] i_alt_idle,
  output logic [PARA_PIN_NUM-1:0] o_alt0_in,
  output logic [PARA_PIN_NUM-1:0] o_alt1_in,

  // Pad input levels
  input  wire  [PARA_PIN_NUM-1:0] i_pad_in,
  input  wire  [PARA_PIN_NUM-1:0] i_pad_sync,

  // Safe state
  input  wire                     i_safe_req,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_en,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_oe,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_val,
  input  wire                     i_safe_latch,
  input  wire                     i_safe_rel_we,
  output logic                    o_safe_req_s,
  output logic                    o_safe_hold,

  // Safe level request of the alarm block: both polarities, and synchronous to CLK-APB
  input  wire                     i_force_p,
  input  wire                     i_force_n,
  input  wire                     i_force_s,

  // Second safe path: reset and settings of the lockstep copy, its hold flag, error and injection
  input  wire                     i_rst_n_r,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_en_r,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_oe_r,
  input  wire  [PARA_PIN_NUM-1:0] i_safe_val_r,
  input  wire                     i_safe_latch_r,
  input  wire                     i_safe_rel_we_r,
  input  wire                     i_inj_dup,
  output logic                    o_safe_hold_r,
  output logic                    o_dup_err,

  // Watched pins, direct pad level for the readback, loopback alarm and its injection
  input  wire  [PARA_PIN_NUM-1:0] i_sfty_pin,
  output logic [PARA_PIN_NUM-1:0] o_pad_dir,
  input  wire                     i_inj_ochk,
  output logic                    o_ochk_alm,

  // Output loopback check
  input  wire  [PARA_PIN_NUM-1:0] i_ochk_en,
  input  wire  [7:0]              i_ochk_presc,
  input  wire  [3:0]              i_ochk_len,
  output logic [PARA_PIN_NUM-1:0] o_ochk_set,

  // Configuration check
  input  wire                     i_cchk_en,
  input  wire                     i_cchk_inj,
  input  wire  [PARA_PIN_NUM-1:0] i_reg_oe,
  input  wire  [PARA_PIN_NUM-1:0] i_reg_od,
  input  wire  [PARA_PIN_NUM-1:0] i_reg_safe_en,
  input  wire  [PARA_PIN_NUM-1:0] i_reg_safe_oe,
  input  wire  [PARA_PIN_NUM-1:0] i_reg_safe_val,
  input  wire                     i_reg_safe_ctrl,
  input  wire  [7:0]              i_cfg_upd,
  output logic                    o_cfg_err_evt,

  // Pads
  output logic [PARA_PIN_NUM-1:0] o_pad_out,
  output logic [PARA_PIN_NUM-1:0] o_pad_oe
);

  // Internal signal declarations
  logic [LPARA_SEL_W-1:0]  w_alt_sel;
  logic                    w_safe_act;
  logic [PARA_PIN_NUM-1:0] w_safe_pin;
  logic [PARA_PIN_NUM-1:0] w_src_alt;
  logic [PARA_PIN_NUM-1:0] w_mux_out;
  logic [PARA_PIN_NUM-1:0] w_mux_oe;
  logic                    w_safe_act_s;
  logic [PARA_PIN_NUM-1:0] w_safe_pin_s;
  logic [PARA_PIN_NUM-1:0] w_safe_pin_s2;
  logic                    w_req1_s;
  logic                    w_req_v;
  logic                    w_latch1;
  logic                    w_rel_we1;
  logic [PARA_PIN_NUM-1:0] w_st1_oe;
  logic [PARA_PIN_NUM-1:0] w_st1_out;
  logic [PARA_PIN_NUM-1:0] w_drv1_oe;
  logic [PARA_PIN_NUM-1:0] w_drv1_out;
  logic [PARA_PIN_NUM-1:0] w_drv_oe;
  logic [PARA_PIN_NUM-1:0] w_drv_out;
  logic [PARA_PIN_NUM-1:0] w_chk_ok;

  // Safe override per pin: a safe pin drives its safe enable and value, gated by the enable so
  // that a disabled safe pin is released (high impedance) with data 0 (MFN-04).
  assign w_safe_pin = {PARA_PIN_NUM{w_safe_act}} & i_safe_en;
  assign w_st1_oe   = (w_safe_pin & i_safe_oe) | (~w_safe_pin & w_mux_oe);
  assign w_st1_out  = (w_safe_pin & i_safe_val & i_safe_oe) | (~w_safe_pin & w_mux_out);

  // Driven value for the loopback check: the GPIO source, or the safe state with the synchronized
  // request. It uses CLK-APB flops only; the clockless request and the alternate functions, which
  // act on the pads directly, do not reach the flops of the check (CDC-008).
  assign w_safe_pin_s = {PARA_PIN_NUM{w_safe_act_s}} & i_safe_en;
  assign w_drv1_oe    = (w_safe_pin_s & i_safe_oe) | (~w_safe_pin_s & i_gpio_oe);
  assign w_drv1_out   = (w_safe_pin_s & i_safe_val & i_safe_oe) | (~w_safe_pin_s & i_gpio_out);

  // Loopback check qualifier: the pad is driven from the GPIO source or the safe state.
  assign w_chk_ok     = w_drv_oe & (~w_src_alt | w_safe_pin_s | w_safe_pin_s2);

  // Safe control: synchronized request with edge detect, hold flag set on a latched rising
  // edge and cleared by a release write while the synchronized request is 0 (set wins). At a
  // safety level the synchronized request is the vote of three synchronizers (DEC-048).
  if (PARA_SAFE_EN == 32'd1) begin : gen_safe
    logic w_rise1;
    logic reg_safe_req_d;
    logic reg_safe_hold;

    // Rising edge of the synchronized request and the clockless active term: the request, the hold
    // flag or an alarm.
    assign w_rise1      = w_req_v & ~reg_safe_req_d;
    assign w_safe_act   = i_safe_req | reg_safe_hold | i_force_p;
    assign w_safe_act_s = w_req_v | reg_safe_hold | i_force_s;
    assign o_safe_req_s = w_req_v;
    assign o_safe_hold  = reg_safe_hold;

    // Request delay flop.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_safe_req
      if (!i_rst_n_apb)
        reg_safe_req_d <= 1'b0;
      else
        reg_safe_req_d <= w_req_v;
    end

    // Hold flag: set on a latched rising edge, cleared by a release write while the
    // synchronized request is 0; the set has priority (MFN-05, MFN-06).
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_safe_hold
      if (!i_rst_n_apb)
        reg_safe_hold <= 1'b0;
      else if (w_rise1 && w_latch1)
        reg_safe_hold <= 1'b1;
      else if (w_rel_we1 && !w_req_v)
        reg_safe_hold <= 1'b0;
      else
        reg_safe_hold <= reg_safe_hold;
    end

    // Safe request synchronizer u_sync_safe (CDC-008).
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL (32'd0),
      .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
    ) u_sync_safe (
      .i_clk_dst   (i_clk_apb),
      .i_rst_n_dst (i_rst_n_apb),
      .i_d         (i_safe_req),
      .o_q         (w_req1_s)
    );
  end
  else begin : gen_no_safe
    // Safe state removed: no override and status outputs tied to 0.
    assign w_req1_s     = 1'b0;
    assign w_safe_act   = 1'b0;
    assign w_safe_act_s = 1'b0;
    assign o_safe_req_s = 1'b0;
    assign o_safe_hold  = 1'b0;
  end

  // Second control of the safe state (SM-13): a second and a third request synchronizer, a
  // majority vote for both controls, and a second hold flag with the settings of the lockstep
  // copy. One wrong synchronizer changes nothing, and it is reported when it stays wrong (DEC-048).
  if (PARA_ASIL_TARGET != 32'd0) begin : gen_safe2
    logic       w_req2_s;
    logic       w_req3_s;
    logic       reg_req2_d;
    logic       reg_hold2;
    logic       w_dup_diff;
    logic       w_dup_hit;
    logic [1:0] reg_dup_cnt;
    logic       reg_dup_err;
    logic       reg_dup_inj;
    logic [1:0] reg_latch_d;
    logic [1:0] reg_rel_we_d;

    // Settings of the first control, two cycles late like those of the lockstep copy, so both
    // controls decide in the same cycle about a request that changes next to a write (DEC-045).
    assign w_latch1  = reg_latch_d[1];
    assign w_rel_we1 = reg_rel_we_d[1];
    // Delay of the latch setting and of the release write.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_set_dly
      if (!i_rst_n_apb) begin
        reg_latch_d  <= '0;
        reg_rel_we_d <= '0;
      end
      else begin
        reg_latch_d  <= {reg_latch_d[0], i_safe_latch};
        reg_rel_we_d <= {reg_rel_we_d[0], i_safe_rel_we};
      end
    end

    // Second request synchronizer.
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL (32'd0),
      .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
    ) u_dont_touch_sync_safe_r (
      .i_clk_dst   (i_clk_apb),
      .i_rst_n_dst (i_rst_n_r),
      .i_d         (i_safe_req),
      .o_q         (w_req2_s)
    );

    // Third request synchronizer, for the vote only.
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL (32'd0),
      .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
    ) u_dont_touch_sync_safe_v (
      .i_clk_dst   (i_clk_apb),
      .i_rst_n_dst (i_rst_n_r),
      .i_d         (i_safe_req),
      .o_q         (w_req3_s)
    );

    // Majority of the three results.
    assign w_req_v = (w_req1_s & w_req2_s) | (w_req1_s & w_req3_s) | (w_req2_s & w_req3_s);

    // Second hold flag, with the same rules as the first one.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_r) begin : p_ff_hold2
      if (!i_rst_n_r) begin
        reg_req2_d <= 1'b0;
        reg_hold2  <= 1'b0;
      end
      else begin
        reg_req2_d <= w_req_v;
        reg_hold2  <= (w_req_v & ~reg_req2_d & i_safe_latch_r)
                    | (reg_hold2 & ~(i_safe_rel_we_r & ~w_req_v));
      end
    end
    // Hold flag of the second control for the second override and for u_mon.
    assign o_safe_hold_r = reg_hold2;

    // Compare of the voted request with each synchronizer, and of the two hold flags: 4 cycles of
    // difference in a row. An injection inverts the compare until it is found, so it tests the
    // filter too.
    assign w_dup_diff = (w_req_v ^ w_req1_s) | (w_req_v ^ w_req2_s) | (w_req_v ^ w_req3_s)
                      | (o_safe_hold ^ reg_hold2 ^ reg_dup_inj);
    // Fourth difference in a row, and the error output.
    assign w_dup_hit  = w_dup_diff & (reg_dup_cnt == LPARA_LIMIT[1:0]);
    assign o_dup_err  = reg_dup_err;
    // Filter counter, error and pending injection of the compare.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_r) begin : p_ff_dup
      if (!i_rst_n_r) begin
        reg_dup_cnt <= '0;
        reg_dup_err <= 1'b0;
        reg_dup_inj <= 1'b0;
      end
      else begin
        reg_dup_err <= w_dup_hit;
        reg_dup_inj <= i_inj_dup | (reg_dup_inj & ~w_dup_hit);
        casez ({w_dup_diff, w_dup_hit})
          2'b0?:   reg_dup_cnt <= '0;
          2'b10:   reg_dup_cnt <= reg_dup_cnt + 2'd1;
          default: reg_dup_cnt <= reg_dup_cnt;
        endcase
      end
    end
  end
  else begin : gen_no_safe2
    // One control: the request of the one synchronizer and the settings without a delay.
    assign w_req_v       = w_req1_s;
    assign w_latch1      = i_safe_latch;
    assign w_rel_we1     = i_safe_rel_we;
    assign o_safe_hold_r = o_safe_hold;
    assign o_dup_err     = 1'b0;
  end

  // Second override on the pads (SM-13, level 2), after the first one, with the settings of the
  // lockstep copy. Either override alone sets the safe level without a clock.
  if (PARA_ASIL_TARGET >= 32'd2) begin : gen_ovr2
    logic [PARA_PIN_NUM-1:0] w_safe_pin2;

    // Second override on the pads and in the driven value of the loopback check.
    assign w_safe_pin2   = {PARA_PIN_NUM{i_safe_req | o_safe_hold_r | ~i_force_n}} & i_safe_en_r;
    assign w_safe_pin_s2 = {PARA_PIN_NUM{w_req_v | o_safe_hold_r | i_force_s}} & i_safe_en_r;
    assign o_pad_oe      = (w_safe_pin2 & i_safe_oe_r) | (~w_safe_pin2 & w_st1_oe);
    assign o_pad_out     = (w_safe_pin2 & i_safe_val_r & i_safe_oe_r) | (~w_safe_pin2 & w_st1_out);
    assign w_drv_oe      = (w_safe_pin_s2 & i_safe_oe_r) | (~w_safe_pin_s2 & w_drv1_oe);
    assign w_drv_out     = (w_safe_pin_s2 & i_safe_val_r & i_safe_oe_r)
                         | (~w_safe_pin_s2 & w_drv1_out);
  end
  else begin : gen_no_ovr2
    // One override: it drives the pads and the loopback check.
    assign w_safe_pin_s2 = '0;
    assign o_pad_oe      = w_st1_oe;
    assign o_pad_out     = w_st1_out;
    assign w_drv_oe      = w_drv1_oe;
    assign w_drv_out     = w_drv1_out;
  end

  // Direct pad level for the readback: at a safety level the sampling flop is here, outside the
  // lockstep copies; otherwise u_ctrl samples the pin.
  if (PARA_ASIL_TARGET != 32'd0) begin : gen_dir
    logic [PARA_PIN_NUM-1:0] reg_dir;

    // One sample per pin.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_dir
      if (!i_rst_n_apb)
        reg_dir <= '0;
      else
        reg_dir <= i_pad_in;
    end
    // Sampled pad level.
    assign o_pad_dir = reg_dir;
  end
  else begin : gen_no_dir
    // The pin itself.
    assign o_pad_dir = i_pad_in;
  end

  // Pad mux and alternate input gate: the selection copy reg_alt_sel loads the lock-filtered
  // next selection every cycle; per pin, 1 selects function 0 and 2 selects function 1 when
  // the function exists, any other value selects GPIO (MFN-01 to MFN-03).
  if (PARA_ALT_NUM != 32'd0) begin : gen_alt
    logic [LPARA_SEL_W-1:0] reg_alt_sel;
    logic [63:0]            w_alt_boot;

    // Reset selection {PARA_ALT_BOOT_HI, PARA_ALT_BOOT_LO} cut to the pin count.
    assign w_alt_boot = {PARA_ALT_BOOT_HI, PARA_ALT_BOOT_LO};
    assign w_alt_sel  = reg_alt_sel;

    // Selection copy: one cycle after the CSR field and the lock filter.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_alt_sel
      if (!i_rst_n_apb)
        reg_alt_sel <= w_alt_boot[LPARA_SEL_W-1:0];
      else
        reg_alt_sel <= i_alt_sel_nxt;
    end

    for (genvar gen_idx = 0; gen_idx < PARA_PIN_NUM; gen_idx++) begin : gen_pin
      logic [1:0] w_sel;
      logic       w_is_alt0;
      logic       w_is_alt1;

      // Decoded selection of one pin; function 1 exists only with PARA_ALT_NUM = 2.
      assign w_sel     = reg_alt_sel[2*gen_idx +: 2];
      assign w_is_alt0 = (w_sel == LPARA_SEL_ALT0[1:0]);
      assign w_is_alt1 = (w_sel == LPARA_SEL_ALT1[1:0]) & (PARA_ALT_NUM >= 32'd2);
      assign w_src_alt[gen_idx] = w_is_alt0 | w_is_alt1;

      // Source mux of one pin and the gated inputs of both functions.
      always_comb begin : p_com_pad_mux
        w_mux_out[gen_idx] = i_gpio_out[gen_idx];
        w_mux_oe[gen_idx]  = i_gpio_oe[gen_idx];
        case ({w_is_alt1, w_is_alt0})
          2'b01: begin
            w_mux_out[gen_idx] = i_alt0_out[gen_idx];
            w_mux_oe[gen_idx]  = i_alt0_oe[gen_idx];
          end
          2'b10: begin
            w_mux_out[gen_idx] = i_alt1_out[gen_idx];
            w_mux_oe[gen_idx]  = i_alt1_oe[gen_idx];
          end
          default: begin
            w_mux_out[gen_idx] = i_gpio_out[gen_idx];
            w_mux_oe[gen_idx]  = i_gpio_oe[gen_idx];
          end
        endcase
      end

      // Alternate input gate: the pad level for the selected function, otherwise the idle level.
      assign o_alt0_in[gen_idx] = w_is_alt0 ? i_pad_in[gen_idx] : i_alt_idle[gen_idx];
      assign o_alt1_in[gen_idx] = w_is_alt1 ? i_pad_in[gen_idx] : i_alt_idle[gen_idx];
    end
  end
  else begin : gen_no_alt
    // No alternate function: pads equal the GPIO values and both inputs show the idle level.
    assign w_alt_sel = '0;
    assign w_src_alt = '0;
    assign w_mux_out = i_gpio_out;
    assign w_mux_oe  = i_gpio_oe;
    assign o_alt0_in = i_alt_idle;
    assign o_alt1_in = i_alt_idle;
  end

  // Loopback check: a shared down-counting tick prescaler and, per pin, a mismatch counter that
  // restarts when the check is off or not allowed, when the driven value changes, or on a tick
  // without a mismatch; it reports once when it reaches the length (0 counts as 1) and then
  // saturates until the next restart (MFN-07).
  if (PARA_OCHK_EN == 32'd1) begin : gen_ochk
    logic [7:0]              reg_ochk_presc_cnt;
    logic                    w_tick;
    logic [3:0]              w_len_eff;
    logic [PARA_PIN_NUM-1:0] reg_drv_out_d;
    logic [PARA_PIN_NUM-1:0] reg_drv_oe_d;
    logic [PARA_PIN_NUM-1:0] w_hit;
    logic [PARA_PIN_NUM-1:0] reg_ochk_set;
    logic [PARA_PIN_NUM-1:0] w_inj_pin;

    // Tick at a prescaler value of 0; the effective length is at least 1.
    assign w_tick     = (reg_ochk_presc_cnt == 8'd0);
    assign w_len_eff  = (i_ochk_len == 4'd0) ? 4'd1 : i_ochk_len;
    assign o_ochk_set = reg_ochk_set;

    // Loopback alarm of the watched pins, and the injection: the compared level of the lowest
    // watched pin under check is inverted until the check reports it.
    if (PARA_ASIL_TARGET != 32'd0) begin : gen_alm
      logic                     reg_ochk_inj;
      logic [PARA_PIN_NUM-1:0]  w_cand;
      logic [PARA_PIN_NUM-1:0]  w_low;
      logic [LPARA_GRP_NUM-1:0] w_below;

      // Watched pins under check, and the injection into the lowest one of them.
      assign w_cand     = i_sfty_pin & i_ochk_en & w_chk_ok;
      assign w_inj_pin  = {PARA_PIN_NUM{reg_ochk_inj}} & w_low;
      assign o_ochk_alm = |(reg_ochk_set & i_sfty_pin);

      // Lowest candidate in two stages, no carry chain over the pins (BUG-018).
      // Stage 1: a candidate exists in a group of 4 pins below this group.
      for (genvar gi = 0; gi < LPARA_GRP_NUM; gi = gi + 1) begin : gen_grp
        if (gi == 0) begin : gen_first
          // No group below the first one.
          assign w_below[gi] = 1'b0;
        end
        else begin : gen_upper
          // Any candidate in the groups below.
          assign w_below[gi] = |w_cand[gi*4-1:0];
        end
      end

      // Stage 2: the lowest candidate inside the group.
      for (genvar gi = 0; gi < PARA_PIN_NUM; gi = gi + 1) begin : gen_low
        if (gi == (gi/4)*4) begin : gen_first
          // First pin of the group.
          assign w_low[gi] = w_cand[gi] & ~w_below[gi/4];
        end
        else begin : gen_upper
          // Other pins of the group: no candidate below them in the group.
          assign w_low[gi] = w_cand[gi] & ~w_below[gi/4] & ~(|w_cand[gi-1:(gi/4)*4]);
        end
      end

      // Pending injection.
      always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_ochk_inj
        if (!i_rst_n_apb)
          reg_ochk_inj <= 1'b0;
        else
          reg_ochk_inj <= i_inj_ochk | (reg_ochk_inj & ~o_ochk_alm);
      end
    end
    else begin : gen_no_alm
      // No alarm and no injection.
      assign w_inj_pin  = '0;
      assign o_ochk_alm = 1'b0;
    end

    // Tick prescaler: reloads the prescale value at zero, otherwise counts down.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_ochk_presc
      if (!i_rst_n_apb)
        reg_ochk_presc_cnt <= '0;
      else if (w_tick)
        reg_ochk_presc_cnt <= i_ochk_presc;
      else
        reg_ochk_presc_cnt <= reg_ochk_presc_cnt - 8'd1;
    end

    // Driven value of the previous cycle and the report pulses.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_ochk_drv
      if (!i_rst_n_apb) begin
        reg_drv_out_d <= '0;
        reg_drv_oe_d  <= '0;
        reg_ochk_set  <= '0;
      end
      else begin
        reg_drv_out_d <= w_drv_out;
        reg_drv_oe_d  <= w_drv_oe;
        reg_ochk_set  <= w_hit;
      end
    end

    for (genvar gen_idx = 0; gen_idx < PARA_PIN_NUM; gen_idx++) begin : gen_pin
      logic [3:0] reg_ochk_cnt;
      logic       w_restart;
      logic       w_mis;
      logic       w_sat;

      // Restart, mismatch and saturation terms of one pin.
      assign w_restart    = ~i_ochk_en[gen_idx] | ~w_chk_ok[gen_idx]
                          | (w_drv_out[gen_idx] ^ reg_drv_out_d[gen_idx])
                          | (w_drv_oe[gen_idx] ^ reg_drv_oe_d[gen_idx]);
      // Difference of the read-back level and the driven level of the pin.
      assign w_mis        = i_pad_sync[gen_idx] ^ w_drv_out[gen_idx] ^ w_inj_pin[gen_idx];
      assign w_sat        = (reg_ochk_cnt >= w_len_eff);
      // Report pulse: the tick that brings the count to the length.
      assign w_hit[gen_idx] = ~w_restart & w_tick & w_mis & ~w_sat
                            & ((reg_ochk_cnt + 4'd1) >= w_len_eff);

      // Mismatch counter of one pin: restart, tick without mismatch, saturate, count, hold.
      always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_ochk_cnt
        if (!i_rst_n_apb)
          reg_ochk_cnt <= '0;
        else begin
          casez ({w_restart, w_tick, w_mis, w_sat})
            4'b1???: reg_ochk_cnt <= '0;
            4'b010?: reg_ochk_cnt <= '0;
            4'b0111: reg_ochk_cnt <= reg_ochk_cnt;
            4'b0110: reg_ochk_cnt <= reg_ochk_cnt + 4'd1;
            default: reg_ochk_cnt <= reg_ochk_cnt;
          endcase
        end
      end
    end
  end
  else begin : gen_no_ochk
    // Loopback check removed: no reports.
    assign o_ochk_set = '0;
    assign o_ochk_alm = 1'b0;
  end

  // Configuration check: the parity of each protected value is compared with its stored parity.
  // The stored parity reloads while the check is off, during the 3-cycle window after an update
  // of that value (DEC-012) and after a reported error (DEC-016); a rising edge of the
  // injection bit inverts the stored parity of gpio_oe once (MFN-08).
  if (PARA_CFG_CHK_EN == 32'd1) begin : gen_cchk
    logic [LPARA_CHK_NUM-1:0] w_par;
    logic [LPARA_CHK_NUM-1:0] reg_par;
    logic [LPARA_CHK_NUM-1:0] w_in_win;
    logic [LPARA_CHK_NUM-1:0] w_err;
    logic [LPARA_CHK_NUM-1:0] w_inj_vec;
    logic                     reg_inj_d;
    logic                     reg_cfg_err;
    logic [63:0]              w_sel_ext;

    // Current parity of the eight protected values (entry order of the specification).
    assign w_sel_ext = 64'(w_alt_sel);
    assign w_par[0]  = ^i_reg_oe;
    assign w_par[1]  = ^i_reg_od;
    assign w_par[2]  = ^w_sel_ext[31:0];
    assign w_par[3]  = ^w_sel_ext[63:32];
    assign w_par[4]  = ^i_reg_safe_en;
    assign w_par[5]  = ^i_reg_safe_oe;
    assign w_par[6]  = ^i_reg_safe_val;
    assign w_par[7]  = i_reg_safe_ctrl;

    // Error per entry outside its window, and the one-time injection on entry 0.
    assign w_err     = {LPARA_CHK_NUM{i_cchk_en}} & ~w_in_win & (w_par ^ reg_par);
    assign w_inj_vec = {{(LPARA_CHK_NUM-1){1'b0}}, i_cchk_inj & ~reg_inj_d};
    assign o_cfg_err_evt = reg_cfg_err;

    // Injection edge delay and the registered error pulse.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_cchk_evt
      if (!i_rst_n_apb) begin
        reg_inj_d   <= 1'b0;
        reg_cfg_err <= 1'b0;
      end
      else begin
        reg_inj_d   <= i_cchk_inj;
        reg_cfg_err <= |w_err;
      end
    end

    for (genvar gen_idx = 0; gen_idx < LPARA_CHK_NUM; gen_idx++) begin : gen_ent
      logic [1:0] reg_upd_win;
      logic       w_reload;

      // An entry reloads while the check is off, inside its window or after its error.
      assign w_in_win[gen_idx] = i_cfg_upd[gen_idx] | (reg_upd_win != 2'd0);
      assign w_reload          = ~i_cchk_en | w_in_win[gen_idx] | w_err[gen_idx];

      // Update window counter: loads 2 on an update, then counts down to 0. With the update cycle
      // itself the window is 3 cycles (DEC-012).
      always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_upd_win
        if (!i_rst_n_apb)
          reg_upd_win <= '0;
        else if (i_cfg_upd[gen_idx])
          reg_upd_win <= LPARA_UPD_WIN[1:0];
        else if (reg_upd_win != 2'd0)
          reg_upd_win <= reg_upd_win - 2'd1;
        else
          reg_upd_win <= reg_upd_win;
      end

      // Stored parity: injection inverts it, a reload copies the current parity, else hold.
      // Reset gives the parity of the reset values, reached through the reload while the check
      // enable is still 0 after reset.
      always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_par
        if (!i_rst_n_apb)
          reg_par[gen_idx] <= 1'b0;
        else if (w_inj_vec[gen_idx])
          reg_par[gen_idx] <= ~reg_par[gen_idx];
        else if (w_reload)
          reg_par[gen_idx] <= w_par[gen_idx];
        else
          reg_par[gen_idx] <= reg_par[gen_idx];
      end
    end
  end
  else begin : gen_no_cchk
    // Configuration check removed: no error events.
    assign o_cfg_err_evt = 1'b0;
  end

endmodule
