class_name CombatDirector
extends Node3D
## Shared combat services: registry of actors, group attack tokens, projectiles, zones, telegraphs, effects, distance LOD.
## Created on first use under the Game autoload, so any scene can fight without setup.

const MELEE_TOKENS := 2.0 ## simultaneous melee attackers allowed per target
const RANGED_TOKENS := 1.5
const TOKEN_GAP := 0.4 ## seconds between two grants against the same target
const MAX_PROJECTILES := 96
const NEAR := 38.0 ## full simulation
const FAR := 75.0 ## cheap simulation up to here, asleep beyond

static var _instance: CombatDirector

var actors: Array[Actor] = []
var enemies: Array[Enemy] = []
var fx: Fx
var scratch: Array[Combatant] = []
var projectiles: Array[Projectile] = []
var zones: Array[Zone] = []
var _free_projectiles: Array[Projectile] = []
var _telegraphs: Array[Telegraph] = []
var _grants: Dictionary[int, Dictionary] = {} ## enemy instance id -> {target, cost, ranged, until}
var _waiting: Dictionary[int, Vector3] = {} ## enemy instance id -> (since, last asked, target hash)
var _last_grant: Dictionary[int, float] = {} ## target id -> time
var _bolt_mats: Dictionary[StringName, Material] = {}
var _bolt_mesh: Mesh
var _arrow_mesh: Mesh
var _lod_cursor := 0
var now := 0.0


static func instance() -> CombatDirector:
	if not is_instance_valid(_instance):
		_instance = CombatDirector.new()
		_instance.name = "CombatDirector"
		Game.add_child(_instance)
		Game.state_changed.connect(func(_s: Game.State) -> void:
			if is_instance_valid(_instance):
				_instance.clear())
	return _instance


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_physics_priority = 10
	fx = Fx.new()
	add_child(fx)
	_bolt_mesh = _make_bolt(false)
	_arrow_mesh = _make_bolt(true)


## Removes every projectile, zone and marker. Called when the game state changes; call it on teleports between worlds.
func clear() -> void:
	for p in projectiles:
		p.node.visible = false
		p.active = false
		_free_projectiles.append(p)
	projectiles.clear()
	for z in zones:
		z._end()
	zones.clear()
	for t in _telegraphs:
		t.active = false
		t.visible = false
	_grants.clear()
	_waiting.clear()


func _physics_process(delta: float) -> void:
	now += delta
	var i := projectiles.size() - 1
	while i >= 0:
		var p := projectiles[i]
		if not p.step(delta, self):
			p.node.visible = false
			p.active = false
			p.cast = null
			p.target = null
			_free_projectiles.append(p)
			projectiles.remove_at(i)
		else:
			p.node.global_position = p.pos
			if p.vel.length_squared() > 0.01 and absf(p.vel.normalized().y) < 0.99:
				p.node.look_at(p.pos + p.vel)
		i -= 1
	i = zones.size() - 1
	while i >= 0:
		if not zones[i].step(delta, self):
			zones.remove_at(i)
		i -= 1
	_update_lod()


func _process(delta: float) -> void:
	for t in _telegraphs:
		if t.active:
			t.tick(delta)


# --- registry ---

func register(a: Actor) -> void:
	if a not in actors:
		actors.append(a)
		if a is Enemy:
			enemies.append(a)


func unregister(a: Actor) -> void:
	actors.erase(a)
	if a is Enemy:
		enemies.erase(a)
	release_token(a)


func nearest_hostile(by: Combatant, at: Vector3, within: float, skip: Array[Combatant] = []) -> Combatant:
	var best: Combatant
	var best_d := within * within
	for a in actors:
		var c := a.combatant
		if c.dead or c.team == by.team or c in skip or a.untargetable:
			continue
		var d := (a.global_position + Vector3.UP * a.height * 0.5).distance_squared_to(at) - a.radius * a.radius
		if d < best_d:
			best_d = d
			best = c
	return best


func _update_lod() -> void:
	if enemies.is_empty():
		return
	var eye: Node3D = Game.player if is_instance_valid(Game.player) else null
	for k in mini(4, enemies.size()):
		_lod_cursor = (_lod_cursor + 1) % enemies.size()
		var e := enemies[_lod_cursor]
		var d := e.global_position.distance_to(eye.global_position) if eye and eye.is_inside_tree() else 0.0
		e.set_lod(0 if d < NEAR else (1 if d < FAR else 2))


# --- attack tokens ---

## Ask to attack `target`. Grants go to whoever has waited longest, spaced by TOKEN_GAP.
func request_token(e: Node3D, target: Combatant, cost := 1.0, ranged := false, hold := 4.0) -> bool:
	var id := e.get_instance_id()
	var tid := target.get_instance_id()
	if _grants.has(id):
		return true
	var w: Vector3 = _waiting.get(id, Vector3(now, now, 0))
	if now - w.y > 0.6:
		w.x = now # stopped asking for a while: back of the queue
	w.y = now
	w.z = float(tid % 100003)
	_waiting[id] = w
	if now - float(_last_grant.get(tid, -9.0)) < TOKEN_GAP:
		return false
	var used := 0.0
	for g: int in _grants.keys():
		var grant := _grants[g]
		if grant.until < now or not is_instance_id_valid(g):
			_grants.erase(g)
		elif grant.target == tid and grant.ranged == ranged:
			used += grant.cost
	if used + cost > (RANGED_TOKENS if ranged else MELEE_TOKENS) + 0.01 and used > 0.0:
		return false
	for o: int in _waiting.keys():
		var other := _waiting[o]
		if now - other.y > 0.6:
			_waiting.erase(o)
		elif o != id and other.z == w.z and other.x < w.x - 0.01:
			return false
	_waiting.erase(id)
	_grants[id] = {"target": tid, "cost": cost, "ranged": ranged, "until": now + hold}
	_last_grant[tid] = now
	return true


func release_token(e: Node3D) -> void:
	_grants.erase(e.get_instance_id())
	_waiting.erase(e.get_instance_id())


func tokens_on(target: Combatant) -> int:
	var n := 0
	for g: Dictionary in _grants.values():
		n += int(g.target == target.get_instance_id() and g.until >= now)
	return n


# --- projectiles ---

func fire(cast: Cast, from: Vector3, velocity: Vector3, opts := {}) -> Projectile:
	if projectiles.size() >= MAX_PROJECTILES:
		return null
	var p: Projectile = _free_projectiles.pop_back() if not _free_projectiles.is_empty() else Projectile.new()
	if p.node == null:
		p.node = MeshInstance3D.new()
		p.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p.node)
	var s := cast.spec
	p.cast = cast
	p.pos = from
	p.vel = velocity
	p.gravity = float(s.get("gravity", 0.0))
	p.radius = float(s.get("width", 0.45)) * 0.5
	p.life = float(s.get("life", clampf(float(s.get("range", 45.0)) / maxf(1.0, velocity.length()), 0.2, 6.0)))
	p.pierce = int(s.get("pierce", 0))
	p.bounces = int(s.get("chains", 0))
	var h: Variant = s.get("homing", 0.0)
	p.homing = (4.0 if h else 0.0) if h is bool else float(h)
	p.explode = float(s.get("explode_radius", 0.0)) * cast.area
	p.scale_power = float(opts.get("scale", 1.0))
	p.target = opts.get("target")
	p.hits.clear()
	p.active = true
	var type := StringName(s.get("damage_type", &"physical"))
	var arrow: bool = s.get("arrow", type == &"physical" and cast.school == &"ranged")
	p.node.mesh = _arrow_mesh if arrow else _bolt_mesh
	p.node.material_override = _bolt_material(type)
	p.node.scale = Vector3.ONE * (1.0 if arrow else 0.5 + p.radius * 2.2)
	p.node.visible = true
	p.node.global_position = from
	projectiles.append(p)
	return p


func _bolt_material(type: StringName) -> Material:
	if not _bolt_mats.has(type):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Fx.color_of(type).lerp(Color.WHITE, 0.25)
		_bolt_mats[type] = m
	return _bolt_mats[type]


static func _make_bolt(arrow: bool) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.035 if arrow else 0.2
	var pts: Array[Vector3] = [Vector3(0, 0, -0.45 if arrow else -0.28)]
	for i in 6:
		pts.append(Vector3(cos(TAU * i / 6), sin(TAU * i / 6), 0) * r)
	pts.append(Vector3(0, 0, 0.75 if arrow else 1.5))
	for i in 6:
		var a := pts[1 + i]
		var b := pts[1 + (i + 1) % 6]
		for v: Vector3 in [pts[0], b, a, pts[7], a, b]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


# --- areas ---

## Damages every hostile body in a sphere. `direct` is always included.
func blast(cast: Cast, at: Vector3, radius: float, scale := 1.0, direct: Combatant = null, opts := {}) -> int:
	var found: Array[Combatant] = []
	HitQuery.sphere(cast.by, at + Vector3.UP * 0.5, radius, found)
	if direct and direct not in found and not direct.dead:
		found.append(direct)
	var n := 0
	for c in found:
		var b := c.body()
		var flat := b.global_position - at
		if c != direct and Vector2(flat.x, flat.z).length() - HitQuery.radius_of(b) > radius:
			continue
		if c != direct and not HitQuery.clear(cast.by, at + Vector3.UP * 0.8, HitQuery.center_of(b)):
			continue
		var o := {"no_parry": true}
		o.merge(opts, true)
		cast.hit(c, at, scale, o)
		n += 1
	return n


func zone(kind: Zone.Kind, cast: Cast, at: Vector3, radius: float, delay: float, duration: float, tick: float, scale: float, warn := true) -> Zone:
	var z := Zone.new()
	z.kind = kind
	z.cast = cast
	z.pos = at
	z.radius = radius
	z.delay = delay
	z.duration = duration
	z.tick = maxf(0.1, tick)
	z.scale_power = scale
	zones.append(z)
	if warn:
		var hostile := cast.by.team != 0
		var c := Fx.color_of(&"danger") if hostile else Fx.color_of(StringName(cast.spec.get("damage_type", &"physical")))
		if not hostile:
			c.a = 0.6
		match kind:
			Zone.Kind.BLAST:
				if delay > 0.05:
					telegraph("circle", at, Vector3.FORWARD, radius, 0.0, delay, c)
			Zone.Kind.FIELD:
				c.a *= 0.7
				z.marker = telegraph("circle", at, Vector3.FORWARD, radius, 0.0, delay + duration, c)
			Zone.Kind.WAVE:
				z.marker = telegraph("circle", at, Vector3.FORWARD, radius, 0.0, delay + duration, c)
	return z


func leave_ground(cast: Cast, at: Vector3) -> void:
	var g: Variant = cast.spec.get("leave_ground")
	if not (g is Dictionary) or float(g.get("duration", 0.0)) <= 0.0 or not cast.alive():
		return
	var y := HitQuery.ground(cast.actor, at)
	var p := Vector3(at.x, y if not is_nan(y) else at.y, at.z)
	# Power in the table is per second. The zone has its own spec so it cannot leave more ground behind.
	var tick := float(g.get("tick", 0.5))
	var spec := {"id": cast.spec.get("id", &""), "kind": "ground_aoe", "scaling": cast.school, "power": float(g.get("power", 0.2)) * tick,
		"damage_type": g.get("damage_type", cast.spec.get("damage_type", &"physical")), "poise": 2.0}
	if g.has("status"):
		spec["status"] = g.status
	elif cast.spec.has("status"):
		spec["status"] = cast.spec.status
	var c := Cast.make(cast.actor, spec)
	c.power = cast.power
	c.from_flag = cast.from_flag
	zone(Zone.Kind.FIELD, c, p, float(g.get("radius", 2.0)) * cast.area, 0.0, float(g.duration), tick, 1.0)


func telegraph(shape: String, at: Vector3, dir: Vector3, size: float, extra: float, seconds: float, color: Color) -> Telegraph:
	var t: Telegraph
	for x in _telegraphs:
		if not x.active:
			t = x
			break
	if t == null:
		t = Telegraph.new()
		add_child(t)
		_telegraphs.append(t)
	t.show_shape(shape, at, dir, size, extra, seconds, color)
	return t
