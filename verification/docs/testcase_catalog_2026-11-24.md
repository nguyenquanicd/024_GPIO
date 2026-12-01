# GPIO testcase catalog (2026-11-24)

Generated from the testcase headers in the code: `verification/tests/gen_vectors.py --doc` (main regression, replayed by `verification/env/legacy_tb/tb_gpio_replay.sv`; `t_csr_async_access` by `tb_csr_async.sv`) and the header block of every directed testbench in `verification/tests/directed/`. The code is the source; this file is a copy for review. Regenerate it after any testcase change.

## 1. Main regression (model-based vectors)

### t_apb_alias_high

```text
Purpose: the full 16-bit PADDR is decoded; an address at or above 0x200 (including the images of the mapped registers
    such as 0x0214, 0x4014, 0x8100) is unmapped and must not alias a register.
    Software flow:
      1. Reset; write a known pattern to every writable register.
      2. For each mapped register: read and write three images (offset + k * 0x200 with random k, and offset | 0x8000)
         with a pattern different from the register contents.
      3. Read every register.
    Checkpoints: every image reads 0; no register changes (model); a decoder that drops high address bits fails here.
    Requirements: REQ-GPIO-003 (HDS: "The full 16-bit address is compared against each register offset").
```

### t_apb_prdata_hold

```text
Purpose: PRDATA is registered and holds the last read value while the bus is idle.
    Software flow: write GPIO_OUT, read it, stay idle 5 and 20 cycles; read GPIO_OE, stay idle 3 cycles.
    Checkpoints: PRDATA after each idle period equals the last read value (model).
    Requirements: REQ-GPIO-005.
```

### t_apb_proto_random

```text
Purpose: random APB traffic (addresses, strobes, gaps 0..5) against the full assertion set.
    Software flow: reset; 300 random reads and writes, including unmapped (0x050) and unaligned (0x012) addresses.
    Checkpoints: every read equals the register model; APB assertions on every cycle.
    Requirements: PROTO-APB-3.1..3.4, REQ-GPIO-001..003.
```

### t_apb_pslverr_pprot

```text
Purpose: PSLVERR is always 0 and PPROT is ignored.
    Software flow: for every PPROT value 0..7: write and read GPIO_OUT, GPIO_OE, GPIO_VERSION (read-only) and an unmapped address.
    Checkpoints: reads equal the model under every PPROT; assertion a_apb_3_4_01 (PSLVERR low on every cycle).
    Requirements: REQ-GPIO-004, PROTO-APB-3.4.
```

### t_apb_strobe

```text
Purpose: PSTRB byte lanes of every writable register.
    Software flow:
      1. Reset; 120 writes with random data and random PSTRB to random writable registers, each followed by a read.
      2. All 16 PSTRB patterns on GPIO_OUT. Read all registers.
    Checkpoints: each read equals the model, which applies a byte only where its strobe is 1 (PSTRB = 0 changes nothing).
    Requirements: REQ-GPIO-002, PROTO-APB-3.2.
```

### t_apb_timing

```text
Purpose: APB transfer timing with idle gaps of 0 to 5 cycles AND with zero idle cycles (back to back).
    Software flow:
      1. Reset. For every register: write a random word, read it back, with random idle gaps between the transfers.
      2. Twelve chains of 2 to 8 transfers executed back to back (the SETUP of a transfer in the cycle right after the
         PREADY of the previous one), mixing writes and reads of the writable registers and of read-only registers.
    Checkpoints:
      - every read in both parts equals the register model (a write followed back to back by a read of the same register
        returns the new value);
      - always-on assertions a_apb_timing (SETUP, one wait state, PREADY one cycle), a_apb_3_4_01 (PSLVERR low);
      - coverage counter b2b > 0 (back-to-back pairs really executed).
    Requirements: REQ-GPIO-001, PROTO-APB-3.1, PROTO-APB-3.3.
```

### t_apb_unmapped

```text
Purpose: unmapped and unaligned addresses read 0 and write nothing (low part of the map).
    Software flow:
      1. Reset; write 0x5A5A5A5A to every register (known contents).
      2. 60 times: read and write a random unmapped address below 0x200 or a mapped address + 1..3 (unaligned).
      3. Read every register.
    Checkpoints: each unmapped/unaligned read = 0; all registers keep their contents (model).
    Requirements: REQ-GPIO-003. (Addresses at and above 0x200: t_apb_alias_high.)
```

### t_cap_abort

```text
Purpose: clearing EN during a request flushes the FIFO and drops the request; OVR is kept; the next enable starts clean.
    Software flow: reset; stall the DMA; 0..5 pixels; clear EN; check; clear OVR; release the DMA; set EN; send two pixels.
    Checkpoints: status before and after the abort (model); request low after the abort (a request falling without
      acknowledge is accepted only while EN is low or was low in the previous cycle); GPIO_CAP_DATA = 0; only the two new
      pixels reach the DMA; REQDMA.
    Requirements: REQ-GPIO-028, REQ-GPIO-027.
```

### t_cap_disable_pipe

```text
Purpose: a strobe event still in the strobe pipeline when EN is cleared is flushed: not written and not a drop.
    Software flow, for DLY 0 and 1, FIFO with 4 and with 2 entries, and k = 0..10:
      1. Reset; stall the DMA; enable; send the entries; one more falling edge of G; after k cycles clear EN.
      2. Wait; read GPIO_CAP_STS and GPIO_CAP_DATA.
    Checkpoints:
      - assertion a_cap_disabled_quiet: no FIFO push and no overrun while EN = 0 (every cycle);
      - request low; GPIO_CAP_DATA = 0;
      - FIFO with 2 entries: GPIO_CAP_STS = 0x4 exactly (OVR must be 0: the FIFO was never full);
      - FIFO with 4 entries: EMPTY, not FULL, no request; OVR not compared, because the 5th event legally sets OVR when it
        reached the write stage before EN fell (k large) and must not when it did not (the assertion covers that case).
    Requirements: REQ-GPIO-028.
```

### t_cap_disabled

```text
Purpose: with EN = 0 strobe edges capture nothing; enabling with G low or a rising edge captures nothing; the first
    falling edge after enabling captures one pixel.
    Software flow: reset; four G falling edges with EN = 0; G low, set EN; raise G; one falling edge with pixel 0x77.
    Checkpoints: GPIO_CAP_STS = EMPTY and no request after each step; the DMA receives exactly [0x77]; REQDMA.
    Requirements: REQ-GPIO-024, REQ-GPIO-033.
```

### t_cap_dly

```text
Purpose: DLY = 0..3 moves the sampling point; a data change lag cycles after the falling edge of G is captured
    exactly when lag <= DLY, otherwise the previous pin value is captured.
    Software flow: for every DLY 0..3 and lag 0..4: reset, set DLY, drive a first value, send 5 pixels with that lag.
    Checkpoints: DMA bytes equal the model (exact sample or previous value per pixel); REQDMA.
    Requirements: REQ-GPIO-025.
```

### t_cap_enable_levels

```text
Purpose: the level of G at reset and at enable creates no capture and no request.
    Software flow: for G = 0/1 at reset and G = 0/1 at enable: reset, set SYNC_EN, set EN, wait, clear EN.
    Checkpoints: GPIO_CAP_STS = EMPTY and request low in all four combinations.
    Requirements: REQ-GPIO-033.
```

### t_cap_fifo_full

```text
Purpose: FIFO of 4 entries: with the DMA stalled the 5th and later pixels are dropped and OVR is set; stored
    entries keep their order; OVR is cleared by W1C.
    Software flow: six rounds with 1..8 pixels and short pixel periods: stall the DMA, send the pixels, check, release
    the DMA, check the drained bytes, clear OVR.
    Checkpoints: GPIO_CAP_STS (FULL, EMPTY, OVR, REQ) and GPIO_CAP_DATA (head) equal the model; request level; DMA bytes
      equal the first 4 pixels; OVR clears after a write of 1; REQDMA.
    Requirements: REQ-GPIO-026, REQ-GPIO-027, REQ-GPIO-031, REQ-GPIO-032.
```

### t_cap_regs

```text
Purpose: GPIO_CAP_CTL / GPIO_CAP_STS / GPIO_CAP_DATA access types and field values while the FIFO fills.
    Software flow: reset; stall the DMA; add pixels one by one; write the read-only fields; write and clear GPIO_CAP_CTL.
    Checkpoints: STS and DATA after each pixel (model); writes to read-only fields change nothing; CAP_CTL reads 0xD after
      writing all ones (DLY = 3, EN = 1, reserved 0) and 0 after clearing; STS = EMPTY after EN = 0.
    Requirements: REQ-GPIO-031, REQ-GPIO-006.
```

### t_cap_stream

```text
Purpose: a camera pixel stream reaches memory through the FIFO and the DMA, byte for byte and in order.
    Software flow: reset; DMA latency 0..6; GPIO_CAP_CTL.EN = 1, DLY = 0; send the JPEG header plus 4..24 random pixels.
    Checkpoints: DMA byte count and every byte equal the sent pixels; GPIO_CAP_STS = EMPTY; GPIO_CAP_DATA = 0;
      DMA assertions non-vacuous (REQDMA).
    Requirements: REQ-GPIO-024, REQ-GPIO-029, REQ-GPIO-030.
```

### t_cnt_basic

```text
Purpose: edge counters count the selected edge of each enabled pin, independent of the interrupt settings.
        Software flow: reset; random INT_MODE/INT_EN/INT_INJ/CNT_FALL/CNT_EN; 8..16 random pad patterns; read all counters;
        clear three counters with W1C 0xFFFF_FFFF; one more pattern; read all counters.
        Checkpoints: every counter equals the model.
        Requirements: REQ-GPIO-018.
```

### t_cnt_clear_race

```text
Purpose: a counter clear (W1C 0xFFFF_FFFF) against a count event at every alignment: "If a count event and a
        software clear happen in the same cycle, the count event wins and the new value is old value + 1 (the clear is
        lost)" (HDS v2.6).
        Software flow, for write offsets k = 0..17 and two phases: count pin 0 to 5 (INT_MODE 00, so each rising edge also
        sets RAW_INT[0]); arm the race recorder; the sixth rising edge; after k cycles write GPIO_EDGE_COUNT_0 = 0xFFFF_FFFF;
        settle; read; then clear again.
        Checkpoints (exact value per timing class). The time reference of the edge is the cycle in which the same edge sets
        RAW_INT[0]: HDS v2.7 "Update cycle" states that a counted edge is counted at the same PCLK edge as that RAW_INT set, so
        a counter with an extra pipeline stage fails here.
          - edge before the clear: 0; same cycle: 6 (old 5 + 1, clear lost); clear before the edge: 1 (counted after the clear);
          - all three classes exercised (REQCLASS). A lost count, a lost clear or a late count fails.
        Requirements: REQ-GPIO-019, REQ-GPIO-018 (HDS v2.7 update cycle).
```

### t_cnt_upper_bytes

```text
Purpose: counter values above 255 and partial W1C masks in every byte of the 32-bit counter.
        Software flow: reset; for pin 0 and one random other pin (each counter is a separate register): CNT_EN for that pin
        (rising edges); 300 + random pulses (12 PCLK wide, several OSC periods); read; W1C with masks touching bytes 1, 0
        and 1..3; read after each; W1C all; read.
        Checkpoints: count = number of pulses (> 255); after each partial W1C the value = old AND NOT mask (model); finally 0.
        Requirements: REQ-GPIO-018, REQ-GPIO-019. (The 32-bit wrap is proven by formal: props_cnt_wrap.svh.)
```

### t_combined_apb_background

```text
Purpose: APB reads of GPIO_CAP_STS / GPIO_CAP_DATA / GPIO_IN and writes of GPIO_OUT / GPIO_OE while pixels are
        in flight must not disturb the FIFO, the DMA stream or the counters.
        Software flow: reset; CNT_EN all pins (falling on 0..3); DMA latency 2; enable capture; for 24 pixels: falling edge
        of G, 1..3 random background accesses at random times, then settle.
        Checkpoints:
          - background reads are timing dependent and are NOT checks (op RDNC, not counted);
          - after every pixel, once settled: GPIO_IN = pixel, GPIO_CAP_STS = model (EMPTY, DMA served), pads = last OUT/OE;
          - at the end: DMA bytes equal the pixels (a read with a side effect or a write that changes the FIFO fails here),
            all 8 counters, final status; REQDMA.
        Requirements: REQ-GPIO-001, REQ-GPIO-024, REQ-GPIO-030, REQ-GPIO-018.
```

### t_combined_pixel_stream

```text
Purpose: the eight data pins feed the capture, the event filter and the counters at the same time.
        Software flow: reset; random INT_MODE, INT_EN, CNT_FALL, CNT_EN; random DLY and lag <= DLY; DMA latency 0..4;
        send the JPEG header plus 8..24 pixels.
        Checkpoints: DMA bytes equal the pixels; RAW_INT, INT_STA, o_gpio_int, all 8 counters, GPIO_IN and GPIO_CAP_STS
          equal the models for the same pin waveform; REQDMA.
        Requirements: REQ-GPIO-024, REQ-GPIO-012, REQ-GPIO-018, REQ-GPIO-025.
```

### t_combined_reset_in_flight

```text
Purpose: a reset while a pixel is in the strobe pipeline, the FIFO holds entries, the handshake is mid-phase and
        RAW_INT is set returns everything to reset state, and the next run starts clean.
        Software flow: reset; random INT_MODE; INT_EN and CNT_EN all; DMA latency 0..4; 2..6 pixels at random times; reset
        of both domains in the middle; settle; enable again and send 5 pixels.
        Checkpoints: request low after the reset; every register equals the model after reset (RAW_INT shows the high pins);
          only the 5 new pixels reach the DMA (no stale pixel); REQDMA.
        Requirements: REQ-GPIO-022, REQ-GPIO-028.
```

### t_dma_4phase

```text
Purpose: 4-phase request/acknowledge with an acknowledge latency of 0..8 cycles.
    Software flow: reset; DMA latency random 0..8; send 6..16 pixels with a period long enough for one service per pixel.
    Checkpoints: assertion a_dma_4phase (request held until acknowledge, falls after it, never rises while the acknowledge
      is high); DMA bytes equal the pixels; REQDMA.
    Requirements: REQ-GPIO-029, REQ-GPIO-030.
```

### t_dma_fault_ack

```text
Purpose: an acknowledge that is high while no request is pending is ignored: no request, no removal (F-001 fix).
    Software flow: reset; DMA by hand; set EN; raise the acknowledge; capture pixel 0x5A; lower the acknowledge; clear EN.
    Checkpoints: request stays low and one entry waits (STS = 0) while the acknowledge is high; the request rises after
      the acknowledge fell; GPIO_CAP_DATA = 0x5A (not removed); request low after EN = 0.
    Requirements: REQ-GPIO-029 (HDS v2.6: acknowledge-low rule for the first request).
```

### t_dma_pop_ack

```text
Purpose: the FIFO head is removed when the acknowledge rises; a read of GPIO_CAP_DATA has no side effect; the request
    timing of HDS v2.7 is exact: the request falls at the first PCLK edge that samples the acknowledge high, and rises again
    at the edge that follows the first edge that samples the acknowledge low (one PCLK cycle low after the acknowledge is seen low).
    Software flow: reset; DMA played by hand; 4 pixels (FIFO full); for each entry: read GPIO_CAP_DATA twice, raise the
    acknowledge, check the request at the next cycle, check status and head, lower the acknowledge, check the request at the
    next two cycles.
    Checkpoints: status 0x9 when full; both reads return the same head; request low in the cycle after the acknowledge is
      sampled high and stays low while it is high; after the rise the status and head show the remaining entries; after the
      acknowledge falls: request still low in the first cycle, high in the second cycle while entries remain (low when empty);
      end status EMPTY; REQDMA.
    Requirements: REQ-GPIO-029, REQ-GPIO-030 (HDS v2.7 request timing).
```

### t_dma_stall_stream

```text
Purpose: the FIFO absorbs a DMA stall of up to three pixel periods (up to 4 pixels) without loss.
    Software flow: reset; stall the DMA; send 1..4 pixels; release the DMA; send 4..10 more pixels.
    Checkpoints: every pixel reaches the DMA in order; final status EMPTY, OVR = 0; REQDMA.
    Requirements: REQ-GPIO-032, REQ-GPIO-026.
```

### t_event_filter_pulse

```text
Purpose: the glitch filter removes pulses shorter than about two OSC cycles and passes longer ones.
        Software flow: CNT_EN all pins; 14 pulses on random pins with widths 0.3..8 OSC periods; read the counter; clear it.
        Checkpoints: width <= 0.9 OSC: count 0 (one sample cannot pass a two-equal-samples filter); width >= 3 OSC: count 1;
          1.5..2.5 OSC: 0 or 1 (the HDS says "about two OSC cycles"; this range is the specification's own uncertainty).
        Requirements: REQ-GPIO-010.
```

### t_event_latency

```text
Purpose: event-to-interrupt latency "4 OSC cycles plus 4 PCLK cycles; o_gpio_int is one PCLK cycle later"
        (HDS v2.6 section on events), checked per stage instead of with a wide window.
        Software flow: INT_EN[0] = 1, rising edge; 12 times: random idle, drive pin 0 high, measure, settle, drive low, clear RAW.
        Checkpoints:
          - OSC stage: exactly 4 rising OSC edges from the pad change to the OSC-domain event flop (2-flop synchronizer,
            stability flop, capture flop);
          - PCLK stage: from that flop to o_gpio_int high exactly 5 PCLK edges (2-flop synchronizer, delayed copy, RAW_INT
            register, interrupt output register = "4 PCLK + 1"); when OSC and PCLK rising edges coincide (ratio 1 and 3 of
            this sweep) the synchronizer can take the value on the coincident edge, so 4 or 5;
          - an extra pipeline stage anywhere in the bus path fails the PCLK check.
        Observation: the OSC-domain flop dut.u_gpio_misc_0.reg_event_in is read (not driven) to split the two stages.
        Requirements: REQ-GPIO-011.
```

### t_gpio_in_path

```text
Purpose: GPIO_IN readback latency: 3 PCLK stages with SYNC_EN = 1, 1 stage with SYNC_EN = 0; SYNC_EN only
        affects GPIO_IN.
        Software flow: for two pins and SYNC_EN 1/0/1: toggle the pin and measure the cycles until the readback net
        changes; read GPIO_IN; then 4 rounds of random SYNC_EN and pad patterns.
        Checkpoints: latency exactly 3 or 1 PCLK; GPIO_IN equals the pad (model).
        Requirements: REQ-GPIO-009.
```

### t_int_inject

```text
Purpose: INT_INJ sets RAW_INT every cycle; a W1C while the injection is set is lost; after the injection is
        removed the W1C works ("Clear INT_INJ before clearing RAW_INT").
        Software flow: reset; INT_EN = 0xFF; 6 rounds: random INT_INJ, W1C all, INT_INJ = 0, W1C all.
        Checkpoints: RAW_INT, INT_STA, o_gpio_int after every write (model).
        Requirements: REQ-GPIO-015.
```

### t_int_level

```text
Purpose: level modes set RAW_INT every cycle while the level is active, so a W1C is lost while active and works after.
        Software flow: reset; INT_EN = 0xFF; random high/low level mode per pin; 5 pad patterns, each followed by W1C of all bits.
        Checkpoints: RAW_INT, INT_STA, o_gpio_int before and after each W1C (model).
        Requirements: REQ-GPIO-016, REQ-GPIO-013.
```

### t_int_mask

```text
Purpose: INT_EN masks only the outputs: RAW_INT records events whatever INT_EN is, INT_STA = RAW & EN.
        Software flow: reset; edge modes; 8 rounds of a pad pattern, a random INT_EN, optionally a random W1C of RAW_INT.
        Checkpoints: RAW_INT, INT_STA, o_gpio_int after every step (model).
        Requirements: REQ-GPIO-014.
```

### t_int_modes

```text
Purpose: the four interrupt modes (00 rising, 01 falling, 10 high level, 11 low level) per pin.
        Software flow: reset; random INT_MODE and INT_EN; 8 random pad patterns; after some of them a random W1C of RAW_INT.
        Checkpoints: RAW_INT, INT_STA and o_gpio_int after every step equal the model (settled values); GPIO_IN at the end.
        Requirements: REQ-GPIO-012, REQ-GPIO-014, REQ-GPIO-016.
```

### t_osc_reset_only

```text
Purpose: a reset of the OSC domain alone with a steady pad makes no event and no count (BUG-002 fix); a real
        change during the OSC reset is reported afterwards.
        Software flow: CNT_EN all pins (falling on pins 4..7); set a pad pattern; clear RAW and counters; three OSC-only
        resets of 1..8 cycles; then an OSC-only reset with a pad change in the middle.
        Checkpoints: RAW_INT and all counters unchanged after each steady reset; after the reset with a change, RAW_INT
          and counters equal the model (one event per changed pin).
        Requirements: REQ-GPIO-021.
```

### t_ovr_w1c_race

```text
Purpose: OVR set by hardware (a drop) in the same cycle as a software W1C of OVR: hardware wins (OVR stays 1).
    Software flow, repeated for write offsets k = 0..23 and two phases:
      1. Reset; stall the DMA; enable capture; fill the FIFO with 4 pixels (FIFO full, OVR = 0).
      2. Arm the race recorder; send a 5th pixel (it is dropped and sets OVR a few cycles later); after k cycles write
         GPIO_CAP_STS = 0x2 (W1C of OVR).
      3. Read GPIO_CAP_STS.
    Checkpoints (exact value per timing class, the class is the order of the drop and of the W1C seen by the testbench):
      - drop before the W1C: 0x9 (FULL, REQ, OVR cleared); same cycle: 0xB (OVR kept, hardware wins); W1C before the drop: 0xB;
      - all three classes exercised (REQCLASS).
    Requirements: REQ-GPIO-027.
```

### t_pad_out_oe

```text
Purpose: pad outputs follow GPIO_OUT/GPIO_OE; the input readback GPIO_IN is the pad, not gated by the output enable.
    Software flow:
      1. Reset. 60 times: write GPIO_OUT or GPIO_OE with a random value, drive a random pad value, read GPIO_IN.
      2. Drive every pin (OE = 0xFF, OUT = 0) and read GPIO_IN for six pad patterns.
    Checkpoints: o_gpio_pad_out / o_gpio_pad_oe equal the written values (also while the pads toggle); GPIO_IN = pad.
    Requirements: REQ-GPIO-008.
```

### t_raw_int_race

```text
Purpose: a hardware set of RAW_INT[0] (single rising-edge event) in the same cycle as a software W1C of bit 0:
        "Hardware set has priority over software clear in the same cycle" (HDS v2.6).
        Software flow, for write offsets k = 0..29 and two OSC/PCLK phases:
          1. Pin 0 low and settled, RAW_INT[0] cleared, INT_EN[0] = 1, mode rising edge.
          2. Arm the race recorder; drive pin 0 high; after k cycles write RAW_INT = 0x1 (W1C bit 0).
          3. Read RAW_INT; drive pin 0 low; clear RAW_INT.
        Checkpoints (exact value per timing class; the class is the order of the hardware set and of the W1C, seen by the
        testbench on the CSR inputs):
          - set before the W1C: RAW_INT = 0; same cycle: 1 (hardware wins); W1C before the set: 1;
          - all three classes exercised (REQCLASS).
        Requirements: REQ-GPIO-013.
```

### t_raw_int_w1c

```text
Purpose: W1C of RAW_INT clears only the bits written with 1 (edge modes, settled values).
        Software flow: reset; INT_EN = 0xFF; 8 rounds: pad pattern, W1C of a random mask, W1C of all bits.
        Checkpoints: RAW_INT, INT_STA, o_gpio_int after each step (model).
        Requirements: REQ-GPIO-013. (Same-cycle hardware set against W1C: t_raw_int_race.)
```

### t_reg_map_generated

```text
Purpose: every register of the map has the reset value and access type of the register description.
    Software flow:
      1. Reset; read every register.
      2. For every register write all ones, all zeros and two random words (read-only registers included); read back each time.
      3. Read every register again.
    Checkpoints:
      - each read equals the register model (reset value, rw/ro/w1c behaviour, reserved bits 0).
    Requirements: REQ-GPIO-006, REQ-GPIO-007.
```

### t_reg_reset_reserved

```text
Purpose: reserved bits read 0 and ignore writes; reset values are exact.
    Software flow:
      1. Reset; read all registers.
      2. Write 0xFFFF_FFFF to every register; read all registers.
    Checkpoints:
      - reset values; reserved bits stay 0 after the all-ones writes; rw fields take the written bits; w1c fields clear.
    Requirements: REQ-GPIO-006, REQ-GPIO-022.
```

### t_reset_event

```text
Purpose: a reset of both domains with a pad already high gives one rising event (RAW_INT set) and no count.
        Software flow: for four pad patterns: drive the pattern, reset both domains, settle, read RAW_INT, INT_STA, counters.
        Checkpoints: RAW_INT = the high pins (model); INT_STA = 0 (INT_EN = 0 after reset); all counters 0 (CNT_EN = 0).
        Requirements: REQ-GPIO-020, REQ-GPIO-022.
```

### t_version

```text
Purpose: GPIO_VERSION reads the release number.
    Software flow: reset, read GPIO_VERSION.
    Checkpoints: GPIO_VERSION = 0x0001_0001 (major 1, minor 1).
    Requirements: REQ-GPIO-007.
```

### t_wake_alias

```text
Purpose: o_gpio_wake_int is an alias of o_gpio_int (HDS v2.6, BUG-004 decision).
        Software flow: the flow of t_int_mask, then INT_INJ = 0xFF, then INT_INJ = 0 and RAW_INT cleared.
        Checkpoints: assertion a_wake_alias on every cycle (wake equals interrupt); RAW/STA/o_gpio_int at each step.
        Requirements: REQ-GPIO-017.
```

### t_csr_async_access

```text
Testcase     : t_csr_async_access (configuration cfg_async_csr)
Purpose      : the CSR in asynchronous mode (PARA_ASYNCHRONOUS = 1) is accessible over APB across an asynchronous register clock.
Software flow:
  1. Instantiate m_legacy_gpio_csr alone; APB clock 100 MHz, register clock from +REGHALF (asynchronous); reset both.
  2. Read every read/write register (reset values).
  3. 80 times: write a random word with a random PSTRB to a random read/write register, wait 0..6 cycles, read it back.
Checkpoints  :
  - reset value of every read/write register (register description)
  - every readback equals the last written value, masked by the byte strobes and the field widths
Requirements : REQ-GPIO-023
Expected values come from the register description, never from the RTL. Pass rule: any mismatch prints TB_RESULT: FAIL.
Original description: CSR in asynchronous mode (PARA_ASYNCHRONOUS = 1), configuration cfg_async_csr (plan test t_csr_async_access, REQ-GPIO-023). Random APB reads and writes of the read/write registers across an asynchronous register clock; the expected value is the last written value masked by the byte strobes and the field widths of the register description. +SEED, +REGHALF (ns).
```

## 2. Directed testbenches (13 of the capture change, 9 of the bug-fix step)

### bugfix/tb_basic_modes.sv

```text
Testcase     : tb_basic_modes
Purpose      : Falling-edge mode (pin 3) and high-level mode (pin 2) of the interrupt.
Software flow:
  1. INT_MODE: pin 2 high level (10), pin 3 falling edge (01).
  2. Raise pads 2 and 3; read RAW_INT.
  3. Lower pad 3; read RAW_INT.
  4. W1C RAW_INT bit 2 while pad 2 is still high; read.
  5. Lower pad 2; W1C bits 2 and 3; read.
Checkpoints  :
  - falling mode: no event on the rise, event on the fall
  - level mode: pending while high, a W1C is lost while the level stays active, all clear after the level is removed and cleared
Requirements : REQ-GPIO-012, REQ-GPIO-016
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### bugfix/tb_basic_reset_event.sv

```text
Testcase     : tb_basic_reset_event
Purpose      : A pad that is high when the reset is released gives a rising event (documented reset behaviour).
Software flow:
  1. Drive pad pin 0 high; reset both domains; release.
  2. Read RAW_INT; W1C RAW_INT; read again.
Checkpoints  :
  - RAW_INT[0] = 1 after reset with the pad high
  - RAW_INT[0] = 0 after the W1C
Requirements : REQ-GPIO-020
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### bugfix/tb_feature_async_csr.sv

```text
Testcase     : tb_feature_async_csr
Purpose      : BUG-001: the CSR in asynchronous mode (PARA_ASYNCHRONOUS = 1) elaborates with the shipped synchronizer and its APB access works.
Software flow:
  1. Instantiate m_legacy_gpio_csr with PARA_ASYNCHRONOUS = 1, APB clock 100 MHz and register clock about 38 MHz.
  2. Write GPIO_OUT = 0xA5 and GPIO_OE = 0x3C over APB; observe the register outputs; read both back.
Checkpoints  :
  - register outputs in the register clock domain hold 0xA5 and 0x3C
  - APB readback through the asynchronous path returns the written values
Requirements : REQ-GPIO-023
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### bugfix/tb_feature_osc_reset_level_mode.sv

```text
Testcase     : tb_feature_osc_reset_level_mode
Purpose      : BUG-002: a level-low interrupt on a pad that is high is not pending after an OSC-only reset.
Software flow:
  1. Pad pin 4 high; INT_MODE pin 4 = low level (11); W1C RAW_INT bit 4; read RAW_INT.
  2. Reset only the OSC domain for 3 cycles; wait; read RAW_INT.
Checkpoints  :
  - no low-level event before and after the OSC-only reset
Requirements : REQ-GPIO-021, REQ-GPIO-016
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### bugfix/tb_feature_osc_reset_no_false_event.sv

```text
Testcase     : tb_feature_osc_reset_no_false_event
Purpose      : BUG-002: a reset of the OSC domain alone with a steady pad makes no event and no count; later real edges still count.
Software flow:
  1. CNT_EN on two pins (rising on pin 6, falling on pin 7), steady pad; read both counters.
  2. Reset only the OSC domain for 3 cycles; read both counters.
  3. Make one real rising and one real falling edge; read both counters.
Checkpoints  :
  - counters 0 before and after the OSC-only reset (no false event)
  - each counter = 1 after the real edges
Requirements : REQ-GPIO-021
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### bugfix/tb_feature_sync_en_default.sv

```text
Testcase     : tb_feature_sync_en_default
Purpose      : BUG-003: GPIO_CTL resets to 0xFF and GPIO_IN is synchronized by default.
Software flow:
  1. Reset; read GPIO_CTL.
  2. Drive pad pin 5 and sample GPIO_IN one cycle later and after settling.
Checkpoints  :
  - GPIO_CTL = 0xFF
  - GPIO_IN is not a direct (one-stage) sample of the pad
  - GPIO_IN pin 5 shows the pad after the synchronizer
Requirements : REQ-GPIO-009, REQ-GPIO-022
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_basic_int_count.sv

```text
Testcase     : tb_basic_int_count
Purpose      : Rising-edge interrupt, W1C clear, interrupt output, injection and the edge counter.
Software flow:
  1. INT_EN = pin 2, CNT_EN = pin 1.
  2. Raise pad pin 2; read RAW_INT and INT_STA; observe o_gpio_int.
  3. W1C RAW_INT bit 2; observe o_gpio_int.
  4. Set INT_INJ pin 3; read RAW_INT.
  5. Toggle pin 1 three times (rising edges); read GPIO_EDGE_COUNT_1.
Checkpoints  :
  - RAW_INT[2] and INT_STA[2] set after the edge; o_gpio_int high
  - W1C clears RAW_INT[2]; o_gpio_int low
  - injection sets RAW_INT[3]
  - counter of pin 1 = 3
Requirements : REQ-GPIO-012, REQ-GPIO-013, REQ-GPIO-014, REQ-GPIO-015, REQ-GPIO-018
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_basic_io_path.sv

```text
Testcase     : tb_basic_io_path
Purpose      : Output enable, output data, input readback, byte strobes and unmapped reads.
Software flow:
  1. Write GPIO_OUT = 0xA5 and GPIO_OE = 0xFF; read GPIO_OUT.
  2. Write GPIO_OUT with PSTRB = 0010 (lane 1 only), then PSTRB = 0001.
  3. Drive pad pin 5 high and low; read GPIO_IN.
  4. Read an unmapped and an unaligned address.
Checkpoints  :
  - o_gpio_pad_out = 0xA5, o_gpio_pad_oe = 0xFF, readback 0xA5
  - a lane-1 write does not change bits [7:0]; a lane-0 write does
  - GPIO_IN pin 5 follows the pad
  - unmapped and unaligned reads return 0
Requirements : REQ-GPIO-002, REQ-GPIO-003, REQ-GPIO-008, REQ-GPIO-009
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_basic_reset_regs.sv

```text
Testcase     : tb_basic_reset_regs
Purpose      : Reset values and read-only behaviour of the registers that existed before the capture change.
Software flow:
  1. Reset the IP; leave the pads at 0.
  2. Read GPIO_OE, GPIO_OUT, GPIO_IN, RAW_INT, INT_STA, INT_EN, INT_INJ, INT_MODE, CNT_EN, CNT_FALL, GPIO_EDGE_COUNT_0/7, GPIO_VERSION.
  3. Observe o_gpio_pad_oe, o_gpio_pad_out and o_gpio_int.
Checkpoints  :
  - every register equals its reset value from the register table (0, version major 1)
  - pads and interrupt output are 0 after reset
Requirements : REQ-GPIO-006, REQ-GPIO-007, REQ-GPIO-022
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_feature_4phase.sv

```text
Testcase     : tb_feature_4phase
Purpose      : 4-phase request/acknowledge for DMA acknowledge latencies of 1, 3 and 6 PCLK cycles.
Software flow:
  1. For each latency: enable capture, send 6 pixels, let the DMA model serve them.
  2. Wait for the end of the transfer.
Checkpoints  :
  - 6 bytes in order per latency
  - request count = 6; no protocol error (request held until acknowledge, falls after it, not raised while it is high)
  - request low at the end
Requirements : REQ-GPIO-029, REQ-GPIO-030
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_feature_abort_enable.sv

```text
Testcase     : tb_feature_abort_enable
Purpose      : Clearing EN flushes the FIFO and the request, keeps OVR, and leaves no stale pixel for the next enable.
Software flow:
  1. Enable capture; DMA stalled; send 5 pixels (FIFO full, OVR set).
  2. Clear EN (abort); check; clear OVR.
  3. Enable again and send 2 pixels with the DMA running.
Checkpoints  :
  - status before abort 0xB
  - after abort: request low, CAP_STS empty with OVR kept, CAP_DATA = 0, no stale request
  - OVR cleared by W1C
  - after the restart exactly the 2 new pixels arrive; no protocol error
Requirements : REQ-GPIO-028, REQ-GPIO-027
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_feature_default_idle.sv

```text
Testcase     : tb_feature_default_idle
Purpose      : After reset the capture is off, the FIFO is empty and no request is raised, even when G toggles.
Software flow:
  1. Reset; observe o_gpio_dma_req; read GPIO_CAP_CTL, GPIO_CAP_STS, GPIO_CAP_DATA.
  2. SYNC_EN = 0xFF; send strobe falling edges with EN = 0.
  3. Read GPIO_CAP_STS; observe the request during the whole sequence.
Checkpoints  :
  - request low; CAP_CTL = 0; CAP_STS = 0x4 (EMPTY); CAP_DATA = 0
  - after strobes with EN = 0: CAP_STS still 0x4 and no request was ever seen
Requirements : REQ-GPIO-024, REQ-GPIO-033, REQ-GPIO-022
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_feature_dly.sv

```text
Testcase     : tb_feature_dly
Purpose      : The strobe delay DLY moves the sampling instant: data that lag G by L cycles need DLY >= L.
Software flow:
  1. For L = 0..3 with DLY = L: send 6 pixels whose data change L cycles after the falling edge of G.
  2. With L = 2 and DLY = 1: send 4 pixels.
Checkpoints  :
  - DLY = L: the 6 bytes equal the pixels
  - L = 2, DLY = 1: each byte is the previous pin value (first byte 0)
Requirements : REQ-GPIO-025
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_feature_fifo_decouple.sv

```text
Testcase     : tb_feature_fifo_decouple
Purpose      : A DMA stall of three pixel periods loses no pixel; the request stays up until the DMA acknowledges.
Software flow:
  1. Enable capture; DMA stalled; send 4 pixels (the 4th three pixel periods after the 1st).
  2. Check the request and status; release the DMA; wait for the drain.
Checkpoints  :
  - request high while stalled and still high without acknowledge
  - CAP_STS = 0x9 (FULL, REQ, no OVR); head = first pixel
  - after the drain: all 4 bytes in order, status empty, request count and protocol clean
Requirements : REQ-GPIO-032, REQ-GPIO-026, REQ-GPIO-029
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_feature_overrun.sv

```text
Testcase     : tb_feature_overrun
Purpose      : A pixel that arrives with the FIFO full is dropped and sets OVR; the stored pixels stay intact; OVR is W1C.
Software flow:
  1. Enable capture; DMA stalled; send more than 4 pixels.
  2. Read GPIO_CAP_STS; release the DMA; read again.
  3. Write 0 to OVR, then write 1 to OVR.
Checkpoints  :
  - CAP_STS = FULL, OVR, REQ while stalled
  - the first 4 pixels arrive in order; OVR stays set after the drain
  - writing 0 keeps OVR; writing 1 clears it
Requirements : REQ-GPIO-026, REQ-GPIO-027
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_feature_pixel_stream.sv

```text
Testcase     : tb_feature_pixel_stream
Purpose      : A stream of 16 pixels (JPEG header pattern FF D8 FF E0 ...), one byte per falling edge of G, reaches memory in order.
Software flow:
  1. SYNC_EN = 0xFF; GPIO_CAP_CTL.EN = 1, DLY = 0; DMA model on (APB read of GPIO_CAP_DATA, then 4-phase acknowledge).
  2. Camera model: G low while HREF high, data change at the falling edge; send 16 pixels.
  3. Wait; read GPIO_CAP_STS.
Checkpoints  :
  - DMA received 16 bytes equal to the sent pixels, in order
  - 16 request rises; no 4-phase protocol error
  - CAP_STS = 0x4 (EMPTY, OVR 0)
Requirements : REQ-GPIO-024, REQ-GPIO-029, REQ-GPIO-030
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_feature_pop_on_ack.sv

```text
Testcase     : tb_feature_pop_on_ack
Purpose      : The FIFO entry is removed when the acknowledge rises (decision D-2); the request is released at once and raised again only after the acknowledge is low.
Software flow:
  1. Enable capture with the DMA played by hand; send 4 pixels.
  2. Read status and head; raise the acknowledge; check; lower it; check.
  3. Drain the remaining entries.
Checkpoints  :
  - status FULL+REQ before the acknowledge; head = first pixel
  - after the acknowledge rise: request low, head = next pixel, status not full, no new request while the acknowledge is high
  - request again after the acknowledge is low
  - remaining bytes in order; no protocol error
Requirements : REQ-GPIO-029, REQ-GPIO-030
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_feature_regs.sv

```text
Testcase     : tb_feature_regs
Purpose      : Access types of the capture registers: rw fields, read-only status, W1C flag, reserved bits, byte strobes.
Software flow:
  1. Write and read GPIO_CAP_CTL (EN, DLY, reserved bits), with lane 0 and with another lane only.
  2. Write GPIO_CAP_STS read-only fields and GPIO_CAP_DATA.
  3. Read the word after GPIO_CAP_DATA (unmapped).
Checkpoints  :
  - CAP_CTL reads the written EN/DLY; reserved bits read 0; a write on another lane changes nothing; a lane-0 write of 0 clears
  - read-only CAP_STS fields and CAP_DATA ignore writes
  - the next word reads 0
Requirements : REQ-GPIO-031, REQ-GPIO-006, REQ-GPIO-002
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

### dma_gpio_to_mem/tb_feature_version_minor.sv

```text
Testcase     : tb_feature_version_minor
Purpose      : GPIO_VERSION reports minor version 1 after the capture change.
Software flow:
  1. Reset; read GPIO_VERSION.
Checkpoints  :
  - GPIO_VERSION = 0x0001_0001
Requirements : REQ-GPIO-007
Expected values come from the HDS v2.6 / register table, never from the RTL.
Pass rule    : every check prints TB_RESULT: PASS; any mismatch prints TB_RESULT: FAIL and the run fails.
```

- `bugfix/basic_reset_regs` reuses `dma_gpio_to_mem/tb_basic_reset_regs.sv` (same header).
- `bugfix/basic_io_path` reuses `dma_gpio_to_mem/tb_basic_io_path.sv` (same header).
- `bugfix/basic_int_count` reuses `dma_gpio_to_mem/tb_basic_int_count.sv` (same header).
