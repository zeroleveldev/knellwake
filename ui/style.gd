class_name UiStyle
extends RefCounted
## One look for every screen: ink panels, bone text, tarnished brass, verdigris accent. Also the scaling rules, so that a phone
## gets larger text and targets than a monitor, and the small builders every screen uses.

const INK := Color("12141a")
const INK_SOFT := Color("1a1d25")
const BONE := Color("e6dfcf")
const DIM := Color("a8a294")
const BRASS := Color("c29b55")
const VERDIGRIS := Color("4fd6b0")
const BLOOD := Color("a8322a")
const BAD := Color("e8796d")
const TOUCH := 50.0 ## smallest side of anything to tap; 44 points or more on every supported screen
const BASE := Vector2(1280, 720)
static var compact := false ## phone-sized: less padding, narrower columns
static var insets := Vector4.ZERO ## left, top, right, bottom of notches and rounded corners, in layout units
static var _theme: Theme
static var _heading: FontVariation


# --- scale ---

## Sets the window's scale so that one layout unit is never smaller than about 0.92 points, and records the safe area.
static func fit(w: Window) -> void:
	var px := Vector2(w.size)
	if px.x < 1.0 or px.y < 1.0:
		return
	var base := minf(px.x / BASE.x, px.y / BASE.y)
	var dpr := maxf(1.0, DisplayServer.screen_get_scale()) if OS.has_feature("web") else 1.0
	var k := factor(px / dpr) * dpr / base
	if not is_equal_approx(w.content_scale_factor, k):
		w.content_scale_factor = k
	var logical := px / (base * k)
	compact = logical.y < 600.0 or logical.x < 1000.0
	insets = _read_insets(px, dpr) / (base * k)


## Points per layout unit for a window of this size in points.
static func factor(points: Vector2) -> float:
	var natural := minf(points.x / BASE.x, points.y / BASE.y)
	var small := minf(0.92, minf(points.x / 860.0, points.y / 410.0))
	var out := maxf(natural, small) * float(Settings.get_value(&"ui_scale"))
	return maxf(0.2, minf(out, minf(points.x / 840.0, points.y / 400.0)))


static func _read_insets(px: Vector2, dpr: float) -> Vector4:
	if OS.has_feature("web"):
		var raw: Variant = JavaScriptBridge.eval("""(() => { const d = document.createElement('div');
			d.style.cssText = 'position:fixed;visibility:hidden;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
			document.body.appendChild(d); const s = getComputedStyle(d); const r = [s.paddingLeft, s.paddingTop, s.paddingRight, s.paddingBottom].map(parseFloat).join(','); d.remove(); return r; })()""", true)
		var v := String(raw).split_floats(",") if raw is String else PackedFloat64Array()
		return Vector4(v[0], v[1], v[2], v[3]) * dpr if v.size() == 4 else Vector4.ZERO
	if OS.has_feature("mobile"):
		var a := DisplayServer.get_display_safe_area()
		return Vector4(a.position.x, a.position.y, maxf(0.0, px.x - a.end.x), maxf(0.0, px.y - a.end.y))
	return Vector4.ZERO


## One of two sizes, for desktop and phone.
static func pick(full: float, small: float) -> float:
	return small if compact else full


# --- theme ---

static func box(bg: Color, border := Color.TRANSPARENT, width := 0, pad := 10.0, radius := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func _pad(s: StyleBoxFlat, x: float, y: float) -> StyleBoxFlat:
	s.content_margin_left = x
	s.content_margin_right = x
	s.content_margin_top = y
	s.content_margin_bottom = y
	return s


static func heading_font() -> Font:
	if _heading == null:
		_heading = FontVariation.new()
		_heading.base_font = ThemeDB.fallback_font
		_heading.spacing_glyph = 1
		_heading.variation_embolden = 0.35
	return _heading


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 17
	for type: String in ["Label", "Button", "LineEdit", "CheckButton", "OptionButton"]:
		t.set_color(&"font_color", type, BONE)
	t.set_color(&"default_color", &"RichTextLabel", BONE)
	t.set_constant(&"line_separation", &"RichTextLabel", 3)
	t.set_stylebox(&"panel", &"PanelContainer", box(Color(INK, 0.95), Color(BRASS, 0.5), 1, 16.0))
	for type: String in ["Button", "OptionButton"]:
		t.set_stylebox(&"normal", type, _pad(box(Color("20242e"), Color(BRASS, 0.45), 1), 14, 8))
		t.set_stylebox(&"hover", type, _pad(box(Color("2c313e"), BRASS, 1), 14, 8))
		t.set_stylebox(&"pressed", type, _pad(box(Color("1c3a35"), VERDIGRIS, 1), 14, 8))
		t.set_stylebox(&"hover_pressed", type, _pad(box(Color("234841"), VERDIGRIS, 1), 14, 8))
		t.set_stylebox(&"disabled", type, _pad(box(Color("16181e"), Color(DIM, 0.2), 1), 14, 8))
		t.set_stylebox(&"focus", type, _pad(box(Color.TRANSPARENT, Color(VERDIGRIS, 0.6), 1), 14, 8))
		t.set_color(&"font_hover_color", type, Color.WHITE)
		t.set_color(&"font_pressed_color", type, VERDIGRIS)
		t.set_color(&"font_hover_pressed_color", type, VERDIGRIS)
		t.set_color(&"font_disabled_color", type, Color(DIM, 0.55))
	t.set_stylebox(&"normal", &"LineEdit", box(Color("0b0c10"), Color(BRASS, 0.45), 1, 10.0))
	t.set_stylebox(&"focus", &"LineEdit", box(Color.TRANSPARENT, VERDIGRIS, 1, 10.0))
	t.set_stylebox(&"slider", &"HSlider", _pad(box(Color("0b0c10"), Color(BRASS, 0.4), 1), 4, 4))
	t.set_stylebox(&"grabber_area", &"HSlider", _pad(box(Color(BRASS, 0.55)), 4, 4))
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", _pad(box(BRASS), 4, 4))
	for n: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		t.set_icon(n, &"HSlider", _knob())
	for bar: StringName in [&"VScrollBar", &"HScrollBar"]:
		t.set_stylebox(&"scroll", bar, _pad(box(Color(0, 0, 0, 0.25)), 4, 4))
		t.set_stylebox(&"grabber", bar, _pad(box(Color(BRASS, 0.5)), 4, 4))
		t.set_stylebox(&"grabber_highlight", bar, _pad(box(BRASS), 4, 4))
		t.set_stylebox(&"grabber_pressed", bar, _pad(box(VERDIGRIS), 4, 4))
	t.set_stylebox(&"separator", &"HSeparator", _line())
	t.set_stylebox(&"background", &"ProgressBar", box(Color("0b0c10"), Color.TRANSPARENT, 0, 0))
	t.set_stylebox(&"fill", &"ProgressBar", box(VERDIGRIS, Color.TRANSPARENT, 0, 0))
	_theme = t
	return t


static func _line() -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = Color(BRASS, 0.3)
	return l


static func _knob() -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([BONE, BONE, BRASS, Color(BRASS, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.55, 0.62, 0.72])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 30
	tex.height = 30
	return tex


# --- builders ---

static func label(text: String, size := 17, color := BONE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	return l


static func heading(text: String, size := 24, color := BONE) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override(&"font", heading_font())
	return l


## A label that wraps to the width it is given.
static func para(text: String, size := 16, color := BONE) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func rich(text: String, size := 16) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s: StringName in [&"normal_font_size", &"bold_font_size", &"italics_font_size"]:
		r.add_theme_font_size_override(s, size)
	r.text = text
	return r


static func button(text: String, action: Callable, width := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, TOUCH)
	b.mouse_filter = Control.MOUSE_FILTER_PASS # lets a drag that starts on it scroll the list
	b.pressed.connect(action)
	return b


static func toggle(text: String, on: bool, action: Callable, width := 0.0) -> Button:
	var b := button(text, func() -> void: pass, width)
	b.toggle_mode = true
	b.button_pressed = on
	b.toggled.connect(action)
	return b


static func wide(c: Control, ratio := 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c


static func tall(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func column(gap := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", gap)
	return v


static func row(gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", gap)
	return h


static func flow(gap := 6) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override(&"h_separation", gap)
	f.add_theme_constant_override(&"v_separation", gap)
	return f


static func panel(child: Control, pad := 12.0, bg := INK_SOFT) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", box(bg, Color(BRASS, 0.22), 1, pad))
	p.add_child(child)
	return p


## Vertical scrolling by wheel, bar, or dragging anywhere on the content.
static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.scroll_deadzone = 10
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s


static func gap() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func hex(c: Color) -> String:
	return "#" + c.to_html(false)


static func tag(text: Variant, c: Color) -> String:
	return "[color=%s]%s[/color]" % [hex(c), text]


static func number(v: float) -> String:
	if v >= 1000000.0:
		return "%.1fM" % (v / 1000000.0)
	if v >= 100000.0:
		return "%dk" % roundi(v / 1000.0)
	var s := str(roundi(v))
	return s if s.length() < 5 else s.left(-3) + " " + s.right(3)
