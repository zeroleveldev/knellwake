class_name Projectile
extends RefCounted
## A bolt or arrow in flight. Moved by CombatDirector; its mesh node is pooled there.

var node: MeshInstance3D
var cast: Cast
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var gravity := 0.0
var radius := 0.22
var life := 3.0
var pierce := 0
var bounces := 0
var homing := 0.0 ## radians per second
var explode := 0.0
var scale_power := 1.0
var target: Combatant
var hits: Array[Combatant] = []
var active := false


## Returns false when finished.
func step(delta: float, dir: CombatDirector) -> bool:
	life -= delta
	if life <= 0.0 or not cast.alive():
		return false
	if homing > 0.0:
		if target == null or not is_instance_valid(target) or target.dead:
			target = dir.nearest_hostile(cast.by, pos, 9.0, hits)
		if target:
			var want := (HitQuery.center_of(target.body()) - pos).normalized()
			var now := vel.normalized()
			var ang := now.angle_to(want)
			if ang > 0.001 and ang < PI - 0.01:
				vel = now.slerp(want, minf(1.0, homing * delta / ang)) * vel.length()
	vel.y -= gravity * delta
	var step_v := vel * delta
	var steps := maxi(1, ceili(step_v.length() / (radius * 2.0 + 0.3)))
	for i in steps:
		var next := pos + step_v / steps
		HitQuery.sphere(cast.by, next, radius, dir.scratch)
		# copy: hit() may trigger other queries that reuse the scratch array
		for c: Combatant in dir.scratch.duplicate() if not dir.scratch.is_empty() else dir.scratch:
			if c in hits:
				continue
			hits.append(c)
			pos = next
			if not _strike(c, dir):
				return false
		var wall := HitQuery.ray(cast.by, pos, next, HitQuery.SOLID)
		if wall:
			pos = wall.position + wall.normal * 0.05
			_land(dir, null)
			return false
		pos = next
	return true


func _strike(c: Combatant, dir: CombatDirector) -> bool:
	var from := pos - vel.normalized() * 1.5
	if explode > 0.0 and pierce <= 0:
		_land(dir, c)
		return false
	var r := cast.hit(c, from, scale_power, {"projectile": true})
	dir.fx.impact(StringName(cast.spec.get("damage_type", &"physical")), pos, vel.normalized(), 1.0)
	if r == DamageInfo.Result.EVADED:
		return true
	if r == DamageInfo.Result.PARRIED:
		_reflect(c)
		return false
	if bounces > 0:
		var n := dir.nearest_hostile(cast.by, pos, 9.0, hits)
		if n:
			bounces -= 1
			vel = (HitQuery.center_of(n.body()) - pos).normalized() * vel.length()
			gravity = 0.0
			return true
	if pierce > 0:
		pierce -= 1
		return true
	_land(dir, c)
	return false


func _land(dir: CombatDirector, direct: Combatant) -> void:
	var type := StringName(cast.spec.get("damage_type", &"physical"))
	if explode > 0.0:
		dir.blast(cast, pos, explode, scale_power, direct)
		dir.fx.burst(&"explosion", type, pos, explode)
	elif direct == null:
		dir.fx.impact(type, pos, -vel.normalized(), 0.0, false)
	dir.leave_ground(cast, pos)


## A parried missile flies back, owned by whoever parried it.
func _reflect(c: Combatant) -> void:
	var b := c.body() as Actor
	if b == null or not cast.alive():
		return
	var back := Cast.make(b, cast.spec)
	back.power = cast.power * cast.damage() / maxf(0.01, back.damage()) * 1.5
	var t := HitQuery.center_of(cast.actor)
	CombatDirector.instance().fire(back, pos, (t - pos).normalized() * vel.length(), {"target": cast.by})
