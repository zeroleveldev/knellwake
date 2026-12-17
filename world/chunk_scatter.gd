class_name ChunkScatter
extends RefCounted
## Deterministic scenery for one chunk: one MultiMesh per prop type, plus collision for solid props.

const TRIES_PER_STEP := 24
var _plan: WorldPlan
var _key: Vector2i
var _rng := RandomNumberGenerator.new()
var _left: int
var _density: float
var _found: Dictionary[StringName, Array] = {} ## prop id -> [Transform3D, ...]


func _init(plan: WorldPlan, key: Vector2i, density: float) -> void:
	_plan = plan
	_key = key
	_density = density
	_rng.seed = hash([plan.world_seed, key.x, key.y, "scatter"])
	_left = 520


## Returns true when everything is placed. Draws the same random numbers at every density, so trees never move.
func step(chunk: TerrainChunk) -> bool:
	for i in mini(TRIES_PER_STEP, _left):
		_try(chunk)
	_left -= TRIES_PER_STEP
	if _left > 0:
		return false
	for id in _found:
		_commit(chunk, id, _found[id])
	return true


func _try(chunk: TerrainChunk) -> void:
	var x := _rng.randf() * TerrainChunk.SIZE
	var z := _rng.randf() * TerrainChunk.SIZE
	var pick := _rng.randf()
	var biome_pick := _rng.randf()
	var keep := _rng.randf()
	var yaw := _rng.randf() * TAU
	var size := _rng.randf_range(0.75, 1.3)
	var wx := chunk.position.x + x
	var wz := chunk.position.z + z
	var mix := _plan.mix_at(wx, wz)
	var b := 0
	while b < 5 and biome_pick > mix[b]:
		biome_pick -= mix[b]
		b += 1
	var id := PropLibrary.pick(b, pick)
	if id == &"":
		return
	var prop: Dictionary = PropLibrary.PROPS[id]
	if not prop.solid and keep > _density:
		return
	# Groves and clearings instead of an even sprinkle.
	if prop.clump > 0.0 and _plan.patch_at(wx * 0.35, wz * 0.35) < prop.clump - 0.5:
		return
	if _plan.road_at(wx, wz, 2.5 if prop.solid else 0.4) or (prop.solid and _plan.in_site(wx, wz, 2.0)):
		return
	var h := _plan.height_at(wx, wz)
	var depth := h - _plan.water_level_at(wx, wz)
	if depth < prop.min_depth:
		return
	if prop.solid and absf(_plan.height_at(wx + 1.0, wz) - h) + absf(_plan.height_at(wx, wz + 1.0) - h) > 1.5:
		return
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size * float(prop.size))
	if not _found.has(id):
		_found[id] = []
	_found[id].append(Transform3D(basis, Vector3(x, h - 0.12, z)))


func _commit(chunk: TerrainChunk, id: StringName, list: Array) -> void:
	var prop: Dictionary = PropLibrary.PROPS[id]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = PropLibrary.mesh(id, chunk.quads < 32)
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if prop.solid and chunk.quads == 32 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not prop.solid:
		node.visibility_range_end = 90.0
	chunk.add_child(node)
	if not prop.solid or not chunk.solid:
		return
	var body := StaticBody3D.new()
	body.collision_layer = 32
	body.collision_mask = 0
	for t: Transform3D in list:
		var s := t.basis.get_scale().x
		var shape := CylinderShape3D.new()
		shape.radius = float(prop.radius) * s
		shape.height = 4.0
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = t.origin + Vector3(0, 1.6, 0)
		body.add_child(cs)
	chunk.add_child(body)
