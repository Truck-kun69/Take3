"""Vorbis quality / rate / channel sweep for the score's stems, against the rendered 44.1 kHz reference WAVs.
    python3 codec_sweep.py <dir with <act>_<stem>.wav> <out json> [acts]
For each candidate: size, decode CPU (ffmpeg, one thread), and how far the decoded stem moves from its reference:
integrated LUFS, spectral centroid, band shares, and the log-spectral distance over 1/3 octaves (bands within 40 dB of
the stem's loudest band). Pass: |dLUFS| <= 0.3 LU, centroid within 3%, every band share >= 0.01 within 10% (or 0.01
absolute), LSD <= 1.0 dB. Also the side/mid energy of each stereo stem (how much stereo adds).
"""
import json, os, resource, subprocess, sys, tempfile
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ameasure as M
import synth_music as SM

SRC, OUT = sys.argv[1], sys.argv[2]
ACTS = [int(a) for a in sys.argv[3:] if a.isdigit()] or list(range(5))
EDGES = [(40 * 2 ** (i / 3), 40 * 2 ** ((i + 1) / 3)) for i in range(28) if 40 * 2 ** ((i + 1) / 3) <= 16000]
CANDS = {                     # (rate, channels, Vorbis q); ffmpeg's libvorbis takes q >= 0 (a negative q falls back to ABR)
    "bed": [(44100, 2, 1), (44100, 2, 0), (22050, 2, 1), (22050, 2, 0), (22050, 1, 0)],
    "pulse": [(44100, 2, 1), (44100, 2, 0), (44100, 1, 0)],
    "drive": [(44100, 1, 1), (44100, 1, 0)],
    "boss": [(44100, 2, 0), (44100, 1, 0)],
}


def _cpu(path, loops):
    r0 = resource.getrusage(resource.RUSAGE_CHILDREN).ru_utime
    subprocess.run(["ffmpeg", "-v", "error", "-threads", "1", "-stream_loop", str(loops - 1), "-i", path, "-f", "f32le", "-"],
                   stdout=subprocess.DEVNULL, check=True)
    return resource.getrusage(resource.RUSAGE_CHILDREN).ru_utime - r0


def cpu_decode(path):
    """CPU seconds to decode the 64 s once, without ffmpeg's start-up: (10 loops - 1 loop) / 9, best of 3."""
    return min((_cpu(path, 10) - _cpu(path, 1)) / 9.0 for _ in range(3))


def load_native(path, ch):
    return M.load(path, mono=(ch == 1)).astype(float)


def tob(x):
    f, P = M.spectrum(x)
    return np.array([10 * np.log10(max(P[(f >= lo) & (f < hi)].sum(), 1e-14)) for lo, hi in EDGES])


res = {}
tmp = tempfile.mkdtemp()
for a in ACTS:
    for k, cands in CANDS.items():
        wav = os.path.join(SRC, "%d_%s.wav" % (a, k))
        nch = 1 if k == "drive" else 2
        full = load_native(wav, nch)
        rows = []
        sm = float("nan")
        if nch == 2:
            side = full[:, 0] - full[:, 1]; mid = full[:, 0] + full[:, 1]
            sm = 10 * np.log10(max(np.mean(side ** 2), 1e-14) / max(np.mean(mid ** 2), 1e-14))
        for rate, ch, q in cands:
            # the reference in the candidate's channel layout: a mono candidate is judged against the mono downmix,
            # loudness-matched (the generator levels a mono stem after the downmix)
            ref = full if ch == nch else full.mean(axis=1)
            ref_l, ref_c, ref_b, ref_t = M.lufs(ref), M.centroid(ref), M.bands(ref), tob(ref)
            sw = os.path.join(tmp, "s.wav")
            SM.write_stem(ref, rate, sw)
            ogg = os.path.join(tmp, "s.ogg")
            SM.encode(sw, ogg, q, ch == 1)
            d = load_native(ogg, ch)
            dl, dc, db, dt = M.lufs(d), M.centroid(d), M.bands(d), tob(d)
            keep = ref_t > ref_t.max() - 40
            lsd = float(np.sqrt(np.mean((dt[keep] - ref_t[keep]) ** 2)))
            band_ok = all(abs(db[b] - ref_b[b]) <= max(0.01, 0.1 * ref_b[b]) for b in ref_b if ref_b[b] >= 0.01)
            ok = abs(dl - ref_l) <= 0.3 and abs(dc / ref_c - 1) <= 0.03 and band_ok and lsd <= 1.0
            cpu = cpu_decode(ogg) if "--cpu" in sys.argv else float("nan")
            rows.append({"rate": rate, "ch": ch, "q": q, "kb": round(os.path.getsize(ogg) / 1024), "cpu_s": round(cpu, 3),
                         "dlufs": round(dl - ref_l, 2), "centroid_x": round(dc / ref_c, 3), "lsd_db": round(lsd, 2),
                         "bands_ok": band_ok, "pass": ok})
        res["%d_%s" % (a, k)] = {"side_mid_db": round(float(sm), 1), "cands": rows}
        print(a, k, "S/M %.1f dB" % sm, [(r["rate"], r["ch"], r["q"], r["kb"], r["cpu_s"], r["dlufs"], r["centroid_x"], r["lsd_db"], r["pass"]) for r in rows], flush=True)
json.dump(res, open(OUT, "w"), indent=1)
