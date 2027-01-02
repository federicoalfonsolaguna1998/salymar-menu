class_name World extends Node3D
## Streaming de manzanas, cielo dinamico, clima, alumbrado y vegetacion.
var hour:=9.0; var day_speed:=1.0/60.0; var rain:=0.0; var rain_t:=0.0; var cloud:=.35; var cloud_t:=.35; var wx_timer:=90.0
var night:=0.0
var env:WorldEnvironment; var sun:DirectionalLight3D; var sky_m:ShaderMaterial; var mats:={}; var noise:NoiseTexture2D
var blocks:={}; var far_nodes:={}; var loading:={}; var ready_q:Array=[]; var nav_regions:={}
var tree_mesh:={}; var prop_mesh:={}; var lamps:Array=[]; var lights:Array[OmniLight3D]=[]; var rain_mi:MeshInstance3D; var sky_t:=0.0; var box_shapes:={}
var focus:=Vector3.ZERO; var thunder:=0.0
const PROPR:={"lampost":170.0,"pole":170.0,"farol":120.0,"grass":45.0,"painted_wooden_bench":70.0,"concrete_road_barrier":110.0,"covered_car":120.0}
func tex(n:String)->Texture: return load("res://tex/"+n)
func _ready():
	Game.world=self
	var fn:=FastNoiseLite.new(); fn.frequency=.012; fn.fractal_octaves=5; noise=NoiseTexture2D.new(); noise.noise=fn; noise.seamless=true; noise.width=256; noise.height=256; noise.generate_mipmaps=true
	mats.city=smat("city",{"ta":tex("city_a.png"),"tn":tex("city_n.png"),"tr":tex("city_o.png"),"nz":noise}); mats.signs=smat("signs",{"tex":tex("signs.png")}); mats.road=smat("road",{"ga":tex("ground_a.png"),"gn":tex("ground_n.png"),"go":tex("ground_o.png"),"nz":noise}); mats.terrain=smat("terrain",{"ga":tex("ground_a.png"),"gn":tex("ground_n.png"),"go":tex("ground_o.png"),"nz":noise}); mats.foliage=smat("foliage",{"tex":tex("foliage.png")})
	_sky(); _trees(); _static(); _rain()
	for k in 5: var l:=OmniLight3D.new(); l.omni_range=15; l.light_color=Color(1,.74,.42); l.light_energy=0; l.omni_attenuation=1.2; l.light_specular=.6; add_child(l); lights.append(l)
	apply_quality()
func smat(n:String,p:Dictionary)->ShaderMaterial:
	var m:=ShaderMaterial.new(); m.shader=load("res://shaders/%s.gdshader"%n)
	for k in p: m.set_shader_parameter(k,p[k])
	return m
func _sky():
	env=WorldEnvironment.new(); var e:=Environment.new(); env.environment=e; sky_m=smat("sky",{"nz":noise}); var s:=Sky.new(); s.sky_material=sky_m; s.radiance_size=Sky.RADIANCE_SIZE_64; s.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	e.sky=s; e.background_mode=Environment.BG_SKY; e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY; e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY; e.tonemap_mode=Environment.TONE_MAPPER_ACES; e.tonemap_white=6.0; e.fog_enabled=true; e.fog_sky_affect=0.0; e.fog_aerial_perspective=.0
	e.adjustment_enabled=true; e.adjustment_saturation=1.0; e.adjustment_contrast=1.06; add_child(env)
	sun=DirectionalLight3D.new(); sun.shadow_enabled=true; sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.shadow_bias=.09; sun.shadow_normal_bias=2.8; sun.directional_shadow_blend_splits=true; sun.directional_shadow_fade_start=.85; add_child(sun)
func apply_quality():
	for k in ["city","terrain"]: mats[k].set_shader_parameter("hq",Game.cfg.q>=1)
	var e:=env.environment; e.glow_enabled=Game.cfg.q>=1; e.glow_intensity=.55; e.glow_bloom=.02; e.glow_hdr_threshold=1.0
	sun.shadow_enabled=true; sun.directional_shadow_max_distance=Game.q(38.0,62.0,95.0); sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL if Game.cfg.q==0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	RenderingServer.directional_shadow_atlas_set_size(Game.q(1024,2048,3072),true)
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED if Game.cfg.q==0 else Viewport.MSAA_2X
	get_viewport().mesh_lod_threshold=Game.q(4.0,2.0,1.0); get_viewport().use_occlusion_culling=true
	for k in range(lights.size()): lights[k].visible=k<Game.q(1,3,5)
func near_r()->float: return Game.q(105.0,150.0,210.0)
func _static():
	var r:=MeshInstance3D.new(); r.mesh=load("res://city/roads.res"); r.material_override=mats.road; r.cast_shadow=0; add_child(r)
	var t:=MeshInstance3D.new(); t.mesh=load("res://city/terrain.res"); t.material_override=mats.terrain; t.cast_shadow=0; add_child(t)
	var sb:=StaticBody3D.new(); sb.collision_layer=1; sb.collision_mask=0; add_child(sb)
	var g:=CollisionShape3D.new(); var b:=BoxShape3D.new(); var hx:=CityData.cx(7)+CityData.cw(7)/2; var hz:=CityData.az(5)+CityData.aw(5)/2; b.size=Vector3(hx*2+4,4,hz*2+4); g.shape=b; g.position.y=-2; sb.add_child(g)
	var c:=CollisionShape3D.new(); c.shape=load("res://city/terrain_col.res"); sb.add_child(c)
	for w in [[Vector3(980,40,-100),Vector3(4,160,1700)],[Vector3(-980,40,-100),Vector3(4,160,1700)],[Vector3(0,40,700),Vector3(2000,160,4)],[Vector3(0,80,-880),Vector3(2000,260,4)]]: var q:=CollisionShape3D.new(); var bb:=BoxShape3D.new(); bb.size=w[1]; q.shape=bb; q.position=w[0]; sb.add_child(q)
	var fs:BlockData=load("res://city/far.res")
	for k in fs.props:
		var m:=MeshInstance3D.new(); m.mesh=fs.props[k]; var bl:=CityData.block(k.x,k.y).get_center(); m.position=Vector3(bl.x,0,bl.y); setmats(m); add_child(m); far_nodes[k]=m
		nav_regions[k]=null
	# bosque de los cerros
	var rng:=RandomNumberGenerator.new(); rng.seed=77; var xf:={}; var n:=int(Game.q(1400,2600,4200))
	for k in n:
		var x:=rng.randf_range(-1150,1150); var z:=rng.randf_range(-1050,900)
		if absf(x)<700 and absf(z)<435: continue
		if CityData.path_mask(x,z)>0.0 or (z<-690 and z>-770 and absf(x-CityData.path_x(z))<36): continue
		var p:=Vector3(x,CityData.height(x,z)-.3,z); var key:=[["mango","laurel","primavera","flamboyan"][[0,0,1,1,0,1,2,3][rng.randi()%8]],Vector2i(int(floor(x/400)),int(floor(z/400)))]; 
		if !xf.has(key): xf[key]=[]
		xf[key].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(1.0,2.0)),p))
	for key in xf: var mm:=mmi(tree_mesh[key[0]+"_far"],xf[key],mats.foliage,1100.0); add_child(mm)
func setmats(m:MeshInstance3D): for s in m.mesh.get_surface_count(): m.set_surface_override_material(s,mats[m.mesh.surface_get_name(s)])
func mmi(mesh:Mesh,xs:Array,mat:Material,rng:float,org:=Vector3.ZERO)->MultiMeshInstance3D:
	var mm:=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D; mm.mesh=mesh; mm.instance_count=xs.size()
	for k in xs.size(): mm.set_instance_transform(k,Transform3D(xs[k].basis,xs[k].origin-org))
	var n:=MultiMeshInstance3D.new(); n.multimesh=mm; n.position=org; if mat: n.material_override=mat
	n.visibility_range_end=rng; n.visibility_range_end_margin=8; return n
## ---- vegetacion procedural
func _card(st:SurfaceTool,c:Vector3,u:Vector3,v:Vector3,cell:Vector2,nrm:Vector3,tint:Color):
	var cs:=Vector2(.25,.5); var uv:=[cell*cs+Vector2(0,cs.y),cell*cs+cs,cell*cs+Vector2(cs.x,0),cell*cs]; var p:=[c-u-v,c+u-v,c+u+v,c-u+v]
	for k in [0,1,2,0,2,3]: st.set_color(tint); st.set_normal((nrm+(p[k]-c).normalized()*.35).normalized()); st.set_uv(uv[k].lerp(cell*cs+cs/2,.01)); st.add_vertex(p[k])
func _trunk(st:SurfaceTool,a:Vector3,b:Vector3,r0:float,r1:float,n:=7):
	var d:=(b-a).normalized(); var x:=d.cross(Vector3.RIGHT if absf(d.x)<.9 else Vector3.UP).normalized(); var y:=d.cross(x); var L:=a.distance_to(b)
	for k in n:
		var t0:=TAU*k/n; var t1:=TAU*(k+1)/n; var n0:=x*cos(t0)+y*sin(t0); var n1:=x*cos(t1)+y*sin(t1); var q:=[a+n0*r0,a+n1*r0,b+n1*r1,b+n0*r1]; var nn:=[n0,n1,n1,n0]; var uv:=[Vector2(.76+.22*k/n,.98),Vector2(.76+.22*(k+1)/n,.98),Vector2(.76+.22*(k+1)/n,maxf(.52,.98-L*.12)),Vector2(.76+.22*k/n,maxf(.52,.98-L*.12))]
		for i in [0,2,1,0,3,2]: st.set_color(Color(1,1,1,0)); st.set_normal(nn[i]); st.set_uv(uv[i]); st.add_vertex(q[i])
func _trees():
	var K:={"laurel":[Vector2(2,1),Vector3(2.5,1.9,2.5),3.6,64,1.05,2.1],"mango":[Vector2(0,0),Vector3(3.2,2.4,3.2),3.9,74,1.3,2.0],"flamboyan":[Vector2(1,0),Vector3(4.2,1.25,4.2),4.3,70,1.25,2.9],"primavera":[Vector2(2,0),Vector3(2.5,2.0,2.5),4.4,62,1.1,2.7]}
	var rng:=RandomNumberGenerator.new(); rng.seed=9
	for n in K:
		for far in [false,true]:
			var k=K[n]; var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var c:=Vector3(0,k[2],0); var e:Vector3=k[1]
			if !far:
				_trunk(st,Vector3.ZERO,Vector3(.1,k[5],0),.24,.17)
				for b in 5: var a:=TAU*b/5+.3; _trunk(st,Vector3(.1,k[5]-.1,0),c+Vector3(cos(a)*e.x*.6,-e.y*.1,sin(a)*e.z*.6),.12,.03,5)
			else: _trunk(st,Vector3.ZERO,Vector3(0,k[2],0),.25,.1,4)
			var cnt:int=k[3] if !far else 9; var sz:float=k[4] if !far else k[4]*2.1
			for q in cnt:
				var d:=Vector3(rng.randfn(),rng.randfn()+.35,rng.randfn()).normalized(); var rr:=rng.randf_range(.62,1.0); var p:=c+Vector3(d.x*e.x,d.y*e.y,d.z*e.z)*rr*(1.0 if !far else .55)
				var nn:=(d+Vector3(0,.45,0)).normalized(); var f:=(nn+Vector3(rng.randf_range(-.8,.8),rng.randf_range(-.5,.5),rng.randf_range(-.8,.8))).normalized(); var u:=f.cross(Vector3.UP if absf(f.y)<.95 else Vector3.RIGHT).normalized(); var v:=u.cross(f); var ro:=rng.randf()*TAU; var s:=sz*rng.randf_range(.8,1.2); var ao:=clampf(.45+.55*rr*(.6+.4*(d.y+.4)),.35,1.05); var cell:Vector2=k[0]
				if n=="flamboyan" and d.y<0: cell=Vector2(0,0)
				_card(st,p,(u*cos(ro)+v*sin(ro))*s,(v*cos(ro)-u*sin(ro))*s,cell,nn,Color(ao,ao,ao,1))
			st.generate_tangents() if false else null; tree_mesh[n+("_far" if far else "")]=st.commit()
	var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var prev:=Vector3.ZERO
	for q in 5: var p:=Vector3(sin(q*.4)*.25,(q+1)*1.35,0); _trunk(st,prev,p,.2-.02*q,.18-.02*q,7); prev=p
	for q in 15:
		var a:=TAU*q/15.0*2.0+q*.2; var d:=Vector3(cos(a),0,sin(a)); var up:=.9-.1*(q%5)*2.2; var p:=prev
		for s in 3:
			var dir:=(d+Vector3(0,up-s*.75,0)).normalized(); var w:=dir.cross(Vector3.UP).normalized()*.55; var q2:=p+dir*1.0; var cs:=Vector2(.25,.5); var v0:=1.0-s/3.0; var v1:=1.0-(s+1)/3.0; var pp:=[p-w,p+w,q2+w,q2-w]; var uv:=[Vector2(.005,.5+v0*.495),Vector2(.245,.5+v0*.495),Vector2(.245,.5+v1*.495),Vector2(.005,.5+v1*.495)]; for i in [0,1,2,0,2,3]: st.set_color(Color(.95,.95,.95,1)); st.set_normal(Vector3(dir.x*.3,1,dir.z*.3).normalized()); st.set_uv(uv[i]); st.add_vertex(pp[i])
			p=q2
	tree_mesh["palma"]=st.commit(); tree_mesh["palma_far"]=tree_mesh["palma"]
	st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in 3: var a:=PI*q/3; _card(st,Vector3(0,.32,0),Vector3(cos(a),0,sin(a))*.42,Vector3(0,.34,0),Vector2(1,1),Vector3.UP,Color(1,1,1,.8))
	tree_mesh["grass"]=st.commit()
func get_prop(n:String)->Mesh:
	if !prop_mesh.has(n):
		if n=="grass": prop_mesh[n]=tree_mesh.grass; return prop_mesh[n]
		var s:Node=load("res://props/%s.glb"%n).instantiate(); var mi:MeshInstance3D=s.find_children("*","MeshInstance3D",true,false)[0]; var m:Mesh=mi.mesh
		for k in m.get_surface_count(): var mt=m.surface_get_material(k); if mt and mt.resource_name in ["misc","lf","paint","glass","lr"]: m.surface_set_material(k,VMat.get_mat(mt.resource_name))
		prop_mesh[n]=m; s.free()
	return prop_mesh[n]
## ---- streaming
func _stream():
	var R:=near_r(); var best=null; var bd:=1e9
	for k in far_nodes:
		var r:=CityData.block(k.x,k.y); var d:=Vector2(maxf(maxf(r.position.x-focus.x,focus.x-r.end.x),0),maxf(maxf(r.position.y-focus.z,focus.z-r.end.y),0)).length()
		if blocks.has(k):
			if d>R+45: _drop(k)
		elif loading.has(k): 
			if ResourceLoader.load_threaded_get_status(loading[k])==ResourceLoader.THREAD_LOAD_LOADED and d<bd: bd=d; best=k
		elif d<R and loading.size()<4: var p:="res://city/b_%d_%d.res"%[k.x,k.y]; ResourceLoader.load_threaded_request(p); loading[k]=p
		if nav_regions[k]==null and d<90: 
			var id:=NavigationServer3D.region_create(); NavigationServer3D.region_set_map(id,get_world_3d().navigation_map); NavigationServer3D.region_set_navigation_mesh(id,load("res://city/n_%d_%d.res"%[k.x,k.y])); nav_regions[k]=id
		elif nav_regions[k]!=null and d>190: NavigationServer3D.free_rid(nav_regions[k]); nav_regions[k]=null
	if best!=null: var d:BlockData=ResourceLoader.load_threaded_get(loading[best]); loading.erase(best); _spawn(best,d)
func _spawn(k:Vector2i,d:BlockData):
	var n:=Node3D.new(); n.position=d.origin; var m:=MeshInstance3D.new(); m.mesh=d.near; setmats(m); n.add_child(m)
	if d.occ_v.size()>0 and Game.cfg.q>0:
		var oc:=OccluderInstance3D.new(); var ao:=ArrayOccluder3D.new(); var v:=d.occ_v.duplicate(); for i in v.size(): v[i]-=d.origin
		ao.set_arrays(v,d.occ_i); oc.occluder=ao; n.add_child(oc)
	var lampsb:=[]
	for p in d.props:
		if Game.cfg.q==0 and p=="grass": continue
		var x:=mmi(get_prop(p),d.props[p],mats.foliage if p=="grass" else null,PROPR.get(p,65.0)*Game.q(.7,1.0,1.4)); x.position=Vector3.ZERO
		for i in d.props[p].size(): x.multimesh.set_instance_transform(i,Transform3D(d.props[p][i].basis,d.props[p][i].origin-d.origin))
		if p in ["grass"]: x.cast_shadow=0
		n.add_child(x)
		if p=="lampost": for t in d.props[p]: lampsb.append(t*Vector3(0,7.4,-2.0))
		if p=="farol": for t in d.props[p]: lampsb.append(t*Vector3(0,3.2,0))
	for p in d.trees:
		var x:=mmi(tree_mesh[p],d.trees[p],mats.foliage,240.0); x.position=Vector3.ZERO
		for i in d.trees[p].size(): x.multimesh.set_instance_transform(i,Transform3D(d.trees[p][i].basis,d.trees[p][i].origin-d.origin))
		n.add_child(x)
	if lampsb.size()>0:
		var q:=QuadMesh.new(); q.size=Vector2(13,13); q.orientation=PlaneMesh.FACE_Y; var xs:=[]; for p in lampsb: xs.append(Transform3D(Basis(),Vector3(p.x,.24,p.z)-d.origin))
		var x:=mmi(q,xs,pool_mat(),150.0); x.cast_shadow=0; n.add_child(x); var gq:=QuadMesh.new(); gq.size=Vector2(1.7,1.7); var ys:=[]; for p in lampsb: ys.append(Transform3D(Basis(),p-d.origin))
		x=mmi(gq,ys,halo_mat(),260.0); x.cast_shadow=0; n.add_child(x)
	add_child(n)
	var b:=PhysicsServer3D.body_create(); PhysicsServer3D.body_set_mode(b,PhysicsServer3D.BODY_MODE_STATIC)
	var r:=CityData.block(k.x,k.y); var cs:=ConvexPolygonShape3D.new(); var pts:=PackedVector3Array(); for e in [[.16,0.0],[0.0,.15]]: for s in [[-1,-1],[1,-1],[1,1],[-1,1]]: pts.append(Vector3(s[0]*(r.size.x/2+e[0]),e[1],s[1]*(r.size.y/2+e[0])))
	cs.points=pts; var keep:=[cs]; PhysicsServer3D.body_add_shape(b,cs.get_rid(),Transform3D())
	var a:=d.boxes
	for i in range(0,a.size(),7):
		var h:=Vector3(a[i+3],a[i+4],a[i+5]); var key:=h.snapped(Vector3.ONE*.05); var s:BoxShape3D=box_shapes.get(key)
		if s==null: s=BoxShape3D.new(); s.size=(key*2).max(Vector3.ONE*.1); box_shapes[key]=s
		PhysicsServer3D.body_add_shape(b,s.get_rid(),Transform3D(Basis(Vector3.UP,a[i+6]),Vector3(a[i],a[i+1],a[i+2])-d.origin))
	PhysicsServer3D.body_set_collision_layer(b,1); PhysicsServer3D.body_set_collision_mask(b,0); PhysicsServer3D.body_set_state(b,PhysicsServer3D.BODY_STATE_TRANSFORM,Transform3D(Basis(),d.origin)); PhysicsServer3D.body_attach_object_instance_id(b,n.get_instance_id()); PhysicsServer3D.body_set_space(b,get_world_3d().space)
	blocks[k]={"n":n,"b":b,"keep":keep,"lamps":lampsb,"d":d}; far_nodes[k].visible=false
	if Game.traffic: Game.traffic.add_parked(k,d.parking)
func _drop(k):
	var b=blocks[k]; b.n.queue_free(); PhysicsServer3D.free_rid(b.b); blocks.erase(k); far_nodes[k].visible=true
	if Game.traffic: Game.traffic.drop_parked(k)
func ready_around(p:Vector3)->bool:
	focus=p
	for k in far_nodes: if CityData.block(k.x,k.y).grow(40).has_point(Vector2(p.x,p.z)) and !blocks.has(k): return false
	return true
var _pm:ShaderMaterial; var _hm:ShaderMaterial
func pool_mat()->ShaderMaterial:
	if !_pm: _pm=ShaderMaterial.new(); _pm.shader=Shader.new(); _pm.shader.code="shader_type spatial; render_mode unshaded,blend_add,depth_draw_never,cull_disabled,shadows_disabled,fog_disabled; uniform sampler2D t:source_color; global uniform float night; void fragment(){ ALBEDO=vec3(1.0,.62,.28)*texture(t,UV).a*.34*night; }"; _pm.set_shader_parameter("t",tex("glow.png"))
	return _pm
func halo_mat()->ShaderMaterial:
	if !_hm: _hm=ShaderMaterial.new(); _hm.shader=Shader.new(); _hm.shader.code="shader_type spatial; render_mode unshaded,blend_add,depth_draw_never,cull_disabled,shadows_disabled,fog_disabled; uniform sampler2D t:source_color; global uniform float night; void vertex(){ MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]); } void fragment(){ ALBEDO=vec3(1.0,.75,.42)*texture(t,UV).a*1.1*night; }"; _hm.set_shader_parameter("t",tex("glow.png"))
	return _hm
func _rain():
	var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rng:=RandomNumberGenerator.new()
	for k in int(Game.q(500,900,1500)):
		var c:=Vector3(rng.randf(),rng.randf(),rng.randf()); for i in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]: st.set_color(Color(c.x,c.y,c.z,rng.randf())); st.set_uv(i); st.add_vertex(Vector3.ZERO)
	rain_mi=MeshInstance3D.new(); rain_mi.mesh=st.commit(); var m:=ShaderMaterial.new(); m.shader=Shader.new(); m.shader.code="""shader_type spatial; render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled; uniform float amt=0.; uniform vec3 cam;
void vertex(){ vec3 s=COLOR.rgb; vec3 b=vec3(26.,16.,26.); vec3 p=s*b; p.y-=TIME*17.; p.x-=TIME*1.2; p=mod(p-cam,b)-b*.5+cam; vec3 r=normalize(cross(vec3(0.,1.,0.),p-cam)); p+=r*(UV.x-.5)*.016+vec3(.05,1.,0.)*UV.y*.55; VERTEX=p; if(COLOR.r*.999>amt) VERTEX=vec3(0.,-999.,0.); }
void fragment(){ ALBEDO=vec3(.75,.8,.88); ALPHA=.28*UV.y; }"""
	rain_mi.material_override=m; rain_mi.extra_cull_margin=16000; rain_mi.cast_shadow=0; rain_mi.top_level=true; add_child(rain_mi)
func set_weather(r:float): rain_t=r; cloud_t=.95 if r>0 else randf_range(.15,.6); wx_timer=randf_range(120,260)
func _process(dt):
	_stream(); hour=fposmod(hour+dt*day_speed,24.0); wx_timer-=dt
	if wx_timer<0: set_weather(randf_range(.4,1.0) if rain_t==0 and randf()<.35 else 0.0)
	rain=move_toward(rain,rain_t if cloud>.75 else 0.0,dt*.08); cloud=move_toward(cloud,cloud_t,dt*.03); var wetv:float=move_toward(RenderingServer.global_shader_parameter_get("wet") if false else _wet,1.0 if rain>.1 else 0.0,dt*(.06 if rain>.1 else .012)); _wet=wetv
	var c:=get_viewport().get_camera_3d(); rain_mi.visible=rain>.02
	if c: rain_mi.material_override.set_shader_parameter("amt",rain); rain_mi.material_override.set_shader_parameter("cam",c.global_position)
	_off+=dt*.0012; RenderingServer.global_shader_parameter_set("cloud_off",_off); RenderingServer.global_shader_parameter_set("wet",wetv)
	sky_t-=dt; if sky_t<0: sky_t=1.0; update_sky()
	if thunder>0: thunder-=dt; env.environment.background_energy_multiplier=1.0+maxf(0,sin(thunder*40))*thunder*4.0
	elif rain>.5 and randf()<dt*.04: thunder=.45; Sfx.play("trueno",-4)
	_lamps(dt); _heads()
var _wet:=0.0; var _off:=0.0; var _lt:=0.0
var head:SpotLight3D
func _heads():
	if head==null: head=SpotLight3D.new(); head.spot_range=34; head.spot_angle=34; head.spot_angle_attenuation=.7; head.spot_attenuation=.9; head.light_color=Color(1,.93,.78); head.shadow_enabled=false; head.top_level=true; head.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(head)
	var v=Game.player.vehicle if Game.player else null
	head.visible=v!=null and night>.25 and !v.dead
	if head.visible: var x:Transform3D=v.get_global_transform_interpolated(); head.global_transform=Transform3D(x.basis.orthonormalized()*Basis(Vector3.RIGHT,-.07),x*Vector3(0,.75,-v.sp.L*.5+.1)); head.light_energy=5.0*night
func _lamps(dt):
	_lt-=dt; if _lt>0: return
	_lt=.35; if night<.05: for l in lights: l.light_energy=0
	else:
		var c:=[]; for k in blocks: for p in blocks[k].lamps: var d:float=p.distance_squared_to(focus); if d<1600: c.append([d,p])
		c.sort_custom(func(a,b): return a[0]<b[0])
		for i in lights.size():
			if i<c.size(): lights[i].position=c[i][1]-Vector3(0,.4,0); lights[i].light_energy=3.4*night
			else: lights[i].light_energy=0
func update_sky():
	var a:=(hour-6.0)/12.0*PI; var el:=sin(a); var sd:=Vector3(cos(a)*.9+.16*tanh(cos(a)*40.0),el,.38).normalized(); night=1.0-smoothstep(-.04,.16,el); var d:=smoothstep(.0,.35,el); var dusk:=(1.0-smoothstep(.0,.42,absf(el-.06)))
	var oc:=smoothstep(.6,1.0,cloud)
	var top:=Color(.03,.05,.125).lerp(Color(.10,.26,.62),d).lerp(Color(.20,.20,.42),dusk*.5).lerp(Color(.36,.40,.46)*lerpf(.06,1,d),oc*.85); var hor:=Color(.17,.145,.17).lerp(Color(.62,.74,.86),d).lerp(Color(1.0,.50,.24),dusk*.8).lerp(Color(.56,.59,.62)*lerpf(.10,1,d),oc*.85); var sc:=Color(1,.55,.25).lerp(Color(1,.95,.84),smoothstep(.05,.5,el))
	sky_m.set_shader_parameter("sun_dir",sd); sky_m.set_shader_parameter("top",top); sky_m.set_shader_parameter("hor",hor); sky_m.set_shader_parameter("suncol",sc*(1-oc*.9)); sky_m.set_shader_parameter("cloud",cloud); sky_m.set_shader_parameter("nightf",night)
	var e:=env.environment; e.fog_light_color=hor; e.fog_density=.0005+.0045*rain+.0006*dusk; e.ambient_light_energy=lerpf(1.5,2.3,night)*lerpf(1,1.1,oc); e.ambient_light_sky_contribution=lerpf(.45,.4,night); e.ambient_light_color=Color(.80,.76,.70).lerp(Color(.34,.39,.56),night); e.tonemap_exposure=lerpf(1.02,1.25,night)
	if el>.02: sun.look_at_from_position(Vector3.ZERO,-sd,Vector3.UP); sun.light_color=sc; sun.light_energy=lerpf(.0,1.75,smoothstep(.02,.3,el))*(1-oc*.82)
	else: sun.look_at_from_position(Vector3.ZERO,-Vector3(-.4,.6,-.5),Vector3.UP); sun.light_color=Color(.55,.68,1); sun.light_energy=.34*night
	sun.shadow_opacity=1.0-oc*.5; RenderingServer.global_shader_parameter_set("night",night)
