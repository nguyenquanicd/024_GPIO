## Test to function matrix

Order: combined tests first, the test with the most functions first (R-246).

| Order | Test | Kind | Test type | Priority | Functions exercised | Count | Interaction checked | Requirements |
|---:|---|---|---|---|---|---:|---|---|
| 1 | t_combined_pixel_stream | combined | combined | high | capture_fifo; interrupt; edge_counter; gpio_input; event_filter; strobe_delay | 6 | The eight data pins feed the capture readback, the event filter and the counters at the same time, with random DLY and data lag; checks that capture data are unaffected by event activity and that counts and interrupts equal the model for the same pin waveforms | REQ-GPIO-024 |
| 2 | t_combined_apb_background | combined | combined | high | apb_access; register_map; capture_fifo; dma_handshake; edge_counter | 5 | APB reads of GPIO_CAP_DATA and GPIO_CAP_STS share the FIFO head with the DMA pop and the strobe push; checks that a read never pops, a write never changes the FIFO and the counters keep counting | REQ-GPIO-001 |
| 3 | t_combined_reset_in_flight | combined | combined | high | reset_domains; capture_fifo; dma_handshake; interrupt | 4 | Reset arrives while a pixel is in the strobe pipeline, the FIFO holds entries, the handshake is mid-phase and RAW_INT is set; checks that all of them return to reset state and the next run starts clean | REQ-GPIO-022 |
| 4 | t_apb_proto_random | single | constrained_random | high, medium | apb_access | 1 | - | PROTO-APB-3.1; PROTO-APB-3.2; PROTO-APB-3.3; PROTO-APB-3.4 |
| 5 | t_apb_strobe | single | constrained_random | high | apb_access | 1 | - | REQ-GPIO-002 |
| 6 | t_apb_timing | single | directed | high | apb_access | 1 | - | REQ-GPIO-001 |
| 7 | t_cap_abort | single | constrained_random | high | capture_fifo | 1 | - | REQ-GPIO-028 |
| 8 | t_cap_disable_pipe | single | directed | high | capture_fifo | 1 | - | REQ-GPIO-028 |
| 9 | t_cap_disabled | single | directed | high | capture_fifo | 1 | - | REQ-GPIO-024 |
| 10 | t_cap_dly | single | constrained_random | high | strobe_delay | 1 | - | REQ-GPIO-025 |
| 11 | t_cap_enable_levels | single | constrained_random | high | capture_fifo | 1 | - | REQ-GPIO-033 |
| 12 | t_cap_fifo_full | single | directed | high | capture_fifo | 1 | - | REQ-GPIO-026 |
| 13 | t_cap_regs | single | directed | high | capture_fifo | 1 | - | REQ-GPIO-031 |
| 14 | t_cap_stream | single | directed | high | capture_fifo | 1 | - | REQ-GPIO-024 |
| 15 | t_cnt_basic | single | constrained_random | high | edge_counter | 1 | - | REQ-GPIO-018 |
| 16 | t_cnt_clear_race | single | directed | high | edge_counter | 1 | - | REQ-GPIO-019 |
| 17 | t_dma_4phase | single | constrained_random | high | dma_handshake | 1 | - | REQ-GPIO-029 |
| 18 | t_dma_fault_ack | single | fault_injection | high | dma_handshake | 1 | - | REQ-GPIO-029 |
| 19 | t_dma_pop_ack | single | directed | high | dma_handshake | 1 | - | REQ-GPIO-030 |
| 20 | t_dma_stall_stream | single | constrained_random | high | dma_handshake | 1 | - | REQ-GPIO-032 |
| 21 | t_event_filter_pulse | single | constrained_random | high | event_filter | 1 | - | REQ-GPIO-010 |
| 22 | t_event_latency | single | constrained_random | high | event_filter | 1 | - | REQ-GPIO-011 |
| 23 | t_gpio_in_path | single | constrained_random | high | gpio_input | 1 | - | REQ-GPIO-009 |
| 24 | t_int_level | single | directed | high | interrupt | 1 | - | REQ-GPIO-016 |
| 25 | t_int_mask | single | constrained_random | high | interrupt | 1 | - | REQ-GPIO-014 |
| 26 | t_int_modes | single | directed | high | interrupt | 1 | - | REQ-GPIO-012 |
| 27 | t_osc_reset_only | single | constrained_random | high | reset_domains | 1 | - | REQ-GPIO-021 |
| 28 | t_ovr_w1c_race | single | directed | high | capture_fifo | 1 | - | REQ-GPIO-027 |
| 29 | t_pad_out_oe | single | constrained_random | high | register_map | 1 | - | REQ-GPIO-008 |
| 30 | t_raw_int_w1c | single | directed | high | interrupt | 1 | - | REQ-GPIO-013 |
| 31 | t_reg_map_generated | single | directed | high | register_map | 1 | - | REQ-GPIO-006 |
| 32 | t_reg_reset_reserved | single | directed | high | register_map | 1 | - | REQ-GPIO-006 |
| 33 | t_apb_prdata_hold | single | directed | medium | apb_access | 1 | - | REQ-GPIO-005 |
| 34 | t_apb_pslverr_pprot | single | directed | medium | apb_access | 1 | - | REQ-GPIO-004 |
| 35 | t_apb_unmapped | single | constrained_random | medium | apb_access | 1 | - | REQ-GPIO-003 |
| 36 | t_cnt_wrap | single | formal | medium | edge_counter | 1 | - | REQ-GPIO-018 |
| 37 | t_csr_async_access | single | constrained_random | medium | csr_async | 1 | - | REQ-GPIO-023 |
| 38 | t_int_inject | single | directed | medium | interrupt | 1 | - | REQ-GPIO-015 |
| 39 | t_reset_event | single | directed | medium | reset_domains | 1 | - | REQ-GPIO-020 |
| 40 | t_version | single | directed | low | register_map | 1 | - | REQ-GPIO-007 |
| 41 | t_wake_alias | single | directed | low | interrupt | 1 | - | REQ-GPIO-017 |

## Function to test matrix

| Function | Combined tests | Single-function tests | Status |
|---|---|---|---|
| csr_async | - | t_csr_async_access | no combination: verified on the CSR module alone, the other functions do not exist in this configuration (the wrapper ties PARA_ASYNCHRONOUS to 0) |
| apb_access | t_combined_apb_background | t_apb_timing; t_apb_strobe; t_apb_unmapped; t_apb_pslverr_pprot; t_apb_prdata_hold; t_apb_proto_random | combined covered |
| register_map | t_combined_apb_background | t_reg_map_generated; t_reg_reset_reserved; t_version; t_pad_out_oe | combined covered |
| capture_fifo | t_combined_apb_background; t_combined_reset_in_flight; t_combined_pixel_stream | t_cap_stream; t_cap_disabled; t_cap_fifo_full; t_ovr_w1c_race; t_cap_abort; t_cap_regs; t_cap_enable_levels; t_cap_disable_pipe | combined covered |
| dma_handshake | t_combined_apb_background; t_combined_reset_in_flight | t_dma_4phase; t_dma_fault_ack; t_dma_pop_ack; t_dma_stall_stream | combined covered |
| edge_counter | t_combined_apb_background; t_combined_pixel_stream | t_cnt_basic; t_cnt_wrap; t_cnt_clear_race | combined covered |
| gpio_input | t_combined_pixel_stream | t_gpio_in_path | combined covered |
| event_filter | t_combined_pixel_stream | t_event_filter_pulse; t_event_latency | combined covered |
| interrupt | t_combined_reset_in_flight; t_combined_pixel_stream | t_int_modes; t_raw_int_w1c; t_int_mask; t_int_inject; t_int_level; t_wake_alias | combined covered |
| reset_domains | t_combined_reset_in_flight | t_reset_event; t_osc_reset_only | combined covered |
| strobe_delay | t_combined_pixel_stream | t_cap_dly | combined covered |
