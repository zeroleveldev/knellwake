extends RefCounted
const ALL := {
	&"human": {"id": &"human", "name": "Orrowfolk", "blurb": "Stubborn, short-lived, quick to learn. The drowned kingdom was theirs, and so is the blame.",
		"mods": [{"stat": &"xp_gain", "op": "inc", "value": 0.08}], "flags": {&"extra_talents": 1}, "model": "human", "scale": 1.0},
	&"elf": {"id": &"elf", "name": "Vaelin", "blurb": "Tall, long-eared and long in memory. They hear the Knell a full day before it tolls.",
		"mods": [{"stat": &"move_speed", "op": "inc", "value": 0.06}, {"stat": &"crit_chance", "op": "flat", "value": 0.05}, {"stat": &"dodge_cost", "op": "inc", "value": -0.1}],
		"flags": {}, "model": "elf", "scale": 1.06},
	&"dwarf": {"id": &"dwarf", "name": "Durnhald", "blurb": "Broad, short, and hard to move in every sense. Their holds flooded last, since they had the best doors.",
		"mods": [{"stat": &"armor", "op": "inc", "value": 0.12}, {"stat": &"poise", "op": "inc", "value": 0.25}, {"stat": &"flask_power", "op": "inc", "value": 0.15}],
		"flags": {}, "model": "dwarf", "scale": 0.82},
	&"stoneborn": {"id": &"stoneborn", "name": "Graveling", "blurb": "Stone that learned to stand. The sea wore them smooth, and they have not forgiven it.",
		"mods": [{"stat": &"physical_resist", "op": "flat", "value": 0.08}], "flags": {&"bleed_immune": 1, &"dodge_recovery": 0.05}, "model": "stoneborn", "scale": 1.1},
	&"fenn": {"id": &"fenn", "name": "Marsh-folk", "blurb": "Hunched, finned and patient. When the water came they simply went on with their day.",
		"mods": [{"stat": &"poison_resist", "op": "flat", "value": 0.3}, {"stat": &"frost_resist", "op": "flat", "value": 0.3}, {"stat": &"health_regen", "op": "flat", "value": 1}],
		"flags": {&"rest_regen": 1.0}, "model": "fenn", "scale": 0.94},
	&"ashkin": {"id": &"ashkin", "name": "Ashkin", "blurb": "Horned, with embers in the vein. They burn hottest when there is least left to burn.",
		"mods": [{"stat": &"fire_damage", "op": "inc", "value": 0.1}], "flags": {&"low_health_damage": 0.06}, "model": "ashkin", "scale": 1.03},
}
