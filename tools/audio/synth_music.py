"""Offline procedural score for Shardfall: fast industrial metal, one adaptive set of stems per act.

    python3 tools/audio/synth_music.py all                       every act, into godot/audio/music
    python3 tools/audio/synth_music.py <out dir> [acts...] [--wav] [--q bed=Q,pulse=Q,drive=Q,boss=Q] [--stingers]

Per act, four synchronised stems of exactly 64.000 s (2,822,400 frames at 44.1 kHz), each with an A and a B section:
    <act>_bed.ogg    a low drone and floor toms on 1 and 3 (stereo): under every run, alone when life is low
    <act>_pulse.ogg  palm-muted eighth chugs on the riff's root and a synth bass (stereo: the guitar double-tracked)
    <act>_drive.ogg  the act's riff, double-kick sixteenths, the snare on 2 and 4, crash, china and tom fills (mono)
    <act>_boss.ogg   a half-time breakdown (the snare on 3) and a lead synth line (stereo)
The title and the Camp play title_bed.ogg: 0.11.8's somber Act I bed (90 BPM), kept as it was and not made here.
stinger_win.ogg and stinger_lose.ogg (one-shots, about 4 s, unchanged) are rendered only with --stingers.

Each act keeps its key and mode; the guitars are in a drop tuning two semitones under the root's lowest octave (the
riff's root on the second fret, its flat seventh on the open string). The tempos give a whole number of bars in 64 s:
    I   Mossglen Hollow    D aeolian            142.5 BPM  38 bars (A 20 + B 18)  low string C2  (riff on D2)
    II  Cinder Wastes      E phrygian           150   BPM  40 bars (A 20 + B 20)  low string D2  (riff on E2)
    III Gravebound Crypt   C harmonic minor     157.5 BPM  42 bars (A 24 + B 18)  low string Bb1 (riff on C2)
    IV  Neon Rift          A dorian             165   BPM  44 bars (A 24 + B 20)  low string G1  (riff on A1)
    V   Drowned Cathedral  B aeolian / phrygian 172.5 BPM  46 bars (A 24 + B 22)  low string A1  (riff on B1)
Every riff, progression and melody is generated here from the act's seed: none is taken from any existing music.

Seamless by construction: every note is mixed in modulo the loop length (a tail past the end re-enters at the
start), and every filter, echo and reverb is circular. The riff's phrases end on a rest, so the loop wraps through a
breath. verify.py measures the seam, loudness, true peak and onset tempo on the decoded Vorbis files.
All stems carry a gentle dip at 2.5-5 kHz (the cue slot) where the boss telegraph and the hurt sting live.
"""
import json, os, subprocess, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dsp as D
import ameasure as M

SR = D.SR
L = 64 * SR
GAME_MUSIC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "audio", "music")


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


SCALES = {"aeolian": [0, 2, 3, 5, 7, 8, 10], "phrygian": [0, 1, 3, 5, 7, 8, 10],
          "harmonic": [0, 2, 3, 5, 7, 8, 11], "dorian": [0, 2, 3, 5, 7, 9, 10]}
# A and B: the root of each two-bar phrase, in semitones from the key (the riff is transposed onto it).
# modes: the scale of A and of B. seed: the act's riffs, breakdown and lead.
ACTS = [
    {"name": "Mossglen Hollow", "bpm": 142.5, "key": 50, "modes": ("aeolian", "aeolian"), "seed": 11,
     "A": [0, 0, 0, 1, 0, 0, 3, -2, 0, 0], "B": [5, 5, 3, 3, 8, 7, 6, 7, -2]},
    {"name": "Cinder Wastes", "bpm": 150.0, "key": 52, "modes": ("phrygian", "phrygian"), "seed": 23,
     "A": [0, 0, 1, 0, 0, 0, 1, 3, 0, 0], "B": [5, 5, 3, 1, 8, 7, 6, 5, 1, 1]},
    {"name": "Gravebound Crypt", "bpm": 157.5, "key": 48, "modes": ("harmonic", "harmonic"), "seed": 37,
     "A": [0, 0, 0, 1, 0, 0, 8, 7, 0, 0, 6, 7], "B": [5, 5, 8, 7, 5, 5, 1, 7, 7]},
    {"name": "Neon Rift", "bpm": 165.0, "key": 45, "modes": ("dorian", "dorian"), "seed": 41,
     "A": [0, 0, 0, -2, 0, 0, 3, 5, 0, 0, 1, -2], "B": [5, 5, 3, 3, 7, 7, 5, 3, -2, -2]},
    {"name": "Drowned Cathedral", "bpm": 172.5, "key": 47, "modes": ("aeolian", "phrygian"), "seed": 59,
     "A": [0, 0, 0, 1, 0, 0, 8, 7, 0, 0, 3, -2], "B": [1, 1, 0, 0, 1, 1, 6, 5, 3, 1, 1]},
]


# ----------------------------------------------------------------- the timeline
class Grid:
    def __init__(s, act):
        s.bpm = act["bpm"]
        s.beat = SR * 60.0 / s.bpm
        s.bar = s.beat * 4
        s.step = s.beat / 4
        s.phrases = [(2 * i, r, "A") for i, r in enumerate(act["A"])]          # (first bar, root offset, section)
        s.phrases += [(2 * (len(act["A"]) + i), r, "B") for i, r in enumerate(act["B"])]
        s.bars = 2 * len(s.phrases)
        s.nA = 2 * len(act["A"])
        s.key = act["key"]
        s.root = act["key"] - 12                     # the riff's root: the key's lowest octave on the guitar
        s.low = s.root - 2                           # the drop-tuned low string
        assert abs(s.bars * s.bar - L) < 1, (act["name"], s.bars * s.bar, L)

    def phrase(s, bar):
        return s.phrases[bar // 2]

    def pos(s, bar, step=0):
        return int(round(bar * s.bar + step * s.step)) % L

    def steps(s, k):
        return int(round(k * s.step))


_cache = {}


def cached(key, fn):
    if key not in _cache:
        _cache[key] = fn()
    return _cache[key]


# ----------------------------------------------------------------- the guitar
DRIVE_GAIN, DRIVE_BIAS = 18.0, 0.15
OS = 4                                                        # oversampling of the drive (no aliased fizz)


def ks(f, n, seed, decay, mute):
    """Karplus-Strong string: a pick-shaped noise burst circulating in a one-period delay line, low-passed each pass
    (a two-tap average; a three-tap one under the palm), with a linear-interpolated fractional delay so the pitch is
    exact, and a loop gain that brings the fundamental to -60 dB after `decay` seconds. Computed a period at a time."""
    P = SR / f
    ker = np.array([0.25, 0.5, 0.25]) if mute else np.array([0.5, 0.5])
    dk = (len(ker) - 1) / 2.0
    N = int(np.floor(P - dk))
    a = P - dk - N
    h = np.convolve(ker, [1 - a, a]) * 10 ** (-3.0 / (decay * f))
    rng = np.random.default_rng(seed)
    t0 = N + len(h) - 1
    exc = rng.uniform(-1, 1, t0)
    exc = exc - 0.6 * np.roll(exc, max(1, int(0.13 * N)))     # picked near the bridge: a comb in the burst
    if mute:
        exc = np.convolve(exc, np.ones(9) / 9, mode="same")    # the palm: a dull, soft burst
    total = n + t0
    y = np.zeros(total)
    y[:t0] = exc
    for s in range(t0, total, N):
        e = min(s + N, total)
        for j, hj in enumerate(h):
            y[s:e] += hj * y[s - N - j:e - N - j]
    return y[:n]


def _up(x, k):
    X = np.fft.rfft(x)
    m = x.size * k
    Y = np.zeros(m // 2 + 1, dtype=complex)
    Y[:X.size] = X
    return np.fft.irfft(Y, n=m) * k


_CAB = {}


def cab(n):
    """The 4x12 cabinet's response on an n-point spectrum: high-pass 90 Hz, +4 dB at 1.6 kHz, low-pass 5.5 kHz
    (24 dB/octave, as a speaker falls off)."""
    if n not in _CAB:
        f = np.fft.rfftfreq(n, 1.0 / SR)
        _CAB[n] = D._resp(f, "hp", 90.0) * D._resp(f, "peak", 1600.0, q=10 ** (4 / 20)) * D._resp(f, "lp", 5500.0, order=4)
    return _CAB[n]


def amp(x, mute):
    """One take through the amp: the preamp's tone (a first-order high-pass at 100 Hz that keeps the lows tight, and a
    12 dB/octave low-pass at 1.5 kHz, 900 Hz under the palm: a darker string clips into a heavier wave and less
    fizz), the asymmetric tanh drive (gain 18, bias 0.15) at 4x the rate, the power amp's resonance (+4 dB at 110 Hz)
    and the cabinet; back at 44.1 kHz with the drive's alias-free band."""
    n = x.size
    m = int(2 ** np.ceil(np.log2(n + 2048)))
    X = np.fft.rfft(x, n=m)
    f = np.fft.rfftfreq(m, 1.0 / SR)
    x = np.fft.irfft(X * D._resp(f, "hp", 100.0, order=1) * D._resp(f, "lp", 900.0 if mute else 1500.0), n=m)
    y4 = np.tanh(DRIVE_GAIN * _up(x, OS) + DRIVE_BIAS) - np.tanh(DRIVE_BIAS)
    Y = np.fft.rfft(y4)[:m // 2 + 1]
    return np.fft.irfft(Y * cab(m) * D._resp(f, "peak", 110.0, q=10 ** (4 / 20)), n=m)[:n] / OS


def guitar(m, n, mute, shape=(0,), var=0):
    """A distorted guitar note (or a chord: `shape`, semitones over m, strummed as one), n samples, stereo: two takes
    stacked, 7 cents apart and panned left and right, each a Karplus-Strong string through amp(). `mute`: palm-muted
    (a short, dull chug). Choked at n (a 4 ms fade). `var` picks another pick (another noise burst)."""
    def g():
        takes = []
        for ti, cents in enumerate((-3.5, 3.5)):
            s = np.zeros(n)
            for k, iv in enumerate(shape):
                seed = (m + iv) * 101 + var * 7 + ti * 3 + (1000 if mute else 0)
                s += ks(mtof(m + iv) * 2 ** (cents / 1200), n, seed, 0.14 if mute else 2.6, mute) * (1.0, 0.85, 0.7, 0.7)[k]
            s *= np.minimum(1.0, np.arange(n) / 40.0)
            s /= max(np.abs(s[:D.n_of(0.03)]).max(), 1e-9)
            y = amp(s, mute)
            k1 = min(n // 2, D.n_of(0.0015))                      # the cab's zero-phase filter rings before the
            y[:k1] *= 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, k1))   # pick: no note starts on a step
            k4 = min(n, D.n_of(0.004))
            y[n - k4:] *= np.linspace(1, 0, k4)
            takes.append(y)
        return D.pan(takes[0], -0.8) + D.pan(takes[1], 0.8)
    return cached(("gtr", m, n, mute, tuple(shape), var), g)


# ----------------------------------------------------------------- the kit and the synths
def kick_metal():
    """Click and a 55 Hz body, 120 ms: the beater's click carries the double kick on a small speaker."""
    def k():
        n = D.n_of(0.12)
        t = np.arange(n) / SR
        body = D.sine(55.0 + 95.0 * np.exp(-t / 0.007), n) * D.env(n, 0.0008, 0.12)
        click = D.filt(D.noise(n, 47), "bp", 1200, 9000) * D.env(n, 0.0002, 0.005)
        tick = D.sine(1900.0, n) * D.env(n, 0.0002, 0.003)
        return D.soft(body * 1.1 + click * 0.85 + tick * 0.45, 1.3)
    return cached(("kick_metal",), k)


ROOM = None


def room():
    global ROOM
    if ROOM is None:
        ROOM = D.reverb_ir(0.3, 0.25, 5000.0, seed=9, pre=0.004)
    return ROOM


def snare_metal():
    """A 200 Hz body and the wires' noise, cracked, in a small room (a 0.25 s room mixed in at 0.25)."""
    def s():
        n = D.n_of(0.45)
        body = D.sine(D.expo(250, 200, n), n) * D.env(n, 0.0005, 0.13)
        wires = D.filt(D.noise(n, 48), "bp", 900, 9000) * D.env(n, 0.0005, 0.2, curve=0.8)
        crack = D.filt(D.noise(n, 49), "hp", 2500) * D.env(n, 0.0002, 0.012)
        dry = D.soft(body * 0.7 + wires * 1.1 + crack * 0.7, 1.6)
        return D.fade_tail(dry + D.convolve(dry, room())[:n] * 0.25, 0.05)
    return cached(("snare_metal",), s)


def china():
    """A china: trashy inharmonic metal, ring-modulated, with a fast swell of noise. About 1.2 s."""
    def c():
        n = D.n_of(1.3)
        t = np.arange(n) / SR
        rng = np.random.default_rng(51)
        fr = np.exp(rng.uniform(np.log(380), np.log(8500), 40))
        y = D.partials(fr, rng.uniform(0.2, 1.0, 40), rng.uniform(0.25, 1.1, 40), n)
        y = y * (1 + 0.7 * np.sin(2 * np.pi * 1130.0 * t))
        y = y / 12 + D.filt(D.noise(n, 52), "hp", 2200) * np.exp(-t / 0.22) * 0.6
        return D.filt(y, "hp", 380) * D.env(n, 0.0004, 1.2, curve=0.8)
    return cached(("china",), c)


def crash():
    def c():
        n = D.n_of(2.0)
        y = D.filt(D.noise(n, 46), "hp", 4000) + 0.3 * D.partials([3120, 4870, 6230, 7710], [0.4, 0.3, 0.3, 0.2], [1.5, 1.2, 1.0, 0.8], n)
        return y * D.env(n, 0.001, 1.6)
    return cached(("crash",), c)


def tom(f, dec=0.32):
    def t_():
        n = D.n_of(dec + 0.1)
        k = D.n_of(0.05)
        body = D.sine(np.concatenate([D.expo(f * 1.6, f, k), np.full(n - k, f)]), n) * D.env(n, 0.001, dec)
        skin = D.partials([f * 1.59, f * 2.14, f * 2.65], [0.45, 0.3, 0.18], [dec * 0.5, dec * 0.35, dec * 0.25], n)
        stick = D.filt(D.noise(n, 45), "bp", 300, 2500) * D.env(n, 0.0005, 0.025)
        return D.soft(body + skin * np.minimum(1, np.arange(n) / 40.0) + stick * 0.5, 1.3)
    return cached(("tom", round(f, 2), dec), t_)


def clang():
    """An industrial hit: struck sheet metal (inharmonic partials under 2.5 kHz) over a burst of noise."""
    def c():
        n = D.n_of(0.9)
        t = np.arange(n) / SR
        y = D.partials([311, 523, 877, 1187, 1543, 2087], [0.5, 0.6, 0.45, 0.35, 0.3, 0.2], [0.8, 0.6, 0.45, 0.35, 0.3, 0.2], n)
        y = y + D.filt(D.noise(n, 53), "bp", 400, 3000) * np.exp(-t / 0.05) * 0.8
        return D.soft(y * 1.2, 1.5) * np.minimum(1, np.arange(n) / 30.0)
    return cached(("clang",), c)


def bass(m, n):
    """The synth bass under the chugs: a saw and its sine, low-passed at 600 Hz, a little driven."""
    def b():
        f = mtof(m)
        s = D.saw(f, n) + 0.9 * D.sine(f, n)
        y = D.filt(s, "lp", 600.0) * D.env(n, 0.003, max(0.2, n / SR * 1.6), hold=n / SR * 0.5)
        y = D.soft(y * 1.4, 1.6)
        k4 = min(n, D.n_of(0.006))
        y[n - k4:] *= np.linspace(1, 0, k4)
        return y
    return cached(("bass", m, n), b)


def lead(m, n, prev=None):
    """The lead synth: two saws 16 cents apart over a square an octave down, a filter that opens on the attack and
    settles, vibrato after 0.2 s, and a 40 ms glide up or down from the previous note."""
    def l_():
        t = np.arange(n) / SR
        f = mtof(m) * (1 + 0.006 * np.sin(2 * np.pi * 5.4 * t) * np.clip((t - 0.2) / 0.3, 0, 1))
        if prev is not None:
            f = f * 2 ** ((prev - m) / 12.0 * np.exp(-t / 0.04))
        y = D.saw(f * 2 ** (-8 / 1200), n) + D.saw(f * 2 ** (8 / 1200), n, 0.5) + 0.25 * D.square(f / 2, n)
        y = D.sweep(y, 1500.0 + 2500.0 * np.exp(-t / 0.3), "lp", q=0.6, frame=1024)
        e = D.adsr(n, 0.015, 0.4, 0.75, 0.09, max(0.02, n / SR - 0.09))
        return D.soft(y * e * 0.5, 1.4)
    return cached(("lead", m, n, prev), l_)


# ----------------------------------------------------------------- the riff
GROUPINGS = [(3, 3, 2, 3, 3, 2), (3, 3, 3, 3, 4), (4, 3, 3, 3, 3), (3, 3, 4, 3, 3), (2, 3, 3, 2, 3, 3),
             (3, 3, 2, 4, 4), (4, 4, 3, 3, 2), (3, 2, 3, 3, 3, 2)]
COLOUR = {3: 2.0, 5: 1.5, 7: 2.0, 8: 1.2, 10: 1.0, -2: 1.5, -1: 1.2, 12: 1.0, 11: 1.5, 9: 1.5}
PC = (0, 7, 12)                                                 # a power chord: root, fifth, octave


def _pick(rng, w):
    k = list(w)
    p = np.array([w[x] for x in k], dtype=float)
    return k[int(rng.choice(len(k), p=p / p.sum()))]


def riff(act, sec):
    """The act's two-bar riff for one section: events (step, steps, shape, mute, vel) over 32 sixteenths, the shape in
    semitones from the phrase root. Each bar is cut into groups of 2-4 sixteenths (3+3+2, 4+3+3+3+3, ...); a group
    opens on an accent on its first sixteenth, the syncopation, then palm-muted chugs on the root, a gallop, a ringing
    chord or a rest. A riff keeps to a few notes: its accents are the root's power chord or one of three colours, the
    minor second or the tritone (the strongest) and two more of the mode. The second bar echoes the first, then
    turns it around (a chromatic run or a dissonant stab) and leaves its last sixteenth a rest: the riff breathes
    before it comes round (and the loop wraps quiet)."""
    rng = np.random.default_rng(act["seed"] * 10 + (0 if sec == "A" else 1))
    scale = SCALES[act["modes"][0 if sec == "A" else 1]]
    pool = {d: w for d, w in COLOUR.items() if d == 12 or (d % 12) in scale}
    c1 = int(rng.choice([1, 6]))
    c2 = _pick(rng, pool)
    c3 = _pick(rng, {d: w for d, w in pool.items() if d != c2})
    degs = {0: 2.4, c1: 1.6, c2: 1.0, c3: 0.6}
    kinds = {"stab": 0.42, "gallop": 0.2, "ring": 0.13, "stop": 0.15, "chug": 0.1} if sec == "A" else \
            {"stab": 0.28, "gallop": 0.22, "ring": 0.3, "stop": 0.15, "chug": 0.05}
    g1 = GROUPINGS[int(rng.integers(len(GROUPINGS)))]
    g2 = g1 if rng.random() < 0.7 else GROUPINGS[int(rng.integers(len(GROUPINGS)))]
    ev = []
    s = 0
    bar1 = []                                               # (start, events) per group of bar 1
    for gi, g in enumerate(g1):
        deg = 0 if gi == 0 else _pick(rng, degs)
        kind = ("ring" if rng.random() < 0.3 else "stab") if gi == 0 else _pick(rng, kinds)
        e = _group(rng, s, g, deg, kind)
        bar1.append(e)
        ev += e
        s += g
    s = 16
    for gi, g in enumerate(g2):
        if gi == len(g2) - 1:
            ev += _turn(rng, s, g)
        elif g2 is g1 and gi < len(g2) - 2:
            ev += [(st + 16, k, sh, mu, v) for st, k, sh, mu, v in bar1[gi]]
        else:
            deg = 0 if gi == 0 else _pick(rng, degs)
            ev += _group(rng, s, g, deg, _pick(rng, kinds) if gi else "stab")
        s += g
    return ev


def _shape(rng, deg):
    if deg in (1, 6) and rng.random() < 0.3:
        return (deg, deg + 6)                                   # a tritone dyad: the colour bare
    return tuple(deg + i for i in PC)


def _group(rng, s, g, deg, kind):
    acc = _shape(rng, deg)
    chug = lambda k, v=0.72: (s + k, 1, (0,), True, 0.86 if (s + k) % 4 == 0 else v)
    if kind == "chug":
        return [(s, 1, (0,), True, 0.95)] + [chug(k) for k in range(1, g)]
    if kind == "ring" or g == 2 and kind == "gallop":
        return [(s, g, acc, False, 1.0)]
    if kind == "gallop" and g >= 4:
        return [(s, 2, acc, False, 1.0)] + [chug(k, 0.8) for k in range(2, g)]
    if kind == "stop":
        return [(s, min(2, g - 1), acc, False, 1.0)]
    return [(s, 1, acc, False, 1.0)] + [chug(k) for k in range(1, g)]          # stab (and a short gallop)


def _turn(rng, s, g):
    """The phrase's turnaround: g - 1 sixteenths, then the rest."""
    k = g - 1
    kind = rng.choice(["fall", "rise", "stab"]) if k >= 2 else "stab"
    if kind == "stab":
        d = (6, 12) if rng.random() < 0.5 else (1, 7, 13)
        return [(s, k, d, False, 1.0)]
    top = int(rng.choice([3, 7, 8])) if kind == "fall" else -2 + k - 1 + int(rng.integers(0, 2))
    degs = [top - i for i in range(k)] if kind == "fall" else [top - (k - 1) + i for i in range(k)]
    return [(s + i, 1, tuple(d + j for j in PC), False, 0.95) for i, d in enumerate(degs)]


def sounding(ev):
    """Which of the riff's 32 sixteenths sound (an event starts on or rings through them)."""
    on = np.zeros(32, bool)
    for st, n, _, _, _ in ev:
        on[st:st + n] = True
    return on


def at_or_above(notes, low):
    while min(notes) < low:
        notes = [x + 12 for x in notes]
    return notes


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


def whole(f):
    """f rounded to whole cycles in the 64 s loop: an oscillator that wraps without a step."""
    return round(f * 64) / 64.0


def bed(act, G):
    """A menacing drone on the riff's root (detuned saws under a slowly breathing low-pass, its sine, a fifth in A and
    a minor second rising through B), a low rumble of filtered noise, and floor toms on 1 and 3 in a hall."""
    t = np.arange(L) / SR
    out = np.zeros((L, 2))
    r = mtof(G.root)
    rng = np.random.default_rng(act["seed"] + 5)
    for i, c in enumerate((-6, 0, 6)):
        v = D.saw(whole(r * 2 ** (c / 1200)), L, rng.uniform(0, 1))
        out += D.pan(v, (-0.6, 0.0, 0.6)[i]) * 0.3
    sec_b = np.clip((t - G.nA * G.bar / SR) / (4 * G.bar / SR), 0, 1)           # B rises over its first 4 bars
    sec_b = sec_b * np.clip((64.0 - t) / (2 * G.bar / SR), 0, 1)               # and falls away before the wrap
    out += D.pan(D.saw(whole(r * 1.5), L, 0.3), 0.0) * 0.16 * (1 - sec_b)[:, None]
    out += D.pan(D.saw(whole(r * 2 ** (13 / 12)), L, 0.7), 0.25) * 0.13 * sec_b[:, None]
    out += D.pan(D.saw(whole(r * 2.0), L, 0.45), -0.25) * 0.12                 # the octave: the drone on a small speaker
    lp = 520.0 * (1 + 0.6 * (0.5 + 0.5 * np.sin(2 * np.pi * 4 * t / 64.0 - 1.2)))
    out = D.sweep(out, lp, "lp", q=0.8, order=2, circular=True, frame=2048)
    out += D.pan(D.sine(whole(r), L), 0.0) * 0.45
    rumble = D.filt(D.noise(L, act["seed"] + 6), "bp", 70.0, 320.0, circular=True)
    rumble *= 0.6 + 0.4 * np.sin(2 * np.pi * 8 * t / 64.0)
    out += D.pan(rumble / max(np.abs(rumble).max(), 1e-9), 0.0) * 0.12
    # the drone draws a breath into the loop's first downbeat (the file wraps PICKUP before it): a dip of a beat
    u = ((t - (64.0 - PICKUP) + 32.0) % 64.0 - 32.0) / (G.beat / SR)            # beats from the wrap
    out *= (1 - 0.9 * np.where(np.abs(u) < 0.5, 0.5 + 0.5 * np.cos(2 * np.pi * u), 0.0))[:, None]
    toms = np.zeros((L, 2))
    ft = mtof(G.root % 12 + 36)
    while ft < 65.0:
        ft *= 2
    for bar in range(G.bars):
        for k, s in enumerate((0, 8)):
            D.place(toms, D.pan(tom(ft, 0.55), (-0.15, 0.15)[k]), G.pos(bar, s), 0.95 if s == 0 else 0.8, wrap=True)
    toms = toms + D.convolve(toms, hall(), circular=True) * 0.35
    return cue_slot(out * 0.6 + toms * 1.25)


def pulse(act, G):
    """Palm-muted eighth chugs on each phrase's root (double-tracked), accented on the beat and resting where the riff
    rests, and the synth bass on the beats."""
    out = np.zeros((L, 2))
    low = np.zeros(L)
    rif = {sec: sounding(riff(act, sec)) for sec in ("A", "B")}
    for b0, r, sec in G.phrases:
        on = rif[sec]
        m = G.root + r
        if m < G.low:
            m += 12
        for st in range(0, 32, 2):
            if not on[st]:
                continue
            k = 2 if on[st + 1] else 1
            n = G.steps(k) - D.n_of(0.012)
            bar, s = b0 + st // 16, st % 16
            beat = s % 4 == 0
            var = 0 if beat else 1 + st // 4 % 2                    # the takes cycle with the beat
            D.place(out, guitar(m, n, True, var=var), G.pos(bar, s), 0.5 if beat else 0.36, wrap=True)
            if beat:                                                # the bass on the beat: the pulse's own downbeat
                k = int(np.argmin(np.append(on[st:st + 4], False)))
                D.place(low, bass(m, G.steps(k) - D.n_of(0.008)), G.pos(bar, s), 0.6, wrap=True)
    return cue_slot(out + D.pan(low, 0.0))


def drive(act, G):
    """The act's riff on each phrase's root (the guitar double-tracked), double-kick sixteenths, the snare on 2 and 4,
    a crash every four bars, a china on each phrase's second bar, and a tom fill closing every eight bars and each
    section."""
    gtr = np.zeros((L, 2))
    kit = np.zeros(L)
    rng = np.random.default_rng(act["seed"] + 7)
    rif = {sec: riff(act, sec) for sec in ("A", "B")}
    for b0, r, sec in G.phrases:
        for i, (st, k, shape, mute, vel) in enumerate(rif[sec]):
            notes = at_or_above([G.root + r + d for d in shape], G.low)
            n = G.steps(k) - D.n_of(0.01 if mute else 0.004)
            v = guitar(notes[0], n, mute, tuple(x - notes[0] for x in notes), var=i % 3)
            D.place(gtr, v, G.pos(b0 + st // 16, st % 16), 0.45 * vel * (0.85 if mute else 1.0), wrap=True)
    toms = [mtof(G.root + 24), mtof(G.root + 19), mtof(G.root + 14), mtof(G.root + 12)]
    for bar in range(G.bars):
        fill = bar % 8 == 7 or bar in (G.nA - 1, G.bars - 1)
        last = bar == G.bars - 1
        for s in range(16):
            v = (1.0 if s % 4 == 0 else (0.88 if s % 2 == 0 else 0.8)) + rng.normal(0, 0.03)
            D.place(kit, kick_metal(), G.pos(bar, s), 1.05 * v, wrap=True)
            if s in (4, 12) and not (fill and s == 12):
                D.place(kit, snare_metal(), G.pos(bar, s), 1.2, wrap=True)
            if fill and 12 <= s <= (14 if last else 15):
                D.place(kit, tom(toms[s - 12]), G.pos(bar, s), 0.75, wrap=True)
        if bar % 4 == 0:
            D.place(kit, crash(), G.pos(bar), 0.26, wrap=True)
        elif bar % 2 == 1 and not last:
            D.place(kit, china(), G.pos(bar), 0.22, wrap=True)
    kit = kit + D.convolve(kit, room(), circular=True) * 0.15
    return cue_slot(gtr.mean(axis=1) * 2 ** 0.5 + kit)


# the breakdown: per bar, on sixteenths: R an open chord ringing to the next hit, D a dissonant one, c a chug, . rest
BREAKS = ["R.....c.c...R...", "R...c.c.R.....c.", "R..c..R...D.....", "c.c.R.....c.c.R.", "R.......c.c.D...",
          "R..c..c.R..c..c.", "D.....R...c.c...", "R.....R.....c.c."]


def breakdown(act):
    """The boss's half-time breakdown: two bars of the cells above, seeded per act and section; the second bar of
    the B phrase ends on a rest."""
    rng = np.random.default_rng(act["seed"] * 10 + 7)
    out = {}
    for sec in ("A", "B"):
        a, b = rng.choice(len(BREAKS), 2, replace=False)
        cells = BREAKS[a] + BREAKS[b]
        out[sec] = cells[:31] + "."
    return out


def boss(act, G):
    """A half-time breakdown: open and dissonant chords and chugs on each phrase's root, the kick under every hit, the
    snare and a china on 3, a crash and an industrial clang opening every four bars; over it a lead synth line in the
    act's mode, in a dotted-eighth echo and the hall."""
    gtr = np.zeros((L, 2))
    kit = np.zeros((L, 2))
    cells = breakdown(act)
    for b0, r, sec in G.phrases:
        pat = cells[sec]
        hits = [i for i, c in enumerate(pat) if c != "."]
        for j, st in enumerate(hits):
            c = pat[st]
            nxt = hits[j + 1] if j + 1 < len(hits) else 32
            ring = c in "RD"
            k = nxt - st if ring else 1
            if ring and st == hits[-1]:
                k = min(k, 31 - st)
            shape = PC if c == "R" else ((0, 1, 7) if c == "D" else (0,))
            notes = at_or_above([G.root + r + d for d in shape], G.low)
            n = G.steps(k) - D.n_of(0.006)
            v = guitar(notes[0], n, c == "c", tuple(x - notes[0] for x in notes), var=j % 3)
            bar, s = b0 + st // 16, st % 16
            D.place(gtr, v, G.pos(bar, s), 0.42 if ring else 0.36, wrap=True)
            D.place(kit, D.pan(kick_metal(), 0.0), G.pos(bar, s), 1.3, wrap=True)
    for bar in range(G.bars):
        last = bar == G.bars - 1
        D.place(kit, D.pan(snare_metal(), 0.0), G.pos(bar, 8), 1.5, wrap=True)
        if not last:
            D.place(kit, D.pan(china(), 0.3), G.pos(bar, 8), 0.22, wrap=True)
        if bar % 4 == 0:
            D.place(kit, D.pan(crash(), -0.3), G.pos(bar), 0.26, wrap=True)
            D.place(kit, D.pan(clang(), 0.2), G.pos(bar), 0.3, wrap=True)
    kit = kit + D.convolve(kit, hall(), circular=True) * 0.12
    ld = np.zeros(L)
    prev = None
    for (st, k, m) in lead_line(act, G):
        n = G.steps(k)
        D.place(ld, lead(m, n, prev), G.pos(0, st), 0.42, wrap=True)
        prev = m
    lds = D.delay(ld, 0.75 * G.beat / SR, fb=0.32, taps=4, pingpong=True, circular=True, damp=2500)
    lds = lds + D.convolve(lds, hall(), circular=True) * 0.3
    return cue_slot(gtr + kit + lds)


RHYTHMS = [(8, 8, 12, 4), (12, 4, 8, 8), (4, 4, 8, 16), (6, 6, 4, 16), (16, 8, 4, 4), (8, 4, 4, 16)]
CADENCE = (16, 12, 4)


def lead_line(act, G):
    """The lead: (start step from the loop's top, sixteenths, midi). Per two-bar phrase a rhythm of long notes; the
    phrases go a, a, b, cadence (the cadence lands on the phrase root or its fifth). Strong notes (each phrase's first,
    and any on a bar line) are tones of the phrase root's chord in the mode; the rest move a step or two along the
    mode. Range: a tone under the key's upper octave up to two octaves over the key. The lead sits out each section's first phrase, and the loop's
    last phrase holds one bar and leaves the second empty (the wrap stays quiet under its echo)."""
    rng = np.random.default_rng(act["seed"] * 10 + 9)
    lo, hi = G.key + 10, G.key + 24
    out = []
    prev = G.key + 12
    for sec in ("A", "B"):
        scale = SCALES[act["modes"][0 if sec == "A" else 1]]
        ph = [p for p in G.phrases if p[2] == sec]
        ra, rb = rng.choice(len(RHYTHMS), 2, replace=False)
        for i, (b0, r, _) in enumerate(ph):
            if i == 0:
                continue
            role = (i - 1) % 4
            rhythm = CADENCE if role == 3 else RHYTHMS[ra if role < 2 else rb]
            if b0 == G.bars - 2:
                rhythm = (16,)
            pcs = [(G.key + x) % 12 for x in scale]
            third = 3 if (G.key + r + 3) % 12 in pcs else 4
            chord = [(G.key + r + x) % 12 for x in (0, third, 7)]
            st = 0
            for j, k in enumerate(rhythm):
                strong = j == 0 or st % 16 == 0
                if strong or (role == 3 and j == len(rhythm) - 1):
                    want = chord[:1] + chord[2:] if (role == 3 and j == len(rhythm) - 1) else chord
                    cands = [m for m in range(lo, hi + 1) if m % 12 in want]
                else:
                    cands = [m for m in range(lo, hi + 1) if m % 12 in pcs and 1 <= abs(m - prev) <= 4]
                if not cands:
                    cands = [m for m in range(lo, hi + 1) if m % 12 in pcs]
                d = np.array([abs(m - prev) for m in cands], dtype=float)
                w = np.exp(-d / 2.5) * (1.0 + 0.5 * (np.array(cands) < prev) * (role >= 2))
                m = cands[int(rng.choice(len(cands), p=w / w.sum()))]
                out.append((16 * b0 + st, k, m))
                prev = m
                st += k
    return out


def stinger(win):
    """The run's end: unchanged from 0.11.8 (rendered with --stingers only)."""
    n = D.n_of(4.5)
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
            v = _pad_voice("supersaw" if win else "saw", nt, m, seed=60 + i * 5 + j) * e[:, None]
            D.place(out, v, D.n_of(at), 0.22)
            if win:
                D.place(out, D.pan(_glass(nt + 12, D.n_of(0.8)), 0.4 if j % 2 else -0.4), D.n_of(at + 0.04 * j), 0.18)
    out = D.sweep(out, D.expo(1200 if win else 900, 5000 if win else 400, n), "lp")
    root = mtof(key - 24)
    sub = D.sine(root, n) * D.env(n, 0.01, 4.0, hold=0.5) * (0.5 if not win else 0.25)
    out += D.pan(sub, 0.0)
    D.place(out, D.pan(_boom(), 0.0), 0, 0.7)
    if win:
        D.place(out, D.pan(crash(), 0.0), D.n_of(1.65), 0.35)
    wetted = D.convolve(out, hall())[:n + D.n_of(1.5)]
    out = np.concatenate([out, np.zeros((D.n_of(1.5), 2))]) + wetted * 0.5
    fade = np.ones(out.shape[0])
    fade[-D.n_of(1.2):] = np.linspace(1, 0, D.n_of(1.2)) ** 2
    return out * fade[:, None]


def _pad_voice(kind, m, n, seed):
    f = mtof(m)
    rng = np.random.default_rng(seed)
    det = {"saw": [-7, 0, 7], "supersaw": [-17, -8, 0, 8, 17]}[kind]
    y = np.zeros((n, 2))
    for i, c in enumerate(det):
        ff = f * 2 ** (c / 1200) * (1 + 0.0015 * D.sine(0.2 + 0.07 * i, n, rng.uniform(0, 1)))
        v = D.saw(ff, n, rng.uniform(0, 1))
        p = (i / max(1, len(det) - 1)) * 1.4 - 0.7
        y += D.pan(v, p) / len(det)
    return y


def _glass(m, n):
    return D.fm(mtof(m), 3.5, 1.4 * np.exp(-np.arange(n) / (0.12 * SR)) + 0.15, n) * D.env(n, 0.002, 0.55) * 0.8


def _boom():
    n = D.n_of(0.45)
    body = D.sine(D.expo(150, 38, n), n) * D.env(n, 0.001, 0.5)
    click = D.filt(D.noise(n, 41), "bp", 1500, 6000) * D.env(n, 0.0002, 0.004)
    return D.soft(body * 1.3 + click * 0.25, 1.4)


# ----------------------------------------------------------------- mastering and files
STEMS = {"bed": bed, "pulse": pulse, "drive": drive, "boss": boss}
TARGET = {"bed": -20.0, "pulse": -22.0, "drive": -18.0, "boss": -19.5}      # integrated LUFS per stem
QUAL = {"bed": 0, "pulse": 0, "drive": 1, "boss": 0}                         # Vorbis quality (codec_sweep.py: the lowest that holds)
QUAL_ACT = {}                    # per act overrides, e.g. {4: {"bed": 1}}
MONO = {"drive"}
RATE = {"bed": 44100, "pulse": 44100, "drive": 44100, "boss": 44100}       # stem sample rate (circularly resampled)
# the files start this long before the first downbeat, in the riff's closing rest: the loop wraps through that breath
# and no attack falls on the Vorbis stream's first block (whose error at the very start would be a click)
PICKUP = 0.025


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
    if argv and argv[0] == "all":
        argv = [GAME_MUSIC] + argv[1:]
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
            stems[k] = np.roll(level(x, TARGET[k]), D.n_of(PICKUP), axis=0)
        # headroom in the game: the loudest mix the director asks for (all four at full: a boss up while a Lockdown
        # or Berserk forces the pulse and the drive), through the player's gain (MusicDirector.GAIN 0.5), stays
        # under -1 dBTP
        full = sum((s if s.ndim == 2 else np.stack([s, s], 1)) for s in stems.values()) * 0.5
        pk = M.true_peak_db(full)
        if pk > -1.0:
            g = 10 ** ((-1.0 - pk) / 20)
            stems = {k: v * g for k, v in stems.items()}
        info[ai] = {"name": act["name"], "bpm": act["bpm"], "bars": G.bars, "A_bars": G.nA}
        for k, x in stems.items():
            w = os.path.join(out, "%d_%s.wav" % (ai, k))
            write_stem(x, RATE[k], w)
            encode(w, os.path.join(out, "%d_%s.ogg" % (ai, k)), QUAL_ACT.get(ai, {}).get(k, QUAL[k]), k in MONO)
            if not keep_wav:
                os.remove(w)
        print("act", ai, act["name"], "rendered", flush=True)
        _cache.clear()
    if "--stingers" in argv:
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
    if os.path.abspath(out) != os.path.abspath(GAME_MUSIC):
        json.dump(info, open(os.path.join(out, "acts.json"), "w"), indent=1)


if __name__ == "__main__":
    main(sys.argv[1:])
