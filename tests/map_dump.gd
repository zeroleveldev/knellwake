extends SceneTree
## Dev: godot --headless -s tests/map_dump.gd -- out.png seed [seed ...]
const TINT := {&"gloamwood": Color("4b6b3a"), &"mirefen": Color("5a6650"), &"saltbone": Color("c9b183"), &"hoarpeaks": Color("c8d3de"), &"cinderreach": Color("5b3f3a"), &"glasswild": Color("8a6bb5")}
const DOT := {&"settlement": Color.YELLOW, &"warden": Color.RED, &"dungeon": Color.BLACK, &"waybell": Color.CYAN}
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var px := 512
	var img := Image.create(px * (a.size() - 1), px, false, Image.FORMAT_RGB8)
	for n in a.size() - 1:
		var plan := WorldPlan.new()
		plan.generate(a[n + 1].to_int())
		var m := WorldPlan.SIZE / px
		for y in px:
			for x in px:
				var wx := (x + 0.5) * m - WorldPlan.HALF
				var wz := (y + 0.5) * m - WorldPlan.HALF
				var h := plan.height_at(wx, wz)
				var c: Color = TINT[plan.biome_at(wx, wz)]
				var light := clampf(0.8 + (h - plan.height_at(wx - m, wz - m)) * 0.07, 0.35, 1.4)
				c = Color(c.r * light, c.g * light, c.b * light)
				if h < plan.water_level_at(wx, wz):
					c = Color("22445c").lerp(Color("3c7f93"), clampf(1.0 + h * 0.1, 0.0, 1.0))
				var road := plan.road_at(wx, wz, 1.5)
				if road:
					c = Color("f0dcae") if road == 2 else Color("a58c62")
				img.set_pixel(n * px + x, y, c)
		for s in plan.sites:
			var r := 4 if DOT.has(s.kind) else 2
			var p := Vector2i(((s.pos as Vector2) + Vector2.ONE * WorldPlan.HALF) / m)
			img.fill_rect(Rect2i(n * px + p.x - r, p.y - r, r * 2, r * 2), DOT.get(s.kind, Color.WHITE))
	img.save_png(a[0])
	quit()
