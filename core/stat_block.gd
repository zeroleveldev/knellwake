class_name StatBlock
extends RefCounted
## value = (base + flat) * (1 + inc) * product(1 + more)

const STATS: Dictionary[StringName, String] = {
	&"might": "Might", &"grace": "Grace", &"wit": "Wit", &"vigor": "Vigor",
	&"max_health": "Maximum Health", &"health_regen": "Health per Second",
	&"max_stamina": "Maximum Stamina", &"stamina_regen": "Stamina per Second",
	&"max_resource": "Maximum Resource", &"resource_regen": "Resource per Second", &"resource_gain": "Resource Gained",
	&"damage": "Damage", &"melee_damage": "Melee Damage", &"ranged_damage": "Ranged Damage", &"spell_damage": "Spell Damage",
	&"weapon_damage": "Weapon Damage",
	&"physical_damage": "Physical Damage", &"fire_damage": "Fire Damage", &"frost_damage": "Frost Damage",
	&"storm_damage": "Storm Damage", &"poison_damage": "Poison Damage", &"radiant_damage": "Radiant Damage", &"hollow_damage": "Hollow Damage",
	&"crit_chance": "Critical Chance", &"crit_damage": "Critical Damage",
	&"attack_speed": "Attack Speed", &"cast_speed": "Cast Speed", &"move_speed": "Movement Speed",
	&"cooldown_rate": "Cooldown Recovery", &"cost_reduction": "Reduced Costs",
	&"armor": "Armour", &"poise": "Poise", &"poise_damage": "Stagger Damage",
	&"physical_resist": "Physical Resistance", &"fire_resist": "Fire Resistance", &"frost_resist": "Frost Resistance",
	&"storm_resist": "Storm Resistance", &"poison_resist": "Poison Resistance", &"radiant_resist": "Radiant Resistance", &"hollow_resist": "Hollow Resistance",
	&"block_power": "Block Strength", &"dodge_cost": "Dodge Cost", &"life_on_hit": "Life on Hit", &"life_on_kill": "Life on Kill", &"life_steal": "Life Steal",
	&"status_chance": "Status Chance", &"status_power": "Status Potency", &"status_duration": "Status Duration",
	&"area": "Area of Effect", &"heal_power": "Healing", &"flask_power": "Flask Healing",
	&"summon_damage": "Companion Damage", &"summon_duration": "Companion Duration",
	&"xp_gain": "Experience Gained", &"loot_quantity": "Item Quantity", &"loot_rarity": "Item Rarity", &"gold_find": "Tolls Found",
	&"mount_speed": "Mount Speed",
}

var base: Dictionary[StringName, float] = {}
var _flat: Dictionary[StringName, float] = {}
var _inc: Dictionary[StringName, float] = {}
var _more: Dictionary[StringName, float] = {}


func clear() -> void:
	base.clear()
	clear_mods()


func clear_mods() -> void:
	_flat.clear()
	_inc.clear()
	_more.clear()


func set_base(stat: StringName, v: float) -> void:
	base[stat] = v


func add_base(stat: StringName, v: float) -> void:
	base[stat] = base.get(stat, 0.0) + v


func add_mod(mod: Dictionary, times := 1.0) -> void:
	add(StringName(mod.stat), String(mod.op), float(mod.value) * times)


func add(stat: StringName, op: String, v: float) -> void:
	assert(STATS.has(stat), "unknown stat %s" % stat)
	match op:
		"flat": _flat[stat] = _flat.get(stat, 0.0) + v
		"inc": _inc[stat] = _inc.get(stat, 0.0) + v
		"more": _more[stat] = _more.get(stat, 1.0) * (1.0 + v)
		_: push_error("unknown op %s" % op)


func value(stat: StringName) -> float:
	var v: float = base.get(stat, 0.0) + _flat.get(stat, 0.0)
	return v * maxf(0.0, 1.0 + _inc.get(stat, 0.0)) * _more.get(stat, 1.0)


## Multiplier for stats that have no base amount, such as fire_damage.
func mult(stat: StringName) -> float:
	return maxf(0.0, 1.0 + _flat.get(stat, 0.0) + base.get(stat, 0.0) + _inc.get(stat, 0.0)) * _more.get(stat, 1.0)


static func describe(mod: Dictionary) -> String:
	var label: String = STATS.get(StringName(mod.stat), String(mod.stat))
	var v := float(mod.value)
	match String(mod.op):
		"inc": return "%+d%% %s" % [roundi(v * 100.0), label]
		"more": return "%d%% %s %s" % [roundi(absf(v) * 100.0), "more" if v >= 0.0 else "less", label]
	if absf(v) < 1.0 and v != 0.0:
		return "%+.1f%% %s" % [v * 100.0, label]
	return "%+d %s" % [roundi(v), label]
