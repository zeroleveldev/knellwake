class_name ActorStats
extends StatBlock
## A StatBlock with timed buffs layered over an optional parent block (the character sheet).
## The parent is never modified, so CharacterData.recalculate() and buffs cannot fight each other.

var parent: StatBlock: set = _set_parent
var buffs: Dictionary[StringName, Dictionary] = {} ## id -> {mods, flags, time, duration, stacks, max_stacks, icon}; time INF = permanent
var _cache: Dictionary[StringName, float] = {}
var _mult_cache: Dictionary[StringName, float] = {}
var _flag_cache: Dictionary[StringName, float] = {}


func _set_parent(p: StatBlock) -> void:
	parent = p
	invalidate()


func invalidate() -> void:
	_cache.clear()
	_mult_cache.clear()


func set_base(stat: StringName, v: float) -> void:
	base[stat] = v
	invalidate()


func add_base(stat: StringName, v: float) -> void:
	base[stat] = base.get(stat, 0.0) + v
	invalidate()


func add(stat: StringName, op: String, v: float) -> void:
	super(stat, op, v)
	invalidate()


func value(stat: StringName) -> float:
	var cached: float = _cache.get(stat, NAN)
	if not is_nan(cached):
		return cached
	var v := scale_from(stat, 0.0)
	_cache[stat] = v
	return v


func mult(stat: StringName) -> float:
	var cached: float = _mult_cache.get(stat, NAN)
	if not is_nan(cached):
		return cached
	var f: float = 1.0 + _flat.get(stat, 0.0) + base.get(stat, 0.0) + _inc.get(stat, 0.0)
	var m: float = _more.get(stat, 1.0)
	if parent:
		f += parent._flat.get(stat, 0.0) + parent.base.get(stat, 0.0) + parent._inc.get(stat, 0.0)
		m *= parent._more.get(stat, 1.0)
	var v := maxf(0.0, f) * m
	_mult_cache[stat] = v
	return v


## value() with an extra base amount that lives outside the block, such as a class's resource regeneration.
func scale_from(stat: StringName, extra_base: float) -> float:
	var v: float = extra_base + base.get(stat, 0.0) + _flat.get(stat, 0.0)
	var i: float = 1.0 + _inc.get(stat, 0.0)
	var m: float = _more.get(stat, 1.0)
	if parent:
		v += parent.base.get(stat, 0.0) + parent._flat.get(stat, 0.0)
		i += parent._inc.get(stat, 0.0)
		m *= parent._more.get(stat, 1.0)
	return v * maxf(0.0, i) * m


# --- buffs ---

func add_buff(id: StringName, mods: Array, duration := INF, flags := {}, max_stacks := 1, icon := "") -> void:
	var b: Dictionary = buffs.get(id, {})
	if b.is_empty():
		buffs[id] = {"mods": mods, "flags": flags, "time": duration, "duration": duration, "stacks": 1, "max_stacks": max_stacks, "icon": icon}
	else:
		b.mods = mods
		b.flags = flags
		b.time = maxf(b.time, duration)
		b.duration = maxf(duration, b.time)
		b.stacks = mini(int(b.stacks) + 1, max_stacks)
	_rebuild()


func remove_buff(id: StringName) -> bool:
	if not buffs.erase(id):
		return false
	_rebuild()
	return true


func flag(id: StringName) -> float:
	return _flag_cache.get(id, 0.0)


func tick(delta: float) -> void:
	if buffs.is_empty():
		return
	var ended := false
	for id: StringName in buffs:
		buffs[id].time -= delta
		ended = ended or buffs[id].time <= 0.0
	if ended:
		for id: StringName in buffs.keys():
			if buffs[id].time <= 0.0:
				buffs.erase(id)
		_rebuild()


func _rebuild() -> void:
	clear_mods()
	_flag_cache.clear()
	for b: Dictionary in buffs.values():
		for m: Dictionary in b.mods:
			super.add(StringName(m.stat), String(m.op), float(m.value) * int(b.stacks))
		for f: Variant in b.flags:
			_flag_cache[StringName(f)] = _flag_cache.get(StringName(f), 0.0) + float(b.flags[f]) * int(b.stacks)
	invalidate()
