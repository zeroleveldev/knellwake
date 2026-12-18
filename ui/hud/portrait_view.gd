class_name PortraitView
extends ColorRect
## Covers the screen while a phone is held upright.


func _init() -> void:
	color = Color("0a0c11")
	visible = false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var col := UiStyle.column(18)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(150, 150)
	pic.size_flags_horizontal = SIZE_SHRINK_CENTER
	pic.draw.connect(func() -> void:
		pic.draw_style_box(UiStyle.box(Color.TRANSPARENT, UiStyle.DIM, 3, 0, 10), Rect2(8, 20, 60, 110))
		pic.draw_style_box(UiStyle.box(Color("1c3a35"), UiStyle.VERDIGRIS, 3, 0, 10), Rect2(36, 74, 110, 60))
		pic.draw_arc(Vector2(84, 62), 44, -PI * 0.5, -0.1, 16, UiStyle.BRASS, 3.0, true)
		pic.draw_colored_polygon(PackedVector2Array([Vector2(118, 56), Vector2(138, 56), Vector2(128, 70)]), UiStyle.BRASS))
	col.add_child(pic)
	var l := UiStyle.heading("Turn your device", 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	var m := UiStyle.label("Knellwake is played sideways.", 19, UiStyle.DIM)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(m)
	centre.add_child(col)
