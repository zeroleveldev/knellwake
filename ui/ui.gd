class_name GameUi
extends CanvasLayer
## Everything drawn over the game. Lives for the whole session and shows parts of itself by Game.state.

var hud := Hud.new()
var touch := TouchControls.new()
var _loading := Control.new()
var _load_text: Label
var _load_bar := ProgressBar.new()
var _toasts := VBoxContainer.new()
var _pause := CenterContainer.new()
var _death := CenterContainer.new()
var _screens := 0


func _ready() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	for c: Control in [hud, touch, _loading, _pause, _death, _toasts]:
		c.theme = UiStyle.theme()
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.process_mode = PROCESS_MODE_PAUSABLE
	touch.process_mode = PROCESS_MODE_PAUSABLE
	touch.menu_pressed.connect(toggle_pause)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 96)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_loading()
	_build_death()
	_pause.visible = false
	Events.toast.connect(toast)
	Events.location_discovered.connect(func(_id: String, title: String) -> void: toast("Discovered: " + title, &"good"))
	Events.leveled_up.connect(func(level: int) -> void: toast("Level %d" % level, &"good"))
	Events.ability_unlocked.connect(func(id: StringName) -> void: toast("New ability: " + String(DB.ability(id).name), &"good"))
	Events.biome_entered.connect(func(id: StringName) -> void:
		var b: Dictionary = preload("res://data/biomes.gd").ALL[id]
		toast(b.name, &"lore"))
	Events.player_died.connect(func() -> void: _death.visible = true)
	Events.player_respawned.connect(func() -> void: _death.visible = false)
	Settings.changed.connect(func(_k: StringName) -> void: _apply_state())
	Game.state_changed.connect(func(_s: int) -> void: _apply_state())
	_apply_state()


func _apply_state() -> void:
	var playing := Game.state == Game.State.PLAYING
	hud.visible = playing
	touch.visible = playing and Settings.is_touch()
	_loading.visible = Game.state == Game.State.LOADING
	if not playing:
		_pause.visible = false
		_death.visible = false
		get_tree().paused = false
	if is_instance_valid(Game.player):
		Game.player.read_hardware = not Settings.is_touch()


func _process(_delta: float) -> void:
	if Game.state == Game.State.LOADING and is_instance_valid(Game.world) and not Game.world.progress.is_connected(_on_progress):
		Game.world.progress.connect(_on_progress)


func _on_progress(f: float, text: String) -> void:
	_load_bar.value = f
	_load_text.text = text


func _unhandled_input(event: InputEvent) -> void:
	if Game.state == Game.State.PLAYING and event.is_action_pressed(&"pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Game.state == Game.State.PLAYING and not _pause.visible:
		toggle_pause()


func toggle_pause() -> void:
	_pause.visible = not _pause.visible
	get_tree().paused = _pause.visible
	if is_instance_valid(Game.player):
		Game.player.input.enabled = not _pause.visible
	if _pause.visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_build_pause()
	elif not Settings.is_touch():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func toast(text: String, kind: StringName = &"info") -> void:
	var big := kind == &"lore"
	var l := UiStyle.label(text, 34 if big else 20, {&"good": UiStyle.VERDIGRIS, &"bad": Color("e0675c")}.get(kind, UiStyle.BONE))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override(&"outline_size", 6)
	l.add_theme_color_override(&"font_outline_color", Color(UiStyle.INK, 0.9))
	_toasts.add_child(l)
	if _toasts.get_child_count() > 5:
		_toasts.get_child(0).queue_free()
	var t := l.create_tween()
	t.tween_interval(3.5 if big else 2.6)
	t.tween_property(l, ^"modulate:a", 0.0, 0.6)
	t.tween_callback(l.queue_free)


func _build_loading() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0a0c11")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(centre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 14)
	centre.add_child(col)
	_load_text = UiStyle.label("The sea withdraws", 26)
	_load_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_load_text)
	_load_bar.custom_minimum_size = Vector2(420, 8)
	_load_bar.max_value = 1.0
	_load_bar.show_percentage = false
	_load_bar.add_theme_stylebox_override(&"background", UiStyle.box(Color("1b1e26"), Color.TRANSPARENT, 0, 0))
	_load_bar.add_theme_stylebox_override(&"fill", UiStyle.box(UiStyle.VERDIGRIS, Color.TRANSPARENT, 0, 0))
	col.add_child(_load_bar)


func _build_death() -> void:
	_death.visible = false
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.add_child(UiStyle.label("THE BELL TOLLS FOR YOU", 54, Color("d8483c")))


func _build_pause() -> void:
	for c in _pause.get_children():
		c.queue_free()
	var panel := PanelContainer.new()
	_pause.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 8)
	panel.add_child(col)
	col.add_child(UiStyle.label("Paused", 30))
	col.add_child(UiStyle.button("Resume", toggle_pause, 380))
	col.add_child(UiStyle.button("Graphics: " + ["Low", "Medium", "High"][Settings.quality()], func() -> void:
		Settings.set_value(&"quality", (Settings.quality() + 1) % 3)
		_build_pause()))
	for s: Array in [["Look speed", &"touch_sensitivity" if Settings.is_touch() else &"mouse_sensitivity", 0.2, 3.0], ["Volume", &"vol_master", 0.0, 1.0]]:
		var row := HBoxContainer.new()
		var l := UiStyle.label(s[0], 18)
		l.custom_minimum_size.x = 130
		row.add_child(l)
		var slider := HSlider.new()
		slider.min_value = s[2]
		slider.max_value = s[3]
		slider.step = 0.05
		slider.value = Settings.get_value(s[1])
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size.y = 40
		slider.value_changed.connect(func(v: float) -> void: Settings.set_value(s[1], v))
		row.add_child(slider)
		col.add_child(row)
	col.add_child(UiStyle.button("Fullscreen", func() -> void:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)))
	col.add_child(UiStyle.button("Return to last Waybell", func() -> void:
		toggle_pause()
		if Game.player.in_combat():
			toast("Not while something is hunting you.", &"bad")
		else:
			Game.player.respawn()))
	col.add_child(UiStyle.button("Export save", func() -> void:
		Saves.save_current()
		SaveTransfer.download(Game.slot)))
	col.add_child(UiStyle.button("Save and quit to title", Game.to_title))
