class_name MapCanvas
extends Control
## The map itself: drag to move, wheel, pinch or buttons to zoom, tap a mark to choose it.

signal chosen(mark: Dictionary)

const KIND_COLORS := {&"settlement": Color("f0e2c0"), &"waybell": Color("4fd6b0"), &"dungeon": Color("e0a05c"), &"warden": Color("f06a5a")}
var data: MapData
var marks: Array[Dictionary] = [] ## {site | quest, pos, title, glyph, color, radius}
var picked: Dictionary = {}
var centre := Vector2.ZERO
var zoom := 1.0 ## layout units per metre, times the size that fits the world
var _fit := 0.2
var _touches := {}
var _moved := 0.0
var _player_key := Vector3.ZERO


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(_refit)
	_refit()


func _refit() -> void:
	_fit = minf(size.x, size.y) / (WorldPlan.SIZE * 0.94)
	queue_redraw()


func scale_now() -> float:
	return _fit * zoom


func to_screen(p: Vector2) -> Vector2:
	return (p - centre) * scale_now() + size * 0.5


func to_world(p: Vector2) -> Vector2:
	return (p - size * 0.5) / scale_now() + centre


func zoom_by(f: float, at := size * 0.5) -> void:
	var under := to_world(at)
	zoom = clampf(zoom * f, 1.0, 9.0)
	centre += under - to_world(at)
	_clamp()


func _clamp() -> void:
	var slack := (Vector2.ONE * WorldPlan.HALF - size * 0.5 / scale_now()).maxf(0.0) + Vector2.ONE * 120.0
	centre = centre.clamp(-slack, slack)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag and _touches.size() == 2 and _touches.has(event.index):
		var other: Vector2 = _touches.values()[0] if _touches.keys()[1] == event.index else _touches.values()[1]
		var was: float = other.distance_to(_touches[event.index])
		_touches[event.index] = event.position
		zoom_by(other.distance_to(event.position) / maxf(20.0, was), (other + event.position) * 0.5)
		_moved = 99.0
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_touches[event.index] = event.position
	elif event is InputEventMagnifyGesture:
		zoom_by(event.factor, event.position)
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: if event.pressed: zoom_by(1.2, event.position)
			MOUSE_BUTTON_WHEEL_DOWN: if event.pressed: zoom_by(1.0 / 1.2, event.position)
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_moved = 0.0
				elif _moved < 9.0:
					_tap(event.position)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _touches.size() < 2:
		_moved += event.relative.length()
		if _moved >= 9.0:
			centre -= event.relative / scale_now()
			_clamp()


func _tap(at: Vector2) -> void:
	var best := {}
	var d := 30.0
	for m in marks:
		var q := to_screen(m.pos).distance_to(at)
		if q < d:
			d = q
			best = m
	picked = best
	queue_redraw()
	chosen.emit(best)


func _process(_d: float) -> void:
	if not is_visible_in_tree() or data == null:
		return
	if not data.done():
		data.step(7000)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MapData.SEA_DEEP.darkened(0.35))
	if data == null:
		return
	var k := scale_now()
	var world := Rect2(to_screen(-Vector2.ONE * WorldPlan.HALF), Vector2.ONE * WorldPlan.SIZE * k)
	draw_texture_rect(data.texture, world, false)
	draw_set_transform(size * 0.5 - centre * k, 0.0, Vector2.ONE * k)
	for r in data.plan.rivers:
		draw_polyline(r.points, MapData.SEA_SHORE.lightened(0.12), maxf(8.0, 1.6 / k), true)
	if not data.roads[1].is_empty():
		draw_multiline(data.roads[1], Color("b59a6a", 0.55), maxf(4.0, 1.0 / k))
	if not data.roads[0].is_empty():
		draw_multiline(data.roads[0], Color("e8d3a0", 0.85), maxf(6.0, 1.7 / k))
	draw_set_transform(Vector2.ZERO)
	if data.fog:
		draw_texture_rect(data.fog, world, false)
	var f := get_theme_default_font()
	for i in 6:
		var p: Vector2 = data.plan.centres[i]
		if _biome_known(WorldPlan.BIOMES[i]):
			_label(f, to_screen(p) + Vector2(0, -120.0 * scale_now() - 20.0), QuestView.biome_name(WorldPlan.BIOMES[i]).to_upper(), 18, Color(UiStyle.BRASS, 0.75))
	for m in marks:
		if float(m.radius) > 0.0:
			draw_circle(to_screen(m.pos), float(m.radius) * k, Color(m.color, 0.14))
			draw_arc(to_screen(m.pos), float(m.radius) * k, 0, TAU, 48, Color(m.color, 0.7), 2.0, true)
	for m in marks:
		var at := to_screen(m.pos)
		var big: bool = m.has("quest") or KIND_COLORS.has(m.get("kind", &""))
		var s := 30.0 if big else 24.0
		draw_circle(at, s * 0.62, Color(UiStyle.INK, 0.9))
		draw_arc(at, s * 0.62, 0, TAU, 28, Color.WHITE if m == picked else Color(m.color, 0.8), 3.0 if m == picked else 1.5, true)
		Glyph.draw(self, m.glyph, Rect2(at - Vector2.ONE * s * 0.36, Vector2.ONE * s * 0.72), m.color, UiStyle.VERDIGRIS if m.color != UiStyle.VERDIGRIS else UiStyle.BONE)
		if m.get("kind", &"") == &"settlement" and zoom < 5.0:
			_label(f, at + Vector2(0, -s * 0.62 - 6), m.title, 15, UiStyle.BONE)
	if is_instance_valid(Game.player):
		var at := to_screen(QuestView.here())
		draw_set_transform(at, -Game.player.rotation.y)
		Glyph.draw(self, "player", Rect2(-14, -14, 28, 28), UiStyle.INK)
		Glyph.draw(self, "player", Rect2(-10, -10, 20, 20), Color.WHITE)
		draw_set_transform(Vector2.ZERO)


func _biome_known(id: StringName) -> bool:
	return data.plan.sites.any(func(s: Dictionary) -> bool: return s.biome == id and MapData.is_discovered(s)) or is_instance_valid(Game.player) and data.plan.biome_at(QuestView.here().x, QuestView.here().y) == id


func _label(f: Font, at: Vector2, text: String, px: int, c: Color) -> void:
	at.x -= f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(UiStyle.INK, 0.85))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
