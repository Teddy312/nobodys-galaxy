"""Paints a small map (512x256, longitude across, north up) of each of Sol's worlds.

Earth's coastlines are Natural Earth's public domain 1:110m land polygons:
  python3 tools/world_art/sol_maps.py ne_110m_land.geojson art/worlds/
Features are placed by hand from memory of their real latitudes and longitudes, so
they are recognisable rather than survey-exact.
"""
import json, sys
import numpy as np
from PIL import Image, ImageDraw

W, H = 512, 256
lon = (np.arange(W) + 0.5) / W * 360 - 180
lat = 90 - (np.arange(H) + 0.5) / H * 180
LON, LAT = np.meshgrid(lon, lat)


def vec(la, lo):
    la, lo = np.radians(la), np.radians(lo)
    return np.stack([np.cos(la) * np.sin(lo), np.sin(la), np.cos(la) * np.cos(lo)], -1)


P = vec(LAT, LON)


def noise(p, seed):
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                n = (i[..., 0] + dx) * 374761393 + (i[..., 1] + dy) * 668265263 + (i[..., 2] + dz) * 1274126177 + seed * 1442695041
                n = (n ^ (n >> 13)) * 1103515245
                v = ((n ^ (n >> 16)) & 0xFFFF) / 65535.0
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + v * w
    return out


def fbm(freq, seed, octaves=5, p=None):
    p = P if p is None else p
    out, amp, total = 0, 1.0, 0.0
    for o in range(octaves):
        out = out + noise(p * freq * 2 ** o + 17.3 * o, seed + o) * amp
        total += amp
        amp *= 0.55
    return out / total


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def flat(c):
    return np.ones((H, W, 3)) * rgb(c)


def mix(a, c, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + (rgb(c) if isinstance(c, str) else c) * t


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blot(la, lo, size, rough=0.35, seed=5, squash=1.0):
    """A ragged round patch, `size` degrees across its radius. squash > 1 widens it."""
    d_la = LAT - la
    d_lo = ((LON - lo + 180) % 360 - 180) * np.cos(np.radians(LAT)) / squash
    d = np.hypot(d_la, d_lo) / size + (fbm(9, seed) - 0.5) * rough * 4
    return step(1.15, 0.8, d)


def craters(img, count, seed, small=1.2, big=9.0, dark=0.75, light=1.18, rays=0):
    rng = np.random.default_rng(seed)
    for k in range(count):
        c = rng.normal(size=3)
        c /= np.linalg.norm(c)
        r = np.radians(small + (big - small) * rng.random() ** 4)
        d = np.arccos(np.clip(P @ c, -1, 1)) / r
        floor = step(1.0, 0.75, d)
        rim = np.exp(-((d - 1.0) / 0.14) ** 2)
        img = img * (1 - floor[..., None] * (1 - dark))
        img = img * (1 + rim[..., None] * (light - 1))
        if k < rays:
            spokes = step(0.55, 0.8, noise((P - c * (P @ c)[..., None]) / np.maximum(np.linalg.norm(P - c * (P @ c)[..., None], axis=-1), 1e-3)[..., None] * 9, seed + k))
            img = mix(img, "#e8e6e0", spokes * np.clip(1 - d / 6, 0, 1) * step(1.0, 1.4, d) * 0.5)
    return img


def line(img, points, width, colour, strength=1.0, seed=3):
    """A great-circle-ish crack or canyon through (lat, lon) points."""
    best = np.full((H, W), 9.0)
    wobble = P + (np.stack([fbm(6, seed), fbm(6, seed + 1), fbm(6, seed + 2)], -1) - 0.5) * 0.12
    for (a, b), (c, d) in zip(points, points[1:]):
        u, v = vec(a, b), vec(c, d)
        t = np.clip(((wobble - u) @ (v - u)) / ((v - u) @ (v - u)), 0, 1)
        best = np.minimum(best, np.linalg.norm(wobble - (u + (v - u) * t[..., None]), axis=-1))
    return mix(img, colour, step(np.radians(width) * 1.6, np.radians(width) * 0.4, best) * strength)


def bands(stops, warp=0.0, seed=2, stretch=(1.0, 6.0, 1.0)):
    """Belts by latitude: stops are (latitude, colour) from north to south."""
    q = P * np.array(stretch)
    la = LAT + (fbm(2.2, seed, 5, q) - 0.5) * warp
    xs = [-s[0] for s in stops]
    cols = np.array([rgb(s[1]) for s in stops])
    return np.stack([np.interp(-la, xs, cols[:, i]) for i in range(3)], -1)


def earth(path):
    mask = Image.new("L", (W * 4, H * 4), 0)
    draw = ImageDraw.Draw(mask)
    for feature in json.load(open(path))["features"]:
        g = feature["geometry"]
        for poly in (g["coordinates"] if g["type"] == "MultiPolygon" else [g["coordinates"]]):
            for n, ring in enumerate(poly):
                draw.polygon([((x + 180) / 360 * W * 4, (90 - y) / 180 * H * 4) for x, y in ring], fill=0 if n else 255)
    land = np.array(mask.resize((W, H), Image.LANCZOS), float) / 255
    img = mix(flat("#153a6e"), "#1f5a92", step(0.4, 0.7, fbm(3, 1)))
    ground = mix(flat("#3f7a3a"), "#6b8f45", step(0.42, 0.62, fbm(7, 2)))
    ground = mix(ground, "#2e5f34", step(12, 3, np.abs(LAT) + (fbm(8, 3) - 0.5) * 16))
    dry = np.zeros((H, W))
    for la, lo, s, sq in [(23, 10, 11, 2.2), (23, 46, 9, 1.0), (30, 60, 7, 1.6), (42, 95, 7, 2.2),
                          (-25, 134, 11, 1.5), (-23, -69, 5, 0.6), (33, -112, 6, 1.0), (-24, 19, 6, 1.0), (45, 62, 6, 1.6)]:
        dry = np.maximum(dry, blot(la, lo, s, 0.3, 7, sq))
    ground = mix(ground, "#c9a866", dry)
    ground = mix(ground, "#8a7b62", blot(33, 87, 8, 0.3, 9, 1.9))
    ground = mix(ground, "#6f7f5a", step(52, 66, LAT + (fbm(6, 4) - 0.5) * 18))
    img = mix(img, ground, land)
    ice = np.maximum(step(70, 78, np.abs(LAT) + (fbm(6, 5) - 0.5) * 16), land * blot(73, -40, 11, 0.2, 11))
    ice = np.maximum(ice, step(-60, -66, LAT) * land)
    return mix(img, "#eef3f8", ice)


def mars():
    img = mix(flat("#b5562e"), "#cf7a45", step(0.4, 0.65, fbm(3, 20)))
    for la, lo, s, sq in [(10, 70, 11, 0.6), (-8, 30, 12, 2.0), (-20, -20, 14, 2.4), (-30, 140, 14, 2.6),
                          (45, -30, 14, 2.0), (-25, -90, 9, 1.8), (50, 110, 10, 2.5), (-5, -5, 8, 2.0)]:
        img = mix(img, "#6e3526", blot(la, lo, s, 0.45, int(abs(lo)) + 3, sq) * 0.85)
    img = mix(img, "#e0a271", blot(-42, 70, 19, 0.15, 31, 1.2) * 0.8)   # Hellas
    img = craters(img, 90, 22, 1.0, 7.0, 0.88, 1.1)
    img = line(img, [(-6, -100), (-8, -80), (-13, -62), (-10, -45), (-4, -35)], 1.6, "#4a1f17")   # Mariner valley
    for la, lo, s in [(18, -133, 6.0), (11, -104, 3.0), (1, -113, 3.0), (-9, -121, 3.0)]:
        img = mix(img, "#8a3f28", blot(la, lo, s, 0.08, 40))
        img = mix(img, "#d99a6c", blot(la, lo, s * 0.45, 0.08, 41))
        img = mix(img, "#54251a", blot(la, lo, s * 0.16, 0.05, 42))
    cap = step(76, 80, LAT + (fbm(8, 25) - 0.5) * 10)
    return mix(mix(img, "#f2ede8", cap), "#f2ede8", step(-80, -84, LAT + (fbm(8, 26) - 0.5) * 10))


def mercury():
    img = mix(flat("#7d756d"), "#a79d92", step(0.38, 0.66, fbm(4, 30)))
    img = mix(img, "#c9bfb0", blot(30, -170, 15, 0.2, 31) * 0.7)
    return craters(img, 420, 32, 0.8, 11.0, 0.8, 1.22, 6)


def luna():
    img = mix(flat("#a9a8a4"), "#c6c4be", step(0.4, 0.62, fbm(5, 50)))
    for la, lo, s, sq in [(33, -16, 17, 1.0), (28, 17, 10, 1.0), (8, 31, 11, 1.1), (17, 59, 7, 1.0),
                          (-7, 52, 9, 0.8), (18, -57, 22, 0.8), (-21, -17, 10, 1.2), (-15, 35, 5, 1.0), (56, 0, 6, 4.5), (-24, -39, 6, 1.0)]:
        img = mix(img, "#62646a", blot(la, lo, s, 0.22, int(abs(lo)) + 51, sq) * 0.92)
    img = craters(img, 300, 52, 0.8, 6.0, 0.86, 1.16)
    rng_img = img
    for la, lo, s in [(-43, -11, 4.0), (10, -20, 4.5), (8, -38, 2.5)]:   # Tycho, Copernicus, Kepler
        c = vec(la, lo)
        d = np.arccos(np.clip(P @ c, -1, 1))
        flat_dir = P - c * (P @ c)[..., None]
        flat_dir /= np.maximum(np.linalg.norm(flat_dir, axis=-1), 1e-3)[..., None]
        spokes = step(0.55, 0.8, noise(flat_dir * 8, int(s * 10)))
        rng_img = mix(rng_img, "#eceae4", spokes * np.clip(1 - d / np.radians(s * 9), 0, 1) * 0.45)
        rng_img = mix(rng_img, "#f4f2ec", np.exp(-((d / np.radians(s) - 1) / 0.3) ** 2))
    return rng_img


def venus():
    q = P * np.array([1.0, 3.2, 1.0])
    swirl = fbm(2.0, 60, 5, q + (fbm(1.6, 61)[..., None] - 0.5) * 2.2)
    img = mix(flat("#d9b36a"), "#f4e2ae", step(0.38, 0.66, swirl))
    img = mix(img, "#b98a48", step(0.56, 0.72, fbm(3, 62, 5, q)) * 0.6)
    return mix(img, "#f8eccb", step(55, 80, np.abs(LAT)))


def jupiter():
    img = bands([(90, "#6d6a70"), (62, "#8a7d72"), (52, "#c5ab8c"), (45, "#94705a"), (37, "#d8c3a4"), (31, "#a87b5c"),
                 (25, "#e8d8bc"), (19, "#a65f3e"), (10, "#b9774f"), (7, "#f2e6cc"), (0, "#e5cfa6"), (-7, "#f4e8ce"),
                 (-11, "#b06a45"), (-19, "#c08560"), (-24, "#ead9bb"), (-31, "#b08466"), (-37, "#d9c4a6"),
                 (-46, "#927260"), (-60, "#8c7e74"), (-90, "#69666e")], 7.0, 70)
    turb = fbm(7, 71, 4, P * np.array([1.0, 4.0, 1.0]) + (fbm(5, 72)[..., None] - 0.5) * 0.7)
    img = img * (0.84 + 0.32 * turb)[..., None]
    d_la = (LAT + 22) / 7.5
    d_lo = ((LON - 20 + 180) % 360 - 180) * np.cos(np.radians(LAT)) / 13
    d = np.hypot(d_la, d_lo)
    img = mix(img, "#efe0c4", step(1.55, 1.2, d))
    swirl = noise(np.stack([d_la * 2.5, d_lo * 2.5, d * 6], -1), 73)
    img = mix(img, mix(flat("#b4492f"), "#d9825a", step(0.35, 0.7, swirl)), step(1.1, 0.85, d))
    for lo in (-130, -95, -60):
        img = mix(img, "#f4efe2", blot(-33, lo, 2.2, 0.05, 74))
    return img


def saturn():
    img = bands([(90, "#6f7f86"), (70, "#8d9a96"), (60, "#b9ae8c"), (45, "#d9c493"), (33, "#c4a674"), (25, "#e8d6a6"),
                 (15, "#d3b681"), (6, "#f0e0b2"), (-6, "#f2e3b8"), (-15, "#d0b17c"), (-26, "#e5d09f"),
                 (-38, "#bfa273"), (-55, "#c7b58c"), (-90, "#86836f")], 3.0, 80)
    return img * (0.94 + 0.12 * fbm(8, 81, 4, P * np.array([1.0, 6.0, 1.0])))[..., None]


def uranus():
    img = bands([(90, "#cdeeed"), (55, "#b3e2e4"), (30, "#9fd6dc"), (0, "#98d2da"), (-35, "#a3d8dd"), (-90, "#8cc4cf")], 2.0, 90)
    return img * (0.97 + 0.06 * fbm(3, 91, 4, P * np.array([1.0, 5.0, 1.0])))[..., None]


def neptune():
    img = bands([(90, "#2b4d9c"), (55, "#3c6cc4"), (30, "#4a7ed4"), (10, "#3a68c2"), (-20, "#4d82d8"),
                 (-45, "#2f58ac"), (-70, "#4474c8"), (-90, "#27468e")], 6.0, 95)
    img = img * (0.9 + 0.2 * fbm(5, 96, 4, P * np.array([1.0, 5.0, 1.0])))[..., None]
    img = mix(img, "#182f6a", blot(-22, -10, 6, 0.08, 97, 2.0))
    streak = step(0.66, 0.8, fbm(5, 98, 4, P * np.array([1.0, 8.0, 1.0])))
    return mix(img, "#e6f0fb", streak * np.maximum(blot(-28, 5, 9, 0.3, 99, 3.0), blot(30, -40, 8, 0.4, 100, 4.0)))


def io():
    img = mix(flat("#e3c552"), "#f1e59a", step(0.42, 0.62, fbm(4, 110)))
    img = mix(img, "#c98a35", step(0.55, 0.7, fbm(5, 111)))
    img = mix(img, "#f3f0d8", step(0.62, 0.74, fbm(7, 112)))
    img = mix(img, "#8d6a3c", step(45, 75, np.abs(LAT) + (fbm(6, 113) - 0.5) * 20) * 0.7)
    rng = np.random.default_rng(114)
    for k in range(38):
        la, lo, s = np.degrees(np.arcsin(rng.uniform(-0.9, 0.9))), rng.uniform(-180, 180), rng.uniform(1.0, 3.4)
        img = mix(img, "#b8502c", blot(la, lo, s * 2.0, 0.2, 115 + k) * 0.6)
        img = mix(img, "#3a2418", blot(la, lo, s * 0.7, 0.15, 160 + k))
    img = mix(img, "#c4572f", blot(-18, -90, 20, 0.05, 200) * (1 - blot(-18, -90, 15, 0.05, 201)))   # Pele's ring
    return mix(img, "#2c1a12", blot(-18, -90, 4, 0.15, 202))


def europa():
    img = mix(flat("#d8d2c4"), "#efece2", step(0.4, 0.65, fbm(4, 120)))
    img = mix(img, "#b08a68", step(0.55, 0.72, fbm(3, 121)) * 0.7)
    rng = np.random.default_rng(122)
    for k in range(34):
        a = (np.degrees(np.arcsin(rng.uniform(-1, 1))), rng.uniform(-180, 180))
        b = (np.clip(a[0] + rng.uniform(-40, 40), -85, 85), a[1] + rng.uniform(-90, 90))
        img = line(img, [a, b], rng.uniform(0.25, 0.8), "#94563c", 0.85, 123 + k)
    return img


def ganymede():
    img = mix(flat("#8a8078"), "#a39a90", step(0.4, 0.62, fbm(5, 130)))
    for la, lo, s, sq in [(30, -140, 32, 1.3), (-20, 40, 28, 1.2), (20, 110, 18, 1.0), (-45, -60, 20, 1.6)]:
        img = mix(img, "#5a524c", blot(la, lo, s, 0.35, 131 + int(abs(lo)), sq) * 0.85)
    rng = np.random.default_rng(132)
    for k in range(20):
        a = (np.degrees(np.arcsin(rng.uniform(-1, 1))), rng.uniform(-180, 180))
        img = line(img, [a, (np.clip(a[0] + rng.uniform(-30, 30), -80, 80), a[1] + rng.uniform(-60, 60))], 1.6, "#c4bcb0", 0.7, 133 + k)
    img = craters(img, 130, 134, 0.8, 5.0, 0.95, 1.3, 8)
    return mix(img, "#e4e6ea", step(55, 75, np.abs(LAT) + (fbm(6, 135) - 0.5) * 18) * 0.75)


def callisto():
    img = mix(flat("#4e443c"), "#6a5e52", step(0.4, 0.65, fbm(5, 140)))
    img = craters(img, 520, 141, 0.7, 5.0, 0.95, 1.55)
    for k, (la, lo) in enumerate([(15, -55), (-30, 100)]):   # Valhalla and Asgard
        c = vec(la, lo)
        d = np.degrees(np.arccos(np.clip(P @ c, -1, 1))) + (fbm(8, 142 + k) - 0.5) * 3
        img = mix(img, "#8d8276", step(36 - k * 10, 6, d) * (0.5 + 0.5 * np.cos(d * 1.25 + (fbm(14, 145) - 0.5) * 6)) * 0.6)
        img = mix(img, "#cfc6b8", step(11, 5, d) * (1 - k * 0.4))
    return img


def titan():
    img = mix(flat("#c8862f"), "#dda246", step(0.4, 0.65, fbm(2, 150)))
    img = mix(img, "#9c6426", blot(-5, 20, 22, 0.5, 151, 2.4) * 0.45)
    return mix(img, "#8a5a2c", step(55, 85, LAT) * 0.6)


def enceladus():
    img = mix(flat("#c6d2de"), "#e8eef4", step(0.4, 0.65, fbm(5, 160)))
    img = craters(img * (1 - 0 * LAT[..., None]), 120, 161, 0.8, 5.0, 0.93, 1.05)
    for k, lo in enumerate([-60, -20, 20, 60]):   # the tiger stripes
        img = line(img, [(-68, lo - 40), (-80, lo), (-70, lo + 60)], 1.3, "#4f9ac4", 0.95, 162 + k)
    return img


def rhea():
    img = mix(flat("#a8a6a2"), "#c4c2bd", step(0.4, 0.65, fbm(4, 170)))
    for k in range(3):
        img = line(img, [(40 - k * 18, 60 + k * 10), (0 - k * 8, 95 + k * 14), (-35, 120 + k * 8)], 0.9, "#eeece8", 0.8, 171 + k)
    return craters(img, 380, 172, 0.8, 9.0, 0.86, 1.2, 2)


def titania():
    img = mix(flat("#8f8780"), "#a69e96", step(0.4, 0.65, fbm(4, 180)))
    img = craters(img, 260, 181, 0.8, 8.0, 0.86, 1.2)
    return line(img, [(35, -50), (5, -20), (-30, -5), (-55, 30)], 1.8, "#4f4843", 0.9, 182)


def oberon():
    img = mix(flat("#76685f"), "#8d7d72", step(0.4, 0.65, fbm(4, 190)))
    img = craters(img, 200, 191, 0.9, 10.0, 0.7, 1.3, 7)
    return img


def triton():
    img = mix(flat("#c9a9a0"), "#e3cdc4", step(0.4, 0.62, fbm(5, 210)))
    wrinkle = step(0.05, 0.0, np.abs(fbm(11, 211) - 0.5))
    img = mix(img, mix(flat("#8fa39a"), "#a9b6a8", step(0.4, 0.6, fbm(14, 212))), step(-5, 8, LAT + (fbm(5, 213) - 0.5) * 25))
    img = mix(img, "#6f7f78", wrinkle * step(-5, 8, LAT) * 0.8)
    img = mix(img, "#f4e6e2", step(-8, -22, LAT + (fbm(6, 214) - 0.5) * 30) * 0.8)
    for k, (la, lo) in enumerate([(-48, -20), (-55, 20), (-40, 45), (-60, -60)]):
        img = line(img, [(la, lo), (la + 6, lo + 28)], 0.9, "#5a4a46", 0.85, 215 + k)
    return img


def crater_tile(side=512):
    """Mid grey leaves the ground be, darker is floor, lighter is lip. Wraps both ways."""
    rng = np.random.default_rng(11)
    shade = np.full((side, side), 0.5)
    for r in sorted(4 + 56 * rng.random(260) ** 4, reverse=True):
        x, y = rng.random(2) * side
        reach = int(r * 1.6) + 1
        dx, dy = np.meshgrid(np.arange(-reach, reach + 1), np.arange(-reach, reach + 1))
        d = np.hypot(dx, dy) / r
        ix, iy = (dx + int(x)) % side, (dy + int(y)) % side
        old = shade[iy, ix]
        # Lit from one side inside the bowl, so it reads as a dent.
        bowl = 0.36 + 0.17 * np.clip((dx + dy) / (r * 1.4), -1, 1) * d
        lip = np.exp(-((d - 1) / 0.13) ** 2)
        outer = old + (0.5 - old) * 0.5 * (1 - step(1.0, 1.6, d)) + 0.24 * lip
        shade[iy, ix] = np.where(d > 1.6, old, np.where(d < 0.9, bowl, outer))
    return np.clip(shade * 255, 0, 255)


if __name__ == "__main__":
    out = sys.argv[2].rstrip("/")
    worlds = {"mercury": mercury, "venus": venus, "earth": lambda: earth(sys.argv[1]), "mars": mars,
              "jupiter": jupiter, "saturn": saturn, "uranus": uranus, "neptune": neptune, "luna": luna, "io": io,
              "europa": europa, "ganymede": ganymede, "callisto": callisto, "titan": titan,
              "enceladus": enceladus, "rhea": rhea, "titania": titania, "oberon": oberon, "triton": triton}
    for name, paint in worlds.items():
        Image.fromarray(np.clip(paint(), 0, 255).astype(np.uint8)).save(f"{out}/{name}.png", optimize=True)
    Image.fromarray(crater_tile().astype(np.uint8)).save(f"{out}/craters.png", optimize=True)
