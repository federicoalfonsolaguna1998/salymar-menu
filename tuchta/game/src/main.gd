class_name Main extends Node3D
## Arranque y ciclo de juego: carga, menu, partida, muerte, arresto.
var busy := false
var playing := false
func _ready():
	Game.main = self
	Ctl.setup()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hud = Hud.new(); add_child(hud)
	await get_tree().process_frame
	await get_tree().process_frame
	build()
	hud.main_menu()
func build():
	var g := Node3D.new(); g.name = "Juego"; g.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(g)
	var w := World.new(); w.hour = Game.data.hour; g.add_child(w)
	var fx := Fx.new(); Game.fx = fx; g.add_child(fx)
	g.add_child(CamRig.new())
	var tr := Traffic.new(); g.add_child(tr)
	g.add_child(Crowd.new()); g.add_child(Police.new())
	var m = Missions.new(); Game.missions = m; g.add_child(m)
	game = g
	# vista de menu: parque central
	w.focus = Vector3(-60, 0, 0)
	Game.cam.play_shot(Vector3(-150, 3.2, 4.2), Vector3(-40, 5.5, 4.2), Vector3(-60, 6, -2), Vector3(60, 8, -6), 70, 52)
var game: Node3D
func start():
	if playing: return
	playing = true
	Game.hud.loading(true)
	var p := Player.new(); game.add_child(p); p.frozen = true
	var at: Vector3 = Game.data.get("pos", CityData.POI.casa + Vector3(0, 0, 0))
	p.teleport(at, Game.data.get("yaw", -PI / 2))
	p.died.connect(_died)
	await settle(at)
	Game.cam.end_cine(); Game.cam.yaw = Game.data.get("yaw", -PI / 2)
	p.frozen = false; Game.started = true
	Game.hud.loading(false); Game.hud.play_mode()
	Game.missions.begin()
func settle(at: Vector3):
	var t := 0
	while (!Game.world.ready_around(at) and t < 900) or t < 8: 
		await get_tree().process_frame; t += 1
func fade(f: Callable):
	busy = true
	await Game.hud.fade_to(1.0, .5)
	await f.call()
	await Game.hud.fade_to(0.0, .6)
	busy = false
func _died():
	Engine.time_scale = .45; Game.hud.big("TE QUEBRARON", Color("ff5a4f")); Sfx.play("muerte", -3)
	await get_tree().create_timer(1.7).timeout
	Engine.time_scale = 1
	if Game.missions.active.length() in [2, 3] and Game.missions.ck != null: # reintento rapido cerca de la mision
		Game.missions.fail("Te quebraron"); fade(func(): await _respawn(Game.missions.ck, 0, "")); return
	var c := mini(Game.data.money, 50 + int(Game.data.money * .05))
	fade(func(): await _respawn(CityData.POI.clinica, c, "Clínica Santa Rosa"))
func busted():
	if busy or Game.player.dead: return
	Game.hud.big("DETENIDO", Color("6fb7ff")); Game.player.frozen = true; busy = true
	await get_tree().create_timer(1.8).timeout
	for w in Game.player.ammo: Game.player.ammo[w] = int(Game.player.ammo[w] / 2)
	fade(func(): await _respawn(Vector3(CityData.block(2, -2).get_center().x, .2, CityData.block(2, -2).end.y - 1.5), mini(Game.data.money, 120 + int(Game.data.money * .08)), "Fianza pagada"))
func _respawn(p: Vector3, cost: int, why: String):
	Game.missions.fail("")
	Game.police.clear()
	for u in Game.police.units.duplicate():
		for c in u.cops: if is_instance_valid(c): c.queue_free()
		if is_instance_valid(u.v): Game.traffic.recycle(u.v)
	Game.police.units.clear()
	var P: Player = Game.player
	P.teleport(p, 0); P.revive(p, 0); P.frozen = true
	await settle(p)
	var g := Combat.ray(p + Vector3(0, 2, 0), p - Vector3(0, 3, 0), 1)
	if g: P.teleport(g.position + Vector3(0, .05, 0), PI)
	if cost > 0: Game.money(-cost, why)
	P.frozen = false; Game.cam.end_cine(); Game.save_game()
func _process(_dt):
	Ctl.poll()
	if Game.player and Game.started and !Game.player.dead:
		Game.data.pos = Game.player.global_position + Vector3(0, .1, 0) if !Game.player.vehicle else Game.player.vehicle.door_pos(true); Game.data.yaw = Game.player.facing
func _input(e):
	if Ctl.bot: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: Ctl.look += e.relative
	if e is InputEventKey and e.pressed and !e.echo:
		var K := {KEY_SPACE: "jump", KEY_C: "crouch", KEY_Q: "cover", KEY_R: "reload", KEY_TAB: "swap", KEY_E: "use", KEY_F: "use", KEY_V: "view"}
		if K.has(e.physical_keycode): Ctl.press(K[e.physical_keycode])
		if e.physical_keycode == KEY_ESCAPE and Game.hud: Game.hud.back()
