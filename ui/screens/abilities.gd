class_name AbilityScreen
extends UiScreen
## The eight abilities of the class and the five hotbar places. Drag one onto a place, or tap it and then tap the place. Payload: {}.

static var _picked := {}
var _cells: Array[AbilityCell] = []
var _bar: Array[AbilityCell] = []
var _card := UiStyle.rich("")
var _tip := UiStyle.para("", 15, UiStyle.DIM)
var _moving := -1


func _init() -> void:
	in_book = true


func _build() -> void:
	var c := Game.character
	_cells.clear()
	_bar.clear()
	_moving = -1
	if not _picked.has(c.cls):
		_picked[c.cls] = StringName(DB.cls(c.cls).abilities[0])
	var cols := columns()
	body.add_child(cols)
	var left := UiStyle.column(int(UiStyle.pick(14, 6)))
	UiStyle.wide(left, 1.25)
	cols.add_child(left)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", int(UiStyle.pick(10, 6)))
	grid.add_theme_constant_override(&"v_separation", int(UiStyle.pick(10, 5)))
	for id: Variant in DB.cls(c.cls).abilities:
		var cell := AbilityCell.new()
		cell.ability = StringName(id)
		cell.screen = self
		cell.custom_minimum_size = Vector2(0, UiStyle.pick(76, 54))
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		_cells.append(cell)
		grid.add_child(cell)
	var s := list("grid", grid)
	left.add_child(s)
	_tip = UiStyle.para("", 15, UiStyle.DIM)
	var bar := UiStyle.row(int(UiStyle.pick(10, 7)))
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in CharacterData.HOTBAR_SIZE:
		var cell := AbilityCell.new()
		cell.slot = i
		cell.screen = self
		cell.custom_minimum_size = Vector2.ONE * UiStyle.pick(72, 54)
		_bar.append(cell)
		bar.add_child(cell)
	var foot := UiStyle.column(6)
	if not UiStyle.compact:
		_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		foot.add_child(_tip)
	foot.add_child(bar)
	left.add_child(foot)
	_card = UiStyle.rich("", int(UiStyle.pick(16, 15)))
	var right := UiStyle.column(6)
	right.custom_minimum_size.x = UiStyle.pick(400, 320)
	if UiStyle.compact:
		right.add_child(_tip)
	right.add_child(list("card", _card))
	cols.add_child(UiStyle.panel(right, UiStyle.pick(16, 9)))


func _refresh() -> void:
	var c := Game.character
	var id: StringName = _picked[c.cls]
	_card.text = AbilityText.card(id, c)
	for cell in _cells:
		cell.on = cell.ability == id
		cell.queue_redraw()
	for i in _bar.size():
		var v: Variant = c.hotbar[i] if i < c.hotbar.size() else null
		_bar[i].ability = StringName(v) if v != null else &""
		_bar[i].on = i == _moving
		_bar[i].queue_redraw()
	if _moving >= 0:
		_tip.text = "Tap another place to swap, or the same one to empty it."
	elif int(DB.ability(id).level) <= c.level:
		_tip.text = "Tap a place below to put %s there." % DB.ability(id).name
	else:
		_tip.text = "Tap an ability, then a place on the bar."


func pick(id: StringName) -> void:
	_picked[Game.character.cls] = id
	_moving = -1
	_refresh()


func tap_slot(i: int) -> void:
	var c := Game.character
	if _moving >= 0:
		if _moving == i:
			c.hotbar[i] = null
		else:
			var v: Variant = c.hotbar[i]
			c.hotbar[i] = c.hotbar[_moving]
			c.hotbar[_moving] = v
		_moving = -1
	elif _bar[i].ability == _picked[c.cls]:
		_moving = i # tapping what is already there picks it up
	else:
		assign(i, _picked[c.cls])
	_refresh()


## Puts an ability on the bar. If it was elsewhere, the two places swap.
func assign(i: int, id: StringName) -> bool:
	var c := Game.character
	if int(DB.ability(id).level) > c.level:
		ui.toast("You learn this at level %d." % int(DB.ability(id).level), &"bad")
		return false
	for j in c.hotbar.size():
		if c.hotbar[j] != null and StringName(c.hotbar[j]) == id:
			c.hotbar[j] = c.hotbar[i]
	c.hotbar[i] = id
	_refresh()
	return true


## A row of the book, or a place on the bar when `slot` is set.
class AbilityCell extends Control:
	var ability := &""
	var slot := -1
	var on := false
	var screen: AbilityScreen
	var _armed := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SCROLL_BEGIN or what == NOTIFICATION_DRAG_BEGIN:
			_armed = false

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_armed = true
			elif _armed:
				_armed = false
				if slot >= 0:
					screen.tap_slot(slot)
				else:
					screen.pick(ability)

	func _get_drag_data(_at: Vector2) -> Variant:
		if ability == &"" or int(DB.ability(ability).level) > Game.character.level:
			return null
		var p := AbilityCell.new()
		p.ability = ability
		p.slot = 99
		p.size = Vector2(56, 56)
		var holder := Control.new()
		holder.add_child(p)
		p.position = -p.size * 0.5
		set_drag_preview(holder)
		return {"ability": ability, "from": slot}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return slot >= 0 and data is Dictionary and data.has("ability")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		screen._moving = -1
		screen.assign(slot, data.ability)

	func _draw() -> void:
		var f := get_theme_default_font()
		var r := Rect2(Vector2.ZERO, size)
		if slot >= 0:
			if ability == &"":
				draw_rect(r, Color("0d0f14"))
			else:
				AbilityText.paint(self, r, DB.ability(ability))
			draw_rect(r.grow(-1), UiStyle.VERDIGRIS if on else Color(UiStyle.BRASS, 0.8), false, 2.0)
			if slot < 10:
				var key := str(slot + 1) if Settings.is_touch() else Settings.binding_label(StringName("ability_%d" % (slot + 1)))
				draw_string_outline(f, Vector2(5, 17), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, UiStyle.INK)
				draw_string(f, Vector2(5, 17), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiStyle.BONE)
			return
		var a := DB.ability(ability)
		var known := int(a.level) <= Game.character.level
		draw_rect(r, Color("1c3a35") if on else Color("1a1d25"))
		draw_rect(r.grow(-0.5), UiStyle.VERDIGRIS if on else Color(UiStyle.BRASS, 0.3), false, 1.0)
		var side := size.y - 12
		AbilityText.paint(self, Rect2(6, 6, side, side), a, 1.0 if known else 0.4)
		var x := side + 16
		var c := UiStyle.BONE if known else Color(UiStyle.DIM, 0.7)
		draw_string(f, Vector2(x, size.y * 0.5 - 3), a.name, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 6, 17, c)
		var small := "Level %d" % int(a.level)
		if known:
			small = "%d %s, %s s" % [AbilityText.cost(Game.character.ability(ability), Game.character), DB.cls(Game.character.cls).resource.name, AbilityText._num(Game.character.ability(ability).cooldown)]
		draw_string(f, Vector2(x, size.y * 0.5 + 16), small, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 6, 14, UiStyle.DIM)
