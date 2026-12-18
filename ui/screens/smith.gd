class_name SmithScreen
extends TradeScreen
## Upgrade, rework one property, inscribe a new one, salvage. Payload: {npc?: id}.

var _line := 0 ## property chosen for rework
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	tab = "upgrade"
	_rng.randomize()


func _build() -> void:
	npc_title("Smith")
	_tabs = [["upgrade", "Upgrade"], ["rework", "Rework"], ["inscribe", "Inscribe"], ["salvage", "Salvage"]]
	_fill_head()
	super()


func _gear() -> Array:
	var c := Game.character
	var out: Array = []
	if tab != "salvage":
		for s in CharacterData.SLOTS:
			if c.equipment.has(s):
				out.append(c.equipment[s])
	var bag := c.bag.filter(Crafting.is_gear)
	bag.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Loot.RARITIES.find(StringName(a.rarity)) < Loot.RARITIES.find(StringName(b.rarity)) if tab == "salvage" else Loot.RARITIES.find(StringName(a.rarity)) > Loot.RARITIES.find(StringName(b.rarity)))
	return out + bag


func _fill() -> void:
	var c := Game.character
	var gear := _gear()
	if gear.is_empty():
		note("Nothing here for the anvil." if tab != "salvage" else "Nothing in the bag to break down. What you wear is safe from this hammer.")
		return
	if not gear.any(func(i: Dictionary) -> bool: return int(i.uid) == picked):
		picked = int(gear[0].uid)
	var worn := c.equipment.values()
	for i: Dictionary in gear:
		var right := "+%d" % Crafting.salvage_value(i) if tab == "salvage" else ("worn" if worn.has(i) else "")
		row(i, ItemText.kind(i), right, int(i.uid) == picked, pick.bind(int(i.uid))).right_color = Color("8fd8ff") if tab == "salvage" else UiStyle.DIM
	var item := Crafting.find(c, picked)
	match tab:
		"upgrade": _upgrade(item)
		"rework": _rework(item)
		"inscribe": _inscribe(item)
		"salvage": _salvage(item)


func _intro(item: Dictionary) -> String:
	return "[font_size=20]%s[/font_size]\n%s\n" % [UiStyle.tag(ItemText.title(item), ItemText.color(item)), UiStyle.tag("%s   Item level %d" % [ItemText.kind(item), int(item.ilvl)], UiStyle.DIM)]


func _upgrade(item: Dictionary) -> void:
	var c := Game.character
	var cost := Crafting.upgrade_cost(item)
	var t := _intro(item)
	if cost.is_empty():
		_card.text = t + "\nIt has been worked as far as it will go."
		return
	var next := item.duplicate()
	next.upgrade = int(item.upgrade) + 1
	t += "\nUpgrade %d to %d of %d\n" % [int(item.upgrade), int(next.upgrade), Crafting.MAX_UPGRADE]
	if ItemText.damage(item) > 0.0:
		t += "Damage %s to %s\n" % [UiStyle.number(ItemText.damage(item)), UiStyle.tag("%.1f" % ItemText.damage(next) if ItemText.damage(next) < 100.0 else UiStyle.number(ItemText.damage(next)), UiStyle.VERDIGRIS)]
	if ItemText.armor(item) > 0.0:
		t += "Armour %.1f to %s\n" % [ItemText.armor(item), UiStyle.tag("%.1f" % ItemText.armor(next), UiStyle.VERDIGRIS)]
	if ItemText.damage(item) + ItemText.armor(item) <= 0.0:
		t += UiStyle.tag("Jewellery has no damage or armour to raise. Upgrading it changes nothing but its worth.", UiStyle.BAD) + "\n"
	_card.text = t + "\nCost: " + ItemText.cost(cost, c)
	act("Upgrade", func() -> void: _done(Crafting.upgrade(c, picked), "Stronger."), Crafting.can_pay(c, cost))


func _rework(item: Dictionary) -> void:
	var c := Game.character
	var t := _intro(item)
	if item.affixes.is_empty():
		_card.text = t + "\nIt has no properties to rework."
		return
	_line = clampi(_line, 0, item.affixes.size() - 1)
	if item.has("reworked"):
		_line = int(item.reworked)
	_card.text = t + "\nChoose one property. It becomes a different one, at random. From then on only that property of this item can be reworked, and each time costs more.\n"
	for i in item.affixes.size():
		var ok := not Crafting.reroll_cost(item, i).is_empty()
		var e := entry(Callable(), StatBlock.describe(item.affixes[i]), "", Color("9fc4ea"), i == _line, func() -> void:
			_line = i
			touch_up())
		e.disabled = not ok
		e.custom_minimum_size.x = 250
		_acts.add_child(e)
	var cost := Crafting.reroll_cost(item, _line)
	if cost.is_empty():
		return
	_card.text += "\nCost: " + ItemText.cost(cost, c)
	act("Rework", func() -> void: _done(Crafting.reroll(c, picked, _line, _rng), "It is something else now."), Crafting.can_pay(c, cost))


func _inscribe(item: Dictionary) -> void:
	var c := Game.character
	var t := _intro(item)
	for a: Dictionary in item.affixes:
		t += UiStyle.tag(StatBlock.describe(a), Color("9fc4ea")) + "\n"
	var cost := Crafting.add_cost(item)
	if cost.is_empty():
		_card.text = t + "\n" + ("It carries a smith's inscription already. One is all it can hold." if item.get("inscribed", false) else "There is no room on it for more.")
		return
	_card.text = t + "\nWrites one new property that suits your calling. Once for each item.\n\nCost: " + ItemText.cost(cost, c)
	act("Inscribe", func() -> void: _done(Crafting.add_affix(c, picked, _rng), "The bronze takes."), Crafting.can_pay(c, cost))


func _salvage(item: Dictionary) -> void:
	var c := Game.character
	_card.text = ItemText.card(item, c)
	act("Salvage for %d" % Crafting.salvage_value(item), func() -> void:
		var go := func() -> void: _done(Crafting.salvage(c, picked) > 0, "")
		if Loot.RARITIES.find(StringName(item.rarity)) >= 2:
			ui.confirm("Salvage %s?" % ItemText.title(item), "This cannot be undone.", "Salvage", go)
		else:
			go.call())
	for limit: Array in [[0, "all common"], [1, "common and fine"]]:
		var some := _up_to(limit[0])
		if not some.is_empty():
			act("Salvage %s (%d)" % [limit[1], some.size()], salvage_up_to.bind(limit[0]))


func _up_to(rank: int) -> Array:
	return Game.character.bag.filter(func(i: Dictionary) -> bool: return Crafting.is_gear(i) and Loot.RARITIES.find(StringName(i.rarity)) <= rank and int(i.upgrade) == 0)


func salvage_up_to(rank: int) -> void:
	var some := _up_to(rank)
	ui.confirm("Salvage %d items?" % some.size(), "Upgraded items are left alone.", "Salvage", func() -> void:
		var n := 0
		for i: Dictionary in some:
			n += Crafting.salvage(Game.character, int(i.uid))
		_done(n > 0, "+%d Shards" % n))


func _done(ok: bool, text: String) -> void:
	Sfx.play(&"craft" if ok else &"ui_error")
	if ok and text != "":
		ui.toast(text, &"good")
	touch_up()
