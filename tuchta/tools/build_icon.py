"""Icono y pantalla de arranque originales."""
import numpy as np,os
from PIL import Image,ImageDraw,ImageFont
U=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game/ui/');F=lambda s:ImageFont.truetype(U+'fonts/BebasNeue.ttf',s)
def sky(w,h):
    y=np.linspace(0,1,h)[:,None,None];a,b,c=np.array([38,24,62]),np.array([196,64,58]),np.array([250,178,62]);g=np.where(y<.55,a+(b-a)*y/.55,b+(c-b)*(y-.55)/.45);return Image.fromarray(np.broadcast_to(g,(h,w,3)).astype('uint8')).convert('RGBA')
def scene(w,h):
    S=2;im=sky(w*S,h*S);d=ImageDraw.Draw(im);W,H=w*S,h*S;u=min(W,H);r=u*.2;cx=W*.5;cy=H*.56
    d.ellipse([cx-r,cy-r,cx+r,cy+r],fill=(255,214,120,255));x=np.linspace(0,W,160)
    for k,(b,a,c) in enumerate(((.60,.10,(112,42,66)),(.70,.07,(62,28,54)))):
        q=x/u*5+k*2;y=H*b-u*a*(np.abs(np.sin(q))*.7+np.abs(np.sin(q*2.3+1))*.4);d.polygon([(0,H)]+list(zip(x,y))+[(W,H)],fill=c)
    g=np.random.default_rng(5);p=0
    while p<W:
        z=u*g.uniform(.07,.14);t=u*g.uniform(.05,.17);d.rectangle([p,H*.80-t,p+z,H],fill=(24,14,30))
        for a in range(3):
            for b in range(3):
                if g.random()<.5:X=p+z*(.18+.27*a);Y=H*.80-t+u*.018+b*u*.035;d.rectangle([X,Y,X+z*.12,Y+u*.016],fill=(255,190,90))
        p+=z
    return im.resize((w,h),Image.LANCZOS)
def text(im,t,cy,s,c=(245,182,45)):
    d=ImageDraw.Draw(im);f=F(s);b=d.textbbox((0,0),t,font=f);d.text((im.width/2-(b[0]+b[2])/2,cy-(b[1]+b[3])/2),t,font=f,fill=c,stroke_width=max(2,s//28),stroke_fill=(16,10,20))
i=scene(512,512);text(i,'TUCHTA',372,176);m=Image.new('L',(2048,2048));ImageDraw.Draw(m).rounded_rectangle([0,0,2047,2047],400,fill=255);j=i.copy();j.putalpha(m.resize((512,512),Image.LANCZOS));j.save(U+'icon.png');j.resize((192,192),Image.LANCZOS).save(U+'icon192.png')
scene(432,432).convert('RGB').save(U+'icon_bg.png');f=Image.new('RGBA',(432,432));text(f,'TUCHTA',250,98);f.save(U+'icon_fg.png')
s=scene(1280,720);text(s,'TUCHTA',330,250);text(s,'CARTEL DE CHIAPAS',470,62,(245,240,230));s.convert('RGB').save(U+'splash.png')
