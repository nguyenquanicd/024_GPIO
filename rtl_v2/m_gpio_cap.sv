/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-23
 * Description  : GPIO 2.0 parallel capture (spec M03): strobe synchronizer, strobe edge with a
 *                delay of 1 + dly cycles, a flip-flop capture buffer with overflow and busy
 *                errors, and the four-phase capture DMA requester. The software pop is a write
 *                of 1 to gpio_cap_pop: the write event of u_csr is delayed one cycle, when the
 *                write-only field holds the written value (ASM-003).
 */
`timescale 1ns/1ps

module m_gpio_cap #(
  // Parameter Description: number of GPIO pins.
  // Parameter values: 1 to 32; default is 8.
  // Parameter unit: count
  parameter logic [31:0] PARA_PIN_NUM = 8,
  // Parameter Description: capture word width.
  // Parameter values: 8 or 16; default is 8; PARA_CAP_LSB + PARA_CAP_W <= PARA_PIN_NUM.
  // Parameter unit: bit
  parameter logic [31:0] PARA_CAP_W = 8,
  // Parameter Description: capture buffer depth.
  // Parameter values: 2, 4, 8 or 16; default is 4.
  // Parameter unit: count
  parameter logic [31:0] PARA_CAP_DEPTH = 4,
  // Parameter Description: lowest captured pin.
  // Parameter values: 0 to PARA_PIN_NUM - PARA_CAP_W; default is 0.
  // Parameter unit: count
  parameter logic [31:0] PARA_CAP_LSB = 0,
  // Parameter Description: flops per synchronizer (FEAT-024).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_SYNC_STAGES = 2,
  localparam logic [31:0] LPARA_SYNC_TYPE = (PARA_SYNC_STAGES == 32'd3) ? 32'd3 : 32'd2,
  localparam logic [31:0] LPARA_CAP_PTR_W = (PARA_CAP_DEPTH <= 32'd2) ? 32'd1
                                          : (PARA_CAP_DEPTH <= 32'd4) ? 32'd2
                                          : (PARA_CAP_DEPTH <= 32'd8) ? 32'd3 : 32'd4,
  localparam logic [31:0] LPARA_CAP_CNT_W = LPARA_CAP_PTR_W + 32'd1,
  localparam logic [31:0] LPARA_CAP_POP_ADDR = 32'h0000_010C
) (
  // Clock and reset
  input  wire                     i_clk_apb,
  input  wire                     i_rst_n_apb,

  // Capture strobe and data
  input  wire                     i_cap_strb,
  input  wire  [PARA_PIN_NUM-1:0] i_cap_in,

  // Capture settings and software pop
  input  wire                     i_cap_en,
  input  wire                     i_cap_rise,
  input  wire  [1:0]              i_cap_dly,
  input  wire                     i_cap_pop,
  input  wire                     i_reg_wr_en,
  input  wire  [15:0]             i_reg_wr_addr,

  // Capture status and data to the CSR
  output logic                    o_cap_sts_req,
  output logic                    o_cap_sts_empty,
  output logic                    o_cap_sts_full,
  output logic [4:0]              o_cap_sts_level,
  output logic [15:0]             o_cap_data,

  // Error events to u_ctrl
  output logic                    o_cap_ovf,
  output logic                    o_cap_err,

  // Capture DMA handshake
  output logic                    o_dma_cap_req,
  input  wire                     i_dma_cap_ack
);

  // Internal signal declarations
  logic                       w_strb_s;
  logic                       reg_strb_d;
  logic                       w_edge;
  logic [1:0]                 reg_dly_cnt;
  logic                       reg_dly_busy;
  logic                       w_cap_we;
  logic [PARA_CAP_W-1:0]      reg_fifo_mem [PARA_CAP_DEPTH-1:0];
  logic [LPARA_CAP_PTR_W-1:0] reg_wr_ptr;
  logic [LPARA_CAP_PTR_W-1:0] reg_rd_ptr;
  logic [LPARA_CAP_CNT_W-1:0] reg_fifo_cnt;
  logic                       w_full;
  logic                       w_empty;
  logic                       w_push;
  logic                       w_pop;
  logic                       w_hs_done;
  logic                       reg_ovf;
  logic                       reg_err;
  logic [15:0]                reg_cap_data;
  logic                       w_sw_pop;
  logic                       reg_pop_evt;

  // Edge and buffer state: the selected strobe edge while enabled; push on a delayed write when
  // the buffer is not full; pop on the DMA completion or a software pop when not empty.
  assign w_edge  = i_cap_en & (i_cap_rise ? (w_strb_s & ~reg_strb_d) : (~w_strb_s & reg_strb_d));
  assign w_full  = (reg_fifo_cnt == LPARA_CAP_CNT_W'(PARA_CAP_DEPTH));
  assign w_empty = (reg_fifo_cnt == '0);
  assign w_push  = w_cap_we & ~w_full;
  assign w_sw_pop = reg_pop_evt & i_cap_pop;
  assign w_pop   = (w_hs_done | w_sw_pop) & ~w_empty;
  assign w_cap_we = reg_dly_busy & (reg_dly_cnt == 2'd0);

  // Status outputs: buffer flags, level and the registered head word.
  assign o_cap_sts_req   = o_dma_cap_req;
  assign o_cap_sts_empty = w_empty;
  assign o_cap_sts_full  = w_full;
  assign o_cap_sts_level = 5'(reg_fifo_cnt);
  assign o_cap_data      = reg_cap_data;
  assign o_cap_ovf       = reg_ovf;
  assign o_cap_err       = reg_err;

  // Strobe delay: keeps the previous synchronized strobe; an edge while idle starts a count of
  // dly cycles and the write is issued when the count reaches 0 (1 + dly cycles after the edge).
  // An edge while busy is dropped and flagged. Disabling flushes the pipeline (MFN-05).
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_strb
    if (!i_rst_n_apb) begin
      reg_strb_d   <= 1'b0;
      reg_dly_cnt  <= '0;
      reg_dly_busy <= 1'b0;
    end
    else begin
      reg_strb_d <= w_strb_s;
      casez ({i_cap_en, reg_dly_busy, w_edge, reg_dly_cnt == 2'd0})
        4'b0???: begin
          reg_dly_cnt  <= '0;
          reg_dly_busy <= 1'b0;
        end
        4'b101?: begin
          reg_dly_cnt  <= i_cap_dly;
          reg_dly_busy <= 1'b1;
        end
        4'b11?1: begin
          reg_dly_cnt  <= '0;
          reg_dly_busy <= 1'b0;
        end
        4'b11?0: begin
          reg_dly_cnt  <= reg_dly_cnt - 2'd1;
          reg_dly_busy <= 1'b1;
        end
        default: begin
          reg_dly_cnt  <= reg_dly_cnt;
          reg_dly_busy <= reg_dly_busy;
        end
      endcase
    end
  end

  // Write event of gpio_cap_pop, delayed to the cycle the field holds the written value.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_pop_evt
    if (!i_rst_n_apb)
      reg_pop_evt <= 1'b0;
    else
      reg_pop_evt <= i_reg_wr_en & (i_reg_wr_addr == LPARA_CAP_POP_ADDR[15:0]);
  end

  // Error pulses: a write on a full buffer (overflow) and an edge while the delay is busy.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_err
    if (!i_rst_n_apb) begin
      reg_ovf <= 1'b0;
      reg_err <= 1'b0;
    end
    else begin
      reg_ovf <= w_cap_we & w_full;
      reg_err <= w_edge & reg_dly_busy;
    end
  end

  // Capture buffer pointers and fill count: a push and a pop in the same cycle keep the count;
  // disabling flushes the buffer.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_ptr
    if (!i_rst_n_apb) begin
      reg_wr_ptr   <= '0;
      reg_rd_ptr   <= '0;
      reg_fifo_cnt <= '0;
    end
    else begin
      casez ({i_cap_en, w_push, w_pop})
        3'b0??: begin
          reg_wr_ptr   <= '0;
          reg_rd_ptr   <= '0;
          reg_fifo_cnt <= '0;
        end
        3'b110: begin
          reg_wr_ptr   <= reg_wr_ptr + 1'b1;
          reg_rd_ptr   <= reg_rd_ptr;
          reg_fifo_cnt <= reg_fifo_cnt + 1'b1;
        end
        3'b101: begin
          reg_wr_ptr   <= reg_wr_ptr;
          reg_rd_ptr   <= reg_rd_ptr + 1'b1;
          reg_fifo_cnt <= reg_fifo_cnt - 1'b1;
        end
        3'b111: begin
          reg_wr_ptr   <= reg_wr_ptr + 1'b1;
          reg_rd_ptr   <= reg_rd_ptr + 1'b1;
          reg_fifo_cnt <= reg_fifo_cnt;
        end
        default: begin
          reg_wr_ptr   <= reg_wr_ptr;
          reg_rd_ptr   <= reg_rd_ptr;
          reg_fifo_cnt <= reg_fifo_cnt;
        end
      endcase
    end
  end

  // Buffer storage: resetless payload written on a push; read only while the count says the
  // entry is valid (SEQ-04). The pointer width covers the depth exactly (power of two).
  always_ff @(posedge i_clk_apb) begin : p_ff_mem
    if (w_push)
      reg_fifo_mem[reg_wr_ptr] <= i_cap_in[PARA_CAP_LSB +: PARA_CAP_W];
  end

  // Registered head word, zero-extended to 16 bits; 0 while the buffer is empty (DP-006).
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_head
    if (!i_rst_n_apb)
      reg_cap_data <= '0;
    else if (w_empty)
      reg_cap_data <= '0;
    else
      reg_cap_data <= 16'(reg_fifo_mem[reg_rd_ptr]);
  end

  // Strobe synchronizer u_sync_strb (CDC-007).
  m_vlsit_afifo_cell_sync #(
    .PARA_AFIFO_CELL_RST_VAL (32'd0),
    .PARA_AFIFO_CELL_TYPE    (LPARA_SYNC_TYPE)
  ) u_sync_strb (
    .i_clk_dst   (i_clk_apb),
    .i_rst_n_dst (i_rst_n_apb),
    .i_d         (i_cap_strb),
    .o_q         (w_strb_s)
  );

  // Capture DMA requester u_hs_cap: requests while the buffer holds a word.
  m_gpio_hs u_hs_cap (
    .i_clk_apb   (i_clk_apb),
    .i_rst_n_apb (i_rst_n_apb),
    .i_en        (i_cap_en),
    .i_pend      (~w_empty),
    .o_done      (w_hs_done),
    .o_req       (o_dma_cap_req),
    .i_ack       (i_dma_cap_ack)
  );

endmodule
