extends Node
## Recorre el juego real (main.tscn) con toques simulados y captura cada pantalla.
func tick(s): await get_tree().create_timer(s, true, false, true).timeout
var n := 0
func shot(t): 
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/296689775840/scratchpad/me_%d.png" % n); print("captura ", n, " ", t); n += 1
func frames(k): for i in k: await get_tree().process_frame
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_environment("WIPE"): Game.wipe()
	var m = load("res://main.tscn").instantiate(); add_child(m); await frames(25); await shot("menu")
	var H: Hud = Game.hud
	if OS.get_environment("PARTE") == "a":
		for s in ["settings", "help", "credits"]:
			if s == "settings": H.settings(H.main_menu)
			else: H.call(s)
			await frames(6); await shot(s)
		H.main_menu()
	Game.missions.fast = false
	await m.start(); await frames(40); await shot("intro")
	if OS.get_environment("PARTE") == "a": get_tree().quit(); return
	Ctl.press("skip"); await frames(20); Ctl.press("skip"); await frames(30); Game.missions.run += 1; Game.missions._end_scene(); await frames(30); await shot("juego")
	H.open_pause(); await frames(6); await shot("pausa"); H.play_mode(); await frames(5)
	Game.data.money = 20000
	for k in ["armeria", "ropa", "taller", "clinica", "casa"]: H.shop(k); await frames(6); await shot(k); H.play_mode(); await frames(3)
	print("FIN menus"); get_tree().quit()
