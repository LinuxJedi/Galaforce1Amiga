#!/usr/bin/env python3
"""Arrange the enhanced version's music and write ../assets.

    mkmusic.py

makes galaforce.mod, an ordinary ProTracker module with every tune in it one
after another, sfx.bin with the sound effects, and music.i to tell the
assembler where everything is.

The tunes are the original's own, read from ../src/tunedata.s, with new
drums, bass, chords and linking passages.
"""
import os
import re
import struct

import synth

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..", "assets")

PERIODS = [856, 808, 762, 720, 678, 640, 604, 570, 538, 508, 480, 453,
           428, 404, 381, 360, 339, 320, 302, 285, 269, 254, 240, 226,
           214, 202, 190, 180, 170, 160, 151, 143, 135, 127, 120, 113]

BASS, LEAD, LEADH, PLUCK, BELL, MINOR, MAJOR, KICK, SNARE, HAT, OPEN, CRASH, TOM = range(1, 14)

# Evens out the instruments: the volumes further down are what they ought to
# sound like, and some samples are a good deal louder than others
MIX = {BASS: .68, LEAD: 1.25, LEADH: 1.25, PLUCK: 1.2, BELL: 1.2, MINOR: 1.25, MAJOR: 1.25,
       KICK: .75, SNARE: 1.1, TOM: .8}

# The game counts semitones with 1 as the C below middle C. What a sample
# plays at C-1 depends on how many bytes one wave takes.
BASE = {BASS: 1, LEAD: 1, LEADH: 13, PLUCK: 1, BELL: 1, MINOR: 1, MAJOR: 1}


def load_tunes():
    tunes, name = {}, None
    for line in open(os.path.join(HERE, "..", "src", "tunedata.s")):
        if m := re.match(r"(\w+):", line):
            name = m[1]
            tunes[name] = []
        elif m := re.match(r"\s+dc\.b\s+(.+)", line):
            for item in m[1].split(","):
                if "+" in item:
                    note, speed = item.split("+T")
                    tunes[name].append((None if note == "REST" else int(note), int(speed) - 1))
    return tunes


TUNES = load_tunes()


class Track:
    """One voice: rows of [period index, sample, effect, parameter]."""

    def __init__(self, rows):
        self.rows = [[None, 0, 0, 0] for _ in range(rows)]

    def note(self, row, n, sample, volume=None, fx=0, param=0):
        if 0 <= row < len(self.rows):
            i = n - BASE[sample] if sample in BASE else n
            while i > 35:
                i -= 12
            while i < 0:
                i += 12
            if volume is not None:
                fx, param = 0xC, volume
            self.rows[row] = [i, sample, fx, param]
        return self

    def fx(self, row, fx, param):
        if 0 <= row < len(self.rows):
            self.rows[row][2:] = [fx, param]
        return self

    def tune(self, name, sample, lengths, start=0, shift=0, volume=None, gate=None, skip=()):
        """A channel of one of the original's tunes. lengths: rows for each of
        its four speeds. gate: rows after which a note is let go."""
        row = start
        for n, speed in TUNES[name]:
            if n is not None and n not in skip:
                self.note(row, n + shift, sample, volume)
                if gate and lengths[speed] > gate:
                    self.fx(row + gate, 0xC, 0)
            row += lengths[speed]
        return self


DRUM_KEYS = {"k": (KICK, 24, 64), "s": (SNARE, 24, 56), "h": (HAT, 24, 26), "H": (HAT, 24, 36),
             "o": (OPEN, 24, 28), "c": (CRASH, 19, 44), "t": (TOM, 26, 54), "T": (TOM, 21, 58),
             "g": (SNARE, 24, 22)}


def drums(track, pattern, step, start=0, level=1.0):
    for i, c in enumerate(pattern.replace(" ", "")):
        if c != ".":
            sample, n, vol = DRUM_KEYS[c]
            track.note(start + i * step, n, sample, int(vol * level))
    return track


def chords(track, spec, start, volume, hits=None, hold=0):
    """spec: (root, sample, rows). hits: rows within each to strike on."""
    row = start
    for root, sample, rows in spec:
        for h in hits or (0,):
            if h < rows:
                track.note(row + h, root, sample, volume)
                if hold:
                    track.fx(row + h + hold, 0xC, 0)
        row += rows
    return track


# ---------------------------------------------------------------------------
# The theme, for the title and the demo: 125 beats a minute, a row being a
# 32nd. The original's demo tune in four bar blocks of 128 rows.

T = (1, 2, 3, 4)
A_CHORDS = [(8, MINOR, 32), (16, MAJOR, 32), (11, MAJOR, 32), (15, MAJOR, 32)]
D_CHORDS = [(13, MINOR, 32), (11, MAJOR, 32), (9, MAJOR, 32), (4, MAJOR, 32)]
BEAT = "k.h.s.hh k.k.s.h. k.h.s.hh k.k.s.ho"
FILL = "k.h.s.hh k.k.s.h. k.h.s.hh k.s.sstT"
STAB = (6, 14, 22, 28)


def arps(track, spec, start, volume, step=2, sample=PLUCK, shape=(0, 1, 2, 3, 2, 1)):
    """Broken chords. spec: (notes, rows)."""
    row = start
    for notes, rows in spec:
        for i in range(rows // step):
            track.note(row + i * step, notes[shape[i % len(shape)] % len(notes)], sample, volume)
        row += rows
    return track


A_ARPS = [((20, 23, 27, 32), 32), ((20, 23, 28, 32), 32), ((18, 23, 27, 30), 32), ((19, 22, 27, 31), 32)]


def theme():
    blocks = []

    def block():
        b = [Track(128) for _ in range(4)]
        blocks.append(b)
        return b
    # 0: opening
    b, l, c, d = block()
    b.tune("DEMa2", BASS, T, volume=44)
    chords(c, A_CHORDS, 0, 30)
    arps(l, A_ARPS, 0, 18, 4, BELL)
    drums(d, "c...h... h...h... h...h... h...h.h. h...h... h...h... h...h.h. s.s.sstT", 2)
    # 1: the tune
    b, l, c, d = block()
    b.tune("DEMa2", BASS, T, volume=56)
    l.tune("DEMa3", LEAD, T, volume=50)
    chords(c, A_CHORDS, 0, 30, STAB, 3)
    drums(d, "c.h.s.hh k.k.s.h. k.h.s.hh k.k.s.ho" + BEAT, 2)
    # 2: the stuttering lead over it
    b, l, c, d = block()
    b.tune("DEMa2", BASS, T, volume=56)
    l.tune("DEMa1", LEAD, T, volume=42)
    c.tune("DEMa3", BELL, T, volume=44)
    drums(d, BEAT + FILL, 2)
    # 3: the middle, arpeggios running down and up
    b, l, c, d = block()
    b.tune("DEMd2", BASS, T, volume=56)
    l.tune("DEMd1", PLUCK, T, volume=40)
    c.tune("DEMd3", LEAD, T, volume=44)
    drums(d, "c.h.s.hh k.k.s.h. k.h.s.hh k.k.s.ho" + BEAT, 2)
    # 4: and again, with chords and the tune up high
    b, l, c, d = block()
    b.tune("DEMd2", BASS, T, volume=56)
    l.tune("DEMd3", LEADH, T, volume=46, shift=12)
    chords(c, D_CHORDS, 0, 32, STAB, 3)
    drums(d, BEAT + FILL, 2)
    # 5: quiet
    b, l, c, d = block()
    chords(c, A_CHORDS, 0, 28)
    l.tune("DEMa3", BELL, T, volume=46)
    b.note(0, 8, BASS, 44).note(32, 16, BASS, 44).note(64, 11, BASS, 44).note(96, 15, BASS, 44)
    drums(d, "c....... ........ h...h... h...h... h...h... h...h.h. g.g.g.g. s.ssssss", 2)
    # 6: everything
    b, l, c, d = block()
    b.tune("DEMa2", BASS, T, volume=58)
    l.tune("DEMa3", LEADH, T, volume=52, shift=12, skip=(16, 17, 18, 19))
    arps(c, A_ARPS, 0, 32)
    drums(d, "c.h.s.hh k.k.s.hk k.h.s.hh k.k.s.ho" + FILL, 2)
    return blocks, [0, 1, 2, 3, 4, 5, 6], 1      # order, then loop to entry 1


# ---------------------------------------------------------------------------
# In the game: the riff for finishing 16 zones, 150 beats a minute, a row
# being a 16th. The third voice is thin, as my shots keep interrupting it,
# and the drums share theirs with the explosions.

ZONE_LINE = (8, 8, 20, 8, 8)
GAMEBEAT = "k.h.s.h.k.k.s.h. k.h.s.h.k.k.s.hh"
GAMEFILL = "k.h.s.h.k.k.s.h. k.h.s.h.s.ststT."


def gamebass(track, roots, volume):
    """The riff's bass on any roots, sixteen rows each: two notes, a jump up
    an octave, two more."""
    row = 0
    for root in roots:
        for _ in range(2):
            for at, n in ((0, root), (2, root), (4, root + 12), (5, root), (7, root)):
                track.note(row + at, n, BASS, volume)
            row += 8
    return track


def melody(track, notes, sample, volume, start=0):
    row = start
    for n, rows in notes:
        if n:
            track.note(row, n, sample, volume)
        row += rows
    return track


def game():
    blocks = []

    def block():
        b = [Track(64) for _ in range(4)]
        blocks.append(b)
        return b
    r = (1, 2, 3, 4)
    G1 = [((8, 11, 15, 20), 16), ((6, 11, 15, 18), 16), ((8, 13, 16, 20), 16), ((8, 11, 16, 20), 16)]
    # 0: bass and drums
    b, l, c, d = block()
    b.tune("ZONE1", BASS, r, volume=50)
    drums(d, "c.h.s.h.k.k.s.h. k.h.s.h.k.k.s.hh" + GAMEBEAT, 1, level=.8)
    # 1: arpeggios
    b, l, c, d = block()
    b.tune("ZONE1", BASS, r, volume=50)
    l.tune("ZONE2", PLUCK, r, volume=34, shift=12)
    drums(d, GAMEBEAT + GAMEFILL, 1, level=.8)
    # 2: the riff
    b, l, c, d = block()
    b.tune("ZONE1", BASS, r, volume=52)
    l.tune("ZONE3", LEADH, r, volume=36)
    c.tune("ZONE2", PLUCK, r, volume=22, shift=12)
    drums(d, "c.h.s.h.k.k.s.h. k.h.s.h.k.k.s.hh" + GAMEBEAT, 1, level=.8)
    # 3: a second tune
    b, l, c, d = block()
    gamebass(b, (4, 6, 8, 8), 52)
    melody(l, [(35, 6), (32, 2), (28, 4), (32, 4), (34, 6), (30, 2), (37, 4), (34, 4),
               (32, 8), (35, 4), (32, 4), (30, 4), (27, 4), (23, 4), (27, 4)], LEADH, 34)
    arps(c, [((20, 23, 28), 16), ((18, 22, 25), 16), ((20, 23, 27), 32)], 0, 20, 2)
    drums(d, GAMEBEAT + GAMEFILL, 1, level=.8)
    # 4: building up again, on D
    b, l, c, d = block()
    gamebass(b, (13, 8, 15, 15), 52)
    melody(l, [(37, 4), (35, 4), (32, 4), (28, 4), (35, 4), (32, 4), (27, 4), (23, 4),
               (27, 4), (31, 4), (34, 4), (27, 4), (31, 2), (34, 2), (31, 2), (34, 2), (39, 8)], LEADH, 34)
    arps(c, [((20, 25, 28), 16), ((20, 23, 27), 16), ((19, 22, 27), 32)], 0, 20, 2)
    drums(d, GAMEBEAT + "k.h.s.h.k.k.s.h. s.s.s.s.ssssstT", 1, level=.8)
    # 5: thinned out
    b, l, c, d = block()
    melody(b, [(8, 16), (11, 16), (13, 16), (16, 16)], BASS, 46)
    arps(l, G1, 0, 32, 2, BELL)
    drums(d, "k...h...k...h... k...h...k...h.h. k...h...k...h... k.k.k.k.kkssssss", 1, level=.7)
    return blocks, [0, 1, 2, 3, 2, 4, 5, 1, 2, 3], 1


# ---------------------------------------------------------------------------
# Short ones. They end in F00, which stops the player.

def start():
    """Get ready: the original's three notes at a time become whole chords."""
    b, l, c, d = p = [Track(64) for _ in range(4)]
    u = (1, 2, 3, 4)
    row, roots = 0, {8: MINOR, 11: MAJOR, 13: MAJOR}
    for n, s in TUNES["STRT1"]:
        c.note(row, n, roots[n], 50)
        b.note(row, n, BASS, 60)
        if u[s] > 1:
            c.fx(row + u[s] - 1, 0xC, 14)
        drums(d, "k", 1, row)
        row += u[s]
    l.tune("STRT3", LEADH, u, shift=12, volume=44)
    for r in range(2, row, 4):
        if d.rows[r][0] is None:
            drums(d, "h", 1, r)
    drums(d, "c", 1, 0)
    for r in (24 - 2, 24 - 1, row - 4, row - 3, row - 2):
        drums(d, "s", 1, r)
    end = row + 2
    for t in (b, c):
        t.note(row - 1, 8, BASS if t is b else MINOR, 56)
    drums(d, "c", 1, row - 1)
    for i, v in enumerate((40, 30, 22, 15, 9, 4, 0)):
        c.fx(row + 1 + i, 0xC, v)
        b.fx(row + 1 + i, 0xC, v)
        l.fx(row + 1 + i, 0xC, v)
    d.fx(end + 6, 0xF, 0)
    return p


def lost():
    b, l, c, d = p = [Track(64) for _ in range(4)]
    u = (1, 2, 3, 4)
    b.tune("LOST3", BASS, u, volume=58)
    l.tune("LOST1", LEADH, u, volume=46)
    c.tune("LOST2", PLUCK, u, volume=42)
    drums(d, "c...T...k.k.T...k.k.t.T.", 1)
    for i, v in enumerate((40, 30, 20, 10, 0)):
        l.fx(26 + i, 0xC, v)
    d.fx(32, 0xF, 0)
    return p


def over():
    """Game over: the theme's last bar slowing to a stop."""
    b, l, c, d = p = [Track(64) for _ in range(4)]
    melody(l, [(32, 4), (30, 4), (27, 4), (25, 4), (23, 6), (22, 6), (20, 20)], LEAD, 50)
    melody(b, [(8, 8), (16, 8), (11, 6), (15, 6), (8, 20)], BASS, 56)
    chords(c, [(8, MINOR, 8), (16, MAJOR, 8), (11, MAJOR, 6), (15, MAJOR, 6), (8, MINOR, 20)], 0, 40)
    drums(d, "c.......T.......t.....T.t.T.c", 1)
    for i in range(12):
        for t in (l, b, c):
            t.fx(34 + i, 0xC, max(0, 42 - 4 * i))
    d.fx(48, 0xF, 0)
    return p


def zone16():
    """Sixteen zones done: the riff at full blast, once."""
    b, l, c, d = p = [Track(64) for _ in range(4)]
    r = (1, 2, 3, 4)
    b.tune("ZONE1", BASS, r, volume=60)
    l.tune("ZONE3", LEADH, r, volume=54)
    c.tune("ZONE2", PLUCK, r, volume=46, shift=12)
    drums(d, "c.h.s.h.k.k.s.h. k.h.s.h.k.k.s.hh c.h.s.h.k.k.s.h. k.h.s.s.stsstTT", 1)
    d.fx(63, 0xF, 0)
    return p


# ---------------------------------------------------------------------------

def build():
    patterns, order, songs = [], [], {}

    def add(name, tracks_list, seq, loop, speed):
        """tracks_list: blocks, each four tracks a multiple of 64 rows long."""
        for block in tracks_list:
            for t in block:
                sample = 0
                for row in t.rows:
                    sample = row[1] or sample
                    if row[2] == 0xC:
                        row[3] = min(64, round(row[3] * MIX.get(sample, 1)))
        first, index = {}, []
        for bi, block in enumerate(tracks_list):
            n = len(block[0].rows) // 64
            first[bi] = []
            for k in range(n):
                patterns.append([t.rows[64 * k:64 * k + 64] for t in block])
                first[bi].append(len(patterns) - 1)
        start_at = len(order)
        positions = []
        for s in seq:
            positions.append(len(order))
            order.extend(first[s])
        songs[name] = start_at, speed, positions
        if loop is not None:                # jump back at the end of the last pattern
            last = [list(map(list, t)) for t in patterns[order[-1]]]
            free = next(t for t in range(4) if last[t][63][2] == 0)
            last[free][63][2:] = [0xB, positions[loop]]
            patterns.append(last)
            order[-1] = len(patterns) - 1

    add("theme", *theme(), 3)
    add("game", *game(), 5)
    add("start", [start()], [0], None, 4)
    add("lost", [lost()], [0], None, 5)
    add("over", [over()], [0], None, 6)
    add("zone16", [zone16()], [0], None, 5)
    return patterns, order, songs


def write_mod(path, patterns, order, songs, instruments):
    used = sorted(set(order))
    renumber = {p: i for i, p in enumerate(used)}
    order = [renumber[p] for p in order]
    out = b"galaforce".ljust(20, b"\0")
    for i in range(31):
        if i < len(instruments):
            name, data, ls, ll, vol = instruments[i]
            out += name.encode().ljust(22, b"\0") + struct.pack(
                ">HBBHH", len(data) // 2, 0, vol, ls // 2, ll // 2 if ll else 1)
        else:
            out += bytes(22) + struct.pack(">HBBHH", 0, 0, 0, 0, 1)
    out += bytes([len(order), 127]) + bytes(order).ljust(128, b"\0") + b"M.K."
    assert len(out) == 1084
    for p in used:
        rows = [[list(patterns[p][ch][r]) for ch in range(4)] for r in range(64)]
        for row in rows:
            for n, sample, fx, param in row:
                per = PERIODS[n] if n is not None else 0
                out += struct.pack(">HBB", (sample & 0xF0) << 8 | per, (sample & 15) << 4 | fx, param)
    head = len(out)
    for _, data, *_ in instruments:
        out += struct.pack(f"{len(data)}b", *data)
    open(path, "wb").write(out)
    return order, len(used), head


def main():
    os.makedirs(ASSETS, exist_ok=True)
    patterns, order, songs = build()
    # each tune sets its own speed, so that a tracker plays them right too
    for name, (at, speed, _) in songs.items():
        rows = patterns[order[at]]
        rows[3][0][2:] = [0xF, speed]       # the first drum has its usual volume
    instruments = synth.instruments()
    order, npat, head = write_mod(os.path.join(ASSETS, "galaforce.mod"), patterns, order, songs, instruments)
    effects = synth.effects()
    with open(os.path.join(ASSETS, "sfx.bin"), "wb") as f:
        for _, data, *_ in effects:
            f.write(struct.pack(f"{len(data)}b", *data))
    with open(os.path.join(ASSETS, "music.i"), "w") as f:
        f.write("; Written by tools/mkmusic.py\n\n")
        f.write(f"MOD_PATTERNS\tequ\t{npat}\nMOD_SAMPLES\tequ\t{head}\t\t; offset of the sample data\n\n")
        f.write("; Where each tune starts in the module's order list\n")
        for name, (at, speed, positions) in songs.items():
            f.write(f"SONG_{name.upper()}\tequ\t{at}\n")
        f.write("\n; Sound effects: offset in sfx.bin, words, period, volume\nSFXTABLE\tmacro\n")
        at = 0
        for name, data, per, vol in effects:
            f.write(f"\tdc.l\t{at}\n\tdc.w\t{len(data) // 2},{per},{vol}\t; {name}\n")
            at += len(data)
        f.write("\tendm\n")
        for i, (name, *_) in enumerate(effects):
            f.write(f"SFX_{name.upper().replace(' ', '_')}\tequ\t{i}\n")
    print(f"{npat} patterns, {len(order)} positions, {sum(len(i[1]) for i in instruments)} bytes of "
          f"instruments, {at} of effects")
    print({k: v[:2] for k, v in songs.items()})


if __name__ == "__main__":
    main()
