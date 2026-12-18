class_name CharacterScreen
extends UiScreen
## Who you are and every number behind it. Payload: {}.

var _picked := &"might"
var _view := ModelView.new()
var _text := UiStyle.rich("", 15)
var _rows := UiStyle.column(2)
var _why := UiStyle.para("", 15, UiStyle.DIM)
var _look := ""


func _init() -> void:
	in_book = true


func _build() -> void:
	_look = ""
	var cols := columns()
	body.add_child(cols)
	_view = ModelView.new()
	UiStyle.tall(_view)
	if not UiStyle.compact:
		_view.custom_minimum_size.x = 260
		cols.add_child(_view)
	_text = UiStyle.rich("", 15)
	var who := list("who", _text)
	var who_box := UiStyle.panel(who, UiStyle.pick(14, 9))
	UiStyle.wide(who_box, 0.85)
	cols.add_child(who_box)
	var right := UiStyle.column(6)
	UiStyle.wide(right, 1.1)
	_rows = UiStyle.column(2)
	right.add_child(list("stats", _rows))
	_why = UiStyle.para("", 15, UiStyle.VERDIGRIS)
	_why.custom_minimum_size.y = UiStyle.pick(44, 40)
	right.add_child(_why)
	cols.add_child(right)


func _refresh() -> void:
	var c := Game.character
	var r := DB.race(c.race)
	var k := DB.cls(c.cls)
	if not UiStyle.compact and _look != str(c.equipment.hash()):
		_look = str(c.equipment.hash())
		_view.show_character(c)
	var t := "[font_size=24]%s[/font_size]\n%s\n" % [c.name, UiStyle.tag("Level %d %s %s" % [c.level, r.name, k.name], UiStyle.BRASS)]
	if c.level < CharacterData.MAX_LEVEL:
		t += UiStyle.tag("%s of %s experience to level %d" % [UiStyle.number(c.xp), UiStyle.number(CharacterData.xp_to_next(c.level)), c.level + 1], UiStyle.DIM) + "\n"
	else:
		t += UiStyle.tag("The highest level there is", UiStyle.DIM) + "\n"
	t += "\nDamage per second  %s\nToughness  %s\n" % [UiStyle.tag(UiStyle.number(StatView.attack_rating(c)), Color.WHITE), UiStyle.tag(UiStyle.number(StatView.toughness(c)), Color.WHITE)]
	t += "\n%s\n%s\n" % [UiStyle.tag(k.resource.name, k.resource.color), LoreText.RESOURCES[c.cls]]
	t += "\n%s\n%s\n" % [UiStyle.tag(r.name, UiStyle.BRASS), "\n".join(LoreText.traits(c.race))]
	var buffs := _buffs()
	if buffs != "":
		t += "\n%s\n%s\n" % [UiStyle.tag("On you now", UiStyle.BRASS), buffs]
	var l := c.stats_log
	t += "\n%s\n%d slain   %d deaths   %d bounties" % [UiStyle.tag("So far", UiStyle.BRASS), int(l.get("kills", 0)), int(l.get("deaths", 0)), int(l.get("bounties", 0))]
	_text.text = t
	UiStyle.clear(_rows)
	var odd := false
	for g: Array in StatView.GROUPS:
		var head := UiStyle.label(g[0], 16, UiStyle.BRASS)
		_rows.add_child(head)
		for s: Array in g[1]:
			var v := StatView.value(c, s[0], s[1])
			if absf(v) < 0.0005 and g[0] != "Attributes":
				continue # nothing to say about it
			odd = not odd
			var row := StatRow.new()
			row.line = StatBlock.STATS[s[0]] if s[0] != &"max_resource" else "Maximum %s" % k.resource.name
			if s[0] == &"resource_regen":
				row.line = "%s per Second" % k.resource.name
			row.value = StatView.text(s[1], v)
			row.shade = odd
			row.on = s[0] == _picked
			row.pressed.connect(_explain.bind(s[0], s[2], row))
			_rows.add_child(row)
			if s[0] == _picked:
				_why.text = s[2]


func _buffs() -> String:
	if not is_instance_valid(Game.player):
		return ""
	var out := PackedStringArray()
	for b: Dictionary in BuffInfo.list(Game.player):
		if b.good and b.desc != "":
			out.append("%s: %s" % [b.name, b.desc])
	return "\n".join(out)


func _explain(stat: StringName, why: String, row: StatRow) -> void:
	_picked = stat
	_why.text = why
	for r in _rows.get_children():
		if r is StatRow:
			r.on = r == row
			r.queue_redraw()


class StatRow extends Button:
	var line := ""
	var value := ""
	var shade := false
	var on := false

	func _init() -> void:
		flat = true
		custom_minimum_size.y = 32 # text rows; the whole width is the target
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var f := get_theme_default_font()
		if on or shade:
			draw_rect(Rect2(Vector2.ZERO, size), Color("1c3a35") if on else Color(1, 1, 1, 0.03))
		draw_string(f, Vector2(10, size.y * 0.5 + 6), line, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.7, 16, UiStyle.BONE)
		draw_string(f, Vector2(10, size.y * 0.5 + 6), value, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 22, 16, Color.WHITE)
