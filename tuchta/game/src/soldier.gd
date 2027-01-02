class_name Soldier extends Actor
## Combatiente de IA (banda, policia, aliado): ve, oye, avisa a su grupo, busca cobertura,
## dispara asomandose, flanquea, se repliega herido y busca la ultima posicion conocida.
var squad := 0
var skill := .5                 # 0..1
var state := "idle"             # idle, patrol, search, combat
var target: Actor = null
var seen := 0.0
var lost := 0.0
var last_pos := Vector3.ZERO
var post := Vector3.ZERO
var post_yaw := 0.0
var patrol: Array = []
var pi_ := 0
var path: PackedVector3Array = []
var pk := 0
var path_t := 0.0
var goal := Vector3.INF
var cov := {}
var cstate := "none"            # none, move, hide, peek
var ct := 0.0
var think := 0.0
var burst := 0
var aim_err := Vector3.ZERO
var react := 0.0
var retreated := false
var role := "cover"             # cover, flank, rush
var hold := false               # no abandona su puesto
var melee_only := false
var crew: Vehicle = null
var pass_ := false
var los_ok := false
var idle_anim := "Idle_Loop"
var drop_gun := true
var speed := 4.6
var bust_t := 0.0
var stuck := 0.0
var follow: Actor = null
static var squads := {}

static func make(ch: String, fac: String, w: String, sq: int, sk := .5) -> Soldier:
	var s := Soldier.new(); s.char_id = ch; s.faction = fac; s.squad = sq; s.skill = sk
	s.set_meta("w", w); return s
func _ready():
	super()
	var w: String = get_meta("w")
	if w != "punos": give(w, 9999)
	else: melee_only = true
	equip(w)
	think = randf() * .2; role = ["cover", "cover", "flank"][randi() % 3]
	if w == "escopeta": role = "rush"
	post = global_position; post_yaw = facing; rig.rotation.y = facing
	if !squads.has(squad): squads[squad] = []
	squads[squad].append(self)
func _exit_tree():
	super()
	if squads.has(squad): squads[squad].erase(self)
func hostile(a: Actor) -> bool:
	if a == self or a.dead: return false
	match faction:
		"policia": return (a.faction in ["jugador", "aliado"] and Game.police.stars > 0) or a.faction == "banda"
		"banda": return a.faction in ["jugador", "aliado", "policia"]
		"aliado": return a.faction == "banda" or (a.faction == "policia" and Game.police.stars > 1)
	return false

func _physics_process(dt: float):
	if dead:
		ct += dt
		if ct < 3: velocity.y -= 13 * dt; velocity.x = move_toward(velocity.x, 0, 8 * dt); velocity.z = move_toward(velocity.z, 0, 8 * dt); move_and_slide()
		return
	tick_weapon(dt)
	think -= dt
	if think < 0: think = .18 + randf() * .06; _perceive(.2)
	if vehicle: _in_vehicle(dt); return
	match state:
		"combat": _combat(dt)
		"search": _search(dt)
		_: _calm(dt)
	loco(dt)
func idle_clip() -> String: return idle_anim if state == "idle" else "Idle_Loop"

## ---------- PERCEPCION ----------
func _perceive(dt: float):
	var best: Actor = null; var bd := 1e9; var R := 62.0 if state == "combat" else 46.0
	for a in all:
		if a.faction == "civil" or !hostile(a): continue
		var d: float = a.global_position.distance_to(global_position)
		if d < bd and d < R * (1.6 if weapon == "largo" else 1.0): bd = d; best = a
	los_ok = false
	if best:
		var to := best.global_position - global_position
		var ang := absf(wrapf(yaw_of(to) - facing, -PI, PI))
		var fov := 1.05 if state != "combat" else 2.6
		if (ang < fov or bd < 3.5) and Combat.los(eye(), best.chest() if !best.crouched else best.eye(), _ex(best)):
			los_ok = true; lost = 0; last_pos = best.global_position; target = best
			var rate := 3.2 if bd < 14 else (1.5 if bd < 28 else .75)
			if best.crouched: rate *= .5
			seen += rate * dt
			if state == "combat": seen = 1
		else: seen = maxf(0, seen - dt * .25)
	else: seen = maxf(0, seen - dt * .25)
	if !los_ok: lost += dt
	if seen >= 1 and state != "combat": alert(target, true)
	if target and (!is_instance_valid(target) or target.dead or !hostile(target)):
		target = null
		if state == "combat": state = "search"; ct = 6; cstate = "none"; set_crouch(false)
func _ex(b: Actor) -> Array:
	var e: Array = [get_rid(), b.get_rid()]
	if b.vehicle: e.append(b.vehicle.get_rid())
	if vehicle: e.append(vehicle.get_rid())
	return e
func alert(who: Actor, share := false):
	if dead or who == null: return
	if state != "combat":
		state = "combat"; cstate = "none"; react = randf_range(.25, .8) * (1.5 - skill); seen = 1; lost = 0
		if randf() < .5: Sfx.voice(self, "alto" if faction == "policia" else "alerta")
	target = who; last_pos = who.global_position
	if share:
		for s in squads.get(squad, []):
			if is_instance_valid(s) and s != self and !s.dead and s.state != "combat" and s.global_position.distance_to(global_position) < 38: s.alert(who)
func hear(pos: Vector3, who):
	if dead or state == "combat": return
	if who is Actor and who.faction == faction: return
	if faction == "policia" and who == Game.player and Game.police.stars == 0: return
	last_pos = pos + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)); state = "search"; ct = 11; cstate = "none"; goal = Vector3.INF
func on_hurt(d, who, _p, _dir):
	if who is Actor and hostile(who): alert(who, true)
	if cstate == "peek" and randf() < .6: cstate = "hide"; ct = randf_range(.8, 1.8)
	if hp < max_hp * .38 and !retreated and !hold: retreated = true; cstate = "none"; role = "back"

## ---------- MOVIMIENTO ----------
func _nav(to: Vector3, sp: float, dt: float) -> bool:
	path_t -= dt
	if goal == Vector3.INF or goal.distance_to(to) > 1.2 or path_t < 0:
		goal = to; path_t = 1.1 + randf() * .4; pk = 1
		path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, to, true)
		if path.size() < 2 or path[-1].distance_to(to) > 6: path = PackedVector3Array([global_position, to])
	var d := Vector3.ZERO
	while pk < path.size():
		d = path[pk] - global_position; d.y = 0
		if d.length() < .45: pk += 1
		else: break
	if pk >= path.size(): ground_move(Vector3.ZERO, dt); return true
	var w := d.normalized()
	for s in squads.get(squad, []):
		if s != self and is_instance_valid(s) and !s.dead:
			var q: Vector3 = global_position - s.global_position; q.y = 0
			if q.length() < 1.0 and q.length() > .01: w += q.normalized() * .5
	w = w.normalized()
	var b := global_position
	ground_move(w * sp, dt)
	if global_position.distance_to(b) < sp * dt * .25: stuck += dt
	else: stuck = 0
	if stuck > .8:
		stuck = 0; path_t = 0
		velocity += Vector3(randf_range(-3, 3), 3.5, randf_range(-3, 3))
	return false
func _calm(dt: float):
	rig.ik.aim_t = 0; set_crouch(false)
	if follow and is_instance_valid(follow):
		var d := follow.global_position.distance_to(global_position)
		if d > 3.6: _nav(follow.global_position, 5.6 if d > 9 else 3.4, dt); face(yaw_of(velocity), dt, 8)
		else: ground_move(Vector3.ZERO, dt)
		if d > 45 and !follow.vehicle and !Game.cam.is_position_in_frustum(global_position): global_position = Game.missions.free_spot(follow.global_position - follow.flat_fwd() * 6, 2.5); reset_physics_interpolation()
		post = global_position; return
	if patrol.size() > 0:
		ct -= dt
		if ct > 0: ground_move(Vector3.ZERO, dt); return
		if _nav(patrol[pi_], 1.45, dt): pi_ = (pi_ + 1) % patrol.size(); ct = randf_range(1, 4)
		elif velocity.length() > .2: face(yaw_of(velocity), dt, 6)
	elif global_position.distance_to(post) > 1.2:
		_nav(post, 1.5, dt); face(yaw_of(velocity), dt, 6)
	else: ground_move(Vector3.ZERO, dt); face(post_yaw, dt, 4)
func _search(dt: float):
	rig.ik.aim_t = .0; set_crouch(false); ct -= dt
	if ct < 0: state = "idle"; goal = Vector3.INF; if faction == "policia": post = global_position
	if global_position.distance_to(last_pos) > 2.5 and !hold:
		if _nav(last_pos, 2.9, dt): last_pos = global_position
		if velocity.length() > .3: face(yaw_of(velocity), dt, 7)
	else: ground_move(Vector3.ZERO, dt); face(facing + sin(ct * 1.1) * .9, dt, 2)

## ---------- COMBATE ----------
func _combat(dt: float):
	react -= dt; ct -= dt
	if target == null: state = "search"; ct = 8; return
	var tp := target.global_position; var to := tp - global_position; var dist := to.length()
	if melee_only: _brawl(dt, to, dist); return
	if faction == "policia" and _arrest(dt, dist): return
	# sin contacto visual: avanza o busca
	if lost > 7.0 and !hold:
		state = "search"; ct = 10; cstate = "none"; set_crouch(false); return
	match cstate:
		"none":
			var thr := tp; var rad := 17.0
			if role == "flank": thr = tp + Vector3(to.z, 0, -to.x).normalized() * 14.0 * (1 if get_instance_id() % 2 == 0 else -1)
			var from := global_position
			if role == "back": from = global_position - to.normalized() * 12.0
			elif lost > 3.0 or dist > 34: from = global_position + to.normalized() * minf(14, dist * .5)
			elif role == "rush": from = global_position + to.normalized() * minf(10, maxf(0, dist - 9))
			var taken: Array = []
			for s in squads.get(squad, []): if s != self and is_instance_valid(s) and !s.cov.is_empty(): taken.append(s.cov.pos)
			if hold: cov = Cover.find(post, tp, 5.0, taken)
			else: cov = Cover.find(from, thr, rad, taken)
			if cov.is_empty(): cstate = "open"; ct = randf_range(1.5, 3); burst = 0
			else: cstate = "move"; ct = 6; goal = Vector3.INF
		"move":
			set_crouch(false)
			var d: float = Vector2(cov.pos.x - global_position.x, cov.pos.z - global_position.z).length()
			if d < .7 or ct < 0:
				cstate = "hide" if d < 2 else "open"; ct = randf_range(.2, .9); return
			_nav(cov.pos, speed, dt)
			# dispara en carrera si hay linea de tiro
			if los_ok and dist < 26 and react < 0 and d > 3: _aim_at(dt); _fire(dt, 2.3)
			else: rig.ik.aim_t = 0; face(yaw_of(velocity), dt, 10)
		"hide":
			var d: Vector3 = cov.pos - global_position; d.y = 0
			ground_move(d * 5.0 if d.length() > .12 else Vector3.ZERO, dt, 30)
			set_crouch(!cov.tall); rig.ik.aim_t = 0
			face(yaw_of((cov.n * .6 + cov.side * .7).normalized()), dt, 8)
			if mag.get(weapon, 0) < Weapons.T[weapon].mag * .35: start_reload(); ct = maxf(ct, .6)
			# la cobertura ya no protege (nos flanquearon)
			if cov.n.dot((tp - cov.pos).normalized()) > .35: cstate = "none"; return
			if ct < 0 and reload_t < 0:
				if lost > 3.5 and !hold: cstate = "none"; role = "rush" if randf() < .5 else role; return
				cstate = "peek"; ct = randf_range(1.3, 2.8); burst = 0; react = randf_range(.12, .35)
		"peek":
			var off: Vector3 = cov.side * .75 if cov.tall else Vector3.ZERO
			var d: Vector3 = cov.pos + off - global_position; d.y = 0
			ground_move(d * 5.0 if d.length() > .12 else Vector3.ZERO, dt, 30)
			set_crouch(false); _aim_at(dt)
			if react < 0 and los_ok: _fire(dt, 1.0)
			if ct < 0 or reload_t >= 0:
				cstate = "hide"; ct = randf_range(.9, 2.4) * (1.4 - skill * .6)
				if randf() < .22 and !hold: cstate = "none"
				if role == "back" and randf() < .5: role = "cover"
		"open":
			set_crouch(dist > 14); _aim_at(dt)
			if los_ok and react < 0: _fire(dt, 1.2)
			if !los_ok and !hold: _nav(tp, 3.2, dt)
			else: ground_move((Vector3(to.z, 0, -to.x).normalized() * sin(ct * 2.0 + get_instance_id()) * 1.3) if !hold else Vector3.ZERO, dt)
			if ct < 0: cstate = "none"
func _aim_at(dt: float):
	var p := target.chest() - Vector3(0, .1, 0) if los_ok else last_pos + Vector3(0, 1.1, 0)
	var d := p - (global_position + Vector3(0, 1.42 if !crouched else .95, 0))
	face(yaw_of(d), dt, 9); rig.ik.aim_t = 1
	rig.ik.yaw = clampf(wrapf(yaw_of(d) - facing, -PI, PI), -1, 1); rig.ik.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -1, 1)
func _fire(dt: float, sm: float):
	if !can_fire() or rig.ik.aim < .8: return
	if mag.get(weapon, 0) <= 0: start_reload(); return
	var W: Dictionary = Weapons.T[weapon]
	var dist := target.global_position.distance_to(global_position)
	var spd := target.velocity.length() if !target.vehicle else target.vehicle.linear_velocity.length() * .7
	var e := (.055 - .032 * skill) * sm * (1.0 + spd * .13) * (1.5 if target.crouched else 1.0)
	var p := target.chest() + Vector3(randfn(0, 1), randfn(0, .8), randfn(0, 1)) * e * dist
	var k: float = {"pistola": .42, "sub": .34, "escopeta": .34, "rifle": .33, "largo": .5}.get(weapon, .4) * (.75 + skill * .5)
	if target.faction != "jugador": k = .55
	fire_at(p, 1.0, k)
	burst += 1
	if W.auto:
		if burst >= 3 + randi() % 4: burst = 0; fire_cd = randf_range(.35, .9)
	else: fire_cd = maxf(fire_cd, W.rate) + randf_range(.25, .7) * (1.3 - skill * .6)
func _brawl(dt: float, to: Vector3, dist: float):
	face(yaw_of(to), dt, 10); rig.ik.aim_t = 0
	if dist > 1.35: _nav(target.global_position, 4.4, dt)
	else:
		ground_move(Vector3.ZERO, dt)
		ct -= dt
		if ct < 0: ct = randf_range(.9, 1.7); melee(to.normalized())
func _arrest(dt: float, dist: float) -> bool:
	if Game.police.stars != 1 or !(target is Player) or target.vehicle: bust_t = 0; return false
	if target.weapon != "punos" and Game.police.shots > 0: return false
	# intenta detener sin disparar
	var to := target.global_position - global_position
	_aim_at(dt)
	if dist > 2.0: _nav(target.global_position, 4.2, dt); bust_t = maxf(0, bust_t - dt)
	else:
		ground_move(Vector3.ZERO, dt); bust_t += dt * (1.0 if target.velocity.length() < 2 else .25)
		if bust_t > 2.4: bust_t = 0; Game.police.bust()
	return true

## ---------- EN VEHICULO ----------
func board(v: Vehicle, p: bool):
	crew = v; pass_ = p; seat_in(v, p)
	v.set_meta("crew", 1)
	rig.gun.visible = p
func _in_vehicle(dt: float):
	if !is_instance_valid(vehicle) or !vehicle.is_inside_tree(): dead = true; queue_free(); return
	global_position = vehicle.global_position
	if vehicle.dead: return
	if state != "combat" or target == null: rig.ik.aim_t = 0; return
	var tp := target.global_position; var d := tp.distance_to(global_position)
	# el copiloto dispara por la ventana
	if pass_ and d < 34 and los_ok and can_fire() and weapon != "largo" and weapon != "escopeta":
		if mag.get(weapon, 0) <= 0: start_reload()
		else:
			mag[weapon] -= 1; burst += 1; fire_cd = Weapons.T[weapon].rate
			if burst > 3: burst = 0; fire_cd = randf_range(.6, 1.5)
			var m := vehicle.global_transform * (vehicle.seat_pos() * Vector3(-1, 1, 1) + Vector3(.55, .45, -.3))
			var e := .05 * d; var p := target.chest() + Vector3(randfn(0, e), randfn(0, e * .6), randfn(0, e))
			Combat.shoot(self, m, (p - m).normalized(), weapon, 1.0, .25)
	var tv := target.vehicle.linear_velocity.length() if target.vehicle else 0.0
	if (d < 24 or vehicle.ai.get("arr", false)) and tv < 3.0 and vehicle.linear_velocity.length() < 5.0: leave_car()
	elif vehicle.hp < 30: leave_car()
func leave_car():
	var v := vehicle
	if v == null: return
	var p := v.door_pos(!pass_)
	if Combat.ray(v.global_position + Vector3(0, 1, 0), p + Vector3(0, 1, 0), 3, [v.get_rid(), get_rid()]): p = v.door_pos(pass_)
	p.y = v.global_position.y + .1
	unseat(p, v.global_rotation.y); rig.set_gun(weapon)
	v.door(!pass_, true)
	if !pass_: v.driver = null; v.ai = {"t": "hold"}; v.set_meta("crew", 1)
	cstate = "none"
func die(who):
	ct = 0
	if vehicle:
		var v := vehicle
		if !pass_: v.ai = {}; v.driver = null
		if !v.dead: leave_car()
		else: unseat(v.global_position + Vector3(1.6, .5, 0), 0)
	super(who)
	if drop_gun and weapon != "punos": Game.crowd.drop(weapon, global_position + Vector3(.5, .3, .2), int(Weapons.T[weapon].mag * .8) + 2)
	if randf() < .4: Game.crowd.drop("dinero", global_position + Vector3(-.5, .3, .1), randi_range(30, 160))
	for s in squads.get(squad, []):
		if is_instance_valid(s) and s != self and !s.dead and who is Actor and s.hostile(who) and s.global_position.distance_to(global_position) < 30: s.alert(who)
	if who == Game.player:
		Game.data.kills += 1
		if faction == "policia": Game.police.report("policia", global_position)
	if Game.missions: Game.missions.on_kill(self, who)
	get_tree().create_timer(50).timeout.connect(func(): if is_instance_valid(self): queue_free())
