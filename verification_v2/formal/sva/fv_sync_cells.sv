// Formal models of the synchronizer cells, used only with gpio_wake_formal.  Same shift chain and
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
