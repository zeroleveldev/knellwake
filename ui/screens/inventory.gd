class_name InventoryScreen
extends UiScreen
## Paper doll with the live model, the bag, and a card for the chosen item. Payload: {}.

const FILTERS := [["all", "All"], ["gear", "Gear"], ["use", "Use"], ["mat", "Materials"]]
const SORTS := ["Newest", "Rarity", "Level", "Type"]
const LEFT: Array[StringName] = [&"head", &"chest", &"hands", &"legs", &"feet"]
const RIGHT: Array[StringName] = [&"main_hand", &"off_hand", &"amulet", &"ring1", &"ring2"]
static var _filter := "all"
static var _sort := 0

var _picked := -1 ## uid
var _picked_slot := &"" ## worn
var _doll := {}
var _cells: Array[ItemSlot] = []
var _grid := GridContainer.new()
var _view := ModelView.new()
var _look := ""
var _card := UiStyle.rich("")
var _acts := UiStyle.flow()
var _room := UiStyle.label("", 15, UiStyle.DIM)
var _stats := UiStyle.rich("", 15)
var _hover: PanelContainer


func _init() -> void:
	title = "Bag"
	in_book = true


func _build() -> void:
	var c := Game.character
	_cells.clear()
	_doll.clear()
	_look = ""
	var cols := columns()
	body.add_child(cols)
	# paper doll
	var side := UiStyle.pick(58, 52)
	var doll := UiStyle.row(6)
	for group: Array in [LEFT, RIGHT]:
		var col := UiStyle.column(int(UiStyle.pick(10, 4)))
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		for s: StringName in group:
			var cell := ItemSlot.make(side)
			cell.slot_id = s
			cell.empty_glyph = {&"chest": "chest_medium"}.get(s, String(s))
			cell.chosen.connect(_pick_worn)
			cell.acted.connect(func(x: ItemSlot) -> void: unequip(x.slot_id))
			cell.hovered.connect(_on_hover)
			_doll[s] = cell
			col.add_child(cell)
		doll.add_child(col)
	_view = ModelView.new()
	_view.custom_minimum_size = Vector2(UiStyle.pick(190, 108), 0)
	UiStyle.tall(_view)
	doll.add_child(_view)
	doll.move_child(_view, 1)
	_stats = UiStyle.rich("", 15)
	var left := UiStyle.column(6)
	UiStyle.tall(doll)
	left.add_child(doll)
	if not UiStyle.compact:
		left.add_child(_stats)
	cols.add_child(left)
	# bag
	var mid := UiStyle.column(6)
	UiStyle.wide(mid, 1.35)
	var bar := UiStyle.row(5)
	for f: Array in FILTERS:
		var b := UiStyle.toggle(f[1], _filter == f[0], func(_on: bool) -> void:
			_filter = f[0]
			rebuild(), UiStyle.TOUCH)
		b.add_theme_font_size_override(&"font_size", 15)
		for st: StringName in [&"normal", &"pressed", &"hover", &"hover_pressed"]:
			var sb := UiStyle.theme().get_stylebox(st, &"Button").duplicate()
			sb.content_margin_left = 8
			sb.content_margin_right = 8
			b.add_theme_stylebox_override(st, sb)
		bar.add_child(b)
	bar.add_child(UiStyle.gap())
	mid.add_child(bar)
	_grid = GridContainer.new()
	var gap := 5
	_grid.add_theme_constant_override(&"h_separation", gap)
	_grid.add_theme_constant_override(&"v_separation", gap)
	var cell_side := UiStyle.pick(56, 50)
	_grid.columns = 6
	for i in CharacterData.BAG_SIZE:
		var cell := ItemSlot.make(cell_side)
		cell.chosen.connect(_pick_bag)
		cell.acted.connect(_act_bag)
		cell.hovered.connect(_on_hover)
		_cells.append(cell)
		_grid.add_child(cell)
	var s := list("bag", _grid)
	s.resized.connect(func() -> void: _grid.columns = clampi(int((s.size.x - 10.0 + gap) / (cell_side + gap)), 4, 12))
	mid.add_child(s)
	var foot := UiStyle.row(8)
	_room = UiStyle.label("", 15, UiStyle.DIM)
	_room.size_flags_vertical = SIZE_SHRINK_CENTER
	foot.add_child(_room)
	foot.add_child(UiStyle.gap())
	var sort := UiStyle.button("Sort: " + SORTS[_sort], func() -> void:
		_sort = (_sort + 1) % SORTS.size()
		rebuild())
	sort.add_theme_font_size_override(&"font_size", 15)
	if UiStyle.compact:
		bar.add_child(sort) # no room for a footer on a phone
	else:
		foot.add_child(sort)
		mid.add_child(foot)
	cols.add_child(mid)
	# card
	_card = UiStyle.rich("", int(UiStyle.pick(16, 15)))
	_acts = UiStyle.flow()
	var right := UiStyle.column(8)
	right.custom_minimum_size.x = UiStyle.pick(330, 262)
	right.add_child(list("card", _card))
	right.add_child(_acts)
	var framed := UiStyle.panel(right, UiStyle.pick(14, 8))
	cols.add_child(framed)
	if c.bag.is_empty() and _picked_slot == &"" and c.equipment.has(&"main_hand"):
		_picked_slot = &"main_hand"


func _shown() -> Array:
	var out := Game.character.bag.filter(func(i: Dictionary) -> bool:
		var b := ItemText.base(i)
		match _filter:
			"gear": return String(b.slot) != ""
			"use": return b.type == &"consumable"
			"mat": return b.type == &"material"
		return true)
	if _sort == 0:
		out.reverse()
		return out
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka := _key(a)
		var kb := _key(b)
		return a.uid > b.uid if ka == kb else ka > kb)
	return out


func _key(i: Dictionary) -> float:
	var b := ItemText.base(i)
	match _sort:
		1: return Loot.RARITIES.find(StringName(i.rarity)) * 100.0 + float(i.ilvl) if String(b.slot) != "" else -1.0
		2: return float(i.ilvl) if String(b.slot) != "" else -1.0
	return -float([&"main_hand", &"off_hand", &"head", &"chest", &"hands", &"legs", &"feet", &"amulet", &"ring", &""].find(StringName(b.slot)))


func _refresh() -> void:
	var c := Game.character
	var look := "%s%s" % [c.equipment.get(&"main_hand", {}).get("uid", 0), "".join(c.equipment.keys().map(func(k: StringName) -> String: return str(c.equipment[k].uid)))]
	if look != _look:
		_look = look
		_view.show_character(c)
	for s: StringName in _doll:
		var cell: ItemSlot = _doll[s]
		cell.selected = s == _picked_slot
		cell.put(c.equipment.get(s, {}))
	var shown := _shown()
	for i in _cells.size():
		var it: Dictionary = shown[i] if i < shown.size() else {}
		_cells[i].selected = not it.is_empty() and int(it.uid) == _picked
		_cells[i].put(it, c)
	_room.text = "%d of %d places used" % [c.bag.size(), CharacterData.BAG_SIZE]
	_room.add_theme_color_override(&"font_color", UiStyle.BAD if c.bag.size() >= CharacterData.BAG_SIZE else UiStyle.DIM)
	_stats.text = "Damage per second %s     Toughness %s\nHealth %s     Armour %s" % [UiStyle.tag(UiStyle.number(StatView.attack_rating(c)), Color.WHITE), UiStyle.tag(UiStyle.number(StatView.toughness(c)), Color.WHITE),
		UiStyle.tag(UiStyle.number(c.stats.value(&"max_health")), Color.WHITE), UiStyle.tag(UiStyle.number(c.stats.value(&"armor")), Color.WHITE)]
	_show_card()


func picked_item() -> Dictionary:
	if _picked_slot != &"":
		return Game.character.equipment.get(_picked_slot, {})
	for i: Dictionary in Game.character.bag:
		if int(i.uid) == _picked:
			return i
	return {}


func _show_card() -> void:
	UiStyle.clear(_acts)
	var c := Game.character
	var item := picked_item()
	if item.is_empty():
		_card.text = UiStyle.tag("Choose an item to see what it does. Choose it twice to wear or use it.", UiStyle.DIM)
		return
	var b := ItemText.base(item)
	if _picked_slot != &"":
		_card.text = ItemText.card(item, c, true)
		_act("Take off", func() -> void: unequip(_picked_slot))
		return
	_card.text = ItemText.card(item, c)
	var uid := int(item.uid)
	if String(b.slot) == "ring" and c.can_equip(item):
		_act("Wear on left", equip.bind(uid, &"ring1"))
		_act("Wear on right", equip.bind(uid, &"ring2"))
	elif String(b.slot) != "" and c.can_equip(item):
		_act("Wear", equip.bind(uid))
	if b.type == &"consumable":
		_act("Use", use.bind(uid))
	if Crafting.is_gear(item):
		_act("Salvage", salvage.bind(uid))
	_act("Drop", drop.bind(uid))


func _act(text: String, action: Callable) -> void:
	var b := UiStyle.button(text, action, 86)
	_acts.add_child(b)


func _pick_bag(cell: ItemSlot) -> void:
	_picked = int(cell.item.uid) if not cell.item.is_empty() else -1
	_picked_slot = &""
	_drop_hover()
	_refresh()


func _pick_worn(cell: ItemSlot) -> void:
	_picked = -1
	_picked_slot = cell.slot_id if not cell.item.is_empty() else &""
	_drop_hover()
	_refresh()


func _act_bag(cell: ItemSlot) -> void:
	if cell.item.is_empty():
		return
	if ItemText.base(cell.item).type == &"consumable":
		use(int(cell.item.uid))
	elif Crafting.is_gear(cell.item):
		equip(int(cell.item.uid))


# --- actions ---

func equip(uid: int, slot := &"") -> void:
	var c := Game.character
	var item := Crafting.find(c, uid)
	if item.is_empty():
		return
	var no := ItemText.refusal(item, c)
	if no != "":
		ui.toast(no, &"bad")
	elif c.equip(uid, slot):
		Sfx.play(&"equip")
		_picked = -1
		for s: StringName in c.equipment:
			if int(c.equipment[s].uid) == uid:
				_picked_slot = s
	else:
		ui.toast("No room in the bag for what you would take off.", &"bad")


func unequip(slot: StringName) -> void:
	if not Game.character.equipment.has(slot):
		return
	if Game.character.unequip(slot):
		Sfx.play(&"equip")
		_picked_slot = &""
	else:
		ui.toast("The bag is full.", &"bad")


func use(uid: int) -> void:
	if is_instance_valid(Game.player) and Game.player.use_item(uid):
		ui.toast("Used.", &"good")


func salvage(uid: int) -> void:
	var c := Game.character
	var item := Crafting.find(c, uid)
	var go := func() -> void:
		var n := Crafting.salvage(c, uid)
		if n > 0:
			Sfx.play(&"craft")
			ui.toast("+%d Shards" % n, &"good")
	if Loot.RARITIES.find(StringName(item.rarity)) >= 2:
		ui.confirm("Salvage %s?" % ItemText.title(item), "It becomes %d Shards. This cannot be undone." % Crafting.salvage_value(item), "Salvage", go)
	else:
		go.call()


func drop(uid: int) -> void:
	var item := Crafting.find(Game.character, uid)
	ui.confirm("Drop %s?" % ItemText.title(item), "You will not get it back.", "Drop", func() -> void: Game.character.remove_item(uid, int(item.qty)))


# --- hover card, mouse only: the same facts as the side panel ---

func _on_hover(cell: ItemSlot, on: bool) -> void:
	_drop_hover()
	if not on or cell.item.is_empty() or Settings.is_touch() or cell.selected or DisplayServer.is_touchscreen_available():
		return
	var worn := cell.slot_id != &""
	_hover = UiStyle.panel(UiStyle.rich(ItemText.card(cell.item, Game.character, worn), 15), 12, Color(UiStyle.INK, 0.98))
	_hover.custom_minimum_size.x = 320
	_hover.mouse_filter = MOUSE_FILTER_IGNORE
	_hover.theme = theme
	add_child(_hover)
	_hover.reset_size()
	var at := cell.global_position + Vector2(cell.size.x + 10, 0)
	if at.x + 330.0 > size.x:
		at.x = cell.global_position.x - 330.0
	_hover.position = at
	var h := _hover
	await get_tree().process_frame
	if is_instance_valid(h):
		h.position.y = clampf(at.y, 8.0, maxf(8.0, size.y - h.size.y - 8.0))


func _drop_hover() -> void:
	if is_instance_valid(_hover):
		_hover.queue_free()
	_hover = null
