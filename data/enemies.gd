extends RefCounted
## Every enemy, boss, named rare and companion unit. Row numbers are level 1 numbers: ALWAYS read them through `scaled(row, level)`.
##
## Extra keys beyond ARCHITECTURE.md:
##  rare:true, title   a named rare. family attack sets are kept, with something added.
##  phases             bosses only: [{at: health fraction, attacks: [ids], line}], first matching from the bottom applies.
##  companion:true     a unit made by a summon ability. Its attacks deal power x the owner's weapon damage x mult(summon_damage);
##                     its health is `health` x the owner's maximum health. `stationary` units never move.
##  heal attacks       kind "heal" {amount, radius}: heals the owner's side within radius for amount x their maximum health.
##  spawn_weight       relative chance inside its family and biome (0 = placed only by quests, events or bosses).
## Attack `range` is how close the target must be for the AI to choose it; `reach` (projectiles and arcs) falls back to range.
## Telegraphs: none, glint (weapon flash), circle (ground circle at target), line (strip ahead), cone (wedge ahead).
## ai: pack (circle, take turns, rush from behind) | brute (walk in, poise through hits) | skirmisher (strike, then back off)
##  | ranged (hold 10-14 m, retreat when closed) | caster (hold distance, drift) | guard (advance behind a block, punish)
##  | swarm (rush together) | ambusher (hidden until 6 m) | flee (runs, drops loot) | boss | companion | post
const Freeze := preload("res://data/freeze.gd")
const AI := ["pack", "brute", "skirmisher", "ranged", "caster", "guard", "swarm", "ambusher", "flee", "boss", "companion", "post"]
const TELEGRAPHS := ["none", "glint", "circle", "line", "cone"]
const DEEP_TOLL_LEVELS := 2

## Level curves, tuned by tests/balance_sim.gd. Damage is gentler than health because players gain health slower than power.
const HEALTH_GROWTH := 1.2
const DAMAGE_GROWTH := 1.09
const DEEP_HEALTH_GROWTH := 1.12 ## above level 30, where only gear and skill still grow
static var ALL: Dictionary = Freeze.deep(_build())

## Modifiers for elites. Deep Toll tier T gives each elite mini(1 + T / 2, 4) of them; below the endgame named rares have one.
const MODIFIERS := {
	&"swollen": {"id": &"swollen", "name": "Swollen", "desc": "Much more health, slower.", "mods": [{"stat": &"max_health", "op": "more", "value": 0.5}, {"stat": &"move_speed", "op": "inc", "value": -0.12}], "attacks": []},
	&"hasty": {"id": &"hasty", "name": "Hasty", "desc": "Moves and strikes faster.", "mods": [{"stat": &"move_speed", "op": "inc", "value": 0.2}, {"stat": &"attack_speed", "op": "inc", "value": 0.2}], "attacks": []},
	&"plated": {"id": &"plated", "name": "Plated", "desc": "Heavily armoured. Hard to stagger.", "mods": [{"stat": &"armor", "op": "more", "value": 1.0}, {"stat": &"poise", "op": "more", "value": 0.6}], "attacks": []},
	&"kindled": {"id": &"kindled", "name": "Kindled", "desc": "Drops burning ground.", "mods": [{"stat": &"fire_resist", "op": "flat", "value": 0.5}], "attacks": [{"id": &"m_kindled", "anim": "", "kind": "ground_aoe", "range": 12.0, "radius": 2.5, "delay": 1.0, "duration": 4.0, "tick": 0.5, "windup": 0.0, "active": 0.0, "recover": 0.0, "power": 0.25, "damage_type": &"fire", "cooldown": 7.0, "weight": 1, "telegraph": "circle"}]},
	&"rimebound": {"id": &"rimebound", "name": "Rimebound", "desc": "Pulses with cold.", "mods": [{"stat": &"frost_resist", "op": "flat", "value": 0.5}], "attacks": [{"id": &"m_rimebound", "anim": "", "kind": "nova", "range": 5.0, "radius": 5.0, "windup": 1.0, "active": 0.1, "recover": 0.0, "power": 0.5, "damage_type": &"frost", "cooldown": 8.0, "weight": 1, "telegraph": "circle", "status": {"id": &"chill", "chance": 1.0, "duration": 4.0}}]},
	&"forked": {"id": &"forked", "name": "Forked", "desc": "Throws lightning between its blows.", "mods": [{"stat": &"storm_resist", "op": "flat", "value": 0.5}], "attacks": [{"id": &"m_forked", "anim": "", "kind": "projectile", "range": 14.0, "speed": 14.0, "count": 3, "spread": 40.0, "windup": 0.6, "active": 0.1, "recover": 0.0, "power": 0.5, "damage_type": &"storm", "cooldown": 6.0, "weight": 1, "telegraph": "line"}]},
	&"leeching": {"id": &"leeching", "name": "Leeching", "desc": "Heals from the wounds it makes.", "mods": [{"stat": &"life_steal", "op": "flat", "value": 1.5}], "attacks": []},
	&"hallowed": {"id": &"hallowed", "name": "Hallowed", "desc": "Takes less damage from everything but hollow and radiant.", "mods": [{"stat": &"physical_resist", "op": "flat", "value": 0.2}, {"stat": &"fire_resist", "op": "flat", "value": 0.3}, {"stat": &"frost_resist", "op": "flat", "value": 0.3}, {"stat": &"storm_resist", "op": "flat", "value": 0.3}, {"stat": &"poison_resist", "op": "flat", "value": 0.3}], "attacks": []},
	&"mourned": {"id": &"mourned", "name": "Mourned", "desc": "Strikes harder the closer it is to death.", "mods": [{"stat": &"damage", "op": "more", "value": 0.25}], "attacks": []},
}


## The one place enemy numbers meet a level. tier is the Deep Toll tier (adds DEEP_TOLL_LEVELS levels each).
static func scaled(row: Dictionary, level: int, toll_tier := 0) -> Dictionary:
	var l := level + DEEP_TOLL_LEVELS * toll_tier
	return {
		"level": l,
		"health": roundf(float(row.health) * pow(HEALTH_GROWTH, mini(l, 30) - 1) * pow(DEEP_HEALTH_GROWTH, maxi(0, l - 30)) * (1.0 if l >= 5 else 0.8 + 0.05 * (l - 1))),
		"damage": float(row.damage) * pow(DAMAGE_GROWTH, l - 1),
		"armor": float(row.armor) * (60.0 + 22.0 * l) / 82.0, # constant share of damage stopped at equal level
		"poise": float(row.poise) * (1.0 + 0.045 * (l - 1)),
		"xp": xp_for(row, l),
	}


static func xp_for(row: Dictionary, level: int) -> int:
	return roundi(float(row.xp) * (1.0 + 0.115 * (level - 1)))


static func _at(id: StringName, anim: String, kind: String, reach: float, times: Array, power: float, type: StringName, cooldown: float, weight: int, telegraph: String, extra := {}) -> Dictionary:
	var a := {"id": id, "anim": anim, "kind": kind, "range": reach, "windup": times[0], "active": times[1], "recover": times[2], "power": power, "damage_type": type, "cooldown": cooldown, "weight": weight, "telegraph": telegraph}
	a.merge(extra)
	return a


static func _st(id: StringName, chance: float, duration: float, potency := 0.0) -> Dictionary:
	return {"status": {"id": id, "chance": chance, "duration": duration, "potency": potency}}


static func _build() -> Dictionary:
	var out := {}
	var P := &"physical"
	var base := func(id: StringName, name: String, family: StringName, biome: StringName, model: String, rig: String, stats: Array, ai: String, resist: Dictionary, loot: StringName, attacks: Array) -> void:
		out[id] = {"id": id, "name": name, "family": family, "biome": biome, "model": model, "rig": rig, "scale": 1.0, "tier": "normal",
			"health": stats[0], "damage": stats[1], "armor": stats[2], "poise": stats[3], "speed": stats[4], "xp": stats[5], "ai": ai, "resist": resist, "loot": loot, "sounds": model, "spawn_weight": 10, "attacks": attacks}
	# A variant copies a row, changes keys, multiplies numbers given in `mult`, and adds attacks.
	var variant := func(id: StringName, from: StringName, name: String, change: Dictionary, mult := {}, extra_attacks := []) -> void:
		var row: Dictionary = out[from].duplicate(true)
		row.id = id
		row.name = name
		row.spawn_weight = 4
		for k: String in mult:
			row[k] = snappedf(float(row[k]) * float(mult[k]), 0.1)
		row.merge(change, true)
		row.attacks.append_array(extra_attacks)
		out[id] = row
	var ELITE := {"health": 3.6, "damage": 1.35, "armor": 1.3, "poise": 3.2, "xp": 4.5}

	# --- The Gloamwood ---
	base.call(&"gloam_wolf", "Gloam Wolf", &"wolf", &"gloamwood", "wolf", "quadruped", [47, 9, 4, 18, 6.2, 12], "pack", {}, &"beast", [
		_at(&"bite", "attack_1", "melee_arc", 2.0, [0.45, 0.15, 0.6], 1.0, P, 1.6, 3, "none", {"angle": 70}),
		_at(&"lunge", "attack_2", "leap", 6.5, [0.7, 0.35, 0.9], 1.5, P, 5.0, 2, "glint", {"distance": 6.0, "radius": 1.4})])
	variant.call(&"lean_wolf", &"gloam_wolf", "Lean Wolf", {"scale": 0.85, "speed": 7.0, "ai": "swarm"}, {"health": 0.7, "damage": 0.8, "xp": 0.8})
	variant.call(&"gloam_howler", &"gloam_wolf", "Gloam Howler", {"tier": "elite", "scale": 1.3, "spawn_weight": 1}, ELITE, [
		_at(&"howl", "howl", "summon", 16.0, [1.1, 0.2, 0.6], 0.0, P, 18.0, 4, "none", {"unit": &"lean_wolf", "duration": 40.0, "count": 2}),
		_at(&"rake", "attack_3", "melee_arc", 2.6, [0.5, 0.4, 0.8], 0.8, P, 4.0, 3, "glint", {"angle": 120, "hits": 2}.merged(_st(&"bleed", 0.6, 5.0, 0.08)))])
	base.call(&"rootbound", "Rootbound", &"rootbound", &"gloamwood", "rootbound", "humanoid", [69, 12, 10, 42, 2.6, 16], "brute", {&"physical": 0.1, &"fire": -0.35, &"poison": 0.4}, &"wood", [
		_at(&"club", "enemy_overhead", "melee_arc", 2.6, [0.95, 0.2, 1.0], 1.5, P, 2.6, 3, "glint", {"angle": 60, "poise": 28}),
		_at(&"sweep", "enemy_sweep", "melee_arc", 2.9, [0.8, 0.3, 0.9], 1.1, P, 3.4, 2, "none", {"angle": 170, "knockback": 4.0})])
	variant.call(&"mossback", &"rootbound", "Mossback", {"scale": 1.1}, {"health": 1.3, "damage": 0.85, "speed": 0.8, "xp": 1.15}, [
		_at(&"spores", "enemy_cast", "nova", 3.5, [1.0, 0.2, 1.0], 0.5, &"poison", 8.0, 2, "circle", {"radius": 3.5}.merged(_st(&"poison", 1.0, 5.0, 0.2)))])
	variant.call(&"elder_rootbound", &"rootbound", "Elder Rootbound", {"tier": "elite", "scale": 1.35, "spawn_weight": 1}, ELITE, [
		_at(&"grasping_roots", "enemy_cast", "ground_aoe", 12.0, [1.1, 0.2, 0.9], 1.2, P, 7.0, 3, "circle", {"radius": 2.6, "delay": 0.8, "duration": 0.0, "tick": 0.0}.merged(_st(&"stun", 1.0, 0.8)))])
	base.call(&"hollow_brigand", "Hollow Brigand", &"brigand", &"gloamwood", "brigand", "humanoid", [52, 9, 8, 24, 4.2, 14], "skirmisher", {&"hollow": 0.2, &"radiant": -0.2}, &"outlaw", [
		_at(&"slash", "enemy_slash_1", "melee_arc", 2.1, [0.5, 0.15, 0.3], 0.9, P, 1.5, 3, "none", {"angle": 90}),
		_at(&"slash_again", "enemy_slash_2", "melee_arc", 2.1, [0.35, 0.15, 0.7], 1.0, P, 3.0, 2, "none", {"angle": 90}),
		_at(&"stab", "enemy_thrust", "dash_strike", 4.5, [0.65, 0.2, 0.9], 1.4, P, 5.0, 2, "glint", {"distance": 4.0, "width": 1.0})])
	variant.call(&"brigand_bowman", &"hollow_brigand", "Brigand Bowman", {"ai": "ranged", "attacks": [
		_at(&"loose", "enemy_shoot", "projectile", 18.0, [0.9, 0.1, 0.7], 1.1, P, 2.4, 4, "glint", {"speed": 24.0, "count": 1, "spread": 0.0}),
		_at(&"shove", "enemy_slash_1", "melee_arc", 1.8, [0.45, 0.15, 0.6], 0.6, P, 4.0, 1, "none", {"angle": 80, "knockback": 5.0})]}, {"health": 0.75})
	variant.call(&"brigand_captain", &"hollow_brigand", "Brigand Captain", {"tier": "elite", "scale": 1.12, "ai": "guard", "spawn_weight": 1}, ELITE, [
		_at(&"ring_of_steel", "enemy_sweep", "melee_arc", 2.8, [0.75, 0.3, 0.9], 1.2, P, 6.0, 2, "glint", {"angle": 300}),
		_at(&"hook", "enemy_thrust", "projectile", 11.0, [0.7, 0.1, 0.8], 0.5, P, 9.0, 2, "line", {"speed": 20.0, "count": 1, "spread": 0.0, "knockback": -9.0})])

	# --- Mirefen ---
	base.call(&"drowned", "Drowned", &"drowned", &"mirefen", "drowned", "humanoid", [60, 10, 5, 30, 2.4, 15], "ambusher", {&"frost": 0.3, &"poison": 0.3, &"storm": -0.3}, &"drowned", [
		_at(&"clutch", "enemy_slash_1", "melee_arc", 2.0, [0.7, 0.2, 0.5], 1.0, P, 1.8, 3, "none", {"angle": 80}),
		_at(&"clutch_twice", "enemy_slash_3", "melee_arc", 2.2, [0.6, 0.45, 0.9], 0.8, P, 4.0, 2, "none", {"angle": 80, "hits": 2}),
		_at(&"pull_under", "enemy_overhead", "melee_arc", 2.2, [1.0, 0.2, 1.1], 1.6, &"frost", 6.0, 1, "glint", {"angle": 60}.merged(_st(&"chill", 1.0, 4.0)))])
	variant.call(&"drowned_bride", &"drowned", "Drowned Bride", {"ai": "caster"}, {"health": 0.85}, [
		_at(&"wail", "enemy_cast", "nova", 6.0, [1.2, 0.2, 0.8], 0.8, &"hollow", 8.0, 3, "circle", {"radius": 6.0}.merged(_st(&"chill", 1.0, 5.0)))])
	variant.call(&"drowned_guard", &"drowned", "Drowned Guard", {"tier": "elite", "scale": 1.2, "ai": "guard", "spawn_weight": 1}, ELITE, [
		_at(&"anchor", "enemy_sweep", "melee_arc", 3.4, [1.0, 0.3, 1.1], 1.7, P, 5.0, 3, "glint", {"angle": 200, "knockback": 6.0})])
	base.call(&"bog_spitter", "Bog Spitter", &"spitter", &"mirefen", "spitter", "creature", [45, 9, 3, 16, 3.8, 14], "ranged", {&"poison": 0.6, &"frost": -0.2}, &"beast", [
		_at(&"spit", "attack_1", "projectile", 15.0, [0.6, 0.1, 0.6], 0.9, &"poison", 2.2, 4, "none", {"speed": 13.0, "count": 1, "spread": 0.0}.merged(_st(&"poison", 1.0, 5.0, 0.12))),
		_at(&"pool", "attack_2", "ground_aoe", 13.0, [0.9, 0.2, 0.8], 0.3, &"poison", 8.0, 2, "circle", {"radius": 2.4, "delay": 0.9, "duration": 5.0, "tick": 0.5}),
		_at(&"hop_away", "attack_3", "leap", 3.0, [0.4, 0.4, 0.5], 0.8, P, 6.0, 3, "none", {"distance": 6.0, "radius": 1.5})])
	variant.call(&"bloat_spitter", &"bog_spitter", "Bloated Spitter", {"scale": 1.2, "speed": 2.6}, {"health": 1.4, "xp": 1.2}, [
		_at(&"triple_spit", "attack_1", "projectile", 14.0, [0.8, 0.2, 0.9], 0.7, &"poison", 5.0, 3, "cone", {"speed": 12.0, "count": 3, "spread": 36.0})])
	variant.call(&"mother_spitter", &"bog_spitter", "Brood Spitter", {"tier": "elite", "scale": 1.5, "spawn_weight": 1}, ELITE, [
		_at(&"brood", "howl", "summon", 14.0, [1.2, 0.2, 0.8], 0.0, P, 16.0, 3, "none", {"unit": &"bog_spitter", "duration": 40.0, "count": 2})])
	base.call(&"fen_wisp", "Fen Wisp", &"wisp", &"mirefen", "wisp", "creature", [34, 10, 0, 10, 4.6, 15], "caster", {&"physical": 0.35, &"frost": -0.25}, &"spirit", [
		_at(&"mote", "attack_1", "projectile", 14.0, [0.7, 0.1, 0.4], 0.9, &"storm", 2.0, 4, "none", {"speed": 9.0, "count": 1, "spread": 0.0, "homing": 1.6}),
		_at(&"flare", "attack_2", "nova", 3.0, [0.9, 0.1, 1.0], 1.4, &"storm", 6.0, 3, "circle", {"radius": 3.2})])
	variant.call(&"lure_wisp", &"fen_wisp", "Lure Wisp", {}, {"damage": 0.9}, [
		_at(&"blink_behind", "attack_3", "blink", 12.0, [0.3, 0.1, 0.4], 0.0, &"storm", 7.0, 3, "none", {"distance": 9.0})])
	variant.call(&"lantern_wisp", &"fen_wisp", "Lantern-Keeper", {"tier": "elite", "scale": 1.6, "spawn_weight": 1}, ELITE, [
		_at(&"ring_of_motes", "attack_3", "projectile", 14.0, [1.0, 0.2, 0.9], 0.8, &"storm", 7.0, 3, "circle", {"speed": 8.0, "count": 8, "spread": 360.0})])

	# --- The Saltbone Reach ---
	base.call(&"salt_scarab", "Salt Scarab", &"scarab", &"saltbone", "scarab", "creature", [49, 9, 22, 34, 4.4, 15], "swarm", {&"physical": 0.15, &"frost": -0.25}, &"beast", [
		_at(&"mandibles", "attack_1", "melee_arc", 1.9, [0.4, 0.15, 0.4], 0.8, P, 1.1, 4, "none", {"angle": 70}),
		_at(&"roll", "attack_2", "dash_strike", 9.0, [0.9, 0.5, 1.2], 1.5, P, 7.0, 2, "line", {"distance": 9.0, "width": 1.4, "knockback": 5.0})])
	variant.call(&"glass_scarab", &"salt_scarab", "Burrowing Scarab", {"ai": "ambusher"}, {"health": 0.9, "damage": 1.15}, [
		_at(&"erupt", "attack_3", "ground_aoe", 10.0, [0.5, 0.2, 0.8], 1.5, P, 8.0, 3, "circle", {"radius": 2.0, "delay": 0.8, "duration": 0.0, "tick": 0.0, "knockback": 4.0})])
	variant.call(&"tomb_scarab", &"salt_scarab", "Tomb Scarab", {"tier": "elite", "scale": 1.8, "ai": "brute", "spawn_weight": 1}, ELITE, [
		_at(&"salt_spray", "attack_3", "projectile", 10.0, [0.8, 0.2, 0.8], 0.6, P, 6.0, 3, "cone", {"speed": 16.0, "count": 6, "spread": 60.0})])
	base.call(&"dune_reaver", "Dune Reaver", &"reaver", &"saltbone", "reaver", "humanoid", [52, 10, 8, 24, 5.2, 16], "skirmisher", {&"fire": 0.2}, &"outlaw", [
		_at(&"sabre_1", "enemy_slash_1", "melee_arc", 2.2, [0.35, 0.12, 0.15], 0.7, P, 1.4, 4, "none", {"angle": 100}),
		_at(&"sabre_2", "enemy_slash_2", "melee_arc", 2.2, [0.25, 0.12, 0.15], 0.7, P, 2.0, 3, "none", {"angle": 100}),
		_at(&"sabre_3", "enemy_slash_3", "melee_arc", 2.4, [0.45, 0.15, 0.9], 1.2, P, 3.6, 2, "glint", {"angle": 130}.merged(_st(&"bleed", 0.5, 5.0, 0.1)))])
	variant.call(&"reaver_slinger", &"dune_reaver", "Reaver Slinger", {"ai": "ranged", "attacks": [
		_at(&"fire_pot", "enemy_shoot", "ground_aoe", 15.0, [0.8, 0.1, 0.7], 1.0, &"fire", 3.2, 4, "circle", {"radius": 2.0, "delay": 0.9, "duration": 0.0, "tick": 0.0}.merged(_st(&"burn", 1.0, 4.0, 0.1))),
		_at(&"cut_and_run", "enemy_slash_2", "melee_arc", 2.0, [0.4, 0.12, 0.4], 0.7, P, 2.5, 2, "none", {"angle": 90})]}, {"health": 0.8})
	variant.call(&"reaver_bladedancer", &"dune_reaver", "Reaver Bladedancer", {"tier": "elite", "scale": 1.1, "spawn_weight": 1}, ELITE, [
		_at(&"crossing", "enemy_thrust", "dash_strike", 8.0, [0.5, 0.25, 0.2], 1.1, P, 4.0, 3, "line", {"distance": 8.0, "width": 1.3, "repeat": 1}),
		_at(&"whirl", "enemy_sweep", "melee_arc", 2.8, [0.6, 0.8, 1.0], 0.6, P, 8.0, 2, "glint", {"angle": 360, "hits": 4})])
	base.call(&"tomb_sentinel", "Tomb Sentinel", &"sentinel", &"saltbone", "sentinel", "humanoid", [83, 13, 24, 60, 2.2, 22], "guard", {&"physical": 0.15, &"poison": 0.8, &"radiant": -0.2, &"storm": -0.15}, &"construct", [
		_at(&"spear", "enemy_thrust", "melee_arc", 3.6, [0.85, 0.15, 0.9], 1.4, P, 2.6, 4, "glint", {"angle": 30}),
		_at(&"stone_sweep", "enemy_sweep", "melee_arc", 3.2, [1.0, 0.3, 1.2], 1.2, P, 4.5, 2, "none", {"angle": 190, "poise": 30}),
		_at(&"stamp", "enemy_overhead", "nova", 3.0, [1.2, 0.2, 1.2], 1.6, P, 8.0, 2, "circle", {"radius": 3.6, "knockback": 5.0})])
	variant.call(&"sun_sentinel", &"tomb_sentinel", "Sun Sentinel", {}, {"damage": 0.95, "xp": 1.1}, [
		_at(&"sun_lance", "enemy_cast", "beam", 14.0, [1.3, 1.2, 1.0], 0.35, &"fire", 9.0, 3, "line", {"duration": 1.2, "tick": 0.3})])
	variant.call(&"sentinel_prefect", &"tomb_sentinel", "Sentinel Prefect", {"tier": "elite", "scale": 1.25, "spawn_weight": 1}, ELITE, [
		_at(&"salt_wall", "enemy_cast", "ground_aoe", 14.0, [1.0, 0.2, 0.8], 1.4, P, 7.0, 3, "circle", {"radius": 3.0, "delay": 0.9, "duration": 0.0, "tick": 0.0, "repeat": 2})])

	# --- The Hoarpeaks ---
	base.call(&"rime_wolf", "Rime Wolf", &"rime_wolf", &"hoarpeaks", "rime_wolf", "quadruped", [52, 10, 6, 24, 6.6, 16], "pack", {&"frost": 0.5, &"fire": -0.3}, &"beast", [
		_at(&"cold_bite", "attack_1", "melee_arc", 2.1, [0.4, 0.15, 0.5], 0.9, P, 1.5, 3, "none", {"angle": 70}.merged(_st(&"chill", 0.5, 4.0))),
		_at(&"long_lunge", "attack_2", "leap", 8.0, [0.75, 0.4, 0.9], 1.5, P, 5.5, 2, "glint", {"distance": 8.0, "radius": 1.5}),
		_at(&"frost_breath", "attack_3", "melee_arc", 4.5, [0.9, 0.5, 0.9], 0.5, &"frost", 7.0, 2, "cone", {"angle": 55, "hits": 3}.merged(_st(&"chill", 1.0, 5.0)))])
	variant.call(&"snow_stalker", &"rime_wolf", "Snow Stalker", {"ai": "ambusher"}, {"damage": 1.2, "health": 0.9})
	variant.call(&"rime_matriarch", &"rime_wolf", "Rime Matriarch", {"tier": "elite", "scale": 1.4, "spawn_weight": 1}, ELITE, [
		_at(&"winter_call", "howl", "nova", 7.0, [1.2, 0.2, 0.7], 0.8, &"frost", 12.0, 3, "circle", {"radius": 7.0}.merged(_st(&"chill", 1.0, 6.0)))])
	base.call(&"frost_revenant", "Frost Revenant", &"revenant", &"hoarpeaks", "revenant", "humanoid", [63, 11, 16, 34, 3.4, 18], "guard", {&"frost": 0.6, &"poison": 0.5, &"fire": -0.2, &"radiant": -0.2}, &"soldier", [
		_at(&"cut", "enemy_slash_1", "melee_arc", 2.3, [0.6, 0.15, 0.4], 1.0, P, 1.9, 3, "none", {"angle": 100}),
		_at(&"delayed_cut", "enemy_overhead", "melee_arc", 2.5, [1.35, 0.15, 0.8], 1.7, &"frost", 4.5, 3, "glint", {"angle": 60}.merged(_st(&"chill", 1.0, 5.0))),
		_at(&"riposte", "enemy_thrust", "dash_strike", 4.0, [0.4, 0.2, 0.9], 1.2, P, 6.0, 2, "glint", {"distance": 3.5, "width": 1.0})])
	variant.call(&"revenant_archer", &"frost_revenant", "Revenant Archer", {"ai": "ranged", "attacks": [
		_at(&"ice_arrow", "enemy_shoot", "projectile", 20.0, [1.0, 0.1, 0.6], 1.1, &"frost", 2.6, 4, "glint", {"speed": 28.0, "count": 1, "spread": 0.0}.merged(_st(&"chill", 1.0, 4.0))),
		_at(&"arrow_fan", "enemy_shoot", "projectile", 14.0, [1.2, 0.1, 0.9], 0.7, P, 7.0, 2, "cone", {"speed": 24.0, "count": 5, "spread": 40.0})]}, {"health": 0.75})
	variant.call(&"revenant_oathbearer", &"frost_revenant", "Revenant Oathbearer", {"tier": "elite", "scale": 1.15, "spawn_weight": 1}, ELITE, [
		_at(&"oath_of_ice", "enemy_cast", "ground_aoe", 10.0, [1.0, 0.2, 0.9], 0.35, &"frost", 9.0, 3, "circle", {"radius": 3.5, "delay": 0.8, "duration": 5.0, "tick": 0.5}.merged(_st(&"chill", 0.5, 3.0)))])
	base.call(&"ice_golem", "Ice Golem", &"ice_golem", &"hoarpeaks", "ice_golem", "humanoid", [108, 15, 20, 85, 2.0, 28], "brute", {&"frost": 0.75, &"poison": 0.8, &"physical": 0.1, &"fire": -0.35}, &"construct", [
		_at(&"hammer_fists", "enemy_overhead", "melee_arc", 3.2, [1.2, 0.2, 1.3], 1.7, P, 3.2, 3, "glint", {"angle": 80, "poise": 45}),
		_at(&"backhand", "enemy_sweep", "melee_arc", 3.6, [0.9, 0.3, 1.0], 1.1, P, 4.0, 2, "none", {"angle": 200, "knockback": 8.0}),
		_at(&"throw_boulder", "enemy_cast", "projectile", 16.0, [1.4, 0.1, 1.0], 1.5, &"frost", 7.0, 2, "circle", {"speed": 14.0, "count": 1, "spread": 0.0, "explode_radius": 2.5})])
	variant.call(&"glacier_golem", &"ice_golem", "Cracked Golem", {}, {"health": 0.75, "speed": 1.4, "damage": 0.9})
	variant.call(&"old_glacier", &"ice_golem", "Old Glacier", {"tier": "elite", "scale": 1.3, "spawn_weight": 1}, ELITE, [
		_at(&"avalanche", "enemy_cast", "ground_aoe", 14.0, [1.2, 0.2, 1.2], 1.3, &"frost", 9.0, 3, "circle", {"radius": 2.8, "delay": 1.0, "duration": 0.0, "tick": 0.0, "repeat": 3})])

	# --- Cinderreach ---
	base.call(&"cinder_hound", "Cinder Hound", &"cinder_hound", &"cinderreach", "cinder_hound", "quadruped", [52, 10, 8, 24, 7.0, 18], "swarm", {&"fire": 0.7, &"frost": -0.3}, &"beast", [
		_at(&"snap", "attack_1", "melee_arc", 2.0, [0.3, 0.12, 0.3], 0.7, P, 1.0, 4, "none", {"angle": 70}),
		_at(&"burning_pounce", "attack_2", "leap", 7.0, [0.6, 0.35, 0.8], 1.3, &"fire", 5.0, 2, "glint", {"distance": 7.0, "radius": 1.6}.merged(_st(&"burn", 1.0, 4.0, 0.12)))])
	variant.call(&"ember_hound", &"cinder_hound", "Coal-Belly Hound", {}, {"health": 0.8}, [
		_at(&"burst", "attack_3", "nova", 2.5, [1.2, 0.1, 1.4], 2.2, &"fire", 10.0, 3, "circle", {"radius": 3.5})])
	variant.call(&"pyre_hound", &"cinder_hound", "Pyre Hound", {"tier": "elite", "scale": 1.45, "ai": "pack", "spawn_weight": 1}, ELITE, [
		_at(&"fire_trail", "attack_3", "dash_strike", 11.0, [0.7, 0.5, 0.8], 1.2, &"fire", 6.0, 3, "line", {"distance": 11.0, "width": 1.6, "leave_ground": {"radius": 1.6, "duration": 4.0, "power": 0.5}})])
	base.call(&"ashen_soldier", "Ashen Soldier", &"ashen", &"cinderreach", "ashen_soldier", "humanoid", [65, 11, 20, 38, 3.6, 20], "guard", {&"fire": 0.5, &"frost": -0.15}, &"soldier", [
		_at(&"drill_1", "enemy_thrust", "melee_arc", 2.8, [0.55, 0.12, 0.25], 0.8, P, 1.8, 4, "none", {"angle": 35}),
		_at(&"drill_2", "enemy_slash_2", "melee_arc", 2.4, [0.4, 0.15, 0.3], 0.8, P, 2.4, 3, "none", {"angle": 110}),
		_at(&"shield_drive", "enemy_overhead", "dash_strike", 5.0, [0.8, 0.25, 1.0], 1.4, P, 6.5, 2, "line", {"distance": 5.0, "width": 1.5, "poise": 40, "knockback": 5.0})])
	variant.call(&"ashen_censer", &"ashen_soldier", "Ashen Censer", {"ai": "caster", "attacks": [
		_at(&"ember_rain", "enemy_cast", "ground_aoe", 15.0, [1.0, 0.2, 0.7], 1.1, &"fire", 3.4, 4, "circle", {"radius": 2.4, "delay": 0.9, "duration": 0.0, "tick": 0.0}),
		_at(&"smoke_mend", "enemy_cast", "heal", 10.0, [1.4, 0.2, 0.8], 0.0, &"fire", 10.0, 2, "none", {"amount": 0.15, "radius": 8.0})]}, {"health": 0.75})
	variant.call(&"ashen_centurion", &"ashen_soldier", "Ashen Centurion", {"tier": "elite", "scale": 1.18, "spawn_weight": 1}, ELITE, [
		_at(&"standard", "enemy_cast", "summon", 14.0, [1.0, 0.2, 0.6], 0.0, P, 20.0, 2, "none", {"unit": &"ashen_soldier", "duration": 40.0, "count": 2}),
		_at(&"execution", "enemy_overhead", "melee_arc", 2.8, [1.3, 0.15, 1.1], 2.0, &"fire", 6.0, 3, "glint", {"angle": 60})])
	base.call(&"magma_brute", "Magma Brute", &"brute", &"cinderreach", "magma_brute", "humanoid", [112, 15, 16, 80, 2.4, 30], "brute", {&"fire": 0.75, &"physical": 0.1, &"frost": -0.35}, &"construct", [
		_at(&"slab", "enemy_overhead", "melee_arc", 3.2, [1.1, 0.2, 1.1], 1.6, &"fire", 3.0, 3, "glint", {"angle": 80, "leave_ground": {"radius": 2.0, "duration": 3.0, "power": 0.4}}),
		_at(&"stomp", "enemy_sweep", "nova", 3.5, [0.9, 0.2, 1.0], 1.1, &"fire", 5.0, 2, "circle", {"radius": 4.0, "knockback": 6.0}),
		_at(&"spew", "enemy_cast", "projectile", 12.0, [1.0, 0.3, 1.0], 0.6, &"fire", 7.0, 2, "cone", {"speed": 12.0, "count": 5, "spread": 50.0})])
	variant.call(&"slag_brute", &"magma_brute", "Cooling Brute", {}, {"armor": 2.0, "speed": 0.75, "health": 1.1})
	variant.call(&"furnace_brute", &"magma_brute", "Furnace Brute", {"tier": "elite", "scale": 1.3, "spawn_weight": 1}, ELITE, [
		_at(&"eruption", "enemy_cast", "ground_aoe", 14.0, [1.2, 0.2, 1.0], 0.35, &"fire", 9.0, 3, "circle", {"radius": 3.2, "delay": 1.0, "duration": 5.0, "tick": 0.5, "repeat": 1})])

	# --- The Glasswild ---
	base.call(&"shardling", "Shardling", &"shardling", &"glasswild", "shardling", "creature", [38, 10, 12, 16, 5.4, 17], "swarm", {&"storm": 0.4, &"physical": -0.15}, &"crystal", [
		_at(&"prick", "attack_1", "melee_arc", 1.6, [0.3, 0.1, 0.3], 0.7, P, 1.0, 4, "none", {"angle": 60}),
		_at(&"shard_spray", "attack_2", "projectile", 8.0, [0.6, 0.1, 0.6], 0.5, P, 4.5, 2, "cone", {"speed": 20.0, "count": 3, "spread": 30.0})])
	variant.call(&"singing_shardling", &"shardling", "Singing Shardling", {}, {"damage": 0.9}, [
		_at(&"pitch", "attack_3", "nova", 4.0, [1.0, 0.1, 0.8], 0.9, &"storm", 7.0, 3, "circle", {"radius": 4.5}.merged(_st(&"shock", 1.0, 5.0)))])
	variant.call(&"shard_cluster", &"shardling", "Shard Cluster", {"tier": "elite", "scale": 2.0, "ai": "brute", "spawn_weight": 1}, ELITE, [
		_at(&"shed", "attack_3", "summon", 12.0, [1.0, 0.2, 0.8], 0.0, P, 14.0, 3, "none", {"unit": &"shardling", "duration": 40.0, "count": 3})])
	base.call(&"mirror_knight", "Mirror Knight", &"mirror_knight", &"glasswild", "mirror_knight", "humanoid", [72, 12, 22, 44, 3.8, 24], "guard", {&"radiant": 0.4, &"storm": 0.3, &"hollow": -0.25}, &"soldier", [
		_at(&"first_form", "enemy_slash_1", "melee_arc", 2.5, [0.55, 0.15, 0.2], 0.9, P, 1.8, 3, "none", {"angle": 110}),
		_at(&"second_form", "enemy_slash_3", "melee_arc", 2.5, [0.8, 0.15, 0.3], 1.0, P, 2.8, 3, "none", {"angle": 110}),
		_at(&"reflection", "enemy_thrust", "dash_strike", 9.0, [0.7, 0.2, 0.8], 1.3, &"radiant", 6.0, 2, "line", {"distance": 8.0, "width": 1.2})])
	variant.call(&"cracked_knight", &"mirror_knight", "Cracked Knight", {}, {"health": 0.85}, [
		_at(&"cast_light", "enemy_cast", "projectile", 14.0, [0.8, 0.1, 0.7], 0.8, &"radiant", 4.5, 3, "line", {"speed": 18.0, "count": 2, "spread": 14.0, "pierce": 3})])
	variant.call(&"mirror_champion", &"mirror_knight", "Mirror Champion", {"tier": "elite", "scale": 1.15, "spawn_weight": 1}, ELITE, [
		_at(&"twofold", "enemy_cast", "summon", 14.0, [1.0, 0.2, 0.5], 0.0, P, 22.0, 2, "none", {"unit": &"cracked_knight", "duration": 25.0, "count": 1}),
		_at(&"third_form", "enemy_overhead", "melee_arc", 3.0, [1.5, 0.15, 0.9], 2.1, &"radiant", 6.0, 3, "glint", {"angle": 70})])
	base.call(&"prism_wyrmlet", "Prism Wyrmlet", &"wyrmlet", &"glasswild", "wyrmlet", "creature", [65, 12, 12, 36, 5.0, 26], "skirmisher", {&"fire": 0.25, &"frost": 0.25, &"storm": 0.25}, &"crystal", [
		_at(&"claw", "attack_1", "melee_arc", 2.4, [0.5, 0.15, 0.4], 1.0, P, 1.8, 3, "none", {"angle": 90}),
		_at(&"prism_breath", "attack_2", "beam", 9.0, [0.9, 1.0, 0.9], 0.4, &"storm", 6.0, 3, "cone", {"duration": 1.0, "tick": 0.25}),
		_at(&"tail", "attack_3", "melee_arc", 3.2, [0.7, 0.3, 0.9], 1.2, P, 5.0, 2, "none", {"angle": 220, "knockback": 6.0})])
	variant.call(&"dusk_wyrmlet", &"prism_wyrmlet", "Dusk Wyrmlet", {"ai": "ranged"}, {"health": 0.9}, [
		_at(&"dusk_bolts", "attack_2", "projectile", 16.0, [0.7, 0.3, 0.7], 0.6, &"hollow", 4.0, 4, "line", {"speed": 18.0, "count": 4, "spread": 24.0})])
	variant.call(&"elder_wyrmlet", &"prism_wyrmlet", "Elder Wyrmlet", {"tier": "elite", "scale": 1.5, "spawn_weight": 1}, ELITE, [
		_at(&"refract", "howl", "projectile", 14.0, [1.1, 0.2, 0.8], 0.7, &"storm", 8.0, 3, "circle", {"speed": 12.0, "count": 12, "spread": 360.0})])

	# --- Named rares: one twist each ---
	var rare := func(id: StringName, from: StringName, name: String, title: String, change: Dictionary, attacks: Array) -> void:
		variant.call(id, from, name, {"tier": "elite", "rare": true, "title": title, "loot": &"rare", "spawn_weight": 0}.merged(change, true), {"health": 1.35, "damage": 1.1, "xp": 2.2}, attacks)
	rare.call(&"rare_greywhistle", &"gloam_howler", "Greywhistle", "Who Comes When Called", {"scale": 1.45}, [
		_at(&"triple_lunge", "attack_2", "leap", 8.0, [0.6, 0.35, 0.3], 1.2, P, 8.0, 4, "glint", {"distance": 7.0, "radius": 1.6, "repeat": 2})])
	rare.call(&"rare_hollin", &"elder_rootbound", "Old Hollin", "The Gallows Tree", {"scale": 1.6}, [
		_at(&"falling_boughs", "enemy_cast", "ground_aoe", 14.0, [1.0, 0.2, 0.7], 1.2, P, 8.0, 3, "circle", {"radius": 2.2, "delay": 0.9, "duration": 0.0, "tick": 0.0, "repeat": 4})])
	rare.call(&"rare_peg_marrow", &"brigand_captain", "Peg Marrow", "Queen of the Toll Road", {}, [
		_at(&"coin_shot", "enemy_shoot", "projectile", 14.0, [0.6, 0.1, 0.5], 0.5, P, 5.0, 3, "cone", {"speed": 26.0, "count": 6, "spread": 40.0})])
	rare.call(&"rare_lockmaster", &"drowned_guard", "The Lockmaster", "Still on Shift", {"scale": 1.4}, [
		_at(&"open_the_gate", "enemy_cast", "dash_strike", 12.0, [1.2, 0.4, 1.0], 1.6, &"frost", 9.0, 3, "line", {"distance": 12.0, "width": 3.0, "knockback": 9.0})])
	rare.call(&"rare_gulp", &"mother_spitter", "Gulp", "The Ferry-Eater", {"scale": 2.0, "ai": "brute"}, [
		_at(&"swallow", "attack_3", "melee_arc", 3.5, [1.1, 0.2, 1.4], 2.2, &"poison", 7.0, 3, "cone", {"angle": 60})])
	rare.call(&"rare_tessarid", &"tomb_scarab", "Tessarid", "The Patient Lid", {"scale": 2.3}, [
		_at(&"long_roll", "attack_2", "dash_strike", 14.0, [0.8, 0.8, 0.5], 1.3, P, 8.0, 4, "line", {"distance": 14.0, "width": 2.2, "repeat": 2, "knockback": 8.0})])
	rare.call(&"rare_sabbeth", &"reaver_bladedancer", "Sabbeth Two-Rivers", "Owed a Duel", {}, [
		_at(&"stillness", "parry", "melee_arc", 4.0, [1.6, 0.1, 0.8], 2.4, P, 9.0, 3, "glint", {"angle": 40})])
	rare.call(&"rare_whitemaw", &"rime_matriarch", "Whitemaw", "Last of the First Pack", {"scale": 1.7}, [
		_at(&"whiteout", "howl", "ground_aoe", 12.0, [1.0, 0.2, 0.6], 0.3, &"frost", 14.0, 3, "circle", {"radius": 6.0, "delay": 0.8, "duration": 6.0, "tick": 0.5}.merged(_st(&"chill", 0.4, 3.0)))])
	rare.call(&"rare_edrik", &"revenant_oathbearer", "Edrik Half-Frozen", "The Better Half", {}, [
		_at(&"ice_spears", "enemy_cast", "projectile", 16.0, [0.9, 0.2, 0.7], 0.8, &"frost", 6.0, 3, "line", {"speed": 20.0, "count": 3, "spread": 20.0, "pierce": 2})])
	rare.call(&"rare_kettle", &"furnace_brute", "Kettle", "Never Quite Off the Boil", {"scale": 1.5}, [
		_at(&"boil_over", "enemy_cast", "nova", 7.0, [1.6, 0.2, 1.4], 2.0, &"fire", 11.0, 3, "circle", {"radius": 7.0})])
	rare.call(&"rare_marshal_orn", &"ashen_centurion", "Marshal Orn", "Commander of Nobody", {}, [
		_at(&"volley_order", "enemy_cast", "ground_aoe", 16.0, [0.9, 0.2, 0.6], 0.9, &"fire", 8.0, 3, "circle", {"radius": 2.0, "delay": 0.9, "duration": 0.0, "tick": 0.0, "repeat": 4})])
	rare.call(&"rare_ilvane", &"mirror_champion", "Ilvane Unmirrored", "Who Cast No One", {}, [
		_at(&"missing_step", "enemy_slash_2", "blink", 14.0, [0.3, 0.1, 0.2], 0.0, &"hollow", 5.0, 4, "none", {"distance": 12.0})])
	rare.call(&"rare_chorister", &"elder_wyrmlet", "The Chorister", "One Note, Held", {"scale": 1.8}, [
		_at(&"held_note", "howl", "beam", 14.0, [1.2, 2.0, 1.0], 0.35, &"storm", 10.0, 3, "line", {"duration": 2.0, "tick": 0.25})])

	# --- Placed by events and quests ---
	variant.call(&"toll_thief", &"hollow_brigand", "Toll Thief", {"ai": "flee", "speed": 6.4, "loot": &"hoard", "spawn_weight": 0}, {"health": 2.2, "xp": 2.0}, [])
	variant.call(&"wandering_duelist", &"reaver_bladedancer", "Wandering Duelist", {"biome": &"", "ai": "guard", "loot": &"rare", "spawn_weight": 0}, {"health": 1.15, "xp": 1.4}, [
		_at(&"salute", "parry", "melee_arc", 3.0, [1.2, 0.1, 0.7], 2.0, P, 8.0, 2, "glint", {"angle": 50})])
	variant.call(&"rift_remnant", &"drowned", "Rift Remnant", {"biome": &"", "ai": "swarm", "speed": 4.4, "spawn_weight": 0, "loot": &"spirit"}, {"health": 0.7, "xp": 0.7}, [])

	# --- Bosses ---
	var boss := func(id: StringName, name: String, title: String, biome: StringName, scale: float, rig: String, stats: Array, resist: Dictionary, phases: Array, attacks: Array) -> void:
		base.call(id, name, &"boss", biome, String(id), rig, stats, "boss", resist, &"boss", attacks)
		out[id].merge({"tier": "boss", "title": title, "scale": scale, "spawn_weight": 0, "phases": phases}, true)
	boss.call(&"hroda", "Hroda", "The Antlered Warden", &"gloamwood", 1.0, "boss", [1260, 15, 10, 170, 4.4, 420], {&"fire": -0.2, &"poison": 0.3}, [
		{"at": 1.0, "attacks": [&"antler_sweep", &"gore", &"root_line"], "line": "The wood was promised quiet."},
		{"at": 0.65, "attacks": [&"antler_sweep", &"gore", &"root_line", &"call_pack", &"rear_and_fall"], "line": "Then bury it with me."},
		{"at": 0.3, "attacks": [&"antler_sweep", &"gore_thrice", &"rear_and_fall", &"root_ring"], "line": ""}], [
		_at(&"antler_sweep", "boss_sweep", "melee_arc", 4.2, [0.9, 0.3, 0.9], 1.2, P, 2.6, 4, "none", {"angle": 180, "knockback": 5.0}),
		_at(&"gore", "boss_charge", "dash_strike", 14.0, [1.1, 0.6, 1.4], 1.7, P, 7.0, 3, "line", {"distance": 14.0, "width": 2.4, "knockback": 9.0}),
		_at(&"root_line", "boss_cast", "ground_aoe", 16.0, [1.0, 0.2, 0.8], 1.1, P, 6.0, 3, "circle", {"radius": 2.4, "delay": 0.8, "duration": 0.0, "tick": 0.0, "repeat": 2}),
		_at(&"call_pack", "boss_roar", "summon", 30.0, [1.4, 0.2, 0.8], 0.0, P, 34.0, 2, "none", {"unit": &"lean_wolf", "duration": 60.0, "count": 3}),
		_at(&"rear_and_fall", "boss_slam", "nova", 6.0, [1.3, 0.2, 1.5], 1.8, P, 9.0, 3, "circle", {"radius": 6.0, "poise": 60}),
		_at(&"gore_thrice", "boss_charge", "dash_strike", 14.0, [0.8, 0.5, 1.8], 1.3, P, 10.0, 4, "line", {"distance": 14.0, "width": 2.4, "repeat": 2, "knockback": 7.0}),
		_at(&"root_ring", "boss_cast", "ground_aoe", 20.0, [1.2, 0.2, 1.0], 0.3, &"poison", 14.0, 2, "circle", {"radius": 5.0, "delay": 1.0, "duration": 6.0, "tick": 0.5})])
	boss.call(&"sallow", "Mother Sallow", "Who Kept the Water", &"mirefen", 1.0, "boss", [1190, 14, 6, 140, 3.2, 480], {&"poison": 0.5, &"frost": 0.3, &"storm": -0.2}, [
		{"at": 1.0, "attacks": [&"ladle", &"drown_bolt", &"still_water"], "line": "Come in, come in. You're soaked."},
		{"at": 0.7, "attacks": [&"ladle", &"drown_bolt", &"still_water", &"children", &"sink"], "line": "Children. We have company."},
		{"at": 0.35, "attacks": [&"drown_bolt_fan", &"still_water", &"high_water", &"sink", &"ladle"], "line": "I only wanted them kept."}], [
		_at(&"ladle", "boss_sweep", "melee_arc", 3.8, [0.8, 0.3, 0.8], 1.2, P, 2.8, 3, "none", {"angle": 160}),
		_at(&"drown_bolt", "boss_cast", "projectile", 20.0, [0.8, 0.1, 0.5], 1.0, &"poison", 2.4, 4, "line", {"speed": 13.0, "count": 1, "spread": 0.0, "homing": 1.2, "explode_radius": 2.0}.merged(_st(&"poison", 1.0, 5.0, 0.1))),
		_at(&"still_water", "boss_cast", "ground_aoe", 18.0, [1.0, 0.2, 0.7], 0.3, &"poison", 8.0, 3, "circle", {"radius": 3.5, "delay": 1.0, "duration": 8.0, "tick": 0.5, "repeat": 1}),
		_at(&"children", "boss_roar", "summon", 30.0, [1.4, 0.2, 0.8], 0.0, P, 30.0, 2, "none", {"unit": &"drowned", "duration": 60.0, "count": 3}),
		_at(&"sink", "boss_special", "blink", 30.0, [0.8, 0.2, 0.4], 0.0, P, 14.0, 2, "none", {"distance": 14.0}),
		_at(&"drown_bolt_fan", "boss_volley", "projectile", 18.0, [1.0, 0.2, 0.8], 0.8, &"poison", 3.4, 4, "cone", {"speed": 13.0, "count": 5, "spread": 60.0}),
		_at(&"high_water", "boss_slam", "nova", 12.0, [2.2, 0.3, 1.6], 2.2, &"frost", 18.0, 3, "circle", {"radius": 12.0}.merged(_st(&"chill", 1.0, 5.0)))])
	boss.call(&"azhkarat", "Azhkarat", "The Buried Sun", &"saltbone", 1.0, "boss", [1390, 15, 18, 190, 3.6, 620], {&"fire": 0.6, &"frost": -0.2, &"poison": 0.5}, [
		{"at": 1.0, "attacks": [&"scour", &"sun_line", &"burrow"], "line": "Is it morning?"},
		{"at": 0.66, "attacks": [&"scour", &"sun_line", &"burrow", &"salt_flare", &"noon"], "line": "Then I will be morning."},
		{"at": 0.33, "attacks": [&"scour_twice", &"sun_cross", &"noon", &"salt_flare"], "line": ""}], [
		_at(&"scour", "boss_sweep", "melee_arc", 4.6, [0.85, 0.3, 0.8], 1.1, P, 2.4, 4, "none", {"angle": 200}),
		_at(&"sun_line", "boss_beam", "beam", 20.0, [1.3, 1.6, 1.0], 0.45, &"fire", 8.0, 3, "line", {"duration": 1.6, "tick": 0.2}),
		_at(&"burrow", "boss_leap", "leap", 18.0, [1.0, 0.8, 1.2], 1.8, P, 9.0, 3, "circle", {"distance": 18.0, "radius": 4.0, "knockback": 7.0}),
		_at(&"salt_flare", "boss_volley", "projectile", 18.0, [0.9, 0.2, 0.7], 0.7, &"fire", 5.0, 3, "cone", {"speed": 18.0, "count": 7, "spread": 80.0}),
		_at(&"noon", "boss_slam", "ground_aoe", 24.0, [1.4, 0.3, 1.2], 1.2, &"fire", 11.0, 3, "circle", {"radius": 3.0, "delay": 1.1, "duration": 0.0, "tick": 0.0, "repeat": 4}),
		_at(&"scour_twice", "boss_sweep", "melee_arc", 4.8, [0.7, 0.7, 1.0], 1.0, P, 3.0, 4, "none", {"angle": 240, "hits": 2}),
		_at(&"sun_cross", "boss_beam", "beam", 22.0, [1.5, 2.2, 1.4], 0.45, &"fire", 12.0, 3, "line", {"duration": 2.2, "tick": 0.2, "repeat": 1})])
	boss.call(&"jorund", "Jorund Pale-Iron", "The Wall That Walked Away", &"hoarpeaks", 1.0, "boss", [1340, 16, 24, 210, 3.8, 760], {&"frost": 0.6, &"fire": -0.15}, [
		{"at": 1.0, "attacks": [&"measured_cut", &"second_cut", &"late_cut", &"shield_walk"], "line": "Show me your guard."},
		{"at": 0.6, "attacks": [&"measured_cut", &"second_cut", &"late_cut", &"shield_walk", &"iron_winter"], "line": "Better. Again."},
		{"at": 0.25, "attacks": [&"measured_cut", &"second_cut", &"very_late_cut", &"leap_cut", &"iron_winter"], "line": "Good. Good."}], [
		_at(&"measured_cut", "boss_slash_1", "melee_arc", 3.6, [0.65, 0.15, 0.25], 1.0, P, 1.8, 4, "none", {"angle": 120}),
		_at(&"second_cut", "boss_slash_2", "melee_arc", 3.6, [0.45, 0.15, 0.4], 1.0, P, 2.4, 4, "none", {"angle": 120}),
		_at(&"late_cut", "boss_slash_3", "melee_arc", 4.0, [1.5, 0.15, 1.0], 1.8, &"frost", 5.0, 3, "glint", {"angle": 70, "poise": 50}.merged(_st(&"chill", 1.0, 5.0))),
		_at(&"shield_walk", "boss_charge", "dash_strike", 8.0, [0.8, 0.4, 0.9], 1.2, P, 7.0, 3, "line", {"distance": 8.0, "width": 2.2, "knockback": 8.0, "poise": 50}),
		_at(&"iron_winter", "boss_slam", "nova", 8.0, [1.4, 0.2, 1.2], 1.4, &"frost", 12.0, 3, "circle", {"radius": 8.0, "leave_ground": {"radius": 8.0, "duration": 5.0, "power": 0.2}}),
		_at(&"very_late_cut", "boss_slash_3", "melee_arc", 4.2, [2.0, 0.15, 1.2], 2.4, &"frost", 7.0, 3, "glint", {"angle": 80, "poise": 60}),
		_at(&"leap_cut", "boss_leap", "leap", 12.0, [0.7, 0.6, 1.0], 1.6, P, 6.0, 3, "circle", {"distance": 12.0, "radius": 3.2})])
	boss.call(&"vharn", "Vharn", "The Furnace Saint", &"cinderreach", 1.0, "boss", [1520, 16, 18, 230, 3.2, 900], {&"fire": 0.75, &"frost": -0.25}, [
		{"at": 1.0, "attacks": [&"censer", &"hymn", &"kneel"], "line": "All are welcome at the fire."},
		{"at": 0.7, "attacks": [&"censer", &"hymn", &"kneel", &"procession", &"tithe"], "line": "Closer. You cannot feel it from there."},
		{"at": 0.35, "attacks": [&"censer_wide", &"hymn_wide", &"kneel", &"tithe", &"open_door"], "line": "Closer."}], [
		_at(&"censer", "boss_sweep", "melee_arc", 4.8, [0.95, 0.35, 0.9], 1.2, &"fire", 2.8, 4, "none", {"angle": 200}.merged(_st(&"burn", 0.6, 4.0, 0.1))),
		_at(&"hymn", "boss_cast", "ground_aoe", 18.0, [1.1, 0.2, 0.8], 1.2, &"fire", 6.0, 3, "circle", {"radius": 3.0, "delay": 0.9, "duration": 0.0, "tick": 0.0, "repeat": 2}),
		_at(&"kneel", "boss_slam", "nova", 7.0, [1.5, 0.2, 1.5], 1.9, &"fire", 10.0, 3, "circle", {"radius": 7.0, "poise": 60}),
		_at(&"procession", "boss_roar", "summon", 30.0, [1.4, 0.2, 0.8], 0.0, P, 36.0, 2, "none", {"unit": &"ashen_soldier", "duration": 60.0, "count": 2}),
		_at(&"tithe", "boss_charge", "dash_strike", 12.0, [1.0, 0.5, 1.2], 1.6, &"fire", 8.0, 3, "line", {"distance": 12.0, "width": 2.6, "leave_ground": {"radius": 2.4, "duration": 5.0, "power": 0.4}}),
		_at(&"censer_wide", "boss_spin", "melee_arc", 5.4, [1.1, 1.0, 1.2], 0.8, &"fire", 4.0, 4, "circle", {"angle": 360, "hits": 3}),
		_at(&"hymn_wide", "boss_volley", "projectile", 20.0, [1.0, 0.3, 0.8], 0.7, &"fire", 5.0, 3, "cone", {"speed": 15.0, "count": 9, "spread": 120.0}),
		_at(&"open_door", "boss_special", "ground_aoe", 24.0, [1.6, 0.2, 1.2], 0.35, &"fire", 15.0, 3, "circle", {"radius": 6.0, "delay": 1.2, "duration": 8.0, "tick": 0.5})])
	boss.call(&"osmerath", "Osmerath", "The Unrung King", &"glasswild", 1.0, "boss", [1780, 17, 18, 250, 4.0, 1500], {&"hollow": 0.5, &"radiant": -0.2}, [
		{"at": 1.0, "attacks": [&"royal_cut", &"royal_return", &"decree", &"silence"], "line": "You were told to sleep."},
		{"at": 0.75, "attacks": [&"royal_cut", &"royal_return", &"decree", &"silence", &"court_rises", &"unmake"], "line": "I stopped it for you. All of you."},
		{"at": 0.45, "attacks": [&"royal_cut", &"fold", &"decree_storm", &"unmake", &"silence"], "line": "Listen. Listen to how quiet it is."},
		{"at": 0.15, "attacks": [&"royal_flurry", &"fold", &"last_toll"], "line": "Please."}], [
		_at(&"royal_cut", "boss_slash_1", "melee_arc", 4.0, [0.7, 0.15, 0.25], 1.0, P, 2.0, 4, "none", {"angle": 130}),
		_at(&"royal_return", "boss_slash_2", "melee_arc", 4.0, [0.5, 0.15, 0.6], 1.1, &"hollow", 2.6, 4, "none", {"angle": 130}),
		_at(&"decree", "boss_cast", "projectile", 22.0, [0.9, 0.2, 0.7], 0.8, &"hollow", 4.5, 3, "line", {"speed": 16.0, "count": 3, "spread": 24.0, "pierce": 2}),
		_at(&"silence", "boss_slam", "nova", 9.0, [1.5, 0.2, 1.3], 1.6, &"hollow", 11.0, 3, "circle", {"radius": 9.0}),
		_at(&"court_rises", "boss_roar", "summon", 30.0, [1.4, 0.2, 0.8], 0.0, P, 40.0, 2, "none", {"unit": &"cracked_knight", "duration": 60.0, "count": 2}),
		_at(&"unmake", "boss_beam", "beam", 22.0, [1.4, 1.8, 1.2], 0.4, &"hollow", 10.0, 3, "line", {"duration": 1.8, "tick": 0.2}),
		_at(&"fold", "boss_special", "blink", 24.0, [0.4, 0.1, 0.2], 0.0, &"hollow", 6.0, 3, "none", {"distance": 18.0}),
		_at(&"decree_storm", "boss_volley", "projectile", 24.0, [1.2, 0.3, 0.9], 0.7, &"hollow", 7.0, 3, "circle", {"speed": 12.0, "count": 16, "spread": 360.0}),
		_at(&"royal_flurry", "boss_slash_3", "melee_arc", 4.2, [0.6, 0.9, 1.4], 0.7, P, 3.0, 4, "none", {"angle": 140, "hits": 4}),
		_at(&"last_toll", "boss_special", "nova", 14.0, [2.4, 0.3, 2.0], 2.4, &"radiant", 14.0, 3, "circle", {"radius": 14.0})])

	# --- Companions: attack power is a share of the owner's weapon damage ---
	var unit := func(id: StringName, name: String, model: String, rig: String, scale: float, health: float, speed: float, ai: String, attacks: Array) -> void:
		base.call(id, name, &"companion", &"", model, rig, [health, 1.0, 10, 40, speed, 0], ai, {}, &"", attacks)
		out[id].merge({"companion": true, "stationary": ai == "post", "scale": scale, "spawn_weight": 0}, true)
	unit.call(&"grey_hawk", "Grey Hawk", "hawk", "creature", 1.0, 0.4, 11.0, "companion", [_at(&"stoop", "attack_1", "melee_arc", 2.0, [0.3, 0.1, 0.4], 0.35, P, 1.5, 1, "none", {"angle": 90}.merged(_st(&"bleed", 0.25, 4.0, 0.1)))])
	unit.call(&"spark_post", "Spark Post", "spark_post", "post", 1.0, 0.35, 0.0, "post", [_at(&"spark", "attack_1", "chain", 11.0, [0.2, 0.1, 0.2], 0.36, &"storm", 1.1, 1, "none", {"chains": 1}.merged(_st(&"shock", 0.15, 4.0)))])
	unit.call(&"mending_post", "Mending Post", "mending_post", "post", 1.0, 0.35, 0.0, "post", [_at(&"mend", "attack_1", "heal", 7.0, [0.1, 0.1, 0.1], 0.0, &"storm", 1.5, 1, "none", {"amount": 0.02, "radius": 7.0})])
	unit.call(&"old_antler", "Old Antler", "old_antler", "quadruped", 1.15, 0.9, 7.0, "companion", [
		_at(&"toss", "attack_1", "melee_arc", 2.8, [0.5, 0.2, 0.6], 0.85, P, 1.6, 3, "none", {"angle": 120, "poise": 20}),
		_at(&"run_down", "attack_2", "dash_strike", 9.0, [0.6, 0.4, 0.8], 1.2, &"storm", 6.0, 2, "none", {"distance": 8.0, "width": 1.8, "poise": 35})])
	unit.call(&"traveller", "Lost Traveller", "human", "humanoid", 1.0, 0.8, 3.2, "companion", [])
	unit.call(&"caravan_guard", "Caravan Guard", "human", "humanoid", 1.0, 1.0, 4.0, "companion", [_at(&"guard_cut", "enemy_slash_1", "melee_arc", 2.2, [0.5, 0.15, 0.5], 0.4, P, 2.0, 1, "none", {"angle": 90})])
	return out
