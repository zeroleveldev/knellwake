class_name AnimKit
extends RefCounted
## Procedural stand-in clips for every canonical animation name, generated for whatever skeleton is given.
## Poses are rotations in model space (X pitch, Y yaw, Z roll, degrees) applied on top of a normalised arms-down rest, so the
## same data works on the placeholder and on an exported skeleton with different bone rolls. Hits line up with Timing.

const LOOPS: Array[StringName] = [&"idle", &"idle_combat", &"walk_f", &"walk_b", &"walk_l", &"walk_r", &"run_f", &"run_b", &"run_l", &"run_r", &"sprint", &"fall",
	&"block", &"bow_aim", &"cast_channel", &"spin_attack", &"ride_idle", &"ride_run", &"sit", &"talk", &"work", &"enemy_walk", &"enemy_run", &"enemy_idle", &"walk", &"run", &"swim"]
const ACTIONS: Array[StringName] = [&"jump", &"land", &"dodge_f", &"dodge_b", &"dodge_l", &"dodge_r", &"block_hit", &"parry", &"guard_break", &"hit_f", &"hit_b", &"stagger", &"knockdown", &"get_up", &"death", &"death_2",
	&"attack_light_1h_1", &"attack_light_1h_2", &"attack_light_1h_3", &"attack_light_1h_4", &"attack_heavy_1h_1", &"attack_heavy_1h_2",
	&"attack_light_2h_1", &"attack_light_2h_2", &"attack_light_2h_3", &"attack_heavy_2h_1", &"attack_heavy_2h_2",
	&"attack_light_dagger_1", &"attack_light_dagger_2", &"attack_light_dagger_3", &"attack_light_dagger_4", &"attack_light_dagger_5", &"attack_heavy_dagger_1", &"attack_heavy_dagger_2",
	&"attack_light_staff_1", &"attack_light_staff_2", &"attack_light_staff_3", &"attack_heavy_staff_1", &"bow_draw", &"bow_release", &"bow_heavy_release",
	&"cast_forward", &"cast_up", &"cast_ground", &"cast_self", &"dash_strike", &"leap", &"leap_slam", &"throw", &"shout", &"summon", &"interact", &"pickup", &"drink", &"mount", &"dismount", &"cheer",
	&"enemy_slash_1", &"enemy_slash_2", &"enemy_slash_3", &"enemy_overhead", &"enemy_thrust", &"enemy_sweep", &"enemy_cast", &"enemy_shoot"]
const CREATURE: Array[StringName] = [&"idle", &"walk", &"run", &"sprint", &"attack_1", &"attack_2", &"attack_3", &"hit", &"stagger", &"death", &"howl", &"jump", &"hover"]

const GUARD := {"Spine": Vector3(-6, -12, 0), "Chest": Vector3(-4, -10, 0), "Neck": Vector3(4, 10, 0), "Head": Vector3(4, 10, 0), "UpperArm.R": Vector3(22, -12, 12), "LowerArm.R": Vector3(62, 12, 0), "Hand.R": Vector3(-25, 0, 0),
	"UpperArm.L": Vector3(34, -14, -8), "LowerArm.L": Vector3(66, -18, 0), "UpperLeg.R": Vector3(-14, -8, 5), "LowerLeg.R": Vector3(-18, 0, 0), "Foot.R": Vector3(26, 0, 0), "UpperLeg.L": Vector3(26, 4, -5), "LowerLeg.L": Vector3(-30, 0, 0), "Foot.L": Vector3(6, 0, 0), "y": -0.06}

static var _cache: Dictionary[String, AnimationLibrary] = {}

var sk: Skeleton3D
var rig: String
var _rest: Array[Quaternion] = [] ## corrected global rest rotations
var _hips := -1


static func library(skeleton: Skeleton3D, p_rig: String) -> AnimationLibrary:
	var key := "%s:%d" % [p_rig, skeleton.get_bone_count()]
	for i in skeleton.get_bone_count():
		key += "%d" % roundi(skeleton.get_bone_rest(i).basis.x.x * 9.0 + skeleton.get_bone_rest(i).basis.y.z * 90.0)
	if _cache.has(key):
		return _cache[key]
	var k := AnimKit.new()
	k.sk = skeleton
	k.rig = p_rig
	k._prepare()
	var lib := AnimationLibrary.new()
	var names: Array[StringName] = []
	if p_rig == "humanoid":
		names.append_array(LOOPS)
		names.append_array(ACTIONS)
	else:
		names.append_array(CREATURE)
	for n in names:
		if not lib.has_animation(n):
			lib.add_animation(n, k._clip(n))
	_cache[key] = lib
	return lib


func _prepare() -> void:
	_hips = sk.find_bone("Hips")
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		var g := sk.get_bone_global_rest(i)
		var q := g.basis.get_rotation_quaternion()
		if p >= 0:
			# carry the parent's correction
			q = _rest[p] * sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var n := sk.get_bone_name(i)
		if rig == "humanoid" and n.begins_with("UpperArm"):
			var child := sk.find_bone(n.replace("Upper", "Lower"))
			if child >= 0:
				var dir := (q * sk.get_bone_rest(child).origin).normalized()
				var want := Vector3(0.10 if n.ends_with("R") else -0.10, -1, 0).normalized()
				q = Quaternion(dir, want) * q
		_rest.append(q)


func _clip(anim: StringName) -> Animation:
	var keys: Array = _poses(anim) if rig == "humanoid" else _creature_poses(anim)
	var t := Timing.of(anim)
	var loop: bool = anim in LOOPS or rig != "humanoid" and anim == &"sprint" or anim == &"hover"
	var a := Animation.new()
	a.length = keys[-1][0] if loop else float(t.length)
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		var p := sk.get_bone_parent(i)
		var rp: Quaternion = _rest[p] if p >= 0 else Quaternion.IDENTITY
		var track := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(track, "Skeleton3D:" + n)
		for k: Array in keys:
			var e: Vector3 = k[1].get(n, Vector3.ZERO)
			var d := Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))
			a.track_insert_key(track, minf(k[0], a.length), (rp.inverse() * d * _rest[i]).normalized(), k[2] if k.size() > 2 else 1.0)
	if _hips >= 0:
		var track := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(track, "Skeleton3D:" + sk.get_bone_name(_hips))
		var h := sk.get_bone_global_rest(_hips).origin.y
		var pr := sk.get_bone_parent(_hips)
		var inv := sk.get_bone_global_rest(pr).basis.inverse() if pr >= 0 else Basis.IDENTITY
		for k: Array in keys:
			a.position_track_insert_key(track, minf(k[0], a.length), sk.get_bone_rest(_hips).origin + inv * Vector3(k[1].get("x", 0.0), k[1].get("y", 0.0), k[1].get("z", 0.0)) * h / 0.95)
	return a


static func _mix(a: Dictionary, b: Dictionary) -> Dictionary:
	var d := a.duplicate()
	d.merge(b, true)
	return d


# --- humanoid ---

func _poses(n: StringName) -> Array:
	var s := String(n)
	var t := Timing.of(n)
	var length: float = t.length
	var hit := Timing.hit_time(n)
	var relaxed := {"UpperArm.R": Vector3(4, 0, 8), "LowerArm.R": Vector3(14, 0, 0), "UpperArm.L": Vector3(4, 0, -8), "LowerArm.L": Vector3(14, 0, 0)}
	if s == "idle" or s == "talk" or s == "sit":
		return _breathe(relaxed, 3.0, 2.0)
	if s == "idle_combat":
		return _breathe(GUARD, 2.0, 2.5)
	if s == "enemy_idle":
		return _breathe({"Spine": Vector3(-14, 0, 4), "Chest": Vector3(-12, 8, 0), "Head": Vector3(10, -8, 8), "UpperArm.R": Vector3(18, 0, 10), "LowerArm.R": Vector3(20, 0, 0), "UpperArm.L": Vector3(8, 0, -6), "LowerArm.L": Vector3(30, 0, 0),
			"UpperLeg.R": Vector3(8, 0, 4), "LowerLeg.R": Vector3(-14, 0, 0), "UpperLeg.L": Vector3(-4, 0, -4), "LowerLeg.L": Vector3(-8, 0, 0), "y": -0.03}, 3.4, 4.0)
	if s.begins_with("walk") or s.begins_with("run") or s == "sprint" or s in ["enemy_walk", "enemy_run", "swim"]:
		return _gait(s)
	if s.begins_with("ride"):
		var r := {"UpperLeg.R": Vector3(70, 0, 34), "LowerLeg.R": Vector3(-70, 0, 0), "UpperLeg.L": Vector3(70, 0, -34), "LowerLeg.L": Vector3(-70, 0, 0), "UpperArm.R": Vector3(38, 10, 0), "LowerArm.R": Vector3(40, 0, 0),
			"UpperArm.L": Vector3(38, -10, 0), "LowerArm.L": Vector3(40, 0, 0), "Spine": Vector3(-6 if s == "ride_idle" else -22, 0, 0)}
		return _breathe(r, 2.4 if s == "ride_idle" else 0.5, 2.0 if s == "ride_idle" else 7.0)
	if s.begins_with("dodge"):
		return _roll(s, length)
	match s:
		"jump":
			return [[0.0, _mix(relaxed, {"y": -0.15, "UpperLeg.R": Vector3(40, 0, 0), "LowerLeg.R": Vector3(-70, 0, 0), "UpperLeg.L": Vector3(40, 0, 0), "LowerLeg.L": Vector3(-70, 0, 0)})], [length, _air()]]
		"fall":
			return [[0.0, _air()], [0.4, _mix(_air(), {"UpperArm.R": Vector3(20, 0, 80), "UpperArm.L": Vector3(20, 0, -80)})], [0.8, _air()]]
		"land":
			return [[0.0, _crouch(0.28)], [length * 0.4, _crouch(0.22)], [length, GUARD]]
		"block":
			return _breathe(_guarding(), 1.6, 1.2)
		"block_hit":
			return [[0.0, _guarding()], [0.06, _mix(_guarding(), {"Spine": Vector3(14, 0, 0), "Chest": Vector3(8, 0, 0), "z": 0.10, "y": -0.12})], [length, _guarding()]]
		"parry":
			return [[0.0, GUARD], [0.05, _mix(GUARD, {"Chest": Vector3(-4, -30, 0), "UpperArm.R": Vector3(70, 30, 0), "UpperArm.L": Vector3(70, 30, 0)})], [0.14, _mix(GUARD, {"Chest": Vector3(6, 40, 0), "UpperArm.R": Vector3(95, -50, 0), "LowerArm.R": Vector3(20, 0, 0), "UpperArm.L": Vector3(95, -60, 0), "LowerArm.L": Vector3(20, 0, 0)})], [length, GUARD]]
		"hit_f":
			return [[0.0, GUARD], [0.07, _mix(GUARD, {"Spine": Vector3(18, 8, 0), "Chest": Vector3(12, 10, 0), "Head": Vector3(-20, 0, 0), "z": 0.06})], [length, GUARD]]
		"hit_b":
			return [[0.0, GUARD], [0.07, _mix(GUARD, {"Spine": Vector3(-28, -8, 0), "Chest": Vector3(-16, 0, 0), "Head": Vector3(22, 0, 0), "z": -0.06})], [length, GUARD]]
		"stagger", "guard_break":
			var reel := {"Spine": Vector3(26, 14, 8), "Chest": Vector3(14, 10, 0), "Head": Vector3(-24, 10, 0), "UpperArm.R": Vector3(10, 0, 75), "LowerArm.R": Vector3(25, 0, 0), "UpperArm.L": Vector3(0, 0, -80), "LowerArm.L": Vector3(30, 0, 0),
				"UpperLeg.R": Vector3(-30, 0, 6), "LowerLeg.R": Vector3(-35, 0, 0), "UpperLeg.L": Vector3(22, 0, -6), "LowerLeg.L": Vector3(-20, 0, 0), "y": -0.12, "z": 0.16}
			return [[0.0, GUARD], [0.10, reel], [length * 0.55, _mix(reel, {"Spine": Vector3(-30, -8, -6), "Chest": Vector3(-14, 0, 0), "Head": Vector3(-8, 0, 0), "UpperArm.R": Vector3(24, 0, 20), "UpperArm.L": Vector3(20, 0, -24), "y": -0.20})], [length, GUARD]]
		"knockdown", "death", "death_2":
			var back := s != "death_2"
			var lie := {"Hips": Vector3(86 if back else -84, 0, 0), "UpperArm.R": Vector3(10, 0, 70), "UpperArm.L": Vector3(-10, 0, -60), "LowerArm.L": Vector3(40, 0, 0), "UpperLeg.R": Vector3(6, 0, 12), "UpperLeg.L": Vector3(30, 0, -8), "LowerLeg.L": Vector3(-50, 0, 0), "y": -0.82, "z": 0.2 if back else -0.2}
			var mid := {"Hips": Vector3(30 if back else -30, 0, 0), "Spine": Vector3(10, 0, 0) if back else Vector3(-30, 0, 0), "UpperArm.R": Vector3(50, 0, 60), "UpperArm.L": Vector3(50, 0, -60), "UpperLeg.R": Vector3(50, 0, 0), "LowerLeg.R": Vector3(-95, 0, 0), "UpperLeg.L": Vector3(50, 0, 0), "LowerLeg.L": Vector3(-95, 0, 0), "y": -0.40}
			return [[0.0, GUARD], [0.28, mid], [0.55, lie], [0.65, _mix(lie, {"y": -0.79})], [0.75, lie], [length, lie]]
		"get_up":
			return [[0.0, _poses(&"knockdown")[-1][1]], [length * 0.5, _crouch(0.45)], [length, GUARD]]
		"bow_draw", "bow_aim":
			var drawn := _bow(1.0)
			return _breathe(drawn, 2.0, 0.6) if s == "bow_aim" else [[0.0, GUARD], [0.16, _bow(0.0)], [length, drawn]]
		"bow_release", "bow_heavy_release":
			return [[0.0, _bow(1.0)], [0.05, _mix(_bow(1.0), {"LowerArm.R": Vector3(50, 0, 0), "UpperArm.R": Vector3(60, -80, 0), "Spine": Vector3(5, 0, 0)})], [length * 0.6, _bow(0.4)], [length, GUARD]]
		"cast_forward", "throw":
			return _strike(GUARD, {"Chest": Vector3(4, -38, 0), "UpperArm.R": Vector3(60, -70, 0), "LowerArm.R": Vector3(80, 0, 0)}, {"Chest": Vector3(-12, 34, 0), "UpperArm.R": Vector3(92, 8, 0), "LowerArm.R": Vector3(4, 0, 0), "Hand.R": Vector3(20, 0, 0)}, hit, length)
		"cast_up", "summon", "howl":
			return _strike(GUARD, _mix(_crouch(0.15), {"UpperArm.R": Vector3(30, 0, 10), "UpperArm.L": Vector3(30, 0, -10)}), {"Spine": Vector3(10, 0, 0), "Head": Vector3(20, 0, 0), "UpperArm.R": Vector3(165, 0, -14), "LowerArm.R": Vector3(8, 0, 0), "UpperArm.L": Vector3(165, 0, 14), "LowerArm.L": Vector3(8, 0, 0), "y": 0.03}, hit, length)
		"cast_ground":
			return _strike(GUARD, {"UpperArm.R": Vector3(160, 0, 0), "UpperArm.L": Vector3(150, 0, 0), "Spine": Vector3(10, 0, 0)}, _mix(_crouch(0.38), {"Spine": Vector3(-38, 0, 0), "UpperArm.R": Vector3(60, 0, 0), "LowerArm.R": Vector3(5, 0, 0), "UpperArm.L": Vector3(60, 0, 0), "LowerArm.L": Vector3(5, 0, 0)}), hit, length)
		"cast_self", "shout", "cheer":
			return _strike(GUARD, {"Spine": Vector3(-22, 0, 0), "UpperArm.R": Vector3(50, 40, 0), "LowerArm.R": Vector3(110, 0, 0), "UpperArm.L": Vector3(50, -40, 0), "LowerArm.L": Vector3(110, 0, 0), "y": -0.12}, {"Spine": Vector3(16, 0, 0), "Head": Vector3(16, 0, 0), "UpperArm.R": Vector3(40, 0, 72), "LowerArm.R": Vector3(30, 0, 0), "UpperArm.L": Vector3(40, 0, -72), "LowerArm.L": Vector3(30, 0, 0)}, hit, length)
		"cast_channel":
			return _breathe(_mix(GUARD, {"Chest": Vector3(-6, 0, 0), "UpperArm.R": Vector3(88, 10, 0), "LowerArm.R": Vector3(8, 0, 0), "UpperArm.L": Vector3(88, -10, 0), "LowerArm.L": Vector3(8, 0, 0)}), 0.5, 3.0)
		"dash_strike", "enemy_thrust":
			return _strike(GUARD, {"Chest": Vector3(0, -45, 0), "UpperArm.R": Vector3(-30, 0, 10), "LowerArm.R": Vector3(105, 0, 0), "y": -0.14}, {"Spine": Vector3(-24, 0, 0), "Chest": Vector3(-6, 38, 0), "UpperArm.R": Vector3(90, 0, 0), "LowerArm.R": Vector3(2, 0, 0), "Hand.R": Vector3(-85, 0, 0), "UpperLeg.L": Vector3(55, 0, 0), "LowerLeg.L": Vector3(-55, 0, 0), "UpperLeg.R": Vector3(-40, 0, 0), "y": -0.18}, hit, length)
		"spin_attack":
			var keys := []
			for i in 5:
				keys.append([length * i / 4.0, _mix(GUARD, {"Root": Vector3(0, 90 * i, 0), "Spine": Vector3(-10, 0, 0), "UpperArm.R": Vector3(82, -30, 0), "LowerArm.R": Vector3(6, 0, 0), "Hand.R": Vector3(-80, 0, 0), "UpperArm.L": Vector3(82, 10, 0)})])
			return keys
		"leap":
			return [[0.0, _crouch(0.3)], [0.14, _air()], [hit, _air()], [length, _crouch(0.15)]]
		"leap_slam":
			return [[0.0, _crouch(0.3)], [0.16, _mix(_air(), _raise())], [hit * 0.85, _mix(_air(), _raise())], [hit, _mix(_crouch(0.35), _slam())], [length * 0.8, _mix(_crouch(0.3), _slam())], [length, GUARD]]
		"drink":
			return [[0.0, GUARD], [0.25, _mix(relaxed, {"UpperArm.L": Vector3(78, -24, 0), "LowerArm.L": Vector3(115, 0, 0), "Head": Vector3(18, 0, 0)})], [0.7, _mix(relaxed, {"UpperArm.L": Vector3(88, -24, 0), "LowerArm.L": Vector3(125, 0, 0), "Head": Vector3(30, 0, 0)})], [length, GUARD]]
		"interact", "pickup", "mount", "dismount":
			return [[0.0, GUARD], [hit, _mix(_crouch(0.4 if s == "pickup" else 0.1), {"UpperArm.R": Vector3(70, 0, 0), "LowerArm.R": Vector3(10, 0, 0)})], [length, GUARD]]
		"work":
			return [[0.0, _mix(relaxed, _raise())], [0.5, _mix(_crouch(0.1), _slam())], [1.2, _mix(relaxed, _raise())]]
		"enemy_cast":
			return _strike(GUARD, {"UpperArm.R": Vector3(120, 0, 30), "UpperArm.L": Vector3(120, 0, -30), "Spine": Vector3(12, 0, 0)}, {"UpperArm.R": Vector3(90, 0, 0), "LowerArm.R": Vector3(5, 0, 0), "UpperArm.L": Vector3(90, 0, 0), "LowerArm.L": Vector3(5, 0, 0), "Spine": Vector3(-18, 0, 0)}, hit, length)
		"enemy_shoot":
			return [[0.0, GUARD], [0.3, _bow(0.2)], [hit - 0.05, _bow(1.0)], [hit + 0.04, _mix(_bow(1.0), {"LowerArm.R": Vector3(50, 0, 0)})], [length, GUARD]]
	return _swing(s, hit, length)


## Every weapon swing: a wind-up, the contact pose on the hit frame, a follow-through.
func _swing(s: String, hit: float, length: float) -> Array:
	var two := s.contains("2h") or s.contains("staff") or s == "enemy_sweep"
	var heavy := s.contains("heavy") or s == "enemy_overhead"
	var last := s.right(1).to_int()
	if s == "enemy_overhead" or s in ["attack_heavy_1h_1", "attack_heavy_2h_1", "attack_light_2h_3", "attack_light_1h_4", "attack_heavy_staff_1"]:
		return _strike(GUARD, _raise(), _mix(_crouch(0.22), _slam()), hit, length)
	if s in ["attack_light_dagger_3", "attack_heavy_dagger_1", "attack_light_1h_3", "attack_light_staff_3"]:
		return _strike(GUARD, {"Chest": Vector3(0, -40, 0), "UpperArm.R": Vector3(-20, 0, 12), "LowerArm.R": Vector3(100, 0, 0)}, {"Spine": Vector3(-16, 0, 0), "Chest": Vector3(-4, 36, 0), "UpperArm.R": Vector3(88, 4, 0), "LowerArm.R": Vector3(4, 0, 0), "Hand.R": Vector3(-80, 0, 0), "y": -0.10}, hit, length)
	var right_to_left := last % 2 == 1
	var k := 1.0 if right_to_left else -1.0
	var elev := 78.0 if not heavy else 88.0
	var twist := 34.0 + (16.0 if heavy or two else 0.0)
	var arm := func(az: float, bend: float) -> Dictionary:
		var d := {"UpperArm.R": Vector3(elev, az, 0), "LowerArm.R": Vector3(bend, 0, 0), "Hand.R": Vector3(-72, 0, 0)}
		if two:
			d["UpperArm.L"] = Vector3(elev - 6, az - 24, 0)
			d["LowerArm.L"] = Vector3(bend + 14, 0, 0)
		return d
	var wind := _mix(arm.call(-72.0 * k + (8.0 if right_to_left else 10.0), 48.0), {"Spine": Vector3(-4, -twist * 0.5 * k, 0), "Chest": Vector3(0, -twist * k, 0), "Head": Vector3(0, twist * k, 0), "y": -0.10})
	var contact := _mix(arm.call(4.0, 8.0), {"Spine": Vector3(-12, 6.0 * k, 0), "Chest": Vector3(-4, 10.0 * k, 0), "y": -0.12, "z": -0.05})
	var through := _mix(arm.call(62.0 * k, 16.0), {"Spine": Vector3(-8, twist * 0.5 * k, 0), "Chest": Vector3(0, twist * k, 0), "Head": Vector3(0, -twist * 0.8 * k, 0), "y": -0.08})
	return [[0.0, GUARD], [hit * 0.62, _mix(GUARD, wind), 0.6], [hit, _mix(GUARD, contact)], [hit + minf(0.10, (length - hit) * 0.3), _mix(GUARD, through), 0.5], [lerpf(hit, length, 0.6), _mix(GUARD, through)], [length, GUARD]]


func _strike(base: Dictionary, wind: Dictionary, contact: Dictionary, hit: float, length: float) -> Array:
	return [[0.0, base], [hit * 0.6, _mix(base, wind), 0.6], [hit * 0.75, _mix(base, wind), 2.0], [hit, _mix(base, contact)], [lerpf(hit, length, 0.45), _mix(base, contact)], [length, base]]


static func _raise() -> Dictionary:
	return {"Spine": Vector3(12, 0, 0), "Chest": Vector3(8, -8, 0), "UpperArm.R": Vector3(158, 0, -6), "LowerArm.R": Vector3(46, 0, 0), "Hand.R": Vector3(10, 0, 0), "UpperArm.L": Vector3(152, 0, 12), "LowerArm.L": Vector3(50, 0, 0)}

static func _slam() -> Dictionary:
	return {"Spine": Vector3(-34, 0, 0), "Chest": Vector3(-14, 6, 0), "Head": Vector3(22, 0, 0), "UpperArm.R": Vector3(66, 6, -4), "LowerArm.R": Vector3(8, 0, 0), "Hand.R": Vector3(-64, 0, 0), "UpperArm.L": Vector3(62, -10, 10), "LowerArm.L": Vector3(14, 0, 0)}

static func _guarding() -> Dictionary:
	return _mix(GUARD, {"Chest": Vector3(-6, 14, 0), "Head": Vector3(0, -8, 0), "UpperArm.R": Vector3(66, 38, 0), "LowerArm.R": Vector3(74, 20, 0), "Hand.R": Vector3(-4, 60, 0), "UpperArm.L": Vector3(62, -24, 0), "LowerArm.L": Vector3(80, -24, 0), "y": -0.10})

static func _crouch(depth: float) -> Dictionary:
	var a := depth * 190.0
	return _mix(GUARD, {"y": -depth, "UpperLeg.R": Vector3(a * 0.75 - 10, 0, 6), "LowerLeg.R": Vector3(-a * 1.45, 0, 0), "Foot.R": Vector3(a * 0.6, 0, 0), "UpperLeg.L": Vector3(a * 0.95 + 8, 0, -6), "LowerLeg.L": Vector3(-a * 1.35, 0, 0), "Foot.L": Vector3(a * 0.4, 0, 0)})

static func _air() -> Dictionary:
	return {"Spine": Vector3(-8, 0, 0), "UpperArm.R": Vector3(30, 0, 62), "LowerArm.R": Vector3(40, 0, 0), "UpperArm.L": Vector3(30, 0, -62), "LowerArm.L": Vector3(40, 0, 0), "UpperLeg.R": Vector3(48, 0, 4), "LowerLeg.R": Vector3(-72, 0, 0), "UpperLeg.L": Vector3(8, 0, -4), "LowerLeg.L": Vector3(-48, 0, 0)}

static func _bow(draw: float) -> Dictionary:
	return _mix(GUARD, {"Spine": Vector3(0, -22, 0), "Chest": Vector3(0, -40, 0), "Neck": Vector3(0, 24, 0), "Head": Vector3(0, 34, 0), "UpperArm.L": Vector3(88, 58, 0), "LowerArm.L": Vector3(4, 0, 0), "Hand.L": Vector3(0, 0, 0),
		"UpperArm.R": Vector3(84, lerpf(40, -62, draw), 0), "LowerArm.R": Vector3(lerpf(20, 10, draw), lerpf(10, 130, draw), 0)})


func _breathe(p: Dictionary, length: float, amount: float) -> Array:
	var q := p.duplicate()
	q["Chest"] = (p.get("Chest", Vector3.ZERO) as Vector3) + Vector3(amount, 0, 0)
	q["Head"] = (p.get("Head", Vector3.ZERO) as Vector3) - Vector3(amount, 0, 0)
	q["y"] = float(p.get("y", 0.0)) - amount * 0.004
	return [[0.0, p], [length * 0.5, q], [length, p]]


func _gait(s: String) -> Array:
	var run := s.contains("run") or s == "sprint"
	var sprint := s == "sprint"
	var shamble := s.begins_with("enemy")
	var length := 0.62 if run else 1.0
	if sprint:
		length = 0.54
	var amp := 50.0 if run else 28.0
	var side := 0.0
	var dir := 1.0
	if s.ends_with("_b"):
		dir = -1.0
	elif s.ends_with("_l"):
		side = -1.0
	elif s.ends_with("_r"):
		side = 1.0
	if sprint:
		amp = 62.0
	var keys := []
	for i in 9:
		var ph := TAU * i / 8.0 * dir
		var sn := sin(ph)
		var cs := cos(ph)
		var f := amp * (0.35 if side != 0.0 else 1.0)
		var lift_r := maxf(0.0, cs) * (80.0 if run else 42.0) + 8.0
		var lift_l := maxf(0.0, -cs) * (80.0 if run else 42.0) + 8.0
		var roll := side * 22.0
		var p := {
			"UpperLeg.R": Vector3(sn * f + 8.0, 0, sn * roll), "LowerLeg.R": Vector3(-lift_r, 0, 0), "Foot.R": Vector3(lift_r * 0.3 - sn * f * 0.3, 0, 0),
			"UpperLeg.L": Vector3(-sn * f + 8.0, 0, -sn * roll), "LowerLeg.L": Vector3(-lift_l, 0, 0), "Foot.L": Vector3(lift_l * 0.3 + sn * f * 0.3, 0, 0),
			"Hips": Vector3(0, sn * 6.0 * dir, 0), "Spine": Vector3(-20.0 if sprint else (-11.0 if run else -4.0), 0, -side * 5.0), "Chest": Vector3(-4, -sn * 14.0, 0), "Head": Vector3(8.0 if run else 2.0, sn * 8.0, 0),
			"UpperArm.R": Vector3(-sn * amp * 0.8 + 8.0, 0, 12), "LowerArm.R": Vector3(70.0 if run else 26.0, 0, 0), "UpperArm.L": Vector3(sn * amp * 0.8 + 8.0, 0, -12), "LowerArm.L": Vector3(70.0 if run else 26.0, 0, 0),
			"y": -0.05 + absf(sn) * -0.04 + (0.05 if run else 0.0) * absf(cs)}
		if shamble:
			p = _mix(p, {"Spine": Vector3(-24, 0, sn * 8), "Chest": Vector3(-12, sn * 10, 0), "Head": Vector3(16, 0, -sn * 12), "UpperArm.R": Vector3(34 + sn * 10, 0, 10), "LowerArm.R": Vector3(30, 0, 0), "UpperArm.L": Vector3(24 - sn * 14, 0, -10), "LowerArm.L": Vector3(44, 0, 0)})
		if s == "swim":
			p = {"Hips": Vector3(-70, 0, 0), "y": -0.2, "Head": Vector3(45, 0, 0), "UpperArm.R": Vector3(110 + sn * 50, 0, 30 + cs * 30), "UpperArm.L": Vector3(110 + sn * 50, 0, -30 - cs * 30), "UpperLeg.R": Vector3(sn * 20, 0, 0), "UpperLeg.L": Vector3(-sn * 20, 0, 0)}
		keys.append([length * i / 8.0, p])
	return keys


func _roll(s: String, length: float) -> Array:
	var keys := []
	if s == "dodge_b":
		return [[0.0, _crouch(0.2)], [0.12, _mix(_air(), {"Spine": Vector3(-20, 0, 0)})], [0.34, _crouch(0.28)], [length, GUARD]]
	var axis := Vector3(-1, 0, 0)
	if s == "dodge_l":
		axis = Vector3(0, 0, 1)
	elif s == "dodge_r":
		axis = Vector3(0, 0, -1)
	var tuck := {"Spine": Vector3(-42, 0, 0), "Chest": Vector3(-30, 0, 0), "Head": Vector3(-34, 0, 0), "UpperArm.R": Vector3(70, 20, 0), "LowerArm.R": Vector3(80, 0, 0), "UpperArm.L": Vector3(70, -20, 0), "LowerArm.L": Vector3(80, 0, 0),
		"UpperLeg.R": Vector3(110, 0, 0), "LowerLeg.R": Vector3(-115, 0, 0), "UpperLeg.L": Vector3(110, 0, 0), "LowerLeg.L": Vector3(-115, 0, 0)}
	keys.append([0.0, _crouch(0.15)])
	for i in range(1, 8):
		var f := i / 8.0
		keys.append([length * 0.72 * f, _mix(tuck, {"Hips": axis * 360.0 * f, "y": -0.52 - 0.06 * sin(PI * f)})])
	keys.append([length * 0.76, _crouch(0.25)])
	keys.append([length, GUARD])
	return keys


# --- creatures ---

func _creature_poses(n: StringName) -> Array:
	var s := String(n)
	var t := Timing.of(n)
	var length: float = t.length
	var hit := Timing.hit_time(n)
	if rig != "quadruped":
		var up := {"y": 0.08, "Chest": Vector3(0, 60, 0), "Tail": Vector3(12, 0, 0), "UpperArm.R": Vector3(0, 0, 28), "UpperArm.L": Vector3(0, 0, -28)}
		match s:
			"attack_1", "attack_2", "attack_3", "howl":
				return [[0.0, {}], [hit * 0.7, {"y": 0.2, "z": 0.15, "Hips": Vector3(24, 0, 0), "UpperArm.R": Vector3(0, 0, 60), "UpperArm.L": Vector3(0, 0, -60)}], [hit, {"y": -0.1, "z": -0.35, "Hips": Vector3(-30, 0, 0)}], [length, {}]]
			"hit", "stagger":
				return [[0.0, {}], [0.08, {"Hips": Vector3(35, 0, 15), "z": 0.15}], [length, {}]]
			"death":
				return [[0.0, {}], [0.3, {"y": 0.2, "Hips": Vector3(0, 90, 40)}], [0.8, {"y": -1.1, "Hips": Vector3(80, 180, 80)}], [length, {"y": -1.1, "Hips": Vector3(80, 180, 80)}]]
		return [[0.0, {"UpperArm.R": Vector3(0, 0, -18), "UpperArm.L": Vector3(0, 0, 18)}], [0.45, up], [0.9, {"UpperArm.R": Vector3(0, 0, -18), "UpperArm.L": Vector3(0, 0, 18)}]]
	var base := {"Tail": Vector3(22, 0, 0), "Head": Vector3(-8, 0, 0)}
	match s:
		"idle":
			return [[0.0, base], [1.2, _mix(base, {"Chest": Vector3(2, 0, 0), "Head": Vector3(-12, 10, 0), "Tail": Vector3(26, 12, 0), "y": -0.015})], [2.4, base]]
		"walk", "run", "sprint":
			var run := s != "walk"
			var keys := []
			var amp := 46.0 if run else 24.0
			length = 0.44 if run else 0.85
			for i in 9:
				var p := TAU * i / 8.0
				var pr := p + (0.5 if run else PI)
				var back := p + (PI * 0.9 if run else PI * 0.5)
				keys.append([length * i / 8.0, _mix(base, {
					"UpperArm.R": Vector3(sin(p) * amp, 0, 0), "LowerArm.R": Vector3(-maxf(0.0, cos(p)) * amp * 1.3, 0, 0), "UpperArm.L": Vector3(sin(pr) * amp, 0, 0), "LowerArm.L": Vector3(-maxf(0.0, cos(pr)) * amp * 1.3, 0, 0),
					"UpperLeg.R": Vector3(sin(back) * amp, 0, 0), "LowerLeg.R": Vector3(-maxf(0.0, cos(back)) * amp, 0, 0), "UpperLeg.L": Vector3(sin(back + pr - p) * amp, 0, 0), "LowerLeg.L": Vector3(-maxf(0.0, cos(back + pr - p)) * amp, 0, 0),
					"Hips": Vector3(sin(p) * (9.0 if run else 2.0), 0, 0), "Chest": Vector3(-sin(p) * (14.0 if run else 2.0), 0, 0), "Neck": Vector3(-14 if run else 0, 0, 0), "Tail": Vector3(30, sin(p) * 10, 0), "y": sin(p * (1.0 if run else 2.0)) * (0.07 if run else 0.015)})])
			return keys
		"attack_1", "attack_2", "attack_3":
			var big := 1.0 if s == "attack_1" else 1.5
			var wind := _mix(base, {"y": -0.12, "z": 0.16 * big, "Hips": Vector3(6, 0, 0), "Neck": Vector3(26, 0, 0), "Head": Vector3(16, 0, 0), "UpperArm.R": Vector3(-20, 0, 0), "UpperArm.L": Vector3(-20, 0, 0)})
			var go := _mix(base, {"y": 0.05 * big, "z": -0.35 * big, "Neck": Vector3(-24, 0, 0), "Head": Vector3(14, 0, 0), "Jaw": Vector3(34, 0, 0), "UpperArm.R": Vector3(48, 0, 0), "LowerArm.R": Vector3(-20, 0, 0), "UpperArm.L": Vector3(56, 0, 0), "LowerArm.L": Vector3(-20, 0, 0), "UpperLeg.R": Vector3(-30, 0, 0), "UpperLeg.L": Vector3(-30, 0, 0)})
			return [[0.0, base], [hit * 0.6, wind], [hit * 0.82, wind], [hit, go], [lerpf(hit, length, 0.4), _mix(go, {"Jaw": Vector3.ZERO})], [length, base]]
		"hit":
			return [[0.0, base], [0.07, _mix(base, {"Chest": Vector3(14, 12, 0), "Head": Vector3(20, 16, 0), "z": 0.08})], [length, base]]
		"stagger":
			return [[0.0, base], [0.1, _mix(base, {"Chest": Vector3(20, 14, 10), "Head": Vector3(30, 24, 0), "z": 0.2, "y": -0.1})], [length * 0.6, _mix(base, {"Chest": Vector3(-16, -8, -8), "Neck": Vector3(-30, 0, 0), "y": -0.16, "z": 0.14})], [length, base]]
		"death":
			var lie := _mix(base, {"Hips": Vector3(0, 0, 86), "y": -0.56, "Neck": Vector3(-20, 0, 0), "UpperArm.R": Vector3(30, 0, 0), "UpperLeg.R": Vector3(-24, 0, 0)})
			return [[0.0, base], [0.2, _mix(base, {"y": -0.25, "Neck": Vector3(-30, 0, 0)})], [0.5, lie], [length, lie]]
		"howl":
			return [[0.0, base], [0.35, _mix(base, {"Neck": Vector3(34, 0, 0), "Head": Vector3(34, 0, 0), "Jaw": Vector3(20, 0, 0)})], [1.1, _mix(base, {"Neck": Vector3(36, 0, 0), "Head": Vector3(36, 0, 0), "Jaw": Vector3(26, 0, 0)})], [length, base]]
	return [[0.0, base], [length, base]]
