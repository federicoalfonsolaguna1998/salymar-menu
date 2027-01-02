class_name Traffic extends Node3D
## Transito vivo: grafo de carriles, semaforos, cesion de paso, conductores con caracter,
## autos estacionados (MultiMesh lejano -> vehiculo real cercano) y conduccion fisica de la IA.
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const CYCLE := 26.0
var cars: Array[Vehicle] = []        # con conductor de IA en carril o fisica
var loose: Array[Vehicle] = []       # abandonados / jugador / mision
var parked := {}                     # manzana -> datos
var lanes := {}                      # Vector4i -> Array[Vehicle] (0 = el primero)
var inter := {}                      # nodo -> Array de ocupantes
var pool := {}
var clock := 0.0
var density := 1.0
var far_cache := {}
var spawn_t := 0.0
var obs: Array = []
var drivers: Array[Rig] = []
var drv_t := 0.0
var lamp_mm: MultiMesh
var lamp_info: Array = []
var lamp_st := 0
var astar := AStar2D.new()
var enabled := true
var rng := RandomNumberGenerator.new()

func _ready():
	Game.traffic = self
	rng.randomize()
	_lights()
	for i in range(-7, 8):
		for j in range(-5, 6): astar.add_point(nid(Vector2i(i, j)), Vector2(CityData.cx(i), CityData.az(j)))
	for i in range(-7, 8):
		for j in range(-5, 6):
			if i < 7: astar.connect_points(nid(Vector2i(i, j)), nid(Vector2i(i + 1, j)))
			if j < 5: astar.connect_points(nid(Vector2i(i, j)), nid(Vector2i(i, j + 1)))
static func nid(n: Vector2i) -> int: return (n.x + 7) * 11 + n.y + 5
static func npos(n: Vector2i) -> Vector3: return Vector3(CityData.cx(n.x), 0, CityData.az(n.y))
static func inb(n: Vector2i) -> bool: return absi(n.x) <= 7 and absi(n.y) <= 5
static func d3(d: Vector2i) -> Vector3: return Vector3(d.x, 0, d.y)
static func rgt(d: Vector2i) -> Vector3: return Vector3(-d.y, 0, d.x)
## ancho de la via que recorre la direccion d desde el nodo n
static func width(n: Vector2i, d: Vector2i) -> float: return CityData.aw(n.y) if d.x != 0 else CityData.cw(n.x)
static func nlanes(n: Vector2i, d: Vector2i) -> int: return 2 if width(n, d) > 15 else 1
static func lane_off(n: Vector2i, d: Vector2i, l: int) -> float:
	var w := width(n, d)
	if w > 15: return 1.9 + l * 3.5
	return 1.95 if w > 11 else 1.95
static func lane_a(n: Vector2i, d: Vector2i, l: int) -> Vector3:
	return npos(n) + d3(d) * (width(n, Vector2i(d.y, d.x)) / 2 + 4.4) + rgt(d) * lane_off(n, d, l)
static func lane_b(n: Vector2i, d: Vector2i, l: int) -> Vector3:
	var m := n + d
	return npos(m) - d3(d) * (width(m, Vector2i(d.y, d.x)) / 2 + 4.4) + rgt(d) * lane_off(n, d, l)

## ---------- SEMAFOROS ----------
## 0 rojo 1 ambar 2 verde. eje 0 = norte-sur, 1 = este-oeste
func light(n: Vector2i, axis: int) -> int:
	var t := fposmod(clock + (n.x * 3.1 + n.y * 7.7), CYCLE)
	if axis == 1: t = fposmod(t + CYCLE / 2, CYCLE)
	return 2 if t < 9.6 else (1 if t < 11.8 else 0)
func _lights():
	var xs: Array = []; var ls: Array = []
	for i in range(-7, 8):
		for j in range(-5, 6):
			var n := Vector2i(i, j)
			if !CityData.signaled(i, j): continue
			for d in DIRS:
				if !inb(n - d): continue
				var p := npos(n) + d3(d) * (width(n, Vector2i(d.y, d.x)) / 2 + .9) + rgt(d) * (width(n, d) / 2 + .75) + Vector3(0, .15, 0)
				var t := Transform3D(Basis.looking_at(d3(d), Vector3.UP), p)
				xs.append(t)
				for h in [Vector3(-4.1, 5.29, .215), Vector3(0, 3.39, .215)]:
					for k in 3:
						ls.append(t * Transform3D(Basis(), h - Vector3(0, .29 * k, 0))); lamp_info.append([n, 0 if d.x == 0 else 1, k])
	var mm: MultiMeshInstance3D = Game.world.mmi(Game.world.get_prop("trafficlight"), xs, null, 190.0)
	mm.visibility_range_end = 0
	add_child(mm)
	var q := CylinderMesh.new(); q.top_radius = .105; q.bottom_radius = .105; q.height = .02; q.radial_segments = 10; q.rings = 0
	lamp_mm = MultiMesh.new(); lamp_mm.transform_format = MultiMesh.TRANSFORM_3D; lamp_mm.use_colors = true; lamp_mm.mesh = q; lamp_mm.instance_count = ls.size()
	for k in ls.size(): lamp_mm.set_instance_transform(k, ls[k] * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)); lamp_mm.set_instance_color(k, Color(.05, .05, .05))
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.disable_receive_shadows = true
	var mi := MultiMeshInstance3D.new(); mi.multimesh = lamp_mm; mi.material_override = m; mi.cast_shadow = 0; add_child(mi)
func _upd_lamps():
	# reparte la actualizacion en 8 pasos
	lamp_st = (lamp_st + 1) % 8
	for k in range(lamp_st, lamp_info.size(), 8):
		var L: Array = lamp_info[k]; var s := light(L[0], L[1])
		var on: bool = (L[2] == 0 and s == 0) or (L[2] == 1 and s == 1) or (L[2] == 2 and s == 2)
		var c: Color = [Color(1, .06, .04), Color(1, .62, .05), Color(.1, 1, .35)][L[2]]
		lamp_mm.set_instance_color(k, c * 1.6 if on else c * .07)

## ---------- RESERVA DE VEHICULOS ----------
func obtain(kind: String, col := "") -> Vehicle:
	var v: Vehicle
	if pool.has(kind) and pool[kind].size() > 0:
		v = pool[kind].pop_back()
		v.reset(col)
	else: v = Vehicle.create(kind, col)
	if v.get_parent() == null: add_child(v)
	return v
func place(v: Vehicle, t: Transform3D):
	v.global_transform = t; v.reset_physics_interpolation()
func recycle(v: Vehicle):
	if !is_instance_valid(v): return
	drop_lane(v); cars.erase(v); loose.erase(v)
	for r in drivers:
		if r.get_parent() == v: v.remove_child(r)
	if v.dead or v.has_meta("own") or v.smoke or v.driver is Actor: 
		v.queue_free(); return
	if !pool.has(v.kind): pool[v.kind] = []
	if pool[v.kind].size() > 5: v.queue_free(); return
	v.ai = {}; v.siren = false; v.driver = null
	if v.mode != Vehicle.M.PARK: v.set_mode(Vehicle.M.PARK)
	remove_child(v); pool[v.kind].append(v)
func claim(v: Vehicle):
	drop_lane(v); cars.erase(v)
	for k in parked:
		for e in parked[k].e: if e.v == v: e.v = null; e.gone = true
	if v not in loose: loose.append(v)
	for r in drivers:
		if r.get_parent() == v: v.remove_child(r)
	if v.mode == Vehicle.M.LANE: v.to_phys(v.linear_velocity)
func spawn(kind: String, p: Vector3, yaw: float, col := "") -> Vehicle:
	var v := obtain(kind, col)
	place(v, Transform3D(Basis(Vector3.UP, yaw), p))
	loose.append(v); return v
func all_near(p: Vector3, r: float) -> Array: return vehicles_near(p, r)
func vehicles_near(p: Vector3, r: float) -> Array:
	var out: Array = []; var r2 := r * r
	for L in [cars, loose]:
		for v in L: if is_instance_valid(v) and v.global_position.distance_squared_to(p) < r2: out.append(v)
	for k in parked:
		for e in parked[k].e: if e.v and is_instance_valid(e.v) and e.v.global_position.distance_squared_to(p) < r2: out.append(e.v)
	return out

## ---------- ESTACIONADOS ----------
static var _ip: ShaderMaterial
func far_mesh(kind: String) -> Mesh:
	if far_cache.has(kind): return far_cache[kind]
	if _ip == null:
		_ip = ShaderMaterial.new(); _ip.shader = Shader.new()
		_ip.shader.code = "shader_type spatial; void fragment(){ ALBEDO=COLOR.rgb*.92; METALLIC=.3; ROUGHNESS=.25; SPECULAR=.6; ALBEDO+=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.)*.06; }"
	var s: Node = load("res://veh/%s.glb" % kind).instantiate()
	var m: Mesh = s.get_node("Far").mesh.duplicate()
	for k in m.get_surface_count():
		var mt = m.surface_get_material(k); var n: String = mt.resource_name if mt else "misc"
		m.surface_set_material(k, _ip if n == "paint" else VMat.get_mat(n if n != "decal" else ("decal_truck" if kind == "truck" else "decal")))
	s.free(); far_cache[kind] = m; return m
func add_parked(k: Vector2i, list: Array):
	var r := RandomNumberGenerator.new(); r.seed = hash(k) + int(Game.world.hour / 4)
	var es: Array = []; var by := {}
	var nmax: int = Game.q(9, 14, 24)
	for t in list:
		if es.size() >= nmax and r.randf() < .7: continue
		var kind := "sedan"
		var ty := CityData.btype(k.x, k.y)
		if ty == "comandancia": kind = "patrol" if r.randf() < .6 else "polpickup"
		elif ty == "plaza_americas" and r.randf() < .2: kind = "sport"
		else: kind = ["sedan", "sedan", "hatch", "hatch", "hatch", "pickup", "suv", "vocho", "moto", "sedan", "pickup"][r.randi() % 11]
		var col: String = Vehicle.COLORS[r.randi() % Vehicle.COLORS.size()]
		if kind in ["patrol", "polpickup"]: col = ""
		es.append({"t": t, "kind": kind, "col": col, "v": null, "gone": false, "mm": null, "i": 0})
		if !by.has(kind): by[kind] = []
		by[kind].append(es[-1])
	var root := Node3D.new(); add_child(root)
	for kind in by:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = far_mesh(kind); mm.instance_count = by[kind].size()
		for i in by[kind].size():
			var e: Dictionary = by[kind][i]
			mm.set_instance_transform(i, e.t); mm.set_instance_color(i, Color(e.col if e.col != "" else "f4f6f8")); e.mm = mm; e.i = i
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.visibility_range_end = Game.q(130.0, 190.0, 280.0); root.add_child(n)
	parked[k] = {"n": root, "e": es}
func drop_parked(k):
	if !parked.has(k): return
	for e in parked[k].e: if e.v: recycle(e.v)
	parked[k].n.queue_free(); parked.erase(k)
var pk_t := 0.0
func _parked(dt: float, f: Vector3):
	pk_t -= dt
	if pk_t > 0: return
	pk_t = .12
	var R: float = Game.q(26.0, 36.0, 50.0); var made := false
	for k in parked:
		var near := CityData.block(k.x, k.y).grow(R + 16).has_point(Vector2(f.x, f.z))
		for e in parked[k].e:
			if e.gone: continue
			if e.v == null:
				if near and !made and e.t.origin.distance_squared_to(f) < R * R:
					made = true
					e.v = obtain(e.kind, e.col); place(e.v, e.t)
					e.mm.set_instance_transform(e.i, Transform3D(Basis().scaled(Vector3.ONE * .0001), e.t.origin - Vector3(0, 9, 0)))
			elif !is_instance_valid(e.v): e.v = null; e.gone = true
			elif e.t.origin.distance_squared_to(f) > (R + 14) * (R + 14):
				if e.v.mode == Vehicle.M.PARK and !e.v.has_meta("own"):
					e.t = e.v.global_transform
					e.mm.set_instance_transform(e.i, e.t); recycle(e.v); e.v = null
				elif e.v.global_position.distance_squared_to(f) > 90 * 90: recycle(e.v); e.v = null; e.gone = true

## ---------- APARICION ----------
func target_count() -> int:
	var h: float = Game.world.hour
	var busy := 1.0 if h > 6.5 and h < 21.5 else .55
	return int(Game.q(24, 40, 60) * density * busy)
func pick_kind(big: bool) -> String:
	var t := ["sedan", "sedan", "sedan", "hatch", "hatch", "hatch", "taxi", "taxi", "taxi", "pickup", "pickup", "suv", "suv", "vocho", "moto", "moto", "moto", "combi", "combi"]
	if big: t += ["combi", "bus", "bus", "truck", "truck", "sport"]
	return t[rng.randi() % t.size()]
func _spawn_one(f: Vector3, force_far: bool):
	var R: float = Game.q(150.0, 185.0, 240.0)
	var cam: Camera3D = Game.cam
	for tr in 14:
		var c0 := near_node(f); var sp := 1 if rng.randf() < .5 else 2
		var n := Vector2i(c0.x + rng.randi_range(-sp, sp), c0.y + rng.randi_range(-sp, sp)); var d: Vector2i = DIRS[rng.randi() % 4]
		if !inb(n) or !inb(n + d): continue
		if rng.randf() < .45 and n.y != 0 and n.x != 0: continue
		var l := rng.randi() % nlanes(n, d)
		var a := lane_a(n, d, l); var b := lane_b(n, d, l); var L := a.distance_to(b)
		var s := rng.randf_range(6, L - 14); var p := a.lerp(b, s / L)
		var ds := p.distance_to(f)
		if ds > R or ds < (70 if force_far else 22): continue
		if force_far and cam and ds < 140 and cam.is_position_in_frustum(p + Vector3.UP): continue
		var key := Vector4i(n.x, n.y, DIRS.find(d), l)
		var arr: Array = lanes.get(key, []); var idx := 0; var ok := true
		for c in arr:
			if absf(c.ai.s - s) < 13: ok = false
			if c.ai.s > s: idx += 1
		if !ok: continue
		var w := width(n, d)
		var v := obtain(pick_kind(w > 12))
		v.set_mode(Vehicle.M.LANE)
		v.ai = {"t": "lane", "n": n, "d": d, "l": l, "s": s, "v": 7.0, "a": a, "b": b, "len": L, "turn": null, "prev": null, "nd": null, "wait": 0.0, "p": _pers(), "brk": false, "gap": 99.0}
		v.set_meta("npc", 1)
		arr.insert(idx, v); lanes[key] = arr; cars.append(v)
		_pose(v); v.reset_physics_interpolation()
		return
func _pers() -> Dictionary:
	# caracter: prudente, normal, prisas, cafre
	match rng.randi() % 7:
		0: return {"v": .78, "g": 2.6, "h": .2, "amb": false}
		1, 2, 3: return {"v": 1.0, "g": 1.9, "h": .5, "amb": false}
		4, 5: return {"v": 1.2, "g": 1.5, "h": .9, "amb": true}
	return {"v": 1.42, "g": 1.2, "h": 1.5, "amb": true}

## ---------- SEGUIMIENTO DE CARRIL ----------
func drop_lane(v: Vehicle):
	if v.ai.get("n") == null: return
	var key := Vector4i(v.ai.n.x, v.ai.n.y, DIRS.find(v.ai.d), v.ai.l)
	if lanes.has(key): lanes[key].erase(v)
	for n in inter: inter[n].erase(v)
func _bez(t: Array, k: float) -> Vector3:
	return t[0].lerp(t[1], k).lerp(t[1].lerp(t[2], k), k)
func _pos(A: Dictionary, s: float) -> Vector3:
	# s relativo al tramo actual; negativo = tramo anterior
	if A.turn != null and s >= 0:
		if s <= A.tl: return _bez(A.turn, s / A.tl)
		return A.turn[2] + d3(A.nd) * (s - A.tl)
	if A.turn != null: return A.b + d3(A.d) * s
	if s < 0 and A.prev != null: return _bez(A.prev, clampf(1.0 + s / A.pl, 0, 1))
	return A.a + d3(A.d) * s
func _pose(v: Vehicle):
	var A := v.ai; var hb: float = v.sp.wheelbase * .5
	var f := _pos(A, A.s + hb); var r := _pos(A, A.s - hb); var d := f - r
	if d.length_squared() < .01: return
	d = d.normalized()
	var t := Transform3D(Basis.looking_at(d, Vector3.UP), (f + r) * .5)
	t.origin.y = .0
	if v.kind == "moto" and A.turn != null: t.basis = t.basis * Basis(Vector3.BACK, clampf(wrapf(atan2(d.x, d.z) - v.get_meta("ly", 0.0), -1, 1) * 9, -.35, .35))
	v.set_meta("ly", atan2(d.x, d.z))
	v.global_transform = t
	v.last_v = d * A.v; v.spd = A.v
	# ruedas
	v.roll += A.v / v.wr / 60.0
	var near: bool = Game.cam and v.global_position.distance_squared_to(Game.cam.global_position) < 1600
	if near:
		var st := 0.0
		if A.turn != null: st = clampf(-_turn_side(A) * .42 * sin(clampf(A.s / A.tl, 0, 1) * PI), -.5, .5)
		v.spin_wheels(st)
func _turn_side(A: Dictionary) -> float: # +1 derecha, -1 izquierda
	return signf(d3(A.nd).dot(rgt(A.d)))
func _choose(v: Vehicle):
	var A := v.ai; var m: Vector2i = A.n + A.d
	var ops: Array = []; var R := Vector2i(-A.d.y, A.d.x)
	for e in [[A.d, 5.0], [R, 2.2], [-R, 1.8]]:
		if !inb(m + e[0]): continue
		var w: float = e[1] * (width(m, e[0]) / 10.0)
		if v.kind in ["bus", "truck"] and width(m, e[0]) < 9: w *= .05
		if nlanes(A.n, A.d) == 2: # carril correcto para girar
			if e[0] == R and A.l == 0: w *= .05
			if e[0] == -R and A.l == 1: w *= .05
		ops.append([e[0], w])
	var s := 0.0; for o in ops: s += o[1]
	var x := rng.randf() * s
	for o in ops:
		x -= o[1]
		if x <= 0: A.nd = o[0]; break
	if A.nd == null: A.nd = ops[0][0]
	var nl := nlanes(m, A.nd)
	A.nl = 0 if nl == 1 else (A.l if A.nd == A.d else (1 if A.nd == R else 0))
func _conflict(m: Vector2i, v: Vehicle) -> bool:
	var A := v.ai; var left: bool = A.nd == Vector2i(A.d.y, -A.d.x)
	for o in inter.get(m, []):
		if !is_instance_valid(o) or o == v: continue
		if o.ai.get("nd") == null or o.ai.get("d") == null: return true
		if o.ai.d == A.d: continue
		if o.ai.d == -A.d:
			var ol: bool = o.ai.nd == Vector2i(o.ai.d.y, -o.ai.d.x)
			if left or ol: return true
			continue
		return true
	return false
func _can_go(v: Vehicle) -> bool:
	var A := v.ai; var m: Vector2i = A.n + A.d
	# no bloquear el cruce
	var key := Vector4i(m.x, m.y, DIRS.find(A.nd), A.nl); var arr: Array = lanes.get(key, [])
	if arr.size() > 0 and arr[-1].ai.get("s", 99.0) < v.sp.L + arr[-1].sp.L / 2 + 2.0 and A.wait < 20: return false
	if CityData.signaled(m.x, m.y):
		var L := light(m, 0 if A.d.x == 0 else 1)
		if L == 0: return false
		if L == 1 and !(A.p.amb and A.v > 6): return false
	if _conflict(m, v): return A.wait > 16 and inter.get(m, []).size() < 2
	return true
func _lane_step(v: Vehicle, dt: float):
	var A := v.ai; var hl: float = v.sp.L / 2
	var vmax: float = (13.0 if width(A.n, A.d) > 15 else 9.5) * A.p.v * (1.0 - .25 * Game.world.rain)
	if v.kind in ["bus", "truck"]: vmax *= .8
	var gap := 200.0; var lv := vmax
	if A.turn == null:
		var key := Vector4i(A.n.x, A.n.y, DIRS.find(A.d), A.l); var arr: Array = lanes[key]; var i := arr.find(v)
		if i > 0:
			var o: Vehicle = arr[i - 1]; gap = o.ai.s - o.sp.L / 2 - A.s - hl; lv = o.ai.v
		var rest: float = A.len - A.s - hl
		if rest < 30 and A.nd == null: _choose(v)
		if i <= 0 and rest < 26:
			var m: Vector2i = A.n + A.d
			if !A.has("ok"):
				if rest < maxf(3.0, A.v * 1.5) and _can_go(v): 
					if !CityData.signaled(m.x, m.y) and A.v > 4.5 and A.p.v < 1.3: gap = minf(gap, maxf(.4, rest)); lv = 2.0 # alto / cede el paso
					else:
						A.ok = true
						if !inter.has(m): inter[m] = []
						inter[m].append(v)
				else: gap = minf(gap, rest - .3); lv = 0.0
			if A.has("ok"): vmax = minf(vmax, 9.0 if A.nd == A.d else 5.0 + A.p.v)
	else:
		vmax = minf(vmax, 9.5 if A.nd == A.d else 4.6 + A.p.v)
		var key := Vector4i((A.n + A.d).x, (A.n + A.d).y, DIRS.find(A.nd), A.nl); var arr: Array = lanes.get(key, [])
		if arr.size() > 0: gap = A.tl - A.s + arr[-1].ai.s - arr[-1].sp.L / 2 - hl; lv = arr[-1].ai.v
		for o in inter.get(A.n + A.d, []): # mismo giro por delante
			if o != v and is_instance_valid(o) and o.ai.get("d") == A.d and o.ai.get("turn") != null and o.ai.get("l") == A.l and o.ai.s > A.s:
				var g: float = o.ai.s - A.s - hl - o.sp.L / 2
				if g < gap: gap = g; lv = o.ai.v
	# obstaculos dinamicos (jugador, peatones, autos sueltos)
	var g2 := _obstacle(v)
	if g2 < gap: gap = g2; lv = 0.0
	A.gap = gap
	var s0 := 1.6; var dv: float = A.v - lv
	var ss: float = s0 + maxf(0, A.v * A.p.g * .55 + A.v * dv / 6.5)
	var acc: float = 2.6 * (1.0 - pow(A.v / maxf(vmax, .5), 4) - pow(ss / maxf(gap, .25), 2))
	acc = clampf(acc, -9.0, 2.6)
	A.brk = acc < -.8 or A.v < .2
	A.v = maxf(0, A.v + acc * dt)
	if A.v < .15 and gap < 2.2: A.v = 0.0
	A.s += A.v * dt
	if A.v < .4:
		A.wait += dt
		if A.wait > 3.0 and rng.randf() < dt * .10 * A.p.h and g2 < 30: v.honk()
	else: A.wait = maxf(0, A.wait - dt * 4)
	# transiciones
	if A.turn == null and A.s >= A.len:
		if !A.has("ok"): A.s = A.len; A.v = 0.0
		else:
			var m: Vector2i = A.n + A.d; var e := lane_a(m, A.nd, A.nl); var c: Vector3
			if A.nd == A.d: c = (A.b + e) * .5
			else: c = Vector3(A.b.x, 0, e.z) if A.d.x == 0 else Vector3(e.x, 0, A.b.z)
			A.turn = [A.b, c, e]; A.tl = A.b.distance_to(e) if A.nd == A.d else (A.b.distance_to(c) + c.distance_to(e)) * .5 + A.b.distance_to(e) * .5
			A.s -= A.len
			lanes[Vector4i(A.n.x, A.n.y, DIRS.find(A.d), A.l)].erase(v)
	elif A.turn != null and A.s >= A.tl:
		var m: Vector2i = A.n + A.d
		if inter.has(m): inter[m].erase(v)
		A.s -= A.tl; A.prev = A.turn; A.pl = A.tl; A.turn = null; A.n = m; A.d = A.nd; A.l = A.nl; A.nd = null; A.erase("ok")
		A.a = lane_a(A.n, A.d, A.l); A.b = lane_b(A.n, A.d, A.l); A.len = A.a.distance_to(A.b)
		var key := Vector4i(A.n.x, A.n.y, DIRS.find(A.d), A.l)
		if !lanes.has(key): lanes[key] = []
		lanes[key].append(v)
	if A.turn == null and A.prev != null and A.s > v.sp.wheelbase: A.prev = null
	_pose(v)
func _obstacle(v: Vehicle) -> float:
	var t := v.global_transform; var f := -t.basis.z; var r := t.basis.x; var best := 200.0; var w: float = v.sp.W / 2; var hl: float = v.sp.L / 2
	for o in obs:
		var d: Vector3 = o[0] - t.origin
		var z = d.dot(f) - hl - o[1]
		if z > 24 or z < -hl: continue
		if absf(d.dot(r)) < w + o[1] * .9 + .25 and z < best and d.dot(f) > 0: best = maxf(z, .1)
	return best
func _build_obs():
	obs.clear()
	var P: Player = Game.player
	if P and !P.vehicle and !P.dead: obs.append([P.global_position, .5])
	for a in Actor.all:
		if a != P and !a.vehicle and !a.dead and a.get("on_road"): obs.append([a.global_position, .5])
	for L in [loose, cars]:
		for v in L:
			if is_instance_valid(v) and v.mode != Vehicle.M.LANE and (L == loose or v.ai.get("t") != "lane"):
				# tres circulos a lo largo del vehiculo
				var f: Vector3 = v.global_basis.z * v.sp.L * .33
				for k in [-1, 0, 1]: obs.append([v.global_position + f * k, v.sp.W * .55])

func _physics_process(dt: float):
	clock += dt
	var f: Vector3 = Game.player.global_position if Game.player else Game.world.focus
	_upd_lamps(); _build_obs(); _parked(dt, f)
	var R: float = Game.q(180.0, 215.0, 275.0)
	spawn_t -= dt
	if enabled and spawn_t < 0:
		spawn_t = .1
		if cars.size() < target_count(): _spawn_one(f, true)
	for v in cars.duplicate():
		if !is_instance_valid(v): purge(); continue
		var A: Dictionary = v.ai
		if A.is_empty(): cars.erase(v); loose.append(v); continue
		if A.t == "lane":
			_lane_step(v, dt)
			if (Engine.get_physics_frames() + v.get_instance_id()) % 40 == 0:
				var d = v.global_position.distance_to(f)
				if d > R or (d > R * .75 and cars.size() > target_count() + 2): recycle(v)
		else:
			_drive_ai(v, dt)
			if A.t in ["cont", "flee", "stop"] and v.global_position.distance_to(f) > R * .8: recycle(v)
	_contacts(dt); _drivers(dt)
	if Engine.get_physics_frames() % 50 == 0:
		for v in loose.duplicate():
			if !is_instance_valid(v): purge()
			elif v.driver == null and !v.owner_mission and v.global_position.distance_to(f) > 190 and loose.size() > 4: recycle(v)

func purge():
	cars.assign(cars.filter(func(x): return is_instance_valid(x))); loose.assign(loose.filter(func(x): return is_instance_valid(x)))
## ---------- CONTACTOS ----------
func _contacts(_dt: float):
	# vehiculos fisicos contra los de carril -> los suelta a la fisica antes del choque
	var phys: Array = []
	for L in [loose, cars]:
		for v in L: if is_instance_valid(v) and v.mode == Vehicle.M.PHYS and v.linear_velocity.length() > .8: phys.append(v)
	for v in phys:
		for o in cars:
			if o == v or o.mode != Vehicle.M.LANE: continue
			if _touch(v, o): release(o, true)
		for k in parked:
			for e in parked[k].e:
				if e.v and is_instance_valid(e.v) and e.v != v and e.v.mode == Vehicle.M.PARK and _touch(v, e.v): e.v.to_phys()
	for v in phys + cars:
		var sp: float = v.linear_velocity.length() if v.mode == Vehicle.M.PHYS else v.ai.get("v", 0.0)
		if sp < 2.5: continue
		var t: Transform3D = v.global_transform; var vel: Vector3 = v.linear_velocity if v.mode == Vehicle.M.PHYS else v.last_v
		for a in Actor.all:
			if a.dead or a.vehicle or a.global_position.distance_squared_to(t.origin) > 60: continue
			var l: Vector3 = t.affine_inverse() * (a.global_position + vel * .03)
			if absf(l.x) < v.sp.W / 2 + .22 and absf(l.z) < v.sp.L / 2 + .25 and absf(l.y) < 1.5 and a.get_meta("rt", 0) < Time.get_ticks_msec():
				if vel.normalized().dot((a.global_position - t.origin).normalized()) < .05: continue
				a.set_meta("rt", Time.get_ticks_msec() + 700)
				Sfx.at("golpe", a.global_position, 2, .7, 60)
				var who = v.driver if v.driver is Actor else null
				a.take_damage(maxf(0, sp - 1.5) * 9.0, who, a.global_position + Vector3.UP, vel.normalized(), false)
				a.velocity = vel * .75 + Vector3.UP * minf(4.0, sp * .28)
				if v.mode == Vehicle.M.LANE: v.ai.v *= .3
				if who == Game.player and who and a.faction == "civil": Game.police.report("atropello", a.global_position)
func _touch(a: Vehicle, b: Vehicle) -> bool:
	var d := b.global_position - a.global_position
	var R: float = (a.sp.L + b.sp.L) * .5 + 2.5
	if d.length_squared() > R * R: return false
	# SAT simple con 4 ejes, ampliado por la velocidad relativa
	var m := .18 + (a.linear_velocity - b.last_v).length() * .035
	for ax in [a.global_basis.x, a.global_basis.z, b.global_basis.x, b.global_basis.z]:
		var ra: float = absf(a.global_basis.x.dot(ax)) * a.sp.W / 2 + absf(a.global_basis.z.dot(ax)) * a.sp.L / 2
		var rb: float = absf(b.global_basis.x.dot(ax)) * b.sp.W / 2 + absf(b.global_basis.z.dot(ax)) * b.sp.L / 2
		if absf(d.dot(ax)) > ra + rb + m: return false
	return true
## pasa un auto de carril a fisica
func release(v: Vehicle, crash := false):
	if v.mode == Vehicle.M.PARK: v.to_phys(); return
	if v.mode != Vehicle.M.LANE: return
	var A := v.ai; var vel: Vector3 = v.last_v
	drop_lane(v)
	v.ai = {"t": "stop" if rng.randf() < .55 else "flee", "tm": rng.randf_range(2.5, 6), "pers": A.p, "stuck": 0.0, "rev": 0.0, "path": [], "scared": !crash}
	if !crash: v.ai.t = "flee"
	v.to_phys(vel); v.driver = v # marca conductor de IA
	if rng.randf() < .8: v.honk()
func panic(pos: Vector3, r: float):
	for v in cars:
		if v.mode == Vehicle.M.LANE and v.global_position.distance_to(pos) < r and rng.randf() < .5: release(v)

## ---------- CONDUCCION FISICA DE IA ----------
func near_node(p: Vector3) -> Vector2i: 
	var id := astar.get_closest_point(Vector2(p.x, p.z)); return Vector2i(int(id / 11) - 7, id % 11 - 5)
func route(a: Vector3, b: Vector3) -> Array:
	var ps := astar.get_point_path(astar.get_closest_point(Vector2(a.x, a.z)), astar.get_closest_point(Vector2(b.x, b.z)))
	var out: Array = []; for p in ps: out.append(Vector3(p.x, 0, p.y))
	return out
func _drive_ai(v: Vehicle, dt: float):
	var A := v.ai
	if v.dead: v.ai = {}; return
	match A.t:
		"stop":
			v.throttle = 0; v.brake = 1; v.steer = 0; A.tm -= dt
			if A.tm < 0: A.t = "cont"
		"cont", "flee":
			if A.path.is_empty():
				var n := near_node(v.global_position); var f := v.forward(); var best = null; var bs := -9.0
				for d in DIRS:
					if inb(n + d):
						var away: float = (npos(n + d) - Game.player.global_position).normalized().dot(d3(d)) if A.t == "flee" else 0.0
						var s: float = f.dot((npos(n + d) - v.global_position).normalized()) + away + rng.randf() * .4
						if s > bs: bs = s; best = n + d
				A.path = [npos(best)] if best != null else []
			if !A.path.is_empty():
				drive_to(v, _lane_pt(v, A.path[0]), 17.0 if A.t == "flee" else 8.5, dt)
				if Vector2(v.global_position.x - A.path[0].x, v.global_position.z - A.path[0].z).length() < 11: A.path.remove_at(0)
		"chase":
			var tg = A.target
			if tg == null or !is_instance_valid(tg): v.throttle = 0; v.brake = 1; return
			follow(v, tg.global_position, A.get("speed", 26.0), dt, A.get("stopd", 0.0))
		"goto":
			follow(v, A.pos, A.get("speed", 15.0), dt, A.get("stopd", 6.0))
		"route": # lista fija de puntos (persecuciones y carreras)
			if A.path.is_empty(): v.throttle = 0; v.brake = 1; A.done = true; return
			var sp: float = A.get("speed", 20.0)
			drive_to(v, _lane_pt(v, A.path[0]), sp, dt)
			if Vector2(v.global_position.x - A.path[0].x, v.global_position.z - A.path[0].z).length() < 12:
				var p = A.path.pop_front()
				if A.get("loop", false): A.path.append(p)
		"hold": v.throttle = 0; v.brake = 1; v.steer = 0
func _lane_pt(v: Vehicle, p: Vector3) -> Vector3:
	var d := p - v.global_position; d.y = 0
	if d.length() < 14: return p
	# mantiene la derecha
	var dd := d.normalized()
	if absf(dd.x) > absf(dd.z): dd = Vector3(signf(dd.x), 0, 0)
	else: dd = Vector3(0, 0, signf(dd.z))
	var along := (p - v.global_position).dot(dd)
	return p - dd * maxf(0, along - 16) + Vector3(-dd.z, 0, dd.x) * 2.0
## punto de la calle mas cercano a un lugar
func curb(t: Vector3) -> Vector3:
	if t.z < -430: return t
	var n := near_node(t); var c := npos(n)
	return Vector3(c.x, 0, t.z) if absf(t.x - c.x) < absf(t.z - c.z) else Vector3(t.x, 0, c.z)
func follow(v: Vehicle, tgt: Vector3, speed: float, dt: float, stopd := 0.0):
	var A := v.ai; var d := v.global_position.distance_to(tgt)
	if stopd > 0 and A.get("target") is Actor and !A.target.vehicle:
		tgt = curb(tgt); A.arr = minf(v.global_position.distance_to(tgt), d) < 11
		if A.arr: v.throttle = 0; v.brake = 1; v.steer = 0; return
	elif stopd > 0 and d < stopd: v.throttle = 0; v.brake = 1; v.steer = 0; return
	else: A.arr = false
	A.rt = A.get("rt", 0.0) - dt
	if A.rt < 0:
		A.rt = .7
		A.direct = d < 30 or Combat.los(v.global_position + Vector3(0, 1.3, 0), tgt + Vector3(0, 1.3, 0), [v.get_rid()])
		if !A.direct:
			var p := route(v.global_position + v.forward() * 8, tgt)
			while p.size() > 1 and (p[0].distance_to(v.global_position) < 15 or (p[1] - p[0]).dot(p[0] - v.global_position) < 0): p.pop_front()
			if p.size() == 1 and p[0].distance_to(v.global_position) < 20: p.clear()
			A.path = p
	if A.get("direct", false) or A.get("path", []).is_empty(): drive_to(v, tgt, speed if stopd <= 0 else minf(speed, 5 + d * .7), dt)
	else: drive_to(v, _lane_pt(v, A.path[0]), speed, dt)
func drive_to(v: Vehicle, p: Vector3, speed: float, dt: float):
	var A := v.ai; var l := v.global_transform.affine_inverse() * p; l.y = 0
	var ang := atan2(-l.x, -l.z); var sp := v.spd
	if A.get("rev", 0.0) > 0:
		A.rev -= dt; v.throttle = -.9; v.brake = 0; v.steer = -signf(ang) * .9 if absf(ang) > .2 else .5; return
	# esquiva: dos bigotes delanteros (alternando cuadros)
	if (Engine.get_physics_frames() + v.get_instance_id()) % 4 == 0:
		var f := v.forward(); var o := v.global_position + Vector3(0, .7, 0); var L := 5.0 + maxf(0, sp) * .65; var av := 0.0; var w: float = v.sp.W / 2
		for s in [-1, 1]:
			var a: Vector3 = o + v.global_basis.x * w * s + f * v.sp.L * .45
			var h := Combat.ray(a, a + (f + v.global_basis.x * s * .10) * L, 3, [v.get_rid()])
			if h and absf(h.normal.y) < .6:
				if A.get("target") and h.collider == A.target: continue
				av += s * (1.0 - a.distance_to(h.position) / L)
		A.av = av
	var av: float = A.get("av", 0.0)
	v.steer = clampf(ang * 1.9 + av * .9, -1, 1)
	var want := speed * clampf(1.15 - absf(ang) * .95, .22, 1.0) * (1.0 - minf(.5, absf(av) * .5))
	var dist := l.length()
	if absf(ang) < .5 and dist < 45 and A.get("path", []).size() > 0 and !A.get("direct", false): want = minf(want, 8.5 + dist * .32) # frena al llegar a la esquina
	if sp < want: v.throttle = clampf((want - sp) * .35, .15, 1); v.brake = 0
	else: v.throttle = 0; v.brake = clampf((sp - want) * .16, 0, 1)
	if absf(sp) < 1.2 and v.throttle > .1:
		A.stuck = A.get("stuck", 0.0) + dt
		if A.stuck > 1.4: A.stuck = 0.0; A.rev = rng.randf_range(.8, 1.6)
	else: A.stuck = maxf(0, A.get("stuck", 0.0) - dt)

## ---------- CONDUCTORES VISIBLES ----------
func _drivers(dt: float):
	drv_t -= dt
	if drv_t > 0: return
	drv_t = .35
	var c: Vector3 = Game.cam.global_position; var N: int = Game.q(4, 7, 12); var cand: Array = []
	for v in cars:
		if !v.has_meta("npc") or v.has_meta("crew"): continue
		var d := v.global_position.distance_to(c)
		if v.kind == "moto": d *= .45
		if d < 42: cand.append([d, v])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var keep := {}
	for i in mini(N, cand.size()): keep[cand[i][1]] = true
	var free: Array = []
	for r in drivers:
		var p = r.get_parent()
		if p and keep.has(p): keep.erase(p)
		else: free.append(r)
	for v in keep:
		var r: Rig
		if free.size() > 0: r = free.pop_back()
		elif drivers.size() < N: r = Rig.make(["m1", "m2", "m3", "m4", "f1", "f2", "m5", "m6", "f3", "m7", "f4", "f5"][drivers.size() % 12], false); drivers.append(r)
		else: break
		if r.get_parent(): r.get_parent().remove_child(r)
		v.add_child(r); Rig.sit(r, v); r.visible = true
		break # uno por ciclo
	for r in free:
		if r.get_parent(): r.get_parent().remove_child(r)
func _exit_tree():
	for r in drivers: if is_instance_valid(r) and r.get_parent() == null: r.free()
	for k in pool: for v in pool[k]: if is_instance_valid(v) and v.get_parent() == null: v.free()
