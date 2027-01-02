"""Turns a lit render and its shape passes into 360x780 pixel art with clear windows.
Every pixel takes its colour from one piece only, so edges stay crisp; ridges catch a
light pixel, gaps and overlaps get a dark one; then a small palette with a fine dither."""
import json, os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.cluster.vq import kmeans2

CROWN = int(os.environ.get('CROWN', 0))      # rows above the picture's top edge
W, H, CX, CY = 360, 780 + CROWN, 180.0, 330.0 + CROWN
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + 1/32 - .5
yy, xx = np.mgrid[0:H, 0:W]; BM = BAYER[yy % 4, xx % 4]

def to_srgb(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * x ** (1/2.4) - .055)
def to_lin(x): return np.where(x <= .04045, x / 12.92, ((x + .055) / 1.055) ** 2.4)
M1 = np.array([[.4122214708, .5363325363, .0514459929], [.2119034982, .6806995451, .1073969566], [.0883024619, .2817188376, .6299787005]])
M2 = np.array([[.2104542553, .7936177850, -.0040720468], [1.9779984951, -2.4285922050, .4505937099], [.0259040371, .7827717662, -.8086757660]])
def oklab(rgb):
    """from display colours 0..1"""
    l = to_lin(rgb) @ M1.T; return np.cbrt(np.maximum(l, 0)) @ M2.T
def unok(lab):
    l = (lab @ np.linalg.inv(M2).T) ** 3; return to_srgb(l @ np.linalg.inv(M1).T)

def load(src):
    lit = np.load(src + '.npy').astype(float); nn = np.load(src + '_n.npy').astype(float); dd = np.load(src + '_d.npy').astype(float)
    f = lit.shape[0] // H
    def tiles(a): return a.reshape(H, f, W, f, -1).transpose(0, 2, 1, 3, 4).reshape(H, W, f*f, -1)
    lit, nn, dd = tiles(lit), tiles(nn), tiles(dd)
    cover = (dd[..., 3] > .5).mean(2); solid = cover >= .5
    pid = np.where(dd[..., 3] > .5, dd[..., 1], -1)
    # the piece that fills most of the pixel
    same = (pid[..., None] == pid[..., None, :]).sum(3); same = np.where(pid >= 0, same, 0); pick = same.argmax(2)
    main = np.take_along_axis(pid, pick[..., None], 2)[..., 0]
    mask = (pid == main[..., None]) & (pid >= 0); wt = mask / np.maximum(mask.sum(2, keepdims=True), 1)
    a = np.maximum(lit[..., 3:], .2); col = ((lit[..., :3] / a) * wt[..., None]).sum(2)
    near = np.take_along_axis(nn, pick[..., None, None], 2)[:, :, 0, :3] * 2 - 1
    dep = (dd[..., 0] * wt).sum(2); dep = np.where(solid, dep, 1e3)
    return col, near, dep, np.where(solid, main, -1), solid

def edges(nrm, dep, pid, solid, F=350.0, big=.035, fold=.30):
    """(light, dark) in 0..1: where a ridge catches light and where a gap or overlap is dark."""
    pos = np.stack([(xx + .5 - CX) * dep / F, dep, (CY - yy - .5) * dep / F], -1)
    light = np.zeros((H, W)); dark = np.zeros((H, W)); rim = np.zeros((H, W))
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        n2 = np.roll(nrm, (-dy, -dx), (0, 1)); d2 = np.roll(dep, (-dy, -dx), (0, 1)); p2 = np.roll(pid, (-dy, -dx), (0, 1)); q2 = np.roll(pos, (-dy, -dx), (0, 1)); s2 = np.roll(solid, (-dy, -dx), (0, 1))
        inb = np.ones((H, W), bool)
        if dy == 1: inb[-1] = False
        if dy == -1: inb[0] = False
        if dx == 1: inb[:, -1] = False
        if dx == -1: inb[:, 0] = False
        ok = solid & s2 & inb
        behind = ok & (dep > d2 * (1 + big))                # we are behind the neighbour: its shadow falls here
        infront = ok & (d2 > dep * (1 + big))
        flat = ok & ~behind & ~infront
        turn = 1 - (nrm * n2).sum(-1)
        conv = ((n2 - nrm) * (q2 - pos)).sum(-1) > 0
        ridge = flat & (turn > fold) & conv
        crease = flat & (turn > fold) & ~conv
        seam = flat & (p2 != pid) & (turn <= fold) & (dep > d2)
        dark = np.maximum(dark, behind * 1.0); dark = np.maximum(dark, crease * .55); dark = np.maximum(dark, seam * .5)
        up = np.clip(nrm[..., 2] * .5 + .5, 0, 1)
        light = np.maximum(light, ridge * (.55 + .45 * up)); light = np.maximum(light, infront * (.35 + (dy == -1) * .5))
        rim = np.maximum(rim, (solid & ~s2 & inb) * 1.0)
    return light, dark, rim

def tone(c):
    """Light to screen: bright things keep their colour and only the brightest go white."""
    m = np.maximum(c.max(-1, keepdims=True), 1e-6); y = 1 - np.exp(-m * 1.25); c = c / m * y
    w = np.clip((m - 1.6) / 6, 0, 1) ** .8 * .8; return to_srgb(c * (1 - w) + y * w)

def curve(x, k):
    """more contrast round the middle, 0..1"""
    return x + k * (x * x * (3 - 2 * x) - x)

def pixelize(src, expo=1.0, gamma=1.0, contrast=.4, sat=1.15, colours=56, dither=.022, lift=.16, drop=.42, rim=(1, .9, .7), rimk=.35,
             bloom=.5, bloom_at=.82, F=350.0, tint=None, seed=3, edgeparts=None):
    col, nrm, dep, pid, solid = load(src)
    x = tone(np.maximum(col, 0) * expo) ** gamma; x = curve(x, contrast)
    lab = oklab(np.clip(x, 0, 1)); lab[..., 1:] *= sat
    li, da, rm = edges(nrm, dep, pid, solid, F)
    hot = np.clip((x.max(-1) - .97) / .03, 0, 1) * 0
    L = lab[..., 0]; L = L * (1 - drop * da) ; L = L + lift * li * (1 - da) * (.35 + L) ; lab[..., 0] = np.clip(L, 0, 1)
    if tint is not None:                                     # shadows lean to one colour, lights to another
        sh, hi = oklab(np.array(tint[0]) / 255.), oklab(np.array(tint[1]) / 255.); k = tint[2]; t = np.clip(lab[..., :1], 0, 1)
        lab[..., 1:] += ((1 - t) ** 2 * sh[1:] + t ** 2 * hi[1:]) * k
    if rimk:
        r = oklab(np.array(rim, float)); w = (rm * rimk)[..., None]; lab = lab * (1 - w) + r * w
    lab[~solid] = 0
    # palette
    pts = lab[solid]; rng = np.random.default_rng(seed); sub = pts[rng.integers(0, len(pts), 30000)]
    weight = np.array([1.0, 1.35, 1.35]); cen, _ = kmeans2(sub * weight, colours, iter=25, minit='++', seed=seed)
    cen = cen[np.isfinite(cen).all(1)]
    dl = lab.copy(); dl[..., 0] += BM * dither * 2; q = dl[solid] * weight
    idx = np.empty(len(q), int)
    for i in range(0, len(q), 20000): idx[i:i+20000] = ((q[i:i+20000, None] - cen[None]) ** 2).sum(-1).argmin(1)
    out = np.zeros((H, W, 3)); out[solid] = np.clip(unok(cen[idx] / weight), 0, 1)
    # the modern glow over it
    lum = out.max(-1); chroma = out.max(-1) - out.min(-1)
    lit = json.load(open(src + '.json')).get('lit', []); lampy = solid & (col.max(-1) * expo > 1.1) & np.isin(np.floor(pid + .01), lit); pixelize.hot = np.where(lampy[..., None], np.clip(tone(np.maximum(col, 0) * .8), 0, 1), 0)
    g = np.where((solid & ((lum > bloom_at) & (chroma > .38)) | lampy)[..., None], out, 0)
    if bloom:
        b = gaussian_filter(g, (2.2, 2.2, 0)) * .9 + gaussian_filter(g, (9, 9, 0)) * .9
        b = b * bloom; out = np.where(solid[..., None], 1 - (1 - out) * (1 - np.clip(b, 0, 1)), 0)
    rgba = np.zeros((H, W, 4), 'u1'); rgba[..., :3] = (np.clip(out, 0, 1) * 255 + .5).astype('u1'); rgba[..., 3] = solid * 255
    return Image.fromarray(rgba, 'RGBA')

if __name__ == '__main__':
    import sys
    im = pixelize(sys.argv[1]); bg = Image.new('RGBA', im.size, (10, 12, 26, 255)); bg.alpha_composite(im); bg.convert('RGB').resize((W*3, H*3), 0).save(sys.argv[2])
