"""Paints art/map/galaxy.png: the Milky Way seen from above, for the star map.

Arms after Reid et al. 2019 (arXiv 1910.03357), as in scripts/galaxy/milky_way.gd;
bar and bulge likewise. The picture is a square 110,000 light years across, centred on
the galaxy's centre: across it x (Sol towards the centre), down it z (longitude 90).
Run: python3 tools/stars/galaxy_art.py
"""
import math, os
import numpy as np
from PIL import Image

SIZE = 768
SPAN = 110000.0
KPC = 3261.6
R_EDGE = 15.3


def fit(rk, bk, lo, hi, b):
    return rk * np.exp(-np.radians(b - bk) * np.tan(np.radians(np.where(b < bk, lo, hi))))


def arm(rk, bk, lo, hi, m0, m1, far_out, far_in, out_pitch=12.0, in_pitch=12.0):
    b = np.linspace(far_out, far_in, 700)
    r = fit(rk, bk, lo, hi, np.clip(b, m0, m1))
    r = r * np.exp(np.where(b < m0, np.radians(m0 - b) * math.tan(math.radians(out_pitch)), 0))
    r = r * np.exp(np.where(b > m1, -np.radians(b - m1) * math.tan(math.radians(in_pitch)), 0))
    return b, r, np.where((b >= m0) & (b <= m1), 1.0, 0.7)


def norma_outer():
    """One arm: Norma on the inside, the Outer arm a turn further out."""
    bo = np.linspace(-520, -289, 300)
    ro = fit(12.24, 18, 3.0, 9.4, np.clip(bo + 360, -16, 71))
    ro = ro * np.exp(np.where(bo < -376, np.radians(-376 - bo) * math.tan(math.radians(9)), 0))
    bm = np.linspace(-289, 5, 300)[1:-1]
    r1 = fit(4.46, 18, -1.0, 19.5, 5.0)
    rm = np.exp(np.interp(bm, [-289, 5], [math.log(ro[-1]), math.log(r1)]))
    bn = np.linspace(5, 60, 100)
    rn = fit(4.46, 18, -1.0, 19.5, bn)
    b = np.concatenate([bo, bm, bn])
    r = np.concatenate([ro, rm, rn])
    return b, r, np.where(((b >= -376) & (b <= -289)) | (b >= 5), 1.0, 0.7)


ARMS = [
    (arm(4.91, 23, 14.1, 12.1, 0, 104, -330, 60), 1.0),             # Scutum-Centaurus
    (arm(8.87, 40, 10.3, 8.7, -23, 115, -230, 208, 10.0, 9.0), 1.0),  # Perseus
    (arm(6.04, 24, 17.1, 1.0, 2, 97, -300, 200), 0.55),             # Sagittarius
    (norma_outer(), 0.5),
    (arm(8.26, 9, 11.4, 11.4, -8, 34, -20, 45), 0.35),              # Local
]


def cloud():
    """Points (towards centre from the centre, towards 90) with their colours."""
    rng = np.random.default_rng(7)
    pts, cols = [], []

    def add(p, c, w):
        pts.append(p[:, :2])
        cols.append(np.tile(np.array(c) / 255.0, (len(p), 1)) * np.asarray(w).reshape(-1, 1))

    for (b, r, sure), strength in ARMS:
        ok = (r < R_EDGE) & (r > 3.0)
        b, r, sure = b[ok], r[ok], sure[ok]
        rad = np.radians(b)
        xy = np.stack([-r * np.cos(rad), r * np.sin(rad)], 1) * KPC
        seg = np.hypot(*np.diff(xy, axis=0).T)
        length = seg.sum()
        n = int(length * (0.25 + 0.75 * strength) * 0.34)
        i = rng.choice(len(seg), n, p=seg / length)
        t = rng.random(n)[:, None]
        at = xy[i] * (1 - t) + xy[i + 1] * t
        width = (0.2 + 0.035 * np.maximum(r[i] - 4, 0)) * KPC
        p = at + rng.normal(0, 1, (n, 2)) * width[:, None]
        fade = np.clip((R_EDGE - r[i]) / 7.0, 0, 1) * strength * sure[i]
        add(p, (105, 155, 245), fade * 0.62)
        m = max(n // 260, 8)
        for k in rng.choice(n, m):
            c = p[k] + rng.normal(0, 350, 2)
            add(c + rng.normal(0, 260, (22, 2)), (205, 232, 255), np.full(22, fade[k] * 1.5))
            add(c + rng.normal(0, 170, (9, 2)), (255, 130, 190), np.full(9, fade[k] * 1.6))
    # the old stars: nearly as thick between the arms as in them
    n = 330000
    r = rng.gamma(2.0, 2.6 * KPC, n)
    th = rng.uniform(0, math.tau, n)
    keep = r < R_EDGE * KPC * (1 + rng.normal(0, .06, n))
    add(np.stack([r * np.cos(th), r * np.sin(th)], 1)[keep], (158, 146, 196), np.full(keep.sum(), .27))
    add(rng.normal(0, 1, (40000, 2)) * 2600, (255, 196, 120), np.full(40000, .5))
    n = 42000
    u = np.clip(rng.normal(0, 2.4, n), -5.0, 5.0) * KPC
    v = rng.normal(0, 1500, n)
    # the bar lies along (-0.866, 0.5): its near end towards longitude 90
    add(np.stack([-0.866 * u - 0.5 * v, 0.5 * u - 0.866 * v], 1), (255, 210, 150), np.full(n, .45))
    return np.concatenate(pts), np.concatenate(cols)


def main():
    p, c = cloud()
    buf = np.zeros((SIZE, SIZE, 3))
    x = np.floor((p[:, 0] / SPAN + 0.5) * SIZE).astype(int)
    y = np.floor((p[:, 1] / SPAN + 0.5) * SIZE).astype(int)
    m = (x >= 0) & (x < SIZE) & (y >= 0) & (y < SIZE)
    # as bright per screen pixel as the agreed mockup, which was 360 pixels wide
    np.add.at(buf, (y[m], x[m]), c[m] * 0.13 * (SIZE / 420.0) ** 2)
    buf = 1 - np.exp(-buf * 1.25)
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    buf = np.clip(np.floor(buf * 14 + bayer[yy % 4, xx % 4][..., None] + 0.5) / 14, 0, 1)
    alpha = buf.max(axis=2)
    rgb = buf / np.maximum(alpha, 1e-6)[..., None]
    out = np.dstack([rgb, alpha])
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "map", "galaxy.png")
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA").save(path, optimize=True)
    print(os.path.getsize(path), "bytes")


main()
