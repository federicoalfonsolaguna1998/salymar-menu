"""Props (Poly Haven CC0, decimados) y armas ficticias modeladas."""
import bpy,sys,os,math
from mathutils import Vector,Matrix
import build_cars as bc
H=os.path.dirname(os.path.abspath(__file__));O=H+'/../game/props/';PH='/root/src/ph/'
P={ # nombre:(tris,tex,filtro de objetos)
 'service_pistol':(2600,512,None),'bolt_action_rifle_7_62':(3600,512,None),'street_lamp_01':(900,256,None),'fire_hydrant':(700,256,None),'plastic_monobloc_chair_01':(700,256,None),'concrete_road_barrier':(300,512,None),
 'metal_trash_can':(700,256,None),'painted_wooden_bench':(500,256,None),'Barrel_01':(450,256,None),'wooden_crate_01':(300,512,None),'planter_box_01':(400,256,None),'utility_box_01':(400,256,None),'covered_car':(1500,512,None),'ammo_box':(400,256,None),'medical_box':(300,256,None),'stone_01':(300,512,None),'cardboard_box_01':(160,256,None),'propane_tank':(500,256,None),'exterior_aircon_unit':(500,256,None)}
def prop(n):
    t,sz,_=P[n];bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=f'{PH}{n}/{n}.gltf')
    ms=[o for o in bpy.data.objects if o.type=='MESH'];bpy.ops.object.select_all(action='DESELECT')
    for o in ms:o.select_set(True)
    bpy.context.view_layer.objects.active=ms[0];bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM');bpy.ops.object.join() if len(ms)>1 else 0;o=bpy.context.view_layer.objects.active;bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    for x in list(bpy.data.objects):
        if x!=o:bpy.data.objects.remove(x)
    tr=sum(len(p.vertices)-2 for p in o.data.polygons);m=o.modifiers.new('d','DECIMATE');m.ratio=min(1,t/tr);bc.bake(o)
    for im in bpy.data.images:
        if im.size[0]>sz:im.scale(sz,sz)
    o.name=n;bb=[Vector(c) for c in o.bound_box];print(n,tr,'->',sum(len(p.vertices)-2 for p in o.data.polygons),'dim',[round(v,2) for v in o.dimensions],'min',[round(min(b[i] for b in bb),2) for i in range(3)])
    bpy.ops.export_scene.gltf(filepath=O+n+'.glb',export_format='GLB',export_image_format='JPEG',export_jpeg_quality=88,export_animations=False)
# armas: canon hacia +Y (glTF -Z), origen en la empunadura
def gun(n,f):
    bpy.ops.wm.read_factory_settings(use_empty=True);bc.mats();g=bc.G();f(g);o=g.obj(n);m=o.modifiers.new('b','BEVEL');m.width=.0016;m.segments=1;m.limit_method='ANGLE';bc.bake(o);bc.smooth(o,40);bpy.ops.export_scene.gltf(filepath=O+n+'.glb',export_format='GLB',export_image_format='NONE',export_animations=False);print(n,'ok')
RX=lambda a:Matrix.Rotation(a,3,'X')
def rifle(g):
    g.box((0,.10,.045),(.019,.16,.030),pal=0);g.box((0,.08,.085),(.016,.14,.012),pal=5);g.cyl((0,.25,.06),(0,.56,.06),.009,pal=5,n=10);g.cyl((0,.25,.083),(0,.43,.083),.008,pal=5,n=8);g.box((0,.34,.052),(.021,.10,.022),pal=10,taper=.9);g.box((0,.34,.088),(.016,.08,.010),pal=10)
    g.box((0,-.01,-.035),(.014,.018,.048),pal=10,rot=RX(.35));g.box((0,-.20,.035),(.016,.13,.022),pal=10,rot=RX(.07),taper=.9);g.box((0,-.33,.015),(.018,.012,.055),pal=0)
    for k in range(5):g.box((0,.115+.010*k*k*.28+.004*k,-.005-.034*k),(.011,.026,.020),pal=0,rot=RX(-.10*k))
    g.box((0,.53,.085),(.004,.006,.022),pal=0);g.box((0,.20,.105),(.008,.012,.010),pal=0);g.cyl((0,.56,.06),(0,.60,.06),.013,pal=0,n=10);g.cyl((.018,.13,.065),(.045,.13,.065),.005,pal=5,n=6);g.torus((0,.045,.0),.022,.003,(1,0,0),pal=0,n=10,m=5)
def smg(g):
    g.box((0,.06,.045),(.020,.13,.028),pal=0);g.cyl((0,.19,.05),(0,.27,.05),.011,pal=5,n=10);g.box((0,0,-.03),(.014,.020,.055),pal=0,rot=RX(.18));g.box((0,.10,-.045),(.011,.018,.075),pal=12,rot=RX(-.06));g.box((0,.16,.015),(.013,.016,.030),pal=12);g.box((0,-.13,.055),(.005,.07,.006),pal=5);g.box((0,-.13,.030),(.005,.07,.005),pal=5);g.box((0,-.20,.035),(.014,.007,.035),pal=0);g.box((0,.17,.080),(.004,.005,.012),pal=0);g.box((0,-.04,.080),(.010,.008,.010),pal=0);g.torus((0,.04,.005),.02,.003,(1,0,0),pal=0,n=10,m=5)
def shotgun(g):
    g.box((0,.07,.045),(.019,.11,.028),pal=5);g.cyl((0,.18,.062),(0,.66,.062),.0125,pal=0,n=12);g.cyl((0,.18,.034),(0,.56,.034),.012,pal=0,n=10);g.cyl((0,.28,.034),(0,.44,.034),.022,pal=10,n=12);g.box((0,-.03,.005),(.015,.045,.026),pal=10,rot=RX(.5));g.box((0,-.20,-.012),(.017,.13,.033),pal=10,rot=RX(.14),taper=.92);g.box((0,-.325,-.03),(.018,.010,.048),pal=0);g.ell((0,.655,.078),(.004,.004,.004),pal=8,nu=6,nv=4);g.torus((0,.05,.005),.022,.003,(1,0,0),pal=0,n=10,m=5)
def phone(g): g.box((0,0,0),(.035,.005,.07),pal=0)
def trafficlight(g):
    g.cyl((0,0,0),(0,0,5.2),.07,pal=13,n=10);g.cyl((0,0,5.1),(-4.2,0,5.5),.05,pal=13,n=8)
    for x,z in((-4.1,5.0),(-.0,3.1)):
        g.box((x,.0,z),(.16,.12,.46),pal=0)
        for k in range(3):g.cyl((x,-.12,z+.29-k*.29),(x,-.20,z+.29-k*.29),.12,pal=0,n=10,cap=False)
def pole(g): # poste de concreto con travesano y transformador
    g.cyl((0,0,0),(0,0,8.6),.16,pal=5,n=8,r2=.10);g.box((0,0,8.1),(.95,.05,.06),pal=5);g.box((0,0,7.2),(.55,.05,.05),pal=5)
    for x in(-.85,0,.85):g.cyl((x,0,8.16),(x,0,8.36),.05,pal=9,n=6)
    g.cyl((0,.34,6.0),(0,.34,7.0),.25,pal=5,n=10)
def lampost(g):
    g.cyl((0,0,0),(0,0,7.2),.09,pal=5,n=8,r2=.06);g.cyl((0,0,7.1),(0,1.9,7.7),.04,pal=5,n=6);g.box((0,2.1,7.72),(.13,.32,.06),pal=5);g.box((0,2.12,7.655),(.10,.24,.012),'lf')
def farol(g): # farol colonial
    g.cyl((0,0,0),(0,0,.5),.12,pal=0,n=10,r2=.07);g.cyl((0,0,.5),(0,0,3.0),.045,pal=0,n=8);g.ell((0,0,3.28),(.17,.17,.22),'lf',0,10,8);g.cyl((0,0,3.45),(0,0,3.62),.19,pal=0,n=10,r2=.02)
if __name__=='__main__':
    a=sys.argv[1:]
    if not a or a[0]=='guns':
        for n,f in dict(ak=rifle,smg=smg,shotgun=shotgun,phone=phone,trafficlight=trafficlight,pole=pole,lampost=lampost,farol=farol).items():gun(n,f)
    for n in ([x for x in a if x!='guns'] or ([] if a else P)):prop(n)
