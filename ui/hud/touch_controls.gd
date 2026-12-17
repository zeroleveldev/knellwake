class_name TouchControls
extends Control
## Floating stick on the left, camera drag on the right, round buttons under the right thumb. Multi-touch, drives PlayerInput.

signal menu_pressed
const STICK := 78.0
## action -> [offset from the bottom-right corner, radius, label]
const BUTTONS := {
	&"light_attack": [Vector2(-92, -92), 52.0, "Strike"], &"heavy_attack": [Vector2(-202, -66), 36.0, "Heavy"], &"dodge": [Vector2(-180, -156), 38.0, "Dodge"],
	&"block": [Vector2(-74, -206), 36.0, "Guard"], &"jump": [Vector2(-282, -52), 30.0, "Jump"], &"flask": [Vector2(-160, -246), 30.0, "Flask"],
	&"lock_on": [Vector2(-44, -292), 28.0, "Lock"], &"mount": [Vector2(-360, -46), 28.0, "Mount"],
	&"ability_1": [Vector2(-272, -132), 31.0, ""], &"ability_2": [Vector2(-252, -212), 31.0, ""], &"ability_3": [Vector2(-232, -292), 31.0, ""],
	&"ability_4": [Vector2(-346, -176), 31.0, ""], &"ability_5": [Vector2(-326, -256), 31.0, ""],
}
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_at := Vector2.ZERO
var _look_id := -1
var _held: Dictionary[int, StringName] = {} ## finger -> action
var _font: Font


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	visibility_changed.connect(_let_go)


func _let_go() -> void:
	_stick_id = -1
	_look_id = -1
	_held.clear()
	if is_instance_valid(Game.player):
		Game.player.input.move = Vector2.ZERO
		Game.player.input.release_all()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_let_go()


func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(Game.player):
		return
	var v := (_stick_at - _stick_origin) / STICK if _stick_id >= 0 else Vector2.ZERO
	Game.player.input.move = Vector2(v.x, -v.y).limit_length(1.0)
	# Pushing the stick well past its rim sprints.
	if v.length() > 1.35 and not Game.player.input.is_held(&"sprint"):
		Game.player.input.press(&"sprint")
	elif v.length() < 1.1 and Game.player.input.is_held(&"sprint"):
		Game.player.input.release(&"sprint")
	queue_redraw()


func _interact_at() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.8)


func _input(event: InputEvent) -> void:
	if not visible or not is_instance_valid(Game.player):
		return
	var input: PlayerInput = Game.player.input
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch(event.index, event.position, input)
		else:
			if event.index == _stick_id:
				_stick_id = -1
			if event.index == _look_id:
				_look_id = -1
			if _held.has(event.index):
				input.release(_held[event.index])
				_held.erase(event.index)
	elif event is InputEventScreenDrag:
		if event.index == _stick_id:
			_stick_at = event.position
		elif event.index == _look_id or _held.get(event.index, &"") in [&"light_attack", &"heavy_attack"]:
			# Dragging from an attack button also turns the camera, which is how bows are aimed.
			var k := 0.0055 * float(Settings.get_value(&"touch_sensitivity"))
			input.look_delta += Vector2(event.relative.x, event.relative.y if Settings.get_value(&"invert_y") else -event.relative.y) * k


func _touch(id: int, at: Vector2, input: PlayerInput) -> void:
	if at.distance_to(Vector2(size.x - 40, 40)) < 36:
		menu_pressed.emit()
		return
	if is_instance_valid(Game.player.interact_target) and at.distance_to(_interact_at()) < 60:
		input.tap(&"interact")
		return
	var best := &""
	var best_d := INF
	for a: StringName in BUTTONS:
		var b: Array = BUTTONS[a]
		var d: float = at.distance_to(size + b[0]) - b[1]
		if d < minf(best_d, 9.0):
			best_d = d
			best = a
	if best != &"":
		_held[id] = best
		input.press(best)
	elif at.x < size.x * 0.42 and _stick_id < 0:
		_stick_id = id
		_stick_origin = at
		_stick_at = at
	elif _look_id < 0:
		_look_id = id


func _draw() -> void:
	if not is_instance_valid(Game.player):
		return
	var rest := Vector2(150, size.y - 140)
	var origin := _stick_origin if _stick_id >= 0 else rest
	draw_circle(origin, STICK, Color(UiStyle.INK, 0.35))
	draw_arc(origin, STICK, 0, TAU, 40, Color(UiStyle.BRASS, 0.6), 2.0, true)
	draw_circle(origin + ((_stick_at - origin).limit_length(STICK) if _stick_id >= 0 else Vector2.ZERO), 30, Color(UiStyle.BONE, 0.45))
	for a: StringName in BUTTONS:
		var b: Array = BUTTONS[a]
		var at: Vector2 = size + b[0]
		var text: String = b[2]
		var dim := false
		if String(a).begins_with("ability"):
			var st: Dictionary = Game.player.ability_state(String(a).right(1).to_int() - 1)
			if st.is_empty():
				continue
			dim = st.left > 0.0 or not st.affordable
			text = "%.0f" % ceilf(st.left) if st.left > 0.0 else String(st.name).get_slice(" ", 0).left(8)
		elif a == &"flask":
			text = "Flask %d" % Game.character.flasks
		elif a == &"mount" and Game.character.mounts.is_empty():
			continue
		draw_circle(at, b[1], Color("1c3a35", 0.75) if a in _held.values() else Color(UiStyle.INK, 0.55))
		draw_arc(at, b[1], 0, TAU, 32, Color(UiStyle.BRASS, 0.3 if dim else 0.8), 2.0, true)
		draw_string(_font, at + Vector2(-b[1], 5), text, HORIZONTAL_ALIGNMENT_CENTER, b[1] * 2, 13, Color(UiStyle.BONE, 0.4 if dim else 0.95))
	for i in 3:
		draw_rect(Rect2(size.x - 54, 28 + i * 10, 28, 3), UiStyle.BONE)
	if is_instance_valid(Game.player.interact_target):
		draw_circle(_interact_at(), 34, Color("1c3a35", 0.8))
		draw_string(_font, _interact_at() + Vector2(-34, 5), "Use", HORIZONTAL_ALIGNMENT_CENTER, 68, 15, UiStyle.BONE)
