# Requirement inventory (source of truth for expected values)

Specification: `LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.5.docx`, SHA-256 `740417b303ac4652f498e834bb4ceba9b52cb2fbb884f74cb5aafb80dfd7ac32`. Verified against release 2.5 of the specification (SHA-256 `740417b3...ac32`). On 2026-11-23 it was replaced by v2.6 and on 2026-11-25 by `spec/LEGACY_CDC_IP_GPIO_Hardware_Design_Specification_v2.7.docx` (exact DMA request timing and counter update cycle, checked by t_dma_pop_ack and t_cnt_clear_race); older files were deleted; v2.6 changes text only (unmapped range 0x048 to 0x0FC, compliance sentence, module names m_legacy_*, flushed strobe event is not a drop, acknowledge-low rule for the first request) and agrees with the RTL and the checks of this verification. The register map is `change_dma/GPIO_CSR_modified.xlsx`. The capture function, the 4 corrected defects and the decisions are recorded in `change_dma/rtl_ip_report.md` (sections 8 and 9.5). Decisions of 2026-11-21: Q-001 scope = whole IP, Q-002 coverage = functional + mutation, Q-003 counter clear race: increment wins, Q-004 method = formal + simulation.

| ID | Statement | Source |
|---|---|---|
| REQ-GPIO-001 | APB transfer: SETUP captured, exactly one wait state, PREADY one-cycle pulse, write visible when PREADY = 1 | spec 6.7 APB Behavior |
| REQ-GPIO-002 | PSTRB: each byte lane writes only when its strobe is 1; PSTRB = 0 changes nothing | spec 6.7; APB 3.2 |
| REQ-GPIO-003 | Unmapped or unaligned (PADDR[1:0] != 0) addresses read 0 and write nothing | spec 6.7 |
| REQ-GPIO-004 | PSLVERR is constant 0 and PPROT is ignored | spec 6.7; APB 3.4 |
| REQ-GPIO-005 | PRDATA is registered, valid when PREADY = 1 and holds until the next read | spec 6.7 |
| REQ-GPIO-006 | Register map: offsets, access types, reset values and field widths of the register table; reserved bits read 0 | spec 8 Register Table and Fields |
| REQ-GPIO-007 | GPIO_VERSION reads 0x0001_0001 (major 1, minor 1) | spec 8 Register Table |
| REQ-GPIO-008 | o_gpio_pad_oe = GPIO_OE and o_gpio_pad_out = GPIO_OUT directly from flops; input readback is not gated by OE | spec 6.4 |
| REQ-GPIO-009 | GPIO_IN path: SYNC_EN[i] = 1 gives 3 PCLK stages, SYNC_EN[i] = 0 gives 1 stage; SYNC_EN resets to 0xFF | spec 6.2, 8 |
| REQ-GPIO-010 | Event filter: an OSC-domain sample is accepted only when two consecutive synchronized samples are equal; a pulse shorter than about two OSC cycles is removed | spec 6.2 Event path |
| REQ-GPIO-011 | Latency from a pad change to RAW_INT: 4 OSC cycles plus 4 PCLK cycles; o_gpio_int one PCLK cycle later | spec 6.2 Event path |
| REQ-GPIO-012 | GPIO_INT_MODE per pin: 00 rising edge, 01 falling edge, 10 high level, 11 low level | spec 6.5 |
| REQ-GPIO-013 | RAW_INT[i] is set by (event OR INT_INJ[i]); software clears it by writing 1 (W1C); hardware set has priority over software clear | spec 6.5 |
| REQ-GPIO-014 | INT_STA = RAW_INT & INT_EN; per-pin interrupt is a register of RAW_INT & INT_EN; o_gpio_int is the OR of the 8; interrupts are levels | spec 6.5 |
| REQ-GPIO-015 | INT_INJ[i] = 1 sets RAW_INT[i] in every cycle; the injection is cleared before RAW_INT | spec 6.5, 9 Interrupt Sequence |
| REQ-GPIO-016 | Level modes set RAW_INT in every cycle while the filtered level is active | spec 6.5 |
| REQ-GPIO-017 | o_gpio_wake_int has the same value as o_gpio_int (alias in the PCLK domain) | spec 6.5 (release 2.5) |
| REQ-GPIO-018 | Edge counter i: CNT_EN enables, CNT_FALL selects the edge, independent of INT_MODE, INT_EN and INT_INJ; 32 bits wrap; cleared by a write | spec 6.6 |
| REQ-GPIO-019 | An edge in the same cycle as a software clear of GPIO_EDGE_COUNT_i is counted and the clear is lost: the new value is the old value + 1 (specification v2.4/v2.5 section on GPIO_EDGE_COUNT; user decision Q-003 "increment wins"; corrected 2026-11-22, see findings F-003) | specification, decision Q-003 |
| REQ-GPIO-020 | Reset of both domains: a pad that is high at release produces a rising event (RAW_INT set in rising mode, counter increments if enabled) | spec 6.1 RESET |
| REQ-GPIO-021 | Reset of the OSC domain alone with a steady pad produces no event and no count; a real change during the reset is still reported afterwards | spec 6.1 RESET (release 2.5); report 9.5 BUG-002 |
| REQ-GPIO-022 | Reset values: every register and flop resets to 0 except SYNC_EN (0xFF); FIFO empty, o_gpio_dma_req 0; a reset in the middle of any activity returns the IP to this state | spec 6.1, 8 |
| REQ-GPIO-023 | CSR with PARA_ASYNCHRONOUS = 1 elaborates with the shipped synchronizer and completes APB reads and writes across an asynchronous register clock | spec 5 Unsupported Features, 11.1; report 9.5 BUG-001 |
| REQ-GPIO-024 | Capture: with GPIO_CAP_CTL.EN = 1 every falling edge of i_gpio_cap_strb stores one byte of GPIO_IN[7:0] in the FIFO; no capture on a rising edge or with EN = 0 | spec 6.x Pixel Capture; report 8.1 |
| REQ-GPIO-025 | GPIO_CAP_CTL.DLY (0 to 3) delays the sampling instant by DLY PCLK cycles; data that change L cycles after the falling edge of G need DLY = L | spec 6.x Pixel Capture |
| REQ-GPIO-026 | FIFO of 4 entries of 8 bit, in order; a strobe event while full is dropped, the stored entries stay unchanged | spec 6.x Pixel Capture; report D-1 |
| REQ-GPIO-027 | GPIO_CAP_STS.OVR is set when a pixel is dropped; W1C; hardware set has priority; kept when EN is cleared | spec 6.x, 8 |
| REQ-GPIO-028 | Clearing GPIO_CAP_CTL.EN flushes the FIFO, the strobe pipeline and the handshake (o_gpio_dma_req falls); an event that is flushed is not a drop (no OVR from it) - proposed by the verification engineer and accepted by the user ("như đề xuất", 2026-11-22); the specification text does not say it explicitly | spec 6.x Pixel Capture |
| REQ-GPIO-029 | DMA 4-phase handshake: o_gpio_dma_req rises when the FIFO is not empty, stays high until i_gpio_dma_ack is high, falls after the acknowledge rises, and rises again only after the acknowledge is low | spec 6.x; report 8.1 (user: 4-phase) |
| REQ-GPIO-030 | The oldest entry is removed when the acknowledge rises; GPIO_CAP_DATA shows the oldest entry (0 when empty); reading it has no side effect | spec 6.x; report D-2 |
| REQ-GPIO-031 | GPIO_CAP_STS flags FULL, EMPTY, REQ report the FIFO and handshake state; GPIO_CAP_CTL RW, GPIO_CAP_STS RO/W1C, GPIO_CAP_DATA RO | spec 8 |
| REQ-GPIO-032 | A DMA stall of up to three pixel periods (FIFO depth 4) loses no pixel | report 8.1, D-1 |
| REQ-GPIO-033 | No spurious capture or request from the strobe state at reset or at enable; the strobe is asynchronous and is synchronized on PCLK | report 8.2 |
| PROTO-APB-3.1 | APB write transfer sequence (SETUP, ACCESS, PREADY) | AMBA APB IHI 0024D 3.1 |
| PROTO-APB-3.2 | APB write strobes PSTRB | AMBA APB IHI 0024D 3.2 |
| PROTO-APB-3.3 | APB read transfer sequence | AMBA APB IHI 0024D 3.3 |
| PROTO-APB-3.4 | APB error response PSLVERR | AMBA APB IHI 0024D 3.4 |
