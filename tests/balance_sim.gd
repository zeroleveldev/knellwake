extends RefCounted
## Expected-value fight model. Real CharacterData (stats, talents, flags) against Enemies.scaled() rows; no randomness, no scene.
## Every assumption is a constant below and is explained in docs/BALANCE.md. It is a model for comparing builds, not a playtest.

const Enemies := preload("res://data/enemies.gd")
const Items := preload("res://data/items.gd")
const Affixes := preload("res://data/affixes.gd")
const Abilities := preload("res://data/abilities.gd")
const Classes := preload("res://data/classes.gd")
const Talents := preload("res://data/talents.gd")
const Flags := preload("res://data/flags.gd")

const LEVELS := [1, 5, 10, 15, 20, 25, 30]
const CLASSES: Array[StringName] = [&"vanguard", &"duskblade", &"emberwright", &"oathkeeper", &"strider", &"stormcaller", &"spellreaver"]
const TIERS := ["normal", "pack", "elite", "boss"]
## Typical gear by level: properties per item, upgrade level, jewellery worn.
const GEAR := {1: [0.0, 0, 0], 5: [1.0, 1, 1], 10: [2.0, 2, 3], 15: [2.6, 3, 3], 20: [3.2, 5, 3], 25: [3.8, 6, 3], 30: [4.5, 8, 3]}
const WEAPON := {&"vanguard": [&"greatsword", &""], &"duskblade": [&"dagger", &""], &"emberwright": [&"staff", &""], &"oathkeeper": [&"mace", &"shield"], &"strider": [&"bow", &""], &"stormcaller": [&"staff", &""], &"spellreaver": [&"sword", &"focus"]}
## Share of the fight spent able to attack: the rest is dodging, walking and waiting.
const UPTIME := {"normal": [0.8, 0.9], "pack": [0.8, 0.88], "elite": [0.68, 0.74], "boss": [0.55, 0.6]} ## [melee, ranged]
const ATTACK_EVERY := {"normal": 2.4, "pack": 1.1, "elite": 2.2, "boss": 2.1} ## seconds between attacks aimed at the player
const AVERAGE_POWER := {"normal": 1.1, "pack": 1.1, "elite": 1.2, "boss": 1.35}
const GROUND_STAY := {"normal": 0.7, "pack": 0.65, "elite": 0.6, "boss": 0.6}
const HELPLESS := {"normal": 2.0, "pack": 2.0, "elite": 1.6, "boss": 2.2} ## length of a stagger
const ACTION := {"melee_arc": 0.8, "projectile": 0.55, "nova": 0.6, "ground_aoe": 0.6, "dash_strike": 0.55, "blink": 0.3, "leap": 0.85, "chain": 0.5, "buff": 0.5, "heal": 0.5, "summon": 0.6, "trap": 0.55, "beam": 0.1}
const FLASKS := 4
const FLASK_HEAL := 0.4
const PACK := 3

var c: CharacterData
var S: StatBlock
var cls: StringName
var path: int
var tier: String
var foe: Dictionary
var enemy_level := 1
var foes := 1
var flags := {}
var t := 0.0
var dealt := 0.0
var healed := 0.0 ## share of max health
var self_cost := 0.0
var resource := 0.0
var ready := {} ## ability -> [times when each charge is ready]
var buffs: Array = []
var status := {} ## id -> {p or stacks, until, potency}
var grounds: Array = []
var companions: Array = []
var poise := 0.0
var helpless_until := 0.0
var pending := {"evade": 0.0, "guard": 0.0, "spend": 0.0}
var report := {} ## damage by source
var _ranged := false
var _style := {}


static func style(p_cls: StringName, p_path: int) -> Dictionary:
	if p_cls == &"oathkeeper" or (p_cls == &"vanguard" and p_path == 2):
		return {"block": 0.45, "parry": 0.14, "dodge": 0.14}
	if p_cls == &"vanguard":
		return {"block": 0.22, "parry": 0.06, "dodge": 0.36}
	if p_cls == &"spellreaver":
		return {"block": 0.08, "parry": 0.1, "dodge": 0.46}
	if p_cls == &"duskblade":
		return {"block": 0.0, "parry": 0.02, "dodge": 0.64}
	return {"block": 0.0, "parry": 0.0, "dodge": 0.68} # bows and staves: distance counts as avoidance


static func build(p_cls: StringName, p_path: int, level: int) -> CharacterData:
	var ch := CharacterData.create("sim", &"stoneborn", p_cls)
	ch.level = level
	var g: Array = GEAR[level]
	var kit: Array = WEAPON[p_cls].duplicate()
	if p_cls == &"vanguard" and p_path == 2 and level >= 5:
		kit = [&"mace", &"shield"]
	if level > 1:
		ch.equipment = {}
		var ilvl := maxi(1, level - 1)
		var wear := func(slot: StringName, type: StringName, where: StringName) -> void:
			var best := &""
			for id: StringName in Items.BASES:
				var b: Dictionary = Items.BASES[id]
				if b.slot == slot and b.type == type and int(b.ilvl) <= ilvl and (best == &"" or int(b.ilvl) > int(Items.BASES[best].ilvl)):
					best = id
			if best == &"":
				return
			var item := {"uid": ch.next_uid, "base": best, "rarity": &"rare", "ilvl": ilvl, "name": "", "affixes": expected_affixes(slot, p_cls, ilvl, g[0]), "qty": 1, "upgrade": g[1], "relic": &""}
			ch.next_uid += 1
			ch.equipment[where] = item
		wear.call(&"main_hand", kit[0], &"main_hand")
		if kit[1] != &"":
			wear.call(&"off_hand", kit[1], &"off_hand")
		for slot in Items.ARMOR_SLOTS:
			wear.call(slot, StringName("armor_" + Classes.ALL[p_cls].armor), slot)
		if g[2] >= 1:
			wear.call(&"ring", &"ring", &"ring1")
		if g[2] >= 3:
			wear.call(&"ring", &"ring", &"ring2")
			wear.call(&"amulet", &"amulet", &"amulet")
	ch.recalculate()
	var order: Array = [p_path, (p_path + 1) % 3, (p_path + 2) % 3]
	for p: int in order:
		spend(ch, p)
	return ch


## Every property the class wants, each at its expected share: the average of many suitable rolls, with no cherry-picking.
static func expected_affixes(slot: StringName, p_cls: StringName, ilvl: int, count: float) -> Array:
	var out: Array = []
	var total := 0.0
	var ids := Affixes.allowed(slot, ilvl).filter(func(id: StringName) -> bool: return Loot.affix_suits(Affixes.ALL[id], p_cls))
	for id: StringName in ids:
		total += Affixes.ALL[id].weight
	for id: StringName in ids:
		var a: Dictionary = Affixes.ALL[id]
		out.append({"id": id, "stat": a.stat, "op": a.op, "value": a.max * Affixes.TIER_SHARE[Affixes.tier_for(ilvl) - 1] * 0.92 * count * a.weight / total, "tier": 1})
	return out


## Learns a path from the top down, capstone as soon as it opens.
static func spend(ch: CharacterData, p_path: int) -> void:
	var tree: Dictionary = Talents.ALL[ch.cls]
	var ids := tree.keys().filter(func(id: StringName) -> bool: return tree[id].path == p_path)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return tree[a].row > tree[b].row or (tree[a].row == tree[b].row and tree[a].col < tree[b].col))
	var moved := true
	while moved and ch.talent_points_free() > 0:
		moved = false
		for id: StringName in ids:
			if ch.learn(id):
				moved = true
				break


func flag(id: StringName) -> float:
	return flags.get(id, 0.0)


func run(ch: CharacterData, p_path: int, p_tier: String, enemy: Dictionary) -> Dictionary:
	c = ch
	S = ch.stats
	cls = ch.cls
	path = p_path
	tier = p_tier
	foe = enemy
	enemy_level = enemy.level
	foes = PACK if tier == "pack" else 1
	flags = {}
	for f: StringName in Flags.ALL:
		flags[f] = maxf(ch.flag(f), float(Classes.ALL[cls].get("flags", {}).get(f, 0.0)) + ch.flag(f) * float(ch._flags.has(f) and Classes.ALL[cls].get("flags", {}).has(f)))
	_style = style(cls, path)
	_ranged = c.weapon_type() in [&"bow", &"staff"]
	var res: Dictionary = Classes.ALL[cls].resource
	var top := S.value(&"max_resource")
	resource = top if float(res.regen) >= 3.0 else top * (0.35 if tier != "boss" else 0.2)
	for id: StringName in c.unlocked_abilities():
		var a := c.ability(id)
		var r := []
		for i in maxi(1, int(a.get("charges", 1))):
			r.append(0.0)
		ready[id] = r
	var pool: float = float(foe.health) * foes
	var limit := 900.0
	_advance(0.6 if _ranged else 0.9) # closing in
	while dealt < pool and t < limit:
		_act(pool)
	var up: Array = UPTIME[tier]
	var uptime: float = up[int(_ranged)] + (0.03 if flag(&"unstoppable") > 0 else 0.0) + (0.02 if flag(&"dodge_blink") > 0 else 0.0)
	var overkill := 1.06 if tier == "pack" else 1.0
	var kill := t / uptime * overkill
	for b: Dictionary in buffs:
		_buff(b, -1.0)
	buffs.clear()
	return {"ttk": kill, "dps": dealt / t, "ttd": _time_to_die(kill), "hits": _hits_to_die(), "report": report}


# --- player turn ---

func _act(pool: float) -> void:
	var left := pool - dealt
	var basic := _basic_value()
	var best := &""
	var best_rate: float = basic.damage / basic.time
	var saving := 0.0 ## rate of a ready ability worth waiting for, because only resource is missing
	for id: StringName in ready:
		if ready[id].min() > t:
			continue
		var a := c.ability(id)
		var cost := _cost(a)
		if cost > resource and not (flag(&"blood_price") > 0.0 and cost - resource <= 35.0 and self_cost < 0.6):
			if cost <= S.value(&"max_resource") and float(a.power) > 0.0 and left > pool * 0.1:
				saving = maxf(saving, _ability_damage(a, id, false) / _time_of(a))
			continue
		var rate := 0.0
		match String(a.kind):
			"buff":
				var same := buffs.any(func(b: Dictionary) -> bool: return b.id == id)
				rate = 1e9 if not same and left > best_rate * 4.0 else 0.0
				if id in [&"glass_ward", &"mirror_guard", &"oath_of_thorns", &"weather_skin"] and tier == "normal":
					rate = 0.0
			"summon": rate = 1e8 if left > best_rate * 4.0 or id == &"mending_post" else 0.0
			"heal": rate = 1e7 if tier in ["elite", "boss"] and t > 4.0 else 0.0
			"blink": rate = 1e6 if id == &"shadowstep" or a.has("leave_ground") else 0.0
			_:
				rate = _ability_damage(a, id, false) / _time_of(a)
		if id == &"mending_post" and tier == "normal":
			rate = 0.0
		if rate > best_rate:
			best = id
			best_rate = rate
	if best == &"" or (saving > best_rate * 1.4 and float(Classes.ALL[cls].resource.regen) < 3.0):
		_do_basic(basic)
	else:
		_do_ability(best)


func _cost(a: Dictionary) -> float:
	return float(a.cost) * (1.0 - clampf(S.value(&"cost_reduction"), 0.0, 0.5))


func _time_of(a: Dictionary) -> float:
	var speed := S.mult(&"attack_speed") if Abilities.school(a, c.weapon_type()) != &"spell_damage" else S.mult(&"cast_speed")
	var base: float = ACTION[String(a.kind)] + float(a.cast_time)
	if a.kind == "melee_arc":
		base += 0.22 * (int(a.hits) - 1)
	if a.kind in ["melee_arc", "dash_strike"]:
		base += 0.3 * int(a.get("repeat", 0))
	return base / speed + (float(a.duration) if a.kind == "beam" else 0.0)


## Damage of one power-1.0 hit before conditions.
func _hit(type: StringName, school: StringName) -> float:
	return S.value(&"weapon_damage") * S.mult(&"damage") * S.mult(school) * S.mult(StringName(String(type) + "_damage")) * _defence(type)


func _defence(type: StringName) -> float:
	if type != &"physical":
		return 1.0
	return 1.0 - Combatant.armor_reduction(float(foe.armor) * (1.0 - 0.4 * _p(&"sunder")), c.level)


func _crit() -> Vector2:
	var chance := clampf(S.value(&"crit_chance") + 0.1 * _p(&"mark"), 0.0, 1.0)
	return Vector2(chance, 1.0 + chance * (S.value(&"crit_damage") - 1.0))


func _conditions() -> float:
	var m := 1.0 + 0.2 * _p(&"shock")
	var left := 1.0 - dealt / (float(foe.health) * foes)
	m *= 1.0 + (flag(&"execute") if left < 0.3 else 0.0)
	m *= 1.0 + flag(&"stagger_damage") * _helpless()
	m *= 1.0 + flag(&"backstab") * (0.55 if cls == &"duskblade" else 0.2)
	m *= 1.0 + flag(&"low_health_damage") * (0.45 if flag(&"blood_price") > 0.0 else 0.2)
	m *= 1.0 + flag(&"distance_damage") * (0.65 if _ranged else 0.05)
	m *= 1.0 + flag(&"resource_damage") * clampf(resource / S.value(&"max_resource"), 0.0, 1.0)
	var kinds := 0.0
	for id: StringName in status:
		kinds += _p(id)
	return m * (1.0 + flag(&"status_damage") * minf(4.0, kinds))


func _helpless() -> float:
	return 1.0 if t < helpless_until else maxf(_p(&"stun"), _p(&"freeze"))


func _p(id: StringName) -> float:
	return status[id].p if status.has(id) and status[id].until > t else 0.0


func _targets(a: Dictionary) -> float:
	if foes == 1:
		return 1.0
	var n := float(foes)
	match String(a.kind):
		"melee_arc": return 1.0 + (n - 1.0) * clampf(float(a.angle) / 240.0, 0.2, 0.9)
		"nova", "leap": return n * clampf(float(a.radius) / 5.0, 0.5, 0.9)
		"ground_aoe", "trap": return n * clampf(float(a.radius) / 5.0, 0.45, 0.9)
		"chain": return minf(n, 1.0 + float(a.chains)) * 0.95
		"dash_strike": return 1.0 + (n - 1.0) * 0.4
		"projectile": return minf(n, 1.0 + (n - 1.0) * (0.7 if float(a.get("explode_radius", 0)) >= 2.0 else clampf(0.25 * int(a.get("pierce", 0)) + 0.15 * (int(a.count) - 1), 0.0, 0.6)))
	return 1.0


func _hits(a: Dictionary) -> float:
	var n := 1.0
	match String(a.kind):
		"melee_arc": n = int(a.hits)
		"projectile": n = 1.0 + (int(a.count) - 1) * (clampf(20.0 / maxf(1.0, float(a.spread)), 0.0, 1.0) if foes == 1 else clampf(45.0 / maxf(1.0, float(a.spread)), 0.0, 1.0))
		"ground_aoe": n = 1.0 if float(a.duration) <= 0.0 else float(a.duration) / float(a.tick) * GROUND_STAY[tier]
		"beam": n = float(a.duration) / float(a.tick) * 0.9
		"trap": n = 0.9
	var accuracy := 0.9 if a.kind in ["ground_aoe", "leap"] and float(a.get("duration", 0.0)) <= 0.0 else 1.0
	return n * (1.0 + int(a.get("repeat", 0))) * accuracy


func _ability_damage(a: Dictionary, id: StringName, commit: bool) -> float:
	if float(a.power) <= 0.0:
		return 0.0
	var type := StringName(a.damage_type)
	var school := Abilities.school(a, c.weapon_type())
	var crit := _crit()
	var hits := _hits(a)
	var m := _conditions()
	if a.has("bonus_vs"):
		var w := StringName(a.bonus_vs.status)
		m *= 1.0 + float(a.bonus_vs.more) * (_helpless() if w == &"stun" else _p(w)) * (1.0 if hits <= 1.0 or StringName(a.get("consume_status", "")) == &"" else 0.75)
	var one := _hit(type, school) * float(a.power) * crit.y * m
	var total := one * hits * (1.0 + 0.5 * flag(&"ability_echo"))
	if a.has("leave_ground"):
		total += _hit(type, school) * crit.y * m * float(a.leave_ground.power) * float(a.leave_ground.duration) * GROUND_STAY[tier] * 0.8 * (1 + (int(a.get("repeat", 0)) if a.kind == "dash_strike" else 0))
	total *= 1.0 + flag(&"shock_chain") * _p(&"shock") * (1.0 if foes > 1 else 0.5)
	if commit:
		total += _consume_pending(one)
		total *= _targets(a)
		_after_hit(one, hits, crit.x, float(a.get("poise", 0)) * hits, type)
		if a.has("status"):
			_apply(a.status, one, hits)
		if StringName(a.get("consume_status", "")) != &"":
			status.erase(StringName(a.consume_status))
		healed += hits * _targets(a) * float(a.get("heal_on_hit", 0.0)) * S.mult(&"heal_power")
		resource += _cost(a) * float(a.get("refund_on_crit", 0.0)) * (1.0 - pow(1.0 - crit.x, hits))
		_deal(total, String(id))
	else:
		total *= _targets(a)
	return total


func _do_ability(id: StringName) -> void:
	var a := c.ability(id)
	var slots: Array = ready[id]
	var i := slots.find(slots.min())
	slots[i] = maxf(t, slots.max()) + float(a.cooldown) / S.mult(&"cooldown_rate")
	var cost := _cost(a)
	if cost > resource:
		self_cost += (cost - resource) / 10.0 * flag(&"blood_price")
	var paid := minf(cost, resource)
	resource -= paid
	healed += paid / 10.0 * flag(&"spend_heal")
	if cost > 0.0:
		pending.spend = 1.0
		for k: Dictionary in companions:
			_deal(flag(&"companion_strike") * _companion_hit(&"physical"), "companion_strike")
	var took := _time_of(a)
	match String(a.kind):
		"buff": _buff({"id": id, "until": t + float(a.duration), "mods": a.mods, "flags": a.flags}, 1.0)
		"heal":
			healed += float(a.amount) * S.mult(&"heal_power") * 0.9
			if a.has("leave_ground"):
				_deal(_hit(a.damage_type, &"spell_damage") * _crit().y * _conditions() * a.leave_ground.power * a.leave_ground.duration * GROUND_STAY[tier] * 0.8 * (PACK * 0.8 if foes > 1 else 1.0), String(id))
		"blink":
			if a.has("leave_ground"):
				_deal(_hit(a.damage_type, &"melee_damage" if not _ranged else &"spell_damage") * _crit().y * _conditions() * a.leave_ground.power * a.leave_ground.duration * GROUND_STAY[tier] * 0.8, String(id))
		"summon":
			for n in int(a.count):
				companions.append({"unit": StringName(a.unit), "until": t + float(a.duration) * S.mult(&"summon_duration")})
		_: _ability_damage(a, id, true)
	if a.has("self_buff"):
		_buff({"id": id, "until": t + float(a.self_buff.duration), "mods": a.self_buff.mods, "flags": {}}, 1.0)
	_advance(took)


func _buff(b: Dictionary, sign_: float) -> void:
	if sign_ > 0.0:
		for old: Dictionary in buffs.duplicate():
			if old.id == b.id:
				_buff(old, -1.0)
				buffs.erase(old)
		buffs.append(b)
	for m: Dictionary in b.mods:
		S.add_mod(m, sign_)
	for f: Variant in b.flags:
		flags[StringName(f)] = flag(StringName(f)) + sign_ * float(b.flags[f])


## One basic swing. Melee heavies: every fourth swing is a heavy at 2.0 power and 1.8 x the time.
func _basic_value() -> Dictionary:
	var type := &"physical"
	var school := &"melee_damage"
	if c.weapon_type() == &"bow":
		school = &"ranged_damage"
	elif c.weapon_type() == &"staff":
		school = &"spell_damage"
		type = Flags.ELEMENT[cls]
	var speed := float(Items.BASES[c.equipment[&"main_hand"].base].speed) * S.mult(&"attack_speed")
	var crit := _crit()
	if tier in ["elite", "boss"] and flag(&"kill_frenzy") > 0.0:
		speed *= 1.0 + flag(&"kill_frenzy") * minf(5.0, crit.x * speed * 6.0)
	var one := _hit(type, school) * crit.y * _conditions()
	var element := _hit(Flags.ELEMENT[cls], school) * crit.y
	var damage := one * 1.25 + element * flag(&"light_projectile") * 0.75 + one * flag(&"heavy_shockwave") * 0.25
	damage *= 1.0 + flag(&"shock_chain") * _p(&"shock") * (1.0 if foes > 1 else 0.5)
	var wide := 1.0
	if foes > 1:
		wide = {&"greatsword": 1.6, &"greataxe": 1.6, &"mace": 1.35, &"sword": 1.35, &"dagger": 1.15}.get(c.weapon_type(), 1.0) + flag(&"light_projectile") * 0.5
	return {"damage": damage * wide, "time": 1.2 / speed, "one": one, "crit": crit.x, "type": type}


func _do_basic(b: Dictionary) -> void:
	var extra: float = b.one * flag(&"spend_empower") * pending.spend + _consume_pending(b.one)
	pending.spend = 0.0
	_deal(b.damage + extra, "basic")
	_after_hit(b.one, 1.0, b.crit, 10.0 if c.weapon_type() != &"greatsword" else 18.0, b.type)
	resource += float(Classes.ALL[cls].resource.on_hit) * S.mult(&"resource_gain")
	for id: StringName in [&"basic_burn", &"basic_chill", &"basic_shock", &"basic_poison"]:
		if flag(id) > 0.0:
			var s := StringName(String(id).trim_prefix("basic_"))
			_apply({"id": s, "chance": flag(id), "duration": 6.0 if s == &"poison" else 4.0, "potency": {&"burn": 0.15, &"poison": 0.08}.get(s, 0.0)}, b.one, 1.0)
	_cool(flag(&"basic_cooldown"))
	_advance(b.time)


func _consume_pending(one: float) -> float:
	var crit := _crit()
	var e: float = pending.evade * (flag(&"evade_crit") + (S.value(&"crit_damage") / crit.y - 1.0)) if flag(&"evade_crit") > 0.0 else 0.0
	var g: float = pending.guard * flag(&"guard_counter")
	pending.evade = 0.0
	pending.guard = 0.0
	return one * (e + g)


func _after_hit(one: float, hits: float, crit: float, poise_damage: float, _type: StringName) -> void:
	if flag(&"crit_bleed") > 0.0:
		_apply({"id": &"bleed", "chance": crit, "duration": 5.0, "potency": flag(&"crit_bleed")}, _hit(&"physical", &"ranged_damage" if c.weapon_type() == &"bow" else &"melee_damage"), hits)
	healed += (S.value(&"life_on_hit") * hits) / _max_health()
	poise += poise_damage * S.mult(&"poise_damage") * 0.75
	if poise >= float(foe.poise) and t >= helpless_until:
		poise = 0.0
		helpless_until = t + HELPLESS[tier]


func _apply(s: Dictionary, hit: float, hits: float) -> void:
	var id := StringName(s.id)
	if tier == "boss" and id in [&"stun", &"freeze"]:
		return
	var chance := clampf(float(s.chance) * S.mult(&"status_chance"), 0.0, 1.0)
	var entry: Dictionary = status.get(id, {"p": 0.0, "until": 0.0, "potency": 0.0})
	if entry.until <= t:
		entry.p = 0.0
		entry.potency = 0.0
	var most: int = Combatant.MAX_STACKS.get(id, 1)
	entry.p = minf(most, entry.p + chance * hits) if most > 1 else 1.0 - (1.0 - minf(1.0, entry.p)) * pow(1.0 - chance, hits)
	entry.until = maxf(entry.until, t + float(s.duration) * S.mult(&"status_duration"))
	entry.potency = maxf(entry.potency, hit * float(s.get("potency", 0.0)) * S.mult(&"status_power"))
	if id == &"chill" and entry.p >= 5.0:
		entry.p = 0.0
		if tier != "boss":
			_freeze()
	status[id] = entry
	if id == &"freeze":
		_freeze()


func _freeze() -> void:
	if flag(&"freeze_shatter") > 0.0:
		_deal(flag(&"freeze_shatter") * _hit(&"frost", &"spell_damage") * _crit().y * (PACK * 0.8 if foes > 1 else 1.0), "shatter")
		helpless_until = maxf(helpless_until, t + 0.4)
	else:
		helpless_until = maxf(helpless_until, t + 1.6)


func _deal(amount: float, source: String) -> void:
	dealt += amount
	healed += amount * S.value(&"life_steal") / _max_health()
	report[source] = report.get(source, 0.0) + amount


func _max_health() -> float:
	return S.value(&"max_health")


func _cool(seconds: float) -> void:
	if seconds > 0.0:
		for id: StringName in ready:
			for i in ready[id].size():
				ready[id][i] -= seconds


# --- time passing ---

func _companion_hit(type: StringName) -> float:
	return _hit(type, &"ranged_damage" if c.weapon_type() == &"bow" else &"spell_damage") * S.mult(&"summon_damage") * _conditions()


func _advance(dt: float) -> void:
	var r: Dictionary = Classes.ALL[cls].resource
	var steps := maxi(1, ceili(dt / 0.5))
	var d := dt / steps
	for s in steps:
		t += d
		var moving := 1.0 + flag(&"moving_regen") * 0.7
		resource += float(r.regen) * S.mult(&"resource_regen") * moving * d
		# Damage over time
		for id: StringName in [&"burn", &"poison", &"bleed"]:
			if status.has(id) and status[id].until > t:
				var dot: float = status[id].p * status[id].potency * d
				_deal(dot * (PACK * 0.6 if foes > 1 else 1.0), "dot_" + String(id))
		# What the enemy does to us, as rates
		var hits_in: float = d / ATTACK_EVERY[tier]
		var blocked: float = hits_in * _style.block
		var parried: float = hits_in * (_style.parry * (1.0 + 3.0 * flag(&"parry_window")))
		var dodged: float = hits_in * _style.dodge
		var hurt: float = maxf(0.0, hits_in - blocked - parried - dodged)
		resource += (blocked * float(r.on_block) + parried * float(r.on_block) * 2.0 + dodged * float(r.on_dodge) * 0.6 + hurt * float(r.on_hurt)) * S.mult(&"resource_gain")
		pending.evade = minf(1.0, pending.evade + dodged * 0.6)
		pending.guard = minf(1.0, pending.guard + blocked + parried)
		_cool(flag(&"evade_cooldown") * dodged * 0.6)
		var school := &"spell_damage" if c.weapon_type() == &"staff" else (&"ranged_damage" if c.weapon_type() == &"bow" else &"melee_damage")
		var element := _hit(Flags.ELEMENT[cls], school) * _crit().y
		var crowd := PACK * 0.75 if foes > 1 else 1.0
		_deal(flag(&"block_reflect") * (blocked + parried) * element * (0.9 if not _ranged else 0.2), "block_reflect")
		_deal(flag(&"parry_burst") * parried * element * crowd, "parry_burst")
		_deal(flag(&"hurt_nova") * minf(hurt, d / 0.8) * element * (crowd if not _ranged else 0.4), "hurt_nova")
		resource = clampf(resource, 0.0, S.value(&"max_resource"))
		# Companions
		for k: Dictionary in companions.duplicate():
			var row: Dictionary = Enemies.ALL[k.unit]
			for a: Dictionary in row.attacks:
				var every := maxf(float(a.cooldown), float(a.windup) + float(a.active) + float(a.recover))
				if a.kind == "heal":
					healed += float(a.amount) * S.mult(&"heal_power") * d / every * 0.7
				else:
					var out := float(a.power) * _companion_hit(a.damage_type) * _crit().y * d / every * 0.85 * (1.6 if foes > 1 else 1.0)
					_deal(out, "companion")
					healed += d / every * 0.85 * flag(&"companion_heal")
			if k.until <= t:
				companions.erase(k)
				_deal(flag(&"companion_burst") * _companion_hit(Flags.ELEMENT[cls]) * 0.8 * crowd, "companion_burst")
		for b: Dictionary in buffs.duplicate():
			if b.until <= t:
				buffs.erase(b)
				_buff(b, -1.0)


# --- defence ---

## Damage of one average enemy hit as a share of maximum health, before any avoidance.
func _hit_taken() -> float:
	var armor := Combatant.armor_reduction(S.value(&"armor"), enemy_level)
	var raw: float = float(foe.damage) * AVERAGE_POWER[tier]
	var resist := (S.value(&"fire_resist") + S.value(&"frost_resist") + S.value(&"storm_resist") + S.value(&"poison_resist")) / 4.0
	return raw * (0.7 * (1.0 - armor) * (1.0 - S.value(&"physical_resist")) + 0.3 * (1.0 - resist)) / _max_health()


func _hits_to_die() -> float:
	return 1.0 / _hit_taken()


## With the avoidance of the class style and the healing done in the fight; flasks only against elites and bosses.
func _time_to_die(kill: float) -> float:
	var rate: float = _hit_taken() / ATTACK_EVERY[tier]
	var through: float = maxf(0.05, 1.0 - _style.block - _style.parry - _style.dodge) + _style.block * (1.0 - clampf(S.value(&"block_power"), 0.0, 0.9))
	through *= 1.0 - 0.7 * minf(0.8, flag(&"resource_shield"))
	var out := rate * through
	# Healing in the model runs at full uptime, so it is thinned by the same uptime as damage.
	var mend := healed / maxf(1.0, t) * float(UPTIME[tier][int(_ranged)]) * 0.8 + S.value(&"health_regen") / _max_health()
	var body := 1.0 - minf(0.5, self_cost) + flag(&"cheat_death") + flag(&"overheal_ward") * 0.6
	if tier in ["elite", "boss"]:
		body += FLASKS * FLASK_HEAL * S.mult(&"flask_power") * (0.5 if tier == "elite" else 1.0)
	return minf(999.0, body / maxf(0.0005, out - mend * 0.85))


# --- tables ---

## A plain average enemy of each tier, taken from the tables (variants and resistances averaged out).
static func average_foe(p_tier: String, level: int) -> Dictionary:
	var want := "normal" if p_tier == "pack" else p_tier
	var sum := {"health": 0.0, "damage": 0.0, "armor": 0.0, "poise": 0.0, "xp": 0.0}
	var n := 0
	for id: StringName in Enemies.ALL:
		var e: Dictionary = Enemies.ALL[id]
		if e.tier != want or e.get("companion", false) or (want != "boss" and int(e.spawn_weight) == 0):
			continue
		n += 1
		for k: String in sum:
			sum[k] += float(e[k])
	for k: String in sum:
		sum[k] /= n
	return Enemies.scaled(sum, level)


static func fight(p_cls: StringName, p_path: int, level: int, p_tier: String) -> Dictionary:
	var sim: RefCounted = (load("res://tests/balance_sim.gd") as GDScript).new()
	return sim.run(build(p_cls, p_path, level), p_path, p_tier, average_foe(p_tier, level))


static func median(values: Array) -> float:
	var v := values.duplicate()
	v.sort()
	return v[v.size() / 2]


# --- experience ---

## What an unhurried hour holds besides quests. Kills include those made on the way to quest goals.
const HOUR := {"normals": 62.0, "elites": 4.0, "events": 1.6, "event_share": 0.05, "discoveries": 5.0, "discovery_share": 0.018, "dungeons": 0.22, "bounties": 0.5, "bounty_share": 0.12}
const QUEST_MINUTES := {"main": 42.0, "side": 21.0}


## Plays the level curve in five-minute steps. Quests are done as soon as they can be taken, one at a time.
static func progression(xp_gain := 1.0) -> Dictionary:
	var Quests: GDScript = load("res://data/quests.gd")
	var Biomes: GDScript = load("res://data/biomes.gd")
	var level := 1
	var xp := 0.0
	var hours := 0.0
	var at := {1: 0.0}
	var from := {"kills": 0.0, "quests": 0.0, "bounties": 0.0, "exploration": 0.0, "events": 0.0}
	var done := {}
	var current := &""
	var left := 0.0
	var normal := {}
	while level < CharacterData.MAX_LEVEL and hours < 200.0:
		if current == &"":
			for id: StringName in Quests.ALL:
				var q: Dictionary = Quests.ALL[id]
				if q.kind != "bounty" and not done.has(id) and level >= int(q.level) - (1 if q.kind == "main" else 0) and q.requires.all(func(r: StringName) -> bool: return done.has(r)):
					current = id
					left = QUEST_MINUTES[q.kind] / 60.0
					break
		var step := 1.0 / 12.0
		hours += step
		var need := float(CharacterData.xp_to_next(level))
		if not normal.has(level):
			normal[level] = [average_foe("normal", level).xp, average_foe("elite", level).xp, average_foe("boss", level).xp]
		var gains := {
			"kills": step * (HOUR.normals * normal[level][0] + HOUR.elites * normal[level][1] + HOUR.dungeons * normal[level][2] * 0.5),
			"exploration": step * need * (HOUR.discoveries * HOUR.discovery_share + HOUR.dungeons * float(Biomes.DISCOVERY_XP[&"dungeon_clear"])),
			"events": step * need * HOUR.events * HOUR.event_share, "bounties": step * need * HOUR.bounties * HOUR.bounty_share, "quests": 0.0}
		if current != &"":
			left -= step
			if left <= 0.0:
				gains.quests = float(Quests.ALL[current].rewards.xp)
				done[current] = true
				current = &""
		for k: String in gains:
			from[k] += gains[k] * xp_gain
			xp += gains[k] * xp_gain
		while level < CharacterData.MAX_LEVEL and xp >= CharacterData.xp_to_next(level):
			xp -= CharacterData.xp_to_next(level)
			level += 1
			at[level] = hours
	return {"hours": hours, "at": at, "from": from, "quests_done": done.size()}
