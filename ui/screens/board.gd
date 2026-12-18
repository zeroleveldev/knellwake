class_name BoardScreen
extends UiScreen
## The notice board of a settlement: bounties to take and to hand in. Payload: {biome?: id, npc?: id}.

var _offers: Array[Dictionary] = []
var _rows := UiStyle.column(8)


func _init() -> void:
	title = "Notice Board"


func _build() -> void:
	var biome := ShopState.biome_of(payload)
	subtitle = QuestView.NPCs.SETTLEMENTS[biome].name
	_fill_head()
	if _offers.is_empty():
		_offers = QuestLog.board(Game.character, biome, ShopState.rng("board", biome))
	_rows = UiStyle.column(int(UiStyle.pick(10, 6)))
	body.add_child(list("notices", _rows))


func _refresh() -> void:
	var c := Game.character
	UiStyle.clear(_rows)
	var held := 0
	for id: StringName in c.quests:
		if c.quests[id].has("quest"):
			held += 1
	_rows.add_child(UiStyle.para("You carry %d of %d bounties. Any board in any settlement pays out." % [held, QuestLog.MAX_BOUNTIES], 16, UiStyle.DIM))
	for id: StringName in c.quests:
		if c.quests[id].has("quest"):
			var ready := QuestLog.state(c, id) == "ready"
			_rows.add_child(_notice(c.quests[id].quest, "Collect" if ready else "In progress", ready, hand_in.bind(id), true))
	for q in _offers:
		if not c.quests.has(q.id):
			_rows.add_child(_notice(q, "Take", held < QuestLog.MAX_BOUNTIES, take.bind(q), false))


func _notice(q: Dictionary, verb: String, usable: bool, action: Callable, mine: bool) -> Control:
	var row := UiStyle.row(12)
	var t := "[font_size=18]%s[/font_size]   %s\n%s\n" % [UiStyle.tag(q.name, QuestView.color(q)), UiStyle.tag("level %d" % int(q.level), UiStyle.DIM), q.summary]
	if mine:
		for o: Dictionary in QuestLog.visible_objectives(Game.character, q.id):
			t += UiStyle.tag(QuestView.objective_line(Game.character, q.id, o), UiStyle.VERDIGRIS) + "\n"
	t += UiStyle.tag(QuestView.reward_line(q.rewards), UiStyle.BRASS)
	row.add_child(UiStyle.rich(t, 16))
	var b := UiStyle.button(verb, action, 120)
	b.disabled = not usable
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(b)
	return UiStyle.panel(row, UiStyle.pick(14, 9), Color("242019") if mine else UiStyle.INK_SOFT)


func take(q: Dictionary) -> void:
	if QuestLog.accept_bounty(Game.character, q):
		Sfx.play(&"quest_accept")
	touch_up()


func hand_in(id: StringName) -> void:
	DialogueScreen.finish_quest(ui, id)
	touch_up()
