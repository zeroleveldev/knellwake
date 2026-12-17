class_name Timing
extends RefCounted
## Attack timings in seconds: {length, hits:[t], cancel:t}. assets/anims/timing.json wins; FALLBACK covers what it lacks.
## Creature clips live in "<model>/<anim>" or plain "<anim>" entries.

const PATH := "res://assets/anims/timing.json"
const DEFAULT := [0.8, [0.36], 0.56]
## anim -> [length, hits, cancel]
const FALLBACK := {
	"attack_light_1h_1": [0.62, [0.22], 0.38], "attack_light_1h_2": [0.60, [0.20], 0.36], "attack_light_1h_3": [0.66, [0.24], 0.40], "attack_light_1h_4": [0.85, [0.34], 0.58],
	"attack_heavy_1h_1": [1.0, [0.46], 0.70], "attack_heavy_1h_2": [1.05, [0.44], 0.74],
	"attack_light_2h_1": [0.95, [0.38], 0.60], "attack_light_2h_2": [0.92, [0.36], 0.58], "attack_light_2h_3": [1.15, [0.50], 0.78],
	"attack_heavy_2h_1": [1.40, [0.68], 1.0], "attack_heavy_2h_2": [1.50, [0.50, 0.86], 1.12],
	"attack_light_dagger_1": [0.42, [0.13], 0.23], "attack_light_dagger_2": [0.40, [0.12], 0.22], "attack_light_dagger_3": [0.44, [0.12, 0.22], 0.30],
	"attack_light_dagger_4": [0.42, [0.13], 0.23], "attack_light_dagger_5": [0.62, [0.20, 0.30], 0.42],
	"attack_heavy_dagger_1": [0.78, [0.34], 0.52], "attack_heavy_dagger_2": [0.85, [0.26, 0.36, 0.46], 0.60],
	"attack_light_staff_1": [0.62, [0.24], 0.38], "attack_light_staff_2": [0.60, [0.22], 0.36], "attack_light_staff_3": [0.85, [0.36], 0.56], "attack_heavy_staff_1": [1.15, [0.62], 0.84],
	"bow_draw": [0.55, [0.5], 0.5], "bow_release": [0.40, [0.04], 0.20], "bow_heavy_release": [0.60, [0.05], 0.36],
	"cast_forward": [0.75, [0.30], 0.48], "cast_up": [0.85, [0.38], 0.56], "cast_ground": [0.95, [0.44], 0.64], "cast_self": [0.75, [0.30], 0.46], "cast_channel": [1.0, [0.2], 0.4],
	"dash_strike": [0.75, [0.18], 0.52], "spin_attack": [0.70, [0.18, 0.40], 0.54], "leap": [0.80, [0.55], 0.64], "leap_slam": [1.05, [0.58], 0.80],
	"throw": [0.70, [0.30], 0.46], "shout": [1.0, [0.35], 0.60], "summon": [1.0, [0.50], 0.70],
	"dodge_f": [0.62, [], 0.40], "dodge_b": [0.58, [], 0.38], "dodge_l": [0.60, [], 0.38], "dodge_r": [0.60, [], 0.38],
	"parry": [0.45, [0.08], 0.25], "guard_break": [1.1, [], 0.9], "stagger": [0.9, [], 0.7], "hit_f": [0.4, [], 0.25], "hit_b": [0.4, [], 0.25], "block_hit": [0.35, [], 0.2],
	"knockdown": [0.9, [], 0.9], "get_up": [0.8, [], 0.6], "death": [1.6, [], 1.6], "death_2": [1.6, [], 1.6], "land": [0.35, [], 0.12], "jump": [0.45, [], 0.2],
	"interact": [0.9, [0.4], 0.6], "pickup": [0.8, [0.35], 0.5], "drink": [1.1, [0.62], 0.85], "mount": [0.8, [0.6], 0.7], "dismount": [0.7, [0.5], 0.55], "cheer": [2.0, [], 1.0],
	"enemy_slash_1": [1.1, [0.55], 0.8], "enemy_slash_2": [1.1, [0.55], 0.8], "enemy_slash_3": [1.2, [0.5, 0.8], 0.95], "enemy_overhead": [1.4, [0.75], 1.0],
	"enemy_thrust": [1.1, [0.55], 0.8], "enemy_sweep": [1.3, [0.65], 0.95], "enemy_cast": [1.3, [0.7], 0.9], "enemy_shoot": [1.3, [0.8], 1.0],
	"attack_1": [1.0, [0.45], 0.7], "attack_2": [1.2, [0.6], 0.9], "attack_3": [1.4, [0.8], 1.0], "hit": [0.4, [], 0.25], "howl": [1.5, [0.5], 1.2],
}
static var _table: Dictionary[StringName, Dictionary] = {}
static var _json: Variant = null


## Cached; treat the result as read-only.
static func of(anim: StringName, model := &"") -> Dictionary:
	var key := StringName("%s/%s" % [model, anim]) if model != &"" else anim
	if _table.has(key):
		return _table[key]
	if _json == null:
		_json = {}
		if FileAccess.file_exists(PATH):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if parsed is Dictionary:
				_json = parsed
	var f: Array = FALLBACK.get(String(anim), DEFAULT)
	var t := {"length": float(f[0]), "hits": f[1], "cancel": float(f[2])}
	var j: Variant = _json.get(String(key), _json.get(String(anim)))
	if model != &"" and _json.get(String(model)) is Dictionary and _json[String(model)].get(String(anim)) is Dictionary:
		j = _json[String(model)][String(anim)]
	if j is Dictionary:
		t.length = maxf(0.05, float(j.get("length", t.length)))
		t.hits = j.get("hits", []) if j.get("hits") is Array else []
		t.cancel = clampf(float(j.get("cancel", t.length * 0.7)), 0.0, t.length)
	_table[key] = t
	return t


## First hit frame, or a believable moment when the clip declares none.
static func hit_time(anim: StringName, model := &"") -> float:
	var t := of(anim, model)
	return float(t.hits[0]) if not t.hits.is_empty() else float(t.length) * 0.4


## Extra metadata from timing.json, such as the ground speed of a gait clip.
static func meta(anim: StringName, model: StringName, key: StringName, fallback: Variant) -> Variant:
	of(anim)
	for k: String in [String(model) + "/" + String(anim), String(anim)]:
		var j: Variant = _json.get(k)
		if j is Dictionary and j.has(String(key)):
			return j[String(key)]
	return fallback
