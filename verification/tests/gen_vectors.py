#!/usr/bin/env python3
"""Vector generator for the GPIO verification plan (testcase generator, R-276).

Purpose : write one vector file per test and seed. Stimulus and expected values come from the independent models in
          verification/models/gpio_model.py (requirements and the register description), never from the RTL.
Usage   : python gen_vectors.py --regs <regs.json> --test <test_id> --seed <n> --out <vector file>
          python gen_vectors.py --list
Inputs  : register description JSON of the plan; test id of vplan.csv; seed (reproducible, python random.Random).
Outputs : the vector file, lines "op a b c" in hexadecimal. Operations (executed by verification/env/legacy_tb/tb_gpio_replay.sv):
          0 END, 1 WAIT n, 2 W addr data strb, 3 R addr expected mask, 4 PAD v, 5 STB v, 6 DMACFG lat stall on, 7 DMASTALL v,
          8 ACK v, 9 CHKREQ v, 10 CHKPAD out oe, 11 DMACLR, 12 DMACHK n (n lines "d byte 0 0" follow), 14 RST kind cycles,
          16 PPROT v, 17 CHKPRDATA expected mask, 18 PIXFALL data lag, 19 PULSE pin width offset, 21 CHKLAT min max,
          22 CHKINT v, 23 MEASIN pin level max, 24 RSTPAD kind cycles pad, 25 PADBIT pin level,
          26 RDRANGE addr min max (only where the specification gives a range), 27 RDNC addr (background read, not a check),
          28 B2B n (the next n W/R lines run back to back), 29 RACEARM kind, 30 RDCLASS addr|kind<<16 {exp_same,exp_before} exp_after,
          31 MEASEVT pin level max, 32 CHKEVT osc pclk_min pclk_max, 33 REQCLASS kind, 34 REQDMA.
          Op 15 (ABORTOK) is no longer generated (2026-11-24).
Testcase headers: every test function documents its purpose, the software flow it plays, its checkpoints and the
          requirements it serves. Revised 2026-11-24 after review/GPIO_testcase_audit_2026-11-24.md.
Exit    : 0 written, 2 unknown test or bad input.
"""
import argparse
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'models'))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gpio_model import RegModel, CapModel  # noqa: E402

OFF_OE, OFF_OUT, OFF_IN, OFF_CTL = 0x010, 0x014, 0x018, 0x01C
OFF_CAP_CTL, OFF_CAP_STS, OFF_CAP_DATA = 0x03C, 0x040, 0x044
JPEG = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0x00, 0x00, 0x01]
RACE_CNT, RACE_RAW, RACE_OVR, RACE_CNT_BY_RAW = 0, 1, 2, 3


class V:
    """Vector writer. Every method is one operation of the testbench."""

    def __init__(self):
        self.lines = []

    def op(self, o, a=0, b=0, c=0):
        self.lines.append('%x %x %x %x' % (o, a, b, c))

    def end(self): self.op(0)
    def wait(self, n): self.op(1, n)
    def w(self, addr, data, strb=0xF): self.op(2, addr, data, strb)
    def r(self, addr, exp, mask=0xFFFFFFFF): self.op(3, addr, exp, mask)
    def pad(self, v): self.op(4, v)
    def stb(self, v): self.op(5, v)
    def dmacfg(self, lat, stall, on): self.op(6, lat, stall, on)
    def dmastall(self, v): self.op(7, v)
    def ack(self, v): self.op(8, v)
    def chkreq(self, v): self.op(9, v)
    def chkpad(self, out, oe): self.op(10, out, oe)
    def dmaclr(self): self.op(11)
    def rst(self, kind, cycles): self.op(14, kind, cycles)
    def pprot(self, v): self.op(16, v)
    def chkprdata(self, exp, mask=0xFFFFFFFF): self.op(17, exp, mask)
    def chkint(self, v): self.op(22, v)
    def chklat(self, lo, hi): self.op(21, lo, hi)
    def pixfall(self, data, lag): self.op(18, data, lag)
    def rdnc(self, addr): self.op(27, addr)
    def racearm(self, kind): self.op(29, kind)
    def rdclass(self, addr, kind, before, same, after): self.op(30, addr | (kind << 16), ((same & 0xFFFF) << 16) | (before & 0xFFFF), after)
    def reqclass(self, kind): self.op(33, kind)
    def reqdma(self): self.op(34)

    def b2b(self, items):
        """items: list of ('W', addr, data, strb) or ('R', addr, expected, mask); executed with no idle cycle between them."""
        self.op(28, len(items))
        for it in items:
            self.op(2 if it[0] == 'W' else 3, it[1], it[2], it[3])

    def dmachk(self, items):
        self.op(12, len(items))
        for b in items:
            self.op(13, b)


def start(v, reg):
    v.rst(0, 4)
    v.wait(30)
    reg.reset()


def rd_all(v, reg, rng=None, offs=None):
    for off in (offs if offs is not None else sorted(reg.regs)):
        v.r(off, reg.read(off))


# ----------------------------------------------------------------- register and APB tests
def t_reg_map_generated(v, reg, rng):
    """Purpose: every register of the map has the reset value and access type of the register description.
    Software flow:
      1. Reset; read every register.
      2. For every register write all ones, all zeros and two random words (read-only registers included); read back each time.
      3. Read every register again.
    Checkpoints:
      - each read equals the register model (reset value, rw/ro/w1c behaviour, reserved bits 0).
    Requirements: REQ-GPIO-006, REQ-GPIO-007."""
    start(v, reg)
    rd_all(v, reg)
    for off in sorted(reg.regs):
        for data in (0xFFFFFFFF, 0, rng.getrandbits(32), rng.getrandbits(32)):
            v.w(off, data)
            reg.write(off, data, 0xF)
            v.wait(8)
            v.r(off, reg.read(off))
    rd_all(v, reg)


def t_reg_reset_reserved(v, reg, rng):
    """Purpose: reserved bits read 0 and ignore writes; reset values are exact.
    Software flow:
      1. Reset; read all registers.
      2. Write 0xFFFF_FFFF to every register; read all registers.
    Checkpoints:
      - reset values; reserved bits stay 0 after the all-ones writes; rw fields take the written bits; w1c fields clear.
    Requirements: REQ-GPIO-006, REQ-GPIO-022."""
    start(v, reg)
    rd_all(v, reg)
    for off in sorted(reg.regs):
        v.w(off, 0xFFFFFFFF)
        reg.write(off, 0xFFFFFFFF, 0xF)
    v.wait(8)
    rd_all(v, reg)


def t_version(v, reg, rng):
    """Purpose: GPIO_VERSION reads the release number.
    Software flow: reset, read GPIO_VERSION.
    Checkpoints: GPIO_VERSION = 0x0001_0001 (major 1, minor 1).
    Requirements: REQ-GPIO-007."""
    start(v, reg)
    v.r(0x000, 0x00010001)


def t_apb_timing(v, reg, rng):
    """Purpose: APB transfer timing with idle gaps of 0 to 5 cycles AND with zero idle cycles (back to back).
    Software flow:
      1. Reset. For every register: write a random word, read it back, with random idle gaps between the transfers.
      2. Twelve chains of 2 to 8 transfers executed back to back (the SETUP of a transfer in the cycle right after the
         PREADY of the previous one), mixing writes and reads of the writable registers and of read-only registers.
    Checkpoints:
      - every read in both parts equals the register model (a write followed back to back by a read of the same register
        returns the new value);
      - always-on assertions a_apb_timing (SETUP, one wait state, PREADY one cycle), a_apb_3_4_01 (PSLVERR low);
      - coverage counter b2b > 0 (back-to-back pairs really executed).
    Requirements: REQ-GPIO-001, PROTO-APB-3.1, PROTO-APB-3.3."""
    start(v, reg)
    for off in sorted(reg.regs):
        gap = rng.randint(0, 5)
        v.wait(gap)
        d = rng.getrandbits(32)
        v.w(off, d); reg.write(off, d, 0xF)
        v.wait(gap)
        v.r(off, reg.read(off))
    # Writable registers whose effect is fully decided by the APB write (no event path behind them), and registers whose value
    # is then constant (version, GPIO_IN with a steady pad, RAW_INT and INT_STA settled long before the chain).
    rw = [OFF_OE, OFF_OUT, OFF_CTL, 0x028, 0x034, 0x038]
    ro = [0x000, OFF_IN, 0x020, 0x024]
    v.wait(80)
    for _ in range(12):
        items = []
        for _ in range(rng.randint(2, 8)):
            if rng.random() < 0.5:
                off = rng.choice(rw); d = rng.getrandbits(32)
                items.append(('W', off, d, 0xF)); reg.write(off, d, 0xF)
            else:
                off = rng.choice(rw + ro)
                items.append(('R', off, reg.read(off), 0xFFFFFFFF))
        v.b2b(items)
        v.wait(rng.randint(0, 3))
    rd_all(v, reg)


def t_apb_strobe(v, reg, rng):
    """Purpose: PSTRB byte lanes of every writable register.
    Software flow:
      1. Reset; 120 writes with random data and random PSTRB to random writable registers, each followed by a read.
      2. All 16 PSTRB patterns on GPIO_OUT. Read all registers.
    Checkpoints: each read equals the model, which applies a byte only where its strobe is 1 (PSTRB = 0 changes nothing).
    Requirements: REQ-GPIO-002, PROTO-APB-3.2."""
    start(v, reg)
    offs = reg.rw_offsets()
    for _ in range(120):
        off = rng.choice(offs)
        strb = rng.randint(0, 15)
        d = rng.getrandbits(32)
        v.w(off, d, strb); reg.write(off, d, strb)
        v.wait(6)
        v.r(off, reg.read(off))
    for strb in range(16):
        v.w(OFF_OUT, 0xA5A5A5A5, strb); reg.write(OFF_OUT, 0xA5A5A5A5, strb)
        v.r(OFF_OUT, reg.read(OFF_OUT))
    rd_all(v, reg)


def t_apb_unmapped(v, reg, rng):
    """Purpose: unmapped and unaligned addresses read 0 and write nothing (low part of the map).
    Software flow:
      1. Reset; write 0x5A5A5A5A to every register (known contents).
      2. 60 times: read and write a random unmapped address below 0x200 or a mapped address + 1..3 (unaligned).
      3. Read every register.
    Checkpoints: each unmapped/unaligned read = 0; all registers keep their contents (model).
    Requirements: REQ-GPIO-003. (Addresses at and above 0x200: t_apb_alias_high.)"""
    start(v, reg)
    for off in sorted(reg.regs):
        v.w(off, 0x5A5A5A5A); reg.write(off, 0x5A5A5A5A, 0xF)
    v.wait(8)
    cand = [a for a in range(0, 0x200) if a not in reg.regs]
    cand += [off + k for off in reg.regs for k in (1, 2, 3)]
    for _ in range(60):
        a = rng.choice(cand)
        v.r(a, 0)
        v.w(a, rng.getrandbits(32))
    v.wait(8)
    rd_all(v, reg)


def t_apb_alias_high(v, reg, rng):
    """Purpose: the full 16-bit PADDR is decoded; an address at or above 0x200 (including the images of the mapped registers
    such as 0x0214, 0x4014, 0x8100) is unmapped and must not alias a register.
    Software flow:
      1. Reset; write a known pattern to every writable register.
      2. For each mapped register: read and write three images (offset + k * 0x200 with random k, and offset | 0x8000)
         with a pattern different from the register contents.
      3. Read every register.
    Checkpoints: every image reads 0; no register changes (model); a decoder that drops high address bits fails here.
    Requirements: REQ-GPIO-003 (HDS: "The full 16-bit address is compared against each register offset")."""
    start(v, reg)
    for off in sorted(reg.regs):
        v.w(off, 0x3C3C3C3C); reg.write(off, 0x3C3C3C3C, 0xF)
    v.wait(8)
    rd_all(v, reg)
    for off in sorted(reg.regs):
        for img in sorted({off + 0x200 * rng.randint(1, 127), off + 0x200 * rng.randint(1, 127), off | 0x8000}):
            img &= 0xFFFF
            if img in reg.regs:
                continue
            v.r(img, 0)
            v.w(img, 0xC3C3C3C3)
            v.wait(4)
    v.wait(8)
    rd_all(v, reg)


def t_apb_pslverr_pprot(v, reg, rng):
    """Purpose: PSLVERR is always 0 and PPROT is ignored.
    Software flow: for every PPROT value 0..7: write and read GPIO_OUT, GPIO_OE, GPIO_VERSION (read-only) and an unmapped address.
    Checkpoints: reads equal the model under every PPROT; assertion a_apb_3_4_01 (PSLVERR low on every cycle).
    Requirements: REQ-GPIO-004, PROTO-APB-3.4."""
    start(v, reg)
    for p in range(8):
        v.pprot(p)
        for off in (OFF_OUT, OFF_OE, 0x000, 0x050):
            d = rng.getrandbits(8)
            v.w(off, d); reg.write(off, d, 0xF)
            v.r(off, reg.read(off))
    v.pprot(0)


def t_apb_prdata_hold(v, reg, rng):
    """Purpose: PRDATA is registered and holds the last read value while the bus is idle.
    Software flow: write GPIO_OUT, read it, stay idle 5 and 20 cycles; read GPIO_OE, stay idle 3 cycles.
    Checkpoints: PRDATA after each idle period equals the last read value (model).
    Requirements: REQ-GPIO-005."""
    start(v, reg)
    v.w(OFF_OUT, 0x3C); reg.write(OFF_OUT, 0x3C, 0xF)
    v.r(OFF_OUT, reg.read(OFF_OUT))
    v.wait(5); v.chkprdata(reg.read(OFF_OUT))
    v.wait(20); v.chkprdata(reg.read(OFF_OUT))
    v.r(OFF_OE, reg.read(OFF_OE)); v.wait(3); v.chkprdata(reg.read(OFF_OE))


def t_pad_out_oe(v, reg, rng):
    """Purpose: pad outputs follow GPIO_OUT/GPIO_OE; the input readback GPIO_IN is the pad, not gated by the output enable.
    Software flow:
      1. Reset. 60 times: write GPIO_OUT or GPIO_OE with a random value, drive a random pad value, read GPIO_IN.
      2. Drive every pin (OE = 0xFF, OUT = 0) and read GPIO_IN for six pad patterns.
    Checkpoints: o_gpio_pad_out / o_gpio_pad_oe equal the written values (also while the pads toggle); GPIO_IN = pad.
    Requirements: REQ-GPIO-008."""
    start(v, reg)
    out, oe = 0, 0
    v.chkpad(out, oe)
    for _ in range(60):
        if rng.random() < 0.5:
            d = rng.getrandbits(32)
            v.w(OFF_OUT, d, 0xF); out = d & 0xFF
        else:
            d = rng.getrandbits(32)
            v.w(OFF_OE, d, 0xF); oe = d & 0xFF
        v.chkpad(out, oe)
        padv = rng.getrandbits(8)
        v.pad(padv)
        v.chkpad(out, oe)
        v.wait(8)
        v.r(OFF_IN, padv)
    v.w(OFF_OE, 0xFF); oe = 0xFF
    v.w(OFF_OUT, 0x00); out = 0x00
    for padv in (0xFF, 0x55, 0xAA, 0x01, 0x80, 0x00):
        v.pad(padv); v.wait(8)
        v.chkpad(out, oe)
        v.r(OFF_IN, padv)


def t_apb_proto_random(v, reg, rng):
    """Purpose: random APB traffic (addresses, strobes, gaps 0..5) against the full assertion set.
    Software flow: reset; 300 random reads and writes, including unmapped (0x050) and unaligned (0x012) addresses.
    Checkpoints: every read equals the register model; APB assertions on every cycle.
    Requirements: PROTO-APB-3.1..3.4, REQ-GPIO-001..003."""
    start(v, reg)
    offs = sorted(reg.regs)
    for _ in range(300):
        v.wait(rng.randint(0, 5))
        off = rng.choice(offs + [0x050, 0x012])
        if rng.random() < 0.5:
            d = rng.getrandbits(32); strb = rng.randint(0, 15)
            v.w(off, d, strb); reg.write(off, d, strb)
        else:
            v.wait(6)
            v.r(off, reg.read(off))


# ----------------------------------------------------------------- capture and DMA tests
def cap_setup(v, reg, cap, dly, lat, stall=0, on=1, strobe_high=True):
    start(v, reg)
    cap.__init__()
    v.pad(0)
    if strobe_high:
        v.stb(1)
    v.dmacfg(lat, stall, on)
    cap.stalled = bool(stall)
    cap.pad = 0
    v.w(OFF_CAP_CTL, (dly << 2) | 1)
    cap.enable(1, dly)
    v.wait(8)


def pix_seq(v, cap, data_list, tp, lag):
    for d in data_list:
        v.pixfall(d, lag)
        cap.pixel(d, lag)
        v.wait(tp // 2 - lag - 1)
        v.stb(1)
        v.wait(tp - tp // 2 - 1)


def check_dma(v, cap, extra_wait=60):
    v.wait(extra_wait)
    v.dmachk(cap.dma_taken)
    v.dmaclr()
    cap.dma_taken = []


def t_cap_stream(v, reg, rng):
    """Purpose: a camera pixel stream reaches memory through the FIFO and the DMA, byte for byte and in order.
    Software flow: reset; DMA latency 0..6; GPIO_CAP_CTL.EN = 1, DLY = 0; send the JPEG header plus 4..24 random pixels.
    Checkpoints: DMA byte count and every byte equal the sent pixels; GPIO_CAP_STS = EMPTY; GPIO_CAP_DATA = 0;
      DMA assertions non-vacuous (REQDMA).
    Requirements: REQ-GPIO-024, REQ-GPIO-029, REQ-GPIO-030."""
    cap = CapModel()
    lat = rng.randint(0, 6)
    tp = rng.randint(14 + 2 * lat, 64)
    cap_setup(v, reg, cap, 0, lat)
    data = JPEG + [rng.getrandbits(8) for _ in range(rng.randint(4, 24))]
    pix_seq(v, cap, data, tp, 0)
    check_dma(v, cap)
    v.r(OFF_CAP_STS, cap.status())
    v.r(OFF_CAP_DATA, 0)
    v.reqdma()


def t_cap_disabled(v, reg, rng):
    """Purpose: with EN = 0 strobe edges capture nothing; enabling with G low or a rising edge captures nothing; the first
    falling edge after enabling captures one pixel.
    Software flow: reset; four G falling edges with EN = 0; G low, set EN; raise G; one falling edge with pixel 0x77.
    Checkpoints: GPIO_CAP_STS = EMPTY and no request after each step; the DMA receives exactly [0x77]; REQDMA.
    Requirements: REQ-GPIO-024, REQ-GPIO-033."""
    cap = CapModel()
    start(v, reg); v.pad(0); v.stb(1); v.dmacfg(2, 0, 1)
    for _ in range(4):
        d = rng.getrandbits(8)
        v.pixfall(d, 0); v.wait(10); v.stb(1); v.wait(14)
    v.wait(30)
    v.r(OFF_CAP_STS, 0x4); v.chkreq(0)
    v.stb(0); v.wait(10)
    v.w(OFF_CAP_CTL, 1); v.wait(30)
    v.r(OFF_CAP_STS, 0x4); v.chkreq(0)
    v.stb(1); v.wait(30)
    v.r(OFF_CAP_STS, 0x4); v.chkreq(0)
    v.pixfall(0x77, 0); v.wait(10); v.stb(1); v.wait(60)
    cap.en = 1; cap.pad = 0xFF
    v.dmachk([0x77])
    v.r(OFF_CAP_STS, 0x4)
    v.reqdma()


def t_cap_fifo_full(v, reg, rng):
    """Purpose: FIFO of 4 entries: with the DMA stalled the 5th and later pixels are dropped and OVR is set; stored
    entries keep their order; OVR is cleared by W1C.
    Software flow: six rounds with 1..8 pixels and short pixel periods: stall the DMA, send the pixels, check, release
    the DMA, check the drained bytes, clear OVR.
    Checkpoints: GPIO_CAP_STS (FULL, EMPTY, OVR, REQ) and GPIO_CAP_DATA (head) equal the model; request level; DMA bytes
      equal the first 4 pixels; OVR clears after a write of 1; REQDMA.
    Requirements: REQ-GPIO-026, REQ-GPIO-027, REQ-GPIO-031, REQ-GPIO-032."""
    cap = CapModel()
    for k, tp in ((2, 12), (4, 6), (5, 4), (6, 5), (8, 8), (rng.randint(1, 8), rng.randint(4, 12))):
        cap_setup(v, reg, cap, 0, 2, stall=1)
        pix_seq(v, cap, [rng.getrandbits(8) for _ in range(k)], tp, 0)
        v.wait(30)
        v.r(OFF_CAP_STS, cap.status())
        v.r(OFF_CAP_DATA, cap.head())
        v.chkreq(1 if cap.fifo else 0)
        v.dmastall(0); cap.release()
        check_dma(v, cap, 120)
        v.r(OFF_CAP_STS, cap.status())
        if cap.ovr:
            v.w(OFF_CAP_STS, 0x2); cap.ovr = 0
            v.r(OFF_CAP_STS, cap.status())
    v.reqdma()


def t_ovr_w1c_race(v, reg, rng):
    """Purpose: OVR set by hardware (a drop) in the same cycle as a software W1C of OVR: hardware wins (OVR stays 1).
    Software flow, repeated for write offsets k = 0..23 and two phases:
      1. Reset; stall the DMA; enable capture; fill the FIFO with 4 pixels (FIFO full, OVR = 0).
      2. Arm the race recorder; send a 5th pixel (it is dropped and sets OVR a few cycles later); after k cycles write
         GPIO_CAP_STS = 0x2 (W1C of OVR).
      3. Read GPIO_CAP_STS.
    Checkpoints (exact value per timing class, the class is the order of the drop and of the W1C seen by the testbench):
      - drop before the W1C: 0x9 (FULL, REQ, OVR cleared); same cycle: 0xB (OVR kept, hardware wins); W1C before the drop: 0xB;
      - all three classes exercised (REQCLASS).
    Requirements: REQ-GPIO-027."""
    cap = CapModel()
    for k, ph in [(k, p) for k in range(0, 24) for p in (0, 1)]:
        cap_setup(v, reg, cap, 0, 2, stall=1)
        pix_seq(v, cap, [rng.getrandbits(8) for _ in range(4)], 12, 0)
        v.wait(10 + ph)
        v.racearm(RACE_OVR)
        v.pixfall(rng.getrandbits(8), 0)
        v.wait(k)
        v.w(OFF_CAP_STS, 0x2)
        v.wait(10)
        v.rdclass(OFF_CAP_STS, RACE_OVR, before=0x9, same=0xB, after=0xB)
        v.stb(1)
    v.reqclass(RACE_OVR)


def t_cap_abort(v, reg, rng):
    """Purpose: clearing EN during a request flushes the FIFO and drops the request; OVR is kept; the next enable starts clean.
    Software flow: reset; stall the DMA; 0..5 pixels; clear EN; check; clear OVR; release the DMA; set EN; send two pixels.
    Checkpoints: status before and after the abort (model); request low after the abort (a request falling without
      acknowledge is accepted only while EN is low or was low in the previous cycle); GPIO_CAP_DATA = 0; only the two new
      pixels reach the DMA; REQDMA.
    Requirements: REQ-GPIO-028, REQ-GPIO-027."""
    cap = CapModel()
    n = rng.randint(0, 5)
    cap_setup(v, reg, cap, 0, 2, stall=1)
    pix_seq(v, cap, [rng.getrandbits(8) for _ in range(n)], 12, 0)
    v.wait(20)
    v.r(OFF_CAP_STS, cap.status())
    v.w(OFF_CAP_CTL, 0); cap.enable(0, 0)
    v.wait(10)
    v.chkreq(0)
    v.r(OFF_CAP_STS, cap.status())
    v.r(OFF_CAP_DATA, 0)
    if cap.ovr:
        v.w(OFF_CAP_STS, 0x2); cap.ovr = 0
        v.r(OFF_CAP_STS, cap.status())
    v.dmastall(0); cap.stalled = False
    v.w(OFF_CAP_CTL, 1); cap.enable(1, 0)
    v.wait(8); v.chkreq(0)
    two = [rng.getrandbits(8), rng.getrandbits(8)]
    v.dmaclr()
    pix_seq(v, cap, two, 24, 0)
    check_dma(v, cap)
    v.reqdma()


def t_cap_disable_pipe(v, reg, rng):
    """Purpose: a strobe event still in the strobe pipeline when EN is cleared is flushed: not written and not a drop.
    Software flow, for DLY 0 and 1, FIFO with 4 and with 2 entries, and k = 0..10:
      1. Reset; stall the DMA; enable; send the entries; one more falling edge of G; after k cycles clear EN.
      2. Wait; read GPIO_CAP_STS and GPIO_CAP_DATA.
    Checkpoints:
      - assertion a_cap_disabled_quiet: no FIFO push and no overrun while EN = 0 (every cycle);
      - request low; GPIO_CAP_DATA = 0;
      - FIFO with 2 entries: GPIO_CAP_STS = 0x4 exactly (OVR must be 0: the FIFO was never full);
      - FIFO with 4 entries: EMPTY, not FULL, no request; OVR not compared, because the 5th event legally sets OVR when it
        reached the write stage before EN fell (k large) and must not when it did not (the assertion covers that case).
    Requirements: REQ-GPIO-028."""
    cap = CapModel()
    for dly in (0, 1):
        for fill in (4, 2):
            for k in range(0, 11):
                cap.__init__()
                start(v, reg)
                v.pad(0); v.stb(1)
                v.dmacfg(2, 1, 1); cap.stalled = True
                v.w(OFF_CAP_CTL, (dly << 2) | 1); cap.enable(1, dly)
                v.wait(8)
                pix_seq(v, cap, [rng.getrandbits(8) for _ in range(fill)], 12, 0)
                v.wait(12)
                v.pixfall(rng.getrandbits(8), 0)
                v.wait(k)
                v.w(OFF_CAP_CTL, (dly << 2)); cap.enable(0, dly)
                v.wait(20)
                v.chkreq(0)
                if fill == 4:
                    v.r(OFF_CAP_STS, 0x4, 0xD)
                else:
                    v.r(OFF_CAP_STS, 0x4)
                v.r(OFF_CAP_DATA, 0)
                v.stb(1)


def t_cap_dly(v, reg, rng):
    """Purpose: DLY = 0..3 moves the sampling point; a data change lag cycles after the falling edge of G is captured
    exactly when lag <= DLY, otherwise the previous pin value is captured.
    Software flow: for every DLY 0..3 and lag 0..4: reset, set DLY, drive a first value, send 5 pixels with that lag.
    Checkpoints: DMA bytes equal the model (exact sample or previous value per pixel); REQDMA.
    Requirements: REQ-GPIO-025."""
    cap = CapModel()
    for dly in range(4):
        for lag in range(5):
            cap_setup(v, reg, cap, dly, 2)
            first = rng.getrandbits(8)
            v.pad(first); cap.pad = first
            data = [rng.getrandbits(8) for _ in range(5)]
            pix_seq(v, cap, data, 24, lag)
            check_dma(v, cap)
    v.reqdma()


def t_dma_4phase(v, reg, rng):
    """Purpose: 4-phase request/acknowledge with an acknowledge latency of 0..8 cycles.
    Software flow: reset; DMA latency random 0..8; send 6..16 pixels with a period long enough for one service per pixel.
    Checkpoints: assertion a_dma_4phase (request held until acknowledge, falls after it, never rises while the acknowledge
      is high); DMA bytes equal the pixels; REQDMA.
    Requirements: REQ-GPIO-029, REQ-GPIO-030."""
    cap = CapModel()
    lat = rng.randint(0, 8)
    cap_setup(v, reg, cap, 0, lat)
    data = [rng.getrandbits(8) for _ in range(rng.randint(6, 16))]
    pix_seq(v, cap, data, 16 + 2 * lat + rng.randint(0, 8), 0)
    check_dma(v, cap)
    v.reqdma()


def t_dma_pop_ack(v, reg, rng):
    """Purpose: the FIFO head is removed when the acknowledge rises; a read of GPIO_CAP_DATA has no side effect; the request
    timing of HDS v2.7 is exact: the request falls at the first PCLK edge that samples the acknowledge high, and rises again
    at the edge that follows the first edge that samples the acknowledge low (one PCLK cycle low after the acknowledge is seen low).
    Software flow: reset; DMA played by hand; 4 pixels (FIFO full); for each entry: read GPIO_CAP_DATA twice, raise the
    acknowledge, check the request at the next cycle, check status and head, lower the acknowledge, check the request at the
    next two cycles.
    Checkpoints: status 0x9 when full; both reads return the same head; request low in the cycle after the acknowledge is
      sampled high and stays low while it is high; after the rise the status and head show the remaining entries; after the
      acknowledge falls: request still low in the first cycle, high in the second cycle while entries remain (low when empty);
      end status EMPTY; REQDMA.
    Requirements: REQ-GPIO-029, REQ-GPIO-030 (HDS v2.7 request timing)."""
    cap = CapModel()
    cap_setup(v, reg, cap, 0, 2, stall=0, on=0)
    data = [rng.getrandbits(8) for _ in range(4)]
    cap.stalled = True
    pix_seq(v, cap, data, 12, 0)
    v.wait(20)
    v.r(OFF_CAP_STS, 0x9)
    entries = list(cap.fifo)
    for i, d in enumerate(entries):
        v.chkreq(1)
        v.r(OFF_CAP_DATA, d)
        v.r(OFF_CAP_DATA, d)
        v.ack(1)
        v.chkreq(0)                                          # falls at the first edge that samples the acknowledge high
        v.wait(3)
        v.chkreq(0)
        left = entries[i + 1:]
        v.r(OFF_CAP_STS, ((1 if len(left) >= 4 else 0) << 3) | ((1 if not left else 0) << 2))
        v.r(OFF_CAP_DATA, left[0] if left else 0)
        v.wait(6); v.chkreq(0)
        v.ack(0)
        v.chkreq(0)                                          # first edge samples the acknowledge low: the request stays low
        v.chkreq(1 if left else 0)                           # next edge: the request rises again (HDS v2.7)
        v.wait(3)
    v.chkreq(0)
    v.r(OFF_CAP_STS, 0x4)
    v.reqdma()


def t_dma_stall_stream(v, reg, rng):
    """Purpose: the FIFO absorbs a DMA stall of up to three pixel periods (up to 4 pixels) without loss.
    Software flow: reset; stall the DMA; send 1..4 pixels; release the DMA; send 4..10 more pixels.
    Checkpoints: every pixel reaches the DMA in order; final status EMPTY, OVR = 0; REQDMA.
    Requirements: REQ-GPIO-032, REQ-GPIO-026."""
    cap = CapModel()
    lat = rng.randint(0, 4)
    tp = rng.randint(10, 24)
    cap_setup(v, reg, cap, 0, lat, stall=1)
    cap.stalled = True
    stalled_pixels = rng.randint(1, 4)
    pix_seq(v, cap, [rng.getrandbits(8) for _ in range(stalled_pixels)], tp, 0)
    v.dmastall(0); cap.release()
    v.wait(12 * (stalled_pixels + 1) + 4 * lat + 20)
    pix_seq(v, cap, [rng.getrandbits(8) for _ in range(rng.randint(4, 10))], 16 + 2 * lat + rng.randint(0, 6), 0)
    check_dma(v, cap)
    v.r(OFF_CAP_STS, cap.status())
    v.reqdma()


def t_cap_regs(v, reg, rng):
    """Purpose: GPIO_CAP_CTL / GPIO_CAP_STS / GPIO_CAP_DATA access types and field values while the FIFO fills.
    Software flow: reset; stall the DMA; add pixels one by one; write the read-only fields; write and clear GPIO_CAP_CTL.
    Checkpoints: STS and DATA after each pixel (model); writes to read-only fields change nothing; CAP_CTL reads 0xD after
      writing all ones (DLY = 3, EN = 1, reserved 0) and 0 after clearing; STS = EMPTY after EN = 0.
    Requirements: REQ-GPIO-031, REQ-GPIO-006."""
    cap = CapModel()
    cap_setup(v, reg, cap, 0, 2, stall=1)
    cap.stalled = True
    v.r(OFF_CAP_STS, cap.status())
    for n in range(1, 5):
        pix_seq(v, cap, [rng.getrandbits(8)], 12, 0)
        v.wait(20)
        v.r(OFF_CAP_STS, cap.status())
        v.r(OFF_CAP_DATA, cap.head())
    v.w(OFF_CAP_STS, 0xFFFFFFFD)
    v.w(OFF_CAP_DATA, 0xFFFFFFFF)
    v.wait(6)
    v.r(OFF_CAP_STS, cap.status())
    v.r(OFF_CAP_DATA, cap.head())
    v.w(OFF_CAP_CTL, 0xFFFFFFFF)
    v.r(OFF_CAP_CTL, 0xD)
    v.w(OFF_CAP_CTL, 0)
    v.wait(8)
    v.r(OFF_CAP_CTL, 0)
    v.r(OFF_CAP_STS, 0x4)


def t_cap_enable_levels(v, reg, rng):
    """Purpose: the level of G at reset and at enable creates no capture and no request.
    Software flow: for G = 0/1 at reset and G = 0/1 at enable: reset, set SYNC_EN, set EN, wait, clear EN.
    Checkpoints: GPIO_CAP_STS = EMPTY and request low in all four combinations.
    Requirements: REQ-GPIO-033."""
    start(v, reg)
    v.pad(0); v.dmacfg(2, 0, 1)
    for strobe_at_reset in (0, 1):
        for strobe_at_enable in (0, 1):
            v.rst(0, 4)
            v.stb(strobe_at_reset)
            v.wait(20)
            v.w(OFF_CTL, 0xFF)
            v.stb(strobe_at_enable); v.wait(6)
            v.w(OFF_CAP_CTL, 1); v.wait(40)
            v.r(OFF_CAP_STS, 0x4); v.chkreq(0)
            v.w(OFF_CAP_CTL, 0); v.wait(10)
    v.rst(0, 4); v.stb(1); v.wait(20)


def t_dma_fault_ack(v, reg, rng):
    """Purpose: an acknowledge that is high while no request is pending is ignored: no request, no removal (F-001 fix).
    Software flow: reset; DMA by hand; set EN; raise the acknowledge; capture pixel 0x5A; lower the acknowledge; clear EN.
    Checkpoints: request stays low and one entry waits (STS = 0) while the acknowledge is high; the request rises after
      the acknowledge fell; GPIO_CAP_DATA = 0x5A (not removed); request low after EN = 0.
    Requirements: REQ-GPIO-029 (HDS v2.6: acknowledge-low rule for the first request)."""
    start(v, reg)
    v.pad(0); v.stb(1); v.dmacfg(2, 0, 0)
    v.w(OFF_CAP_CTL, 1); v.wait(8)
    v.ack(1); v.wait(6)
    v.pixfall(0x5A, 0); v.wait(8); v.stb(1); v.wait(30)
    v.chkreq(0)
    v.r(OFF_CAP_STS, 0x0)
    v.ack(0); v.wait(6)
    v.chkreq(1)
    v.r(OFF_CAP_DATA, 0x5A)
    v.w(OFF_CAP_CTL, 0); v.wait(8)
    v.chkreq(0)


TESTS = {
    't_reg_map_generated': t_reg_map_generated, 't_reg_reset_reserved': t_reg_reset_reserved, 't_version': t_version,
    't_apb_timing': t_apb_timing, 't_apb_strobe': t_apb_strobe, 't_apb_unmapped': t_apb_unmapped, 't_apb_alias_high': t_apb_alias_high,
    't_apb_pslverr_pprot': t_apb_pslverr_pprot, 't_apb_prdata_hold': t_apb_prdata_hold, 't_pad_out_oe': t_pad_out_oe,
    't_apb_proto_random': t_apb_proto_random,
    't_cap_stream': t_cap_stream, 't_cap_disabled': t_cap_disabled, 't_cap_fifo_full': t_cap_fifo_full, 't_ovr_w1c_race': t_ovr_w1c_race,
    't_cap_abort': t_cap_abort, 't_cap_disable_pipe': t_cap_disable_pipe,
    't_cap_dly': t_cap_dly, 't_dma_4phase': t_dma_4phase, 't_dma_pop_ack': t_dma_pop_ack, 't_dma_stall_stream': t_dma_stall_stream,
    't_cap_regs': t_cap_regs, 't_cap_enable_levels': t_cap_enable_levels, 't_dma_fault_ack': t_dma_fault_ack,
}


import gen_events  # noqa: E402
import types as _types  # noqa: E402

TESTS.update(gen_events.make(_types.SimpleNamespace(CapModel=CapModel, start=start, rd_all=rd_all, check_dma=check_dma,
                                                    RACE_CNT=RACE_CNT, RACE_RAW=RACE_RAW, RACE_CNT_BY_RAW=RACE_CNT_BY_RAW)))
EVENT_TESTS = gen_events.EVENT_TESTS
osc_half_ns = gen_events.osc_half_ns


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--regs')
    ap.add_argument('--test')
    ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--out')
    ap.add_argument('--list', action='store_true')
    ap.add_argument('--doc', action='store_true', help='print the header of every testcase')
    a = ap.parse_args()
    if a.list:
        print('\n'.join(sorted(TESTS)))
        return 0
    if a.doc:
        for t in sorted(TESTS):
            print('## %s\n%s\n' % (t, (TESTS[t].__doc__ or 'NO HEADER').strip()))
        return 0
    if not (a.regs and a.test and a.out) or a.test not in TESTS:
        print('ERROR: need --regs, --test (known id) and --out', file=sys.stderr)
        return 2
    rng = random.Random('%s:%d' % (a.test, a.seed))
    reg = RegModel(a.regs)
    v = V()
    if a.test in EVENT_TESTS:
        TESTS[a.test](v, reg, rng, osc_half_ns(a.test, a.seed))
    else:
        TESTS[a.test](v, reg, rng)
    v.wait(20)
    v.end()
    with open(a.out, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(v.lines) + '\n')
    return 0


if __name__ == '__main__':
    sys.exit(main())
