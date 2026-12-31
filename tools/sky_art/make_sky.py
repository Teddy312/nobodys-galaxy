"""Paints the far sky: the Milky Way with its dust lanes, and two layers of nebula
that the game tints by region. Needs numpy and Pillow.

    python3 tools/sky_art/make_sky.py
"""
import numpy as np
from PIL import Image

W, H = 2048, 1024
rng = np.random.default_rng(12)


def noise(p, freq, seed):
    """Smooth value noise on points in space, so there is no seam and no pinch."""
    table = np.random.default_rng(seed).random((64, 64, 64), dtype=np.float32)
    q = p * freq + 17.3
    i = np.floor(q).astype(np.int32)
    f = (q - i).astype(np.float32)
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * table[(i[..., 0] + dx) % 64, (i[..., 1] + dy) % 64, (i[..., 2] + dz) % 64]
    return out


def fbm(p, freq, seed, layers=5):
    total, amp, norm = 0, 1.0, 0
    for k in range(layers):
        total = total + amp * noise(p, freq * 2 ** k, seed + k)
        norm += amp
        amp *= 0.55
    return total / norm


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


u = (np.arange(W) + 0.5) / W
v = (np.arange(H) + 0.5) / H
lon = (u[None, :] - 0.5) * 2 * np.pi
th = v[:, None] * np.pi
p = np.stack([np.sin(th) * np.sin(lon), np.cos(th) * np.ones_like(lon), np.sin(th) * np.cos(lon)], -1).astype(np.float32)

# The band leans across the sky; its heart lies one way along it.
pole = np.array([-0.45, 0.85, 0.27], np.float32)
pole /= np.linalg.norm(pole)
core = np.cross(pole, [0.2, 0.1, 1.0]).astype(np.float32)
core /= np.linalg.norm(core)
warp = np.stack([fbm(p, 3, 40 + k) - 0.5 for k in range(3)], -1)
lat = np.arcsin(np.clip((p + warp * 0.16) @ pole, -1, 1))
heart = np.clip(p @ core, 0, 1)

glow = np.exp(-(lat / (0.13 + 0.12 * heart ** 3)) ** 2)
wide = np.exp(-(lat / 0.38) ** 2)
clouds = fbm(p + warp * 0.3, 9, 3, 6)
bright = glow * (0.25 + 1.5 * smooth(0.35, 0.75, clouds)) * (0.45 + 0.9 * heart ** 2) + 0.12 * wide
# Dark lanes of dust down the middle.
dust = fbm(p + warp * 0.55, 11, 80, 6)
lane = np.exp(-((lat + (fbm(p, 5, 90) - 0.5) * 0.22) / 0.075) ** 2)
dark = lane * smooth(0.42, 0.6, dust) + 0.55 * wide * smooth(0.56, 0.7, fbm(p + warp, 17, 95, 5))
bright *= 1 - 0.93 * np.clip(dark, 0, 1)

cool = np.array([0.30, 0.36, 0.55])
warm = np.array([0.78, 0.60, 0.42])
mix = (heart ** 2)[..., None]
milky = bright[..., None] * (cool * (1 - mix) + warm * mix) * 0.8
milky += np.array([0.004, 0.005, 0.011])
# Grain: the band is made of stars too many to tell apart.
grain = rng.random((H, W))
milky *= (0.8 + 0.4 * grain)[..., None]
speck = (rng.random((H, W)) < 0.03 * np.clip(bright, 0, 1) * np.sin(th)) * rng.random((H, W))
milky += speck[..., None] * np.array([0.6, 0.65, 0.8])


def nebula(seed, freq, cut):
    w = np.stack([fbm(p, freq * 1.5, seed + 10 + k) - 0.5 for k in range(3)], -1)
    body = smooth(cut, cut + 0.22, fbm(p + w * 0.8, freq, seed, 6))
    wisps = 1 - np.abs(fbm(p + w * 1.3, freq * 4, seed + 20, 5) * 2 - 1)
    holes = smooth(0.45, 0.62, fbm(p + w, freq * 3, seed + 30, 5))
    return np.clip(body * (0.25 + 0.95 * wisps ** 4) * (1 - 0.75 * holes), 0, 1)


neb = np.stack([nebula(200, 1.6, 0.55), nebula(300, 2.3, 0.59), np.zeros((H, W))], -1)

BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16


def save(a, name, steps):
    """A few flat shades with a chequered step between them: the pixel finish."""
    d = np.tile(BAYER, (H // 4, W // 4))[..., None]
    a = np.floor(np.clip(a, 0, 1) * steps + d) / steps
    Image.fromarray((np.clip(a, 0, 1) * 255).round().astype(np.uint8)).save("art/sky/%s.png" % name)


save(milky, "milkyway", 48)
save(neb, "nebula", 20)
