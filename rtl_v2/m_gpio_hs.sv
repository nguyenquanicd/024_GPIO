/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-23
 * Description  : GPIO 2.0 four-phase DMA request handshake requester (spec M04, FSM hs of TOP
 *                10.1). The request rises while work is pending and the acknowledge is low,
 *                stays high until the acknowledge is seen, and the next request waits for the
 *                acknowledge to return low. o_done pulses for one cycle on each completion.
 */
`timescale 1ns/1ps

module m_gpio_hs (
  // Clock and reset
  input  wire  i_clk_apb,
  input  wire  i_rst_n_apb,

  // Control from the parent
  input  wire  i_en,
  input  wire  i_pend,
  output logic o_done,

  // DMA handshake
  output logic o_req,
  input  wire  i_ack
);

  // FSM hs states: IDLE waits for pending work, REQ holds the request until the acknowledge,
  // WAIT_LOW waits for the acknowledge to fall. Encoding 2'b11 is unused and recovers to IDLE.
  typedef enum logic [1:0] {
    ENUM_ST_HS_IDLE     = 2'b00,
    ENUM_ST_HS_REQ      = 2'b01,
    ENUM_ST_HS_WAIT_LOW = 2'b10
  } hs_state_type_def;

  hs_state_type_def reg_fsm_hs_current_state;
  hs_state_type_def w_fsm_hs_nxt_state;

  // Current state register: reset to IDLE, otherwise takes the next state every cycle.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_fsm_hs
    if (!i_rst_n_apb)
      reg_fsm_hs_current_state <= ENUM_ST_HS_IDLE;
    else
      reg_fsm_hs_current_state <= w_fsm_hs_nxt_state;
  end

  // Next state: a disabled requester always returns to IDLE (flush, MFN-04).
  // IDLE -> REQ when work is pending and the acknowledge is low; REQ -> WAIT_LOW on the
  // acknowledge; WAIT_LOW -> IDLE when the acknowledge falls. The unused encoding recovers to IDLE.
  always_comb begin : p_com_fsm_hs_nxt
    w_fsm_hs_nxt_state = reg_fsm_hs_current_state;
    case (reg_fsm_hs_current_state)
      ENUM_ST_HS_IDLE: begin
        if (i_en && i_pend && !i_ack)
          w_fsm_hs_nxt_state = ENUM_ST_HS_REQ;
      end
      ENUM_ST_HS_REQ: begin
        casez ({i_en, i_ack})
          2'b0?:   w_fsm_hs_nxt_state = ENUM_ST_HS_IDLE;
          2'b11:   w_fsm_hs_nxt_state = ENUM_ST_HS_WAIT_LOW;
          default: w_fsm_hs_nxt_state = ENUM_ST_HS_REQ;
        endcase
      end
      ENUM_ST_HS_WAIT_LOW: begin
        if (!i_en || !i_ack)
          w_fsm_hs_nxt_state = ENUM_ST_HS_IDLE;
      end
      default: w_fsm_hs_nxt_state = ENUM_ST_HS_IDLE;
    endcase
  end

  // Outputs: the request is decoded from the state only (Moore); the completion pulse marks the
  // REQ -> WAIT_LOW transition, so it depends on the acknowledge as well (Mealy output).
  always_comb begin : p_com_fsm_hs_out
    o_req  = 1'b0;
    o_done = 1'b0;
    case (reg_fsm_hs_current_state)
      ENUM_ST_HS_REQ: begin
        o_req  = 1'b1;
        o_done = i_en & i_ack;
      end
      default: begin
        o_req  = 1'b0;
        o_done = 1'b0;
      end
    endcase
  end

endmodule
