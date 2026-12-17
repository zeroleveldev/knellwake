extends RefCounted
func run(t: Variant) -> void:
	var game: Node = t.root.get_node("Game")
	game.character = CharacterData.create("T", &"human", &"vanguard")
	game.world_state = game.fresh_world(5)
	var w: Node3D = load("res://world/world.tscn").instantiate()
	t.root.add_child(w)
	for i in 2400:
		await t.process_frame
		if game.state == game.State.PLAYING:
			break
	t.eq(game.state, game.State.PLAYING, "world reaches play")
	await t.physics_frame
	await t.physics_frame
	# The physics ground must match the maths that places things on it.
	var space := w.get_world_3d().direct_space_state
	var c: Vector3 = w.spawn_position()
	for i in 40:
		var x := c.x + (i % 8) * 8.0 - 28.0
		var z := c.z + (i / 8) * 11.0 - 22.0
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 300, z), Vector3(x, -50, z), 1))
		t.ok(not hit.is_empty() and absf(hit.position.y - w.height_at(x, z)) < 0.6, "ground solid and level at %.0f,%.0f" % [x, z])
	var far: Vector3 = c + Vector3(300, 0, 0)
	await w.travel_to(far)
	t.ok(w.is_ready_at(far), "travel waits for ground")
	var r: int = w.view_radius() + 1
	t.ok(w.chunks.size() <= (2 * r + 1) * (2 * r + 1), "old chunks are dropped")
	w.queue_free()
	game.player = null
	game.world = null
	game.state = game.State.TITLE
	await t.process_frame
