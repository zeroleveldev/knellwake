class_name AbilityExecutor
extends Node
## Runs abilities from their data for any Actor. Never looks at ability or talent ids: behaviour comes from `kind` and keys.
## The actor decides timing (wind-up, cast bar, recovery) and calls perform() on the release frame.
##
## Optional keys beyond the schema, all with defaults: scaling, width, gravity, life, falloff, chain_range, wave_time (nova as a
## travelling ring), unblockable, unparryable, hit_interval, cleave (max targets), behind (blink to the far side of the target),
## stop_at_target (dash), max_active (summon), max_stacks (buffs), cleanse (heal), crit_chance, crit_damage, tilt, flip, sweep (swing shape).

signal cooldown_started(id: StringName, seconds: float)
signal performed(cast: Cast)
signal beam_ended

const REPEAT_GAP := 0.28
const SWEEP_TIME := 0.11

class Sweep:
	var cast: Cast
	var wait := 0.0
	var t := 0.0
	var dur := SWEEP_TIME
	var from := 0.0
	var to := 0.0
	var reach := 2.0
	var done: Array[Combatant] = []

var actor: Actor
var cooldowns: Dictionary[StringName, Dictionary] = {} ## id -> {left, total, charges, max}
var sweeps: Array[Sweep] = []
var beam: Cast
var beam_left := 0.0
var _beam_tick := 0.0
var _repeats: Array[Dictionary] = []
var _dash: Cast
var _dash_prev := Vector3.ZERO
var _dash_hits: Array[Combatant] = []
var _dash_trail := 0.0
var _leap: Cast
var _found: Array[Combatant] = []
var summons: Array[Actor] = []


# --- costs and cooldowns ---

func cost_of(a: Dictionary) -> float:
	return maxf(0.0, float(a.get("cost", 0.0)) * maxf(0.0, 1.0 - actor.stats.value(&"cost_reduction")))


func max_charges(a: Dictionary) -> int:
	return maxi(1, int(a.get("charges", 1)))


func is_ready(a: Dictionary) -> bool:
	var c: Dictionary = cooldowns.get(StringName(a.get("id", &"")), {})
	return c.is_empty() or int(c.charges) > 0


func start_cooldown(a: Dictionary) -> void:
	var total := float(a.get("cooldown", 0.0))
	if total <= 0.0:
		return
	var id := StringName(a.id)
	var m := max_charges(a)
	if not cooldowns.has(id):
		cooldowns[id] = {"left": total, "total": total, "charges": m - 1, "max": m}
	else:
		var c := cooldowns[id]
		c.charges = maxi(0, int(c.charges) - 1)
		c.max = m
	cooldown_started.emit(id, total)


func reset_cooldown(id: StringName) -> void:
	cooldowns.erase(id)


func reduce_cooldown(id: StringName, seconds: float) -> void:
	if cooldowns.has(id):
		cooldowns[id].left -= seconds


## {left, total, charges, max_charges, fraction} where fraction runs 1 -> 0 as it recovers.
func cooldown_state(a: Dictionary) -> Dictionary:
	var m := max_charges(a)
	var c: Dictionary = cooldowns.get(StringName(a.get("id", &"")), {})
	if c.is_empty():
		return {"left": 0.0, "total": float(a.get("cooldown", 0.0)), "charges": m, "max_charges": m, "fraction": 0.0}
	var rate := maxf(0.05, actor.stats.mult(&"cooldown_rate"))
	return {"left": c.left / rate, "total": c.total / rate, "charges": c.charges, "max_charges": c.max, "fraction": clampf(c.left / c.total, 0.0, 1.0)}


func tick_cooldowns(delta: float) -> void:
	if cooldowns.is_empty():
		return
	var rate := delta * actor.stats.mult(&"cooldown_rate")
	for id: StringName in cooldowns.keys():
		var c := cooldowns[id]
		c.left -= rate
		if c.left <= 0.0:
			c.charges += 1
			if c.charges >= c.max:
				cooldowns.erase(id)
			else:
				c.left += c.total


# --- running ---

## Stops channels, queued repeats and swings that have not landed. Dashes end where they are.
func interrupt() -> void:
	sweeps.clear()
	_repeats.clear()
	_end_dash()
	_leap = null
	if beam:
		beam = null
		beam_ended.emit()


func is_busy() -> bool:
	return beam != null or _dash != null or _leap != null


func tick(delta: float) -> void:
	var i := sweeps.size() - 1
	while i >= 0: # a reaction to the hit may clear the list
		var s := sweeps[i]
		if not _tick_sweep(s, delta):
			sweeps.erase(s)
		i = mini(i, sweeps.size()) - 1
	if _dash:
		_tick_dash(delta)
	if _leap and actor.drive_time <= 0.0:
		var c := _leap
		_leap = null
		_land_leap(c)
	if beam:
		_tick_beam(delta)
	i = _repeats.size() - 1
	while i >= 0:
		var r := _repeats[i]
		r.wait -= delta
		var gap := float(r.cast.spec.get("repeat_gap", 0.0))
		if gap > 0.3 and r.get("warn", false) and r.wait <= gap - 0.15 and _dash == null: # telegraph each repetition too
			r.warn = false
			actor.warn_repeat(r.cast, maxf(0.1, r.wait))
		if r.wait <= 0.0 and _dash == null and _leap == null:
			_repeats.remove_at(i)
			var c: Cast = r.cast
			if gap <= 0.3: # already aimed by its warning otherwise
				actor.aim_cast(c)
			if r.get("first", false):
				perform(c)
			else:
				_run(c)
		i -= 1


## The release frame: applies self effects and launches the ability. Costs are the caller's business.
func perform(cast: Cast) -> void:
	var a := cast.spec
	var sb: Variant = a.get("self_buff")
	if sb is Dictionary:
		actor.stats.add_buff(StringName("self_" + String(a.get("id", ""))), sb.get("mods", []), float(sb.get("duration", 4.0)), sb.get("flags", {}),
			int(sb.get("max_stacks", 1)), String(a.get("icon", "")))
	var iframes := float(a.get("iframes", 0.0))
	if iframes > 0.0:
		actor.grant_iframes(iframes)
	_run(cast)
	performed.emit(cast)
	for n in int(a.get("repeat", 0)):
		var again := Cast.make(actor, a)
		again.power = cast.power
		again.crit_bonus = cast.crit_bonus
		again.target = cast.target
		_repeats.append({"wait": float(a.get("repeat_gap", REPEAT_GAP)) * (n + 1), "cast": again, "warn": true})


## True while any part of the last ability is still to come.
func pending() -> bool:
	return is_busy() or not _repeats.is_empty() or not sweeps.is_empty()


func perform_later(cast: Cast, wait: float) -> void:
	if wait <= 0.0:
		perform(cast)
	else:
		_repeats.append({"wait": wait, "cast": cast, "first": true})


## Queues one extra release of an ability, without cost, buffs or iframes.
func echo(cast: Cast, wait: float) -> void:
	_repeats.append({"wait": wait, "cast": cast})


func _run(c: Cast) -> void:
	var a := c.spec
	var dir := CombatDirector.instance()
	var type := StringName(a.get("damage_type", &"physical"))
	match String(a.get("kind", "melee_arc")):
		"melee_arc":
			var half := deg_to_rad(minf(360.0, float(a.get("angle", 90.0)) * lerpf(1.0, c.area, 0.5))) * 0.5
			var n := maxi(1, int(a.get("hits", 1)))
			for k in n:
				var s := Sweep.new()
				s.cast = c
				s.wait = k * float(a.get("hit_interval", 0.16))
				s.reach = float(a.get("range", 2.4)) * c.area
				var flip := -1.0 if (k % 2 == 1) != bool(a.get("flip", false)) else 1.0
				s.from = half * flip
				s.to = -half * flip
				s.dur = float(a.get("sweep", SWEEP_TIME))
				sweeps.append(s)
				if s.wait <= 0.0:
					_show_slash(s)
				_tick_sweep(s, 0.0)
			dir.leave_ground(c, actor.global_position + c.dir * float(a.get("range", 2.4)) * 0.6)
		"projectile":
			_fire(c, dir)
		"nova":
			var r := float(a.get("radius", 4.0)) * c.area
			if float(a.get("wave_time", 0.0)) > 0.0:
				dir.zone(Zone.Kind.WAVE, c, actor.global_position, r, 0.0, float(a.wave_time), 0.1, 1.0)
			else:
				dir.blast(c, actor.global_position, r)
				dir.fx.burst(&"nova", type, actor.global_position, r)
				dir.leave_ground(c, actor.global_position)
		"ground_aoe":
			var r := float(a.get("radius", 3.0)) * c.area
			var dur := float(a.get("duration", 0.0))
			dir.zone(Zone.Kind.FIELD if dur > 0.0 else Zone.Kind.BLAST, c, c.point, r, float(a.get("delay", 0.0)), dur, float(a.get("tick", 0.5)), 1.0)
		"dash_strike":
			_start_dash(c)
		"blink":
			_blink(c, dir)
		"leap":
			_start_leap(c)
		"chain":
			_chain(c, dir)
		"buff":
			actor.stats.add_buff(StringName(a.get("id", &"buff")), a.get("mods", []), float(a.get("duration", 8.0)), a.get("flags", {}), int(a.get("max_stacks", 1)), String(a.get("icon", "")))
			dir.fx.spot(&"buff", type, HitQuery.center_of(actor), 1.2)
			_touch_nearby(c, dir)
		"heal":
			_heal(c, dir)
		"summon":
			_summon(c)
		"trap":
			var z := dir.zone(Zone.Kind.TRAP, c, _in_front(c, 0.8), float(a.get("radius", 2.5)) * c.area, float(a.get("arm_time", 0.5)), float(a.get("duration", 20.0)), 0.1, 1.0)
			z.node = _trap_model(type)
			dir.add_child(z.node)
			z.node.global_position = z.pos
		"beam":
			beam = c
			beam_left = float(a.get("duration", 2.0))
			_beam_tick = 0.0
		var other:
			push_warning("unknown ability kind '%s'" % other)


# --- melee ---

func _tick_sweep(s: Sweep, delta: float) -> bool:
	if s.wait > 0.0:
		s.wait -= delta
		if s.wait <= 0.0:
			_show_slash(s)
		return true
	var f0 := clampf(s.t / s.dur, 0.0, 1.0)
	s.t += delta
	var f1 := clampf(s.t / s.dur, 0.0, 1.0)
	var origin := actor.global_position + Vector3.UP * minf(1.1, actor.height * 0.6)
	var fwd := -actor.global_basis.z if actor.sweeps_follow_body else s.cast.dir
	HitQuery.arc(s.cast.by, origin, fwd, s.reach, lerpf(s.from, s.to, f0), lerpf(s.from, s.to, f1), _found)
	if not _found.is_empty():
		for c: Combatant in _found.duplicate():
			if c in s.done:
				continue
			s.done.append(c)
			var max_targets := int(s.cast.spec.get("cleave", 99))
			if s.done.size() > max_targets:
				continue
			var r := s.cast.hit(c, actor.global_position)
			if r == DamageInfo.Result.PARRIED:
				sweeps.clear()
				return false
	return f1 < 1.0


func _show_slash(s: Sweep) -> void:
	var a := s.cast.spec
	var tall := absf(float(a.get("tilt", 0.0))) > 60.0 # overheads read better with a longer arc than the one that hits
	var fwd := -actor.global_basis.z if actor.sweeps_follow_body else s.cast.dir
	Sfx.play(&"swing_heavy" if float(a.get("poise", 12.0)) >= 25.0 else &"swing_light", actor.global_position)
	CombatDirector.instance().fx.slash(actor.global_position + Vector3.UP * actor.height * 0.55, fwd, s.reach, 2.2 * signf(s.from) if tall else s.from, 0.7 * signf(s.to) if tall else s.to, s.dur,
		deg_to_rad(float(a.get("tilt", 0.0))), StringName(a.get("damage_type", &"physical")), float(a.get("poise", 12.0)))


# --- movement abilities ---

func _start_dash(c: Cast) -> void:
	var a := c.spec
	var dist := float(a.get("distance", 6.0))
	if c.target and a.get("stop_at_target", false):
		dist = clampf(actor.flat_distance(c.target.body()) - 1.0, 0.5, dist)
	var time := float(a.get("dash_time", clampf(dist / 22.0, 0.14, 0.6)))
	_dash = c
	_dash_prev = actor.global_position
	_dash_hits.clear()
	_dash_trail = 0.0
	actor.drive(c.dir * dist / time, time, true)
	var dir := CombatDirector.instance()
	dir.fx.spot(&"dash", StringName(a.get("damage_type", &"physical")), HitQuery.center_of(actor), 1.0, 0.2)
	dir.leave_ground(c, actor.global_position)


func _tick_dash(_delta: float) -> void:
	var up := Vector3.UP * actor.height * 0.5
	var at := actor.global_position
	HitQuery.segment(_dash.by, _dash_prev + up, at + up, float(_dash.spec.get("width", 1.4)) * 0.5 * _dash.area + actor.radius * 0.5, _found)
	for c: Combatant in _found.duplicate():
		if c not in _dash_hits:
			_dash_hits.append(c)
			_dash.hit(c, _dash_prev)
			if _dash == null: # parried or interrupted by a reaction
				return
	if _dash.spec.has("leave_ground"):
		_dash_trail += at.distance_to(_dash_prev)
		if _dash_trail > float(_dash.spec.leave_ground.get("radius", 2.0)) * 1.4:
			_dash_trail = 0.0
			CombatDirector.instance().leave_ground(_dash, at)
	_dash_prev = at
	if actor.drive_time <= 0.0:
		_end_dash()


func _end_dash() -> void:
	if _dash:
		_dash = null
		actor.stop_drive()


func _blink(c: Cast, dir: CombatDirector) -> void:
	var a := c.spec
	var type := StringName(a.get("damage_type", &"hollow"))
	var from := actor.global_position
	var want := from + c.dir * float(a.get("distance", 6.0))
	var b := c.target.body() as Node3D if c.target else null
	# Melee fighters step behind a target in reach; casters and archers go where they point.
	var behind: bool = b != null and a.get("behind", actor.weapon_type() not in [&"staff", &"bow"]) and actor.flat_distance(b) <= float(a.get("distance", 6.0)) + 1.0
	if behind:
		want = b.global_position + b.global_basis.z * (HitQuery.radius_of(b) + actor.radius + 0.5)
	var to := actor.free_spot(want)
	if a.get("leave_ground"):
		dir.leave_ground(c, from)
	actor.teleport(to)
	if behind:
		actor.face(b.global_position - to, 1.0)
	dir.fx.spot(&"blink_out", type, from + Vector3.UP, 1.3)
	dir.fx.spot(&"blink_in", type, to + Vector3.UP, 1.3)
	dir.fx.line(&"blink_trail", type, from + Vector3.UP, to + Vector3.UP, 0.2, 0.25)
	if float(a.get("power", 0.0)) > 0.0:
		if a.has("width"): # a slash along the path
			HitQuery.segment(c.by, from + Vector3.UP, to + Vector3.UP, float(a.width) * 0.5, _found)
			for t: Combatant in _found.duplicate():
				c.hit(t, from)
		else:
			dir.blast(c, to, float(a.get("radius", 2.5)) * c.area)


func _start_leap(c: Cast) -> void:
	var a := c.spec
	var dist := float(a.get("distance", 6.0))
	# A leap with a ranged weapon is an escape: it strikes the place it leaves.
	if c.school == &"ranged":
		var r := float(a.get("radius", 0.0)) * c.area
		CombatDirector.instance().blast(c, actor.global_position, r)
		CombatDirector.instance().fx.burst(&"slam", StringName(a.get("damage_type", &"physical")), actor.global_position, r)
	elif c.target and actor.flat_distance(c.target.body()) < dist + 1.0:
		dist = maxf(0.5, actor.flat_distance(c.target.body()) - 0.7)
	var land := actor.free_spot(actor.global_position + c.dir * dist)
	var time := clampf(float(a.get("air_time", 0.35 + dist * 0.035)), 0.3, 1.2)
	c.point = land
	_leap = c
	actor.drive_to(land, time)


func _land_leap(c: Cast) -> void:
	var dir := CombatDirector.instance()
	var r := float(c.spec.get("radius", 0.0)) * c.area
	if r > 0.0 and c.school != &"ranged":
		dir.blast(c, actor.global_position, r)
		dir.fx.burst(&"slam", StringName(c.spec.get("damage_type", &"physical")), actor.global_position, r)
		if c.by.team == 0 and actor == Game.player:
			Events.camera_shake.emit(0.45, 0.3)
	dir.leave_ground(c, actor.global_position)


# --- ranged ---

func _fire(c: Cast, dir: CombatDirector) -> void:
	var a := c.spec
	var n := maxi(1, int(a.get("count", 1)))
	var spread := deg_to_rad(float(a.get("spread", 0.0 if n == 1 else 8.0 * (n - 1))))
	var speed := float(a.get("speed", 26.0))
	var from := actor.muzzle()
	var d := c.aim.normalized()
	# The muzzle may be pressed into a wall.
	var blocked := HitQuery.ray(actor, HitQuery.center_of(actor), from, HitQuery.WORLD)
	if blocked:
		from = HitQuery.center_of(actor)
	for k in n:
		var off := lerpf(spread * 0.5, -spread * 0.5, float(k) / (n - 1)) if n > 1 else randf_range(-spread, spread) * 0.5
		dir.fire(c, from, d.rotated(Vector3.UP, off) * speed, {"target": c.target})


func _chain(c: Cast, dir: CombatDirector) -> void:
	var a := c.spec
	var type := StringName(a.get("damage_type", &"storm"))
	var reach := float(a.get("range", 14.0))
	var falloff := float(a.get("falloff", 0.85))
	var t := c.target
	if t == null or t.dead or actor.flat_distance(t.body()) > reach + 1.0:
		t = actor.best_target(reach, 70.0)
	var from := actor.muzzle()
	if t == null:
		dir.fx.line(&"chain", type, from, from + c.aim * reach * 0.6, 0.08)
		return
	var done: Array[Combatant] = []
	var scale := 1.0
	for k in 1 + int(a.get("chains", 3)):
		var at := HitQuery.center_of(t.body())
		dir.fx.line(&"chain", type, from, at, 0.1)
		dir.fx.impact(type, at, (at - from).normalized(), 1.0)
		c.hit(t, from, scale)
		done.append(t)
		if k == 0:
			dir.leave_ground(c, t.body().global_position)
		scale *= falloff
		from = at
		t = dir.nearest_hostile(c.by, at, float(a.get("chain_range", 8.0)), done)
		if t == null:
			break


func _tick_beam(delta: float) -> void:
	var c := beam
	var a := c.spec
	beam_left -= delta
	_beam_tick -= delta
	actor.aim_cast(c)
	if _beam_tick <= 0.0:
		var step := float(a.get("tick", 0.25))
		_beam_tick += step
		var from := actor.muzzle()
		var to := from + c.aim.normalized() * float(a.get("range", 12.0))
		var wall := HitQuery.ray(actor, from, to, HitQuery.WORLD)
		if wall:
			to = wall.position
		HitQuery.segment(c.by, from, to, float(a.get("width", 0.9)) * 0.5 * c.area, _found)
		CombatDirector.instance().fx.line(&"beam", StringName(a.get("damage_type", &"fire")), from, to, 0.16, step + 0.08)
		for t: Combatant in _found.duplicate():
			c.hit(t, from, 1.0, {"no_parry": true, "poise": 0.4})
	if beam_left <= 0.0 and beam:
		CombatDirector.instance().leave_ground(c, c.point)
		beam = null
		beam_ended.emit()


# --- support ---

## amount: a fraction of maximum health up to 1, or flat health above 1. With `radius`, allies in range are healed too,
## and a power above 0 also strikes enemies there.
func _heal(c: Cast, dir: CombatDirector) -> void:
	var a := c.spec
	var amount := float(a.get("amount", 0.2))
	var allies: Array[Combatant] = []
	if float(a.get("radius", 0.0)) > 0.0:
		HitQuery.sphere(c.by, actor.global_position, float(a.radius) * c.area, allies, true)
	if c.by not in allies:
		allies.append(c.by)
	var duration := float(a.get("duration", 0.0))
	for t in allies:
		var total := (t.max_health() * amount if amount <= 1.0 else amount) * actor.stats.mult(&"heal_power")
		if duration > 0.0: # heal over time
			(t.body() as Actor).stats.add_buff(StringName("hot_" + String(a.get("id", ""))), [{"stat": &"health_regen", "op": "flat", "value": total / duration}], duration)
		elif t.body() is Actor:
			(t.body() as Actor).heal(total)
		else:
			t.heal(total)
		dir.fx.spot(&"heal", &"heal", HitQuery.center_of(t.body()), 1.4, 0.6)
	if a.get("cleanse", false):
		for id in Combatant.STATUS_IDS:
			c.by.remove_status(id)
	actor.healed(c)
	_touch_nearby(c, dir)


## Buffs and heals may carry damage, a status or knockback for nearby enemies when they declare a radius.
func _touch_nearby(c: Cast, dir: CombatDirector) -> void:
	var a := c.spec
	if float(a.get("radius", 0.0)) > 0.0 and (float(a.get("power", 0.0)) > 0.0 or a.has("status")):
		dir.blast(c, actor.global_position, float(a.radius) * c.area)
		dir.fx.burst(&"nova", StringName(a.get("damage_type", &"radiant")), actor.global_position, float(a.radius) * c.area)
	dir.leave_ground(c, actor.global_position)


func _summon(c: Cast) -> void:
	var a := c.spec
	var count := maxi(1, int(a.get("count", 1)))
	summons = summons.filter(func(s: Variant) -> bool: return is_instance_valid(s) and not s.combatant.dead)
	var unit: Variant = a.get("unit", &"")
	var key := StringName(unit.get("id", &"")) if unit is Dictionary else StringName(unit)
	# Recasting replaces the oldest units beyond the cap.
	var same := summons.filter(func(s: Actor) -> bool: return s is Enemy and (s as Enemy).enemy_id == key)
	var cap := maxi(count, int(a.get("max_active", count)))
	while same.size() + count > cap:
		(same.pop_front() as Enemy).dismiss()
	for k in count:
		var side := (k - (count - 1) * 0.5) * 1.6
		var at := c.point if a.has("range") else actor.global_position + c.dir * 1.8 + c.dir.cross(Vector3.UP) * side
		var e := Enemy.spawn_unit(unit, actor, actor.free_spot(at), a)
		if e:
			summons.append(e)


func dismiss_summons() -> void:
	for s: Variant in summons:
		if is_instance_valid(s):
			(s as Enemy).dismiss()
	summons.clear()


func _in_front(c: Cast, dist: float) -> Vector3:
	if c.spec.has("range"):
		return c.point
	var p := actor.global_position + c.dir * dist
	var y := HitQuery.ground(actor, p)
	return Vector3(p.x, y if not is_nan(y) else p.y, p.z)


static func _trap_model(type: StringName) -> Node3D:
	var m := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.28
	mesh.bottom_radius = 0.36
	mesh.height = 0.1
	mesh.radial_segments = 8
	mesh.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("3a342c")
	mat.emission_enabled = true
	mat.emission = Fx.color_of(type) * 0.6
	mesh.material = mat
	m.mesh = mesh
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return m
