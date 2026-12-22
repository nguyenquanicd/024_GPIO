# Implementation review — GPIO (m_gpio_wrap) / Đánh giá implementation — GPIO

| Field / Trường | Value / Giá trị |
|---|---|
| IP | `m_gpio_wrap` (024_GPIO) |
| Specification reviewed | `spec/GPIO_HDS_legacy_v2.7.docx` (SHA-256 prefix `c29359a7e3c56323`) |
| RTL reviewed | `rtl/filelist.f`, 6 files, git `d0f5880` |
| Revision and date | V2.7, 2026-11-25 |
| Reviewer | Claude (AI flow, `vlsit-ip-impl-review`); no engineer review yet |
| Review date | 2026-12-22 |
| Verdict / Kết luận | **Conditional** (weighted 2.95 / 5, no Blocker) |

Precedence: `rule.md` overrides `SKILL.md`, and `SKILL.md` overrides the files under `reference/` of the review skill. Detailed item-by-item analysis, potential bugs and fix proposals: `review/vlsit_impl_2026-12-22.md`.

## 1. Executive summary / Tóm tắt điều hành

**EN.** The IP is an 8-pin APB4 GPIO with a filtered OSC-domain event path, four interrupt modes, eight 32-bit edge counters and a camera DVP byte capture (4x8 FIFO, 4-phase DMA request). FACT: the RTL matches the specification on every port (22/22) and on every functional statement checked (APB one-wait-state timing, 16-bit decode, W1C with hardware priority, event filter and OSC-only reset hold, counter update cycle, FIFO and DMA request timing of v2.7); no RTL defect against the written specification was found. The verdict is Conditional because the sign-off evidence is missing: no SDC, no current lint, CDC, RDC or synthesis run, and the regression and formal logs that the verification report cites are not in the repository. INFERENCE: four unspecified corners can lose data silently (OSC faster than PCLK, narrow capture strobe phases, a DLY rewrite during capture, an EN clear with the request high). The three actions that matter most: write the SDC and run lint/CDC/RDC/synthesis; commit reproducible regression and formal results; bound the clock ratio and strobe timing in the specification.

**VI.** IP là GPIO 8 chân giao tiếp APB4, có đường event lọc nhiễu trong miền OSC, bốn interrupt mode, tám bộ đếm cạnh 32 bit và chức năng capture byte camera DVP (FIFO 4x8, DMA request 4 pha). FACT: RTL khớp spec ở toàn bộ port (22/22) và mọi phát biểu chức năng đã kiểm tra; không có bug RTL nào vi phạm spec như đang viết. Kết luận Conditional vì thiếu bằng chứng sign-off: không có SDC, không có lint, CDC, RDC, synthesis cho RTL hiện tại, và log regression/formal mà verification report trích dẫn không có trong repo. INFERENCE: bốn tình huống chưa được spec quy định có thể làm mất dữ liệu mà không báo. Ba việc quan trọng nhất: viết SDC và chạy lint/CDC/RDC/synthesis; commit kết quả regression và formal có thể tái lập; bổ sung ràng buộc tỉ lệ clock và timing strobe vào spec.

### 1.1 Top findings / Phát hiện quan trọng nhất

| ID | Severity | Area | Finding (EN) | Phát hiện (VI) | Locator |
|---|---|---|---|---|---|
| F-002 | Major | sdc_timing | FACT No SDC; SDC chapter empty | FACT Không có SDC; chương SDC trống | spec SDC chapter (section 11.2) |
| F-003 | Major | asic_feasibility | FACT No current lint/CDC/RDC/synthesis evidence | FACT Không có bằng chứng lint/CDC/RDC/synthesis hiện hành | `m_gpio_wrap.sv` line 19 |
| F-001 | Major | verification_quality | FACT Cited run logs absent | FACT Log được trích dẫn không có trong repo | report section 2 |
| F-004 | Major | clock_reset_cdc | INFERENCE OSC/PCLK ratio TBD, events can be lost | INFERENCE Tỉ lệ OSC/PCLK chưa xác định, có thể mất event | spec §6.1 |

### 1.2 Findings register / Sổ xác nhận phát hiện

**EN.** One row per finding and per potential bug (rule R-034). The reviewer fills the first five columns and writes `Pending`; the engineer replaces it with `Fix RTL`, `Update document`, `Waive` or `Need more info` and fills Engineer, Date and Resolution.

**VI.** Mỗi phát hiện và mỗi bug tiềm tàng một dòng. Người review điền năm cột đầu và ghi `Pending`; kỹ sư thay bằng quyết định của mình và điền Engineer, Date và Resolution.

| ID | Severity | Title | Evidence | Proposed verdict | Engineer Confirmation | Engineer | Date | Resolution |
|---|---|---|---|---|---|---|---|---|
| F-001 | Major | Cited regression, mutation and formal logs absent | verification_report_2026-11-25.md §2 | fix | Pending |  |  |  |
| F-002 | Major | No SDC; SDC chapter empty | spec section 11.2 | fix | Pending |  |  |  |
| F-003 | Major | No current lint, CDC, RDC, synthesis evidence | m_gpio_wrap.sv:19 | fix | Pending |  |  |  |
| F-004 | Major | OSC/PCLK ratio and event rate unspecified | spec §6.1; m_gpio_misc.sv:107 | fix | Pending |  |  |  |
| F-005 | Minor | §6.5 mode table contradicts §6.3 and RTL | m_gpio_misc.sv:176 | fix | Pending |  |  |  |
| F-006 | Minor | Synchronizer list incomplete in §11.1 | m_gpio_misc.sv:147 | fix | Pending |  |  |  |
| F-007 | Minor | §6.2 "all registers reset to 0" | m_gpio_csr.sv:588 | fix | Pending |  |  |  |
| F-008 | Minor | Broken references and copied fragments | spec §2, §5, §10, App. A/B | fix | Pending |  |  |  |
| F-009 | Minor | No rule for DLY change during capture | m_gpio_wrap.sv:446 | fix | Pending |  |  |  |
| F-010 | Minor | No abort contract for EN clear with request high | m_gpio_wrap.sv:482 | fix | Pending |  |  |  |
| F-011 | Minor | Strobe minimum phase width unspecified | m_gpio_wrap.sv:417 | fix | Pending |  |  |  |
| F-012 | Minor | Sign-off cell reset polarity unconfirmed | m_lib_dff_rising_edge_async_reset_n.sv:29 | fix | Pending |  |  |  |
| F-013 | Observation | Counter clear can be lost (specified) | m_gpio_csr.sv:852 | fix | Pending |  |  |  |
| F-014 | Observation | Full FIFO drops write despite same-cycle pop (specified) | m_gpio_wrap.sv:451 | waive | Pending |  |  |  |
| F-015 | Minor | Verification independence and closure missing | verification_report_2026-11-25.md §4 | fix | Pending |  |  |  |
| F-016 | Observation | PCLK-only reset unspecified | m_gpio_misc.sv:168 | fix | Pending |  |  |  |
| F-017 | Minor | No DFT statement | m_gpio_misc.sv:96 | fix | Pending |  |  |  |
| F-018 | Observation | No error response, access control, set/clear (documented) | m_gpio_wrap.sv:176 | waive | Pending |  |  |  |
| F-019 | Observation | No current area figure | review 2026-11-21 §1 | waive | Pending |  |  |  |
| PB-01 | Major | Event lost when OSC is faster than PCLK | m_gpio_misc.sv:107 | fix | Pending |  |  |  |
| PB-02 | Minor | DLY rewrite duplicates or drops a pixel | m_gpio_wrap.sv:446 | fix | Pending |  |  |  |
| PB-03 | Minor | EN clear withdraws request without ack | m_gpio_wrap.sv:482 | fix | Pending |  |  |  |
| PB-04 | Minor | Narrow strobe phases lose or add pixels | m_gpio_wrap.sv:417 | fix | Pending |  |  |  |
| PB-05 | Observation | Full FIFO drop with same-cycle pop | m_gpio_wrap.sv:451 | waive | Pending |  |  |  |
| PB-06 | Observation | Counter clear lost on same-cycle count | m_gpio_csr.sv:852 | fix | Pending |  |  |  |

## 2. Scorecard / Bảng điểm

**EN.** Table rendered by `vlsit_scorecard.py` from `scorecard.json`.

**VI.** Bảng do `vlsit_scorecard.py` tính từ `scorecard.json`.

| Area | Weight | Score | Justification |
|---|---:|---:|---|
| application_fit | 1.0 | 4 | 8-pin APB GPIO with filtered interrupts, edge counters and DVP byte capture; strobe timing limits missing (F-011). |
| features | 1.0 | 4 | Every listed feature implemented; unsupported list explicit. |
| functions | 1.5 | 4 | Cycle behaviour stated and matched; Minor text contradictions (F-005, F-007, F-009). |
| interfaces | 1.5 | 4 | 22/22 ports; APB4 correct; DMA abort contract missing (F-010). |
| clock_reset_cdc | 1.5 | 3 | Sound synchronizers and OSC-only reset hold; ratio TBD (F-004); no CDC/RDC run. |
| parameters | 1.0 | 4 | No wrapper parameter; async CSR mode tied off; stale local parameter in Table 5-1. |
| data_representation | 0.5 | 4 | Widths, W1C, wrap and FIFO encoding defined. |
| asic_feasibility | 1.5 | 2 | No lint/CDC/RDC/synthesis evidence (F-003); sign-off cell polarity (F-012). |
| sdc_timing | 1.5 | 1 | No SDC (F-002). |
| area_power | 1.0 | 3 | Outdated proxy only (F-019). |
| performance | 1.5 | 3 | Event rate and strobe limits TBD (F-004, F-011). |
| software_ease | 1.0 | 3 | No set/clear; counter clear can be lost (F-013). |
| dft | 1.0 | 2 | No DFT statement (F-017). |
| security_ras | 1.0 | 3 | No PSLVERR/PPROT/access control (F-018). |
| verification_quality | 1.5 | 2 | Run logs absent (F-001); no closure or independent review (F-015). |
| documentation | 0.5 | 2 | Broken references, copied fragments (F-008). |
| integration_effort | 1.0 | 3 | Needs SDC, synchronizer list, OE polarity, clock limits. |
| market_position | 1.0 | 3 | INFERENCE: narrow but has a camera-capture differentiator. |
| **Weighted** | **20.5** | **2.95** | **Verdict: Conditional** |

The two lowest scores are SDC and timing (1: no constraint file exists) and the group ASIC feasibility, DFT, verification quality and documentation (2): the design itself is small and clean, but nothing proves that it lints, crosses domains safely, synthesizes or meets timing in the current revision.

## 3. Application fit / Phù hợp ứng dụng

**EN.** FACT (§1.1, §6.7): the target is a SoC GPIO plus a camera DVP capture where G = PCLK OR NOT HREF strobes D7..D0 into a FIFO read by the SoC DMA. The RTL serves this (capture alignment with SYNC_EN = 1 and DLY 0..3 matches §6.7). The application depends on a strobe whose phases are long enough for a PCLK-domain synchronizer; that limit is not given.

**VI.** FACT: ứng dụng là GPIO của SoC kèm capture camera DVP, strobe G = PCLK OR NOT HREF ghi D7..D0 vào FIFO để DMA đọc. RTL đáp ứng được; nhưng ứng dụng phụ thuộc vào độ rộng pha của strobe so với PCLK, điều spec chưa nêu.

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-011 | Minor | §6.7 Rate; `m_gpio_wrap.sv` line 417-435 | INFERENCE G phases shorter than one PCLK period, or glitches on G, lose or add pixels without any flag (PB-04) | INFERENCE Pha G ngắn hơn một chu kỳ PCLK hoặc glitch trên G làm mất hoặc thừa pixel mà không có cờ báo | State t_high, t_low >= 2 T_pclk and glitch-free G |

## 4. Features / Tính năng

**EN.** FACT: every feature of §2 is present in the RTL: 8 OE/OUT/IN bits, APB4 with PSTRB and one wait state, SYNC_EN per pin (reset 0xFF), OSC-domain filter, four interrupt modes, RAW_INT W1C, INT_EN, INT_INJ, eight 32-bit counters with CNT_EN and CNT_FALL, combined and wake outputs, capture FIFO and DMA request. The unsupported list of §3 matches what is absent. Error response, access control and set/clear registers are absent by decision.

**VI.** FACT: mọi tính năng ở §2 đều có trong RTL, danh sách không hỗ trợ ở §3 khớp với những gì RTL không có. Không có error response, access control, set/clear register là quyết định thiết kế.

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-018 | Observation | §3; `m_gpio_wrap.sv` line 176-177 | FACT No PSLVERR, no PPROT check, no atomic set/clear; documented as unsupported | FACT Không có PSLVERR, không kiểm PPROT, không có set/clear nguyên tử; spec đã ghi là không hỗ trợ | Keep listed; revisit for the next product |

## 5. Functions and cycle behaviour / Chức năng và hành vi theo chu kỳ

**EN.** FACT: APB timing, read data, decode, W1C priority, event latency (4 OSC + 4 PCLK), counter update cycle, FIFO behaviour and the DMA request timing of v2.7 match the RTL cycle by cycle (items RI-02 to RI-13 of the detailed report). The specification contradicts itself in two places and leaves two capture corners open. Potential bugs (details in `review/vlsit_impl_2026-12-22.md` §3): PB-01 event loss with a fast OSC, PB-02 DLY rewrite, PB-03 EN abort, PB-04 narrow strobe, PB-05 full-FIFO drop with a same-cycle pop, PB-06 lost counter clear.

**VI.** FACT: timing APB, dữ liệu đọc, decode, ưu tiên W1C, độ trễ event, chu kỳ cập nhật bộ đếm, FIFO và timing DMA request khớp RTL từng chu kỳ. Spec tự mâu thuẫn ở hai chỗ và bỏ ngỏ hai góc cạnh của capture. Các bug tiềm tàng PB-01 đến PB-06 được mô tả chi tiết trong báo cáo `vlsit_impl`.

**Potential bugs / Bug tiềm tàng**

| ID | Severity | Confidence | Location | Trigger and effect (EN) | Kịch bản và hậu quả (VI) |
|---|---|---|---|---|---|
| PB-01 | Major | INFERENCE | `m_gpio_misc.sv:107-145` | f_osc > ~1.5 f_pclk: a 2-OSC filtered pulse is missed by the PCLK synchronizer; count and interrupt lost | f_osc > ~1.5 f_pclk: xung 2 chu kỳ OSC bị synchronizer PCLK bỏ sót; mất count và interrupt |
| PB-02 | Minor | FACT | `m_gpio_wrap.sv:438-446` | DLY written while EN = 1 with an event in the pipeline: pixel written twice (DLY up) or never (DLY down) | Ghi DLY khi EN = 1 và có event trong pipeline: pixel ghi hai lần hoặc không ghi |
| PB-03 | Minor | FACT | `m_gpio_wrap.sv:479-503` | EN cleared in state REQ: request falls without acknowledge; DMA may move a 0 byte | Xóa EN ở trạng thái REQ: request hạ khi chưa có acknowledge; DMA có thể chuyển byte 0 |
| PB-04 | Minor | INFERENCE | `m_gpio_wrap.sv:417-435` | G phase shorter than one PCLK period or a glitch: pixel lost or extra pixel, no flag | Pha G ngắn hơn một chu kỳ PCLK hoặc glitch: mất hoặc thừa pixel, không có cờ |
| PB-05 | Observation | FACT | `m_gpio_wrap.sv:449-453` | Write when full and a pop in the same cycle: write dropped, OVR set (specified) | Ghi khi đầy cùng lúc pop: ghi bị bỏ, OVR set (đúng spec) |
| PB-06 | Observation | FACT | `m_gpio_csr.sv:851-853` | W1C of a counter in the cycle of a count: clear lost (specified) | W1C bộ đếm cùng chu kỳ với một count: lệnh clear bị mất (đúng spec) |

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-005 | Minor | §6.5 table; `m_gpio_misc.sv` line 176-190 | FACT The §6.5 table gives `E0 & ~E1`, `E0`; §6.3 and the RTL use `RUN & E1 & ~E2`, `RUN & E1` | FACT Bảng §6.5 ghi `E0 & ~E1`, `E0`; §6.3 và RTL dùng `RUN & E1 & ~E2`, `RUN & E1` | Update the table |
| F-007 | Minor | §6.2; `m_gpio_csr.sv` line 588 | FACT §6.2 says all registers reset to 0; GPIO_CTL resets to 0xFF and CAP_STS reads 0x4 | FACT §6.2 nói mọi thanh ghi reset về 0; GPIO_CTL reset 0xFF, CAP_STS đọc 0x4 | Correct §6.2 |
| F-009 | Minor | §6.7; `m_gpio_wrap.sv` line 446 | FACT A DLY write while EN = 1 duplicates or drops the pixel in flight (PB-02) | FACT Ghi DLY khi EN = 1 làm nhân đôi hoặc mất pixel đang trong pipeline | Rule "change DLY only with EN = 0" |
| F-014 | Observation | §6.7; `m_gpio_wrap.sv` line 451 | FACT A write to a full FIFO is dropped even when the DMA pops in the same cycle (PB-05); compliant | FACT Ghi vào FIFO đầy bị bỏ dù DMA pop cùng chu kỳ; đúng spec | Waive |

## 6. Interfaces and protocol / Giao diện và giao thức

**EN.** FACT: `vlsit_crosscheck.py` reports 22 specification ports, 22 RTL ports, 0 mismatches. APB4 (IHI 0024C) SETUP/ACCESS, PREADY, PSTRB and registered PRDATA are correct. The DMA 4-phase request rises only with the acknowledge low (F-001/F-002 fix of 2026-11-22) and falls on the acknowledge; only the abort path is undefined.

**VI.** FACT: 22 port spec, 22 port RTL, 0 sai khác. APB4 đúng. DMA request 4 pha đúng, chỉ có đường abort là chưa định nghĩa.

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-010 | Minor | §6.7; `m_gpio_wrap.sv` line 482-483 | FACT EN = 0 forces IDLE, so a high request falls without an acknowledge (PB-03) | FACT EN = 0 đưa FSM về IDLE, request đang lên bị hạ mà không có acknowledge | Add the abort contract to §6.7 and §9.4 |

## 7. Clock, reset and CDC / Clock, reset và CDC

**EN.** FACT: two asynchronous clocks; 33 two-flop synchronizers; the OSC-only reset hold (valid flag, RUN, frozen E2) is correct with a one-PCLK-cycle skew margin. The level crossing of the filtered event is correct only if each filtered phase outlasts a PCLK period, which the specification does not guarantee. The PCLK-only reset is not described.

**VI.** FACT: hai clock bất đồng bộ, 33 synchronizer hai flop; cơ chế giữ event khi reset riêng OSC đúng với biên một chu kỳ PCLK. Việc đồng bộ mức event chỉ đúng khi mỗi pha sau lọc dài hơn một chu kỳ PCLK, điều spec chưa đảm bảo. Reset riêng PCLK chưa được mô tả.

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-004 | Major | §6.1; `m_gpio_misc.sv` line 107-145 | INFERENCE With f_osc above about 1.5 x f_pclk a filtered pulse of 2 OSC periods can be missed by the PCLK synchronizer; counts and interrupts are lost silently (PB-01) | INFERENCE Khi f_osc lớn hơn khoảng 1.5 lần f_pclk, xung sau lọc dài 2 chu kỳ OSC có thể bị synchronizer PCLK bỏ sót; mất count và interrupt mà không báo | Bound the ratio and event rate in §6.1 |
| F-006 | Minor | §11.1; `m_gpio_misc.sv` line 147; `m_gpio_wrap.sv` line 417 | FACT §11.1 lists 3 synchronizers per pin; the RTL has 4 per pin plus `u_cap_strb_sync` | FACT §11.1 liệt kê 3 synchronizer mỗi pin; RTL có 4 mỗi pin cộng `u_cap_strb_sync` | Complete the list |
| F-016 | Observation | §6.2; `m_gpio_misc.sv` line 168-173 | FACT A PCLK-only reset with a high pad gives a rising event, as a full reset; not specified | FACT Reset riêng PCLK khi pad mức cao tạo một rising event như reset toàn bộ; spec chưa nêu | One sentence in §6.2 |

## 8. Parameters and data / Tham số và biểu diễn dữ liệu

**EN.** FACT: the wrapper has no parameter; `PARA_ASYNCHRONOUS` (default 0) is never overridden and the asynchronous mode is unsupported. Widths and encodings are consistent (16-bit address, 8-bit fields, 32-bit counters wrapping, 3-bit FIFO pointers with a wrap bit). Table 5-1 still lists the removed `LPARA_SYNC_STAGES` (part of F-008). No separate finding.

**VI.** FACT: wrapper không có tham số; `PARA_ASYNCHRONOUS` luôn bằng 0. Độ rộng và mã hóa nhất quán. Table 5-1 còn ghi `LPARA_SYNC_STAGES` đã bị xóa (thuộc F-008).

## 9. ASIC feasibility / Khả thi ASIC

**EN.** FACT: the code is plain synthesizable SystemVerilog (no latch, no memory macro, flop-based FIFO); the structural deep check reports only expected items (asynchronous resets without an internal synchronizer, as §6.2 assigns that to the SoC; two multi-driver hits that are the two branches of one generate). But no lint, CDC, RDC or synthesis run exists for the current RTL, and the sign-off flop cell has an unconfirmed reset polarity. Timing path: the deepest logic is the 32-bit increment plus the W1C mux per counter, short for any PCLK below several hundred MHz (INFERENCE).

**VI.** FACT: code tổng hợp được, không latch; deep check chỉ báo những điểm đã biết. Nhưng chưa có lint, CDC, RDC, synthesis cho RTL hiện tại, và cực tính chân reset của cell sign-off chưa được xác nhận. Đường timing sâu nhất là bộ cộng 32 bit và mux W1C (INFERENCE: ngắn).

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-003 | Major | `m_gpio_wrap.sv` line 19; no `lint/`, `cdc/`, `rdc/`, `syn/` | FACT No lint, CDC, RDC or synthesis evidence for the current RTL (last runs 2026-11-21, before 23.6 % of change) | FACT Không có bằng chứng lint, CDC, RDC, synthesis cho RTL hiện tại | Run and archive them |
| F-012 | Minor | `m_lib_dff_rising_edge_async_reset_n.sv` line 28-31 | INFERENCE `SC7P5T_DFFRQX4_CSC20L` pin `RESET` is tied to an active-low net; an active-high pin would hold every synchronizer in reset | INFERENCE Chân `RESET` của cell nối với tín hiệu active-low; nếu chân active-high thì mọi synchronizer bị giữ reset | Check the Liberty file |

## 10. SDC and timing / SDC và timing

**EN.** FACT: there is no SDC file and the specification chapter "SDC Constraints" is empty. Two asynchronous clocks, asynchronous pad and strobe inputs, a PCLK-synchronous DMA acknowledge and 33 synchronizers all need constraints.

**VI.** FACT: không có file SDC, chương SDC của spec trống, trong khi IP có hai clock bất đồng bộ, input pad và strobe bất đồng bộ và 33 synchronizer cần ràng buộc.

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-002 | Major | spec SDC chapter (section 11.2); no `*.sdc` | FACT No clock definition, clock group, I/O delay or synchronizer exception exists | FACT Không có định nghĩa clock, clock group, I/O delay hay exception cho synchronizer | Write the SDC and fill the chapter |

## 11. Area and power / Diện tích và công suất

**EN.** FACT: the only figure is a Yosys generic proxy of 511 flops and 3311 cells from 2026-11-21, before the capture and BUG-002 changes. INFERENCE proxy now: about 630 flops, of which 256 are counter flops. No power estimate; no clock gating (§6.1).

**VI.** FACT: số liệu duy nhất là proxy Yosys 511 flop, 3311 cell trước các thay đổi. INFERENCE: hiện khoảng 630 flop, 256 flop là bộ đếm. Chưa có ước lượng công suất.

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-019 | Observation | review 2026-11-21 section 1 | FACT No current area figure; the proxy predates the changes | FACT Chưa có số diện tích hiện hành | Covered by the synthesis run of F-003 |

## 12. Performance and throughput / Hiệu năng và thông lượng

**EN.** FACT: event latency 4 OSC + 4 PCLK cycles; APB 3 cycles per access; about 5 PCLK cycles per pixel plus the DMA latency; FIFO absorbs a stall of 3 pixel periods. The maximum counted event rate per pin and the maximum pixel rate are not quantified (§6.7 TBD); F-004 and F-011 carry the consequence.

**VI.** FACT: độ trễ event 4 OSC + 4 PCLK; APB 3 chu kỳ mỗi truy cập; khoảng 5 chu kỳ PCLK mỗi pixel cộng độ trễ DMA. Tốc độ event tối đa và tốc độ pixel tối đa chưa được định lượng (xem F-004, F-011). Không có phát hiện riêng ở chương này.

## 13. Software and application ease / Dễ lập trình và ứng dụng

**EN.** FACT: 18 registers with clear sequences (§9.1 to §9.4). Weak points: read-modify-write of GPIO_OUT/GPIO_OE (no set/clear), a mandatory clear step after reset because a high pad creates a rising event, a counter clear that can be lost under traffic, and DLY/EN rules missing (F-009, F-010).

**VI.** FACT: 18 thanh ghi, trình tự rõ ràng. Điểm yếu: phải read-modify-write GPIO_OUT/OE, phải clear sau reset, lệnh clear bộ đếm có thể bị mất khi có traffic.

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-013 | Observation | §6.6; `m_gpio_csr.sv` line 852 | FACT A W1C of GPIO_EDGE_COUNT_i in the cycle of a count is lost and the counter becomes old + 1 (PB-06); specified | FACT W1C bộ đếm cùng chu kỳ với một count bị mất, bộ đếm thành old + 1; đúng spec | Owner decision on the clear rule |

## 14. DFT / DFT

**EN.** INFERENCE: the specification has no DFT section. All flops use asynchronous resets driven directly from the ports and the OSC domain runs on its own clock; scan needs reset control and a test clock for OSC. `000_Common` now provides `m_vlsit_rst_sync_scan` and `m_vlsit_icg` (commit 4c5705f), not used here.

**VI.** INFERENCE: spec không có phần DFT. Mọi flop dùng async reset trực tiếp từ port, miền OSC có clock riêng; khi chèn scan cần điều khiển reset và clock test cho OSC.

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-017 | Minor | spec (no DFT section); `m_gpio_misc.sv` line 96-128 | INFERENCE No DFT contract for reset control in scan mode and the OSC test clock | INFERENCE Chưa có quy định DFT cho điều khiển reset ở scan mode và clock test của OSC | Add a DFT section and run the DFT check |

## 15. Security and RAS / An toàn và độ tin cậy

**EN.** FACT: no protection check, no error response, no parity. Any master can drive the pads. Silent data loss paths (F-004, F-011) are the main reliability concern; OVR covers only FIFO overrun. The documented-unsupported items are recorded once, under F-018 in chapter 4.

**VI.** FACT: không kiểm tra quyền truy cập, không có error response. Rủi ro độ tin cậy chính là các đường mất dữ liệu không báo (F-004, F-011); OVR chỉ báo tràn FIFO. Không có phát hiện mới ở chương này.

## 16. Verification quality / Chất lượng kiểm chứng

**EN.** FACT: the environment is substantial (Python model, 62 testcases with headers, always-on assertions, 49 mutants, bounded and one unbounded formal proof) and the 2026-11-24 audit strengthened weak checks. But the c008 result files and three of five formal run folders cited by the report are absent, the tests and the audit were written by the same AI flow, no code coverage was measured and closure has no approver.

**VI.** FACT: môi trường verification khá đầy đủ, audit 2026-11-24 đã làm chặt các check yếu. Nhưng file kết quả c008 và ba trong năm thư mục formal được trích dẫn không có trong repo, test và audit do cùng một AI flow viết, chưa đo code coverage và closure chưa có người phê duyệt.

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-001 | Major | verification_report_2026-11-25.md section 2; `verification/sim/runs/` | FACT `c008_base`, `c008_directed`, mutation report, `formal_cnt_wrap_prove_c007`, `formal_wrap_bmc30_c007`, `formal_csr_bmc_c007` are absent | FACT Thiếu `c008_base`, `c008_directed`, báo cáo mutation và ba thư mục formal | Rerun and commit the results |
| F-015 | Minor | verification_report_2026-11-25.md section 4; testcase audit section 1 | FACT Self-audited AI tests, oracle reads internal nets, no code coverage, closure not met | FACT Test do AI tự viết tự audit, oracle đọc net nội bộ, chưa có coverage, chưa closure | Engineer review, coverage, approver |

## 17. Documentation and traceability / Tài liệu và truy vết

**EN.** FACT: requirements are traced in the vplan (REQ-GPIO-001..033, PROTO-APB-3.1..3.4) and mapped in the matrix of chapter 21, but the specification itself has no requirement IDs and several defects.

**VI.** FACT: yêu cầu được truy vết trong vplan và ma trận chương 21, nhưng spec không có requirement ID và còn nhiều lỗi văn bản.

**Findings**

| ID | Severity | Locator | Statement (EN) | Phát hiện (VI) | Action |
|---|---|---|---|---|---|
| F-008 | Minor | spec section 2, 5, 6.4, 10, Appendix A/B | FACT "see 6.7" should be 6.8; "see 11.1" wrong target; TOC lists §6.1-6.5 only; JTAG-to-AXI figure entry; removed `LPARA_SYNC_STAGES`; obsolete test paths; empty acronyms; unrelated secure-boot review; OE polarity TBD | FACT Tham chiếu sai, mục lục thiếu, hình và review sao chép từ tài liệu khác, đường dẫn test cũ, phụ lục trống, cực tính OE còn TBD | Correct and refresh the DOCX |

## 18. Integration effort and bring-up / Công sức tích hợp và bring-up

**EN.** INFERENCE: integration is moderate: one APB slave, two clocks, two resets, one interrupt, one DMA pair, a dedicated strobe pad. The integrator lacks the SDC (F-002), the complete synchronizer list (F-006), the OE polarity (F-008) and the clock and strobe limits (F-004, F-011). Bring-up needs the clear step of §9.1.

**VI.** INFERENCE: công sức tích hợp vừa phải, nhưng người tích hợp còn thiếu SDC, danh sách synchronizer, cực tính OE và giới hạn clock/strobe. Không có phát hiện mới ở chương này.

## 19. Market position / Vị thế thị trường

**EN.** INFERENCE (no external source in this run; the repository research `research/gpio_dma_feature_research_report.md`, 2026-11-21, holds the datasheet evidence): commercial GPIO blocks offer 16 to 32 pins, set/clear/toggle access, both-edge interrupts and programmable debounce; this IP has fixed 8 pins and none of these, but its camera byte capture with a DMA request is unusual for a GPIO and fits the stated product.

**VI.** INFERENCE (không tra cứu nguồn ngoài lần này): GPIO thương mại thường có 16-32 chân, set/clear/toggle, ngắt hai cạnh, debounce lập trình được; IP này thiếu các điểm đó nhưng có capture camera kèm DMA, phù hợp với sản phẩm đích. Không có phát hiện mới ở chương này.

## 20. Actions / Hành động

**EN.** Priority order; P0 blocks sign-off.

**VI.** Thứ tự ưu tiên; P0 chặn sign-off.

| Priority | Action | Owner | Evidence |
|---|---|---|---|
| P0 | Write the SDC; run lint, CDC, RDC, synthesis on the current RTL | SDC/timing, verification | F-002, F-003 |
| P0 | Rerun and commit regression, directed, mutation, formal results | verification | F-001 |
| P0 | Confirm the reset polarity of the sign-off flop cell | synthesis environment | F-012 |
| P0 | Bound OSC/PCLK ratio, event rate, strobe phase width | specification, SoC | F-004, F-011 |
| P1 | Add DLY and EN-abort rules; fix §6.2, §6.5, §11.1, references | specification | F-005 to F-010, F-016 |
| P1 | DFT section; engineer review, coverage, closure approver | DFT, verification | F-015, F-017 |
| P2 | Decide the counter clear rule | design owner | F-013 |

## 21. Consistency matrix / Ma trận nhất quán

**EN.** One row per requirement from `matrix.csv` (requirement IDs from `verification/docs/legacy_planrequirements_text.md`, because the specification has none). Rows that are not `match` point to their finding. "match" means the RTL agrees with the specification by reading; the cited c008 logs are absent (F-001).

**VI.** Mỗi yêu cầu một dòng, lấy từ `matrix.csv`. Dòng khác `match` trỏ tới phát hiện. "match" nghĩa là RTL khớp spec khi đọc code; log c008 không có trong repo (F-001).

| Requirement | RTL module | RTL location | Test or property | Status | Finding |
|---|---|---|---|---|---|
| REQ-GPIO-001 | m_gpio_csr | rtl/m_gpio_csr.sv:492 | t_apb_timing; a_apb_timing | match | - |
| REQ-GPIO-002 | m_gpio_csr | rtl/m_gpio_csr.sv:535 | t_apb_strobe | match | - |
| REQ-GPIO-003 | m_gpio_csr | rtl/m_gpio_csr.sv:367 | t_apb_unmapped; t_apb_alias_high | match | - |
| REQ-GPIO-004 | m_gpio_csr; m_gpio_wrap | rtl/m_gpio_wrap.sv:176 | t_apb_pslverr_pprot | match | - |
| REQ-GPIO-005 | m_gpio_csr | rtl/m_gpio_csr.sv:1085 | t_apb_prdata_hold | match | - |
| REQ-GPIO-006 | m_gpio_csr | rtl/m_gpio_csr.sv:538 | t_reg_reset_reserved; t_reg_map_generated | match | - |
| REQ-GPIO-007 | m_gpio_wrap | rtl/m_gpio_wrap.sv:178 | t_version | match | - |
| REQ-GPIO-008 | m_gpio_csr; m_gpio_misc | rtl/m_gpio_csr.sv:547 | t_pad_out_oe | match | - |
| REQ-GPIO-009 | m_gpio_misc | rtl/m_gpio_misc.sv:79 | t_gpio_in_path | match | - |
| REQ-GPIO-010 | m_gpio_misc | rtl/m_gpio_misc.sv:107 | t_event_filter_pulse | not specified | F-004 |
| REQ-GPIO-011 | m_gpio_misc | rtl/m_gpio_misc.sv:133 | t_event_latency | not specified | F-004 |
| REQ-GPIO-012 | m_gpio_misc | rtl/m_gpio_misc.sv:182 | t_int_modes | mismatch | F-005 |
| REQ-GPIO-013 | m_gpio_csr; m_gpio_misc | rtl/m_gpio_csr.sv:604 | t_raw_int_race; a_raw_int_hw_priority | match | - |
| REQ-GPIO-014 | m_gpio_misc; m_gpio_int | rtl/m_gpio_misc.sv:210 | t_int_mask; a_int_out | match | - |
| REQ-GPIO-015 | m_gpio_misc | rtl/m_gpio_misc.sv:204 | t_int_inject | match | - |
| REQ-GPIO-016 | m_gpio_misc | rtl/m_gpio_misc.sv:186 | t_int_level | match | - |
| REQ-GPIO-017 | m_gpio_int | rtl/m_gpio_int.sv:8 | t_wake_alias | match | - |
| REQ-GPIO-018 | m_gpio_misc; m_gpio_csr | rtl/m_gpio_misc.sv:194 | t_cnt_basic; t_cnt_upper_bytes; props_cnt_wrap | match | - |
| REQ-GPIO-019 | m_gpio_csr | rtl/m_gpio_csr.sv:852 | t_cnt_clear_race | match | F-013 (usability) |
| REQ-GPIO-020 | m_gpio_misc | rtl/m_gpio_misc.sv:168 | t_reset_event; a_reset_event | match | - |
| REQ-GPIO-021 | m_gpio_misc | rtl/m_gpio_misc.sv:123 | t_osc_reset_only; feature_osc_reset_no_false_event | match | F-016 (PCLK-only) |
| REQ-GPIO-022 | m_gpio_csr; m_gpio_wrap | rtl/m_gpio_csr.sv:588 | t_reg_reset_reserved; t_combined_reset_in_flight | mismatch | F-007 |
| REQ-GPIO-023 | m_gpio_csr | rtl/m_gpio_csr.sv:389 | feature_async_csr; a_async_pready | not verified | F-015 |
| REQ-GPIO-024 | m_gpio_wrap | rtl/m_gpio_wrap.sv:429 | t_cap_stream; tb_feature_pixel_stream | match | F-011 |
| REQ-GPIO-025 | m_gpio_wrap | rtl/m_gpio_wrap.sv:446 | t_cap_dly; tb_feature_dly | not specified | F-009 |
| REQ-GPIO-026 | m_gpio_wrap | rtl/m_gpio_wrap.sv:451 | t_cap_fifo_full; tb_feature_overrun | match | F-014 |
| REQ-GPIO-027 | m_gpio_csr | rtl/m_gpio_csr.sv:821 | t_ovr_w1c_race | match | - |
| REQ-GPIO-028 | m_gpio_wrap | rtl/m_gpio_wrap.sv:465 | t_cap_abort; t_cap_disable_pipe | not specified | F-010 |
| REQ-GPIO-029 | m_gpio_wrap | rtl/m_gpio_wrap.sv:485 | t_dma_4phase; a_dma_4phase | match | - |
| REQ-GPIO-030 | m_gpio_wrap | rtl/m_gpio_wrap.sv:453 | t_dma_pop_ack | match | - |
| REQ-GPIO-031 | m_gpio_csr | rtl/m_gpio_csr.sv:837 | t_cap_regs | match | - |
| REQ-GPIO-032 | m_gpio_wrap | rtl/m_gpio_wrap.sv:457 | t_dma_stall_stream | match | - |
| REQ-GPIO-033 | m_gpio_wrap | rtl/m_gpio_wrap.sv:417 | t_cap_enable_levels; tb_feature_default_idle | match | - |
| PROTO-APB-3.1 | m_gpio_csr | rtl/m_gpio_csr.sv:315 | t_apb_proto_random | match | - |
| PROTO-APB-3.2 | m_gpio_csr | rtl/m_gpio_csr.sv:343 | t_apb_proto_random | match | - |
| PROTO-APB-3.3 | m_gpio_csr | rtl/m_gpio_csr.sv:516 | t_apb_proto_random | match | - |
| PROTO-APB-3.4 | m_gpio_csr | rtl/m_gpio_csr.sv:364 | t_apb_proto_random | match | - |

## 22. Evidence appendix / Phụ lục bằng chứng

**EN.** Files reviewed (SHA-256 prefixes): `m_gpio_csr.sv` f368faf5895870af, `m_gpio_int.sv` 8d4fc172a8babfd7, `m_gpio_misc.sv` 3386a168a81566a1, `m_gpio_wrap.sv` 8b91fc121cc9c6b9, `m_lib_dff_rising_edge_async_reset_n.sv` 487086eeabfb586e, `m_lib_sync_rising_edge_async_reset_n.sv` e3435fd6b181263c, specification v2.7 c29359a7e3c56323 (equal to the hash recorded in `review/GPIO_change_and_review_record.md` §13). Companion files read: the four earlier review reports, `research/gpio_dma_feature_research_report.md`, `verification/docs/verification_report_2026-11-25.md`, `legacy_planrequirements_text.md`, `legacy_planvplan.csv`, the directed testbench list. Artefacts: no lint, CDC, RDC, SDC or synthesis artefact; two formal cover folders; the scan by file date marks the JSON files of the audit as `STALE` only because the checkout date is later, they record runs of 2026-11-24/25 on the unchanged RTL. Open items: §6.1 clock ratio TBD, §6.4 OE polarity TBD, §6.7 rate TBD, all open since v2.4 (2026-11). Not assessed: any tool run (the additional test plan in `run_report.md` waits for approval), the asynchronous CSR mode in depth, the block-diagram figure, the library cell, market data from a new search.

**VI.** Danh sách file đã review và hash ở trên. Không có artefact lint, CDC, RDC, SDC, synthesis; chỉ có hai thư mục formal cover. Các mục TBD (tỉ lệ clock, cực tính OE, tốc độ) còn mở từ v2.4. Chưa đánh giá: mọi lần chạy tool (kế hoạch test bổ sung chờ phê duyệt), chế độ CSR bất đồng bộ, hình block diagram, thư viện cell, dữ liệu thị trường mới.
