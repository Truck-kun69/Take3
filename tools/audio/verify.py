"""Objective checks of the rendered score and effects (nobody can listen here).
    python3 verify.py <music dir> <sfx dir> <old godot dir> <out json>
Music: decoded length (frames), LUFS and true peak per stem and per director mix, spectral centroid and band shares,
loop seam (sample step and spectral flux across the wrap, against the stem's own medians), A vs B section distance.
Masking: each danger cue against the in-run mix at its in-game level, per 1/3 octave.
Effects: MFCC distance between the events that used to share one sound (as the game played them: the old file at its
pitch_scale) and the new distinct sounds.
"""
import glob, json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ameasure as M
import dsp as D

MUS, SFX, OLD, OUT = sys.argv[1:5]
SR = 44100
L = 64 * SR
res = {"music": {}, "mix": {}, "mask": {}, "sfx": {}, "pairs": {}}
EDGES = [(25 * 2 ** (i / 3), 25 * 2 ** ((i + 1) / 3)) for i in range(28)]
# the director's layer volumes (music_director.gd targets) and the player gain
GAIN = 0.5
STATES = {"calm": [1.5, 0, 0, 0, 20000], "run_quiet": [1, 0.85, 0.25, 0, 20000], "run_press": [1, 0.85, 1, 0, 20000],
          "boss": [1, 0.55, 1, 1, 20000], "low_life": [1.15, 0.12, 0.2, 0, 700]}


def third_oct(x):
    f, P = M.spectrum(x)
    return np.array([10 * np.log10(max(P[(f >= lo) & (f < hi)].sum(), 1e-12)) for lo, hi in EDGES])


for act in range(5):
    st = {}
    for k in ("bed", "pulse", "drive", "boss"):
        p = os.path.join(MUS, "%d_%s.ogg" % (act, k))
        if not os.path.exists(p):
            continue
        x = M.load(p)
        st[k] = x
        step, med, p999 = M.seam(x)
        h = x.shape[0] // 2
        # A vs B: the first and second halves are not the sections exactly, but each half is mostly one section
        Gb = {0: 12, 1: 16, 2: 16, 3: 16, 4: 24}[act] / {0: 24, 1: 28, 2: 32, 3: 36, 4: 40}[act]
        a_ = x[:int(x.shape[0] * Gb)]
        b_ = x[int(x.shape[0] * Gb):]
        res["music"]["%d_%s" % (act, k)] = {
            "frames": int(x.shape[0]), "exact_64s": bool(x.shape[0] == L), "kb": round(os.path.getsize(p) / 1024),
            "lufs": round(M.lufs(x), 1), "tp": round(M.true_peak_db(x), 1), "centroid": round(M.centroid(x)),
            "bands": {b: round(v, 3) for b, v in M.bands(x).items()},
            "seam_step": round(step, 4), "median_step": round(med, 4), "p99.9_step": round(p999, 4),
            "seam_flux_x": round(M.seam_spectral(x), 2),
            "A_vs_B_mfcc": round(M.mfcc_dist(M.mfcc(a_), M.mfcc(b_)), 1)}
        bar = 4 * SR * 60.0 / [90, 105, 120, 135, 150][act]
        sg, fg = M.seam_vs_grid(x, bar)
        res["music"]["%d_%s" % (act, k)]["seam_step_vs_downbeats"] = round(sg, 2)
        res["music"]["%d_%s" % (act, k)]["seam_flux_vs_downbeats"] = round(fg, 2)
    if len(st) < 4:
        continue
    n = min(v.shape[0] for v in st.values())
    for name, (vb, vp, vd, vs, lp) in STATES.items():
        mix = (st["bed"][:n] * vb + st["pulse"][:n] * vp + st["drive"][:n] * vd + st["boss"][:n] * vs)
        if lp < 20000:
            mix = D.filt(mix, "lp", lp, order=2, circular=True)       # AudioEffectLowPassFilter at 12 dB/oct
        mix = mix * GAIN
        res["mix"]["%d_%s" % (act, name)] = {"lufs_in_game": round(M.lufs(mix), 1), "tp_in_game": round(M.true_peak_db(mix), 1),
                                             "centroid": round(M.centroid(mix))}
        if name == "run_press":
            mdb = third_oct(mix)
            busiest = int(np.argmax(mdb))
            res["mix"]["%d_%s" % (act, name)]["busiest_band_hz"] = round(float(np.sqrt(EDGES[busiest][0] * EDGES[busiest][1])))
            for cue in ("tele_boss", "hurt", "boss", "level", "kill_elite"):
                cp = os.path.join(SFX, cue + ".wav")
                if not os.path.exists(cp):
                    cp = os.path.join(OLD, "audio", "sfx", cue + ".wav")
                c = M.load(cp, mono=True)
                e = [np.sum(c[s:s + 4096] ** 2) for s in range(0, max(1, c.size - 4096), 512)]
                s0 = int(np.argmax(e)) * 512
                cdb = third_oct(c[s0:s0 + 4096])
                # the music's level over the same 4096-frame window, averaged: spectrum() averages frames
                w = 10 ** (cdb / 10); w /= w.sum()
                snr = cdb - mdb
                pb = int(np.argmax(cdb))
                res["mask"].setdefault(cue, {})[str(act)] = {"cue_peak_hz": round(float(np.sqrt(EDGES[pb][0] * EDGES[pb][1]))),
                                                             "snr_peak_band_db": round(float(snr[pb]), 1),
                                                             "masked_share": round(float(w[snr < 0].sum()), 3)}

# ----------------------------------------------------------------- effects: shared before, distinct after
def load_old(name, pitch=1.0, gain=1.0):
    x = M.load(os.path.join(OLD, "audio", "sfx", name + ".wav"), mono=True).astype(float)
    if pitch != 1.0:                                   # what pitch_scale does: resample (shorter and higher)
        idx = np.arange(0, x.size - 1, pitch)
        x = np.interp(idx, np.arange(x.size), x)
    return x * gain


def mix_(*xs):
    n = max(x.size for x in xs)
    return sum(np.pad(x, (0, n - x.size)) for x in xs)


def new(name):
    p = os.path.join(SFX, name + ".wav")
    return M.load(p, mono=True).astype(float) if os.path.exists(p) else load_old(name)


OLD_EVENTS = {       # event: what the game played before (old file, pitch, gain)
    "bolt_fire": lambda: mix_(load_old("shoot"), load_old("ice", 1.0, 0.5)),
    "lance_fire": lambda: mix_(load_old("shoot", 0.7), load_old("thunder", 1.6, 0.35)),
    "wisp_fire": lambda: load_old("shoot", 1.5, 0.5),
    "arc_fire": lambda: load_old("thunder", 1.8, 0.4),
    "storm_fire": lambda: load_old("thunder"),
    "glaive_fire": lambda: load_old("roll", 1.3, 0.7),
    "dodge_roll": lambda: load_old("roll"),
    "cleave_fire": lambda: load_old("impact", 0.7, 0.9),
    "blade_hit": lambda: load_old("impact", 1.0, 0.55),
    "totem_fire": lambda: load_old("ice", 0.8, 0.7),
    "meteor_land": lambda: load_old("explode"),
    "mine_burst": lambda: load_old("explode"),
    "elite_death": lambda: mix_(load_old("explode"), load_old("kill")),
    "poison_blast": lambda: load_old("explode"),
    "small_death": lambda: load_old("kill"),
    "big_death": lambda: load_old("kill"),
    "gold_pickup": lambda: load_old("coin"),
    "currency_pickup": lambda: load_old("coin"),
    "boss_arrival": lambda: load_old("boss"),
    "boss_telegraph": lambda: load_old("boss"),
}
NEW_EVENTS = {
    "bolt_fire": lambda: mix_(load_old("shoot"), load_old("ice", 1.0, 0.5)),
    "lance_fire": lambda: new("w_lance"), "wisp_fire": lambda: new("w_wisp"), "arc_fire": lambda: new("w_arc"),
    "storm_fire": lambda: load_old("thunder"), "glaive_fire": lambda: new("w_glaive"), "dodge_roll": lambda: load_old("roll"),
    "cleave_fire": lambda: new("w_cleave"), "blade_hit": lambda: load_old("impact", 1.0, 0.55), "totem_fire": lambda: new("w_totem"),
    "meteor_land": lambda: new("meteor"), "mine_burst": lambda: new("mine_pop"), "elite_death": lambda: new("kill_elite"),
    "poison_blast": lambda: load_old("explode"), "small_death": lambda: load_old("kill"), "big_death": lambda: new("kill_big"),
    "gold_pickup": lambda: load_old("coin"), "currency_pickup": lambda: new("pick_currency"),
    "boss_arrival": lambda: load_old("boss"), "boss_telegraph": lambda: new("tele_boss"),
}
GROUPS = [("bolt_fire", "lance_fire"), ("bolt_fire", "wisp_fire"), ("lance_fire", "wisp_fire"), ("storm_fire", "arc_fire"),
          ("storm_fire", "lance_fire"), ("glaive_fire", "dodge_roll"), ("cleave_fire", "blade_hit"), ("totem_fire", "bolt_fire"),
          ("meteor_land", "mine_burst"), ("meteor_land", "elite_death"), ("mine_burst", "poison_blast"), ("elite_death", "poison_blast"),
          ("small_death", "big_death"), ("gold_pickup", "currency_pickup"), ("boss_arrival", "boss_telegraph")]
fo = {k: M.mfcc(v()) for k, v in OLD_EVENTS.items()}
fn = {k: M.mfcc(v()) for k, v in NEW_EVENTS.items()}
for a, b in GROUPS:
    res["pairs"][a + "|" + b] = {"before": round(M.mfcc_dist(fo[a], fo[b]), 1), "after": round(M.mfcc_dist(fn[a], fn[b]), 1)}

# all new effects (plus the kept ones) pairwise: the closest pairs and the median
pool = {}
for p in sorted(glob.glob(os.path.join(SFX, "*.wav"))):
    pool[os.path.splitext(os.path.basename(p))[0]] = M.load(p, mono=True)
for p in sorted(glob.glob(os.path.join(OLD, "audio", "sfx", "*.wav"))):
    k = os.path.splitext(os.path.basename(p))[0]
    if k not in pool:
        pool[k] = M.load(p, mono=True)
F = {k: M.mfcc(v) for k, v in pool.items()}
ks = sorted(F)
allp = sorted(((M.mfcc_dist(F[a], F[b]), a, b) for i, a in enumerate(ks) for b in ks[i + 1:]))
res["sfx_closest"] = [[round(d, 1), a, b] for d, a, b in allp[:10]]
res["sfx_median"] = round(float(np.median([d for d, _, _ in allp])), 1)
res["sfx_n"] = len(ks)
for k in sorted(os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(SFX, "*.wav"))):
    x = pool[k]
    res["sfx"][k] = {"s": round(x.size / SR, 2), "lufs": round(M.lufs(x), 1), "peak": round(20 * np.log10(np.abs(x).max()), 1),
                     "centroid": round(M.centroid(x)), "nn": min((round(M.mfcc_dist(F[k], F[j]), 1), j) for j in ks if j != k)}
json.dump(res, open(OUT, "w"), indent=1, default=float)
print("ok")
