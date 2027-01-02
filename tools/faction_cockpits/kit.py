"""Shared tools for the faction cockpits: shapes, metals, lamps, camera and the render passes.
Nothing in here draws a cockpit; each cockpit is its own file with its own shapes."""
import bpy, bmesh, math, random, sys, os, json
from mathutils import Vector as V, Matrix, Quaternion
import numpy as np

W, H = 360, 780
CX, CY = 180.0, 330.0     # the gunsight: straight ahead
CROWN = int(os.environ.get('CROWN', 0))   # rows drawn above the picture's top edge, for tall phones
F = 350.0                 # focal length in picture pixels
TAU = math.tau

def arguments():
    """MODEL.py OUT [SHARPNESS] [SAMPLES] [lever]: with `lever` the throttle handle is in its slot, for
    its own picture; without it the slot is empty and dark, because the game draws what moves."""
    a = sys.argv[1:]; return a[0], int(a[1]) if len(a) > 1 else 2, int(a[2]) if len(a) > 2 else 24, 'lever' in a

def made():
    """The number of the last piece built."""
    return _n[0]

def setup(f=350.0):
    global F
    F = f
    bpy.ops.wm.read_factory_settings(use_empty=True)
    GEO.clear(); MAT.clear(); MARK.clear(); _n[0] = 1

GEO, MAT, MARK, _n = {}, {}, {}, [1]
LAMP, LIT = set(), []          # the materials that give light, and the pieces made of them
_sym = [False]

class sym:
    """with sym(): everything built is also built mirrored on the other side."""
    def __init__(s, on=True): s.on = on
    def __enter__(s): s.was = _sym[0]; _sym[0] = s.on
    def __exit__(s, *a): _sym[0] = s.was

def P(px, py, d):
    """The point seen at picture pixel (px,py), d metres ahead."""
    return V(((px - CX) * d / F, d, (CY - py) * d / F))
def S(px, d): return px * d / F
def proj(p):
    return (CX + p[0] / p[1] * F, CY - p[2] / p[1] * F)

# ------------------------------------------------------------------ geometry store
def add(mat, vs, fs, smooth=False, mirror=True):
    if mat not in MAT: raise KeyError(mat)
    _n[0] += 1
    def put(vs, fs, pid):
        g = GEO.setdefault((mat, bool(smooth)), {'v': [], 'f': [], 'id': []}); o = len(g['v'])
        g['v'].extend([tuple(v) for v in vs]); g['f'].extend([[i + o for i in f] for f in fs]); g['id'].extend([pid] * len(fs))
    put(vs, fs, _n[0])
    if mat in LAMP: LIT.append(_n[0])
    if _sym[0] and mirror:
        put([(-v[0], v[1], v[2]) for v in vs], [list(f)[::-1] for f in fs], _n[0] + 0.5)

def solid(mat, vs, fs, ch=.004, seg=1, smooth=False, prof=.5):
    """A closed shape with all its edges chamfered."""
    if ch <= 0: return add(mat, vs, fs, smooth)
    bm = bmesh.new(); bv = [bm.verts.new(v) for v in vs]
    for f in fs:
        try: bm.faces.new([bv[i] for i in f])
        except ValueError: pass
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=ch, offset_type='OFFSET', segments=seg, profile=prof, affect='EDGES', clamp_overlap=True)
    bm.verts.index_update(); out = [v.co.copy() for v in bm.verts]; of = [[v.index for v in f.verts] for f in bm.faces]
    bm.free(); add(mat, out, of, smooth)

def prism(mat, pts, n, z0, z1, ch=.004, seg=1, smooth=False):
    """A plate with this outline (points in space), from n*z0 to n*z1."""
    n = V(n).normalized(); k = len(pts)
    vs = [V(p) + n * z0 for p in pts] + [V(p) + n * z1 for p in pts]
    fs = [list(range(k))[::-1], list(range(k, 2 * k))] + [[i, (i + 1) % k, (i + 1) % k + k, i + k] for i in range(k)]
    solid(mat, vs, fs, ch, seg, smooth)

class Patch:
    """A four cornered surface: u runs 0..1 from a to b, v from a to d; out faces the pilot.
    Boxes, bolts and vents put on it follow its perspective."""
    def __init__(s, a, b, c, d, out=None):
        s.a, s.b, s.c, s.d = V(a), V(b), V(c), V(d)
        n = (s.b - s.a).cross(s.d - s.a) + (s.d - s.c).cross(s.b - s.c); n.normalize()
        want = V(out) if out is not None else -(s.a + s.b + s.c + s.d) / 4
        s.n = n if n.dot(want) > 0 else -n
        s.w = ((s.b - s.a).length + (s.c - s.d).length) / 2; s.h = ((s.d - s.a).length + (s.c - s.b).length) / 2
    def at(s, u, v, z=0.0):
        return s.a * (1-u)*(1-v) + s.b * u*(1-v) + s.c * u*v + s.d * (1-u)*v + s.n * z
    def sub(s, u0, v0, u1, v1, z=0.0):
        return Patch(s.at(u0, v0, z), s.at(u1, v0, z), s.at(u1, v1, z), s.at(u0, v1, z), s.n)
    def box(s, mat, u0, v0, u1, v1, z0, z1, ch=.004, seg=1, taper=0.0):
        """taper pulls the top in, in metres."""
        tu = taper / max(s.w, 1e-6); tv = taper / max(s.h, 1e-6)
        vs = [s.at(u0, v0, z0), s.at(u1, v0, z0), s.at(u1, v1, z0), s.at(u0, v1, z0),
              s.at(u0+tu, v0+tv, z1), s.at(u1-tu, v0+tv, z1), s.at(u1-tu, v1-tv, z1), s.at(u0+tu, v1-tv, z1)]
        solid(mat, vs, [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], ch, seg)
    def shape(s, mat, uv, z0, z1, ch=.004, seg=1):
        prism(mat, [s.at(u, v) for u, v in uv], s.n, z0, z1, ch, seg)
    def frame(s, u, v, z=0.0):
        """A matrix there: x along the surface, y up it, z out."""
        o = s.at(u, v, z); x = (s.at(min(u+.01, 1), v) - s.at(max(u-.01, 0), v)).normalized(); y = s.n.cross(x).normalized()
        if y.dot(s.d - s.a) < 0: y = -y
        return Matrix(((x.x, y.x, s.n.x, o.x), (x.y, y.y, s.n.y, o.y), (x.z, y.z, s.n.z, o.z), (0, 0, 0, 1)))
    def bolt(s, mat, u, v, r, z=0.0, h=None, n=6):
        lathe(mat, s.frame(u, v, z), [(r, 0), (r, (h or r) * .6), (r * .6, h or r)], n, smooth=False)
    def bolts(s, mat, nu, nv, r, inset=.012, z=0.0, rim=True):
        iu, iv = inset / s.w, inset / s.h
        for i in range(nu):
            for j in range(nv):
                if rim and 0 < i < nu-1 and 0 < j < nv-1: continue
                s.bolt(mat, iu + (1-2*iu) * (i / max(nu-1, 1) if nu > 1 else .5), iv + (1-2*iv) * (j / max(nv-1, 1) if nv > 1 else .5), r, z)
    def slats(s, mat, back, n, z=0.0, h=.006, along='u', gap=.45, ch=.0015):
        """A vent: n slats over a dark hollow."""
        s.box(back, 0, 0, 1, 1, z - .001, z + .0008, 0)
        for i in range(n):
            a, b = (i + gap / 2) / n, (i + 1 - gap / 2) / n
            if along == 'u': s.box(mat, .04, a, .96, b, z, z + h, ch)
            else: s.box(mat, a, .05, b, .95, z, z + h, ch)

def board(px, py, d, yaw=0.0, pitch=0.0, roll=0.0):
    """A drawing board at picture pixel (px,py), d ahead. Its units are picture pixels at that
    depth, x right, y DOWN, z towards the pilot. yaw > 0 turns its face to the right, pitch > 0 tips it up."""
    o = P(px, py, d); k = d / F
    R = Matrix.Rotation(math.radians(yaw), 4, 'Z') @ Matrix.Rotation(math.radians(pitch), 4, 'X') @ Matrix.Rotation(math.radians(roll), 4, 'Y')
    base = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))   # x right, y down -> -Z, z -> -Y
    return Board(Matrix.Translation(o) @ R @ base @ Matrix.Scale(k, 4), k)

class Board:
    def __init__(s, M, k): s.M, s.k = M, k
    def at(s, x, y, z=0.0): return s.M @ V((x, y, z))
    @property
    def n(s): return (s.M.to_3x3() @ V((0, 0, 1))).normalized()
    def box(s, mat, x, y, w, h, z0, z1, ch=1.0, seg=1, taper=0.0):
        t = taper
        vs = [s.at(x, y, z0), s.at(x+w, y, z0), s.at(x+w, y+h, z0), s.at(x, y+h, z0), s.at(x+t, y+t, z1), s.at(x+w-t, y+t, z1), s.at(x+w-t, y+h-t, z1), s.at(x+t, y+h-t, z1)]
        solid(mat, vs, [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], ch * s.k, seg)
    def shape(s, mat, pts, z0, z1, ch=1.0, seg=1, smooth=False):
        prism(mat, [s.at(x, y) for x, y in pts], s.n, z0 * s.k, z1 * s.k, ch * s.k, seg, smooth)
    def patch(s, x, y, w, h, z=0.0):
        return Patch(s.at(x, y+h, z), s.at(x+w, y+h, z), s.at(x+w, y, z), s.at(x, y, z), s.n)
    def lathe(s, mat, x, y, prof, n=32, smooth=True, a0=0.0, a1=TAU, squash=1.0, cap=True):
        M = s.M @ Matrix.Translation(V((x, y, 0)))
        if squash != 1.0: M = M @ Matrix.Scale(squash, 4, V((0, 1, 0)))
        lathe(mat, M, prof, n, smooth, a0, a1, cap)
    def hoop(s, mat, x, y, prof, n=48, smooth=True): s.lathe(mat, x, y, prof, n, smooth, cap=False)
    def ring(s, mat, x, y, R, r, z=0.0, n=40, m=8, a0=0.0, a1=TAU):
        pts = [s.at(x + math.cos(a0 + (a1-a0)*i/n) * R, y + math.sin(a0 + (a1-a0)*i/n) * R, z) for i in range(n + (0 if a1-a0 >= TAU-.01 else 1))]
        tube(mat, pts, r * s.k, m, closed=(a1-a0 >= TAU-.01), spline=False)
    def tube(s, mat, pts, r, n=8, **k): tube(mat, [s.at(*p) for p in pts], r * s.k, n, **k)
    def hit(s, px, py, z=0.0):
        """Where on the board picture pixel (px,py) lands: lets a tilted board be laid out by eye."""
        I = s.M.inverted(); o = I @ V((0, 0, 0)); d = (I @ P(px, py, 1.0)) - o; t = (z - o.z) / d.z; q = o + d * t; return q.x, q.y
    def area(s, px0, py0, px1, py1, z=0.0):
        """x,y,w,h on the board of the picture box, taken along its middle."""
        mx, my = (px0 + px1) / 2, (py0 + py1) / 2; x0 = s.hit(px0, my, z)[0]; x1 = s.hit(px1, my, z)[0]; y0 = s.hit(mx, py0, z)[1]; y1 = s.hit(mx, py1, z)[1]; return x0, y0, x1 - x0, y1 - y0
    def outline(s, name, pts, z=0.0): mark(name, [s.at(x, y, z) for x, y in pts])
    def quad(s, name, x, y, w, h, z=0.0):
        """Remembers where a screen is, for what is drawn on it live."""
        MARK[name] = [proj(s.at(*p)) for p in ((x, y, z), (x+w, y, z), (x+w, y+h, z), (x, y+h, z))]

def mark(name, pts):
    """Remembers an outline on the picture: where a screen is."""
    MARK[name] = [proj(p) for p in pts]

def rounded(x, y, w, h, r, n=5):
    """The outline of a rectangle with round corners, for Board.shape."""
    r = min(r, w/2 - .01, h/2 - .01); out = []
    for cx, cy, a in ((x+r, y+r, math.pi), (x+w-r, y+r, 1.5*math.pi), (x+w-r, y+h-r, 0), (x+r, y+h-r, .5*math.pi)):
        out += [(cx + math.cos(a + i*math.pi/2/n)*r, cy + math.sin(a + i*math.pi/2/n)*r) for i in range(n+1)]
    return out

def lathe(mat, M, prof, n=32, smooth=True, a0=0.0, a1=TAU, cap=True):
    """Turns a profile of (radius, height) round the matrix's z axis."""
    full = a1 - a0 >= TAU - 1e-4; m = n if full else n + 1; vs = []; fs = []
    for r, z in prof: vs += [M @ V((math.cos(a0 + (a1-a0)*i/n) * r, math.sin(a0 + (a1-a0)*i/n) * r, z)) for i in range(m)]
    k = len(prof)
    for j in range(k - 1):
        for i in range(n if full else n):
            a, b = i, (i + 1) % m; fs.append([j*m + a, j*m + b, (j+1)*m + b, (j+1)*m + a])
    if cap and prof[0][0] > 1e-6: fs.append(list(range(m))[::-1])
    if cap and prof[-1][0] > 1e-6: fs.append(list(range((k-1)*m, k*m)))
    if not cap:                                        # a hoop: close it back on itself
        for i in range(n): a, b = i, (i + 1) % m; fs.append([(k-1)*m + a, (k-1)*m + b, b, a])
    add(mat, vs, fs, smooth)

def spl(pts, per=8, closed=False):
    """A smooth line through the points."""
    Q = [V(p) for p in pts]; out = []; k = len(Q)
    for i in range(k if closed else k - 1):
        if closed: a, b, c, d = Q[(i-1) % k], Q[i], Q[(i+1) % k], Q[(i+2) % k]
        else: a, b, c, d = Q[max(i-1, 0)], Q[i], Q[i+1], Q[min(i+2, k-1)]
        for j in range(per):
            t = j / per; out.append(.5 * ((2*b) + (c-a)*t + (2*a - 5*b + 4*c - d)*t*t + (3*b - a - 3*c + d)*t**3))
    if not closed: out.append(Q[-1])
    return out

def sweep(mat, path, profile, up=None, closed=False, smooth=False, scale=None, cap=True, twist=0.0):
    """Runs a cross section (list of (side, out)) along a path. out faces `up` (default: the pilot)."""
    Q = [V(p) for p in path]; k = len(Q); m = len(profile); vs = []; fs = []
    for i, q in enumerate(Q):
        t = (Q[(i+1) % k] - Q[(i-1) % k]) if closed else (Q[min(i+1, k-1)] - Q[max(i-1, 0)]); t.normalize()
        o = V(up) if up is not None else -q
        o = (o - t * o.dot(t)).normalized(); s = t.cross(o).normalized()
        if twist: a = twist * i; o, s = o*math.cos(a) + s*math.sin(a), s*math.cos(a) - o*math.sin(a)
        g = scale(i / max(k-1, 1)) if scale else 1.0
        vs += [q + s * (x * g) + o * (y * g) for x, y in profile]
    for i in range(k if closed else k - 1):
        for j in range(m): fs.append([i*m + j, i*m + (j+1) % m, ((i+1) % k)*m + (j+1) % m, ((i+1) % k)*m + j])
    if cap and not closed: fs += [list(range(m))[::-1], list(range((k-1)*m, k*m))]
    add(mat, vs, fs, smooth)

def tube(mat, pts, r, n=10, closed=False, spline=True, per=8, scale=None, ribs=0, ribmat=None, ribr=1.25, smooth=True):
    Q = spl(pts, per, closed) if spline else [V(p) for p in pts]
    sweep(mat, Q, [(math.cos(TAU*i/n) * r, math.sin(TAU*i/n) * r) for i in range(n)], None, closed, smooth, scale)
    if ribs:
        for i in range(1, len(Q) - 1, ribs):
            d = (Q[i+1] - Q[i-1]).normalized(); g = scale(i / (len(Q)-1)) if scale else 1.0
            sweep(ribmat or mat, [Q[i] - d*r*.45, Q[i] + d*r*.45], [(math.cos(TAU*j/n) * r*ribr*g, math.sin(TAU*j/n) * r*ribr*g) for j in range(n)])

def surf(mat, fn, nu, nv, thick=0.0, smooth=True, closed_u=False):
    """A surface fn(u,v) with u,v in 0..1."""
    vs = [fn(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + (0 if closed_u else 1))]; m = nu + (0 if closed_u else 1)
    fs = [[j*m + i, j*m + (i+1) % m, (j+1)*m + (i+1) % m, (j+1)*m + i] for j in range(nv) for i in range(nu)]
    add(mat, vs, fs, smooth)

# ------------------------------------------------------------------ materials
def lin(h):
    """Hex colour as the eye sees it -> the numbers a renderer wants."""
    if isinstance(h, str): h = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple((c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4) for c in h)

def stuff(name, col, rough=.5, metal=0.0, wear=.0, worn='c8c8c8', grime=.0, grimec='000000', scale=14.0, edge=.005, spec=.5, coat=0.0, bump=0.0, bscale=60.0, sheen=0.0, glow=None):
    """A surface. wear shows `worn` on its edges, grime blotches it with grimec."""
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree.nodes; l = m.node_tree.links; b = n['Principled BSDF']
    b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    b.inputs['Specular IOR Level'].default_value = spec
    if coat: b.inputs['Coat Weight'].default_value = coat; b.inputs['Coat Roughness'].default_value = .12
    if sheen: b.inputs['Sheen Weight'].default_value = sheen
    if glow:                                                    # looks lit from inside, but hardly colours what is round it
        b.inputs['Emission Color'].default_value = (*lin(glow[0]), 1); lp = n.new('ShaderNodeLightPath'); mr = n.new('ShaderNodeMapRange')
        mr.inputs['To Min'].default_value = glow[1] * .12; mr.inputs['To Max'].default_value = glow[1]; l.new(lp.outputs['Is Camera Ray'], mr.inputs['Value']); l.new(mr.outputs[0], b.inputs['Emission Strength'])
    col = (*lin(col), 1); last = None
    co = n.new('ShaderNodeTexCoord')
    if grime or wear:
        ns = n.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value = scale; ns.inputs['Detail'].default_value = 4; l.new(co.outputs['Object'], ns.inputs['Vector'])
    if grime:
        r = n.new('ShaderNodeMapRange'); r.inputs['From Min'].default_value = .42; r.inputs['From Max'].default_value = .72; r.inputs['To Max'].default_value = grime; l.new(ns.outputs[0], r.inputs['Value'])
        mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.inputs[6].default_value = col; mx.inputs[7].default_value = (*lin(grimec), 1); l.new(r.outputs[0], mx.inputs[0]); last = mx.outputs[2]
    if wear:
        geo = n.new('ShaderNodeNewGeometry'); bev = n.new('ShaderNodeBevel'); bev.samples = 4; bev.inputs['Radius'].default_value = edge
        dot = n.new('ShaderNodeVectorMath'); dot.operation = 'DOT_PRODUCT'; l.new(bev.outputs[0], dot.inputs[0]); l.new(geo.outputs['Normal'], dot.inputs[1])
        r = n.new('ShaderNodeMapRange'); r.inputs['From Min'].default_value = .997; r.inputs['From Max'].default_value = .88; l.new(dot.outputs['Value'], r.inputs['Value'])
        mul = n.new('ShaderNodeMath'); mul.operation = 'MULTIPLY'; mul.use_clamp = True; l.new(r.outputs[0], mul.inputs[0])
        r2 = n.new('ShaderNodeMapRange'); r2.inputs['From Min'].default_value = .35; r2.inputs['From Max'].default_value = .6; r2.inputs['To Max'].default_value = wear; l.new(ns.outputs[0], r2.inputs['Value']); l.new(r2.outputs[0], mul.inputs[1])
        mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; l.new(mul.outputs[0], mx.inputs[0]); mx.inputs[7].default_value = (*lin(worn), 1)
        if last: l.new(last, mx.inputs[6])
        else: mx.inputs[6].default_value = col
        last = mx.outputs[2]
    if last: l.new(last, b.inputs['Base Color'])
    else: b.inputs['Base Color'].default_value = col
    if bump:
        nb = n.new('ShaderNodeTexNoise'); nb.inputs['Scale'].default_value = bscale; nb.inputs['Detail'].default_value = 3; l.new(co.outputs['Object'], nb.inputs['Vector'])
        bp = n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = bump; bp.inputs['Distance'].default_value = .01; l.new(nb.outputs[0], bp.inputs['Height']); l.new(bp.outputs[0], b.inputs['Normal'])
    MAT[name] = m; return m

def lamp(name, col, light=6.0, seen=1.0):
    """Something lit: `light` is how hard it lights what is round it, `seen` how bright it looks."""
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree.nodes; l = m.node_tree.links; n.clear()
    out = n.new('ShaderNodeOutputMaterial'); e = n.new('ShaderNodeEmission'); e.inputs['Color'].default_value = (*lin(col), 1)
    lp = n.new('ShaderNodeLightPath'); r = n.new('ShaderNodeMapRange'); r.inputs['To Min'].default_value = light; r.inputs['To Max'].default_value = seen
    l.new(lp.outputs['Is Camera Ray'], r.inputs['Value']); l.new(r.outputs[0], e.inputs['Strength']); l.new(e.outputs[0], out.inputs['Surface'])
    LAMP.add(name); MAT[name] = m; return m

def stripes(name, a, b, size=.03, rough=.55, ang=45.0):
    """Two colours in diagonal bands, size metres wide each pair."""
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree.nodes; l = m.node_tree.links
    g = n.new('ShaderNodeNewGeometry'); s = n.new('ShaderNodeVectorMath'); s.operation = 'DOT_PRODUCT'; l.new(g.outputs['Position'], s.inputs[0])
    t = math.radians(ang); s.inputs[1].default_value = (math.cos(t) / size, 0, math.sin(t) / size)
    f = n.new('ShaderNodeMath'); f.operation = 'FRACT'; l.new(s.outputs['Value'], f.inputs[0])
    c = n.new('ShaderNodeMath'); c.operation = 'GREATER_THAN'; c.inputs[1].default_value = .5; l.new(f.outputs[0], c.inputs[0])
    mx = n.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.inputs[6].default_value = (*lin(a), 1); mx.inputs[7].default_value = (*lin(b), 1); l.new(c.outputs[0], mx.inputs[0])
    l.new(mx.outputs[2], n['Principled BSDF'].inputs['Base Color']); n['Principled BSDF'].inputs['Roughness'].default_value = rough
    MAT[name] = m; return m

# ------------------------------------------------------------------ light
def area(p, look, col, power, size=.1, size_y=None, spread=180):
    d = bpy.data.lights.new('a', 'AREA'); d.energy = power; d.color = lin(col); d.size = size; d.spread = math.radians(spread)
    if size_y: d.shape = 'RECTANGLE'; d.size_y = size_y
    o = bpy.data.objects.new('a', d); bpy.context.scene.collection.objects.link(o); o.location = p
    o.rotation_euler = (V(look) - V(p)).to_track_quat('-Z', 'Y').to_euler(); o.visible_camera = False; return o
def spot(p, col, power, r=.01):
    d = bpy.data.lights.new('p', 'POINT'); d.energy = power; d.color = lin(col); d.shadow_soft_size = r
    o = bpy.data.objects.new('p', d); bpy.context.scene.collection.objects.link(o); o.location = p; o.visible_camera = False; return o
def sun(direction, col, power, soft=2.0):
    d = bpy.data.lights.new('s', 'SUN'); d.energy = power; d.color = lin(col); d.angle = math.radians(soft)
    o = bpy.data.objects.new('s', d); bpy.context.scene.collection.objects.link(o); o.rotation_euler = V(direction).to_track_quat('-Z', 'Y').to_euler(); return o
def sky(col, power):
    w = bpy.data.worlds.new('w'); bpy.context.scene.world = w; w.use_nodes = True; b = w.node_tree.nodes['Background']
    b.inputs[0].default_value = (*lin(col), 1); b.inputs[1].default_value = power

# ------------------------------------------------------------------ build and render
def build():
    sc = bpy.context.scene
    for (mat, smooth), g in GEO.items():
        me = bpy.data.meshes.new(mat); me.from_pydata(g['v'], [], g['f'])
        a = me.attributes.new('pid', 'FLOAT', 'FACE'); a.data.foreach_set('value', np.array(g['id'], 'f'))
        me.materials.append(MAT[mat]); me.update()
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        me.polygons.foreach_set('use_smooth', [smooth] * len(me.polygons))
        if smooth: me.set_sharp_from_angle(angle=math.radians(40))
        o = bpy.data.objects.new(mat, me); sc.collection.objects.link(o)

def camera():
    sc = bpy.context.scene; c = bpy.data.cameras.new('c'); c.sensor_fit = 'VERTICAL'; h = H + CROWN; c.angle = 2 * math.atan(h / 2 / F); c.clip_start = .005; c.clip_end = 100
    c.shift_y = (CY + CROWN - h / 2) / h; o = bpy.data.objects.new('c', c); sc.collection.objects.link(o); o.rotation_euler = (math.radians(90), 0, 0); sc.camera = o

def _pass(name):
    """A material that paints the surface's way, depth and piece number instead of its colour."""
    m = bpy.data.materials.new('pass_' + name); m.use_nodes = True; n = m.node_tree.nodes; l = m.node_tree.links; n.clear()
    out = n.new('ShaderNodeOutputMaterial'); e = n.new('ShaderNodeEmission'); l.new(e.outputs[0], out.inputs['Surface'])
    g = n.new('ShaderNodeNewGeometry')
    if name == 'normal':
        a = n.new('ShaderNodeVectorMath'); a.operation = 'MULTIPLY_ADD'; a.inputs[1].default_value = (.5, .5, .5); a.inputs[2].default_value = (.5, .5, .5)
        l.new(g.outputs['True Normal'], a.inputs[0]); l.new(a.outputs[0], e.inputs['Color'])
    else:
        s = n.new('ShaderNodeSeparateXYZ'); l.new(g.outputs['Position'], s.inputs[0]); c = n.new('ShaderNodeCombineXYZ'); l.new(s.outputs['Y'], c.inputs['X'])
        t = n.new('ShaderNodeAttribute'); t.attribute_name = 'pid'; l.new(t.outputs['Fac'], c.inputs['Y']); c.inputs['Z'].default_value = 1; l.new(c.outputs[0], e.inputs['Color'])
    return m

def _npy(path):
    im = bpy.data.images.load(path + '.exr'); im.colorspace_settings.name = 'Non-Color' if 'Non-Color' in [c.name for c in type(im.colorspace_settings).bl_rna.properties['name'].enum_items] else im.colorspace_settings.name
    w, h = im.size; a = np.empty(w * h * 4, 'f'); im.pixels.foreach_get(a); np.save(path + '.npy', a.reshape(h, w, 4)[::-1].astype('f4')); bpy.data.images.remove(im); os.remove(path + '.exr')

def render(out, ss=2, samples=48, passes=True):
    """out.exr is the lit picture, out_n.exr and out_d.exr the shapes, all at one light per pixel."""
    sc = bpy.context.scene; build(); camera()
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = samples; sc.cycles.use_denoising = True
    sc.cycles.use_adaptive_sampling = True; sc.cycles.adaptive_threshold = .02
    sc.cycles.max_bounces = 6; sc.cycles.diffuse_bounces = 3; sc.cycles.glossy_bounces = 3; sc.cycles.transparent_max_bounces = 6
    sc.cycles.sample_clamp_indirect = 6; sc.cycles.caustics_reflective = False; sc.cycles.caustics_refractive = False
    sc.render.film_transparent = True; sc.view_settings.view_transform = 'Raw' if 'Raw' in [v.name for v in bpy.types.ColorManagedViewSettings.bl_rna.properties['view_transform'].enum_items] else 'Standard'
    sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_mode = 'RGBA'; sc.render.image_settings.color_depth = '32'
    only = os.environ.get('ONLY')            # x0,y0,x1,y1 in picture pixels: render just that part
    if only:
        x0, y0, x1, y1 = [float(v) for v in only.split(',')]; h = H + CROWN; sc.render.use_border = True; sc.render.use_crop_to_border = False
        sc.render.border_min_x, sc.render.border_max_x = x0 / W, x1 / W; sc.render.border_min_y, sc.render.border_max_y = 1 - (y1 + CROWN) / h, 1 - (y0 + CROWN) / h
    sc.render.resolution_x = W * ss; sc.render.resolution_y = (H + CROWN) * ss; sc.render.filepath = out + '.exr'
    bpy.ops.render.render(write_still=True); _npy(out)
    MARK['lit'] = LIT; json.dump(MARK, open(out + '.json', 'w'))
    if passes:
        vl = bpy.context.view_layer; sc.cycles.samples = 1; sc.cycles.use_denoising = False; sc.cycles.use_adaptive_sampling = False; sc.cycles.filter_width = .01
        sc.cycles.pixel_filter_type = 'BOX'
        for name in ('normal', 'depth'):
            vl.material_override = _pass(name); sc.render.filepath = '%s_%s.exr' % (out, name[0]); bpy.ops.render.render(write_still=True); _npy('%s_%s' % (out, name[0]))
        vl.material_override = None
