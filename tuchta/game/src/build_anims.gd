extends SceneTree
## Herramienta: convierte los clips CC0 de Quaternius UAL en chars/anims.res
## uso: godot --headless --path . -s src/build_anims.gd -- UAL1.glb UAL2.glb
const KEEP := ["A_TPose","Crouch_Fwd_Loop","Crouch_Idle_Loop","Dance_Loop","Death01","Driving_Loop","Fixing_Kneeling","Hit_Chest","Hit_Head",
	"Idle_Loop","Idle_Talking_Loop","Interact","Jog_Fwd_Loop","Jump_Land","Jump_Loop","Jump_Start","Pistol_Idle_Loop","Punch_Cross","Punch_Jab",
	"Push_Loop","Roll","Sitting_Idle_Loop","Sitting_Talking_Loop","Sprint_Loop","Walk_Loop","Walk_Formal_Loop","PickUp_Table",
	"Hit_Knockback","Idle_FoldArms_Loop","Idle_TalkingPhone_Loop","LayToIdle","Melee_Hook","OverhandThrow","Walk_Carry_Loop","Yes"]
func _init():
	var lib := AnimationLibrary.new()
	for path in OS.get_cmdline_user_args():
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		doc.append_from_file(path, st)
		var root := doc.generate_scene(st)
		var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
		for n in ap.get_animation_list():
			var s := String(n)
			if s not in KEEP or lib.has_animation(s): continue
			var a: Animation = ap.get_animation(n)
			var o := Animation.new()
			o.length = a.length
			o.loop_mode = Animation.LOOP_LINEAR if s.ends_with("_Loop") else Animation.LOOP_NONE
			for t in a.get_track_count():
				var bone := String(a.track_get_path(t).get_concatenated_subnames())
				var ty := a.track_get_type(t)
				if ty == Animation.TYPE_SCALE_3D: continue
				if ty == Animation.TYPE_POSITION_3D and bone != "pelvis": continue
				var k := o.add_track(ty)
				o.track_set_path(k, NodePath("Skeleton3D:" + bone))
				for i in a.track_get_key_count(t):
					o.track_insert_key(k, a.track_get_key_time(t, i), a.track_get_key_value(t, i))
			o.optimize(0.02, 0.01, 3)
			lib.add_animation(s, o)
			print(s, " ", snappedf(o.length, .01), " pistas ", o.get_track_count())
		root.free()
	print(ResourceSaver.save(lib, "res://chars/anims.res", ResourceSaver.FLAG_COMPRESS))
	quit()
