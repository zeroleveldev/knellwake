extends RefCounted
## Staged combat moments for screenshots: a small script of intents run against the live arena.
var a: Node3D


func stage(arena: Node3D, what: String) -> void:
	a = arena
	var p: Player = a.player
	p.read_hardware = false
	p.camera.yaw = 0.0
	await _wait(6)
	if has_method(what):
		await call(what, p)


func _wait(frames: int) -> void:
	for i in frames:
		await a.get_tree().physics_frame


func _foe(id: Variant, x: float, z: float, o := {}) -> Enemy:
	o["facing"] = PI
	return Enemy.spawn(id, 3, Vector3(x, 0.1, z), o)


func lineup(p: Player) -> void:
	p.teleport(Vector3(0, 0.1, 3.4))
	for i in 7:
		var m: String = ["elf", "stoneborn", "wolf", "rootbound", "brigand", "wisp", "hroda"][i]
		var v := CharacterVisual.new()
		a.add_child(v)
		v.setup("x/" + m, m, "")
		v.position = Vector3(-4.8 + i * 1.6, 0.02, -1.2)
		v.rotation.y = PI * 0.92
		v.set_weapon(&"R", "", ["sword", "mace", "", "greataxe", "dagger", "", "staff"][i])
		v.stance = 1.0
		a.get_tree().process_frame.connect(func() -> void: v.advance(0.016))


func slash(p: Player) -> void:
	_foe(&"gloam_wolf", -1.2, 1.5)
	_foe(&"gloam_wolf", 1.0, 1.2)
	_foe(&"gloam_wolf", 0.0, -3.0)
	await _wait(30)
	while true:
		p.input.press(&"light_attack")
		await _wait(5)


func pack(p: Player) -> void:
	for i in 5:
		_foe(&"gloam_wolf", -4 + i * 2.0, -5 - i % 2, {"group": &"g"})
	await _wait(10)
	p.toggle_lock()


func elite(p: Player) -> void:
	_foe(&"gloam_wolf", 0, 0.5, {"modifiers": [&"warded", &"tolling"], "scale": 1.5})
	_foe(&"gloam_wolf", -3, -1, {"modifiers": [&"emberwake"], "scale": 1.3})
	_foe(&"gloam_wolf", 3, -1, {"modifiers": [&"stormbound"], "scale": 1.3})
	await _wait(8)
	p.toggle_lock()


func boss(p: Player) -> void:
	var b := Enemy.spawn(BossKits.row(&"hroda"), 3, Vector3(0, 0.1, -6), {"facing": PI}) as Boss
	b._cd[&"gore"] = 0.0
	await _wait(8)
	p.toggle_lock()


func magic(p: Player) -> void:
	for i in 4:
		_foe(&"gloam_wolf", -3 + i * 2.0, -3.0)
	p.resource = 999
	p.combatant.invulnerable = true
	while true:
		for s: Dictionary in [
			{"id": &"x1", "kind": "chain", "range": 14.0, "chains": 3, "power": 0.2, "damage_type": &"storm", "anim": "cast_forward"},
			{"id": &"x2", "kind": "nova", "radius": 5.0, "power": 0.2, "damage_type": &"frost", "anim": "cast_self"},
			{"id": &"x3", "kind": "projectile", "count": 5, "spread": 50.0, "speed": 14.0, "explode_radius": 2.0, "power": 0.2, "damage_type": &"fire", "anim": "cast_forward"}]:
			p.use_ability_data(s)
			await _wait(24)


func guard(p: Player) -> void:
	_foe(&"gloam_wolf", 0, 2.0)
	p.input.press(&"block")


func classes(p: Player) -> void:
	p.teleport(Vector3(0, 0.1, 4.2))
	p.visible = false
	var i := 0
	for r: String in ["human", "elf", "dwarf", "stoneborn", "fenn", "ashkin"]:
		var v := CharacterVisual.new()
		a.add_child(v)
		v.setup("characters/" + r, r, "")
		v.position = Vector3(-3.6 + i * 1.45, 0.02, 0.0)
		v.rotation.y = PI * 0.95
		var type: String = ["sword", "dagger", "greataxe", "mace", "staff", "bow"][i]
		v.set_weapon(&"R", "weapons/%s_2" % type, type)
		v.stance = 1.0
		a.get_tree().process_frame.connect(func() -> void: v.advance(0.016))
		i += 1


## Frames of the first heavy: the pose is held at the moment of the hit.
func heavy(p: Player) -> void:
	_foe(&"gloam_wolf", 0, 2.2)
	await _wait(20)
	p.input.press(&"heavy_attack")


func mounted(p: Player) -> void:
	await _wait(30)
	p.time_since_combat = 99.0
	p.mount({"model": "horse", "speed": 12.0})
	await _wait(60)
	p.input.move = Vector2(0.1, 0.25)


func bow(p: Player) -> void:
	if DB.Classes.ALL.has(&"strider"):
		Game.character = CharacterData.create("Wakebound", &"elf", &"strider")
		p.bind_character()
	_foe(&"gloam_wolf", 0.5, -8)
	p.input.press(&"heavy_attack")
