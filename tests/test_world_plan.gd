extends RefCounted
## Every seed must give a finishable world: all networked sites joined by dry, walkable ground or bridges.
const SEEDS := 25

func run(t: Variant) -> void:
	var slowest := 0
	var layouts := {}
	var bridges := 0
	var steepest := 0.0
	for i in SEEDS:
		var s := i * 7919 + 1
		var plan := WorldPlan.new()
		var t0 := Time.get_ticks_msec()
		plan.generate(s)
		slowest = maxi(slowest, Time.get_ticks_msec() - t0)
		bridges += plan.bridges.size()
		layouts["%v" % plan.sites[0].pos] = true
		var want := 0
		for k: StringName in WorldPlan.SITE_KINDS:
			want += 6 * int(WorldPlan.SITE_KINDS[k][0])
		t.eq(plan.sites.size(), want, "seed %d site count" % s)
		_connected(t, plan, s)
		steepest = maxf(steepest, _walkable(t, plan, s))
		for site in plan.sites:
			t.ok(plan.biome_at(site.pos.x, site.pos.y) == site.biome, "seed %d %s in its biome" % [s, site.id])
			var h := plan.height_at(site.pos.x, site.pos.y)
			t.ok(h > plan.water_level_at(site.pos.x, site.pos.y) + 0.3, "seed %d %s is dry (%.1f)" % [s, site.id, h])
	t.eq(layouts.size(), SEEDS, "worlds differ")
	var a := WorldPlan.new()
	var b := WorldPlan.new()
	a.generate(42)
	b.generate(42)
	t.eq(a.sites, b.sites, "same seed, same sites")
	t.eq(a.height_at(123.4, -321.0), b.height_at(123.4, -321.0), "same seed, same ground")
	var t1 := Time.get_ticks_usec()
	for i in 4000:
		a.height_at(i * 0.5 - 1000.0, i * 0.3 - 600.0)
	print("    plan max %d ms, height_at %.1f us, bridges/world %.1f, steepest path %.2f" % [slowest, (Time.get_ticks_usec() - t1) / 4000.0, float(bridges) / SEEDS, steepest])


func _connected(t: Variant, plan: WorldPlan, s: int) -> void:
	var names := {}
	var open: Array = [plan.road_nodes.keys()[0]]
	var seen := {open[0]: true}
	while not open.is_empty():
		var id: int = open.pop_back()
		names[plan.road_nodes[id].site] = true
		for n: int in plan.road_nodes[id].links:
			if not seen.has(n):
				seen[n] = true
				open.append(n)
	for site in plan.sites:
		if site.road > 0:
			t.ok(names.has(site.id), "seed %d %s on the network" % [s, site.id])


## Walks every road segment on the real terrain, stepping over bridge decks.
func _walkable(t: Variant, plan: WorldPlan, s: int) -> float:
	var worst := 0.0
	var wet := 0
	var steep := 0
	for e in plan.road_edges:
		var a: Vector2 = plan.road_nodes[e.x].pos
		var b: Vector2 = plan.road_nodes[e.y].pos
		var count := maxi(1, ceili(a.distance_to(b) / 2.0))
		var last := NAN
		for i in count + 1:
			var p := a.lerp(b, float(i) / count)
			if plan.bridges.any(func(br: Dictionary) -> bool: return Geometry2D.get_closest_point_to_segment(p, Vector2(br.a.x, br.a.z), Vector2(br.b.x, br.b.z)).distance_to(p) < br.half_width):
				last = NAN
				continue
			var h := plan.height_at(p.x, p.y)
			wet += int(h < plan.water_level_at(p.x, p.y))
			if not is_nan(last):
				var g := absf(h - last) / (a.distance_to(b) / count)
				worst = maxf(worst, g)
				steep += int(g > 0.85) # 40 degrees; the player climbs 46
			last = h
	t.eq(wet, 0, "seed %d has no flooded road" % s)
	t.eq(steep, 0, "seed %d has no unwalkable road" % s)
	return worst
