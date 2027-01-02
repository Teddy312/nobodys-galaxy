"""The Choir. The inside of a black crystal: folded vaults, spires like organ pipes, a hanging red
lamp, screens like raised wings and a six sided well for a radar. Light only comes as thin red lines."""
import sys
import kit
from kit import *
OUT, SS, SAMPLES, LEVER = arguments()
setup(350)
stuff('ob', '1e1f29', .24, 0, .25, '8a90a8', 0, scale=14, edge=.003, spec=.8); stuff('ob2', '2b2d38', .30, 0, .3, 'a0a6bc', 0, scale=14, edge=.003, spec=.7); stuff('ob3', '15151c', .20, spec=.9)
stuff('grey', '6c7080', .34, .5); stuff('black', '060608', .3); stuff('blackglass', '08060a', .12, coat=.5); stuff('ruby', '5a0812', .15, coat=.6)
lamp('red', 'ff2434', 1.5, 1.55); lamp('redsoft', 'd0182a', .8, .62); lamp('heart', 'ff3038', 5, 2.3); lamp('core', 'ffd0c8', 5, 3); lamp('ember', 'ff7a5a', 5, 2.2); lamp('scr', 'ff3c48', 1.4, .02)
lamp('tile', '5c0a14', .4, .30); lamp('tile0', '1c080c', .1, .10); lamp('armkey', 'd81c2a', .7, .66); lamp('driftkey', 'e87818', .6, .82); lamp('dim', '4a0c14', .5, .4)

def tri(mat, *p): add(mat, list(p), [list(range(len(p)))])
def line(pts, r=.0017, mat='red'): tube(mat, pts, r, 6, spline=False)
def beam(a, b, w0, w1, h, mat='ob', out=None):
    """A bar with a knife edge towards us."""
    a, b = V(a), V(b); n = 6; path = [a.lerp(b, i/n) for i in range(n+1)]
    sweep(mat, path, [(-.5, 0), (-.06, h / w0), (.06, h / w0), (.5, 0), (0, -.6)], out, scale=lambda t: w0 + (w1 - w0) * t)
def crystal(mat, c, r, up, down, n=6, turn=0.0, squash=1.0):
    M = Matrix.Translation(V(c)) @ Matrix.Rotation(turn, 4, 'Z') @ Matrix.Diagonal((1, squash, 1, 1)); lathe(mat, M, [(0, -down), (r, 0), (r*.86, up*.12), (0, up)], n, False)
def spire(px, d, base, top, r, slit=True, mat='ob'):
    """An organ pipe cut from crystal: it stands at picture column px and its point reaches row top."""
    a, b = P(px, base, d), P(px, top, d); h = (b - a).length; M = Matrix.Translation(a) @ Matrix.Rotation(math.pi/6, 4, 'Z')
    lathe(mat, M, [(r, 0), (r, h - r*3.4), (r*.55, h - r*1.6), (0, h)], 6, False)
    if slit:
        y = -r*.866; w = r*.26; z0, z1 = h*.30, h*.30 + r*3.0
        for k, m, o in ((1.9, 'ob3', .0008), (1, 'red', .0016)): q = [a + V(v) for v in ((-w*k, y - o, z0 - w*(k-1)*2), (w*k, y - o, z0 - w*(k-1)*2), (w*k, y - o, z1), (0, y - o, z1 + w*3*k), (-w*k, y - o, z1))]; tri(m, *q)

# ------------------------------------------------------------ the window: a spearhead
A_, S_, B_ = (180, 34, .88), (322, 196, 1.0), (262, 500, 1.40)
a, s_, b = P(*A_), P(*S_), P(*B_)
with sym():
    beam(a, s_, .070, .085, .030); beam(s_, b, .085, .080, .032)
    # the line of light along the inside edge
    for p, q in ((P(180, 52, .885), P(305, 199, .99)), (P(305, 201, .99), P(252, 498, 1.385))): line([p, q], .0018)
    crystal('ob2', P(322, 196, .965), .030, .075, .085, 6, .3); line([P(322, 190, .93), P(322, 203, .93)], .0026)
beam(P(95, 501, 1.395), P(265, 501, 1.395), .05, .05, .022)
# a second, thinner blade outside each pillar splits the side window
with sym(): beam(P(326, 214, .97), P(352, 520, 1.10), .030, .022, .014)

# ------------------------------------------------------------ the vault: folded plates that meet at the point
IN = [(180, 34, .88), (207, 65, .902), (236, 98, .926), (266, 132, .950), (296, 166, .975), (322, 196, 1.0), (326, 226, 1.0)]
EX = [(180, -70, .66), (238, -70, .665), (300, -70, .69), (372, -56, .71), (430, 20, .74), (440, 128, .80), (440, 300, .90)]
with sym():
    for i in range(len(IN) - 1):
        p0, p1, q0, q1 = P(*IN[i]), P(*IN[i+1]), P(*EX[i]), P(*EX[i+1]); m0, m1 = (p0 + p1)/2, (q0 + q1)/2; out = -(m0 + m1).normalized(); rg = m1 + out * .060; r2 = m0 + out * .006
        on = lambda a, b: a.lerp(b, 1.42)                          # the folds carry on overhead
        mt = ('ob', 'ob2')[i % 2]; tri(mt, p0, on(p0, q0), on(r2, rg), r2); tri(mt, r2, on(r2, rg), on(p1, q1), p1)
        far = p0.lerp(q0, .05); line([p0.lerp(q0, .02) + out*.004, on(p0, q0) + out*.004], .0016 if i else .0022, 'red') if i % 2 == 0 else None
        # a hard edged scale on every other fold
        if i in (1, 3): c0, c1 = r2.lerp(rg, .34), r2.lerp(rg, .62); u = (q1 - q0).normalized(); tri('grey', c0 + out*.004, c0.lerp(c1, .5) + u*.018 + out*.002, c1 + out*.004, c0.lerp(c1, .5) - u*.018 + out*.002)
# the lamp that hangs in the point
L_ = P(180, 76, .86); crystal('ob2', P(180, 30, .845), .034, .05, .060, 6, 0); crystal('heart', L_, .0135, .040, .056, 6, 0); crystal('core', L_ + V((0, -.014, -.004)), .0034, .020, .026, 6, 0)
with sym():
    for dz, rr in ((.026, .030), (-.030, .026)): line([L_ + V((0, -.004, dz + .020)), L_ + V((rr, -.004, dz)), L_ + V((0, -.004, dz - .034))], .0026, 'grey')
spot(L_ + V((0, -.06, -.02)), 'ff3040', .12, .02)

# ------------------------------------------------------------ the wings of the desk and the spires on them
V0, V1, V2 = P(180, 512, 1.42), P(262, 504, 1.38), P(396, 470, 1.12); F0, F1, F2 = P(180, 560, 1.10), P(262, 545, 1.08), P(400, 508, .96)
G0, G1, G2 = P(180, 640, 1.10), P(262, 620, 1.09), P(400, 600, .98)
with sym():
    mid = (V0 + V1 + F0 + F1)/4 + V((0, 0, .012)); mid2 = (V1 + V2 + F1 + F2)/4 + V((0, 0, .020))
    for q, c, m in (((V0, V1, F1, F0), mid, ('ob', 'ob2', 'ob', 'ob3')), ((V1, V2, F2, F1), mid2, ('ob2', 'ob', 'ob2', 'ob'))):
        for i in range(4): tri(m[i], q[i], q[(i+1) % 4], c)
    tri('ob3', F0, F1, G1, G0); tri('ob', F1, F2, G2, G1); line([F0, F1, F2], .0026)
    for px, d, base, top, r in ((283, 1.27, 520, 452, .020), (304, 1.21, 518, 424, .0215), (326, 1.14, 514, 386, .0225), (349, 1.06, 508, 340, .0235)): spire(px, d, base, top, r, True, 'ob' if px in (283, 326) else 'ob2')
    for i in range(7):                                                              # votive lights along the edge
        p = F0.lerp(F1, (i + 1.1)/6.2) if i < 5 else F1.lerp(F2, (i - 4.5)/5); crystal('ob3', p + V((0, .012, .002)), .0062, .012, .004, 6); crystal('ember', p + V((0, .012, .012)), .0026, .012, .002, 6)

# ------------------------------------------------------------ the screens: two raised shards
def shard(s, name):
    m = lambda x: 180 + s * (x - 180)
    b = board(180, 620, 1.03)
    pt = lambda L: [(s*(x - 180), y - 620) for x, y in (L if s > 0 else L[::-1])]
    b.shape('ob2', pt([(232, 586), (246, 572), (372, 538), (366, 660), (346, 680), (232, 694)]), -22, 0, 4.5); b.shape('ob', pt([(240, 590), (250, 580), (356, 553), (351, 664), (340, 672), (240, 686)]), -2, 7, 3.4)
    g = [(250, 588), (342, 566), (342, 656), (250, 678)]; b.shape('black', pt([(246, 585), (346, 561), (346, 659), (246, 683)]), 5, 8, .6)
    for p, q in zip(pt(g), pt(g)[1:] + pt(g)[:1]): b.tube('redsoft', [(*p, 8.4), (*q, 8.4)], .9, 6, spline=False)
    b.shape('scr', pt(g), 7, 8.2, 0); b.outline(name, pt(g), 8.2)
shard(1, 'right'); shard(-1, 'left')

back = board(180, 640, 1.075); back.shape('ob3', [(-240, -60), (0, -40), (240, -60), (240, 120), (-240, 120)], -3, 0, 0)
for s in (1, -1):
    for k_ in range(3): back.shape('ob', [(s*(6 + k_*19), 44 - k_*9), (s*(22 + k_*19), 36 - k_*9), (s*(22 + k_*19), 60), (s*(6 + k_*19), 60)][::s], 0, 9 + k_*2, 2)

# ------------------------------------------------------------ the well: six facets that fall to the glass
w = board(180, 604, 1.0, 0, -8); hx = lambda r, t=0.0: [(math.sin(i*TAU/6 + t) * r, -math.cos(i*TAU/6 + t) * r) for i in range(6)]
o, n_, g = hx(68), hx(62), hx(47)
w.shape('ob', o, -44, 3, 2.5)
for i in range(6):
    j = (i + 1) % 6; c = lambda p, z: w.at(p[0], p[1], z)
    tri('ob2', c(o[i], 3), c(o[j], 3), c(n_[j], 12), c(n_[i], 12)); mi = ((n_[i][0] + n_[j][0])/2*.90, (n_[i][1] + n_[j][1])/2*.90)
    tri('ob2', c(n_[i], 12), c(mi, 9), c(g[i], 3)); tri('ob', c(n_[i], 12), c(n_[j], 12), c(mi, 9)); tri('ob3', c(mi, 9), c(n_[j], 12), c(g[j], 3)); tri('ob2', c(mi, 9), c(g[j], 3), c(g[i], 3))
    w.tube('red', [(*g[i], 3.6), (*g[j], 3.6)], 1.1, 6, spline=False)
    q = (o[i][0]*1.0, o[i][1]*1.0); M = Matrix.Translation(w.at(*q, 6)); 
w.shape('scr', hx(46.5), 1, 3.2, 0); w.outline('radar', hx(46), 3.2)

# ------------------------------------------------------------ the desk: a lectern of black plates
desk = board(180, 735, .935, 0, -52)
def onto(a, b_, c, d): return desk.area(a, b_, c, d)
def at(px, py): return desk.hit(px, py)
def slab(mat, pts, z0, z1, ch=2.0): desk.shape(mat, [at(*p) for p in pts], z0, z1, ch)
slab('ob3', [(-60, 684), (420, 684), (420, 840), (-60, 840)], -14, -4, 0)
for s in (1, -1):
    m = lambda L: [(180 + s*(x - 180), y) for x, y in (L if s > 0 else L[::-1])]
    slab('ob', m([(246, 694), (372, 676), (420, 840), (262, 840)]), -6, 0, 3); tri('ob2', *[desk.at(*at(*p), .4) for p in m([(350, 690), (372, 680), (420, 840), (376, 840)])])
slab('ob2', [(112, 690), (180, 682), (248, 690), (258, 760), (180, 830), (102, 760)], -6, 3, 3)
desk.tube('redsoft', [(*at(110, 700), 1), (*at(100, 764), 1), (*at(150, 812), 1)], .9, 6, spline=False); desk.tube('redsoft', [(*at(250, 700), 1), (*at(260, 764), 1), (*at(210, 812), 1)], .9, 6, spline=False)
# the power line
x, y, ww, h = onto(122, 690, 238, 705); desk.shape('black', [(x, y + h/2), (x + 6, y), (x + ww - 6, y), (x + ww, y + h/2), (x + ww - 6, y + h), (x + 6, y + h)], 2, 5, .8); desk.quad('bar', x + 6, y, ww - 12, h, 5)
# tiles that carry the notes of a chant
k = 0; TILE = []
for row, (n, py) in enumerate(((4, 722), (3, 741), (2, 760))):
    for i in range(n):
        px = 180 + (i - (n-1)/2) * 27; x, y = at(px, py); r = 13.2; lit = True; H6 = [(x + math.sin(j*TAU/6)*r, y - math.cos(j*TAU/6)*r) for j in range(6)]; H5 = [(x + math.sin(j*TAU/6)*(r-2.4), y - math.cos(j*TAU/6)*(r-2.4)) for j in range(6)]
        desk.shape('ob2', H6, 2, 6, 1.6); desk.shape('tile' if lit else 'tile0', H5, 5, 7.0, .6); TILE.append((*proj(desk.at(x, y, 7.4)), k if lit else -1)); k += 1
# throttle: a slit with a stone that slides in it
x, y, ww, h = onto(34, 694, 80, 777); cx = x + ww/2; desk.shape('ob3', [(cx, y - 6), (x + ww, y + 14), (x + ww, y + h - 14), (cx, y + h + 6), (x, y + h - 14), (x, y + 14)], 0, 4, 2)
desk.shape('black', [(cx - 3.4, y + 10), (cx + 3.4, y + 10), (cx + 3.4, y + h - 8), (cx - 3.4, y + h - 8)], 3.6, 4.6, 0); lo, hi = y + h - 18, y + 18; g_ = lo + (hi - lo) * .4; MARK['throttle'] = [proj(desk.at(cx, lo, 5)), proj(desk.at(cx, hi, 5))]
if LEVER: desk.box('red', cx - 1.2, g_, 2.4, lo - g_ + 8, 4.4, 5.4, 0)
for i in range(7): yy = lo + (hi - lo) * i/6; MARK.setdefault('notches', []).append([proj(desk.at(cx + q*13, yy, 4.8)) for q in (-1, 1)]); [desk.box('redsoft' if LEVER and i <= 2 else 'dim', cx + q*13 - 3.5, yy - .7, 7, 1.5, 4, 4.8, 0) for q in (-1, 1)]
first = made()
if LEVER:
    Mz = desk.M @ Matrix.Translation(V((cx, g_, 9)))
    lathe('ob2', Mz @ Matrix.Diagonal((1.45, 1, 1, 1)), [(0, -6), (12, 0), (9, 6), (0, 11)], 4, False); lathe('heart', Mz @ Matrix.Diagonal((1.45, 1, 1, 1)), [(3.6, 9.2), (2, 11.4), (0, 12.2)], 4, False)
MARK['lever'] = [first, made()]
# ARM and DRIFT: long cut stones
def key(a_, b_, c, d, mat, name):
    x, y, ww, h = onto(a_, b_, c, d); sh = lambda e: [(x - e*1.3, y + h/2), (x + 11 - e*.5, y - e), (x + ww - 11 + e*.5, y - e), (x + ww + e*1.3, y + h/2), (x + ww - 11 + e*.5, y + h + e), (x + 11 - e*.5, y + h + e)]
    desk.shape('ob3', sh(6), 0, 4, 2); desk.shape('grey', sh(2.6), 3, 5, 1); desk.shape(mat, sh(0), 4.4, 12, 4.4, 1); MARK.setdefault('caps', {})[name] = made(); desk.quad(name, x + 6, y + 4, ww - 12, h - 8, 12)
key(262, 696, 342, 724, 'armkey', 'arm'); key(262, 739, 342, 769, 'driftkey', 'drift')

# ------------------------------------------------------------ outside: the black prow and two blades
def sec(y, hw, top, side): return [(-hw, y, side), (0, y, top), (hw, y, side)]
rg = [sec(1.8, .55, -.96, -1.5), sec(3.2, .40, -1.16, -1.66), sec(6.5, .0001, -1.62, -1.66)]
for a_, c in zip(rg, rg[1:]):
    for i in range(2): tri('ob2' if i else 'ob', a_[i], a_[i+1], c[i+1], c[i])
line([(0, 1.8, -.955), (0, 3.2, -1.155), (0, 6.5, -1.615)], .009)
with sym():
    a0, a1, a2, tp = V((1.02, 2.2, -1.28)), V((1.30, 2.2, -1.52)), V((.80, 2.2, -1.52)), V((.92, 8.2, -1.82)); tri('ob2', a0, a1, tp); tri('ob', a0, a2, tp); line([a0 + V((0, 0, .006)), tp], .008)

# ------------------------------------------------------------ light: cold from outside, red from below
sun((.45, -.45, -.70), 'cfdcff', 2.0, 1.5)
area((0, 2.6, .8), (0, .9, -.2), 'a8c0ff', 60, 1.8); area((-1.2, 1.3, .5), (.3, .9, 0), 'b8ccff', 10, .6); area((1.2, 1.3, .5), (-.3, .9, 0), 'b8ccff', 10, .6)
area((0, .10, .10), (0, .75, .75), 'aab6e0', 1.6, .30); area((0, .18, .05), (0, 1.0, -.85), 'b4bede', 2.2, .4)
area(P(180, 640, .8), P(180, 300, .9), 'ff2a3a', .22, .3)
sky('3a4260', .30)
MARK['tiles'] = TILE
render(OUT, SS, SAMPLES)
