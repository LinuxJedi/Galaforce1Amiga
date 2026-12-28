"""Run the original Galaforce on a stub BBC Micro.

Only what the game touches is modelled: a 6502, 32K of RAM, the MOS calls it
makes, and the 50Hz vsync event that drives the tune player.
"""
import ctypes
import os
import subprocess
import tempfile

import beebasm_lite

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..", "bbc")

# Rough costs, in 2MHz cycles, of the MOS code we do not run.
OSBYTE_CYCLES = 180
OSWORD_CYCLES = 350
VSYNC_IRQ_CYCLES = 1650       # vsync plus two 100Hz ticks
EVENT_RET = 0xFFF0            # fake return address for the event handler


class Cpu(ctypes.Structure):
    _fields_ = [("mem", ctypes.c_uint8 * 65536), ("trap", ctypes.c_uint8 * 65536),
                ("seen", ctypes.c_uint8 * 65536),
                ("a", ctypes.c_uint8), ("x", ctypes.c_uint8), ("y", ctypes.c_uint8),
                ("s", ctypes.c_uint8), ("p", ctypes.c_uint8), ("pc", ctypes.c_uint16),
                ("cyc", ctypes.c_uint64)]


def core():
    src = os.path.join(HERE, "cpu6502.c")
    out = os.path.join(tempfile.gettempdir(), f"cpu6502-{os.getuid()}-{int(os.path.getmtime(src))}.so")
    if not os.path.exists(out):
        mine = f"{out}.{os.getpid()}"       # several tests may want it at once
        subprocess.check_call(["clang", "-O2", "-shared", "-fPIC", "-o", mine, src])
        os.replace(mine, out)
    lib = ctypes.CDLL(out)
    lib.run.argtypes = [ctypes.POINTER(Cpu), ctypes.c_uint64]
    return lib


class Beeb:
    def __init__(self):
        self.lib = core()
        _, game = beebasm_lite.build(ROOT)
        self.sym = game.sym
        self.cpu = c = Cpu()
        blob = game.saved["GAME"]
        for i in range(256):                       # what DOWN.asm does
            c.mem[0x700 + i] = blob[i]
        for i, b in enumerate(blob[256:]):
            if 0xA00 + i < 0x3000:
                c.mem[0xA00 + i] = b
        down = beebasm_lite.Assembler(ROOT).assemble(os.path.join(ROOT, "Prebuild.mak"))
        for i in range(56):
            c.mem[self.sym["hsnum"] + i] = down.mem[down.sym["highval"] + i]
        for i in range(80):
            c.mem[self.sym["hstxt"] + i] = down.mem[down.sym["highname"] + i]
        c.pc, c.s, c.p = self.sym["exec"], 0xFF, 0x20
        self.traps = {}
        for a, f in ((0xFFF4, self.osbyte), (0xFFEE, self.oswrch), (0xFFF1, self.osword),
                     (EVENT_RET, self.event_done)):
            self.trap(a, f)
        self.vsync_at = 40000
        self.event_on = False
        self.keys = set()                          # negative INKEY codes held
        self.typed = []                            # characters waiting to be read
        self.joy_fire = False
        self.joy_x = self.joy_y = 0x80
        self.sounds = []
        self.frame = 0
        self.stop = False

    def trap(self, addr, fn):
        addr = self.sym.get(addr, addr)
        self.cpu.trap[addr] = 1
        self.traps[addr] = fn

    def rts(self):
        c = self.cpu
        c.s = (c.s + 1) & 0xFF
        lo = c.mem[0x100 + c.s]
        c.s = (c.s + 1) & 0xFF
        c.pc = ((c.mem[0x100 + c.s] << 8 | lo) + 1) & 0xFFFF
        c.cyc += 6

    def push(self, v):
        self.cpu.mem[0x100 + self.cpu.s] = v
        self.cpu.s = (self.cpu.s - 1) & 0xFF

    def osbyte(self):
        c = self.cpu
        c.cyc += OSBYTE_CYCLES
        if c.a == 14 and c.x == 4:
            self.event_on = True
        elif c.a == 0x80:
            if c.x == 0:
                c.x = 1 if self.joy_fire else 0
            else:
                c.y = self.joy_x if c.x == 1 else self.joy_y
        elif c.a == 0x81 and c.y == 0xFF:
            c.x = c.y = 0xFF if c.x in self.keys else 0
        elif c.a == 0x81:
            if self.typed:
                c.x, c.y = self.typed.pop(0), 0
                c.p &= ~1
            else:
                c.cyc += 40000
                c.y, c.p = 0xFF, c.p | 1
        self.rts()

    def oswrch(self):
        c = self.cpu
        if c.a == 22:
            for i in range(0x3000, 0x8000):
                c.mem[i] = 0
        self.rts()

    def osword(self):
        c = self.cpu
        c.cyc += OSWORD_CYCLES
        p = c.x | c.y << 8
        w = [c.mem[p + i] | c.mem[p + i + 1] << 8 for i in range(0, 8, 2)]
        self.sounds.append((self.cpu.cyc, *w))
        self.rts()

    def event_done(self):
        c = self.cpu
        c.a, c.x, c.y = self.saved
        c.s = (c.s + 1) & 0xFF
        c.p = c.mem[0x100 + c.s] | 0x20
        c.s = (c.s + 1) & 0xFF
        lo = c.mem[0x100 + c.s]
        c.s = (c.s + 1) & 0xFF
        c.pc = c.mem[0x100 + c.s] << 8 | lo

    def vsync(self):
        c = self.cpu
        self.frame += 1
        self.vsync_at += 40000
        c.cyc += VSYNC_IRQ_CYCLES
        c.mem[0xFC] = c.a
        if self.event_on:
            self.push(c.pc >> 8)
            self.push(c.pc & 0xFF)
            self.push(c.p)
            self.saved = (c.a, c.x, c.y)
            self.push((EVENT_RET - 1) >> 8)
            self.push((EVENT_RET - 1) & 0xFF)
            c.p |= 4
            c.a = 4
            c.pc = c.mem[0x220] | c.mem[0x221] << 8

    def run(self, cycles=None, until=None):
        c = self.cpu
        end = c.cyc + cycles if cycles else 1 << 62
        self.stop = False
        while not self.stop and c.cyc < end:
            r = self.lib.run(ctypes.byref(c), min(end, self.vsync_at))
            if r == 2:
                raise RuntimeError(f"bad opcode at {c.pc:04X}")
            if r == 1:
                fn = self.traps[c.pc]
                pc = c.pc
                fn()
                if c.pc == pc and not self.stop:   # observer trap: step over it
                    self.step_over(pc)
            elif c.cyc >= self.vsync_at:
                if c.p & 4:                        # interrupts masked: retry shortly
                    self.lib.run(ctypes.byref(c), c.cyc + 1)
                else:
                    self.vsync()

    def step_over(self, pc):
        c = self.cpu
        c.trap[pc] = 0
        self.lib.run(ctypes.byref(c), c.cyc + 1)
        c.trap[pc] = 1

    def peek(self, name, n=1):
        a = self.sym.get(name, name)
        return c if n == 1 and (c := self.cpu.mem[a]) is not None else bytes(self.cpu.mem[a:a + n])

    def poke(self, name, v):
        self.cpu.mem[self.sym.get(name, name)] = v

    def screen(self):
        """160x256 list of rows of logical colours 0-15."""
        m = self.cpu.mem
        rows = []
        for y in range(256):
            row = bytearray()
            base = 0x3000 + (y >> 3) * 640 + (y & 7)
            for x in range(80):
                b = m[base + x * 8]
                for s in (1, 0):
                    row.append((b >> s & 1) | (b >> (s + 1) & 2) | (b >> (s + 2) & 4) | (b >> (s + 3) & 8))
            rows.append(bytes(row))
        return rows

    def png(self, path):
        write_png(path, self.screen())


PALETTE = [(0, 0, 0), (255, 0, 0), (0, 255, 0), (255, 255, 0),
           (0, 0, 255), (255, 0, 255), (0, 255, 255), (255, 255, 255)] * 2


def write_png(path, rows, sx=4, sy=2):
    import struct
    import zlib
    raw = b""
    for r in rows:
        line = b"\0" + b"".join(bytes(PALETTE[p]) * sx for p in r)
        raw += line * sy
    w, h = len(rows[0]) * sx, len(rows) * sy

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
