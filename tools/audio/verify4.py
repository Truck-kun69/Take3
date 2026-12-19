"""Round-2 checks: the new stems against the shipped ones, the wind-up cues' masking, decode cost per stem layout.
    python3 verify4.py <new music dir> <new sfx dir> <shipped godot dir> <out json> [--cpu]
"""
import glob, json, os, resource, subprocess, sys, tempfile
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ameasure as M

MUS, SFX, OLD, OUT = sys.argv[1:5]
GAIN = 0.5
EDGES = [(25 * 2 ** (i / 3), 25 * 2 ** ((i + 1) / 3)) for i in range(28)]
MIXES = {"pressure": [1, 0.85, 1, 0], "boss": [1, 0.55, 1, 1]}
STEMS = ["bed", "pulse", "drive", "boss"]
res = {"stems": {}, "mask": {}, "size": {}, "cpu": {}}


def tob(x):
    f, P = M.spectrum(x)
    return np.array([10 * np.log10(max(P[(f >= lo) & (f < hi)].sum(), 1e-12)) for lo, hi in EDGES])


def cue_tob(path):
    c = M.load(path, mono=True)
    e = [np.sum(c[s:s + 4096] ** 2) for s in range(0, max(1, c.size - 4096), 512)]
    s0 = int(np.argmax(e)) * 512
    return tob(c[s0:s0 + 4096])


cues = {k: cue_tob(os.path.join(SFX, k + ".wav")) for k in ("tele_exile", "tele_herald")}
cues["tele_boss"] = cue_tob(os.path.join(OLD, "audio", "sfx", "tele_boss.wav"))
for a in range(5):
    st = {}
    for k in STEMS:
        new, old = os.path.join(MUS, "%d_%s.ogg" % (a, k)), os.path.join(OLD, "audio", "music", "%d_%s.ogg" % (a, k))
        x, y = M.load(new), M.load(old)
        st[k] = x
        bx, by = M.bands(x), M.bands(y)
        c99, cmed = M.seam_click(x)
        res["stems"]["%d_%s" % (a, k)] = {"kb": round(os.path.getsize(new) / 1024), "kb_shipped": round(os.path.getsize(old) / 1024),
            "frames": int(x.shape[0]), "lufs": round(M.lufs(x), 2), "lufs_shipped": round(M.lufs(y), 2), "tp": round(M.true_peak_db(x), 1),
            "centroid": round(M.centroid(x)), "centroid_shipped": round(M.centroid(y)),
            "max_band_delta": round(max(abs(bx[b] - by[b]) for b in bx), 4), "seam_hf_vs_p99": round(c99, 2)}
    n = min(v.shape[0] for v in st.values())
    for mname, vol in MIXES.items():
        mix = sum(st[k][:n] * v for k, v in zip(STEMS, vol)) * GAIN
        mdb = tob(mix)
        for cue, cdb in cues.items():
            w = 10 ** (cdb / 10); w /= w.sum()
            snr = cdb - mdb
            pb = int(np.argmax(cdb))
            res["mask"].setdefault(cue, {}).setdefault(mname, {})[str(a)] = {
                "cue_peak_hz": round(float(np.sqrt(EDGES[pb][0] * EDGES[pb][1]))), "snr_peak_db": round(float(snr[pb]), 1),
                "masked_share": round(float(w[snr < 0].sum()), 3)}
tot_new = sum(os.path.getsize(p) for p in glob.glob(os.path.join(MUS, "[0-4]_*.ogg")))
tot_old = sum(os.path.getsize(p) for p in glob.glob(os.path.join(OLD, "audio", "music", "[0-4]_*.ogg")))
res["size"] = {"stems_new_mb": round(tot_new / 1e6, 2), "stems_shipped_mb": round(tot_old / 1e6, 2), "delta_mb": round((tot_new - tot_old) / 1e6, 2)}


def _cpu(path, loops):
    r0 = resource.getrusage(resource.RUSAGE_CHILDREN).ru_utime
    subprocess.run(["ffmpeg", "-v", "error", "-threads", "1", "-stream_loop", str(loops - 1), "-i", path, "-f", "f32le", "-"], stdout=subprocess.DEVNULL, check=True)
    return resource.getrusage(resource.RUSAGE_CHILDREN).ru_utime - r0


if "--cpu" in sys.argv:
    # decode CPU per 64 s of each stem layout, act IV (densest): (30 loops - 1 loop) / 29, the median of 5 interleaved rounds
    import synth_music as SM
    tmp = tempfile.mkdtemp()
    ref = os.path.join(os.path.dirname(MUS), "..", "render", "ref")
    variants = {k: os.path.join(OLD, "audio", "music", "3_%s.ogg" % k) for k in STEMS}
    variants.update({"new_" + k: os.path.join(MUS, "3_%s.ogg" % k) for k in ("bed", "pulse")})
    for name, (k, rate, ch, q) in {"bed_22k_q1": ("bed", 22050, 2, 1), "pulse_mono_q0": ("pulse", 44100, 1, 0),
                                   "boss_mono_q0": ("boss", 44100, 1, 0)}.items():
        x = M.load(os.path.join(ref, "3_%s.wav" % k)).astype(float)
        if ch == 1:
            x = x.mean(axis=1)
        w = os.path.join(tmp, name + ".wav")
        SM.write_stem(x, rate, w)
        o = os.path.join(tmp, name + ".ogg")
        SM.encode(w, o, q, ch == 1)
        variants[name] = o
    rounds = {k: [] for k in variants}
    for r in range(5):
        for k, p in variants.items():
            rounds[k].append((_cpu(p, 30) - _cpu(p, 1)) / 29.0)
    res["cpu"] = {k: {"s_per_64s": round(float(np.median(v)), 4), "x_realtime": round(64.0 / float(np.median(v)))} for k, v in rounds.items()}
json.dump(res, open(OUT, "w"), indent=1)
print(json.dumps(res, indent=1))
