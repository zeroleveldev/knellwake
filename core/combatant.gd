class_name Combatant
extends Node
## Health, poise, statuses and the whole damage pipeline. Child of a CharacterBody3D.

signal hurt(info: DamageInfo, amount: float)
signal blocked(info: DamageInfo)
signal parried(info: DamageInfo)
signal evaded(info: DamageInfo)
signal staggered(info: DamageInfo)
signal health_changed(current: float, maximum: float)
signal status_added(id: StringName)
signal status_removed(id: StringName)
signal died(info: DamageInfo)

const STATUS_IDS: Array[StringName] = [&"burn", &"chill", &"freeze", &"shock", &"poison", &"bleed", &"sunder", &"stun", &"mark"]
const DOT_TYPES := {&"burn": &"fire", &"poison": &"poison", &"bleed": &"physical"}
const MAX_STACKS := {&"poison": 8, &"bleed": 5, &"chill": 5}
const DOT_TICK := 0.5
const MAX_RESIST := 0.75

@export var team := 1 ## 0 player side, 1 hostile. Other values are factions hostile to everyone else.
var level := 1
var stats := StatBlock.new()
var health := 1.0
var poise := 1.0
var dead := false
var invulnerable := false ## dodge iframes
var blocking := false
var parry_window := false
var super_armor := false
var immune: Dictionary[StringName, bool] = {}
var statuses: Dictionary[StringName, Dictionary] = {} ## id -> {time, stacks, potency, source}
var stamina_for_block: Callable ## (cost) -> bool; false means guard break
var damage_filter: Callable ## (info, amount) -> amount; last word for flags and shields

var _dot_accum := 0.0
var _poise_delay := 0.0


func body() -> Node3D:
	return get_parent() as Node3D


static func of(node: Node) -> Combatant:
	return node.get_node_or_null(^"Combatant") as Combatant if is_instance_valid(node) else null


func setup(p_level: int) -> void:
	level = p_level
	health = max_health()
	poise = max_poise()
	dead = false
	statuses.clear()
	health_changed.emit(health, max_health())


func max_health() -> float:
	return maxf(1.0, stats.value(&"max_health"))


func max_poise() -> float:
	return maxf(1.0, stats.value(&"poise"))


func is_hostile_to(other: Combatant) -> bool:
	return other != null and other.team != team


func heal(amount: float) -> void:
	if dead or amount <= 0.0:
		return
	health = minf(max_health(), health + amount)
	health_changed.emit(health, max_health())


func has_status(id: StringName) -> bool:
	return statuses.has(id)


## Movement and action speed multiplier from statuses.
func speed_factor() -> float:
	if has_status(&"freeze") or has_status(&"stun"):
		return 0.0
	if has_status(&"chill"):
		return 1.0 - 0.1 * statuses[&"chill"].stacks
	return 1.0


func can_act() -> bool:
	return not dead and speed_factor() > 0.0


func apply_status(id: StringName, duration: float, potency := 0.0, source: Node3D = null) -> void:
	if dead or immune.get(id, false) or not STATUS_IDS.has(id):
		return
	var fresh := not statuses.has(id)
	if fresh:
		statuses[id] = {"time": duration, "stacks": 1, "potency": potency, "source": source}
	else:
		var s := statuses[id]
		s.time = maxf(s.time, duration)
		s.stacks = mini(s.stacks + 1, MAX_STACKS.get(id, 1))
		s.potency = maxf(s.potency, potency)
		s.source = source
	if id == &"chill" and statuses[id].stacks >= 5 and not immune.get(&"freeze", false):
		remove_status(&"chill")
		apply_status(&"freeze", 1.6, 0.0, source)
		return
	if fresh:
		status_added.emit(id)


func remove_status(id: StringName) -> void:
	if statuses.erase(id):
		status_removed.emit(id)


static func armor_reduction(armor: float, attacker_level: int) -> float:
	return clampf(armor / (armor + 60.0 + 22.0 * attacker_level), 0.0, 0.8)


func receive(info: DamageInfo) -> DamageInfo.Result:
	if dead:
		return DamageInfo.Result.IGNORED
	if invulnerable and info.can_evade and not info.is_dot:
		evaded.emit(info)
		return _finish(info, 0.0, DamageInfo.Result.EVADED)

	var amount := info.amount
	if not info.is_dot:
		if parry_window and info.can_parry and _is_facing(info):
			parried.emit(info)
			return _finish(info, 0.0, DamageInfo.Result.PARRIED)
		if not info.bonus_vs.is_empty() and has_status(StringName(info.bonus_vs.get("status", ""))):
			amount *= 1.0 + float(info.bonus_vs.get("more", 0.0))
		var crit := info.crit_chance + (0.1 if has_status(&"mark") else 0.0)
		info.is_crit = randf() < crit
		if info.is_crit:
			amount *= info.crit_mult
		if has_status(&"shock"):
			amount *= 1.2

	var resist := clampf(stats.value(StringName(String(info.type) + "_resist")), -1.0, MAX_RESIST)
	if info.type == &"physical" and not info.is_dot:
		var armor := stats.value(&"armor") * (0.6 if has_status(&"sunder") else 1.0)
		amount *= 1.0 - armor_reduction(armor, info.level)
	amount *= 1.0 - resist

	var result := DamageInfo.Result.HIT
	if not info.is_dot and blocking and info.can_block and _is_facing(info):
		var block := clampf(stats.value(&"block_power"), 0.0, 1.0)
		var held: bool = not stamina_for_block.is_valid() or stamina_for_block.call(info.poise)
		amount *= 1.0 - (block if held else block * 0.5)
		if held:
			result = DamageInfo.Result.BLOCKED
			blocked.emit(info)
		else:
			_break_poise(info)
	if damage_filter.is_valid():
		amount = damage_filter.call(info, amount)
	amount = maxf(0.0, amount)

	health -= amount
	health_changed.emit(maxf(0.0, health), max_health())
	if health <= 0.0:
		health = 0.0
		dead = true
		_finish(info, amount, DamageInfo.Result.KILLED)
		died.emit(info)
		return DamageInfo.Result.KILLED

	if result == DamageInfo.Result.HIT and not info.is_dot:
		_roll_status(info, amount)
		poise -= info.poise
		_poise_delay = 3.0
		hurt.emit(info, amount)
		if poise <= 0.0 and not super_armor:
			_break_poise(info)
	return _finish(info, amount, result)


func _finish(info: DamageInfo, amount: float, result: DamageInfo.Result) -> DamageInfo.Result:
	Events.damage_dealt.emit(body(), info, amount, result)
	return result


func _break_poise(info: DamageInfo) -> void:
	poise = max_poise()
	staggered.emit(info)


func _roll_status(info: DamageInfo, dealt: float) -> void:
	if info.status.is_empty() or randf() >= float(info.status.get("chance", 1.0)):
		return
	# Damage-over-time potency is a fraction of the hit, per second.
	var potency := dealt * float(info.status.get("potency", 0.2))
	apply_status(StringName(info.status.id), float(info.status.get("duration", 4.0)), potency, info.source)


func _is_facing(info: DamageInfo) -> bool:
	var b := body()
	var to := info.origin - b.global_position
	to.y = 0.0
	return to.length_squared() < 0.01 or (-b.global_basis.z).dot(to.normalized()) > 0.2


func _physics_process(delta: float) -> void:
	if dead:
		return
	_poise_delay -= delta
	if _poise_delay <= 0.0 and poise < max_poise():
		poise = minf(max_poise(), poise + max_poise() * 0.5 * delta)
	var regen := stats.value(&"health_regen")
	if regen > 0.0 and health < max_health():
		heal(regen * delta)
	if statuses.is_empty():
		_dot_accum = 0.0
		return
	_dot_accum += delta
	var tick := _dot_accum >= DOT_TICK
	if tick:
		_dot_accum -= DOT_TICK
	for id: StringName in statuses.keys():
		if not statuses.has(id):
			continue
		var s := statuses[id]
		if tick and DOT_TYPES.has(id) and s.potency > 0.0:
			_tick_dot(id, s)
			if dead:
				return
		s.time -= delta
		if s.time <= 0.0:
			remove_status(id)


func _tick_dot(id: StringName, s: Dictionary) -> void:
	var info := DamageInfo.new()
	info.source = s.source if is_instance_valid(s.source) else null
	info.is_player_owned = info.source != null and info.source == Game.player
	info.type = DOT_TYPES[id]
	info.amount = s.potency * s.stacks * DOT_TICK
	info.is_dot = true
	info.level = level
	info.tags = [id]
	receive(info)
