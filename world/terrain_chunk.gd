class_name TerrainChunk
extends Node3D
## One 64 m square of ground, built over many frames by step(). Nothing appears until it is complete.

const SIZE := 64.0
const SKIRT := 3.0
enum Stage { HEIGHTS, SURFACE, COMMIT, SCATTER, DONE }

var key: Vector2i
var quads := 32
var stage := Stage.HEIGHTS
var solid := false
var _plan: WorldPlan
var _row := 0
var _h := PackedFloat32Array() ## (quads + 3)^2, one extra ring for normals
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _scatter: ChunkScatter
static var _index_cache: Dictionary[int, PackedInt32Array] = {}
static var material: StandardMaterial3D


func begin(plan: WorldPlan, p_key: Vector2i, p_quads: int, scatter_density: float) -> void:
	_plan = plan
	key = p_key
	quads = p_quads
	position = Vector3(key.x * SIZE, 0.0, key.y * SIZE)
	_h.resize((quads + 3) * (quads + 3))
	if scatter_density > 0.0:
		_scatter = ChunkScatter.new(plan, key, scatter_density)


## Does a small piece of work (well under a millisecond natively). Returns true when finished.
func step() -> bool:
	var n := quads
	var d := SIZE / n
	match stage:
		Stage.HEIGHTS:
			for ix in n + 3:
				_h[_row * (n + 3) + ix] = _plan.height_at(position.x + (ix - 1) * d, position.z + (_row - 1) * d)
			_row += 1
			if _row == n + 3:
				_row = 0
				stage = Stage.SURFACE
		Stage.SURFACE:
			_surface_row(_row, d)
			_row += 1
			if _row == n + 1:
				stage = Stage.COMMIT
		Stage.COMMIT:
			_commit(d)
			stage = Stage.SCATTER if _scatter else Stage.DONE
		Stage.SCATTER:
			if _scatter.step(self):
				_scatter = null
				stage = Stage.DONE
	return stage == Stage.DONE


func _surface_row(iz: int, d: float) -> void:
	var w := quads + 3
	for ix in quads + 1:
		var i := (iz + 1) * w + ix + 1
		var normal := Vector3(_h[i - 1] - _h[i + 1], 2.0 * d, _h[i - w] - _h[i + w]).normalized()
		_verts.append(Vector3(ix * d, _h[i], iz * d))
		_normals.append(normal)
		_colors.append(ground_color(_plan, position.x + ix * d, position.z + iz * d, _h[i], normal.y))


static func ground_color(plan: WorldPlan, x: float, z: float, h: float, up: float) -> Color:
	var mix := plan.mix_at(x, z)
	var patch := plan.patch_at(x, z)
	var c := BiomePalette.blend(BiomePalette.GROUND, mix).lerp(BiomePalette.blend(BiomePalette.GROUND_ALT, mix), smoothstep(-0.25, 0.45, patch))
	c = c.lerp(BiomePalette.blend(BiomePalette.ROCK, mix), smoothstep(0.86, 0.68, up))
	var road := plan.road_cover(x, z)
	if road > 0.0:
		c = c.lerp(BiomePalette.blend(BiomePalette.ROAD, mix), road * 0.85)
	var depth := h - plan.water_level_at(x, z)
	if depth < 0.9:
		c = c.lerp(c.darkened(0.45), smoothstep(0.9, -0.2, depth))
	return c * (1.0 + patch * 0.12)


func _commit(d: float) -> void:
	var n := quads
	# Skirts hide cracks between neighbours of different detail.
	for side in 4:
		for i in n + 1:
			var src: int = [i, n * (n + 1) + i, i * (n + 1), i * (n + 1) + n][side]
			_verts.append(_verts[src] - Vector3(0, SKIRT, 0))
			_normals.append(_normals[src])
			_colors.append(_colors[src])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices(n)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material == null:
		material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 1.0
		material.metallic_specular = 0.1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if solid:
		_add_body(d)
	_verts = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()


func _add_body(d: float) -> void:
	# Height map cells are 1 unit wide, so the shape is scaled up uniformly and its heights down.
	var n := quads + 1
	var data := PackedFloat32Array()
	data.resize(n * n)
	for iz in n:
		for ix in n:
			data[iz * n + ix] = _h[(iz + 1) * (quads + 3) + ix + 1] / d
	var shape := HeightMapShape3D.new()
	shape.map_width = n
	shape.map_depth = n
	shape.map_data = data
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3.ONE * d
	cs.position = Vector3(SIZE * 0.5, 0.0, SIZE * 0.5)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(cs)
	add_child(body)


static func _indices(n: int) -> PackedInt32Array:
	if _index_cache.has(n):
		return _index_cache[n]
	var out := PackedInt32Array()
	var w := n + 1
	for z in n:
		for x in n:
			var i := z * w + x
			# Same diagonal as the physics height map.
			out.append_array([i, i + 1, i + w, i + 1, i + w + 1, i + w])
	for side in 4:
		var base := w * w + side * w
		for i in n:
			var a: int = [i, n * w + i, i * w, i * w + n][side]
			var b: int = [i + 1, n * w + i + 1, (i + 1) * w, (i + 1) * w + n][side]
			var c := base + i
			if side == 0 or side == 3:
				out.append_array([a, c, b, b, c, c + 1])
			else:
				out.append_array([a, b, c, b, c + 1, c])
	_index_cache[n] = out
	return out
