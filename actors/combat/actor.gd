class_name Actor
extends CharacterBody3D
## Shared body for the player, enemies, bosses and companions: forces, hit-stop, hit reactions, aiming helpers.

signal hit_landed(target: Combatant, info: DamageInfo, dealt: float, result: int)
signal hit_taken(info: DamageInfo, amount: float)

const GRAVITY := 22.0
const KNOCK_DECAY := 5.0 ## per second; an impulse v travels about v / KNOCK_DECAY metres

var combatant: Combatant
var stats: ActorStats
var executor: AbilityExecutor
var visual: CharacterVisual
var radius := 0.4
var height := 1.8
var target: Combatant ## who this actor is fighting
var hit_stop := 0.0 ## seconds this actor stays frozen; its own clock, Engine.time_scale is never touched
var impulse := Vector3.ZERO
var untargetable := false
var reeling := false ## staggered or knocked down
var sweeps_follow_body := false ## enemies commit to a direction; the player's swings turn with the body
var drive_time := 0.0
var _drive := Vector3.ZERO
var _drive_ballistic := false
var _drive_mask := 0
var _iframes := 0.0


func _init_actor() -> void:
	combatant = get_node(^"Combatant") as Combatant
	stats = ActorStats.new()
	combatant.stats = stats
	executor = AbilityExecutor.new()
	executor.name = "Executor"
	executor.actor = self
	add_child(executor)
	combatant.hurt.connect(_on_hurt)
	combatant.evaded.connect(_on_evaded)
	combatant.blocked.connect(_on_blocked)
	combatant.parried.connect(_on_parried)
	combatant.staggered.connect(_on_staggered)
	combatant.died.connect(_on_died)
	CombatDirector.instance().register(self)


func _exit_tree() -> void:
	if is_instance_valid(CombatDirector._instance):
		CombatDirector._instance.unregister(self)


func _enter_tree() -> void:
	if combatant: # re-entering after a reparent
		CombatDirector.instance().register(self)


# --- overridable hooks ---

func weapon_type() -> StringName:
	return &""

func flag(id: StringName) -> float:
	return stats.flag(id)

func modify_hit(_cast: Cast, _target: Combatant, _info: DamageInfo) -> void:
	pass

func landed_hit(cast: Cast, t: Combatant, info: DamageInfo, dealt: float, result: DamageInfo.Result) -> void:
	_impact_feel(cast, t, info, result)
	hit_landed.emit(t, info, dealt, result)

func gain_resource(_amount: float) -> void:
	pass

func healed(_cast: Cast) -> void:
	pass

func aim_cast(c: Cast) -> void:
	c.origin = muzzle()
	if target and is_instance_valid(target) and not target.dead:
		c.target = target
		c.dir = flat_to(target.body())
		c.aim = (HitQuery.center_of(target.body()) - muzzle()).normalized()
		c.point = target.body().global_position
	else:
		c.dir = -global_basis.z
		c.aim = c.dir
		c.point = global_position + c.dir * 4.0
	c.point = clamp_point(c.point, c)

## Called shortly before each extra repetition of a repeated attack.
func warn_repeat(c: Cast, _seconds: float) -> void:
	aim_cast(c)

func best_target(_reach: float, _cone_degrees: float) -> Combatant:
	return target

func _on_hurt(_info: DamageInfo, _amount: float) -> void: pass
func _on_evaded(_info: DamageInfo) -> void: pass
func _on_blocked(_info: DamageInfo) -> void: pass
func _on_parried(_info: DamageInfo) -> void: pass
func _on_staggered(_info: DamageInfo) -> void: pass
func _on_died(_info: DamageInfo) -> void: pass


# --- helpers ---

func flat_distance(b: Node3D) -> float:
	var d := b.global_position - global_position
	return Vector2(d.x, d.z).length()


func flat_to(b: Node3D) -> Vector3:
	var d := b.global_position - global_position
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.0001 else -global_basis.z


## Turns toward a flat direction by at most `max_step` radians (1.0 and above still clamps; pass PI to snap).
func face(dir: Vector3, max_step := PI) -> void:
	if Vector2(dir.x, dir.z).length_squared() < 0.0001:
		return
	rotation.y = rotate_toward(rotation.y, atan2(-dir.x, -dir.z), max_step)


func muzzle() -> Vector3:
	return global_position + Vector3.UP * height * 0.68 - global_basis.z * (radius + 0.25)


## Limits a ground target to the ability's reach and puts it on the ground. Range 0 centres it on the caster.
func clamp_point(p: Vector3, c: Cast) -> Vector3:
	var d := p - global_position
	d.y = 0.0
	if c.spec.has("range"):
		d = d.limit_length(float(c.spec.range))
	var at := global_position + d
	at.y = maxf(p.y, global_position.y)
	var y := HitQuery.ground(self, at, 3.0, 12.0)
	at.y = y if not is_nan(y) else global_position.y
	return at


func heal(amount: float) -> void:
	combatant.heal(amount)


func freeze_frame(seconds: float) -> void:
	hit_stop = maxf(hit_stop, seconds)


func grant_iframes(seconds: float) -> void:
	_iframes = maxf(_iframes, seconds)
	combatant.invulnerable = true


func push(v: Vector3) -> void:
	impulse = v if v.length_squared() > impulse.length_squared() else impulse


func flash(color: Color, seconds := 0.1) -> void:
	if visual:
		visual.flash(color, seconds)


## Constant velocity for a while. Passing through bodies lets dashes cut across a crowd.
func drive(v: Vector3, seconds: float, through_bodies := false) -> void:
	_restore_mask()
	_drive = v
	drive_time = seconds
	_drive_ballistic = false
	if through_bodies:
		_pass_through()


## A jump that lands at `land` after `seconds`.
func drive_to(land: Vector3, seconds: float) -> void:
	_restore_mask()
	var d := land - global_position
	_drive = Vector3(d.x / seconds, d.y / seconds + 0.5 * GRAVITY * seconds, d.z / seconds)
	drive_time = seconds
	_drive_ballistic = true
	_pass_through()


func stop_drive() -> void:
	drive_time = 0.0
	velocity.x *= 0.25
	velocity.z *= 0.25
	_restore_mask()


## Charges pass through bodies both ways; otherwise the player would be bulldozed along in front of them.
func _pass_through() -> void:
	_drive_mask = collision_mask
	collision_mask &= ~HitQuery.ACTORS
	var p := Game.player as PhysicsBody3D
	if p and p != self:
		p.add_collision_exception_with(self)


func _restore_mask() -> void:
	if _drive_mask and Game.player is PhysicsBody3D and Game.player != self:
		(Game.player as PhysicsBody3D).remove_collision_exception_with(self)
	if _drive_mask:
		collision_mask = _drive_mask
		_drive_mask = 0


## Moves the body. `wish` is the desired horizontal velocity; forced motion and knockback take precedence.
func move(wish: Vector3, accel: float, delta: float) -> void:
	if drive_time > 0.0:
		drive_time -= delta
		velocity = _drive
		if _drive_ballistic:
			_drive.y -= GRAVITY * delta
		elif not is_on_floor():
			velocity.y = minf(velocity.y, 0.0) - 2.0
		move_and_slide()
		if drive_time <= 0.0:
			stop_drive()
		return
	var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(wish, accel * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if not is_on_floor():
		velocity.y = maxf(velocity.y - GRAVITY * delta, -45.0)
	elif velocity.y < 0.0:
		velocity.y = 0.0
	var kept := velocity
	if impulse.length_squared() > 0.04:
		velocity += Vector3(impulse.x, 0.0, impulse.z)
		impulse *= exp(-KNOCK_DECAY * delta)
	else:
		impulse = Vector3.ZERO
	var pushed := velocity - kept
	move_and_slide()
	velocity -= Vector3(pushed.x, 0.0, pushed.z) # knockback never feeds back into the actor's own momentum


func tick_common(delta: float) -> void:
	stats.tick(delta)
	if _iframes > 0.0:
		_iframes -= delta
		if _iframes <= 0.0:
			combatant.invulnerable = _keeps_invulnerable()


func _keeps_invulnerable() -> bool:
	return false


func teleport(to: Vector3) -> void:
	_restore_mask()
	drive_time = 0.0
	global_position = to
	reset_physics_interpolation()


## Streamed ground can be missing for a moment. A body that has dropped below the terrain is put back on it.
## Only checked at falling speeds no ordinary drop reaches, and never below ground level on purpose (interiors).
func _rescue_from_fall() -> bool:
	if velocity.y > -28.0 or is_on_floor() or not is_instance_valid(Game.world) or not Game.world.has_method(&"height_at"):
		return false
	var p := global_position
	var y: float = Game.world.height_at(p.x, p.z)
	if p.y > y - 3.0 or not is_nan(HitQuery.ground(self, p, 1.0, 60.0)):
		return false
	teleport(Vector3(p.x, y + 0.2, p.z))
	velocity = Vector3.ZERO
	return true


## Nearest standable place on the way to `want`: stops at walls, follows the ground, refuses drops and water.
func free_spot(want: Vector3) -> Vector3:
	var from := global_position + Vector3.UP * minf(1.0, height * 0.6)
	var flat := Vector3(want.x - global_position.x, 0.0, want.z - global_position.z)
	var dist := flat.length()
	if dist < 0.05:
		return global_position
	var dir := flat / dist
	var wall := HitQuery.ray(self, from, from + dir * (dist + radius))
	if wall and absf(wall.normal.y) < 0.6:
		dist = maxf(0.0, Vector2(wall.position.x - from.x, wall.position.z - from.z).length() - radius - 0.15)
	while dist > 0.0:
		var p := global_position + dir * dist
		p.y = maxf(global_position.y, want.y)
		var y := HitQuery.ground(self, p, 2.5, 7.0)
		if not is_nan(y) and y > _water(p) - 1.2:
			return Vector3(p.x, y + 0.02, p.z)
		dist -= 1.0
	return global_position


func _water(p: Vector3) -> float:
	return Game.world.water_level_at(p.x, p.z) if is_instance_valid(Game.world) and Game.world.has_method(&"water_level_at") else -INF


## Hit-stop, sparks, shake and sound for a landed blow, scaled by how much it staggers.
func _impact_feel(cast: Cast, t: Combatant, info: DamageInfo, result: DamageInfo.Result) -> void:
	var b := t.body()
	var dir := CombatDirector.instance()
	var away := b.global_position - info.origin
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else -global_basis.z
	var at := HitQuery.center_of(b) - away * HitQuery.radius_of(b) * 0.6
	var heavy := info.poise >= 25.0 or info.is_crit
	var mine := self == Game.player
	var victim := b == Game.player
	match result:
		DamageInfo.Result.EVADED:
			return
		DamageInfo.Result.PARRIED:
			dir.fx.spot(&"parry", &"radiant", at, 1.3, 0.25)
			Sfx.play(&"parry", at)
			return
		DamageInfo.Result.BLOCKED:
			dir.fx.impact(info.type, at, -away, 0.6, false)
			Sfx.play(&"block", at)
			if cast.school == &"melee":
				freeze_frame(0.05)
			if victim:
				Events.camera_shake.emit(0.25, 0.15)
			return
	var strength := 0.6 + info.poise / 40.0 + (0.7 if info.is_crit else 0.0)
	if not (b is Enemy and (b as Enemy).lod > 0):
		dir.fx.impact(info.type, at, away, minf(2.5, strength))
	Sfx.play(&"hit_crit" if info.is_crit else (&"hit_heavy" if heavy else &"hit_light"), at)
	if cast.school == &"melee" and not cast.from_flag:
		var stop := clampf(0.028 + info.poise * 0.0011, 0.03, 0.10) + (0.03 if info.is_crit else 0.0) + (0.04 if result == DamageInfo.Result.KILLED else 0.0)
		if not cast.basic and cast.spec.get("hits", 1) > 1:
			stop *= 0.5
		freeze_frame(stop)
		if b is Actor:
			(b as Actor).freeze_frame(stop * 1.15)
		if mine or victim:
			Events.hit_stop.emit(stop)
	if mine:
		Events.camera_shake.emit(clampf(strength * 0.16, 0.08, 0.5), 0.16)
