// tb_probes.svh - internal probes of the DUT, by the names the specification gives
// (VLSIT-GPIO-SPEC 10.3 "Signals named w_* and reg_* are internal and use the names
// the RTL shall use"; M03 4.1 reg_fifo_cnt in u_cap; M05 4.1 reg_safe_hold in u_pad;
// WF-027 w_csr_psel in m_gpio_top).  Only these three probes are read; they feed
// SVA-004, SVA-005 (hold term) and SVA-006.  The hierarchical paths are the only
// integration facts of this file; define TB_NO_PROBES to compile without them
// (the dependent assertions then lose their antecedent and are reported as such).
// Integration note: u_cap and reg_safe_hold sit in the generate blocks gen_cap and
// gen_safe of the delivered RTL (instance names only were looked up for the paths).
wire       probe_csr_psel;
wire [7:0] probe_fifo_cnt;
wire       probe_safe_hold;
wire       probe_force;              // safe level request of the alarm block (0 without a safety level)
wire [11:0] probe_alarm_sts;         // latched alarms, bit order of gpio_sfty_sts
`ifndef TB_NO_PROBES
  `ifndef TB_PATH_CSR_PSEL
    `define TB_PATH_CSR_PSEL dut.w_csr_psel
  `endif
  `ifndef TB_PATH_FIFO_CNT
    `define TB_PATH_FIFO_CNT dut.u_core.gen_cap.u_cap.reg_fifo_cnt
  `endif
  `ifndef TB_PATH_SAFE_HOLD
    `define TB_PATH_SAFE_HOLD dut.u_pad.gen_safe.reg_safe_hold
  `endif
  generate
    if (P_APB_PAR_EN != 0) begin : g_pr_psel
      assign probe_csr_psel = `TB_PATH_CSR_PSEL;
    end else begin : g_pr_psel0
      assign probe_csr_psel = 1'b0;
    end
    if (P_CAP_EN != 0) begin : g_pr_fifo
      assign probe_fifo_cnt = `TB_PATH_FIFO_CNT;
    end else begin : g_pr_fifo0
      assign probe_fifo_cnt = 8'h0;
    end
    if (P_SAFE_EN != 0) begin : g_pr_hold
      assign probe_safe_hold = `TB_PATH_SAFE_HOLD | probe_force;
    end else begin : g_pr_hold0
      assign probe_safe_hold = 1'b0;
    end
  endgenerate
  assign probe_force     = dut.w_force_p;
  assign probe_alarm_sts = dut.w_alarm_sts;
`else
  assign probe_csr_psel = 1'b0;
  assign probe_fifo_cnt = 8'h0;
  assign probe_safe_hold = 1'b0;
  assign probe_force     = 1'b0;
  assign probe_alarm_sts = 12'h0;
`endif
