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

# ---------------- the cockpit (x right, y forward, z up, pilot's eyes at the origin) ----------------
R=[None,random.Random(21),random.Random(34)]
for side,mir in ((1,False),(2,True)):
    r=R[side]; X=(lambda p:(-p[0],p[1],p[2])) if mir else (lambda p:p)
    # wall under the canopy rail
    M=frame((.37,1.62,-.16),(.24,-1.27,0),(0,0,-1),mir)
    block(M,-.1,0,1.45,.6,-.05,0,'dark'); greeble(M,0,.035,1.3,.42,0,r,.13,.75)
    block(M,-.05,-.03,1.4,.055,-.03,.03,'steel',.012)           # rail
    for i in range(16): cyl(M,.02+i*.085,-.003,.007,.03,.036,'dark',6)
    for i in range(5): block(M,.10+i*.25,.034,.13,.012,.02,.034,'strip',.003)
    tube([X(p) for p in ((.40,1.5,-.40),(.45,1.2,-.36),(.47,1.0,-.42),(.53,.6,-.38))],.013,'rubber',ribs=4)
    tube([X(p) for p in ((.40,1.5,-.44),(.45,1.2,-.42),(.49,.9,-.46),(.53,.6,-.44))],.008,'orange')
    # side console: top, inner face with a light strip
    C=frame((.232,1.06,-.60),(-.085,-1,-.03),(1,-.085,.05),mir)
    C=frame((.232,1.06,-.60),(-.085,-1,-.03),(1,-.085,.05),mir)
    block(C,-.02,-.02,.95,.42,-.06,0,'hull',.01) 
    I=frame((.232,1.06,-.63),(-.085,-1,-.03),(0,0,-1),mir)
    block(I,-.02,0,.95,.6,-.04,0,'dark'); greeble(I,0,.05,.9,.3,0,r,.12,.6)
    for i in range(7): block(I,.02+i*.13,.012,.10,.016,0,.010,'strip',.004)
    # canopy strut, its clamps, lights and hose
    pts=[V(p) for p in ((.345,1.62,-.20),(.385,1.36,.22),(.385,1.10,.52),(.345,.84,.74))]
    for i in range(3):
        a,b=pts[i],pts[i+1]; mid=(a+b)/2; along=(b-a); L=along.length
        S=raw(a,along,V((1,0,0)),False); 
        if S.col[2].to_3d().dot(-mid)<0: S=raw(a,along,V((-1,0,0)),False); sgn=-1
        else: sgn=1
        if mir: S=Matrix.Scale(-1,4,V((1,0,0)))@S
        block(S,-.02,-.043,L+.04,.086,-.06,0,'hull',.016)
        block(S,-.02,-.030,L+.04,.060,0,.014,'plate',.008)
        greeble(S,.03,-.026,L-.06,.052,.012,r,.075,.35,('hull','plate','dark'))
        for k in range(int(L/.075)): block(S,.03+k*.075,-.0415 if (sgn>0) else .0335,.045,.008,.0,.010,'ledb' if i!=1 else 'amber',.002)
        block(S,-.03,-.055,.05,.11,-.07,.026,'steel',.010); bolts(S,-.03,-.055,.05,.11,.026,.005)
        block(S,L*.52,-.049,.028,.098,-.065,.022,'dark',.006)
    tube([X(p) for p in ((.42,1.60,-.16),(.455,1.34,.22),(.45,1.08,.52),(.40,.82,.76))],.014,'rubber',ribs=3)
    tube([X(p) for p in ((.30,1.6,-.12),(.335,1.35,.24),(.34,1.12,.49))],.005,'orange')
    # brace across the side pane
    a=V((.40,1.30,.27)); b=V((.62,1.05,.02)); S=frame(a,b-a,V((0,.6,1)),mir)
    block(S,0,-.022,(b-a).length,.044,-.03,.0,'plate',.01); block(S,0,-.022,(b-a).length,.044,0,-.05,'plate',.01)
# crossbar with warning lights
B=frame((-.42,1.16,.455),(1,0,0),(0,.35,1)); 
B=frame((.42,1.16,.455),(-1,0,0),(0,.35,1))
block(B,0,-.03,.84,.06,-.05,0,'hull',.014); block(B,.05,-.02,.74,.04,0,.010,'plate',.006)
for i in range(13): block(B,.225+i*.031,-.005,.02,.010,.010,.017,'ledr' if i%6 else 'amber',.002)
for x in (.09,.71): vent(B,x-.03,-.018,.09,.036,.010,False)
block(B,.385,-.044,.07,.088,-.03,.02,'steel',.012); bolts(B,.385,-.044,.07,.088,.02)
# overhead panel
O=frame((.45,1.04,.70),(-1,0,0),(0,-.75,.42))
block(O,-.05,0,1.0,.4,-.04,0,'dark'); greeble(O,.0,.012,.9,.26,0,random.Random(8),.12,.85)
# main dash block and hood
r=random.Random(5)
D=frame((.42,1.36,-.235),(-1,0,0),(0,-.55,-.12)); block(D,0,0,.84,.22,-.05,0,'hull',.02)
greeble(D,.02,.02,.80,.18,0,r,.13,.35)
F=frame((.42,1.12,-.29),(-1,0,0),(0,-.08,-1)); block(F,0,0,.84,.62,-.12,0,'dark',.02); greeble(F,.0,.02,.84,.52,0,r,.10,.75)
H=frame((.17,1.20,-.232),(-1,0,0),(0,-.5,-.14)); block(H,0,0,.34,.13,-.05,.020,'plate',.018)
for i in range(8): block(H,.045+i*.032,.085,.022,.022,.020,.028,'strip' if i<6 else 'off',.003)
bolts(H,0,0,.34,.13,.020,.006,.018,nx=5,ny=2)
# monitors
def monitor(name,c_,yaw,tilt,w,hh,mat,r,bez=.030):
    rot=Matrix.Rotation(yaw,4,'Z'); u=rot@V((1,0,0)); up=rot@(Matrix.Rotation(tilt,4,'X')@V((0,0,1)))
    M=frame(V(c_)-u*(w/2)-up*(hh/2),u,up)
    if M.col[2].to_3d().dot(V(c_))>0:   # face the pilot
        M=frame(V(c_)+u*(w/2)-up*(hh/2),-u,up)
    block(M,-bez-.012,-bez-.012,w+2*bez+.024,hh+2*bez+.024,-.10,-.022,'dark',.02)
    for x,y,a,b in ((-bez,-bez,w+2*bez,bez),(-bez,hh,w+2*bez,bez),(-bez,0,bez,hh),(w,0,bez,hh)): block(M,x,y,a,b,-.05,.012,'plate',.008)
    nx=5; ny=5
    for i in range(nx):
        for y in (-bez/2,hh+bez/2): cyl(M,-bez/2+(w+bez)*i/(nx-1),y,.0055,.012,.018,'steel',6)
    for j in range(1,ny-1):
        for x in (-bez/2,w+bez/2): cyl(M,x,-bez/2+(hh+bez)*j/(ny-1),.0055,.012,.018,'steel',6)
    block(M,0,0,w,hh,-.03,-.006,mat,.001); mark(name,M,0,0,w,hh,-.006); return M
mc=monitor('centre',(0,1.00,-.50),0,math.radians(-16),.235,.33,'scrC',r)
ml=monitor('left',(-.292,.97,-.475),math.radians(20),math.radians(-14),.205,.235,'scrL',r)
mr_=monitor('right',(.292,.97,-.475),math.radians(-20),math.radians(-14),.205,.235,'scrR',r)
for M,w in ((ml,.205),(mr_,.205)):       # key strips under the side screens
    block(M,-.02,-.105,w+.04,.066,-.05,.004,'hull',.008); buttons(M,-.008,-.098,w+.016,.052,.004,r,.0195)
# sloping desk with keypads under the centre screen
K=frame((.17,.955,-.725),(-1,0,0),(0,-.72,-.38)); block(K,0,0,.34,.24,-.08,0,'hull',.014)
block(K,.03,.015,.28,.062,0,.010,'plate',.006); mark('fuel',K,.045,.022,.25,.048,.010)
block(K,.045,.022,.25,.048,.010,.0104,'off',.0001)
for x in (.03,.175): buttons(K,x,.09,.135,.07,0,r,.0225)
bolts(K,0,0,.34,.24,0,.006,.012,nx=3,ny=3)
# floor, ribbed and dark
FL=frame((.8,1.2,-1.12),(-1,0,0),(0,-1,0)); block(FL,0,0,1.6,1.3,-.05,0,'dark')
for i in range(26): block(FL,.3,.02+i*.045,1.0,.022,0,.012,'hull',.004)
for x in (.60,.985): block(FL,x,0,.014,1.2,.012,.02,'strip',.003)
# pedestal, stick
P=frame((.12,.80,-.90),(-1,0,0),(0,-1,-.25)); block(P,0,0,.24,.5,-.3,0,'dark',.02); greeble(P,.01,.01,.22,.3,0,r,.08,.5)
tube([(0,.66,-.98),(0,.665,-.88),(0,.66,-.80)],.022,'rubber',12,ribs=3)
G_=raw((0,.66,-.82),(1,0,0),(0,.96,-.28))
cyl(G_,0,0,.034,0,.075,'dark',12,.2,.030); cyl(G_,0,.004,.034,.075,.105,'plate',12,.35)
cyl(G_,-.012,.012,.008,.105,.114,'ledr',8); cyl(G_,.014,-.004,.007,.105,.112,'steel',8); block(G_,-.012,-.026,.024,.012,.105,.112,'amber',.003)
# right console: ARM and DRIFT
C=frame((.232,1.06,-.60),(-.085,-1,-.03),(1,-.085,.05),False)
def key(M,name,x,y,w,hh,mat):
    block(M,x-.018,y-.018,w+.036,hh+.036,0,.016,'plate',.010); bolts(M,x-.018,y-.018,w+.036,hh+.036,.016,.005,.009)
    block(M,x-.004,y-.004,w+.008,hh+.008,.016,.017,'rubber',.0005); block(M,x,y,w,hh,.010,.034,mat,.010); mark(name,M,x,y,w,hh,.034)
key(C,'arm',.160,.012,.094,.120,'keyR'); key(C,'drift',.300,.012,.104,.120,'keyO')
greeble(C,.0,.02,.115,.33,0,random.Random(3),.07,.9); greeble(C,.13,.215,.35,.16,0,random.Random(4),.09,.9)
greeble(C,.475,.0,.45,.36,0,random.Random(41),.085,.5)
# left console: throttle
C=frame((.232,1.06,-.60),(-.085,-1,-.03),(1,-.085,.05),True)
block(C,.13,.03,.32,.135,0,.014,'plate',.010); bolts(C,.13,.03,.32,.135,.014,.005,.010,nx=5,ny=2)
block(C,.15,.075,.28,.030,.014,.0145,'rubber',.0003); mark('slot',C,.15,.04,.28,.02,.015)
for i in range(9): block(C,.155+i*.031,.043,.018,.016,.014,.019,'amber' if i>2 else 'off',.002)
for i in range(9): block(C,.155+i*.031,.122,.018,.016,.014,.019,'ledb' if i>2 else 'off',.002)
greeble(C,.0,.02,.115,.33,0,random.Random(13),.07,.9); greeble(C,.13,.18,.35,.19,0,random.Random(14),.09,.9)
greeble(C,.475,.0,.45,.36,0,random.Random(41),.085,.5)
# a potted plant and a taped photo make it somebody's ship
N=raw((-.215,1.115,-.243),(1,0,0),(0,1,0)); cyl(N,0,0,.020,0,.034,'orange',10,.15,.027); cyl(N,0,0,.022,.034,.036,'rubber',10)
rr=random.Random(6)
for i in range(11):
    a=i*2.4; tip=V((-.215+math.cos(a)*rr.uniform(.015,.05),1.115+math.sin(a)*.03,-.243+rr.uniform(.06,.115))); base=V((-.215,1.115,-.21))
    tube([base,(base+tip)/2+V((0,0,.012)),tip],.0045,'green',6)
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
co.rotation_euler=(math.radians(90-8),0,0)
sc.render.engine='CYCLES'; sc.cycles.samples=SAMPLES; sc.cycles.use_denoising=True; sc.cycles.max_bounces=5; sc.cycles.device='CPU'
sc.render.film_transparent=True; sc.render.resolution_x=360*SS; sc.render.resolution_y=780*SS; sc.view_settings.view_transform='Standard'; sc.view_settings.exposure=.35
sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_mode='RGBA'; sc.render.filepath=OUT
from bpy_extras.object_utils import world_to_camera_view as w2c
bpy.context.view_layer.update()
json.dump({k:[[p.x*360,(1-p.y)*780] for p in (w2c(sc,co,V(q)) for q in v)] for k,v in MARK.items()},open(OUT.replace('.png','.json'),'w'))
bpy.ops.render.render(write_still=True)
