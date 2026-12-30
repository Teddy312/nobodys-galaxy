# The cockpit, modelled from Jessie's sketch (hexagonal front window, side windows,
# screen, round radar, screen). Needs `pip install bpy pillow numpy` (Python 3.13).
#   python render.py /tmp/render.png 2 40
#   python export.py /tmp/render.png ../../art/cockpit.png
import bpy, sys, math, random, json
from mathutils import Matrix, Vector
OUT=sys.argv[1]; SS=int(sys.argv[2]); SAMPLES=int(sys.argv[3])  # e.g. render.py /tmp/render.png 2 48
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
V=Vector

# ---------------- materials ----------------
MAT={}
def metal(name,col,rough=.45,met=.8,wear=.5,wearcol=(.55,.56,.6),grime=.6):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree.nodes; l=m.node_tree.links
    b=n['Principled BSDF']; b.inputs['Metallic'].default_value=met; b.inputs['Roughness'].default_value=rough
    geo=n.new('ShaderNodeNewGeometry'); bev=n.new('ShaderNodeBevel'); bev.samples=4; bev.inputs['Radius'].default_value=.004
    dot=n.new('ShaderNodeVectorMath'); dot.operation='DOT_PRODUCT'
    l.new(bev.outputs[0],dot.inputs[0]); l.new(geo.outputs['Normal'],dot.inputs[1])
    r=n.new('ShaderNodeMapRange'); r.inputs['From Min'].default_value=.995; r.inputs['From Max'].default_value=.86
    l.new(dot.outputs['Value'],r.inputs['Value'])
    co=n.new('ShaderNodeTexCoord')
    ns=n.new('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value=22; ns.inputs['Detail'].default_value=5; l.new(co.outputs['Object'],ns.inputs['Vector'])
    mul=n.new('ShaderNodeMath'); mul.operation='MULTIPLY'; l.new(r.outputs[0],mul.inputs[0]); mul.inputs[1].default_value=wear*1.6
    mul2=n.new('ShaderNodeMath'); mul2.operation='MULTIPLY'; mul2.use_clamp=True; l.new(mul.outputs[0],mul2.inputs[0]); l.new(ns.outputs[0],mul2.inputs[1])
    mr=n.new('ShaderNodeMapRange'); mr.inputs['From Min'].default_value=.35; mr.inputs['From Max'].default_value=.65; mr.inputs['To Min'].default_value=1-grime; l.new(ns.outputs[0],mr.inputs['Value'])
    dark=n.new('ShaderNodeMix'); dark.data_type='RGBA'; dark.inputs[6].default_value=(0,0,0,1); dark.inputs[7].default_value=(*col,1); l.new(mr.outputs[0],dark.inputs[0])
    mx=n.new('ShaderNodeMix'); mx.data_type='RGBA'; l.new(mul2.outputs[0],mx.inputs[0]); l.new(dark.outputs[2],mx.inputs[6]); mx.inputs[7].default_value=(*wearcol,1)
    l.new(mx.outputs[2],b.inputs['Base Color'])
    MAT[name]=m
def glow(name,col,strength,seen=1.0):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree.nodes; l=m.node_tree.links; b=n['Principled BSDF']
    b.inputs['Base Color'].default_value=(0,0,0,1); b.inputs['Emission Color'].default_value=(*col,1)
    lp=n.new('ShaderNodeLightPath'); r=n.new('ShaderNodeMapRange'); r.inputs['To Min'].default_value=strength; r.inputs['To Max'].default_value=seen
    l.new(lp.outputs['Is Camera Ray'],r.inputs['Value']); l.new(r.outputs[0],b.inputs['Emission Strength']); MAT[name]=m
metal('hull',(.075,.085,.11)); metal('plate',(.13,.145,.18),.4); metal('dark',(.022,.025,.034),.55,.5,.35)
metal('steel',(.30,.33,.38),.32,.95,.7); metal('rubber',(.018,.018,.02),.75,0,.1); metal('orange',(.62,.20,.03),.5,.2,.7,(.35,.33,.3),.35)
metal('teal',(.05,.16,.19),.42,.6); metal('brass',(.5,.33,.12),.35,.9,.5,(.9,.7,.4))
metal('white',(.5,.52,.55),.5,.1,.5,(.2,.2,.22),.4); metal('green',(.05,.22,.06),.6,0,.1); metal('red',(.45,.03,.02),.4,.1,.4)
glow('strip',(.35,.75,1),12,1.15); glow('amber',(1,.42,.06),9); glow('ledg',(.12,1,.3),8); glow('ledr',(1,.05,.04),9); glow('ledb',(.1,.45,1),10); glow('off',(.02,.03,.05),.4,.6)
glow('scrL',(.05,.35,.9),3.5,.06); glow('scrC',(.05,.4,.75),3,.06); glow('scrR',(.08,.55,.35),3,.06); glow('keyR',(1,.06,.03),5,.45); glow('keyO',(1,.4,.03),5,.45)
h=bpy.data.materials.new('hazard'); h.use_nodes=True; n=h.node_tree.nodes; l=h.node_tree.links
t=n.new('ShaderNodeTexCoord'); w=n.new('ShaderNodeTexWave'); w.wave_type='BANDS'; w.bands_direction='DIAGONAL'; w.inputs['Scale'].default_value=11; l.new(t.outputs['Object'],w.inputs['Vector'])
c=n.new('ShaderNodeValToRGB'); c.color_ramp.interpolation='CONSTANT'; c.color_ramp.elements[0].color=(.015,.015,.017,1); c.color_ramp.elements[1].position=.5; c.color_ramp.elements[1].color=(.75,.30,.02,1)
l.new(w.outputs[0],c.inputs[0]); l.new(c.outputs[0],n['Principled BSDF'].inputs['Base Color']); n['Principled BSDF'].inputs['Roughness'].default_value=.55; MAT['hazard']=h

# ---------------- mesh helpers: everything is chamfered blocks in local frames ----------------
GEO={}
def add(mat,vs,fs):
    a=GEO.setdefault(mat,([],[])); o=len(a[0]); a[0].extend(vs); a[1].extend([[i+o for i in f] for f in fs])
def frame(o,u,v,mirror=False):
    """A surface frame whose outward side always faces the pilot."""
    M=raw(o,u,v)
    if M.col[2].to_3d().dot(-(V(o)+V(u).normalized()*.3+V(v).normalized()*.1))<0:
        M=M@Matrix.Scale(-1,4,V((0,0,1)))
    return (Matrix.Scale(-1,4,V((1,0,0)))@M) if mirror else M
def raw(o,u,v,mirror=False):
    u=V(u).normalized(); v=V(v); v=(v-u*v.dot(u)).normalized(); n=u.cross(v)
    M=Matrix(((u.x,v.x,n.x,o[0]),(u.y,v.y,n.y,o[1]),(u.z,v.z,n.z,o[2]),(0,0,0,1)))
    return (Matrix.Scale(-1,4,V((1,0,0)))@M) if mirror else M
def block(M,x,y,w,hh,z0,z1,mat,ch=.006):
    """Rect (x,y,w,h) in the frame, from z0 up to z1 with a chamfered top."""
    ch=min(ch,w*.4,hh*.4,abs(z1-z0)*.95); s=1 if z1>z0 else -1
    a=[(x,y),(x+w,y),(x+w,y+hh),(x,y+hh)]; b=[(x+ch,y+ch),(x+w-ch,y+ch),(x+w-ch,y+hh-ch),(x+ch,y+hh-ch)]
    vs=[M@V((p[0],p[1],z0)) for p in a]+[M@V((p[0],p[1],z1-s*ch)) for p in a]+[M@V((p[0],p[1],z1)) for p in b]
    fs=[(3,2,1,0)]
    for k in (0,4):
        for i in range(4): j=(i+1)%4; fs.append((k+i,k+j,k+4+j,k+4+i))
    fs.append((8,9,10,11)); add(mat,vs,fs)
def cyl(M,x,y,r,z0,z1,mat,n=12,ch=.25,r2=None):
    r2=r if r2 is None else r2; c=r2*ch
    rings=[(r,z0),(r2,z1-c*.7 if z1>z0 else z1+c*.7),(r2-c,z1)]
    vs=[M@V((x+math.cos(6.2832*i/n)*q,y+math.sin(6.2832*i/n)*q,z)) for q,z in rings for i in range(n)]
    fs=[tuple(range(n))[::-1]]
    for k in (0,1):
        for i in range(n): j=(i+1)%n; fs.append((k*n+i,k*n+j,(k+1)*n+j,(k+1)*n+i))
    fs.append(tuple(range(2*n,3*n))); add(mat,vs,fs)
def tube(pts,r,mat,n=10,ribs=None,ribmat='steel'):
    P=[V(p) for p in pts]; Q=[]
    for i in range(len(P)-1):          # smooth through the points
        a=P[max(i-1,0)];b=P[i];c_=P[i+1];d=P[min(i+2,len(P)-1)]
        for k in range(10):
            t=k/10; Q.append(.5*((2*b)+(c_-a)*t+(2*a-5*b+4*c_-d)*t*t+(3*b-a-3*c_+d)*t**3))
    Q.append(P[-1]); vs=[];fs=[]
    for i,q in enumerate(Q):
        d=(Q[min(i+1,len(Q)-1)]-Q[max(i-1,0)]).normalized(); u=d.cross(V((.3,.1,1))).normalized(); v=d.cross(u)
        rr=r*(1.16 if ribs and i%ribs==0 else 1)
        vs+= [q+(u*math.cos(6.2832*k/n)+v*math.sin(6.2832*k/n))*rr for k in range(n)]
    for i in range(len(Q)-1):
        for k in range(n): j=(k+1)%n; fs.append((i*n+k,i*n+j,(i+1)*n+j,(i+1)*n+k))
    add(mat,vs,fs)
    if ribs:
        for i in range(2,len(Q)-2,ribs):
            d=(Q[i+1]-Q[i-1]).normalized(); u=d.cross(V((.3,.1,1))).normalized()
            cyl(raw(Q[i]-d*r*.35,u,d.cross(u)),0,0,r*1.35,0,r*.7,ribmat,n)
def bolts(M,x,y,w,hh,z,r=.0045,inset=.011,mat='steel',nx=2,ny=2):
    for i in range(nx):
        for j in range(ny):
            if 0<i<nx-1 and 0<j<ny-1: continue
            cyl(M,x+inset+(w-2*inset)*i/max(nx-1,1),y+inset+(hh-2*inset)*j/max(ny-1,1),r,z,z+r*.9,mat,6)
def vent(M,x,y,w,hh,z,horizontal=True):
    block(M,x,y,w,hh,z-.002,z+.004,'plate',.003); block(M,x+.006,y+.006,w-.012,hh-.012,z+.004,z+.0045,'rubber',.0002)
    n=max(3,int((hh if horizontal else w)/.013)); s=((hh if horizontal else w)-.014)/n
    for i in range(n):
        if horizontal: block(M,x+.008,y+.008+i*s,w-.016,s*.5,z+.004,z+.011,'steel' if i%4==0 else 'hull',.002)
        else: block(M,x+.008+i*s,y+.008,s*.5,hh-.016,z+.004,z+.011,'steel' if i%4==0 else 'hull',.002)
def buttons(M,x,y,w,hh,z,rng,size=.016):
    block(M,x,y,w,hh,z-.002,z+.004,'dark',.003); nx=max(1,int((w-.006)/size)); ny=max(1,int((hh-.006)/size)); sx=(w-.008)/nx; sy=(hh-.008)/ny
    for i in range(nx):
        for j in range(ny):
            q=rng.random(); m='plate' if q<.42 else 'off' if q<.6 else rng.choice(['ledb','ledb','amber','ledg','ledr','strip'])
            block(M,x+.004+i*sx+sx*.14,y+.004+j*sy+sy*.14,sx*.72,sy*.72,z+.004,z+.010,m,.002)
def greeble(M,x,y,w,hh,z,rng,cell=.12,busy=.6,palette=('hull','plate','hull','dark','teal')):
    if max(w,hh)>cell*(1+rng.random()*.6) :
        k=rng.uniform(.35,.65)
        if w>hh: greeble(M,x,y,w*k,hh,z,rng,cell,busy,palette); greeble(M,x+w*k,y,w*(1-k),hh,z,rng,cell,busy,palette)
        else: greeble(M,x,y,w,hh*k,z,rng,cell,busy,palette); greeble(M,x,y+hh*k,w,hh*(1-k),z,rng,cell,busy,palette)
        return
    g=.0028; x+=g;y+=g;w-=2*g;hh-=2*g
    if w<.012 or hh<.012: return
    top=z+rng.choice([.006,.010,.010,.018,.028]); q=rng.random(); block(M,x,y,w,hh,z-.01,top,rng.choice(palette),.004)
    if min(w,hh)<.035: 
        if q<.25: cyl(M,x+w/2,y+hh/2,min(w,hh)*.25,top,top+.004,rng.choice(['ledb','amber','ledg','steel','steel']),8)
        return
    if q<busy*.28: vent(M,x+w*.12,y+hh*.12,w*.76,hh*.76,top,w<hh)
    elif q<busy*.55: buttons(M,x+w*.14,y+hh*.16,w*.72,hh*.6,top,rng)
    elif q<busy*.68: block(M,x+w*.1,y+hh*.1,w*.8,hh*.8,top,top+.004,'hazard',.002); bolts(M,x+w*.1,y+hh*.1,w*.8,hh*.8,top+.004)
    elif q<busy*.86: block(M,x+w*.16,y+hh*.16,w*.68,hh*.68,top,top+.014,rng.choice(['plate','steel','hull']),.008); bolts(M,x,y,w,hh,top)
    elif q<busy: block(M,x+w*.2,y+hh*.38,w*.6,hh*.24,top,top+.006,'strip' if w*hh>.004 else 'ledb',.002)
    else: bolts(M,x,y,w,hh,top,nx=2 if w<.09 else 3,ny=2 if hh<.09 else 3)
def light(p,col,power,size=.06,look=None):
    d=bpy.data.lights.new('l','AREA'); d.energy=power; d.color=col; d.size=size; o=bpy.data.objects.new('l',d); sc.collection.objects.link(o); o.location=p
    q=(V(look or (0,0,0))-V(p)); o.rotation_euler=q.to_track_quat('-Z','Y').to_euler(); o.visible_camera=False

MARK={}
def mark(name,M,x,y,w,hh,z): MARK[name]=[tuple(M@V(p)) for p in ((x,y,z),(x+w,y,z),(x+w,y+hh,z),(x,y+hh,z))]


# ---------------- Jessie's sketch, laid out in picture pixels (360x780) ----------------
CY=330.0; F=390/math.tan(math.radians(46))
def P(px,py,d): return V(((px-180)*d/F, d, (CY-py)*d/F))
def S(px,d): return px*d/F
rng=random.Random(12)
WIN=[(120,72),(240,72),(340,196),(286,500),(74,500),(20,196)]
def poly(pts,d,thick,mat):
    """A flat plate with this outline, facing the pilot."""
    n=len(pts); vs=[P(x,y,d) for x,y in pts]+[P(x,y,d+thick) for x,y in pts]
    fs=[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    add(mat,vs,fs)
def inside(p,pts):
    x,y=p; c=False
    for i in range(len(pts)):
        (ax,ay),(bx,by)=pts[i],pts[(i+1)%len(pts)]
        if (ay>y)!=(by>y) and x<ax+(y-ay)*(bx-ax)/(by-ay): c=not c
    return c
def panel(px,py,w,h,d): return frame(P(px,py+h,d),(1,0,0),(0,0,1)),S(w,d),S(h,d)
def fill(pts,d,cell=34,busy=.8,seed=1,mat='dark'):
    """Back an area with plate and crowd it with hatches, vents and keys."""
    poly(pts,d,.05,mat); r=random.Random(seed)
    def cut(x,y,w,h):
        cs=[(x,y),(x+w,y),(x+w,y+h),(x,y+h),(x+w/2,y+h/2)]
        ins=sum(inside(c,pts) for c in cs)
        if ins==5 and max(w,h)<=cell*(1+r.random()*.7):
            M,ww,hh=panel(x,y,w,h,d-.002); greeble(M,0,0,ww,hh,0,r,9,busy); return
        if max(w,h)<9 or (ins==0 and max(w,h)<cell): return
        if w>h: k=w*r.uniform(.4,.6); cut(x,y,k,h); cut(x+k,y,w-k,h)
        else: k=h*r.uniform(.4,.6); cut(x,y,w,k); cut(x,y+k,w,h-k)
    xs=[p[0] for p in pts]; ys=[p[1] for p in pts]
    cut(min(xs),min(ys),max(xs)-min(xs),max(ys)-min(ys))
def beam(a,b,w,thick=.05,mat='hull',lamps=None,face='plate'):
    """A strut from a to b, each (px,py,depth), w pixels wide."""
    A=P(*a); B=P(*b); along=B-A; L=along.length; mid=(A+B)/2; W=S(w,(a[2]+b[2])/2)
    across=along.cross(mid).normalized()
    M=frame(A-across*(W/2),along,across)
    if M.col[1].to_3d().dot(across)<0: M=frame(A+across*(W/2),along,-across)
    block(M,-W*.3,0,L+W*.6,W,-thick,.0,mat,W*.2)
    block(M,-W*.15,W*.17,L+W*.3,W*.66,0,.012,face,.008)
    for i in range(int(L/.07)): cyl(M,.035+i*.07,W*.09,.0042,0,.006,'steel',6); cyl(M,.035+i*.07,W*.91,.0042,0,.006,'steel',6)
    if lamps:
        for i in range(int(L/.085)): block(M,.04+i*.085,W*.40,.042,W*.20,.012,.018,lamps,.002)
    return M,L,W
def pipe(pts,r,mat,ribs=None): tube([P(*p) for p in pts],S(r,pts[0][2]),mat,10,ribs)

# roof and the two top corners
fill([(-20,-20),(380,-20),(380,170),(340,196),(240,72),(120,72),(20,196),(-20,170)],1.10,36,.85,3)
# overhead console, a little nearer than the roof
M,w,h=panel(112,6,136,48,1.02); block(M,-.01,-.01,w+.02,h+.02,-.06,0,'hull',.014); greeble(M,0,0,w,h,0,random.Random(9),.07,.9)
light((0,.7,.55),(.55,.72,1),4,.35,(0,1.1,.55))
light((-.5,.8,.6),(1,.75,.5),1.5,.2,(0,1.1,.5))
# side windows get one mullion each
beam((-12,330,1.12),(52,318,1.16),9,.03); beam((372,330,1.12),(308,318,1.16),9,.03)
# front window frame, as in the sketch
for a,b,w_,l in (((120,72,1.04),(240,72,1.04),15,'amber'),((240,72,1.04),(340,196,.98),15,'strip'),((120,72,1.04),(20,196,.98),15,'strip'),
                 ((340,196,.98),(286,500,1.38),19,'ledb'),((20,196,.98),(74,500,1.38),19,'ledb'),((74,500,1.34),(286,500,1.34),13,None)):
    beam(a,b,w_,.06,lamps=l)
beam((-20,172,.99),(20,196,.99),13); beam((380,172,.99),(340,196,.99),13)
for x,y in ((120,72),(240,72),(340,196),(20,196)):
    M,w,h=panel(x-10,y-10,20,20,.95); block(M,0,0,w,h,-.05,0,'steel',.012); bolts(M,0,0,w,h,0,.005,.008)
for x,y in ((74,500),(286,500)):
    M,w,h=panel(x-10,y-9,20,20,1.28); block(M,0,0,w,h,-.05,0,'steel',.012); bolts(M,0,0,w,h,0,.006,.009)
for s,X in ((1,lambda x:x),(-1,lambda x:360-x)):
    pipe([(X(108),60,1.0),(X(62),104,.97),(X(14),172,.94),(X(-12),215,.93)],4.5,'rubber',3)
    pipe([(X(100),52,1.02),(X(50),100,1.0),(X(2),165,.98),(X(-14),190,.96)],2.2,'orange')
    pipe([(X(10),212,1.0),(X(30),330,1.12),(X(52),430,1.22),(X(64),505,1.3)],2.6,'rubber',4)

# deck between window sill and the curved glare shield
fill([(74,502),(286,502),(380,600),(380,800),(-20,800),(-20,600)],1.36,30,.6,17,'hull')
ARC=[(-14,590),(22,566),(70,540),(124,524),(180,519),(236,524),(290,540),(338,566),(374,590)]
poly(ARC+[(374,800),(-14,800)],1.06,.1,'dark')
for (ax,ay),(bx,by) in zip(ARC,ARC[1:]):
    beam((ax,ay,1.02),(bx,by,1.02),13,.07,'hull')
    beam((ax,ay+9,1.01),(bx,by+9,1.01),3,.02,'strip',face='strip')
# the side edges running from the sill out of the picture
beam((74,500,1.30),(-22,596,1.0),12,.06,lamps='amber'); beam((286,500,1.30),(382,596,1.0),12,.06,lamps='amber')

# dashboard face
fill([(-20,588),(22,573),(122,538),(238,538),(338,573),(380,588),(380,800),(-20,800)],1.03,30,.8,23)
# annunciator row under the hood, above the radar
M,w,h=panel(136,531,88,14,.985); block(M,-.008,-.006,w+.016,h+.012,-.04,0,'plate',.006)
for i in range(8): block(M,.004+i*w/8,.006,w/8-.007,h-.012,0,.007,['ledb','strip','off','ledg','off','amber','ledr','off'][i],.002)
# two screens, as sketched
def screen(x,y,w,h,mat):
    M,ww,hh=panel(x,y,w,h,.97); b=S(7,.97)
    block(M,-b-.008,-b-.008,ww+2*b+.016,hh+2*b+.016,-.07,-.018,'dark',.014)
    for a_,c_,e,g in ((-b,-b,ww+2*b,b),(-b,hh,ww+2*b,b),(-b,0,b,hh),(ww,0,b,hh)): block(M,a_,c_,e,g,-.04,.012,'plate',.007)
    bolts(M,-b,-b,ww+2*b,hh+2*b,.012,.0055,b/2,nx=4,ny=4)
    block(M,0,0,ww,hh,-.03,-.004,mat,.001)
screen(18,578,92,88,'scrL'); screen(250,578,92,88,'scrL')
# round radar
M,w,h=panel(126,564,108,108,.95); c=w/2
cyl(M,c,c,c,-.08,-.01,'dark',40,.08); cyl(M,c,c,c*.86,-.03,-.002,'scrR',40,.02)
def ring(rad,thick,z,mat):
    tube([M@V((c+math.cos(a*math.tau/32)*rad,c+math.sin(a*math.tau/32)*rad,z)) for a in range(34)],thick,mat,10)
ring(c*.93,c*.075,0,'steel'); ring(c*1.02,c*.035,-.012,'plate')
for i in range(12):
    a=i*math.tau/12+.26; cyl(M,c+math.cos(a)*c*.93,c+math.sin(a)*c*.93,.0048,.004,.015,'dark',6)

# lower console: throttle, keys, ARM and DRIFT
def key(x,y,w,h,mat):
    M,ww,hh=panel(x,y,w,h,.93); e=S(5,.93)
    block(M,-e,-e,ww+2*e,hh+2*e,-.04,.012,'plate',.009); bolts(M,-e,-e,ww+2*e,hh+2*e,.012,.0045,e/2)
    block(M,0,0,ww,hh,.006,.03,mat,.009)
key(262,691,78,30,'keyR'); key(262,734,78,34,'keyO')
M,w,h=panel(30,686,54,88,.93); block(M,0,0,w,h,-.05,.006,'plate',.012); bolts(M,0,0,w,h,.006,.005,.009,nx=3,ny=4)
block(M,w*.40,h*.08,w*.20,h*.84,.006,.0065,'rubber',.0003)
for i in range(8): block(M,w*.14,h*.1+i*h*.104,w*.16,h*.055,.006,.012,'amber' if i<5 else 'off',.002); block(M,w*.70,h*.1+i*h*.104,w*.16,h*.055,.006,.012,'ledb' if i<5 else 'off',.002)
M,w,h=panel(124,683,112,19,.95); block(M,0,0,w,h,-.04,.008,'plate',.006); block(M,.008,.006,w-.016,h-.012,.008,.0085,'off',.0001)
M,w,h=panel(112,710,136,62,.95); block(M,0,0,w,h,-.05,0,'hull',.012)
for i in range(3): buttons(M,.008+i*w/3,.008,w/3-.012,h-.016,0,rng,.02)
# thick conduits either side of the radar, and low along the console
for X in (lambda x:x,lambda x:360-x):
    pipe([(X(119),545,1.0),(X(117),600,.96),(X(119),650,.95),(X(106),690,.93),(X(100),740,.91),(X(104),800,.89)],4.0,'rubber',3)
    pipe([(X(127),560,1.0),(X(124),640,.99),(X(112),700,.96),(X(108),800,.93)],1.8,'orange')
    pipe([(X(-16),640,.96),(X(12),680,.92),(X(18),720,.9),(X(8),800,.86)],6.0,'rubber',4)
# somebody's ship
N=raw(P(146,520,1.0),(1,0,0),(0,1,0)); cyl(N,0,0,S(7,1),0,S(12,1),'orange',10,.15,S(9,1))
rr=random.Random(6); base=P(146,510,1.0)
for i in range(9):
    a=i*2.4; tip=base+V((math.cos(a)*S(rr.uniform(4,13),1),math.sin(a)*.02,S(rr.uniform(8,22),1)))
    tube([base,(base+tip)/2+V((0,0,.008)),tip],S(1.4,1),'green',6)
for name,(vs,fs) in GEO.items():
    me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); me.materials.append(MAT[name]); me.update()
    import bmesh
    bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free()
    o=bpy.data.objects.new(name,me); sc.collection.objects.link(o)

# ---------------- light ----------------
s=bpy.data.lights.new('sun','SUN'); s.energy=8; s.angle=.02; s.color=(1,.86,.70); o=bpy.data.objects.new('sun',s); sc.collection.objects.link(o)
o.rotation_euler=V((.55,-.55,-.62)).to_track_quat('-Z','Y').to_euler()
light((0,.75,.60),(.55,.75,1),5,.3,(0,1,-.5))
light((0,.15,.25),(.45,.55,.8),2.6,.5,(0,1,-.4))
light((.1,.35,-.45),(.5,.7,1),2.2,.3,(0,.8,-.8))
light((0,1.75,.1),(.35,.55,1),9,.8,(0,.8,-.1))
wd=bpy.data.worlds.new('w'); sc.world=wd; wd.use_nodes=True; wd.node_tree.nodes['Background'].inputs[0].default_value=(.10,.14,.26,1); wd.node_tree.nodes['Background'].inputs[1].default_value=.3

cam=bpy.data.cameras.new('c'); cam.sensor_fit='VERTICAL'; cam.angle=math.radians(92); cam.clip_start=.01; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
co.rotation_euler=(math.radians(90),0,0); cam.shift_y=(CY-390)/780
sc.render.engine='CYCLES'; sc.cycles.samples=SAMPLES; sc.cycles.use_denoising=True; sc.cycles.max_bounces=5; sc.cycles.device='CPU'
sc.render.film_transparent=True; sc.render.resolution_x=360*SS; sc.render.resolution_y=780*SS; sc.view_settings.view_transform='Standard'; sc.view_settings.exposure=.35
sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_mode='RGBA'; sc.render.filepath=OUT
bpy.ops.render.render(write_still=True)
