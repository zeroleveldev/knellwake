extends RefCounted
## Item properties. Six tiers by item level; a roll is max x TIER_SHARE +- SPREAD. `for` lists the damage schools that want it
## (empty = everyone) and drives the usable-item bias. Instance: {id, stat, op, value, tier}.
##
## Operator rules, also checked for talents, relics and races (tests/test_rpg.gd):
##  FLAT stats are read with StatBlock.value() and start from 0 or a class base, so percentages are added "flat" (0.05 = 5 points).
##  INC stats have no base and are read with mult(), so only "inc" or "more" is safe.
const Freeze := preload("res://data/freeze.gd")
const TIER_ILVL := [1, 6, 12, 18, 23, 28]
const TIER_SHARE := [0.22, 0.36, 0.52, 0.68, 0.84, 1.0]
const SPREAD := 0.12
const FLAT: Array[StringName] = [&"might", &"grace", &"wit", &"vigor", &"health_regen", &"max_resource", &"crit_chance", &"crit_damage", &"cost_reduction", &"block_power",
	&"physical_resist", &"fire_resist", &"frost_resist", &"storm_resist", &"poison_resist", &"radiant_resist", &"hollow_resist", &"life_on_hit", &"life_on_kill", &"life_steal"]
const EITHER: Array[StringName] = [&"max_health", &"max_stamina", &"armor", &"poise", &"stamina_regen"]
## Flat stats measured in whole points; the rest of FLAT are fractions.
const WHOLE: Array[StringName] = [&"might", &"grace", &"wit", &"vigor", &"health_regen", &"max_resource", &"life_on_hit", &"life_on_kill", &"max_health", &"max_stamina", &"armor", &"poise"]
static var ALL: Dictionary = Freeze.deep(_build())


static func tier_for(ilvl: int) -> int:
	var t := 1
	for i in TIER_ILVL.size():
		if ilvl >= TIER_ILVL[i]:
			t = i + 1
	return t


static func bounds(id: StringName, tier: int) -> Vector2:
	var a: Dictionary = ALL[id]
	var mid: float = a.max * TIER_SHARE[tier - 1]
	return Vector2(mid * (1.0 - SPREAD), mid * (1.0 + SPREAD))


## Tier is usually the best the item level allows and never more than two below it.
static func roll(id: StringName, ilvl: int, rng: RandomNumberGenerator) -> Dictionary:
	var a: Dictionary = ALL[id]
	var tier := maxi(1, tier_for(ilvl) - rng.rand_weighted(PackedFloat32Array([6.0, 3.0, 1.0])))
	var b := bounds(id, tier)
	var v := rng.randf_range(b.x, b.y)
	return {"id": id, "stat": a.stat, "op": a.op, "value": float(maxi(1, roundi(v))) if a.whole else snappedf(v, 0.001 if absf(a.max) < 0.02 else 0.005), "tier": tier}


static func allowed(slot: StringName, ilvl: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ALL:
		if slot in ALL[id].slots and ilvl >= int(ALL[id].ilvl):
			out.append(id)
	return out


static func _build() -> Dictionary:
	var out := {}
	var weapon := [&"main_hand"]
	var hands := [&"main_hand", &"off_hand"]
	var armor := [&"head", &"chest", &"hands", &"legs", &"feet"]
	var body := armor + [&"off_hand"]
	var jewel := [&"ring", &"amulet"]
	var arms := [&"main_hand", &"hands", &"ring", &"amulet"]
	var feet := [&"feet"]
	var all := hands + armor + jewel
	var gear := armor + jewel + [&"off_hand"]
	var put := func(id: StringName, name: String, kind: String, stat: StringName, op: String, maximum: float, slots: Array, weight: int, schools: Array = [], ilvl := 1) -> void:
		out[id] = {"id": id, "name": name, "kind": kind, "stat": stat, "op": op, "max": maximum, "slots": slots, "weight": weight, "for": schools, "ilvl": ilvl, "whole": op == "flat" and stat in WHOLE}
	# Prefixes: what the item does to others
	put.call(&"p_might", "Heavy", "prefix", &"might", "flat", 12, all, 10, [&"melee"])
	put.call(&"p_grace", "Deft", "prefix", &"grace", "flat", 12, all, 10, [&"ranged", &"crit"])
	put.call(&"p_wit", "Learned", "prefix", &"wit", "flat", 12, all, 10, [&"spell"])
	put.call(&"p_weapon", "Honed", "prefix", &"weapon_damage", "inc", 0.2, weapon, 14)
	put.call(&"p_damage", "Bitter", "prefix", &"damage", "inc", 0.08, jewel, 5, [], 6)
	put.call(&"p_melee", "Brutal", "prefix", &"melee_damage", "inc", 0.14, arms, 9, [&"melee"])
	put.call(&"p_ranged", "Far-Reaching", "prefix", &"ranged_damage", "inc", 0.14, arms, 9, [&"ranged"])
	put.call(&"p_spell", "Murmuring", "prefix", &"spell_damage", "inc", 0.14, arms, 9, [&"spell"])
	put.call(&"p_physical", "Iron", "prefix", &"physical_damage", "inc", 0.12, arms, 7, [&"physical"])
	put.call(&"p_fire", "Smouldering", "prefix", &"fire_damage", "inc", 0.14, arms, 5, [&"fire"])
	put.call(&"p_frost", "Rimed", "prefix", &"frost_damage", "inc", 0.14, arms, 5, [&"frost"])
	put.call(&"p_storm", "Charged", "prefix", &"storm_damage", "inc", 0.14, arms, 5, [&"storm"])
	put.call(&"p_poison", "Sweating", "prefix", &"poison_damage", "inc", 0.14, arms, 4, [&"poison"])
	put.call(&"p_radiant", "Lit", "prefix", &"radiant_damage", "inc", 0.14, arms, 4, [&"radiant"])
	put.call(&"p_hollow", "Vacant", "prefix", &"hollow_damage", "inc", 0.14, arms, 4, [&"hollow"])
	put.call(&"p_status_chance", "Seeping", "prefix", &"status_chance", "inc", 0.2, arms, 5)
	put.call(&"p_status_power", "Festering", "prefix", &"status_power", "inc", 0.18, arms, 5)
	put.call(&"p_status_time", "Lingering", "prefix", &"status_duration", "inc", 0.2, jewel + hands, 4)
	put.call(&"p_area", "Wide", "prefix", &"area", "inc", 0.1, hands + [&"amulet", &"head"], 5, [], 6)
	put.call(&"p_poise_damage", "Jarring", "prefix", &"poise_damage", "inc", 0.22, hands + [&"hands"], 6, [&"melee"])
	put.call(&"p_summon", "Kindred", "prefix", &"summon_damage", "inc", 0.18, hands + jewel + [&"head"], 4, [&"summon"])
	put.call(&"p_armor", "Plated", "prefix", &"armor", "inc", 0.12, body, 9)
	put.call(&"p_armor_flat", "Riveted", "prefix", &"armor", "flat", 34, body, 8)
	put.call(&"p_health", "Hale", "prefix", &"max_health", "flat", 70, gear, 12)
	put.call(&"p_health_inc", "Deep-Lunged", "prefix", &"max_health", "inc", 0.06, [&"chest", &"legs", &"amulet"], 6, [], 6)
	put.call(&"p_poise", "Rooted", "prefix", &"poise", "inc", 0.18, armor, 6)
	put.call(&"p_block", "Barred", "prefix", &"block_power", "flat", 0.08, [&"off_hand"], 10, [&"block"])
	put.call(&"p_resource", "Brimming", "prefix", &"max_resource", "flat", 16, [&"off_hand", &"head", &"amulet", &"ring"], 5)
	put.call(&"p_stamina", "Tireless", "prefix", &"max_stamina", "flat", 18, armor, 6)
	# Suffixes: what the item does for you
	put.call(&"s_vigor", "of the Survivor", "suffix", &"vigor", "flat", 12, all, 11)
	put.call(&"s_crit", "of the Needle", "suffix", &"crit_chance", "flat", 0.045, arms, 8)
	put.call(&"s_crit_damage", "of Endings", "suffix", &"crit_damage", "flat", 0.22, arms, 8)
	put.call(&"s_attack_speed", "of Quick Hands", "suffix", &"attack_speed", "inc", 0.08, [&"main_hand", &"hands", &"ring"], 8, [&"melee", &"ranged"])
	put.call(&"s_cast_speed", "of Short Prayers", "suffix", &"cast_speed", "inc", 0.1, [&"main_hand", &"hands", &"ring", &"off_hand"], 7, [&"spell"])
	put.call(&"s_move", "of the Road", "suffix", &"move_speed", "inc", 0.09, feet, 14)
	put.call(&"s_dodge", "of Near Misses", "suffix", &"dodge_cost", "inc", -0.12, [&"feet", &"legs"], 7)
	put.call(&"s_cooldown", "of the Returning Tide", "suffix", &"cooldown_rate", "inc", 0.08, [&"head", &"amulet", &"off_hand", &"ring"], 6, [], 6)
	put.call(&"s_cost", "of Thrift", "suffix", &"cost_reduction", "flat", 0.05, [&"head", &"amulet", &"off_hand"], 4, [], 12)
	put.call(&"s_resource_regen", "of the Spring", "suffix", &"resource_regen", "inc", 0.14, [&"main_hand", &"off_hand", &"head", &"chest", &"amulet", &"ring"], 7, [&"regen"])
	put.call(&"s_resource_gain", "of Appetite", "suffix", &"resource_gain", "inc", 0.12, [&"main_hand", &"off_hand", &"hands", &"ring"], 6, [&"builder"])
	put.call(&"s_stamina_regen", "of Second Wind", "suffix", &"stamina_regen", "inc", 0.12, armor, 6)
	put.call(&"s_regen", "of Slow Mending", "suffix", &"health_regen", "flat", 3, armor + jewel, 7)
	put.call(&"s_life_hit", "of the Leech", "suffix", &"life_on_hit", "flat", 7, [&"main_hand", &"hands", &"ring"], 5)
	put.call(&"s_life_kill", "of the Feast", "suffix", &"life_on_kill", "flat", 40, [&"main_hand", &"ring", &"amulet"], 5)
	put.call(&"s_life_steal", "of Red Water", "suffix", &"life_steal", "flat", 0.005, weapon + [&"amulet"], 2, [], 18)
	put.call(&"s_res_physical", "of the Shell", "suffix", &"physical_resist", "flat", 0.04, [&"chest", &"off_hand"], 3, [], 12)
	put.call(&"s_res_fire", "of Wet Wool", "suffix", &"fire_resist", "flat", 0.14, gear, 5)
	put.call(&"s_res_frost", "of the Hearth", "suffix", &"frost_resist", "flat", 0.14, gear, 5)
	put.call(&"s_res_storm", "of Low Ground", "suffix", &"storm_resist", "flat", 0.14, gear, 5)
	put.call(&"s_res_poison", "of Bitter Tea", "suffix", &"poison_resist", "flat", 0.14, gear, 5)
	put.call(&"s_res_radiant", "of Closed Eyes", "suffix", &"radiant_resist", "flat", 0.14, gear, 2, [], 12)
	put.call(&"s_res_hollow", "of Being Remembered", "suffix", &"hollow_resist", "flat", 0.14, gear, 3, [], 12)
	put.call(&"s_heal", "of Clean Linen", "suffix", &"heal_power", "inc", 0.14, [&"off_hand", &"hands", &"amulet"], 4, [&"heal"])
	put.call(&"s_flask", "of the Full Cup", "suffix", &"flask_power", "inc", 0.14, [&"legs", &"feet", &"amulet", &"ring"], 6)
	put.call(&"s_summon_time", "of Long Company", "suffix", &"summon_duration", "inc", 0.18, hands + jewel, 3, [&"summon"])
	put.call(&"s_rarity", "of the Magpie", "suffix", &"loot_rarity", "inc", 0.12, [&"ring", &"amulet", &"feet", &"hands"], 5)
	put.call(&"s_quantity", "of Deep Pockets", "suffix", &"loot_quantity", "inc", 0.1, [&"ring", &"amulet", &"legs"], 4, [], 6)
	put.call(&"s_gold", "of the Tollkeeper", "suffix", &"gold_find", "inc", 0.18, jewel + [&"hands"], 5)
	put.call(&"s_xp", "of the Student", "suffix", &"xp_gain", "inc", 0.05, [&"amulet", &"head"], 2)
	put.call(&"s_mount", "of the Saddle", "suffix", &"mount_speed", "inc", 0.1, feet + [&"legs"], 3)
	return out
