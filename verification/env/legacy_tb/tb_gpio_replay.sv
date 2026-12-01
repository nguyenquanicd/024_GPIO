`timescale 1ns/1ps
// Replay harness for the GPIO verification plan (verification/docs/legacy_planverification_plan.md, section 5).
// Stimulus and expected values come from vector files written by verification/tests/gen_vectors.py from the requirements.
// Expected VALUES never come from the DUT. Internal DUT nets are read only (observation, never driven) for:
//   coverage counters; the timing class of a race (whether a hardware event came before, in or after the cycle of a
//   software write) in RDCLASS; the OSC-domain stage of the event path in MEASEVT; the capture enable in the abort rule.
// Vector format: one operation per line, hexadecimal fields "op a b c" (see gen_vectors.py, class V).
// Revised 2026-11-24 after the testcase audit (review/GPIO_testcase_audit_2026-11-24.md): RDNC, B2B, RACEARM, RDCLASS,
// REQCLASS, MEASEVT, CHKEVT, REQDMA added; ABORTOK ignored (abort rule uses the capture enable); RDRANGE no longer special.
module tb_gpio_replay;
  // ---- clocks and resets (OSC half period in ns comes from +OSCHALF, default 10)
  integer pclk_half = 5;
  real osc_half = 10.0;
  logic pclk = 0, osc = 0, prst_n = 0, orst_n = 0;
  always #(pclk_half) pclk = ~pclk;
  initial begin if ($value$plusargs("OSCHALF=%f", osc_half)) ; end
  always #(osc_half) osc = ~osc;

  // ---- DUT interface
  logic [15:0] paddr = 0; logic psel = 0, penable = 0, pwrite = 0; logic [31:0] pwdata = 0; logic [3:0] pstrb = 0;
  logic [31:0] prdata; logic pready, pslverr;
  logic [7:0] pad_in = 0; logic [7:0] pad_out, pad_oe; logic gint, gwake;
  logic cap_strb = 1'b1, dma_ack = 1'b0, dma_req;
  logic [2:0] pprot = 3'b000;

  m_legacy_gpio_wrap dut (
    .i_gpio_osc_clk(osc), .i_gpio_osc_clk_rst_n(orst_n), .i_gpio_pclk(pclk), .i_gpio_pclk_rst_n(prst_n),
    .i_gpio_apb_paddr(paddr), .i_gpio_apb_penable(penable), .i_gpio_apb_pprot(pprot), .i_gpio_apb_psel(psel),
    .i_gpio_apb_pstrb(pstrb), .i_gpio_apb_pwdata(pwdata), .i_gpio_apb_pwrite(pwrite), .o_gpio_apb_prdata(prdata),
    .o_gpio_apb_pready(pready), .o_gpio_apb_pslverr(pslverr), .i_gpio_pad_in(pad_in), .o_gpio_pad_oe(pad_oe),
    .i_gpio_cap_strb(cap_strb), .i_gpio_dma_ack(dma_ack), .o_gpio_dma_req(dma_req),
    .o_gpio_pad_out(pad_out), .o_gpio_int(gint), .o_gpio_wake_int(gwake));

  // ---- checker bookkeeping
  string test_name = "unnamed";
  integer fd;
  integer op_idx = 0;
  integer fails = 0, checks = 0;
  task automatic chk(input string what, input logic [31:0] got, input logic [31:0] exp);
    checks++;
    if (got !== exp) begin
      fails++;
      $display("TB_RESULT: FAIL %s op %0d %s got %h expected %h", test_name, op_idx, what, got, exp);
    end
  endtask

  // ---- APB master BFM (a flag keeps the DMA BFM and the sequence from using the bus together)
  bit apb_busy = 0;
  integer cov_apb_wr = 0, cov_apb_rd = 0;
  integer cov_strb [0:15];
  task automatic apb(input logic wr, input logic [15:0] a, input logic [31:0] d, input logic [3:0] s, output logic [31:0] rd);
    while (apb_busy) @(posedge pclk);
    apb_busy = 1;
    @(posedge pclk); #1; psel = 1; penable = 0; pwrite = wr; paddr = a; pwdata = d; pstrb = s;
    @(posedge pclk); #1; penable = 1;
    while (1) begin
      @(posedge pclk);
      if (pready || !prst_n) break;     // a reset aborts the transfer
      #1;
    end
    rd = prdata; #1; psel = 0; penable = 0; pwrite = 0;
    apb_busy = 0;
    if (wr) begin cov_apb_wr++; cov_strb[s]++; end else cov_apb_rd++;
  endtask

  // ---- APB back-to-back chain (B2B n): the next n vector lines are W (op 2) or R (op 3) transfers executed with no idle cycle:
  //      the SETUP of a transfer is in the cycle right after the completion (PREADY) of the previous one (APB 3.1, 3.3).
  integer cov_b2b = 0;
  task automatic apb_b2b(input integer nt);
    integer bop [0:63];
    logic [31:0] ba [0:63], bb [0:63], bc [0:63];
    logic [31:0] r;
    integer i, rcl;
    for (i = 0; i < nt; i++) rcl = $fscanf(fd, "%h %h %h %h\n", bop[i], ba[i], bb[i], bc[i]);
    while (apb_busy) @(posedge pclk);
    apb_busy = 1;
    @(posedge pclk); #1;
    for (i = 0; i < nt; i++) begin
      psel = 1; penable = 0; pwrite = (bop[i] == 2); paddr = ba[i][15:0]; pwdata = bb[i]; pstrb = (bop[i] == 2) ? bc[i][3:0] : 4'h0;
      @(posedge pclk); #1; penable = 1;
      while (1) begin @(posedge pclk); if (pready || !prst_n) break; end
      r = prdata;
      if (bop[i] == 3) chk($sformatf("b2b read %h", ba[i][15:0]), r & bc[i], bb[i] & bc[i]);
      if (bop[i] == 2) begin cov_apb_wr++; cov_strb[bc[i][3:0]]++; end else cov_apb_rd++;
      if (i > 0) cov_b2b++;
      #1;
    end
    psel = 0; penable = 0; pwrite = 0;
    apb_busy = 0;
  endtask

  // ---- DMA BFM: on a request read GPIO_CAP_DATA over the APB, wait the latency, run the 4-phase handshake
  integer dma_lat = 2;
  bit dma_on = 0, dma_stall = 0;
  integer got_n = 0;
  logic [7:0] got [0:4095];
  integer cov_lat [0:15];
  initial begin : p_dma
    logic [31:0] r;
    forever begin
      @(posedge pclk);
      if (dma_on && dma_req && !dma_stall) begin
        apb(0, 16'h044, 0, 4'h0, r);
        got[got_n] = r[7:0]; got_n++;
        repeat (dma_lat) @(posedge pclk);
        #1; dma_ack = 1'b1;
        while (dma_req) @(posedge pclk);
        repeat (dma_lat) @(posedge pclk);
        #1; dma_ack = 1'b0;
        if (dma_lat < 16) cov_lat[dma_lat]++;
      end
    end
  end

  // ---- assertions (always on, R-241); each has a hit counter for the non-vacuity check (R-203)
  bit abort_ok = 0;            // kept for old vectors; ignored since 2026-11-24
  logic en_q = 0;               // capture enable of the previous cycle (abort rule)
  bit dma_used = 0;             // set by DMACFG on=1 or a manual ACK
  integer h_apb_setup = 0, h_apb_wait = 0, h_apb_ready = 0, h_apb_err = 0, h_req_held = 0, h_req_fall = 0, h_req_rise = 0, h_wake = 0;
  integer apb_viol = 0, dma_viol = 0, wake_viol = 0, cap_viol = 0, h_cap_off_pipe = 0;
  logic [1:0] ph = 2'd0;          // 0 idle, 1 setup, 2 access first cycle, 3 access later
  logic req_q = 0, ack_q = 0, prst_q = 0;
  always @(posedge pclk) begin
    prst_q <= prst_n;
    // APB: SETUP, one wait state, PREADY one-cycle pulse, no PSLVERR (APB 3.1, 3.3, 3.4; REQ-GPIO-001, 004)
    if (prst_n) begin
      if (pslverr !== 1'b0) begin apb_viol++; $display("TB_RESULT: FAIL %s assertion a_apb_3_4_01 PSLVERR high at %0t", test_name, $time); end
      h_apb_err++;
      if (psel && !penable) begin ph <= 2'd1; h_apb_setup++; end
      else if (psel && penable) begin
        if (ph == 2'd1) begin
          h_apb_wait++;
          if (pready !== 1'b0) begin apb_viol++; $display("TB_RESULT: FAIL %s assertion a_apb_timing PREADY not low in first ACCESS cycle at %0t", test_name, $time); end
          ph <= 2'd2;
        end else if (ph == 2'd2) begin
          h_apb_ready++;
          if (pready !== 1'b1) begin apb_viol++; $display("TB_RESULT: FAIL %s assertion a_apb_timing PREADY not high in second ACCESS cycle at %0t", test_name, $time); end
          ph <= 2'd0;
        end
      end else begin
        if (pready === 1'b1) begin apb_viol++; $display("TB_RESULT: FAIL %s assertion a_apb_timing PREADY high outside ACCESS at %0t", test_name, $time); end
        ph <= 2'd0;
      end
    end
    // DMA 4-phase (REQ-GPIO-029)
    if (prst_n && prst_q) begin
      req_q <= dma_req; ack_q <= dma_ack; en_q <= dut.w_gpio_cap_ctl_en;
      // a request may fall without the acknowledge only when the capture enable is low now or was low in the previous cycle (abort, REQ-GPIO-028)
      if (req_q && !dma_req && !dma_ack && dut.w_gpio_cap_ctl_en && en_q) begin dma_viol++; h_req_held++; $display("TB_RESULT: FAIL %s assertion a_dma_4phase request fell before the acknowledge at %0t", test_name, $time); end
      if (req_q && !dma_req && dma_ack) h_req_fall++;
      if (req_q && dma_ack && dma_req && ack_q) begin dma_viol++; $display("TB_RESULT: FAIL %s assertion a_dma_4phase request still high two cycles after the acknowledge at %0t", test_name, $time); end
      if (!req_q && dma_req) begin
        h_req_rise++;
        if (ack_q) begin dma_viol++; $display("TB_RESULT: FAIL %s assertion a_dma_4phase request raised while the acknowledge was high at %0t", test_name, $time); end
      end
    end
    // capture disabled (EN = 0): no FIFO push and no overrun, a flushed strobe event is not a drop (REQ-GPIO-028, review of 2026-11-22)
    // white-box reads of three internal nets, observation only
    if (prst_n && prst_q && !dut.w_gpio_cap_ctl_en) begin
      if (dut.reg_gpio_cap_wr_pipe[dut.w_gpio_cap_ctl_dly]) h_cap_off_pipe++;
      if (dut.w_gpio_cap_push || dut.w_gpio_cap_ovr_we) begin cap_viol++; $display("TB_RESULT: FAIL %s assertion a_cap_disabled_quiet push or overrun while EN = 0 at %0t", test_name, $time); end
    end
    // wake output equals the interrupt output (REQ-GPIO-017)
    h_wake++;
    if (gwake !== gint) begin wake_viol++; $display("TB_RESULT: FAIL %s assertion a_wake_alias at %0t", test_name, $time); end
  end

  // ---- coverage counters (white-box reads of the FIFO pointers, used for coverage only)
  bit dbg = 0;
  initial if ($test$plusargs("DBG")) dbg = 1;
  integer cov_occ [0:4];
  integer cov_ovr = 0, cov_abort_entries = 0, cov_strb_disabled = 0, cov_cnt_race = 0, cov_raw_race = 0;
  logic [2:0] occ;
  // ---- race classes (RACEARM / RDCLASS): cycle of the first hardware event and of the first software clear since the arm
  //      kind 0: count event of pin 0 / write of GPIO_EDGE_COUNT_0; kind 1: hardware set of RAW_INT[0] / W1C of RAW_INT bit 0;
  //      kind 2: overrun drop (OVR set) / W1C of GPIO_CAP_STS.OVR
  //      kind 3: hardware set of RAW_INT[0] by the edge event (time reference, HDS v2.7 "Update cycle") / write of GPIO_EDGE_COUNT_0
  longint cyc = 0;
  longint ev_cyc [0:3];
  longint cl_cyc [0:3];
  bit ev_seen [0:3];
  bit cl_seen [0:3];
  integer cls_cnt [0:3][0:2];   // [kind][0 before, 1 same, 2 after]
  logic [3:0] race_ev, race_cl;
  always @(posedge pclk) begin
    cyc++;
    race_ev[0] = dut.w_gpio_count_event[0];
    race_cl[0] = dut.u_gpio_csr.w_we_gpio_edge_count_0;
    race_ev[1] = dut.w_gpio_raw_int_we[0] & dut.w_gpio_raw_int_wdata[0];
    race_cl[1] = dut.u_gpio_csr.w_we_gpio_raw_int & dut.u_gpio_csr.reg_wdata[0] & dut.u_gpio_csr.reg_wmask[0];
    race_ev[2] = dut.w_gpio_cap_ovr_we;
    race_cl[2] = dut.u_gpio_csr.w_we_gpio_cap_sts & dut.u_gpio_csr.reg_wdata[1] & dut.u_gpio_csr.reg_wmask[1];
    race_ev[3] = dut.w_gpio_raw_int_we[0] & dut.w_gpio_raw_int_wdata[0];
    race_cl[3] = dut.u_gpio_csr.w_we_gpio_edge_count_0;
    for (int kk = 0; kk < 4; kk++) begin
      if (race_ev[kk] && !ev_seen[kk]) begin ev_seen[kk] = 1; ev_cyc[kk] = cyc; end
      if (race_cl[kk] && !cl_seen[kk]) begin cl_seen[kk] = 1; cl_cyc[kk] = cyc; end
    end
    occ = dut.reg_gpio_cap_wptr - dut.reg_gpio_cap_rptr;
    if (occ <= 4) cov_occ[occ]++;
    if (dut.w_gpio_cap_ovr_we) cov_ovr++;
    if (dbg && (dut.w_gpio_count_event[0] || dut.u_gpio_csr.w_we_gpio_edge_count_0)) $display("DBG t=%0t ce=%b we=%b", $time, dut.w_gpio_count_event[0], dut.u_gpio_csr.w_we_gpio_edge_count_0);
    if (dut.w_gpio_count_event[0] && dut.u_gpio_csr.w_we_gpio_edge_count_0) cov_cnt_race++;   // clear and count event in the same cycle (pin 0)
    if (dut.w_gpio_raw_int_we[0] && dut.u_gpio_csr.w_we_gpio_raw_int) cov_raw_race++;
    if (!dut.w_gpio_cap_ctl_en && occ != 0) cov_abort_entries++;
  end

  // ---- vector executor
  integer rc, op, fa, fb, fc;
  string vecfile;
  logic [31:0] rdv, expv;
  integer meas_lat = 0, meas_a = 0, meas_b = 0;
  integer k, n;
  initial begin
    for (k = 0; k < 16; k++) begin cov_strb[k] = 0; cov_lat[k] = 0; end
    for (k = 0; k < 5; k++) cov_occ[k] = 0;
    for (k = 0; k < 4; k++) begin ev_seen[k] = 0; cl_seen[k] = 0; for (n = 0; n < 3; n++) cls_cnt[k][n] = 0; end
    if (!$value$plusargs("VEC=%s", vecfile)) begin $display("TB_RESULT: FAIL unnamed no +VEC"); $finish; end
    if (!$value$plusargs("NAME=%s", test_name)) test_name = "unnamed";
    fd = $fopen(vecfile, "r");
    if (fd == 0) begin $display("TB_RESULT: FAIL %s cannot open %s", test_name, vecfile); $finish; end
    op_idx = 0;
    while (!$feof(fd)) begin
      rc = $fscanf(fd, "%h %h %h %h\n", op, fa, fb, fc);
      if (rc != 4) begin
        if (!$feof(fd)) $display("TB_RESULT: FAIL %s bad vector line near op %0d", test_name, op_idx);
        break;
      end
      case (op)
        0: break;                                                       // END
        1: repeat (fa) @(posedge pclk);                                  // WAIT cycles
        2: apb(1, fa[15:0], fb, fc[3:0], rdv);                           // W addr data strb
        3: begin apb(0, fa[15:0], 0, 4'h0, rdv); chk($sformatf("read %h", fa[15:0]), rdv & fc, fb & fc); end   // R addr exp mask
        4: begin @(posedge pclk); #1 pad_in = fa[7:0]; end               // PAD
        5: begin @(posedge pclk); #1 cap_strb = fa[0]; end               // STB
        6: begin dma_lat = fa; dma_stall = fb[0]; dma_on = fc[0]; if (fc[0]) dma_used = 1; end    // DMACFG lat stall on
        7: dma_stall = fa[0];                                            // DMASTALL
        8: begin @(posedge pclk); #1 dma_ack = fa[0]; dma_used = 1; end  // ACK (manual)
        9: begin @(posedge pclk); #1; chk("req level", dma_req, fa[0]); end   // CHKREQ
        10: begin @(posedge pclk); #1; chk("pad_out", pad_out, fa[7:0]); chk("pad_oe", pad_oe, fb[7:0]); end   // CHKPAD
        11: got_n = 0;                                                   // DMACLR
        12: begin                                                        // DMACHK n, then n EXPD lines
          chk("dma count", got_n, fa);
          for (n = 0; n < fa; n++) begin
            rc = $fscanf(fd, "%h %h %h %h\n", op, fb, fc, expv);
            if (n < got_n) chk($sformatf("dma byte %0d", n), got[n], fb[7:0]);
          end
        end
        14: begin                                                        // RST kind cycles
          if (fa == 0 || fa == 2) prst_n = 0;
          if (fa == 0 || fa == 1) orst_n = 0;
          repeat (fb) @(posedge pclk);
          prst_n = 1; orst_n = 1;
        end
        19: begin                                                        // PULSE pin width(0.1ns) offset(0.1ns): invert a pad bit for a time
          @(posedge pclk); #(fc * 0.1); pad_in[fa] = ~pad_in[fa]; #(fb * 0.1); pad_in[fa] = ~pad_in[fa];
        end
        20: begin                                                        // MEAS pin level max: drive the pad bit, count PCLK cycles until o_gpio_int is high
          @(posedge pclk); #1; pad_in[fa] = fb[0]; meas_lat = 0;
          while (gint !== 1'b1 && meas_lat < fc) begin @(posedge pclk); #1; meas_lat++; end
          if (gint !== 1'b1) meas_lat = -1;
        end
        21: begin $display("LAT test=%s op=%0d cycles=%0d window=%0d..%0d", test_name, op_idx, meas_lat, fa, fb); chk("latency lower bound", (meas_lat >= fa), 1'b1); chk("latency upper bound", (meas_lat >= 0 && meas_lat <= fb), 1'b1); end   // CHKLAT min max
        22: begin @(posedge pclk); #1; chk("o_gpio_int", gint, fa[0]); end   // CHKINT v
        23: begin                                                        // MEASIN pin level max: GPIO_IN readback latency (white-box read of the readback net)
          @(posedge pclk); #1; pad_in[fa] = fb[0]; meas_lat = 0;
          while (dut.w_gpio_in[fa] !== fb[0] && meas_lat < fc) begin @(posedge pclk); #1; meas_lat++; end
          if (dut.w_gpio_in[fa] !== fb[0]) meas_lat = -1;
        end
        24: begin                                                        // RSTPAD kind cycles padval: reset, change the pad in the middle, release
          if (fa == 0 || fa == 2) prst_n = 0;
          if (fa == 0 || fa == 1) orst_n = 0;
          repeat (fb / 2) @(posedge pclk);
          #1 pad_in = fc[7:0];
          repeat (fb - fb / 2) @(posedge pclk);
          prst_n = 1; orst_n = 1;
        end
        25: begin @(posedge pclk); #1; pad_in[fa] = fb[0]; end            // PADBIT pin level
        26: begin apb(0, fa[15:0], 0, 4'h0, rdv); $display("RD test=%s op=%0d addr=%h value=%0d", test_name, op_idx, fa[15:0], rdv); chk($sformatf("read %h >= min", fa[15:0]), (rdv >= fb), 1'b1); chk($sformatf("read %h <= max", fa[15:0]), (rdv <= fc), 1'b1); end   // RDRANGE addr min max (only where the specification itself gives a range)
        27: apb(0, fa[15:0], 0, 4'h0, rdv);                               // RDNC addr: background read, deliberately NOT a check and not counted
        28: apb_b2b(fa);                                                  // B2B n: the next n lines run back to back
        29: begin ev_seen[fa] = 0; cl_seen[fa] = 0; end                    // RACEARM kind
        30: begin                                                        // RDCLASS addr|kind<<16, {exp_same,exp_before}, exp_after
          apb(0, fa[15:0], 0, 4'h0, rdv);
          k = fa[17:16];
          if (!ev_seen[k] || !cl_seen[k]) chk($sformatf("race kind %0d formed (hardware event and software clear both seen)", k), 0, 1);
          else begin
            n = (ev_cyc[k] < cl_cyc[k]) ? 0 : (ev_cyc[k] == cl_cyc[k]) ? 1 : 2;
            cls_cnt[k][n]++;
            expv = (n == 0) ? {16'h0, fb[15:0]} : (n == 1) ? {16'h0, fb[31:16]} : fc;
            $display("RACE test=%s op=%0d kind=%0d class=%s value=%h expected=%h", test_name, op_idx, k, (n == 0) ? "before" : (n == 1) ? "same" : "after", rdv, expv);
            chk($sformatf("race kind %0d class %0d read %h", k, n, fa[15:0]), rdv, expv);
          end
        end
        31: begin                                                        // MEASEVT pin(0) level max: OSC edges to the OSC-domain event flop, then PCLK edges to o_gpio_int
          @(posedge pclk); #1; pad_in[0] = fb[0]; meas_a = 0; meas_b = 0;
          while (dut.u_gpio_misc_0.reg_event_in !== fb[0] && meas_a < fc) begin @(posedge osc); #0.001; meas_a++; end
          while (gint !== 1'b1 && meas_b < fc) begin @(posedge pclk); #1; meas_b++; end
          if (gint !== 1'b1) meas_b = -1;
        end
        32: begin                                                        // CHKEVT osc_exp pclk_lo pclk_hi
          $display("EVT test=%s op=%0d osc=%0d (exp %0d) pclk=%0d (exp %0d..%0d)", test_name, op_idx, meas_a, fa, meas_b, fb, fc);
          chk("event latency OSC stages", meas_a, fa); chk("event latency PCLK stages >= min", (meas_b >= fb), 1'b1); chk("event latency PCLK stages <= max", (meas_b >= 0 && meas_b <= fc), 1'b1);
        end
        33: begin                                                        // REQCLASS kind: every timing class was exercised
          chk($sformatf("race kind %0d: class before hit", fa), (cls_cnt[fa][0] > 0), 1'b1);
          chk($sformatf("race kind %0d: class same hit", fa), (cls_cnt[fa][1] > 0), 1'b1);
          chk($sformatf("race kind %0d: class after hit", fa), (cls_cnt[fa][2] > 0), 1'b1);
        end
        34: chk("DMA handshake assertions non-vacuous (request rose, and fell after an acknowledge)", (h_req_rise > 0 && h_req_fall > 0), 1'b1);   // REQDMA
        15: abort_ok = fa[0];                                            // ABORTOK (ignored since 2026-11-24, see the abort rule)
        16: pprot = fa[2:0];                                             // PPROT
        17: begin @(posedge pclk); #1; chk("prdata hold", prdata & fc, fb & fc); end   // CHKPRDATA exp mask
        18: begin                                                        // PIXFALL data lag: G falls, the data change lag cycles later
          @(posedge pclk); #1 cap_strb = 1'b0;
          repeat (fb) begin @(posedge pclk); #1; end
          pad_in = fa[7:0];
        end
        default: $display("TB_RESULT: FAIL %s unknown op %0d", test_name, op);
      endcase
      op_idx++;
    end
    repeat (4) @(posedge pclk);
    // non-vacuity of the assertions
    chk("assertion hits a_apb_timing", (h_apb_wait > 0 && h_apb_ready > 0 && h_apb_setup > 0), 1'b1);
    chk("assertion hits a_apb_3_4_01", (h_apb_err > 0), 1'b1);
    chk("assertion violations", apb_viol + dma_viol + wake_viol + cap_viol, 0);
    if (test_name == "t_cap_disable_pipe") chk("assertion hits a_cap_disabled_quiet (event in the pipeline while EN = 0)", (h_cap_off_pipe > 0), 1'b1);
    $display("COV test=%s apb_wr=%0d apb_rd=%0d occ0=%0d occ1=%0d occ2=%0d occ3=%0d occ4=%0d ovr=%0d abort_with_entries=%0d cnt_race=%0d raw_race=%0d req_rise=%0d req_fall=%0d wake=%0d cap_off_pipe=%0d b2b=%0d",
             test_name, cov_apb_wr, cov_apb_rd, cov_occ[0], cov_occ[1], cov_occ[2], cov_occ[3], cov_occ[4], cov_ovr, cov_abort_entries, cov_cnt_race, cov_raw_race, h_req_rise, h_req_fall, h_wake, h_cap_off_pipe, cov_b2b);
    $display("COVSTRB test=%s %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d %0d", test_name, cov_strb[0], cov_strb[1], cov_strb[2], cov_strb[3], cov_strb[4], cov_strb[5], cov_strb[6], cov_strb[7], cov_strb[8], cov_strb[9], cov_strb[10], cov_strb[11], cov_strb[12], cov_strb[13], cov_strb[14], cov_strb[15]);
    $display("COVLAT test=%s %0d %0d %0d %0d %0d %0d %0d %0d %0d", test_name, cov_lat[0], cov_lat[1], cov_lat[2], cov_lat[3], cov_lat[4], cov_lat[5], cov_lat[6], cov_lat[7], cov_lat[8]);
    if (fails == 0) $display("TB_RESULT: PASS %s (%0d checks)", test_name, checks);
    else $display("TB_RESULT: FAIL %s (%0d of %0d checks failed)", test_name, fails, checks);
    $finish;
  end

  // watchdog (R-127): a finite time per test
  initial begin
    #200000000;
    $display("TB_RESULT: FAIL %s timeout", test_name);
    $finish;
  end
endmodule
