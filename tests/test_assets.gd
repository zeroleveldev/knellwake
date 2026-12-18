extends RefCounted
## Asset contract: every canonical file, bone, clip and timing entry exists, loops loop, and triangle budgets hold.

const RACES := ["human", "elf", "dwarf", "stoneborn", "fenn", "ashkin"]
const WEAPONS := ["dagger", "sword", "mace", "greatsword", "greataxe", "staff", "bow", "shield", "focus"]
const HUMANOID_ENEMIES := ["rootbound", "brigand", "drowned", "reaver", "sentinel", "revenant", "ice_golem", "ashen_soldier", "magma_brute", "mirror_knight"]
const CREATURES := ["wolf", "spitter", "wisp", "scarab", "rime_wolf", "cinder_hound", "shardling", "wyrmlet", "old_antler", "hawk"]
const POSTS := ["spark_post", "mending_post"]
const BOSSES := {
	"hroda": ["boss_cast", "boss_charge", "boss_roar", "boss_slam", "boss_sweep"],
	"sallow": ["boss_cast", "boss_roar", "boss_slam", "boss_special", "boss_sweep", "boss_volley"],
	"azhkarat": ["boss_beam", "boss_leap", "boss_roar", "boss_slam", "boss_sweep", "boss_volley"],
	"jorund": ["boss_charge", "boss_leap", "boss_roar", "boss_slam", "boss_slash_1", "boss_slash_2", "boss_slash_3"],
	"vharn": ["boss_cast", "boss_charge", "boss_roar", "boss_slam", "boss_special", "boss_spin", "boss_sweep", "boss_volley"],
	"osmerath": ["boss_beam", "boss_cast", "boss_roar", "boss_slam", "boss_slash_1", "boss_slash_2", "boss_slash_3", "boss_special", "boss_volley"],
}
const MOUNTS := ["elk", "horse", "strider_lizard", "ram", "ember_cat", "glass_stag"]
const BONES := ["Root", "Hips", "Spine", "Chest", "Neck", "Head", "Shoulder.L", "Shoulder.R", "UpperArm.L", "UpperArm.R", "LowerArm.L", "LowerArm.R",
	"Hand.L", "Hand.R", "UpperLeg.L", "UpperLeg.R", "LowerLeg.L", "LowerLeg.R", "Foot.L", "Foot.R", "Weapon.R", "Weapon.L"]
const HUMANOID_CLIPS := "idle* idle_combat* walk_f* walk_b* walk_l* walk_r* run_f* run_b* run_l* run_r* sprint* jump fall* land \
dodge_f dodge_b dodge_l dodge_r block* block_hit parry guard_break hit_f hit_b stagger knockdown get_up death death_2 \
attack_light_1h_1 attack_light_1h_2 attack_light_1h_3 attack_light_1h_4 attack_heavy_1h_1 attack_heavy_1h_2 attack_light_2h_1 attack_light_2h_2 attack_light_2h_3 \
attack_heavy_2h_1 attack_heavy_2h_2 attack_light_dagger_1 attack_light_dagger_2 attack_light_dagger_3 attack_light_dagger_4 attack_light_dagger_5 \
attack_heavy_dagger_1 attack_heavy_dagger_2 attack_light_staff_1 attack_light_staff_2 attack_light_staff_3 attack_heavy_staff_1 bow_draw bow_aim* bow_release bow_heavy_release \
cast_forward cast_up cast_ground cast_channel* cast_self dash_strike spin_attack* leap leap_slam throw shout summon \
interact pickup drink mount dismount ride_idle* ride_run* sit* talk* work* cheer \
enemy_slash_1 enemy_slash_2 enemy_slash_3 enemy_overhead enemy_thrust enemy_sweep enemy_cast enemy_shoot enemy_walk* enemy_run* enemy_idle*"
const CREATURE_CLIPS := "idle* walk* run* attack_1 attack_2 attack_3 hit stagger death howl"
const HAWK_CLIPS := "idle* walk* run* sprint* flap* glide* dive* attack_1 hit stagger death howl"
const POST_CLIPS := "idle* pulse attack_1 hit death"
const MOUNT_CLIPS := "idle* walk* run* sprint* jump"
const BOSS_BASE := "idle* idle_combat* walk_f* walk_b* walk_l* walk_r* run_f* run_b* run_l* run_r* sprint* stagger hit_f hit_b death boss_roar"
const SPEED := ["walk_f", "run_f", "walk", "run", "sprint"]

var t: Variant
var timing: Dictionary

func run(t_: Variant) -> void:
	t = t_
	timing = JSON.parse_string(FileAccess.get_file_as_string(AssetKit.TIMING))
	t.ok(timing.size() > 300, "timing.json loads")
	var lib := AssetKit.humanoid_library()
	_clips(lib, HUMANOID_CLIPS, "", "humanoid")
	for k: String in ["walk_f", "run_f", "sprint", "enemy_walk", "ride_run"]:
		t.ok(timing.get(k, {}).get("speed", 0.0) > 0.0, "humanoid %s has a reference speed" % k)
	for r: String in RACES:
		var n := _load("characters/" + r)
		if n == null:
			continue
		_bones(n, BONES, r)
		for m: String in ["body", "head", "hair_0", "armor_light", "armor_medium", "armor_heavy"]:
			t.ok(AssetKit.part(n, m) != null, "%s has mesh %s" % [r, m])
		var heaviest := 0
		for a: String in ["light", "medium", "heavy"]:
			heaviest = maxi(heaviest, _tris(AssetKit.part(n, "armor_" + a)))
		var hair := 0
		for m: MeshInstance3D in n.find_children("hair_*", "MeshInstance3D", true, false):
			hair = maxi(hair, _tris(m))
		var tris := _tris(AssetKit.part(n, "body")) + _tris(AssetKit.part(n, "head")) + hair + heaviest
		t.ok(tris <= 9000, "%s with heavy armour within 9k tris (%d)" % [r, tris])
		var slots := _slots(n)
		for s: String in ["skin", "hair", "cloth", "metal", "accent"]:
			t.ok(s in slots, "%s has material slot %s" % [r, s])
		n.free()
	for w: String in WEAPONS:
		for i in range(1, 5):
			var n := _load("weapons/%s_%d" % [w, i])
			if n:
				var tris := _total(n)
				t.ok(tris > 0 and tris <= 600, "weapon %s_%d within 600 tris (%d)" % [w, i, tris])
				n.free()
	for e: String in HUMANOID_ENEMIES:
		var n := _load("enemies/" + e)
		if n:
			_bones(n, BONES, e)
			t.ok(_total(n) <= 4000, "%s within 4k tris (%d)" % [e, _total(n)])
			n.free()
	for e: String in CREATURES + POSTS:
		_model("enemies/" + e, e, HAWK_CLIPS if e == "hawk" else POST_CLIPS if e in POSTS else CREATURE_CLIPS, 4000)
	for b: String in BOSSES:
		var need := BOSS_BASE
		for c: String in BOSSES[b]:
			need += " " + c
		_model("bosses/" + b, b, need, 12000)
	for m: String in MOUNTS:
		var n := _model("mounts/" + m, m, MOUNT_CLIPS, 6000, false)
		if n:
			t.ok(AssetKit.skeleton(n).find_bone("Seat") >= 0, "%s has a Seat bone" % m)
			t.ok(AssetKit.part(n, "saddle") != null, "%s has a saddle mesh" % m)
			n.free()

func _load(path: String) -> Node3D:
	var ok := ResourceLoader.exists("res://assets/%s.glb" % path)
	t.ok(ok, "asset %s exists" % path)
	return (load("res://assets/%s.glb" % path) as PackedScene).instantiate() if ok else null

## A model with its own clips: every listed clip exists with its timing entry, loops match, and the budget holds.
func _model(path: String, key: String, need: String, budget: int, free := true) -> Node3D:
	var n := _load(path)
	if n == null:
		return null
	var p := AssetKit.player(n)
	t.ok(p != null and AssetKit.skeleton(n) != null, "%s is rigged and animated" % key)
	if p:
		_clips(p.get_animation_library(&""), need, key + "/", key)
	var tris := _total(n)
	t.ok(tris > 0 and tris <= budget, "%s within %d tris (%d)" % [key, budget, tris])
	t.ok("glow" in _slots(n) or "skin" in _slots(n), "%s uses the named material slots" % key)
	if free:
		n.free()
		return null
	return n

func _clips(lib: AnimationLibrary, need: String, prefix: String, who: String) -> void:
	for tok: String in need.split(" ", false):
		var loops := tok.ends_with("*")
		var c := tok.trim_suffix("*")
		var a := lib.get_animation(c) if lib.has_animation(c) else null
		t.ok(a != null, "%s has clip %s" % [who, c])
		var e: Dictionary = timing.get(prefix + c, {})
		t.ok(not e.is_empty(), "timing has %s%s" % [prefix, c])
		if a == null or e.is_empty():
			continue
		t.eq(a.loop_mode != Animation.LOOP_NONE, loops, "%s %s loop flag" % [who, c])
		t.eq(bool(e.get("loop", false)), loops, "%s %s timing loop flag" % [who, c])
		t.near(a.length, float(e.length), "%s %s timing length" % [who, c], 0.05)
		for h: float in e.get("hits", []):
			t.ok(h >= 0.0 and h <= a.length, "%s %s hit inside clip" % [who, c])
		if c in SPEED:
			t.ok(float(e.get("speed", 0.0)) > 0.0, "%s %s has a reference speed" % [who, c])

func _bones(n: Node, bones: Array, who: String) -> void:
	var sk := AssetKit.skeleton(n)
	t.ok(sk != null, "%s has a skeleton" % who)
	if sk:
		for b: String in bones:
			t.ok(sk.find_bone(b) >= 0, "%s has bone %s" % [who, b])

func _tris(m: MeshInstance3D) -> int:
	if m == null or m.mesh == null:
		return 0
	var n := 0
	for i in m.mesh.get_surface_count():
		var arr := m.mesh.surface_get_arrays(i)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		n += idx.size() / 3 if idx.size() else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n

func _total(n: Node) -> int:
	var s := 0
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		s += _tris(m)
	return s

func _slots(n: Node) -> Array:
	var out := []
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if m.mesh:
			for i in m.mesh.get_surface_count():
				var mat := m.mesh.surface_get_material(i)
				if mat and not mat.resource_name in out:
					out.append(mat.resource_name)
	return out
