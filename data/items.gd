extends RefCounted
## Item bases and relics. Base `damage` and `armor` are level 1 numbers: CharacterData scales them by item level and upgrades.
## Extra keys: req_level, tier 1-4, armor_weight (light, medium, heavy), stack (over 1 stacks), price (level 1 value in Tolls), desc,
## use:{heal, resource, duration, mods, flags} on consumables. heal and resource are shares of the maximum; mods and flags last
## `duration` seconds, exactly like a `buff` ability.
## type &"currency" never sits in the bag: Loot.grant() turns it into Tolls or shards.
## A relic adds `effects` (same schema as talents) to an item of its `base`. cls &"" suits anyone.
const Freeze := preload("res://data/freeze.gd")
const TIER_LEVEL := [1, 8, 16, 24]
const ARMOR_SLOTS: Array[StringName] = [&"head", &"chest", &"hands", &"legs", &"feet"]
const ARMOR_WEIGHTS: Array[StringName] = [&"light", &"medium", &"heavy"]
const WEAPON_TYPES: Array[StringName] = [&"dagger", &"sword", &"mace", &"greatsword", &"greataxe", &"staff", &"bow"]

## type: [damage, speed (attacks per second), implicit stat, op, value at tier 1, four names]
const _WEAPONS := {
	&"dagger": [7.6, 1.75, &"crit_chance", "flat", 0.02, ["Notched Dagger", "Bittern Knife", "Salt-Etched Stiletto", "Glass Fang"]],
	&"sword": [11.8, 1.15, &"resource_gain", "inc", 0.05, ["Chipped Sword", "Ferryman's Blade", "Reaver's Sabre", "Singing Sword"]],
	&"mace": [14.0, 0.95, &"poise_damage", "inc", 0.1, ["Pilgrim Mace", "Anchor Mace", "Temple Maul", "Cold Iron Bell"]],
	&"greatsword": [16.0, 0.8, &"poise_damage", "inc", 0.08, ["Worn Greatsword", "Lockkeeper's Greatsword", "Tomb Cleaver", "Slag-Forged Greatsword"]],
	&"greataxe": [18.2, 0.7, &"crit_damage", "flat", 0.1, ["Wood Axe", "Drowner's Axe", "Rib-Splitter", "Furnace Axe"]],
	&"staff": [14.2, 0.9, &"spell_damage", "inc", 0.05, ["Driftwood Staff", "Lantern Crook", "Sunken Sceptre", "Prism Staff"]],
	&"bow": [15.0, 0.88, &"crit_damage", "flat", 0.06, ["Gut-String Bow", "Heron Bow", "Horn Recurve", "Ash-Heart Bow"]],
}
const _OFFHAND := {
	&"shield": [8.0, &"block_power", "flat", 0.1, ["Plank Shield", "Lock-Gate Shield", "Sunfaced Shield", "Pale Iron Wall"]],
	&"focus": [2.0, &"resource_regen", "inc", 0.08, ["Candle in a Jar", "Wisp Lantern", "Buried Eye", "Caged Splinter"]],
}
const _ARMOR_TOTAL := {&"light": 13.0, &"medium": 20.0, &"heavy": 29.0}
const _SLOT_SHARE := {&"head": 0.18, &"chest": 0.32, &"hands": 0.13, &"legs": 0.24, &"feet": 0.13}
## Implicit of each armour weight, scaled by tier and slot share: light regains resource, medium moves, heavy stands.
const _ARMOR_MOD := {&"light": [&"resource_regen", "inc", 0.06], &"medium": [&"attack_speed", "inc", 0.03], &"heavy": [&"poise", "inc", 0.12]}
const _ARMOR := {
	&"light": {
		&"head": ["Rag Hood", "Reedwoven Hood", "Dune Veil", "Violet Cowl"], &"chest": ["Oilcloth Coat", "Eelskin Coat", "Temple Wraps", "Facet-Sewn Robe"],
		&"hands": ["Linen Wraps", "Fen Gloves", "Scribe's Gloves", "Prism Gloves"], &"legs": ["Patched Breeches", "Wader's Trousers", "Salt-Bleached Skirts", "Dusk Leggings"],
		&"feet": ["Rope Sandals", "Marsh Slippers", "Sand Wraps", "Quiet Boots"]},
	&"medium": {
		&"head": ["Hide Cap", "Heron-Feather Hood", "Scarab Helm", "Ram-Horn Helm"], &"chest": ["Hide Jerkin", "Bark-Plated Jerkin", "Scale Hauberk", "Wyrmlet Hauberk"],
		&"hands": ["Hide Gloves", "Archer's Bracers", "Scale Bracers", "Claw Bracers"], &"legs": ["Hide Leggings", "Studded Leggings", "Scale Leggings", "Ash-Cured Leggings"],
		&"feet": ["Hide Boots", "Ferry Boots", "Dunestriders", "Cliff Boots"]},
	&"heavy": {
		&"head": ["Dented Helm", "Drowned Guard's Helm", "Sentinel Helm", "Ashen Greathelm"], &"chest": ["Patched Mail", "Drowned Guard's Mail", "Sentinel Plate", "Ashen Plate"],
		&"hands": ["Mail Mitts", "Drowned Guard's Gauntlets", "Sentinel Gauntlets", "Ashen Gauntlets"], &"legs": ["Mail Chausses", "Drowned Guard's Chausses", "Sentinel Greaves", "Ashen Greaves"],
		&"feet": ["Nailed Boots", "Drowned Guard's Sabatons", "Sentinel Sabatons", "Ashen Sabatons"]},
}
static var BASES: Dictionary = Freeze.deep(_build_bases())
static var RELICS: Dictionary = Freeze.deep(_build_relics())


static func id_of(name: String) -> StringName:
	return StringName(name.to_lower().replace("'", "").replace("-", "_").replace(" ", "_"))


static func _mod(stat: StringName, op: String, value: float) -> Dictionary:
	return {"stat": stat, "op": op, "value": value}


static func _build_bases() -> Dictionary:
	var out := {}
	var put := func(row: Dictionary) -> void:
		row.id = id_of(row.name)
		assert(not out.has(row.id), "duplicate base " + row.name)
		out[row.id] = row
	for type: StringName in _WEAPONS:
		var w: Array = _WEAPONS[type]
		for t in 4:
			put.call({"name": w[5][t], "slot": &"main_hand", "type": type, "tier": t + 1, "ilvl": TIER_LEVEL[t], "req_level": TIER_LEVEL[t], "damage": snappedf(w[0] * (1.0 + 0.03 * t), 0.1), "speed": w[1],
				"mods": [_mod(w[2], w[3], snappedf(w[4] * (1.0 + 0.5 * t), 0.005))], "icon": String(type), "model": "%s_%d" % [type, t + 1], "weight": 10, "price": 12})
	for type: StringName in _OFFHAND:
		var w: Array = _OFFHAND[type]
		for t in 4:
			put.call({"name": w[4][t], "slot": &"off_hand", "type": type, "tier": t + 1, "ilvl": TIER_LEVEL[t], "req_level": TIER_LEVEL[t], "armor": w[0], "mods": [_mod(w[1], w[2], snappedf(w[3] * (1.0 + 0.25 * t), 0.005))],
				"icon": String(type), "model": "%s_%d" % [type, t + 1], "weight": 5, "price": 10})
	for weight in ARMOR_WEIGHTS:
		for slot in ARMOR_SLOTS:
			for t in 4:
				var m: Array = _ARMOR_MOD[weight]
				put.call({"name": _ARMOR[weight][slot][t], "slot": slot, "type": StringName("armor_" + weight), "armor_weight": weight, "tier": t + 1, "ilvl": TIER_LEVEL[t], "req_level": TIER_LEVEL[t],
					"armor": snappedf(_ARMOR_TOTAL[weight] * _SLOT_SHARE[slot] * (1.0 + 0.03 * t), 0.1), "mods": [_mod(m[0], m[1], snappedf(m[2] * _SLOT_SHARE[slot] * (1.0 + 0.6 * t) * 2.0, 0.005))],
					"icon": "%s_%s" % [slot, weight], "model": "armor_" + weight, "weight": 5 if slot == &"chest" else 4, "price": 8})
	var jewel := func(name: String, slot: StringName, ilvl: int, m: Dictionary) -> void:
		put.call({"name": name, "slot": slot, "type": slot, "tier": 1, "ilvl": ilvl, "req_level": ilvl, "mods": [m], "icon": String(slot), "model": "", "weight": 4, "price": 18})
	jewel.call("Copper Band", &"ring", 1, _mod(&"max_health", "flat", 8))
	jewel.call("Knotted Ring", &"ring", 4, _mod(&"stamina_regen", "inc", 0.06))
	jewel.call("Salt Ring", &"ring", 12, _mod(&"frost_resist", "flat", 0.08))
	jewel.call("Iron Thumb-Ring", &"ring", 16, _mod(&"poise", "inc", 0.1))
	jewel.call("Cinder Ring", &"ring", 20, _mod(&"fire_resist", "flat", 0.1))
	jewel.call("Glass Ring", &"ring", 26, _mod(&"crit_chance", "flat", 0.02))
	jewel.call("Drowned Coin", &"amulet", 1, _mod(&"gold_find", "inc", 0.1))
	jewel.call("Fen Charm", &"amulet", 6, _mod(&"poison_resist", "flat", 0.1))
	jewel.call("Scarab Pendant", &"amulet", 12, _mod(&"max_health", "inc", 0.04))
	jewel.call("Antler Token", &"amulet", 18, _mod(&"summon_damage", "inc", 0.1))
	jewel.call("Bell-Shard Pendant", &"amulet", 25, _mod(&"cooldown_rate", "inc", 0.05))
	var use := func(name: String, ilvl: int, price: int, effect: Dictionary, desc: String) -> void:
		put.call({"name": name, "slot": &"", "type": &"consumable", "tier": 1, "ilvl": ilvl, "req_level": ilvl, "mods": [], "icon": id_of(name), "model": "", "weight": 4, "price": price, "stack": 20, "use": effect, "desc": desc})
	use.call("Salt Bread", 1, 6, {"heal": 0.2, "duration": 60.0, "mods": [_mod(&"health_regen", "flat", 2)]}, "Keeps for years. Tastes as if it already has.")
	use.call("Waxed Bandage", 1, 8, {"heal": 0.35}, "Clean, mostly.")
	use.call("Whetstone Oil", 3, 14, {"duration": 300.0, "mods": [_mod(&"physical_damage", "inc", 0.08)]}, "Smells like a smithy with the door shut.")
	use.call("Bitterroot Tonic", 5, 14, {"duration": 300.0, "mods": [_mod(&"stamina_regen", "inc", 0.15)]}, "You will run to get away from the taste.")
	use.call("Fenwater Draught", 7, 18, {"duration": 300.0, "mods": [_mod(&"poison_resist", "flat", 0.2), _mod(&"frost_resist", "flat", 0.2)]}, "Drink the marsh before the marsh drinks you.")
	use.call("Ember Spirits", 14, 22, {"duration": 300.0, "mods": [_mod(&"fire_damage", "inc", 0.1), _mod(&"frost_resist", "flat", 0.1)]}, "Illegal in two settlements. Brewed in three.")
	use.call("Candle of Quiet", 10, 26, {"duration": 600.0, "mods": [_mod(&"loot_rarity", "inc", 0.15)]}, "Lit for the drowned. They sometimes pay it back.")
	use.call("Warden's Ration", 20, 34, {"heal": 0.5, "resource": 0.5, "duration": 120.0, "mods": [_mod(&"max_health", "inc", 0.06)]}, "Found in the packs of those sent after the Wardens. Unopened.")
	var mat := func(name: String, ilvl: int, price: int, desc: String) -> void:
		put.call({"name": name, "slot": &"", "type": &"material", "tier": 1, "ilvl": ilvl, "req_level": 1, "mods": [], "icon": id_of(name), "model": "", "weight": 4, "price": price, "stack": 999, "desc": desc})
	mat.call("Bell Bronze", 1, 20, "Warm to the touch at the hour of the toll. Smiths use it to write a new property into an item.")
	mat.call("Knell Splinter", 15, 60, "Verdigris all the way through. Needed for the last steps of an upgrade.")
	mat.call("Warden's Tear", 7, 120, "It is not a tear and did not come from an eye. Needed to upgrade or rework a relic.")
	put.call({"name": "Tolls", "slot": &"", "type": &"currency", "tier": 1, "ilvl": 1, "req_level": 1, "mods": [], "icon": "tolls", "model": "", "weight": 0, "price": 1, "stack": 1000000000, "desc": "Coins struck from old bells."})
	put.call({"name": "Shards", "slot": &"", "type": &"currency", "tier": 1, "ilvl": 1, "req_level": 1, "mods": [], "icon": "shards", "model": "", "weight": 0, "price": 1, "stack": 1000000000, "desc": "What is left of an item when it stops being one."})
	return out


static func _build_relics() -> Dictionary:
	var out := {}
	var s := func(stat: StringName, value: float, op := "inc") -> Dictionary:
		return {"type": "stat", "stat": stat, "op": op, "value": value}
	var a := func(ability: StringName, key: String, op: String, value: Variant) -> Dictionary:
		return {"type": "ability", "ability": ability, "key": key, "op": op, "value": value}
	var f := func(flag: StringName, value: float) -> Dictionary:
		return {"type": "flag", "flag": flag, "value": value}
	var r := func(name: String, base: StringName, cls: StringName, effects: Array, desc: String, lore: String) -> void:
		var id := id_of(name)
		assert(not out.has(id) and BASES.has(base), "bad relic " + name)
		out[id] = {"id": id, "name": name, "base": base, "cls": cls, "ilvl": int(BASES[base].ilvl), "effects": effects, "desc": desc, "lore": lore}

	# Anyone
	r.call("The Undertow", &"salt_ring", &"", [f.call(&"evade_crit", 0.4), f.call(&"evade_cooldown", 0.5)], "Dodge a blow and your next hit is a critical for 40% more. Each such dodge takes 0.5 s off your cooldowns.", "Step back with the wave. Return with it.")
	r.call("Lantern of the Last Ferry", &"wisp_lantern", &"", [f.call(&"cheat_death", 0.3), f.call(&"rest_regen", 1.0)], "Once every two minutes a killing blow leaves you at 30% health. Out of combat you regenerate twice as fast.", "The ferryman kept it lit for one more passenger. He did not say who.")
	r.call("Grudge", &"iron_thumb_ring", &"", [f.call(&"hurt_nova", 0.7)], "Each wound you take throws 70% weapon damage at everything close.", "Inscribed on the inside, where only the finger can read it.")
	r.call("Coat of Open Doors", &"eelskin_coat", &"", [f.call(&"dodge_blink", 1), s.call(&"dodge_cost", -0.15)], "Your dodge becomes a short teleport and costs 15% less.", "Every lining leads out of a different coat.")
	r.call("Salt Mother's Tithe", &"scarab_pendant", &"", [f.call(&"blood_price", 0.018), s.call(&"life_steal", 0.006, "flat")], "Abilities you cannot afford may be paid for in blood. 0.6% of damage returns as life.", "She takes a little. She always gives a little back. It is never the same little.")
	r.call("The Second Bell", &"bell_shard_pendant", &"", [f.call(&"ability_echo", 0.2)], "Damaging abilities have a 20% chance to repeat at half power.", "Some say the Knell was cast twice and only one was ever found.")
	r.call("Drowned King's Cuirass", &"drowned_guards_mail", &"", [f.call(&"overheal_ward", 0.2), s.call(&"max_health", 0.06)], "Healing past full becomes a ward of up to 20% of your health.", "Still full of water. It will not pour out.")
	r.call("Crow's Share", &"archers_bracers", &"", [f.call(&"execute", 0.25)], "Enemies below 30% health take 25% more damage.", "The crows are never paid. They are simply early.")
	r.call("Boots of the Long Retreat", &"dunestriders", &"", [f.call(&"distance_damage", 0.2), s.call(&"move_speed", 0.08)], "Up to 20% more damage at long range. 8% faster.", "Worn by the only survivor, who would not discuss it.")
	r.call("Three Wet Matches", &"cinder_ring", &"", [f.call(&"status_damage", 0.06), s.call(&"status_duration", 0.3)], "6% more damage for each different affliction on the target. Afflictions last 30% longer.", "None of them strike. All of them work.")
	r.call("The Quiet Hand", &"scribes_gloves", &"", [f.call(&"basic_cooldown", 0.2)], "Every basic attack that hits takes 0.2 s off all cooldowns.", "Idle fingers, the abbot said, and broke them. They learned.")
	r.call("Widow's Walk", &"cliff_boots", &"", [f.call(&"moving_regen", 0.5), s.call(&"stamina_regen", 0.1)], "Your resource regenerates 50% faster while you move.", "She walked the sea wall each night until the wall gave up first.")
	r.call("Tollkeeper's Grin", &"drowned_coin", &"", [f.call(&"kill_explode", 0.6), s.call(&"gold_find", 0.4)], "Enemies you kill burst for 60% weapon damage. 40% more Tolls.", "Heads, you pay. Tails, you are paid for.")
	r.call("Helm of the Third Watch", &"sentinel_helm", &"", [f.call(&"guard_counter", 0.35), f.call(&"parry_window", 0.05)], "0.05 s longer to parry. Your first hit after a block deals 35% more.", "The first watch saw nothing. The second saw it and said nothing.")
	# Vanguard
	r.call("Oathless", &"tomb_cleaver", &"vanguard", [f.call(&"heavy_shockwave", 0.7), s.call(&"attack_speed", -0.06)], "Heavy attacks send a wave for 70% weapon damage. 6% slower.", "Its owner swore to nothing and was never once late.")
	r.call("Weirbreaker", &"drowners_axe", &"vanguard", [a.call(&"reaping_wheel", "hits", "add", 2), a.call(&"reaping_wheel", "knockback", "set", -3.0)], "Reaping Wheel turns twice more and drags enemies in.", "Opened the Mirefen locks in a single night. Nobody asked it to.")
	r.call("Slow Thunder", &"slag_forged_greatsword", &"vanguard", [a.call(&"gravefall", "charges", "set", 2), a.call(&"gravefall", "damage_type", "set", &"storm"), a.call(&"gravefall", "status", "set", {"id": &"shock", "chance": 1.0, "duration": 5.0})], "Gravefall holds two charges and lands as lightning that shocks.", "Count the seconds between the falling and the sound.")
	r.call("Gate of Teeth", &"sunfaced_shield", &"vanguard", [f.call(&"block_reflect", 0.8), f.call(&"parry_burst", 0.8)], "Blocked attackers take 80% weapon damage. Parries burst for 80%.", "A shield should not have an inside like this.")
	# Duskblade
	r.call("Nine Threads", &"salt_etched_stiletto", &"duskblade", [f.call(&"crit_bleed", 0.12), a.call(&"unstitch", "consume_status", "set", &"")], "Criticals open a wound for 12% of weapon damage a second. Unstitch no longer ends the bleeding.", "Eight to sew the wound. One to change your mind.")
	r.call("Vial-Tooth", &"bittern_knife", &"duskblade", [f.call(&"basic_poison", 0.35), f.call(&"status_spread", 5.0)], "Basic attacks poison 35% of the time. The dead pass their afflictions on within 5 m.", "Milked from something that was not a snake.")
	r.call("Afterimage", &"glass_fang", &"duskblade", [a.call(&"shadowstep", "charges", "set", 3), f.call(&"backstab", 0.15)], "Shadowstep holds three charges. 15% more damage from behind.", "It cuts a moment after you do.")
	r.call("Hood of Small Hours", &"reedwoven_hood", &"duskblade", [a.call(&"ash_veil", "self_buff.duration", "add", 4.0), a.call(&"ash_veil", "cooldown", "mul", 0.7)], "Ash Veil protects you for 4 s longer and returns 30% sooner.", "Three in the morning has a weight. This is it.")
	# Emberwright
	r.call("Kindling Crown", &"violet_cowl", &"emberwright", [a.call(&"falling_cinder", "repeat", "add", 2), a.call(&"falling_cinder", "power", "mul", 0.5)], "Falling Cinder falls three times, each half as strong.", "The thorns are matches.")
	r.call("Snowblind", &"sunken_sceptre", &"emberwright", [a.call(&"ember_lance", "damage_type", "set", &"frost"), a.call(&"ember_lance", "status", "set", {"id": &"chill", "chance": 1.0, "duration": 5.0}), f.call(&"freeze_shatter", 1.0)], "Ember Lance becomes ice and always chills. The first hit on a frozen enemy shatters it for 100%.", "The desert has seen snow once. It kept this as proof.")
	r.call("Conductor's Baton", &"prism_staff", &"emberwright", [f.call(&"shock_chain", 0.35), a.call(&"forked_word", "chains", "add", 3)], "Forked Word leaps three times more. Hits on the shocked arc onward for 35%.", "Tap twice for silence.")
	r.call("The Glassblower's Robe", &"facet_sewn_robe", &"emberwright", [f.call(&"resource_shield", 0.3), s.call(&"max_resource", 30, "flat")], "30% of damage is taken from mana instead. 30 more mana.", "Breathe out slowly. Everything you are goes into the shape.")
	# Oathkeeper
	r.call("Noon", &"temple_maul", &"oathkeeper", [a.call(&"tolling_strike", "leave_ground", "set", {"radius": 3.0, "duration": 4.0, "power": 0.3}), a.call(&"tolling_strike", "angle", "add", 60)], "Tolling Strike sweeps far wider and leaves burning light for 4 s.", "It was buried at midday. It has been midday in there ever since.")
	r.call("The Kept Word", &"pale_iron_wall", &"oathkeeper", [a.call(&"cast_oath", "chains", "add", 4), a.call(&"cast_oath", "cooldown", "mul", 0.65)], "Cast Oath passes to four more and returns 35% sooner.", "Heavier each year it goes unbroken.")
	r.call("Mercy's Other Hand", &"sentinel_gauntlets", &"oathkeeper", [a.call(&"mercy", "leave_ground", "set", {"radius": 6.0, "duration": 5.0, "power": 1.0}), a.call(&"mercy", "cast_time", "set", 0.0)], "Mercy is instant and scorches everything near you for 5 s.", "The left one. The right one is in a museum, behaving.")
	# Strider
	r.call("Farewell", &"horn_recurve", &"strider", [a.call(&"longshot", "explode_radius", "set", 2.5), a.call(&"longshot", "pierce", "set", 0)], "Longshot bursts 2.5 m wide instead of passing through.", "Said once, from a distance, and meant.")
	r.call("Trapper's Regret", &"studded_leggings", &"strider", [a.call(&"snare_jaws", "charges", "add", 2), a.call(&"snare_jaws", "arm_time", "set", 0.1)], "Two more snares, armed almost at once.", "The stitching at the calf has been repaired. Often.")
	r.call("Falconer's Debt", &"antler_token", &"strider", [a.call(&"call_hawk", "count", "add", 1), f.call(&"companion_strike", 0.2)], "One more hawk. Spending Focus makes each companion strike for 20% weapon damage.", "She has been paid in full. She still comes back to check.")
	r.call("String of the Moth", &"ash_heart_bow", &"strider", [f.call(&"light_projectile", 0.35), s.call(&"attack_speed", 0.06)], "Light attacks loose a second piercing arrow for 35%. 6% attack speed.", "It hums toward anything lit.")
	# Stormcaller
	r.call("The Argument", &"lantern_crook", &"stormcaller", [a.call(&"arc_lash", "chains", "add", 3), f.call(&"basic_shock", 0.2)], "Arc Lash leaps three times more. Basic attacks shock 20% of the time.", "It began over a goat.")
	r.call("Post-Cutter's Adze", &"cold_iron_bell", &"stormcaller", [a.call(&"spark_post", "charges", "set", 2), f.call(&"companion_burst", 0.8)], "Spark Post holds two charges. Posts and beasts burst for 80% when they end.", "The same hand that plants it may fell it.")
	r.call("Mantle of the Wet Stag", &"scale_hauberk", &"stormcaller", [a.call(&"old_antler", "count", "add", 1), a.call(&"old_antler", "cooldown", "mul", 0.8)], "Old Antler brings another, and returns 20% sooner.", "It never dries. The moss on the shoulders is grateful.")
	# Spellreaver
	r.call("Palimpsest", &"reavers_sabre", &"spellreaver", [a.call(&"rune_edge", "flags.basic_chill", "set", 0.4), a.call(&"rune_edge", "flags.basic_shock", "set", 0.4), f.call(&"status_damage", 0.05)], "Rune Edge also chills and shocks. 5% more damage for each affliction.", "Every word ever written on it is still there, underneath.")
	r.call("The Crease", &"singing_sword", &"spellreaver", [a.call(&"severing_step", "charges", "set", 3), a.call(&"severing_step", "cooldown", "mul", 0.85)], "Severing Step holds three charges and returns 15% sooner.", "Fold along the line.")
	r.call("Overfull", &"buried_eye", &"spellreaver", [a.call(&"spellburst", "leave_ground", "set", {"radius": 4.5, "duration": 3.0, "power": 0.5}), f.call(&"resource_damage", 0.15)], "Spellburst leaves a hollow ringing for 3 s. Up to 15% more damage with full Charge.", "It watched a king drown and did not look away.")
	r.call("Moonwright's Bracers", &"claw_bracers", &"spellreaver", [a.call(&"crescent", "count", "add", 2), a.call(&"crescent", "pierce", "add", 4)], "Crescent throws two more, and they pass through more enemies.", "Work of a smith who only had the moon to copy.")
	return out
