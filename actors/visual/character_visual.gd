class_name CharacterVisual
extends Node3D
## Body, animation, weapons and tints for any actor. Loads exported models when present, otherwise PlaceholderRig and AnimKit,
## behind the same API. Animation is advanced by hand, which gives hit-stop, slows and distance LOD for free.
##
## Layers: locomotion (blend space by local velocity) < full-body action < upper-body action.

const UPPER: Array[String] = ["Spine", "Chest", "Neck", "Head", "Shoulder.R", "UpperArm.R", "LowerArm.R", "Hand.R", "Weapon.R", "Shoulder.L", "UpperArm.L", "LowerArm.L", "Hand.L", "Weapon.L"]
const OVERLAY := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec4 rim : source_color = vec4(0.0);
uniform vec4 wash : source_color = vec4(0.0);
void vertex() { VERTEX += NORMAL * 0.004; }
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	float pulse = 0.75 + 0.25 * sin(TIME * 3.0);
	float r = f * rim.a * pulse;
	float a = clamp(flash.a + r + wash.a, 0.0, 1.0);
	ALBEDO = (flash.rgb * flash.a + rim.rgb * r * 1.4 + wash.rgb * wash.a) / max(0.001, flash.a + r + wash.a);
	ALPHA = a;
}
"""
const LOCO_2D := {&"walk_f": Vector2(0, 1), &"walk_b": Vector2(0, -1), &"walk_l": Vector2(-1, 0), &"walk_r": Vector2(1, 0),
	&"run_f": Vector2(0, 2), &"run_b": Vector2(0, -2), &"run_l": Vector2(-2, 0), &"run_r": Vector2(2, 0), &"sprint": Vector2(0, 3)}
const P_LOCO := &"parameters/loco/blend_position"
const P_LOCO_SPEED := &"parameters/loco_speed/scale"
const P_STANCE := &"parameters/stance/blend_amount"

## One override layer with two clip slots, so consecutive actions cross-fade into each other.
class Layer:
	var clips: Array[AnimationNodeAnimation] = []
	var slot := 0
	var on := false
	var weight := 0.0
	var cross := 0.0 ## 0 = slot 0, 1 = slot 1
	var fade_in := 0.1
	var fade_out := 0.18
	var name := &""
	var p_weight := &""
	var p_cross := &""
	var p_seek: Array[StringName] = []
	var p_speed: Array[StringName] = []

static var _overlay_shader: Shader
static var _normalized: Dictionary[String, AnimationLibrary] = {}

var skeleton: Skeleton3D
var model_root: Node3D
var model := ""
var is_humanoid := true
var is_placeholder := true
var shambling := false
var stance := 0.0 ## 0 relaxed, 1 combat idle
var speed_scale := 1.0
var walk_speed := 1.9 ## ground speeds the gait clips were made for
var run_speed := 5.2
var sprint_speed := 7.6
var paused := false
var _tree: AnimationTree
var _player: AnimationPlayer
var _full := Layer.new()
var _upper := Layer.new()
var _loco := Vector2.ZERO
var _loco_goal := Vector2.ZERO
var _ground_speed := 0.0
var _stance_now := 0.0
var _attach: Dictionary[StringName, BoneAttachment3D] = {}
var _meshes: Array[MeshInstance3D] = []
var _overlay: ShaderMaterial
var _overlay_on := false
var _flash := 0.0
var _flash_len := 0.1
var _flash_color := Color.WHITE
var _rim := Color(0, 0, 0, 0)
var _wash := Color(0, 0, 0, 0)
var _params: Dictionary[StringName, float] = {}
var _notifier: VisibleOnScreenNotifier3D


# --- setup ---

## `path` is a GLB under res://assets/ without extension, such as "characters/human" or "enemies/wolf".
func setup(path: String, p_model: String, rig_hint := "", p_scale := 1.0) -> void:
	for c in get_children():
		c.queue_free()
		remove_child(c)
	_attach.clear()
	_meshes.clear()
	_params.clear()
	model = p_model
	var file := "res://assets/%s.glb" % path
	model_root = null
	if ResourceLoader.exists(file):
		model_root = (load(file) as PackedScene).instantiate() as Node3D
		skeleton = _first(model_root, "Skeleton3D") as Skeleton3D
		if skeleton == null:
			model_root.free()
			model_root = null
	is_placeholder = model_root == null
	if is_placeholder:
		model_root = PlaceholderRig.build(p_model, rig_hint)
		skeleton = model_root.get_node(^"Skeleton3D") as Skeleton3D
	add_child(model_root)
	scale = Vector3.ONE * p_scale
	is_humanoid = skeleton.find_bone("UpperLeg.R") >= 0 and skeleton.find_bone("Weapon.R") >= 0
	_collect_meshes(model_root)
	var libs: Array[AnimationLibrary] = []
	var own := _first(model_root, "AnimationPlayer") as AnimationPlayer
	if own:
		for l: StringName in own.get_animation_library_list():
			libs.append(_normalize(own.get_animation_library(l), file + l))
		own.queue_free()
	if is_humanoid and ResourceLoader.exists("res://assets/anims/humanoid.glb"):
		libs.append(_shared_library())
	var rig := "humanoid" if is_humanoid else (PlaceholderRig.rig_of(p_model, rig_hint) if is_placeholder else "quadruped")
	if rig == "humanoid" and not is_humanoid:
		rig = "quadruped"
	libs.append(AnimKit.library(skeleton, rig))
	_build_tree(libs)
	_measure_gaits()
	_notifier = VisibleOnScreenNotifier3D.new()
	_notifier.aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 3.5, 3))
	add_child(_notifier)


static func _first(n: Node, type: String) -> Node:
	if n.is_class(type):
		return n
	for c in n.get_children():
		var f := _first(c, type)
		if f:
			return f
	return null


func _collect_meshes(n: Node) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		_meshes.append(n)
	for c in n.get_children():
		_collect_meshes(c)


static func _shared_library() -> AnimationLibrary:
	const FILE := "res://assets/anims/humanoid.glb"
	if not _normalized.has(FILE):
		var s: Node = (load(FILE) as PackedScene).instantiate()
		var p := _first(s, "AnimationPlayer") as AnimationPlayer
		_normalize(p.get_animation_library(p.get_animation_library_list()[0]) if p else AnimationLibrary.new(), FILE)
		s.free()
	return _normalized[FILE]


## Copies clips with every track addressed as "Skeleton3D:<bone>". Only the hips keep position tracks, so proportions survive.
static func _normalize(lib: AnimationLibrary, key: String) -> AnimationLibrary:
	if _normalized.has(key):
		return _normalized[key]
	var out := AnimationLibrary.new()
	for n: StringName in lib.get_animation_list():
		if n == &"RESET":
			continue
		var a := lib.get_animation(n).duplicate(true) as Animation
		for i in range(a.get_track_count() - 1, -1, -1):
			var path := a.track_get_path(i)
			var type := a.track_get_type(i)
			var bone := String(path.get_concatenated_subnames())
			if bone == "" or type == Animation.TYPE_POSITION_3D and key.contains("humanoid") and bone not in ["Hips", "Root"] or type == Animation.TYPE_SCALE_3D and key.contains("humanoid"):
				a.remove_track(i)
			else:
				a.track_set_path(i, NodePath("Skeleton3D:" + bone))
		if n in AnimKit.LOOPS or n == &"sprint":
			a.loop_mode = Animation.LOOP_LINEAR
		out.add_animation(n, a)
	_normalized[key] = out
	return out


func _build_tree(libs: Array[AnimationLibrary]) -> void:
	var merged := AnimationLibrary.new()
	for l in libs:
		for n: StringName in l.get_animation_list():
			if not merged.has_animation(n):
				merged.add_animation(n, l.get_animation(n))
	_player = AnimationPlayer.new()
	_player.name = "Anim"
	skeleton.name = "Skeleton3D"
	skeleton.get_parent().add_child(_player)
	_player.root_node = NodePath("..")
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.add_animation_library(&"", merged)

	var t := AnimationNodeBlendTree.new()
	if is_humanoid:
		var sp := AnimationNodeBlendSpace2D.new()
		sp.min_space = Vector2(-3, -3)
		sp.max_space = Vector2(3, 3)
		sp.sync = true
		sp.add_blend_point(_anim(_alias(&"idle")), Vector2.ZERO, -1, &"idle")
		for n: StringName in LOCO_2D:
			sp.add_blend_point(_anim(_alias(n)), LOCO_2D[n], -1, n)
		t.add_node(&"loco", sp)
	else:
		var sp := AnimationNodeBlendSpace1D.new()
		sp.min_space = 0.0
		sp.max_space = 3.0
		sp.sync = true
		sp.add_blend_point(_anim(_alias(&"idle")), 0.0, -1, &"idle")
		sp.add_blend_point(_anim(_alias(&"walk")), 1.0, -1, &"walk")
		sp.add_blend_point(_anim(_alias(&"run")), 2.0, -1, &"run")
		sp.add_blend_point(_anim(_alias(&"sprint")), 3.0, -1, &"sprint")
		t.add_node(&"loco", sp)
	t.add_node(&"loco_speed", AnimationNodeTimeScale.new())
	t.connect_node(&"loco_speed", 0, &"loco")
	var ready := &"idle_combat" if merged.has_animation(&"idle_combat") and not shambling else _alias(&"idle")
	t.add_node(&"ready", _anim(ready))
	t.add_node(&"stance", AnimationNodeBlend2.new())
	t.connect_node(&"stance", 0, &"loco_speed")
	t.connect_node(&"stance", 1, &"ready")
	_add_layer(t, _full, &"full", &"stance", ready)
	_add_layer(t, _upper, &"upper", &"full_mix", ready)
	var mix := t.get_node(&"upper_mix") as AnimationNodeBlend2
	mix.filter_enabled = true
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i) in UPPER:
			mix.set_filter_path(NodePath("Skeleton3D:" + skeleton.get_bone_name(i)), true)
	t.connect_node(&"output", 0, &"upper_mix")
	_tree = AnimationTree.new()
	_tree.name = "Tree"
	_tree.tree_root = t
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	skeleton.get_parent().add_child(_tree)
	_tree.anim_player = NodePath("../Anim")
	_tree.active = true
	_param(P_LOCO_SPEED, 1.0)


func _add_layer(t: AnimationNodeBlendTree, l: Layer, n: StringName, below: StringName, first: StringName) -> void:
	l.name = n
	l.clips.clear()
	l.on = false
	l.weight = 0.0
	l.p_seek.clear()
	l.p_speed.clear()
	for k in 2:
		var clip := _anim(first)
		l.clips.append(clip)
		var base := String(n) + str(k)
		t.add_node(base + "_clip", clip)
		t.add_node(base + "_seek", AnimationNodeTimeSeek.new())
		t.add_node(base + "_speed", AnimationNodeTimeScale.new())
		t.connect_node(base + "_seek", 0, base + "_clip")
		t.connect_node(base + "_speed", 0, base + "_seek")
		l.p_seek.append(StringName("parameters/" + base + "_seek/seek_request"))
		l.p_speed.append(StringName("parameters/" + base + "_speed/scale"))
	t.add_node(String(n) + "_cross", AnimationNodeBlend2.new())
	t.connect_node(String(n) + "_cross", 0, String(n) + "0_speed")
	t.connect_node(String(n) + "_cross", 1, String(n) + "1_speed")
	t.add_node(String(n) + "_mix", AnimationNodeBlend2.new())
	t.connect_node(String(n) + "_mix", 0, below)
	t.connect_node(String(n) + "_mix", 1, String(n) + "_cross")
	l.p_weight = StringName("parameters/" + String(n) + "_mix/blend_amount")
	l.p_cross = StringName("parameters/" + String(n) + "_cross/blend_amount")


static func _anim(n: StringName) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = n
	return a


## The clip that really plays for a canonical name; look timings up under this one.
func resolve(n: StringName) -> StringName:
	return _alias(n)


## Stand-ins while a boss model lacks its own clips: [humanoid, creature].
const BOSS_CLIPS := {
	"boss_slash_1": ["enemy_slash_1", "attack_1"], "boss_slash_2": ["enemy_slash_2", "attack_1"], "boss_slash_3": ["enemy_slash_3", "attack_2"],
	"boss_sweep": ["enemy_sweep", "attack_2"], "boss_spin": ["enemy_sweep", "attack_2"], "boss_slam": ["enemy_overhead", "attack_3"],
	"boss_charge": ["dash_strike", "attack_2"], "boss_leap": ["leap", "attack_3"], "boss_cast": ["enemy_cast", "attack_1"], "boss_volley": ["cast_up", "attack_1"],
	"boss_beam": ["cast_channel", "attack_1"], "boss_special": ["summon", "attack_3"], "boss_roar": ["shout", "howl"],
}


## Maps a canonical name to what this model can play.
func _alias(n: StringName) -> StringName:
	if shambling:
		var s: StringName = {&"idle": &"enemy_idle", &"idle_combat": &"enemy_idle", &"walk_f": &"enemy_walk", &"run_f": &"enemy_run", &"sprint": &"enemy_run"}.get(n, n)
		if _player.has_animation(s):
			return s
	if _player.has_animation(n):
		return n
	var s := String(n)
	var tries: Array = []
	if BOSS_CLIPS.has(s) and _player.has_animation(BOSS_CLIPS[s][0 if is_humanoid else 1]):
		return StringName(BOSS_CLIPS[s][0 if is_humanoid else 1])
	if is_humanoid:
		tries = [s.trim_suffix("_f"), "enemy_slash_1" if s.begins_with("attack") or s.begins_with("boss") else "stagger", "idle"]
	elif s.contains("hit"):
		tries = ["hit"]
	elif s in ["stagger", "guard_break", "knockdown"]:
		tries = ["stagger", "hit"]
	elif s.begins_with("death"):
		tries = ["death"]
	elif s in ["shout", "summon", "cast_up"]:
		tries = ["howl"]
	elif s in ["land", "fall", "get_up"]:
		tries = ["idle"]
	elif s.begins_with("sprint") or s.begins_with("run"):
		tries = ["run"]
	elif s.begins_with("walk"):
		tries = ["walk"]
	else:
		tries = ["attack_" + s.right(1), "attack_1"]
	tries.append_array(["idle", "hover"])
	for x: String in tries:
		if _player.has_animation(x):
			return StringName(x)
	return _player.get_animation_list()[0]


func _measure_gaits() -> void:
	var m := &"" if is_humanoid else StringName(model)
	walk_speed = float(Timing.meta(_alias(&"walk_f" if is_humanoid else &"walk"), m, &"speed", 1.9 if is_humanoid else 1.6))
	run_speed = float(Timing.meta(_alias(&"run_f" if is_humanoid else &"run"), m, &"speed", 5.2 if is_humanoid else 6.5))
	sprint_speed = float(Timing.meta(_alias(&"sprint"), m, &"speed", 7.6 if is_humanoid else 11.0))


# --- playing ---

func has_anim(anim: StringName) -> bool:
	return _player.has_animation(anim)


## Starts a one-shot (or looping) clip on the full body, or above the waist only. speed 1.0 is the authored pace.
func play(anim: StringName, speed := 1.0, blend := 0.1, upper_only := false, from := 0.0) -> void:
	var l := _upper if upper_only and is_humanoid else _full
	l.slot = 1 - l.slot if l.weight > 0.01 else l.slot
	var name_ := _alias(anim)
	if l.clips[l.slot].animation != name_:
		l.clips[l.slot].animation = name_
	_tree.set(l.p_seek[l.slot], from)
	_param(l.p_speed[l.slot], speed)
	if l.weight <= 0.01:
		l.cross = float(l.slot)
		_param(l.p_cross, l.cross)
	l.on = true
	l.fade_in = maxf(0.01, blend)
	if not upper_only and _upper.on:
		stop(0.08, true)


func stop(blend := 0.18, upper_only := false) -> void:
	var l := _upper if upper_only else _full
	l.on = false
	l.fade_out = maxf(0.01, blend)


func set_speed(speed: float, upper_only := false) -> void:
	var l := _upper if upper_only else _full
	_param(l.p_speed[l.slot], speed)


## Velocity in the actor's own space: x right, y forward, metres per second.
func set_locomotion(local: Vector2) -> void:
	var s := local.length()
	_ground_speed = s
	if s < 0.08:
		_loco_goal = Vector2.ZERO
		return
	var k := 0.0
	if s < walk_speed:
		k = s / walk_speed
	elif s < run_speed:
		k = 1.0 + (s - walk_speed) / (run_speed - walk_speed)
	else:
		k = 2.0 + clampf((s - run_speed) / maxf(0.1, sprint_speed - run_speed), 0.0, 1.0)
	# only forward motion has a sprint
	_loco_goal = local / s * (k if local.y > s * 0.8 else minf(k, 2.0))


## Called once per rendered frame by the owner, with time already scaled for slows. Frozen actors simply stop calling it.
func advance(delta: float) -> void:
	_tick_layer(_full, delta)
	_tick_layer(_upper, delta)
	_loco = _loco.lerp(_loco_goal, 1.0 - exp(-12.0 * delta))
	if is_humanoid:
		_tree.set(P_LOCO, _loco)
	else:
		_tree.set(P_LOCO, _loco.length())
	var want := _loco.length()
	var natural := walk_speed
	if want > 2.0:
		natural = lerpf(run_speed, sprint_speed, want - 2.0)
	elif want > 1.0:
		natural = lerpf(walk_speed, run_speed, want - 1.0)
	_param(P_LOCO_SPEED, clampf(_ground_speed / natural / maxf(0.5, scale.x), 0.5, 1.8) if _ground_speed > 0.1 and want > 0.95 else 1.0)
	_stance_now = move_toward(_stance_now, stance * (1.0 - clampf(want, 0.0, 1.0)), delta * 5.0)
	_param(P_STANCE, _stance_now)
	_tree.advance(delta * speed_scale)


func on_screen() -> bool:
	return _notifier.is_on_screen()


func _tick_layer(l: Layer, delta: float) -> void:
	l.weight = move_toward(l.weight, 1.0 if l.on else 0.0, delta / (l.fade_in if l.on else l.fade_out))
	l.cross = move_toward(l.cross, float(l.slot), delta / l.fade_in)
	_param(l.p_weight, smoothstep(0.0, 1.0, l.weight))
	_param(l.p_cross, smoothstep(0.0, 1.0, l.cross))


func _param(p: StringName, v: float) -> void:
	if _params.get(p, INF) != v:
		_params[p] = v
		_tree.set(p, v)


# --- look ---

func _process(delta: float) -> void:
	_flash -= delta
	_apply_overlay()
	if _flash <= 0.0:
		set_process(false)


func flash(color := Color.WHITE, seconds := 0.1) -> void:
	_flash_color = color
	_flash_len = seconds
	_flash = seconds
	_apply_overlay()
	set_process(true)


## Persistent edge glow (elites) and body wash (statuses). Alpha 0 clears.
func set_rim(color: Color) -> void:
	_rim = color
	_apply_overlay()


func set_wash(color: Color) -> void:
	if color != _wash:
		_wash = color
		_apply_overlay()


func _apply_overlay() -> void:
	var need := _flash > 0.0 or _rim.a > 0.0 or _wash.a > 0.0
	if _overlay == null:
		if not need:
			return
		if _overlay_shader == null:
			_overlay_shader = Shader.new()
			_overlay_shader.code = OVERLAY
		_overlay = ShaderMaterial.new()
		_overlay.shader = _overlay_shader
	if need:
		var f := _flash_color
		f.a = clampf(_flash / _flash_len, 0.0, 1.0) * _flash_color.a * 0.85
		_overlay.set_shader_parameter(&"flash", f)
		_overlay.set_shader_parameter(&"rim", _rim)
		_overlay.set_shader_parameter(&"wash", _wash)
	if need != _overlay_on:
		_overlay_on = need
		for m in _meshes:
			m.material_overlay = _overlay if need else null


## weight: "light", "medium", "heavy" or "" for none. hair: index, -1 for none.
func set_armor(weight: String, hair := 0) -> void:
	for m in _meshes:
		if m.name.begins_with("armor_"):
			m.visible = m.name == "armor_" + weight
		elif m.name.begins_with("hair_"):
			m.visible = m.name == "hair_%d" % hair


## Multiplies a material slot (skin, hair, cloth, metal, accent, glow) on every mesh of this model only.
func tint(slot: String, color: Color) -> void:
	for m in _meshes:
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


## hand: &"R" or &"L". `model_id` is a file in assets/weapons; `type` picks the placeholder. Empty type clears the hand.
func set_weapon(hand: StringName, model_id: String, type: String) -> void:
	if _attach.has(hand):
		_attach[hand].queue_free()
		_attach.erase(hand)
	var bone := "Weapon." + String(hand)
	if type == "" or skeleton.find_bone(bone) < 0:
		return
	var n: Node3D
	var file := "res://assets/weapons/%s.glb" % model_id
	if model_id != "" and ResourceLoader.exists(file):
		n = (load(file) as PackedScene).instantiate()
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = PlaceholderRig.weapon(type)
		n = mi
	var a := BoneAttachment3D.new()
	skeleton.add_child(a)
	a.bone_name = bone
	a.add_child(n)
	_attach[hand] = a


func show_weapons(on: bool) -> void:
	for a: BoneAttachment3D in _attach.values():
		a.visible = on


## World position of a bone, for effects. Falls back to the chest height of the model.
func bone_position(bone: String) -> Vector3:
	var i := skeleton.find_bone(bone)
	return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin if i >= 0 else global_position + Vector3.UP
