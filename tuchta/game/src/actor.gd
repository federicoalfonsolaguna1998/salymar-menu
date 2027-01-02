class_name Actor extends CharacterBody3D
## Base de todo personaje: capsula, vida, armas, animacion de locomocion.
static var all: Array = []
var rig: Rig
var faction := "civil"
var hp := 100.0
var max_hp := 100.0
var armor := 0.0
var dead := false
var vehicle: Vehicle = null
var weapon := "punos"
var mag := {}
var ammo := {}
var fire_cd := 0.0
var reload_t := -1.0
var crouched := false
var cap: CapsuleShape3D
var cs: CollisionShape3D
var facing := 0.0
var step_d := 0.0
var armed_rig := true
var char_id := "m1"
var anim_lock := 0.0
var last_hit_by = null

func _init():
	collision_layer = 4; collision_mask = 1 | 2
	floor_snap_length = .35; floor_max_angle = deg_to_rad(52)
func _ready():
	cap = CapsuleShape3D.new(); cap.radius = .29; cap.height = 1.72
	cs = CollisionShape3D.new(); cs.shape = cap; cs.position.y = .87; add_child(cs)
	rig = Rig.make(char_id, armed_rig); add_child(rig)
	all.append(self)
func _exit_tree(): all.erase(self)

func set_crouch(c: bool):
	crouched = c
	var h := 1.12 if c else 1.72
	if cap.height != h: cap.height = h; cs.position.y = h / 2 + .01
func head_y() -> float: return global_position.y + (1.08 if crouched else 1.62)
func chest() -> Vector3: return global_position + Vector3(0, .75 if crouched else 1.25, 0)
func eye() -> Vector3: return global_position + Vector3(0, 1.0 if crouched else 1.6, 0)
func flat_fwd() -> Vector3: return Vector3(-sin(facing), 0, -cos(facing))

func ground_move(v: Vector3, dt: float, acc := 14.0):
	var h := Vector3(velocity.x, 0, velocity.z).move_toward(v, acc * dt * 2.2)
	velocity.x = h.x; velocity.z = h.z
	if is_on_floor(): velocity.y = minf(velocity.y, 0) if velocity.y < .5 else velocity.y
	else: velocity.y -= 13.5 * dt
	move_and_slide()
func face(y: float, dt: float, rate := 11.0):
	facing = lerp_angle(facing, y, minf(1, dt * rate))
	rig.rotation.y = facing
func yaw_of(d: Vector3) -> float: return atan2(-d.x, -d.z)

## Anima segun velocidad; en reversa reproduce al reves
func loco(dt: float):
	if dead: return
	anim_lock -= dt
	if anim_lock > 0: return
	var h := Vector3(velocity.x, 0, velocity.z); var s := h.length()
	var back := -1.0 if s > .2 and h.normalized().dot(flat_fwd()) < -.35 else 1.0
	if !is_on_floor() and velocity.y < -3.5: rig.play("Jump_Loop", 1, .25)
	elif !is_on_floor() and velocity.y > 1.0: rig.play("Jump_Loop", 1, .12)
	elif crouched:
		if s < .25: rig.play("Crouch_Idle_Loop")
		else: rig.play("Crouch_Fwd_Loop", back * s / 1.25)
	elif s < .2: rig.play(idle_clip())
	elif s < 2.5: rig.play("Walk_Loop", back * s / 1.45)
	elif s < 5.2: rig.play("Jog_Fwd_Loop", back * s / 3.6)
	else: rig.play("Sprint_Loop", s / 6.2)
	if is_on_floor() and s > .5:
		step_d += s * dt
		if step_d > (.78 if s < 2.5 else (1.25 if s < 5.2 else 1.7)):
			step_d = 0
			if Game.cam and global_position.distance_squared_to(Game.cam.global_position) < 500:
				Sfx.at("paso", global_position, -13 + minf(s, 6.0) - (8 if crouched else 0), randf_range(.85, 1.15), 30)
func idle_clip() -> String: return "Idle_Loop"

func give(id: String, rounds: int):
	ammo[id] = ammo.get(id, 0) + rounds
	if id != "punos" and !mag.has(id): mag[id] = mini(Weapons.T[id].mag, ammo[id]); ammo[id] -= mag[id]
func equip(id: String):
	weapon = id; reload_t = -1
	rig.set_gun(id)
func can_fire() -> bool: return !dead and fire_cd <= 0 and reload_t < 0
func start_reload():
	if weapon == "punos" or reload_t >= 0: return
	if mag.get(weapon, 0) >= Weapons.T[weapon].mag or ammo.get(weapon, 0) <= 0: return
	reload_t = 0
	Sfx.at("recarga", global_position + Vector3.UP, -4, 1.0, 40)
func tick_weapon(dt: float):
	fire_cd -= dt
	if reload_t >= 0:
		reload_t += dt
		var T: float = Weapons.T[weapon].reload
		rig.ik.reload = reload_t / T
		if reload_t >= T:
			reload_t = -1; rig.ik.reload = -1
			var need: int = Weapons.T[weapon].mag - mag.get(weapon, 0)
			var n: int = mini(need, ammo.get(weapon, 0))
			mag[weapon] = mag.get(weapon, 0) + n; ammo[weapon] -= n
	elif rig.ik: rig.ik.reload = -1
## dispara hacia un punto
func fire_at(p: Vector3, spread := 1.0, dmg := 1.0) -> bool:
	if !can_fire(): return false
	if mag.get(weapon, 0) <= 0:
		if ammo.get(weapon, 0) > 0: start_reload()
		else: Sfx.at("clic", global_position + Vector3.UP, -8, 1, 20)
		fire_cd = .3
		return false
	mag[weapon] -= 1
	var W: Dictionary = Weapons.T[weapon]
	fire_cd = W.rate
	rig.ik.recoil = minf(2.0, rig.ik.recoil + W.recoil)
	var m := rig.muzzle()
	# si el canon atraviesa una pared cercana, sale del pecho
	var c := chest()
	if Combat.ray(c, m, 1): m = c + (p - c).normalized() * .3
	Combat.shoot(self, m, (p - m).normalized(), weapon, spread, dmg)
	return true
func melee(dir: Vector3):
	if fire_cd > 0 or dead: return
	fire_cd = .62
	rig.act(["Punch_Cross", "Punch_Jab", "Melee_Hook"][randi() % 3], false, 1.5)
	if rig.ik: rig.ik.busy = .55
	await get_tree().create_timer(.2).timeout
	if dead or !is_inside_tree(): return
	var best = null; var bd := 1.9
	for a in all:
		if a == self or a.dead or a.vehicle: continue
		var d: Vector3 = a.global_position - global_position
		if d.length() < bd and d.normalized().dot(dir) > .35: bd = d.length(); best = a
	if best:
		Sfx.at("golpe", best.chest(), 0, randf_range(.9, 1.1), 40)
		best.take_damage(Weapons.T.punos.dmg * randf_range(.9, 1.5), self, best.chest(), dir, false)
	else: Sfx.at("viento", chest(), -10, 1, 15)

func take_damage(d: float, who, pos := Vector3.ZERO, dir := Vector3.ZERO, head := false):
	if dead: return
	if who != null: last_hit_by = who
	if armor > 0:
		var a := minf(armor, d * .7); armor -= a; d -= a
	hp -= d
	if hp <= 0: die(who)
	else:
		if d > 8 and rig.tree and anim_lock <= 0 and !vehicle: rig.act("Hit_Head" if head else "Hit_Chest", false, 1.3)
		on_hurt(d, who, pos, dir)
func on_hurt(_d, _w, _p, _dir): pass
func die(_who):
	dead = true; hp = 0
	set_deferred("collision_layer", 0)
	if vehicle == null:
		if rig.tree: rig.abort_act()
		if rig.ik: rig.ik.aim_t = 0; rig.ik.aim = 0; rig.ik.busy = 1e9
		rig.play("Death01", 1.25, .12)
	rig.gun.visible = false
func hear(_pos: Vector3, _who): pass
func vehicle_exploded():
	if !dead: take_damage(999, null)

## Sienta la figura en el vehiculo v (el rig pasa a ser hijo del vehiculo)
func seat_in(v: Vehicle, pass_ := false):
	vehicle = v
	cs.disabled = true
	rig.reparent(v, false)
	Rig.sit(rig, v, pass_)
func unseat(at: Vector3, y: float):
	rig.reparent(self, false)
	rig.position = Vector3.ZERO
	if rig.ik: rig.ik.wheel = null
	vehicle = null
	global_position = at; facing = y; rig.rotation = Vector3(0, y, 0)
	cs.disabled = false; velocity = Vector3.ZERO
	rig.play("Idle_Loop")
	reset_physics_interpolation(); rig.reset_physics_interpolation()
