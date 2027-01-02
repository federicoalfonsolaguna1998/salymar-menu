class_name Ctl
## Entrada unificada: tactil (HUD), teclado/raton y robots de prueba escriben aqui.
static var move := Vector2.ZERO      # x derecha, y adelante
static var look := Vector2.ZERO      # pixeles acumulados
static var held := {}                # fire, aim, sprint, gas, brake, hand, horn
static var just := {}
static var steer := 0.0
static var touch_move := Vector2.ZERO
static var touch_steer := 0.0
static var touch_held := {}
static var bot := false

static func tap(n: String) -> bool:
	if just.has(n):
		just.erase(n)
		return true
	return false
static func press(n: String): just[n] = Engine.get_physics_frames()
static func on(n: String) -> bool: return held.get(n, false)

static func poll():
	if bot: return
	var k := Vector2(Input.get_axis("m_left", "m_right"), Input.get_axis("m_down", "m_up"))
	move = (touch_move + k).limit_length(1.0)
	for n in ["fire", "aim", "sprint", "gas", "brake", "hand", "horn"]:
		held[n] = touch_held.get(n, false) or Input.is_action_pressed("k_" + n)
	var s := touch_steer + Input.get_axis("m_left", "m_right")
	steer = clampf(s, -1, 1)
	if absf(k.y) > .1:
		if k.y > 0: held["gas"] = true
		else: held["brake"] = true
	# pulsaciones viejas no consumidas
	var f := Engine.get_physics_frames()
	for n in just.keys():
		if f - just[n] > 12: just.erase(n)

static func setup():
	var K := {"m_left": [KEY_A, KEY_LEFT], "m_right": [KEY_D, KEY_RIGHT], "m_up": [KEY_W, KEY_UP], "m_down": [KEY_S, KEY_DOWN], "k_sprint": [KEY_SHIFT], "k_gas": [], "k_brake": [], "k_hand": [KEY_SPACE], "k_horn": [KEY_H], "k_fire": [], "k_aim": []}
	for n in K:
		if InputMap.has_action(n): continue
		InputMap.add_action(n, .15)
		for c in K[n]:
			var e := InputEventKey.new(); e.physical_keycode = c
			InputMap.action_add_event(n, e)
	var a := InputEventMouseButton.new(); a.button_index = MOUSE_BUTTON_LEFT; InputMap.action_add_event("k_fire", a)
	var b := InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_RIGHT; InputMap.action_add_event("k_aim", b)
static func clear():
	move = Vector2.ZERO; look = Vector2.ZERO; held = {}; just = {}; steer = 0; touch_move = Vector2.ZERO; touch_steer = 0; touch_held = {}
