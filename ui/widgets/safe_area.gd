class_name SafeArea
extends MarginContainer
## Full rectangle minus notches and rounded corners. Children fill what is left.

var pad := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_refit)
	_refit()


func _refit() -> void:
	add_theme_constant_override(&"margin_left", roundi(UiStyle.insets.x + pad))
	add_theme_constant_override(&"margin_top", roundi(UiStyle.insets.y + pad))
	add_theme_constant_override(&"margin_right", roundi(UiStyle.insets.z + pad))
	add_theme_constant_override(&"margin_bottom", roundi(UiStyle.insets.w + pad))
