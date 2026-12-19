"""Offline synthesiser for Shardfall's sound effects (numpy only; no samples, no network).

    python3 tools/audio/synth_sfx.py <out dir> [--godot godot] [names...]

Each sound is built from FM, additive (inharmonic partials), subtractive (PolyBLEP saw/square through STFT filter
sweeps), filtered noise and crackle, with envelopes, pitch sweeps and a short convolution room. Families keep their
own band so a busy fight stays readable:
    fire      noise and roar, 150 Hz - 2 kHz          cold     glass and bells, 2.5 - 8 kHz
    lightning FM buzz and crackle, 1 - 6 kHz          chaos    detuned, wobbling, vowel-like, 250 - 1200 Hz
    physical  thumps and swooshes, 50 - 1500 Hz       danger   (boss telegraph, hurt) 2.5 - 5 kHz, where the music
                                                               is thinnest (synth_music keeps its pulse below 3 kHz)
Every sound is mono 44.1 kHz 16-bit, levelled to a target short-term loudness (a 400 ms BS.1770 window) and capped
at -1 dBFS. `hurt` layers a bright "sting" over the recorded ElevenLabs grunt (read from godot/audio/sfx/hurt.wav
via --godot; the original stays the source).
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dsp as D
import ameasure as M

SR = D.SR
N = D.n_of
ROOM = D.reverb_ir(0.6, 0.45, 3500.0, seed=11)
HALL = D.reverb_ir(1.6, 1.3, 2500.0, seed=12)


def wet(x, ir=ROOM, mix=0.18):
    y = D.convolve(x, ir)
    return np.concatenate([x, np.zeros(y.size - x.size)]) * (1 - mix * 0.5) + y * mix


def band_noise(n, lo, hi, seed, order=2):
    return D.filt(D.noise(n, seed), "bp", lo, hi, order=order)


# ----------------------------------------------------------------- weapons (fire)
def w_lance():          # Storm Lance: a heavy lightning bolt; rising FM buzz, a crack, a short zzt
    n = N(0.42)
    f = D.expo(240, 900, n)
    buzz = D.fm(f, 1.41, D.lin(7, 1.5, n), n) * D.env(n, 0.004, 0.32)
    buzz = D.filt(buzz, "bp", 700, 4500)
    crack = band_noise(n, 2500, 9000, 1) * D.env(n, 0.0005, 0.03)
    zzt = D.square(D.lin(130, 90, n), n, pw=0.3) * D.env(n, 0.01, 0.25) * 0.25
    return buzz + crack * 0.9 + D.filt(zzt, "lp", 1800)


def w_arc():            # Chain Arc: a fast, high crackling leap
    n = N(0.3)
    cr = D.filt(D.crackle(n, 260, seed=2, dec=0.0012), "bp", 2000, 7000) * D.env(n, 0.001, 0.26)
    zap = D.fm(D.expo(1900, 1300, n), 2.71, D.lin(5, 0.5, n), n) * D.env(n, 0.001, 0.12) * 0.5
    return cr * 1.4 + D.filt(zap, "hp", 900)


def w_wisp():           # Grave Wisps: a ghostly detuned whisper with a falling vowel
    n = N(0.5)
    vib = 1 + 0.012 * np.sin(2 * np.pi * 6.5 * np.arange(n) / SR)
    tone = sum(D.sine(f * vib, n) for f in (330, 333.5, 495)) / 3
    tone *= D.env(n, 0.05, 0.42)
    breath = D.sweep(D.noise(n, 3), D.expo(1100, 420, n), "bp", width=1.35) * D.env(n, 0.03, 0.38)
    return wet(tone * 0.7 + breath * 1.6, mix=0.3)


def w_glaive():         # Frost Glaive: a spinning throw; fluttering whoosh and a cold metallic ring
    n = N(0.45)
    t = np.arange(n) / SR
    c = 900 * (1 + 2.2 * np.sin(np.pi * np.minimum(t / 0.3, 1.0)))
    whoosh = D.sweep(D.noise(n, 4), c, "bp", width=1.5) * D.env(n, 0.06, 0.38) * (0.65 + 0.35 * np.sin(2 * np.pi * 22 * t))
    ring = D.partials([1870, 2953, 4120, 5310], [0.5, 0.35, 0.25, 0.15], [0.35, 0.28, 0.2, 0.15], n) * D.env(n, 0.002, 1.0)
    return whoosh * 1.3 + ring * 0.45


def w_mine():           # Ember Mines: a dropped iron thunk, a fizz and an arming blip
    n = N(0.26)
    thunk = D.sine(D.expo(150, 70, n), n) * D.env(n, 0.001, 0.07)
    click = band_noise(n, 1500, 6000, 5) * D.env(n, 0.0003, 0.008)
    fizz = band_noise(n, 2200, 5500, 6) * D.env(n, 0.01, 0.16) * 0.12
    blip = np.zeros(n)
    m = N(0.035)
    D.place(blip, D.tri(1250, m) * D.env(m, 0.002, 0.03), N(0.13))
    return thunk + click * 0.5 + fizz + blip * 0.3


def mine_pop():         # an Ember Mine bursting: a tight pop with a crackle, brighter and shorter than an explosion
    n = N(0.5)
    thump = D.sine(D.expo(190, 55, n), n) * D.env(n, 0.001, 0.14)
    burst = D.sweep(D.noise(n, 7), D.expo(3500, 500, n), "lp") * D.env(n, 0.001, 0.22)
    cr = D.filt(D.crackle(n, 150, seed=8, dec=0.0015), "bp", 1200, 5000) * D.env(n, 0.02, 0.45) * 0.9
    sizzle = band_noise(n, 2500, 6000, 36) * D.env(n, 0.03, 0.35) * 0.25
    return thump * 0.9 + burst + cr + sizzle


def w_cleave():         # Reaper's Cleave: a broad blade sweep with a low whum
    n = N(0.38)
    t = np.arange(n) / SR
    c = 700 * (1 + 4.5 * np.sin(np.pi * np.minimum(t / 0.3, 1.0)))
    sw = D.sweep(D.noise(n, 9), c, "bp", width=1.5) * D.env(n, 0.11, 0.26, hold=0.03)
    whum = D.sine(D.lin(110, 75, n), n) * D.env(n, 0.06, 0.25) * 0.6
    shing = D.partials([2210, 3170, 4430], [0.5, 0.35, 0.2], [0.3, 0.22, 0.15], n) * np.clip((t - 0.08) / 0.04, 0, 1)
    swish = band_noise(n, 3000, 7500, 35) * D.env(n, 0.07, 0.2, hold=0.02)
    return sw * 1.2 + whum * 0.5 + shing * 0.5 + swish * 0.8


def w_totem():          # Rime Totem: a crystalline ping
    n = N(0.22)
    ping = D.fm(2600, 2.0, D.lin(1.5, 0.1, n), n) * D.env(n, 0.001, 0.17)
    tick = band_noise(n, 5000, 12000, 10) * D.env(n, 0.0003, 0.006)
    return D.filt(ping * 0.7 + tick * 0.4, "lp", 9000, order=3)


def meteor():           # Meteor landing: a heavy boom, roaring debris and embers
    n = N(1.0)
    boom = D.sine(D.expo(75, 32, n), n) * D.env(n, 0.002, 0.55)
    roar = D.sweep(D.noise(n, 11), D.expo(1600, 220, n), "lp", q=0.6) * D.env(n, 0.003, 0.7)
    cr = D.filt(D.crackle(n, 60, seed=12, dec=0.002), "bp", 800, 5000) * D.env(n, 0.05, 0.9) * 0.5
    return wet(D.soft(boom * 1.2 + roar * 1.1, 1.6) + cr, HALL, 0.15)


# ----------------------------------------------------------------- element hits (quiet, frequent)
def hit_fire():
    n = N(0.11)
    return band_noise(n, 300, 1800, 13) * D.env(n, 0.002, 0.08) + D.filt(D.crackle(n, 120, 14, 0.001), "bp", 1200, 3500) * 0.3


def hit_cold():
    n = N(0.1)
    return D.partials([3200, 4710, 6150], [0.6, 0.35, 0.2], [0.08, 0.06, 0.04], n) + band_noise(n, 6000, 14000, 15) * D.env(n, 0.0002, 0.01) * 0.5


def hit_light():
    n = N(0.08)
    return D.filt(D.fm(1200, 1.5, 4.0, n), "hp", 600) * D.env(n, 0.0005, 0.05) * 0.7 + D.filt(D.crackle(n, 300, 16, 0.0008), "bp", 2500, 6500) * 0.6


def hit_chaos():
    n = N(0.12)
    plip = D.sine(D.expo(430, 250, n), n) * D.env(n, 0.002, 0.09)
    gloop = D.sweep(D.noise(n, 17), D.expo(800, 450, n), "bp", width=1.25) * D.env(n, 0.002, 0.08)
    return plip + gloop * 1.2


# ----------------------------------------------------------------- reactions (one voice each)
def r_combust():        # Toxic Combustion: a bubbling gassy whump
    n = N(0.65)
    rng = np.random.default_rng(18)
    whump = D.sine(D.expo(95, 45, n), n) * D.env(n, 0.003, 0.35)
    swell = D.sweep(D.noise(n, 19), D.expo(2200, 400, n), "lp") * D.env(n, 0.01, 0.4)
    bub = np.zeros(n)
    for k in range(14):
        m = N(rng.uniform(0.02, 0.05))
        f0 = rng.uniform(220, 650)
        D.place(bub, D.sine(D.expo(f0, f0 * 1.8, m), m) * D.env(m, 0.002, m / SR), N(rng.uniform(0.04, 0.5)), rng.uniform(0.2, 0.5))
    return whump + swell * 0.8 + bub * 0.8


def r_supercon():       # Superconduct: a falling glassy-electric zap
    n = N(0.55)
    z = D.fm(D.expo(3000, 700, n), 1.99, D.lin(5, 1, n), n) * D.env(n, 0.002, 0.42)
    sh = D.partials([2890, 3770, 5120, 6630], [0.4, 0.3, 0.25, 0.2], [0.5, 0.4, 0.3, 0.25], n) * 0.6
    return D.filt(wet(z * 0.7 + sh, mix=0.25), "lp", 7000, order=3)


def r_overload():       # Overload: an electric blast that throws foes back
    n = N(0.7)
    crack = band_noise(n, 1500, 10000, 20) * D.env(n, 0.0005, 0.06)
    thump = D.sine(D.expo(110, 45, n), n) * D.env(n, 0.001, 0.3)
    buzz = D.soft(D.fm(D.expo(160, 90, n), 1.5, D.lin(8, 2, n), n), 2.5) * D.env(n, 0.002, 0.45)
    return wet(crack * 1.1 + thump * 1.1 + D.filt(buzz, "lp", 3000) * 0.55, mix=0.2)


def r_hemoarc():        # Hemorrhagic Arc: a wet electric snap
    n = N(0.48)
    cr = D.filt(D.crackle(n, 200, 21, 0.0015), "bp", 1500, 6000) * D.env(n, 0.001, 0.35)
    sq = D.sine(D.expo(320, 110, n), n) * D.env(n, 0.002, 0.18)
    wetn = D.sweep(D.noise(n, 22), D.expo(1400, 300, n), "bp", width=1.3) * D.env(n, 0.003, 0.2)
    return cr * 1.3 + sq * 0.8 + wetn


def r_septic():         # Septic Wound: an acid sizzle over a wet squelch
    n = N(0.55)
    t = np.arange(n) / SR
    sizzle = band_noise(n, 1600, 4200, 23) * (0.6 + 0.4 * np.sin(2 * np.pi * 31 * t)) * D.env(n, 0.02, 0.5)
    squelch = D.sweep(D.noise(n, 24), D.expo(600, 180, n), "bp", width=1.3, q=1.0) * D.env(n, 0.003, 0.22)
    return sizzle * 0.7 + squelch * 1.4


def r_frostbite():      # Frostbite: ice cracking shut around the wound
    n = N(0.55)
    grains = D.filt(D.crackle(n, 140, 25, 0.0009), "hp", 3500) * D.env(n, 0.001, 0.45)
    crunch = D.sweep(D.noise(n, 26), D.expo(2500, 500, n), "lp") * D.env(n, 0.001, 0.12)
    thud = D.sine(D.expo(140, 70, n), n) * D.env(n, 0.001, 0.12) * 0.7
    glass = D.partials([2350, 3410, 4880], [0.3, 0.2, 0.15], [0.45, 0.3, 0.2], n) * 0.6
    return grains * 1.5 + crunch + thud + glass


# ----------------------------------------------------------------- deaths
def kill_big():         # a brute or charger falling: a heavy crunch, lower than the small kill
    n = N(0.42)
    thump = D.sine(D.expo(120, 45, n), n) * D.env(n, 0.001, 0.22)
    crunch = D.sweep(D.noise(n, 27), D.expo(1800, 350, n), "lp") * D.env(n, 0.001, 0.16)
    bone = band_noise(n, 1200, 4000, 28) * D.env(n, 0.0005, 0.02)
    return D.soft(thump * 1.2 + crunch + bone * 0.6, 1.4)


def kill_elite():       # an elite shattering: a thump, a burst of glass, a shimmer
    n = N(1.0)
    rng = np.random.default_rng(29)
    thump = D.sine(D.expo(100, 40, n), n) * D.env(n, 0.001, 0.3)
    burst = D.sweep(D.noise(n, 30), D.expo(5000, 700, n), "lp") * D.env(n, 0.001, 0.2)
    glass = np.zeros(n)
    for k in range(22):
        m = N(0.12)
        fs = rng.uniform(2200, 7500)
        D.place(glass, D.partials([fs, fs * 1.47, fs * 2.13], [0.5, 0.3, 0.2], [0.1, 0.08, 0.06], m), N(rng.uniform(0.0, 0.3)), rng.uniform(0.15, 0.4))
    shim = D.partials([1318.5, 1975.5, 2637, 3951], [0.3, 0.25, 0.2, 0.12], [0.9, 0.8, 0.6, 0.5], n) * D.env(n, 0.08, 1.0) * 0.4
    return wet(thump * 1.1 + burst * 0.9 + glass + shim, HALL, 0.2)


def execute():          # an execution (Fury): a struck blow that lands hard. A deep sub punch under a metal slam, a bone crack
    n = N(0.9)                                     # on top, then a low iron ring dying in the room; heavier than kill_elite
    rng = np.random.default_rng(39)
    sub = D.sine(D.expo(85, 32, n), n) * D.env(n, 0.001, 0.38)
    body = D.soft(D.sweep(D.noise(n, 40), D.expo(2400, 160, n), "lp", q=0.9) * D.env(n, 0.001, 0.18), 2.2)
    crack = band_noise(n, 1500, 5200, 41) * D.env(n, 0.0003, 0.012)
    splint = np.zeros(n)
    for k in range(5):
        m = N(0.03)
        D.place(splint, band_noise(m, 1800, 6000, 42 + k) * D.env(m, 0.0002, 0.008), N(rng.uniform(0.004, 0.03)), rng.uniform(0.3, 0.6))
    ring = D.partials([196.0, 293.7, 415.3, 587.3], [0.4, 0.25, 0.18, 0.1], [0.7, 0.5, 0.35, 0.25], n) * 0.45
    return wet(sub * 1.3 + body * 0.9 + crack * 0.8 + splint + ring, ROOM, 0.22)


def boss_die():         # a boss falling: a descending roar, a blast, then a long shimmering release
    n = N(2.4)
    t = np.arange(n) / SR
    roar = D.saw(D.expo(95, 28, n), n) + D.saw(D.expo(96.5, 28.4, n), n)
    roar = D.soft(D.sweep(roar, D.expo(2200, 160, n), "lp", q=0.8), 2.0) * D.env(n, 0.02, 1.6)
    blast = D.sweep(D.noise(n, 31), D.expo(3000, 150, n), "lp") * D.env(n, 0.002, 1.1)
    sub = D.sine(D.expo(60, 25, n), n) * D.env(n, 0.003, 1.2)
    rise = D.partials([523.25, 783.99, 1046.5, 1567.98, 2093.0], [0.3, 0.25, 0.25, 0.18, 0.12], [3, 3, 2.5, 2, 1.5], n)
    rise *= np.clip((t - 0.5) / 0.9, 0, 1) ** 2 * D.env(n, 0.01, 2.4, hold=0.6) * 1.0
    return wet(roar * 0.6 + blast * 0.9 + sub * 0.9 + rise, HALL, 0.3)


# ----------------------------------------------------------------- pickups
def pick_currency():    # a currency orb: two glassy FM tones a fifth apart (coins clink; orbs ring)
    n = N(0.42)
    a = D.fm(1568, 2.0, D.lin(1.5, 0.3, n), n) * D.env(n, 0.002, 0.3)
    b = np.zeros(n)
    m = n - N(0.05)
    D.place(b, D.fm(2349, 2.0, D.lin(1.2, 0.2, m), m) * D.env(m, 0.002, 0.3), N(0.05))
    return wet(a * 0.6 + b * 0.5, mix=0.2)


def pick_power():       # a power-up: a rising detuned saw under an opening filter, with sparkle
    n = N(0.6)
    f = D.expo(260, 1040, n)
    s = (D.saw(f, n) + D.saw(f * 1.006, n) + D.saw(f * 0.5, n) * 0.5) / 2.5
    s = D.sweep(s, D.expo(600, 7000, n), "lp", q=1.2) * D.env(n, 0.01, 0.55, hold=0.15)
    sp = D.filt(D.crackle(n, 70, 32, 0.002), "hp", 5000) * np.linspace(0, 1, n) * 0.5
    return wet(s + sp, mix=0.25)


# ----------------------------------------------------------------- critical cues
def tele_boss():        # a boss winding up: a sharp tritone stab and a rising scrape, in the 2.5-5 kHz gap
    n = N(0.75)
    t = np.arange(n) / SR
    stab = (D.square(1480, n, pw=0.4) + D.square(2093, n, pw=0.4) * 0.8) / 1.8
    stab = D.filt(stab, "bp", 1300, 5200) * D.env(n, 0.001, 0.35)
    scrape = D.sweep(D.noise(n, 33), D.expo(2400, 4600, n), "bp", width=1.25, q=1.5) * np.clip(t / 0.5, 0, 1) * D.env(n, 0.002, 0.75, hold=0.4)
    thud = D.sine(D.expo(90, 55, n), n) * D.env(n, 0.001, 0.15) * 0.5
    return wet(stab + scrape * 0.9 + thud, mix=0.15)


def tele_mortar():      # a Mortar lobbing a shell: a thin sine falling 4.2 to 2.6 kHz, with a slight vibrato
    n = N(0.8)
    t = np.arange(n) / SR
    f = D.expo(4200, 2600, n) * (1 + 0.012 * np.sin(2 * np.pi * 9.0 * t))
    s = D.sine(f, n) * D.env(n, 0.004, 0.8, hold=0.25)
    return wet(s, mix=0.12)


def tele_firebrand():   # a Firebrand lighting its charge: a band-passed noise click, then a noise sweep 1.5 to 4 kHz
    n = N(0.52)
    click = band_noise(n, 3000, 5000, 41) * D.env(n, 0.0005, 0.04)
    m = n - N(0.05)
    sw = D.sweep(D.noise(m, 42), D.expo(1500, 4000, m), "bp", width=0.6, q=3.0)
    sw = D.filt(sw, "hp", 2300, order=3) * np.linspace(0.2, 1, m) ** 2 * D.env(m, 0.01, 0.4, hold=0.2)
    y = click * 1.6
    D.place(y, sw, N(0.05))
    return wet(y, mix=0.1)


def tele_hunter():      # a Hunter pack closing in: a rising two-note saw with a 2.5-4 kHz formant
    n = N(0.76)
    t = np.arange(n) / SR
    f = np.where(t < 0.4, 440.0, 587.33) * (1 + 0.006 * np.sin(2 * np.pi * 6.0 * t))
    v = D.saw(f, n) + D.saw(f * 1.004, n) * 0.6
    v = D.filt(v, "bp", 700, 6500)
    v = D.filt(D.filt(v, "peak", 3200, q=2.5), "peak", 3200, q=2.5)
    v = D.filt(v, "hp", 1800)
    gate = np.where(t < 0.4, D.env(n, 0.01, 0.4, hold=0.15), 0.0)
    gate2 = np.zeros(n)
    k = N(0.4)
    gate2[k:] = D.env(n - k, 0.01, 0.55, hold=0.25)
    return wet(v * (gate + gate2), mix=0.14)


def tele_seal():        # a rift seal about to bite: bright inharmonic partials falling 4.5 to 3 kHz over a speeding ratchet
    n = N(1.08)
    t = np.arange(n) / SR
    bend = D.expo(4500, 3000, n) / 4500
    y = np.zeros(n)
    for fr, a in [(1.0, 1.0), (1.37, 0.7), (1.93, 0.45), (2.41, 0.3)]:
        f = 4500 * fr * bend
        y = y + D.sine(np.minimum(f, 9000), n) * a
    y = y / 2.4 * D.env(n, 0.005, 1.08, hold=0.8)
    rate = 6 + 14 * t / 1.08
    ph = np.cumsum(rate) / SR
    tick = (ph % 1.0) < 0.2
    gate = D.filt(tick.astype(float), "lp", 900, order=1)
    gate = gate / max(gate.max(), 1e-9)
    clicks = band_noise(n, 2800, 5500, 43) * gate
    return wet(y * (0.35 + 0.65 * gate) * 0.7 + clicks * 0.5, mix=0.12)


def lockdown():         # the ring closing: a 60-120 Hz thump under a 2.5-5 kHz crystal rise
    n = N(0.88)
    t = np.arange(n) / SR
    thump = D.sine(D.expo(120, 60, n), n) * D.env(n, 0.002, 0.28) * 0.9
    f = D.expo(2500, 5000, n)
    cr = D.sine(f, n) + D.sine(f * 1.5, n) * 0.5 + D.sine(f * 0.8, n) * 0.4
    cr = cr * np.clip(t / 0.55, 0, 1) ** 1.5 * D.env(n, 0.02, 0.88, hold=0.6) * 0.5
    return wet(thump + cr, mix=0.14)


def tele_exile():       # a rogue exile winding up: three quick rising ticks (a countdown), then a bright struck ring
    n = N(0.62)
    y = np.zeros(n)
    for at, f in [(0.0, 2900.0), (0.085, 3300.0), (0.17, 3750.0)]:
        m = N(0.05)
        D.place(y, D.partials([f, f * 1.52], [0.6, 0.3], [0.045, 0.03], m) * np.minimum(1, np.arange(m) / 20.0), N(at), 0.8)
    m = n - N(0.255)
    ring = D.fm(D.expo(4300, 3100, m), 1.41, D.lin(1.3, 0.2, m), m) * D.env(m, 0.001, 0.32)
    D.place(y, ring, N(0.255), 0.75)
    th = D.sine(D.expo(130, 65, m), m) * D.env(m, 0.001, 0.1) * 0.5
    D.place(y, th, N(0.255))
    return wet(y, mix=0.15)


def tele_herald():      # the Shard Herald drawing breath to sing: a glassy vowel rising a minor third, shards over it
    n = N(0.95)
    t = np.arange(n) / SR
    f = 622.25 * 2 ** (3 / 12 * np.clip((t - 0.12) / 0.38, 0, 1))
    vib = 1 + 0.011 * np.sin(2 * np.pi * 6.0 * t) * np.clip(t / 0.3, 0, 1)
    v = D.saw(f * vib, n) + D.saw(f * 1.5 * vib, n, 0.3) * 0.45
    v = D.filt(D.filt(v, "peak", 950, q=4.0), "peak", 2900, q=3.0)
    v = D.filt(v, "lp", 5200, order=3) * D.adsr(n, 0.1, 0.3, 0.8, 0.22, 0.7)
    rng = np.random.default_rng(38)
    sh = np.zeros(n)
    for k in range(12):
        m = N(0.09)
        fs = rng.uniform(3000, 6200)
        D.place(sh, D.partials([fs, fs * 1.43], [0.5, 0.3], [0.08, 0.05], m), N(rng.uniform(0.3, 0.75)), rng.uniform(0.2, 0.45))
    return wet(v * 0.5 + sh, HALL, 0.22)


def hurt_layer(godot):  # the recorded grunt (kept) plus a bright sting so the hit cuts above the music's body
    src = os.path.join(godot, "audio", "sfx", "hurt.wav") if godot else ""
    base = M.load(src, mono=True).astype(float) if src and os.path.exists(src) else np.zeros(N(0.4))
    n = max(base.size, N(0.4))
    sting = D.soft(band_noise(n, 2500, 5500, 34) * D.env(n, 0.0005, 0.05), 2.0)
    drop = D.filt(D.square(D.expo(950, 320, n), n, pw=0.35), "bp", 700, 4500) * D.env(n, 0.001, 0.07)
    return D.fit(base, n) + (sting * 0.35 + drop * 0.18) * np.abs(base).max() / 0.6


# name: (builder, target short-term LUFS)
SOUNDS = {
    "w_lance": (w_lance, -23.0), "w_arc": (w_arc, -24.0), "w_wisp": (w_wisp, -27.0), "w_glaive": (w_glaive, -26.0),
    "w_mine": (w_mine, -28.0), "mine_pop": (mine_pop, -23.0), "w_cleave": (w_cleave, -24.0), "w_totem": (w_totem, -28.0),
    "meteor": (meteor, -19.0),
    "hit_fire": (hit_fire, -30.0), "hit_cold": (hit_cold, -31.0), "hit_light": (hit_light, -30.0), "hit_chaos": (hit_chaos, -30.0),
    "r_combust": (r_combust, -21.0), "r_supercon": (r_supercon, -21.0), "r_overload": (r_overload, -19.0),
    "r_hemoarc": (r_hemoarc, -21.0), "r_septic": (r_septic, -21.0), "r_frostbite": (r_frostbite, -21.0),
    "kill_big": (kill_big, -20.0), "kill_elite": (kill_elite, -17.0), "execute": (execute, -16.0), "boss_die": (boss_die, -12.0),
    "pick_currency": (pick_currency, -25.0), "pick_power": (pick_power, -20.0),
    "tele_boss": (tele_boss, -15.0), "tele_mortar": (tele_mortar, -17.0), "tele_firebrand": (tele_firebrand, -18.0),
    "tele_hunter": (tele_hunter, -16.0), "tele_seal": (tele_seal, -16.0), "lockdown": (lockdown, -15.0), "tele_exile": (tele_exile, -16.0), "tele_herald": (tele_herald, -15.0),
    "hurt": (None, -18.0),
}


def limit(x, thr=0.891):
    """Peak limiter: a 3 ms running max of |x|, the gain that keeps it under thr, smoothed zero-phase (a lookahead)."""
    w = N(0.0015)
    a = np.pad(np.abs(x), (w, w), mode="edge")
    env = np.lib.stride_tricks.sliding_window_view(a, 2 * w + 1).max(axis=1)
    g = np.minimum(1.0, thr / np.maximum(env, 1e-9))
    g = np.minimum(g, D.filt(g, "lp", 60.0, order=1) + 0.0)
    return np.tanh(x * g / thr) * thr


def trim(x, floor_db=-58.0):
    """Drop the silent tail (a reverb's last 1-2 s sit below -58 dB of the peak)."""
    a = np.abs(x)
    lim = a.max() * 10 ** (floor_db / 20)
    k = np.nonzero(a > lim)[0]
    end = min(x.size, (k[-1] if k.size else x.size) + N(0.02))
    return D.fade_tail(x[:end], 0.02)


def level(x, target, max_gr_db=9.0):
    """Gain to the target short-term loudness; transients over -1 dBFS go through the limiter (at most max_gr_db of
    gain reduction, then the level gives instead)."""
    x = trim(D.fade_tail(np.asarray(x, dtype=float), 0.015))
    x = x / max(np.abs(x).max(), 1e-9) * 0.5
    y = x
    for _ in range(4):
        g = 10 ** ((target - M.lufs(y.astype(np.float32))) / 20)
        y = y * g
        if np.abs(y).max() <= 0.891:
            break
        cap = 0.891 * 10 ** (max_gr_db / 20)
        if np.abs(y).max() > cap:
            y = y * cap / np.abs(y).max()
        y = limit(y)
    if np.abs(y).max() > 0.891:
        y = y * 0.891 / np.abs(y).max()
    return y


def main(argv):
    out = argv[0]
    godot = None
    if "--godot" in argv:
        godot = argv[argv.index("--godot") + 1]
    names = [a for a in argv[1:] if a in SOUNDS] or list(SOUNDS)
    os.makedirs(out, exist_ok=True)
    for k in names:
        fn, tgt = SOUNDS[k]
        x = hurt_layer(godot) if k == "hurt" else fn()
        y = level(x, tgt)
        D.write_wav(os.path.join(out, k + ".wav"), y)
        print("%-14s %.2fs  lufs %.1f  peak %.1f dBFS" % (k, y.size / SR, M.lufs(y.astype(np.float32)), 20 * np.log10(np.abs(y).max())))


if __name__ == "__main__":
    main(sys.argv[1:])
