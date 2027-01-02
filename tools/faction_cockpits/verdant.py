"""Verdant Accord. A ship that was grown: ribs of twisted wood round a seed shaped window, leaves,
hanging light pods, moss, a flower with the radar in its heart and two drops of dew for screens."""
import sys
import kit
from kit import *
OUT, SS, SAMPLES, LEVER = arguments()
setup(350); R = random.Random(11)
stuff('bark', '86604a', .60, 0, .7, 'd0a67c', .60, '3a2224', 24, .006, bump=.6, bscale=60); stuff('bark2', '5e4240', .64, 0, .5, 'a87f64', .5, '281820', 24, .006, bump=.6, bscale=60); stuff('deep', '1c1418', .8)
stuff('leaf', '3f8f35', .42, coat=.15, grime=.35, grimec='1c5a2c', scale=10); stuff('leaf2', '76b93a', .42, coat=.15, grime=.3, grimec='3c8a2e', scale=10); stuff('leafd', '1f5a34', .5); stuff('vein', 'bfe27a', .5); stuff('stem', '5d9a3c', .45, coat=.2)
stuff('moss', '5c9a30', .9); stuff('moss2', '8cc43e', .9); stuff('moss3', '35692a', .9)
stuff('petal', 'c65be0', .45, sheen=.3); stuff('bud', 'c04ae0', .3, coat=.5, glow=('a030d0', .30)); stuff('petal2', '8a3ac8', .5, sheen=.3); stuff('petalw', 'f0b6f4', .45); stuff('tusk', 'efe3c2', .35, coat=.3); stuff('cap', 'd8503c', .4, coat=.3); stuff('capw', 'f6ead0', .5); stuff('black', '0a080c', .4)
lamp('pod', 'd59bff', 9, 2.0); lamp('podg', 'b8ff9a', 7, 1.9); lamp('spore', 'ffe27a', 5, 2.0); lamp('glowcap', '8affd0', 4, 1.3); lamp('scr', 'b48cff', .5, .02)
stuff('dew', '9a6cf0', .12, coat=.8, glow=('8a58f0', .55)); stuff('dewg', '58c060', .12, coat=.8, glow=('3fae4c', .50)); stuff('berry', 'd01c2c', .16, coat=.8, glow=('d81828', .42)); stuff('orange', 'f08a1c', .18, coat=.8, glow=('f07c10', .55))

def frames(Q):
    out = []; k = len(Q)
    for i, q in enumerate(Q):
        t = (Q[min(i+1, k-1)] - Q[max(i-1, 0)]).normalized(); o = -q; o = (o - t*o.dot(t)).normalized(); out.append((q, t, o, t.cross(o)))
    return out
def limb(mat, pts, r0, r1, rm=None, per=9, twist=.10, seed=0, n=14):
    """A grown branch: not quite round, twisting, thick at r0 and r1 and rm between."""
    Q = spl([P(*p) if len(p) == 3 and abs(p[0]) > 3 or isinstance(p, tuple) else V(p) for p in pts], per); rm = rm or (r0 + r1)/2
    pr = [(math.cos(TAU*i/n) * (1 + .20*math.cos(3*TAU*i/n + seed) + .09*math.cos(5*TAU*i/n + 1)), math.sin(TAU*i/n) * (1 + .20*math.cos(3*TAU*i/n + seed) + .09*math.cos(5*TAU*i/n + 1))) for i in range(n)]
    def sc(t): return ((r0*(1-t)*(1-t) + 2*rm*t*(1-t) + r1*t*t) * (1 + .07*math.sin(19*t + seed) + .05*math.sin(37*t + 2*seed)))
    sweep(mat, Q, pr, None, False, True, sc, True, twist); return Q, sc
def wind(mat, Q, sc, turns, r, k=1.05, phase=0.0, t0=0.0, t1=1.0):
    """A thin vine that winds round a limb."""
    f = frames(Q); n = len(Q); pts = []; N = int(turns * 12)
    for i in range(N + 1):
        t = t0 + (t1 - t0) * i/N; j = min(int(t*(n-1)), n-2); u = t*(n-1) - j; q = f[j][0].lerp(f[j+1][0], u); a = phase + TAU*turns*i/N; rr = sc(t) * k + r*.5; pts.append(q + f[j][2]*math.cos(a)*rr + f[j][3]*math.sin(a)*rr)
    tube(mat, pts, r, 6, spline=False); return pts
def leaf(mat, base, to, up, width, bend=.15, veins=True, cup=.25, fat=.8, n=9, tipcurl=0.0):
    """A leaf from base to `to`, its face turned to `up`, arching by `bend` of its length."""
    a, b = V(base), V(to); d = b - a; L_ = d.length; d.normalize(); u = V(up); u = (u - d*u.dot(d)).normalized(); s = d.cross(u)
    def at(t, v): w = width * math.sin(math.pi * min(max(t, 0), 1) ** fat) ** .85; return a + d*L_*t + u*(L_*bend*4*t*(1-t)*.5 - tipcurl*L_*t*t) + s*(w*v) + u*(abs(v)*w*cup)
    rows = [(i/n) for i in range(n+1)]
    for sd in (1, -1):
        vs = [at(t, sd*v) for t in rows for v in (0, .5, 1)]; fs = [[i*3 + j, i*3 + j + 1, (i+1)*3 + j + 1, (i+1)*3 + j] for i in range(n) for j in range(2)]; add(mat, vs, fs, True)
    if veins:
        tube('vein', [at(t, 0) + u*L_*.006 for t in rows], max(L_*.008, .0012), 5, spline=False, scale=lambda t: 1 - .7*t)
        if veins > 1:
            for i in range(2, n-1, 2):
                for sd in (1, -1): tube('vein', [at(rows[i], 0) + u*L_*.006, at(min(rows[i] + .13, 1), sd*.78) + u*L_*.008], max(L_*.0045, .0009), 4, spline=False)
def podlamp(p, L_, r, mat='pod'):
    """A light pod on its stalk, hanging from p."""
    p = V(p); q = p + V((0, 0, -L_)); tube('stem', [p, p.lerp(q, .5) + V((.004, 0, 0)), q], .0022, 6, spline=True); M = Matrix.Translation(q)
    lathe(mat, M, [(0, .004), (r*.55, -.002), (r, -r*1.1), (r*.86, -r*2.1), (r*.4, -r*2.9), (0, -r*3.3)], 14)
    for i in range(5): a = i*TAU/5 + .3; leaf('leafd', q + V((0, 0, .003)), q + V((math.cos(a)*r*1.15, math.sin(a)*r*1.15, -r*1.0)), (math.cos(a), math.sin(a), .6), r*.5, .2, False, .1, .8, 5)

# ------------------------------------------------------------ the ribs
RIB = [(180, 30, .85), (214, 34, .855), (262, 72, .885), (297, 150, .945), (309, 250, 1.04), (303, 360, 1.17), (284, 460, 1.30), (262, 536, 1.40)]
OUTR = [(180, -46, .74), (246, -36, .745), (318, 22, .785), (354, 120, .84), (368, 236, .90), (376, 340, .94)]
LOW = [(330, 590, 1.10), (350, 520, 1.03), (362, 440, .97), (376, 350, .92)]
with sym():
    q1, s1 = limb('bark', RIB, .019, .038, .020, seed=1); wind('stem', q1, s1, 5, .0045, phase=.5); wind('bark2', q1, s1, 3.4, .0062, phase=2.6)
    q2, s2 = limb('bark2', OUTR, .030, .036, .030, seed=2); wind('stem', q2, s2, 3, .005)
    q3, s3 = limb('bark', LOW, .036, .020, .024, seed=3)
    # thinner shoots that cross between them and make the cells of a leaf
    for a, b, c, r in (((232, 44, .868), (262, 10, .83), (292, -4, .765), .0085), ((281, 108, .915), (316, 84, .86), (345, 88, .82), .0085), ((306, 212, 1.0), (334, 204, .93), (364, 210, .885), .0080), ((305, 330, 1.13), (334, 318, 1.02), (372, 330, .93), .0080), ((292, 424, 1.25), (322, 424, 1.12), (362, 442, .97), .0085)):
        Q = spl([P(*a), P(*b), P(*c)], 8); sweep('bark', Q, [(math.cos(TAU*i/8), math.sin(TAU*i/8)) for i in range(8)], None, False, True, lambda t, r=r: r*(1.5 - 1.9*t*(1-t)*1.2)); 
limb('bark', [(180, -60, .73), (180, -10, .79), (180, 34, .85)], .050, .028, .034, seed=4)
# the hull in the corners is bark, hidden behind leaves
with sym():
    add('deep', [P(*p) for p in ((180, -60, .80), (420, -60, .80), (420, 250, .98), (372, 232, .94), (358, 118, .875), (320, 18, .82), (246, -40, .78))], [[0, 6, 5, 1], [1, 5, 4, 2], [2, 4, 3]])

# overhead, on tall phones: the trunk runs on and bark closes the gap
add('deep', [P(-60, -38, .77), P(420, -38, .77), P(420, -170, .68), P(-60, -170, .68)], [[0, 1, 2, 3]])
limb('bark', [(180, -52, .735), (181, -100, .70), (179, -170, .66)], .034, .040, .036, seed=6)
with sym():
    limb('bark2', [(246, -34, .75), (300, -74, .715), (372, -104, .69)], .030, .034, .028, seed=8); limb('bark', [(196, -96, .705), (262, -126, .68), (380, -150, .66)], .024, .030, .024, seed=12)
    for a, b, w, m, v in (((384, -62, .715), (292, -52, .715), .046, 'leaf', 2), ((312, -128, .67), (232, -70, .70), .044, 'leaf2', 2), ((388, -118, .67), (306, -96, .68), .044, 'leafd', 1), ((246, -150, .655), (196, -84, .69), .036, 'leaf', 2)):
        leaf(m, P(*a), P(*b), (-.1, -1, .5), w, .20, v, .30, .85, 10, .05)

# ------------------------------------------------------------ leaves at the edges, pods that give the light
def L3(px, py, d): return P(px, py, d)
with sym():
    for i, (a, b, w, m, v, cu) in enumerate((((372, 10, .80), (262, 58, .80), .052, 'leaf', 2, .10), ((380, -20, .76), (286, 0, .74), .050, 'leaf2', 2, .0), ((376, 60, .80), (300, 128, .82), .046, 'leaf2', 2, .12), ((384, 110, .82), (328, 196, .84), .044, 'leaf', 2, .12),
                                            ((300, -30, .74), (214, 6, .76), .044, 'leafd', 1, .06), ((378, 170, .84), (338, 262, .87), .036, 'leafd', 1, .10), ((388, 480, .95), (330, 446, .97), .032, 'leaf', 2, .0), ((392, 540, .96), (326, 500, 1.0), .034, 'leaf2', 2, .0))):
        leaf(m, L3(*a), L3(*b), (-.1, -1, .5), w, .22, v, .30, .85, 10, cu)
    # young leaves along the rib
    for t, k, ln, m in ((.16, 1, .060, 'leaf2'), (.27, -1, .052, 'leaf'), (.40, 1, .055, 'leaf2'), (.52, -1, .050, 'leaf'), (.66, 1, .060, 'leaf'), (.80, -1, .065, 'leaf2')):
        f = frames(q1)[int(t*(len(q1)-1))]; p = f[0] + f[2]*s1(t)*.7; leaf(m, p, p + (f[3]*k*.75 + f[1]*-.55 + f[2]*.35).normalized()*ln, f[2], ln*.27, .2, 1, .25, .8, 7)
    podlamp(P(244, 62, .862), .050, .0125); podlamp(P(284, 118, .905), .066, .0135, 'podg'); podlamp(P(303, 214, .985), .060, .0135); podlamp(P(340, 300, .97), .050, .0115, 'podg')
podlamp(P(180, 44, .845), .046, .0145, 'podg')
with sym(): podlamp(P(203, 40, .848), .020, .0110)

# ------------------------------------------------------------ the dash: roots under moss
HOOD = [(-34, 628, 1.02), (22, 578, 1.09), (70, 548, 1.14), (120, 528, 1.18), (180, 520, 1.19), (240, 528, 1.18), (290, 548, 1.14), (338, 578, 1.09), (394, 628, 1.02)]
surf('bark2', lambda u, v: P(20 + 320*u, 512, 1.44).lerp(P(-20 + 400*u, 530 + 70*abs(2*u-1)**2, 1.16), v) + V((0, 0, .012*math.sin(u*40)*math.sin(v*9))), 40, 8)
qh, sh = limb('bark', HOOD, .050, .050, .036, seed=5, per=7); wind('bark2', qh, sh, 7, .010, phase=1); wind('stem', qh, sh, 4, .006, phase=3)
def tuft(p, n_, r, k, mats=('moss', 'moss2', 'moss3', 'moss')):
    """A cushion of moss."""
    n_ = V(n_).normalized()
    for i in range(k):
        q = V(p) + V((R.gauss(0, 1), R.gauss(0, 1)*.6, R.gauss(0, 1)*.5))*r; q = q - n_*max(0, (q - V(p)).dot(n_))*.6; s_ = R.uniform(.0035, .0070); M = Matrix.Translation(q) @ n_.to_track_quat('Z', 'Y').to_matrix().to_4x4()
        lathe(R.choice(mats), M, [(s_, -s_*.4), (s_*.8, s_*.5), (0, s_*1.1)], 5, False)
fh = frames(qh)
for i in range(1, len(qh) - 1):
    t = i/(len(qh)-1); top_ = (V((0, -.25, 1))).normalized()
    if R.random() < .80: tuft(fh[i][0] + top_*sh(t)*.92, top_, .014, 9)
for i in range(60):
    u, v = R.random(), R.uniform(.1, .9); p = P(20 + 320*u, 512, 1.44).lerp(P(-20 + 400*u, 530 + 70*abs(2*u-1)**2, 1.16), v); tuft(p + V((0, 0, .008)), (0, -.2, 1), .016, 5)
# mushrooms on the roots
def shroom(p, h, r, cap='cap', lean=0.0):
    p = V(p); q = p + V((lean*h, -.1*h, h)); tube('capw', [p, p.lerp(q, .5) + V((lean*h*.2, 0, 0)), q], r*.26, 8, scale=lambda t: 1.3 - .5*t); M = Matrix.Translation(q) @ V((lean*.5, -.25, 1)).to_track_quat('Z', 'Y').to_matrix().to_4x4()
    lathe(cap, M, [(r*.2, -r*.10), (r, -r*.14), (r*.92, r*.18), (r*.6, r*.52), (0, r*.66)], 16)
    if cap == 'cap': [lathe('capw', M @ Matrix.Translation(V((math.cos(a)*r*k_, math.sin(a)*r*k_, r*(.62 - .5*k_*k_)))), [(r*.14, -r*.05), (r*.12, r*.05), (0, r*.07)], 6) for a, k_ in ((0.3, .1), (4.2, .55), (5.3, .5), (3.3, .6), (1.5, .5), (2.4, .55))]
with sym():
    shroom(P(64, 540, 1.12), .100, .044, 'cap', -.12); shroom(P(38, 556, 1.08), .066, .030, 'cap', -.25); shroom(P(92, 534, 1.14), .056, .022, 'glowcap', .2); shroom(P(110, 530, 1.15), .036, .016, 'glowcap', .15)
face = board(180, 620, 1.30); face.shape('deep', [(-260, -40), (-120, -88), (0, -98), (120, -88), (260, -40), (260, 160), (-260, 160)], -6, 0, 0)
low = [(-30, 640, 1.03), (40, 594, 1.08), (100, 566, 1.12), (180, 556, 1.13), (260, 566, 1.12), (320, 594, 1.08), (390, 640, 1.03)]
q_, s__ = limb('bark2', low, .040, .040, .030, seed=9, per=7); wind('bark', q_, s__, 5, .008, phase=2)
for i in range(2, len(q_) - 2, 2): tuft(q_[i] + V((0, -.02, .024)), (0, -.4, 1), .012, 7)

# ------------------------------------------------------------ the screens: two drops of dew held by sepals
def dewdrop(px, name, s):
    b = board(px, 628, 1.02); o = rounded(-49, -48, 98, 96, 25, 9); fr = rounded(-53, -52, 106, 104, 29, 9)
    b.shape('stem', rounded(-57, -56, 114, 112, 33, 9), -26, -4, 4); b.tube('stem', [(x, y, 2) for x, y in fr] + [(*fr[0], 2)], 4.6, 10, spline=False); b.tube('leafd', [(x*1.085, y*1.085, -5) for x, y in fr] + [(fr[0][0]*1.085, fr[0][1]*1.085, -5)], 4.4, 10, spline=False)
    b.shape('scr', o, 0, 3, 0); b.outline(name, o, 3)
    for (x0, y0), (x1, y1), w_, m in (((60, 52), (16, 60), 13, 'leaf'), ((62, 44), (58, -2), 13, 'leaf2'), ((58, 58), (40, 34), 11, 'leaf2'), ((60, -50), (20, -60), 11, 'leaf'), ((62, -44), (59, -10), 10, 'leaf'), ((-52, 58), (-14, 59), 11, 'leaf2')):
        leaf(m, b.at(s*x0, y0, 4), b.at(s*x1, y1, 9), b.n, w_*b.k, .22, 1, .15, .8, 8)
dewdrop(64, 'left', -1); dewdrop(296, 'right', 1)

# ------------------------------------------------------------ the radar flower
fl = board(180, 598, .985, 0, -10)
fl.lathe('stem', 0, 0, [(50, -40), (52, -6), (50, -2)], 32)
def ring_of(n, r0, lx, ly, w_, mat, z0, z1, off, bend, cup=.18):
    for i in range(n):
        a = (i + off) * TAU/n; c, s_ = math.cos(a), math.sin(a); r1 = 1/math.sqrt((c/lx)**2 + (s_/ly)**2); leaf(mat, fl.at(c*r0, s_*r0, z0), fl.at(c*r1, s_*r1, z1), fl.n, w_*fl.k, bend, 0, cup, .62, 9); tube('petalw' if mat == 'petal' else 'petal', [fl.at(c*(r0 + (r1-r0)*t), s_*(r0 + (r1-r0)*t), z0 + (z1-z0)*t + (r1-r0)*bend*2*t*(1-t) + 1.0) for t in (0, .2, .4, .6, .78)], .0019, 5, spline=False, scale=lambda t: 1 - .7*t)
ring_of(12, 40, 73, 88, 17, 'petal2', -8, 2, 0, .16); ring_of(12, 40, 64, 76, 15, 'petal', -3, 8, .5, .20)
fl.hoop('leafd', 0, 0, [(51, 2), (52.5, 7), (50, 10), (47, 9), (45.4, 2)], 48)
for i in range(28): a = i*TAU/28; fl.lathe('spore', math.cos(a)*50, math.sin(a)*50, [(1.9, 8), (1.9, 10.5), (0, 12)], 8)
fl.lathe('scr', 0, 0, [(46, 1), (46, 3), (0, 3)], 48); fl.outline('radar', [(math.cos(i*TAU/48)*45.5, math.sin(i*TAU/48)*45.5) for i in range(48)], 3)

# ------------------------------------------------------------ the desk: a slab of old wood with moss in its seams
desk = board(180, 735, .935, 0, -52)
def onto(a, b_, c, d): return desk.area(a, b_, c, d)
def at(px, py): return desk.hit(px, py)
x0, y0, w0, h0 = onto(-60, 688, 420, 840); desk.box('deep', x0, y0, w0, h0, -16, -8, 0)
for i, (a, b_) in enumerate(((-60, 20), (22, 100), (102, 180), (180, 258), (260, 344), (346, 420))): q = desk.area(a, 690, b_, 840); desk.shape('bark' if i % 2 else 'bark2', rounded(q[0], q[1], q[2], q[3], 6), -12, 0, 3, 2)
q, s_ = limb('bark', [(-30, 694, 1.0), (60, 686, 1.0), (122, 682, 1.0), (180, 684, 1.0), (238, 682, 1.0), (300, 686, 1.0), (390, 694, 1.0)], .020, .020, .015, seed=7); wind('stem', q, s_, 6, .004)
for i in range(70):
    px = R.choice((21, 101, 180, 259, 345)) + R.gauss(0, 3); py = R.uniform(692, 780)
    if px < 330: tuft(desk.at(*at(px, py), 0), desk.n, .007, 3)
# throttle: a stalk in a split of the wood with a bud on top
x, y, w, h = onto(34, 696, 80, 777); cx = x + w/2; desk.shape('bark', rounded(x, y, w, h, 20, 8), -2, 4, 3, 2); desk.shape('black', rounded(cx - 6, y + 9, 12, h - 16, 6), 3.4, 4.6, 0)
lo, hi = y + h - 18, y + 16; MARK['throttle'] = [proj(desk.at(cx, lo, 5)), proj(desk.at(cx, hi, 5))]
for i in range(6): yy = lo + (hi - lo)*i/5; MARK.setdefault('notches', []).append([proj(desk.at(cx + q_*15, yy, 6)) for q_ in (-1, 1)]); [desk.lathe('dewg' if LEVER and i <= 2 else 'leafd', cx + q_*15, yy, [(2.3, 3.6), (2.3, 5), (0, 6.2)], 8) for q_ in (-1, 1)]
first = made()
if LEVER:
    g = lo + (hi - lo)*.4 + 8; desk.tube('stem', [(cx, g + 4, 2), (cx - 2, g + 2, 14), (cx, g, 26)], 3.4, 10); M = desk.M @ Matrix.Translation(V((cx, g - 1, 24)))
    lathe('bud', M, [(0, 0), (8, 3), (11.5, 11), (9, 20), (3.5, 27), (0, 29)], 20)
    for i in range(6): a = i*TAU/6 + .3; leaf('leaf2', M @ V((math.cos(a)*3, math.sin(a)*3, 1)), M @ V((math.cos(a)*11.5, math.sin(a)*11.5, 15)), (M.to_3x3() @ V((math.cos(a), math.sin(a), .2))), 5*desk.k, .25, 1, .1, .8, 6)
MARK['lever'] = [first, made()]
# ARM: a ripe red berry pod. DRIFT: an orange one
def key(a_, b_, c, d, mat, name):
    x, y, w, h = onto(a_, b_, c, d); desk.shape('leafd', rounded(x - 5, y - 5, w + 10, h + 10, 20, 9), -2, 3, 2); desk.shape(mat, rounded(x, y, w, h, 17, 9), 2, 14, 6.5, 4); MARK.setdefault('caps', {})[name] = made(); desk.quad(name, x + 6, y + 6, w - 12, h - 12, 14)
    # the cap it hangs from: three teeth, a rib in each, and its stalk
    X = x + w; s = w/76.; F = lambda q, t: (X + q*s, y + h*t)
    desk.shape('leaf', [F(-7, .12), F(3, -.03), F(9, .12), F(12, .5), F(9, .88), F(3, 1.03), F(-7, .88), F(0, .69), F(-7, .5), F(0, .31)], 11, 18, 1.6, 2)
    for t in (.16, .5, .84): desk.tube('leaf2', [(*F(9, .5 + (t - .5)*.55), 18.6), (*F(-4.5, t), 18.4)], .9, 5, spline=False)
    desk.tube('stem', [(*F(9, .5), 16), (*F(15, .46), 17), (*F(24, .36), 12)], 3.2, 8)
key(264, 696, 340, 725, 'berry', 'arm'); key(264, 740, 340, 770, 'orange', 'drift')
# power: a pea pod; round it drops that are touched like buttons
x, y, w, h = onto(116, 692, 244, 710); desk.shape('leaf', [(x - 8, y + h*.5)] + [(x + w*t, y + h*.5 - h*.56*math.sin(math.pi*min(max(t*.94 + .03, 0), 1))**.55) for t in [i/12 for i in range(13)]] + [(x + w + 8, y + h*.5)] + [(x + w*t, y + h*.5 + h*.56*math.sin(math.pi*min(max(t*.94 + .03, 0), 1))**.55) for t in [1 - i/12 for i in range(13)]], 0, 6, 2); desk.shape('black', rounded(x + 6, y + h*.16, w - 12, h*.68, 7, 6), 5.4, 6.6, .4); desk.quad('bar', x + 7, y + h*.14, w - 14, h*.72, 6.6)
for i, (px, py, r, m) in enumerate(((126, 728, 9, 'dew'), (152, 733, 7.5, 'dewg'), (132, 756, 10, 'dewg'), (158, 758, 7, 'dew'), (234, 728, 9, 'dew'), (208, 733, 7.5, 'dewg'), (228, 756, 10, 'dewg'), (202, 758, 7, 'dew'), (180, 745, 9, 'dew'))):
    x, y = at(px, py); MARK.setdefault('dew', []).append((*proj(desk.at(x - r*.34, y - r*.34, 8)), r)); desk.lathe('stem', x, y, [(r + 2.4, 0), (r + 2.4, 3), (r, 4.6)], 20); desk.lathe(m, x, y, [(r, 2), (r*.94, 5), (r*.7, 7.6), (0, 9.4)], 20)
for px, py, hh, rr in ((16, 742, .030, .017), (8, 764, .024, .014), (353, 733, .020, .010)): shroom(desk.at(*at(px, py), 0), hh, rr, 'glowcap')

# ------------------------------------------------------------ outside: a green seed of a nose, two cream tusks
def nose(u, v):
    a = math.pi*u; y = 1.9 + 4.2*v; r = .78*math.sqrt(max(1 - v**2.4, 0)); return V((-math.cos(a)*r, y, -1.98 - .34*v + math.sin(a)*r*.72))
surf('leaf', nose, 24, 18)
for u in (.5, .33, .67, .2, .8): tube('vein', [nose(u + (.5 - u)*(i/17)**2*.55, i/17*.97) + V((0, 0, .004)) for i in range(18)], .016 if u == .5 else .010, 6, spline=False)
with sym(): tube('tusk', [(1.75, 2.6, -1.85), (1.95, 3.8, -1.72), (1.75, 5.2, -1.60), (1.25, 6.4, -1.42)], .17, 12, scale=lambda t: max(1 - t, .04)**.7)

# ------------------------------------------------------------ light: sun through leaves, violet from the pods
sun((.50, -.52, -.66), 'fff0c8', 3.4, 2.0)
area((0, .10, .44), (0, 1.1, -.3), 'd8ffc0', 3.2, .35); area((0, .34, .08), (0, .78, .68), 'd8f0b8', 1.5, .25)
area((0, 2.5, .9), (0, .9, -.4), '9ab4ff', 26, 1.7); area((0, .20, -.2), (0, 1.0, -.95), 'e8ffd0', 1.5, .35)
for px in (244, 284, 303): spot(P(px, 120, .84), 'c890ff', .05, .02); spot(P(360 - px, 120, .84), 'c890ff', .05, .02)
area(P(180, 560, .82), P(180, 640, 1.0), 'e0b0ff', .35, .10)
sky('3c5a6a', .30)
render(OUT, SS, SAMPLES)
