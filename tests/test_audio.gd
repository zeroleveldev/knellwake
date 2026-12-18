extends RefCounted
## Every sound the game asks for exists, and every stream loads.
func run(t: Variant) -> void:
	var sfx: Node = t.root.get_node("Sfx")
	var re := RegEx.create_from_string("(?:Sfx|fx)\\.play\\((.*)")
	var lit := RegEx.create_from_string("&\"([a-z_]+)\"")
	for dir: String in ["actors/player", "actors/combat", "actors/enemies", "actors/bosses", "actors/loot", "world", "ui"]:
		for f in DirAccess.get_files_at("res://" + dir):
			if f.ends_with(".gd"):
				for m in re.search_all(FileAccess.get_file_as_string("res://%s/%s" % [dir, f])):
					for id in lit.search_all(m.get_string(1)):
						t.ok(sfx.has_sound(StringName(id.get_string(1))), "%s plays %s" % [f, id.get_string(1)])
	for e: Dictionary in t.root.get_node("DB").Enemies.ALL.values():
		for what: String in ["alert_", "death_"]:
			if String(e.get("sounds", "")) != "":
				t.ok(sfx.has_sound(StringName(what + String(e.sounds))), "%s%s for %s" % [what, e.sounds, e.id])
	for type: StringName in DamageInfo.TYPES:
		t.ok(sfx.has_sound(StringName("cast_" + type)), "cast_" + type)
	for id: String in ["title", "combat", "boss", "court", "dungeon", "settlement"] + WorldPlan.BIOMES.map(func(b: StringName) -> String: return String(b)):
		var s: AudioStream = load("res://audio/music/%s.ogg" % id)
		t.ok(s != null and s.get_length() > 20.0, "music " + id)
