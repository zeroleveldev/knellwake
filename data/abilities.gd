extends RefCounted
## All 56 class abilities. Reading the keys:
##  power        multiplies weapon damage, for EACH hit, projectile, tick or leap landing.
##  hits, count  how many times or how many projectiles one use makes. Always written out, so talents can add to them.
##  repeat       extra full executions after the first (0 when absent). charges: stored uses (1 when absent).
##  tick         seconds between damage ticks of ground_aoe and beam. ground_aoe with duration 0 strikes once, after delay.
##  leave_ground a lasting circle where the ability lands; its power is dealt per second, ticking every 0.5 s.
##  status.potency share of the hit dealt per second, per stack, by burn, poison and bleed.
##  heal_on_hit  share of MAXIMUM HEALTH restored for every enemy struck by every hit or tick (not a share of damage: late damage is
##               many times larger than health). heal.amount: share of maximum health. Both scale with heal_power.
##  refund_on_crit share of the cost returned if any hit crits. on_kill_reset: a kill readies the ability at once.
##  bonus_vs is applied first, then consume_status removes that status. An empty consume_status consumes nothing.
##  knockback    metres per second away from the source; negative values pull towards the centre.
##  range on ground_aoe is the casting reach; 0 centres it on the caster.
const Freeze := preload("res://data/freeze.gd")
static var ALL: Dictionary = Freeze.deep(_build())


## Which damage stat applies: &"melee_damage", &"ranged_damage" or &"spell_damage".
static func school(a: Dictionary, weapon_type: StringName) -> StringName:
	if String(a.kind) in ["melee_arc", "dash_strike", "leap"] and weapon_type != &"bow":
		return &"melee_damage"
	if weapon_type == &"bow":
		return &"ranged_damage"
	return &"melee_damage" if StringName(a.damage_type) == &"physical" and weapon_type != &"staff" else &"spell_damage"


static func _m(stat: StringName, value: float, op := "inc") -> Dictionary:
	return {"stat": stat, "op": op, "value": value}


static func _build() -> Dictionary:
	var out := {}
	var a := func(id: StringName, name: String, level: int, kind: String, cost: int, cooldown: float, cast_time: float, anim: String, type: StringName, power: float, extra: Dictionary, desc: String) -> void:
		var row := {"id": id, "name": name, "desc": desc, "icon": String(id), "level": level, "kind": kind, "cost": cost, "cooldown": cooldown,
			"cast_time": cast_time, "anim": anim, "damage_type": type, "power": power}
		row.merge(extra)
		out[id] = row

	# --- Vanguard: hits feed Fury, Fury feeds weight ---
	a.call(&"sundering_blow", "Sundering Blow", 1, "melee_arc", 25, 6.0, 0.0, "attack_heavy_2h_1", &"physical", 2.5,
		{"range": 3.2, "angle": 90, "hits": 1, "poise": 45, "status": {"id": &"sunder", "chance": 1.0, "duration": 6.0}}, "An overhead strike that breaks armour.")
	a.call(&"iron_rush", "Iron Rush", 1, "dash_strike", 10, 9.0, 0.0, "dash_strike", &"physical", 1.4,
		{"distance": 8.0, "width": 1.6, "knockback": 6.0, "poise": 30}, "Charge forward, knocking enemies aside.")
	a.call(&"iron_bellow", "Iron Bellow", 3, "buff", 20, 22.0, 0.0, "shout", &"physical", 0.0,
		{"duration": 9.0, "mods": [_m(&"melee_damage", 0.25), _m(&"poise", 0.5)], "flags": {&"unstoppable": 1}}, "A shout with your whole chest behind it. You hit harder, and nothing stops you mid-swing.")
	a.call(&"reaping_wheel", "Reaping Wheel", 6, "melee_arc", 35, 8.0, 0.0, "spin_attack", &"physical", 1.2,
		{"range": 3.4, "angle": 360, "hits": 4, "poise": 12, "move_while_casting": true}, "Turn with the blade out. Walk where you like while you do.")
	a.call(&"faultline", "Faultline", 10, "projectile", 25, 9.0, 0.0, "attack_heavy_2h_2", &"physical", 2.6,
		{"speed": 16.0, "count": 1, "spread": 0.0, "pierce": 99, "poise": 35, "status": {"id": &"stun", "chance": 0.5, "duration": 1.0}}, "Split the ground ahead. The crack carries the blow to those out of reach.")
	a.call(&"drink_deep", "Drink Deep", 14, "melee_arc", 30, 12.0, 0.0, "attack_heavy_2h_2", &"physical", 2.0,
		{"range": 3.2, "angle": 140, "hits": 1, "poise": 20, "heal_on_hit": 0.08, "status": {"id": &"bleed", "chance": 1.0, "duration": 5.0, "potency": 0.03}}, "A wide, ugly cut. What it takes, you keep.")
	a.call(&"gravefall", "Gravefall", 18, "leap", 30, 14.0, 0.0, "leap_slam", &"physical", 4.8,
		{"distance": 9.0, "radius": 4.5, "poise": 60, "knockback": 4.0, "iframes": 0.3, "status": {"id": &"stun", "chance": 1.0, "duration": 1.4}}, "Leap, and come down where it will matter.")
	a.call(&"last_verdict", "Last Verdict", 24, "melee_arc", 50, 14.0, 0.35, "attack_heavy_2h_1", &"physical", 9.0,
		{"range": 3.6, "angle": 70, "hits": 1, "poise": 70, "on_kill_reset": true, "bonus_vs": {"status": &"sunder", "more": 0.35}}, "One sentence, short. If it kills, you may speak again.")

	# --- Duskblade: stack wounds, then cash them in ---
	a.call(&"twin_fang", "Twin Fang", 1, "melee_arc", 24, 3.0, 0.0, "attack_heavy_dagger_1", &"physical", 1.35,
		{"range": 2.4, "angle": 80, "hits": 2, "poise": 8, "status": {"id": &"bleed", "chance": 0.75, "duration": 5.0, "potency": 0.12}}, "Two quick cuts in the same place. It will bleed.")
	a.call(&"shadowstep", "Shadowstep", 1, "blink", 15, 8.0, 0.0, "dodge_f", &"physical", 0.0,
		{"distance": 8.0, "iframes": 0.35, "self_buff": {"duration": 3.0, "mods": [_m(&"crit_chance", 0.2, "flat")]}}, "Be somewhere else. Behind is best. Your next moments are sharper.")
	a.call(&"widows_kiss", "Widow's Kiss", 3, "buff", 20, 18.0, 0.0, "cast_self", &"poison", 0.0,
		{"duration": 10.0, "mods": [_m(&"poison_damage", 0.15)], "flags": {&"basic_poison": 0.6}}, "Wet the blade. For a while, every cut may carry something home.")
	a.call(&"scatter_thorns", "Scatter of Thorns", 6, "projectile", 28, 8.0, 0.0, "throw", &"physical", 0.75,
		{"speed": 26.0, "count": 6, "spread": 70.0, "pierce": 1, "poise": 4}, "A fan of small knives. Not subtle. Not meant to be.")
	a.call(&"ash_veil", "Ash Veil", 10, "ground_aoe", 20, 18.0, 0.0, "cast_ground", &"poison", 0.18,
		{"range": 0.0, "radius": 4.5, "delay": 0.0, "duration": 6.0, "tick": 0.5, "status": {"id": &"mark", "chance": 1.0, "duration": 4.0},
		"self_buff": {"duration": 4.0, "mods": [_m(&"physical_resist", 0.25, "flat"), _m(&"move_speed", 0.15)]}}, "A cloud of cold ash. You know your way around in it. They do not.")
	a.call(&"unstitch", "Unstitch", 14, "melee_arc", 35, 9.0, 0.0, "attack_heavy_dagger_2", &"physical", 2.3,
		{"range": 2.6, "angle": 60, "hits": 1, "poise": 15, "bonus_vs": {"status": &"bleed", "more": 1.0}, "consume_status": &"bleed"}, "Pull every open wound wide at once. The bleeding stops. So does most else.")
	a.call(&"pale_dance", "Pale Dance", 18, "dash_strike", 35, 14.0, 0.0, "dash_strike", &"physical", 1.4,
		{"distance": 6.0, "width": 1.8, "iframes": 0.5, "repeat": 2, "poise": 10}, "Three passes through the crowd. You are hard to hit while you are nowhere in particular.")
	a.call(&"hour_of_knives", "Hour of Knives", 24, "buff", 30, 50.0, 0.0, "shout", &"physical", 0.0,
		{"duration": 12.0, "mods": [_m(&"attack_speed", 0.3), _m(&"crit_chance", 0.15, "flat"), _m(&"resource_regen", 0.5)], "flags": {&"basic_cooldown": 0.25}}, "For a short hour everything is close enough, and nothing is quick enough.")

	# --- Emberwright: elements set each other up ---
	a.call(&"ember_lance", "Ember Lance", 1, "projectile", 14, 1.6, 0.45, "cast_forward", &"fire", 1.6,
		{"speed": 24.0, "count": 1, "spread": 0.0, "pierce": 0, "explode_radius": 0.0, "poise": 14, "status": {"id": &"burn", "chance": 0.4, "duration": 4.0, "potency": 0.15}}, "A splinter of kiln-heat, thrown straight.")
	a.call(&"stepping_flame", "Stepping Flame", 1, "blink", 15, 9.0, 0.0, "cast_self", &"fire", 0.0,
		{"distance": 9.0, "iframes": 0.3}, "Go out here. Light up there.")
	a.call(&"frost_ring", "Frost Ring", 3, "nova", 22, 11.0, 0.15, "cast_self", &"frost", 1.3,
		{"radius": 5.0, "poise": 20, "knockback": 3.0, "repeat": 1, "status": {"id": &"chill", "chance": 1.0, "duration": 6.0}}, "Cold goes out from you in two slow rings. Five chills make a freeze.")
	a.call(&"falling_cinder", "Falling Cinder", 6, "ground_aoe", 34, 10.0, 0.6, "cast_up", &"fire", 3.2,
		{"range": 20.0, "radius": 4.0, "delay": 0.9, "duration": 0.0, "tick": 0.0, "poise": 50, "status": {"id": &"burn", "chance": 1.0, "duration": 5.0, "potency": 0.1}}, "Something burning, dropped from a height. Give it a moment.")
	a.call(&"forked_word", "Forked Word", 10, "chain", 22, 5.0, 0.25, "cast_forward", &"storm", 1.8,
		{"range": 16.0, "chains": 3, "poise": 10, "status": {"id": &"shock", "chance": 0.7, "duration": 5.0}}, "Said once, heard by several. The shocked take harder hits from all that follows.")
	a.call(&"glass_ward", "Glass Ward", 14, "buff", 10, 20.0, 0.0, "cast_self", &"frost", 0.0,
		{"duration": 8.0, "mods": [_m(&"frost_resist", 0.2, "flat"), _m(&"resource_regen", 0.6)], "flags": {&"resource_shield": 0.5}}, "A pane between you and the world. It breaks your mana before it breaks you.")
	a.call(&"winters_thread", "Winter's Thread", 18, "beam", 30, 14.0, 0.0, "cast_channel", &"frost", 0.85,
		{"range": 14.0, "duration": 2.4, "tick": 0.3, "poise": 5, "status": {"id": &"chill", "chance": 0.5, "duration": 4.0}, "bonus_vs": {"status": &"burn", "more": 0.3}}, "Hold one long thread of winter on them. It bites deepest into what is already burning.")
	a.call(&"kiln_opens", "The Kiln Opens", 24, "ground_aoe", 50, 40.0, 0.8, "cast_ground", &"fire", 0.95,
		{"range": 18.0, "radius": 6.0, "delay": 0.5, "duration": 8.0, "tick": 0.5, "poise": 4, "status": {"id": &"burn", "chance": 0.4, "duration": 4.0, "potency": 0.2}}, "A door in the ground, open for a short time. Do not stand near the door.")

	# --- Oathkeeper: hold, then answer ---
	a.call(&"tolling_strike", "Tolling Strike", 1, "melee_arc", 18, 4.5, 0.0, "attack_heavy_1h_1", &"radiant", 2.8,
		{"range": 3.0, "angle": 100, "hits": 1, "poise": 30, "heal_on_hit": 0.015}, "The mace lands like a bell. Some of the note comes back to you.")
	a.call(&"bulwark_step", "Bulwark Step", 1, "dash_strike", 12, 9.0, 0.0, "dash_strike", &"physical", 1.2,
		{"distance": 5.5, "width": 1.8, "knockback": 3.0, "poise": 45, "status": {"id": &"stun", "chance": 1.0, "duration": 1.2}}, "Go in behind the shield. They stop. You do not.")
	a.call(&"mercy", "Mercy", 3, "heal", 35, 20.0, 0.5, "cast_self", &"radiant", 0.0,
		{"amount": 0.18}, "Close what is open.")
	a.call(&"hallowed_ground", "Hallowed Ground", 6, "ground_aoe", 30, 14.0, 0.2, "cast_ground", &"radiant", 0.7,
		{"range": 0.0, "radius": 5.0, "delay": 0.0, "duration": 7.0, "tick": 0.5, "poise": 3, "heal_on_hit": 0.004}, "Claim the ground you stand on. It burns trespassers and is kind to you.")
	a.call(&"cast_oath", "Cast Oath", 10, "chain", 22, 8.0, 0.0, "throw", &"radiant", 2.5,
		{"range": 14.0, "chains": 3, "poise": 18, "status": {"id": &"mark", "chance": 1.0, "duration": 8.0}}, "Throw your word at one of them and let it pass along the line. All it touches are marked.")
	a.call(&"oath_of_thorns", "Oath of Thorns", 14, "buff", 25, 20.0, 0.0, "shout", &"radiant", 0.0,
		{"duration": 10.0, "mods": [_m(&"block_power", 0.15, "flat"), _m(&"armor", 0.3)], "flags": {&"block_reflect": 1.0, &"parry_window": 0.06}}, "Let them strike. Let them learn.")
	a.call(&"judgement", "Judgement", 18, "ground_aoe", 35, 12.0, 0.3, "cast_up", &"radiant", 5.6,
		{"range": 14.0, "radius": 3.0, "delay": 0.6, "duration": 0.0, "tick": 0.0, "poise": 45, "bonus_vs": {"status": &"mark", "more": 0.5}, "consume_status": &"mark"}, "A column of plain light. It falls hardest on the marked, and wipes the mark away.")
	a.call(&"dawn_unbroken", "Dawn Unbroken", 24, "nova", 50, 40.0, 0.4, "shout", &"radiant", 5.0,
		{"radius": 8.0, "poise": 80, "knockback": 6.0, "heal_on_hit": 0.12, "self_buff": {"duration": 10.0, "mods": [_m(&"radiant_damage", 0.3), _m(&"physical_resist", 0.2, "flat")]}}, "For ten breaths it is morning, and you are what it shines from.")

	# --- Strider: distance, ground and a second pair of eyes ---
	a.call(&"longshot", "Longshot", 1, "projectile", 22, 4.0, 0.7, "bow_heavy_release", &"physical", 2.15,
		{"speed": 60.0, "count": 1, "spread": 0.0, "pierce": 1, "poise": 25}, "Draw past the ear. Breathe out. It goes through the first of them.")
	a.call(&"vaulting_shot", "Vaulting Shot", 1, "leap", 15, 8.0, 0.0, "leap", &"physical", 0.9,
		{"distance": 7.0, "radius": 3.5, "iframes": 0.35, "poise": 12, "status": {"id": &"chill", "chance": 1.0, "duration": 3.0}}, "Spring clear and shoot the ground as you go. Those beneath are slowed.")
	a.call(&"snare_jaws", "Snare Jaws", 3, "trap", 18, 9.0, 0.0, "cast_ground", &"physical", 1.5,
		{"radius": 2.5, "arm_time": 0.5, "duration": 30.0, "charges": 2, "poise": 30, "status": {"id": &"bleed", "chance": 1.0, "duration": 6.0, "potency": 0.08}}, "Old iron, freshly oiled. Set it where they will want to stand.")
	a.call(&"splinter_volley", "Splinter Volley", 6, "projectile", 26, 7.0, 0.0, "bow_release", &"physical", 0.6,
		{"speed": 38.0, "count": 5, "spread": 34.0, "pierce": 0, "poise": 7}, "Five on the string. Close in, all five find the same mark.")
	a.call(&"call_hawk", "Call the Grey Hawk", 10, "summon", 25, 34.0, 0.0, "summon", &"physical", 0.0,
		{"unit": &"grey_hawk", "duration": 26.0, "count": 1}, "She comes when whistled for, if she is not busy.")
	a.call(&"marked_quarry", "Marked Quarry", 14, "projectile", 10, 14.0, 0.0, "bow_release", &"physical", 0.9,
		{"speed": 70.0, "count": 1, "spread": 0.0, "pierce": 0, "homing": 4.0, "poise": 5, "status": {"id": &"mark", "chance": 1.0, "duration": 10.0},
		"self_buff": {"duration": 10.0, "mods": [_m(&"crit_damage", 0.3, "flat")]}}, "Choose one. Everything you loose at it lands a little truer.")
	a.call(&"rain_of_quills", "Rain of Quills", 18, "ground_aoe", 36, 14.0, 0.4, "bow_heavy_release", &"physical", 0.5,
		{"range": 24.0, "radius": 5.0, "delay": 0.7, "duration": 4.0, "tick": 0.4, "poise": 4}, "Aim at the sky above them. It is hard to dodge weather.")
	a.call(&"wild_cadence", "Wild Cadence", 24, "buff", 30, 45.0, 0.0, "shout", &"physical", 0.0,
		{"duration": 11.0, "mods": [_m(&"attack_speed", 0.45), _m(&"move_speed", 0.12)], "flags": {&"basic_cooldown": 0.35}}, "Stop counting arrows. For a little while there are enough.")

	# --- Stormcaller: things that fight while you move ---
	a.call(&"arc_lash", "Arc Lash", 1, "chain", 15, 2.6, 0.2, "cast_forward", &"storm", 1.3,
		{"range": 13.0, "chains": 2, "poise": 8, "status": {"id": &"shock", "chance": 0.35, "duration": 4.0}}, "A whip of weather that does not stop at the first of them.")
	a.call(&"spark_post", "Spark Post", 1, "summon", 24, 16.0, 0.3, "summon", &"storm", 0.0,
		{"unit": &"spark_post", "duration": 14.0, "count": 1}, "Drive a carved post into the earth. It spits at whatever comes near.")
	a.call(&"stone_teeth", "Stone Teeth", 3, "ground_aoe", 22, 7.0, 0.3, "cast_ground", &"physical", 2.5,
		{"range": 13.0, "radius": 2.8, "delay": 0.45, "duration": 0.0, "tick": 0.0, "poise": 55, "status": {"id": &"stun", "chance": 0.6, "duration": 1.0}}, "The ground remembers it has teeth.")
	a.call(&"mending_post", "Mending Post", 6, "summon", 28, 26.0, 0.3, "summon", &"storm", 0.0,
		{"unit": &"mending_post", "duration": 12.0, "count": 1}, "A post hung with river charms. Stand by it and be put back together.")
	a.call(&"windborne", "Windborne", 10, "dash_strike", 16, 10.0, 0.0, "dash_strike", &"storm", 1.7,
		{"distance": 9.0, "width": 2.2, "knockback": 8.0, "iframes": 0.25, "poise": 25}, "Let the gale carry you. It is not gentle with those in the way.")
	a.call(&"old_antler", "Old Antler", 14, "summon", 40, 40.0, 0.6, "summon", &"physical", 0.0,
		{"unit": &"old_antler", "duration": 26.0, "count": 1}, "A stag made of rain, large and unhurried, until it is hurried.")
	a.call(&"weather_skin", "Weather Skin", 18, "buff", 24, 24.0, 0.0, "cast_self", &"storm", 0.0,
		{"duration": 10.0, "mods": [_m(&"physical_resist", 0.2, "flat"), _m(&"storm_damage", 0.15)], "flags": {&"hurt_nova": 0.9}}, "Wear the storm. Whatever touches you touches it first.")
	a.call(&"sky_breaks", "The Sky Breaks", 24, "ground_aoe", 55, 42.0, 0.7, "cast_up", &"storm", 1.15,
		{"range": 18.0, "radius": 7.0, "delay": 0.4, "duration": 7.0, "tick": 0.5, "poise": 10, "status": {"id": &"shock", "chance": 0.5, "duration": 4.0}}, "It has been holding this in since the sea left.")

	# --- Spellreaver: strike to fill, cast to empty ---
	a.call(&"rune_edge", "Rune Edge", 1, "buff", 20, 14.0, 0.0, "cast_self", &"fire", 0.0,
		{"duration": 9.0, "mods": [_m(&"melee_damage", 0.1)], "flags": {&"basic_burn": 0.5, &"light_projectile": 0.2}}, "Write one hot word along the blade. Each swing throws a little of it.")
	a.call(&"severing_step", "Severing Step", 1, "dash_strike", 20, 6.5, 0.0, "dash_strike", &"hollow", 2.45,
		{"distance": 7.0, "width": 1.6, "iframes": 0.3, "poise": 18}, "Fold the space between you. The cut happens in the crease.")
	a.call(&"spellburst", "Spellburst", 3, "nova", 40, 5.0, 0.0, "cast_self", &"hollow", 2.9,
		{"radius": 4.5, "poise": 25, "bonus_vs": {"status": &"burn", "more": 0.4}, "consume_status": &"burn"}, "Let all of it go at once. Burning things go with it.")
	a.call(&"rimecut", "Rimecut", 6, "melee_arc", 18, 7.0, 0.0, "attack_heavy_1h_2", &"frost", 1.8,
		{"range": 4.5, "angle": 140, "hits": 1, "poise": 20, "repeat": 1, "status": {"id": &"chill", "chance": 1.0, "duration": 5.0}}, "Two long cold sweeps, wider than the sword has any right to reach.")
	a.call(&"mirror_guard", "Mirror Guard", 10, "buff", 15, 16.0, 0.0, "parry", &"hollow", 0.0,
		{"duration": 5.0, "mods": [_m(&"physical_resist", 0.3, "flat"), _m(&"block_power", 0.3, "flat")], "flags": {&"parry_window": 0.12, &"parry_burst": 2.0}}, "Hold the blade as a mirror. What they send, they also receive.")
	a.call(&"crescent", "Crescent", 14, "projectile", 30, 7.0, 0.0, "attack_heavy_1h_1", &"storm", 1.7,
		{"speed": 22.0, "count": 2, "spread": 16.0, "pierce": 4, "poise": 12, "status": {"id": &"shock", "chance": 0.5, "duration": 4.0}}, "Swing at someone across the field. They will notice.")
	a.call(&"hollow_well", "Hollow Well", 18, "ground_aoe", 35, 16.0, 0.3, "cast_ground", &"hollow", 0.7,
		{"range": 14.0, "radius": 4.5, "delay": 0.3, "duration": 4.0, "tick": 0.4, "poise": 5, "knockback": -4.0}, "A hole with a pull. Nothing falls in; everything leans.")
	a.call(&"blade_unbound", "Blade Unbound", 24, "melee_arc", 70, 26.0, 0.4, "spin_attack", &"hollow", 3.2,
		{"range": 7.0, "angle": 200, "hits": 3, "poise": 40}, "For three strokes the sword is as long as you need it to be.")
	return out
