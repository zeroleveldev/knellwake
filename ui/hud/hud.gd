class_name Hud
extends Control
## Drawn directly: cheaper than a tree of controls and easy to scale. Reads the player every frame.

const Numbers := 24
var _health_lag := 1.0
var _boss: Node3D
var _boss_title := ""
var _hits: Array[Dictionary] = [] ## {pos, text, color, age, size}
var _font: Font


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	Events.damage_dealt.connect(_on_damage)
	Events.boss_engaged.connect(func(b: Node3D, title: String) -> void:
		_boss = b
		_boss_title = title)
	Events.boss_disengaged.connect(func(_b: Node3D) -> void: _boss = null)


func _process(delta: float) -> void:
	if not visible or not is_instance_valid(Game.player):
		return
	for h in _hits:
		h.age += delta
	_hits = _hits.filter(func(h: Dictionary) -> bool: return h.age < 0.9)
	var c := Combatant.of(Game.player)
	_health_lag = move_toward(_health_lag, c.health / c.max_health(), delta * 0.35)
	queue_redraw()


func _on_damage(target: Node3D, info: DamageInfo, amount: float, result: int) -> void:
	if not bool(Settings.get_value(&"damage_numbers")) or target == null or Game.state != Game.State.PLAYING:
		return
	var mine := target == Game.player
	if not mine and not info.is_player_owned:
		return
	var text := str(roundi(amount))
	match result:
		DamageInfo.Result.PARRIED: text = "Parry"
		DamageInfo.Result.BLOCKED: text = "Block"
		DamageInfo.Result.EVADED: text = "Evade"
		DamageInfo.Result.IGNORED: return
	if amount < 0.5 and text == "0":
		return
	if _hits.size() >= Numbers:
		_hits.pop_front()
	var color: Color = Color("ff6a5a") if mine else Fx.COLORS.get(info.type, UiStyle.BONE)
	_hits.append({"pos": target.global_position + Vector3(randf_range(-0.4, 0.4), 1.9, 0), "text": text, "color": color, "age": 0.0, "size": 30 if info.is_crit else 20})


func _draw() -> void:
	var p: Variant = Game.player
	if not is_instance_valid(p) or Game.character == null:
		return
	var c := Combatant.of(p)
	var s := size
	var touch := Settings.is_touch()
	var left := 24.0
	var top := 22.0
	_bar(Rect2(left, top, 300, 18), c.health / c.max_health(), Color("a8322a"), _health_lag)
	_text(Vector2(left + 8, top + 14), "%d / %d" % [ceili(c.health), roundi(c.max_health())], 13)
	var rc: Color = DB.cls(Game.character.cls).resource.get("color", UiStyle.VERDIGRIS)
	_bar(Rect2(left, top + 23, 240, 11), p.resource / maxf(1.0, p.max_resource()), rc)
	_bar(Rect2(left, top + 39, 240, 8), p.stamina / maxf(1.0, p.max_stamina()), Color("7d6a3a") if p.exhausted else Color("b8a24c"))
	var ch := Game.character
	_text(Vector2(left, top + 68), "Level %d   %d Tolls" % [ch.level, ch.tolls], 15, UiStyle.DIM)
	if ch.level < CharacterData.MAX_LEVEL:
		_bar(Rect2(0, s.y - 4, s.x, 4), float(ch.xp) / CharacterData.xp_to_next(ch.level), UiStyle.BRASS)
	if not touch:
		_hotbar(p, Vector2(s.x * 0.5 - 5 * 33, s.y - 78))
		_text(Vector2(s.x * 0.5 + 190, s.y - 42), "%s  Flask x%d" % [Settings.binding_label(&"flask"), ch.flasks], 16)
	if p.cast_fraction > 0.0:
		_bar(Rect2(s.x * 0.5 - 110, s.y - 106, 220, 7), p.cast_fraction, UiStyle.VERDIGRIS)
	if p.draw_fraction > 0.0:
		draw_arc(s * 0.5, lerpf(34.0, 9.0, p.draw_fraction), 0, TAU, 32, Color(UiStyle.BONE, 0.8), 2.0, true)
	if is_instance_valid(p.interact_target) and p.interact_target.has_method(&"prompt"):
		var key := "" if touch else "[%s]  " % Settings.binding_label(&"interact")
		_text(Vector2(s.x * 0.5, s.y * 0.7), key + p.interact_target.prompt(), 20, UiStyle.BONE, true)
	_enemies(p)
	if is_instance_valid(_boss) and Combatant.of(_boss):
		var b := Combatant.of(_boss)
		_text(Vector2(s.x * 0.5, 40 if touch else s.y - 138), _boss_title, 22, UiStyle.BONE, true)
		_bar(Rect2(s.x * 0.5 - 280, 50 if touch else s.y - 130, 560, 12), b.health / b.max_health(), Color("8f2a24"))
	_hit_numbers()


func _bar(r: Rect2, f: float, color: Color, lag := 0.0) -> void:
	draw_rect(r.grow(2), Color(UiStyle.INK, 0.85))
	if lag > f:
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(lag, 0, 1), r.size.y)), Color("d9b36a"))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(f, 0, 1), r.size.y)), color)
	draw_rect(r.grow(2), Color(UiStyle.BRASS, 0.5), false, 1.0)


func _text(at: Vector2, text: String, px: int, color := UiStyle.BONE, centred := false) -> void:
	if centred:
		at.x -= _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(UiStyle.INK, color.a * 0.85))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _hotbar(p: Variant, at: Vector2) -> void:
	for i in CharacterData.HOTBAR_SIZE:
		var r := Rect2(at + Vector2(i * 66, 0), Vector2(58, 58))
		draw_ability(self, r, p.ability_state(i), _font)
		_text(r.position + Vector2(4, 14), Settings.binding_label(StringName("ability_%d" % (i + 1))), 12, UiStyle.DIM)


## Shared with the touch buttons.
static func draw_ability(on: CanvasItem, r: Rect2, st: Dictionary, font: Font) -> void:
	on.draw_rect(r, Color(UiStyle.INK, 0.85))
	if not st.is_empty():
		var ready: bool = st.left <= 0.0 and st.affordable
		var words := String(st.name).split(" ")
		for i in mini(2, words.size()):
			on.draw_string(font, r.position + Vector2(3, r.size.y * 0.55 + i * 13), words[i].left(9), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 6, 11, UiStyle.BONE if ready else UiStyle.DIM)
		if st.left > 0.0 and st.total > 0.0:
			var f := clampf(float(st.left) / float(st.total), 0, 1)
			on.draw_rect(Rect2(r.position + Vector2(0, r.size.y * (1 - f)), Vector2(r.size.x, r.size.y * f)), Color(0, 0, 0, 0.6))
			on.draw_string(font, r.position + Vector2(0, r.size.y * 0.4), "%.0f" % ceilf(st.left), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color.WHITE)
	on.draw_rect(r, UiStyle.VERDIGRIS if st.get("active", false) else Color(UiStyle.BRASS, 0.7), false, 1.5)


func _enemies(p: Variant) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for e in CombatDirector.instance().enemies:
		if not is_instance_valid(e) or e.combatant.dead or e.combatant.team == 0 or e == _boss:
			continue
		var locked: bool = p.lock_target == e.combatant
		var d: float = e.global_position.distance_to(p.global_position)
		if d > 30.0 or not (locked or e.engaged() or e.combatant.health < e.combatant.max_health()):
			continue
		var at: Vector3 = e.global_position + Vector3(0, 2.2 * e.scale_factor(), 0)
		if cam.is_position_behind(at):
			continue
		var q := cam.unproject_position(at)
		var hard: bool = e.tier != "normal"
		_bar(Rect2(q - Vector2(35, 0), Vector2(70, 6)), e.combatant.health / e.combatant.max_health(), Color("a8322a"))
		if hard or locked:
			_text(q - Vector2(0, 8), "%s  %d" % [e.display_name, e.level], 14, UiStyle.BRASS if hard else UiStyle.BONE, true)
		if locked:
			draw_circle(cam.unproject_position(e.global_position + Vector3(0, 1.1 * e.scale_factor(), 0)), 4.0, Color(UiStyle.BONE, 0.9))


func _hit_numbers() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for h in _hits:
		var at: Vector3 = h.pos + Vector3(0, h.age * 1.1, 0)
		if not cam.is_position_behind(at):
			_text(cam.unproject_position(at), h.text, h.size, Color(h.color, 1.0 - smoothstep(0.5, 0.9, h.age)), true)
