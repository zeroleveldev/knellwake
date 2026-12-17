extends Node3D
## Combat sandbox. Run it: godot --path . res://actors/dev/arena.tscn
## Keys: F1-F7 class, F9 pack, F10 mixed, F11 elite, F12 boss, Home level up, End clear, PageUp factions.
## `shot` picks a staged moment for tools/shot.sh (see actors/dev/shot_*.tscn).

const CLASSES: Array[StringName] = [&"vanguard", &"duskblade", &"emberwright", &"oathkeeper", &"strider", &"stormcaller", &"spellreaver"]
@export var shot := ""
@export var cls := &"vanguard"
@export var race := &"human"

var player: Player
var label: Label
var _stager: RefCounted


func _ready() -> void:
	_build_world()
	if Game.character == null:
		Game.character = CharacterData.create("Wakebound", race if DB.Races.ALL.has(race) else &"human", cls if DB.Classes.ALL.has(cls) else &"vanguard")
	if Game.world_state.is_empty():
		Game.world_state = Game.fresh_world(1)
	player = (load("res://actors/player/player.tscn") as PackedScene).instantiate()
	add_child(player)
	player.global_position = Vector3(0, 0.1, 6)
	label = Label.new()
	label.position = Vector2(16, 12)
	label.add_theme_font_size_override("font_size", 15)
	add_child(label)
	if shot != "":
		_stager = (load("res://actors/dev/arena_shots.gd") as GDScript).new()
		_stager.stage(self, shot)
	else:
		pack()


func _process(_d: float) -> void:
	if player == null or shot != "":
		label.visible = shot == ""
		return
	var c := player.combatant
	var t := "%s  HP %d/%d  ST %d%s  %s %d  %s  fps %d\n" % [Game.character.cls, c.health, c.max_health(), player.stamina, " EXHAUSTED" if player.exhausted else "", player._resource_row().get("name", ""), player.resource, Player.State.keys()[player.state], Engine.get_frames_per_second()]
	for k in 5:
		var s := player.ability_state(k)
		if not s.is_empty():
			t += "[%d] %s %s  " % [k + 1, s.name, "%.1f" % s.left if s.charges == 0 else "ready"]
	if player.lock_target and is_instance_valid(player.lock_target):
		var e := player.lock_target.body() as Enemy
		t += "\n> %s  %d/%d  %s  %s" % [e.display_name, e.combatant.health, e.combatant.max_health(), Enemy.State.keys()[e.state], e.modifiers]
	label.text = t


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.keycode >= KEY_F1 and k.keycode <= KEY_F7:
		use_class(CLASSES[k.keycode - KEY_F1])
	match k.keycode:
		KEY_F9: pack()
		KEY_F10: mixed()
		KEY_F11: elite()
		KEY_F12: boss()
		KEY_HOME: Game.character.add_xp(CharacterData.xp_to_next(Game.character.level) + 1)
		KEY_END: clear()
		KEY_PAGEUP: factions()
		KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func use_class(id: StringName) -> void:
	if DB.Classes.ALL.has(id):
		Game.character = CharacterData.create("Wakebound", race, id)
		player.bind_character()


func clear() -> void:
	for e in CombatDirector.instance().enemies.duplicate():
		e.queue_free()


func ids_of(ai: Array, biome := &"gloamwood") -> Array:
	var out := DB.Enemies.ALL.keys().filter(func(i: Variant) -> bool:
		var r: Dictionary = DB.Enemies.ALL[i]
		return r.tier == "normal" and r.ai in ai and r.biome == biome)
	return out if not out.is_empty() else [&"gloam_wolf"]


func pack(n := 4) -> void:
	for i in n:
		Enemy.spawn(&"gloam_wolf", Game.character.level, Vector3(randf_range(-5, 5), 0.1, -10 - randf() * 4), {"group": &"pack", "facing": PI})


func mixed() -> void:
	for ai: Array in [["brute"], ["skirmisher"], ["ranged"], ["pack"], ["caster"]]:
		Enemy.spawn(ids_of(ai).pick_random(), Game.character.level, Vector3(randf_range(-7, 7), 0.1, -11 - randf() * 5), {"group": &"mixed", "facing": PI})


func elite() -> void:
	Enemy.spawn(ids_of(["brute", "skirmisher", "pack"]).pick_random(), Game.character.level + 1, Vector3(0, 0.1, -10), {"random_modifiers": 2, "facing": PI, "scale": 1.25})


func boss() -> void:
	Enemy.spawn(BossKits.row(&"hroda"), Game.character.level + 2, Vector3(0, 0.1, -14), {"facing": PI})


func factions() -> void:
	for i in 3:
		Enemy.spawn(&"gloam_wolf", 3, Vector3(-8 + i, 0.1, -8), {"team": 2, "facing": -PI * 0.5})
		Enemy.spawn(ids_of(["skirmisher", "brute"]).pick_random(), 3, Vector3(8 - i, 0.1, -8), {"team": 1, "facing": PI * 0.5})


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("4a5560")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8fa0b0")
	e.ambient_light_energy = 0.55
	e.fog_enabled = true
	e.fog_light_color = Color("5a6670")
	e.fog_density = 0.012
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_color = Color("ffe2b8")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	box(Vector3(0, -0.5, 0), Vector3(70, 1, 70), Color("3c4436"))
	for i in 12: # ring of standing stones
		var a := TAU * i / 12
		box(Vector3(cos(a) * 26, 1.6, sin(a) * 26), Vector3(2.2, 3.6 + (i % 3) * 0.8, 1.4), Color("6d6f70"), a)
	for s: Array in [[Vector3(-12, 0.2, 2), Vector3(5, 0.4, 5)], [Vector3(-12, 0.5, 2), Vector3(3.5, 0.6, 3.5)], [Vector3(12, 1.0, -2), Vector3(5, 2.0, 5)]]:
		box(s[0], s[1], Color("7a7468"))
	box(Vector3(12, 0.95, 3.4), Vector3(3, 0.3, 6.3), Color("7a7468"), 0.0, -0.32)


func box(at: Vector3, size: Vector3, color: Color, yaw := 0.0, pitch := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mesh.material = mat
	m.mesh = mesh
	b.add_child(m)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	b.rotation = Vector3(pitch, yaw, 0)
	add_child(b)
	return b
