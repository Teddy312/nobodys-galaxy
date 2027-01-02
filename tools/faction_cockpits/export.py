"""Turns the renders of one cockpit into what the game loads.

    python export.py NAME FOLDER

reads FOLDER/NAME and FOLDER/NAME_lever (see README.md) and writes
    art/cockpits/NAME_small.png          the cockpit, clear where the windows are
    art/cockpits/levers/NAME_small.png   its throttle handle
    NAME's lines in scripts/cockpit_layouts.gd

What never changes is painted into the picture: the dark of the screens, the rings of the
radar, the light and the reflections on the glass. Anything that is less than half there
counts as window, so the glass stays below that."""
import json, math, os, pathlib, re, sys
os.environ.setdefault('CROWN', '100')
import numpy as np
import cv2
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, label, distance_transform_edt, binary_dilation
import pix

HERE = pathlib.Path(__file__).resolve().parent; REPO = HERE.parent.parent
W, H, UP = pix.W, pix.H, pix.CROWN                # H counts the rows above the picture's top edge too
FONT = {k: [int(n) for n in v.split(',')] for k, v in re.findall(r'"(.)":\s*\[([\d,\s]+)\]', (REPO / 'scripts/pixel.gd').read_text())}
MAIN = {'mandate': (255, 184, 76), 'meridian': (84, 206, 255), 'clans': (112, 232, 112), 'choir': (255, 70, 80), 'verdant': (196, 140, 255)}
PALE = {'mandate': (255, 232, 180), 'meridian': (222, 244, 255), 'clans': (255, 214, 130), 'choir': (255, 186, 180), 'verdant': (150, 255, 190)}
LOOK = {
    'mandate': dict(colours=64, dither=.008, sat=1.08, contrast=.45, rim=(1, .86, .62)),
    'meridian': dict(colours=64, dither=.008, sat=1.05, contrast=.35, rim=(.75, .92, 1)),
    'clans': dict(colours=72, dither=.008, sat=1.10, contrast=.45, rim=(1, .84, .6)),
    'choir': dict(colours=64, dither=.008, sat=1.12, contrast=.40, lift=.20, rim=(.72, .80, 1), rimk=.45, expo=1.15),
    'verdant': dict(colours=80, dither=.008, sat=1.10, contrast=.42, lift=.14, rim=(.85, 1, .7), rimk=.30)}
# the glass: its colour, the pale line along the frame, slanted reflections (shift, width, strength), their slope
GLASS = {
    'mandate': dict(col=(255, 224, 160), edge=.20, bands=((-46, 16, .06), (-24, 5, .05), (38, 12, .05)), lean=.5),
    'meridian': dict(col=(150, 214, 255), edge=.30, bands=((-46, 20, .07), (-22, 6, .05), (40, 10, .05)), lean=.5, top=(170, .22), curve=.25),
    'clans': dict(col=(255, 226, 170), edge=.16, bands=((-40, 12, .06), (-22, 4, .05), (30, 16, .05)), lean=.6),
    'choir': dict(col=(190, 205, 255), edge=.22, bands=((-44, 14, .05), (-24, 4, .05), (36, 10, .05)), lean=.45),
    'verdant': dict(col=(214, 180, 255), edge=.22, bands=((-44, 14, .05), (-24, 4, .05), (36, 10, .05)), lean=.45)}
HALO = {'mandate': .8, 'meridian': 0, 'clans': 1, 'choir': 1, 'verdant': 1}
# rows the words in the window start lower, clear of what hangs in it
TOP = {'mandate': 30, 'meridian': 27, 'clans': 40, 'choir': 40, 'verdant': 6}
# the small lights beside the throttle that come on with it, and the lit line up to the handle
NOTCH = {'choir': ((6, 1), 'd2182c'), 'verdant': ((3, 3), '6fe06a')}
TRACK = {'meridian': 3, 'choir': 2}
CHANT = [[(0, 0)], [(-3, 2), (2, -2)], [(-3, -2), (1, 1)], [(-4, 2), (0, -1), (4, 2)], [(-3, 0), (2, 0)], [(-4, -2), (0, 1), (4, -2)], [(-2, 2), (-2, -2), (3, 0)], [(0, -2), (0, 2)], [(-4, 0), (0, 0), (4, 0)]]

def mix(a, b, t): return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))
def rnd(v): return int(round(v))

def write(d, cx, cy, s, col):
    """A word in the game's own letters, its middle at cx, cy."""
    x = int(cx - (len(s) * 6 - 1) // 2); y = int(cy - 3)
    for ch in s:
        for r, row in enumerate(FONT[ch]):
            for i in range(5):
                if row >> (4 - i) & 1: d.point([x + i, y + r + UP], fill=col)
        x += 6

def poly(p):
    m = Image.new('L', (W * 4, H * 4)); ImageDraw.Draw(m).polygon([(x * 4, (y + UP) * 4) for x, y in p], fill=255)
    return np.array(m.resize((W, H), Image.BOX)) >= 128

def box(p):
    xs, ys = [q[0] for q in p], [q[1] for q in p]; return min(xs), min(ys), max(xs), max(ys)

class Export:
    def __init__(s, name, folder):
        s.name = name; s.src = os.path.join(folder, name); s.mark = json.load(open(s.src + '.json'))
        s.A, s.B = MAIN[name], PALE[name]; s.INK = mix((4, 5, 9), s.A, .07)
        s.art = pix.pixelize(s.src, **LOOK[name]); s.hot = pix.pixelize.hot; s.solid = np.array(s.art)[..., 3] > 127
        s.row = np.mgrid[0:H, 0:W][0] - UP; s.glass = Image.new('RGBA', (W, H)); s.out = {}

    # ---------------------------------------------------------------- the throttle handle
    def lever(s):
        """The handle cut out of a second render, with the shadow and the light it throws."""
        full = s.src + '_full'; off = 100000
        for end in ('', '_n', '_d'):
            a = np.load(s.src + end + '.npy').copy(); b = np.load(s.src + '_lever' + end + '.npy')
            if end == '': lit = np.load(s.src + '_lever_d.npy')[..., 3] > .5
            f = a.shape[0] // H; part = np.zeros(a.shape[:2], bool); part[(640 + UP) * f:, :120 * f] = True; part &= lit
            if end == '_d': b = b.copy(); b[..., 1] += off
            a[part] = b[part]; np.save(full + end + '.npy', a)
        j = json.load(open(s.src + '_lever.json')); json.dump({'lit': s.mark['lit'] + [n + off for n in j['lit']]}, open(full + '.json', 'w'))
        with_it = np.array(pix.pixelize(full, **LOOK[s.name])).astype(float) / 255; bare = np.array(s.art).astype(float) / 255
        pid = pix.load(full)[3] - off; lo, hi = j['lever']; mask = (pid > lo + .2) & (pid <= hi + .7)
        near = binary_dilation(mask, iterations=7) & ~mask & s.solid; a, b = with_it[..., :3], bare[..., :3]; up = (a - b).max(-1); down = (b - a).max(-1)
        rgba = np.zeros((H, W, 4)); rgba[mask, :3] = a[mask]; rgba[mask, 3] = 1
        dark = near & (down > .05) & (down > up); al = 1 - ((a + .02) / (b + .02)).min(-1); rgba[dark, 3] = np.clip(np.round(al[dark] * 8) / 8, 0, .75)
        glow = near & (up > .06) & (up >= down); al = np.clip(np.round(up / np.maximum(1 - b.min(-1), .05) * 8) / 8, .125, .75); k = al[..., None]
        rgba[glow, :3] = np.clip((a - b * (1 - k)) / k, 0, 1)[glow]; rgba[glow, 3] = al[glow]
        im = Image.fromarray((rgba * 255 + .5).astype('u1'), 'RGBA'); b_ = im.getbbox(); low, high = s.mark['throttle']
        at = (low[0] + (high[0] - low[0]) * .4, low[1] + (high[1] - low[1]) * .4)     # where the handle stood in its render
        s.out.update(THROTTLE_LOW=low, THROTTLE_HIGH=high, LEVER=(b_[0] - at[0], b_[1] - UP - at[1])); return im.crop(b_)

    # ---------------------------------------------------------------- what is painted into the picture
    def screen(s, name, x, y0, y1, whole=False):
        """The dark of a screen and its lines. y0 and y1 are the page's top at its left and right side."""
        d = np.array(s.art); m = poly(s.mark[name]); w, h = 92, 88; rows = np.arange(H) - UP
        for i in range(W):
            t = (i - x) / (w - 1); top = rnd(y0 + (y1 - y0) * min(max(t, 0), 1)); on = m[:, i] & (whole or 0 <= i - x < w)
            if not whole: on = on & (rows >= top) & (rows < top + h)
            line = (rows - top) % 3 == 1; d[on, i, :3] = s.INK; d[on & line, i, :3] = mix(s.INK, s.A, .075)
        s.art = Image.fromarray(d, 'RGBA'); s.out[name.upper()] = dict(x=x, w=w, h=h, left=y0 + h/2, right=y1 + h/2)

    def corners(s, name):
        """Where a page's middle line crosses the left and the right side of a slanted screen."""
        m = s.mark[name]; xs = [q[0] for q in m]; mid = (min(xs) + max(xs)) / 2
        tl, br = min(m, key=lambda q: q[0] + q[1]), max(m, key=lambda q: q[0] + q[1]); tr, bl = max(m, key=lambda q: q[0] - q[1]), min(m, key=lambda q: q[0] - q[1])
        return rnd(mid - 46), rnd((tl[1] + bl[1]) / 2 - 44), rnd((tr[1] + br[1]) / 2 - 44)

    def dial(s, cy, R, squash=1.0, sides=0, ink=True):
        """The radar's dark and its rings; what moves on it is drawn by the game."""
        if ink: a = np.array(s.art); a[poly(s.mark['radar']), :3] = s.INK; s.art = Image.fromarray(a, 'RGBA')
        d = ImageDraw.Draw(s.art); cx, y = 179.5, cy + UP - .5; dim = lambda t: mix(s.INK, s.A, t)
        for r, t in ((1.0, .7), (.67, .38), (.34, .38)):
            if sides: d.polygon([(cx + math.cos(math.pi/2 + i*math.tau/sides)*R*r, y - math.sin(math.pi/2 + i*math.tau/sides)*R*r) for i in range(sides)], outline=dim(t))
            else: d.ellipse([cx - R*r, y - R*r*squash, cx + R*r, y + R*r*squash], outline=dim(t))
        for k in (-1, 1): d.line([cx, y, cx + k*R*.45, y - R*.89*squash], fill=dim(.35))
        q = math.cos(math.pi / sides) if sides else 1.0
        d.line([cx - R*q, y, cx + R*q, y], fill=dim(.24)); d.line([cx, y - R*squash, cx, y + R*squash], fill=dim(.24))
        s.out['RADAR'] = dict(x=180 - R*q, w=2*R*q, h=2*R*q*squash, left=cy, right=cy, sides=sides)

    def bar(s, paint=True):
        x0, y0, x1, y1 = box(s.mark['bar']); r = (rnd(x0), rnd(y0), rnd(x1 - x0), max(rnd(y1 - y0), 9))
        if paint: ImageDraw.Draw(s.art).rectangle([r[0], r[1] + UP, r[0] + r[2] - 1, r[1] + r[3] - 1 + UP], fill=s.INK)
        s.out['THROTTLE_READOUT'] = r

    def caps(s):
        """The outlines of ARM and DRIFT, so that they light up in their own shape."""
        pid = np.floor(pix.load(s.src)[3] + .01)
        for name in ('arm', 'drift'):
            m = (pid == s.mark['caps'][name]).astype('u1'); c = max(cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0], key=cv2.contourArea)
            c = cv2.approxPolyDP(c, 1.1, True)[:, 0, :]; s.out[name.upper() + '_CAP'] = [(int(x) + .5, int(y) + .5 - UP) for x, y in c]
            x0, y0, x1, y1 = box(s.mark[name]); s.out[name.upper() + '_AT'] = (rnd((x0 + x1) / 2), rnd((y0 + y1) / 2))

    def sight(s):
        """How far the front window goes from the crosshair, in 60 steps clockwise from the right, so
        that marks stop at its edge. Each step is the nearest edge from the step before it to the one
        after. Things thinner than four pixels do not count."""
        far = []
        for i in range(240):
            a = math.tau * i / 240; r = last = 20; hit = 0
            while hit < 4:
                x, y = 180 + math.cos(a) * r, 330 + math.sin(a) * r
                if not (8 <= x < 352 and 30 <= y < 540): break
                if s.solid[int(y) + UP, int(x)]: hit += 1
                else: hit = 0; last = r
                r += 1
            far.append(last - 1)
        s.out['SIGHT'] = [min(far[(i * 4 + j) % 240] for j in range(-4, 5)) for i in range(60)]

    # ---------------------------------------------------------------- the glass
    def lay(s, rgb, alpha):
        g = np.zeros((H, W, 4), 'u1'); g[..., :3] = rgb; g[..., 3] = np.clip(alpha, 0, .48) * 255; s.glass.alpha_composite(Image.fromarray(g, 'RGBA'))

    def halo(s, k):
        b = (gaussian_filter(s.hot, (1.8, 1.8, 0)) * .55 + gaussian_filter(s.hot, (6, 6, 0)) * 1.1) * k; a = b.max(-1)
        s.lay(np.clip(b / np.maximum(a[..., None], 1e-5), 0, 1) * 255, np.floor(a * 24 + pix.BM * .9 + .5) / 24)

    def panes(s, col, edge, bands, lean, top=None, curve=0.0):
        win = ~s.solid & (s.row < 600); lab, n = label(win); far = distance_transform_edt(win); a = np.where(win, edge * np.exp(-(far - 1) / 1.1), 0)
        q = pix.xx + lean * s.row + curve * (s.row - 330) ** 2 / 330
        for i in range(1, n + 1):
            m = lab == i; seen = m & (s.row >= 0)
            if seen.sum() < 400: continue
            mid = np.median(q[seen]); big = seen.sum() > 30000
            for o, w, k in bands: a = np.where(m & (abs(q - mid - o * (1 if big else .5)) < w / 2), a + k, a)
        if top: a = np.where(win, a + np.clip(np.floor(np.clip(1 - s.row / top[0], 0, 1) * top[1] * 50 + pix.BM + .5) / 50, 0, 1), a)
        s.lay(col, a)

    def finish(s):
        if HALO[s.name]: s.halo(HALO[s.name])
        s.panes(**GLASS[s.name]); a, g = np.array(s.art), np.array(s.glass); a[~s.solid] = g[~s.solid]
        assert s.solid[s.row >= 600].all(), 'a hole below the windows'
        s.caps(); s.sight(); return Image.fromarray(a, 'RGBA')

# -------------------------------------------------------------------- each cockpit's own things
def mandate(e):
    e.screen('left', 18, 584, 584); e.screen('right', 250, 584, 584); e.dial(592, 44); e.bar()
    x0, y0, x1, y1 = box(e.mark['plate']); e.out['PLATE'] = (rnd((x0 + x1) / 2), rnd((y0 + y1) / 2))

def meridian(e):
    # the glass is a wedge: its pages are a little lower than the others' and keep off the outer ends
    for name, x in (('left', 20), ('right', 248)): m = e.mark[name]; e.out[name.upper()] = dict(x=x, w=92, h=86, left=rnd(m[0][1]) + (43 if x < 180 else 42), right=rnd(m[1][1]) + (42 if x < 180 else 43))
    x0, y0, x1, y1 = box(e.mark['radar']); cy = (y0 + y1) / 2; lx0, ly0, lx1, ly1 = box(e.mark['lens']); lx, ly = (lx0 + lx1) / 2, (ly0 + ly1) / 2
    # the light that carries the hologram, and the dark it floats in
    lay = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(lay); d.polygon([(x0 + 3, cy + UP), (lx - 4, ly + UP), (lx + 4, ly + UP), (x1 - 3, cy + UP)], fill=e.A + (34,)); e.art.alpha_composite(lay)
    lay = Image.new('RGBA', (W, H)); ImageDraw.Draw(lay).ellipse([x0 + 2, y0 + 1 + UP, x1 - 2, y1 - 1 + UP], fill=(4, 30, 66, 120)); e.art.alpha_composite(lay)
    e.dial(round(cy * 2) / 2, rnd(x1 - x0) / 2 - 2, (y1 - y0) / (x1 - x0), ink=False); e.bar()
    write(ImageDraw.Draw(e.art), 180, rnd((e.mark['can'][0][1] + e.mark['can'][1][1]) / 2), 'NOVA', (255, 240, 248))
    x0, y0, x1, y1 = box(e.mark['ad']); e.out['ADVERT'] = (180, rnd((y0 + y1) / 2))

def clans(e):
    for name in ('left', 'right'): e.screen(name, *e.corners(name))
    x0, y0, x1, y1 = box(e.mark['radar']); e.dial(601, 44.9, (y1 - y0) / (x1 - x0)); e.bar()
    e.lay((255, 176, 70), poly([(95, 50), (265, 50), (262, 100), (98, 100)]) * .13)

def choir(e):
    for name in ('left', 'right'): e.screen(name, *e.corners(name))
    x0, y0, x1, y1 = box(e.mark['radar']); e.dial(rnd((y0 + y1) / 2), 52, sides=6); e.bar(); d = ImageDraw.Draw(e.art)
    for tx, ty, k in e.mark['tiles']:
        if k < 0: continue
        tx, ty = rnd(tx), rnd(ty) + UP
        for ox, oy in CHANT[k % 9]: d.rectangle([tx + ox - 1, ty + oy - 1, tx + ox, ty + oy], fill=e.B if k % 3 == 0 else e.A)
        d.line([tx - 6, ty + 5, tx + 5, ty + 5], fill=mix(e.INK, e.A, .55))

def verdant(e):
    for name, x in (('left', 17), ('right', 251)): e.screen(name, x, 587, 587, whole=True)
    x0, y0, x1, y1 = box(e.mark['radar']); e.dial(rnd(y0) - 1 + 52.5, 44.9, (y1 - y0) / (x1 - x0)); e.bar(False); e.out['DOTS'] = True; d = ImageDraw.Draw(e.art)
    for x, y, q in e.mark['dew']:
        x, y = rnd(x), rnd(y) + UP; d.rectangle([x - 1, y - 1, x + (1 if q > 8 else 0), y - 1], fill=(246, 240, 255)); d.point([x - 1, y], fill=(246, 240, 255)); d.point([x + 3, y + 4], fill=(214, 224, 255))

# -------------------------------------------------------------------- the lines the game reads
def num(v): v = round(float(v), 1); return '%d' % v if v == int(v) else '%.1f' % v
def vec(p): return 'Vector2(%s, %s)' % (num(p[0]), num(p[1]))
def lines(name, out):
    def scr(d): return '{' + ', '.join('"%s": %s' % (k, num(v) if k == 'sides' else '%.1f' % v) for k, v in d.items()) + '}'
    t = ['\t"%s": {' % name]
    for k in ('LEFT', 'RADAR', 'RIGHT'): t.append('\t\t"%s": %s,' % (k, scr(out[k])))
    for k in ('ARM_CAP', 'DRIFT_CAP'): t.append('\t\t"%s": [%s],' % (k, ', '.join(vec(p) for p in out[k])))
    t.append('\t\t"ARM_AT": %s, "DRIFT_AT": %s,' % (vec(out['ARM_AT']), vec(out['DRIFT_AT'])))
    t.append('\t\t"THROTTLE_LOW": %s, "THROTTLE_HIGH": %s, "LEVER": %s,' % tuple(vec(out[k]) for k in ('THROTTLE_LOW', 'THROTTLE_HIGH', 'LEVER')))
    t.append('\t\t"THROTTLE_READOUT": Rect2(%s),' % ', '.join(num(v) for v in out['THROTTLE_READOUT']))
    if 'DOTS' in out: t.append('\t\t"DOTS": true,')
    if name.split('_')[0] in TRACK: t.append('\t\t"TRACK": %d,' % TRACK[name.split('_')[0]])
    if 'NOTCHES' in out: t.append('\t\t"NOTCH": [%s, Color("#%s")],' % (vec(out['NOTCH'][0]), out['NOTCH'][1])); t.append('\t\t"NOTCHES": [%s],' % ', '.join('[%s, %s]' % (vec(a), vec(b)) for a, b in out['NOTCHES']))
    t.append('\t\t"SIGHT": [%s],' % ', '.join(num(v) for v in out['SIGHT']))
    t.append('\t\t"TOP": %.1f,' % TOP[name.split('_')[0]])
    for k in ('PLATE', 'ADVERT'):
        if k in out: t.append('\t\t"%s": %s,' % (k, vec(out[k])))
    return '\n'.join(t + ['\t},'])

def main():
    name, folder = sys.argv[1:3]; e = Export(name, folder); lever = e.lever(); globals()[name](e)
    if name in NOTCH: e.out['NOTCH'] = NOTCH[name]; e.out['NOTCHES'] = e.mark['notches']
    art = e.finish(); full = name + '_small'; folder = REPO / 'art/cockpits'; (folder / 'levers').mkdir(parents=True, exist_ok=True)
    art.save(folder / (full + '.png'), optimize=True); lever.save(folder / 'levers' / (full + '.png'), optimize=True)
    path = REPO / 'scripts/cockpit_layouts.gd'; text = path.read_text(); new = lines(full, e.out)
    old = re.search(r'\t"%s": \{\n.*?\n\t\},' % full, text, re.S)
    path.write_text(text.replace(old.group(0), new) if old else text.replace('\n}\n', '\n%s\n}\n' % new, 1)); print(name, art.size, lever.size)

if __name__ == '__main__': main()
