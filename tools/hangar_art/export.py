"""Turns the lit render into the game's 360x780 pixel art hangar, with space in the open door."""
import random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops

W, H = 360, 780
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + .03125
yy, xx = np.mgrid[0:H, 0:W]
BM = BAYER[yy % 4, xx % 4]

# Space behind the render: a dithered nebula, stars and the rim of a planet.
neb = np.zeros((H, W, 3)) + (8, 10, 24)
for cx, cy, r, col in ((150, 250, 90, (40, 22, 70)), (230, 300, 80, (10, 45, 70)), (110, 330, 60, (60, 20, 50))):
    d = np.clip(1 - np.hypot(xx - cx, yy - cy) / r, 0, 1)
    neb += d[..., None] * col
neb = np.round((neb + (BM - .5)[..., None] * 12) / 12) * 12
rng = random.Random(3)
space = Image.fromarray(neb.clip(0, 255).astype('uint8'))
draw = ImageDraw.Draw(space)
for i in range(260):
    x, y = rng.randrange(60, 300), rng.randrange(160, 390)
    c = rng.choice([(232, 236, 255), (159, 180, 255), (255, 217, 160), (136, 144, 176)])
    draw.point((x, y), c)
    if i % 40 == 0:
        draw.line((x - 1, y, x + 1, y), c); draw.line((x, y - 1, x, y + 1), c)
d = np.hypot(xx - 300, yy - 500) - 185
base = np.asarray(space, float).copy()
lit = np.clip(1 + d / 45 + (BM - .5) * .25, 0, 1)[..., None]
planet = (np.array((14, 26, 60)) * (1 - lit) + np.array((90, 170, 240)) * lit)
base = np.where((d < 0)[..., None], np.round(planet / 14) * 14, base)
base += (np.clip(1 - np.abs(d) / 6, 0, 1) * .5)[..., None] * (120, 190, 255)
space = Image.fromarray(base.clip(0, 255).astype('uint8')).convert('RGBA')

src = Image.open(sys.argv[1]).convert('RGBA')
pre = np.asarray(src, float).copy()
pre[..., :3] *= pre[..., 3:] / 255
f = src.width // W
pre = pre.reshape(H, f, W, f, 4).mean((1, 3))
alpha = pre[..., 3]
rgb = np.clip(pre[..., :3] / np.maximum(alpha[..., None] / 255, .01), 0, 255)

lum = rgb.mean(2, keepdims=True)
x = np.clip((lum + (rgb - lum) * 1.25) / 255, 0, 1) ** 1.08
x = x + (x * x * (3 - 2 * x) - x) * .45
tone = Image.fromarray((np.clip(x, 0, 1) * 255).astype('uint8')).filter(ImageFilter.UnsharpMask(1, 130, 2))
solid = alpha > 120

a = np.clip(np.asarray(tone, float) + ((BM - .5) * 9)[..., None], 0, 255).astype('uint8')
pal = Image.fromarray(a[solid].reshape(-1, 1, 3)).quantize(96, method=Image.MEDIANCUT, dither=Image.NONE).convert('RGB')
out = np.asarray(space, float)[..., :3].copy()
out[solid] = np.asarray(pal, float).reshape(-1, 3)

em = np.asarray(tone, float)
hot = solid & (((em.max(2) - em.min(2) > 105) & (em.max(2) > 190)) | (em.min(2) > 225))
g = np.zeros_like(em)
g[hot] = em[hot] * .55
glow = Image.fromarray(g.astype('uint8'))
img = Image.fromarray(out.clip(0, 255).astype('uint8'))
img = ImageChops.screen(img, glow.filter(ImageFilter.GaussianBlur(3)))
img = ImageChops.add(img, glow.filter(ImageFilter.GaussianBlur(10)).point(lambda v: int(v * .5)))
img.save(sys.argv[2], optimize=True)
