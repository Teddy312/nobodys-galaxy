"""Drift Clans. A ship put together from other ships: a welded pipe cage, sheets of every colour,
two old monitors, an army scope, warm bulbs and the things people bring from home."""
import sys
import kit
from kit import *
OUT, SS, SAMPLES, LEVER = arguments()
setup(350); R = random.Random(7)
W_ = dict(rough=.55, wear=.95, worn='c9bfae', grime=.45, grimec='2a1d12', scale=9, edge=.006)
stuff('orange', 'd9641c', **W_); stuff('teal', '1f7f7c', **W_); stuff('olive', '66702f', **W_); stuff('mustard', 'd3a02a', **W_); stuff('cream', 'd8ccb0', **W_); stuff('red', 'b02a1c', **W_)
stuff('steel', '6d6a66', .42, .6, .7, 'd8d2c6', .4, '3a2c20', 12, .005); stuff('dark', '24211f', .55, .3, .6, '77706a', .3, '0c0a09', 10, .005); stuff('rust', '7a3f1e', .7, .2, .5, 'c98a50', .5, '3a1c0c', 16, .005)
stuff('black', '0d0c0c', .5); stuff('rubber', '171615', .7); stuff('weld', 'a89a88', .35, .7); stuff('brass', 'c08c34', .35, .6); stuff('glassy', '081208', .15, coat=.6)
stuff('wood', '8a4f24', .5, 0, 0, grime=.4, grimec='4a2610', scale=22); stuff('cloth', '9c2f2a', .85); stuff('tape', 'e0b92c', .6); stuff('leaf', '4f9a3a', .5); stuff('leaf2', '7cc04a', .5); stuff('tin', 'c8c2b4', .3, .7); stuff('white', 'f2ead8', .6); stuff('bone', 'e6dabc', .5)
stuff('cable', 'c8541c', .6); stuff('cable2', '1d1d22', .6); stuff('cable3', '2f6f9a', .6)
stripes('hazard', 'e6b422', '171411', .030)
lamp('bulb', 'ffc66a', 9, 2.6); lamp('scr', '7cf07c', 2.0, .02); lamp('armkey', 'd8281c', .6, .62); lamp('driftkey', 'e8801c', .5, .78); lamp('led', '6cff7c', 3, 1.4); lamp('ledr', 'ff4a30', 3, 1.2); lamp('leda', 'ffb030', 3, 1.4)

def bend(pts, r=.10, n=7):
    """A pipe route: straight runs with a proper bend at each corner."""
    Q = [P(*p) for p in pts]; out = [Q[0]]
    for a, b, c in zip(Q, Q[1:], Q[2:]):
        u, v = (a - b), (c - b); k = min(r, u.length * .48, v.length * .48); p0, p1 = b + u.normalized() * k, b + v.normalized() * k
        out += [p0.lerp(b, i/n).lerp(b.lerp(p1, i/n), i/n) for i in range(n + 1)]
    return out + [Q[-1]]
def pipe(mat, pts, r, b=.10): Q = bend(pts, b); tube(mat, Q, r, 14, spline=False); return Q
def along(Q, t):
    L = [0]
    for a, b in zip(Q, Q[1:]): L.append(L[-1] + (b - a).length)
    s = t * L[-1]
    for i in range(len(Q) - 1):
        if L[i+1] >= s: f = (s - L[i]) / (L[i+1] - L[i]); return Q[i].lerp(Q[i+1], f), (Q[i+1] - Q[i]).normalized()
    return Q[-1], (Q[-1] - Q[-2]).normalized()
def cuff(mat, Q, t, w, r, n=14):
    p, d = along(Q, t); tube(mat, [p - d*w/2, p + d*w/2], r, n, spline=False)
def weld(p, a, b, r):
    """Two pipes meet: collars and a bead of weld."""
    for d in (a, b): d = V(d).normalized(); tube('steel', [p - d*r*1.6, p + d*r*1.6], r * 1.18, 14, spline=False); [tube('weld', [p + d*s_*r*1.6 - d*.0022, p + d*s_*r*1.6 + d*.0022], r * 1.28, 14, spline=False) for s_ in (-1, 1)]
def gusset(mat, p, a, b, k, n=(0, -1, 0)):
    """A plate welded into the corner at p between directions a and b."""
    a, b = V(a).normalized() * k, V(b).normalized() * k; prism(mat, [p, p + a, p + a*.62 + b*.20, p + a*.20 + b*.62, p + b], n, -.004, .010, .003)
    for t in (.42, ): q = p + (a + b) * t * .62; M = Matrix.Translation(q) @ (V(n)).to_track_quat('Z', 'Y').to_matrix().to_4x4(); lathe('steel', M, [(.008, .008), (.008, .014), (.005, .017)], 6, False)

# ------------------------------------------------------------ the cage
hoop = pipe('steel', [(-2, 640, .99), (7, 214, .90), (92, 36, .845), (268, 36, .845), (353, 214, .90), (362, 640, .99)], .0215, .13)
with sym():
    A = pipe('orange', [(262, 40, .86), (313, 520, 1.40)], .0195)
    for t, w, m, k in ((.14, .05, 'tape', 1.10), (.50, .035, 'cloth', 1.16), (.545, .02, 'cloth', 1.13), (.80, .06, 'steel', 1.12)): cuff(m, A, t, w, .0195 * k)
    V_ = pipe('steel', [(180, 106, .945), (250, 40, .855)], .0135)
    S_ = pipe('teal', [(295, 300, 1.14), (356, 408, .945)], .0150)
    p, d = along(A, .005); weld(P(263, 42, .858), P(313, 520, 1.40) - P(262, 40, .86), (1, 0, 0), .020)
    weld(P(295, 300, 1.14), P(313, 520, 1.40) - P(262, 40, .86), P(356, 408, .945) - P(295, 300, 1.14), .0185)
    weld(P(354.6, 404, .945), (0, .0, 1), P(356, 408, .945) - P(295, 300, 1.14), .020)
    gusset('mustard', P(270, 116, .945), (P(313, 520, 1.40) - P(262, 40, .86)), (-1, 0, 0), .070, (0, -1, .25))
bar = pipe('red', [(90, 107, .945), (270, 107, .945)], .0165)
for t, w, m, k in ((.30, .022, 'cloth', 1.15), (.335, .018, 'cloth', 1.2), (.70, .03, 'hazard', 1.1)): cuff(m, bar, t, w, .0165 * k)
weld(P(180, 107, .945), (1, 0, 0), (1, 0, 0), .0175)
with sym(): weld(P(269, 107, .945), (1, 0, 0), P(313, 520, 1.40) - P(262, 40, .86), .0185)

# ------------------------------------------------------------ the hull in the corners: sheets off other ships
def sheet(mat, pts, z=0.0, bolts=True, out=(0, -.7, -.7)):
    Q = [P(*p) for p in pts]; n = (Q[1] - Q[0]).cross(Q[2] - Q[0]).normalized(); n = n if n.dot(V(out)) > 0 else -n
    prism(mat, Q, n, z - .006, z, .0025); c = sum(Q, V()) / len(Q); M0 = n.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    if bolts:
        k = len(Q)
        for i in range(k):
            a, b = Q[i], Q[(i+1) % k]; m = max(1, int((b - a).length / .055))
            for j in range(m): q = a.lerp(b, (j + .5) / m); q = q + (c - q).normalized() * .011; lathe('steel', Matrix.Translation(q + n*z) @ M0, [(.0045, 0), (.0045, .002), (.0028, .0036)], 6, False)
    return n
back = [(-60, -150, .73), (420, -150, .73), (420, 260, .96), (366, 232, .94), (272, 20, .875), (88, 20, .875), (-6, 232, .94), (-60, 260, .96)]
add('dark', [P(*p) for p in back], [[0, 1, 4, 5], [1, 2, 3, 4], [0, 5, 6, 7]])
sheet('olive', [(-20, -20, .785), (62, -20, .80), (72, 36, .855), (40, 92, .875), (-20, 84, .84)]); sheet('teal', [(-20, 86, .842), (39, 95, .878), (3, 170, .905), (0, 250, .93), (-20, 250, .92)], .003)
sheet('cream', [(298, -20, .80), (380, -20, .785), (380, 62, .83), (326, 78, .875), (290, 34, .855)]); sheet('orange', [(326, 82, .878), (380, 66, .833), (380, 250, .92), (360, 250, .93), (357, 170, .905)], .003)
sheet('mustard', [(66, -20, .80), (150, -20, .805), (150, 22, .855), (74, 22, .855)], .004); sheet('red', [(153, -20, .805), (214, -20, .805), (214, 22, .855), (153, 22, .855)]); sheet('olive', [(217, -20, .805), (294, -20, .80), (286, 22, .855), (217, 22, .855)], .003)
# a second row further overhead, seen on tall phones
sheet('mustard', [(-20, -120, .735), (60, -120, .735), (60, -24, .795), (-20, -24, .785)], .002); sheet('teal', [(64, -120, .735), (148, -120, .735), (148, -24, .80), (64, -24, .80)]); sheet('cream', [(151, -120, .735), (213, -120, .735), (213, -24, .80), (151, -24, .80)], .003)
sheet('orange', [(216, -120, .735), (296, -120, .735), (296, -24, .80), (216, -24, .80)]); sheet('olive', [(300, -120, .735), (380, -120, .735), (380, -24, .785), (300, -24, .795)], .002)
# cables along the cage
tube('cable', [P(-4, 250, .88), P(20, 170, .865), P(52, 104, .855), P(84, 60, .838), P(120, 50, .835), P(150, 46, .835)], .0052, 8); tube('cable2', [P(-4, 262, .88), P(26, 176, .862), P(58, 108, .852), P(88, 66, .836), P(140, 54, .835), P(210, 56, .835), P(262, 60, .835), P(300, 102, .85), P(336, 180, .865), P(364, 262, .88)], .0062, 8)
tube('cable3', [P(364, 250, .875), P(330, 166, .862), P(296, 96, .848), P(262, 54, .833), P(232, 48, .833)], .0046, 8)

# a patch of sheet riveted over a crack in the top pane
sheet('teal', [(203, 50, .885), (243, 47, .868), (262, 66, .885), (258, 96, .93), (222, 93, .93)], .002, True, (0, -1, .1)) if False else None

# bulbs on a wire
def bulbs(pts, n, sag=0.0):
    Q = spl([P(*p) for p in pts], 12); tube('cable2', Q, .0022, 6, spline=False)
    for i in range(n):
        p, d = along(Q, (i + .5) / n); M = Matrix.Translation(p); lathe('dark', M, [(.0052, -.012), (.0052, .003), (.003, .005)], 10); lathe('bulb', M, [(.0045, -.011), (.0082, -.018), (.0082, -.025), (.0048, -.031), (0, -.032)], 12)
bulbs([(94, 112, .922), (116, 126, .92), (140, 118, .92), (160, 128, .92), (180, 118, .92), (200, 128, .92), (220, 118, .92), (244, 126, .92), (266, 112, .922)], 9)
with sym(): bulbs([(276, 122, .93), (287, 190, .99), (292, 240, 1.04), (303, 320, 1.13), (311, 392, 1.22), (318, 470, 1.32)], 5)

# what hangs from the bar: magpie feathers, and a nut with a key
def feather(px, py, d, L, a, mat):
    b = board(px, py, d, 0, 0, a); b.shape(mat, [(0, 0), (4.5, L*.2), (5.5, L*.55), (3, L*.86), (0, L), (-3, L*.86), (-5.5, L*.55), (-4.5, L*.2)], -.6, .6, .4); b.shape('white', [(0, L*.05), (3.6, L*.22), (3.8, L*.42), (-3.8, L*.42), (-3.6, L*.22)], .4, 1.0, .2); b.box('dark', -.4, -6, .9, L, .8, 1.6, 0)
tube('cable2', [P(112, 112, .935), P(111, 140, .93), P(112, 156, .93)], .0016, 6)
for y, m, r in ((138, 'red', 3.6), (145, 'brass', 2.8), (151, 'teal', 3.6)): board(112, y, .93).lathe(m, 0, 0, [(0, -r), (r*.8, -r*.6), (r, 0), (r*.8, r*.6), (0, r)], 12)
feather(110, 156, .93, 34, 12, 'cable2'); feather(115, 156, .925, 29, -14, 'cable2')
tube('cable2', [P(248, 112, .935), P(249, 138, .93), P(248, 150, .93)], .0016, 6)
b = board(248, 158, .93); b.hoop('brass', 0, 0, [(8.5, -2), (8.5, 2), (4.6, 2), (4.6, -2)], 6, False); b = board(248, 170, .925, 0, 0, 9); b.box('tin', -1.3, 0, 2.6, 20, -.7, .7, .3); b.box('tin', 0, 13, 5, 2.4, -.7, .7, .2); b.box('tin', 0, 17, 4, 2.4, -.7, .7, .2); b.hoop('tin', 0, -2, [(5, -.7), (5, .7), (2.4, .7), (2.4, -.7)], 16)

# ------------------------------------------------------------ the dash
deck = Patch(P(-60, 640, 1.06), P(420, 640, 1.06), P(330, 508, 1.52), P(30, 508, 1.52), (0, -.3, 1)); deck.box('dark', 0, 0, 1, 1, -.03, 0, 0)
edge = [(-30, 606, 1.16), (30, 566, 1.27), (80, 532, 1.40), (120, 519, 1.46), (180, 515, 1.47), (240, 519, 1.46), (280, 532, 1.40), (330, 566, 1.27), (390, 606, 1.16)]
tube('olive', [P(*p) for p in edge], .020, 12); 
for i, t in enumerate((.18, .34, .5, .66, .82)): cuff(('hazard', 'steel', 'hazard', 'steel', 'hazard')[i], spl([P(*p) for p in edge], 8), t, .05, .0215)
face = board(180, 610, 1.085); face.shape('dark', [(-220, 10), (-120, -40), (120, -40), (220, 10), (220, 120), (-220, 120)], -8, 0, 0)

def monitor(px, py, yaw, case, trim, name, flip):
    """An old tube monitor: a deep box that faces us, with vents on its lid and a thick rim round the glass."""
    b = board(px, py, 1.015, yaw, -6); w, h = 112, 108
    b.box(case, -w/2, -h/2, w, h, -56, 0, 3, 2); b.box(trim, -w/2 + 2, -h/2 + 2, w - 4, h - 4, -2, 2.4, 1.4, 2)
    b.shape(case, rounded(-w/2 + 4, -h/2 + 3, w - 8, h - 9, 9), 1, 6, 2.2, 2); b.shape('rubber', rounded(-50, -49, 100, 94, 12, 7), 5, 7.4, 1.2)
    o = rounded(-46, -46, 92, 88, 9, 7); b.shape('scr', o, 6.8, 7.8, 0); b.outline(name, o, 7.8)
    for i in range(7):                                                   # slots in the lid
        q = Patch(b.at(-w/2 + 16 + i*12, -h/2 - .2, -12), b.at(-w/2 + 22 + i*12, -h/2 - .2, -12), b.at(-w/2 + 22 + i*12, -h/2 - .2, -46), b.at(-w/2 + 16 + i*12, -h/2 - .2, -46), (0, 0, 1)); q.box('black', 0, 0, 1, 1, -.001, .001, 0)
    for x in (-w/2 + 6, w/2 - 6):
        for y in (-h/2 + 6, h/2 - 5): b.lathe('steel', x, y, [(3.2, 1), (3.2, 4), (2.0, 5.2)], 6, False); b.box('black', x - 2, y - .4, 4, .9, 5, 5.6, 0)
    for i, m in enumerate(('led', 'leda')): b.lathe(m, flip * (36 - i*7), h/2 - 5.5, [(1.9, 2), (1.9, 4), (0, 4.6)], 10)
    for i in (0, 1): b.lathe('black', -flip * (40 - i*10), h/2 - 5.5, [(3.4, 2), (3.0, 6), (0, 6.2)], 12)
    return b
mL = monitor(64, 629, 6, 'teal', 'steel', 'left', 1); mR = monitor(296, 629, -6, 'mustard', 'dark', 'right', -1)
# tape and a name label on the monitors, a photograph on the right one
mL.shape('tape', [(-54, -52), (-30, -54), (-29, -47), (-53, -45)], 2, 6.8, .3); mR.shape('tape', [(54, 46), (34, 52), (36, 45), (54, 39)], 2, 6.8, .3)

# the scope: army green, a rubber ring, grab handles
b = board(180, 598, .985, 0, -9)
b.lathe('olive', 0, 0, [(63, -58), (63, -6), (60, 0), (53, 1)], 8, False) if False else b.lathe('olive', 0, 0, [(60, -60), (60, -3), (58, 0), (50, 1)], 48)
b.hoop('steel', 0, 0, [(61.5, -8), (61.5, -3), (58, -1), (58, -8)], 48)
b.hoop('rubber', 0, 0, [(54, 0), (55.5, 6), (53, 12), (49, 12), (46, 7), (45.4, 0)], 48)
for i in range(24):
    a = i * TAU / 24; c, s_ = math.cos(a), math.sin(a)
    if i % 6 == 0: b.shape('mustard', [(c*57.6 - s_*2.4, s_*57.6 + c*2.4), (c*51 , s_*51), (c*57.6 + s_*2.4, s_*57.6 - c*2.4)], 9, 12.6, .2)
    else: b.box('rubber', c*54.5 - 1.6, s_*54.5 - 1.6, 3.2, 3.2, 4, 9, .6)
b.lathe('scr', 0, 0, [(46, 1), (46, 3), (0, 3)], 48); b.outline('radar', [(math.cos(i*TAU/48)*45.5, math.sin(i*TAU/48)*45.5) for i in range(48)], 3)
for i in range(8):
    a = (i + .5) * TAU / 8; b.lathe('steel', math.cos(a)*59, math.sin(a)*59, [(3, -3), (3, 1.6), (1.8, 3)], 6, False)
b.tube('steel', [(-26, -58, -14), (-26, -70, -14), (26, -70, -14), (26, -58, -14)], 2.8, 8, spline=False)

# a plant in a tin, a lamp on a bendy neck
pot = board(76, 560, 1.20, 0, -90)
pot.lathe('tin', 0, 0, [(15, 0), (15, 30), (13.6, 30), (13.2, 26), (0, 26)], 24); pot.lathe('red', 0, 0, [(15.3, 8), (15.3, 22)], 24, cap=False)
for i in range(3): pot.hoop('tin', 0, 0, [(15.8, 4 + i*11), (15.8, 5.4 + i*11), (15, 5.4 + i*11), (15, 4 + i*11)], 24)
for i in range(15):
    a = R.uniform(0, TAU); h_ = R.uniform(20, 46); r_ = R.uniform(7, 24); pts = [pot.at(0, 0, 26), pot.at(math.cos(a)*r_*.35, math.sin(a)*r_*.35, 26 + h_*.7), pot.at(math.cos(a)*r_, math.sin(a)*r_, 26 + h_)]
    Q = spl(pts, 5); sweep('leaf' if i % 3 else 'leaf2', Q, [(-.011, 0), (0, .002), (.011, 0), (0, -.002)], (0, -1, .6), scale=lambda t: max(.12, math.sin(math.pi * min(t * .9 + .08, 1)) ** .8))
# a carved magpie on the other monitor
bx = board(294, 567, 1.10, 0, -90); O_ = bx.at(0, 0, 0)
def blob(mat, c, r, n=14):
    M = Matrix.Translation(O_ + V(c)); lathe(mat, M @ Matrix.Diagonal((r[0], r[1], r[2], 1)), [(math.sin(math.pi*i/10), -math.cos(math.pi*i/10)) for i in range(11)], n)
blob('black', (.0, 0, .052), (.030, .036, .030)); blob('white', (-.010, -.016, .046), (.022, .025, .024)); blob('black', (-.026, -.006, .088), (.019, .019, .018)); blob('cable3', (.018, -.018, .056), (.020, .020, .015))
M = Matrix.Translation(O_ + V((-.042, -.010, .088))) @ V((-1, -.2, -.1)).to_track_quat('Z', 'Y').to_matrix().to_4x4(); lathe('tape', M, [(.006, 0), (0, .020)], 8)
blob('white', (-.032, -.022, .092), (.0042, .0042, .0042), 8)
prism('black', [O_ + V(p) for p in ((.022, 0, .066), (.082, .0, .098), (.088, .0, .086), (.030, 0, .046))], (0, -1, 0), -.006, .006, .002); prism('cable3', [O_ + V(p) for p in ((.030, 0, .064), (.078, .0, .091), (.080, .0, .086), (.034, 0, .056))], (0, -1, 0), .004, .008, .001)
for s_ in (-.008, .010): tube('brass', [O_ + V((s_, -.006, .026)), O_ + V((s_, -.006, 0))], .0022, 6, spline=False)
prism('wood', [O_ + V(p) for p in ((-.034, -.022, 0), (.034, -.022, 0), (.034, .022, 0), (-.034, .022, 0))], (0, 0, 1), -.004, .008, .002)

# ------------------------------------------------------------ the desk: three sheets that never belonged together
desk = board(180, 735, .935, 0, -52)
def onto(a, b_, c, d): return desk.area(a, b_, c, d)
def plate(mat, a, b_, c, d, z=0.0, n=(4, 3)):
    x, y, w, h = onto(a, b_, c, d); desk.box(mat, x, y, w, h, z - 6, z, 1.6, 2); q = desk.patch(x, y, w, h, z); q.bolts('steel', n[0], n[1], .0052, .016); return x, y, w, h
x0, y0, w0, h0 = onto(-60, 686, 420, 830); desk.box('dark', x0, y0, w0, h0, -14, -5, 0)
plate('orange', -40, 692, 103, 840, 0, (4, 3)); plate('olive', 105, 690, 254, 840, 2.5, (4, 3)); plate('teal', 256, 692, 400, 840, 0, (4, 3))
# throttle: a gear lever in a gate
x, y, w, h = onto(32, 697, 83, 776); desk.shape('steel', rounded(x, y, w, h, 6), 0, 3, 1.2); cx = x + w/2; desk.shape('black', rounded(cx - 5, y + 9, 10, h - 18, 5), 2.6, 3.6, 0)
for i in range(5): yy = y + 12 + i * (h - 24) / 4; desk.box('black', cx + 9, yy - .8, 9, 1.8, 2.8, 3.5, 0); desk.box('black', cx - 18, yy - .8, 9, 1.8, 2.8, 3.5, 0)
lo, hi = y + h - 14, y + 14; MARK['throttle'] = [proj(desk.at(cx, lo, 4)), proj(desk.at(cx, hi, 4))]
first = made()
if LEVER:
    g = lo + (hi - lo) * .4 + 10; desk.hoop('rubber', cx, g, [(12, 3), (10, 8), (7, 12), (4, 13), (4, 3)], 20); desk.tube('steel', [(cx, g, 6), (cx, g - 2, 34)], 3.0, 12, spline=False)
    desk.lathe('red', cx, g - 2, [(0, 30), (6, 31), (10.5, 35), (12, 41), (10.5, 47), (6, 51), (0, 52)], 24); desk.lathe('cream', cx, g - 2, [(5.6, 50.6), (4, 52.2), (0, 52.6)], 16)
MARK['lever'] = [first, made()]
# ARM and DRIFT: big buttons in a hazard frame
def key(a, b_, c, d, mat, name, frame, r):
    x, y, w, h = onto(a, b_, c, d); desk.shape(frame, rounded(x - 7, y - 7, w + 14, h + 14, r + 4), 0, 3, 1); desk.shape('black', rounded(x - 2, y - 2, w + 4, h + 4, r + 1), 2, 4.4, .6); desk.shape(mat, rounded(x, y, w, h, r, 7), 4, 14, 3.4, 3); MARK.setdefault('caps', {})[name] = made(); desk.quad(name, x + 4, y + 4, w - 8, h - 8, 14)
    for px in (x - 3.6, x + w + 3.6):
        for py in (y - 3.6, y + h + 3.6): desk.lathe('steel', px, py, [(2.4, 2), (2.4, 4), (1.4, 5)], 6, False)
key(264, 699, 340, 725, 'armkey', 'arm', 'hazard', 9); key(264, 743, 340, 771, 'driftkey', 'drift', 'steel', 5)
# the middle: a bar of light, a tape deck, switches
x, y, w, h = onto(118, 693, 242, 710); desk.shape('cream', rounded(x, y, w, h, 3), 2, 7, 1.2); desk.box('black', x + 4, y + 4, w - 8, h - 8, 6.5, 7.6, 0); desk.quad('bar', x + 4, y + 4, w - 8, h - 8, 7.6)
x, y, w, h = onto(112, 722, 184, 774); desk.box('cream', x, y, w, h, 2, 10, 1.6, 2); desk.box('black', x + 5, y + 5, w - 10, h * .60, 9, 10.6, .6); desk.quad('tape', x + 9, y + 8, w - 18, h * .60 - 6, 12)
desk.shape('mustard', rounded(x + 9, y + 8, w - 18, h * .60 - 6, 2), 9.5, 12, .6); desk.box('white', x + 13, y + 11, w - 26, h * .26, 11.5, 12.5, .2)
for s_ in (-1, 1): desk.lathe('black', x + w/2 + s_*w*.17, y + h*.44, [(4.6, 11.6), (4.6, 12.8), (0, 12.8)], 12); desk.lathe('white', x + w/2 + s_*w*.17, y + h*.44, [(2.2, 12.6), (2.2, 13.4), (0, 13.4)], 6)
for i, m in enumerate(('dark', 'dark', 'red', 'dark', 'dark')): desk.box(m, x + 5 + i*(w - 10)/5 + .6, y + h*.74, (w - 10)/5 - 1.4, h*.20, 9, 13, 1)
for i in range(4):
    for j in range(2):
        px = 200 + i*14; py = 731 + j*28; x, y = desk.hit(px, py); desk.lathe('steel', x, y, [(5.2, 2), (5.2, 4), (3.6, 5)], 6, False); up = -1 if (i*3 + j*2) % 5 < 3 else 1
        desk.tube('tin', [(x, y, 4), (x, y + up*5, 15)], 1.9, 8, spline=False); desk.lathe(('led', 'led', 'leda', 'ledr')[(i + j) % 4] if up < 0 else 'dark', x, y + 9.4, [(1.9, 2), (1.9, 3.6), (0, 4.2)], 8)

# a coiled lead from the scope to the desk, a lead on each side
def coil(a, b_, turns, r, mat, rr=.0028):
    a, b_ = V(a), V(b_); ax = (b_ - a).normalized(); u = ax.cross(V((0, 1, .2))).normalized(); v = ax.cross(u); N = turns * 10
    tube(mat, [a.lerp(b_, i/N) + V((0, 0, -.018 * math.sin(math.pi*i/N))) + (u*math.cos(TAU*i/10) + v*math.sin(TAU*i/10)) * r for i in range(N + 1)], rr, 6, spline=False)
coil(P(126, 672, .96), P(236, 676, .95), 16, .0075, 'cable2')
tube('cable', [P(4, 690, .95), P(12, 660, .96), P(6, 620, 1.0), P(-4, 590, 1.05)], .006, 8); tube('cable3', [P(356, 692, .95), P(348, 664, .96), P(354, 622, 1.0), P(364, 590, 1.05)], .006, 8)

# ------------------------------------------------------------ outside: a square orange nose with patches, a bar in front, pipe guns
def sec(y, hw, top, side): return [(-hw, y, side), (-hw, y, top - .16), (-hw*.80, y, top), (hw*.80, y, top), (hw, y, top - .16), (hw, y, side)]
rg = [sec(1.75, .62, -.93, -1.5), sec(2.35, .60, -1.03, -1.5), sec(3.0, .56, -1.16, -1.6), sec(3.55, .50, -1.30, -1.7), sec(3.75, .44, -1.44, -1.7)]; cols = [['orange', 'orange', 'orange', 'orange', 'orange'], ['orange', 'dark', 'orange', 'teal', 'orange'], ['orange', 'orange', 'orange', 'orange', 'orange'], ['dark', 'dark', 'dark', 'dark', 'dark']]
for a, c, cc in zip(rg, rg[1:], cols):
    for i in range(5): q = Patch(a[i], a[i+1], c[i+1], c[i], (0, 0, 1)); q.box(cc[i], .012, .012, .988, .988, -.03, 0, .012); q.bolts('steel', 4 if i == 2 else 2, 3, .012, .045)
q = Patch(rg[1][2], rg[1][3], rg[2][3], rg[2][2], (0, 0, 1)); q.box('cream', .08, .12, .46, .86, -.01, .016, .008); q.sub(.08, .12, .46, .86, .016).bolts('steel', 3, 3, .011, .04); q.box('dark', .60, .18, .88, .80, -.01, .030, .010); q.sub(.60, .18, .88, .80, .030).slats('steel', 'black', 4, 0, .016)
q = Patch(rg[2][2], rg[2][3], rg[3][3], rg[3][2], (0, 0, 1)); q.box('hazard', .0, .72, 1, .97, -.01, .010, .004)
tube('steel', [(-.46, 3.5, -1.36), (-.46, 3.9, -1.20), (.46, 3.9, -1.20), (.46, 3.5, -1.36)], .032, 10, spline=False); tube('steel', [(.52, 2.9, -1.14), (.53, 3.0, -.62)], .010, 6, spline=False); tube('red', [(.53, 3.0, -.66), (.531, 3.01, -.60)], .024, 8, spline=False)
with sym():                                             # guns made of pipe, clamped together in pairs
    for dx, dz, r in ((0, 0, .070), (.17, -.07, .055)):
        g0, g1 = V((1.50 + dx, 2.4, -1.66 + dz)), V((1.10 + dx, 6.0, -1.96 + dz)); gd = (g1 - g0).normalized(); tube('steel', [g0, g1], r, 12, spline=False); tube('dark', [g1 - gd*.5, g1], r*1.5, 12, spline=False); tube('rust', [g0.lerp(g1, .2), g0.lerp(g1, .5)], r*1.3, 12, spline=False)
    q = V((1.38, 3.6, -1.80)); tube('mustard', [q + V((-.0, 0, 0)), q + V((0, .22, -.02))], .19, 8, spline=False, smooth=False)

# ------------------------------------------------------------ light: warm bulbs, a low sun
sun((.55, -.55, -.58), 'ffe2b4', 3.6, 1.5)
area((0, .12, .42), (0, 1.05, -.35), 'ffcf90', 3.0, .35); area((0, .32, .12), (0, .80, .70), 'ffcf98', 1.3, .2)
area((0, 2.4, 1.0), (0, .9, -.5), '7f9fd8', 22, 1.6); area((0, .22, -.2), (0, 1.0, -.95), 'ffd8a8', 1.3, .35)
for px in (64, 296): area(P(px, 628, .90), P(px, 720, .80), '78f080', .35, .09)
sky('3a4668', .22)
render(OUT, SS, SAMPLES)
