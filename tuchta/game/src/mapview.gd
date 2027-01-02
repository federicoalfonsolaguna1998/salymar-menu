class_name MapView extends Control
## Mapa completo: toca un punto para fijar destino.
var h: Hud
func w2m(p: Vector3) -> Vector2:
	var s := minf(size.x / 1560.0, size.y / 1330.0); return size / 2 + Vector2(p.x, p.z + 165) * s
func m2w(m: Vector2) -> Vector3:
	var s := minf(size.x / 1560.0, size.y / 1330.0); var q := (m - size / 2) / s; return Vector3(q.x, 0, q.y - 165)
func _gui_input(e):
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		Game.missions.waypoint = m2w(e.position); queue_redraw()
func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color("20302a"))
	var a := w2m(Vector3(CityData.cx(-7) - 8, 0, CityData.az(-5) - 8)); var b := w2m(Vector3(CityData.cx(7) + 8, 0, CityData.az(5) + 8)); var s := minf(size.x / 1560.0, size.y / 1330.0)
	draw_rect(Rect2(a, b - a), Color("5a6470"))
	for i in range(-7, 7):
		for j in range(-5, 5):
			var r := CityData.block(i, j); var t := CityData.btype(i, j)
			draw_rect(Rect2(w2m(Vector3(r.position.x, 0, r.position.y)), r.size * s), {"parque_central": Color("3f7a4d"), "marimba": Color("3f7a4d"), "parque": Color("3f7a4d"), "cancha": Color("4d8a55"), "centro": Color("3a3f4a"), "colonia": Color("343a42"), "periferia": Color("30363a")}.get(t, Color("4a4238")))
	var pts := PackedVector2Array(); for z in range(-445, -700, -15): pts.append(w2m(Vector3(CityData.path_x(z), 0, z)))
	draw_polyline(pts, Color("a98a5b"), 5)
	for k in CityData.TYPES:
		var n := CityData.zone(Vector3(CityData.block(k.x, k.y).get_center().x, 0, CityData.block(k.x, k.y).get_center().y)); var p := w2m(Vector3(CityData.block(k.x, k.y).get_center().x, 0, CityData.block(k.x, k.y).get_center().y))
		if CityData.TYPES[k] != "parque": draw_string(h.f_txt, p + Vector2(-60, 4), n, HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color(1, 1, 1, .8))
	draw_string(h.f_txt, w2m(Vector3(48, 0, -735)) + Vector2(-70, 0), "Mirador del Sumidero", HORIZONTAL_ALIGNMENT_CENTER, 140, 13, Color.WHITE)
	for bl in Game.missions.blips(): var p := w2m(bl.p); draw_circle(p, 9, Color(0, 0, 0, .6)); draw_circle(p, 7, bl.c); draw_string(h.f_big, p + Vector2(-8, 5), bl.s, HORIZONTAL_ALIGNMENT_CENTER, 16, 14, Color.BLACK)
	if Game.player: var p := w2m(Game.player.global_position); var d := Vector2(0, -12).rotated(-Game.cam.yaw); draw_colored_polygon(PackedVector2Array([p + d, p + d.rotated(2.5), p + d.rotated(-2.5)]), Color.WHITE)
	draw_string(h.f_txt, Vector2(200, 62), "Toca el mapa para marcar un destino", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, .8))
