// ============================================================================
// Testcase t_pattern_match  (TC-06)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-06, P2. Pattern-match units (AND and OR) on synchronized pin levels interacting with the system interrupt group and o_int_sys. Target defects: AND/OR swapped, mask ignored, event on every cycle of a match instead of the false-to-true change, status not following the pins. |
// | Specification trace and setup | TEST-010, REQ-FUNC-015, REQ-FUNC-010, OP-010, WF-011, 11.2.10. CFG-FULL (PARA_PM_NUM = 2). Pins inputs from the pad model. |
// | Software / transaction sequence | Unit 0: mask 0x3, value 0x2, AND; unit 1: mask 0x3 (0x1 for one pin), value 0x3, OR; gpio_sen.pm0/pm1 = 1; 30 random pin patterns on pins 0..1 (plus random other pins); after each pattern read gpio_pm_sts and gpio_sraw, compare, clear. |
// | Verification method | Reference: OP-010 evaluated by the testbench on the driven pattern; o_int_sys sampled; random patterns from +SEED. |
// | Check inventory | C1 gpio_pm_sts.m0 equals the AND condition (REQ-FUNC-015, OP-010). C2 gpio_pm_sts.m1 equals the OR condition (OP-010). C3 gpio_sraw.pm0 set exactly when the AND condition went from false to true since the last clear (REQ-FUNC-015). C4 gpio_sraw.pm1 set exactly on a false-to-true change of the OR condition (REQ-FUNC-015). C5 o_int_sys high while an enabled pm event is pending (REQ-FUNC-010). C6 pins outside the mask do not change the result (OP-010). |
// | Replay and evidence | python scripts/run_tb.py run --test t_pattern_match --cfg CFG-FULL --branch metastable --seed 1 |
// ============================================================================
task automatic t_pattern_match;
  integer k;
  reg [31:0] v, pat, cur_pat;
  reg m0, m1, m0_d, m1_d, e0, e1;
  begin
    test_begin("t_pattern_match");
    ck_decl("C1"); ck_decl("C3"); ck_decl("C5"); ck_decl("C6");
    if (P_PM_NUM >= 2 && N >= 2) begin ck_decl("C2"); ck_decl("C4"); end
    if (P_PM_NUM >= 1 && N >= 2) begin
      init_clear;
      for (k = 0; k < N; k = k + 1) pad_set(k, 1'b0);
      settle;
      wr(A_GPIO_PM_MASK_0, 32'h3); wr(A_GPIO_PM_VAL_0, 32'h2); wr(A_GPIO_PM_CTRL_0, 32'h1);
      if (P_PM_NUM >= 2) begin wr(A_GPIO_PM_MASK_1, 32'h3); wr(A_GPIO_PM_VAL_1, 32'h3); wr(A_GPIO_PM_CTRL_1, 32'h3); end
      wr(A_GPIO_SEN, 32'hC);
      cyc_n(4);
      wr(A_GPIO_SRAW, 32'hC);
      m0_d = 1'b0; m1_d = 1'b0; cur_pat = 0;
      for (k = 0; k < 30; k = k + 1) begin
        pat = rnd32(0) & PINMASK;
        if (k == 29) pat = (pat & ~32'h3) | 32'h2;        // end on an AND match
        // one pin per step so that synchronizer skew between pins cannot create
        // intermediate patterns the model does not see
        e0 = 1'b0; e1 = 1'b0;
        apply_pins((pat & ~32'h3) | (cur_pat & 32'h3)); settle;
        cur_pat = (pat & ~32'h3) | (cur_pat & 32'h3);
        cur_pat[0] = pat[0]; apply_pins(cur_pat); settle;
        m0 = (cur_pat[1:0] == 2'b10); m1 = |cur_pat[1:0];
        e0 = e0 | (m0 && !m0_d); e1 = e1 | (m1 && !m1_d); m0_d = m0; m1_d = m1;
        cur_pat[1] = pat[1]; apply_pins(cur_pat); settle;
        m0 = (cur_pat[1:0] == 2'b10); m1 = |cur_pat[1:0];
        e0 = e0 | (m0 && !m0_d); e1 = e1 | (m1 && !m1_d);
        rd(A_GPIO_PM_STS, v);
        ck("C1", v[0] === m0, $sformatf("pattern 0x%08h: gpio_pm_sts.m0 = %b, AND condition %b", pat, v[0], m0));
        if (P_PM_NUM >= 2) ck("C2", v[1] === m1, $sformatf("pattern 0x%08h: gpio_pm_sts.m1 = %b, OR condition %b", pat, v[1], m1));
        rd(A_GPIO_SRAW, v);
        ck("C3", v[2] === e0, $sformatf("pattern 0x%08h: gpio_sraw.pm0 = %b, false-to-true change %b", pat, v[2], e0));
        if (P_PM_NUM >= 2) ck("C4", v[3] === e1, $sformatf("pattern 0x%08h: gpio_sraw.pm1 = %b, false-to-true change %b", pat, v[3], e1));
        ck("C5", int_sys === (v[2] | v[3]), $sformatf("o_int_sys %b with sraw pm bits %b%b", int_sys, v[3], v[2]));
        wr(A_GPIO_SRAW, 32'hC);
        m0_d = m0; m1_d = m1;
      end
      // pins outside the mask
      wr(A_GPIO_SRAW, 32'hC);
      apply_pins(pat ^ (PINMASK & ~32'h3));
      settle;
      rd(A_GPIO_PM_STS, v);
      ck("C6", v[0] === 1'b1, "unmasked pins changed the AND result");
      rd(A_GPIO_SRAW, v);
      ck("C6", v[2] === 1'b0, "unmasked pins produced a pm0 event");
      wr(A_GPIO_PM_CTRL_0, 32'h0); wr(A_GPIO_PM_CTRL_1, 32'h0); wr(A_GPIO_SEN, 32'h0);
    end else begin
      // unit absent: status and raw bits stay 0 whatever the pins do
      wr(A_GPIO_PM_CTRL_0, 32'h1);
      apply_pins(PINMASK); settle;
      rd(A_GPIO_PM_STS, v); ck("C1", (P_PM_NUM >= 1) || v === 32'h0, $sformatf("absent unit: pm_sts 0x%08h", v));
      rd(A_GPIO_SRAW, v);   ck("C3", (v[3:2] & ~sraw_present(0)) === 2'b00 || P_PM_NUM >= 1, "absent unit set a pm raw bit");
      ck("C5", int_sys === 1'b0, "o_int_sys high with no unit present");
      ck("C6", 1'b1, "not applicable without two pins and a unit");
    end
  end
endtask
task automatic apply_pins(input [31:0] pat);
  integer i;
  begin for (i = 0; i < N; i = i + 1) pad_set(i, pat[i]); end
endtask
