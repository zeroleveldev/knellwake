class_name ItemSlot
extends Control
## One square holding an item. Tap selects; a second tap, or a double click, acts. Mouse users also get the card on hover.

signal chosen(slot: ItemSlot)
signal acted(slot: ItemSlot)
signal hovered(slot: ItemSlot, on: bool)

var item: Dictionary = {}
var empty_glyph := ""
var slot_id := &""
var selected := false: set = _set_selected
var better := false
var unusable := false
var corner := ""
var _last := -1000
var _hot := false
var _armed := false


static func make(side := UiStyle.TOUCH) -> ItemSlot:
	var s := ItemSlot.new()
	s.custom_minimum_size = Vector2(side, side)
	s.mouse_filter = Control.MOUSE_FILTER_PASS
	s.mouse_entered.connect(s._hover.bind(true))
	s.mouse_exited.connect(s._hover.bind(false))
	return s


func put(p_item: Dictionary, c: CharacterData = null) -> void:
	item = p_item
	better = c != null and not item.is_empty() and StatView.looks_better(c, item)
	unusable = c != null and not item.is_empty() and ItemText.refusal(item, c) != ""
	queue_redraw()


func _set_selected(v: bool) -> void:
	if v != selected:
		selected = v
		queue_redraw()


func _hover(on: bool) -> void:
	_hot = on
	queue_redraw()
	hovered.emit(self, on)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN: # the press turned into a scroll
		_armed = false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_armed = true
		elif _armed and Rect2(Vector2.ZERO, size).has_point(event.position):
			_armed = false
			var now := Time.get_ticks_msec()
			if now - _last < 380 and not item.is_empty():
				_last = -1000
				acted.emit(self)
			else:
				_last = now
				chosen.emit(self)


func _draw() -> void:
	paint(self, Rect2(Vector2.ZERO, size), item, selected, _hot, empty_glyph)
	if item.is_empty():
		return
	var font := get_theme_default_font()
	if unusable:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-2), Color(0.5, 0.08, 0.06, 0.35))
	if int(item.get("qty", 1)) > 1:
		_tag(font, str(int(item.qty)), Vector2(size.x - 4, size.y - 5), true)
	if int(item.get("upgrade", 0)) > 0:
		_tag(font, "+%d" % int(item.upgrade), Vector2(4, 16), false)
	if corner != "":
		_tag(font, corner, Vector2(size.x - 4, size.y - 5), true)
	if better:
		Glyph.draw(self, "up", Rect2(size.x - 18, 4, 14, 14), UiStyle.VERDIGRIS)


func _tag(font: Font, text: String, at: Vector2, right: bool) -> void:
	if right:
		at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, UiStyle.INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiStyle.BONE)


## Also used by lists that only need the picture.
static func paint(on: CanvasItem, r: Rect2, item: Dictionary, selected := false, hot := false, empty_glyph := "") -> void:
	var c := ItemText.color(item) if not item.is_empty() else Color(UiStyle.BRASS, 0.3)
	on.draw_rect(r, Color("0d0f14"))
	if item.is_empty():
		if empty_glyph != "":
			Glyph.draw(on, empty_glyph, r.grow(-r.size.x * 0.24), Color(UiStyle.BONE, 0.14))
	else:
		on.draw_rect(r, Color(c.darkened(0.45), 0.55 if hot else 0.36))
		var b := ItemText.base(item)
		var dark := Color(c.darkened(0.8), 1.0)
		Glyph.draw(on, icon_of(b), r.grow(-r.size.x * 0.17), _metal(b), c if StringName(item.rarity) != &"common" else Color("a98d55"), dark)
	on.draw_rect(r.grow(-0.5), UiStyle.VERDIGRIS if selected else Color(c, 1.0 if hot else 0.75), false, 2.5 if selected else 1.0)


static func icon_of(b: Dictionary) -> String:
	var id := String(b.icon)
	return id if Glyph.has(id) else "bag"


## Better tiers look cleaner.
static func _metal(b: Dictionary) -> Color:
	return [Color("b9ab92"), Color("c9c3b2"), Color("d9dde0"), Color("f0ead8")][clampi(int(b.get("tier", 1)) - 1, 0, 3)]
