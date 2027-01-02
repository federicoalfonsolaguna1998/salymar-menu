extends Node3D
## Pruebas automaticas: recorre escenarios y guarda capturas.  args: escenario salida [hora] [x,y,z] 
var S := "/tmp/claude-0/s/296689775840/scratchpad/"
var P: Player
var out := "bot"
var n := 0
func _ready():
	var a := OS.get_cmdline_user_args(); out = a[1]
	seed(5); Game.data = Game.defaults(); Game.cfg.q = int(OS.get_environment("Q")) if OS.has_environment("Q") else 1; Game.cfg.scale = 1.0; Game.cfg.fps = false
	Engine.max_fps = 0
	var hud := Hud.new(); add_child(hud); hud.fader.color.a = 0
	for c in hud.fader.get_children(): c.queue_free()
	hud.mode = "play"
	var w := World.new(); w.hour = float(a[2]) if a.size() > 2 else 10.0; add_child(w); w.wx_timer = 1e9
	var fx := Fx.new(); Game.fx = fx; add_child(fx); add_child(CamRig.new()); add_child(Traffic.new()); add_child(Crowd.new()); add_child(Police.new())
	var mi := Missions.new(); Game.missions = mi; add_child(mi); Game.data.libre = true
	P = Player.new(); add_child(P)
	var at := Vector3(-101, .2, -14); if a.size() > 3: var f := a[3].split_floats(","); at = Vector3(f[0], f[1], f[2])
	P.teleport(at, 0); Ctl.bot = true
	RenderingServer.render_loop_enabled = false
	var t := 0
	while (!w.ready_around(at) or t < 30) and t < 2000: await get_tree().process_frame; OS.delay_msec(4); t += 1
	print("bloques listos ", t, " blocks ", w.blocks.size())
	Game.started = true
	await call(a[0])
	print("FIN errores=ver log"); get_tree().quit()
func tick(s: float):
	# avanza s segundos simulados (tiempo fijo)
	var k := int(s * 60); var i := 0
	while i < k: await get_tree().physics_frame; i += 1
func shot(name_ := ""):
	if DisplayServer.get_name() == "headless": return
	RenderingServer.render_loop_enabled = true
	Game.world.sky_t = 0; Game.world._lt = 0
	for i in 2: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(S + out + str(n) + ".png"); n += 1
	RenderingServer.render_loop_enabled = false
	print("captura ", n - 1, " ", name_, " draw=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prim=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " phys_ms=", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000, .01), " nodos=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
func trafico():
	await tick(6); print("autos ", Game.traffic.cars.size(), " peds ", Game.crowd.peds.size())
	Game.cam.yaw = PI * .75; Game.cam.pit = -.1; await tick(.3); await shot("calle")
	Game.cam.yaw = PI * 1.3; await tick(8); await shot("calle2")
	var still := 0; var tot := 0.0
	for c in Game.traffic.cars: tot += c.ai.get("v", 0.0); if c.ai.get("v", 1.0) < .2: still += 1
	print("velocidad media ", tot / Game.traffic.cars.size(), " parados ", still)
	await tick(40); tot = 0; still = 0
	for c in Game.traffic.cars: tot += c.ai.get("v", 0.0); if c.ai.get("v", 1.0) < .2: still += 1
	print("t+40 autos ", Game.traffic.cars.size(), " media ", tot / Game.traffic.cars.size(), " parados ", still); await shot("calle3")
func conducir():
	Game.traffic.density = .6; await tick(2)
	var v: Vehicle = Game.traffic.spawn("sedan", P.global_position + Vector3(0, .1, 8), PI / 2, "7a1a1f"); await tick(.5)
	P.begin_enter(v); await tick(.6); await shot("entrar"); await tick(2.5); print("dentro ", P.vehicle == v, " y=", v.global_position.y)
	Game.cam.idle_look = 9; Ctl.held["gas"] = true; var mx := 0.0
	for k in 20: await tick(.2); mx = maxf(mx, v.spd); if k == 9: await shot("acelera")
	print("vel ", v.spd, " max ", mx, " pos ", v.global_position, " rpm ", v.rpm)
	Ctl.steer = .8; await tick(.9); await shot("gira"); print("yaw ", v.global_rotation.y)
	Ctl.steer = 0; Ctl.held["gas"] = false; Ctl.held["brake"] = true; await tick(2.0); print("frenado ", v.spd, " hp ", v.hp)
	Game.cam.fps_mode = true; await tick(.8); await shot("interior")
	Ctl.held["brake"] = true; await tick(2); print("reversa ", v.spd); Ctl.held["brake"] = false; await tick(1)
	Game.cam.fps_mode = false; Ctl.press("use"); await tick(1); print("fuera ", P.vehicle, " ", P.global_position); await shot("salir")

func squad(c: Vector3, k: int, w := ["pistola", "sub", "rifle", "escopeta"]) -> Array:
	var r: Array = []
	for i in k:
		var s := Soldier.make(["en1", "en2", "en3", "en4"][i % 4], "banda", w[i % w.size()], 77, .5); add_child(s)
		s.global_position = c + Vector3((i % 3) * 2.2 - 2, .3, int(i / 3) * 2.4); s.post = s.global_position; r.append(s)
	return r
func cobertura():
	# bodegas: campo de coberturas
	P.give("rifle", 300); P.give("pistola", 60); P.equip("rifle"); Game.crowd.enabled = false
	var c := Vector3(CityData.block(5, 3).get_center().x, .2, CityData.block(5, 3).get_center().y)
	var es := squad(c + Vector3(6, 0, -12), 4); await tick(.4)
	var cv := Cover.find(P.global_position, c + Vector3(6, 0, -12), 25); print("punto ", cv)
	if cv.is_empty(): return
	P.teleport(cv.pos + cv.n * .6, 0); await tick(.2); Ctl.press("cover"); await tick(.6); print("en cobertura ", P.cover_on, " alto ", P.cv.get("tall"))
	var d: Vector3 = (es[0].global_position - P.global_position); Game.cam.yaw = atan2(-d.x, -d.z); Game.cam.pit = -.12
	await tick(.6); await shot("cubierto")
	Ctl.held["aim"] = true; await tick(.9); await shot("asomado"); print("pop ", P.pop, " popped ", P.popped)
	P._assist(); Ctl.held["fire"] = true; await tick(1.0); await shot("dispara"); Ctl.held["fire"] = false; Ctl.held["aim"] = false
	print("municion ", P.mag, " enemigos hp ", es.map(func(e): return e.hp if is_instance_valid(e) else -1), " estados ", es.map(func(e): return [e.state, e.cstate] if is_instance_valid(e) else 0), " mi hp ", P.hp)
	P.god = true; await tick(6); print("t6 ", es.map(func(e): return [e.state, e.cstate, e.los_ok, snapped(e.global_position, Vector3.ONE * .1)] if is_instance_valid(e) else 0)); await shot("combate")
	# mover lateral
	var p0 := P.global_position; Ctl.move = Vector2(1, 0); await tick(.8); print("lateral ", p0.distance_to(P.global_position), " sigue ", P.cover_on); Ctl.move = Vector2.ZERO
	# combate automatico
	var fire := 0
	for k in 60:
		Ctl.held["aim"] = k % 4 != 3; 
		var b = null; var bd := 1e9
		for e in es: if is_instance_valid(e) and !e.dead and e.global_position.distance_to(P.global_position) < bd and Combat.los(P.eye(), e.chest(), [P.get_rid(), e.get_rid()]): bd = e.global_position.distance_to(P.global_position); b = e
		if b and k % 4 != 3:
			var to: Vector3 = b.chest() - Game.cam.global_position; Game.cam.yaw = atan2(-to.x, -to.z); Game.cam.pit = atan2(to.y, Vector2(to.x, to.z).length()); Ctl.held["fire"] = k % 2 == 0
		else: Ctl.held["fire"] = false
		await tick(.25)
		if k == 20: await shot("tiroteo")
	print("vivos ", es.filter(func(e): return is_instance_valid(e) and !e.dead).size(), " cover ", P.cover_on, " mun ", P.mag, P.ammo)
func policia():
	P.give("pistola", 100); await tick(2); Game.police.set_stars(3); P.god = true
	for k in 6: await tick(4); print("t", k * 4, " unidades ", Game.police.units.map(func(u): return [u.act, u.v.ai.get("t"), snappedf(u.v.global_position.distance_to(P.global_position), 1), u.cops.map(func(c): return [c.vehicle != null, c.cstate] if is_instance_valid(c) else 0)]), " vis ", Game.police.visible_, " ev ", Game.police.evade)
	await shot("rodeado")
	Game.police.set_stars(5); await tick(10); print("heli ", Game.police.heli, " ", Game.police.heli.global_position if Game.police.heli else 0)
	if Game.police.heli: var d: Vector3 = Game.police.heli.global_position - P.global_position; Game.cam.yaw = atan2(-d.x, -d.z); Game.cam.pit = .5
	await tick(.3); await shot("heli")
	P.god = false; await tick(12); print("hp ", P.hp, " dead ", P.dead)
func choque():
	Game.traffic.density = 1.5; await tick(4)
	var v: Vehicle = Game.traffic.spawn(OS.get_environment("K") if OS.has_environment("K") else "suv", Vector3(CityData.cx(0) + 30, .1, CityData.az(0) - 2), PI / 2); await tick(.5); P.teleport(v.door_pos(true)); P.begin_enter(v); await tick(2.5); print("dentro ", P.vehicle == v)
	Ctl.held["gas"] = true; await tick(4); await shot("veloz"); print("v ", v.spd, " hp ", v.hp, " cars lane ", Game.traffic.cars.filter(func(c): return c.mode == 0).size(), " phys ", Game.traffic.cars.filter(func(c): return c.mode == 1).size())
	await tick(4); await shot("tras choque"); print("v ", v.spd, " hp ", v.hp, " pos ", v.global_position)
	Ctl.held["gas"] = false; Ctl.held["brake"] = true; await tick(2); v.damage(200, null); await tick(3); await shot("fuego"); await tick(2.0); await shot("explota"); print("dead v ", v.dead, " p ", P.dead)
## Partida real (main) con robot que completa misiones: args: mision m<N>
func auto_mission(i: int):
	var M: Missions = Game.missions; M.fast = true; Game.data.mission = i; P.god = true; P.give("rifle", 400); Game.data.libre = true
	Game.hud.play_mode(); await jump([CityData.POI.casa, CityData.POI.taller, M.mid(1, 1, "n"), M.mid(5, 3, "w"), M.mid(6, -1, "s"), M.mid(0, 0, "s"), M.mid(-5, -1, "s"), CityData.POI.clinica, M.mid(3, -4, "s"), M.mid(-3, 0, "n"), M.mid(0, -5, "n"), Vector3(CityData.path_x(-640), CityData.height(CityData.path_x(-640), -640), -640)][i])
	M.start_story(i); var t := 0.0; var last := ""; var s0 := n
	while Game.data.mission == i and t < 120:
		await tick(.25); t += .25
		var ob: String = Game.hud.pad.obj; var k := ob.split(" · quedan")[0]
		if k != last: last = k; print("  [%.0f] %s | %s" % [t, M.step, ob]); if n - s0 < 6 and last != "": await shot(last)
		if M.active == "" and Game.data.mission == i: print("  !! fallida: ", Game.hud.pad.big_sub); break
		if OS.has_environment("DBG") and fmod(t, 5.0) == 0: print("   dbg ", t, " sc=", M.in_scene, " fz=", P.frozen, " en=", P.enter, " veh=", P.vehicle, " hot=", M.hot.size(), " tp=", M.target_pos, " pos=", P.global_position)
		if M.in_scene or P.frozen or !P.enter.is_empty(): continue
		var tp = M.target_pos
		if "Sube al" in ob or "Súbete" in ob:
			if P.vehicle:
				P.exit_vehicle(); await tick(.6); continue
			for v in M.keep:
				if tp != null and is_instance_valid(v) and !v.dead and v.global_position.distance_to(tp) < 1.5:
					P.teleport(v.door_pos(true)); await tick(.1); P.begin_enter(v); await tick(1.3); break
		elif "Baja del" in ob:
			P.exit_vehicle(); await tick(.6)
		elif "Escapa" in ob:
			if int(t * 4) % 24 == 0: await jump(P.global_position + Vector3(0, 0, 130) * (1 if P.global_position.z < 100 else -1), P.vehicle)
			Game.police.evade += 4; Game.police.visible_ = false
		elif "Dispárale al" in ob:
			for v in M.keep:
				if is_instance_valid(v) and v.kind == "truck": v.damage(25, P)
		elif !M.hot.is_empty():
			for e in M.hot:
				if is_instance_valid(e) and !e.dead and e.global_position.distance_to(P.global_position) < 90:
					e.take_damage(34, P, e.chest(), Vector3.FORWARD); break
		elif tp != null: await jump(tp, P.vehicle)
	print("MISION ", i + 1, " ", "OK" if Game.data.mission == i + 1 else "NO COMPLETADA", " t=", t, " dinero ", Game.data.money)
func tp_far(M) -> bool: return M.target_pos != null and P.vehicle.global_position.distance_to(M.target_pos) > 1.5
func jump(p: Vector3, v: Vehicle = null):
	if v: Game.traffic.place(v, Transform3D(v.global_basis, Vector3(p.x, p.y + .4, p.z))); v.linear_velocity = Vector3.ZERO; P.global_position = v.global_position
	else: P.teleport(Vector3(p.x, p.y + .3, p.z), 0)
	var t := 0
	while !Game.world.ready_around(p) and t < 600: await get_tree().process_frame; OS.delay_msec(3); t += 1
	await tick(.3)
func misiones():
	for s in OS.get_environment("MI").split(","): await auto_mission(int(s) - 1); 
func trabajos():
	var M: Missions = Game.missions; M.fast = true; P.god = true; P.give("rifle", 400)
	for k in OS.get_environment("JO").split(","):
		var s0: int = Game.data.side; var m0: int = Game.data.money; await jump(M.jobs()[k]); M.start_job(k); var t := 0.0
		while Game.data.side == s0 and t < 90:
			await tick(.25); t += .25
			if M.active == "": break
			if P.frozen: continue
			var tp = M.target_pos
			if P.vehicle == null and P.enter.is_empty():
				for v in M.keep: if is_instance_valid(v) and tp != null and v.global_position.distance_to(tp) < 1.5: P.teleport(v.door_pos(true)); await tick(.1); P.begin_enter(v); await tick(1.4); break
				if P.vehicle: continue
			for e in M.foes: if is_instance_valid(e) and !e.dead: e.take_damage(40, P, e.chest(), Vector3.FORWARD); break
			if tp != null and P.enter.is_empty():
				if P.vehicle: Game.traffic.place(P.vehicle, Transform3D(P.vehicle.global_basis, Vector3(tp.x, .3, tp.z))); P.vehicle.linear_velocity = Vector3.ZERO; await tick(.2)
				else: await jump(tp)
		print("TRABAJO ", k, " ", "OK" if Game.data.side > s0 and Game.data.money > m0 else "FALLO", " +", Game.data.money - m0, " t=", t); if P.vehicle: P.exit_vehicle(); await tick(.5)
func piso():
	for q in [Vector3(214,0,214),Vector3(209,0,215),Vector3(206,0,206),Vector3(143.6,0,235.8),Vector3(530,0,284),Vector3(326,0,-279)]:
		await jump(q); var h := Combat.ray(q + Vector3(0, 2.0, 0), q - Vector3(0, 5, 0), 1); print("piso ", q, " -> ", h.get("position"), " jug ", P.global_position)
		await shot("piso")
func vistas():
	Game.hud.visible = false; var W = Game.world
	if OS.has_environment("LL"): W.set_weather(1.0); W.cloud = .95; W.rain = 1.0; W.sky_t = 0; W._wet = 1.0
	P.visible = false
	for q in [[Vector3(-60, 3, 4), Vector3(60, 5, -6)], [Vector3(60, 9, 50), Vector3(10, 5, -20)], [Vector3(-420, 4, -10), Vector3(-370, 3, -40)], [Vector3(-560, 7, 12), Vector3(-610, 4, -40)], [Vector3(300, 3, 4), Vector3(360, 7, -40)], [Vector3(117, 50, -690), Vector3(60, 10, 0)]]:
		if OS.has_environment("LL"): W.rain = 1.0
		W.focus = q[0]; await jump(Vector3(q[0].x, .3, q[0].z) if q[0].z > -440 else Vector3(118, 35, -700)); Game.cam.play_shot(q[0], q[0], q[1], q[1], 99, 62); await tick(1.2); await shot("v")
func noche():
	await jump(Vector3(-60, .2, 5.5)); var v: Vehicle = Game.traffic.spawn("sport", Vector3(-56, .3, 5.5), -PI / 2); P.begin_enter(v); await tick(3.5); await shot("faros"); Game.cam.toggle(); await tick(1); await shot("interior")
func rendimiento():
	Game.hud.play_mode(); await tick(4); var a: Array = []; var b: Array = []; var c: Array = []; Ctl.move = Vector2(0, -1)
	for k in 360:
		await get_tree().physics_frame
		a.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000); b.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000); c.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	for x in [a, b, c]: x.sort()
	print("REND q=", Game.cfg.get("quality"), " fisica ms med/p95 ", a[180], "/", a[342], " proceso med ", b[180], "/", b[342], " draws ", c[180], " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " autos ", Game.traffic.cars.size(), " peatones ", Game.crowd.peds.size(), " memtex MB ", Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6, " vram ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6)
func med(t: String):
	var a: Array = []
	for k in 300: var t0 := Time.get_ticks_usec(); await get_tree().process_frame; a.append((Time.get_ticks_usec() - t0) / 1000.0)
	a.sort(); print("PERF %-28s cuadro ms mediana %.2f p95 %.2f max %.1f" % [t, a[150], a[285], a[299]])
func perfil():
	Game.hud.play_mode(); await tick(5); await med("todo")
	Game.hud.pad.set_process(false); Game.hud.pad.visible = false; await med("sin hud")
	Game.world.set_process(false); await med("sin world")
	Game.traffic.set_physics_process(false); await med("sin traffic (ia)")
	for v in Game.traffic.cars + Game.traffic.loose: v.set_physics_process(false); v.set_process(false)
	await med("sin vehiculos")
	for v in Game.traffic.cars: if v.driver and v.driver is Node: pass
	Game.crowd.set_physics_process(false)
	for p in Game.crowd.peds: p.set_physics_process(false)
	await med("sin peatones fis")
	var n := 0
	for r in get_tree().root.find_children("*", "AnimationTree", true, false): r.active = false; n += 1
	await med("sin animtree %d" % n)
	P.set_physics_process(false); await med("sin jugador"); Sfx.set_process(false); Game.missions.set_physics_process(false); Game.police.set_physics_process(false); await med("sin resto")

## ataque real: el jugador no dispara ni es invencible
func ritmo():
	var i := int(OS.get_environment("MI")) - 1; var M: Missions = Game.missions; M.fast = true; Game.data.libre = true; Game.data.mission = i; Game.hud.play_mode()
	var at: Vector3 = [CityData.POI.casa, M.mid(1, 1, "n"), M.mid(5, 3, "w"), M.mid(6, -1, "s"), M.mid(0, 0, "s")][i] if i < 5 else CityData.POI.casa
	await jump(at); P.god = false; var hp0: float; var t := 0.0; var first := -1.0
	if i == 5: M._ambush()
	else: M.start_story(i)
	hp0 = P.hp + P.armor
	while t < 60 and !P.dead:
		await tick(.25); t += .25
		if first < 0 and P.hp + P.armor < hp0: first = t
		if fmod(t, 5.0) == 0:
			var o := ""; for f in M.foes: if is_instance_valid(f): o += " %d%s%s" % [int(f.global_position.distance_to(P.global_position)), "v" if f.vehicle else "", "x" if f.dead else ""]
			print("  t=%d vida %d+%d  narcos a (m):%s" % [t, P.hp, P.armor, o])
	print("RITMO ", i + 1, " primer impacto ", first, " s, ", "cae" if P.dead else "sigue vivo", " a los ", t, " s sin defenderse")
func traza():
	var M: Missions = Game.missions; Game.data.libre = true; Game.hud.play_mode(); await jump(CityData.POI.casa); P.god = true
	for rep in 2:
		var hs := M._hunters(1, ["pistola"], .3); var v: Vehicle = hs[0]
		for k in 16: await tick(1); if is_instance_valid(v): print("%d d=%d pos=%s yaw=%.1f v=%.1f st=%.2f th=%.1f br=%.1f dir=%s rev=%.1f av=%.2f path=%s" % [k, v.global_position.distance_to(P.global_position), v.global_position.snapped(Vector3.ONE), v.global_rotation.y, v.spd, v.steer, v.throttle, v.brake, v.ai.get("direct"), v.ai.get("rev", 0), v.ai.get("av", 0), v.ai.get("path", []).map(func(x): return Vector2i(x.x, x.z))])
func alcance():
	P.god = true; Game.data.libre = true; var M: Missions = Game.missions; M.amb_t = 1e9; var S := {}
	for k in M.shops(): S["tienda " + k] = [M.shops()[k], 2.5]
	for k in M.jobs(): S["trabajo " + k] = [M.jobs()[k], 2.5]
	for d in [["mercado", M.mid(1, 1, "n"), 50], ["bodega", M.mid(5, 3, "c"), 50], ["americas", M.mid(6, -1, "s", 12.0), 4], ["catedral", M.mid(0, 0, "s", -2.4), 30], ["marimba", M.mid(-5, -1, "s", 9.0), 10], ["kristal", M.mid(-7, 0, "n"), 10], ["clinica", CityData.POI.clinica + Vector3(0, 0, 4), 9], ["obra", M.mid(3, -4, "c"), 50], ["torton", Traffic.lane_a(Vector2i(-3, 0), Vector2i(1, 0), 0) + Vector3(26, .05, 0), 50], ["palacio", M.mid(-1, -1, "s"), 6]]: S["mision " + d[0]] = [d[1], float(d[2])]
	for k in S:
		var p: Vector3 = S[k][0]; await jump(Game.traffic.curb(p)); await tick(.3); var map := get_world_3d().navigation_map
		var c: Vector3 = Game.traffic.curb(p); var path := NavigationServer3D.map_get_path(map, c, p, true); var e: float = M.flat(path[-1], p) if path.size() > 0 else 999.0
		print("ALC ", "ok  " if e < S[k][1] else "MAL ", k, " ", p, " falta ", snappedf(e, .1), " m, desde la calle ", snappedf(M.flat(c, p), 1))
func pbr():
	# fotos fijas de materiales para comparar antes y despues (LLUVIA=1 moja la calle)
	P.god = true; Game.data.libre = true; Game.hud.visible = false; Game.missions.amb_t = 1e9; var W: World = Game.world; var h := W.hour; W.day_speed = 0.0
	if OS.has_environment("LLUVIA"): W.rain = 1.0; W.rain_t = 1.0
	var cam := Camera3D.new(); cam.fov = 62; add_child(cam)
	for s in [["pared", Vector3(150, 1.7, 84), Vector3(-1, .02, .35)], ["calle", Vector3(104, 1.5, 60), Vector3(.25, -.28, 1)], ["centro", Vector3(20, 2.2, 62), Vector3(.9, -.03, .45)], ["taller", Vector3(214, 1.8, 236), Vector3(-.2, -.02, -1)], ["cerro", Vector3(-60, 40, -500), Vector3(.2, -.35, -1)], ["heroe", Vector3(150, .2, 86), Vector3.ZERO], ["auto", Vector3(104, 1.2, 60), Vector3.ZERO]]:
		if OS.has_environment("SOLO") and !(s[0] in OS.get_environment("SOLO").split(",")): continue
		await jump(Vector3(s[1].x, .2, s[1].z)); await tick(.6); W.hour = h; P.visible = s[0] == "heroe"
		if s[0] == "heroe": cam.global_position = P.global_position + Vector3(-sin(P.facing), 0, -cos(P.facing)) * 1.7 + Vector3(.4, 1.5, 0); cam.look_at(P.global_position + Vector3(0, 1.25, 0))
		elif s[0] == "auto":
			var v: Vehicle = null
			for q in Game.traffic.cars: if v == null or q.global_position.distance_to(P.global_position) < v.global_position.distance_to(P.global_position): v = q
			if v == null: print("sin auto"); continue
			cam.global_position = v.global_position - v.forward() * -3.6 + Vector3(2.2, 1.5, 0); cam.look_at(v.global_position + Vector3(0, .6, 0))
		else: cam.global_position = s[1]; cam.look_at(s[1] + s[2])
		cam.make_current(); await shot(s[0])
