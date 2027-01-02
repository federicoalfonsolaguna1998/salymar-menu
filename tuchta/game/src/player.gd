class_name Player extends Actor
## Protagonista: a pie, cobertura, combate, vehiculos, muerte y reaparicion.
signal died
var aiming := false
var sprinting := false
var popped := false
var cover_on := false
var cv := {}                 # {pos,n,tall}
var cv_side := 1.0
var cv_edge := 0.0
var away_t := 0.0
var corner_t := 0.0
var pop := 0.0               # 0 oculto, 1 asomado
var blind_t := 0.0
var run_cover := {}
var stamina := 1.0
var busy_t := 0.0
var tween_move := {}         # salto de obstaculo {a,b,t,d}
var enter := {}              # entrada a vehiculo
var regen_t := 0.0
var jump_cd := 0.0
var roll_t := 0.0
var roll_d := Vector3.ZERO
var god := false
var frozen := false
var prompt := ""             # texto contextual para el HUD
var near_v: Vehicle = null
var hurt_dir := Vector3.ZERO
var hurt_t := 0.0
var hit_mark := 0.0
var exit_cd := 0.0
var talk := false
var fall_v := 0.0

func _init():
	super(); collision_layer = 8; collision_mask = 1 | 2 | 4
func _ready():
	faction = "jugador"; char_id = "hero_%d" % Game.data.outfit
	super()
	rig.body.lod_bias = 1.5
	Game.player = self
	load_state()
func load_state():
	ammo = Game.data.ammo.duplicate(); mag = {}
	for w in Game.data.weapons: if w != "punos": mag[w] = Game.data.weapons[w]
	armor = Game.data.armor
	if mag.is_empty(): # partidas anteriores sin armas
		give("pistola", 70); give("sub", 150); give("escopeta", 30)
	equip("sub" if mag.has("sub") else mag.keys()[0])
func store_state():
	Game.data.ammo = ammo.duplicate(); var d := {"punos": 0}
	for w in mag: d[w] = mag[w]
	Game.data.weapons = d; Game.data.armor = armor
func wdata() -> Dictionary: return Weapons.T[weapon]
func owned() -> Array:
	var r := ["punos"]
	for w in Weapons.ORDER: if mag.has(w): r.append(w)
	return r
func next_weapon(s := 1):
	var o := owned(); equip(o[posmod(o.find(weapon) + s, o.size())])
	Sfx.play("cambio", -8)
func give(id: String, n: int):
	super(id, n)
	if weapon == "punos": equip(id)
func set_outfit(i: int):
	Game.data.outfit = i; var w := weapon; var v := vehicle
	char_id = "hero_%d" % i; rig.load_char(char_id); equip(w); rig.body.lod_bias = 1.5
	if v: Rig.sit(rig, v)

func _physics_process(dt: float):
	hurt_t = maxf(0, hurt_t - dt); hit_mark = maxf(0, hit_mark - dt); jump_cd -= dt; exit_cd -= dt; busy_t -= dt
	rig.ik.fp = Game.cam.fps_mode and !dead and !vehicle
	rig.ik.hide_head = Game.cam.fps_mode and !dead and Game.cam.cine.is_empty()
	if dead:
		if !vehicle: velocity.x = move_toward(velocity.x, 0, dt * 9); velocity.z = move_toward(velocity.z, 0, dt * 9); velocity.y -= 13 * dt; move_and_slide()
		return
	tick_weapon(dt)
	regen_t += dt
	if regen_t > 7 and hp < 60: hp = minf(60, hp + dt * 6)
	if frozen:
		aiming = false; rig.ik.aim_t = 0
		if !vehicle: ground_move(Vector3.ZERO, dt); loco(dt)
		else: vehicle.throttle = 0; vehicle.brake = 1; vehicle.steer = 0; global_position = vehicle.global_position
		return
	if !enter.is_empty(): _entering(dt); return
	if vehicle: _drive(dt); return
	if !tween_move.is_empty(): _vault(dt); return
	_foot(dt)

func wish() -> Vector3:
	var b := Basis(Vector3.UP, Game.cam.yaw)
	return b * Vector3(Ctl.move.x, 0, -Ctl.move.y)

func aim_point() -> Vector3:
	var c: CamRig = Game.cam
	var f := -c.global_basis.z; var a := c.global_position + f * (0.0 if c.fps_mode else maxf(.4, c.dist * .8))
	var ex: Array = [get_rid()]
	if vehicle: ex.append(vehicle.get_rid())
	var h := Combat.ray(a, a + f * 420.0, 15, ex)
	Game.cam.hover = null
	if h:
		if h.collider is Actor and !h.collider.dead and h.collider.faction != "civil": Game.cam.hover = h.collider
		return h.position
	return a + f * 420.0

func _assist():
	# al empezar a apuntar, la mira se engancha al enemigo mas centrado
	if !Game.cfg.assist: return
	var c: CamRig = Game.cam; var f := c.forward(); var best = null; var bs := cos(deg_to_rad(13.0))
	for a in Actor.all:
		if a == self or a.dead or a.faction in ["civil", "aliado"]: continue
		if a.faction == "policia" and Game.police.stars == 0: continue
		var to: Vector3 = a.chest() - c.global_position
		if to.length() > 70: continue
		var k := to.normalized().dot(f)
		if k > bs and Combat.los(c.global_position, a.chest(), [get_rid()]): bs = k; best = a
	if best:
		var to: Vector3 = (best.chest() - c.global_position).normalized()
		c.yaw = atan2(-to.x, -to.z); c.pit = asin(clampf(to.y, -1, 1))

func _unsink():
	var h := Combat.ray(global_position + Vector3(0, 1.7, 0), global_position + Vector3(0, .02, 0), 1)
	if h and h.normal.y > .7 and h.position.y > global_position.y + .22: global_position.y = h.position.y + .04; velocity.y = 0; reset_physics_interpolation()
func _foot(dt: float):
	if Engine.get_physics_frames() % 15 == 0 and tween_move.is_empty(): _unsink()
	var W := wdata(); var w := wish(); var m := Ctl.move.length()
	if Ctl.tap("swap"): next_weapon()
	if Ctl.tap("reload"): start_reload()
	if Ctl.tap("view"): Game.cam.toggle()
	if Ctl.tap("crouch") and !cover_on: set_crouch(!crouched)
	var was := aiming
	aiming = Ctl.on("aim") and weapon != "punos" and roll_t <= 0 and run_cover.is_empty()
	if aiming and !was: _assist()
	# interaccion y vehiculos
	_context()
	if Ctl.tap("use") and exit_cd <= 0:
		if Game.missions and Game.missions.interact(): pass
		elif near_v: begin_enter(near_v); return
	if Ctl.tap("cover"):
		if cover_on:
			var t := _swap_target()
			if !t.is_empty(): leave_cover(); run_cover = t
			else: leave_cover()
		else:
			var c := Cover.detect(global_position, w if m > .2 else flat_fwd(), 1.9)
			if c.is_empty(): c = _swap_target()
			if c.is_empty(): Game.say("No hay cobertura cerca")
			elif c.dist > 1.9: run_cover = c
			else: enter_cover(c)
	if !run_cover.is_empty(): _run_to_cover(dt, m); return
	if cover_on: _cover(dt, w, m); return
	if roll_t > 0:
		roll_t -= dt; ground_move(roll_d * 5.2, dt, 40)
		if roll_t <= 0: set_crouch(false)
		return
	# movimiento
	sprinting = (Ctl.on("sprint") or Ctl.touch_held.get("sprint", false)) and m > .5 and !aiming and !crouched and stamina > .02
	stamina = clampf(stamina + (-dt * .07 if sprinting else dt * .16), 0, 1)
	var sp := 0.0
	if m > .08: sp = 1.55 if m < .55 else 3.7
	if sprinting: sp = 6.3
	if crouched: sp = minf(sp, 1.6)
	if aiming: sp = minf(sp, 1.75)
	ground_move(w.normalized() * sp, dt)
	# caida
	if !is_on_floor(): fall_v = minf(fall_v, velocity.y)
	else:
		if fall_v < -11.0: take_damage((-fall_v - 10) * 9, null); rig.act("Jump_Land" if false else "Roll", true, 1.4)
		fall_v = 0
	if Ctl.tap("jump") and is_on_floor() and jump_cd <= 0:
		if aiming and m > .3: # esquive rodando
			roll_d = w.normalized(); roll_t = .75; facing = yaw_of(roll_d); rig.rotation.y = facing; set_crouch(true); rig.act("Roll", true, 1.9); rig.ik.busy = .75; aiming = false; rig.ik.aim_t = 0; jump_cd = .9; return
		if _try_vault(w if m > .2 else flat_fwd()): return
		velocity.y = 5.0; jump_cd = .6; set_crouch(false)
	var firing := Ctl.on("fire")
	if weapon == "punos":
		if firing: melee(Basis(Vector3.UP, Game.cam.yaw) * Vector3.FORWARD if m < .1 else flat_fwd())
	elif firing: blind_t = .9 # disparo de cadera: levanta el arma y mira al frente
	blind_t -= dt
	var raise := aiming or blind_t > 0
	rig.ik.aim_t = 1.0 if raise else 0.0
	rig.ik.ads = move_toward(rig.ik.ads, 1.0 if aiming else 0.0, dt * 7)
	rig.ik.lean = lerpf(rig.ik.lean, 0, .2); rig.ik.bow = 0
	if raise or Game.cam.fps_mode: face(Game.cam.yaw, dt, 18)
	elif m > .1: face(yaw_of(w), dt)
	_aim_ik()
	if raise and weapon != "punos": _shoot(firing, 1.0 if aiming else 2.4)
	loco(dt)

func _aim_ik():
	rig.ik.yaw = clampf(wrapf(Game.cam.yaw - facing, -PI, PI), -1.3, 1.3)
	var p = Game.cam.pit if false else 0.0
	var t := aim_point()
	if Game.cam.fps_mode: p = Game.cam.pit
	else:
		var d := t - (global_position + Vector3(0, 1.45 if !crouched or popped else .95, 0))
		p = atan2(d.y, Vector2(d.x, d.z).length())
		if d.length() > 2: rig.ik.yaw = clampf(wrapf(yaw_of(d) - facing, -PI, PI), -1.3, 1.3)
	rig.ik.pitch = clampf(p, -1.1, 1.1)

var semi := false
func _shoot(firing: bool, spread: float):
	if !firing: semi = false; return
	if rig.ik.aim < .85 and !Game.cam.fps_mode: return
	var W := wdata()
	if semi and !W.auto: return
	if !can_fire(): return
	semi = true
	var t := aim_point()
	var mv := 1.0 + Vector2(velocity.x, velocity.z).length() * .25
	if fire_at(t, spread * mv * (.8 if crouched else 1.0)):
		regen_t = minf(regen_t, 3)
		Game.cam.kick.y += W.recoil * .012; Game.cam.pit += W.recoil * .006; Game.cam.yaw += randf_range(-1, 1) * W.recoil * .004
		Game.cam.shake(.12 + W.recoil * .12)
		if Game.cam.hover: hit_mark = .18
		if Game.police: Game.police.shot_fired(self)

## ---------- COBERTURA ----------
func _swap_target() -> Dictionary:
	var c: CamRig = Game.cam; var a := global_position + Vector3(0, .6, 0)
	var f := c.forward(); f.y = 0; f = f.normalized()
	var best := {}; var bs := 1e9
	for k in [-3, -2, -1, 0, 1, 2, 3]:
		var d := f.rotated(Vector3.UP, k * .11)
		var h := Combat.ray(a, a + d * 15.0, 3, [get_rid()])
		if h.is_empty() or absf(h.normal.y) > .5: continue
		var n := Vector3(h.normal.x, 0, h.normal.z).normalized()
		var q: Vector3 = h.position + n * .5; q.y = global_position.y
		if q.distance_to(global_position) < 2.0: continue
		var p := Cover.probe(q, -n, 1.2)
		if p.is_empty(): continue
		p.dist = global_position.distance_to(p.pos)
		if p.dist + absf(k) * 1.5 < bs: bs = p.dist + absf(k) * 1.5; best = p
	return best

func _run_to_cover(dt: float, m: float):
	var d: Vector3 = run_cover.pos - global_position; d.y = 0
	if d.length() < .75: enter_cover(run_cover); run_cover = {}; return
	if Ctl.tap("jump") or (m > .6 and wish().normalized().dot(d.normalized()) < -.3): run_cover = {}; return
	run_cover.t = run_cover.get("t", 0.0) + dt
	if run_cover.t > 4: run_cover = {}; return
	sprinting = true; ground_move(d.normalized() * 6.0, dt, 20); face(yaw_of(d), dt); rig.ik.aim_t = 0; loco(dt)

func enter_cover(c: Dictionary):
	cover_on = true; cv = c; away_t = 0; corner_t = 0; pop = 0; popped = false; sprinting = false
	set_crouch(!c.tall)
	var t := Vector3(-c.n.z, 0, c.n.x)
	var f: Vector3 = Basis(Vector3.UP, Game.cam.yaw) * Vector3.FORWARD
	cv_side = 1.0 if f.dot(t) >= 0 else -1.0
	# elige el lado con borde mas cercano
	var e1 := Cover.edge(c.pos, c.n, t, 2.4); var e2 := Cover.edge(c.pos, c.n, -t, 2.4)
	if e1 < 90 or e2 < 90: cv_side = 1.0 if e1 <= e2 else -1.0
	Sfx.at("paso", global_position, -6, .7, 20)
func leave_cover():
	cover_on = false; popped = false; pop = 0; cv = {}; set_crouch(false); rig.ik.lean = 0; rig.position = Vector3.ZERO; Game.cam.side = 1

func _cover(dt: float, w: Vector3, m: float):
	var n: Vector3 = cv.n; var t := Vector3(-n.z, 0, n.x)
	# la superficie sigue ahi?
	var base: Vector3 = cv.pos
	var chk := Cover.probe(base, -n, .95)
	if chk.is_empty():
		leave_cover(); return
	cv.tall = chk.tall; cv.n = chk.n; n = chk.n; t = Vector3(-n.z, 0, n.x)
	base = Vector3(chk.pos.x, global_position.y, chk.pos.z)
	if Ctl.tap("jump"):
		if !cv.tall and w.dot(-n) > -.2 and _try_vault(-n): leave_cover(); return
		leave_cover(); return
	if Ctl.on("sprint") and m > .6 and w.normalized().dot(n) > -.2: leave_cover(); return
	# alejarse del muro
	if m > .6 and w.normalized().dot(n) > .72 and !aiming:
		away_t += dt
		if away_t > .22: leave_cover(); return
	else: away_t = 0
	var along := w.dot(t) if m > .12 else 0.0
	if absf(along) > .25: cv_side = signf(along)
	# en la camara, el lado hacia donde nos asomamos
	var camr := Basis(Vector3.UP, Game.cam.yaw).x
	var ss := signf(camr.dot(t * cv_side)); if ss == 0: ss = 1
	var camf := Basis(Vector3.UP, Game.cam.yaw) * Vector3.FORWARD
	Game.cam.side = ss
	var want := aiming or (Ctl.on("fire") and weapon != "punos")
	var e := Cover.edge(base, n, t * cv_side, 1.4)
	cv_edge = e
	var off := Vector3.ZERO; var can := true; var over := false
	if want:
		if camf.dot(n) > .35: can = true # apunta hacia fuera del muro: sin asomarse
		elif !cv.tall and (e > .55 or camf.dot(-n) > .5): over = true
		elif e < 90: off = t * cv_side * (e + .48)
		else:
			var e2 := Cover.edge(base, n, -t * cv_side, 1.4)
			if e2 < 90: cv_side = -cv_side; off = t * cv_side * (e2 + .48)
			elif cv.tall: can = false
			else: over = true
	if !can: want = false; prompt = "Acércate a la esquina para asomarte"
	pop = move_toward(pop, 1.0 if want else 0.0, dt * (5.0 if aiming else 6.5))
	popped = pop > .45 and (over or !cv.tall)
	# mover
	var mv := 0.0
	if !want and absf(along) > .2:
		if e > .28 or e > 90: mv = signf(along) * (1.5 if !cv.tall else 1.7)
		else:
			corner_t += dt
			if corner_t > .28: _corner(base, n, t * cv_side)
	else: corner_t = 0
	if mv != 0:
		base += t * mv * dt
		# obstaculo lateral: cambia de superficie en rincon interior
		var side := Combat.ray(base + Vector3(0, .6, 0), base + Vector3(0, .6, 0) + t * signf(mv) * .42, 3, [get_rid()])
		if side and absf(side.normal.y) < .5:
			var c2 := Cover.probe(base, t * signf(mv), .8)
			if !c2.is_empty(): cv = c2; return
			base -= t * mv * dt; mv = 0
	cv.pos = base
	var goal := base + off * smoothstep(0, 1, pop)
	var dv := goal - global_position; dv.y = 0
	ground_move((dv / dt).limit_length(4.5 if want or pop > 0 else 3.2), dt, 90)
	set_crouch(!cv.tall and !(over and pop > .3))
	# postura
	rig.ik.ads = move_toward(rig.ik.ads, 1.0 if aiming else 0.0, dt * 7)
	if want and pop > .3:
		face(Game.cam.yaw, dt, 16); rig.ik.aim_t = 1
		rig.ik.lean = lerpf(rig.ik.lean, -ss * .22 if !over else 0.0, .2)
		_aim_ik(); _shoot(Ctl.on("fire"), 1.0 if aiming else 2.8)
		rig.play("Idle_Loop" if !crouched else "Crouch_Idle_Loop")
	else:
		rig.ik.aim_t = 0; rig.ik.lean = lerpf(rig.ik.lean, 0, .2)
		if !Ctl.on("fire") and !aiming: semi = false
		if absf(mv) > 0:
			face(yaw_of(t * signf(mv)), dt, 12)
			rig.play("Crouch_Fwd_Loop" if crouched else "Walk_Loop", 1.15)
			step_d += absf(mv) * dt
			if step_d > .8: step_d = 0; Sfx.at("paso", global_position, -18, 1, 15)
		else:
			# espalda al muro, mirando hacia el borde
			face(yaw_of((n * (1.0 if cv.tall else .55) + t * cv_side * .8).normalized()), dt, 9)
			rig.play("Crouch_Idle_Loop" if crouched else "Idle_Loop")
	var near := _swap_target() if Engine.get_physics_frames() % 12 == 0 else {}
	if Engine.get_physics_frames() % 12 == 0: swap_hint = near
var swap_hint := {}

func _corner(base: Vector3, n: Vector3, s: Vector3):
	# rodea una esquina exterior: busca la cara contigua
	corner_t = 0
	var p := base + s * (cv_edge + .55) - n * (Cover.GAP + .45)
	var h := Cover.probe(p, -s, 1.1)
	if h.is_empty(): return
	if Combat.ray(global_position + Vector3(0, .6, 0), base + s * (cv_edge + .5) + Vector3(0, .6, 0), 3, [get_rid()]): return
	cv = h

## ---------- SALTAR OBSTACULOS ----------
func _try_vault(d: Vector3) -> bool:
	d.y = 0; d = d.normalized()
	var a := global_position
	var h := Combat.ray(a + Vector3(0, .5, 0), a + Vector3(0, .5, 0) + d * 1.25, 3, [get_rid()])
	if h.is_empty(): return false
	if Combat.ray(a + Vector3(0, 1.45, 0), a + Vector3(0, 1.45, 0) + d * 1.5, 3, [get_rid()]): return false
	# punto de aterrizaje tras el obstaculo
	for L in [1.5, 2.1, 2.9, 3.6]:
		var q: Vector3 = a + d * L
		var g := Combat.ray(q + Vector3(0, 1.9, 0), q - Vector3(0, 1.2, 0), 3, [get_rid()])
		if g.is_empty(): continue
		if absf(g.position.y - a.y) < .35:
			if Combat.ray(a + Vector3(0, 1.5, 0), q + Vector3(0, 1.5, 0), 3, [get_rid()]): return false
			tween_move = {"a": a, "b": g.position, "t": 0.0, "d": .38 + L * .12, "h": maxf(.75, 1.0)}
			facing = yaw_of(d); rig.rotation.y = facing; rig.play("Jump_Loop", 1, .1); rig.ik.aim_t = 0
			return true
	return false
func _vault(dt: float):
	tween_move.t += dt
	var k: float = clampf(tween_move.t / tween_move.d, 0, 1)
	global_position = tween_move.a.lerp(tween_move.b, k) + Vector3(0, sin(k * PI) * tween_move.h, 0)
	rig.ik.bow = sin(k * PI) * .5
	if k >= 1: tween_move = {}; velocity = Vector3.ZERO; jump_cd = .25; rig.ik.bow = 0; Sfx.at("paso", global_position, -3, .8, 20)

## ---------- VEHICULOS ----------
func _context():
	prompt = ""
	if Engine.get_physics_frames() % 6 != 0:
		if near_v and !is_instance_valid(near_v): near_v = null
	else:
		near_v = null; var bd := 3.4
		for v in Game.traffic.vehicles_near(global_position, 8):
			if v.dead or v.has_meta("locked"): continue
			var l: Vector3 = v.global_transform.affine_inverse() * global_position
			var dx := maxf(0, absf(l.x) - v.sp.W / 2); var dz := maxf(0, absf(l.z) - v.sp.L / 2)
			var d := Vector2(dx, dz).length()
			if d < minf(bd, 2.0) and v.linear_velocity.length() < 9: bd = d; near_v = v
	if near_v: prompt = "Subir" if near_v.ai.is_empty() else "Robar vehículo"

func begin_enter(v: Vehicle):
	if cover_on: leave_cover()
	set_crouch(false); aiming = false; rig.ik.aim_t = 0
	Game.traffic.claim(v)
	v.driver = self # bloquea el freno de la IA
	v.throttle = 0; v.brake = 1
	var left := v.door_pos(true)
	enter = {"v": v, "t": 0.0, "s": 0, "left": true, "timeout": 0.0}
	if Combat.ray(chest(), left + Vector3(0, 1.1, 0), 3, [get_rid(), v.get_rid()]) and v.kind != "moto": enter.left = false
func _entering(dt: float):
	var v: Vehicle = enter.v
	if !is_instance_valid(v) or v.dead: enter = {}; return
	v.throttle = 0; v.brake = 1; v.steer = 0
	enter.t += dt; enter.timeout += dt
	var dp := v.door_pos(enter.left); dp.y = global_position.y
	if enter.s == 0:
		if Ctl.move.length() > .9 and enter.t > .5: enter = {}; v.driver = null; return
		var d := dp - global_position
		# rodea el vehiculo si la puerta queda al otro lado
		var l := v.global_transform.affine_inverse() * global_position
		var sx := -1.0 if enter.left else 1.0
		if l.x * sx < v.sp.W / 2 and absf(l.z) < v.sp.L / 2 + .6:
			var zz: float = signf(l.z if absf(l.z) > .01 else 1.0) * (v.sp.L / 2 + .8)
			if absf(l.z) < v.sp.L / 2 + .35: d = v.global_transform * Vector3(signf(l.x) * (v.sp.W / 2 + .6), 0, zz) - global_position
			else: d = v.global_transform * Vector3(sx * (v.sp.W / 2 + .6), 0, zz) - global_position
		d.y = 0
		if (dp - global_position).length() < .45 or enter.timeout > 3.2:
			enter.s = 1; enter.t = 0.0; v.door(enter.left, true); Sfx.at("puerta", dp, -2, 1, 40)
			var had: bool = v.has_meta("npc")
			if had: v.remove_meta("npc"); Game.crowd.eject(v, enter.left); Game.police.report("robo", global_position)
		else: ground_move(d.normalized() * 4.2, dt, 30); face(yaw_of(d), dt, 14); loco(dt)
	elif enter.s == 1:
		velocity = Vector3.ZERO; face(v.global_rotation.y + (-PI / 2 if enter.left else PI / 2), dt, 12)
		rig.play("Idle_Loop"); rig.ik.bow = minf(.9, enter.t * 2.2)
		global_position = global_position.lerp(dp, .2)
		if enter.t > .42: rig.ik.bow = 0; enter.s = 2; enter.t = 0.0; _sit(v)
	elif enter.s == 2:
		if enter.t > .28: v.door(enter.left, false); Sfx.at("puerta", dp, -3, .85, 40); enter = {}
func _sit(v: Vehicle):
	velocity = Vector3.ZERO
	seat_in(v)
	rig.set_gun("")
	v.to_phys(); v.driver = self; v.ai = {}; Game.cam.idle_look = 5
	Game.data.stats.autos += 1
	Sfx.at("arranque", v.global_position, -2, 1, 40)
	if Game.hud: Game.hud.vehicle_name(v)
	if Game.missions: Game.missions.on_enter(v)

func _drive(dt: float):
	var v := vehicle
	global_position = v.global_position
	if !is_instance_valid(v): return
	if Ctl.tap("view"): Game.cam.toggle()
	if Ctl.tap("swap"): next_weapon(); rig.set_gun("")
	if Ctl.tap("reload"): start_reload()
	Ctl.tap("jump"); Ctl.tap("cover"); Ctl.tap("crouch")
	var g := Ctl.on("gas"); var b := Ctl.on("brake")
	v.steer = -Ctl.steer
	v.hand = Ctl.on("hand")
	if g and !b: v.throttle = move_toward(v.throttle, 1, dt * 4); v.brake = 0.0 if v.spd > -1 else .8
	elif b:
		if v.spd > 1.2: v.brake = 1; v.throttle = 0
		else: v.brake = 0; v.throttle = -.55
	else: v.throttle = 0; v.brake = .06
	if Ctl.on("horn"): v.honk()
	Game.data.stats.km += absf(v.spd) * dt / 1000.0
	# disparar desde el vehiculo con armas cortas
	var can := weapon in ["pistola", "sub"] and v.kind != "bus"
	aiming = can and (Ctl.on("aim") or Ctl.on("fire"))
	if aiming and Ctl.on("fire") and can_fire():
		if !(semi and !wdata().auto):
			semi = true; var t := aim_point()
			if mag.get(weapon, 0) <= 0: start_reload()
			else:
				mag[weapon] -= 1; fire_cd = wdata().rate * 1.2
				var m := v.global_transform * (v.seat_pos() + Vector3(-.55, .45, -.2))
				Combat.shoot(self, m, (t - m).normalized(), weapon, 2.0)
				Game.cam.shake(.15); Game.police.shot_fired(self)
				if Game.cam.hover: hit_mark = .18
	if !Ctl.on("fire"): semi = false
	if v.global_position.y < -3: v.global_position.y = 2
	if Ctl.tap("use"):
		if Game.missions and Game.missions.interact(): return
		if v.linear_velocity.length() < 9: exit_vehicle()
func exit_vehicle(force := false):
	var v := vehicle
	if v == null: return
	var best := Vector3.INF
	for l in [true, false]:
		var p := v.door_pos(l)
		var q := PhysicsShapeQueryParameters3D.new(); var s := CapsuleShape3D.new(); s.radius = .27; s.height = 1.5
		q.shape = s; q.transform = Transform3D(Basis(), p + Vector3(0, 1.05, 0)); q.collision_mask = 3; q.exclude = [v.get_rid()]
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(): best = p; v.door(l, true); break
	if best == Vector3.INF: best = v.global_position + Vector3(0, v.sp.H + .3, 0)
	var g := Combat.ray(best + Vector3(0, 1.5, 0), best - Vector3(0, 3, 0), 1)
	if g: best.y = g.position.y + .03
	v.throttle = 0; v.brake = 1; v.steer = 0; v.hand = false; v.driver = null; v.still = 0
	unseat(best, v.global_rotation.y); rig.set_gun(weapon); exit_cd = .5
	Sfx.at("puerta", best, -2, 1, 40)
	var vv := v
	get_tree().create_timer(.7).timeout.connect(func():
		if is_instance_valid(vv): vv.door(true, false); vv.door(false, false))
	if Game.missions: Game.missions.on_exit(v)

func loco(dt): super(dt)
func idle_clip() -> String: return "Idle_Talking_Loop" if talk else "Idle_Loop"
func take_damage(d: float, who, pos := Vector3.ZERO, dir := Vector3.ZERO, head := false):
	if god or frozen: return
	super(d * (.55 if vehicle else .8), who, pos, dir, head)
	regen_t = 0; hurt_t = .8; hurt_dir = -dir
	Game.cam.shake(minf(.5, d * .02)); Input.vibrate_handheld(35)
func die(who):
	if vehicle: 
		var v := vehicle; exit_vehicle(true); v.driver = null
	if cover_on: leave_cover()
	cancel_enter(); run_cover = {}; tween_move = {}; aiming = false
	super(who); rig.ik.hide_head = false
	died.emit()
func revive(p: Vector3, y := 0.0):
	dead = false; hp = 100; collision_layer = 8; set_crouch(false); rig.ik.busy = 0; rig.ik.hide_head = false; velocity = Vector3.ZERO; fall_v = 0
	global_position = p; facing = y; rig.rotation.y = y; Game.cam.yaw = y; rig.play("Idle_Loop", 1, 0); equip(weapon); reset_physics_interpolation()
func cancel_enter():
	if !enter.is_empty() and is_instance_valid(enter.v) and vehicle == null and enter.v.driver == self: enter.v.driver = null
	enter = {}
func teleport(p: Vector3, y := 0.0):
	cancel_enter()
	if vehicle: exit_vehicle(true)
	if cover_on: leave_cover()
	enter = {}; run_cover = {}; tween_move = {}; velocity = Vector3.ZERO
	global_position = p; facing = y; rig.rotation.y = y; Game.cam.yaw = y; Game.cam.pit = -.1; fall_v = 0; reset_physics_interpolation()
func vehicle_exploded():
	if god: exit_vehicle(true); return
	exit_vehicle(true); take_damage(500, null)
