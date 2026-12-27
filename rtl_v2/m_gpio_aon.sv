/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-23
 * Description  : GPIO 2.0 always-on input path (spec M01): pad synchronizer, two-sample glitch
 *                filter with a valid flag, optional debounce (pins of PARA_DBNC_PINS) and
 *                optional wake-up detector with sticky status and a toggle-handshake clear.
 *                Runs on CLK-AON; the settings from CLK-APB are quasi-static (CDC-005) and the
 *                clear mask has one synchronizer per bit and is used one cycle after the
 *                synchronized request toggle changes (CDC-004). The level path (pad and debounce
 *                setting synchronizers, filter, debounce) has its own reset i_rst_n_lvl, which
 *                falls at least one AON cycle after i_rst_n_aon, so the valid flag always falls
 *                before the levels and rises after them (DEC-031).
 */
`timescale 1ns/1ps

module m_gpio_aon #(
  // Parameter Description: number of GPIO pins.
  // Parameter values: 1 to 32; default is 8.
  // Parameter unit: count
  parameter logic [31:0] PARA_PIN_NUM = 8,
  // Parameter Description: debounce logic present (FEAT-009).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_DBNC_EN = 1,
  // Parameter Description: pins with a debounce counter, bit i for pin i (FEAT-019).
  // Parameter values: any 32-bit vector; bits at and above PARA_PIN_NUM are ignored; default all.
  // Parameter unit: none
  parameter logic [31:0] PARA_DBNC_PINS = 32'hFFFF_FFFF,
  // Parameter Description: wake-up detector present (FEAT-010).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_WAKE_EN = 1,
  // Parameter Description: flops per synchronizer (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2,
  localparam logic [31:0] LPARA_PRESC_W = 20,
  localparam logic [31:0] LPARA_LEN_W = 4,
  localparam logic [31:0] LPARA_DB_W = PARA_PIN_NUM + LPARA_PRESC_W + LPARA_LEN_W,
  localparam logic [31:0] LPARA_CFG_W = LPARA_DB_W + 3 * PARA_PIN_NUM + 1,
  localparam logic [31:0] LPARA_PIN_MASK = (PARA_PIN_NUM >= 32'd32) ? 32'hFFFF_FFFF
                                         : ((32'd1 << PARA_PIN_NUM) - 32'd1),
  localparam logic [31:0] LPARA_DBNC_PINS = PARA_DBNC_PINS & LPARA_PIN_MASK,
  localparam logic [31:0] LPARA_VLD_DLY = PARA_SYNC_STAGES + 32'd1
) (
  // Clock and reset
  input  wire                     i_clk_aon,
  input  wire                     i_rst_n_aon,

  // Level path reset: i_rst_n_aon delayed in CLK-AON, both edges synchronous to i_clk_aon
  input  wire                     i_rst_n_lvl,

  // Pad inputs
  input  wire  [PARA_PIN_NUM-1:0] i_pad_in,

  // Debounce and wake settings (CLK-APB, quasi-static)
  input  wire  [PARA_PIN_NUM-1:0] i_dbnc_en,
  input  wire  [19:0]             i_dbnc_presc,
  input  wire  [3:0]              i_dbnc_len,
  input  wire  [PARA_PIN_NUM-1:0] i_wake_en,
  input  wire  [PARA_PIN_NUM-1:0] i_wake_fall,
  input  wire  [PARA_PIN_NUM-1:0] i_wake_both,

  // Wake status clear handshake
  input  wire                     i_clr_req_tgl,
  input  wire  [PARA_PIN_NUM-1:0] i_clr_mask,
  output logic                    o_clr_ack_tgl,

  // Handshake reset: asserted by a reset of either domain, released in CLK-AON
  input  wire                     i_rst_n_hs,
  output logic                    o_clr_rdy,

  // Filtered levels and wake status
  output logic [PARA_PIN_NUM-1:0] o_lvl_aon,
  output logic                    o_vld_aon,
  output logic [PARA_PIN_NUM-1:0] o_wake_sts,
  output logic                    o_int_wake
);

  // Internal signal declarations
  logic [PARA_PIN_NUM-1:0] w_pad_sync;
  logic [LPARA_CFG_W-1:0]  w_cfg_async;
  logic [LPARA_CFG_W-1:0]  w_cfg_sync;
  logic [PARA_PIN_NUM-1:0] w_dbnc_en_s;
  logic [19:0]             w_presc_s;
  logic [3:0]              w_len_s;
  logic [PARA_PIN_NUM-1:0] w_wake_en_s;
  logic [PARA_PIN_NUM-1:0] w_wake_fall_s;
  logic [PARA_PIN_NUM-1:0] w_wake_both_s;
  logic                    w_clr_req_s;
  logic [PARA_PIN_NUM-1:0] reg_pad_d;
  logic [PARA_PIN_NUM-1:0] w_lvl_flt_nxt;
  logic [PARA_PIN_NUM-1:0] reg_lvl_flt;
  logic                    reg_lvl_init;
  logic [2:0]              reg_vld_cnt;
  logic                    reg_init_d;
  logic                    reg_vld;
  logic [PARA_PIN_NUM-1:0] w_lvl_out;

  // Setting bundle: all CLK-APB settings and the clear request toggle cross with one
  // synchronizer per bit; they are quasi-static or a single toggle (CDC-004, CDC-005).
  assign w_cfg_async   = {i_clr_req_tgl, i_wake_both, i_wake_fall, i_wake_en, i_dbnc_len,
                          i_dbnc_presc, i_dbnc_en};
  // Field split of the synchronized setting bundle, in the packing order above.
  assign w_dbnc_en_s   = w_cfg_sync[PARA_PIN_NUM-1:0];
  assign w_presc_s     = w_cfg_sync[PARA_PIN_NUM +: LPARA_PRESC_W];
  assign w_len_s       = w_cfg_sync[PARA_PIN_NUM + LPARA_PRESC_W +: LPARA_LEN_W];
  assign w_wake_en_s   = w_cfg_sync[PARA_PIN_NUM + LPARA_PRESC_W + LPARA_LEN_W +: PARA_PIN_NUM];
  assign w_wake_fall_s = w_cfg_sync[2 * PARA_PIN_NUM + LPARA_PRESC_W + LPARA_LEN_W +: PARA_PIN_NUM];
  assign w_wake_both_s = w_cfg_sync[3 * PARA_PIN_NUM + LPARA_PRESC_W + LPARA_LEN_W +: PARA_PIN_NUM];
  assign w_clr_req_s   = w_cfg_sync[LPARA_CFG_W-1];

  // Outputs: the selected filtered or debounced level and the valid flag.
  assign o_lvl_aon = w_lvl_out;
  assign o_vld_aon = reg_vld;

  // Glitch filter: loads a new level only when two consecutive synchronized samples agree, so a
  // pulse shorter than two AON cycles is ignored (MFN-02).
  assign w_lvl_flt_nxt = ((w_pad_sync ~^ reg_pad_d) & w_pad_sync)
                       | ((w_pad_sync ^ reg_pad_d) & reg_lvl_flt);

  // Previous synchronized sample and the filtered level.
  always_ff @(posedge i_clk_aon, negedge i_rst_n_lvl) begin : p_ff_glitch
    if (!i_rst_n_lvl) begin
      reg_pad_d   <= '0;
      reg_lvl_flt <= '0;
    end
    else begin
      reg_pad_d   <= w_pad_sync;
      reg_lvl_flt <= w_lvl_flt_nxt;
    end
  end

  // Level path initialized: counts PARA_SYNC_STAGES + 1 cycles after the level path reset so that
  // the synchronizers hold the real pad level, then rises with the first filtered load.
  always_ff @(posedge i_clk_aon, negedge i_rst_n_lvl) begin : p_ff_lvl_init
    if (!i_rst_n_lvl) begin
      reg_vld_cnt  <= '0;
      reg_lvl_init <= 1'b0;
    end
    else if (reg_vld_cnt == LPARA_VLD_DLY[2:0]) begin
      reg_vld_cnt  <= reg_vld_cnt;
      reg_lvl_init <= 1'b1;
    end
    else begin
      reg_vld_cnt  <= reg_vld_cnt + 3'd1;
      reg_lvl_init <= 1'b0;
    end
  end

  // Valid flag (MFN-06, REQ-RESET-002): falls at once with the AON reset, before the levels are
  // cleared, and rises two cycles after they hold the real pad values. One AON cycle is at least
  // one APB cycle (REQ-CLK-001), so CLK-APB never sees a reset level as valid (DEC-031). It
  // needs two initialized cycles in a row, because in the first cycle after a short AON reset
  // reg_lvl_init may still hold the value from before the reset.
  always_ff @(posedge i_clk_aon, negedge i_rst_n_aon) begin : p_ff_vld
    if (!i_rst_n_aon) begin
      reg_init_d <= 1'b0;
      reg_vld    <= 1'b0;
    end
    else begin
      reg_init_d <= reg_lvl_init;
      reg_vld    <= reg_init_d & reg_lvl_init;
    end
  end

  // Pad synchronizers u_sync_pad: one library synchronizer cell per pin (CDC-002).
  for (genvar gen_idx = 0; gen_idx < PARA_PIN_NUM; gen_idx++) begin : gen_sync_pad
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL (32'd0),
      .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
    ) u_sync_pad (
      .i_clk_dst   (i_clk_aon),
      .i_rst_n_dst (i_rst_n_lvl),
      .i_d         (i_pad_in[gen_idx]),
      .o_q         (w_pad_sync[gen_idx])
    );
  end

  // Setting synchronizers u_sync_cfg: one library synchronizer cell per setting bit. The debounce
  // settings (the low LPARA_DB_W bits) belong to the level path and use its reset; the wake
  // settings and the clear request toggle use the reset of the wake detector.
  for (genvar gen_idx = 0; gen_idx < LPARA_DB_W; gen_idx++) begin : gen_sync_db
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL (32'd0),
      .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
    ) u_sync_cfg (
      .i_clk_dst   (i_clk_aon),
      .i_rst_n_dst (i_rst_n_lvl),
      .i_d         (w_cfg_async[gen_idx]),
      .o_q         (w_cfg_sync[gen_idx])
    );
  end

  for (genvar gen_idx = LPARA_DB_W; gen_idx < LPARA_CFG_W; gen_idx++) begin : gen_sync_cfg
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL (32'd0),
      .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
    ) u_sync_cfg (
      .i_clk_dst   (i_clk_aon),
      .i_rst_n_dst (i_rst_n_aon),
      .i_d         (w_cfg_async[gen_idx]),
      .o_q         (w_cfg_sync[gen_idx])
    );
  end

  // Debounce: a shared down-counting tick prescaler (tick every presc + 1 AON cycles) and, per
  // pin of PARA_DBNC_PINS, a stable counter that restarts whenever the filtered level equals the
  // accepted level and accepts the new level after len ticks (len 0 is treated as 1, MFN-03).
  // With the enable of a pin at 0, and after a reset until the level path is initialized, the
  // accepted level loads the next filtered level (DEC-031), so it equals
  // the filtered level in every cycle. The output level is always the accepted level flop, so no
  // logic is between a flop and the synchronizers of CLK-APB (CDC-003).
  if (PARA_DBNC_EN == 32'd1) begin : gen_dbnc
    logic [19:0]             reg_presc_cnt;
    logic                    w_tick;
    logic [3:0]              w_len_eff;
    logic [PARA_PIN_NUM-1:0] w_lvl_dbnc;

    // Tick at a prescaler value of 0; a length of 0 counts as 1.
    assign w_tick    = (reg_presc_cnt == 20'd0);
    assign w_len_eff = (w_len_s == 4'd0) ? 4'd1 : w_len_s;

    // Tick prescaler: reloads the prescale value at zero, otherwise counts down.
    always_ff @(posedge i_clk_aon, negedge i_rst_n_lvl) begin : p_ff_presc
      if (!i_rst_n_lvl)
        reg_presc_cnt <= '0;
      else if (w_tick)
        reg_presc_cnt <= w_presc_s;
      else
        reg_presc_cnt <= reg_presc_cnt - 20'd1;
    end

    for (genvar gen_idx = 0; gen_idx < PARA_PIN_NUM; gen_idx++) begin : gen_pin
      if (LPARA_DBNC_PINS[gen_idx] == 1'b1) begin : gen_cnt
        logic [3:0] reg_dbnc_cnt;
        logic       reg_lvl_dbnc;
        logic       w_cnt_done;
        logic       w_dbnc_on;

        // Debounce acts once the level path is initialized; before that the level is tracked.
        assign w_dbnc_on  = w_dbnc_en_s[gen_idx] & reg_lvl_init;
        // The next tick completes the stable length.
        assign w_cnt_done = ((reg_dbnc_cnt + 4'd1) >= w_len_eff);

        // Stable counter and accepted level of one pin, highest priority first: disabled
        // (track), level equal (restart), tick at the length (accept), tick (count), hold.
        always_ff @(posedge i_clk_aon, negedge i_rst_n_lvl) begin : p_ff_dbnc
          if (!i_rst_n_lvl) begin
            reg_dbnc_cnt <= '0;
            reg_lvl_dbnc <= 1'b0;
          end
          else begin
            casez ({w_dbnc_on, reg_lvl_flt[gen_idx] == reg_lvl_dbnc, w_tick, w_cnt_done})
              4'b0???: begin
                reg_dbnc_cnt <= '0;
                reg_lvl_dbnc <= w_lvl_flt_nxt[gen_idx];
              end
              4'b11??: begin
                reg_dbnc_cnt <= '0;
                reg_lvl_dbnc <= reg_lvl_dbnc;
              end
              4'b1011: begin
                reg_dbnc_cnt <= '0;
                reg_lvl_dbnc <= reg_lvl_flt[gen_idx];
              end
              4'b1010: begin
                reg_dbnc_cnt <= reg_dbnc_cnt + 4'd1;
                reg_lvl_dbnc <= reg_lvl_dbnc;
              end
              default: begin
                reg_dbnc_cnt <= reg_dbnc_cnt;
                reg_lvl_dbnc <= reg_lvl_dbnc;
              end
            endcase
          end
        end

        // Accepted level: debounced when enabled, otherwise equal to the glitch-filtered level.
        assign w_lvl_dbnc[gen_idx] = reg_lvl_dbnc;
      end
      else begin : gen_no_cnt
        // Pin without a debounce counter: glitch-filtered level only.
        assign w_lvl_dbnc[gen_idx] = reg_lvl_flt[gen_idx];
      end
    end

    // Output level of the debounce block.
    assign w_lvl_out = w_lvl_dbnc;
  end
  else begin : gen_no_dbnc
    // Debounce removed: the output level is the glitch-filtered level.
    assign w_lvl_out = reg_lvl_flt;
  end

  // Wake detector and clear handshake: the previous level is loaded in the first valid cycle
  // without an event; afterwards the selected edge of an enabled pin sets the sticky status.
  // One cycle after a change of the synchronized request toggle the masked bits are cleared and
  // the acknowledge toggles; a set wins over a clear of the same bit (WF-020). The mask has its
  // own synchronizers, because an APB reset may change it at any time; the extra cycle covers a
  // mask bit that arrives one cycle after the toggle.
  if (PARA_WAKE_EN == 32'd1) begin : gen_wake
    logic [PARA_PIN_NUM-1:0] reg_lvl_wd;
    logic                    reg_wd_vld;
    logic [PARA_PIN_NUM-1:0] reg_wake_sts;
    logic                    reg_int_wake;
    logic                    reg_req_d;
    logic                    reg_req_d2;
    logic                    reg_ack_tgl;
    logic [3:0]              reg_rdy_dly;
    logic [PARA_PIN_NUM-1:0] w_mask_s;
    logic                    w_clr;
    logic [PARA_PIN_NUM-1:0] w_rise;
    logic [PARA_PIN_NUM-1:0] w_fall;
    logic [PARA_PIN_NUM-1:0] w_set;
    logic [PARA_PIN_NUM-1:0] w_sts_nxt;

    // Mask synchronizers u_sync_mask: one library synchronizer cell per pin (CDC-004).
    for (genvar gen_idx = 0; gen_idx < PARA_PIN_NUM; gen_idx++) begin : gen_sync_mask
      m_vlsit_afifo_cell_sync #(
        .PARA_AFIFO_CELL_RST_VAL (32'd0),
        .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
      ) u_sync_mask (
        .i_clk_dst   (i_clk_aon),
        .i_rst_n_dst (i_rst_n_aon),
        .i_d         (i_clr_mask[gen_idx]),
        .o_q         (w_mask_s[gen_idx])
      );
    end

    // Clear pulse one cycle after a toggle change, edges of the output level and the wake set.
    assign w_clr     = reg_req_d ^ reg_req_d2;
    assign w_rise    = w_lvl_out & ~reg_lvl_wd;
    assign w_fall    = ~w_lvl_out & reg_lvl_wd;
    assign w_set     = {PARA_PIN_NUM{reg_wd_vld}} & w_wake_en_s
                     & ((w_wake_both_s & (w_rise | w_fall))
                     | (~w_wake_both_s & w_wake_fall_s & w_fall)
                     | (~w_wake_both_s & ~w_wake_fall_s & w_rise));
    // Sticky status: the masked clear first, then the set, so a set wins (WF-020).
    assign w_sts_nxt = (reg_wake_sts & ~({PARA_PIN_NUM{w_clr}} & w_mask_s)) | w_set;

    // Edge reference, sticky status, wake request and the clear handshake flops.
    always_ff @(posedge i_clk_aon, negedge i_rst_n_aon) begin : p_ff_wake
      if (!i_rst_n_aon) begin
        reg_lvl_wd   <= '0;
        reg_wd_vld   <= 1'b0;
        reg_wake_sts <= '0;
        reg_int_wake <= 1'b0;
        reg_req_d    <= 1'b0;
        reg_req_d2   <= 1'b0;
        reg_ack_tgl  <= 1'b0;
      end
      else begin
        reg_lvl_wd   <= w_lvl_out;
        reg_wd_vld   <= reg_vld;
        reg_wake_sts <= w_sts_nxt;
        reg_int_wake <= |w_sts_nxt;
        reg_req_d    <= w_clr_req_s;
        reg_req_d2   <= reg_req_d;
        reg_ack_tgl  <= reg_ack_tgl ^ w_clr;
      end
    end

    // Clear ready (DEC-029): falls with a reset of either domain and returns 4 cycles after the
    // synchronous release of i_rst_n_hs, when no old request toggle is left in the
    // synchronizer and the acknowledge has settled.
    always_ff @(posedge i_clk_aon, negedge i_rst_n_hs) begin : p_ff_clr_rdy
      if (!i_rst_n_hs)
        reg_rdy_dly <= '0;
      else
        reg_rdy_dly <= {reg_rdy_dly[2:0], 1'b1};
    end

    // The clear ready output is the last stage of the shift register.
    assign o_clr_rdy = reg_rdy_dly[3];

    // Wake outputs and the clear acknowledge follow their flops.
    assign o_wake_sts    = reg_wake_sts;
    assign o_int_wake    = reg_int_wake;
    assign o_clr_ack_tgl = reg_ack_tgl;
  end
  else begin : gen_no_wake
    // Wake detector removed: outputs tied to 0.
    assign o_wake_sts    = '0;
    assign o_int_wake    = 1'b0;
    assign o_clr_ack_tgl = 1'b0;
    assign o_clr_rdy     = 1'b0;
  end

endmodule
