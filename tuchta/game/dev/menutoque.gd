extends Node
## Pulsa "Partida nueva" con un toque real y espera a que empiece la mision 1.
func sec(s):
	for i in int(s * 60): await get_tree().process_frame
func touch(p: Vector2, d: bool): var e := InputEventScreenTouch.new(); e.index = 0; e.position = get_window().get_final_transform() * p; e.pressed = d; Input.parse_input_event(e)
func find(n: Node, t: String) -> Button:
	for b in n.find_children("*", "Button", true, false): if b.text.begins_with(t) and b.is_visible_in_tree(): return b
	return null
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS; Game.wipe(); add_child(load("res://main.tscn").instantiate())
	for w in [.3, .6]:
		await sec(1); var b := find(Game.hud, "Partida nueva")
		if b == null: break
		var p := b.get_global_rect().get_center(); print("MENU boton en ", p); touch(p, true); await sec(w / 3); touch(p, false)
		var t := 0.0
		while t < 20 and !(Game.started and Game.missions.active == "m1"): await sec(.25); t += .25
		print("MENU toque -> iniciado=", Game.started, " mision=", Game.missions.active, " a los ", t, " s"); if Game.started: break
	Game.wipe(); get_tree().quit()
