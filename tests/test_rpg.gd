extends RefCounted
## Validates every table in data/ and the pure logic around them, then checks the balance model against its targets.

const Races := preload("res://data/races.gd")
const Classes := preload("res://data/classes.gd")
const Abilities := preload("res://data/abilities.gd")
const Talents := preload("res://data/talents.gd")
const Items := preload("res://data/items.gd")
const Affixes := preload("res://data/affixes.gd")
const Enemies := preload("res://data/enemies.gd")
const Flags := preload("res://data/flags.gd")
const Quests := preload("res://data/quests.gd")
const Npcs := preload("res://data/npcs.gd")
const Lore := preload("res://data/lore.gd")
const Shrines := preload("res://data/shrines.gd")
const Mounts := preload("res://data/mounts.gd")
const Biomes := preload("res://data/biomes.gd")
const WorldEvents := preload("res://data/events.gd")
const Curves := preload("res://data/curves.gd")

## From ARCHITECTURE.md.
const KIND_PARAMS := {
	"melee_arc": ["range", "angle", "hits"], "projectile": ["speed", "count", "spread", "pierce", "homing", "explode_radius"], "nova": ["radius"],
	"ground_aoe": ["range", "radius", "delay", "duration", "tick"], "dash_strike": ["distance", "width"], "blink": ["distance"], "leap": ["distance", "radius"],
	"chain": ["range", "chains"], "buff": ["duration", "mods", "flags"], "heal": ["amount"], "summon": ["unit", "duration", "count"],
	"trap": ["radius", "arm_time", "duration"], "beam": ["range", "duration", "tick"]}
const OPTIONAL := ["pierce", "homing", "explode_radius"]
const GENERIC := ["status", "knockback", "poise", "iframes", "leave_ground", "repeat", "charges", "on_kill_reset", "refund_on_crit", "heal_on_hit", "self_buff", "move_while_casting", "bonus_vs", "consume_status"]
const BASE_KEYS := ["id", "name", "desc", "icon", "level", "kind", "cost", "cooldown", "cast_time", "anim", "damage_type", "power"]
const ATTACK_KEYS := ["id", "anim", "kind", "range", "windup", "active", "recover", "power", "damage_type", "cooldown", "weight", "telegraph"]
const SUB_KEYS := {"status": ["id", "chance", "duration", "potency"], "leave_ground": ["radius", "duration", "power"], "self_buff": ["duration", "mods"], "bonus_vs": ["status", "more"]}
const ANIMS := "idle idle_combat walk_f walk_b walk_l walk_r run_f run_b run_l run_r sprint jump fall land dodge_f dodge_b dodge_l dodge_r block block_hit parry guard_break hit_f hit_b stagger knockdown get_up death death_2 attack_light_1h_1 attack_light_1h_2 attack_light_1h_3 attack_light_1h_4 attack_heavy_1h_1 attack_heavy_1h_2 attack_light_2h_1 attack_light_2h_2 attack_light_2h_3 attack_heavy_2h_1 attack_heavy_2h_2 attack_light_dagger_1 attack_light_dagger_2 attack_light_dagger_3 attack_light_dagger_4 attack_light_dagger_5 attack_heavy_dagger_1 attack_heavy_dagger_2 attack_light_staff_1 attack_light_staff_2 attack_light_staff_3 attack_heavy_staff_1 bow_draw bow_aim bow_release bow_heavy_release cast_forward cast_up cast_ground cast_channel cast_self dash_strike spin_attack leap leap_slam throw shout summon interact pickup drink mount dismount ride_idle ride_run sit talk work cheer enemy_slash_1 enemy_slash_2 enemy_slash_3 enemy_overhead enemy_thrust enemy_sweep enemy_cast enemy_shoot enemy_walk enemy_run enemy_idle"
const CREATURE_ANIMS := ["idle", "walk", "run", "attack_1", "attack_2", "attack_3", "hit", "stagger", "death", "howl"]
const ENEMY_MODELS := ["wolf", "rootbound", "brigand", "drowned", "spitter", "wisp", "scarab", "reaver", "sentinel", "rime_wolf", "revenant", "ice_golem", "cinder_hound", "ashen_soldier", "magma_brute", "shardling", "mirror_knight", "wyrmlet"]
const BOSS_MODELS := ["hroda", "sallow", "azhkarat", "jorund", "vharn", "osmerath"]

var t: Variant
var anims: PackedStringArray


func run(runner: Variant) -> void:
	t = runner
	anims = ANIMS.split(" ")
	_characters()
	_abilities()
	_talents()
	_items()
	_enemies()
	_world()
	_quests()
	_loot()
	_crafting()
	_vendors()
	_quest_log()
	_balance()


# --- shared checks ---

func _mod(m: Dictionary, where: String) -> void:
	var stat := StringName(m.get("stat", ""))
	t.ok(StatBlock.STATS.has(stat), "%s: unknown stat %s" % [where, stat])
	t.ok(String(m.get("op", "")) in ["flat", "inc", "more"], "%s: bad op" % where)
	t.ok((m.get("value") is float or m.get("value") is int) and float(m.value) != 0.0, "%s: bad value for %s" % [where, stat])
	if not stat in Affixes.EITHER:
		t.ok((m.op == "flat") == (stat in Affixes.FLAT), "%s: %s cannot use op %s" % [where, stat, m.op])


func _flag(f: Variant, where: String) -> void:
	t.ok(Flags.ALL.has(StringName(f)), "%s: unlisted flag %s" % [where, f])


func _action(a: Dictionary, allowed_base: Array, where: String) -> void:
	var kind := String(a.get("kind", ""))
	t.ok(KIND_PARAMS.has(kind), "%s: unknown kind %s" % [where, kind])
	if not KIND_PARAMS.has(kind):
		return
	for k: String in allowed_base:
		t.ok(a.has(k), "%s: missing %s" % [where, k])
	t.ok(StringName(a.damage_type) in DamageInfo.TYPES, "%s: damage type" % where)
	for k: Variant in a:
		t.ok(String(k) in allowed_base or String(k) in KIND_PARAMS[kind] or String(k) in GENERIC or (kind == "heal" and String(k) == "radius"), "%s: undocumented key %s" % [where, k])
	if a.has("status"):
		t.ok(StringName(a.status.id) in Combatant.STATUS_IDS, "%s: status" % where)
		t.ok(float(a.status.chance) > 0.0 and float(a.status.duration) > 0.0, "%s: status numbers" % where)
		if StringName(a.status.id) in Combatant.DOT_TYPES:
			t.ok(float(a.status.get("potency", 0.0)) > 0.0, "%s: %s without potency" % [where, a.status.id])
	if a.has("bonus_vs"):
		t.ok(StringName(a.bonus_vs.status) in Combatant.STATUS_IDS, "%s: bonus_vs" % where)
	if StringName(a.get("consume_status", "")) != &"":
		t.ok(StringName(a.consume_status) in Combatant.STATUS_IDS, "%s: consume_status" % where)
	for sub: String in SUB_KEYS:
		for k: Variant in a.get(sub, {}):
			t.ok(String(k) in SUB_KEYS[sub], "%s: %s.%s" % [where, sub, k])
	for m: Dictionary in a.get("mods", []) + a.get("self_buff", {}).get("mods", []):
		_mod(m, where)
	for f: Variant in a.get("flags", {}):
		_flag(f, where)
	if kind == "summon":
		t.ok(Enemies.ALL.has(StringName(a.unit)), "%s: unit %s" % [where, a.unit])


func _effect(e: Dictionary, abilities: Array, where: String) -> void:
	match String(e.get("type", "")):
		"stat": _mod(e, where)
		"flag":
			_flag(e.flag, where)
			t.ok(float(e.value) != 0.0, where + ": empty flag")
		"ability":
			t.ok(StringName(e.ability) == &"*" or StringName(e.ability) in abilities, "%s: ability %s" % [where, e.ability])
			t.ok(String(e.op) in ["set", "add", "mul"], where + ": op")
			var top := String(e.key).split(".")[0]
			t.ok(top in BASE_KEYS or top in GENERIC or (StringName(e.ability) != &"*" and top in KIND_PARAMS[String(Abilities.ALL[e.ability].kind)]), "%s: key %s does not fit %s" % [where, e.key, e.ability])
		_: t.ok(false, where + ": unknown effect type")


func _learn_all(c: CharacterData, path: int) -> void:
	var moved := true
	while moved:
		moved = false
		for id: StringName in Talents.ALL[c.cls]:
			if Talents.ALL[c.cls][id].path == path and c.learn(id):
				moved = true


# --- tables ---

func _characters() -> void:
	t.eq(Races.ALL.keys(), [&"human", &"elf", &"dwarf", &"stoneborn", &"fenn", &"ashkin"], "all races")
	for id: StringName in Races.ALL:
		var r: Dictionary = Races.ALL[id]
		t.eq(r.id, id, "race id")
		for m: Dictionary in r.mods:
			_mod(m, "race " + id)
		for f: Variant in r.flags:
			_flag(f, "race " + id)
	t.eq(Classes.ALL.size(), 7, "all classes")
	for id: StringName in Classes.ALL:
		var c: Dictionary = Classes.ALL[id]
		t.eq(c.abilities.size(), 8, "%s has 8 abilities" % id)
		t.eq(c.abilities.map(func(a: StringName) -> int: return Abilities.ALL[a].level), [1, 1, 3, 6, 10, 14, 18, 24], "%s unlock levels" % id)
		for s: Variant in c.base:
			t.ok(StatBlock.STATS.has(s), "%s base %s" % [id, s])
		for s: Variant in c.growth:
			t.ok(StatBlock.STATS.has(s), "%s growth %s" % [id, s])
		for k: String in ["id", "name", "color", "max", "regen", "decay", "on_hit", "on_hurt", "on_block", "on_dodge"]:
			t.ok(c.resource.has(k), "%s resource %s" % [id, k])
		t.eq(float(c.resource.max), float(c.base[&"max_resource"]), "%s resource maximum agrees" % id)
		t.ok(float(c.resource.regen) > 0.0 or float(c.resource.on_hit) > 0.0, "%s can gain its resource" % id)
		for f: Variant in c.flags:
			_flag(f, "class " + id)
		for w: StringName in c.weapons:
			t.ok(w in Items.WEAPON_TYPES + [&"shield", &"focus"], "%s weapon %s" % [id, w])
		for race: StringName in Races.ALL:
			var ch := CharacterData.create("T", race, id)
			t.ok(ch.equipment.has(&"main_hand"), "%s starts armed" % id)
			for item: Dictionary in ch.equipment.values():
				t.ok(ch.can_equip(item), "%s may use %s" % [id, item.base])
		t.ok(CharacterData.create("T", &"human", id).ability(c.abilities[0]).cost <= c.resource.max, "%s can afford its first ability" % id)
	t.eq(CharacterData.create("T", &"human", &"vanguard").weapon_type(), &"greatsword", "vanguard starts with a greatsword")
	for l in range(1, 30):
		t.eq(Curves.xp_to_next(l), CharacterData.xp_to_next(l), "xp curve copy, level %d" % l)
	t.eq(Curves.MAX_LEVEL, CharacterData.MAX_LEVEL, "max level copy")


func _abilities() -> void:
	t.eq(Abilities.ALL.size(), 56, "56 abilities")
	var owned := {}
	for c: StringName in Classes.ALL:
		for id: StringName in Classes.ALL[c].abilities:
			t.ok(not owned.has(id), "%s belongs to one class" % id)
			owned[id] = c
	for id: StringName in Abilities.ALL:
		var a: Dictionary = Abilities.ALL[id]
		t.ok(owned.has(id), "%s has an owner" % id)
		_action(a, BASE_KEYS, "ability " + id)
		for k: String in KIND_PARAMS[a.kind]:
			t.ok(a.has(k) or k in OPTIONAL, "%s: needs %s" % [id, k])
		t.ok(a.anim in anims, "%s: animation %s" % [id, a.anim])
		t.ok(String(a.desc).length() > 10 and String(a.name) != "", "%s: text" % id)
		t.ok(float(a.power) > 0.0 or a.kind in ["buff", "heal", "summon", "blink"], "%s: does something" % id)
		t.ok(float(a.cooldown) >= 1.0, "%s: cooldown" % id)
		if a.kind == "summon":
			t.ok(Enemies.ALL[a.unit].get("companion", false), "%s: summons a companion" % id)


func _talents() -> void:
	var total := 0
	var behaviour := 0
	var used_flags := {}
	for cls: StringName in Classes.ALL:
		var tree: Dictionary = Talents.ALL[cls]
		var owned: Array = Classes.ALL[cls].abilities
		t.eq(tree.size(), 27, "%s has 27 talents" % cls)
		t.eq(Talents.PATHS[cls].size(), 3, "%s names its paths" % cls)
		var cells := {}
		var sets := {}
		for id: StringName in tree:
			var n: Dictionary = tree[id]
			var where := "talent " + id
			total += 1
			behaviour += int(n.effects.any(func(e: Dictionary) -> bool: return e.type != "stat"))
			t.ok(not cells.has([n.path, n.row, n.col]), where + ": cell is free")
			cells[[n.path, n.row, n.col]] = true
			t.ok(n.row in range(6) and n.col in range(3) and int(n.max_rank) >= 1, where + ": place")
			t.ok(not "{" in String(n.desc), where + ": unfilled text " + n.desc)
			for r: StringName in n.requires:
				t.ok(tree.has(r) and tree[r].path == n.path and tree[r].row < n.row, "%s: requires %s" % [where, r])
			for e: Dictionary in n.effects:
				_effect(e, owned, where)
				if e.type == "flag":
					used_flags[e.flag] = true
				if e.type == "ability" and e.op == "set":
					var key := "%s.%s" % [e.ability, e.key]
					t.ok(not sets.has(key), "%s: %s is also set by %s" % [where, key, sets.get(key)])
					sets[key] = id
		# Each path can be finished alone by a level 30 character, and no two capstones fit.
		for p in 3:
			var c := CharacterData.create("T", &"elf", cls)
			c.level = 30
			c.recalculate()
			_learn_all(c, p)
			for id: StringName in tree:
				if tree[id].path == p:
					t.eq(int(c.talents.get(id, 0)), int(tree[id].max_rank), "%s path %d reaches %s" % [cls, p, id])
			t.ok(c.talent_points_spent() <= 22 and c.talent_points_free() >= 7, "%s path %d leaves points for another (%d left)" % [cls, p, c.talent_points_free()])
			_learn_all(c, (p + 1) % 3)
			# Talented abilities must still be valid abilities.
			for id: StringName in owned:
				_action(c.ability(id), BASE_KEYS, "%s path %d %s" % [cls, p, id])
				t.ok(float(c.ability(id).power) >= 0.0 and float(c.ability(id).cost) > 0.0, "%s stays sane" % id)
			var capstones := c.talents.keys().filter(func(id: StringName) -> bool: return tree[id].row == 5)
			t.eq(capstones.size(), 1, "%s one capstone at level 30" % cls)
	t.eq(total, 189, "189 talents")
	t.ok(behaviour >= total * 0.6, "behaviour talents: %d of %d" % [behaviour, total])
	# A string path must reach a StringName key, or buff flags would be doubled up.
	var v := CharacterData.create("T", &"elf", &"vanguard")
	v.level = 30
	_learn_all(v, 2)
	t.near(v.ability(&"iron_bellow").flags[&"block_reflect"], 0.8, "talent adds a buff flag")
	t.eq(v.ability(&"iron_bellow").flags.size(), 2, "no duplicate flag keys")
	for id: StringName in Items.RELICS:
		for e: Dictionary in Items.RELICS[id].effects:
			if e.type == "flag":
				used_flags[e.flag] = true
	for table: Dictionary in [Races.ALL, Classes.ALL, Abilities.ALL, Shrines.ALL]:
		for row: Dictionary in table.values():
			for f: Variant in row.get("flags", {}):
				used_flags[StringName(f)] = true
	for f: StringName in Flags.ALL:
		t.ok(used_flags.has(f), "flag %s is used somewhere" % f)
	for f: StringName in Classes.ALL:
		t.ok(Flags.ELEMENT[f] in DamageInfo.TYPES, "class element")


func _items() -> void:
	for type: StringName in Items.WEAPON_TYPES + [&"shield", &"focus"]:
		for tier in [1, 2, 3, 4]:
			t.ok(Items.BASES.values().any(func(b: Dictionary) -> bool: return b.type == type and b.get("model") == "%s_%d" % [type, tier]), "%s tier %d" % [type, tier])
	for id: StringName in Items.BASES:
		var b: Dictionary = Items.BASES[id]
		t.eq(b.id, id, "base id")
		t.ok(String(b.slot) in ["main_hand", "off_hand", "head", "chest", "hands", "legs", "feet", "amulet", "ring", ""], "%s slot" % id)
		for m: Dictionary in b.mods + b.get("use", {}).get("mods", []):
			_mod(m, "base " + id)
		for f: Variant in b.get("use", {}).get("flags", {}):
			_flag(f, "base " + id)
	for id: StringName in Affixes.ALL:
		var a: Dictionary = Affixes.ALL[id]
		_mod({"stat": a.stat, "op": a.op, "value": a.max}, "affix " + id)
		t.ok(a.kind in ["prefix", "suffix"] and not a.slots.is_empty() and a.weight > 0, "affix %s shape" % id)
	t.ok(Affixes.ALL.size() >= 55, "about 60 affixes: %d" % Affixes.ALL.size())
	t.ok(Items.RELICS.size() >= 38, "about 40 relics: %d" % Items.RELICS.size())
	var every: Array = Abilities.ALL.keys()
	for id: StringName in Items.RELICS:
		var r: Dictionary = Items.RELICS[id]
		t.ok(Items.BASES.has(r.base) and String(Items.BASES[r.base].slot) != "", "relic %s base" % id)
		t.ok(r.effects.any(func(e: Dictionary) -> bool: return e.type != "stat"), "relic %s changes behaviour" % id)
		for e: Dictionary in r.effects:
			_effect(e, Classes.ALL[r.cls].abilities if r.cls != &"" else every, "relic " + id)
		if r.cls != &"":
			var c := CharacterData.create("T", &"elf", r.cls)
			c.level = 30
			var item := Loot.roll_item(30, 0.0, _rng(1), {"relic": id})
			t.ok(c.can_equip(item), "%s can use %s" % [r.cls, id])
			c.equipment[c.slot_for(item)] = item
			c.recalculate()
			for ab: StringName in Classes.ALL[r.cls].abilities:
				_action(c.ability(ab), BASE_KEYS, "relic %s on %s" % [id, ab])


func _enemies() -> void:
	var per_model := {}
	for id: StringName in Enemies.ALL:
		var e: Dictionary = Enemies.ALL[id]
		var where := "enemy " + id
		t.eq(e.id, id, where)
		for k: String in ["name", "family", "biome", "model", "rig", "scale", "tier", "health", "damage", "armor", "poise", "speed", "xp", "ai", "attacks", "resist", "loot", "sounds"]:
			t.ok(e.has(k), "%s: missing %s" % [where, k])
		t.ok(e.ai in Enemies.AI, where + ": ai")
		t.ok(e.biome == &"" or Biomes.ALL.has(e.biome), where + ": biome")
		for type: Variant in e.resist:
			t.ok(StringName(type) in DamageInfo.TYPES, where + ": resist")
		var ids := {}
		for a: Dictionary in e.attacks:
			t.ok(not ids.has(a.id), "%s: duplicate attack %s" % [where, a.id])
			ids[a.id] = true
			_action(a, ATTACK_KEYS, "%s %s" % [where, a.id])
			t.ok(a.telegraph in Enemies.TELEGRAPHS, where + ": telegraph")
			var good: bool = a.anim in CREATURE_ANIMS if e.rig in ["quadruped", "creature", "post"] else (a.anim in anims or (e.rig == "boss" and String(a.anim).begins_with("boss_")))
			t.ok(good, "%s: animation %s for rig %s" % [where, a.anim, e.rig])
			if float(a.power) >= 1.5 and not e.get("companion", false):
				t.ok(float(a.windup) >= 0.4, "%s %s: heavy blows are readable" % [where, a.id])
		if e.get("companion", false):
			continue
		t.ok(Loot.TABLES.has(e.loot), where + ": loot table")
		t.ok(not e.attacks.is_empty(), where + ": attacks")
		if e.tier == "boss":
			t.ok(e.model in BOSS_MODELS, where + ": model")
			t.eq(float(e.phases[0].at), 1.0, where + ": first phase")
			var last := 2.0
			var seen := {}
			for p: Dictionary in e.phases:
				t.ok(float(p.at) < last, where + ": phases descend")
				last = p.at
				for a: StringName in p.attacks:
					seen[a] = true
					t.ok(ids.has(a), "%s: phase attack %s" % [where, a])
			t.eq(seen.size(), ids.size(), where + ": every attack is used in a phase")
		else:
			t.ok(e.model in ENEMY_MODELS, where + ": model")
			if int(e.spawn_weight) > 0:
				per_model[e.model] = per_model.get(e.model, 0) + 1
	for m: String in ENEMY_MODELS:
		t.ok(per_model.get(m, 0) >= 3, "%s has a base and variants" % m)
	for m: String in BOSS_MODELS:
		t.ok(Enemies.ALL.has(StringName(m)), "boss " + m)
	for id: StringName in Enemies.MODIFIERS:
		for m: Dictionary in Enemies.MODIFIERS[id].mods:
			_mod(m, "modifier " + id)
		for a: Dictionary in Enemies.MODIFIERS[id].attacks:
			_action(a, ATTACK_KEYS, "modifier " + id)
	var low := Enemies.scaled(Enemies.ALL[&"gloam_wolf"], 5)
	var high := Enemies.scaled(Enemies.ALL[&"gloam_wolf"], 6)
	for k: String in low:
		t.ok(high[k] > low[k], "enemy %s rises with level" % k)


func _world() -> void:
	var rng := _rng(5)
	for b: StringName in Biomes.ORDER:
		var row: Dictionary = Biomes.ALL[b]
		t.eq(Enemies.ALL[row.boss].biome, b, "%s boss" % b)
		for f: StringName in row.enemies:
			t.ok(Quests.FAMILY_NAMES.has(f), "%s has a plural" % f)
			for tier: String in ["normal", "elite"]:
				t.ok(Enemies.ALL.values().any(func(e: Dictionary) -> bool: return e.family == f and e.biome == b and e.tier == tier and int(e.spawn_weight) > 0), "%s %s in %s" % [tier, f, b])
		for r: StringName in row.rares:
			t.ok(Enemies.ALL[r].get("rare", false) and Enemies.ALL[r].biome == b, "rare %s" % r)
		for e: Variant in Biomes.event_weights(b):
			t.ok(WorldEvents.ALL.has(e), "event %s" % e)
		for i in 50:
			t.eq(Enemies.ALL[Biomes.pick_enemy(b, rng)].biome, b, "spawn belongs to its biome")
		for role: StringName in [&"elder", &"giver", &"vendor", &"smith", &"healer", &"stablemaster"]:
			t.ok(not Npcs.in_settlement(b, role).is_empty(), "%s has a %s" % [b, role])
		t.ok(Npcs.SETTLEMENTS.has(b) and Npcs.GREETINGS[b].size() >= 3, "%s settlement" % b)
	t.eq(WorldEvents.ALL.size(), 10, "all events of the design bible")
	for id: StringName in WorldEvents.ALL:
		var e: Dictionary = WorldEvents.ALL[id]
		for wave: Array in e.waves:
			for g: Array in wave:
				t.ok(String(g[0]).begins_with("biome:") or Enemies.ALL.has(StringName(g[0])), "event %s enemy %s" % [id, g[0]])
		t.ok(e.ally == &"" or Enemies.ALL.has(e.ally), "event %s ally" % id)
		t.ok(e.loot == &"" or Loot.CHESTS.has(e.loot), "event %s chest" % id)
	for id: StringName in Shrines.ALL:
		for m: Dictionary in Shrines.ALL[id].mods:
			_mod(m, "shrine " + id)
	t.eq(Mounts.ALL.size(), 6, "six mounts")
	for id: StringName in Mounts.ALL:
		var s: Dictionary = Mounts.ALL[id].source
		match String(s.kind):
			"quest": t.eq(Quests.ALL[s.quest].rewards.mount, id, "quest gives mount %s" % id)
			"drop":
				for e: StringName in s.from:
					t.ok(Enemies.ALL.has(e), "mount drop source %s" % e)
			"vendor": t.ok(int(s.price) > 0, "mount price")
			_: t.ok(false, "mount source")
	for id: StringName in Lore.ALL:
		t.ok(Biomes.ALL.has(Lore.ALL[id].biome) and (Lore.ALL[id].place in Quests.PLACES or Lore.ALL[id].place in Quests.HIDDEN_PLACES), "lore %s" % id)
	t.ok(Lore.ALL.size() >= 38, "about 40 inscriptions")


func _quests() -> void:
	var kinds := {"main": 0, "side": 0, "bounty": 0}
	for id: StringName in Quests.ALL:
		var q: Dictionary = Quests.ALL[id]
		var where := "quest " + id
		kinds[q.kind] += 1
		if q.kind != "bounty":
			t.ok(Npcs.ALL.has(q.giver) and Npcs.ALL[q.giver].biome == q.biome, where + ": giver")
			var band: Array = Biomes.ALL[q.biome].levels
			t.ok(int(q.level) >= band[0] - 1 and int(q.level) <= band[1], where + ": level fits its land")
		for r: StringName in q.requires:
			t.ok(Quests.ALL.has(r) and Quests.ALL[r].kind != "bounty" and Quests.ALL[r].level <= q.level, "%s: requires %s" % [where, r])
		for k: String in ["offer", "active", "complete"]:
			t.ok(String(q.dialogue[k]).length() > 3, "%s: %s text" % [where, k])
		var ids := {}
		var groups := {}
		for o: Dictionary in q.objectives:
			t.ok(not ids.has(o.id), where + ": objective ids differ")
			for a: StringName in o.get("after", []):
				t.ok(ids.has(a), "%s: %s waits for an earlier objective" % [where, o.id])
			ids[o.id] = true
			t.ok(o.type in Quests.TYPES and int(o.count) >= 1 and String(o.text) != "", "%s: objective %s" % [where, o.id])
			var place := String(o.place).split(":")
			t.ok(place[0] in Quests.PLACES and (place[1] == "nearest" or place[1] == "{biome}" or Biomes.ALL.has(StringName(place[1]))), "%s: place %s" % [where, o.place])
			if o.type in ["visit", "dungeon"]:
				t.ok(String(o.target).get_slice(":", 0) in Quests.PLACES, "%s: goes to %s" % [where, o.target])
			if o.type in ["kill", "boss"]:
				_kill_target(o.target, where)
			if o.has("source"):
				_kill_target(o.source.target, where)
				t.ok(float(o.source.chance) >= 0.3, where + ": no miserable drop rates")
			if o.has("choice"):
				groups.get_or_add(o.choice, []).append(o.id)
		for g: Array in groups.values():
			t.ok(g.size() >= 2, where + ": a choice has branches")
			for branch: Variant in q.rewards.get("by_choice", {}).keys() + q.dialogue.get("by_choice", {}).keys():
				t.ok(branch in g, "%s: branch %s" % [where, branch])
		for spec: Dictionary in q.rewards.items:
			t.ok(not spec.has("base") or Items.BASES.has(spec.base), where + ": reward")
		t.ok(q.rewards.mount == &"" or Mounts.ALL.has(q.rewards.mount), where + ": mount")
	t.eq(kinds, {"main": 12, "side": 35, "bounty": 12}, "quest counts")


func _kill_target(target: String, where: String) -> void:
	if "{" in target:
		return
	var ok: bool = Enemies.ALL.has(StringName(target)) or target in ["rare:any", "tier:elite"]
	if target.begins_with("family:"):
		ok = Quests.FAMILY_NAMES.has(StringName(target.get_slice(":", 1)))
	elif target.begins_with("biome:") or target.begins_with("elite:"):
		ok = Biomes.ALL.has(StringName(target.get_slice(":", 1)))
	t.ok(ok, "%s: kill target %s" % [where, target])


# --- logic ---

func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func _valid_item(item: Dictionary, where: String) -> void:
	var b: Dictionary = Items.BASES.get(item.base, {})
	t.ok(not b.is_empty() and item.rarity in Loot.RARITIES and int(item.qty) >= 1 and String(item.name) != "", where + ": shape")
	for k: String in ["uid", "ilvl", "affixes", "upgrade", "relic"]:
		t.ok(item.has(k), where + ": has " + k)
	if String(b.slot) == "":
		return
	var counts: Array = Loot.AFFIX_COUNT[item.rarity]
	t.ok(item.affixes.size() >= counts[0] and item.affixes.size() <= counts[1], "%s: %s with %d affixes" % [where, item.rarity, item.affixes.size()])
	var seen := {}
	for a: Dictionary in item.affixes:
		var row: Dictionary = Affixes.ALL[a.id]
		t.ok(b.slot in row.slots and not seen.has(a.stat) and float(a.value) != 0.0, "%s: affix %s on %s" % [where, a.id, b.slot])
		t.ok(int(a.tier) <= Affixes.tier_for(int(item.ilvl)), where + ": tier allowed")
		seen[a.stat] = true
	t.ok((item.rarity == &"relic") == (item.relic != &""), where + ": relic agrees")


func _loot() -> void:
	var normals := Enemies.ALL.values().filter(func(e: Dictionary) -> bool: return e.tier == "normal" and int(e.spawn_weight) > 0)
	var usable := 0
	var items := 0
	var longest_dry := 0
	for cls: StringName in Classes.ALL:
		var c := CharacterData.create("T", &"elf", cls)
		var rng := _rng(hash(cls))
		var dry := 0
		for i in 900:
			var level := 1 + i % 30
			var row: Dictionary = normals[i % normals.size()] if i % 3 else Enemies.ALL[[&"gloam_howler", &"rare_gulp", &"jorund"][i / 3 % 3]]
			for item in Loot.roll(row, level, c, rng):
				_valid_item(item, "drop")
				if Items.BASES[item.base].slot == &"" or String(Items.BASES[item.base].slot) == "":
					continue
				items += 1
				usable += int(Loot.suits(item, cls))
				dry = 0 if Loot.RARITIES.find(item.rarity) >= 2 else dry + 1
				longest_dry = maxi(longest_dry, dry)
	t.ok(items > 2000, "enough drops to judge: %d" % items)
	var share := float(usable) / items
	t.ok(share > 0.58 and share < 0.75, "usable share is about 65%%: %.2f" % share)
	t.ok(longest_dry <= Loot.RARE_PITY_CAP, "dry spells end: %d" % longest_dry)
	# Without help, the worst luck is still bounded.
	var poor := CharacterData.create("T", &"elf", &"strider")
	var worst := 0
	var run_length := 0
	var rng2 := _rng(99)
	for i in 4000:
		for item in Loot.roll(Enemies.ALL[&"gloam_wolf"], 12, poor, rng2):
			if String(Items.BASES[item.base].slot) != "":
				run_length = 0 if Loot.RARITIES.find(item.rarity) >= 2 else run_length + 1
				worst = maxi(worst, run_length)
	t.ok(worst <= Loot.RARE_PITY_CAP, "wolves alone: %d" % worst)
	# Same seed, same loot.
	t.eq(Loot.roll(Enemies.ALL[&"hroda"], 7, null, _rng(4)), Loot.roll(Enemies.ALL[&"hroda"], 7, null, _rng(4)), "reproducible")
	t.ok(Loot.roll(Enemies.ALL[&"grey_hawk"], 7, null, _rng(4)).is_empty(), "companions drop nothing")
	for id: StringName in Loot.CHESTS:
		for l: int in [1, 14, 30]:
			var got := Loot.roll_chest(id, l, null, _rng(l))
			t.ok(not got.is_empty(), "chest %s" % id)
			for item in got:
				_valid_item(item, "chest " + id)
	for rarity in Loot.RARITIES:
		for i in 40:
			var item := Loot.roll_item(1 + i % 30, 0.0, _rng(i), {"rarity": rarity})
			_valid_item(item, "roll " + rarity)
	for slot: StringName in [&"main_hand", &"off_hand", &"head", &"chest", &"hands", &"legs", &"feet", &"amulet", &"ring"]:
		for cls: StringName in Classes.ALL:
			if slot == &"off_hand" and cls in [&"duskblade", &"strider"]:
				continue # no off hand
			var item := Loot.roll_item(20, 0.0, _rng(3), {"slot": slot, "cls": cls, "rarity": &"storied"})
			t.eq(Items.BASES[item.base].slot, slot, "slot constraint")
			t.ok(Loot.suits(item, cls) and item.affixes.size() >= 5, "%s %s has enough properties (%d)" % [cls, slot, item.affixes.size()])
	var counts := {}
	for i in 4000:
		var r: StringName = Loot.roll_item(20, 0.0, _rng(i)).rarity
		counts[r] = counts.get(r, 0) + 1
	t.ok(counts[&"common"] > counts[&"fine"] and counts[&"fine"] > counts[&"rare"] and counts[&"rare"] > counts[&"storied"] and counts[&"storied"] > counts.get(&"relic", 0), "rarity order %s" % counts)
	var c := CharacterData.create("T", &"elf", &"strider")
	Loot.grant(c, [Loot.stack(&"tolls", 25), Loot.stack(&"shards", 7), Loot.stack(&"bell_bronze", 2), Loot.stack(&"bell_bronze", 1), Loot.roll_item(5, 0.0, _rng(1))])
	t.eq([c.tolls, c.shards, c.bag.size(), Crafting.material_count(c, &"bell_bronze")], [25, 7, 2, 3], "grant pays and stacks")


func _rich(cls := &"vanguard") -> CharacterData:
	var c := CharacterData.create("T", &"elf", cls)
	c.level = 30
	c.tolls = 10000000
	c.shards = 10000000
	for m: StringName in [&"bell_bronze", &"knell_splinter", &"wardens_tear"]:
		c.add_item(Loot.stack(m, 500))
	return c


func _crafting() -> void:
	var c := _rich()
	var rng := _rng(8)
	var sword := Loot.roll_item(20, 0.0, rng, {"slot": &"main_hand", "cls": &"vanguard", "rarity": &"rare"})
	c.add_item(sword)
	t.ok(c.equip(sword.uid), "equips")
	var before := c.stats.value(&"weapon_damage")
	var last := 0
	for i in Crafting.MAX_UPGRADE:
		var cost := Crafting.upgrade_cost(sword)
		t.ok(int(cost.tolls) > last and int(cost.shards) > 0, "upgrade %d costs more" % (i + 1))
		last = cost.tolls
		var had := c.tolls
		t.ok(Crafting.upgrade(c, sword.uid), "upgrades to +%d" % (i + 1))
		t.eq(had - c.tolls, int(cost.tolls), "pays exactly")
	t.ok(not Crafting.upgrade(c, sword.uid) and Crafting.upgrade_cost(sword).is_empty(), "stops at +10")
	t.near(c.stats.value(&"weapon_damage") / before, 1.8, "upgrades reach the stats", 0.01)
	var count: int = sword.affixes.size()
	var old: Dictionary = sword.affixes[1]
	t.ok(Crafting.reroll(c, sword.uid, 1, rng), "reworks a property")
	t.ok(sword.affixes.size() == count and sword.affixes[1].stat != old.stat, "to a different one")
	t.ok(Crafting.reroll_cost(sword, 0).is_empty() and not Crafting.reroll(c, sword.uid, 0, rng), "and only that one from now on")
	t.ok(int(Crafting.reroll_cost(sword, 1).tolls) > 0, "which can be tried again")
	t.ok(Crafting.add_affix(c, sword.uid, rng) and sword.affixes.size() == count + 1, "adds a property")
	t.ok(not Crafting.add_affix(c, sword.uid, rng), "once per item")
	var plain := Loot.roll_item(5, 0.0, rng, {"slot": &"head", "rarity": &"common"})
	c.add_item(plain)
	t.ok(Crafting.add_affix(c, plain.uid, rng) and plain.rarity == &"fine", "a common item becomes fine")
	var shards := c.shards
	var gain := Crafting.salvage(c, plain.uid)
	t.ok(gain > 0 and c.shards == shards + gain and Crafting.find(c, plain.uid).is_empty(), "salvage")
	t.eq(Crafting.salvage(c, sword.uid), 0, "worn items are safe")
	var poor := CharacterData.create("T", &"elf", &"vanguard")
	var start: Dictionary = poor.equipment[&"main_hand"]
	t.ok(not Crafting.upgrade(poor, start.uid) and int(start.upgrade) == 0 and poor.tolls == 0, "no money, no change")
	for r in Loot.RARITIES:
		t.ok(Crafting.salvage_value(Loot.roll_item(30, 0.0, rng, {"rarity": r, "slot": &"chest"} if r != &"relic" else {"relic": &"grudge"})) > 0, "salvage value " + r)


func _vendors() -> void:
	for b: StringName in Biomes.ORDER:
		for cls: StringName in Classes.ALL:
			var c := _rich(cls)
			c.level = 10
			var stock := Vendors.stock(b, c, _rng(2))
			t.ok(stock.size() >= 10 and c.cls != &"" and Loot.suits(stock[0].item, cls), "%s stocks for %s" % [b, cls])
			for e: Dictionary in stock:
				_valid_item(e.item, "stock")
				t.ok(int(e.price) > 0 and e.item.rarity != &"relic", "price")
			var had := c.tolls
			var price: int = stock[0].price
			var size := stock.size()
			t.ok(Vendors.buy(c, stock, 0) and c.tolls == had - price and stock.size() == size - 1, "buys")
			var bought: Dictionary = c.bag[-1]
			var value := Vendors.sell(c, bought.uid)
			t.ok(value > 0 and value < price, "selling is never a profit")
	for rarity: StringName in [&"common", &"fine", &"rare", &"storied"]:
		for l: int in [1, 15, 30]:
			var item := Loot.roll_item(l, 0.0, _rng(l), {"rarity": rarity, "slot": &"chest"})
			t.ok(Vendors.sell_price(item) < Vendors.price(item), "sell below buy")


func _quest_log() -> void:
	# A fresh character is offered something at once, and can play through every quest in the table.
	var c := CharacterData.create("T", &"human", &"oathkeeper")
	var rng := _rng(3)
	t.ok(&"main_01" in QuestLog.available(c, &"gw_elder"), "the story starts at level 1")
	t.ok(not QuestLog.accept(c, &"main_03"), "not out of order")
	t.ok(QuestLog.accept(c, &"main_01") and not QuestLog.accept(c, &"main_01"), "accept once")
	t.eq(QuestLog.visible_objectives(c, &"main_01").size(), 1, "later objectives are hidden")
	t.ok(QuestLog.kill(c, &"gloam_wolf", &"gloamwood", rng).is_empty(), "locked objectives do not count")
	t.eq(QuestLog.event(c, "interact", "waybell"), [&"main_01"] as Array[StringName], "event moves the quest")
	for i in 4:
		QuestLog.kill(c, &"gloam_wolf", &"gloamwood", rng)
	t.eq(QuestLog.state(c, &"main_01"), "ready", "ready")
	t.ok(not QuestLog.abandon(c, &"main_01"), "story quests stay")
	var tolls := c.tolls
	var paid := QuestLog.complete(c, &"main_01", rng)
	t.ok(paid.xp > 0 and c.tolls > tolls and c.bag.size() >= 1 and QuestLog.state(c, &"main_01") == "done", "pays")
	t.ok(QuestLog.complete(c, &"main_01", rng).is_empty() and not QuestLog.can_accept(c, &"main_01"), "once")
	c.level = 30
	var rounds := 0
	while rounds < 100:
		rounds += 1
		var open := QuestLog.available(c)
		if open.is_empty():
			break
		for id in open:
			t.ok(QuestLog.dialogue(c, id) == Quests.ALL[id].dialogue.offer and QuestLog.accept(c, id), "accept %s" % id)
			_finish(c, id)
			t.eq(QuestLog.state(c, id), "ready", "%s can be finished" % id)
			c.bag.clear()
			t.ok(not QuestLog.complete(c, id, rng).is_empty(), "%s pays" % id)
	for id: StringName in Quests.ALL:
		t.ok(Quests.ALL[id].kind == "bounty" or QuestLog.state(c, id) == "done", "%s is reachable" % id)
	t.eq(c.mounts.size(), 3, "three mounts from quests")
	t.eq(c.bonus_talent_points, 3, "three talent points from the story")
	# Choices
	var d := CharacterData.create("T", &"human", &"strider")
	d.level = 12
	d.quests = {&"main_04": {"state": "done", "progress": {}}}
	QuestLog.accept(d, &"side_wisp_choice")
	t.eq(QuestLog.event(d, "defend", "kind_wisp").size(), 1, "defend")
	for m: Array in [["ruin:mirefen", "ruin:mirefen:2", true], ["ruin:mirefen", "ruin:mirefen", true], ["ruin:mirefen", "ruin:saltbone:2", false], ["ruin:any", "ruin:saltbone:2", true],
		["dungeon:mirefen:0", "dungeon:mirefen:0", true], ["dungeon:mirefen:0", "dungeon:mirefen:1", false], ["dungeon:mirefen:any", "dungeon:mirefen:1", true], ["waybell", "waybell:mirefen:0", false]]:
		t.eq(QuestLog._matches(m[0], m[1]), m[2], "site %s for %s" % [m[1], m[0]])
	t.ok(QuestLog.advance(d, &"side_wisp_choice", &"free"), "choose")
	t.ok(not QuestLog.advance(d, &"side_wisp_choice", &"jar") and QuestLog.chosen(d, &"side_wisp_choice") == &"free", "the other branch closes")
	t.eq(QuestLog.dialogue(d, &"side_wisp_choice"), Quests.ALL[&"side_wisp_choice"].dialogue.by_choice[&"free"], "words follow the choice")
	QuestLog.complete(d, &"side_wisp_choice", rng)
	t.eq(Crafting.material_count(d, &"bell_bronze"), 3, "reward follows the choice")
	# Bounties
	for id: StringName in Quests.ALL:
		if Quests.ALL[id].kind != "bounty":
			continue
		for b: StringName in Biomes.ORDER:
			var q := QuestLog.make_bounty(id, b, 15, _rng(7))
			t.ok(["{biome}", "{land}", "{family}", "{family_name}", "{rare}", "{rare_name}"].all(func(w: String) -> bool: return not w in str(q)), "%s fills in for %s" % [id, b])
			for o: Dictionary in q.objectives:
				if o.type == "kill":
					_kill_target(o.target, "bounty %s" % id)
	var board := QuestLog.board(d, &"mirefen", _rng(1))
	t.eq(board.size(), 4, "four bounties")
	for i in 4:
		t.eq(QuestLog.accept_bounty(d, board[i]), i < QuestLog.MAX_BOUNTIES, "at most three")
	var loaded := CharacterData.from_dict(bytes_to_var(var_to_bytes(d.to_dict())))
	t.eq(QuestLog.quest(loaded, board[0].id).name, board[0].name, "bounties survive saving")
	_finish(loaded, board[0].id)
	t.ok(not QuestLog.complete(loaded, board[0].id, rng).is_empty() and QuestLog.state(loaded, board[0].id) == "", "and can be taken again")
	t.ok(QuestLog.abandon(d, board[1].id) and not d.quests.has(board[1].id), "abandon")


## Finishes a quest only through the objectives it shows, as the world would.
func _finish(c: CharacterData, id: StringName) -> void:
	for i in 20:
		if QuestLog.state(c, id) != "active":
			return
		for o in QuestLog.visible_objectives(c, id):
			QuestLog.advance(c, id, o.id, int(o.count))


# --- balance ---

func _balance() -> void:
	var Sim: GDScript = load("res://tests/balance_sim.gd")
	var bands := {"normal": [2.5, 6.5], "elite": [12.0, 25.0], "boss": [90.0, 200.0]}
	var pace := {} # class and path -> ratios to the median
	for tier: String in bands:
		for l: int in Sim.LEVELS:
			var kills := {}
			for cls: StringName in Sim.CLASSES:
				for p in 3:
					var r: Dictionary = Sim.fight(cls, p, l, tier)
					kills["%s %d" % [cls, p]] = r.ttk
					if tier != "normal" and l >= 5:
						t.ok(r.ttd > r.ttk * 0.95, "%s path %d survives a level %d %s: dies in %.0f s, kills in %.0f s" % [cls, p, l, tier, r.ttd, r.ttk])
			var m: float = Sim.median(kills.values())
			t.ok(m >= bands[tier][0] and m <= bands[tier][1], "median %s at level %d takes %.1f s" % [tier, l, m])
			if tier != "normal" and l >= 10:
				for k: String in kills:
					pace.get_or_add(k, []).append(kills[k] / m)
					t.ok(kills[k] / m > 0.6 and kills[k] / m < 1.5, "%s against a level %d %s: %.2f of the median" % [k, l, tier, kills[k] / m])
	for k: String in pace:
		var mean: float = pace[k].reduce(func(a: float, b: float) -> float: return a + b, 0.0) / pace[k].size()
		t.ok(mean > 0.75 and mean < 1.25, "%s is within 25%% of the median overall: %.2f" % [k, mean])
	var x: Dictionary = Sim.progression()
	t.ok(x.hours >= 18.0 and x.hours <= 25.0, "level 30 in 18-25 hours: %.1f" % x.hours)
	t.ok(x.quests_done >= 33, "most quests are met on the way: %d" % x.quests_done)
