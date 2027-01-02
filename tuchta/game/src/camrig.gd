class_name CamRig extends Camera3D
## Camara en 1a y 3a persona, a pie, en cobertura y en vehiculo.
var yaw := 0.0
var pit := -.12
var fps_mode := false
var zoom := 1.0
var dist := 3.4
var off := Vector3(.42, 1.55, 0)
var shake_ := 0.0
var idle_look := 9.0
var kick := Vector2.ZERO
var bob := 0.0
var fov_t := 62.0
var cine: Dictionary = {}      # cinematica: {a,b,ta,tb,t,d}
var sphere := SphereShape3D.new()
var side := 1.0                # hombro
var vy := 0.0
var hover = null               # personaje bajo la mira
var hover_t := 0.0

func _ready():
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	near = .06; far = Game.q(700.0, 1100.0, 1700.0); fov = 62; current = true
	sphere.radius = .16
	Game.cam = self; fps_mode = Game.cfg.fps
func shake(a: float): shake_ = minf(1.3, maxf(shake_, a))
func forward() -> Vector3: return -(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pit)).z
func toggle(): fps_mode = !fps_mode; Game.cfg.fps = fps_mode; Game.store_cfg()

func look_input(d: Vector2, aiming: bool):
	if d == Vector2.ZERO: return
	var s: float = .0042 * Game.cfg.sens * (Game.cfg.aim_sens if aiming else 1.0) * fov / 62.0
	if aiming and Game.cfg.assist and hover != null: s *= .55
	yaw = wrapf(yaw - d.x * s, -PI, PI)
	pit = clampf(pit + d.y * s * (1.0 if Game.cfg.inv else -1.0), -1.25, 1.15)
	idle_look = 0

func _process(dt: float):
	var P: Player = Game.player
	idle_look += dt
	shake_ = move_toward(shake_, 0, dt * 2.2)
	kick = kick.lerp(Vector2.ZERO, minf(1, dt * 9))
	if !cine.is_empty():
		_cine(dt); return
	if P == null or !P.is_inside_tree(): return
	var aiming := P.aiming
	look_input(Ctl.look, aiming); Ctl.look = Vector2.ZERO
	var B := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pit)
	var tr := P.get_global_transform_interpolated()
	var ft := 62.0
	if P.vehicle:
		_vehicle(P, dt, aiming); _finish(dt); return
	var eye_h := 1.0 if (P.crouched and !P.popped) else 1.58
	vy = lerpf(vy, eye_h, minf(1, dt * 9))
	if fps_mode and !P.dead:
		var e := P.rig.skel.get_global_transform_interpolated() * P.rig.ik.eye.origin
		bob = lerpf(bob, 1.0, .1)
		# el ojo sigue a la cabeza (balanceo real), suavizado en altura
		var base := tr.origin + Vector3(0, vy + .04, 0)
		e = e.lerp(Vector3(base.x, e.y, base.z), .35)
		global_transform = Transform3D(B, e)
		if aiming: ft = float(P.wdata().get("zoom", 48.0))
		else: ft = 72.0
	else:
		var d := 3.3 * zoom; var o := Vector3(.38 * side, 0, 0)
		if aiming:
			d = 1.55; o = Vector3(.52 * side, .08, 0); ft = float(P.wdata().get("zoom", 46.0)) if P.weapon == "largo" else 50.0
			if P.weapon == "largo": d = .3; o = Vector3(.15, .12, 0)
		elif P.cover_on: d = 2.9; o = Vector3(.55 * side, .12, 0)
		elif P.sprinting: d = 3.7 * zoom; ft = 66
		off = off.lerp(o, minf(1, dt * 10)); dist = lerpf(dist, d, minf(1, dt * 10))
		var piv := tr.origin + Vector3(0, vy + .08, 0)
		var p1 := _sweep(piv, piv + B * Vector3(off.x, off.y, 0), P)
		var p2 := _sweep(p1, p1 + B * Vector3(0, 0, dist), P)
		global_transform = Transform3D(B, p2)
	fov_t = ft
	P.rig.body.transparency = 0.0
	if !fps_mode:
		var dd := global_position.distance_to(tr.origin + Vector3(0, 1.3, 0))
		P.rig.visible = dd > .55 and !(P.weapon == "largo" and aiming)
	else: P.rig.visible = !(P.weapon == "largo" and aiming)
	_finish(dt)

func _vehicle(P: Player, dt: float, aiming: bool):
	var v := P.vehicle
	var t := v.get_global_transform_interpolated()
	var vyaw := t.basis.get_euler().y
	var sp := v.linear_velocity.length()
	P.rig.visible = true
	if fps_mode:
		# interior: la camara gira con el auto; la mirada es relativa
		if idle_look > 1.0 and !aiming: yaw = lerp_angle(yaw, vyaw, minf(1, dt * 5)); pit = lerpf(pit, -.10, minf(1, dt * 3))
		elif v.angular_velocity.length() > .02: yaw += v.angular_velocity.y * dt
		var rel := Basis(Vector3.UP, yaw - vyaw) * Basis(Vector3.RIGHT, pit)
		var s := v.seat_pos()
		var e := s + Vector3(0, .62 if v.kind != "moto" else .72, -.10 if v.kind != "moto" else -.25)
		global_transform = Transform3D(t.basis.orthonormalized() * rel, t * e)
		fov_t = 74.0 if !aiming else 60.0
	else:
		if idle_look > 1.1 and sp > 2.0 and !aiming:
			var back := v.linear_velocity.dot(-t.basis.z) < -1.5
			yaw = lerp_angle(yaw, vyaw + (PI if back else 0.0), minf(1, dt * (1.2 + sp * .07)))
			pit = lerpf(pit, -.16, minf(1, dt * 1.6))
		var L: float = v.sp.L
		var d := (L * .55 + 3.6 + sp * .035) * zoom; var h: float = v.sp.H * .62 + .75
		if aiming: d *= .72
		dist = lerpf(dist, d, minf(1, dt * 5))
		var B := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pit)
		var piv := t.origin + Vector3(0, h, 0) + (B.x * .7 if aiming else Vector3.ZERO)
		global_transform = Transform3D(B, _sweep(piv, piv + B.z * dist, P))
		fov_t = clampf(64.0 + sp * .38, 64, 82) if !aiming else 54.0

func _finish(dt: float):
	fov = lerpf(fov, fov_t, minf(1, dt * 11))
	if kick != Vector2.ZERO: rotate_object_local(Vector3.RIGHT, kick.y)
	if shake_ > .01:
		var s := shake_ * shake_ * .05; var t := Time.get_ticks_msec() * .001
		rotate_object_local(Vector3.FORWARD, sin(t * 47) * s); rotate_object_local(Vector3.RIGHT, sin(t * 39 + 1) * s)
	if Game.world: Game.world.focus = global_position if Game.player == null else Game.player.global_position
	AudioServer.get_bus_count()

func _sweep(a: Vector3, b: Vector3, P: Player) -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere; q.transform = Transform3D(Basis(), a); q.motion = b - a; q.collision_mask = 3
	var ex: Array[RID] = [P.get_rid()]
	if P.vehicle: ex.append(P.vehicle.get_rid())
	q.exclude = ex
	var r := get_world_3d().direct_space_state.cast_motion(q)
	return a + (b - a) * (r[0] if r.size() > 0 else 1.0)

## --- cinematicas: recorre de a->b mirando ta->tb
func play_shot(a: Vector3, b: Vector3, ta: Vector3, tb: Vector3, d: float, f := 45.0):
	cine = {"a": a, "b": b, "ta": ta, "tb": tb, "t": 0.0, "d": d}; fov = f; fov_t = f
func end_cine():
	cine = {}
	if Game.player: yaw = Game.player.facing; pit = -.1
func _cine(dt: float):
	cine.t += dt
	var k := smoothstep(0.0, 1.0, clampf(cine.t / cine.d, 0, 1))
	look_at_from_position(cine.a.lerp(cine.b, k), cine.ta.lerp(cine.tb, k))
	fov = fov_t
	if shake_ > .01: rotate_object_local(Vector3.FORWARD, sin(Time.get_ticks_msec() * .04) * shake_ * .03)
