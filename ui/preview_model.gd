class_name PreviewModel
extends RefCounted
## A posed, dressed character for menus.

static func build(race: StringName, cls: StringName) -> Node3D:
	var holder := Node3D.new()
	var v := CharacterVisual.new()
	holder.add_child(v)
	var r := DB.race(race)
	v.ready.connect(func() -> void:
		v.setup("characters/" + String(r.model), String(r.model), "humanoid", float(r.get("scale", 1.0)))
		var weight := "light"
		for id: Variant in DB.cls(cls).start_items:
			var b := DB.item_base(StringName(id))
			var type := String(b.get("type", ""))
			if b.slot == &"main_hand":
				v.set_weapon(&"L" if type == "bow" else &"R", String(b.get("model", "")), type)
			elif b.slot == &"off_hand":
				v.set_weapon(&"L", String(b.get("model", "")), type)
			elif b.slot == &"chest":
				weight = type
		v.set_armor(weight if weight in ["light", "medium", "heavy"] else "light", 0)
		v.stance = 1.0)
	var ticker := PreviewTicker.new()
	ticker.visual = v
	holder.add_child(ticker)
	return holder
