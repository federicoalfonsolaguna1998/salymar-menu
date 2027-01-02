class_name Fx extends Node3D
## Efectos con reserva de objetos (sin crear nodos al disparar).
var mats := {}
var pool := {}
var decals: Array[MeshInstance3D] = []
var di := 0
var tracers: Array[MeshInstance3D] = []
var ti := 0
var flash_l: OmniLight3D
var flashes: Array[MeshInstance3D] = []
var fi := 0
var boom_l: OmniLight3D

func _ready():
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mats.smoke = pmat("smoke.png", false); mats.glow = pmat("glow.png", true); mats.fire = pmat("smoke.png", true)
	for n in {"dust": 10, "blood": 8, "spark": 10, "puff": 14, "boom": 3, "boomfire": 3, "glass": 6}:
		pool[n] = [0, []]
		for k in {"dust": 10, "blood": 8, "spark": 10, "puff": 14, "boom": 3, "boomfire": 3, "glass": 6}[n]:
			var p := _mk(n); add_child(p); pool[n][1].append(p)
	var hm := StandardMaterial3D.new()
	hm.albedo_texture = load("res://tex/hole.png"); hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; hm.render_priority = 1
	var hq := QuadMesh.new(); hq.size = Vector2(.16, .16)
	for k in Game.q(24, 48, 90):
		var d := MeshInstance3D.new(); d.mesh = hq; d.material_override = hm; d.visible = false; d.cast_shadow = 0; d.visibility_range_end = 40
		add_child(d); decals.append(d)
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tm.albedo_color = Color(1, .82, .45, .75); tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var bm := BoxMesh.new(); bm.size = Vector3(.018, .018, 1)
	for k in 12:
		var t := MeshInstance3D.new(); t.mesh = bm; t.material_override = tm; t.visible = false; t.cast_shadow = 0
		add_child(t); tracers.append(t)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.albedo_texture = load("res://tex/muzzle.png"); fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; fm.billboard_keep_scale = true
	for k in 6:
		var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(.42, .42); m.mesh = q; m.material_override = fm; m.visible = false; m.cast_shadow = 0
		add_child(m); flashes.append(m)
	flash_l = OmniLight3D.new(); flash_l.light_color = Color(1, .75, .4); flash_l.omni_range = 7; flash_l.light_energy = 0; add_child(flash_l)
	boom_l = OmniLight3D.new(); boom_l.light_color = Color(1, .6, .25); boom_l.omni_range = 30; boom_l.light_energy = 0; add_child(boom_l)

func pmat(t: String, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = load("res://tex/" + t); m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true
	if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

func _grad(a: Color, b: Color) -> Gradient:
	var g := Gradient.new(); g.colors = PackedColorArray([a, b]); g.offsets = PackedFloat32Array([0, 1]); return g
func _curve(a: float, b: float) -> Curve:
	var c := Curve.new(); c.max_value = maxf(a, b); c.add_point(Vector2(0, a)); c.add_point(Vector2(1, b)); return c

func _mk(n: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false; p.one_shot = true; p.explosiveness = .95; p.local_coords = false
	var q := QuadMesh.new(); q.size = Vector2(.3, .3); p.mesh = q; p.cast_shadow = 0
	p.direction = Vector3.BACK; p.spread = 28
	match n:
		"dust":
			p.amount = 7; p.lifetime = .6; p.initial_velocity_min = .6; p.initial_velocity_max = 2.4; p.gravity = Vector3(0, -1, 0); p.scale_amount_curve = _curve(.5, 2.2); p.color_ramp = _grad(Color(.72, .68, .6, .7), Color(.7, .66, .6, 0)); q.material = mats.smoke
		"blood":
			p.amount = 9; p.lifetime = .45; p.initial_velocity_min = .8; p.initial_velocity_max = 2.8; p.gravity = Vector3(0, -7, 0); p.scale_amount_curve = _curve(.25, .7); p.color_ramp = _grad(Color(.36, .01, .01, .9), Color(.3, 0, 0, 0)); q.material = mats.smoke
		"spark":
			p.amount = 12; p.lifetime = .4; p.initial_velocity_min = 3; p.initial_velocity_max = 8; p.spread = 50; p.gravity = Vector3(0, -9, 0); p.scale_amount_curve = _curve(.28, .05); p.color_ramp = _grad(Color(1, .8, .4, 1), Color(1, .4, .1, 0)); q.material = mats.glow
		"glass":
			p.amount = 14; p.lifetime = .7; p.initial_velocity_min = 1; p.initial_velocity_max = 4; p.spread = 70; p.gravity = Vector3(0, -9, 0); p.scale_amount_curve = _curve(.12, .1); p.color_ramp = _grad(Color(.8, .95, 1, .9), Color(.8, .95, 1, .2)); q.material = mats.glow
		"puff":
			p.amount = 5; p.lifetime = 1.3; p.initial_velocity_min = .2; p.initial_velocity_max = 1.0; p.direction = Vector3.UP; p.gravity = Vector3(0, .5, 0); p.scale_amount_curve = _curve(1.2, 5.0); p.color_ramp = _grad(Color(1, 1, 1, .32), Color(1, 1, 1, 0)); q.material = mats.smoke
		"boom":
			p.amount = 26; p.lifetime = 3.4; p.initial_velocity_min = 1.5; p.initial_velocity_max = 7; p.direction = Vector3.UP; p.spread = 80; p.damping_min = 2; p.damping_max = 4; p.gravity = Vector3(0, 1.6, 0); p.scale_amount_curve = _curve(4, 17); p.color_ramp = _grad(Color(.13, .12, .11, .85), Color(.25, .24, .23, 0)); q.material = mats.smoke
		"boomfire":
			p.amount = 22; p.lifetime = .75; p.initial_velocity_min = 2; p.initial_velocity_max = 10; p.direction = Vector3.UP; p.spread = 85; p.damping_min = 4; p.damping_max = 8; p.gravity = Vector3(0, 3, 0); p.scale_amount_curve = _curve(5, 12); p.color_ramp = _grad(Color(1, .72, .28, 1), Color(.9, .2, .03, 0)); q.material = mats.fire
	return p

func emit(n: String, pos: Vector3, nrm := Vector3.UP, c := Color.WHITE):
	var e = pool[n]; var p: CPUParticles3D = e[1][e[0]]
	e[0] = (e[0] + 1) % e[1].size()
	p.global_position = pos
	if n in ["dust", "blood", "spark", "glass"] and nrm.length() > .1:
		p.global_basis = Basis.looking_at(-nrm, Vector3.UP if absf(nrm.y) < .95 else Vector3.RIGHT)
	p.color = c
	p.restart()
func sparks(pos: Vector3): emit("spark", pos)
func puff(pos: Vector3, c := Color(1, 1, 1, 1)): emit("puff", pos, Vector3.ZERO, c)

func hole(pos: Vector3, nrm: Vector3):
	var d := decals[di]; di = (di + 1) % decals.size()
	d.visible = true
	d.global_transform = Transform3D(Basis.looking_at(-nrm, Vector3.UP if absf(nrm.y) < .95 else Vector3.RIGHT), pos + nrm * .012)

func tracer(a: Vector3, b: Vector3):
	var L := a.distance_to(b)
	if L < 3: return
	var t := tracers[ti]; ti = (ti + 1) % tracers.size()
	var n := (b - a) / L; var ln := minf(L * .6, 9.0); var s := randf_range(.1, .4) * (L - ln)
	t.visible = true
	t.global_transform = Transform3D(Basis.looking_at(n, Vector3.UP if absf(n.y) < .95 else Vector3.RIGHT).scaled_local(Vector3(1, 1, ln)), a + n * (s + ln / 2))
	t.set_meta("t", .05)

func flash(pos: Vector3, big := 1.0):
	var m := flashes[fi]; fi = (fi + 1) % flashes.size()
	m.visible = true; m.global_position = pos; m.scale = Vector3.ONE * big * randf_range(.75, 1.15); m.set_meta("t", .045)
	flash_l.global_position = pos + Vector3(0, .15, 0); flash_l.light_energy = 3.0 * big

func smoke_on(par: Node3D, pos: Vector3, c: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14; p.lifetime = 2.0; p.local_coords = false; p.direction = Vector3.UP; p.spread = 14; p.initial_velocity_min = .8; p.initial_velocity_max = 1.8; p.gravity = Vector3(0, .8, 0)
	var q := QuadMesh.new(); q.size = Vector2(.4, .4); q.material = mats.smoke; p.mesh = q; p.cast_shadow = 0
	p.scale_amount_curve = _curve(1, 4.5); p.color_ramp = _grad(c, Color(c.r, c.g, c.b, 0)); p.position = pos
	par.add_child(p); return p
func fire_on(par: Node3D, pos: Vector3) -> CPUParticles3D:
	var p := smoke_on(par, pos, Color(1, .55, .15, .9))
	p.lifetime = .8; p.amount = 18; p.mesh.material = mats.fire; p.scale_amount_curve = _curve(2.2, .8); return p

func explosion(pos: Vector3):
	emit("boom", pos); emit("boomfire", pos); emit("spark", pos)
	boom_l.global_position = pos + Vector3.UP; boom_l.light_energy = 9
	Sfx.at("explosion", pos, 10)
	if Game.cam: Game.cam.shake(clampf(1.6 - Game.cam.global_position.distance_to(pos) / 45.0, 0, 1.2))

func _process(dt):
	for t in tracers + flashes:
		if t.visible:
			var l: float = t.get_meta("t", 0.0) - dt
			t.set_meta("t", l)
			if l <= 0: t.visible = false
	flash_l.light_energy = move_toward(flash_l.light_energy, 0, dt * 60)
	boom_l.light_energy = move_toward(boom_l.light_energy, 0, dt * 12)
