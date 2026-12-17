class_name Player
extends Actor
## The player character. Reads intent from `input`, stats and abilities from Game.character, and runs one action at a time:
## wind-up -> hit frames -> recovery, with early recovery cancels. See docs in PlayerInput, WeaponMoves and AbilityExecutor.

signal stamina_changed(current: float, maximum: float)
signal resource_changed(current: float, maximum: float)
signal ability_failed(slot: int, reason: StringName) ## cost, cooldown, locked, empty
signal state_entered(state: State)
signal flask_used(left: int)
signal parry_landed
signal dodged_attack

enum State { MOVE, ATTACK, DRAW, CAST, CHANNEL, DODGE, STAGGER, DRINK, INTERACT, MOUNTING, RIDING, DEAD }

# --- feel: movement ---
const RUN := 5.4
const SPRINT := 8.0
const GUARD_WALK := 2.5
const AIM_WALK := 2.7
const SWIM := 3.2
const ACCEL := 52.0
const BRAKE := 60.0
const AIR_ACCEL := 14.0
const TURN := 13.0 ## radians per second
const JUMP := 8.2
const COYOTE := 0.12
const STEP_UP := 0.5
const SAFE_FALL := 7.0
const DEADLY_FALL := 26.0
# --- feel: defence ---
const DODGE_TIME := 0.52
const DODGE_DISTANCE := 4.7
const DODGE_IFRAMES := 0.28
const DODGE_CANCEL := 0.36 ## attacks and abilities may start
const DODGE_COST := 20.0
const PARRY_WINDOW := 0.18
const PARRY_REPEAT := 0.55 ## re-raising the guard sooner than this gives no parry window
const PARRY_STAGGER := 1.5
const RIPOSTE_TIME := 1.8
const RIPOSTE_POWER := 2.2
# --- feel: attacks ---
const COMBO_MEMORY := 0.7
const CHARGE_TIME := 0.8
const CHARGE_POWER := 0.6
const DODGE_OUT_OF_WINDUP := 0.45 ## the first part of a wind-up can still be abandoned by dodging
const MAGNET_RANGE := 3.2 ## extra reach in which a swing may glide to its target
const DRAW_MIN := 0.26
const DRAW_FULL := 0.62
const HEAVY_DRAW := 0.95
# --- resources ---
const STAMINA_DELAY := 0.55
const SPRINT_COST := 13.0
const JUMP_COST := 8.0
const EXHAUST_UNTIL := 0.28 ## fraction of stamina to regain before sprinting and guarding again
const FLASK_HEAL := 0.42
const INTERACT_REACH := 2.8
const LOCK_RANGE := 24.0
const RESPAWN_DELAY := 4.0

@export var auto_respawn := true ## false lets a death screen call respawn() itself
@export var read_hardware := true ## false for tests and cutscenes: only `input` drives the player

var input := PlayerInput.new()
var camera: PlayerCamera
var flags := FlagEffects.new()
var state := State.MOVE
var stamina := 100.0
var resource := 0.0
var exhausted := false
var lock_target: Combatant
var interact_target: Node
var time_since_combat := 99.0
var ride_height := 0.0
var riposte_target: Combatant
var draw_fraction := 0.0 ## bow, 0..1, for the HUD reticle
var charge_fraction := 0.0
var cast_fraction := 0.0 ## cast bar, 0..1

var _t := 0.0 ## time in the current action
var _len := 0.0
var _cancel := 0.0
var _hit_at := 0.0
var _fired := false
var _move_spec: Dictionary
var _cast: Cast
var _act_dir := Vector3.FORWARD
var _speed := 1.0
var _combo := 0
var _heavy_combo := 0
var _combo_left := 0.0
var _heavy := false
var _charging := false
var _step_left := 0.0
var _step_speed := 0.0
var _cast_time := 0.0
var _ability: Dictionary
var _ability_slot := -1
var _stamina_wait := 0.0
var _coyote := 0.0
var _peak_y := 0.0
var _airborne := false
var _sprinting := false
var _sprint_toggle := false
var _guard_t := 0.0
var _guard_off := 9.0
var _guarding := false
var _riposte_left := 0.0
var _dodge_dir := Vector3.FORWARD
var _hurt_flash := 0.0
var _scan := 0.0
var _flick := 0.0
var _safe_pos := Vector3.ZERO
var _safe_wait := 0.0
var _last_pos := Vector3.ZERO
var _dead_for := 0.0
var _mount_row: Dictionary = {}
var _mount_visual: CharacterVisual
var _ride_speed := 0.0
var _swimming := false
var _look_cache := ""
var _shield := false
var _area_q := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	_init_actor()
	sweeps_follow_body = true
	flags.p = self
	visual = CharacterVisual.new()
	add_child(visual)
	combatant.team = 0
	combatant.stamina_for_block = _pay_block
	combatant.damage_filter = flags.filter
	camera = PlayerCamera.new()
	camera.player = self
	add_child(camera)
	var s := SphereShape3D.new()
	s.radius = INTERACT_REACH
	_area_q.shape = s
	_area_q.collision_mask = 8
	_area_q.collide_with_areas = true
	_area_q.collide_with_bodies = false
	Game.player = self
	Events.character_changed.connect(_on_character_changed)
	Events.waybell_rung.connect(_on_waybell)
	Events.enemy_killed.connect(_on_enemy_killed)
	input.pressed.connect(_on_pressed)
	if Game.character:
		bind_character()
	_safe_pos = global_position
	_last_pos = global_position
	_peak_y = global_position.y
	camera.snap(rotation.y)


func _exit_tree() -> void:
	super()
	if Game.player == self:
		Game.player = null


## Call after Game.character is set or replaced. Done automatically in _ready when it already exists.
func bind_character() -> void:
	stats.parent = Game.character.stats
	combatant.setup(Game.character.level)
	if Game.character.health > 0.0:
		combatant.health = minf(Game.character.health, combatant.max_health())
		combatant.health_changed.emit(combatant.health, combatant.max_health())
	stamina = max_stamina()
	resource = 0.0 if float(_resource_row().get("decay", 0.0)) > 0.0 else max_resource()
	_look_cache = ""
	_refresh_look()


# --- stats ---

func flag(id: StringName) -> float:
	return (Game.character.flag(id) if Game.character else 0.0) + stats.flag(id)

func weapon_type() -> StringName:
	return Game.character.weapon_type() if Game.character else &""

func max_stamina() -> float:
	return maxf(1.0, stats.value(&"max_stamina"))

func max_resource() -> float:
	return maxf(1.0, stats.value(&"max_resource"))

func _resource_row() -> Dictionary:
	return DB.cls(Game.character.cls).get("resource", {}) if Game.character else {}

func in_combat() -> bool:
	return time_since_combat < 6.0

func is_sprinting() -> bool:
	return _sprinting and state in [State.MOVE, State.RIDING]

func is_guarding() -> bool:
	return _guarding

func is_mounted() -> bool:
	return state == State.RIDING


func gain_resource(amount: float) -> void:
	if amount == 0.0:
		return
	resource = clampf(resource + amount * (stats.mult(&"resource_gain") if amount > 0.0 else 1.0), 0.0, max_resource())
	resource_changed.emit(resource, max_resource())


func spend(amount: float, counts := true) -> void:
	resource = maxf(0.0, resource - amount)
	resource_changed.emit(resource, max_resource())
	if counts:
		flags.spent(amount)


## Pays stamina. Any positive amount is enough to act; running dry exhausts the player.
func use_stamina(amount: float) -> bool:
	if stamina <= 0.0 or exhausted and stamina < amount:
		return false
	stamina -= amount
	_stamina_wait = STAMINA_DELAY
	if stamina <= 0.0:
		stamina = 0.0
		exhausted = true
	stamina_changed.emit(stamina, max_stamina())
	return true


func heal(amount: float) -> void:
	var room := combatant.max_health() - combatant.health
	combatant.heal(amount)
	flags.overheal(amount - room)


func _on_character_changed() -> void:
	if Game.character == null:
		return
	if stats.parent != Game.character.stats:
		bind_character()
		return
	var frac := combatant.health / maxf(1.0, combatant.max_health())
	stats.invalidate()
	var leveled := combatant.level != Game.character.level
	combatant.level = Game.character.level
	# Keep the same share of health when the maximum moves; a level restores everything.
	combatant.health = combatant.max_health() * (1.0 if leveled and not combatant.dead else frac)
	combatant.health_changed.emit(combatant.health, combatant.max_health())
	stamina = minf(stamina, max_stamina())
	resource = minf(resource, max_resource())
	if leveled:
		stamina = max_stamina()
		CombatDirector.instance().fx.burst(&"level_up", &"hollow", global_position, 3.0, 0.9)
		Sfx.play(&"level_up")
	_refresh_look()


## Rebuilds the model only when race, weapons or armour weight changed.
func _refresh_look() -> void:
	var c := Game.character
	var main: Dictionary = c.equipment.get(&"main_hand", {})
	var off: Dictionary = c.equipment.get(&"off_hand", {})
	var chest: Dictionary = c.equipment.get(&"chest", {})
	var key := "%s|%s|%s|%s|%s" % [c.race, main.get("base", ""), off.get("base", ""), chest.get("base", ""), c.appearance]
	if key == _look_cache:
		return
	var race := DB.race(c.race)
	if _look_cache.get_slice("|", 0) != String(c.race):
		var m := String(race.get("model", c.race))
		visual.setup("characters/" + m, m, "humanoid", float(race.get("scale", 1.0)))
		height = 1.8 * clampf(float(race.get("scale", 1.0)), 0.75, 1.15)
	_look_cache = key
	var wb: Dictionary = DB.item_base(main.base) if main.has("base") else {}
	var ob: Dictionary = DB.item_base(off.base) if off.has("base") else {}
	var type := String(wb.get("type", ""))
	var bow := type == "bow"
	visual.set_weapon(&"R", "" if bow else String(wb.get("model", "")), "" if bow else type)
	_shield = String(ob.get("type", "")) == "shield"
	visual.set_weapon(&"L", String(wb.get("model", "")) if bow else String(ob.get("model", "")), type if bow else String(ob.get("type", "")))
	var weight := "light"
	if chest.has("base"):
		weight = String(DB.item_base(chest.base).get("armor_weight", "medium"))
	visual.set_armor(weight, int(c.appearance.get("hair", 0)))
	for slot: String in ["skin", "hair", "cloth", "metal", "accent", "glow"]:
		var v: Variant = c.appearance.get(slot + "_color", c.appearance.get(slot))
		if v is Color:
			visual.tint(slot, v)


# --- input ---

func _unhandled_input(event: InputEvent) -> void:
	if not read_hardware:
		return
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and input.enabled:
			var sens := 0.0026 * float(Settings.get_value(&"mouse_sensitivity"))
			var r: Vector2 = event.screen_relative * sens
			input.look_delta += Vector2(r.x, r.y if Settings.get_value(&"invert_y") else -r.y)
		return
	if event.is_echo():
		return
	if event is InputEventMouseButton and event.pressed and input.enabled and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Settings.is_touch():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # browsers only allow this from a click
		return
	for a: StringName in Settings.BINDINGS:
		if event.is_action_pressed(a):
			input.press(a)
		elif event.is_action_released(a):
			input.release(a)


func _on_pressed(a: StringName) -> void:
	match a:
		&"lock_on":
			toggle_lock()
		&"sprint":
			_sprint_toggle = not _sprint_toggle


func _wish_sprint() -> bool:
	return input.is_held(&"sprint") if Settings.get_value(&"hold_to_sprint") else _sprint_toggle


## Movement intent in world space, relative to the camera. Length 0..1.
func wish_direction() -> Vector3:
	var d := input.direction()
	if d == Vector2.ZERO:
		return Vector3.ZERO
	var f := camera.forward()
	return f * d.y + f.cross(Vector3.UP) * d.x


# --- frame ---

func _process(delta: float) -> void:
	if hit_stop > 0.0 and state != State.DEAD:
		return
	var v := get_real_velocity() if state != State.DODGE else Vector3.ZERO
	var b := global_basis
	if state == State.RIDING:
		if _mount_visual:
			_mount_visual.set_locomotion(Vector2(0, Vector2(v.x, v.z).length()))
			_mount_visual.advance(delta)
		visual.set_locomotion(Vector2.ZERO)
	else:
		visual.set_locomotion(Vector2(v.dot(b.x), -v.dot(b.z)))
	visual.stance = 1.0 if in_combat() or _guarding or lock_target else 0.0
	visual.advance(delta * maxf(0.0, combatant.speed_factor()))


func _physics_process(delta: float) -> void:
	if hit_stop <= 0.0: # presses made during a freeze stay fresh
		input.tick(delta)
	if read_hardware and input.enabled:
		input.keys = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
	if global_position.distance_squared_to(_last_pos) > 64.0: # moved from outside, e.g. World.travel_to
		_settle()
	tick_common(delta)
	executor.tick_cooldowns(delta)
	flags.tick(delta)
	time_since_combat += delta
	if Game.character == null:
		return
	if state == State.DEAD:
		_dead_for += delta
		move(Vector3.ZERO, BRAKE, delta)
		if auto_respawn and _dead_for >= RESPAWN_DELAY:
			respawn()
		return
	_regenerate(delta)
	_check_lock()
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.12
		_scan_interact()
	_wash_status()
	if hit_stop > 0.0: # this body alone is frozen; buffers, timers and regeneration keep running
		hit_stop -= delta
		return
	_combo_left -= delta
	_riposte_left -= delta
	var slow := combatant.speed_factor()
	if slow <= 0.0: # frozen or stunned
		_set_guard(false)
		if state in [State.ATTACK, State.DRAW, State.CAST, State.CHANNEL, State.DRINK]:
			_abort_action()
		velocity.x = 0.0
		velocity.z = 0.0
		move(Vector3.ZERO, BRAKE, delta)
		return
	executor.tick(delta)
	_t += delta * _speed * slow
	match state:
		State.MOVE: _tick_move(delta, slow)
		State.ATTACK: _tick_attack(delta, slow)
		State.DRAW: _tick_draw(delta, slow)
		State.CAST: _tick_cast(delta, slow)
		State.CHANNEL: _tick_channel(delta, slow)
		State.DODGE: _tick_dodge(delta)
		State.STAGGER: _tick_locked(delta)
		State.DRINK: _tick_drink(delta, slow)
		State.INTERACT, State.MOUNTING: _tick_locked(delta)
		State.RIDING: _tick_ride(delta, slow)
	_track_ground(delta)


func _enter(s: State, length := 0.0, speed := 1.0) -> void:
	if state == s and s == State.MOVE:
		return
	state = s
	_t = 0.0
	_len = length
	_speed = speed
	_charging = false
	charge_fraction = 0.0
	if s != State.DRAW:
		draw_fraction = 0.0
		camera.aim = 0.0
	if s != State.CAST:
		cast_fraction = 0.0
	reeling = s == State.STAGGER
	combatant.super_armor = false
	state_entered.emit(s)


## Ends whatever is going on and returns to free movement.
func _abort_action(blend := 0.15) -> void:
	if state in [State.MOVE, State.RIDING, State.DEAD]:
		return
	executor.interrupt()
	stop_drive()
	visual.stop(blend)
	visual.stop(blend, true)
	_enter(State.MOVE)


# --- starting things ---

## Looks at the buffer and starts the most urgent action allowed. `dodge_only` limits it to escapes.
func _try_actions(dodge_only := false) -> bool:
	if input.is_buffered(&"dodge") and _can_dodge():
		input.consume(&"dodge")
		_start_dodge()
		return true
	if dodge_only:
		return false
	for k in CharacterData.HOTBAR_SIZE:
		if input.is_buffered(StringName("ability_%d" % (k + 1))):
			input.consume(StringName("ability_%d" % (k + 1)))
			if use_ability(k):
				return true
	if _swimming:
		return false
	if input.consume(&"light_attack"):
		return _start_attack(false)
	if input.consume(&"heavy_attack"):
		return _start_attack(true)
	return false


func _start_attack(heavy: bool) -> bool:
	var w := WeaponMoves.of(weapon_type())
	if stamina <= 0.0 or exhausted and stamina < 8.0:
		ability_failed.emit(-1, &"stamina")
		Sfx.play(&"exhausted")
		return false
	if w.get("draw", false):
		return _start_draw(heavy)
	var m: Dictionary
	if not is_on_floor() and not w.get("ranged", false) and _coyote <= 0.0:
		m = WeaponMoves.PLUNGE
	elif _sprinting and not heavy and state == State.MOVE:
		m = w.sprint
		_combo = 0
	elif heavy:
		_heavy_combo = _heavy_combo % int(w.heavy.size()) if _combo_left > 0.0 else 0
		m = w.heavy[_heavy_combo]
		_heavy_combo += 1
		_combo = 0
	else:
		_combo = _combo % int(w.light.size()) if _combo_left > 0.0 else 0
		m = w.light[_combo]
		_combo += 1
		_heavy_combo = 0
	_begin_swing(m, heavy, w)
	return true


func _begin_swing(m: Dictionary, heavy: bool, w: Dictionary) -> void:
	_set_guard(false)
	visual.stop(0.1, true)
	var timing := Timing.of(m.anim)
	var speed := attack_speed(w) * float(m.get("pace", 1.0))
	use_stamina(float(m.stamina))
	_enter(State.ATTACK, float(timing.length), speed)
	_heavy = heavy
	_move_spec = m
	_hit_at = maxf(0.02, Timing.hit_time(m.anim) - 0.03)
	_cancel = maxf(float(timing.cancel), _hit_at + 0.08)
	_fired = false
	_sprinting = false
	combatant.super_armor = w.get("armor_windup", false) and heavy or flag(&"unstoppable") > 0.0
	# Soft magnetism: turn to the best target near the intended direction and close the gap, never overshoot it.
	var wish := wish_direction()
	var ranged: bool = w.get("ranged", false) and String(m.get("kind", "")) == "projectile"
	var t := best_target(18.0 if ranged else float(m.get("range", 2.0)) + MAGNET_RANGE, 75.0)
	_act_dir = wish.normalized() if wish != Vector3.ZERO else -global_basis.z
	if ranged and t == null:
		_act_dir = camera.forward()
	target = t
	var step := float(m.get("step", 0.0))
	if t:
		_act_dir = flat_to(t.body())
		if step > 0.0:
			var gap := flat_distance(t.body()) - HitQuery.radius_of(t.body()) - radius - 0.35
			step = clampf(gap, 0.0, step + minf(MAGNET_RANGE * 0.55, 1.8))
	_step_left = absf(step)
	_step_speed = step / maxf(0.08, _hit_at / speed)
	visual.play(m.anim, speed, 0.07)


func attack_speed(w := {}) -> float:
	if w.is_empty():
		w = WeaponMoves.of(weapon_type())
	var item: Dictionary = Game.character.equipment.get(&"main_hand", {})
	var base := float(DB.item_base(item.base).get("speed", w.nominal_speed)) if item.has("base") else float(w.nominal_speed)
	return clampf(base / float(w.nominal_speed), 0.6, 1.6) * maxf(0.3, stats.mult(&"attack_speed"))


func _tick_attack(delta: float, slow: float) -> void:
	var glide := Vector3.ZERO
	if not _fired:
		# Steering is free at the start of the wind-up and fades toward the hit.
		if target and not target.dead:
			_act_dir = flat_to(target.body())
		elif _t < _hit_at * 0.6:
			var wish := wish_direction()
			if wish != Vector3.ZERO:
				_act_dir = wish.normalized()
		face(_act_dir, TURN * 1.6 * delta)
		if _heavy and _t >= _hit_at - 0.05 and input.is_held(&"heavy_attack") and charge_fraction < 1.0:
			if not _charging:
				_charging = true
				visual.set_speed(0.04)
				Sfx.play(&"charge", global_position)
			_t = _hit_at - 0.05
			charge_fraction = minf(1.0, charge_fraction + delta * _speed / CHARGE_TIME)
			if charge_fraction >= 1.0:
				flash(Fx.color_of(&"radiant"), 0.16)
		elif _charging:
			_charging = false
			visual.set_speed(_speed)
		if _t < _hit_at * DODGE_OUT_OF_WINDUP and _try_actions(true):
			return
		if _t >= _hit_at:
			_release_swing()
	if _step_left > 0.0 and not _charging and _t > _hit_at * 0.25:
		var s := minf(_step_left, absf(_step_speed) * 1.35 * delta)
		_step_left -= s
		glide = _act_dir * signf(_step_speed) * s / delta
	if _fired:
		input.sustain(&"light_attack")
		input.sustain(&"heavy_attack")
		if _t >= minf(_cancel, _hit_at + 0.12) and _try_actions(true):
			return
		if _t >= _cancel:
			if _try_actions(): # may already be the next swing of the chain
				return
			if input.is_held(&"block") and _t >= _cancel + 0.04:
				_finish_swing()
				return
			if wish_direction() != Vector3.ZERO and _t >= _cancel + 0.08 or not is_on_floor():
				_finish_swing()
				return
	velocity.x = glide.x * slow
	velocity.z = glide.z * slow
	move(glide * slow, 200.0, delta)
	if _t >= _len:
		_finish_swing()


func _finish_swing() -> void:
	_combo_left = COMBO_MEMORY
	visual.stop(0.2)
	_enter(State.MOVE)


func _release_swing() -> void:
	_fired = true
	_combo_left = COMBO_MEMORY + (_len - _t) / _speed
	if _move_spec == WeaponMoves.PLUNGE and not is_on_floor():
		# Hang on to the slam pose and land it on the ground.
		_fired = false
		_t = _hit_at - 0.01
		velocity.y = minf(velocity.y, -14.0)
		return
	var c := _basic_cast(_move_spec, _heavy)
	c.power *= 1.0 + CHARGE_POWER * charge_fraction
	if _move_spec == WeaponMoves.PLUNGE:
		c.power *= 1.0 + clampf((_peak_y - global_position.y) * 0.12, 0.0, 1.5)
		Events.camera_shake.emit(0.4, 0.25)
		_peak_y = global_position.y
	elif _move_spec.has("sprint_kick") or float(_move_spec.get("step", 0.0)) > 2.0:
		camera.kick(4.0)
	executor.perform(c)
	flags.swung(c)
	stats.remove_buff(&"_aimed")


func _basic_cast(m: Dictionary, heavy: bool) -> Cast:
	var spec := m
	if String(m.get("kind", "melee_arc")) == "projectile" and weapon_type() == &"staff" and not m.has("damage_type"):
		spec = m.duplicate()
		spec["damage_type"] = flags.element()
	var c := Cast.make(self, spec)
	c.basic = &"heavy" if heavy else &"light"
	c.target = target
	aim_cast(c)
	var rt := riposte_target
	if rt and _riposte_left > 0.0 and is_instance_valid(rt) and not rt.dead and flat_distance(rt.body()) < 4.5:
		c.power *= RIPOSTE_POWER
		c.always_crit = true
		riposte_target = null
		_riposte_left = 0.0
		Sfx.play(&"riposte", global_position)
	return c


# --- bow ---

func _start_draw(heavy: bool) -> bool:
	_set_guard(false)
	_enter(State.DRAW, 99.0, attack_speed())
	_heavy = heavy
	_move_spec = WeaponMoves.of(&"bow").heavy[0] if heavy else WeaponMoves.of(&"bow").light[0]
	var full := HEAVY_DRAW if heavy else DRAW_FULL
	visual.play(&"bow_draw", float(Timing.of(&"bow_draw").length) / full * _speed, 0.08, true)
	Sfx.play(&"bow_draw", global_position)
	return true


func _tick_draw(delta: float, slow: float) -> void:
	var full := HEAVY_DRAW if _heavy else DRAW_FULL
	draw_fraction = clampf(_t / full, 0.0, 1.0)
	var action := &"heavy_attack" if _heavy else &"light_attack"
	var held := input.is_held(action)
	camera.aim = 1.0 if held and _t > 0.22 else 0.0
	if _t >= full and _t - delta * _speed < full:
		visual.play(&"bow_aim", 1.0, 0.12, true)
		if _heavy:
			flash(Fx.color_of(&"radiant"), 0.12)
	var look := lock_target.body().global_position - global_position if lock_target else camera.forward()
	face(look, TURN * delta)
	if input.is_buffered(&"dodge") and _can_dodge() or input.is_held(&"block"):
		visual.stop(0.1, true)
		if not _try_actions(true):
			_enter(State.MOVE)
		return
	move(wish_direction() * AIM_WALK * stats.mult(&"move_speed") * slow, ACCEL, delta)
	if not held and _t >= (full * 0.85 if _heavy else DRAW_MIN):
		_loose()


func _loose() -> void:
	var m := _move_spec
	if not use_stamina(float(m.stamina)):
		visual.stop(0.1, true)
		_enter(State.MOVE)
		return
	target = lock_target if lock_target else best_target(float(m.range), 9.0)
	var c := _basic_cast(m, _heavy)
	var f := draw_fraction
	var spec := c.spec.duplicate()
	spec["speed"] = float(m.speed) * lerpf(0.6, 1.0, f)
	spec["gravity"] = lerpf(9.0, 1.5, f)
	c.spec = spec
	c.power *= lerpf(0.55, 1.25 if not _heavy else 1.0, f)
	if f >= 1.0 and not _heavy:
		c.crit_bonus += 0.08
	var speed := _speed
	_enter(State.ATTACK, float(Timing.of(m.anim).length), speed)
	_heavy = c.basic == &"heavy"
	_move_spec = m
	_fired = true
	_hit_at = 0.0
	_cancel = float(Timing.of(m.anim).cancel)
	_step_left = 0.0
	if _heavy:
		push(-c.dir * 2.0)
	visual.play(m.anim, speed, 0.04, true)
	executor.perform(c)
	flags.swung(c)
	Sfx.play(&"bow_release", global_position)
	Events.camera_shake.emit(0.1 if not _heavy else 0.28, 0.12)


# --- abilities ---

## The ability in a hotbar slot with talents applied, or {}.
func ability_in_slot(slot: int) -> Dictionary:
	if Game.character == null or slot < 0 or slot >= Game.character.hotbar.size() or Game.character.hotbar[slot] == null or StringName(Game.character.hotbar[slot]) == &"":
		return {}
	return Game.character.ability(StringName(Game.character.hotbar[slot]))


## For the HUD: {id, icon, name, cost, affordable, left, total, charges, max_charges, fraction, active}. Empty slots return {}.
func ability_state(slot: int) -> Dictionary:
	var a := ability_in_slot(slot)
	if a.is_empty():
		return {}
	var s := executor.cooldown_state(a)
	var cost := executor.cost_of(a)
	s.merge({"id": a.id, "icon": a.get("icon", ""), "name": a.get("name", ""), "cost": cost, "affordable": resource >= cost or flag(&"blood_price") > 0.0,
		"active": stats.buffs.has(StringName(a.id)) or _ability_slot == slot and state in [State.CAST, State.CHANNEL]})
	return s


func use_ability(slot: int) -> bool:
	var a := ability_in_slot(slot)
	if a.is_empty():
		ability_failed.emit(slot, &"empty")
		return false
	return use_ability_data(a, slot)


## Starts any ability dictionary. Tests and items use this directly.
func use_ability_data(a: Dictionary, slot := -1) -> bool:
	if not executor.is_ready(a):
		ability_failed.emit(slot, &"cooldown")
		return false
	var cost := executor.cost_of(a)
	if resource < cost and flag(&"blood_price") <= 0.0:
		ability_failed.emit(slot, &"cost")
		return false
	if state == State.ATTACK or state == State.DODGE:
		visual.stop(0.1)
	_set_guard(false)
	_sprinting = false
	var missing := maxf(0.0, cost - resource)
	if missing > 0.0:
		var price := combatant.max_health() * flag(&"blood_price") * missing / 10.0
		combatant.health = maxf(1.0, combatant.health - price)
		combatant.health_changed.emit(combatant.health, combatant.max_health())
	_ability = a
	_ability_slot = slot
	_cast = Cast.make(self, a)
	_cast.cost_paid = cost
	spend(cost)
	executor.start_cooldown(a)
	Events.ability_used.emit(slot, StringName(a.get("id", &"")), float(a.get("cooldown", 0.0)))
	var anim := StringName(a.get("anim", "cast_forward"))
	var timing := Timing.of(anim)
	var speed := stats.mult(&"cast_speed") if _cast.school == &"spell" else stats.mult(&"attack_speed")
	speed = clampf(speed, 0.4, 3.0)
	_cast_time = float(a.get("cast_time", 0.0))
	_enter(State.CAST, float(timing.length), speed)
	_fired = false
	_hit_at = Timing.hit_time(anim)
	_cancel = maxf(float(timing.cancel), _hit_at + 0.05)
	var kind := String(a.get("kind", ""))
	if kind in ["dash_strike", "blink", "leap"]: # movement skills answer at once
		_hit_at = minf(_hit_at, 0.06)
	if _cast_time > 0.0 and _cast_time * speed > _hit_at + 0.1:
		# Hold the casting pose, then play the release.
		visual.play(&"cast_channel", 1.0, 0.12, a.get("move_while_casting", false))
	else:
		_hit_at = maxf(_hit_at, _cast_time)
		_cast_time = 0.0
		visual.play(anim, speed, 0.07, a.get("move_while_casting", false))
	if flag(&"unstoppable") > 0.0:
		combatant.super_armor = true
	target = lock_target if lock_target else best_target(_reach_of(a), 60.0)
	aim_cast(_cast)
	var element := StringName(a.get("damage_type", &"physical"))
	if _cast.school == &"spell" or _cast_time > 0.0:
		CombatDirector.instance().fx.spot(StringName("cast_" + String(element)), element, muzzle(), 0.7, 0.3)
	Sfx.play(StringName("cast_" + String(element)), global_position)
	return true


func _reach_of(a: Dictionary) -> float:
	match String(a.get("kind", "")):
		"projectile": return 30.0
		"melee_arc": return float(a.get("range", 2.5)) + 2.0
		"dash_strike", "blink", "leap": return float(a.get("distance", 6.0)) + 3.0
	return maxf(6.0, float(a.get("range", 10.0)))


func _tick_cast(delta: float, slow: float) -> void:
	var mobile: bool = _ability.get("move_while_casting", false)
	if not _fired:
		if target and is_instance_valid(target) and not target.dead:
			face(flat_to(target.body()), TURN * 1.5 * delta)
		elif String(_ability.get("kind", "")) not in ["dash_strike", "blink", "leap"]:
			face(camera.forward() if _cast.school != &"melee" or wish_direction() == Vector3.ZERO else wish_direction(), TURN * 1.5 * delta)
		if _cast_time > 0.0:
			cast_fraction = clampf(_t / _cast_time, 0.0, 1.0)
			if _t >= _cast_time:
				_cast_time = 0.0
				cast_fraction = 0.0
				var anim := StringName(_ability.get("anim", "cast_forward"))
				# The cast bar already was the wind-up: enter the clip just before its release frame.
				_t = maxf(0.0, _hit_at - 0.09)
				visual.play(anim, _speed, 0.09, mobile, _t)
			elif input.is_buffered(&"dodge") and _can_dodge():
				_refund()
				_try_actions(true)
				return
		elif _t >= _hit_at:
			_release_ability()
			if state != State.CAST:
				return
	elif _t >= _cancel and not executor.is_busy():
		if _try_actions():
			return
		if wish_direction() != Vector3.ZERO or _t >= _len:
			visual.stop(0.2)
			visual.stop(0.2, true)
			_enter(State.MOVE)
			return
	elif _t >= _hit_at + 0.12 and not executor.is_busy() and _try_actions(true):
		return
	var v := wish_direction() * RUN * 0.6 * stats.mult(&"move_speed") * slow if mobile and drive_time <= 0.0 else Vector3.ZERO
	move(v, ACCEL if mobile else BRAKE, delta)
	if _t >= _len and _fired and not executor.is_busy():
		visual.stop(0.2)
		_enter(State.MOVE)


func _release_ability() -> void:
	_fired = true
	aim_cast(_cast)
	if String(_ability.get("kind", "")) in ["dash_strike", "leap"]:
		face(_cast.dir)
		camera.kick(7.0)
	if _cast.school == &"melee" or _ability.get("kind") == "beam":
		face(_cast.dir)
	executor.perform(_cast)
	flags.ability_used(_ability, _cast.cost_paid, _cast)
	if executor.beam:
		var mobile: bool = _ability.get("move_while_casting", false)
		_enter(State.CHANNEL, 999.0)
		visual.play(&"cast_channel", 1.0, 0.1, mobile)


func _tick_channel(delta: float, slow: float) -> void:
	if executor.beam == null:
		visual.stop(0.2)
		visual.stop(0.2, true)
		_enter(State.MOVE)
		return
	if input.is_buffered(&"dodge") and _can_dodge():
		executor.interrupt()
		_try_actions(true)
		return
	face(executor.beam.dir, TURN * delta)
	var mobile: bool = _ability.get("move_while_casting", false)
	move(wish_direction() * RUN * 0.5 * slow if mobile else Vector3.ZERO, ACCEL, delta)


## A cast broken before its release gives back its cost and most of its cooldown.
func _refund() -> void:
	if _cast and not _fired and state == State.CAST:
		resource = minf(max_resource(), resource + _cast.cost_paid)
		resource_changed.emit(resource, max_resource())
		var id := StringName(_ability.get("id", &""))
		if executor.cooldowns.has(id):
			executor.cooldowns[id].left = minf(executor.cooldowns[id].left, 0.8)
	_cast = null


# --- aiming ---

## Best hostile within reach. Lock-on wins; otherwise the smallest mix of angle and distance from the intended direction.
func best_target(reach: float, cone_degrees: float) -> Combatant:
	if lock_target and not lock_target.dead and flat_distance(lock_target.body()) <= maxf(reach, 4.0) + 6.0:
		return lock_target
	var ref := wish_direction()
	if ref == Vector3.ZERO or cone_degrees < 20.0:
		ref = camera.forward()
	ref = ref.normalized()
	var best: Combatant
	var best_score := INF
	var cone := deg_to_rad(cone_degrees)
	for a in CombatDirector.instance().actors:
		var c := a.combatant
		if c.dead or c.team == combatant.team or a.untargetable:
			continue
		var d := flat_distance(a) - a.radius
		if d > reach or absf(a.global_position.y - global_position.y) > maxf(3.0, reach * 0.5):
			continue
		var ang := ref.angle_to(flat_to(a))
		# Something in your face counts even outside the cone.
		if ang > cone and not (d < 1.6 and ang < 2.2 and cone_degrees >= 20.0):
			continue
		var score := d / reach + ang / cone * 1.2 - (0.25 if c == target else 0.0)
		if score < best_score:
			best_score = score
			best = c
	if best and not HitQuery.clear(combatant, HitQuery.center_of(self), HitQuery.center_of(best.body())):
		return null
	return best


func aim_cast(c: Cast) -> void:
	c.origin = muzzle()
	var kind := String(c.spec.get("kind", "melee_arc"))
	var t := target if target and is_instance_valid(target) and not target.dead else null
	if lock_target:
		t = lock_target
	if c.basic == &"" and (t == null or c != _cast):
		t = lock_target if lock_target else best_target(_reach_of(c.spec), 60.0 if kind != "projectile" else 14.0)
	c.target = t
	var wish := wish_direction()
	if kind in ["dash_strike", "blink", "leap"]:
		if c.school == &"ranged" and kind == "leap":
			c.dir = wish.normalized() if wish != Vector3.ZERO else global_basis.z # spring away
			c.target = null
			return
		if wish != Vector3.ZERO and (t == null or wish.normalized().dot(flat_to(t.body())) < 0.5):
			c.dir = wish.normalized()
			c.target = null
		else:
			c.dir = flat_to(t.body()) if t else -global_basis.z
		c.aim = c.dir
		return
	var reach := float(c.spec.get("range", 40.0))
	if kind == "projectile" and c.basic == &"":
		reach = 40.0
	if t:
		var at := HitQuery.center_of(t.body())
		if kind == "projectile":
			var b := t.body() as CharacterBody3D
			if b: # lead moving targets
				at += b.velocity * muzzle().distance_to(at) / maxf(1.0, float(c.spec.get("speed", 26.0))) * 0.7
		c.aim = (at - muzzle()).normalized()
		c.dir = flat_to(t.body())
		c.point = t.body().global_position
	else:
		var p := camera.aim_point(maxf(reach, 8.0) + camera._dist)
		var melee: bool = c.school == &"melee" and kind != "projectile"
		c.aim = (p - muzzle()).normalized() if not melee else -global_basis.z
		c.dir = -global_basis.z if melee else Vector3(c.aim.x, 0.0, c.aim.z).normalized()
		if c.aim.dot(camera.forward()) < 0.2 and not melee: # pointing at something behind the muzzle
			c.aim = camera.view_direction()
			c.dir = camera.forward()
		c.point = p
	if kind in ["ground_aoe", "trap", "summon"]:
		c.point = clamp_point(c.point, c)


func is_behind(b: Node3D) -> bool:
	var from_them := global_position - b.global_position
	from_them.y = 0.0
	return from_them.length_squared() > 0.01 and (-b.global_basis.z).angle_to(from_them) > deg_to_rad(110.0)


# --- defence ---

func _can_dodge() -> bool:
	return stamina > 0.0 and not (exhausted and stamina < 10.0) and (is_on_floor() or _coyote > 0.0) and not _swimming and state != State.RIDING


func _start_dodge() -> void:
	executor.interrupt()
	stop_drive()
	_set_guard(false)
	visual.stop(0.08, true)
	use_stamina(DODGE_COST * maxf(0.1, 1.0 + stats.value(&"dodge_cost")) if stats.value(&"dodge_cost") <= 0.0 and stats.value(&"dodge_cost") > -1.0 else DODGE_COST * stats.mult(&"dodge_cost"))
	var wish := wish_direction()
	var recover := 1.0 + flag(&"dodge_recovery")
	_dodge_dir = wish.normalized() if wish != Vector3.ZERO else global_basis.z
	var anim := &"dodge_f"
	if wish == Vector3.ZERO:
		anim = &"dodge_b"
	elif lock_target:
		var f := flat_to(lock_target.body())
		var side := _dodge_dir.dot(f.cross(Vector3.UP))
		var ahead := _dodge_dir.dot(f)
		face(f)
		if absf(side) > absf(ahead):
			anim = &"dodge_r" if side > 0.0 else &"dodge_l"
		elif ahead < 0.0:
			anim = &"dodge_b"
	else:
		face(_dodge_dir)
	_enter(State.DODGE, DODGE_IFRAMES + (DODGE_TIME - DODGE_IFRAMES) * recover)
	_cancel = DODGE_IFRAMES + (DODGE_CANCEL - DODGE_IFRAMES) * recover
	if flag(&"dodge_blink") > 0.0:
		var from := HitQuery.center_of(self)
		teleport(free_spot(global_position + _dodge_dir * DODGE_DISTANCE * 1.1))
		grant_iframes(_len)
		velocity = Vector3.ZERO
		var d := CombatDirector.instance()
		d.fx.spot(&"blink_out", flags.element(), from, 1.0)
		d.fx.line(&"blink_trail", flags.element(), from, HitQuery.center_of(self), 0.2, 0.2)
		_cancel *= 0.6
	else:
		grant_iframes(DODGE_IFRAMES)
		collision_mask &= ~HitQuery.ENEMY
	visual.play(anim, float(Timing.of(anim).length) / _len, 0.05)
	Sfx.play(&"dodge", global_position)


func _tick_dodge(delta: float) -> void:
	var f := clampf(_t / _len, 0.0, 1.0)
	# Fast out, soft landing: integrates to DODGE_DISTANCE.
	var speed := DODGE_DISTANCE / DODGE_TIME * 1.9 * pow(1.0 - f, 0.9)
	if flag(&"dodge_blink") > 0.0:
		speed = 0.0
	var v := _dodge_dir * speed
	velocity.x = v.x
	velocity.z = v.z
	move(v, 400.0, delta)
	if _t >= _cancel:
		_end_dodge_pass()
		if _try_actions():
			return
		if wish_direction() != Vector3.ZERO and _t >= _cancel + 0.06 or _t >= _len:
			visual.stop(0.16)
			_enter(State.MOVE)


func _end_dodge_pass() -> void:
	collision_mask |= HitQuery.ENEMY


func _set_guard(on: bool) -> void:
	if on == _guarding:
		return
	_guarding = on
	combatant.blocking = on
	if on:
		_guard_t = 0.0
		combatant.parry_window = _guard_off > PARRY_REPEAT
		visual.play(&"block", 1.0, 0.06, true)
		Sfx.play(&"guard", global_position)
	else:
		_guard_off = 0.0
		combatant.parry_window = false
		visual.stop(0.14, true)


func _tick_guard(delta: float) -> void:
	if _guarding:
		_guard_t += delta
		if _guard_t >= PARRY_WINDOW + flag(&"parry_window"):
			combatant.parry_window = false
	else:
		_guard_off += delta
	_set_guard(input.is_held(&"block") and not exhausted and is_on_floor() and not _swimming)


## Combatant asks before absorbing a blow. False breaks the guard.
func _pay_block(poise: float) -> bool:
	var cost := clampf(poise * (0.45 if _shield else 0.75), 4.0, 45.0)
	stamina -= cost
	_stamina_wait = STAMINA_DELAY * 1.4
	var held := stamina > 0.0
	if not held:
		stamina = 0.0
		exhausted = true
	stamina_changed.emit(stamina, max_stamina())
	return held


func _on_blocked(i: DamageInfo) -> void:
	time_since_combat = 0.0
	gain_resource(float(_resource_row().get("on_block", 0.0)))
	visual.play(&"block_hit", 1.0, 0.03, true)
	push(_away(i) * clampf(i.poise * 0.12, 1.0, 5.0))
	flags.guarded(i, false)


func _on_parried(i: DamageInfo) -> void:
	time_since_combat = 0.0
	gain_resource(float(_resource_row().get("on_block", 0.0)) * 2.0)
	stamina = minf(max_stamina(), stamina + 18.0)
	stamina_changed.emit(stamina, max_stamina())
	visual.play(&"parry", 1.2, 0.03, true)
	flash(Fx.color_of(&"radiant"), 0.15)
	freeze_frame(0.10)
	Events.hit_stop.emit(0.1)
	Events.camera_shake.emit(0.35, 0.2)
	var foe := i.source as Actor if is_instance_valid(i.source) else null
	if foe and flat_distance(foe) < 5.0:
		foe.freeze_frame(0.12)
		if foe is Enemy:
			(foe as Enemy).be_parried(PARRY_STAGGER)
		riposte_target = foe.combatant
		_riposte_left = RIPOSTE_TIME
	combatant.parry_window = false
	parry_landed.emit()
	flags.guarded(i, true)


func _on_evaded(_i: DamageInfo) -> void:
	time_since_combat = 0.0
	if state == State.DODGE:
		gain_resource(float(_resource_row().get("on_dodge", 0.0)))
		dodged_attack.emit()
		flags.evaded()


func _away(i: DamageInfo) -> Vector3:
	var d := global_position - i.origin
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.001 else global_basis.z


func _on_hurt(i: DamageInfo, amount: float) -> void:
	time_since_combat = 0.0
	gain_resource(float(_resource_row().get("on_hurt", 0.0)))
	flash(Color("ff5040"), 0.16)
	push(_away(i) * i.knockback)
	Events.camera_shake.emit(clampf(amount / combatant.max_health() * 2.2, 0.15, 0.7), 0.22)
	Sfx.play(&"player_hurt", global_position)
	if state == State.RIDING:
		dismount()
	if state == State.MOVE:
		visual.play(&"hit_f" if _is_front(i) else &"hit_b", 1.2, 0.04, true)
	elif state == State.DRINK and amount > combatant.max_health() * 0.2:
		_abort_action()
	hit_taken.emit(i, amount)
	flags.hurt(i, amount)


func _is_front(i: DamageInfo) -> bool:
	return _away(i).dot(global_basis.z) > 0.0


func _on_staggered(i: DamageInfo) -> void:
	if combatant.dead or state in [State.DEAD, State.RIDING] or combatant.super_armor:
		return
	var broke := _guarding and exhausted
	_refund()
	executor.interrupt()
	_end_dodge_pass()
	_set_guard(false)
	visual.stop(0.05, true)
	var heavy := i.poise >= 60.0 and not broke
	var anim := &"guard_break" if broke else (&"knockdown" if heavy else &"stagger")
	var secs := 1.0 if broke else (0.95 if heavy else 0.55)
	_enter(State.STAGGER, secs)
	visual.play(anim, float(Timing.of(anim).length) / secs, 0.05)
	push(_away(i) * maxf(i.knockback, 4.0))
	Events.camera_shake.emit(0.5, 0.3)
	Sfx.play(&"guard_break" if broke else &"stagger", global_position)


func _tick_locked(delta: float) -> void:
	move(Vector3.ZERO, 18.0, delta)
	if state == State.INTERACT and not _fired and _t >= _len * 0.45:
		_fired = true
		if is_instance_valid(interact_target) and interact_target.has_method(&"interact"):
			interact_target.interact(self)
	if state == State.MOUNTING and _t >= _len:
		_begin_ride()
		return
	if state == State.STAGGER and _t > _len * 0.65 and _try_actions(true): # roll out of the tail
		return
	if _t >= _len:
		visual.stop(0.2)
		_enter(State.MOVE)


# --- free movement ---

func _tick_move(delta: float, slow: float) -> void:
	_tick_guard(delta)
	if _try_actions():
		return
	if input.consume(&"flask") and use_flask():
		return
	if input.consume(&"interact") and try_interact():
		return
	if input.consume(&"mount") and mount():
		return
	var wish := wish_direction()
	_swimming = _water_depth() > height * 0.72
	if _swimming:
		_swim(wish, delta, slow)
		return
	if input.is_buffered(&"jump") and _coyote > 0.0 and stamina > 0.0:
		input.consume(&"jump")
		use_stamina(JUMP_COST)
		velocity.y = JUMP
		_coyote = 0.0
		_set_guard(false)
		visual.play(&"jump", 1.0, 0.06)
		Sfx.play(&"jump", global_position)
	_sprinting = _wish_sprint() and wish.length() > 0.4 and not exhausted and not _guarding and is_on_floor() or _sprinting and not is_on_floor()
	if _sprinting and is_on_floor():
		stamina -= SPRINT_COST * delta
		_stamina_wait = 0.25
		if stamina <= 0.0:
			stamina = 0.0
			exhausted = true
			_sprinting = false
		stamina_changed.emit(stamina, max_stamina())
	var speed := SPRINT if _sprinting else RUN
	if _guarding:
		speed = GUARD_WALK
	speed *= stats.mult(&"move_speed") * slow
	var depth := _water_depth()
	if depth > 0.35:
		speed *= lerpf(1.0, 0.5, clampf((depth - 0.35) / 0.9, 0.0, 1.0))
	# Locked on or guarding: keep facing the threat and strafe. Otherwise turn into the run.
	if lock_target and not _sprinting:
		face(flat_to(lock_target.body()), TURN * delta)
	elif _guarding:
		face(camera.forward(), TURN * delta)
	elif wish != Vector3.ZERO:
		face(wish, TURN * delta)
	var goal := wish * speed
	var accel := (ACCEL if wish != Vector3.ZERO else BRAKE) if is_on_floor() else AIR_ACCEL
	_step_over(goal, delta)
	move(goal, accel, delta)


## Lifts the body over ledges up to STEP_UP high.
func _step_over(goal: Vector3, delta: float) -> void:
	if not is_on_wall() or not is_on_floor() or goal.length_squared() < 0.5:
		return
	var ahead := goal.normalized() * (radius * 0.6 + goal.length() * delta)
	var up := Transform3D(global_basis, global_position + Vector3.UP * STEP_UP)
	if test_move(global_transform, Vector3.UP * STEP_UP) or test_move(up, ahead):
		return
	var y := HitQuery.ground(self, global_position + ahead * 1.6, STEP_UP + 0.1, 0.2)
	if not is_nan(y) and y - global_position.y > 0.05 and y - global_position.y <= STEP_UP:
		global_position.y = y + 0.01


func _track_ground(delta: float) -> void:
	_last_pos = global_position
	if _rescue_from_fall():
		_settle()
	if is_on_floor():
		if _airborne:
			_airborne = false
			_land(_peak_y - global_position.y)
		_coyote = COYOTE
		_peak_y = global_position.y
		_safe_wait -= delta
		if _safe_wait <= 0.0 and _water_depth() < 0.3:
			_safe_wait = 0.5
			_safe_pos = global_position
	else:
		_coyote -= delta
		_peak_y = maxf(_peak_y, global_position.y)
		if _swimming or drive_time > 0.0:
			_peak_y = global_position.y
		elif not _airborne and _coyote < COYOTE - 0.1:
			_airborne = true
			if state == State.MOVE:
				visual.play(&"fall", 1.0, 0.25)
		# Fell out of the world.
		if global_position.y < _safe_pos.y - 120.0:
			teleport(_safe_pos + Vector3.UP * 0.2)
			velocity = Vector3.ZERO
			_peak_y = global_position.y
			_environment_damage(0.25)


## Forgets the fall and the old surroundings after the body was put somewhere else.
func _settle() -> void:
	velocity = Vector3.ZERO
	impulse = Vector3.ZERO
	_airborne = false
	_peak_y = global_position.y
	_safe_pos = global_position
	_last_pos = global_position
	camera.snap()


func _land(drop: float) -> void:
	if state == State.MOVE:
		visual.play(&"land", 1.0, 0.04)
		visual.stop(0.2)
	if drop > SAFE_FALL:
		_environment_damage(clampf((drop - SAFE_FALL) / (DEADLY_FALL - SAFE_FALL), 0.05, 1.0))
		Events.camera_shake.emit(0.6, 0.35)
		if not combatant.dead and state == State.MOVE:
			_enter(State.STAGGER, 0.6)
			visual.play(&"land", 0.5, 0.04)
	elif drop > 1.0:
		Events.camera_shake.emit(0.12, 0.12)
		Sfx.play(&"land", global_position)


func _environment_damage(share: float) -> void:
	var i := DamageInfo.new()
	i.amount = combatant.max_health() * share
	i.is_dot = true # no block, parry, evasion or poise
	i.origin = global_position
	i.tags = [&"environment"]
	combatant.receive(i)


func _water_depth() -> float:
	return _water(global_position) - global_position.y


func _swim(wish: Vector3, delta: float, slow: float) -> void:
	_set_guard(false)
	_sprinting = false
	if wish != Vector3.ZERO:
		face(wish, TURN * 0.5 * delta)
	visual.play(&"swim" if visual.has_anim(&"swim") else &"fall", 1.0, 0.3)
	velocity.x = move_toward(velocity.x, wish.x * SWIM * slow, 10.0 * delta)
	velocity.z = move_toward(velocity.z, wish.z * SWIM * slow, 10.0 * delta)
	# float with the shoulders at the surface
	velocity.y = clampf((_water_depth() - height * 0.74) * 6.0, -3.0, 3.0)
	move_and_slide()
	_peak_y = global_position.y
	if _water_depth() <= height * 0.72:
		_swimming = false
		visual.stop(0.3)


func _regenerate(delta: float) -> void:
	_stamina_wait -= delta
	var top := max_stamina()
	if _stamina_wait <= 0.0 and stamina < top:
		stamina = minf(top, stamina + stats.value(&"stamina_regen") * (0.35 if _guarding else 1.0) * delta)
		stamina_changed.emit(stamina, top)
	if exhausted and stamina >= top * EXHAUST_UNTIL:
		exhausted = false
	var row := _resource_row()
	var rate := stats.scale_from(&"resource_regen", float(row.get("regen", 0.0)))
	if flag(&"moving_regen") > 0.0 and Vector2(velocity.x, velocity.z).length_squared() > 1.0:
		rate *= 1.0 + flag(&"moving_regen")
	if not in_combat():
		rate -= float(row.get("decay", 0.0))
	if rate != 0.0:
		var before := resource
		resource = clampf(resource + rate * delta, 0.0, max_resource())
		if resource != before:
			resource_changed.emit(resource, max_resource())


func _wash_status() -> void:
	var c := Color(0, 0, 0, 0)
	if not combatant.statuses.is_empty():
		c = Enemy.status_wash(combatant)
	visual.set_wash(c)


# --- lock-on ---

func toggle_lock() -> void:
	set_lock(null if lock_target else _pick_lock(camera.forward(), null))


func set_lock(c: Combatant) -> void:
	if c == lock_target:
		return
	lock_target = c
	Events.lock_target_changed.emit(c.body() if c else null)


## Called by the camera with the frame's look input: a flick left or right changes target.
func lock_flick(look: Vector2) -> void:
	_flick = move_toward(_flick, 0.0, 0.02) + look.x
	if absf(_flick) > 0.32:
		cycle_lock(signf(_flick))
		_flick = 0.0


## side: 1 next target to the right, -1 to the left.
func cycle_lock(side: float) -> void:
	if lock_target == null:
		return
	var f := flat_to(lock_target.body())
	var best: Combatant
	var best_a := deg_to_rad(80.0)
	for a in CombatDirector.instance().actors:
		if not _lockable(a, LOCK_RANGE) or a.combatant == lock_target:
			continue
		var ang := -f.signed_angle_to(flat_to(a), Vector3.UP) * side
		if ang > 0.02 and ang < best_a:
			best_a = ang
			best = a.combatant
	if best:
		set_lock(best)


func _lockable(a: Actor, reach: float) -> bool:
	return not a.combatant.dead and a.combatant.team != combatant.team and not a.untargetable and global_position.distance_to(a.global_position) <= reach


func _pick_lock(dir: Vector3, skip: Combatant, reach := LOCK_RANGE, cone := 1.1) -> Combatant:
	var best: Combatant
	var best_s := INF
	for a in CombatDirector.instance().actors:
		if a.combatant == skip or not _lockable(a, reach):
			continue
		var ang := dir.angle_to(flat_to(a))
		var d := flat_distance(a)
		if ang > cone and d > 4.0 or not HitQuery.clear(combatant, HitQuery.center_of(self), HitQuery.center_of(a)):
			continue
		var s := ang * 1.5 + d / reach
		if s < best_s:
			best_s = s
			best = a.combatant
	return best


func _check_lock() -> void:
	if lock_target == null:
		return
	if not is_instance_valid(lock_target) or not lock_target.is_inside_tree():
		lock_target = null
		Events.lock_target_changed.emit(null)
	elif lock_target.dead:
		set_lock(_pick_lock(camera.forward(), lock_target, 13.0, 1.8))
	elif global_position.distance_to(lock_target.body().global_position) > LOCK_RANGE * 1.25:
		set_lock(null)


# --- dealing damage ---

func modify_hit(c: Cast, t: Combatant, i: DamageInfo) -> void:
	flags.modify(c, t, i)


func landed_hit(c: Cast, t: Combatant, i: DamageInfo, dealt: float, result: DamageInfo.Result) -> void:
	super(c, t, i, dealt, result)
	if result != DamageInfo.Result.HIT and result != DamageInfo.Result.KILLED:
		return
	time_since_combat = 0.0
	if not c.from_flag:
		if c.basic != &"":
			# Full gain for the first body, a third for each further one.
			gain_resource(float(_resource_row().get("on_hit", 0.0)) * (1.0 if c.hit_count == 1 else 0.33))
		var life := stats.value(&"life_on_hit") + dealt * stats.value(&"life_steal")
		if life > 0.0:
			heal(life)
	flags.landed(c, t, i, dealt, result)


## Called by anything this player kills, damage over time included.
func on_kill(t: Combatant, i: DamageInfo) -> void:
	if stats.value(&"life_on_kill") > 0.0:
		heal(stats.value(&"life_on_kill"))
	flags.killed(t, i)


func _on_enemy_killed(_e: Node3D, _id: StringName, _level: int, _tier: String) -> void:
	if Game.character:
		Game.character.stats_log["kills"] = int(Game.character.stats_log.get("kills", 0)) + 1


# --- flasks, items, interaction ---

func use_flask() -> bool:
	if Game.character.flasks <= 0:
		Events.toast.emit("The flask is empty.", &"bad")
		return false
	if combatant.health >= combatant.max_health() and combatant.statuses.is_empty():
		return false
	_set_guard(false)
	_enter(State.DRINK, float(Timing.of(&"drink").length))
	_fired = false
	_hit_at = Timing.hit_time(&"drink")
	visual.play(&"drink", 1.0, 0.1, true)
	Sfx.play(&"drink", global_position)
	return true


func _tick_drink(delta: float, slow: float) -> void:
	var wish := wish_direction()
	if wish != Vector3.ZERO and lock_target == null:
		face(wish, TURN * 0.6 * delta)
	elif lock_target:
		face(flat_to(lock_target.body()), TURN * 0.6 * delta)
	move(wish * GUARD_WALK * slow, ACCEL, delta)
	if not _fired and _t >= _hit_at:
		_fired = true
		Game.character.flasks -= 1
		heal(combatant.max_health() * FLASK_HEAL * stats.mult(&"flask_power"))
		CombatDirector.instance().fx.spot(&"heal", &"heal", HitQuery.center_of(self), 1.4, 0.6)
		flask_used.emit(Game.character.flasks)
	if _try_actions(true) or _t >= _len:
		if state == State.DRINK:
			visual.stop(0.15, true)
			_enter(State.MOVE)


func refill_flasks() -> void:
	Game.character.flasks = Game.character.max_flasks
	flask_used.emit(Game.character.flasks)


## Consumables: item base key `use: {heal, resource, duration, mods, flags}`. Shares of the maximum. Returns true when consumed.
func use_item(uid: int) -> bool:
	if combatant.dead:
		return false
	for item: Dictionary in Game.character.bag:
		if item.uid != uid:
			continue
		var b := DB.item_base(item.base)
		var use: Variant = b.get("use")
		if not use is Dictionary:
			return false
		heal(combatant.max_health() * float(use.get("heal", 0.0)))
		resource = minf(max_resource(), resource + max_resource() * float(use.get("resource", 0.0)))
		resource_changed.emit(resource, max_resource())
		if use.has("mods") or use.has("flags"):
			stats.add_buff(StringName(item.base), use.get("mods", []), float(use.get("duration", 10.0)), use.get("flags", {}), 1, String(b.get("icon", "")))
		Sfx.play(&"drink", global_position)
		return Game.character.remove_item(uid)
	return false


func _scan_interact() -> void:
	if state == State.INTERACT:
		return
	var best: Node
	var best_s := INF
	if state in [State.MOVE, State.RIDING]:
		_area_q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.9)
		for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(_area_q, 12):
			var n := hit.collider as Node3D
			if n == null or not n.is_in_group(&"interactable"):
				continue
			var d := flat_distance(n)
			var s := d - 0.8 * (-global_basis.z).dot(flat_to(n))
			if s < best_s:
				best_s = s
				best = n
	if best != interact_target or interact_target and not is_instance_valid(interact_target):
		interact_target = best
		Events.interact_target_changed.emit(best)


func try_interact() -> bool:
	if not is_instance_valid(interact_target):
		interact_target = null
		return false
	var n := interact_target as Node3D
	if n:
		face(flat_to(n))
	_set_guard(false)
	_enter(State.INTERACT, 0.55)
	_fired = false
	visual.play(&"interact", float(Timing.of(&"interact").length) / 0.55, 0.08)
	return true


# --- mounts ---

## Rides Game.character.active_mount, or a data/mounts.gd row {model, speed, sprint, stamina, turn (degrees), jump (metres), swim}. False when not possible here.
func mount(row := {}) -> bool:
	if state == State.RIDING:
		dismount()
		return false
	if row.is_empty():
		var id := Game.character.active_mount
		if id == &"":
			Events.toast.emit("You have no mount.", &"info")
			return false
		row = mount_row(id)
	if not is_on_floor() or _swimming or time_since_combat < 2.0 or _water_depth() > 0.9:
		Events.toast.emit("You cannot mount here.", &"bad")
		return false
	if is_instance_valid(Game.world) and Game.world.has_method(&"can_mount") and not Game.world.can_mount():
		Events.toast.emit("There is no room to ride here.", &"bad")
		return false
	_set_guard(false)
	_mount_row = row
	_enter(State.MOUNTING, 0.6)
	if _mount_visual == null:
		_mount_visual = CharacterVisual.new()
		add_child(_mount_visual)
	var m := String(row.get("model", "horse"))
	if _mount_visual.model != m:
		_mount_visual.setup("mounts/" + m, m, "quadruped", float(row.get("scale", 1.0)) * (1.45 if not ResourceLoader.exists("res://assets/mounts/%s.glb" % m) else 1.0))
	_mount_visual.visible = true
	visual.play(&"mount", float(Timing.of(&"mount").length) / 0.6, 0.08)
	Sfx.play(&"mount", global_position)
	return true


## Mount tables belong to data/; until DB exposes them a steady horse stands in.
static func mount_row(id: StringName) -> Dictionary:
	if DB.has_method(&"mount"):
		return DB.call(&"mount", id)
	if ResourceLoader.exists("res://data/mounts.gd"):
		var s: GDScript = load("res://data/mounts.gd")
		var all: Variant = s.get("ALL")
		if all is Dictionary and all.has(id):
			return all[id]
	return {"id": id, "model": String(id), "speed": 12.0}


func _begin_ride() -> void:
	_enter(State.RIDING, INF)
	ride_height = float(_mount_row.get("seat", 1.05))
	visual.position.y = ride_height - 0.95 * visual.scale.y + 0.1
	visual.show_weapons(false)
	visual.play(&"ride_idle", 1.0, 0.1)
	camera.distance_scale = 1.35
	_ride_speed = 0.0
	set_lock(null)
	Events.mounted_changed.emit(true)


func dismount() -> void:
	if state != State.RIDING and state != State.MOUNTING:
		return
	ride_height = 0.0
	visual.position.y = 0.0
	visual.show_weapons(true)
	_mount_visual.visible = false
	camera.distance_scale = 1.0
	visual.play(&"dismount", 1.4, 0.06)
	visual.stop(0.35)
	_enter(State.MOVE)
	Events.mounted_changed.emit(false)


func _tick_ride(delta: float, slow: float) -> void:
	if input.consume(&"mount") or input.consume(&"interact") and not is_instance_valid(interact_target) or _water_depth() > height * 0.8 and not _mount_row.get("swim", false):
		dismount()
		return
	if input.is_buffered(&"interact"):
		dismount()
		return
	if input.is_buffered(&"light_attack") or input.is_buffered(&"heavy_attack") or input.is_buffered(&"dodge"):
		dismount() # the press stays buffered, so you leap off into the action
		return
	var wish := wish_direction()
	_sprinting = _wish_sprint() and wish.length() > 0.4 and not exhausted
	var top := float(_mount_row.get("speed", 12.0)) * stats.mult(&"mount_speed") * slow
	if _sprinting:
		top += float(_mount_row.get("sprint", 3.5))
		stamina -= max_stamina() / maxf(1.0, float(_mount_row.get("stamina", 7.0))) * delta
		_stamina_wait = 0.25
		if stamina <= 0.0:
			stamina = 0.0
			exhausted = true
		stamina_changed.emit(stamina, max_stamina())
	# A mount turns by walking a curve: slower steering at speed, and it only drives forward.
	var rate := deg_to_rad(float(_mount_row.get("turn", 150.0))) * 1.6 * lerpf(1.0, 0.6, clampf(_ride_speed / maxf(1.0, top), 0.0, 1.0))
	var along := 0.0
	if wish != Vector3.ZERO:
		along = maxf(0.0, wish.normalized().dot(-global_basis.z))
		face(wish, rate * delta)
	var goal := top * wish.length() * lerpf(0.35, 1.0, along)
	var accel := float(_mount_row.get("accel", 12.0))
	_ride_speed = move_toward(_ride_speed, goal, (accel if goal > _ride_speed else accel * 1.8) * delta)
	if input.is_buffered(&"jump") and _coyote > 0.0:
		input.consume(&"jump")
		velocity.y = sqrt(2.0 * GRAVITY * float(_mount_row.get("jump", 1.8)))
		_coyote = 0.0
		_mount_visual.play(&"jump", 1.0, 0.08)
		_mount_visual.stop(0.5)
	var v := -global_basis.z * _ride_speed
	if _mount_row.get("swim", false) and _water_depth() > 0.0:
		velocity.y = maxf(velocity.y, minf(5.0, _water_depth() * 8.0)) # runs on the surface
	if is_on_wall() and get_real_velocity().length() < _ride_speed * 0.4:
		_ride_speed *= 0.9
	_step_over(v, delta)
	move(v, 80.0 if is_on_floor() else 12.0, delta)
	visual.play(&"ride_run" if _ride_speed > 4.0 else &"ride_idle", 1.0, 0.25) if _ride_anim_changed() else null


var _riding_fast := false
func _ride_anim_changed() -> bool:
	var fast := _ride_speed > 4.0
	if fast != _riding_fast:
		_riding_fast = fast
		return true
	return false


# --- death ---

func _on_died(i: DamageInfo) -> void:
	if state == State.RIDING:
		dismount()
	executor.interrupt()
	executor.dismiss_summons()
	_set_guard(false)
	_end_dodge_pass()
	set_lock(null)
	stop_drive()
	hit_stop = 0.0
	input.clear_buffer()
	_enter(State.DEAD)
	_dead_for = 0.0
	visual.stop(0.05, true)
	visual.play(&"death" if _is_front(i) else &"death_2", 1.0, 0.08)
	Game.character.stats_log["deaths"] = int(Game.character.stats_log.get("deaths", 0)) + 1
	Events.camera_shake.emit(0.6, 0.5)
	Sfx.play(&"player_death", global_position)
	Events.player_died.emit()


func _on_waybell(_id: String) -> void:
	refill_flasks()
	combatant.heal(combatant.max_health())
	if Game.world_state.has("vars"):
		Game.world_state.vars["respawn"] = [global_position.x, global_position.y, global_position.z, rotation.y]


## Wakes the player at the last waybell, whole again. Called automatically after RESPAWN_DELAY unless auto_respawn is off.
func respawn() -> void:
	var at := _safe_pos
	var yaw := rotation.y
	var saved: Variant = Game.world_state.get("vars", {}).get("respawn")
	if saved is Array and saved.size() == 4:
		at = Vector3(saved[0], saved[1], saved[2])
		yaw = saved[3]
	elif is_instance_valid(Game.world) and Game.world.has_method(&"spawn_position"):
		at = Game.world.spawn_position()
	if is_instance_valid(Game.world) and Game.world.has_method(&"travel_to"):
		Game.world.travel_to(at)
	teleport(at + Vector3.UP * 0.1)
	velocity = Vector3.ZERO
	impulse = Vector3.ZERO
	rotation.y = yaw
	_safe_pos = at
	_peak_y = at.y
	_airborne = false
	for id: StringName in stats.buffs.keys():
		stats.remove_buff(id)
	combatant.setup(Game.character.level)
	stamina = max_stamina()
	exhausted = false
	resource = 0.0 if float(_resource_row().get("decay", 0.0)) > 0.0 else max_resource()
	resource_changed.emit(resource, max_resource())
	stamina_changed.emit(stamina, max_stamina())
	executor.cooldowns.clear()
	flags.ward = 0.0
	refill_flasks()
	visual.stop(0.01)
	_enter(State.MOVE)
	grant_iframes(2.0)
	time_since_combat = 99.0
	camera.snap(yaw)
	Events.player_respawned.emit()
