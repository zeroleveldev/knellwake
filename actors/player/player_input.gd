class_name PlayerInput
extends RefCounted
## The player's intent. Keyboard, mouse, touch and tests all write here; the player only reads here.
## Actions are the names in Settings.BINDINGS. Example: Game.player.input.press(&"dodge").

signal pressed(action: StringName)
signal released(action: StringName)

const BUFFER := 0.2 ## seconds a press stays valid while the player is busy

var move := Vector2.ZERO ## x right, y forward, length 0..1. Written by touch controls and tests; keyboard uses `keys`.
var keys := Vector2.ZERO
var look_delta := Vector2.ZERO ## radians to turn this frame: x yaw (right positive), y pitch (up positive). Consumed by the camera.
var enabled := true: set = _set_enabled ## false while a screen is open: everything is released and presses are ignored
var _held: Dictionary[StringName, bool] = {}
var _buffer: Dictionary[StringName, float] = {}


func _set_enabled(v: bool) -> void:
	enabled = v
	if not v:
		release_all()


func press(action: StringName) -> void:
	if not enabled:
		return
	_held[action] = true
	_buffer[action] = BUFFER
	pressed.emit(action)


func release(action: StringName) -> void:
	if _held.erase(action):
		released.emit(action)


## Press and release at once; the press stays buffered.
func tap(action: StringName) -> void:
	press(action)
	release(action)


func release_all() -> void:
	for a: StringName in _held.keys():
		release(a)
	_buffer.clear()
	move = Vector2.ZERO
	keys = Vector2.ZERO
	look_delta = Vector2.ZERO


func is_held(action: StringName) -> bool:
	return _held.has(action)


func direction() -> Vector2:
	if not enabled:
		return Vector2.ZERO
	return (move if move.length_squared() > 0.0025 else keys).limit_length(1.0)


func is_buffered(action: StringName) -> bool:
	return _buffer.has(action)


## True once per press, up to BUFFER seconds late.
func consume(action: StringName) -> bool:
	return _buffer.erase(action)


## Keeps a buffered press fresh, so one attack can be queued during the recovery of another.
func sustain(action: StringName) -> void:
	if _buffer.has(action):
		_buffer[action] = BUFFER


func clear_buffer() -> void:
	_buffer.clear()


func tick(delta: float) -> void:
	for a: StringName in _buffer.keys():
		_buffer[a] -= delta
		if _buffer[a] <= 0.0:
			_buffer.erase(a)


func take_look() -> Vector2:
	var l := look_delta
	look_delta = Vector2.ZERO
	return l
