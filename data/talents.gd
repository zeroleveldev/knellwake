extends RefCounted
## 7 trees, 3 paths of 9 nodes. ALL[class][talent id] -> talent. PATHS[class] names the three paths.
## Descriptions are written with {i} (effect i as a percentage) or {i#} (as a number) and filled in here, so text and numbers agree.
const Freeze := preload("res://data/freeze.gd")
const GATES := [0, 2, 5, 8, 12, 16] ## points needed in the path, by row
const PATHS := {
	&"vanguard": [["The Weight", "Slow, heavy, final. Stagger them and hit what cannot move."], ["The Red Tide", "Bleed them and bleed yourself. The closer to empty, the louder you are."], ["The Iron Wall", "Let them come. Every blow you stop is one you give back."]],
	&"duskblade": [["Open Veins", "Critical wounds that bleed, then one pull on every thread."], ["Slow Water", "Poison, patience, and a room that dies in order."], ["Footfall", "Never there when the blow lands, always there after."]],
	&"emberwright": [["Cinder", "Set it alight, and keep it alight."], ["Rime", "Slow, stop, shatter."], ["Tempest", "Quick words, loud answers."]],
	&"oathkeeper": [["Bastion", "A shield that hits harder than the hammer."], ["Dawnlight", "Mark them, judge them, light the field."], ["Mercy", "Healing that has nowhere left to go becomes armour, then a weapon."]],
	&"strider": [["Longsight", "One arrow, far away, correctly placed."], ["Snarework", "The ground does the killing. You choose the ground."], ["Kinship", "Move constantly. You are never hunting alone."]],
	&"stormcaller": [["Skywrath", "Lightning that will not stop at one."], ["Post and Marrow", "Plant a grove of posts and make them come to you."], ["Old Beasts", "Stone underfoot and antlers beside you."]],
	&"spellreaver": [["Four Words", "Every element on one edge."], ["Foldwalk", "Cross the fight until there is nobody left to cross."], ["Overflow", "Fill up, burst, fill up again."]],
}
static var ALL: Dictionary = Freeze.deep(_build())


static func _s(stat: StringName, value: float, op := "inc") -> Dictionary:
	return {"type": "stat", "stat": stat, "op": op, "value": value}

static func _a(ability: StringName, key: String, op: String, value: Variant) -> Dictionary:
	return {"type": "ability", "ability": ability, "key": key, "op": op, "value": value}

static func _f(flag: StringName, value: float) -> Dictionary:
	return {"type": "flag", "flag": flag, "value": value}

static func _status(id: StringName, chance: float, duration: float, potency := 0.0) -> Dictionary:
	return {"id": id, "chance": chance, "duration": duration, "potency": potency}

static func _fill(desc: String, effects: Array, ranks: int) -> String:
	for i in effects.size():
		var v: Variant = effects[i].value
		if not (v is float or v is int):
			continue
		var shown := absf(1.0 - float(v)) if effects[i].get("op", "") == "mul" else absf(float(v))
		desc = desc.replace("{%d#}" % i, String.num(shown, 2).trim_suffix(".0")).replace("{%d}" % i, "%s%%" % String.num(shown * 100.0, 2).trim_suffix(".0"))
	return desc + (" Per rank." if ranks > 1 else "")


static func _build() -> Dictionary:
	var out := {}
	for c: StringName in PATHS:
		out[c] = {}
	var cur := {"cls": &"", "path": 0}
	var n := func(id: StringName, name: String, row: int, col: int, ranks: int, requires: Array, effects: Array, desc: String) -> void:
		out[cur.cls][id] = {"id": id, "name": name, "desc": _fill(desc, effects, ranks), "path": cur.path, "row": row, "col": col,
			"max_rank": ranks, "requires": requires, "points_in_path": GATES[row], "effects": effects}

	cur.cls = &"vanguard"; cur.path = 0
	n.call(&"v_heft", "Heft", 0, 0, 3, [], [_s(&"melee_damage", 0.05), _s(&"poise", 0.06)], "{0} more weight behind melee damage, and {1} more poise.")
	n.call(&"v_weight", "Dead Weight", 0, 2, 3, [], [_a(&"sundering_blow", "angle", "add", 20), _s(&"poise_damage", 0.08)], "Sundering Blow sweeps {0#} degrees wider. You stagger {1} harder.")
	n.call(&"v_shoulder", "Shouldering Through", 1, 0, 2, [], [_a(&"iron_rush", "status", "set", _status(&"stun", 1.0, 0.8)), _a(&"iron_rush", "status.duration", "add", 0.4), _a(&"iron_rush", "width", "add", 0.4)],
		"Iron Rush stuns what it hits, {1#} s longer and {2#} m wider.")
	n.call(&"v_keystone", "Crack the Keystone", 1, 2, 2, [], [_f(&"stagger_damage", 0.2)], "Staggered, stunned or frozen enemies take {0} more damage from you.")
	n.call(&"v_second_fall", "Second Fall", 2, 1, 2, [&"v_weight"], [_a(&"sundering_blow", "repeat", "add", 1), _a(&"sundering_blow", "power", "mul", 0.9)], "Sundering Blow falls {0#} more time. Each fall is {1} lighter.")
	n.call(&"v_rooted", "Rooted", 3, 0, 2, [], [_f(&"unstoppable", 1), _s(&"physical_resist", 0.03, "flat"), _s(&"melee_damage", 0.08)], "Nothing staggers you while you attack. {1} physical resistance, {2} more melee damage.")
	n.call(&"v_long_fault", "The Long Fault", 3, 2, 2, [], [_a(&"faultline", "count", "add", 1), _a(&"faultline", "spread", "add", 16.0), _a(&"faultline", "power", "mul", 1.04)], "Faultline splits into {0#} more crack, and every crack hits {2} harder.")
	n.call(&"v_gravity", "Grave Weather", 4, 1, 2, [], [_a(&"gravefall", "leave_ground", "set", {"radius": 4.5, "duration": 4.0, "power": 0.5}), _a(&"gravefall", "cooldown", "mul", 0.78), _a(&"gravefall", "radius", "add", 0.6)],
		"Gravefall leaves the ground shaking for 4 s, returns {1} sooner and reaches {2#} m wider.")
	n.call(&"v_bell_fall", "The Fall of the Bell", 5, 1, 1, [&"v_gravity"], [_f(&"heavy_shockwave", 2.3), _f(&"stagger_damage", 0.3), _a(&"last_verdict", "status", "set", _status(&"stun", 1.0, 1.6))],
		"Every heavy attack sends a wave along the ground for {0} of weapon damage. Helpless enemies take {1} more. Last Verdict stuns what survives it.")
	cur.path = 1
	n.call(&"v_red_hands", "Red Hands", 0, 0, 3, [], [_s(&"attack_speed", 0.03), _s(&"resource_gain", 0.06)], "{0} attack speed. {1} more Fury from every source.")
	n.call(&"v_open_cut", "Open Cut", 0, 2, 3, [], [_f(&"crit_bleed", 0.05), _s(&"crit_chance", 0.015, "flat")], "Critical hits open a wound for {0} of weapon damage a second. {1} critical chance.")
	n.call(&"v_grinding", "Grinding Wheel", 1, 0, 2, [], [_a(&"reaping_wheel", "hits", "add", 1), _a(&"reaping_wheel", "cost", "mul", 0.9)], "Reaping Wheel turns {0#} more time and costs {1} less.")
	n.call(&"v_appetite", "Appetite", 1, 2, 2, [], [_f(&"spend_heal", 0.003)], "Every 10 Fury you spend heals {0} of your health.")
	n.call(&"v_fever", "Fever", 2, 1, 2, [&"v_red_hands"], [_f(&"resource_damage", 0.06)], "You deal up to {0} more damage the fuller your Fury.")
	n.call(&"v_collect", "What Is Owed", 3, 0, 2, [], [_a(&"reaping_wheel", "status", "set", _status(&"bleed", 0.5, 5.0, 0.03)), _a(&"reaping_wheel", "status.chance", "add", 0.15), _f(&"low_health_damage", 0.05)],
		"Reaping Wheel opens wounds. Below half health you deal {2} more damage.")
	n.call(&"v_drink", "Drink Deeper", 3, 2, 2, [], [_a(&"drink_deep", "bonus_vs", "set", {"status": &"bleed", "more": 0.25}), _a(&"drink_deep", "heal_on_hit", "add", 0.03), _a(&"drink_deep", "cooldown", "mul", 0.88)],
		"Drink Deep hits bleeding enemies 25% harder, heals {1} more of your health and returns {2} sooner.")
	n.call(&"v_no_quarter", "No Quarter", 4, 1, 2, [], [_f(&"execute", 0.1), _a(&"last_verdict", "cooldown", "mul", 0.86)], "Enemies below 30% health take {0} more damage. Last Verdict returns {1} sooner.")
	n.call(&"v_red_gate", "The Red Gate", 5, 1, 1, [&"v_no_quarter"], [_f(&"blood_price", 0.03), _f(&"low_health_damage", 0.1), _s(&"life_steal", 0.004, "flat")],
		"Without enough Fury you may pay in blood, {0} of your health for each 10 missing. Below half health you deal {1} more damage. {2} of damage returns as life.")
	cur.path = 2
	n.call(&"v_plate", "Plate Over Plate", 0, 0, 3, [], [_s(&"armor", 0.06), _s(&"max_health", 0.03)], "{0} more armour and {1} more health.")
	n.call(&"v_brace", "Brace", 0, 2, 3, [], [_f(&"guard_counter", 0.18), _s(&"block_power", 0.03, "flat")], "Your first hit after a block deals {0} more damage. Blocks stop {1} more.")
	n.call(&"v_teeth", "Teeth in the Wall", 1, 0, 2, [], [_f(&"block_reflect", 0.4)], "Attackers you block take {0} of your weapon damage.")
	n.call(&"v_iron_voice", "Iron Voice", 1, 2, 2, [], [_a(&"iron_bellow", "duration", "add", 2.0), _a(&"iron_bellow", "cooldown", "mul", 0.9), _a(&"iron_bellow", "flags.block_reflect", "add", 0.4)],
		"Iron Bellow lasts {0#} s longer, returns {1} sooner, and adds {2} weapon damage to what blockers return.")
	n.call(&"v_read", "Read the Blow", 2, 1, 2, [&"v_brace"], [_f(&"parry_window", 0.04), _f(&"parry_burst", 0.8)], "You have {0#} s longer to parry. A parry bursts for {1} of weapon damage around you.")
	n.call(&"v_ram", "The Ram", 3, 0, 2, [], [_a(&"iron_rush", "charges", "set", 2), _a(&"iron_rush", "power", "mul", 1.25), _a(&"iron_rush", "cooldown", "mul", 0.9)], "Iron Rush holds two charges, hits {1} harder and returns {2} sooner.")
	n.call(&"v_answer", "Measured Answer", 3, 2, 2, [], [_f(&"hurt_nova", 0.25)], "Taking a wound throws {0} of weapon damage at everything close.")
	n.call(&"v_last_wall", "The Last Wall", 4, 1, 2, [], [_f(&"cheat_death", 0.15), _s(&"max_health", 0.03)], "Once every two minutes, a killing blow leaves you standing with {0} health. {1} more health.")
	n.call(&"v_unbroken", "The Unbroken", 5, 1, 1, [&"v_last_wall"], [_f(&"block_reflect", 0.8), _a(&"sundering_blow", "self_buff", "set", {"duration": 6.0, "mods": [{"stat": &"physical_resist", "op": "flat", "value": 0.12}, {"stat": &"melee_damage", "op": "inc", "value": 0.25}]}), _f(&"guard_counter", 0.3)],
		"Blocked attackers take a further {0} of weapon damage, and the hit that follows deals {2} more. Sundering Blow leaves you hardened and angry for 6 s.")

	cur.cls = &"duskblade"; cur.path = 0
	n.call(&"d_keen", "Keen", 0, 0, 3, [], [_s(&"crit_chance", 0.02, "flat"), _s(&"crit_damage", 0.05, "flat")], "{0} critical chance and {1} critical damage.")
	n.call(&"d_deeper", "Deeper", 0, 2, 3, [], [_a(&"twin_fang", "status.potency", "add", 0.03), _a(&"twin_fang", "status.chance", "add", 0.08)], "Twin Fang's wounds bleed {0} more of the hit each second and open {1} more often.")
	n.call(&"d_red_work", "Red Work", 1, 0, 2, [], [_f(&"crit_bleed", 0.06)], "Every critical hit opens a wound for {0} of weapon damage a second.")
	n.call(&"d_tempo", "Tempo", 1, 2, 2, [], [_f(&"kill_frenzy", 0.03), _s(&"attack_speed", 0.03)], "Kills, and criticals on strong enemies, grant {0} stacking speed. {1} attack speed always.")
	n.call(&"d_barbs", "Barbed Scatter", 2, 1, 2, [&"d_deeper"], [_a(&"scatter_thorns", "status", "set", _status(&"bleed", 0.6, 5.0, 0.12)), _a(&"scatter_thorns", "count", "add", 1)], "Scatter of Thorns makes enemies bleed and throws {1#} more knife.")
	n.call(&"d_unpick", "Unpicking", 3, 0, 2, [], [_a(&"unstitch", "bonus_vs.more", "add", 0.3), _a(&"unstitch", "cooldown", "mul", 0.86)], "Unstitch gains {0} more against the wounded and returns {1} sooner.")
	n.call(&"d_third", "Third Fang", 3, 2, 2, [], [_a(&"twin_fang", "hits", "add", 1), _a(&"twin_fang", "power", "mul", 0.84)], "Twin Fang cuts {0#} more time, each cut {1} lighter.")
	n.call(&"d_confluence", "Where Rivers Meet", 4, 1, 2, [], [_f(&"execute", 0.12), _f(&"status_spread", 3.0)], "Enemies near death take {0} more damage. Their wounds pass to others within {1#} m when they fall.")
	n.call(&"d_every_vein", "Every Vein a Door", 5, 1, 1, [&"d_confluence"], [_a(&"unstitch", "repeat", "add", 1), _a(&"unstitch", "on_kill_reset", "set", true), _f(&"crit_bleed", 0.08), _a(&"unstitch", "power", "mul", 0.8)],
		"Unstitch pulls twice, and a kill readies it at once. Critical wounds bleed {2} more.")
	cur.path = 1
	n.call(&"d_brew", "Patient Brew", 0, 0, 3, [], [_s(&"poison_damage", 0.06), _s(&"status_duration", 0.06), _s(&"melee_damage", 0.03)], "{0} more poison damage, {2} more melee damage. Your afflictions last {1} longer.")
	n.call(&"d_coat", "Coated Edge", 0, 2, 3, [], [_f(&"basic_poison", 0.16)], "Basic attacks have a {0} chance to poison.")
	n.call(&"d_cup", "The Deep Cup", 1, 0, 2, [], [_a(&"widows_kiss", "duration", "add", 3.0), _a(&"widows_kiss", "cooldown", "mul", 0.9), _a(&"widows_kiss", "flags.light_projectile", "add", 0.2)], "Widow's Kiss lasts {0#} s longer, returns {1} sooner, and your cuts throw venom for {2} of weapon damage.")
	n.call(&"d_rot", "Rot", 1, 2, 2, [], [_s(&"status_power", 0.1)], "Your bleeding, burning and poison hurt {0} more.")
	n.call(&"d_choke", "Choking Veil", 2, 1, 2, [&"d_cup"], [_a(&"ash_veil", "status", "set", _status(&"poison", 1.0, 6.0, 0.5)), _a(&"ash_veil", "radius", "add", 0.6), _a(&"ash_veil", "cooldown", "mul", 0.88)], "Ash Veil is poison all the way through, {1#} m wider, and returns {2} sooner.")
	n.call(&"d_ditch", "Ditchwater Steps", 3, 0, 2, [], [_a(&"pale_dance", "leave_ground", "set", {"radius": 2.5, "duration": 4.0, "power": 0.4}), _a(&"pale_dance", "cooldown", "mul", 0.88)], "Pale Dance leaves a foul wake for 4 s and returns {1} sooner.")
	n.call(&"d_blister", "Burst the Blister", 3, 2, 2, [], [_a(&"unstitch", "bonus_vs.status", "set", &"poison"), _a(&"unstitch", "consume_status", "set", &"poison"), _a(&"unstitch", "bonus_vs.more", "add", 0.45)], "Unstitch feeds on poison instead of wounds, for {2} more.")
	n.call(&"d_plague", "Pass It On", 4, 1, 2, [], [_f(&"status_spread", 3.5), _f(&"kill_explode", 0.5)], "The dead burst for {1} of weapon damage, and their afflictions jump {0#} m.")
	n.call(&"d_well", "The Poisoned Well", 5, 1, 1, [&"d_plague"], [_f(&"basic_poison", 0.4), _f(&"status_damage", 0.06), _s(&"status_power", 0.2)],
		"Every blade you own is already wet: {0} more chance to poison, {2} stronger afflictions, and {1} more damage for each different one on the target.")
	cur.path = 2
	n.call(&"d_light", "Light on It", 0, 0, 3, [], [_s(&"move_speed", 0.02), _s(&"dodge_cost", -0.06), _s(&"melee_damage", 0.02)], "{0} faster, dodges {1} cheaper, {2} more melee damage.")
	n.call(&"d_behind", "From Behind", 0, 2, 3, [], [_f(&"backstab", 0.1)], "Hits from behind deal {0} more damage.")
	n.call(&"d_slip", "Slip", 1, 0, 2, [], [_f(&"evade_crit", 0.3)], "Dodge a blow and your next hit is a critical for {0} more.")
	n.call(&"d_stones", "Stepping Stones", 1, 2, 2, [], [_a(&"shadowstep", "cooldown", "mul", 0.84), _a(&"shadowstep", "distance", "add", 1.0)], "Shadowstep returns {0} sooner and goes {1#} m further.")
	n.call(&"d_second_shadow", "Second Shadow", 2, 1, 1, [&"d_stones"], [_a(&"shadowstep", "charges", "set", 2), _a(&"shadowstep", "self_buff.duration", "add", 1.5)], "Shadowstep holds two charges, and its edge lasts {1#} s longer.")
	n.call(&"d_where", "Where You Were", 3, 0, 2, [&"d_second_shadow"], [_a(&"shadowstep", "leave_ground", "set", {"radius": 3.0, "duration": 3.0, "power": 0.5}), _a(&"shadowstep", "leave_ground.power", "add", 0.25)], "Shadowstep leaves a shade that cuts all who crowd it for 3 s, harder with each rank.")
	n.call(&"d_breath", "Between Breaths", 3, 2, 2, [], [_f(&"evade_cooldown", 1.0), _f(&"backstab", 0.04)], "Dodging a blow takes {0#} s off every cooldown. {1} more damage from behind.")
	n.call(&"d_long_dance", "The Long Dance", 4, 1, 2, [], [_a(&"pale_dance", "repeat", "add", 1), _a(&"pale_dance", "cooldown", "mul", 0.88)], "Pale Dance makes {0#} more pass and returns {1} sooner.")
	n.call(&"d_nobody", "Nobody There", 5, 1, 1, [&"d_long_dance"], [_f(&"dodge_blink", 1), _f(&"evade_crit", 0.5), _f(&"backstab", 0.12)],
		"Your dodge is a short step through the dark, out the other side of whatever you dodged. The hit after it deals {1} more, and {2} more from behind.")

	cur.cls = &"emberwright"; cur.path = 0
	n.call(&"e_kindle", "Kindling", 0, 0, 3, [], [_s(&"fire_damage", 0.05)], "{0} more fire damage.")
	n.call(&"e_catch", "It Catches", 0, 2, 3, [], [_a(&"ember_lance", "status.chance", "add", 0.18), _a(&"ember_lance", "status.duration", "add", 0.7)], "Ember Lance burns {0} more often and {1#} s longer.")
	n.call(&"e_split", "Split Grain", 1, 0, 2, [], [_a(&"ember_lance", "explode_radius", "add", 1.2)], "Ember Lance bursts on impact, {0#} m wide.")
	n.call(&"e_warm", "Warm Hands", 1, 2, 2, [], [_s(&"resource_regen", 0.08), _f(&"spend_heal", 0.003)], "{0} faster mana. Every 10 mana spent heals {1}.")
	n.call(&"e_crater", "Crater", 2, 1, 2, [], [_a(&"falling_cinder", "leave_ground", "set", {"radius": 3.5, "duration": 5.0, "power": 0.25}), _a(&"falling_cinder", "leave_ground.power", "add", 0.15)], "Falling Cinder leaves the ground burning for 5 s, hotter with each rank.")
	n.call(&"e_tinder", "Dry Tinder", 3, 0, 2, [&"e_crater"], [_a(&"falling_cinder", "bonus_vs", "set", {"status": &"burn", "more": 0.15}), _a(&"falling_cinder", "bonus_vs.more", "add", 0.12), _a(&"falling_cinder", "cooldown", "mul", 0.9)],
		"Falling Cinder hits burning enemies harder ({1} a rank, on top of 15%) and returns {2} sooner.")
	n.call(&"e_burning_step", "Burning Step", 3, 2, 2, [], [_a(&"stepping_flame", "leave_ground", "set", {"radius": 3.0, "duration": 4.0, "power": 0.5}), _a(&"stepping_flame", "cooldown", "mul", 0.86)], "Stepping Flame leaves a fire where you land and returns {1} sooner.")
	n.call(&"e_wide_door", "The Wide Door", 4, 1, 2, [], [_a(&"kiln_opens", "radius", "add", 0.8), _a(&"kiln_opens", "duration", "add", 1.5), _f(&"kill_explode", 0.4)], "The Kiln Opens {0#} m wider for {1#} s longer. Enemies you kill burst for {2} of weapon damage.")
	n.call(&"e_heart", "Heart of the Kiln", 5, 1, 1, [&"e_wide_door"], [_a(&"ember_lance", "count", "add", 2), _a(&"ember_lance", "spread", "set", 12.0), _a(&"ember_lance", "power", "mul", 0.52), _a(&"ember_lance", "move_while_casting", "set", true)],
		"Ember Lance becomes three splinters, each about half as strong, and you may walk while you throw them.")
	cur.path = 1
	n.call(&"e_cold", "Cold Reading", 0, 0, 3, [], [_s(&"frost_damage", 0.05), _s(&"status_duration", 0.05)], "{0} more frost damage. Afflictions last {1} longer.")
	n.call(&"e_wide_ring", "Wider Ring", 0, 2, 3, [], [_a(&"frost_ring", "radius", "add", 0.5), _a(&"frost_ring", "cooldown", "mul", 0.93)], "Frost Ring reaches {0#} m further and returns {1} sooner.")
	n.call(&"e_skin", "Hoar Skin", 1, 0, 2, [], [_s(&"armor", 0.15), _s(&"max_health", 0.04)], "{0} more armour, {1} more health.")
	n.call(&"e_touch", "Cold Hands", 1, 2, 2, [], [_f(&"basic_chill", 0.25)], "Staff attacks have a {0} chance to chill.")
	n.call(&"e_shatter", "Shatter", 2, 1, 2, [], [_f(&"freeze_shatter", 1.4)], "The first hit on a frozen enemy breaks it for {0} of weapon damage to all nearby.")
	n.call(&"e_thick_glass", "Thicker Glass", 3, 0, 2, [], [_f(&"resource_shield", 0.08), _a(&"glass_ward", "duration", "add", 1.5), _a(&"glass_ward", "cooldown", "mul", 0.88)], "Your mana always absorbs {0} of damage. Glass Ward lasts {1#} s longer and returns {2} sooner.")
	n.call(&"e_long_thread", "The Long Thread", 3, 2, 2, [], [_a(&"winters_thread", "move_while_casting", "set", true), _a(&"winters_thread", "duration", "add", 0.6), _a(&"winters_thread", "cooldown", "mul", 0.86)], "You may walk while holding Winter's Thread. It lasts {1#} s longer and returns {2} sooner.")
	n.call(&"e_black_ice", "Black Ice", 4, 1, 2, [&"e_shatter"], [_a(&"frost_ring", "leave_ground", "set", {"radius": 5.0, "duration": 4.0, "power": 0.3}), _a(&"frost_ring", "leave_ground.power", "add", 0.1), _a(&"frost_ring", "power", "mul", 1.12)], "Frost Ring leaves black ice for 4 s and hits {2} harder.")
	n.call(&"e_long_winter", "The Long Winter", 5, 1, 1, [&"e_black_ice"], [_a(&"falling_cinder", "damage_type", "set", &"frost"), _a(&"falling_cinder", "status", "set", _status(&"freeze", 1.0, 1.6)), _f(&"freeze_shatter", 1.2), _f(&"stagger_damage", 0.15)],
		"Falling Cinder falls frozen. It does frost damage and freezes all it lands on. Shatter strikes for {2} more, and the helpless take {3} more damage.")
	cur.path = 2
	n.call(&"e_static", "Static", 0, 0, 3, [], [_s(&"storm_damage", 0.04), _s(&"crit_chance", 0.015, "flat")], "{0} more storm damage and {1} critical chance.")
	n.call(&"e_quick", "Quick Tongue", 0, 2, 3, [], [_s(&"cast_speed", 0.04), _a(&"stepping_flame", "cooldown", "mul", 0.95)], "{0} faster casting. Stepping Flame returns {1} sooner.")
	n.call(&"e_prickle", "Prickle", 1, 0, 2, [], [_f(&"basic_shock", 0.2)], "Staff attacks have a {0} chance to shock.")
	n.call(&"e_spark", "Loose Sparks", 1, 2, 2, [], [_f(&"light_projectile", 0.2)], "Light attacks throw an extra piercing spark for {0} of weapon damage.")
	n.call(&"e_fork", "Another Fork", 2, 1, 2, [], [_a(&"forked_word", "chains", "add", 1), _a(&"forked_word", "power", "mul", 1.06)], "Forked Word is heard by {0#} more, and hits {1} harder.")
	n.call(&"e_arc", "Arc", 3, 0, 2, [], [_f(&"shock_chain", 0.15)], "Hits on shocked enemies arc onward for {0} of the damage.")
	n.call(&"e_returned", "Returned to Sender", 3, 2, 2, [&"e_fork"], [_a(&"forked_word", "refund_on_crit", "add", 0.4), _a(&"forked_word", "cooldown", "mul", 0.85)], "A critical Forked Word returns {0} of its cost. It is ready {1} sooner.")
	n.call(&"e_echo", "Echo", 4, 1, 2, [], [_f(&"ability_echo", 0.1)], "Damaging abilities have a {0} chance to sound again at half strength.")
	n.call(&"e_eye", "Eye of the Weather", 5, 1, 1, [&"e_echo"], [_a(&"ember_lance", "damage_type", "set", &"storm"), _a(&"ember_lance", "status.id", "set", &"shock"), _a(&"ember_lance", "cast_time", "set", 0.0), _f(&"basic_cooldown", 0.12), _f(&"ability_echo", 0.06)],
		"Ember Lance becomes instant lightning that shocks. Basic hits take {3#} s off every cooldown, and {4} more abilities echo.")

	cur.cls = &"oathkeeper"; cur.path = 0
	n.call(&"o_plate", "Temple Plate", 0, 0, 3, [], [_s(&"armor", 0.05), _s(&"block_power", 0.02, "flat"), _s(&"melee_damage", 0.02)], "{0} more armour, {1} stronger blocks, {2} more melee damage.")
	n.call(&"o_answer", "Called to Answer", 0, 2, 3, [], [_f(&"guard_counter", 0.18)], "Your first hit after a block deals {0} more damage.")
	n.call(&"o_mirror", "Polished Boss", 1, 0, 2, [], [_f(&"block_reflect", 0.4)], "Attackers you block take {0} of your weapon damage.")
	n.call(&"o_timing", "The Half Beat", 1, 2, 2, [], [_f(&"parry_window", 0.04), _a(&"tolling_strike", "cooldown", "mul", 0.9)], "{0#} s longer to parry. Tolling Strike returns {1} sooner.")
	n.call(&"o_bell_shield", "Bell Shield", 2, 1, 2, [&"o_timing"], [_f(&"parry_burst", 1.0)], "A parry rings for {0} of weapon damage around you.")
	n.call(&"o_double_step", "Second Step", 3, 0, 2, [], [_a(&"bulwark_step", "charges", "set", 2), _a(&"bulwark_step", "power", "mul", 1.25), _a(&"bulwark_step", "status.duration", "add", 0.2)], "Bulwark Step holds two charges, hits {1} harder and stuns {2#} s longer.")
	n.call(&"o_long_thorn", "Long Thorns", 3, 2, 2, [], [_a(&"oath_of_thorns", "duration", "add", 2.0), _a(&"oath_of_thorns", "cooldown", "mul", 0.88), _a(&"oath_of_thorns", "flags.parry_burst", "add", 0.5)], "Oath of Thorns lasts {0#} s longer, returns {1} sooner and adds {2} to parry bursts.")
	n.call(&"o_gavel", "Gavel", 4, 1, 2, [], [_a(&"tolling_strike", "bonus_vs", "set", {"status": &"stun", "more": 0.2}), _a(&"tolling_strike", "bonus_vs.more", "add", 0.15), _a(&"tolling_strike", "poise", "add", 15), _f(&"stagger_damage", 0.1)],
		"Tolling Strike punishes the stunned ({1} a rank, on top of 20%) and staggers harder. Helpless enemies take {3} more from everything.")
	n.call(&"o_gate", "The Gate That Stood", 5, 1, 1, [&"o_gavel"], [_f(&"hurt_nova", 0.5), _f(&"unstoppable", 1), _f(&"block_reflect", 0.6), _s(&"physical_resist", 0.06, "flat")],
		"Wounds and blocked blows alike answer for {0} and {2} of weapon damage. Nothing staggers you while you act, and you take {3} less physical damage.")
	cur.path = 1
	n.call(&"o_dawn", "First Light", 0, 0, 3, [], [_s(&"radiant_damage", 0.07)], "{0} more radiant damage.")
	n.call(&"o_long_toll", "Long Toll", 0, 2, 3, [], [_a(&"tolling_strike", "angle", "add", 20), _a(&"tolling_strike", "range", "add", 0.3), _a(&"tolling_strike", "cost", "mul", 0.94)], "Tolling Strike sweeps {0#} degrees wider, {1#} m further, for {2} less Vow.")
	n.call(&"o_ground", "Wider Claim", 1, 0, 2, [], [_a(&"hallowed_ground", "power", "mul", 1.15), _a(&"hallowed_ground", "duration", "add", 1.0)], "Hallowed Ground burns {0} hotter for {1#} s longer.")
	n.call(&"o_named", "Named", 1, 2, 2, [], [_a(&"tolling_strike", "status", "set", _status(&"mark", 0.3, 6.0)), _a(&"tolling_strike", "status.chance", "add", 0.25)], "Tolling Strike may mark its targets ({1} a rank, on top of 30%).")
	n.call(&"o_procession", "Procession", 2, 1, 2, [&"o_named"], [_a(&"cast_oath", "chains", "add", 1), _a(&"cast_oath", "power", "mul", 1.12), _a(&"cast_oath", "cooldown", "mul", 0.9)], "Cast Oath passes to {0#} more, {1} harder, {2} sooner.")
	n.call(&"o_sentence", "Sentence", 3, 0, 2, [], [_a(&"judgement", "bonus_vs.more", "add", 0.2), _a(&"judgement", "cooldown", "mul", 0.88)], "Judgement deals {0} more to the marked and returns {1} sooner.")
	n.call(&"o_zeal", "Zeal", 3, 2, 2, [], [_f(&"basic_cooldown", 0.12), _f(&"kill_frenzy", 0.02)], "Basic hits take {0#} s off every cooldown. Kills grant {1} stacking speed.")
	n.call(&"o_heaven", "Heaven Repeats Itself", 4, 1, 2, [], [_a(&"judgement", "repeat", "add", 1), _a(&"judgement", "power", "mul", 0.72)], "Judgement falls {0#} more time, each {1} lighter.")
	n.call(&"o_small_sun", "A Small Sun", 5, 1, 1, [&"o_heaven"], [_f(&"light_projectile", 0.3), _f(&"kill_explode", 0.9), _a(&"hallowed_ground", "radius", "add", 1.5), _a(&"dawn_unbroken", "cooldown", "mul", 0.65)],
		"Light attacks throw dawn for {0} of weapon damage, the fallen burst for {1}, Hallowed Ground is {2#} m wider, and Dawn Unbroken returns {3} sooner.")
	cur.path = 2
	n.call(&"o_kind", "Steady Hands", 0, 0, 3, [], [_s(&"heal_power", 0.06), _s(&"damage", 0.06)], "{0} stronger healing, {1} more damage.")
	n.call(&"o_soon", "Soon and Often", 0, 2, 3, [], [_a(&"mercy", "cooldown", "mul", 0.93), _a(&"mercy", "cost", "mul", 0.93)], "Mercy returns {0} sooner and costs {1} less.")
	n.call(&"o_kind_ground", "Kind Ground", 1, 0, 2, [], [_a(&"hallowed_ground", "heal_on_hit", "add", 0.001), _a(&"hallowed_ground", "power", "mul", 1.1)], "Each burn of Hallowed Ground heals {0} more of your health, and it burns {1} hotter.")
	n.call(&"o_given", "Freely Given", 1, 2, 2, [], [_f(&"spend_heal", 0.003)], "Every 10 Vow spent heals {0} of your health.")
	n.call(&"o_over", "Cup Overfull", 2, 1, 2, [], [_f(&"overheal_ward", 0.1)], "Healing past full becomes a ward of up to {0} of your health.")
	n.call(&"o_firm", "Firm Mercy", 3, 0, 2, [], [_a(&"mercy", "self_buff", "set", {"duration": 8.0, "mods": [{"stat": &"radiant_damage", "op": "inc", "value": 0.35}, {"stat": &"attack_speed", "op": "inc", "value": 0.1}]}), _a(&"mercy", "self_buff.duration", "add", 2.0), _a(&"mercy", "leave_ground", "set", {"radius": 4.0, "duration": 4.0, "power": 0.7})],
		"Mercy scorches the ground around you, and for 8 s (and {1#} more a rank) you strike faster, with a third more light.")
	n.call(&"o_warm_stone", "Warm Stone", 3, 2, 2, [], [_f(&"spend_empower", 0.2), _a(&"cast_oath", "heal_on_hit", "add", 0.01)], "After spending Vow your next basic attack deals {0} more. Cast Oath heals {1} of your health for each enemy it touches.")
	n.call(&"o_martyr", "Not Yet", 4, 1, 2, [&"o_over"], [_f(&"cheat_death", 0.2), _a(&"dawn_unbroken", "cooldown", "mul", 0.85)], "Once every two minutes a killing blow leaves you at {0} health. Dawn Unbroken returns {1} sooner.")
	n.call(&"o_cost", "What Mercy Costs", 5, 1, 1, [&"o_martyr"], [_f(&"overheal_ward", 0.15), _s(&"life_steal", 0.004, "flat"), _f(&"spend_empower", 0.35), _a(&"judgement", "heal_on_hit", "add", 0.05)],
		"{1} of all damage returns as life, Judgement heals {3} of your health for each enemy struck, the ward holds {0} more, and blows struck after spending Vow deal {2} more.")

	cur.cls = &"strider"; cur.path = 0
	n.call(&"s_eye", "Clear Eye", 0, 0, 3, [], [_s(&"ranged_damage", 0.03), _s(&"crit_damage", 0.03, "flat")], "{0} more ranged damage, {1} critical damage.")
	n.call(&"s_draw", "Long Draw", 0, 2, 3, [], [_a(&"longshot", "power", "mul", 1.04), _a(&"longshot", "pierce", "add", 1)], "Longshot hits {0} harder and passes through {1#} more.")
	n.call(&"s_far", "Further Off", 1, 0, 2, [], [_f(&"distance_damage", 0.07)], "Up to {0} more damage at long range.")
	n.call(&"s_fletch", "Good Fletching", 1, 2, 2, [], [_a(&"longshot", "refund_on_crit", "add", 0.3), _a(&"longshot", "cast_time", "mul", 0.88)], "A critical Longshot returns {0} of its Focus. It draws {1} faster.")
	n.call(&"s_split_shaft", "Split Shaft", 2, 1, 2, [&"s_draw"], [_a(&"longshot", "bonus_vs", "set", {"status": &"mark", "more": 0.1}), _a(&"longshot", "bonus_vs.more", "add", 0.1), _a(&"longshot", "status", "set", _status(&"mark", 0.5, 5.0))], "Longshot often marks what it hits, and hits the marked harder ({1} a rank, on top of 10%).")
	n.call(&"s_patience", "Patience", 3, 0, 2, [], [_f(&"spend_empower", 0.14), _f(&"execute", 0.06)], "The shot after an ability deals {0} more. The nearly dead take {1} more.")
	n.call(&"s_quarry", "Named Quarry", 3, 2, 2, [], [_a(&"marked_quarry", "cooldown", "mul", 0.82), _a(&"marked_quarry", "self_buff.duration", "add", 2.0), _a(&"marked_quarry", "power", "mul", 1.4)], "Marked Quarry returns {0} sooner, sharpens you {1#} s longer and hits {2} harder.")
	n.call(&"s_one", "One Arrow", 4, 1, 2, [], [_a(&"longshot", "power", "mul", 1.05), _s(&"crit_chance", 0.02, "flat"), _f(&"distance_damage", 0.03)], "Longshot hits {0} harder. {1} critical chance, and {2} more damage from afar.")
	n.call(&"s_horizon", "The Near Horizon", 5, 1, 1, [&"s_one"], [_a(&"longshot", "repeat", "add", 1), _a(&"longshot", "power", "mul", 0.6), _a(&"longshot", "charges", "set", 2)], "You loose Longshot twice in one breath, each {1} lighter, and may hold two breaths ready.")
	cur.path = 1
	n.call(&"s_tools", "Good Tools", 0, 0, 3, [], [_s(&"physical_damage", 0.03), _s(&"status_power", 0.06)], "{0} more physical damage. Wounds hurt {1} more.")
	n.call(&"s_jaws", "Wider Jaws", 0, 2, 3, [], [_a(&"snare_jaws", "radius", "add", 0.4), _a(&"snare_jaws", "power", "mul", 1.07)], "Snare Jaws reach {0#} m wider and bite {1} harder.")
	n.call(&"s_more", "A Full Satchel", 1, 0, 2, [], [_a(&"snare_jaws", "charges", "add", 1), _a(&"snare_jaws", "cooldown", "mul", 0.88)], "Carry {0#} more snare, each ready {1} sooner.")
	n.call(&"s_barbs", "Barbed Heads", 1, 2, 2, [], [_f(&"crit_bleed", 0.04), _s(&"crit_chance", 0.01, "flat")], "Critical hits open a wound for {0} of weapon damage a second. {1} critical chance.")
	n.call(&"s_volley", "Bundle of Splinters", 2, 1, 2, [], [_a(&"splinter_volley", "count", "add", 1), _a(&"splinter_volley", "status", "set", _status(&"bleed", 0.35, 5.0, 0.1))], "Splinter Volley looses {0#} more arrow, and they open wounds.")
	n.call(&"s_tar", "Tar and Flint", 3, 0, 2, [&"s_more"], [_a(&"snare_jaws", "leave_ground", "set", {"radius": 3.0, "duration": 5.0, "power": 0.2}), _a(&"snare_jaws", "leave_ground.power", "add", 0.15)], "A sprung snare burns for 5 s, hotter with each rank.")
	n.call(&"s_parting", "Parting Gift", 3, 2, 2, [], [_a(&"vaulting_shot", "leave_ground", "set", {"radius": 3.5, "duration": 4.0, "power": 0.3}), _a(&"vaulting_shot", "cooldown", "mul", 0.88)], "Vaulting Shot leaves caltrops for 4 s and returns {1} sooner.")
	n.call(&"s_weather", "Red Weather", 4, 1, 2, [], [_a(&"rain_of_quills", "bonus_vs", "set", {"status": &"bleed", "more": 0.1}), _a(&"rain_of_quills", "bonus_vs.more", "add", 0.1), _a(&"rain_of_quills", "cooldown", "mul", 0.85), _a(&"rain_of_quills", "radius", "add", 0.6)],
		"Rain of Quills falls harder on the bleeding ({1} a rank, on top of 10%), {3#} m wider, {2} sooner.")
	n.call(&"s_ground", "The Patient Ground", 5, 1, 1, [&"s_weather"], [_a(&"snare_jaws", "repeat", "add", 1), _a(&"snare_jaws", "on_kill_reset", "set", true), _f(&"kill_explode", 0.7), _a(&"snare_jaws", "power", "mul", 0.75)],
		"Every snare bites twice. A kill by snare returns it to your hand, and the dead burst for {2} of weapon damage.")
	cur.path = 2
	n.call(&"s_bond", "Bond", 0, 0, 3, [], [_s(&"summon_damage", 0.07), _s(&"attack_speed", 0.02)], "Companions deal {0} more damage. {1} attack speed.")
	n.call(&"s_run", "Wind at the Heel", 0, 2, 3, [], [_f(&"moving_regen", 0.15), _s(&"move_speed", 0.02), _s(&"ranged_damage", 0.02)], "Focus returns {0} faster on the move. {1} faster feet, {2} more ranged damage.")
	n.call(&"s_vaults", "Twice Away", 1, 0, 2, [], [_a(&"vaulting_shot", "charges", "set", 2), _a(&"vaulting_shot", "power", "mul", 1.2)], "Vaulting Shot holds two charges and hits {1} harder.")
	n.call(&"s_share", "Shared Kill", 1, 2, 2, [], [_f(&"companion_heal", 0.003), _f(&"light_projectile", 0.08)], "Each hit a companion lands heals you for {0}. Light attacks carry a second arrow for {1} of weapon damage.")
	n.call(&"s_long_flight", "Long Flight", 2, 1, 2, [&"s_bond"], [_a(&"call_hawk", "duration", "add", 5.0), _a(&"call_hawk", "cooldown", "mul", 0.88)], "The hawk stays {0#} s longer and returns {1} sooner.")
	n.call(&"s_pair", "Her Mate", 3, 0, 1, [&"s_long_flight"], [_a(&"call_hawk", "count", "add", 1)], "Two hawks answer.")
	n.call(&"s_loose", "Loose and Run", 3, 2, 2, [], [_f(&"basic_cooldown", 0.1), _s(&"attack_speed", 0.02)], "Basic hits take {0#} s off every cooldown. {1} attack speed.")
	n.call(&"s_signal", "Hand Signals", 4, 1, 2, [], [_f(&"companion_strike", 0.05)], "Whenever you spend Focus, each companion strikes at once for {0} of weapon damage.")
	n.call(&"s_wings", "A Sky Full of Wings", 5, 1, 1, [&"s_signal"], [_a(&"call_hawk", "count", "add", 1), _f(&"companion_strike", 0.06), _a(&"wild_cadence", "cooldown", "mul", 0.7)], "Another hawk joins. Their signalled strikes deal {1} more, and Wild Cadence returns {2} sooner.")

	cur.cls = &"stormcaller"; cur.path = 0
	n.call(&"t_charge", "Charged Air", 0, 0, 3, [], [_s(&"storm_damage", 0.05)], "{0} more storm damage.")
	n.call(&"t_lash", "Long Lash", 0, 2, 3, [], [_a(&"arc_lash", "chains", "add", 1), _a(&"arc_lash", "power", "mul", 1.02)], "Arc Lash leaps to {0#} more and hits {1} harder.")
	n.call(&"t_wet", "Wet Ground", 1, 0, 2, [], [_a(&"arc_lash", "status.chance", "add", 0.2), _f(&"basic_shock", 0.15)], "Arc Lash shocks {0} more often, basic attacks {1}.")
	n.call(&"t_flow", "Runoff", 1, 2, 2, [], [_s(&"resource_regen", 0.1), _f(&"spend_heal", 0.003)], "{0} faster Spirit. Every 10 spent heals {1}.")
	n.call(&"t_leap", "It Wants to Travel", 2, 1, 2, [&"t_wet"], [_f(&"shock_chain", 0.16)], "Hits on shocked enemies arc onward for {0} of the damage.")
	n.call(&"t_wake", "Thunder Wake", 3, 0, 2, [], [_a(&"windborne", "leave_ground", "set", {"radius": 2.5, "duration": 3.0, "power": 0.5}), _a(&"windborne", "cooldown", "mul", 0.86)], "Windborne leaves crackling air for 3 s and returns {1} sooner.")
	n.call(&"t_edge", "The Bright Edge", 3, 2, 2, [], [_s(&"crit_chance", 0.03, "flat"), _a(&"arc_lash", "refund_on_crit", "add", 0.25)], "{0} critical chance. A critical Arc Lash returns {1} of its Spirit.")
	n.call(&"t_black_sky", "Black Sky", 4, 1, 2, [], [_a(&"sky_breaks", "radius", "add", 0.8), _a(&"sky_breaks", "duration", "add", 1.5), _a(&"sky_breaks", "cooldown", "mul", 0.88)], "The Sky Breaks {0#} m wider, {1#} s longer, {2} sooner.")
	n.call(&"t_unending", "Unending Argument", 5, 1, 1, [&"t_black_sky"], [_a(&"arc_lash", "repeat", "add", 1), _a(&"arc_lash", "power", "mul", 0.68), _a(&"arc_lash", "bonus_vs", "set", {"status": &"shock", "more": 0.2})], "Arc Lash cracks twice, each {1} lighter, and hits the shocked 20% harder.")
	cur.path = 1
	n.call(&"t_carve", "Deep Carving", 0, 0, 3, [], [_s(&"summon_damage", 0.05), _s(&"summon_duration", 0.06)], "Posts and beasts hit {0} harder and stay {1} longer.")
	n.call(&"t_soon", "Quick Hammer", 0, 2, 3, [], [_a(&"spark_post", "cooldown", "mul", 0.93), _a(&"spark_post", "cost", "mul", 0.92)], "Spark Post returns {0} sooner for {1} less.")
	n.call(&"t_stand", "Stand by It", 1, 0, 2, [], [_a(&"spark_post", "self_buff", "set", {"duration": 10.0, "mods": [{"stat": &"physical_resist", "op": "flat", "value": 0.1}, {"stat": &"spell_damage", "op": "inc", "value": 0.1}]}), _a(&"spark_post", "self_buff.duration", "add", 2.0)], "Planting a Spark Post steadies you for 10 s (and {1#} more a rank): harder to hurt, harder to ignore.")
	n.call(&"t_two", "Two Posts", 1, 2, 1, [&"t_soon"], [_a(&"spark_post", "count", "add", 1)], "Spark Posts are planted in pairs.")
	n.call(&"t_kindling", "Good Firewood", 2, 1, 2, [], [_f(&"companion_burst", 0.45)], "A post or beast that ends bursts for {0} of weapon damage.")
	n.call(&"t_charms", "River Charms", 3, 0, 2, [], [_a(&"mending_post", "duration", "add", 2.0), _a(&"mending_post", "cooldown", "mul", 0.86), _f(&"overheal_ward", 0.06)], "Mending Post lasts {0#} s longer and returns {1} sooner. Healing past full becomes a ward of {2}.")
	n.call(&"t_feed", "Roots", 3, 2, 2, [], [_f(&"companion_heal", 0.001), _a(&"stone_teeth", "cooldown", "mul", 0.86)], "Each hit a companion lands heals you for {0}. Stone Teeth return {1} sooner.")
	n.call(&"t_chorus", "Chorus", 4, 1, 2, [], [_f(&"companion_strike", 0.08)], "Whenever you spend Spirit, each companion strikes at once for {0} of weapon damage.")
	n.call(&"t_grove", "The Standing Grove", 5, 1, 1, [&"t_chorus"], [_a(&"spark_post", "count", "add", 1), _f(&"companion_burst", 0.4), _a(&"mending_post", "count", "add", 1)], "One more Spark Post, one more Mending Post, and every end bursts for {1} more. You stopped being alone some time ago.")
	cur.path = 2
	n.call(&"t_hide", "Thick Hide", 0, 0, 3, [], [_s(&"max_health", 0.03), _s(&"physical_damage", 0.05)], "{0} more health, {1} more physical damage.")
	n.call(&"t_teeth", "Longer Teeth", 0, 2, 3, [], [_a(&"stone_teeth", "radius", "add", 0.3), _a(&"stone_teeth", "poise", "add", 8), _a(&"stone_teeth", "power", "mul", 1.06)], "Stone Teeth reach {0#} m wider, stagger harder and hit {2} harder.")
	n.call(&"t_crack", "Find the Crack", 1, 0, 2, [], [_f(&"stagger_damage", 0.14)], "Staggered, stunned or frozen enemies take {0} more damage.")
	n.call(&"t_bristle", "Bristle", 1, 2, 2, [], [_f(&"hurt_nova", 0.3)], "Taking a wound throws {0} of weapon damage at everything close.")
	n.call(&"t_second_row", "Second Row", 2, 1, 2, [&"t_teeth"], [_a(&"stone_teeth", "repeat", "add", 1), _a(&"stone_teeth", "power", "mul", 0.74)], "Stone Teeth rise {0#} more time, each {1} lighter.")
	n.call(&"t_rain_stag", "Long Rain", 3, 0, 2, [], [_a(&"old_antler", "duration", "add", 5.0), _a(&"old_antler", "cooldown", "mul", 0.86)], "Old Antler stays {0#} s longer and returns {1} sooner.")
	n.call(&"t_run_with", "Run With It", 3, 2, 2, [], [_f(&"companion_heal", 0.001), _s(&"summon_damage", 0.06), _a(&"windborne", "charges", "set", 2)], "Each hit a companion lands heals you for {0} and they deal {1} more. Windborne holds two charges.")
	n.call(&"t_storm_hide", "Storm Hide", 4, 1, 2, [], [_a(&"weather_skin", "duration", "add", 2.5), _a(&"weather_skin", "cooldown", "mul", 0.88), _f(&"unstoppable", 1)], "Weather Skin lasts {0#} s longer and returns {1} sooner. Nothing staggers you while you act.")
	n.call(&"t_herd", "The Herd Returns", 5, 1, 1, [&"t_storm_hide"], [_a(&"old_antler", "count", "add", 1), _f(&"companion_strike", 0.25), _a(&"stone_teeth", "status.chance", "add", 0.4)], "Two stags come. Whenever you spend Spirit they strike at once for {1} of weapon damage, and Stone Teeth always stun.")

	cur.cls = &"spellreaver"; cur.path = 0
	n.call(&"r_temper", "Temper", 0, 0, 3, [], [_s(&"melee_damage", 0.03), _s(&"attack_speed", 0.02)], "{0} more melee damage and {1} attack speed.")
	n.call(&"r_hot", "First Word: Heat", 0, 2, 3, [], [_f(&"basic_burn", 0.12)], "Basic attacks have a {0} chance to burn.")
	n.call(&"r_store", "Deep Well", 1, 0, 2, [], [_s(&"resource_gain", 0.1), _f(&"basic_cooldown", 0.08)], "{0} more Charge from every source. Basic hits take {1#} s off every cooldown.")
	n.call(&"r_long_edge", "Long Edge", 1, 2, 2, [], [_a(&"rune_edge", "duration", "add", 2.0), _a(&"rune_edge", "cooldown", "mul", 0.9), _a(&"rune_edge", "flags.light_projectile", "add", 0.08)], "Rune Edge lasts {0#} s longer, returns {1} sooner and throws {2} more.")
	n.call(&"r_cold", "Second Word: Cold", 2, 1, 2, [&"r_hot"], [_f(&"basic_chill", 0.12), _a(&"rimecut", "bonus_vs", "set", {"status": &"burn", "more": 0.15}), _a(&"rimecut", "bonus_vs.more", "add", 0.1)], "Basic attacks have a {0} chance to chill. Rimecut bites the burning harder ({2} a rank, on top of 15%).")
	n.call(&"r_loud", "Third Word: Storm", 3, 0, 2, [&"r_cold"], [_f(&"basic_shock", 0.12), _f(&"shock_chain", 0.08)], "Basic attacks have a {0} chance to shock, and hits on the shocked arc onward for {1}.")
	n.call(&"r_grammar", "Grammar", 3, 2, 2, [], [_f(&"status_damage", 0.04)], "{0} more damage for each different affliction on the target.")
	n.call(&"r_stress", "Stress on the Last", 4, 1, 2, [], [_f(&"spend_empower", 0.18), _s(&"status_power", 0.1)], "After spending Charge, your next basic attack deals {0} more. Burns hurt {1} more.")
	n.call(&"r_four", "Fourth Word: Quiet", 5, 1, 1, [&"r_stress"], [_f(&"status_damage", 0.04), _f(&"basic_burn", 0.2), _f(&"basic_chill", 0.2), _f(&"basic_shock", 0.2), _a(&"blade_unbound", "bonus_vs", "set", {"status": &"shock", "more": 0.3})],
		"All three words come {1} more often, each affliction is worth {0} more, and Blade Unbound hits the shocked 30% harder.")
	cur.path = 1
	n.call(&"r_fold", "Neat Folds", 0, 0, 3, [], [_a(&"severing_step", "distance", "add", 0.8), _a(&"severing_step", "power", "mul", 1.06)], "Severing Step goes {0#} m further and cuts {1} deeper.")
	n.call(&"r_light", "Travel Light", 0, 2, 3, [], [_s(&"move_speed", 0.02), _s(&"dodge_cost", -0.06), _s(&"melee_damage", 0.02)], "{0} faster, dodges {1} cheaper, {2} more melee damage.")
	n.call(&"r_absent", "Absent", 1, 0, 2, [], [_f(&"evade_cooldown", 0.6), _f(&"evade_crit", 0.15)], "Dodging a blow takes {0#} s off every cooldown, and your next hit is a critical for {1} more.")
	n.call(&"r_cheap_fold", "Creased Paper", 1, 2, 2, [], [_a(&"severing_step", "cost", "mul", 0.88), _a(&"severing_step", "cooldown", "mul", 0.92)], "Severing Step costs {0} less and returns {1} sooner.")
	n.call(&"r_twice", "Two Folds", 2, 1, 2, [&"r_cheap_fold"], [_a(&"severing_step", "charges", "set", 2), _a(&"severing_step", "refund_on_crit", "add", 0.25)], "Severing Step holds two charges. A critical returns {1} of its Charge.")
	n.call(&"r_seam", "Open Seam", 3, 0, 2, [], [_a(&"severing_step", "leave_ground", "set", {"radius": 2.0, "duration": 3.0, "power": 0.25}), _a(&"severing_step", "leave_ground.power", "add", 0.12)], "Severing Step leaves the air torn for 3 s, worse with each rank.")
	n.call(&"r_long_guard", "Silvered", 3, 2, 2, [], [_a(&"mirror_guard", "duration", "add", 1.0), _a(&"mirror_guard", "cooldown", "mul", 0.88), _f(&"parry_burst", 0.6)], "Mirror Guard lasts {0#} s longer and returns {1} sooner. Every parry bursts for {2} more.")
	n.call(&"r_arrive", "Arrive Swinging", 4, 1, 2, [], [_f(&"spend_empower", 0.28)], "After spending Charge, your next basic attack deals {0} more damage.")
	n.call(&"r_everywhere", "Everywhere at Once", 5, 1, 1, [&"r_arrive"], [_a(&"severing_step", "repeat", "add", 2), _a(&"severing_step", "power", "mul", 0.72), _a(&"severing_step", "on_kill_reset", "set", true), _f(&"evade_crit", 0.25)],
		"Severing Step cuts three times, each {1} shallower. A kill readies it at once. The hit after a dodge deals {3} more.")
	cur.path = 2
	n.call(&"r_word", "Louder", 0, 0, 3, [], [_s(&"spell_damage", 0.06)], "{0} more spell damage.")
	n.call(&"r_burst", "Wide Mouth", 0, 2, 3, [], [_a(&"spellburst", "radius", "add", 0.4), _a(&"spellburst", "power", "mul", 1.04)], "Spellburst reaches {0#} m further and hits {1} harder.")
	n.call(&"r_thrift", "Thrift", 1, 0, 2, [], [_a(&"*", "cost", "mul", 0.93)], "Every ability costs {0} less.")
	n.call(&"r_ringing", "Ringing Ears", 1, 2, 2, [], [_a(&"spellburst", "status", "set", _status(&"shock", 0.4, 5.0)), _a(&"spellburst", "status.chance", "add", 0.25)], "Spellburst shocks those it leaves standing, {1} more often with each rank.")
	n.call(&"r_brim", "To the Brim", 2, 1, 2, [], [_f(&"resource_damage", 0.1)], "You deal up to {0} more damage the fuller your Charge.")
	n.call(&"r_more_moon", "More Moons", 3, 0, 2, [], [_a(&"crescent", "count", "add", 1), _a(&"crescent", "power", "mul", 0.9)], "Crescent throws {0#} more, each {1} lighter.")
	n.call(&"r_deep_well", "Deeper Well", 3, 2, 2, [], [_a(&"hollow_well", "power", "mul", 1.12), _a(&"hollow_well", "radius", "add", 0.6), _a(&"hollow_well", "cooldown", "mul", 0.88)], "Hollow Well pulls {1#} m wider, hurts {0} more and returns {2} sooner.")
	n.call(&"r_again", "Again", 4, 1, 2, [], [_f(&"ability_echo", 0.1)], "Damaging abilities have a {0} chance to repeat at half strength.")
	n.call(&"r_overflow", "Overflow", 5, 1, 1, [&"r_again"], [_a(&"spellburst", "repeat", "add", 1), _a(&"spellburst", "power", "mul", 0.75), _a(&"spellburst", "consume_status", "set", &""), _f(&"resource_shield", 0.2)],
		"Spellburst goes off twice, each {1} lighter, and no longer puts fires out. Charge soaks {3} of the damage you take.")
	return out
