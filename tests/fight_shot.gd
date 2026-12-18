extends Node
## Dev: drops two wolves in front of the player in the real world and fights them with driven input.
func _ready() -> void:
	Game.character = CharacterData.create("Shot", &"human", &"vanguard")
	Game.world_state = Game.fresh_world(1)
	add_child((load("res://ui/ui.tscn") as PackedScene).instantiate())
	add_child((load("res://world/world.tscn") as PackedScene).instantiate())
	while Game.state != Game.State.PLAYING:
		await get_tree().process_frame
	var p: Player = Game.player
	p.read_hardware = false
	var f := -p.global_basis.z
	for s: float in [-1.2, 1.2]:
		var at := p.global_position + f * 6.0 + p.global_basis.x * s
		at.y = Game.world.height_at(at.x, at.z)
		Enemy.spawn(&"gloam_wolf", 1, at, {"facing": p.rotation.y + PI})
	for i in 240:
		if i > 60 and i % 22 == 0:
			p.input.tap(&"light_attack")
		await get_tree().physics_frame
		if i in [150, 170, 200, 230]:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://shots/fight_%d.png" % i)
	print("player hp ", p.combatant.health, " xp ", Game.character.xp)
	get_tree().quit()
