extends SceneTree
## Prints the balance tables. godot --headless -s tests/sim_cli.gd [-- detail <class> <path> <level> <tier>] | [-- xp]
func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var Sim: GDScript = load("res://tests/balance_sim.gd")
	var args := OS.get_cmdline_user_args()
	if args.size() >= 5 and args[0] == "detail":
		var r: Dictionary = Sim.fight(StringName(args[1]), int(args[2]), int(args[3]), args[4])
		print("ttk %.1f ttd %.1f hits %.1f" % [r.ttk, r.ttd, r.hits])
		var keys: Array = r.report.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return r.report[a] > r.report[b])
		var total: float = r.report.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)
		for k: String in keys:
			print("  %-18s %4.1f%%" % [k, 100.0 * r.report[k] / total])
		quit()
		return
	if "xp" in args:
		var x: Dictionary = Sim.progression()
		var total := 0.0
		for k: String in x.from:
			total += x.from[k]
		print("level 30 after %.1f h, %d quests done" % [x.hours, x.quests_done])
		for l: int in [5, 10, 15, 20, 25, 30]:
			print("  level %d at %.1f h" % [l, x.at[l]])
		for k: String in x.from:
			print("  %-12s %.0f%%" % [k, 100.0 * x.from[k] / total])
		quit()
		return
	# One row per class and path, one column per level.
	var res := {}
	for tier: String in Sim.TIERS:
		for cls: StringName in Sim.CLASSES:
			for p in 3:
				for l: int in Sim.LEVELS:
					res["%s %s %d %d" % [tier, cls, p, l]] = Sim.fight(cls, p, l, tier)
	for metric: String in ["ttk", "ttd", "hits"]:
		for tier: String in Sim.TIERS:
			if metric == "hits" and tier == "pack":
				continue
			print("\n%s %s" % [metric, tier])
			var foot := ["  median        ", "  min / median  ", "  max / median  "]
			for cls: StringName in Sim.CLASSES:
				for p in 3:
					var line := "  %-12s %d" % [cls, p]
					for l: int in Sim.LEVELS:
						line += "%7.1f" % res["%s %s %d %d" % [tier, cls, p, l]][metric]
					if not "brief" in args:
						print(line)
			for l: int in Sim.LEVELS:
				var col := []
				for cls: StringName in Sim.CLASSES:
					for p in 3:
						col.append(res["%s %s %d %d" % [tier, cls, p, l]][metric])
				var m: float = Sim.median(col)
				foot[0] += "%7.1f" % m
				foot[1] += "%7.2f" % (col.min() / m)
				foot[2] += "%7.2f" % (col.max() / m)
			print("\n".join(foot))
	quit()
