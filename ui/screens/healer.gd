class_name HealerScreen
extends TradeScreen
## Rest, refill, and forget talents. Payload: {npc?: id}.


func _build() -> void:
	npc_title("Healer")
	_fill_head()
	super()
	if picked < 0:
		picked = 0


func _fill() -> void:
	var c := Game.character
	var rows := [["Rest", "Wounds, afflictions and flasks", "heart"], ["Forget how you fight", "Reset all talents", "tree"]]
	for i in rows.size():
		_left.add_child(entry(func(on: CanvasItem, r: Rect2) -> void: Glyph.draw(on, rows[i][2], r.grow(-6), UiStyle.BONE, UiStyle.VERDIGRIS), rows[i][0], rows[i][1], UiStyle.BONE, i == picked, pick.bind(i),
			"free" if i == 0 or c.respec_cost() == 0 else "%d" % c.respec_cost()))
	if picked == 0:
		_card.text = "Restores all health, ends burns, poison and bleeding, and fills your flasks.\n\nFlasks: %d of %d" % [c.flasks, c.max_flasks]
		act("Rest", rest)
	else:
		_card.text = "Every talent point comes back to be spent again. Abilities and items are not touched.\n\nPoints spent: %d\nCost: %s" % [c.talent_points_spent(), "nothing until level 10" if c.respec_cost() == 0 else UiStyle.tag("%d Tolls" % c.respec_cost(), UiStyle.BONE if c.tolls >= c.respec_cost() else UiStyle.BAD)]
		act("Reset talents", func() -> void: TalentScreen.ask_respec(ui, touch_up), c.talent_points_spent() > 0 and c.tolls >= c.respec_cost())
		act("Open talents", func() -> void: ui.open(&"talents"))


func rest() -> void:
	if is_instance_valid(Game.player):
		var k := Combatant.of(Game.player)
		for s: StringName in k.statuses.keys():
			k.remove_status(s)
		k.heal(k.max_health())
		Game.player.refill_flasks()
	else:
		Game.character.flasks = Game.character.max_flasks
	Sfx.play(&"heal")
	ui.toast("Whole again.", &"good")
	touch_up()
