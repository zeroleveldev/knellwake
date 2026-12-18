class_name ShopState
extends RefCounted
## What shops hold, remembered in Game.world_state.vars.shops so that bought things stay bought until the next restock.

static var buyback: Array[Dictionary] = [] ## [{item, price}], this session only
static var _buyback_of: CharacterData


## Days passed in the world. The world may keep `world_state.day`; until it does, GameUi counts midnights in vars.ui_day.
static func day() -> float:
	return float(Game.world_state.get("day", Game.world_state.get("vars", {}).get("ui_day", 0)))


static func biome_of(payload: Dictionary) -> StringName:
	if payload.has("biome"):
		return StringName(payload.biome)
	var n: Dictionary = QuestView.NPCs.ALL.get(StringName(payload.get("npc", &"")), {})
	if not n.is_empty():
		return n.biome
	return Game.world.biome_at(QuestView.here().x, QuestView.here().y) if is_instance_valid(Game.world) else &"gloamwood"


static func rng(what: String, biome: StringName) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%s|%s|%d" % [Game.world_state.get("seed", 0), what, biome, Vendors.restock_index(day())])
	return r


## The live stock: [{item, price}]. Buying changes it in place.
static func stock(biome: StringName) -> Array:
	var shops: Dictionary = Game.world_state.vars.get_or_add("shops", {})
	var now := Vendors.restock_index(day())
	var s: Dictionary = shops.get(String(biome), {})
	# Goods follow the buyer's level, so growing three levels also brings new ones.
	if s.is_empty() or int(s.index) != now or Game.character.level >= int(s.level) + 3:
		s = {"index": now, "level": Game.character.level, "entries": Vendors.stock(biome, Game.character, rng("vendor", biome))}
		shops[String(biome)] = s
	return s.entries


static func sold() -> Array[Dictionary]:
	if _buyback_of != Game.character:
		_buyback_of = Game.character
		buyback.clear()
	return buyback


static func sell(uid: int) -> int:
	var c := Game.character
	var item := {}
	for i: Dictionary in c.bag:
		if int(i.uid) == uid:
			item = i.duplicate(true)
	var paid := Vendors.sell(c, uid)
	if paid > 0:
		sold().push_front({"item": item, "price": paid})
		buyback.resize(mini(buyback.size(), 12))
	return paid


static func buy_back(index: int) -> bool:
	var c := Game.character
	if index < 0 or index >= sold().size():
		return false
	var e: Dictionary = buyback[index]
	if c.tolls < int(e.price) or not c.add_item(e.item):
		return false
	c.add_tolls(-int(e.price))
	buyback.remove_at(index)
	return true
