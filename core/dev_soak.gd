extends Node
## QA only: with "?soak" in the page address, walks the player across the world and reports memory and timing.
## Each leg runs at riding speed through streamed ground, so leaks in streaming show up as growth across legs.

const LEG_SECONDS := 20.0
var _leg := 0
var _t := 0.0
var _route: Array[Vector3] = []
var _worst := 0.0
var _frames := 0
var _slow := 0


static func wanted() -> bool:
	return OS.has_feature("web") and String(JavaScriptBridge.eval("location.search", true)).contains("soak")


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var plan: WorldPlan = Game.world.plan
	for s in plan.sites:
		if s.kind in [&"settlement", &"warden"]:
			_route.append(Vector3(s.pos.x, s.height, s.pos.y))
	if String(JavaScriptBridge.eval("location.search", true)).contains("nosfx"):
		Sfx.enabled = false
		print("soak: effects muted")
	print("soak: %d legs" % _route.size())


func _process(delta: float) -> void:
	if not is_instance_valid(Game.player):
		return
	_frames += 1
	_worst = maxf(_worst, delta)
	_slow += int(delta > 0.034)
	_t += delta
	var p: Player = Game.player
	p.read_hardware = false
	var target := _route[_leg % _route.size()]
	var to := target - p.global_position
	to.y = 0.0
	# Steer by turning the camera, the way a person would, at a gallop's pace (teleport hops keep legs short).
	p.global_position += to.normalized() * minf(to.length(), 14.0 * delta)
	p.global_position.y = Game.world.height_at(p.global_position.x, p.global_position.z) + 0.3
	if _t >= LEG_SECONDS or to.length() < 6.0:
		var mem := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
		print("soak leg %d: static %.1f MB, nodes %d, objects %d, chunks %d, enemies %d, fps %.0f, worst %.0f ms, slow frames %d" % [_leg, mem,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Game.world.chunks.size(),
			CombatDirector.instance().enemies.size(), _frames / _t, _worst * 1000.0, _slow])
		_leg += 1
		_t = 0.0
		_worst = 0.0
		_frames = 0
		_slow = 0
		if _leg % 2 == 0: # jump far, like fast travel
			Game.world.travel_to(_route[(_leg * 3) % _route.size()])
