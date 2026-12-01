#!/usr/bin/env python3
"""Event, interrupt, counter and combined test generators (plan tests t_int_*, t_cnt_*, t_event_*, t_combined_*).

Purpose : second part of the testcase generators; imported by gen_vectors.py (not run alone).
Usage   : from gen_events import make, EVENT_TESTS, osc_half_ns
Inputs  : V writer and models of gen_vectors.py / gpio_model.py; every expected value comes from the models or from the
          HDS v2.6 text quoted in the test header.
Outputs : operations appended to the vector writer.
Testcase headers: purpose, software flow, checkpoints and requirements of every test (revised 2026-11-24 after
          review/GPIO_testcase_audit_2026-11-24.md).
Exit    : not a command.
"""
OFF_CAP_CTL, OFF_CAP_STS, OFF_CAP_DATA = 0x03C, 0x040, 0x044
OFF_OE, OFF_OUT = 0x010, 0x014
OFF_IN, OFF_CTL, OFF_RAW, OFF_STA, OFF_EN, OFF_INJ, OFF_MODE, OFF_CNT_EN, OFF_CNT_FALL = 0x018, 0x01C, 0x020, 0x024, 0x028, 0x02C, 0x030, 0x034, 0x038
JPEG = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0x00, 0x00, 0x01]
EVENT_TESTS = ('t_event_filter_pulse', 't_event_latency')
OSC_HALVES = [1.7, 2.9, 5.0, 11.5, 15.0]   # ns; with a PCLK period of 10 ns the ratios are 0.34, 0.58, 1, 2.3, 3 (verification choice Q-005)
SETTLE = 70
PCLK_HALF = 5.0


def osc_half_ns(test, seed):
    if test in EVENT_TESTS or test in ('t_osc_reset_only', 't_gpio_in_path', 't_combined_pixel_stream'):
        return OSC_HALVES[(seed - 1) % len(OSC_HALVES)]
    return 10.0


def osc_pclk_edges_coincide(osc_half):
    """True when a rising OSC edge can fall on a rising PCLK edge (OSC posedges at osc_half + 2k*osc_half, PCLK posedges at
    5 + 10m ns). Then the bus synchronizer may take the new OSC value on the coincident edge, one PCLK earlier."""
    ps_o, ps_p = int(round(osc_half * 1000)), int(PCLK_HALF * 1000)
    for k in range(0, 2000):
        t = ps_o + 2 * ps_o * k
        if (t - ps_p) % (2 * ps_p) == 0:
            return True
    return False


def make(gv):
    """Build the generator functions with the helpers of gen_vectors (passed in to avoid a circular import)."""
    CapModel, start, rd_all, check_dma = gv.CapModel, gv.start, gv.rd_all, gv.check_dma
    RACE_CNT, RACE_RAW, RACE_CNT_BY_RAW = gv.RACE_CNT, gv.RACE_RAW, gv.RACE_CNT_BY_RAW

    def wr(v, reg, off, data, strb=0xF):
        v.w(off, data, strb)
        reg.write(off, data, strb)
        v.wait(6)

    def padto(v, reg, newpad):
        v.pad(newpad)
        reg.pad_set(newpad)
        v.wait(SETTLE)

    def chk_irq(v, reg):
        v.r(OFF_RAW, reg.read(OFF_RAW)); v.r(OFF_STA, reg.read(OFF_STA)); v.chkint(1 if reg.int_out() else 0)

    def t_int_modes(v, reg, rng):
        """Purpose: the four interrupt modes (00 rising, 01 falling, 10 high level, 11 low level) per pin.
        Software flow: reset; random INT_MODE and INT_EN; 8 random pad patterns; after some of them a random W1C of RAW_INT.
        Checkpoints: RAW_INT, INT_STA and o_gpio_int after every step equal the model (settled values); GPIO_IN at the end.
        Requirements: REQ-GPIO-012, REQ-GPIO-014, REQ-GPIO-016."""
        start(v, reg)
        wr(v, reg, OFF_MODE, rng.getrandbits(16))
        wr(v, reg, OFF_EN, rng.getrandbits(8))
        v.wait(SETTLE)
        chk_irq(v, reg)
        for _ in range(8):
            padto(v, reg, rng.getrandbits(8))
            chk_irq(v, reg)
            if rng.random() < 0.6:
                wr(v, reg, OFF_RAW, rng.getrandbits(8))
                v.wait(20)
                chk_irq(v, reg)
        v.r(OFF_IN, reg.read(OFF_IN))

    def t_int_mask(v, reg, rng):
        """Purpose: INT_EN masks only the outputs: RAW_INT records events whatever INT_EN is, INT_STA = RAW & EN.
        Software flow: reset; edge modes; 8 rounds of a pad pattern, a random INT_EN, optionally a random W1C of RAW_INT.
        Checkpoints: RAW_INT, INT_STA, o_gpio_int after every step (model).
        Requirements: REQ-GPIO-014."""
        start(v, reg)
        wr(v, reg, OFF_MODE, 0x5555 & rng.getrandbits(16))
        for _ in range(8):
            padto(v, reg, rng.getrandbits(8))
            wr(v, reg, OFF_EN, rng.getrandbits(8))
            v.wait(20)
            chk_irq(v, reg)
            if rng.random() < 0.5:
                wr(v, reg, OFF_RAW, rng.getrandbits(8)); v.wait(20); chk_irq(v, reg)

    def t_wake_alias(v, reg, rng):
        """Purpose: o_gpio_wake_int is an alias of o_gpio_int (HDS v2.6, BUG-004 decision).
        Software flow: the flow of t_int_mask, then INT_INJ = 0xFF, then INT_INJ = 0 and RAW_INT cleared.
        Checkpoints: assertion a_wake_alias on every cycle (wake equals interrupt); RAW/STA/o_gpio_int at each step.
        Requirements: REQ-GPIO-017."""
        t_int_mask(v, reg, rng)
        wr(v, reg, OFF_INJ, 0xFF); v.wait(20); chk_irq(v, reg)
        wr(v, reg, OFF_INJ, 0); wr(v, reg, OFF_RAW, 0xFF); v.wait(20); chk_irq(v, reg)

    def t_int_inject(v, reg, rng):
        """Purpose: INT_INJ sets RAW_INT every cycle; a W1C while the injection is set is lost; after the injection is
        removed the W1C works ("Clear INT_INJ before clearing RAW_INT").
        Software flow: reset; INT_EN = 0xFF; 6 rounds: random INT_INJ, W1C all, INT_INJ = 0, W1C all.
        Checkpoints: RAW_INT, INT_STA, o_gpio_int after every write (model).
        Requirements: REQ-GPIO-015."""
        start(v, reg)
        wr(v, reg, OFF_EN, 0xFF)
        for _ in range(6):
            wr(v, reg, OFF_INJ, rng.getrandbits(8)); v.wait(20); chk_irq(v, reg)
            wr(v, reg, OFF_RAW, 0xFF); v.wait(20); chk_irq(v, reg)
            wr(v, reg, OFF_INJ, 0); v.wait(10)
            wr(v, reg, OFF_RAW, 0xFF); v.wait(20); chk_irq(v, reg)

    def t_int_level(v, reg, rng):
        """Purpose: level modes set RAW_INT every cycle while the level is active, so a W1C is lost while active and works after.
        Software flow: reset; INT_EN = 0xFF; random high/low level mode per pin; 5 pad patterns, each followed by W1C of all bits.
        Checkpoints: RAW_INT, INT_STA, o_gpio_int before and after each W1C (model).
        Requirements: REQ-GPIO-016, REQ-GPIO-013."""
        start(v, reg)
        wr(v, reg, OFF_EN, 0xFF)
        lv = [rng.choice((2, 3)) for _ in range(8)]
        wr(v, reg, OFF_MODE, sum(m << (2 * i) for i, m in enumerate(lv)))
        v.wait(SETTLE); chk_irq(v, reg)
        for pat in (0xFF, 0x00, rng.getrandbits(8), 0xFF, 0x00):
            padto(v, reg, pat)
            chk_irq(v, reg)
            wr(v, reg, OFF_RAW, 0xFF); v.wait(20)
            chk_irq(v, reg)

    def t_raw_int_w1c(v, reg, rng):
        """Purpose: W1C of RAW_INT clears only the bits written with 1 (edge modes, settled values).
        Software flow: reset; INT_EN = 0xFF; 8 rounds: pad pattern, W1C of a random mask, W1C of all bits.
        Checkpoints: RAW_INT, INT_STA, o_gpio_int after each step (model).
        Requirements: REQ-GPIO-013. (Same-cycle hardware set against W1C: t_raw_int_race.)"""
        start(v, reg)
        wr(v, reg, OFF_EN, 0xFF)
        for _ in range(8):
            padto(v, reg, rng.getrandbits(8))
            chk_irq(v, reg)
            wr(v, reg, OFF_RAW, rng.getrandbits(8)); v.wait(20)
            chk_irq(v, reg)
            wr(v, reg, OFF_RAW, 0xFF); v.wait(20)
            chk_irq(v, reg)

    def t_raw_int_race(v, reg, rng):
        """Purpose: a hardware set of RAW_INT[0] (single rising-edge event) in the same cycle as a software W1C of bit 0:
        "Hardware set has priority over software clear in the same cycle" (HDS v2.6).
        Software flow, for write offsets k = 0..29 and two OSC/PCLK phases:
          1. Pin 0 low and settled, RAW_INT[0] cleared, INT_EN[0] = 1, mode rising edge.
          2. Arm the race recorder; drive pin 0 high; after k cycles write RAW_INT = 0x1 (W1C bit 0).
          3. Read RAW_INT; drive pin 0 low; clear RAW_INT.
        Checkpoints (exact value per timing class; the class is the order of the hardware set and of the W1C, seen by the
        testbench on the CSR inputs):
          - set before the W1C: RAW_INT = 0; same cycle: 1 (hardware wins); W1C before the set: 1;
          - all three classes exercised (REQCLASS).
        Requirements: REQ-GPIO-013."""
        start(v, reg)
        wr(v, reg, OFF_EN, 0x01)
        v.wait(SETTLE)
        for k, ph in [(k, p) for k in range(0, 30) for p in (0, 1)]:
            v.wait(ph)
            v.racearm(RACE_RAW)
            v.op(25, 0, 1)
            v.wait(k)
            v.w(OFF_RAW, 0x1)
            v.wait(SETTLE)
            v.rdclass(OFF_RAW, RACE_RAW, before=0x0, same=0x1, after=0x1)
            v.op(25, 0, 0); v.wait(SETTLE)
            v.w(OFF_RAW, 0xFF); v.wait(6)
        v.reqclass(RACE_RAW)

    def t_cnt_basic(v, reg, rng):
        """Purpose: edge counters count the selected edge of each enabled pin, independent of the interrupt settings.
        Software flow: reset; random INT_MODE/INT_EN/INT_INJ/CNT_FALL/CNT_EN; 8..16 random pad patterns; read all counters;
        clear three counters with W1C 0xFFFF_FFFF; one more pattern; read all counters.
        Checkpoints: every counter equals the model.
        Requirements: REQ-GPIO-018."""
        start(v, reg)
        wr(v, reg, OFF_MODE, rng.getrandbits(16))
        wr(v, reg, OFF_EN, rng.getrandbits(8))
        wr(v, reg, OFF_INJ, rng.getrandbits(8) & rng.getrandbits(8))
        wr(v, reg, OFF_CNT_FALL, rng.getrandbits(8))
        wr(v, reg, OFF_CNT_EN, rng.getrandbits(8))
        v.wait(SETTLE)
        for _ in range(rng.randint(8, 16)):
            padto(v, reg, rng.getrandbits(8))
        for pin in range(8):
            v.r(0x100 + 4 * pin, reg.count(pin))
        for pin in rng.sample(range(8), 3):
            wr(v, reg, 0x100 + 4 * pin, 0xFFFFFFFF)
            v.r(0x100 + 4 * pin, reg.count(pin))
        padto(v, reg, rng.getrandbits(8))
        for pin in range(8):
            v.r(0x100 + 4 * pin, reg.count(pin))

    def t_cnt_upper_bytes(v, reg, rng):
        """Purpose: counter values above 255 and partial W1C masks in every byte of the 32-bit counter.
        Software flow: reset; for pin 0 and one random other pin (each counter is a separate register): CNT_EN for that pin
        (rising edges); 300 + random pulses (12 PCLK wide, several OSC periods); read; W1C with masks touching bytes 1, 0
        and 1..3; read after each; W1C all; read.
        Checkpoints: count = number of pulses (> 255); after each partial W1C the value = old AND NOT mask (model); finally 0.
        Requirements: REQ-GPIO-018, REQ-GPIO-019. (The 32-bit wrap is proven by formal: props_cnt_wrap.svh.)"""
        start(v, reg)
        for pin in (0, rng.randint(1, 7)):
            wr(v, reg, OFF_CNT_EN, 1 << pin)
            v.wait(SETTLE)
            n = 300 + rng.randint(0, 200)
            for _ in range(n):
                v.op(25, pin, 1); v.wait(12); v.op(25, pin, 0); v.wait(12)
                reg.pad_set(reg.pad | (1 << pin)); reg.pad_set(reg.pad & ~(1 << pin))
            v.wait(SETTLE)
            addr = 0x100 + 4 * pin
            v.r(addr, reg.count(pin))
            for mask in (0x00000100, 0x00000004 | 0x00000080, rng.getrandbits(32) | 0x0000FF00):
                wr(v, reg, addr, mask)
                v.r(addr, reg.count(pin))
            wr(v, reg, addr, 0xFFFFFFFF)
            v.r(addr, 0)

    def t_gpio_in_path(v, reg, rng):
        """Purpose: GPIO_IN readback latency: 3 PCLK stages with SYNC_EN = 1, 1 stage with SYNC_EN = 0; SYNC_EN only
        affects GPIO_IN.
        Software flow: for two pins and SYNC_EN 1/0/1: toggle the pin and measure the cycles until the readback net
        changes; read GPIO_IN; then 4 rounds of random SYNC_EN and pad patterns.
        Checkpoints: latency exactly 3 or 1 PCLK; GPIO_IN equals the pad (model).
        Requirements: REQ-GPIO-009."""
        start(v, reg)
        for pin in (rng.randint(0, 7), rng.randint(0, 7)):
            for sync in (1, 0, 1):
                wr(v, reg, OFF_CTL, 0xFF if sync else 0x00)
                v.wait(SETTLE)
                lvl = 0 if (reg.pad >> pin) & 1 else 1
                newpad = (reg.pad & ~(1 << pin)) | (lvl << pin)
                v.op(23, pin, lvl, 20)
                reg.pad_set(newpad)
                v.chklat(3 if sync else 1, 3 if sync else 1)
                v.wait(SETTLE)
                v.r(OFF_IN, reg.read(OFF_IN))
        for _ in range(4):
            wr(v, reg, OFF_CTL, rng.getrandbits(8))
            padto(v, reg, rng.getrandbits(8))
            v.r(OFF_IN, reg.read(OFF_IN))

    def t_event_filter_pulse(v, reg, rng, osc_half=10.0):
        """Purpose: the glitch filter removes pulses shorter than about two OSC cycles and passes longer ones.
        Software flow: CNT_EN all pins; 14 pulses on random pins with widths 0.3..8 OSC periods; read the counter; clear it.
        Checkpoints: width <= 0.9 OSC: count 0 (one sample cannot pass a two-equal-samples filter); width >= 3 OSC: count 1;
          1.5..2.5 OSC: 0 or 1 (the HDS says "about two OSC cycles"; this range is the specification's own uncertainty).
        Requirements: REQ-GPIO-010."""
        start(v, reg)
        wr(v, reg, OFF_CNT_EN, 0xFF)
        v.wait(SETTLE)
        tosc = 2 * osc_half
        for _ in range(14):
            pin = rng.randint(0, 7)
            w = rng.choice((0.3, 0.6, 0.9, 1.5, 2.0, 2.5, 3.0, 4.0, 8.0))
            v.op(19, pin, max(1, int(w * tosc * 10)), rng.randint(0, 99))
            v.wait(SETTLE)
            addr = 0x100 + 4 * pin
            if w <= 0.9:
                v.r(addr, 0)
            elif w >= 3.0:
                v.r(addr, 1)
            else:
                v.op(26, addr, 0, 1)
            wr(v, reg, addr, 0xFFFFFFFF)

    def t_event_latency(v, reg, rng, osc_half=10.0):
        """Purpose: event-to-interrupt latency "4 OSC cycles plus 4 PCLK cycles; o_gpio_int is one PCLK cycle later"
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
        Requirements: REQ-GPIO-011."""
        start(v, reg)
        wr(v, reg, OFF_EN, 0x01)
        v.wait(SETTLE)
        lo = 4 if osc_pclk_edges_coincide(osc_half) else 5
        for _ in range(12):
            v.wait(rng.randint(0, 9))
            v.op(31, 0, 1, 200)
            v.op(32, 4, lo, 5)
            v.wait(SETTLE)
            v.pad(0)
            v.wait(SETTLE)
            v.w(OFF_RAW, 1); v.wait(30)

    def t_reset_event(v, reg, rng):
        """Purpose: a reset of both domains with a pad already high gives one rising event (RAW_INT set) and no count.
        Software flow: for four pad patterns: drive the pattern, reset both domains, settle, read RAW_INT, INT_STA, counters.
        Checkpoints: RAW_INT = the high pins (model); INT_STA = 0 (INT_EN = 0 after reset); all counters 0 (CNT_EN = 0).
        Requirements: REQ-GPIO-020, REQ-GPIO-022."""
        start(v, reg)
        for pat in (0xFF, 0x00, rng.getrandbits(8), rng.getrandbits(8)):
            v.pad(pat); reg.pad_set(pat); v.wait(SETTLE)
            v.rst(0, 4)
            reg.reset_with_pad(pat)
            v.wait(SETTLE)
            v.r(OFF_RAW, reg.read(OFF_RAW))
            v.r(OFF_STA, 0)
            for pin in range(8):
                v.r(0x100 + 4 * pin, 0)

    def t_osc_reset_only(v, reg, rng):
        """Purpose: a reset of the OSC domain alone with a steady pad makes no event and no count (BUG-002 fix); a real
        change during the OSC reset is reported afterwards.
        Software flow: CNT_EN all pins (falling on pins 4..7); set a pad pattern; clear RAW and counters; three OSC-only
        resets of 1..8 cycles; then an OSC-only reset with a pad change in the middle.
        Checkpoints: RAW_INT and all counters unchanged after each steady reset; after the reset with a change, RAW_INT
          and counters equal the model (one event per changed pin).
        Requirements: REQ-GPIO-021."""
        start(v, reg)
        pat = rng.getrandbits(8)
        wr(v, reg, OFF_CNT_FALL, 0xF0)
        wr(v, reg, OFF_CNT_EN, 0xFF)
        v.wait(SETTLE)
        padto(v, reg, pat)
        wr(v, reg, OFF_RAW, 0xFF)
        for pin in range(8):
            wr(v, reg, 0x100 + 4 * pin, 0xFFFFFFFF)
        v.wait(SETTLE)
        for _ in range(3):
            v.rst(1, rng.randint(1, 8))
            v.wait(SETTLE + 40)
            v.r(OFF_RAW, reg.read(OFF_RAW))
            for pin in range(8):
                v.r(0x100 + 4 * pin, reg.count(pin))
        newpad = rng.getrandbits(8)
        v.op(24, 1, rng.randint(4, 10), newpad)
        reg.pad_set(newpad)
        v.wait(SETTLE + 60)
        v.r(OFF_RAW, reg.read(OFF_RAW))
        for pin in range(8):
            v.r(0x100 + 4 * pin, reg.count(pin))

    def t_cnt_clear_race(v, reg, rng):
        """Purpose: a counter clear (W1C 0xFFFF_FFFF) against a count event at every alignment: "If a count event and a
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
        Requirements: REQ-GPIO-019, REQ-GPIO-018 (HDS v2.7 update cycle)."""
        start(v, reg)
        wr(v, reg, OFF_CNT_EN, 0x01)
        v.wait(SETTLE)
        for k, parity in [(k, p) for k in range(0, 18) for p in (0, 1)]:
            for _ in range(5):
                v.op(25, 0, 1); v.wait(SETTLE); v.op(25, 0, 0); v.wait(SETTLE)
            v.wait(parity)
            v.racearm(RACE_CNT_BY_RAW)
            v.op(25, 0, 1)
            v.wait(k)
            v.w(0x100, 0xFFFFFFFF)
            v.wait(SETTLE)
            v.rdclass(0x100, RACE_CNT_BY_RAW, before=0, same=6, after=1)
            v.op(25, 0, 0); v.wait(SETTLE)
            v.w(0x100, 0xFFFFFFFF); v.wait(6)
        v.reqclass(RACE_CNT_BY_RAW)

    def pix_events(v, reg, cap, data_list, tp, lag):
        for d in data_list:
            v.pixfall(d, lag)
            cap.pixel(d, lag)
            reg.pad_set(d)
            v.wait(tp // 2 - lag - 1)
            v.stb(1)
            v.wait(tp - tp // 2 - 1)

    def t_combined_pixel_stream(v, reg, rng):
        """Purpose: the eight data pins feed the capture, the event filter and the counters at the same time.
        Software flow: reset; random INT_MODE, INT_EN, CNT_FALL, CNT_EN; random DLY and lag <= DLY; DMA latency 0..4;
        send the JPEG header plus 8..24 pixels.
        Checkpoints: DMA bytes equal the pixels; RAW_INT, INT_STA, o_gpio_int, all 8 counters, GPIO_IN and GPIO_CAP_STS
          equal the models for the same pin waveform; REQDMA.
        Requirements: REQ-GPIO-024, REQ-GPIO-012, REQ-GPIO-018, REQ-GPIO-025."""
        cap = CapModel()
        dly = rng.randint(0, 3)
        lag = rng.randint(0, dly)
        start(v, reg)
        wr(v, reg, OFF_MODE, rng.getrandbits(16))
        wr(v, reg, OFF_EN, rng.getrandbits(8))
        wr(v, reg, OFF_CNT_FALL, rng.getrandbits(8))
        wr(v, reg, OFF_CNT_EN, rng.getrandbits(8))
        v.wait(SETTLE)
        v.stb(1); v.dmacfg(rng.randint(0, 4), 0, 1)
        v.w(OFF_CAP_CTL, (dly << 2) | 1); cap.enable(1, dly)
        cap.pad = reg.pad
        v.wait(8)
        data = JPEG + [rng.getrandbits(8) for _ in range(rng.randint(8, 24))]
        pix_events(v, reg, cap, data, rng.randint(30, 48), lag)
        check_dma(v, cap)
        chk_irq(v, reg)
        for pin in range(8):
            v.r(0x100 + 4 * pin, reg.count(pin))
        v.r(OFF_IN, reg.read(OFF_IN))
        v.r(OFF_CAP_STS, cap.status())
        v.reqdma()

    def t_combined_apb_background(v, reg, rng):
        """Purpose: APB reads of GPIO_CAP_STS / GPIO_CAP_DATA / GPIO_IN and writes of GPIO_OUT / GPIO_OE while pixels are
        in flight must not disturb the FIFO, the DMA stream or the counters.
        Software flow: reset; CNT_EN all pins (falling on 0..3); DMA latency 2; enable capture; for 24 pixels: falling edge
        of G, 1..3 random background accesses at random times, then settle.
        Checkpoints:
          - background reads are timing dependent and are NOT checks (op RDNC, not counted);
          - after every pixel, once settled: GPIO_IN = pixel, GPIO_CAP_STS = model (EMPTY, DMA served), pads = last OUT/OE;
          - at the end: DMA bytes equal the pixels (a read with a side effect or a write that changes the FIFO fails here),
            all 8 counters, final status; REQDMA.
        Requirements: REQ-GPIO-001, REQ-GPIO-024, REQ-GPIO-030, REQ-GPIO-018."""
        cap = CapModel()
        start(v, reg)
        wr(v, reg, OFF_CNT_EN, 0xFF); wr(v, reg, OFF_CNT_FALL, 0x0F)
        v.wait(SETTLE)
        v.stb(1); v.dmacfg(2, 0, 1)
        v.w(OFF_CAP_CTL, 1); cap.enable(1, 0); cap.pad = reg.pad
        v.wait(8)
        out = oe = 0
        for d in JPEG + [rng.getrandbits(8) for _ in range(8)]:
            v.pixfall(d, 0); cap.pixel(d, 0); reg.pad_set(d)
            for _ in range(rng.randint(1, 3)):
                c = rng.random()
                if c < 0.3:
                    v.rdnc(OFF_CAP_STS)
                elif c < 0.5:
                    v.rdnc(OFF_CAP_DATA)
                elif c < 0.7:
                    v.rdnc(OFF_IN)
                elif c < 0.85:
                    x = rng.getrandbits(8); v.w(OFF_OUT, x); out = x; reg.write(OFF_OUT, x, 0xF)
                else:
                    x = rng.getrandbits(8); v.w(OFF_OE, x); oe = x; reg.write(OFF_OE, x, 0xF)
                v.wait(rng.randint(0, 6))
            v.wait(8)
            v.stb(1)
            v.wait(30)
            v.r(OFF_IN, d)
            v.r(OFF_CAP_STS, cap.status())
            v.chkpad(out, oe)
        check_dma(v, cap)
        for pin in range(8):
            v.r(0x100 + 4 * pin, reg.count(pin))
        v.r(OFF_CAP_STS, cap.status())
        v.reqdma()

    def t_combined_reset_in_flight(v, reg, rng):
        """Purpose: a reset while a pixel is in the strobe pipeline, the FIFO holds entries, the handshake is mid-phase and
        RAW_INT is set returns everything to reset state, and the next run starts clean.
        Software flow: reset; random INT_MODE; INT_EN and CNT_EN all; DMA latency 0..4; 2..6 pixels at random times; reset
        of both domains in the middle; settle; enable again and send 5 pixels.
        Checkpoints: request low after the reset; every register equals the model after reset (RAW_INT shows the high pins);
          only the 5 new pixels reach the DMA (no stale pixel); REQDMA.
        Requirements: REQ-GPIO-022, REQ-GPIO-028."""
        cap = CapModel()
        start(v, reg)
        wr(v, reg, OFF_MODE, rng.getrandbits(16)); wr(v, reg, OFF_EN, 0xFF)
        wr(v, reg, OFF_CNT_EN, 0xFF)
        v.wait(SETTLE)
        v.stb(1); v.dmacfg(rng.randint(0, 4), 0, 1)
        v.w(OFF_CAP_CTL, 1); cap.enable(1, 0); cap.pad = reg.pad
        v.wait(8)
        for d in [rng.getrandbits(8) for _ in range(rng.randint(2, 6))]:
            v.pixfall(d, 0); reg.pad_set(d)
            v.wait(rng.randint(6, 30))
            v.stb(1); v.wait(rng.randint(2, 40))
        v.rst(0, rng.randint(2, 6))
        reg.reset_with_pad(reg.pad)
        v.wait(SETTLE + 20)
        v.chkreq(0)
        rd_all(v, reg)
        v.dmaclr(); cap.__init__()
        v.stb(1); v.dmacfg(2, 0, 1)
        v.w(OFF_CAP_CTL, 1); cap.enable(1, 0); cap.pad = reg.pad
        v.wait(8)
        pix_events(v, reg, cap, [rng.getrandbits(8) for _ in range(5)], 40, 0)
        check_dma(v, cap)
        v.reqdma()

    return {
        't_int_modes': t_int_modes, 't_int_mask': t_int_mask, 't_wake_alias': t_wake_alias, 't_int_inject': t_int_inject,
        't_int_level': t_int_level, 't_raw_int_w1c': t_raw_int_w1c, 't_raw_int_race': t_raw_int_race,
        't_cnt_basic': t_cnt_basic, 't_cnt_upper_bytes': t_cnt_upper_bytes, 't_gpio_in_path': t_gpio_in_path,
        't_event_filter_pulse': t_event_filter_pulse, 't_event_latency': t_event_latency, 't_reset_event': t_reset_event,
        't_osc_reset_only': t_osc_reset_only, 't_cnt_clear_race': t_cnt_clear_race,
        't_combined_pixel_stream': t_combined_pixel_stream, 't_combined_apb_background': t_combined_apb_background,
        't_combined_reset_in_flight': t_combined_reset_in_flight,
    }
