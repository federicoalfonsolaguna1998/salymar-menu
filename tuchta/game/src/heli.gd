class_name Heli extends AnimatableBody3D
## Helicoptero policial: orbita, ilumina de noche, avisa posicion y dispara a 5 estrellas.
var hp := 420.0
var down := false
var sees := false
var a := 0.0
var rotor: Node3D
var tail: Node3D
var spot: SpotLight3D
var snd: AudioStreamPlayer3D
var vel := Vector3.ZERO
var out := false
var t := 0.0
var fc := 0.0
var spin := 0.0
func _ready():
	collision_layer = 2; collision_mask = 0; sync_to_physics = false
	var s: Node = load("res://veh/heli.glb").instantiate()
	for c in s.get_children():
		s.remove_child(c); c.owner = null; add_child(c)
		for k in c.mesh.get_surface_count():
			var m = c.mesh.surface_get_material(k); var n: String = m.resource_name if m else "misc"
			c.set_surface_override_material(k, VMat.paint(Color("14213d"), .5) if n == "paint" else VMat.get_mat(n))
	s.free()
	rotor = get_node("Rotor"); tail = get_node("TailRotor")
	var q := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(2.2, 2.4, 7); q.shape = b; q.position.y = 1.4; add_child(q)
	spot = SpotLight3D.new(); spot.spot_range = 75; spot.spot_angle = 9; spot.light_energy = 0; spot.light_color = Color(.9, .95, 1); add_child(spot)
	snd = AudioStreamPlayer3D.new(); snd.stream = Sfx.stream("heli"); snd.unit_size = 24; snd.max_distance = 320; add_child(snd); snd.play()
	var P: Vector3 = Game.player.global_position
	global_position = P + Vector3(220, 60, -120); reset_physics_interpolation()
func leave(): out = true
func take_hit(d: float, _who):
	hp -= d
	if hp <= 0 and !down: down = true; Game.fx.smoke_on(self, Vector3(0, 2, 1), Color(.1, .1, .1, .8)); Game.say("Helicóptero derribado", Color("ffb454"))
func _physics_process(dt: float):
	t += dt; rotor.rotation.y += dt * 32; if tail: tail.rotation.x += dt * 40
	if down:
		vel.y -= 7 * dt; spin += dt * 1.5; rotate_y(spin * dt); global_position += vel * dt
		if Combat.ray(global_position + Vector3(0, 1, 0), global_position - Vector3(0, .8, 0), 1, [get_rid()]) or global_position.y < .5:
			Game.fx.explosion(global_position); Combat.blast(global_position, 8, 120, self, null); _gone()
		return
	var P: Player = Game.player; var tp: Vector3 = P.global_position if Game.police.visible_ else Game.police.last_known
	a += dt * .28
	var g := tp + Vector3(cos(a) * 26, 34, sin(a) * 26)
	if out: g = global_position + Vector3(0, 12, -60); if t > 1e9: pass
	var dv := (g - global_position).limit_length(1) * minf(30, global_position.distance_to(g) * .8)
	vel = vel.lerp(dv, dt * 1.1); global_position += vel * dt
	var d := tp - global_position; var yaw := atan2(-d.x, -d.z) if !out else atan2(-vel.x, -vel.z)
	rotation = Vector3(clampf(-vel.length() * .012, -.3, .1), lerp_angle(rotation.y, yaw, dt * 1.6), sin(t * .7) * .05)
	if out and global_position.distance_to(P.global_position) > 260: _gone(); return
	sees = !out and d.length() < 110 and Combat.los(global_position, P.chest() + Vector3(0, .3, 0), [get_rid(), P.get_rid()] + ([P.vehicle.get_rid()] if P.vehicle else []))
	if Game.world.night > .3 and !out:
		spot.light_energy = 14; spot.look_at(tp + Vector3(0, .5, 0))
	else: spot.light_energy = 0
	fc -= dt
	if Game.police.stars >= 5 and sees and fc < 0 and !P.dead:
		fc = .11 if randf() < .88 else 1.6
		var m := global_position + Vector3(0, .6, 0); var p := P.chest() + Vector3(randfn(0, 1.5), randfn(0, 1), randfn(0, 1.5))
		_shoot(m, (p - m).normalized())
var vehicle = self
func _shoot(m: Vector3, d: Vector3): Combat.shoot(self, m, d, "rifle", 1.0, .3)
func _gone():
	if Game.police.heli == self: Game.police.heli = null
	queue_free()
