"""Turns the lit render into the game's 360x780 pixel art cockpit, windows transparent.

    python render.py /tmp/render.png 2 48      # needs `pip install bpy pillow numpy` (Python 3.13)
    python export.py /tmp/render.png ../../art/cockpit.png
"""
import json, random, sys
import numpy as np
from PIL import Image, ImageFilter, ImageChops

W, H = 360, 780
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + .03125
yy, xx = np.mgrid[0:H, 0:W]
BM = BAYER[yy % 4, xx % 4]

src = Image.open(sys.argv[1]).convert('RGBA')
pre = np.asarray(src, float).copy()
pre[..., :3] *= pre[..., 3:] / 255
f = src.width // W
pre = pre.reshape(H, f, W, f, 4).mean((1, 3))
alpha = pre[..., 3]
rgb = np.clip(pre[..., :3] / np.maximum(alpha[..., None] / 255, .01), 0, 255)

# Richer colour and contrast, then a light sharpen so details survive the shrink.
lum = rgb.mean(2, keepdims=True)
x = np.clip((lum + (rgb - lum) * 1.28) / 255, 0, 1) ** 1.18
x = x + (x * x * (3 - 2 * x) - x) * .55
tone = Image.fromarray((np.clip(x, 0, 1) * 255).astype('uint8')).filter(ImageFilter.UnsharpMask(1, 130, 2))
solid = alpha > 120

# A small palette with ordered dithering.
a = np.clip(np.asarray(tone, float) + ((BM - .5) * 9)[..., None], 0, 255).astype('uint8')
pal = Image.fromarray(a[solid].reshape(-1, 1, 3)).quantize(88, method=Image.MEDIANCUT, dither=Image.NONE).convert('RGB')
out = a.astype(float)
out[solid] = np.asarray(pal, float).reshape(-1, 3)
pad = np.pad(solid, 1, mode='edge')
edge = solid & ~(pad[1:-1, :-2] & pad[1:-1, 2:] & pad[:-2, 1:-1] & pad[2:, 1:-1])
out[edge] = out[edge] * .35 + np.array((150, 190, 235)) * .45

# Bloom around the lamps, kept on the cockpit so the view stays clean.
em = np.asarray(tone, float)
hot = solid & (((em.max(2) - em.min(2) > 105) & (em.max(2) > 190)) | (em.min(2) > 215))
g = np.zeros_like(em)
g[hot] = em[hot] * .55
glow = Image.fromarray(g.astype('uint8'))
img = Image.fromarray(out.clip(0, 255).astype('uint8'))
img = ImageChops.screen(img, glow.filter(ImageFilter.GaussianBlur(3)))
img = ImageChops.add(img, glow.filter(ImageFilter.GaussianBlur(12)).point(lambda v: int(v * .6)))
img = img.convert('RGBA')
img.putalpha(Image.fromarray(np.where(solid, 255, 0).astype('uint8')))
img.save(sys.argv[2], optimize=True)
