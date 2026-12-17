class_name QuestLog
extends RefCounted
## State machine over CharacterData.quests. No scene access.
## Entry: {state: "active" | "ready" | "done", progress: {objective id: int}, tracked: bool, quest: {...} for bounties only}.
##  available -> accept() -> active -> (all objectives) ready -> complete() -> done. Bounties leave the log when completed.
## Feed it two ways: event() for things that happen in the world, or advance() for an object placed for one exact objective.

const Quests := preload("res://data/quests.gd")
const Biomes := preload("res://data/biomes.gd")
const Enemies := preload("res://data/enemies.gd")
const EARLY := 2 ## a quest may be taken this many levels early
const MAX_BOUNTIES := 3


## The quest's definition: the table row, or the rolled copy kept in the log for a bounty.
static func quest(c: CharacterData, id: StringName) -> Dictionary:
	return c.quests.get(id, {}).get("quest", Quests.ALL.get(id, {}))


static func state(c: CharacterData, id: StringName) -> String:
	return c.quests.get(id, {}).get("state", "")


static func can_accept(c: CharacterData, id: StringName) -> bool:
	var q: Dictionary = Quests.ALL.get(id, {})
	return not q.is_empty() and q.kind != "bounty" and not c.quests.has(id) and c.level >= int(q.level) - EARLY \
		and q.requires.all(func(r: StringName) -> bool: return state(c, r) == "done")


## Quests a giver can offer now, main story first. No giver means everywhere.
static func available(c: CharacterData, giver := &"") -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in Quests.ALL:
		if (giver == &"" or Quests.ALL[id].giver == giver) and can_accept(c, id):
			out.append(id)
	return out


static func accept(c: CharacterData, id: StringName) -> bool:
	if not can_accept(c, id):
		return false
	_start(c, id, {})
	return true


static func _start(c: CharacterData, id: StringName, rolled: Dictionary) -> void:
	var entry := {"state": "active", "progress": {}, "tracked": true}
	if not rolled.is_empty():
		entry.quest = rolled
	c.quests[id] = entry
	Events.quest_updated.emit(id)


static func is_open(c: CharacterData, id: StringName, o: Dictionary) -> bool:
	if _met(c, id, o):
		return false
	var by_id := {}
	for other: Dictionary in quest(c, id).objectives:
		by_id[other.id] = other
		# Taking one branch of a choice closes the others.
		if o.get("choice", "") != "" and other.get("choice", "") == o.choice and _met(c, id, other):
			return false
	return o.get("after", []).all(func(a: StringName) -> bool: return _group_met(c, id, by_id[a]))


static func _met(c: CharacterData, id: StringName, o: Dictionary) -> bool:
	return progress(c, id, o.id) >= int(o.count)


static func _group_met(c: CharacterData, id: StringName, o: Dictionary) -> bool:
	return _met(c, id, o) or (o.get("choice", "") != "" and quest(c, id).objectives.any(func(x: Dictionary) -> bool: return x.get("choice", "") == o.choice and _met(c, id, x)))


static func progress(c: CharacterData, id: StringName, objective: StringName) -> int:
	return int(c.quests.get(id, {}).get("progress", {}).get(objective, 0))


## Objectives to show now: open ones and finished ones, not those still waiting on `after`.
static func visible_objectives(c: CharacterData, id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o: Dictionary in quest(c, id).get("objectives", []):
		if _met(c, id, o) or is_open(c, id, o):
			out.append(o)
	return out


static func advance(c: CharacterData, id: StringName, objective: StringName, amount := 1) -> bool:
	if state(c, id) != "active" or amount <= 0:
		return false
	for o: Dictionary in quest(c, id).objectives:
		if StringName(o.id) == objective and is_open(c, id, o):
			c.quests[id].progress[objective] = mini(int(o.count), progress(c, id, objective) + amount)
			if quest(c, id).objectives.all(func(x: Dictionary) -> bool: return _group_met(c, id, x)):
				c.quests[id].state = "ready"
			Events.quest_updated.emit(id)
			return true
	return false


## Something happened: type is an objective type, target what it happened to. Returns the quests that moved.
static func event(c: CharacterData, type: String, target: String, amount := 1) -> Array[StringName]:
	var moved: Array[StringName] = []
	for id: StringName in c.quests.keys():
		if state(c, id) != "active":
			continue
		for o: Dictionary in quest(c, id).objectives:
			if o.type == type and _matches(String(o.target), target) and advance(c, id, o.id, amount):
				moved.append(id)
				break
	return moved


## "ruin:any" matches every ruin; "dungeon:saltbone:any" any dungeon there.
static func _matches(want: String, got: String) -> bool:
	return want == got or (want.count(":") == 1 and got.count(":") == 2 and got.begins_with(want + ":")) or (want.ends_with(":any") and got.begins_with(want.trim_suffix("any")))


## A kill counts for kill and boss objectives, and may drop the item of a collect objective that names this enemy as its source.
static func kill(c: CharacterData, enemy_id: StringName, biome: StringName, rng: RandomNumberGenerator) -> Array[StringName]:
	var row: Dictionary = Enemies.ALL.get(enemy_id, {})
	var moved: Array[StringName] = []
	if row.is_empty() or row.get("companion", false):
		return moved
	for id: StringName in c.quests.keys():
		if state(c, id) != "active":
			continue
		for o: Dictionary in quest(c, id).objectives:
			var counts := false
			match String(o.type):
				"kill", "boss": counts = kill_matches(String(o.target), row, biome)
				"collect":
					var s: Dictionary = o.get("source", {})
					counts = s.get("type", "") == "kill" and kill_matches(String(s.target), row, biome) and rng.randf() < float(s.get("chance", 1.0))
			if counts and advance(c, id, o.id):
				moved.append(id)
				break
	return moved


## Kill targets: enemy id | family:<id> | biome:<id> | tier:elite | rare:any | elite:<biome>
static func kill_matches(want: String, row: Dictionary, biome: StringName) -> bool:
	var parts := want.split(":")
	match parts[0]:
		"family": return String(row.family) == parts[1]
		"biome": return String(biome) == parts[1]
		"tier": return String(row.tier) == parts[1]
		"elite": return row.tier == "elite" and String(biome) == parts[1]
		"rare": return row.get("rare", false)
	return String(row.id) == want


static func chosen(c: CharacterData, id: StringName) -> StringName:
	for o: Dictionary in quest(c, id).get("objectives", []):
		if o.get("choice", "") != "" and _met(c, id, o):
			return o.id
	return &""


## The giver's words for the quest's present state, including the branch taken.
static func dialogue(c: CharacterData, id: StringName) -> String:
	var d: Dictionary = quest(c, id).get("dialogue", {})
	match state(c, id):
		"": return d.get("offer", "")
		"active": return d.get("active", "")
	return d.get("by_choice", {}).get(chosen(c, id), d.get("complete", ""))


## Pays out a ready quest. Returns {xp, tolls, items:[instances], mount, talent_point, left:[items that did not fit]} or {}.
static func complete(c: CharacterData, id: StringName, rng: RandomNumberGenerator) -> Dictionary:
	if state(c, id) != "ready":
		return {}
	var q := quest(c, id)
	var r: Dictionary = q.rewards.duplicate(true)
	var extra: Dictionary = r.get("by_choice", {}).get(chosen(c, id), {})
	var out := {"xp": int(r.xp), "tolls": int(r.tolls) + int(extra.get("tolls", 0)), "items": [], "mount": StringName(r.get("mount", extra.get("mount", &""))), "talent_point": int(r.get("talent_point", 0)), "left": []}
	for spec: Dictionary in r.get("items", []) + extra.get("items", []):
		out.items.append(make_reward(spec, int(q.level), c, rng))
	if q.kind == "bounty":
		c.quests.erase(id)
		c.stats_log["bounties"] = int(c.stats_log.get("bounties", 0)) + 1
	else:
		c.quests[id].state = "done"
		c.quests[id].tracked = false
	c.bonus_talent_points += out.talent_point
	if out.mount != &"" and not c.mounts.has(out.mount):
		c.mounts.append(out.mount)
		if c.active_mount == &"":
			c.active_mount = out.mount
	out.left = Loot.grant(c, out.items)
	c.add_tolls(out.tolls)
	c.add_xp(out.xp)
	Events.quest_completed.emit(id)
	return out


## spec: {base, qty} for stackables, or {slot?, rarity?, relic?, cls:bool} for gear. Gear suits the character unless cls is false.
static func make_reward(spec: Dictionary, level: int, c: CharacterData, rng: RandomNumberGenerator) -> Dictionary:
	if spec.has("base"):
		return Loot.stack(spec.base, int(spec.get("qty", 1)))
	var constraints := spec.duplicate()
	constraints.erase("cls")
	if spec.get("cls", true):
		constraints.cls = c.cls
	return Loot.roll_item(maxi(level, mini(c.level, level + 2)), 1.0, rng, constraints)


## Story quests cannot be dropped.
static func abandon(c: CharacterData, id: StringName) -> bool:
	if not (state(c, id) in ["active", "ready"]) or quest(c, id).kind == "main":
		return false
	c.quests.erase(id)
	Events.quest_updated.emit(id)
	return true


# --- bounties ---

## Fills in a template for a place and level. Same rng state, same bounty.
static func make_bounty(template: StringName, biome: StringName, level: int, rng: RandomNumberGenerator) -> Dictionary:
	var q: Dictionary = Quests.ALL[template].duplicate(true)
	var families: Array = Biomes.ALL[biome].enemies.keys()
	var family: StringName = families[rng.randi() % families.size()]
	var rares: Array = Biomes.ALL[biome].rares
	var rare: StringName = rares[rng.randi() % rares.size()]
	var band: Array = Biomes.ALL[biome].levels
	q.level = clampi(level, int(band[0]), int(band[1]))
	q.biome = biome
	var words := {"{biome}": biome, "{land}": Biomes.ALL[biome].name, "{family}": family, "{family_name}": Quests.FAMILY_NAMES[family], "{rare}": rare, "{rare_name}": Enemies.ALL[rare].name}
	for o: Dictionary in q.objectives:
		o.count = maxi(1, roundi(int(o.count) * rng.randf_range(0.8, 1.2)))
	q = _substitute(q, words)
	q.rewards = Quests.rewards(q.level, float(q.rewards.share), float(q.rewards.toll_mult), {"items": q.rewards.items})
	return q


static func _substitute(v: Variant, words: Dictionary) -> Variant:
	if v is Dictionary:
		for k: Variant in v.keys():
			v[k] = _substitute(v[k], words)
	elif v is Array:
		for i in v.size():
			v[i] = _substitute(v[i], words)
	elif v is String or v is StringName:
		var s := String(v)
		for w: String in words:
			s = s.replace(w, String(words[w]))
		return StringName(s) if v is StringName else s
	return v


## The board: up to `count` different bounties not already taken.
static func board(c: CharacterData, biome: StringName, rng: RandomNumberGenerator, count := 4) -> Array[Dictionary]:
	var ids: Array[StringName] = []
	for id: StringName in Quests.ALL:
		if Quests.ALL[id].kind == "bounty" and not c.quests.has(id):
			ids.append(id)
	var out: Array[Dictionary] = []
	while out.size() < count and not ids.is_empty():
		out.append(make_bounty(ids.pop_at(rng.randi() % ids.size()), biome, c.level, rng))
	return out


static func accept_bounty(c: CharacterData, q: Dictionary) -> bool:
	var held := c.quests.values().filter(func(e: Dictionary) -> bool: return e.has("quest")).size()
	if held >= MAX_BOUNTIES or c.quests.has(q.id) or q.get("kind") != "bounty":
		return false
	_start(c, q.id, q.duplicate(true))
	return true
