class_name PropLibrary
extends RefCounted
## Scenery meshes by id. `assets/env/<id>.glb` is used when it exists; otherwise a low-poly mesh is built here.

## solid: blocks movement. clump: 0 anywhere, higher only in dense patches. min_depth: lowest height above water.
const PROPS := {
	&"oak": {"solid": true, "radius": 0.6, "size": 1.9, "clump": 0.2, "min_depth": 0.5},
	&"birch": {"solid": true, "radius": 0.3, "size": 1.35, "clump": 0.22, "min_depth": 0.5},
	&"fern": {"solid": false, "radius": 0.0, "size": 1.5, "clump": 0.0, "min_depth": 0.2},
	&"dead_tree": {"solid": true, "radius": 0.4, "size": 1.5, "clump": 0.2, "min_depth": -0.8},
	&"reeds": {"solid": false, "radius": 0.0, "size": 1.0, "clump": 0.0, "min_depth": -0.6},
	&"rib": {"solid": true, "radius": 0.5, "size": 1.8, "clump": 0.5, "min_depth": 0.5},
	&"scrub": {"solid": false, "radius": 0.0, "size": 1.0, "clump": 0.0, "min_depth": 0.3},
	&"pine": {"solid": true, "radius": 0.4, "size": 1.5, "clump": 0.35, "min_depth": 0.5},
	&"basalt": {"solid": true, "radius": 0.9, "size": 1.0, "clump": 0.3, "min_depth": 0.3},
	&"ember_grass": {"solid": false, "radius": 0.0, "size": 1.0, "clump": 0.0, "min_depth": 0.3},
	&"crystal": {"solid": true, "radius": 0.8, "size": 1.0, "clump": 0.3, "min_depth": 0.3},
	&"glass_grass": {"solid": false, "radius": 0.0, "size": 1.0, "clump": 0.0, "min_depth": 0.3},
	&"rock": {"solid": true, "radius": 0.9, "size": 1.0, "clump": 0.0, "min_depth": -0.5},
}
## Per biome: [id, share of tries]. The rest of the tries place nothing.
const TABLE: Array[Array] = [
	[[&"oak", 0.1], [&"birch", 0.07], [&"fern", 0.5], [&"rock", 0.02]],
	[[&"dead_tree", 0.06], [&"reeds", 0.5], [&"rock", 0.015]],
	[[&"rib", 0.012], [&"scrub", 0.1], [&"rock", 0.025]],
	[[&"pine", 0.13], [&"scrub", 0.03], [&"rock", 0.04]],
	[[&"basalt", 0.06], [&"ember_grass", 0.16], [&"rock", 0.03]],
	[[&"crystal", 0.06], [&"glass_grass", 0.4], [&"rock", 0.015]],
]
static var _meshes: Dictionary[StringName, Mesh] = {}
static var _material: StandardMaterial3D
static var _low := false


static func pick(biome: int, roll: float) -> StringName:
	for entry: Array in TABLE[biome]:
		roll -= entry[1]
		if roll < 0.0:
			return entry[0]
	return &""


static func mesh(id: StringName, far := false) -> Mesh:
	if far and PROPS[id].solid:
		return _far_mesh(id)
	if not _meshes.has(id):
		var path := "res://assets/env/%s.glb" % id
		_meshes[id] = _from_scene(path) if ResourceLoader.exists(path) else _build(id)
	return _meshes[id]


## Cheaper version for distant chunks: `<id>_far.glb`, or the same build with fewer faces.
static func _far_mesh(id: StringName) -> Mesh:
	var key := StringName(id + "_far")
	if not _meshes.has(key):
		var path := "res://assets/env/%s.glb" % key
		if ResourceLoader.exists(path):
			_meshes[key] = _from_scene(path)
		elif ResourceLoader.exists("res://assets/env/%s.glb" % id):
			_meshes[key] = mesh(id)
		else:
			_low = true
			_meshes[key] = _build(id)
			_low = false
	return _meshes[key]


static func _from_scene(path: String) -> Mesh:
	var root := (load(path) as PackedScene).instantiate()
	var found := root.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else BoxMesh.new()
	root.free()
	return m


static func _build(id: StringName) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1) # flat shading
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	match id:
		&"oak":
			_cone(st, Vector3.ZERO, Vector3(0.2, 5.0, 0.1), 0.55, 0.3, 7, Color("4a3a2a"), Color("6a5540"))
			for p: Array in [[Vector3(0, 6.6, 0), 2.9], [Vector3(1.7, 5.4, 0.7), 1.9], [Vector3(-1.6, 5.7, -0.6), 2.0], [Vector3(0.2, 5.2, -1.8), 1.8]]:
				_blob(st, rng, p[0], p[1], Color("161f12"), Color("46522a"))
		&"birch":
			_cone(st, Vector3.ZERO, Vector3(0.3, 6.0, 0.0), 0.22, 0.1, 6, Color("b9b4a2"), Color("8d8876"))
			_blob(st, rng, Vector3(0.2, 6.0, 0), 1.5, Color("4a3517"), Color("a8752c"))
			_blob(st, rng, Vector3(0.7, 4.8, 0.4), 1.0, Color("4a3517"), Color("96642a"))
		&"pine":
			_cone(st, Vector3.ZERO, Vector3(0, 2.5, 0), 0.35, 0.25, 6, Color("3a2d26"), Color("4c3b30"))
			for i in 4:
				_cone(st, Vector3(0, 1.5 + i * 1.5, 0), Vector3(0, 4.0 + i * 1.5, 0), 2.1 - i * 0.42, 0.0, 8, Color("1e3433"), Color("d3dfe6") if i > 0 else Color("6f8a8c"))
		&"dead_tree":
			_cone(st, Vector3.ZERO, Vector3(0.5, 3.4, 0.2), 0.45, 0.2, 6, Color("2b2823"), Color("55504a"))
			for p: Array in [[Vector3(0.4, 2.8, 0.1), Vector3(2.2, 5.0, 0.6)], [Vector3(0.5, 3.3, 0.2), Vector3(-1.0, 5.8, -0.5)], [Vector3(0.3, 2.2, 0.1), Vector3(-0.7, 3.6, 1.6)]]:
				_cone(st, p[0], p[1], 0.17, 0.02, 4, Color("3a3630"), Color("6a655b"))
		&"rib":
			var last := Vector3.ZERO
			for i in 5:
				var a := (i + 1) * 0.36
				var next := Vector3(0, sin(a) * 6.0, (1.0 - cos(a)) * 4.0)
				_cone(st, last, next, 0.5 - i * 0.09, 0.41 - i * 0.09, 6, Color("cdbf9d"), Color("e9dfc4"))
				last = next
		&"basalt":
			for i in 6:
				var o := Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9))
				_cone(st, o, o + Vector3(0, rng.randf_range(1.0, 4.2), 0), 0.5, 0.46, 6, Color("1b1718"), Color("45393a"))
		&"crystal":
			for i in 6:
				var lean := Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(1.8, 5.0), rng.randf_range(-1.2, 1.2))
				_cone(st, lean * Vector3(0.3, -0.05, 0.3), lean, 0.5, 0.0, 5, Color("4c3d8a"), Color("b8f2e6"))
		&"rock":
			_blob(st, rng, Vector3(0, 0.35, 0), 1.15, Color("3f3f40"), Color("86857c"))
		_:
			var tint: Array = {&"fern": ["31461f", "7f8f3f"], &"reeds": ["39452f", "8b8a58"], &"scrub": ["6b5b3a", "a8975f"], &"ember_grass": ["2d2020", "c8552b"], &"glass_grass": ["4a3f78", "8fe0d0"]}[id]
			var tall: float = 1.5 if id == &"reeds" else 0.7
			for i in 7:
				var a := TAU * i / 7.0
				var out := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-out.z, 0, out.x) * 0.07
				_tri(st, side + out * 0.05, out * 0.05 - side, out * rng.randf_range(0.25, 0.5) + Vector3(0, tall * rng.randf_range(0.6, 1.0), 0), Color(tint[0]), Color(tint[0]), Color(tint[1]))
	st.generate_normals()
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 1.0
		_material.metallic_specular = 0.15
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(_material)
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	for v: Array in [[a, ca], [b, cb], [c, cc]]:
		st.set_color(v[1])
		st.add_vertex(v[0])


static func _cone(st: SurfaceTool, from: Vector3, to: Vector3, r0: float, r1: float, sides: int, c0: Color, c1: Color) -> void:
	if _low:
		sides = maxi(3, sides / 2)
	var axis := (to - from).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		_tri(st, from + d0 * r0, to + d0 * r1, from + d1 * r0, c0, c1, c0)
		if r1 > 0.0:
			_tri(st, from + d1 * r0, to + d0 * r1, to + d1 * r1, c0, c1, c1)
			_tri(st, to + d0 * r1, to, to + d1 * r1, c1, c1, c1)


static func _blob(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, r: float, low: Color, high: Color) -> void:
	var rings := 2 if _low else 4
	var sides := 5 if _low else 7
	var pts: Array[PackedVector3Array] = []
	for j in rings + 1:
		var ring := PackedVector3Array()
		var phi := PI * j / rings
		for i in sides:
			var a := TAU * (i + 0.5 * (j % 2)) / sides
			var wob := 1.0 if j == 0 or j == rings else rng.randf_range(0.82, 1.16)
			ring.append(at + Vector3(sin(phi) * cos(a), cos(phi) * 0.8, sin(phi) * sin(a)) * r * wob)
		pts.append(ring)
	for j in rings:
		var c0 := high.lerp(low, float(j) / rings)
		var c1 := high.lerp(low, float(j + 1) / rings)
		for i in sides:
			var k := (i + 1) % sides
			_tri(st, pts[j][i], pts[j][k], pts[j + 1][i], c0, c0, c1)
			_tri(st, pts[j][k], pts[j + 1][k], pts[j + 1][i], c0, c1, c1)
