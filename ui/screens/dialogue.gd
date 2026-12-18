class_name DialogueScreen
extends UiScreen
## Talking. Payloads:
##   {npc: id}                                     a person from data/npcs.gd: quests to hand in, offers, reminders, their trade
##   {npc?: id, quest: id}                         straight to one quest
##   {quest: id, choice: true}                     pick between the open objectives that exclude each other
##   {name, text, glyph?, choices?: [{text, action?: Callable}]}   anything else: signs, strangers, objects
## Every choice closes the dialogue unless its action opens another screen.

const SERVICES := {&"vendor": [["Let me see your goods.", &"vendor"]], &"smith": [["I have work for the anvil.", &"smith"]], &"healer": [["Patch me up.", &"healer"]], &"stablemaster": [["Show me what you ride.", &"stable"]], &"elder": [["What is on the notice board?", &"board"]], &"giver": []}
var _npc := {}
var _who := ""
var _text := UiStyle.para("", 18)
var _choices := UiStyle.column(6)
var _note := UiStyle.rich("", 15)
var _quest := &""
var _scroll: ScrollContainer


func _init() -> void:
	show_purse = false


func _frame() -> void:
	(get_child(0) as ColorRect).color = Color(0, 0, 0, 0.25)
	var col := UiStyle.column(0)
	col.mouse_filter = MOUSE_FILTER_IGNORE
	_outer.add_child(col)
	var top := UiStyle.gap()
	top.size_flags_stretch_ratio = 1.5 if not UiStyle.compact else 0.5
	col.add_child(top)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiStyle.box(Color(UiStyle.INK, 0.96), Color(UiStyle.BRASS, 0.55), 1, UiStyle.pick(20, 10)))
	UiStyle.tall(panel)
	col.add_child(panel)
	panel.add_child(body)


func _fit_frame() -> void:
	super()
	var i := UiStyle.insets
	var side := maxf(UiStyle.pick(40, 6), (size.x - 1040.0) * 0.5)
	_outer.add_theme_constant_override(&"margin_left", roundi(i.x + side))
	_outer.add_theme_constant_override(&"margin_right", roundi(i.z + side))


func _fill_head() -> void:
	pass


func _build() -> void:
	_npc = QuestView.NPCs.ALL.get(StringName(payload.get("npc", &"")), {})
	_who = payload.get("name", _npc.get("name", ""))
	var row := columns(22)
	body.add_child(row)
	var left := UiStyle.column(8)
	UiStyle.wide(left, 1.25)
	row.add_child(left)
	var head := UiStyle.row(10)
	if _who != "":
		head.add_child(UiStyle.heading(_who, int(UiStyle.pick(24, 20)), UiStyle.BRASS))
	if not _npc.is_empty():
		var place: String = QuestView.NPCs.SETTLEMENTS[_npc.biome].name
		var l := UiStyle.label("%s of %s" % [{&"giver": "Resident", &"stablemaster": "Stables"}.get(_npc.role, String(_npc.role).capitalize()), place], 15, UiStyle.DIM)
		l.size_flags_vertical = SIZE_SHRINK_CENTER
		head.add_child(l)
	left.add_child(head)
	var words := UiStyle.column(10)
	_text = UiStyle.para("", int(UiStyle.pick(19, 17)))
	_note = UiStyle.rich("", 15)
	words.add_child(_text)
	words.add_child(_note)
	_scroll = list("words", words)
	left.add_child(_scroll)
	_choices = UiStyle.column(6)
	var right := list("choices", _choices)
	UiStyle.wide(right, 0.9)
	row.add_child(right)
	if payload.get("choice", false):
		_choose(StringName(payload.quest))
	elif payload.has("quest"):
		_show_quest(StringName(payload.quest))
	elif not _npc.is_empty():
		_greet()
	else:
		_say(payload.get("text", "..."))
		for ch: Dictionary in payload.get("choices", []):
			_choice(ch.text, func() -> void:
				var before := ui.top()
				if ch.get("action") is Callable and (ch.action as Callable).is_valid():
					(ch.action as Callable).call()
				if ui.top() == before:
					close())
		if payload.get("choices", []).is_empty():
			_choice("Leave.", close)


func _say(text: String, note := "") -> void:
	_text.text = text.replace("*", "")
	_note.text = note
	_note.visible = note != ""
	_scroll.scroll_vertical = 0
	UiStyle.clear(_choices)


func _choice(text: String, action: Callable, glyph := "", color := UiStyle.BONE) -> Button:
	var b := ListEntry.new()
	b.line = text
	b.color = color
	b.action = action
	if glyph != "":
		b.paint = func(on: CanvasItem, r: Rect2) -> void: Glyph.draw(on, glyph, r.grow(-8), color)
	_choices.add_child(b)
	return b


## Quests first, then trade, then goodbye.
func _greet() -> void:
	var c := Game.character
	var id := StringName(_npc.id)
	var lines: Array = _npc.greetings
	_say(lines[randi() % lines.size()])
	for q: StringName in c.quests:
		if QuestLog.state(c, q) == "ready" and QuestLog.quest(c, q).giver == id:
			_choice(QuestLog.quest(c, q).name, _show_quest.bind(q), "ask", QuestView.color(QuestLog.quest(c, q)))
	for q in QuestLog.available(c, id):
		_choice(QuestLog.quest(c, q).name, _show_quest.bind(q), "quest", QuestView.color(QuestLog.quest(c, q)))
	for q: StringName in c.quests:
		if QuestLog.state(c, q) == "active" and QuestLog.quest(c, q).giver == id:
			_choice(QuestLog.quest(c, q).name, _show_quest.bind(q), "speech", UiStyle.DIM)
	for s: Array in SERVICES.get(_npc.role, []):
		_choice(s[0], func() -> void: ui.open(s[1], {"npc": id, "biome": _npc.biome}), String(s[1]))
	_choice("Goodbye.", close)


func _show_quest(id: StringName) -> void:
	_quest = id
	var c := Game.character
	var q := QuestLog.quest(c, id)
	var reward := "%s\n%s" % [UiStyle.tag("Reward", UiStyle.BRASS), QuestView.reward_line(q.rewards)]
	match QuestLog.state(c, id):
		"":
			var todo := PackedStringArray()
			for o: Dictionary in q.objectives:
				if o.get("after", []).is_empty():
					todo.append("- " + String(o.text))
			_say(QuestLog.dialogue(c, id), "%s\n%s\n\n%s" % [UiStyle.tag("%s   level %d" % [q.name, int(q.level)], QuestView.color(q)), "\n".join(todo), reward])
			_choice("I will do it.", accept.bind(id), "check", UiStyle.VERDIGRIS)
			_choice("Not now.", _back)
		"active":
			var left := PackedStringArray()
			for o: Dictionary in QuestLog.visible_objectives(c, id):
				left.append("%s %s" % ["Done:" if not QuestLog.is_open(c, id, o) else "-", QuestView.objective_line(c, id, o)])
			_say(QuestLog.dialogue(c, id), "%s\n%s" % [UiStyle.tag(q.name, QuestView.color(q)), "\n".join(left)])
			_choice("I am on it.", _back)
		"ready":
			_say(QuestLog.dialogue(c, id), reward)
			_choice("It is done.", complete.bind(id), "check", UiStyle.VERDIGRIS)
			_choice("One moment.", _back)
		_:
			_greet() if not _npc.is_empty() else close()


func _back() -> void:
	if _npc.is_empty():
		close()
	else:
		_greet()


func accept(id: StringName) -> void:
	if QuestLog.accept(Game.character, id):
		Sfx.play(&"quest_accept")
		ui.toast("Taken on: " + String(QuestLog.quest(Game.character, id).name), &"good")
	_back()


func complete(id: StringName) -> void:
	finish_quest(ui, id)
	# A finished quest often leads straight to the next one from the same person.
	var next := QuestLog.available(Game.character, StringName(_npc.get("id", &"")))
	if not _npc.is_empty() and not next.is_empty():
		_show_quest(next[0])
	else:
		_back()


## Hands in a quest from any screen, with the messages that go with it.
static func finish_quest(p_ui: GameUi, id: StringName) -> Dictionary:
	var c := Game.character
	var title: String = QuestLog.quest(c, id).get("name", "")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var out := QuestLog.complete(c, id, rng)
	if out.is_empty():
		return out
	Sfx.play(&"quest_complete")
	p_ui.toast("Finished: " + title, &"good")
	for i: Dictionary in out.items:
		if not out.left.has(i):
			Events.item_looted.emit(i)
	if out.mount != &"":
		p_ui.toast("A new mount: " + String(preload("res://data/mounts.gd").ALL[out.mount].name), &"good")
	if not out.left.is_empty():
		if is_instance_valid(Game.player) and is_instance_valid(Game.world):
			for i: Dictionary in out.left:
				LootPickup.spawn(i, Game.player.global_position, Game.world)
		p_ui.toast("Your bag is full. The rest lies at your feet.", &"bad")
	return out


## Two ways to finish the same quest.
func _choose(id: StringName) -> void:
	var c := Game.character
	_say(payload.get("text", QuestLog.quest(c, id).get("summary", "")))
	for o: Dictionary in QuestLog.visible_objectives(c, id):
		if String(o.get("choice", "")) != "" and o.type == "interact" and QuestLog.is_open(c, id, o):
			_choice(o.text, func() -> void:
				QuestLog.advance(c, id, o.id)
				close())
	_choice("Leave it for now.", close)
