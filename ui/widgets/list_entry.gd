class_name ListEntry
extends Button
## One row of a list, drawn directly: picture, name, a smaller second line, and something at the right edge.

var paint: Callable ## (canvas item, Rect2)
var line := ""
var small := ""
var right := ""
var right_color := UiStyle.BONE
var color := UiStyle.BONE
var on := false
var action: Callable


func _ready() -> void:
	custom_minimum_size = Vector2(0, 54 if small != "" else UiStyle.TOUCH)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	clip_text = true
	pressed.connect(func() -> void: action.call())
	if on:
		for s: StringName in [&"normal", &"hover"]:
			add_theme_stylebox_override(s, UiStyle.box(Color("1c3a35"), UiStyle.VERDIGRIS, 1))


func _draw() -> void:
	var f := get_theme_default_font()
	var x := 12.0
	if paint.is_valid():
		var side := size.y - 12.0
		paint.call(self, Rect2(6, 6, side, side))
		x = side + 16.0
	var w := size.x - x - 10.0
	if right != "":
		var rw := f.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(f, Vector2(size.x - rw - 10, size.y * 0.5 + 5), right, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(right_color, 0.4) if disabled else right_color)
		w -= rw + 10.0
	var c := Color(color, 0.45) if disabled else color
	_line(f, line, Vector2(x, size.y * 0.5 + (-4 if small != "" else 6)), w, 17, c)
	if small != "":
		_line(f, small, Vector2(x, size.y * 0.5 + 16), w, 14, Color(UiStyle.DIM, 0.5 if disabled else 1.0))


func _line(f: Font, text: String, at: Vector2, w: float, px: int, c: Color) -> void:
	var l := TextLine.new()
	l.add_string(text, f, px)
	l.width = maxf(10.0, w)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.draw(get_canvas_item(), at - Vector2(0, l.get_line_ascent()), c)
