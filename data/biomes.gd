extends RefCounted
## Gameplay facts only; looks belong to world/. enemies: family -> spawn weight. Enemy ids come from Enemies.ALL by family and
## spawn_weight (see pick_enemy). events: id in events.gd -> weight, merged over EVENT_DEFAULTS.
const Enemies := preload("res://data/enemies.gd")
const Curves := preload("res://data/curves.gd")
const ORDER: Array[StringName] = [&"gloamwood", &"mirefen", &"saltbone", &"hoarpeaks", &"cinderreach", &"glasswild"]
const ALL := {
	&"gloamwood": {"id": &"gloamwood", "name": "The Gloamwood", "levels": [1, 7], "music": &"gloamwood", "boss": &"hroda", "clapper": "the Oaken Clapper", "line": "The trees are older than the sea, and say so.",
		"enemies": {&"wolf": 4, &"rootbound": 3, &"brigand": 3}, "rares": [&"rare_greywhistle", &"rare_hollin", &"rare_peg_marrow"], "events": {&"hunting_pack": 3, &"tolling_rift": 1}, "danger": &"none"},
	&"mirefen": {"id": &"mirefen", "name": "Mirefen", "levels": [6, 13], "music": &"mirefen", "boss": &"sallow", "clapper": "the Reed Clapper", "line": "The lanterns move. The people carrying them do not.",
		"enemies": {&"drowned": 4, &"spitter": 3, &"wisp": 2}, "rares": [&"rare_lockmaster", &"rare_gulp"], "events": {&"lost_traveller": 3, &"cursed_chest": 2}, "danger": &"deep_water"},
	&"saltbone": {"id": &"saltbone", "name": "The Saltbone Reach", "levels": [12, 19], "music": &"saltbone", "boss": &"azhkarat", "clapper": "the Bone Clapper", "line": "What the sea left behind, and what left with it.",
		"enemies": {&"scarab": 3, &"reaver": 4, &"sentinel": 2}, "rares": [&"rare_tessarid", &"rare_sabbeth"], "events": {&"caravan": 3, &"treasure_runner": 2}, "danger": &"salt_storm"},
	&"hoarpeaks": {"id": &"hoarpeaks", "name": "The Hoarpeaks", "levels": [18, 25], "music": &"hoarpeaks", "boss": &"jorund", "clapper": "the Iron Clapper", "line": "The forts still face outward. Nothing is left behind them.",
		"enemies": {&"rime_wolf": 4, &"revenant": 4, &"ice_golem": 2}, "rares": [&"rare_whitemaw", &"rare_edrik"], "events": {&"duelist": 3, &"hunting_pack": 2}, "danger": &"cold"},
	&"cinderreach": {"id": &"cinderreach", "name": "Cinderreach", "levels": [23, 30], "music": &"cinderreach", "boss": &"vharn", "clapper": "the Slag Clapper", "line": "They prayed for warmth. Somebody was listening.",
		"enemies": {&"cinder_hound": 4, &"ashen": 4, &"brute": 2}, "rares": [&"rare_kettle", &"rare_marshal_orn"], "events": {&"starfall": 2, &"tolling_rift": 3}, "danger": &"lava"},
	&"glasswild": {"id": &"glasswild", "name": "The Glasswild", "levels": [27, 30], "music": &"glasswild", "boss": &"osmerath", "clapper": "", "line": "It hums at the pitch of the bell that is not ringing.",
		"enemies": {&"shardling": 4, &"mirror_knight": 4, &"wyrmlet": 3}, "rares": [&"rare_ilvane", &"rare_chorister"], "events": {&"starfall": 4, &"duelist": 2}, "danger": &"none"},
}
const EVENT_DEFAULTS := {&"ambush": 3, &"caravan": 1, &"wandering_rare": 2, &"tolling_rift": 1, &"cursed_chest": 1, &"duelist": 1, &"treasure_runner": 1, &"starfall": 1, &"lost_traveller": 1, &"hunting_pack": 1}
## Experience for exploration, as a share of the level's requirement (CharacterData.xp_to_next).
const DISCOVERY_XP := {&"waybell": 0.035, &"settlement": 0.04, &"ruin": 0.018, &"shrine": 0.018, &"camp": 0.018, &"cache": 0.01, &"vault": 0.03, &"barrow": 0.03,
	&"secret": 0.02, &"inscription": 0.008, &"dungeon": 0.03, &"dungeon_clear": 0.13, &"warden": 0.03, &"landmark": 0.018, &"biome": 0.06}


static func discovery_xp(kind: StringName, level: int) -> int:
	return roundi(Curves.xp_to_next(mini(level, Curves.MAX_LEVEL - 1)) * float(DISCOVERY_XP.get(kind, 0.01)))


static func event_weights(biome: StringName) -> Dictionary:
	return EVENT_DEFAULTS.merged(ALL[biome].events, true)


## A normal (or elite) enemy id for a spawn point. Returns &"" only for an unknown biome.
static func pick_enemy(biome: StringName, rng: RandomNumberGenerator, tier := "normal") -> StringName:
	if not ALL.has(biome):
		return &""
	var families: Dictionary = ALL[biome].enemies
	var family: StringName = families.keys()[rng.rand_weighted(PackedFloat32Array(families.values()))]
	var ids: Array[StringName] = []
	var weights := PackedFloat32Array()
	for id: StringName in Enemies.ALL:
		var e: Dictionary = Enemies.ALL[id]
		if e.family == family and e.biome == biome and e.tier == tier and int(e.spawn_weight) > 0:
			ids.append(id)
			weights.append(float(e.spawn_weight))
	return ids[rng.rand_weighted(weights)]
