class_name TradeScreen
extends UiScreen
## Shared by vendor and smith: tabs, a list of items on the left, a card with actions on the right.

var tab := ""
var picked := -1 ## index or uid, as the subclass likes
var _left := UiStyle.column(4)
var _card := UiStyle.rich("")
var _acts := UiStyle.flow()
var _scroll: ScrollContainer
var _tabs: Array = [] ## [[id, caption]]


func npc_title(fallback: String) -> void:
	var n: Dictionary = QuestView.NPCs.ALL.get(StringName(payload.get("npc", &"")), {})
	title = n.get("name", fallback)
	if not n.is_empty():
		subtitle = "%s, %s" % [fallback, QuestView.NPCs.SETTLEMENTS[n.biome].name]


func _build() -> void:
	var cols := columns()
	body.add_child(cols)
	var left := UiStyle.column(6)
	UiStyle.wide(left, 1.1)
	cols.add_child(left)
	if not _tabs.is_empty():
		var bar := UiStyle.row(6)
		for t: Array in _tabs:
			var b := UiStyle.toggle(t[1], t[0] == tab, func(_on: bool) -> void:
				tab = t[0]
				picked = -1
				_scrolls.clear()
				rebuild())
			UiStyle.wide(b)
			bar.add_child(b)
		left.add_child(bar)
	_left = UiStyle.column(4)
	_scroll = list("items", _left)
	left.add_child(_scroll)
	var right := UiStyle.column(8)
	_card = UiStyle.rich("", int(UiStyle.pick(16, 15)))
	_acts = UiStyle.flow()
	right.add_child(list("card", _card))
	right.add_child(_acts)
	var framed := UiStyle.panel(right, UiStyle.pick(16, 9))
	UiStyle.wide(framed)
	cols.add_child(framed)


func _refresh() -> void:
	UiStyle.clear(_left)
	UiStyle.clear(_acts)
	_card.text = ""
	_fill()


func _fill() -> void:
	pass


func row(item: Dictionary, small: String, right: String, on: bool, action: Callable) -> ListEntry:
	var e := entry(func(c: CanvasItem, r: Rect2) -> void: ItemSlot.paint(c, r, item), ItemText.title(item), small, ItemText.color(item), on, action, right)
	_left.add_child(e)
	return e


func note(text: String) -> void:
	_left.add_child(UiStyle.para(text, 16, UiStyle.DIM))


func act(text: String, action: Callable, usable := true) -> Button:
	var b := UiStyle.button(text, action, 110)
	b.disabled = not usable
	_acts.add_child(b)
	return b


func pick(i: int) -> void:
	picked = i
	touch_up()
