class_name BuffInfo
extends RefCounted
## Statuses and timed effects on an actor, as the interface shows them.

const STATUS := {
	&"burn": ["Burning", "Fire damage over time.", Color("ff8a2e")], &"chill": ["Chilled", "Each stack slows by 10%. Five stacks freeze.", Color("8fd8ff")], &"freeze": ["Frozen", "Cannot move or act.", Color("c4ecff")],
	&"shock": ["Shocked", "Takes 20% more damage.", Color("b9a3ff")], &"poison": ["Poisoned", "Poison damage over time, stacking.", Color("9bd14a")], &"bleed": ["Bleeding", "Physical damage over time, stacking.", Color("d8453c")],
	&"sunder": ["Sundered", "Armour counts for 40% less.", Color("d0a060")], &"stun": ["Stunned", "Cannot act.", Color("ffe9a0")], &"mark": ["Marked", "Hits are 10% more likely to be critical.", Color("ff6a5a")],
}


## [{id, name, desc, icon, color, good, time, duration, stacks}]
static func list(p: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c := Combatant.of(p)
	for id: StringName in c.statuses:
		var s: Dictionary = c.statuses[id]
		var row: Array = STATUS[id]
		out.append({"id": id, "name": row[0], "desc": row[1], "icon": String(id), "color": row[2], "good": false, "time": float(s.time), "duration": maxf(4.0, float(s.time)), "stacks": int(s.stacks)})
	var stats := c.stats as ActorStats
	if stats:
		for id: StringName in stats.buffs:
			var b: Dictionary = stats.buffs[id]
			if String(id).begins_with("_"):
				continue
			var n := describe(id)
			out.append({"id": id, "name": n[0], "desc": _mods(b.mods), "icon": icon(id, String(b.icon)), "color": n[1], "good": true, "time": b.time, "duration": b.duration, "stacks": int(b.stacks)})
	return out


static func icon(id: StringName, given: String) -> String:
	id = _plain(id)
	if Glyph.has(given):
		return given
	if Glyph.has(String(id)):
		return String(id)
	return "shrine" if String(id).begins_with("shrine") else "up"


static func describe(id: StringName) -> Array:
	id = _plain(id)
	if DB.Abilities.ALL.has(id):
		var a: Dictionary = DB.Abilities.ALL[id]
		return [a.name, Fx.COLORS.get(StringName(a.damage_type), UiStyle.BONE)]
	if DB.Items.BASES.has(id):
		return [DB.Items.BASES[id].name, UiStyle.BRASS]
	var shrines: Dictionary = preload("res://data/shrines.gd").ALL
	if shrines.has(id):
		return [shrines[id].name, shrines[id].color]
	return [String(id).capitalize(), UiStyle.VERDIGRIS]


## "self_mercy" and "hot_mercy" are both parts of Mercy.
static func _plain(id: StringName) -> StringName:
	return StringName(String(id).trim_prefix("self_").trim_prefix("hot_"))


static func _mods(mods: Array) -> String:
	var out := PackedStringArray()
	for m: Dictionary in mods:
		out.append(StatBlock.describe(m))
	return ", ".join(out)
