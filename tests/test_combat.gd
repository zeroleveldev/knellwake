extends RefCounted
# Runs real physics frames at 8x speed with the normal 1/60 s step, driving the player only through PlayerInput.

const FAST := 8
var t: Variant
var root: Node
var tree: SceneTree
var game: Node
var events: Node
var db: Node
var stage: Node3D
var p: Player
var dir: CombatDirector

const DUMMY := {"id": &"dummy", "name": "Dummy", "family": &"dummy", "model": "brigand", "rig": "humanoid", "scale": 1.0, "tier": "normal", "health": 100000, "damage": 10, "armor": 0, "poise": 100000, "speed": 0.0,
	"xp": 0, "ai": "post", "resist": {}, "loot": &"none", "sounds": "", "attacks": []}


func run(runner: Variant) -> void:
	t = runner
	root = t.root
	tree = root.get_tree()
	game = root.get_node("Game")
	events = root.get_node("Events")
	db = root.get_node("DB")
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 7)
	Engine.time_scale = FAST
	Engine.physics_ticks_per_second = 60 * FAST
	Engine.max_physics_steps_per_frame = 16
	game.character = CharacterData.create("Test", &"human", &"vanguard")
	game.world_state = game.fresh_world(1)
	await _build()
	for test: StringName in [&"_movement", &"_terrain", &"_combos", &"_weapons", &"_sweep_never_misses", &"_dodge", &"_parry_and_block", &"_stamina", &"_buffer_and_cancel",
			&"_kinds", &"_generic_keys", &"_statuses", &"_costs_and_cooldowns", &"_class_resource", &"_flags", &"_enemy_attacks", &"_tokens", &"_perception", &"_elites", &"_factions",
			&"_charges", &"_boss", &"_death", &"_loot_and_xp", &"_mount_flask_interact", &"_lock", &"_all_data", &"_performance"]:
		await _reset()
		await call(test)
	stage.queue_free()
	dir.clear()
	await _ticks(3)
	await _streamed_world()
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	game.character = null
	game.world_state = {}


# --- helpers ---

func _build() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	_box(Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	_box(Vector3(40, 2, 0), Vector3(1, 4, 20)) # wall
	_box(Vector3(-30, 0.2, 0), Vector3(6, 0.4, 6)) # step
	p = (load("res://actors/player/player.tscn") as PackedScene).instantiate()
	p.read_hardware = false
	p.auto_respawn = false
	stage.add_child(p)
	dir = CombatDirector.instance()
	await _ticks(5)


func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	stage.add_child(b)


func _ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame


func _secs(s: float) -> void:
	await _ticks(ceili(s * 60.0))


## Waits until cond() or the time is up. Returns whether it came true.
func _until(cond: Callable, seconds: float) -> bool:
	for i in ceili(seconds * 60.0):
		if cond.call():
			return true
		await tree.physics_frame
	return cond.call()


func _reset(cls := &"vanguard") -> void:
	for e: Enemy in dir.enemies.duplicate():
		e.queue_free()
	for c in stage.get_children():
		if c is LootPickup:
			c.queue_free()
	dir.clear()
	if not db.Classes.ALL.has(cls):
		cls = &"vanguard"
	if game.character.cls != cls:
		game.character = CharacterData.create("Test", &"human", cls)
	p.bind_character()
	p.input.enabled = true
	p.input.release_all()
	p.executor.interrupt()
	p.executor.cooldowns.clear()
	for id: StringName in p.stats.buffs.keys():
		p.stats.remove_buff(id)
	p._refresh_look()
	p.visual.stop(0.01)
	p.state = Player.State.MOVE
	p.set_lock(null)
	p.target = null
	p.exhausted = false
	p.combatant.statuses.clear()
	p.combatant.health = p.combatant.max_health()
	p.combatant.invulnerable = false
	p.combatant.dead = false
	p.hit_stop = 0.0
	p.impulse = Vector3.ZERO
	p.stop_drive()
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.0
	p.camera.yaw = 0.0
	p.teleport(Vector3(0, 0.02, 0))
	p.resource = 100.0
	p._guard_off = 9.0
	p._combo_left = 0.0
	p._peak_y = 0.0
	await _ticks(4)


func _dummy(at: Vector3, change := {}, opts := {}) -> Enemy:
	var r := DUMMY.duplicate(true)
	r.merge(change, true)
	var o := {"parent": stage, "facing": PI}
	o.merge(opts, true)
	return Enemy.spawn(r, int(opts.get("level", 1)), at, o)


func _lost(e: Actor) -> float:
	return e.combatant.max_health() - e.combatant.health


func _attack(change := {}) -> Dictionary:
	var a := {"id": &"hit", "anim": "enemy_slash_1", "kind": "melee_arc", "range": 2.6, "angle": 120, "windup": 0.5, "active": 0.12, "recover": 0.5, "power": 1.0, "damage_type": &"physical", "cooldown": 1.0, "weight": 1, "telegraph": "none", "poise": 5}
	a.merge(change, true)
	return a


# --- tests ---

func _movement() -> void:
	p.input.move = Vector2(0, 1)
	await _secs(1.0)
	t.ok(p.global_position.z < -4.0 and p.global_position.z > -6.0, "runs forward about 5 m in 1 s (z %.2f)" % p.global_position.z)
	p.input.press(&"sprint")
	var z := p.global_position.z
	await _secs(1.0)
	t.ok(z - p.global_position.z > 7.0, "sprint is faster (%.2f m)" % (z - p.global_position.z))
	t.ok(p.stamina < p.max_stamina() - 8.0, "sprint costs stamina")
	p.input.release_all()
	await _secs(0.5)
	t.ok(Vector2(p.velocity.x, p.velocity.z).length() < 0.1, "stops")
	var top := 0.0
	p.input.tap(&"jump")
	for i in 60:
		await tree.physics_frame
		top = maxf(top, p.global_position.y)
	t.ok(top > 1.1 and top < 2.0, "jump height %.2f" % top)
	p.teleport(Vector3(-25, 0.02, 0))
	p.input.move = Vector2(-1, 0)
	await _until(func() -> bool: return p.global_position.x < -28.5, 2.0)
	t.ok(p.global_position.y > 0.35, "steps up a 0.4 m ledge (y %.2f)" % p.global_position.y)
	p.teleport(Vector3(38, 0.02, 0))
	p.input.move = Vector2(1, 0)
	await _secs(0.6)
	t.ok(p.global_position.x < 39.5, "walls stop")
	p.input.move = Vector2.ZERO
	p.teleport(Vector3(0, 14, 0))
	p._peak_y = 14.0
	await _secs(1.8)
	t.ok(_lost(p) > 1.0, "long falls hurt")


## Height map ground like the streamed world's: the steepest road grade, both ways, and round scenery on layer 6.
func _terrain() -> void:
	var n := 33
	var data := PackedFloat32Array()
	for iz in n:
		for ix in n:
			data.append((32 - iz) * 0.38) # 2 m cells, stored divided by the scale: rises toward -z
	var shape := HeightMapShape3D.new()
	shape.map_width = n
	shape.map_depth = n
	shape.map_data = data
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3.ONE * 2.0
	body.add_child(cs)
	stage.add_child(body)
	body.global_position = Vector3(500, 0, 0)
	var at := func(x: float, z: float) -> Vector3: return Vector3(500 + x, (32.0 - z) * 0.38 + 0.05, z)
	await _ticks(2)
	for way: float in [1.0, -1.0]:
		p.teleport(at.call(0, 10.0 * way))
		p._settle()
		await _ticks(10)
		p.input.move = Vector2(0, way)
		await _ticks(20)
		var from := p.global_position
		var off := 0
		for i in 90:
			await tree.physics_frame
			off += 0 if p.is_on_floor() else 1
		var d := Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length()
		t.ok(d > 6.2, "runs %s a road slope at speed (%.1f m in 1.5 s)" % ["up" if way > 0 else "down", d])
		t.ok(off <= 2, "and stays on it (%d ticks off)" % off)
		p.input.tap(&"dodge")
		off = 0
		for i in 40:
			await tree.physics_frame
			off += 0 if p.is_on_floor() else 1
		t.ok(off <= 6, "dodging hugs the slope (%d ticks off)" % off)
		p.input.move = Vector2.ZERO
		await _secs(0.5)
		from = p.global_position
		await _secs(1.0)
		t.ok(from.distance_to(p.global_position) < 0.05, "standing still does not slide")
	t.eq(_lost(p), 0.0, "no fall damage from slopes")
	# An enemy below a tree climbs round it to reach the player.
	var tree_body := StaticBody3D.new()
	tree_body.collision_layer = 32
	var tc := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.6
	cyl.height = 4.0
	tc.shape = cyl
	tree_body.add_child(tc)
	stage.add_child(tree_body)
	tree_body.global_position = at.call(0, 0) + Vector3(0, 1.6, 0)
	p.teleport(at.call(0, 1.6))
	p._settle()
	await _ticks(5)
	p.input.move = Vector2(0, 1)
	await _secs(1.0)
	p.input.move = Vector2.ZERO
	t.ok(p.global_position.z > 0.8, "trunks stop the player")
	p.teleport(at.call(0, -8))
	p._settle()
	var e := _dummy(at.call(0, 9), {"attacks": [_attack()], "ai": "melee", "speed": 4.0})
	await _ticks(3)
	e.alert(p.combatant, false)
	t.ok(await _until(func() -> bool: return _lost(p) > 0.0, 9.0), "enemies path uphill round a trunk")
	# Being moved from outside, as World.travel_to does, is not a fall.
	p.combatant.health = p.combatant.max_health()
	e.queue_free()
	p.teleport(Vector3(0, 40, 0))
	p._settle()
	await _ticks(3)
	p.global_position = Vector3(0, 0.2, 5)
	await _secs(0.5)
	t.eq(_lost(p), 0.0, "fast travel does not hurt")
	body.queue_free()
	tree_body.queue_free()


## The same scenes in the real streamed world: the player it spawns runs, enemies reach it, travel and respawn hold.
func _streamed_world() -> void:
	if not ResourceLoader.exists("res://world/world.tscn"):
		return
	game.character = CharacterData.create("Test", &"human", &"vanguard")
	game.world_state = game.fresh_world(5)
	var w: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(w)
	for i in 4000:
		await tree.process_frame
		if game.state == game.State.PLAYING:
			break
	p = game.player
	t.ok(p is Player and p.visual != null, "the world spawns this player")
	if not p is Player:
		return
	p.read_hardware = false
	p.auto_respawn = false
	await _secs(1.0)
	var harm: Array[String] = []
	p.combatant.hurt.connect(func(i: DamageInfo, amount: float) -> void:
		harm.append("%.0f %s %s from %s at %s" % [amount, i.type, i.tags, i.source.name if is_instance_valid(i.source) else "-", p.global_position.round()]))
	t.ok(p.is_on_floor(), "standing on streamed ground")
	var lost := 0
	for leg in 8:
		var a := leg * TAU / 8.0
		await w.travel_to(w.spawn_position() + Vector3(cos(a), 0, sin(a)) * 160.0)
		await _secs(0.5)
		p.input.move = Vector2(0, 1)
		for i in 180:
			await tree.physics_frame
			var under: float = w.height_at(p.global_position.x, p.global_position.z)
			lost += 1 if p.global_position.y < under - 1.0 else 0
		p.input.move = Vector2.ZERO
	t.eq(lost, 0, "never sinks below the terrain")
	t.eq(_lost(p), 0.0, "running across country is harmless (%s)" % ", ".join(harm))
	await w.travel_to(w.spawn_position())
	await _secs(0.5)
	var reached := 0
	for i in 4:
		var s: Vector3 = p.global_position + Vector3(cos(i * TAU / 4), 0, sin(i * TAU / 4)) * 12.0
		s.y = w.height_at(s.x, s.z) + 0.1
		var e := Enemy.spawn(&"gloam_wolf", 1, s)
		e.alert(p.combatant, false)
		e.set_meta(&"from", s)
	p.combatant.invulnerable = true
	p._iframes = 999.0
	for i in 60 * 8:
		await tree.physics_frame
		for e in dir.enemies:
			if not e.has_meta(&"ok") and e.flat_distance(p) < 4.0:
				e.set_meta(&"ok", true)
				reached += 1
	t.ok(reached >= 3, "enemies reach the player across terrain (%d of 4)" % reached)
	for e in dir.enemies:
		t.ok(e.global_position.y > w.height_at(e.global_position.x, e.global_position.z) - 1.0, "enemy on the ground")
	p._iframes = 0.0
	p.combatant.invulnerable = false
	await w.travel_to(w.spawn_position() + Vector3(250, 0, 0))
	await _secs(0.5)
	game.world_state.vars.erase("respawn")
	_hurt(99999.0)
	await _ticks(3)
	p.respawn()
	await _until(func() -> bool: return p.process_mode != Node.PROCESS_MODE_DISABLED and p.is_on_floor(), 10.0)
	t.ok(p.global_position.distance_to(w.spawn_position()) < 3.0 and not p.combatant.dead, "respawns on the ground at the waking place")
	t.eq(_lost(p), 0.0, "unhurt")
	dir.clear()
	w.queue_free()
	await tree.process_frame
	game.player = null
	game.world = null
	game.state = game.State.TITLE


func _combos() -> void:
	var d := _dummy(Vector3(0, 0, -2.2))
	await _ticks(3)
	var seen: Array[StringName] = []
	var hits := [0]
	p.hit_landed.connect(func(_c: Combatant, _i: DamageInfo, _a: float, _r: int) -> void: hits[0] += 1)
	var start := dir.now
	var total := 0.0
	for k in 3:
		p.input.tap(&"light_attack")
		await _until(func() -> bool: return p.state == Player.State.ATTACK and p._t < 0.1 and (seen.is_empty() or p._move_spec.anim != seen[-1]), 1.5)
		seen.append(p._move_spec.anim)
		total += p._len
		await _until(func() -> bool: return p._fired, 1.5)
		await _ticks(8)
	await _until(func() -> bool: return p.state == Player.State.MOVE, 2.0)
	t.eq(seen, [&"attack_light_2h_1", &"attack_light_2h_2", &"attack_light_2h_3"] as Array[StringName], "light chain advances")
	t.eq(hits[0], 3, "each swing hits once")
	t.ok(dir.now - start < total + 0.5, "chaining is faster than full clips")
	t.ok(_lost(d) > 0.0, "damage dealt")
	await _secs(1.2)
	p.input.tap(&"light_attack")
	await _until(func() -> bool: return p.state == Player.State.ATTACK, 0.5)
	t.eq(p._move_spec.anim, &"attack_light_2h_1", "chain resets after a pause")
	await _reset()
	d = _dummy(Vector3(0, 0, -2.2))
	p.input.press(&"heavy_attack")
	await _until(func() -> bool: return p._fired and p.state == Player.State.ATTACK, 4.0)
	t.ok(p.charge_fraction >= 1.0, "held heavy charges")
	await _ticks(10)
	var charged := _lost(d)
	p.input.release(&"heavy_attack")
	await _secs(1.5)
	d.combatant.health = d.combatant.max_health()
	p._heavy_combo = 0
	p._combo_left = 0.0
	p.stamina = p.max_stamina()
	p.input.tap(&"heavy_attack")
	await _until(func() -> bool: return p._fired and p.state == Player.State.ATTACK, 2.0)
	await _ticks(10)
	t.ok(charged > _lost(d) * 1.05 and _lost(d) > 0.0, "charge adds damage (%.1f > %.1f)" % [charged, _lost(d)])


func _weapons() -> void:
	for type: StringName in WeaponMoves.TABLE:
		var w: Dictionary = WeaponMoves.TABLE[type]
		for list: String in ["light", "heavy"]:
			for m: Dictionary in w[list]:
				await _reset()
				var d := _dummy(Vector3(0, 0, -minf(float(m.range) + 0.3, 6.0)))
				await _ticks(2)
				var hits := [0]
				var cb := func(_c: Combatant, _i: DamageInfo, _a: float, _r: int) -> void: hits[0] += 1
				p.hit_landed.connect(cb)
				p._begin_swing(m, list == "heavy", w)
				await _until(func() -> bool: return hits[0] >= int(m.get("hits", 1)), 2.5)
				t.ok(hits[0] >= int(m.get("hits", 1)) and _lost(d) > 0.0, "%s %s connects (%d)" % [type, m.anim, hits[0]])
				p.hit_landed.disconnect(cb)
				p.executor.interrupt()
	t.ok(WeaponMoves.TABLE[&"greatsword"].light[0].range > WeaponMoves.TABLE[&"dagger"].light[0].range, "weapons differ in reach")
	# Bow through the input: tap, then full draw.
	await _reset(&"strider")
	if game.character.weapon_type() != &"bow":
		game.character.equipment[&"main_hand"] = game.character.make_item(&"worn_greatsword")
		p._start_draw(false)
	else:
		p.input.tap(&"light_attack")
	var d2 := _dummy(Vector3(0, 0, -12))
	await _until(func() -> bool: return _lost(d2) > 0.0, 2.0)
	t.ok(_lost(d2) > 0.0, "a tapped shot hits at 12 m")


func _sweep_never_misses() -> void:
	# 3 degree steps around a full circle, swung in 0.08 s (5 ticks): everything inside the arc is hit exactly once.
	var counts := {}
	var foes: Array[Enemy] = []
	for i in 24:
		var a := TAU * i / 24.0
		var d := _dummy(Vector3(-sin(a), 0, -cos(a)) * 2.6)
		d.collision_layer = HitQuery.ENEMY
		foes.append(d)
		counts[d.combatant] = 0
	await _ticks(2)
	var cb := func(c: Combatant, _i: DamageInfo, _a: float, _r: int) -> void: counts[c] += 1
	p.hit_landed.connect(cb)
	var c := Cast.make(p, {"id": &"s", "kind": "melee_arc", "range": 3.0, "angle": 180, "power": 0.1, "sweep": 0.08})
	p.executor.perform(c)
	await _secs(0.4)
	for i in 24:
		var ang := rad_to_deg(absf(wrapf(TAU * i / 24.0, -PI, PI)))
		var n: int = counts[foes[i].combatant]
		if ang <= 85.0:
			t.eq(n, 1, "inside the arc at %d degrees" % roundi(ang))
		elif ang > 110.0:
			t.eq(n, 0, "outside the arc at %d degrees" % roundi(ang))
	p.hit_landed.disconnect(cb)
	p.teleport(Vector3(38.5, 0.02, 0))
	var behind := _dummy(Vector3(41.3, 0, 0))
	await _ticks(2)
	c = Cast.make(p, {"id": &"s", "kind": "melee_arc", "range": 4.0, "angle": 360, "power": 1.0})
	p.executor.perform(c)
	await _secs(0.3)
	t.eq(_lost(behind), 0.0, "walls block swings")


func _dodge() -> void:
	var e := _dummy(Vector3(0, 0, -1.8), {"attacks": [_attack()], "ai": "melee"})
	e._cd[&"hit"] = 0.0
	e.alert(p.combatant, false)
	await _until(func() -> bool: return e.state == Enemy.State.ATTACK, 3.0)
	await _until(func() -> bool: return e._fired, 2.0)
	await _secs(0.3)
	t.ok(_lost(p) > 0.0, "standing still is hit")
	await _reset()
	e = _dummy(Vector3(0, 0, -1.8), {"attacks": [_attack({"angle": 360, "range": 7.0})], "ai": "melee"})
	e._cd[&"hit"] = 0.0
	e.alert(p.combatant, false)
	var evades := [0]
	p.dodged_attack.connect(func() -> void: evades[0] += 1)
	await _until(func() -> bool: return e.state == Enemy.State.ATTACK and e._t > e._windup - 0.1, 3.0)
	var from := p.global_position
	p.input.move = Vector2(1, 0)
	p.input.tap(&"dodge")
	await _ticks(2)
	t.eq(p.state, Player.State.DODGE, "dodge starts at once")
	t.ok(p.combatant.invulnerable, "iframes begin")
	await _secs(0.4)
	t.eq(_lost(p), 0.0, "the same blow misses a dodging player")
	t.ok(evades[0] > 0, "evasion is reported")
	p.input.move = Vector2.ZERO
	await _secs(0.4)
	t.ok(not p.combatant.invulnerable, "iframes end")
	var d := from.distance_to(p.global_position)
	t.ok(d > 3.2 and d < 6.0, "dodge distance %.2f" % d)


func _parry_and_block() -> void:
	var e := _dummy(Vector3(0, 0, -1.8), {"attacks": [_attack({"poise": 20})], "ai": "melee", "poise": 50})
	e._cd[&"hit"] = 0.0
	e.alert(p.combatant, false)
	var parries := [0]
	p.parry_landed.connect(func() -> void: parries[0] += 1)
	await _until(func() -> bool: return e.state == Enemy.State.ATTACK and e._t > e._windup - 0.06, 3.0)
	p.input.press(&"block")
	await _until(func() -> bool: return parries[0] > 0, 0.6)
	t.eq(parries[0], 1, "timed guard parries")
	t.eq(_lost(p), 0.0, "no damage through a parry")
	t.eq(e.state, Enemy.State.STAGGER, "the attacker staggers")
	p.input.release(&"block")
	await _ticks(10)
	var info: Array = []
	p.hit_landed.connect(func(_c: Combatant, i: DamageInfo, _a: float, _r: int) -> void: info.append(i))
	p.input.tap(&"light_attack")
	await _until(func() -> bool: return not info.is_empty(), 1.5)
	t.ok(not info.is_empty() and info[0].is_crit, "riposte is a certain critical")
	# Held guard
	await _reset()
	e = _dummy(Vector3(0, 0, -1.8), {"attacks": [_attack({"poise": 20})], "ai": "melee"})
	e._cd[&"hit"] = 0.0
	e.alert(p.combatant, false)
	p.camera.yaw = 0.0
	p.input.press(&"block")
	await _secs(0.4)
	var s := p.stamina
	await _until(func() -> bool: return p.stamina < s - 5.0, 4.0)
	t.ok(p.stamina < s - 5.0 or _lost(p) > 0.0, "blocking costs stamina")
	t.ok(_lost(p) < 8.0, "block reduces damage (%.1f)" % _lost(p))
	p.stamina = 2.0
	p.combatant.invulnerable = false
	var i := DamageInfo.new()
	i.source = e
	i.origin = e.global_position
	i.amount = 5.0
	i.poise = 40.0
	p.combatant.receive(i)
	t.eq(p.state, Player.State.STAGGER, "guard breaks without stamina")


func _stamina() -> void:
	p.stamina = 15.0
	p.input.move = Vector2(0, 1)
	p.input.tap(&"dodge")
	await _ticks(2)
	t.eq(p.state, Player.State.DODGE, "any stamina allows a dodge")
	t.ok(p.exhausted and p.stamina <= 0.0, "running dry exhausts")
	await _secs(0.6)
	p.input.tap(&"dodge")
	await _ticks(3)
	t.ok(p.state != Player.State.DODGE, "no dodge while empty")
	p.input.press(&"sprint")
	await _ticks(5)
	t.ok(not p.is_sprinting(), "no sprint while exhausted")
	p.input.release_all()
	t.ok(await _until(func() -> bool: return not p.exhausted, 4.0), "recovers")
	t.ok(p.stamina >= p.max_stamina() * 0.25, "after regaining a share")


func _buffer_and_cancel() -> void:
	p.input.move = Vector2(0, 1)
	p.input.tap(&"dodge")
	await _until(func() -> bool: return p.state == Player.State.DODGE and p._t > p._cancel - 0.12, 1.0)
	p.input.tap(&"light_attack")
	t.ok(await _until(func() -> bool: return p.state == Player.State.ATTACK, 0.3), "a press during the dodge comes out after it")
	await _until(func() -> bool: return p._fired, 1.0)
	p.input.tap(&"dodge")
	t.ok(await _until(func() -> bool: return p.state == Player.State.DODGE, 0.25), "recovery cancels into a dodge")
	await _reset()
	p.input.tap(&"light_attack")
	await _ticks(2)
	p.input.enabled = false
	p.input.press(&"dodge")
	t.ok(not p.input.is_buffered(&"dodge"), "closed input ignores presses")
	p.input.enabled = true
	p.input.press(&"light_attack")
	await _ticks(20)
	t.ok(not p.input.is_buffered(&"light_attack"), "stale presses expire")


func _kinds() -> void:
	var specs := {
		"melee_arc": [{"range": 3.0, "angle": 90, "hits": 2}, 1.8], "projectile": [{"speed": 24.0, "count": 1}, 9.0], "nova": [{"radius": 4.0}, 3.0],
		"ground_aoe": [{"range": 12.0, "radius": 2.0, "delay": 0.3, "duration": 0.0}, 8.0], "dash_strike": [{"distance": 7.0, "width": 1.6}, 4.0], "leap": [{"distance": 7.0, "radius": 3.0}, 6.0],
		"chain": [{"range": 12.0, "chains": 2}, 7.0], "beam": [{"range": 10.0, "duration": 0.8, "tick": 0.2}, 5.0], "trap": [{"radius": 2.5, "arm_time": 0.2, "duration": 5.0}, 1.6],
		"blink": [{"distance": 6.0, "radius": 3.0}, 6.0],
	}
	for kind: String in specs:
		await _reset()
		var a := {"id": StringName("k_" + kind), "kind": kind, "power": 1.0, "damage_type": &"fire", "cost": 0, "cooldown": 0.0, "cast_time": 0.0, "anim": "cast_forward"}
		a.merge(specs[kind][0])
		var d := _dummy(Vector3(0, 0, -specs[kind][1]))
		await _ticks(3)
		var from := p.global_position
		t.ok(p.use_ability_data(a), kind + " starts")
		await _until(func() -> bool: return _lost(d) > 0.0, 3.0)
		t.ok(_lost(d) > 0.0, kind + " damages")
		if kind in ["dash_strike", "leap", "blink"]:
			await _secs(0.5)
			t.ok(from.distance_to(p.global_position) > 2.5, kind + " moves the caster (%.1f)" % from.distance_to(p.global_position))
		await _until(func() -> bool: return p.state == Player.State.MOVE, 2.5)
		t.eq(p.state, Player.State.MOVE, kind + " hands control back")
	# Support kinds
	await _reset()
	p.combatant.health = 10.0
	p.use_ability_data({"id": &"h", "kind": "heal", "amount": 0.5, "anim": "cast_self"})
	await _secs(0.8)
	t.ok(p.combatant.health > p.combatant.max_health() * 0.45, "heal heals")
	var before := p.stats.mult(&"damage")
	p.use_ability_data({"id": &"b", "kind": "buff", "duration": 1.0, "mods": [{"stat": &"damage", "op": "inc", "value": 0.5}], "flags": {&"execute": 0.5}, "anim": "shout"})
	await _secs(0.7)
	t.near(p.stats.mult(&"damage"), before + 0.5, "buff raises a stat")
	t.near(p.flag(&"execute"), 0.5, "buff grants a flag")
	await _secs(1.2)
	t.near(p.stats.mult(&"damage"), before, "buff ends")
	t.near(p.flag(&"execute"), 0.0, "flag ends")
	await _reset()
	var d := _dummy(Vector3(0, 0, -5))
	var unit := {"id": &"u", "name": "Beast", "family": &"companion", "model": "wolf", "rig": "quadruped", "scale": 1.0, "tier": "normal", "health": 0.5, "damage": 1.0, "armor": 0, "poise": 30, "speed": 6.0, "xp": 0, "ai": "companion",
		"companion": true, "resist": {}, "loot": &"", "sounds": "", "attacks": [_attack({"anim": "attack_1", "windup": 0.3, "cooldown": 0.5})]}
	p.use_ability_data({"id": &"s", "kind": "summon", "unit": unit, "duration": 4.0, "count": 2, "anim": "summon"})
	await _secs(1.0)
	t.eq(p.executor.summons.size(), 2, "summon makes units")
	t.eq(p.executor.summons[0].combatant.team, 0, "on the player's side")
	t.ok(await _until(func() -> bool: return _lost(d) > 0.0, 4.0), "companions fight")
	await _secs(3.5)
	t.ok(p.executor.summons.all(func(s: Variant) -> bool: return not is_instance_valid(s)), "companions expire")
	var post := unit.duplicate(true)
	post.merge({"ai": "post", "speed": 0.0, "stationary": true, "attacks": [{"id": &"z", "anim": "attack_1", "kind": "chain", "range": 10.0, "chains": 1, "windup": 0.2, "active": 0.1, "recover": 0.2, "power": 0.5, "damage_type": &"storm", "cooldown": 0.5, "weight": 1, "telegraph": "none"}]}, true)
	d.combatant.health = d.combatant.max_health()
	p.use_ability_data({"id": &"tt", "kind": "summon", "unit": post, "duration": 4.0, "count": 1, "anim": "summon"})
	t.ok(await _until(func() -> bool: return _lost(d) > 0.0, 3.0), "totem strikes by itself")


func _cast(a: Dictionary) -> Cast:
	var base := {"id": &"g", "kind": "nova", "radius": 5.0, "power": 1.0, "damage_type": &"fire"}
	base.merge(a, true)
	var c := Cast.make(p, base)
	p.aim_cast(c)
	return c


func _generic_keys() -> void:
	var d := _dummy(Vector3(0, 0, -2.5), {"poise": 100, "speed": 3.0, "ai": "melee"})
	await _ticks(2)
	p.executor.perform(_cast({"status": {"id": &"burn", "chance": 1.0, "duration": 3.0, "potency": 0.5}}))
	t.ok(d.combatant.has_status(&"burn"), "status applies")
	var h := d.combatant.health
	await _secs(0.8)
	t.ok(d.combatant.health < h, "and ticks")
	d.combatant.statuses.clear()
	var at := d.global_position
	p.executor.perform(_cast({"knockback": 10.0}))
	await _secs(0.6)
	t.ok(d.global_position.z < at.z - 0.8, "knockback pushes away (%.2f)" % (at.z - d.global_position.z))
	at = d.global_position
	p.executor.perform(_cast({"knockback": -10.0}))
	await _secs(0.4)
	t.ok(d.global_position.z > at.z + 0.5, "negative knockback pulls")
	p.executor.perform(_cast({"poise": 500}))
	t.eq(d.state, Enemy.State.STAGGER, "poise staggers")
	p.executor.perform(_cast({"iframes": 0.3, "power": 0.0}))
	t.ok(p.combatant.invulnerable, "iframes")
	await _secs(0.4)
	t.ok(not p.combatant.invulnerable, "iframes end")
	p.executor.perform(_cast({"leave_ground": {"radius": 9.0, "duration": 2.0, "power": 1.0}}))
	h = d.combatant.health
	await _secs(1.3)
	t.ok(d.combatant.health < h, "leave_ground keeps burning")
	dir.clear()
	p.executor.perform(_cast({"power": 1.0, "repeat": 2}))
	h = d.combatant.health
	await _secs(0.35)
	var one := h - d.combatant.health
	await _secs(0.5)
	t.ok(one > 0.0 and h - d.combatant.health > one * 1.5, "repeat fires again")
	p.combatant.health = 20.0
	p.executor.perform(_cast({"heal_on_hit": 0.1, "power": 0.01}))
	t.near(p.combatant.health, 20.0 + p.combatant.max_health() * 0.1 * p.stats.mult(&"heal_power"), "heal_on_hit is a share of maximum health", 1.5)
	p.executor.perform(_cast({"self_buff": {"duration": 0.5, "mods": [{"stat": &"armor", "op": "flat", "value": 50}]}}))
	t.ok(p.stats.buffs.has(&"self_g"), "self_buff")
	# bonus_vs and consume_status
	d.combatant.statuses.clear()
	h = d.combatant.health
	p.executor.perform(_cast({"bonus_vs": {"status": &"mark", "more": 4.0}, "crit_chance": -1.0}))
	one = h - d.combatant.health
	d.combatant.apply_status(&"mark", 9.0)
	h = d.combatant.health
	p.executor.perform(_cast({"bonus_vs": {"status": &"mark", "more": 4.0}, "consume_status": &"mark", "crit_chance": -1.0}))
	t.ok(h - d.combatant.health > one * 4.0, "bonus_vs")
	t.ok(not d.combatant.has_status(&"mark"), "consume_status")
	# refund_on_crit, on_kill_reset, charges
	var a := {"id": &"r", "kind": "nova", "radius": 5.0, "power": 1.0, "damage_type": &"fire", "cost": 40, "cooldown": 9.0, "refund_on_crit": 0.5, "crit_chance": 1.0, "anim": "cast_self"}
	p.resource = 50.0
	p.use_ability_data(a)
	await _secs(0.6)
	t.ok(p.resource > 25.0, "refund_on_crit returns half (%.0f)" % p.resource)
	var weak := _dummy(Vector3(2, 0, 0), {"health": 1})
	a = {"id": &"k", "kind": "nova", "radius": 5.0, "power": 3.0, "damage_type": &"fire", "cost": 0, "cooldown": 9.0, "on_kill_reset": true, "anim": "cast_self"}
	await _until(func() -> bool: return p.state == Player.State.MOVE, 2.0)
	p.use_ability_data(a)
	t.ok(not p.executor.is_ready(a), "on cooldown")
	await _until(func() -> bool: return not is_instance_valid(weak) or weak.combatant.dead, 1.0)
	t.ok(p.executor.is_ready(a), "on_kill_reset")
	await _until(func() -> bool: return p.state == Player.State.MOVE, 2.0)
	a = {"id": &"c", "kind": "nova", "radius": 5.0, "power": 1.0, "cost": 0, "cooldown": 9.0, "charges": 2, "anim": "cast_self"}
	t.ok(p.use_ability_data(a), "first charge")
	await _until(func() -> bool: return p.state == Player.State.MOVE, 2.0)
	t.ok(p.use_ability_data(a), "second charge")
	await _until(func() -> bool: return p.state == Player.State.MOVE, 2.0)
	t.ok(not p.use_ability_data(a), "no third")
	t.eq(int(p.executor.cooldown_state(a).max_charges), 2, "HUD sees charges")
	# Projectile variants
	for v: Dictionary in [{"count": 3, "spread": 40.0}, {"pierce": 3}, {"homing": 6.0}, {"explode_radius": 3.0}, {"chains": 2}]:
		await _reset()
		var row: Array[Enemy] = []
		for k in 3:
			row.append(_dummy(Vector3([0.0, 0.0, 0.0][k] if v.has("pierce") else (k - 1) * 2.4, 0, -6 - k * 1.2 if v.has("pierce") or v.has("chains") else -6.0)))
		await _ticks(2)
		var spec := {"id": &"pr", "kind": "projectile", "speed": 22.0, "power": 1.0, "damage_type": &"frost", "anim": "cast_forward"}
		spec.merge(v)
		p.use_ability_data(spec)
		await _secs(1.5)
		var hit := row.filter(func(e: Enemy) -> bool: return _lost(e) > 0.0).size()
		t.ok(hit >= (1 if v.has("homing") else 2), "projectile %s hits %d" % [v.keys()[0], hit])
	await _reset()
	_dummy(Vector3(0, 0, -3))
	p.use_ability_data({"id": &"mw", "kind": "melee_arc", "range": 3.0, "angle": 360, "hits": 4, "power": 0.5, "anim": "spin_attack", "move_while_casting": true})
	p.input.move = Vector2(1, 0)
	await _secs(0.4)
	t.ok(p.global_position.x > 0.5, "move_while_casting")


func _statuses() -> void:
	var d := _dummy(Vector3(0, 0, -2))
	await _ticks(2)
	for id: StringName in Combatant.STATUS_IDS:
		d.combatant.statuses.clear()
		p.executor.perform(_cast({"status": {"id": id, "duration": 2.0, "potency": 0.3}}))
		t.ok(d.combatant.has_status(id), "applies %s" % id)
		t.ok(Enemy.status_wash(d.combatant).a > 0.0 or id in [&"sunder", &"mark"], "%s is visible" % id)
	p.combatant.apply_status(&"freeze", 0.5)
	p.input.move = Vector2(0, 1)
	var at := p.global_position
	await _secs(0.4)
	t.ok(at.distance_to(p.global_position) < 0.1, "frozen players stay put")
	await _secs(0.6)
	t.ok(at.distance_to(p.global_position) > 0.5, "and thaw")


func _costs_and_cooldowns() -> void:
	var a := {"id": &"x", "kind": "nova", "radius": 2.0, "power": 1.0, "cost": 30, "cooldown": 1.0, "anim": "cast_self"}
	p.resource = 20.0
	var why: Array = []
	var cb := func(_s: int, r: StringName) -> void: why.append(r)
	p.ability_failed.connect(cb)
	t.ok(not p.use_ability_data(a), "too expensive")
	t.eq(why, [&"cost"], "reason given")
	p.resource = 80.0
	t.ok(p.use_ability_data(a), "affordable")
	t.near(p.resource, 50.0, "pays", 2.0)
	await _until(func() -> bool: return p.state == Player.State.MOVE, 2.0)
	var s := p.executor.cooldown_state(a)
	t.ok(s.fraction <= 1.0 and s.total > 0.0, "cooldown state")
	t.ok(await _until(func() -> bool: return p.executor.is_ready(a), 1.5), "cooldown ends")
	# Cast time: interruptible, refunds.
	a = {"id": &"slow", "kind": "projectile", "speed": 20.0, "power": 1.0, "cost": 30, "cooldown": 8.0, "cast_time": 1.0, "anim": "cast_forward"}
	p.resource = 80.0
	p.use_ability_data(a)
	await _secs(0.4)
	t.ok(p.cast_fraction > 0.2, "cast bar runs")
	p.input.tap(&"dodge")
	await _ticks(3)
	t.eq(p.state, Player.State.DODGE, "dodge breaks a cast")
	t.near(p.resource, 80.0, "and the cost returns", 3.0)
	p.ability_failed.disconnect(cb)
	# Hotbar
	await _reset()
	var st := p.ability_state(0)
	t.ok(st.has("left") and st.has("affordable") and st.has("charges"), "hotbar state")
	p.input.tap(&"ability_1")
	await _ticks(3)
	t.ok(p.state == Player.State.CAST or p.ability_state(0).left > 0.0, "ability key uses the hotbar")


func _class_resource() -> void:
	_dummy(Vector3(0, 0, -2))
	p.resource = 0.0
	p.input.tap(&"light_attack")
	await _until(func() -> bool: return p.resource > 0.0, 1.5)
	var on_hit: float = db.cls(&"vanguard").resource.on_hit
	t.ok(p.resource >= on_hit * 0.8, "hits build the resource (%.1f)" % p.resource)
	p.resource = 50.0
	p.time_since_combat = 99.0
	for e: Enemy in dir.enemies.duplicate():
		e.queue_free()
	await _until(func() -> bool: return p.state == Player.State.MOVE, 2.0)
	p.time_since_combat = 99.0
	p.resource = 50.0
	await _secs(2.0)
	t.ok(p.resource < 48.0, "it decays out of combat")


func _flags() -> void:
	for id: StringName in db.Flags.ALL if db.get("Flags") else (load("res://data/flags.gd") as GDScript).get_script_constant_map().ALL:
		pass # every id below must stay in step with data/flags.gd; _all_data checks that none is unknown
	var on := func(id: StringName, v: float) -> void: p.stats.add_buff(&"flagtest", [], 99.0, {id: v})
	var d := _dummy(Vector3(0, 0, -2.0))
	await _ticks(2)
	var blow := func(extra := {}) -> float:
		d.combatant.statuses.clear() if not extra.has("keep") else null
		var h := d.combatant.health
		var c := _cast({"crit_chance": -1.0, "damage_type": &"physical"})
		c.basic = extra.get("basic", &"")
		c.hit(d.combatant, p.global_position)
		return h - d.combatant.health
	var plain: float = blow.call()
	d.rotation.y = 0.0 # its back to the player
	on.call(&"backstab", 1.0)
	t.ok(blow.call() > plain * 1.8, "backstab")
	on.call(&"execute", 1.0)
	d.combatant.health = d.combatant.max_health() * 0.2
	t.ok(blow.call() > plain * 1.8, "execute")
	d.combatant.health = d.combatant.max_health()
	on.call(&"stagger_damage", 1.0)
	d.reeling = true
	t.ok(blow.call() > plain * 1.8, "stagger_damage")
	d.reeling = false
	on.call(&"low_health_damage", 1.0)
	p.combatant.health = 5.0
	t.ok(blow.call() > plain * 1.8, "low_health_damage")
	p.combatant.health = p.combatant.max_health()
	on.call(&"resource_damage", 1.0)
	p.resource = p.max_resource()
	t.ok(blow.call() > plain * 1.8, "resource_damage")
	on.call(&"evade_crit", 1.0)
	p.flags.evaded()
	t.ok(blow.call() > plain * 2.5, "evade_crit")
	on.call(&"guard_counter", 1.0)
	p.flags.guarded(DamageInfo.new(), false)
	t.ok(blow.call() > plain * 1.8, "guard_counter")
	on.call(&"spend_empower", 1.0)
	p.flags.ability_used({}, 10.0, _cast({}))
	t.ok(blow.call({"basic": &"light"}) > plain * 1.8, "spend_empower")
	for pair: Array in [[&"basic_burn", &"burn"], [&"basic_chill", &"chill"], [&"basic_shock", &"shock"], [&"basic_poison", &"poison"]]:
		on.call(pair[0], 1.0)
		blow.call({"basic": &"light"})
		t.ok(d.combatant.has_status(pair[1]), String(pair[0]))
	on.call(&"freeze_shatter", 3.0)
	d.combatant.statuses.clear()
	d.combatant.apply_status(&"freeze", 3.0)
	t.ok(blow.call({"keep": true}) > plain * 2.5 and not d.combatant.has_status(&"freeze"), "freeze_shatter")
	on.call(&"shock_chain", 1.0)
	d.combatant.apply_status(&"shock", 3.0)
	t.ok(blow.call({"keep": true}) > plain * 1.4, "shock_chain")
	on.call(&"crit_bleed", 0.1)
	var bleeds: Array[float] = []
	for power: float in [0.5, 4.0]:
		d.combatant.statuses.clear()
		_cast({"crit_chance": 9.0, "damage_type": &"physical", "power": power}).hit(d.combatant, p.global_position)
		bleeds.append(d.combatant.statuses[&"bleed"].potency)
	t.near(bleeds[0], _cast({"damage_type": &"physical"}).damage() * 0.1 * p.stats.mult(&"status_power"), "crit_bleed is a share of weapon damage", 0.05)
	t.near(bleeds[0], bleeds[1], "whatever the hit")
	on.call(&"companion_heal", 0.1)
	p.combatant.health = 20.0
	p.flags.companion_hit()
	t.near(p.combatant.health, 20.0 + p.combatant.max_health() * 0.1, "companion_heal is a share of maximum health", 1.5)
	p.combatant.health = p.combatant.max_health()
	on.call(&"cheat_death", 0.3)
	_hurt(99999.0)
	t.ok(not p.combatant.dead and p.combatant.health > 1.0, "cheat_death")
	p.combatant.invulnerable = false
	on.call(&"resource_shield", 0.5)
	p.resource = 100.0
	_hurt(60.0)
	t.ok(p.resource < 95.0, "resource_shield")
	on.call(&"overheal_ward", 0.5)
	p.combatant.health = p.combatant.max_health()
	p.heal(50.0)
	t.ok(p.flags.ward > 40.0, "overheal_ward")
	_hurt(10.0)
	t.near(p.combatant.health, p.combatant.max_health(), "the ward absorbs", 2.0)
	p.flags.ward = 0.0
	on.call(&"hurt_nova", 1.0)
	d.combatant.health = d.combatant.max_health()
	_hurt(10.0)
	t.ok(_lost(d) > 0.0, "hurt_nova")
	on.call(&"kill_explode", 1.0)
	var weak := _dummy(Vector3(1.5, 0, -2), {"health": 1})
	await _ticks(2)
	d.combatant.health = d.combatant.max_health()
	var c := _cast({"power": 5.0})
	c.hit(weak.combatant, p.global_position)
	t.ok(weak.combatant.dead and _lost(d) > 0.0, "kill_explode")
	on.call(&"status_spread", 6.0)
	weak = _dummy(Vector3(1.5, 0, -2), {"health": 1})
	await _ticks(2)
	weak.combatant.apply_status(&"mark", 5.0)
	d.combatant.statuses.clear()
	_cast({"power": 5.0}).hit(weak.combatant, p.global_position)
	t.ok(d.combatant.has_status(&"mark"), "status_spread")
	on.call(&"blood_price", 0.02)
	p.resource = 0.0
	p.combatant.health = p.combatant.max_health()
	t.ok(p.use_ability_data({"id": &"bp", "kind": "nova", "radius": 1.0, "power": 1.0, "cost": 50, "cooldown": 0.0, "anim": "cast_self"}), "blood_price casts")
	t.ok(_lost(p) > 1.0, "for blood")
	await _until(func() -> bool: return p.state == Player.State.MOVE, 2.0)
	on.call(&"dodge_blink", 1.0)
	p.input.move = Vector2(1, 0)
	p.input.tap(&"dodge")
	await _ticks(2)
	t.ok(p.global_position.x > 3.0, "dodge_blink")
	p.input.move = Vector2.ZERO
	await _secs(0.8)
	on.call(&"light_projectile", 1.0)
	p.teleport(Vector3.ZERO + Vector3.UP * 0.02)
	p.rotation.y = 0.0
	d.global_position = Vector3(0, 0, -8)
	d.combatant.health = d.combatant.max_health()
	await _ticks(2)
	p.input.tap(&"light_attack")
	t.ok(await _until(func() -> bool: return _lost(d) > 0.0, 2.0), "light_projectile reaches 8 m")
	await _until(func() -> bool: return p.state == Player.State.MOVE, 2.0)
	on.call(&"unstoppable", 1.0)
	p.input.tap(&"light_attack")
	await _ticks(4)
	_hurt(1.0, 999.0)
	t.eq(p.state, Player.State.ATTACK, "unstoppable")


func _hurt(amount: float, poise := 0.0) -> void:
	var i := DamageInfo.new()
	i.amount = amount
	i.poise = poise
	i.origin = p.global_position + Vector3(0, 0, -1)
	p.combatant.receive(i)


func _enemy_attacks() -> void:
	# Every attack kind an enemy row can use lands on a still target.
	for a: Dictionary in [_attack(), _attack({"kind": "projectile", "range": 12.0, "speed": 18.0}), _attack({"kind": "nova", "radius": 4.0, "range": 4.0, "telegraph": "circle"}), _attack({"kind": "ground_aoe", "range": 10.0, "radius": 2.0, "delay": 0.5, "telegraph": "circle"}),
			_attack({"kind": "dash_strike", "range": 8.0, "distance": 8.0, "width": 1.4, "telegraph": "line"}), _attack({"kind": "leap", "range": 8.0, "distance": 8.0, "radius": 1.8, "telegraph": "glint"}), _attack({"kind": "beam", "range": 9.0, "duration": 0.8, "tick": 0.2, "telegraph": "line"}),
			_attack({"kind": "chain", "range": 9.0, "chains": 1}), _attack({"kind": "melee_arc", "range": 4.0, "angle": 60, "hits": 3, "active": 0.4, "telegraph": "cone"})]:
		await _reset()
		var e := _dummy(Vector3(0, 0, -3.8), {"attacks": [a], "ai": "melee", "speed": 3.0})
		e._cd[&"hit"] = 0.0
		e.alert(p.combatant, false)
		t.ok(await _until(func() -> bool: return _lost(p) > 0.0, 5.0), "enemy %s lands" % a.kind)
	await _reset()
	var mob := _dummy(Vector3(0, 0, -2), {"poise": 10, "ai": "melee", "attacks": [_attack()]})
	_cast({"poise": 20}).hit(mob.combatant, p.global_position)
	t.eq(mob.state, Enemy.State.STAGGER, "small foes stagger")
	var m1 := Enemy.spawn(&"gloam_wolf", 1, Vector3(9, 0, 9), {"parent": stage})
	var m2 := Enemy.spawn(&"gloam_wolf", 20, Vector3(12, 0, 9), {"parent": stage})
	t.ok(m2.combatant.max_health() > m1.combatant.max_health() * 4.0, "health scales with level")
	t.ok(m2.stats.value(&"weapon_damage") > m1.stats.value(&"weapon_damage") * 2.0, "damage scales with level")


func _tokens() -> void:
	p.combatant.invulnerable = true
	p._iframes = 999.0
	var who := {}
	for i in 6:
		Enemy.spawn(&"gloam_wolf", 1, Vector3(cos(i) * 6.0, 0, sin(i) * 6.0), {"parent": stage, "group": &"g"})
	await _ticks(2)
	dir.enemies[0].alert(p.combatant)
	var most := 0
	var woke := false
	for i in 60 * 12:
		await tree.physics_frame
		var n := 0
		for e in dir.enemies:
			if e.state == Enemy.State.ATTACK:
				n += 1
				who[e] = true
		most = maxi(most, n)
		woke = woke or dir.enemies.all(func(e: Enemy) -> bool: return e.engaged())
	t.ok(woke, "the pack wakes together")
	t.ok(most >= 1 and most <= int(CombatDirector.MELEE_TOKENS), "at most %d attack at once (saw %d)" % [int(CombatDirector.MELEE_TOKENS), most])
	t.ok(who.size() >= 4, "they take turns (%d of 6 attacked)" % who.size())
	p._iframes = 0.0
	p.combatant.invulnerable = false


func _perception() -> void:
	var e := Enemy.spawn(&"gloam_wolf", 1, Vector3(0, 0, -9), {"parent": stage, "facing": 0.0}) # looking away
	await _secs(0.6)
	t.ok(not e.engaged(), "does not see behind itself")
	e.rotation.y = PI
	t.ok(await _until(func() -> bool: return e.engaged(), 1.5), "sees ahead")
	p.teleport(Vector3(0, 0.02, 60))
	t.ok(await _until(func() -> bool: return e.state == Enemy.State.RETURN, 3.0), "gives up beyond its leash")
	p.teleport(Vector3(0, 0.02, 74))
	t.ok(await _until(func() -> bool: return e.lod == 2, 3.0), "sleeps when far")
	t.ok(not e.is_physics_processing(), "asleep costs nothing")
	p.teleport(Vector3(0, 0.02, 20))
	t.ok(await _until(func() -> bool: return e.lod == 0, 3.0), "wakes again")


func _elites() -> void:
	t.ok(EliteMods.all().size() >= 10, "at least ten modifiers")
	for id: StringName in EliteMods.all():
		await _reset()
		p._iframes = 999.0
		p.combatant.invulnerable = true
		var e := _dummy(Vector3(0, 0, -3), {"ai": "melee", "speed": 3.0, "health": 200, "attacks": [_attack()]}, {"modifiers": [id]})
		t.eq(e.modifiers, [id] as Array[StringName], "%s attaches" % id)
		t.ok(e.visual._rim.a > 0.0, "%s glows" % id)
		for k: StringName in e._cd:
			e._cd[k] = 0.0
		e._blink_cd = minf(e._blink_cd, 0.5)
		e.alert(p.combatant, false)
		await _secs(1.2)
		if e.max_shield > 0.0:
			_cast({"power": 1.0}).hit(e.combatant, p.global_position)
			t.eq(e.combatant.health, e.combatant.max_health(), "the ward takes the blow first")
		p._iframes = 0.0
		p.combatant.invulnerable = false
		p.combatant.health = p.combatant.max_health()
		p.teleport(e.global_position + Vector3(2.0, 0, 0))
		var n := dir.enemies.size()
		_cast({"power": 500.0}).hit(e.combatant, p.global_position)
		_cast({"power": 500.0}).hit(e.combatant, p.global_position)
		t.ok(e.combatant.dead, "%s dies" % id)
		if id == &"legion":
			t.eq(dir.enemies.size(), n + 1, "splits in two")
		if id == &"volatile":
			t.ok(await _until(func() -> bool: return _lost(p) > 0.0, 2.0), "bursts after death")


func _factions() -> void:
	p.teleport(Vector3(0, 0.02, 25))
	var a := Enemy.spawn(&"gloam_wolf", 1, Vector3(-3, 0, 0), {"parent": stage, "team": 1, "facing": -PI * 0.5})
	var b := Enemy.spawn(&"gloam_wolf", 1, Vector3(3, 0, 0), {"parent": stage, "team": 2, "facing": PI * 0.5})
	t.ok(await _until(func() -> bool: return _lost(a) > 0.0 or _lost(b) > 0.0, 12.0), "hostile factions fight")


func _boss() -> void:
	var said: Array = []
	var cb := func(_b: Node3D, title: String) -> void: said.append(title)
	var off: Array = []
	var cb2 := func(_b: Node3D) -> void: off.append(true)
	events.boss_engaged.connect(cb)
	events.boss_disengaged.connect(cb2)
	var b := Enemy.spawn(BossKits.row(&"hroda"), 3, Vector3(0, 0, -8), {"parent": stage, "facing": PI}) as Boss
	t.ok(b != null, "boss scene")
	p.combatant.invulnerable = true
	p._iframes = 9999.0
	await _until(func() -> bool: return b.awake, 2.0)
	t.eq(said.size(), 1, "boss bar raised")
	t.ok(b.combatant.invulnerable, "entrance cannot be interrupted")
	await _until(func() -> bool: return b._transition <= 0.0, 4.0)
	t.eq(b.phase, 0, "phase one")
	t.ok(await _until(func() -> bool: return b.state == Enemy.State.ATTACK, 8.0), "it attacks")
	var marks := b.phase_marks()
	t.eq(marks.size(), 2, "two marks on the bar")
	for k in 2:
		b.combatant.health = b.combatant.max_health() * (marks[k] - 0.01)
		t.ok(await _until(func() -> bool: return b.phase == k + 1, 1.0), "phase %d" % (k + 2))
		t.ok(b.combatant.invulnerable, "transition is protected")
		await _until(func() -> bool: return b._transition <= 0.0, 4.0)
		t.ok(not b.combatant.invulnerable, "then open again")
		var allowed: Array = b._phases[k + 1].attacks
		var used := {}
		for i in 60 * 10:
			await tree.physics_frame
			if b.state == Enemy.State.ATTACK:
				used[b._attack.id] = true
		t.ok(not used.is_empty() and used.keys().all(func(x: StringName) -> bool: return x in allowed), "phase %d uses its own attacks %s" % [k + 2, used.keys()])
	for n: String in CharacterVisual.BOSS_CLIPS:
		var clip := b.visual.resolve(StringName(n))
		t.ok(String(clip) == n or String(clip) in CharacterVisual.BOSS_CLIPS[n], "%s has a fitting clip (%s)" % [n, clip])
	_cast({"power": 99999.0}).hit(b.combatant, p.global_position)
	t.ok(b.combatant.dead, "falls (%s, %s)" % [Enemy.State.keys()[b.state], b.combatant.invulnerable])
	t.eq(off.size(), 1, "boss bar lowered")
	t.ok(game.world_state.bosses.has("hroda"), "recorded in the world")
	events.boss_engaged.disconnect(cb)
	events.boss_disengaged.disconnect(cb2)
	p._iframes = 0.0


func _death() -> void:
	p.teleport(Vector3(20, 0.02, 20))
	events.waybell_rung.emit("test")
	p.teleport(Vector3(0, 0.02, 0))
	var died := [0, 0]
	var a := func() -> void: died[0] += 1
	var b := func() -> void: died[1] += 1
	events.player_died.connect(a)
	events.player_respawned.connect(b)
	game.character.flasks = 0
	_hurt(99999.0)
	await _ticks(2)
	t.eq(died[0], 1, "player_died")
	t.eq(p.state, Player.State.DEAD, "dead")
	p.input.move = Vector2(1, 0)
	p.input.tap(&"light_attack")
	await _secs(0.5)
	t.eq(p.state, Player.State.DEAD, "the dead do not act")
	p.input.release_all()
	p.respawn()
	await _ticks(3)
	t.eq(died[1], 1, "player_respawned")
	t.ok(p.global_position.distance_to(Vector3(20, 0, 20)) < 1.0, "at the last waybell")
	t.eq(p.combatant.health, p.combatant.max_health(), "whole again")
	t.eq(game.character.flasks, game.character.max_flasks, "flasks refilled")
	events.player_died.disconnect(a)
	events.player_respawned.disconnect(b)


func _loot_and_xp() -> void:
	var killed := []
	var cb := func(_e: Node3D, id: StringName, _l: int, tier: String) -> void: killed.append([id, tier])
	events.enemy_killed.connect(cb)
	var xp: int = game.character.xp
	var lvl: int = game.character.level
	var e := Enemy.spawn(&"gloam_wolf", 1, Vector3(0, 0, -2), {"parent": stage})
	_cast({"power": 500.0}).hit(e.combatant, p.global_position)
	t.eq(killed, [[&"gloam_wolf", "normal"]], "enemy_killed")
	t.ok(game.character.xp > xp or game.character.level > lvl, "experience")
	events.enemy_killed.disconnect(cb)
	var tolls: int = game.character.tolls
	LootPickup.spawn({"uid": 0, "base": &"tolls", "rarity": &"common", "name": "Tolls", "qty": 25, "affixes": []}, p.global_position + Vector3(1, 0, 0), stage)
	t.ok(await _until(func() -> bool: return game.character.tolls >= tolls + 25, 5.0), "coins fly to the player")
	var n: int = game.character.bag.size()
	var item: Dictionary = game.character.make_item(&"worn_greatsword")
	item.uid = 0
	LootPickup.spawn(item, p.global_position + Vector3(1, 0, 0), stage)
	t.ok(await _until(func() -> bool: return game.character.bag.size() == n + 1, 5.0), "items reach the bag")


func _mount_flask_interact() -> void:
	p.combatant.health = 20.0
	game.character.flasks = 2
	p.input.tap(&"flask")
	await _secs(1.4)
	t.ok(p.combatant.health > 40.0, "flask heals")
	t.eq(game.character.flasks, 1, "and is spent")
	p.time_since_combat = 99.0
	t.ok(p.mount({"model": "horse", "speed": 12.0, "turn": 150.0, "jump": 1.6}), "mounts")
	await _secs(0.8)
	t.ok(p.is_mounted(), "riding")
	var at := p.global_position
	p.input.move = Vector2(0, 1)
	await _secs(2.0)
	t.ok(at.distance_to(p.global_position) > 14.0, "a mount is fast (%.1f m)" % at.distance_to(p.global_position))
	p.input.move = Vector2.ZERO
	p.input.tap(&"mount")
	await _ticks(4)
	t.ok(not p.is_mounted(), "dismounts")
	await _secs(0.5)
	var s: GDScript = GDScript.new()
	s.source_code = "extends Area3D\nvar used := 0\nfunc interact(_p: Node) -> void:\n\tused += 1\nfunc prompt() -> String:\n\treturn \"Touch\"\n"
	s.reload()
	var area := Area3D.new()
	area.set_script(s)
	area.collision_layer = 8
	area.add_to_group(&"interactable")
	var c := CollisionShape3D.new()
	c.shape = SphereShape3D.new()
	area.add_child(c)
	stage.add_child(area)
	area.global_position = p.global_position + Vector3(0, 0.5, -1.2)
	t.ok(await _until(func() -> bool: return p.interact_target == area, 1.0), "finds an interactable")
	p.input.tap(&"interact")
	await _secs(0.7)
	t.eq(area.get("used"), 1, "interacts once")
	area.queue_free()


func _lock() -> void:
	var a := _dummy(Vector3(-2, 0, -6))
	var b := _dummy(Vector3(3, 0, -6))
	await _ticks(3)
	p.input.tap(&"lock_on")
	t.eq(p.lock_target, a.combatant, "locks the nearest to the view")
	p.cycle_lock(1.0)
	t.eq(p.lock_target, b.combatant, "switches right")
	b.combatant.health = 1.0
	_cast({"power": 99.0}).hit(b.combatant, p.global_position)
	await _ticks(3)
	t.eq(p.lock_target, a.combatant, "moves on when the target dies")
	p.input.tap(&"lock_on")
	t.eq(p.lock_target, null, "releases")


## An enemy that charges goes through an evading player instead of shoving them along, and turns back for the next pass.
func _charges() -> void:
	p.combatant.invulnerable = true
	p._iframes = 999.0
	var e := _dummy(Vector3(0, 0, -5), {"attacks": [_attack({"kind": "dash_strike", "range": 14.0, "distance": 14.0, "width": 2.0, "telegraph": "line", "repeat": 2, "repeat_gap": 0.6})], "ai": "melee", "speed": 3.0})
	e._cd[&"hit"] = 0.0
	e.alert(p.combatant, false)
	await _until(func() -> bool: return e.state == Enemy.State.ATTACK, 3.0)
	var far := 0.0
	while e.state == Enemy.State.ATTACK:
		await tree.physics_frame
		far = maxf(far, e.flat_distance(p))
	t.ok(p.global_position.length() < 2.0, "not bulldozed (%.1f m)" % p.global_position.length())
	t.ok(far > 4.0 and far < 16.0, "repeated charges wheel round (%.1f m away at most)" % far)
	p._iframes = 0.0


## Whatever the tables hold: every ability of every class runs, every enemy fights, every flag is known to FlagEffects.
func _all_data() -> void:
	for cls: StringName in db.Classes.ALL:
		await _reset(cls)
		_dummy(Vector3(0, 0, -2.5), {}, {"facing": 0.0})
		for id: Variant in db.cls(cls).abilities:
			if not db.Abilities.ALL.has(id):
				continue
			p.resource = 999.0
			p.executor.cooldowns.clear()
			t.ok(p.use_ability_data(game.character.ability(StringName(id))), "%s starts" % id)
			await _until(func() -> bool: return p.state == Player.State.MOVE, 5.0)
			t.eq(p.state, Player.State.MOVE, "%s finishes" % id)
	var source := FileAccess.get_file_as_string("res://actors/player/flag_effects.gd") + FileAccess.get_file_as_string("res://actors/player/player.gd") + FileAccess.get_file_as_string("res://core/character_data.gd")
	for f: Variant in (load("res://data/flags.gd") as GDScript).get_script_constant_map().ALL:
		t.ok(source.contains("&\"%s\"" % f), "flag %s is implemented" % f)
	for id: StringName in db.Enemies.ALL:
		await _reset()
		p.combatant.invulnerable = true
		p._iframes = 999.0
		var e := Enemy.spawn(id, 5, Vector3(0, 0, -3.0), {"parent": stage, "facing": PI})
		e.alert(p.combatant, false)
		var acted := await _until(func() -> bool: return e.state == Enemy.State.ATTACK, 9.0)
		t.ok(acted or e.row.get("attacks", []).is_empty() or e._ai == "flee" or e.row.get("companion", false), "%s attacks (%s)" % [id, _why(e)])
		await _secs(0.5)
	await _every_foe_lands_a_blow()


## What an enemy that did not act was doing, so a failure explains itself.
func _why(e: Enemy) -> String:
	var gap := e.flat_distance(p) - e.radius - HitQuery.radius_of(p)
	return "state %d, lod %d, gap %.2f, seen %s, retreat %.2f, token %s, cooldowns %s, at %s" % [e.state, e.lod, gap,
		HitQuery.clear(e.combatant, HitQuery.center_of(e), HitQuery.center_of(p)), e._retreat, dir._grants.has(e.get_instance_id()), e._cd, e.global_position]


## Big bodies and bosses alike close the distance and connect: from 6 m every fighter lands a real blow within 15 s of game time.
func _every_foe_lands_a_blow() -> void:
	var hits := [0]
	var count := func(_i: DamageInfo, _a: float) -> float:
		hits[0] += 1
		return 0.0
	for id: StringName in db.Enemies.ALL:
		var row: Dictionary = db.enemy(id)
		if row.get("attacks", []).is_empty() or row.get("companion", false) or String(row.get("ai", "")) in ["flee", "post"]:
			continue
		await _reset()
		var old: Callable = p.combatant.damage_filter
		p.combatant.damage_filter = count
		hits[0] = 0
		var e := Enemy.spawn(id, 5, Vector3(0, 0, -6.0), {"parent": stage, "facing": PI})
		e.alert(p.combatant, false)
		for k in 900:
			if hits[0] > 0:
				break
			p.combatant.health = p.combatant.max_health()
			await tree.physics_frame
		t.ok(hits[0] > 0, "%s (scale %.1f) reaches and hits the player (%s)" % [id, float(row.get("scale", 1.0)), _why(e)])
		p.combatant.damage_filter = old


func _performance() -> void:
	p._iframes = 9999.0
	p.combatant.invulnerable = true
	for i in 20:
		Enemy.spawn(&"gloam_wolf", 1, Vector3(cos(i) * 8.0, 0, sin(i) * 8.0), {"parent": stage, "group": &"g"})
	dir.enemies[0].alert(p.combatant)
	await _secs(2.0)
	var total := 0
	var worst := 0
	for k in 120:
		await tree.physics_frame
		var a := Time.get_ticks_usec()
		for e in dir.enemies:
			e._physics_process(1.0 / 60.0)
		var us := Time.get_ticks_usec() - a
		total += us
		worst = maxi(worst, us)
	print("    20 enemies: %.2f ms per tick, worst %.2f ms (body physics included)" % [total / 120000.0, worst / 1000.0])
	t.ok(total / 120000.0 < 4.0, "20 active enemies stay under 4 ms (%.2f)" % (total / 120000.0))
