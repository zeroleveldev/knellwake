extends RefCounted
## The whole path a player takes: title, create, load, play, fight, save, quit, continue.

func run(t: Variant) -> void:
	var game: Node = t.root.get_node("Game")
	var saves: Node = t.root.get_node("Saves")
	saves.dir = "user://test_flow"
	DirAccess.make_dir_recursive_absolute(saves.dir)
	for i in saves.SLOTS:
		saves.delete(i)
	game.set_state(game.State.TITLE)
	var main: Node = load("res://core/main.tscn").instantiate()
	t.root.add_child(main)
	await t.process_frame
	game.set_state(game.State.CREATING)
	for i in 3:
		await t.process_frame
	game.new_game(0, CharacterData.create("Flow", &"dwarf", &"oathkeeper"), 77)
	await _until(t, func() -> bool: return game.state == game.State.PLAYING)
	t.eq(game.state, game.State.PLAYING, "reaches play")
	t.ok(is_instance_valid(game.player), "player exists")
	for i in 90:
		await t.physics_frame
	var ground: float = game.world.height_at(game.player.position.x, game.player.position.z)
	t.ok(absf(game.player.position.y - ground) < 1.0, "player stands on the ground")
	var start: Vector3 = game.player.position
	game.player.read_hardware = false
	game.player.input.move = Vector2(0, 1)
	for i in 60:
		await t.physics_frame
	game.player.input.move = Vector2.ZERO
	t.ok(game.player.position.distance_to(start) > 2.0, "player walks")
	# Walk to wherever enemies live.
	var spot := Vector3.INF
	for z in range(-6, 7):
		for x in range(-6, 7):
			for g in Population.groups_in(game.world.plan, World.key_of(start) + Vector2i(x, z)):
				if spot == Vector3.INF:
					spot = g.spot
	t.ok(spot != Vector3.INF, "enemies live near the start")
	await game.world.travel_to(spot + Vector3(45, 0, 0))
	var pop: Node = null
	for c in game.world.get_children():
		if c is Population:
			pop = c
	await _until(t, func() -> bool: return pop.live_count() > 0)
	t.ok(pop.live_count() > 0, "population spawns")
	var xp: int = game.character.xp + 1000 * game.character.level
	for g: Dictionary in pop._groups.values():
		for e: Enemy in g.enemies:
			var i := DamageInfo.new()
			i.source = game.player
			i.is_player_owned = true
			i.amount = 1e6
			e.combatant.receive(i)
	t.ok(game.character.xp + 1000 * game.character.level > xp, "kills give experience")
	game.to_title()
	await t.process_frame
	t.ok(game.load_game(0), "save loads")
	await _until(t, func() -> bool: return game.state == game.State.PLAYING)
	t.eq(int(game.world_state.seed), 77, "same world")
	t.eq(game.character.name, "Flow", "same character")
	t.ok(Vector2(game.player.position.x, game.player.position.z).distance_to(Vector2(spot.x + 45, spot.z)) < 12.0, "same place")
	game.to_title()
	main.queue_free()
	await t.process_frame
	saves.delete(0)
	saves.dir = "user://saves"


func _until(t: Variant, cond: Callable) -> void:
	for i in 3000:
		if cond.call():
			return
		await t.process_frame
