// ============================================================================
// tb_gpio_top.sv - specification-based testbench top of m_gpio_top (GPIO 2.0)
// ----------------------------------------------------------------------------
// Project : VLSIT_OPEN_IP_CORE / 024_GPIO release 2.0, verification_v2
// Source  : VLSIT-GPIO-SPEC 2.0-draft1 (spec/VLSIT_GPIO_HDS) only (R-023).
// Content : clocks (CLK-APB, CLK-AON, ratio by plusarg), resets, APB4/APB5
//           requester BFM (wait states, errors, back-to-back, check-bit
//           injection), pad model (push-pull, open-drain pull-up, external
//           drivers, glitches, bounce, stuck-at), DMA responders (4-phase,
//           programmable delay), capture strobe/data driver, safe request
//           driver, alternate-function drivers, reference model of the
//           software-visible pad configuration (shadow registers with the
//           lock rules of REQ-FUNC-020), check bookkeeping, fault injection
//           (R-096) and the test dispatcher (+TEST=<name>).
// Plusargs: +TEST=<name> +SEED=<n> +VCD=<file> +VCD_SCOPE=all|dut|port|top
//           +APB_PERIOD_PS=<ps> +AON_PERIOD_PS=<ps> +AON_PHASE_PS=<ps>
//           +MSYNC_EXTRA=<cycles> +FAULT=<id> +AFIFO_MSYNC_SEED/EN/WIN_PCT
//           (metastability model of m_vlsit_afifo_cell_sync)
// ============================================================================
`timescale 1ns/1ps
module tb_gpio_top;
  // ---------------- DUT parameters (VLSIT-GPIO-SPEC section 8) ----------------
  parameter [31:0] P_PIN_NUM       = 8;
  parameter [31:0] P_CNT_EN        = 1;
  parameter [31:0] P_DBNC_EN       = 1;
  parameter [31:0] P_WAKE_EN       = 1;
  parameter [31:0] P_EVT_EN        = 1;
  parameter [31:0] P_PM_NUM        = 2;
  parameter [31:0] P_CAP_EN        = 1;
  parameter [31:0] P_CAP_W         = 8;
  parameter [31:0] P_CAP_DEPTH     = 4;
  parameter [31:0] P_CAP_LSB       = 0;
  parameter [31:0] P_DOUT_EN       = 1;
  parameter [31:0] P_PDMA_NUM      = 2;
  parameter [31:0] P_LOCK_EN_SET   = 1;
  parameter [31:0] P_ALT_NUM       = 2;
  parameter [31:0] P_OE_BOOT       = 32'h0;
  parameter [31:0] P_OUT_BOOT      = 32'h0;
  parameter [31:0] P_OD_BOOT       = 32'h0;
  parameter [31:0] P_ALT_BOOT_LO   = 32'h0;
  parameter [31:0] P_ALT_BOOT_HI   = 32'h0;
  parameter [31:0] P_IRQ_PINS      = 32'hFFFF_FFFF;
  parameter [31:0] P_DBNC_PINS     = 32'hFFFF_FFFF;
  parameter [31:0] P_CNT_PINS      = 32'hFFFF_FFFF;
  parameter [31:0] P_SAFE_EN_SET   = 1;
  parameter [31:0] P_OCHK_EN_SET   = 1;
  parameter [31:0] P_APB_PAR_EN_SET= 1;
  parameter [31:0] P_CFG_CHK_EN_SET= 1;
  parameter [31:0] P_SYNC_STAGES   = 2;
  parameter [31:0] P_ASIL_TARGET   = 0;
  parameter        P_CFG_NAME      = "CFG-FULL";
  // A safety level builds these five options whatever their parameter says
  localparam [31:0] P_LOCK_EN       = (P_ASIL_TARGET != 0) ? 32'd1 : P_LOCK_EN_SET;
  localparam [31:0] P_SAFE_EN       = (P_ASIL_TARGET != 0) ? 32'd1 : P_SAFE_EN_SET;
  localparam [31:0] P_OCHK_EN       = (P_ASIL_TARGET != 0) ? 32'd1 : P_OCHK_EN_SET;
  localparam [31:0] P_APB_PAR_EN    = (P_ASIL_TARGET != 0) ? 32'd1 : P_APB_PAR_EN_SET;
  localparam [31:0] P_CFG_CHK_EN    = (P_ASIL_TARGET != 0) ? 32'd1 : P_CFG_CHK_EN_SET;

  localparam integer N    = P_PIN_NUM;
  localparam integer SYNC = P_SYNC_STAGES;
  localparam [31:0] PINMASK = (N >= 32) ? 32'hFFFF_FFFF : ((32'h1 << N) - 1);
  localparam [31:0] IRQ_M  = P_IRQ_PINS  & PINMASK;
  localparam [31:0] DBNC_M = P_DBNC_PINS & PINMASK;
  localparam [31:0] CNT_M  = P_CNT_PINS  & PINMASK;

  `include "gpio_regmap.svh"

  // ---------------- clocks ----------------
  real    apb_half, aon_half, aon_phase;
  integer apb_period_ps, aon_period_ps, aon_phase_ps;
  reg     clk_apb = 1'b0, clk_aon = 1'b0;
  reg     apb_run = 1'b1, aon_run = 1'b1;
  initial begin
    if (!$value$plusargs("APB_PERIOD_PS=%d", apb_period_ps)) apb_period_ps = 2000;   // 500 MHz
    if (!$value$plusargs("AON_PERIOD_PS=%d", aon_period_ps)) aon_period_ps = 10000;  // 100 MHz
    if (!$value$plusargs("AON_PHASE_PS=%d",  aon_phase_ps))  aon_phase_ps  = 1300;
    apb_half  = apb_period_ps / 2000.0;
    aon_half  = aon_period_ps / 2000.0;
    aon_phase = aon_phase_ps / 1000.0;
  end
  initial begin #0.01; forever begin #(apb_half); clk_apb = apb_run ? ~clk_apb : 1'b0; end end
  initial begin #0.01; #(aon_phase); forever begin #(aon_half); clk_aon = aon_run ? ~clk_aon : 1'b0; end end
  real T_APB, T_AON;
  initial begin #0.001; T_APB = 2.0 * apb_half; T_AON = 2.0 * aon_half; end

  // ---------------- resets and static inputs ----------------
  reg rst_n_apb, rst_n_aon;   // X at time 0, driven low by reset_dut (gives the async negedge)
  reg scan_mode = 1'b0, protect_en = 1'b0, slverr_en = 1'b1;

  // ---------------- APB requester signals ----------------
  reg        psel = 0, penable = 0, pwrite = 0;
  reg [15:0] paddr = 0;
  reg [31:0] pwdata = 0;
  reg [3:0]  pstrb = 0;
  reg [2:0]  pprot = 0;
  reg [1:0]  inj_addrchk = 0;
  reg        inj_ctrlchk = 0, inj_selchk = 0, inj_enchk = 0, inj_strbchk = 0;
  reg [3:0]  inj_wdatachk = 0;
  wire [1:0] paddrchk   = {~^paddr[15:8], ~^paddr[7:0]} ^ inj_addrchk;
  wire       pctrlchk   = (~^{pprot, pwrite}) ^ inj_ctrlchk;
  wire       pselchk    = (~psel) ^ inj_selchk;
  wire       penablechk = (~penable) ^ inj_enchk;
  wire [3:0] pwdatachk  = {~^pwdata[31:24], ~^pwdata[23:16], ~^pwdata[15:8], ~^pwdata[7:0]} ^ inj_wdatachk;
  wire       pstrbchk   = (~^pstrb) ^ inj_strbchk;
  wire       inj_any    = (|inj_addrchk) | inj_ctrlchk | inj_selchk | inj_enchk | inj_strbchk | (|inj_wdatachk);
  reg        xfer_par_err = 1'b0;   // running transfer carries a setup-phase error (model)

  // ---------------- DUT outputs (raw) and fault overrides ----------------
  wire        dut_pready, dut_pslverr, dut_preadychk, dut_pslverrchk;
  wire [31:0] dut_prdata;
  wire [3:0]  dut_prdatachk;
  wire [N-1:0] dut_pad_out, dut_pad_oe, dut_int_pin, dut_evt_pin, dut_alt0_in, dut_alt1_in;
  wire        dut_int_gpio, dut_int_sys, dut_int_wake, dut_cap_req, dut_out_req;
  wire [1:0]  dut_pin_req;
  wire        dut_alarm_p, dut_alarm_n;
  reg         exp_par_inj = 1'b0;   // the DUT inverts its own request check in this transfer
  reg         sf_no_safe = 1'b0;    // a planted fault removes the safe settings of level 1
  // fault overrides: (value & mask) replaces the DUT output for the observers (R-096)
  reg [31:0] f_po_m = 0, f_po_v = 0, f_poe_m = 0, f_poe_v = 0, f_ip_m = 0, f_ip_v = 0;
  reg        f_sys_m = 0, f_sys_v = 0, f_wake_m = 0, f_wake_v = 0, f_gpio_m = 0, f_gpio_v = 0;
  reg        f_alm_m = 0, f_alm_v = 0;
  reg        f_slv_m = 0, f_slv_v = 0, f_rdychk_inv = 0, f_outreq_m = 0, f_outreq_v = 0;
  wire [N-1:0] pad_out  = (dut_pad_out & ~f_po_m[N-1:0])  | (f_po_v[N-1:0]  & f_po_m[N-1:0]);
  wire [N-1:0] pad_oe   = (dut_pad_oe  & ~f_poe_m[N-1:0]) | (f_poe_v[N-1:0] & f_poe_m[N-1:0]);
  wire [N-1:0] int_pin  = (dut_int_pin & ~f_ip_m[N-1:0])  | (f_ip_v[N-1:0]  & f_ip_m[N-1:0]);
  wire [N-1:0] evt_pin  = dut_evt_pin;
  wire [N-1:0] alt0_in  = dut_alt0_in;
  wire [N-1:0] alt1_in  = dut_alt1_in;
  wire        int_gpio  = f_gpio_m ? f_gpio_v : dut_int_gpio;
  wire        int_sys   = f_sys_m  ? f_sys_v  : dut_int_sys;
  wire        int_wake  = f_wake_m ? f_wake_v : dut_int_wake;
  wire        alarm_p   = f_alm_m ? f_alm_v  : dut_alarm_p;
  wire        alarm_n   = f_alm_m ? ~f_alm_v : dut_alarm_n;
  wire        pready    = dut_pready;
  wire        pslverr   = f_slv_m ? f_slv_v : dut_pslverr;
  wire [31:0] prdata    = dut_prdata;
  wire        preadychk = dut_preadychk ^ f_rdychk_inv;
  wire [3:0]  prdatachk = dut_prdatachk;
  wire        pslverrchk= dut_pslverrchk;
  wire        cap_req   = dut_cap_req;
  wire        out_req   = f_outreq_m ? f_outreq_v : dut_out_req;
  wire [1:0]  pin_req   = dut_pin_req;
  wire [31:0] pad_out32 = pad_out, pad_oe32 = pad_oe, int_pin32 = int_pin, evt_pin32 = evt_pin;
  wire [31:0] alt0_in32 = alt0_in, alt1_in32 = alt1_in;

  // ---------------- pad model (IF-002) ----------------
  reg [31:0] ext_en = 0, ext_val = 0, pull_up = 0, stuck_en = 0, stuck_val = 0, f_pad_inv = 0;
  wire [N-1:0] pad_in;
  genvar g;
  generate for (g = 0; g < N; g = g + 1) begin : g_pad
    assign #0.05 pad_in[g] = (stuck_en[g] ? stuck_val[g] :
                              (pad_oe[g] === 1'b1) ? pad_out[g] :
                              ext_en[g] ? ext_val[g] : pull_up[g]) ^ f_pad_inv[g];
  end endgenerate
  wire [31:0] pad_in32 = pad_in;

  // ---------------- other DUT inputs ----------------
  reg        cap_strb = 0, dout_trig = 0, safe_req = 0;
  reg        ack_cap = 0, ack_out = 0;
  reg [1:0]  ack_pin = 0;
  reg [31:0] alt0_out = 0, alt0_oe = 0, alt1_out = 0, alt1_oe = 0;

  // ---------------- DUT ----------------
`ifdef TB_NETLIST
  m_gpio_top dut (            // gate-level netlist of one configuration: no parameters
`else
  m_gpio_top #(
    .PARA_PIN_NUM(P_PIN_NUM), .PARA_CNT_EN(P_CNT_EN), .PARA_DBNC_EN(P_DBNC_EN),
    .PARA_WAKE_EN(P_WAKE_EN), .PARA_EVT_EN(P_EVT_EN), .PARA_PM_NUM(P_PM_NUM),
    .PARA_CAP_EN(P_CAP_EN), .PARA_CAP_W(P_CAP_W), .PARA_CAP_DEPTH(P_CAP_DEPTH),
    .PARA_CAP_LSB(P_CAP_LSB), .PARA_DOUT_EN(P_DOUT_EN), .PARA_PDMA_NUM(P_PDMA_NUM),
    .PARA_LOCK_EN(P_LOCK_EN_SET), .PARA_ALT_NUM(P_ALT_NUM), .PARA_OE_BOOT(P_OE_BOOT),
    .PARA_OUT_BOOT(P_OUT_BOOT), .PARA_OD_BOOT(P_OD_BOOT), .PARA_ALT_BOOT_LO(P_ALT_BOOT_LO),
    .PARA_ALT_BOOT_HI(P_ALT_BOOT_HI), .PARA_IRQ_PINS(P_IRQ_PINS), .PARA_DBNC_PINS(P_DBNC_PINS),
    .PARA_CNT_PINS(P_CNT_PINS), .PARA_SAFE_EN(P_SAFE_EN_SET), .PARA_OCHK_EN(P_OCHK_EN_SET),
    .PARA_APB_PAR_EN(P_APB_PAR_EN_SET), .PARA_CFG_CHK_EN(P_CFG_CHK_EN_SET), .PARA_SYNC_STAGES(P_SYNC_STAGES),
    .PARA_ASIL_TARGET(P_ASIL_TARGET)
  ) dut (
`endif
    .i_clk_apb(clk_apb), .i_rst_n_apb(rst_n_apb), .i_clk_aon(clk_aon), .i_rst_n_aon(rst_n_aon),
    .i_dft_scan_mode(scan_mode), .i_ctrl_protect_en(protect_en), .i_ctrl_slverr_en(slverr_en),
    .i_apb_psel(psel), .i_apb_penable(penable), .i_apb_pwrite(pwrite), .i_apb_paddr(paddr),
    .i_apb_pwdata(pwdata), .i_apb_pstrb(pstrb), .i_apb_pprot(pprot),
    .o_apb_pready(dut_pready), .o_apb_prdata(dut_prdata), .o_apb_pslverr(dut_pslverr),
    .i_pad_in(pad_in), .o_pad_out(dut_pad_out), .o_pad_oe(dut_pad_oe),
    .o_int_gpio(dut_int_gpio), .o_int_pin(dut_int_pin), .o_int_sys(dut_int_sys),
    .o_int_wake(dut_int_wake), .o_evt_pin(dut_evt_pin),
    .i_cap_strb(cap_strb), .o_dma_cap_req(dut_cap_req), .i_dma_cap_ack(ack_cap),
    .i_dout_trig(dout_trig), .o_dma_out_req(dut_out_req), .i_dma_out_ack(ack_out),
    .o_dma_pin_req(dut_pin_req), .i_dma_pin_ack(ack_pin),
    .i_alt0_out(alt0_out[N-1:0]), .i_alt0_oe(alt0_oe[N-1:0]), .o_alt0_in(dut_alt0_in),
    .i_alt1_out(alt1_out[N-1:0]), .i_alt1_oe(alt1_oe[N-1:0]), .o_alt1_in(dut_alt1_in),
    .i_safe_req(safe_req), .o_safety_alarm_p(dut_alarm_p), .o_safety_alarm_n(dut_alarm_n),
    .i_apb_paddrchk(paddrchk), .i_apb_pctrlchk(pctrlchk), .i_apb_pselchk(pselchk),
    .i_apb_penablechk(penablechk), .i_apb_pwdatachk(pwdatachk), .i_apb_pstrbchk(pstrbchk),
    .o_apb_preadychk(dut_preadychk), .o_apb_prdatachk(dut_prdatachk), .o_apb_pslverrchk(dut_pslverrchk)
  );

  // ---------------- specification-named internal probes ----------------
  `include "tb_probes.svh"

  // ---------------- backdoor flop loads ----------------
  `include "tb_deposit.svh"

  // ---------------- common: seed, checks, reporting ----------------
  `include "tb_common.svh"
  // ---------------- reference model of the software-visible configuration ----------------
  `include "tb_model.svh"
  // ---------------- APB BFM ----------------
  `include "tb_apb_bfm.svh"
  // ---------------- pad, strobe, safe and alternate drivers; DMA responders ----------------
  `include "tb_drivers.svh"
  // ---------------- safety: alarm monitor and real faults ----------------
  `include "tb_sfty.svh"
  // ---------------- fault injection (R-096) ----------------
  `include "tb_faults.svh"

  // ---------------- functional coverage ----------------
  `include "tb_cov.svh"

  // ---------------- checkers ----------------
  gpio_param_chk #(.PIN_NUM(P_PIN_NUM), .CNT_EN(P_CNT_EN), .DBNC_EN(P_DBNC_EN), .WAKE_EN(P_WAKE_EN),
    .EVT_EN(P_EVT_EN), .PM_NUM(P_PM_NUM), .CAP_EN(P_CAP_EN), .CAP_W(P_CAP_W), .CAP_DEPTH(P_CAP_DEPTH),
    .CAP_LSB(P_CAP_LSB), .DOUT_EN(P_DOUT_EN), .PDMA_NUM(P_PDMA_NUM), .LOCK_EN(P_LOCK_EN_SET),
    .ALT_NUM(P_ALT_NUM), .SAFE_EN(P_SAFE_EN_SET), .OCHK_EN(P_OCHK_EN_SET), .APB_PAR_EN(P_APB_PAR_EN_SET),
    .CFG_CHK_EN(P_CFG_CHK_EN_SET), .SYNC_STAGES(P_SYNC_STAGES),
    .ASIL_TARGET(P_ASIL_TARGET)) u_param_chk ();
  gpio_apb_chk #(.PIN_NUM(N), .PAR_EN(P_APB_PAR_EN)) u_apb_chk (
    .clk(clk_apb), .rst_n(rst_n_apb), .protect_en(protect_en), .slverr_en(slverr_en),
    .psel(psel), .penable(penable), .pwrite(pwrite), .paddr(paddr), .pwdata(pwdata),
    .pstrb(pstrb), .pprot(pprot), .pready(pready), .prdata(prdata), .pslverr(pslverr),
    .paddrchk(paddrchk), .pctrlchk(pctrlchk), .pselchk(pselchk), .penablechk(penablechk),
    .pwdatachk(pwdatachk), .pstrbchk(pstrbchk), .preadychk(preadychk), .prdatachk(prdatachk),
    .pslverrchk(pslverrchk), .i_skip_req_par(inj_any), .i_xfer_par_err(xfer_par_err | exp_par_inj),
    .i_rd_inj(sh_par_inj), .i_req_mask(apb_req_mask));

  gpio_spec_chk #(.PIN_NUM(N), .CAP_EN(P_CAP_EN), .CAP_DEPTH(P_CAP_DEPTH), .DOUT_EN(P_DOUT_EN),
                  .PDMA_NUM(P_PDMA_NUM), .PAR_EN(P_APB_PAR_EN), .SAFE_EN(P_SAFE_EN),
                  .EVT_EN(P_EVT_EN), .WAKE_EN(P_WAKE_EN)) u_spec_chk (
    .clk(clk_apb), .rst_n(rst_n_apb),
    .cap_req(cap_req), .cap_ack(ack_cap), .out_req(out_req), .out_ack(ack_out),
    .pin_req(pin_req), .pin_ack(ack_pin),
    .pad_out(pad_out32), .pad_oe(pad_oe32), .int_pin(int_pin32), .int_gpio(int_gpio),
    .evt_pin(evt_pin32), .int_wake(int_wake), .safe_req(safe_req),
    .psel(psel), .penable(penable), .pwrite(pwrite), .pready(pready), .pslverr(pslverr),
    .prdata(prdata), .preadychk(preadychk), .prdatachk(prdatachk), .pslverrchk(pslverrchk),
    .m_od_gpio(m_od_gpio), .m_lock_pp(m_lock_pp), .m_lock_oe(m_lock_oe_v), .m_safe_on(m_safe_wr ? 32'h0 : m_safe_on),
    .m_safe_oe(m_safe_oe_v), .m_safe_val(m_safe_val_v), .m_rd_inj(sh_par_inj),
    .m_xfer_par_err(xfer_par_err | exp_par_inj), .m_safe_ignore(sf_no_safe),
    .p_csr_psel(probe_csr_psel), .p_fifo_cnt(probe_fifo_cnt), .p_safe_hold(probe_safe_hold),
    .i_req_mask(spec_req_mask));

  // ---------------- testcases ----------------
  `include "t_reg_apb_access.svh"
  `include "t_out_drive_atomic.svh"
  `include "t_irq_trigger_types.svh"
  `include "t_sys_irq_counters.svh"
  `include "t_glitch_debounce_wake.svh"
  `include "t_pattern_match.svh"
  `include "t_capture_dma.svh"
  `include "t_dout_pin_dma.svh"
  `include "t_lock_cfgchk.svh"
  `include "t_alt_safe.svh"
  `include "t_ochk_loopback.svh"
  `include "t_apb_parity.svh"
  `include "t_boot_caps.svh"
  `include "t_reset_events.svh"
  `include "t_pin_sweep_in.svh"
  `include "t_pin_sweep_out.svh"
  `include "t_cnt_carry.svh"
  `include "t_upset_recovery.svh"
  `include "t_dbnc_presc.svh"
  `include "t_opt_cross.svh"
  `include "t_set_clear_race.svh"
  `include "t_cnt_long.svh"
  `include "t_upset_sweep.svh"
  `include "t_clk_ratio.svh"
  `include "t_sfty_ctrl.svh"
  `include "t_sfty_fault.svh"
  `include "t_sfty_quiet.svh"
  `include "t_sfty_load.svh"
  `include "t_sfty_race.svh"
  `include "t_sfty_safe_ctl.svh"

  // ---------------- dispatcher ----------------

  initial begin
    #0.005;
    tb_start();
    if (!$value$plusargs("TEST=%s", tname)) tname = "t_reg_apb_access";
    $display("TEST: %0s  CONFIG: %0s  PIN_NUM=%0d SYNC_STAGES=%0d  APB=%0dps AON=%0dps",
             tname, P_CFG_NAME, N, SYNC, apb_period_ps, aon_period_ps);
    case (tname)
      "t_reg_apb_access"      : t_reg_apb_access();
      "t_out_drive_atomic"    : t_out_drive_atomic();
      "t_irq_trigger_types"   : t_irq_trigger_types();
      "t_sys_irq_counters"    : t_sys_irq_counters();
      "t_glitch_debounce_wake": t_glitch_debounce_wake();
      "t_pattern_match"       : t_pattern_match();
      "t_capture_dma"         : t_capture_dma();
      "t_dout_pin_dma"        : t_dout_pin_dma();
      "t_lock_cfgchk"         : t_lock_cfgchk();
      "t_alt_safe"            : t_alt_safe();
      "t_ochk_loopback"       : t_ochk_loopback();
      "t_apb_parity"          : t_apb_parity();
      "t_boot_caps"           : t_boot_caps();
      "t_reset_events"        : t_reset_events();
      "t_pin_sweep_in"        : t_pin_sweep_in();
      "t_pin_sweep_out"       : t_pin_sweep_out();
      "t_cnt_carry"           : t_cnt_carry();
      "t_upset_recovery"      : t_upset_recovery();
      "t_dbnc_presc"          : t_dbnc_presc();
      "t_opt_cross"           : t_opt_cross();
      "t_set_clear_race"      : t_set_clear_race();
      "t_cnt_long"            : t_cnt_long();
      "t_upset_sweep"         : t_upset_sweep();
      "t_clk_ratio"           : t_clk_ratio();
      "t_sfty_ctrl"           : t_sfty_ctrl();
      "t_sfty_fault"          : t_sfty_fault();
      "t_sfty_quiet"          : t_sfty_quiet();
      "t_sfty_load"           : t_sfty_load();
      "t_sfty_race"           : t_sfty_race();
      "t_sfty_safe_ctl"       : t_sfty_safe_ctl();
      default: begin
        $display("TB ERROR: unknown test %0s", tname);
        tb_error_count = tb_error_count + 1;
      end
    endcase
    tb_finish();
  end

  // global watchdog (bounded run)
  real wd_ns;
  string wd_test;
  initial begin
    if (!$value$plusargs("TEST=%s", wd_test)) wd_test = "";
    if (!$value$plusargs("WATCHDOG_NS=%f", wd_ns)) wd_ns = (wd_test == "t_dbnc_presc") ? 25.0e6 : 8.0e6;
    #(wd_ns);
    $display("TB ERROR: global watchdog expired at %0t", $time);
    tb_error_count = tb_error_count + 1;
    tb_finish();
  end
endmodule
