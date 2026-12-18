class_name HudPart
extends Control
## A piece of the HUD that draws itself only when its key changes. Text is formatted inside _draw, so it costs nothing while still.

var _key: Variant = null


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Everything the picture depends on, rounded to what can be seen. Called every frame with a valid player.
func key(_p: Player) -> Variant:
	return 0


func tick(p: Player, _delta: float) -> void:
	var k: Variant = key(p)
	if typeof(k) != typeof(_key) or k != _key:
		_key = k
		queue_redraw()


static func font() -> Font:
	return ThemeDB.fallback_font


func words(at: Vector2, text: String, px: int, color := UiStyle.BONE, align := 0) -> void:
	put(self, at, text, px, color, align)


## Outlined text. align: 0 from the left, 1 centred, 2 ending at `at`.
static func put(on: CanvasItem, at: Vector2, text: String, px: int, color := UiStyle.BONE, align := 0, outline := 5) -> void:
	var f := font()
	if align > 0:
		at.x -= f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5 * align
	on.draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, Color(UiStyle.INK, color.a * 0.9))
	on.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## A framed bar with an optional trailing part that shows what was just lost.
static func bar(on: CanvasItem, r: Rect2, f: float, color: Color, lag := 0.0) -> void:
	f = clampf(f, 0.0, 1.0)
	on.draw_rect(r.grow(2), Color(UiStyle.INK, 0.88))
	if lag > f:
		on.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(lag, 0.0, 1.0), r.size.y)), Color("e0bb72"))
	var fill := Rect2(r.position, Vector2(r.size.x * f, r.size.y))
	on.draw_rect(fill, color)
	if r.size.y >= 7.0 and f > 0.0:
		on.draw_rect(Rect2(fill.position, Vector2(fill.size.x, r.size.y * 0.35)), Color(1, 1, 1, 0.14))
	on.draw_rect(r.grow(1.5), Color(UiStyle.BRASS, 0.55), false, 1.0)
