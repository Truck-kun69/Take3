"""Audit the shipped audio: per-file length, level, timbre; music loops; masking of key cues by the music.
    python3 audit.py <godot dir> <out json>
"""
import glob, json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import ameasure as M

G = sys.argv[1]
out = {"sfx": {}, "music": {}, "mask": {}}
mf = {}
for p in sorted(glob.glob(os.path.join(G, "audio/sfx/*.wav")) + glob.glob(os.path.join(G, "audio/sfx/*.ogg"))):
    k = os.path.splitext(os.path.basename(p))[0]
    x = M.load(p, mono=True)
    mf[k] = M.mfcc(x)
    out["sfx"][k] = {"s": round(x.size / 44100, 3), "peak_db": round(20 * np.log10(np.abs(x).max() + 1e-9), 1),
                     "lufs": round(M.lufs(x), 1), "centroid": round(M.centroid(x)),
                     "bands": {b: round(v, 3) for b, v in M.bands(x).items()}}
for p in sorted(glob.glob(os.path.join(G, "audio/music/*.ogg"))):
    k = os.path.basename(p)
    x = M.load(p)
    st, med, p999 = M.seam(x)
    out["music"][k] = {"s": round(x.shape[0] / 44100, 2), "lufs": round(M.lufs(x), 1), "tp": round(M.true_peak_db(x), 1),
                       "centroid": round(M.centroid(x)), "bands": {b: round(v, 3) for b, v in M.bands(x).items()},
                       "seam_step": round(st, 4), "median_step": round(med, 5), "seam_flux_x": round(M.seam_spectral(x), 2),
                       "repeats_per_8min": round(480 / (x.shape[0] / 44100), 1)}
# pairs that the game uses for different events
pairs = {}
ks = sorted(mf)
for i, a in enumerate(ks):
    for b in ks[i + 1:]:
        pairs[a + "|" + b] = round(M.mfcc_dist(mf[a], mf[b]), 1)
out["mfcc_pairs_closest"] = dict(sorted(pairs.items(), key=lambda kv: kv[1])[:15])
out["mfcc_median"] = float(np.median(list(pairs.values())))

# masking: 1/3-octave bands, music at its in-game level (music_volume 1 x 0.35 = -9.1 dB) vs each cue at 0 dB
edges = [(25 * 2 ** (i / 3), 25 * 2 ** ((i + 1) / 3)) for i in range(28)]
def bdb(x):
    return np.array(M.band_db(x, edges=edges))
music_db = {}
for p in sorted(glob.glob(os.path.join(G, "audio/music/*.ogg"))):
    x = M.load(p, mono=True) * 0.35
    # the music's average band power per 4096-sample frame
    f, P = M.spectrum(x)
    music_db[os.path.basename(p)] = np.array([10 * np.log10(max(P[(f >= lo) & (f < hi)].sum(), 1e-12)) for lo, hi in edges])
for cue in ["hurt", "boss", "level", "drop_legendary", "perfect", "crit", "kill", "gem"]:
    pth = os.path.join(G, "audio/sfx/%s.wav" % cue)
    if not os.path.exists(pth):
        continue
    x = M.load(pth, mono=True)
    # the cue's loudest 4096-sample frame (what the ear has to catch)
    n = 4096
    e = [np.sum(x[s:s + n] ** 2) for s in range(0, max(1, x.size - n), 512)]
    s0 = int(np.argmax(e)) * 512
    seg = x[s0:s0 + n]
    f, P = M.spectrum(seg, nfft=4096)
    cue_db = np.array([10 * np.log10(max(P[(f >= lo) & (f < hi)].sum(), 1e-12)) for lo, hi in edges])
    w = 10 ** (cue_db / 10)
    w = w / w.sum()
    row = {}
    for mk, mdb in music_db.items():
        snr = cue_db - mdb
        row[mk] = {"masked_share": round(float(w[snr < 0].sum()), 3),        # share of the cue's energy below the music
                   "snr_at_cue_peak_band": round(float(snr[np.argmax(cue_db)]), 1)}
    out["mask"][cue] = {"peak_band_hz": round(float(np.sqrt(edges[int(np.argmax(cue_db))][0] * edges[int(np.argmax(cue_db))][1]))), "vs": row}
json.dump(out, open(sys.argv[2], "w"), indent=1, default=float)
print(json.dumps({k: out[k] for k in ["music", "mfcc_pairs_closest", "mfcc_median"]}, indent=1, default=float))
for c, v in out["mask"].items():
    print(c, v["peak_band_hz"], {m: (r["masked_share"], r["snr_at_cue_peak_band"]) for m, r in v["vs"].items()})
for k, v in out["sfx"].items():
    print("%-16s %5.2fs peak %5.1f lufs %5.1f cen %5d" % (k, v["s"], v["peak_db"], v["lufs"], v["centroid"]))
