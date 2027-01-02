class_name Rig extends Node3D
## Personaje animado: mezcla de clips (UAL, CC0) + IK procedural de brazos y torso.
## El GLB mira a +Z; este nodo gira 180 grados para que el frente sea -Z.
const UPPER := ["spine_01","spine_02","spine_03","neck_01","Head","clavicle_l","upperarm_l","lowerarm_l","hand_l","clavicle_r","upperarm_r","lowerarm_r","hand_r"]
const LOCO := ["Idle_Loop","Walk_Loop","Jog_Fwd_Loop","Sprint_Loop","Crouch_Idle_Loop","Crouch_Fwd_Loop","Jump_Start","Jump_Loop","Jump_Land","Death01","Driving_Loop","Sitting_Idle_Loop","Idle_Talking_Loop","Idle_FoldArms_Loop","Idle_TalkingPhone_Loop","Dance_Loop","Walk_Formal_Loop","Fixing_Kneeling","Pistol_Idle_Loop","Walk_Carry_Loop"]
const ACTS := ["Punch_Cross","Punch_Jab","Melee_Hook","Hit_Chest","Hit_Head","Interact","OverhandThrow","Yes","Roll","Hit_Knockback","PickUp_Table"]
static var lib: AnimationLibrary
static var scenes := {}
var skel: Skeleton3D
var body: MeshInstance3D
var ap: AnimationPlayer
var tree: AnimationTree
var ik: ArmIK
var gun: MeshInstance3D
var cur := ""
var full := false
var char_id := ""

static func make(id: String, armed := false) -> Rig:
	var r := Rig.new()
	r.full = armed
	r.load_char(id)
	return r

func load_char(id: String):
	if lib == null: lib = load("res://chars/anims.res")
	for c in get_children():
		remove_child(c); c.queue_free()
	char_id = id; cur = ""; tree = null; ik = null
	if !scenes.has(id): scenes[id] = load("res://chars/%s.glb" % id)
	var s: Node3D = scenes[id].instantiate()
	s.rotation.y = PI
	add_child(s)
	skel = s.find_children("*", "Skeleton3D", true, false)[0]
	body = skel.find_children("*", "MeshInstance3D", true, false)[0]
	body.extra_cull_margin = .6
	body.lod_bias = Game.q(.35, .6, 1.0)
	ap = AnimationPlayer.new()
	ap.add_animation_library("", lib)
	skel.get_parent().add_child(ap)
	ap.root_node = NodePath("..")
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	if full: _build_tree()
	gun = MeshInstance3D.new()
	gun.visible = false
	skel.add_child(gun)
	if full:
		ik = ArmIK.new()
		ik.rig = self
		skel.add_child(ik)
		ik.setup()

func _build_tree():
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeTransition.new()
	loco.input_count = LOCO.size(); loco.xfade_time = .2
	for i in LOCO.size():
		loco.set_input_name(i, LOCO[i])
		loco.set_input_as_auto_advance(i, false)
	bt.add_node("loco", loco)
	for i in LOCO.size():
		var a := AnimationNodeAnimation.new(); a.animation = LOCO[i]
		bt.add_node("L%d" % i, a)
		bt.connect_node("loco", i, "L%d" % i)
	var ts := AnimationNodeTimeScale.new()
	bt.add_node("ts", ts); bt.connect_node("ts", 0, "loco")
	for sfx in ["", "2"]: # dos selectores: torso y cuerpo entero
		var sel := AnimationNodeTransition.new()
		sel.input_count = ACTS.size(); sel.xfade_time = 0
		for i in ACTS.size(): sel.set_input_name(i, ACTS[i])
		bt.add_node("sel" + sfx, sel)
		for i in ACTS.size():
			var a := AnimationNodeAnimation.new(); a.animation = ACTS[i]
			bt.add_node("A%s_%d" % [sfx, i], a)
			bt.connect_node("sel" + sfx, i, "A%s_%d" % [sfx, i])
		var ats := AnimationNodeTimeScale.new()
		bt.add_node("ats" + sfx, ats); bt.connect_node("ats" + sfx, 0, "sel" + sfx)
	var up := AnimationNodeOneShot.new()
	up.filter_enabled = true; up.fadein_time = .08; up.fadeout_time = .16
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i); var j := i; var ok := false
		while j >= 0:
			if skel.get_bone_name(j) == "spine_01": ok = true
			j = skel.get_bone_parent(j)
		if ok: up.set_filter_path(NodePath("Skeleton3D:" + n), true)
	bt.add_node("up", up); bt.connect_node("up", 0, "ts"); bt.connect_node("up", 1, "ats")
	var fl := AnimationNodeOneShot.new()
	fl.fadein_time = .08; fl.fadeout_time = .2
	bt.add_node("fl", fl); bt.connect_node("fl", 0, "up"); bt.connect_node("fl", 1, "ats2")
	bt.connect_node("output", 0, "fl")
	tree = AnimationTree.new()
	tree.tree_root = bt
	skel.get_parent().add_child(tree)
	tree.root_node = NodePath("..")
	tree.anim_player = tree.get_path_to(ap)
	tree.active = true

## Clip base (bucle). spd = velocidad de reproduccion
func play(n: String, spd := 1.0, fade := .2):
	if tree:
		if cur != n:
			tree["parameters/loco/transition_request"] = n
		tree["parameters/ts/scale"] = spd
	else:
		if cur != n: ap.play(n, fade)
		ap.speed_scale = spd
	cur = n

func act(n: String, whole := false, spd := 1.0):
	if !tree:
		ap.play(n, .1); ap.speed_scale = spd; cur = n
		return
	var k := "2" if whole else ""
	tree["parameters/sel%s/transition_request" % k] = n
	tree["parameters/ats%s/scale" % k] = spd
	tree["parameters/%s/request" % ("fl" if whole else "up")] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE

func abort_act():
	if tree:
		tree["parameters/fl/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT
		tree["parameters/up/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT

func set_gun(id: String):
	if id == "" or id == "punos" or !Weapons.T.has(id):
		gun.visible = false
		if ik: ik.w = {}
	else:
		gun.mesh = Weapons.mesh(id); gun.visible = true
		if ik: ik.w = Weapons.T[id]

func muzzle() -> Vector3:
	if ik and !ik.w.is_empty(): return gun.global_transform * (ik.w.muzzle as Vector3)
	return global_position + Vector3(0, 1.4, 0) - global_basis.z * .6

func bone_pos(n: String) -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(skel.find_bone(n)).origin

## Coloca un rig sentado en el vehiculo. El clip Driving tiene la pelvis a PELV del origen.
const PELV := Vector3(0, .50, .31)
static func sit(r: Rig, v: Vehicle, pass_ := false):
	var p := v.seat_pos()
	if pass_: p.x = -p.x
	r.rotation = Vector3.ZERO
	r.position = p - PELV
	r.play("Driving_Loop", 1, 0.0)
	if r.ik:
		r.ik.wheel = v.steerw if !pass_ else null
		r.ik.bars = v.kind == "moto"
		r.ik.wheel_r = .34 if v.kind == "moto" else (.23 if v.kind in ["bus", "truck", "combi"] else .175)
	r.reset_physics_interpolation()
