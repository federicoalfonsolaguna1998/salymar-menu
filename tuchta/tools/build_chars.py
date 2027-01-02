"""Genera personajes riggeados (GLB) a partir de datos CC0 de MakeHuman + esqueleto UAL (Quaternius, CC0).
No ejecuta codigo de terceros: solo lee mallas/targets/pesos como datos."""
import struct,json,gzip,glob,os,io,sys,colorsys,random
import numpy as np
from PIL import Image,ImageFilter,ImageDraw
SRC=os.environ.get('TSRC','/root/src'); A=SRC+'/ara/package/assets/'; M=SRC+'/mpfb2/src/mpfb/data/'
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game/chars'); os.makedirs(OUT,exist_ok=True)
def pack(f):
    d=gzip.decompress(open(f,'rb').read()); n=struct.unpack('<I',d[4:8])[0]; h=json.loads(d[8:8+n]); b=d[8+n:]
    return h['meta'],{a['name']:np.frombuffer(b,dtype={'Uint32Array':'<u4','Float32Array':'<f4','Uint8Array':'u1','Uint16Array':'<u2'}[a['type']],count=a['length'],offset=a['offset']) for a in h['arrays']}
_,B=pack(A+'base.pack'); P0=B['positions'].reshape(-1,3).astype(float)
def target(name):
    v=np.zeros_like(P0)
    for l in gzip.open(M+'targets/'+name+'.target.gz','rt'):
        if l[0]=='#' or not l.strip(): continue
        a=l.split(); v[int(a[0])]+=[float(x) for x in a[1:4]]
    return v
_tc={}
def T(n):
    if n not in _tc:_tc[n]=target(n)
    return _tc[n]
# grupos joint-*
JG={};g=None
for l in open(M+'3dobjs/base.obj'):
    if l.startswith('g '): g=l.split()[1]; JG.setdefault(g,set())
    elif l.startswith('f ') and g.startswith('joint'): JG[g].update(int(x.split('/')[0])-1 for x in l.split()[1:])
RIG=json.load(open(M+'rigs/standard/rig.game_engine.json')); WJ=json.load(open(M+'rigs/standard/weights.game_engine.json'))['weights']
# --- UAL skeleton
b=open(SRC+'/mork_UAL1_Standard.glb','rb').read(); n=struct.unpack('<I',b[12:16])[0]; UJ=json.loads(b[20:20+n])
def q2m(q):
    x,y,z,w=q; return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def m2q(m):
    t=np.trace(m)
    if t>0: s=np.sqrt(t+1)*2; q=[(m[2,1]-m[1,2])/s,(m[0,2]-m[2,0])/s,(m[1,0]-m[0,1])/s,s/4]
    else:
        i=int(np.argmax(np.diag(m)));j=(i+1)%3;k=(i+2)%3; s=np.sqrt(max(1e-12,1+m[i,i]-m[j,j]-m[k,k]))*2; q=[0]*4
        q[i]=s/4;q[j]=(m[j,i]+m[i,j])/s;q[k]=(m[k,i]+m[i,k])/s;q[3]=(m[k,j]-m[j,k])/s
    q=np.array(q); return q/np.linalg.norm(q)
UN=UJ['nodes'];JO=UJ['skins'][0]['joints'];par={}
for i,nd in enumerate(UN):
    for c in nd.get('children',[]): par[c]=i
def glob_t(i):
    nd=UN[i]; m=np.eye(4); m[:3,:3]=q2m(nd.get('rotation',[0,0,0,1]))*np.array(nd.get('scale',[1,1,1])); m[:3,3]=nd.get('translation',[0,0,0])
    return glob_t(par[i])@m if i in par else m
BN=[UN[i]['name'] for i in JO]; UG=[glob_t(i) for i in JO]; UP=np.array([m[:3,3] for m in UG]); UR=[m[:3,:3]/np.linalg.norm(m[:3,:3],axis=0) for m in UG]
idx={n:i for i,n in enumerate(BN)}; PAR=[BN.index(UN[par[i]]['name']) if par.get(i) in JO else -1 for i in JO]
if __name__=='__main__': print('UAL pelvis',UP[idx['pelvis']],'head',UP[idx['Head']],'hand_l',UP[idx['hand_l']],UP[idx['upperarm_l']],'foot',UP[idx['foot_l']])
def rigname(n): return {'Head':'head'}.get(n,n)
def jpos(P,spec):
    s=spec['strategy']
    if s=='CUBE': return P[list(JG[spec['cube_name']])].mean(0)
    if s=='MEAN': return P[spec['vertex_indices']].mean(0)
    if s=='VERTEX': return P[spec['vertex_index']]
    raise Exception(spec)
# matriz de pesos nv x nb
W0=np.zeros((len(P0),len(BN)))
low={k.lower():k for k in WJ}
for i,nm in enumerate(BN):
    k=low.get(rigname(nm).lower())
    if k:
        for v,w in WJ[k]: W0[v,i]+=w
s=W0.sum(1); W0[s<1e-6,idx['pelvis']]=1; W0/=W0.sum(1,keepdims=True)
def rot_between(a,b):
    a=a/np.linalg.norm(a);b=b/np.linalg.norm(b);v=np.cross(a,b);c=a@b
    if c>0.99999:return np.eye(3)
    K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]);return np.eye(3)+K+K@K/(1+c)
def frame(d,s):
    d=d/np.linalg.norm(d); s=s-d*(s@d); s/=np.linalg.norm(s); return np.stack([d,s,np.cross(d,s)],1)
CH={'pelvis':'spine_01','spine_01':'spine_02','spine_02':'spine_03','spine_03':'neck_01','neck_01':'Head'}
for S in 'lr':
    for a,c in [('clavicle','upperarm'),('upperarm','lowerarm'),('lowerarm','hand'),('thigh','calf'),('calf','foot'),('foot','ball')]: CH[f'{a}_{S}']=f'{c}_{S}'
    for f in ('index','middle','ring','pinky','thumb'):
        for k in (1,2): CH[f'{f}_0{k}_{S}']=f'{f}_0{k+1}_{S}'
        CH[f'{f}_03_{S}']=f'{f}_04_leaf_{S}'
def body(gender='male',race=(.5,.45,.05),age=.0,muscle=.5,weight=.5,extra={}):
    P=P0.copy()
    for a,aw in (('young',1-age),('old',age)):
        if aw<=0: continue
        for r,rw in zip(('caucasian','asian','african'),race):
            if rw>0: P+=T(f'macrodetails/{r}-{gender}-{a}')*rw*aw
        def tri(x): return {'min':max(0,1-2*x),'average':1-abs(2*x-1),'max':max(0,2*x-1)}
        for mk,mw in tri(muscle).items():
            for wk,ww in tri(weight).items():
                if mw*ww>0: P+=T(f'macrodetails/universal-{gender}-{a}-{mk}muscle-{wk}weight')*mw*ww*aw
    for k,v in extra.items(): P+=T(k)*v
    return P
def rig(P):
    """devuelve skinner() y nuevas posiciones de huesos en pose UAL, a escala UAL"""
    lowR={k.lower():k for k in RIG}; H={}
    for nm in BN:
        k=lowR.get(rigname(nm).lower())
        if k: H[nm]=jpos(P,RIG[k]['head'])
    for nm in BN:
        if nm.endswith('_leaf_l') or nm.endswith('_leaf_r'):
            p=BN[PAR[idx[nm]]]; k=lowR[rigname(p).lower()]; H[nm]=jpos(P,RIG[k]['tail'])
    H['root']=np.array([H['pelvis'][0]*0,P[:13380,1].min(),0.])
    R={};N={}
    for i,nm in enumerate(BN):
        p=BN[PAR[i]] if PAR[i]>=0 else None
        u=lambda a:UP[idx[a]]
        if nm=='root': R[nm]=np.eye(3)
        elif nm.startswith('hand_'):
            S=nm[-1]; f=lambda X:frame(X(f'middle_01_{S}')-X(nm),X(f'index_01_{S}')-X(f'pinky_01_{S}'))
            R[nm]=f(u)@f(lambda a:H[a]).T
        elif nm.startswith('ball') or nm=='Head': R[nm]=np.eye(3)
        elif nm in CH: R[nm]=rot_between(H[CH[nm]]-H[nm],u(CH[nm])-u(nm))
        else: R[nm]=R[p]
        if nm.startswith('foot'): R[nm]=rot_between((H[CH[nm]]-H[nm])*[1,0,1],(u(CH[nm])-u(nm))*[1,0,1])
        N[nm]=H[nm].copy() if p is None else N[p]+R[p]@(H[nm]-H[p])
    def skin(V,Wt):
        o=np.zeros_like(V)
        for i,nm in enumerate(BN):
            w=Wt[:,i:i+1]
            if w.any(): o+=w*((V-H[nm])@R[nm].T+N[nm])
        return o
    return skin,N
def tile(im,sz): return im.convert('RGBA').resize((sz,sz),Image.LANCZOS)
def tx(n):
    import warnings; warnings.simplefilter('ignore')
    for e in('.jpg','.png'):
        if os.path.exists(A+'textures/'+n+e): return Image.open(A+'textures/'+n+e).convert('RGBA')
    raise Exception(n)
def recolor(im,rgb,mask=None,strength=1.0,gain=1.0):
    a=np.asarray(im.convert('RGBA')).astype(float); L=a[...,:3]@[.3,.59,.11]; m=np.ones(L.shape,bool) if mask is None else mask(a)
    ref=np.median(L[m]) if m.any() else 128; c=np.array(rgb,float)
    n=(c*(L/ref*gain)[...,None]).clip(0,255); a[...,:3][m]=a[...,:3][m]*(1-strength)+n[m]*strength
    return Image.fromarray(a.clip(0,255).astype('u1'),'RGBA')
def blue_shirt(a):
    r,g,b=a[...,0],a[...,1],a[...,2]; m=(b>r*1.55)&(b>90)|((r>170)&(g<175)&(b<110)); return m
def half(y0,y1): # mascara por banda vertical de textura
    def f(a):
        m=np.zeros(a.shape[:2],bool); h=a.shape[0]; m[int(y0*h):int(y1*h)]=1; return m
    return f
OUTF={ # id -> (pack, tex, [(x0,y0,x1,y1) zona camisa], logo rect)
 'tee2':('male_casualsuit02','outfit_male_casualsuit02',(0,0,1,.40),(.5,.03,.76,.22)),
 'tee4':('male_casualsuit04','outfit_male_casualsuit04',(0,0,1,.40),(.5,.03,.76,.22)),
 'long6':('male_casualsuit06','outfit_male_casualsuit06',(0,0,1,.43),(.1,.05,.75,.28)),
 'shirt3':('male_casualsuit03','outfit_male_casualsuit03',None,None),
 'jacket5':('male_casualsuit05','outfit_male_casualsuit05',None,None),
 'work':('male_worksuit01','outfit_male_worksuit01',None,None),
 'suit':('male_elegantsuit01','outfit_male_elegantsuit01',None,None),
 'f1':('female_casualsuit01','outfit_female_casualsuit01',(0,0,1,.42),(.66,.1,.9,.32)),
 'f2':('female_casualsuit02','outfit_female_casualsuit02',(0,0,1,.40),(.66,.1,.9,.32)),
 'fs':('female_sportsuit01','outfit_female_sportsuit01',(0,0,1,.42),(.66,.1,.9,.32)),
 'fe':('female_elegantsuit01','outfit_female_elegantsuit01',None,None),
 'dress':('toigo_halter_dress_midi','outfit_toigo_halter_dress_midi',None,None),
 'dressr':('toigo_bodice_dress_with_lace_ruffle_skirt','outfit_toigo_bodice_dress_with_lace_ruffle_skirt',None,None),
}
def outfit_tex(o,top=None,bottom=None,print_=None,whole=None):
    pk,t,zone,logo=OUTF[o]; im=tx(t).resize((1024,1024)); a=np.asarray(im).copy().astype(float); h=1024
    if logo:
        x0,y0,x1,y1=[int(v*h) for v in logo]; reg=a[y0:y1,x0:x1,:3]; med=np.median(a[y0:y1,x0:x1,:3].reshape(-1,3),0)
        d=np.abs(reg-med).sum(-1); msk=Image.fromarray(((d>70)*255).astype('u1')).filter(ImageFilter.MaxFilter(7)); mm=np.asarray(msk)>0; reg[mm]=med+np.random.default_rng(1).normal(0,3,(mm.sum(),1))
    if zone and top is not None:
        x0,y0,x1,y1=[int(v*h) for v in zone]; yy=np.arange(h)[:,None]
        R,G,Bc=a[...,0],a[...,1],a[...,2]
        if o in('long6',): m=(np.minimum(np.minimum(R,G),Bc)>150)&(np.arange(h)[:,None]<y1+40)
        else: m=((Bc>R*1.45)&(np.arange(h)[:,None]<y1))|((R>G*1.5)&(R>130)); m|=(np.arange(h)[:,None]>y1)&(np.arange(h)[None,:]>.74*h)
        if o in('tee2',): m=(np.arange(h)[:,None]<y1+25)|(np.arange(h)[None,:]>.78*h)
        L=a[...,:3]@[.3,.59,.11]; ref=np.median(L[m]); a[...,:3][m]=(np.array(top,float)*(L[m]/ref)[:,None].clip(.55,1.25))
    if bottom is not None:
        yl=int(.42*h); m=np.zeros((h,h),bool); m[yl:,:int(.74*h)]=1; L=a[...,:3]@[.3,.59,.11]; ref=np.median(L[m]); a[...,:3][m]=np.array(bottom,float)*((L[m]/ref)[:,None].clip(.5,1.5))
    im=Image.fromarray(a.clip(0,255).astype('u1'),'RGBA')
    if whole is not None: im=recolor(im,whole,None,.9)
    if print_:
        d=ImageDraw.Draw(im); x0,y0,x1,y1=[int(v*h) for v in (logo or (.2,.2,.4,.3))]; cx=(x0+x1)//2; cy=(y0+y1)//2
        from PIL import ImageFont; f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',46); d.text((cx,cy),print_[0],font=f,fill=print_[1],anchor='mm')
    return im
def proxy(P,f):
    m,a=pack(A+'proxies/'+f+'.pack'); sc=[abs(P[int(s[0])][i]-P[int(s[1])][i])/s[2] for i,s in enumerate(m['scale'])]
    r=a['refs'].reshape(-1,3); w=a['weights'].reshape(-1,3); V=(P[r]*w[...,None]).sum(1)+a['offsets'].reshape(-1,3)*sc
    Wt=(W0[r]*w[...,None]).sum(1).clip(0); Wt/=Wt.sum(1,keepdims=True)
    fs=a['faceSizes'];fv=a['faceVerts'];fu=a['faceUVs'];F=[];k=0
    for s in fs.tolist():
        F.append((fv[k:k+s],fu[k:k+s])) if s>=3 else None; k+=4
    return V,Wt,F,a['uvs'].reshape(-1,2),set(a['deleteVerts'].tolist()) if 'deleteVerts' in a else set()
def facequads():
    fv=B['faceVerts'].reshape(-1,4);fu=B['faceUVs'].reshape(-1,4); return fv,fu
def vnormals(V,F):
    N=np.zeros_like(V)
    for f in F:
        q=V[f]; nn=np.cross(q[2]-q[0],q[3]-q[1]) if len(f)>3 else np.cross(q[1]-q[0],q[2]-q[0])
        for v in f:N[v]+=nn
    l=np.linalg.norm(N,axis=1,keepdims=True); return N/np.maximum(l,1e-9)
def write_glb(path,N,surfs,tex,ntex=None,otex=None):
    """surfs: [(pos,nor,uv,joints,weights,idx,alpha)]"""
    buf=bytearray();views=[];acc=[]
    def add(arr,ct,ty,tgt=None,mm=False):
        while len(buf)%4: buf.append(0)
        o=len(buf);buf.extend(arr.tobytes());views.append({'buffer':0,'byteOffset':o,'byteLength':arr.nbytes,**({'target':tgt} if tgt else{})})
        d={'bufferView':len(views)-1,'componentType':ct,'count':len(arr) if ty!='SCALAR' else arr.size,'type':ty}
        if mm:d['min']=arr.min(0).tolist();d['max']=arr.max(0).tolist()
        acc.append(d);return len(acc)-1
    prims=[]
    for k,(p,nr,uv,j,w,ix,al) in enumerate(surfs):
        prims.append({'attributes':{'POSITION':add(p.astype('<f4'),5126,'VEC3',34962,True),'NORMAL':add(nr.astype('<f4'),5126,'VEC3',34962),'TEXCOORD_0':add(uv.astype('<f4'),5126,'VEC2',34962),'JOINTS_0':add(j.astype('u1'),5121,'VEC4',34962),'WEIGHTS_0':add(w.astype('<f4'),5126,'VEC4',34962)},'indices':add(ix.astype('<u4').ravel(),5125,'SCALAR',34963),'material':k})
    Gs=[];
    for i,nm in enumerate(BN): m=np.eye(4);m[:3,:3]=UR[i];m[:3,3]=N[nm];Gs.append(m)
    ibm=np.stack([np.linalg.inv(m).T for m in Gs]).astype('<f4').reshape(-1,16); ia=add(ibm,5126,'MAT4')
    nodes=[]
    for i,nm in enumerate(BN):
        l=np.linalg.inv(Gs[PAR[i]])@Gs[i] if PAR[i]>=0 else Gs[i]
        ch=[k for k in range(len(BN)) if PAR[k]==i]; nodes.append({'name':nm,'rotation':m2q(l[:3,:3]).tolist(),'translation':l[:3,3].tolist(),**({'children':ch} if ch else{})})
    nb=len(nodes); nodes.append({'name':'Body','mesh':0,'skin':0}); nodes.append({'name':'Armature','children':[0,nb]})
    base=os.path.basename(path)[:-4]; tex.save(path[:-4]+'.png')
    imgs=[{'uri':base+'.png'}]; 
    if ntex: ntex.convert('RGB').save(path[:-4]+'_n.png'); imgs.append({'uri':base+'_n.png'}); otex.resize((otex.width//2,)*2,Image.LANCZOS).save(path[:-4]+'_o.png'); imgs.append({'uri':base+'_o.png'})
    mats=[]
    for s in surfs:
        m={'name':'hair' if s[6] else 'body','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0,'roughnessFactor':.55 if s[6] else .78}}
        if s[6]: m['alphaMode']='MASK';m['alphaCutoff']=.35;m['doubleSided']=True
        if ntex: m['normalTexture']={'index':1}; m['occlusionTexture']={'index':2}; m['pbrMetallicRoughness'].update(metallicRoughnessTexture={'index':2},metallicFactor=1,roughnessFactor=1)
        mats.append(m)
    js={'asset':{'version':'2.0','generator':'tuchta build_chars'},'scene':0,'scenes':[{'nodes':[nb+1]}],'nodes':nodes,'meshes':[{'name':'Body','primitives':prims}],'skins':[{'joints':list(range(nb)),'skeleton':0,'inverseBindMatrices':ia}],
        'materials':mats,'textures':[{'source':i} for i in range(len(imgs))],'images':imgs,'accessors':acc,'bufferViews':views,'buffers':[{'byteLength':len(buf)}]}
    jb=json.dumps(js).encode(); jb+=b' '*(-len(jb)%4); buf+=b'\0'*(-len(buf)%4)
    open(path,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(jb)+len(buf))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(buf),b'BIN\0')+bytes(buf))
SK={}
def skin_tex(g,mix,tone,age=0):
    a=np.zeros((1024,1024,3))
    for k,w in mix.items(): a+=np.asarray(tx('skin_'+k).convert('RGB').resize((1024,1024),Image.LANCZOS)).astype(float)*w
    return Image.fromarray((a*np.array(tone)).clip(0,255).astype('u1')).convert('RGBA')
def cloth(rgb,seed=0):
    r=np.random.default_rng(seed); nz=r.normal(0,7,(256,256)); nz+=np.sin(np.arange(256)*1.6)[None]*4; a=np.array(rgb,float)+nz[...,None]; return Image.fromarray(a.clip(0,255).astype('u1')).convert('RGBA')
def pbr(im,t):
    '''normal y ORM derivados del dibujo de cada pieza (poros, costuras, trama)'''
    k,base,con={'skin':(1.6,.50,.5),'hair':(3.,.42,.4),'shoes':(2.5,.48,.5),'eyes':(0,.08,0),'brow':(0,.6,0),'outfit':(2.5,.84,.3)}.get(t,(3.,.80,.3))
    L=np.asarray(im.convert('L').filter(ImageFilter.GaussianBlur(.8))).astype(float)/255; lo=np.asarray(im.convert('L').filter(ImageFilter.GaussianBlur(9))).astype(float)/255; h=L-lo
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*k; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*k; n=np.stack([-dx,dy,np.ones_like(h)],2); n/=np.linalg.norm(n,axis=2,keepdims=True)
    o=np.stack([(1+h*3).clip(.45,1),(base-h*con).clip(.05,1),np.zeros_like(h)],2); return Image.fromarray(((n*.5+.5)*255).astype('u1')),Image.fromarray((o*255).astype('u1'))
def make(name,g='male',race=(.5,.45,.05),age=0,muscle=.5,weight=.5,skin=None,tone=(.86,.78,.70),outfit='tee4',oargs={},shoes='shoes02',hair='short02',haircol=(28,22,20),brow='eyebrow001',
         cap=None,hat=None,mask=None,vest=None,gloves=None,size=1024,nmap=False,extra={}):
    P=body(g,race,age,muscle,weight,extra); skinf,N=rig(P); parts=[] # (V,W,F(list of (v,uvarray)),alpha)
    k=UP[idx['pelvis']][1]-UP[idx['root']][1]; sc=k/(N['pelvis'][1]-N['root'][1])
    S2=size//2;S4=size//4
    atlas=Image.new('RGBA',(size,size),(40,40,40,255)); nat=Image.new('RGB',(size,size),(128,128,255)); orm=Image.new('RGB',(size,size),(255,200,0))
    TL={'skin':(0,0,S2),'outfit':(S2,0,S2),'hair':(S2,S2,S2),'shoes':(0,S2,S4),'eyes':(S4,S2,S4//2),'brow':(S4,S2+S4//2,S4//2),'c1':(0,S2+S4,S4//2),'c2':(S4//2,S2+S4,S4//2),'c3':(0,S2+S4+S4//2,S4//2),'hat':(S4,S2+S4,S4)}
    def put(t,im,nrm=None):
        x,y,s=TL[t];atlas.paste(tile(im,s),(x,y)); 
        n_,o_=pbr(im.convert('RGBA').resize((s,s),Image.LANCZOS),t); nat.paste(nrm.convert('RGB').resize((s,s),Image.LANCZOS) if nrm is not None else n_,(x,y)); orm.paste(o_,(x,y))
    def uvm(uv,t): x,y,s=TL[t]; u=uv.copy().clip(0.003,.997); return np.stack([(x+u[:,0]*s)/size,(y+(1-u[:,1])*s)/size],1)
    skin=skin or ({'young_asian_male':.45,'young_caucasian_male':.35,'young_african_male':.2} if g=='male' else {'young_asian_female':.45,'young_caucasian_female':.35,'young_african_female':.2})
    put('skin',skin_tex(g,skin,tone))
    pk=OUTF[outfit][0]; oi=outfit_tex(outfit,**oargs); nf=A+f'textures/outfit_{pk}_normal.jpg'; put('outfit',oi,Image.open(nf) if os.path.exists(nf) else None)
    oV,oW,oF,oU,oD=proxy(P,'outfit_'+pk); sV,sW,sF,sU,sD=proxy(P,'shoes_'+shoes); put('shoes',tx('outfit_'+shoes))
    fv,fu=facequads(); dele=np.zeros(len(P0),bool); dele[list(oD|sD)]=1
    bodyF=[i for i in range(len(fv)) if fv[i].max()<13380 and not dele[fv[i]].all()]
    BU=uvm(B['uvs'].reshape(-1,2).astype(float),'skin')
    bf=[(fv[i],BU[fu[i]]) for i in bodyF]; parts.append([P,W0,bf,False])
    parts.append([oV,oW,[(f,uvm(oU[u].astype(float),'outfit')) for f,u in oF],False])
    parts.append([sV,sW,[(f,uvm(sU[u].astype(float),'shoes')) for f,u in sF],False])
    eV,eW,eF,eU,_=proxy(P,'eyes_low-poly'); put('eyes',tx('eyes_darkbrown').convert('RGBA')); ebg=Image.new('RGBA',(256,256),(235,230,225,255)); ei=tx('eyes_darkbrown').resize((256,256)); ebg.alpha_composite(ei); put('eyes',ebg)
    parts.append([eV,eW,[(f,uvm(eU[u].astype(float),'eyes')) for f,u in eF],False])
    bV,bW,bF,bU,_=proxy(P,'eyebrows_'+brow); bi=tx('eyebrows_'+brow); bi=Image.merge('RGBA',[Image.new('L',bi.size,c) for c in (30,22,18)]+[bi.getchannel('A')]); put('brow',bi)
    parts.append([bV,bW,[(f,uvm(bU[u].astype(float),'brow')) for f,u in bF],True])
    hy=jpos(P,RIG['head']['head'])[1]; top=P[:13380,1].max(); hh=top-hy; capline=hy+hh*.60
    if hair:
        hV,hW,hF,hU,_=proxy(P,'hair_'+hair); hi=tx('hair_'+hair); al=hi.getchannel('A'); hi=recolor(hi,haircol,lambda a:a[...,3]>40,1,1); 
        if hair.startswith('culturalibre_hair_05'): al=Image.new('L',hi.size,255)
        hi.putalpha(al); put('hair',hi)
        if cap or hat: hF=[x for x in hF if hV[x[0]][:,1].mean()<capline-.02*hh]
        parts.append([hV,hW,[(f,uvm(hU[u].astype(float),'hair')) for f,u in hF],True])
    BNv=vnormals(P,[fv[i] for i in range(len(fv)) if fv[i].max()<13380])
    def shell(V,Wt,Nr,faces,off,t):
        used=sorted({int(v) for f in faces for v in f}); mp={v:i for i,v in enumerate(used)}; VV=V[used]+Nr[used]*off
        lo=VV.min(0);hi=VV.max(0); pu=np.stack([(VV[:,0]-lo[0])/(hi[0]-lo[0]+1e-6),(VV[:,1]-lo[1])/(hi[1]-lo[1]+1e-6)],1)*.94+.03; pu=uvm(pu,t)
        parts.append([VV,Wt[used],[(np.array([mp[int(v)] for v in f]),pu[[mp[int(v)] for v in f]]) for f in faces],False])
    headF=[f for f in fv if f.max()<13380 and P[f][:,1].min()>hy-.35*hh]
    if cap:
        put('c1',cloth(cap)); cf=[f for f in headF if P[f][:,1].mean()+.25*(P[f][:,2].mean()-P[headF[0]][:,2].mean())*0>capline]
        cen=np.array([0,(capline+top)/2,np.mean([P[f][:,2].mean() for f in cf])]); rad=P[:13380][P[:13380,1]>capline-.1*hh]; rx=np.abs(rad[:,0]).max()*1.10; zc=(rad[:,2].max()+rad[:,2].min())/2; rz=(rad[:,2].max()-rad[:,2].min())/2*1.10
        V=[];F=[];nu,nv=20,6
        for j in range(nv+1):
            a=j/nv*np.pi/2
            for i in range(nu): t=i/nu*2*np.pi; V.append([np.sin(t)*rx*np.cos(a)**.55,capline-.06*hh+np.sin(a)*(top-capline)*1.28,zc+np.cos(t)*rz*np.cos(a)**.55])
        for j in range(nv):
            for i in range(nu): F.append([j*nu+i,j*nu+(i+1)%nu,(j+1)*nu+(i+1)%nu,(j+1)*nu+i])
        b0=len(V) # visera
        for r in range(4):
            for i in range(9): t=(i/8-.5)*2.2; e=1+r/3*.62*np.cos(t*.72)**1.2; V.append([np.sin(t)*rx*(1+.06*r),capline-.06*hh-.03*r*hh*.6-.035*abs(t)**2*hh*r/3,zc+np.cos(t)*rz*e+.0])
        for r in range(3):
            for i in range(8): q=[b0+r*9+i,b0+r*9+i+1,b0+(r+1)*9+i+1,b0+(r+1)*9+i];F.append(q[::-1]);F.append(q)
        V=np.array(V);U=uvm(np.stack([(V[:,0]/rx+1)/2*.9+.05,((V[:,1]-capline)/hh+.3)*.8],1).clip(0,1),'c1'); w=np.zeros((len(V),len(BN)));w[:,idx['Head']]=1
        parts.append([V,w,[(np.array(f),U[f]) for f in F],False])
    if hat:
        hV,hW,hF,hU,_=proxy(P,'hat_fedora01'); c=hV.mean(0); r=np.linalg.norm((hV-c)[:,[0,2]],axis=1); hV=hV.copy(); m=r>np.percentile(r,55); hV[m,0]=c[0]+(hV[m,0]-c[0])*1.28; hV[m,2]=c[2]+(hV[m,2]-c[2])*1.18
        put('hat',recolor(tx('outfit_fedora01'),hat,None,1)); parts.append([hV,hW,[(f,uvm(hU[u].astype(float),'hat')) for f,u in hF],False])
    if mask:
        put('c2',cloth(mask,3)); ys=hy+hh*.16; zmid=np.mean([P[f][:,2].mean() for f in headF]); mf=[f for f in fv if f.max()<13380 and hy-.62*hh<P[f][:,1].mean()<ys and P[f][:,2].mean()>zmid-.25*hh and W0[f][:,idx['Head']].mean()+W0[f][:,idx['neck_01']].mean()>.8]
        shell(P,W0,BNv,mf,.07,'c2')
    if vest or gloves:
        ON=vnormals(oV,[f for f,_ in oF])
        if vest:
            put('c3',cloth(vest,5)); tor=oW[:,[idx['spine_01'],idx['spine_02'],idx['spine_03'],idx['pelvis']]].sum(1); y0=jpos(P,RIG['spine_01']['head'])[1]-.1; y1=jpos(P,RIG['upperarm_l']['head'])[1]-.55
            TV=oV[tor>.5];TW=oW[tor>.5]; zc=(TV[:,2].max()+TV[:,2].min())/2; nr,na=9,28; V=[];W=[]
            for r in range(nr):
                for q in range(na):
                    th=q/na*2*np.pi; d=np.array([np.sin(th),np.cos(th)]); topy=y1+.95*max(0,abs(np.cos(th))-.45)/.55; y=y0+(topy-y0)*min(r,nr-2)/(nr-2)
                    e=TV[:,[0,2]]-[0,zc]; sel=(np.abs(TV[:,1]-y)<.28); pr=e@d; la=np.abs(e@np.array([d[1],-d[0]])); s1=sel&(la<.28)&(pr>0); rad=(pr[s1].max() if s1.any() else 1.0)
                    rad+= .17 if r<nr-1 else .02
                    p=np.array([d[0]*rad,y,zc+d[1]*rad]); V.append(p); k=np.argsort(((TV-p)**2).sum(1))[:3]; W.append(TW[k].mean(0))
            V=np.array(V);
            for _ in range(2): G=V.reshape(nr,na,3); V=((G+.5*np.roll(G,1,1)+.5*np.roll(G,-1,1))/2).reshape(-1,3)
            F=[[r*na+q,r*na+(q+1)%na,(r+1)*na+(q+1)%na,(r+1)*na+q] for r in range(nr-1) for q in range(na)]
            def box(c,h):
                b0=len(V2);
                for sx in(-1,1):
                    for sy in(-1,1):
                        for sz in(-1,1): V2.append(c+h*np.array([sx,sy,sz]))
                for f in([0,1,3,2],[4,6,7,5],[0,4,5,1],[2,3,7,6],[0,2,6,4],[1,5,7,3]): F.append([b0+i for i in f])
            V2=list(V); fz=V[:,2].max(); ym=y0+(y1-y0)*.38
            for cx in(-.72,-.24,.24,.72): box(np.array([cx,ym,fz-.10-.16*abs(cx)]),np.array([.19,.36,.14]))
            for c in V2[len(V):]: W.append(TW[np.argmin(((TV-c)**2).sum(1))])
            V=np.array(V2); U=np.stack([(V[:,0]-V[:,0].min())/np.ptp(V[:,0]),(V[:,1]-V[:,1].min())/np.ptp(V[:,1])],1)*.9+.05; U=uvm(U,'c3'); parts.append([V,np.array(W),[(np.array(f),U[f]) for f in F],False])
        if gloves:
            put('c2',cloth(gloves,3)); hw=W0[:,[i for i,nm in enumerate(BN) if nm[:-2].split('_')[0] in('hand','index','middle','ring','pinky','thumb')]].sum(1); shell(P,W0,BNv,[f for f in fv if f.max()<13380 and hw[f].min()>.5],.025,'c2')
    surfs=[]
    for alpha in(False,True):
        pp=[];nn=[];uu=[];jj=[];ww=[];ii=[];o=0
        for V,Wt,F,a in parts:
            if a!=alpha or not F: continue
            V2=(skinf(V,Wt)-N['root'])*sc; NR=vnormals(V2,[f for f,_ in F]); mp={};li=[]
            vs=[];us=[];tri=[]
            for f,u in F:
                q=[]
                for v,t in zip(f,u):
                    key=(int(v),round(float(t[0]),5),round(float(t[1]),5))
                    if key not in mp: mp[key]=len(vs);vs.append(int(v));us.append(t)
                    q.append(mp[key])
                tri.append([q[0],q[1],q[2]]);
                if len(q)==4:tri.append([q[0],q[2],q[3]])
            w=Wt[vs];top4=np.argsort(-w,1)[:,:4];tw=np.take_along_axis(w,top4,1);tw/=tw.sum(1,keepdims=True)
            pp.append(V2[vs]);nn.append(NR[vs]);uu.append(np.array(us));jj.append(top4);ww.append(tw);ii.append(np.array(tri)+o);o+=len(vs)
        if pp: surfs.append((np.concatenate(pp),np.concatenate(nn),np.concatenate(uu),np.concatenate(jj),np.concatenate(ww),np.concatenate(ii),alpha))
    N2={k:(v-N['root'])*sc for k,v in N.items()}
    write_glb(f'{OUT}/{name}.glb',N2,surfs,atlas,nat,orm)
    print(name,'tris',[len(s[5]) for s in surfs],'verts',[len(s[0]) for s in surfs],'altura %.2f'%surfs[0][0][:,1].max())
HERO=dict(race=(.55,.4,.05),muscle=.62,weight=.42,tone=(.95,.88,.82),hair='short01',haircol=(22,18,17),brow='eyebrow006',size=2048,nmap=True)
SHIRTC=[(200,40,45),(235,235,230),(30,90,70),(40,45,60),(230,150,40),(90,120,170),(120,40,80),(60,60,60)]
L={
 'hero_0':dict(HERO,outfit='tee4',oargs=dict(top=(238,236,230)),shoes='shoes06'),
 'hero_1':dict(HERO,outfit='long6',oargs=dict(top=(38,40,46),bottom=(42,44,52)),shoes='shoes05'),
 'hero_2':dict(HERO,outfit='tee2',oargs=dict(top=(170,30,38)),shoes='shoes02',cap=(25,25,28)),
 'hero_3':dict(HERO,outfit='jacket5',oargs=dict(),shoes='shoes02'),
 'hero_4':dict(HERO,outfit='shirt3',oargs=dict(),shoes='shoes01',hat=(222,200,150)),
 'hero_5':dict(HERO,outfit='suit',oargs=dict(),shoes='shoes03'),
 'hero_6':dict(HERO,outfit='long6',oargs=dict(top=(70,78,52),bottom=(60,56,44)),shoes='shoes04',cap=(60,66,46),gloves=(30,30,30)),
 'm1':dict(outfit='tee4',oargs=dict(top=SHIRTC[0]),hair='short02',shoes='shoes06',weight=.62),
 'm2':dict(outfit='long6',oargs=dict(top=(150,175,205),bottom=(50,46,40)),hair='short04',shoes='shoes01',race=(.3,.65,.05)),
 'm3':dict(outfit='tee2',oargs=dict(top=(45,110,80)),hair='short03',shoes='shoes05',cap=(190,40,40),weight=.7,race=(.35,.6,.05)),
 'm4':dict(outfit='shirt3',hair='short04',shoes='shoes01',hat=(225,205,160),age=.75,race=(.3,.65,.05),haircol=(120,118,115),skin={'old_asian_male':.5,'old_caucasian_male':.3,'old_african_male':.2}),
 'm5':dict(outfit='work',hair='short01',shoes='shoes02',cap=(40,60,120),muscle=.65,race=(.4,.5,.1)),
 'm6':dict(outfit='suit',hair='short02',shoes='shoes03',age=.35,weight=.66),
 'm7':dict(outfit='tee4',oargs=dict(top=(232,170,40),bottom=(70,62,50)),hair='short01',shoes='shoes05',weight=.3,race=(.35,.6,.05)),
 'f1':dict(g='female',outfit='f1',oargs=dict(top=(205,70,110)),hair='long01',shoes='shoes05',race=(.45,.5,.05),brow='eyebrow003'),
 'f2':dict(g='female',outfit='dress',oargs=dict(whole=(190,90,50)),hair='ponytail01',shoes='shoes04',race=(.4,.55,.05),brow='eyebrow003',weight=.6),
 'f3':dict(g='female',outfit='f2',oargs=dict(top=(70,150,150)),hair='braid01',shoes='shoes06',race=(.3,.65,.05),brow='eyebrow004'),
 'f4':dict(g='female',outfit='fs',oargs=dict(top=(240,240,235)),hair='bob02',shoes='shoes06',race=(.6,.35,.05),brow='eyebrow004',weight=.66),
 'f5':dict(g='female',outfit='dressr',hair='braid01',shoes='shoes04',race=(.25,.7,.05),brow='eyebrow003',age=.5,weight=.68),
 'pol1':dict(outfit='work',oargs=dict(whole=(34,42,66)),hair='short04',shoes='shoes04',cap=(20,26,46),vest=(18,20,26),muscle=.68,gloves=(22,22,24)),
 'pol2':dict(outfit='work',oargs=dict(whole=(34,42,66)),hair='short04',shoes='shoes04',cap=(20,26,46),vest=(18,20,26),muscle=.6,weight=.66,race=(.3,.65,.05),mask=(16,18,24)),
 'en1':dict(outfit='tee4',oargs=dict(top=(28,28,30),bottom=(50,50,56)),hair='short04',shoes='shoes02',mask=(150,24,30),vest=(66,62,46),muscle=.66),
 'en2':dict(outfit='long6',oargs=dict(top=(96,84,62),bottom=(44,46,40)),hair='short04',shoes='shoes04',cap=(62,58,44),mask=(20,20,22),vest=(40,42,36),muscle=.7),
 'en3':dict(outfit='tee2',oargs=dict(top=(190,188,180)),hair='short01',shoes='shoes06',cap=(20,20,22),muscle=.75,weight=.55),
 'en4':dict(outfit='jacket5',hair='short01',shoes='shoes02',mask=(190,180,160),gloves=(20,20,20),muscle=.6),
 'boss':dict(outfit='shirt3',hair='short02',shoes='shoes01',hat=(40,36,34),age=.35,muscle=.6,weight=.78),
}
if __name__=='__main__':
    only=sys.argv[1:]
    for k,v in L.items():
        if only and k not in only: continue
        make(k,**v)
