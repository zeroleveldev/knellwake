class_name StatView
extends RefCounted
## How each stat is shown to the player, and what would change if an item were worn.

enum Kind { NUMBER, RATE, SHARE, BONUS }
## stat, how to show it, what it does in plain words
const GROUPS := [
	["Attributes", [
		[&"might", Kind.NUMBER, "Each point: 1% melee damage and 0.3 poise."],
		[&"grace", Kind.NUMBER, "Each point: 1% ranged damage and 0.1% critical chance."],
		[&"wit", Kind.NUMBER, "Each point: 1% spell damage and 0.4% resource regeneration."],
		[&"vigor", Kind.NUMBER, "Each point: 6 health and 0.4 stamina."]]],
	["Offence", [
		[&"weapon_damage", Kind.NUMBER, "Base damage of the weapon in your main hand. Abilities multiply it."],
		[&"crit_chance", Kind.SHARE, "How often a hit is critical."],
		[&"crit_damage", Kind.SHARE, "How hard a critical hit lands, compared to a normal one."],
		[&"attack_speed", Kind.BONUS, "Faster swings and shots."],
		[&"cast_speed", Kind.BONUS, "Shorter casting times."],
		[&"damage", Kind.BONUS, "All damage you deal."],
		[&"melee_damage", Kind.BONUS, "Damage of blows with a held weapon."],
		[&"ranged_damage", Kind.BONUS, "Damage of bows."],
		[&"spell_damage", Kind.BONUS, "Damage of staves and spells."],
		[&"physical_damage", Kind.BONUS, "Physical damage only."], [&"fire_damage", Kind.BONUS, "Fire damage only."], [&"frost_damage", Kind.BONUS, "Frost damage only."],
		[&"storm_damage", Kind.BONUS, "Storm damage only."], [&"poison_damage", Kind.BONUS, "Poison damage only."], [&"radiant_damage", Kind.BONUS, "Radiant damage only."], [&"hollow_damage", Kind.BONUS, "Hollow damage only."],
		[&"poise_damage", Kind.BONUS, "How quickly your hits stagger an enemy."],
		[&"status_chance", Kind.BONUS, "Burns, chills, wounds and the rest take hold more often."],
		[&"status_power", Kind.BONUS, "Damage of burns, poison and bleeding."],
		[&"status_duration", Kind.BONUS, "How long afflictions last on enemies."]]],
	["Defence", [
		[&"max_health", Kind.NUMBER, "At zero, the bell tolls for you."],
		[&"armor", Kind.NUMBER, "Lowers physical damage. Worth less against higher levels."],
		[&"poise", Kind.NUMBER, "How much you can take before you stagger."],
		[&"block_power", Kind.SHARE, "Share of damage a raised guard stops."],
		[&"physical_resist", Kind.SHARE, "Lowers physical damage after armour. 75% at most."], [&"fire_resist", Kind.SHARE, "Lowers fire damage. 75% at most."], [&"frost_resist", Kind.SHARE, "Lowers frost damage. 75% at most."],
		[&"storm_resist", Kind.SHARE, "Lowers storm damage. 75% at most."], [&"poison_resist", Kind.SHARE, "Lowers poison damage. 75% at most."], [&"radiant_resist", Kind.SHARE, "Lowers radiant damage. 75% at most."], [&"hollow_resist", Kind.SHARE, "Lowers hollow damage. 75% at most."]]],
	["Recovery", [
		[&"health_regen", Kind.RATE, "Health regained every second."],
		[&"life_on_hit", Kind.NUMBER, "Health for each enemy a blow lands on."],
		[&"life_on_kill", Kind.NUMBER, "Health for each enemy you kill."],
		[&"life_steal", Kind.SHARE, "Share of the damage you deal that returns as health."],
		[&"heal_power", Kind.BONUS, "Strength of your healing abilities."],
		[&"flask_power", Kind.BONUS, "Health from each flask."]]],
	["Stamina and resource", [
		[&"max_stamina", Kind.NUMBER, "Spent on dodging, sprinting and blocking."],
		[&"stamina_regen", Kind.RATE, "Stamina regained every second."],
		[&"dodge_cost", Kind.BONUS, "Change to the stamina a dodge costs."],
		[&"max_resource", Kind.NUMBER, "The most your class resource can hold."],
		[&"resource_regen", Kind.RATE, "Class resource regained every second."],
		[&"resource_gain", Kind.BONUS, "More resource from hits, blocks and dodges."],
		[&"cost_reduction", Kind.SHARE, "Abilities cost less."],
		[&"cooldown_rate", Kind.BONUS, "Abilities come back sooner."]]],
	["Other", [
		[&"move_speed", Kind.BONUS, "How fast you run."], [&"mount_speed", Kind.BONUS, "How fast you ride."],
		[&"area", Kind.BONUS, "Size of the ground your abilities cover."],
		[&"summon_damage", Kind.BONUS, "Damage of posts, beasts and birds that fight for you."], [&"summon_duration", Kind.BONUS, "How long they stay."],
		[&"xp_gain", Kind.BONUS, "Experience from everything."], [&"loot_quantity", Kind.BONUS, "More items drop."], [&"loot_rarity", Kind.BONUS, "Better items drop."], [&"gold_find", Kind.BONUS, "More Tolls drop."]]],
]
const GEAR_SLOTS := {&"main_hand": "Main hand", &"off_hand": "Off hand", &"head": "Head", &"chest": "Chest", &"hands": "Hands", &"legs": "Legs", &"feet": "Feet", &"amulet": "Amulet", &"ring1": "Ring", &"ring2": "Ring", &"ring": "Ring"}


static func value(c: CharacterData, stat: StringName, kind: Kind) -> float:
	match kind:
		Kind.BONUS: return c.stats.mult(stat) - 1.0
		Kind.RATE:
			if stat == &"resource_regen":
				var s := ActorStats.new()
				s.parent = c.stats
				return s.scale_from(stat, float(DB.cls(c.cls).resource.regen))
	return c.stats.value(stat)


static func text(kind: Kind, v: float) -> String:
	match kind:
		Kind.NUMBER: return UiStyle.number(v) if v >= 10.0 or is_equal_approx(v, roundf(v)) else "%.1f" % v
		Kind.RATE: return "%.1f per s" % v
		Kind.SHARE: return _percent(v)
	return ("+" if v > 0.0005 else "") + _percent(v)


static func _percent(v: float) -> String:
	var p := v * 100.0
	return ("%.1f%%" % p) if absf(p) < 10.0 and absf(p - roundf(p)) > 0.05 else "%d%%" % roundi(p)


## Average damage per second of plain light attacks, for comparing weapons. Not a promise.
static func attack_rating(c: CharacterData) -> float:
	var main: Dictionary = c.equipment.get(&"main_hand", {})
	if main.is_empty():
		return 0.0
	var b := DB.item_base(main.base)
	var school := &"spell_damage" if b.type == &"staff" else (&"ranged_damage" if b.type == &"bow" else &"melee_damage")
	var crit := clampf(c.stats.value(&"crit_chance"), 0.0, 1.0)
	var element: StringName = preload("res://data/flags.gd").ELEMENT[c.cls] if b.type == &"staff" else &"physical"
	return c.stats.value(&"weapon_damage") * float(b.get("speed", 1.0)) * c.stats.mult(&"attack_speed") * c.stats.mult(&"damage") * c.stats.mult(school) \
		* c.stats.mult(StringName(String(element) + "_damage")) * (1.0 + crit * (c.stats.value(&"crit_damage") - 1.0))


## Health counted with what armour keeps off against enemies of your own level.
static func toughness(c: CharacterData) -> float:
	return c.stats.value(&"max_health") / maxf(0.05, 1.0 - Combatant.armor_reduction(c.stats.value(&"armor"), c.level))


## Every number on the sheet, by label.
static func snapshot(c: CharacterData) -> Dictionary:
	var out := {"Damage per second": [Kind.NUMBER, attack_rating(c)], "Toughness": [Kind.NUMBER, toughness(c)]}
	for g: Array in GROUPS:
		for r: Array in g[1]:
			out[String(StatBlock.STATS[r[0]])] = [r[1], value(c, r[0], r[1])]
	return out


## What changes if the item were worn: [[label, text, better]], largest matters first. `slot` picks a ring finger.
static func compare(c: CharacterData, item: Dictionary, slot := &"") -> Array:
	var target := slot if slot != &"" else c.slot_for(item)
	var events := Events.is_blocking_signals()
	Events.set_block_signals(true) # recalculate() announces itself, and this copy is nobody's business
	var other := CharacterData.from_dict(c.to_dict())
	other.equipment = c.equipment.duplicate()
	var type := other.weapon_type_of(item)
	if target == &"main_hand" and type in CharacterData.TWO_HANDED:
		other.equipment.erase(&"off_hand")
	if target == &"off_hand" and other.weapon_type() in CharacterData.TWO_HANDED:
		other.equipment.erase(&"main_hand")
	other.equipment[target] = item
	other.recalculate()
	Events.set_block_signals(events)
	var out: Array = []
	var was := snapshot(c)
	var now := snapshot(other)
	for k: String in now:
		var kind: Kind = now[k][0]
		var d: float = now[k][1] - was[k][1]
		if absf(d) < (0.45 if kind == Kind.NUMBER else 0.0045 if kind != Kind.RATE else 0.045):
			continue
		var t := text(kind, absf(d)).trim_prefix("+")
		out.append([k, ("+" if d > 0.0 else "-") + t, (d > 0.0) != (k == StatBlock.STATS[&"dodge_cost"])])
	return out


## Only for the small arrow on a bag slot: is the item's own main number higher than what is worn?
static func looks_better(c: CharacterData, item: Dictionary) -> bool:
	if not c.can_equip(item):
		return false
	var b := DB.item_base(item.base)
	var worn: Dictionary = c.equipment.get(c.slot_for(item), {})
	if worn.is_empty():
		return not (StringName(b.slot) == &"off_hand" and c.weapon_type() in CharacterData.TWO_HANDED)
	return _worth(item) > _worth(worn) * 1.04


static func _worth(item: Dictionary) -> float:
	var b := DB.item_base(item.base)
	var main := (float(b.get("damage", 0.0)) * float(b.get("speed", 1.0)) + float(b.get("armor", 0.0))) * CharacterData.ilvl_mult(int(item.ilvl)) * CharacterData.upgrade_mult(item)
	return (main if main > 0.0 else 10.0 * CharacterData.ilvl_mult(int(item.ilvl))) * (1.0 + 0.08 * item.affixes.size() + (0.3 if item.get("relic", &"") != &"" else 0.0))
