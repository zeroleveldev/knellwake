class_name PlayerCamera
extends Node3D
## Third-person camera. Runs in _process on interpolated positions, keeps its own collision, and frames the lock target.

const LOOK_HEIGHT := 1.45
const PITCH_MIN := -1.15
const PITCH_MAX := 0.95
const FOLLOW := 16.0 ## higher = tighter
const FOLLOW_Y := 9.0
const LOCK_TURN := 6.5
const SHAKE_MAX := 0.28 ## metres at full trauma
const PROBE := 0.24

var player: Player
var yaw := 0.0
var pitch := -0.22
var camera := Camera3D.new()
var aim := 0.0 ## 0..1, set while drawing a bow
var distance_scale := 1.0 ## mounted riding pulls the camera back
var _pivot := Vector3.ZERO
var _dist := 4.0
var _trauma := 0.0
var _trauma_decay := 1.0
var _kick := 0.0
var _fov_extra := 0.0
var _t := 0.0
var _aim_now := 0.0
var _probe_shape := SphereShape3D.new()
var _probe := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.near = 0.08
	camera.far = 900.0
	add_child(camera)
	camera.current = true
	_probe_shape.radius = PROBE
	_probe.shape = _probe_shape
	_probe.collision_mask = HitQuery.WORLD
	Events.camera_shake.connect(shake)


func snap(new_yaw := NAN) -> void:
	if not is_nan(new_yaw):
		yaw = new_yaw
	_pivot = player.global_position + Vector3.UP * LOOK_HEIGHT * player.height / 1.8
	_dist = float(Settings.get_value(&"camera_distance"))


## strength 0..1. Adds up, capped, and dies away over `seconds`.
func shake(strength: float, seconds := 0.2) -> void:
	_trauma = minf(1.0, _trauma + strength)
	_trauma_decay = 1.0 / maxf(0.08, seconds * 1.6)


## Widens the view for a moment: dashes, sprint attacks.
func kick(degrees: float) -> void:
	_kick = maxf(_kick, degrees)


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func view_direction() -> Vector3:
	return -camera.global_basis.z


func _process(delta: float) -> void:
	if player == null:
		return
	_t += delta
	var look := player.input.take_look()
	var lock := player.lock_target
	if lock:
		_frame_target(lock.body(), look, delta)
	else:
		yaw = wrapf(yaw - look.x, -PI, PI)
		pitch = clampf(pitch + look.y, PITCH_MIN, PITCH_MAX)
		# On touch screens the view drifts behind the runner while the thumb is off the camera.
		if Settings.is_touch() and look == Vector2.ZERO and player.input.direction().length() > 0.5:
			yaw -= player.input.direction().x * delta * 0.9
	_aim_now = lerpf(_aim_now, aim, 1.0 - exp(-10.0 * delta))

	var body := player.get_global_transform_interpolated().origin
	var want := body + Vector3.UP * (LOOK_HEIGHT * player.height / 1.8 + player.ride_height)
	if _pivot.distance_squared_to(want) > 64.0:
		_pivot = want
	var k := 1.0 - exp(-FOLLOW * delta)
	_pivot.x = lerpf(_pivot.x, want.x, k)
	_pivot.z = lerpf(_pivot.z, want.z, k)
	_pivot.y = lerpf(_pivot.y, want.y, 1.0 - exp(-FOLLOW_Y * delta))

	var basis_ := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var shoulder := basis_.x * lerpf(0.32, 0.62, _aim_now) + Vector3.UP * 0.12
	var goal := float(Settings.get_value(&"camera_distance")) * distance_scale * lerpf(1.0, 0.55, _aim_now)
	if lock:
		goal *= 1.08
	var start := _pivot
	var off := shoulder + basis_.z * goal
	var free := _clear_fraction(start, off)
	var d := goal * free
	# Snap in so walls never hide the player, ease out.
	_dist = d if d < _dist else lerpf(_dist, d, 1.0 - exp(-5.0 * delta))
	var f := _dist / goal
	var pos := start + off * f

	_trauma = maxf(0.0, _trauma - _trauma_decay * delta)
	var s := _trauma * _trauma * float(Settings.get_value(&"camera_shake"))
	var jolt := Vector3(sin(_t * 71.0) + sin(_t * 43.0 + 1.3), sin(_t * 59.0 + 2.1) + sin(_t * 37.0), 0.0) * 0.5 * s * SHAKE_MAX
	global_transform = Transform3D(basis_, pos)
	camera.position = jolt
	camera.rotation.z = sin(_t * 47.0) * s * 0.035
	_kick = move_toward(_kick, 0.0, delta * 28.0)
	var sprinting := 5.0 if player.is_sprinting() else 0.0
	_fov_extra = lerpf(_fov_extra, sprinting + _kick, 1.0 - exp(-9.0 * delta))
	camera.fov = float(Settings.get_value(&"fov")) * lerpf(1.0, 0.72, _aim_now) + _fov_extra
	player.visual.visible = _dist > 0.75


func _frame_target(b: Node3D, look: Vector2, delta: float) -> void:
	var to := b.global_position + Vector3.UP * HitQuery.height_of(b) * 0.6 - _pivot
	var flat := Vector2(to.x, to.z).length()
	var want_yaw := atan2(-to.x, -to.z)
	var want_pitch := clampf(atan2(to.y, maxf(1.0, flat)) - lerpf(0.34, 0.14, clampf(flat / 12.0, 0.0, 1.0)), -0.9, 0.4)
	# Ease off when the target is almost on top of the player, or the view would spin.
	var k := (1.0 - exp(-LOCK_TURN * delta)) * clampf(flat / 2.5, 0.15, 1.0)
	yaw = lerp_angle(yaw, want_yaw, k)
	pitch = lerpf(pitch, want_pitch, k * 0.7)
	player.lock_flick(look)


func _clear_fraction(from: Vector3, off: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	_probe.transform = Transform3D(Basis.IDENTITY, from)
	_probe.motion = off
	var r := space.cast_motion(_probe)
	return maxf(0.08, r[0]) if r.size() > 0 else 1.0


## What the crosshair points at: an actor or the world, up to `reach` metres away.
func aim_point(reach: float) -> Vector3:
	var from := camera.global_position
	var dir := view_direction()
	var start := from + dir * maxf(0.5, _dist * 0.9) # never hit something between the camera and the player
	var hit := HitQuery.ray(player, start, from + dir * reach, HitQuery.WORLD | HitQuery.PROP | HitQuery.ENEMY)
	return hit.position if hit else from + dir * reach
