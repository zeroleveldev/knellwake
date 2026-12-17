class_name Crafting
extends RefCounted
## The smith. Costs are {tolls, shards, materials:{base: qty}}. Actions find the item in the bag or worn, check, pay, then change it.

const Items := preload("res://data/items.gd")
const Affixes := preload("res://data/affixes.gd")
const MAX_UPGRADE := 10
const MAX_AFFIXES := 6
const _SALVAGE := {&"common": 2, &"fine": 5, &"rare": 12, &"storied": 28, &"relic": 60}
const _RARITY_COST := {&"common": 0.6, &"fine": 0.8, &"rare": 1.0, &"storied": 1.25, &"relic": 1.5}


static func find(c: CharacterData, uid: int) -> Dictionary:
	for item: Dictionary in c.bag + c.equipment.values():
		if int(item.uid) == uid:
			return item
	return {}


static func is_gear(item: Dictionary) -> bool:
	return not item.is_empty() and String(Items.BASES[item.base].slot) != ""


static func can_pay(c: CharacterData, cost: Dictionary) -> bool:
	if cost.is_empty() or c.tolls < int(cost.tolls) or c.shards < int(cost.shards):
		return false
	for m: StringName in cost.materials:
		if material_count(c, m) < int(cost.materials[m]):
			return false
	return true


static func material_count(c: CharacterData, base: StringName) -> int:
	var n := 0
	for item: Dictionary in c.bag:
		if StringName(item.base) == base:
			n += int(item.qty)
	return n


static func _pay(c: CharacterData, cost: Dictionary) -> void:
	c.add_tolls(-int(cost.tolls))
	c.shards -= int(cost.shards)
	for m: StringName in cost.materials:
		for item: Dictionary in c.bag:
			if StringName(item.base) == m:
				c.remove_item(int(item.uid), int(cost.materials[m]))
				break


static func _scale(item: Dictionary) -> float:
	return (1.0 + 0.09 * (int(item.ilvl) - 1)) * float(_RARITY_COST[StringName(item.rarity)])


# --- salvage ---

static func salvage_value(item: Dictionary) -> int:
	if not is_gear(item):
		return 0
	var spent := 0
	for u in int(item.get("upgrade", 0)):
		spent += int(_upgrade_step(item, u).shards)
	return roundi(_SALVAGE[StringName(item.rarity)] * (1.0 + 0.05 * (int(item.ilvl) - 1))) + spent / 2


## Bag items only, so nothing worn is lost by a misclick. Returns shards gained.
static func salvage(c: CharacterData, uid: int) -> int:
	for item: Dictionary in c.bag:
		if int(item.uid) == uid and is_gear(item):
			var n := salvage_value(item)
			c.shards += n
			c.remove_item(uid, int(item.qty))
			return n
	return 0


# --- upgrade ---

static func _upgrade_step(item: Dictionary, u: int) -> Dictionary:
	var cost := {"tolls": roundi(18.0 * pow(1.36, u) * _scale(item)), "shards": roundi(5.0 * pow(1.34, u) * _scale(item)), "materials": {}}
	if u >= 7:
		cost.materials[&"knell_splinter"] = u - 6
	if item.get("relic", &"") != &"" and u in [4, 9]:
		cost.materials[&"wardens_tear"] = 1
	return cost


## {} when it cannot go further.
static func upgrade_cost(item: Dictionary) -> Dictionary:
	return {} if not is_gear(item) or int(item.upgrade) >= MAX_UPGRADE else _upgrade_step(item, int(item.upgrade))


static func upgrade(c: CharacterData, uid: int) -> bool:
	var item := find(c, uid)
	var cost := upgrade_cost(item) if not item.is_empty() else {}
	if not can_pay(c, cost):
		return false
	_pay(c, cost)
	item.upgrade = int(item.upgrade) + 1
	_changed(c)
	return true


# --- properties ---

## Once a property has been reworked, only that one can be reworked again (item.reworked holds its index), at a rising price.
static func reroll_cost(item: Dictionary, index: int) -> Dictionary:
	if not is_gear(item) or index < 0 or index >= item.affixes.size() or int(item.get("reworked", index)) != index:
		return {}
	var n := int(item.get("rework_count", 0))
	var cost := {"tolls": roundi(30.0 * pow(1.3, mini(n, 10)) * _scale(item)), "shards": roundi(8.0 * pow(1.25, mini(n, 10)) * _scale(item)), "materials": {}}
	if item.get("relic", &"") != &"" and n == 0:
		cost.materials[&"wardens_tear"] = 1
	return cost


static func reroll(c: CharacterData, uid: int, index: int, rng: RandomNumberGenerator) -> bool:
	var item := find(c, uid)
	var cost := reroll_cost(item, index) if not item.is_empty() else {}
	if not can_pay(c, cost):
		return false
	var old: Dictionary = item.affixes[index]
	# The old property stays in the list while rolling, so the new one is always a different stat.
	if Loot.add_affixes(item, 1, rng, c.cls, Affixes.ALL[old.id].kind) == 0:
		return false
	_pay(c, cost)
	item.affixes[index] = item.affixes.pop_back()
	item.reworked = index
	item.rework_count = int(item.get("rework_count", 0)) + 1
	_changed(c)
	return true


## One added property per item, and never more than six. The item's rarity rises if it now has enough of them.
static func add_cost(item: Dictionary) -> Dictionary:
	if not is_gear(item) or item.affixes.size() >= MAX_AFFIXES or item.get("inscribed", false):
		return {}
	return {"tolls": roundi(60.0 * _scale(item)), "shards": roundi(16.0 * _scale(item)), "materials": {&"bell_bronze": 1 + int(item.affixes.size() >= 3)}}


static func add_affix(c: CharacterData, uid: int, rng: RandomNumberGenerator) -> bool:
	var item := find(c, uid)
	var cost := add_cost(item) if not item.is_empty() else {}
	if not can_pay(c, cost) or Loot.add_affixes(item, 1, rng, c.cls) == 0:
		return false
	_pay(c, cost)
	item.inscribed = true
	if item.rarity != &"relic":
		var was: StringName = item.rarity
		item.rarity = [&"common", &"fine", &"fine", &"rare", &"rare", &"storied", &"storied"][item.affixes.size()]
		if item.rarity != was:
			item.name = Loot.name_for(item, rng)
	_changed(c)
	return true


static func _changed(c: CharacterData) -> void:
	c.recalculate()
	Events.inventory_changed.emit()
