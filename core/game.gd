extends Node
## Session state and flow: title -> create -> loading -> playing.

signal state_changed(state: State)
enum State { TITLE, CREATING, LOADING, PLAYING }
const GEN_VERSION := 1

var state := State.TITLE
var slot := -1
var character: CharacterData
var world_state: Dictionary = {}
var player: Node3D
var world: Node


static func fresh_world(p_seed: int) -> Dictionary:
	return {"seed": p_seed, "gen_version": GEN_VERSION, "position": null, "yaw": 0.0, "time": 0.3, "last_waybell": "", "discovered": {}, "bosses": {},
		"opened": {}, "events": {}, "npcs": {}, "dungeons": {}, "toll_tier": 0, "vars": {}}


static func random_seed() -> int:
	return Crypto.new().generate_random_bytes(8).decode_u64(0) & 0x7fffffff


func new_game(p_slot: int, c: CharacterData, p_seed := -1) -> void:
	slot = p_slot
	character = c
	world_state = fresh_world(p_seed if p_seed >= 0 else random_seed())
	set_state(State.LOADING)


func load_game(p_slot: int) -> bool:
	var d := Saves.read(p_slot)
	if d.is_empty():
		return false
	slot = p_slot
	restore(d)
	set_state(State.LOADING)
	return true


func restore(d: Dictionary) -> void:
	character = CharacterData.from_dict(d.character)
	world_state = fresh_world(0)
	world_state.merge(d.world, true)


func snapshot() -> Dictionary:
	if is_instance_valid(player) and player.is_inside_tree():
		# Inside a dungeon the world node supplies the entrance instead.
		world_state.position = world.save_position() if is_instance_valid(world) and world.has_method("save_position") else player.global_position
		world_state.yaw = player.rotation.y
		var c := Combatant.of(player)
		if c:
			character.health = c.health if not c.dead else -1.0
	return {"character": character.to_dict(), "world": world_state.duplicate(true), "saved_at": int(Time.get_unix_time_from_system()), "game_version": ProjectSettings.get_setting("application/config/version")}


func to_title() -> void:
	if state == State.PLAYING:
		Saves.save_current()
	get_tree().paused = false
	set_state(State.TITLE)
	character = null
	slot = -1


func set_state(s: State) -> void:
	state = s
	state_changed.emit(s)
