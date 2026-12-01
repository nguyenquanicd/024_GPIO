"""Audit mutants for the GPIO test review (2026-11-24). Each mutant is a plausible RTL bug aimed at a suspected weak check.
Applies each mutant to a copy of rtl/ and runs the full legacy suite (39 tests, 2 seeds) in the temporary tree."""
import os, re, shutil, subprocess, sys, json
T = r'C:\Users\PC\AppData\Local\Temp\gpio_audit\tree'
PY = sys.executable
RTL = r'C:/HQuan/102_MyGithub/VLSIT_OPEN_IP_CORE/024_GPIO/rtl'
PROJ = r'C:/HQuan/102_MyGithub/VLSIT_OPEN_IP_CORE/024_GPIO/verification'

M = {
 'AU1_capdata_read_pops': ('m_legacy_gpio_wrap.sv',
    "assign w_gpio_dma_pop = reg_gpio_dma_state[0] & i_gpio_dma_ack;",
    "assign w_gpio_dma_pop = (reg_gpio_dma_state[0] & i_gpio_dma_ack) | (i_gpio_apb_psel & i_gpio_apb_penable & ~i_gpio_apb_pwrite & (i_gpio_apb_paddr == 16'h0044) & o_gpio_apb_pready);"),
 'AU2_event_one_cycle_later': ('m_legacy_gpio_misc.sv',
    "    assign o_gpio_count_event = w_gpio_count_event;",
    "    logic reg_m_ie, reg_m_ce;\n    always_ff @(posedge i_bus_clk or negedge i_bus_rstn) begin\n        if (!i_bus_rstn) begin reg_m_ie <= 1'b0; reg_m_ce <= 1'b0; end\n        else begin reg_m_ie <= w_gpio_int_event; reg_m_ce <= w_gpio_count_event; end\n    end\n    assign o_gpio_count_event = reg_m_ce;"),
 'AU3_count_lost_after_clear': ('m_legacy_gpio_csr.sv',
    "  assign w_gpio_edge_count_0_count_nxt = (i_hw_we_gpio_edge_count_0_count) ?",
    "  logic reg_m_we0;\n  always_ff @(posedge w_clk_reg, negedge w_rst_n_reg) begin : p_ff_m_we0\n    if (!w_rst_n_reg) reg_m_we0 <= 1'b0; else reg_m_we0 <= w_we_gpio_edge_count_0 & (|reg_wmask[31:0]);\n  end\n  assign w_gpio_edge_count_0_count_nxt = (i_hw_we_gpio_edge_count_0_count & ~reg_m_we0) ?"),
 'AU4_rawint_clear_wins': ('m_legacy_gpio_csr.sv',
    "  assign w_gpio_raw_int_intr0_nxt = (i_hw_we_gpio_raw_int_intr0) ? i_hw_wdata_gpio_raw_int_intr0",
    "  assign w_gpio_raw_int_intr0_nxt = (w_we_gpio_raw_int & reg_wmask[0] & reg_wdata[0]) ? 1'b0 : (i_hw_we_gpio_raw_int_intr0) ? i_hw_wdata_gpio_raw_int_intr0"),
 'AU5_ovr_clear_wins': ('m_legacy_gpio_csr.sv',
    "  assign w_gpio_cap_sts_ovr_nxt = (i_hw_we_gpio_cap_sts_ovr) ? i_hw_wdata_gpio_cap_sts_ovr",
    "  assign w_gpio_cap_sts_ovr_nxt = (w_we_gpio_cap_sts & reg_wmask[1] & reg_wdata[1]) ? 1'b0 : (i_hw_we_gpio_cap_sts_ovr) ? i_hw_wdata_gpio_cap_sts_ovr"),
 'AU6_address_alias_9bit': ('m_legacy_gpio_csr.sv',
    "      reg_addr <= i_apb_paddr;",
    "      reg_addr <= i_apb_paddr & 16'h01FF;"),
 'AU7_count_clear_low_byte_only': ('m_legacy_gpio_csr.sv',
    "(reg_gpio_edge_count_0_count & ~(reg_wdata[31:0] & reg_wmask[31:0]))",
    "(reg_gpio_edge_count_0_count & ~({24'h0, reg_wdata[7:0] & reg_wmask[7:0]}))"),
 'AU8_req_high_in_wait_low': ('m_legacy_gpio_wrap.sv',
    "  assign o_gpio_dma_req = reg_gpio_dma_state[0];",
    "  assign o_gpio_dma_req = (reg_gpio_dma_state != LPARA_DMA_ST_IDLE);"),
 'AU9_counter_wrap_saturates': ('m_legacy_gpio_wrap.sv',
    "(w_gpio_edge_count[32*0 +: 32] + 32'd1), // Templated",
    "((&w_gpio_edge_count[32*0 +: 32]) ? w_gpio_edge_count[32*0 +: 32] : w_gpio_edge_count[32*0 +: 32] + 32'd1), // Templated"),
}

env = dict(os.environ)
env['PATH'] = r'C:\Tools\oss-cad-suite\bin' + os.pathsep + r'C:\Tools\oss-cad-suite\lib' + os.pathsep + env.get('PATH', '')
summary = {}
for name, (f, old, new) in M.items():
    d = os.path.join(T, 'mut2', name)
    if os.path.exists(d):
        shutil.rmtree(d)
    shutil.copytree(RTL, d)
    p = os.path.join(d, f)
    s = open(p, encoding='utf-8').read()
    if s.count(old) != 1:
        summary[name] = 'NOT APPLIED (pattern count %d)' % s.count(old)
        print(name, summary[name]); continue
    open(p, 'w', encoding='utf-8').write(s.replace(old, new))
    r = subprocess.run([PY, os.path.join(PROJ, 'env', 'legacy_scripts', 'run_sim.py'), '--rtl', d, '--regs', os.path.join(PROJ, 'env', 'regs_description.json'),
                        '--run-id', 'audit2_' + name, '--all', '--seeds', '2', '--out-root', os.path.join(T, 'sim', 'runs')], capture_output=True, text=True, env=env, cwd=T)
    res_p = os.path.join(T, 'sim', 'runs', 'audit2_' + name, 'results.json')
    if not os.path.exists(res_p):
        summary[name] = 'NO RESULTS: ' + (r.stdout + r.stderr)[-300:]
        print(name, summary[name]); continue
    res = json.load(open(res_p))['tests']
    fails = sorted(set(x['test'] for x in res if x['status'] != 'pass'))
    summary[name] = 'KILLED by ' + ', '.join(fails) if fails else 'SURVIVED (all 39 tests pass)'
    print(name, '->', summary[name], flush=True)
json.dump(summary, open(os.path.join(T, 'audit2_summary.json'), 'w'), indent=1)
