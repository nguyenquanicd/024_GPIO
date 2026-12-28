// tb_model.svh - reference model of the software-visible pad configuration
// Written from VLSIT-GPIO-SPEC only: OP-001 (pin drive), OP-002 (atomic and masked
// writes), OP-014/REQ-FUNC-020 and FSM lock (10.1), OP-015/REQ-FUNC-021 (pad source),
// OP-016/REQ-FUNC-022 (alternate input), OP-017/REQ-PARAM-005 (boot state),
// OP-018/REQ-FUNC-023/024 (safe state), 10.4 (pad source priority).
// The shadow registers change when the BFM sees an OKAY write response (model_write)
// or any OKAY access (lock FSM).  Expected pads are evaluated by exp_pad().

reg [31:0] sh_oe, sh_out, sh_od, sh_alt_lo, sh_alt_hi, sh_safe_en, sh_safe_oe, sh_safe_val;
reg [31:0] sh_lock, sh_idle, sh_dout_mask;
reg        sh_latch, sh_armed, sh_par_inj, sh_hold;
integer    sh_viol;            // expected number of lock violations (ERR-005)
integer    chg_cyc;            // APB cycle of the last change of pad-affecting settings

function automatic [31:0] lk2(input [15:0] l);
  integer i;
  begin
    lk2 = 0;
    for (i = 0; i < 16; i = i + 1) lk2[2*i +: 2] = {2{l[i]}};
  end
endfunction

task automatic model_reset;
  begin
    sh_oe      = P_OE_BOOT  & PINMASK;
    sh_out     = P_OUT_BOOT & PINMASK;
    sh_od      = P_OD_BOOT  & PINMASK;
    sh_alt_lo  = P_ALT_BOOT_LO & lk2(PINMASK[15:0]);
    sh_alt_hi  = P_ALT_BOOT_HI & lk2(PINMASK[31:16]);
    sh_safe_en = 0; sh_safe_oe = 0; sh_safe_val = 0;
    sh_lock = 0; sh_idle = 0; sh_dout_mask = 0;
    sh_latch = 0; sh_armed = 0; sh_par_inj = 0; sh_hold = 0;
    sh_viol = 0;
    chg_cyc = cyc;
  end
endtask
initial model_reset;

// field update with the lock rule: locked bits keep their value (REQ-FUNC-020)
task automatic upd_locked(inout [31:0] fld, input [31:0] d, input [31:0] lk);
  begin
    if (((d ^ fld) & lk) != 0) sh_viol = sh_viol + 1;
    fld = (d & ~lk) | (fld & lk);
  end
endtask

// an OKAY access seen by the CSR (w = 1: write)
task automatic model_access(input w, input [15:0] a, input [31:0] d);
  reg [31:0] lk;
  reg        was_armed;
  begin
    lk = (P_LOCK_EN != 0) ? (sh_lock & PINMASK) : 32'h0;
    was_armed = sh_armed;
    if (w) begin
      case (a)
        A_GPIO_OE:        begin upd_locked(sh_oe, d, lk);                 chg_cyc = cyc; end
        A_GPIO_OD:        begin upd_locked(sh_od, d, lk);                 chg_cyc = cyc; end
        A_GPIO_ALT_SEL0:  begin upd_locked(sh_alt_lo, d, lk2(lk[15:0]));  chg_cyc = cyc; end
        A_GPIO_ALT_SEL1:  begin upd_locked(sh_alt_hi, d, lk2(lk[31:16])); chg_cyc = cyc; end
        A_GPIO_SAFE_EN:   begin upd_locked(sh_safe_en, d, lk);            chg_cyc = cyc; end
        A_GPIO_SAFE_OE:   begin upd_locked(sh_safe_oe, d, lk);            chg_cyc = cyc; end
        A_GPIO_SAFE_VAL:  begin upd_locked(sh_safe_val, d, lk);           chg_cyc = cyc; end
        A_GPIO_SAFE_CTRL: sh_latch = d[0];
        A_GPIO_OUT:       sh_out = d;
        A_GPIO_OUT_SET:   sh_out = sh_out | d;
        A_GPIO_OUT_CLR:   sh_out = sh_out & ~d;
        A_GPIO_OUT_TGL:   sh_out = sh_out ^ d;
        A_GPIO_DOUT_DATA: sh_out = (sh_out & ~sh_dout_mask) | (d & sh_dout_mask);
        A_GPIO_DOUT_MASK: sh_dout_mask = d;
        A_GPIO_ALT_IDLE:  sh_idle = d;
        A_GPIO_PAR_CTRL:  sh_par_inj = d[0] & (P_APB_PAR_EN != 0);
        A_GPIO_SAFE_REL:  if (d[0] && !safe_req) begin sh_hold = 1'b0; chg_cyc = cyc; end
        A_GPIO_LOCK_SET:  if (P_LOCK_EN != 0) begin
                            if (was_armed) begin sh_lock = sh_lock | (d & PINMASK); chg_cyc = cyc; end
                            else sh_viol = sh_viol + 1;
                          end
        default: ;
      endcase
    end
    // FSM lock: armed directly after a key write (REQ-FUNC-020), also after a repeated one
    // (BUG-007); any other access disarms
    sh_armed = w && a == A_GPIO_LOCK_KEY && d == 32'hC0DE_5AFE && P_LOCK_EN != 0;
  end
endtask

// hold flag model (REQ-FUNC-024): a rising edge of the request seen for at least
// PARA_SYNC_STAGES + 1 cycles sets hold when latch = 1
integer sreq_cnt = 0;
reg     sreq_seen = 1'b0;
always @(posedge clk_apb) begin
  if (rst_n_apb !== 1'b1) begin sreq_cnt <= 0; sreq_seen <= 1'b0; end
  else begin
    sreq_cnt <= safe_req ? sreq_cnt + 1 : 0;
    if (!safe_req) sreq_seen <= 1'b0;
    else if (sreq_cnt == SYNC + 1 && !sreq_seen) begin
      sreq_seen <= 1'b1;
      if (sh_latch && P_SAFE_EN != 0) begin sh_hold = 1'b1; chg_cyc = cyc; end
    end
  end
end

function automatic [1:0] sel_of(input integer i);
  begin
    sel_of = (i < 16) ? sh_alt_lo[2*i +: 2] : sh_alt_hi[2*(i-16) +: 2];
  end
endfunction
// pad source: 0 GPIO, 1 alternate function 0, 2 alternate function 1 (REQ-FUNC-021)
function automatic integer src_of(input integer i);
  reg [1:0] s;
  begin
    s = sel_of(i);
    if (s == 2'd1 && P_ALT_NUM >= 1) src_of = 1;
    else if (s == 2'd2 && P_ALT_NUM >= 2) src_of = 2;
    else src_of = 0;
  end
endfunction
function automatic safe_act(input integer i);
  begin
    safe_act = (P_SAFE_EN != 0) && sh_safe_en[i] && (safe_req || sh_hold || probe_force);
  end
endfunction
// expected {o_pad_oe, o_pad_out} of pin i (10.4 priority: safe, alternate, GPIO)
function automatic [1:0] exp_pad(input integer i);
  reg oe, o;
  begin
    case (src_of(i))
      1: begin oe = alt0_oe[i]; o = alt0_out[i]; end
      2: begin oe = alt1_oe[i]; o = alt1_out[i]; end
      default: begin
        if (sh_od[i]) begin oe = sh_oe[i] & ~sh_out[i]; o = 1'b0; end   // OP-001 open-drain
        else          begin oe = sh_oe[i];              o = sh_out[i]; end
      end
    endcase
    if (safe_act(i)) begin oe = sh_safe_oe[i]; o = sh_safe_val[i] & sh_safe_oe[i]; end
    exp_pad = {oe, o};
  end
endfunction
// expected o_altK_in (REQ-FUNC-022)
function automatic exp_alt_in(input integer k, input integer i);
  begin
    exp_alt_in = (src_of(i) == k + 1) ? pad_in[i] : sh_idle[i];
  end
endfunction

// assertion model vectors, valid when the settings are stable for 3 cycles
// The values are copied together with the masks: a register write that ends at a clock edge must
// not show the new value next to the old mask in the same time step.
reg [31:0] m_od_gpio, m_lock_pp, m_safe_on, m_lock_oe_v, m_safe_oe_v, m_safe_val_v;
integer mi;
// A safe setting acts on the pads without a pad flop, so it changes in the PREADY cycle of its write
// (DEC-023), before the model is updated: SVA-005 pauses during such a write.
wire m_safe_wr = psel && pwrite && (paddr == A_GPIO_SAFE_EN || paddr == A_GPIO_SAFE_OE || paddr == A_GPIO_SAFE_VAL);
wire m_stable = (cyc - chg_cyc >= 3);
always @(m_stable or sh_lock) begin       // every other setting changes chg_cyc as well
  m_od_gpio = 0; m_lock_pp = 0; m_safe_on = 0;
  if (m_stable) begin
    m_lock_oe_v = sh_oe; m_safe_oe_v = sh_safe_oe; m_safe_val_v = sh_safe_val;
    for (mi = 0; mi < N; mi = mi + 1) begin
      m_od_gpio[mi] = sh_od[mi] && (src_of(mi) == 0);
      m_lock_pp[mi] = (P_LOCK_EN != 0) && sh_lock[mi] && (src_of(mi) == 0) && !sh_od[mi];
      m_safe_on[mi] = sh_safe_en[mi];
    end
  end
end

// compare every pad with the model (OP-001, OP-015, OP-016, OP-018)
task automatic check_pads(input string id, input string where);
  integer i, bad;
  reg [1:0] e;
  begin
    bad = 0;
    for (i = 0; i < N; i = i + 1) begin
      e = exp_pad(i);
      if (pad_oe[i] !== e[1] || pad_out[i] !== e[0]) begin
        bad = bad + 1;
        if (bad <= 3)
          $display("  pin %0d: o_pad_oe=%b exp %b, o_pad_out=%b exp %b (src %0d od %b safe %b)",
                   i, pad_oe[i], e[1], pad_out[i], e[0], src_of(i), sh_od[i], safe_act(i));
      end
    end
    ck(id, bad == 0, $sformatf("%0s: %0d pins differ from the OP-001/OP-015/OP-018 model", where, bad));
  end
endtask
task automatic check_alt_in(input string id, input string where);
  integer i, bad;
  begin
    bad = 0;
    for (i = 0; i < N; i = i + 1) begin
      if (alt0_in[i] !== exp_alt_in(0, i)) bad = bad + 1;
      if (alt1_in[i] !== exp_alt_in(1, i)) bad = bad + 1;
    end
    ck(id, bad == 0, $sformatf("%0s: %0d o_altK_in bits differ from REQ-FUNC-022", where, bad));
  end
endtask

// gpio_hwcfg expected from the parameters (REQ-REG-002, workbook field layout)
function automatic [31:0] hwcfg_exp(input integer dummy);
  reg [2:0] dp;
  begin
    dp = (P_CAP_DEPTH == 2) ? 3'd1 : (P_CAP_DEPTH == 4) ? 3'd2 : (P_CAP_DEPTH == 8) ? 3'd3 : 3'd4;
    hwcfg_exp = 0;
    hwcfg_exp[5:0]   = P_PIN_NUM[5:0];
    hwcfg_exp[6]     = P_CNT_EN[0];
    hwcfg_exp[7]     = P_DBNC_EN[0];
    hwcfg_exp[8]     = P_WAKE_EN[0];
    hwcfg_exp[9]     = P_EVT_EN[0];
    hwcfg_exp[11:10] = P_PM_NUM[1:0];
    hwcfg_exp[12]    = P_CAP_EN[0];
    hwcfg_exp[13]    = (P_CAP_W == 16);
    hwcfg_exp[16:14] = dp;
    hwcfg_exp[17]    = P_DOUT_EN[0];
    hwcfg_exp[19:18] = P_PDMA_NUM[1:0];
    hwcfg_exp[20]    = P_LOCK_EN[0];
    hwcfg_exp[22:21] = P_ALT_NUM[1:0];
    hwcfg_exp[23]    = P_SAFE_EN[0];
    hwcfg_exp[24]    = P_OCHK_EN[0];
    hwcfg_exp[25]    = P_APB_PAR_EN[0];
    hwcfg_exp[26]    = P_CFG_CHK_EN[0];
    hwcfg_exp[27]    = (P_SYNC_STAGES == 3);
    hwcfg_exp[29:28] = P_ASIL_TARGET[1:0];
  end
endfunction
// reset value of a register in this configuration (REQ-RESET-001, REQ-PARAM-002/004/005)
function automatic [31:0] reset_exp(input [15:0] a, input [31:0] wb_rst);
  begin
    case (a)
      A_GPIO_HWCFG:      reset_exp = hwcfg_exp(0);
      A_GPIO_HWCFG_IRQ:  reset_exp = IRQ_M;
      // PARA_DBNC_PINS / PARA_CNT_PINS have no effect when the option is absent (section 8)
      // and status fields of an absent option read 0 (REQ-PARAM-002)
      A_GPIO_HWCFG_DBNC: reset_exp = (P_DBNC_EN != 0) ? DBNC_M : 32'h0;
      A_GPIO_HWCFG_CNT:  reset_exp = (P_CNT_EN  != 0) ? CNT_M  : 32'h0;
      A_GPIO_OE:         reset_exp = P_OE_BOOT & PINMASK;
      A_GPIO_OUT:        reset_exp = P_OUT_BOOT & PINMASK;
      A_GPIO_OD:         reset_exp = P_OD_BOOT & PINMASK;
      A_GPIO_ALT_SEL0:   reset_exp = P_ALT_BOOT_LO & lk2(PINMASK[15:0]);
      A_GPIO_ALT_SEL1:   reset_exp = P_ALT_BOOT_HI & lk2(PINMASK[31:16]);
      A_GPIO_CAP_STS:    reset_exp = (P_CAP_EN != 0) ? wb_rst : 32'h0;
      A_GPIO_IN:         reset_exp = pads_exp(0);
      A_GPIO_SFTY_STS:   reset_exp = (P_ASIL_TARGET != 0) ? 32'h0003_0000 : 32'h0;   // both compares run
      default:           reset_exp = wb_rst;
    endcase
  end
endfunction

// presence of each gpio_sraw bit in this configuration (workbook: bits of absent options stay 0)
function automatic [31:0] sraw_present(input integer dummy);
  begin
    sraw_present = 0;
    sraw_present[0]  = (P_CAP_EN != 0);   sraw_present[1] = (P_CAP_EN != 0);
    sraw_present[2]  = (P_PM_NUM >= 1);   sraw_present[3] = (P_PM_NUM >= 2);
    sraw_present[4]  = (P_LOCK_EN != 0);
    sraw_present[5]  = (P_PDMA_NUM >= 1); sraw_present[6] = (P_PDMA_NUM >= 2);
    sraw_present[7]  = (P_DOUT_EN != 0);  sraw_present[8] = (P_SAFE_EN != 0);
    sraw_present[9]  = (P_OCHK_EN != 0);  sraw_present[10] = (P_APB_PAR_EN != 0);
    sraw_present[11] = (P_CFG_CHK_EN != 0);
  end
endfunction
