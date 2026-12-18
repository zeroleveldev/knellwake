class_name ModelView
extends TextureRect
## A lit stage with one model. Drag to turn it. Rendered at the window's real resolution, whatever the interface scale.

var spin := 0.0 ## radians per second when nobody is touching it
var zoom := 1.0
var look_height := 0.98
var _vp := SubViewport.new()
var _stage := Node3D.new()
var _cam := Camera3D.new()
var _model: Node3D
var _turn := 0.0
var _held := false


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.size = Vector2i(64, 64)
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)
	_vp.add_child(_stage)
	_cam.fov = 30.0
	_stage.add_child(_cam)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.6, PI - 0.6, 0)
	key.light_color = Color("ffe3b8")
	key.light_energy = 1.25
	_stage.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.6, 2.4, 1.8)
	rim.light_color = UiStyle.VERDIGRIS
	rim.light_energy = 3.0
	_stage.add_child(rim)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("7d8c96")
	env.ambient_light_energy = 0.75
	we.environment = env
	_stage.add_child(we)
	var disc := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.8
	c.bottom_radius = 0.88
	c.height = 0.16
	c.radial_segments = 28
	disc.mesh = c
	disc.position.y = -0.08
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("33373a")
	m.roughness = 1.0
	disc.material_override = m
	_stage.add_child(disc)


func _ready() -> void:
	texture = _vp.get_texture()
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	if size.x < 2.0 or size.y < 2.0 or not is_inside_tree():
		return
	var k := minf(2.0, get_viewport().get_screen_transform().get_scale().x)
	_vp.size = Vector2i((size * k).max(Vector2(16, 16)))
	# Keep the whole body in frame in narrow boxes too.
	var d := 4.6 * maxf(1.0, 0.52 * size.y / size.x) / zoom
	_cam.look_at_from_position(Vector3(0.0, look_height + 0.35, -d), Vector3(0, look_height, 0))


func show_model(m: Node3D) -> void:
	if _model:
		_model.queue_free()
	_model = m
	m.rotation.y = _turn
	_stage.add_child(m)


func show_character(c: CharacterData) -> void:
	show_model(PreviewModel.build(c.race, c.cls, c.appearance, c.equipment))


func frame(height: float, p_zoom: float) -> void:
	look_height = height
	zoom = p_zoom
	_fit()


func _process(delta: float) -> void:
	if spin != 0.0 and not _held and is_visible_in_tree():
		_turn += spin * delta
		if _model:
			_model.rotation.y = _turn


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_held = event.pressed
	elif event is InputEventMouseMotion and _held:
		_turn += event.relative.x * 0.012
		if _model:
			_model.rotation.y = _turn
		accept_event()
