"""Small offline DSP kit for the game's synthesisers (numpy only, vectorised).

Oscillators take a per-sample frequency (Hz) array so pitch sweeps, vibrato and FM are free. Saw and square are
PolyBLEP band-limited. Filters are zero-phase magnitude responses applied by FFT (static) or per STFT frame
(time-varying sweeps, with a resonant bump at the cutoff). `circular=True` everywhere a loop must be seamless: the
signal is treated as periodic, so whatever leaves the end re-enters at the start.
"""
import numpy as np

SR = 44100


def n_of(sec):
    return int(round(sec * SR))


def lin(a, b, n):
    return np.linspace(a, b, n, endpoint=False)


def expo(a, b, n):
    return a * (b / a) ** (np.arange(n) / max(1, n))


def env(n, a=0.002, d=0.2, curve=1.0, hold=0.0):
    """Linear attack, optional hold, exponential decay to -60 dB at d seconds (curve>1: faster early)."""
    t = np.arange(n) / SR
    e = np.ones(n)
    na = max(1, n_of(a))
    e[:na] = np.linspace(0, 1, na)
    s = t - a - hold
    k = s > 0
    e[k] = np.exp(-6.9 * (s[k] / max(d, 1e-4)) ** curve)
    return e


def adsr(n, a, d, s, r, gate):
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-4), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4) * 3))
    rel = t > gate
    if rel.any():
        g = np.interp(gate, t, e)
        e[rel] = g * np.exp(-(t[rel] - gate) / max(r, 1e-4) * 5)
    return e


def phase(freq, n=None, ph0=0.0):
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,)) if n is not None else np.asarray(freq, dtype=float)
    return ph0 + np.cumsum(f) / SR - f[0] / SR


def sine(freq, n=None, ph0=0.0):
    return np.sin(2 * np.pi * phase(freq, n, ph0))


def _blep(t, dt):
    y = np.zeros_like(t)
    a = t < dt
    x = t[a] / dt[a]
    y[a] = x + x - x * x - 1
    b = t > 1 - dt
    x = (t[b] - 1) / dt[b]
    y[b] = x * x + x + x + 1
    return y


def saw(freq, n=None, ph0=0.0):
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,)) if n is not None else np.asarray(freq, dtype=float)
    p = phase(f, None, ph0) % 1.0
    dt = np.clip(f / SR, 1e-6, 0.5)
    return 2 * p - 1 - _blep(p, dt)


def square(freq, n=None, ph0=0.0, pw=0.5):
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,)) if n is not None else np.asarray(freq, dtype=float)
    p = phase(f, None, ph0) % 1.0
    dt = np.clip(f / SR, 1e-6, 0.5)
    y = np.where(p < pw, 1.0, -1.0)
    y += _blep(p, dt)
    y -= _blep((p + 1 - pw) % 1.0, dt)
    return y


def tri(freq, n=None, ph0=0.0):
    p = phase(freq, n, ph0) % 1.0
    return 4 * np.abs(p - 0.5) - 1


def fm(fc, ratio, index, n=None, ph0=0.0, fb=0.0):
    """Two-operator FM: carrier fc (array ok), modulator fc*ratio, index (array ok)."""
    fc = np.broadcast_to(np.asarray(fc, dtype=float), (n,)) if n is not None else np.asarray(fc, dtype=float)
    pm = 2 * np.pi * phase(fc * ratio)
    mod = np.sin(pm) * index
    return np.sin(2 * np.pi * phase(fc, None, ph0) + mod)


def partials(freqs, amps, decays, n, ph=None):
    """Additive: inharmonic partials, each with its own exponential decay (bells, metal, glass)."""
    t = np.arange(n) / SR
    y = np.zeros(n)
    rng = np.random.default_rng(len(freqs))
    for i, (f, a, d) in enumerate(zip(freqs, amps, decays)):
        if f >= SR * 0.45:
            continue
        y += a * np.sin(2 * np.pi * f * t + (ph[i] if ph is not None else rng.uniform(0, 6.28))) * np.exp(-6.9 * t / d)
    return y


def noise(n, seed=0):
    return np.random.default_rng(seed).uniform(-1, 1, n)


def crackle(n, rate, seed=0, dec=0.002, amp_lo=0.3):
    """Sparse random pops (Poisson, `rate` per second), each a decaying noise grain."""
    rng = np.random.default_rng(seed)
    y = np.zeros(n)
    k = int(rate * n / SR) + 1
    at = np.sort(rng.integers(0, n, k))
    g = n_of(dec * 5)
    grain = np.exp(-np.arange(g) / (dec * SR)) * rng.uniform(-1, 1, g)
    for a in at:
        m = min(g, n - a)
        y[a:a + m] += grain[:m] * rng.uniform(amp_lo, 1.0)
    return y


# ------------------------------------------------------------------ filters
def _resp(f, kind, f1, f2=None, order=2, q=0.0):
    f = np.maximum(f, 1e-3)
    if kind == "lp":
        h = 1 / np.sqrt(1 + (f / f1) ** (2 * order))
    elif kind == "hp":
        h = 1 / np.sqrt(1 + (f1 / f) ** (2 * order))
    elif kind == "bp":
        h = (1 / np.sqrt(1 + (f / f2) ** (2 * order))) * (1 / np.sqrt(1 + (f1 / f) ** (2 * order)))
    elif kind == "peak":                            # a resonant bump: q = gain at f1 (linear), width ~1/3 octave
        h = 1 + (q - 1) * np.exp(-0.5 * (np.log2(f / f1) / 0.22) ** 2)
        return h
    else:
        raise ValueError(kind)
    if q > 0:
        h = h * (1 + q * np.exp(-0.5 * (np.log2(f / f1) / 0.18) ** 2))
    return h


def filt(x, kind, f1, f2=None, order=2, q=0.0, circular=False):
    """Static zero-phase filter. circular=False pads to avoid wrap-around (one-shots)."""
    n = x.shape[0]
    m = n if circular else int(2 ** np.ceil(np.log2(n + SR // 10)))
    X = np.fft.rfft(x, n=m, axis=0)
    f = np.fft.rfftfreq(m, 1.0 / SR)
    h = _resp(f, kind, f1, f2, order, q)
    if x.ndim == 2:
        h = h[:, None]
    return np.fft.irfft(X * h, n=m, axis=0)[:n]


def sweep(x, cut, kind="lp", q=0.0, order=2, frame=1024, circular=False, width=None):
    """Time-varying filter by STFT: `cut` is an array of cutoffs (Hz) per sample (or a scalar). For 'bp', width is
    the band's ratio (f2 = cut*width, f1 = cut/width). Hann analysis+synthesis at 75% overlap."""
    mono = x.ndim == 1
    X = x[:, None] if mono else x
    n = X.shape[0]
    hop = frame // 4
    if circular:
        pad = frame
        Xp = np.concatenate([X[-pad:], X, X[:pad]], axis=0)
    else:
        pad = frame
        Xp = np.concatenate([np.zeros((pad, X.shape[1])), X, np.zeros((pad + frame, X.shape[1]))], axis=0)
    cut = np.broadcast_to(np.asarray(cut, dtype=float), (n,))
    cp = np.concatenate([np.full(pad, cut[-1] if circular else cut[0]), cut, np.full(pad + frame, cut[0] if circular else cut[-1])])
    w = np.hanning(frame + 1)[:-1]
    starts = np.arange(0, Xp.shape[0] - frame + 1, hop)
    f = np.fft.rfftfreq(frame, 1.0 / SR)
    out = np.zeros_like(Xp)
    norm = np.zeros(Xp.shape[0])
    idx = starts[:, None] + np.arange(frame)[None, :]
    for c in range(X.shape[1]):
        fr = Xp[idx, c] * w
        F = np.fft.rfft(fr, axis=1)
        fc = cp[starts + frame // 2][:, None]
        if kind == "bp":
            wd = width or 1.6
            H = _resp(f[None, :], "hp", fc / wd, order=order) * _resp(f[None, :], "lp", fc * wd, order=order)
        else:
            ff = np.maximum(f[None, :], 1e-3)
            H = 1 / np.sqrt(1 + (ff / fc) ** (2 * order)) if kind == "lp" else 1 / np.sqrt(1 + (fc / ff) ** (2 * order))
        if q > 0:
            H = H * (1 + q * np.exp(-0.5 * (np.log2(np.maximum(f[None, :], 1) / fc) / 0.15) ** 2))
        y = np.fft.irfft(F * H, n=frame, axis=1) * w
        for r in range(4):                          # hop = frame/4: every 4th frame tiles without overlap
            sel = y[r::4]
            if sel.shape[0] == 0:
                continue
            s0 = starts[r]
            out[s0:s0 + sel.size, c] += sel.ravel()
            if c == 0:
                norm[s0:s0 + sel.size] += np.tile(w * w, sel.shape[0])
    out = out / np.maximum(norm, 1e-6)[:, None]
    out = out[pad:pad + n]
    return out[:, 0] if mono else out


# ------------------------------------------------------------------ space
def reverb_ir(sec=1.2, decay=0.9, damp=4000.0, seed=3, stereo=False, pre=0.012):
    """Exponentially decaying noise; highs decay faster (damp: the cutoff at the tail)."""
    n = n_of(sec)
    t = np.arange(n) / SR
    chans = []
    for c in range(2 if stereo else 1):
        r = noise(n, seed + c * 17)
        lo = filt(r, "lp", 900.0) * np.exp(-6.9 * t / decay)
        hi = filt(r, "hp", 900.0) * np.exp(-6.9 * t / (decay * min(1.0, damp / 9000.0)))
        ir = lo + 0.8 * hi
        ir[:n_of(pre)] = 0
        chans.append(ir / np.sqrt(np.sum(ir ** 2)))
    return np.stack(chans, axis=1) if stereo else chans[0]


def convolve(x, ir, circular=False):
    """FFT convolution. circular: output length = input length, the tail wraps to the start (seamless loops)."""
    mono = x.ndim == 1
    X = x[:, None] if mono else x
    I = ir[:, None] if ir.ndim == 1 else ir
    n = X.shape[0]
    if circular:
        m = n
        if I.shape[0] > n:
            I = I[:n]
    else:
        m = int(2 ** np.ceil(np.log2(n + I.shape[0])))
    chans = max(X.shape[1], I.shape[1])
    out = np.zeros((n if circular else n + I.shape[0] - 1, chans))
    for c in range(chans):
        a = np.fft.rfft(X[:, min(c, X.shape[1] - 1)], n=m)
        b = np.fft.rfft(I[:, min(c, I.shape[1] - 1)], n=m)
        y = np.fft.irfft(a * b, n=m)
        out[:, c] = y[:out.shape[0]]
    return out[:, 0] if (mono and chans == 1) else out


def delay(x, sec, fb=0.4, taps=6, pingpong=False, circular=False, damp=None):
    """Feedback echo built from shifted copies (vectorised). Stereo ping-pong alternates channels."""
    d = n_of(sec)
    n = x.shape[0]
    mono = x.ndim == 1
    X = np.stack([x, x], axis=1) if (mono and pingpong) else (x[:, None] if mono else x.copy())
    out = np.zeros((n if circular else n + d * taps, X.shape[1]))
    out[:n] += X
    src = X
    for k in range(1, taps + 1):
        g = fb ** k
        if damp:
            src = filt(src, "lp", damp, circular=circular)
        s = src * g
        if pingpong:
            s = s.copy()
            s[:, (k + 1) % 2] *= 0.15
        if circular:
            out += np.roll(s, d * k, axis=0)
        else:
            out[d * k:d * k + n] += s
    return out[:, 0] if (mono and not pingpong) else out


def pan(x, p):
    """Equal-power pan, p in -1..1 (array ok)."""
    a = (np.asarray(p) + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


def soft(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


def fit(x, n):
    if x.shape[0] >= n:
        return x[:n]
    pad = np.zeros((n - x.shape[0],) + x.shape[1:])
    return np.concatenate([x, pad], axis=0)


def place(buf, x, at, gain=1.0, wrap=False):
    """Mix x into buf at sample `at` (wrap: what runs past the end re-enters at the start)."""
    n = buf.shape[0]
    m = x.shape[0]
    if wrap:
        idx = (at + np.arange(m)) % n
        np.add.at(buf, idx, x * gain)
    else:
        e = min(n, at + m)
        if e > at:
            buf[at:e] += x[:e - at] * gain


def fade_tail(x, sec=0.02):
    k = min(x.shape[0], n_of(sec))
    w = np.linspace(1, 0, k)
    x = x.copy()
    x[-k:] *= w if x.ndim == 1 else w[:, None]
    return x


def write_wav(path, x, peak=None):
    """16-bit PCM WAV (mono or stereo)."""
    import wave
    x = np.asarray(x, dtype=float)
    if peak is not None:
        x = x / max(np.abs(x).max(), 1e-9) * peak
    x = np.clip(x, -1, 1)
    ch = 1 if x.ndim == 1 else x.shape[1]
    with wave.open(path, "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
