class_name AbilityText
extends RefCounted
## Abilities and talent effects in plain words, with the numbers this character really has.

const KINDS := {"melee_arc": "Strike", "projectile": "Projectile", "nova": "Burst around you", "ground_aoe": "Area on the ground", "dash_strike": "Charge", "blink": "Teleport", "leap": "Leap", "chain": "Chain",
	"buff": "Enchantment", "heal": "Healing", "summon": "Summon", "trap": "Trap", "beam": "Channelled beam"}
const DAMAGE := {&"physical": "physical", &"fire": "fire", &"frost": "frost", &"storm": "storm", &"poison": "poison", &"radiant": "radiant", &"hollow": "hollow"}
const STATUS_VERB := {&"burn": "burns", &"chill": "chills", &"freeze": "freezes", &"shock": "shocks", &"poison": "poisons", &"bleed": "makes them bleed", &"sunder": "sunders armour", &"stun": "stuns", &"mark": "marks"}
const STATUS_STATE := {&"burn": "burning", &"chill": "chilled", &"freeze": "frozen", &"shock": "shocked", &"poison": "poisoned", &"bleed": "bleeding", &"sunder": "sundered", &"stun": "stunned", &"mark": "marked"}
## key: [words, unit]. Units: m, s, deg, n (plain number), pct
const KEYS := {
	"angle": ["wider sweep", "deg"], "width": ["wider", "m"], "repeat": ["extra uses each time", "n"], "power": ["damage", "pct"], "count": ["more at once", "n"], "spread": ["spread", "deg"], "cooldown": ["cooldown", "s"],
	"radius": ["radius", "m"], "hits": ["more hits", "n"], "cost": ["cost", "n"], "duration": ["duration", "s"], "charges": ["charges", "n"], "distance": ["distance", "m"], "explode_radius": ["blast radius", "m"], "chains": ["more leaps", "n"],
	"poise": ["stagger", "n"], "range": ["reach", "m"], "pierce": ["enemies pierced", "n"], "cast_time": ["casting time", "s"], "arm_time": ["arming time", "s"], "knockback": ["push", "n"],
	"heal_on_hit": ["of your health for each enemy hit", "pct"], "refund_on_crit": ["of the cost back on a critical", "pct"],
	"status.duration": ["longer affliction", "s"], "status.chance": ["chance to afflict", "pct"], "status.potency": ["damage over time", "pct"],
	"bonus_vs.more": ["damage to the afflicted", "pct"], "self_buff.duration": ["longer effect on you", "s"], "leave_ground.power": ["ground damage", "pct"],
}
## {p}: the value as a percentage, {n}: as a number
const FLAGS := {
	&"cheat_death": "A killing blow leaves you at {p} health, once every 2 minutes", &"block_reflect": "Attackers you block or parry take {p} weapon damage", &"guard_counter": "First hit after a block or parry deals {p} more",
	&"parry_window": "{n} s longer to parry", &"parry_burst": "A parry bursts for {p} weapon damage", &"hurt_nova": "Being wounded releases {p} weapon damage around you", &"unstoppable": "Nothing staggers you while you attack",
	&"resource_shield": "{p} of damage is taken from your resource instead", &"overheal_ward": "Healing past full becomes a ward of up to {p} of your health", &"evade_crit": "After dodging a blow, your next hit is a critical for {p} more",
	&"evade_cooldown": "Dodging a blow takes {n} s off all cooldowns", &"dodge_blink": "Your dodge is a short teleport", &"backstab": "{p} more damage from behind", &"distance_damage": "Up to {p} more damage at long range",
	&"execute": "{p} more damage to enemies below 30% health", &"stagger_damage": "{p} more damage to staggered, stunned or frozen enemies", &"status_damage": "{p} more damage for each different affliction on the target",
	&"resource_damage": "Up to {p} more damage the fuller your resource", &"basic_burn": "Basic attacks burn {p} of the time", &"basic_chill": "Basic attacks chill {p} of the time", &"basic_shock": "Basic attacks shock {p} of the time",
	&"basic_poison": "Basic attacks poison {p} of the time", &"light_projectile": "Light attacks throw a bolt for {p} weapon damage", &"heavy_shockwave": "Heavy attacks send a wave for {p} weapon damage",
	&"basic_cooldown": "Each basic attack that hits takes {n} s off all cooldowns", &"crit_bleed": "Criticals bleed for {p} weapon damage a second", &"shock_chain": "Hits on shocked enemies arc onward for {p}",
	&"freeze_shatter": "The first hit on a frozen enemy shatters it for {p} weapon damage", &"status_spread": "The dead pass their afflictions on within {n} m", &"kill_explode": "Enemies you kill burst for {p} weapon damage",
	&"kill_frenzy": "Each kill gives {p} attack and cast speed for 6 s, up to 5 times", &"spend_heal": "Every 10 resource spent heals {p} of your health", &"spend_empower": "After a paid ability your next basic attack deals {p} more",
	&"blood_price": "Missing resource may be paid in blood: {p} health for each 10", &"ability_echo": "Damaging abilities repeat {p} of the time at half power", &"companion_heal": "Companion hits heal {p} of your health",
	&"companion_burst": "Companions burst for {p} weapon damage when they end", &"companion_strike": "Paid abilities make every companion strike for {p} weapon damage", &"low_health_damage": "{p} more damage below half health",
	&"moving_regen": "Resource returns {p} faster while you move", &"rest_regen": "Health returns {p} faster out of combat",
}
const STAT_GLYPHS := {&"crit_chance": "target", &"crit_damage": "star", &"armor": "chest_heavy", &"max_health": "heart", &"block_power": "shield", &"attack_speed": "swing", &"cast_speed": "staff", &"move_speed": "footsteps", &"poise": "anvil", &"resource_gain": "up",
	&"resource_regen": "spiral", &"max_resource": "spiral", &"fire_damage": "flame", &"frost_damage": "flake", &"storm_damage": "bolt", &"poison_damage": "poison", &"radiant_damage": "sun", &"physical_damage": "sword", &"melee_damage": "greatsword", &"ranged_damage": "arrow",
	&"spell_damage": "staff", &"summon_damage": "horns", &"summon_duration": "horns", &"heal_power": "heart", &"dodge_cost": "dodge", &"stamina_regen": "wind", &"damage": "sword", &"life_steal": "bleed", &"poise_damage": "mace", &"status_duration": "candle_of_quiet", &"status_power": "skull", &"physical_resist": "shield"}
const FLAG_GLYPHS := {&"stagger_damage": "stars", &"unstoppable": "anvil", &"heavy_shockwave": "wave", &"crit_bleed": "bleed", &"spend_heal": "heart", &"resource_damage": "up", &"low_health_damage": "skull", &"execute": "greataxe", &"blood_price": "bleed", &"guard_counter": "shield",
	&"block_reflect": "shield", &"parry_window": "mirror_guard", &"parry_burst": "mirror_guard", &"hurt_nova": "spellburst", &"cheat_death": "bell", &"kill_frenzy": "swing", &"status_spread": "skull", &"basic_poison": "poison", &"kill_explode": "spellburst", &"status_damage": "eye",
	&"backstab": "dagger", &"evade_crit": "dodge", &"evade_cooldown": "dodge", &"dodge_blink": "footsteps", &"basic_chill": "flake", &"freeze_shatter": "ice", &"resource_shield": "glass_ward", &"basic_shock": "bolt", &"light_projectile": "crescent_cut", &"shock_chain": "arc_lash",
	&"ability_echo": "spiral", &"basic_cooldown": "hour_of_knives", &"overheal_ward": "glass_ward", &"spend_empower": "rune_edge", &"distance_damage": "longshot", &"moving_regen": "footsteps", &"companion_heal": "mending_post", &"companion_strike": "horns", &"companion_burst": "horns", &"basic_burn": "flame", &"rest_regen": "candle_of_quiet"}


# --- pictures ---

## Dark plate tinted by damage type, with the ability's symbol.
static func paint(on: CanvasItem, r: Rect2, a: Dictionary, bright := 1.0) -> void:
	var c: Color = Fx.COLORS.get(StringName(a.get("damage_type", &"physical")), UiStyle.BONE)
	on.draw_rect(r, Color("0d0f14"))
	on.draw_rect(r, Color(c.darkened(0.5), 0.5 * bright))
	on.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5)), Color(c, 0.07 * bright))
	var id := String(a.id)
	Glyph.draw(on, "crescent_cut" if id == "crescent" else (id if Glyph.has(id) else "star"), r.grow(-r.size.x * 0.15), Color(UiStyle.BONE.darkened(1.0 - bright), 1.0), Color(c.darkened(1.0 - bright), 1.0), c.darkened(0.82))


static func talent_glyph(t: Dictionary) -> String:
	for e: Dictionary in t.effects:
		if e.type == "ability" and Glyph.has(String(e.ability)):
			return "crescent_cut" if e.ability == &"crescent" else String(e.ability)
	for e: Dictionary in t.effects:
		if e.type == "flag":
			return FLAG_GLYPHS.get(StringName(e.flag), "star")
		if e.type == "stat":
			return STAT_GLYPHS.get(StringName(e.stat), "star")
	return "star"


# --- abilities ---

## Average damage of one hit of this ability for this character, before the enemy's defences.
static func hit_damage(a: Dictionary, c: CharacterData) -> float:
	var type := StringName(a.damage_type)
	var school := DB.Abilities.school(a, c.weapon_type())
	return float(a.power) * c.stats.value(&"weapon_damage") * c.stats.mult(&"damage") * c.stats.mult(school) * c.stats.mult(StringName(String(type) + "_damage"))


static func cost(a: Dictionary, c: CharacterData) -> int:
	return roundi(float(a.cost) * maxf(0.0, 1.0 - c.stats.value(&"cost_reduction")))


## Full card as BBCode.
static func card(id: StringName, c: CharacterData) -> String:
	var a := c.ability(id)
	var plain := DB.ability(id)
	var col: Color = Fx.COLORS.get(StringName(a.damage_type), UiStyle.BONE)
	var out := PackedStringArray()
	out.append("[font_size=21]%s[/font_size]" % UiStyle.tag(a.name, col))
	var res: Dictionary = DB.cls(c.cls).resource
	var facts := PackedStringArray([KINDS.get(String(a.kind), "Ability")])
	facts.append("%d %s" % [cost(a, c), res.name])
	facts.append("%s s cooldown" % _num(float(a.cooldown) / maxf(0.05, c.stats.mult(&"cooldown_rate"))))
	if float(a.cast_time) > 0.0:
		facts.append("%s s to cast" % _num(a.cast_time))
	if int(a.get("charges", 1)) > 1:
		facts.append("%d charges" % int(a.charges))
	out.append(UiStyle.tag("   ".join(facts), UiStyle.DIM))
	out.append("[i]%s[/i]" % a.desc)
	out.append("")
	for l in lines(a, c):
		out.append(l)
	var changes := _changes(a, plain)
	if not changes.is_empty():
		out.append("\n" + UiStyle.tag("Changed by your talents and relics: " + ", ".join(changes) + ".", UiStyle.VERDIGRIS))
	if int(a.level) > c.level:
		out.append("\n" + UiStyle.tag("You learn this at level %d." % int(a.level), UiStyle.BAD))
	return "\n".join(out)


static func lines(a: Dictionary, c: CharacterData) -> PackedStringArray:
	var out := PackedStringArray()
	var kind := String(a.kind)
	var power := float(a.power)
	if power > 0.0:
		var times := ""
		var n := int(a.get("hits", 1)) if kind == "melee_arc" else (int(a.get("count", 1)) if kind == "projectile" else 1)
		if n > 1:
			times = " %s %d" % ["times" if kind == "melee_arc" else "each, in a spread of", n]
		if float(a.get("tick", 0.0)) > 0.0:
			times += " every %s s for %s s" % [_num(a.tick), _num(a.duration)]
		if int(a.get("repeat", 0)) > 0:
			times += ", %d times over" % (int(a.repeat) + 1)
		out.append("%s %s damage (%d%% of weapon)%s." % [UiStyle.tag(UiStyle.number(hit_damage(a, c)), Color.WHITE), DAMAGE.get(StringName(a.damage_type), ""), roundi(power * 100.0), times])
	match kind:
		"melee_arc": out.append("Reaches %s m%s." % [_num(a.range), " all around you" if float(a.angle) >= 360.0 else " in front of you"])
		"projectile":
			if int(a.get("pierce", 0)) > 0:
				out.append("Passes through %s." % ("everything in its way" if int(a.pierce) > 20 else "%d enemies" % int(a.pierce) if int(a.pierce) > 1 else "one enemy"))
			if float(a.get("explode_radius", 0.0)) > 0.0:
				out.append("Bursts %s m wide." % _num(a.explode_radius))
		"nova": out.append("Reaches %s m around you." % _num(a.radius))
		"ground_aoe":
			out.append("Covers %s m, %s." % [_num(a.radius), "around you" if float(a.range) <= 0.0 else "placed up to %s m away" % _num(a.range)])
		"dash_strike", "blink": out.append("Carries you %s m." % _num(a.distance))
		"leap": out.append("Leaps up to %s m and strikes %s m around the landing." % [_num(a.distance), _num(a.radius)])
		"chain": out.append("Reaches %s m, then leaps to %d more enemies." % [_num(a.range), int(a.chains)])
		"heal": out.append("Restores %d%% of your health." % roundi(float(a.amount) * 100.0 * c.stats.mult(&"heal_power")))
		"summon": out.append("%s for %s s." % ["Stays" if int(a.get("count", 1)) == 1 else "%d stay" % int(a.count), _num(float(a.duration) * c.stats.mult(&"summon_duration"))])
		"trap": out.append("Triggers within %s m. Lasts %s s." % [_num(a.radius), _num(a.duration)])
		"beam": out.append("Reaches %s m." % _num(a.range))
		"buff": out.append("Lasts %s s." % _num(a.duration))
	for m: Dictionary in a.get("mods", []):
		out.append(StatBlock.describe(m) + ".")
	for f: Variant in a.get("flags", {}):
		out.append(flag_text(StringName(f), float(a.flags[f])) + ".")
	if a.get("status", {}) is Dictionary and not a.get("status", {}).is_empty():
		var s: Dictionary = a.status
		var chance := clampf(float(s.get("chance", 1.0)) * c.stats.mult(&"status_chance"), 0.0, 1.0)
		out.append("%s for %s s%s." % [String(STATUS_VERB.get(StringName(s.id), s.id)).capitalize().left(1) + String(STATUS_VERB.get(StringName(s.id), s.id)).substr(1), _num(s.duration), "" if chance >= 0.995 else ", %d%% of the time" % roundi(chance * 100.0)])
	if a.has("bonus_vs"):
		out.append("%d%% more damage to %s enemies." % [roundi(float(a.bonus_vs.more) * 100.0), STATUS_STATE.get(StringName(a.bonus_vs.status), "afflicted")])
	if String(a.get("consume_status", "")) != "":
		out.append("Uses up the %s on them." % {&"bleed": "bleeding", &"mark": "mark", &"burn": "burning", &"poison": "poison"}.get(StringName(a.consume_status), "affliction"))
	if float(a.get("heal_on_hit", 0.0)) > 0.0:
		out.append("Each enemy struck restores %s of your health." % _pct(a.heal_on_hit))
	if float(a.get("refund_on_crit", 0.0)) > 0.0:
		out.append("A critical returns %s of the cost." % _pct(a.refund_on_crit))
	if a.get("on_kill_reset", false):
		out.append("A kill readies it again at once.")
	if float(a.get("iframes", 0.0)) > 0.0:
		out.append("You cannot be hit for %s s." % _num(a.iframes))
	if a.has("leave_ground"):
		out.append("Leaves %s m of harmful ground for %s s." % [_num(a.leave_ground.radius), _num(a.leave_ground.duration)])
	if a.has("self_buff"):
		var m := PackedStringArray()
		for x: Dictionary in a.self_buff.get("mods", []):
			m.append(StatBlock.describe(x))
		out.append("Then, for %s s: %s." % [_num(a.self_buff.get("duration", 4.0)), ", ".join(m)])
	if a.get("move_while_casting", false):
		out.append("You can walk while it lasts.")
	return out


static func _changes(a: Dictionary, plain: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for k: String in ["power", "cost", "cooldown", "cast_time", "hits", "count", "repeat", "radius", "angle", "range", "distance", "width", "duration", "charges", "chains", "pierce", "explode_radius", "damage_type", "heal_on_hit"]:
		if a.get(k) != plain.get(k) and a.has(k):
			out.append({"power": "damage", "damage_type": "element", "heal_on_hit": "healing", "count": "number", "repeat": "extra uses", "explode_radius": "blast", "cast_time": "casting time", "hits": "hits"}.get(k, k))
	for k: String in ["status", "leave_ground", "self_buff", "bonus_vs", "flags", "consume_status", "refund_on_crit", "on_kill_reset"]:
		if a.get(k) != plain.get(k):
			out.append({"status": "affliction", "leave_ground": "ground left behind", "self_buff": "effect on you", "bonus_vs": "bonus damage", "flags": "extra effects", "consume_status": "affliction used", "refund_on_crit": "refund", "on_kill_reset": "reset on kill"}[k])
	return out


# --- talents ---

static func flag_text(f: StringName, v: float) -> String:
	return String(FLAGS.get(f, String(f).capitalize())).replace("{p}", _pct(v)).replace("{n}", _num(v))


## What a talent gives in total at a rank, one line for each effect.
static func talent_lines(t: Dictionary, rank: int) -> PackedStringArray:
	var out := PackedStringArray()
	for e: Dictionary in t.effects:
		match String(e.type):
			"stat": out.append(StatBlock.describe({"stat": e.stat, "op": e.op, "value": float(e.value) * rank}))
			"flag": out.append(flag_text(StringName(e.flag), float(e.value) * rank))
			"ability": out.append(_ability_effect(e, rank))
	return out


static func _ability_effect(e: Dictionary, rank: int) -> String:
	var who: String = DB.ability(e.ability).name if e.ability != &"*" else "Every ability"
	var key := String(e.key)
	var row: Array = KEYS.get(key, [key.get_slice(".", key.count(".")).replace("_", " "), "n"])
	match String(e.op):
		"mul":
			var f := pow(float(e.value), rank) - 1.0
			return "%s: %+d%% %s" % [who, roundi(f * 100.0), row[0]]
		"add":
			if key.begins_with("flags."):
				return "%s: %s" % [who, flag_text(StringName(key.substr(6)), float(e.value) * rank)]
			return "%s: +%s %s" % [who, _unit(float(e.value) * rank, row[1]), row[0]]
	if e.value is Dictionary:
		match key:
			"status": return "%s %s" % [who, STATUS_VERB.get(StringName(e.value.id), "afflicts")]
			"leave_ground": return "%s leaves %s m of harmful ground for %s s" % [who, _num(e.value.radius), _num(e.value.duration)]
			"bonus_vs": return "%s deals %s more damage to %s enemies" % [who, _pct(e.value.more), STATUS_STATE.get(StringName(e.value.status), "afflicted")]
			"self_buff":
				var m := PackedStringArray()
				for x: Dictionary in e.value.mods:
					m.append(StatBlock.describe(x))
				return "%s gives you %s for %s s" % [who, ", ".join(m), _num(e.value.duration)]
	match key:
		"on_kill_reset": return "%s is ready again after a kill" % who
		"move_while_casting": return "You can walk during %s" % who
		"consume_status": return "%s no longer ends the affliction" % who if String(e.value) == "" else "%s uses up the %s" % [who, e.value]
		"damage_type": return "%s deals %s damage" % [who, e.value]
		"status.id": return "%s %s instead" % [who, STATUS_VERB.get(StringName(e.value), "afflicts")]
		"bonus_vs.status": return "%s is stronger against %s enemies" % [who, STATUS_STATE.get(StringName(e.value), "afflicted")]
		"charges": return "%s holds %d charges" % [who, int(e.value)]
		"cast_time": return "%s is instant" % who if float(e.value) <= 0.0 else "%s: %s s to cast" % [who, _num(e.value)]
	if key.begins_with("flags."):
		return "%s: %s" % [who, flag_text(StringName(key.substr(6)), float(e.value))]
	return "%s: %s %s" % [who, row[0], _unit(float(e.value), row[1])]


static func _unit(v: float, unit: String) -> String:
	match unit:
		"m": return _num(v) + " m"
		"s": return _num(v) + " s"
		"deg": return _num(v) + " degrees"
		"pct": return _pct(v)
	return _num(v)


static func _num(v: Variant) -> String:
	return String.num(float(v), 2).trim_suffix(".0")


static func _pct(v: Variant) -> String:
	return String.num(float(v) * 100.0, 1).trim_suffix(".0") + "%"
