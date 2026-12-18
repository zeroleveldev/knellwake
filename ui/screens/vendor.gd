class_name VendorScreen
extends TradeScreen
## Buying, selling, buying back. Payload: {npc?: id, biome?: id, discount?: 0..1}.

var _biome := &""


func _init() -> void:
	tab = "buy"


func _build() -> void:
	_biome = ShopState.biome_of(payload)
	npc_title("Vendor")
	_tabs = [["buy", "Buy"], ["sell", "Sell"], ["back", "Buy back"]]
	_fill_head()
	super()


func discount() -> float:
	return clampf(float(payload.get("discount", 0.0)), 0.0, 0.9)


func _fill() -> void:
	match tab:
		"buy": _fill_buy()
		"sell": _fill_sell()
		"back": _fill_back()


func _fill_buy() -> void:
	var c := Game.character
	var entries := ShopState.stock(_biome)
	if picked < 0 or picked >= entries.size():
		picked = 0
	for i in entries.size():
		var it: Dictionary = entries[i].item
		var cost := ceili(entries[i].price * (1.0 - discount()))
		var small := ItemText.kind(it)
		var no := ItemText.refusal(it, c)
		var e := row(it, no if no != "" else small + ("   better" if Crafting.is_gear(it) and StatView.looks_better(c, it) else ""), "%s" % UiStyle.number(cost), i == picked, pick.bind(i))
		e.right_color = UiStyle.BRASS if c.tolls >= cost else UiStyle.BAD
	if entries.is_empty():
		note("Sold out. Come back tomorrow.")
		return
	var chosen: Dictionary = entries[picked]
	var price := ceili(chosen.price * (1.0 - discount()))
	_card.text = ItemText.card(chosen.item, c)
	act("Buy for %s" % UiStyle.number(price), buy.bind(picked, 1), c.tolls >= price)
	if int(chosen.item.qty) >= 5:
		act("Buy 5", buy.bind(picked, 5), c.tolls >= price * 5)


func buy(index: int, count := 1) -> int:
	var entries := ShopState.stock(_biome)
	var n := 0
	var which: Dictionary = entries[index]
	for i in count:
		if entries.find(which) != index or not Vendors.buy(Game.character, entries, index, discount()):
			break
		n += 1
	if n > 0:
		Sfx.play(&"buy")
	else:
		ui.toast("You cannot pay for that." if Game.character.tolls < which.price * (1.0 - discount()) else "The bag is full.", &"bad")
	touch_up()
	return n


func _fill_sell() -> void:
	var c := Game.character
	var bag := c.bag.duplicate()
	bag.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vendors.sell_price(a) < Vendors.sell_price(b) if Crafting.is_gear(a) == Crafting.is_gear(b) else Crafting.is_gear(a))
	if bag.is_empty():
		note("The bag is empty.")
		return
	if not bag.any(func(i: Dictionary) -> bool: return int(i.uid) == picked):
		picked = int(bag[0].uid)
	var junk := 0
	for i: Dictionary in bag:
		row(i, ItemText.kind(i), UiStyle.number(Vendors.sell_price(i)), int(i.uid) == picked, pick.bind(int(i.uid))).right_color = UiStyle.BRASS
		junk += int(_is_junk(i))
		if int(i.uid) == picked:
			_card.text = ItemText.card(i, c)
	act("Sell for %s" % UiStyle.number(Vendors.sell_price(Crafting.find(c, picked))), sell.bind(picked))
	if junk > 0:
		act("Sell all common (%d)" % junk, sell_common)


func _is_junk(i: Dictionary) -> bool:
	return Crafting.is_gear(i) and i.rarity == &"common" and int(i.upgrade) == 0


func sell(uid: int) -> void:
	var item := Crafting.find(Game.character, uid)
	var go := func() -> void:
		if ShopState.sell(uid) > 0:
			Sfx.play(&"sell")
	if Loot.RARITIES.find(StringName(item.get("rarity", &"common"))) >= 3:
		ui.confirm("Sell %s?" % ItemText.title(item), "You can buy it back until you stop playing.", "Sell", go)
	else:
		go.call()


func sell_common() -> void:
	var paid := 0
	for i: Dictionary in Game.character.bag.filter(_is_junk):
		paid += ShopState.sell(int(i.uid))
	Sfx.play(&"sell")
	ui.toast("+%s Tolls" % UiStyle.number(paid), &"good")


func _fill_back() -> void:
	var sold := ShopState.sold()
	if sold.is_empty():
		note("What you sell waits here until you stop playing.")
		return
	picked = clampi(picked, 0, sold.size() - 1)
	for i in sold.size():
		row(sold[i].item, ItemText.kind(sold[i].item), UiStyle.number(sold[i].price), i == picked, pick.bind(i)).right_color = UiStyle.BRASS
	_card.text = ItemText.card(sold[picked].item, Game.character)
	act("Buy back for %s" % UiStyle.number(sold[picked].price), func() -> void:
		if not ShopState.buy_back(picked):
			ui.toast("Not enough Tolls, or no room.", &"bad")
		touch_up(), Game.character.tolls >= int(sold[picked].price))
