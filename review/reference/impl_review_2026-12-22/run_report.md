# Run report — GPIO implementation review 2026-12-22 / Báo cáo chạy review

## What was reviewed / Phạm vi

- Specification: `spec/GPIO_HDS_legacy_v2.7.docx` (V2.7, 2026-11-25), converted to Markdown with a standard-library script (no pandoc or python-docx on this machine).
- RTL: the 6 files of `rtl/filelist.f`, read in full; git `d0f5880`.
- Companion files: the four earlier review reports in `review/`, `research/gpio_dma_feature_research_report.md`, `verification/docs/verification_report_2026-11-25.md`, the requirement list and vplan, the directed testbench list.
- Scripts run (Python 3.11.18): `vlsit_spec_inventory.py`, `vlsit_rtl_inventory.py`, `vlsit_crosscheck.py` (22/22 ports, 0 mismatch), `vlsit_artifact_scan.py`, `vlsit_rtl_deep_check.py`, `vlsit_scorecard.py` (2.95, Conditional), `vlsit_report_check.py` (PASS), `vlsit_review_report.py check` (PASS), `vlsit_review_gate.py metrics` (`RESULT: PASS, 19 finding(s)`), `sample` (2 of 19), `group` (8 groups).
- Nothing in the design, the specification or the existing logs was modified.

## Deep check triage / Phân loại kết quả deep check

| Deep check finding | Verdict |
|---|---|
| DEEP-06 `reg_pready`, `reg_rdata` driven by 2 always blocks (`m_gpio_csr.sv:488`, `:1070`) | false positive: the two drivers are in the two exclusive branches of one `generate if` |
| DEEP-04 `always_ff` without reset (`m_lib_dff_rising_edge_async_reset_n.sv:33`) | false positive: the reset is in the sensitivity list; the script is confused by the `ifdef` |
| DEEP-08 resets without an internal synchronizer (6 hits) | by design: §6.2 assigns reset-release synchronization to the SoC; recorded under F-017 (DFT) and the RDC part of F-003 |

## Audit of the review (R-028) / Tự kiểm tra review

| Sampled finding | Severity | Verdict | Result | Check |
|---|---|---|---|---|
| F-009 | Medium | fix HAS | tp | Hand trace of `m_gpio_wrap.sv:438-446` confirms duplicate or skipped write |
| F-003 | High | fix HAS | tp | No lint, CDC, RDC or synthesis log anywhere in 024_GPIO |

False-positive rate 0 / 2; false-negative rate not measurable (no reference review). All 19 findings and 6 potential bugs were traced in depth; the largest root-cause group has 5 members, below the limit of ten (R-029), so nothing is aggregated.

## Gate / Cổng chất lượng

`RESULT: PASS, 19 finding(s)`: Critical 0, High 4, Medium 10, Low 5; waivers 3/10 (F-014, F-018, F-019, each with owner "design owner (to be named)" and the invalidation "the specification changes the documented rule, or the product needs the feature"); 19 rows `Pending`. Gate verdict mapping: specification and evidence actions use `fix HAS`, the SDC action `fix SDC`, the sign-off cell connection `fix RTL`.

## Proposed additional tests — waiting for approval (R-024) / Kế hoạch test bổ sung — chờ phê duyệt

None of these was run. Tools available locally: OSS CAD Suite 2026-12-20 (Verilator, Icarus, Yosys, SymbiYosys) under `C:\AIUsage\shared\eda`. All runs would use copies in `C:\AIUsage\sessions\2026-12-22_gpio-impl-review\`; the RTL stays untouched.

| # | Test | Tool | Stimulus | What it proves |
|---|---|---|---|---|
| T1 | Lint of the current RTL | Verilator `--lint-only -Wall`, Yosys `read -sv` | top `m_gpio_wrap` | compile and lint status for F-003 |
| T2 | Generic synthesis | Yosys `synth -flatten` | same | latch check, flop and cell count (proxy area for F-019) |
| T3 | OSC faster than PCLK | Icarus, directed testbench | OSC 100 MHz, PCLK 50 MHz, 1000 pad pulses of 2, 3, 4 OSC periods, CNT_EN = 1 | confirms or refutes PB-01 (counted vs applied) |
| T4 | DLY rewrite during capture | Icarus, directed | EN = 1, one strobe event, DLY 0 to 2 and 2 to 0 at each pipeline position | confirms PB-02 (FIFO count +2 or +0) |
| T5 | EN cleared with request high | Icarus, directed | one entry, request high, EN = 0, then acknowledge | shows PB-03 (request falls without ack, DMA receives 0) |
| T6 | Narrow strobe phases | Icarus, directed | low phase of G swept 0.5 to 2 PCLK periods at random phase; 0.3-period glitch | confirms PB-04 (pixels written vs strobe edges) |

Approval needed: run T1 to T6 as listed, a subset, or none.
