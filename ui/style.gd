class_name UiStyle
extends RefCounted
## One look for every screen: ink panels, bone text, tarnished brass, verdigris accent.

const INK := Color("12141a")
const BONE := Color("e6dfcf")
const DIM := Color("9c968a")
const BRASS := Color("b08d4c")
const VERDIGRIS := Color("4fd6b0")
const BLOOD := Color("a8322a")
static var _theme: Theme


static func box(bg: Color, border := Color.TRANSPARENT, width := 0, pad := 10.0, radius := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 18
	for type: String in ["Label", "Button", "LineEdit", "CheckButton", "OptionButton"]:
		t.set_color(&"font_color", type, BONE)
	t.set_stylebox(&"panel", &"PanelContainer", box(Color(INK, 0.93), Color(BRASS, 0.55), 1, 18.0))
	t.set_stylebox(&"normal", &"Button", box(Color("1d2029"), Color(BRASS, 0.45), 1, 12.0))
	t.set_stylebox(&"hover", &"Button", box(Color("2a2e3a"), BRASS, 1, 12.0))
	t.set_stylebox(&"pressed", &"Button", box(Color("1c3a35"), VERDIGRIS, 1, 12.0))
	t.set_stylebox(&"disabled", &"Button", box(Color("16181e"), Color(DIM, 0.2), 1, 12.0))
	t.set_stylebox(&"focus", &"Button", box(Color.TRANSPARENT, VERDIGRIS, 2, 12.0))
	t.set_color(&"font_hover_color", &"Button", Color.WHITE)
	t.set_color(&"font_pressed_color", &"Button", VERDIGRIS)
	t.set_color(&"font_disabled_color", &"Button", Color(DIM, 0.5))
	t.set_stylebox(&"normal", &"LineEdit", box(Color("0b0c10"), Color(BRASS, 0.45), 1, 10.0))
	t.set_stylebox(&"focus", &"LineEdit", box(Color.TRANSPARENT, VERDIGRIS, 1, 10.0))
	_theme = t
	return t


static func label(text: String, size := 18, color := BONE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l


static func button(text: String, action: Callable, width := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 46)
	b.pressed.connect(action)
	return b
