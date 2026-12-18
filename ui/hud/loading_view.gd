class_name LoadingView
extends Control
## Shown while the world is prepared: what is happening, how far along it is, and one thing worth knowing.

var _bar := ProgressBar.new()
var _text := UiStyle.heading("", 26)
var _tip := UiStyle.label("", 17, UiStyle.DIM)
var _bell := Control.new()
var _t := 0.0


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0a0c11")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var col := UiStyle.column(16)
	centre.add_child(col)
	_bell.custom_minimum_size = Vector2(96, 96)
	_bell.size_flags_horizontal = SIZE_SHRINK_CENTER
	_bell.draw.connect(func() -> void:
		_bell.draw_set_transform(Vector2(48, 12), sin(_t * 2.2) * 0.22)
		Glyph.draw(_bell, "bell", Rect2(-40, 0, 80, 80), UiStyle.BRASS, UiStyle.VERDIGRIS))
	col.add_child(_bell)
	for l: Label in [_text, _tip]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_text)
	_bar.custom_minimum_size = Vector2(440, 8)
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(_bar)
	_tip.custom_minimum_size.x = 620
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_tip)


func set_shown(on: bool) -> void:
	if on and not visible:
		_bar.value = 0.0
		_text.text = "The sea withdraws"
		_tip.text = GameUi.TIPS.pick_random()
	visible = on


func follow(f: float, text: String) -> void:
	_bar.value = f
	_text.text = text


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_bell.queue_redraw()
