import bpy,sys,math,mathutils,os
args=sys.argv[1:]; out=args[0]; files=args[1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene; sc.render.engine='BLENDER_EEVEE' if 0 else 'CYCLES'; sc.cycles.samples=12; sc.cycles.use_denoising=False; sc.cycles.device='CPU'
mxz=0;x=0
for f in files:
    before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f); new=[o for o in bpy.data.objects if o not in before]
    ms=[o for o in new if o.type=='MESH' and 'Icosphere' not in o.name]
    for o in new:
        if 'Icosphere' in o.name:o.hide_render=True
    bb=[o.matrix_world@mathutils.Vector(c) for o in ms for c in o.bound_box]; w=max(b.x for b in bb)-min(b.x for b in bb); mn=min(b.x for b in bb); mxz=max(mxz,max(b.z for b in bb))
    for o in new:
        if o.parent is None:o.location.x+=x-mn
    x+=w+.15*w
l=bpy.data.lights.new('s','SUN');l.energy=3.5;lo=bpy.data.objects.new('s',l);lo.rotation_euler=(.8,.3,.5);sc.collection.objects.link(lo)
w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.65,.8,1)
c=bpy.data.cameras.new('c');co=bpy.data.objects.new('c',c);sc.collection.objects.link(co);sc.camera=co
ang=float(os.environ.get('ANG','0'));c.type='ORTHO';c.ortho_scale=max(x*1.0,mxz*1.1*float(os.environ.get('ASP','2')))
d=mathutils.Vector((math.sin(ang)*30,-math.cos(ang)*30,6 if ang else 3)); tgt=mathutils.Vector((x/2,0,mxz*.5)); co.location=tgt+d; co.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
c.clip_end=500;sc.render.resolution_x=1500;sc.render.resolution_y=int(1500/float(os.environ.get('ASP','2')));sc.render.filepath=out;bpy.ops.render.render(write_still=True)
