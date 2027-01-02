import bpy,sys,math,mathutils,os
bpy.ops.wm.read_factory_settings(use_empty=True);sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.samples=14;sc.cycles.use_denoising=False
V='../game/veh/';pal=bpy.data.images.load(os.path.abspath(V+'pal.png')) if os.path.exists(V+'pal.png') else None
cols=[(.5,.03,.03,1),(.75,.75,.72,1),(.05,.12,.3,1),(.02,.02,.025,1),(.8,.55,.05,1),(.2,.25,.25,1)]
x=0;rowy=0
for i,n in enumerate(sys.argv[2:]):
    far=n.endswith('!');n=n.rstrip('!');b=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=V+n+'.glb');new=[o for o in bpy.data.objects if o not in b]
    w=3.6 if n!='bus' else 4.5
    for o in new:
        if (o.name.startswith('Far'))!=far or 'Ico' in o.name:o.hide_render=True
        if o.parent is None:o.location.x+=x+w/2
        if o.type=='MESH':
            for s in o.material_slots:
                if not s.material:continue
                m=s.material;k=m.name.split('.')[0];bs=m.node_tree.nodes['Principled BSDF']
                if k=='paint':
                    m=m.copy();m.name='paint.%d'%i;s.material=m;bs=m.node_tree.nodes['Principled BSDF'];bs.inputs['Base Color'].default_value=cols[i%6];bs.inputs['Roughness'].default_value=.22;bs.inputs['Coat Weight'].default_value=.6
                if k=='misc' and not m.node_tree.nodes.get('pal'):
                    t=m.node_tree.nodes.new('ShaderNodeTexImage');t.name='pal';t.image=pal;t.interpolation='Closest';m.node_tree.links.new(t.outputs[0],bs.inputs['Base Color'])
    x+=w
g=bpy.ops.mesh.primitive_plane_add(size=80,location=(x/2,0,0))
l=bpy.data.lights.new('s','SUN');l.energy=3.5;lo=bpy.data.objects.new('s',l);lo.rotation_euler=(.7,.5,.5);sc.collection.objects.link(lo)
w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.68,.9,1)
c=bpy.data.cameras.new('c');co=bpy.data.objects.new('c',c);sc.collection.objects.link(co);sc.camera=co;c.lens=50
a=float(os.environ.get('ANG','0.6'));d=mathutils.Vector((math.sin(a),math.cos(a),.36)).normalized()*x*float(os.environ.get('Z','1.45'));t=mathutils.Vector((x/2,0,.7));co.location=t+d;co.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
sc.render.resolution_x=1500;sc.render.resolution_y=700;sc.render.filepath=sys.argv[1];bpy.ops.render.render(write_still=True)
