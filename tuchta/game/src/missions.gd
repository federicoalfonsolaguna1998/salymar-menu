class_name Missions extends Node3D
## Campana (12 misiones), trabajos repetibles, dialogos, cinematicas, marcadores y tiendas.
const TOTAL := 12
const TITLES := ["Vienen por ti", "Defiende el mercado", "Asalta la bodega", "Roba el Jaguarundi", "Revienta las camionetas", "Protege a Nayeli", "Rescate en Plaza Kristal", "Asalto a la obra negra", "Quema el torton", "Escapa de la policía", "Rompe el bloqueo", "Acaba con el Jaguar"]
const REWARD := [300, 450, 900, 1500, 1800, 1600, 2000, 2600, 3500, 4000, 4500, 15000]
var active := ""
var run := 0
var target_pos = null
var waypoint = null
var hint := ""
var D := {}
var props_: Array = []          # nodos a limpiar
var foes: Array = []
var cast := {}
var marker: MeshInstance3D
var call_t := 2.0            # cuenta regresiva para la siguiente mision
var amb_t := 50.0            # emboscadas en modo libre
var hot: Array = []          # enemigos marcados en rojo
var step := ""               # "MISION 3 · PASO 1 DE 2"
var retry := false
var ck = null                # donde se reaparece al reintentar
var trail: Array = []
var ride: Vehicle = null
var beam: MeshInstance3D
var spot := ""
var companion: Soldier = null
var keep: Array = []            # vehiculos de mision
var in_scene := false
var fast := false               # pruebas: dialogos instantaneos
var vo: AudioStreamPlayer

func _ready():
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogos.json"))
	marker = MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 1.5; c.bottom_radius = 1.5; c.height = 1.6; c.cap_top = false; c.cap_bottom = false; marker.mesh = c
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = "shader_type spatial; render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled; void fragment(){ float k=pow(UV.y*2.,1.6)*(.75+.25*sin(TIME*3.)); ALBEDO=vec3(1.,.68,.16)*k*.55; }"
	marker.material_override = m; marker.cast_shadow = 0; marker.visible = false; marker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(marker)
	beam = MeshInstance3D.new(); var bc := CylinderMesh.new(); bc.top_radius = .5; bc.bottom_radius = .5; bc.height = 60; bc.cap_top = false; bc.cap_bottom = false; beam.mesh = bc
	var bm := ShaderMaterial.new(); bm.shader = Shader.new(); bm.shader.code = "shader_type spatial; render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled; void fragment(){ float e=pow(abs(dot(NORMAL,VIEW)),2.); ALBEDO=vec3(1.,.66,.14)*e*UV.y*.6; }"
	beam.material_override = bm; beam.cast_shadow = 0; beam.position.y = 29; marker.add_child(beam)
	vo = AudioStreamPlayer.new(); add_child(vo)
static func mid(i: int, j: int, side := "s", ins := 1.5) -> Vector3:
	var r := CityData.block(i, j)
	match side:
		"n": return Vector3(r.get_center().x, .17, r.position.y + ins)
		"e": return Vector3(r.end.x - ins, .17, r.get_center().y)
		"w": return Vector3(r.position.x + ins, .17, r.get_center().y)
		"c": return Vector3(r.get_center().x, .17, r.get_center().y)
	return Vector3(r.get_center().x, .17, r.end.y - ins)
func jobs() -> Dictionary:
	return {"paquetes": mid(1, 1, "e"), "taxi": mid(-2, -1, "s"), "carrera": mid(3, 0, "n"), "recompensa": mid(2, -2, "s", 6.0)}
func shops() -> Dictionary: return CityData.POI
const JN := {"paquetes": ["P", "Paquetería exprés"], "taxi": ["X", "Turno de taxi"], "carrera": ["C", "Arrancones"], "recompensa": ["$", "Se busca"]}
const SN := {"casa": ["H", "Casa"], "ropa": ["V", "Ropa Chelita"], "armeria": ["A", "Armería La Ceiba"], "taller": ["T", "Taller El Güero"], "clinica": ["+", "Clínica Santa Rosa"]}

func blips() -> Array:
	var o: Array = []
	if active == "":
		for k in shops(): o.append({"p": shops()[k], "c": Color("cfd8dc"), "s": SN[k][0]})
		for k in jobs(): o.append({"p": jobs()[k], "c": Color("7cc4ff"), "s": JN[k][0]})
	for f in hot: if is_instance_valid(f) and !f.dead: o.append({"p": f.global_position, "c": Color("ff4a3d"), "s": "", "edge": true})
	if active != "" and target_pos != null: o.append({"p": target_pos, "c": Hud.ORO, "s": "", "edge": true})
	if waypoint != null: o.append({"p": waypoint, "c": Color("d59bff"), "s": "", "edge": true})
	return o
func gps():
	if active != "" and target_pos != null: return target_pos
	if waypoint != null: return waypoint
	return null

func begin():
	retry = Game.data.mission > 0
	if Game.data.mission == 0 and !Game.data.has("intro"):
		Game.data.intro = 1; run += 1; var r := run
		var P: Player = Game.player; P.frozen = true; in_scene = true; var c: Vector3 = P.global_position; var f := -P.rig.global_basis.z
		Game.cam.play_shot(c + f * 3.4 + Vector3(0, 1.9, 1.2), c + f * 2.0 + Vector3(0, 1.6, .6), c + Vector3(0, 1.3, 0), c + Vector3(0, 1.5, 0), 6.0, 45)
		await _line("intro", 0); _end_scene()
		if r != run: return
		call_t = .1
func tip(t: String, d := 7.0): Game.hud.pad.tip = t; Game.hud.pad.tip_t = d
func libre() -> bool: return Game.data.get("libre", false) or Game.data.mission >= TOTAL
func play_next(): Game.data.libre = false; call_t = .2; retry = false

func _physics_process(dt: float):
	var P: Player = Game.player
	if P == null or !Game.started: return
	hint = ""; spot = ""
	_companion(dt)
	if waypoint != null and P.global_position.distance_to(waypoint) < 14: waypoint = null
	marker.visible = false
	if Engine.get_physics_frames() % 60 == 0 and !P.dead: trail.append(P.global_position); if trail.size() > 7: trail.pop_front()
	if active != "":
		if target_pos != null and !in_scene and hot.is_empty(): _mark(target_pos)
		return
	if P.dead or in_scene or Game.main and Game.main.busy: return
	step = ""
	if !libre():
		if Game.police.stars > 0: obj("Pierde a la policía para seguir"); return
		call_t -= dt
		if call_t > 1: obj(("Reintentando en %d" if retry else "Siguiente misión en %d") % int(call_t))
		else: start_story(Game.data.mission); return
	else:
		obj(""); amb_t -= dt
		if amb_t < 0 and Game.police.stars == 0 and P.global_position.z > -430: amb_t = randf_range(70, 110); _ambush()
	var best := 9.0
	var S := {}
	for k in shops(): S["s:" + k] = shops()[k]
	for k in jobs(): S["j:" + k] = jobs()[k]
	for k in S:
		var p: Vector3 = S[k]; var d := Vector2(p.x - P.global_position.x, p.z - P.global_position.z).length()
		if d < 45 and d < best * 5: if !marker.visible or d < best: _mark(p)
		if d < (3.0 if !P.vehicle else 6.0) and d < best: best = d; spot = k
	beam.visible = false
	if spot != "":
		if spot.begins_with("s:"): hint = SN[spot.substr(2)][1]
		else: hint = JN[spot.substr(2)][1]
		if Game.police.stars > 0 and spot != "s:ropa": hint = "Primero pierde a la policía"; spot = ""
## camioneta de narcos que te cae en modo libre
func _ambush():
	for f in foes.duplicate():
		if !is_instance_valid(f) or f.dead: foes.erase(f)
	if foes.size() > 2: return
	Game.hud.big("¡TE CAYERON!", Color("ff5a4f"), "Los narcos del Cañón te encontraron"); Sfx.play("alerta", -4)
	_hunters(1, ["pistola", "sub"], .35); hot = foes.duplicate()
func _mark(p: Vector3):
	marker.visible = true; beam.visible = true; var y := p.y
	marker.global_position = Vector3(p.x, y + .8, p.z)
func interact() -> bool:
	if active != "" or spot == "": return false
	var P: Player = Game.player
	if spot.begins_with("s:"):
		var k := spot.substr(2)
		if P.vehicle and k != "taller": return false
		Game.hud.shop(k); return true
	start_job(spot.substr(2)); return true

## ---------- CICLO ----------
func start_story(i: int):
	_clean(); run += 1; var r := run; active = "m%d" % (i + 1); target_pos = null; waypoint = null
	refill(); ck = Game.player.global_position if ck == null or !retry else ck
	Game.hud.big(TITLES[i].to_upper(), Hud.ORO, "Misión %d de %d" % [i + 1, TOTAL]); Sfx.play("mision", -4)
	if !retry: _call("m%d_tel" % (i + 1))
	retry = false
	var ok = await call(active, r)
	if r != run: return
	if ok:
		_clean(); Game.data.mission = i + 1; Game.data.respect += 10; Game.money(REWARD[i], TITLES[i]); ck = null
		Game.hud.big("MISIÓN CUMPLIDA", Color("9fe0a0"), "+$%d" % REWARD[i]); Sfx.play("exito", -2); call_t = 10.0
		Game.player.store_state(); Game.save_game()
		if i == TOTAL - 1: _ending()
## armas, balas, chaleco y vida listos para pelear
func refill():
	var P: Player = Game.player
	for w in Weapons.ORDER:
		if w != "punos" and P.mag.has(w): P.mag[w] = Weapons.T[w].mag; P.ammo[w] = maxi(P.ammo.get(w, 0), Weapons.T[w].mag * 4)
	P.armor = maxf(P.armor, 60); P.hp = P.max_hp
	if P.weapon == "punos" and P.mag.size() > 0 and !P.vehicle: P.equip("sub" if P.mag.has("sub") else P.mag.keys()[0])
func start_job(k: String):
	_clean(); run += 1; var r := run; active = k; target_pos = null; waypoint = null
	Game.hud.big(JN[k][1].to_upper(), Color("7cc4ff")); Sfx.play("mision", -6)
	var n = await call("job_" + k, r)
	if r != run: return
	_clean(); Game.data.side += 1
	if n is int and n > 0: Game.money(n, JN[k][1]); Game.hud.big("TRABAJO HECHO", Color("9fe0a0"), "+$%d" % n); Sfx.play("exito", -4)
	Game.player.store_state(); Game.save_game()
func fail(why: String):
	if active == "": return
	run += 1; var story := active.length() < 4; _clean(); if in_scene: _end_scene()
	if story: retry = true; call_t = 5.0
	if why != "": Game.hud.big("MISIÓN FALLIDA", Color("ff5a4f"), why); Sfx.play("muerte", -6)
func _clean():
	active = ""; target_pos = null; var h := Game.hud.pad as Pad; h.obj = ""; h.timer = -1; h.bar = -1; h.tip_t = 0
	for f in foes: if is_instance_valid(f) and !f.dead: f.queue_free()
	foes.clear(); hot = []; step = ""; ride = null; companion = null
	for c in cast.values(): if is_instance_valid(c) and !(c is Player): _later(c)
	cast.clear()
	for p in props_: if is_instance_valid(p): _later(p)
	props_.clear(); Cover.extra.clear()
	for v in keep: if is_instance_valid(v) and v.is_inside_tree(): v.owner_mission = false; v.remove_meta("locked"); if v not in Game.traffic.loose and v not in Game.traffic.cars: Game.traffic.loose.append(v)
	keep.clear()
func _later(n: Node): get_tree().create_timer(14).timeout.connect(func(): if is_instance_valid(n) and !(n is Soldier and n.vehicle): n.queue_free())
func abandon(): fail("Modo libre activado"); Game.data.libre = true
func on_kill(_s, _w): pass
func on_enter(_v): pass
func on_exit(_v): pass
func picked(m: Node): m.set_meta("got", 1); got += 1
var got := 0

## ---------- AYUDANTES ----------
func obj(t: String): Game.hud.pad.obj = t
func frame(): await get_tree().physics_frame
func wait(s: float, r: int) -> bool:
	var t := 0.0
	while t < s:
		await frame()
		if r != run: return false
		t += get_physics_process_delta_time()
	return true
## ir a un punto; car = vehiculo obligatorio; cond = Callable de fallo que devuelve texto
func go(p: Vector3, t: String, r: int, rad := 4.0, car: Vehicle = null, cond := Callable()) -> bool:
	target_pos = p; obj(t)
	while true:
		await frame()
		if r != run: return false
		if cond.is_valid():
			var e: String = cond.call()
			if e != "": fail(e); return false
		var P: Player = Game.player
		if car and (!is_instance_valid(car) or car.dead): fail("El vehículo quedó destruido"); return false
		if car and P.vehicle != car: target_pos = car.global_position; obj("Sube al vehículo"); continue
		target_pos = p; obj(t)
		var d := Vector2(P.global_position.x - p.x, P.global_position.z - p.z).length()
		if d < (rad if !P.vehicle else maxf(rad, 6.5)) and absf(P.global_position.y - p.y) < 6:
			if P.vehicle and P.vehicle.linear_velocity.length() > 5: continue
			break
	target_pos = null; obj("")
	return true
func near(p: Vector3, t: String, r: int, rad := 70.0) -> bool:
	target_pos = p; obj(t)
	while Game.player.global_position.distance_to(p) > rad or !_loaded(p):
		await frame()
		if r != run: return false
	return true
func _loaded(p: Vector3) -> bool:
	if absf(p.z) > 440: return true
	for k in Game.world.blocks: if CityData.block(k.x, k.y).grow(12).has_point(Vector2(p.x, p.z)): return true
	return false
func ground(p: Vector3) -> Vector3:
	var h := Combat.ray(p + Vector3(0, 60, 0), p - Vector3(0, 20, 0), 1)
	if h and h.position.y < p.y + 2.5: return h.position + Vector3(0, .05, 0)
	h = Combat.ray(p + Vector3(0, 1.8, 0), p - Vector3(0, 20, 0), 1)
	return h.position + Vector3(0, .05, 0) if h else p
func free_spot(c: Vector3, rad: float) -> Vector3:
	var map := get_world_3d().navigation_map
	for k in 24:
		var p := c + Vector3(randf_range(-rad, rad), 0, randf_range(-rad, rad)); p = ground(p)
		if absf(p.z) < 440:
			var q := NavigationServer3D.map_get_closest_point(map, p); if q != Vector3.ZERO and q.distance_to(p) < 4: p = q + Vector3(0, .1, 0)
		if absf(p.y - c.y) > 2.5: continue
		var s := PhysicsShapeQueryParameters3D.new(); var cs := CapsuleShape3D.new(); cs.radius = .35; cs.height = 1.6; s.shape = cs; s.transform = Transform3D(Basis(), p + Vector3(0, .98, 0)); s.collision_mask = 15
		if get_world_3d().direct_space_state.intersect_shape(s, 1).is_empty(): return p
	return ground(c)
func gang(c: Vector3, n: int, ws: Array, sk := .45, rad := 9.0, alertd := false) -> Array:
	var o: Array = []; var sq := 100 + run * 10 + randi() % 9
	for i in n:
		var s := Soldier.make(["en1", "en2", "en3", "en4"][randi() % 4], "banda", ws[i % ws.size()], sq, sk); s.position = free_spot(c, rad); s.facing = randf() * TAU
		add_child(s); s.idle_anim = ["Idle_Loop", "Idle_FoldArms_Loop", "Idle_Talking_Loop"][randi() % 3] if s.weapon in ["pistola", "punos"] else "Idle_Loop"
		if randf() < .4 and !alertd: s.patrol = [s.position, free_spot(c, rad)]
		if alertd: s.alert(Game.player)
		o.append(s); foes.append(s)
	return o
func alive(a: Array) -> int:
	var n := 0; for s in a: if is_instance_valid(s) and !s.dead: n += 1
	return n
func kill(a: Array, t: String, r: int, cond := Callable()) -> bool:
	hot = a; target_pos = null
	while alive(a) > 0:
		obj("%s · quedan %d" % [t, alive(a)]); await frame()
		if r != run: return false
		for s in a: # nadie se queda perdido lejos
			if is_instance_valid(s) and !s.dead and !s.vehicle and s.global_position.distance_to(Game.player.global_position) > 95 and Engine.get_physics_frames() % 120 == 0: s.global_position = lejos(Game.player.global_position, 28, 40) if Game.player.global_position.distance_to(s.post) < 120 else s.global_position; s.alert(Game.player)
		if cond.is_valid():
			var e: String = cond.call()
			if e != "": fail(e); return false
	hot = []; obj(""); return true
func car(kind: String, p: Vector3, yaw: float, col := "") -> Vehicle:
	for v in Game.traffic.vehicles_near(p, 5.5):
		if v.driver != Game.player and !v.owner_mission: Game.traffic.claim(v); Game.traffic.recycle(v)
	var v: Vehicle = Game.traffic.spawn(kind, ground(p) + Vector3(0, .06, 0), yaw, col); v.owner_mission = true; keep.append(v); return v
func npc(name_: String, ch: String, p: Vector3, face_to: Vector3, clip := "Idle_Loop") -> Ped:
	var n: Ped = Game.crowd.make(ch); n.pinned = true; p = ground(p); var d := face_to - p
	n.start_idle(p, atan2(-d.x, -d.z), clip); n.rig.rotation.y = n.facing; n.reset_physics_interpolation(); cast[name_] = n; props_.append(n); return n
func ally(name_: String, ch: String, p: Vector3, w: String, sk := .6) -> Soldier:
	var s := Soldier.make(ch, "aliado", w, 50, sk); s.position = ground(p); s.max_hp = 300; s.hp = 300; s.drop_gun = false; add_child(s); cast[name_] = s; props_.append(s); return s
func put(prop_: String, p: Vector3, yaw: float, half: Vector3):
	p = ground(p); var b := StaticBody3D.new(); b.collision_layer = 1; var m := MeshInstance3D.new(); m.mesh = Game.world.get_prop(prop_); b.add_child(m); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = half * 2; c.shape = s; c.position.y = half.y; b.add_child(c); b.position = p; b.rotation.y = yaw; add_child(b); props_.append(b)
	Cover.extra.append([p, half, yaw])
func timer(s: float): Game.hud.pad.timer = s
func tick_timer() -> String:
	var h: Pad = Game.hud.pad
	h.timer = maxf(0, h.timer - get_physics_process_delta_time()); return "Se acabó el tiempo" if h.timer <= 0 else ""

## ---------- DIALOGO ----------
const WHO := {"tacho": "Tacho", "guero": "El Güero", "chelo": "Doña Chelo", "chuy": "Chuy", "zanate": "La Zanate", "nayeli": "Nayeli", "barrera": "Comandante Barrera", "jaguar": "El Jaguar", "matón": "Cobrador", "cliente": "Pasajera"}
func _line(key: String, i: int):
	var L: Array = D[key][i]; var h: Pad = Game.hud.pad; h.sub_who = WHO.get(L[0], L[0]); h.sub = L[1]
	var f := "res://sfx/v/%s_%d.ogg" % [key, i]; var d = 1.4 + L[1].length() * .058
	if ResourceLoader.exists(f): vo.stream = load(f); vo.play(); d = vo.stream.get_length() + .35
	if fast: d = .05
	h.sub_t = d + .1; var t := 0.0; Ctl.tap("skip")
	while t < d:
		await frame(); t += get_physics_process_delta_time() / Engine.time_scale
		if in_scene and t > .25 and Ctl.tap("skip"): vo.stop(); break
func _call(key: String):
	Sfx.play("telefono", -6)
	await get_tree().create_timer(.1 if fast else 1.3).timeout
	var r := run
	for i in D[key].size():
		if Game.player.dead or in_scene: break
		await _line(key, i)
	Game.hud.pad.sub_t = 0
func say(key: String, r: int) -> bool:
	for i in D[key].size():
		await _line(key, i)
		if r != run: return false
	return true
## escena con plano y contraplano
func scene(key: String, r: int, turn := true) -> bool:
	in_scene = true; var P: Player = Game.player; P.frozen = true; cast["tacho"] = P
	var who := {}; for L in D[key]: who[L[0]] = 1
	var other = null; for w in who: if w != "tacho" and cast.has(w): other = cast[w]
	if other and turn and !P.vehicle: var d: Vector3 = other.global_position - P.global_position; P.facing = atan2(-d.x, -d.z); P.rig.rotation.y = P.facing
	if other is Ped: var d: Vector3 = P.global_position - other.global_position; other.facing = atan2(-d.x, -d.z); other.rig.rotation.y = other.facing
	for i in D[key].size():
		var sp = cast.get(D[key][i][0]); if sp == null or !is_instance_valid(sp): sp = other if other else P
		var li = P if sp != P else (other if other else null); _shot(sp, li, i)
		if sp is Ped: sp.clip = "Idle_Talking_Loop"
		elif sp == P and !P.vehicle and P.rig.cur != "Idle_Talking_Loop": P.talk = true
		await _line(key, i)
		if sp is Ped: sp.clip = "Idle_Loop"
		P.talk = false
		if r != run: _end_scene(); return false
	_end_scene(); return true
func _shot(s: Node3D, l, i: int):
	var h := Vector3(0, 1.5, 0); var sp: Vector3 = s.global_position + h; if s is Actor and s.vehicle: sp = s.vehicle.global_position + Vector3(0, 1.2, 0)
	var dir: Vector3 = (l.global_position + h - sp) if l else -s.global_basis.z * 2
	dir.y = 0; dir = dir.normalized() if dir.length() > .1 else Vector3.BACK
	for a in [.5, -.5, .9, -.9, 1.5, -1.5]:
		for d in [1.9, 1.3]:
			var c = sp + dir.rotated(Vector3.UP, a) * d + Vector3(0, .08, 0)
			if Combat.ray(sp, c, 3, [] if !(s is Actor and s.vehicle) else [s.vehicle.get_rid()]).is_empty():
				Game.cam.play_shot(c, c + dir.rotated(Vector3.UP, a + 1.5) * .22, sp, sp, 6.0, 38.0 if i % 2 == 0 else 42.0); return
	Game.cam.play_shot(sp + dir * 2.4 + Vector3(0, .8, 0), sp + dir * 2.2 + Vector3(0, .7, 0), sp, sp, 6, 45)
func _end_scene():
	in_scene = false; Game.cam.end_cine(); Game.player.frozen = false; Game.hud.pad.sub_t = 0; Ctl.just.clear()

func _companion(_dt: float):
	if companion == null or !is_instance_valid(companion) or companion.dead: return
	var P: Player = Game.player; var c := companion
	if P.vehicle and !c.vehicle:
		c.follow = null
		if c.global_position.distance_to(P.global_position) < 6 and P.enter.is_empty() and P.vehicle.linear_velocity.length() < 6 and P.vehicle.kind != "moto": c.board(P.vehicle, true); P.vehicle.remove_meta("crew")
		else: c.follow = P
	elif !P.vehicle and c.vehicle and P.enter.is_empty(): c.leave_car(); c.follow = P
	elif !P.vehicle: c.follow = P

## ---------- CAMPANA: ve a un lugar, pelea, listo ----------
func paso(i: int, n: int): step = "MISIÓN %s · PASO %d DE %d" % [active.substr(1), i, n]
func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
## deja un auto listo a la vista si el lugar esta lejos
func _ride(p: Vector3):
	var P: Player = Game.player; var f := P.global_position
	if P.vehicle or flat(f, p) < 120: return
	if is_instance_valid(ride) and !ride.dead and ride.driver == null and flat(ride.global_position, f) < 45: return
	var best := Vector3.INF; var bs := 1e9; var yaw := 0.0; var n0: Vector2i = Game.traffic.near_node(f)
	if f.z < -430: best = ground(f + Vector3(4, 0, -5)); yaw = PI
	else:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for d in Traffic.DIRS:
					var n := n0 + Vector2i(dx, dy)
					if !Traffic.inb(n) or !Traffic.inb(n + d): continue
					for t in range(2, 9):
						var q := Traffic.lane_a(n, d, 0).lerp(Traffic.lane_b(n, d, 0), t * .1); var s := absf(flat(q, f) - 7.5)
						if s < bs: bs = s; best = q; yaw = atan2(-float(d.x), -float(d.y))
	if best == Vector3.INF: return
	ride = car("suv", best, yaw, "1864ab")
## ve a un lugar; devuelve true al llegar. alto = hay que detenerse
func ve(p: Vector3, lugar: String, r: int, rad := 30.0, cond := Callable()) -> bool:
	hot = []; _ride(p)
	while true:
		await frame()
		if r != run: return false
		if cond.is_valid():
			var e: String = cond.call()
			if e != "": fail(e); return false
		var P: Player = Game.player; var d := flat(P.global_position, p)
		var usa: bool = !P.vehicle and is_instance_valid(ride) and !ride.dead and d > 90 and flat(ride.global_position, P.global_position) < 60
		target_pos = ride.global_position if usa else p
		obj("Sube al auto azul" if usa else ("Ve a " + lugar).replace(" a el ", " al "))
		if d < rad and absf(P.global_position.y - p.y) < 9 and _loaded(p): break
	target_pos = null; obj("")
	if trail.size() > 0: ck = trail[0]
	return true
## ve a un lugar donde los narcos ya te esperan y te atacan al llegar
func asalto(p: Vector3, lugar: String, r: int, n: int, ws: Array, sk: float, rad: float, pasos: Array, que := "Elimina a los narcos") -> bool:
	paso(pasos[0], pasos[1])
	if !await ve(p, lugar, r, 62): return false
	var g := gang(p, n, ws, sk, rad, true)
	paso(pasos[0] + 1, pasos[1]); Sfx.play("alerta", -4)
	return await kill(g, que, r)
func lejos(c: Vector3, a: float, b: float) -> Vector3: # punto libre a cierta distancia
	for k in 30:
		var w := randf() * TAU; var q := free_spot(c + Vector3(cos(w), 0, sin(w)) * randf_range(a, b), 2)
		if flat(q, c) > a * .8 and absf(q.y - c.y) < 2.5: return q
	return free_spot(c, b)

func m1(r: int):
	paso(1, 2); tip("Toca la mira para apuntar y el botón grande para disparar. Toca CUBRIRSE junto a un auto o muro.", 9)
	var P: Player = Game.player; var g: Array = []
	for k in 4:
		var s: Soldier = gang(lejos(P.global_position, 16, 24), 1, ["pistola"], .25, .6, true)[0]; s.squad = 77; s.max_hp = 70; s.hp = 70; g.append(s)
	var dd: Vector3 = g[0].global_position - P.global_position; Game.cam.yaw = atan2(-dd.x, -dd.z); Game.cam.pit = -.08; P.facing = Game.cam.yaw
	if !await kill(g, "Elimina a los narcos", r): return false
	paso(2, 2); var t: Vector3 = CityData.POI.taller; _hunters(1, ["pistola"], .25)
	if !await ve(t, "el taller del Güero", r, 9): return false
	npc("guero", "m3", t + Vector3(2.2, 0, -2), t); _call("m1_fin"); return true
func m2(r: int):
	var c := mid(1, 1, "n")
	if !await asalto(c, "el Mercado del Centro", r, 5, ["pistola", "pistola", "sub"], .3, 11, [1, 2]): return false
	npc("chelo", "f2", c, Game.player.global_position); _call("m2_fin"); return true
func m3(r: int):
	var c := mid(5, 3, "c")
	if !await asalto(c, "las Bodegas de Oriente", r, 6, ["pistola", "sub"], .32, 13, [1, 3]): return false
	paso(3, 3); if !await recoge(free_spot(c, 6), "la caja", r): return false
	_call("m3_fin"); return true
func recoge(p: Vector3, que: String, r: int) -> bool:
	got = 0; Game.crowd.drop("paquete", p, 1, true)
	while got == 0:
		target_pos = p; obj(("Baja del vehículo y recoge " if Game.player.vehicle else "Recoge ") + que); await frame()
		if r != run: return false
	target_pos = null; obj(""); return true
func m4(r: int):
	var p := mid(6, -1, "s", 12.0); paso(1, 4)
	if !await ve(p, "Plaza Américas", r, 62): return false
	var v := car("sport", p, PI, "e2a51c"); var g := gang(p + Vector3(0, 0, -4), 4, ["pistola", "sub"], .35, 10, true)
	paso(2, 4); Sfx.play("alerta", -4)
	if !await kill(g, "Elimina a los narcos", r): return false
	paso(3, 4)
	while Game.player.vehicle != v:
		target_pos = v.global_position; obj("Súbete al auto amarillo"); await frame()
		if r != run: return false
		if v.dead: v = car("sport", p, PI, "e2a51c")
	_call("m4_robo"); Game.police.set_stars(2); paso(4, 4); target_pos = null
	tip("Aléjate de las patrullas hasta que se apaguen las estrellas.", 7)
	while Game.police.stars > 0:
		obj("Escapa de la policía"); await frame()
		if r != run: return false
	_call("m4_fin"); return true
func m5(r: int):
	var c := mid(0, 0, "s", -2.4); paso(1, 2)
	if !await ve(c, "la Catedral", r, 45): return false
	paso(2, 2); var hs := _hunters(2, ["sub", "pistola"], .35); var crew := foes.duplicate(); Game.hud.big("¡TE CAYERON!", Color("ff5a4f"), "Dispárales a las camionetas"); Sfx.play("alerta", -4)
	hot = crew
	while alive(crew) > 0:
		obj("Elimina a los de las camionetas (%d)" % alive(crew)); await frame()
		if r != run: return false
		for h in hs: if is_instance_valid(h) and h.dead: for s in crew: if is_instance_valid(s) and !s.dead and s.vehicle == h: s.take_damage(999, Game.player, s.global_position, Vector3.UP)
	_call("m5_fin"); return true
func m6(r: int):
	var p := mid(-5, -1, "s", 9.0); paso(1, 3)
	if !await ve(p, "el Parque de la Marimba", r, 60): return false
	var n := ally("nayeli", "f1", p, "punos"); n.hp = 9999; n.max_hp = 9999; n.idle_anim = "Idle_FoldArms_Loop"
	paso(2, 3); Sfx.play("alerta", -4); var g: Array = []
	for k in 6: g += gang(lejos(p, 14, 24), 1, [["pistola", "sub", "escopeta"][k % 3]], .35, .6, true)
	for s in g: s.squad = 88
	if !await kill(g, "Protege a Nayeli: elimina narcos", r): return false
	paso(3, 3); if !await recoge(ground(n.global_position + Vector3(1.4, 0, 1.0)), "la libreta", r): return false
	_call("m6_fin"); return true
func m7(r: int):
	var p := mid(-7, 0, "n"); paso(1, 3)
	if !await ve(p, "Plaza Kristal", r, 62): return false
	var n := ally("nayeli", "f1", p + Vector3(2, 0, .5), "punos"); n.hp = 9999; n.max_hp = 9999
	var g := gang(p, 4, ["pistola", "sub"], .38, 12, true); paso(2, 3); Sfx.play("alerta", -4)
	if !await kill(g, "Elimina a los narcos", r): return false
	paso(3, 3); companion = n
	if !Game.player.vehicle: ride = car("suv", mid(-7, 0, "n", -2.4) + Vector3(-7, 0, 0), -PI / 2, "1864ab")
	while !(Game.player.vehicle and n.vehicle):
		target_pos = ride.global_position if is_instance_valid(ride) and !ride.dead and !Game.player.vehicle else null
		obj("Espera a que suba Nayeli" if Game.player.vehicle else "Sube al auto azul"); await frame()
		if r != run: return false
	say("m7_sube", r); timer(120); _hunters(2, ["sub", "pistola"], .35)
	if !await ve(CityData.POI.clinica + Vector3(0, 0, 4), "la Clínica Santa Rosa", r, 10, tick_timer): return false
	timer(-1); companion = null; if n.vehicle: n.leave_car()
	_call("m7_fin"); return true
## autos perseguidores con dos pistoleros
func _hunters(k: int, ws: Array, sk: float) -> Array:
	var o: Array = []; var P: Player = Game.player; var f := P.global_position
	for i in k:
		var best := f; var bs := 1e9
		for t in 30:
			var n: Vector2i = Game.traffic.near_node(f) + Vector2i(randi_range(-1, 1), randi_range(-1, 1)); var d: Vector2i = Traffic.DIRS[randi() % 4]
			if !Traffic.inb(n) or !Traffic.inb(n + d): continue
			var p := Traffic.lane_a(n, d, 0).lerp(Traffic.lane_b(n, d, 0), randf_range(.2, .8)); var s := absf(p.distance_to(f) - 62) + (60 if Game.cam.is_position_in_frustum(p) else 0)
			for e in o: if e.global_position.distance_to(p) < 9: s += 100
			if s < bs: bs = s; best = p
		var v := car("suv", best, (f - best).signed_angle_to(Vector3.FORWARD, Vector3.DOWN), "15171a"); v.hp = 90
		v.ai = {"t": "chase", "target": P, "speed": 24.0, "stopd": 7.0, "path": []}; v.driver = v; Game.traffic.loose.erase(v); Game.traffic.cars.append(v); v.to_phys(); o.append(v)
		for q in 2:
			var s := Soldier.make(["en1", "en2", "en3"][randi() % 3], "banda", ws[q % ws.size()], 300 + run * 4 + i, sk); add_child(s); s.board(v, q == 1); s.alert(P); foes.append(s)
	return o
func m8(r: int):
	var c := mid(3, -4, "c"); paso(1, 2)
	if !await ve(c, "la Obra Negra", r, 62): return false
	var P: Player = Game.player
	if !P.mag.has("largo"): P.give("largo", 25); Game.say("Nueva arma: Rifle Sumidero", Hud.ORO)
	ally("chuy", "m1", free_spot(P.global_position, 4), "sub", .5).follow = P
	var g := gang(c, 7, ["rifle", "sub", "pistola", "escopeta"], .4, 15, true)
	for k in 2:
		var s := Soldier.make("en2", "banda", "rifle", g[0].squad, .4); s.position = Vector3(c.x + (-9 if k == 0 else 9), 3.6, c.z + 9); s.hold = true; s.facing = PI; add_child(s); s.alert(P); foes.append(s); g.append(s)
	paso(2, 2); Sfx.play("alerta", -4)
	if !await kill(g, "Elimina a los narcos", r): return false
	_call("m8_fin"); return true
func m9(r: int):
	var p := Traffic.lane_a(Vector2i(-3, 0), Vector2i(1, 0), 0) + Vector3(26, .05, 0); paso(1, 3)
	if !await ve(p, "el torton de las armas", r, 62): return false
	var v := car("truck", p, -PI / 2, "495057"); v.set_meta("locked", 1)
	var g := gang(mid(-3, 0, "n", 2.0) if absf(mid(-3, 0, "n").x - p.x) < 50 else p, 6, ["rifle", "sub", "pistola"], .42, 13, true); paso(2, 3); Sfx.play("alerta", -4)
	if !await kill(g, "Elimina a la escolta", r): return false
	paso(3, 3); var h0: float = v.hp
	while is_instance_valid(v) and !v.dead:
		target_pos = v.global_position; obj("Dispárale al torton hasta que explote"); Game.hud.pad.bar = clampf(v.hp / h0, 0, 1); Game.hud.pad.bar_name = "Torton"; await frame()
		if r != run: return false
	Game.hud.pad.bar = -1; target_pos = null; _call("m9_fin"); return true
func m10(r: int):
	var p := mid(-1, -1, "s"); paso(1, 2)
	if !await ve(p, "el Palacio de Gobierno", r, 45): return false
	npc("barrera", "pol1", p + Vector3(-2.4, 0, -.8), p); npc("x", "pol2", p + Vector3(-4, 0, .2), p)
	if !await ve(p, "el comandante Barrera", r, 7): return false
	if Game.player.vehicle: Game.player.exit_vehicle(); if !await wait(.5, r): return false
	if !await scene("m10_barrera", r): return false
	for k in ["barrera", "x"]: if is_instance_valid(cast.get(k)): cast[k].queue_free()
	cast.clear(); ride = car("sedan", mid(-1, -1, "s", -2.6) + Vector3(9, 0, 0), -PI / 2, "1864ab"); Game.police.set_stars(3); paso(2, 2)
	tip("Súbete a un auto y aléjate hasta que se apaguen las estrellas.")
	while Game.police.stars > 0:
		obj("Escapa de la policía" if Game.player.vehicle else ("Sube al auto azul y escapa" if is_instance_valid(ride) and !ride.dead and flat(ride.global_position, Game.player.global_position) < 60 else "Toma cualquier auto y escapa"))
		target_pos = ride.global_position if !Game.player.vehicle and is_instance_valid(ride) and !ride.dead and flat(ride.global_position, Game.player.global_position) < 60 else null
		await frame()
		if r != run: return false
	_call("m10_fin"); return true
func m11(r: int):
	var P: Player = Game.player; if !P.mag.has("rifle"): P.give("rifle", 120); Game.say("Nueva arma: Rifle Ceiba", Hud.ORO)
	var z1 := -560.0; var a := Vector3(CityData.path_x(z1), 0, z1); a.y = CityData.height(a.x, z1); paso(1, 3)
	if !await ve(a, "el camino al Mirador", r, 62): return false
	for k in 2: car("pickup", a + Vector3(-3.4 + k * 6.8, 0, 0), PI / 2 + .3 * k, "22252a")
	for k in 4: put("concrete_road_barrier", a + Vector3(-5 + k * 3.3, 0, 13 + (k % 2) * 4), 0, Vector3(.76, .42, .24))
	ally("chuy", "m1", ground(P.global_position + Vector3(2.5, 0, 2)), "rifle", .6).follow = P
	var g := gang(a + Vector3(0, 0, -5), 5, ["rifle", "sub", "pistola"], .42, 5, true); paso(2, 3); Sfx.play("alerta", -4); say("m11_mitad", r)
	if !await kill(g, "Elimina a los del bloqueo", r): return false
	Game.crowd.drop("vida", a + Vector3(2, 0, 4), 60, true); Game.crowd.drop("chaleco", a + Vector3(-2, 0, 4), 50, true)
	var z2 := -640.0; var b := Vector3(CityData.path_x(z2), 0, z2); b.y = CityData.height(b.x, z2); paso(3, 3)
	for k in 4: put("wooden_crate_01" if k % 2 else "concrete_road_barrier", b + Vector3(-5 + k * 2.6, 0, 10 - (k % 3) * 6), .2 * k, Vector3(.55, .45, .4) if k % 2 else Vector3(.76, .42, .24))
	var g2 := gang(b + Vector3(0, 0, -6), 5, ["rifle", "sub", "escopeta"], .45, 5, true)
	if !await kill(g2, "Elimina a los que suben", r): return false
	_call("m11_fin"); return true
func m12(r: int):
	var c := Vector3(CityData.path_x(-735), 0, -735); c.y = CityData.height(c.x, c.z); var P: Player = Game.player; paso(1, 2)
	if !P.mag.has("rifle"): P.give("rifle", 120)
	if !await ve(c + Vector3(0, 0, 30), "el Mirador", r, 9): return false
	if P.vehicle: P.exit_vehicle()
	P.armor = maxf(P.armor, 50)
	for k in 12: var a := TAU * k / 12.0; put(["concrete_road_barrier", "wooden_crate_01", "planter_box_01"][k % 3], c + Vector3(cos(a) * (9 + (k % 3) * 5), 0, sin(a) * (8 + (k % 2) * 7)), a + PI / 2, [Vector3(.76, .42, .24), Vector3(.55, .45, .4), Vector3(.6, .42, .4)][k % 3])
	car("suv", c + Vector3(-9, 0, -12), .6, "15171a"); car("pickup", c + Vector3(10, 0, -10), -.7, "15171a")
	var j := npc("jaguar", "boss", c + Vector3(0, 0, 24), P.global_position)
	if !await scene("m12_jaguar", r): return false
	j.queue_free(); cast.erase("jaguar")
	var b := Soldier.make("boss", "banda", "rifle", 900, .7); b.position = ground(c + Vector3(0, 0, -6)); b.max_hp = 420; b.hp = 420; b.armor = 120; add_child(b); foes.append(b); b.alert(P)
	var g := gang(c, 6, ["rifle", "sub", "escopeta"], .5, 13, true); for s in g: s.squad = 900
	var phase := 0; paso(2, 2); hot = [b] + g
	while !b.dead:
		await frame()
		if r != run: return false
		Game.hud.pad.bar = b.hp / b.max_hp; Game.hud.pad.bar_name = "El Jaguar"; obj("Acaba con el Jaguar")
		if phase == 0 and b.hp < 230: phase = 1; say("m12_fase", r); g += gang(c + Vector3(0, 0, -16), 4, ["rifle", "sub"], .5, 6, true); hot = [b] + g; Game.crowd.drop("vida", c + Vector3(0, 0, 18), 70, true)
	Game.hud.pad.bar = -1
	return await kill(g, "No dejes a ninguno", r)
func _ending():
	run += 1; var r := run; in_scene = true; Game.player.frozen = true; var P: Player = Game.player; var c := P.global_position
	Game.cam.play_shot(c + Vector3(3, 2, -4), c + Vector3(1, 7, -14), c + Vector3(0, 1.4, 0), c + Vector3(0, -6, 140), 15, 50); Game.world.hour = 17.6; Game.world.sky_t = 0
	await say("m12_fin", r)
	Game.hud.big("TUCHTA", Hud.ORO, "La ciudad sigue abierta. Gracias por jugar."); await wait(4.5, r); _end_scene()

func _race(r: int, ns: Array, fin: String, sp: float) -> bool:
	var a := Traffic.npos(ns[0]); var b := Traffic.npos(ns[1]); var d := (b - a).normalized(); var rt := Vector3(-d.z, 0, d.x); var yaw := atan2(-d.x, -d.z)
	var cps: Array = []; for k in range(1, ns.size()): cps.append(Traffic.npos(ns[k]))
	Game.traffic.density = .45
	var o := a + d * 14; var my := car("sport", o - rt * 2.0 - d * 7, yaw, "1864ab"); var riv: Array = []; var kinds := ["sport", "hatch", "sedan"]
	for i in 3:
		var v := car(kinds[i], o + rt * (2.0 if i % 2 == 0 else -2.0) - d * (7.0 * int(i / 2)), yaw); riv.append(v)
	target_pos = my.global_position; obj("Sube al auto azul")
	while Game.player.vehicle != my:
		await frame()
		if r != run: Game.traffic.density = 1; return false
		if my.dead: fail("El vehículo quedó destruido"); Game.traffic.density = 1; return false
		target_pos = my.global_position
	Game.player.frozen = true
	for k in [3, 2, 1]: Game.hud.big(str(k), Color.WHITE); Sfx.play("cuenta", -3); if !await wait(.9 if !fast else .1, r): Game.player.frozen = false; Game.traffic.density = 1; return false
	Game.hud.big("¡ARRE!", Hud.ORO); Sfx.play("cuenta", -1, 1.6); Game.player.frozen = false
	for v in riv: v.ai = {"t": "route", "path": cps.duplicate(), "speed": sp}; v.driver = v; Game.traffic.loose.erase(v); Game.traffic.cars.append(v); v.to_phys(); v.set_meta("npc", 1)
	var i := 0; var ok := true
	while i < cps.size():
		await frame()
		if r != run: Game.traffic.density = 1; return false
		if my.dead: fail("El vehículo quedó destruido"); ok = false; break
		target_pos = cps[i]; var mine: float = i * 1000.0 - my.global_position.distance_to(cps[i]); var pos := 1; var done := 0
		for v in riv:
			if !is_instance_valid(v) or v.dead: continue
			var k: int = cps.size() - v.ai.get("path", []).size(); var s: float = k * 1000.0 - (v.global_position.distance_to(v.ai.path[0]) if v.ai.get("path", []).size() > 0 else 0.0)
			if s > mine: pos += 1
			if k >= cps.size(): done += 1
			else: v.ai.speed = sp + clampf((mine - s) / 60.0, -4.0, 5.0)
		obj("Punto %d/%d · Lugar %d de 4" % [i + 1, cps.size(), pos])
		if done > 0: fail("Te ganaron la carrera"); ok = false; break
		if Vector2(my.global_position.x - cps[i].x, my.global_position.z - cps[i].z).length() < 15: i += 1; Sfx.play("punto", -6)
	Game.traffic.density = 1; target_pos = null
	if !ok: return false
	obj("")
	return await say(fin, r) if fin != "" else true
## ---------- TRABAJOS ----------
func _rnd_spot(far := 180.0) -> Vector3:
	for k in 40:
		var i := randi_range(-6, 5); var j := randi_range(-4, 3); var p := mid(i, j, ["s", "n"][randi() % 2], 1.6)
		var d := p.distance_to(Game.player.global_position); if d > far and d < far * 2.4: return p
	return mid(0, 0, "s")
func job_paquetes(r: int):
	var tot := 0; timer(40)
	for k in 4:
		var p := _rnd_spot(130); Game.hud.pad.timer += 12 + Game.player.global_position.distance_to(p) / 7.0
		if !await go(p, "Entrega %d de 4" % (k + 1), r, 4, null, tick_timer): return 0
		tot += 90 + k * 30; Sfx.play("punto"); Game.say("Entregado", Color("9fe0a0"))
	return tot + int(Game.hud.pad.timer * 2)
func job_taxi(r: int):
	var v = Game.player.vehicle
	if v == null or v.kind != "taxi": v = car("taxi", mid(-2, -1, "s", -2.4) + Vector3(6, 0, 0), -PI / 2)
	var tot := 0
	for k in 3:
		var a := _rnd_spot(90); var n := npc("cliente", ["f2", "f3", "f5", "m5"][k], a, a + Vector3(0, 0, 3), "Idle_TalkingPhone_Loop")
		if !await go(a, "Recoge al pasajero", r, 7, v): return 0
		say("taxi", r); n.queue_free(); if !await wait(.8, r): return 0
		var b := _rnd_spot(190); timer(22 + a.distance_to(b) / 8.0)
		if !await go(b, "Llévalo a su destino", r, 7, v, tick_timer): return 0
		tot += 80 + int(a.distance_to(b) * .4 + Game.hud.pad.timer * 3); timer(-1); say("taxi_ok", r); Sfx.play("caja", -6)
	return tot
func job_carrera(r: int):
	var L: Array = [[Vector2i(3, 0), Vector2i(6, 0), Vector2i(6, 3), Vector2i(2, 3), Vector2i(2, 0), Vector2i(-1, 0)], [Vector2i(3, 0), Vector2i(0, 0), Vector2i(0, -3), Vector2i(4, -3), Vector2i(4, 1), Vector2i(1, 1)], [Vector2i(3, 0), Vector2i(5, 0), Vector2i(5, -3), Vector2i(-2, -3), Vector2i(-2, 0), Vector2i(2, 0)]]
	return 900 if await _race(r, L[randi() % 3], "", 17.0 + minf(3, Game.data.side * .15)) else 0
func job_recompensa(r: int):
	var p: Vector3 = [mid(-6, -3, "c"), mid(4, 1, "c"), mid(-3, -4, "c"), mid(-6, 3, "c"), mid(5, 3, "c")][randi() % 5]
	if !await near(p, "Busca al prófugo", r, 60): return 0
	var n := mini(7, 3 + int(Game.data.side / 2)); var g := gang(p, n, ["pistola", "sub", "escopeta", "rifle"] if Game.data.mission > 5 else ["pistola", "pistola", "sub"], .35 + minf(.3, Game.data.side * .03), 9)
	if !await kill(g, "Captura al prófugo y su gente", r): return 0
	return 250 + n * 130
