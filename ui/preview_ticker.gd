class_name PreviewTicker
extends Node
var visual: CharacterVisual

func _process(delta: float) -> void:
	visual.set_locomotion(Vector2.ZERO)
	visual.advance(delta)
