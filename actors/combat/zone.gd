class_name Zone
extends RefCounted
## A timed area: delayed blast, lingering field, trap, or an expanding ring. Ticked by CombatDirector.

enum Kind { BLAST, FIELD, TRAP, WAVE }

var kind := Kind.BLAST
var cast: Cast
var pos := Vector3.ZERO
var radius := 2.0
var delay := 0.0
var duration := 0.0
var tick := 0.5
var scale_power := 1.0
var t := 0.0
var next_tick := 0.0
var marker: Telegraph
var node: Node3D ## trap model
var hits: Array[Combatant] = []
var no_status := false


## Returns false when finished.
func step(delta: float, dir: CombatDirector) -> bool:
	if not cast.alive():
		return _end()
	t += delta
	if t < delay:
		return true
	match kind:
		Kind.BLAST:
			dir.blast(cast, pos, radius, scale_power)
			dir.fx.burst(&"nova", StringName(cast.spec.get("damage_type", &"physical")), pos, radius)
			dir.leave_ground(cast, pos)
			return false
		Kind.FIELD:
			while t - delay >= next_tick and next_tick < duration - 0.001:
				next_tick += tick
				dir.blast(cast, pos, radius, scale_power, null, {"no_parry": true, "poise": 0.25, "field": true})
			if t >= delay + duration:
				return _end()
		Kind.TRAP:
			if t >= delay + duration:
				return _end()
			if dir.nearest_hostile(cast.by, pos, minf(radius, 1.8)):
				dir.blast(cast, pos, radius, scale_power, null, {"no_parry": true})
				dir.fx.burst(&"trap", StringName(cast.spec.get("damage_type", &"physical")), pos, radius)
				dir.leave_ground(cast, pos)
				return _end()
		Kind.WAVE:
			var f := clampf((t - delay) / duration, 0.0, 1.0)
			var front := radius * f
			HitQuery.sphere(cast.by, pos, front + 0.5, dir.scratch)
			for c: Combatant in dir.scratch.duplicate():
				var d := c.body().global_position - pos
				var flat := Vector2(d.x, d.z).length()
				# jumping clears the ring
				if c not in hits and absf(flat - front) < 0.5 + HitQuery.radius_of(c.body()) and d.y < 0.75:
					hits.append(c)
					cast.hit(c, pos, scale_power, {"no_parry": true})
			if f >= 1.0:
				dir.leave_ground(cast, pos)
				return _end()
	return true


func _end() -> bool:
	if marker:
		marker.cancel()
		marker = null
	if is_instance_valid(node):
		node.queue_free()
	return false
