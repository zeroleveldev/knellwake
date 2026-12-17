class_name Population
extends Node
## Keeps enemies around the player: wandering groups seeded per chunk, plus the garrisons of camps, ruins and barrows.
## Groups come back some minutes after they are cleared, or when the player rests at a waybell.

const Biomes := preload("res://data/biomes.gd")
const WAKE := 2 ## chunk rings that hold enemies
const CAP := [14, 20, 26] ## live enemies, by quality
const RETURN_SECONDS := 600.0
const GROUP_CHANCE := 0.5
const GARRISON := {&"camp": [3, 5, 0.35], &"ruin": [2, 4, 0.5], &"barrow": [3, 4, 1.0], &"landmark": [1, 3, 0.3]} ## min, max, chance of an elite
const PACK := {&"wolf": [2, 4], &"rime_wolf": [2, 4], &"cinder_hound": [2, 4], &"scarab": [3, 5], &"shardling": [2, 4], &"wisp": [2, 3]}

var world: World
var _groups: Dictionary[String, Dictionary] = {} ## id -> {enemies: Array, spot: Vector3}
var _cleared: Dictionary[String, float] = {} ## id -> time when it may return
var _clock := 0.0
var _next_scan := 0.0


func _ready() -> void:
	Events.waybell_rung.connect(func(_id: String) -> void: _cleared.clear())
	Events.player_respawned.connect(func() -> void: _cleared.clear())


func _physics_process(delta: float) -> void:
	if Game.state != Game.State.PLAYING:
		return
	_clock += delta
	if _clock < _next_scan:
		return
	_next_scan = _clock + 0.5
	_retire()
	_wake()


func live_count() -> int:
	var n := 0
	for g in _groups.values():
		n += g.enemies.size()
	return n


func _retire() -> void:
	for id: String in _groups.keys():
		var g := _groups[id]
		g.enemies = g.enemies.filter(func(e: Variant) -> bool: return is_instance_valid(e) and not e.combatant.dead)
		if g.enemies.is_empty():
			_groups.erase(id)
			_cleared[id] = _clock + RETURN_SECONDS
		elif g.spot.distance_to(world.focus) > TerrainChunk.SIZE * (WAKE + 1.5) and not g.enemies.any(func(e: Enemy) -> bool: return e.engaged()):
			for e: Enemy in g.enemies:
				e.queue_free()
			_groups.erase(id)


func _wake() -> void:
	var here := World.key_of(world.focus)
	for z in range(-WAKE, WAKE + 1):
		for x in range(-WAKE, WAKE + 1):
			var k := here + Vector2i(x, z)
			var c: TerrainChunk = world.chunks.get(k)
			if c == null or not c.solid or c.stage != TerrainChunk.Stage.DONE:
				continue
			for g in groups_in(world.plan, k):
				if _groups.has(g.id) or _cleared.get(g.id, 0.0) > _clock or live_count() + g.size > CAP[Settings.quality()]:
					continue
				# Never pop in next to the player.
				if g.spot.distance_to(world.focus) < 38.0:
					continue
				_spawn(g)
				return # one group per scan spreads the cost


## What a chunk holds, always the same for the same seed.
static func groups_in(plan: WorldPlan, k: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lo := Vector2(k) * TerrainChunk.SIZE
	var area := Rect2(lo, Vector2.ONE * TerrainChunk.SIZE)
	for s in plan.sites:
		if GARRISON.has(s.kind) and area.has_point(s.pos):
			var gar: Array = GARRISON[s.kind]
			var r := RandomNumberGenerator.new()
			r.seed = hash([plan.world_seed, s.id])
			out.append({"id": s.id, "spot": Vector3(s.pos.x, s.height, s.pos.y), "size": r.randi_range(gar[0], gar[1]), "elite": r.randf() < gar[2], "spread": s.radius * 0.6, "seed": r.seed})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([plan.world_seed, k.x, k.y, "pop"])
	if rng.randf() < GROUP_CHANCE:
		for attempt in 6:
			var p := lo + Vector2(rng.randf(), rng.randf()) * TerrainChunk.SIZE
			var h := plan.height_at(p.x, p.y)
			if h < plan.water_level_at(p.x, p.y) + 0.5 or plan.in_site(p.x, p.y, 22.0) or plan.road_at(p.x, p.y, 5.0):
				continue
			if absf(plan.height_at(p.x + 4.0, p.y) - h) + absf(plan.height_at(p.x, p.y + 4.0) - h) > 4.0:
				continue
			out.append({"id": "wild:%d:%d" % [k.x, k.y], "spot": Vector3(p.x, h, p.y), "size": 0, "elite": rng.randf() < 0.1, "spread": 5.0, "seed": rng.seed})
			break
	return out


func _spawn(g: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = g.seed
	var biome := world.biome_at(g.spot.x, g.spot.z)
	var level := world.level_at(g.spot.x, g.spot.z)
	var lead := Biomes.pick_enemy(biome, rng)
	var family := StringName(DB.enemy(lead).get("family", &""))
	var size: int = g.size
	if size == 0:
		var span: Array = PACK.get(family, [1, 2])
		size = rng.randi_range(span[0], span[1])
	var band: Array = WorldPlan.LEVELS[biome]
	if level <= band[0] + 1 and biome == &"gloamwood":
		size = mini(size, 2) # the first minutes are for learning
	var made: Array = []
	for i in size:
		var a := TAU * i / size + rng.randf()
		var at: Vector3 = g.spot + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.5, maxf(2.0, g.spread))
		at.y = world.height_at(at.x, at.z) + 0.1
		if at.y < world.water_level_at(at.x, at.z):
			continue
		# A group is one family, so it reads and fights as one.
		var id := lead
		for attempt in 4:
			var other := Biomes.pick_enemy(biome, rng)
			if DB.enemy(other).get("family", &"") == family:
				id = other
				break
		var options := {"group": StringName(g.id), "parent": world, "toll_tier": int(Game.world_state.toll_tier)}
		if i == 0 and g.elite:
			options["random_modifiers"] = 1 if level < 12 else 2
		var e := Enemy.spawn(id, level, at, options)
		if e:
			made.append(e)
	if not made.is_empty():
		_groups[g.id] = {"enemies": made, "spot": g.spot}
