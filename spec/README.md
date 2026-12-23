# 024_GPIO Specification Index

## Purpose / Mục đích

This index points to the key specification files and explains the important artifacts and subdirectories. It is not a complete file inventory.

README này dẫn tới các tài liệu đặc tả chính và giải thích chức năng các tệp, thư mục quan trọng. Đây không phải danh sách toàn bộ tệp.

## Key specification documents / Tài liệu đặc tả chính

- [VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md](VLSIT_GPIO_HDS/VLSIT_GPIO_HDS.md) — authoritative GPIO 2.0 specification (2026-12-23): 16 features, optional ones gated by `PARA_*` parameters, configurations CFG-FULL, CFG-BASE, CFG-MCU32, CFG-CAM16, CFG-MIN1. The RTL still implements v2.7. / Đặc tả GPIO 2.0 chính thức (2026-12-23); RTL hiện vẫn theo v2.7.
- [VLSIT_GPIO_HDS/modules/](VLSIT_GPIO_HDS/modules) — module specifications M01 `m_gpio_aon`, M02 `m_gpio_ctrl`, M03 `m_gpio_cap`, M04 `m_gpio_hs`, M05 `m_gpio_pad` (pad source, safe state, loopback and configuration checks). / Đặc tả từng module.
- [GPIO_HDS_legacy_v2.8.docx](GPIO_HDS_legacy_v2.8.docx) — legacy v2.8 specification, kept for reference only. / Đặc tả cũ v2.8, chỉ để tham khảo.

## CSR and register artifacts / Tài liệu CSR và thanh ghi

- [VLSIT_GPIO_HDS/VLSIT_GPIO_CSR.xlsx](VLSIT_GPIO_HDS/VLSIT_GPIO_CSR.xlsx) — CSR workbook for APB-CSR-Generator (67 registers); source [VLSIT_GPIO_HDS/gpio_regs.json](VLSIT_GPIO_HDS/gpio_regs.json). / Workbook thanh ghi (67 thanh ghi) và nguồn JSON.

## Block diagrams and key figures / Sơ đồ khối và hình chính

- `VLSIT_GPIO_HDS/figures/` — top block diagram, FSM hs and FSM lock, programming flowchart (draw.io + SVG + JSON) and 22 waveforms WF-001..WF-022 (WaveJSON + SVG). / Sơ đồ khối top, FSM, flowchart và 22 waveform.
- `VLSIT_GPIO_HDS/modules/figures/` — block diagrams of `m_gpio_aon`, `m_gpio_ctrl`, `m_gpio_cap` (draw.io + SVG + JSON). / Sơ đồ khối các module.

## Figure location rule / Quy tắc vị trí hình

All specification diagrams, FSM diagrams, waveform sources, and their renderings belong under the `figures/` folders of `spec/VLSIT_GPIO_HDS/`. Keep the editable draw.io source together with its related renderings and source data. This README describes only the key artifacts; it does not claim that a design or verification flow has passed.

Mọi sơ đồ đặc tả, sơ đồ FSM, nguồn waveform và hình đã render phải nằm dưới các thư mục `figures/` của `spec/VLSIT_GPIO_HDS/`. Đặt file draw.io có thể chỉnh sửa cạnh hình render và dữ liệu nguồn liên quan. README này chỉ mô tả tài liệu chính, không xác nhận design hay verification đã PASS.
