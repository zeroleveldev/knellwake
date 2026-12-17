class_name LootPickup
extends Node3D
## A drop on the ground. Pops out, settles, then flies to the player when near. Full bags leave items where they lie;
## those can be collected again with interact. With auto_loot off, items wait for interact but currency still flies in.

const MAGNET := 3.6
const TAKE := 0.9
const LIFETIME := 180.0
const RARITY_COLORS := {&"common": Color("a9a596"), &"fine": Color("6fa8dc"), &"rare": Color("e0b84c"), &"storied": Color("c77ddb"), &"relic": Color("4fd6b0")}

static var _meshes: Dictionary[String, Mesh] = {}

var item: Dictionary
var _vel := Vector3.ZERO
var _ground := 0.0
var _t := 0.0
var _retry := 0.0
var _flying := false
var _speed := 2.0


## Rolls and scatters everything an enemy drops.
static func drop_for(e: Enemy) -> void:
	var drops: Array = []
	if ResourceLoader.exists("res://data/loot.gd"):
		var s: GDScript = load("res://data/loot.gd")
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		drops = s.call(&"roll", e.row, e.level, Game.character, rng)
	else:
		var amount := roundi((3.0 + e.level) * {"elite": 5.0, "boss": 20.0}.get(e.tier, 1.0) * randf_range(0.6, 1.4))
		drops = [{"uid": 0, "base": &"tolls", "rarity": &"common", "name": "Tolls", "qty": amount, "affixes": []}]
	for d: Dictionary in drops:
		spawn(d, e.global_position, e.get_parent())


## Any system can drop items with this: chests, quests, events.
static func spawn(p_item: Dictionary, at: Vector3, parent: Node) -> LootPickup:
	var l := LootPickup.new()
	l.item = p_item
	parent.add_child(l)
	l.global_position = at + Vector3.UP * 0.6
	return l


func is_currency() -> bool:
	return StringName(item.get("base", &"")) in [&"tolls", &"shards"]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var a := randf() * TAU
	_vel = Vector3(cos(a) * randf_range(1.2, 2.6), randf_range(4.0, 5.5), sin(a) * randf_range(1.2, 2.6))
	_ground = -INF
	var c: Color = RARITY_COLORS.get(StringName(item.get("rarity", &"common")), Color.WHITE)
	if StringName(item.get("base", &"")) == &"tolls":
		c = Color("d9b65a")
	elif is_currency():
		c = Color("8fd8ff")
	var m := MeshInstance3D.new()
	m.mesh = _mesh("gem", 0.12 if is_currency() else 0.17)
	m.material_override = _material(c, 1.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	if not is_currency():
		var beam := MeshInstance3D.new()
		var tall: float = {&"common": 0.5, &"fine": 1.0, &"rare": 1.8, &"storied": 2.8, &"relic": 4.2}.get(StringName(item.get("rarity", &"common")), 0.6)
		beam.mesh = _mesh("beam", 1.0)
		beam.scale = Vector3(1, tall, 1)
		beam.material_override = _material(c, 0.35)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)


static func _material(c: Color, alpha: float) -> Material:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
	c.a = alpha
	m.albedo_color = c
	return m


static func _mesh(kind: String, size: float) -> Mesh:
	var key := kind + str(size)
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == "gem":
		for i in 4:
			var a := Vector3(cos(TAU * i / 4), 0, sin(TAU * i / 4)) * size
			var b := Vector3(cos(TAU * (i + 1) / 4), 0, sin(TAU * (i + 1) / 4)) * size
			for v: Vector3 in [Vector3.UP * size * 1.5, b, a, Vector3.DOWN * size * 1.5, a, b]:
				st.add_vertex(v)
	else: # two crossed quads fading upward
		for d: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			for p: Array in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
				st.set_color(Color(1, 1, 1, 1.0 - float(p[1])))
				st.add_vertex(d * 0.06 * float(p[0]) + Vector3.UP * float(p[1]))
	st.generate_normals()
	_meshes[key] = st.commit()
	return _meshes[key]


func _process(delta: float) -> void:
	_t += delta
	rotation.y += delta * 2.0
	if _t > LIFETIME and not StringName(item.get("rarity", &"common")) in [&"storied", &"relic"]:
		queue_free()
		return
	if not _flying:
		_settle(delta)
	if _t < 0.55:
		return
	var p := Game.player
	if not is_instance_valid(p) or Combatant.of(p).dead:
		_flying = false
		return
	var to := p.global_position + Vector3.UP * 0.9 - global_position
	var d := to.length()
	_retry -= delta
	if not _flying:
		if d < MAGNET and _retry <= 0.0 and (is_currency() or Settings.get_value(&"auto_loot") or Input.is_action_pressed(&"interact")):
			_flying = true
			_speed = 3.0
		return
	_speed += delta * 34.0
	global_position += to / maxf(d, 0.01) * minf(d, _speed * delta)
	if d < TAKE:
		_take()


func _settle(delta: float) -> void:
	if _ground == -INF:
		var y := HitQuery.ground(self, global_position, 1.0, 30.0)
		_ground = (y if not is_nan(y) else global_position.y - 0.6) + 0.3
	if _vel != Vector3.ZERO:
		_vel.y -= 16.0 * delta
		var next := global_position + _vel * delta
		if _vel.y < 0.0 and next.y <= _ground:
			next.y = _ground
			_vel = Vector3.ZERO
		global_position = next


func _take() -> void:
	var c := Game.character
	var base := StringName(item.get("base", &""))
	if base == &"tolls":
		c.add_tolls(int(item.get("qty", 1)))
	elif base == &"shards":
		c.shards += int(item.get("qty", 1))
		Events.inventory_changed.emit()
	elif not c.add_item(item):
		_flying = false
		_retry = 4.0
		_vel = Vector3(randf_range(-1, 1), 3.0, randf_range(-1, 1))
		_ground = -INF
		Events.toast.emit("Your bag is full.", &"bad")
		return
	Events.item_looted.emit(item)
	Sfx.play(&"pickup_coin" if is_currency() else &"pickup_item", global_position)
	queue_free()
