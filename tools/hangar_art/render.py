"""The hangar of Kestrel Station, built in Blender with the cockpit's parts kit.

    python render.py /tmp/hangar.png 3 64     # needs `pip install bpy pillow numpy` (Python 3.13)
    python export.py /tmp/hangar.png ../../art/hangar.png
"""
import pathlib
# The cockpit script's materials and mesh helpers, without the cockpit itself.
kit = (pathlib.Path(__file__).resolve().parent.parent / 'cockpit_art' / 'render.py').read_text()
exec(kit.split('# ---------------- the cockpit')[0])

metal('floor', (.10, .11, .135), .42, .7, .4)
metal('wall', (.085, .10, .14), .5, .6, .4)
metal('shipw', (.42, .46, .52), .34, .6, .6, (.75, .77, .8), .35)
metal('shipb', (.035, .13, .36), .34, .6, .5, (.5, .6, .8), .3)
metal('suit', (.75, .25, .02), .65, .05, .3, (.5, .4, .3), .3)
metal('coat', (.025, .15, .19), .7, .05, .1)
metal('skin', (.45, .22, .13), .7, 0, .05)
glow('lamp', (.8, .9, 1), 14, 1.4)
glow('screen', (.08, .5, .9), 4, .5)

def quad(mat, pts):
    add(mat, [V(p) for p in pts], [tuple(range(len(pts)))])

def slab(mat, top, thick):
    """A flat plate with the given outline, seen from above, extruded downwards."""
    n = len(top)
    vs = [V(p) for p in top] + [V((p[0], p[1], p[2] - thick)) for p in top]
    fs = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    fs += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    add(mat, vs, fs)

def box(mat, x, y, z, w, d, h, ch=.04):
    block(raw((x - w / 2, y - d / 2, z), (1, 0, 0), (0, 1, 0)), 0, 0, w, d, 0, h, mat, ch)

def ball(mat, c, r, squash=1.0):
    n, m = 14, 9
    vs = [V((c[0] + r * math.sin(math.pi * j / m) * math.cos(6.2832 * i / n),
             c[1] + r * math.sin(math.pi * j / m) * math.sin(6.2832 * i / n),
             c[2] + r * squash * math.cos(math.pi * j / m))) for j in range(m + 1) for i in range(n)]
    add(mat, vs, [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n)
                  for j in range(m) for i in range(n)])

rng = random.Random(12)

# ---------------- floor and landing pad ----------------
up = raw((-7, 0, 0), (1, 0, 0), (0, 1, 0))
block(up, 0, -2, 14, 26, -.3, 0, 'dark')
for i in range(8):
    for j in range(17):
        block(up, 3 + i + .02, 1 + j * 1.3 + .02, .96, 1.26, 0, .02 + .006 * rng.random(), 'floor', .012)
        bolts(up, 3 + i + .02, 1 + j * 1.3 + .02, .96, 1.26, .028, .018, .07)
# painted octagon round the ship
oct_ = [V((4.1 * math.cos(math.pi / 8 + i * math.pi / 4), 14.0 + 4.1 * math.sin(math.pi / 8 + i * math.pi / 4), .034)) for i in range(8)]
for i in range(8):
    a, b = oct_[i], oct_[(i + 1) % 8]
    M = raw(a, b - a, V((0, 0, 1)).cross(b - a))
    block(M, 0, -.13, (b - a).length, .26, 0, .012, 'hazard', .004)
for side in (-1, 1):
    for i in range(11):
        box('strip' if i % 3 else 'amber', side * 3.55, 3.5 + i * 1.6, .03, .09, .7, .02, .004)

# ---------------- back wall with the open bay door ----------------
W = raw((-7, 22, 0), (1, 0, 0), (0, 0, 1))      # x across, y up, z towards the camera
for x, y, w, h in ((0, 0, 2.9, 13), (11.1, 0, 2.9, 13), (2.9, 0, 8.2, 1.3), (2.9, 8.6, 8.2, 4.4)):
    block(W, x, y, w, h, -.5, 0, 'dark')
    greeble(W, x, y, w, h, 0, rng, 1.3, .7, ('wall', 'wall', 'hull', 'dark', 'plate'))
for x, y, w, h in ((2.6, 1.0, .45, 7.9), (10.95, 1.0, .45, 7.9), (2.6, 8.45, 8.8, .45), (2.6, 1.0, 8.8, .4)):
    block(W, x, y, w, h, 0, .5, 'steel', .1)
for i in range(16):
    block(W, 3.2 + i * .49, 8.56, .24, .2, .5, .56, 'hazard', .02)
    block(W, 3.2 + i * .49, 1.08, .3, .24, .5, .56, 'hazard', .02)
for i in range(9):
    for x in (2.73, 11.08):
        block(W, x, 1.7 + i * .74, .19, .34, .5, .57, 'ledg' if i < 6 else 'amber', .03)
# blast door teeth hanging in the top of the opening
for i in range(8):
    block(W, 3.05 + i * 1.0, 7.95, .9, .55, -.2, .15, 'plate', .08)
# sign over the door, left blank for the game to letter
block(W, 4.4, 9.2, 5.2, 1.25, 0, .25, 'plate', .08)
block(W, 4.55, 9.34, 4.9, .97, .25, .27, 'off', .005); mark('sign', W, 4.55, 9.34, 4.9, .97, .27)

# ---------------- side walls, pipes, ribs ----------------
for side in (-1, 1):
    S = raw((side * 4.9, 22 if side > 0 else 0, 0), (0, -side, 0), (0, 0, 1))
    block(S, 0, 0, 22, 12, -.4, 0, 'dark')
    greeble(S, 0, .5, 22, 9, 0, rng, 1.2, .75, ('wall', 'hull', 'wall', 'dark', 'teal'))
    for i in range(5):
        y = 6.0 + i * 3.8
        box('steel', side * 4.62, y, 0, .5, .45, 10.5, .1)
        box('lamp' if i % 2 else 'amber', side * 4.34, y, 3.4, .08, .14, 1.3, .02)
        for k in range(4):
            box('dark', side * 4.55, y, .8 + k * 2.6, .7, .6, .18)
    for z, r, m in ((6.4, .16, 'rubber'), (6.85, .09, 'orange'), (.55, .2, 'plate'), (7.6, .12, 'steel')):
        tube([(side * 4.45, y, z + rng.uniform(-.12, .12)) for y in (2, 7, 12, 17, 22)], r, m, ribs=6)

# ---------------- gantry and ceiling ----------------
for y in (11, 14.5):
    box('plate', 0, y, 9.0, 11, .35, .45, .06)
    box('dark', 0, y, 8.75, 11, .12, .25, .02)
    for i in range(12):
        tube([(-5 + i * .9, y - .2, 9.0), (-4.55 + i * .9, y - .2, 9.42)], .035, 'steel', 6)
    for x in (-2.8, 0, 2.8):
        box('dark', x, y - .1, 8.45, .9, .4, .3)
        box('lamp', x, y - .32, 8.52, .65, .04, .13, .01)
for x in (-3.6, 3.6):
    tube([(x, 3, 10.4), (x, 12, 10.2), (x, 22, 10.4)], .22, 'hull', ribs=5)
# crane arm holding a hose to the ship
tube([(3.6, 17, 8.8), (3.5, 16, 6.0), (2.3, 15.3, 3.6), (1.2, 15.0, 2.0)], .09, 'orange', ribs=4)
box('steel', 3.6, 17, 8.4, .6, .6, .7)

# ---------------- the player's ship ----------------
def ship(cx, cy, z):
    def p(x, y, dz=0):
        return (cx + x, cy + y, z + dz)
    # fuselage: nose towards the camera
    hullpts = [(0, -4.2, .02), (.42, -2.7, .30), (.72, -.4, .48), (.82, 1.6, .46), (.6, 2.8, .34)]
    rings = []
    for x, y, h in hullpts:
        w = max(x, .06)
        rings.append([p(0, y, h), p(w * .65, y, h * .65), p(w, y, 0), p(w * .65, y, -h * .6), p(0, y, -h * .75),
                      p(-w * .65, y, -h * .6), p(-w, y, 0), p(-w * .65, y, h * .65)])
    vs = [V(q) for r_ in rings for q in r_]
    n = 8
    for k in range(len(rings) - 1):
        for i in range(n):
            mat = 'shipb' if (i in (1, 6) and k > 0) else 'shipw'
            add(mat, [vs[k * n + i], vs[k * n + (i + 1) % n], vs[(k + 1) * n + (i + 1) % n], vs[(k + 1) * n + i]], [(0, 1, 2, 3)])
    add('dark', vs[-n:], [tuple(range(n))])
    for s in (-1, 1):
        slab('shipw', [p(s * .7, -.6, .05), p(s * 3.3, 1.3, -.1), p(s * 3.4, 2.3, -.1), p(s * .75, 2.2, .05)], .16)
        slab('shipb', [p(s * 1.5, .3, .07), p(s * 2.3, .9, .03), p(s * 2.4, 2.2, .03), p(s * 1.6, 2.2, .07)], .03)
        box('shipb', cx + s * 3.4, cy + 1.6, z - .28, .28, 2.0, .42, .08)
        tube([p(s * 3.4, -.4, -.06), p(s * 3.4, -1.5, -.06)], .08, 'steel', 8)
        box('ledr' if s < 0 else 'ledg', cx + s * 3.4, cy + .55, z + .14, .12, .12, .1, .02)
        # engine pods
        tube([p(s * 1.15, .2, .1), p(s * 1.2, 1.6, .12), p(s * 1.2, 2.9, .12)], .36, 'plate', 12)
        cyl(raw(p(s * 1.15, .2, .1), (1, 0, 0), (0, 0, 1)), 0, 0, .37, -.05, .1, 'steel', 12)
        cyl(raw(p(s * 1.15, .08, .1), (1, 0, 0), (0, 0, 1)), 0, 0, .24, -.05, .02, 'ledb', 12)
        # landing legs
        tube([p(s * 1.2, 1.3, -.1), p(s * 1.45, 1.2, -z + .2)], .09, 'steel', 8)
        box('dark', cx + s * 1.45, cy + 1.2, 0, .55, .8, .18)
        # fins
        add('shipb', [V(p(s * .55, 1.2, .35)), V(p(s * 1.05, 2.5, 1.45)), V(p(s * 1.05, 3.0, 1.45)), V(p(s * .65, 2.7, .35))], [(0, 1, 2, 3)])
    tube([p(0, -2.6, -.1), p(0, -2.7, -z + .2)], .08, 'steel', 8)
    box('dark', cx, cy - 2.7, 0, .4, .5, .16)
    # canopy
    for k, (y, w, h) in enumerate(((-2.1, .22, .40), (-1.3, .40, .74), (-.3, .46, .80))):
        box('scrL', cx, cy + y, z + h - .34, w * 1.7, .85, .34, .14)
    box('amber', cx, cy - 2.45, z + .3, .16, .3, .05, .01)

# built facing the camera, then turned to show its flank
before = {k: len(v[0]) for k, v in GEO.items()}
ship(0, 14.2, 1.65)
turn = Matrix.Translation((0, 14.2, 0)) @ Matrix.Rotation(math.radians(-32), 4, 'Z') @ Matrix.Translation((0, -14.2, 0))
for k, (vs, fs) in GEO.items():
    for i in range(before.get(k, 0), len(vs)):
        vs[i] = turn @ vs[i]

# ---------------- clutter ----------------
for x, y, s, m in ((-3.9, 10.5, 1.1, 'teal'), (-3.6, 9.4, .7, 'orange'), (-4.0, 16.5, 1.3, 'plate'), (3.9, 17, 1.2, 'teal'), (4.1, 15.6, .8, 'orange')):
    box(m, x, y, 0, s, s, s * .85, .08)
    box('dark', x, y - s / 2 - .02, s * .2, s * .7, .06, s * .4)
    box('hazard', x, y - s / 2 - .06, s * .34, s * .5, .02, s * .1, .002)
for x, y in ((3.9, 11.8), (3.45, 12.4), (-3.3, 17.8)):
    M = raw((x, y, 0), (1, 0, 0), (0, 1, 0))
    cyl(M, 0, 0, .33, 0, .95, 'red' if x > 0 else 'green', 14, .15)
    for zz in (.2, .7):
        cyl(M, 0, 0, .35, zz, zz + .07, 'steel', 14)

# ---------------- people ----------------
def legs(x, y, mat):
    for s in (-1, 1):
        tube([(x + s * .13, y, .95), (x + s * .17, y, .5), (x + s * .18, y, .1)], .11, mat, 10)
        box('rubber', x + s * .18, y - .05, 0, .24, .38, .16, .06)

def torso(x, y, mat, trim):
    for z_, w, d, h in ((.9, .46, .3, .2), (1.08, .52, .34, .3), (1.34, .62, .38, .3)):
        box(mat, x, y, z_, w, d, h, .09)
    box('rubber', x, y, .93, .5, .34, .1, .02)
    box(trim, x + .13, y - .21, 1.44, .12, .02, .09, .002)

# the mechanic, by the left of the pad, with a wrench
x, y = -1.72, 8.0
legs(x, y, 'suit'); torso(x, y, 'suit', 'ledg')
ball('skin', (x, y, 1.84), .17, 1.1)
ball('dark', (x, y + .02, 1.93), .19, .8)
box('amber', x, y - .17, 1.85, .27, .03, .065, .01)          # goggles
tube([(x - .34, y, 1.56), (x - .5, y - .05, 1.25), (x - .46, y - .15, .96)], .085, 'suit', 8)
tube([(x + .34, y, 1.56), (x + .55, y - .1, 1.28), (x + .42, y - .3, 1.42)], .085, 'suit', 8)
tube([(x + .42, y - .36, 1.2), (x + .42, y - .36, 1.78)], .035, 'steel', 8)
box('steel', x + .42, y - .36, 1.76, .18, .07, .12, .02)
box('red', x - .75, y + .1, 0, .6, .4, .38, .05)             # toolbox
box('steel', x - .75, y + .1, .38, .4, .08, .07, .01)

# the dock chief, behind a desk on the right
x, y = 1.72, 8.45
legs(x, y, 'dark'); torso(x, y, 'coat', 'amber')
ball('skin', (x, y, 1.86), .17, 1.1)
box('coat', x, y - .02, 1.98, .38, .38, .11, .05)
box('dark', x, y - .2, 1.98, .3, .14, .035, .01)
box('brass', x, y - .2, 2.03, .09, .02, .05, .003)
tube([(x - .33, y, 1.56), (x - .42, y - .2, 1.24), (x - .24, y - .55, 1.12)], .085, 'coat', 8)
tube([(x + .33, y, 1.56), (x + .42, y - .2, 1.24), (x + .24, y - .55, 1.12)], .085, 'coat', 8)
box('plate', x, y - .7, 0, 1.15, .5, .98, .07)
box('dark', x, y - .72, .98, 1.25, .6, .08, .02)
box('screen', x - .22, y - .72, 1.07, .46, .05, .28, .01)
box('strip', x, y - .97, .72, .85, .02, .05, .003)
box('hazard', x, y - .97, .16, .9, .02, .14, .002)

for name, (vs, fs) in GEO.items():
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.materials.append(MAT[name]); me.update()
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    sc.collection.objects.link(bpy.data.objects.new(name, me))

# ---------------- light ----------------
for x in (-2.8, 0, 2.8):
    light((x, 10.6, 8.3), (.75, .85, 1), 170, .8, (x * .5, 12, 0))
    light((x, 14.1, 8.3), (.75, .85, 1), 150, .8, (x * .5, 17, 0))
light((0, 3, 5), (.6, .72, 1), 170, 2.0, (0, 10, 1))
light((0, 21.3, 5), (.35, .6, 1), 380, 5.0, (0, 10, 0))       # starlight through the door
light((-3.8, 7, 2.2), (1, .55, .2), 45, .6, (0, 10, 1))
light((3.8, 9, 3.2), (.2, .65, 1), 55, .6, (0, 11, 0))
light((0, 6, 3.6), (1, .9, .8), 40, 1.0, (0, 9, 1))
wd = bpy.data.worlds.new('w'); sc.world = wd; wd.use_nodes = True
wd.node_tree.nodes['Background'].inputs[0].default_value = (.10, .14, .26, 1); wd.node_tree.nodes['Background'].inputs[1].default_value = .4

cam = bpy.data.cameras.new('c'); cam.sensor_fit = 'VERTICAL'; cam.angle = math.radians(72)
co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co
co.location = (0, 0, 2.9); co.rotation_euler = (math.radians(90 - 6), 0, 0)
sc.render.engine = 'CYCLES'; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 5; sc.cycles.device = 'CPU'
sc.render.film_transparent = True; sc.render.resolution_x = 360 * SS; sc.render.resolution_y = 780 * SS
sc.view_settings.view_transform = 'Standard'; sc.view_settings.exposure = .25
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'; sc.render.filepath = OUT
from bpy_extras.object_utils import world_to_camera_view as w2c
bpy.context.view_layer.update()
def place(q):
    p = w2c(sc, co, V(q)); return [round(p.x * 360), round((1 - p.y) * 780)]
spots = {k: [place(q) for q in v] for k, v in MARK.items()}
spots.update({n: place(q) for n, q in (('mech_head', (-1.72, 8, 2.1)), ('mech_feet', (-1.72, 8, 0)), ('chief_head', (1.72, 8.45, 2.1)),
    ('chief_feet', (1.72, 7.6, 0)), ('ship_top', (0, 13, 3.0)), ('ship_left', (-3.5, 15, 1.4)), ('ship_right', (3.5, 15, 1.4)), ('ship_low', (0, 11.5, .2)))})
print('SPOTS', json.dumps(spots))
bpy.ops.render.render(write_still=True)
