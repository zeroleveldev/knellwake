class_name AssetKit
extends RefCounted
## Front end to the generated models. Everything here is optional convenience over plain GLB scenes.
const LIB := "res://assets/anims/humanoid.glb"
const TIMING := "res://assets/anims/timing.json"
static var _lib: AnimationLibrary
static var _timing: Dictionary

## Shared humanoid animation library (cached).
static func humanoid_library() -> AnimationLibrary:
	if _lib == null:
		var s: Node = (load(LIB) as PackedScene).instantiate()
		_lib = (s.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation_library(&"")
		s.free()
	return _lib

## {length, hits, cancel, loop, speed?} for a humanoid clip, or a creature clip when `model` is given.
static func timing(anim: StringName, model := "") -> Dictionary:
	if _timing.is_empty():
		_timing = JSON.parse_string(FileAccess.get_file_as_string(TIMING))
	return _timing.get(anim if model == "" else model + "/" + anim, {})

## Instantiate a model under res://assets/ ("characters/elf", "enemies/wolf"). Humanoids get an AnimationPlayer with the shared library.
static func spawn(path: String) -> Node3D:
	var n: Node3D = (load("res://assets/%s.glb" % path) as PackedScene).instantiate()
	if skeleton(n) and skeleton(n).find_bone("Weapon.R") >= 0:
		var p := player(n)
		if p == null:
			p = AnimationPlayer.new()
			p.name = "AnimationPlayer"
			n.add_child(p)
			p.add_animation_library(&"", humanoid_library())
		else:
			p.add_animation_library(&"h", humanoid_library())
	return n

static func skeleton(n: Node) -> Skeleton3D:
	var a := n.find_children("*", "Skeleton3D", true, false)
	return a[0] if a else null

static func player(n: Node) -> AnimationPlayer:
	var a := n.find_children("*", "AnimationPlayer", true, false)
	return a[0] if a else null

static func part(n: Node, mesh_name: String) -> MeshInstance3D:
	return n.find_child(mesh_name, true, false) as MeshInstance3D

## Show one armour set ("", "light", "medium", "heavy") and one hair (-1 = none).
static func dress(n: Node, armor := "", hair := 0) -> void:
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if m.name.begins_with("armor_"):
			m.visible = m.name == "armor_" + armor
		elif m.name.begins_with("hair_"):
			m.visible = m.name == "hair_%d" % hair

## Attach a weapon GLB path ("weapons/sword_1") to a hand. Returns the BoneAttachment3D; free it to unequip.
static func attach(n: Node, weapon: String, hand := "R") -> BoneAttachment3D:
	var a := BoneAttachment3D.new()
	skeleton(n).add_child(a)
	a.bone_name = "Weapon." + hand
	a.add_child((load("res://assets/%s.glb" % weapon) as PackedScene).instantiate())
	return a

## Tint a material slot (skin hair cloth metal accent glow) on every mesh below n. Shading stays; the base colour is replaced.
static func tint(n: Node, slot: String, color: Color, energy := -1.0) -> void:
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var src := m.get_active_material(i) as BaseMaterial3D
			if src == null or src.resource_name != slot:
				continue
			if m.get_surface_override_material(i) == null:
				src = src.duplicate()
				m.set_surface_override_material(i, src)
			src.albedo_color = color
			if src.emission_enabled:
				src.emission = color
				if energy >= 0.0:
					src.emission_energy_multiplier = energy

## Seat a humanoid on a mount: the rider follows the mount's "Seat" bone with the hips in the saddle. Play ride_idle / ride_run on
## the rider. Returns the attachment; free it (after moving the rider out) to dismount.
static func ride(rider: Node3D, mount: Node3D) -> BoneAttachment3D:
	var sk := skeleton(mount)
	var at := BoneAttachment3D.new()
	at.bone_name = "Seat"
	sk.add_child(at)
	if rider.get_parent():
		rider.get_parent().remove_child(rider)
	at.add_child(rider)
	var upright := sk.get_bone_global_rest(sk.find_bone("Seat")).basis.orthonormalized().inverse()
	var hips := 0.96 * skeleton(rider).motion_scale
	rider.transform = Transform3D(upright, upright * Vector3(0, -hips, 0))
	return at
