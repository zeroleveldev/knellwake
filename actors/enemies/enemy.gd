class_name Enemy
extends Actor
## Any creature that fights by itself: enemies, elites, companions, posts. Built from a DB.enemy row and a level.
## Spawn with Enemy.spawn(row_or_id, level, position, options).
##
## Scaling: data/enemies.gd `scaled()` is used when it exists. Otherwise, with m = CharacterData.ilvl_mult(level) = 1.09^(level-1):
##   health = row.health * m * (1 + 0.04 * (level - 1))   gear grows by m and attributes add about 4% per level
##   damage = row.damage * m ^ 0.75                       player health grows more slowly than player damage

signal died_at(enemy: Enemy)
signal target_changed(target: Combatant)

enum State { IDLE, HIDDEN, ALERT, FIGHT, ATTACK, STAGGER, RETURN, DEAD }

## ring: preferred distance band while waiting. strafe: share of speed used to circle. retreat: seconds of backing off after a blow.
## cost: attack tokens taken. armor: poise cannot break a wind-up. guard: blocks while waiting.
const STYLES := {
	"melee": {"ring": [2.6, 4.0], "strafe": 0.45, "retreat": 0.4, "cost": 1.0},
	"pack": {"ring": [4.2, 6.2], "strafe": 0.75, "retreat": 1.1, "cost": 1.0, "flank": true},
	"brute": {"ring": [0.0, 2.2], "strafe": 0.0, "retreat": 0.0, "cost": 1.0, "armor": true},
	"skirmisher": {"ring": [4.0, 6.0], "strafe": 0.6, "retreat": 1.3, "cost": 1.0, "evade": 0.35},
	"swarm": {"ring": [1.2, 2.4], "strafe": 0.3, "retreat": 0.25, "cost": 0.5},
	"ranged": {"ring": [9.0, 14.0], "strafe": 0.35, "retreat": 0.0, "cost": 0.75, "ranged": true, "flee_at": 6.0},
	"caster": {"ring": [8.0, 13.0], "strafe": 0.3, "retreat": 0.0, "cost": 0.75, "ranged": true, "flee_at": 5.0},
	"guardian": {"ring": [2.4, 3.6], "strafe": 0.25, "retreat": 0.0, "cost": 1.0, "guard": true, "leash": 16.0},
	"ambusher": {"ring": [2.2, 3.6], "strafe": 0.3, "retreat": 0.3, "cost": 1.0, "hidden": true},
	"flee": {"ring": [30.0, 60.0], "strafe": 0.0, "retreat": 0.0, "cost": 1.0},
	"boss": {"ring": [0.0, 4.5], "strafe": 0.25, "retreat": 0.0, "cost": 0.0, "armor": true, "leash": 60.0},
	"companion": {"ring": [1.5, 3.0], "strafe": 0.3, "retreat": 0.3, "cost": 0.0},
	"post": {"ring": [0.0, 99.0], "strafe": 0.0, "retreat": 0.0, "cost": 0.0, "ranged": true},
}
const SIGHT := 15.0
const SIGHT_HALF_ANGLE := 1.15
const HEARING := 5.0
const LEASH := 34.0
const THINK := 0.16 ## seconds between decisions
const TURN := 7.0
const COMMIT := 0.14 ## facing is locked this long before the blow lands
const GLINT_LEAD := 0.34
const CORPSE_TIME := 5.0

static var _scene: PackedScene
static var _boss_scene: PackedScene

var enemy_id := &""
var row: Dictionary = {}
var level := 1
var tier := "normal"
var display_name := ""
var title := ""
var family := &""
var modifiers: Array[StringName] = []
var group_id := &"" ## enemies of one group wake together
var home := Vector3.ZERO
var leash := LEASH
var patrol: PackedVector3Array = [] ## optional route; otherwise they wander near home
var state := State.IDLE
var lod := 0
var summoner: Actor
var life_left := INF
var gives_reward := true
var shield := 0.0
var max_shield := 0.0

var _style: Dictionary = STYLES["melee"]
var _ai := "melee"
var _speed := 3.5
var _attacks: Array[Dictionary] = []
var _side_attacks: Array[Dictionary] = [] ## fired between blows, from modifiers
var _cd: Dictionary[StringName, float] = {}
var _attack: Dictionary
var _cast: Cast
var _t := 0.0
var _windup := 0.0
var _active := 0.0
var _recover := 0.0
var _pace := 1.0
var _fired := false
var _glinted := false
var _marker: Telegraph
var _think := 0.0
var _wish := Vector3.ZERO
var _wish_speed := 0.0
var _strafe := 1.0
var _retreat := 0.0
var _state_len := 0.0
var _lost := 0.0
var _turn_to := Vector3.ZERO
var _wander := 0.0
var _wander_to := Vector3.ZERO
var _patrol_i := 0
var _stationary := false
var _guard_meter := 0.0
var _shield_wait := 0.0
var _blink_cd := 0.0
var _trail_from := Vector3.ZERO
var _evade_cd := 0.0
var _aura_cd := 0.0
var _anim_debt := 0.0
var _frame := 0
var _dead_t := 0.0
var _stuck := 0.0
var _gen := 0 ## split generation
var _ward_node: MeshInstance3D
var _token_wait := 0.0


# --- spawning ---

## options: parent, team, modifiers (ids), random_modifiers (count), group, patrol, home, reward, facing (yaw), toll_tier, scale
static func spawn(what: Variant, p_level: int, at: Vector3, options := {}) -> Enemy:
	var r: Dictionary = what if what is Dictionary else DB.enemy(StringName(what))
	if r.is_empty():
		return null
	if _scene == null:
		_scene = load("res://actors/enemies/enemy.tscn")
		_boss_scene = load("res://actors/bosses/boss.tscn")
	var e := (_boss_scene if String(r.get("tier", "")) == "boss" else _scene).instantiate() as Enemy
	var parent: Node = options.get("parent")
	if parent == null:
		parent = Game.world if is_instance_valid(Game.world) else (Game.player.get_parent() if is_instance_valid(Game.player) else CombatDirector.instance())
	e.position = at
	parent.add_child(e)
	e.global_position = at
	e.setup(r, p_level, options)
	e.reset_physics_interpolation()
	return e


## A companion made by a `summon` ability. Units flagged `companion` take their numbers from the owner.
static func spawn_unit(unit: Variant, owner_actor: Actor, at: Vector3, ability := {}) -> Enemy:
	var e := spawn(unit, owner_actor.combatant.level, at, {"parent": owner_actor.get_parent(), "team": owner_actor.combatant.team, "reward": owner_actor.combatant.team != 0, "owner": owner_actor})
	if e:
		e.life_left = float(ability.get("duration", 20.0)) * owner_actor.stats.mult(&"summon_duration")
		e.rotation.y = owner_actor.rotation.y
		e.target = owner_actor.target if owner_actor.combatant.team != 0 else null
		if e.target:
			e._set_state(State.FIGHT)
		CombatDirector.instance().fx.burst(&"summon", StringName(ability.get("damage_type", &"hollow")), at, 1.4)
	return e


func setup(r: Dictionary, p_level: int, options := {}) -> void:
	row = r
	enemy_id = StringName(r.get("id", &""))
	family = StringName(r.get("family", &""))
	tier = String(r.get("tier", "normal"))
	display_name = String(r.get("name", "?"))
	title = String(r.get("title", ""))
	level = p_level
	summoner = options.get("owner")
	gives_reward = options.get("reward", true)
	group_id = StringName(options.get("group", &""))
	home = options.get("home", global_position)
	patrol = PackedVector3Array(options.get("patrol", []))
	rotation.y = float(options.get("facing", randf() * TAU))
	_gen = int(options.get("generation", 0))
	if combatant == null:
		_init_actor()
	combatant.team = int(options.get("team", 1))
	_ai = String(r.get("ai", "melee"))
	_ai = {"guard": "guardian"}.get(_ai, _ai)
	_style = STYLES.get(_ai, STYLES["melee"])
	leash = float(_style.get("leash", LEASH))
	_stationary = r.get("stationary", _ai == "post") or float(r.get("speed", 3.5)) <= 0.0
	_speed = float(r.get("speed", 3.5))
	var size := float(r.get("scale", 1.0)) * float(options.get("scale", 1.0))
	_apply_numbers(int(options.get("toll_tier", 0)))
	_shape(size)
	visual = CharacterVisual.new()
	add_child(visual)
	visual.shambling = String(r.get("model", "")) in ["rootbound", "drowned", "revenant"]
	var folder := "bosses/" if tier == "boss" else ("characters/" if String(r.get("rig", "")) == "humanoid" and ResourceLoader.exists("res://assets/characters/%s.glb" % r.get("model", "")) else "enemies/")
	visual.setup(folder + String(r.get("model", "brigand")), String(r.get("model", "brigand")), String(r.get("rig", "humanoid")), size)
	_arm()
	for a: Dictionary in r.get("attacks", []):
		_attacks.append(_prepare(a))
	if _style.get("ranged", false) and not _stationary and not _attacks.is_empty():
		# Keep a distance from which something can actually be used.
		var reach: float = _attacks.reduce(func(m: float, x: Dictionary) -> float: return maxf(m, float(x.use_range)), 0.0)
		if reach < float(_style.ring[1]):
			_style = _style.duplicate()
			_style["ring"] = [minf(float(_style.ring[0]), reach * 0.55), reach * 0.85]
			_style["flee_at"] = minf(float(_style.get("flee_at", 0.0)), reach * 0.4)
	var mods: Array = options.get("modifiers", [])
	for id: Variant in mods:
		_add_modifier(StringName(id))
	for id in EliteMods.pick(int(options.get("random_modifiers", 0))):
		_add_modifier(id)
	combatant.level = level
	combatant.setup(level)
	if max_shield > 0.0:
		max_shield *= combatant.max_health()
		shield = max_shield
	combatant.damage_filter = _filter_damage
	if _style.get("guard", false):
		stats.set_base(&"block_power", 0.65)
		combatant.stamina_for_block = _pay_guard
		_guard_meter = 1.0
	_strafe = 1.0 if randf() < 0.5 else -1.0
	_think = randf() * THINK
	_wander = randf_range(1.0, 6.0)
	_wander_to = home
	if _style.get("hidden", false):
		_set_state(State.HIDDEN)


func _apply_numbers(toll_tier: int) -> void:
	var health := float(row.get("health", 40.0))
	var damage := float(row.get("damage", 8.0))
	var armor := float(row.get("armor", 0.0))
	var poise := float(row.get("poise", 20.0))
	if summoner and row.get("companion", false):
		# Companion rows are shares of the owner: health of maximum health, power of weapon damage.
		health *= summoner.combatant.max_health()
		damage = summoner.stats.value(&"weapon_damage") * summoner.stats.mult(&"summon_damage") * maxf(0.1, float(row.get("damage", 1.0)))
	else:
		var table := DB.Enemies as GDScript
		if _has_static(table, &"scaled"):
			var s: Dictionary = table.call(&"scaled", row, level, toll_tier)
			level = int(s.get("level", level))
			health = s.health
			damage = s.damage
			armor = s.armor
			poise = s.poise
		else:
			var m := CharacterData.ilvl_mult(level + 2 * toll_tier)
			health *= m * (1.0 + 0.04 * (level - 1))
			damage *= pow(m, 0.75)
			armor *= (60.0 + 22.0 * level) / 82.0
		if summoner and summoner.combatant.team == 0:
			damage *= summoner.stats.mult(&"summon_damage")
	for pair: Array in [[&"max_health", health], [&"weapon_damage", damage], [&"armor", armor], [&"poise", poise], [&"crit_damage", 1.5]]:
		stats.set_base(pair[0], pair[1])
	var resist: Dictionary = row.get("resist", {})
	for t: Variant in resist:
		stats.set_base(StringName(String(t) + "_resist"), float(resist[t]))


static var _static_cache: Dictionary[String, bool] = {}
static func _has_static(s: GDScript, m: StringName) -> bool:
	var key := s.resource_path + m
	if not _static_cache.has(key):
		_static_cache[key] = s.get_script_method_list().any(func(d: Dictionary) -> bool: return d.name == m)
	return _static_cache[key]


func _shape(size: float) -> void:
	var r := PlaceholderRig.rig_of(String(row.get("model", "")), String(row.get("rig", "humanoid")))
	var wide := r == "quadruped"
	radius = (0.55 if wide else 0.42) * size
	height = (1.15 if wide else 1.8) * size
	if tier == "boss":
		radius = maxf(radius, 0.9 * size)
		height = maxf(height, 2.6 * size)
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(height, radius * 2.0 + 0.02)
	var shape := $Shape as CollisionShape3D
	shape.shape = cap
	shape.position.y = cap.height * 0.5 + 0.02


func _arm() -> void:
	if not visual.is_humanoid:
		return
	var w := String(row.get("weapon", ""))
	if w == "":
		for a: Dictionary in row.get("attacks", []):
			var k := String(a.get("anim", ""))
			if k == "enemy_shoot":
				w = "bow"
			elif k.contains("cast") and w == "":
				w = "staff"
		if w == "":
			w = {"brute": "mace", "boss": "greataxe", "guardian": "sword", "companion": "sword"}.get(_ai, "sword")
	if visual.is_placeholder or visual.is_humanoid and row.has("weapon"):
		visual.set_weapon(&"L" if w == "bow" else &"R", "", w)
		if _style.get("guard", false):
			visual.set_weapon(&"L", "", "shield")


## Attack rows in the data use range for "how close before using it"; reach (or range) is what the blow covers.
func _prepare(a: Dictionary) -> Dictionary:
	var d := a.duplicate(true)
	d["use_range"] = float(a.get("range", 2.5)) * (1.0 if String(a.kind) not in ["melee_arc", "nova"] else maxf(1.0, scale_factor()))
	if a.has("reach"):
		d["range"] = a.reach
	match String(a.kind):
		"melee_arc":
			d["range"] = float(d.get("range", 2.5)) * maxf(1.0, scale_factor()) + 0.25
			d["sweep"] = clampf(float(a.get("active", 0.15)) / maxi(1, int(a.get("hits", 1))), 0.08, 0.3)
			d["hit_interval"] = maxf(0.12, float(a.get("active", 0.15)) / maxi(1, int(a.get("hits", 1))))
		"dash_strike":
			d["dash_time"] = maxf(0.12, float(a.get("active", 0.3)))
		"leap":
			d["air_time"] = maxf(0.3, float(a.get("active", 0.4)))
		"projectile":
			d["range"] = maxf(float(d.get("range", 18.0)) * 1.6, 12.0)
		"beam":
			d["width"] = float(a.get("width", 0.8))
	if a.has("repeat"):
		d["repeat_gap"] = float(a.get("repeat_gap", 0.75))
	_cd[StringName(d.id)] = randf_range(0.0, float(a.get("cooldown", 2.0)) * 0.5)
	return d


func scale_factor() -> float:
	return visual.scale.x if visual else 1.0


func _add_modifier(id: StringName) -> void:
	var m := EliteMods.get_mod(id)
	if m.is_empty() or id in modifiers:
		return
	modifiers.append(id)
	if m.has("mods"):
		stats.add_buff(StringName("mod_" + String(id)), m.mods)
	for s: Variant in m.get("immune", []):
		combatant.immune[StringName(s)] = true
	for a: Dictionary in m.get("attacks", []):
		_side_attacks.append(_prepare(a))
		_cd[StringName(a.id)] = randf_range(2.0, float(a.get("cooldown", 5.0)))
	if m.has("shield"):
		max_shield = float(m.shield)
		_make_ward(m.color)
	_blink_cd = float(m.get("blink", 0.0))
	var c: Color = m.color
	c.a = 0.75
	visual.set_rim(c)


func _make_ward(c: Color) -> void:
	_ward_node = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = maxf(radius * 2.0, height * 0.62)
	s.height = s.radius * 2.0
	s.radial_segments = 16
	s.rings = 8
	_ward_node.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	c.a = 0.16
	mat.albedo_color = c
	_ward_node.material_override = mat
	_ward_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ward_node.position.y = height * 0.5
	add_child(_ward_node)


func has_modifier_key(key: String) -> Variant:
	for id in modifiers:
		var m := EliteMods.get_mod(id)
		if m.has(key):
			return m[key]
	return null


# --- frame ---

func set_lod(l: int) -> void:
	if l == lod or state == State.DEAD:
		return
	lod = l
	var awake := l < 2
	set_physics_process(awake)
	set_process(awake)
	combatant.set_physics_process(awake)
	visual.visible = awake
	if not awake:
		if state != State.IDLE and state != State.HIDDEN:
			_drop_target()
			teleport(home)
			_set_state(State.IDLE)


func _process(delta: float) -> void:
	if hit_stop > 0.0 and state != State.DEAD:
		return
	_frame += 1
	_anim_debt = minf(_anim_debt + delta, 0.4)
	# Unseen and distant bodies animate rarely or not at all; the debt keeps clips in step with the fight.
	if not visual.on_screen() and tier != "boss" or lod == 1 and _frame % 4 != 0:
		return
	var v := velocity
	var b := global_basis
	visual.set_locomotion(Vector2(v.dot(b.x), -v.dot(b.z)) if drive_time <= 0.0 else Vector2.ZERO)
	visual.stance = 1.0 if state == State.FIGHT else 0.0
	visual.advance(_anim_debt * combatant.speed_factor())
	_anim_debt = 0.0


func _physics_process(delta: float) -> void:
	if lod == 1:
		# Cheap mode: a quarter of the ticks, no body physics.
		if (Engine.get_physics_frames() + get_instance_id()) % 4 != 0:
			return
		delta *= 4.0
	tick_common(delta)
	if state == State.DEAD:
		_tick_dead(delta)
		return
	if life_left != INF:
		life_left -= delta
		if life_left <= 0.0:
			dismiss()
			return
	if hit_stop > 0.0:
		hit_stop -= delta
		return
	_tick_modifiers(delta)
	var slow := combatant.speed_factor()
	visual.set_wash(status_wash(combatant) if not combatant.statuses.is_empty() else Color(0, 0, 0, 0))
	if slow <= 0.0:
		if state == State.ATTACK:
			_end_attack(0.3)
		move(Vector3.ZERO, 40.0, delta)
		return
	var pace := delta * slow * stats.mult(&"attack_speed")
	for id: StringName in _cd:
		if _cd[id] > 0.0:
			_cd[id] -= delta
	executor.tick(delta)
	_think -= delta
	match state:
		State.IDLE: _tick_idle(delta, slow)
		State.HIDDEN: _tick_hidden()
		State.ALERT: _tick_alert(delta)
		State.FIGHT: _tick_fight(delta, slow)
		State.ATTACK: _tick_attack(delta, pace)
		State.STAGGER: _tick_stagger(delta)
		State.RETURN: _tick_return(delta, slow)


func _set_state(s: State, length := 0.0) -> void:
	state = s
	_t = 0.0
	_state_len = length
	reeling = s == State.STAGGER
	untargetable = s == State.HIDDEN
	combatant.super_armor = has_modifier_key("anchored") != null
	if _style.get("guard", false):
		combatant.blocking = s == State.FIGHT and _guard_meter > 0.0
		if s == State.FIGHT:
			visual.play(&"block", 1.0, 0.2, true)
		elif s != State.ATTACK:
			visual.stop(0.1, true)


## Ground movement with steering, separation and cliffs already resolved into _wish.
func _go(delta: float, accel := 30.0) -> void:
	var v := _wish * _wish_speed * stats.mult(&"move_speed")
	if lod == 1 and drive_time <= 0.0:
		velocity = v
		var p := global_position + v * delta
		var y := HitQuery.ground(self, p, 1.5, 4.0)
		if not is_nan(y):
			global_position = Vector3(p.x, y, p.z)
		return
	move(v, accel, delta)
	_rescue_from_fall()


# --- calm ---

func _tick_idle(delta: float, slow: float) -> void:
	if _think <= 0.0:
		_think = THINK * 2.0
		if _look_for_target():
			return
		if summoner:
			_follow_owner()
		else:
			_stroll(slow)
	if _wish != Vector3.ZERO:
		face(_wish, TURN * 0.5 * delta)
	_go(delta, 12.0)
	_wander -= delta


func _stroll(slow: float) -> void:
	if _stationary:
		_wish = Vector3.ZERO
		return
	var d := _wander_to - global_position
	d.y = 0.0
	if d.length() > 0.7 and _wander > -8.0:
		_wish = _steer(d.normalized(), 1.2)
		_wish_speed = minf(1.6, _speed * 0.4) * slow
		return
	_wish = Vector3.ZERO
	if _wander <= 0.0:
		_wander = randf_range(3.0, 8.0)
		if not patrol.is_empty():
			_patrol_i = (_patrol_i + 1) % patrol.size()
			_wander_to = patrol[_patrol_i]
			_wander = 0.4
		else:
			var a := randf() * TAU
			_wander_to = home + Vector3(cos(a), 0.0, sin(a)) * randf_range(1.5, 6.0)


func _follow_owner() -> void:
	if not is_instance_valid(summoner) or summoner.combatant.dead:
		dismiss()
		return
	if _stationary:
		_wish = Vector3.ZERO
		return
	home = summoner.global_position
	var d := summoner.global_position - global_position
	d.y = 0.0
	if d.length() > 28.0:
		teleport(summoner.free_spot(summoner.global_position + summoner.global_basis.z * 2.0))
	if d.length() > 3.5:
		_wish = _steer(d.normalized(), 1.5)
		_wish_speed = _speed if d.length() > 6.0 else _speed * 0.6
	else:
		_wish = Vector3.ZERO


func _tick_hidden() -> void:
	visual.position.y = move_toward(visual.position.y, -height * 0.82, 0.03)
	if _think > 0.0:
		return
	_think = 0.2
	var c := CombatDirector.instance().nearest_hostile(combatant, global_position, 6.0)
	if c:
		_set_target(c)
		visual.position.y = 0.0
		CombatDirector.instance().fx.burst(&"erupt", &"physical", global_position, 1.8)
		_set_state(State.ALERT, 0.45)
		visual.play(&"get_up", 1.6, 0.02)


## Sight cone, short hearing radius, and line of sight.
func _look_for_target() -> bool:
	var reach := SIGHT if tier != "boss" else 20.0
	var at := summoner.global_position if summoner and is_instance_valid(summoner) else global_position
	var c := CombatDirector.instance().nearest_hostile(combatant, at if not _stationary else global_position, reach)
	if c == null:
		return false
	var b := c.body()
	var to := flat_to(b)
	if not summoner and flat_distance(b) > HEARING and (-global_basis.z).angle_to(to) > SIGHT_HALF_ANGLE:
		return false
	if not HitQuery.clear(combatant, HitQuery.center_of(self), HitQuery.center_of(b)):
		return false
	alert(c)
	return true


## Wakes this enemy and its group. Safe to call at any time (ambush events use it).
func alert(c: Combatant, spread := true) -> void:
	if c == null or c.dead or state in [State.DEAD, State.ALERT, State.FIGHT, State.ATTACK, State.STAGGER]:
		return
	if state == State.HIDDEN:
		visual.position.y = 0.0
	_set_target(c)
	if summoner or tier == "boss":
		_set_state(State.FIGHT)
	else:
		# The first to notice calls out; the rest react a beat later, so packs wake in a ripple.
		_set_state(State.ALERT, randf_range(0.35, 0.75) if spread else randf_range(0.15, 0.6))
		if spread and (visual.has_anim(&"howl") or tier == "elite"):
			visual.play(&"howl" if visual.has_anim(&"howl") else &"shout", 1.5, 0.1)
		Sfx.play(StringName("alert_" + String(row.get("sounds", ""))), global_position)
	if spread:
		for e in CombatDirector.instance().enemies:
			if e == self or e.combatant.team != combatant.team or e.summoner:
				continue
			var d := e.global_position.distance_squared_to(global_position)
			if group_id != &"" and e.group_id == group_id and d < 900.0 or e.family == family and d < 100.0:
				e.alert(c, false)


func _tick_alert(delta: float) -> void:
	_t += delta
	if _target_ok():
		face(flat_to(target.body()), TURN * delta)
	_wish = Vector3.ZERO
	_go(delta)
	if _t >= _state_len:
		visual.stop(0.2)
		_set_state(State.FIGHT)


func _set_target(c: Combatant) -> void:
	if c != target:
		target = c
		_lost = 0.0
		target_changed.emit(c)


func _target_ok() -> bool:
	return target != null and is_instance_valid(target) and target.is_inside_tree() and not target.dead


func _drop_target() -> void:
	target = null
	CombatDirector.instance().release_token(self)
	target_changed.emit(null)


func engaged() -> bool:
	return state in [State.ALERT, State.FIGHT, State.ATTACK, State.STAGGER]


# --- fighting ---

func _tick_fight(delta: float, slow: float) -> void:
	_retreat -= delta
	_evade_cd -= delta
	if not _target_ok():
		_drop_target()
		if not _look_for_target():
			_set_state(State.IDLE if summoner else State.RETURN)
		return
	var b := target.body()
	if _think <= 0.0:
		_think = THINK + randf() * 0.05
		if _think_fight(b, slow):
			return
	if not (_ai == "flee"):
		face(flat_to(b), TURN * delta)
	elif _wish != Vector3.ZERO:
		face(_wish, TURN * delta)
	_go(delta)


func _beyond_leash(b: Node3D) -> bool:
	return global_position.distance_to(home) > leash or flat_distance(b) > leash


## One decision: attack, or where to move until the next one. True when the state changed.
func _think_fight(b: Node3D, slow: float) -> bool:
	var dist := flat_distance(b) - radius - HitQuery.radius_of(b)
	if not summoner and _beyond_leash(b):
		_drop_target()
		_set_state(State.RETURN)
		combatant.invulnerable = true
		return true
	var visible_ := HitQuery.clear(combatant, HitQuery.center_of(self), HitQuery.center_of(b))
	_lost = 0.0 if visible_ else _lost + THINK
	if _lost > 8.0:
		_drop_target()
		_set_state(State.RETURN)
		return true
	_retarget(b)
	if not _target_ok():
		return false
	b = target.body()
	_fire_side_attacks(dist, visible_)
	if _style.has("evade") and _evade_cd <= 0.0 and dist < 2.8 and b is Player and (b as Player).state == Player.State.ATTACK and not (b as Player)._fired:
		_evade_cd = 3.5
		if randf() < float(_style.evade):
			var side := flat_to(b).cross(Vector3.UP) * _strafe - flat_to(b) * 0.6
			if not _blocked(side.normalized(), 3.0):
				drive(side.normalized() * 8.5, 0.28)
				return false
	var dir := CombatDirector.instance()
	var holds := dir._grants.has(get_instance_id())
	if _retreat <= 0.0 and visible_:
		var ready := _choose_attack(dist)
		if not ready.is_empty():
			if dir.request_token(self, target, float(_style.cost), _style.get("ranged", false)):
				_begin_attack(ready)
				return true
		elif not _style.get("ranged", false) and not holds and _any_ready():
			holds = dir.request_token(self, target, float(_style.cost), false)
	_wish_speed = _speed * slow
	if _stationary:
		_wish = Vector3.ZERO
		return false
	var to := flat_to(b)
	var ring: Array = _style.ring
	var near := float(ring[0]) * (0.5 + 0.5 * scale_factor())
	var far := float(ring[1]) * (0.5 + 0.5 * scale_factor())
	var go := Vector3.ZERO
	if _ai == "flee":
		go = -to
	elif _style.has("flee_at") and dist < float(_style.flee_at):
		go = -to
		_wish_speed *= 0.85
	elif _retreat > 0.0:
		go = -to if dist < far else Vector3.ZERO
		_wish_speed *= 0.6
	elif holds and _retreat <= 0.0 and not _style.get("ranged", false):
		go = to if dist > 0.4 else Vector3.ZERO # cleared to strike: close in
		_wish_speed *= 1.15
	elif dist > far or not visible_:
		go = to
	elif dist < near:
		go = -to
		_wish_speed *= 0.5
	if _style.get("guard", false) and dist < far + 3.0:
		_wish_speed *= 0.6
	var strafe := float(_style.strafe)
	if go == Vector3.ZERO and strafe > 0.0 or _retreat > 0.0 and strafe > 0.0:
		if randf() < 0.06:
			_strafe = -_strafe
		go += to.cross(Vector3.UP) * _strafe * (1.0 if go == Vector3.ZERO else 0.8)
		_wish_speed *= strafe if go.length_squared() < 1.1 else 0.8
	elif _style.get("flank", false) and dist > far * 0.6 and dist < 14.0:
		go += to.cross(Vector3.UP) * _strafe * 0.55 # wolves arrive in an arc, not a queue
	_wish = _steer(go.normalized(), 1.8) if go != Vector3.ZERO else _separation() * 0.6
	return false


## Companions and enemies alike turn on whoever is close and dangerous.
func _retarget(b: Node3D) -> void:
	if randf() > 0.15:
		return
	var near := CombatDirector.instance().nearest_hostile(combatant, global_position, SIGHT)
	if near and near != target and flat_distance(near.body()) < flat_distance(b) * 0.55:
		CombatDirector.instance().release_token(self)
		_set_target(near)


func _any_ready() -> bool:
	for a in _attacks:
		if _cd[StringName(a.id)] <= 0.0:
			return true
	return false


func _choose_attack(dist: float) -> Dictionary:
	var total := 0.0
	for a in _attacks:
		if _usable(a, dist):
			total += float(a.get("weight", 1.0))
	if total <= 0.0:
		return {}
	var pick := randf() * total
	for a in _attacks:
		if _usable(a, dist):
			pick -= float(a.get("weight", 1.0))
			if pick <= 0.0:
				return a
	return {}


func _usable(a: Dictionary, dist: float) -> bool:
	if _cd[StringName(a.id)] > 0.0 or dist > float(a.use_range):
		return false
	var least := float(a.get("min_range", {"leap": 2.0, "dash_strike": 2.0}.get(String(a.kind), 0.0)))
	if _ai in ["ranged", "caster"] and a.kind == "leap": # an escape hop
		least = 0.0
	if a.kind == "heal":
		return _someone_hurt(float(a.get("radius", 8.0)))
	# dist is the gap between bodies: big bodies pressed against the target read slightly below zero.
	return least <= 0.0 or dist >= least or _attacks.size() == 1


func _someone_hurt(reach: float) -> bool:
	for a in CombatDirector.instance().actors:
		if a.combatant.team == combatant.team and not a.combatant.dead and a.combatant.health < a.combatant.max_health() * 0.95 and flat_distance(a) < reach:
			return true
	return false


func _begin_attack(a: Dictionary) -> void:
	_attack = a
	_set_state(State.ATTACK)
	combatant.super_armor = combatant.super_armor or _style.get("armor", false)
	_windup = maxf(0.02, float(a.get("windup", 0.5)))
	_active = float(a.get("active", 0.2))
	_recover = float(a.get("recover", 0.6))
	_fired = false
	_glinted = false
	_cd[StringName(a.id)] = float(a.get("cooldown", 2.0)) * randf_range(0.85, 1.2)
	_cast = Cast.make(self, a)
	_cast.target = target
	aim_cast(_cast)
	var anim := StringName(a.get("anim", "attack_1"))
	if anim != &"":
		anim = visual.resolve(anim) # timing must belong to the clip that really plays
		var hit := Timing.hit_time(anim, _timing_model(anim))
		_pace = clampf(hit / _windup, 0.15, 3.0)
		visual.play(anim, _pace * stats.mult(&"attack_speed"), minf(0.14, _windup * 0.4))
	if _windup > 0.3:
		_warn(a, _cast, _windup / maxf(0.2, stats.mult(&"attack_speed")))


func _timing_model(anim: StringName) -> StringName:
	return &"" if visual.is_humanoid and not String(anim).begins_with("boss") else StringName(row.get("model", ""))


## Ground marker for the wind-up. Delayed ground attacks draw their own when released.
func _warn(a: Dictionary, c: Cast, seconds: float) -> void:
	var t := String(a.get("telegraph", "none"))
	if t == "none" or t == "glint":
		return
	var dir := CombatDirector.instance()
	var color := Fx.color_of(&"unblockable") if a.get("unblockable", false) else Fx.color_of(&"danger")
	if combatant.team == 0:
		color = Fx.color_of(&"hollow")
	var kind := String(a.kind)
	var at := global_position
	var r := float(a.get("radius", 2.0)) * c.area
	match t:
		"circle":
			if kind == "ground_aoe":
				if float(a.get("delay", 0.0)) > 0.25:
					return
				at = c.point
			elif kind == "leap":
				at = global_position + c.dir * minf(float(a.get("distance", 6.0)), flat_distance(target.body()) if _target_ok() else 6.0)
			elif kind == "melee_arc" or kind == "projectile":
				r = float(a.get("range", 3.0)) if kind == "melee_arc" else 1.6
			_marker = dir.telegraph("circle", at, c.dir, r, 0.0, seconds, color)
		"line":
			var l := float(a.get("distance", a.get("use_range", a.get("range", 8.0))))
			_marker = dir.telegraph("line", at + c.dir * radius * 0.5, c.dir, l, float(a.get("width", 1.2)) + radius * 0.5, seconds, color)
		"cone":
			_marker = dir.telegraph("cone", at, c.dir, float(a.get("use_range", a.get("range", 5.0))), float(a.get("angle", a.get("spread", 60.0))), seconds, color)
	if _marker:
		_marker.follow = self


func _tick_attack(delta: float, pace: float) -> void:
	_t += pace
	if not _fired:
		if _target_ok() and _t < _windup - COMMIT:
			# Marked strips and cones are honest: the body stops turning once they are drawn.
			var k := 0.12 if _marker and String(_attack.get("telegraph", "")) in ["line", "cone"] else 1.0
			face(flat_to(target.body()), TURN * 0.8 * k * delta)
		if not _glinted and _t >= _windup - GLINT_LEAD and String(_attack.get("telegraph", "none")) != "none":
			_glinted = true
			_glint()
		# Step in during the wind-up so blows connect without skating.
		if _target_ok() and String(_attack.kind) == "melee_arc" and not _stationary:
			var gap := flat_distance(target.body()) - radius - HitQuery.radius_of(target.body())
			_wish = -global_basis.z
			_wish_speed = clampf((gap - float(_attack.range) * 0.45) / _windup, 0.0, _speed * 0.7)
		else:
			_wish = Vector3.ZERO
		if _t >= _windup:
			_release()
			return
	else:
		_wish = Vector3.ZERO
		if _turn_to != Vector3.ZERO and drive_time <= 0.0:
			face(_turn_to, TURN * delta)
		if _t >= _windup + _active + _recover and not executor.pending():
			_end_attack(0.0)
			return
	_go(delta, 40.0)


func _release() -> void:
	_fired = true
	_turn_to = Vector3.ZERO
	_marker = null
	aim_cast(_cast)
	if String(_attack.kind) in ["dash_strike", "leap"]:
		face(_cast.dir)
	executor.perform(_cast)
	var anim := StringName(_attack.get("anim", ""))
	if anim != &"":
		anim = visual.resolve(anim)
		var timing := Timing.of(anim, _timing_model(anim))
		var rest := maxf(0.1, float(timing.length) - Timing.hit_time(anim, _timing_model(anim)))
		visual.set_speed(clampf(rest / maxf(0.15, _active + _recover), 0.3, 2.5))


func _end_attack(pause: float) -> void:
	if _marker:
		_marker.cancel()
		_marker = null
	visual.stop(0.2)
	_retreat = float(_style.retreat) * randf_range(0.7, 1.3) + pause
	# A fast follow-up keeps the token; anything else hands it on.
	if _recover > 0.35 or pause > 0.0:
		CombatDirector.instance().release_token(self)
	else:
		_retreat = 0.0
	_set_state(State.FIGHT)
	_think = 0.0


## Pose-independent tell: a flash on the weapon (or head) shortly before the blow.
func _glint() -> void:
	var at := visual.bone_position("Weapon.R" if visual.is_humanoid else "Head")
	CombatDirector.instance().fx.spot(&"glint", &"unblockable" if _attack.get("unblockable", false) else &"radiant", at, 0.5 * maxf(1.0, scale_factor()), 0.22)
	Sfx.play(&"glint", at)


func _fire_side_attacks(dist: float, seen: bool) -> void:
	for a in _side_attacks:
		if _cd[StringName(a.id)] > 0.0 or dist > float(a.use_range) or not seen:
			continue
		_cd[StringName(a.id)] = float(a.get("cooldown", 6.0)) * randf_range(0.9, 1.3)
		var c := Cast.make(self, a)
		c.target = target
		aim_cast(c)
		var w := float(a.get("windup", 0.0))
		if w > 0.25:
			_warn(a, c, w)
			_marker = null
		executor.perform_later(c, w)
		return


## Enemies strike where they face. Missiles and ground attacks go to where the target stands now, a little ahead if it runs.
func aim_cast(c: Cast) -> void:
	c.origin = muzzle()
	c.dir = -global_basis.z
	c.aim = c.dir
	c.target = target if _target_ok() else null
	c.point = global_position + c.dir * 4.0
	if c.target:
		var b := c.target.body()
		var lead := (b as CharacterBody3D).velocity * 0.22 if b is CharacterBody3D else Vector3.ZERO
		lead.y = 0.0
		var kind := String(c.spec.get("kind", ""))
		c.point = b.global_position + lead
		if kind in ["projectile", "beam", "chain"]:
			c.aim = (HitQuery.center_of(b) + lead * (1.0 if kind == "projectile" else 0.0) - muzzle()).normalized()
			if kind == "beam": # sweeps after the target, slower than a run
				c.aim = Vector3(c.dir.x, clampf(c.aim.y, -0.5, 0.5), c.dir.z).normalized()
				face(flat_to(b), 0.02)
			else:
				c.dir = Vector3(c.aim.x, 0.0, c.aim.z).normalized()
		elif kind == "blink":
			c.dir = flat_to(b)
		elif kind == "leap" and _ai in ["ranged", "caster"]:
			c.dir = -flat_to(b)
			c.target = null
	if String(c.spec.get("kind", "")) in ["ground_aoe", "trap"]:
		c.point = clamp_point(c.point, c)


func best_target(_reach: float, _cone: float) -> Combatant:
	return target if _target_ok() else null


func muzzle() -> Vector3:
	return global_position + Vector3.UP * height * (0.68 if height > 1.4 else 0.8) - global_basis.z * (radius + 0.3)


func warn_repeat(c: Cast, seconds: float) -> void:
	aim_cast(c)
	if _target_ok() and String(c.spec.get("kind", "")) in ["dash_strike", "melee_arc", "leap"]:
		c.dir = flat_to(target.body()) # wheel round to face the prey again; _tick_attack turns the body
		c.aim = c.dir
	_turn_to = c.dir
	_warn(c.spec, c, seconds)
	_marker = null


func weapon_type() -> StringName:
	return &""


# --- steering ---

## Bends a desired direction around walls, drops, deep water and other enemies.
func _steer(want: Vector3, look: float) -> Vector3:
	var d := (want + _separation()).normalized() if want != Vector3.ZERO else Vector3.ZERO
	if d == Vector3.ZERO or lod > 0:
		return d
	look = maxf(look, _wish_speed * 0.35) + radius
	if not _blocked(d, look):
		_stuck = maxf(0.0, _stuck - THINK)
		return d
	_stuck += THINK
	# Try wider and wider detours, preferring the side that worked last time.
	for a: float in [0.6, -0.6, 1.1, -1.1, 1.6, -1.6, 2.3, -2.3]:
		var c := d.rotated(Vector3.UP, a * _strafe)
		if not _blocked(c, look):
			if a < 0.0:
				_strafe = -_strafe
			return c
	return -d * 0.5


func _blocked(d: Vector3, look: float) -> bool:
	var from := global_position + Vector3.UP * minf(0.7, height * 0.5)
	var hit := HitQuery.ray(self, from, from + d * look)
	if hit and hit.normal.y < 0.6:
		return true
	var ahead := global_position + d * minf(look, 1.6 + radius)
	var y := HitQuery.ground(self, ahead, 2.0, 2.6)
	return is_nan(y) or _water(ahead) - y > 1.1


func _separation() -> Vector3:
	var push_ := Vector3.ZERO
	for e in CombatDirector.instance().enemies:
		if e == self or e.state == State.DEAD:
			continue
		var d := global_position - e.global_position
		d.y = 0.0
		var r := radius + e.radius + 0.7
		var l := d.length_squared()
		if l < r * r and l > 0.0001:
			l = sqrt(l)
			push_ += d / l * (1.0 - l / r) * 1.6
	return push_


# --- reactions ---

func _tick_stagger(delta: float) -> void:
	_t += delta
	_wish = Vector3.ZERO
	_go(delta, 14.0)
	if _t >= _state_len:
		visual.stop(0.2)
		_set_state(State.FIGHT if _target_ok() else State.RETURN)
		_retreat = 0.2


func _on_staggered(i: DamageInfo) -> void:
	if combatant.dead or combatant.super_armor and not i.tags.has(&"parry"):
		return
	stagger(0.75 if tier == "normal" else (0.65 if tier == "elite" else 1.8))


func stagger(seconds: float) -> void:
	if combatant.dead or state == State.HIDDEN:
		return
	executor.interrupt()
	if drive_time > 0.0:
		stop_drive()
	if _marker:
		_marker.cancel()
		_marker = null
	CombatDirector.instance().release_token(self)
	_set_state(State.STAGGER, seconds)
	_guard_meter = maxf(_guard_meter, 0.6)
	visual.play(&"stagger", float(Timing.of(&"stagger").length) / seconds, 0.04)
	Sfx.play(&"stagger", global_position)


## A successful parry opens anything up, armoured wind-ups included. Bosses lose poise and reel briefly.
func be_parried(seconds: float) -> void:
	if tier == "boss":
		combatant.poise -= combatant.max_poise() * 0.4
		if combatant.poise <= 0.0:
			combatant.poise = combatant.max_poise()
			stagger(seconds * 1.6)
		else:
			stagger(0.6)
		return
	combatant.poise = combatant.max_poise()
	stagger(seconds)


func _pay_guard(poise: float) -> bool:
	_guard_meter -= poise / maxf(20.0, combatant.max_poise() * 1.6)
	if _guard_meter <= 0.0:
		_guard_meter = 0.0
		combatant.blocking = false
		return false
	visual.play(&"block_hit", 1.0, 0.03, true)
	return true


func _on_hurt(i: DamageInfo, amount: float) -> void:
	var from := i.source as Actor if is_instance_valid(i.source) else null
	flash(Color(1, 1, 1, 0.9) if not i.is_crit else Color("ffe9a0"), 0.09)
	if has_modifier_key("anchored") == null and tier != "boss":
		var away := global_position - i.origin
		away.y = 0.0
		push(away.normalized() * (i.knockback + (1.6 if i.poise >= 10.0 else 0.8)) / maxf(0.7, scale_factor()))
	if from:
		if not engaged():
			combatant.invulnerable = false
			alert(from.combatant)
		elif from.combatant.team != combatant.team and target and from.combatant != target and randf() < 0.3 and flat_distance(from) < 6.0:
			_set_target(from.combatant)
	if state in [State.FIGHT, State.ALERT, State.IDLE]:
		visual.play(&"hit_f", 1.4, 0.03, visual.is_humanoid)
		if not visual.is_humanoid:
			visual.stop(0.3)
	var reflect: Variant = has_modifier_key("reflect")
	if reflect and from and &"melee" in i.tags and not &"flag" in i.tags:
		var back := DamageInfo.new()
		back.source = self
		back.amount = amount * float(reflect)
		back.origin = global_position
		back.level = level
		back.poise = 0.0
		back.can_parry = false
		back.can_block = false
		back.tags = [&"flag"]
		from.combatant.receive(back)
	hit_taken.emit(i, amount)


func _filter_damage(_i: DamageInfo, amount: float) -> float:
	_shield_wait = float(has_modifier_key("shield_delay")) if max_shield > 0.0 else 0.0
	if shield > 0.0:
		var taken := minf(shield, amount)
		shield -= taken
		amount -= taken
		if shield <= 0.0:
			CombatDirector.instance().fx.burst(&"ward_break", &"hollow", HitQuery.center_of(self), 2.2)
			combatant.poise -= combatant.max_poise() * 0.5 # breaking the ward opens it up
	return amount


func landed_hit(c: Cast, t: Combatant, i: DamageInfo, dealt: float, result: DamageInfo.Result) -> void:
	super(c, t, i, dealt, result)
	if result == DamageInfo.Result.PARRIED and not is_instance_of(t.body(), Player):
		be_parried(1.0)
	if result != DamageInfo.Result.HIT and result != DamageInfo.Result.KILLED:
		return
	var steal := stats.value(&"life_steal")
	if steal > 0.0:
		heal(dealt * steal)
		CombatDirector.instance().fx.line(&"drain", &"blood", HitQuery.center_of(t.body()), HitQuery.center_of(self), 0.06, 0.3)
	var st: Variant = has_modifier_key("on_hit")
	if st is Dictionary:
		t.apply_status(StringName(st.id), float(st.get("duration", 4.0)), float(st.get("potency", 0.0)) * dealt, self)
	if is_instance_valid(summoner) and summoner is Player:
		(summoner as Player).flags.companion_hit()


func modify_hit(_c: Cast, _t: Combatant, i: DamageInfo) -> void:
	var w: Variant = has_modifier_key("wounded")
	if w:
		i.amount *= 1.0 + float(w) * (1.0 - combatant.health / combatant.max_health())


func _tick_modifiers(delta: float) -> void:
	if _style.get("guard", false) and state == State.FIGHT:
		_guard_meter = minf(1.0, _guard_meter + delta * 0.15)
		if not combatant.blocking and _guard_meter > 0.5:
			combatant.blocking = true
	if modifiers.is_empty():
		return
	if max_shield > 0.0:
		_shield_wait -= delta
		if _shield_wait <= 0.0 and shield < max_shield:
			shield = minf(max_shield, shield + max_shield * 0.4 * delta)
		_ward_node.visible = shield > 0.0
		_ward_node.scale = Vector3.ONE * lerpf(0.8, 1.0, shield / max_shield)
	if not engaged():
		return
	var aura: Variant = has_modifier_key("aura")
	if aura is Dictionary:
		_aura_cd -= delta
		if _aura_cd <= 0.0:
			_aura_cd = 2.0
			CombatDirector.instance().fx.shape(&"ring", global_position + Vector3.UP * 0.12, Vector3.ONE, Vector3(aura.radius, 1, aura.radius), Color(1, 0.85, 0.5, 0.5), 0.9)
			for e in CombatDirector.instance().enemies:
				if e.combatant.team == combatant.team and flat_distance(e) < float(aura.radius):
					e.stats.add_buff(&"aura", aura.mods, 2.5)
	var trail: Variant = has_modifier_key("trail")
	if trail is Dictionary and _trail_from.distance_to(global_position) > float(trail.radius) * 1.5:
		_trail_from = global_position
		var c := Cast.make(self, {"id": &"trail", "kind": "ground_aoe", "leave_ground": trail})
		CombatDirector.instance().leave_ground(c, global_position)
	var every: Variant = has_modifier_key("blink")
	if every and state == State.FIGHT:
		_blink_cd -= delta
		if _blink_cd <= 0.0 and _target_ok() and flat_distance(target.body()) < 14.0:
			_blink_cd = float(every)
			var c := Cast.make(self, {"id": &"fade", "kind": "blink", "distance": 12.0, "behind": true, "damage_type": &"hollow"})
			c.target = target
			c.dir = flat_to(target.body())
			executor.perform(c)


# --- leaving ---

func _tick_return(delta: float, slow: float) -> void:
	_t += delta
	var d := home - global_position
	d.y = 0.0
	if combatant.health < combatant.max_health():
		combatant.heal(combatant.max_health() * 0.25 * delta)
	if d.length() < 1.2 or _t > 14.0:
		if _t > 14.0:
			teleport(home)
		combatant.invulnerable = false
		shield = max_shield
		_set_state(State.IDLE)
		_wander_to = home
		return
	if _think <= 0.0:
		_think = THINK
		_wish = _steer(d.normalized(), 1.8)
		_wish_speed = _speed * 1.1 * slow
		if not combatant.invulnerable and _look_for_target():
			return
	face(_wish, TURN * delta)
	_go(delta)


## Fades out without reward: expired companions, despawning events.
func dismiss() -> void:
	if state == State.DEAD:
		return
	gives_reward = false
	if is_instance_valid(summoner) and summoner is Player:
		(summoner as Player).flags.companion_ended(global_position)
	CombatDirector.instance().fx.spot(&"dismiss", &"hollow", HitQuery.center_of(self), 1.4, 0.5)
	combatant.dead = true
	_set_state(State.DEAD)
	CombatDirector.instance().unregister(self)
	queue_free()


func _on_died(i: DamageInfo) -> void:
	var killer := i.source as Actor if is_instance_valid(i.source) else null
	executor.interrupt()
	if drive_time > 0.0:
		stop_drive()
	if _marker:
		_marker.cancel()
		_marker = null
	hit_stop = minf(hit_stop, 0.08)
	_set_state(State.DEAD)
	combatant.blocking = false
	collision_layer = 0
	collision_mask = HitQuery.SOLID
	_dead_t = 0.0
	visual.stop(0.05, true)
	visual.play(&"death" if killer == null or (global_position - killer.global_position).dot(global_basis.z) > 0.0 else &"death_2", 1.0, 0.06)
	visual.set_rim(Color(0, 0, 0, 0))
	visual.set_wash(Color(0, 0, 0, 0))
	if _ward_node:
		_ward_node.visible = false
	var away := global_position - i.origin
	away.y = 0.0
	if tier != "boss":
		push(away.normalized() * (4.0 + i.knockback))
	Sfx.play(StringName("death_" + String(row.get("sounds", ""))), global_position)
	var boom: Variant = has_modifier_key("on_death")
	if boom is Dictionary:
		var c := Cast.make(self, boom)
		c.dir = -global_basis.z
		c.point = global_position
		executor.perform(c)
	var split: Variant = has_modifier_key("split")
	if split and _gen == 0:
		for k in int(split):
			var e := Enemy.spawn(row, level, free_spot(global_position + Vector3(1.4 if k % 2 == 0 else -1.4, 0, 0)),
				{"parent": get_parent(), "team": combatant.team, "scale": 0.7, "generation": 1, "reward": false, "home": home})
			e.stats.add_buff(&"half", [{"stat": &"max_health", "op": "more", "value": -0.65}, {"stat": &"damage", "op": "more", "value": -0.35}])
			e.combatant.setup(level)
			if _target_ok():
				e.alert(target, false)
	CombatDirector.instance().unregister(self)
	if is_instance_valid(summoner) and summoner is Player:
		(summoner as Player).flags.companion_ended(global_position)
	var by_player := i.is_player_owned or killer and killer.combatant.team == 0
	if by_player and gives_reward:
		_reward(killer)
	if killer is Player and not summoner:
		(killer as Player).on_kill(combatant, i)
	if gives_reward and combatant.team != 0:
		Events.enemy_killed.emit(self, enemy_id, level, tier)
	died_at.emit(self)


func _reward(_killer: Actor) -> void:
	if Game.character == null:
		return
	var xp := float(row.get("xp", 10.0)) * (1.0 + 0.2 * (level - 1))
	if _has_static(DB.Enemies as GDScript, &"xp_for"):
		xp = float((DB.Enemies as GDScript).call(&"xp_for", row, level))
	# Prey far below the player teaches little.
	var gap := Game.character.level - level
	xp *= clampf(1.0 - 0.15 * maxi(0, gap - 3), 0.1, 1.0) * (1.0 + 0.5 * modifiers.size() if row.get("tier", "normal") == "normal" else 1.0)
	Game.character.add_xp(roundi(xp))
	LootPickup.drop_for(self)


func _tick_dead(delta: float) -> void:
	_dead_t += delta
	executor.tick(delta)
	if _dead_t < 1.2:
		move(Vector3.ZERO, 20.0, delta)
	elif _dead_t > CORPSE_TIME - 1.6:
		visual.position.y -= delta * 0.55
	if _dead_t > CORPSE_TIME:
		queue_free()


## Body tint for the most telling status.
static func status_wash(c: Combatant) -> Color:
	if c.has_status(&"freeze"):
		return Color(0.6, 0.88, 1.0, 0.65)
	if c.has_status(&"stun"):
		return Color(1.0, 0.95, 0.6, 0.18)
	if c.has_status(&"burn"):
		return Color(1.0, 0.4, 0.1, 0.22 + 0.08 * sin(Time.get_ticks_msec() * 0.015))
	if c.has_status(&"shock"):
		return Color(0.72, 0.62, 1.0, 0.18)
	if c.has_status(&"chill"):
		return Color(0.5, 0.8, 1.0, 0.10 + 0.07 * int(c.statuses[&"chill"].stacks))
	if c.has_status(&"poison"):
		return Color(0.55, 0.85, 0.25, 0.22)
	if c.has_status(&"bleed"):
		return Color(0.7, 0.08, 0.08, 0.20)
	return Color(0, 0, 0, 0)
