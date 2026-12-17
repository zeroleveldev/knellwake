extends SceneTree
## godot --headless -s tests/runner.gd [-- area]
var checks := 0
var failures: Array[String] = []
var current := ""

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append("%s: %s" % [current, msg])

func eq(a: Variant, b: Variant, msg: String) -> void:
	ok(typeof(a) == typeof(b) and a == b, "%s (got %s, want %s)" % [msg, a, b])

func near(a: float, b: float, msg: String, eps := 0.001) -> void:
	ok(absf(a - b) <= eps, "%s (got %f, want %f)" % [msg, a, b])

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var only := OS.get_cmdline_user_args()
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and (only.is_empty() or f.trim_prefix("test_").trim_suffix(".gd") in only):
			current = f
			var before := checks
			var s: GDScript = load("res://tests/" + f)
			if s == null or not s.can_instantiate():
				failures.append(f + ": does not compile")
				continue
			await s.new().run(self)
			print("  %s: %d checks" % [f, checks - before])
			if checks == before:
				failures.append(f + ": ran no checks (script error?)")
	for x in failures:
		printerr("FAIL ", x)
	print("%d checks, %d failures" % [checks, failures.size()])
	quit(1 if failures else 0)
