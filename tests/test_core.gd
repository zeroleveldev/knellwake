extends RefCounted
# Autoload singletons are not compile-time names in a -s script's dependencies, so fetch them from the tree.

func run(t: Variant) -> void:
	var root: Node = t.root
	var saves: Node = root.get_node("Saves")
	var game: Node = root.get_node("Game")
	var settings: Node = root.get_node("Settings")

	var s := StatBlock.new()
	s.set_base(&"damage", 10.0)
	s.add(&"damage", "flat", 10.0)
	s.add(&"damage", "inc", 0.5)
	s.add(&"damage", "more", 0.2)
	t.near(s.value(&"damage"), 36.0, "stat formula")
	t.near(s.mult(&"fire_damage"), 1.0, "mult defaults to 1")

	var c := CharacterData.create("Test", &"human", &"vanguard")
	t.eq(c.weapon_type(), &"greatsword", "starts with weapon")
	t.eq(c.hotbar.size(), 5, "hotbar size")
	t.ok(c.stats.value(&"weapon_damage") > 0.0, "weapon damage present")
	c.add_xp(400)
	t.ok(c.level > 1, "levels up")
	var base_angle: float = c.ability(&"sundering_blow").angle
	var tree: Dictionary = root.get_node("DB").talents(&"vanguard")
	for id: StringName in tree:
		for e: Dictionary in tree[id].effects:
			if e.type == "ability" and e.ability == &"sundering_blow" and e.key == "angle" and c.can_learn(id):
				t.ok(c.learn(id), "learns talent")
				t.ok(c.ability(&"sundering_blow").angle > base_angle, "talent alters ability")
	t.eq(root.get_node("DB").ability(&"sundering_blow").angle, int(base_angle), "table is not mutated")
	c.respec()
	t.eq(c.talent_points_spent(), 0, "respec refunds")

	# Saves: round trip, corruption, rejection
	saves.dir = "user://test_saves"
	DirAccess.make_dir_recursive_absolute(saves.dir)
	saves.delete(0)
	game.character = c
	game.world_state = game.fresh_world(12345)
	game.world_state.position = Vector3(1, 2, 3)
	game.world_state.discovered["x"] = true
	var snap: Dictionary = game.snapshot()
	t.ok(saves.write(0, snap), "writes")
	t.ok(saves.write(0, snap), "writes again, making a backup")
	var d: Dictionary = saves.read(0)
	t.eq(d.world.seed, 12345, "seed survives")
	t.eq(d.world.position, Vector3(1, 2, 3), "position survives with its type")
	var c2 := CharacterData.from_dict(d.character)
	t.eq(c2.to_dict(), c.to_dict(), "character round trip")
	var f := FileAccess.open(saves.path(0), FileAccess.READ_WRITE)
	f.seek(60)
	f.store_32(0xdeadbeef)
	f.close()
	t.eq(saves.read(0).get("world", {}).get("seed"), 12345, "corrupt save falls back to backup")
	t.eq(saves.decode("hello".to_utf8_buffer()), {}, "rejects foreign bytes")
	t.ok(not saves.import_bytes(1, PackedByteArray([1, 2, 3])), "rejects bad import")
	t.ok(saves.import_bytes(1, saves.export_bytes(0)), "export then import")
	saves.delete(0)
	saves.delete(1)
	saves.dir = "user://saves"
	t.ok(game.random_seed() != game.random_seed(), "fresh seeds differ")

	# Damage pipeline
	var bodies: Array[Node3D] = []
	for i in 2:
		var b := Node3D.new()
		var k := Combatant.new()
		k.name = "Combatant"
		b.add_child(k)
		root.add_child(b)
		k.team = i
		k.stats.set_base(&"max_health", 100.0)
		k.stats.set_base(&"poise", 20.0)
		k.setup(1)
		bodies.append(b)
	bodies[0].position = Vector3(0, 0, -2) # in front of body 1
	var v := Combatant.of(bodies[1])
	var hit := func(amount: float) -> DamageInfo:
		var i := DamageInfo.new()
		i.source = bodies[0]
		i.origin = bodies[0].position
		i.amount = amount
		i.poise = 5.0
		return i
	v.invulnerable = true
	t.eq(v.receive(hit.call(10.0)), DamageInfo.Result.EVADED, "iframes evade")
	v.invulnerable = false
	v.parry_window = true
	t.eq(v.receive(hit.call(10.0)), DamageInfo.Result.PARRIED, "parry")
	v.parry_window = false
	t.near(v.health, 100.0, "no damage so far")
	v.receive(hit.call(10.0))
	t.near(v.health, 90.0, "plain hit")
	v.blocking = true
	v.stats.set_base(&"block_power", 0.5)
	t.eq(v.receive(hit.call(10.0)), DamageInfo.Result.BLOCKED, "block")
	t.near(v.health, 85.0, "block halves")
	v.blocking = false
	for i in 5:
		v.apply_status(&"chill", 3.0)
	t.ok(v.has_status(&"freeze") and not v.can_act(), "five chills freeze")
	t.eq(v.receive(hit.call(500.0)), DamageInfo.Result.KILLED, "kill")
	t.eq(v.receive(hit.call(5.0)), DamageInfo.Result.IGNORED, "dead stay dead")
	for b in bodies:
		b.queue_free()

	# Bindings
	var e := InputEventKey.new()
	e.physical_keycode = KEY_E
	t.eq(settings.rebind(&"flask", e), &"interact", "rebind reports swapped action")
	t.eq(settings.binding(&"interact"), "key:R", "swap")
	settings.reset_bindings()
	for a: StringName in settings.BINDINGS:
		t.ok(InputMap.has_action(a) and InputMap.action_get_events(a).size() == 1, "action %s bound" % a)
