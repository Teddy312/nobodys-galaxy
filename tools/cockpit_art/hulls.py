# The cockpits and bridges of the factions' ships, in the style of the one in render.py.
# Needs `pip install bpy pillow numpy` (Python 3.13); about 35 s each.
#   python hulls.py FACTION small|medium|large|bridge /tmp/r.png 2 24
#   python hulls_export.py FACTION SIZE /tmp/r.png ../../art/cockpits/FACTION_SIZE.png
#
# A "bridge" is saved as FACTION_capital.png, which Shipyard.cockpit() looks for.
import sys, math, random
FACTION, SIZE = sys.argv[1], sys.argv[2]
sys.argv = ['hulls', sys.argv[3], sys.argv[4], sys.argv[5]]
import pathlib
_src = (pathlib.Path(__file__).parent / 'render.py').read_text()
exec(_src[:_src.index("# ---------------- Jessie's sketch")])
from mathutils import Vector as V, Matrix

CY = 330.0; F = 390 / math.tan(math.radians(46))
def P(px, py, d): return V(((px - 180) * d / F, d, (CY - py) * d / F))
def S(px, d): return px * d / F
rng = random.Random(12)

# ---------------------------------------------------------------- materials per faction
def hexc(h):  # sRGB hex -> linear
    return tuple(((int(h[i:i+2], 16) / 255) ** 2.2) for i in (0, 2, 4))
def flatmat(name, col, rough=.6, met=.2, wear=.35, grime=.45, wc=(.55, .55, .55)):
    metal(name, hexc(col), rough, met, wear, wc, grime)

THEME = {
 'mandate':  dict(wall='a8a498', wall2='827d74', trim='94702e', accent='660a22', dark='221b20', deep='100d13', seat='6e1220',
                  lamp=(1, .66, .24), lamp2=(1, .1, .1), key=(1, .93, .84), fill=(.86, .86, .95), sky=(.14, .14, .18), uni='8c1426', uni2='d9a53c'),
 'meridian': dict(wall='aab6c6', wall2='7d8da4', trim='2f7fd6', accent='1b56a8', dark='24303f', deep='111a28', seat='2c6fc0',
                  lamp=(.2, .8, 1), lamp2=(1, .25, .6), key=(.82, .92, 1), fill=(.6, .8, 1), sky=(.12, .2, .32), uni='eef2f8', uni2='2f7fd6'),
 'clans':    dict(wall='8a5236', wall2='5f6a46', trim='9a9186', accent='c0821e', dark='2c2620', deep='17130f', seat='6b4428',
                  lamp=(1, .5, .1), lamp2=(.35, 1, .35), key=(1, .7, .42), fill=(.9, .8, .6), sky=(.16, .12, .08), uni='a4561f', uni2='4c5a3c'),
 'choir':    dict(wall='17131a', wall2='241a22', trim='4a3038', accent='7a0a14', dark='0c0a0e', deep='060508', seat='2a0c12',
                  lamp=(1, .03, .05), lamp2=(1, .2, .12), key=(1, .38, .36), fill=(.8, .3, .35), sky=(.10, .02, .04), uni='3a0a10', uni2='140c10'),
 'verdant':  dict(wall='2f5232', wall2='46703a', trim='7a5a86', accent='8a4fc0', dark='20301f', deep='101a12', seat='4a2a66',
                  lamp=(.68, .25, 1), lamp2=(.2, 1, .5), key=(.82, .95, .75), fill=(.6, .5, 1), sky=(.09, .13, .16), uni='3f7a44', uni2='8a4fc0'),
}
T = THEME[FACTION]
bare = FACTION in ('meridian',)
flatmat('wall', T['wall'], .42 if bare else .62, .15, .25 if bare else .55, .22 if bare else .5)
flatmat('wall2', T['wall2'], .5, .2, .3, .35)
flatmat('trim', T['trim'], .32, .85, .6, .35, (.9, .8, .6))
flatmat('accent', T['accent'], .45, .2, .35, .35)
flatmat('dk', T['dark'], .55, .5, .3, .5)
flatmat('deep', T['deep'], .7, .3, .15, .4)
flatmat('seat', T['seat'], .75, 0, .2, .4)
flatmat('uni', T['uni'], .7, 0, .1, .3); flatmat('uni2', T['uni2'], .6, .2, .1, .3)
flatmat('skin', 'b98a6a', .7, 0, .0, .2)
glow('lamp', T['lamp'], 9, 1.2); glow('lamp2', T['lamp2'], 9, 1.2); glow('warm', (1, .75, .4), 7, 1.1)
glow('scr1', T['lamp'], 3, .10); glow('scr2', T['lamp2'], 3, .08)
if FACTION == 'clans':
    for n, c in (('p_rust', '8d4a2a'), ('p_olive', '5d6842'), ('p_blue', '4d6674'), ('p_ochre', 'a07a2c'), ('p_bare', '77736b'), ('p_red', '7c2f25')):
        flatmat(n, c, .65, .35, .8, .6)
    flatmat('cable', '1a1714', .8, 0, 0, .1); flatmat('tape', '9b9486', .85, 0, .1, .4)
if FACTION == 'verdant':
    flatmat('vine', '3d6b34', .75, 0, .2, .5); flatmat('vine2', '51834a', .7, 0, .2, .5); flatmat('bark', '4a3650', .8, 0, .3, .6); flatmat('leaf', '6da244', .6, 0, .1, .4)
    glow('pod', (.6, .2, 1), 5, .9); glow('pod2', (.25, 1, .55), 4, .8)

# ---------------------------------------------------------------- 2D shape helpers (picture pixels)
def poly(pts, d, thick, mat):
    n = len(pts); vs = [P(x, y, d) for x, y in pts] + [P(x, y, d + thick) for x, y in pts]
    add(mat, vs, [tuple(range(n)), tuple(range(2*n-1, n-1, -1))] + [(i, (i+1) % n, (i+1) % n + n, i + n) for i in range(n)])
def inside(p, pts):
    x, y = p; c = False
    for i in range(len(pts)):
        (ax, ay), (bx, by) = pts[i], pts[(i+1) % len(pts)]
        if (ay > y) != (by > y) and x < ax + (y - ay) * (bx - ax) / (by - ay): c = not c
    return c
def panel(px, py, w, h, d): return frame(P(px, py+h, d), (1, 0, 0), (0, 0, 1)), S(w, d), S(h, d)
def mir(x): return 360 - x
def both(fn):
    fn(lambda x: x); fn(mir)

def hatch(px, py, w, h, d, r):
    """One faction-styled piece of wall in this rectangle."""
    if FACTION == 'mandate':
        M, ww, hh = panel(px+1, py+1, w-2, h-2, d)
        top = .006 + r.choice([0, .004, .008]); m = r.choice(['wall', 'wall', 'wall', 'wall2'])
        block(M, 0, 0, ww, hh, -.02, top, m, .007); bolts(M, 0, 0, ww, hh, top, .0042, .009, 'trim')
        q = r.random()
        if q < .12 and min(w, h) > 24: block(M, ww*.2, hh*.25, ww*.6, hh*.5, top, top+.006, 'accent', .004); block(M, ww*.28, hh*.45, ww*.44, hh*.1, top+.006, top+.009, 'trim', .002)
        elif q < .2 and min(w, h) > 24: vent(M, ww*.16, hh*.16, ww*.68, hh*.68, top, w < h)
        elif q < .28 and min(w, h) > 20:
            cyl(M, ww/2, hh/2, min(ww, hh)*.3, top, top+.012, 'trim', 16); cyl(M, ww/2, hh/2, min(ww, hh)*.2, top+.012, top+.014, 'deep', 16)
        elif q < .34: block(M, ww*.25, hh*.42, ww*.5, hh*.16, top, top+.004, 'warm', .001)
    elif FACTION == 'meridian':
        M, ww, hh = panel(px+.6, py+.6, w-1.2, h-1.2, d)
        block(M, 0, 0, ww, hh, -.02, .010, r.choice(['wall', 'wall', 'wall', 'wall2']), min(ww, hh)*.18)
        q = r.random()
        if q < .10 and w > 26: block(M, ww*.14, hh*.44, ww*.72, max(hh*.08, .004), .010, .013, 'lamp', .001)
        elif q < .16 and min(w, h) > 24: block(M, ww*.18, hh*.2, ww*.64, hh*.6, .010, .012, 'deep', .006); block(M, ww*.26, hh*.3, ww*.3, hh*.1, .012, .013, 'scr1', .001)
        elif q < .22 and min(w, h) > 20: cyl(M, ww/2, hh/2, min(ww, hh)*.18, .010, .016, 'accent', 16)
    elif FACTION == 'clans':
        M, ww, hh = panel(px+r.uniform(0, 3), py+r.uniform(0, 3), w-r.uniform(1, 4), h-r.uniform(1, 4), d)
        top = r.choice([.004, .010, .016]); m = r.choice(['p_rust', 'p_rust', 'p_olive', 'p_olive', 'p_blue', 'p_ochre', 'p_bare', 'dk'])
        block(M, 0, 0, ww, hh, -.02, top, m, .004); bolts(M, 0, 0, ww, hh, top, .005, .008, 'trim', 3 if ww > .08 else 2, 2)
        q = r.random()
        if q < .14 and min(w, h) > 22: vent(M, ww*.14, hh*.14, ww*.72, hh*.72, top, w < h)
        elif q < .22 and min(w, h) > 22: buttons(M, ww*.15, hh*.2, ww*.7, hh*.55, top, r)
        elif q < .29: block(M, ww*.08, hh*.3, ww*.84, hh*.4, top, top+.003, 'hazard', .001)
        elif q < .36: block(M, ww*.1, hh*.42, ww*.8, hh*.14, top, top+.002, 'tape', .0005)
        elif q < .42 and min(w, h) > 18: cyl(M, ww/2, hh/2, min(ww, hh)*.28, top, top+.016, 'trim', 10); cyl(M, ww/2, hh/2, min(ww, hh)*.16, top+.016, top+.02, r.choice(['lamp', 'lamp2', 'deep']), 10)
    elif FACTION == 'choir':
        # a faceted shard: a pyramid leaning towards the window
        pts = [(px, py), (px+w, py), (px+w, py+h), (px, py+h)]
        ax = px + w/2 + (180 - (px+w/2)) * .06 + r.uniform(-w, w)*.18; ay = py + h/2 + r.uniform(-h, h)*.2
        vs = [P(x, y, d + .012) for x, y in pts] + [P(ax, ay, d - r.uniform(.02, .06))]
        add(r.choice(['wall', 'wall', 'wall2', 'dk']), vs, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)])
        if r.random() < .09: tube([vs[r.randrange(4)].lerp(vs[4], .02), vs[4] + V((0, -.002, 0))], .0022, 'lamp', 5)
    else:  # verdant: bulbs of bark and growth
        M, ww, hh = panel(px, py, w, h, d + .02)
        sc_ = min(ww, hh)
        cyl(M, ww/2, hh/2, max(ww, hh)*.58, -.02, .012 + r.random()*.016, r.choice(['bark', 'wall', 'wall', 'wall2', 'dk']), 9, .7)
        q = r.random()
        if q < .10: cyl(M, ww/2, hh/2, sc_*.18, .02, .04, r.choice(['pod', 'pod', 'pod2']), 8, .9)
        elif q < .34:
            leaf(px + w/2, py + h/2, max(w, h)*.6, r.uniform(0, 6.28), d - .025)

def leaf(px, py, size, ang, d, mat='leaf'):
    ca, sa = math.cos(ang), math.sin(ang)
    shape = [(0, 0), (.25, .2), (.6, .22), (1, 0), (.6, -.22), (.25, -.2)]
    vs = [P(px + (x*ca - y*sa)*size, py + (x*sa + y*ca)*size, d) for x, y in shape] + [P(px + .5*ca*size, py + .5*sa*size, d - .012)]
    add(mat, vs, [(i, (i+1) % 6, 6) for i in range(6)])

def fill(pts, d, cell=38, seed=1, mat='dk'):
    """Back an area with plate and crowd it with the faction's pieces."""
    poly(pts, d + .02, .03, mat); r = random.Random(seed)
    def cut(x, y, w, h):
        cs = [(x+.5, y+.5), (x+w-.5, y+.5), (x+w-.5, y+h-.5), (x+.5, y+h-.5), (x+w/2, y+h/2)]
        ins = sum(inside(c, pts) for c in cs)
        if ins >= (5 if w > 14 or h > 14 else 3) and max(w, h) <= cell * (1 + r.random()*.6):
            hatch(x, y, w, h, d, r); return
        if max(w, h) < 11 or (ins == 0 and max(w, h) < cell): return
        if w > h: k = w*r.uniform(.4, .6); cut(x, y, k, h); cut(x+k, y, w-k, h)
        else: k = h*r.uniform(.4, .6); cut(x, y, w, k); cut(x, y+k, w, h-k)
    xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
    cut(min(xs), min(ys), max(xs)-min(xs), max(ys)-min(ys))

def beam(a, b, w, thick=.05, mat=None, lamps=None, face=None):
    """A frame member from a to b, each (px,py,depth), w pixels wide, in the faction's way."""
    A = P(*a); B = P(*b); along = B-A; L = along.length
    if L < 1e-5: return
    W_ = S(w, (a[2]+b[2])/2)
    if FACTION == 'verdant' and mat is None:
        r = random.Random(int(a[0]*7 + a[1]*13 + b[0]*3 + b[1]))
        mx, my = (a[0]+b[0])/2, (a[1]+b[1])/2
        n = V((-(b[1]-a[1]), b[0]-a[0], 0)).normalized()
        for k, (m, rad, off) in enumerate((('bark', .42, 0), ('vine', .24, .55), ('vine2', .16, -.6))):
            j = r.uniform(3, 9) * (1 if k % 2 else -1)
            tube([P(a[0]+n.x*off*w, a[1]+n.y*off*w, a[2]-.02*k),
                  P(mx+n.x*(j+off*w*.2), my+n.y*(j+off*w*.2), (a[2]+b[2])/2-.02*k),
                  P(b[0]+n.x*off*w, b[1]+n.y*off*w, b[2]-.02*k)], W_*rad, m, 9)
        if w >= 9:
            for i in range(int(L/.07)):
                t = (i + .5) / max(int(L/.07), 1)
                x, y, d = a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t, a[2]+(b[2]-a[2])*t
                if i % 2 == 0: leaf(x, y, w*1.5, math.atan2(n.y, n.x) * (1) + r.uniform(-.8, .8) + (math.pi if i % 4 else 0), d-.06)
                else: cyl(raw(P(x, y, d-.05), (1, 0, 0), (0, 0, 1)), 0, 0, W_*.16, -.01, .012, 'pod' if i % 4 == 1 else 'pod2', 8, .9)
        return
    across = along.cross((A+B)/2).normalized()
    M = frame(A-across*(W_/2), along, across)
    if M.col[1].to_3d().dot(across) < 0: M = frame(A+across*(W_/2), along, -across)
    body = mat or {'mandate': 'trim', 'meridian': 'wall', 'clans': 'p_bare', 'choir': 'dk'}.get(FACTION, 'dk')
    fc = face or {'mandate': 'wall', 'meridian': 'wall2', 'clans': 'p_rust', 'choir': 'wall2'}.get(FACTION, 'wall')
    block(M, -W_*.2, 0, L+W_*.4, W_, -thick, .0, body, W_*.22)
    if FACTION == 'choir':
        block(M, 0, W_*.2, L, W_*.6, 0, .018, fc, W_*.29)
        block(M, 0, W_*.02, L, max(W_*.09, .003), 0, .006, 'lamp', .001)
    elif FACTION == 'meridian':
        block(M, -W_*.1, W_*.12, L+W_*.2, W_*.76, 0, .014, fc, W_*.3)
        if lamps: block(M, 0, W_*.42, L, W_*.16, .014, .018, 'lamp', .002)
    elif FACTION == 'clans':
        r = random.Random(int(L*997)); x = 0
        while x < L - .01:
            l = min(L-x, r.uniform(.08, .2)); m = r.choice(['p_rust', 'p_olive', 'p_blue', 'p_ochre', 'p_bare'])
            block(M, x+.004, W_*r.uniform(.05, .2), l-.008, W_*.7, 0, .008 + r.random()*.008, m, .004)
            bolts(M, x+.004, W_*.2, l-.008, W_*.6, .016, .0046, .008, 'trim')
            x += l
        if lamps:
            for i in range(int(L/.11)): cyl(M, .06+i*.11, W_*.5, min(W_*.16, .009), .012, .024, 'lamp', 8)
    else:  # mandate
        block(M, -W_*.1, W_*.18, L+W_*.2, W_*.64, 0, .012, fc, .008)
        for i in range(int(L/.06)): cyl(M, .03+i*.06, W_*.09, .0042, 0, .007, 'trim', 6); cyl(M, .03+i*.06, W_*.91, .0042, 0, .007, 'trim', 6)
        if lamps:
            for i in range(int(L/.10)): block(M, .04+i*.10, W_*.38, .03, W_*.24, .012, .019, 'warm', .002)

def pipe(pts, r, mat, ribs=None): tube([P(*p) for p in pts], S(r, pts[0][2]), mat, 10, ribs)
def cable(a, b, sag, r=2.0, mat='cable', d=.95):
    pipe([(a[0], a[1], d), ((a[0]+b[0])/2, (a[1]+b[1])/2 + sag, d-.02), (b[0], b[1], d)], r, mat)

def emblem(px, py, r, d):
    M = raw(P(px, py, d), (1, 0, 0), (0, 0, 1)); R = S(r, d)
    if M.col[2].y > 0: M = M @ Matrix.Scale(-1, 4, V((0, 0, 1)))
    if FACTION == 'mandate':
        for i in range(12):
            a = i*math.tau/12; tube([M @ V((math.cos(a)*R*.7, math.sin(a)*R*.7, .012)), M @ V((math.cos(a)*R*1.45, math.sin(a)*R*1.45, .012))], R*.09, 'trim', 5)
        cyl(M, 0, 0, R, -.02, .012, 'accent', 24); cyl(M, 0, 0, R*.68, .012, .022, 'trim', 24); cyl(M, 0, 0, R*.3, .022, .032, 'warm', 16)
    elif FACTION == 'meridian':
        cyl(M, 0, 0, R, -.02, .012, 'accent', 32); cyl(M, 0, 0, R*.7, .012, .018, 'lamp', 32); cyl(M, 0, 0, R*.48, .018, .024, 'wall', 32)
    elif FACTION == 'clans':
        cyl(M, 0, 0, R, -.02, .016, 'p_ochre', 9); cyl(M, 0, 0, R*.5, .016, .022, 'p_red', 4)
    elif FACTION == 'choir':
        cyl(M, 0, 0, R, -.02, .016, 'dk', 4); cyl(M, 0, 0, R*.45, .016, .03, 'lamp', 4)
    else:
        for i in range(7): leaf(px, py, r*1.8, i*math.tau/7, d-.01)
        cyl(M, 0, 0, R*.55, .01, .045, 'pod', 12, .9)

# ---------------------------------------------------------------- windows, per faction and size
# (half width, top, bottom) of the front window for each size
BOX = {'small': (150, 74, 498), 'medium': (172, 112, 476), 'large': (190, 178, 448), 'bridge': (182, 96, 430)}
# left half outlines from the top centre to the bottom centre, x as a share of the half width, y as a share of the height
SHAPE = {
 'mandate':  {'small':  [(0, 0), (.34, .03), (.66, .13), (.86, .29), (.92, .45), (.80, 1), (0, 1)],
              'medium': [(0, 0), (.28, .03), (.58, .10), (.84, .24), (.95, .40), (.95, .86), (.80, 1), (0, 1)],
              'large':  [(0, 0), (.30, .04), (.62, .13), (.90, .28), (1.0, .44), (1.0, .88), (.90, 1), (0, 1)],
              'bridge': [(0, 0), (.20, .025), (.42, .09), (.60, .20), (.90, .26), (.96, .36), (.96, 1), (0, 1)]},
 'meridian': {'small':  [(0, 0), (.30, .015), (.56, .07), (.77, .17), (.90, .32), (.95, .52), (.88, .76), (.72, .94), (.56, 1), (0, 1)],
              'medium': [(0, 0), (.45, .02), (.74, .09), (.91, .22), (.99, .45), (.97, .78), (.86, .95), (.70, 1), (0, 1)],
              'large':  [(0, 0), (.55, .03), (.82, .12), (.97, .28), (1.02, .55), (.97, .86), (.84, 1), (0, 1)],
              'bridge': [(0, 0), (.50, .03), (.78, .10), (.95, .22), (1.0, .42), (1.0, .90), (.90, 1), (0, 1)]},
 'clans':    {'small':  [(0, .02), (.62, 0), (.74, .12), (.93, .20), (.80, .74), (.66, 1), (0, 1)],
              'medium': [(0, .03), (.40, .03), (.46, 0), (.84, .05), (.96, .20), (.92, .82), (.76, 1), (0, 1)],
              'large':  [(0, .08), (.36, .08), (.46, 0), (.88, .02), (1.0, .18), (1.0, .84), (.86, 1), (0, 1)],
              'bridge': [(0, .05), (.26, .05), (.34, 0), (.72, .02), (.95, .14), (.95, .92), (.82, 1), (0, 1)]},
 'choir':    {'small':  [(0, 0), (.42, .12), (.93, .30), (.82, .66), (.42, .90), (.20, 1), (0, 1)],
              'medium': [(0, 0), (.30, .10), (.66, .10), (.98, .36), (.90, .72), (.62, 1), (0, 1)],
              'large':  [(0, .10), (.30, .0), (.56, .14), (.84, .06), (1.02, .45), (.88, .86), (.70, 1), (0, 1)],
              'bridge': [(0, 0), (.14, .14), (.46, .04), (.62, .22), (.98, .30), (.94, .90), (.74, 1), (0, 1)]},
 'verdant':  {'small':  [(0, .03), (.30, 0), (.66, .09), (.80, .24), (.94, .40), (.84, .60), (.92, .76), (.70, .97), (0, 1)],
              'medium': [(0, .04), (.34, 0), (.60, .08), (.86, .09), (.98, .32), (.88, .55), (.98, .80), (.76, 1), (0, 1)],
              'large':  [(0, .06), (.28, 0), (.52, .10), (.80, .03), (1.0, .28), (.92, .55), (1.02, .82), (.82, 1), (0, 1)],
              'bridge': [(0, .05), (.20, 0), (.40, .09), (.66, .03), (.94, .20), (.86, .52), (.98, .78), (.84, 1), (0, 1)]},
}
hw, top, bot = BOX[SIZE]
L = [(180 - u*hw, top + v*(bot-top)) for u, v in SHAPE[FACTION][SIZE]]
SILL = bot

# ---------------------------------------------------------------- the hull around the window
# side ports on the smaller ships, cut in from the picture's edge
notch = {'small': (356, 56, 520), 'medium': (330, 150, 440)}.get(SIZE)
edge = []
if notch and hw < 165:
    y0 = 236 if SIZE == 'small' else 250
    edge = [(-20, notch[2]-70), (22, notch[2]-106), (22, y0+34), (-20, y0)]
left = [(-20, -20), (180, -20)] + L + [(180, SILL+14), (-20, SILL+14)] + edge
cell = {'small': 34, 'medium': 34, 'large': 28, 'bridge': 24}[SIZE]
if FACTION == 'meridian': cell *= 1.7
if FACTION == 'mandate': cell *= 1.2
if FACTION == 'verdant': cell *= .8
fill(left, 1.10, cell, 3)
fill([(360-x, y) for x, y in left], 1.10, cell, 3 if FACTION != 'clans' else 8)

# frame round the window
fw = {'small': 17, 'medium': 15, 'large': 13, 'bridge': 11}[SIZE]
for side in (lambda x: x, mir):
    for (ax, ay), (bx, by) in zip(L, L[1:]):
        beam((side(ax), ay, 1.02), (side(bx), by, 1.02), fw, .06, lamps=True)
    if FACTION == 'mandate':
        for (ax, ay), (bx, by) in zip(L[:-2], L[1:-1]):
            cx = lambda x: 180 + (x-180)*1.09
            beam((side(cx(ax)), ay-15, 1.04), (side(cx(bx)), by-15, 1.04), 7, .02, mat='accent', face='accent')
for side in (lambda x: x, mir):
    for a, b in zip(edge[::-1], edge[::-1][1:]):
        beam((side(a[0]), a[1], 1.03), (side(b[0]), b[1], 1.03), 9, .04, lamps=False)
# knuckles at the corners
for x, y in L[1:-1]:
    for side in (lambda v: v, mir):
        M = raw(P(side(x), y, .985), (1, 0, 0), (0, 0, 1))
        if M.col[2].y > 0: M = M @ Matrix.Scale(-1, 4, V((0, 0, 1)))
        r = S(fw*.55, .985)
        if FACTION == 'mandate': cyl(M, 0, 0, r, -.02, .014, 'trim', 12); cyl(M, 0, 0, r*.45, .014, .022, 'dk', 8)
        elif FACTION == 'meridian': cyl(M, 0, 0, r*.62, -.02, .012, 'wall', 16); cyl(M, 0, 0, r*.24, .012, .016, 'lamp', 10)
        elif FACTION == 'clans': block(M, -r, -r*.8, 2*r, 1.6*r, -.02, .024, 'p_ochre', .006); bolts(M, -r, -r*.8, 2*r, 1.6*r, .024, .005, .007, 'trim')
        elif FACTION == 'choir': cyl(M, 0, 0, r*.9, -.02, .03, 'dk', 4); cyl(M, 0, 0, r*.3, .03, .04, 'lamp', 4)
        else: cyl(M, 0, 0, r*.8, -.02, .02, 'bark', 9, .7); cyl(M, 0, 0, r*.36, .02, .044, 'pod', 9, .9)

# mullions across the glass: thinner on the bigger ships, where they make panes
H_ = SILL - top
def y_(v): return top + v*H_
def mull(a, b, w=7, d=1.05):
    for side in (lambda v: v, mir):
        beam((side(a[0]), a[1], d), (side(b[0]), b[1], d), w, .025, lamps=False)
def top_at(u):
    """The window's top edge, at this share of the half width."""
    for (u0, v0), (u1, v1) in zip(SHAPE[FACTION][SIZE], SHAPE[FACTION][SIZE][1:]):
        if u1 > u0 and u0 <= u <= u1: return y_(v0 + (v1-v0)*(u-u0)/(u1-u0))
    return y_(0)
def xu(u): return 180 - u*hw
if SIZE == 'small':
    if FACTION == 'mandate': mull((180, y_(0)), (180, y_(.22)), 8); mull((xu(.60), top_at(.60)), (180, y_(.22)), 6)
    elif FACTION == 'clans': mull((xu(.52), top_at(.52)), (xu(.44), SILL), 9); mull((xu(.88), y_(.22)), (xu(.50), y_(.12)), 5)
    elif FACTION == 'choir': mull((xu(.93), y_(.30)), (xu(.42), y_(.90)), 5)
    elif FACTION == 'verdant': mull((xu(.82), y_(.24)), (xu(.55), y_(.34)), 7); mull((xu(.86), y_(.64)), (xu(.60), y_(.72)), 6)
elif SIZE == 'medium':
    mull((xu(.46), top_at(.46)), (xu(.42), SILL), 9 if FACTION != 'meridian' else 6)
    if FACTION in ('mandate', 'clans'): mull((xu(.45), y_(.22)), (180, y_(.22)), 6)
    if FACTION == 'choir': mull((xu(.44), y_(.45)), (xu(.95), y_(.36)), 5)
elif SIZE == 'large':
    for u in (.30, .66): mull((xu(u), top_at(u)), (xu(u*.94), SILL), 7 if FACTION != 'meridian' else 4)
    if FACTION in ('mandate', 'clans'): mull((xu(.99), y_(.34)), (180, y_(.34)), 4, 1.06)
else:  # bridge: tall panes
    for u in (.36, .70): mull((xu(u), top_at(u)), (xu(u), SILL), 6 if FACTION != 'meridian' else 4)
    mull((xu(.97), y_(.62)), (180, y_(.62)), 4, 1.06)

# ---------------------------------------------------------------- overhead
if top >= 100:
    w = {'medium': 150, 'large': 236, 'bridge': 170}[SIZE]; h = top - (46 if SIZE == 'large' else 34); y0 = 12
    M, ww, hh = panel(180-w/2, y0, w, h, 1.01)
    block(M, -.012, -.012, ww+.024, hh+.024, -.06, 0, 'dk', .016)
    if FACTION == 'meridian':      # an advertising board
        block(M, .006, .006, ww-.012, hh-.012, 0, .006, 'deep', .004)
        for a in ((0, 0, ww, .006), (0, hh-.006, ww, .006)): block(M, *a, 0, .012, 'lamp2', .002)
    else:
        n = {'medium': 3, 'large': 5, 'bridge': 3}[SIZE]; r = random.Random(9)
        for i in range(n):
            x = 180 - w/2 + 6 + i*(w-12)/n
            hatch_w = (w-12)/n - 4
            m, a, b = panel(x, y0+6, hatch_w, h-12, .995)
            block(m, 0, 0, a, b, -.02, 0, 'wall2' if FACTION != 'clans' else 'p_olive', .006)
            if i % 2 == 0: block(m, .008, b*.22, a-.016, b*.56, 0, .006, 'deep', .003); [block(m, .016, b*(.3+.14*k), (a-.032)*r.uniform(.3, 1), b*.06, .006, .008, 'scr1' if k < 2 else 'scr2', .001) for k in range(3)]
            else: buttons(m, .01, b*.2, a-.02, b*.6, 0, r, .018)
if SIZE in ('large', 'bridge'):
    emblem(180, top - 22 if SIZE == 'large' else top - 24, 13, .98)
elif SIZE == 'small':
    emblem(180, top - 40, 12, .99)
else:
    emblem(180, top - 14, 9, .97)

# ---------------------------------------------------------------- faction touches on the walls
for s, X in ((1, lambda x: x), (-1, mir)):
    if FACTION == 'mandate':
        pipe([(X(100), 40, 1.0), (X(48), 92, .97), (X(8), 170, .96), (X(-14), 230, .95)], 4.0, 'trim', 4)
        if SIZE in ('large', 'bridge'):     # banners
            x = X(14)
            poly([(x-13, 40), (x+13, 40), (x+13, 148), (x, 134), (x-13, 148)], .93, .02, 'accent')
            beam((x-17, 40, .92), (x+17, 40, .92), 6, .01, mat='trim', face='trim'); emblem(x, 84, 7, .915)
    elif FACTION == 'meridian':
        pipe([(X(92), 30, 1.0), (X(40), 80, .97), (X(2), 160, .96), (X(-14), 230, .95)], 3.0, 'accent')
    elif FACTION == 'clans':
        cable((X(30), -10), (X(150), 20), 46, 2.4); cable((X(-10), 90), (X(70), 30), 40, 3.0, 'p_red' if s > 0 else 'cable'); cable((X(-12), 200), (X(10), 420), 26, 3.2)
        cable((X(60), -12), (X(-12), 150), 30, 1.6, 'p_ochre')
    elif FACTION == 'choir':
        r = random.Random(4)
        for i in range(5):
            y = 40 + i*(SILL-80)/5
            vs = [P(X(-24), y-22, .98), P(X(-24), y+26, .98), P(X(16 + r.uniform(0, 14)), y+44, .93), P(X(2), y+4, .9)]
            add('wall2', vs, [(0, 1, 3), (1, 2, 3), (2, 0, 3)]); tube([vs[0].lerp(vs[3], .1), vs[2]], .003, 'lamp', 5)
    else:
        r = random.Random(7)
        for k, m in enumerate(('vine', 'bark', 'vine2')):
            pipe([(X(150-40*k), -16, .97), (X(70-14*k), 50+24*k, .95), (X(20+8*k), 170+30*k, .96), (X(34-18*k), 320+20*k, .99), (X(-6), 470+20*k, .97)], 5.5-k*1.3, m)
        for i in range(14):
            y = r.uniform(30, 460); x = r.uniform(0, 34)
            if not inside((X(x+14), y), [(180, -20)] + L + [(360-a, b) for a, b in L[::-1]]): leaf(X(x), y, r.uniform(14, 26), r.uniform(0, 6.28), .9)

# ---------------------------------------------------------------- below the window: deck, crew, dashboard
def seat_and_crew(px, py, k, d, station=True):
    """A crew member from behind at their station; k scales them."""
    M, w, h = panel(px-22*k, py-30*k, 44*k, 16*k, d+.05)
    if station:
        block(M, -.006, -.006, w+.012, h+.012, -.03, 0, 'trim' if FACTION == 'mandate' else 'dk', .008)
        block(M, .004, .004, w-.008, h-.008, 0, .004, 'scr1', .002)
        for i in range(4): block(M, .012, .008+i*h*.2, (w-.024)*(.4+.15*((i*3+int(px)) % 4)), h*.07, .004, .006, 'lamp' if i < 3 else 'lamp2', .001)
    def at(x, y, dd): M = raw(P(px+x*k, py+y*k, dd), (1, 0, 0), (0, 0, 1)); return M if M.col[2].y < 0 else M @ Matrix.Scale(-1, 4, V((0, 0, 1)))
    u = S(k, d)
    block(at(0, 0, d), -14*u, -15*u, 28*u, 17*u, -.01, .02, 'uni', 8*u)          # shoulders
    block(at(0, 0, d), -12*u, -2*u, 24*u, 3*u, .02, .024, 'uni2', u)
    if FACTION == 'choir':
        cyl(at(0, -20, d), 0, 0, 7*u, -.01, .05, 'uni', 10, .9); cyl(at(0, -27, d), 0, 0, 3*u, -.01, .03, 'uni', 4, .9)
    else:
        hm = {'mandate': 'skin', 'meridian': 'skin', 'clans': 'skin', 'verdant': 'skin'}[FACTION]
        block(at(0, -18, d), -2.5*u, -u, 5*u, 5*u, -.01, .03, 'skin', u); cyl(at(0, -23, d), 0, 0, 6*u, -.01, .045, hm, 14, .8)
        if FACTION == 'mandate': cyl(at(0, -26, d), 0, 0, 5.6*u, .02, .056, 'accent', 14, .8); block(at(0, -24, d), -6.4*u, -u, 12.8*u, 2*u, .056, .06, 'trim', u)
        if FACTION == 'meridian': cyl(at(0, -26, d), 0, 0, 5.4*u, .02, .055, 'uni', 14, .8)
        if FACTION == 'clans': block(at(0, -23, d), -6*u, -u, 12*u, 6*u, .045, .05, 'p_red', 2*u)
        if FACTION == 'verdant': leaf(px+2*k, py-26*k, 9*k, -1.2, d-.06)
    block(at(0, 0, d-.05), -10*u, -12*u, 20*u, 24*u, -.01, .014, 'seat', 6*u)    # seat back
    block(at(0, 0, d-.05), -6*u, 4*u, 12*u, 2*u, .014, .018, 'lamp', u)

# the deck between sill and dashboard
def deckplate(px, py, w, h, d, r):
    M, ww, hh = panel(px+1, py+1, w-2, h-2, d); top = r.choice([0, .006, .012])
    block(M, 0, 0, ww, hh, -.02, top, r.choice(['deep', 'dk', 'dk']), .006)
    q = r.random()
    if q < .14 and min(w, h) > 16: vent(M, ww*.15, hh*.2, ww*.7, hh*.6, top)
    elif q < .22: block(M, ww*.3, hh*.45, ww*.4, max(hh*.08, .003), top, top+.003, r.choice(['lamp', 'lamp2']), .001)
_hatch = hatch; hatch = deckplate
fill([(-20, SILL+8), (380, SILL+8), (380, 800), (-20, 800)], 1.36, 30, 17, 'deep')
hatch = _hatch
beam((-20, SILL+6, 1.08), (380, SILL+6, 1.08), 12, .05, lamps=True)

if SIZE == 'small':
    # canopy rails running from the sill out of the picture, close on both sides
    both(lambda X: beam((X(L[-2][0]), SILL, 1.3), (X(-22), 596, 1.0), 13, .06, lamps=True))
elif SIZE == 'medium':
    both(lambda X: beam((X(L[-2][0]), SILL, 1.3), (X(40), 568, 1.0), 10, .05, lamps=True))
    both(lambda X: seat_and_crew(X(30), 556, 1.35, .99))
elif SIZE == 'large':
    # a crew deck under the glass: four stations facing out
    both(lambda X: seat_and_crew(X(34), 506, 1.0, 1.2))
    both(lambda X: seat_and_crew(X(108), 494, .9, 1.24))
    both(lambda X: seat_and_crew(X(22), 562, 1.3, 1.0))
    seat_and_crew(180, 512, 1.05, 1.15)
    beam((-20, 532, 1.07), (130, 516, 1.07), 6, .03, lamps=True); beam((380, 532, 1.07), (230, 516, 1.07), 6, .03, lamps=True)
else:
    # the capital bridge: three tiers of stations stepping up towards you, a holo table in the pit
    for y, k, d, xs in ((462, .62, 1.30, (38, 82, 126)), (500, .80, 1.20, (26, 84)), (552, 1.1, 1.0, (20, 92))):
        for x in xs: both(lambda X: seat_and_crew(X(x), y, k, d))
        both(lambda X: beam((X(-20), y+8, d-.04), (X(x+30), y+2, d-.04), 5, .02, lamps=True))
    M = raw(P(180, 500, 1.12), (1, 0, 0), (0, .85, .5))
    if M.col[2].z < 0: M = M @ Matrix.Scale(-1, 4, V((0, 0, 1)))
    cyl(M, 0, 0, S(48, 1.12), -.04, 0, 'dk', 28); cyl(M, 0, 0, S(40, 1.12), 0, .004, 'scr1', 28)
    for rad in (44, 26):
        tube([M @ V((math.cos(a*math.tau/28)*S(rad, 1.12), math.sin(a*math.tau/28)*S(rad, 1.12), .012)) for a in range(30)], S(1.3, 1.12), 'lamp', 6)
    for i, (x, y) in enumerate(((0, 0), (-18, 8), (21, -5), (9, 17), (-12, -15))):
        cyl(M, S(x, 1.12), S(y, 1.12), S(3, 1.12), .004, .03 + .012*(i % 3), 'lamp2' if i % 2 else 'lamp', 4, .9)

# dashboard: a curved hood and the face below it
hood = {'small': (590, 519), 'medium': (598, 540), 'large': (600, 556), 'bridge': (604, 558)}[SIZE]
e, m_ = hood
ARC = [(-14, e), (22, e-24), (70, m_+19), (124, m_+4), (180, m_-1), (236, m_+4), (290, m_+19), (338, e-24), (374, e)]
if SIZE == 'bridge':   # the captain's console: you sit above the pit, behind a rail
    ARC = [(-14, 604), (60, 590), (112, 560), (180, 556), (248, 560), (300, 590), (374, 604)]
if FACTION == 'choir':
    ARC = [(-14, e+4), (64, m_+30), (128, m_-6), (180, m_+6), (232, m_-6), (296, m_+30), (374, e+4)]
poly(ARC + [(374, 800), (-14, 800)], 1.06, .1, 'deep')
for (ax, ay), (bx, by) in zip(ARC, ARC[1:]):
    beam((ax, ay, 1.02), (bx, by, 1.02), 12, .07, lamps=False)
    if FACTION != 'verdant': beam((ax, ay+10, 1.01), (bx, by+10, 1.01), 2.4, .02, mat='lamp', face='lamp')
face = [(-20, e-2)] + [(x, y+14) for x, y in ARC[1:-1]] + [(380, e-2), (380, 800), (-20, 800)]
fill(face, 1.03, {'meridian': 56, 'mandate': 36, 'verdant': 26}.get(FACTION, 30), 23, 'dk')

# annunciators over the radar
M, w, h = panel(136, 552, 88, 12, .975); block(M, -.008, -.006, w+.016, h+.012, -.04, 0, 'dk', .006)
for i in range(8): block(M, .004+i*w/8, .005, w/8-.007, h-.01, 0, .007, ['lamp', 'lamp2', 'deep', 'warm', 'deep', 'lamp', 'lamp2', 'deep'][i], .002)

# the instruments, in the places the game already puts them
rim_mat = {'mandate': 'trim', 'meridian': 'wall', 'clans': 'p_bare', 'choir': 'wall2', 'verdant': 'bark'}[FACTION]
def screen(x, y, w, h):
    M, ww, hh = panel(x, y, w, h, .965); b = S(7, .965)
    block(M, -b-.008, -b-.008, ww+2*b+.016, hh+2*b+.016, -.07, -.018, 'deep', .014)
    ch = {'meridian': .011, 'choir': .02, 'verdant': .016}.get(FACTION, .007)
    for a_, c_, e_, g in ((-b, -b, ww+2*b, b), (-b, hh, ww+2*b, b), (-b, 0, b, hh), (ww, 0, b, hh)): block(M, a_, c_, e_, g, -.04, .012, rim_mat, ch)
    if FACTION in ('mandate', 'clans'): bolts(M, -b, -b, ww+2*b, hh+2*b, .012, .0055, b/2, 'trim', 4, 4)
    if FACTION == 'verdant':
        for i, (cx_, cy_) in enumerate(((-b, -b), (ww+b, -b), (-b, hh+b), (ww+b, hh+b))): cyl(M, cx_, cy_, b*.9, -.02, .03, 'pod' if i % 2 else 'pod2', 8, .9)
    block(M, 0, 0, ww, hh, -.03, -.004, 'deep', .001)
screen(18, 578, 92, 88); screen(250, 578, 92, 88)
M, w, h = panel(126, 564, 108, 108, .95); c = w/2
sides = {'mandate': 40, 'meridian': 40, 'clans': 12, 'choir': 6, 'verdant': 9}[FACTION]
cyl(M, c, c, c, -.08, -.01, 'deep', sides, .08); cyl(M, c, c, c*.86, -.03, -.002, 'deep', sides, .02)
def ring(rad, thick, z, mat, n):
    tube_pts = [M @ V((c+math.cos(a*math.tau/n)*rad, c+math.sin(a*math.tau/n)*rad, z)) for a in range(n)]
    for a, b in zip(tube_pts, tube_pts[1:] + tube_pts[:1]): tube([a, b], thick, mat, 10)
ring(c*.93, c*.075, 0, {'mandate': 'trim', 'meridian': 'wall', 'clans': 'p_ochre', 'choir': 'wall2', 'verdant': 'vine'}[FACTION], sides if sides < 20 else 36)
ring(c*1.03, c*.03, -.012, 'lamp', sides if sides < 20 else 36)
for i in range(min(sides, 12)):
    a = i*math.tau/min(sides, 12)
    cyl(M, c+math.cos(a)*c*.93, c+math.sin(a)*c*.93, .0052, .004, .017, 'pod' if FACTION == 'verdant' else ('lamp' if FACTION == 'choir' else 'deep'), 6)

# lower console: throttle, keys, ARM and DRIFT (red and amber for every faction)
def key(x, y, w, h, mat):
    M, ww, hh = panel(x, y, w, h, .93); e_ = S(5, .93)
    block(M, -e_, -e_, ww+2*e_, hh+2*e_, -.04, .012, rim_mat, .009); bolts(M, -e_, -e_, ww+2*e_, hh+2*e_, .012, .0045, e_/2)
    block(M, 0, 0, ww, hh, .006, .03, mat, .009)
glow('keyR', (1, .06, .03), 5, .45); glow('keyO', (1, .4, .03), 5, .45)
key(262, 691, 78, 30, 'keyR'); key(262, 734, 78, 34, 'keyO')
M, w, h = panel(30, 686, 54, 88, .93); block(M, 0, 0, w, h, -.05, .006, rim_mat, .012); bolts(M, 0, 0, w, h, .006, .005, .009, 'trim', 3, 4)
block(M, w*.40, h*.08, w*.20, h*.84, .006, .0065, 'deep', .0003)
for i in range(8): block(M, w*.14, h*.1+i*h*.104, w*.16, h*.055, .006, .012, 'lamp' if i < 5 else 'deep', .002); block(M, w*.70, h*.1+i*h*.104, w*.16, h*.055, .006, .012, 'lamp2' if i < 5 else 'deep', .002)
M, w, h = panel(124, 683, 112, 19, .95); block(M, 0, 0, w, h, -.04, .008, rim_mat, .006); block(M, .008, .006, w-.016, h-.012, .008, .0085, 'deep', .0001)
M, w, h = panel(112, 710, 136, 62, .95); block(M, 0, 0, w, h, -.05, 0, 'dk', .012)
kr = random.Random(5)
for i in range(3):
    x = .008 + i*w/3; ww = w/3 - .012
    if FACTION == 'verdant':
        for a in range(3):
            for b in range(2): cyl(M, x+ww*(.2+.3*a), h*(.3+.4*b), ww*.11, 0, .018, kr.choice(['pod', 'pod2', 'bark', 'vine2']), 9, .8)
    elif FACTION == 'choir':
        for a in range(2): cyl(M, x+ww*(.3+.4*a), h*.5, ww*.18, 0, .016, 'wall2', 4); cyl(M, x+ww*(.3+.4*a), h*.5, ww*.07, .016, .022, 'lamp', 4)
    elif FACTION == 'mandate' and i != 1:
        cyl(M, x+ww/2, h/2, ww*.4, 0, .014, 'trim', 20); cyl(M, x+ww/2, h/2, ww*.31, .014, .016, 'deep', 20); tube([M @ V((x+ww/2, h/2, .02)), M @ V((x+ww*.7, h*.68, .02))], .003, 'warm', 5)
    else:
        block(M, x, .008, ww, h-.016, 0, .004, 'deep', .003)
        for a in range(3):
            for b in range(2): block(M, x+.006+a*(ww-.012)/3, .016+b*(h-.032)/2, (ww-.012)/3-.006, (h-.032)/2-.008, .004, .012, kr.choice(['wall2' if FACTION != 'clans' else 'p_bare', 'wall2' if FACTION != 'clans' else 'p_olive', 'lamp', 'lamp2', 'dk']), .003)
for s, X in ((1, lambda x: x), (-1, mir)):
    if FACTION == 'verdant':
        pipe([(X(121), 560, .98), (X(115), 640, .95), (X(120), 700, .93), (X(106), 800, .9)], 4.0, 'vine', None)
        pipe([(X(-16), 660, .94), (X(14), 690, .91), (X(20), 740, .89), (X(6), 800, .86)], 6.0, 'bark', None)
        for i in range(6): leaf(X(8 + (i % 2)*8), 668+i*22, 20, .6*s + i, .85)
    elif FACTION != 'choir':
        m = {'mandate': 'trim', 'meridian': 'accent', 'clans': 'cable'}[FACTION]
        pipe([(X(119), 560, .98), (X(116), 620, .95), (X(119), 660, .94), (X(106), 700, .92), (X(100), 750, .91), (X(104), 800, .89)], 3.2, m, 3)
        pipe([(X(-16), 660, .94), (X(12), 690, .91), (X(18), 730, .89), (X(8), 800, .86)], 5.0, m, 4)
    else:
        beam((X(122), 556, .96), (X(104), 800, .9), 8, .03); beam((X(-14), 668, .93), (X(24), 800, .88), 14, .03)

# something personal on the hood
px_, py_ = 100, ARC[2][1]-4
if FACTION == 'mandate':       # a small bust on a plinth
    M = raw(P(px_, py_, 1.0), (1, 0, 0), (0, 1, 0)); cyl(M, 0, 0, S(9, 1), 0, S(6, 1), 'trim', 8); cyl(M, 0, 0, S(5, 1), S(6, 1), S(16, 1), 'trim', 8, .5, S(3, 1)); cyl(M, 0, 0, S(5, 1), S(16, 1), S(25, 1), 'trim', 10, .7)
elif FACTION == 'meridian':    # a paper cup of Nova Cola
    M = raw(P(px_, py_, 1.0), (1, 0, 0), (0, 1, 0)); cyl(M, 0, 0, S(6, 1), 0, S(20, 1), 'wall', 12, .1, S(8, 1)); cyl(M, 0, 0, S(7.4, 1), S(7, 1), S(13, 1), 'lamp2', 12, .05); tube([P(px_+2, py_-20, 1.0), P(px_+7, py_-32, 1.0)], S(1.2, 1), 'accent', 6)
elif FACTION == 'clans':       # hanging charms and a tin mug
    for x, l, m in ((150, 62, 'p_red'), (210, 46, 'p_ochre')):
        y0 = top + (2 if SIZE != 'small' else 8)
        tube([P(x, y0, .99), P(x, y0+l, .99)], S(.7, .99), 'cable', 5)
        M, w, h = panel(x-6, y0+l, 12, 12, .99); block(M, 0, 0, w, h, -.02, 0, m, .004); cyl(M, w*.5, h*.5, w*.14, 0, .004, 'tape', 8)
    M = raw(P(px_, py_, 1.0), (1, 0, 0), (0, 1, 0)); cyl(M, 0, 0, S(8, 1), 0, S(15, 1), 'p_blue', 12, .1)
elif FACTION == 'choir':       # a floating shard
    c_ = P(px_, py_-18, .98); vs = [c_+V((0, 0, S(14, 1))), c_+V((S(6, 1), 0, 0)), c_+V((0, -S(5, 1), 0)), c_+V((-S(6, 1), 0, 0)), c_+V((0, 0, -S(11, 1)))]
    add('lamp', vs, [(0, 1, 2), (0, 2, 3), (4, 2, 1), (4, 3, 2)])
else:                          # a seedling in a gourd
    M = raw(P(px_, py_, 1.0), (1, 0, 0), (0, 1, 0)); cyl(M, 0, 0, S(9, 1), 0, S(12, 1), 'bark', 9, .5)
    for i in range(5): leaf(px_, py_-12, 16, -2.6+i*.52, .97)

# ---------------------------------------------------------------- build, light, render
import bmesh
for name, (vs, fs) in GEO.items():
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.materials.append(MAT[name]); me.update()
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o)
s = bpy.data.lights.new('sun', 'SUN'); s.energy = {'choir': 2.6, 'mandate': 2.6, 'meridian': 2.6, 'verdant': 3.6}.get(FACTION, 4); s.angle = .02; s.color = T['key']
o = bpy.data.objects.new('sun', s); sc.collection.objects.link(o); o.rotation_euler = V((.55, .55, -.62)).to_track_quat('-Z', 'Y').to_euler()
light((0, .75, .60), T['fill'], 4, .3, (0, 1, -.5))
light((0, .15, .25), T['fill'], 2.4, .5, (0, 1, -.4))
light((.1, .35, -.45), T['fill'], 2.0, .3, (0, .8, -.8))
light((-.5, .7, .6), T['lamp'], 2.2, .25, (0, 1.1, .3))
light((.5, .7, .6), T['lamp'], 2.2, .25, (0, 1.1, .3))
light((0, 1.75, .1), T['fill'], 6, .8, (0, .8, -.1))
wd = bpy.data.worlds.new('w'); sc.world = wd; wd.use_nodes = True; bg = wd.node_tree.nodes['Background']
bg.inputs[0].default_value = (*T['sky'], 1); bg.inputs[1].default_value = .9 if FACTION != 'choir' else .6
cam = bpy.data.cameras.new('c'); cam.sensor_fit = 'VERTICAL'; cam.angle = math.radians(92); cam.clip_start = .01
co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co
co.rotation_euler = (math.radians(90), 0, 0); cam.shift_y = (CY-390)/780
sc.render.engine = 'CYCLES'; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4; sc.cycles.device = 'CPU'
sc.render.film_transparent = True; sc.render.resolution_x = 360*SS; sc.render.resolution_y = 780*SS
sc.view_settings.view_transform = 'Standard'; sc.view_settings.exposure = {'mandate': -.45, 'meridian': -.5, 'clans': 0, 'choir': .25, 'verdant': .05}[FACTION]
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'; sc.render.filepath = OUT
bpy.ops.render.render(write_still=True)
