class_name ItemText
extends RefCounted
## Words about items: names, colours, the full card, costs.

const TYPE_NAMES := {&"dagger": "Dagger", &"sword": "Sword", &"mace": "Mace", &"greatsword": "Greatsword", &"greataxe": "Greataxe", &"staff": "Staff", &"bow": "Bow", &"shield": "Shield", &"focus": "Focus",
	&"consumable": "Consumable", &"material": "Smithing material", &"currency": "Currency", &"ring": "Ring", &"amulet": "Amulet"}


static func base(item: Dictionary) -> Dictionary:
	return DB.item_base(StringName(item.base))


static func color(item: Dictionary) -> Color:
	var b := base(item)
	if String(b.slot) == "":
		return UiStyle.BONE
	return Loot.RARITY_COLORS.get(StringName(item.get("rarity", &"common")), UiStyle.BONE)


static func title(item: Dictionary) -> String:
	var up := int(item.get("upgrade", 0))
	var out: String = item.get("name", base(item).name)
	if up > 0:
		out += " +%d" % up
	if int(item.get("qty", 1)) > 1:
		out += " x%d" % int(item.qty)
	return out


static func kind(item: Dictionary) -> String:
	var b := base(item)
	var t := StringName(b.type)
	var what: String = TYPE_NAMES.get(t, "")
	if b.has("armor_weight"):
		what = "%s %s armour" % [String(b.armor_weight).capitalize(), String(StatView.GEAR_SLOTS[StringName(b.slot)]).to_lower()]
	if String(b.slot) == "":
		return what
	if t in CharacterData.TWO_HANDED:
		what += " (two hands)"
	return "%s %s" % [Loot.RARITY_NAMES[StringName(item.rarity)], what.left(1).to_lower() + what.substr(1)]


static func damage(item: Dictionary) -> float:
	return float(base(item).get("damage", 0.0)) * CharacterData.ilvl_mult(int(item.ilvl)) * CharacterData.upgrade_mult(item)


static func armor(item: Dictionary) -> float:
	return float(base(item).get("armor", 0.0)) * CharacterData.ilvl_mult(int(item.ilvl)) * CharacterData.upgrade_mult(item)


## Why this character cannot wear it, or "".
static func refusal(item: Dictionary, c: CharacterData) -> String:
	var b := base(item)
	if String(b.slot) == "":
		return ""
	if String(b.slot) in ["main_hand", "off_hand"] and not (StringName(b.type) in DB.cls(c.cls).weapons):
		return "A %s cannot use this." % DB.cls(c.cls).name
	if int(b.get("req_level", 1)) > c.level:
		return "Needs level %d." % int(b.req_level)
	return ""


## The whole card as BBCode. `worn` leaves out the comparison.
static func card(item: Dictionary, c: CharacterData, worn := false, slot := &"") -> String:
	var b := base(item)
	var out := PackedStringArray()
	out.append("[font_size=20]%s[/font_size]" % UiStyle.tag(title(item), color(item)))
	out.append(UiStyle.tag(kind(item) + ("" if String(b.slot) == "" else "   Item level %d" % int(item.ilvl)), UiStyle.DIM))
	if b.has("damage"):
		out.append("%s damage   %.2f attacks per second" % [UiStyle.tag(UiStyle.number(damage(item)), Color.WHITE), float(b.speed)])
	if b.has("armor"):
		out.append("%s armour" % UiStyle.tag(UiStyle.number(armor(item)), Color.WHITE))
	for m: Dictionary in b.get("mods", []):
		out.append(StatBlock.describe(m))
	for a: Dictionary in item.get("affixes", []):
		out.append(UiStyle.tag(StatBlock.describe(a), Color("9fc4ea")))
	if item.get("relic", &"") != &"":
		var r := DB.relic(item.relic)
		out.append(UiStyle.tag(r.desc, UiStyle.VERDIGRIS))
		out.append("[i]%s[/i]" % UiStyle.tag(r.lore, UiStyle.DIM))
	if b.has("use"):
		out.append(use_text(b.use))
	if b.has("desc"):
		out.append("[i]%s[/i]" % UiStyle.tag(b.desc, UiStyle.DIM))
	if c == null or String(b.slot) == "":
		return "\n".join(out)
	var no := refusal(item, c)
	if no != "":
		out.append(UiStyle.tag(no, UiStyle.BAD))
	elif not worn:
		out.append(comparison(item, c, slot))
	return "\n".join(out)


static func comparison(item: Dictionary, c: CharacterData, slot := &"") -> String:
	var target := slot if slot != &"" else c.slot_for(item)
	var old: Dictionary = c.equipment.get(target, {})
	var head := "\n" + UiStyle.tag("In place of %s" % title(old) if not old.is_empty() else "Nothing worn there now", UiStyle.BRASS)
	var rows := StatView.compare(c, item, slot)
	var out := PackedStringArray([head])
	for r: Array in rows.slice(0, 12):
		out.append("%s %s" % [UiStyle.tag(r[1], UiStyle.VERDIGRIS if r[2] else UiStyle.BAD), r[0]])
	if rows.is_empty():
		out.append("No difference in numbers.")
	for other: StringName in [&"off_hand", &"main_hand"]:
		var lost: bool = c.equipment.has(other) and other != target and (target == &"main_hand" and c.weapon_type_of(item) in CharacterData.TWO_HANDED or target == &"off_hand" and c.weapon_type() in CharacterData.TWO_HANDED)
		if lost and target != other and target in [&"main_hand", &"off_hand"]:
			out.append(UiStyle.tag("Also takes off %s." % title(c.equipment[other]), UiStyle.BAD))
	return "\n".join(out)


static func use_text(use: Dictionary) -> String:
	var out := PackedStringArray()
	if use.has("heal"):
		out.append("Restores %d%% of your health." % roundi(float(use.heal) * 100.0))
	if use.has("resource"):
		out.append("Restores %d%% of your resource." % roundi(float(use.resource) * 100.0))
	if use.has("mods"):
		var m := PackedStringArray()
		for x: Dictionary in use.mods:
			m.append(StatBlock.describe(x))
		out.append("%s for %s." % [", ".join(m), duration(float(use.get("duration", 0.0)))])
	return " ".join(out)


static func duration(seconds: float) -> String:
	if seconds >= 120.0:
		return "%d min" % roundi(seconds / 60.0)
	return "%s s" % String.num(seconds, 1).trim_suffix(".0")


## "120 Tolls, 8 Shards, 1 Bell Bronze", red where the purse falls short.
static func cost(price: Dictionary, c: CharacterData) -> String:
	var parts := PackedStringArray()
	if int(price.tolls) > 0:
		parts.append(UiStyle.tag("%s Tolls" % UiStyle.number(price.tolls), UiStyle.BONE if c.tolls >= int(price.tolls) else UiStyle.BAD))
	if int(price.shards) > 0:
		parts.append(UiStyle.tag("%s Shards" % UiStyle.number(price.shards), UiStyle.BONE if c.shards >= int(price.shards) else UiStyle.BAD))
	for m: StringName in price.materials:
		var have := Crafting.material_count(c, m)
		parts.append(UiStyle.tag("%d %s (have %d)" % [int(price.materials[m]), DB.item_base(m).name, have], UiStyle.BONE if have >= int(price.materials[m]) else UiStyle.BAD))
	return ", ".join(parts)
