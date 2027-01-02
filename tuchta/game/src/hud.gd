class_name Hud extends CanvasLayer
## Interfaz: controles tactiles, minimapa, estado, subtitulos, menus y tiendas.
var pad: Pad
var ui: Control            # menus
var fader: ColorRect
var f_big: Font
var f_txt: Font
var mode := "menu"         # menu, play, pause, shop, cine
var theme: Theme
const ORO := Color("f2b632")
const TINTA := Color(.05, .055, .07, .88)

func _ready():
	Game.hud = self; layer = 10; process_mode = Node.PROCESS_MODE_ALWAYS
	f_big = load("res://ui/fonts/BebasNeue.ttf"); f_txt = load("res://ui/fonts/Rubik.ttf")
	theme = _theme()
	pad = Pad.new(); pad.h = self; pad.set_anchors_preset(Control.PRESET_FULL_RECT); pad.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(pad)
	ui = Control.new(); ui.theme = theme; ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(ui)
	fader = ColorRect.new(); fader.color = Color(0, 0, 0, 1); fader.set_anchors_preset(Control.PRESET_FULL_RECT); fader.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(fader)
	Game.toast.connect(pad.add_toast)
	loading(true)

func _box(c: Color, r := 6, bl := 0, bc := Color.WHITE) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.content_margin_left = 18; s.content_margin_right = 18; s.content_margin_top = 9; s.content_margin_bottom = 9
	s.border_width_left = bl; s.border_color = bc; return s
func _theme() -> Theme:
	var t := Theme.new(); t.default_font = f_txt; t.default_font_size = 20
	t.set_stylebox("normal", "Button", _box(Color(1, 1, 1, .07))); t.set_stylebox("hover", "Button", _box(Color(1, 1, 1, .13), 6, 4, ORO)); t.set_stylebox("pressed", "Button", _box(Color(ORO, .35), 6, 4, ORO)); t.set_stylebox("focus", "Button", StyleBoxEmpty.new()); t.set_stylebox("disabled", "Button", _box(Color(1, 1, 1, .03)))
	t.set_color("font_color", "Button", Color(.95, .94, .9)); t.set_color("font_disabled_color", "Button", Color(1, 1, 1, .3))
	t.set_stylebox("panel", "PanelContainer", _box(TINTA, 10))
	t.set_constant("separation", "VBoxContainer", 8); t.set_constant("separation", "HBoxContainer", 10)
	var g := _box(Color(1, 1, 1, .15), 4); g.content_margin_top = 4; g.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", g); var a := _box(ORO, 4); a.content_margin_top = 4; a.content_margin_bottom = 4; t.set_stylebox("grabber_area", "HSlider", a); t.set_stylebox("grabber_area_highlight", "HSlider", a)
	return t
func label(t: String, sz := 20, c := Color(.95, .94, .9), f: Font = null) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", c); if f: l.add_theme_font_override("font", f)
	return l
func button(t: String, cb: Callable, sz := 22) -> Button:
	var b := Button.new(); b.text = t; b.add_theme_font_size_override("font_size", sz); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(0, 50)
	b.pressed.connect(func():
		Sfx.play("clic_ui", -8)
		cb.call())
	return b
func clear_ui():
	for c in ui.get_children(): c.queue_free()
func play_mode():
	mode = "play"; clear_ui(); get_tree().paused = false; Ctl.clear()
	if !DisplayServer.is_touchscreen_available() and !Ctl.bot: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _menu_mode(m: String, pause := true):
	mode = m; clear_ui(); get_tree().paused = pause; Ctl.clear(); pad.release_all(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func loading(on: bool):
	fader.color.a = 1.0 if on else fader.color.a
	for c in fader.get_children(): c.queue_free()
	if on:
		var t := TextureRect.new(); t.texture = load("res://ui/splash.png"); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; t.set_anchors_preset(Control.PRESET_FULL_RECT); fader.add_child(t)
		var l := label("Cargando la ciudad…", 20, Color(1, 1, 1, .8), f_txt); l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); l.position += Vector2(40, -50); fader.add_child(l)
	else: fade_to(0, .8)
func fade_to(a: float, d: float):
	var tw := create_tween(); tw.tween_property(fader, "color:a", a, d); await tw.finished

## ---------- MENUS ----------
func _column(title: String, sub := "", w := 430.0) -> VBoxContainer:
	var bg := ColorRect.new(); bg.color = Color(.03, .035, .05, .55); bg.set_anchors_preset(Control.PRESET_FULL_RECT); ui.add_child(bg)
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", _box(Color(.04, .045, .06, .90), 0)); p.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); p.offset_right = w + 90; ui.add_child(p)
	var m := MarginContainer.new(); for k in [["margin_left", 52], ["margin_right", 22], ["margin_top", 26], ["margin_bottom", 20]]: m.add_theme_constant_override(k[0], k[1])
	p.add_child(m)
	var o := VBoxContainer.new(); m.add_child(o)
	o.add_child(label(title, 52, ORO, f_big))
	if sub != "": var s := label(sub, 17, Color(1, 1, 1, .65)); s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; o.add_child(s)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; o.add_child(sc)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(v); return v
func main_menu():
	_menu_mode("menu", false)
	loading(false)
	var bg := ColorRect.new(); bg.color = Color(.03, .035, .05, .9); bg.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); bg.offset_right = 470; ui.add_child(bg)
	var m := MarginContainer.new(); m.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); m.offset_right = 450; m.add_theme_constant_override("margin_left", 56); m.add_theme_constant_override("margin_top", 54); ui.add_child(m)
	var v := VBoxContainer.new(); m.add_child(v)
	v.add_child(label("TUCHTA", 118, ORO, f_big)); var s := label("CARTEL DE CHIAPAS", 37, Color(.95, .94, .9), f_big); v.add_child(s)
	var g := Control.new(); g.custom_minimum_size.y = 34; v.add_child(g)
	if Game.has_save(): v.add_child(button("Continuar", func(): Game.main.start()))
	v.add_child(button("Partida nueva", _new_game))
	v.add_child(button("Ajustes", func(): settings(main_menu)))
	v.add_child(button("Créditos", func(): credits()))
	var w := label("Historia y personajes ficticios. Contiene violencia.", 15, Color(1, 1, 1, .5)); v.add_child(w)
func _new_game():
	if Game.has_save(): confirm("Se borrará tu progreso. ¿Empezar de cero?", _wipe_start, main_menu)
	else: Game.main.start()
func _wipe_start(): Game.wipe(); Game.main.start()
func confirm(t: String, yes: Callable, no: Callable):
	clear_ui(); var v := _column("¿Seguro?", t); v.add_child(button("Sí", yes)); v.add_child(button("No", no))
func back():
	if mode == "play": open_pause()
	elif mode in ["pause", "shop"]: play_mode()
func open_pause():
	if mode != "play" or Game.main.busy: return
	_menu_mode("pause")
	var v := _column("Pausa", "%s · Misiones %d/%d · $%d" % [CityData.zone(Game.player.global_position), Game.data.mission, Missions.TOTAL, Game.data.money])
	v.add_child(button("Seguir jugando", play_mode))
	v.add_child(button("Mapa", func(): open_map()))
	if Game.missions.active != "": v.add_child(button("Dejar misión y pasear (modo libre)", func(): play_mode(); Game.missions.abandon()))
	elif Game.data.mission < Missions.TOTAL:
		v.add_child(button("Jugar misión %d: %s" % [Game.data.mission + 1, Missions.TITLES[Game.data.mission]], func(): play_mode(); Game.missions.play_next()))
		if !Game.data.get("libre", false): v.add_child(button("Modo libre (sin misiones)", func(): Game.data.libre = true; play_mode()))
	v.add_child(button("Ajustes", func(): settings(func(): mode = "play"; open_pause())))
	v.add_child(button("Guardar", func(): Game.player.store_state(); Game.save_game(); Game.say("Partida guardada"); play_mode()))
	v.add_child(button("Cómo se juega", func(): help()))
	v.add_child(button("Guardar y salir", func(): Game.player.store_state(); Game.save_game(); get_tree().quit()))
func help():
	clear_ui(); var v := _column("Cómo se juega", "", 720)
	for t in ["Misiones: empiezan solas. Lee el recuadro de arriba: te dice a dónde ir (luz amarilla) o a quién eliminar (flechas rojas). Si pierdes, reintentas ahí mismo.", "Palanca izquierda: caminar; empuja a fondo para trotar y usa el botón de correr para el sprint. En un vehículo gira el volante.",
		"Desliza en la mitad derecha para mover la cámara. El botón de cámara alterna primera y tercera persona.",
		"CUBRIRSE: acércate a un muro, barda, auto o caja. Muévete de lado pegado a la superficie. Mantén la mira para asomarte y dispara; suéltala para volver a esconderte. Sin apuntar, el disparo es a ciegas.",
		"Con la cámara apuntando a otra cobertura, toca CUBRIRSE para correr hacia ella. Salta para cruzar un obstáculo bajo. En el borde, sigue empujando para rodear la esquina.",
		"Policía: las estrellas suben con cada delito que alguien ve. Aléjate de la última posición conocida y evita que te vean para perderlos.",
		"Tiendas: marcadores del mapa. Ropa, armas, taller y clínica. Con poca vida busca un botiquín.",
		"Teclado: WASD, ratón, E subir/usar, Q cubrirse, C agacharse, R recargar, Tab arma, V cámara, Espacio saltar o freno de mano."]:
		var l := label("•  " + t, 18); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	v.add_child(button("Volver", func(): mode = "play"; open_pause()))
func credits():
	clear_ui(); var v := _column("Créditos", "", 760)
	for t in ["Juego original. No usa contenido de ninguna otra franquicia. Las marcas, personajes y organizaciones son ficticios.", "Motor: Godot Engine 4.6 (MIT). Física: Jolt Physics (MIT).", "Cuerpos base: datos MakeHuman / MPFB2 (CC0). Animaciones: Universal Animation Library de Quaternius (CC0).", "Materiales y objetos de calle: Poly Haven (CC0).", "Tipografías: Bebas Neue, Rubik, Lobster, Pacifico, Alfa Slab One (OFL).", "Ciudad, vehículos, armas modeladas, efectos, música y sonidos: creados por código para este juego. Voces: síntesis de voz por IA."]:
		var l := label(t, 18); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	v.add_child(button("Volver", main_menu))
func settings(ret: Callable):
	clear_ui(); var v := _column("Ajustes", "", 560)
	_slider(v, "Sensibilidad de cámara", "sens", .3, 2.5); _slider(v, "Sensibilidad al apuntar", "aim_sens", .2, 1.5); _slider(v, "Tamaño de controles", "hud", .75, 1.35)
	_opt(v, "Calidad", "q", ["Baja", "Media", "Alta"], [0, 1, 2]); _opt(v, "Cuadros por segundo", "fps60", ["30", "60"], [false, true]); _opt(v, "Resolución 3D", "scale", ["Automática", "50 %", "70 %", "85 %", "100 %"], [0.0, .5, .7, .85, 1.0])
	_opt(v, "Ayuda de puntería", "assist", ["Sí", "No"], [true, false]); _opt(v, "Apuntar", "aimtog", ["Alternar", "Mantener"], [true, false]); _opt(v, "Invertir eje vertical", "inv", ["No", "Sí"], [false, true]); _opt(v, "Dirección del vehículo", "arrows", ["Palanca", "Flechas"], [false, true])
	_slider(v, "Volumen general", "vol", 0, 1); _slider(v, "Música", "music", 0, 1)
	v.add_child(button("Volver", func(): _apply(); ret.call()))
func _apply():
	Game.store_cfg(); Game.apply_engine()
	if Game.world: Game.world.apply_quality()
func _slider(v: Node, t: String, k: String, a: float, b: float):
	var h := HBoxContainer.new(); v.add_child(h); var l := label(t, 18); l.custom_minimum_size.x = 250; h.add_child(l)
	var s := HSlider.new(); s.min_value = a; s.max_value = b; s.step = .05; s.value = Game.cfg[k]; s.custom_minimum_size = Vector2(230, 44); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(s)
	var n := label("%d%%" % int(Game.cfg[k] * 100), 18); h.add_child(n)
	s.value_changed.connect(func(x): Game.cfg[k] = x; n.text = "%d%%" % int(x * 100); Game.apply_engine())
func _opt(v: Node, t: String, k: String, names: Array, vals: Array):
	var h := HBoxContainer.new(); v.add_child(h); var l := label(t, 18); l.custom_minimum_size.x = 250; h.add_child(l)
	var b := Button.new(); b.custom_minimum_size = Vector2(200, 46); h.add_child(b); b.text = names[maxi(0, vals.find(Game.cfg[k]))]
	b.pressed.connect(func(): var i := (maxi(0, vals.find(Game.cfg[k])) + 1) % vals.size(); Game.cfg[k] = vals[i]; b.text = names[i]; Sfx.play("clic_ui", -8); Game.apply_engine())
func open_map():
	clear_ui(); var m := MapView.new(); m.h = self; m.set_anchors_preset(Control.PRESET_FULL_RECT); ui.add_child(m)
	var b := button("Volver", func(): mode = "play"; open_pause()); b.position = Vector2(40, 30); b.custom_minimum_size.x = 130; ui.add_child(b)

## ---------- TIENDAS ----------
func shop(kind: String):
	if mode != "play": return
	_menu_mode("shop"); var P: Player = Game.player
	match kind:
		"armeria":
			var v := _column("Armería La Ceiba", "Tienes $%d" % Game.data.money, 560)
			for w in Weapons.ORDER:
				if w == "punos": continue
				var W: Dictionary = Weapons.T[w]; var has: bool = P.mag.has(w); var pr: int = W.ammo if has else W.price
				var b := button(("%s · %d balas — $%d" % [W.name, W.pack, pr]) if has else ("%s — $%d" % [W.name, pr]), func(): _buy(pr, func(): P.give(w, W.pack), "armeria"), 20)
				b.disabled = Game.data.money < pr; v.add_child(b)
			var c := button("Chaleco antibalas — $500", func(): _buy(500, func(): P.armor = 100, "armeria"), 20); c.disabled = Game.data.money < 500 or P.armor > 95; v.add_child(c)
			v.add_child(button("Salir", play_mode))
		"ropa":
			var v := _column("Ropa Chelita", "Tienes $%d. Cambiarte de ropa también baja una estrella de búsqueda." % Game.data.money, 480)
			var N := [["Playera blanca y mezclilla", 0], ["Camisa negra", 250], ["Sudadera urbana", 400], ["Playera verde y gorra roja", 450], ["Guayabera", 700], ["Chamarra de cuero", 1500], ["Traje del jefe", 4000]]
			for i in N.size():
				var has: bool = i in Game.data.outfits; var pr: int = 0 if has else N[i][1]
				var b := button(N[i][0] + (" — puesta" if Game.data.outfit == i else (" — ponérsela" if has else " — $%d" % pr)), func(): _buy(pr, _wear.bind(i), "ropa"), 20)
				b.disabled = Game.data.money < pr or Game.data.outfit == i; v.add_child(b)
			v.add_child(button("Salir", play_mode))
		"taller":
			var v := _column("Taller El Güero", "Tienes $%d" % Game.data.money, 480); var car: Vehicle = P.vehicle
			if car == null: v.add_child(label("Trae un vehículo para repararlo o pintarlo.", 18))
			else:
				var b := button("Reparar — $150", func(): _buy(150, func(): car.repair(); car.set_color(car.col_hex), "taller"), 20); b.disabled = Game.data.money < 150; v.add_child(b)
				for c in [["Rojo tianguis", "b3201f"], ["Azul talavera", "1b4fa0"], ["Verde selva", "1f6b45"], ["Ámbar", "d98a12"], ["Negro", "15171a"], ["Blanco", "f1f3f5"]]:
					var q := button("Pintar: %s — $200" % c[0], func(): _buy(200, _paint.bind(car, c[1]), "taller"), 20); q.disabled = Game.data.money < 200; v.add_child(q)
			v.add_child(button("Salir", play_mode))
		"clinica":
			var v := _column("Clínica Santa Rosa", "Tienes $%d" % Game.data.money, 420); var b := button("Curación completa — $80", func(): _buy(80, func(): P.hp = 100, "clinica"), 20); b.disabled = Game.data.money < 80 or P.hp > 99; v.add_child(b); v.add_child(button("Salir", play_mode))
		"casa":
			var v := _column("Casa de Tacho", "Descansar guarda la partida y te cura.", 420)
			for q in [["Dormir hasta la mañana", 8.0], ["Siesta hasta la tarde", 16.5], ["Salir de noche", 21.0]]: v.add_child(button(q[0], func(): Game.world.hour = q[1]; Game.world.sky_t = 0; P.hp = 100; P.store_state(); Game.save_game(); play_mode(); Game.say("Partida guardada")))
			v.add_child(button("Salir", play_mode))
func _wear(i: int):
	if i not in Game.data.outfits: Game.data.outfits.append(i)
	Game.player.set_outfit(i)
	if Game.police.stars > 0 and !Game.police.visible_: Game.police.stars -= 1; Game.police.heat *= .5
func _paint(car: Vehicle, c: String):
	car.repair(); car.set_color(c)
	if Game.police.stars > 0 and !Game.police.visible_: Game.police.clear()
func _buy(p: int, f: Callable, again: String):
	if Game.data.money < p: return
	if p > 0: Game.money(-p); Sfx.play("caja", -4)
	f.call(); Game.player.store_state(); mode = "play"; shop(again)

func big(t: String, c := ORO, sub := ""): pad.big_t = 3.0; pad.big_s = t; pad.big_c = c; pad.big_sub = sub
func vehicle_name(v: Vehicle): pad.vn = {"sedan": "Norteño", "taxi": "Taxi Conejo", "hatch": "Chapulín", "suv": "Cañón XL", "pickup": "Bronca 4x4", "polpickup": "Patrulla pickup", "patrol": "Patrulla", "sport": "Jaguarundi GT", "combi": "Colectivo Ruta 7", "bus": "Autobús urbano", "truck": "Torton Selva", "vocho": "Vochito", "moto": "Zanate 250"}.get(v.kind, v.kind); pad.vn_t = 3.5
