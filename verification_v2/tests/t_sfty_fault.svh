// ============================================================================
// Testcase t_sfty_fault  (TC-26)
// ----------------------------------------------------------------------------
// | Field | Content |
// |---|---|
// | Test ID, priority, objective | TC-26, P1. Real faults in the main logic, the copies, the synchronizers, the resets, the pad logic and at the pads, each found by its detector; safe level through either path alone. Target defects: detector blind to a real fault although its injection works, wrong filter, safe level that needs both paths. |
// | Specification trace and setup | SM-01 to SM-13, SM-17; FI-01 to FI-07; change plan step 5. CFG-ASILB, CFG-ASILD, CFG-ASILD32, CFG-ASILB1. |
// | Software / transaction sequence | Watched pins = all; outputs 0; force one net or flop, wait for the alarm, read the detectors, remove the fault, reset, repeat for every fault; pad stuck against the driver; reset of each copy stuck, start counter of a compare held, false safe-state event (BUG-015, BUG-016); one path of the safe state disabled, request without a clock, check the pads, for both paths. |
// | Verification method | Forces of tb_sfty.svh, pad model, alarm lines; detection time printed. |
// | Check inventory | C1 no alarm before the fault, and every fault raises the alarm within the limit. C2 the expected detector bit is set. C3 the alarm stays after the fault has gone. C4 the pads take the safe level. C5 with one safe path dead the request alone still sets the safe level without a clock (level 2). C6 both resets end the alarm. |
// | Replay and evidence | python scripts/run_tb.py run --test t_sfty_fault --cfg CFG-ASILD --branch synthesis --seed 1 --vcd |
// ============================================================================
task automatic sf_one(input integer id, input [11:0] exp, input string nm);
  reg [31:0] v; reg ok; real t; integer i;
  begin
    alm_allow = 12'hFFF;
    alm_mon_en = 1'b1;
    reset_dut(1'b1, 1'b1);
    for (i = 0; i < N; i = i + 1) pad_set(i, 1'b0);
    init_clear;
    sfty_wr(A_GPIO_SFTY_PIN, PINMASK);
    wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0);
    wr(A_GPIO_ALT_IDLE, 32'h0); wr(A_GPIO_OUT, 32'h0); wr(A_GPIO_OE, PINMASK);
    wr(A_GPIO_SAFE_VAL, PINMASK); wr(A_GPIO_SAFE_OE, PINMASK); wr(A_GPIO_SAFE_EN, PINMASK);
    wr(A_GPIO_OCHK_CFG, 32'h0000_0A00);     // 10 cycles: longer than the synchronized read-back
    wr(A_GPIO_OCHK_EN, PINMASK); 
    wr(A_GPIO_SEN, (id == 13) ? 32'hFFF : 32'h0);   // the event shows at o_int_sys
    wr(A_GPIO_CCHK_CTRL, (id != 9));        // the selection is also a checked setting: its own check is off here
    aon_n(3 * SYNC + 8); cyc_n(20);
    rd(A_GPIO_SFTY_STS, v);
    ck("C1", alarm_p === 1'b0 && v === 32'h0003_0000, $sformatf("%0s: before the fault alarm %b status 0x%08h", nm, alarm_p, v));
    @(posedge clk_apb); #0.3;
    if (!(fault_is("F26_real_fault_lost") && id == 0)) begin
      sf_id = id;
      sf_no_safe = (id == 4) && (P_ASIL_TARGET < 2);
      case (id)
        100: begin stuck_val = 32'h1; stuck_en = 32'h1; end                       // pad 0 stuck high, driven low
        101: begin dep_mirror = 1'b0; dep_now(8'd2, 32'h1); dep_mirror = 1'b1; end // flipped flop, main logic only
        102: begin inj_selchk = 1'b1; @(posedge clk_apb); #0.3; inj_selchk = 1'b0; end // bus wire outside a transfer
        default: sf_on = 1'b1;
      endcase
    end
    wait_alarm(1'b1, alm_lim(0), ok, t);
    ck("C1", ok, $sformatf("%0s: alarm lines %b/%b", nm, alarm_p, alarm_n));
    $display("INFO fault %0s: alarm after %0.1f ns", nm, t);
    // the safe settings are lost with a dead reset of the main logic; the second path keeps them at level 2
    if (exp != 12'h800 && !(id == 4 && P_ASIL_TARGET < 2)) begin
      #0.5;
      ck("C4", ((pad_oe32 & pad_out32) & PINMASK) === PINMASK,
         $sformatf("%0s: pads oe 0x%08h out 0x%08h, safe level expected", nm, pad_oe32, pad_out32));
    end
    #(4 * T_AON + (SYNC + 6) * T_APB);
    ck("C2", (probe_alarm_sts & exp) === exp, $sformatf("%0s: detectors 0x%03h, expected 0x%03h", nm, probe_alarm_sts, exp));
    sf_on = 1'b0; stuck_en = 32'h0;
    cyc_n(20);
    ck("C3", alarm_p === 1'b1, $sformatf("%0s: alarm ended with the fault", nm));
    reset_dut(1'b1, 1'b1);
    sf_no_safe = 1'b0;
    ck("C6", alarm_p === 1'b0 && alarm_n === 1'b1, $sformatf("%0s: alarm after both resets", nm));
  end
endtask

task automatic t_sfty_fault;
  integer k;
  begin
    test_begin("t_sfty_fault");
    ck_decl("C1"); ck_decl("C2"); ck_decl("C3"); ck_decl("C4"); ck_decl("C5"); ck_decl("C6");
    sf_one(0,   12'h001, "output flop of the main logic");
    sf_one(1,   12'h001, "output flop of the copy");
    sf_one(2,   12'h002, "level of the always-on path");
    if (P_WAKE_EN != 0) sf_one(3, 12'h002, "wake status of the always-on copy");
    sf_one(4,   12'h004, "reset net of the main logic, CLK-APB");
    sf_one(5,   12'h008, "reset net of the main logic, CLK-AON");
    sf_one(6,   12'h010, "one synchronizer into CLK-APB");
    sf_one(7,   12'h020, "one level synchronizer into CLK-AON");
    if (P_WAKE_EN != 0) sf_one(8, 12'h020, "one wake synchronizer into CLK-AON");
    if (P_ALT_NUM != 0) begin               // pin 0 follows function 0, and function 0 loses its idle level
      alt0_out = PINMASK; alt0_oe = PINMASK;
      sf_one(9, (P_ASIL_TARGET >= 2) ? 12'h0C0 : 12'h040, "pin selection in the pad logic");
      alt0_out = 32'h0; alt0_oe = 32'h0;
    end
    sf_one(10,  12'h004, "reset net of the copy, CLK-APB");
    sf_one(11,  12'h008, "reset net of the copy, CLK-AON");
    sf_one(12,  12'h004, "compare start counter");
    sf_one(13,  12'h001, "safe-state event");
    sf_one(100, 12'h200, "pad stuck against the driver");
    sf_one(101, 12'h400, "flipped configuration flop");
    sf_one(102, 12'h800, "select wire of the bus");
    sf_one(21, 12'h100, "hold flag of one safe control");
    if (P_ASIL_TARGET >= 2) begin
      // either path alone, with the clock stopped
      for (k = 30; k <= 31; k = k + 1) begin
        alm_allow = 12'hFFF;
        reset_dut(1'b1, 1'b1);
        wr(A_GPIO_OE, 32'h0); wr(A_GPIO_ALT_SEL0, 32'h0); wr(A_GPIO_ALT_SEL1, 32'h0); wr(A_GPIO_OUT, 32'h0);
        wr(A_GPIO_SAFE_VAL, PINMASK); wr(A_GPIO_SAFE_OE, PINMASK); wr(A_GPIO_SAFE_EN, PINMASK);
        cyc_n(4);
        // the fault comes after the clock has stopped, so no compare can find it first
        @(negedge clk_apb); apb_run = 1'b0; #(3.0 * T_APB);
        sf_id = k; sf_on = 1'b1; #1.0;
        ck("C5", ((pad_oe32 | pad_out32) & PINMASK) === 32'h0, "pads before the request");
        safe_req = 1'b1; #1.0;
        ck("C5", ((pad_oe32 & pad_out32) & PINMASK) === PINMASK,
           $sformatf("path %0d dead: pads oe 0x%08h out 0x%08h with the request and no clock", k - 29, pad_oe32, pad_out32));
        apb_run = 1'b1; safe_req = 1'b0; cyc_n(8); sf_on = 1'b0;
      end
    end else ck("C5", 1'b1, "one safe path at this level");
    reset_dut(1'b1, 1'b1);
    alm_allow = 12'h0; par_seen = 1'b0; cfg_seen = 1'b0;
  end
endtask
