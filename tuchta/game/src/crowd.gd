class_name Crowd extends Node3D
## Poblacion peatonal por anillo + objetos recogibles.
const CH := ["m1", "m2", "m3", "m4", "m5", "m6", "m7", "f1", "f2", "f3", "f4", "f5"]
var peds: Array[Ped] = []
var items: Array = []
var t := 0.0
var enabled := true
var density := 1.0
var im := {}
func _ready(): Game.crowd = self
func target() -> int:
	var h: float = Game.world.hour
	var k := 1.0 if h > 7 and h < 22 else .4
	return int(Game.q(12, 20, 32) * k * density * (1.0 - .45 * Game.world.rain))
func _physics_process(dt: float):
	if Game.player == null: return
	_items(dt)
	t -= dt
	if t > 0: return
	t = .16
	var f: Vector3 = Game.player.global_position; var R: float = Game.q(62.0, 78.0, 100.0); var n := 0
	var bad := false
	for p in peds.duplicate():
		if !is_instance_valid(p): bad = true; continue
		if p.pinned: continue
		var d = p.global_position.distance_to(f)
		if d > R + 12 or (p.dead and p.t < -40 and !_seen(p.global_position)): peds.erase(p); p.queue_free()
		else: n += 1
	if bad: peds.assign(peds.filter(func(x): return is_instance_valid(x)))
	if enabled and n < target(): _spawn(f, R)
func _seen(p: Vector3) -> bool: return Game.cam.is_position_in_frustum(p + Vector3.UP)
func _spawn(f: Vector3, R: float):
	for k in 10:
		var b := Vector2i(clampi(int(floor((f.x + randf_range(-R, R)) / 96.0)), -7, 6), clampi(int(floor((f.z + randf_range(-R, R)) / 82.0)), -5, 4))
		if !Game.world.blocks.has(b): continue
		var c := randi() % 4; var d := 1 if randf() < .5 else -1
		var ty := CityData.btype(b.x, b.y)
		var p := Ped.corner_pos(b, c, 1.5).lerp(Ped.corner_pos(b, posmod(c + d, 4), 1.5), randf()); var q := randf()
		var kk := (p - Ped.corner_pos(b, c, 1.5)).length() / maxf(1, (Ped.corner_pos(b, posmod(c + d, 4), 1.5) - Ped.corner_pos(b, c, 1.5)).length())
		var r := CityData.block(b.x, b.y); var park := ty in ["marimba", "parque_central", "parque", "catedral"]
		if park and q < .6:
			p = Vector3(randf_range(r.position.x + 8, r.end.x - 8), .17, randf_range(r.position.y + 8, r.end.y - 8))
			if Combat.ray(p + Vector3(0, 2.2, 0), p + Vector3(0, .5, 0), 3): continue
		var ds := p.distance_to(f)
		if ds > R or ds < 16 or (ds < 48 and _seen(p)): continue
		var ped := make(CH[randi() % CH.size()])
		if park and q < .6:
			var h: float = Game.world.hour
			if ty == "marimba" and h > 17 and h < 23 and randf() < .7:
				p = Vector3(r.get_center().x + randf_range(-10, 10), .17, r.get_center().y + randf_range(6, 14))
				ped.start_idle(p, randf() * TAU, "Dance_Loop")
			else: ped.start_idle(p, randf() * TAU, ["Idle_Loop", "Idle_TalkingPhone_Loop", "Idle_FoldArms_Loop"][randi() % 3])
			if randf() < .5: # pareja platicando
				var o := make(CH[randi() % CH.size()]); var a := randf() * TAU; var v := Vector3(sin(a), 0, cos(a))
				ped.start_idle(p, atan2(-v.x, -v.z), "Idle_Talking_Loop"); o.start_idle(p + v * 1.15, atan2(v.x, v.z), ["Idle_Talking_Loop", "Idle_FoldArms_Loop"][randi() % 2])
		elif q < .12:
			ped.start_walk(b, c, kk, d); ped.start_idle(p, randf() * TAU, ["Idle_TalkingPhone_Loop", "Idle_FoldArms_Loop", "Idle_Loop"][randi() % 3])
		else: ped.start_walk(b, c, kk, d)
		ped.rig.rotation.y = ped.facing; ped.reset_physics_interpolation()
		return
func make(ch: String) -> Ped:
	var p := Ped.new(); p.char_id = ch; add_child(p); peds.append(p); return p
func eject(v: Vehicle, left: bool):
	var p := make(CH[randi() % CH.size()])
	p.global_position = v.door_pos(left) + v.global_basis.z * 1.1 + v.global_basis.x * (-.8 if left else .8); p.global_position.y = maxf(.1, v.global_position.y)
	p.danger = v.global_position; p.mode = "angry" if randf() < .25 else "flee"; p.t = 11
	p.rig.ap.play("LayToIdle", 0); p.reset_physics_interpolation(); Sfx.voice(p, "robo")

## ---------- RECOGIBLES ----------
func drop(kind: String, p: Vector3, n: int, pin := false) -> Node3D:
	var m := MeshInstance3D.new()
	if kind == "dinero":
		if !im.has(kind):
			var b := BoxMesh.new(); b.size = Vector3(.17, .05, .09); var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.35, .65, .38); mt.emission_enabled = true; mt.emission = Color(.1, .5, .15); mt.emission_energy_multiplier = .6; b.material = mt; im[kind] = b
		m.mesh = im[kind]
	elif kind == "vida": m.mesh = Game.world.get_prop("medical_box")
	elif kind == "chaleco" or kind == "paquete": m.mesh = Game.world.get_prop("ammo_box" if kind == "chaleco" else "cardboard_box_01")
	else: m.mesh = Weapons.mesh(kind)
	var g := Combat.ray(p + Vector3(0, 1, 0), p - Vector3(0, 4, 0), 1)
	if g: p.y = g.position.y + .28
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(m); m.global_position = p
	items.append({"m": m, "k": kind, "n": n, "t": 0.0, "pin": pin, "y": p.y}); return m
func _items(dt: float):
	var P: Player = Game.player
	for it in items.duplicate():
		it.t += dt
		if !is_instance_valid(it.m): items.erase(it); continue
		it.m.rotation.y += dt * 1.8; it.m.global_position.y = it.y + sin(it.t * 2.5) * .05
		if !P.dead and !P.vehicle and it.t > .4 and it.m.global_position.distance_squared_to(P.global_position + Vector3(0, .3, 0)) < 1.7:
			var ok := true
			match it.k:
				"dinero": Game.money(it.n)
				"vida":
					if P.hp >= 99: ok = false
					else: P.hp = minf(100, P.hp + it.n); Game.say("+%d salud" % it.n, Color("7bd88f"))
				"chaleco": P.armor = minf(100, P.armor + it.n); Game.say("Chaleco antibalas", Color("7cc4ff"))
				"paquete": Game.missions.picked(it.m)
				_: P.give(it.k, it.n); Game.say("%s  +%d" % [Weapons.T[it.k].name, it.n])
			if ok: Sfx.play("recoger", -6); it.m.queue_free(); items.erase(it)
		elif !it.pin and it.t > 90: it.m.queue_free(); items.erase(it)
func clear_items():
	for it in items: if is_instance_valid(it.m): it.m.queue_free()
	items.clear()
