#!/usr/bin/env python3
"""Draw the enhanced version's graphics into ../assets.

    mkart.py            write the files
    mkart.py DIR        and enlarged pictures of them to look at in DIR
"""
import math
import os
import random
import struct
import sys

import font
import png
import sprites

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..", "assets")

# The playfield's sixteen colours. The first is the Copper's background, and
# white has to be 15: aliens flash white by filling every plane.
PALETTE = [0x000, 0x125, 0x24B, 0x39F, 0x8EF, 0x162, 0x2B3, 0xAF4,
           0x711, 0xD22, 0xF82, 0xFE4, 0x718, 0xE4C, 0x99B, 0xFFF]
COLOUR = {c: i for i, c in enumerate(".nbscgelmroypkaw")}

# Materials, darkest to lightest
RAMPS = {"B": "nbbss", "C": "bsscw", "G": "ggeel", "L": "geell", "R": "mmrro",
         "K": "ppkkw", "Y": "moyyw", "A": "paaww"}

# The hardware sprites have the other half of the palette. Stars use the last
# three of each group of four from 24 up, so those are greys the ship shares.
SHIP_PALETTE = [0x000, 0xFFF, 0xFE4, 0xF92, 0xE31, 0x3EF, 0x07D, 0x025,
                0x811, 0x446, 0x88A, 0xCDF, 0xFFB, 0x335, 0x557, 0x9AC]
SHIP_COLOUR = {c: i for i, c in enumerate(".wyorcbnd321h")}
SHIP_COLOUR["R"] = SHIP_COLOUR["r"]


def parse(text):
    rows = text.strip("\n").split("\n")
    assert len({len(r) for r in rows}) == 1, text
    return [list(r) for r in rows]


def mirror(rows):
    return [r + r[::-1] for r in rows]


def shade(rows):
    """Turn materials into colours by lighting them from the top left."""
    h, w = len(rows), len(rows[0])

    def solid(x, y, m):
        """How much of the surroundings are the same stuff."""
        if not (0 <= x < w and 0 <= y < h):
            return 0
        c = rows[y][x]
        return 1 if c == m else 0 if c == "." else .6

    out = []
    for y in range(h):
        line = []
        for x in range(w):
            m = rows[y][x]
            if m not in RAMPS:
                line.append(COLOUR[m])
                continue
            # slope of a rounded surface: which way is the edge?
            gx = gy = 0
            for d, weight in ((1, 1), (2, .7), (3, .4)):
                gx += weight * (solid(x + d, y, m) - solid(x - d, y, m))
                gy += weight * (solid(x, y + d, m) - solid(x, y - d, m))
            light = .5 + .16 * gx + .24 * gy
            ramp = RAMPS[m]
            line.append(COLOUR[ramp[max(0, min(len(ramp) - 1, int(light * len(ramp))))]])
        out.append(line)
    return out


def picture(rows, palette, background=(16, 16, 28)):
    return [[png.rgb(palette[p]) if p else background for p in r] for r in rows]


def beside(pictures, gap=2, colour=(60, 60, 70)):
    h = max(len(p) for p in pictures)
    out = []
    for y in range(h):
        row = []
        for p in pictures:
            row += (p[y] if y < len(p) else [colour] * len(p[0])) + [colour] * gap
        out.append(row)
    return out + [[colour] * len(out[0])] * gap


def stack(rows_of_pictures):
    w = max(len(p[0]) for p in rows_of_pictures)
    return [r + [(60, 60, 70)] * (w - len(r)) for p in rows_of_pictures for r in p]


ALIENS = {n: [shade(mirror(parse(f))) for f in frames] for n, frames in sprites.ALIENS.items()}


def recolour(rows, swap):
    table = {COLOUR[a]: COLOUR[b] for a, b in zip(*swap)}
    return [[table.get(p, p) for p in r] for r in rows]


ALIENS[32] = [recolour(f, ("pkmro", "gebsc")) for f in ALIENS[30]]
ALIENS[34] = [recolour(f, ("pkmrobs", "moppkgl")) for f in ALIENS[30]]


def ship(text):
    return [[SHIP_COLOUR[c] for c in r] for r in parse(text)]


# ---------------------------------------------------------------------------
# Explosions

def noise(seed):
    """Smooth random bumps over the plane, about -1 to 1."""
    r = random.Random(seed)
    waves = [(r.uniform(.12, .55), r.uniform(0, 7), r.uniform(0, 7), r.uniform(0, 6.3)) for _ in range(14)]

    def f(x, y):
        return sum(math.sin(k * (x * math.cos(a) + y * math.sin(a)) + b) for k, a, b, _ in waves) / 5
    return f


FIRE = "wwyyoorrmp"


def explosion(size, frames, seed):
    """A fireball that swells, opens up from the middle and breaks apart."""
    n1, n2 = noise(seed), noise(seed + 1)
    r = random.Random(seed)
    sparks = [(r.uniform(0, 6.3), r.uniform(.6, 1.15), r.random()) for _ in range(14)]
    out = []
    c = size / 2 - .5
    for t in range(frames):
        u = (t + 1) / (frames + 1.6)
        radius = c * (1 - (1 - min(1, u * 1.5)) ** 2)
        hole = c * max(0, u - .38) * 1.75
        rows = []
        for y in range(size):
            row = []
            for x in range(size):
                dx, dy = x - c, y - c
                d = math.hypot(dx, dy)
                wob = 2.6 * n1(x + 40 * u, y) * (.35 + u) * size / 32
                edge, inner = radius - d + wob, d - hole + 1.8 * n2(x, y - 30 * u) * size / 32
                p = 0
                if edge > 0 and inner > 0:
                    heat = min(edge, inner * 1.2) / (size * .24)
                    heat = heat * (1.35 - u) + .14 * n2(3 * x, 3 * y)
                    if heat > .05 + .22 * max(0, u - .55):
                        i = int((1 - min(1, max(0, heat * 1.5))) * 6 + u * 4.4)
                        p = COLOUR[FIRE[max(0, min(len(FIRE) - 1, i))]]
                row.append(p)
            rows.append(row)
        for a, far, warm in sparks:
            d = far * c * min(1, .25 + u * 1.1)
            x, y = round(c + d * math.cos(a)), round(c + d * math.sin(a))
            if u < .55 + .45 * warm and u > .15 and 0 <= x < size and 0 <= y < size:
                p = COLOUR["wyor"[min(3, int(u * 4))]]
                rows[y][x] = p
                if u < .6 and x + 1 < size:
                    rows[y][x + 1] = p
        out.append(rows)
    return out


BLASTS = explosion(32, 12, 5)
SMALL_BLASTS = explosion(20, 12, 9)


# ---------------------------------------------------------------------------
# The name on the title screen, in chrome tubing

LOGO_W, LOGO_H = 304, 44
LOGO_PALETTE = [0x000, 0x013, 0x026, 0x04A, 0x17D, 0x4AF, 0x8DF, 0xDFF,
                0x210, 0x520, 0x940, 0xD71, 0xFA3, 0xFD7, 0xFFC, 0xFFF]
STROKES = {
    "G": [[(24, 5), (5, 5), (5, 31), (24, 31), (24, 19), (16, 19)]],
    "A": [[(5, 32), (5, 11), (11, 5), (24, 5), (24, 32)], [(5, 21), (24, 21)]],
    "L": [[(5, 4), (5, 31), (24, 31)]],
    "F": [[(25, 5), (5, 5), (5, 32)], [(5, 18), (21, 18)]],
    "O": [[(5, 5), (24, 5), (24, 31), (5, 31), (5, 5)]],
    "R": [[(5, 32), (5, 5), (24, 5), (24, 19), (5, 19)], [(15, 20), (25, 32)]],
    "C": [[(25, 5), (5, 5), (5, 31), (25, 31)]],
    "E": [[(25, 5), (5, 5), (5, 31), (25, 31)], [(5, 18), (21, 18)]],
}
# Light on a chrome tube, from its top to its underside
CHROME = [15, 7, 7, 6, 5, 5, 4, 3, 2, 1, 8, 9, 10, 11, 12, 13, 14]


def logo():
    segments = []
    for i, c in enumerate("GALAFORCE"):
        for line in STROKES[c]:
            for (ax, ay), (bx, by) in zip(line, line[1:]):
                x = 4 + i * 32.6
                segments.append(tuple(v for px, py in ((ax, ay), (bx, by))
                                      for v in (x + px + (31 - py) * .22, py + 2)))
    r = 4.6

    def sample(x, y):
        best = None
        for ax, ay, bx, by in segments:
            if x < min(ax, bx) - 8 or x > max(ax, bx) + 8:
                continue
            dx, dy = bx - ax, by - ay
            t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
            ox, oy = x - ax - t * dx, y - ay - t * dy
            d = math.hypot(ox, oy)
            if best is None or d < best[0]:
                best = d, ox, oy
        return best
    rows = []
    for y in range(LOGO_H):
        row = []
        for x in range(LOGO_W):
            b = sample(x + .5, y + .5)
            if b is None or b[0] > r + 1.3:
                row.append(0)
            elif b[0] > r:
                row.append(1)
            else:
                # the tube's surface leans further over towards its edges
                lean = (b[2] * .85 + b[1] * .3) / r
                k = (lean + 1) / 2 * (len(CHROME) - 1) + (.35 if (x ^ y) & 1 else -.35)
                row.append(CHROME[max(0, min(len(CHROME) - 1, int(k + .5)))])
        rows.append(row)
    return rows


LOGO = logo()

# ---------------------------------------------------------------------------
# Planets, in the palette's darkest colours so that nothing gets lost in front

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def planet(size, seed, ramp, bands, rings=False):
    """ramp: palette letters from night to day. The far side fades into space."""
    f, g = noise(seed), noise(seed + 7)
    ramp = [COLOUR[c] for c in ramp]
    rad = size * (.31 if rings else .49)
    rows = []
    for y in range(size):
        row = []
        for x in range(size):
            dx, dy = (x - size / 2 + .5) / rad, (y - size / 2 + .5) / rad
            d = dx * dx + dy * dy
            p = 0
            if d < 1:
                z = math.sqrt(1 - d)
                light = max(0, -.56 * dx - .5 * dy + .66 * z)
                u, v = x / size * 32, y / size * 32
                if bands:
                    tex = .5 + .5 * math.sin(v * bands + 1.3 * g(u * .5, v))
                else:
                    bulge = 1 + .6 * d              # crowd it together at the edges
                    tex = .5 + .75 * f(16 + 34 * dx * bulge, 16 + 34 * dy * bulge) \
                        + .3 * g(60 + 70 * dx * bulge, 60 + 70 * dy * bulge)
                s = min(.25 + light * (.55 + .75 * tex) * (len(ramp) - .8), len(ramp) - 1.05)
                p = ramp[int(s + BAYER[y & 3][x & 3] / 16)]
            if rings:                           # a tilted ring round it
                a, b = dx * .94 + dy * .34, (-dx * .34 + dy * .94) * 3.6
                e = math.hypot(a, b)
                if 1.22 < e < 1.56 and not 1.36 < e < 1.40 and not (d < 1 and b < 0):
                    p = ramp[2 + (BAYER[y & 3][x & 3] > (4 if a < 0 else 10))]
            row.append(p)
        rows.append(row)
    return rows


PLANETS = [
    planet(96, 3, ".nnb", 0),               # blue and cloudy
    planet(96, 11, ".nmp", 1.1),            # a maroon gas giant
    planet(128, 21, ".npb", 1.6, rings=True),
    planet(96, 33, ".nng", 0),              # green
]

FONT = font.load()

# ---------------------------------------------------------------------------
# The sky: a colour for each line, down the screen. The title's comes first.

SKIES = [
    [(0, 0, 0), (0, 0, 2), (1, 0, 4), (3, 0, 4), (5, 0, 3)],
    [(0, 0, 0), (0, 0, 1), (0, 0, 3), (0, 1, 5)],
    [(0, 0, 0), (1, 0, 1), (2, 0, 3), (4, 0, 5)],
    [(0, 0, 0), (0, 1, 1), (0, 2, 3), (0, 3, 4)],
    [(0, 0, 0), (1, 0, 0), (3, 0, 1), (5, 0, 1)],
    [(1, 0, 4), (0, 0, 1), (0, 0, 0), (3, 0, 3)],
    [(0, 0, 0), (0, 1, 0), (0, 2, 1), (1, 3, 1)],
    [(0, 0, 0), (1, 0, 0), (3, 1, 0), (5, 2, 0)],
    [(2, 0, 3), (0, 0, 1), (0, 0, 0), (0, 2, 4)],
]


def sky(stops):
    out = []
    for y in range(256):
        at = y / 255.01 * (len(stops) - 1)
        i, f = int(at), at % 1
        c = 0
        for a, b in zip(stops[i], stops[i + 1]):
            v = a + (b - a) * f
            c = c << 4 | int(v + (0, 8, 2, 10, 1, 9, 3, 11)[y & 7] / 12)
        out.append(c)
    return out


# ---------------------------------------------------------------------------
# Writing it all out

def planes(rows, width, keep=None):
    """Interleaved bitplanes, a line of each in turn; or a one bit mask of
    every pixel that is not clear, repeated for each plane."""
    out = b""
    for r in rows:
        r = list(r) + [0] * (width - len(r))
        for p in range(4):
            bits = 0
            for v in r:
                bits = bits << 1 | (v != 0 if keep else v >> p & 1)
            out += bits.to_bytes(width // 8, "big")
    return out


class Bobs:
    def __init__(self):
        self.data, self.table, self.names = b"", [], []

    def add(self, name, pictures, x=0, y=0):
        """x and y: where the picture's corner goes, from an alien's corner."""
        self.names.append((name, len(self.table)))
        for rows in pictures:
            used = [i for i, r in enumerate(rows) if any(r)] or [0]
            cols = [i for r in rows for i, v in enumerate(r) if v] or [0]
            x0, x1, y0, y1 = min(cols), max(cols) + 1, used[0], used[-1] + 1
            rows = [r[x0:x1] for r in rows[y0:y1]]
            words = (x1 - x0 + 15) // 16
            image = planes(rows, 16 * words)
            self.table.append((len(self.data), len(image), words, 16 * words - (x1 - x0),
                               y1 - y0, x + x0, y + y0))
            self.data += image + planes(rows, 16 * words, True)


def small(text, swap=""):
    """Playfield colours, with a few of the ship's translated."""
    table = dict(zip("123h", swap)) if swap else {}
    return [[COLOUR[table.get(c, c.lower())] for c in r] for r in parse(text)]


def sprite_lines(rows):
    """Two pairs of attached sprites side by side: for every line the data
    words of sprites 0 to 3."""
    out = b""
    for r in rows:
        r = list(r) + [0] * (32 - len(r))
        for x in (0, 16):
            for lo in (0, 2):
                for p in (lo, lo + 1):
                    out += struct.pack(">H", sum((v >> p & 1) << (15 - i) for i, v in enumerate(r[x:x + 16])))
    return out


def write():
    os.makedirs(ASSETS, exist_ok=True)

    def save(name, data):
        with open(os.path.join(ASSETS, name), "wb") as f:
            f.write(data)

    bobs = Bobs()
    bobs.add("ALIEN", [f for n in range(12, 36, 2) for f in ALIENS[n]])
    bobs.add("BLAST", BLASTS, -4, -8)
    bobs.add("SMALL", SMALL_BLASTS, 2, -2)
    bobs.add("BULLET", [small(t) for t in sprites.BULLETS], -4, -1)
    bobs.add("BOMB", [small(t) for t in sprites.BOMBS], -4, -1)
    save("bobs.bin", bobs.data)

    left = ship(sprites.SHIP_LEFT)
    ships = [ship(sprites.SHIP), left, [r[::-1] for r in left]]
    save("ship.bin", b"".join(sprite_lines(s) for s in ships)
         + b"".join(sprite_lines([[0] * 4 + r for r in ship(f)]) for f in sprites.FLAMES))

    icons = [small(t) for t in sprites.FLAGS] + [small(sprites.LIFE, "waaw") + [[0] * 16] * 4]
    save("icons.bin", b"".join(planes(i, 16) for i in icons))

    glyphs = b""
    for g in FONT:                          # eight lines of face, eight of shadow
        face = [[c == "#" for c in r] + [False] * 6 for r in g] + [[False] * 16]
        shadow = [[x and y and face[y - 1][x - 1] and not face[y][x] for x in range(16)] for y in range(8)]
        for part in (face, shadow):
            for r in part:
                glyphs += struct.pack(">H", sum(bool(v) << (15 - i) for i, v in enumerate(r)))
    save("font.bin", glyphs)
    save("logo.bin", planes(LOGO, LOGO_W))
    save("planets.bin", b"".join(planes(p, len(p)) for p in PLANETS))
    save("skies.bin", b"".join(struct.pack(">256H", *sky(s)) for s in SKIES))

    with open(os.path.join(ASSETS, "art.i"), "w") as f:
        f.write("; Written by tools/mkart.py\n\n")
        for name, i in bobs.names:
            f.write(f"BOB_{name}\tequ\t{i}\n")
        f.write(f"BLASTFRAMES\tequ\t{len(BLASTS)}\n")
        f.write(f"LOGO_WIDTH\tequ\t{LOGO_W // 8}\nLOGO_HEIGHT\tequ\t{LOGO_H}\n")
        f.write(f"SKIES\tequ\t{len(SKIES) - 1}\n\n")
        f.write("; Picture, bytes from it to its mask, words wide, clear pixels at the right,\n"
                "; lines, and where it goes relative to an alien\nBOBTABLE\tmacro\n")
        for off, size, words, blank, h, x, y in bobs.table:
            f.write(f"\tdc.l\t{off}\n\tdc.w\t{size},{words},{blank},{h},{x},{y}\n")
        f.write("\tendm\n\n; Planets: offset, bytes wide, lines\nPLANETTABLE\tmacro\n")
        at = 0
        for p in PLANETS:
            f.write(f"\tdc.w\t{at},{len(p) // 8},{len(p)}\n")
            at += len(p) * len(p) // 2
        f.write("\tendm\n\n")
        for name, pal in (("PLAYFIELD", PALETTE), ("SHIP", SHIP_PALETTE), ("LOGO", LOGO_PALETTE)):
            f.write(f"{name}COLOURS\tmacro\n")
            for i in range(0, 16, 8):
                f.write("\tdc.w\t" + ",".join(f"${c:03x}" for c in pal[i:i + 8]) + "\n")
            f.write("\tendm\n")
    print({n: os.path.getsize(os.path.join(ASSETS, n)) for n in sorted(os.listdir(ASSETS))})


def show(out):
    aliens = [beside([picture(f, PALETTE) for n in ns for f in ALIENS[n]])
              for ns in ((12, 14, 16, 18), (20, 22, 24, 26), (28, 30, 32, 34))]
    png.write(os.path.join(out, "aliens.png"), stack(aliens), 6)
    s = ship(sprites.SHIP)
    l = ship(sprites.SHIP_LEFT)
    small = [beside([picture(p, SHIP_PALETTE) for p in (s, l, [r[::-1] for r in l])]
                    + [picture(ship(f), SHIP_PALETTE) for f in sprites.FLAMES]),
             beside([picture([[COLOUR[c.lower()] for c in r] for r in parse(t)], PALETTE)
                     for t in sprites.BULLETS + sprites.BOMBS + sprites.FLAGS]
                    + [picture(ship(sprites.LIFE), SHIP_PALETTE)])]
    png.write(os.path.join(out, "small.png"), stack(small), 6)
    png.write(os.path.join(out, "blasts.png"),
              stack([beside([picture(f, PALETTE) for f in s]) for s in (BLASTS, SMALL_BLASTS)]), 3)
    png.write(os.path.join(out, "logo.png"), picture(LOGO, LOGO_PALETTE, (0, 0, 0)), 4)
    png.write(os.path.join(out, "planets.png"),
              beside([picture(p, PALETTE, (0, 0, 17)) for p in PLANETS]), 3)
    png.write(os.path.join(out, "font.png"), stack(
        [beside([[[(255, 255, 255) if c == "#" else (16, 16, 28) for c in r + ".."] for r in g + ["." * 10]]
                 for g in FONT[i:i + 14]], 1) for i in range(0, 41, 14)]), 5)


if __name__ == "__main__":
    if len(sys.argv) > 1:
        show(sys.argv[1])
    write()
