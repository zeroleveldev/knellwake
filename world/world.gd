class_name World
extends Node3D
## Streams the seeded world around a focus point and owns sky, light and water. See ARCHITECTURE.md for the interface.

signal progress(fraction: float, text: String)
const RADIUS := [3, 4, 6] ## chunks, by quality
const SCATTER := [0.3, 0.65, 1.0]
const BUDGET_PLAY := 3000 ## microseconds per frame
const BUDGET_LOAD := 14000
const DAY_SECONDS := 1500.0

var plan := WorldPlan.new()
var chunks: Dictionary[Vector2i, TerrainChunk] = {}
var focus := Vector3.ZERO ## follows the player
var _job: TerrainChunk
var _planned := false
var _env := Environment.new()
var _sky := ProceduralSkyMaterial.new()
var _sun := DirectionalLight3D.new()
var _sea := MeshInstance3D.new()
var _far := MeshInstance3D.new()
var _mix := PackedFloat32Array([1, 0, 0, 0, 0, 0])
var _biome := &""
var _fallback_camera: Camera3D


func _ready() -> void:
	add_to_group(&"world")
	Game.world = self
	if Game.character == null: # opened directly from the editor or a tool
		Game.character = CharacterData.create("Wakebound", &"human", &"vanguard")
		Game.world_state = Game.fresh_world(1)
	_build_sky()
	var steps := plan.steps(int(Game.world_state.seed))
	for i in steps.size():
		progress.emit(0.5 * i / steps.size(), "Remembering the land")
		await get_tree().process_frame
		steps[i].call()
	_build_water()
	_build_far()
	_build_bells()
	_planned = true
	focus = Game.world_state.position if Game.world_state.position is Vector3 else spawn_position()
	while not is_ready_at(focus):
		await get_tree().process_frame
		progress.emit(0.5 + 0.5 * minf(1.0, chunks.size() / 9.0), "Raising the ground")
	_enter()


func _enter() -> void:
	focus.y = maxf(focus.y, height_at(focus.x, focus.z) + 0.2)
	const PLAYER := "res://actors/player/player.tscn"
	if ResourceLoader.exists(PLAYER):
		var p: Node3D = (load(PLAYER) as PackedScene).instantiate()
		p.position = focus
		p.rotation.y = float(Game.world_state.yaw)
		Game.player = p
		add_child(p)
	else:
		_fallback_camera = Camera3D.new()
		_fallback_camera.far = 2500.0
		add_child(_fallback_camera)
		_fallback_camera.look_at_from_position(focus + Vector3(-34, 22, 34), focus + Vector3(0, 2, 0))
	if is_instance_valid(Game.player):
		var pop := Population.new()
		pop.world = self
		add_child(pop)
	Game.set_state(Game.State.PLAYING)
	if OS.has_feature("web") and preload("res://core/dev_soak.gd").wanted():
		add_child(preload("res://core/dev_soak.gd").new())


func _build_bells() -> void:
	for s in plan.sites:
		if s.kind == &"waybell" or s.kind == &"settlement":
			var b := Waybell.new()
			b.id = "waybell:" + s.id
			b.title = "Waybell of " + String(preload("res://data/biomes.gd").ALL[s.biome].name)
			b.position = Vector3(s.pos.x, s.height, s.pos.y)
			if s.kind == &"settlement":
				b.position.z -= 7.0
			b.rotation.y = s.yaw if s.kind == &"waybell" else 0.0
			add_child(b)


# --- interface ---

func height_at(x: float, z: float) -> float:
	return plan.height_at(x, z)

func biome_at(x: float, z: float) -> StringName:
	return plan.biome_at(x, z)

func level_at(x: float, z: float) -> int:
	return plan.level_at(x, z) + 2 * int(Game.world_state.toll_tier)

func water_level_at(x: float, z: float) -> float:
	return plan.water_level_at(x, z)

func spawn_position() -> Vector3:
	var s := plan.spawn_point()
	return Vector3(s.x, s.y + 0.2, s.z)

func is_ready_at(pos: Vector3) -> bool:
	var k := key_of(pos)
	for z in range(-1, 2):
		for x in range(-1, 2):
			var c: TerrainChunk = chunks.get(k + Vector2i(x, z))
			if c == null or c.stage != TerrainChunk.Stage.DONE:
				return false
	return true

## Moves the player once the ground there exists.
func travel_to(pos: Vector3) -> void:
	focus = pos
	if is_instance_valid(Game.player):
		Game.player.process_mode = Node.PROCESS_MODE_DISABLED
		Game.player.global_position = pos
	while not is_ready_at(pos):
		await get_tree().process_frame
	if is_instance_valid(Game.player):
		Game.player.global_position = Vector3(pos.x, maxf(pos.y, height_at(pos.x, pos.z) + 0.2), pos.z)
		Game.player.reset_physics_interpolation()
		Game.player.process_mode = Node.PROCESS_MODE_INHERIT

static func key_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / TerrainChunk.SIZE), floori(p.z / TerrainChunk.SIZE))


# --- streaming ---

func _process(delta: float) -> void:
	if not _planned:
		return
	if is_instance_valid(Game.player) and Game.player.process_mode != Node.PROCESS_MODE_DISABLED:
		focus = Game.player.global_position
	_stream()
	_update_air(delta)


func _stream() -> void:
	var until := Time.get_ticks_usec() + (BUDGET_PLAY if Game.state == Game.State.PLAYING else BUDGET_LOAD)
	var here := key_of(focus)
	var radius := view_radius()
	for k: Vector2i in chunks.keys():
		if maxi(absi(k.x - here.x), absi(k.y - here.y)) > radius + 1:
			if chunks[k] == _job:
				_job = null
			chunks[k].queue_free()
			chunks.erase(k)
	while Time.get_ticks_usec() < until:
		if _job == null:
			_job = _next_job(here, radius)
			if _job == null:
				return
		if _job.step():
			var old: TerrainChunk = chunks.get(_job.key)
			if old and old != _job:
				old.queue_free()
			chunks[_job.key] = _job
			_job.visible = true
			_job = null


## The nearest chunk that is missing or too coarse for its distance.
func _next_job(here: Vector2i, radius: int) -> TerrainChunk:
	var best := Vector2i.MAX
	var best_d := INF
	for z in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var k := here + Vector2i(x, z)
			var ring := maxi(absi(x), absi(z))
			var have: TerrainChunk = chunks.get(k)
			if have and have.quads >= _quads(ring) and (have.solid or ring > 1):
				continue
			var d := float(x * x + z * z)
			if d < best_d:
				best_d = d
				best = k
	if best == Vector2i.MAX:
		return null
	var r := maxi(absi(best.x - here.x), absi(best.y - here.y))
	var c := TerrainChunk.new()
	c.solid = r <= 2
	c.visible = false
	add_child(c)
	c.begin(plan, best, _quads(r), SCATTER[Settings.quality()])
	return c


static func _quads(ring: int) -> int:
	return 32 if ring <= 2 else 16


func view_radius() -> int:
	return maxi(2, roundi(RADIUS[Settings.quality()] * float(Settings.get_value(&"view_distance"))))


# --- sky, light, water ---

func _build_sky() -> void:
	_sky.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.25
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun.shadow_enabled = bool(Settings.get_value(&"shadows")) and Settings.quality() > 0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if Settings.quality() < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 70.0
	_sun.shadow_bias = 0.06
	_sun.light_specular = 0.3
	add_child(_sun)


func _update_air(delta: float) -> void:
	Game.world_state.time = fposmod(float(Game.world_state.time) + delta / DAY_SECONDS, 1.0)
	var target := plan.mix_at(focus.x, focus.z)
	var rate := 1.0 - exp(-delta * 0.8)
	for b in 6:
		_mix[b] = lerpf(_mix[b], target[b], rate)
	var id := biome_at(focus.x, focus.z)
	if id != _biome and Game.state == Game.State.PLAYING:
		_biome = id
		Events.biome_entered.emit(id)
	var a := (float(Game.world_state.time) - 0.25) * TAU # sunrise at 0.25
	var day := smoothstep(-0.12, 0.25, sin(a))
	# Moonlight keeps nights readable.
	_sun.rotation = Vector3(-maxf(0.35, absf(sin(a))) * 1.1, 0.6 + cos(a) * 0.9, 0.0)
	_sun.light_color = Color("8fa6d8").lerp(BiomePalette.blend(BiomePalette.SUN, _mix), day)
	_sun.light_energy = lerpf(0.3, 1.05, day)
	var fog := BiomePalette.blend(BiomePalette.FOG, _mix)
	var top := BiomePalette.blend(BiomePalette.SKY, _mix)
	var dim := lerpf(0.16, 1.0, day)
	_env.fog_light_color = Color(fog.r * dim, fog.g * dim, fog.b * lerpf(0.24, 1.0, day))
	var density := 0.0
	for b in 6:
		density += BiomePalette.FOG_DENSITY[b] * _mix[b]
	_env.fog_density = density
	_env.ambient_light_color = fog.lerp(top, 0.5)
	_env.ambient_light_energy = lerpf(0.35, 0.55, day)
	_sky.sky_top_color = top * dim
	_sky.sky_horizon_color = _env.fog_light_color
	_sky.ground_horizon_color = _env.fog_light_color
	_sky.ground_bottom_color = _env.fog_light_color
	_sea.position = Vector3(snappedf(focus.x, 16.0), WorldPlan.SEA, snappedf(focus.z, 16.0))
	var m: ShaderMaterial = _far.material_override
	m.set_shader_parameter(&"eye", Vector2(focus.x, focus.z))
	m.set_shader_parameter(&"cut", (view_radius() - 0.5) * TerrainChunk.SIZE)


func _build_water() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/water.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(4000, 4000)
	_sea.mesh = plane
	_sea.material_override = mat
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sea)
	for r in plan.rivers:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var pts: PackedVector2Array = r.points
		for i in pts.size():
			var dir: Vector2 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * (r.width[i] + 1.5)
			for side: float in [-1.0, 1.0]:
				var p: Vector2 = pts[i] + dir * side
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(p.x, r.water[i], p.y))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_far() -> void:
	var n := WorldPlan.N
	var w := n + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var d := WorldPlan.CELL
	for iz in w:
		for ix in w:
			var x := ix * d - WorldPlan.HALF
			var z := iz * d - WorldPlan.HALF
			var h := plan.natural_height(x, z)
			var normal := Vector3(h - plan.natural_height(x + d, z), d, h - plan.natural_height(x, z + d)).normalized()
			verts.append(Vector3(x, h - 1.5, z))
			normals.append(normal)
			var mix := plan.mix_at(x, z)
			colors.append(BiomePalette.blend(BiomePalette.GROUND, mix).lerp(BiomePalette.blend(BiomePalette.ROCK, mix), smoothstep(0.9, 0.65, normal.y)))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = TerrainChunk._indices(n).slice(0, n * n * 6)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_far.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/far_terrain.gdshader")
	_far.material_override = mat
	_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_far)
