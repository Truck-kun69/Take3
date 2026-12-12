"""Objective audio measurements (numpy only, files decoded with ffmpeg).

    load(path, sr=44100, mono=False) -> float32 array (n,) or (n, ch)
    lufs(x, sr)          integrated loudness, ITU-R BS.1770-4 (K-weighting applied as a zero-phase magnitude
                         response in the frequency domain: block power is phase-blind), absolute -70 and
                         relative -10 LU gates. Clips shorter than one 400 ms block are zero-padded to 400 ms
                         ("short-clip LUFS": what one 400 ms window around the sound reads).
    true_peak_db(x)      4x oversampled peak (FFT interpolation), dBTP
    centroid(x, sr)      energy-weighted spectral centroid, Hz
    bands(x, sr)         share of energy per band: sub <80, low 80-250, lowmid 250-800, mid 800-2.5k,
                         presence 2.5k-6k, air >6k
    mfcc(x, sr)          mean + std of 13 MFCCs over 23 ms frames (a timbre fingerprint, 26 values)
    seam(x)              loop seam: |x[0] - x[-1]| against the median |x[i+1] - x[i]|
    onset_tempo(x, sr)   the loop's beat in BPM from its onsets (spectral flux, circular autocorrelation, a comb of
                         beat multiples), searched over one octave [lo, hi)
"""
import subprocess
import numpy as np

BANDS = [("sub", 20, 80), ("low", 80, 250), ("lowmid", 250, 800), ("mid", 800, 2500), ("pres", 2500, 6000), ("air", 6000, 20000)]


def load(path, sr=44100, mono=False):
    ch = 1 if mono else 2
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", str(ch), "-ar", str(sr), "-"],
                         capture_output=True, check=True).stdout
    a = np.frombuffer(raw, dtype=np.float32).copy()
    return a if mono else a.reshape(-1, 2)


def _kmag(freqs, sr=48000):
    """|H| of the BS.1770 K-weighting (pre-filter shelf x RLB high-pass), from the standard 48 kHz biquads."""
    w = 2 * np.pi * freqs / sr
    z = np.exp(1j * w)
    def bq(b, a):
        return (b[0] + b[1] / z + b[2] / z ** 2) / (a[0] + a[1] / z + a[2] / z ** 2)
    h1 = bq([1.53512485958697, -2.69169618940638, 1.19839281085285], [1.0, -1.69065929318241, 0.73248077421585])
    h2 = bq([1.0, -2.0, 1.0], [1.0, -1.99004745483398, 0.99007225036621])
    return np.abs(h1 * h2)


def kweight(x, sr):
    x = np.atleast_2d(x.T).T if x.ndim == 1 else x
    n = x.shape[0]
    X = np.fft.rfft(x, axis=0)
    f = np.fft.rfftfreq(n, 1.0 / sr)
    # the 48 kHz coefficients describe an analogue response; evaluate it at the same physical frequency
    m = _kmag(np.minimum(f, 23999.0), 48000)
    return np.fft.irfft(X * m[:, None], n=n, axis=0)


def lufs(x, sr=44100):
    if x.ndim == 1:
        x = x[:, None]
    blk = int(0.4 * sr)
    if x.shape[0] < blk:
        x = np.vstack([x, np.zeros((blk - x.shape[0], x.shape[1]), dtype=x.dtype)])
    y = kweight(x, sr)
    hop = int(0.1 * sr)
    starts = range(0, y.shape[0] - blk + 1, hop)
    z = np.array([np.mean(y[s:s + blk] ** 2, axis=0).sum() for s in starts])
    l = -0.691 + 10 * np.log10(np.maximum(z, 1e-12))
    g = z[l > -70]
    if g.size == 0:
        return -70.0
    rel = -0.691 + 10 * np.log10(g.mean()) - 10
    g2 = z[(l > -70) & (l > rel)]
    return float(-0.691 + 10 * np.log10(g2.mean()))


def true_peak_db(x, os_=4):
    if x.ndim == 1:
        x = x[:, None]
    n = x.shape[0]
    peak = 0.0
    seg = 1 << 16
    for s in range(0, n, seg):
        c = x[max(0, s - 64):min(n, s + seg + 64)]
        X = np.fft.rfft(c, axis=0)
        m = c.shape[0] * os_
        Y = np.zeros((m // 2 + 1, c.shape[1]), dtype=complex)
        Y[:X.shape[0]] = X
        y = np.fft.irfft(Y, n=m, axis=0) * os_
        peak = max(peak, float(np.abs(y).max()))
    return 20 * np.log10(max(peak, 1e-9))


def _mono(x):
    return x.mean(axis=1) if x.ndim == 2 else x


def spectrum(x, sr=44100, nfft=4096):
    m = _mono(x)
    hop = nfft // 2
    if m.size < nfft:
        m = np.pad(m, (0, nfft - m.size))
    win = np.hanning(nfft)
    frames = np.lib.stride_tricks.sliding_window_view(m, nfft)[::hop] * win
    P = (np.abs(np.fft.rfft(frames, axis=1)) ** 2).mean(axis=0)
    f = np.fft.rfftfreq(nfft, 1.0 / sr)
    return f, P


def centroid(x, sr=44100):
    f, P = spectrum(x, sr)
    return float((f * P).sum() / max(P.sum(), 1e-12))


def bands(x, sr=44100):
    f, P = spectrum(x, sr)
    tot = max(P[(f >= 20)].sum(), 1e-12)
    return {k: float(P[(f >= lo) & (f < hi)].sum() / tot) for k, lo, hi in BANDS}


def band_db(x, sr=44100, edges=None):
    """Energy per band in dB (absolute), for masking comparisons between two signals."""
    f, P = spectrum(x, sr)
    edges = edges or [(lo, hi) for _, lo, hi in BANDS]
    return [10 * np.log10(max(P[(f >= lo) & (f < hi)].sum(), 1e-12)) for lo, hi in edges]


def _mel(n_mels, nfft, sr, fmin=40.0, fmax=16000.0):
    def hz2mel(h): return 2595 * np.log10(1 + h / 700.0)
    def mel2hz(m): return 700 * (10 ** (m / 2595.0) - 1)
    pts = mel2hz(np.linspace(hz2mel(fmin), hz2mel(fmax), n_mels + 2))
    f = np.fft.rfftfreq(nfft, 1.0 / sr)
    fb = np.zeros((n_mels, f.size))
    for i in range(n_mels):
        lo, c, hi = pts[i], pts[i + 1], pts[i + 2]
        fb[i] = np.clip(np.minimum((f - lo) / (c - lo), (hi - f) / (hi - c)), 0, None)
    return fb


def mfcc(x, sr=44100, n=13, nfft=1024):
    m = _mono(x)
    m = m / max(np.abs(m).max(), 1e-9)                    # level-blind: timbre only
    if m.size < nfft * 2:
        m = np.pad(m, (0, nfft * 2 - m.size))
    hop = nfft // 2
    frames = np.lib.stride_tricks.sliding_window_view(m, nfft)[::hop] * np.hanning(nfft)
    P = np.abs(np.fft.rfft(frames, axis=1)) ** 2
    e = P.sum(axis=1)
    P = P[e > e.max() * 1e-3]                             # drop the silent tail frames
    S = np.log(np.maximum(P @ _mel(40, nfft, sr).T, 1e-10))
    k = np.arange(40)
    dct = np.cos(np.pi / 40 * (k[None, :] + 0.5) * np.arange(n)[:, None])
    C = S @ dct.T
    return np.concatenate([C.mean(axis=0), C.std(axis=0)])


def mfcc_dist(a, b):
    return float(np.linalg.norm(a - b))


def seam(x):
    """Loop seam: the step from the last sample back to the first, against the signal's typical step."""
    if x.ndim == 1:
        x = x[:, None]
    step = np.abs(x[0] - x[-1]).max()
    d = np.abs(np.diff(x, axis=0))
    return float(step), float(np.median(d)), float(np.percentile(d, 99.9))


def seam_spectral(x, sr=44100, w=2048):
    """Spectral flux across the seam vs the median flux elsewhere (a click or a gap shows up as a spike)."""
    m = _mono(x)
    ext = np.concatenate([m[-w * 8:], m[:w * 8]])          # the wrap: tail then head
    hop = w // 4
    fr = np.lib.stride_tricks.sliding_window_view(ext, w)[::hop] * np.hanning(w)
    S = np.abs(np.fft.rfft(fr, axis=1))
    flux = np.sqrt((np.diff(S, axis=0).clip(0) ** 2).sum(axis=1))
    mid = len(flux) // 2
    at = flux[mid - 3:mid + 3].max()
    ref = np.median(flux)
    return float(at / max(ref, 1e-9))


def seam_vs_grid(x, period, w=1024, every=4):
    """The loop's wrap judged against the music's own bar starts: the step |x[g] - x[g-1]| and the spectral flux
    across g, at the wrap (g = 0, reading x[-1] -> x[0]) and at every other bar start. A seamless loop's wrap
    looks like any other downbeat: both ratios (wrap / median of the others) near 1."""
    m = _mono(x)
    n = m.size
    grid = [int(round(k * period)) for k in range(0, int(round(n / period)), every)]   # phrase starts: like the wrap
    hop = w // 4
    def at(g):
        idx = (np.arange(g - 4 * w, g + 4 * w)) % n
        seg = m[idx]
        step = abs(float(m[g % n] - m[(g - 1) % n]))
        fr = np.lib.stride_tricks.sliding_window_view(seg, w)[::hop] * np.hanning(w)
        S = np.abs(np.fft.rfft(fr, axis=1))
        flux = np.sqrt((np.diff(S, axis=0).clip(0) ** 2).sum(axis=1))
        mid = len(flux) // 2
        return step, float(flux[mid - 4:mid + 4].max())
    vals = [at(g) for g in grid]
    s0, f0 = vals[0]
    ss = np.median([v[0] for v in vals[1:]])
    fs = np.median([v[1] for v in vals[1:]])
    return float(s0 / max(ss, 1e-9)), float(f0 / max(fs, 1e-9))


def onset_tempo(x, sr=44100, lo=110.0, hi=220.0, hop=256, w=1024, step=0.01):
    """Tempo of a loop from its onsets. Onset strength: the half-wave rectified rise of the log spectrum frame to frame
    (hop 5.8 ms), taken circularly (the loop is periodic). Its circular autocorrelation, read at every whole multiple
    of a candidate beat up to half the loop, is averaged: a long comb, so a 1 BPM error misses the peaks by tens of
    ms and the resolution is far under 1 BPM. Candidates span one octave [lo, hi): a half-note or sixteenth pulse
    folds onto the beat inside it. Returns (bpm, score of the best / median score)."""
    m = _mono(x).astype(float)
    n = m.size
    nf = n // hop
    ext = np.concatenate([m[-w:], m, m[:w]])
    idx = (w // 2 + np.arange(nf) * hop)[:, None] + np.arange(w)[None, :]
    S = np.log1p(100.0 * np.abs(np.fft.rfft(ext[idx] * np.hanning(w), axis=1)))
    o = np.diff(np.concatenate([S[-1:], S], axis=0), axis=0).clip(0).sum(axis=1)
    o = o - o.mean()
    F = np.fft.rfft(o)
    ac = np.fft.irfft(F * np.conj(F), n=nf)
    ac = ac / max(ac[0], 1e-12)
    bpm = np.arange(lo, hi, step)
    lag = 60.0 / bpm * sr / hop                                # frames per beat
    kmax = (nf / 2) / lag
    K = int(kmax.min())
    k = np.arange(1, K + 1)
    pos = lag[:, None] * k[None, :]
    i0 = np.floor(pos).astype(int)
    fr = pos - i0
    v = ac[i0 % nf] * (1 - fr) + ac[(i0 + 1) % nf] * fr
    score = v.mean(axis=1)
    b = int(np.argmax(score))
    return float(bpm[b]), float(score[b] / max(np.median(np.abs(score)), 1e-12))


def seam_click(x, sr=44100, hp=8000.0, win_ms=2.0):
    """Click detector: energy above `hp` in a short window across the wrap, against the 99th percentile of the same
    windows over the whole loop. Under 1: the wrap is no brighter than the loop's own ordinary moments."""
    m = _mono(x).astype(float)
    n = m.size
    X = np.fft.rfft(m)
    f = np.fft.rfftfreq(n, 1.0 / sr)
    h = np.fft.irfft(X * (f >= hp), n=n)                 # circular high-pass: the wrap is treated like any instant
    w = int(sr * win_ms / 1000)
    e = h ** 2
    seam = e[np.r_[n - w:n, 0:w]].sum()
    c = np.concatenate([[0.0], np.cumsum(e)])
    wins = c[2 * w::w] - c[:-2 * w:w][:len(c[2 * w::w])]
    return float(seam / max(np.percentile(wins, 99), 1e-15)), float(seam / max(np.median(wins), 1e-15))
