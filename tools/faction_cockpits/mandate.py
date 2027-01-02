"""Solar Mandate. An armoured warship: thick ivory plate round a six sided window, brass edges,
crimson leather, and a sun for a radar."""
import sys
import kit
from kit import *
OUT, SS, SAMPLES, LEVER = arguments()
setup(350)

stuff('ivory', 'e8e0cc', .38, 0, .8, 'fffaf0', .22, '9c8f76', 6, .006)
stuff('ivory2', 'a39b8c', .46, 0, .6, 'f4ecdc', .35, '5e564c', 8, .005)
stuff('iron', '25242c', .40, .6, .6, '8c8a90', .3, '121118', 12, .004)
stuff('black', '0e0d12', .5, .1, .3, '4a4650', 0)
stuff('brass', 'd09a3a', .30, .55, .6, 'ffe9ae', .25, '5a3a10', 20, .003)
stuff('brassdk', '8a6428', .36, .55, .6, 'eccb84', .3, '2a1a08', 20, .003)
stuff('crimson', '86121e', .42, 0, .35, 'd8584c', .30, '3a060e', 9, .004, coat=.25)
stuff('leather', '7c1020', .46, 0, 0, 'c84a48', .12, '4a0814', 9, .01, spec=.6)
stuff('cream', 'efe6cf', .5); stuff('enamel', 'b4182a', .35, coat=.4)
lamp('warm', 'ffd49a', 7, 2.0); lamp('amber', 'ff9a2c', 7, 1.7); lamp('red', 'ff3a28', 5, 1.2); lamp('dim', '4a2410', .4, .3); lamp('slot', 'ffb04c', 9, 2.1)
lamp('armkey', 'd42218', .2, .62); lamp('driftkey', 'e87e14', .3, .80)
lamp('scr', 'ffb050', 1.6, .02); lamp('ray', 'ffb23e', 1.6, 1.15); lamp('ray2', 'f08a22', 1.0, .70)

# ------------------------------------------------------------ the window frame
IL, IS, IT = (279, 488, 1.34), (320, 208, .98), (236, 100, .86)      # inner edge: low, shoulder, top
OL, OS, OT = (309, 499, 1.29), (353, 190, .93), (253, 62, .79)      # outer edge
def p3(t): return P(*t)
def mirr(t): return (360 - t[0], t[1], t[2])

def armour(q, cuts, depth=.13, lampat=()):
    """One armoured member: iron core, brass lip on the window side, ivory plates, a crimson line."""
    q.box('iron', 0, 0, 1, 1, -depth, .004, .003)
    def U(px): return px * .00272 / q.w          # picture pixels to u, near enough
    q.box('brass', -.01, 0, U(3.0), 1, -depth - .004, .018, .0035)
    for (v0, v1) in zip(cuts, cuts[1:]):
        g = .0026 / q.h; u0, u1 = U(4.4), 1 - U(8)
        q.box('ivory', u0, v0 + g, u1, v1 - g, 0, .028, .0065)
        r = q.sub(u0, v0 + g, u1, v1 - g, .028)
        r.box('brassdk', .27, .15, .69, .85, -.003, .0045, .002); r.box('black', .34, .175, .62, .825, .003, .0052, 0)
        r.box('slot' if lampat else 'black', .40, .20, .56, .80, .004, .0066, .001)
        for v in (.06, .94):
            for u in (.15, .85): r.bolt('brassdk', u, v, .0045)
    q.box('crimson', 1 - U(7), 0, 1 - U(2.6), 1, 0, .016, .002)
    q.box('brass', 1 - U(2.4), 0, 1, 1, -.02, .022, .002)

with sym():
    pillar = Patch(p3(IL), p3(OL), p3(OS), p3(IS)); armour(pillar, [0, .27, .55, .80, 1], .13, (.135, .41, .675))
    should = Patch(p3(IS), p3(OS), p3(OT), p3(IT)); armour(should, [0, .5, 1], .11, (1,))
    for c, r, rr in ((((IS[0]+OS[0])/2, (IS[1]+OS[1])/2, .94), 16, 10), (((IT[0]+OT[0])/2, (IT[1]+OT[1])/2, .81), 14, 9), (((IL[0]+OL[0])/2, (IL[1]+OL[1])/2 - 1, 1.285), 15, 9)):
        b = board(*c, 0, 0); b.lathe('brassdk', 0, 0, [(r, -14), (r, 3), (r - 2, 5.5), (rr + 1, 5.5)], 8, False)
        b.lathe('ivory', 0, 0, [(rr + 1, 4), (rr + 1, 8), (rr - 1.5, 9.5)], 8, False); b.lathe('crimson', 0, 0, [(rr - 3, 9), (rr - 3, 11), (rr - 4.5, 11.8)], 8, False)
head = Patch(p3(mirr(IT)), p3(IT), p3(OT), p3(mirr(OT)))
head.box('iron', 0, 0, 1, 1, -.05, .004, .003)
head.box('brass', 0, 0, 1, .09, -.05, .018, .003)
for a, b in ((.0, .33), (.67, 1)): head.box('ivory', a + .01, .13, b - .01, .95, 0, .026, .006); head.sub(a + .01, .12, b - .01, .95, .026).bolts('brassdk', 2, 2, .0042, .012)
# the sill under the glass
sill = Patch(P(360-279, 502, 1.36), P(279, 502, 1.36), P(279, 487, 1.36), P(360-279, 487, 1.36))
sill.box('brass', 0, .72, 1, 1, -.06, .016, .003); sill.box('ivory', 0, 0, 1, .68, -.06, .012, .004)
for i in range(7): sill.bolt('brassdk', .08 + i * .14, .34, .004, .012)

# ------------------------------------------------------------ the sun over the window, and the roof it shines on
TILT = 31
roof = board(180, 60, .80, 0, TILT)
def ray(a, far): t = math.radians(a); return (math.cos(t) * far, math.sin(t) * far)
def clip(pts, p, q, gap=0.0):
    """Keeps what lies to the left of the line p->q (seen with y down: above it, going right)."""
    nx, ny = (q[1] - p[1]), -(q[0] - p[0]); L_ = math.hypot(nx, ny); nx /= L_; ny /= L_
    f = lambda t: (t[0] - p[0]) * nx + (t[1] - p[1]) * ny - gap; out = []
    for i, c in enumerate(pts):
        d = pts[(i + 1) % len(pts)]; fc, fd = f(c), f(d)
        if fc >= 0: out.append(c)
        if (fc >= 0) != (fd >= 0): t = fc / (fc - fd); out.append((c[0] + (d[0] - c[0]) * t, c[1] + (d[1] - c[1]) * t))
    return out
e0, e1 = roof.hit(OT[0] + 2, OT[1] - 1), roof.hit(OS[0] + 4, OS[1] + 1)          # where the frame's outer edge lies on the roof
h0 = roof.hit(0, 62)[1]
roof.shape('iron', [(-420, e1[1] + 22), (-420, -300), (420, -300), (420, e1[1] + 22), (e1[0], e1[1] + 22), (e0[0], h0 + 4), (-e0[0], h0 + 4), (-e1[0], e1[1] + 22)], -16, -8, 0)
roof.shape('crimson', [(-78, h0 + 6), (-96, h0 - 34), (96, h0 - 34), (78, h0 + 6)], -9, -5, 1); roof.box('brass', -84, h0 - 2, 168, 3.4, -6, 1, .8)
A_ = [-90, -64, -40, -18, 4, 25, 47]
with sym():
    for k in range(len(A_) - 1):
        a0, a1 = A_[k], A_[k+1]
        for j, (n0, n1) in enumerate(((38, 88), (92, 158), (162, 260), (264, 420))):
            g0, g1 = math.degrees(3.0 / n0), math.degrees(3.0 / n1); N = 4
            pts = [ray(a0 + g0 + (a1 - a0 - 2*g0) * i / N, n0) for i in range(N + 1)] + [ray(a1 - g1 - (a1 - a0 - 2*g1) * i / N, n1) for i in range(N + 1)]
            if a0 < 0: pts = clip(pts, (-400, h0 - 1), (400, h0 - 1), 1.5)
            if a1 > 0: pts = clip(pts, e0, e1, 3.5)
            if len(pts) < 3: continue
            roof.shape('ivory' if (j + k) % 2 == 0 else 'ivory2', pts, -9, 0, 1.7)
            mx, my = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
            for x, y in ((pts[0], pts[N], pts[N+1], pts[-1]) if len(pts) == 2*N + 2 else ()):
                dx, dy = mx - x, my - y; L_ = math.hypot(dx, dy) + 1e-6
                if L_ > 16: roof.lathe('brassdk', x + dx/L_*7, y + dy/L_*7, [(2.0, -1), (2.0, 1.3), (1.1, 2.2)], 6, False)
            if j == 1 and k in (1, 3): roof.lathe('brassdk', mx, my, [(9, -1), (9, 1), (7, 2.6)], 8, False); roof.lathe('warm', mx, my, [(5.6, 1), (5.6, 3), (3.6, 4)], 8, False)
            if j == 1 and k in (0, 2): roof.shape('iron', rounded(mx - 13, my - 9, 26, 18, 3), -1, 1.4, .6); [roof.box('brassdk', mx - 10, my - 6 + i * 4.4, 20, 2, 1, 2.6, .4) for i in range(3)]
for a in A_[:-1]:
    for m in (1, -1):
        if a == -90 and m < 0: continue
        (x0, y0), (x1, y1) = ray(a, 32), ray(a, 420)
        if a > 0: (x0, y0) = ray(a, 32 + 0) if a < 0 else ray(a, {4: 84, 25: 118}.get(a, 90))
        roof.tube('brass', [(m*x0, y0, .6), (m*x1, y1, .6)], 2.2, 8, spline=False)
b = board(180, 62, .762, 0, 37)
b.lathe('brassdk', 0, 0, [(34, -14), (34, 0), (31, 3), (27, 3)], 48); b.lathe('crimson', 0, 0, [(27.4, 1), (27.4, 2.2)], 48)
b.hoop('brass', 0, 0, [(33, 1), (33, 3.6), (31, 5), (28, 4), (28, 1)])
for i in range(16):
    a = i * TAU / 16; c, s_ = math.cos(a), math.sin(a); r0, r1, hw = 12, (27 if i % 2 == 0 else 20), 3.4
    b.shape('brass', [(c*r0 - s_*hw, s_*r0 + c*hw), (c*r1, s_*r1), (c*r0 + s_*hw, s_*r0 - c*hw)], 2, 5, .8)
b.lathe('brass', 0, 0, [(13.5, 2), (13.5, 5), (11.5, 7)], 32); b.lathe('warm', 0, 0, [(9.6, 6), (9.6, 7), (6.5, 8), (0, 8.6)], 24)
# the roof rests on a beam that runs back past our shoulders
with sym():
    q = Patch(P(352, 200, .935), P(430, 216, .78), P(430, 186, .78), P(352, 184, .935)); q.box('iron', 0, 0, 1, 1, -.05, 0, .004); q.box('ivory', .1, .1, 1, .9, 0, .014, .005)

# ------------------------------------------------------------ sides: the rail under the side windows
with sym():
    rail = Patch(P(302, 516, 1.28), P(404, 616, .84), P(404, 566, .84), P(302, 496, 1.28))
    rail.box('iron', 0, -.4, 1, 1, -.10, 0, .004)
    for a, c in ((.0, .33), (.34, .66), (.67, 1)): rail.box('ivory', a + .004, .12, c - .004, .84, 0, .018, .006); rail.sub(a, .12, c, .84, .018).bolts('brassdk', 2, 1, .0045, .014)
    rail.box('leather', 0, .87, 1, 1.0, -.06, .020, .006); rail.box('brass', 0, .84, 1, .88, -.06, .024, .002)
    wall = Patch(P(306, 560, 1.20), P(404, 690, .84), P(404, 618, .84), P(302, 520, 1.28)); wall.box('crimson', -.1, 0, 1, 1, -.05, -.004, .004)

# ------------------------------------------------------------ the deck and the leather hood
ARC = [(-20, 590), (22, 563), (66, 541), (112, 525), (150, 518), (180, 516.5), (210, 518), (248, 525), (294, 541), (338, 563), (380, 590)]
hood = spl([P(x, y, 1.085) for x, y in ARC], 8)
def deckf(u, v):
    a = P(40 + 280 * u, 503, 1.34) if True else None; k = u * (len(hood) - 1); i = min(int(k), len(hood) - 2); h = hood[i].lerp(hood[i+1], k - i)
    return a.lerp(h, v) + V((0, 0, -.006))
surf('iron', deckf, 24, 4, smooth=False)
tube('leather', [P(x, y, 1.085) for x, y in ARC], .0245, 14)
tube('brass', [P(x, y + 9.4, 1.060) for x, y in ARC], .0042, 8)
for i in range(3, len(hood) - 2, 5):
    d_ = (hood[i+1] - hood[i-1]).normalized(); sweep('brassdk', [hood[i] - d_*.0022, hood[i] + d_*.0022], [(math.cos(TAU*j/14) * .0262, math.sin(TAU*j/14) * .0262) for j in range(14)])
# the board under it
face = board(180, 600, 1.065)
arc2 = [(x - 180, y - 600 + 8) for x, y in ARC]
face.shape('iron', arc2 + [(210, 130), (-210, 130)], -8, 0, .5)
FAN = [-90, -66, -44, -24, -6, 10, 26, 44, 66, 90]
O_ = (0, -8)
def under_hood(pts):
    out = pts
    for (x0, y0), (x1, y1) in zip(arc2[2:8], arc2[3:9]):
        out = clip(out, (x1, y1), (x0, y0), 7) if out else out
    return out
with sym():
    for k in range(len(FAN) - 1):
        a0, a1 = FAN[k], FAN[k+1]
        for j, (n0, n1) in enumerate(((70, 112), (115, 230))):
            g0, g1 = math.degrees(2.2 / n0), math.degrees(2.2 / n1); N = 3
            pts = [(O_[0] + ray(a0 + g0 + (a1-a0-2*g0)*i/N, n0)[0], O_[1] + ray(a0 + g0 + (a1-a0-2*g0)*i/N, n0)[1]) for i in range(N+1)] + [(O_[0] + ray(a1 - g1 - (a1-a0-2*g1)*i/N, n1)[0], O_[1] + ray(a1 - g1 - (a1-a0-2*g1)*i/N, n1)[1]) for i in range(N+1)]
            if a0 < 0: pts = under_hood(pts)
            if len(pts) < 3 or sum(1 for p in pts) < 3: continue
            face.shape('crimson' if (k + j) % 2 else 'ivory', pts, -1, 2.4, .9)
    for a in FAN[1:-1]:
        far = 230
        if a < 20:
            for q in range(70, 230):
                x_, y_ = ray(a, q)
                if y_ + O_[1] < np.interp(x_, [p[0] for p in arc2], [p[1] for p in arc2]) + 7: far = q; break
        (x0, y0), (x1, y1) = ray(a, 66), ray(a, far); face.tube('brass', [(x0 + O_[0], y0 + O_[1], 1.6), (x1 + O_[0], y1 + O_[1], 1.6)], 1.5, 8, spline=False)
    # small lamps beside the sun, under the hood
    for i, m in enumerate(('amber', 'amber', 'red', 'dim')):
        x, y = 78 + i * 15, -47 + i * 5.2 + (i * i) * .55
        face.shape('brassdk', rounded(x - 5.5, y - 5, 11, 10, 2), 2, 5, .8); face.box(m, x - 3.4, y - 3, 6.8, 6, 4, 6, .8)

def screen(px, py, w, h, name):
    b = board(px, py, 1.02); e = 7
    b.shape('black', rounded(-e-2, -e-2, w + 2*e + 4, h + 2*e + 4, 6), -14, 4, 1.2)
    for x, y, ww, hh in ((-e, -e, w + 2*e, e - 1), (-e, h + 1, w + 2*e, e - 1), (-e, -1, e - 1, h + 2), (w + 1, -1, e - 1, h + 2)): b.box('ivory', x, y, ww, hh, 2, 9, 1.8)
    for x, y, sx, sy in ((-e - 1, -e - 1, 1, 1), (w + e + 1, -e - 1, -1, 1), (-e - 1, h + e + 1, 1, -1), (w + e + 1, h + e + 1, -1, -1)):
        b.shape('brass', [(x, y), (x + 22*sx, y), (x + 17*sx, y + 7*sy), (x + 7*sx, y + 7*sy), (x + 7*sx, y + 17*sy), (x, y + 22*sy)], 4, 11, 1.2)
        b.lathe('brassdk', x + 4.5*sx, y + 4.5*sy, [(2.2, 10), (2.2, 12), (1.2, 13)], 6, False)
    b.box('scr', 0, 0, w, h, -2, 1.5, 0); b.quad(name, 0, 0, w, h, 1.5)
screen(18, 584, 92, 88, 'left'); screen(250, 584, 92, 88, 'right')

# the radar: a gold sun on red enamel
b = board(180, 592, .99)
b.lathe('brassdk', 0, 0, [(68, -24), (68, 4), (66.5, 6), (64, 6)], 72)
b.lathe('enamel', 0, 0, [(64.5, 2), (64.5, 5), (40, 5)], 72)
b.hoop('brass', 0, 0, [(67, 4), (67, 7.6), (65.6, 8.6), (64.2, 7.6), (64.2, 4)], 72)
for i in range(24):
    a = i * TAU / 24 + TAU / 48; c, s_ = math.cos(a), math.sin(a); r1, hw = ((63.4, 5.0) if i % 2 == 0 else (59, 3.6))
    b.shape('ray' if i % 2 == 0 else 'ray2', [(c*50 - s_*hw, s_*50 + c*hw), (c*r1, s_*r1), (c*50 + s_*hw, s_*50 - c*hw)], 5, 6.6, .4)
b.hoop('brass', 0, 0, [(52, 4), (52, 8), (50.5, 9.6), (48, 9.6), (46.4, 7), (45.6, 1)], 72)
b.lathe('scr', 0, 0, [(46, 1), (46, 2), (0, 2)], 48); b.outline('radar', [(math.cos(i*TAU/48)*45.5, math.sin(i*TAU/48)*45.5) for i in range(48)], 2)

# ------------------------------------------------------------ the lower desk, sloping towards us
desk = board(180, 735, .935, 0, -52)
x0, y0, w0, h0 = desk.area(-60, 684, 420, 830)
desk.box('iron', x0, y0, w0, h0, -12, -2, .6); desk.box('brass', x0, y0 - 1, w0, 3.6, -12, 3, .8)
for a_, b_ in ((-60, 15), (17, 103), (105, 255), (257, 343), (345, 420)):
    q = desk.area(a_, 689, b_, 830); desk.shape('ivory2' if a_ in (105,) else 'leather', rounded(q[0], q[1], q[2], q[3], 4), -3, 0, 1.4)
def onto(px0, py0, px1, py1, z=0.0): return desk.area(px0, py0, px1, py1, z)
def plate(px0, py0, px1, py1, rim='brass', base='iron', r=5, z=0):
    x, y, w, h = onto(px0, py0, px1, py1); desk.shape(rim, rounded(x, y, w, h, r), z, z + 4, 1.2); desk.shape(base, rounded(x + 3, y + 3, w - 6, h - 6, r - 2), z + 3, z + 5, .8); return x, y, w, h
# throttle quadrant
x, y, w, h = plate(26, 688, 88, 777)
cx, cy = x + w/2, y + h/2
desk.box('black', cx - 6, y + 7, 12, h - 14, 4, 5.6, 0)
for i in range(9):
    yy = y + 9 + i * (h - 20) / 8; L_ = 11 if i % 4 == 0 else 7
    for s_ in (-1, 1): desk.box('brass' if i % 4 else 'cream', cx + s_ * 15 - L_/2, yy, L_, 2, 4.6, 6, .3)
def handle(t):
    yy = (y + h - 14) + (26 - h) * t; g = yy + 9
    desk.shape('brassdk', rounded(cx - 9, g - 5, 18, 12, 3), 5, 8, 1)
    desk.tube('brass', [(cx, g, 6), (cx, g - 3, 26)], 3.4, 10, spline=False)
    desk.tube('leather', [(cx - 15, g - 3, 29), (cx + 15, g - 3, 29)], 7.0, 14, spline=False)
    for s_ in (-1, 1): desk.tube('brass', [(cx + s_*14, g - 3, 29), (cx + s_*19, g - 3, 29)], 7.9, 14, spline=False)
    for s_ in (-7, 0, 7): desk.tube('brassdk', [(cx + s_ - .8, g - 3, 29), (cx + s_ + .8, g - 3, 29)], 7.5, 14, spline=False)
first = made()
if LEVER: handle(.4)
MARK['lever'] = [first, made()]
MARK['throttle'] = [proj(desk.at(cx, y + h - 14, 6)), proj(desk.at(cx, y + 12, 6))]
# ARM and DRIFT
def key(px0, py0, px1, py1, mat, name):
    x, y, w, h = onto(px0, py0, px1, py1); desk.shape('iron', rounded(x - 8, y - 7, w + 16, h + 14, 5), 0, 2, 1); desk.shape('brass', rounded(x - 6, y - 5, w + 12, h + 10, 4), 1, 6, 1.8)
    desk.box('black', x - 1, y - 1, w + 2, h + 2, 5, 6.4, 0); desk.box(mat, x, y, w, h, 5, 13, 3, 2); MARK.setdefault('caps', {})[name] = made(); desk.quad(name, x + 3, y + 3, w - 6, h - 6, 13)
key(262, 694, 340, 723, 'armkey', 'arm'); key(262, 740, 340, 770, 'driftkey', 'drift')
# power strip under the sun, three brass dials and the name of the ship
x, y, w, h = plate(118, 688, 242, 707, r=4); desk.box('black', x + 5, y + 5, w - 10, h - 10, 4.5, 5.6, 0); desk.quad('bar', x + 5, y + 5, w - 10, h - 10, 5.6)
for i, px in enumerate((139, 180, 221)):
    x, y = desk.hit(px, 733); r = 18
    desk.lathe('iron', x, y, [(r + 2, 0), (r + 2, 2), (r, 3)], 32); desk.hoop('brass', x, y, [(r, 1), (r, 6), (r - 1.5, 8), (r - 3.5, 8), (r - 4.5, 4)], 32); desk.lathe('cream', x, y, [(r - 4, 4), (r - 4, 4.6), (0, 4.6)], 32)
    for k in range(9):
        a = math.radians(-215 + k * 31); desk.box('black', x + math.cos(a)*(r-6.6) - .8, y + math.sin(a)*(r-6.6) - .8, 1.7, 1.7, 4.5, 5.2, 0)
    a = math.radians((-130, -60, -165)[i]); c, s_ = math.cos(a), math.sin(a); desk.shape('crimson', [(x - s_*1.4, y + c*1.4), (x + c*(r-6.5), y + s_*(r-6.5)), (x + s_*1.4, y - c*1.4), (x - c*3, y - s_*3)], 5, 6.4, 0); desk.lathe('brassdk', x, y, [(2.6, 5), (2.6, 7.4), (1, 8)], 10)
x, y, w, h = onto(124, 757, 236, 772); desk.shape('brass', rounded(x, y, w, h, 3), 0, 3, 1); desk.quad('plate', x, y, w, h, 3)
for px in (106, 254):
    for py in (694, 772): x, y = desk.hit(px, py); desk.lathe('brassdk', x, y, [(2.6, 0), (2.6, 2), (1.4, 3)], 6, False)

# ------------------------------------------------------------ outside: the long nose and the two guns
rings = []
for y, hw, top, side in ((1.75, .66, -.84, -1.35), (2.7, .58, -1.02, -1.50), (3.8, .46, -1.24, -1.64), (5.0, .33, -1.48, -1.78), (6.2, .20, -1.73, -1.92)):
    rings.append([(-hw, y, side), (-hw*.55, y, top - .07), (0, y, top), (hw*.55, y, top - .07), (hw, y, side)])
for a, c in zip(rings, rings[1:]):
    for i in range(4):
        q = Patch(a[i], a[i+1], c[i+1], c[i], (0, 0, 1)); q.box('ivory' if i in (1, 2) else 'crimson', .006, .006, .994, .994, -.03, 0, .008)
a = rings[-1]; tip = (0, 8.4, -2.18)
for i in range(4): add('brass', [a[i], a[i+1], tip], [[0, 1, 2]])
with sym():                                             # the guns: ivory jackets, brass mouths
    g0, g1 = V((1.62, 2.4, -1.62)), V((1.22, 6.6, -2.02)); gd = (g1 - g0).normalized()
    tube('iron', [g0, g1], .075, 12, spline=False); tube('ivory', [g0, g0.lerp(g1, .58)], .135, 8, spline=False, smooth=False)
    for t in (.50, .30, .12): q = g0.lerp(g1, t); tube('crimson', [q - gd*.05, q + gd*.05], .142, 8, spline=False, smooth=False)
    tube('brass', [g1 - gd*.34, g1], .115, 10, spline=False, scale=lambda t: .8 + .5*t); tube('black', [g1, g1 + gd*.01], .085, 10, spline=False)

# ------------------------------------------------------------ light
sun((.42, -.62, -.62), 'fff4e4', 3.6, 1.5)                               # the star outside, ahead and to the left
area((0, .10, .46), (0, 1.1, -.25), 'fff0da', 3.6, .35)                    # the lamp over our heads
area((0, .42, .16), (0, .80, .62), 'ffdcae', 1.0, .12)                      # and its bounce on the roof
area((0, 2.6, .9), (0, .9, -.5), '86a8ff', 30, 1.6)                       # starlight through the glass
area((0, .22, -.25), (0, 1.0, -.95), 'ffe0bc', 1.5, .35)
sky('46588c', .22)
render(OUT, SS, SAMPLES)
