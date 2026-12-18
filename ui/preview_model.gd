class_name PreviewModel
extends RefCounted
## A posed, dressed character for menus. Without equipment it wears the starting gear of its class.

static func build(race: StringName, cls: StringName, appearance := {}, equipment: Variant = null) -> Node3D:
	var holder := Node3D.new()
	var v := CharacterVisual.new()
	v.name = "Visual"
	holder.add_child(v)
	var worn := {}
	if equipment is Dictionary:
		worn = equipment
	else:
		for id: Variant in DB.cls(cls).start_items:
			worn[DB.item_base(StringName(id)).slot] = {"base": StringName(id)}
	var r := DB.race(race)
	v.ready.connect(func() -> void:
		v.setup("characters/" + String(r.model), String(r.model), "humanoid", float(r.get("scale", 1.0)))
		dress(v, worn, appearance)
		v.stance = 1.0)
	holder.add_child(_ticker(v))
	return holder


## Any other creature, such as a mount.
static func creature(path: String, model: String, scale := 1.0) -> Node3D:
	var holder := Node3D.new()
	var v := CharacterVisual.new()
	v.name = "Visual"
	holder.add_child(v)
	v.ready.connect(func() -> void: v.setup(path, model, "quadruped", scale))
	holder.add_child(_ticker(v))
	return holder


static func _ticker(v: CharacterVisual) -> PreviewTicker:
	var t := PreviewTicker.new()
	t.visual = v
	return t


static func dress(v: CharacterVisual, worn: Dictionary, appearance: Dictionary) -> void:
	var main := DB.item_base(worn[&"main_hand"].base) if worn.has(&"main_hand") else {}
	var off := DB.item_base(worn[&"off_hand"].base) if worn.has(&"off_hand") else {}
	var type := String(main.get("type", ""))
	var bow := type == "bow"
	v.set_weapon(&"R", "" if bow else String(main.get("model", "")), "" if bow else type)
	v.set_weapon(&"L", String(main.model) if bow else String(off.get("model", "")), type if bow else String(off.get("type", "")))
	var weight := String(DB.item_base(worn[&"chest"].base).get("armor_weight", "light")) if worn.has(&"chest") else "light"
	v.set_armor(weight, int(appearance.get("hair", 0)))
	for slot: String in ["skin", "hair", "cloth", "metal", "accent", "glow"]:
		var c: Variant = appearance.get(slot + "_color")
		if c is Color:
			v.tint(slot, c)


## How many hair, crest or horn styles this race's model has.
static func hair_count(race: StringName) -> int:
	var file := "res://assets/characters/%s.glb" % DB.race(race).model
	if not ResourceLoader.exists(file):
		return 1
	var n := 0
	var state := (load(file) as PackedScene).get_state()
	for i in state.get_node_count():
		if String(state.get_node_name(i)).begins_with("hair_"):
			n += 1
	return maxi(1, n)
