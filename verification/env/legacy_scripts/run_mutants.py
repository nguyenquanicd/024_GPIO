#!/usr/bin/env python3
"""Mutation runner for the GPIO verification plan (plan section 5.6, R-204, R-128).

Purpose : apply one realistic fault at a time to a copy of the RTL, run the simulation tests, and report which test
          kills each mutant. A surviving mutant is a checker or stimulus gap (or an equivalent mutant to be reviewed).
Usage   : python run_mutants.py --rtl <rtl dir> --regs <regs.json> --run-id <id> [--only M01,M02]
Inputs  : original RTL directory; the mutant table below (file, old text, new text; each old text must be unique).
Outputs : sim/mutants/<id>/<mutant>/ (RTL copy), sim/runs/<run-id>/mutation_report.json and a table on stdout.
Exit    : 0 every mutant killed, 1 at least one survivor, 2 bad input.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))           # verification/scripts
VER = os.path.abspath(os.path.join(HERE, '..', '..'))        # verification
IP = os.path.abspath(os.path.join(VER, '..'))                # the IP folder
SIM = os.path.join(VER, 'sim')                               # run outputs: verification/sim/runs, verification/sim/mutants

M = [
    ('MA01', 'APB: byte strobe ignored', 'm_legacy_gpio_csr.sv', "{8{reg_wstrb[gen_lane]}}", "{8{1'b1}}"),
    ('MA02', 'APB: PSLVERR driven on a read', 'm_legacy_gpio_csr.sv', "assign o_apb_pslverr = reg_slverr;", "assign o_apb_pslverr = reg_slverr | w_rd_en;"),
    ('MA03', 'APB: PREADY one cycle early (no wait state)', 'm_legacy_gpio_csr.sv', "assign o_apb_pready = reg_pready;", "assign o_apb_pready = w_pready_nxt;"),
    ('MA04', 'Register: GPIO_OUT reset value 1', 'm_legacy_gpio_csr.sv', "reg_gpio_out_out <= 8'h0;", "reg_gpio_out_out <= 8'h1;"),
    ('MA05', 'Register: unmapped read returns ones', 'm_legacy_gpio_csr.sv', "        w_rdata_nxt = '0;\n      end\n    endcase", "        w_rdata_nxt = 32'hFFFFFFFF;\n      end\n    endcase"),
    ('MA06', 'Register: SYNC_EN reset value 0', 'm_legacy_gpio_csr.sv', "reg_gpio_ctl_sync_en <= 8'hff;", "reg_gpio_ctl_sync_en <= 8'h00;"),
    ('MA07', 'Register: version minor not 1', 'm_legacy_gpio_wrap.sv', ".i_gpio_version_minor(16'h0001),", ".i_gpio_version_minor(16'h0000),"),
    ('MA08', 'Pad: output enable follows OUT (swapped)', 'm_legacy_gpio_csr.sv', "assign o_gpio_oe_en = reg_gpio_oe_en;", "assign o_gpio_oe_en = reg_gpio_out_out;"),
    ('MC01', 'Capture: DLY ignored', 'm_legacy_gpio_wrap.sv', "reg_gpio_cap_wr_pipe[w_gpio_cap_ctl_dly]", "reg_gpio_cap_wr_pipe[0]"),
    ('MC02', 'Capture: DLY off by one', 'm_legacy_gpio_wrap.sv', "reg_gpio_cap_wr_pipe[w_gpio_cap_ctl_dly]", "reg_gpio_cap_wr_pipe[w_gpio_cap_ctl_dly ^ 2'b01]"),
    ('MC03', 'FIFO: a push into a full FIFO overwrites', 'm_legacy_gpio_wrap.sv', "assign w_gpio_cap_push = w_gpio_cap_wr & ~w_gpio_cap_full;", "assign w_gpio_cap_push = w_gpio_cap_wr;"),
    ('MC04', 'FIFO: depth 3 (full at 3 entries)', 'm_legacy_gpio_wrap.sv', "assign w_gpio_cap_full = (reg_gpio_cap_wptr[1:0] == reg_gpio_cap_rptr[1:0]) & (reg_gpio_cap_wptr[2] != reg_gpio_cap_rptr[2]);", "assign w_gpio_cap_full = ((reg_gpio_cap_wptr - reg_gpio_cap_rptr) >= 3'd3);"),
    ('MC05', 'FIFO: overrun flag never set', 'm_legacy_gpio_wrap.sv', "assign w_gpio_cap_ovr_we = w_gpio_cap_wr & w_gpio_cap_full;", "assign w_gpio_cap_ovr_we = 1'b0;"),
    ('MC06', 'FIFO: head not zero when empty', 'm_legacy_gpio_wrap.sv', "w_gpio_cap_empty ? 8'h00 :", "w_gpio_cap_empty ? 8'hFF :"),
    ('MC07', 'Capture: data taken from the pad instead of GPIO_IN', 'm_legacy_gpio_wrap.sv', "<= w_gpio_in[7:0];", "<= i_gpio_pad_in[7:0];"),
    ('MC08', 'Capture: rising edge instead of falling edge', 'm_legacy_gpio_wrap.sv', "assign w_gpio_cap_fall = reg_gpio_cap_strb_d & ~w_gpio_cap_strb_sync;", "assign w_gpio_cap_fall = ~reg_gpio_cap_strb_d & w_gpio_cap_strb_sync;"),
    ('MC09', 'Capture: no flush of the FIFO when EN = 0', 'm_legacy_gpio_wrap.sv', "end else if (!w_gpio_cap_ctl_en) begin\n      reg_gpio_cap_wptr", "end else if (1'b0) begin\n      reg_gpio_cap_wptr"),
    ('MC10', 'DMA: pop when the acknowledge falls', 'm_legacy_gpio_wrap.sv', "assign w_gpio_dma_pop = reg_gpio_dma_state[0] & i_gpio_dma_ack;", "assign w_gpio_dma_pop = reg_gpio_dma_state[1] & ~i_gpio_dma_ack;"),
    ('MC11', 'DMA: request is a combinational function of the FIFO', 'm_legacy_gpio_wrap.sv', "assign o_gpio_dma_req = reg_gpio_dma_state[0];", "assign o_gpio_dma_req = ~w_gpio_cap_empty;"),
    ('MC12', 'DMA: request never released by the acknowledge', 'm_legacy_gpio_wrap.sv', "        LPARA_DMA_ST_REQ: begin\n          if (i_gpio_dma_ack)", "        LPARA_DMA_ST_REQ: begin\n          if (1'b0)"),
    ('MC13', 'DMA: pop without the acknowledge', 'm_legacy_gpio_wrap.sv', "assign w_gpio_dma_pop = reg_gpio_dma_state[0] & i_gpio_dma_ack;", "assign w_gpio_dma_pop = reg_gpio_dma_state[0];"),
    ('MC14', 'Status: EMPTY flag shows FULL', 'm_legacy_gpio_wrap.sv', ".i_gpio_cap_sts_empty(w_gpio_cap_empty),", ".i_gpio_cap_sts_empty(w_gpio_cap_full),"),
    ('MC15', 'DMA: new request raised without waiting for the acknowledge to fall', 'm_legacy_gpio_wrap.sv', "          if (!i_gpio_dma_ack)\n            reg_gpio_dma_state <= LPARA_DMA_ST_IDLE;", "          reg_gpio_dma_state <= LPARA_DMA_ST_IDLE;"),
    ('MC16', 'Capture: enable ignored for the strobe pipeline', 'm_legacy_gpio_wrap.sv', "assign w_gpio_cap_wr = reg_gpio_cap_wr_pipe[w_gpio_cap_ctl_dly] & w_gpio_cap_ctl_en;", "assign w_gpio_cap_wr = reg_gpio_cap_wr_pipe[w_gpio_cap_ctl_dly];"),
    ('MC17', 'FIFO: entries reordered (read pointer reads the newest)', 'm_legacy_gpio_wrap.sv', "reg_gpio_cap_fifo[reg_gpio_cap_rptr[1:0]];", "reg_gpio_cap_fifo[reg_gpio_cap_wptr[1:0] - 2'd1];"),
    ('MC18', 'Wake output differs from the interrupt output', 'm_legacy_gpio_int.sv', "assign o_gpio_wake_int = |i_gpio_int_in;", "assign o_gpio_wake_int = 1'b0;"),
    ('MC19', 'Input readback gated by the output enable (REQ-GPIO-008)', 'm_legacy_gpio_wrap.sv', "(w_gpio_in[7:0]), // Templated", "(w_gpio_in[7:0] & ~o_gpio_pad_oe[7:0]), // Templated"),
    ('ME01', 'Event: filter accepts every sample (short pulses pass)', 'm_legacy_gpio_misc.sv', "assign w_gpio_di_osc_sync = ~(reg_gpio_di_osc_sync0 ^ reg_gpio_di_osc_sync1);", "assign w_gpio_di_osc_sync = 1'b1;"),
    ('ME02', 'Interrupt: rising and falling modes swapped', 'm_legacy_gpio_misc.sv', "2'b00: w_gpio_int_event = w_event_in_sync;", "2'b00: w_gpio_int_event = w_event_fall;"),
    ('ME03', 'Interrupt: high level mode acts as low level', 'm_legacy_gpio_misc.sv', "2'b10: w_gpio_int_event = w_event_run & reg_event_in_sync1;", "2'b10: w_gpio_int_event = w_event_run & ~reg_event_in_sync1;"),
    ('ME04', 'Counter: CNT_FALL ignored', 'm_legacy_gpio_misc.sv', "(i_gpio_cnt_fall ? w_event_fall : w_event_in_sync);", "w_event_in_sync;"),
    ('ME05', 'Counter: counts without CNT_EN', 'm_legacy_gpio_misc.sv', "assign w_gpio_count_event = i_gpio_cnt_en &", "assign w_gpio_count_event = 1'b1 &"),
    ('ME06', 'Reset: OSC-only reset event hold removed (BUG-002 back)', 'm_legacy_gpio_misc.sv', "assign w_event_run = reg_event_vld_sync0 & reg_event_vld_sync1 & reg_event_vld_sync2;", "assign w_event_run = 1'b1;"),
    ('ME07', 'GPIO_IN: SYNC_EN select inverted', 'm_legacy_gpio_misc.sv', "o_gpio_in <= i_gpio_ctl_sync_en ? reg_gpio_di_sync : i_gpio_pad_di;", "o_gpio_in <= i_gpio_ctl_sync_en ? i_gpio_pad_di : reg_gpio_di_sync;"),
    ('ME08', 'Interrupt: INT_STA ignores INT_EN', 'm_legacy_gpio_misc.sv', "assign o_gpio_int_sta = i_gpio_raw_int & i_gpio_int_en;", "assign o_gpio_int_sta = i_gpio_raw_int;"),
    ('ME09', 'Interrupt: injection does not set RAW_INT', 'm_legacy_gpio_misc.sv', "assign o_gpio_raw_int_we    = w_gpio_int_event | i_gpio_int_inj;", "assign o_gpio_raw_int_we    = w_gpio_int_event;"),
    ('ME10', 'Interrupt: output not masked by INT_EN', 'm_legacy_gpio_misc.sv', "o_gpio_interrupt <= i_gpio_raw_int & i_gpio_int_en;", "o_gpio_interrupt <= i_gpio_raw_int;"),
    ('ME11', 'Reset: warm-up of the OSC valid flag removed', 'm_legacy_gpio_misc.sv', "else if (w_gpio_di_osc_sync & reg_event_warm[2])", "else if (w_gpio_di_osc_sync)"),
    ('ME12', 'Counter: software clear wins over the count event (wrapper hw write disabled)', 'm_legacy_gpio_wrap.sv', ".i_hw_we_gpio_edge_count_0_count(w_gpio_count_event[0]),", ".i_hw_we_gpio_edge_count_0_count(1'b0),"),
    # ---- audit mutants of 2026-11-24 (review/GPIO_testcase_audit_2026-11-24.md): realistic bugs aimed at weak checks
    ('AU1', 'Read of GPIO_CAP_DATA pops the FIFO (read side effect)', 'm_legacy_gpio_wrap.sv',
     "assign w_gpio_dma_pop = reg_gpio_dma_state[0] & i_gpio_dma_ack;",
     "assign w_gpio_dma_pop = (reg_gpio_dma_state[0] & i_gpio_dma_ack) | (i_gpio_apb_psel & i_gpio_apb_penable & ~i_gpio_apb_pwrite & (i_gpio_apb_paddr == 16'h0044) & o_gpio_apb_pready);"),
    ('AU2', 'Count events one PCLK later (counter path only)', 'm_legacy_gpio_misc.sv',
     "    assign o_gpio_count_event = w_gpio_count_event;",
     "    logic reg_m_ce;\n    always_ff @(posedge i_bus_clk or negedge i_bus_rstn) if (!i_bus_rstn) reg_m_ce <= 1'b0; else reg_m_ce <= w_gpio_count_event;\n    assign o_gpio_count_event = reg_m_ce;"),
    ('AU2B', 'Interrupt events one PCLK later (RAW_INT set path)', 'm_legacy_gpio_misc.sv',
     "    assign o_gpio_raw_int_we    = w_gpio_int_event | i_gpio_int_inj;\n    assign o_gpio_raw_int_wdata = w_gpio_int_event | i_gpio_int_inj;",
     "    logic reg_m_ie;\n    always_ff @(posedge i_bus_clk or negedge i_bus_rstn) if (!i_bus_rstn) reg_m_ie <= 1'b0; else reg_m_ie <= w_gpio_int_event;\n    assign o_gpio_raw_int_we    = reg_m_ie | i_gpio_int_inj;\n    assign o_gpio_raw_int_wdata = reg_m_ie | i_gpio_int_inj;"),
    ('AU3', 'Count event lost in the cycle after a counter clear', 'm_legacy_gpio_csr.sv',
     "  assign w_gpio_edge_count_0_count_nxt = (i_hw_we_gpio_edge_count_0_count) ?",
     "  logic reg_m_we0;\n  always_ff @(posedge w_clk_reg, negedge w_rst_n_reg) begin : p_ff_m_we0\n    if (!w_rst_n_reg) reg_m_we0 <= 1'b0; else reg_m_we0 <= w_we_gpio_edge_count_0 & (|reg_wmask[31:0]);\n  end\n  assign w_gpio_edge_count_0_count_nxt = (i_hw_we_gpio_edge_count_0_count & ~reg_m_we0) ?"),
    ('AU4', 'Software W1C wins over hardware set of RAW_INT[0]', 'm_legacy_gpio_csr.sv',
     "  assign w_gpio_raw_int_intr0_nxt = (i_hw_we_gpio_raw_int_intr0) ? i_hw_wdata_gpio_raw_int_intr0",
     "  assign w_gpio_raw_int_intr0_nxt = (w_we_gpio_raw_int & reg_wmask[0] & reg_wdata[0]) ? 1'b0 : (i_hw_we_gpio_raw_int_intr0) ? i_hw_wdata_gpio_raw_int_intr0"),
    ('AU5', 'Software W1C wins over hardware set of OVR', 'm_legacy_gpio_csr.sv',
     "  assign w_gpio_cap_sts_ovr_nxt = (i_hw_we_gpio_cap_sts_ovr) ? i_hw_wdata_gpio_cap_sts_ovr",
     "  assign w_gpio_cap_sts_ovr_nxt = (w_we_gpio_cap_sts & reg_wmask[1] & reg_wdata[1]) ? 1'b0 : (i_hw_we_gpio_cap_sts_ovr) ? i_hw_wdata_gpio_cap_sts_ovr"),
    ('AU6', 'Register decode uses PADDR[8:0] only (address aliasing)', 'm_legacy_gpio_csr.sv',
     "      reg_addr <= i_apb_paddr;", "      reg_addr <= i_apb_paddr & 16'h01FF;"),
    ('AU7', 'Counter W1C clears only byte 0', 'm_legacy_gpio_csr.sv',
     "(reg_gpio_edge_count_0_count & ~(reg_wdata[31:0] & reg_wmask[31:0]))",
     "(reg_gpio_edge_count_0_count & ~({24'h0, reg_wdata[7:0] & reg_wmask[7:0]}))"),
    ('AU8', 'DMA request also high in WAIT_LOW', 'm_legacy_gpio_wrap.sv',
     "  assign o_gpio_dma_req = reg_gpio_dma_state[0];", "  assign o_gpio_dma_req = (reg_gpio_dma_state != LPARA_DMA_ST_IDLE);"),
    ('AU9', 'Counter saturates at 0xFFFF_FFFF instead of wrapping (simulation cannot reach it; see formal props_cnt_wrap)', 'm_legacy_gpio_wrap.sv',
     "(w_gpio_edge_count[32*0 +: 32] + 32'd1), // Templated",
     "((&w_gpio_edge_count[32*0 +: 32]) ? w_gpio_edge_count[32*0 +: 32] : w_gpio_edge_count[32*0 +: 32] + 32'd1), // Templated"),
]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--rtl', required=True)
    ap.add_argument('--regs', required=True)
    ap.add_argument('--run-id', required=True)
    ap.add_argument('--only', default='')
    ap.add_argument('--seeds', type=int, default=1)
    ap.add_argument('--baseline-results', default='', help='results.json of the original RTL; tests that already fail there do not count as kills')
    a = ap.parse_args()
    only = [x for x in a.only.split(',') if x]
    base_fail = set()
    if a.baseline_results:
        base_fail = set(t['test'] for t in json.load(open(a.baseline_results))['tests'] if t['status'] != 'pass')
    rows = []
    base = os.path.join(SIM, 'mutants', a.run_id)
    for mid, desc, fname, old, new in M:
        if only and mid not in only:
            continue
        d = os.path.join(base, mid)
        if os.path.exists(d):
            shutil.rmtree(d)
        shutil.copytree(a.rtl, d)
        p = os.path.join(d, fname)
        s = open(p, encoding='utf-8', newline='').read()
        n = s.count(old)
        if n < 1:
            rows.append({'id': mid, 'desc': desc, 'status': 'not_applied', 'killed_by': [], 'note': 'pattern not found'})
            continue
        open(p, 'w', encoding='utf-8', newline='').write(s.replace(old, new))
        rid = '%s_%s' % (a.run_id, mid)
        r = subprocess.run([sys.executable, '-I', os.path.join(HERE, 'run_sim.py'), '--rtl', d, '--regs', a.regs, '--run-id', rid, '--all',
                            '--seeds', str(a.seeds), '--out-root', os.path.join(SIM, 'runs', a.run_id + '_mutants')], capture_output=True, text=True)
        res_file = os.path.join(SIM, 'runs', a.run_id + '_mutants', rid, 'results.json')
        killed = []
        if os.path.exists(res_file):
            killed = [t['test'] for t in json.load(open(res_file))['tests'] if t['status'] != 'pass' and t['test'] not in base_fail]
        elif 'COMPILE ERROR' in r.stdout:
            killed = ['(compile error)']
        rows.append({'id': mid, 'desc': desc, 'status': 'killed' if killed else 'survived', 'killed_by': killed, 'applied_count': n})
    out = os.path.join(SIM, 'runs', a.run_id + '_mutation_report.json')
    json.dump(rows, open(out, 'w'), indent=1)
    kill = sum(1 for r in rows if r['status'] == 'killed')
    for r in rows:
        print('%-5s %-70s %-9s %s' % (r['id'], r['desc'][:70], r['status'], ','.join(r['killed_by'])[:100]))
    print('MUTATION: %d of %d killed (%.0f %%); not applied: %d' % (kill, len(rows), 100.0 * kill / max(1, len(rows)), sum(1 for r in rows if r['status'] == 'not_applied')))
    return 0 if all(r['status'] == 'killed' for r in rows) else 1


if __name__ == '__main__':
    sys.exit(main())
