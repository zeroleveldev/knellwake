extends Control
## Title screen: continue, new game, saved worlds, settings. New Game stays at 57% of the height, where tools/web/smoke.mjs clicks.

const WIDTH := 320.0
var _panel: VBoxContainer
var _art := TitleArt.new()


func _ready() -> void:
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_art)
	_panel = UiStyle.column(8)
	add_child(_panel)
	resized.connect(_home)
	_home()


func _ui() -> GameUi:
	return get_tree().root.find_children("*", "GameUi", true, false).front() as GameUi


func _home() -> void:
	UiStyle.clear(_panel)
	_art.words = true
	var latest := -1
	var when := -1
	var who := {}
	for i in Saves.SLOTS:
		if Saves.has_slot(i):
			var d := Saves.read(i)
			if int(d.get("saved_at", 0)) > when:
				when = int(d.get("saved_at", 0))
				latest = i
				who = d.get("character", {})
	var first := 0
	if latest >= 0 and not who.is_empty():
		first = 1
		_panel.add_child(UiStyle.button("Continue as %s, level %d" % [who.name, who.level], load_slot.bind(latest), WIDTH))
	var fresh := UiStyle.button("New Game", func() -> void: Game.set_state(Game.State.CREATING), WIDTH)
	fresh.disabled = Saves.first_free() < 0
	_panel.add_child(fresh)
	_panel.add_child(UiStyle.button("Saved Worlds", _slots, WIDTH))
	_panel.add_child(UiStyle.button("Settings", func() -> void:
		if _ui():
			_ui().open(&"settings"), WIDTH))
	var line := UiStyle.TOUCH + 8.0
	_panel.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	_panel.position = Vector2((size.x - WIDTH) * 0.5, size.y * 0.571 - UiStyle.TOUCH * 0.5 - first * line)
	_panel.size = Vector2(WIDTH, 0)


func load_slot(slot: int) -> void:
	if not Game.load_game(slot):
		Events.toast.emit("That save could not be read.", &"bad")


func _slots() -> void:
	UiStyle.clear(_panel)
	_art.words = false
	var w := minf(760.0, size.x - 60.0)
	_panel.position = Vector2((size.x - w) * 0.5, UiStyle.pick(70, 10))
	_panel.size = Vector2(w, size.y - UiStyle.pick(140, 20))
	_panel.add_child(UiStyle.heading("Saved Worlds", int(UiStyle.pick(34, 24))))
	var rows := UiStyle.column(6)
	_panel.add_child(UiStyle.scroll(rows))
	for i in Saves.SLOTS:
		var row := UiStyle.row(6)
		rows.add_child(row)
		var d := Saves.read(i) if Saves.has_slot(i) else {}
		var e := ListEntry.new()
		row.add_child(e)
		if d.is_empty():
			e.line = "Empty" if not Saves.has_slot(i) else "Unreadable save"
			e.disabled = true
			if OS.has_feature("web") and not Saves.has_slot(i):
				row.add_child(UiStyle.button("Import", SaveTransfer.pick.bind(i, _slots), 92))
			continue
		var c: Dictionary = d.character
		var cls := DB.cls(StringName(c.cls))
		e.line = "%s" % c.name
		e.small = "Level %d %s %s" % [int(c.level), DB.race(StringName(c.race)).get("name", ""), cls.get("name", "")]
		e.right = _ago(int(d.get("saved_at", 0)))
		e.right_color = UiStyle.DIM
		e.action = load_slot.bind(i)
		e.paint = func(on: CanvasItem, r: Rect2) -> void: AbilityText.paint(on, r, DB.ability(StringName(cls.abilities[0])))
		row.add_child(UiStyle.button("Export", SaveTransfer.download.bind(i), 92))
		row.add_child(UiStyle.button("Delete", func() -> void:
			_ui().confirm("Delete %s?" % c.name, "This world and everything in it will be gone. This cannot be undone.", "Delete", func() -> void:
				Saves.delete(i)
				_slots()), 92))
	_panel.add_child(UiStyle.button("Back", _home, 160))


static func _ago(at: int) -> String:
	var s := int(Time.get_unix_time_from_system()) - at
	if at <= 0:
		return ""
	if s < 3600:
		return "%d min ago" % maxi(1, s / 60)
	return "%d h ago" % (s / 3600) if s < 86400 else "%d days ago" % (s / 86400)
