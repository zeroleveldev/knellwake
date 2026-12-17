extends Node
## Swaps the active scene when Game.state changes. Scenes owned by other areas are loaded if they exist.

const SCENES := {
	Game.State.TITLE: "res://ui/title/title.tscn",
	Game.State.CREATING: "res://ui/creation/creation.tscn",
	Game.State.LOADING: "res://world/world.tscn", ## world calls Game.set_state(PLAYING) when its spawn area is ready
}
var _current: Node


func _ready() -> void:
	if ResourceLoader.exists("res://ui/ui.tscn"): # loading screen, HUD, menus, touch controls
		add_child((load("res://ui/ui.tscn") as PackedScene).instantiate())
	Game.state_changed.connect(_on_state)
	_on_state(Game.state)


func _on_state(s: Game.State) -> void:
	print("state ", Game.State.keys()[s])
	if not SCENES.has(s):
		return
	if _current:
		_current.queue_free()
		_current = null
	if ResourceLoader.exists(SCENES[s]):
		_current = (load(SCENES[s]) as PackedScene).instantiate()
		add_child(_current)
	else:
		var l := Label.new()
		l.text = "KNELLWAKE"
		_current = l
		add_child(l)
