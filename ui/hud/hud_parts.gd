class_name HudParts
extends RefCounted
## The pieces of the HUD. Positions are local to each part; Hud.arrange() decides where they go.


## Health, resource, stamina, level, ward.
class Vitals extends HudPart:
	var lag := 1.0

	func key(p: Player) -> Variant:
		var c := p.combatant
		return hash([ceili(c.health), roundi(c.max_health()), roundi(p.resource), roundi(p.max_resource()), roundi(p.stamina), p.exhausted, Game.character.level, ceili(lag * 200.0), roundi(p.flags.ward), size.x])

	func tick(p: Player, delta: float) -> void:
		var f := p.combatant.health / p.combatant.max_health()
		lag = f if f > lag else move_toward(lag, f, delta * 0.35)
		super(p, delta)

	func _draw() -> void:
		var p: Player = Game.player
		var c := p.combatant
		var w := size.x - 60.0
		var x := 54.0
		var small := UiStyle.compact
		# level in a bell-shaped frame
		draw_circle(Vector2(22, 26), 23, Color(UiStyle.INK, 0.88), true, -1.0, true)
		draw_arc(Vector2(22, 26), 22, 0, TAU, 40, Color(UiStyle.BRASS, 0.8), 2.0, true)
		words(Vector2(22, 34), str(Game.character.level), 22, UiStyle.BONE, 1)
		var h := 17.0 if small else 20.0
		HudPart.bar(self, Rect2(x, 4, w, h), c.health / c.max_health(), Color("a8322a"), lag)
		if p.flags.ward > 0.5:
			draw_rect(Rect2(x, 4, w * clampf(p.flags.ward / c.max_health(), 0, 1), 5), Color("bfe9ff"))
		words(Vector2(x + w * 0.5, 4 + h - 4), "%d / %d" % [ceili(c.health), roundi(c.max_health())], 14, Color.WHITE, 1)
		var res: Dictionary = DB.cls(Game.character.cls).resource
		var y := 4 + h + 7
		HudPart.bar(self, Rect2(x, y, w * 0.86, 12), p.resource / maxf(1.0, p.max_resource()), res.color)
		words(Vector2(x + w * 0.43, y + 12), "%d" % roundi(p.resource), 14, Color.WHITE, 1)
		HudPart.bar(self, Rect2(x, y + 19, w * 0.86, 7), p.stamina / maxf(1.0, p.max_stamina()), Color("6b5a34") if p.exhausted else Color("c4ae52"))


## Afflictions and blessings with the time they have left.
class Statuses extends HudPart:
	var _rows: Array[Dictionary] = []

	func key(p: Player) -> Variant:
		if p.combatant.statuses.is_empty() and p.stats.buffs.is_empty():
			_rows.clear()
			return 0
		_rows = BuffInfo.list(p)
		var k: Array = []
		for r in _rows:
			k.append(r.id)
			k.append(r.stacks)
			k.append(_left(r.time))
		return hash(k)

	static func _left(t: float) -> String:
		if t == INF:
			return ""
		return "%dm" % ceili(t / 60.0) if t > 99.0 else str(ceili(t))

	func _draw() -> void:
		var x := 0.0
		for r in _rows.slice(0, 8):
			var box := Rect2(x, 0, 30, 30)
			draw_rect(box, Color("141e1b", 0.9) if r.good else Color("2a1110", 0.9))
			Glyph.draw(self, r.icon, box.grow(-5), r.color, UiStyle.BONE)
			draw_rect(box, r.color if not r.good else Color(r.color, 0.7), false, 1.5)
			if r.stacks > 1:
				words(Vector2(x + 29, 12), str(r.stacks), 14, Color.WHITE, 2)
			words(Vector2(x + 15, 39), _left(r.time), 14, UiStyle.BONE, 1)
			x += 37.0


## Hawks, posts, beasts and escorts on the player's side.
class Companions extends HudPart:
	var _rows: Array = []
	var _wait := 0.0

	func tick(p: Player, delta: float) -> void:
		_wait -= delta
		if _wait <= 0.0:
			_wait = 0.15
			_rows.clear()
			for e in CombatDirector.instance().enemies:
				if is_instance_valid(e) and e.combatant.team == 0 and not e.combatant.dead and _rows.size() < 3:
					_rows.append([e.display_name, snappedf(e.combatant.health / e.combatant.max_health(), 0.02), ceili(e.life_left) if e.life_left < 1000.0 else -1])
		super(p, delta)

	func key(_p: Player) -> Variant:
		return hash(_rows)

	func _draw() -> void:
		var y := 0.0
		for r: Array in _rows:
			words(Vector2(0, y + 13), r[0], 14)
			if r[2] >= 0:
				words(Vector2(168, y + 13), "%d s" % r[2], 14, UiStyle.DIM, 2)
			HudPart.bar(self, Rect2(2, y + 18, 164, 4), r[1], Color("5fa86a"))
			y += 29.0


## A strip of headings with nearby places and quest marks.
class Compass extends HudPart:
	const VIEW := PI * 0.75
	const NEAR := 420.0
	var marks: Array[Dictionary] = []
	var _wait := 0.0
	var _yaw := 0.0

	func _init() -> void:
		super()
		clip_contents = false
		Events.quest_updated.connect(func(_q: StringName) -> void: _wait = 0.0)
		Events.location_discovered.connect(func(_i: String, _t: String) -> void: _wait = 0.0)

	func tick(p: Player, delta: float) -> void:
		_yaw = p.camera.yaw
		_wait -= delta
		if _wait <= 0.0:
			_wait = 1.0
			_collect()
		super(p, delta)

	func key(_p: Player) -> Variant:
		var at := QuestView.here()
		return Vector4(roundi(_yaw * 220.0), roundi(at.x * 0.4), roundi(at.y * 0.4), marks.size())

	func _collect() -> void:
		marks.clear()
		if not is_instance_valid(Game.world) or not Game.world is World:
			return
		var here := QuestView.here()
		for s: Dictionary in Game.world.plan.sites:
			if here.distance_to(s.pos) < NEAR and MapData.is_discovered(s):
				marks.append({"pos": s.pos, "glyph": String(s.kind), "color": UiStyle.VERDIGRIS if MapData.bell_rung(s) else UiStyle.DIM, "quest": false})
		for id in QuestView.tracked(Game.character).slice(0, 4):
			for m in QuestView.marks(Game.character, id):
				marks.append({"pos": m.pos, "glyph": "ask" if m.ready else "quest", "color": QuestView.color(QuestLog.quest(Game.character, id)), "quest": true})

	func _draw() -> void:
		var mid := size.x * 0.5
		draw_rect(Rect2(0, 0, size.x, 22), Color(UiStyle.INK, 0.6))
		draw_line(Vector2(0, 22), Vector2(size.x, 22), Color(UiStyle.BRASS, 0.5), 1.0)
		var f := HudPart.font()
		for i in 24:
			var a := i * TAU / 24.0
			var x := _x(a)
			if x == INF:
				continue
			if i % 3 == 0:
				var name_: String = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][i / 3]
				draw_string(f, Vector2(x - 20, 17), name_, HORIZONTAL_ALIGNMENT_CENTER, 40, 16 if i % 6 == 0 else 13, UiStyle.BONE if i % 6 == 0 else UiStyle.DIM)
			else:
				draw_line(Vector2(x, 14), Vector2(x, 21), Color(UiStyle.DIM, 0.5), 1.0)
		var here := QuestView.here()
		var said := false
		# Places first, quest marks over them.
		for pass_ in 2:
			for m in marks:
				if m.quest != (pass_ == 1):
					continue
				var to: Vector2 = m.pos - here
				var d := to.length()
				if d < 6.0:
					continue
				var x := _x(atan2(to.x, -to.y))
				if x == INF:
					if not m.quest:
						continue
					# keep quest marks at the edge they lie towards
					x = 10.0 if wrapf(atan2(to.x, -to.y) + _yaw, -PI, PI) < 0.0 else size.x - 10.0
				var s := 18.0 if m.quest else lerpf(17.0, 12.0, d / NEAR)
				var y := 33.0
				draw_circle(Vector2(x, y), s * 0.62, Color(UiStyle.INK, 0.8))
				Glyph.draw(self, m.glyph, Rect2(x - s * 0.5, y - s * 0.5, s, s), m.color, UiStyle.BONE)
				if m.quest and not said:
					said = true
					HudPart.put(self, Vector2(clampf(x, 26, size.x - 26), 58), MapScreen.distance(m.pos), 14, m.color, 1)
		draw_colored_polygon(PackedVector2Array([Vector2(mid - 5, 0), Vector2(mid + 5, 0), Vector2(mid, 7)]), UiStyle.VERDIGRIS)

	## Screen x of a heading (0 north, clockwise), or INF outside the strip.
	func _x(heading: float) -> float:
		var d := wrapf(heading + _yaw, -PI, PI)
		return INF if absf(d) > VIEW * 0.5 else size.x * (0.5 + d / VIEW)


## Tracked quests with their open objectives.
class Tracker extends HudPart:
	var limit := 3
	var _lines: Array = [] ## [text, size, color]
	var _dirty := true

	func _init() -> void:
		super()
		Events.quest_updated.connect(func(_q: StringName) -> void: _dirty = true)
		Events.quest_completed.connect(func(_q: StringName) -> void: _dirty = true)
		Game.state_changed.connect(func(_s: int) -> void: _dirty = true)
		resized.connect(func() -> void: _dirty = true)

	func tick(_p: Player, _delta: float) -> void:
		if not _dirty:
			return
		_dirty = false
		_lines.clear()
		var c := Game.character
		for id in QuestView.tracked(c).slice(0, limit):
			var q := QuestLog.quest(c, id)
			_lines.append([q.name, 16, QuestView.color(q)])
			if QuestLog.state(c, id) == "ready":
				_add("Return to " + QuestView.giver_line(q), UiStyle.VERDIGRIS)
				continue
			var shown := 0
			for o: Dictionary in QuestLog.visible_objectives(c, id):
				if QuestLog.is_open(c, id, o) and shown < (1 if limit == 1 else 3):
					shown += 1
					_add(QuestView.objective_line(c, id, o), UiStyle.BONE)
		queue_redraw()

	func _add(text: String, color: Color) -> void:
		# Wrapped here once, so drawing is only drawing.
		var line := ""
		for w in text.split(" ", false):
			if HudPart.font().get_string_size(line + " " + w, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > size.x and line != "":
				_lines.append([line, 15, color])
				line = w
			else:
				line = w if line == "" else line + " " + w
		_lines.append([line, 15, color])

	func _draw() -> void:
		var y := 0.0
		for l: Array in _lines:
			y += 24.0 if l[1] == 16 else 19.0
			words(Vector2(size.x, y - 4.0), l[0], l[1], l[2], 2)


## What was picked up, stacked and fading.
class LootFeed extends HudPart:
	const LIFE := 4.5
	const LINE := 25.0
	var upward := true
	var rows: Array[Dictionary] = []

	func _init() -> void:
		super()
		Events.item_looted.connect(add)

	func add(item: Dictionary) -> void:
		if Loot.RARITIES.find(StringName(item.get("rarity", &"common"))) >= 3:
			Sfx.play(&"pickup_rare")
		for r in rows:
			if r.item.base == item.base and r.name == item.get("name", "") and r.age < LIFE - 0.6 and int(item.get("qty", 1)) + r.qty > 1 and String(ItemText.base(item).slot) == "":
				r.qty += int(item.get("qty", 1))
				r.age = 0.0
				return
		rows.push_front({"item": item, "name": item.get("name", ""), "qty": int(item.get("qty", 1)), "age": 0.0})
		if rows.size() > int(size.y / LINE):
			rows.pop_back()

	func tick(p: Player, delta: float) -> void:
		for r in rows:
			r.age += delta
		while not rows.is_empty() and rows.back().age > LIFE:
			rows.pop_back()
		super(p, delta)

	func key(_p: Player) -> Variant:
		if rows.is_empty():
			return 0
		var k: Array = []
		for r in rows:
			k.append(r.qty)
			k.append(1 if r.age < LIFE - 0.6 and r.age > 0.25 else r.age)
		return hash(k)

	func _draw() -> void:
		for i in rows.size():
			var r := rows[i]
			var a := smoothstep(0.0, 0.25, r.age) * (1.0 - smoothstep(LIFE - 0.6, LIFE, r.age))
			var y := size.y - (i + 1) * LINE if upward else i * LINE
			var x := -14.0 * (1.0 - smoothstep(0.0, 0.25, r.age))
			var c := Color(ItemText.color(r.item), a)
			var b := ItemText.base(r.item)
			draw_rect(Rect2(x, y + 1, 22, 22), Color(UiStyle.INK, 0.8 * a))
			Glyph.draw(self, ItemSlot.icon_of(b), Rect2(x + 3, y + 4, 16, 16), c, Color(UiStyle.BRASS, a), Color(UiStyle.INK, a))
			words(Vector2(x + 28, y + 18), String(r.name) + (" x%d" % r.qty if r.qty > 1 else ""), 16, c)


class BossBar extends HudPart:
	var boss: Node3D
	var title := ""
	var lag := 1.0

	func _init() -> void:
		super()
		Events.boss_engaged.connect(func(b: Node3D, t: String) -> void:
			boss = b
			title = t
			lag = 1.0)
		Events.boss_disengaged.connect(func(_b: Node3D) -> void: boss = null)

	func tick(p: Player, delta: float) -> void:
		if is_instance_valid(boss) and Combatant.of(boss):
			var c := Combatant.of(boss)
			lag = move_toward(lag, c.health / c.max_health(), delta * 0.2)
		super(p, delta)

	func key(_p: Player) -> Variant:
		if not is_instance_valid(boss) or Combatant.of(boss) == null:
			return 0
		var c := Combatant.of(boss)
		return hash([title, ceili(c.health / c.max_health() * 600.0), ceili(lag * 300.0), c.statuses.keys(), size.x])

	func _draw() -> void:
		if not is_instance_valid(boss):
			return
		var c := Combatant.of(boss)
		words(Vector2(size.x * 0.5, 18), title, 20, UiStyle.BONE, 1)
		var r := Rect2(2, 26, size.x - 4, 12)
		HudPart.bar(self, r, c.health / c.max_health(), Color("8f2a24"), lag)
		if boss is Boss:
			for m in (boss as Boss).phase_marks():
				draw_line(Vector2(r.position.x + r.size.x * m, r.position.y - 3), Vector2(r.position.x + r.size.x * m, r.end.y + 3), UiStyle.BRASS, 2.0)
		var x := size.x - 18.0
		for s: StringName in c.statuses:
			Glyph.draw(self, String(s), Rect2(x, 2, 18, 18), BuffInfo.STATUS[s][2], UiStyle.BONE)
			x -= 22.0


## What the interact key would do.
class Prompt extends HudPart:
	var _text := ""

	func key(p: Player) -> Variant:
		_text = p.interact_target.prompt() if is_instance_valid(p.interact_target) and p.interact_target.has_method(&"prompt") else ""
		return _text

	func _draw() -> void:
		if _text == "":
			return
		var mid := size.x * 0.5
		var f := HudPart.font()
		var w := f.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		if Settings.is_touch():
			draw_rect(Rect2(mid - w * 0.5 - 12, 2, w + 24, 30), Color(UiStyle.INK, 0.75))
			words(Vector2(mid, 24), _text, 19, UiStyle.BONE, 1)
			return
		var label := Settings.binding_label(&"interact")
		var kw := maxf(28.0, f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 14)
		var x := mid - (w + kw + 10) * 0.5
		draw_rect(Rect2(x - 10, 0, w + kw + 30, 34), Color(UiStyle.INK, 0.75))
		draw_rect(Rect2(x, 4, kw, 26), Color("2c313e"))
		draw_rect(Rect2(x, 4, kw, 26), UiStyle.BRASS, false, 1.0)
		draw_string(f, Vector2(x, 23), label, HORIZONTAL_ALIGNMENT_CENTER, kw, 17, Color.WHITE)
		words(Vector2(x + kw + 10, 24), _text, 19)


## Cast bar and bow reticle.
class Aim extends HudPart:
	func key(p: Player) -> Variant:
		return Vector2i(roundi(p.cast_fraction * 110.0), roundi(p.draw_fraction * 60.0))

	func _draw() -> void:
		var p: Player = Game.player
		if p.cast_fraction > 0.0:
			HudPart.bar(self, Rect2(size.x * 0.5 - 110, size.y * (0.66 if Settings.is_touch() else 0.8), 220, 8), p.cast_fraction, UiStyle.VERDIGRIS)
		if p.draw_fraction > 0.0:
			draw_arc(size * 0.5, lerpf(34.0, 9.0, p.draw_fraction), 0, TAU, 32, Color(UiStyle.BONE, 0.85), 2.0, true)
			draw_circle(size * 0.5, 1.5, UiStyle.BONE)


## Health bars over enemies, the lock-on mark, and loot waiting for a key.
class Foes extends HudPart:
	var _was := false

	func tick(p: Player, _delta: float) -> void:
		var any := p.lock_target != null
		for e in CombatDirector.instance().enemies:
			if is_instance_valid(e) and _shown(p, e):
				any = true
				break
		if any or _was:
			queue_redraw()
		_was = any

	static func _shown(p: Player, e: Enemy) -> bool:
		if e.combatant.dead or e.combatant.team == 0 or e is Boss:
			return false
		return e.global_position.distance_squared_to(p.global_position) < 900.0 and (p.lock_target == e.combatant or e.engaged() or e.combatant.health < e.combatant.max_health())

	func _draw() -> void:
		var p: Player = Game.player
		var cam := get_viewport().get_camera_3d()
		if cam == null or not is_instance_valid(p):
			return
		for e in CombatDirector.instance().enemies:
			if not is_instance_valid(e):
				continue
			var locked := p.lock_target == e.combatant
			if locked and not cam.is_position_behind(e.global_position):
				var q := cam.unproject_position(e.global_position + Vector3(0, 1.1 * e.scale_factor(), 0)) - global_position
				for k in 4:
					var d := Vector2.from_angle(PI * 0.25 + k * PI * 0.5)
					draw_line(q + d * 8.0, q + d * 15.0, UiStyle.BONE, 2.0, true)
				draw_circle(q, 3.0, UiStyle.VERDIGRIS)
			if not _shown(p, e):
				continue
			var at := e.global_position + Vector3(0, 2.2 * e.scale_factor(), 0)
			if cam.is_position_behind(at):
				continue
			var s := cam.unproject_position(at) - global_position
			var hard := e.tier != "normal"
			var w := 92.0 if hard else 66.0
			HudPart.bar(self, Rect2(s - Vector2(w * 0.5, 0), Vector2(w, 7 if hard else 5)), e.combatant.health / e.combatant.max_health(), Color("b5382f"))
			if e.max_shield > 0.0 and e.shield > 0.0:
				draw_rect(Rect2(s - Vector2(w * 0.5, 4), Vector2(w * e.shield / e.max_shield, 3)), Color("bfe9ff"))
			if hard or locked:
				words(s - Vector2(0, 9), "%s  %d" % [e.display_name, e.level], 15, UiStyle.BRASS if hard else (UiStyle.BAD if e.level >= Game.character.level + 4 else UiStyle.BONE), 1)
			var x := s.x - w * 0.5
			for st: StringName in e.combatant.statuses:
				Glyph.draw(self, String(st), Rect2(x, s.y + 9, 14, 14), BuffInfo.STATUS[st][2], UiStyle.BONE)
				x += 17.0


## Damage numbers: they pop, drift apart and fade. Damage over time gathers into one number for each target.
class Numbers extends HudPart:
	const MOST := 28
	var hits: Array[Dictionary] = []

	func _init() -> void:
		super()
		Events.damage_dealt.connect(_on_damage)

	func _on_damage(target: Node3D, info: DamageInfo, amount: float, result: int) -> void:
		if not bool(Settings.get_value(&"damage_numbers")) or target == null or Game.state != Game.State.PLAYING or not is_visible_in_tree():
			return
		var mine := target == Game.player
		if not mine and not info.is_player_owned or result == DamageInfo.Result.IGNORED:
			return
		var text := UiStyle.number(amount)
		match result:
			DamageInfo.Result.PARRIED: text = "Parry"
			DamageInfo.Result.BLOCKED: text = "Block" if amount < 0.5 else text
			DamageInfo.Result.EVADED: text = "Dodged"
		if amount < 0.5 and text == "0":
			return
		var color: Color = Color("ff6a5a") if mine else Fx.COLORS.get(info.type, UiStyle.BONE)
		if info.is_dot:
			for h in hits:
				if h.dot == target.get_instance_id() and h.type == info.type and h.age < 0.7:
					h.sum += amount
					h.text = UiStyle.number(h.sum)
					h.age = minf(h.age, 0.12)
					return
		if hits.size() >= MOST:
			hits.pop_front()
		var size_ := 16 if info.is_dot else (21 if mine else 22)
		if info.is_crit:
			size_ = 32
		var tall: float = 1.9 if mine or not target is Actor else (target as Actor).height + 0.2
		hits.append({"pos": target.global_position + Vector3(0, tall, 0), "drift": Vector2(randf_range(-34, 34), randf_range(-52, -34)), "text": text + ("!" if info.is_crit else ""), "color": color, "age": 0.0, "size": size_,
			"dot": target.get_instance_id() if info.is_dot else 0, "type": info.type, "sum": amount})

	func tick(_p: Player, delta: float) -> void:
		if hits.is_empty():
			return
		for h in hits:
			h.age += delta
		hits = hits.filter(func(h: Dictionary) -> bool: return h.age < 1.0)
		queue_redraw()

	func _draw() -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		for h in hits:
			if cam.is_position_behind(h.pos):
				continue
			var t: float = h.age
			var at: Vector2 = cam.unproject_position(h.pos) - global_position + h.drift * (1.0 - pow(1.0 - minf(1.0, t * 1.3), 3.0))
			var pop := 1.0 + 0.55 * (1.0 - smoothstep(0.0, 0.16, t)) if h.size > 20 else 1.0
			draw_set_transform(at, 0.0, Vector2.ONE * pop)
			HudPart.put(self, Vector2.ZERO, h.text, h.size, Color(h.color, 1.0 - smoothstep(0.6, 1.0, t)), 1, 6)
		draw_set_transform(Vector2.ZERO)


## The line along the bottom edge, and a word when something is waiting to be spent.
class Experience extends HudPart:
	func key(_p: Player) -> Variant:
		var c := Game.character
		return hash([c.xp, c.level, c.talent_points_free(), size.x])

	func _draw() -> void:
		var c := Game.character
		if c.level < CharacterData.MAX_LEVEL:
			draw_rect(Rect2(0, size.y - 5, size.x, 5), Color(UiStyle.INK, 0.8))
			draw_rect(Rect2(0, size.y - 4, size.x * float(c.xp) / CharacterData.xp_to_next(c.level), 4), UiStyle.BRASS)
			for i in range(1, 10):
				draw_rect(Rect2(size.x * i / 10.0, size.y - 4, 1, 4), UiStyle.INK)
		var free := c.talent_points_free()
		if free > 0 and not Settings.is_touch():
			words(Vector2(14, size.y - 10), "%d talent %s  [%s]" % [free, "point" if free == 1 else "points", Settings.binding_label(&"talents")], 15, UiStyle.VERDIGRIS)


## Large moments, one after another: a new level, a new land, a place found.
class Banner extends HudPart:
	var queue: Array[Dictionary] = [] ## {title, text, color, glyph, time, big}
	var _t := 0.0

	func push(title: String, text := "", color := UiStyle.BONE, glyph := "", time := 3.4, big := false) -> void:
		if not queue.any(func(q: Dictionary) -> bool: return q.title == title):
			queue.append({"title": title, "text": text, "color": color, "glyph": glyph, "time": time, "big": big})

	func tick(_p: Player, delta: float) -> void:
		if queue.is_empty():
			return
		_t += delta
		# Something else is waiting: do not linger.
		if _t > queue[0].time * (0.75 if queue.size() > 1 else 1.0):
			queue.pop_front()
			_t = 0.0
		queue_redraw()

	func _draw() -> void:
		if queue.is_empty():
			return
		var q := queue[0]
		var a := smoothstep(0.0, 0.35, _t) * (1.0 - smoothstep(q.time - 0.6, q.time, _t))
		var mid := size.x * 0.5
		var px := 40 if q.big else 32
		if UiStyle.compact:
			px -= 6
		var w := maxf(260.0, HudPart.font().get_string_size(q.title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 60)
		var open := w * smoothstep(0.0, 0.5, _t)
		var y := 24.0
		if q.glyph != "":
			var s := 46.0 * (1.0 + 0.4 * (1.0 - smoothstep(0.0, 0.4, _t)))
			Glyph.draw(self, q.glyph, Rect2(mid - s * 0.5, y - s * 0.5 - 2, s, s), Color(q.color, a), Color(UiStyle.BRASS, a), Color(UiStyle.INK, a))
			y += 28.0
		draw_rect(Rect2(mid - open * 0.5, y, open, 1.5), Color(q.color, a * 0.7))
		words(Vector2(mid, y + px + 6), q.title, px, Color(q.color if q.big else UiStyle.BONE, a), 1)
		draw_rect(Rect2(mid - open * 0.5, y + px + 20, open, 1.5), Color(q.color, a * 0.7))
		if q.text != "":
			words(Vector2(mid, y + px + 44), q.text, 18, Color(UiStyle.BONE, a), 1)


class Frames extends HudPart:
	func key(_p: Player) -> Variant:
		return Engine.get_frames_per_second() if Settings.get_value(&"show_fps") else 0.0

	func _draw() -> void:
		if Settings.get_value(&"show_fps"):
			words(Vector2(size.x, 14), "%d fps" % roundi(Engine.get_frames_per_second()), 14, UiStyle.DIM, 2)


## Red edges when health is low, beating faster the worse it is.
class Danger extends HudPart:
	var _tex := TextureRect.new()
	var _beat := 0.0

	func _ready() -> void:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0.55, 0.03, 0.02, 0.0), Color(0.55, 0.03, 0.02, 0.0), Color(0.6, 0.04, 0.03, 0.9)])
		g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.06, 0.5)
		t.width = 128
		t.height = 128
		_tex.texture = t
		_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex.stretch_mode = TextureRect.STRETCH_SCALE
		_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_tex.visible = false
		add_child(_tex)

	func tick(p: Player, delta: float) -> void:
		var f := p.combatant.health / p.combatant.max_health()
		var low := f < 0.32 and not p.combatant.dead
		if not low:
			if _tex.visible:
				_tex.modulate.a = move_toward(_tex.modulate.a, 0.0, delta * 2.0)
				_tex.visible = _tex.modulate.a > 0.0
			return
		_beat += delta * lerpf(9.0, 4.5, f / 0.32)
		_tex.visible = true
		_tex.modulate.a = lerpf(0.95, 0.45, f / 0.32) * (0.72 + 0.28 * sin(_beat))
