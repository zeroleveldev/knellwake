class_name UiScreen
extends Control
## Frame shared by every screen: dim, panel, header with tabs or a title, purse, close button. Subclasses fill `body` in
## _build() and bring it up to date in _refresh(), which runs at most once per frame after something changed.

## The tabs of the character book, in order: id, glyph, caption
const BOOK := [[&"inventory", "bag", "Bag"], [&"character", "person", "Character"], [&"talents", "tree", "Talents"], [&"abilities", "book", "Abilities"], [&"journal", "scroll", "Journal"], [&"map", "map", "Map"]]

var id := &""
var ui: GameUi
var payload: Dictionary = {}
var title := ""
var subtitle := ""
var in_book := false
var show_purse := true
var pause_game := true
var body := MarginContainer.new()
var _dirty := false
var _outer := MarginContainer.new()
var _head := UiStyle.row(6)
var _scrolls := {}


func _ready() -> void:
	theme = UiStyle.theme()
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.035, 0.72)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)
	_outer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_outer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_outer)
	_frame()
	for s: Signal in [Events.inventory_changed, Events.character_changed]:
		s.connect(touch_up)
	Events.currency_changed.connect(func(_n: int) -> void: touch_up())
	Events.quest_updated.connect(func(_q: StringName) -> void: touch_up())
	Events.quest_completed.connect(func(_q: StringName) -> void: touch_up())
	rebuild()


func _frame() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiStyle.box(Color(UiStyle.INK, 0.97), Color(UiStyle.BRASS, 0.55), 1, UiStyle.pick(14, 7)))
	_outer.add_child(panel)
	var col := UiStyle.column(int(UiStyle.pick(12, 6)))
	panel.add_child(col)
	col.add_child(_head)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_child(body)


func _fit_frame() -> void:
	var i := UiStyle.insets
	var pad := UiStyle.pick(22, 0)
	var side := maxf(pad, (size.x - i.x - i.z - 1320.0) * 0.5)
	var v := maxf(pad, (size.y - i.y - i.w - 860.0) * 0.5)
	_outer.add_theme_constant_override(&"margin_left", roundi(i.x + side))
	_outer.add_theme_constant_override(&"margin_right", roundi(i.z + side))
	_outer.add_theme_constant_override(&"margin_top", roundi(i.y + v))
	_outer.add_theme_constant_override(&"margin_bottom", roundi(i.w + v))


## Throws the content away and builds it again: after opening and whenever the window changes size.
func rebuild() -> void:
	_fit_frame()
	_fill_head()
	_note_scrolls()
	UiStyle.clear(body)
	_build()
	_dirty = false
	_refresh()


func _fill_head() -> void:
	UiStyle.clear(_head)
	if in_book:
		for t: Array in BOOK:
			var b := IconButton.make(t[1], ui.open.bind(t[0], {}), UiStyle.TOUCH, "" if UiStyle.compact else t[2])
			b.custom_minimum_size = Vector2(UiStyle.pick(142, 58), UiStyle.pick(46, 50))
			b.tooltip_text = t[2]
			b.toggle_mode = true
			b.button_pressed = t[0] == id
			b.disabled = t[0] == id
			b.tint = UiStyle.BONE
			if t[0] == id:
				b.add_theme_stylebox_override(&"disabled", UiStyle.box(Color("1c3a35"), UiStyle.VERDIGRIS, 1))
				b.disabled = false
			if t[0] == &"talents" and Game.character and Game.character.talent_points_free() > 0:
				b.badge = str(Game.character.talent_points_free())
			_head.add_child(b)
	else:
		var names := UiStyle.column(0)
		names.add_child(UiStyle.heading(title, int(UiStyle.pick(26, 21))))
		if subtitle != "":
			names.add_child(UiStyle.label(subtitle, 15, UiStyle.DIM))
		_head.add_child(names)
	_head.add_child(UiStyle.gap())
	if show_purse and Game.character:
		var p := Purse.new()
		p.size_flags_vertical = SIZE_SHRINK_CENTER
		_head.add_child(p)
	_head.add_child(IconButton.make("close", close))


func close() -> void:
	ui.close_screen(self)


## Something this screen may show has changed.
func touch_up() -> void:
	_dirty = true


func _process(_delta: float) -> void:
	if _dirty and visible:
		_dirty = false
		_note_scrolls()
		_refresh()


func _build() -> void:
	pass


func _refresh() -> void:
	pass


# --- helpers for subclasses ---

## A scrolling list that keeps its place when the content is built again. `key` names it within the screen.
func list(key: String, child: Control) -> ScrollContainer:
	var s := UiStyle.scroll(child)
	s.name = key
	var at: int = _scrolls.get(key, 0)
	if at > 0:
		(func() -> void:
			await get_tree().process_frame
			if is_instance_valid(s):
				s.scroll_vertical = at).call_deferred()
	return s


func _note_scrolls() -> void:
	for s: ScrollContainer in body.find_children("*", "ScrollContainer", true, false):
		_scrolls[String(s.name)] = s.scroll_vertical


func columns(gap := 12) -> HBoxContainer:
	var r := UiStyle.row(int(UiStyle.pick(gap, 7)))
	r.size_flags_vertical = SIZE_EXPAND_FILL
	return r


## A row in a list: picture, two lines of text, toggles as a group.
func entry(paint: Callable, line: String, small: String, color: Color, on: bool, action: Callable, right := "") -> ListEntry:
	var e := ListEntry.new()
	e.paint = paint
	e.line = line
	e.small = small
	e.color = color
	e.right = right
	e.on = on
	e.action = action
	return e
