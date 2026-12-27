// tb_drivers.svh - resets, pad drivers, capture strobe/data, safe request,
// output trigger and DMA responders (IF-002, IF-005 to IF-007, IF-010)
// Written from VLSIT-GPIO-SPEC 6.2, 6.3, 7.3, 10.1 FSM hs, REQ-IF-002 to REQ-IF-005.

// ---------------- resets (7.3, REQ-RESET-001) ----------------
reg tb_ready = 1'b0;
task automatic reset_dut(input do_apb, input do_aon);
  begin
    tb_ready = 1'b0;
    // assert away from a clock edge so that clocked checkers see a clean reset cycle
    if (rst_n_apb === 1'b1) begin @(posedge clk_apb); #(0.3 * T_APB); end
    if (do_apb) rst_n_apb = 1'b0;
    if (do_aon) rst_n_aon = 1'b0;
    psel <= 1'b0; penable <= 1'b0; apb_busy = 1'b0;
    if (do_apb) model_reset;
    #(6.0 * T_AON + 6.0 * T_APB);
    if (do_aon) begin #(0.37 * T_AON); rst_n_aon = 1'b1; end
    if (do_apb) begin #(0.41 * T_APB); rst_n_apb = 1'b1; chg_cyc = cyc; end
    // first access 4 cycles after release (7.3); AON valid flag 3 * SYNC + 5 AON cycles after
    // the release of the reset pin (DEC-031): wait generously, then align to an APB edge
    #((3 * SYNC + 7 + msync_extra) * T_AON + (SYNC + 8) * T_APB);
    @(posedge clk_apb);
    tb_ready = 1'b1;
  end
endtask

// I07 of 11.2.2: clear reset events
task automatic init_clear;
  begin
    wr(A_GPIO_IRQ_RAW, 32'hFFFF_FFFF);
    wr(A_GPIO_SRAW, 32'h0000_0FFF);
  end
endtask

// ---------------- clock periods during a test (REQ-CLK-001) ----------------
// new periods in ns, with a random phase between the clocks
task automatic set_clocks(input real ta, input real to);
  begin
    aon_half = (0.5 + rnd(0, 99) / 100.0) * to / 2.0;
    @(posedge clk_aon); @(posedge clk_aon);
    apb_half = ta / 2.0; aon_half = to / 2.0; T_APB = ta; T_AON = to;
    #(4 * T_AON); @(posedge clk_apb); @(posedge clk_apb);
  end
endtask

// ---------------- pad drivers ----------------
task automatic pad_set(input integer i, input v);
  begin ext_en[i] = 1'b1; ext_val[i] = v; end
endtask
task automatic pad_release(input integer i);
  begin ext_en[i] = 1'b0; end
endtask
// pulse of width w ns on pin i to level v, then back
task automatic pad_pulse(input integer i, input v, input real w);
  begin pad_set(i, v); #(w); pad_set(i, ~v); end
endtask
// bounce: n toggles with random intervals [lo, hi] ns, ending at level fin
task automatic pad_bounce(input integer i, input fin, input integer n, input real lo, input real hi);
  integer k;
  begin
    for (k = 0; k < n; k = k + 1) begin
      pad_set(i, (k % 2 == 0) ? fin : ~fin);
      #(lo + (hi - lo) * rnd(0, 100) / 100.0);
    end
    pad_set(i, fin);
  end
endtask
// expected pad level of pin i (same rule as the pad model)
function automatic lvl_exp(input integer i);
  begin
    lvl_exp = (stuck_en[i] ? stuck_val[i] : (pad_oe[i] === 1'b1) ? pad_out[i] :
               ext_en[i] ? ext_val[i] : pull_up[i]);
  end
endfunction
function automatic [31:0] pads_exp(input integer dummy);
  integer i;
  begin
    pads_exp = 0;
    for (i = 0; i < N; i = i + 1) pads_exp[i] = lvl_exp(i);
  end
endfunction

// ---------------- capture strobe (IF-005) ----------------
task automatic cap_strobe_set(input v);
  begin cap_strb = v; end
endtask

// ---------------- output trigger pulse (IF-006): one APB cycle ----------------
task automatic dout_pulse;
  begin
    @(posedge clk_apb); dout_trig <= 1'b1;
    @(posedge clk_apb); dout_trig <= 1'b0;
  end
endtask

// ---------------- DMA responders (FSM hs counterpart, REQ-IF-002..005) ----------------
reg     dma_cap_on = 0, dma_out_on = 0;
reg [1:0] dma_pin_on = 0;
integer dma_dmin = 0, dma_dmax = 3;          // cycles from request to acknowledge
integer dma_rmin = 0, dma_rmax = 2;          // cycles from request low to acknowledge low
integer n_cap_hs = 0, n_out_hs = 0, n_pin_hs0 = 0, n_pin_hs1 = 0;
integer dma_timeouts = 0;
reg [31:0] cap_rx [0:255];
integer    cap_rx_n = 0;
reg [31:0] dout_tx [0:255];
integer    dout_tx_i = 0;

// capture DMA: read gpio_cap_data, then acknowledge (REQ-IF-003)
initial forever begin : p_dma_cap
  integer t, dl;
  reg [31:0] d; reg e;
  @(posedge clk_apb);
  if (dma_cap_on && rst_n_apb && cap_req === 1'b1 && ack_cap === 1'b0) begin
    dl = rnd(dma_dmin, dma_dmax);
    repeat (dl) @(posedge clk_apb);
    if (cap_req === 1'b1 && dma_cap_on) begin
      apb_xfer(1'b0, A_GPIO_CAP_DATA, 0, 4'h0, 3'b000, 10'h0, d, e);
      if (cap_rx_n < 256) begin cap_rx[cap_rx_n] = d; cap_rx_n = cap_rx_n + 1; end
      ack_cap <= 1'b1;
      t = 0;
      @(posedge clk_apb);
      while (cap_req === 1'b1 && t < 64) begin t = t + 1; @(posedge clk_apb); end
      if (t >= 64) begin dma_timeouts = dma_timeouts + 1; tb_err("capture request did not fall after acknowledge"); end
      repeat (rnd(dma_rmin, dma_rmax)) @(posedge clk_apb);
      ack_cap <= 1'b0;
      n_cap_hs = n_cap_hs + 1;
    end
  end
end

// output DMA: write gpio_dout_data, then acknowledge (REQ-IF-004)
initial forever begin : p_dma_out
  integer t, dl;
  reg [31:0] d; reg e;
  @(posedge clk_apb);
  if (dma_out_on && rst_n_apb && out_req === 1'b1 && ack_out === 1'b0) begin
    dl = rnd(dma_dmin, dma_dmax);
    repeat (dl) @(posedge clk_apb);
    if (out_req === 1'b1 && dma_out_on) begin
      apb_xfer(1'b1, A_GPIO_DOUT_DATA, dout_tx[dout_tx_i % 256], 4'hF, 3'b000, 10'h0, d, e);
      dout_tx_i = dout_tx_i + 1;
      ack_out <= 1'b1;
      t = 0;
      @(posedge clk_apb);
      while (out_req === 1'b1 && t < 64) begin t = t + 1; @(posedge clk_apb); end
      if (t >= 64) begin dma_timeouts = dma_timeouts + 1; tb_err("output request did not fall after acknowledge"); end
      repeat (rnd(dma_rmin, dma_rmax)) @(posedge clk_apb);
      ack_out <= 1'b0;
      n_out_hs = n_out_hs + 1;
    end
  end
end

// pin DMA: no data, acknowledge only (REQ-IF-005)
integer dma_pin_dly = 0;
generate for (g = 0; g < 2; g = g + 1) begin : g_dma_pin
  initial forever begin : p_dma_pin
    integer t;
    @(posedge clk_apb);
    if (dma_pin_on[g] && rst_n_apb && pin_req[g] === 1'b1 && ack_pin[g] === 1'b0) begin
      repeat (dma_pin_dly) @(posedge clk_apb);
      ack_pin[g] <= 1'b1;
      t = 0;
      @(posedge clk_apb);
      while (pin_req[g] === 1'b1 && t < 64) begin t = t + 1; @(posedge clk_apb); end
      if (t >= 64) begin dma_timeouts = dma_timeouts + 1; tb_err("pin DMA request did not fall after acknowledge"); end
      repeat (rnd(dma_rmin, dma_rmax)) @(posedge clk_apb);
      ack_pin[g] <= 1'b0;
      if (g == 0) n_pin_hs0 = n_pin_hs0 + 1; else n_pin_hs1 = n_pin_hs1 + 1;
    end
  end
end endgenerate

// ---------------- port monitors used by timing checks ----------------
integer evt_cnt  [0:31];
integer evt_rise_cyc [0:31];
integer ip_rise_cyc  [0:31];
real    ip_rise_t    [0:31];
integer pinreq_rise_cyc [0:1];
integer capreq_rise_cyc, outreq_rise_cyc, sys_rise_cyc;
real    capreq_rise_t, wake_rise_t;
reg [31:0] ip_d = 0, evt_d2 = 0;
reg [1:0]  pr_d = 0;
reg        cr_d = 0, or_d = 0, sys_d = 0;
integer    mk;
initial for (mk = 0; mk < 32; mk = mk + 1) begin
  evt_cnt[mk] = 0; evt_rise_cyc[mk] = -1; ip_rise_cyc[mk] = -1; ip_rise_t[mk] = -1;
end
initial begin pinreq_rise_cyc[0] = -1; pinreq_rise_cyc[1] = -1; capreq_rise_cyc = -1;
              outreq_rise_cyc = -1; sys_rise_cyc = -1; capreq_rise_t = -1; wake_rise_t = -1; end
always @(posedge clk_apb) begin
  for (mk = 0; mk < N; mk = mk + 1) begin
    if (evt_pin[mk] === 1'b1) begin
      if (evt_d2[mk] !== 1'b1) evt_rise_cyc[mk] = cyc;
      evt_cnt[mk] = evt_cnt[mk] + 1;
    end
    if (int_pin[mk] === 1'b1 && ip_d[mk] !== 1'b1) begin ip_rise_cyc[mk] = cyc; ip_rise_t[mk] = $realtime; end
  end
  for (mk = 0; mk < 2; mk = mk + 1)
    if (pin_req[mk] === 1'b1 && pr_d[mk] !== 1'b1) pinreq_rise_cyc[mk] = cyc;
  if (cap_req === 1'b1 && cr_d !== 1'b1) begin capreq_rise_cyc = cyc; capreq_rise_t = $realtime; end
  if (out_req === 1'b1 && or_d !== 1'b1) outreq_rise_cyc = cyc;
  if (int_sys === 1'b1 && sys_d !== 1'b1) sys_rise_cyc = cyc;
  ip_d <= int_pin32; evt_d2 <= evt_pin32; pr_d <= pin_req; cr_d <= cap_req; or_d <= out_req; sys_d <= int_sys;
end
always @(posedge int_wake) wake_rise_t = $realtime;
task automatic evt_clear_counts;
  integer i;
  begin for (i = 0; i < 32; i = i + 1) begin evt_cnt[i] = 0; evt_rise_cyc[i] = -1; ip_rise_cyc[i] = -1; ip_rise_t[i] = -1; end end
endtask

// pin-event latency window of PERF-001 / 10.3 cycle table, in ns, from a pad change
// to the rise of o_int_pin: (SYNC+2) AON (synchronizer + glitch filter, MFN-01),
// SYNC APB (CDC-003) + 3 APB (evt, raw, o_int_pin), each crossing +-1 cycle of phase,
// plus the metastability-model allowance msync_extra per crossing.
function automatic real lat_lo(input integer dummy);
  begin lat_lo = (SYNC + 1) * T_AON + (SYNC + 2) * T_APB; end
endfunction
function automatic real lat_hi(input integer dummy);
  begin lat_hi = (SYNC + 3 + msync_extra) * T_AON + (SYNC + 5 + msync_extra) * T_APB; end
endfunction

task automatic wait_ip(input integer p, input integer maxc, output ok);
  integer t;
  begin
    t = 0;
    while (int_pin[p] !== 1'b1 && t < maxc) begin @(posedge clk_apb); t = t + 1; end
    ok = (int_pin[p] === 1'b1);
  end
endtask
task automatic settle;      // pin event path settles: AON filter + crossing + detect
  begin #((SYNC + 4 + msync_extra) * T_AON + (SYNC + 8 + msync_extra) * T_APB); @(posedge clk_apb); end
endtask

