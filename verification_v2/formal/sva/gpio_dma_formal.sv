// Formal wrapper of the DMA channels of m_gpio_ctrl (REQ-IF-002, REQ-IF-005).
// Bit 0: output DMA, bit 1: pin DMA channel 0, bit 2: pin DMA channel 1.  Each bit is judged with
// its own enable and acknowledge only; the other channels and every other input are free, so a
// request that reacts to the acknowledge of another channel breaks DMA-001 or DMA-002.
module gpio_dma_formal (
  input  logic       i_clk_apb,
  input  logic       i_rst_n_apb,
  input  logic       i_gpio_dout_ctrl_en,
  input  logic       i_gpio_pdma_ctrl_0_en,
  input  logic       i_gpio_pdma_ctrl_1_en,
  input  logic       i_dma_out_ack,
  input  logic [1:0] i_dma_pin_ack,
  output logic       o_dma_out_req,
  output logic [1:0] o_dma_pin_req
);

  logic [2:0] w_en, w_ack, w_req, m_en, m_ack, m_req, m_open;

  assign w_en  = {i_gpio_pdma_ctrl_1_en, i_gpio_pdma_ctrl_0_en, i_gpio_dout_ctrl_en};
  assign w_ack = {i_dma_pin_ack, i_dma_out_ack};
  assign w_req = {o_dma_pin_req, o_dma_out_req};

  fv_reset_start u_start (.i_rst_n(i_rst_n_apb));
  m_gpio_ctrl #(.PARA_PIN_NUM(32'd2), .PARA_DOUT_EN(32'd1), .PARA_PDMA_NUM(32'd2)) u_dut (
    .i_clk_apb(i_clk_apb), .i_rst_n_apb(i_rst_n_apb),
    .i_gpio_dout_ctrl_en(i_gpio_dout_ctrl_en), .i_gpio_pdma_ctrl_0_en(i_gpio_pdma_ctrl_0_en),
    .i_gpio_pdma_ctrl_1_en(i_gpio_pdma_ctrl_1_en),
    .i_dma_out_ack(i_dma_out_ack), .i_dma_pin_ack(i_dma_pin_ack),
    .o_dma_out_req(o_dma_out_req), .o_dma_pin_req(o_dma_pin_req));

  // Previous cycle, and "acknowledge not seen low since it completed a request".
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb)
    if (!i_rst_n_apb) {m_en, m_ack, m_req, m_open} <= '0;
    else begin
      m_en <= w_en; m_ack <= w_ack; m_req <= w_req;
      m_open <= w_ack & ((w_req & w_en) | m_open);
    end

  // An edge event of the selected pin that no completed request has used yet.
  logic [1:0] w_edge, m_new;
  assign w_edge[0] = w_en[1] & (u_dut.i_gpio_pdma_ctrl_0_fall ? u_dut.w_fall32[u_dut.i_gpio_pdma_ctrl_0_pin] : u_dut.w_rise32[u_dut.i_gpio_pdma_ctrl_0_pin]);
  assign w_edge[1] = w_en[2] & (u_dut.i_gpio_pdma_ctrl_1_fall ? u_dut.w_fall32[u_dut.i_gpio_pdma_ctrl_1_pin] : u_dut.w_rise32[u_dut.i_gpio_pdma_ctrl_1_pin]);
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb)
    if (!i_rst_n_apb) m_new <= '0;
    else m_new <= w_en[2:1] & ((m_new & ~(w_req[2:1] & w_ack[2:1])) | w_edge);

  // DMA-001: a request rises only after a cycle with its enable high and its acknowledge low.
  as_dma_rise: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || (((w_req & ~m_req) & ~(m_en & ~m_ack & ~m_open)) == 3'b000));
  c_dma_rise: cover property (@(posedge i_clk_apb) i_rst_n_apb && ((w_req & ~m_req) == 3'b111));
  // DMA-002: a request holds until its own acknowledge or the loss of its own enable, then falls.
  as_dma_fall: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || ((m_req & (w_req ^ (m_en & ~m_ack))) == 3'b000));
  c_dma_fall0: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_req == 3'b111 && w_req == 3'b110 && m_en == 3'b111);
  c_dma_fall1: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_req == 3'b111 && w_req == 3'b101 && m_en == 3'b111);
  c_dma_fall2: cover property (@(posedge i_clk_apb) i_rst_n_apb && m_req == 3'b111 && w_req == 3'b011 && m_en == 3'b111);
  // DMA-003 (REQ-FUNC-019): a pin request rises only for an edge event that is not served yet.
  as_dma_once: assert property (@(posedge i_clk_apb)
      !i_rst_n_apb || ((w_req[2:1] & ~m_req[2:1] & ~m_new) == 2'b00));
  c_dma_once: cover property (@(posedge i_clk_apb) i_rst_n_apb && (w_req[2:1] & ~m_req[2:1]) == 2'b01 && m_new == 2'b01 && w_en[2:1] == 2'b11);
endmodule
