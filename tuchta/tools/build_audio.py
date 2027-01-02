"""Sintetiza todos los efectos y la musica del juego (original, por codigo). uso: build_audio.py [fx|musica]"""
import numpy as np,os,subprocess,sys
from scipy.signal import butter,sosfilt,fftconvolve
SR=32000;R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game/sfx/');os.makedirs(R,exist_ok=True);rng=np.random.default_rng(4)
t=lambda d:np.arange(int(d*SR))/SR
N=lambda d:rng.standard_normal(int(d*SR))
def F(x,lo=None,hi=None,o=2):
    if lo:x=sosfilt(butter(o,lo,'hp',fs=SR,output='sos'),x)
    if hi:x=sosfilt(butter(o,min(hi,SR*.49),'lp',fs=SR,output='sos'),x)
    return x
env=lambda d,a=.002,k=8.:np.minimum(t(d)/a,1)*np.exp(-t(d)*k)
def save(n,x,g=.9,loop=False,st=False):
    x=np.asarray(x,float)
    if loop: # cruza el final con el inicio
        k=int(.12*SR) if len(x)/SR>1 else int(.03*SR);w=np.linspace(0,1,k);w=w[:,None] if x.ndim>1 else w;x=np.concatenate([x[-k:]*(1-w)+x[:k]*w,x[k:-k]])
    x=x/np.abs(x).max()*g
    p=subprocess.run(['ffmpeg','-y','-loglevel','error','-f','f32le','-ar',str(SR),'-ac',str(2 if x.ndim>1 else 1),'-i','-','-c:a','libvorbis','-q:a','3',R+n+'.ogg'],input=x.astype(np.float32).tobytes());assert p.returncode==0
def verb(x,d=.9,k=6,mix=.25,hp=300):
    ir=F(N(d),hp,5200)*np.exp(-t(d)*k);ir/=np.sqrt((ir**2).sum());y=fftconvolve(np.concatenate([x,np.zeros(int(d*SR))]),ir);y=y[:len(x)+int(d*SR)];y[:len(x)]+=x/mix*1.0 if mix else 0;return y
def shot(d,body,crack,low,tail,hp=60):
    x=np.tanh(3*F(N(d),hp,crack)*env(d,.0006,body))+low*np.sin(2*np.pi*(95*t(d)-60*t(d)**2))*env(d,.001,18)
    x+=.5*F(N(d),2500)*env(d,.0003,90);return np.tanh(verb(x,tail,5,.35)*1.5)
def fx():
    save('arma_pistola',shot(.28,26,6500,.8,.7));save('arma_sub',shot(.2,34,7500,.6,.5,120),.8);save('arma_escopeta',shot(.5,13,4200,1.6,1.1,40));save('arma_rifle',shot(.35,20,8500,1.1,1.1,70));save('arma_largo',shot(.6,11,7000,1.9,1.9,40))
    d=2.8;x=np.tanh(4*F(N(d),20,900)*env(d,.004,2.2))+1.4*np.sin(2*np.pi*(52*t(d)-7*t(d)**2))*env(d,.004,2.4)+.35*F(N(d),1500,6000)*env(d,.002,7);save('explosion',np.tanh(x*1.3))
    def click(d,f,k):return F(N(d),f*.6,f*1.6)*env(d,.0008,k)
    def seq(d,ev):
        x=np.zeros(int(d*SR))
        for a,s in ev:i=int(a*SR);e=min(len(x),i+len(s));x[i:e]+=s[:e-i]
        return x
    save('recarga',seq(1.5,[(.05,click(.12,2600,60)),(.12,click(.2,900,40)),(.75,click(.15,1500,50)*1.3),(.82,click(.1,3200,70)),(1.18,click(.12,2200,55)*1.2),(1.27,click(.12,2900,60)*1.3)]),.6);save('clic',click(.08,2800,80),.5);save('cambio',seq(.3,[(0,click(.1,1400,50)),(.1,click(.15,2400,55))]),.5)
    save('paso',F(N(.16),90,1500)*env(.16,.004,34)+.5*F(N(.16),1800,5000)*env(.16,.01,50),.7);save('golpe',F(N(.25),50,900)*env(.25,.001,22)+.9*np.sin(2*np.pi*85*t(.25))*env(.25,.001,20));save('viento',F(N(.3),400,1800)*np.sin(np.pi*t(.3)/.3)**2,.5)
    save('metal',sum(np.sin(2*np.pi*f*t(.5))*env(.5,.0005,k) for f,k in((1830,14),(2710,18),(4230,22),(5900,30)))+F(N(.5),2000)*env(.5,.0005,70),.6)
    d=1.0;save('choque',np.tanh(3*F(N(d),60,2600)*env(d,.002,9))+.5*sum(np.sin(2*np.pi*f*t(d)+f)*env(d,.002,6+i) for i,f in enumerate((210,330,517,780,1190)))+.4*F(N(d),3500)*(rng.random(int(d*SR))>.995).astype(float)*30*env(d,.02,4))
    save('puerta',F(N(.35),60,700)*env(.35,.002,26)*1.6+seq(.35,[(.03,click(.1,1900,60))]),.75);save('arranque',seq(1.3,[(k*.13,F(N(.12),90,900)*env(.12,.02,18)) for k in range(5)]+[(.62,F(N(.65),50,420)*env(.65,.05,3.2)*2)]),.7)
    def horn(d,fs,g=.35):
        x=sum(np.tanh(2.2*np.sin(2*np.pi*f*t(d))+.5*np.sin(4*np.pi*f*t(d))) for f in fs);a=np.minimum(t(d)/.015,1)*np.minimum((d-t(d))/.04,1);return F(x*a,200,4200)
    save('bocina',horn(.42,(415,523)),.6);save('bocina2',horn(.7,(233,294,349)),.65)
    # motores en bucle: pulsos de encendido con armonicos
    def motor(n,f0,cyl,rough,hi,d=2.0):
        f0=round(f0*d)/d;T=t(d);ph=2*np.pi*f0*T;x=sum(np.sin(ph*k+rng.random()*6)*(1/k**.85)*(1.6 if k%cyl==0 else .45+.3*rng.random()) for k in range(1,26));p=(.5+.5*np.sin(ph*cyl/2))**4;x=x*.35+F(N(d),80,hi)*p*rough;save(n,np.tanh(F(x,35,hi)*.9),.8,True)
    motor('motor',38,4,1.0,2200);motor('motor_v8',29,4,1.9,1900);motor('motor_diesel',24,3,2.6,1500);motor('motor_moto',52,2,1.3,3600)
    T=t(1.6);save('derrape',F(N(1.6),900,3600)*(.75+.25*np.sin(2*np.pi*23*T))+.6*np.sin(2*np.pi*(1040*T+6*np.sin(2*np.pi*5*T)))+.4*np.sin(2*np.pi*(1390*T+5*np.sin(2*np.pi*7*T))),.6,True)
    T=t(4.0);f=880+380*np.sin(2*np.pi*.25*T-np.pi/2);s=np.sin(2*np.pi*np.cumsum(f)/SR);save('sirena',F(np.tanh(2*s)+.3*np.sin(4*np.pi*np.cumsum(f)/SR),400,3800),.7,True)
    T=t(1.5);bl=(.5+.5*np.sin(2*np.pi*(18/1.5)*T))**6;save('heli',F(N(1.5),40,700)*bl*2+F(N(1.5),900,3000)*(.15+.3*bl)+.4*np.sin(2*np.pi*(96/1.5)*T)*bl,.85,True)
    # ambiente: trafico lejano, zanates y cigarras; noche con grillos; lluvia
    d=14;T=t(d);bed=F(N(d),60,420)*(.7+.3*np.sin(2*np.pi*T/7))
    bird=np.zeros(int(d*SR))
    for _ in range(16):
        a=rng.random()*(d-1.4)+.1;L=rng.uniform(.12,.5);tt=t(L);f=rng.uniform(1700,3800);sw=rng.uniform(-2200,2600);tr=rng.choice([0,24,38]);s=np.sin(2*np.pi*(f*tt+sw*tt**2/2/L))*np.sin(np.pi*tt/L)**2*(1 if tr==0 else .5+.5*np.sign(np.sin(2*np.pi*tr*tt)));i=int(a*SR);bird[i:i+len(s)]+=s*rng.uniform(.1,.35)
    far=np.zeros(int(d*SR))
    for a,fs in((2.2,(415,523)),(7.9,(370,466)),(11.1,(233,294))):h=F(horn(.5,fs),None,900);i=int(a*SR);far[i:i+len(h)]+=h*.25
    save('amb_dia',bed*1.1+bird*.5+far*.5+F(N(d),5200,8800)*(.05+.03*np.sin(2*np.pi*T*3/14)),.5,True)
    cr=np.sin(2*np.pi*4300*T)*(np.sin(2*np.pi*17*T)>.2)*(np.sin(2*np.pi*1.0*T)>-.2)+.6*np.sin(2*np.pi*3750*T)*(np.sin(2*np.pi*23*T+1)>.3)*(np.sin(2*np.pi*.5*T+2)>0);save('amb_noche',bed*.7+F(cr,2500,6500)*.16+far*.3,.45,True)
    d=6;drops=(rng.random(int(d*SR))>.9985)*rng.random(int(d*SR));save('lluvia',F(N(d),700,7500)*.6+F(drops*14,500,5000),.55,True)
    d=5;x=F(N(d),25,260)*np.minimum(t(d)/.05,1)*np.exp(-t(d)*.7)*(1+.6*np.sin(2*np.pi*2.3*t(d)+2*np.sin(3*t(d))));save('trueno',np.tanh(x*3)+.3*F(N(d),800,3000)*env(d,.004,9))
    def bell(fs,d=.5,k=7):return sum(np.sin(2*np.pi*f*t(d))*env(d,.003,k)/(i+1) for i,f in enumerate(fs))
    save('recoger',seq(.5,[(0,bell((880,1760),.3,12)),(.08,bell((1320,2640),.35,11))]),.5);save('caja',seq(.8,[(0,F(N(.1),2000)*env(.1,.001,50)*.3),(.06,bell((2093,4186,5274),.7,6))]),.5);save('punto',bell((1047,2093),.35,10),.5);save('cuenta',bell((660,1320),.35,9),.5);save('clic_ui',bell((1500,),.06,60)+F(N(.06),3000)*env(.06,.001,90)*.2,.35);save('alerta',seq(.6,[(0,bell((740,1480),.25,12)),(.16,bell((554,1108),.4,9))]),.55)
    save('telefono',seq(1.3,[(k*.11+j*.62,bell((1175 if k%2 else 1480,),.13,16)) for j in range(2) for k in range(4)]),.45)
    m=lambda n,d=.9:marimba(n,d)
    save('mision',seq(1.8,[(i*.11,m(n)) for i,n in enumerate((60,64,67,72,76))]),.6);save('exito',seq(2.6,[(i*.12,m(n,1.2)) for i,n in enumerate((67,71,74,79,74,79,83,86))]),.6);save('muerte',seq(2.8,[(i*.32,m(n,1.6)+.5*m(n-12,1.6)) for i,n in enumerate((64,63,59,52))]),.6)
mf=lambda n:440*2**((n-69)/12)
def marimba(n,d=.8,v=1.):
    f=mf(n);T=t(d);x=np.sin(2*np.pi*f*T)*np.exp(-T*(3.2+f/260))+.32*np.sin(2*np.pi*f*3.93*T)*np.exp(-T*(14+f/90))+.10*np.sin(2*np.pi*f*9.2*T)*np.exp(-T*40)
    b=np.tanh(1.6*np.sin(2*np.pi*f*T))*np.exp(-T*7)*.10*(1+.5*np.sin(2*np.pi*38*T)) # charleo de la tela de la marimba chiapaneca
    k=F(N(.02),500,2800)*env(.02,.0006,200);x[:len(k)]+=k*.5;return (x+b)*np.minimum(T/.0015,1)*v
def mus_marimba():
    """Son original en 6/8, La mayor"""
    bpm=112;q=60/bpm/3*1.5;L=[];bars=32;tot=bars*6*q+1.2;x=np.zeros((int(tot*SR),2))
    def put(a,s,p=0.):
        i=int(a*SR);e=min(len(x),i+len(s));x[i:e,0]+=s[:e-i]*(1-p*.6)*.7;x[i:e,1]+=s[:e-i]*(1+p*.6)*.7
    ch={'A':(57,61,64),'D':(62,66,69),'E':(64,68,71),'Fm':(54,57,61),'Bm':(59,62,66)};pr=['A','A','E','E','E','E','A','A','A','A','D','D','E','E','A','A','Fm','Fm','Bm','Bm','E','E','A','A','D','D','A','A','E','E','A','A']
    r=np.random.default_rng(11);sc=[57,59,61,62,64,66,68];lad=[n+12*o for o in(1,2) for n in sc];pos=7;motif=[(0,2),(2,1),(3,1),(4,1),(5,1)];mot2=[(0,1),(1,1),(2,1),(3,2),(5,1)]
    for b,c in enumerate(pr):
        a0=b*6*q;tri=ch[c]
        for k,o in((0,-12),(3,-5 if c!='E' else -12)):put(a0+k*q,marimba(tri[0]+o-12*(tri[0]+o>50),1.1,1.25),-.1);put(a0+k*q,np.sin(2*np.pi*mf(tri[0]-24)*t(.5))*np.exp(-t(.5)*6)*.8)
        for k in(1,2,4,5):
            for n in tri:put(a0+k*q,marimba(n,.5,.33),-.5)
        for k in range(6):put(a0+k*q,F(N(.06),4500)*env(.06,.004,60)*(.16 if k%3 else .26),.5)
        for k in(0,2,3,5):put(a0+k*q,F(N(.1),150,700)*env(.1,.001,45)*(.5 if k in(0,3) else .28),.3)
        for k,d in(motif if b%4<2 else mot2):
            if k==0:cand=[i for i,n in enumerate(lad) if n%12 in[z%12 for z in tri]];pos=min(cand,key=lambda i:abs(i-pos-r.integers(-2,3)))
            else:pos=int(np.clip(pos+r.choice([-2,-1,-1,1,1,2]),2,len(lad)-1))
            if b%8==7 and k>2:continue
            n=lad[pos]
            if d>1: # tremolo
                for z in range(int(d*q/.055)):put(a0+k*q+z*.055,marimba(n,.35,.42),.35);put(a0+k*q+z*.055+.027,marimba(n+(4 if (n+4)%12 in[s%12 for s in sc] else 3),.35,.3),.35)
            else:put(a0+k*q,marimba(n,.7,.85),.35);put(a0+k*q,marimba(n+12,.4,.18),.35)
    return x[:int(bars*6*q*SR)]
def drums(x,put,a,pat,g=1.):
    for k,c in enumerate(pat):
        T=t(.3)
        if c=='k':put(a(k),np.sin(2*np.pi*(48*T+9*(1-np.exp(-T*30))))*np.exp(-T*11)*1.5*g)
        if c=='s':put(a(k),(F(N(.2),900,6500)*env(.2,.001,20)+.5*np.sin(2*np.pi*190*t(.2))*env(.2,.001,26))*.7*g)
def mus_radio(seed,bpm,root,prog,bars=24,style='cumbia'):
    r=np.random.default_rng(seed);q=60/bpm/4;x=np.zeros((int((bars*16*q)*SR)+SR,2))
    def put(a,s,p=0.):
        i=int(a*SR);e=min(len(x),i+len(s));x[i:e,0]+=s[:e-i]*(1-p*.6);x[i:e,1]+=s[:e-i]*(1+p*.6)
    saw=lambda n,d,c=1800:F(sum(((mf(n)*dt*t(d))%1*2-1) for dt in(.996,1,1.005)),None,c)*np.minimum(t(d)/.008,1)*np.minimum((d-t(d))/.03,1)
    sc=[0,2,3,5,7,8,10];pos=9
    for b in range(bars):
        c=prog[b%len(prog)];a0=b*16*q;a=lambda k:a0+k*q;tri=[root+c,root+c+(3 if c in(0,5,7) and style!='cumbia' else 4 if c in(3,8,10) else 3),root+c+7]
        if style=='trap':
            drums(x,put,a,'k.....k...k.....',1.2);drums(x,put,a,'........s.......')
            for k in range(16):
                if r.random()<.9:put(a(k),F(N(.04),7000)*env(.04,.001,90)*.35,.3)
                if k%4==3 and r.random()<.5:put(a(k)+q/2,F(N(.03),7000)*env(.03,.001,110)*.3,.3)
            put(a(0),np.tanh(2*np.sin(2*np.pi*mf(tri[0]-24)*t(q*9))*np.exp(-t(q*9)*1.6))*.8)
            for n in tri:put(a(0),saw(n,q*15,700)*.10,-.4)
            for k in(0,3,6,8,11,14):
                if r.random()<.8:pos=int(np.clip(pos+r.integers(-2,3),5,15));put(a(k),marimba(root+12*(pos//7)+sc[pos%7],.8,.5),.4)
        else: # cumbia electronica
            drums(x,put,a,'k...k...k...k...',.9);drums(x,put,a,'....s.......s...',.7)
            for k in range(16):
                if k%4 in(0,2,3):put(a(k),F(N(.07),3500,9000)*env(.07,.01,45)*(.5 if k%4==0 else .3),.4)
            for k,o in((0,0),(4,7),(6,7),(8,0),(12,7),(14,12)):put(a(k),np.tanh(1.5*np.sin(2*np.pi*mf(tri[0]-24+o)*t(q*1.9)))*np.exp(-t(q*1.9)*3)*.75)
            for k in(2,6,10,14):
                for n in tri:put(a(k),saw(n+12,q*1.2,2600)*.10,-.5)
            if b%8>1:
                for k in(0,2,3,6,8,10,11,14):
                    if r.random()<.72:pos=int(np.clip(pos+r.integers(-2,3),6,15));n=root+12*(pos//7)+sc[pos%7];put(a(k),saw(n,q*1.7,3200)*.20,.3);put(a(k),marimba(n+12,.3,.15),.3)
    return np.tanh(x[:int(bars*16*q*SR)]*.8)
def musica():
    save('mus_marimba',mus_marimba(),.75,True);save('mus_cumbia',mus_radio(3,98,57,[0,0,7,7,8,8,7,0]),.75,True);save('mus_trap',mus_radio(8,84,54,[0,8,3,10],20,'trap'),.75,True);save('mus_accion',mus_radio(21,132,52,[0,0,8,7],28,'trap'),.75,True)
if 'musica' in sys.argv:musica()
else:fx()
