"""Modelador parametrico de vehiculos (originales, sin marcas). Blender +Y = frente -> glTF/Godot -Z."""
import bpy,bmesh,sys,math,os
import numpy as np
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
from scipy.interpolate import PchipInterpolator as PC
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game/veh')
# paleta: 0 plastico negro,1 llanta,2 cromo,3 interior,4 asiento,5 gris metal,6 vidrio opaco(LOD),7 rin,8 ambar,9 blanco,10 madera,11 rojo,12 tablero,13 verde,14 naranja,15 fondo
PAL=[((22,22,24),.7,0),((18,18,19),.95,0),((215,218,222),.14,1),((44,43,44),.9,0),((70,66,62),.92,0),((120,122,126),.45,.8),((16,20,25),.08,.2),((172,175,180),.3,.9),((255,140,20),.3,0),((235,235,232),.5,0),((120,80,45),.8,0),((170,20,20),.35,0),((30,31,34),.8,0),((10,110,70),.4,0),((235,110,25),.5,0),((8,8,9),.95,0)]
def palette():
    from PIL import Image
    a=Image.new('RGB',(64,64));o=Image.new('RGB',(64,64))
    for i,(c,r,m) in enumerate(PAL):
        x,y=(i%4)*16,(i//4)*16; a.paste(c,(x,y,x+16,y+16)); o.paste((255,int(r*255),int(m*255)),(x,y,x+16,y+16))
    a.save(OUT+'/pal.png');o.save(OUT+'/pal_orm.png')
MATS={}
def mats():
    for n in ('paint','misc','glass','lf','lr','decal'):
        m=bpy.data.materials.new(n); m.use_nodes=True; MATS[n]=m
        b=m.node_tree.nodes['Principled BSDF']; col={'paint':(.55,.05,.06,1),'misc':(.5,.5,.5,1),'glass':(.03,.04,.05,1),'lf':(1,1,.95,1),'lr':(.7,.02,.02,1),'decal':(1,1,1,1)}[n]
        b.inputs['Base Color'].default_value=col; b.inputs['Roughness'].default_value={'paint':.25,'glass':.05}.get(n,.5)
        if n=='glass': b.inputs['Alpha'].default_value=.45
        if n=='misc':
            t=m.node_tree.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(OUT+'/pal.png');t.interpolation='Closest';m.node_tree.links.new(t.outputs[0],b.inputs['Base Color'])
MI={'paint':0,'misc':1,'glass':2,'lf':3,'lr':4,'decal':5}
_PC=PC
def PC(x,y): # ordena y fuerza abscisas crecientes
    p=[];
    for a,b in sorted(zip(x,y),key=lambda t:t[0]):
        if p and a<=p[-1][0]+.004: continue
        p.append((a,b))
    return _PC([a for a,_ in p],[b for _,b in p])
class G:
    def __init__(s): s.v=[];s.f=[]
    def add(s,vs,fs,mat,pal=0,smooth=True,uv=None):
        b=len(s.v); s.v+= [tuple(map(float,v)) for v in vs]
        for k,f in enumerate(fs): s.f.append(([b+i for i in f],mat,pal,smooth,uv[k] if uv else None))
    def box(s,c,h,mat='misc',pal=0,rot=None,taper=1.0):
        vs=[Vector(((x*h[0])*(taper if z>0 else 1),y*h[1]*(taper if z>0 else 1),z*h[2])) for x in(-1,1) for y in(-1,1) for z in(-1,1)]
        if rot: vs=[rot@v for v in vs]
        s.add([v+Vector(c) for v in vs],[[0,1,3,2],[4,6,7,5],[0,4,5,1],[2,3,7,6],[0,2,6,4],[1,5,7,3]],mat,pal,False)
    def cyl(s,a,b,r,mat='misc',pal=0,n=12,r2=None,cap=True):
        a,b=Vector(a),Vector(b); d=(b-a).normalized(); u=d.orthogonal().normalized(); w=d.cross(u); r2=r if r2 is None else r2
        vs=[a+(u*math.cos(t)+w*math.sin(t))*r for t in np.arange(n)/n*2*math.pi]+[b+(u*math.cos(t)+w*math.sin(t))*r2 for t in np.arange(n)/n*2*math.pi]
        s.add(vs,[[i,(i+1)%n,n+(i+1)%n,n+i] for i in range(n)],mat,pal)
        if cap: s.add(vs,[list(range(n))[::-1],list(range(n,2*n))],mat,pal,False)
    def torus(s,c,R,r,ax,mat='misc',pal=0,n=20,m=6,arc=(0,2*math.pi)):
        ax=Vector(ax).normalized();u=ax.orthogonal().normalized()
        if abs(ax.x)>.9:u=Vector((0,1,0))
        w=ax.cross(u); full=arc[1]-arc[0]>6.2; k=n if full else n+1; vs=[]
        for i in range(k):
            t=arc[0]+(arc[1]-arc[0])*i/n; d=u*math.cos(t)+w*math.sin(t)
            for j in range(m): p=j/m*2*math.pi; vs.append(Vector(c)+d*(R+r*math.cos(p))+ax*r*math.sin(p))
        s.add(vs,[[i*m+j,((i+1)%k)*m+j,((i+1)%k)*m+(j+1)%m,i*m+(j+1)%m] for i in range(n) for j in range(m)],mat,pal)
    def ell(s,c,h,mat='misc',pal=0,nu=12,nv=8):
        vs=[];fs=[]
        for j in range(nv+1):
            for i in range(nu): a=j/nv*math.pi;t=i/nu*2*math.pi; vs.append((c[0]+h[0]*math.sin(a)*math.cos(t),c[1]+h[1]*math.sin(a)*math.sin(t),c[2]+h[2]*math.cos(a)))
        for j in range(nv):
            for i in range(nu): fs.append([j*nu+i,(j+1)*nu+i,(j+1)*nu+(i+1)%nu,j*nu+(i+1)%nu])
        s.add(vs,fs,mat,pal)
    def obj(s,name,weld=True):
        me=bpy.data.meshes.new(name); bm=bmesh.new(); vs=[bm.verts.new(v) for v in s.v]; ul=bm.loops.layers.uv.new('UVMap')
        for f,mat,pal,sm,uv in s.f:
            f=list(dict.fromkeys(f))
            if len(f)<3: continue
            try: fc=bm.faces.new([vs[i] for i in f])
            except ValueError: continue
            fc.material_index=MI[mat]; fc.smooth=sm
            for k,l in enumerate(fc.loops): l[ul].uv=uv[k] if uv else ((pal%4+.5)/4,1-(pal//4+.5)/4)
        if weld: bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0004)
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
        bm.to_mesh(me);bm.free(); 
        for n in MI: me.materials.append(MATS[n])
        o=bpy.data.objects.new(name,me);bpy.context.scene.collection.objects.link(o);return o
def smooth(o,ang=38):
    bpy.context.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(ang))
def bake(o): # aplica modificadores
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg),depsgraph=dg); o.modifiers.clear(); o.data=me
def wheel(r,w,spokes=5,pal=7,moto=False):
    g=G(); # eje X
    prof=[(-.5,.60),(-.5,.80),(-.46,.93),(-.36,1.),(.36,1.),(.46,.93),(.5,.80),(.5,.62),(.34,.60),(.30,.585)]; n=28
    vs=[(x*w,math.cos(t)*q*r,math.sin(t)*q*r) for x,q in prof for t in np.arange(n)/n*2*math.pi]
    g.add(vs,[[k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i] for k in range(len(prof)-1) for i in range(n)],'misc',1)
    rim=[(.34,.62),(.40,.60),(.37,.55),(.20,.53),(-.45,.53)]
    vs=[(x*w,math.cos(t)*q*r,math.sin(t)*q*r) for x,q in rim for t in np.arange(n)/n*2*math.pi]
    g.add(vs,[[k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i] for k in range(len(rim)-1) for i in range(n)],'misc',pal)
    g.cyl((.02*w,0,0),(.03*w,0,0),.53*r,pal=0,n=20); g.cyl((.1*w,0,0),(.40*w,0,0),.14*r,pal=pal,n=12,r2=.10*r)
    for s in range(spokes):
        t=s/spokes*2*math.pi; R=Matrix.Rotation(t,3,'X'); g.box(R@Vector((.27*w,0,.34*r)),(.07*w,(.085 if spokes<8 else .035)*r,.24*r),pal=pal,rot=R,taper=.75)
    o=g.obj('wheel');smooth(o,50);return o
def car(nm,L,W,H,wb,wr=.33,ww=.21,gc=.20,belt=.90,hood=.78,nose=.62,trunk=.86,tail=.72,ws=(1.05,.42),rw=(-1.55,-1.05),pil=None,fo=None,box=False,bed=None,round_=.5,roofx=.74,rows=2,spokes=5,style='sedan',side_w=True,crown=.05,nose_r=.16,seat=None,van=False,bus=False,lamp=None,arch=1.0):
    """ws=(y base parabrisas, y techo), rw=(y base medallon, y techo). Frente en +Y"""
    bpy.ops.wm.read_factory_settings(use_empty=True); mats(); MATSL=MATS
    yF,yR=L/2,-L/2; fo=fo or (L-wb)*.46; ya=yF-fo; yb=ya-wb; hw=W/2
    ys=np.unique(np.concatenate([yF-np.array([0,.02,.06,.12,.2,.3]),np.linspace(yF-.45,yR+.45,26),yR+np.array([.3,.2,.12,.06,.02,0])]))[::-1]
    cab0,cab1=ws[0],rw[0]
    def zc(y): # altura central cofre/cajuela
        f=PC([yR,yR+.05,yR+.22,cab1,cab1+.02,cab0-.02,cab0,yF-.30,yF-.06,yF],[tail,trunk-.05,trunk,belt+.02,belt,belt,belt+.015,hood,nose+.06,nose]); return float(f(y))
    def zs(y): # hombro
        f=PC([yR,yR+.05,yR+.25,cab1,cab0,yF-.35,yF-.06,yF],[tail-.03,trunk-.08,trunk-.035,belt-.01,belt-.01,hood-.045,nose+.02,nose-.03]); return float(f(y))
    def wd(y):
        d=min(yF-y,y-yR); k=round_*.55; r=1 if d>k else (1-(1-d/k)**2.4*(.20 if not box else .07)); m=1-.035*abs(y/(L/2))**2; return hw*r*m
    def zb(y): d=min(yF-y,y-yR); return gc+(.08*(1-min(1,d/.25))**2)
    g=G(); K=11; vs=[]
    for y in ys:
        w=wd(y);b=zb(y);t=zs(y);c=zc(y);h=t-b
        half=[(0,b),(.80*w,b),(.955*w,b+.035),(.985*w,b+.16*h),(1.0*w,b+.42*h),(.995*w,b+.60*h),(.975*w,b+.76*h),(.95*w,b+.91*h),(.905*w,t+.012),(.60*w,t+(c-t)*.72+.01),(0,c+.012)]
        vs+=[(-x,y,z) for x,z in half]+[(x,y,z) for x,z in half[1:-1][::-1]]
    R=2*K-2; fs=[]
    for i in range(len(ys)-1):
        for j in range(R): fs.append([i*R+j,i*R+(j+1)%R,(i+1)*R+(j+1)%R,(i+1)*R+j])
    # orientacion: recalculada despues
    fs.append(list(range(R))); fs.append([ (len(ys)-1)*R+j for j in range(R)][::-1])
    g.add(vs,fs,'paint'); o=g.obj('body'); bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(o.data);bm.free()
    # pasos de rueda
    for yy in (ya,yb):
        for sx in (-1,1):
            c=G(); c.cyl((sx*(hw-.34),yy,wr),(sx*(hw+.3),yy,wr),wr*1.17*arch,'misc',15,n=32); co=c.obj('cut'); bm=bmesh.new();bm.from_mesh(co.data);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(co.data);bm.free()
            m=o.modifiers.new('b','BOOLEAN');m.operation='DIFFERENCE';m.object=co;m.solver='EXACT';bake(o);bpy.data.objects.remove(co)
    bm=bmesh.new();bm.from_mesh(o.data);bm.normal_update(); ul=bm.loops.layers.uv.verify()
    def pal(f,p,mat='misc'):
        f.material_index=MI[mat]
        for l in f.loops:l[ul].uv=((p%4+.5)/4,1-(p//4+.5)/4)
    dele=[]
    for f in bm.faces:
        c=f.calc_center_median()
        if f.normal.z<-.8 and c.z<gc+.1: pal(f,15)
        if f.normal.z>.6 and cab1+.01<c.y<cab0-.01 and c.z>belt-.1: dele.append(f)
        if bed and f.normal.z>.6 and yR+.09<c.y<bed-.02 and c.z>belt-.25 and abs(c.x)<hw*.86: dele.append(f)
    bmesh.ops.delete(bm,geom=dele,context='FACES')
    # faldon/defensa inferior negra
    for f in bm.faces:
        c=f.calc_center_median()
        if c.z<gc+.13 and f.material_index==0: pal(f,0)
    bm.to_mesh(o.data);bm.free()
    # cabina
    rz=H-crown; x0=lambda y:wd(y)*.90; x1=hw*roofx
    def sidept(u,v,sx): # u: 0 frente..1 atras
        y0=cab0+(cab1-cab0)*u; y1=ws[1]+(rw[1]-ws[1])*u; e=v**.85; y=y0+(y1-y0)*v; x=x0(y0)+(x1-x0(y0))*(v**1.35); return (sx*x,y,belt+(rz-belt)*v+.0)
    if pil is None: pil=[0,.07,.47,.53,.90,1] if rows==2 else [0,.10,.86,1]
    # pil = bordes alternando pilar/vidrio empezando en pilar
    cg=G(); V=[0,.05,.35,.65,.90,1.0]
    for sx in(-1,1):
        us=[]; 
        for a,b,gl in [(pil[i],pil[i+1],i%2==1) for i in range(len(pil)-1)]:
            n=4 if gl else 2
            for k in range(n): us.append((a+(b-a)*k/n,a+(b-a)*(k+1)/n,gl))
        for a,b,gl in us:
            for k in range(5):
                q=[sidept(a,V[k],sx),sidept(b,V[k],sx),sidept(b,V[k+1],sx),sidept(a,V[k+1],sx)]
                cg.add(q,[[0,1,2,3] if sx<0 else [3,2,1,0]],'glass' if gl and 0<k<4 and side_w else 'paint')
    def cross(u,n,bul,gm,rng):
        for i in range(n):
            for k in range(5):
                def pt(s,v):
                    a=sidept(u,v,-1);b=sidept(u,v,1); x=a[0]+(b[0]-a[0])*s; q=1-(2*s-1)**2; return (x,a[1]+bul*q*(1-.5*v),a[2]+crown*q*v)
                s0,s1=i/n,(i+1)/n; q=[pt(s0,V[k]),pt(s1,V[k]),pt(s1,V[k+1]),pt(s0,V[k+1])]
                isg=gm and 0<k<4 and rng[0]<=i<rng[1]; cg.add(q,[[3,2,1,0] if u==0 else [0,1,2,3]],'glass' if isg else ('misc' if gm else 'paint'),0)
    cross(0,10,.13 if not box else .07,True,(0,10)); cross(1,10,-.09 if not box else -.03,rw is not None and not(style=='box'),(1,9))
    N=8;M=10
    for i in range(M):
        for j in range(N):
            def rp(a,b): p=sidept(a,1,-1);q=sidept(a,1,1);s=b;k=1-(2*s-1)**2; edge=(.07 if a==0 else 0); return (p[0]+(q[0]-p[0])*s,p[1]+(0.065*k if a==0 and not box else (.035*k if a==0 else (-.045*k if a==1 and not box else (-.015*k if a==1 else 0)))),p[2]+crown*k+(.018*math.sin(math.pi*a)))
            cg.add([rp(i/M,j/N),rp((i+1)/M,j/N),rp((i+1)/M,(j+1)/N),rp(i/M,(j+1)/N)],[[0,1,2,3]],'paint')
    co=cg.obj('cab'); bm=bmesh.new();bm.from_mesh(co.data)
    ctr=Vector((0,(cab0+cab1)/2,belt))
    for f in bm.faces:
        if (f.calc_center_median()-ctr).dot(f.normal)<0: f.normal_flip()
    bm.to_mesh(co.data);bm.free()
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); bt=BVHTree.FromObject(o,dg)
    D=G()
    def hitx(y,z,s): h=bt.ray_cast(Vector((s*3,y,z)),Vector((-s,0,0))); return h[0] if h[0] else Vector((s*hw,y,z))
    def hity(x,z,s): h=bt.ray_cast(Vector((x,s*(L/2+1),z)),Vector((0,-s,0))); return h[0] if h[0] else Vector((x,s*L/2,z))
    def patch_y(xa,xb,za,zb_,s,mat,p=0,off=.008,nx=6,nz=3,uv=False,skew=0):
        pts=[];uvs=[]
        for j in range(nz+1):
            for i in range(nx+1): x=xa+(xb-xa)*i/nx;z=za+(zb_-za)*j/nz+skew*abs(x)*.5; q=hity(x,z,s); pts.append(q+Vector((0,s*off,0)))
        f=[];u=[]
        for j in range(nz):
            for i in range(nx):
                q=[j*(nx+1)+i,j*(nx+1)+i+1,(j+1)*(nx+1)+i+1,(j+1)*(nx+1)+i]; w=[(i/nx,j/nz),((i+1)/nx,j/nz),((i+1)/nx,(j+1)/nz),(i/nx,(j+1)/nz)]
                if s>0:q=q[::-1];w=[(1-a,b) for a,b in w[::-1]]
                f.append(q);u.append(w)
        D.add(pts,f,mat,p,True,u if uv else None)
    def patch_x(ya_,yb_,za,zb_,s,mat,p=0,off=.006,ny=10,nz=4,uv=False):
        pts=[];f=[];u=[]
        for j in range(nz+1):
            for i in range(ny+1): q=hitx(ya_+(yb_-ya_)*i/ny,za+(zb_-za)*j/nz,s); pts.append(q+Vector((s*off,0,0)))
        for j in range(nz):
            for i in range(ny):
                q=[j*(ny+1)+i,j*(ny+1)+i+1,(j+1)*(ny+1)+i+1,(j+1)*(ny+1)+i]; w=[(i/ny,j/nz),((i+1)/ny,j/nz),((i+1)/ny,(j+1)/nz),(i/ny,(j+1)/nz)]
                if s<0: w=[(1-a,b) for a,b in w]
                # orientar hacia afuera
                n=(pts[q[1]]-pts[q[0]]).cross(pts[q[2]]-pts[q[0]])
                if n.x*s<0:q=q[::-1];w=w[::-1]
                f.append(q);u.append(w)
        D.add(pts,f,mat,p,True,u if uv else None)
    nh=nose-gc; lw=lamp or (.20*W,.115); lz=nose-.055 if not van else nose-.02
    for s in(-1,1):
        patch_y(s*(hw*.80-lw[0]*.55),s*(hw*.80+lw[0]*.28),lz-lw[1],lz,1,'misc',0,.006,5,3) if s>0 else patch_y(s*(hw*.80+lw[0]*.28),s*(hw*.80-lw[0]*.55),lz-lw[1],lz,1,'misc',0,.006,5,3)
        a,b=sorted((s*(hw*.80-lw[0]*.50),s*(hw*.80+lw[0]*.22))); patch_y(a,b,lz-lw[1]+.012,lz-.012,1,'lf',0,.014,5,3)
        tz=tail-.05; th=.15 if not (van or bed) else .30; tw=.17*W if not(van or bed) else .07*W; a,b=sorted((s*(hw*.86-tw),s*(hw*.90))); patch_y(a,b,tz-th,tz,-1,'lr',0,.010,5,3)
        patch_y(*sorted((s*(hw*.86-tw*1.35),s*(hw*.86-tw*1.02))),tz-th,tz,-1,'misc',9,.010,1,2)
        patch_y(*sorted((s*hw*.55,s*hw*.72)),gc+.16,gc+.21,1,'misc',8,.008,2,1)
    # parrilla, defensas, placas
    patch_y(-hw*.48,hw*.48,lz-lw[1]-.0,lz-.01,1,'misc',0,.006,10,3)
    for k in range(3): z=lz-.02-(lw[1]-.02)*k/2.2; patch_y(-hw*.47,hw*.47,z-.009,z,1,'misc',2,.016,10,1)
    patch_y(-hw*.62,hw*.62,gc+.10,gc+.24,1,'misc',0,.006,10,2)
    bz=(gc+.30,gc+.37)
    patch_y(-hw*.86,hw*.86,bz[0],bz[1],1,'misc',0 if style!='pickup' else 2,.03,14,1); patch_y(-hw*.86,hw*.86,bz[0],bz[1]+.02,-1,'misc',0 if style!='pickup' else 2,.03,14,1)
    for s in(1,-1): patch_y(-.15,.15,gc+.255,gc+.395,s,'decal',0,.045,2,1,True)
    # molduras de puertas y manijas
    dF=cab0-.10+.02; 
    def yat(u): return cab0+(cab1-cab0)*u
    doors=[yat(pil[1]*.45)-.02,yat((pil[2]+pil[3])/2)]
    rear=yat((pil[4]+pil[-1])/2)+.02 if len(pil)>5 and not van else None
    lo=gc+.12; hi=belt-.02
    def vline(y):
        for s in(-1,1): patch_x(y-.004,y+.004,lo,hi,s,'misc',15,.0015,1,10)
    def hline(a,b,z,p=15,t=.005,off=.0015):
        for s in(-1,1): patch_x(a,b,z-t,z+t,s,'misc',p,off,12,1)
    if rear and rows==2:
        r2=max(rear,yb+wr*1.22); vline(r2); hline(doors[1],r2,lo)
        for s in(-1,1): q=hitx(r2+.16,belt-.10,s);D.box(q+Vector((s*.018,0,0)),(.014,.075,.014),pal=0)
    if not bus:
        for s in(-1,1):
            patch_x(yb+wr*1.35,ya-wr*1.35,gc+.33,gc+.37,s,'misc',0,.010,14,1)
    for yy in(ya,yb): # labio de salpicadera
        for s in(-1,1):
            pts=[];n=18;rr=wr*1.17*arch
            for i in range(n+1):
                t=math.pi*(-.06+1.12*i/n)
                for dr in(0,.035):
                    y=yy+math.cos(t)*(rr+dr);z=wr+math.sin(t)*(rr+dr);z=max(z,gc+.0); q=hitx(y,z+(0 if dr else .004),s) if (y-yy)**2+(z-wr)**2>rr*rr else Vector((s*hw*.985,y,z)); q=Vector((s*(max(abs(q.x),hw*.9)+.008),y,z));pts.append(q)
            f=[[2*i,2*i+1,2*i+3,2*i+2] for i in range(n)]; f=[x if s>0 else x[::-1] for x in f]; D.add(pts,f,'paint' if style!='pickup' and style!='suv' else 'misc',0)
    # interior
    fl=gc+.10; I=D
    I.box((0,(cab0+cab1)/2,fl),(hw*.86,(cab0-cab1)/2+.1,.03),pal=3)
    sd=.60 if not (van or bus) else .5; sy0=ws[0]-(1.02 if not(van or bus) else .95); 
    if van or bus: sy0=cab0-.95
    sh=fl+.24 if not(van or bus) else fl+.42
    def seat_(x,y,w=.25,z=sh):
        I.box((x,y+.02,z),(w,.25,.09),pal=4,taper=.95); I.box((x,y-.27,z+.36),(w*.95,.065,.33),pal=4,rot=Matrix.Rotation(.18,3,'X'),taper=.9); I.box((x,y-.35,z+.74),(w*.5,.045,.075),pal=4)
    sx=hw*.44
    seat_(-sx,sy0);seat_(sx,sy0)
    if rows==2 and not bus and not van: I.box((0,sy0-.85,sh),(hw*.78,.25,.09),pal=4);I.box((0,sy0-1.12,sh+.33),(hw*.76,.06,.33),pal=4,rot=Matrix.Rotation(.2,3,'X'))
    if van or bus:
        y=sy0-.95
        while y>cab1+.45: 
            for s in(-1,1): seat_(s*hw*.55,y,.34 if bus else .30)
            y-=.85 if bus else .9
    dz=belt-.05; I.box((0,cab0-.20,dz-.12),(hw*.86,.17,.13),pal=12,taper=.86); I.box((-sx,cab0-.33,dz-.02),(.17,.07,.045),pal=0); I.box((0,cab0-.35,dz-.16),(.13,.06,.13),pal=0); I.box((0,sy0+.30,fl+.14),(.10,.42,.10),pal=12)
    I.box((0,cab0-.385,dz-.08),(.085,.006,.045),pal=6)
    for s in(-1,1):
        I.box((s*hw*.865,(cab0+cab1)/2,(fl+belt)/2),(.012,(cab0-cab1)/2,(belt-fl)/2),pal=3) if s>0 else None
    if bed: # caja de pickup
        bw=hw*.80; zt=trunk-.01; zf=gc+.34; ym=(bed+yR+.08)/2; hl=(bed-yR-.08)/2
        I.box((0,ym,zf),(bw,hl,.02),pal=5)
        for s in(-1,1): I.box((s*(bw+.025),ym,(zf+zt)/2),(.03,hl,(zt-zf)/2),'paint'); I.box((s*hw*.87,ym,zt+.012),(.05,hl,.016),pal=0)
        I.box((0,bed-.02,(zf+zt)/2),(bw,.02,(zt-zf)/2),'paint'); I.box((0,yR+.10,(zf+zt)/2),(bw,.02,(zt-zf)/2),'paint')
    # espejos
    for s in(-1,1):
        p=Vector(sidept(pil[1]*1.25,.07,s)); D.box(p+Vector((s*.05,0,.03)),(.05,.02,.015),pal=0); D.box(p+Vector((s*.145,.0,.06 if not(van or bus) else .0)),(.085,.045,.06 if not(van or bus) else .14),'paint' if not(van or bus) else 'misc',0,taper=.85); D.box(p+Vector((s*.145,-.047,.06 if not(van or bus) else .0)),(.07,.003,.047 if not(van or bus) else .12),pal=2)
    D.cyl((hw*.35,yR+.10,gc+.03),(hw*.35,yR-.02,gc+.03),.03,pal=5,n=10)
    extra=dict(hitx=hitx,hity=hity,patch_x=patch_x,patch_y=patch_y,sidept=sidept,D=D,hw=hw,yF=yF,yR=yR,ya=ya,yb=yb,belt=belt,rz=rz,cab0=cab0,cab1=cab1,x1=x1,gc=gc,lo=lo,hi=hi,doors=doors,wr=wr,H=H,L=L,sx=sx,sy0=sy0,sh=sh,ws=ws,rw=rw)
    return o,co,D,extra
def finish(nm,o,co,D,e,ww,spokes=5,door=True,moto=False,wpal=7,steer=True,hero=True):
    hw=e['hw'];yc0,yc1=e['doors'] if door else (0,0)
    bpy.context.view_layer.objects.active=o
    def join(objs,name):
        bpy.ops.object.select_all(action='DESELECT')
        for x in objs:x.select_set(True)
        bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join();objs[0].name=name;return objs[0]
    body=join([o,co],'Body')
    parts=[]
    if door: # separa puertas delanteras
        bm=bmesh.new();bm.from_mesh(body.data)
        def cut(co_,no): bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=co_,plane_no=no,dist=1e-4)
        cut((0,yc0,0),(0,1,0));cut((0,yc1,0),(0,1,0));cut((0,0,e['lo']),(0,0,1))
        sel={-1:[],1:[]}
        for f in bm.faces:
            c=f.calc_center_median()
            if yc1<c.y and c.z>e['lo'] and abs(c.x)>hw*.55 and abs(f.normal.x)>.25 and c.z<e['rz']-.02:
                sl=(c.z-e['belt'])/(e['rz']-e['belt']); yl=yc0 if sl<=0 else yc0+((e['ws'][1]-.05)-yc0)*sl
                if c.y<yl: sel[-1 if c.x<0 else 1].append(f)
        for s,n in((-1,'DoorL'),(1,'DoorR')):
            d=bmesh.new();ul=bm.loops.layers.uv.verify();du=d.loops.layers.uv.new('UVMap');mp={}
            for f in sel[s]:
                vv=[mp.setdefault(v,None) or mp.__setitem__(v,d.verts.new(v.co)) or mp[v] for v in f.verts]
                try: nf=d.faces.new(vv)
                except ValueError: continue
                nf.material_index=f.material_index;nf.smooth=True
                for a,b in zip(nf.loops,f.loops):a[du].uv=b[ul].uv
            me=bpy.data.meshes.new(n);
            for m in MI: me.materials.append(MATS[m])
            # panel interior
            geom=[f for f in d.faces if f.material_index==MI['paint'] ]
            d.normal_update()
            inner=[]
            for f in geom:
                vs=[d.verts.new(v.co-Vector((s*.035,0,0))) for v in f.verts]; nf=d.faces.new(vs[::-1]); nf.material_index=MI['misc']
                for l in nf.loops:l[du].uv=((3%4+.5)/4,1-.5/4)
            d.to_mesh(me);d.free(); ob=bpy.data.objects.new(n,me);bpy.context.scene.collection.objects.link(ob)
            g=G(); q=e['hitx'](yc1+.14,e['belt']-.10,s); g.box(q+Vector((s*.018,0,0)),(.014,.075,.014),pal=0); g.box((s*(abs(q.x)-.07),(yc0+yc1)/2,e['belt']-.25),(.03,.25,.03),pal=12); h=g.obj('h'); ob=join([ob,h],n)
            hinge=Vector((s*hw*.96,yc0,0))
            for v in ob.data.vertices:v.co-=hinge
            ob.location=hinge;parts.append(ob)
        bmesh.ops.delete(bm,geom=sel[-1]+sel[1],context='FACES');bm.to_mesh(body.data);bm.free()
    det=D.obj('det'); body=join([body,det],'Body'); smooth(body,38)
    for p in parts:smooth(p,38)
    W=wheel(e['wr'],ww,spokes,wpal); wheels=[]
    for n,x,y in(('WFL',-1,e['ya']),('WFR',1,e['ya']),('WRL',-1,e['yb']),('WRR',1,e['yb'])):
        w=W.copy();w.name=n;w.location=(x*(hw-ww*.5-.015),y,e['wr']);w.rotation_euler=(0,0,math.pi if x<0 else 0);bpy.context.scene.collection.objects.link(w);wheels.append(w)
    bpy.data.objects.remove(W)
    if steer:
        g=G(); g.torus((0,0,0),.185,.016,(0,0,1),pal=0,n=24,m=8); g.box((0,0,-.02),(.05,.045,.02),pal=0); g.box((.09,0,-.01),(.09,.014,.008),pal=0);g.box((-.09,0,-.01),(.09,.014,.008),pal=0);g.box((0,-.09,-.01),(.014,.09,.008),pal=0)
        st=g.obj('Steer');smooth(st,40); st.location=(-e['sx'],e['sy0']+.43,e['belt']-.03 if e['belt']<1.05 else e['sh']+.42); st.rotation_euler=(math.radians(62),0,0)
    # LOD lejano: todo unido y decimado
    bpy.context.view_layer.update(); objs=[]
    for x in [body]+parts+wheels:
        c=x.copy();c.data=x.data.copy();bpy.context.scene.collection.objects.link(c);c.data.transform(x.matrix_world);c.matrix_world=Matrix.Identity(4);objs.append(c)
    far=join(objs,'Far'); bm=bmesh.new();bm.from_mesh(far.data);ul=bm.loops.layers.uv.verify();bm.normal_update()
    kill=[f for f in bm.faces if f.material_index==MI['misc'] and abs(f.calc_center_median().x)<hw*.84 and e['gc']+.05<f.calc_center_median().z<e['rz']-.05 and e['cab1']+.1<f.calc_center_median().y<e['cab0']-.15]
    bmesh.ops.delete(bm,geom=kill,context='FACES')
    for f in bm.faces:
        if f.material_index==MI['glass']:
            f.material_index=MI['misc']
            for l in f.loops:l[ul].uv=((6%4+.5)/4,1-1.5/4)
    bm.to_mesh(far.data);bm.free(); m=far.modifiers.new('d','DECIMATE');n=len(far.data.polygons);m.ratio=min(1,1500/max(1,sum(len(p.vertices)-2 for p in far.data.polygons)));bake(far);smooth(far,45)
    cnt=sum(len(p.vertices)-2 for x in [body]+parts+wheels for p in x.data.polygons)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{nm}.glb',export_format='GLB',use_selection=True,export_yup=True,export_apply=False,export_image_format='NONE',export_animations=False)
    import json
    spec=dict(wheelbase=e['ya']-e['yb'],ya=e['ya'],yb=e['yb'],track=2*(hw-ww*.5-.015),wr=e['wr'],L=e['L'],W=hw*2,H=e['H'],gc=e['gc'],seat=[-e['sx'],e['sh']+.0,-e['sy0']],hinge=[hw*.96,-yc0])
    SP[nm]=spec; print(nm,'tris',cnt,'far',sum(len(p.vertices)-2 for p in far.data.polygons))
SP={}
def sedan(): 
    a=car('sedan',4.35,1.70,1.40,2.50,hood=.80,nose=.66,belt=.90,trunk=.90,tail=.80,ws=(.98,.30),rw=(-1.42,-.95),round_=.45); finish('sedan',*a,.19)
def taxi():
    a=car('taxi',4.35,1.70,1.40,2.50,hood=.80,nose=.66,belt=.90,trunk=.90,tail=.80,ws=(.98,.30),rw=(-1.42,-.95),round_=.45); e=a[3];D=a[2]
    for s in(-1,1): e['patch_x'](e['yb']+.45,e['ya']-.45,.56,.68,s,'misc',13,.004,16,1)
    D.box((0,-.25,e['H']+.06),(.24,.09,.07),'misc',9,taper=.85);D.box((0,-.25,e['H']+.06),(.18,.095,.035),'misc',13); finish('taxi',*a,.19)
def hatch(): a=car('hatch',3.75,1.64,1.47,2.40,hood=.88,nose=.68,belt=.94,trunk=.95,tail=.90,ws=(1.02,.35),rw=(-1.72,-1.42),pil=[0,.07,.45,.50,.84,1],round_=.55,wr=.30);finish('hatch',*a,.18)
def suv(): a=car('suv',4.65,1.86,1.76,2.72,wr=.37,ww=.24,gc=.26,hood=1.05,nose=.84,belt=1.10,trunk=1.11,tail=1.06,ws=(1.12,.52),rw=(-2.18,-1.95),pil=[0,.06,.38,.42,.70,.74,.93,1],round_=.5,style='suv',roofx=.76,lamp=(.36,.14));e=a[3];D=a[2];[D.box((s*.62,-.75,e['H']+.02),(.02,.95,.018),pal=2) for s in(-1,1)];finish('suv',*a,.24,6)
def pickup(name='pickup',pol=False):
    a=car(name,5.25,1.86,1.78,3.15,wr=.38,ww=.25,gc=.29,hood=1.05,nose=.86,belt=1.10,trunk=1.08,tail=1.04,ws=(1.30,.72),rw=(-.92,-.80),pil=[0,.08,.50,.56,.91,1],bed=-1.0,round_=.42,style='pickup',roofx=.78,fo=.92,lamp=(.36,.15));e=a[3];D=a[2]
    if pol: police(e,D,-.05)
    else: D.cyl((-.72,-1.12,1.20),(.72,-1.12,1.20),.03,pal=2); [D.cyl((s*.72,-1.12,1.05),(s*.66,-1.12,1.70),.03,pal=2) for s in(-1,1)]; D.cyl((-.66,-1.12,1.70),(.66,-1.12,1.70),.03,pal=2)
    finish(name,*a,.25,6)
def police(e,D,y):
    z=e['H']+.05; D.box((0,y,z-.02),(.60,.12,.02),pal=0); D.box((-.34,y,z+.04),(.24,.11,.05),pal=11,taper=.9); D.box((.34,y,z+.04),(.24,.11,.05),'decal',0); 
    for f in D.f[-6:]: pass
    D.f=[(a,('misc' if (m=='decal' and k>=len(D.f)-6) else m),(12 if (m=='decal' and k>=len(D.f)-6) else p),s,u) for k,(a,m,p,s,u) in enumerate(D.f)]
    for s in(-1,1): e['patch_x'](e['doors'][1]+.03,e['doors'][0]-.06,e['belt']-.48,e['belt']-.14,s,'decal',0,.007,12,4,True) if 0 else None
def patrol():
    a=car('patrol',4.75,1.82,1.46,2.80,hood=.88,nose=.70,belt=.96,trunk=.97,tail=.88,ws=(1.05,.35),rw=(-1.55,-1.0),round_=.5,wr=.345,ww=.22);police(a[3],a[2],-.35);finish('patrol',*a,.22,5,wpal=5)
def sport(): a=car('sport',4.35,1.86,1.24,2.58,hood=.76,nose=.56,belt=.84,trunk=.90,tail=.80,gc=.14,ws=(.78,-.02),rw=(-1.62,-.78),pil=[0,.07,.60,1],rows=1,round_=.75,wr=.345,ww=.26,roofx=.66);e=a[3];D=a[2];D.box((0,e['yR']+.16,1.05),(.74,.13,.014),'paint');[D.box((s*.55,e['yR']+.16,.97),(.015,.08,.08),pal=0) for s in(-1,1)];finish('sport',*a,.27,10)
def combi(): # colectivo
    a=car('combi',4.95,1.80,2.18,2.75,wr=.33,ww=.2,gc=.24,hood=1.02,nose=.95,belt=1.12,trunk=1.14,tail=1.10,ws=(2.22,1.72),rw=(-2.44,-2.36),pil=[0,.06,.22,.25,.48,.51,.72,.75,.95,1],box=True,van=True,round_=.35,roofx=.84,fo=.95,crown=.07,lamp=(.30,.16));e=a[3];D=a[2]
    for s in(-1,1): e['patch_x'](-2.2,2.0,.80,.94,s,'misc',13,.005,24,1);e['patch_x'](-2.2,2.0,.70,.745,s,'misc',14,.005,24,1)
    D.box((0,1.35,2.22),(.42,.05,.09),pal=9);finish('combi',*a,.20,8)
def bus():
    a=car('bus',10.2,2.50,3.05,5.4,wr=.48,ww=.30,gc=.34,hood=1.20,nose=1.12,belt=1.45,trunk=1.47,tail=1.40,ws=(5.0,4.82),rw=(-5.02,-4.95),pil=[0,.02,.10,.125,.24,.255,.37,.385,.50,.515,.63,.645,.76,.775,.89,.905,.975,1],box=True,van=True,bus=True,round_=.35,roofx=.90,fo=2.2,crown=.09,lamp=(.36,.18));e=a[3];D=a[2]
    for s in(-1,1): e['patch_x'](-4.8,4.6,.95,1.10,s,'misc',14,.006,40,1);e['patch_x'](-4.8,4.6,.80,.88,s,'misc',13,.006,40,1)
    D.box((0,4.93,2.86),(.95,.03,.13),pal=0);finish('bus',*a,.30,8,wpal=9)
def truck(): # reparto
    a=car('truck',6.4,2.05,2.25,3.5,wr=.42,ww=.26,gc=.38,hood=1.20,nose=1.10,belt=1.32,trunk=.80,tail=.78,ws=(3.0,2.62),rw=(1.45,1.50),pil=[0,.12,.82,1],rows=1,box=True,van=False,round_=.35,roofx=.84,fo=1.15,crown=.07,lamp=(.32,.16));e=a[3];D=a[2]
    D.box((0,-.98,1.95),(1.08,2.18,1.12),'misc',9); 
    for s in(-1,1): D.add([(s*1.085,-2.9,1.35),(s*1.085,.95,1.35),(s*1.085,.95,2.65),(s*1.085,-2.9,2.65)],[[0,1,2,3] if s>0 else [3,2,1,0]],'decal',0,False,[[(0,0),(1,0),(1,1),(0,1)] if s>0 else [(0,1),(1,1),(1,0),(0,0)]])
    for z in(.84,3.06): D.box((0,-.98,z),(1.10,2.2,.035),pal=5)
    finish('truck',*a,.26,8,wpal=9)
def vocho():
    a=car('vocho',4.05,1.54,1.50,2.40,wr=.32,ww=.17,gc=.20,hood=.86,nose=.55,belt=.92,trunk=.86,tail=.52,ws=(.72,.42),rw=(-1.20,-.70),pil=[0,.07,.55,.62,.90,1],round_=1.2,roofx=.70,crown=.10,lamp=(.20,.16));finish('vocho',*a,.17,0,wpal=2)
def moto():
    bpy.ops.wm.read_factory_settings(use_empty=True);mats();g=G(); wr=.31;ya,yb=.66,-.66
    g.ell((0,.16,.80),(.135,.27,.13),'paint'); g.ell((0,-.62,.80),(.10,.30,.07),'paint'); g.box((0,-.28,.80),(.12,.34,.045),pal=0,taper=.85); g.box((0,.0,.44),(.13,.20,.15),pal=5,taper=.9); g.cyl((0,.03,.48),(0,.20,.70),.075,pal=5)
    for s in(-1,1):
        g.cyl((s*.085,ya,wr),(s*.085,ya-.24,.92),.024,pal=2); g.cyl((s*.07,yb,wr),(s*.10,-.10,.42),.022,pal=0); g.cyl((s*.10,yb+.06,.36),(s*.11,-.38,.74),.024,pal=2); g.cyl((0,ya-.27,.99),(s*.36,ya-.42,1.06),.014,pal=0);g.cyl((s*.27,ya-.38,1.045),(s*.37,ya-.43,1.065),.02,pal=0)
        g.cyl((s*.2,ya-.34,1.05),(s*.30,ya-.28,1.22),.008,pal=0);g.box((s*.31,ya-.28,1.25),(.06,.012,.035),pal=2);g.cyl((s*.02,-.05,.28),(s*.22,-.05,.28),.014,pal=0); g.ell((s*.17,ya-.12,.86),(.03,.03,.03),pal=8,nu=8,nv=5)
    g.cyl((.13,.12,.34),(.15,-.72,.40),.045,pal=2); g.ell((0,ya-.16,.92),(.10,.07,.10),pal=0); g.cyl((0,ya-.13,.92),(0,ya-.085,.92),.082,'lf'); g.box((0,-.93,.74),(.06,.02,.03),'lr')
    g.torus((0,ya,wr),wr*1.13,.03,(1,0,0),'paint',n=10,m=6,arc=(.55,2.2)); g.torus((0,yb,wr),wr*1.14,.035,(1,0,0),pal=0,n=10,m=6,arc=(.4,2.2))
    b=g.obj('Body');smooth(b,45)
    for v in []:pass
    Ws=[]
    for n,y in(('WFL',ya),('WRL',yb)): w=wheel(wr,.11,9,5);w.name=n;w.location=(0,y,wr);Ws.append(w)
    c=[]
    for x in [b]+Ws: k=x.copy();k.data=x.data.copy();bpy.context.scene.collection.objects.link(k);bpy.context.view_layer.update();k.data.transform(x.matrix_world);k.matrix_world=Matrix.Identity(4);c.append(k)
    bpy.ops.object.select_all(action='DESELECT');[x.select_set(True) for x in c];bpy.context.view_layer.objects.active=c[0];bpy.ops.object.join();f=c[0];f.name='Far';m=f.modifiers.new('d','DECIMATE');m.ratio=.22;bake(f)
    bpy.ops.object.select_all(action='SELECT');bpy.ops.export_scene.gltf(filepath=OUT+'/moto.glb',export_format='GLB',use_selection=True,export_image_format='NONE',export_animations=False)
    SP['moto']=dict(wheelbase=ya-yb,ya=ya,yb=yb,track=0,wr=wr,L=2.0,W=.7,H=1.15,gc=.25,seat=[0,.80,.30],hinge=[0,0]);print('moto ok')
def heli():
    bpy.ops.wm.read_factory_settings(use_empty=True);mats();g=G()
    g.ell((0,.6,1.6),(.95,2.0,.95),'paint',0,20,12); g.ell((0,1.35,1.72),(.84,1.34,.80),'glass',0,20,12); g.cyl((0,-1.0,1.85),(0,-5.6,2.25),.34,'paint',n=14,r2=.12); g.box((0,-5.6,2.75),(.03,.32,.62),'paint',taper=.6); g.box((0,-5.1,2.25),(.95,.18,.02),'paint'); g.box((0,.2,2.6),(.38,.8,.22),'paint',taper=.7); g.cyl((0,.2,2.7),(0,.2,3.1),.06,pal=5)
    for s in(-1,1):
        g.cyl((s*.9,-1.1,.25),(s*.9,2.1,.25),.045,pal=0);g.cyl((s*.9,2.1,.25),(s*.9,2.45,.45),.045,pal=0)
        for y in(-.4,1.3): g.cyl((s*.9,y,.25),(s*.55,y,.95),.035,pal=0)
    g.ell((0,2.3,.72),(.16,.16,.16),pal=0); g.cyl((0,2.3,.62),(0,2.44,.56),.12,'lf')
    b=g.obj('Body');smooth(b,45); g=G(); g.cyl((0,0,0),(0,0,.1),.12,pal=5)
    for s in(-1,1): g.box((0,s*2.4,.06),(.13,2.3,.015),pal=0)
    r=g.obj('Rotor');r.location=(0,.2,3.1); g=G();g.box((0,0,0),(.015,.06,.6),pal=0);t=g.obj('TailRotor');t.location=(.12,-5.6,2.55)
    bpy.ops.object.select_all(action='SELECT');bpy.ops.export_scene.gltf(filepath=OUT+'/heli.glb',export_format='GLB',use_selection=True,export_image_format='NONE',export_animations=False);print('heli ok')
ALL=dict(sedan=sedan,taxi=taxi,hatch=hatch,suv=suv,pickup=pickup,polpickup=lambda:pickup('polpickup',True),patrol=patrol,sport=sport,combi=combi,bus=bus,truck=truck,vocho=vocho,moto=moto,heli=heli)
if __name__=='__main__':
    import json
    palette(); names=sys.argv[1:] or list(ALL)
    for n in names: ALL[n]()
    for k,v in SP.items(): json.dump(v,open(f'{OUT}/{k}.json','w'))
