class_name Vendors
extends RefCounted
## Stock and prices. A stock entry is {item, price}. Seed the rng from world seed, settlement and restock_index(day) for stable stock.

const Items := preload("res://data/items.gd")
const Biomes := preload("res://data/biomes.gd")
const Classes := preload("res://data/classes.gd")
const RESTOCK_DAYS := 1.0 ## in world days
const SELL_SHARE := 0.2
const _RARITY_PRICE := {&"common": 1.0, &"fine": 2.4, &"rare": 6.0, &"storied": 15.0, &"relic": 40.0}
## weapons, armour, jewellery: how many of each. Settlements lean towards what their land is short of.
const STOCK := {
	&"gloamwood": {"weapons": 4, "armor": 4, "jewels": 1, "bonus": 0.2}, &"mirefen": {"weapons": 3, "armor": 5, "jewels": 2, "bonus": 0.5},
	&"saltbone": {"weapons": 4, "armor": 4, "jewels": 3, "bonus": 0.7}, &"hoarpeaks": {"weapons": 5, "armor": 5, "jewels": 1, "bonus": 0.9},
	&"cinderreach": {"weapons": 6, "armor": 5, "jewels": 1, "bonus": 1.1}, &"glasswild": {"weapons": 4, "armor": 4, "jewels": 4, "bonus": 1.6},
}


static func restock_index(world_days: float) -> int:
	return floori(world_days / RESTOCK_DAYS)


static func price(item: Dictionary) -> int:
	var b: Dictionary = Items.BASES[item.base]
	if String(b.slot) == "":
		return int(b.price) * int(item.get("qty", 1))
	var l := int(item.ilvl)
	return roundi(float(b.price) * (1.0 + 0.3 * (l - 1)) * float(_RARITY_PRICE[StringName(item.rarity)]) * (1.0 + 0.12 * int(item.get("upgrade", 0))))


static func sell_price(item: Dictionary) -> int:
	return maxi(1, roundi(price(item) * SELL_SHARE))


## The level of goods a settlement carries for this player: never above its land, never uselessly below it.
static func stock_level(biome: StringName, level: int) -> int:
	var band: Array = Biomes.ALL[biome].levels
	return clampi(level, int(band[0]), int(band[1]))


static func stock(biome: StringName, character: CharacterData, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s: Dictionary = STOCK[biome]
	var ilvl := stock_level(biome, character.level)
	var add := func(c: Dictionary, suited: bool) -> void:
		c.no_relic = true
		if suited:
			c.cls = character.cls
		var item := Loot.roll_item(ilvl, s.bonus, rng, c)
		out.append({"item": item, "price": price(item)})
	var has_off_hand: bool = Classes.ALL[character.cls].weapons.any(func(w: StringName) -> bool: return w in [&"shield", &"focus"])
	for i in int(s.weapons):
		# The first weapon always suits the buyer, so nobody is stuck with a starting weapon.
		add.call({"slot": &"main_hand"} if i < 3 or not has_off_hand else {"slot": &"off_hand"}, i == 0 or rng.randf() < 0.5)
	for i in int(s.armor):
		add.call({"slot": Items.ARMOR_SLOTS[rng.randi() % 5]}, rng.randf() < 0.6)
	for i in int(s.jewels):
		add.call({"slot": &"ring" if rng.randf() < 0.65 else &"amulet"}, true)
	for id: StringName in Items.BASES:
		var b: Dictionary = Items.BASES[id]
		if b.type == &"consumable" and int(b.ilvl) <= ilvl:
			var item := Loot.stack(id, rng.randi_range(2, 5))
			out.append({"item": item, "price": int(b.price)}) # price is for one
	out.append({"item": Loot.stack(&"bell_bronze", rng.randi_range(1, 2)), "price": 20 + 8 * ilvl})
	return out


## Buys one unit of a stack, or the whole item. Removes or reduces the entry in `stock`.
static func buy(character: CharacterData, entries: Array, index: int, discount := 0.0) -> bool:
	if index < 0 or index >= entries.size():
		return false
	var e: Dictionary = entries[index]
	var cost := ceili(e.price * (1.0 - discount))
	var bought: Dictionary = e.item.duplicate(true)
	bought.qty = 1
	if character.tolls < cost or not character.add_item(bought):
		return false
	character.add_tolls(-cost)
	e.item.qty = int(e.item.qty) - 1
	if e.item.qty <= 0:
		entries.remove_at(index)
	return true


static func sell(character: CharacterData, uid: int) -> int:
	for item: Dictionary in character.bag:
		if int(item.uid) == uid:
			var value := sell_price(item)
			character.remove_item(uid, int(item.qty))
			character.add_tolls(value)
			return value
	return 0
