class_name JournalScreen
extends UiScreen
## Quests by kind, with objectives, rewards and tracking. Payload: {quest?: id to show}.

static var _picked := &""
var _left := UiStyle.column(4)
var _card := UiStyle.rich("")
var _acts := UiStyle.flow()


func _init() -> void:
	in_book = true


func _build() -> void:
	if payload.has("quest"):
		_picked = StringName(payload.quest)
		payload.erase("quest")
	var cols := columns()
	body.add_child(cols)
	_left = UiStyle.column(4)
	var l := list("quests", _left)
	UiStyle.wide(l, 0.8)
	cols.add_child(l)
	var right := UiStyle.column(8)
	_card = UiStyle.rich("", int(UiStyle.pick(17, 15)))
	_acts = UiStyle.flow()
	right.add_child(list("card", _card))
	right.add_child(_acts)
	var framed := UiStyle.panel(right, UiStyle.pick(18, 9))
	UiStyle.wide(framed, 1.2)
	cols.add_child(framed)


func _refresh() -> void:
	var c := Game.character
	UiStyle.clear(_left)
	var groups := {"main": ["The bell", []], "side": ["Favours", []], "bounty": ["Bounties", []], "done": ["Finished", []]}
	for id: StringName in c.quests:
		var q := QuestLog.quest(c, id)
		if q.is_empty():
			continue
		groups["done" if QuestLog.state(c, id) == "done" else String(q.kind)][1].append(id)
	if not c.quests.has(_picked):
		_picked = &""
	var count := 0
	for g: String in groups:
		var ids: Array = groups[g][1]
		if ids.is_empty():
			continue
		_left.add_child(UiStyle.label(groups[g][0], 16, UiStyle.BRASS))
		for id: StringName in ids:
			count += 1
			if _picked == &"":
				_picked = id
			var q := QuestLog.quest(c, id)
			var ready := QuestLog.state(c, id) == "ready"
			var done := g == "done"
			var e := entry(func(on: CanvasItem, r: Rect2) -> void: Glyph.draw(on, "check" if done else ("ask" if ready else "quest"), r.grow(-9), UiStyle.DIM if done else QuestView.color(q)),
				q.name, "" if done else ("Ready to hand in" if ready else "Level %d   %s" % [int(q.level), QuestView.biome_name(q.biome)]), UiStyle.DIM if done else UiStyle.BONE, id == _picked, _pick.bind(id), "shown" if c.quests[id].get("tracked", false) else "")
			e.right_color = UiStyle.VERDIGRIS
			_left.add_child(e)
	if count == 0:
		_left.add_child(UiStyle.para("Nobody has asked you for anything yet. Look for someone in a settlement.", 16, UiStyle.DIM))
	_show()


func _pick(id: StringName) -> void:
	_picked = id
	touch_up()


func _show() -> void:
	UiStyle.clear(_acts)
	var c := Game.character
	if _picked == &"":
		_card.text = ""
		return
	var id := _picked
	var q := QuestLog.quest(c, id)
	var st := QuestLog.state(c, id)
	var t := "[font_size=23]%s[/font_size]\n%s\n\n%s\n" % [UiStyle.tag(q.name, QuestView.color(q)), UiStyle.tag("%s   level %d" % [QuestView.giver_line(q), int(q.level)], UiStyle.DIM), q.summary]
	if st != "done":
		t += "\n"
		for o: Dictionary in QuestLog.visible_objectives(c, id):
			var met := not QuestLog.is_open(c, id, o)
			t += "%s %s\n" % [UiStyle.tag("Done:" if met else "-", UiStyle.DIM if met else UiStyle.VERDIGRIS), UiStyle.tag(QuestView.objective_line(c, id, o), UiStyle.DIM if met else UiStyle.BONE)]
			if not met and QuestView.place_line(o) != "":
				t += "    %s\n" % UiStyle.tag(QuestView.place_line(o), UiStyle.DIM)
		if st == "ready":
			t += UiStyle.tag("Return to %s." % QuestView.giver_line(q), UiStyle.VERDIGRIS) + "\n"
		t += "\n%s\n%s" % [UiStyle.tag("Reward", UiStyle.BRASS), QuestView.reward_line(q.rewards)]
	else:
		t += "\n[i]%s[/i]" % UiStyle.tag(QuestLog.dialogue(c, id), UiStyle.DIM)
	_card.text = t
	if st == "done":
		return
	var on: bool = c.quests[id].get("tracked", false)
	_acts.add_child(UiStyle.button("Hide from view" if on else "Show on screen", track.bind(id, not on)))
	if not QuestView.marks(c, id).is_empty():
		_acts.add_child(UiStyle.button("Show on map", func() -> void: ui.open(&"map", {"quest": id})))
	if q.kind != "main":
		_acts.add_child(UiStyle.button("Give up", func() -> void:
			ui.confirm("Give up %s?" % q.name, "Progress is lost. You can take it on again later.", "Give up", func() -> void: QuestLog.abandon(c, id))))


func track(id: StringName, on: bool) -> void:
	Game.character.quests[id].tracked = on
	Events.quest_updated.emit(id)
