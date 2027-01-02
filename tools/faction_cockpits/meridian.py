"""Meridian Combine. A company ship: one glass bubble on slim white ribs, a single moulded white
dash, a curved band of black glass and a radar that floats as light."""
import sys
import kit
from kit import *
OUT, SS, SAMPLES, LEVER = arguments()
setup(350)
stuff('white', 'e9eef4', .30, coat=.5); stuff('white2', 'cfd8e4', .38, coat=.3); stuff('grey', '8f9db2', .45)
stuff('blue', '1f46b8', .42, coat=.2); stuff('navy', '122a72', .5); stuff('pad', '2450c4', .55, sheen=.3)
stuff('black', '05070c', .12, coat=.6); stuff('glass', '04060d', .30, spec=.25); stuff('rubber', '11151f', .6); stuff('chrome', 'c8d2de', .16, 1.0)
stuff('gold', 'e8b64a', .25, .8); stuff('pink', 'ff4f9e', .45, coat=.3)
lamp('cyan', '5fd8ff', 5, 1.7); lamp('soft', 'bff0ff', 4, 1.6); lamp('scr', '58c8ff', 1.2, .02); lamp('lens', 'd8f8ff', 8, 2.4)
lamp('armkey', 'f02c34', .8, .85); lamp('driftkey', 'ff9422', .8, .95); lamp('ad', 'ff5ab0', 1.5, .02)

def t_(px): return (px - 180) / 180
def line(f, n=40, a=-40, b=400): return [f(a + (b - a) * i / n) for i in range(n + 1)]

# ------------------------------------------------------------ the bubble: slim ribs with a line of light
def rib(path, w=.012, h=.016, light=True, per=10, closed=False):
    Q = spl([P(*p) for p in path], per, closed)
    sweep('white', Q, [(math.cos(TAU*i/14) * w, math.sin(TAU*i/14) * h) for i in range(14)], None, closed, True)
    if light: sweep('cyan', Q, [(-w*.20, h*.90), (w*.20, h*.90), (w*.20, h*1.10), (-w*.20, h*1.10)], None, closed)
with sym():
    rib([(296, 520, 1.42), (306, 440, 1.34), (300, 340, 1.23), (280, 230, 1.10), (258, 148, 1.00), (252, 112, .96), (258, 82, .93), (274, 54, .885)], .0125, .017)
    rib([(330, 540, 1.24), (372, 452, 1.02), (398, 380, .90)], .012, .016, False)
    b = board(252, 112, .955); b.lathe('white', 0, 0, [(8, -8), (8, 1), (6.4, 3.4), (0, 4.2)], 24)
rib([(-20, 214, .78), (14, 138, .80), (70, 62, .82), (130, 24, .835), (180, 13, .84), (230, 24, .835), (290, 62, .82), (346, 138, .80), (380, 214, .78)], .0115, .015)
# the bar between the ribs sells its space
bar = board(180, 112, .95)
bar.shape('white', rounded(-70, -11, 140, 22, 10, 8), -7, 3, 1.6, 2); bar.shape('black', rounded(-64, -7, 128, 14, 6, 6), 2, 3.8, .6); bar.outline('ad', rounded(-63, -6, 126, 12, 5, 6), 3.8)
bar.shape('cyan', rounded(-52, 12.2, 104, 2.0, 1, 3), -4, 0, .3)

# ------------------------------------------------------------ the dash: one moulded wing
def nose(px): t = abs(t_(px)); return P(px, 540 + 37 * t ** 1.7, 1.10 - .16 * t * t)
prof = [(-.40, -.070), (-.40, -.030), (-.30, -.010), (-.18, .006), (-.09, .010), (-.035, .004), (-.010, -.008), (.0, -.022), (-.006, -.036), (-.022, -.046), (-.06, -.052)]
sweep('white', line(nose), prof, (0, 0, 1), smooth=True)
sweep('blue', [p + V((0, .050, .0105)) for p in line(nose)], [(-.0045, -.002), (.0045, -.002), (.0045, .0022), (-.0045, .0022)], (0, 0, 1))
sweep('rubber', [p + V((0, .150, .0075)) for p in line(nose, 30, 112, 248)], [(-.016, -.002), (.016, -.002), (.016, .0026), (-.016, .0026)], (0, 0, 1))
def under(px):
    """Where the brow ends on the picture at this column."""
    q = nose(px); return max(proj(q + V((0, -a_, b_)))[1] for a_, b_ in prof)
# the band of black glass
def top(px): return 552 + 18 * t_(px) ** 2
def band(u, v):
    px = -30 + 420 * u; t = t_(px); q = P(px, top(px) + 129 * v, 1.065 - .15 * t * t - .02 * math.sin(v * math.pi)); return q
surf('glass', band, 48, 8)
sweep('cyan', [P(px, under(px) + 2.4, 1.052 - .15 * t_(px)**2) for px in range(-20, 381, 8)], [(-.0036, -.0036), (.0036, -.0036), (.0036, .0036), (-.0036, .0036)], (0, 0, 1))
for name, x in (('left', 18), ('right', 250)):
    d_ = 1.035 - .15 * t_(x + 46) ** 2; y0, y1 = top(x) + 18, top(x + 92) + 18
    mark(name, [P(x, y0, 1), P(x + 92, y1, 1), P(x + 92, y1 + 88, 1), P(x, y0 + 88, 1)])
    area(P(x + 46, y0 + 44, d_ - .05), P(x + 46, y0 + 90, d_ - .30), '58c8ff', .22, .09)
# the lip under it, and the desk
def lip(px): t = t_(px); return P(px, 680 + 11 * t * t, 1.00 - .14 * t * t)
sweep('white', line(lip), [(-.06, .004), (-.03, .009), (-.010, .008), (.003, 0), (.005, -.010), (-.004, -.020), (-.06, -.024)], (0, 0, 1), smooth=True)
sweep('cyan', [p + V((0, .004, -.022)) for p in line(lip)], [(-.003, -.003), (.003, -.003), (.003, .003), (-.003, .003)], (0, 0, 1))
sweep('white2', [p + V((0, .012, -.034)) for p in line(lip)], [(-.004, -.020), (.004, -.020), (.004, .020), (-.004, .020)], (0, 0, 1))      # closes the gap under the light
desk = board(180, 735, .935, 0, -54)
x0, y0, w0, h0 = desk.area(-80, 690, 440, 840); desk.box('white2', x0, y0, w0, h0, -14, -2, .6)
def onto(a, b_, c, d): return desk.area(a, b_, c, d)
def inset(a, b_, c, d, mat, r=8, z0=-3, z1=1.5, ch=1.2, seg=2):
    x, y, w, h = onto(a, b_, c, d); desk.shape(mat, rounded(x, y, w, h, r, 7), z0, z1, ch, seg); return x, y, w, h
# three white shells, a padded blue one in the middle
inset(8, 700, 102, 830, 'white', 12, -3, 3, 2.4, 3); inset(258, 700, 352, 830, 'white', 12, -3, 3, 2.4, 3)
x, y, w, h = inset(110, 702, 250, 830, 'pad', 14, -3, 4, 3.4, 3)
for i in range(1, 6): desk.tube('navy', [(x + w*i/6, y + 5, 4.0), (x + w*i/6, y + h, 4.0)], .7, 6, spline=False)
# throttle: a glass slider
x, y, w, h = inset(38, 692, 76, 777, 'chrome', 15, 2, 4.4, 1.2, 2); desk.shape('black', rounded(x + 3, y + 3, w - 6, h - 6, 12, 8), 4, 5.2, .6)
cx = x + w/2; lo, hi = y + h - 16, y + 16; g = lo + (hi - lo) * .4; MARK['throttle'] = [proj(desk.at(cx, lo, 5)), proj(desk.at(cx, hi, 5))]
first = made()
if LEVER:
    desk.shape('cyan', rounded(cx - 2, g, 4, lo - g + 4, 2), 5, 5.8, 0); first = made()
    desk.lathe('chrome', cx, g, [(14.5, 5), (14.5, 9), (12.8, 11)], 32); desk.lathe('white', cx, g, [(12.8, 10), (12.8, 13), (10.5, 15), (0, 15.4)], 32); desk.hoop('cyan', cx, g, [(9, 15), (9, 16), (7, 16), (7, 15)], 32)
MARK['lever'] = [first, made()]
# power strip
x, y, w, h = inset(122, 697, 238, 712, 'chrome', 8, 2, 7, 1, 2); desk.shape('black', rounded(x + 2, y + 2, w - 4, h - 4, 7, 6), 6.5, 7.8, .5); desk.quad('bar', x + 5, y + 2, w - 10, h - 4, 7.8)
# keys: two lozenges of lit glass
for a, b_, mat, name in ((699, 727, 'armkey', 'arm'), (741, 771, 'driftkey', 'drift')):
    x, y, w, h = inset(264, a, 342, b_, 'chrome', 17, 2, 6, 1.6, 2); desk.shape('rubber', rounded(x + 2.5, y + 2.5, w - 5, h - 5, 15, 8), 5, 6.6, .4)
    desk.shape(mat, rounded(x + 4, y + 4, w - 8, h - 8, 14, 8), 6, 11, 2.6, 3); MARK.setdefault('caps', {})[name] = made(); desk.quad(name, x + 6, y + 6, w - 12, h - 12, 11)
# a cold can of Nova Cola
hold = board(180, 758, .90, 0, -90)
hold.lathe('chrome', 0, 0, [(25, -3), (25, 2), (23, 4), (21, 2)], 40); hold.lathe('rubber', 0, 0, [(21.5, -2), (21.5, 2.6), (0, 2.6)], 32)
hold.lathe('pink', 0, 0, [(16, 2), (17, 5), (17, 30), (14.6, 34)], 32); hold.lathe('white', 0, 0, [(17.2, 3), (17.2, 7)], 32, cap=False)
hold.lathe('white2', 0, 0, [(14.8, 33.6), (15.1, 36), (13.8, 36.2), (13, 34.4), (0, 34.4)], 32); hold.shape('rubber', [(-3, -9), (3, -9), (4, -3), (-4, -3)], 34.2, 35, .3); hold.shape('chrome', rounded(-2.4, -3, 4.8, 9, 2), 34.4, 36, .3)
area(P(120, 640, .55), P(180, 764, .88), 'fff0f8', .9, .12); MARK['can'] = [proj(hold.at(0, 17.2, z)) for z in (5, 29)]

# ------------------------------------------------------------ the radar: light floating over a flat ring
pod = board(180, 660, .965, 0, -86)
pod.lathe('chrome', 0, 0, [(33, -8), (33, -1), (31.6, 1), (30, 1)], 64, cap=False); pod.lathe('navy', 0, 0, [(30.6, 0), (29.5, 1.6), (0, 1.6)], 64)
pod.hoop('cyan', 0, 0, [(27.6, 1), (27.6, 2.6), (25, 2.6), (25, 1)], 64); pod.hoop('blue', 0, 0, [(19.5, 1), (19.5, 2.6), (17.6, 2.6), (17.6, 1)], 64)
pod.hoop('chrome', 0, 0, [(12.4, 1), (12.4, 4), (9.4, 5), (9.4, 1)], 40); pod.lathe('lens', 0, 0, [(9, 2), (7, 5), (0, 6)], 32)
holo = board(180, 602, .985, 0, -90); holo.outline('radar', [(math.cos(i*TAU/48)*60, math.sin(i*TAU/48)*60) for i in range(48)], 0); pod.outline('lens', [(math.cos(i*TAU/24)*9, math.sin(i*TAU/24)*9) for i in range(24)], 6)
for s_ in (-1, 1): area(P(180 + s_*40, 640, .93), P(180 + s_*90, 700, .99), '70d8ff', .12, .06)

# ------------------------------------------------------------ outside: a soft white nose and two engine pods
def hull(u, v):
    a = math.pi * u; y = 1.9 + 4.6 * v; r = .95 * math.sqrt(max(1 - v ** 2.2, 0)) ; return V((-math.cos(a) * r, y, -2.02 - .10 * v * 3 + math.sin(a) * r * .62))
surf('white', hull, 28, 20)
for s_ in (-1, 1): sweep('blue', [hull(.5 + s_ * .13, i/20) + V((0, 0, .006)) for i in range(19)], [(-.035, -.01), (.035, -.01), (.035, .012), (-.035, .012)], (0, 0, 1))
sweep('cyan', [hull(.5, i/20) + V((0, 0, .006)) for i in range(4, 19)], [(-.010, -.01), (.010, -.01), (.010, .02), (-.010, .02)], (0, 0, 1))
with sym():
    M = Matrix.Translation(V((3.1, 4.2, -2.35))) @ Matrix.Rotation(math.radians(-90), 4, 'X')
    lathe('white', M, [(.34, -1.7), (.46, -1.1), (.50, -.3), (.48, .5), (.40, .9)], 28, cap=True); lathe('blue', M, [(.505, -.75), (.515, -.55)], 28, cap=False); lathe('cyan', M, [(.42, .88), (.42, .93), (.33, .95), (.33, .9)], 28, cap=False)
    lathe('navy', M, [(.33, .86), (.0, .80)], 28, cap=False)

# ------------------------------------------------------------ light: clean and cool
sun((.50, -.50, -.74), 'fff4e2', 3.7, 2.0)
area((0, .15, .55), (0, 1.15, -.5), 'e6f2ff', 5.0, .6)
area((0, 2.2, 1.2), (0, 1.0, -.5), '9cc4ff', 34, 1.8)
area((0, .25, -.15), (0, 1.0, -.95), 'eaf4ff', 1.3, .4)
sky('5a7ac0', .35)
render(OUT, SS, SAMPLES)
