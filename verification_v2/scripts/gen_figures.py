#!/usr/bin/env python3
"""gen_figures.py - write figures/dv_env.drawio (two pages) and the matching SVG files
figures/dv_env.svg and figures/dv_tb_structure.svg from one block/edge description.
The SVG files are drawn by this script with the same geometry as the draw.io pages
(draw.io itself is not installed here, so the SVG is not a draw.io export)."""
import html, pathlib

V = pathlib.Path(__file__).resolve().parent.parent
OUT = V / "figures"
OUT.mkdir(exist_ok=True)

ACT = "#dae8fc"   # active (drives the DUT)
PAS = "#d5e8d4"   # passive (observes only)
DUT = "#f8cecc"   # DUT
INT = "#fff2cc"   # reads a DUT-internal signal (probe)
CTL = "#e1d5e7"   # control / bookkeeping

ENV = {
    "name": "Environment",
    "w": 1180, "h": 640,
    "blocks": [
        ("dut", "m_gpio_top (dut)\nCFG-FULL / BASE / MIN1 /\nCAM16 / SAFE16", 470, 220, 220, 120, DUT, "solid"),
        ("bfm", "tb_apb_bfm.svh\nAPB5 requester BFM\n(check-bit injection)", 60, 60, 210, 80, ACT, "solid"),
        ("pad", "pad model (tb_gpio_top.sv)\nopen-drain, pull-up, stuck,\nglitch / bounce drivers", 60, 380, 230, 90, ACT, "solid"),
        ("drv", "tb_drivers.svh\ncap strobe, dout trig,\nsafe req, alt inputs, resets", 60, 230, 230, 90, ACT, "solid"),
        ("dma", "tb_drivers.svh\nDMA responders\ncap / out / pin0 / pin1", 870, 60, 230, 80, ACT, "solid"),
        ("apbchk", "gpio_apb_chk.sv\nAPB-01..APB-30", 470, 40, 220, 60, PAS, "dashed"),
        ("spechk", "gpio_spec_chk.sv\nSVA-001..007, INV-001..004", 870, 230, 230, 70, PAS, "dashed"),
        ("probe", "tb_probes.svh\nw_csr_psel, reg_fifo_cnt,\nreg_safe_hold (DUT internal)", 870, 340, 230, 80, INT, "dashed"),
        ("model", "tb_model.svh\nreference model (OP-001,\nOP-015..018, lock, boot)", 470, 450, 220, 80, PAS, "dashed"),
        ("faults", "tb_faults.svh\n+FAULT output overrides /\nstimulus corruption", 870, 460, 230, 80, CTL, "solid"),
        ("tests", "tests/t_*.svh (14)\n+TEST / +SEED / +VCD", 60, 520, 230, 70, CTL, "solid"),
    ],
    "edges": [
        ("bfm", "dut", "APB5 + check bits"),
        ("drv", "dut", "i_cap_strb, i_dout_trig,\ni_safe_req, i_alt*"),
        ("pad", "dut", "i_pad_in"),
        ("dut", "pad", "o_pad_out/oe"),
        ("dma", "dut", "i_dma_*_ack"),
        ("dut", "dma", "o_dma_*_req"),
        ("dut", "apbchk", "APB response"),
        ("dut", "spechk", "pads, irq, evt, DMA"),
        ("probe", "spechk", "probes"),
        ("bfm", "model", "OKAY accesses"),
        ("model", "spechk", "expected pads"),
        ("faults", "spechk", "overridden outputs"),
        ("tests", "bfm", "wr / rd / rd_ck"),
    ],
}
TBS = {
    "name": "Testbench structure",
    "w": 1180, "h": 600,
    "blocks": [
        ("top", "tb_gpio_top (tb_gpio_top.sv)", 40, 30, 1100, 50, CTL, "solid"),
        ("clk", "clocks clk_apb / clk_aon\n+APB_PERIOD_PS +AON_PERIOD_PS\napb_run / aon_run", 40, 110, 250, 90, ACT, "solid"),
        ("rst", "reset_dut() (tb_drivers.svh)\nAPB / AON resets", 40, 220, 250, 70, ACT, "solid"),
        ("inc", "includes: gpio_regmap.svh, tb_common.svh,\ntb_model.svh, tb_apb_bfm.svh, tb_drivers.svh,\ntb_faults.svh, tb_probes.svh", 330, 110, 400, 90, CTL, "solid"),
        ("dut", "dut: m_gpio_top #(P_*)", 330, 230, 400, 60, DUT, "solid"),
        ("ov", "output override wires (f_* masks)", 330, 310, 400, 50, CTL, "solid"),
        ("chk1", "u_apb_chk: gpio_apb_chk", 770, 110, 370, 60, PAS, "dashed"),
        ("chk2", "u_spec_chk: gpio_spec_chk", 770, 190, 370, 60, PAS, "dashed"),
        ("tl", "test layer: tests/t_*.svh tasks\ndispatcher case (tname) -> tb_finish()", 330, 400, 400, 70, CTL, "solid"),
        ("wd", "watchdog +WATCHDOG_NS\nverdict line (tb_common.svh)", 770, 400, 370, 70, PAS, "dashed"),
        ("run", "scripts/run_tb.py + filelist_tb.f\n(build, run, regress, faults)", 40, 400, 250, 70, CTL, "solid"),
    ],
    "edges": [
        ("clk", "dut", "i_clk_apb, i_clk_aon"),
        ("rst", "dut", "i_rst_n_*"),
        ("dut", "ov", "dut_* outputs"),
        ("ov", "chk2", "pad_*, int_*"),
        ("dut", "chk1", "APB"),
        ("tl", "inc", "API calls"),
        ("tl", "wd", "end of test"),
        ("run", "tl", "+TEST +SEED"),
    ],
}


def center(b):
    _, _, x, y, w, h, _, _ = b
    return x + w / 2, y + h / 2


def edge_pts(a, b):
    ax, ay = center(a); bx, by = center(b)
    def clip(blk, cx, cy, tx, ty):
        _, _, x, y, w, h, _, _ = blk
        dx, dy = tx - cx, ty - cy
        if dx == 0 and dy == 0:
            return cx, cy
        sx = (w / 2) / abs(dx) if dx else 1e9
        sy = (h / 2) / abs(dy) if dy else 1e9
        s = min(sx, sy)
        return cx + dx * s, cy + dy * s
    return clip(a, ax, ay, bx, by) + clip(b, bx, by, ax, ay)


def svg(fig, legend=True):
    b = {blk[0]: blk for blk in fig["blocks"]}
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{fig["w"]}" height="{fig["h"] + 90}" font-family="Arial" font-size="12">',
         '<defs><marker id="a" markerWidth="10" markerHeight="8" refX="9" refY="4" orient="auto"><path d="M0,0 L10,4 L0,8 z" fill="#333"/></marker></defs>',
         '<rect width="100%" height="100%" fill="white"/>']
    for s, t, lab in fig["edges"]:
        x1, y1, x2, y2 = edge_pts(b[s], b[t])
        o.append(f'<line x1="{x1:.0f}" y1="{y1:.0f}" x2="{x2:.0f}" y2="{y2:.0f}" stroke="#333" stroke-width="1.4" marker-end="url(#a)"/>')
        for i, ln in enumerate(lab.split("\n")):
            o.append(f'<text x="{(x1 + x2) / 2:.0f}" y="{(y1 + y2) / 2 - 4 + 13 * i:.0f}" text-anchor="middle" fill="#7a1f1f" font-size="11">{html.escape(ln)}</text>')
    for key, lab, x, y, w, h, col, style in fig["blocks"]:
        dash = ' stroke-dasharray="6,4"' if style == "dashed" else ""
        o.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="6" fill="{col}" stroke="#333"{dash}/>')
        lines = lab.split("\n")
        y0 = y + h / 2 - 7 * (len(lines) - 1) + 4
        for i, ln in enumerate(lines):
            o.append(f'<text x="{x + w / 2}" y="{y0 + 14 * i:.0f}" text-anchor="middle">{html.escape(ln)}</text>')
    if legend:
        ly = fig["h"] + 10
        items = [(ACT, "solid", "active: drives the DUT"), (PAS, "dashed", "passive: observes only"),
                 (INT, "dashed", "reads a DUT-internal signal"), (DUT, "solid", "DUT"), (CTL, "solid", "control / test layer")]
        o.append(f'<text x="20" y="{ly + 12}" font-weight="bold">Legend</text>')
        for i, (c, st, t) in enumerate(items):
            x = 80 + i * 220
            dash = ' stroke-dasharray="6,4"' if st == "dashed" else ""
            o.append(f'<rect x="{x}" y="{ly}" width="30" height="16" fill="{c}" stroke="#333"{dash}/>')
            o.append(f'<text x="{x + 36}" y="{ly + 12}">{html.escape(t)}</text>')
        o.append(f'<text x="20" y="{ly + 40}">Arrows: signal or call direction; labels name the interface or signal group.</text>')
    o.append("</svg>")
    return "\n".join(o)


def drawio_page(fig, pid):
    cells = ['<mxCell id="0"/>', '<mxCell id="1" parent="0"/>']
    for key, lab, x, y, w, h, col, style in fig["blocks"]:
        dash = "dashed=1;" if style == "dashed" else ""
        cells.append(f'<mxCell id="{pid}_{key}" value="{html.escape(lab).replace(chr(10), "&#xa;")}" '
                     f'style="rounded=1;whiteSpace=wrap;html=0;fillColor={col};{dash}" vertex="1" parent="1">'
                     f'<mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>')
    for i, (s, t, lab) in enumerate(fig["edges"]):
        cells.append(f'<mxCell id="{pid}_e{i}" value="{html.escape(lab).replace(chr(10), "&#xa;")}" '
                     f'style="endArrow=block;html=0;fontColor=#7a1f1f;" edge="1" parent="1" source="{pid}_{s}" target="{pid}_{t}">'
                     f'<mxGeometry relative="1" as="geometry"/></mxCell>')
    ly = fig["h"] + 10
    for i, (c, st, t) in enumerate([(ACT, "", "active: drives the DUT"), (PAS, "dashed=1;", "passive: observes only"),
                                    (INT, "dashed=1;", "reads a DUT-internal signal"), (DUT, "", "DUT"), (CTL, "", "control / test layer")]):
        cells.append(f'<mxCell id="{pid}_lg{i}" value="{t}" style="rounded=0;fillColor={c};{st}" vertex="1" parent="1">'
                     f'<mxGeometry x="{80 + i * 220}" y="{ly}" width="200" height="24" as="geometry"/></mxCell>')
    return (f'<diagram id="{pid}" name="{fig["name"]}"><mxGraphModel dx="1200" dy="700" grid="1" gridSize="10" '
            f'page="1" pageWidth="{fig["w"]}" pageHeight="{fig["h"] + 80}"><root>{"".join(cells)}</root></mxGraphModel></diagram>')


(OUT / "dv_env.drawio").write_text('<mxfile host="gen_figures.py">' + drawio_page(ENV, "env") + drawio_page(TBS, "tbs") + "</mxfile>\n")
(OUT / "dv_env.svg").write_text(svg(ENV))
(OUT / "dv_tb_structure.svg").write_text(svg(TBS))
print("figures written:", ", ".join(p.name for p in sorted(OUT.iterdir())))
