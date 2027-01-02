class_name Combat
## Balistica por rayo, dano por zona, explosiones y ruido que oye la IA.
static func world3d() -> World3D: return Game.world.get_world_3d()

static func ray(a: Vector3, b: Vector3, mask := 15, ex: Array = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask)
	q.exclude = ex
	return world3d().direct_space_state.intersect_ray(q)

static func los(a: Vector3, b: Vector3, ex: Array = []) -> bool:
	return ray(a, b, 3, ex).is_empty()

## Disparo. Devuelve true si impacto en un personaje o vehiculo.
static func shoot(who, from: Vector3, dir: Vector3, id: String, spread_mul := 1.0, dmg_mul := 1.0) -> bool:
	var W: Dictionary = Weapons.T[id]
	var fx: Fx = Game.fx
	var ex: Array = [who.get_rid()]
	if who.vehicle: ex.append(who.vehicle.get_rid())
	var any := false
	var near: bool = Game.cam == null or from.distance_squared_to(Game.cam.global_position) < 10000
	for p in int(W.get("pellets", 1)):
		var s: float = W.spread * spread_mul
		var d := (dir + Vector3(randfn(0, s), randfn(0, s), randfn(0, s))).normalized()
		var to: Vector3 = from + d * float(W.range)
		var h := ray(from, to, 15, ex)
		if h:
			to = h.position
			if _apply(h, W.dmg * dmg_mul, d, who): any = true
		if near and (p % 3 == 0): fx.tracer(from, to)
	if near: fx.flash(from, 1.5 if W.dmg * W.get("pellets", 1) > 60 else 1.0)
	Sfx.at("arma_" + W.snd, from, 4, randf_range(.95, 1.05), 260)
	noise(from, W.noise, who)
	return any

static func _apply(h: Dictionary, dmg: float, d: Vector3, who) -> bool:
	var c = h.collider
	if c is Actor:
		var head: bool = h.position.y > c.head_y() - .12
		c.take_damage(dmg * (2.6 if head else 1.0), who, h.position, d, head)
		Game.fx.emit("blood", h.position, -d)
		return true
	if c is Vehicle:
		c.damage(dmg * .34, who)
		Game.fx.emit("glass" if h.position.y > c.global_position.y + c.sp.H * .62 else "spark", h.position, h.normal)
		if randf() < .5: Sfx.at("metal", h.position, -6, randf_range(.8, 1.3), 60)
		return true
	if c and c.has_method("take_hit"):
		c.take_hit(dmg, who); Game.fx.emit("spark", h.position, h.normal)
		return true
	Game.fx.emit("dust", h.position, h.normal)
	Game.fx.hole(h.position, h.normal)
	return false

static func blast(pos: Vector3, r: float, dmg: float, src, who):
	noise(pos, 140, who)
	for a in Actor.all.duplicate():
		if !is_instance_valid(a) or a.dead: continue
		var d: float = a.global_position.distance_to(pos)
		if d < r and (a.vehicle == null or a.vehicle != src):
			a.take_damage(dmg * (1.0 - d / r), who, a.global_position + Vector3.UP, (a.global_position - pos).normalized(), false)
			if a.dead: a.velocity = (a.global_position - pos).normalized() * 6 + Vector3.UP * 4
	if Game.traffic:
		for v in Game.traffic.vehicles_near(pos, r + 2):
			if v != src:
				if v.mode != Vehicle.M.PHYS: Game.traffic.release(v)
				v.damage(dmg * .5 * (1.0 - v.global_position.distance_to(pos) / (r + 3)), who)
				v.apply_central_impulse(((v.global_position - pos).normalized() + Vector3.UP * .6) * v.mass * 3.0)

static func noise(pos: Vector3, r: float, who):
	for a in Actor.all:
		if is_instance_valid(a) and !a.dead and a != who and a.global_position.distance_squared_to(pos) < r * r:
			a.hear(pos, who)
	if Game.police and who == Game.player: Game.police.crime_noise(pos, r)
