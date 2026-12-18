class_name TouchControls
extends Control
## Floating stick on the left, camera drag on the right, round buttons under the right thumb, menu buttons in the corner.
## Multi-touch; drives PlayerInput.

signal menu_pressed
signal screen_pressed(id: StringName)
const STICK := 70.0
## action -> [offset of the centre from the bottom-right corner, radius]
const BUTTONS := {
	&"light_attack": [Vector2(-86, -84), 48.0], &"heavy_attack": [Vector2(-184, -54), 32.0], &"dodge": [Vector2(-166, -134), 35.0],
	&"block": [Vector2(-64, -184), 32.0], &"jump": [Vector2(-256, -40), 28.0], &"flask": [Vector2(-138, -212), 29.0],
	&"lock_on": [Vector2(-40, -256), 28.0], &"mount": [Vector2(-322, -38), 27.0],
	&"ability_1": [Vector2(-246, -110), 29.0], &"ability_2": [Vector2(-224, -180), 29.0], &"ability_3": [Vector2(-198, -262), 29.0],
	&"ability_4": [Vector2(-316, -110), 29.0], &"ability_5": [Vector2(-294, -186), 29.0],
}
## Corner buttons, from the right: [glyph, screen id], "" is the pause menu
const MENUS := [["menu", &""], ["bag", &"inventory"], ["map", &"map"]]
var slots: Dictionary[StringName, HudSlot] = {}
var _menus: Array[IconButton] = []
var _stick := StickView.new()
var _use := UseView.new()
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_at := Vector2.ZERO
var _look_id := -1
var _held: Dictionary[int, StringName] = {} ## finger -> action


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_stick)
	for a: StringName in BUTTONS:
		var s := HudSlot.make(a, true)
		slots[a] = s
		add_child(s)
	for m: Array in MENUS:
		var b := IconButton.make(m[0], func() -> void: pass)
		b.mouse_filter = MOUSE_FILTER_IGNORE # touched through _touch(), like everything here
		b.add_theme_stylebox_override(&"normal", UiStyle.box(Color(UiStyle.INK, 0.6), Color(UiStyle.BRASS, 0.6), 1, 4, 8))
		_menus.append(b)
		add_child(b)
	add_child(_use)
	visibility_changed.connect(_let_go)
	resized.connect(arrange)
	arrange()


func arrange() -> void:
	for a in slots:
		var b: Array = BUTTONS[a]
		Hud._place(slots[a], Rect2(size + b[0] - Vector2.ONE * b[1], Vector2.ONE * b[1] * 2.0))
	for i in _menus.size():
		Hud._place(_menus[i], menu_rect(i))
	Hud._place(_use, Rect2(_interact_at() - Vector2.ONE * 36, Vector2.ONE * 72))


func menu_rect(i: int) -> Rect2:
	return Rect2(size.x - 12 - UiStyle.TOUCH - i * (UiStyle.TOUCH + 8), 10, UiStyle.TOUCH, UiStyle.TOUCH)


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


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(Game.player):
		return
	var v := (_stick_at - _stick_origin) / STICK if _stick_id >= 0 else Vector2.ZERO
	Game.player.input.move = Vector2(v.x, -v.y).limit_length(1.0)
	# Pushing the stick well past its rim sprints.
	if v.length() > 1.35 and not Game.player.input.is_held(&"sprint"):
		Game.player.input.press(&"sprint")
	elif v.length() < 1.1 and Game.player.input.is_held(&"sprint"):
		Game.player.input.release(&"sprint")
	for a in slots:
		slots[a].held = a in _held.values()
		slots[a].tick(Game.player, delta)
	_use.tick(Game.player, delta)
	_stick.follow(_stick_origin if _stick_id >= 0 else Vector2(130, size.y - 122), v)
	var free := Game.character.talent_points_free()
	_menus[1].badge = str(free) if free > 0 else ""


func _interact_at() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.8)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not is_instance_valid(Game.player):
		return
	var input: PlayerInput = Game.player.input
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch(event.index, event.position - global_position, input)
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
			_stick_at = event.position - global_position
		elif event.index == _look_id or _held.get(event.index, &"") in [&"light_attack", &"heavy_attack"]:
			# Dragging from an attack button also turns the camera, which is how bows are aimed.
			var k := 0.0055 * float(Settings.get_value(&"touch_sensitivity"))
			input.look_delta += Vector2(event.relative.x, event.relative.y if Settings.get_value(&"invert_y") else -event.relative.y) * k


func _touch(id: int, at: Vector2, input: PlayerInput) -> void:
	for i in _menus.size():
		if menu_rect(i).grow(4).has_point(at):
			if MENUS[i][1] == &"":
				menu_pressed.emit()
			else:
				screen_pressed.emit(MENUS[i][1])
			return
	if is_instance_valid(Game.player.interact_target) and at.distance_to(_interact_at()) < 48:
		input.tap(&"interact")
		return
	var best := &""
	var best_d := INF
	for a: StringName in BUTTONS:
		if a == &"mount" and Game.character.mounts.is_empty():
			continue
		var b: Array = BUTTONS[a]
		var d: float = at.distance_to(size + b[0]) - b[1]
		if d < minf(best_d, 8.0):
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


class StickView extends Control:
	var _origin := Vector2.ZERO
	var _v := Vector2.ZERO

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func follow(origin: Vector2, v: Vector2) -> void:
		if origin != _origin or v != _v:
			_origin = origin
			_v = v
			queue_redraw()

	func _draw() -> void:
		var run := _v.length() > 1.35
		draw_circle(_origin, STICK, Color(UiStyle.INK, 0.35), true, -1.0, true)
		draw_arc(_origin, STICK, 0, TAU, 40, Color(UiStyle.VERDIGRIS if run else UiStyle.BRASS, 0.9 if run else 0.55), 3.0 if run else 2.0, true)
		draw_circle(_origin + _v.limit_length(1.0) * STICK, 28, Color(UiStyle.BONE, 0.5), true, -1.0, true)


class UseView extends HudPart:
	func key(p: Player) -> Variant:
		return is_instance_valid(p.interact_target)

	func _draw() -> void:
		if _key:
			draw_circle(size * 0.5, 34, Color("1c3a35", 0.9), true, -1.0, true)
			draw_arc(size * 0.5, 34, 0, TAU, 40, UiStyle.VERDIGRIS, 2.0, true)
			Glyph.draw(self, "hand", Rect2(size * 0.5 - Vector2(17, 17), Vector2(34, 34)), UiStyle.BONE)
