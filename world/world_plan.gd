class_name WorldPlan
extends RefCounted
## The whole world in outline, a pure function of the seed: biomes, rivers, sites, roads, bridges.
## Roads and trails form one connected graph whose heights are solved to never exceed MAX_GRADE, and terrain is
## shaped to them, so every site on the network can be walked to in every world.

const SIZE := 3072.0
const HALF := SIZE * 0.5
const N := 128 ## cells per side
const CELL := SIZE / N
const SEA := 0.0
const MAX_GRADE := 0.38
const BLEND := 130.0 ## metres over which neighbouring biomes mix
const HASH := 48.0 ## spatial hash cell for roads, rivers and sites
const BIOMES: Array[StringName] = [&"gloamwood", &"mirefen", &"saltbone", &"hoarpeaks", &"cinderreach", &"glasswild"]
const LEVELS := {&"gloamwood": [1, 7], &"mirefen": [6, 13], &"saltbone": [12, 19], &"hoarpeaks": [18, 25], &"cinderreach": [23, 30], &"glasswild": [27, 30]}
## base height, hills, ridges, dunes, terraces (metres)
const SHAPE := {
	&"gloamwood": [15.0, 13.0, 0.0, 0.0, 0.0], &"mirefen": [1.6, 3.2, 0.0, 0.0, 0.0], &"saltbone": [11.0, 4.0, 0.0, 9.0, 0.0],
	&"hoarpeaks": [42.0, 12.0, 75.0, 0.0, 0.0], &"cinderreach": [24.0, 8.0, 44.0, 0.0, 6.0], &"glasswild": [22.0, 6.0, 0.0, 0.0, 26.0],
}
const FIELDS := 5
## kind: [count per biome, radius, spacing to any other site, road class (2 road, 1 trail, 0 hidden)]
const SITE_KINDS := {
	&"settlement": [1, 46.0, 260.0, 2], &"warden": [1, 38.0, 240.0, 2], &"dungeon": [2, 20.0, 190.0, 2], &"waybell": [2, 12.0, 170.0, 2],
	&"ruin": [3, 26.0, 120.0, 1], &"camp": [4, 16.0, 100.0, 1], &"shrine": [2, 10.0, 100.0, 1], &"barrow": [1, 14.0, 100.0, 1],
	&"vault": [1, 12.0, 90.0, 0], &"cache": [4, 5.0, 70.0, 0], &"landmark": [2, 22.0, 120.0, 1],
}
const ROAD_HALF_WIDTH := {1: 1.4, 2: 2.6}

var world_seed := 0
var centres: PackedVector2Array ## one per biome, indexed like BIOMES
var sites: Array[Dictionary] = [] ## {id, kind, biome, index, pos: Vector2, height, radius, road, level, yaw}
var rivers: Array[Dictionary] = [] ## {points: PackedVector2Array, water: PackedFloat32Array, width: PackedFloat32Array}
var road_nodes: Dictionary[int, Dictionary] = {} ## cell id -> {pos: Vector2, height, floor}
var road_edges: Dictionary[Vector2i, int] = {} ## (low id, high id) -> road class
var bridges: Array[Dictionary] = [] ## {a: Vector3, b: Vector3, half_width}

var _rng := RandomNumberGenerator.new()
var _warp := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _ridges := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _coast := FastNoiseLite.new()
var _fields := PackedFloat32Array() ## (N + 1)^2 * FIELDS
var _mix := PackedFloat32Array() ## (N + 1)^2 * 6 biome weights
var _dominant := PackedByteArray()
var _purity := PackedFloat32Array()
var _ground := PackedFloat32Array() ## natural height at each cell centre
var _grid := AStarGrid2D.new()
var _road_hash: Dictionary[Vector2i, Array] = {}
var _river_hash: Dictionary[Vector2i, Array] = {}
var _site_hash: Dictionary[Vector2i, Array] = {}


## Generation in steps, so a loading screen can keep drawing. Call each in order.
func steps(p_seed: int) -> Array[Callable]:
	world_seed = p_seed
	return [_begin, _plan_fields, _plan_ground, _plan_rivers, _plan_sites, _plan_roads, _solve_roads, _plan_bridges]


func generate(p_seed: int) -> void:
	for s in steps(p_seed):
		s.call()


# --- queries ---

func height_at(x: float, z: float) -> float:
	var h := natural_height(x, z)
	var p := Vector2(x, z)
	var key := _key(p)
	for s: Dictionary in _site_hash.get(key, []):
		var d := p.distance_to(s.pos)
		h = lerpf(s.height, h, smoothstep(s.radius, s.radius + 26.0, d))
	var road := _nearest_road(p, key)
	if road.x < 1e9:
		h = lerpf(road.y, h, smoothstep(road.z + 0.8, road.z + 15.0, road.x))
	var river := _nearest_river(p, key)
	if river.x < 1e9:
		var w := river.z
		if river.x < w:
			h = river.y - 0.3 - 1.9 * (1.0 - pow(river.x / w, 2.0))
		else:
			var t := smoothstep(w, w + 24.0, river.x)
			var bank := lerpf(river.y - 0.3, river.y + 0.7, clampf((river.x - w) / 2.5, 0.0, 1.0))
			# Outside the channel a road embankment wins over the bank.
			if road.x < road.z + 0.8:
				t = smoothstep(w, w + 2.5, river.x)
			h = lerpf(bank, h, t)
	return h


func water_level_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var river := _nearest_river(p, _key(p))
	if river.x < river.z + 1.0:
		return maxf(river.y, SEA)
	return SEA


func biome_at(x: float, z: float) -> StringName:
	var mix := mix_at(x, z)
	var top := 0
	for b in 6:
		if mix[b] > mix[top]:
			top = b
	return BIOMES[top]


## Smooth biome weights, indexed like BIOMES, for colours and mixed scenery at borders.
func mix_at(x: float, z: float) -> PackedFloat32Array:
	var gx := clampf((x + HALF) / CELL, 0.0, N - 0.001)
	var gz := clampf((z + HALF) / CELL, 0.0, N - 0.001)
	var fx := gx - int(gx)
	var fz := gz - int(gz)
	var a := (int(gz) * (N + 1) + int(gx)) * 6
	var c := a + (N + 1) * 6
	var out := PackedFloat32Array()
	out.resize(6)
	for b in 6:
		out[b] = lerpf(lerpf(_mix[a + b], _mix[a + 6 + b], fx), lerpf(_mix[c + b], _mix[c + 6 + b], fx), fz)
	return out


## 0..1, how far inside its biome a point is.
func purity_at(x: float, z: float) -> float:
	var c := cell_of(Vector2(x, z))
	return _purity[c.y * N + c.x]


## Rises from the side of the biome facing the previous one to the far side.
func level_at(x: float, z: float) -> int:
	var id := biome_at(x, z)
	var i := BIOMES.find(id)
	var band: Array = LEVELS[id]
	var entry := centres[i - 1] if i > 0 else _start()
	var d := Vector2(x, z).distance_to(entry)
	var t := inverse_lerp(60.0, 720.0, d) if i == 0 else inverse_lerp(0.4, 1.4, d / maxf(1.0, entry.distance_to(centres[i])))
	return roundi(lerpf(band[0], band[1], clampf(t, 0.0, 1.0)))


## 0 none, else the road class, for painting the ground. `margin` widens the test.
func road_at(x: float, z: float, margin := 0.0) -> int:
	var p := Vector2(x, z)
	var r := _nearest_road(p, _key(p))
	return 0 if r.x > r.z + margin else (2 if r.z > 2.0 else 1)


## Broad patches, about -1..1, for colour variation and groves.
func patch_at(x: float, z: float) -> float:
	return _detail.get_noise_2d(x * 0.7 + 300.0, z * 0.7)


func in_site(x: float, z: float, margin := 0.0) -> bool:
	var p := Vector2(x, z)
	for s: Dictionary in _site_hash.get(_key(p), []):
		if p.distance_to(s.pos) < s.radius + margin:
			return true
	return false


## 0..1 soft-edged road cover, for painting the ground.
func road_cover(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var r := _nearest_road(p, _key(p))
	return smoothstep(r.z + 2.2, r.z - 0.6, r.x + patch_at(x * 3.0, z * 3.0) * 0.8) if r.x < 1e9 else 0.0


func find_sites(kind: StringName, biome := &"") -> Array[Dictionary]:
	return sites.filter(func(s: Dictionary) -> bool: return s.kind == kind and (biome == &"" or s.biome == biome))


func site(id: String) -> Dictionary:
	for s in sites:
		if s.id == id:
			return s
	return {}


func spawn_point() -> Vector3:
	var s := site("settlement:gloamwood:0")
	return Vector3(s.pos.x, s.height, s.pos.y)


static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(floori((p.x + HALF) / CELL), 0, N - 1), clampi(floori((p.y + HALF) / CELL), 0, N - 1))


static func cell_centre(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * CELL - HALF, (c.y + 0.5) * CELL - HALF)


## Terrain before rivers, roads and sites.
func natural_height(x: float, z: float) -> float:
	var gx := clampf((x + HALF) / CELL, 0.0, N - 0.001)
	var gz := clampf((z + HALF) / CELL, 0.0, N - 0.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var a := (iz * (N + 1) + ix) * FIELDS
	var b := a + FIELDS
	var c := a + (N + 1) * FIELDS
	var d := c + FIELDS
	var wa := (1.0 - fx) * (1.0 - fz)
	var wb := fx * (1.0 - fz)
	var wc := (1.0 - fx) * fz
	var wd := fx * fz
	var hill := _hills.get_noise_2d(x, z)
	var h := _fields[a] * wa + _fields[b] * wb + _fields[c] * wc + _fields[d] * wd
	h += (_fields[a + 1] * wa + _fields[b + 1] * wb + _fields[c + 1] * wc + _fields[d + 1] * wd) * (hill + 0.18 * _detail.get_noise_2d(x, z))
	var ridge := _fields[a + 2] * wa + _fields[b + 2] * wb + _fields[c + 2] * wc + _fields[d + 2] * wd
	if ridge > 0.1:
		var r := maxf(0.0, _ridges.get_noise_2d(x, z) * 0.5 + 0.5)
		h += ridge * r * r
	var dune := _fields[a + 3] * wa + _fields[b + 3] * wb + _fields[c + 3] * wc + _fields[d + 3] * wd
	if dune > 0.1:
		h += dune * (1.0 - absf(sin(x * 0.021 + z * 0.012 + hill * 5.0)))
	var terrace := _fields[a + 4] * wa + _fields[b + 4] * wb + _fields[c + 4] * wc + _fields[d + 4] * wd
	if terrace > 0.1:
		var v := (_ridges.get_noise_2d(x * 0.6 + 900.0, z * 0.6) * 0.5 + 0.5) * 5.0
		h += terrace * (floorf(v) + smoothstep(0.55, 1.0, v - floorf(v))) / 5.0
	return h


# --- planning ---

func _begin() -> void:
	_rng.seed = hash("knellwake") ^ world_seed
	for entry: Array in [[_warp, 0.0016, 2], [_hills, 0.0055, 3], [_ridges, 0.0034, 4], [_detail, 0.035, 2], [_coast, 0.0021, 3]]:
		var n: FastNoiseLite = entry[0]
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.seed = _rng.randi() & 0x7fffffff
		n.frequency = entry[1]
		n.fractal_octaves = entry[2]
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_plan_centres()


## Six spread-out centres, ordered so each biome borders the one that follows it in level.
func _plan_centres() -> void:
	var best := -INF
	var pts := PackedVector2Array()
	for attempt in 60:
		var turn := _rng.randf() * TAU
		var c := PackedVector2Array([Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 260.0)])
		for i in 5:
			c.append(Vector2.from_angle(turn + TAU * (i + _rng.randf_range(-0.25, 0.25)) / 5.0) * _rng.randf_range(720.0, 1010.0))
		var gap := INF
		for i in 6:
			for j in i:
				gap = minf(gap, c[i].distance_to(c[j]))
		if gap > best:
			best = gap
			pts = c
		if gap > 640.0:
			break
	# Walk a path over the ring and centre: the centre point slots in at a random place in the chain.
	var order: Array[int] = []
	var dir := 1 if _rng.randf() < 0.5 else -1
	var first := _rng.randi_range(0, 4)
	for i in 5:
		order.append(1 + posmod(first + dir * i, 5))
	order.insert(_rng.randi_range(0, 5), 0)
	centres = PackedVector2Array()
	for i in order:
		centres.append(pts[i])


func _plan_fields() -> void:
	_fields.resize((N + 1) * (N + 1) * FIELDS)
	_mix.resize((N + 1) * (N + 1) * 6)
	_dominant.resize(N * N)
	_purity.resize(N * N)
	var w := PackedFloat32Array()
	w.resize(6)
	for iz in N + 1:
		for ix in N + 1:
			var p := Vector2(ix * CELL - HALF, iz * CELL - HALF)
			_weights(p, w)
			for b in 6:
				_mix[(iz * (N + 1) + ix) * 6 + b] = w[b]
			var coast := _coast.get_noise_2d(p.x, p.y) * 190.0
			var land := smoothstep(1500.0, 1290.0, p.length() + coast)
			var o := (iz * (N + 1) + ix) * FIELDS
			for f in FIELDS:
				var v := 0.0
				for b in 6:
					v += w[b] * SHAPE[BIOMES[b]][f]
				_fields[o + f] = lerpf(-14.0, v, land) if f == 0 else v * land
	for iz in N:
		for ix in N:
			_weights(cell_centre(Vector2i(ix, iz)), w)
			var top := 0
			for b in 6:
				if w[b] > w[top]:
					top = b
			_dominant[iz * N + ix] = top
			_purity[iz * N + ix] = w[top]


func _weights(p: Vector2, out: PackedFloat32Array) -> void:
	var q := p + Vector2(_warp.get_noise_2d(p.x, p.y), _warp.get_noise_2d(p.x + 5000.0, p.y)) * 210.0
	var low := INF
	for b in 6:
		out[b] = q.distance_to(centres[b])
		low = minf(low, out[b])
	var total := 0.0
	for b in 6:
		var t := maxf(0.0, 1.0 - (out[b] - low) / BLEND)
		out[b] = t * t
		total += out[b]
	for b in 6:
		out[b] /= total


func _plan_ground() -> void:
	_ground.resize(N * N)
	for iz in N:
		for ix in N:
			var p := cell_centre(Vector2i(ix, iz))
			_ground[iz * N + ix] = natural_height(p.x, p.y)
	_grid.region = Rect2i(0, 0, N, N)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	_grid.update()


func _g(c: Vector2i) -> float:
	return _ground[clampi(c.y, 0, N - 1) * N + clampi(c.x, 0, N - 1)]


func _steepness(c: Vector2i) -> float:
	return Vector2(_g(c + Vector2i.RIGHT) - _g(c + Vector2i.LEFT), _g(c + Vector2i.DOWN) - _g(c + Vector2i.UP)).length() / (2.0 * CELL)


func _plan_rivers() -> void:
	for iz in N:
		for ix in N:
			var c := Vector2i(ix, iz)
			_grid.set_point_weight_scale(c, 1.0 + maxf(0.0, _g(c)) * 0.22)
	var taken: Dictionary[Vector2i, float] = {} # cell -> water height
	var sources: Array[Vector2i] = []
	for attempt in 400:
		if rivers.size() >= 5:
			break
		var src := Vector2i(_rng.randi_range(12, N - 13), _rng.randi_range(12, N - 13))
		if _g(src) < 20.0 or sources.any(func(s: Vector2i) -> bool: return s.distance_to(src) < 26.0):
			continue
		var mouth := _nearest_sea(src)
		if mouth.x < 0:
			continue
		var path := _grid.get_id_path(src, mouth)
		if path.size() < 14:
			continue
		sources.append(src)
		var cells: Array[Vector2i] = []
		var end_water := SEA
		for c in path:
			cells.append(c)
			if taken.has(c):
				end_water = taken[c]
				break
			if _g(c) < -1.5:
				break
		if cells.size() < 10:
			continue
		var pts := PackedVector2Array()
		for c in cells:
			pts.append(cell_centre(c) + Vector2(_rng.randf_range(-7.0, 7.0), _rng.randf_range(-7.0, 7.0)))
		if taken.has(cells[-1]):
			pts[-1] = _river_point(cells[-1])
		for pass_i in 2:
			for i in range(1, pts.size() - 1):
				pts[i] = pts[i] * 0.5 + (pts[i - 1] + pts[i + 1]) * 0.25
		var water := PackedFloat32Array()
		var width := PackedFloat32Array()
		var level := INF
		for i in pts.size():
			level = maxf(end_water, minf(level - 0.04, natural_height(pts[i].x, pts[i].y) - 1.2))
			water.append(level)
			width.append(lerpf(3.0, 9.0, float(i) / pts.size()))
			if not taken.has(cells[i]):
				taken[cells[i]] = level
		var r := {"points": pts, "water": water, "width": width, "cells": cells}
		rivers.append(r)
		for i in pts.size() - 1:
			_insert(_river_hash, pts[i], pts[i + 1], 36.0, [pts[i], pts[i + 1], water[i], water[i + 1], width[i], width[i + 1]])


func _river_point(cell: Vector2i) -> Vector2:
	for r in rivers:
		var i: int = r.cells.find(cell)
		if i >= 0:
			return r.points[i]
	return cell_centre(cell)


func _nearest_sea(from: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var dist := INF
	for iz in N:
		for ix in N:
			if _ground[iz * N + ix] < -2.0:
				var d := from.distance_squared_to(Vector2i(ix, iz))
				if d < dist:
					dist = d
					best = Vector2i(ix, iz)
	return best


func _start() -> Vector2:
	return sites[0].pos if not sites.is_empty() else centres[0]


func _plan_sites() -> void:
	var cells: Array[Array] = [[], [], [], [], [], []]
	for iz in range(3, N - 3):
		for ix in range(3, N - 3):
			var i := iz * N + ix
			if _purity[i] > 0.7 and _ground[i] > 0.4:
				cells[_dominant[i]].append(Vector2i(ix, iz))
	for kind: StringName in SITE_KINDS:
		var k: Array = SITE_KINDS[kind]
		for b in 6:
			for n in int(k[0]):
				_place(kind, b, n, k, cells[b])
	for s in sites:
		s.level = level_at(s.pos.x, s.pos.y)


func _place(kind: StringName, b: int, n: int, k: Array, cells: Array) -> void:
	var best := Vector2.ZERO
	var score := -INF
	var spacing: float = k[2]
	for attempt in 90:
		var c: Vector2i = cells[_rng.randi() % cells.size()]
		var p := cell_centre(c) + Vector2(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-9.0, 9.0))
		var gap := INF
		for s in sites:
			gap = minf(gap, p.distance_to(s.pos) - s.radius)
		var river := _river_distance(p)
		# Soft scoring: something is always placed, and the best spot wins.
		var v := minf(0.0, gap - spacing) * 0.05 - _steepness(c) * 14.0 + minf(0.0, river - k[1] - 26.0) * 0.6
		v += minf(0.0, _g(c) - 2.0) * 1.5
		if gap < float(k[1]) + 30.0:
			v -= 100.0
		if kind == &"settlement":
			v -= p.distance_to(centres[b]) * 0.004
		elif kind == &"warden" and b > 0:
			v += p.distance_to(centres[b - 1]) * 0.006 # far side of the biome
		elif kind == &"waybell" and b == 0 and n == 0:
			v -= p.distance_to(sites[0].pos) * 0.03
		if v > score:
			score = v
			best = p
	var id := "%s:%s:%d" % [kind, BIOMES[b], n]
	sites.append({"id": id, "kind": kind, "biome": BIOMES[b], "index": n, "pos": best, "height": maxf(1.4, natural_height(best.x, best.y)),
		"radius": float(k[1]), "road": int(k[3]), "level": 1, "yaw": _rng.randf() * TAU})


func _river_distance(p: Vector2) -> float:
	var best := INF
	for r in rivers:
		for q: Vector2 in r.points:
			best = minf(best, p.distance_to(q))
	return best


func _plan_roads() -> void:
	var wet: Dictionary[Vector2i, bool] = {}
	for r in rivers:
		for c: Vector2i in r.cells:
			wet[c] = true
	for iz in N:
		for ix in N:
			var c := Vector2i(ix, iz)
			var g := _g(c)
			var w := 1.0 + _steepness(c) * 9.0 + (6.0 if wet.has(c) else 0.0)
			if g < 0.6:
				w += 5.0 + minf(40.0, -minf(0.0, g) * 8.0)
			_grid.set_point_weight_scale(c, w)
	# Spanning tree over road sites, then trails from each minor site to its nearest network site, then loops.
	var majors := sites.filter(func(s: Dictionary) -> bool: return s.road == 2)
	var joined: Array = [majors.pop_front()]
	while not majors.is_empty():
		var bi := 0
		var bj := 0
		var bd := INF
		for i in joined.size():
			for j in majors.size():
				var d: float = joined[i].pos.distance_squared_to(majors[j].pos)
				if d < bd:
					bd = d
					bi = i
					bj = j
		_connect(joined[bi], majors[bj], 2)
		joined.append(majors.pop_at(bj))
	for s in sites:
		if s.road == 1:
			var near: Dictionary = joined[0]
			for o: Dictionary in joined:
				if o.pos.distance_squared_to(s.pos) < near.pos.distance_squared_to(s.pos):
					near = o
			_connect(near, s, 1)
			joined.append(s)
	for b in 5: # a second way between neighbouring biomes
		_connect(find_sites(&"dungeon", BIOMES[b])[1], find_sites(&"settlement", BIOMES[b + 1])[0], 2)


func _connect(a: Dictionary, b: Dictionary, road: int) -> void:
	var path := _grid.get_id_path(cell_of(a.pos), cell_of(b.pos))
	for i in path.size():
		var c := path[i]
		var id := c.y * N + c.x
		if not road_nodes.has(id):
			road_nodes[id] = {"pos": cell_centre(c), "height": 0.0, "floor": -INF, "links": [] as Array[int], "site": ""}
			_grid.set_point_weight_scale(c, _grid.get_point_weight_scale(c) * 0.4)
		if i > 0:
			var prev := path[i - 1].y * N + path[i - 1].x
			var e := Vector2i(mini(id, prev), maxi(id, prev))
			if not road_edges.has(e):
				road_nodes[id].links.append(prev)
				road_nodes[prev].links.append(id)
			road_edges[e] = maxi(road, road_edges.get(e, 0))
	for s: Dictionary in [a, b]:
		var c := cell_of(s.pos)
		var node := road_nodes[c.y * N + c.x]
		node.pos = s.pos
		node.site = s.id


func _solve_roads() -> void:
	for pass_i in 3:
		var moved: Dictionary[int, Vector2] = {}
		for id in road_nodes:
			var n := road_nodes[id]
			if n.site == "" and n.links.size() == 2:
				moved[id] = n.pos * 0.5 + (road_nodes[n.links[0]].pos + road_nodes[n.links[1]].pos) * 0.25
		for id in moved:
			road_nodes[id].pos = moved[id]
	var up: Dictionary[int, float] = {}
	var down: Dictionary[int, float] = {}
	var floors: Dictionary[int, float] = {}
	for id in road_nodes:
		var n := road_nodes[id]
		var h := natural_height(n.pos.x, n.pos.y)
		var river := _nearest_river(n.pos, _key(n.pos))
		n.floor = SEA + 1.1
		if river.x < river.z + CELL:
			n.floor = maxf(n.floor, river.y + 2.6)
		up[id] = h
		down[id] = h
		floors[id] = n.floor
	# The mean of both slope-limited envelopes is itself slope-limited, and so is its maximum with the floor's envelope.
	_relax(up, 1.0)
	_relax(down, -1.0)
	_relax(floors, 1.0)
	for id in road_nodes:
		road_nodes[id].height = maxf((up[id] + down[id]) * 0.5, floors[id])
	for e in road_edges:
		var a := road_nodes[e.x]
		var b := road_nodes[e.y]
		_insert(_road_hash, a.pos, b.pos, 18.0, [a.pos, b.pos, a.height, b.height, ROAD_HALF_WIDTH[road_edges[e]]])
	for s in sites:
		var c := cell_of(s.pos)
		var node: Dictionary = road_nodes.get(c.y * N + c.x, {})
		if node.get("site", "") == s.id:
			s.height = node.height
		_insert(_site_hash, s.pos, s.pos, s.radius + 26.0, s)


func _relax(values: Dictionary[int, float], sign_: float) -> void:
	var queue: Array[int] = values.keys()
	var head := 0
	while head < queue.size():
		var id := queue[head]
		head += 1
		for other: int in road_nodes[id].links:
			var limit: float = values[id] - sign_ * MAX_GRADE * road_nodes[id].pos.distance_to(road_nodes[other].pos)
			if (limit - values[other]) * sign_ > 0.001:
				values[other] = limit
				queue.append(other)


func _plan_bridges() -> void:
	for e in road_edges:
		var a := road_nodes[e.x]
		var b := road_nodes[e.y]
		var length: float = a.pos.distance_to(b.pos)
		var count := maxi(1, ceili(length / 2.0))
		var start := -1.0
		for i in count + 1:
			var t := float(i) / count
			var p: Vector2 = a.pos.lerp(b.pos, t)
			var river := _nearest_river(p, _key(p))
			var over := river.x < river.z + 3.0
			if over and start < 0.0:
				start = t
			if start >= 0.0 and (not over or i == count):
				var pad := 3.0 / maxf(length, 1.0)
				var t0 := maxf(0.0, start - pad)
				var t1 := minf(1.0, t + pad)
				var p0: Vector2 = a.pos.lerp(b.pos, t0)
				var p1: Vector2 = a.pos.lerp(b.pos, t1)
				bridges.append({"a": Vector3(p0.x, lerpf(a.height, b.height, t0), p0.y), "b": Vector3(p1.x, lerpf(a.height, b.height, t1), p1.y), "half_width": ROAD_HALF_WIDTH[road_edges[e]] + 0.4})
				start = -1.0


# --- spatial hash ---

static func _key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / HASH), floori(p.y / HASH))


static func _insert(table: Dictionary[Vector2i, Array], a: Vector2, b: Vector2, reach: float, value: Variant) -> void:
	var lo := _key(a.min(b) - Vector2.ONE * reach)
	var hi := _key(a.max(b) + Vector2.ONE * reach)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var k := Vector2i(x, y)
			if not table.has(k):
				table[k] = []
			table[k].append(value)


## (distance, road height, half width)
func _nearest_road(p: Vector2, key: Vector2i) -> Vector3:
	var best := Vector3(1e9, 0.0, 0.0)
	for s: Array in _road_hash.get(key, []):
		var ab: Vector2 = s[1] - s[0]
		var t := clampf((p - s[0]).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
		var d := p.distance_to(s[0] + ab * t)
		if d < best.x:
			best = Vector3(d, lerpf(s[2], s[3], t), s[4])
	return best


## (distance to centre line, water height, half width)
func _nearest_river(p: Vector2, key: Vector2i) -> Vector3:
	var best := Vector3(1e9, 0.0, 0.0)
	for s: Array in _river_hash.get(key, []):
		var ab: Vector2 = s[1] - s[0]
		var t := clampf((p - s[0]).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
		var d := p.distance_to(s[0] + ab * t)
		if d < best.x:
			best = Vector3(d, lerpf(s[2], s[3], t), lerpf(s[4], s[5], t))
	return best
