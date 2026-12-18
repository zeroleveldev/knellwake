class_name TalentTree
extends Control
## The nodes and the lines between them, drawn as one control.

signal chosen(id: StringName, twice: bool)

var character: CharacterData
var picked := &""
var _at := {} ## id -> Rect2
var _last := -1000
var _press := &""
var _hot := &""
var _node := 54.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	_node = UiStyle.pick(54, 50)
	custom_minimum_size = Vector2(500, _top() + 6 * _step() + 2)
	resized.connect(_place)
	mouse_exited.connect(func() -> void:
		_hot = &""
		queue_redraw())
	_place()


func _top() -> float:
	return UiStyle.pick(62, 30)

func _step() -> float:
	return _node + UiStyle.pick(25, 12)


func refresh() -> void:
	queue_redraw()


func _place() -> void:
	_at.clear()
	var w := size.x / 3.0
	var dx := minf(_node + 34.0, (w - 14.0) / 3.0)
	for t: Dictionary in DB.talents(character.cls).values():
		var c := Vector2(w * (int(t.path) + 0.5) + (int(t.col) - 1) * dx, _top() + _step() * int(t.row) + _node * 0.5)
		_at[t.id] = Rect2(c - Vector2.ONE * _node * 0.5, Vector2.ONE * _node)
	queue_redraw()


func rect_of(id: StringName) -> Rect2:
	return _at[id]


func _hit(p: Vector2) -> StringName:
	for id: StringName in _at:
		if _at[id].grow(4).has_point(p):
			return id
	return &""


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN:
		_press = &""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := _hit(event.position)
		if h != _hot:
			_hot = h
			queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var id := _hit(event.position)
		if event.pressed:
			_press = id
		elif id != &"" and id == _press:
			var now := Time.get_ticks_msec()
			chosen.emit(id, id == picked and now - _last < 380)
			_last = now


func _draw() -> void:
	var f := get_theme_default_font()
	var c := character
	var tree := DB.talents(c.cls)
	var w := size.x / 3.0
	for p in 3:
		var path: Array = DB.Talents.PATHS[c.cls][p]
		var spent := c.points_in_path(p)
		draw_rect(Rect2(p * w + 3, 0, w - 6, size.y), Color(1, 1, 1, 0.025))
		draw_string(f, Vector2(p * w + 6, 20), path[0], HORIZONTAL_ALIGNMENT_CENTER, w - 12 - (34 if UiStyle.compact else 0), 18, UiStyle.BONE)
		if UiStyle.compact:
			draw_string(f, Vector2(p * w + 6, 20), str(spent), HORIZONTAL_ALIGNMENT_RIGHT, w - 20, 16, UiStyle.VERDIGRIS)
		else:
			draw_string(f, Vector2(p * w + 6, 42), "%d points spent" % spent, HORIZONTAL_ALIGNMENT_CENTER, w - 12, 15, UiStyle.VERDIGRIS if spent > 0 else UiStyle.DIM)
	for t: Dictionary in tree.values():
		for r: Variant in t.requires:
			var a: Rect2 = _at[StringName(r)]
			var b: Rect2 = _at[t.id]
			var on := int(c.talents.get(StringName(r), 0)) > 0
			var from := Vector2(a.get_center().x, a.end.y)
			var to := Vector2(b.get_center().x, b.position.y)
			var mid := (from.y + to.y) * 0.5
			draw_polyline(PackedVector2Array([from, Vector2(from.x, mid), Vector2(to.x, mid), to]), UiStyle.VERDIGRIS if on else Color(UiStyle.BRASS, 0.5), 3.0 if on else 2.0)
	for t: Dictionary in tree.values():
		_node_draw(f, t, c)


func _node_draw(f: Font, t: Dictionary, c: CharacterData) -> void:
	var r: Rect2 = _at[t.id]
	var rank := int(c.talents.get(t.id, 0))
	var full := rank >= int(t.max_rank)
	var can := c.can_learn(t.id)
	var lit := rank > 0 or can
	var edge := UiStyle.BRASS if full else (UiStyle.VERDIGRIS if rank > 0 or can else Color(UiStyle.DIM, 0.4))
	var back := Color("2b2416") if full else (Color("17302b") if rank > 0 else Color("14161c"))
	if int(t.row) == 5: # capstone
		var k := r.get_center()
		var s := r.size.x * 0.62
		var d := PackedVector2Array([k + Vector2(0, -s), k + Vector2(s, 0), k + Vector2(0, s), k + Vector2(-s, 0)])
		draw_colored_polygon(d, back)
		d.append(d[0])
		draw_polyline(d, edge, 2.0, true)
	else:
		draw_rect(r, back)
		draw_rect(r, edge, false, 2.0 if lit else 1.0)
	if t.id == _hot or t.id == picked:
		draw_rect(r.grow(4), Color.WHITE if t.id == picked else Color(UiStyle.BONE, 0.5), false, 2.0)
	Glyph.draw(self, AbilityText.talent_glyph(t), r.grow(-r.size.x * 0.2), UiStyle.BONE if lit else Color(UiStyle.DIM, 0.45), edge, back)
	var text := "%d/%d" % [rank, int(t.max_rank)]
	var tag := Rect2(r.end - Vector2(28, 15), Vector2(31, 18))
	draw_rect(tag, UiStyle.INK)
	draw_string(f, tag.position + Vector2(0, 14), text, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 14, edge if lit else UiStyle.DIM)
