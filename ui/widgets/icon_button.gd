class_name IconButton
extends Button
## A button that draws a glyph, with an optional caption under it or beside it and an optional count badge.

var glyph := ""
var tint := UiStyle.BONE
var second := UiStyle.VERDIGRIS
var badge := "": set = _set_badge
var caption := ""


static func make(p_glyph: String, action: Callable, side := UiStyle.TOUCH, p_caption := "") -> IconButton:
	var b := IconButton.new()
	b.glyph = p_glyph
	b.caption = p_caption
	b.custom_minimum_size = Vector2(side, side)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(action)
	b.tooltip_text = p_caption
	return b


func _set_badge(v: String) -> void:
	if v != badge:
		badge = v
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var font := get_theme_default_font()
	var c := Color(tint, 0.35) if disabled else (UiStyle.VERDIGRIS if button_pressed else tint)
	var pic := r.grow(-minf(size.x, size.y) * 0.24)
	if caption != "" and size.x > size.y * 1.4: # beside
		pic = Rect2(12, size.y * 0.25, size.y * 0.5, size.y * 0.5)
		draw_string(font, Vector2(pic.end.x + 8, size.y * 0.5 + 6), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - pic.end.x - 12, 16, c)
	elif caption != "":
		pic = Rect2(size.x * 0.5 - size.y * 0.22, size.y * 0.1, size.y * 0.44, size.y * 0.44)
		draw_string(font, Vector2(2, size.y - 7), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 14, c)
	Glyph.draw(self, glyph, pic, c, Color(second, c.a))
	if badge != "":
		draw_circle(Vector2(size.x - 10, 10), 10, UiStyle.VERDIGRIS)
		draw_string(font, Vector2(size.x - 20, 15), badge, HORIZONTAL_ALIGNMENT_CENTER, 20, 14, UiStyle.INK)
