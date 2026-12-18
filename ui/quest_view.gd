class_name QuestView
extends RefCounted
## Where quests lead, and quest facts in words. Pure lookups over QuestLog and the world plan.
## If Game.world has `objective_points(quest: StringName, objective: StringName) -> Array[Vector3]`, its answer wins
## (an empty array means "no marker"); otherwise the objective's place role is resolved against the plan.

const NPCs := preload("res://data/npcs.gd")
const Biomes := preload("res://data/biomes.gd")
const KIND_COLORS := {"main": Color("f0c75e"), "side": Color("8fc7ff"), "bounty": Color("e08a5c")}
const PLACE_WORDS := {"settlement": "the settlement", "waybell": "a Waybell", "ruin": "a ruin", "shrine": "a shrine", "camp": "a camp", "barrow": "the barrow", "landmark": "a landmark", "warden": "the Warden's ground", "dungeon": "a dungeon", "road": "along the roads", "wilds": "in the wilds"}


static func color(q: Dictionary) -> Color:
	return KIND_COLORS.get(String(q.get("kind", "side")), UiStyle.BONE)


static func biome_name(id: StringName) -> String:
	return Biomes.ALL[id].name if Biomes.ALL.has(id) else ""


## Tracked quests, story first.
static func tracked(c: CharacterData) -> Array[StringName]:
	var out: Array[StringName] = []
	for kind: String in ["main", "side", "bounty"]:
		for id: StringName in c.quests:
			if QuestLog.state(c, id) in ["active", "ready"] and c.quests[id].get("tracked", false) and QuestLog.quest(c, id).get("kind", "") == kind:
				out.append(id)
	return out


static func giver_line(q: Dictionary) -> String:
	if q.get("giver", &"") == &"board":
		return "Any notice board"
	var n: Dictionary = NPCs.ALL.get(q.get("giver", &""), {})
	return "%s, %s" % [n.name, NPCs.SETTLEMENTS[n.biome].name] if not n.is_empty() else ""


static func objective_line(c: CharacterData, id: StringName, o: Dictionary) -> String:
	var n := QuestLog.progress(c, id, o.id)
	return String(o.text) + ("" if int(o.count) <= 1 else "  %d / %d" % [mini(n, int(o.count)), int(o.count)])


static func place_line(o: Dictionary) -> String:
	var p := String(o.get("place", "")).split(":")
	if p.size() < 2:
		return ""
	var where := biome_name(StringName(p[1]))
	if p[0] == "settlement" and NPCs.SETTLEMENTS.has(StringName(p[1])):
		return "%s, %s" % [NPCs.SETTLEMENTS[StringName(p[1])].name, where]
	var word: String = PLACE_WORDS.get(p[0], p[0])
	return "%s, %s" % [word, where if where != "" else "nearby"]


static func reward_line(r: Dictionary) -> String:
	var out := PackedStringArray(["%s experience" % UiStyle.number(r.xp), "%s Tolls" % UiStyle.number(r.tolls)])
	for i: Dictionary in r.get("items", []):
		if i.has("base"):
			out.append("%s%s" % ["%d " % int(i.qty) if int(i.get("qty", 1)) > 1 else "", DB.item_base(i.base).name])
		else:
			var rarity := StringName(i.get("rarity", &"fine"))
			out.append(UiStyle.tag("%s %s" % [Loot.RARITY_NAMES[rarity], String(StatView.GEAR_SLOTS.get(StringName(i.get("slot", &"")), "item")).to_lower()], Loot.RARITY_COLORS[rarity]))
	if StringName(r.get("mount", &"")) != &"":
		out.append(UiStyle.tag(preload("res://data/mounts.gd").ALL[r.mount].name, UiStyle.VERDIGRIS))
	if int(r.get("talent_point", 0)) > 0:
		out.append(UiStyle.tag("a talent point", UiStyle.VERDIGRIS))
	return ", ".join(out)


# --- places ---

static func _plan() -> WorldPlan:
	return Game.world.plan if is_instance_valid(Game.world) and Game.world is World else null


static func here() -> Vector2:
	return Vector2(Game.player.global_position.x, Game.player.global_position.z) if is_instance_valid(Game.player) else Vector2.ZERO


## Points to mark for a quest now: [{pos: Vector2, radius, text, ready}]. Radius above 0 means "somewhere around here".
static func marks(c: CharacterData, id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var plan := _plan()
	if plan == null:
		return out
	var q := QuestLog.quest(c, id)
	if QuestLog.state(c, id) == "ready":
		var giver: Dictionary = NPCs.ALL.get(q.giver, {})
		var s := _nearest(plan, "settlement", String(giver.get("biome", "nearest")), -1)
		if not s.is_empty():
			out.append({"pos": s.pos, "radius": 0.0, "text": "Return to " + (giver.name if not giver.is_empty() else "a notice board"), "ready": true})
		return out
	for o: Dictionary in QuestLog.visible_objectives(c, id):
		if not QuestLog.is_open(c, id, o):
			continue
		if Game.world.has_method(&"objective_points"):
			for p: Vector3 in Game.world.call(&"objective_points", id, StringName(o.id)):
				out.append({"pos": Vector2(p.x, p.z), "radius": 0.0, "text": o.text, "ready": false})
			continue
		var place := String(o.get("place", "")).split(":")
		if place.size() < 2:
			continue
		if place[0] in ["road", "wilds"]:
			var b := WorldPlan.BIOMES.find(StringName(place[1]))
			if b >= 0 and plan.biome_at(here().x, here().y) != StringName(place[1]):
				out.append({"pos": plan.centres[b], "radius": 320.0, "text": o.text, "ready": false})
			continue
		var s := _nearest(plan, place[0], place[1], place[2].to_int() if place.size() > 2 and place[2].is_valid_int() else -1)
		if not s.is_empty():
			out.append({"pos": s.pos, "radius": 0.0, "text": o.text, "ready": false})
	return out


static func _nearest(plan: WorldPlan, kind: String, biome: String, index: int) -> Dictionary:
	var best := {}
	var from := here()
	for s in plan.sites:
		if String(s.kind) != kind or biome != "nearest" and String(s.biome) != biome or index >= 0 and int(s.index) != index:
			continue
		if best.is_empty() or from.distance_squared_to(s.pos) < from.distance_squared_to(best.pos):
			best = s
	return best
