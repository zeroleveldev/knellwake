class_name SettingsScreen
extends UiScreen
## Every setting and key binding. Works from the title screen too. Payload: {tab?: game | graphics | sound | controls}.

const TABS := [["game", "Game"], ["graphics", "Graphics"], ["sound", "Sound"], ["controls", "Controls"]]
const ACTION_WORDS := {&"move_forward": "Forward", &"move_back": "Back", &"move_left": "Left", &"move_right": "Right", &"sprint": "Sprint", &"dodge": "Dodge", &"jump": "Jump", &"light_attack": "Light attack", &"heavy_attack": "Heavy attack",
	&"block": "Guard and parry", &"lock_on": "Lock on", &"interact": "Interact", &"ability_1": "Ability 1", &"ability_2": "Ability 2", &"ability_3": "Ability 3", &"ability_4": "Ability 4", &"ability_5": "Ability 5",
	&"flask": "Flask", &"mount": "Mount", &"inventory": "Bag", &"talents": "Talents", &"journal": "Journal", &"map": "Map", &"character": "Character", &"pause": "Menu"}
static var _tab := "game"
var waiting := &"" ## the action that takes the next key
var _rows := UiStyle.column(6)
var _later: Array = []


func _init() -> void:
	title = "Settings"
	show_purse = false


func _build() -> void:
	if payload.has("tab"):
		_tab = payload.tab
		payload.erase("tab")
	var cols := UiStyle.column(8)
	body.add_child(cols)
	var bar := UiStyle.row(6)
	for t: Array in TABS:
		UiStyle.wide(bar_add(bar, UiStyle.toggle(t[1], t[0] == _tab, func(_on: bool) -> void:
			_tab = t[0]
			waiting = &""
			_scrolls.clear()
			rebuild())))
	cols.add_child(bar)
	_rows = UiStyle.column(int(UiStyle.pick(6, 4)))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override(&"margin_right", 14)
	pad.add_child(_rows)
	cols.add_child(list("rows", pad))


static func bar_add(bar: Control, b: Control) -> Control:
	bar.add_child(b)
	return b


func _refresh() -> void:
	UiStyle.clear(_rows)
	match _tab:
		"game":
			slider("Interface size", &"ui_scale", 0.8, 1.4, 0.05, "%d%%", 100.0, true)
			slider("Field of view", &"fov", 50.0, 95.0, 1.0, "%d")
			slider("Camera distance", &"camera_distance", 2.8, 7.5, 0.1, "%.1f m")
			slider("Camera shake", &"camera_shake", 0.0, 1.5, 0.05, "%d%%", 100.0)
			check("Damage numbers", &"damage_numbers")
			check("Pick up items by walking near", &"auto_loot")
			check("Hold to sprint", &"hold_to_sprint")
			choice("Touch controls", &"touch_controls", [-1, 1, 0], ["Automatic", "On", "Off"])
			if Game.state == Game.State.PLAYING:
				line("First steps", UiStyle.button("Show hints again", func() -> void:
					Game.world_state.vars.erase("hints")
					ui.toast("Hints will appear again.", &"good")))
			if not OS.has_feature("mobile"):
				line("Full screen", UiStyle.button("Switch", toggle_fullscreen))
		"graphics":
			choice("Quality", &"quality", [-1, 0, 1, 2], ["Automatic", "Low", "Medium", "High"])
			slider("Render scale", &"render_scale", 0.5, 1.0, 0.05, "%d%%", 100.0)
			slider("View distance", &"view_distance", 0.5, 1.5, 0.05, "%d%%", 100.0)
			check("Shadows", &"shadows")
			choice("Frame limit", &"fps_limit", [0, 30, 60, 120], ["None", "30", "60", "120"])
			check("Show frame rate", &"show_fps")
		"sound":
			for s: Array in [["Everything", &"vol_master"], ["Music", &"vol_music"], ["Effects", &"vol_sfx"], ["Surroundings", &"vol_ambience"]]:
				slider(s[0], s[1], 0.0, 1.0, 0.05, "%d%%", 100.0)
		"controls":
			slider("Mouse speed", &"mouse_sensitivity", 0.2, 3.0, 0.05, "%.2f")
			slider("Touch camera speed", &"touch_sensitivity", 0.2, 3.0, 0.05, "%.2f")
			check("Invert vertical look", &"invert_y")
			_rows.add_child(UiStyle.para("Choose an action, then press the key or mouse button for it. If that key was taken, the two swap. Escape cancels.", 15, UiStyle.DIM))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override(&"h_separation", 20)
			grid.add_theme_constant_override(&"v_separation", 4)
			for a: StringName in Settings.BINDINGS:
				var row := UiStyle.row(8)
				UiStyle.wide(row)
				var l := UiStyle.label(ACTION_WORDS.get(a, String(a)), 16)
				l.clip_text = true
				row.add_child(UiStyle.wide(l))
				var b := UiStyle.button("press a key" if waiting == a else Settings.binding_label(a), listen.bind(a), UiStyle.pick(150, 118))
				b.focus_mode = FOCUS_NONE
				if waiting == a:
					b.add_theme_color_override(&"font_color", UiStyle.VERDIGRIS)
				row.add_child(b)
				grid.add_child(row)
			_rows.add_child(grid)
			_rows.add_child(UiStyle.button("Reset all keys", func() -> void:
				ui.confirm("Reset all keys?", "Every action goes back to its first key.", "Reset", func() -> void:
					Settings.reset_bindings()
					touch_up())))


func line(text: String, control: Control) -> void:
	var row := UiStyle.row(12)
	var l := UiStyle.label(text, 17)
	l.custom_minimum_size.x = UiStyle.pick(300, 220)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(l)
	row.add_child(control)
	_rows.add_child(row)


func slider(text: String, key: StringName, low: float, high: float, step: float, format: String, shown := 1.0, on_release := false) -> void:
	var box := UiStyle.row(12)
	UiStyle.wide(box)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = float(Settings.get_value(key))
	s.custom_minimum_size = Vector2(120, UiStyle.TOUCH)
	s.size_flags_vertical = SIZE_FILL
	UiStyle.wide(s)
	var v := UiStyle.label("", 16, UiStyle.BRASS)
	v.custom_minimum_size.x = 64
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	var say := func() -> void: v.text = format % (s.value * shown)
	say.call()
	s.value_changed.connect(func(x: float) -> void:
		say.call()
		if not on_release:
			Settings.set_value(key, x))
	if on_release: # resizing the interface under a moving thumb would pull the slider away
		s.drag_ended.connect(func(_c: bool) -> void: Settings.set_value(key, s.value))
	box.add_child(s)
	box.add_child(v)
	line(text, box)


func check(text: String, key: StringName) -> void:
	choice(text, key, [true, false], ["On", "Off"])


func choice(text: String, key: StringName, values: Array, words: Array) -> void:
	var box := UiStyle.flow(5)
	UiStyle.wide(box)
	for i in values.size():
		box.add_child(UiStyle.toggle(words[i], Settings.get_value(key) == values[i], func(_on: bool) -> void:
			Settings.set_value(key, values[i])
			touch_up(), UiStyle.pick(100, 74)))
	line(text, box)


static func toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func listen(action: StringName) -> void:
	waiting = action
	touch_up()


func _input(event: InputEvent) -> void:
	if waiting == &"" or not visible:
		return
	var key := event as InputEventKey
	var mouse := event as InputEventMouseButton
	if not (key and key.pressed and not key.echo) and not (mouse and mouse.pressed):
		return
	get_viewport().set_input_as_handled()
	var action := waiting
	waiting = &""
	touch_up()
	if key and key.physical_keycode == KEY_ESCAPE and action != &"pause" or key and key.keycode == KEY_ESCAPE and action != &"pause":
		return
	var other := Settings.rebind(action, event)
	if other != &"":
		ui.toast("%s is now on %s." % [ACTION_WORDS.get(other, other), Settings.binding_label(other)])
