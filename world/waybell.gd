class_name Waybell
extends Area3D
## A bell to rest at: heals, refills flasks, sets the respawn point, saves.

const VERDIGRIS := Color("4fd6b0")
var id := ""
var title := "Waybell"
var _bell: Node3D
var _swing := 0.0


func _ready() -> void:
	add_to_group(&"interactable")
	collision_layer = 8
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.8
	cs.shape = sphere
	cs.position.y = 1.0
	add_child(cs)
	var stone := _mat(Color("4a4d4b"))
	for x: float in [-1.1, 1.1]:
		_box(Vector3(0.42, 3.4, 0.42), Vector3(x, 1.6, 0), stone, self)
	_box(Vector3(3.2, 0.36, 0.56), Vector3(0, 3.4, 0), stone, self)
	_box(Vector3(3.4, 0.5, 1.6), Vector3(0, 0.0, 0), stone, self)
	_bell = Node3D.new()
	_bell.position.y = 3.2
	add_child(_bell)
	var bronze := _mat(Color("3f7a68"))
	bronze.metallic = 0.5
	bronze.roughness = 0.5
	bronze.emission_enabled = true
	bronze.emission = VERDIGRIS
	bronze.emission_energy_multiplier = 0.35
	for part: Array in [[0.28, 0.42, 0.5, -0.45], [0.42, 0.66, 0.35, -0.85]]:
		var c := CylinderMesh.new()
		c.top_radius = part[0]
		c.bottom_radius = part[1]
		c.height = part[2]
		c.radial_segments = 10
		c.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = bronze
		mi.position.y = part[3]
		_bell.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = VERDIGRIS
	light.omni_range = 9.0
	light.light_energy = 1.2
	light.position.y = 2.2
	add_child(light)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	for x: float in [-1.1, 1.1]:
		var post := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.42, 3.4, 0.42)
		post.shape = box
		post.position = Vector3(x, 1.6, 0)
		body.add_child(post)
	add_child(body)


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m


static func _box(size: Vector3, at: Vector3, mat: Material, parent: Node3D) -> void:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)


func prompt() -> String:
	return "Ring the Waybell" if not Game.world_state.discovered.has(id) else "Rest"


func interact(_player: Node) -> void:
	if not Game.world_state.discovered.has(id):
		Game.world_state.discovered[id] = true
		Events.location_discovered.emit(id, title)
	Game.world_state.last_waybell = id
	_swing = 1.0
	Sfx.play(&"waybell", global_position)
	Events.waybell_rung.emit(id)
	Events.toast.emit("The bell remembers you.", &"good")
	Saves.save_current()


func _process(delta: float) -> void:
	if _swing > 0.001:
		_swing *= exp(-delta * 0.8)
		_bell.rotation.x = sin(Time.get_ticks_msec() * 0.004) * 0.5 * _swing
