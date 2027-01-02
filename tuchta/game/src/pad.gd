class_name Pad extends Control
## Dibujo del HUD en partida y lectura multitactil.
var h: Hud
var fingers := {}
var joy_c := Vector2.ZERO
var joy_p := Vector2.ZERO
var btns := {}              # nombre -> [centro, radio]
var toasts: Array = []
var sub := ""; var sub_who := ""; var sub_t := 0.0
var obj := ""
var timer := -1.0
var bar := -1.0; var bar_name := ""
var big_t := 0.0; var big_s := ""; var big_c := Color.WHITE; var big_sub := ""
var vn := ""; var vn_t := 0.0
var letter := 0.0
var zone_s := ""; var zone_t := 0.0
var route: Array = []; var route_t := 0.0
var aim_lock := false
var S := 1.0
var mg := Rect2()
var tip := ""; var tip_t := 0.0

func add_toast(t: String, c: Color): toasts.append([t, c, 3.6]); if toasts.size() > 4: toasts.pop_front()
func release_all(): fingers.clear(); aim_lock = false
func playing() -> bool: return h.mode == "play" and Game.player != null and Game.started

func _layout():
	btns.clear()
	if !playing() or !Game.cam.cine.is_empty(): return
	var P: Player = Game.player; var W := size.x - 16; var H := size.y - 14; S = float(Game.cfg.hud)
	var b := func(n: String, x: float, y: float, r: float): btns[n] = [Vector2(W - x * S, H - y * S), r * S]
	if P.dead: return
	btns["pause"] = [Vector2(size.x / 2 + 0, 30), 22.0]
	if P.vehicle:
		b.call("gas", 88, 150, 62); b.call("brake", 232, 100, 52); b.call("hand", 92, 290, 36); b.call("use", 200, 232, 38); b.call("view", 300, 240, 32); b.call("horn", 340, 70, 32)
		if P.weapon in ["pistola", "sub"]: b.call("fire", 92, 390, 40)
		b.call("swap", 190, 335, 30)
		if Game.cfg.get("arrows", false):
			btns["left"] = [Vector2(100 * S + 10, H - 100 * S), 58 * S]; btns["right"] = [Vector2(250 * S + 10, H - 100 * S), 58 * S]
	else:
		b.call("fire", 100, 190, 58); b.call("aim", 232, 232, 42); b.call("cover", 226, 118, 46); b.call("jump", 92, 64, 38); b.call("crouch", 330, 62, 34); b.call("reload", 92, 312, 32); b.call("swap", 186, 342, 32); b.call("view", 338, 168, 30); b.call("use", 340, 288, 40)
		btns["sprint"] = [Vector2(290 * S, H - 236 * S), 34 * S]

func _input(e):
	if Ctl.bot or !playing(): return
	if e is InputEventScreenTouch:
		if e.pressed and !Game.cam.cine.is_empty(): Ctl.press("skip"); return
		if e.pressed: _down(e.index, e.position)
		else: _up(e.index)
	elif e is InputEventScreenDrag and fingers.has(e.index):
		var f: Dictionary = fingers[e.index]; f.p = e.position
		if f.r == "joy": joy_p = e.position
		elif f.r in ["look", "fire", "aim"]: Ctl.look += e.relative * 1.35 * 720.0 / size.y
func _down(i: int, p: Vector2):
	for n in btns:
		if p.distance_to(btns[n][0]) < btns[n][1] * 1.18:
			fingers[i] = {"r": n, "p": p}
			Input.vibrate_handheld(12)
			match n:
				"pause": fingers.erase(i); h.open_pause()
				"aim": if Game.cfg.get("aimtog", true): aim_lock = !aim_lock
				"jump", "crouch", "cover", "reload", "swap", "use", "view": Ctl.press(n)
			return
	if p.x < size.x * .42 and p.y > size.y * .30:
		for f in fingers.values(): if f.r == "joy": return
		fingers[i] = {"r": "joy", "p": p}; joy_c = p; joy_p = p
	else: fingers[i] = {"r": "look", "p": p}
func _up(i: int): fingers.erase(i)

func _process(dt: float):
	_layout()
	if !Ctl.bot:
		var on := {}; var joy := false
		for f in fingers.values():
			on[f.r] = true
			if f.r == "joy": joy = true
		var P = Game.player; var inv: bool = P != null and P.vehicle != null
		if inv or P == null or P.dead or P.weapon == "punos": aim_lock = false
		var th := {"fire": on.has("fire"), "aim": aim_lock or (on.has("aim") and !Game.cfg.get("aimtog", true)), "sprint": on.has("sprint"), "gas": on.has("gas"), "brake": on.has("brake"), "hand": on.has("hand"), "horn": on.has("horn")}
		Ctl.touch_move = Vector2.ZERO; Ctl.touch_steer = 0
		if joy:
			var R := 78.0 * S; var d := (joy_p - joy_c) / R
			if d.length() > 1.0: joy_c = joy_p - (joy_p - joy_c).normalized() * R # la base sigue al pulgar
			d = d.limit_length(1)
			if inv: Ctl.touch_steer = signf(d.x) * pow(absf(d.x), 1.4)
			else: Ctl.touch_move = Vector2(d.x, -d.y) if d.length() > .12 else Vector2.ZERO
		if on.has("left"): Ctl.touch_steer = -1
		if on.has("right"): Ctl.touch_steer = 1
		if on.has("sprint") and Ctl.touch_move == Vector2.ZERO: Ctl.touch_move = Vector2(0, 1)
		Ctl.touch_held = th
	for t in toasts.duplicate():
		t[2] -= dt
		if t[2] <= 0: toasts.erase(t)
	big_t -= dt; vn_t -= dt; zone_t -= dt; sub_t -= dt; if big_t <= 0: tip_t -= dt
	if sub_t <= 0: sub = ""
	letter = move_toward(letter, 1.0 if (Game.cam and !Game.cam.cine.is_empty() and h.mode != "menu") else 0.0, dt * 3)
	if playing():
		var z := CityData.zone(Game.player.global_position)
		if z != zone_s: zone_s = z; zone_t = 4
		route_t -= dt
		if route_t < 0:
			route_t = .8; var tg = Game.missions.gps(); route = []
			if tg != null:
				var pts: Array = Game.traffic.route(Game.player.global_position, tg)
				while pts.size() > 1 and (pts[1] - pts[0]).dot(pts[0] - Game.player.global_position) < 0: pts.pop_front()
				route = [Game.player.global_position] + pts + [tg]
	queue_redraw()

## ---------- DIBUJO ----------
func txt(p: Vector2, t: String, sz: int, c := Color.WHITE, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, f: Font = null, ol := 5):
	if f == null: f = h.f_txt
	if al == HORIZONTAL_ALIGNMENT_RIGHT and w < 0: p.x -= f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x; al = HORIZONTAL_ALIGNMENT_LEFT
	elif al == HORIZONTAL_ALIGNMENT_CENTER and w < 0: p.x -= f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x / 2; al = HORIZONTAL_ALIGNMENT_LEFT
	draw_string_outline(f, p, t, al, w, sz, ol, Color(0, 0, 0, .65 * c.a)); draw_string(f, p, t, al, w, sz, c)
func _draw():
	if h.mode == "menu": return
	if letter > 0:
		var q := size.y * .11 * letter; draw_rect(Rect2(0, 0, size.x, q), Color.BLACK); draw_rect(Rect2(0, size.y - q, size.x, q), Color.BLACK)
	if h.mode in ["pause", "shop"]: return
	_subs()
	if !playing(): return
	if Game.cam.cine.is_empty():
		_status(); _minimap(); _markers()
		if !Ctl.bot or OS.has_environment("HUDBTN"): _buttons()
		_reticle()
	_messages()
func _subs():
	if sub == "": return
	var f = h.f_txt; var cn: bool = letter > .5; var w := minf(size.x * (.66 if cn else .37), 860); var y := size.y - (20.0 if cn else 34.0)
	var ls: Array = []; var cur := ""
	for word in sub.split(" "):
		if f.get_string_size(cur + " " + word, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x > w: ls.append(cur); cur = word
		else: cur = (cur + " " + word).strip_edges()
	ls.append(cur); y -= (ls.size() - 1) * 28
	if cn: y = size.y - size.y * .11 + 30 if ls.size() > 1 else y - 12
	if sub_who != "": txt(Vector2(size.x / 2, y - (36 if cn else 27)), sub_who, 18, Hud.ORO, HORIZONTAL_ALIGNMENT_CENTER)
	for l in ls: txt(Vector2(size.x / 2, y), l, 23, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, -1, null, 7); y += 28
func _messages():
	var y := 150.0
	if obj != "" and Game.cam.cine.is_empty():
		var M = Game.missions; var ds := ""
		if M.target_pos != null: ds = "   %d m" % int(M.flat(M.target_pos, Game.player.global_position))
		var tw: float = h.f_txt.get_string_size(obj + ds, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x; var rw := maxf(tw + 44, 250)
		draw_style_box(h._box(Color(.04, .045, .06, .74), 8), Rect2(size.x / 2 - rw / 2, 56, rw, 62 if M.step != "" else 42))
		if M.step != "": txt(Vector2(size.x / 2, 76), M.step, 14, Color(1, 1, 1, .8), HORIZONTAL_ALIGNMENT_CENTER, -1, null, 3)
		var ox := size.x / 2 - tw / 2; var oy := 106.0 if M.step != "" else 86.0
		txt(Vector2(ox, oy), obj, 25, Color("ffe08a") if M.hot.is_empty() else Color("ff9a86"), HORIZONTAL_ALIGNMENT_LEFT, -1, null, 4)
		if ds != "": txt(Vector2(ox + tw, oy), ds.strip_edges(), 25, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, -1, null, 4)
		if timer >= 0: txt(Vector2(size.x / 2, 152), "%d:%02d" % [int(timer) / 60, int(timer) % 60], 32, Color("ff8a70") if timer < 15 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, -1, h.f_big)
		if bar >= 0: 
			var bw := 260.0; var o := Vector2(size.x / 2 - bw / 2, 126 if timer < 0 else 162); draw_rect(Rect2(o, Vector2(bw, 9)), Color(0, 0, 0, .6)); draw_rect(Rect2(o + Vector2(1, 1), Vector2((bw - 2) * clampf(bar, 0, 1), 7)), Color("e8533f")); txt(o + Vector2(bw / 2, 26), bar_name, 15, Color(1, 1, 1, .85), HORIZONTAL_ALIGNMENT_CENTER)
	for t in toasts: txt(Vector2(26 + mg.size.x + 18, 44 + y - 150), t[0], 19, Color(t[1], clampf(t[2], 0, 1))); y += 27
	if tip_t > 0 and big_t <= 0 and Game.cam.cine.is_empty():
		var w := minf(560, size.x * .5); var r := Rect2(size.x / 2 - w / 2, size.y * .27, w, 62); draw_style_box(h._box(Color(.04, .045, .06, .82), 8, 4, Hud.ORO), r); draw_multiline_string(h.f_txt, r.position + Vector2(18, 26), tip, HORIZONTAL_ALIGNMENT_LEFT, w - 32, 17, 2, Color.WHITE)
	if big_t > 0:
		var a := clampf(big_t, 0, 1) * clampf((3.0 - big_t) * 4, 0, 1); txt(Vector2(size.x / 2, size.y * .40), big_s, 62, Color(big_c, a), HORIZONTAL_ALIGNMENT_CENTER, -1, h.f_big, 10)
		if big_sub != "": txt(Vector2(size.x / 2, size.y * .40 + 34), big_sub, 26, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER)
func _star(c: Vector2, r: float, col: Color):
	var p := PackedVector2Array(); for k in 10: p.append(c + Vector2(0, -r if k % 2 == 0 else -r * .42).rotated(k * PI / 5))
	draw_colored_polygon(p, col)
func _status():
	var P: Player = Game.player; var x := size.x - 28.0
	txt(Vector2(x, 46), "$%s" % _num(Game.data.money), 38, Color("9fe0a0"), HORIZONTAL_ALIGNMENT_RIGHT, -1, h.f_big)
	var st: int = Game.police.stars
	for k in 5:
		var on := k < st; var bl = on and !Game.police.visible_ and int(Time.get_ticks_msec() / 300) % 2 == 0
		if st > 0: _star(Vector2(x - 12 - (4 - k) * 28, 68), 12, Color(1, 1, 1, .95) if on and !bl else Color(0, 0, 0, .45))
	var wy := 112.0 if st > 0 else 82.0
	if P.weapon != "punos": txt(Vector2(x, wy), "%d / %d" % [P.mag.get(P.weapon, 0), P.ammo.get(P.weapon, 0)], 30, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, -1, h.f_big); txt(Vector2(x, wy + 22), Weapons.T[P.weapon].name, 15, Color(1, 1, 1, .8), HORIZONTAL_ALIGNMENT_RIGHT)
	txt(Vector2(size.x / 2 - 44, 38), "%02d:%02d" % [int(Game.world.hour), int(fmod(Game.world.hour, 1) * 60)], 20, Color(1, 1, 1, .9), HORIZONTAL_ALIGNMENT_RIGHT, -1, h.f_big)
	if P.vehicle and !OS.has_environment("NOSP"):
		var v := P.vehicle; var c := Vector2(size.x / 2, size.y - 54 if sub == "" else size.y - 140.0)
		txt(c, "%d" % int(absf(v.spd) * 3.6), 60, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, -1, h.f_big); txt(c + Vector2(0, 20), "km/h", 15, Color(1, 1, 1, .8), HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(Rect2(c + Vector2(-60, 28), Vector2(120, 5)), Color(0, 0, 0, .5)); draw_rect(Rect2(c + Vector2(-60, 28), Vector2(120 * clampf(v.hp / 100, 0, 1), 5)), Color("9fe0a0") if v.hp > 45 else Color("e8533f"))
		if vn_t > 0: txt(Vector2(x, size.y * .5), vn, 34, Color(1, 1, 1, clampf(vn_t, 0, 1)), HORIZONTAL_ALIGNMENT_RIGHT, -1, h.f_big)
static func _num(n: int) -> String:
	var s := str(n); var o := ""
	while s.length() > 3: o = "," + s.right(3) + o; s = s.left(-3)
	return s + o
func _minimap():
	var sz := Vector2(206, 158) * lerpf(1, float(Game.cfg.hud), .6); mg = Rect2(Vector2(24, 20), sz); var P: Player = Game.player
	draw_rect(mg.grow(3), Color(0, 0, 0, .55)); draw_rect(mg, Color("29342f"))
	var z := 1.05 if !P.vehicle else .72; var yaw: float = Game.cam.yaw; var o := P.global_position; var c := mg.get_center() + Vector2(0, sz.y * .14)
	var T := Transform2D(0, c) * Transform2D(0, Vector2(z, z), 0, Vector2.ZERO) * Transform2D(yaw, Vector2.ZERO) * Transform2D(0, Vector2(-o.x, -o.z))
	# manzanas recortadas al marco
	var R := sz.length() / z * .62; var clip := PackedVector2Array([mg.position, Vector2(mg.end.x, mg.position.y), mg.end, Vector2(mg.position.x, mg.end.y)])
	var road := Rect2(CityData.cx(-7) - 6, CityData.az(-5) - 6, CityData.cx(7) - CityData.cx(-7) + 12, CityData.az(5) - CityData.az(-5) + 12)
	_poly(T, road, clip, Color("59636e"))
	for i in range(maxi(-7, int((o.x - R) / 96) - 1), mini(6, int((o.x + R) / 96) + 1) + 1):
		for j in range(maxi(-5, int((o.z - R) / 82) - 1), mini(4, int((o.z + R) / 82) + 1) + 1):
			var t := CityData.btype(i, j); _poly(T, CityData.block(i, j), clip, Color("3f7a4d") if t in ["parque_central", "marimba", "parque", "cancha"] else Color("363c46"))
	if route.size() > 1:
		for k in route.size() - 1: _seg(T * Vector2(route[k].x, route[k].z), T * Vector2(route[k + 1].x, route[k + 1].z), Color("ffcf4a"), 4)
	if Game.police.stars > 0:
		for u in Game.police.units: if is_instance_valid(u.v) and u.act: _dot(T, u.v.global_position, Color("ff4a4a") if int(Time.get_ticks_msec() / 250) % 2 == 0 else Color("4a7dff"), 4, false)
		if Game.police.heli: _dot(T, Game.police.heli.global_position, Color("7db0ff"), 5, false)
	for a in Actor.all: if a is Soldier and !a.dead and a.state == "combat" and a.faction == "banda": _dot(T, a.global_position, Color("ff5a4f"), 4, false)
	for b in Game.missions.blips(): _dot(T, b.p, b.c, 7, b.get("edge", false), b.s)
	var d := Vector2(0, -9).rotated(yaw - P.facing if !P.vehicle else yaw - P.vehicle.global_rotation.y); draw_colored_polygon(PackedVector2Array([c + d, c + d.rotated(2.45), c - d * .35, c + d.rotated(-2.45)]), Color.WHITE)
	# vida y chaleco
	var y := mg.end.y + 7; var w := mg.size.x
	draw_rect(Rect2(mg.position.x - 3, y, w * .5, 9), Color(0, 0, 0, .55)); draw_rect(Rect2(mg.position.x - 2, y + 1, (w * .5 - 2) * P.hp / 100.0, 7), Color("6fcf7c") if P.hp > 30 else Color("e8533f"))
	draw_rect(Rect2(mg.position.x + w * .5 + 3, y, w * .28, 9), Color(0, 0, 0, .55)); draw_rect(Rect2(mg.position.x + w * .5 + 4, y + 1, (w * .28 - 2) * P.armor / 100.0, 7), Color("69b4ff"))
	draw_rect(Rect2(mg.position.x + w * .78 + 7, y, w * .22 - 4, 9), Color(0, 0, 0, .55)); draw_rect(Rect2(mg.position.x + w * .78 + 8, y + 1, (w * .22 - 6) * P.stamina, 7), Color("f2c94c"))
	txt(Vector2(mg.position.x, y + 30), CityData.street(o), 15, Color(1, 1, 1, .85))
	if zone_t > 0: txt(Vector2(mg.position.x, y + 56), zone_s, 25, Color(Hud.ORO, clampf(zone_t, 0, 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, h.f_big)
func _poly(T: Transform2D, r: Rect2, clip: PackedVector2Array, c: Color):
	var p := T * PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	for q in Geometry2D.intersect_polygons(p, clip): if q.size() > 2 and !Geometry2D.triangulate_polygon(q).is_empty(): draw_colored_polygon(q, c)
func _seg(a: Vector2, b: Vector2, c: Color, w: float):
	for q in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), PackedVector2Array([mg.position, Vector2(mg.end.x, mg.position.y), mg.end, Vector2(mg.position.x, mg.end.y)])): if q.size() > 1: draw_polyline(q, c, w)
func _dot(T: Transform2D, p: Vector3, c: Color, r: float, edge: bool, s := ""):
	var q := T * Vector2(p.x, p.z); var in_ := mg.grow(-r).has_point(q)
	if !in_:
		if !edge: return
		q = q.clamp(mg.position + Vector2(r, r), mg.end - Vector2(r, r))
	draw_circle(q, r + 1.5, Color(0, 0, 0, .7)); draw_circle(q, r, c)
	if s != "": draw_string(h.f_big, q + Vector2(-8, 5), s, HORIZONTAL_ALIGNMENT_CENTER, 16, 13, Color.BLACK)
func _markers():
	for f in Game.missions.hot: # enemigos de la mision
		if !is_instance_valid(f) or f.dead: continue
		var q: Vector3 = f.global_position + Vector3(0, 2.25, 0)
		if Game.cam.is_position_behind(q): continue
		var e: Vector2 = Game.cam.unproject_position(q)
		draw_colored_polygon(PackedVector2Array([e + Vector2(-8, -11), e + Vector2(8, -11), e + Vector2(0, 2)]), Color("ff4a3d"))
	var t = Game.missions.target_pos
	if t == null: return
	var p: Vector3 = t + Vector3(0, 2.6, 0); var d := p.distance_to(Game.player.global_position)
	if Game.cam.is_position_behind(p): return
	var s: Vector2 = Game.cam.unproject_position(p)
	if s.x < 30 or s.y < 30 or s.x > size.x - 30 or s.y > size.y - 30: return
	draw_colored_polygon(PackedVector2Array([s + Vector2(-9, -12), s + Vector2(9, -12), s + Vector2(0, 2)]), Color(Hud.ORO, .9)); txt(s + Vector2(0, -18), "%d m" % int(d), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
func _reticle():
	var P: Player = Game.player; var c := size / 2
	if P.hurt_t > 0: # direccion del dano + viñeta
		var a := P.hurt_t * .5
		for k in 4: draw_rect(Rect2(Vector2.ZERO, size).grow(-k * 9), Color(.8, .05, .02, a * (.5 - k * .11)), false, 18)
		if P.hurt_dir.length() > .1: var l := P.hurt_dir.rotated(Vector3.UP, -Game.cam.yaw); var an := atan2(l.x, -l.z); draw_arc(c, 120, an - PI / 2 - .3, an - PI / 2 + .3, 12, Color(1, .15, .1, a * 2), 7)
	if (P.aiming or P.blind_t > 0) and P.weapon != "punos":
		if P.weapon == "largo" and P.aiming:
			var r := size.y * .44; draw_rect(Rect2(0, 0, c.x - r, size.y), Color.BLACK); draw_rect(Rect2(c.x + r, 0, size.x, size.y), Color.BLACK); draw_arc(c, r + size.y * .22, 0, TAU, 64, Color.BLACK, size.y * .44); draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(0, 0, 0, .8), 1.5); draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(0, 0, 0, .8), 1.5); return
		var col := Color("ff5a4f") if Game.cam.hover else Color(1, 1, 1, .9); var g: float = 7 + P.rig.ik.recoil * 11 + Vector2(P.velocity.x, P.velocity.z).length() * 2
		for k in 4: var d := Vector2(1, 0).rotated(k * PI / 2); draw_line(c + d * g, c + d * (g + 9), Color(0, 0, 0, .5), 4); draw_line(c + d * g, c + d * (g + 9), col, 2)
		draw_circle(c, 1.6, col)
	if P.hit_mark > 0: for k in 4: var d := Vector2(1, 0).rotated(k * PI / 2 + PI / 4); draw_line(c + d * 10, c + d * 20, Color(1, 1, 1, P.hit_mark * 5), 2.5)
	if P.cover_on:
		txt(Vector2(c.x, size.y - 24), "A cubierto" if !P.swap_hint.is_empty() and false else "", 15)
		if !P.swap_hint.is_empty() and !P.aiming:
			var q: Vector3 = P.swap_hint.pos + Vector3(0, .9, 0)
			if !Game.cam.is_position_behind(q): var s: Vector2 = Game.cam.unproject_position(q); draw_arc(s, 13, 0, TAU, 20, Color(.5, .85, 1, .9), 2.5); draw_line(s + Vector2(-5, 2), s + Vector2(0, -5), Color(.5, .85, 1), 2.5); draw_line(s + Vector2(5, 2), s + Vector2(0, -5), Color(.5, .85, 1), 2.5)
	if P.prompt != "" and !P.vehicle and (btns.has("use") or Ctl.bot):
		txt(Vector2(c.x, size.y * .74), P.prompt, 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	elif Game.missions.hint != "": txt(Vector2(c.x, size.y * .74), Game.missions.hint, 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
func _buttons():
	var on := {}; for f in fingers.values(): on[f.r] = true
	var P: Player = Game.player
	# palanca
	var jc := Vector2(128 * S + 10, size.y - 128 * S); var jp := jc
	if on.has("joy"): jc = joy_c; jp = joy_c + (joy_p - joy_c).limit_length(78 * S)
	if !btns.has("left"):
		draw_circle(jc, 78 * S, Color(0, 0, 0, .18)); draw_arc(jc, 78 * S, 0, TAU, 48, Color(1, 1, 1, .32), 2.0, true); draw_circle(jp, 33 * S, Color(1, 1, 1, .34 if on.has("joy") else .2))
	for n in btns:
		var c: Vector2 = btns[n][0]; var r: float = btns[n][1]; var act: bool = on.has(n) or (n == "aim" and aim_lock) or (n == "cover" and P.cover_on) or (n == "crouch" and P.crouched and !P.cover_on)
		var dim := 1.0
		if n == "use" and !P.vehicle and P.near_v == null and Game.missions.hint == "": dim = .35
		if n in ["aim", "reload"] and P.weapon == "punos": dim = .4
		draw_circle(c, r, Color(.95, .7, .2, .42) if act else Color(0, 0, 0, .24 * dim)); draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, (.75 if act else .4) * dim), 2.0, true)
		_icon(n, c, r * .52, Color(1, 1, 1, .92 * dim))
func _icon(n: String, c: Vector2, r: float, k: Color):
	var w := maxf(2.2, r * .13)
	match n:
		"fire":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-.32, .8) * r, c + Vector2(-.32, -.2) * r, c + Vector2(-.16, -.7) * r, c + Vector2(0, -.9) * r, c + Vector2(.16, -.7) * r, c + Vector2(.32, -.2) * r, c + Vector2(.32, .8) * r]), k); draw_line(c + Vector2(-.42, .5) * r, c + Vector2(.42, .5) * r, Color(0, 0, 0, .5), w)
		"aim":
			draw_arc(c, r * .62, 0, TAU, 28, k, w, true); for q in 4: var d := Vector2(1, 0).rotated(q * PI / 2); draw_line(c + d * r * .35, c + d * r, k, w)
		"cover":
			draw_rect(Rect2(c + Vector2(.05, -.85) * r, Vector2(.38, 1.7) * r), k); draw_circle(c + Vector2(-.38, -.35) * r, r * .22, k); draw_polyline(PackedVector2Array([c + Vector2(-.3, -.1) * r, c + Vector2(-.35, .4) * r, c + Vector2(-.8, .45) * r, c + Vector2(-.75, .85) * r]), k, w * 1.5)
		"jump": draw_polyline(PackedVector2Array([c + Vector2(-.6, .1) * r, c + Vector2(0, -.55) * r, c + Vector2(.6, .1) * r]), k, w * 1.3); draw_line(c + Vector2(0, -.5) * r, c + Vector2(0, .7) * r, k, w * 1.3)
		"crouch": draw_polyline(PackedVector2Array([c + Vector2(-.6, -.2) * r, c + Vector2(0, .45) * r, c + Vector2(.6, -.2) * r]), k, w * 1.3); draw_line(c + Vector2(-.6, .8) * r, c + Vector2(.6, .8) * r, k, w * 1.3)
		"reload": draw_arc(c, r * .65, -.3, TAU - 1.3, 26, k, w * 1.1, true); draw_colored_polygon(PackedVector2Array([c + Vector2(.25, -.95) * r, c + Vector2(.3, -.3) * r, c + Vector2(.8, -.62) * r]), k)
		"swap":
			for s in [-1, 1]: draw_line(c + Vector2(-.65, s * .3) * r, c + Vector2(.65, s * .3) * r, k, w * 1.1); draw_polyline(PackedVector2Array([c + Vector2(s * .3, s * .3 - .3) * r, c + Vector2(s * .68, s * .3) * r, c + Vector2(s * .3, s * .3 + .3) * r]), k, w * 1.1)
		"use":
			if Game.player.vehicle or Game.player.near_v: _car(c, r, k, w)
			else: draw_circle(c, r * .22, k); draw_arc(c, r * .62, 0, TAU, 24, k, w, true)
		"view": draw_rect(Rect2(c + Vector2(-.75, -.4) * r, Vector2(1.5, 1.0) * r), k, false, w); draw_circle(c + Vector2(0, .1) * r, r * .26, k); draw_rect(Rect2(c + Vector2(-.3, -.65) * r, Vector2(.6, .25) * r), k)
		"sprint": for q in 2: draw_polyline(PackedVector2Array([c + Vector2(-.55 + q * .55, -.55) * r, c + Vector2(0 + q * .55, 0) * r, c + Vector2(-.55 + q * .55, .55) * r]), k, w * 1.3)
		"gas": draw_rect(Rect2(c + Vector2(-.3, -.85) * r, Vector2(.6, 1.7) * r), k, false, w * 1.2); for q in 4: draw_line(c + Vector2(-.18, -.5 + q * .34) * r, c + Vector2(.18, -.5 + q * .34) * r, k, w)
		"brake": draw_rect(Rect2(c + Vector2(-.75, -.45) * r, Vector2(1.5, .9) * r), k, false, w * 1.2); for q in 4: draw_line(c + Vector2(-.45 + q * .3, -.22) * r, c + Vector2(-.45 + q * .3, .22) * r, k, w)
		"hand": draw_arc(c, r * .6, 0, TAU, 24, k, w, true); draw_string(h.f_big, c + Vector2(-r * .5, r * .36), "P", HORIZONTAL_ALIGNMENT_CENTER, r, int(r), k)
		"horn": draw_colored_polygon(PackedVector2Array([c + Vector2(-.7, -.2) * r, c + Vector2(-.2, -.25) * r, c + Vector2(.3, -.7) * r, c + Vector2(.3, .7) * r, c + Vector2(-.2, .25) * r, c + Vector2(-.7, .2) * r]), k); draw_arc(c + Vector2(.3, 0) * r, r * .45, -.8, .8, 10, k, w)
		"left", "right": var s := -1.0 if n == "left" else 1.0; draw_colored_polygon(PackedVector2Array([c + Vector2(s * .7, 0) * r, c + Vector2(-s * .45, -.65) * r, c + Vector2(-s * .45, .65) * r]), k)
		"pause": for s in [-.3, .3]: draw_line(c + Vector2(s, -.5) * r, c + Vector2(s, .5) * r, k, 4)
func _car(c: Vector2, r: float, k: Color, w: float):
	draw_polyline(PackedVector2Array([c + Vector2(-.9, .3) * r, c + Vector2(-.85, -.05) * r, c + Vector2(-.5, -.12) * r, c + Vector2(-.28, -.5) * r, c + Vector2(.35, -.5) * r, c + Vector2(.6, -.1) * r, c + Vector2(.9, 0) * r, c + Vector2(.9, .3) * r, c + Vector2(-.9, .3) * r]), k, w * 1.1)
	for s in [-.5, .5]: draw_circle(c + Vector2(s, .33) * r, r * .2, k)
