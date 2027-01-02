class_name Vehicle extends RigidBody3D
## Vehiculo unico: modo CARRIL (cinematico, barato), FISICA (suspension por rayos) y ESTACIONADO.
enum M {LANE,PHYS,PARK}
const KINDS:={ # masa, fuerza, vel max m/s, agarre, direccion max, dureza, puertas, motor(tono), valor
 "sedan":[1100,8200,44,1.05,.60,1.0,.95,900],"taxi":[1120,8200,42,1.05,.60,1.0,.95,700],"hatch":[950,6800,40,1.02,.62,1.0,1.08,650],"suv":[1750,12500,43,.98,.55,1.1,.82,1900],"pickup":[1850,13500,42,.96,.55,1.15,.78,2100],"polpickup":[1900,17000,48,1.10,.58,1.2,.80,0],"patrol":[1400,14500,53,1.18,.60,1.2,.9,0],"sport":[1200,17500,62,1.28,.56,1.5,1.25,4200],"combi":[1700,9800,36,.92,.56,1.0,.80,1100],"bus":[7500,38000,28,.95,.62,1.3,.55,0],"truck":[3800,22000,31,.90,.58,1.2,.62,1500],"vocho":[820,5600,35,.98,.62,.95,1.15,1300],"moto":[260,3000,52,1.25,.55,1.0,1.55,800]}
const COLORS:=["f1f3f5","f1f3f5","c9ccd1","8d949c","22252a","22252a","7a1a1f","1d3a63","35524a","a98a5b","b5402a","40617f"]
static var spec:={}; static var scenes:={}
var kind:="sedan"; var mode:=M.PARK; var sp:Dictionary; var K:Array
var body:MeshInstance3D; var far:MeshInstance3D; var wheels:Array[Node3D]=[]; var doors:={}; var steerw:Node3D; var nears:Array=[]
var throttle:=0.0; var steer:=0.0; var brake:=0.0; var hand:=false; var spd:=0.0; var rpm:=0.0; var grounded:=0; var wr:=.33
var hp:=100.0; var dead:=false; var burn:=0.0; var driver=null; var occupant=null; var ai:Dictionary={}; var horn_t:=0.0
var comp:=[0.0,0.0,0.0,0.0]; var wp:Array[Vector3]=[]; var steer_v:=0.0; var slip:=0.0; var roll:=0.0; var braking:=false; var lights_on:=false; var lstate:=-1
var paint:Material; var col_hex:=""; var eng:AudioStreamPlayer3D; var skid:AudioStreamPlayer3D; var sir:AudioStreamPlayer3D; var siren:=false; var smoke:CPUParticles3D; var fire:CPUParticles3D; var hl:SpotLight3D; var still:=0.0; var last_v:=Vector3.ZERO; var owner_mission:=false; var flipt:=0.0; var beacon:OmniLight3D; var hit_by=null
static func create(k:String,hex:="")->Vehicle:
	var v:=Vehicle.new(); v.kind=k; v.col_hex=hex; return v
func _ready():
	if !spec.has(kind): spec[kind]=JSON.parse_string(FileAccess.get_file_as_string("res://veh/%s.json"%kind)); scenes[kind]=load("res://veh/%s.glb"%kind)
	sp=spec[kind]; K=KINDS[kind]; wr=sp.wr; mass=K[0]; collision_layer=2; collision_mask=1|2|4|8; continuous_cd=false; can_sleep=true; contact_monitor=false; max_contacts_reported=4
	center_of_mass_mode=CENTER_OF_MASS_MODE_CUSTOM; center_of_mass=Vector3(0,sp.gc+.18 if kind!="moto" else .35,-(sp.ya+sp.yb)/2.0); angular_damp=.6; linear_damp=.02
	var pm:=PhysicsMaterial.new(); pm.friction=.35; pm.bounce=.12; physics_material_override=pm
	var c:=CollisionShape3D.new(); var b:=BoxShape3D.new(); var h:float=sp.H; var gy:float=sp.gc+.06
	if kind in ["sedan","taxi","hatch","patrol","sport","vocho","pickup","polpickup","suv"]:
		b.size=Vector3(sp.W*.97,h*.38,sp.L*.98); c.position.y=gy+h*.19; var c2:=CollisionShape3D.new(); var b2:=BoxShape3D.new(); b2.size=Vector3(sp.W*.78,h*.42,sp.L*(.42 if kind!="suv" else .62)); c2.shape=b2; c2.position=Vector3(0,h*.76,(.15 if !kind.contains("pickup") else -.15)*sp.L*.5+(.3 if kind=="suv" else 0)); add_child(c2)
	else: b.size=Vector3(sp.W*(.97 if kind!="moto" else .5),h-gy,sp.L*.98); c.position.y=gy+(h-gy)/2
	c.shape=b; add_child(c)
	var s:Node=scenes[kind].instantiate(); 
	for n in s.get_children(): var nm:=String(n.name); s.remove_child(n); n.owner=null; add_child(n); _reg(nm,n)
	s.free(); set_color(col_hex)
	if kind=="moto": steerw=Node3D.new(); steerw.position=Vector3(0,.98,-.40); add_child(steerw)
	if kind=="heli": return
	set_mode(mode)
func _reg(nm:String,n:Node3D):
	if nm=="Far": far=n; far.visibility_range_begin=Game.q(28.0,42.0,70.0); far.visibility_range_end=260; far.visibility_range_begin_margin=2
	else:
		nears.append(n)
		if n is GeometryInstance3D: n.visibility_range_end=Game.q(28.0,42.0,70.0); n.visibility_range_end_margin=2
		if nm=="Body": body=n
		elif nm.begins_with("W"): wheels.append(n)
		elif nm.begins_with("Door"): doors[nm]=n
		elif nm=="Steer": steerw=n
	if n is MeshInstance3D: _mats(n)
func _mats(n:MeshInstance3D):
	for k in n.mesh.get_surface_count():
		var m=n.mesh.surface_get_material(k); var nm:String=m.resource_name if m else "misc"
		if nm=="decal" and kind=="truck": n.set_surface_override_material(k,VMat.get_mat("decal_truck" if n.mesh.get_aabb().size.x>2 else "decal"))
		elif nm!="paint": n.set_surface_override_material(k,VMat.get_mat(nm))
func set_color(hex:String):
	if hex=="": hex={"taxi":"f4f4f0","combi":"f4f4f0","bus":"e8e4d8","truck":"f1f3f5","patrol":"f4f6f8","polpickup":"14213d"}.get(kind,COLORS[randi()%COLORS.size()])
	if kind=="vocho" and col_hex=="": hex=["c9ccd1","2b6a4d","d9a441","7a1a1f","f1f3f5"][randi()%5]
	col_hex=hex; paint=VMat.paint(Color(hex),.15 if kind in ["taxi","combi","bus","truck"] else .4)
	for n in nears+[far]: 
		if n is MeshInstance3D: for k in n.mesh.get_surface_count(): if n.mesh.surface_get_material(k) and n.mesh.surface_get_material(k).resource_name=="paint": n.set_surface_override_material(k,paint)
func set_mode(m:int):
	mode=m; pv_=last_v
	match m:
		M.LANE: freeze_mode=FREEZE_MODE_KINEMATIC; freeze=true; collision_mask=0
		M.PARK: freeze_mode=FREEZE_MODE_STATIC; freeze=true; collision_mask=0
		M.PHYS: var v:=last_v; freeze=false; collision_mask=1|2|4|8; sleeping=false; linear_velocity=v; still=0; comp=[0.0,0.0,0.0,0.0]
	set_physics_process(m!=M.PARK)
func to_phys(v:=Vector3.ZERO): if mode!=M.PHYS: last_v=v; set_mode(M.PHYS)
func forward()->Vector3: return -global_basis.z
func wheel_pos(i:int)->Vector3: # FL FR RL RR
	var x:float=(-1.0 if i%2==0 else 1.0)*(sp.track/2 if kind!="moto" else .16); return Vector3(x,wr,-sp.ya if i<2 else -sp.yb)
func _physics_process(dt):
	if mode!=M.PHYS: return
	var st:=get_world_3d().direct_space_state; var up:=global_basis.y; var f:=forward(); var v:=linear_velocity; spd=v.dot(f); last_v=v; var moto:=kind=="moto"
	var grip:float=K[3]*lerpf(1.0,.72,Game.world._wet if Game.world else 0.0); var drive_:bool=(driver!=null or !ai.is_empty()) and !dead
	if !drive_: throttle=0; brake=.25 if absf(spd)<3 else .05; steer=0
	var smax:float=K[4]/(1.0+absf(spd)*.055); steer_v=move_toward(steer_v,steer*smax,dt*(2.2 if absf(spd)<12 else 1.5)); var rest:=.30; var travel:=.30; var k=mass*9.8/4.0/.11*K[5]; var c:=2.0*sqrt(k*mass/4.0)*.42
	grounded=0; slip=0; braking=brake>.1 and absf(spd)>.5; var thr:=throttle; var load_:=mass*9.8/4.0
	for i in 4:
		var lp:=wheel_pos(i); var top:=global_transform*(lp+Vector3(0,rest,0)); var q:=PhysicsRayQueryParameters3D.create(top,top-up*(rest+travel*.45+wr),1); q.exclude=[get_rid()]; var h:=st.intersect_ray(q); var vis:=-travel*.45
		if h:
			grounded+=1; var d:float=top.distance_to(h.position)-wr; var x:float=clampf(rest+.10-d,0,.34); var vel:float=(x-comp[i])/dt; comp[i]=x; var fz:=clampf(k*x+c*vel,0,load_*4.5); var n:Vector3=h.normal; var pt:Vector3=h.position; var r:=pt-global_position; apply_force(up*fz,r); vis=-(d-rest)
			var wf:=f; if i<2: wf=f.rotated(up,steer_v)
			wf=(wf-n*wf.dot(n)).normalized(); var ws:=wf.cross(n).normalized(); var pv:=v+angular_velocity.cross(r-global_basis*center_of_mass); var vs:=pv.dot(ws); var vf:=pv.dot(wf); var maxf_:=fz*grip*1.15
			if hand and i>=2: maxf_*=.45
			var fl=-vs*mass/4.0/dt*.32; var fx:=0.0
			if absf(thr)>.01: 
				var pk:float=K[1]*thr*(1.0-clampf(absf(vf)/K[2],0,1)**2); if thr<0 and vf<0: pk*=clampf(1.0-absf(vf)/9.0,0,1)
				fx+=pk*(.25 if kind in ["suv","polpickup","patrol"] else (.5 if i<2 else 0.0) if kind in ["sedan","taxi","hatch"] else (.5 if i>=2 else 0.0))
			if brake>0 or (hand and i>=2): fx-=clampf(vf*mass/4.0/dt*.5,-1,1)*minf(absf(vf*mass/4.0/dt*.5),maxf_*.85*maxf(brake,.9 if hand else 0.0))
			fx-=vf*mass*.006; var F:=Vector2(fl,fx); var L:=F.length(); if L>maxf_: slip=maxf(slip,clampf((L/maxf_-1)*.35*minf(absf(vs)*.5+absf(vf)*.05,1),0,1)); F*=maxf_/L
			apply_force(ws*F.x+wf*F.y,r+up*(.55*(center_of_mass.y) if !moto else .25))
		else: comp[i]=0.0
		var wi:=i if !moto else (0 if i<2 else 1)
		if wi<wheels.size() and (!moto or i%2==0):
			var w:=wheels[wi]; w.position.y=lerpf(w.position.y,wr+clampf(vis,-.14,.16),.5); roll+=spd/wr*dt*.25; var ry:=(steer_v if i<2 else 0.0)+(PI if (i%2==0 and !moto) else 0.0); w.basis=Basis(Vector3.UP,ry)*Basis(Vector3.RIGHT,-roll if (i%2==1 or moto) else roll)
	if steerw and !moto: steerw.basis=Basis(Vector3.RIGHT,deg_to_rad(62))*Basis(Vector3.UP,steer_v*4.0)
	if moto: # equilibrio asistido
		var lean:=clampf(-steer_v*absf(spd)*.14,-.6,.6); var tgt:=Vector3.UP.rotated(f,-lean*-1.0); if grounded>0: angular_velocity+=(up.cross(tgt)*14.0-f*angular_velocity.dot(f)*.18)*dt*6.0
	elif grounded==0: angular_velocity+=(f*steer*-.0+global_basis.x*throttle*-.0)*dt
	apply_central_force(-v*v.length()*.42*(mass/1200.0)**.5); 
	if grounded>2: apply_central_force(-up*absf(spd)*mass*.06)
	if up.y<.25 and v.length()<2:
		flipt+=dt
		if flipt>2.2: _unflip()
	else: flipt=0
	_impact(v,dt); _fx(dt)
	rpm=lerpf(rpm,clampf(absf(thr)*.35+fmod(absf(spd),11.0)/11.0*.55+absf(spd)/float(K[2])*.25,0,1.15),dt*6)
	# vuelve a estacionar si queda quieto y vacio
	if !drive_ and v.length()<.25 and grounded>1:
		still+=dt
		if still>2.5 and !owner_mission: set_mode(M.PARK)
	elif drive_: still=0
var pv_:=Vector3.ZERO
func _unflip(): flipt=0; global_transform=Transform3D(Basis(Vector3.UP,global_rotation.y),global_position+Vector3(0,1.0,0)); linear_velocity=Vector3.ZERO; angular_velocity=Vector3.ZERO
func _impact(v:Vector3,dt):
	var dv:=(v-pv_).length(); pv_=v
	if dv>3.2 and dv<80 and grounded>=0 and still<2:
		damage((dv-2.6)*2.3/(1.0+mass*.00018),null); Sfx.at("choque",global_position,clampf(dv*1.3-14,-14,6),randf_range(.85,1.15)); if driver==Game.player and Game.player: Game.cam.shake(clampf(dv*.035,0,.6)); Input.vibrate_handheld(60)
		if dv>6: Game.fx.sparks(global_position+forward()*sp.L*.45+Vector3(0,.6,0))
func damage(a:float,who):
	if dead: return
	if who: hit_by=who
	hp-=a; var d:=clampf((100-hp)/100.0,0,1)
	if d>.12 and paint is ShaderMaterial:
		if !has_meta("own"): paint=paint.duplicate(); set_meta("own",1)
		for n in nears+[far]: if n is MeshInstance3D: for k in n.mesh.get_surface_count(): if n.mesh.surface_get_material(k) and n.mesh.surface_get_material(k).resource_name=="paint": n.set_surface_override_material(k,paint)
		paint.set_shader_parameter("damage",d)
	if hp<45 and !smoke: smoke=Game.fx.smoke_on(self,Vector3(0,sp.H*.62,-sp.L*.38),Color(.25,.25,.25,.5))
	if hp<=0 and burn<=0: burn=4.5; fire=Game.fx.fire_on(self,Vector3(0,sp.H*.6,-sp.L*.33)); if mode==M.PARK: to_phys(); owner_mission=owner_mission
	if mode==M.LANE and a>8: Game.traffic.release(self)
func repair():
	hp=100; burn=0; dead=false
	if smoke: smoke.queue_free(); smoke=null
	if fire: fire.queue_free(); fire=null
func explode():
	if dead: return
	dead=true; burn=0; hp=0; to_phys(); linear_velocity+=Vector3(randf_range(-1,1),6.5,randf_range(-1,1)); angular_velocity+=Vector3(randf_range(-2,2),0,randf_range(-2,2)); Game.fx.explosion(global_position+Vector3(0,.8,0)); if paint is ShaderMaterial: paint.set_shader_parameter("col",Color(.03,.03,.03)); paint.set_shader_parameter("damage",1.0)
	siren=false; ai={}; lights(false)
	if driver and driver.has_method("vehicle_exploded"): driver.vehicle_exploded()
	Combat.blast(global_position,7.0,110.0,self,hit_by); get_tree().create_timer(45).timeout.connect(func(): if is_instance_valid(self) and driver==null: Game.traffic.cars.erase(self); Game.traffic.loose.erase(self); queue_free())
func lights(on:bool): lights_on=on
func _process(dt):
	if burn>0: burn-=dt; if burn<=0: explode()
	# luces: cambia material solo al cambiar de estado
	var ln:=(1 if (Game.world.night>.35 or Game.world.rain>.3) and (driver!=null or !ai.is_empty()) and !dead else 0)+(2 if braking or (mode==M.LANE and ai.get("brk",false)) else 0)
	if ln!=lstate:
		lstate=ln
		for n in [body,far]: _lmat(n,ln)
	if horn_t>0: horn_t-=dt
	if doors.size()>0: for d in doors: if doors[d].has_meta("o"): var o:float=doors[d].get_meta("o"); doors[d].rotation.y=move_toward(doors[d].rotation.y,o*(-1.0 if d=="DoorL" else 1.0)*1.1,dt*4.0)
	if siren and !beacon: beacon=OmniLight3D.new(); beacon.omni_range=14; beacon.position=Vector3(0,sp.H+.4,0); add_child(beacon)
	if beacon: beacon.visible=siren; var t:=Time.get_ticks_msec()/140; beacon.light_color=Color(1,.05,.05) if t%2==0 else Color(.1,.2,1); beacon.light_energy=5.0 if t%4<3 else .5
func _lmat(n,ln:int):
	for k in n.mesh.get_surface_count():
		var m=n.mesh.surface_get_material(k); var nm:String=m.resource_name if m else ""
		if nm=="lf": n.set_surface_override_material(k,VMat.get_mat("lf_on" if ln&1 else "lf"))
		elif nm=="lr": n.set_surface_override_material(k,VMat.get_mat("lr_brake" if ln&2 else ("lr_on" if ln&1 else "lr")))
func door(left:bool,o:bool): var d="DoorL" if left else "DoorR"; if doors.has(d): doors[d].set_meta("o",1.0 if o else 0.0)
func _fx(_dt):
	if driver==Game.player and Game.player:
		if !eng: eng=AudioStreamPlayer3D.new(); eng.stream=Sfx.stream("motor_moto" if kind=="moto" else ("motor_diesel" if kind in ["bus","truck"] else ("motor_v8" if kind in ["sport","patrol","polpickup","pickup"] else "motor"))); eng.unit_size=9; add_child(eng); eng.play(); skid=AudioStreamPlayer3D.new(); skid.stream=Sfx.stream("derrape"); skid.unit_size=9; skid.volume_db=-60; add_child(skid); skid.play()
		eng.pitch_scale=clampf((.62+rpm*1.15)*K[6],.3,3.0); eng.volume_db=lerpf(-9.0,1.0,clampf(absf(throttle)*.6+rpm*.4,0,1)); skid.volume_db=lerpf(skid.volume_db,linear_to_db(clampf(slip*1.6,.0001,.8)),.3)
		if slip>.25 and grounded>2 and Engine.get_physics_frames()%4==0: Game.fx.puff(global_transform*Vector3(.6 if randf()<.5 else -.6,.15,-sp.yb),Color(.8,.8,.8,.35))
	elif eng and driver==null: eng.queue_free(); skid.queue_free(); eng=null; skid=null
	if siren!=(sir!=null):
		if siren: sir=AudioStreamPlayer3D.new(); sir.stream=Sfx.stream("sirena"); sir.unit_size=16; sir.max_distance=220; add_child(sir); sir.play(randf()*2)
		else: sir.queue_free(); sir=null
func honk(): if horn_t<=0: horn_t=randf_range(1.2,3.0); Sfx.at("bocina2" if kind in ["bus","truck","combi"] else "bocina",global_position+Vector3.UP,0,randf_range(.9,1.1))
func seat_pos()->Vector3: return Vector3(sp.seat[0],sp.seat[1],sp.seat[2])
func door_pos(left:=true)->Vector3: return global_transform*Vector3((-1 if left else 1)*(sp.W/2+.55),.1,sp.hinge[1]+.75 if kind!="moto" else .2)

func spin_wheels(st: float):
	var moto := kind == "moto"
	for i in wheels.size():
		var left: bool = !moto and i % 2 == 0; var front: bool = i < 2 if !moto else i == 0
		wheels[i].basis = Basis(Vector3.UP, (st if front else 0.0) + (PI if left else 0.0)) * Basis(Vector3.RIGHT, roll if left else -roll)
## reutiliza el vehiculo desde la reserva
func reset(hex := ""):
	hp = 100; dead = false; burn = 0; driver = null; ai = {}; throttle = 0; brake = 0; steer = 0; hand = false; siren = false; still = 0; flipt = 0; hit_by = null; owner_mission = false; last_v = Vector3.ZERO; steer_v = 0
	for m in ["npc", "crew", "locked"]: if has_meta(m): remove_meta(m)
	for d in doors: doors[d].rotation.y = 0; doors[d].set_meta("o", 0.0)
	lstate = -1; col_hex = ""; set_color(hex)
