#!/usr/bin/env python3
"""Procedural texture generator for Lullaby of Ash.

Generates tileable albedo + normal maps, UI paper, item icons, paintings,
and launcher icons. Run:  python3 tools/gen_textures.py  (from repo root)
Everything is deterministic (fixed seeds).
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "textures")
ICONS = os.path.join(ROOT, "textures", "icons")
os.makedirs(TEX, exist_ok=True)
os.makedirs(ICONS, exist_ok=True)


# ---------------------------------------------------------------- utilities
def rng(seed):
    return np.random.default_rng(seed)


def fbm(h, w, beta=2.0, seed=0, ax=1.0, ay=1.0, lo=0.0):
    """Tileable fractal noise via FFT filtering. ax/ay stretch frequencies."""
    r = rng(seed)
    white = r.standard_normal((h, w))
    fy = np.fft.fftfreq(h)[:, None] * h * ay
    fx = np.fft.fftfreq(w)[None, :] * w * ax
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    amp = 1.0 / np.power(f, beta / 2.0)
    if lo > 0:
        amp *= np.clip(f / lo, 0, 1)
    amp[0, 0] = 0.0
    out = np.real(np.fft.ifft2(np.fft.fft2(white) * amp))
    out -= out.min()
    out /= max(out.max(), 1e-9)
    return out


def worley(h, w, n, seed=0):
    """Tileable Worley noise: returns (F1, F2, cell_id) normalised by cell size."""
    r = rng(seed)
    pts = r.random((n, 2)) * [h, w]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    f1 = np.full((h, w), 1e9, np.float32)
    f2 = np.full((h, w), 1e9, np.float32)
    cid = np.zeros((h, w), np.int32)
    for i, (py, px) in enumerate(pts):
        dy = np.abs(yy - py)
        dy = np.minimum(dy, h - dy)
        dx = np.abs(xx - px)
        dx = np.minimum(dx, w - dx)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        cid = np.where(closer, i, cid)
        f1 = np.where(closer, d, f1)
    cell = math.sqrt(h * w / n)
    return f1 / cell, f2 / cell, cid


def worley_warped(h, w, n, seed=0, amp=0.0, warp_beta=2.6):
    """Worley F1/F2 on a noise-warped domain, so cell borders wander like real
    cracks instead of running dead straight."""
    r = rng(seed)
    pts = r.random((n, 2)) * [h, w]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    if amp > 0:
        yy = yy + (fbm(h, w, warp_beta, seed + 101) - 0.5) * amp
        xx = xx + (fbm(h, w, warp_beta, seed + 102) - 0.5) * amp
    f1 = np.full((h, w), 1e9, np.float32)
    f2 = np.full((h, w), 1e9, np.float32)
    for py, px in pts:
        dy = np.abs(yy - py) % h
        dy = np.minimum(dy, h - dy)
        dx = np.abs(xx - px) % w
        dx = np.minimum(dx, w - dx)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        f1 = np.where(closer, d, f1)
    cell = math.sqrt(h * w / n)
    return f1 / cell, f2 / cell


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    t = np.asarray(t)
    if t.ndim == 2:
        t = t[..., None]
    return a + (b - a) * t


def col(*c):
    return np.array(c, np.float32)


def normal_from_height(hm, strength=2.0):
    dx = (np.roll(hm, -1, 1) - np.roll(hm, 1, 1)) * 0.5
    dy = (np.roll(hm, -1, 0) - np.roll(hm, 1, 0)) * 0.5
    nx = -dx * strength
    ny = dy * strength  # OpenGL (Y+) convention, image rows grow downward
    nz = np.ones_like(hm)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    n = np.stack([nx / ln, ny / ln, nz / ln], -1)
    return (n * 0.5 + 0.5)


def save_rgb(arr, name):
    a = np.clip(arr, 0, 1)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(TEX, name), optimize=True)


def save_pair(albedo, height, name, strength=2.0, normal_half=False):
    """normal_half: the normal map is built at half the albedo's resolution
    (bumps are soft anyway; saves memory on the phone)."""
    save_rgb(albedo, name + ".png")
    if normal_half:
        h, w = height.shape
        height = height.reshape(h // 2, 2, w // 2, 2).mean(axis=(1, 3))
    save_rgb(normal_from_height(height, strength), name + "_n.png")
    print("  ", name, albedo.shape[1], "x", albedo.shape[0])


def stain_layer(h, w, seed, thresh=0.62, scale_beta=2.6):
    """Water-stain mask and its darker ring."""
    n = fbm(h, w, scale_beta, seed)
    inside = smooth(thresh, thresh + 0.03, n)
    ring = np.exp(-((n - thresh) ** 2) / (2 * 0.008 ** 2))
    return inside, ring


# ---------------------------------------------------------------- materials
def wallpaper(name, base, motif, seed, w=1024, h=2048):
    """Faded damask wallpaper (1.6 m x 3.2 m). Bottom of image = floor."""
    k = w / 512.0
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cell = 128.0 * k
    u = (xx % cell) / cell - 0.5
    v = (yy % (cell * 1.5)) / (cell * 1.5) - 0.5
    r = np.sqrt(u * u + (v * 0.85) ** 2)
    th = np.arctan2(v, u)
    petal = 0.24 + 0.07 * np.cos(4 * th) + 0.035 * np.cos(8 * th + 0.5)
    med = smooth(0.012, 0.0, r - petal)
    inner = smooth(0.01, 0.0, r - 0.09 - 0.03 * np.cos(6 * th))
    hole = smooth(0.0, 0.01, r - 0.05)
    # half-drop small diamonds between medallions
    u2 = ((xx + cell / 2) % cell) / cell - 0.5
    v2 = ((yy + cell * 0.75) % (cell * 1.5)) / (cell * 1.5) - 0.5
    dia = smooth(0.01, 0.0, np.abs(u2) * 1.2 + np.abs(v2) * 0.9 - 0.1)
    stripe = smooth(0.4, 0.5, np.abs(((xx % (32 * k)) / (32 * k)) - 0.5) * 2) * 0.35
    pattern = np.clip(med - inner * 0.6 + inner * hole * 0.6 + dia, 0, 1)
    pattern = np.maximum(pattern, stripe * 0.4)
    alb = lerp(base, motif, pattern)
    # paper fibre + fading; printed ink is never perfectly even
    fib = fbm(h, w, 1.2, seed + 1)
    low = fbm(h, w, 3.0, seed + 2)
    fine = fbm(h, w, 0.7, seed + 7)
    alb *= (0.86 + 0.18 * low)[..., None]
    alb *= (0.95 + 0.07 * fib + 0.04 * fine)[..., None]
    # sun-faded vertical seams between paper strips (every 0.53 m)
    seam_x = (xx % (w / 3.0))
    seam = np.exp(-(np.minimum(seam_x, w / 3.0 - seam_x) ** 2) / (2 * (1.2 * k) ** 2))
    alb = lerp(alb, alb * 0.72, seam * 0.6)
    yellow = col(0.55, 0.47, 0.30)
    alb = lerp(alb, yellow * alb.mean(-1, keepdims=True) * 1.6, 0.18 * low)
    # water stains
    inside, ring = stain_layer(h, w, seed + 3, 0.66)
    alb = lerp(alb, alb * col(0.78, 0.68, 0.52), inside * 0.6)
    alb = lerp(alb, alb * col(0.45, 0.36, 0.25), ring * 0.7)
    # peeling patches reveal old yellowed plaster, with a curled dark edge
    peel_n = fbm(h, w, 2.4, seed + 4)
    peel = smooth(0.76, 0.765, peel_n)
    plaster = col(0.43, 0.39, 0.31) * (0.8 + 0.3 * fib)[..., None]
    alb = lerp(alb, plaster, peel)
    edge = np.exp(-((peel_n - 0.76) ** 2) / (2 * 0.004 ** 2))
    alb = lerp(alb, alb * 0.45, edge * 0.85)
    # grime toward the floor (bottom 18%) and ceiling (top 4%)
    t = yy / h
    grime = smooth(0.80, 1.0, t) * (0.6 + 0.4 * low)
    alb = lerp(alb, alb * col(0.35, 0.3, 0.25), grime * 0.85)
    alb = lerp(alb, alb * 0.6, smooth(0.04, 0.0, t) * 0.7)
    height = 0.25 * pattern + 0.1 * fib - 0.6 * peel + 0.5 * edge * (1 - peel) - 0.3 * seam
    save_pair(alb, height, name, 3.0, normal_half=True)


def wood_floor(name="wood_floor", seed=10, s=1024):
    """Old plank floor, 2 m x 2 m, planks along U."""
    r = rng(seed)
    k = s // 512
    rows = 8
    ph = s // rows
    alb = np.zeros((s, s, 3), np.float32)
    height = np.zeros((s, s), np.float32)
    grain = fbm(s, s, 2.2, seed + 1, ax=1.0, ay=0.06)
    grain2 = fbm(s, s, 1.5, seed + 2, ax=1.5, ay=0.15)
    low = fbm(s, s, 3.0, seed + 3)
    xx = np.arange(s)[None, :].repeat(ph, 0)
    for row in range(rows):
        y0 = row * ph
        cuts = sorted(r.choice(np.arange(40 * k, s - 40 * k), size=r.integers(1, 3), replace=False).tolist())
        off = int(r.integers(0, s))
        bounds = [0] + cuts + [s]
        for i in range(len(bounds) - 1):
            a, b = bounds[i], bounds[i + 1]
            tone = r.uniform(0.7, 1.18)
            hue = col(0.36, 0.22, 0.12) * tone
            hue = lerp(hue, col(0.3, 0.27, 0.22) * tone, r.uniform(0.0, 0.45))
            for x0 in range(a, b):
                xs = (x0 + off) % s
                alb[y0:y0 + ph, xs] = hue
            # butt joint, with two nail heads
            for j in range(k):
                xs = (a + off + j) % s
                alb[y0:y0 + ph, xs] *= 0.25
                height[y0:y0 + ph, xs] -= 0.8
            for ny in (y0 + ph // 4, y0 + 3 * ph // 4):
                nx = (a + off + 6 * k) % s
                yy0, xx0 = np.ogrid[-2 * k:2 * k + 1, -2 * k:2 * k + 1]
                m = (xx0 * xx0 + yy0 * yy0) <= (1.6 * k) ** 2
                ys = np.clip(ny + yy0, 0, s - 1)
                xs2 = (nx + xx0) % s
                patch = alb[ys, xs2]
                patch[m] = col(0.08, 0.07, 0.06)
                alb[ys, xs2] = patch
        alb[y0:y0 + 2 * k, :] *= 0.22
        height[y0:y0 + 2 * k, :] -= 1.0
        # grime packed along the long edges of each board
        for j in range(2 * k, 8 * k):
            f = 1.0 - 0.35 * (1.0 - (j - 2 * k) / (6.0 * k)) ** 2
            alb[y0 + j, :] *= f
            alb[(y0 + ph - 1 - (j - 2 * k)) % s, :] *= 0.5 + 0.5 * f
    g = (0.68 + 0.6 * grain + 0.18 * grain2)
    rings = 0.5 + 0.5 * np.sin(grain * 60.0)
    alb *= g[..., None]
    alb *= (0.9 + 0.15 * rings)[..., None]
    alb *= (0.8 + 0.35 * low)[..., None]
    # scratches
    img = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(img)
    for _ in range(60 * k * k):
        x, y = r.uniform(0, s, 2)
        ang = r.normal(0, 0.25)
        ln = r.uniform(10, 60) * k
        d.line([(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)], fill=int(r.uniform(60, 160)), width=1)
    scr = np.asarray(img, np.float32) / 255.0
    alb = lerp(alb, alb * 1.5 + 0.05, scr * 0.5)
    # worn, paler path in the middle of the boards and dust in the gaps
    wear = smooth(0.55, 0.8, fbm(s, s, 2.8, seed + 6))
    alb = lerp(alb, alb * 1.25 + 0.02, wear * 0.35)
    # dust / dirt
    inside, ring = stain_layer(s, s, seed + 5, 0.68)
    alb = lerp(alb, alb * col(0.7, 0.68, 0.62) + 0.03, inside * 0.35)
    alb = lerp(alb, alb * col(0.5, 0.42, 0.34), ring * 0.4)
    fine = fbm(s, s, 0.8, seed + 7, ax=1.0, ay=0.2)
    alb *= (0.94 + 0.1 * fine)[..., None]
    height += 0.25 * grain + 0.1 * rings - scr * 0.3 + 0.05 * fine
    save_pair(alb, height, name, 2.5 * k)


def wood_dark(name="wood_dark", seed=20, s=1024):
    k = s // 512
    grain = fbm(s, s, 2.0, seed, ax=0.05, ay=1.0)
    fine = fbm(s, s, 1.0, seed + 1, ax=0.2, ay=1.0)
    pores = fbm(s, s, 0.5, seed + 4, ax=0.1, ay=1.0)
    low = fbm(s, s, 3.0, seed + 2)
    rings = 0.5 + 0.5 * np.sin(grain * 80.0 + fine * 4)
    base = col(0.23, 0.13, 0.07)
    alb = base * (0.7 + 0.5 * grain + 0.15 * rings)[..., None]
    alb *= (0.85 + 0.3 * low)[..., None]
    alb *= (0.92 + 0.12 * pores)[..., None]
    worn = smooth(0.7, 0.85, fbm(s, s, 2.5, seed + 3))
    alb = lerp(alb, alb * 1.6, worn * 0.5)
    # dulled varnish: fine scuffs and a few dark knots
    r = rng(seed + 9)
    img = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(img)
    for _ in range(40 * k * k):
        x, y = r.uniform(0, s, 2)
        ang = r.uniform(0, math.pi)
        ln = r.uniform(4, 24) * k
        d.line([(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)], fill=int(r.uniform(40, 120)), width=1)
    scr = np.asarray(img, np.float32) / 255.0
    alb = lerp(alb, alb * 1.4 + 0.03, scr * 0.4)
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    knots = np.zeros((s, s), np.float32)
    for _ in range(3):
        cx, cy = r.uniform(0, s, 2)
        dx = np.minimum(np.abs(xx - cx), s - np.abs(xx - cx))
        dy = np.minimum(np.abs(yy - cy), s - np.abs(yy - cy))
        knots = np.maximum(knots, np.exp(-((dx / (9 * k)) ** 2 + (dy / (22 * k)) ** 2)))
    alb = lerp(alb, alb * 0.7, knots * 0.35)
    height = 0.3 * grain + 0.15 * rings + 0.05 * fine + 0.03 * pores - 0.1 * scr - 0.2 * knots
    save_pair(alb, height, name, 2.0 * k)


def plank_rough(name="wood_rough", seed=30, s=512):
    """Weathered grey planks running along V (vertical boards)."""
    r = rng(seed)
    cols_n = 6
    pw = s // cols_n
    grain = fbm(s, s, 2.0, seed + 1, ax=0.05, ay=1.0)
    low = fbm(s, s, 3.0, seed + 2)
    alb = np.zeros((s, s, 3), np.float32)
    height = 0.3 * grain.copy()
    for c in range(cols_n):
        tone = r.uniform(0.75, 1.15)
        alb[:, c * pw:(c + 1) * pw] = col(0.33, 0.29, 0.24) * tone
        alb[:, c * pw:c * pw + 3] *= 0.25
        height[:, c * pw:c * pw + 3] -= 1.0
    alb *= (0.7 + 0.5 * grain)[..., None] * (0.85 + 0.3 * low)[..., None]
    # nail heads
    for c in range(cols_n):
        for y in (40, s - 40):
            cx = c * pw + pw // 2
            yy, xx = np.ogrid[-4:5, -4:5]
            m = (xx * xx + yy * yy) <= 9
            alb[y - 4:y + 5, cx - 4:cx + 5][m] = col(0.15, 0.1, 0.08)
    save_pair(alb, height, name, 2.5)


def plaster(name="plaster", seed=40, s=1024, base=(0.66, 0.63, 0.57)):
    """Old lime plaster (ceilings, some walls), 2.5 m tile: soft mottling,
    trowel marks, wandering hairline cracks, pale water stains with brown
    tide lines, freckled mildew and a few flakes of lost paint."""
    k = s // 512
    low = fbm(s, s, 3.2, seed)
    mid = fbm(s, s, 2.2, seed + 1)
    fine = fbm(s, s, 1.2, seed + 2)
    micro = fbm(s, s, 0.6, seed + 9)
    alb = col(*base) * (0.82 + 0.2 * low + 0.06 * mid + 0.05 * fine + 0.03 * micro)[..., None]
    # soot/dust haze, darker in patches
    haze = fbm(s, s, 3.6, seed + 13)
    alb = lerp(alb, alb * col(0.78, 0.76, 0.72), smooth(0.45, 0.85, haze) * 0.5)
    trowel = fbm(s, s, 2.0, seed + 7, ax=1.0, ay=0.3)
    # hairline cracks on a warped domain, broken up by a mask
    f1, f2 = worley_warped(s, s, 16, seed + 3, amp=70.0 * k)
    crack = smooth(0.016, 0.0, f2 - f1) * smooth(0.42, 0.56, fbm(s, s, 2.2, seed + 4))
    g1, g2 = worley_warped(s, s, 48, seed + 8, amp=30.0 * k, warp_beta=2.2)
    crack2 = smooth(0.02, 0.0, g2 - g1) * smooth(0.66, 0.74, fbm(s, s, 2.0, seed + 10)) * 0.5
    cr = np.clip(crack + crack2, 0, 1)
    alb = lerp(alb, alb * 0.42, cr * 0.85)
    # water stains: smooth blobs, faint inside, several brown tide lines
    n = fbm(s, s, 4.2, seed + 5)
    n = n + (fine - 0.5) * 0.02
    th = 0.73
    inside = smooth(th - 0.01, th + 0.08, n)
    tide = np.zeros_like(n)
    for i, (o, wdt, a) in enumerate([(0.0, 0.004, 1.0), (0.035, 0.003, 0.5), (0.07, 0.003, 0.35)]):
        tide = np.maximum(tide, np.exp(-((n - th - o) ** 2) / (2 * wdt ** 2)) * a)
    alb = lerp(alb, alb * col(0.9, 0.82, 0.66), inside * 0.45)
    alb = lerp(alb, alb * col(0.6, 0.47, 0.32), tide * 0.55)
    # mildew: freckles gathered in a couple of damp zones
    zone = smooth(0.62, 0.85, fbm(s, s, 3.0, seed + 6))
    speck = smooth(0.62, 0.8, fbm(s, s, 0.6, seed + 11))
    alb = lerp(alb, col(0.2, 0.21, 0.16), zone * speck * 0.55)
    alb = lerp(alb, alb * col(0.86, 0.88, 0.8), zone * 0.25)
    # lost paint: grey render under a lifted, lighter edge
    pn = fbm(s, s, 2.6, seed + 12)
    peel = smooth(0.81, 0.815, pn)
    pedge = np.exp(-((pn - 0.81) ** 2) / (2 * 0.003 ** 2))
    alb = lerp(alb, col(0.47, 0.46, 0.43) * (0.85 + 0.3 * fine)[..., None], peel)
    alb = lerp(alb, alb * 1.1 + 0.03, pedge * 0.6)
    height = 0.22 * trowel + 0.12 * mid + 0.08 * fine + 0.04 * micro - cr * 0.9 - peel * 0.5 + pedge * 0.4
    save_pair(alb, height, name, 2.6 * k)


def tile_check(name="tile_check", seed=50, s=512):
    n = 8
    t = s // n
    yy, xx = np.mgrid[0:s, 0:s]
    ix, iy = xx // t, yy // t
    checker = ((ix + iy) % 2).astype(np.float32)
    r = rng(seed)
    var = r.uniform(0.85, 1.1, (n, n))[iy, ix]
    white = col(0.66, 0.63, 0.55)
    black = col(0.09, 0.09, 0.085)
    alb = lerp(white, black, checker) * var[..., None]
    lx, ly = xx % t, yy % t
    grout = ((lx < 3) | (ly < 3)).astype(np.float32)
    dirt = fbm(s, s, 2.5, seed + 1)
    alb = lerp(alb, col(0.22, 0.2, 0.17) * (0.6 + 0.6 * dirt)[..., None], grout)
    alb *= (0.8 + 0.3 * dirt)[..., None]
    inside, ring = stain_layer(s, s, seed + 2, 0.63)
    alb = lerp(alb, alb * col(0.6, 0.5, 0.38), inside * 0.5)
    # cracked tiles
    f1, f2, _ = worley(s, s, 30, seed + 3)
    crack = smooth(0.03, 0.0, f2 - f1) * smooth(0.6, 0.7, fbm(s, s, 2.0, seed + 4))
    alb = lerp(alb, alb * 0.3, crack)
    height = (1 - grout) * 0.6 + 0.05 * dirt - crack * 0.4
    save_pair(alb, height, name, 3.0)


def tile_white(name="tile_white", seed=60, s=512):
    n = 8
    t = s // n
    yy, xx = np.mgrid[0:s, 0:s]
    ix, iy = xx // t, yy // t
    r = rng(seed)
    var = r.uniform(0.9, 1.05, (n, n))[iy, ix]
    alb = col(0.62, 0.66, 0.6) * var[..., None]
    lx, ly = xx % t, yy % t
    grout = ((lx < 3) | (ly < 3)).astype(np.float32)
    dirt = fbm(s, s, 2.5, seed + 1)
    alb = lerp(alb, col(0.25, 0.24, 0.2) * (0.6 + 0.6 * dirt)[..., None], grout)
    # rust streaks running down
    streak = fbm(s, s, 2.0, seed + 2, ax=0.08, ay=1.0)
    rust = smooth(0.62, 0.8, streak) * smooth(0.3, 0.7, fbm(s, s, 3, seed + 3))
    alb = lerp(alb, col(0.35, 0.2, 0.1), rust * 0.7)
    alb *= (0.85 + 0.25 * dirt)[..., None]
    height = (1 - grout) * 0.6
    save_pair(alb, height, name, 3.0)


def stone(name="stone", seed=70, s=512):
    """Rough basement stone blocks."""
    r = rng(seed)
    alb = np.zeros((s, s, 3), np.float32)
    height = np.zeros((s, s), np.float32)
    y = 0
    rows = []
    while y < s:
        hgt = int(r.integers(48, 80))
        if s - (y + hgt) < 40:
            hgt = s - y
        rows.append((y, hgt))
        y += hgt
    for (y0, hgt) in rows:
        x = int(r.integers(0, s))
        total = 0
        while total < s:
            wdt = int(r.integers(70, 150))
            if s - (total + wdt) < 50:
                wdt = s - total
            tone = r.uniform(0.7, 1.15)
            c = col(0.36, 0.34, 0.3) * tone
            for k in range(wdt):
                xs = (x + total + k) % s
                alb[y0:y0 + hgt, xs] = c
                height[y0:y0 + hgt, xs] = 1.0
            xs0 = (x + total) % s
            alb[y0:y0 + hgt, xs0:xs0 + 4] = col(0.12, 0.11, 0.1)
            height[y0:y0 + hgt, xs0:xs0 + 4] = 0.0
            total += wdt
        alb[y0:y0 + 4, :] = col(0.12, 0.11, 0.1)
        height[y0:y0 + 4, :] = 0.0
    rough = fbm(s, s, 1.6, seed + 1)
    low = fbm(s, s, 2.8, seed + 2)
    hb = Image.fromarray((height * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))
    height = np.asarray(hb, np.float32) / 255.0
    alb *= (0.7 + 0.5 * rough)[..., None] * (0.8 + 0.3 * low)[..., None]
    damp = smooth(0.55, 0.75, fbm(s, s, 2.5, seed + 3))
    alb = lerp(alb, alb * col(0.55, 0.6, 0.5), damp * 0.6)
    height = height * 0.8 + 0.4 * rough
    save_pair(alb, height, name, 4.0)


def brick(name="brick", seed=80, s=512, soot=0.0):
    r = rng(seed)
    bw, bh, m = 112, 38, 6
    alb = np.zeros((s, s, 3), np.float32)
    height = np.zeros((s, s), np.float32)
    rows = s // bh
    bh = s // rows
    for row in range(rows):
        off = (bw // 2) * (row % 2)
        for k in range(-1, s // bw + 2):
            x0 = k * bw + off
            tone = r.uniform(0.75, 1.15)
            c = col(0.46, 0.2, 0.12) * tone * col(1.0, r.uniform(0.9, 1.1), 1.0)
            xs = np.arange(x0 + m // 2, x0 + bw - m // 2) % s
            alb[row * bh + m // 2: (row + 1) * bh - m // 2][:, xs] = c
            height[row * bh + m // 2: (row + 1) * bh - m // 2][:, xs] = 1.0
    mortar = height < 0.5
    alb[mortar] = col(0.42, 0.4, 0.36)
    rough = fbm(s, s, 1.4, seed + 1)
    low = fbm(s, s, 2.8, seed + 2)
    alb *= (0.75 + 0.45 * rough)[..., None] * (0.8 + 0.35 * low)[..., None]
    if soot > 0:
        sm = smooth(0.35, 0.8, fbm(s, s, 2.4, seed + 3))
        alb = lerp(alb, alb * 0.15, sm * soot)
    hb = Image.fromarray((height * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5))
    height = np.asarray(hb, np.float32) / 255.0 + 0.3 * rough
    save_pair(alb, height, name, 3.0)


def concrete(name="concrete", seed=90, s=512):
    low = fbm(s, s, 3.0, seed)
    mid = fbm(s, s, 2.0, seed + 1)
    fine = fbm(s, s, 0.8, seed + 2)
    alb = col(0.34, 0.33, 0.31) * (0.75 + 0.35 * low + 0.12 * fine)[..., None]
    wet = smooth(0.6, 0.7, mid)
    alb = lerp(alb, alb * 0.55, wet * 0.7)
    f1, f2, _ = worley(s, s, 10, seed + 3)
    crack = smooth(0.03, 0.0, f2 - f1) * smooth(0.55, 0.65, fbm(s, s, 2, seed + 4))
    alb = lerp(alb, alb * 0.25, crack)
    height = 0.15 * mid + 0.2 * fine - 0.6 * crack
    save_pair(alb, height, name, 2.5)


def roof_tile(name="roof_tile", seed=100, s=512):
    """Clay roof tiles (genteng). Rows along U, slope down along V."""
    r = rng(seed)
    rows, cols_n = 8, 8
    th, tw = s // rows, s // cols_n
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    ly = (yy % th) / th
    row_i = np.minimum((yy // th).astype(int), rows - 1)
    lx = ((xx + (row_i % 2) * tw / 2) % tw) / tw
    curve = np.sin(lx * math.pi)
    tone = r.uniform(0.8, 1.15, (rows, cols_n + 1))
    ci = (((xx + (row_i % 2) * tw / 2) % s) // tw).astype(int)
    t = tone[row_i, ci]
    alb = col(0.42, 0.19, 0.11) * t[..., None]
    alb *= (0.55 + 0.45 * curve)[..., None]
    alb *= (0.6 + 0.4 * smooth(0.0, 0.25, ly))[..., None]  # overlap shadow
    moss = smooth(0.55, 0.75, fbm(s, s, 2.3, seed + 1))
    alb = lerp(alb, col(0.12, 0.15, 0.07), moss * 0.75)
    streak = fbm(s, s, 2.0, seed + 2, ax=0.1, ay=1)
    alb *= (0.7 + 0.4 * streak)[..., None]
    height = curve * 0.6 + smooth(0.0, 0.2, ly) * 0.5
    save_pair(alb, height, name, 3.0)


def ext_wall(name="ext_wall", seed=110, s=1024):
    low = fbm(s, s, 3.0, seed)
    fine = fbm(s, s, 1.0, seed + 1)
    streak = fbm(s, s, 2.0, seed + 2, ax=0.06, ay=1.0)
    alb = col(0.7, 0.69, 0.64) * (0.85 + 0.15 * low + 0.06 * fine)[..., None]
    dirt = smooth(0.45, 0.85, streak) * (0.5 + 0.5 * low)
    alb = lerp(alb, col(0.2, 0.2, 0.18), dirt * 0.65)
    # exposed brick where plaster fell off
    peel_n = fbm(s, s, 3.4, seed + 3)
    peel = smooth(0.80, 0.805, peel_n)
    yy, xx = np.mgrid[0:s, 0:s]
    bh, bw = 30, 90
    row = yy // bh
    brick_m = ((yy % bh) > 4) & (((xx + (row % 2) * bw // 2) % bw) > 5)
    bcol = np.where(brick_m[..., None], col(0.42, 0.2, 0.13), col(0.4, 0.38, 0.33))
    bcol = bcol * (0.75 + 0.4 * fine)[..., None]
    alb = lerp(alb, bcol, peel)
    moss = smooth(0.62, 0.8, fbm(s, s, 2.2, seed + 4)) * smooth(0.5, 0.8, low)
    alb = lerp(alb, col(0.13, 0.17, 0.08), moss * 0.7)
    height = 0.1 * fine + 0.1 * low - 0.5 * peel + peel * brick_m * 0.3
    save_pair(alb, height, name, 3.0)


def ground(name="ground", seed=120, s=512):
    low = fbm(s, s, 3.0, seed)
    mid = fbm(s, s, 2.0, seed + 1)
    fine = fbm(s, s, 0.9, seed + 2)
    mud = col(0.27, 0.21, 0.15) * (0.7 + 0.5 * mid)[..., None]
    grass_m = smooth(0.45, 0.6, low) * smooth(0.3, 0.7, fine)
    grass = col(0.15, 0.2, 0.09) * (0.6 + 0.7 * fine)[..., None]
    alb = lerp(mud, grass, grass_m)
    puddle = smooth(0.7, 0.72, fbm(s, s, 3.2, seed + 3))
    alb = lerp(alb, col(0.06, 0.065, 0.07), puddle * 0.8)
    height = 0.3 * mid + 0.3 * fine * grass_m - 0.4 * puddle
    save_pair(alb, height, name, 3.0)


def fabric(name="fabric", seed=130, s=512):
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    weave = 0.5 + 0.25 * np.sin(xx * math.pi / 2) * np.sin(yy * math.pi / 2)
    low = fbm(s, s, 3.0, seed)
    alb = col(0.75, 0.73, 0.7) * (0.8 + 0.2 * weave)[..., None] * (0.8 + 0.3 * low)[..., None]
    inside, ring = stain_layer(s, s, seed + 1, 0.66)
    alb = lerp(alb, alb * col(0.7, 0.62, 0.5), inside * 0.6)
    alb = lerp(alb, alb * col(0.5, 0.42, 0.33), ring * 0.6)
    height = weave * 0.3 + 0.1 * low
    save_pair(alb, height, name, 1.5)


def metal_rust(name="metal_rust", seed=140, s=512):
    low = fbm(s, s, 3.0, seed)
    mid = fbm(s, s, 1.8, seed + 1)
    fine = fbm(s, s, 0.8, seed + 2)
    iron = col(0.16, 0.16, 0.17) * (0.8 + 0.3 * fine)[..., None]
    rust_m = smooth(0.45, 0.65, mid * 0.6 + low * 0.4)
    rust = lerp(col(0.35, 0.15, 0.06), col(0.5, 0.28, 0.1), fine)
    alb = lerp(iron, rust, rust_m)
    height = 0.4 * rust_m * fine + 0.1 * mid
    save_pair(alb, height, name, 3.0)


def paper():
    w, h = 768, 1024
    s_low = fbm(h, w, 3.0, 150)
    fib = fbm(h, w, 1.0, 151)
    alb = col(0.86, 0.8, 0.66) * (0.85 + 0.15 * s_low + 0.05 * fib)[..., None]
    inside, ring = stain_layer(h, w, 152, 0.7)
    alb = lerp(alb, alb * col(0.85, 0.75, 0.6), inside * 0.6)
    alb = lerp(alb, alb * col(0.55, 0.45, 0.32), ring * 0.7)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ex = np.minimum(xx, w - 1 - xx) / w
    ey = np.minimum(yy, h - 1 - yy) / h
    edge = np.minimum(ex, ey)
    burn_n = fbm(h, w, 2.0, 153)
    burn = smooth(0.06, 0.0, edge - 0.05 * burn_n)
    alb = lerp(alb, alb * col(0.4, 0.28, 0.16), burn)
    alpha = smooth(0.004, 0.012, edge - 0.012 * burn_n)
    rgba = np.concatenate([np.clip(alb, 0, 1), alpha[..., None]], -1)
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(os.path.join(TEX, "paper.png"), optimize=True)
    print("   paper")


def soft_dot():
    s = 64
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    r = np.sqrt((xx - s / 2 + 0.5) ** 2 + (yy - s / 2 + 0.5) ** 2) / (s / 2)
    a = np.clip(1 - r, 0, 1) ** 2
    rgba = np.stack([np.ones_like(a), np.ones_like(a), np.ones_like(a), a], -1)
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(os.path.join(TEX, "soft_dot.png"))
    print("   soft_dot")


# ---------------------------------------------------------------- paintings
def painting_family():
    w, h = 320, 400
    S = 3
    img = Image.new("RGB", (w * S, h * S), (40, 28, 18))
    d = ImageDraw.Draw(img)
    # background gradient
    for y in range(h * S):
        t = y / (h * S)
        c = (int(48 - 20 * t), int(34 - 14 * t), int(22 - 10 * t))
        d.line([(0, y), (w * S, y)], fill=c)
    figs = [(0.3, 0.42, 1.0, False), (0.7, 0.42, 1.0, True), (0.5, 0.6, 0.7, False)]
    for fx, fy, sc, scratched in figs:
        cx, cy = fx * w * S, fy * h * S
        hr = 32 * sc * S
        # body
        d.polygon([(cx - 70 * sc * S, h * S), (cx + 70 * sc * S, h * S),
                   (cx + 40 * sc * S, cy + hr * 1.2), (cx - 40 * sc * S, cy + hr * 1.2)], fill=(22, 16, 12))
        # head
        d.ellipse([cx - hr * 0.8, cy - hr, cx + hr * 0.8, cy + hr], fill=(168, 150, 120))
        # eyes
        for ex in (-0.3, 0.3):
            d.ellipse([cx + ex * hr - 5 * S, cy - 0.15 * hr - 4 * S, cx + ex * hr + 5 * S, cy - 0.15 * hr + 4 * S], fill=(25, 18, 14))
        d.line([(cx - 0.25 * hr, cy + 0.45 * hr), (cx + 0.25 * hr, cy + 0.45 * hr)], fill=(80, 50, 40), width=2 * S)
        if scratched:
            rr = rng(int(cx))
            for _ in range(40):
                x0 = cx + rr.uniform(-hr, hr)
                y0 = cy + rr.uniform(-hr, hr)
                d.line([(x0, y0), (x0 + rr.uniform(-40, 40) * S, y0 + rr.uniform(-30, 30) * S)], fill=(210, 200, 180), width=S)
    img = img.resize((w, h), Image.LANCZOS)
    arr = np.asarray(img, np.float32) / 255.0
    f1, f2, _ = worley(h, w, 60, 160)
    craq = smooth(0.04, 0.0, f2 - f1)
    arr = lerp(arr, arr * 0.4, craq * 0.6)
    arr *= (0.8 + 0.3 * fbm(h, w, 2.5, 161))[..., None]
    save_rgb(arr, "painting_family.png")
    print("   painting_family")


def painting_woman():
    w, h = 300, 420
    S = 3
    img = Image.new("RGB", (w * S, h * S), (20, 22, 24))
    d = ImageDraw.Draw(img)
    for y in range(h * S):
        t = y / (h * S)
        d.line([(0, y), (w * S, y)], fill=(int(30 - 15 * t), int(34 - 16 * t), int(38 - 18 * t)))
    cx, cy = w * S / 2, h * S * 0.33
    # white dress
    d.polygon([(cx - 120 * S, h * S), (cx + 120 * S, h * S), (cx + 45 * S, cy + 70 * S), (cx - 45 * S, cy + 70 * S)], fill=(190, 188, 178))
    # pale face
    d.ellipse([cx - 34 * S, cy - 44 * S, cx + 34 * S, cy + 44 * S], fill=(200, 196, 185))
    # hair falling over the face
    rr = rng(7)
    for _ in range(260):
        x0 = cx + rr.normal(0, 30) * S
        d.line([(x0, cy - 60 * S), (x0 + rr.normal(0, 12) * S, cy + rr.uniform(60, 250) * S)], fill=(8, 8, 9), width=S * 2)
    # one visible eye between strands
    d.ellipse([cx + 6 * S, cy - 10 * S, cx + 20 * S, cy - 2 * S], fill=(230, 225, 215))
    d.ellipse([cx + 11 * S, cy - 9 * S, cx + 16 * S, cy - 3 * S], fill=(10, 8, 8))
    img = img.resize((w, h), Image.LANCZOS)
    arr = np.asarray(img, np.float32) / 255.0
    f1, f2, _ = worley(h, w, 70, 170)
    arr = lerp(arr, arr * 0.45, smooth(0.04, 0.0, f2 - f1) * 0.6)
    arr *= (0.75 + 0.35 * fbm(h, w, 2.5, 171))[..., None]
    save_rgb(arr, "painting_woman.png")
    print("   painting_woman")


# ---------------------------------------------------------------- icons
def icon_canvas(s=256, S=4):
    img = Image.new("RGBA", (s * S, s * S), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img), S


def icon_save(img, name, s=256):
    img = img.resize((s, s), Image.LANCZOS)
    img.save(os.path.join(ICONS, name + ".png"), optimize=True)
    print("   icon", name)


def flower(d, cx, cy, r, petals, petal_col, center_col, S, long_petal=False, rot=0.0):
    for i in range(petals):
        a = rot + i * 2 * math.pi / petals
        if long_petal:
            pts = []
            for t in np.linspace(0, 1, 12):
                ww = math.sin(t * math.pi) * r * 0.28
                px = cx + math.cos(a) * r * 1.5 * t - math.sin(a) * ww
                py = cy + math.sin(a) * r * 1.5 * t + math.cos(a) * ww
                pts.append((px, py))
            for t in np.linspace(1, 0, 12):
                ww = math.sin(t * math.pi) * r * 0.28
                px = cx + math.cos(a) * r * 1.5 * t + math.sin(a) * ww
                py = cy + math.sin(a) * r * 1.5 * t - math.cos(a) * ww
                pts.append((px, py))
            d.polygon(pts, fill=petal_col)
        else:
            px, py = cx + math.cos(a) * r * 0.55, cy + math.sin(a) * r * 0.55
            d.ellipse([px - r * 0.5, py - r * 0.5, px + r * 0.5, py + r * 0.5], fill=petal_col)
    d.ellipse([cx - r * 0.25, cy - r * 0.25, cx + r * 0.25, cy + r * 0.25], fill=center_col)


def key_icon(name, metal, petal_col, center_col, petals, long_petal=False, big=False):
    img, d, S = icon_canvas()
    s = 256 * S
    cx, cy = 0.3 * s, 0.38 * s
    R = 0.17 * s if not big else 0.2 * s
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=metal)
    d.ellipse([cx - R * 0.55, cy - R * 0.55, cx + R * 0.55, cy + R * 0.55], fill=(0, 0, 0, 0))
    # shaft to bottom-right
    w = 0.045 * s if not big else 0.06 * s
    x1, y1 = cx + R * 0.7, cy + R * 0.7
    x2, y2 = 0.82 * s, 0.86 * s
    ang = math.atan2(y2 - y1, x2 - x1)
    nx, ny = -math.sin(ang) * w, math.cos(ang) * w
    d.polygon([(x1 + nx, y1 + ny), (x2 + nx, y2 + ny), (x2 - nx, y2 - ny), (x1 - nx, y1 - ny)], fill=metal)
    # bit teeth
    for k, ln in ((0.0, 0.11), (0.09, 0.07)):
        bx = x2 - math.cos(ang) * k * s
        by = y2 - math.sin(ang) * k * s
        tx, ty = math.cos(ang + math.pi / 2), math.sin(ang + math.pi / 2)
        pts = [(bx, by), (bx + tx * ln * s, by + ty * ln * s),
               (bx + tx * ln * s - math.cos(ang) * 0.05 * s, by + ty * ln * s - math.sin(ang) * 0.05 * s),
               (bx - math.cos(ang) * 0.05 * s, by - math.sin(ang) * 0.05 * s)]
        d.polygon(pts, fill=metal)
    if petals:
        flower(d, cx, cy, R * 0.55, petals, petal_col, center_col, S, long_petal)
    icon_save(img, name)


def camera_icon():
    img, d, S = icon_canvas()
    s = 256 * S
    d.rounded_rectangle([0.12 * s, 0.32 * s, 0.7 * s, 0.7 * s], radius=0.06 * s, fill=(38, 38, 42))
    d.polygon([(0.7 * s, 0.42 * s), (0.9 * s, 0.32 * s), (0.9 * s, 0.7 * s), (0.7 * s, 0.6 * s)], fill=(30, 30, 34))
    d.ellipse([0.73 * s, 0.4 * s, 0.87 * s, 0.62 * s], fill=(20, 40, 30))
    d.ellipse([0.77 * s, 0.45 * s, 0.83 * s, 0.57 * s], fill=(60, 140, 90))
    d.rectangle([0.2 * s, 0.24 * s, 0.4 * s, 0.32 * s], fill=(50, 50, 55))
    d.ellipse([0.18 * s, 0.38 * s, 0.24 * s, 0.44 * s], fill=(200, 30, 30))
    icon_save(img, "camera")


def battery_icon():
    img, d, S = icon_canvas()
    s = 256 * S
    d.rounded_rectangle([0.36 * s, 0.18 * s, 0.64 * s, 0.86 * s], radius=0.04 * s, fill=(30, 30, 30))
    d.rectangle([0.44 * s, 0.12 * s, 0.56 * s, 0.18 * s], fill=(160, 160, 160))
    d.rectangle([0.36 * s, 0.18 * s, 0.64 * s, 0.4 * s], fill=(200, 160, 40))
    d.rectangle([0.47 * s, 0.24 * s, 0.53 * s, 0.34 * s], fill=(30, 30, 30))
    d.rectangle([0.44 * s, 0.27 * s, 0.56 * s, 0.31 * s], fill=(30, 30, 30))
    icon_save(img, "battery")


def crank_icon():
    img, d, S = icon_canvas()
    s = 256 * S
    m = (90, 80, 70)
    d.line([(0.2 * s, 0.8 * s), (0.62 * s, 0.38 * s)], fill=m, width=int(0.07 * s))
    d.line([(0.62 * s, 0.38 * s), (0.82 * s, 0.58 * s)], fill=m, width=int(0.07 * s))
    d.rounded_rectangle([0.74 * s, 0.52 * s, 0.92 * s, 0.76 * s], radius=0.03 * s, fill=(70, 40, 25))
    d.rectangle([0.12 * s, 0.74 * s, 0.26 * s, 0.88 * s], fill=m)
    icon_save(img, "crank")


def bedong_icon():
    img, d, S = icon_canvas()
    s = 256 * S
    d.ellipse([0.2 * s, 0.3 * s, 0.8 * s, 0.75 * s], fill=(222, 214, 194))
    for k in range(5):
        y = 0.36 * s + k * 0.07 * s
        d.arc([0.22 * s, y - 0.1 * s, 0.78 * s, y + 0.12 * s], 200, 340, fill=(150, 165, 190), width=int(0.012 * s))
    d.ellipse([0.26 * s, 0.34 * s, 0.42 * s, 0.5 * s], fill=(200, 190, 170))
    d.ellipse([0.29 * s, 0.37 * s, 0.39 * s, 0.47 * s], fill=(60, 40, 35))
    icon_save(img, "bedong")


def note_icon():
    img, d, S = icon_canvas()
    s = 256 * S
    d.polygon([(0.24 * s, 0.14 * s), (0.7 * s, 0.12 * s), (0.78 * s, 0.86 * s), (0.28 * s, 0.88 * s)], fill=(214, 200, 166))
    for k in range(8):
        y = 0.24 * s + k * 0.075 * s
        d.line([(0.32 * s, y), (0.68 * s + k * 0.008 * s, y)], fill=(90, 70, 50), width=int(0.01 * s))
    icon_save(img, "note")


def launcher_icons():
    """The ghost as the app icon: a pitch-black hooded figure flecked with
    ash, two glowing white eyes, a wide grin of needle teeth and a glitch."""
    def draw(s, pad, bg):
        S = 4
        z = s * S
        img = Image.new("RGBA", (z, z), bg)
        if bg[3]:
            # a faint ember glow behind the head
            yy, xx = np.mgrid[0:z, 0:z] / z
            g = np.exp(-(((xx - 0.5) / 0.32) ** 2 + ((yy - 0.42) / 0.3) ** 2))
            a = np.asarray(img, np.float32)
            a[..., 0] += g * 72
            a[..., 1] += g * 30
            a[..., 2] += g * 26
            img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
        d = ImageDraw.Draw(img)
        k = 1.0 - 2.0 * pad

        def P(x, y):
            return (z * (pad + x * k), z * (pad + y * k))

        def R(x0, y0, x1, y1):
            a0, b0 = P(x0, y0)
            a1, b1 = P(x1, y1)
            return [a0, b0, a1, b1]

        # hair falling like a hood and cloak, down past the bottom edge
        cloak = [P(0.5, 0.02), P(0.66, 0.07), P(0.76, 0.22), P(0.8, 0.42), P(0.86, 0.66), P(0.98, 0.9)]
        cloak += [(cloak[-1][0] + z * 0.05, z * 1.02), (z - cloak[-1][0] - z * 0.05, z * 1.02)]
        cloak += [(z - x, y) for x, y in reversed([P(0.5, 0.02), P(0.66, 0.07), P(0.76, 0.22), P(0.8, 0.42), P(0.86, 0.66), P(0.98, 0.9)])][:-1]
        d.polygon(cloak, fill=(3, 3, 5, 255))
        d.ellipse(R(0.3, 0.02, 0.7, 0.4), fill=(3, 3, 5, 255))
        # the face in the hood, a shade less black; the chin paler
        d.ellipse(R(0.37, 0.24, 0.63, 0.66), fill=(16, 15, 17, 255))
        d.ellipse(R(0.42, 0.56, 0.58, 0.69), fill=(58, 57, 58, 255))
        # strands of hair over the face
        rr = rng(3)
        for _ in range(70):
            x0 = rr.uniform(0.36, 0.64)
            if 0.44 < x0 < 0.56:
                continue
            y1 = rr.uniform(0.45, 0.75)
            d.line([P(x0, 0.2), P(x0 + rr.normal(0, 0.015), y1)], fill=(2, 2, 4, 255), width=max(1, int(z * 0.005)))
        # the grin: a wide dark mouth full of thin pale teeth
        d.chord(R(0.38, 0.43, 0.62, 0.61), 8, 172, fill=(4, 2, 3, 255))
        for i in range(15):
            t = i / 14.0
            ang = math.radians(12 + t * 156)
            cx, cy = P(0.5 + 0.115 * math.cos(ang), 0.52 + 0.085 * math.sin(ang))
            top = P(0.5 + 0.115 * math.cos(ang), 0.515)[1]
            d.line([(cx, top), (cx, cy)], fill=(205, 200, 190, 255), width=max(1, int(z * 0.004)))
        # eyes, then their glow
        glow = Image.new("L", (z, z), 0)
        gd = ImageDraw.Draw(glow)
        for ex in (0.435, 0.565):
            gd.ellipse(R(ex - 0.034, 0.38, ex + 0.034, 0.42), fill=255)
        halo = glow.filter(ImageFilter.GaussianBlur(z * 0.025))
        a = np.asarray(img, np.float32)
        h = np.asarray(halo, np.float32)[..., None] / 255.0 * 1.6
        e = np.asarray(glow, np.float32)[..., None] / 255.0
        a[..., :3] = a[..., :3] * (1 - np.clip(h, 0, 1)) + np.array([235, 238, 245]) * np.clip(h, 0, 1)
        a[..., :3] = a[..., :3] * (1 - e) + 255 * e
        img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
        d = ImageDraw.Draw(img)
        # pale ash specks on the black
        mask = np.asarray(img, np.uint8)
        for _ in range(90):
            x, y = rr.uniform(0.18, 0.82), rr.uniform(0.05, 1.0)
            px, py = P(x, y)
            if 0 <= px < z and 0 <= py < z and mask[int(py), int(px), :3].max() < 20 and mask[int(py), int(px), 3] > 0:
                rad = rr.uniform(0.35, 0.8) * S * s / 192.0
                c = int(rr.uniform(120, 200))
                d.ellipse([px - rad, py - rad, px + rad, py + rad], fill=(c, c, c - 6, 255))
        # glitch: bands of the picture torn sideways
        out = img.copy()
        for y0, hgt, dx in ((0.395, 0.03, 0.035), (0.62, 0.018, -0.05), (0.2, 0.012, 0.03)):
            a0, b0 = P(0.0, y0)
            b1 = P(0.0, y0 + hgt)[1]
            band = img.crop((0, int(b0), z, int(b1)))
            out.paste(band, (int(dx * z * k), int(b0)), band)
        return out.resize((s, s), Image.LANCZOS)

    draw(192, 0.05, (10, 10, 14, 255)).save(os.path.join(TEX, "icon_192.png"))
    # adaptive icon: the same ember glow on the background layer
    yy, xx = np.mgrid[0:432, 0:432] / 432.0
    g = np.exp(-(((xx - 0.5) / 0.19) ** 2 + ((yy - 0.45) / 0.18) ** 2))
    bga = np.dstack([10 + g * 72, 10 + g * 30, 14 + g * 26, np.full_like(g, 255)])
    Image.fromarray(np.clip(bga, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(TEX, "icon_bg_432.png"))
    draw(432, 0.2, (0, 0, 0, 0)).save(os.path.join(TEX, "icon_fg_432.png"))
    print("   launcher icons")



# ---------------------------------------------------------------- blood writing
# Smeared, dripping capitals daubed on the walls as the story darkens.
# id: (lines, width px, height px, seed). The quad in game has the same aspect.
WRITINGS = {
    "writing_anakku": (["DI MANA", "ANAKKU"], 1024, 512, 501),
    "writing_atas": (["DIA MENANGIS", "DI ATAS"], 1024, 512, 502),
    "writing_kembalikan": (["KEMBALIKAN"], 1024, 320, 503),
    "writing_dingin": (["IA KEDINGINAN"], 1024, 224, 504),
    # English versions: the game shows these unless it is set to Indonesian
    "writing_anakku_en": (["WHERE IS", "MY BABY"], 1024, 512, 511),
    "writing_atas_en": (["CRYING", "UPSTAIRS"], 1024, 512, 512),
    "writing_kembalikan_en": (["GIVE IT BACK"], 1024, 320, 513),
    "writing_dingin_en": (["SO COLD"], 1024, 224, 514),
}


def _writing_font(size):
    from PIL import ImageFont
    for path in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
                 os.path.join(ROOT, "fonts", "SpecialElite-Regular.ttf")):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def _blur(a, radius):
    img = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), "L")
    return np.asarray(img.filter(ImageFilter.GaussianBlur(radius)), np.float32) / 255.0


def blood_writing(name):
    lines, W, H, seed = WRITINGS[name]
    r = rng(seed)
    S = 2  # draw at 2x, downsample at the end for clean edges
    w, h = W * S, H * S
    slot = h / len(lines)
    # fit the longest line
    probe = _writing_font(200)
    # the strokes are thickened below, so leave room between letters
    widest = max(sum(probe.getlength(c) + 200 * 0.08 for c in ln) for ln in lines)
    size = int(min(200 * (w * 0.86) / widest, slot * 0.62))
    font = _writing_font(size)
    mask = Image.new("L", (w, h), 0)
    for li, ln in enumerate(lines):
        total = sum(font.getlength(c) + size * 0.08 for c in ln) * 1.02
        x = (w - total) * 0.5 + r.uniform(-0.02, 0.02) * w
        base = slot * li + slot * 0.12 + r.uniform(-0.03, 0.03) * slot
        slope = r.uniform(-0.035, 0.035)
        for c in ln:
            adv = font.getlength(c)
            if c != " ":
                g = Image.new("L", (int(size * 1.8), int(size * 1.8)), 0)
                gs = r.uniform(0.9, 1.1)
                gf = _writing_font(max(8, int(size * gs)))
                ImageDraw.Draw(g).text((size * 0.4, size * 0.25), c, font=gf, fill=255)
                # thicken to an even, round-ended finger stroke
                g = g.filter(ImageFilter.MaxFilter(int(size * 0.07) | 1))
                g = g.rotate(r.uniform(-10, 10), resample=Image.BICUBIC, center=(size * 0.9, size * 0.9))
                # squash or stretch a little, like a hurried hand
                g = g.resize((int(g.width * r.uniform(0.88, 1.08)), int(g.height * r.uniform(0.92, 1.1))), Image.BICUBIC)
                ox = int(x - size * 0.4)
                oy = int(base + slope * (x - w * 0.5) + r.uniform(-0.07, 0.07) * size - size * 0.25)
                patch = Image.new("L", (w, h), 0)
                patch.paste(g, (ox, oy))
                mask = Image.fromarray(np.maximum(np.asarray(mask), np.asarray(patch)))
            x += (adv + size * 0.08) * r.uniform(0.98, 1.05) * (0.9 if c == "I" else 1.0)
    m = np.asarray(mask, np.float32) / 255.0
    # Finger-painted: wobbly blobby outline instead of crisp type.
    m = _blur(m, 3.5 * S)
    wob = fbm(h, w, 2.2, seed + 1)
    t = 0.5 + (wob - 0.5) * 0.35
    paint = smooth(t - 0.1, t + 0.1, m)
    # Drips running down from the lower edges of strokes.
    dr = Image.new("L", (w, h), 0)
    dd = ImageDraw.Draw(dr)
    low = (paint[:-6] > 0.6) & (paint[6:] < 0.1)
    ys, xs = np.nonzero(low)
    if len(xs):
        pick = r.random(len(xs)) < (0.05 / S)
        cols_used = set()
        for y0, x0 in zip(ys[pick], xs[pick]):
            if x0 // (6 * S) in cols_used:
                continue
            cols_used.add(x0 // (6 * S))
            wd = r.uniform(2.0, 6.0) * S
            ln = r.choice([r.uniform(8, 40), r.uniform(30, 110), r.uniform(60, 170)], p=[0.5, 0.35, 0.15]) * S
            ln = min(ln, h - y0 - 8 * S)
            if ln < 6:
                continue
            xw = float(x0)
            steps = int(ln / 2)
            for k in range(steps):
                f = k / max(steps - 1, 1)
                rad = wd * (1.0 - 0.45 * f) * 0.5
                xw += r.uniform(-0.25, 0.25)
                yy = y0 + k * 2
                dd.ellipse([xw - rad, yy - rad, xw + rad, yy + rad], fill=255)
            br = wd * 0.75
            yy = y0 + steps * 2
            dd.ellipse([xw - br, yy - br * 1.1, xw + br, yy + br * 1.2], fill=255)
    drips = np.asarray(dr.filter(ImageFilter.GaussianBlur(0.8 * S)), np.float32) / 255.0
    # Spatter flicked off the fingers.
    sp = Image.new("L", (w, h), 0)
    sd = ImageDraw.Draw(sp)
    ys2, xs2 = np.nonzero(paint > 0.7)
    for i in range(int(40 * len(lines))):
        if not len(xs2):
            break
        j = r.integers(len(xs2))
        a = r.uniform(0, 2 * np.pi)
        dist = r.uniform(12, 60) * S
        cx, cy = xs2[j] + np.cos(a) * dist, ys2[j] + np.sin(a) * dist * 0.6
        rad = r.uniform(0.8, 3.2) * S
        sd.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=int(r.uniform(150, 255)))
    spat = np.asarray(sp, np.float32) / 255.0
    # Smear: where the hand dragged, the paint is thin and streaky.
    streak = fbm(h, w, 2.0, seed + 2, ax=0.05, ay=1.0)
    thin = smooth(0.2, 0.75, streak)
    alpha = np.maximum(paint * (0.72 + 0.28 * thin), drips * 0.95)
    alpha = np.maximum(alpha, spat)
    # A faint smudged halo where the wall soaked some up.
    halo = _blur(paint, 10 * S) * 0.18 * fbm(h, w, 2.0, seed + 3)
    alpha = np.clip(np.maximum(alpha, halo), 0, 1)
    # Colour: dark clotted red where thick, browner where thin; darker rims.
    thick = _blur(alpha, 2.5 * S)
    rim = np.clip(alpha - _blur(alpha, 4 * S), 0, 1)
    dark = col(0.24, 0.015, 0.012)
    thinc = col(0.34, 0.07, 0.04)
    rgb = lerp(thinc, dark, smooth(0.3, 0.9, thick))
    fresh = drips[..., None] * 0.6
    rgb = rgb * (1 - fresh) + col(0.33, 0.02, 0.015) * fresh
    rgb = rgb * (1.0 - 0.45 * rim[..., None])
    rgb *= (0.85 + 0.3 * fbm(h, w, 2.4, seed + 4))[..., None]
    out = np.dstack([np.clip(rgb, 0, 1), alpha * 0.96])
    img = Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").resize((W, H), Image.LANCZOS)
    img.save(os.path.join(TEX, name + ".png"), optimize=True)
    print("  ", name, W, "x", H)


def blood_writings():
    for n in WRITINGS:
        blood_writing(n)


def main():
    print("textures ->", TEX)
    wallpaper("wallpaper_green", col(0.36, 0.42, 0.36), col(0.25, 0.31, 0.27), 1)
    wallpaper("wallpaper_red", col(0.40, 0.17, 0.15), col(0.28, 0.1, 0.09), 2)
    wallpaper("wallpaper_cream", col(0.58, 0.52, 0.40), col(0.47, 0.41, 0.31), 3)
    wood_floor()
    wood_dark()
    plank_rough()
    plaster()
    tile_check()
    tile_white()
    stone()
    brick("brick", 80, soot=0.0)
    brick("brick_soot", 81, soot=0.85)
    concrete()
    roof_tile()
    ext_wall()
    ground()
    fabric()
    metal_rust()
    paper()
    soft_dot()
    painting_family()
    painting_woman()
    key_icon("key_melati", (180, 170, 150, 255), (245, 245, 235, 255), (225, 160, 60, 255), 6, long_petal=True)
    key_icon("key_kamboja", (175, 150, 110, 255), (200, 38, 32, 255), (30, 24, 24, 255), 4)
    key_icon("key_kenanga", (150, 160, 120, 255), (70, 125, 60, 255), (45, 80, 40, 255), 3, long_petal=True)
    key_icon("key_tungku", (120, 112, 104, 255), (0, 0, 0, 0), (0, 0, 0, 0), 0, big=True)
    camera_icon()
    battery_icon()
    crank_icon()
    bedong_icon()
    note_icon()
    launcher_icons()
    blood_writings()


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1:
        # e.g.  python3 tools/gen_textures.py plaster wood_floor
        print("textures ->", TEX)
        jobs = {
            "wallpaper_green": lambda: wallpaper("wallpaper_green", col(0.36, 0.42, 0.36), col(0.25, 0.31, 0.27), 1),
            "wallpaper_red": lambda: wallpaper("wallpaper_red", col(0.40, 0.17, 0.15), col(0.28, 0.1, 0.09), 2),
            "wallpaper_cream": lambda: wallpaper("wallpaper_cream", col(0.58, 0.52, 0.40), col(0.47, 0.41, 0.31), 3),
        }
        for a in sys.argv[1:]:
            if a in jobs:
                jobs[a]()
            else:
                globals()[a]()
    else:
        main()
