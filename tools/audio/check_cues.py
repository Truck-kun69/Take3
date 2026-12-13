"""Check the five threat cues: duration, presence share, true peak and short-clip loudness.

    python3 tools/audio/check_cues.py [dir]        (default: godot/audio/sfx)

Presence share is the 2.5-6 kHz energy over all energy (for lockdown, over the energy above 150 Hz, which sets
its thump aside). Exits 1 if any cue fails.
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ameasure as M

SR = 44100
# name: (length s, target LUFS)
CUES = {
    "tele_mortar": (0.8, -17.0), "tele_firebrand": (0.55, -18.0), "tele_hunter": (0.9, -16.0),
    "tele_seal": (1.2, -16.0), "lockdown": (1.0, -15.0),
}


def presence(x, floor_hz=0.0):
    p = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(x.size, 1.0 / SR)
    tot = p[f > floor_hz].sum()
    return float(p[(f >= 2500) & (f <= 6000)].sum() / max(tot, 1e-20))


def main(argv):
    d = argv[0] if argv else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "audio", "sfx")
    bad = 0
    for name, (length, target) in CUES.items():
        x = M.load(os.path.join(d, name + ".wav"), sr=SR, mono=True)
        dur = x.size / SR
        share = presence(x.astype(float), 150.0 if name == "lockdown" else 0.0)
        tp = M.true_peak_db(x)
        ld = M.lufs(x, SR)
        ok = abs(dur - length) <= 0.1 and share >= 0.60 and tp <= -1.0 and abs(ld - target) <= 1.0
        bad += not ok
        print("%s %-14s dur %.2fs (want %.2f)  presence %.2f  peak %.1f dBFS  lufs %.1f (want %.0f)"
              % ("PASS" if ok else "FAIL", name, dur, length, share, tp, ld, target))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
