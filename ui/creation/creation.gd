extends Control
## Character creation: people, calling, looks and name beside a live model. Wake stays in the bottom right corner, where
## tools/web/smoke.mjs clicks.

const NAMES: Array[String] = ["Corvane", "Ysolde", "Brannoc", "Merewen", "Tolliver", "Isaude", "Harrow", "Nessa", "Orrin", "Veyra", "Aldous", "Sennet", "Maren", "Odric", "Thessaly", "Wick", "Garrow", "Elsbeth"]
const SKIN := {
	&"human": ["f0cdb0", "d9a27c", "b57a52", "8a5638", "5e3a27", "3d2619"], &"elf": ["f2dcc8", "dcb794", "b98f6c", "8d9a86", "6a5a6e", "4a3a35"], &"dwarf": ["e8b898", "cf8f6a", "a96845", "7c4a30", "5a3524", "96837a"],
	&"stoneborn": ["7d7f82", "5c6064", "8c8272", "6f5a4a", "465058", "a39c90"], &"fenn": ["6f9a82", "4f8f6a", "8aa05a", "5a7f94", "a08a56", "3f5f52"], &"ashkin": ["8f5048", "6a2f2a", "4a2a30", "a8705a", "3a3034", "7a4a5e"],
}
const HAIR: Array[String] = ["1f1712", "4a2f1c", "8a5a2c", "c9a35c", "d8d0c0", "7c2a16", "3c4a52", "39524a"]
const CLOTH: Array[String] = ["4a4038", "5c2f2a", "2f4a44", "3a4460", "5a5230", "4a3450", "2a2c32", "7a6a50"]
const GLOW: Array[String] = ["4fd6b0", "8fd8ff", "ffd07a", "ff7a4a", "c79aff", "b6ff8a"]
var race := &"human"
var cls := &"vanguard"
var looks := {}
var tab := 0
var _name := LineEdit.new()
var _view := ModelView.new()
var _body := MarginContainer.new()
var _tabs := UiStyle.row(6)
var _outer := SafeArea.new()
var _main: HBoxContainer


func _ready() -> void:
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	race = DB.Races.ALL.keys()[0]
	cls = DB.Classes.ALL.keys()[0]
	var bg := TitleArt.new()
	bg.words = false
	bg.modulate = Color(0.75, 0.75, 0.75)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	_name.placeholder_text = "Name"
	_name.max_length = 18
	_name.text = NAMES.pick_random()
	_view.spin = 0.3
	_outer.pad = 6
	add_child(_outer)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	for n: Control in [_name, _view, _body, _tabs]:
		if n.get_parent():
			n.get_parent().remove_child(n)
	if _main:
		_main.queue_free()
	_main = UiStyle.row(int(UiStyle.pick(12, 6)))
	_outer.add_child(_main)
	var left := UiStyle.column(6)
	UiStyle.wide(left, 0.72)
	_main.add_child(left)
	UiStyle.tall(_view)
	left.add_child(_view)
	var turn := UiStyle.row(8)
	turn.alignment = BoxContainer.ALIGNMENT_CENTER
	turn.add_child(UiStyle.button("Surprise me", surprise, 150))
	left.add_child(turn)
	var side := UiStyle.column(int(UiStyle.pick(10, 5)))
	UiStyle.wide(side)
	_main.add_child(side)
	if not UiStyle.compact:
		side.add_child(UiStyle.heading("Who does the bell wake?", 28))
	side.add_child(_tabs)
	UiStyle.tall(_body)
	side.add_child(_body)
	# The footer stays on screen however long the text above gets.
	var foot := UiStyle.row(8)
	foot.add_child(UiStyle.button("Back", func() -> void: Game.set_state(Game.State.TITLE), 90))
	UiStyle.wide(_name)
	_name.custom_minimum_size.y = UiStyle.TOUCH
	foot.add_child(_name)
	var go := UiStyle.button("Wake", _begin, UiStyle.pick(190, 130))
	for s: Array in [[&"normal", "1c3a35"], [&"hover", "28524a"]]:
		go.add_theme_stylebox_override(s[0], UiStyle.box(Color(s[1]), UiStyle.VERDIGRIS, 1))
	foot.add_child(go)
	side.add_child(foot)
	show_tab(tab)
	_dress()


func show_tab(i: int) -> void:
	tab = i
	UiStyle.clear(_tabs)
	var names := ["People", "Calling", "Looks"]
	for k in 3:
		var b := UiStyle.toggle(names[k], k == i, func(_on: bool) -> void: show_tab(k))
		UiStyle.wide(b)
		_tabs.add_child(b)
	UiStyle.clear(_body)
	match i:
		0: _pair(DB.Races.ALL, race, func(id: StringName) -> void: _set_race(id), _race_text())
		1: _pair(DB.Classes.ALL, cls, func(id: StringName) -> void: cls = id, _class_text())
		2: _looks()


func _set_race(id: StringName) -> void:
	race = id
	looks.clear() # colours and styles belong to a people


## Choices on the left, what they mean on the right.
func _pair(table: Dictionary, now: StringName, choose: Callable, text: String) -> void:
	var row := UiStyle.row(int(UiStyle.pick(10, 6)))
	_body.add_child(row)
	var col := UiStyle.column(int(UiStyle.pick(6, 4)))
	for id: StringName in table:
		var b := UiStyle.toggle(table[id].name, id == now, func(_on: bool) -> void:
			choose.call(id)
			show_tab(tab)
			_dress(), UiStyle.pick(168, 134))
		col.add_child(b)
	var s := UiStyle.scroll(col)
	s.size_flags_horizontal = SIZE_FILL
	s.custom_minimum_size.x = UiStyle.pick(180, 146)
	row.add_child(s)
	row.add_child(UiStyle.wide(UiStyle.panel(UiStyle.scroll(UiStyle.rich(text, int(UiStyle.pick(17, 16)))), UiStyle.pick(16, 10), Color(UiStyle.INK, 0.9))))


func _race_text() -> String:
	var r := DB.race(race)
	var t := "[font_size=23]%s[/font_size]\n[i]%s[/i]\n" % [UiStyle.tag(r.name, UiStyle.VERDIGRIS), r.blurb]
	t += "\n%s\n" % UiStyle.tag("Born with", UiStyle.BRASS)
	for l in LoreText.traits(race):
		t += l + "\n"
	return t + "\n" + UiStyle.tag("Any people can follow any calling.", UiStyle.DIM)


func _class_text() -> String:
	var c := DB.cls(cls)
	var t := "[font_size=23]%s[/font_size]   %s\n[i]%s[/i]\n" % [UiStyle.tag(c.name, UiStyle.VERDIGRIS), UiStyle.tag(LoreText.DIFFICULTY[cls], UiStyle.DIM), c.blurb]
	t += "\n%s  %s\n" % [UiStyle.tag(c.resource.name, Color(c.resource.color).lightened(0.25)), LoreText.RESOURCES[cls]]
	t += "\n%s\n%s\n" % [UiStyle.tag("Strong", UiStyle.BRASS), "\n".join(LoreText.STRENGTHS[cls])]
	t += "\n%s\n%s\n" % [UiStyle.tag("Weak", UiStyle.BRASS), "\n".join(LoreText.WEAKNESSES[cls])]
	t += "\n%s\n" % UiStyle.tag("Paths", UiStyle.BRASS)
	for p: Array in DB.Talents.PATHS[cls]:
		t += "%s  %s\n" % [p[0], UiStyle.tag(p[1], UiStyle.DIM)]
	t += "\n%s" % UiStyle.tag("First abilities", UiStyle.BRASS)
	for id: Variant in c.abilities.slice(0, 2):
		t += "\n%s  %s" % [DB.ability(StringName(id)).name, UiStyle.tag(DB.ability(StringName(id)).desc, UiStyle.DIM)]
	return t


func _looks() -> void:
	var col := UiStyle.column(int(UiStyle.pick(14, 8)))
	var n := PreviewModel.hair_count(race)
	if n > 1:
		var row := UiStyle.flow(6)
		for i in n:
			row.add_child(UiStyle.toggle(str(i + 1), int(looks.get("hair", 0)) == i, func(_on: bool) -> void: _look("hair", i), UiStyle.TOUCH))
		_group(col, LoreText.HAIR_WORD[race], row)
	_swatches(col, "Skin", "skin_color", SKIN[race])
	if race != &"fenn":
		_swatches(col, LoreText.HAIR_WORD[race] + " colour", "hair_color", HAIR)
	_swatches(col, "Cloth", "cloth_color", CLOTH)
	_swatches(col, "Eyes and marks", "glow_color", GLOW)
	_body.add_child(UiStyle.panel(UiStyle.scroll(col), UiStyle.pick(16, 10), Color(UiStyle.INK, 0.9)))


func _group(col: Control, text: String, row: Control) -> void:
	var g := UiStyle.column(4)
	g.add_child(UiStyle.label(text, 16, UiStyle.BRASS))
	g.add_child(row)
	col.add_child(g)


func _swatches(col: Control, text: String, key: String, colors: Array) -> void:
	var row := UiStyle.flow(6)
	row.add_child(_swatch(key, null))
	for c: String in colors:
		row.add_child(_swatch(key, Color(c)))
	_group(col, text, row)


func _swatch(key: String, color: Variant) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2.ONE * UiStyle.TOUCH
	b.mouse_filter = MOUSE_FILTER_PASS
	var on: bool = looks.get(key) == color
	var fill := color as Color if color != null else Color("16181e")
	for s: StringName in [&"normal", &"hover", &"pressed"]:
		b.add_theme_stylebox_override(s, UiStyle.box(fill, Color.WHITE if on else Color(UiStyle.BRASS, 0.5), 3 if on else 1))
	if color == null:
		b.draw.connect(func() -> void: Glyph.draw(b, "person", Rect2(Vector2.ZERO, b.size).grow(-13), UiStyle.DIM))
		b.tooltip_text = "Natural"
	b.pressed.connect(_look.bind(key, color))
	return b


func _look(key: String, v: Variant) -> void:
	if v == null:
		looks.erase(key)
	else:
		looks[key] = v
	show_tab(tab)
	_dress()


func surprise() -> void:
	_set_race(DB.Races.ALL.keys().pick_random())
	cls = DB.Classes.ALL.keys().pick_random()
	looks = {"hair": randi() % PreviewModel.hair_count(race), "skin_color": Color(SKIN[race].pick_random()), "cloth_color": Color(CLOTH.pick_random())}
	if race != &"fenn":
		looks["hair_color"] = Color(HAIR.pick_random())
	if randf() < 0.5:
		looks["glow_color"] = Color(GLOW.pick_random())
	_name.text = NAMES.pick_random()
	show_tab(tab)
	_dress()


func _dress() -> void:
	_view.show_model(PreviewModel.build(race, cls, looks))


func _begin() -> void:
	var slot := Saves.first_free()
	if slot < 0:
		Events.toast.emit("Every slot is taken. Delete a world first.", &"bad")
		return
	var who := _name.text.strip_edges()
	Game.new_game(slot, CharacterData.create(who if who else "Wakebound", race, cls, looks))
