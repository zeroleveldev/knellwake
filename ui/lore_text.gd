class_name LoreText
extends RefCounted
## Interface copy about races and classes: how the resource works, what a class is good and bad at, what race traits do.

const RESOURCES := {
	&"vanguard": "Fury rises with every blow you land or take, and drains away out of combat. Spend it freely: an unused Fury is a wasted one.",
	&"duskblade": "Edge returns quickly on its own, and a blow that passes through your dodge gives a quarter of it back at once.",
	&"emberwright": "Mana returns slowly. Staff strikes give a little back, so fill the gaps between spells with them.",
	&"oathkeeper": "A Vow is built by blocking and parrying, and a little by striking. Stand in the way, then spend it on light and healing.",
	&"strider": "Focus returns steadily, half again as fast while you move, and a well-timed dodge adds more.",
	&"stormcaller": "Spirit returns at a walking pace. Let your posts and beasts fight while it does.",
	&"spellreaver": "Charge builds only from sword strikes and fades when you rest. Spells empty it. Alternate the two.",
}
const STRENGTHS := {
	&"vanguard": ["Staggers almost anything", "Tough in heavy armour", "Grows stronger while surrounded"], &"duskblade": ["Highest mobility", "Bleeding and poison keep working", "Huge criticals from behind"],
	&"emberwright": ["Damage at any distance", "Fire, frost and storm for every weakness", "Wide area spells"], &"oathkeeper": ["Heals itself", "Best at blocking and parrying", "Holds ground against groups"],
	&"strider": ["Longest reach", "Traps and a hawk share the work", "Strong on the move"], &"stormcaller": ["Companions draw attention away", "Lightning leaps between foes", "Heals by standing near its post"],
	&"spellreaver": ["Blade and spells in one", "Closes distance instantly", "Strong bursts"],
}
const WEAKNESSES := {
	&"vanguard": ["Slow swings", "Nothing for enemies out of reach"], &"duskblade": ["Fragile in light armour", "Must stay close"],
	&"emberwright": ["Very fragile", "Standing still to cast is a risk"], &"oathkeeper": ["Slow to kill a single target", "Little reach"],
	&"strider": ["Weak when cornered", "Arrows need clear lines"], &"stormcaller": ["Needs a moment to set up", "Posts do not follow you"],
	&"spellreaver": ["Empty at the start of every fight", "Must hit to cast"],
}
const DIFFICULTY := {&"vanguard": "Forgiving", &"duskblade": "Demanding", &"emberwright": "Demanding", &"oathkeeper": "Forgiving", &"strider": "Moderate", &"stormcaller": "Moderate", &"spellreaver": "Demanding"}
const TRAITS := {
	&"extra_talents": "One extra talent point at levels 10 and 20", &"bleed_immune": "Cannot bleed", &"dodge_recovery": "Dodges recover 5% slower",
	&"rest_regen": "Health returns twice as fast out of combat", &"low_health_damage": "6% more damage below half health", &"moving_regen": "Resource returns 50% faster while moving",
}
const HAIR_WORD := {&"human": "Hair", &"elf": "Hair", &"dwarf": "Hair", &"stoneborn": "Crown", &"fenn": "Crest", &"ashkin": "Horns"}


static func traits(race: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	var r := DB.race(race)
	for m: Dictionary in r.get("mods", []):
		out.append("%d%% less physical damage taken" % roundi(m.value * 100.0) if m.stat == &"physical_resist" else StatBlock.describe(m))
	for f: StringName in r.get("flags", {}):
		if TRAITS.has(f):
			out.append(TRAITS[f])
	return out
