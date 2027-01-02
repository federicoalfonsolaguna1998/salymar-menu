class_name Weapons
## Tabla de armas (nombres ficticios) y mallas preparadas.
## Puntos en el espacio del arma: cañón hacia -Z, +Y arriba.
const ORDER := ["punos", "pistola", "sub", "escopeta", "rifle", "largo"]
const T := {
	"punos": {"name": "Puños", "dmg": 16.0, "rate": .55, "mag": 0, "range": 1.7, "spread": 0.0, "recoil": 0.0, "auto": false, "hold": "none", "price": 0},
	"pistola": {"name": "Pistola Jaguar 9", "mesh": "service_pistol", "dmg": 24.0, "rate": .17, "mag": 14, "range": 90.0, "spread": .010, "recoil": .55, "auto": false, "hold": "pistol", "reload": 1.5, "price": 600, "ammo": 60, "pack": 42,
		"grip": Vector3(0, .015, .0), "fore": Vector3(0, .0, -.02), "muzzle": Vector3(0, .066, -.18), "stock": Vector3(0, .06, .02), "sight": .085, "snd": "pistola", "noise": 55.0},
	"sub": {"name": "Subfusil Zanate", "mesh": "smg", "dmg": 17.0, "rate": .075, "mag": 32, "range": 75.0, "spread": .020, "recoil": .34, "auto": true, "hold": "long", "reload": 1.9, "price": 1800, "ammo": 110, "pack": 96,
		"grip": Vector3(0, -.035, .0), "fore": Vector3(0, -.01, -.16), "muzzle": Vector3(0, .052, -.28), "stock": Vector3(0, .04, .2), "sight": .095, "snd": "sub", "noise": 60.0},
	"escopeta": {"name": "Escopeta Selva 12", "mesh": "shotgun", "dmg": 13.0, "pellets": 8, "rate": .85, "mag": 7, "range": 32.0, "spread": .050, "recoil": 1.5, "auto": false, "hold": "long", "reload": 2.6, "price": 2400, "ammo": 160, "pack": 21,
		"grip": Vector3(0, .0, .03), "fore": Vector3(0, .03, -.34), "muzzle": Vector3(0, .062, -.67), "stock": Vector3(0, -.01, .33), "sight": .09, "snd": "escopeta", "noise": 80.0},
	"rifle": {"name": "Rifle Ceiba", "mesh": "ak", "dmg": 29.0, "rate": .105, "mag": 30, "range": 160.0, "spread": .012, "recoil": .6, "auto": true, "hold": "long", "reload": 2.2, "price": 5200, "ammo": 240, "pack": 90,
		"grip": Vector3(0, -.03, .013), "fore": Vector3(0, .045, -.34), "muzzle": Vector3(0, .062, -.61), "stock": Vector3(0, .02, .33), "sight": .11, "snd": "rifle", "noise": 90.0},
	"largo": {"name": "Rifle Sumidero", "mesh": "bolt_action_rifle_7_62", "dmg": 120.0, "rate": 1.25, "mag": 5, "range": 420.0, "spread": .001, "recoil": 2.0, "auto": false, "hold": "long", "reload": 2.8, "price": 7800, "ammo": 300, "pack": 20, "zoom": 20.0,
		"grip": Vector3(0, .0, .35), "fore": Vector3(0, .02, .02), "muzzle": Vector3(0, .056, -.6), "stock": Vector3(0, -.01, .62), "sight": .105, "snd": "largo", "noise": 130.0},
}
static var cache := {}

static func mesh(id: String) -> Mesh:
	if cache.has(id): return cache[id]
	var n: String = T[id].mesh
	var s: Node = load("res://props/%s.glb" % n).instantiate()
	var src: Mesh = s.find_children("*", "MeshInstance3D", true, false)[0].mesh
	var out: Mesh = src
	if id in ["pistola", "largo"]:
		out = _rework(src, id)
	else:
		for k in src.get_surface_count():
			src.surface_set_material(k, VMat.get_mat("misc"))
	s.free()
	cache[id] = out
	return out

## Las mallas de Poly Haven apuntan a +X y traen cargadores/balas sueltas: se recortan y giran a -Z.
static func _rework(src: Mesh, id: String) -> ArrayMesh:
	var am := ArrayMesh.new()
	var rot := Basis(Vector3.UP, PI / 2)
	for k in src.get_surface_count():
		var a := src.surface_get_arrays(k)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cnt := 0
		for t in range(0, ix.size(), 3):
			var ok := true
			for q in 3:
				var p := v[ix[t + q]]
				if id == "pistola" and (p.y > .09 or p.x < -.045 or (p.y < .004 and p.x > .034)): ok = false
				if id == "largo" and p.y < -.046 and p.x > -.26 and p.x < -.1: ok = false
			if !ok: continue
			for q in 3:
				var i := ix[t + q]
				st.set_normal(rot * nr[i]); st.set_uv(uv[i]); st.add_vertex(rot * v[i])
				cnt += 1
		if cnt == 0: continue
		st.index(); st.generate_tangents()
		am = st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, src.surface_get_material(k))
	return am
