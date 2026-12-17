class_name HitQuery
extends RefCounted
## Physics shape queries that return Combatants. Shapes and parameters are reused, so a query allocates only its results.

const WORLD := 1
const PLAYER := 2
const ENEMY := 4
const PROP := 32
const ACTORS := PLAYER | ENEMY
const SOLID := WORLD | PROP

static var _sphere := SphereShape3D.new()
static var _shape_q := PhysicsShapeQueryParameters3D.new()
static var _ray_q := PhysicsRayQueryParameters3D.new()


## Living combatants hostile to `by` whose body overlaps the sphere. `allies` inverts the filter.
static func sphere(by: Combatant, center: Vector3, radius: float, out: Array[Combatant], allies := false) -> void:
	out.clear()
	var space := _space(by)
	if space == null:
		return
	_sphere.radius = maxf(0.05, radius)
	_shape_q.shape = _sphere
	_shape_q.transform = Transform3D(Basis.IDENTITY, center)
	_shape_q.collision_mask = ACTORS | PROP
	for hit: Dictionary in space.intersect_shape(_shape_q, 48):
		var c := Combatant.of(hit.collider)
		if c and not c.dead and (c.team == by.team) == allies and not out.has(c):
			out.append(c)


## A slice of a swing: bodies in reach whose bearing from `forward` lies between two angles (radians, positive = left).
## Body width widens the slice, and slices share their edge, so nothing slips between two frames.
static func arc(by: Combatant, origin: Vector3, forward: Vector3, reach: float, from: float, to: float, out: Array[Combatant], half_height := 1.6) -> void:
	sphere(by, origin, reach + 0.2, out)
	var lo := minf(from, to)
	var hi := maxf(from, to)
	var i := out.size() - 1
	while i >= 0:
		var c := out[i]
		var b := c.body()
		var r := radius_of(b)
		var d := b.global_position - origin
		var vertical := absf(d.y + height_of(b) * 0.5)
		d.y = 0.0
		var dist := d.length()
		var ok := dist - r <= reach and vertical <= half_height + height_of(b) * 0.5
		if ok and dist > r + 0.15:
			var a := forward.signed_angle_to(d, Vector3.UP)
			var pad := asin(clampf(r / dist, 0.0, 1.0))
			ok = a + pad >= lo and a - pad <= hi
		if ok:
			ok = clear(by, origin, center_of(b))
		if not ok:
			out.remove_at(i)
		i -= 1


## Bodies within `half_width` of the segment a-b.
static func segment(by: Combatant, a: Vector3, b: Vector3, half_width: float, out: Array[Combatant], allies := false) -> void:
	sphere(by, (a + b) * 0.5, a.distance_to(b) * 0.5 + half_width + 0.3, out, allies)
	var i := out.size() - 1
	while i >= 0:
		var body := out[i].body()
		var c := body.global_position
		c.y = clampf((a.y + b.y) * 0.5, c.y, c.y + height_of(body))
		if Geometry3D.get_closest_point_to_segment(c, a, b).distance_to(c) > half_width + radius_of(body):
			out.remove_at(i)
		i -= 1


## True when no world geometry stands between two points. Props do not block hits.
static func clear(by: Combatant, a: Vector3, b: Vector3) -> bool:
	return ray(by, a, b, WORLD).is_empty()


static func ray(by: Node, a: Vector3, b: Vector3, mask := SOLID) -> Dictionary:
	var space := _space(by)
	if space == null or a.is_equal_approx(b):
		return {}
	_ray_q.from = a
	_ray_q.to = b
	_ray_q.collision_mask = mask
	return space.intersect_ray(_ray_q)


## Ground height near `p`, searching from `up` above to `down` below. NAN when there is none.
static func ground(by: Node, p: Vector3, up := 1.5, down := 6.0) -> float:
	var hit := ray(by, p + Vector3.UP * up, p + Vector3.DOWN * down, SOLID)
	return hit.position.y if hit else NAN


static func radius_of(b: Node3D) -> float:
	return (b as Actor).radius if b is Actor else 0.4


static func height_of(b: Node3D) -> float:
	return (b as Actor).height if b is Actor else 1.6


static func center_of(b: Node3D) -> Vector3:
	return b.global_position + Vector3.UP * height_of(b) * 0.55


static func _space(by: Node) -> PhysicsDirectSpaceState3D:
	var b := by.get_parent() as Node3D if by is Combatant else by as Node3D
	return b.get_world_3d().direct_space_state if b and b.is_inside_tree() else null
