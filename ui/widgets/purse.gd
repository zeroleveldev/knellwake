class_name Purse
extends Control
## Tolls and shards of the current character.

var _tolls := -1
var _shards := -1


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	Events.currency_changed.connect(func(_n: int) -> void: refresh())
	Events.inventory_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if Game.character == null or Game.character.tolls == _tolls and Game.character.shards == _shards:
		return
	_tolls = Game.character.tolls
	_shards = Game.character.shards
	var f := get_theme_default_font()
	custom_minimum_size = Vector2(_width(f, _tolls) + _width(f, _shards) + 14, 30)
	queue_redraw()


func _width(f: Font, n: int) -> float:
	return 26.0 + f.get_string_size(UiStyle.number(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x


func _draw() -> void:
	var f := get_theme_default_font()
	var x := 0.0
	var y := size.y * 0.5
	for e: Array in [["tolls", _tolls, UiStyle.BRASS], ["shards", _shards, Color("8fd8ff")]]:
		Glyph.draw(self, e[0], Rect2(x, y - 10, 20, 20), e[2], Color.WHITE)
		draw_string(f, Vector2(x + 25, y + 6), UiStyle.number(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiStyle.BONE)
		x += _width(f, e[1]) + 14
