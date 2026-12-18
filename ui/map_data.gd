class_name MapData
extends RefCounted
## The picture of the world and what the player has seen of it. The picture is painted a few rows at a time, coarse
## colours first, so it costs a millisecond a frame in play and finishes quickly once the map is open.

const PX := 320
const FOG := 64 ## fog cells per side
const SEEN := "map_seen" ## key in world_state.vars: FOG * FOG bits where the player has walked
const SEA_DEEP := Color("10222c")
const SEA_SHORE := Color("27505c")
const SITE_WORDS := {&"settlement": "Settlement", &"waybell": "Waybell", &"dungeon": "Dungeon", &"warden": "Warden's Ground", &"ruin": "Ruin", &"camp": "Camp", &"shrine": "Shrine", &"barrow": "Barrow", &"vault": "Sealed Vault", &"cache": "Hidden Cache", &"landmark": "Landmark"}

var plan: WorldPlan
var image := Image.create(PX, PX, false, Image.FORMAT_RGB8)
var texture: ImageTexture
var fog: ImageTexture
var roads: Array[PackedVector2Array] = [] ## pairs for draw_multiline, [major, minor]
var _row := 0
var _last_cell := Vector2i(-1, -1)
var _fog_key := -1


func _init(p: WorldPlan) -> void:
	plan = p
	image.fill(Color("14181c"))
	texture = ImageTexture.create_from_image(image)
	var major := PackedVector2Array()
	var minor := PackedVector2Array()
	for e in plan.road_edges:
		var into := major if plan.road_edges[e] == 2 else minor
		into.append(plan.road_nodes[e.x].pos)
		into.append(plan.road_nodes[e.y].pos)
		if plan.road_edges[e] == 2:
			major = into
		else:
			minor = into
	roads = [major, minor]


func done() -> bool:
	return _row >= PX


func step(budget_us: int) -> void:
	if done():
		return
	var until := Time.get_ticks_usec() + budget_us
	var m := WorldPlan.SIZE / PX
	while _row < PX and Time.get_ticks_usec() < until:
		# Every eighth row first, then the rest, so a half-done map is already readable.
		var y := _order(_row)
		var z := (y + 0.5) * m - WorldPlan.HALF
		var before := plan.height_at(-WorldPlan.HALF - m, z - m)
		for x in PX:
			var wx := (x + 0.5) * m - WorldPlan.HALF
			var h := plan.height_at(wx, z)
			var c: Color
			if h < WorldPlan.SEA:
				c = SEA_DEEP.lerp(SEA_SHORE, clampf(1.0 + h / 9.0, 0.0, 1.0))
			else:
				var mix := plan.mix_at(wx, z)
				c = BiomePalette.blend(BiomePalette.GROUND, mix).lerp(BiomePalette.blend(BiomePalette.FOG, mix), 0.42)
				var slope := (h - before) / m
				var light := clampf(1.08 + slope * 0.9, 0.55, 1.55)
				c = Color(c.r * light, c.g * light, c.b * light)
				if h < 1.2:
					c = c.lerp(SEA_SHORE, 0.35)
				if absf(fposmod(h, 16.0)) < 1.0: # contour lines
					c = c.darkened(0.16)
			before = h
			image.set_pixel(x, y, c)
			if _row < PX / 8: # stretch the coarse pass over its gap
				for k in range(1, 8):
					if y + k < PX:
						image.set_pixel(x, y + k, c)
		_row += 1
		if _row % 20 == 0 or done():
			texture.update(image)


static func _order(i: int) -> int:
	if i < PX / 8:
		return i * 8
	i -= PX / 8
	return i / 7 * 8 + 1 + i % 7


# --- what has been seen ---

static func cell(p: Vector2) -> Vector2i:
	return Vector2i(((p + Vector2.ONE * WorldPlan.HALF) / WorldPlan.SIZE * FOG).clampf(0.0, FOG - 1.0))


static func _bits() -> PackedByteArray:
	var v: Variant = Game.world_state.vars.get(SEEN)
	if v is PackedByteArray and v.size() == FOG * FOG / 8:
		return v
	var fresh := PackedByteArray()
	fresh.resize(FOG * FOG / 8)
	return fresh


## Call now and then with the player's place. Cheap unless a new cell was entered.
func walk(p: Vector2) -> void:
	var c := cell(p)
	if c == _last_cell:
		return
	_last_cell = c
	var bits := _bits()
	var changed := false
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if dx * dx + dy * dy > 5:
				continue
			var x := c.x + dx
			var y := c.y + dy
			if x < 0 or y < 0 or x >= FOG or y >= FOG:
				continue
			var i := y * FOG + x
			if not bits[i >> 3] & (1 << (i & 7)):
				bits[i >> 3] |= 1 << (i & 7)
				changed = true
	if changed:
		Game.world_state.vars[SEEN] = bits


## The id may be stored for the site itself or for its bell.
static func is_discovered(site: Dictionary) -> bool:
	var d: Dictionary = Game.world_state.discovered
	return d.has(site.id) or d.has("waybell:" + String(site.id))


static func has_bell(site: Dictionary) -> bool:
	return site.kind in [&"waybell", &"settlement"]


static func bell_rung(site: Dictionary) -> bool:
	return has_bell(site) and Game.world_state.discovered.has("waybell:" + String(site.id))


static func site_title(site: Dictionary) -> String:
	if site.has("title") or site.has("name"):
		return site.get("title", site.get("name"))
	if site.kind == &"settlement":
		return QuestView.NPCs.SETTLEMENTS[site.biome].name
	var land := QuestView.biome_name(site.biome)
	return "%s bell %d" % [land.trim_prefix("The "), int(site.index) + 1] if site.kind == &"waybell" else "%s, %s" % [SITE_WORDS.get(site.kind, "Place"), land]


func update_fog() -> void:
	var bits := _bits()
	var key := hash([bits, Game.world_state.discovered.size()])
	if key == _fog_key and fog:
		return
	_fog_key = key
	var clear := PackedFloat32Array()
	clear.resize(FOG * FOG)
	for i in FOG * FOG:
		if bits[i >> 3] & (1 << (i & 7)):
			clear[i] = 1.0
	for s in plan.sites:
		if is_discovered(s):
			var c := cell(s.pos)
			for dy in range(-4, 5):
				for dx in range(-4, 5):
					var p := c + Vector2i(dx, dy)
					if p.x >= 0 and p.y >= 0 and p.x < FOG and p.y < FOG:
						var i := p.y * FOG + p.x
						clear[i] = maxf(clear[i], clampf(1.5 - Vector2(dx, dy).length() / 3.2, 0.0, 1.0))
	var img := Image.create(FOG, FOG, false, Image.FORMAT_RGBA8)
	for i in FOG * FOG:
		img.set_pixel(i % FOG, i / FOG, Color(0.075, 0.085, 0.1, 1.0 - clear[i] * 0.98))
	img.resize(FOG * 4, FOG * 4, Image.INTERPOLATE_CUBIC)
	fog = ImageTexture.create_from_image(img)
