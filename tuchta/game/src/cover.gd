class_name Cover
## Deteccion automatica de superficies de cobertura (paredes, bardas, autos, jardineras...).
const MASK := 3
const GAP := .40
static var extra: Array = []   # coberturas de mision [pos, mitad, yaw]

## Busca la superficie mas cercana alrededor de p. pref = direccion preferida.
static func detect(p: Vector3, pref: Vector3, reach := 1.7, ex: Array = []) -> Dictionary:
	var best := {}; var bs := 1e9
	for k in 16:
		var a := TAU * k / 16.0
		var d := Vector3(sin(a), 0, cos(a))
		var h := probe(p, d, reach, ex)
		if h.is_empty(): continue
		var sc: float = h.dist - d.dot(pref) * .9
		if sc < bs: bs = sc; best = h
	return best

## Comprueba si hay muro en direccion d; informa si es alto o bajo
static func probe(p: Vector3, d: Vector3, reach: float, ex: Array = []) -> Dictionary:
	var lo := Combat.ray(p + Vector3(0, .52, 0), p + Vector3(0, .52, 0) + d * reach, MASK, ex)
	if lo.is_empty() or absf(lo.normal.y) > .5: return {}
	var n := Vector3(lo.normal.x, 0, lo.normal.z).normalized()
	var base := Vector3(lo.position.x, p.y, lo.position.z)
	# altura minima util: .8 m
	var mid := Combat.ray(base + n * .35 + Vector3(0, .82, 0), base - n * .30 + Vector3(0, .82, 0), MASK, ex)
	if mid.is_empty(): return {}
	var hi := Combat.ray(base + n * .35 + Vector3(0, 1.55, 0), base - n * .55 + Vector3(0, 1.55, 0), MASK, ex)
	return {"pos": base + n * GAP, "n": n, "tall": !hi.is_empty(), "dist": p.distance_to(base), "col": lo.collider}

## Distancia al borde en direccion t (tangente) hasta max
static func edge(p: Vector3, n: Vector3, t: Vector3, maxd := 1.6, ex: Array = []) -> float:
	var s := .0
	while s < maxd:
		s += .2
		var q := p + t * s
		if Combat.ray(p + Vector3(0, .7, 0), q + Vector3(0, .7, 0), MASK, ex): return 99.0 # tope interior
		var h := Combat.ray(q + Vector3(0, .6, 0), q + Vector3(0, .6, 0) - n * (GAP + .35), MASK, ex)
		if h.is_empty(): return s - .2
	return 99.0

## Puntos de cobertura para la IA: posicion cerca de 'from' protegida frente a 'threat'
static func find(from: Vector3, threat: Vector3, radius := 16.0, taken: Array = []) -> Dictionary:
	var best := {}; var bs := 1e9
	var cands: Array = []
	var W: World = Game.world
	for k in W.blocks:
		if !CityData.block(k.x, k.y).grow(radius).has_point(Vector2(from.x, from.z)): continue
		var a: PackedFloat32Array = W.blocks[k].d.boxes
		for i in range(0, a.size(), 7):
			var c := Vector3(a[i], 0, a[i + 2])
			var hx := a[i + 3]; var hy := a[i + 4]; var hz := a[i + 5]
			var r := maxf(hx, hz) + radius
			if absf(c.x - from.x) > r or absf(c.z - from.z) > r: continue
			if a[i + 1] - hy > .5 or a[i + 1] + hy < .8 or maxf(hx, hz) < .28: continue
			_box(cands, c, hx, hz, a[i + 6], a[i + 1] + hy > 1.6, threat, from, radius)
	for e in extra:
		if e[0].distance_to(from) < radius + 2: _box(cands, e[0], e[1].x, e[1].z, e[2], false, threat, from, radius)
	if Game.traffic:
		for v in Game.traffic.vehicles_near(from, radius):
			if v.linear_velocity.length() < 1 and v.mode != Vehicle.M.LANE:
				_box(cands, v.global_position, v.sp.W / 2, v.sp.L / 2, v.global_rotation.y, false, threat, from, radius)
	for c in cands:
		var sc: float = c.pos.distance_to(from) + absf(c.pos.distance_to(threat) - 15.0) * .35 + randf() * 2.0
		for t in taken:
			if t.distance_to(c.pos) < 1.3: sc += 50
		if sc < bs: bs = sc; best = c
	if bs > 40: return {}
	return best

static func _box(out: Array, c: Vector3, hx: float, hz: float, yaw: float, tall: bool, threat: Vector3, from: Vector3, radius: float):
	var b := Basis(Vector3.UP, yaw)
	var loc := b.inverse() * (threat - c)
	for f in [[Vector3.RIGHT, hx, hz], [Vector3.LEFT, hx, hz], [Vector3.BACK, hz, hx], [Vector3.FORWARD, hz, hx]]:
		var n: Vector3 = f[0]; var hw: float = f[2]
		if loc.dot(n) > -f[1] * .4: continue # esa cara mira a la amenaza
		if hw < .28: continue
		var t := Vector3(-n.z, 0, n.x)
		var xs: Array = [0.0] if hw < 1.0 else ([-hw + .45, 0.0, hw - .45] if !tall else [-hw + .3, hw - .3])
		for x in xs:
			var p: Vector3 = c + b * (n * (f[1] + GAP) + t * x)
			p.y = from.y
			if p.distance_to(from) > radius: continue
			out.append({"pos": p, "n": b * n, "tall": tall, "side": b * (t * signf(x if x != 0 else randf() - .5))})
