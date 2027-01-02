class_name ArmIK extends SkeletonModifier3D
## IK procedural: torso sigue la mira, ambas manos sujetan el arma, volante, postura de cobertura y 1a persona.
var rig: Rig
var w := {}                 # datos del arma activa (Weapons.T)
var aim := 0.0              # 0 = porte bajo, 1 = apuntando
var aim_t := 0.0
var pitch := 0.0            # radianes, + arriba
var yaw := 0.0              # respecto al frente del cuerpo, + izquierda
var lean := 0.0             # inclinacion lateral (cobertura), + izquierda
var bow := 0.0              # agacharse hacia delante extra
var recoil := 0.0
var reload := -1.0          # 0..1 mientras recarga
var fp := false
var ads := 0.0
var wheel: Node3D           # volante: manos en el aro
var wheel_r := .17
var bars := false           # manubrio de moto
var busy := 0.0             # >0: la animacion manda (golpes, rodar)
var hide_head := false
var sway := 0.0
var B := {}
var rest_f := {}
var eye := Transform3D()    # ojos en espacio del esqueleto

func setup():
	var sk := rig.skel
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r"]:
		B[n] = sk.find_bone(n)
	# dedos cerrados: se toman del clip de pistola
	var a: Animation = Rig.lib.get_animation("Pistol_Idle_Loop")
	for t in a.get_track_count():
		var bn := String(a.track_get_path(t).get_concatenated_subnames())
		for f in ["thumb", "index", "middle", "ring", "pinky"]:
			if bn.begins_with(f):
				rest_f[sk.find_bone(bn)] = a.track_get_key_value(t, 0)
				break

func _rot(sk: Skeleton3D, b: int, r: Basis):
	var p := sk.get_bone_global_pose(b)
	p.basis = r * p.basis
	sk.set_bone_global_pose(b, p)

func _process_modification_with_delta(dt: float):
	var sk := get_skeleton()
	if sk == null or B.is_empty(): return
	aim = move_toward(aim, aim_t, dt * 7.0)
	recoil = lerpf(recoil, 0.0, minf(1, dt * 11.0))
	busy = maxf(0, busy - dt)
	sway += dt
	var armed := !w.is_empty()
	var bw := 1.0 if busy <= 0 else 0.0
	# --- torso: reparte cabeceo, giro e inclinacion
	var pt := pitch * (aim if !fp else 1.0) * .30 * bw
	var yw := yaw * (aim if !fp else 1.0) * .33 * bw
	if absf(pt) + absf(yw) + absf(lean) + absf(bow) > .004:
		for n in ["spine_01", "spine_02", "spine_03"]:
			_rot(sk, B[n], Basis(Vector3.UP, yw) * Basis(Vector3.BACK, -lean * .33) * Basis(Vector3.RIGHT, -pt + bow * .33))
	var neck := sk.get_bone_global_pose(B["neck_01"])
	var head := sk.get_bone_global_pose(B["Head"])
	if aim > .05 or fp:
		var dd := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch * .8)
		head.basis = head.basis.slerp(dd, .8 * maxf(aim, 1.0 if fp else 0.0) * bw).orthonormalized()
		sk.set_bone_global_pose(B["Head"], head)
	eye = Transform3D(Basis(), head.origin + Vector3(0, .105, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, .10))
	if hide_head:
		sk.set_bone_pose_scale(B["Head"], Vector3.ONE * .001)
	else:
		sk.set_bone_pose_scale(B["Head"], Vector3.ONE)
	if wheel and is_instance_valid(wheel):
		_hands_wheel(sk)
		return
	if !armed: return
	# --- pose del arma
	var D := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)      # +Z = direccion de mira
	var k := recoil
	var long: bool = w.hold == "long"
	var wt: Transform3D
	if fp:
		var hip := Vector3(-.15, -.19, .30 if long else .42)
		var sight := Vector3(0, -float(w.sight) - .012, .16 if long else .40)
		var off := hip.lerp(sight, ads)
		off += Vector3(sin(sway * 1.3) * .003, sin(sway * 2.1) * .004, 0) * (1.0 - ads * .7)
		var bs := D * Basis(Vector3.RIGHT, -k * .10) * Basis(Vector3.UP, PI)
		var ref := Vector3(0, 0, 0) if !long else Vector3(0, 0, w.stock.z)
		wt = Transform3D(bs, eye.origin + D * (off + Vector3(0, k * .012, -k * .05)) - bs * ref)
		if long: wt.origin += D * Vector3(0, 0, .02)
	else:
		var sh := sk.get_bone_global_pose(B["upperarm_r"]).origin
		if long:
			var low := Basis(Vector3.UP, yaw * aim) * Basis(Vector3.UP, .75) * Basis(Vector3.RIGHT, .62)
			var dq := low.slerp(D, _ease(aim))
			var stock := (sh + Vector3(.05, -.16, .07)).lerp(sh + D * Vector3(.05, .05, .125), _ease(aim))
			var bs := dq * Basis(Vector3.RIGHT, -k * .09) * Basis(Vector3.UP, PI)
			wt = Transform3D(bs, stock - bs * (w.stock as Vector3) - dq * Vector3(0, 0, k * .055))
		else:
			var c := neck.origin + D * Vector3(-.045, .045, .50)
			var bs := D * Basis(Vector3.RIGHT, -k * .28) * Basis(Vector3.UP, PI)
			wt = Transform3D(bs, c - D * Vector3(0, 0, k * .05))
	if reload >= 0.0: # inclina el arma al recargar
		var r := sin(clampf(reload, 0, 1) * PI)
		wt = Transform3D(wt.basis * Basis(Vector3.FORWARD, .35 * r) * Basis(Vector3.RIGHT, .25 * r), wt.origin - Vector3(0, .05 * r, 0))
	# --- mano derecha
	var iw := bw * (1.0 if (long or fp) else _ease(aim))
	if reload >= 0 and !long: iw = bw
	var rb := Basis(-wt.basis.x, Vector3.ZERO, Vector3.ZERO)
	var fy := -wt.basis.z; var fz := wt.basis.y
	rb = Basis(fy.cross(fz), fy, fz)
	var rp := wt * (w.grip as Vector3) - rb.y * .088 + rb.x * .030
	if iw > .01:
		_solve(sk, "r", Transform3D(rb, rp), Vector3(-.55, -1, -.25), iw)
	# el arma cuelga de la mano final para que nunca se separe
	var hp := sk.get_bone_global_pose(B["hand_r"])
	var gb := Basis(hp.basis.x, hp.basis.z, -hp.basis.y)
	gb = Basis(gb.x.normalized(), gb.y.normalized(), gb.z.normalized())
	var gt := Transform3D(gb, Vector3.ZERO)
	gt.origin = hp.origin + hp.basis.y.normalized() * .088 - hp.basis.x.normalized() * .030 - gb * (w.grip as Vector3)
	rig.gun.transform = gt
	# --- mano izquierda
	if long or iw > .3:
		var lb: Basis
		if long:
			var ly := (-gt.basis.z * .62 + gt.basis.x * .78).normalized()
			lb = Basis(gt.basis.y, ly, gt.basis.y.cross(ly))
		else:
			lb = Basis(gt.basis.x, -gt.basis.z, gt.basis.x.cross(-gt.basis.z))
		var tp := gt * (w.fore as Vector3)
		if reload >= 0.0:
			var m := clampf(sin(reload * PI * 2.0 - PI / 2) * .5 + .5, 0, 1)
			tp = tp.lerp(sk.get_bone_global_pose(B["pelvis"]).origin + Vector3(.16, .08, .16), m)
		tp += -lb.y * .075 - lb.x * (.035 if long else .045)
		_solve(sk, "l", Transform3D(lb.orthonormalized(), tp), Vector3(.6, -1, -.1), bw if long else iw)
	if bw > 0:
		for b in rest_f: sk.set_bone_pose_rotation(b, rest_f[b])

func _ease(x: float) -> float: return x * x * (3 - 2 * x)

func _hands_wheel(sk: Skeleton3D):
	var inv := sk.global_transform.affine_inverse()
	var t := inv * wheel.global_transform
	var ax := t.basis.y.normalized()
	var up := (Vector3.UP - ax * ax.dot(Vector3.UP)).normalized()
	var rt := Vector3.LEFT
	if !bars:
		# los agarres giran con el volante
		rt = (t.basis.x * -1.0).normalized()
		if rt.dot(Vector3.LEFT) < 0: rt = -rt
	up = ax.cross(rt).normalized()
	if up.y < 0: up = -up
	for s in ["r", "l"]:
		var sg := 1.0 if s == "r" else -1.0
		var p := t.origin + (rt * sg * .96 + up * .25) * wheel_r
		var fy := Vector3(0, -.10, 1).normalized()
		var x := (Vector3(-sg, .35, 0)).normalized() if !bars else Vector3(-sg * .2, 1, 0).normalized()
		if s == "l": x = -x if bars else Vector3(-1, -.35, 0).normalized()
		var z := x.cross(fy).normalized()
		var bb := Basis(x, fy, z).orthonormalized()
		_solve(sk, s, Transform3D(bb, p - fy * .085), Vector3(-sg * .7, -1, -.2), 1.0)
	for b in rest_f: sk.set_bone_pose_rotation(b, rest_f[b])

## IK de dos huesos. El eje Y de cada hueso recorre el brazo.
func _solve(sk: Skeleton3D, s: String, target: Transform3D, pole: Vector3, wgt: float):
	var iu: int = B["upperarm_" + s]; var il: int = B["lowerarm_" + s]; var ih: int = B["hand_" + s]
	var U := sk.get_bone_global_pose(iu); var L := sk.get_bone_global_pose(il); var H := sk.get_bone_global_pose(ih)
	if wgt < 1.0:
		target = Transform3D(H.basis.orthonormalized().slerp(target.basis.orthonormalized(), wgt), H.origin.lerp(target.origin, wgt))
	var a := U.origin.distance_to(L.origin); var b := L.origin.distance_to(H.origin)
	var v := target.origin - U.origin
	var d := clampf(v.length(), .12, (a + b) * .998)
	var n := v.normalized()
	var pn := (pole - n * pole.dot(n)).normalized()
	var ca := clampf((a * a + d * d - b * b) / (2 * a * d), -1, 1)
	var el := U.origin + n * a * ca + pn * a * sqrt(1 - ca * ca)
	var we := U.origin + n * d
	var q1 := _arc(U.basis.y, el - U.origin)
	U.basis = Basis(q1) * U.basis
	sk.set_bone_global_pose(iu, U)
	L = sk.get_bone_global_pose(il)
	L.basis = Basis(_arc(L.basis.y, we - el)) * L.basis
	# reparte la torsion de la mano al antebrazo
	var ly := L.basis.y.normalized()
	var z0 := L.basis.z - ly * L.basis.z.dot(ly); var z1 := target.basis.z - ly * target.basis.z.dot(ly)
	if z0.length() > .01 and z1.length() > .2:
		L.basis = Basis(ly, clampf(z0.normalized().signed_angle_to(z1.normalized(), ly), -2.2, 2.2) * .55) * L.basis
	L.origin = el
	sk.set_bone_global_pose(il, L)
	sk.set_bone_global_pose(ih, Transform3D(target.basis.orthonormalized(), we))

func _arc(a: Vector3, b: Vector3) -> Quaternion:
	a = a.normalized(); b = b.normalized()
	if a.dot(b) < -.9999: return Quaternion(Vector3.UP, PI)
	return Quaternion(a, b)
