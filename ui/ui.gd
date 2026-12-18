class_name GameUi
extends CanvasLayer
## Everything drawn over the game. Lives for the whole session and shows parts of itself by Game.state.
## Screens stack: the tabs of the character book replace each other, anything else lies on top of what opened it.
## The game pauses while any screen is open. Open one with Events.open_screen.emit(id, payload); payloads are described in
## the first lines of each file in ui/screens/.

static var SCREENS: Dictionary[StringName, GDScript] = {
	&"inventory": InventoryScreen, &"character": CharacterScreen, &"talents": TalentScreen, &"abilities": AbilityScreen, &"journal": JournalScreen, &"map": MapScreen,
	&"vendor": VendorScreen, &"smith": SmithScreen, &"healer": HealerScreen, &"stable": StableScreen, &"board": BoardScreen, &"dialogue": DialogueScreen,
	&"settings": SettingsScreen, &"pause": PauseScreen,
}
const ALIASES := {&"stablemaster": &"stable", &"bounties": &"board", &"bounty_board": &"board", &"respec": &"healer", &"crafting": &"smith", &"skills": &"abilities", &"read": &"dialogue", &"shop": &"vendor"}
const HOTKEYS: Array[StringName] = [&"inventory", &"talents", &"journal", &"map", &"character"]
const TIPS: Array[String] = ["Guard just before a blow lands to parry it.", "A dodge passes through anything while you are fast.", "Each settlement has a board with paid work.", "Standing at a rung Waybell, you can travel to any other.",
	"Staggered enemies take more damage.", "The healer undoes talents you regret.", "Shards come from salvage. The smith needs plenty.", "Enemies keep their level. Come back later if they hit too hard.", "Damage types leave marks: frost slows, storm makes the next blow worse."]

var hud := Hud.new()
var touch := TouchControls.new()
var hints := Hints.new()
var map_data: MapData
var _play := SafeArea.new()
var _loading := LoadingView.new()
var _death := DeathView.new()
var _toasts := UiStyle.column(2)
var _holder := Control.new()
var _over := Control.new() ## confirm dialogs
var _fade := ColorRect.new()
var _portrait := PortraitView.new()
var _stack: Array[UiScreen] = []
var _captured := false ## the browser gave us the mouse and may take it back
var _last_time := 0.0
var _walk := 0.0
var _ready_quests := {}
var _travelling := false


func _ready() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	UiStyle.fit(get_window())
	get_window().size_changed.connect(_on_resize)
	for c: Control in [_play, _holder, _death, _loading, _over, _fade, _portrait, _toasts]:
		c.theme = UiStyle.theme()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for c: Control in [hud, touch, hints]:
		c.process_mode = PROCESS_MODE_PAUSABLE
		_play.add_child(c)
	touch.menu_pressed.connect(open.bind(&"pause", {}))
	touch.screen_pressed.connect(func(id: StringName) -> void: open(id))
	_fade.color = Color("07080b")
	_fade.visible = false
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	Events.toast.connect(toast)
	Events.open_screen.connect(func(id: StringName, payload: Dictionary) -> void: open(id, payload))
	Events.close_screens.connect(close_all)
	Events.location_discovered.connect(func(_id: String, title: String) -> void: hud.banner.push(title, "Discovered", UiStyle.VERDIGRIS, "map"))
	Events.leveled_up.connect(_on_level)
	Events.ability_unlocked.connect(func(id: StringName) -> void:
		hud.banner.push(DB.ability(id).name, "New ability", Fx.COLORS.get(StringName(DB.ability(id).damage_type), UiStyle.BONE), "crescent_cut" if id == &"crescent" else String(id)))
	Events.biome_entered.connect(func(id: StringName) -> void:
		var b: Dictionary = QuestView.Biomes.ALL[id]
		hud.banner.push(b.name, "Levels %d to %d" % [b.levels[0], b.levels[1]] if b.get("levels") is Array else "", UiStyle.BRASS))
	Events.player_died.connect(func() -> void:
		close_all()
		_death.show_up())
	Events.player_respawned.connect(func() -> void: _death.visible = false)
	Events.quest_updated.connect(_on_quest)
	Settings.changed.connect(_on_setting)
	Game.state_changed.connect(func(_s: int) -> void: _apply_state())
	for k: StringName in [&"fps_limit", &"render_scale"]:
		_on_setting(k)
	_on_resize()
	_apply_state()


# --- screens ---

func open(id: StringName, payload := {}) -> UiScreen:
	id = ALIASES.get(id, id)
	if not SCREENS.has(id):
		push_warning("No screen called %s" % id)
		return null
	if Game.state != Game.State.PLAYING and id != &"settings" or _death.visible or _travelling:
		return null
	if top() and top().id == id:
		if payload.is_empty():
			return top()
		_drop(top())
	var s: UiScreen = SCREENS[id].new()
	s.id = id
	s.ui = self
	s.payload = payload.duplicate()
	while s.in_book and top() and top().in_book:
		_drop(top())
	if top():
		top().visible = false
	_stack.append(s)
	_holder.add_child(s)
	s.name = String(id).capitalize()
	_sync()
	Sfx.play(&"ui_open")
	return s


func top() -> UiScreen:
	return _stack.back() if not _stack.is_empty() else null


func is_open(id: StringName) -> bool:
	return top() != null and top().id == ALIASES.get(id, id)


func _drop(s: UiScreen) -> void:
	_stack.erase(s)
	_holder.remove_child(s)
	s.queue_free()


func close_screen(s: UiScreen) -> void:
	if not s in _stack:
		return
	_drop(s)
	if top():
		top().visible = true
		top().touch_up()
	_sync()


func close_all() -> void:
	UiStyle.clear(_over)
	while top():
		_drop(top())
	_sync()


func confirm(title: String, text: String, yes: String, action: Callable) -> void:
	UiStyle.clear(_over)
	var box := ConfirmBox.new()
	box.setup(title, text, yes, action)
	box.tree_exited.connect(_sync)
	_over.add_child(box)
	_sync()


func confirming() -> ConfirmBox:
	return _over.get_child(0) if _over.get_child_count() > 0 else null


## Pause, mouse and player input follow from what is open.
func _sync() -> void:
	if not is_inside_tree():
		return
	var playing := Game.state == Game.State.PLAYING
	var busy := not _stack.is_empty() or confirming() != null
	get_tree().paused = playing and (busy or _portrait.visible)
	if not playing:
		return
	if is_instance_valid(Game.player) and not _travelling:
		Game.player.input.enabled = not (busy or _portrait.visible)
	if busy or _portrait.visible:
		_captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not Settings.is_touch():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_play.visible = playing and _stack.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if confirming():
			confirming().cancel()
		elif top():
			top().close()
		elif Game.state == Game.State.PLAYING:
			open(&"pause")
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if Game.state != Game.State.PLAYING or confirming():
		return
	for id in HOTKEYS:
		if event.is_action_pressed(id):
			if is_open(id):
				close_screen(top())
			elif top() == null or top().in_book or top().id == &"pause":
				open(id)
			get_viewport().set_input_as_handled()
			return


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Game.state == Game.State.PLAYING and top() == null and not confirming():
		open(&"pause")


# --- state ---

func _apply_state() -> void:
	var playing := Game.state == Game.State.PLAYING
	if not playing:
		close_all()
		_death.visible = false
		hints.clear()
		hud.banner.queue.clear()
	else:
		_ready_quests.clear()
		_last_time = float(Game.world_state.get("time", 0.0))
		if is_instance_valid(Game.world) and Game.world is World and (map_data == null or map_data.plan != Game.world.plan):
			map_data = MapData.new(Game.world.plan)
	_play.visible = playing and _stack.is_empty()
	_loading.set_shown(Game.state == Game.State.LOADING)
	_input_mode()


func _input_mode() -> void:
	touch.visible = Settings.is_touch()
	if is_instance_valid(Game.player):
		Game.player.read_hardware = not Settings.is_touch()


func _on_resize() -> void:
	UiStyle.fit(get_window())
	var v := get_viewport().get_visible_rect().size
	_toasts.position.y = UiStyle.insets.y + UiStyle.pick(112, 64)
	var upright := v.y > v.x * 1.05 and (Settings.is_touch() or v.x < 1000.0)
	if upright != _portrait.visible:
		_portrait.visible = upright
		_sync()
	for s in _stack:
		s.rebuild()


func _on_setting(key: StringName) -> void:
	match key:
		&"fps_limit": Engine.max_fps = int(Settings.get_value(key))
		&"render_scale": get_viewport().scaling_3d_scale = float(Settings.get_value(key))
		&"ui_scale": _on_resize()
		&"touch_controls":
			_input_mode()
			_on_resize()


func _process(delta: float) -> void:
	if Game.state == Game.State.LOADING and is_instance_valid(Game.world) and not Game.world.progress.is_connected(_loading.follow):
		Game.world.progress.connect(_loading.follow)
	if Game.state != Game.State.PLAYING or get_tree().paused:
		return
	# A browser gives the mouse back on Escape without telling the page's key handlers.
	var held := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if _captured and not held and OS.has_feature("web"):
		open(&"pause")
		return
	_captured = held
	var now := float(Game.world_state.time)
	if now < _last_time - 0.5 and not Game.world_state.has("day"):
		Game.world_state.vars["ui_day"] = int(Game.world_state.vars.get("ui_day", 0)) + 1
	_last_time = now
	if map_data:
		map_data.step(1200)
		_walk -= delta
		if _walk <= 0.0 and is_instance_valid(Game.player) and (not Game.world.has_method(&"is_outside") or Game.world.is_outside()):
			_walk = 0.5
			map_data.walk(QuestView.here())


# --- messages ---

func toast(text: String, kind: StringName = &"info") -> void:
	if kind == &"bad" and Game.state == Game.State.PLAYING:
		Sfx.play(&"ui_error")
	if kind == &"lore" and Game.state == Game.State.PLAYING and _play.visible:
		hud.banner.push(text, "", UiStyle.BRASS)
		return
	for old: Label in _toasts.get_children():
		if old.text == text and not old.is_queued_for_deletion():
			old.queue_free()
	var l := UiStyle.label(text, 18, {&"good": UiStyle.VERDIGRIS, &"bad": UiStyle.BAD}.get(kind, UiStyle.BONE))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override(&"normal", UiStyle._pad(UiStyle.box(Color(UiStyle.INK, 0.9), Color(UiStyle.BRASS, 0.25), 1), 14, 4))
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_child(l)
	if _toasts.get_child_count() > 4:
		_toasts.get_child(0).queue_free()
	var t := l.create_tween()
	t.tween_interval(2.8)
	t.tween_property(l, ^"modulate:a", 0.0, 0.5)
	t.tween_callback(l.queue_free)


func _on_level(level: int) -> void:
	var c := Game.character
	var free := c.talent_points_free()
	hud.banner.push("Level %d" % level, "%d talent %s to spend" % [free, "point" if free == 1 else "points"] if free > 0 else "", UiStyle.BRASS, "bell", 4.0, true)


func _on_quest(id: StringName) -> void:
	var c := Game.character
	if c == null or QuestLog.state(c, id) != "ready" or _ready_quests.has(id):
		return
	_ready_quests[id] = true
	var q := QuestLog.quest(c, id)
	if Game.state == Game.State.PLAYING and _stack.is_empty():
		toast("%s: return to %s" % [q.name, QuestView.giver_line(q)], &"good")


# --- travel ---

## Carries the player to a rung Waybell ("waybell:<site id>"), behind a short black screen.
func travel(bell_id: String) -> void:
	if map_data == null or _travelling:
		return
	var site := map_data.plan.site(bell_id.trim_prefix("waybell:"))
	if site.is_empty():
		return
	close_all()
	_travelling = true
	var p: Player = Game.player
	p.input.enabled = false
	_fade.visible = true
	_fade.modulate.a = 0.0
	await create_tween().tween_property(_fade, ^"modulate:a", 1.0, 0.35).finished
	# A settlement's bell hangs seven metres north of its square; arrive in front of the bell, facing it.
	var out := Vector2(0.0, 3.2) if site.kind == &"settlement" else Vector2(0, 3.2).rotated(-float(site.yaw))
	var at: Vector2 = site.pos + out + (Vector2(0, -7) if site.kind == &"settlement" else Vector2.ZERO)
	if is_instance_valid(Game.world) and is_instance_valid(p):
		p.velocity = Vector3.ZERO
		await Game.world.travel_to(Vector3(at.x, Game.world.height_at(at.x, at.y) + 0.2, at.y))
	_travelling = false
	if is_instance_valid(p) and Game.state == Game.State.PLAYING:
		p.rotation.y = 0.0 if site.kind == &"settlement" else float(site.yaw)
		p.camera.snap()
		p.input.enabled = true
		Game.world_state.last_waybell = bell_id
		Sfx.play(&"waybell", p.global_position)
		Saves.save_current()
	_sync()
	await create_tween().tween_property(_fade, ^"modulate:a", 0.0, 0.5).finished
	_fade.visible = false
