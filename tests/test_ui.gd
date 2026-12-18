extends RefCounted
## Every screen for every class with real data: actions do what they say, and nothing lies outside the screen or is too small
## to touch at the sizes we support.

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(844, 390), Vector2i(932, 430), Vector2i(1180, 820)]
const SMALL_SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390)]
var t: Variant
var ui: GameUi
var game: Node


func run(p_t: Variant) -> void:
	t = p_t
	game = t.root.get_node("Game")
	var saves: Node = t.root.get_node("Saves")
	saves.dir = "user://test_ui"
	DirAccess.make_dir_recursive_absolute(saves.dir)
	for i in saves.SLOTS:
		saves.delete(i)
	game.set_state(game.State.TITLE)
	var main: Node = load("res://core/main.tscn").instantiate()
	t.root.add_child(main)
	await _frames(3)
	ui = main.find_children("*", "GameUi", true, false)[0]
	await _title_and_creation(main)
	game.new_game(0, _rich(&"vanguard"), 91)
	await _until(func() -> bool: return game.state == game.State.PLAYING)
	t.eq(game.state, game.State.PLAYING, "reaches play")
	game.player.read_hardware = false
	game.player.auto_respawn = false
	await _frames(10)
	await _hud()
	await _keys()
	await _actions()
	for cls: StringName in DB.Classes.ALL:
		game.character = _rich(cls)
		Events.character_changed.emit()
		for s in (SIZES if cls == &"vanguard" else SMALL_SIZES):
			await _every_screen(cls, s)
	await _resize(Vector2i(1280, 720))
	await _travel()
	await _death()
	ui.close_all()
	game.to_title()
	main.queue_free()
	await _frames(2)
	saves.delete(0)
	saves.dir = "user://saves"
	Settings.reset_bindings()


## A character with something in every corner: level 14, gear of every rarity, talents, quests, a mount.
func _rich(cls: StringName) -> CharacterData:
	var c := CharacterData.create("Tester", DB.Races.ALL.keys()[DB.Classes.ALL.keys().find(cls) % DB.Races.ALL.size()], cls)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	c.level = 14
	c.recalculate()
	c.tolls = 5000
	c.shards = 400
	for i in 24:
		c.add_item(Loot.roll_item(c.level, 0.0, rng, {"rarity": Loot.RARITIES[i % mini(5, Loot.RARITIES.size())], "cls": cls}))
	c.add_item(Loot.stack(&"salt_bread", 3))
	for i in 3:
		for id: StringName in DB.talents(cls):
			if c.can_learn(id):
				c.learn(id)
				break
	c.mounts.append(preload("res://data/mounts.gd").ALL.keys()[0])
	return c


func _title_and_creation(main: Node) -> void:
	for s: Vector2i in SMALL_SIZES:
		await _resize(s)
		_inside(main._current, "title at %s" % s)
	var settings := ui.open(&"settings")
	t.ok(settings != null, "settings open from the title")
	await _frames(2)
	_inside(settings, "settings from the title")
	ui.close_all()
	game.set_state(game.State.CREATING)
	await _frames(4)
	var creation: Node = main._current
	for s: Vector2i in SIZES:
		await _resize(s)
		for tab in 3:
			creation.show_tab(tab)
			await _frames(2)
			_inside(creation, "creation tab %d at %s" % [tab, s])
	creation._look("hair", 1)
	creation._look("skin_color", Color.RED)
	t.eq(creation.looks.get("hair"), 1, "a hair style can be chosen")
	creation.surprise()
	t.ok(creation.looks.has("skin_color"), "surprise picks a look")
	await _resize(Vector2i(1280, 720))


func _hud() -> void:
	var p: Player = game.player
	p.combatant.health = p.combatant.max_health() * 0.2
	for i in 3:
		Events.item_looted.emit(game.character.bag[i])
	Events.leveled_up.emit(game.character.level)
	var worst := 0
	var sum := 0
	for i in 60:
		await t.process_frame
		worst = maxi(worst, ui.hud.cost_usec)
		sum += ui.hud.cost_usec
	t.ok(sum / 60 < 1000, "HUD costs under 1 ms a frame (%d us average, %d worst)" % [sum / 60, worst])
	t.ok(ui.hud.loot.rows.size() > 0, "loot feed shows pickups")
	t.ok(not ui.hud.banner.queue.is_empty(), "level up is announced")
	p.combatant.health = p.combatant.max_health()
	for s: Vector2i in SIZES:
		await _resize(s)
		_inside(ui.hud, "HUD at %s" % s)
	Settings.set_value(&"touch_controls", 1)
	for s: Vector2i in SIZES:
		await _resize(s)
		_inside(ui.touch, "touch controls at %s" % s)
		_targets(ui.touch, "touch controls at %s" % s)
	Settings.set_value(&"touch_controls", 0)
	await _resize(Vector2i(844, 390))
	ui._portrait.visible = false
	await _resize(Vector2i(390, 844))
	t.ok(ui._portrait.visible, "an upright phone is asked to turn")
	await _resize(Vector2i(1280, 720))
	t.ok(not ui._portrait.visible, "and the notice goes away")


## Hotkeys and Escape: confirm first, then the top screen, then the menu.
func _keys() -> void:
	_key(&"inventory")
	t.ok(ui.is_open(&"inventory"), "the bag key opens the bag")
	_key(&"talents")
	t.ok(ui.is_open(&"talents"), "another book key switches the page")
	t.eq(ui._stack.size(), 1, "book pages replace each other")
	t.ok(get_tree().paused, "an open screen pauses the game")
	t.ok(not game.player.input.enabled, "and stops the player")
	ui.confirm("Sure?", "", "Yes", func() -> void: pass)
	_key(&"pause")
	t.ok(ui.confirming() == null and ui.is_open(&"talents"), "Escape closes the question first")
	_key(&"pause")
	t.ok(ui.top() == null, "then the screen")
	t.ok(not get_tree().paused and game.player.input.enabled, "closing gives the game back")
	_key(&"pause")
	t.ok(ui.is_open(&"pause"), "then opens the menu")
	_key(&"pause")
	Events.open_screen.emit(&"stablemaster", {})
	t.ok(ui.is_open(&"stable"), "screens open through Events by alias too")
	Events.close_screens.emit()
	t.ok(ui.top() == null, "and close through Events")
	await _frames(1)


func _actions() -> void:
	var c: CharacterData = game.character
	# equip and unequip
	var inv := ui.open(&"inventory") as InventoryScreen
	var gear: Dictionary = c.bag.filter(func(i: Dictionary) -> bool: return Crafting.is_gear(i) and c.can_equip(i)).front()
	inv.equip(int(gear.uid))
	var worn := c.equipment.values().any(func(i: Dictionary) -> bool: return int(i.uid) == int(gear.uid))
	t.ok(worn, "equip from the bag")
	var slot: StringName = c.equipment.find_key(c.equipment.values().filter(func(i: Dictionary) -> bool: return int(i.uid) == int(gear.uid)).front())
	inv.unequip(slot)
	t.ok(not c.equipment.has(slot), "unequip to the bag")
	var before := c.bag.size()
	inv.drop(int(c.bag.back().uid))
	t.ok(ui.confirming() != null, "dropping asks first")
	ui.confirming().accept()
	t.eq(c.bag.size(), before - 1, "drop removes the item")
	# talents
	var tal := ui.open(&"talents") as TalentScreen
	var free := c.talent_points_free()
	var learnable: Array = DB.talents(c.cls).keys().filter(func(id: StringName) -> bool: return c.can_learn(id))
	tal.learn(learnable[0])
	t.eq(c.talent_points_free(), free - 1, "learn a talent")
	t.ok(not TalentScreen.needs(DB.talents(c.cls).values().back(), c).is_empty(), "a capstone says what it needs")
	tal.respec()
	ui.confirming().accept()
	t.eq(c.talent_points_spent(), 0, "respec through the talent screen")
	# ability book
	var book := ui.open(&"abilities") as AbilityScreen
	var second: StringName = DB.cls(c.cls).abilities[1]
	t.ok(book.assign(4, second), "an ability goes on the bar")
	t.eq(c.hotbar[4], second, "in the chosen place")
	t.ok(c.hotbar.count(second) == 1, "and only there")
	# vendor
	var shop := ui.open(&"vendor", {"biome": &"gloamwood"}) as VendorScreen
	var tolls := c.tolls
	before = c.bag.size()
	t.eq(shop.buy(0), 1, "buy from a vendor")
	t.ok(c.tolls < tolls and c.bag.size() == before + 1, "buying costs and gives")
	shop.tab = "sell"
	shop.rebuild()
	var sold: Dictionary = c.bag.back()
	tolls = c.tolls
	shop.sell(int(sold.uid))
	if ui.confirming():
		ui.confirming().accept()
	t.ok(c.tolls > tolls and ShopState.sold().size() > 0, "sell, and it waits to be bought back")
	# smith
	var smith := ui.open(&"smith", {}) as SmithScreen
	var item: Dictionary = c.equipment.values().front() if not c.equipment.is_empty() else c.bag.filter(Crafting.is_gear).front()
	smith.picked = int(item.uid)
	smith.touch_up()
	await _frames(1)
	_press(smith._acts, "Upgrade")
	t.eq(int(Crafting.find(c, int(item.uid)).upgrade), 1, "upgrade at the smith")
	# quests: accept, finish, hand in
	var npc: StringName = QuestView.NPCs.in_settlement(&"gloamwood", &"elder")[0]
	var id: StringName = QuestLog.available(c, npc)[0]
	var talk := ui.open(&"dialogue", {"npc": npc}) as DialogueScreen
	talk.accept(id)
	t.eq(QuestLog.state(c, id), "active", "accept a quest in dialogue")
	t.ok(QuestView.tracked(c).has(id) or not c.quests[id].get("tracked", false), "tracked quests are listed")
	for o: Dictionary in QuestLog.quest(c, id).objectives:
		if String(o.get("choice", "")) == "":
			QuestLog.advance(c, id, o.id, int(o.count))
	t.eq(QuestLog.state(c, id), "ready", "objectives done")
	var xp := c.xp + c.level * 100000
	talk = ui.open(&"dialogue", {"npc": npc, "quest": id}) as DialogueScreen
	talk.complete(id)
	t.eq(QuestLog.state(c, id), "done", "hand the quest in")
	t.ok(c.xp + c.level * 100000 > xp, "and get the reward")
	# board
	var board := ui.open(&"board", {"biome": &"gloamwood"}) as BoardScreen
	var n := c.quests.size()
	board.take(board._offers[0])
	t.eq(c.quests.size(), n + 1, "take a bounty")
	# healer
	var heal := ui.open(&"healer", {}) as HealerScreen
	game.player.combatant.health = 5.0
	heal.rest()
	t.near(game.player.combatant.health, game.player.combatant.max_health(), "the healer heals", 0.5)
	# stable
	var stable := ui.open(&"stable", {"biome": &"gloamwood"}) as StableScreen
	var mounts := preload("res://data/mounts.gd").ALL
	for m: StringName in mounts:
		if mounts[m].source.kind == "vendor" and String(mounts[m].source.place).ends_with(":gloamwood") and not c.mounts.has(m):
			t.ok(stable.buy(m), "buy a mount")
			t.eq(c.active_mount, m, "and ride it")
	# settings: rebind
	var set := ui.open(&"settings", {"tab": "controls"}) as SettingsScreen
	set.listen(&"jump")
	var k := InputEventKey.new()
	k.keycode = KEY_K
	k.physical_keycode = KEY_K
	k.pressed = true
	set._input(k)
	t.eq(Settings.binding_label(&"jump"), "K", "rebind a key")
	set.listen(&"jump")
	var esc := k.duplicate()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	set._input(esc)
	t.eq(Settings.binding_label(&"jump"), "K", "Escape cancels a rebind")
	Settings.reset_bindings()
	ui.close_all()
	# hints are remembered
	ui.hints.want("move")
	await _until(func() -> bool: return ui.hints.showing != "")
	t.ok(Hints.seen().has(ui.hints.showing), "a shown hint is remembered")
	ui.hints.dismiss()


func _every_screen(cls: StringName, s: Vector2i) -> void:
	await _resize(s)
	var pay := {&"vendor": {"biome": &"gloamwood"}, &"stable": {"biome": &"gloamwood"}, &"board": {"biome": &"gloamwood"},
		&"dialogue": {"npc": QuestView.NPCs.in_settlement(&"gloamwood", &"elder")[0]}, &"settings": {"tab": "controls"}}
	for id: StringName in GameUi.SCREENS:
		ui.close_all()
		var screen := ui.open(id, pay.get(id, {}))
		t.ok(screen != null, "%s opens for %s" % [id, cls])
		if screen == null:
			continue
		await _frames(2)
		var where := "%s, %s at %s" % [id, cls, s]
		_inside(screen, where)
		_targets(screen, where)
		if screen is TradeScreen:
			for tab: Array in screen._tabs:
				screen.tab = tab[0]
				screen.rebuild()
				await _frames(1)
				_inside(screen, where + " " + tab[0])
	ui.close_all()


func _travel() -> void:
	var plan: WorldPlan = game.world.plan
	var bell := {}
	for s in plan.sites:
		if s.kind == &"waybell" and s.pos.distance_to(QuestView.here()) > 200.0:
			bell = s
			break
	game.world_state.discovered["waybell:" + String(bell.id)] = true
	var map := ui.open(&"map", {"travel": true}) as MapScreen
	t.ok(map.refusal() == "", "travel is allowed when opened at a bell")
	map.travel("waybell:" + String(bell.id))
	await _until(func() -> bool: return not ui._travelling)
	t.ok(QuestView.here().distance_to(bell.pos) < 8.0, "travel arrives at the bell")
	t.ok(ui.top() == null and not get_tree().paused and game.player.input.enabled, "and play goes on")


func _death() -> void:
	ui.open(&"inventory")
	var p: Player = game.player
	var i := DamageInfo.new()
	i.amount = 1e7
	i.can_block = false
	i.can_evade = false
	i.can_parry = false
	p.combatant.receive(i)
	await _frames(2)
	t.ok(ui._death.visible, "death shows the death screen")
	t.ok(ui.top() == null, "and closes screens")
	t.ok(ui.open(&"inventory") == null, "screens stay shut while dead")
	p.respawn()
	await _frames(2)
	t.ok(not ui._death.visible, "waking hides it")


# --- helpers ---

## Every visible control lies inside the screen; lists only need their frame inside.
func _inside(root: Node, where: String) -> void:
	var view := Rect2(Vector2.ZERO, ui.get_viewport().get_visible_rect().size).grow(1.0)
	var bad: Array[String] = []
	for c: Control in _visible(root):
		var r := c.get_global_rect()
		if r.size.x > 0.0 and r.size.y > 0.0 and not view.encloses(r):
			bad.append("%s %s" % [c.name if not c.name.begins_with("@") else c.get_class(), r])
	t.ok(bad.is_empty(), "%s: inside the screen %s" % [where, bad.slice(0, 3)])


## Anything to tap is at least 44 points on a side.
func _targets(root: Node, where: String) -> void:
	var w := ui.get_window()
	var pt := float(w.size.x) / ui.get_viewport().get_visible_rect().size.x
	var bad: Array[String] = []
	for c: Control in _visible(root):
		if c is BaseButton and c.mouse_filter != Control.MOUSE_FILTER_IGNORE or c is HudSlot:
			if minf(c.size.x, c.size.y) * pt < 43.5:
				bad.append("%s %s" % [c.get_class(), c.size * pt])
	t.ok(bad.is_empty(), "%s: targets of 44 points %s" % [where, bad.slice(0, 3)])


func _visible(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control and not (n as Control).is_visible_in_tree():
			continue
		if n is Control:
			out.append(n)
		if n is ScrollContainer or n is SubViewport or n is Control and (n as Control).clip_contents and n != root:
			continue # what scrolls or is clipped cannot leave its frame
		stack.append_array(n.get_children())
	return out


func _resize(s: Vector2i) -> void:
	ui.get_window().size = s
	ui._on_resize()
	await _frames(3)


func _key(action: StringName) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	ui._unhandled_input(e)


func _press(screen: Node, text: String) -> void:
	for b: Button in screen.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			return
	t.ok(false, "no button called %s" % text)


func get_tree() -> SceneTree:
	return t.root.get_tree()


func _frames(n: int) -> void:
	for i in n:
		await t.process_frame


func _until(cond: Callable) -> void:
	for i in 3000:
		if cond.call():
			return
		await t.process_frame
