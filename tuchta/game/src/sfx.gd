extends Node
## Audio: reserva de reproductores 3D/2D, ambiente, musica y voces.
var c := {}
var p3: Array[AudioStreamPlayer3D] = []
var i3 := 0
var p2: Array[AudioStreamPlayer] = []
var i2 := 0
var day: AudioStreamPlayer
var nightp: AudioStreamPlayer
var rainp: AudioStreamPlayer
var mus: AudioStreamPlayer
var mar: AudioStreamPlayer3D
var mus_id := ""
var vt := 0.0
var nv := {}
const LOOPS := ["motor", "motor_v8", "motor_diesel", "motor_moto", "derrape", "sirena", "heli", "amb_dia", "amb_noche", "lluvia", "mus_marimba", "mus_cumbia", "mus_trap", "mus_accion"]
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["Musica", "Voz"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for k in 22:
		var p := AudioStreamPlayer3D.new(); p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; p.process_mode = Node.PROCESS_MODE_PAUSABLE; p.attenuation_filter_cutoff_hz = 9000; add_child(p); p3.append(p)
	for k in 6: var p := AudioStreamPlayer.new(); add_child(p); p2.append(p)
	day = _loop("amb_dia"); nightp = _loop("amb_noche"); rainp = _loop("lluvia")
	mus = AudioStreamPlayer.new(); mus.bus = "Musica"; mus.volume_db = -60; add_child(mus)
func _loop(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.stream = stream(n); p.volume_db = -60; p.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(p); return p
func stream(n: String) -> AudioStream:
	if c.has(n): return c[n]
	var f := "res://sfx/%s.ogg" % n
	if !ResourceLoader.exists(f): push_warning("sin sonido " + n); c[n] = null; return null
	var s = load(f); if n in LOOPS: s.loop = true
	c[n] = s; return s
func play(n: String, v := 0.0, p := 1.0):
	var q := p2[i2]; i2 = (i2 + 1) % p2.size(); q.stream = stream(n); q.volume_db = v; q.pitch_scale = p; q.play()
func at(n: String, pos: Vector3, v := 0.0, p := 1.0, r := 90.0, bus := "Master"):
	if Game.cam == null or Game.cam.global_position.distance_to(pos) > r: return
	var q := p3[i3]; i3 = (i3 + 1) % p3.size()
	q.stream = stream(n); q.global_position = pos; q.volume_db = v; q.pitch_scale = p; q.max_distance = r; q.unit_size = clampf(r * .09, 2.5, 20); q.bus = bus; q.play()
## exclamaciones de la calle
func voice(a: Actor, k: String):
	if vt > 0 and k == "saludo": return
	if vt > .8: return
	var s := "f" if a.char_id.begins_with("f") else "m"; var key := "b_%s_%s" % [k, s]
	if !nv.has(key):
		var n := 0
		while ResourceLoader.exists("res://sfx/v/%s_%d.ogg" % [key, n]): n += 1
		nv[key] = n
	if nv[key] == 0: return
	vt = 2.4; at("v/%s_%d" % [key, randi() % nv[key]], a.global_position + Vector3(0, 1.6, 0), 4, randf_range(.95, 1.06), 55, "Voz")
func _process(dt: float):
	vt -= dt
	AudioServer.set_bus_volume_db(1, linear_to_db(maxf(.0001, Game.cfg.music)))
	var W = Game.world
	if W == null: return
	var inside := -7.0 if Game.player and Game.player.vehicle and Game.cam.fps_mode else 0.0
	_lv(day, -9.0 + inside if W.night < .5 else -60.0, dt); _lv(nightp, -11.0 + inside if W.night >= .5 else -60.0, dt); _lv(rainp, linear_to_db(maxf(.001, W.rain)) - 5.0, dt)
	# marimba en vivo en el parque
	var mp := Vector3(CityData.block(-5, -1).get_center().x, 2.2, CityData.block(-5, -1).get_center().y)
	var near: bool = Game.cam and Game.cam.global_position.distance_to(mp) < 95 and W.hour > 10 and W.hour < 23.5
	if near and mar == null: mar = AudioStreamPlayer3D.new(); mar.stream = stream("mus_marimba"); mar.unit_size = 13; mar.max_distance = 95; mar.bus = "Musica"; mar.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(mar); mar.global_position = mp; mar.play()
	elif !near and mar: mar.queue_free(); mar = null
	# musica: menu, radio del auto o combate
	var want := ""; var vol := -12.0
	if !Game.started: want = "mus_marimba"; vol = -9
	elif Game.police and Game.police.stars >= 2: want = "mus_accion"; vol = -13
	elif _fight(): want = "mus_accion"; vol = -14
	elif Game.player and Game.player.vehicle and !Game.missions.in_scene: want = ["mus_cumbia", "mus_trap"][Game.player.vehicle.get_instance_id() % 2]; vol = -14
	if want != mus_id:
		_lv(mus, -60, dt * 2.5)
		if mus.volume_db < -45 or !mus.playing:
			mus_id = want
			if want != "": mus.stream = stream(want); mus.play()
			else: mus.stop()
	elif want != "": _lv(mus, vol, dt)
var ft := 0.0; var fv := false
func _fight() -> bool:
	if Time.get_ticks_msec() * .001 - ft > .7:
		ft = Time.get_ticks_msec() * .001; fv = false
		for a in Actor.all: if a is Soldier and !a.dead and a.faction == "banda" and a.state == "combat" and a.target == Game.player: fv = true; break
	return fv
func _lv(p: AudioStreamPlayer, v: float, dt: float):
	p.volume_db = move_toward(p.volume_db, v, dt * 30)
	if p != mus:
		if p.volume_db > -55 and !p.playing: p.play()
		elif p.volume_db <= -55 and p.playing: p.stop()
