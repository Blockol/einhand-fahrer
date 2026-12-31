# Baut alle Autokarosserien und Räder. blender -b --python cars.py -- [typ ...]  -> cars/<typ>.json
import bpy,bmesh,sys,math,json
from mathutils import Vector,Matrix
PAINT,METAL,BURL,LEATHER,CLOTH,PLASTER,RUST,WOOD,CHROME,RUBBER,GLASS,MARK=range(12)
def G(x,y,z): return Vector((x,-z,y))
class B:
    def __init__(s): s.surf={'body':[[],[],[],[]],'rest':[[],[],[],[]],'glow':[[],[],[],[]]}
    def add(s,bm,mats,bevel=.012,seg=2,ang=28,smooth=38):
        """mats: Liste (surface,color,skin,wear) nach material_index"""
        lay=bm.faces.layers.int.new('edge')
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
        if bevel>0:
            es=[e for e in bm.edges if len(e.link_faces)==2 and e.calc_face_angle(0)>math.radians(ang)]
            r=bmesh.ops.bevel(bm,geom=es,offset=bevel,offset_type='OFFSET',segments=seg,profile=.6,affect='EDGES',clamp_overlap=True,loop_slide=True)
            for f in r['faces']: f[lay]=1
        for f in bm.faces: f.smooth=True
        me=bpy.data.meshes.new('m');bm.to_mesh(me);bm.free()
        me.set_sharp_from_angle(angle=math.radians(smooth))
        o=bpy.data.objects.new('m',me);bpy.context.scene.collection.objects.link(o)
        w=o.modifiers.new('w','WEIGHTED_NORMAL');w.keep_sharp=True;w.weight=60
        ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get());m=ev.to_mesh();m.calc_loop_triangles()
        ed=m.attributes['edge'].data;cn=m.corner_normals
        for t in m.loop_triangles:
            su,c,sk,we=mats[min(m.polygons[t.polygon_index].material_index,len(mats)-1)]
            S=s.surf[su];e=ed[t.polygon_index].value
            for li,vi in reversed(list(zip(t.loops,t.vertices))):   # Godot: im Uhrzeigersinn
                p=m.vertices[vi].co;n=cn[li].vector
                S[0]+=[round(p.x,4),round(p.z,4),round(-p.y,4)];S[1]+=[round(n.x,3),round(n.z,3),round(-n.y,3)]
                S[2]+=[*c,1-e*.9];S[3]+=[sk,we]
        ev.to_mesh_clear();bpy.data.objects.remove(o)
    def box(s,p,sz,c,sk=PAINT,we=0,b=.01,rot=(0,0,0),su='rest',seg=2):
        bm=bmesh.new();bmesh.ops.create_cube(bm,size=1)
        from mathutils import Euler
        M=Matrix.Translation(G(*p))@Euler((rot[0],rot[2],rot[1])).to_matrix().to_4x4()@Matrix.Diagonal((sz[0],sz[2],sz[1],1))
        bm.transform(M);s.add(bm,[(su,c,sk,we)],min(b,min(sz)*.4),seg)
    def cyl(s,p,r,h,c,sk=METAL,we=0,axis='x',r2=None,su='rest',n=24,b=.006):
        bm=bmesh.new();bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=h)
        R={'x':Matrix.Rotation(math.pi/2,4,'Y'),'y':Matrix.Identity(4),'z':Matrix.Rotation(math.pi/2,4,'X')}[axis]
        bm.transform(Matrix.Translation(G(*p))@R);s.add(bm,[(su,c,sk,we)],min(b,h*.3),1,50,50)
    def poly(s,pts,off,th,c,sk=GLASS,we=0,r=.05,su='rest',b=.003):
        """Platte aus 4+ Punkten (Godot), abgerundete Ecken, entlang off verschoben"""
        P=[G(*p) for p in pts];o=G(*off).normalized();out=[]
        n=len(P)
        for i in range(n):
            a,bb,d=P[i-1],P[i],P[(i+1)%n];u=(a-bb);v=(d-bb);rr=min(r,u.length*.45,v.length*.45)
            q0=bb+u.normalized()*rr;q1=bb+v.normalized()*rr
            for k in range(5):
                t=k/4;out.append(q0*(1-t)**2+bb*2*t*(1-t)+q1*t*t)
        bm=bmesh.new();lo=[bm.verts.new(p) for p in out];hi=[bm.verts.new(p+o*th) for p in out];m=len(out)
        bm.faces.new(lo);bm.faces.new(hi[::-1])
        for i in range(m): bm.faces.new([lo[i],hi[i],hi[(i+1)%m],lo[(i+1)%m]])
        s.add(bm,[(su,c,sk,we)],b,1,50,50)
    def lathe(s,p,prof,c,sk,we=0,side=1,n=32,sm=40):
        """Profil (Abstand entlang x, Radius) um die x-Achse"""
        bm=bmesh.new();R=[]
        for a,r in prof:
            R.append([bm.verts.new(G(p[0]+a*side,p[1]+r*math.cos(2*math.pi*i/n),p[2]+r*math.sin(2*math.pi*i/n))) for i in range(n)] if r>1e-4 else [bm.verts.new(G(p[0]+a*side,p[1],p[2]))])
        for A,C in zip(R,R[1:]):
            for i in range(n):
                j=(i+1)%n
                if len(A)==1: bm.faces.new([A[0],C[i],C[j]])
                elif len(C)==1: bm.faces.new([A[i],A[j],C[0]])
                else: bm.faces.new([A[i],A[j],C[j],C[i]])
        s.add(bm,[('rest',c,sk,we)],0,1,30,sm)
    # Räder von Verkehrsautos liegen je Achse in eigenen Teilen, damit sie sich drehen können.
    def on_axle(s,z,y,r):
        s.keep=s.surf['rest'];k=f'axle_{z:.3f}_{y:.3f}_{r:.3f}';s.surf['rest']=s.surf.setdefault(k,[[],[],[],[]])
    def off_axle(s): s.surf['rest']=s.keep
    def wheel(s,x,y,z,r,w,side,rim=(.62,.62,.6),we=.35,style='cap'):
        h=w/2
        s.lathe((x,y,z),[(-h,r*.6),(-h,r*.86),(-h*.86,r*.96),(-h*.6,r),(h*.6,r),(h*.86,r*.96),(h,r*.88),(h*1.02,r*.74),(h*.9,r*.66)],(.12,.115,.11),RUBBER,0,side)
        if style=='cap':
            s.lathe((x,y,z),[(h*.86,r*.68),(h*1.0,r*.665),(h*.98,r*.61),(h*.62,r*.55),(h*.62,r*.40),(h*.95,r*.34),(h*1.08,r*.26),(h*1.12,r*.12),(h*1.12,0)],rim,CHROME,we,side)
            for i in range(10):
                a=2*math.pi*i/10
                s.cyl((x+side*h*.66,y+r*.475*math.cos(a),z+r*.475*math.sin(a)),r*.05,.012,(.05,.05,.05),RUBBER,0,'x',n=10,b=0)
        else:
            s.lathe((x,y,z),[(h*.86,r*.68),(h*1.0,r*.66),(h*.9,r*.58),(h*.4,r*.52),(h*.3,0)],(.16,.16,.16),METAL,.2,side)
            for i in range(5):
                a=2*math.pi*i/5
                s.box((x+side*h*.72,y+r*.32*math.cos(a),z+r*.32*math.sin(a)),(.035,r*.62,r*.2),rim,CHROME,we,.01,(a,0,0))
            s.cyl((x+side*h*.85,y,z),r*.15,.05,rim,CHROME,we,'x')
    def save(s,n):
        json.dump(s.surf,open(f'cars/{n}.json','w'));print('CAR',n,{k:len(v[0])//9 for k,v in s.surf.items()})

def shell(b,st,bands,arches,cut=None,cols=None,bevel=.02):
    """st: Liste (z, unten, crease, Gürtel, halbe Breite, Wölbung). bands: Material je Ringabschnitt"""
    bm=bmesh.new();rings=[]
    for z,lo,b1,b2,top,w,crown in st:
        half=[(0,lo),(w-.09,lo),(w-.015,lo+.07),(w,b1),(w-.006,b2),(w-.03,top-.035),(w-.085,top),(w*.5,top+crown*.8),(0,top+crown)]
        ring=half+[(-x,y) for x,y in half[-2:0:-1]]
        rings.append([bm.verts.new(G(x,y,z)) for x,y in ring])
    n=len(rings[0]);bi=[0,0,1,2,3,4,4,4]
    for A,C in zip(rings,rings[1:]):
        for i in range(n):
            j=(i+1)%n;f=bm.faces.new([A[i],A[j],C[j],C[i]]);k=i if i<8 else n-1-i;f.material_index=bi[k]
    for R in(rings[0],rings[-1]):
        # Stirnflächen als Streifen, damit sie eben bleiben
        half=(n+2)//2
        for k in range(half-1):
            a,bb,c,d=R[k],R[k+1],R[(n-k-1)%n],R[(n-k)%n];vs=[]
            for v in(a,bb,c,d):
                if v not in vs: vs.append(v)
            if len(vs)>2:
                f=bm.faces.new(vs);f.material_index=2 if 0<k<4 else 4
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    me=bpy.data.meshes.new('s');bm.to_mesh(me);bm.free()
    for i in range(6): me.materials.append(bpy.data.materials.new(str(i)))
    o=bpy.data.objects.new('s',me);bpy.context.scene.collection.objects.link(o)
    def sub(c,mat):
        cm=bpy.data.meshes.new('c');c.to_mesh(cm);c.free()
        for i in range(6): cm.materials.append(me.materials[i])
        for p in cm.polygons: p.material_index=5
        q=bpy.data.objects.new('c',cm);bpy.context.scene.collection.objects.link(q);q.hide_render=True
        m=o.modifiers.new('b','BOOLEAN');m.operation='DIFFERENCE';m.object=q;m.solver='EXACT'
    for z,y,r,w in arches:
        for sd in(-1,1):
            c=bmesh.new();bmesh.ops.create_cone(c,cap_ends=True,segments=36,radius1=r,radius2=r,depth=.5);c.transform(Matrix.Translation(G(sd*(w+.0),y,z))@Matrix.Rotation(math.pi/2,4,'Y'));sub(c,5)
    if cut:
        p,sz=cut;c=bmesh.new();bmesh.ops.create_cube(c,size=1);c.transform(Matrix.Translation(G(*p))@Matrix.Diagonal((sz[0],sz[2],sz[1],1)));sub(c,5)
    ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get());bm=bmesh.new();bm.from_mesh(ev.to_mesh())
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0005)
    b.add(bm,bands+[('rest',(.05,.05,.055),RUBBER,0)],bevel,2,24,30)
def arch(b,x,y,z,r,sd,c,sk=PAINT,we=0,su='body',t=.022,a0=-14):
    """Radlauf-Lippe als flacher Bogen"""
    bm=bmesh.new();R=[]
    for i in range(25):
        a=math.radians(a0+(180-2*a0)*i/24);u=(math.cos(a),math.sin(a));R.append([bm.verts.new(G(x+sd*dx,y+u[1]*q,z+u[0]*q)) for dx,q in((-.02,r-.012),(t,r-.012),(t,r+.035),(-.02,r+.05))])
    for A,C in zip(R,R[1:]):
        for i in range(4): bm.faces.new([A[i],A[(i+1)%4],C[(i+1)%4],C[i]])
    bm.faces.new(R[0]);bm.faces.new(R[-1]);b.add(bm,[(su,c,sk,we)],.006,1,40,40)
def cabin(b,z0,z1,z2,z3,y0,y1,w0,w1,we,split,glass=(.10,.14,.15),su='body',c=(1,1,1),trim=True):
    bm=bmesh.new();v=lambda s,z,y,w:bm.verts.new(G(s*w,y,z))
    P=[(z0,y0,w0),(z1,y1,w1),(z2,y1,w1),(z3,y0,w0)];m=[(z1+z2)/2]
    L=[v(-1,z,y,w) for z,y,w in P];R=[v(1,z,y,w) for z,y,w in P];tl=v(-1,m[0],y1+.012,w1);tr=v(1,m[0],y1+.012,w1)
    bm.faces.new(L[:2]+[tl]+L[2:]);bm.faces.new((R[:2]+[tr]+R[2:])[::-1])
    bm.faces.new([L[0],R[0],R[1],L[1]]);bm.faces.new([L[2],R[2],R[3],L[3]]);bm.faces.new([L[1],R[1],tr,tl]);bm.faces.new([tl,tr,R[2],L[2]]);bm.faces.new([L[3],R[3],R[0],L[0]])
    b.add(bm,[(su,c,PAINT,we)],.045,3,24,40)
    lerp=lambda a,q,t:a+(q-a)*t
    rub=(.05,.05,.055)
    def at(z_lo,z_hi,t,sd): # Punkt auf der Seitenfläche
        return (sd*lerp(w0,w1,t),lerp(y0,y1,t),lerp(z_lo,z_hi,t))
    for (za,zb),d in(((z0,z1),-1),((z3,z2),1)):
        dy=y1-y0;dz=zb-za;n=(0,abs(dz)/math.hypot(dy,dz),d*dy/math.hypot(dy,dz))
        for g,lo,hi,off,col,sk in((0,.05,.93,.001,rub,RUBBER),(.022,.09,.89,.004,glass,GLASS)):
            pts=[(s*(lerp(w0,w1,t)-.075-g),lerp(y0,y1,t),lerp(za,zb,t)) for s,t in((-1,lo),(1,lo),(1,hi),(-1,hi))]
            b.poly([tuple(q[i]+n[i]*off for i in range(3)) for q in pts],n,.004,col,sk,0,.05)
    for sd in(-1,1):
        n=(sd,(w0-w1)/(y1-y0),0)
        zs=[None]+split+[None]
        for i in range(len(zs)-1):
            for g,lo,hi,off,col,sk in((0,.05,.92,.0,rub,RUBBER),(.018,.085,.885,.004,glass,GLASS)):
                a0=at(z0,z1,lo,sd)[2]+.10+g if zs[i] is None else zs[i]+.03+g
                a1=at(z0,z1,hi,sd)[2]+.06+g if zs[i] is None else zs[i]+.03+g
                e0=at(z3,z2,lo,sd)[2]-.10-g if zs[i+1] is None else zs[i+1]-.03-g
                e1=at(z3,z2,hi,sd)[2]-.07-g if zs[i+1] is None else zs[i+1]-.03-g
                pts=[(sd*(lerp(w0,w1,lo)+off),lerp(y0,y1,lo),a0),(sd*(lerp(w0,w1,lo)+off),lerp(y0,y1,lo),e0),(sd*(lerp(w0,w1,hi)+off),lerp(y0,y1,hi),e1),(sd*(lerp(w0,w1,hi)+off),lerp(y0,y1,hi),a1)]
                b.poly(pts,n,.005,col,sk,0,.035)
        if trim: b.box((sd*(w0+.004),y0+.012,(z0+z3)/2+.02),(.014,.018,(z3-z0)-.12),(.62,.62,.6),CHROME,.25,.004)
        # Regenrinne
        b.box((sd*(w1+.006),y1-.035,(z1+z2)/2),(.02,.016,z2-z1+.05),(.62,.62,.6) if trim else (1,1,1),CHROME if trim else PAINT,.25,.004,(0,0,0),'rest' if trim else su)
def lights(b,w,l,y,style='rect',tail='wide',gr=(.10,.10,.10)):
    for s in(-1,1):
        x=s*(w-.27)
        b.box((x,y,-l-.004),(.40,.21,.05),(.62,.62,.6),CHROME,.2,.012)
        if style=='round':
            b.cyl((x+s*.03,y,-l-.03),.088,.05,(.75,.75,.72),CHROME,.1,'z');b.cyl((x+s*.03,y,-l-.052),.074,.03,(.93,.92,.84),GLASS,0,'z',.055,'glow')
            b.box((x-s*.115,y,-l-.03),(.07,.16,.02),(.9,.45,.08),GLASS,0,.006,su='glow')
        else:
            b.box((x-s*.03,y,-l-.03),(.27,.155,.03),(.93,.92,.84),GLASS,0,.012,su='glow');b.box((x+s*.145,y,-l-.026),(.05,.155,.03),(.85,.38,.07),GLASS,0,.008,su='glow')
        # Blinker um die Ecke
        b.box((s*(w-.012),y,-l+.09),(.03,.15,.12),(.62,.20,.06),GLASS,0,.008,su='glow')
        if tail=='tall': hs=[(s*(w-.075),y+.08,.10,.34)]
        else: hs=[(s*(w-.25),y+.03,.38,.17)]
        for tx,ty,tw,th in hs:
            b.box((tx,ty,l),(tw+.03,th+.03,.03),(.55,.55,.53),CHROME,.25,.008);b.box((tx,ty+th*.13,l+.014),(tw,th*.68,.025),(.72,.045,.03),GLASS,0,.008,su='glow')
            b.box((tx,ty-th*.36,l+.014),(tw,th*.22,.025),(.8,.36,.08),GLASS,0,.006,su='glow')
    gw=2*(w-.27)-.42
    b.box((0,y,-l+.0),(gw,.21,.03),(.035,.035,.035),RUBBER,0,.004)
    for i in range(7): b.box((0,y-.082+i*.0275,-l-.02),(gw,.012,.02),gr,METAL,.25,.003)
def common(b,w,l,axle,r,belt,top,we,handles,doors,y0=.3,trimcol=(.10,.10,.105),bump=(.20,.165,.13),plate=True,hood=None):
    dark=(.06,.06,.065)
    for z,s2 in((-l-.05,-1),(l+.05,1)):
        b.box((0,.42,z),(2*w+.03,.17,.15),bump,METAL,.5,.035,seg=3);b.box((0,.42,z+s2*.075),(2*w-.04,.045,.02),dark,RUBBER,0,.006)
        for s in(-1,1): b.box((s*(w-.01),.42,z-s2*.13),(.06,.15,.2),bump,METAL,.5,.02)
    if plate:
        b.box((0,.43,-l-.135),(.34,.15,.012),(.80,.79,.70),PAINT,.25,.004);b.box((0,.62,l+.02),(.34,.15,.012),(.80,.79,.70),PAINT,.25,.004)
        for q in(-l-.143,l+.028):
            for i in range(6): b.box((-.105+i*.042,.43 if q<0 else .62,q),(.022,.065,.004),(.10,.16,.12),PAINT,0,.001)
    for s in(-1,1):
        for z in doors: b.box((s*(w-.004),(belt+y0)/2+.05,z),(.012,belt-y0-.12,.010),(.02,.02,.02),RUBBER,0,0)
        for z in handles: b.box((s*(w+.012),belt-.115,z),(.03,.022,.15),(.66,.66,.64),CHROME,.2,.007)
        for z in(-axle,axle):
            if w!=.83: b.on_axle(z,r,r);b.wheel(s*(w-.115),r,z,r,.22,s);b.off_axle()
    b.box((0,y0-.02,0),(2*w-.24,.14,2*l-.5),dark,RUBBER,0,.02)
    b.cyl((w*.55,.24,l+.06),.032,.16,(.35,.30,.26),METAL,.6,'z')
def mirrors(b,w,z,y):
    for s in(-1,1): b.box((s*(w+.035),y-.045,z+.02),(.1,.03,.05),(.5,.5,.5),METAL,.3,.01);b.box((s*(w+.105),y+.01,z),(.18,.115,.07),(1,1,1),PAINT,.35,.025,su='body',seg=3)
def wipers(b,z,y,ang):
    for x in(-.42,.12): b.box((x+.17,y+.045,z+.035),(.46,.012,.014),(.04,.04,.04),RUBBER,0,.003,(-ang,0,.13))

def plate(b,y,z,d):
    """Blaues Kennzeichen mit erhabener gelber Schrift. d: 1 nach hinten, -1 nach vorn"""
    BL=(.045,.20,.78);YE=(1.,.74,.06);W,H=.36,.175
    b.box((0,y,z),(W,H,.010),BL,PAINT,.10,.004);z+=d*.005
    for sx in(-1,1):
        b.box((sx*(W/2-.004),y,z),(.005,H-.006,.005),(.045,.18,.60),PAINT,.1,.002);b.box((0,y+sx*(H/2-.004),z),(W-.006,.005,.005),(.045,.18,.60),PAINT,.1,.002)
        for q in(-.074,.076): b.cyl((sx*.108,y+q,z+d*.001),.0045,.004,(.55,.55,.53),CHROME,.3,'z',n=10,b=0)
    for text,wide,high,oy,th in(('CALIFORNIA',.180,.021,.052,.0017),('S967238',.318,.092,-.021,.0052)):
        step=wide/len(text);gw=step*.74
        for n,ch in enumerate(text):
            for pts,loop in GLYPH[ch]:
                P=[Vector((-wide/2+step*(n+.5)+(x-.5)*gw,(v-.5)*high,0)) for x,v in pts];m=len(P);path=[]
                if m==2: path=[P[0],P[1]]
                else:
                    for i in range(m if loop else m-1):
                        g=lambda k:P[k%m] if loop else P[max(0,min(m-1,k))]
                        p0,p1,p2,p3=g(i-1),g(i),g(i+1),g(i+2)
                        for k in range(4):
                            t=k/4;path.append(.5*((2*p1)+(p2-p0)*t+(2*p0-5*p1+4*p2-p3)*t*t+(3*p1-p0-3*p2+p3)*t**3))
                    if not loop: path.append(P[-1])
                bm=bmesh.new();R=[];q=len(path)
                for i,c in enumerate(path):
                    u=(path[(i+1)%q] if loop or i<q-1 else c)-(path[i-1] if loop or i>0 else c);side=Vector((-u.y,u.x,0)).normalized();ring=[]
                    for k in range(8):
                        w=2*math.pi*k/8;v=c+side*math.cos(w)*th;ring.append(bm.verts.new(G(d*v.x,y+oy+v.y,z+d*(.0005+max(0,math.sin(w))*min(th,.004)))))
                    R.append(ring)
                for A,C in zip(R,R[1:]+(R[:1] if loop else [])):
                    for k in range(8): bm.faces.new([A[k],A[(k+1)%8],C[(k+1)%8],C[k]])
                if not loop: bm.faces.new(R[0]);bm.faces.new(R[-1])
                b.add(bm,[('rest',YE,PAINT,0)],0,1,60,60)
# Striche der Kennzeichenschrift im Einheitskasten: (Punkte, geschlossen)
GLYPH={'S':[([(.92,.80),(.75,.97),(.3,.97),(.08,.78),(.25,.6),(.8,.38),(.92,.2),(.7,.03),(.25,.03),(.08,.18)],0)],
'9':[([(.5,.98),(.13,.87),(.12,.64),(.5,.52),(.88,.64),(.88,.87)],1),([(.89,.72),(.74,.40),(.30,.02)],0)],
'6':[([(.5,.48),(.12,.36),(.12,.13),(.5,.02),(.88,.13),(.88,.36)],1),([(.11,.28),(.28,.62),(.72,.98)],0)],
'7':[([(.06,.97),(.94,.97)],0),([(.93,.97),(.62,.5),(.44,.02)],0)],
'2':[([(.08,.78),(.25,.97),(.72,.97),(.92,.78),(.72,.46),(.1,.03)],0),([(.1,.03),(.94,.03)],0)],
'3':[([(.08,.8),(.3,.97),(.72,.97),(.92,.77),(.75,.56),(.40,.52)],0),([(.40,.52),(.78,.48),(.94,.25),(.72,.03),(.28,.03),(.06,.2)],0)],
'8':[([(.5,.98),(.16,.87),(.16,.64),(.5,.53),(.84,.64),(.84,.87)],1),([(.5,.53),(.09,.40),(.09,.14),(.5,.02),(.91,.14),(.91,.40)],1)],
'C':[([(.9,.8),(.6,.98),(.2,.85),(.1,.5),(.2,.15),(.6,.02),(.9,.2)],0)],'A':[([(.05,0),(.5,1)],0),([(.5,1),(.95,0)],0),([(.22,.35),(.78,.35)],0)],
'L':[([(.15,1),(.15,0)],0),([(.15,0),(.85,0)],0)],'I':[([(.5,1),(.5,0)],0)],'F':[([(.15,1),(.15,0)],0),([(.15,1),(.88,1)],0),([(.15,.52),(.72,.52)],0)],
'O':[([(.5,1),(.12,.82),(.12,.18),(.5,0),(.88,.18),(.88,.82)],1)],'R':[([(.12,1),(.12,0)],0),([(.12,1),(.7,.98),(.9,.76),(.7,.52),(.12,.5)],0),([(.45,.5),(.92,0)],0)],
'N':[([(.12,0),(.12,1)],0),([(.12,1),(.88,0)],0),([(.88,0),(.88,1)],0)]}
def bus():
    """Der Kastenwagen als zweites Spielerauto: schwarz, oben grau, dazwischen ein roter Streifen, der zum Heck ansteigt."""
    BK=(.135,.142,.156);GR=(.46,.485,.50);RD=(.74,.060,.040);RUB=(.05,.05,.055);DK=(.075,.077,.08);CR=(.70,.70,.68);GL=(.13,.18,.20)
    w,l,ax=.93,2.28,(-1.45,1.40);r=.365;we=.16
    # z, unten, Gürtel, Dach, Breite unten, Breite oben, Wölbung, Abfall an der Dachkante
    st=[(-l,.42,.88,.98,.87,.86,0,0),(-l+.05,.36,.90,1.04,.91,.90,.006,.004),(-1.80,.36,.95,1.105,.93,.92,.015,.006),(-1.40,.36,1.0,1.17,.93,.915,0,0),
        (-.80,.36,1.12,1.93,.93,.80,0,0),(-.55,.36,1.12,1.965,.93,.80,.02,.015),(0,.36,1.12,1.975,.93,.80,.035,.02),(1.2,.36,1.12,1.975,.93,.80,.035,.02),(2.05,.36,1.12,1.965,.925,.80,.03,.02),(2.22,.36,1.12,1.93,.915,.79,.015,.015),(l,.42,1.12,1.86,.89,.765,0,.01)]
    bm=bmesh.new();rings=[]
    for z,lo,be,top,a,c,cr,dr in st:
        half=[(0,lo),(a-.09,lo),(a-.015,lo+.07),(a,.68),(a-.003,be),(c+(a-c)*.10,top-(top-be)*.13),(c-.07,top-dr),(c*.5,top+cr*.8),(0,top+cr)]
        rings.append([bm.verts.new(G(x,y,z)) for x,y in half+[(-x,y) for x,y in half[-2:0:-1]]])
    n=len(rings[0])
    for A,C in zip(rings,rings[1:]):
        for i in range(n):
            j=(i+1)%n;k=i if i<8 else n-1-i;f=bm.faces.new([A[i],A[j],C[j],C[i]]);f.material_index=4 if k<2 else 0
    for R in(rings[0],rings[-1]):
        half=(n+2)//2
        for k in range(half-1):
            vs=[]
            for v in(R[k],R[k+1],R[(n-k-1)%n],R[(n-k)%n]):
                if v not in vs: vs.append(v)
            if len(vs)>2: bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    me=bpy.data.meshes.new('s');bm.to_mesh(me);bm.free()
    for i in range(6): me.materials.append(bpy.data.materials.new(str(i)))
    o=bpy.data.objects.new('s',me);bpy.context.scene.collection.objects.link(o)
    def sub(c):
        cm=bpy.data.meshes.new('c');c.to_mesh(cm);c.free()
        for i in range(6): cm.materials.append(me.materials[i])
        for q in cm.polygons: q.material_index=5
        q=bpy.data.objects.new('c',cm);bpy.context.scene.collection.objects.link(q);q.hide_render=True
        m=o.modifiers.new('b','BOOLEAN');m.operation='DIFFERENCE';m.object=q;m.solver='EXACT'
    for z in ax:
        for sd in(-1,1):
            c=bmesh.new();bmesh.ops.create_cone(c,cap_ends=True,segments=36,radius1=r+.085,radius2=r+.085,depth=.5);c.transform(Matrix.Translation(G(sd*w,r,z))@Matrix.Rotation(math.pi/2,4,'Y'));sub(c)
    c=bmesh.new();bmesh.ops.create_cube(c,size=1);c.transform(Matrix.Translation(G(0,1.0,-1.785))@Matrix.Diagonal((1.36,.70,.90,1)));sub(c)
    ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get());bm=bmesh.new();bm.from_mesh(ev.to_mesh());bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0005)
    # Streifen: waagerecht bis zur Tür, dann schräg hinauf zur hinteren Dachkante, dabei breiter
    z0,z1=-.30,1.95
    def cut(za,ya,zb,yb):
        d=Vector((0,-(zb-za),yb-ya)).normalized();no=Vector((1,0,0)).cross(d)
        bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=G(0,ya,za),plane_no=no,dist=.0001)
    L=((-9,.985,z0,.985,z1,1.72),(-9,1.035,z0,1.035,z1,2.02))
    for za,ya,zb,yb,zc,yc in L: cut(za,ya,zb,yb);cut(zb,yb,zc,yc)
    def line(q,z): return q[1] if z<z0 else q[3]+(z-z0)/(z1-z0)*(q[5]-q[3])
    for f in bm.faces:
        if f.material_index in(4,5): continue
        c=f.calc_center_median();z,y=-c.y,c.z
        f.material_index=1 if y>line(L[1],z) else (2 if y>line(L[0],z) else 0)
        if abs(c.x)<.70 and y>1.90: f.material_index=1
    b=B();P=lambda c,q=we:('rest',c,PAINT,q)
    b.add(bm,[P(BK),P(GR),P(RD,.22),P(BK),('rest',DK,RUBBER,0),('rest',RUB,RUBBER,0)],.018,2,24,30)
    # Radläufe, Schweller, Frontschürze
    for s in(-1,1):
        for z in ax: arch(b,s*w,r,z,r+.085,s,BK,PAINT,.25,'rest',.055,-8)
        b.box((s*(w-.0),.33,(ax[0]+ax[1])/2),(.13,.09,ax[1]-ax[0]-.98),BK,PAINT,.35,.025);b.box((s*(w+.055),.385,(ax[0]+ax[1])/2),(.05,.012,ax[1]-ax[0]-1.0),(.34,.34,.33),METAL,.4,.004)
    b.box((0,.40,-l-.05),(1.88,.20,.17),BK,PAINT,.35,.04,seg=3);b.box((0,.27,-l+.03),(1.70,.14,.12),DK,PLASTER,.2,.04);b.box((0,.47,l+.075),(1.90,.15,.17),(.135,.142,.155),METAL,.5,.030,seg=3);b.box((0,.555,l+.07),(1.84,.012,.12),(.24,.25,.26),METAL,.45,.004);b.box((0,.43,l+.155),(.36,.17,.03),(.10,.105,.115),METAL,.5,.012)
    for x in(-.78,-.52,-.28,.28,.52,.78): b.cyl((x,.47,l+.163),.013,.012,(.42,.42,.42),CHROME,.3,'z',n=10,b=.002)
    b.box((0,.30,0),(1.6,.14,2*l-.5),DK,RUBBER,0,.02)
    for s in(-1,1): b.box((s*.60,.255,-l-.115),(.22,.085,.05),(.09,.09,.09),METAL,.2,.012);b.box((s*.60,.255,-l-.146),(.19,.062,.02),(.95,.58,.08),GLASS,0,.008,su='glow')
    # Grill, doppelte eckige Scheinwerfer, zwei Zusatzlampen, Blinker
    zf=-l-.004
    b.box((0,.745,zf),(1.02,.30,.03),(.025,.025,.027),RUBBER,0,.004)
    for i in range(8): b.box((0,.622+i*.035,zf-.02),(1.02,.013,.022),(.30,.30,.31),METAL,.25,.003)
    b.box((0,.745,zf-.028),(.19,.040,.012),RD,PAINT,.15,.004)
    for s in(-1,1):
        b.box((s*.665,.745,zf-.004),(.27,.32,.05),CR,CHROME,.25,.012)
        for y in(.822,.668): b.box((s*.665,y,zf-.030),(.225,.125,.03),(.93,.92,.84),GLASS,0,.012,su='glow')
        b.box((s*.33,.70,zf-.045),(.16,.09,.05),(.12,.12,.12),METAL,.2,.012);b.box((s*.33,.70,zf-.074),(.135,.068,.015),(.95,.94,.86),GLASS,0,.006,su='glow')
        b.box((s*(w-.022),.78,-l+.13),(.04,.10,.16),(.85,.34,.06),GLASS,0,.008,su='glow')
    # Rammschutz aus Rohr
    zb=-l-.21
    for y,h in((.92,.80),(.60,.80)): b.cyl((0,y,zb),.021,2*h,DK,METAL,.3,'x',n=14)
    for x in(-.80,-.40,.40,.80): b.cyl((x,.66,zb),.021,.54,DK,METAL,.3,'y',n=14)
    for s in(-1,1): b.cyl((s*.80,.92,-l-.09),.021,.24,DK,METAL,.3,'z',n=14);b.cyl((s*.40,.42,-l-.12),.021,.18,DK,METAL,.3,'z',n=14)
    plate(b,.425,-l-.143,-1)
    # Frontscheibe in der Schräge zwischen Haube und Dach
    lerp=lambda a,q,t:a+(q-a)*t
    y0,y1,za,zb=1.17,1.93,-1.40,-.80;h=math.hypot(y1-y0,zb-za);N=(0,(zb-za)/h,-(y1-y0)/h)
    for g,lo,hi,off,c,sk in((0,.05,.93,.001,RUB,RUBBER),(.022,.085,.90,.004,GL,GLASS)):
        q=[(s*(lerp(.915,.80,t)-.075-g),lerp(y0,y1,t),lerp(za,zb,t)) for s,t in((-1,lo),(1,lo),(1,hi),(-1,hi))]
        b.poly([tuple(v[i]+N[i]*off for i in range(3)) for v in q],N,.005,c,sk,0,.06)
    for x in(-.44,.14): b.box((x+.18,1.205,-1.385),(.50,.012,.014),(.04,.04,.04),RUBBER,0,.003,(-.9,0,.10))
    b.box((0,1.176,-1.445),(1.3,.012,.05),(.03,.03,.03),RUBBER,0,.003)
    # Türfenster, dazu hinten zwei Scheiben. Die Seiten sind geschlossen wie bei einem Lieferwagen.
    side=lambda y:lerp(.927,.813,(y-1.12)/.744)
    for s in(-1,1):
        n=(s,.15,0)
        for g,off,c,sk in((0,.0,RUB,RUBBER),(.020,.004,GL,GLASS)):
            q=[(1.17+g,-1.02+g*1.4),(1.17+g,.02-g),(1.80-g,.02-g),(1.80-g,-.70+g*1.2)]
            b.poly([(s*(side(y)+off),y,z) for y,z in q],n,.005,c,sk,0,.045)
            # Heckfenster: große abgerundete Scheiben mit grauem Dichtungsrahmen
            q=[(.07+g*1.3,1.17+g*1.3),(.715-g*1.3,1.17+g*1.3),(.675-g*1.3,1.77-g*1.3),(.07+g*1.3,1.77-g*1.3)]
            b.poly([(s*x,y,l+off*1.2) for x,y in q],(0,0,1),.008,(.34,.36,.38) if sk==RUBBER else c,sk,0,.09)
        b.box((s*(side(1.48)+.010),1.485,-.80),(.016,.60,.022),(.06,.06,.06),RUBBER,0,.004,(0,0,s*.152))
        # Türfugen, Sicken, Griffe
        for z in(-1.06,.05,.66): b.box((s*(w-.003),.74,z),(.012,.60,.010),(.015,.015,.015),RUBBER,0,0)
        for z in(.05,.66): b.box((s*(side(1.46)-.002),1.46,z),(.012,.72,.010),(.015,.015,.015),RUBBER,0,0,(0,0,s*.152))
        b.box((s*(w+.001),.70,.25),(.016,.020,3.1),(.10,.10,.105),METAL,.3,.005)
        b.box((s*(w-.004),1.13,.98),(.016,.014,2.35),(.10,.10,.105),METAL,.3,.004)
        for z in(-.10,.20): b.box((s*(w+.012),1.075 if z<0 else 1.10,z),(.03,.034,.15),CR,CHROME,.2,.008)
        # Regenrinne, Rücklichter, Spiegel
        b.box((s*.822,1.895,.62),(.022,.018,2.8),(.09,.09,.095),METAL,.3,.005)
        b.box((s*.800,.86,l+.004),(.165,.215,.035),CR,CHROME,.2,.012);b.box((s*.800,.893,l+.020),(.138,.118,.025),(.72,.045,.03),GLASS,0,.008,su='glow');b.box((s*.800,.795,l+.020),(.138,.058,.025),(.72,.70,.66),GLASS,0,.008,su='glow')
        b.box((s*(w-.012),.86,1.98),(.03,.085,.17),CR,CHROME,.2,.008);b.box((s*(w+.004),.86,1.98),(.02,.060,.14),(.72,.05,.03),GLASS,0,.006,su='glow')
        # Türkanten außen und je zwei Scharniere
        b.box((s*.700,.86,l+.003),(.010,.70,.012),(.015,.015,.015),RUBBER,0,0)
        for y in(1.10,.60): b.box((s*.705,y,l+.014),(.075,.060,.028),BK,METAL,.4,.008);b.cyl((s*.700,y,l+.028),.011,.075,(.22,.22,.22),METAL,.3,'y',n=10)
        b.box((s*(w+.03),1.20,-.95),(.13,.03,.05),(.3,.3,.3),METAL,.3,.01);b.box((s*(w+.125),1.27,-.97),(.20,.21,.085),GR,PAINT,.3,.035,seg=3);b.box((s*(w+.125),1.27,-.923),(.165,.175,.01),(.55,.58,.60),CHROME,.05,.008)
    b.box((0,1.12,l+.003),(.012,1.35,.012),(.015,.015,.015),RUBBER,0,0);b.box((.13,1.03,l+.010),(.17,.055,.014),(.10,.10,.10),METAL,.2,.008);b.box((.13,1.035,l+.030),(.15,.022,.022),CR,CHROME,.2,.007);b.cyl((.07,.965,l+.010),.012,.014,CR,CHROME,.2,"z",n=12);b.box((-.52,.60,l+.010),(.17,.030,.010),RD,PAINT,.15,.004)
    plate(b,.43,l+.176,1)
    # Roter Bügel hinten auf dem Dach: Querflügel mit zwei nach vorn auslaufenden Schenkeln
    b.box((0,2.175,2.06),(1.20,.070,.30),RD,PAINT,.22,.03,(.10,0,0),seg=3);b.box((0,1.955,2.17),(1.58,.045,.20),RD,PAINT,.25,.015,(.18,0,0))
    for s in(-1,1):
        # Trapezförmige Wangen, die nach außen abfallen und nach vorn auslaufen
        bm=bmesh.new();A=[(.80,1.93,2.24),(.81,1.955,1.02),(.70,1.985,1.02),(.60,1.985,1.10),(.60,1.985,2.22)];C=[(.70,2.14,2.23),(.775,1.985,1.03),(.70,2.000,1.04),(.55,2.12,1.86),(.55,2.20,2.21)]
        lo=[bm.verts.new(G(s*x,y,z)) for x,y,z in A];hi=[bm.verts.new(G(s*x,y,z)) for x,y,z in C];bm.faces.new(lo);bm.faces.new(hi[::-1])
        for i in range(5): bm.faces.new([lo[i],lo[(i+1)%5],hi[(i+1)%5],hi[i]])
        b.add(bm,[P(RD,.22)],.025,3,24,40)
    # Lampenreihe vorn auf dem Dach: außen weiß, innen gelb. Dazu drei Antennen.
    b.cyl((0,2.005,-.60),.012,1.30,DK,METAL,.3,'x',n=10)
    for x,c in((-.57,(.95,.94,.86)),(-.24,(.98,.55,.07)),(.24,(.98,.55,.07)),(.57,(.95,.94,.86))):
        b.box((x,2.055,-.60),(.20,.115,.085),(.40,.40,.39) if abs(x)>.4 else (.10,.10,.10),CHROME if abs(x)>.4 else METAL,.2,.018);b.box((x,2.055,-.648),(.17,.085,.02),c,GLASS,0,.01,su='glow')
    for x,z,h in((-.35,.5,.72),(.40,.9,.85),(-.45,1.35,.6)): b.cyl((x,2.0+h/2,z),.0045,h,(.12,.12,.12),METAL,.2,'y',n=8,b=0);b.cyl((x,2.01,z),.016,.04,DK,RUBBER,0,'y',n=12)
    b.cyl((w*.55,.24,l+.06),.036,.18,(.35,.30,.26),METAL,.6,'z')
    # Motorraum
    b.box((0,.56,-1.785),(1.34,.04,.88),(.10,.10,.10),METAL,.5,.005);b.box((-.46,.70,-1.98),(.26,.2,.2),(.10,.12,.13),LEATHER,0,.02);b.box((-.46,.70,-1.60),(.26,.2,.26),(.62,.60,.50),LEATHER,0,.03);b.box((.48,.70,-1.62),(.2,.2,.3),(.16,.15,.14),METAL,.4,.03)
    b.save('bus')
    # Haube: Ursprung am Scharnier vor der Scheibe
    h=B();bm=bmesh.new();R=[]
    for z,y,x in((-.872,-.006,.70),(-.80,.006,.725),(-.40,.014,.735),(-.01,.004,.735)):
        half=[(0,-.03),(x-.01,-.03),(x,-.006),(x-.012,y),(x*.5,y+.010),(0,y+.012)];R.append([bm.verts.new(G(px,py,z)) for px,py in half+[(-px,py) for px,py in half[-2:0:-1]]])
    m=len(R[0])
    for A,C in zip(R,R[1:]):
        for i in range(m): bm.faces.new([A[i],A[(i+1)%m],C[(i+1)%m],C[i]])
    bm.faces.new(R[0]);bm.faces.new(R[-1]);h.add(bm,[P(GR)],.006,2,30,34)
    for s in(-1,1): h.box((s*.34,.028,-.43),(.040,.014,.74),GR,PAINT,we,.006,(0,s*.05,0))
    for i in range(18): h.box((-.42+i*.05,.021,-.07),(.034,.006,.030),(.03,.03,.03),RUBBER,0,.002)
    h.save('bus_hood')
    # Rad: rote Turbinenfelge, helle Schrift auf der Flanke. Radius .33 wie alle Räder, das Auto vergrößert es.
    k=B();r=.33;h2=.12
    for sd in(-1,1):
        k.lathe((0,0,0),[(0,r),(h2*.6,r),(h2*.88,r*.965),(h2,r*.88),(h2*1.02,r*.76),(h2*.9,r*.69)],(.10,.098,.095),RUBBER,0,sd)
        k.lathe((0,0,0),[(h2*.86,r*.71),(h2*1.02,r*.695),(h2*.98,r*.635),(h2*.45,r*.60),(h2*.40,0)],RD,PAINT,.15,sd,40)
        k.cyl((sd*h2*.44,0,0),r*.585,.02,(.035,.035,.036),METAL,.2,'x',n=40,b=0)
        for i in range(14):
            a=2*math.pi*i/14;k.box((sd*h2*.70,r*.42*math.cos(a),r*.42*math.sin(a)),(.045,r*.40,r*.050),RD,PAINT,.15,.004,(a,0,0))
        k.cyl((sd*h2*.80,0,0),r*.22,.055,(.05,.05,.052),METAL,.2,'x');k.cyl((sd*h2*1.05,0,0),r*.10,.02,RD,PAINT,.1,'x')
        for g in(0,math.pi):
            for i in range(9):
                a=g+(i-4)*.125;k.box((sd*h2*1.025,r*.815*math.cos(a),r*.815*math.sin(a)),(.003,r*.085,r*.055),(.66,.65,.60),PAINT,.2,.001,(a,0,0))
    k.save('bus_wheel')
BODY=lambda we:('body',(1,1,1),PAINT,we)
def car(t):
    b=B()
    if t in('hatch','sedan','suv','police','player','wagon'):
        P=dict(hatch=(.85,1.95,.95,1.44,.26),sedan=(.9,2.3,.93,1.42,.30),police=(.93,2.3,.95,1.46,.05),suv=(.96,2.3,1.08,1.76,.32),player=(.83,1.93,.97,1.52,.52))[t]
        w,l,belt,top,we=P;axle=l*.62 if t!='player' else 1.21;r=.33 if t!='suv' else .37;lo=.27;c1=.50;c2=belt-.13
        if t=='player': c1,c2=.44,.80
        hz=-l*.40 if t!='player' else -.90;hf=belt-.17 if t!='suv' else belt-.10
        if t=='player': hf=.83
        tail=belt-.02
        st=[(-l,lo+.06,min(c1,hf-.18),min(c2,hf-.08),hf-.02,w-.035,.0),(-l+.10,lo,c1,min(c2,hf-.07),hf,w-.008,.012),(-l*.62,lo,c1,min(c2,hf-.03),(hf+belt)/2-.01,w,.02),(hz,lo,c1,c2,belt-.005,w,.02),(0,lo,c1,c2,belt,w,.0),(l*.6,lo,c1,c2,belt,w,.0),(l-.08,lo,c1,c2,tail,w-.01,.0),(l,lo+.06,c1,c2-.01,tail-.03,w-.03,.0)]
        wood=t=='player'
        bands=[('rest',(.07,.07,.075),RUBBER,0),BODY(we+.12) if not wood else ('rest',(.13,.20,.21),PAINT,.55),('rest',(1.12,1.22,1.15),BURL,.30) if wood else BODY(we),BODY(we),BODY(we)]
        shell(b,st,bands,[(-axle,r,r+.075,w),(axle,r,r+.075,w)],((0,.95,-1.375),(1.32,1.06,.99)) if t=='player' else None)
        for s in(-1,1):
            for z in(-axle,axle): arch(b,s*w,r,z,r+.075,s,(1,1,1) if not wood else (.66,.50,.27),PAINT,we+.1,'body' if not wood else 'rest')
        back={'hatch':(l-.62,l-.06),'suv':(l-.32,l-.06),'police':(l-1.25,l-.72),'sedan':(l-1.25,l-.72),'player':(1.52,1.86)}[t]
        cz1={'player':-.28,'suv':-l*.17,'hatch':-l*.10}.get(t,-l*.08)
        wi=w-.045 if t!='player' else .785;wt=w*.76 if t!='player' else .66
        span=(cz1+back[0])/2;split={'hatch':[.30],'sedan':[.34],'police':[.34],'suv':[.12,1.12],'player':[.30,.95]}[t]
        cabin(b,hz+.01,cz1,back[0],back[1],belt-.01,top,wi,wt,we*.8,split)
        tl='tall' if t in('suv','player','hatch') else 'wide'
        lights(b,w,l,hf-.16 if t!='player' else .665,'round' if t in('player','hatch') else 'rect',tl)
        doors=[hz+.13,split[0]]+(split[1:] if t in('suv','player') else [split[0]+.86] if t!='hatch' else [])
        common(b,w,l,axle,r,belt,top,we,[split[0]-.13]+([split[-1]-.12] if len(doors)>2 else []),doors)
        mirrors(b,w,hz+.28,belt+.06);wipers(b,hz-.02,belt+.0,.9)
        for s in(-1,1): b.box((s*(w+.002),c1-.005,.0),(.02,.03,2*(axle-r-.12)),(.60,.60,.58),CHROME,.35,.006)
        if wood:
            for s in(-1,1): b.box((s*(w+.001),c2+.004,.0),(.02,.022,2*l-.2),(.70,.66,.58),CHROME,.4,.006)
        if t!='player':
            for s in(-1,1): b.box((s*w*.45,(hf+belt)/2+.022,-l*.70),(.05,.018,l*.5),(1,1,1),PAINT,we,.008,(-.03*0+math.atan2(belt-hf,l*.6),0,0),'body')
        if t in('player','suv','hatch'):
            rk=(.16,.14,.12)
            for s in(-1,1):
                b.box((s*(wt-.09),top+.06,(cz1+back[0])/2),(.03,.022,back[0]-cz1-.2),rk,METAL,.62,.008)
                for z in(cz1+.2,span,back[0]-.2): b.box((s*(wt-.09),top+.03,z),(.026,.06,.05),rk,METAL,.62,.008)
            for i in range(4): b.box((0,top+.066,cz1+.22+i*(back[0]-cz1-.44)/3),(2*wt-.2,.016,.04),rk,METAL,.62,.006)
        if t=='police':
            for s in(-1,1): b.box((s*(w+.003),.70,.15),(.012,.24,1.9),(.86,.87,.86),PAINT,.12,.003)
            b.box((0,top+.05,.15),(1.1,.05,.26),(.08,.08,.08),RUBBER,0,.015);b.box((-.3,top+.115,.15),(.46,.10,.22),(.12,.30,1.),GLASS,0,.03,su='glow');b.box((.3,top+.115,.15),(.46,.10,.22),(1.,.10,.08),GLASS,0,.03,su='glow')
        if t=='sedan': b.box((0,belt-.02,l-.38),(2*w-.24,.02,.55),(1,1,1),PAINT,we,.01,(0,0,0),'body')
        if t=='player':
            # Motorraum
            b.box((0,.62,-1.89),(.0,.0,.0),(0,0,0)) if 0 else None
            b.box((0,.45,-1.37),(1.3,.04,.96),(.10,.10,.10),METAL,.5,.005)
            b.box((-.45,.60,-1.65),(.26,.2,.2),(.10,.12,.13),LEATHER,0,.02);b.cyl((-.50,.71,-1.65),.02,.03,(.6,.12,.08),LEATHER,0,'y');b.cyl((-.40,.71,-1.65),.02,.03,(.1,.1,.1),LEATHER,0,'y')
            b.box((-.44,.60,-1.22),(.28,.2,.28),(.62,.60,.50),LEATHER,.0,.03);b.cyl((-.44,.71,-1.22),.045,.03,(.12,.12,.12),LEATHER,0,'y')
            b.box((.48,.60,-1.1),(.2,.2,.3),(.16,.15,.14),METAL,.4,.03);b.cyl((.44,.63,-1.6),.11,.12,(.12,.12,.12),METAL,.3,'y')
            b.box((0,.62,-1.80),(.9,.32,.05),(.09,.09,.09),METAL,.3,.01)
            h=B();
            st=[(-1.0,-.02,-.01,-.005,.012,.72,.004),(-.94,-.02,-.01,0,.02,.735,.012),(-.5,-.02,-.01,0,.022,.74,.022),(-.02,-.02,-.01,0,.02,.735,.02)]
            shell(h,st,[('rest',(.12,.12,.12),RUBBER,0),BODY(we),BODY(we),BODY(we),BODY(we)],[],None,None,.008)
            for s in(-1,1): h.box((s*.36,.036,-.5),(.045,.016,.86),(1,1,1),PAINT,we,.007,(0,s*.05,0),'body')
            h.save('player_hood')
    elif t in('pickup','monster'):
        w,l=1.0,2.6;y=0 if t=='pickup' else .75;r=.38 if t=='pickup' else .8;we=.42 if t=='pickup' else .12;belt=1.08+y;axle=l*.62
        if t=='monster': w=.95
        st=[(-l,.40+y,.6+y,.86+y,.98+y,w-.03,0),(-l+.12,.36+y,.6+y,.88+y,1.0+y,w,.015),(-l*.42,.36+y,.6+y,.92+y,belt,w,.02),(0,.36+y,.6+y,.92+y,belt,w,0),(l*.6,.36+y,.6+y,.92+y,belt,w,0),(l-.05,.36+y,.6+y,.92+y,belt,w,0),(l,.40+y,.6+y,.9+y,belt-.02,w-.02,0)]
        ar=[(-axle,.38,.47,w),(axle,.38,.47,w)] if t=='pickup' else [(-axle,.95,.72,w+.05),(axle,.95,.72,w+.05)]
        shell(b,st,[('rest',(.07,.07,.075),RUBBER,0),BODY(we+.1),BODY(we),BODY(we),BODY(we)],ar,((0,1.05+y,l*.60),(1.62,.62,l*.70)))
        cabin(b,-l*.42,-l*.18,l*.17,l*.23,belt-.01,1.76+y,.93,.76,we*.8,[] if 1 else 0,trim=t=='pickup')
        lights(b,w,l,.80+y,'rect','tall');mirrors(b,w,-l*.31,belt+.08);wipers(b,-l*.43,belt,.9)
        if t=='pickup':
            common(b,w,l,axle,r,belt,1.76,we,[.18],[-l*.36,.32]);[arch(b,s*w,.38,z,.47,s,(1,1,1),PAINT,we+.1) for s in(-1,1) for z in(-axle,axle)]
            b.box((-.35,.93,1.2),(.6,.35,.7),(.45,.33,.2),WOOD,0,.02);b.cyl((.4,.99,1.6),.28,.85,(.42,.12,.07),METAL,.5,'y') if 0 else b.wheel(.35,.90,1.7,.33,.22,1)
        else:
            for z in(-l-.03,l+.03): b.box((0,.5+y,z),(2*w,.2,.12),(.12,.12,.12),METAL,.25,.03)
            for s in(-1,1):
                b.box((s*.6,.98,0),(.12,.14,l*1.75),(.13,.13,.14),METAL,.3,.02)
                for z in(-axle,axle):
                    b.on_axle(z,.8,.8);b.wheel(s*1.17,.8,z,.8,.56,s,(.75,.75,.74),.05,'spoke');b.off_axle();b.cyl((s*.62,1.15,z),.05,.7,(.8,.65,.12),METAL,.2,'y')
                    b.on_axle(z,.8,.8)
                    for i in range(20):
                        a=2*math.pi*i/20
                        for q in(-.17,.17): b.box((s*1.17+q,.8+.79*math.cos(a+q),z+.79*math.sin(a+q)),(.26,.07,.11),(.12,.115,.11),RUBBER,0,.012,(a+q,0,0))
                    b.off_axle()
                b.box((s*.7,1.98+y*.0+.45,.75),(.07,1.0,.07),(.7,.7,.7),CHROME,.1,.02)
            for z in(-axle,axle): b.cyl((0,.8,z),.12,1.9,(.12,.12,.13),METAL,.3,'x')
            b.box((0,2.95,.75),(1.47,.07,.07),(.7,.7,.7),CHROME,.1,.02)
            for i in range(4): b.cyl((-.52+i*.35,2.95+.12,.72),.11,.08,(.95,.93,.8),GLASS,0,'z',su='glow')
    elif t=='van':
        w,l=1.0,2.6;we=.3;r=.35;axle=l*.62
        st=[(-l,.36,.6,.85,.98,w-.04,0),(-l+.08,.30,.6,.88,1.10,w-.01,.01),(-l+.42,.30,.6,.92,1.22,w,.02),(-l+.70,.30,.6,.95,1.62,w-.0,.0),(-l+1.12,.30,.6,.95,2.10,w,.03),(0,.30,.6,.95,2.18,w,.03),(l-.1,.30,.6,.95,2.18,w,.03),(l,.36,.6,.95,2.12,w-.03,.0)]
        shell(b,st,[('rest',(.07,.07,.075),RUBBER,0),BODY(we+.12),BODY(we),BODY(we),BODY(we)],[(-axle,r,r+.08,w),(axle,r,r+.08,w)])
        d=Vector((0,.88,-.70)).normalized();rub=(.05,.05,.055);gl=(.10,.14,.15)
        for g,c,sk,o in((0,rub,RUBBER,.008),(.025,gl,GLASS,.013)):
            b.poly([(-.88+g,1.27+g,-l+.455),(.88-g,1.27+g,-l+.455),(.80-g,2.02-g,-l+1.03),(-.80+g,2.02-g,-l+1.03)],(0,.6,-.8),o+.012,c,sk,0,.06)
            for s in(-1,1):
                b.poly([(s*(w-.02),1.22+g,-l+.62+g),(s*(w-.02),1.22+g,-l+1.75-g),(s*(w-.02),1.90-g,-l+1.75-g),(s*(w-.02),1.90-g,-l+1.10+g)],(s,0,0),.026+o*.5,c,sk,0,.05)
                b.poly([(s*(.12 if s>0 else .12),1.3+g,l-.0),(s*(.78-g),1.3+g,l),(s*(.78-g),1.85-g,l),(s*(.12+g),1.85-g,l)],(0,0,1),.01+o,c,sk,0,.05)
        lights(b,w,l,.80,'rect','tall');common(b,w,l,axle,r,1.0,2.2,we,[-.72,.45],[-l+.62,-l+1.84,-.1,1.15]);mirrors(b,w,-l+.72,1.32)
        for s in(-1,1):
            for z in(-axle,axle): arch(b,s*w,r,z,r+.08,s,(1,1,1),PAINT,we+.1)
            b.box((s*(w+.004),.95,.6),(.014,.03,3.4),(.12,.12,.12),RUBBER,0,.004)
        b.box((0,1.25,l+.004),(.012,1.7,.012),(.02,.02,.02),RUBBER,0,0)
        for s in(-1,1): b.box((s*.6,2.25,.4),(.03,.04,3.2),(.16,.14,.12),METAL,.6,.01)
        for i in range(5): b.box((0,2.27,-1.0+i*.72),(1.3,.03,.05),(.16,.14,.12),METAL,.6,.01)
    elif t=='truck':
        w,l=1.25,4.0;we=.3;r=.5;axle=l*.62
        st=[(-l,.62,.9,1.5,1.72,w-.06,0),(-l+.10,.55,.9,1.5,1.85,w-.02,.01),(-l+.28,.55,.9,1.5,2.75,w-.03,.02),(-l+.6,.55,.9,1.5,2.98,w-.03,.04),(-l+2.0,.55,.9,1.5,3.02,w-.03,.04),(-l+2.1,.6,.9,1.5,2.95,w-.06,0)]
        shell(b,st,[('rest',(.07,.07,.075),RUBBER,0),BODY(we+.1),BODY(we),BODY(we),BODY(we)],[(-axle,r,r+.1,w)])
        rub=(.05,.05,.055);gl=(.10,.14,.15)
        for g,c,sk,o in((0,rub,RUBBER,0),(.03,gl,GLASS,.006)):
            b.poly([(-1.08+g,1.92+g,-l+.10),(1.08-g,1.92+g,-l+.10),(1.04-g,2.68-g,-l+.26),(-1.04+g,2.68-g,-l+.26)],(0,.2,-1),.02+o,c,sk,0,.08)
            for s in(-1,1): b.poly([(s*(w-.05),1.75+g,-l+.55+g),(s*(w-.05),1.75+g,-l+1.5-g),(s*(w-.05),2.6-g,-l+1.5-g),(s*(w-.05),2.6-g,-l+.62+g)],(s,0,0),.03+o,c,sk,0,.06)
        for i in range(9): b.box((0,.98+i*.075,-l-.02),(1.5,.03,.05),(.6,.6,.58),CHROME,.3,.008)
        b.box((0,1.28,-l+.0),(1.6,.78,.03),(.04,.04,.04),RUBBER,0,.01)
        for s in(-1,1):
            b.box((s*.95,.98,-l-.01),(.34,.24,.06),(.6,.6,.58),CHROME,.2,.015);b.box((s*.95,.98,-l-.04),(.26,.17,.03),(.93,.92,.84),GLASS,0,.015,su='glow');b.box((s*(w-.03),1.2,-l+.06),(.05,.16,.1),(.85,.38,.07),GLASS,0,.01,su='glow')
            b.box((s*(w+.14),2.15,-l+.35),(.16,.5,.06),(.08,.08,.08),RUBBER,0,.02);b.box((s*(w+.05),2.35,-l+.38),(.2,.03,.03),(.3,.3,.3),METAL,.3,.008)
            b.box((s*.62,.72,.95),(.14,.22,l*1.5),(.12,.12,.12),METAL,.5,.02);b.cyl((s*.98,.72,-.6),.27,1.0,(.55,.55,.54),CHROME,.4,'z')
            b.cyl((s*(w-.16),2.7,-l+2.22),.07,2.3,(.6,.6,.58),CHROME,.35,'y')
            b.box((s*.9,.72,l),(.3,.16,.05),(.75,.05,.03),GLASS,0,.01,su='glow')
            for z in(1.75,2.85):
                b.on_axle(z,r,r);b.wheel(s*(w-.18),r,z,r,.3,s,(.55,.55,.53),.45,'cap');b.off_axle();b.box((s*(w-.2),1.06,z),(.36,.03,1.0),(.1,.1,.1),RUBBER,0,.01)
            b.on_axle(-axle,r,r);b.wheel(s*(w-.17),r,-axle,r,.3,s,(.55,.55,.53),.4,'cap');b.off_axle();arch(b,s*(w-.03),r,-axle,r+.1,s,(1,1,1),PAINT,we+.1)
            for i in range(15): b.box((s*1.235,2.02,-1.32+i*.36),(.025,2.0,.05),(.70,.69,.65),PAINT,.42,.006)
        b.box((0,2.05,1.2),(2.46,2.14,5.4),(.72,.71,.67),PAINT,.40,.03)
        for y in(1.0,3.1): b.box((0,y,1.2),(2.52,.09,5.46),(.4,.38,.36),METAL,.5,.015)
        for s in(-1,1): b.box((s*.6,2.05,3.915),(1.16,1.95,.03),(.68,.67,.63),PAINT,.45,.01);b.box((s*.2,2.0,3.95),(.03,1.9,.03),(.5,.5,.5),METAL,.5,.008)
        b.box((0,.62,-l-.06),(2.5,.3,.18),(.5,.5,.48),CHROME,.4,.04);b.box((0,.55,l+.02),(2.3,.12,.1),(.3,.12,.08),METAL,.5,.02);wipers(b,-l+.06,1.9,.2)
    b.save(t)
bpy.ops.wm.read_factory_settings(use_empty=True)
for t in sys.argv[sys.argv.index('--')+1:]:
    if t=='wheel':
        b=B();b.wheel(0,0,0,.33,.21,1);b.wheel(0,0,0,.33,.21,-1);b.save('wheel')
    elif t=='bus': bus()
    else: car(t)
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
