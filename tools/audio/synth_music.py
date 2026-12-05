"""Offline procedural score for Shardfall: electronic dark fantasy, one adaptive set of stems per act.

    python3 tools/audio/synth_music.py <out dir> [acts...] [--wav] [--q bed=Q,pulse=Q,drive=Q,boss=Q]

Per act, four synchronised stems of exactly 64.000 s (2,822,400 frames at 44.1 kHz), each with an A and a B section:
    <act>_bed.ogg    somber pad and drone (stereo): what the title and the Camp play alone
    <act>_pulse.ogg  high arpeggio / pluck pulse (stereo), kept under 3 kHz
    <act>_drive.ogg  electronic drums and bass (mono), the bass ducked by the kick
    <act>_boss.ogg   the boss layer (stereo): galloping distorted stabs, toms, rolls, risers; denser, not louder
plus stinger_win.ogg and stinger_lose.ogg (one-shots, about 4 s).

Each act has its own key, mode and tempo; the tempos are picked so that a whole number of bars lasts exactly 64 s:
    I   Mossglen Hollow    D aeolian           90 BPM  24 bars (A 12 + B 12)
    II  Cinder Wastes      E phrygian         105 BPM  28 bars (A 16 + B 12)
    III Gravebound Crypt   C harmonic minor   120 BPM  32 bars (A 16 + B 16)
    IV  Neon Rift          A dorian           135 BPM  36 bars (A 16 + B 20)
    V   Drowned Cathedral  B aeolian/phrygian 150 BPM  40 bars (A 24 + B 16)

Seamless by construction: every note is mixed in modulo the loop length (a tail past the end re-enters at the
start), and every filter, echo and reverb is circular. verify.py measures the seam on the decoded Vorbis files.
All stems carry a gentle dip at 2.5-5 kHz (the cue slot) where the boss telegraph and the hurt sting live.
"""
import json, os, subprocess, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dsp as D
import ameasure as M

SR = D.SR
L = 64 * SR
CH = {"m": [0, 3, 7], "M": [0, 4, 7], "m7": [0, 3, 7, 10], "M7": [0, 4, 7, 11], "sus2": [0, 2, 7], "sus4": [0, 5, 7],
      "dim": [0, 3, 6], "madd9": [0, 3, 7, 14], "add9": [0, 4, 7, 14], "m9": [0, 3, 7, 10, 14], "7": [0, 4, 7, 10]}


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


# chord: (semitones from the key root, quality, bars). drum rows are 16 steps per bar ('x' hit, 'o' accent/open, '.')
ACTS = [
    {"name": "Mossglen Hollow", "bpm": 90, "key": 50,
     "A": [(0, "madd9", 2), (-4, "M7", 2), (-7, "m7", 2), (-5, "sus4", 1), (-5, "M", 1), (0, "m", 2), (-2, "add9", 2)],
     "B": [(-4, "M", 2), (3, "M", 2), (-2, "M", 2), (0, "m9", 2), (-7, "m", 2), (-5, "7", 2)],
     "pad": "saw", "pad_lp": 900, "arp": "glass", "arp_oct": 74, "bass": "sub",
     "arpA": [0, -1, 2, 1, 3, -1, 2, 1, 0, -1, 2, 1, 4, 3, 2, -1], "arpB": [0, 2, 4, 2, 5, 4, 2, 1, 0, 2, 4, 2, 6, 5, 4, 2],
     "kA": "x......x..x.....", "sA": "........x.......", "hA": "x.x.xxx.x.x.xxx.", "oA": "................",
     "kB": "x......x..x...x.", "sB": "....x.......x...", "hB": "xxxxxxxxxxxxxxxx", "oB": "..o.......o.....",
     "bassA": "r.r.r.rrr.r.r.rr", "bassB": "r.rrr.rro.rrr.rf",
     "galA": "x.xxx.xxx.xxx.xx", "galB": "xxx.xxx.xxx.x.x."},
    {"name": "Cinder Wastes", "bpm": 105, "key": 52,
     "A": [(0, "m", 2), (1, "M", 2), (0, "m", 2), (-2, "m", 2), (0, "m", 2), (1, "M", 2), (3, "M", 2), (1, "M7", 2)],
     "B": [(5, "m", 2), (3, "M", 2), (1, "M", 2), (0, "m", 2), (1, "M", 2), (0, "sus4", 1), (0, "m", 1)],
     "pad": "grit", "pad_lp": 750, "arp": "square", "arp_oct": 76, "bass": "saw",
     "arpA": [0, 0, 2, 0, 1, 0, 3, 0, 0, 0, 2, 0, 4, 2, 1, 0], "arpB": [0, 3, 1, 4, 2, 5, 3, 1, 0, 3, 1, 4, 6, 4, 2, 1],
     "kA": "x..x..x...x..x..", "sA": "....x.......x...", "hA": "x.x.x.x.x.x.x.x.", "oA": "..............o.",
     "kB": "x..x..x.x.x..x..", "sB": "....x.......x..x", "hB": "x.xxx.xxx.xxx.xx", "oB": "......o.......o.",
     "bassA": ".r.r.r.r.r.r.r.r", "bassB": "rr.rrr.rro.rrr.r",
     "galA": "x.xxx.xxx.xxx.xx", "galB": "xx.xxx.xxx.xx.x."},
    {"name": "Gravebound Crypt", "bpm": 120, "key": 48,
     "A": [(0, "m", 2), (-4, "M", 2), (5, "m", 2), (7, "M", 2), (0, "m", 2), (-4, "M7", 2), (1, "M", 2), (7, "7", 2)],
     "B": [(5, "m", 2), (0, "m", 2), (-4, "M", 2), (7, "M", 2), (5, "m7", 2), (1, "M", 2), (-1, "dim", 2), (7, "7", 2)],
     "pad": "choir", "pad_lp": 1300, "arp": "bell", "arp_oct": 79, "bass": "roll",
     "arpA": [0, 2, 1, 3, 0, 2, 1, 3, 0, 2, 1, 3, 4, 3, 2, 1], "arpB": [4, 2, 0, 2, 5, 3, 1, 3, 4, 2, 0, 2, 6, 5, 4, 3],
     "kA": "x...x...x...x...", "sA": "....x.......x...", "hA": "x.x.x.x.x.x.x.x.", "oA": "..o...o...o...o.",
     "kB": "x...x...x...x..x", "sB": "....x.......x.x.", "hB": "xxxxxxxxxxxxxxxx", "oB": "..o...o...o...o.",
     "bassA": ".rrr.rrr.rrr.rrr", "bassB": ".rrr.rrr.ooo.rrf",
     "galA": "x.xxx.xxx.xxx.xx", "galB": "x.x.xxx.x.x.xxxx"},
    {"name": "Neon Rift", "bpm": 135, "key": 45,
     "A": [(0, "m", 2), (5, "M", 2), (0, "m7", 2), (5, "M", 2), (3, "M", 2), (-2, "M", 2), (7, "m", 2), (5, "sus2", 2)],
     "B": [(0, "m", 2), (3, "M", 2), (-2, "M", 2), (5, "M", 2), (7, "m", 2), (3, "M7", 2), (5, "M", 2), (7, "m", 2), (0, "m9", 2), (5, "M", 2)],
     "pad": "supersaw", "pad_lp": 1600, "arp": "supersaw", "arp_oct": 81, "bass": "offbeat",
     "arpA": [0, 1, 2, 0, 1, 2, 0, 1, 3, 1, 2, 3, 1, 2, 3, 4], "arpB": [0, 4, 2, 4, 1, 4, 2, 4, 0, 5, 2, 5, 3, 5, 6, 5],
     "kA": "x...x...x...x...", "sA": "....x.......x...", "hA": "xxxxxxxxxxxxxxxx", "oA": "..o...o...o...o.",
     "kB": "x...x...x...x...", "sB": "....x.......x...", "hB": "xxxxxxxxxxxxxxxx", "oB": "..o...o...o...oo",
     "bassA": "..r...r...r...r.", "bassB": ".rr..rr..rr..rro",
     "galA": "x.xxx.xxx.xxx.xx", "galB": "xxxxx.xxxxx.xx.x"},
    {"name": "Drowned Cathedral", "bpm": 150, "key": 47,
     "A": [(0, "m", 4), (-4, "M", 4), (5, "m", 4), (7, "M", 4), (0, "madd9", 4), (1, "M", 4)],
     "B": [(5, "m", 4), (1, "M7", 4), (0, "m", 4), (7, "7", 4)],
     "pad": "organ", "pad_lp": 1400, "arp": "harp", "arp_oct": 78, "bass": "dnb",
     "arpA": [0, -1, 1, -1, 2, -1, 3, -1, 2, -1, 1, -1, 0, -1, 1, -1], "arpB": [0, 2, 1, 3, 2, 4, 3, 5, 4, 2, 3, 1, 2, 0, 1, -1],
     "kA": "x.........x.....", "sA": "....x.......x...", "hA": "x.x.x.x.x.x.x.x.", "oA": "................",
     "kB": "x.........x..x..", "sB": "....x.......x..x", "hB": "xxx.xxx.xxx.xxx.", "oB": "......o.........",
     "bassA": "r.........r.....", "bassB": "r.....r...r...r.",
     "galA": "x.xxx.xxx.xxx.xx", "galB": "xxx.xx.xxxx.xx.x"},
]


# ----------------------------------------------------------------- the timeline
class Grid:
    def __init__(s, act):
        s.bpm = act["bpm"]
        s.beat = SR * 60.0 / s.bpm
        s.bar = s.beat * 4
        s.step = s.beat / 4
        s.chords = []                       # (start bar, bars, root midi, quality, section)
        b = 0
        for sec in ("A", "B"):
            for ofs, q, nb in act[sec]:
                s.chords.append((b, nb, act["key"] + ofs, q, sec))
                b += nb
        s.bars = b
        s.nA = sum(c[2] for c in act["A"])
        assert abs(s.bars * s.bar - L) < 1, (act["name"], s.bars * s.bar, L)

    def at(s, bar):
        for c in s.chords:
            if c[0] <= bar < c[0] + c[1]:
                return c
        return s.chords[-1]

    def pos(s, bar, step=0):
        return int(round(bar * s.bar + step * s.step)) % L


def voicing(root, q, center, k=4):
    pcs = [(root + i) for i in CH[q]]
    notes = []
    for p in pcs:
        cands = [p + 12 * o for o in range(-4, 5)]
        notes.append(min(cands, key=lambda m: abs(m - center)))
    notes = sorted(set(notes))
    while len(notes) < k:
        notes.append(notes[len(notes) % len(pcs)] + 12)
    return sorted(notes)[:max(k, len(notes))]


def arp_tones(root, q, low):
    base = sorted(set([(root + i) for i in CH[q]]))
    out = []
    o = 0
    while len(out) < 8:
        for p in base:
            m = p + 12 * o
            while m < low:
                m += 12
            if not out or m > out[-1]:
                out.append(m)
        o += 1
    return out[:8]


_cache = {}


def cached(key, fn):
    if key not in _cache:
        _cache[key] = fn()
    return _cache[key]


# ----------------------------------------------------------------- instruments
def add_pluck(f, n, decay=0.35, bright=1.0, odd=False, detune=0.0, kmax=24, seed=0):
    t = np.arange(n) / SR
    y = np.zeros(n)
    rng = np.random.default_rng(seed + int(f))
    for d in ([0.0] if detune == 0 else [-detune, 0.0, detune]):
        ff = f * 2 ** (d / 1200)
        for k in range(1, kmax + 1):
            if odd and k % 2 == 0:
                continue
            if k * ff > 9000:
                break
            dk = decay / (1 + 0.55 * (k - 1) / max(bright, 0.05))
            y += np.sin(2 * np.pi * k * ff * t + rng.uniform(0, 6.28)) * np.exp(-6.9 * t / dk) / k
    a = np.minimum(1.0, t / 0.002)
    return y * a


def pluck(kind, m, n):
    f = mtof(m)
    if kind == "glass":
        return cached(("glass", m, n), lambda: D.fm(f, 3.5, 1.4 * np.exp(-np.arange(n) / (0.12 * SR)) + 0.15, n) * D.env(n, 0.002, 0.55) * 0.8)
    if kind == "square":
        return cached(("sq", m, n), lambda: add_pluck(f, n, 0.3, 0.8, odd=True) * 1.2)
    if kind == "bell":
        return cached(("bell", m, n), lambda: D.partials([f, f * 2.0, f * 2.76, f * 5.4], [0.6, 0.25, 0.3, 0.1], [0.7, 0.5, 0.35, 0.15], n) * np.minimum(1, np.arange(n) / 60.0))
    if kind == "supersaw":
        return cached(("ss", m, n), lambda: add_pluck(f, n, 0.28, 1.2, detune=11.0) * 0.6)
    if kind == "harp":
        return cached(("harp", m, n), lambda: add_pluck(f, n, 0.9, 0.5) + D.partials([f * 2.0], [0.15], [0.4], n))
    raise ValueError(kind)


def pad_voice(kind, m, n, seed):
    f = mtof(m)
    rng = np.random.default_rng(seed)
    if kind in ("saw", "grit", "supersaw", "choir"):
        det = {"saw": [-7, 0, 7], "grit": [-9, 0, 9], "supersaw": [-17, -8, 0, 8, 17], "choir": [-5, 0, 5]}[kind]
        y = np.zeros((n, 2))
        for i, c in enumerate(det):
            ff = f * 2 ** (c / 1200) * (1 + 0.0015 * D.sine(0.2 + 0.07 * i, n, rng.uniform(0, 1)))
            v = D.saw(ff, n, rng.uniform(0, 1))
            p = (i / max(1, len(det) - 1)) * 1.4 - 0.7
            y += D.pan(v, p) / len(det)
        if kind == "grit":
            y = D.soft(y * 1.5, 1.5)
        return y
    if kind == "organ":
        t = np.arange(n) / SR
        y = sum(a * np.sin(2 * np.pi * f * h * t + rng.uniform(0, 6)) for h, a in [(0.5, 0.5), (1, 1.0), (2, 0.6), (3, 0.35), (4, 0.3), (6, 0.15), (8, 0.12)])
        y = y * (1 + 0.04 * np.sin(2 * np.pi * 5.8 * t))                       # a slow organ tremolo
        return D.pan(y / 2.5, rng.uniform(-0.4, 0.4))
    raise ValueError(kind)


def kick(kind):
    def k():
        n = D.n_of(0.45)
        f0, f1, d = {"soft": (120, 45, 0.3), "heavy": (190, 42, 0.42), "tight": (170, 50, 0.28), "boom": (150, 38, 0.5)}[kind]
        body = D.sine(D.expo(f0, f1, n), n) * D.env(n, 0.001, d)
        click = D.filt(D.noise(n, 41), "bp", 1500, 6000) * D.env(n, 0.0002, 0.004)
        return D.soft(body * 1.3 + click * 0.25, 1.4)
    return cached(("kick", kind), k)


def snare(kind):
    def s():
        n = D.n_of(0.3)
        tone = (D.sine(D.expo(230, 180, n), n) + 0.5 * D.sine(330, n)) * D.env(n, 0.001, 0.09)
        if kind == "clap":
            nz = np.zeros(n)
            b = D.filt(D.noise(n, 42), "bp", 900, 2400)
            for k, g in enumerate([0.8, 0.9, 1.0]):
                a = D.n_of(0.011 * k)
                nz[a:] += b[:n - a] * D.env(n - a, 0.0005, 0.012) * g
            nz += b * D.env(n, 0.001, 0.16, hold=0.03) * 0.6
            return nz + tone * 0.2
        nz = D.filt(D.noise(n, 43), "bp", 1000, 7000) * D.env(n, 0.001, 0.17 if kind == "snare" else 0.1)
        return nz * (0.9 if kind == "snare" else 0.5) + tone * (0.8 if kind == "snare" else 0.3)
    return cached(("snare", kind), s)


def hat(open_=False):
    def h():
        n = D.n_of(0.32 if open_ else 0.06)
        t = np.arange(n) / SR
        bank = sum(D.square(f, n) for f in (205.3, 304.4, 369.6, 522.7, 540.0, 800.0))
        y = D.filt(bank / 6 + 0.4 * D.noise(n, 44), "hp", 7000, order=3)
        return y * D.env(n, 0.0005, 0.28 if open_ else 0.035)
    return cached(("hat", open_), h)


def tom(f):
    def t_():
        n = D.n_of(0.4)
        return D.sine(D.expo(f * 1.7, f, n), n) * D.env(n, 0.001, 0.32) + D.filt(D.noise(n, 45), "bp", 300, 1500) * D.env(n, 0.0005, 0.02) * 0.3
    return cached(("tom", f), t_)


def crash():
    def c():
        n = D.n_of(2.0)
        y = D.filt(D.noise(n, 46), "hp", 4000) + 0.3 * D.partials([3120, 4870, 6230, 7710], [0.4, 0.3, 0.3, 0.2], [1.5, 1.2, 1.0, 0.8], n)
        return y * D.env(n, 0.001, 1.6)
    return cached(("crash",), c)


def bass_note(kind, m, n):
    f = mtof(m)
    def b():
        if kind == "sub":
            y = D.sine(f, n) + 0.25 * D.tri(f * 2, n)
            return y * D.env(n, 0.004, n / SR * 1.2, hold=0.0)
        if kind in ("saw", "roll", "offbeat"):
            s = D.saw(f, n) + 0.7 * D.sine(f, n)
            hi = D.filt(s, "lp", {"saw": 1400, "roll": 1100, "offbeat": 1800}[kind])
            lo = D.filt(s, "lp", 260)
            ef = D.env(n, 0.002, 0.09)
            body = D.env(n, 0.003, max(0.1, n / SR), hold=n / SR * 0.5)
            y = hi * ef + lo * body * (1 - ef * 0.5)
            return D.soft(y * 1.2, 1.8 if kind == "saw" else 1.2)
        if kind == "dnb":
            s = D.saw(f, n) + D.saw(f * 1.007, n) + 1.2 * D.sine(f, n)
            y = D.filt(s, "lp", 380) * D.env(n, 0.005, n / SR * 1.1, hold=n / SR * 0.4)
            return D.soft(y, 1.5)
        raise ValueError(kind)
    return cached(("bass", kind, m, n), b)


def stab(m, n, seed):
    def s():
        f = mtof(m)
        y = D.saw(f, n, 0.1) + D.saw(f * 1.012, n, 0.6) + D.saw(f * 0.5, n, 0.3) * 0.6
        y = D.filt(D.soft(y * 1.4, 2.0), "lp", 2300)
        return y * D.env(n, 0.002, 0.16)
    return cached(("stab", m, n), s)


# ----------------------------------------------------------------- the stems
def cue_slot(x):
    """A -4 dB dip at 2.5-5 kHz (circular): the band the danger cues are built in."""
    n = x.shape[0]
    X = np.fft.rfft(x, axis=0)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    g = 1 - (1 - 10 ** (-4 / 20)) * np.exp(-0.5 * (np.log2(np.maximum(f, 1) / 3500.0) / 0.38) ** 2)
    return np.fft.irfft(X * (g[:, None] if x.ndim == 2 else g), n=n, axis=0)


HALL = None


def hall():
    global HALL
    if HALL is None:
        HALL = D.reverb_ir(3.0, 2.6, 2200.0, seed=7, stereo=True, pre=0.02)
    return HALL


def bed(act, G):
    out = np.zeros((L, 2))
    drone = np.zeros(L)
    for ci, (b0, nb, root, q, sec) in enumerate(G.chords):
        a = G.pos(b0)
        dur = int(nb * G.bar)
        n = dur + D.n_of(2.5)                       # overlaps the next chord: legato swells
        e = D.adsr(n, 1.2, 1.0, 0.85, 2.0, dur / SR)
        center = act["key"] + 10 + (5 if sec == "B" else 0)
        for vi, m in enumerate(voicing(root, q, center, 4)):
            v = pad_voice(act["pad"], m, n, seed=ci * 7 + vi) * e[:, None]
            D.place(out, v, a, 0.3, wrap=True)
        # the drone: the act's root and fifth, an octave below, shifting only with the section
    t = np.arange(L) / SR
    root = round(mtof(act["key"] - 12) * 64) / 64.0          # whole cycles in 64 s: the drone wraps without a step
    drone = D.sine(root, L) * 0.5 + D.sine(root * 1.5, L) * 0.18 + D.sine(root * 2.0 * (1 + 0.002 * np.sin(2 * np.pi * t / 16)), L) * 0.12
    # slow breathing: whole cycles over the loop (seamless)
    drone *= 0.7 + 0.3 * np.sin(2 * np.pi * 4 * t / 64.0)
    lp = act["pad_lp"] * (1 + 0.45 * np.sin(2 * np.pi * 8 * t / 64.0 + 1.0))
    lp = np.where(t >= G.nA * G.bar / SR, lp * 1.5, lp)       # the B section opens up
    out = D.sweep(out, lp, "lp", order=2, circular=True, frame=2048)
    if act["pad"] == "choir":                                  # vowel "ah": formant peaks
        out = D.filt(out, "peak", 720, q=3.0, circular=True)
        out = D.filt(out, "peak", 1150, q=2.0, circular=True)
    out += D.pan(drone, 0.0) * 0.55
    # B section: a high, airy octave line on the chord's fifth (somber, sparse)
    for (b0, nb, root, q, sec) in G.chords:
        if sec != "B":
            continue
        m = voicing(root, q, act["key"] + 24, 3)[-1]
        n = int(nb * G.bar) + D.n_of(2.0)
        v = D.sine(mtof(m), n) * D.adsr(n, 0.8, 1.0, 0.8, 1.6, nb * G.bar / SR) * 0.12
        D.place(out, D.pan(v, 0.3), G.pos(b0), 1.0, wrap=True)
    out = out + D.convolve(out, hall(), circular=True) * 0.55
    return cue_slot(out)


def pulse(act, G):
    out = np.zeros(L)
    step_n = int(G.step)
    for bar in range(G.bars):
        b0, nb, root, q, sec = G.at(bar)
        pat = act["arp" + sec]
        tones = arp_tones(root, q, act["arp_oct"] - (0 if sec == "A" else -2))
        last = (bar == G.nA - 1) or (bar == G.bars - 1)
        for s in range(16):
            ix = pat[s]
            if ix < 0 or (last and s >= 12 and s % 2):           # the section's last bar thins out: a breath
                continue
            m = tones[ix % len(tones)] + (12 if (sec == "B" and bar % 4 == 3 and s >= 8) else 0)
            n = D.n_of(0.6 if act["arp"] in ("harp", "bell", "glass") else 0.32)
            acc = 1.0 if s % 4 == 0 else (0.8 if s % 2 == 0 else 0.65)
            D.place(out, pluck(act["arp"], m, n), G.pos(bar, s), 0.35 * acc, wrap=True)
    out = D.filt(out, "lp", 3000, order=3, circular=True)
    st = D.delay(out, 0.75 * G.beat / SR, fb=0.38, taps=5, pingpong=True, circular=True, damp=2600)
    st = st + D.convolve(st, hall(), circular=True) * 0.25
    return cue_slot(st)


def drive(act, G):
    kk = {"Mossglen Hollow": "soft", "Cinder Wastes": "heavy", "Gravebound Crypt": "tight", "Neon Rift": "tight", "Drowned Cathedral": "boom"}[act["name"]]
    sn = {"Mossglen Hollow": "rim", "Cinder Wastes": "clap", "Gravebound Crypt": "clap", "Neon Rift": "clap", "Drowned Cathedral": "snare"}[act["name"]]
    drums = np.zeros(L)
    bass = np.zeros(L)
    duck = np.ones(L)
    kicks = []
    for bar in range(G.bars):
        b0, nb, root, q, sec = G.at(bar)
        fill = (bar % 4 == 3)
        sec_end = bar in (G.nA - 1, G.bars - 1)
        rows = {k: act[k + sec] for k in "ksho"}
        for s in range(16):
            p = G.pos(bar, s)
            if rows["k"][s] != ".":
                D.place(drums, kick(kk), p, 0.9, wrap=True)
                kicks.append(p)
            if rows["s"][s] != "." or (sec_end and s >= 12 and s % 1 == 0) or (fill and s == 14 and sec == "B"):
                D.place(drums, snare(sn), p, 0.9 if rows["s"][s] != "." else 0.45, wrap=True)
            if rows["h"][s] != ".":
                D.place(drums, hat(False), p, 0.5 if s % 2 == 0 else 0.34, wrap=True)
            if rows["o"][s] != ".":
                D.place(drums, hat(True), p, 0.36, wrap=True)
        if bar % 8 == 0:
            D.place(drums, crash(), G.pos(bar), 0.18, wrap=True)
        # bass: the chord root, an octave or a fifth on the pattern's steps
        pat = act["bass" + sec]
        for s in range(16):
            c = pat[s]
            if c == ".":
                continue
            nxt = next((j for j in range(s + 1, 17) if j == 16 or pat[j] != "."), 16)
            n = int((nxt - s) * G.step * 0.92)
            if act["bass"] == "dnb":
                n = int((nxt - s) * G.step * 0.98)
            m = (root - 12 if root - 12 >= 33 else root) + {"r": 0, "o": 12, "f": 7}[c]
            while m > 45:
                m -= 12
            D.place(bass, bass_note(act["bass"], m, max(n, 400)), G.pos(bar, s), 0.5, wrap=True)
    # sidechain: the bass ducks under each kick (the electronic pump)
    d = D.n_of(0.18)
    shape = 1 - 0.65 * np.exp(-np.arange(d) / (0.05 * SR))
    for p in kicks:
        idx = (p + np.arange(d)) % L
        duck[idx] = np.minimum(duck[idx], shape)
    mix = drums * 0.9 + bass * duck
    mix = mix + D.convolve(drums, D.reverb_ir(0.8, 0.5, 3000.0, seed=8), circular=True) * 0.12
    return cue_slot(mix)


def anvil():
    def a():
        n = D.n_of(0.25)
        return D.partials([1180, 1810, 2650, 3420], [0.5, 0.35, 0.25, 0.15], [0.2, 0.15, 0.1, 0.08], n) * np.minimum(1, np.arange(n) / 30.0)
    return cached(("anvil",), a)


def siren(m, n):
    """The boss B section's counter-voice: a high detuned saw pair with a slow vibrato, swelling over two bars."""
    def s():
        f = mtof(m)
        t = np.arange(n) / SR
        vib = 1 + 0.006 * np.sin(2 * np.pi * 5.2 * t)
        y = D.saw(f * vib, n) + D.saw(f * 1.008 * vib, n, 0.4)
        return D.filt(y, "lp", 2400) * D.adsr(n, 0.35, 0.6, 0.8, 0.5, n / SR - 0.5)
    return cached(("siren", m, n), s)


def boss_b(act, G, out, bar, root, q):
    """B: another body, not more of the same. Full triad stabs about 1.5 octaves above A's root-and-fifth gallop, on a
    3-3-2 figure; four-on-the-floor heavy kicks with anvil off-beats instead of the toms; a high siren on the chord's
    fifth every two bars; a snare roll into each phrase."""
    tri = voicing(root, q, act["key"] + 19, 3)
    for s, hit in enumerate("x..x..x.x..x..x."):
        if hit == ".":
            continue
        v = sum(stab(m, D.n_of(0.3), s) for m in tri) / 2.0
        D.place(out, D.pan(v, [-0.4, 0.4, 0.0][s % 3]), G.pos(bar, s), 0.3, wrap=True)
    for s in (0, 4, 8, 12):
        D.place(out, D.pan(kick("heavy"), 0.0), G.pos(bar, s), 0.5, wrap=True)
    for k, s in enumerate((2, 6, 10, 14)):
        D.place(out, D.pan(anvil(), -0.3 if k % 2 else 0.3), G.pos(bar, s), 0.32, wrap=True)
    if bar % 2 == 0:
        fifth = [m for m in voicing(root, q, act["key"] + 31, 3)][-1]
        D.place(out, D.pan(siren(fifth, int(2 * G.bar)), 0.0), G.pos(bar), 0.16, wrap=True)
    if bar % 4 == 3:
        for s in range(8, 16):
            D.place(out, D.pan(snare("snare"), 0.0), G.pos(bar, s), 0.12 + 0.03 * (s - 8), wrap=True)
    if bar % 4 == 0:
        D.place(out, D.pan(crash(), 0.0), G.pos(bar), 0.25, wrap=True)
    if bar % 8 == 6:
        n = int(2 * G.bar)
        r = D.sweep(D.noise(n, 50 + bar), D.expo(400, 6000, n), "bp", width=1.5) * np.linspace(0, 1, n) ** 2
        D.place(out, D.pan(r, 0.0), G.pos(bar), 0.25, wrap=True)


def boss(act, G):
    out = np.zeros((L, 2))
    for bar in range(G.bars):
        b0, nb, root, q, sec = G.at(bar)
        if sec == "B":
            boss_b(act, G, out, bar, root, q)
            continue
        pat = act["gal" + sec]
        tones = [root - 12 if root - 12 >= 40 else root, root + 7 - 12 if root - 5 >= 40 else root + 7, root]
        for s in range(16):
            if pat[s] == ".":
                continue
            m = tones[(s // 4 + bar) % 3] + 12
            v = stab(m, D.n_of(0.2), s)
            D.place(out, D.pan(v, -0.35 if s % 2 else 0.35), G.pos(bar, s), 0.3 * (1.0 if s % 4 == 0 else 0.75), wrap=True)
        # toms: a rolling figure on the off-beats, a full roll on each phrase's last bar
        for s in range(16):
            if (bar % 4 == 3 and s >= 8) or s in (3, 7, 11, 14):
                f = [110, 147, 196][(s + bar) % 3]
                D.place(out, D.pan(tom(f), [-0.5, 0.0, 0.5][(s + bar) % 3]), G.pos(bar, s), 0.35, wrap=True)
        if bar % 4 == 0:
            D.place(out, D.pan(crash(), 0.0), G.pos(bar), 0.25, wrap=True)
            D.place(out, D.pan(kick("heavy"), 0.0), G.pos(bar), 0.6, wrap=True)
        # the 16th-note double-time kick on the phrase's last beat
        if bar % 4 == 3:
            for s in (12, 13, 14, 15):
                D.place(out, D.pan(kick("tight"), 0.0), G.pos(bar, s), 0.4, wrap=True)
        # a riser into every 8-bar phrase
        if bar % 8 == 6:
            n = int(2 * G.bar)
            r = D.sweep(D.noise(n, 50 + bar), D.expo(400, 6000, n), "bp", width=1.5) * np.linspace(0, 1, n) ** 2
            D.place(out, D.pan(r, 0.0), G.pos(bar), 0.25, wrap=True)
    out = out + D.convolve(out, hall(), circular=True) * 0.18
    return cue_slot(out)


def stinger(win):
    n = D.n_of(4.5)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    key = 50
    if win:                     # D minor rising to D major (a Picardy third): a brief, hard-won light
        seq = [(0.0, [50, 57, 62, 65]), (0.55, [55, 62, 67, 70]), (1.1, [57, 64, 69, 73]), (1.65, [50, 57, 62, 66, 69, 74])]
    else:                       # falling: D minor sinking onto a low Bb-D-F, then the drone alone
        seq = [(0.0, [62, 65, 69]), (0.6, [60, 63, 67]), (1.2, [58, 62, 65]), (1.9, [50, 53, 57])]
    for i, (at, notes) in enumerate(seq):
        last = i == len(seq) - 1
        m = n - D.n_of(at)
        g = (2.4 if last else 0.6)
        e = D.adsr(m, 0.02 if win else 0.08, 0.6, 0.6, 1.4 if last else 0.4, g)
        for j, nt in enumerate(notes):
            v = pad_voice("supersaw" if win else "saw", nt, m, seed=60 + i * 5 + j) * e[:, None]
            D.place(out, v, D.n_of(at), 0.22)
            if win:
                D.place(out, D.pan(pluck("glass", nt + 12, D.n_of(0.8)), 0.4 if j % 2 else -0.4), D.n_of(at + 0.04 * j), 0.18)
    out = D.sweep(out, D.expo(1200 if win else 900, 5000 if win else 400, n), "lp")
    root = mtof(key - 24)
    sub = D.sine(root, n) * D.env(n, 0.01, 4.0, hold=0.5) * (0.5 if not win else 0.25)
    out += D.pan(sub, 0.0)
    k = kick("boom")
    D.place(out, D.pan(k, 0.0), 0, 0.7)
    if win:
        D.place(out, D.pan(crash(), 0.0), D.n_of(1.65), 0.35)
    wetted = D.convolve(out, hall())[:n + D.n_of(1.5)]
    out = np.concatenate([out, np.zeros((D.n_of(1.5), 2))]) + wetted * 0.5
    fade = np.ones(out.shape[0])
    fade[-D.n_of(1.2):] = np.linspace(1, 0, D.n_of(1.2)) ** 2
    return out * fade[:, None]


STEMS = {"bed": bed, "pulse": pulse, "drive": drive, "boss": boss}
TARGET = {"bed": -20.0, "pulse": -22.0, "drive": -18.0, "boss": -19.5}      # integrated LUFS per stem
QUAL = {"bed": 0, "pulse": 0, "drive": 1, "boss": 0}                         # Vorbis quality (codec_sweep.py: the lowest that holds)
QUAL_ACT = {4: {"bed": 1}}       # Act V's organ bed (sparse partials) moves 1.24 dB at q0, over the 1.0 dB limit: it keeps q1
MONO = {"drive"}
RATE = {"bed": 44100, "pulse": 44100, "drive": 44100, "boss": 44100}       # stem sample rate (circularly resampled)


def resample(x, rate):
    """Band-limited circular resampling by FFT: the loop stays seamless and exactly 64 s at the new rate."""
    if rate == SR:
        return x
    n = x.shape[0]
    m = int(round(n * rate / SR))
    X = np.fft.rfft(x, axis=0)
    k = m // 2 + 1
    Y = np.zeros((k,) + X.shape[1:], dtype=complex)
    c = min(k, X.shape[0])
    Y[:c] = X[:c]
    taper = np.ones(c)
    w = max(1, int(c * 0.02))                         # a short taper under the new Nyquist: no ringing from a brick wall
    taper[-w:] = np.linspace(1, 0, w)
    Y[:c] *= taper[:, None] if X.ndim == 2 else taper
    return np.fft.irfft(Y, n=m, axis=0) * (m / n)


def norm_to(x, lufs):
    return x * 10 ** ((lufs - M.lufs(x.astype(np.float32))) / 20)


def limit(x, thr):
    """Circular peak limiter: a 3 ms running max, the gain that keeps it under thr, smoothed (zero-phase)."""
    w = D.n_of(0.0015)
    a = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    a = np.concatenate([a[-w:], a, a[:w]])
    env = np.lib.stride_tricks.sliding_window_view(a, 2 * w + 1).max(axis=1)
    g = np.minimum(1.0, thr / np.maximum(env, 1e-9))
    g = np.minimum(g, D.filt(g, "lp", 40.0, order=1, circular=True))
    g = np.clip(g, 0.0, 1.0)
    y = x * (g if x.ndim == 1 else g[:, None])
    return np.tanh(y / thr) * thr


def level(x, lufs, tp=-1.0):
    """To the target loudness; peaks over tp dBFS (sample peak, 0.5 dB under the true-peak goal) go through the
    limiter, then the level is re-trimmed (three passes)."""
    thr = 10 ** ((tp - 0.6) / 20)
    y = norm_to(x, lufs)
    for _ in range(3):
        if np.abs(y).max() <= thr:
            break
        y = norm_to(limit(y, thr), lufs)
    if M.true_peak_db(y) > tp:
        y = y * 10 ** ((tp - M.true_peak_db(y)) / 20)
    return y


def write_stem(x, rate, wav):
    import wave
    y = np.clip(resample(x, rate), -1, 1)
    with wave.open(wav, "wb") as w:
        w.setnchannels(1 if y.ndim == 1 else y.shape[1])
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes((y * 32767).astype("<i2").tobytes())


def encode(wav, ogg, q, mono):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-ac", "1" if mono else "2", "-c:a", "libvorbis", "-q:a", str(q), ogg], check=True)


def main(argv):
    out = argv[0]
    os.makedirs(out, exist_ok=True)
    acts = [int(a) for a in argv[1:] if a.isdigit()] or list(range(5))
    keep_wav = "--wav" in argv
    if "--q" in argv:
        for kv in argv[argv.index("--q") + 1].split(","):
            k, v = kv.split("=")
            QUAL[k] = float(v)
    if "--rate" in argv:
        for kv in argv[argv.index("--rate") + 1].split(","):
            k, v = kv.split("=")
            RATE[k] = int(v)
    if "--mono" in argv:
        MONO.update(argv[argv.index("--mono") + 1].split(","))
    info = {}
    for ai in acts:
        act = ACTS[ai]
        G = Grid(act)
        stems = {}
        for k, fn in STEMS.items():
            x = fn(act, G)
            if k in MONO and x.ndim == 2:
                x = x.mean(axis=1)
            stems[k] = level(x, TARGET[k])
        # headroom in the game: the loudest mix the director asks for (all four at full, or the calm bed x1.5),
        # through the player's gain (MusicDirector.GAIN 0.5), stays under -1 dBTP
        full = sum((s if s.ndim == 2 else np.stack([s, s], 1)) for s in stems.values()) * 0.5
        calm = stems["bed"] * 1.5 * 0.5
        pk = max(M.true_peak_db(full), M.true_peak_db(calm))
        if pk > -1.0:
            g = 10 ** ((-1.0 - pk) / 20)
            stems = {k: v * g for k, v in stems.items()}
        info[ai] = {"name": act["name"], "bpm": act["bpm"], "bars": G.bars, "A_bars": G.nA}
        for k, x in stems.items():
            w = os.path.join(out, "%d_%s.wav" % (ai, k))
            if k in MONO and x.ndim == 2:
                x = x.mean(axis=1)
            write_stem(x, RATE[k], w)
            encode(w, os.path.join(out, "%d_%s.ogg" % (ai, k)), QUAL_ACT.get(ai, {}).get(k, QUAL[k]), k in MONO)
            if not keep_wav:
                os.remove(w)
        print("act", ai, act["name"], "rendered", flush=True)
        _cache.clear()
    if "--no-stingers" not in argv:
        for win in (True, False):
            k = "stinger_" + ("win" if win else "lose")
            x = norm_to(stinger(win), -17.0)
            pk = M.true_peak_db(x)
            if pk > -1.0:
                x *= 10 ** ((-1.0 - pk) / 20)
            w = os.path.join(out, k + ".wav")
            D.write_wav(w, x)
            encode(w, os.path.join(out, k + ".ogg"), 2, False)
            if not keep_wav:
                os.remove(w)
    json.dump(info, open(os.path.join(out, "acts.json"), "w"), indent=1)


if __name__ == "__main__":
    main(sys.argv[1:])
