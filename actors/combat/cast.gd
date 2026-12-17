class_name Cast
extends RefCounted
## One use of an ability or attack: who, where, at what, and the numbers fixed when it was released.
## Everything that deals damage (sweeps, projectiles, zones) goes through hit().

var actor: Actor
var by: Combatant
var spec: Dictionary
var dir := Vector3.FORWARD ## flat aim direction
var aim := Vector3.FORWARD ## full 3D aim direction for projectiles and beams
var origin := Vector3.ZERO
var point := Vector3.ZERO ## ground point aimed at
var target: Combatant
var power := 1.0 ## extra multiplier: charge, riposte, falloff
var area := 1.0
var crit_bonus := 0.0
var always_crit := false
var hit_count := 0
var kills := 0
var refunded := false
var cost_paid := 0.0
var basic := &"" ## light or heavy for basic attacks, empty for abilities
var from_flag := false ## damage caused by a behaviour flag; never triggers further flags
var school := &"melee" ## melee, ranged, spell


static func make(p_actor: Actor, p_spec: Dictionary) -> Cast:
	var c := Cast.new()
	c.actor = p_actor
	c.by = p_actor.combatant
	c.spec = p_spec
	c.school = school_of(p_spec, p_actor)
	c.area = p_actor.stats.mult(&"area")
	return c


## Same rule as data/abilities.gd: the weapon in hand decides unless the spec names its own `scaling`.
static func school_of(s: Dictionary, a: Actor) -> StringName:
	if s.has("scaling"):
		return StringName(s.scaling)
	var w := a.weapon_type()
	if w == &"bow":
		return &"ranged"
	if String(s.get("kind", "melee_arc")) in ["melee_arc", "dash_strike", "leap"]:
		return &"melee"
	return &"melee" if StringName(s.get("damage_type", &"physical")) == &"physical" and w != &"staff" else &"spell"


func alive() -> bool:
	return is_instance_valid(actor) and actor.is_inside_tree()


## Expected damage before crits and mitigation.
func damage(scale := 1.0) -> float:
	var s := actor.stats
	var type := StringName(spec.get("damage_type", &"physical"))
	return s.value(&"weapon_damage") * float(spec.get("power", 1.0)) * power * scale \
		* s.mult(&"damage") * s.mult(StringName(String(school) + "_damage")) * s.mult(StringName(String(type) + "_damage"))


func hit(c: Combatant, from: Vector3, scale := 1.0, opts := {}) -> DamageInfo.Result:
	if not alive() or c == null or c.dead or scale * power * float(spec.get("power", 1.0)) <= 0.0 and not spec.has("status"):
		return DamageInfo.Result.IGNORED
	var s := actor.stats
	var i := DamageInfo.new()
	i.source = actor
	i.type = StringName(spec.get("damage_type", &"physical"))
	i.level = by.level
	i.amount = damage(scale)
	i.crit_chance = 1.0 if always_crit else s.value(&"crit_chance") + crit_bonus + float(spec.get("crit_chance", 0.0))
	i.crit_mult = maxf(1.0, s.value(&"crit_damage") + float(spec.get("crit_damage", 0.0)))
	i.poise = float(spec.get("poise", 12.0)) * s.mult(&"poise_damage") * float(opts.get("poise", 1.0))
	i.knockback = float(spec.get("knockback", 0.0))
	i.origin = from
	i.is_player_owned = by.team == 0
	i.can_block = not spec.get("unblockable", false)
	i.can_parry = not spec.get("unparryable", false) and not opts.get("no_parry", false)
	i.tags = [school, StringName(spec.get("id", &"")), &"flag" if from_flag else basic]
	var st: Variant = spec.get("status")
	if st is Dictionary and st.has("id") and not opts.get("no_status", false):
		i.status = {"id": st.id, "chance": float(st.get("chance", 1.0)) * s.mult(&"status_chance"),
			"duration": float(st.get("duration", 4.0)) * s.mult(&"status_duration"), "potency": float(st.get("potency", 0.2)) * s.mult(&"status_power")}
	var bv: Variant = spec.get("bonus_vs")
	if bv is Dictionary and bv.has("status"):
		i.bonus_vs = bv
	actor.modify_hit(self, c, i)
	var before := c.health
	var result := c.receive(i)
	if result == DamageInfo.Result.IGNORED:
		return result
	var dealt := maxf(0.0, before - c.health)
	if result == DamageInfo.Result.HIT or result == DamageInfo.Result.KILLED:
		hit_count += 1
		_consume(c)
		var heal := float(spec.get("heal_on_hit", 0.0))
		if heal > 0.0: # a share of maximum health per enemy struck, whatever the damage
			actor.heal(by.max_health() * heal * s.mult(&"heal_power"))
		if i.is_crit and not refunded and spec.has("refund_on_crit") and cost_paid > 0.0:
			refunded = true
			actor.gain_resource(cost_paid * clampf(float(spec.refund_on_crit), 0.0, 1.0))
		if result == DamageInfo.Result.KILLED:
			kills += 1
			if spec.get("on_kill_reset", false) and actor.executor:
				actor.executor.reset_cooldown(StringName(spec.get("id", &"")))
	actor.landed_hit(self, c, i, dealt, result)
	return result


## consume_status: an id, an array of ids, or true for the status named in bonus_vs.
func _consume(c: Combatant) -> void:
	var v: Variant = spec.get("consume_status")
	if v == null:
		return
	if v is bool or v is int or v is float:
		if v and spec.get("bonus_vs") is Dictionary:
			c.remove_status(StringName(spec.bonus_vs.get("status", "")))
	elif v is Array:
		for id: Variant in v:
			c.remove_status(StringName(id))
	elif String(v) != "":
		c.remove_status(StringName(v))
