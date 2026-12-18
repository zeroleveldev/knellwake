class_name MapScreen
extends UiScreen
## World map and travel. Payload: {quest?: id to centre on, site?: site id, travel?: true when opened at a bell}.

const BELL_REACH := 30.0 ## how near a rung bell you must stand to travel, unless the payload says you are at one
static var _zoom := 2.2
var map := MapCanvas.new()
var _info := UiStyle.rich("", 15)
var _bells := UiStyle.column(4)
var _acts := UiStyle.flow()


func _init() -> void:
	in_book = true


func _build() -> void:
	var cols := columns()
	body.add_child(cols)
	var keep := map.picked
	map = MapCanvas.new()
	map.data = ui.map_data
	map.zoom = _zoom
	map.centre = QuestView.here()
	map.chosen.connect(func(_m: Dictionary) -> void: _show())
	var frame := UiStyle.panel(map, 1)
	UiStyle.wide(frame, 2.0)
	cols.add_child(frame)
	var buttons := UiStyle.column(6)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	for b: Array in [["plus", func() -> void: map.zoom_by(1.5)], ["minus", func() -> void: map.zoom_by(1.0 / 1.5)], ["player", func() -> void:
			map.centre = QuestView.here()
			map.queue_redraw()]]:
		buttons.add_child(IconButton.make(b[0], b[1]))
	cols.add_child(buttons)
	var right := UiStyle.column(8)
	right.custom_minimum_size.x = UiStyle.pick(310, 236)
	_info = UiStyle.rich("", int(UiStyle.pick(16, 15)))
	_acts = UiStyle.flow()
	right.add_child(_info)
	right.add_child(_acts)
	_bells = UiStyle.column(4)
	right.add_child(list("bells", _bells))
	cols.add_child(right)
	if ui.map_data == null:
		return
	ui.map_data.update_fog()
	_collect()
	if not keep.is_empty():
		_choose(func(m: Dictionary) -> bool: return m.pos == keep.pos)
	elif payload.has("quest"):
		_choose(func(m: Dictionary) -> bool: return m.get("quest", &"") == StringName(payload.quest))
	elif payload.has("site"):
		_choose(func(m: Dictionary) -> bool: return m.has("site") and String(m.site.id) == String(payload.site).trim_prefix("waybell:"))


func _exit_tree() -> void:
	_zoom = map.zoom


func _collect() -> void:
	map.marks.clear()
	for s in ui.map_data.plan.sites:
		if MapData.is_discovered(s):
			map.marks.append({"site": s, "kind": s.kind, "pos": s.pos, "title": MapData.site_title(s), "glyph": String(s.kind), "color": UiStyle.VERDIGRIS if MapData.bell_rung(s) else MapCanvas.KIND_COLORS.get(s.kind, UiStyle.DIM), "radius": 0.0})
	var c := Game.character
	for id: StringName in c.quests:
		if not QuestLog.state(c, id) in ["active", "ready"]:
			continue
		for m in QuestView.marks(c, id):
			var q := QuestLog.quest(c, id)
			map.marks.append({"quest": id, "pos": m.pos, "title": q.name, "text": m.text, "glyph": "ask" if m.ready else "quest", "color": QuestView.color(q), "radius": m.radius})


func _choose(test: Callable) -> void:
	for m in map.marks:
		if test.call(m):
			map.picked = m
			map.centre = m.pos
			map.queue_redraw()
			return


func _refresh() -> void:
	UiStyle.clear(_bells)
	if ui.map_data == null:
		_info.text = "There is no map of this place."
		return
	_bells.add_child(UiStyle.label("Rung Waybells", 16, UiStyle.BRASS))
	var bells := map.marks.filter(func(m: Dictionary) -> bool: return m.has("site") and MapData.bell_rung(m.site))
	bells.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.distance_squared_to(QuestView.here()) < b.pos.distance_squared_to(QuestView.here()))
	for m: Dictionary in bells:
		_bells.add_child(entry(func(on: CanvasItem, r: Rect2) -> void: Glyph.draw(on, "bell", r.grow(-8), UiStyle.VERDIGRIS, UiStyle.BONE), m.title, "", UiStyle.BONE, false, func() -> void:
			map.picked = m
			map.centre = m.pos
			map.queue_redraw()
			_show(), distance(m.pos)))
	if bells.is_empty():
		_bells.add_child(UiStyle.para("Ring a Waybell and you can return to it.", 15, UiStyle.DIM))
	_show()


static func distance(p: Vector2) -> String:
	var d := p.distance_to(QuestView.here())
	return "%d m" % (roundi(d / 10.0) * 10) if d < 1000.0 else "%.1f km" % (d / 1000.0)


func _show() -> void:
	UiStyle.clear(_acts)
	var m := map.picked
	if m.is_empty():
		_info.text = "%s\n%s" % [UiStyle.tag(QuestView.biome_name(ui.map_data.plan.biome_at(QuestView.here().x, QuestView.here().y)), UiStyle.BONE), UiStyle.tag("Tap a mark to see what it is.", UiStyle.DIM)]
		return
	var t := "[font_size=19]%s[/font_size]\n" % UiStyle.tag(m.title, m.color)
	if m.has("site"):
		t += UiStyle.tag("%s   level %d   %s away" % [MapData.SITE_WORDS.get(m.kind, "Place"), int(m.site.level), distance(m.pos)], UiStyle.DIM)
	else:
		t += "%s\n%s" % [m.text, UiStyle.tag(("Somewhere here, " if m.radius > 0.0 else "") + distance(m.pos) + " away", UiStyle.DIM)]
	if m.has("site") and MapData.bell_rung(m.site):
		var no := refusal()
		if no != "":
			t += "\n" + UiStyle.tag(no, UiStyle.BAD)
		var b := UiStyle.button("Travel here", travel.bind("waybell:" + String(m.site.id)), 130)
		b.disabled = no != ""
		_acts.add_child(b)
	if m.has("quest"):
		_acts.add_child(UiStyle.button("Open journal", func() -> void: ui.open(&"journal", {"quest": m.quest})))
	_info.text = t


## Why the bells will not carry you now, or "".
func refusal() -> String:
	if not is_instance_valid(Game.player):
		return "Not now."
	if Game.player.in_combat():
		return "Not while something is hunting you."
	if Game.world.has_method(&"can_travel") and not Game.world.can_travel():
		return "No bell can be heard from here."
	if payload.get("travel", false):
		return ""
	for s in ui.map_data.plan.sites:
		if MapData.bell_rung(s) and s.pos.distance_to(QuestView.here()) < BELL_REACH:
			return ""
	return "Stand at any rung Waybell to travel."


func travel(bell_id: String) -> void:
	if refusal() == "":
		ui.travel(bell_id)
