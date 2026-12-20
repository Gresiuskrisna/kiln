#!/usr/bin/env python3
"""Procedural sound design for Lullaby of Ash.

Every sound is synthesised here (formant voice synthesis, stick-slip creaks,
modal impacts, composed music) and encoded to OGG Vorbis with ffmpeg.
Run from the repo root:  python3 tools/gen_audio.py
"""
import math
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy import signal

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "audio")
os.makedirs(OUT, exist_ok=True)
ONLY = set(sys.argv[1:])


# ============================================================ basics
def rng(seed):
    return np.random.default_rng(int(seed))


def secs(d):
    return int(round(d * SR))


def tt(d):
    return np.arange(secs(d)) / SR


def _sos(kind, f, order=2):
    return signal.butter(order, f, btype=kind, fs=SR, output="sos")


def lp(x, f, order=2):
    return signal.sosfilt(_sos("lowpass", min(f, SR * 0.45), order), x)


def hp(x, f, order=2):
    return signal.sosfilt(_sos("highpass", f, order), x)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(_sos("bandpass", [lo, min(hi, SR * 0.45)], order), x)


def peak(x, f, q):
    b, a = signal.iirpeak(min(f, SR * 0.45), q, fs=SR)
    return signal.lfilter(b, a, x)


def white(n, seed):
    return rng(seed).standard_normal(n)


def pink(n, seed):
    X = np.fft.rfft(rng(seed).standard_normal(n))
    f = np.arange(len(X), dtype=float)
    f[0] = 1.0
    X /= np.sqrt(f)
    y = np.fft.irfft(X, n)
    return y / (np.max(np.abs(y)) + 1e-9)


def brown(n, seed):
    y = np.cumsum(rng(seed).standard_normal(n))
    y = hp(y, 15)
    return y / (np.max(np.abs(y)) + 1e-9)


def smoothrand(n, rate, seed):
    """Smooth random control signal (-1..1) changing about `rate` times/s."""
    k = max(2, int(n / SR * rate) + 3)
    pts = rng(seed).uniform(-1, 1, k)
    xs = np.linspace(0, n, k)
    return np.interp(np.arange(n), xs, pts)


def norm(x, p=0.89):
    m = np.max(np.abs(x))
    return x * (p / m) if m > 0 else x


def fades(x, fin=0.004, fout=0.02):
    x = x.copy()
    a, b = secs(fin), secs(fout)
    if a > 0:
        x[:a] *= np.linspace(0, 1, a)[:, None] if x.ndim == 2 else np.linspace(0, 1, a)
    if b > 0:
        x[-b:] *= np.linspace(1, 0, b)[:, None] if x.ndim == 2 else np.linspace(1, 0, b)
    return x


def place(buf, sig, t0, gain=1.0):
    i = secs(t0)
    if i >= len(buf):
        return
    n = min(len(sig), len(buf) - i)
    buf[i:i + n] += sig[:n] * gain


def place_wrap(buf, sig, t0, gain=1.0):
    """Add with wrap-around (for seamless loops)."""
    i = secs(t0) % len(buf)
    n = len(sig)
    first = min(n, len(buf) - i)
    buf[i:i + first] += sig[:first] * gain
    rest = n - first
    while rest > 0:
        k = min(rest, len(buf))
        buf[:k] += sig[first:first + k] * gain
        first += k
        rest -= k


def reverb(x, t60=1.5, mix=0.3, pre=0.02, seed=1, damp=5000, tail=True):
    n = secs(t60 * 1.1)
    t = np.arange(n) / SR
    ir = white(n, seed) * np.exp(-6.91 * t / t60)
    ir = lp(ir, damp)
    ir[:secs(pre)] = 0
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    wet = signal.fftconvolve(x, ir)
    dry = np.concatenate([x, np.zeros(len(wet) - len(x))])
    y = dry * (1 - mix) + wet * mix * 0.9
    return y if tail else y[:len(x)]


def reverb_st(x, t60=2.0, mix=0.35, pre=0.02, seed=3, damp=5000):
    """Mono in -> stereo out with decorrelated tails."""
    l = reverb(x, t60, mix, pre, seed, damp)
    r = reverb(x, t60, mix, pre * 1.3, seed + 101, damp)
    n = max(len(l), len(r))
    l = np.pad(l, (0, n - len(l)))
    r = np.pad(r, (0, n - len(r)))
    return np.stack([l, r], -1)


def loopify(x, xf):
    """x has len N+xf; crossfade the extra tail into the head -> seamless N loop."""
    n = len(x) - secs(xf)
    k = secs(xf)
    out = x[:n].copy()
    a = np.linspace(0, math.pi / 2, k)
    fi, fo = np.sin(a), np.cos(a)
    if x.ndim == 2:
        fi, fo = fi[:, None], fo[:, None]
    out[:k] = x[:k] * fi + x[n:n + k] * fo
    return out


def to_stereo(x, width=0.0, seed=0):
    if x.ndim == 2:
        return x
    if width <= 0:
        return np.stack([x, x], -1)
    d = secs(0.012 * width)
    r = np.concatenate([np.zeros(d), x[:-d]]) if d > 0 else x
    return np.stack([x, r], -1)


def write(name, x, peak_db=-1.0, loop=False, q=3):
    if not ONLY or name in ONLY:
        x = np.asarray(x, np.float64)
        if not loop:
            x = fades(x, 0.002, 0.03)
        x = norm(x, 10 ** (peak_db / 20))
        ch = 1 if x.ndim == 1 else 2
        pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
            tmp = f.name
        with wave.open(tmp, "wb") as w:
            w.setnchannels(ch)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        out = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", tmp,
                        "-c:a", "libvorbis", "-q:a", str(q), out], check=True)
        os.unlink(tmp)
        print(f"  {name:22s} {len(x) / SR:6.2f}s {'stereo' if ch == 2 else 'mono'}")


# ============================================================ voice synth
VOWELS = {
    "i": ([310, 2790, 3310, 4200], [1.0, 0.45, 0.35, 0.15]),
    "e": ([430, 2480, 3070, 4200], [1.0, 0.5, 0.35, 0.15]),
    "a": ([850, 1220, 2810, 3800], [1.0, 0.7, 0.3, 0.12]),
    "o": ([500, 900, 2830, 3800], [1.0, 0.6, 0.2, 0.1]),
    "u": ([370, 950, 2670, 3700], [1.0, 0.35, 0.12, 0.06]),
    "m": ([260, 1050, 2500, 3500], [1.0, 0.12, 0.05, 0.02]),
    "n": ([280, 1500, 2600, 3500], [1.0, 0.15, 0.06, 0.02]),
    "r": ([350, 1200, 1650, 3500], [1.0, 0.5, 0.35, 0.1]),
    "l": ([360, 1000, 2800, 3600], [1.0, 0.4, 0.2, 0.1]),
    "S": ([4800, 6500, 8000, 9500], [0.6, 1.0, 0.8, 0.5]),
    "X": ([2400, 3200, 4500, 6000], [0.8, 1.0, 0.6, 0.3]),
    "F": ([1500, 4000, 6500, 8500], [0.3, 0.4, 0.4, 0.3]),
    "K": ([1800, 2600, 3500, 4500], [1.0, 0.8, 0.5, 0.3]),
}
BW = [90, 130, 220, 320]


def _env(kind, n):
    if kind == "sil":
        return np.zeros(n)
    e = np.ones(n)
    if kind == "syll":
        a, r = min(n, secs(0.008)), min(n, secs(0.03))
        e[:a] = np.linspace(0, 1, a)
        e[-r:] *= np.linspace(1, 0, r)
    elif kind == "long":
        a = min(n, secs(0.03))
        e[:a] = np.linspace(0, 1, a)
        r = int(n * 0.45)
        e[-r:] *= np.cos(np.linspace(0, math.pi / 2, r))
    elif kind == "swell":
        a = int(n * 0.35)
        e[:a] = np.sin(np.linspace(0, math.pi / 2, a)) ** 2
        r = int(n * 0.25)
        e[-r:] *= np.linspace(1, 0, r)
    else:  # flat
        a, r = min(n, secs(0.005)), min(n, secs(0.01))
        e[:a] = np.linspace(0, 1, a)
        e[-r:] *= np.linspace(1, 0, r)
    return e


def harmonic_source(f0, tilt):
    ph = np.cumsum(2 * np.pi * f0 / SR)
    out = np.zeros_like(f0)
    kmax = int(0.45 * SR / max(np.min(f0), 40))
    for k in range(1, kmax + 1):
        m = (k * f0) < 0.45 * SR
        if not m.any():
            break
        out += np.where(m, np.sin(k * ph), 0.0) / k ** tilt
    return out / (np.max(np.abs(out)) + 1e-9)


def formant_filter(src, FG, bw_scale=1.0, block=256):
    n = len(src)
    out = np.zeros(n)
    nf = FG.shape[1] // 2
    zis = [np.zeros(2) for _ in range(nf)]
    for s in range(0, n, block):
        e = min(n, s + block)
        m = (s + e) // 2
        for i in range(nf):
            f = min(FG[m, i], SR * 0.45)
            g = FG[m, nf + i]
            b, a = signal.iirpeak(f, f / (BW[i] * bw_scale), fs=SR)
            y, zis[i] = signal.lfilter(b, a, src[s:e], zi=zis[i])
            out[s:e] += g * y
    return out


def voice(segs, seed=0, jitter=0.015, breath=0.08, tilt=1.15, fscale=1.0, bw_scale=1.0, trans=0.4):
    r = rng(seed)
    f0s, vs, ns, amps, FGs = [], [], [], [], []
    prev_v = None
    prev_f = None
    for sg in segs:
        n = secs(sg["dur"])
        if n <= 0:
            continue
        t = np.arange(n) / SR
        u = t / sg["dur"]
        fa, fb = sg.get("f0", (prev_f or 300, prev_f or 300))
        f0 = fa * (fb / fa) ** u
        vib = sg.get("vib")
        if vib:
            f0 = f0 * (1 + vib[1] * np.sin(2 * np.pi * vib[0] * t + r.uniform(0, 6.28)) * np.clip(t / 0.15, 0, 1))
        prev_f = fb
        va, vb = sg.get("v", (prev_v or "a", prev_v or "a"))
        if prev_v and sg.get("glide", True):
            va = prev_v if "v" not in sg else sg["v"][0]
        Fa, Ga = np.array(VOWELS[va][0]) * fscale, np.array(VOWELS[va][1])
        Fb, Gb = np.array(VOWELS[vb][0]) * fscale, np.array(VOWELS[vb][1])
        k = np.clip(u / trans, 0, 1)[:, None]
        FGs.append(np.concatenate([Fa + (Fb - Fa) * k, Ga + (Gb - Ga) * k], 1))
        prev_v = vb
        f0s.append(f0)
        amps.append(_env(sg.get("env", "syll"), n) * sg.get("amp", 1.0))
        vs.append(np.full(n, sg.get("voiced", 1.0)))
        ns.append(np.full(n, sg.get("noise", 0.1)))
    f0 = np.concatenate(f0s)
    N = len(f0)
    jit = lp(r.standard_normal(N), 25)
    jit /= np.std(jit) + 1e-9
    f0 = f0 * (1 + jitter * jit)
    V = lp(np.concatenate(vs), 60)
    NL = lp(np.concatenate(ns), 60)
    src_v = harmonic_source(f0, tilt)
    shim = 1 + 0.08 * (lp(r.standard_normal(N), 40) / 0.05)
    src_n = hp(r.standard_normal(N), 250) * 0.35
    src = src_v * V * np.clip(shim, 0.6, 1.4) + src_n * (NL + breath * V)
    y = formant_filter(src, np.concatenate(FGs), bw_scale)
    y *= lp(np.concatenate(amps), 200)
    return y


# ============================================================ generic sfx parts
def thump(f0=70, f1=45, dur=0.5, decay=0.12, noise_lp=300, noise_amt=0.5, seed=0):
    t = tt(dur)
    f = f1 + (f0 - f1) * np.exp(-t / 0.05)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay)
    n = lp(white(len(t), seed), noise_lp) * np.exp(-t / (decay * 0.35))
    n /= np.max(np.abs(n)) + 1e-9
    return s + noise_amt * n


def click(dur=0.02, lo=2000, hi=9000, decay=0.002, seed=0):
    t = tt(dur)
    return bp(white(len(t), seed), lo, hi) * np.exp(-t / decay)


def modal(f, partials, decays, amps, dur, seed=0):
    t = tt(dur)
    r = rng(seed)
    y = np.zeros(len(t))
    for p, d, a in zip(partials, decays, amps):
        y += a * np.sin(2 * np.pi * f * p * t + r.uniform(0, 6.28)) * np.exp(-t / d)
    return y


def metal_hit(f, dur=0.6, seed=0, bright=1.0):
    return modal(f, [1, 2.76, 5.4, 8.93], [0.35, 0.2, 0.1, 0.05],
                 [1, 0.6 * bright, 0.4 * bright, 0.25 * bright], dur, seed) + 0.3 * click(dur, 3000, 12000, 0.002, seed)


def wood_hit(f=300, dur=0.3, seed=0, damp=1.0):
    y = modal(f, [1, 2.3, 4.1, 6.7], [0.06 * damp, 0.03 * damp, 0.015, 0.008], [1, 0.5, 0.3, 0.15], dur, seed)
    t = tt(dur)
    n = lp(white(len(t), seed + 7), 3000) * np.exp(-t / 0.006)
    return y + 0.6 * n / (np.max(np.abs(n)) + 1e-9)


def stick_slip(dur, rate0, rate1, seed, jitter=0.2, env=None):
    r = rng(seed)
    N = secs(dur)
    x = np.zeros(N)
    t = 0.0
    while t < dur:
        u = t / dur
        rate = max(5.0, (rate0 + (rate1 - rate0) * u) * (1 + r.normal(0, jitter)))
        i = int(t * SR)
        if i < N:
            x[i] += r.uniform(0.4, 1.0) * (env(u) if env else 1.0)
        t += 1.0 / rate
    return x


def creak(dur, rate0, rate1, freqs, seed, q=25, env=None):
    x = stick_slip(dur, rate0, rate1, seed, 0.25, env)
    y = np.zeros_like(x)
    for f, g in freqs:
        y += peak(x, f, q) * g
    y = lp(y, 6000)
    e = np.ones(len(y))
    a, b = int(len(y) * 0.1), int(len(y) * 0.25)
    e[:a] = np.linspace(0, 1, a)
    e[-b:] = np.linspace(1, 0, b)
    return y * e


def noise_burst(dur, lo, hi, attack=0.005, decay=0.1, seed=0):
    t = tt(dur)
    e = np.minimum(t / max(attack, 1e-4), 1) * np.exp(-t / decay)
    return bp(white(len(t), seed), lo, hi) * e


# ============================================================ music helpers
NOTE = {}
for octv in range(0, 8):
    for i, nm in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]):
        NOTE[f"{nm}{octv}"] = 440.0 * 2 ** ((octv * 12 + i - 57) / 12)
NOTE.update({k.replace("A#", "Bb").replace("D#", "Eb").replace("G#", "Ab"): v for k, v in list(NOTE.items())})

MELODY = [  # (note, beats) -- D minor lullaby (original)
    ("A4", 1), ("F4", 1), ("E4", 1), ("D4", 1),
    ("E4", 1.5), ("F4", 0.5), ("G4", 1), ("E4", 1),
    ("F4", 1), ("D4", 1), ("C#4", 1), ("A3", 1),
    ("D4", 3), (None, 1),
    ("A4", 1), ("Bb4", 1), ("A4", 1), ("F4", 1),
    ("G4", 1.5), ("F4", 0.5), ("E4", 2),
    ("F4", 1), ("E4", 1), ("D4", 1), ("C#4", 1),
    ("D4", 4),
]
BASS = ["D3", "A2", "D3", "D3", "Bb2", "G2", "A2", "D3"]
MAJOR = {"F4": "F#4", "Bb4": "B4", "F3": "F#3"}


def shift(note, octaves):
    if note is None:
        return None
    nm, o = note[:-1], int(note[-1])
    return f"{nm}{o + octaves}"


def piano(f, dur, vel=0.7, seed=0):
    t = tt(dur)
    r = rng(seed)
    y = np.zeros(len(t))
    d0 = 2.8 * (220.0 / f) ** 0.5
    B = 0.0004
    for k in range(1, 14):
        fk = k * f * math.sqrt(1 + B * k * k)
        if fk > 12000:
            break
        a = vel / k ** 1.4
        d = d0 / (1 + 0.55 * k)
        for det in (-0.0006, 0.0006):
            y += a * np.sin(2 * np.pi * fk * (1 + det) * t + r.uniform(0, 6.28)) * np.exp(-t / d)
    y += 0.15 * vel * lp(white(len(t), seed), 3000) * np.exp(-t / 0.006)
    rel = secs(0.08)
    y[-rel:] *= np.linspace(1, 0, rel)
    return y


def musicbox_note(f, dur, vel=0.7, seed=0):
    y = modal(f, [1, 2.0, 4.2, 9.1], [1.4, 0.35, 0.18, 0.06], [1, 0.12, 0.3, 0.12], dur, seed) * vel
    y += 0.12 * vel * click(dur, 3000, 12000, 0.0015, seed)
    return y


def saw(f, n, seed=0):
    t = np.arange(n) / SR
    ph = rng(seed).uniform(0, 1)
    return signal.sawtooth(2 * np.pi * (f * t + ph))


def pad(freqs, dur, seed=0, cutoff=900, attack=2.0, release=3.0):
    n = secs(dur)
    y = np.zeros(n)
    for i, f in enumerate(freqs):
        for det in (-0.004, 0.0, 0.004):
            y += saw(f * (1 + det), n, seed + i * 7 + int(det * 1e4)) * 0.3
    y = lp(y, cutoff, 2)
    e = np.ones(n)
    a, r = secs(attack), secs(release)
    e[:a] = np.sin(np.linspace(0, math.pi / 2, a)) ** 2
    e[-r:] *= np.cos(np.linspace(0, math.pi / 2, r)) ** 2
    return y * e


def taiko(seed=0, big=1.0):
    y = thump(88 * big, 46, 0.9, 0.28, 900, 0.35, seed)
    nb = noise_burst(0.2, 300, 3000, 0.001, 0.03, seed + 3)
    y[:len(nb)] += 0.4 * nb
    return y


def strings_trem(freqs, dur, trem=11.0, seed=0):
    n = secs(dur)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for i, f in enumerate(freqs):
        vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t + i)
        ph = np.cumsum(f * vib / SR)
        y += signal.sawtooth(2 * np.pi * (ph + 0.1 * i))
    y = bp(y, 400, 7000)
    y *= 0.55 + 0.45 * np.sin(2 * np.pi * trem * t) ** 2
    return y


def gong(dur=7.0, seed=0, f=68.0):
    t = tt(dur)
    bend = 1 + 0.02 * np.exp(-t / 0.4) - 0.01 * (1 - np.exp(-t / 2.0))
    y = np.zeros(len(t))
    for p, d, a in [(1.0, 6.0, 1.0), (1.012, 6.0, 0.8), (2.0, 3.5, 0.35), (2.36, 3.0, 0.3), (2.91, 2.2, 0.25),
                    (4.1, 1.4, 0.15), (5.6, 0.9, 0.1), (7.3, 0.6, 0.06)]:
        ph = np.cumsum(f * p * bend / SR)
        y += a * np.sin(2 * np.pi * ph) * np.exp(-t / d)
    y *= np.minimum(t / 0.01, 1)
    y += 0.2 * lp(white(len(t), seed), 800) * np.exp(-t / 0.05)
    return y


# ============================================================ GHOST VOICE
def ghost_laugh(seed, base, n_syl, final_dur):
    r = rng(seed)
    segs = [dict(dur=0.05, env="sil", amp=0, v=("i", "i"), f0=(base, base))]
    for i in range(n_syl):
        f = base * (1 + 0.022 * i) * r.uniform(0.98, 1.03)
        d = max(0.085, 0.15 - 0.006 * i)
        segs.append(dict(dur=0.03, f0=(f, f), v=("i", "i"), voiced=0.0, noise=1.0, amp=0.35, env="flat"))
        segs.append(dict(dur=d, f0=(f * 1.06, f * 0.86), v=("i", "i"), voiced=1.0, noise=0.07, amp=1.0, env="syll", vib=(9, 0.012)))
        segs.append(dict(dur=r.uniform(0.05, 0.08), env="sil", amp=0.0, v=("i", "i"), f0=(f, f)))
    f = base * (1 + 0.022 * n_syl)
    segs.append(dict(dur=0.05, f0=(f, f), v=("i", "i"), voiced=0.0, noise=1.0, amp=0.35, env="flat"))
    segs.append(dict(dur=final_dur, f0=(f * 1.12, f * 0.7), v=("i", "e"), voiced=1.0, noise=0.2, amp=1.0, env="long", vib=(5.2, 0.045)))
    a = voice(segs, seed, jitter=0.02, breath=0.1, tilt=1.0, bw_scale=0.8)
    b = voice(segs, seed + 1, jitter=0.025, breath=0.1, tilt=1.05, bw_scale=0.9, fscale=1.04)
    b = np.concatenate([np.zeros(secs(0.014)), b])[:len(a)]
    y = a + 0.55 * b
    # wavering tremolo on the tail
    t = np.arange(len(y)) / SR
    y *= 1 - 0.25 * np.clip((t - (len(y) / SR - final_dur)) / 0.3, 0, 1) * (0.5 + 0.5 * np.sin(2 * np.pi * 7 * t))
    y = np.tanh(1.2 * y / np.max(np.abs(y))) / np.tanh(1.2)
    return reverb(y, 1.4, 0.2, 0.03, seed + 5, 6000)


def make_whisper(seed, dur, gain_var=True):
    r = rng(seed)
    segs = []
    t = 0.0
    cons_map = {"s": "S", "sh": "X", "f": "F", "k": "K", "t": "K", "h": None}
    while t < dur:
        nsyl = int(r.integers(3, 8))
        for _ in range(nsyl):
            c = r.choice(["s", "sh", "h", "k", "t", "f", "-", "-"])
            v = str(r.choice(["a", "i", "u", "e", "o"]))
            if c in ("k", "t"):
                segs.append(dict(dur=0.03, env="sil", amp=0, v=(v, v), voiced=0))
                segs.append(dict(dur=0.02, v=("K", "K"), voiced=0, noise=1, amp=0.8, env="flat"))
                t += 0.05
            elif c != "-" and cons_map.get(c):
                d = r.uniform(0.05, 0.11)
                segs.append(dict(dur=d, v=(cons_map[c], cons_map[c]), voiced=0, noise=1, amp=0.55, env="flat"))
                t += d
            d = r.uniform(0.09, 0.2)
            segs.append(dict(dur=d, v=(v, v), voiced=0.0, noise=1.0, amp=r.uniform(0.6, 1.0) if gain_var else 1.0, env="syll"))
            t += d
        g = r.uniform(0.2, 0.7)
        segs.append(dict(dur=g, env="sil", amp=0, voiced=0))
        t += g
    return voice(segs, seed, breath=0.0, fscale=1.1, bw_scale=1.7, trans=0.25)


def whisper_word(seed, word):
    """Very rough whispered words."""
    S = []

    def add(dur, v, amp=1.0, env="syll"):
        S.append(dict(dur=dur, v=v, voiced=0.0, noise=1.0, amp=amp, env=env))

    def sil(d):
        S.append(dict(dur=d, env="sil", amp=0, voiced=0))

    if word == "ryan":  # "rye-en"
        add(0.07, ("r", "r"), 0.7, "flat")
        add(0.28, ("r", "a"))
        add(0.13, ("a", "i"), 0.9)
        add(0.06, ("i", "e"), 0.8, "flat")
        add(0.36, ("e", "n"), 1.0, "long")
    elif word == "laura":  # "law-ra"
        add(0.07, ("l", "l"), 0.7, "flat")
        add(0.3, ("l", "o"))
        add(0.06, ("r", "r"), 0.6, "flat")
        add(0.42, ("r", "a"), 1.0, "long")
    elif word == "gohome":  # "go home", the m drawn out
        sil(0.03)
        add(0.025, ("K", "K"), 0.6, "flat")
        add(0.22, ("o", "u"))
        sil(0.05)
        add(0.07, ("F", "F"), 0.35, "flat")
        add(0.26, ("o", "u"))
        add(0.42, ("m", "m"), 0.8, "long")
    elif word == "mybaby":  # "my ba-by", the last vowel drawn out
        add(0.08, ("m", "m"), 0.6, "flat")
        add(0.3, ("a", "i"))
        sil(0.07)
        add(0.02, ("K", "K"), 0.55, "flat")
        add(0.24, ("e", "i"))
        sil(0.05)
        add(0.02, ("K", "K"), 0.55, "flat")
        add(0.65, ("i", "i"), 1.0, "long")
    y = voice([dict(dur=0.1, env="sil", amp=0, voiced=0)] + S, seed, breath=0.0, fscale=1.08, bw_scale=1.5, trans=0.3)
    return y


def ghost_hum(seed, bars=4, bpm=56):
    beat = 60.0 / bpm
    segs = [dict(dur=0.35, v=("u", "u"), voiced=0, noise=0.6, amp=0.25, env="swell", f0=(300, 300))]
    detune = 2 ** (-14 / 1200)
    prev = NOTE["A4"] * detune
    beats_total = 0
    for nm, b in MELODY:
        if beats_total >= bars * 4:
            break
        beats_total += b
        d = b * beat
        if nm is None:
            segs.append(dict(dur=d * 0.6, env="sil", amp=0, voiced=0, f0=(prev, prev)))
            segs.append(dict(dur=d * 0.4, v=("u", "u"), voiced=0, noise=0.6, amp=0.2, env="swell", f0=(prev, prev)))
            continue
        f = NOTE[nm] * detune
        g = min(0.08, d * 0.3)
        segs.append(dict(dur=g, f0=(prev, f), v=("m", "m"), voiced=1, noise=0.05, amp=0.9, env="flat"))
        vow = ("m", "u") if b >= 1.5 else ("m", "m")
        segs.append(dict(dur=d - g, f0=(f, f * 0.995), v=vow, voiced=1, noise=0.06, amp=1.0, env="flat", vib=(5.3, 0.012)))
        prev = f
    y = voice(segs, seed, jitter=0.01, breath=0.12, tilt=1.4, trans=0.5)
    return reverb(y, 2.6, 0.42, 0.03, seed + 9, 4500)


def ghost_scream(seed):
    segs = [dict(dur=0.05, f0=(650, 1100), v=("a", "a"), voiced=1, noise=0.5, amp=0.7, env="flat"),
            dict(dur=0.85, f0=(1150, 1380), v=("a", "a"), voiced=1, noise=0.35, amp=1.0, env="flat", vib=(11, 0.05)),
            dict(dur=0.9, f0=(1350, 560), v=("a", "o"), voiced=1, noise=0.4, amp=1.0, env="long", vib=(8, 0.06))]
    layers = []
    for i, (fs, js) in enumerate([(1.0, 0.05), (0.96, 0.06), (1.05, 0.07)]):
        sg = [dict(s, f0=(s["f0"][0] * fs, s["f0"][1] * fs)) for s in segs]
        layers.append(voice(sg, seed + i, jitter=js, breath=0.12, tilt=0.85, bw_scale=1.0))
    n = max(len(x) for x in layers)
    L = np.zeros(n)
    R = np.zeros(n)
    for i, x in enumerate(layers):
        x = np.pad(x, (0, n - len(x)))
        L += x * (1.0 if i != 2 else 0.6)
        R += x * (1.0 if i != 1 else 0.6)
    t = np.arange(n) / SR
    env = np.minimum(t / 0.02, 1) * np.exp(-np.maximum(t - 1.1, 0) / 0.35)
    scr = (saw(2650, n, seed) + saw(2790, n, seed + 1)) * (0.5 + 0.5 * np.sin(2 * np.pi * 23 * t)) * env
    scr = bp(scr, 1500, 6000) * 0.12
    hiss = bp(white(n, seed + 4), 1500, 7000) * env * 0.12
    boom = np.pad(thump(60, 32, 1.0, 0.35, 200, 0.4, seed), (0, n))[:n] * 1.4
    m = max(np.max(np.abs(L)), np.max(np.abs(R)))
    L = np.tanh(1.8 * (L / m + scr + hiss + boom)) / np.tanh(1.8)
    R = np.tanh(1.8 * (R / m + scr * 0.9 + hiss + boom)) / np.tanh(1.8)
    l = reverb(L, 1.3, 0.22, 0.01, seed + 11)
    r = reverb(R, 1.3, 0.22, 0.015, seed + 12)
    k = min(len(l), len(r))
    return np.stack([l[:k], r[:k]], -1)


def ghost_wail(seed):
    segs = [dict(dur=0.12, f0=(470, 470), v=("u", "u"), voiced=0, noise=0.8, amp=0.3, env="flat"),
            dict(dur=1.2, f0=(470, 700), v=("u", "a"), voiced=1, noise=0.25, amp=1.0, env="swell", vib=(5, 0.03)),
            dict(dur=1.6, f0=(700, 420), v=("a", "u"), voiced=1, noise=0.28, amp=1.0, env="long", vib=(5.5, 0.04))]
    a = voice(segs, seed, jitter=0.02, breath=0.25, tilt=1.1, trans=0.8)
    b = voice([dict(s, f0=(s["f0"][0] * 1.5, s["f0"][1] * 1.5)) for s in segs], seed + 1, jitter=0.03, breath=0.25, tilt=1.2, trans=0.8)
    return reverb(a + 0.25 * b, 2.8, 0.45, 0.04, seed + 3)


def baby_cry(seed):
    r = rng(seed)
    segs = [dict(dur=0.2, env="sil", amp=0, voiced=0, v=("u", "u"), f0=(450, 450))]
    for i in range(3):
        f = r.uniform(440, 520)
        segs.append(dict(dur=0.08, f0=(f * 0.9, f), v=("u", "a"), voiced=1, noise=0.15, amp=0.7, env="flat"))
        segs.append(dict(dur=0.45, f0=(f, f * 1.12), v=("a", "a"), voiced=1, noise=0.15, amp=1.0, env="flat", vib=(7, 0.02)))
        segs.append(dict(dur=0.35, f0=(f * 1.12, f * 0.85), v=("a", "e"), voiced=1, noise=0.18, amp=1.0, env="long"))
        segs.append(dict(dur=0.06, env="sil", amp=0, voiced=0))
        segs.append(dict(dur=0.28, v=("i", "i"), voiced=0, noise=1.0, amp=0.22, env="swell"))
        segs.append(dict(dur=0.1, env="sil", amp=0, voiced=0))
    a = voice(segs, seed, jitter=0.045, breath=0.15, tilt=1.0, fscale=1.35, bw_scale=1.1)
    sub = voice([dict(s, f0=(s.get("f0", (400, 400))[0] * 0.5, s.get("f0", (400, 400))[1] * 0.5)) for s in segs],
                seed + 1, jitter=0.05, breath=0.1, tilt=1.0, fscale=1.35)
    y = lp(a + 0.18 * sub, 3800)
    return reverb(y, 1.7, 0.42, 0.04, seed + 2, 3500)


def sob(seed):
    r = rng(seed)
    segs = [dict(dur=0.1, env="sil", amp=0, voiced=0, v=("u", "u"), f0=(380, 380))]
    for k in range(2):
        for i in range(4):
            f = r.uniform(360, 420)
            segs.append(dict(dur=0.05, v=("u", "u"), voiced=0, noise=1, amp=0.3, env="flat", f0=(f, f)))
            segs.append(dict(dur=0.12, f0=(f, f * 0.82), v=("u", "u"), voiced=1, noise=0.25, amp=1.0, env="syll"))
            segs.append(dict(dur=r.uniform(0.06, 0.12), env="sil", amp=0, voiced=0))
        for i in range(3):
            segs.append(dict(dur=0.07, v=("i", "i"), voiced=0, noise=1, amp=0.25, env="syll"))
            segs.append(dict(dur=0.04, env="sil", amp=0, voiced=0))
        segs.append(dict(dur=1.0, f0=(430, 320), v=("u", "o"), voiced=1, noise=0.3, amp=0.9, env="long", vib=(6, 0.04)))
        segs.append(dict(dur=0.3, env="sil", amp=0, voiced=0))
    y = voice(segs, seed, jitter=0.03, breath=0.25, tilt=1.2)
    return reverb(y, 2.2, 0.4, 0.03, seed + 1, 4000)


def ghost_breath(seed):
    """A slow, wet exhale right at the ear, then a faint catch in the throat."""
    r = rng(seed)
    segs = [dict(dur=0.15, env="sil", amp=0, voiced=0, v=("a", "a"), f0=(160, 160)),
            dict(dur=0.5, v=("u", "a"), voiced=0, noise=1.0, amp=0.55, env="swell"),
            dict(dur=1.1, v=("a", "u"), voiced=0.08, noise=1.0, amp=1.0, env="long", f0=(140, 110)),
            dict(dur=0.25, env="sil", amp=0, voiced=0),
            dict(dur=0.18, f0=(170, 120), v=("u", "u"), voiced=0.5, noise=0.6, amp=0.35, env="syll")]
    y = voice(segs, seed, jitter=0.06, breath=0.4, tilt=1.4, fscale=0.9, bw_scale=1.4)
    # saliva crackle
    n = len(y)
    cr = np.zeros(n)
    for k in range(18):
        place(cr, click(0.004, 2500, 7000, 0.0008, seed + 10 + k) * r.uniform(0.05, 0.18), r.uniform(0.6, 1.6))
    y = lp(y, 5000) + cr
    return reverb_st(y, 0.6, 0.12, 0.005, seed + 2, 6000)


def ghost_skip(seed):
    """Stop-motion lurch: a reversed breathy swell slammed shut, tape crackle."""
    n = secs(0.42)
    t = np.arange(n) / SR
    w = make_whisper(seed, 0.6)[:n]
    w = np.pad(w, (0, max(0, n - len(w))))[:n][::-1]
    env = (t / t[-1]) ** 3
    x = w * env * 1.6
    x += bp(white(n, seed + 1), 300, 3000) * env * 0.5
    stutter = (np.floor(t * 60) % 2 == 0).astype(float) * (t > 0.25)
    x = x * (1.0 - 0.8 * stutter)
    hit = thump(90, 40, 0.25, 0.05, 900, 0.8, seed + 2)
    y = np.zeros(secs(0.75))
    place(y, x, 0.0)
    place(y, hit * 0.9, 0.4)
    place(y, click(0.01, 1500, 9000, 0.002, seed + 3) * 0.8, 0.4)
    return np.tanh(2.0 * y) * 0.8


def power_down(seed):
    """Mains hum sagging to nothing as the lights in the hall die."""
    n = secs(2.2)
    t = np.arange(n) / SR
    f = 100.0 * np.exp(-t * 0.9) + 18.0
    ph = 2 * np.pi * np.cumsum(f) / SR
    hum = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sign(np.sin(3 * ph)) * 0.3
    env = np.minimum(t / 0.05, 1) * np.exp(-t / 0.9)
    buzz = bp(white(n, seed), 2000, 6000) * np.exp(-t / 0.15) * 0.3
    y = hum * env * 0.6 + buzz
    return reverb(lp(y, 4000), 1.4, 0.3, 0.01, seed + 1)


def candle_snuff(seed):
    """A cold puff snuffs a candle: soft breathy whoosh, then a tiny wick hiss."""
    n = secs(0.7)
    t = np.arange(n) / SR
    puff = bp(white(n, seed), 150, 1800) * np.minimum(t / 0.03, 1) * np.exp(-t / 0.11)
    hiss = bp(white(n, seed + 1), 3000, 9000) * np.exp(-np.maximum(t - 0.05, 0) / 0.07) * (t > 0.05) * 0.25
    return reverb(lp(puff, 2500) + hiss, 0.8, 0.2, 0.01, seed + 2)


def scare_hit(seed):
    """Jump-scare impact: sub drop, metallic screech and a burst of noise."""
    n = secs(2.4)
    t = np.arange(n) / SR
    boom = np.pad(thump(55, 28, 1.6, 0.5, 300, 0.6, seed), (0, n))[:n] * 1.6
    scr = (saw(1900, n, seed) + saw(2015, n, seed + 1) + saw(3150, n, seed + 2) * 0.5)
    scr = bp(scr, 1200, 7000) * np.exp(-t / 0.5) * (0.6 + 0.4 * np.sin(2 * np.pi * 31 * t)) * 0.35
    burst = bp(white(n, seed + 3), 400, 9000) * np.exp(-t / 0.12) * 0.9
    y = np.tanh(2.2 * (boom + scr + burst)) * 0.9
    return reverb_st(y, 1.6, 0.3, 0.01, seed + 4)


# ============================================================ BUILD
def build_ghost():
    print("[ghost]")
    write("ghost_laugh", ghost_laugh(11, 640, 9, 1.6))
    write("ghost_laugh2", ghost_laugh(23, 600, 6, 1.2))
    w = make_whisper(31, 9.0)
    write("ghost_whisper_loop", loopify(reverb(w, 1.2, 0.3, 0.02, 3, tail=True)[:len(w)], 0.8), loop=True)
    for i, word in enumerate(["ryan", "laura", "gohome", "mybaby"]):
        y = whisper_word(40 + i, word)
        y = np.concatenate([y, np.zeros(secs(0.4))])
        write("whisper_" + word, reverb_st(y, 1.4, 0.35, 0.02, 60 + i))
    write("whisper_close", reverb_st(make_whisper(70, 2.4), 1.0, 0.25, 0.01, 71))
    write("ghost_hum", ghost_hum(80))
    write("ghost_scream", ghost_scream(90), peak_db=-0.3)
    write("ghost_wail", ghost_wail(100))
    write("baby_cry", baby_cry(110))
    write("ghost_sob", sob(120))
    write("ghost_breath", ghost_breath(130))
    write("ghost_skip", ghost_skip(140))
    write("power_down", power_down(150))
    write("scare_hit", scare_hit(160), peak_db=-0.3)
    write("candle_snuff", candle_snuff(170), peak_db=-4.0)


def build_player():
    print("[player]")
    t = tt(0.9)
    hb = np.zeros(len(t))
    place(hb, thump(62, 38, 0.35, 0.09, 140, 0.5, 1), 0.0, 1.0)
    place(hb, thump(70, 42, 0.35, 0.08, 140, 0.45, 2), 0.29, 0.75)
    write("heartbeat", lp(hb, 220))
    # panting breath loop (2 cycles)
    n = secs(3.2)
    br = np.zeros(n)
    for c in range(2):
        t0 = c * 1.6
        ins = noise_burst(0.42, 1000, 4000, 0.3, 0.2, 10 + c)
        ins *= np.linspace(0.6, 1.0, len(ins))
        exs = noise_burst(0.6, 500, 2500, 0.02, 0.22, 20 + c)
        place(br, peak(ins, 1800, 2) * 0.6 + ins * 0.4, t0 + 0.05, 0.6)
        place(br, peak(exs, 900, 2) * 0.6 + exs * 0.4, t0 + 0.55, 1.0)
    write("breath_heavy", br, loop=True)
    for i in range(4):
        r = rng(200 + i)
        y = np.zeros(secs(0.35))
        place(y, wood_hit(r.uniform(95, 140), 0.3, 200 + i, 1.2), 0.0, 1.0)
        place(y, wood_hit(r.uniform(160, 220), 0.25, 210 + i, 0.8), r.uniform(0.03, 0.05), 0.45)
        if i % 2 == 0:
            place(y, creak(0.18, 70, 50, [(620, 1), (1240, 0.4)], 220 + i, q=18) * 0.25, 0.05)
        write(f"step_wood{i + 1}", lp(y, 3500))
    for i in range(3):
        y = np.zeros(secs(0.3))
        place(y, click(0.06, 600, 7000, 0.008, 300 + i), 0.0, 1.0)
        place(y, noise_burst(0.12, 1500, 6000, 0.005, 0.03, 310 + i) * 0.4, 0.02)
        place(y, thump(110, 70, 0.15, 0.03, 500, 0.3, 320 + i) * 0.5, 0.0)
        write(f"step_stone{i + 1}", y)
    for i in range(3):
        y = np.zeros(secs(0.4))
        place(y, noise_burst(0.25, 80, 900, 0.01, 0.06, 330 + i), 0.0, 1.0)
        sq = bp(white(secs(0.2), 340 + i), 250, 900) * np.exp(-tt(0.2) / 0.05)
        place(y, peak(sq, 450 + 80 * i, 6), 0.04, 0.5)
        place(y, noise_burst(0.1, 2000, 7000, 0.002, 0.02, 350 + i) * 0.3, 0.0)
        write(f"step_mud{i + 1}", y)
    y = np.zeros(secs(0.12))
    place(y, click(0.02, 1500, 6000, 0.002, 400), 0.0)
    place(y, click(0.02, 1200, 5000, 0.003, 401), 0.06, 0.7)
    write("flashlight_click", y)
    y = np.zeros(secs(0.25))
    for k, f in enumerate((2400, 3000)):
        tb = tt(0.05)
        place(y, np.sin(2 * np.pi * f * tb) * 0.5, k * 0.09)
    write("camera_beep", y)


def build_items():
    print("[items/doors]")
    y = np.zeros(secs(0.5))
    place(y, noise_burst(0.3, 800, 5000, 0.02, 0.08, 500) * (0.6 + 0.4 * np.sin(np.linspace(0, 30, secs(0.3)))), 0.0, 0.6)
    place(y, click(0.03, 1500, 6000, 0.003, 501), 0.22, 0.8)
    write("pickup", y)
    y = np.zeros(secs(1.0))
    for k in range(3):
        place(y, metal_hit(1900 + 300 * k, 0.6, 510 + k), 0.03 + k * 0.09, 0.6 - 0.12 * k)
    write("pickup_key", reverb(y, 0.6, 0.15))
    y = np.zeros(secs(0.7))
    r = rng(520)
    for k in range(24):
        place(y, click(0.03, 2000, 9000, r.uniform(0.002, 0.008), 521 + k), r.uniform(0, 0.55), r.uniform(0.2, 1.0))
    write("paper", y)
    y = np.zeros(secs(0.4))
    place(y, click(0.03, 1000, 5000, 0.004, 530), 0.0)
    place(y, metal_hit(1200, 0.2, 531, 0.5) * 0.3, 0.12)
    place(y, click(0.03, 800, 4000, 0.004, 532), 0.18)
    write("battery_insert", y)
    y = np.zeros(secs(0.9))
    place(y, noise_burst(0.25, 2500, 8000, 0.05, 0.08, 540) * 0.4, 0.0)
    place(y, metal_hit(1400, 0.4, 541, 0.6), 0.3, 0.6)
    place(y, wood_hit(180, 0.3, 542, 1.5), 0.32, 0.8)
    write("door_unlock", reverb(y, 0.7, 0.15))
    y = np.zeros(secs(0.8))
    for k in range(4):
        place(y, metal_hit(850 + 40 * k, 0.15, 550 + k, 0.5) * 0.5, k * 0.11)
        place(y, wood_hit(140, 0.15, 560 + k, 0.7) * 0.7, k * 0.11 + 0.01)
    write("door_locked", reverb(y, 0.6, 0.15))
    y = np.zeros(secs(1.6))
    cr = creak(1.35, 38, 95, [(420, 1.0), (830, 0.7), (1250, 0.5), (2300, 0.25)], 571, q=22)
    place(y, click(0.04, 1500, 7000, 0.004, 570) * 0.12, 0.0)
    place(y, cr / np.max(np.abs(cr)), 0.08, 1.0)
    write("door_open", reverb(y, 0.8, 0.18))
    y = np.zeros(secs(1.1))
    place(y, creak(0.35, 80, 50, [(520, 1.0), (1040, 0.5)], 580, q=20) * 0.5, 0.0)
    place(y, thump(80, 50, 0.5, 0.1, 400, 0.6, 581), 0.3, 1.0)
    place(y, click(0.04, 1500, 7000, 0.004, 582) * 0.6, 0.31)
    write("door_close", reverb(y, 0.9, 0.2))
    y = np.zeros(secs(2.2))
    place(y, thump(75, 38, 0.9, 0.2, 500, 0.9, 590), 0.0, 1.0)
    for k in range(5):
        place(y, metal_hit(1100 + 90 * k, 0.12, 591 + k, 0.5) * 0.2, 0.04 + 0.05 * k)
    write("door_slam", reverb(y, 1.6, 0.3), peak_db=-0.5)
    y = np.zeros(secs(0.9))
    place(y, creak(0.6, 60, 130, [(650, 1.0), (1300, 0.6), (2400, 0.3)], 600, q=22), 0.0)
    place(y, noise_burst(0.25, 800, 4000, 0.02, 0.06, 601) * 0.3, 0.45)
    write("wardrobe", y)


def dread_drone(D=26.0, XF=4.0):
    """The night thickening: a dissonant low cluster that breathes, a far-off
    moan in the walls, and now and then two glassy tones rubbing together.
    Mixed in louder the further the story goes."""
    n = secs(D + XF)
    t = np.arange(n) / SR
    out = []
    for ch in range(2):
        cl = np.zeros(n)
        for i, f in enumerate([73.4, 77.8, 110.0, 116.5, 146.8]):
            am = 0.5 + 0.5 * smoothrand(n, 0.07, 800 + i + 10 * ch)
            wob = 1 + 0.002 * smoothrand(n, 0.12, 820 + i + 10 * ch)
            cl += np.sin(2 * np.pi * np.cumsum(f * wob) / SR) * am / (1 + 0.5 * i)
        cl = lp(cl, 420)
        # a moan: noise through the formants of a long "oh", swelling slowly
        src = pink(n, 840 + ch)
        moan = peak(src, 480, 6) + 0.6 * peak(src, 880, 7) + 0.2 * peak(src, 2600, 9)
        moan = bp(moan, 200, 3000) * (0.5 + 0.5 * smoothrand(n, 0.06, 850 + ch)) ** 2
        cl /= np.std(cl) + 1e-9
        moan /= np.std(moan) + 1e-9
        y = cl * 0.5 + moan * 0.22
        # two glass tones a semitone apart, twice in the loop
        for k, (f1, at) in enumerate([(1318.5, 6.0), (1396.9, 15.5)]):
            m = secs(5.0)
            tt2 = np.arange(m) / SR
            env = np.sin(np.pi * tt2 / 5.0) ** 3
            tone = (np.sin(2 * np.pi * f1 * tt2) + 0.5 * np.sin(2 * np.pi * (f1 * 1.006) * tt2)) * env * 0.1
            place(y, tone, at + 0.02 * ch, 1.0)
        out.append(y)
    x = np.stack(out, -1)
    x = reverb_st(x[:, 0] * 0.5 + x[:, 1] * 0.5, 3.0, 0.3, 0.03, 860)[:n] * 0.6 + x * 0.7
    return loopify(x, XF)


def build_world():
    print("[world]")
    # --- house ambience loop (stereo 30 s)
    D = 30.0
    XF = 3.0
    n = secs(D + XF)
    t = np.arange(n) / SR
    drone = np.zeros(n)
    for i, f in enumerate([41.2, 55.0, 61.8, 82.4, 110.3]):
        am = 0.55 + 0.45 * smoothrand(n, 0.15, 700 + i)
        wob = 1 + 0.003 * smoothrand(n, 0.2, 710 + i)
        drone += np.sin(2 * np.pi * np.cumsum(f * wob) / SR) * am / (1 + i * 0.4)
    drone = lp(drone, 220)
    L = drone * 0.5 + bp(pink(n, 720), 110, 600) * (0.35 + 0.65 * (0.5 + 0.5 * smoothrand(n, 0.08, 721))) * 0.9
    R = drone * 0.5 + bp(pink(n, 722), 110, 600) * (0.35 + 0.65 * (0.5 + 0.5 * smoothrand(n, 0.08, 723))) * 0.9
    L += hp(pink(n, 724), 2500) * 0.04
    R += hp(pink(n, 725), 2500) * 0.04
    write("amb_house", loopify(np.stack([L, R], -1), XF), peak_db=-3, loop=True)
    # --- basement ambience
    n = secs(D + XF)
    drone = np.zeros(n)
    for i, f in enumerate([32.7, 36.7, 49.0, 73.4]):
        drone += np.sin(2 * np.pi * np.cumsum(f * (1 + 0.004 * smoothrand(n, 0.1, 730 + i))) / SR) * (0.6 + 0.4 * smoothrand(n, 0.1, 740 + i))
    hum = (np.sin(2 * np.pi * 100 * np.arange(n) / SR) + 0.4 * np.sin(2 * np.pi * 150 * np.arange(n) / SR)) * 0.04
    rumble = lp(brown(n, 750), 90) * (0.5 + 0.5 * smoothrand(n, 0.05, 751))
    L = lp(drone, 200) * 0.6 + rumble * 0.6 + hum + bp(pink(n, 752), 60, 300) * 0.25
    R = lp(drone, 200) * 0.6 + rumble * 0.55 + hum + bp(pink(n, 753), 60, 300) * 0.25
    groan = creak(4.0, 12, 18, [(95, 1.0), (190, 0.6), (300, 0.3)], 754, q=12) * 0.5
    place(L, groan, 9.0, 0.6)
    place(R, groan, 9.03, 0.5)
    write("amb_basement", loopify(np.stack([L, R], -1), XF), peak_db=-3, loop=True)
    write("dread_drone", dread_drone(), peak_db=-3, loop=True)

    # --- rain
    def rain(dur, seed, bright):
        n = secs(dur)
        base = pink(n, seed)
        base = bp(base, 400, 9000) if bright else bp(base, 80, 1400)
        drops = np.zeros(n)
        r = rng(seed + 1)
        rate = 260 if bright else 90
        for _ in range(int(dur * rate)):
            i = int(r.integers(0, n - 800))
            k = int(r.integers(80, 600))
            f = r.uniform(1500, 6000) if bright else r.uniform(300, 1200)
            tk = np.arange(k) / SR
            drops[i:i + k] += np.sin(2 * np.pi * f * tk) * np.exp(-tk / (k / SR / 4)) * r.uniform(0.2, 1.0)
        if not bright:
            drops = lp(drops, 1500)
        return base * (0.8 + 0.2 * smoothrand(n, 0.3, seed + 2)) + drops * (0.35 if bright else 0.5)
    XF = 2.0
    write("rain_outside", loopify(np.stack([rain(22, 800, True), rain(22, 810, True)], -1), XF), peak_db=-3, loop=True)
    write("rain_inside", loopify(np.stack([rain(22, 820, False), rain(22, 830, False)], -1), XF), peak_db=-3, loop=True)

    # --- thunder
    for i in range(2):
        d = 7.0
        n = secs(d)
        t = np.arange(n) / SR
        r = rng(840 + i)
        env = np.zeros(n)
        for _ in range(6):
            c = r.uniform(0.2, 4.5)
            w = r.uniform(0.3, 1.2)
            env += r.uniform(0.4, 1.0) * np.exp(-((t - c) / w) ** 2)
        env *= np.exp(-t / 3.5)
        rum = lp(brown(n, 850 + i), 160) * env
        crack = hp(white(n, 860 + i), 1200) * np.exp(-t / 0.25) * (0.5 if i == 0 else 0.15)
        y = rum + crack
        write(f"thunder{i + 1}", reverb_st(y, 3.0, 0.35, 0.03, 870 + i, 2500))

    # --- house creaks
    for i in range(3):
        r = rng(900 + i)
        y = creak(r.uniform(1.0, 1.8), r.uniform(20, 30), r.uniform(35, 55), [(r.uniform(160, 220), 1.0), (r.uniform(360, 420), 0.7), (r.uniform(600, 700), 0.4)], 900 + i, q=18)
        write(f"creak{i + 1}", reverb(y, 1.2, 0.3))
    y = np.zeros(secs(1.6))
    for k in range(3):
        place(y, wood_hit(170, 0.3, 910 + k, 1.5), k * 0.36, 1.0 - 0.1 * k)
    write("knock_distant", reverb(lp(y, 900), 1.8, 0.45))
    y = np.zeros(secs(3.4))
    r = rng(920)
    tcur = 0.1
    for k in range(9):
        place(y, thump(70, 40, 0.4, 0.08, 250, 0.7, 921 + k), tcur, r.uniform(0.6, 1.0))
        tcur += r.uniform(0.22, 0.34)
    place(y, creak(1.0, 25, 40, [(200, 1), (420, 0.6)], 930, q=15) * 0.4, 1.0)
    write("footsteps_above", reverb(lp(y, 500), 1.2, 0.3))
    for i in range(2):
        tb = tt(0.5)
        f = 900 + 400 * i
        chirp = np.sin(2 * np.pi * np.cumsum(f + 1400 * np.minimum(tb / 0.015, 1)) / SR) * np.exp(-tb / 0.05)
        y = chirp * 0.6 + thump(220, 150, 0.5, 0.03, 400, 0.2, 940 + i) * 0.3
        write(f"drip{i + 1}", reverb(y, 1.6, 0.45, 0.02, 941 + i))
    y = np.zeros(secs(1.3))
    place(y, click(0.02, 3000, 12000, 0.0015, 950) * 1.2, 0.0)
    r = rng(951)
    for k in range(10):
        f = r.uniform(3000, 9000)
        place(y, modal(f, [1, 1.53, 2.1], [r.uniform(0.05, 0.3), 0.08, 0.04], [1, 0.5, 0.3], 0.5, 952 + k) * 0.3, r.uniform(0.0, 0.35))
    write("bulb_pop", reverb(y, 1.0, 0.25))
    y = np.zeros(secs(1.8))
    r = rng(960)
    tcur = 0.0
    for k in range(4):
        place(y, wood_hit(r.uniform(150, 300), 0.4, 961 + k, 1.6), tcur, 1.0 - 0.15 * k)
        tcur += r.uniform(0.08, 0.25)
    place(y, thump(70, 45, 0.6, 0.15, 400, 0.7, 970), 0.02, 0.8)
    write("furniture_fall", reverb(y, 1.2, 0.25))
    y = np.zeros(secs(1.6))
    r = rng(980)
    for k in range(7):
        place(y, noise_burst(0.12, 100, 900, 0.002, 0.035, 981 + k), r.uniform(0.0, 1.0), r.uniform(0.5, 1.0))
    place(y, noise_burst(0.4, 1500, 6000, 0.05, 0.1, 990) * 0.25, 0.1)
    write("books_fall", reverb(y, 1.0, 0.2))
    # wind gust through a window gap
    n = secs(4.5)
    t = np.arange(n) / SR
    w = bp(pink(n, 1000), 300, 3000)
    fc = 900 + 500 * np.sin(np.linspace(0, math.pi, n))
    y = np.zeros(n)
    blk = 1024
    zi = np.zeros(2)
    for s in range(0, n, blk):
        b, a = signal.iirpeak(fc[s], 18, fs=SR)
        seg, zi = signal.lfilter(b, a, w[s:s + blk], zi=zi)
        y[s:s + blk] = seg
    y = (y * 0.8 + w * 0.2) * np.sin(np.linspace(0, math.pi, n)) ** 1.5
    write("wind_gust", to_stereo(y, 1.0))
    # fingernail scratching
    y = np.zeros(secs(2.4))
    r = rng(1010)
    for k in range(3):
        d = r.uniform(0.35, 0.6)
        sc = bp(white(secs(d), 1011 + k), 1800, 7000) * (0.5 + 0.5 * np.abs(smoothrand(secs(d), 40, 1020 + k)))
        sc *= np.sin(np.linspace(0, math.pi, len(sc)))
        sq = creak(d, 300, 500, [(2600, 1), (3900, 0.5)], 1030 + k, q=40) * 0.3
        place(y, sc + sq, 0.1 + k * 0.7)
    write("scratch", reverb(y, 0.9, 0.25))
    # grandfather clock tick (2 s loop)
    y = np.zeros(secs(2.0))
    place(y, wood_hit(1200, 0.12, 1040, 0.4) * 0.6 + click(0.12, 3000, 9000, 0.002, 1041) * 0.5, 0.0)
    place(y, wood_hit(800, 0.12, 1042, 0.4) * 0.6 + click(0.12, 2500, 8000, 0.002, 1043) * 0.4, 1.0)
    write("clock_tick", y, peak_db=-6, loop=True)
    # fire crackle loop
    D, XF = 6.0, 1.0
    n = secs(D + XF)
    y = lp(brown(n, 1050), 250) * (0.6 + 0.4 * smoothrand(n, 1.0, 1051)) * 0.6
    r = rng(1052)
    for k in range(int((D + XF) * 35)):
        place(y, click(0.03, r.uniform(800, 2500), 9000, r.uniform(0.001, 0.006), 1053 + k), r.uniform(0, D + XF - 0.05), r.uniform(0.1, 1.0))
    write("fire_loop", loopify(to_stereo(y, 0.8), XF), peak_db=-4, loop=True)
    n = secs(3.5)
    t = np.arange(n) / SR
    wh = np.zeros(n)
    src = white(n, 1060)
    zi = np.zeros(4)
    sosz = None
    for s in range(0, n, 1024):
        fc = 150 + 3500 * min(1.0, s / n * 2.5)
        so = _sos("lowpass", fc, 2)
        if sosz is None:
            sosz = signal.sosfilt_zi(so) * 0
        seg, sosz = signal.sosfilt(so, src[s:s + 1024], zi=sosz)
        wh[s:s + 1024] = seg
    wh *= np.minimum(t / 0.4, 1) * np.exp(-np.maximum(t - 1.0, 0) / 0.9)
    wh += lp(brown(n, 1061), 120) * 0.8 * np.exp(-t / 1.5)
    write("kiln_roar", reverb_st(wh, 1.8, 0.3, 0.02, 1062))
    # radio static loop + save jingle
    D, XF = 4.0, 0.5
    n = secs(D + XF)
    st = bp(white(n, 1070), 500, 4500) * (0.4 + 0.6 * np.abs(smoothrand(n, 6, 1071)))
    r = rng(1072)
    for k in range(60):
        place(st, click(0.02, 1000, 6000, 0.003, 1073 + k), r.uniform(0, D), r.uniform(0.5, 2.0))
    write("radio_static", loopify(st, XF), peak_db=-6, loop=True)
    y = np.zeros(secs(3.5))
    place(y, bp(white(secs(0.6), 1080), 500, 4500) * np.linspace(1, 0, secs(0.6)) * 0.5, 0.0)
    ch = np.zeros(secs(3.0))
    for f in (NOTE["D3"], NOTE["A3"], NOTE["F4"], NOTE["E4"]):
        ch += piano(f, 3.0, 0.5, int(f))
    ch = bp(ch, 300, 3000)
    ch *= 1 + 0.15 * np.sin(2 * np.pi * 4 * tt(3.0))
    place(y, ch, 0.35, 0.8)
    write("save", reverb(y, 1.5, 0.3))


def build_music():
    print("[music]")
    # ---- music box (melody, slowing at the end)
    bpm = 84
    beat = 60.0 / bpm
    total = sum(b for _, b in MELODY) * beat
    n = secs(total * 1.35 + 3)
    y = np.zeros(n)
    tcur = 0.3
    r = rng(1100)
    nbeats = 0
    bar = 0
    for nm, b in MELODY:
        slow = 1.0 + 0.35 * max(0.0, (nbeats - 20) / 12) ** 2  # mechanism winds down
        droop = 1.0 - 0.012 * max(0.0, (nbeats - 22) / 10)
        if nbeats % 4 == 0 and bar < len(BASS):
            place(y, musicbox_note(NOTE[shift(BASS[bar], 1)] * droop, 2.5, 0.35, 1101 + bar), tcur, 1.0)
            bar += 1
        if nm:
            place(y, musicbox_note(NOTE[shift(nm, 1)] * droop * (1 + r.normal(0, 0.002)), 2.0, 0.7, 1110 + nbeats * 3), tcur + r.uniform(0, 0.01))
        tcur += b * beat * slow
        nbeats += b
    write("music_box", reverb_st(y[:secs(tcur + 2.5)], 2.0, 0.35, 0.02, 1150))

    # ---- chase loop (4 bars @ 92 bpm)
    bpm = 92
    beat = 60.0 / bpm
    bars = 4
    D = bars * 4 * beat
    n = secs(D)
    L = np.zeros(n)
    R = np.zeros(n)
    Lb = np.zeros(n)
    Rb = np.zeros(n)
    six = beat / 4
    pattern = [0, 6, 8, 11, 14]
    for bi in range(bars):
        for k, p in enumerate(pattern):
            hit = taiko(1200 + bi * 10 + k, 1.0 if p in (0, 8) else 0.8) * (1.0 if p in (0, 8) else 0.65)
            place_wrap(Lb, hit, bi * 4 * beat + p * six, 1.0)
            place_wrap(Rb, hit, bi * 4 * beat + p * six + 0.004, 1.0)
        root = "D2" if bi != 2 else "Eb2"
        for e in range(8):
            nn = secs(beat / 2)
            s_ = saw(NOTE[root], nn, 1300 + e) * np.exp(-np.arange(nn) / SR / 0.12)
            s_ = lp(s_, 500)
            acc = 1.0 if e in (0, 3, 6) else 0.6
            place_wrap(Lb, s_, bi * 4 * beat + e * beat / 2, 0.5 * acc)
            place_wrap(Rb, s_, bi * 4 * beat + e * beat / 2, 0.5 * acc)
    cl = strings_trem([NOTE["D5"], NOTE["Eb5"], NOTE["A5"]], D, 12.0, 1400)
    cl2 = strings_trem([NOTE["Ab4"], NOTE["D6"]], D, 13.0, 1401)
    sw = (0.3 + 0.7 * ((np.arange(n) / SR) % (2 * 4 * beat)) / (2 * 4 * beat))
    Lb += cl * sw * 0.16 + cl2 * sw * 0.06
    Rb += cl * sw * 0.13 + cl2 * sw * 0.09
    place_wrap(L, reverb(Lb, 1.6, 0.25, 0.02, 1410), 0.0)
    place_wrap(R, reverb(Rb, 1.6, 0.25, 0.025, 1411), 0.0)
    write("chase_loop", np.stack([L, R], -1), peak_db=-1.5, loop=True)

    # ---- tension loop (20 s)
    D = 20.0
    n = secs(D)
    t = np.arange(n) / SR
    L = np.zeros(n)
    R = np.zeros(n)
    drone = np.sin(2 * np.pi * 36.7 * t) * 0.6 + np.sin(2 * np.pi * 55.0 * t * (1 + 0.002 * np.sin(2 * np.pi * 0.05 * t))) * 0.35
    puls = 0.6 + 0.4 * np.sin(2 * np.pi * 0.5 * t) ** 8
    L += drone * puls
    R += drone * puls
    for i, f in enumerate([NOTE["D6"] * 1.003, NOTE["Eb6"], NOTE["A6"] * 0.997]):
        e = np.sin(np.pi * ((t / D * 2 + i * 0.33) % 1.0)) ** 4
        tone = np.sin(2 * np.pi * f * t + i) * e * 0.04
        L += tone * (1.0 if i != 1 else 0.4)
        R += tone * (1.0 if i != 0 else 0.4)
    nz = bp(pink(n, 1500), 80, 400) * 0.25 * (0.5 + 0.5 * np.sin(2 * np.pi * t / D * 3) ** 2)
    L += nz
    R += bp(pink(n, 1501), 80, 400) * 0.25 * (0.5 + 0.5 * np.sin(2 * np.pi * t / D * 3) ** 2)
    write("tension_loop", np.stack([L, R], -1), peak_db=-3, loop=True)

    # ---- menu music (48 s loop)
    D = 48.0
    n = secs(D)
    L = np.zeros(n)
    R = np.zeros(n)
    chords = [["D3", "F3", "A3", "D4"], ["Bb2", "D3", "F3", "A3"], ["G2", "D3", "G3", "Bb3"], ["A2", "C#3", "E3", "A3"]]
    for i, chd in enumerate(chords):
        p = pad([NOTE[c] for c in chd], 14.0, 1600 + i, 700, 3.0, 4.0)
        place_wrap(L, p, i * 12.0, 0.35)
        place_wrap(R, p * 0.9, i * 12.0 + 0.01, 0.35)
    beat = 60.0 / 52
    tcur = 5.0
    nb = 0
    for nm, b in MELODY:
        if nm:
            pn = piano(NOTE[nm], min(4.0, b * beat + 1.5), 0.45, 1700 + nb)
            place_wrap(L, pn, tcur, 0.6)
            place_wrap(R, pn, tcur + 0.007, 0.5)
        tcur += b * beat
        nb += 1
        if tcur > D - 2:
            break
    g = gong(7.0, 1800)
    place_wrap(L, g, 0.0, 0.5)
    place_wrap(R, g, 0.0, 0.5)
    wind = bp(pink(n, 1810), 200, 1200) * 0.12 * (0.4 + 0.6 * (0.5 + 0.5 * smoothrand(n, 0.1, 1811)))
    L += wind
    R += bp(pink(n, 1812), 200, 1200) * 0.12
    Lr = reverb(L, 3.2, 0.4, 0.03, 1820)
    Rr = reverb(R, 3.2, 0.4, 0.035, 1821)
    Lw = np.zeros(n)
    Rw = np.zeros(n)
    place_wrap(Lw, Lr, 0.0)
    place_wrap(Rw, Rr, 0.0)
    write("menu_music", np.stack([Lw, Rw], -1), peak_db=-2, loop=True)

    # ---- ending music (major key resolution)
    beat = 60.0 / 54
    total_beats = sum(b for _, b in MELODY)
    D = total_beats * beat + 12.0
    n = secs(D)
    L = np.zeros(n)
    R = np.zeros(n)
    chords = [["D3", "F#3", "A3"], ["A2", "C#3", "E3"], ["D3", "F#3", "A3"], ["D3", "F#3", "A3"],
              ["B2", "D3", "F#3"], ["G2", "B2", "D3"], ["A2", "C#3", "E3"], ["D3", "F#3", "A3", "D4"]]
    for i, chd in enumerate(chords):
        p = pad([NOTE[c] for c in chd], 4 * beat + 3.0, 1900 + i, 900, 1.5, 3.0)
        place(L, p, 2.0 + i * 4 * beat, 0.3)
        place(R, p, 2.0 + i * 4 * beat + 0.01, 0.3)
    tcur = 2.0
    nb = 0
    for nm, b in MELODY:
        if nm:
            nm2 = MAJOR.get(nm, nm)
            pn = piano(NOTE[nm2], b * beat + 2.0, 0.5, 2000 + nb)
            place(L, pn, tcur, 0.6)
            place(R, pn, tcur + 0.006, 0.55)
        tcur += b * beat
        nb += 1
    g = gong(8.0, 2100)
    place(L, g, tcur, 0.45)
    place(R, g, tcur, 0.45)
    write("ending_music", np.stack([reverb(L, 3.0, 0.4, 0.03, 2110)[:n], reverb(R, 3.0, 0.4, 0.035, 2111)[:n]], -1), peak_db=-2)
    write("gong", reverb_st(gong(7.0, 2200), 2.5, 0.3, 0.02, 2201))

    # ---- stingers
    n = secs(4.0)
    t = np.arange(n) / SR
    cl = strings_trem([NOTE["D5"], NOTE["Eb5"], NOTE["A5"], NOTE["Bb3"]], 4.0, 15, 2300)
    env = np.minimum(t / 0.03, 1) * np.exp(-t / 1.1)
    y = cl * env * 0.6 + np.pad(taiko(2301, 1.2), (0, n))[:n] * 1.2
    write("stinger_hit", reverb_st(y, 2.4, 0.35, 0.02, 2302), peak_db=-0.5)
    n = secs(3.2)
    t = np.arange(n) / SR
    sw = bp(white(n, 2310), 500, 9000) * np.clip(t / 1.6, 0, 1) ** 3 * (t < 1.6)
    hit = np.zeros(n)
    place(hit, thump(70, 30, 1.6, 0.5, 300, 0.6, 2311), 1.6, 1.3)
    place(hit, strings_trem([NOTE["E6"], NOTE["F6"]], 1.6, 18, 2312) * np.exp(-np.arange(secs(1.6)) / SR / 0.5) * 0.5, 1.6)
    write("stinger_swell", reverb_st(sw * 0.6 + hit, 2.0, 0.3, 0.02, 2313), peak_db=-0.5)
    n = secs(2.2)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k in range(3):
        d = 0.35
        f0 = 1250 + 120 * k
        tk = tt(d)
        ph = np.cumsum((f0 + 600 * tk / d) * (1 + 0.02 * np.sin(2 * np.pi * 7 * tk)) / SR)
        s = signal.sawtooth(2 * np.pi * ph) * np.exp(-tk / 0.25)
        place(y, bp(s, 900, 8000), k * 0.32, 1.0)
    write("stinger_violin", reverb_st(y, 1.8, 0.35, 0.02, 2320))
    n = secs(5.0)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for f in (NOTE["D2"], NOTE["Eb2"], NOTE["A2"]):
        y += saw(f, n, int(f)) * 0.3
    y = lp(y, 600) * np.exp(-t / 1.8)
    y = np.tanh(2.0 * y) + bp(white(n, 2330), 200, 2000) * np.exp(-t / 0.8) * 0.3
    write("death_sting", reverb_st(y, 2.5, 0.35, 0.02, 2331))

    # ---- UI
    write("ui_click", wood_hit(1500, 0.12, 2400, 0.4) * 0.7 + wood_hit(420, 0.12, 2401, 0.6) * 0.4, peak_db=-6)
    write("ui_hover", click(0.03, 3000, 9000, 0.0015, 2402), peak_db=-14)
    write("ui_back", wood_hit(700, 0.15, 2403, 0.5) * 0.6 + wood_hit(260, 0.15, 2404, 0.7) * 0.5, peak_db=-7)
    y = np.zeros(secs(1.6))
    place(y, thump(70, 50, 1.0, 0.25, 300, 0.4, 2405), 0.0, 0.8)
    place(y, piano(NOTE["D4"], 1.5, 0.4, 2406) + piano(NOTE["A4"], 1.5, 0.3, 2407), 0.0, 0.6)
    write("ui_confirm", reverb(y, 1.6, 0.3), peak_db=-4)


if __name__ == "__main__":
    build_ghost()
    build_player()
    build_items()
    build_world()
    build_music()
    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT))
    print(f"total audio: {total / 1e6:.2f} MB in {len(os.listdir(OUT))} files")
