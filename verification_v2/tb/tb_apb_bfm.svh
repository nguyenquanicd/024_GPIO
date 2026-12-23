// tb_apb_bfm.svh - APB4 requester with APB5 check signals (IF-001, IF-011)
// Written from VLSIT-GPIO-SPEC 6.2, 6.3, 11.4, REQ-IF-006 and the APB transfer
// rules of IHI 0024D 3.1/3.3/4.1 cited by the specification.  One transfer: SETUP
// for one cycle, ACCESS until PREADY (bounded), then IDLE for a random number of
// cycles (0 = back-to-back SETUP).  The bus is shared with the DMA responders through
// a lock.  Check bits are generated with odd parity (ASM-011); the inj_* registers
// of tb_gpio_top flip single check bits on request.

reg     apb_busy = 1'b0;
integer apb_idle_min = 0, apb_idle_max = 2;   // requester idle cycles between transfers
integer apb_last_wait;                        // ACCESS cycles with PREADY low of the last transfer
integer apb_n_xfer = 0;

real apb_last_pos_t = -1.0;
always @(posedge clk_apb) apb_last_pos_t = $realtime;
task automatic apb_acquire;
  begin
    while (apb_busy) @(posedge clk_apb);
    apb_busy = 1'b1;
  end
endtask

// raw transfer: returns read data and PSLVERR; updates the model on OKAY.
// setup_inj: bitmask of check groups to corrupt in the SETUP cycle
//   bit0 PADDRCHK[0], bit1 PADDRCHK[1], bit2 PCTRLCHK, bit3 PSELCHK, bit4 PENABLECHK,
//   bit5..8 PWDATACHK[0..3], bit9 PSTRBCHK
task automatic apb_xfer(input w, input [15:0] a, input [31:0] d, input [3:0] s,
                        input [2:0] p, input [9:0] setup_inj,
                        output [31:0] rd, output err);
  integer nw, k;
  begin
    apb_acquire;
    // Drive just after a clock edge.  A caller that wakes from a delay at the exact
    // time of an edge could otherwise race the clock and present SETUP and ACCESS
    // in the same cycle; back-to-back calls (returning right after an edge) keep
    // zero idle cycles.
    if ($realtime != apb_last_pos_t) begin @(posedge clk_apb); #0.2; end
    psel <= 1'b1; penable <= 1'b0; pwrite <= w; paddr <= a;
    pwdata <= w ? d : 32'h0; pstrb <= w ? s : 4'h0; pprot <= p;
    if (setup_inj != 0) begin
      inj_addrchk  <= setup_inj[1:0];
      inj_ctrlchk  <= setup_inj[2];
      inj_selchk   <= setup_inj[3];
      inj_enchk    <= setup_inj[4];
      inj_wdatachk <= setup_inj[8:5];
      inj_strbchk  <= setup_inj[9];
      xfer_par_err <= 1'b1;
    end
    @(posedge clk_apb);                  // SETUP sampled by the DUT here
    penable <= 1'b1;
    inj_addrchk <= 0; inj_ctrlchk <= 0; inj_selchk <= 0; inj_enchk <= 0;
    inj_wdatachk <= 0; inj_strbchk <= 0;
    nw = 0;
    @(posedge clk_apb);
    while (pready !== 1'b1 && nw < 32) begin nw = nw + 1; @(posedge clk_apb); end
    rd = prdata; err = pslverr;
    if (nw >= 32) tb_err($sformatf("APB transfer to 0x%04h without PREADY (bounded wait 32)", a));
    apb_last_wait = nw;
    apb_n_xfer = apb_n_xfer + 1;
    psel <= 1'b0; penable <= 1'b0; xfer_par_err <= 1'b0;
    if (err !== 1'b1 && setup_inj == 0) model_access(w, a, d);
    k = rnd(apb_idle_min, apb_idle_max);
    repeat (k) @(posedge clk_apb);
    apb_busy = 1'b0;
  end
endtask

// convenience wrappers
reg [31:0] rdv;
reg        errv;
task automatic wr(input [15:0] a, input [31:0] d);
  reg [31:0] r; reg e;
  begin
    apb_xfer(1'b1, a, d, 4'hF, 3'b000, 10'h0, r, e);
    if (e !== 1'b0) tb_err($sformatf("unexpected PSLVERR on write 0x%04h", a));
  end
endtask
task automatic rd(input [15:0] a, output [31:0] d);
  reg e;
  begin
    apb_xfer(1'b0, a, 32'h0, 4'h0, 3'b000, 10'h0, d, e);
    if (e !== 1'b0) tb_err($sformatf("unexpected PSLVERR on read 0x%04h", a));
  end
endtask
// read and compare under a mask
task automatic rd_ck(input string id, input [15:0] a, input [31:0] m, input [31:0] exp, input string what);
  reg [31:0] v;
  begin
    rd(a, v);
    ck(id, (v & m) === (exp & m), $sformatf("%0s: read 0x%04h = 0x%08h, expected 0x%08h under mask 0x%08h",
                                            what, a, v, exp, m));
  end
endtask
// wait n APB cycles; sample point 0.1 ns after the last edge
task automatic cyc_n(input integer n);
  begin repeat (n) @(posedge clk_apb); end
endtask
task automatic aon_n(input integer n);
  begin repeat (n) @(posedge clk_aon); end
endtask
