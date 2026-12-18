class_name TalentScreen
extends UiScreen
## Three paths of nine nodes. Payload: {}.

static var _picked := {} ## class -> talent id, so the screen reopens where it was
var _tree: TalentTree
var _card := UiStyle.rich("", 15)
var _foot := UiStyle.flow()
var _points := UiStyle.heading("", 18, UiStyle.VERDIGRIS)


func _init() -> void:
	in_book = true


func _build() -> void:
	var c := Game.character
	if not _picked.has(c.cls):
		_picked[c.cls] = DB.talents(c.cls).keys()[0]
	var cols := columns()
	body.add_child(cols)
	_tree = TalentTree.new()
	_tree.character = c
	_tree.picked = _picked[c.cls]
	_tree.chosen.connect(func(t: StringName, twice: bool) -> void:
		_picked[c.cls] = t
		if twice:
			learn(t)
		else:
			_refresh())
	var left := list("tree", _tree)
	UiStyle.wide(left, 1.0)
	cols.add_child(left)
	var right := UiStyle.column(8)
	right.custom_minimum_size.x = UiStyle.pick(340, 262)
	_points = UiStyle.heading("", 18, UiStyle.VERDIGRIS)
	_card = UiStyle.rich("", int(UiStyle.pick(16, 15)))
	_foot = UiStyle.flow()
	right.add_child(_points)
	right.add_child(list("card", _card))
	right.add_child(_foot)
	cols.add_child(UiStyle.panel(right, UiStyle.pick(14, 8)))


func _refresh() -> void:
	var c := Game.character
	var free := c.talent_points_free()
	_points.text = "%d %s to spend" % [free, "point" if free == 1 else "points"]
	_points.add_theme_color_override(&"font_color", UiStyle.VERDIGRIS if free > 0 else UiStyle.DIM)
	_tree.picked = _picked[c.cls]
	_tree.refresh()
	var t: Dictionary = DB.talents(c.cls)[_picked[c.cls]]
	var rank := int(c.talents.get(t.id, 0))
	var out := "[font_size=21]%s[/font_size]\n%s\n\n%s\n" % [t.name, UiStyle.tag("%s   rank %d of %d" % [DB.Talents.PATHS[c.cls][int(t.path)][0], rank, int(t.max_rank)], UiStyle.BRASS), t.desc]
	if rank > 0:
		out += "\n%s\n%s\n" % [UiStyle.tag("You have", UiStyle.BRASS), "\n".join(AbilityText.talent_lines(t, rank))]
	if rank < int(t.max_rank):
		out += "\n%s\n%s\n" % [UiStyle.tag("Next rank" if rank > 0 else "First rank", UiStyle.VERDIGRIS), "\n".join(AbilityText.talent_lines(t, rank + 1))]
	for r in needs(t, c):
		out += "\n" + UiStyle.tag(r, UiStyle.BAD)
	_card.text = out
	UiStyle.clear(_foot)
	if rank < int(t.max_rank):
		var b := UiStyle.button("Learn", learn.bind(StringName(t.id)), UiStyle.pick(140, 100))
		b.disabled = not c.can_learn(t.id)
		_foot.add_child(b)
	var re := UiStyle.button("Reset all", respec, UiStyle.pick(120, 96))
	re.disabled = c.talent_points_spent() == 0
	_foot.add_child(re)


## Why it cannot be learned yet, in words.
static func needs(t: Dictionary, c: CharacterData) -> PackedStringArray:
	var out := PackedStringArray()
	if int(c.talents.get(t.id, 0)) >= int(t.max_rank):
		return out
	var tree := DB.talents(c.cls)
	for r: Variant in t.requires:
		if int(c.talents.get(StringName(r), 0)) <= 0:
			out.append("Needs %s first." % tree[StringName(r)].name)
	var missing := int(t.points_in_path) - c.points_in_path(int(t.path))
	if missing > 0:
		out.append("Needs %d more %s in %s." % [missing, "point" if missing == 1 else "points", DB.Talents.PATHS[c.cls][int(t.path)][0]])
	if c.talent_points_free() <= 0:
		out.append("No points left. You gain one each level.")
	return out


func learn(id: StringName) -> void:
	var c := Game.character
	if c.learn(id):
		Sfx.play(&"talent")
		_fill_head()
	else:
		var why := needs(DB.talents(c.cls)[id], c)
		ui.toast(why[0] if not why.is_empty() else "Already at its highest rank.", &"bad")
	touch_up()


func respec() -> void:
	ask_respec(ui, func() -> void:
		_fill_head()
		touch_up())


## Shared with the healer.
static func ask_respec(p_ui: GameUi, done: Callable) -> void:
	var c := Game.character
	var price := c.respec_cost()
	if c.tolls < price:
		p_ui.toast("Resetting costs %d Tolls. You have %d." % [price, c.tolls], &"bad")
		return
	p_ui.confirm("Forget every talent?", "All %d points come back to spend again. %s" % [c.talent_points_spent(), "It costs nothing until level 10." if price == 0 else "It costs %d Tolls." % price], "Reset", func() -> void:
		if c.respec():
			p_ui.toast("Your hands forget. Teach them something new.", &"good")
		done.call())
