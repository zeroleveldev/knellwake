extends Control
## Title screen: continue, new game, slots, import.

var _panel: VBoxContainer


func _ready() -> void:
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("0a0c12"), Color("16272b"), Color("07080b")])
	g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(0, 1)
	bg.texture = tex
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override(&"separation", 10)
	centre.add_child(_panel)
	_home()


func _clear() -> void:
	for c in _panel.get_children():
		_panel.remove_child(c)
		c.queue_free()


func _centred(text: String, size: int, color := UiStyle.BONE) -> void:
	var l := UiStyle.label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(l)


func _home() -> void:
	_clear()
	_centred("KNELLWAKE", 76)
	_centred("The bell will not let you rest.", 20, UiStyle.VERDIGRIS)
	_panel.add_child(Control.new())
	var latest := -1
	var when := -1
	for i in Saves.SLOTS:
		if Saves.has_slot(i):
			var at := int(Saves.read(i).get("saved_at", 0))
			if at > when:
				when = at
				latest = i
	if latest >= 0:
		_panel.add_child(UiStyle.button("Continue", func() -> void: _load(latest), 340))
	var fresh := UiStyle.button("New Game", func() -> void: Game.set_state(Game.State.CREATING), 340)
	fresh.disabled = Saves.first_free() < 0
	_panel.add_child(fresh)
	_panel.add_child(UiStyle.button("Saved Worlds", _slots, 340))


func _load(slot: int) -> void:
	if not Game.load_game(slot):
		Events.toast.emit("That save could not be read.", &"bad")


func _slots() -> void:
	_clear()
	_centred("Saved Worlds", 34)
	for i in Saves.SLOTS:
		var row := HBoxContainer.new()
		_panel.add_child(row)
		var d := Saves.read(i) if Saves.has_slot(i) else {}
		if d.is_empty():
			var empty := UiStyle.button("Slot %d   empty" % [i + 1], func() -> void: pass, 420)
			empty.disabled = true
			row.add_child(empty)
			if OS.has_feature("web"):
				row.add_child(UiStyle.button("Import", SaveTransfer.pick.bind(i, _slots)))
			continue
		var c: Dictionary = d.character
		row.add_child(UiStyle.button("%s   level %d %s" % [c.name, c.level, DB.cls(StringName(c.cls)).get("name", "")], _load.bind(i), 420))
		row.add_child(UiStyle.button("Export", SaveTransfer.download.bind(i)))
		var del := UiStyle.button("Delete", func() -> void: pass)
		del.pressed.connect(func() -> void:
			if del.text == "Delete":
				del.text = "Sure?"
			else:
				Saves.delete(i)
				_slots())
		row.add_child(del)
	_panel.add_child(UiStyle.button("Back", _home, 340))
