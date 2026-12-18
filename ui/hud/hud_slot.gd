class_name HudSlot
extends HudPart
## One action on the HUD: an ability, the flask or any touch button. Square on the desktop bar, round under a thumb.
## The picture and the cooldown over it are separate, so a running cooldown does not redraw the icon.

const GLYPHS := {&"light_attack": "swing", &"heavy_attack": "heavy", &"dodge": "dodge", &"block": "shield", &"jump": "jump", &"flask": "flask", &"lock_on": "target", &"mount": "horse"}
var action := &""
var slot := -1 ## ability slot, or -1
var circular := false
var held := false
var _over := Cover.new()
var _state := {}
var _flash := 0.0


func _ready() -> void:
	_over.slot = self
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_over)


static func make(p_action: StringName, p_circular := false) -> HudSlot:
	var s := HudSlot.new()
	s.action = p_action
	s.circular = p_circular
	if String(p_action).begins_with("ability_"):
		s.slot = String(p_action).right(1).to_int() - 1
	return s


func key(p: Player) -> Variant:
	if slot >= 0:
		_state = p.ability_state(slot)
		if _state.is_empty():
			return held
		return hash([_state.id, _state.left <= 0.0 or _state.charges > 0, _state.affordable, _state.active, held, size.x])
	if action == &"flask":
		return hash([Game.character.flasks, held, size.x])
	if action == &"mount":
		return hash([Game.character.mounts.size(), held, p.is_mounted(), size.x])
	return hash([held, size.x, action == &"lock_on" and p.lock_target != null])


func tick(p: Player, delta: float) -> void:
	super(p, delta)
	_flash = maxf(0.0, _flash - delta * 2.5)
	_over.follow(_state, _flash)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var edge := Color(UiStyle.BRASS, 0.85)
	if circular and (slot >= 0 and _state.is_empty() or action == &"mount" and Game.character.mounts.is_empty()):
		return
	if circular:
		draw_circle(size * 0.5, size.x * 0.5, Color("1c3a35", 0.85) if held else Color(UiStyle.INK, 0.62), true, -1.0, true)
	else:
		draw_rect(r, Color(UiStyle.INK, 0.8))
	if slot >= 0:
		if not _state.is_empty():
			var a := DB.ability(_state.id)
			var usable: bool = _state.affordable
			var c: Color = Fx.COLORS.get(StringName(a.damage_type), UiStyle.BONE)
			if circular:
				draw_circle(size * 0.5, size.x * 0.5 - 2.0, Color(c.darkened(0.55), 0.5 if usable else 0.2), true, -1.0, true)
				var id := String(a.id)
				Glyph.draw(self, "crescent_cut" if id == "crescent" else id, r.grow(-size.x * 0.21), UiStyle.BONE if usable else UiStyle.DIM.darkened(0.35), c if usable else c.darkened(0.5), c.darkened(0.85))
			else:
				AbilityText.paint(self, r, a, 1.0 if usable else 0.45)
			if _state.active:
				edge = UiStyle.VERDIGRIS
	else:
		var lit := true
		if action == &"flask":
			lit = Game.character.flasks > 0
		Glyph.draw(self, GLYPHS.get(action, "star"), r.grow(-size.x * 0.24), UiStyle.BONE if lit else Color(UiStyle.DIM, 0.4), Color("e0574a") if action == &"flask" and lit else UiStyle.VERDIGRIS)
		if action == &"lock_on" and Game.player.lock_target != null or action == &"mount" and Game.player.is_mounted():
			edge = UiStyle.VERDIGRIS
	if circular:
		draw_arc(size * 0.5, size.x * 0.5 - 1.0, 0, TAU, 40, edge, 2.0, true)
	else:
		draw_rect(r, edge, false, 1.5)
		words(Vector2(4, 15), Settings.binding_label(action), 14, UiStyle.BONE)
	if action == &"flask":
		words(Vector2(size.x * (0.82 if circular else 0.96), size.y - 4), str(Game.character.flasks), 17, UiStyle.BONE, 1 if circular else 2)


class Cover extends Control:
	var slot: HudSlot
	var _k := 0
	var _left := 0.0
	var _fraction := 0.0
	var _charges := 1
	var _max := 1
	var _shine := 0.0
	var _was := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func follow(st: Dictionary, _f: float) -> void:
		_left = float(st.get("left", 0.0))
		_fraction = float(st.get("fraction", 0.0))
		_charges = int(st.get("charges", 1))
		_max = int(st.get("max_charges", 1))
		var busy := _left > 0.0
		if _was and not busy:
			_shine = 1.0
		_was = busy
		_shine = maxf(0.0, _shine - get_process_delta_time() * 3.0)
		var k := hash([ceili(_fraction * 60.0), ceili(_left) if _left > 3.0 else ceili(_left * 10.0), _charges, _max, ceili(_shine * 12.0)])
		if k != _k:
			_k = k
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		if _left > 0.0:
			var empty := _charges <= 0
			var shade := Color(0.02, 0.025, 0.035, 0.68 if empty else 0.3)
			if slot.circular:
				var pts := PackedVector2Array([c])
				var n := maxi(2, ceili(32.0 * _fraction))
				for i in n + 1:
					pts.append(c + Vector2.from_angle(-PI * 0.5 - TAU * _fraction * i / n) * (size.x * 0.5 - 2.0))
				if _fraction > 0.01:
					draw_colored_polygon(pts, shade)
			else:
				draw_rect(Rect2(0, size.y * (1.0 - _fraction), size.x, size.y * _fraction), shade)
			if empty:
				HudPart.put(self, c + Vector2(0, 8), "%d" % ceili(_left) if _left > 3.0 else "%.1f" % _left, 22, Color.WHITE, 1)
		if _max > 1:
			HudPart.put(self, Vector2(size.x - 4, size.y - 4) if not slot.circular else Vector2(size.x * 0.8, size.y - 2), str(_charges), 15, UiStyle.VERDIGRIS, 2)
		if _shine > 0.0:
			if slot.circular:
				draw_arc(c, size.x * 0.5 - 1.0, 0, TAU, 40, Color(1, 1, 1, _shine), 3.0, true)
			else:
				draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, _shine), false, 3.0)
