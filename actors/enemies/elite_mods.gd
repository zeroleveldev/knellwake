class_name EliteMods
extends RefCounted
## Elite modifiers, all data. Every one has a colour (edge glow) and shows its behaviour in the world.
##  mods      stat modifiers               immune   status ids that cannot apply
##  attacks   extra attacks fired between blows (data/enemies.gd attack schema)
##  shield    fraction of health as a ward that regrows after `shield_delay` s without damage
##  on_hit    status put on whoever the elite strikes   reflect  share of melee damage returned
##  on_death  attack run from the corpse (with its own delay)   split  copies spawned on death, at half size
##  blink     seconds between short teleports while fighting     trail  ground left behind while moving
##  aura      {radius, mods} buff given to nearby allies          wounded  damage gained as health falls
## Tables in data/enemies.gd MODIFIERS use the same keys and are merged in by all().

const ALL := {
	&"volatile": {"name": "Volatile", "desc": "Bursts a moment after death.", "color": Color("ff7a2a"),
		"on_death": {"id": &"e_volatile", "kind": "ground_aoe", "range": 0.0, "radius": 4.2, "delay": 1.1, "duration": 0.0, "power": 2.2, "damage_type": &"fire", "poise": 40, "knockback": 7.0}},
	&"warded": {"name": "Warded", "desc": "A ward absorbs damage and regrows.", "color": Color("4fd6b0"), "shield": 0.35, "shield_delay": 6.0},
	&"hastened": {"name": "Hastened", "desc": "Moves and strikes faster.", "color": Color("ffe14a"), "mods": [{"stat": &"move_speed", "op": "inc", "value": 0.3}, {"stat": &"attack_speed", "op": "inc", "value": 0.28}]},
	&"vampiric": {"name": "Vampiric", "desc": "Heals from the wounds it makes.", "color": Color("d8203a"), "mods": [{"stat": &"life_steal", "op": "flat", "value": 2.5}]},
	&"anchored": {"name": "Anchored", "desc": "Cannot be staggered, slowed or moved.", "color": Color("8c93a8"), "immune": [&"chill", &"freeze", &"stun"], "anchored": true, "mods": [{"stat": &"armor", "op": "more", "value": 0.4}]},
	&"rimed": {"name": "Rimed", "desc": "Its blows chill, and frost rings spread from it.", "color": Color("8fd8ff"), "immune": [&"chill", &"freeze"], "on_hit": {"id": &"chill", "duration": 5.0},
		"attacks": [{"id": &"e_rimed", "anim": "", "kind": "nova", "range": 9.0, "radius": 8.0, "wave_time": 1.1, "windup": 0.8, "active": 0.1, "recover": 0.0, "power": 0.6, "damage_type": &"frost", "cooldown": 9.0, "weight": 1, "telegraph": "glint", "status": {"id": &"chill", "duration": 5.0}}]},
	&"emberwake": {"name": "Emberwake", "desc": "Leaves burning ground where it walks.", "color": Color("ff4a1a"), "immune": [&"burn"], "trail": {"radius": 1.3, "duration": 3.5, "power": 0.5, "damage_type": &"fire"}},
	&"stormbound": {"name": "Stormbound", "desc": "Lightning falls around its prey.", "color": Color("b9a3ff"), "immune": [&"shock"],
		"attacks": [{"id": &"e_storm", "anim": "", "kind": "ground_aoe", "range": 16.0, "radius": 1.9, "delay": 0.85, "duration": 0.0, "windup": 0.0, "active": 0.1, "recover": 0.0, "power": 0.9, "damage_type": &"storm", "cooldown": 6.0, "weight": 1, "telegraph": "circle", "repeat": 2, "status": {"id": &"shock", "duration": 4.0}}]},
	&"legion": {"name": "Legion", "desc": "Splits in two when slain.", "color": Color("9bd14a"), "split": 2},
	&"thornhide": {"name": "Thornhide", "desc": "Returns part of every melee blow.", "color": Color("6fae3a"), "reflect": 0.12},
	&"fadestep": {"name": "Fadestep", "desc": "Slips behind its prey.", "color": Color("7a5cff"), "blink": 5.5},
	&"tolling": {"name": "Tolling", "desc": "Emboldens every ally near it.", "color": Color("ffd98a"), "aura": {"radius": 9.0, "mods": [{"stat": &"damage", "op": "inc", "value": 0.25}, {"stat": &"move_speed", "op": "inc", "value": 0.12}]}},
}
const DATA_COLORS := {&"swollen": Color("b08d4c"), &"hasty": Color("ffe14a"), &"plated": Color("a9adb8"), &"kindled": Color("ff7a2a"), &"rimebound": Color("8fd8ff"),
	&"forked": Color("b9a3ff"), &"leeching": Color("d8203a"), &"hallowed": Color("ffe9a0"), &"mourned": Color("7a5cff")}
## Pairs that would be unfair or redundant together.
const CLASH := [[&"hastened", &"hasty"], [&"vampiric", &"leeching"], [&"rimed", &"rimebound"], [&"stormbound", &"forked"], [&"emberwake", &"kindled"], [&"anchored", &"plated"], [&"warded", &"vampiric"], [&"fadestep", &"hastened"], [&"swollen", &"warded"]]

static var _all: Dictionary = {}


static func all() -> Dictionary:
	if _all.is_empty():
		for id: StringName in ALL:
			_all[id] = ALL[id]
		var extra: Variant = (DB.Enemies as GDScript).get_script_constant_map().get("MODIFIERS")
		if extra is Dictionary:
			for id: Variant in extra:
				if not _all.has(StringName(id)):
					var m: Dictionary = extra[id].duplicate()
					m["color"] = m.get("color", DATA_COLORS.get(StringName(id), Color("ffd98a")))
					if StringName(id) == &"mourned":
						m["wounded"] = 0.5
						m.erase("mods")
					_all[StringName(id)] = m
	return _all


static func get_mod(id: StringName) -> Dictionary:
	return all().get(id, {})


static func pick(n: int, rng: RandomNumberGenerator = null) -> Array[StringName]:
	var out: Array[StringName] = []
	var ids := all().keys()
	for tries in 40:
		if out.size() >= n:
			break
		var id: StringName = ids[rng.randi() % ids.size() if rng else randi() % ids.size()]
		if id in out:
			continue
		var clash := false
		for c: Array in CLASH:
			if id in c and out.any(func(o: StringName) -> bool: return o in c):
				clash = true
		if not clash:
			out.append(id)
	return out
