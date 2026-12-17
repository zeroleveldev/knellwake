class_name BossKits
extends RefCounted
## What a boss does beyond its data row. Keys per boss id:
##  intro      seconds of invulnerable entrance       leash   metres from home before it gives up
##  phases     one entry per phase: {speed, haste, enter: attack run on entry, hazards: [attack with cooldown]}
## Hazards run by themselves during the phase, on top of the boss's own attacks (same attack schema as data/enemies.gd).
## ROWS holds a fallback row for use before data/enemies.gd has the boss.

const P := &"physical"
const KITS := {
	&"hroda": {"intro": 2.4, "leash": 45.0, "phases": [
		{"speed": 1.0, "haste": 0.0},
		{"speed": 1.12, "haste": 0.08, "enter": {"id": &"k_wake", "anim": "", "kind": "nova", "radius": 12.0, "range": 12.0, "wave_time": 0.9, "windup": 0.0, "active": 0.1, "recover": 0.0, "power": 0.8, "damage_type": P, "poise": 40, "knockback": 8.0, "cooldown": 1.0, "telegraph": "none"},
			"hazards": [{"id": &"k_roots", "anim": "", "kind": "ground_aoe", "range": 22.0, "radius": 2.2, "delay": 1.0, "duration": 0.0, "windup": 0.0, "active": 0.1, "recover": 0.0, "power": 0.8, "damage_type": P, "poise": 30, "cooldown": 8.0, "telegraph": "circle", "repeat": 2, "repeat_gap": 0.55}]},
		{"speed": 1.28, "haste": 0.2, "enter": {"id": &"k_howl", "anim": "", "kind": "nova", "radius": 16.0, "range": 16.0, "wave_time": 1.2, "windup": 0.0, "active": 0.1, "recover": 0.0, "power": 1.1, "damage_type": P, "poise": 60, "knockback": 10.0, "cooldown": 1.0, "telegraph": "none"},
			"hazards": [{"id": &"k_rings", "anim": "", "kind": "nova", "range": 30.0, "radius": 18.0, "wave_time": 1.7, "windup": 0.9, "active": 0.1, "recover": 0.0, "power": 0.9, "damage_type": &"poison", "poise": 25, "cooldown": 9.0, "telegraph": "glint", "status": {"id": &"poison", "duration": 4.0, "potency": 0.1}},
				{"id": &"k_thicket", "anim": "", "kind": "ground_aoe", "range": 22.0, "radius": 2.6, "delay": 0.9, "duration": 5.0, "tick": 0.5, "windup": 0.0, "active": 0.1, "recover": 0.0, "power": 0.2, "damage_type": &"poison", "poise": 2, "cooldown": 7.0, "telegraph": "circle"}]}]},
}
const ROWS := {
	&"hroda": {"id": &"hroda", "name": "Hroda", "title": "The Antlered Warden", "family": &"boss", "biome": &"gloamwood", "model": "hroda", "rig": "boss", "scale": 1.0, "tier": "boss",
		"health": 1150, "damage": 15, "armor": 10, "poise": 170, "speed": 4.4, "xp": 420, "ai": "boss", "resist": {&"fire": -0.2, &"poison": 0.3}, "loot": &"boss", "sounds": "hroda",
		"phases": [
			{"at": 1.0, "attacks": [&"antler_sweep", &"gore", &"root_line"], "line": "The wood was promised quiet."},
			{"at": 0.65, "attacks": [&"antler_sweep", &"gore", &"root_line", &"call_pack", &"rear_and_fall"], "line": "Then bury it with me."},
			{"at": 0.3, "attacks": [&"antler_sweep", &"gore_thrice", &"rear_and_fall", &"root_ring"], "line": ""}],
		"attacks": [
			{"id": &"antler_sweep", "anim": "boss_sweep", "kind": "melee_arc", "range": 4.2, "angle": 180, "windup": 0.9, "active": 0.3, "recover": 0.9, "power": 1.2, "damage_type": P, "cooldown": 2.6, "weight": 4, "telegraph": "none", "knockback": 5.0, "poise": 30},
			{"id": &"gore", "anim": "boss_charge", "kind": "dash_strike", "range": 14.0, "distance": 14.0, "width": 2.4, "windup": 1.1, "active": 0.6, "recover": 1.4, "power": 1.7, "damage_type": P, "cooldown": 7.0, "weight": 3, "telegraph": "line", "knockback": 9.0, "poise": 50},
			{"id": &"root_line", "anim": "boss_cast", "kind": "ground_aoe", "range": 16.0, "radius": 2.4, "delay": 0.8, "duration": 0.0, "windup": 1.0, "active": 0.2, "recover": 0.8, "power": 1.1, "damage_type": P, "cooldown": 6.0, "weight": 3, "telegraph": "circle", "repeat": 2},
			{"id": &"call_pack", "anim": "boss_roar", "kind": "summon", "range": 30.0, "unit": &"gloam_wolf", "duration": 60.0, "count": 3, "windup": 1.4, "active": 0.2, "recover": 0.8, "power": 0.0, "damage_type": P, "cooldown": 34.0, "weight": 2, "telegraph": "none"},
			{"id": &"rear_and_fall", "anim": "boss_slam", "kind": "nova", "range": 6.0, "radius": 6.0, "windup": 1.3, "active": 0.2, "recover": 1.5, "power": 1.8, "damage_type": P, "cooldown": 9.0, "weight": 3, "telegraph": "circle", "poise": 60},
			{"id": &"gore_thrice", "anim": "boss_charge", "kind": "dash_strike", "range": 14.0, "distance": 14.0, "width": 2.4, "windup": 0.8, "active": 0.5, "recover": 1.8, "power": 1.3, "damage_type": P, "cooldown": 10.0, "weight": 4, "telegraph": "line", "repeat": 2, "knockback": 7.0, "poise": 40},
			{"id": &"root_ring", "anim": "boss_cast", "kind": "ground_aoe", "range": 20.0, "radius": 5.0, "delay": 1.0, "duration": 6.0, "tick": 0.5, "windup": 1.2, "active": 0.2, "recover": 1.0, "power": 0.3, "damage_type": &"poison", "cooldown": 14.0, "weight": 2, "telegraph": "circle"}]},
}


## The boss row from the tables, or the fallback above.
static func row(id: StringName) -> Dictionary:
	return DB.Enemies.ALL[id] if DB.Enemies.ALL.has(id) else ROWS.get(id, {})
