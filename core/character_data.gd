class_name CharacterData
extends RefCounted
## Everything that belongs to the character and is saved. No nodes in here.

const MAX_LEVEL := 30
const SLOTS: Array[StringName] = [&"main_hand", &"off_hand", &"head", &"chest", &"hands", &"legs", &"feet", &"amulet", &"ring1", &"ring2"]
const BAG_SIZE := 60
const HOTBAR_SIZE := 5
const TWO_HANDED: Array[StringName] = [&"greatsword", &"greataxe", &"staff", &"bow"]
const SAVED: Array[StringName] = [&"name", &"race", &"cls", &"appearance", &"level", &"xp", &"tolls", &"shards", &"bag", &"equipment",
	&"talents", &"bonus_talent_points", &"hotbar", &"quests", &"mounts", &"active_mount", &"flasks", &"max_flasks", &"health", &"stats_log", &"next_uid"]

var name := "Wakebound"
var race := &"human"
var cls := &"vanguard"
var appearance: Dictionary = {}
var level := 1
var xp := 0
var tolls := 0
var shards := 0
var bag: Array = []
var equipment: Dictionary = {} ## slot -> item
var talents: Dictionary = {} ## id -> rank
var bonus_talent_points := 0
var hotbar: Array = []
var quests: Dictionary = {}
var mounts: Array = []
var active_mount := &""
var flasks := 4
var max_flasks := 4
var health := -1.0 ## -1 means full
var stats_log: Dictionary = {} ## kills, deaths, time_played ...
var next_uid := 1

var stats := StatBlock.new()
var _flags: Dictionary[StringName, float] = {}
var _ability_cache: Dictionary[StringName, Dictionary] = {}


static func create(p_name: String, p_race: StringName, p_cls: StringName, p_appearance := {}) -> CharacterData:
	var c := CharacterData.new()
	c.name = p_name
	c.race = p_race
	c.cls = p_cls
	c.appearance = p_appearance.duplicate(true)
	for base_id: Variant in DB.cls(p_cls).get("start_items", []):
		var item := c.make_item(StringName(base_id))
		c.equipment[c.slot_for(item)] = item
	c.recalculate()
	c.hotbar = c.unlocked_abilities().slice(0, HOTBAR_SIZE)
	c.hotbar.resize(HOTBAR_SIZE)
	return c


func make_item(base_id: StringName, rarity := &"common", ilvl := 1) -> Dictionary:
	var item := {"uid": next_uid, "base": base_id, "rarity": rarity, "ilvl": ilvl, "name": DB.item_base(base_id).get("name", "?"),
		"affixes": [], "qty": 1, "upgrade": 0, "relic": &""}
	next_uid += 1
	return item


# --- progression ---

static func xp_to_next(lvl: int) -> int:
	return roundi(60.0 * pow(lvl, 1.65) + 40.0 * lvl)


## Returns the number of levels gained.
func add_xp(amount: int) -> int:
	if level >= MAX_LEVEL or amount <= 0:
		return 0
	var gained := roundi(amount * stats.mult(&"xp_gain"))
	xp += gained
	Events.xp_gained.emit(gained)
	var ups := 0
	while level < MAX_LEVEL and xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		ups += 1
		recalculate()
		Events.leveled_up.emit(level)
		for id: Variant in DB.cls(cls).abilities:
			if int(DB.ability(id).level) == level:
				var free := hotbar.find(null)
				if free >= 0:
					hotbar[free] = StringName(id)
				Events.ability_unlocked.emit(StringName(id))
	if level >= MAX_LEVEL:
		xp = 0
	return ups


func unlocked_abilities() -> Array:
	return DB.cls(cls).abilities.filter(func(id: Variant) -> bool: return int(DB.ability(id).level) <= level)


func talent_points_total() -> int:
	var extra := 0
	if DB.race(race).get("flags", {}).has(&"extra_talents"):
		extra = int(level >= 10) + int(level >= 20)
	return level - 1 + bonus_talent_points + extra


func talent_points_spent() -> int:
	return talents.values().reduce(func(a: int, b: int) -> int: return a + b, 0)


func talent_points_free() -> int:
	return talent_points_total() - talent_points_spent()


func points_in_path(path: int) -> int:
	var n := 0
	var tree := DB.talents(cls)
	for id: Variant in talents:
		if tree.has(id) and int(tree[id].path) == path:
			n += int(talents[id])
	return n


func can_learn(id: StringName) -> bool:
	var t: Dictionary = DB.talents(cls).get(id, {})
	if t.is_empty() or talent_points_free() <= 0 or int(talents.get(id, 0)) >= int(t.max_rank):
		return false
	if points_in_path(int(t.path)) < int(t.get("points_in_path", 0)):
		return false
	return t.get("requires", []).all(func(r: Variant) -> bool: return int(talents.get(StringName(r), 0)) > 0)


func learn(id: StringName) -> bool:
	if not can_learn(id):
		return false
	talents[id] = int(talents.get(id, 0)) + 1
	recalculate()
	return true


func respec_cost() -> int:
	return 0 if level < 10 else 12 * level


func respec() -> bool:
	if tolls < respec_cost():
		return false
	tolls -= respec_cost()
	talents.clear()
	Events.currency_changed.emit(tolls)
	recalculate()
	return true


# --- items ---

func slot_for(item: Dictionary) -> StringName:
	var s := StringName(DB.item_base(item.base).get("slot", ""))
	if s == &"ring":
		return &"ring1" if not equipment.has(&"ring1") or equipment.has(&"ring2") else &"ring2"
	return s


func can_equip(item: Dictionary) -> bool:
	var b := DB.item_base(item.base)
	if not b.has("slot") or int(b.get("req_level", 1)) > level:
		return false
	return not (String(b.slot) in ["main_hand", "off_hand"]) or StringName(b.type) in DB.cls(cls).weapons


func add_item(item: Dictionary) -> bool:
	var b := DB.item_base(item.base)
	if b.get("stack", 1) > 1:
		for other: Dictionary in bag:
			if other.base == item.base:
				other.qty += item.qty
				Events.inventory_changed.emit()
				return true
	if bag.size() >= BAG_SIZE:
		return false
	if not item.has("uid") or item.uid <= 0:
		item.uid = next_uid
		next_uid += 1
	bag.append(item)
	Events.inventory_changed.emit()
	return true


func remove_item(uid: int, qty := 1) -> bool:
	for i in bag.size():
		if bag[i].uid == uid:
			bag[i].qty -= qty
			if bag[i].qty <= 0:
				bag.remove_at(i)
			Events.inventory_changed.emit()
			return true
	return false


## Moves an item from the bag to its slot. Anything displaced goes back to the bag.
func equip(uid: int, slot := &"") -> bool:
	var idx := bag.find_custom(func(i: Dictionary) -> bool: return i.uid == uid)
	if idx < 0 or not can_equip(bag[idx]):
		return false
	var item: Dictionary = bag[idx]
	var target := slot_for(item)
	if slot in [&"ring1", &"ring2"] and target in [&"ring1", &"ring2"]:
		target = slot
	var displaced: Array = []
	if equipment.has(target):
		displaced.append(equipment[target])
	var type := weapon_type_of(item)
	if target == &"main_hand" and type in TWO_HANDED and equipment.has(&"off_hand"):
		displaced.append(equipment[&"off_hand"])
	if target == &"off_hand" and weapon_type() in TWO_HANDED and equipment.has(&"main_hand"):
		displaced.append(equipment[&"main_hand"])
	if bag.size() - 1 + displaced.size() > BAG_SIZE:
		return false
	bag.remove_at(idx)
	for d: Dictionary in displaced:
		for s: StringName in equipment.keys():
			if equipment[s] == d:
				equipment.erase(s)
		bag.append(d)
	equipment[target] = item
	recalculate()
	Events.inventory_changed.emit()
	return true


func unequip(slot: StringName) -> bool:
	if not equipment.has(slot) or bag.size() >= BAG_SIZE:
		return false
	bag.append(equipment[slot])
	equipment.erase(slot)
	recalculate()
	Events.inventory_changed.emit()
	return true


func add_tolls(amount: int) -> void:
	tolls = maxi(0, tolls + amount)
	Events.currency_changed.emit(tolls)


func weapon_type_of(item: Dictionary) -> StringName:
	return StringName(DB.item_base(item.base).get("type", "")) if not item.is_empty() else &""


func weapon_type() -> StringName:
	return weapon_type_of(equipment.get(&"main_hand", {}))


# --- derived values ---

static func upgrade_mult(item: Dictionary) -> float:
	return 1.0 + 0.08 * int(item.get("upgrade", 0))


## Item level strength curve, shared by weapons, armour and enemy tables.
static func ilvl_mult(ilvl: int) -> float:
	return pow(1.09, ilvl - 1)


func recalculate() -> void:
	stats.clear()
	_flags.clear()
	_ability_cache.clear()
	var c := DB.cls(cls)
	var r := DB.race(race)
	for s: Variant in c.base:
		stats.add_base(StringName(s), float(c.base[s]))
	for s: Variant in c.growth:
		stats.add_base(StringName(s), float(c.growth[s]) * (level - 1))
	for m: Dictionary in r.get("mods", []):
		stats.add_mod(m)
	_add_flags(r.get("flags", {}))
	_add_flags(c.get("flags", {}))
	for item: Dictionary in equipment.values():
		var b := DB.item_base(item.base)
		var scale := ilvl_mult(int(item.ilvl)) * upgrade_mult(item)
		stats.add_base(&"armor", float(b.get("armor", 0.0)) * scale)
		if b.slot == "main_hand" or b.slot == &"main_hand":
			stats.add_base(&"weapon_damage", float(b.get("damage", 0.0)) * scale)
		for m: Dictionary in b.get("mods", []):
			stats.add_mod(m)
		for a: Dictionary in item.affixes:
			stats.add_mod(a)
		if item.get("relic", &"") != &"":
			_apply_effects(DB.relic(item.relic).get("effects", []), 1)
	var tree := DB.talents(cls)
	for id: Variant in talents:
		if tree.has(id):
			_apply_effects(tree[id].effects, int(talents[id]))
	# Attributes feed derived stats last, so their own bonuses count.
	var vigor := stats.value(&"vigor")
	stats.add_base(&"max_health", vigor * 6.0)
	stats.add_base(&"max_stamina", vigor * 0.4)
	stats.add(&"melee_damage", "inc", stats.value(&"might") * 0.01)
	stats.add_base(&"poise", stats.value(&"might") * 0.3)
	stats.add(&"ranged_damage", "inc", stats.value(&"grace") * 0.01)
	stats.add_base(&"crit_chance", stats.value(&"grace") * 0.001)
	stats.add(&"spell_damage", "inc", stats.value(&"wit") * 0.01)
	stats.add(&"resource_regen", "inc", stats.value(&"wit") * 0.004)
	Events.character_changed.emit()


func flag(id: StringName) -> float:
	return _flags.get(id, 0.0)


func _add_flags(flags: Dictionary) -> void:
	for f: Variant in flags:
		_flags[StringName(f)] = _flags.get(StringName(f), 0.0) + float(flags[f])


func _apply_effects(effects: Array, rank: int) -> void:
	for e: Dictionary in effects:
		match String(e.type):
			"stat": stats.add_mod(e, rank)
			"flag": _add_flags({e.flag: float(e.value) * rank})


## The ability with every talent and relic change applied. Cached until the next recalculate().
func ability(id: StringName) -> Dictionary:
	if _ability_cache.has(id):
		return _ability_cache[id]
	var a := DB.ability(id).duplicate(true)
	var tree := DB.talents(cls)
	for t: Variant in talents:
		if tree.has(t):
			_modify_ability(a, id, tree[t].effects, int(talents[t]))
	for item: Dictionary in equipment.values():
		if item.get("relic", &"") != &"":
			_modify_ability(a, id, DB.relic(item.relic).get("effects", []), 1)
	_ability_cache[id] = a
	return a


static func _modify_ability(a: Dictionary, id: StringName, effects: Array, rank: int) -> void:
	for e: Dictionary in effects:
		if String(e.type) != "ability" or not (StringName(e.ability) in [id, &"*"]):
			continue
		var target := a
		var parts := String(e.key).split(".")
		for i in parts.size() - 1:
			if not (target.get(parts[i]) is Dictionary):
				target[parts[i]] = {}
			target = target[parts[i]]
		var key := parts[-1]
		match String(e.op):
			"set": target[key] = e.value.duplicate(true) if e.value is Dictionary or e.value is Array else e.value
			"add": target[key] = target.get(key, 0) + e.value * rank
			"mul": target[key] = float(target.get(key, 0)) * pow(float(e.value), rank)


# --- saving ---

func to_dict() -> Dictionary:
	var d := {}
	for k in SAVED:
		var v: Variant = get(k)
		d[String(k)] = v.duplicate(true) if v is Dictionary or v is Array else v
	return d


static func from_dict(d: Dictionary) -> CharacterData:
	var c := CharacterData.new()
	for k in SAVED:
		if d.has(String(k)) and typeof(d[String(k)]) == typeof(c.get(k)):
			c.set(k, d[String(k)])
	c.recalculate()
	return c
