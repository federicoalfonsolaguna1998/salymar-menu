extends Node
func _ready():
	for f in DirAccess.get_files_at("res://src"):
		if f.ends_with(".gd") and not f.begins_with("build_"): load("res://src/"+f)
	load("res://dev/bot.gd"); get_tree().quit()
