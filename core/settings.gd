extends Node
## User settings and key bindings, stored apart from the save slots.

signal changed(key: StringName)
const PATH := "user://settings.cfg"
const DEFAULTS := {
	&"quality": -1, ## -1 auto, 0 low, 1 medium, 2 high
	&"render_scale": 1.0, &"view_distance": 1.0, &"shadows": true, &"fps_limit": 0, &"show_fps": false,
	&"vol_master": 0.8, &"vol_music": 0.6, &"vol_sfx": 0.9, &"vol_ambience": 0.7,
	&"mouse_sensitivity": 1.0, &"touch_sensitivity": 1.0, &"invert_y": false, &"fov": 65.0, &"camera_distance": 4.6,
	&"camera_shake": 1.0, &"damage_numbers": true, &"hold_to_sprint": true, &"touch_controls": -1, &"ui_scale": 1.0, &"auto_loot": true,
}
## action -> default events. "key:<keycode name>" or "mouse:<button index>"
const BINDINGS := {
	&"move_forward": "key:W", &"move_back": "key:S", &"move_left": "key:A", &"move_right": "key:D",
	&"sprint": "key:Shift", &"dodge": "key:Space", &"jump": "key:C", &"light_attack": "mouse:1", &"heavy_attack": "mouse:2",
	&"block": "key:Q", &"lock_on": "key:Tab", &"interact": "key:E", &"ability_1": "key:1", &"ability_2": "key:2", &"ability_3": "key:3",
	&"ability_4": "key:4", &"ability_5": "key:5", &"flask": "key:R", &"mount": "key:X", &"inventory": "key:I", &"talents": "key:N",
	&"journal": "key:J", &"map": "key:M", &"character": "key:K", &"pause": "key:Escape",
}

var _values := {}
var _bindings := {}


func _enter_tree() -> void:
	_values = DEFAULTS.duplicate()
	_bindings = BINDINGS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k: StringName in DEFAULTS:
			var v: Variant = cfg.get_value("settings", k, DEFAULTS[k])
			if typeof(v) == typeof(DEFAULTS[k]):
				_values[k] = v
		for a: StringName in BINDINGS:
			var b: Variant = cfg.get_value("bindings", a, BINDINGS[a])
			if b is String and parse_binding(b) != null:
				_bindings[a] = b
	for a: StringName in BINDINGS:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.2)
		_apply_binding(a)


func get_value(key: StringName) -> Variant:
	return _values[key]


func set_value(key: StringName, v: Variant) -> void:
	if _values.get(key) == v:
		return
	_values[key] = v
	_store()
	changed.emit(key)


func is_touch() -> bool:
	var v: int = _values[&"touch_controls"]
	return v == 1 or (v == -1 and DisplayServer.is_touchscreen_available() and (OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")))


## 0 low, 1 medium, 2 high
func quality() -> int:
	var q: int = _values[&"quality"]
	return q if q >= 0 else (0 if is_touch() else 1)


func binding(action: StringName) -> String:
	return _bindings[action]


func binding_label(action: StringName) -> String:
	var b: String = _bindings[action]
	if b.begins_with("mouse:"):
		return {"1": "LMB", "2": "RMB", "3": "MMB"}.get(b.substr(6), "M" + b.substr(6))
	return b.substr(4)


## Swaps with whatever action already used this input. Returns that action or "".
func rebind(action: StringName, event: InputEvent) -> StringName:
	var text := ""
	if event is InputEventKey:
		text = "key:" + OS.get_keycode_string(event.physical_keycode if event.physical_keycode else event.keycode)
	elif event is InputEventMouseButton:
		text = "mouse:%d" % event.button_index
	if text == "" or parse_binding(text) == null:
		return &""
	var other := &""
	for a: StringName in _bindings:
		if a != action and _bindings[a] == text:
			other = a
			_bindings[a] = _bindings[action]
			_apply_binding(a)
	_bindings[action] = text
	_apply_binding(action)
	_store()
	changed.emit(&"bindings")
	return other


func reset_bindings() -> void:
	_bindings = BINDINGS.duplicate()
	for a: StringName in BINDINGS:
		_apply_binding(a)
	_store()
	changed.emit(&"bindings")


static func parse_binding(text: String) -> InputEvent:
	if text.begins_with("key:"):
		var code := OS.find_keycode_from_string(text.substr(4))
		if code == KEY_NONE:
			return null
		var k := InputEventKey.new()
		k.physical_keycode = code
		return k
	if text.begins_with("mouse:") and text.substr(6).is_valid_int():
		var m := InputEventMouseButton.new()
		m.button_index = text.substr(6).to_int() as MouseButton
		return m
	return null


func _apply_binding(action: StringName) -> void:
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, parse_binding(_bindings[action]))


func _store() -> void:
	var cfg := ConfigFile.new()
	for k: StringName in _values:
		cfg.set_value("settings", k, _values[k])
	for a: StringName in _bindings:
		cfg.set_value("bindings", a, _bindings[a])
	cfg.save(PATH)
