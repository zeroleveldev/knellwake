class_name Hud
extends Control
## Arranges the HUD parts and feeds them once a frame. Each part redraws only when what it shows has changed.

var parts: Array[HudPart] = []
var vitals := HudParts.Vitals.new()
var statuses := HudParts.Statuses.new()
var companions := HudParts.Companions.new()
var compass := HudParts.Compass.new()
var tracker := HudParts.Tracker.new()
var loot := HudParts.LootFeed.new()
var boss := HudParts.BossBar.new()
var prompt := HudParts.Prompt.new()
var aim := HudParts.Aim.new()
var foes := HudParts.Foes.new()
var numbers := HudParts.Numbers.new()
var experience := HudParts.Experience.new()
var banner := HudParts.Banner.new()
var frames := HudParts.Frames.new()
var danger := HudParts.Danger.new()
var bar: Array[HudSlot] = []
var cost_usec := 0 ## time the last update took, for the performance test


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	parts = [danger, foes, numbers, vitals, statuses, companions, compass, tracker, loot, boss, aim, prompt, experience, banner, frames]
	for i in CharacterData.HOTBAR_SIZE:
		bar.append(HudSlot.make(StringName("ability_%d" % (i + 1))))
	bar.append(HudSlot.make(&"flask"))
	parts.append_array(bar)
	for p in parts:
		add_child(p)
	resized.connect(arrange)
	Settings.changed.connect(func(_k: StringName) -> void: arrange())
	arrange()


func arrange() -> void:
	var s := size
	var touch := Settings.is_touch()
	var small := UiStyle.compact
	var w := 210.0 if small else 300.0
	for p: HudPart in [foes, numbers, aim, danger]:
		_place(p, Rect2(Vector2.ZERO, s))
	_place(vitals, Rect2(14, 12, w + 60, 92))
	var y := 88.0 if small else 104.0
	_place(statuses, Rect2(14, y, 300, 36))
	_place(companions, Rect2(14, y + 42, 190, 90))
	var cw := clampf(s.x * 0.34, 260.0, 460.0)
	_place(compass, Rect2((s.x - cw) * 0.5, 8, cw, 62))
	var tw := 230.0 if small else 300.0
	tracker.limit = 1 if small else 3
	_place(tracker, Rect2(s.x - tw - 14, 66 if touch else 16, tw, 60 if small else 260))
	loot.upward = not small
	_place(loot, Rect2(14, y + 84, 260, 70) if small else Rect2(14, s.y - 250, 320, 220))
	if touch:
		loot.upward = false
		_place(loot, Rect2(14, y + 84, 260, 110))
	var bw := minf(560.0, s.x * 0.5)
	_place(boss, Rect2((s.x - bw) * 0.5, 60, bw, 44) if touch or small else Rect2((s.x - bw) * 0.5, s.y - 158, bw, 44))
	_place(prompt, Rect2(s.x * 0.5 - 260, s.y * (0.6 if touch else 0.7), 520, 34))
	_place(experience, Rect2(0, s.y - 24, s.x, 24))
	_place(banner, Rect2(0, s.y * 0.2, s.x, 170))
	_place(frames, Rect2(s.x - 90, s.y - 30, 80, 22))
	var side := 60.0
	var x := s.x * 0.5 - (6 * (side + 8) + 4) * 0.5
	for i in bar.size():
		_place(bar[i], Rect2(x + i * (side + 8) + (12 if i == 5 else 0), s.y - side - 16, side, side))
		bar[i].visible = not touch


static func _place(p: Control, r: Rect2) -> void:
	p.position = r.position
	p.size = r.size
	p.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(Game.player) or Game.character == null:
		return
	var t := Time.get_ticks_usec()
	for p in parts:
		if p.visible:
			p.tick(Game.player, delta)
	cost_usec = Time.get_ticks_usec() - t
