extends Node3D
## Contact sheet. Environment: MODEL "characters/human", ANIMS "a,b,c", COLS 8, YAW 35, ARMOR, HAIR, WR/WL weapon paths,
## RIDER "characters/elf" seats someone on each mount. TIMES "0,0.5" (fractions) to override even spacing, SIZE cell metres, LIFT camera target height.
func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d

func _ready() -> void:
	var models := env("MODEL", "characters/human").split(",")
	var anims := env("ANIMS", "").split(",")
	var cols := int(env("COLS", "8"))
	var cell := float(env("SIZE", "2.1"))
	var cw := float(env("CW", str(cell)))
	var rows := maxi(anims.size(), 1) * models.size()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var asp := get_viewport().get_visible_rect().size.aspect()
	cam.size = maxf(rows * cell, cols * cw / asp)
	var yaw := float(env("YAW", "35"))
	var basis_ := Basis.from_euler(Vector3(deg_to_rad(-float(env("PITCH", "14"))), PI, 0))
	add_child(cam)
	cam.far = 200
	cam.global_transform = Transform3D(basis_, basis_ * Vector3(0, 0, 60))
	var r := 0
	if env("GALLERY", "0") == "1":   # one model per cell, COLS per row
		rows = ceili(models.size() / float(cols))
		cam.size = maxf(rows * cell, cols * cw / asp)
		for i in models.size():
			var n := AssetKit.spawn(models[i])
			add_child(n)
			n.global_position = basis_ * Vector3((i % cols - (cols - 1) * .5) * cw, ((rows - 1) * .5 - i / cols) * cell, 0) - Vector3(0, float(env("LIFT", "0.95")), 0)
			n.rotation.y = deg_to_rad(yaw)
			var a := env("ARMOR", "").split(",")
			var hr := env("HAIR", "0").split(",")
			AssetKit.dress(n, a[i % a.size()], int(hr[i % hr.size()]))
			var p := AssetKit.player(n)
			if p and anims[0] != "":
				p.play(anims[0] if p.has_animation(anims[0]) else "h/" + anims[0])
				p.seek(float(env("TIMES", "0")) * p.current_animation_length, true)
				p.pause()
		models = PackedStringArray()
	for mo in models:
		for an in anims:
			for c in cols:
				var n := AssetKit.spawn(mo)
				var pos := Vector3((c - (cols - 1) * .5) * cw, ((rows - 1) * .5 - r) * cell, 0)
				add_child(n)
				n.global_position = basis_ * pos - Vector3(0, float(env("LIFT", "0.95")), 0)
				var turn := yaw if env("TURN", "") == "" else 360.0 * c / cols
				n.rotation.y = deg_to_rad(turn)
				if env("GROUND", "1") == "1":
					var g := MeshInstance3D.new()
					var q := BoxMesh.new()
					q.size = Vector3(cw * .9, .01, cw * .9)
					g.mesh = q
					g.position = n.position - Vector3(0, .006, 0)
					g.rotation.y = n.rotation.y
					add_child(g)
				AssetKit.dress(n, env("ARMOR", ""), int(env("HAIR", "0")))
				if env("WR", "") != "": AssetKit.attach(n, env("WR", ""), "R")
				if env("WL", "") != "": AssetKit.attach(n, env("WL", ""), "L")
				var p := AssetKit.player(n)
				if an != "" and p:
					var full := an if p.has_animation(an) else "h/" + an
					p.play(full)
					var f := float(c) / maxi(cols - 1, 1)
					if env("TIMES", "") != "":
						f = float(env("TIMES", "").split(",")[c])
					p.seek(f * p.get_animation(full).length, true)
					p.pause()
				if env("RIDER", "") != "":
					var who := AssetKit.spawn(env("RIDER", ""))
					AssetKit.dress(who, "medium", 0)
					AssetKit.ride(who, n)
					var rp := AssetKit.player(who)
					var clip := "ride_idle" if an in ["idle", "walk"] else "ride_run"
					rp.play(clip)
					rp.seek(float(c) / maxi(cols - 1, 1) * rp.get_animation(clip).length, true)
					rp.pause()
			r += 1
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-50, 150, 0)
	l.light_energy = 1.5
	l.shadow_enabled = env("SHADOW", "0") == "1"
	add_child(l)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(.36, .39, .43)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(.62, .7, .82)
	e.environment.ambient_light_energy = .55
	add_child(e)
