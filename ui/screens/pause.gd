class_name PauseScreen
extends UiScreen
## The game menu. Payload: {}.


func _init() -> void:
	show_purse = false


func _frame() -> void:
	var centre := CenterContainer.new()
	_outer.add_child(centre)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", UiStyle.box(Color(UiStyle.INK, 0.97), Color(UiStyle.BRASS, 0.55), 1, UiStyle.pick(24, 12)))
	centre.add_child(panel)
	panel.add_child(body)


func _fill_head() -> void:
	pass


func _build() -> void:
	var col := UiStyle.column(int(UiStyle.pick(10, 6)))
	body.add_child(col)
	var head := UiStyle.row(20)
	head.add_child(UiStyle.heading("Paused", int(UiStyle.pick(30, 22))))
	head.add_child(UiStyle.gap())
	var c := Game.character
	if c:
		var who := UiStyle.label("%s, level %d" % [c.name, c.level], 16, UiStyle.DIM)
		who.size_flags_vertical = SIZE_SHRINK_CENTER
		head.add_child(who)
	col.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", int(UiStyle.pick(8, 6)))
	var w := UiStyle.pick(230, 220)
	grid.add_child(UiStyle.button("Resume", close, w))
	grid.add_child(UiStyle.button("Bag and character", func() -> void: ui.open(&"inventory"), w))
	grid.add_child(UiStyle.button("Map", func() -> void: ui.open(&"map"), w))
	grid.add_child(UiStyle.button("Journal", func() -> void: ui.open(&"journal"), w))
	grid.add_child(UiStyle.button("Settings", func() -> void: ui.open(&"settings"), w))
	grid.add_child(UiStyle.button("Full screen", SettingsScreen.toggle_fullscreen, w))
	grid.add_child(UiStyle.button("Return to last Waybell", func() -> void:
		if not is_instance_valid(Game.player) or Game.player.in_combat():
			ui.toast("Not while something is hunting you.", &"bad")
		else:
			ui.close_all()
			Game.player.respawn(), w))
	grid.add_child(UiStyle.button("Export save", func() -> void:
		Saves.save_current()
		SaveTransfer.download(Game.slot), w))
	col.add_child(grid)
	col.add_child(UiStyle.button("Save and quit to title", Game.to_title))
