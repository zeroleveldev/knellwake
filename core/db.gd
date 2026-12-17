extends Node
## Read-only access to the tables in data/. Each table script exposes `const ALL` (Dictionary by id).

const Races := preload("res://data/races.gd")
const Classes := preload("res://data/classes.gd")
const Abilities := preload("res://data/abilities.gd")
const Talents := preload("res://data/talents.gd")
const Items := preload("res://data/items.gd")
const Enemies := preload("res://data/enemies.gd")


func race(id: StringName) -> Dictionary:
	return _find(Races.ALL, id, "race")

func cls(id: StringName) -> Dictionary:
	return _find(Classes.ALL, id, "class")

func ability(id: StringName) -> Dictionary:
	return _find(Abilities.ALL, id, "ability")

## Dictionary talent id -> talent for one class.
func talents(class_id: StringName) -> Dictionary:
	return _find(Talents.ALL, class_id, "talents")

func item_base(id: StringName) -> Dictionary:
	return _find(Items.BASES, id, "item base")

func relic(id: StringName) -> Dictionary:
	return _find(Items.RELICS, id, "relic")

func enemy(id: StringName) -> Dictionary:
	return _find(Enemies.ALL, id, "enemy")


func _find(table: Dictionary, id: StringName, what: String) -> Dictionary:
	if not table.has(id):
		push_error("DB: no %s '%s'" % [what, id])
		return {}
	return table[id]
