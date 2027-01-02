"""Texturas: Poly Haven (CC0) + sinteticas (PIL). Salida game/tex"""
import os,json,subprocess,io,math,random
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageChops
H=os.path.dirname(os.path.abspath(__file__));O=H+'/../game/tex/';os.makedirs(O,exist_ok=True);C='/root/src/phtex/';os.makedirs(C,exist_ok=True)
def get(u): return subprocess.run(['curl','-sL','-m','120',u],capture_output=True).stdout
def ph(n,m):
    f=f'{C}{n}_{m}.jpg'
    if not os.path.exists(f):
        d=json.loads(get('https://api.polyhaven.com/files/'+n)); k={'d':['Diffuse','diff','Color'],'n':['nor_gl'],'a':['arm']}[m]
        for q in k:
            if q in d: open(f,'wb').write(get(d[q]['1k']['jpg']['url']));break
    return Image.open(f).convert('RGB')
def F(n,s):
    p={'lob':'lobster/package/400Regular/Lobster_400Regular.ttf','beb':'bebas-neue/package/400Regular/BebasNeue_400Regular.ttf','alf':'alfa-slab-one/package/400Regular/AlfaSlabOne_400Regular.ttf','pac':'pacifico/package/400Regular/Pacifico_400Regular.ttf','rub':'rubik/package/700Bold/Rubik_700Bold.ttf'}[n]
    return ImageFont.truetype('/root/src/fonts/'+p,s)
S=512
def gray(im,tgt=205,con=1.0):
    a=np.asarray(im).astype(float);L=a@[.3,.59,.11];low=np.asarray(Image.fromarray(L.astype('u1')).filter(ImageFilter.GaussianBlur(60))).astype(float);L=(L-low*.7)*con+low.mean()*.7;L=L/L.mean()*tgt
    return Image.fromarray(np.repeat(L.clip(0,255)[...,None],3,2).astype('u1'))
def fit(im): return im.resize((S,S),Image.LANCZOS)
FLAT=Image.new('RGB',(S,S),(128,128,255))
def nrm_from(h,k=2.5):
    h=np.asarray(h.convert('L')).astype(float)/255;dx=(np.roll(h,-1,1)-np.roll(h,1,1))*k;dy=(np.roll(h,1,0)-np.roll(h,-1,0))*k*-1
    n=np.stack([-dx,-dy*-1,np.ones_like(h)],2);n/=np.linalg.norm(n,axis=2,keepdims=True);return Image.fromarray(((n*.5+.5)*255).astype('u1'))
rng=np.random.default_rng(4)
def glassbg(seed,cur=True):
    r=np.random.default_rng(seed);y=np.linspace(0,1,S)[:,None];b=np.stack([46+52*(1-y),62+58*(1-y),76+66*(1-y)],2)*np.ones((S,S,1))
    im=Image.fromarray(b.astype('u1'));d=ImageDraw.Draw(im)
    if cur: # cortinas
        for x0,x1 in((0,150),(362,512)):
            for x in range(x0,x1,2): c=150+int(28*math.sin(x*.28)); d.line([(x,0),(x,S)],fill=(c,c-8,c-24),width=2)
    return im
def window(kind):
    im=glassbg(kind);h=Image.new('L',(S,S),90);d=ImageDraw.Draw(im);e=ImageDraw.Draw(h);A=Image.new('L',(S,S),255);g=ImageDraw.Draw(A)
    fr=(196,198,200) if kind!=1 else (72,52,40)
    def bar(x0,y0,x1,y1,c=fr,hh=190): d.rectangle((x0,y0,x1,y1),fill=c);d.line((x0,y1,x1,y1),fill=tuple(int(v*.55) for v in c),width=3);e.rectangle((x0,y0,x1,y1),fill=hh);g.rectangle((x0,y0,x1,y1),fill=0)
    for b in((0,0,S,26),(0,S-30,S,S),(0,0,26,S),(S-26,0,S,S),(S//2-12,0,S//2+12,S)):bar(*b)
    if kind==1: # proteccion de herreria
        for x in range(48,S-30,52): bar(x-5,10,x+5,S-10,(28,28,30),240)
        for y in(80,S//2,S-90): bar(10,y-5,S-10,y+5,(28,28,30),240)
        for x in range(48,S-60,52): 
            for y in(130,S-150): d.ellipse((x+8,y-18,x+44,y+18),outline=(28,28,30),width=6);e.ellipse((x+8,y-18,x+44,y+18),outline=240,width=6)
    im=im.convert('RGB');im.putalpha(A);return im,nrm_from(h.filter(ImageFilter.GaussianBlur(1.5)),3)
def door():
    im=Image.new('RGB',(S,S),(200,200,200));d=ImageDraw.Draw(im);h=Image.new('L',(S,S),150);e=ImageDraw.Draw(h)
    d.rectangle((0,0,S,S),fill=(150,150,150))
    for x in(40,276):
        for y0,y1 in((30,200),(225,480)): d.rectangle((x,y0,x+196,y1),fill=(190,190,190),outline=(110,110,110),width=8);e.rectangle((x,y0,x+196,y1),fill=190);d.rectangle((x+22,y0+22,x+174,y1-22),outline=(135,135,135),width=6);e.rectangle((x+22,y0+22,x+174,y1-22),fill=150)
    d.line((256,0,256,S),fill=(60,60,60),width=7);e.line((256,0,256,S),fill=40,width=7);d.ellipse((222,250,246,274),fill=(230,210,140))
    im.putalpha(Image.new('L',(S,S),0));return im,nrm_from(h.filter(ImageFilter.GaussianBlur(1.5)),2.5)
def store():
    im=Image.new('RGB',(S,S),(60,64,68));d=ImageDraw.Draw(im);r=random.Random(3)
    d.rectangle((0,0,S,110),fill=(225,225,215)) # techo iluminado
    for x in range(20,S,96):d.rectangle((x,30,x+60,46),fill=(255,255,250))
    for y in(150,230,310,390):
        d.rectangle((20,y+62,S-20,y+70),fill=(150,150,150));x=26
        while x<S-50:
            w=r.randint(12,30);hh=r.randint(26,56);d.rectangle((x,y+62-hh,x+w,y+61),fill=r.choice([(200,50,40),(240,190,40),(40,110,180),(50,150,80),(230,120,40),(235,235,230),(130,60,140)]));x+=w+3
    im=im.filter(ImageFilter.GaussianBlur(1.6));im=Image.blend(im,Image.new('RGB',(S,S),(40,60,75)),.35);d=ImageDraw.Draw(im);A=Image.new('L',(S,S),255);g=ImageDraw.Draw(A)
    for b in((0,0,S,14),(0,S-40,S,S),(0,0,10,S),(S-10,0,S,S),(S//2-7,0,S//2+7,S)):d.rectangle(b,fill=(178,180,184));g.rectangle(b,fill=0)
    im.putalpha(A);return im,FLAT
def curtain():
    im=Image.new('RGB',(S,S));a=np.zeros((S,S,3));y=np.linspace(0,1,S)[:,None];a[...]=np.stack([30+46*(1-y),62+60*(1-y),84+70*(1-y)],2);im=Image.fromarray(a.astype('u1'));d=ImageDraw.Draw(im);A=Image.new('L',(S,S),255);g=ImageDraw.Draw(A)
    for x in range(0,S+1,128):d.rectangle((x-5,0,x+5,S),fill=(150,154,158));g.rectangle((x-5,0,x+5,S),fill=0)
    for yy in(0,256,511):d.rectangle((0,yy-6,S,yy+6),fill=(150,154,158));g.rectangle((0,yy-6,S,yy+6),fill=0)
    im.putalpha(A);return im,FLAT
def withA(im,a=0): im=im.convert('RGB');im.putalpha(Image.new('L',im.size,a));return im
def T(n,g=None,con=1.,sat=None):
    PHN['n']=n
    d=fit(ph(n,'d'));d=gray(d,g,con) if g else d;return withA(d),fit(ph(n,'n'))
def noise(): a=np.full((S,S),232.)+rng.normal(0,4,(S,S));return withA(Image.fromarray(np.repeat(a.clip(0,255)[...,None],3,2).astype('u1'))),FLAT
def orm(a,n,rough,metal=0.,glass=(.06,.0),con=.25):
    '''oclusion/rugosidad/metal para capas dibujadas: cavidades desde el normal y brillo; el alfa marca vidrio'''
    L=np.asarray(a.convert('L')).astype(float)/255;g=np.asarray(a.getchannel('A')).astype(float)/255;N=np.asarray(n.convert('RGB')).astype(float)/255*2-1
    edge=np.asarray(Image.fromarray(((1-N[...,2]).clip(0,1)*255).astype('u1')).filter(ImageFilter.GaussianBlur(5))).astype(float)/255
    ao=(1-edge*1.6).clip(.35,1);r=(rough+(L.mean()-L)*con).clip(.05,1);m=np.full_like(L,metal)
    r=r*(1-g)+glass[0]*g;m=m*(1-g)+glass[1]*g;return Image.fromarray((np.stack([ao,r,m],2)*255).clip(0,255).astype('u1'))
ROUGH={5:(.38,.5),6:(.5,.35),7:(.5,0.),12:(.35,.5),14:(.28,.6),15:(.72,0.)}
LAY=[lambda:T('beige_wall_001',214,1.3),lambda:T('concrete_wall_008',172,1.1),lambda:T('red_brick_03'),lambda:T('concrete_floor_worn_001',190,1.2),lambda:T('concrete_pavement'),lambda:window(0),lambda:window(1),door,lambda:T('painted_metal_shutter',200,1.),lambda:T('corrugated_iron_02'),lambda:T('large_sandstone_blocks_01'),lambda:T('patterned_paving'),store,lambda:T('clay_roof_tiles_02'),curtain,noise]
PHN={}
def arrays():
    global S
    G=1024;A=Image.new('RGBA',(G*4,G*4));N=Image.new('RGB',(G*4,G*4));M=Image.new('RGB',(G*4,G*4))
    for i,f in enumerate(LAY):
        S=512 if i in ROUGH else G;PHN.pop('n',None);a,n=f();n=n.convert('RGB')
        o=orm(a,n.resize(a.size),*ROUGH[i]) if i in ROUGH else ph(PHN['n'],'a')
        for D,im in((A,a),(N,n),(M,o)):D.paste(Image.merge(im.mode,[c.resize((G,G),Image.LANCZOS) for c in im.split()]),(i%4*G,i//4*G)) # por canal: el alfa es mascara, no transparencia
    S=512;A.save(O+'city_a.png');N.save(O+'city_n.png');M.save(O+'city_o.png')
SHOPS=[('TOXXI','beb','#ffffff','#c8102e'),('TACOS DON CHUY','lob','#ffe34d','#b3261e'),('POLLOS JUCHUCHITO','alf','#ffffff','#d9480f'),('Abarrotes Lupita','pac','#ffffff','#1864ab'),('FARMACIA DEL SUR','rub','#ffffff','#2b8a3e'),('Papelería El Estudiante','rub','#1c1c1c','#ffd43b'),('Estética Rosy','pac','#ffffff','#c2255c'),('TALLER EL GÜERO','beb','#ffd43b','#212529'),('Carnicería La Vaquita','lob','#ffffff','#c92a2a'),('Panadería San Marcos','lob','#5f3dc4','#fff3bf'),('CREMERÍA CHIAPAS','alf','#1864ab','#f8f9fa'),('Zapatería El Paso','rub','#ffffff','#495057'),
('TORTILLERÍA LA ESPIGA','beb','#7c4a03','#ffe8a3'),('Pozol y Tascalate Doña Mari','lob','#ffffff','#846358'),('COCINA ECONÓMICA','alf','#ffffff','#e8590c'),('Tamales Chiapanecos','pac','#2b8a3e','#fff9db'),('CAFÉ DE LA SELVA','alf','#fff3bf','#3b2415'),('FERRETERÍA EL TORNILLO','rub','#ffffff','#e67700'),('ROPA EL JAGUAR','beb','#ffb300','#111111'),('ARMERÍA SURESTE','alf','#f1f3f5','#37410f'),('CLÍNICA SANTA ROSA','rub','#c92a2a','#ffffff'),('HOTEL GRIJALVA','alf','#ffd43b','#0b3d2e'),('BANCO DEL SURESTE','rub','#ffffff','#0b3d91'),('SUR GAS','beb','#ffffff','#087f5b'),
('MERCADO DEL CENTRO','alf','#ffffff','#9c36b5'),('PLAZA KRISTAL','beb','#ffffff','#1098ad'),('PLAZA AMÉRICAS','beb','#ffffff','#e03131'),('COMANDANCIA DE POLICÍA','rub','#ffffff','#14213d'),('SE VENDE · 961 000 0000','rub','#c92a2a','#ffffff'),('VULCANIZADORA 24 HRS','beb','#111111','#ffd43b'),('Carnitas El Rey','lob','#ffffff','#a61e4d'),('MARISCOS EL CAPI','alf','#ffffff','#1971c2'),('CIBER LA RED','beb','#63e6be','#212529'),('Florería Xóchitl','pac','#ffffff','#d6336c'),('MUEBLES LA CEIBA','alf','#ffffff','#5c3d1e'),('ÓPTICA VISIÓN','rub','#0b7285','#e3fafc'),
('NIEVES Y PALETAS','lob','#d6336c','#fff0f6'),('LAVANDERÍA BURBUJA','rub','#ffffff','#3bc9db'),('REFACCIONARIA ORIENTE','beb','#ffffff','#c92a2a'),('Joyería Ámbar','lob','#ffb300','#2b1a00'),('CASA DE EMPEÑO','alf','#111111','#fcc419'),('Cantina La Marimba','pac','#ffd43b','#5f0f40'),('PALACIO DE GOBIERNO','rub','#3b2f1e','#e9dcc0'),('GIMNASIO TITÁN','beb','#ffffff','#111111'),('Artesanías Zoque','lob','#ffffff','#b5480f'),('LICORES MACTUMATZÁ','beb','#ffe066','#1b4332'),('AUTOLAVADO JAGUAR','beb','#ffffff','#0077b6'),('VOTA X NADIE','alf','#ffffff','#5c940d')]
def nth(i): return {1:'1a',2:'2a',3:'3a',4:'4a',5:'5a',6:'6a',7:'7a'}[i]
STREETS=['Av. Central Poniente','Av. Central Oriente']+[f'{nth(i)} Av. Norte' for i in range(1,6)]+[f'{nth(i)} Av. Sur' for i in range(1,6)]+['Calle Central']+[f'{nth(i)} Calle Poniente' for i in range(1,8)]+[f'{nth(i)} Calle Oriente' for i in range(1,8)]
def fittext(d,box,t,fn,col,mx=100,stroke=0):
    x0,y0,x1,y1=box;s=mx
    while s>8:
        f=F(fn,s);b=d.textbbox((0,0),t,font=f)
        if b[2]-b[0]<(x1-x0)*.92 and b[3]-b[1]<(y1-y0)*.80:break
        s-=2
    d.text(((x0+x1)/2,(y0+y1)/2),t,font=f,fill=col,anchor='mm',stroke_width=stroke,stroke_fill='#00000055')
def signs():
    im=Image.new('RGB',(2048,2048),(30,30,30));d=ImageDraw.Draw(im)
    for i,(t,f,c,b) in enumerate(SHOPS):
        x,y=i%4*512,i//4*128;d.rectangle((x,y,x+511,y+127),fill=b);d.rectangle((x+5,y+5,x+506,y+122),outline=c,width=3);fittext(d,(x+14,y+6,x+498,y+122),t,f,c,92)
    AD=[('CERVEZA SELVA','Fría como el Sumidero','#0b3d2e','#ffd43b','alf'),('REFRESCO CHÍA','¡Pásala a gusto!','#c2255c','#ffffff','pac'),('Visita TUCHTA','Tierra de marimba','#1864ab','#ffe066','lob'),('CAFÉ DE LA SELVA','100% de altura','#3b2415','#ffe8cc','lob')]
    for i,(a,b_,bg,c,f) in enumerate(AD):
        x,y=i*512,1536
        for k in range(256):
            q=Image.new('RGB',(1,1),bg).getpixel((0,0));d.line((x,y+k,x+511,y+k),fill=tuple(int(v*(.6+.7*k/256)) if v*(.6+.7*k/256)<255 else 255 for v in q))
        if i==0:
            d.rounded_rectangle((x+400,y+70,x+456,y+236),12,fill='#6b3f12');d.rectangle((x+418,y+30,x+438,y+80),fill='#6b3f12');d.rectangle((x+400,y+120,x+456,y+180),fill='#ffd43b')
        if i==1: d.ellipse((x+400,y+80,x+490,y+230),fill='#ff8787')
        if i==2: d.polygon([(x,y+255),(x+120,y+150),(x+210,y+205),(x+330,y+120),(x+511,y+255)],fill='#2b8a3e')
        fittext(d,(x+10,y+20,x+(390 if i<2 else 500),y+140),a,f,c,80);fittext(d,(x+20,y+150,x+(380 if i<2 else 490),y+215),b_,'rub','#ffffff',40)
    for i,t in enumerate(STREETS):
        x,y=i%8*256,1792+i//8*32;d.rectangle((x,y,x+255,y+31),fill='#0b5d3b');d.rectangle((x+2,y+2,x+253,y+29),outline='#ffffff',width=1);fittext(d,(x+6,y,x+250,y+31),t,'rub','#ffffff',26)
    cols=['#e03131','#f08c00','#ffd43b','#2f9e44','#1971c2','#9c36b5'];
    for i in range(6):d.rectangle((i*64,1984,i*64+63,2047),fill=cols[i])
    im.save(O+'signs.png');json.dump(dict(shops=[s[0] for s in SHOPS],streets=STREETS),open(O+'signs.json','w'))
def foliage():
    N=512;im=Image.new('RGBA',(N*4,N*2),(0,0,0,0));r=random.Random(5)
    def leaf(d,x,y,a,l,w,c):
        pts=[];
        for t in np.linspace(0,1,7):pts.append((t,math.sin(math.pi*t)**.8*w))
        P=[(x+math.cos(a)*t*l-math.sin(a)*q,y+math.sin(a)*t*l+math.cos(a)*q) for t,q in pts]+[(x+math.cos(a)*t*l+math.sin(a)*q,y+math.sin(a)*t*l-math.cos(a)*q) for t,q in pts[::-1]]
        d.polygon(P,fill=c);d.line((x,y,x+math.cos(a)*l,y+math.sin(a)*l),fill=tuple(int(v*.75) for v in c[:3])+(255,),width=2)
    def cluster(ix,iy,base,n,l,w,fl=None,nf=0):
        t=Image.new('RGBA',(N*2,N*2),(0,0,0,0));d=ImageDraw.Draw(t)
        for k in range(n):
            q=k/n;R=N*(.84*(r.random()**.55));a=r.random()*6.28;x=N+math.cos(a)*R*.95;y=N+math.sin(a)*R*.95;b=.45+.75*q
            c=tuple(int(min(255,v*b*(.85+.3*r.random()))) for v in base)+(255,);leaf(d,x,y,a+r.uniform(-1,1),l*2*r.uniform(.7,1.2),w*2,c)
        for k in range(nf):
            R=N*.85*(r.random()**.5);a=r.random()*6.28;x=N+math.cos(a)*R;y=N+math.sin(a)*R;b=.7+.5*r.random();s=r.uniform(10,22)
            for p in range(5):aa=p*1.257+a;d.ellipse((x+math.cos(aa)*s*.8-s*.7,y+math.sin(aa)*s*.8-s*.7,x+math.cos(aa)*s*.8+s*.7,y+math.sin(aa)*s*.8+s*.7),fill=tuple(int(min(255,v*b)) for v in fl)+(255,))
        im.paste(t.resize((N,N),Image.LANCZOS),(ix*N,iy*N))
    cluster(0,0,(70,118,44),420,46,11);cluster(1,0,(84,130,52),260,38,8,(232,62,28),200);cluster(2,0,(110,140,50),120,36,8,(250,205,30),260);cluster(3,0,(60,100,40),200,40,10,(214,40,130),190)
    t=Image.new('RGBA',(N*2,N*2),(0,0,0,0));d=ImageDraw.Draw(t) # palma: nervio vertical
    for k in range(64):
        y=N*2-30-k*15;L=(430*math.sin(math.pi*min(1,(k+6)/66))**.7)
        for s in(-1,1):
            c=(70+r.randint(-12,16),118+r.randint(-14,18),46,255);d.polygon([(N,y),(N+s*L,y-120-r.randint(0,40)),(N+s*L*.5,y-44)],fill=c)
    d.line((N,N*2,N,40),fill=(140,130,70,255),width=12);im.paste(t.resize((N,N),Image.LANCZOS),(0,N))
    t=Image.new('RGBA',(N*2,N*2),(0,0,0,0));d=ImageDraw.Draw(t)
    for k in range(260):
        x=N+r.gauss(0,210);h=r.uniform(300,860);b=r.uniform(.6,1.1);dx=r.uniform(-170,170);d.polygon([(x-7,N*2),(x+7,N*2),(x+dx,N*2-h)],fill=(int(112*b),int(132*b),int(52*b),255))
    im.paste(t.resize((N,N),Image.LANCZOS),(N,N))
    cluster(2,1,(60,104,42),520,30,9)
    bk=ph('bark_brown_02','d').resize((N,N));im.paste(bk.convert('RGBA'),(3*N,N))
    a=np.asarray(im).copy();m=a[...,3]<8;bl=np.asarray(im.filter(ImageFilter.GaussianBlur(14))).astype(float);al=np.maximum(bl[...,3:4],1)/255;pre=(bl[...,:3]/1).clip(0,255)
    a[m,:3]=np.array([70,98,40]);Image.fromarray(a).save(O+'foliage.png')
def ground():
    '''arreglo 2x2: asfalto, pasto, tierra, roca; color + normal + ORM'''
    G=1024;A,N,M=[Image.new('RGB',(G*2,G*2)) for _ in range(3)]
    for i,n in enumerate(('asphalt_02','aerial_grass_rock','dirt_aerial_02','aerial_rocks_02')):
        for D,k in((A,'d'),(N,'n'),(M,'a')):D.paste(ph(n,k).resize((G,G),Image.LANCZOS),(i%2*G,i//2*G))
    A.save(O+'ground_a.png');N.save(O+'ground_n.png');M.save(O+'ground_o.png')
def decals():
    im=Image.new('RGB',(256,128),(245,245,240));d=ImageDraw.Draw(im);d.rectangle((0,0,255,30),fill='#0b6e4f');fittext(d,(0,0,256,30),'CHIAPAS · MÉXICO','rub','#fff',24);fittext(d,(0,30,256,126),'DRX·42·07','rub','#14213d',64);d.rectangle((1,1,254,126),outline='#222',width=3);im.save(O+'plate.png')
    im=Image.new('RGB',(1024,340),'#0b3d2e');d=ImageDraw.Draw(im);d.ellipse((760,20,1060,320),fill='#ffd43b');fittext(d,(20,20,760,210),'CERVEZA SELVA','alf','#ffd43b',110);fittext(d,(30,210,740,310),'Reparto · Tuchta, Chiapas','rub','#fff',50);im.save(O+'truckad.png')
    im=Image.new('RGBA',(512,128),(20,33,61,255));d=ImageDraw.Draw(im);fittext(d,(0,0,512,128),'POLICÍA','rub','#fff',110);im.save(O+'policia.png')
    # particulas
    n=128;y,x=np.mgrid[0:n,0:n];r=np.hypot(x-63.5,y-63.5)/63.5
    a=(1-r).clip(0,1)**1.5;nz=np.asarray(Image.fromarray((rng.random((16,16))*255).astype('u1')).resize((n,n),Image.BICUBIC))/255.;s=(a*(.4+.9*nz)).clip(0,1);Image.fromarray(np.dstack([np.full((n,n,3),255,'u1'),(s*255).astype('u1')])).save(O+'smoke.png')
    g=(1-r).clip(0,1)**2.2;Image.fromarray(np.dstack([np.full((n,n,3),255,'u1'),(g*255).astype('u1')])).save(O+'glow.png')
    th=np.arctan2(y-63.5,x-63.5);m=((1-r).clip(0,1)*(.45+.55*np.abs(np.cos(th*2.5))**3)*1.8).clip(0,1);Image.fromarray(np.dstack([np.full((n,n),255,'u1'),(200+55*m).astype('u1'),(90+150*m**2).astype('u1'),(m*255).astype('u1')])).save(O+'muzzle.png')
    im=Image.new('RGBA',(64,64),(0,0,0,0));d=ImageDraw.Draw(im);d.ellipse((14,14,50,50),fill=(70,66,60,150));d.ellipse((23,23,41,41),fill=(12,12,12,255));im.filter(ImageFilter.GaussianBlur(1)).save(O+'hole.png')
if __name__=='__main__':
    import sys;[globals()[f]() for f in (sys.argv[1:] or ['arrays','signs','foliage','ground','decals'])]
