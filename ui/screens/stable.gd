class_name StableScreen
extends TradeScreen
## Mounts: choose the one you ride, buy those this stable sells, learn where the others are. Payload: {npc?: id, biome?: id}.

const Mounts := preload("res://data/mounts.gd")
var _view: ModelView
var _shown := &""


func _build() -> void:
	npc_title("Stables")
	_fill_head()
	super()
	_shown = &""
	_view = ModelView.new()
	_view.spin = 0.4
	_view.custom_minimum_size.y = UiStyle.pick(240, 110)
	var col := _card.get_parent().get_parent() as Control
	col.add_child(_view)
	col.move_child(_view, 0)
	if picked < 0:
		picked = maxi(0, Mounts.ALL.keys().find(Game.character.active_mount))


func _fill() -> void:
	var c := Game.character
	var here := ShopState.biome_of(payload)
	var ids := Mounts.ALL.keys()
	for i in ids.size():
		var m: Dictionary = Mounts.ALL[ids[i]]
		var owned: bool = c.mounts.has(ids[i])
		var e := entry(func(on: CanvasItem, r: Rect2) -> void: Glyph.draw(on, "horse", r.grow(-5), UiStyle.BONE if owned else Color(UiStyle.DIM, 0.5)), m.name, _source(m, here, owned), UiStyle.BONE if owned else UiStyle.DIM, i == picked, pick.bind(i),
			"riding" if c.active_mount == ids[i] else ("owned" if owned else (UiStyle.number(m.source.price) if _sold_here(m, here) else "")))
		e.right_color = UiStyle.VERDIGRIS if owned else UiStyle.BRASS
		_left.add_child(e)
	var m: Dictionary = Mounts.ALL[ids[picked]]
	if _shown != m.id:
		_shown = m.id
		_view.show_model(PreviewModel.creature("mounts/" + m.model, m.model))
		_view.frame(0.75, 1.5)
	var owned: bool = c.mounts.has(m.id)
	_card.text = "[font_size=20]%s[/font_size]\n[i]%s[/i]\n\n%s\nSpeed %s   Sprint %s for %s s\nTurning %s   Jump %s m%s" % [m.name, m.desc, UiStyle.tag(m.perk, UiStyle.VERDIGRIS), AbilityText._num(m.speed), AbilityText._num(m.speed + m.sprint), AbilityText._num(m.stamina),
		"quick" if m.turn >= 180.0 else ("fair" if m.turn >= 140.0 else "wide"), AbilityText._num(m.jump), "\n\n" + _source(m, here, owned) if not owned else ""]
	if owned:
		act("Ride this one", ride.bind(m.id), c.active_mount != m.id)
	elif _sold_here(m, here):
		act("Buy for %s" % UiStyle.number(m.source.price), buy.bind(m.id), c.tolls >= int(m.source.price) and c.level >= int(m.source.level))


func _sold_here(m: Dictionary, here: StringName) -> bool:
	return m.source.kind == "vendor" and String(m.source.place).ends_with(":" + here)


func _source(m: Dictionary, here: StringName, owned: bool) -> String:
	if owned:
		return m.perk
	match String(m.source.kind):
		"vendor":
			if _sold_here(m, here):
				return "For sale here" if Game.character.level >= int(m.source.level) else "For sale here from level %d" % int(m.source.level)
			return "Sold in " + String(QuestView.NPCs.SETTLEMENTS[StringName(String(m.source.place).get_slice(":", 1))].name)
		"quest": return "Earned in " + String(QuestLog.Quests.ALL[m.source.quest].name)
	return "Taken from a rare beast in Cinderreach"


func ride(id: StringName) -> void:
	Game.character.active_mount = id
	touch_up()


func buy(id: StringName) -> bool:
	var c := Game.character
	var m: Dictionary = Mounts.ALL[id]
	if c.mounts.has(id) or c.tolls < int(m.source.price) or c.level < int(m.source.level):
		return false
	c.add_tolls(-int(m.source.price))
	c.mounts.append(id)
	c.active_mount = id
	Sfx.play(&"buy")
	ui.toast("%s is yours." % m.name, &"good")
	touch_up()
	return true
