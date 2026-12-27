/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-23
 * Description  : GPIO 2.0 pad-side logic (spec M05): alternate-function pad mux and input gate,
 *                safe-state override with hold and release, output loopback check and the
 *                configuration parity check. The safe override path from i_safe_req to the pads
 *                is combinational on purpose (clockless safe state, REQ-FUNC-023); its status
 *                path uses the library synchronizer u_sync_safe (CDC-008).
 *                Decisions: DEC-012 (update window), DEC-016 (one error pulse per mismatch:
 *                the stored parity reloads after a reported error).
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
  // Parameter Description: flops per synchronizer (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2,
  localparam logic [31:0] LPARA_SEL_W = 2 * PARA_PIN_NUM,
  localparam logic [31:0] LPARA_SEL_ALT0 = 1,
  localparam logic [31:0] LPARA_SEL_ALT1 = 2,
  localparam logic [31:0] LPARA_CHK_NUM = 8,
  localparam logic [31:0] LPARA_UPD_WIN = 2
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
  output logic                    o_safe_evt,

  // Output loopback check
  input  wire  [PARA_PIN_NUM-1:0] i_ochk_en,
  input  wire  [7:0]              i_ochk_presc,
  input  wire  [3:0]              i_ochk_len,
  output logic [PARA_PIN_NUM-1:0] o_ochk_set,
  output logic                    o_ochk_evt,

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
  logic [PARA_PIN_NUM-1:0] w_drv_oe;
  logic [PARA_PIN_NUM-1:0] w_drv_out;
  logic [PARA_PIN_NUM-1:0] w_chk_ok;

  // Safe override per pin: a safe pin drives its safe enable and value, gated by the enable so
  // that a disabled safe pin is released (high impedance) with data 0 (MFN-04).
  assign w_safe_pin = {PARA_PIN_NUM{w_safe_act}} & i_safe_en;
  assign o_pad_oe   = (w_safe_pin & i_safe_oe) | (~w_safe_pin & w_mux_oe);
  assign o_pad_out  = (w_safe_pin & i_safe_val & i_safe_oe) | (~w_safe_pin & w_mux_out);

  // Driven value for the loopback check: the GPIO source, or the safe state with the synchronized
  // request. It uses CLK-APB flops only; the clockless request and the alternate functions, which
  // act on the pads directly, do not reach the flops of the check (CDC-008).
  assign w_safe_pin_s = {PARA_PIN_NUM{w_safe_act_s}} & i_safe_en;
  assign w_drv_oe     = (w_safe_pin_s & i_safe_oe) | (~w_safe_pin_s & i_gpio_oe);
  assign w_drv_out    = (w_safe_pin_s & i_safe_val & i_safe_oe) | (~w_safe_pin_s & i_gpio_out);

  // Loopback check qualifier: the pad is driven from the GPIO source or the safe state.
  assign w_chk_ok     = w_drv_oe & (~w_src_alt | w_safe_pin_s);

  // Safe control: synchronized request with edge detect, hold flag set on a latched rising
  // edge and cleared by a release write while the synchronized request is 0 (set wins).
  if (PARA_SAFE_EN == 32'd1) begin : gen_safe
    logic w_safe_req_s;
    logic reg_safe_req_d;
    logic reg_safe_hold;
    logic reg_safe_evt;
    logic w_safe_rise;

    // Rising edge of the synchronized request and the clockless active term.
    assign w_safe_rise  = w_safe_req_s & ~reg_safe_req_d;
    assign w_safe_act   = i_safe_req | reg_safe_hold;
    assign w_safe_act_s = w_safe_req_s | reg_safe_hold;
    assign o_safe_req_s = w_safe_req_s;
    assign o_safe_hold  = reg_safe_hold;
    assign o_safe_evt   = reg_safe_evt;

    // Request delay and event pulse flops.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_safe_req
      if (!i_rst_n_apb) begin
        reg_safe_req_d <= 1'b0;
        reg_safe_evt   <= 1'b0;
      end
      else begin
        reg_safe_req_d <= w_safe_req_s;
        reg_safe_evt   <= w_safe_rise;
      end
    end

    // Hold flag: set on a latched rising edge, cleared by a release write while the
    // synchronized request is 0; the set has priority (MFN-05, MFN-06).
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_safe_hold
      if (!i_rst_n_apb)
        reg_safe_hold <= 1'b0;
      else if (w_safe_rise && i_safe_latch)
        reg_safe_hold <= 1'b1;
      else if (i_safe_rel_we && !w_safe_req_s)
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
      .o_q         (w_safe_req_s)
    );
  end
  else begin : gen_no_safe
    // Safe state removed: no override and status outputs tied to 0.
    assign w_safe_act   = 1'b0;
    assign w_safe_act_s = 1'b0;
    assign o_safe_req_s = 1'b0;
    assign o_safe_hold  = 1'b0;
    assign o_safe_evt   = 1'b0;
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

    // Tick at a prescaler value of 0; the effective length is at least 1.
    assign w_tick     = (reg_ochk_presc_cnt == 8'd0);
    assign w_len_eff  = (i_ochk_len == 4'd0) ? 4'd1 : i_ochk_len;
    assign o_ochk_set = reg_ochk_set;
    assign o_ochk_evt = |reg_ochk_set;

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
      assign w_mis        = i_pad_sync[gen_idx] ^ w_drv_out[gen_idx];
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
    assign o_ochk_evt = 1'b0;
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
