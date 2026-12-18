extends Node
## Audio front end. `play(id)` picks a variant of audio/sfx/<id>_<n>.ogg; unknown ids are silent.
## Music follows the game by itself: title, biome, settlement, dungeon, combat, boss.

const VOICES_3D := 18
const VOICES_2D := 8
const MAX_DISTANCE := 48.0
const VOLUME: Dictionary[StringName, float] = { ## dB trims on top of files that all peak alike
	&"swing_light": -11.0, &"swing_heavy": -8.0, &"hit_light": -3.0, &"hit_heavy": 0.0, &"hit_crit": 1.0, &"parry": -1.0, &"block": -4.0, &"guard": -12.0,
	&"dodge": -11.0, &"jump": -14.0, &"land": -9.0, &"glint": -10.0, &"ui_click": -14.0, &"ui_open": -14.0, &"pickup_coin": -10.0, &"pickup_item": -9.0,
	&"exhausted": -8.0, &"player_hurt": -5.0, &"drink": -8.0, &"bow_draw": -10.0, &"waybell": -3.0, &"level_up": -5.0, &"quest": -7.0, &"discover": -7.0,
}
const STEP_SURFACE := {&"gloamwood": &"grass", &"mirefen": &"grass", &"saltbone": &"sand", &"hoarpeaks": &"snow", &"cinderreach": &"stone", &"glasswild": &"stone"}
const CALM_AFTER := 6.0

var _sounds: Dictionary[StringName, Array] = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _last: Dictionary[StringName, int] = {} ## id -> msec, so a crowd cannot stack one sound
var _music: Array[AudioStreamPlayer] = []
var _music_id := &""
var _ambience := AudioStreamPlayer.new()
var _ambience_id := &""
var _boss := false
var _dungeon := false
var _fight := 0.0
var _scan := 0.0
var _walked := 0.0
var _was := Vector3.ZERO
var _forced := &""
var enabled := true ## QA switch


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for bus: String in ["Music", "Effects", "Ambience"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_index()
	for i in VOICES_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Effects"
		p.unit_size = 7.0
		p.max_distance = MAX_DISTANCE
		p.attenuation_filter_db = 0.0
		add_child(p)
		_voices.append(p)
	for i in VOICES_2D:
		var p := AudioStreamPlayer.new()
		p.bus = &"Effects"
		add_child(p)
		_flat.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		add_child(p)
		_music.append(p)
	_ambience.bus = &"Ambience"
	add_child(_ambience)
	_apply_volumes()
	Settings.changed.connect(func(k: StringName) -> void:
		if String(k).begins_with("vol_"):
			_apply_volumes())
	Events.boss_engaged.connect(func(_b: Node3D, _t: String) -> void: _boss = true)
	Events.boss_disengaged.connect(func(_b: Node3D) -> void: _boss = false)
	Events.dungeon_entered.connect(func(_id: String) -> void: _dungeon = true)
	Events.dungeon_completed.connect(func(_id: String) -> void: play(&"discover"))
	Events.dungeon_left.connect(func(_id: String) -> void: _dungeon = false)
	Events.player_respawned.connect(func() -> void:
		_boss = false
		_dungeon = false)
	Events.location_discovered.connect(func(_id: String, _t: String) -> void: play(&"discover"))
	Events.quest_updated.connect(func(_id: StringName) -> void: play(&"ui_open"))
	Events.quest_completed.connect(func(_id: StringName) -> void: play(&"quest"))
	Events.damage_dealt.connect(func(target: Node3D, info: DamageInfo, _a: float, _r: int) -> void:
		if not info.is_dot and (target == Game.player or info.is_player_owned):
			_fight = CALM_AFTER)
	Game.state_changed.connect(func(_s: int) -> void:
		_boss = false
		_dungeon = false
		_fight = 0.0
		_forced = &"")
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is BaseButton:
			(n as BaseButton).pressed.connect(play.bind(&"ui_click")))


func _index() -> void:
	# Exported builds list "x.ogg.import"; the resource still loads by its original name.
	for f in DirAccess.get_files_at("res://audio/sfx"):
		var file := f.trim_suffix(".import").trim_suffix(".remap")
		if not file.ends_with(".ogg"):
			continue
		var stem := file.trim_suffix(".ogg")
		var id := StringName(stem.left(stem.rfind("_")))
		if not _sounds.has(id):
			_sounds[id] = []
		var path := "res://audio/sfx/" + file
		if path not in _sounds[id]:
			_sounds[id].append(path)


func has_sound(id: StringName) -> bool:
	return _sounds.has(id)


func play(id: StringName, position: Variant = null, volume_db := 0.0) -> void:
	if not enabled or not _sounds.has(id):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -1000)) < 45:
		return
	_last[id] = now
	var list := _sounds[id]
	var i := randi() % list.size()
	if list[i] is String:
		list[i] = load(list[i])
	var db: float = VOLUME.get(id, -5.0) + volume_db
	var pitch := randf_range(0.95, 1.06)
	if position is Vector3:
		var cam := get_viewport().get_camera_3d()
		if cam and cam.global_position.distance_to(position) > MAX_DISTANCE:
			return
		var v := _free_voice()
		v.stream = list[i]
		v.global_position = position
		v.volume_db = db + 3.0
		v.pitch_scale = pitch
		v.play()
		return
	for p in _flat:
		if not p.playing:
			p.stream = list[i]
			p.volume_db = db
			p.pitch_scale = 1.0
			p.play()
			return


func _free_voice() -> AudioStreamPlayer3D:
	var oldest := _voices[0]
	for v in _voices:
		if not v.playing:
			return v
		if v.get_playback_position() > oldest.get_playback_position():
			oldest = v
	return oldest


## Forces a track until called with &"" again, for story moments. Otherwise music chooses itself.
func music(id: StringName) -> void:
	_forced = id


func ambience(id: StringName) -> void:
	if id == _ambience_id:
		return
	_ambience_id = id
	var t := create_tween()
	t.tween_property(_ambience, ^"volume_db", -50.0, 0.8 if _ambience.playing else 0.01)
	t.tween_callback(func() -> void:
		_ambience.stop()
		_ambience.stream = _loop("res://audio/ambience/%s.ogg" % id) if _ambience_id == id and id != &"" else null
		if _ambience.stream:
			_ambience.play())
	t.tween_property(_ambience, ^"volume_db", -4.0, 1.5)


static func _loop(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStreamOggVorbis = load(path)
	s.loop = true
	return s


func _choose() -> StringName:
	if _forced != &"":
		return _forced
	if Game.state != Game.State.PLAYING or not is_instance_valid(Game.world):
		return &"title"
	var at: Vector3 = Game.player.global_position if is_instance_valid(Game.player) else Vector3.ZERO
	var biome: StringName = Game.world.biome_at(at.x, at.z)
	if _boss:
		return &"court" if biome == &"glasswild" else &"boss"
	if _fight > 0.0:
		return &"combat"
	if _dungeon:
		return &"dungeon"
	for s in Game.world.plan.sites:
		if s.kind == &"settlement" and Vector2(at.x, at.z).distance_to(s.pos) < s.radius + 12.0:
			return &"settlement"
	return biome


func _switch(id: StringName) -> void:
	_music_id = id
	var fast := id in [&"combat", &"boss", &"court"]
	var old := _music[0]
	var fresh := _music[1]
	_music = [fresh, old]
	for p in _music: # a track may still be fading from the last change
		if p.has_meta(&"tween") and (p.get_meta(&"tween") as Tween).is_valid():
			(p.get_meta(&"tween") as Tween).kill()
	fresh.stop()
	fresh.stream = _loop("res://audio/music/%s.ogg" % id)
	fresh.volume_db = -40.0
	if fresh.stream:
		fresh.play()
	var up := create_tween()
	up.tween_property(fresh, ^"volume_db", -4.0 if fast else -7.0, 0.6 if fast else 2.5).set_trans(Tween.TRANS_SINE)
	fresh.set_meta(&"tween", up)
	var down := create_tween()
	down.tween_property(old, ^"volume_db", -50.0, 0.8 if fast else 2.5)
	down.tween_callback(old.stop)
	old.set_meta(&"tween", down)


func _process(delta: float) -> void:
	_fight = maxf(0.0, _fight - delta)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.4
		var id := _choose()
		if id != _music_id:
			_switch(id)
		if Game.state == Game.State.PLAYING and is_instance_valid(Game.world) and is_instance_valid(Game.player):
			ambience(&"dungeon" if _dungeon else Game.world.biome_at(Game.player.global_position.x, Game.player.global_position.z))
		else:
			ambience(&"")
	_footsteps()


func _footsteps() -> void:
	var p := Game.player as Player
	if not is_instance_valid(p) or get_tree().paused:
		return
	var at := p.global_position
	var moved := Vector2(at.x - _was.x, at.z - _was.z).length()
	_was = at
	if moved > 2.0 or not p.is_on_floor() or p.state != Player.State.MOVE and not p.is_mounted():
		return
	_walked += moved
	var stride := 3.2 if p.is_mounted() else (2.1 if p.is_sprinting() else 1.45)
	if _walked < stride:
		return
	_walked = 0.0
	var surface: StringName = STEP_SURFACE.get(Game.world.biome_at(at.x, at.z), &"stone") if is_instance_valid(Game.world) else &"stone"
	if _dungeon:
		surface = &"stone"
	elif is_instance_valid(Game.world) and Game.world.water_level_at(at.x, at.z) > at.y:
		surface = &"water"
	play(StringName("step_" + surface), at, -11.0)


func _apply_volumes() -> void:
	for pair: Array in [["Master", &"vol_master"], ["Music", &"vol_music"], ["Effects", &"vol_sfx"], ["Ambience", &"vol_ambience"]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(pair[0]), linear_to_db(maxf(0.0001, float(Settings.get_value(pair[1])))))
