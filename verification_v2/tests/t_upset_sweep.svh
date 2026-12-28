// ============================================================================
// Testcase t_upset_sweep  (TC-23)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-23, P1. Emulated upsets of every bit of the protected registers in both directions, of every stored parity bit, of every flop of a locked field, of every lock copy and of every lock state bit. Target defects: a bit left out of the parity, a parity entry on the wrong register, a locked field that is not restored, an upset without any report. |
// | Specification trace and setup | TEST-026, REQ-FUNC-026, REQ-FUNC-020, OP-014, OP-021, DEC-016, ERR-005, ERR-010, FEAT-023, SVA-003. CFG-FULL, CFG-SAFE16, CFG-ALL32. The pad data are 0, so a flipped open-drain bit cannot drive a pad high. |
// | Software / transaction sequence | Random values in the eight protected registers, check on. Two passes: flip bit b of each register by a deposit, read gpio_sraw, clear, read. Flip each stored parity bit. Lock all pins; flip each bit of the locked fields, read the field and gpio_sraw; flip each bit of the lock copies, read the same. Flip each lock state bit, read gpio_lock_sts. |
// | Verification method | APB reads of gpio_sraw, of the registers and of gpio_lock_sts; the value before the flip is the reference; SVA-003 watches the pads of locked pins during the field flips. |
// | Check inventory | C1 a flip of any bit of a present pin in a protected register, 0 to 1 and 1 to 0, sets gpio_sraw.cfg_err (REQ-FUNC-026). C2 cfg_err stays 0 after the clear: one report per flip (DEC-016). C3 a flip of a stored parity bit sets cfg_err once (REQ-FUNC-026, DEC-016). C4 a flipped bit of a locked field is restored from the lock copy (OP-014). C5 it sets gpio_sraw.lck_viol (OP-014, ERR-005). C6 a flipped lock copy sets gpio_sraw.lck_viol (OP-014: field and copy differ). C7 the field then follows the copy (OP-014, locked bits reload from the lock copy). C8 a flipped lock state bit is visible in gpio_lock_sts and changes no other pin (REQ-REG, gpio_lock_sts). |
// | Limits | REQ-FUNC-026 protects the eight registers only. A flipped lock copy changes the locked value until reset and is reported by lck_viol, not by cfg_err; a flipped lock state bit unlocks its pin and sets no error flag. |
// | Replay and evidence | python scripts/run_tb.py run --test t_upset_sweep --cfg CFG-ALL32 --branch synthesis --seed 1 |
// ============================================================================
reg [31:0] us_val [0:7];      // register values: oe od alt0 alt1 safe_en safe_oe safe_val safe_ctrl
function automatic [15:0] us_addr(input integer r);
  begin
    case (r)
      0: us_addr = A_GPIO_OE;       1: us_addr = A_GPIO_OD;
      2: us_addr = A_GPIO_ALT_SEL0; 3: us_addr = A_GPIO_ALT_SEL1;
      4: us_addr = A_GPIO_SAFE_EN;  5: us_addr = A_GPIO_SAFE_OE;
      6: us_addr = A_GPIO_SAFE_VAL; default: us_addr = A_GPIO_SAFE_CTRL;
    endcase
  end
endfunction
// bits of register r that are protected: the bits of the present pins (M05 4.1 i_reg_*: PARA_PIN_NUM)
function automatic [31:0] us_mask(input integer r, input lockd);
  begin
    case (r)
      0, 1:    us_mask = PINMASK;
      2:       us_mask = (P_ALT_NUM != 0) ? lk2(PINMASK[15:0]) : 32'h0;
      3:       us_mask = (P_ALT_NUM != 0) ? lk2(PINMASK[31:16]) : 32'h0;
      4, 5, 6: us_mask = (P_SAFE_EN == 0) ? 32'h0 : PINMASK;
      default: us_mask = (P_SAFE_EN == 0 || lockd) ? 32'h0 : 32'h1;
    endcase
  end
endfunction
// load the flops of register r with the value d; the pad selection has one 2-bit field per pin
task automatic us_load(input integer r, input integer b, input [31:0] d);
  begin
    case (r)
      0: dep(8'd9, d);
      1: dep(8'd2, d);
      2: dep(8'd32 + b / 2, d[2*(b/2) +: 2]);
      3: dep(8'd48 + b / 2, d[2*(b/2) +: 2]);
      default: dep(8'd1 + r, d);
    endcase
  end
endtask

// The model follows an upset of a safe setting: at a safety level the alarm of the parity check forces
// the safe level, and SVA-005 then compares the pads with the settings after the upset. It runs in
// parallel with the deposit and changes the model at the event of the deposit, before the next edge.
task automatic us_model(input integer r, input [31:0] d);
  begin
    @(dep_ev);
    case (r)
      4: sh_safe_en  = d;
      5: sh_safe_oe  = d;
      6: sh_safe_val = d;
      default: ;
    endcase
    chg_cyc = cyc;
  end
endtask

task automatic t_upset_sweep;
  integer r, b, ps;
  reg [31:0] v;
  reg [63:0] alt;
  reg [7:0]  par;
  begin
    test_begin("t_upset_sweep");
    if (P_CFG_CHK_EN != 0) begin ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); end
    if (P_LOCK_EN != 0) begin ck_decl("C4"); ck_decl("C5"); ck_decl("C6"); ck_decl("C7"); ck_decl("C8"); end
    init_clear;
    apb_idle_min = 0; apb_idle_max = 0;
    for (b = 0; b < N; b = b + 1) pad_set(b, 1'b0);
    wr(A_GPIO_OUT, 32'h0);
    for (r = 0; r < 8; r = r + 1) begin
      us_val[r] = rnd32(0) & us_mask(r, 1'b0);
      wr(us_addr(r), us_val[r]);
    end
    // ---- protected registers and stored parity, no lock ----
    if (P_CFG_CHK_EN != 0) begin
      wr(A_GPIO_CCHK_CTRL, 32'h1); cyc_n(10); wr(A_GPIO_SRAW, 32'hFFF);
      for (ps = 0; ps < 2; ps = ps + 1)
        for (r = 0; r < 8; r = r + 1)
          for (b = 0; b < 32; b = b + 1) if (us_mask(r, 1'b0) & (32'h1 << b)) begin
            if (!fault_is("F23_flip_lost") || ps != 1 || r != 4 || b != 5) begin
              us_val[r] = us_val[r] ^ (32'h1 << b);
              fork us_load(r, b, us_val[r]); us_model(r, us_val[r]); join
            end
            cyc_n(3);
            rd(A_GPIO_SRAW, v);
            ck("C1", v[11] === 1'b1, $sformatf("pass %0d, register 0x%04h, flip of bit %0d: gpio_sraw 0x%08h", ps, us_addr(r), b, v));
            wr(A_GPIO_SRAW, 32'h800); cyc_n(4);
            rd(A_GPIO_SRAW, v);
            ck("C2", v[11] === 1'b0, $sformatf("register 0x%04h, bit %0d: reported again, gpio_sraw 0x%08h", us_addr(r), b, v));
          end
      for (r = 0; r < 8; r = r + 1) par[r] = ^us_val[r];
      for (r = 0; r < 8; r = r + 1) begin
        dep(8'd14, par ^ (8'h1 << r)); cyc_n(3);
        rd(A_GPIO_SRAW, v);
        ck("C3", v[11] === 1'b1, $sformatf("stored parity %0d flipped: gpio_sraw 0x%08h", r, v));
        wr(A_GPIO_SRAW, 32'h800); cyc_n(4);
        rd(A_GPIO_SRAW, v);
        ck("C3", v[11] === 1'b0, $sformatf("stored parity %0d: reported again, gpio_sraw 0x%08h", r, v));
      end
    end
    // ---- lock ----
    if (P_LOCK_EN != 0) begin
      for (r = 0; r < 7; r = r + 1) begin
        us_val[r] = rnd32(0) & us_mask(r, 1'b1);
        if (r == 1) us_val[r] = us_val[r] & 32'h5555_5555;       // push-pull pins for SVA-003
        wr(us_addr(r), us_val[r]);
      end
      cyc_n(6);
      wr(A_GPIO_LOCK_KEY, 32'hC0DE_5AFE); wr(A_GPIO_LOCK_SET, PINMASK);
      cyc_n(6); wr(A_GPIO_SRAW, 32'hFFF);
      for (r = 0; r < 7; r = r + 1)
        for (b = 0; b < 32; b = b + 1) if (us_mask(r, 1'b1) & (32'h1 << b)) begin
          fork us_load(r, b, us_val[r] ^ (32'h1 << b)); us_model(32'd0, 32'h0); join
          cyc_n(3);
          rd(us_addr(r), v);
          ck("C4", v === us_val[r], $sformatf("locked register 0x%04h, flip of bit %0d: reads 0x%08h, expected 0x%08h", us_addr(r), b, v, us_val[r]));
          rd(A_GPIO_SRAW, v);
          ck("C5", v[4] === 1'b1, $sformatf("locked register 0x%04h, flip of bit %0d: gpio_sraw 0x%08h", us_addr(r), b, v));
          wr(A_GPIO_SRAW, 32'hFFF);
        end
      sh_lock = 32'h0;             // from here the upsets change locked pins: SVA-003 does not apply
      for (r = 0; r < 7; r = r + 1)
        for (b = 0; b < 32; b = b + 1) if (us_mask(r, 1'b1) & (32'h1 << b)) begin
          us_val[r] = us_val[r] ^ (32'h1 << b);
          alt = {us_val[3], us_val[2]};
          fork us_model(r, us_val[r]); case (r)
            0:       dep(8'd15, us_val[0]);
            1:       dep(8'd16, us_val[1]);
            2, 3:    dep(8'd17, alt);
            default: dep(8'd14 + r, us_val[r]);
          endcase join
          cyc_n(3);
          rd(A_GPIO_SRAW, v);
          ck("C6", v[4] === 1'b1, $sformatf("lock copy of 0x%04h, flip of bit %0d: gpio_sraw 0x%08h, lck_viol expected", us_addr(r), b, v));
          rd(us_addr(r), v);
          ck("C7", v === us_val[r], $sformatf("lock copy of 0x%04h, flip of bit %0d: field 0x%08h, copy 0x%08h", us_addr(r), b, v, us_val[r]));
          wr(A_GPIO_SRAW, 32'hFFF);
        end
      for (b = 0; b < N; b = b + 1) begin
        dep(8'd21, PINMASK & ~(32'h1 << b)); cyc_n(3);
        rd(A_GPIO_LOCK_STS, v);
        ck("C8", v === (PINMASK & ~(32'h1 << b)), $sformatf("lock state of pin %0d flipped: gpio_lock_sts 0x%08h", b, v));
        dep(8'd21, PINMASK);
      end
    end
    apb_idle_min = 0; apb_idle_max = 2;
  end
endtask
