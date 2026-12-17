class_name PlaceholderRig
extends RefCounted
## Stand-in bodies used until the exported models exist. They follow the same contract: one Skeleton3D with the contract's
## bone names, one skinned vertex-coloured mesh, facing -Z. Built once per look and shared.

## bone, parent, position (model space, metres)
const HUMANOID := [
	["Root", "", Vector3.ZERO], ["Hips", "Root", Vector3(0, 0.95, 0)], ["Spine", "Hips", Vector3(0, 1.06, 0)], ["Chest", "Spine", Vector3(0, 1.24, 0)],
	["Neck", "Chest", Vector3(0, 1.50, 0)], ["Head", "Neck", Vector3(0, 1.58, 0)],
	["Shoulder.R", "Chest", Vector3(0.07, 1.44, 0)], ["UpperArm.R", "Shoulder.R", Vector3(0.21, 1.43, 0)], ["LowerArm.R", "UpperArm.R", Vector3(0.23, 1.15, 0)],
	["Hand.R", "LowerArm.R", Vector3(0.24, 0.90, 0)], ["Weapon.R", "Hand.R", Vector3(0.24, 0.83, -0.02)],
	["Shoulder.L", "Chest", Vector3(-0.07, 1.44, 0)], ["UpperArm.L", "Shoulder.L", Vector3(-0.21, 1.43, 0)], ["LowerArm.L", "UpperArm.L", Vector3(-0.23, 1.15, 0)],
	["Hand.L", "LowerArm.L", Vector3(-0.24, 0.90, 0)], ["Weapon.L", "Hand.L", Vector3(-0.24, 0.83, -0.02)],
	["UpperLeg.R", "Hips", Vector3(0.10, 0.92, 0)], ["LowerLeg.R", "UpperLeg.R", Vector3(0.11, 0.50, 0)], ["Foot.R", "LowerLeg.R", Vector3(0.11, 0.08, 0)],
	["UpperLeg.L", "Hips", Vector3(-0.10, 0.92, 0)], ["LowerLeg.L", "UpperLeg.L", Vector3(-0.11, 0.50, 0)], ["Foot.L", "LowerLeg.L", Vector3(-0.11, 0.08, 0)],
]
const QUADRUPED := [
	["Root", "", Vector3.ZERO], ["Hips", "Root", Vector3(0, 0.74, 0.42)], ["Spine", "Hips", Vector3(0, 0.78, 0.15)], ["Chest", "Spine", Vector3(0, 0.80, -0.22)],
	["Neck", "Chest", Vector3(0, 0.90, -0.45)], ["Head", "Neck", Vector3(0, 1.02, -0.68)], ["Jaw", "Head", Vector3(0, 0.95, -0.74)],
	["Tail", "Hips", Vector3(0, 0.80, 0.58)],
	["UpperArm.R", "Chest", Vector3(0.15, 0.72, -0.34)], ["LowerArm.R", "UpperArm.R", Vector3(0.16, 0.38, -0.30)],
	["UpperArm.L", "Chest", Vector3(-0.15, 0.72, -0.34)], ["LowerArm.L", "UpperArm.L", Vector3(-0.16, 0.38, -0.30)],
	["UpperLeg.R", "Hips", Vector3(0.14, 0.70, 0.44)], ["LowerLeg.R", "UpperLeg.R", Vector3(0.15, 0.38, 0.52)],
	["UpperLeg.L", "Hips", Vector3(-0.14, 0.70, 0.44)], ["LowerLeg.L", "UpperLeg.L", Vector3(-0.15, 0.38, 0.52)],
]
const FLOATER := [
	["Root", "", Vector3.ZERO], ["Hips", "Root", Vector3(0, 1.25, 0)], ["Chest", "Hips", Vector3(0, 1.35, 0)], ["Head", "Chest", Vector3(0, 1.62, 0)], ["Tail", "Hips", Vector3(0, 1.1, 0)],
	["UpperArm.R", "Chest", Vector3(0.35, 1.4, 0)], ["UpperArm.L", "Chest", Vector3(-0.35, 1.4, 0)],
]
## model -> {rig, body, accent, features}
const LOOKS := {
	"human": {"body": Color("6b5f52"), "skin": Color("c79a78"), "accent": Color("5a4632")}, "elf": {"body": Color("4d5a52"), "skin": Color("d9c3a5"), "accent": Color("cfd8c0"), "ears": true},
	"dwarf": {"body": Color("6e4a35"), "skin": Color("c48a68"), "accent": Color("a5532a"), "beard": true, "wide": 1.3}, "stoneborn": {"body": Color("6f7377"), "skin": Color("8a8f90"), "accent": Color("4fd6b0"), "crag": true, "wide": 1.3},
	"fenn": {"body": Color("3f5548"), "skin": Color("6d9a7c"), "accent": Color("b9743f"), "crest": true}, "ashkin": {"body": Color("3d3034"), "skin": Color("7d4a44"), "accent": Color("ff7a35"), "horns": true},
	"brigand": {"body": Color("54463a"), "skin": Color("a98467"), "accent": Color("8a2f2a"), "hood": true}, "rootbound": {"body": Color("4b3b2a"), "skin": Color("5d4a33"), "accent": Color("7c9a3c"), "antlers": true, "crag": true},
	"drowned": {"body": Color("34474d"), "skin": Color("7fa09a"), "accent": Color("4fd6b0")}, "reaver": {"body": Color("8a6b45"), "skin": Color("a07b55"), "accent": Color("d8c48a"), "hood": true},
	"sentinel": {"body": Color("b59c6a"), "skin": Color("c9b27c"), "accent": Color("3fa0a8"), "crag": true, "wide": 1.25}, "revenant": {"body": Color("56677a"), "skin": Color("a9c3d4"), "accent": Color("9fe0ff")},
	"ice_golem": {"body": Color("7fa8c4"), "skin": Color("b8dcf0"), "accent": Color("e8fbff"), "crag": true, "wide": 1.6}, "ashen_soldier": {"body": Color("3a3533"), "skin": Color("6e625c"), "accent": Color("ff6a2a")},
	"magma_brute": {"body": Color("2e2624"), "skin": Color("4a3a36"), "accent": Color("ff5a1e"), "crag": true, "wide": 1.6}, "mirror_knight": {"body": Color("8f8fb5"), "skin": Color("c8c8ee"), "accent": Color("e6b8ff")},
	"hroda": {"body": Color("3b3226"), "skin": Color("6a5a40"), "accent": Color("9fbf4a"), "antlers": true, "crag": true, "wide": 1.45}, "sallow": {"body": Color("3a4a3d"), "skin": Color("93a88a"), "accent": Color("d8e08a"), "hood": true},
	"azhkarat": {"body": Color("c9a45a"), "skin": Color("8a6a3a"), "accent": Color("ffd060"), "horns": true}, "jorund": {"body": Color("5f6f80"), "skin": Color("b8c8d4"), "accent": Color("a8e4ff"), "horns": true, "wide": 1.3},
	"vharn": {"body": Color("2a2020"), "skin": Color("5a3a34"), "accent": Color("ff7a20"), "crag": true, "wide": 1.4}, "osmerath": {"body": Color("3a3850"), "skin": Color("b0a8c8"), "accent": Color("4fd6b0"), "antlers": true},
	"wolf": {"rig": "quadruped", "body": Color("4c4a50"), "accent": Color("d7a83e")}, "rime_wolf": {"rig": "quadruped", "body": Color("a9bccb"), "accent": Color("7fd4ff")}, "cinder_hound": {"rig": "quadruped", "body": Color("35292a"), "accent": Color("ff6a2a")},
	"spitter": {"rig": "quadruped", "body": Color("5b6b3a"), "accent": Color("c6d44a"), "squat": 0.7}, "scarab": {"rig": "quadruped", "body": Color("6a5a78"), "accent": Color("e0c070"), "squat": 0.6}, "wyrmlet": {"rig": "quadruped", "body": Color("7a5fa8"), "accent": Color("f0b0ff"), "horns": true},
	"stag": {"rig": "quadruped", "body": Color("6a7f86"), "accent": Color("bfeaf0"), "horns": true}, "elk": {"rig": "quadruped", "body": Color("6b5238"), "accent": Color("d8c8a0"), "horns": true}, "horse": {"rig": "quadruped", "body": Color("5a4334"), "accent": Color("2c2320")},
	"wisp": {"rig": "floater", "body": Color("bfe8d8"), "accent": Color("4fd6b0")}, "shardling": {"rig": "floater", "body": Color("b89ae0"), "accent": Color("f0d8ff")}, "hawk": {"rig": "floater", "body": Color("8a8478"), "accent": Color("d8d0b8"), "wings": true},
	"post": {"rig": "post", "body": Color("5a4632"), "accent": Color("b9a3ff")},
}
static var _meshes: Dictionary[String, ArrayMesh] = {}

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _b := PackedInt32Array()
var _w := PackedFloat32Array()


static func rig_of(model: String, hint := "") -> String:
	if LOOKS.has(model):
		return LOOKS[model].get("rig", "humanoid")
	return hint if hint in ["humanoid", "quadruped", "floater", "post"] else ("humanoid" if hint in ["", "biped", "humanoid_enemy", "shambler"] else "quadruped")


static func build(model: String, hint := "") -> Node3D:
	var rig := rig_of(model, hint)
	var bones: Array = {"quadruped": QUADRUPED, "floater": FLOATER, "post": FLOATER}.get(rig, HUMANOID)
	var root := Node3D.new()
	root.name = "Placeholder"
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	root.add_child(sk)
	var at := {}
	for b: Array in bones:
		var i := sk.add_bone(b[0])
		at[b[0]] = b[2]
		var rest := Transform3D(Basis.IDENTITY, b[2])
		if String(b[0]).begins_with("Weapon"):
			rest.basis = Basis(Vector3.RIGHT, -PI * 0.5) # blade (+Y) points forward from the fist
		if b[1] != "":
			sk.set_bone_parent(i, sk.find_bone(b[1]))
			rest.origin -= at[b[1]]
		sk.set_bone_rest(i, rest)
	sk.reset_bone_poses()
	var m := MeshInstance3D.new()
	m.name = "body"
	if not _meshes.has(model):
		var p := PlaceholderRig.new()
		_meshes[model] = p._make(sk, rig, LOOKS.get(model, {"body": Color("5a5048"), "skin": Color("8a7a68"), "accent": Color("c05a3a")}))
	m.mesh = _meshes[model]
	sk.add_child(m)
	m.skeleton = NodePath("..")
	m.skin = sk.create_skin_from_rest_transforms()
	return root


func _make(sk: Skeleton3D, rig: String, look: Dictionary) -> ArrayMesh:
	var body: Color = look.body
	var skin: Color = look.get("skin", body.lightened(0.12))
	var acc: Color = look.accent
	var w: float = look.get("wide", 1.0)
	var dark := body.darkened(0.3)
	var j := func(b: String) -> int: return sk.find_bone(b)
	match rig:
		"humanoid":
			_box(j.call("Hips"), Vector3(0, 0.98, 0), Vector3(0.30 * w, 0.18, 0.20 * w), dark, 1.05)
			_box(j.call("Spine"), Vector3(0, 1.14, 0), Vector3(0.28 * w, 0.18, 0.18 * w), body, 1.12)
			_box(j.call("Chest"), Vector3(0, 1.35, 0), Vector3(0.34 * w, 0.28, 0.23 * w), body, 1.18)
			_box(j.call("Chest"), Vector3(0, 1.33, -0.115 * w), Vector3(0.10, 0.18, 0.03), acc, 0.8)
			_box(j.call("Neck"), Vector3(0, 1.53, 0), Vector3(0.11, 0.10, 0.11), skin, 1.0)
			_box(j.call("Head"), Vector3(0, 1.69, -0.01), Vector3(0.19, 0.24, 0.22), skin, 0.88)
			_box(j.call("Head"), Vector3(0.05, 1.71, -0.115), Vector3(0.035, 0.025, 0.02), acc if look.has("crag") or look.has("horns") else Color("1a1a1e"), 1.0)
			_box(j.call("Head"), Vector3(-0.05, 1.71, -0.115), Vector3(0.035, 0.025, 0.02), acc if look.has("crag") or look.has("horns") else Color("1a1a1e"), 1.0)
			if not look.has("crag"):
				_box(j.call("Head"), Vector3(0, 1.80, 0.02), Vector3(0.21, 0.08, 0.24), dark if look.has("hood") else acc, 0.8)
			for s: float in [1.0, -1.0]:
				var k := ".R" if s > 0 else ".L"
				_box(j.call("UpperArm" + k), Vector3(s * 0.215, 1.43, 0), Vector3(0.15 * w, 0.12, 0.16 * w), acc.darkened(0.35), 0.8)
				_box(j.call("UpperArm" + k), Vector3(s * 0.22, 1.28, 0), Vector3(0.095 * w, 0.28, 0.10 * w), body, 1.1)
				_box(j.call("LowerArm" + k), Vector3(s * 0.235, 1.02, 0), Vector3(0.085 * w, 0.26, 0.09 * w), skin, 1.2)
				_box(j.call("Hand" + k), Vector3(s * 0.24, 0.85, 0), Vector3(0.08, 0.11, 0.09), skin.darkened(0.2), 1.0)
				_box(j.call("UpperLeg" + k), Vector3(s * 0.105, 0.71, 0), Vector3(0.14 * w, 0.42, 0.15 * w), dark, 1.2)
				_box(j.call("LowerLeg" + k), Vector3(s * 0.11, 0.30, 0), Vector3(0.11 * w, 0.42, 0.12 * w), body, 1.2)
				_box(j.call("Foot" + k), Vector3(s * 0.11, 0.045, -0.05), Vector3(0.11 * w, 0.09, 0.27), dark, 0.9)
				if look.has("ears"):
					_box(j.call("Head"), Vector3(s * 0.15, 1.74, 0.03), Vector3(0.14, 0.04, 0.03), skin, 1.0)
				if look.has("horns"):
					_box(j.call("Head"), Vector3(s * 0.09, 1.88, -0.02), Vector3(0.04, 0.16, 0.05), acc, 0.4)
				if look.has("antlers"):
					_box(j.call("Head"), Vector3(s * 0.16, 1.90, 0), Vector3(0.20, 0.04, 0.04), acc.darkened(0.3), 1.0)
					_box(j.call("Head"), Vector3(s * 0.26, 2.04, 0), Vector3(0.04, 0.30, 0.04), acc.darkened(0.3), 0.4)
					_box(j.call("Head"), Vector3(s * 0.17, 2.0, -0.04), Vector3(0.03, 0.20, 0.03), acc.darkened(0.3), 0.4)
				if look.has("crag"):
					_box(j.call("UpperArm" + k), Vector3(s * 0.25, 1.50, 0), Vector3(0.16 * w, 0.14, 0.18), skin, 0.5)
			if look.has("beard"):
				_box(j.call("Head"), Vector3(0, 1.55, -0.10), Vector3(0.17, 0.20, 0.08), acc, 1.5)
			if look.has("crest"):
				_box(j.call("Head"), Vector3(0, 1.84, 0.04), Vector3(0.03, 0.16, 0.26), acc, 0.5)
		"quadruped":
			var q: float = look.get("squat", 1.0)
			_box(j.call("Hips"), Vector3(0, 0.74, 0.40), Vector3(0.28 / q, 0.30, 0.34), body, 0.9)
			_box(j.call("Spine"), Vector3(0, 0.77, 0.10), Vector3(0.26 / q, 0.30, 0.40), body, 0.9)
			_box(j.call("Chest"), Vector3(0, 0.79, -0.25), Vector3(0.32 / q, 0.38, 0.38), body, 0.8)
			_box(j.call("Chest"), Vector3(0, 0.99, -0.22), Vector3(0.10, 0.08, 0.42), acc.darkened(0.45), 0.5)
			_box(j.call("Neck"), Vector3(0, 0.93, -0.54), Vector3(0.18, 0.22, 0.28), body, 0.9)
			_box(j.call("Head"), Vector3(0, 1.04, -0.78), Vector3(0.20, 0.18, 0.26), body.lightened(0.08), 0.8)
			_box(j.call("Head"), Vector3(0, 1.01, -0.98), Vector3(0.10, 0.09, 0.20), body.darkened(0.15), 0.8)
			_box(j.call("Jaw"), Vector3(0, 0.94, -0.94), Vector3(0.08, 0.04, 0.22), dark, 1.0)
			_box(j.call("Tail"), Vector3(0, 0.74, 0.80), Vector3(0.08, 0.08, 0.44), body.darkened(0.2), 0.8)
			for s: float in [1.0, -1.0]:
				var k := ".R" if s > 0 else ".L"
				_box(j.call("Head"), Vector3(s * 0.065, 1.09, -0.90), Vector3(0.035, 0.03, 0.03), acc, 1.0)
				_box(j.call("Head"), Vector3(s * 0.075, 1.18, -0.70), Vector3(0.05, 0.13, 0.04), dark, 0.3)
				if look.has("horns"):
					_box(j.call("Head"), Vector3(s * 0.16, 1.34, -0.66), Vector3(0.04, 0.36, 0.05), acc, 0.5)
				for leg: Array in [["UpperArm", "LowerArm", -0.32], ["UpperLeg", "LowerLeg", 0.47]]:
					_box(j.call(leg[0] + k), Vector3(s * 0.15, 0.56, leg[2]), Vector3(0.11, 0.36, 0.15), body.darkened(0.1), 1.3)
					_box(j.call(leg[1] + k), Vector3(s * 0.155, 0.20, leg[2] + (0.04 if leg[2] > 0 else 0.02)), Vector3(0.07, 0.40, 0.08), dark, 1.2)
		"floater":
			_box(j.call("Chest"), Vector3(0, 1.42, 0), Vector3(0.24, 0.22, 0.24), acc, 0.3)
			_box(j.call("Hips"), Vector3(0, 1.22, 0), Vector3(0.24, 0.20, 0.24), acc, 1.6)
			_box(j.call("Head"), Vector3(0, 1.66, 0), Vector3(0.12, 0.18, 0.12), body, 0.2)
			_box(j.call("Tail"), Vector3(0, 0.95, 0), Vector3(0.10, 0.34, 0.10), body, 2.0)
			for s: float in [1.0, -1.0]:
				var k := ".R" if s > 0 else ".L"
				if look.has("wings"):
					_box(j.call("UpperArm" + k), Vector3(s * 0.55, 1.42, 0.02), Vector3(0.8, 0.03, 0.26), body, 1.0)
				else:
					_box(j.call("UpperArm" + k), Vector3(s * 0.38, 1.35, 0), Vector3(0.07, 0.34, 0.07), body, 0.4)
		"post":
			_box(0, Vector3(0, 0.7, 0), Vector3(0.22, 1.4, 0.22), body, 0.8)
			_box(0, Vector3(0, 0.1, 0), Vector3(0.40, 0.2, 0.40), dark, 0.7)
			_box(j.call("Head"), Vector3(0, 1.62, 0), Vector3(0.24, 0.34, 0.24), acc, 0.4)
			_box(0, Vector3(0, 1.2, 0), Vector3(0.6, 0.08, 0.08), body.lightened(0.1), 1.0)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_BONES] = _b
	a[Mesh.ARRAY_WEIGHTS] = _w
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.surface_set_material(0, vertex_material())
	return mesh


static var _mat: StandardMaterial3D
static func vertex_material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.9
	return _mat


## A box with its top scaled by `taper`, darker toward the bottom for cheap form shading.
func _box(bone: int, at: Vector3, size: Vector3, color: Color, taper: float) -> void:
	add_box(_v, _n, _c, at, size, color, taper)
	while _b.size() < _v.size() * 4:
		_b.append_array([bone, 0, 0, 0])
		_w.append_array([1.0, 0.0, 0.0, 0.0])


static func add_box(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, at: Vector3, size: Vector3, color: Color, taper := 1.0) -> void:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for y: float in [-1.0, 1.0]:
		var t := taper if y > 0 else 1.0
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(at + Vector3(q.x * h.x * t, y * h.y, q.y * h.z * t))
	for f: Array in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [3, 2, 1, 0]]:
		var normal := (p[f[2]] - p[f[0]]).cross(p[f[1]] - p[f[0]]).normalized()
		if normal.dot((p[f[0]] + p[f[2]]) * 0.5 - at) < 0.0:
			f.reverse()
			normal = -normal
		for k: int in [0, 1, 2, 0, 2, 3]:
			v.append(p[f[k]])
			n.append(normal)
			c.append(color.darkened(0.22) if f[k] < 4 else color)


# --- weapons ---

static var _weapons: Dictionary[String, Mesh] = {}

static func weapon(type: String) -> Mesh:
	if _weapons.has(type):
		return _weapons[type]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var steel := Color("a9adb0")
	var wood := Color("5c4630")
	var brass := Color("b08d4c")
	var glow := Color("4fd6b0")
	match type:
		"dagger":
			add_box(v, n, c, Vector3(0, 0, 0), Vector3(0.035, 0.14, 0.035), wood)
			add_box(v, n, c, Vector3(0, 0.08, 0), Vector3(0.03, 0.025, 0.12), brass)
			add_box(v, n, c, Vector3(0, 0.26, 0), Vector3(0.015, 0.34, 0.05), steel, 0.3)
		"sword":
			add_box(v, n, c, Vector3(0, 0, 0), Vector3(0.04, 0.2, 0.04), wood)
			add_box(v, n, c, Vector3(0, 0.12, 0), Vector3(0.04, 0.04, 0.22), brass)
			add_box(v, n, c, Vector3(0, 0.56, 0), Vector3(0.02, 0.86, 0.075), steel, 0.6)
		"mace":
			add_box(v, n, c, Vector3(0, 0.25, 0), Vector3(0.045, 0.75, 0.045), wood)
			add_box(v, n, c, Vector3(0, 0.68, 0), Vector3(0.17, 0.2, 0.17), steel, 0.8)
			add_box(v, n, c, Vector3(0, 0.81, 0), Vector3(0.06, 0.08, 0.06), brass, 0.2)
		"greatsword":
			add_box(v, n, c, Vector3(0, 0.02, 0), Vector3(0.045, 0.40, 0.045), wood)
			add_box(v, n, c, Vector3(0, 0.25, 0), Vector3(0.05, 0.05, 0.34), brass)
			add_box(v, n, c, Vector3(0, 0.95, 0), Vector3(0.03, 1.36, 0.13), steel, 0.65)
		"greataxe":
			add_box(v, n, c, Vector3(0, 0.4, 0), Vector3(0.05, 1.5, 0.05), wood)
			add_box(v, n, c, Vector3(0, 1.0, -0.17), Vector3(0.04, 0.46, 0.28), steel, 0.9)
			add_box(v, n, c, Vector3(0, 1.0, 0.13), Vector3(0.04, 0.2, 0.2), steel, 0.5)
		"staff":
			add_box(v, n, c, Vector3(0, 0.25, 0), Vector3(0.045, 1.75, 0.045), wood)
			add_box(v, n, c, Vector3(0, 1.2, 0), Vector3(0.12, 0.2, 0.12), glow, 0.3)
			add_box(v, n, c, Vector3(0, 1.05, 0), Vector3(0.14, 0.05, 0.14), brass)
		"bow":
			add_box(v, n, c, Vector3(0, 0, 0), Vector3(0.04, 0.2, 0.05), brass)
			add_box(v, n, c, Vector3(0, 0.32, 0.05), Vector3(0.03, 0.5, 0.04), wood, 0.7)
			add_box(v, n, c, Vector3(0, -0.32, 0.05), Vector3(0.03, 0.5, 0.04), wood)
			add_box(v, n, c, Vector3(0, 0, 0.12), Vector3(0.006, 1.1, 0.006), steel)
		"shield":
			add_box(v, n, c, Vector3(-0.07, 0, 0), Vector3(0.05, 0.62, 0.5), wood, 1.0)
			add_box(v, n, c, Vector3(-0.1, 0, 0), Vector3(0.05, 0.18, 0.18), steel, 1.0)
		"focus":
			add_box(v, n, c, Vector3(0, 0.1, 0), Vector3(0.13, 0.17, 0.13), glow, 0.4)
			add_box(v, n, c, Vector3(0, 0, 0), Vector3(0.09, 0.05, 0.09), brass, 1.2)
		_:
			return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, vertex_material())
	_weapons[type] = m
	return m
