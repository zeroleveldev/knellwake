class_name Hints
extends Control
## First-time advice. One short hint at a time, each shown once per world; remembered in Game.world_state.vars.hints.

const LIFE := 11.0
## id -> [desktop text, touch text]. {action} becomes the key bound to it.
const TEXT := {
	"move": ["Move with {move_forward} {move_left} {move_back} {move_right}. {sprint} sprints, {dodge} dodges.", "Drag on the left to move, push further to sprint. Drag on the right to look."],
	"fight": ["{light_attack} strikes, {heavy_attack} strikes hard. Guard with {block}; just before a blow lands, it parries.", "Tap the large button to strike. Hold the shield to guard; just before a blow lands, it parries."],
	"lock": ["{lock_on} keeps your eyes on one enemy.", "The target button keeps your eyes on one enemy."],
	"ability": ["Abilities are on {ability_1} to {ability_5}. Arrange them in the ability book.", "The coloured buttons are your abilities. Arrange them in the ability book."],
	"flask": ["Drink from your flask with {flask}. Ringing a Waybell fills it.", "Drink from your flask with the bottle button. Ringing a Waybell fills it."],
	"gear": ["You found equipment. Open your bag with {inventory}.", "You found equipment. Open your bag at the top right."],
	"talent": ["You have a talent point. Spend it with {talents}.", "You have a talent point. Spend it under Talents in your bag."],
	"bell": ["A rung Waybell remembers you. Stand at one and open the map with {map} to travel.", "A rung Waybell remembers you. Stand at one and open the map to travel."],
	"quest": ["Your tasks are in the journal, {journal}. Their marks show on the compass.", "Your tasks are in the journal. Their marks show on the compass."],
	"companion": ["Your companion fights on its own and draws attention away from you.", "Your companion fights on its own and draws attention away from you."],
	"mount": ["Call your mount with {mount}.", "Call your mount with the horse button."],
}
var showing := ""
var _queue: Array[String] = []
var _box := PanelContainer.new()
var _label := UiStyle.rich("", 17)
var _age := 0.0
var _wait := 1.0
var _used := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var row := UiStyle.row(8)
	_label.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(_label)
	row.add_child(IconButton.make("close", dismiss))
	_box.add_theme_stylebox_override(&"panel", UiStyle.box(Color(UiStyle.INK, 0.92), UiStyle.VERDIGRIS, 1, 6))
	_box.add_child(row)
	_box.visible = false
	add_child(_box)
	resized.connect(_place)
	Events.item_looted.connect(func(i: Dictionary) -> void:
		if Crafting.is_gear(i):
			want("gear"))
	Events.waybell_rung.connect(func(_i: String) -> void: want("bell"))
	Events.ability_used.connect(func(_s: int, _i: StringName, _c: float) -> void: _used = true)


func _place() -> void:
	var w := minf(470.0, size.x * 0.5)
	_label.custom_minimum_size.x = w - UiStyle.TOUCH - 24.0
	_box.size = Vector2(w, 0)
	_box.position = Vector2((size.x - w) * 0.5, 66) if Settings.is_touch() else Vector2(size.x - w - 14, size.y - 170)


static func seen() -> Dictionary:
	return Game.world_state.vars.get_or_add("hints", {})


func want(id: String) -> void:
	if not seen().has(id) and not id in _queue and showing != id:
		_queue.append(id)


func clear() -> void:
	_queue.clear()
	showing = ""
	_box.visible = false
	_used = false


func dismiss() -> void:
	showing = ""
	_box.visible = false
	_wait = 1.5


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(Game.player) or Game.character == null:
		return
	if showing != "" and Game.player.combatant.dead:
		dismiss()
	if showing != "":
		_age += delta
		_box.modulate.a = minf(1.0, _age * 3.0) * clampf(LIFE - _age, 0.0, 1.0)
		if _age >= LIFE:
			dismiss()
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	_look()
	if not _queue.is_empty():
		_show(_queue.pop_front())


## Situations that deserve a word.
func _look() -> void:
	var p: Player = Game.player
	want("move")
	if p.combatant.health < p.combatant.max_health() * 0.55 and Game.character.flasks > 0 and not p.combatant.dead:
		want("flask")
	for e in CombatDirector.instance().enemies:
		if is_instance_valid(e) and e.combatant.team != 0 and e.engaged():
			want("fight")
			if seen().has("fight"):
				want("lock")
				if not _used:
					want("ability")
			break
	if Game.character.talent_points_free() > 0 and not p.in_combat():
		want("talent")
	if not Game.character.quests.is_empty():
		want("quest")
	if not Game.character.mounts.is_empty() and not p.in_combat():
		want("mount")
	if p.executor and not p.executor.summons.is_empty():
		want("companion")


func _show(id: String) -> void:
	showing = id
	seen()[id] = true
	_age = 0.0
	var t: String = TEXT[id][1 if Settings.is_touch() else 0]
	for a: StringName in Settings.BINDINGS:
		t = t.replace("{%s}" % a, UiStyle.tag(Settings.binding_label(a), UiStyle.VERDIGRIS))
	_label.text = t
	_box.modulate.a = 0.0
	_box.visible = true
	_place()


func _unhandled_key_input(event: InputEvent) -> void:
	if showing != "" and event.is_pressed() and event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		dismiss()
