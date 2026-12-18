class_name DeathView
extends Control
## What killed you, and where you will wake.

var _title := UiStyle.heading("THE BELL TOLLS FOR YOU", 46, Color("d8483c"))
var _who := UiStyle.label("", 20)
var _where := UiStyle.label("", 17, UiStyle.DIM)
var _killer := ""


func _ready() -> void:
	visible = false
	process_mode = PROCESS_MODE_PAUSABLE
	var dark := ColorRect.new()
	dark.color = Color(0.03, 0.005, 0.005, 0.62)
	dark.mouse_filter = MOUSE_FILTER_IGNORE
	dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dark)
	var centre := CenterContainer.new()
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var col := UiStyle.column(10)
	for l: Label in [_title, _who, _where]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	centre.add_child(col)
	Events.damage_dealt.connect(func(target: Node3D, info: DamageInfo, amount: float, _r: int) -> void:
		if target != null and target == Game.player and amount > 0.0:
			_killer = (info.source as Enemy).display_name if is_instance_valid(info.source) and info.source is Enemy else "")


func show_up() -> void:
	visible = true
	_who.text = "Slain by " + _killer if _killer != "" else ""
	_who.visible = _killer != ""
	_where.text = "You will wake at the last Waybell you rang. Nothing is lost." if Game.world_state.get("last_waybell", "") != "" else "You will wake where you began. Nothing is lost."
	modulate.a = 0.0
	create_tween().tween_property(self, ^"modulate:a", 1.0, 0.9)
