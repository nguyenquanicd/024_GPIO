// tb_cov.svh - functional coverage of VLSIT-GPIO-SPEC 15.3, COV-001 to COV-004
// Passive bins (Icarus has no covergroups), sampled from the ports and from the register values
// written by software.  cov_report prints "COV <item> <bin> <count>"; scripts/run_cov.py merges
// the bins of all runs.  A bin counts an observed situation; the check calls judge the result.
//   COV-001  5 trigger types x gpio_det_en x gpio_irq_en: the pad became active, 20 bins
//   COV-002  12 system events: seen set without injection, seen cleared after a write of 1, 24 bins
//   COV-003  4 pad sources x push-pull / open-drain setting: the source drives the pad, 8 bins
//   COV-004  10 check groups in SETUP with an error response, select and enable check outside a
//            transfer (the only two groups checked there, REQ-IF-006), 12 bins
integer cov1 [0:19];
integer cov2 [0:23];
integer cov3 [0:7];
integer cov4 [0:11];
integer cvk;
initial begin
  for (cvk = 0; cvk < 20; cvk = cvk + 1) cov1[cvk] = 0;
  for (cvk = 0; cvk < 24; cvk = cvk + 1) cov2[cvk] = 0;
  for (cvk = 0; cvk < 8;  cvk = cvk + 1) cov3[cvk] = 0;
  for (cvk = 0; cvk < 12; cvk = cvk + 1) cov4[cvk] = 0;
end

// ---- register values from accepted full-word writes ----
reg [31:0] cv_det, cv_irq, cv_pol, cv_both, cv_lvl;
reg [11:0] cv_sinj, cv_inj_seen, cv_seen, cv_clr;
real       cv_cfg_t;
initial cv_cfg_t = 0;
wire cv_acc = rst_n_apb && psel && penable && dut_pready && !dut_pslverr;
always @(posedge clk_apb or negedge rst_n_apb) begin
  if (!rst_n_apb) begin
    cv_det <= 0; cv_irq <= 0; cv_pol <= 0; cv_both <= 0; cv_lvl <= 0;
    cv_sinj <= 0; cv_inj_seen <= 0; cv_seen <= 0; cv_clr <= 0; cv_cfg_t = $realtime;
  end else if (cv_acc && pwrite && pstrb == 4'hF) begin
    case (paddr)
      A_GPIO_DET_EN:   begin cv_det  <= pwdata; cv_cfg_t = $realtime; end
      A_GPIO_IRQ_EN:   begin cv_irq  <= pwdata; cv_cfg_t = $realtime; end
      A_GPIO_INT_POL:  begin cv_pol  <= pwdata; cv_cfg_t = $realtime; end
      A_GPIO_INT_BOTH: begin cv_both <= pwdata; cv_cfg_t = $realtime; end
      A_GPIO_INT_LVL:  begin cv_lvl  <= pwdata; cv_cfg_t = $realtime; end
      A_GPIO_SINJ:     begin cv_sinj <= pwdata[11:0]; cv_inj_seen <= cv_inj_seen | pwdata[11:0]; end
      A_GPIO_SRAW: begin
        cv_clr      <= cv_clr | (pwdata[11:0] & cv_seen);
        cv_seen     <= cv_seen & ~pwdata[11:0];
        cv_inj_seen <= (cv_inj_seen & ~pwdata[11:0]) | cv_sinj;
      end
      default: ;
    endcase
  end else if (cv_acc && !pwrite && paddr == A_GPIO_SRAW) begin
    for (cvk = 0; cvk < 12; cvk = cvk + 1) begin
      if (dut_prdata[cvk] === 1'b1 && !cv_inj_seen[cvk]) cov2[2*cvk] = cov2[2*cvk] + 1;
      if (dut_prdata[cvk] === 1'b0 && cv_clr[cvk])       cov2[2*cvk+1] = cov2[2*cvk+1] + 1;
    end
    cv_seen <= cv_seen | dut_prdata[11:0];
    cv_clr  <= 12'h0;
  end
end

// ---- COV-001: a pad change that lasts through the pin path under unchanged settings ----
genvar gc;
generate for (gc = 0; gc < N; gc = gc + 1) begin : g_cov1
  real t_chg; integer ty; reg lv;
  initial forever begin
    @(pad_in[gc]);
    t_chg = $realtime; lv = pad_in[gc];
    #((SYNC + 4 + msync_extra) * T_AON);
    if (IRQ_M[gc] && tb_ready && pad_in[gc] === lv && cv_cfg_t < t_chg - (SYNC + 4) * T_APB && cv_cfg_t < $realtime - (SYNC + 4) * T_AON) begin
      // 0 rising, 1 falling, 2 both edges, 3 high level, 4 low level
      ty = cv_lvl[gc] ? (cv_pol[gc] ? 4 : 3) : cv_both[gc] ? 2 : (cv_pol[gc] ? 1 : 0);
      if (ty == 2 || lv === ((ty == 0) || (ty == 3)))
        cov1[4*ty + 2*cv_det[gc] + cv_irq[gc]] = cov1[4*ty + 2*cv_det[gc] + cv_irq[gc]] + 1;
    end
  end
end endgenerate

// ---- COV-003: settings stable for 3 cycles, the selected source drives and the pad follows it ----
integer cv3p, cv3s;
always @(posedge clk_apb) if (rst_n_apb === 1'b1 && tb_ready && cyc - chg_cyc >= 3)
  for (cv3p = 0; cv3p < N; cv3p = cv3p + 1) begin
    cv3s = safe_act(cv3p) ? 3 : src_of(cv3p);
    if (dut_pad_oe[cv3p] === 1'b1 && {dut_pad_oe[cv3p], dut_pad_out[cv3p]} === exp_pad(cv3p) &&
        (cv3s == 3 ? sh_safe_oe[cv3p] : cv3s == 1 ? alt0_oe[cv3p] : cv3s == 2 ? alt1_oe[cv3p] : sh_oe[cv3p]))
      cov3[2*cv3s + sh_od[cv3p]] = cov3[2*cv3s + sh_od[cv3p]] + 1;
  end

// ---- COV-004 ----
reg [9:0] cv_inj;
wire [9:0] cv_inj_now = {inj_strbchk, inj_wdatachk, inj_enchk, inj_selchk, inj_ctrlchk, inj_addrchk};
always @(posedge clk_apb) if (rst_n_apb === 1'b1 && P_APB_PAR_EN != 0) begin
  if (psel && !penable) cv_inj <= cv_inj_now;
  if (psel && penable && dut_pready && dut_pslverr)
    for (cvk = 0; cvk < 10; cvk = cvk + 1) if (cv_inj === (10'h1 << cvk)) cov4[cvk] = cov4[cvk] + 1;
  if (!psel && inj_selchk && !inj_enchk) cov4[10] = cov4[10] + 1;
  if (!psel && inj_enchk && !inj_selchk) cov4[11] = cov4[11] + 1;
end

task automatic cov_report;
  integer i;
  begin
    for (i = 0; i < 20; i = i + 1) $display("COV COV-001 type%0d_det%0d_en%0d %0d", i / 4, (i / 2) % 2, i % 2, cov1[i]);
    for (i = 0; i < 24; i = i + 1) $display("COV COV-002 event%0d_%0s %0d", i / 2, (i % 2 == 0) ? "set" : "cleared", cov2[i]);
    for (i = 0; i < 8;  i = i + 1) $display("COV COV-003 source%0d_%0s %0d", i / 2, (i % 2 == 0) ? "pushpull" : "opendrain", cov3[i]);
    for (i = 0; i < 12; i = i + 1) $display("COV COV-004 %0s%0d %0d", (i < 10) ? "setup_group" : "idle_group", (i < 10) ? i : i - 7, cov4[i]);
  end
endtask
