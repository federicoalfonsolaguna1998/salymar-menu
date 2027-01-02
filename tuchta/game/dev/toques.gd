extends Node
## Partida real manejada solo con eventos tactiles + muerte, arresto, guardado.
func sec(s): 
	for i in int(s * 60): await get_tree().physics_frame
var ok := 0; var mal := 0
func chk(t: String, c: bool, x = ""):
	print("TOQUE ", "ok   " if c else "MAL  ", t, " ", x)
	if c: ok += 1
	else: mal += 1
func touch(i, p: Vector2, d: bool): var e := InputEventScreenTouch.new(); e.index = i; e.position = get_window().get_final_transform() * p; e.pressed = d; Input.parse_input_event(e)
func drag(i, p: Vector2, r: Vector2): var e := InputEventScreenDrag.new(); e.index = i; e.position = get_window().get_final_transform() * p; e.relative = r; Input.parse_input_event(e)
func tapb(n: String, dur := .12): 
	var B = Game.hud.pad.btns
	if !B.has(n): print("no hay boton ", n, B.keys()); return
	var p: Vector2 = B[n][0]; touch(5, p, true); await sec(dur); touch(5, p, false); await sec(.1)
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.wipe(); Game.cfg.fps = false
	var m = load("res://main.tscn").instantiate(); add_child(m); await sec(.6); await m.start(); await sec(1)
	var M: Missions = Game.missions; var P: Player = Game.player
	touch(0, Vector2(600, 300), true); await sec(.1); touch(0, Vector2(600, 300), false); await sec(1.2); touch(0, Vector2(600, 300), true); await sec(.1); touch(0, Vector2(600, 300), false); await sec(1.5)
	chk("saltar introduccion", !M.in_scene and !P.frozen)
	chk("empieza armado", P.weapon == "sub" and P.mag.has("pistola"), P.weapon); await sec(.6); chk("mision 1 empieza sola", M.active == "m1" and M.alive(M.hot) == 4, [M.active, Game.hud.pad.obj])
	M.abandon(); await sec(.2); chk("modo libre", M.active == "" and M.libre()); M.amb_t = 999
	var a := P.global_position; touch(1, Vector2(150, 560), true); await sec(.05); drag(1, Vector2(150, 470), Vector2(0, -90)); await sec(1.5); print("vel ", P.velocity, " mov ", Ctl.move); chk("caminar", P.global_position.distance_to(a) > 2.5, P.global_position.distance_to(a))
	var y: float = Game.cam.yaw; touch(2, Vector2(700, 250), true); await sec(.05); drag(2, Vector2(820, 250), Vector2(120, 0)); await sec(.2); touch(2, Vector2(820, 250), false); chk("girar camara con 2 dedos", absf(Game.cam.yaw - y) > .2, Game.cam.yaw - y)
	touch(1, Vector2(150, 470), false); await sec(.5); chk("se detiene", P.velocity.length() < .3)
	await tapb("crouch"); await sec(.3); chk("agacharse", P.crouched); await tapb("crouch"); await sec(.3)
	var y0 := P.global_position.y; await tapb("jump", .05); await sec(.15); chk("saltar", P.global_position.y > y0 + .2, P.global_position.y - y0); await sec(1)
	P.equip("pistola"); P.mag.pistola = 14; await tapb("aim"); await sec(.5); chk("apuntar", P.aiming); var g: int = P.mag.pistola; await tapb("fire", .25); await sec(.2); chk("disparar", P.mag.pistola < g); await tapb("aim"); await tapb("reload"); await sec(2.4); chk("recargar", P.mag.pistola >= g, P.mag.pistola)
	await tapb("view"); await sec(.3); chk("primera persona", Game.cam.fps_mode); await tapb("view"); await sec(.2)
	Game.police.clear(); P.teleport(Vector3(-60, .3, 5.5), 0); await m.settle(P.global_position); var v: Vehicle = Game.traffic.spawn("sedan", Vector3(-56, .3, 5.5), -PI / 2); await sec(.8)
	await tapb("use"); await sec(2.6); chk("subir al auto", P.vehicle != null)
	if P.vehicle:
		var s0 := P.vehicle.global_position; touch(3, Game.hud.pad.btns.gas[0], true); await sec(2); chk("acelerar", P.vehicle.linear_velocity.length() > 5, P.vehicle.linear_velocity.length()); touch(1, Vector2(150, 560), true); await sec(.05); drag(1, Vector2(200, 560), Vector2(50, 0)); var h0 := P.vehicle.global_rotation.y; await sec(.7); chk("girar volante", absf(angle_difference(h0, P.vehicle.global_rotation.y)) > .1); touch(1, Vector2(200, 560), false); touch(3, Vector2.ZERO, false)
		touch(4, Game.hud.pad.btns.brake[0], true); await sec(1.6); touch(4, Vector2.ZERO, false); chk("frenar", P.vehicle.linear_velocity.length() < 4, P.vehicle.linear_velocity.length()); await sec(.5); await tapb("use"); await sec(1.6); chk("bajar", P.vehicle == null)
	Game.data.money = 1000; P.take_damage(9999, null, P.chest(), Vector3.FORWARD); await sec(7); chk("morir y revivir en clinica", !P.dead and P.global_position.distance_to(CityData.POI.clinica) < 8 and Game.data.money < 1000, [P.dead, P.global_position, Game.data.money])
	m.busted(); await sec(6); chk("arresto y fianza", !P.frozen and !P.dead, [P.global_position, Game.data.money])
	Game.data.libre = false; M.retry = false; Game.data.mission = 1; M.start_story(1); await sec(.5); M.ck = Vector3(150, .2, 92); P.take_damage(9999, null, P.chest(), Vector3.FORWARD); await sec(13); chk("morir reintenta la mision cerca", M.active == "m2" and !P.dead and M.flat(P.global_position, Vector3(150, 0, 92)) < 12, [M.active, P.global_position, Game.hud.pad.obj]); M.abandon()
	Game.data.mission = 3; P.store_state(); Game.save_game(); Game.data = Game.defaults(); Game.load_all()
	chk("guardar y cargar", Game.data.get("mission") == 3 and Game.data.get("ammo", {}).size() > 0 or Game.data.get("mission") == 3, Game.data.keys())
	await tapb("pause"); await sec(.1); chk("pausa", get_tree().paused); Game.wipe(); print("TOQUES ok=", ok, " mal=", mal); get_tree().quit()
