extends Control
## Character creation: race, class and name beside a live model.

var _race := &"human"
var _cls := &"vanguard"
var _name := LineEdit.new()
var _info := RichTextLabel.new()
var _races := GridContainer.new()
var _classes := GridContainer.new()
var _stage: Node3D
var _visual: Node3D


func _ready() -> void:
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color("0c0f14")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(row)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(view)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	view.add_child(vp)
	_build_stage(vp)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 600
	row.add_child(side)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	side.add_child(scroll)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	panel.add_child(col)
	col.add_child(UiStyle.label("Who does the bell wake?", 28))
	col.add_child(UiStyle.label("People", 16, UiStyle.BRASS))
	_fill(_races, DB.Races.ALL, func(id: StringName) -> void: _race = id, col)
	col.add_child(UiStyle.label("Calling", 16, UiStyle.BRASS))
	_fill(_classes, DB.Classes.ALL, func(id: StringName) -> void: _cls = id, col)
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.add_theme_color_override(&"default_color", UiStyle.BONE)
	_info.custom_minimum_size.y = 170
	col.add_child(_info)
	# The footer stays on screen however long the text above gets.
	var buttons := HBoxContainer.new()
	side.add_child(buttons)
	_name.placeholder_text = "Name"
	_name.max_length = 18
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	buttons.add_child(UiStyle.button("Back", func() -> void: Game.set_state(Game.State.TITLE), 110))
	buttons.add_child(_name)
	var go := UiStyle.button("Wake", _begin, 200)
	buttons.add_child(go)
	_refresh()


func _fill(grid: GridContainer, table: Dictionary, choose: Callable, parent: Node) -> void:
	grid.columns = 3
	parent.add_child(grid)
	var group := ButtonGroup.new()
	for id: StringName in table:
		var b := UiStyle.button(table[id].name, func() -> void:
			choose.call(id)
			_refresh(), 178)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = id in [_race, _cls]
		grid.add_child(b)


func _build_stage(vp: SubViewport) -> void:
	_stage = Node3D.new()
	vp.add_child(_stage)
	var cam := Camera3D.new()
	cam.fov = 34
	_stage.add_child(cam)
	cam.look_at_from_position(Vector3(0.5, 1.5, -5.0), Vector3(0, 1.0, 0))
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.6, PI - 0.6, 0)
	key.light_color = Color("ffe3b8")
	_stage.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.6, 2.4, 1.8)
	rim.light_color = UiStyle.VERDIGRIS
	rim.light_energy = 3.0
	_stage.add_child(rim)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("10161b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a6a74")
	env.ambient_light_energy = 0.6
	we.environment = env
	_stage.add_child(we)
	Waybell._box(Vector3(3, 0.2, 3), Vector3(0, -0.1, 0), Waybell._mat(Color("3a3d3c")), _stage)


func _refresh() -> void:
	var r := DB.race(_race)
	var c := DB.cls(_cls)
	var traits := ""
	for m: Dictionary in r.get("mods", []):
		traits += "\n  " + StatBlock.describe(m)
	var text := "[color=#4fd6b0]%s[/color]  %s%s\n\n[color=#4fd6b0]%s[/color]  %s\n" % [r.name, r.blurb, traits, c.name, c.blurb]
	for id: StringName in c.abilities.slice(0, 2):
		text += "\n[color=#b08d4c]%s[/color]  %s" % [DB.ability(id).name, DB.ability(id).desc]
	_info.text = text
	if _visual:
		_visual.queue_free()
	_visual = PreviewModel.build(_race, _cls)
	_stage.add_child(_visual)


func _process(delta: float) -> void:
	if _visual:
		_visual.rotation.y += delta * 0.35


func _begin() -> void:
	var slot := Saves.first_free()
	if slot < 0:
		return
	var who := _name.text.strip_edges()
	Game.new_game(slot, CharacterData.create(who if who else "Wakebound", _race, _cls))
