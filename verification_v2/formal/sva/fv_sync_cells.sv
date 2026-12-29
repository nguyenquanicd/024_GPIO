// Formal models of the synchronizer cells, used in the WAKE, VLD, SFS and SFD runs.  Same shift chain and
// reset as the library cells VLSIT_CELL_SYNC_2FF_RN and _3FF_RN; in addition the first flop may take
// the old value of a data bit that changed since the last clock edge (one cycle late).  w_late is
// left open on purpose: the flow makes it a free value in every step.
module VLSIT_CELL_SYNC_2FF_RN (input wire CK, input wire RN, input wire D, output logic Q);
  logic       w_late;
  logic       reg_d = 1'b0;
  logic [1:0] reg_chain;
  always_ff @(posedge CK) reg_d <= D;
  always_ff @(posedge CK, negedge RN)
    if (!RN) reg_chain <= '0;
    else reg_chain <= {reg_chain[0], w_late ? reg_d : D};
  assign Q = reg_chain[1];
endmodule

module VLSIT_CELL_SYNC_3FF_RN (input wire CK, input wire RN, input wire D, output logic Q);
  logic       w_late;
  logic       reg_d = 1'b0;
  logic [2:0] reg_chain;
  always_ff @(posedge CK) reg_d <= D;
  always_ff @(posedge CK, negedge RN)
    if (!RN) reg_chain <= '0;
    else reg_chain <= {reg_chain[1:0], w_late ? reg_d : D};
  assign Q = reg_chain[2];
endmodule

// Formal model of the library reset synchronizer: same shift chain; in addition the first flop may stay 0
// at the first edge after the reset pin rises, because the pin may rise too close to the edge.  Only the
// reset synchronizers see such a release: every other reset of the design comes out of one of them and
// rises directly after a clock edge.
module m_vlsit_rst_sync #(parameter logic [31:0] PARA_RST_SYNC_TYPE = 2) (
  input wire i_clk_dst, input wire i_rst_n_src, output logic o_rst_n_dst);
  localparam logic [31:0] LPARA_N = (PARA_RST_SYNC_TYPE == 32'd3) ? 32'd3 : 32'd2;
  logic               w_late;
  logic               reg_rn = 1'b0;                      // reset level at the last clock edge
  logic [LPARA_N-1:0] reg_chain;
  always_ff @(posedge i_clk_dst) reg_rn <= i_rst_n_src;
  always_ff @(posedge i_clk_dst, negedge i_rst_n_src)
    if (!i_rst_n_src) reg_chain <= '0;
    else reg_chain <= {reg_chain[LPARA_N-2:0], w_late ? reg_rn : 1'b1};
  assign o_rst_n_dst = reg_chain[LPARA_N-1];
endmodule
