class_name Boss
extends Enemy
## Phase framework for bosses. Attack sets per phase come from row.phases [{at, attacks, line}]; entrances, speed-ups and arena
## hazards from BossKits. Emits Events.boss_engaged / boss_disengaged for the boss bar; health is on its Combatant.

signal phase_changed(index: int)

var phase := 0
var awake := false
var defeated := false
var _kit: Dictionary = {}
var _phases: Array = []
var _hazards: Array[Dictionary] = []
var _transition := 0.0
var _pending_phase := -1


func setup(r: Dictionary, p_level: int, options := {}) -> void:
	super(r, p_level, options)
	_kit = BossKits.KITS.get(enemy_id, {})
	_phases = r.get("phases", [{"at": 1.0, "attacks": [], "line": ""}])
	leash = float(_kit.get("leash", 45.0))
	for i in _phases.size():
		for a: Dictionary in _kit_phase(i).get("hazards", []):
			_cd[StringName(a.id)] = 4.0
	_use_phase(0)


func _kit_phase(i: int) -> Dictionary:
	var p: Array = _kit.get("phases", [])
	return p[i] if i < p.size() else {}


## Health fractions where phases begin, for marks on the boss bar.
func phase_marks() -> Array[float]:
	var out: Array[float] = []
	for p: Dictionary in _phases:
		if float(p.at) < 1.0:
			out.append(float(p.at))
	return out


func _use_phase(i: int) -> void:
	phase = i
	var k := _kit_phase(i)
	stats.add_buff(&"phase", [{"stat": &"move_speed", "op": "more", "value": float(k.get("speed", 1.0 + 0.1 * i)) - 1.0}, {"stat": &"attack_speed", "op": "inc", "value": float(k.get("haste", 0.08 * i))}])
	_side_attacks.clear()
	for a: Dictionary in k.get("hazards", []):
		_side_attacks.append(_prepare(a))
		_cd[StringName(a.id)] = randf_range(2.5, 5.0)


func _physics_process(delta: float) -> void:
	if _transition > 0.0 and state != State.DEAD:
		_transition -= delta
		if _transition <= 0.0:
			combatant.invulnerable = false
			if _pending_phase >= 0:
				_pending_phase = -1
				var enter: Variant = _kit_phase(phase).get("enter")
				if enter is Dictionary:
					var c := Cast.make(self, enter)
					aim_cast(c)
					executor.perform(c)
					Events.camera_shake.emit(0.8, 0.6)
			visual.stop(0.25)
			_set_state(State.FIGHT if _target_ok() else State.RETURN)
	super(delta)
	if awake and state != State.DEAD and _transition <= 0.0 and phase + 1 < _phases.size():
		if combatant.health <= combatant.max_health() * float(_phases[phase + 1].at):
			_next_phase()
	if awake and state == State.IDLE:
		_stand_down()


## Only the player leaving the arena ends the fight, never a charge that carried the boss too far.
func _beyond_leash(b: Node3D) -> bool:
	return b.global_position.distance_to(home) > leash


func _keeps_invulnerable() -> bool:
	return _transition > 0.0


func _next_phase() -> void:
	executor.interrupt()
	if drive_time > 0.0:
		stop_drive()
	if _marker:
		_marker.cancel()
		_marker = null
	_use_phase(phase + 1)
	_pending_phase = phase
	_transition = 1.7
	combatant.invulnerable = true
	combatant.poise = combatant.max_poise()
	for id in Combatant.STATUS_IDS:
		combatant.remove_status(id)
	_set_state(State.ALERT, 99.0)
	visual.play(&"boss_roar" if visual.has_anim(&"boss_roar") else &"shout", 0.8, 0.12)
	_say(String(_phases[phase].get("line", "")))
	Sfx.play(&"boss_phase", global_position)
	Events.camera_shake.emit(0.5, 1.2)
	phase_changed.emit(phase)


func _say(line: String) -> void:
	if line != "":
		Events.toast.emit(line, &"lore")


func alert(c: Combatant, _spread := true) -> void:
	if awake or state == State.DEAD or c == null or c.dead:
		return
	awake = true
	_set_target(c)
	_transition = float(_kit.get("intro", 1.6))
	combatant.invulnerable = true
	_set_state(State.ALERT, 99.0)
	visual.play(&"boss_roar" if visual.has_anim(&"boss_roar") else &"shout", 0.7, 0.2)
	_say(String(_phases[0].get("line", "")))
	Sfx.play(&"boss_intro", global_position)
	Events.camera_shake.emit(0.35, 1.0)
	Events.boss_engaged.emit(self, display_name + (", " + title if title != "" else ""))


func _stand_down() -> void:
	awake = false
	_use_phase(0)
	combatant.setup(level)
	executor.dismiss_summons()
	Events.boss_disengaged.emit(self)


func _drop_target() -> void:
	super()
	if awake and state == State.DEAD:
		awake = false


func _choose_attack(dist: float) -> Dictionary:
	var allowed: Array = _phases[phase].get("attacks", [])
	var ready: Array[Dictionary] = []
	var total := 0.0
	for a in _attacks:
		if (allowed.is_empty() or a.id in allowed) and _usable(a, dist):
			# Repeating itself is allowed but unlikely.
			var w := float(a.get("weight", 1.0)) * (0.35 if a == _attack else 1.0)
			ready.append(a)
			total += w
	var pick := randf() * total
	for a in ready:
		pick -= float(a.get("weight", 1.0)) * (0.35 if a == _attack else 1.0)
		if pick <= 0.0:
			return a
	return {}


func _on_died(i: DamageInfo) -> void:
	defeated = true
	awake = false
	executor.dismiss_summons()
	if Game.world_state.has("bosses"):
		Game.world_state.bosses[String(enemy_id)] = true
	super(i)
	Events.hit_stop.emit(0.25)
	Events.camera_shake.emit(0.9, 0.9)
	Events.boss_disengaged.emit(self)
