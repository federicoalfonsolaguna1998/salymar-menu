class_name Ped extends Actor
## Peaton: recorre banquetas, cruza con el semaforo, platica, huye, se agacha y opina.
var blk := Vector2i.ZERO
var corner := 0
var dirn := 1
var goal := Vector3.ZERO
var mode := "walk"          # walk, wait, cross, idle, flee, cower, angry
var t := 0.0
var sp := 1.35
var on_road := false
var next_blk := Vector2i.ZERO
var next_c := 0
var clip := "Idle_Loop"
var danger := Vector3.ZERO
var inset := 1.5
var voice := 0
var talk_cd := 0.0
var pinned := false         # no se recicla (misiones)

func _init():
	super(); armed_rig = false; collision_mask = 1 | 2
static func corner_pos(b: Vector2i, c: int, ins: float) -> Vector3:
	var r := CityData.block(b.x, b.y).grow(-ins)
	return [Vector3(r.position.x, .15, r.position.y), Vector3(r.end.x, .15, r.position.y), Vector3(r.end.x, .15, r.end.y), Vector3(r.position.x, .15, r.end.y)][c]
func start_walk(b: Vector2i, c: int, k: float, d: int):
	blk = b; dirn = d; inset = randf_range(1.15, 1.95); sp = randf_range(1.1, 1.6)
	var c2 := posmod(c + d, 4)
	global_position = corner_pos(b, c, inset).lerp(corner_pos(b, c2, inset), k); corner = c2; goal = corner_pos(b, c2, inset); mode = "walk"
func start_idle(p: Vector3, yaw: float, cl: String):
	global_position = p; facing = yaw; mode = "idle"; clip = cl
func _ready():
	super(); rig.rotation.y = facing

func _physics_process(dt: float):
	if dead:
		t -= dt
		if t > -3: velocity.y -= 13 * dt; velocity.x = move_toward(velocity.x, 0, 8 * dt); velocity.z = move_toward(velocity.z, 0, 8 * dt); move_and_slide()
		return
	if vehicle: return
	t -= dt; talk_cd -= dt
	match mode:
		"walk":
			_go(dt, sp)
			if _arrived(): _at_corner()
		"wait":
			rig.play("Idle_Loop")
			if t < 0 and _may_cross(): mode = "cross"; on_road = true; goal = corner_pos(next_blk, next_c, inset)
			elif t < -25: mode = "walk"; _next_edge()
		"cross":
			_go(dt, sp * 1.25)
			if _arrived(): on_road = false; blk = next_blk; corner = next_c; mode = "walk"; _next_edge()
		"idle":
			rig.play(clip)
			var P: Player = Game.player
			if talk_cd < 0 and P and global_position.distance_squared_to(P.global_position) < 9 and !P.vehicle:
				talk_cd = randf_range(9, 20); _say()
		"flee":
			var d := global_position - danger; d.y = 0
			var w := (d.normalized() + Vector3(sin(t * 1.7 + get_instance_id()), 0, cos(t * 1.3 + get_instance_id())) * .35).normalized()
			ground_move(w * 5.0, dt, 12); face(yaw_of(Vector3(velocity.x, 0, velocity.z)) if velocity.length() > .5 else facing, dt)
			rig.play("Sprint_Loop", .85); on_road = true
			if t < 0:
				if pinned: mode = "idle"
				else:
					mode = "walk"; on_road = false
					blk = Vector2i(clampi(int(floor(global_position.x / 96.0)), -7, 6), clampi(int(floor(global_position.z / 82.0)), -5, 4)); _nearest_corner()
		"cower":
			rig.play("Crouch_Idle_Loop"); velocity = Vector3.ZERO
			if t < 0: mode = "flee"; t = 5
		"angry":
			var P: Player = Game.player; var d: Vector3 = P.global_position - global_position; d.y = 0
			if t < 0 or P.dead or d.length() > 20: mode = "flee"; danger = P.global_position; t = 6; return
			face(yaw_of(d), dt)
			if d.length() > 1.3: ground_move(d.normalized() * 3.8, dt); rig.play("Jog_Fwd_Loop")
			elif fire_cd <= 0:
				fire_cd = 1.2; rig.ap.play("Punch_Cross", .1); rig.cur = "Punch_Cross"; rig.ap.speed_scale = 1.3
				if randf() < .6: P.take_damage(6, self, P.chest(), d.normalized())
			fire_cd -= dt
func _nearest_corner():
	var b := 0; var bd := 1e9
	for c in 4:
		var d := corner_pos(blk, c, inset).distance_to(global_position)
		if d < bd: bd = d; b = c
	corner = b; goal = corner_pos(blk, b, inset)
func _arrived() -> bool: return Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < .35
func _go(dt: float, s: float):
	var d := goal - global_position; d.y = 0
	var w := d.normalized()
	# esquiva al jugador y a otros peatones
	var P: Player = Game.player
	if P and !P.vehicle:
		var q := global_position - P.global_position; q.y = 0
		if q.length() < 1.1 and q.length() > .01: w = (w + q.normalized() * .9).normalized()
	global_position += w * s * dt
	var gy := .15 if !on_road else .02
	# sobre banqueta a 0.15, al cruzar baja a la calle
	if on_road and (Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < inset + .3): gy = .15
	global_position.y = lerpf(global_position.y, gy, .25)
	velocity = w * s
	face(yaw_of(w), dt, 7); rig.play("Walk_Loop", s / 1.4)
func _next_edge():
	corner = posmod(corner + dirn, 4); goal = corner_pos(blk, corner, inset)
func _at_corner():
	if randf() < .42:
		# cruza hacia la manzana contigua
		var opt = [[Vector2i(0, -1), 3], [Vector2i(0, -1), 2], [Vector2i(0, 1), 1], [Vector2i(0, 1), 0]][corner] if randf() < .5 else [[Vector2i(-1, 0), 1], [Vector2i(1, 0), 0], [Vector2i(1, 0), 3], [Vector2i(-1, 0), 2]][corner]
		var nb: Vector2i = blk + opt[0]
		if nb.x >= -7 and nb.x <= 6 and nb.y >= -5 and nb.y <= 4:
			next_blk = nb; next_c = opt[1]; mode = "wait"; t = randf_range(.3, 1.2); return
	_next_edge()
func _may_cross() -> bool:
	var d := next_blk - blk
	var n := blk + Vector2i(1 if corner in [1, 2] else 0, 1 if corner in [2, 3] else 0)
	var axis := 0 if d.x != 0 else 1 # cruza una calle N-S si avanza en x
	if CityData.signaled(n.x, n.y): return Game.traffic.light(n, axis) == 0 and Game.traffic.light(n, 1 - axis) == 2
	for v in Game.traffic.cars:
		if v.global_position.distance_squared_to(global_position) < 200 and v.ai.get("v", 5.0) > 2.5: return false
	return true
func _say():
	Sfx.voice(self, "saludo")
func hear(pos: Vector3, _who):
	if dead or vehicle or mode in ["flee", "cower"]: return
	danger = pos
	if randf() < .22 and global_position.distance_to(pos) > 6: mode = "cower"; t = randf_range(3, 6)
	else: mode = "flee"; t = randf_range(7, 13)
	if randf() < .35: Sfx.voice(self, "susto")
func on_hurt(_d, who, _p, _dir):
	if who == null: return
	danger = who.global_position
	if who == Game.player:
		Game.police.report("agresion", global_position)
		if who.weapon == "punos" and randf() < .45 and hp > 40: mode = "angry"; t = 14; Sfx.voice(self, "enojo"); return
	mode = "flee"; t = 12; Sfx.voice(self, "susto")
func die(who):
	super(who); on_road = false; t = 0
	if who == Game.player: Game.police.report("homicidio", global_position); Game.data.kills += 1
	if randf() < .7: Game.crowd.drop("dinero", global_position + Vector3(randf_range(-.5, .5), .2, randf_range(-.5, .5)), randi_range(20, 140))
