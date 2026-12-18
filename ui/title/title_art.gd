class_name TitleArt
extends Control
## A drowned belfry on a drained sea, drawn with polygons.

var words := true: set = _set_words
var _t := 0.0
var _motes: Array[Vector3] = [] ## x, y, speed
var _back := Control.new()
var _live := Control.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 46:
		_motes.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.008, 0.03)))
	for c: Control in [_back, _live]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(c)
	_back.draw.connect(_paint_back)
	_live.draw.connect(_paint_live)


func _set_words(v: bool) -> void:
	words = v
	_back.queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_live.queue_redraw()


func _paint_back() -> void:
	var s := _back.size
	var sky := PackedColorArray([Color("090b11"), Color("090b11"), Color("17292e"), Color("17292e")])
	var horizon := s.y * 0.7
	_back.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, horizon), Vector2(0, horizon)]), sky)
	_back.draw_polygon(PackedVector2Array([Vector2(0, horizon), Vector2(s.x, horizon), s, Vector2(0, s.y)]), PackedColorArray([Color("0d1619"), Color("0d1619"), Color("050608"), Color("050608")]))
	# a pale sun behind the mist
	var r := s.y * 0.7
	_back.draw_texture_rect(_glow(), Rect2(s.x * 0.5 - r * 1.3, horizon * 0.92 - r, r * 2.6, r * 2.0), false)
	# far ridges
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for layer in 3:
		var pts := PackedVector2Array([Vector2(0, horizon + s.y * 0.06)])
		var n := 18 + layer * 8
		for i in n + 1:
			var h := rng.randf_range(0.02, 0.11) * (1.0 - layer * 0.24)
			pts.append(Vector2(s.x * i / n, horizon - s.y * h + layer * s.y * 0.02))
		pts.append(Vector2(s.x, horizon + s.y * 0.06))
		_back.draw_colored_polygon(pts, Color("14232a").lerp(Color("0a1013"), layer / 2.0))
	# two leaning belfries
	_tower(Vector2(s.x * 0.17, horizon + s.y * 0.06), s.y * 0.5, -0.05)
	_tower(Vector2(s.x * 0.86, horizon + s.y * 0.03), s.y * 0.34, 0.09)
	if words:
		var f := UiStyle.heading_font()
		var px := int(clampf(s.x * 0.075, 52, 92))
		var text := "KNELLWAKE"
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var y := s.y * (0.3 if s.y > 600.0 else 0.27)
		_back.draw_string(f, Vector2((s.x - w) * 0.5, y + 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.6))
		_back.draw_string(f, Vector2((s.x - w) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UiStyle.BONE)
		_back.draw_rect(Rect2((s.x - w * 0.7) * 0.5, y + px * 0.24, w * 0.7, 1.5), Color(UiStyle.BRASS, 0.7))
		HudPart.put(_back, Vector2(s.x * 0.5, y + px * 0.24 + 30), "The bell will not let you rest.", 20, UiStyle.VERDIGRIS, 1)


static var _glow_tex: Texture2D


static func _glow() -> Texture2D:
	if _glow_tex:
		return _glow_tex
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.31, 0.62, 0.54, 0.3), Color(0.31, 0.6, 0.52, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	_glow_tex = ImageTexture.create_from_image(t.get_image()) # a gradient texture fills itself in later, white until then
	return _glow_tex


func _tower(foot: Vector2, h: float, lean: float) -> void:
	var dark := Color("06090b")
	var w := h * 0.17
	_back.draw_set_transform(foot, lean, Vector2.ONE)
	_back.draw_colored_polygon(PackedVector2Array([Vector2(-w, 0), Vector2(-w * 0.82, -h * 0.66), Vector2(w * 0.82, -h * 0.66), Vector2(w, 0)]), dark)
	for x: float in [-0.82, 0.58]:
		_back.draw_rect(Rect2(w * x, -h * 0.87, w * 0.24, h * 0.22), dark)
	_back.draw_colored_polygon(PackedVector2Array([Vector2(-w * 1.05, -h * 0.86), Vector2(0, -h * 1.12), Vector2(w * 0.5, -h * 0.98), Vector2(w * 1.05, -h * 0.86)]), dark)
	Glyph.draw(_back, "bell", Rect2(-w * 0.42, -h * 0.86, w * 0.84, w * 0.84), Color("1d3833"), Color(UiStyle.VERDIGRIS, 0.5))
	_back.draw_rect(Rect2(-w * 0.12, -h * 0.5, w * 0.24, h * 0.08), Color(UiStyle.VERDIGRIS, 0.16))
	_back.draw_set_transform(Vector2.ZERO)


func _paint_live() -> void:
	var size := _live.size
	for m in _motes:
		var y := fposmod(m.y - _t * m.z, 1.0)
		var x := m.x + sin(_t * 0.4 + m.y * 20.0) * 0.008
		_live.draw_circle(Vector2(x * size.x, y * size.y), 1.0 + m.z * 45.0, Color(UiStyle.VERDIGRIS, 0.34 * sin(PI * y)))
