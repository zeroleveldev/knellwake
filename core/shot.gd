extends Node
## Dev tool: instantiates a scene, waits, saves a screenshot. See tools/shot.sh.
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 3: # site id to start at, e.g. ruin:mirefen:0
		Game.character = CharacterData.create("Shot", &"human", &"vanguard")
		Game.world_state = Game.fresh_world(1)
		var plan := WorldPlan.new()
		plan.generate(1)
		var s := plan.site(a[3])
		Game.world_state.position = Vector3(s.pos.x, s.height, s.pos.y)
	add_child((load(a[0]) as PackedScene).instantiate())
	for i in int(a[2]):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[1])
	print("draw calls %d, primitives %d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()
