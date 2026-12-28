#!/usr/bin/env python3
"""Play the same game on the port and on the original, and compare them.

The original 6502 code runs on the stub BBC in bbc.py. Once per pass of
whichever loop it is in, its variables, the sounds it has made and its screen
are noted down. A TESTMODE build of the port does the same under Copperline
with the same inputs, and then every byte has to match.

The enhanced version is the same game with another picture, so it has to match
too, all but the screen. Some scenarios play it that way (--enhanced), and some
keep changing over (--switch): each time the original comes back, its picture
has to be right again. While the enhanced version is on, the port also checks
that nothing it draws is left behind.

    lockstep.py                     the full set of scenarios
    lockstep.py play --wave 13      one scenario

Set COPPERLINE to the emulator's path if it is not on the PATH.
"""
import argparse
import concurrent.futures
import os
import random
import re
import shutil
import struct
import subprocess
import sys
import tempfile

import bbc

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "src")

# The head of every loop that calls wait_pass in the port
SYNC = ("main_loop", "wait_loop", "srlp", "dl2", "game_over2", "gn6",
        "pause1", "pause2", "pause3")

# Input bits, as in galaforce.s
LEFT, RIGHT, UP, DOWN, FIRE, SPACE, ESC, S, K, P, JLEFT, JRIGHT, JUP, JDOWN, JFIRE, VERSION = (
    1 << i for i in range(16))
KEYS = {LEFT: 0x9E, RIGHT: 0xBD, UP: 0xB7, DOWN: 0x97, FIRE: 0xB6, SPACE: 0x9D,
        ESC: 0x8F, S: 0xAE, K: 0xB9, P: 0xC8}


def layout():
    """Offsets of everything in galaforce.s's rs structures."""
    env, counter = {}, 0
    size = {"b": 1, "w": 2, "l": 4}
    for line in open(os.path.join(SRC, "galaforce.s")):
        line = line.split(";")[0].rstrip()
        if re.match(r"\s+rsreset", line):
            counter = 0
        elif re.match(r"\s+rseven", line):
            counter += counter & 1
        elif m := re.match(r"(\w*)\s+rs\.([bwl])\s+(.+)", line):
            if m[1]:
                env[m[1]] = counter
            try:
                counter += size[m[2]] * eval(m[3].replace("/", "//"), {}, env)
            except NameError:
                break                       # past what the test looks at
        elif m := re.match(r"(\w+)\s+equ\s+(\d+)\s*$", line):
            env[m[1]] = int(m[2])
    return env


class Layout:
    """Which 6502 address each byte of the port's variables comes from."""

    def __init__(self, sym):
        v = self.v = layout()
        self.size = v["vars_traced"]
        self.addr = [None] * self.size
        self.mask = bytearray(self.size)
        self.name = ["?"] * self.size
        top = 0x80                          # flags where only bit 7 is used

        def put(off, name, addr, mask=0xFF):
            self.addr[off], self.mask[off], self.name[off] = addr, mask, name

        def array(base, count, rec, fields):
            for field, src, mask in fields:
                for i in range(count):
                    put(v[base] + i * v[rec] + v[field], f"{src}[{i}]", sym[src] + i, mask)

        array("vars_alien", v["maxaliens"], "al_SIZEOF", [
            ("al_st", "alst", 0x81), ("al_gra", "algra", 255), ("al_patoff", "alpatoff", 255),
            ("al_count", "alcount", 255), ("al_mult", "almult", 255),
            ("al_direct", "aldirect", 255), ("al_x", "alx", 255), ("al_y", "aly", 255),
            ("al_loop_count", "al_loop_count", 255), ("al_loop_start", "al_loop_start", 255),
            ("al_reflect", "alpatreflect", top)])
        array("vars_init", v["maxpatt"], "in_SIZEOF", [
            ("in_st", "initst", top), ("in_x", "initx", 255), ("in_y", "inity", 255),
            ("in_del", "initdel", 255), ("in_count", "initcount", 255), ("in_num", "initnum", 255),
            ("in_relx", "initrelx", 255), ("in_rely", "initrely", 255),
            ("in_gra", "initgra", 255), ("in_pnum", "initpnum", 255)])
        array("vars_mybull", v["mymaxbull"], "bu_SIZEOF", [
            ("bu_st", "mybullst", top), ("bu_x", "mybullx", 255), ("bu_y", "mybully", 255)])
        array("vars_albull", v["almaxbull"], "bu_SIZEOF", [
            ("bu_st", "albullst", top), ("bu_x", "albullx", 255), ("bu_y", "albully", 255),
            ("bu_speed", "albullspeed", top)])
        for i in range(v["numstars"]):
            o = v["vars_star"] + i * v["st_SIZEOF"]
            put(o, f"star[{i}].high", sym["stardat"] + 3 * i + 1)
            put(o + 1, f"star[{i}].low", sym["stardat"] + 3 * i)
            put(o + 2, f"star[{i}].colour", sym["stardat"] + 3 * i + 2)
        for i in range(3):
            put(v["rnd"] + 1 + i, f"rand1[{i}]", sym["rand1"] + i)
        for i in range(7):
            put(v["myscore"] + i, f"myscore[{i}]", sym["myscore"] + i)
            put(v["hiscore"] + i, f"hiscore[{i}]", sym["hiscore"] + i)
        for n in ("counter expldelay aliens aliensm1 lives myx myy wavoff almove curwave "
                  "procst mybullact albullact initact bombdel dem_section demo_count "
                  "demo_direction counter_sound").split():
            put(v[n], n, sym[n])
        for n in "myst sound_flag key_joy_flag demo_flag extra_life_flag sixteen_flag pause_flag".split():
            put(v[n], n, sym[n], top)
        put(v["entropy"], "&FC", 0xFC)
        put(v["whichstar"], "whichstar", sym["whichstar"])

        # pointers are compared as indexes into the vector tables
        self.pointers = [(v["wavbase"], "wavbase", sym["wavbase"], sym["wavbase"] + 1, 0)]
        for i in range(v["maxaliens"]):
            self.pointers.append((v["vars_alien"] + i * v["al_SIZEOF"] + v["al_path"],
                                  f"alpat[{i}]", sym["alpatlow"] + i, sym["alpathigh"] + i, 1))
        # pointers the original leaves behind in slots it reuses
        self.whichstar = v["whichstar"]
        self.fetch = [a if a is not None else 0 for a in self.addr]
        self.wave_vec = {sym["wave%d" % i]: i for i in range(16)}
        self.path_vec = {sym["patdat%d" % i]: i for i in range(30)}


def rol(v, n):
    return (v << n | v >> (32 - n)) & 0xFFFFFFFF


# One hex digit per plane for each MODE 2 byte: a BBC pixel is two lores ones
PLANES = [bytes(b"0"[0] if d == 0 else ord("%X" % d) for d in
                ((12 if b >> (2 * p + 1) & 1 else 0) | (3 if b >> (2 * p) & 1 else 0) for b in range(256)))
          for p in range(4)]


def screen_hash(mem):
    h = 0
    flash = []
    for y in range(256):
        start = 0x3000 + (y >> 3) * 640 + (y & 7)
        row = mem[start:start + 640:8][:80]
        for p in range(3):
            for v in struct.unpack(">10I", bytes.fromhex(row.translate(PLANES[p]).decode())):
                h = (((h << 1) | (h >> 31)) + v) & 0xFFFFFFFF
        f = bytes.fromhex(row.translate(PLANES[3]).decode())
        if y >> 3 == 16:
            flash.append(f)
        elif any(f):
            raise RuntimeError(f"flashing colour on line {y}, which the port cannot show")
    for f in flash:
        for v in struct.unpack(">10I", f):
            h = (((h << 1) | (h >> 31)) + v) & 0xFFFFFFFF
    return h


class MosSound:
    """How OS 1.20 plays sounds: its 100Hz interrupt, from the annotated
    disassembly at https://tobylobster.github.io/mos/ (from $EB47)."""

    class Channel:
        level, phase, dur, sub, env, pitch, out = -64, 4, 0, 5, None, 0, 0
        steps = psteps = poff = 0
        section = -1
        busy = False
        queued = None

    def __init__(self, envelopes):
        self.env = envelopes                # number: 13 bytes, as for ENVELOPE
        self.ch = [self.Channel() for _ in range(4)]

    def sound(self, chan, amp, pitch, dur):
        assert chan & 0x10, "every sound in the game cuts off the last one"
        self.ch[chan & 3].queued = (amp - 65536 if amp > 32767 else amp, pitch & 255, dur & 255)

    def flush(self):
        for c in self.ch:
            c.level, c.phase, c.dur, c.busy, c.queued = -64, 4, 0, False, None

    def tick(self):
        """Returns (volume, pitch) for each channel."""
        for c in self.ch:
            if c.busy or c.queued:
                self.channel(c)
        return [((c.level + 64) >> 3, c.out) for c in self.ch]

    def note_over(self, c):
        if c.env is None:
            c.level, c.phase = -64, 4
        elif c.phase != 4:
            c.phase = 3

    def channel(self, c):
        if c.queued:
            amp, c.pitch, c.dur = c.queued
            c.queued, c.busy, c.out = None, True, c.pitch
            c.phase, c.steps, c.sub, c.section, c.psteps, c.poff = 0, 1, 5, -1, 0, 0
            c.env = self.env[amp] if amp > 0 else None
            if c.env is None:
                c.level = 63 - 8 * (15 + amp)
        elif c.dur == 0:
            self.note_over(c)
        if c.dur not in (0, 255):
            c.sub -= 1
            if c.sub == 0:
                c.sub, c.dur = 5, c.dur - 1
                if c.dur == 0:
                    self.note_over(c)
        if c.env is None:
            return
        if c.steps:
            c.steps -= 1
            if c.steps:
                return
        c.steps = c.env[0] & 127
        if c.phase < 4:
            signed = [v - 256 if v > 127 else v for v in c.env]
            target = (signed[11:13] + [0, 0])[c.phase] - 63
            change = signed[7 + c.phase]
            c.level = max(-64, min(63, c.level + change))
            if ((c.level - target) & 128) == ((change - 1) & 128):
                c.level, c.phase = target, c.phase + 1
        if c.section == 3:
            return
        if c.psteps == 0:
            c.section += 1
            if c.section == 3:
                if c.env[0] & 128:
                    return
                c.section = c.poff = 0
            c.psteps = c.env[4 + c.section]
            if c.psteps == 0:
                return
        c.psteps -= 1
        c.poff = (c.poff + c.env[1 + c.section]) & 255
        c.out = (c.poff + c.pitch) & 255


def envelopes():
    """The ENVELOPE statements in the original's BASIC loader."""
    text = open(os.path.join(bbc.ROOT, "bas_extra", "LOADER.bas.txt")).read()
    env = {}
    for line in re.findall(r"ENVELOPE\s*([-+\d, ]+)", text):
        n, *v = map(int, line.split(","))
        assert len(v) == 13, line
        env[n] = [i & 255 for i in v]
    return env


class Reference:
    """The original, run a pass at a time."""

    def __init__(self, passes, wave, cheat, player, score=None, switch=None):
        self.score = score
        # switch: None for the original, 0 for the enhanced version, or the
        # number of passes between changes, on average
        self.switch, self.enhanced, self.r = switch, False, random.Random(passes + wave)
        self.passes, self.wave, self.cheat, self.player = passes, wave, cheat, player
        self.b = b = bbc.Beeb()
        self.lay = Layout(b.sym)
        self.records, self.inputs, self.screens = [], [0], {}
        self.where = []
        self.sndhash = self.scrhash = self.volhash = 0
        self.mos, self.mos_seen = MosSound(envelopes()), 0
        self.sounds_seen = 0
        self.n = 0
        self.first, self.in_event = True, False
        m = b.cpu.mem
        m[0xFC], m[0xFE44], m[0x240] = 0, 0x5A, 0x3C
        b.vsync_at = 1 << 62                # the event runs once a pass instead
        for name in SYNC:
            b.trap(name, lambda name=name: self.sync(name))
        for name in ("delay", "delay2"):
            b.trap(name, b.rts)
        for name in ("rand", "process_demo"):   # carry in is whatever ran last
            b.trap(name, self.clear_carry)
        b.trap("restart", self.restart)
        b.trap(b.sym["restart"] + 14, self.pick_wave)
        b.trap(0xFFEE, self.oswrch)
        b.trap(0xFFF4, self.osbyte)

    def clear_carry(self):
        self.b.cpu.p &= ~1

    def restart(self):
        if self.first:
            self.first = False
            self.b.cpu.y = self.wave

    def pick_wave(self):                    # so that a game can start past wave 16
        self.b.cpu.y &= 15

    def oswrch(self):
        if self.b.cpu.a == 7:
            self.b.sounds.append((0, 0x13, 0xFFF1, 101, 7))
        self.b.oswrch()

    def osbyte(self):
        c = self.b.cpu
        if c.a == 15:                       # flush everything: marked by a 0
            self.b.sounds.append((0, 0, 0, 0, 0))
        if c.a == 0x81 and c.y != 0xFF:     # what test_getkey has
            self.b.typed = [b"ABCDEFGHIJKLMNOP\x7f\x7f7 \x7f09!Z\x7f\x7f\x7f\x7fQ1\r"[self.n & 31]]
        self.b.osbyte()

    def sync(self, name):
        b, c = self.b, self.b.cpu
        if self.in_event:                   # back from the tune player
            self.in_event = False
            self.tick_sound()
            return
        mem = bytes(c.mem)
        for _, *words in b.sounds[self.sounds_seen:]:
            for w in words if words[0] else ():
                h = rol(self.sndhash, 5)
                self.sndhash = (h & 0xFFFF0000) | ((h + w) & 0xFFFF)
        self.sounds_seen = len(b.sounds)
        self.where.append(name)
        self.records.append((mem, self.sndhash, self.scrhash, self.volhash))
        if self.n & 7 == 0 and not self.enhanced:
            self.scrhash = screen_hash(mem)
            self.screens[self.n] = mem
        self.n += 1
        if self.n >= self.passes:
            b.stop = True
            return
        i = self.player(self, name)
        if i & JLEFT:                       # no stick can point both ways
            i &= ~JRIGHT
        if i & JUP:
            i &= ~JDOWN
        if self.switch is not None:
            if self.n == 1 or self.switch and self.r.random() < 1 / self.switch:
                i |= VERSION
                self.enhanced = not self.enhanced
        self.inputs.append(i)
        b.keys = {k for bit, k in KEYS.items() if i & bit}
        b.joy_x = 0xFF if i & JLEFT else 0 if i & JRIGHT else 0x80
        b.joy_y = 0xFF if i & JUP else 0 if i & JDOWN else 0x80
        b.joy_fire = bool(i & JFIRE)
        c.mem[0xFC] = (self.n * 37 + 11) & 255
        if self.cheat and b.peek("lives"):
            b.poke("lives", 3)
        if self.score and self.n == 400:    # TEST_SCORE_PASS
            for i, d in enumerate(self.score):
                b.poke(b.sym["myscore"] + i, int(d))
        if b.event_on:
            self.in_event = True
            b.vsync()
            c.mem[0xFC] = (self.n * 37 + 11) & 255
            b.vsync_at = 1 << 62
        else:
            self.tick_sound()

    def tick_sound(self):
        for _, *words in self.b.sounds[self.mos_seen:]:
            if words[0]:
                self.mos.sound(*words)
            else:
                self.mos.flush()
        self.mos_seen = len(self.b.sounds)
        for _ in range(2):
            for vol, pitch in self.mos.tick():
                h = rol(self.volhash, 5)
                self.volhash = (h & 0xFFFF0000) | ((h + (vol << 8 | pitch if vol else 0)) & 0xFFFF)

    def run(self):
        self.b.run()
        return self


# ---------------------------------------------------------------------------
# Players: given the state of the original, decide what to press next.

def idle(ref, where):
    """Never touch anything: title, high scores, demo and back again."""
    return 0


class Gamer:
    """Plays properly: keeps out of the way of things and shoots at the rest."""

    MOVES = [(0, 0), (-1, 0), (1, 0), (0, -3), (0, 3), (-1, -3), (1, -3), (-1, 3), (1, 3)]

    def __init__(self, seed, joystick=False, fiddle=False, quits=False, steady=False, start=0):
        self.r, self.steady, self.start = random.Random(seed), steady, start
        self.joystick, self.fiddle, self.quits = joystick, fiddle, quits
        self.wander, self.dir = 0, 0
        self.hold, self.held = 0, 0
        self.past = []

    def steer(self, b):
        """The best (dx, dy) by looking a few passes ahead."""
        x, y, n = b.peek("myx"), b.peek("myy"), b.peek("aliens")
        now = {a: (px, py) for a, (s, px, py) in enumerate(zip(
            b.peek("alst", 40)[:n], b.peek("alx", 40), b.peek("aly", 40))) if s & 0x81 == 0x80}
        self.past.append(now)
        self.past = self.past[-13:]
        things = []
        for a, (px, py) in now.items():
            ox, oy = self.past[0].get(a, (px, py))
            t = max(1, len(self.past) - 1)
            vx, vy = (px - ox) / t, (py - oy) / t
            if abs(vx) > 5 or abs(vy) > 24:
                vx = vy = 0
            things.append((px, py, vx, vy, 7, 18))
        for s, px, py, v in zip(b.peek("albullst", 6), b.peek("albullx", 6), b.peek("albully", 6),
                                b.peek("albullspeed", 6)):
            if s & 0x80:
                things.append((px - 2.5, py + 8, 0, 8 if v & 0x80 else 4, 4.5, 18))
        targets = [px + 6 * vx for px, py, vx, vy, w, h in things[:len(now)] if py < y - 20]
        best = None
        for m in self.MOVES:
            cost = 0
            for t in range(1, 15):
                sx = min(74, max(0, x + m[0] * min(t, 8)))
                sy = min(234, max(165, y + m[1] * min(t, 8)))
                for px, py, vx, vy, w, h in things:
                    if abs(px + vx * t - sx) < w and abs(py + vy * t - sy) < h:
                        cost += 400 / t
            sx = x + 4 * m[0]
            if targets:
                cost += min(abs(t - sx) for t in targets) * .5
            cost += abs(sx - 37) * .05 + abs(y + 4 * m[1] - 225) * .05
            if best is None or cost < best[0]:
                best = cost, m
        return best[1]

    def __call__(self, ref, where):
        r, b = self.r, ref.b
        left, right, up, down, fire = (
            (JLEFT, JRIGHT, JUP, JDOWN, JFIRE) if self.joystick else (LEFT, RIGHT, UP, DOWN, FIRE))
        if where == "srlp":
            return (JFIRE if self.joystick else SPACE) if ref.n % 40 == 39 and ref.n > self.start else 0
        if self.hold:
            self.hold -= 1
            return self.held
        if where in ("pause1", "pause2", "pause3"):
            self.hold, self.held = r.randrange(6), (P if r.random() < .5 else 0)
            return self.held
        i = fire if r.random() < .97 else 0
        if self.wander:
            self.wander -= 1
            i |= self.dir
        elif self.steady or r.random() < .99:
            dx, dy = self.steer(b)
            i |= (0, right, left)[dx] | (0, down, up)[(dy > 0) - (dy < 0)]
        else:
            self.wander = r.randrange(30)
            self.dir = r.choice((left, right, up, down, left | up, right | down, left | right, up | down))
        if self.fiddle and r.random() < .02:
            self.hold, self.held = r.randrange(1, 24), r.choice((S, K, P, S | K, P | S))
            if self.held & K:
                self.joystick = not self.joystick
            return self.held
        if self.quits and r.random() < .002:
            return ESC
        return i


# ---------------------------------------------------------------------------

def tool(var, name, *places):
    for p in (os.environ.get(var), shutil.which(name), *places):
        if p and os.path.exists(p):
            return p
    sys.exit(f"cannot find {name}: set {var}")


def run_port(ref, work, model):
    with open(os.path.join(work, "test.inp"), "wb") as f:
        f.write(bytes(map(int, ref.score)) + b"\0" if ref.score else b"\xff" * 8)
        f.write(struct.pack(f">{len(ref.inputs)}H", *ref.inputs))
    exe = os.path.join(work, "gftest")
    subprocess.check_call([
        tool("VASM", "vasmm68k_mot", "/opt/amiga/bin/vasmm68k_mot"), "-quiet", "-Fhunkexe",
        "-kick1hunks", "-nosym", "-nowarn=3019", "-m68000", f"-I{SRC}", f"-I{work}", "-DTESTMODE=1",
        f"-DTESTPASSES={ref.passes}", f"-DTESTWAVE={ref.wave}", f"-DTESTCHEAT={int(ref.cheat)}",
        "-o", exe, os.path.join(SRC, "galaforce.s")])
    # 28MHz only to get it over with sooner
    limit = 30 + ref.passes // 10
    p = subprocess.run([
        tool("COPPERLINE", "copperline"), "--factory", *model, "--noaudio", "--run", exe,
        "--exit-on-return", "--screenshot-after", str(limit), os.path.join(work, "end.png")],
        capture_output=True, text=True)
    trace = os.path.join(work, "trace.bin")
    if p.returncode or not os.path.exists(trace):
        raise RuntimeError(f"the port did not finish (status {p.returncode}); see {work}/end.png\n"
                           + p.stderr[-800:])
    return open(trace, "rb").read()


def compare(ref, trace, context=4):
    """Returns None, or a description of the first difference."""
    lay = ref.lay
    waves = {a: i for i, a in enumerate(struct.unpack(">16I", trace[:64]))}
    paths = {a: i for i, a in enumerate(struct.unpack(">30I", trace[64:184]))}
    size = lay.size + 16
    body = trace[184:]
    if len(body) != size * ref.passes:
        return f"trace has {len(body)} bytes, expected {size * ref.passes}"
    for n, (mem, snd, scr, vol) in enumerate(ref.records):
        rec = body[n * size:(n + 1) * size]
        bad = []
        for off, a in enumerate(lay.addr):
            if a is None:
                continue
            want, got = mem[a], rec[off]
            if off == lay.whichstar and want == 48:
                want = 255
            if (want ^ got) & lay.mask[off]:
                bad.append(f"{lay.name[off]}: BBC {want:02X} Amiga {got:02X}")
        for off, name, lo, hi, kind in lay.pointers:
            want = mem[lo] | mem[hi] << 8
            got, = struct.unpack_from(">I", rec, off)
            table, vec = ((lay.wave_vec, waves), (lay.path_vec, paths))[kind]
            if table.get(want) != vec.get(got):
                if kind == 0 and ref.where[n] in ("srlp", "gn6"):
                    continue                # pht has borrowed it
                bad.append(f"{name}: BBC {table.get(want)} Amiga {vec.get(got)}")
        s, c, e, trails = struct.unpack_from(">IIII", rec, lay.size)
        if trails:
            bad.append(f"something was left behind on the enhanced screen, {trails} times")
        if s != snd:
            bad.append(f"sounds: BBC {snd:08X} Amiga {s:08X}")
        if e != vol:
            bad.append(f"volume and pitch: BBC {vol:08X} Amiga {e:08X}")
        if c != scr:
            bad.append(f"screen as of pass {(n - 1) & ~7}: BBC {scr:08X} Amiga {c:08X}")
        if bad:
            return (f"pass {n} ({ref.where[n]}, wave {mem[ref.b.sym['curwave']]}, "
                    f"after {ref.where[max(0, n - context):n]}):\n    " + "\n    ".join(bad[:24]))
    return None


def coverage(seen):
    """Which of the original's instructions never ran in any scenario?"""
    game = bbc.beebasm_lite.build(bbc.ROOT)[1]
    sym, lines = game.sym, game.code
    labels = sorted((v, k) for k, v in sym.items() if isinstance(v, int) and 0xA00 <= v < 0x3000)
    missed = sorted(a for a in lines if a not in seen)
    print(f"{len(lines) - len(missed)} of {len(lines)} of the original's instructions ran")
    for a in missed:
        base = max(((v, k) for v, k in labels if v <= a), default=(a, "?"))
        print(f"  never: {base[1]}+{a - base[0]}  {lines[a]}")


def scenario(name, passes, wave, cheat, player, model, keep=None, score=None, switch=None):
    work = keep or tempfile.mkdtemp(prefix="gflock-")
    seen = set()
    os.makedirs(work, exist_ok=True)
    try:
        ref = Reference(passes, wave, cheat, player, score, switch).run()
        waves = sorted({m[ref.b.sym["curwave"]] for m, *_ in ref.records})
        for a in range(65536):
            if ref.b.cpu.seen[a]:
                seen.add(a)
        why = compare(ref, run_port(ref, work, model))
        loops = {w: ref.where.count(w) for w in SYNC if w in ref.where}
        return name, why, f"{passes} passes, waves {waves[0]}-{waves[-1]}, {len(ref.b.sounds)} sounds, {loops}", seen
    except Exception as e:
        return name, f"{type(e).__name__}: {e}", "", seen
    finally:
        if not keep:
            shutil.rmtree(work, ignore_errors=True)


FAST = ["--model", "A500", "--cpu-clock", "28", "--fast", "8M"]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("scenario", nargs="?", choices=("idle", "play"))
    ap.add_argument("--passes", type=int, default=3000)
    ap.add_argument("--wave", type=int, default=0)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--cheat", action="store_true", help="never run out of lives")
    ap.add_argument("--steady", action="store_true", help="play as well as it can")
    ap.add_argument("--joystick", action="store_true")
    ap.add_argument("--fiddle", action="store_true", help="play with the S, K and P keys")
    ap.add_argument("--quits", action="store_true", help="press ESC now and then")
    ap.add_argument("--score", help="seven digits to change the score to after 400 passes")
    ap.add_argument("--enhanced", action="store_const", dest="switch", const=0, help="play the enhanced version")
    ap.add_argument("--switch", type=int, metavar="N", help="change versions every N passes or so")
    ap.add_argument("--keep", help="leave the working files in this directory")
    ap.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 2) // 2))
    a = ap.parse_args()

    if a.scenario:
        player = idle if a.scenario == "idle" else Gamer(a.seed, a.joystick, a.fiddle, a.quits, a.steady)
        jobs = [(a.scenario, a.passes, a.wave, a.cheat, player, FAST, a.keep, a.score, a.switch)]
    else:
        jobs = [("idle, demo from wave 0", 6000, 0, False, idle, FAST),
                ("idle, demo from wave 45", 4000, 45, False, idle, FAST)]
        for w in list(range(15)) + [29]:
            jobs.append((f"wave {w}, endless lives", 8000, w, True, Gamer(w, steady=True), FAST))
        for w in (15, 31, 47, 63, 99, 255):     # seed 2 is quick to clear these
            jobs.append((f"wave {w}, endless lives", 6500, w, True, Gamer(2, steady=True), FAST))
        for w, score in ((3, "0019900"), (4, "9999900")):
            jobs.append((f"wave {w}, score nearly {int(score) + 100}", 5000, w, False,
                         Gamer(w, steady=True), FAST, None, score))
        for s in range(3):                      # beat the high score
            jobs.append((f"game {s} after the high scores, score nearly 30000", 8000, 7, False,
                         Gamer(300 + s, start=300), FAST, None, "0029900"))
        for s in range(8):
            jobs.append((f"game {s}", 8000, 3 * s, False,
                         Gamer(100 + s, joystick=s & 1, steady=s & 2), FAST))
        for s in range(6):
            jobs.append((f"game {s}, all the keys", 5000, 5 * s, False,
                         Gamer(200 + s, joystick=s & 1, fiddle=True, quits=True), FAST))
        jobs.append(("idle, enhanced", 6000, 0, False, idle, FAST, None, None, 0))
        for w in (0, 3, 7, 11, 14, 15):
            jobs.append((f"wave {w}, enhanced", 5000, w, True, Gamer(w, steady=True), FAST, None, None, 0))
        jobs.append(("game after the high scores, enhanced", 8000, 7, False,
                     Gamer(300, start=300), FAST, None, "0029900", 0))
        jobs.append(("idle, switching", 6000, 0, False, idle, FAST, None, None, 40))
        for w in (2, 3, 7, 9, 15, 31):
            jobs.append((f"wave {w}, switching", 5000, w, True, Gamer(2, steady=True), FAST, None, None, 40))
        for s in range(3):
            jobs.append((f"game {s}, all the keys, switching", 6000, 5 * s, False,
                         Gamer(400 + s, joystick=s & 1, fiddle=True, quits=True, start=300), FAST,
                         None, "0029900", 25))
    failed, seen = 0, set()
    with concurrent.futures.ProcessPoolExecutor(a.jobs) as pool:
        for f in [pool.submit(scenario, *j) for j in jobs]:
            name, why, info, ran = f.result()
            seen |= ran
            failed += why is not None
            print(f"{'FAIL' if why else 'ok  '} {name}: {info}", flush=True)
            if why:
                print("  " + why, flush=True)
    print(f"{len(jobs) - failed} of {len(jobs)} scenarios match")
    if not a.scenario:
        coverage(seen)
    return failed != 0


if __name__ == "__main__":
    sys.exit(main())
