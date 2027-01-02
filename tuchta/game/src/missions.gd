class_name Missions extends Node3D
## Campana (12 misiones), trabajos repetibles, dialogos, cinematicas, marcadores y tiendas.
const TOTAL := 12
const TITLES := ["Primer jale", "La cuota", "Plomo en la bodega", "Fierro ajeno", "La Zanate", "Nayeli sabe", "No te pares en los altos", "Obra negra", "El convoy", "Traición en Palacio", "Camino al Mirador", "El Jaguar"]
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
var call_t := 9.0
var called := -1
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
	vo = AudioStreamPlayer.new(); add_child(vo)
static func mid(i: int, j: int, side := "s", ins := 1.5) -> Vector3:
	var r := CityData.block(i, j)
	match side:
		"n": return Vector3(r.get_center().x, .17, r.position.y + ins)
		"e": return Vector3(r.end.x - ins, .17, r.get_center().y)
		"w": return Vector3(r.position.x + ins, .17, r.get_center().y)
		"c": return Vector3(r.get_center().x, .17, r.get_center().y)
	return Vector3(r.get_center().x, .17, r.end.y - ins)
func starts() -> Array:
	return [CityData.POI.taller, mid(1, 1, "n"), mid(5, 3, "w"), mid(6, -1, "s"), mid(0, 0, "s"), mid(-5, -1, "s"), mid(-7, 0, "n"), mid(3, -4, "s"), CityData.POI.taller, mid(-1, -1, "s"), mid(0, -5, "n"), Vector3(CityData.path_x(-640), 0, -640)]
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
		if Game.data.mission < TOTAL and called == Game.data.mission: o.append({"p": starts()[Game.data.mission], "c": Hud.ORO, "s": "!", "edge": true})
	elif target_pos != null: o.append({"p": target_pos, "c": Hud.ORO, "s": "", "edge": true})
	if waypoint != null: o.append({"p": waypoint, "c": Color("d59bff"), "s": "", "edge": true})
	return o
func gps():
	if active != "" and target_pos != null: return target_pos
	if waypoint != null: return waypoint
	if active == "" and Game.data.mission < TOTAL and called == Game.data.mission: return starts()[Game.data.mission]
	return null

func begin():
	if Game.data.mission == 0 and !Game.data.has("intro"):
		Game.data.intro = 1; run += 1; var r := run
		var P: Player = Game.player; P.frozen = true; in_scene = true
		var c: Vector3 = P.global_position
		Game.cam.play_shot(Vector3(-62, 27, 47), Vector3(-24, 15, 46), Vector3(10, 8, -20), Vector3(5, 8, -20), 7.5, 50)
		Game.world.focus = Vector3(20, 0, 20)
		Game.hud.big("TUCHTA", Hud.ORO, "Cartel de Chiapas")
		await _line("intro", 0); if r != run: return
		Game.cam.play_shot(c + Vector3(3.5, 2.6, 6), c + Vector3(1.6, 1.6, 3.2), c + Vector3(0, 1.3, 0), c + Vector3(0, 1.45, 0), 6.0, 45)
		await _line("intro", 1)
		_end_scene(); call_t = 1.5
		tip("Mueve la palanca izquierda para caminar y desliza a la derecha para mirar.")
func tip(t: String, d := 7.0): Game.hud.pad.tip = t; Game.hud.pad.tip_t = d

func _physics_process(dt: float):
	var P: Player = Game.player
	if P == null or !Game.started: return
	hint = ""; spot = ""
	_companion(dt)
	if waypoint != null and P.global_position.distance_to(waypoint) < 14: waypoint = null
	marker.visible = false
	if active != "":
		if target_pos != null and !in_scene: _mark(target_pos)
		return
	if P.dead or in_scene: return
	# llamada de la siguiente mision
	if Game.data.mission < TOTAL and called != Game.data.mission and Game.police.stars == 0:
		call_t -= dt
		if call_t < 0: called = Game.data.mission; _call("m%d_tel" % (called + 1))
	var best := 9.0
	var S := {}
	for k in shops(): S["s:" + k] = shops()[k]
	for k in jobs(): S["j:" + k] = jobs()[k]
	if Game.data.mission < TOTAL and called == Game.data.mission: S["m"] = starts()[Game.data.mission]
	for k in S:
		var p: Vector3 = S[k]; var d := Vector2(p.x - P.global_position.x, p.z - P.global_position.z).length()
		if d < 45 and d < best * 5: if !marker.visible or d < best: _mark(p)
		if d < (3.0 if !P.vehicle else 6.0) and d < best: best = d; spot = k
	if spot != "":
		if spot == "m": hint = "Iniciar: " + TITLES[Game.data.mission]
		elif spot.begins_with("s:"): hint = SN[spot.substr(2)][1]
		else: hint = JN[spot.substr(2)][1]
		if Game.police.stars > 0 and spot != "s:ropa": hint = "Primero pierde a la policía"; spot = ""
func _mark(p: Vector3):
	marker.visible = true; var y := p.y
	marker.global_position = Vector3(p.x, y + .8, p.z)
func interact() -> bool:
	if active != "" or spot == "": return false
	var P: Player = Game.player
	if spot.begins_with("s:"):
		var k := spot.substr(2)
		if P.vehicle and k != "taller": return false
		Game.hud.shop(k); return true
	if spot == "m": start_story(Game.data.mission); return true
	start_job(spot.substr(2)); return true

## ---------- CICLO ----------
func start_story(i: int):
	run += 1; var r := run; active = "m%d" % (i + 1); target_pos = null; waypoint = null
	Game.hud.big(TITLES[i].to_upper(), Hud.ORO, "Misión %d" % (i + 1)); Sfx.play("mision", -4)
	var ok = await call(active, r)
	if r != run: return
	if ok:
		_clean(); Game.data.mission = i + 1; Game.data.respect += 10; Game.money(REWARD[i], TITLES[i])
		Game.hud.big("MISIÓN CUMPLIDA", Color("9fe0a0"), "+$%d" % REWARD[i]); Sfx.play("exito", -2); call_t = 14.0
		Game.player.store_state(); Game.save_game()
		if i == TOTAL - 1: _ending()
func start_job(k: String):
	run += 1; var r := run; active = k; target_pos = null; waypoint = null
	Game.hud.big(JN[k][1].to_upper(), Color("7cc4ff")); Sfx.play("mision", -6)
	var n = await call("job_" + k, r)
	if r != run: return
	_clean(); Game.data.side += 1
	if n is int and n > 0: Game.money(n, JN[k][1]); Game.hud.big("TRABAJO HECHO", Color("9fe0a0"), "+$%d" % n); Sfx.play("exito", -4)
	Game.player.store_state(); Game.save_game()
func fail(why: String):
	if active == "": return
	run += 1; _clean(); if in_scene: _end_scene()
	if why != "": Game.hud.big("MISIÓN FALLIDA", Color("ff5a4f"), why); Sfx.play("muerte", -6)
func _clean():
	active = ""; target_pos = null; var h := Game.hud.pad as Pad; h.obj = ""; h.timer = -1; h.bar = -1; h.tip_t = 0
	for f in foes: if is_instance_valid(f) and !f.dead: f.queue_free()
	foes.clear(); companion = null
	for c in cast.values(): if is_instance_valid(c) and !(c is Player): _later(c)
	cast.clear()
	for p in props_: if is_instance_valid(p): _later(p)
	props_.clear(); Cover.extra.clear()
	for v in keep: if is_instance_valid(v) and v.is_inside_tree(): v.owner_mission = false; v.remove_meta("locked"); if v not in Game.traffic.loose and v not in Game.traffic.cars: Game.traffic.loose.append(v)
	keep.clear()
func _later(n: Node): get_tree().create_timer(14).timeout.connect(func(): if is_instance_valid(n) and !(n is Soldier and n.vehicle): n.queue_free())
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
	while alive(a) > 0:
		obj("%s (%d)" % [t, alive(a)])
		var b = null; var bd := 1e9
		for s in a: if is_instance_valid(s) and !s.dead and s.global_position.distance_to(Game.player.global_position) < bd: bd = s.global_position.distance_to(Game.player.global_position); b = s
		target_pos = b.global_position if b and (bd > 30 or a.size() < 2 or alive(a) < 3) else null
		await frame()
		if r != run: return false
		if cond.is_valid():
			var e: String = cond.call()
			if e != "": fail(e); return false
	target_pos = null; obj(""); return true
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

## ---------- CAMPANA ----------
func m1(r: int):
	var t: Vector3 = CityData.POI.taller
	npc("guero", "m3", t + Vector3(2.2, 0, -2), t)
	var v := car("vocho", t + Vector3(-5, 0, 1), PI, "2b6a4d")
	if !await scene("m1_taller", r): return false
	tip("Acércate al vehículo y toca el botón del auto para subir. Acelera con el pedal derecho y frena con el izquierdo.", 9)
	var d := mid(1, 1, "s", -2.2)
	if !await go(d, "Lleva el vocho al Mercado del Centro", r, 5, v): return false
	npc("chelo", "f2", mid(1, 1, "s", 1.5), d)
	Game.player.exit_vehicle(); if !await wait(.5, r): return false
	return await scene("m1_fin", r)
func m2(r: int):
	var c := mid(1, 1, "n"); npc("chelo", "f2", c + Vector3(7, 0, .6), c)
	var n := npc("matón", "en4", c + Vector3(-2.5, 0, 0), Game.player.global_position)
	if !await scene("m2_cara", r): return false
	n.queue_free(); cast.erase("matón")
	tip("Sin arma, el botón de disparo suelta golpes. Muévete para que no te rodeen.")
	var g := gang(c + Vector3(-4, 0, 0), 3, ["punos"], .4, 2.5, true); for s in g: s.max_hp = 70; s.hp = 70
	if !await kill(g, "Corre a los cobradores", r): return false
	if !await go(c + Vector3(5.5, 0, .2), "Habla con doña Chelo", r, 2.6): return false
	if !await scene("m2_fin", r): return false
	Game.player.give("pistola", 42); Game.say("Nueva arma: Pistola Jaguar 9", Hud.ORO); return true
func m3(r: int):
	var p := mid(5, 3, "w"); ally("chuy", "m1", p + Vector3(1.5, 0, 2), "pistola", .5)
	if !Game.player.mag.has("pistola"): Game.player.give("pistola", 42)
	Game.player.ammo["pistola"] = maxi(Game.player.ammo.get("pistola", 0), 56)
	if !await scene("m3_chuy", r): return false
	cast.chuy.follow = Game.player
	tip("Toca CUBRIRSE junto a una barrera o caja. Apunta para asomarte y dispara. Suelta la mira para ocultarte.", 11)
	Game.player.equip("pistola")
	var c := mid(5, 3, "c"); var g := gang(c + Vector3(8, 0, 0), 6, ["pistola", "pistola", "sub"], .3, 13)
	if !await kill(g, "Limpia la bodega", r): return false
	var b := free_spot(c, 6); got = 0; Game.crowd.drop("paquete", b, 1, true)
	target_pos = b; obj("Recupera la mercancía")
	while got == 0:
		await frame(); obj("Baja del vehículo y recupera la mercancía" if Game.player.vehicle else "Recupera la mercancía")
		if r != run: return false
	target_pos = null; obj("")
	Game.player.give("sub", 64)
	cast.chuy.global_position = free_spot(Game.player.global_position, 3.5); return await scene("m3_fin", r)
func m4(r: int):
	var p := mid(6, -1, "s", 12.0); var v := car("sport", p, PI, "e2a51c")
	target_pos = p; obj("Róbate el Jaguarundi amarillo")
	while Game.player.vehicle != v:
		await frame()
		if r != run: return false
		if v.dead: fail("El vehículo quedó destruido"); return false
	say("m4_robo", r); Game.police.set_stars(2)
	tip("Las estrellas son tu nivel de búsqueda. Aléjate y rompe la línea de visión hasta que parpadeen y se apaguen.", 9)
	obj("Pierde a la policía"); target_pos = null
	while Game.police.stars > 0:
		await frame()
		if r != run: return false
		if !is_instance_valid(v) or v.dead: fail("El vehículo quedó destruido"); return false
		obj("Pierde a la policía" if Game.player.vehicle == v else "Vuelve al Jaguarundi"); target_pos = null if Game.player.vehicle == v else v.global_position
	var t: Vector3 = CityData.POI.taller
	if !await go(t, "Lleva el Jaguarundi al taller", r, 5, v): return false
	npc("guero", "m3", t + Vector3(4, 0, -3), t); Game.player.exit_vehicle(); if !await wait(.5, r): return false
	return await scene("m4_fin", r)
func m5(r: int):
	var p := mid(0, 0, "s"); npc("zanate", "f4", p + Vector3(2, 0, -.4), p)
	if !await scene("m5_inicio", r): return false
	return await _race(r, [Vector2i(0, 1), Vector2i(3, 1), Vector2i(3, -1), Vector2i(0, -1), Vector2i(-3, -1), Vector2i(-3, 0), Vector2i(0, 0), Vector2i(2, 0)], "m5_fin", 17.5)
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
func m6(r: int):
	var p := mid(-5, -1, "s"); npc("nayeli", "f1", p + Vector3(1.8, 0, -.4), p)
	if !await scene("m6_nayeli", r): return false
	companion = null
	var n := Vector2i(-4, 0); var a := Traffic.lane_a(n, Vector2i(0, 1), 0) + Vector3(0, .05, 10); var v := car("suv", a, PI, "8d949c"); v.set_meta("locked", 1)
	var c := mid(-6, 3, "n", -2.5); var path: Array = [Traffic.npos(Vector2i(-4, 2)), Traffic.npos(Vector2i(-2, 2)), Traffic.npos(Vector2i(-2, 3)), Traffic.npos(Vector2i(-5, 3)), c]
	target_pos = v.global_position; obj("Consigue un vehículo y sigue al coche gris")
	var t := 0.0
	while !Game.player.vehicle:
		await frame()
		if r != run: return false
	v.ai = {"t": "route", "path": path, "speed": 10.5}; v.driver = v; Game.traffic.loose.erase(v); Game.traffic.cars.append(v); v.to_phys(); v.set_meta("npc", 1)
	tip("Mantén distancia: ni muy cerca, ni tan lejos que lo pierdas.")
	while v.ai.get("path", []).size() > 0:
		await frame()
		if r != run: return false
		if v.dead: fail("Destruiste la pista"); return false
		var d := v.global_position.distance_to(Game.player.global_position); target_pos = v.global_position
		t = t + get_physics_process_delta_time() if d < 13 else maxf(0, t - get_physics_process_delta_time())
		obj("Sigue al coche gris · %d m" % int(d)); Game.hud.pad.bar = t / 4.0; Game.hud.pad.bar_name = "Sospecha"
		if t > 4: fail("Te descubrieron"); return false
		if d > 150: fail("Lo perdiste"); return false
	Game.hud.pad.bar = -1; v.ai = {"t": "hold"}
	if !await say("m6_llega", r): return false
	var g := gang(mid(-6, 3, "c"), 6, ["pistola", "sub", "escopeta"], .4, 15)
	if !await kill(g, "Encárgate de los hombres del Cañón", r): return false
	got = 0; var b := free_spot(mid(-6, 3, "c"), 7); Game.crowd.drop("paquete", b, 1, true); target_pos = b; obj("Toma la libreta")
	while got == 0:
		await frame(); obj("Baja del vehículo y toma la libreta" if Game.player.vehicle else "Toma la libreta")
		if r != run: return false
	target_pos = null; obj(""); return await say("m6_fin", r)
func m7(r: int):
	var p := mid(-7, 0, "n"); var n := ally("nayeli", "f1", p + Vector3(2, 0, .5), "punos"); n.hp = 9999; n.idle_anim = "Idle_FoldArms_Loop"
	if Game.player.vehicle == null: car("sedan", mid(-7, 0, "n", -2.4) + Vector3(-7, 0, 0), -PI / 2, "35524a")
	companion = n; target_pos = null; obj("Sube a un vehículo con Nayeli")
	while !(Game.player.vehicle and n.vehicle):
		await frame()
		if r != run: return false
		if !Game.player.vehicle and !keep.is_empty() and is_instance_valid(keep[0]): target_pos = keep[0].global_position
	say("m7_sube", r); timer(150)
	var hs := _hunters(2, ["sub", "pistola"], .4)
	if !await go(CityData.POI.clinica + Vector3(0, 0, 4), "Lleva a Nayeli a la clínica", r, 7, null, func():
		if Game.player.vehicle == null and false: return ""
		return tick_timer()): return false
	timer(-1); companion = null
	if Game.player.vehicle: Game.player.exit_vehicle()
	if n.vehicle: n.leave_car()
	for h in hs: if is_instance_valid(h): h.ai = {"t": "flee", "path": [], "stuck": 0.0}
	for f in foes: if is_instance_valid(f) and f.vehicle: f.target = null; f.state = "idle"
	if !await wait(.6, r): return false
	n.global_position = ground(Game.player.global_position + Vector3(1.6, 0, 0)); return await scene("m7_fin", r)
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
	var p := mid(3, -4, "s"); ally("guero", "m3", p + Vector3(-2, 0, 0), "escopeta", .7); ally("chuy", "m1", p + Vector3(2, 0, .6), "sub", .5)
	if !await scene("m8_llega", r): return false
	Game.player.give("largo", 20); Game.player.equip("largo"); Game.say("Nueva arma: Rifle Sumidero", Hud.ORO); tip("Con el rifle largo la mira tiene aumento. Apunta desde una cobertura y cuida cada bala.")
	var c := mid(3, -4, "c"); var g := gang(c, 7, ["rifle", "sub", "pistola", "escopeta"], .45, 15)
	for k in 2: # tiradores en la primera losa
		var s := Soldier.make("en2", "banda", "rifle", g[0].squad, .5); s.position = Vector3(c.x + (-9 if k == 0 else 9), 3.6, c.z + 9); s.hold = true; s.facing = PI; add_child(s); foes.append(s); g.append(s)
	cast.guero.follow = Game.player; cast.chuy.follow = Game.player
	if !await kill(g, "Toma la obra negra", r): return false
	cast.guero.follow = null; cast.guero.global_position = free_spot(Game.player.global_position, 3.0); return await scene("m8_fin", r)
func m9(r: int):
	if !await say("m9_tel", r): return false
	var st := Traffic.lane_a(Vector2i(-6, 0), Vector2i(1, 0), 0) + Vector3(12, .05, 0); var v := car("truck", st, -PI / 2, "495057"); v.hp = 230
	if !await near(st, "Alcanza el convoy en la Central Poniente", r, 110): return false
	var path: Array = []; for n in [Vector2i(0, 0), Vector2i(5, 0), Vector2i(5, 3), Vector2i(0, 3), Vector2i(-4, 3), Vector2i(-4, 0)]: path.append(Traffic.npos(n))
	v.ai = {"t": "route", "path": path, "speed": 11.5, "loop": true}; v.driver = v; Game.traffic.loose.erase(v); Game.traffic.cars.append(v); v.to_phys()
	for i in 2:
		var e := car("suv", st + Vector3(-9 - i * 8, 0, 0), -PI / 2, "15171a"); e.ai = {"t": "chase", "target": v, "speed": 19.0, "stopd": 11.0 + i * 8, "path": []}; e.driver = e; Game.traffic.loose.erase(e); Game.traffic.cars.append(e); e.to_phys()
		for q in 2: var s := Soldier.make("en%d" % (q + 1), "banda", ["sub", "pistola"][q], 400 + i, .45); add_child(s); s.board(e, q == 1); foes.append(s)
	while v.hp > 95:
		await frame()
		if r != run: return false
		target_pos = v.global_position; obj("Detén el torton: dispárale o embístelo"); Game.hud.pad.bar = (v.hp - 95) / 135.0; Game.hud.pad.bar_name = "Torton"
		if v.global_position.distance_to(Game.player.global_position) > 420: fail("El convoy escapó"); return false
		for s in foes:
			if is_instance_valid(s) and s.vehicle and s.state == "combat" and s.vehicle.ai.get("t") == "chase" and s.vehicle.ai.target == v: s.vehicle.ai.target = Game.player
	Game.hud.pad.bar = -1; v.burn = 0; v.dead = false; v.hp = 100; v.ai = {}; v.driver = null; Game.traffic.claim(v)
	if !await go(mid(5, 3, "w", -2.6), "Lleva el torton a las bodegas", r, 7, v): return false
	return await say("m9_fin", r)
func m10(r: int):
	var p := mid(-1, -1, "s"); var b := npc("barrera", "pol1", p + Vector3(-2.4, 0, -.8), p); npc("x", "pol2", p + Vector3(-4, 0, .2), p)
	if !await scene("m10_barrera", r): return false
	b.queue_free(); cast.x.queue_free(); cast.clear()
	car("patrol", mid(-1, -1, "s", -2.6) + Vector3(9, 0, 0), -PI / 2); Game.police.set_stars(3)
	tip("Roba un vehículo y piérdelos. La ropa nueva también ayuda.")
	while Game.police.stars > 0:
		obj("Escapa de la policía"); await frame()
		if r != run: return false
	return await say("m10_fin", r)
func m11(r: int):
	var P: Player = Game.player; P.ammo["pistola"] = maxi(P.ammo.get("pistola", 0), 60); P.give("rifle", 90)
	var c := ally("chuy", "m1", P.global_position + Vector3(1.5, 0, 1), "rifle", .6); c.follow = P; companion = c
	var z1 := -560.0; var a := Vector3(CityData.path_x(z1), 0, z1); a.y = CityData.height(a.x, z1)
	if !await near(a, "Sube por el camino al Mirador", r, 85): return false
	for k in 2: car("pickup", a + Vector3(-3.4 + k * 6.8, 0, 0), PI / 2 + .3 * k, "22252a")
	for k in 4: put("concrete_road_barrier", a + Vector3(-5 + k * 3.3, 0, 13 + (k % 2) * 4), 0, Vector3(.76, .42, .24))
	var g := gang(a + Vector3(0, 0, -5), 5, ["rifle", "sub", "pistola"], .45, 5)
	if !await near(a, "Hay un bloqueo en el camino", r, 45): return false
	say("m11_mitad", r); for s in g: s.alert(P)
	if !await kill(g, "Rompe el bloqueo", r): return false
	Game.crowd.drop("vida", a + Vector3(2, 0, 4), 60, true); Game.crowd.drop("chaleco", a + Vector3(-2, 0, 4), 50, true)
	var z2 := -640.0; var b := Vector3(CityData.path_x(z2), 0, z2); b.y = CityData.height(b.x, z2)
	for k in 5: put("wooden_crate_01" if k % 2 else "concrete_road_barrier", b + Vector3(-5 + k * 2.6, 0, 10 - (k % 3) * 6), .2 * k, Vector3(.55, .45, .4) if k % 2 else Vector3(.76, .42, .24))
	var g2 := gang(b + Vector3(0, 0, -6), 6, ["rifle", "sub", "escopeta"], .5, 5)
	if !await kill(g2, "Limpia la subida", r): return false
	return await say("m11_fin", r)
func m12(r: int):
	var c := Vector3(CityData.path_x(-735), 0, -735); c.y = CityData.height(c.x, c.z); var P: Player = Game.player
	P.ammo["rifle"] = maxi(P.ammo.get("rifle", 0), 120); if !P.mag.has("rifle"): P.give("rifle", 120)
	if !await go(c + Vector3(0, 0, 30), "Llega al Mirador", r, 6): return false
	if P.vehicle: P.exit_vehicle()
	P.armor = maxf(P.armor, 50)
	for k in 12: var a := TAU * k / 12.0; put(["concrete_road_barrier", "wooden_crate_01", "planter_box_01"][k % 3], c + Vector3(cos(a) * (9 + (k % 3) * 5), 0, sin(a) * (8 + (k % 2) * 7)), a + PI / 2, [Vector3(.76, .42, .24), Vector3(.55, .45, .4), Vector3(.6, .42, .4)][k % 3])
	car("suv", c + Vector3(-9, 0, -12), .6, "15171a"); car("pickup", c + Vector3(10, 0, -10), -.7, "15171a")
	var j := npc("jaguar", "boss", c + Vector3(0, 0, 24), P.global_position)
	if !await scene("m12_jaguar", r): return false
	j.queue_free(); cast.erase("jaguar")
	var b := Soldier.make("boss", "banda", "rifle", 900, .7); b.position = ground(c + Vector3(0, 0, -6)); b.max_hp = 420; b.hp = 420; b.armor = 120; add_child(b); foes.append(b); b.alert(P)
	var g := gang(c, 6, ["rifle", "sub", "escopeta"], .5, 13, true); for s in g: s.squad = 900
	var phase := 0
	while !b.dead:
		await frame()
		if r != run: return false
		Game.hud.pad.bar = b.hp / b.max_hp; Game.hud.pad.bar_name = "El Jaguar"; obj("Acaba con el Jaguar"); target_pos = b.global_position
		if phase == 0 and b.hp < 230: phase = 1; say("m12_fase", r); g += gang(c + Vector3(0, 0, -16), 4, ["rifle", "sub"], .5, 6, true); Game.crowd.drop("vida", c + Vector3(0, 0, 18), 70, true)
	Game.hud.pad.bar = -1
	return await kill(g, "No dejes a ninguno", r)
func _ending():
	run += 1; var r := run; in_scene = true; Game.player.frozen = true; var P: Player = Game.player; var c := P.global_position
	Game.cam.play_shot(c + Vector3(3, 2, -4), c + Vector3(1, 7, -14), c + Vector3(0, 1.4, 0), c + Vector3(0, -6, 140), 15, 50); Game.world.hour = 17.6; Game.world.sky_t = 0
	await say("m12_fin", r)
	Game.hud.big("TUCHTA", Hud.ORO, "La ciudad sigue abierta. Gracias por jugar."); await wait(4.5, r); _end_scene()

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
