// tb_common.svh - seed, check bookkeeping, branch label, waveform dump, verdict
// Included in tb_gpio_top.  Every testcase check goes through ck(); a check that is
// declared with ck_decl() but never evaluated fails the run (R-095: no vacuous check).

integer seed, seed0, msync_seed, msync_en, msync_extra;
integer tb_error_count = 0;
integer cyc = 0;                    // APB cycle counter (for timing checks)
integer cyc_aon = 0;
always @(posedge clk_apb) cyc <= cyc + 1;
always @(posedge clk_aon) cyc_aon <= cyc_aon + 1;

// ---- random numbers: every value derives from +SEED ----
function automatic integer rnd(input integer lo, input integer hi);
  integer r;
  begin
    r = $random(seed);
    if (r < 0) r = -r;
    rnd = (hi > lo) ? lo + (r % (hi - lo + 1)) : lo;
  end
endfunction
function automatic [31:0] rnd32(input integer dummy);
  begin rnd32 = $random(seed); end
endfunction

// ---- checks ----
localparam integer CKMAX = 64;
string  ck_name [0:CKMAX-1];
integer ck_pass [0:CKMAX-1];
integer ck_fail [0:CKMAX-1];
integer ck_n = 0;
function automatic integer ck_idx(input string nm);
  integer i;
  begin
    ck_idx = -1;
    for (i = 0; i < ck_n; i = i + 1) if (ck_name[i] == nm) ck_idx = i;
  end
endfunction
task automatic ck_decl(input string nm);
  begin
    if (ck_idx(nm) < 0) begin
      ck_name[ck_n] = nm; ck_pass[ck_n] = 0; ck_fail[ck_n] = 0; ck_n = ck_n + 1;
    end
  end
endtask
task automatic ck(input string nm, input cond, input string msg);
  integer i;
  begin
    i = ck_idx(nm);
    if (i < 0) begin ck_decl(nm); i = ck_n - 1; end
    if (cond === 1'b1) ck_pass[i] = ck_pass[i] + 1;
    else begin
      ck_fail[i] = ck_fail[i] + 1;
      $display("CHECK FAIL @%0t cyc=%0d %0s: %0s", $time, cyc, nm, msg);
    end
  end
endtask
task automatic tb_err(input string msg);
  begin
    tb_error_count = tb_error_count + 1;
    $display("TB ERROR @%0t: %0s", $time, msg);
  end
endtask

// ---- start: seed, branch label (R-093), waveform dump (R-097) ----
string vcd_file, vcd_scope;
string tname;
task automatic tb_start;
  begin
    if (!$value$plusargs("SEED=%d", seed)) seed = 1;
    seed0 = seed;
    if (!$value$plusargs("MSYNC_EXTRA=%d", msync_extra)) msync_extra = 2;
`ifdef VLSIT_SYNTHESIS
    $display("SIM-BRANCH: synthesis");
    msync_extra = 0;
`else
    if (!$value$plusargs("AFIFO_MSYNC_SEED=%d", msync_seed)) msync_seed = 1;
    if (!$value$plusargs("AFIFO_MSYNC_EN=%d", msync_en)) msync_en = 1;
    $display("SIM-BRANCH: metastable seed=%0d", msync_seed);
    if (msync_en == 0) msync_extra = 0;
`endif
    $display("SEED=%0d", seed);
    if ($value$plusargs("VCD=%s", vcd_file)) begin
      if (!$value$plusargs("VCD_SCOPE=%s", vcd_scope)) vcd_scope = "all";
      $dumpfile(vcd_file);
      if (vcd_scope == "dut")      $dumpvars(0, dut);
      else if (vcd_scope == "port") begin $dumpvars(1, dut); $dumpvars(0, dep_tgl, dep_id, dep_val); end
      else if (vcd_scope == "top") $dumpvars(1, tb_gpio_top);
      else                         $dumpvars(0, tb_gpio_top);
      $display("VCD: %0s scope=%0s", vcd_file, vcd_scope);
    end
  end
endtask

// ---- verdict ----
reg finished = 1'b0;
task automatic tb_finish;
  integer i, ckf, ckt, ckv, af, an, sf, sn;
  begin
    if (!finished) begin
      finished = 1'b1;
      ckf = 0; ckt = 0; ckv = 0;
      $display("---------------- Testcase checks ----------------");
      $display("%-12s %8s %6s %s", "check", "pass", "fail", "status");
      for (i = 0; i < ck_n; i = i + 1) begin
        ckt = ckt + ck_pass[i] + ck_fail[i];
        ckf = ckf + ck_fail[i];
        if (ck_pass[i] + ck_fail[i] == 0) ckv = ckv + 1;
        $display("%-12s %8d %6d %0s", ck_name[i], ck_pass[i], ck_fail[i],
                 (ck_fail[i] != 0) ? "FAIL" : (ck_pass[i] != 0) ? "ok" : "NOT-EXECUTED");
      end
      cov_report;
      u_apb_chk.report(af, an);
      u_spec_chk.report(sf, sn);
      $display("checks: %0d evaluated, %0d failed, %0d declared but not executed; tb errors: %0d",
               ckt, ckf, ckv, tb_error_count);
      if (ckf + ckv + af + an + sf + sn + tb_error_count == 0 && ck_n >= 5)
        $display("TEST %0s %0s RESULT: PASS (seed %0d)", tname, P_CFG_NAME, seed0);
      else
        $display("TEST %0s %0s RESULT: FAIL (seed %0d)", tname, P_CFG_NAME, seed0);
      // R-025 last line: failing assertions and test checks, and required items never exercised
      $display("assertion failures: %0d, assertions never exercised: %0d",
               af + sf + ckf + tb_error_count, an + sn + ckv);
      if (ckf + ckv + af + an + sf + sn + tb_error_count != 0) $fatal(1);
      $finish;
    end
  end
endtask

// ---- assertion requirement masks (R-025) ----
reg [63:0] apb_req_mask = 64'h0, spec_req_mask = 64'h0;
// APB-xx index = xx - 1; SVA index as in gpio_spec_chk
task automatic apb_require(input integer apb_id);
  begin apb_req_mask[apb_id - 1] = 1'b1; end
endtask
task automatic spec_require(input integer idx);
  begin spec_req_mask[idx] = 1'b1; end
endtask

// ---- start of every testcase: clean state, base requirement set, reset ----
task automatic test_begin(input string nm);
  integer i;
  begin
    $display("==== %0s: start (clean reset) ====", nm);
    for (i = 1; i <= 21; i = i + 1) apb_require(i);   // phases, stability, validity, bounds, reset
    apb_require(25);                                  // legal access -> OKAY
    if (P_APB_PAR_EN != 0) apb_require(28); else apb_require(29);
    spec_require(14); spec_require(16);
    if (N < 32) spec_require(17);
    if (P_APB_PAR_EN != 0) begin spec_require(11); spec_require(12); end
    reset_dut(1'b1, 1'b1);
  end
endtask
