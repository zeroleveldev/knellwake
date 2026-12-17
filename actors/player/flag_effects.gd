class_name FlagEffects
extends RefCounted
## Implements every behaviour flag listed in data/flags.gd for the player. Reads flags only, never talent ids.
## Damage caused by a flag is cast with from_flag = true and never triggers another flag.

const FALLBACK_ELEMENT := {&"vanguard": &"physical", &"duskblade": &"poison", &"emberwright": &"fire", &"oathkeeper": &"radiant",
	&"strider": &"physical", &"stormcaller": &"storm", &"spellreaver": &"hollow"}

var p: Player
var ward := 0.0
var _ward_idle := 0.0
var _cheat_cd := 0.0
var _nova_cd := 0.0
var _crit_window := 0.0
var _counter_window := 0.0
var _empower_window := 0.0
var _spent := 0.0
var _resting := false


func element() -> StringName:
	return FALLBACK_ELEMENT.get(Game.character.cls, &"physical")


func tick(delta: float) -> void:
	_cheat_cd -= delta
	_nova_cd -= delta
	_crit_window -= delta
	_counter_window -= delta
	_empower_window -= delta
	if ward > 0.0:
		_ward_idle += delta
		if _ward_idle > 10.0:
			ward = 0.0
	var rest := p.flag(&"rest_regen")
	var resting := rest > 0.0 and p.time_since_combat > 5.0
	if resting != _resting:
		_resting = resting
		if resting:
			p.stats.add_buff(&"_rest", [{"stat": &"health_regen", "op": "more", "value": rest}])
		else:
			p.stats.remove_buff(&"_rest")
	var immune := p.flag(&"bleed_immune") > 0.0
	if immune != p.combatant.immune.get(&"bleed", false):
		p.combatant.immune[&"bleed"] = immune


## A free strike made by a flag. `power` multiplies weapon damage.
func strike(power: float, type: StringName, extra := {}) -> Cast:
	var spec := {"id": &"", "kind": "nova", "power": power, "damage_type": type, "poise": 6.0}
	spec.merge(extra, true)
	var c := Cast.make(p, spec)
	c.from_flag = true
	c.dir = -p.global_basis.z
	c.aim = c.dir
	return c


func _burst(power: float, type: StringName, at: Vector3, radius: float) -> void:
	var c := strike(power, type)
	var d := CombatDirector.instance()
	d.blast(c, at, radius * c.area)
	d.fx.burst(&"nova", type, at, radius * c.area)


# --- dealing damage ---

func modify(c: Cast, t: Combatant, i: DamageInfo) -> void:
	if c.from_flag:
		return
	var more := 1.0
	var b := t.body()
	var dist := p.flat_distance(b)
	if p.combatant.health < p.combatant.max_health() * 0.5:
		more *= 1.0 + p.flag(&"low_health_damage")
	if _counter_window > 0.0 and p.flag(&"guard_counter") > 0.0:
		more *= 1.0 + p.flag(&"guard_counter")
		_counter_window = 0.0
	if _crit_window > 0.0:
		more *= 1.0 + p.flag(&"evade_crit")
		i.crit_chance = 1.0
		_crit_window = 0.0
	if p.flag(&"backstab") > 0.0 and p.is_behind(b):
		more *= 1.0 + p.flag(&"backstab")
	if p.flag(&"distance_damage") > 0.0:
		more *= 1.0 + p.flag(&"distance_damage") * clampf((dist - 6.0) / 14.0, 0.0, 1.0)
	if t.health < t.max_health() * 0.3:
		more *= 1.0 + p.flag(&"execute")
	if t.has_status(&"stun") or t.has_status(&"freeze") or b is Actor and (b as Actor).reeling:
		more *= 1.0 + p.flag(&"stagger_damage")
	if not t.statuses.is_empty():
		more *= 1.0 + p.flag(&"status_damage") * mini(4, t.statuses.size())
	if p.flag(&"resource_damage") > 0.0:
		more *= 1.0 + p.flag(&"resource_damage") * p.resource / maxf(1.0, p.max_resource())
	if c.basic != &"" and _empower_window > 0.0 and p.flag(&"spend_empower") > 0.0:
		more *= 1.0 + p.flag(&"spend_empower")
		_empower_window = -1.0
	i.amount *= more


func landed(c: Cast, t: Combatant, i: DamageInfo, dealt: float, result: DamageInfo.Result) -> void:
	if c.from_flag or result == DamageInfo.Result.EVADED or result == DamageInfo.Result.PARRIED or result == DamageInfo.Result.BLOCKED:
		return
	var sc := p.stats.mult(&"status_chance")
	var sp := p.stats.mult(&"status_power")
	var sd := p.stats.mult(&"status_duration")
	if c.basic != &"":
		if c.hit_count == 1 and p.flag(&"basic_cooldown") > 0.0:
			for id: StringName in p.executor.cooldowns:
				p.executor.reduce_cooldown(id, p.flag(&"basic_cooldown"))
		if randf() < p.flag(&"basic_burn") * sc:
			t.apply_status(&"burn", 4.0 * sd, dealt * 0.15 * sp, p)
		if randf() < p.flag(&"basic_chill") * sc:
			t.apply_status(&"chill", 4.0 * sd, 0.0, p)
		if randf() < p.flag(&"basic_shock") * sc:
			t.apply_status(&"shock", 4.0 * sd, 0.0, p)
		if randf() < p.flag(&"basic_poison") * sc:
			t.apply_status(&"poison", 6.0 * sd, dealt * 0.08 * sp, p)
	if i.is_crit and p.flag(&"crit_bleed") > 0.0:
		t.apply_status(&"bleed", 5.0 * sd, strike(1.0, &"physical").damage() * p.flag(&"crit_bleed") * sp, p) # does not grow with the hit
	if i.is_crit and t.body() is Enemy and (t.body() as Enemy).tier != "normal":
		_frenzy()
	var at := HitQuery.center_of(t.body())
	if p.flag(&"shock_chain") > 0.0 and t.has_status(&"shock") and dealt > 0.0:
		var d := CombatDirector.instance()
		var other := d.nearest_hostile(p.combatant, at, 7.0, [t])
		var hit := other if other else t
		var arc := strike(0.0, &"storm")
		arc.spec["power"] = p.flag(&"shock_chain") * dealt / maxf(0.01, _unit(&"storm")) * (1.0 if other else 0.5)
		d.fx.line(&"chain", &"storm", at, HitQuery.center_of(hit.body()), 0.08)
		arc.hit(hit, at, 1.0, {"no_parry": true})
	if p.flag(&"freeze_shatter") > 0.0 and t.has_status(&"freeze"):
		t.remove_status(&"freeze")
		_burst(p.flag(&"freeze_shatter"), &"frost", t.body().global_position, 4.0)


## Damage of a power 1.0 flag strike of this type, to convert an absolute amount into a power.
func _unit(type: StringName) -> float:
	return strike(1.0, type).damage()


func killed(t: Combatant, i: DamageInfo) -> void:
	_frenzy()
	if &"flag" in i.tags:
		return
	var at := t.body().global_position
	var spread := p.flag(&"status_spread")
	if spread > 0.0 and not t.statuses.is_empty():
		var near: Array[Combatant] = []
		HitQuery.sphere(p.combatant, at + Vector3.UP * 0.5, spread, near)
		for n in near:
			for id: StringName in t.statuses:
				var s := t.statuses[id]
				for k in int(s.stacks):
					n.apply_status(id, s.time, s.potency, p)
	if p.flag(&"kill_explode") > 0.0:
		_burst(p.flag(&"kill_explode"), element(), at, 4.0)


func _frenzy() -> void:
	var v := p.flag(&"kill_frenzy")
	if v > 0.0:
		p.stats.add_buff(&"kill_frenzy", [{"stat": &"attack_speed", "op": "inc", "value": v}, {"stat": &"cast_speed", "op": "inc", "value": v}], 6.0, {}, 5, "kill_frenzy")


# --- taking damage ---

## Combatant.damage_filter: last word on incoming damage.
func filter(i: DamageInfo, amount: float) -> float:
	var share := clampf(p.flag(&"resource_shield"), 0.0, 0.8)
	if share > 0.0 and p.resource > 0.0:
		var per_point := p.combatant.max_health() * 0.01
		var taken := minf(amount * share, p.resource * per_point)
		p.spend(taken / per_point, false)
		amount -= taken
	if ward > 0.0:
		var taken := minf(ward, amount)
		ward -= taken
		amount -= taken
	if amount >= p.combatant.health and p.flag(&"cheat_death") > 0.0 and _cheat_cd <= 0.0:
		_cheat_cd = 120.0
		var left := maxf(1.0, p.combatant.max_health() * p.flag(&"cheat_death"))
		amount = p.combatant.health - left
		if amount < 0.0: # below the threshold already: lift to it
			p.combatant.health = left
			amount = 0.0
		p.grant_iframes(1.5)
		CombatDirector.instance().fx.burst(&"cheat_death", &"hollow", p.global_position, 3.0)
	return amount


func hurt(i: DamageInfo, amount: float) -> void:
	if p.flag(&"hurt_nova") > 0.0 and _nova_cd <= 0.0 and amount > 0.0 and not i.is_dot:
		_nova_cd = 0.8
		_burst(p.flag(&"hurt_nova"), element(), p.global_position, 4.0)


func guarded(i: DamageInfo, parried: bool) -> void:
	_counter_window = 2.0
	if p.flag(&"block_reflect") > 0.0 and is_instance_valid(i.source) and p.flat_distance(i.source) <= 5.0:
		strike(p.flag(&"block_reflect"), &"physical").hit(Combatant.of(i.source), p.global_position, 1.0, {"no_parry": true})
	if parried and p.flag(&"parry_burst") > 0.0:
		_burst(p.flag(&"parry_burst"), element(), p.global_position, 4.0)


func evaded() -> void:
	if p.flag(&"evade_crit") > 0.0:
		_crit_window = 3.0
	if p.flag(&"evade_cooldown") > 0.0:
		for id: StringName in p.executor.cooldowns:
			p.executor.reduce_cooldown(id, p.flag(&"evade_cooldown"))


func overheal(amount: float) -> void:
	var cap := p.flag(&"overheal_ward") * p.combatant.max_health()
	if cap > 0.0 and amount > 0.0:
		ward = minf(cap, ward + amount)
		_ward_idle = 0.0


# --- acting ---

func swung(c: Cast) -> void:
	if c.basic == &"light" and p.flag(&"light_projectile") > 0.0:
		var b := strike(p.flag(&"light_projectile"), element(), {"kind": "projectile", "pierce": 99, "range": 12.0, "width": 0.8, "arrow": false})
		CombatDirector.instance().fire(b, p.muzzle(), c.dir * 24.0)
	if c.basic == &"heavy" and p.flag(&"heavy_shockwave") > 0.0:
		var w := strike(p.flag(&"heavy_shockwave"), element(), {"kind": "projectile", "pierce": 99, "range": 9.0, "width": 2.0, "arrow": false})
		CombatDirector.instance().fire(w, p.global_position + Vector3.UP * 0.7 + c.dir * 0.6, c.dir * 18.0)


func spent(cost: float) -> void:
	if cost <= 0.0:
		return
	_spent += cost
	if p.flag(&"spend_heal") > 0.0:
		var n := floorf(_spent / 10.0)
		_spent -= n * 10.0
		if n > 0.0:
			p.heal(p.combatant.max_health() * p.flag(&"spend_heal") * n)
	else:
		_spent = 0.0


func ability_used(a: Dictionary, cost: float, cast: Cast) -> void:
	if cost > 0.0:
		_empower_window = 4.0
		var v := p.flag(&"companion_strike")
		if v > 0.0:
			for s: Variant in p.executor.summons:
				if not is_instance_valid(s) or s.combatant.dead:
					continue
				var body := s as Actor
				var foe := CombatDirector.instance().nearest_hostile(p.combatant, body.global_position, 14.0)
				if foe:
					CombatDirector.instance().fx.line(&"companion_strike", element(), HitQuery.center_of(body), HitQuery.center_of(foe.body()), 0.1)
					strike(v, element()).hit(foe, body.global_position, 1.0, {"no_parry": true})
	var echo := p.flag(&"ability_echo")
	if echo > 0.0 and float(a.get("power", 0.0)) > 0.0 and randf() < echo:
		var again := Cast.make(p, a)
		again.power = cast.power * 0.5
		again.target = cast.target
		p.executor.echo(again, 0.4)


func companion_hit() -> void:
	if p.flag(&"companion_heal") > 0.0:
		p.heal(p.combatant.max_health() * p.flag(&"companion_heal"))


func companion_ended(at: Vector3) -> void:
	if p.flag(&"companion_burst") > 0.0:
		_burst(p.flag(&"companion_burst"), element(), at, 5.0)
