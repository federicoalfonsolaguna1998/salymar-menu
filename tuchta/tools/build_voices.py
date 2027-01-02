"""Genera las voces con Kokoro-82M (Apache-2.0, offline). uso: build_voices.py carpeta_modelo [clave...]"""
import sys,json,os,subprocess,numpy as np
from kokoro_onnx import Kokoro
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game/');M=sys.argv[1];K=Kokoro(M+'/kokoro-v1.0.int8.onnx',M+'/voices-v1.0.bin')
V=lambda *a:sum(K.get_voice_style(n)*w for n,w in a)
# voz = mezcla de estilos, velocidad, tono
C={'tacho':(V(('em_alex',1)),1.08,1.0),'guero':(V(('em_santa',.75),('am_onyx',.25)),.98,.95),'nayeli':(V(('ef_dora',1)),1.12,1.0),'chelo':(V(('ef_dora',.55),('bf_emma',.45)),.95,.90),'barrera':(V(('em_santa',.6),('bm_george',.4)),.98,.90),'jaguar':(V(('em_alex',.5),('am_onyx',.5)),.93,.86),'zanate':(V(('ef_dora',.5),('af_nova',.5)),1.14,1.04),'chuy':(V(('em_alex',.6),('am_puck',.4)),1.2,1.07),'matón':(V(('em_alex',.5),('am_fenrir',.5)),1.05,.92),'cliente':(V(('ef_dora',.7),('af_bella',.3)),1.08,1.0)}
def save(t,who,path,radio=False):
    st,sp,pi=C[who];a,sr=K.create(t,voice=st,speed=sp/pi,lang='es-419');a=np.asarray(a,np.float32);i=np.where(abs(a)>.01)[0];a=a[max(0,i[0]-600):i[-1]+2500];a=a/abs(a).max()*.9
    f=f'asetrate={int(sr*pi)},aresample=24000'+(',highpass=f=420,lowpass=f=3200,acompressor,volume=1.3' if radio else ',acompressor=threshold=-18dB:ratio=3,volume=1.2')
    p=subprocess.run(['ffmpeg','-y','-loglevel','error','-f','f32le','-ar',str(sr),'-ac','1','-i','-','-af',f,'-c:a','libvorbis','-q:a','2',path],input=a.tobytes());assert p.returncode==0
os.makedirs(R+'sfx/v',exist_ok=True);D=json.load(open(R+'data/dialogos.json'));B=json.load(open(R+'data/barks.json'));only=sys.argv[2:]
for k,L in D.items():
    for i,(w,t) in enumerate(L):
        p=R+f'sfx/v/{k}_{i}.ogg'
        if (only and k not in only) or (os.path.exists(p) and not only):continue
        save(t,w,p,k.endswith('_tel') and w!='tacho')
bm=['guero','chuy','tacho','matón'];bf=['cliente','nayeli','chelo','zanate']
for k,L in B.items():
    for i,t in enumerate(L):
        p=R+f'sfx/v/b_{k}_{i}.ogg'
        if os.path.exists(p):continue
        save(t,['barrera','matón'][i%2] if k=='alto_m' else ['matón','jaguar'][i%2] if k=='alerta_m' else (bf if k.endswith('_f') else bm)[i%4],p)
print('voces',len(os.listdir(R+'sfx/v')))
