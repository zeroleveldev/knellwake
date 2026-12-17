class_name Loot
extends RefCounted
## Item and drop generation. Pure logic: every random choice comes from the RandomNumberGenerator passed in.
## Dropped items have uid 0; CharacterData.add_item() gives them a real one. Tolls and shards come back as items of
## type "currency" (base &"tolls" / &"shards", amount in qty); grant() pays them out.

const Items := preload("res://data/items.gd")
const Affixes := preload("res://data/affixes.gd")
const Classes := preload("res://data/classes.gd")

const RARITIES: Array[StringName] = [&"common", &"fine", &"rare", &"storied", &"relic"]
const RARITY_NAMES := {&"common": "Common", &"fine": "Fine", &"rare": "Rare", &"storied": "Storied", &"relic": "Relic"}
const RARITY_COLORS := {&"common": Color("a9a596"), &"fine": Color("6fa8dc"), &"rare": Color("e0b84c"), &"storied": Color("c77ddb"), &"relic": Color("4fd6b0")}
const AFFIX_COUNT := {&"common": [0, 0], &"fine": [1, 2], &"rare": [3, 4], &"storied": [5, 6], &"relic": [3, 3]}
const _RARITY_WEIGHT := [100.0, 52.0, 13.0, 1.8, 0.35]
const USABLE_BIAS := 0.45 ## share of rolls forced to suit the character; free rolls bring the usable total to about 65%
const RARE_PITY_START := 10 ## items without a rare or better before the odds climb
const RARE_PITY_CAP := 25 ## the next item is at least rare
const RELIC_PITY_START := 90
const RELIC_PITY_CAP := 220
const _SLOT_WEIGHT := {&"main_hand": 20, &"off_hand": 8, &"head": 11, &"chest": 12, &"hands": 11, &"legs": 11, &"feet": 11, &"amulet": 6, &"ring": 10}

## item: chance of an item. tolls: [chance, multiplier]. shards, consumable, material: chances. slots: weight changes.
const TABLES := {
	&"beast": {"item": 0.11, "tolls": [0.0, 0.0], "shards": 0.06, "consumable": 0.03, "slots": {&"hands": 18, &"feet": 18, &"chest": 16}},
	&"wood": {"item": 0.14, "tolls": [0.25, 0.8], "shards": 0.08, "consumable": 0.04, "slots": {&"main_hand": 26}},
	&"outlaw": {"item": 0.16, "tolls": [0.8, 1.3], "shards": 0.04, "consumable": 0.06, "slots": {&"main_hand": 26, &"ring": 14}},
	&"drowned": {"item": 0.15, "tolls": [0.6, 1.1], "shards": 0.05, "consumable": 0.04, "slots": {&"amulet": 12}},
	&"spirit": {"item": 0.13, "tolls": [0.3, 0.8], "shards": 0.14, "consumable": 0.03, "slots": {&"off_hand": 18, &"amulet": 12}},
	&"construct": {"item": 0.2, "tolls": [0.4, 1.4], "shards": 0.2, "consumable": 0.02, "slots": {&"off_hand": 14, &"head": 16}},
	&"soldier": {"item": 0.17, "tolls": [0.7, 1.2], "shards": 0.06, "consumable": 0.05, "slots": {&"main_hand": 26, &"chest": 18, &"legs": 16}},
	&"crystal": {"item": 0.16, "tolls": [0.4, 1.2], "shards": 0.18, "consumable": 0.02, "slots": {&"ring": 16, &"off_hand": 12}},
	&"hoard": {"item": 1.0, "tolls": [1.0, 14.0], "shards": 0.5, "consumable": 0.2, "slots": {&"ring": 22, &"amulet": 16}},
	&"rare": {"item": 1.0, "tolls": [1.0, 5.0], "shards": 0.8, "consumable": 0.2, "slots": {}},
	&"boss": {"item": 1.0, "tolls": [1.0, 12.0], "shards": 1.0, "consumable": 0.5, "slots": {}},
}
## items: [min, max], bonus: rarity bonus, floor: least rarity of the first item.
const CHESTS := {
	&"common_chest": {"items": [1, 2], "bonus": 0.4, "floor": &"common", "tolls": 3.0, "shards": 0.3, "consumable": 0.5},
	&"fine_chest": {"items": [2, 3], "bonus": 1.0, "floor": &"fine", "tolls": 5.0, "shards": 0.5, "consumable": 0.6},
	&"rare_chest": {"items": [2, 4], "bonus": 2.0, "floor": &"rare", "tolls": 8.0, "shards": 0.8, "consumable": 0.6},
	&"shard_chest": {"items": [1, 2], "bonus": 1.5, "floor": &"fine", "tolls": 2.0, "shards": 4.0, "consumable": 0.2},
	&"vault_chest": {"items": [3, 4], "bonus": 3.0, "floor": &"rare", "tolls": 10.0, "shards": 1.5, "consumable": 0.8},
	&"dungeon_chest": {"items": [3, 4], "bonus": 2.5, "floor": &"rare", "tolls": 9.0, "shards": 1.5, "consumable": 0.8},
	&"deep_chest": {"items": [4, 5], "bonus": 5.0, "floor": &"storied", "tolls": 14.0, "shards": 3.0, "consumable": 0.8},
}
const CLASS_SCHOOLS := {
	&"vanguard": [&"melee", &"physical", &"builder", &"block"], &"duskblade": [&"melee", &"crit", &"physical", &"poison", &"regen"], &"emberwright": [&"spell", &"fire", &"frost", &"storm", &"regen"],
	&"oathkeeper": [&"melee", &"spell", &"radiant", &"block", &"builder", &"heal"], &"strider": [&"ranged", &"crit", &"physical", &"regen", &"summon"],
	&"stormcaller": [&"spell", &"storm", &"physical", &"summon", &"regen"], &"spellreaver": [&"melee", &"spell", &"hollow", &"fire", &"builder"],
}
const _NAME_A := ["Ashen", "Bitter", "Borrowed", "Brackish", "Candle", "Cold", "Crooked", "Drowned", "Evening", "Failing", "Fallow", "Gallows", "Grey", "Harrow", "Hollow", "Hush", "Iron", "Kelp", "Lantern", "Last",
	"Lock", "Moth", "Nether", "Orphan", "Pale", "Pilgrim", "Quiet", "Raven", "Rime", "Rook", "Salt", "Shallow", "Silt", "Slack", "Sorrow", "Tallow", "Thorn", "Tide", "Vigil", "Widow"]
const _NAME_B := {
	&"main_hand": ["bite", "call", "edge", "fall", "fang", "hand", "knell", "needle", "reach", "song", "spite", "spur", "tongue", "toll", "wake", "word"],
	&"off_hand": ["gate", "guard", "lamp", "light", "lock", "wall", "ward", "watch"], &"head": ["brow", "crown", "gaze", "hood", "mask", "veil", "vigil"],
	&"chest": ["bark", "coat", "cage", "heart", "hide", "shell", "shroud"], &"hands": ["claw", "clasp", "fist", "grasp", "grip", "touch"], &"legs": ["gait", "girth", "kneel", "stance", "stride"],
	&"feet": ["march", "path", "step", "trail", "tread", "wander"], &"amulet": ["charm", "eye", "heart", "oath", "tear", "token"], &"ring": ["band", "bond", "coil", "knot", "loop", "promise"],
}


## Everything one enemy drops. `row` is the Enemies.ALL row, `character` may be null.
static func roll(row: Dictionary, level: int, character: CharacterData, rng: RandomNumberGenerator, toll_tier := 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if row.get("companion", false) or not TABLES.has(row.get("loot", &"")):
		return out
	var table: Dictionary = TABLES[row.loot]
	var tier := String(row.tier)
	var rare: bool = row.get("rare", false)
	var quantity := _stat(character, &"loot_quantity") * (1.0 + 0.05 * toll_tier)
	var bonus := _stat(character, &"loot_rarity") - 1.0 + 0.12 * toll_tier
	var expected: float = table.item * {"normal": 1.0, "elite": 5.5, "boss": 3.5}[tier] * quantity
	if tier == "elite":
		expected = clampf(expected, 0.9, 2.5)
		bonus += 1.5
	if rare:
		expected = 2.6 * quantity
		bonus += 2.0
	if tier == "boss":
		bonus += 5.0
	var count := int(expected) + int(rng.randf() < fposmod(expected, 1.0))
	for i in count:
		var c := {"slots": table.slots}
		if i == 0 and (tier == "boss" or rare):
			c.min_rarity = &"rare"
		out.append(_drop(level + (1 if tier == "boss" else 0), bonus, character, rng, c))
	_extras(out, table.tolls[0], table.tolls[1] * {"normal": 1.0, "elite": 2.5, "boss": 1.0}[tier], table.shards * (3.0 if tier != "normal" else 1.0), table.consumable, level, character, rng)
	if tier == "boss":
		out.append(stack(&"wardens_tear", 1))
		out.append(stack(&"knell_splinter", rng.randi_range(1, 2)))
	elif tier == "elite" and level >= 15 and rng.randf() < (0.5 if rare else 0.12):
		out.append(stack(&"knell_splinter", 1))
	if tier != "normal" and rng.randf() < 0.3:
		out.append(stack(&"bell_bronze", 1))
	return out


static func roll_chest(id: StringName, level: int, character: CharacterData, rng: RandomNumberGenerator, toll_tier := 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not CHESTS.has(id):
		return out
	var table: Dictionary = CHESTS[id]
	var bonus: float = table.bonus + _stat(character, &"loot_rarity") - 1.0 + 0.12 * toll_tier
	for i in rng.randi_range(table.items[0], table.items[1]):
		out.append(_drop(level, bonus, character, rng, {"min_rarity": table.floor} if i == 0 else {}))
	_extras(out, 1.0, table.tolls, table.shards, table.consumable, level, character, rng)
	if rng.randf() < 0.1 * table.items[1]:
		out.append(stack(&"bell_bronze", 1))
	return out


## Puts drops in the bag and pays out currency. Returns the items that did not fit.
static func grant(character: CharacterData, drops: Array) -> Array[Dictionary]:
	var left: Array[Dictionary] = []
	for item: Dictionary in drops:
		match StringName(item.base):
			&"tolls": character.add_tolls(int(item.qty))
			&"shards":
				character.shards += int(item.qty)
				Events.inventory_changed.emit()
			_:
				if not character.add_item(item):
					left.append(item)
	return left


static func stack(base: StringName, qty: int) -> Dictionary:
	return {"uid": 0, "base": base, "rarity": &"common", "ilvl": 1, "name": Items.BASES[base].name, "affixes": [], "qty": maxi(1, qty), "upgrade": 0, "relic": &""}


## constraints (all optional): base, relic, slot, slots{slot: weight}, types[weapon types], rarity, min_rarity, no_relic,
## cls: only items that suit this class, with properties it can use.
static func roll_item(ilvl: int, rarity_bonus: float, rng: RandomNumberGenerator, constraints := {}) -> Dictionary:
	ilvl = maxi(1, ilvl)
	var cls := StringName(constraints.get("cls", &""))
	var rarity := StringName(constraints.get("rarity", &""))
	if constraints.has("relic"):
		rarity = &"relic"
	if rarity == &"":
		rarity = _pick_rarity(rarity_bonus, rng, StringName(constraints.get("min_rarity", &"common")), constraints.get("no_relic", false))
	var relic := &""
	if rarity == &"relic":
		relic = StringName(constraints.get("relic", _pick_relic(ilvl, constraints, rng)))
		if relic == &"":
			rarity = &"storied"
	var base := StringName(Items.RELICS[relic].base) if relic != &"" else StringName(constraints.get("base", &""))
	if base == &"":
		base = _pick_base(ilvl, constraints, rng)
	var b: Dictionary = Items.BASES[base]
	var item := {"uid": 0, "base": base, "rarity": rarity, "ilvl": ilvl, "name": b.name, "affixes": [], "qty": 1, "upgrade": 0, "relic": relic}
	if String(b.slot) == "":
		item.rarity = &"common"
		return item
	var counts: Array = AFFIX_COUNT[rarity]
	add_affixes(item, rng.randi_range(counts[0], counts[1]), rng, cls)
	item.name = name_for(item, rng)
	return item


## Adds up to `count` new affixes (never two on the same stat; at most three of a kind). Returns how many were added.
static func add_affixes(item: Dictionary, count: int, rng: RandomNumberGenerator, cls := &"", kind := "") -> int:
	var b: Dictionary = Items.BASES[item.base]
	var added := 0
	for i in count:
		var used := {}
		var kinds := {"prefix": 0, "suffix": 0}
		for a: Dictionary in item.affixes:
			used[a.stat] = true
			kinds[Affixes.ALL[a.id].kind] += 1
		var ids: Array[StringName] = []
		var weights := PackedFloat32Array()
		for id in Affixes.allowed(StringName(b.slot), int(item.ilvl)):
			var a: Dictionary = Affixes.ALL[id]
			if used.has(a.stat) or (kind != "" and a.kind != kind) or (kind == "" and kinds[a.kind] >= 3) or (cls != &"" and not affix_suits(a, cls)):
				continue
			if a.stat == &"block_power" and b.type != &"shield":
				continue
			ids.append(id)
			weights.append(a.weight)
		if ids.is_empty():
			break
		item.affixes.append(Affixes.roll(ids[rng.rand_weighted(weights)], int(item.ilvl), rng))
		added += 1
	return added


static func affix_suits(affix: Dictionary, cls: StringName) -> bool:
	return affix["for"].is_empty() or affix["for"].any(func(s: StringName) -> bool: return s in CLASS_SCHOOLS[cls])


## Can the class use it, and is it the armour it prefers? Wrong-weight armour can be worn but does not count here.
static func suits(item: Dictionary, cls: StringName) -> bool:
	var b: Dictionary = Items.BASES[item.base]
	if item.get("relic", &"") != &"" and not (Items.RELICS[item.relic].cls in [&"", cls]):
		return false
	return _base_suits(b, cls)


static func name_for(item: Dictionary, rng: RandomNumberGenerator) -> String:
	var b: Dictionary = Items.BASES[item.base]
	match StringName(item.rarity):
		&"relic": return Items.RELICS[item.relic].name
		&"fine":
			var out: String = b.name
			for a: Dictionary in item.affixes:
				var row: Dictionary = Affixes.ALL[a.id]
				if row.kind == "prefix" and out == b.name:
					out = "%s %s" % [row.name, out]
				elif row.kind == "suffix" and not " of " in out:
					out = "%s %s" % [out, row.name]
			return out
		&"rare", &"storied":
			var second: Array = _NAME_B[b.slot]
			return "%s%s" % [_NAME_A[rng.randi() % _NAME_A.size()], second[rng.randi() % second.size()]] if rng.randf() < 0.5 else "%s %s" % [_NAME_A[rng.randi() % _NAME_A.size()], String(second[rng.randi() % second.size()]).capitalize()]
	return b.name


static func _stat(character: CharacterData, stat: StringName) -> float:
	return character.stats.mult(stat) if character else 1.0


## One item for this character, with the usable bias and the dry-spell counters (kept in stats_log, so they are saved).
static func _drop(level: int, bonus: float, character: CharacterData, rng: RandomNumberGenerator, constraints: Dictionary) -> Dictionary:
	var c := constraints.duplicate()
	if character == null:
		return roll_item(level, bonus, rng, c)
	if rng.randf() < USABLE_BIAS:
		c.cls = character.cls
	var dry := int(character.stats_log.get("loot_dry", 0))
	var relic_dry := int(character.stats_log.get("relic_dry", 0))
	bonus += 0.15 * maxi(0, dry - RARE_PITY_START)
	if dry >= RARE_PITY_CAP and RARITIES.find(c.get("min_rarity", &"common")) < 2:
		c.min_rarity = &"rare"
	if level >= 8 and (relic_dry >= RELIC_PITY_CAP or rng.randf() < 0.002 * maxi(0, relic_dry - RELIC_PITY_START) / 10.0):
		c.rarity = &"relic"
		c.cls = character.cls
	var item := roll_item(level, bonus, rng, c)
	var rank := RARITIES.find(item.rarity)
	character.stats_log["loot_dry"] = 0 if rank >= 2 else dry + 1
	character.stats_log["relic_dry"] = 0 if rank == 4 else relic_dry + 1
	return item


static func _extras(out: Array[Dictionary], toll_chance: float, toll_mult: float, shards: float, consumable: float, level: int, character: CharacterData, rng: RandomNumberGenerator) -> void:
	if rng.randf() < toll_chance:
		out.append(stack(&"tolls", roundi((2.0 + 0.9 * level) * toll_mult * rng.randf_range(0.7, 1.3) * _stat(character, &"gold_find"))))
	var n := int(shards) + int(rng.randf() < fposmod(shards, 1.0))
	if n > 0:
		out.append(stack(&"shards", roundi(n * (1.0 + 0.12 * level) * rng.randf_range(0.8, 1.4))))
	if rng.randf() < consumable:
		var ids: Array[StringName] = []
		for id: StringName in Items.BASES:
			if Items.BASES[id].type == &"consumable" and int(Items.BASES[id].ilvl) <= level:
				ids.append(id)
		out.append(stack(ids[rng.randi() % ids.size()], 1))


static func _pick_rarity(bonus: float, rng: RandomNumberGenerator, floor_rarity: StringName, no_relic: bool) -> StringName:
	var w := PackedFloat32Array()
	var least := RARITIES.find(floor_rarity)
	for i in RARITIES.size():
		# Better rarities gain more from a bonus, but with a taper, so stacking it never makes commons of relics.
		var gain: float = 1.0 + maxf(0.0, bonus) * [0.0, 0.5, 1.0, 1.1, 1.0][i]
		w.append(0.0 if i < least or (i == 4 and no_relic) else _RARITY_WEIGHT[i] * gain)
	return RARITIES[rng.rand_weighted(w)]


static func _pick_relic(ilvl: int, c: Dictionary, rng: RandomNumberGenerator) -> StringName:
	var ids: Array[StringName] = []
	var cls := StringName(c.get("cls", &""))
	for id: StringName in Items.RELICS:
		var r: Dictionary = Items.RELICS[id]
		var b: Dictionary = Items.BASES[r.base]
		if int(r.ilvl) > ilvl or (c.has("slot") and b.slot != c.slot) or (c.has("base") and r.base != c.base) or (c.has("types") and not (b.type in c.types)):
			continue
		if cls != &"" and not (r.cls in [&"", cls]):
			continue
		if cls != &"" and b.slot == &"off_hand" and not (b.type in Classes.ALL[cls].weapons):
			continue
		ids.append(id)
	return ids[rng.randi() % ids.size()] if not ids.is_empty() else &""


static func _base_suits(b: Dictionary, cls: StringName) -> bool:
	var c: Dictionary = Classes.ALL[cls]
	if b.slot in [&"main_hand", &"off_hand"]:
		return b.type in c.weapons
	return not b.has("armor_weight") or b.armor_weight == c.armor


static func _pick_base(ilvl: int, c: Dictionary, rng: RandomNumberGenerator) -> StringName:
	var cls := StringName(c.get("cls", &""))
	var slots: Dictionary = {StringName(c.slot): 1} if c.has("slot") else _SLOT_WEIGHT.merged(c.get("slots", {}), true)
	if c.has("types"):
		slots = {&"main_hand": 1, &"off_hand": 1}
	var by_slot := {}
	for id: StringName in Items.BASES:
		var b: Dictionary = Items.BASES[id]
		if not slots.has(b.slot) or int(b.ilvl) > ilvl or (c.has("types") and not (b.type in c.types)) or (cls != &"" and not _base_suits(b, cls)):
			continue
		by_slot.get_or_add(b.slot, []).append(id)
	if by_slot.is_empty():
		# This class has nothing in that slot (a Duskblade has no off hand), or the constraints contradict each other.
		var looser := c.duplicate()
		looser.erase("cls" if cls != &"" else "types")
		assert(looser.size() < c.size(), "no base fits %s" % c)
		return _pick_base(ilvl, looser, rng)
	var open := by_slot.keys()
	var slot: StringName = open[rng.rand_weighted(PackedFloat32Array(open.map(func(s: StringName) -> float: return float(slots[s]))))]
	var ids: Array = by_slot[slot]
	# Newer tiers are likelier than old ones, without hiding the old looks entirely.
	return ids[rng.rand_weighted(PackedFloat32Array(ids.map(func(id: StringName) -> float: return pow(3.0, Items.BASES[id].tier))))]
