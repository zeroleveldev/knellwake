class_name ConfirmBox
extends ColorRect
## A question with two answers. Anything else waits.

var _action: Callable


func setup(title: String, text: String, yes: String, action: Callable) -> void:
	_action = action
	color = Color(0.01, 0.012, 0.018, 0.7)
	mouse_filter = MOUSE_FILTER_STOP
	process_mode = PROCESS_MODE_ALWAYS
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var col := UiStyle.column(14)
	col.custom_minimum_size.x = 420
	col.add_child(UiStyle.heading(title, 22))
	var p := UiStyle.para(text, 17, UiStyle.DIM)
	p.custom_minimum_size.x = 420
	col.add_child(p)
	var row := UiStyle.row(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(UiStyle.button("Cancel", cancel, 130))
	row.add_child(UiStyle.button(yes, accept, 130))
	col.add_child(row)
	centre.add_child(UiStyle.panel(col, 20, UiStyle.INK))


func accept() -> void:
	_leave()
	_action.call()


func cancel() -> void:
	_leave()


func _leave() -> void:
	get_parent().remove_child(self)
	queue_free()
