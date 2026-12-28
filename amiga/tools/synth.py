"""The instruments and sound effects, made from scratch. Everything returns
signed 8 bit samples."""
import math
import random

C3_RATE = 3546895 / 214             # sample rate of note C-3


def pack(x, peak=.98, taper=0):
    top = max(1e-9, max(abs(v) for v in x))
    n = len(x)
    out = []
    for i, v in enumerate(x):
        if taper and i > n - taper:
            v *= (n - i) / taper
        out.append(max(-127, min(127, round(v / top * 127 * peak))))
    return out + [0] * (len(out) & 1)


def saw(phase):
    return 2 * (phase % 1) - 1


def lowpass(x, cutoff, rate, resonance=.2):
    """Two pole state variable filter; cutoff may be a function of time."""
    low = band = 0
    out = []
    for i, v in enumerate(x):
        fc = cutoff(i / rate) if callable(cutoff) else cutoff
        f = 2 * math.sin(math.pi * min(.24, fc / rate / 2))
        for _ in range(2):
            low += f * band
            band += f * (v - low - (1 - resonance) * 1.4 * band)
        out.append(low)
    return out


def white(n, seed):
    r = random.Random(seed)
    return [r.uniform(-1, 1) for _ in range(n)]


def harmonic(n, cycle, partials):
    """partials(k, t) is the strength of harmonic k at sample t. They all fit
    the cycle, so any whole number of cycles loops without a click."""
    out = [0.0] * n
    for k in range(1, cycle // 2):
        w = 2 * math.pi * k / cycle
        for t in range(n):
            a = partials(k, t)
            if a > 1e-4:
                out[t] += a * math.sin(w * t)
    return out


# Each instrument: (name, samples, loop start, loop length, volume)

def bass():
    """A plucked saw, an octave below the note."""
    n, cyc = 2560, 64

    def p(k, t):
        cut = 3.2 + 15 * math.exp(-t / 520)
        return (1 / k if k > 1 else 1.25) / (1 + (k / cut) ** 4)
    return "bass", pack(harmonic(n, cyc, p)), n - 256, 256, 58


def chorus(name, cycle, cycles, volume):
    """Three saws a hair apart. They come round together once a loop."""
    n = cycle * cycles
    out = [0.0] * n
    for step, gain, ph in ((0, 1, 0), (1, .8, .3), (-1, .8, .62)):
        for k in range(1, cycle // 2):
            f = (k * cycles + step * k) / n
            if f >= .47:
                break
            a = gain / k / (1 + (k / (cycle * .3)) ** 3)
            for t in range(n):
                out[t] += a * math.sin(2 * math.pi * (f * t + ph * k))
    return name, pack(out), 0, n, volume


def pluck():
    n, cyc = 2944, 32

    def p(k, t):
        cut = 1.5 + 11 * math.exp(-t / 420)
        pulse = abs(math.sin(math.pi * k * .28)) / k
        return pulse / (1 + (k / cut) ** 4) * math.exp(-t / 1150)
    return "pluck", pack(harmonic(n, cyc, p), taper=200), 0, 0, 52


def bell():
    n = 4608
    out = []
    for t in range(n):
        e = math.exp(-t / 1500)
        w = 2 * math.pi * t / 32
        out.append(e * math.sin(w + 2.2 * math.exp(-t / 500) * math.sin(w * 3))
                   + .35 * math.exp(-t / 700) * math.sin(w * 4))
    return "bell", pack(out, taper=300), 0, 0, 50


def chord(name, ratios, volume):
    """A whole triad in one voice: saws whose pitches are exact fractions."""
    loop = 64 * 20
    n = 1024 + loop
    out = [0.0] * n
    for i, r in enumerate(ratios):
        for step, ph in ((0, .1 * i), (1, .37 + .2 * i)):
            for k in range(1, 20):
                f = (20 * r * k + step) / loop
                if f > .45:
                    break
                for t in range(n):
                    cut = 4 + 9 * math.exp(-t / 500)
                    out[t] += math.sin(2 * math.pi * (f * t + ph * k)) / k / (1 + (k * r / cut) ** 3) \
                        * min(1, t / 24)
    return name, pack(out), 1024, loop, volume


def kick():
    n, ph, out = 2700, 0, []
    for t in range(n):
        s = t / C3_RATE
        ph += (46 + 190 * math.exp(-s * 42)) / C3_RATE
        out.append(math.sin(2 * math.pi * ph) * math.exp(-s * 15) * min(1, (n - t) / 500)
                   + .5 * math.exp(-s * 900) * math.sin(t * 1.9))
    out = [math.tanh(1.9 * v) for v in out]
    return "kick", pack(out), 0, 0, 64


def snare():
    n = 3400
    hiss = white(n, 4)
    low = lowpass(hiss, 1500, C3_RATE)
    out = []
    for t in range(n):
        s = t / C3_RATE
        out.append((hiss[t] - low[t]) * .8 * math.exp(-s * 21)
                   + .9 * math.sin(2 * math.pi * (185 * s + 2.2 * (1 - math.exp(-s * 70)))) * math.exp(-s * 32))
    return "snare", pack(out, taper=300), 0, 0, 58


def hat(name, n, decay, volume, seed):
    hiss = white(n + 1, seed)
    out = []
    for t in range(n):
        s = t / C3_RATE
        ring = sum(math.copysign(1, math.sin(2 * math.pi * f * s)) for f in (3170, 4710, 5930, 7210)) / 4
        out.append(((hiss[t + 1] - hiss[t]) * .6 + ring * .5) * math.exp(-s * decay))
    return name, pack(out, taper=100), 0, 0, volume


def crash():
    n = 7200
    hiss = white(n + 1, 77)
    out = [(hiss[t + 1] - .75 * hiss[t]) * math.exp(-t / 2100) for t in range(n)]
    return "crash", pack(out, taper=600), 0, 0, 44


def tom():
    n, ph, out = 2600, 0, []
    for t in range(n):
        s = t / C3_RATE
        ph += (105 + 130 * math.exp(-s * 22)) / C3_RATE
        out.append(math.tanh(1.5 * math.sin(2 * math.pi * ph)) * math.exp(-s * 13))
    return "tom", pack(out, taper=300), 0, 0, 60


def instruments():
    return [bass(), chorus("lead", 32, 64, 50), chorus("lead high", 16, 64, 50), pluck(), bell(),
            chord("minor", (1, 6 / 5, 3 / 2), 40), chord("major", (1, 5 / 4, 3 / 2), 40),
            kick(), snare(), hat("hat", 900, 95, 34, 5), hat("open hat", 3000, 26, 32, 6),
            crash(), tom()]


# ---------------------------------------------------------------------------
# Effects: (name, samples, period, volume)

def period(rate):
    return max(124, round(3546895 / rate))


def fire():
    rate, ph, out = 15000, 0, []
    n = int(.15 * rate)
    for t in range(n):
        s = t / rate
        ph += (260 + 2900 * math.exp(-s * 24)) / rate
        out.append((math.copysign(.55, math.sin(2 * math.pi * ph)) + .6 * math.sin(2 * math.pi * ph * 2.01))
                   * math.exp(-s * 17))
    return "fire", pack(lowpass(out, 5200, rate), taper=200), period(rate), 40


def blast(name, seconds, rate, cut0, cut1, thump, seed, volume):
    n = int(seconds * rate)
    fall = 5.2 / seconds
    x = lowpass(white(n, seed), lambda s: cut1 + (cut0 - cut1) * math.exp(-s * fall * 1.3), rate, .35)
    crackle = white(n, seed + 1)
    ph, out, grit = 0, [], 0
    for t in range(n):
        s = t / rate
        ph += (38 + thump * math.exp(-s * 16)) / rate
        if t % 7 == 0:
            grit = crackle[t] if abs(crackle[t]) > .82 else grit * .6
        out.append(math.tanh(2.6 * (x[t] * 1.3 * math.exp(-s * fall) + .25 * grit * math.exp(-s * fall * 1.4)
                                    + .8 * math.sin(2 * math.pi * ph) * math.exp(-s * fall * 1.5))))
    return name, pack(out, taper=n // 5), period(rate), volume


def hit():
    rate = 15000
    n = int(.085 * rate)
    return "hit", pack([sum(math.sin(2 * math.pi * f * t / rate) for f in (1130, 1870, 2790, 4010))
                        * math.exp(-t / rate * 48) for t in range(n)], taper=100), period(rate), 34


def bomb():
    rate, ph, out = 11000, 0, []
    n = int(.26 * rate)
    for t in range(n):
        s = t / rate
        ph += (980 - 2600 * s + 25 * math.sin(s * 190)) / rate
        out.append(math.sin(2 * math.pi * ph + 1.1 * math.sin(4 * math.pi * ph)) * math.sin(math.pi * t / n) ** .6)
    return "bomb", pack(out, taper=200), period(rate), 14


def jingle(name, notes, step, rate, volume, tail=.35):
    n = int((len(notes) * step + tail) * rate)
    out = [0.0] * n
    for i, note in enumerate(notes):
        f = 261.63 * 2 ** (note / 12)
        for t in range(int(i * step * rate), n):
            s = t / rate - i * step
            e = math.exp(-s * 9) * min(1, s * 400)
            if e < .01 and s > .1:
                break
            w = 2 * math.pi * f * s
            out[t] += e * (math.sin(w + 1.4 * math.exp(-s * 14) * math.sin(2 * w)) + .3 * math.sin(2 * w))
    return name, pack(out, taper=int(.1 * rate)), period(rate), volume


def alarm():
    rate, ph, out = 8000, 0, []
    n = int(.8 * rate)
    for t in range(n):
        s = t / rate
        f = 620 if int(s * 8) & 1 else 465
        ph += f / rate
        out.append(lowish(ph) * min(1, (n - t) / 1500))
    return "last life", pack(out), period(rate), 26


def lowish(ph):
    return sum(math.sin(2 * math.pi * k * ph) / k for k in (1, 3, 5))


def warp():
    """Zone cleared: a rush upwards."""
    rate, ph, out = 8000, 0, []
    n = int(1.5 * rate)
    x = lowpass(white(n, 8), lambda s: 300 * 2 ** (s * 2.4), rate, .8)
    for t in range(n):
        s = t / rate
        ph += 98 * 2 ** (s * 1.65) / rate
        swell = (s / 1.5) ** .8 * min(1, (n - t) / 1600)
        out.append((.9 * x[t] + .35 * (saw(ph) + saw(ph * 1.503) + saw(ph * 2.008))
                    * (.6 + .4 * math.sin(s * 60))) * swell)
    return "warp", pack(out), period(rate), 40


def effects():
    return [fire(),
            blast("blast", .52, 9000, 3600, 260, 150, 21, 58),
            blast("ship blast", 1.7, 7600, 3000, 130, 190, 31, 64),
            hit(), bomb(),
            jingle("extra life", (7, 11, 14, 19, 14, 19, 23, 26), .075, 10000, 52),
            alarm(),
            jingle("beep", (12,), .02, 11000, 44, .09),
            warp()]
