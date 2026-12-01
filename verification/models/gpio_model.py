#!/usr/bin/env python3
"""Independent reference models for the GPIO verification plan (sim/docs/00_plan/verification_plan.md, section 5.2).

Purpose : predict, from the requirements and the register description only, the settled values that the DUT must show.
          The models use no RTL file. They are transaction-level: a read is predicted only at a quiescent point
          (the generator waits long enough after any stimulus), which is how the vectors use them.
Usage   : imported by gen_vectors.py (python -m py_compile to check).
Inputs  : the register description JSON of the plan (change_dma/regs_bugfix.json: names, offsets, fields, access, reset).
Outputs : predicted register values, capture FIFO contents and status.
Exit    : not a command; no exit code.
"""
import json


def parse_bits(text):
    text = text.strip('[]')
    if ':' in text:
        hi, lo = text.split(':')
        return int(hi), int(lo)
    return int(text), int(text)


class RegModel:
    """Register file model: rw, ro and w1c fields with byte-lane writes (REQ-GPIO-002, 006, 013, 015, 016)."""

    def __init__(self, regs_json):
        j = json.load(open(regs_json, encoding='utf-8'))
        self.regs = {}
        for r in j['registers']:
            base = int(r['offset'], 16)
            reps = r.get('repeat')
            offs = [base]
            if reps:
                offs = [base + i * int(reps['stride'], 16) for i in range(int(reps['count']))]
            for off in offs:
                fields = []
                for f in r['fields']:
                    hi, lo = parse_bits(f['bits'])
                    fields.append((f['name'], hi, lo, f['type'], int(f['reset'], 16)))
                self.regs[off] = (r['name'], fields)
        self.pad = 0
        self.reset()

    def reset(self):
        self.val = {}
        for off, (name, fields) in self.regs.items():
            v = 0
            for fname, hi, lo, typ, rst in fields:
                v |= (rst & ((1 << (hi - lo + 1)) - 1)) << lo
            self.val[off] = v
        self.settle()

    def mapped(self, addr):
        return addr in self.regs

    def write(self, addr, data, strb):
        if addr not in self.regs:
            return
        name, fields = self.regs[addr]
        v = self.val[addr]
        for fname, hi, lo, typ, rst in fields:
            for b in range(lo, hi + 1):
                if not (strb >> (b // 8)) & 1:
                    continue
                bit = (data >> b) & 1
                if typ == 'rw':
                    v = (v & ~(1 << b)) | (bit << b)
                elif typ == 'w1c' and bit:
                    v &= ~(1 << b)
        self.val[addr] = v
        self.settle()

    def raw_off(self):
        return [o for o, (n, f) in self.regs.items() if n == 'gpio_raw_int'][0]

    def off(self, name):
        return [o for o, (n, f) in self.regs.items() if n == name][0]

    def settle(self):
        """Settled hardware effects (REQ-GPIO-013, 015, 016): injection and a low level keep RAW_INT set; INT_STA = RAW & EN."""
        if 'gpio_raw_int' not in [n for n, f in self.regs.values()]:
            return
        raw, inj, en, mode = self.off('gpio_raw_int'), self.off('gpio_int_inj'), self.off('gpio_int_en'), self.off('gpio_int_mode')
        low = 0
        for pin in range(8):
            m = (self.val[mode] >> (2 * pin)) & 3
            if m == 3 and not (self.pad >> pin) & 1:
                low |= 1 << pin
            if m == 2 and (self.pad >> pin) & 1:
                low |= 1 << pin
        self.val[raw] |= (self.val[inj] | low) & 0xFF
        self.val[self.off('gpio_int_sta')] = self.val[raw] & self.val[en] & 0xFF
        self.val[self.off('gpio_in')] = self.pad & 0xFF

    def pad_set(self, newpad):
        """A settled change of the pad value (REQ-GPIO-012, 013, 018): each changed pin gives one edge event.
        Interrupt: mode 00 rising, 01 falling. Counter: CNT_EN selects, CNT_FALL picks the edge; 32-bit wrap."""
        newpad &= 0xFF
        mode, raw = self.off('gpio_int_mode'), self.off('gpio_raw_int')
        cnt_en, cnt_fall = self.val[self.off('gpio_cnt_en')], self.val[self.off('gpio_cnt_fall')]
        for pin in range(8):
            old, new = (self.pad >> pin) & 1, (newpad >> pin) & 1
            if old == new:
                continue
            rising = new == 1
            m = (self.val[mode] >> (2 * pin)) & 3
            if (m == 0 and rising) or (m == 1 and not rising):
                self.val[raw] |= 1 << pin
            if (cnt_en >> pin) & 1 and (((cnt_fall >> pin) & 1) == (0 if rising else 1)):
                c = self.off('gpio_edge_count_%d' % pin)
                self.val[c] = (self.val[c] + 1) & 0xFFFFFFFF
        self.pad = newpad
        self.settle()

    def reset_with_pad(self, pad):
        """Reset of both domains with the pad already at `pad`: a high pad gives a rising event (REQ-GPIO-020)."""
        self.reset()
        self.pad = pad & 0xFF
        self.val[self.off('gpio_raw_int')] |= self.pad
        self.settle()

    def count(self, pin):
        return self.val[self.off('gpio_edge_count_%d' % pin)]

    def read(self, addr):
        if addr not in self.regs:
            return 0
        name, fields = self.regs[addr]
        v = 0
        for fname, hi, lo, typ, rst in fields:
            v |= self.val[addr] & (((1 << (hi - lo + 1)) - 1) << lo)
        return v

    def int_out(self):
        return 1 if self.val[self.off('gpio_int_sta')] else 0

    def rw_offsets(self):
        return [o for o, (n, f) in self.regs.items() if any(t in ('rw', 'w1c') for _, _, _, t, _ in f)]


class CapModel:
    """Pixel capture model (REQ-GPIO-024..032) at the settled level: FIFO of 4, OVR, stall, DLY against the data lag."""
    DEPTH = 4

    def __init__(self):
        self.en = 0
        self.dly = 0
        self.fifo = []
        self.ovr = 0
        self.pad = 0           # value of the data pins before the next pixel
        self.dma_taken = []    # bytes the DMA took (not stalled)
        self.stalled = False

    def enable(self, en, dly):
        if self.en and not en:
            self.fifo = []     # REQ-GPIO-028: flush, OVR kept
        self.en, self.dly = en, dly

    def pixel(self, data, lag):
        """One falling edge of G; the data change lag cycles later. Sample is exact when lag <= DLY (REQ-GPIO-025)."""
        sampled = data if lag <= self.dly else self.pad
        self.pad = data
        if not self.en:
            return
        if len(self.fifo) >= self.DEPTH:
            self.ovr = 1       # REQ-GPIO-026, 027
            return
        self.fifo.append(sampled)
        if not self.stalled:
            self.drain()

    def drain(self):
        while self.fifo:
            self.dma_taken.append(self.fifo.pop(0))

    def release(self):
        self.stalled = False
        self.drain()

    def status(self):
        """GPIO_CAP_STS settled value (REQ-GPIO-031): FULL[3], EMPTY[2], OVR[1], REQ[0]."""
        full = 1 if len(self.fifo) >= self.DEPTH else 0
        empty = 1 if not self.fifo else 0
        req = 1 if self.fifo and self.en else 0
        return (full << 3) | (empty << 2) | (self.ovr << 1) | req

    def head(self):
        return self.fifo[0] if self.fifo else 0
