class_name Police extends Node3D
## Nivel de busqueda 0-5: patrullas, arresto, retenes, helicoptero y perdida de la persecucion.
var stars := 0
var heat := 0.0
var units: Array = []           # {v, cops}
var t := 0.0
var seen_t := 0.0
var evade := 0.0
var last_known := Vector3.ZERO
var visible_ := false
var shots := 0.0
var heli: Heli = null
var rb_t := 0.0
var enabled := true
var sq := 9000
var blocks_: Array = []
func _ready(): Game.police = self
func evade_need() -> float: return 9.0 + stars * 6.0
func set_stars(n: int):
	n = clampi(n, 0, 5)
	if n > stars: Sfx.play("alerta", -4)
	stars = n; evade = 0
	heat = maxf(heat, [0.0, 1.0, 3.0, 7.0, 13.0, 22.0][n])
	if n > 0 and Game.player: last_known = Game.player.global_position; seen_t = 0; visible_ = true
func report(kind: String, pos: Vector3):
	if Game.missions and Game.missions.active.length() in [2, 3]: return # en misiones la policia solo entra cuando toca
	if !enabled: return
	var H: float = {"robo": .7, "agresion": .6, "atropello": 1.0, "homicidio": 1.4, "policia": 2.6, "disparo": .25}.get(kind, .5)
	# hace falta un testigo
	var w := stars > 0
	if !w:
		for a in Actor.all:
			if a != Game.player and !a.dead and a.faction in ["civil", "policia"] and a.global_position.distance_to(pos) < 45: w = true; break
		for v in Game.traffic.cars: if v.global_position.distance_to(pos) < 40: w = true; break
	if !w: return
	heat += H
	var s := 0
	for k in 5: if heat >= [1.0, 3.0, 7.0, 13.0, 22.0][k]: s = k + 1
	if s > stars: set_stars(s)
	elif stars > 0: last_known = pos; evade = 0
func shot_fired(_who):
	shots = 20.0
	if Engine.get_physics_frames() % 3 == 0: report("disparo", Game.player.global_position)
func crime_noise(pos: Vector3, r: float): Game.traffic.panic(pos, r * .55)
func clear():
	stars = 0; heat = 0; evade = 0
	for u in units:
		for c in u.cops: if is_instance_valid(c) and !c.dead: c.target = null; c.state = "idle"; c.post = c.global_position
		if is_instance_valid(u.v): u.v.siren = false
	if heli: heli.leave()

func _physics_process(dt: float):
	if Game.player == null: return
	shots = maxf(0, shots - dt)
	t -= dt; rb_t -= dt
	if t > 0: return
	t = .5
	_cleanup()
	if stars == 0: heat = maxf(0, heat - .02); return
	var P: Player = Game.player; var pp := P.global_position
	# contacto visual
	visible_ = false
	for u in units:
		for c in u.cops:
			if is_instance_valid(c) and !c.dead and c.global_position.distance_to(pp) < 75 and Combat.los(c.eye() + Vector3(0, .3, 0), P.chest() + Vector3(0, .2, 0), c._ex(P)): visible_ = true
	if heli and !heli.down and heli.sees: visible_ = true
	if visible_: last_known = pp; evade = 0; heat += .02
	else:
		var far := pp.distance_to(last_known) > 45 + stars * 14
		evade += .5 * (1.6 if far else .55) * (1.4 if P.crouched else 1.0)
		if evade > evade_need():
			Game.say("Perdiste a la policía", Color("7bd88f")); clear(); return
	# despliegue
	var want: int = [0, 1, 2, 3, 4, 5][stars]
	var act := 0; for u in units: if u.act: act += 1
	if act < mini(want, Game.q(3, 4, 5)): _patrol()
	if stars >= 3 and rb_t < 0 and P.vehicle and P.vehicle.linear_velocity.length() > 9: _roadblock(); rb_t = 26
	if stars >= 4 and heli == null: heli = Heli.new(); add_child(heli)
	for u in units:
		if !is_instance_valid(u.v): continue
		for c in u.cops:
			if is_instance_valid(c) and !c.dead and (visible_ and c.global_position.distance_to(pp) < 90): c.alert(P); c.los_ok = c.los_ok
		if u.v.ai.get("t") == "goto": u.v.ai.pos = last_known if !visible_ else pp
		u.v.ai.speed = 20.0 + stars * 2.5 if !u.v.ai.is_empty() else 0
func _loadout() -> Array: return [["pistola", .35], ["pistola", .4], ["pistola", .5], ["sub", .55], ["rifle", .6], ["rifle", .75]][stars]
func cop(w := "") -> Soldier:
	var L := _loadout()
	var c := Soldier.make("pol1" if randf() < .6 else "pol2", "policia", w if w != "" else L[0], sq, L[1]); c.max_hp = 100; c.armor = 20.0 if stars < 4 else 50.0
	return c
func _patrol():
	var P: Player = Game.player; var f := P.global_position
	var best = null; var bs := 1e9
	for k in 26: # punto de calle fuera de vista
		var n := Vector2i(randi_range(-7, 7), randi_range(-5, 5)); var d: Vector2i = Traffic.DIRS[randi() % 4]
		if !Traffic.inb(n + d): continue
		var a := Traffic.lane_a(n, d, 0); var b := Traffic.lane_b(n, d, 0); var p := a.lerp(b, randf_range(.2, .8)); var ds := p.distance_to(f)
		if ds < 65 or ds > 190 or (ds < 130 and Game.cam.is_position_in_frustum(p)): continue
		var s := ds - 30 * Traffic.d3(d).dot((f - p).normalized())
		if s < bs and Game.traffic.vehicles_near(p, 7).is_empty(): bs = s; best = [p, d]
	if best == null: return
	sq += 1
	var v: Vehicle = Game.traffic.obtain("patrol" if randf() < .6 else "polpickup")
	Game.traffic.place(v, Transform3D(Basis.looking_at(Traffic.d3(best[1]), Vector3.UP), best[0] + Vector3(0, .1, 0)))
	Game.traffic.cars.append(v)
	v.ai = {"t": "goto", "pos": last_known, "speed": 22.0, "stopd": 9.0, "path": []}; v.siren = true; v.driver = v; v.to_phys(Traffic.d3(best[1]) * 10); v.set_meta("crew", 1)
	var cops: Array = []
	for k in 2:
		var c := cop(); add_child(c); c.board(v, k == 1); c.alert(P); cops.append(c)
	units.append({"v": v, "cops": cops, "act": true})
func _roadblock():
	var P: Player = Game.player; var vel := P.vehicle.linear_velocity
	var d := Vector2i(int(signf(vel.x)), 0) if absf(vel.x) > absf(vel.z) else Vector2i(0, int(signf(vel.z)))
	var n: Vector2i = Game.traffic.near_node(P.global_position + Traffic.d3(d) * 130)
	var p := Traffic.npos(n) - Traffic.d3(d) * 16
	if !Traffic.inb(n) or p.distance_to(P.global_position) < 70: return
	sq += 1
	var w := Traffic.width(n, d); var r := Traffic.rgt(d); var cops: Array = []; var vs: Array = []
	for s in ([-1, 1] if w > 9 else [0]):
		var q: Vector3 = p + r * s * w * .25
		for o in Game.traffic.vehicles_near(q, 6): if o.mode == Vehicle.M.LANE: Game.traffic.recycle(o)
		var v: Vehicle = Game.traffic.obtain("polpickup"); Game.traffic.place(v, Transform3D(Basis.looking_at(r, Vector3.UP), q + Vector3(0, .05, 0)))
		v.siren = true; Game.traffic.loose.append(v); v.ai = {}; v.set_meta("crew", 1); vs.append(v)
		for k in 2:
			var c := cop(); add_child(c); c.global_position = q + Traffic.d3(d) * 2.2 + r * (k * 1.6 - .8) + Vector3(0, .1, 0); c.hold = true; c.post = c.global_position; c.facing = c.yaw_of(-Traffic.d3(d)); c.post_yaw = c.facing; cops.append(c)
	for v in vs: units.append({"v": v, "cops": [] if v != vs[0] else cops, "act": false})
	Game.say("Retén policial adelante", Color("ffb454"))
func _cleanup():
	var f: Vector3 = Game.player.global_position
	for u in units.duplicate():
		var alive := 0; var mind := 1e9
		for c in u.cops: if is_instance_valid(c) and !c.dead: alive += 1; mind = minf(mind, c.global_position.distance_to(f))
		var vok: bool = is_instance_valid(u.v) and !u.v.dead
		if vok: mind = minf(mind, u.v.global_position.distance_to(f))
		if alive == 0: u.act = false
		if u.act and vok and u.v.ai.get("t") == "goto" and mind > 45 and u.v.linear_velocity.length() < 2.0: u.slow = u.get("slow", 0) + 1
		else: u.slow = 0
		var lim := 150.0 if stars > 0 else 70.0
		var onfoot := alive > 0
		for c in u.cops: if is_instance_valid(c) and c.vehicle: onfoot = false
		if onfoot and stars > 0: lim = 85
		if mind > lim or (u.slow > 14 and !Game.cam.is_position_in_frustum(u.v.global_position)):
			for c in u.cops: if is_instance_valid(c): c.queue_free()
			if is_instance_valid(u.v): Game.traffic.recycle(u.v)
			units.erase(u)
		elif stars == 0 and vok and !u.v.ai.is_empty() and u.v.ai.t == "goto" and alive > 0: u.v.ai = {"t": "cont", "path": [], "stuck": 0.0}; u.v.siren = false
func bust():
	if Game.main: Game.main.busted()
