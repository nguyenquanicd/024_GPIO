/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-28
 * Description  : GPIO 2.1 alarm block (SM-10): one sticky alarm bit per detector in the clock
 *                domain of the detector, the two alarm outputs, the request for the safe level and
 *                the crossing of the clear and injection requests to CLK-AON. An alarm cannot be
 *                masked. Each alarm wire has its own flops with the opposite polarity. The bits of
 *                CLK-AON act without CLK-APB. The resets come from the reset synchronizers of the
 *                lockstep copies, so a wrong reset of the main logic does not clear an alarm.
 *                Decision: DEC-046 (ready flag of the request handshake after a reset).
 */
`timescale 1ns/1ps

module m_gpio_alarm #(
  // Parameter Description: number of GPIO pins.
  // Parameter values: 1 to 32; default is 8.
  // Parameter unit: count
  parameter logic [31:0] PARA_PIN_NUM = 8,
  // Parameter Description: flops per synchronizer (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2,
  localparam logic [31:0] LPARA_DET_NUM = 12,
  localparam logic [31:0] LPARA_AON_NUM = 3,
  localparam logic [31:0] LPARA_REQ_NUM = 2 * LPARA_AON_NUM,
  localparam logic [31:0] LPARA_BIT_DCLS_AON = 1,
  localparam logic [31:0] LPARA_BIT_RST_APB = 2,
  localparam logic [31:0] LPARA_BIT_RST_AON = 3,
  localparam logic [31:0] LPARA_BIT_SYNC_AON = 5,
  localparam logic [31:0] LPARA_BIT_PAR = 11,
  localparam logic [31:0] LPARA_STS_W = 2 * LPARA_AON_NUM + LPARA_REQ_NUM + 32'd3,
  localparam logic [31:0] LPARA_STS_RST = ((32'd1 << LPARA_AON_NUM) - 32'd1) << LPARA_AON_NUM,
  localparam logic [31:0] LPARA_CTL_W = LPARA_REQ_NUM + PARA_PIN_NUM
) (
  // Clocks and resets of the two domains
  input  wire                      i_clk_apb,
  input  wire                      i_rst_n_apb,
  input  wire                      i_clk_aon,
  input  wire                      i_rst_n_aon,

  // Handshake reset in CLK-AON: asserted without a clock by the reset pin of either domain
  input  wire                      i_rst_n_hs,

  // Errors of the detectors of CLK-APB; the bits 1, 3 and 5 are not used
  input  wire  [LPARA_DET_NUM-1:0] i_err_apb,

  // Errors of the detectors of CLK-AON {wake synchronizers, level synchronizers, resets,
  // lockstep} and its compare state
  input  wire  [LPARA_AON_NUM:0]   i_err_aon,
  input  wire                      i_run_aon,

  // Compare not started in time: flops with the reset of the main logic
  input  wire                      i_dead_apb,
  input  wire                      i_dead_aon,

  // Clear and injection requests of software, one bit per detector
  input  wire  [LPARA_DET_NUM-1:0] i_clr,
  input  wire  [LPARA_DET_NUM-1:0] i_inj,
  output logic [LPARA_AON_NUM-1:0] o_inj_aon,

  // Watched pins for the synchronizer check in CLK-AON
  input  wire  [PARA_PIN_NUM-1:0]  i_sfty_pin,
  output logic [PARA_PIN_NUM-1:0]  o_sfty_pin_aon,

  // Status for gpio_sfty_sts
  output logic [LPARA_DET_NUM-1:0] o_alarm_sts,
  output logic                     o_run_aon_s,
  output logic                     o_busy,

  // Safe level request to u_pad: both polarities, and synchronous to CLK-APB
  output logic                     o_force_p,
  output logic                     o_force_n,
  output logic                     o_force_s,

  // Alarm outputs of the IP
  output logic                     o_safety_alarm_p,
  output logic                     o_safety_alarm_n
);

  logic [LPARA_DET_NUM-1:0] w_apb_bit;
  logic [LPARA_DET_NUM-1:0] reg_apb_p;
  logic [LPARA_DET_NUM-1:0] reg_apb_n;
  logic [LPARA_AON_NUM-1:0] w_err_aon;
  logic [LPARA_AON_NUM-1:0] reg_aon_p;
  logic [LPARA_AON_NUM-1:0] reg_aon_n;
  logic [LPARA_AON_NUM-1:0] w_aon_p_s;
  logic [LPARA_AON_NUM-1:0] w_aon_n_s;
  logic [LPARA_AON_NUM-1:0] w_aon_sts_s;
  logic                     w_dead_aon_s;
  logic [LPARA_REQ_NUM-1:0] w_req_new;
  logic [LPARA_REQ_NUM-1:0] reg_req;
  logic [LPARA_REQ_NUM-1:0] w_req_s;
  logic [LPARA_REQ_NUM-1:0] reg_req_d;
  logic [LPARA_REQ_NUM-1:0] w_req_pls;
  logic [LPARA_REQ_NUM-1:0] w_ack_s;
  logic [3:0]               reg_rdy_dly;
  logic                     w_rdy_s;
  logic [LPARA_STS_W-1:0]   w_sts_a;
  logic [LPARA_STS_W-1:0]   w_sts_s;
  logic [LPARA_CTL_W-1:0]   w_ctl_a;
  logic [LPARA_CTL_W-1:0]   w_ctl_s;

  // Detectors of CLK-APB: all bits except the three of CLK-AON.
  // Mask of the bits that belong to CLK-APB.
  always_comb begin : p_com_apb_bit
    w_apb_bit                          = '1;
    w_apb_bit[LPARA_BIT_DCLS_AON[3:0]] = 1'b0;
    w_apb_bit[LPARA_BIT_RST_AON[3:0]]  = 1'b0;
    w_apb_bit[LPARA_BIT_SYNC_AON[3:0]] = 1'b0;
  end

  // Sticky alarm bits of CLK-APB, one flop per wire: an error wins over a clear.
  // Positive wire: 1 is an alarm.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_apb_p
    if (!i_rst_n_apb)
      reg_apb_p <= '0;
    else
      reg_apb_p <= w_apb_bit & ((reg_apb_p & ~i_clr) | i_err_apb);
  end
  // Negative wire: 0 is an alarm.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_apb_n
    if (!i_rst_n_apb)
      reg_apb_n <= '1;
    else
      reg_apb_n <= ~w_apb_bit | ((reg_apb_n | i_clr) & ~i_err_apb);
  end

  // Sticky alarm bits of CLK-AON, one flop per wire: an error wins over a clear. The two
  // synchronizer banks of CLK-AON share one bit.
  assign w_err_aon = {i_err_aon[3] | i_err_aon[2], i_err_aon[1:0]};
  // Positive wire: 1 is an alarm.
  always_ff @(posedge i_clk_aon, negedge i_rst_n_aon) begin : p_ff_aon_p
    if (!i_rst_n_aon)
      reg_aon_p <= '0;
    else
      reg_aon_p <= (reg_aon_p & ~w_req_pls[LPARA_AON_NUM-1:0]) | w_err_aon;
  end
  // Negative wire: 0 is an alarm.
  always_ff @(posedge i_clk_aon, negedge i_rst_n_aon) begin : p_ff_aon_n
    if (!i_rst_n_aon)
      reg_aon_n <= '1;
    else
      reg_aon_n <= (reg_aon_n | w_req_pls[LPARA_AON_NUM-1:0]) & ~w_err_aon;
  end

  // Alarm outputs, and the safe level request without the bus parity (alarm only). A dead compare
  // acts directly, because its cause can hold the alarm flops in reset.
  assign o_safety_alarm_p = (|reg_apb_p) | (|reg_aon_p) | i_dead_apb | i_dead_aon;
  assign o_safety_alarm_n = (&reg_apb_n) & (&reg_aon_n) & ~i_dead_apb & ~i_dead_aon;
  assign o_force_p        = (|reg_apb_p[LPARA_BIT_PAR-1:0]) | (|reg_aon_p) | i_dead_apb | i_dead_aon;
  assign o_force_s        = (|reg_apb_p[LPARA_BIT_PAR-1:0]) | (|w_aon_sts_s) | i_dead_apb;
  // The request on the negative wire.
  assign o_force_n        = (&reg_apb_n[LPARA_BIT_PAR-1:0]) & (&reg_aon_n)
                          & ~i_dead_apb & ~i_dead_aon;

  // Status: an alarm on either wire of a detector; the bits of CLK-AON are synchronized.
  // A dead compare shows in the reset bit of its domain.
  assign w_aon_sts_s = w_aon_p_s | ~w_aon_n_s | {1'b0, w_dead_aon_s, 1'b0};
  // Status bits in the order of gpio_sfty_sts.
  always_comb begin : p_com_sts
    o_alarm_sts                          = reg_apb_p | ~reg_apb_n;
    o_alarm_sts[LPARA_BIT_RST_APB[3:0]]  = reg_apb_p[LPARA_BIT_RST_APB[3:0]]
                                         | ~reg_apb_n[LPARA_BIT_RST_APB[3:0]] | i_dead_apb;
    o_alarm_sts[LPARA_BIT_DCLS_AON[3:0]] = w_aon_sts_s[0];
    o_alarm_sts[LPARA_BIT_RST_AON[3:0]]  = w_aon_sts_s[1];
    o_alarm_sts[LPARA_BIT_SYNC_AON[3:0]] = w_aon_sts_s[2];
  end

  // Requests to CLK-AON {injections, clears}: level handshake per bit. A request stays until its
  // acknowledge arrives; a new request is accepted only when the old handshake is over, and after a
  // reset of either domain only when the ready flag is back (DEC-046).
  assign w_req_new = {i_inj[LPARA_BIT_SYNC_AON[3:0]], i_inj[LPARA_BIT_RST_AON[3:0]],
                      i_inj[LPARA_BIT_DCLS_AON[3:0]], i_clr[LPARA_BIT_SYNC_AON[3:0]],
                      i_clr[LPARA_BIT_RST_AON[3:0]], i_clr[LPARA_BIT_DCLS_AON[3:0]]};
  // Busy while a clear or injection request waits for its acknowledge, and while not ready.
  assign o_busy    = (|reg_req) | (|w_ack_s) | ~w_rdy_s;
  // Requests: set by software, ended by the acknowledge.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_req
    if (!i_rst_n_apb)
      reg_req <= '0;
    else
      reg_req <= (reg_req | (w_req_new & {LPARA_REQ_NUM{w_rdy_s}})) & ~w_ack_s;
  end

  // Ready flag: falls with a reset of either domain and returns 4 cycles after the synchronous
  // release of i_rst_n_hs, when no old request is left in the synchronizers.
  always_ff @(posedge i_clk_aon, negedge i_rst_n_hs) begin : p_ff_rdy
    if (!i_rst_n_hs)
      reg_rdy_dly <= '0;
    else
      reg_rdy_dly <= {reg_rdy_dly[2:0], 1'b1};
  end

  // Request edge in CLK-AON: a one-cycle pulse; the delayed request is the acknowledge.
  assign w_req_pls = w_req_s & ~reg_req_d;
  assign o_inj_aon = w_req_pls[LPARA_AON_NUM +: LPARA_AON_NUM];
  // Delayed request, sent back as the acknowledge.
  always_ff @(posedge i_clk_aon, negedge i_rst_n_aon) begin : p_ff_req_d
    if (!i_rst_n_aon)
      reg_req_d <= '0;
    else
      reg_req_d <= w_req_s;
  end

  // Synchronizers into CLK-APB: alarm bits, acknowledges, compare state and ready flag. The
  // negative wires
  // reset to 1, their value without an alarm, so a reset of CLK-APB shows no alarm.
  assign w_sts_a = {reg_rdy_dly[3], i_dead_aon, i_run_aon, reg_req_d, reg_aon_n, reg_aon_p};
  assign {w_rdy_s, w_dead_aon_s, o_run_aon_s, w_ack_s, w_aon_n_s, w_aon_p_s} = w_sts_s;
  for (genvar gen_idx = 0; gen_idx < LPARA_STS_W; gen_idx++) begin : gen_sync_sts
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL ({31'd0, LPARA_STS_RST[gen_idx]}),
      .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
    ) u_sync_sts (
      .i_clk_dst   (i_clk_apb),
      .i_rst_n_dst (i_rst_n_apb),
      .i_d         (w_sts_a[gen_idx]),
      .o_q         (w_sts_s[gen_idx])
    );
  end

  // Synchronizers into CLK-AON: requests and the watched pins, which are quasi-static.
  assign w_ctl_a = {i_sfty_pin, reg_req};
  assign {o_sfty_pin_aon, w_req_s} = w_ctl_s;
  for (genvar gen_idx = 0; gen_idx < LPARA_CTL_W; gen_idx++) begin : gen_sync_ctl
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL (32'd0),
      .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
    ) u_sync_ctl (
      .i_clk_dst   (i_clk_aon),
      .i_rst_n_dst (i_rst_n_aon),
      .i_d         (w_ctl_a[gen_idx]),
      .o_q         (w_ctl_s[gen_idx])
    );
  end

endmodule
