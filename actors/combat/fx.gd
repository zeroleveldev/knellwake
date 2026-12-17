class_name Fx
extends Node3D
## Combat effects. Vfx (the effects area) is asked first; when it has no effect for an id, a pooled low-cost shape is shown,
## so hits, novas and beams always read on screen.

const POOL := 48
const COLORS: Dictionary[StringName, Color] = {
	&"physical": Color("e8dcc0"), &"fire": Color("ff8a2e"), &"frost": Color("8fd8ff"), &"storm": Color("b9a3ff"),
	&"poison": Color("9bd14a"), &"radiant": Color("ffe9a0"), &"hollow": Color("4fd6b0"), &"blood": Color("a32020"),
	&"danger": Color("ff4a22"), &"unblockable": Color("ff2a5a"), &"heal": Color("7be08a"),
}
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
uniform vec4 tint : source_color = vec4(1.0);
uniform float life = 0.0;
uniform float soft = 0.0;
void fragment() {
	float a = 1.0 - life;
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = tint.rgb * (1.0 + a * 0.6);
	ALPHA = tint.a * a * a * COLOR.a * mix(1.0, pow(facing, 1.5), soft);
}
"""

const SLASH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
uniform vec4 tint : source_color = vec4(1.0);
uniform float head = 0.0;
uniform float fade = 1.0;
uniform float a0 = 1.0;
uniform float a1 = -1.0;
uniform float inner = 0.5;
void vertex() {
	float a = mix(a0, a1, UV.x);
	VERTEX = vec3(-sin(a), 0.0, -cos(a)) * mix(inner, 1.0, UV.y);
}
void fragment() {
	float behind = head - UV.x;
	float trail = behind < 0.0 ? 0.0 : pow(clamp(1.0 - behind / 0.75, 0.0, 1.0), 1.6);
	float blade = smoothstep(0.0, 0.85, UV.y) * (1.0 - smoothstep(0.93, 1.0, UV.y) * 0.6);
	float edge = smoothstep(0.80, 0.92, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
	ALBEDO = mix(tint.rgb, vec3(1.0), edge * 0.6);
	ALPHA = (blade * blade * 0.5 + edge * 0.7) * trail * fade * tint.a;
}
"""

class Slash:
	var node: MeshInstance3D
	var mat: ShaderMaterial
	var t := 0.0
	var dur := 0.0

class Piece:
	var node: MeshInstance3D
	var mat: ShaderMaterial
	var t := 0.0
	var life := 0.0
	var from := Vector3.ONE
	var to := Vector3.ONE

static var _meshes: Dictionary[StringName, Mesh] = {}
static var _shader: Shader
var _pool: Array[Piece] = []
var _next := 0
var _slashes: Array[Slash] = []
var _next_slash := 0


static func color_of(type: StringName) -> Color:
	return COLORS.get(type, Color.WHITE)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shader = Shader.new()
	_shader.code = SHADER
	if _meshes.is_empty():
		_meshes[&"ring"] = _ring(0.80, 1.0, 40, TAU)
		_meshes[&"disc"] = _ring(0.0, 1.0, 32, TAU)
		_meshes[&"ball"] = _ball()
		_meshes[&"beam"] = _tube()
		_meshes[&"spark"] = _spark()
	for i in POOL:
		var p := Piece.new()
		p.node = MeshInstance3D.new()
		p.mat = ShaderMaterial.new()
		p.mat.shader = _shader
		p.node.material_override = p.mat
		p.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.node.visible = false
		add_child(p.node)
		_pool.append(p)
	var sh := Shader.new()
	sh.code = SLASH_SHADER
	var strip := _strip()
	for i in 14:
		var s := Slash.new()
		s.mat = ShaderMaterial.new()
		s.mat.shader = sh
		s.node = MeshInstance3D.new()
		s.node.mesh = strip
		s.node.material_override = s.mat
		s.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.node.visible = false
		s.node.custom_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 1, 2))
		add_child(s.node)
		_slashes.append(s)


func _process(delta: float) -> void:
	for s in _slashes:
		if s.dur <= 0.0:
			continue
		s.t += delta
		var f := s.t / s.dur
		if f > 2.6:
			s.dur = 0.0
			s.node.visible = false
			continue
		s.mat.set_shader_parameter(&"head", f)
		s.mat.set_shader_parameter(&"fade", 1.0 - clampf((f - 1.0) / 1.6, 0.0, 1.0))
	for p in _pool:
		if p.life <= 0.0:
			continue
		p.t += delta
		var f := p.t / p.life
		if f >= 1.0:
			p.life = 0.0
			p.node.visible = false
			continue
		var e := 1.0 - (1.0 - f) * (1.0 - f)
		p.node.scale = p.from.lerp(p.to, e)
		p.mat.set_shader_parameter(&"life", f)


func shape(kind: StringName, at: Vector3, from: Vector3, to: Vector3, color: Color, life: float, basis_ := Basis.IDENTITY) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % POOL
	p.node.mesh = _meshes[kind]
	p.node.transform = Transform3D(basis_, at)
	p.node.scale = from
	p.node.visible = true
	p.from = from
	p.to = to
	p.t = 0.0
	p.life = life
	p.mat.set_shader_parameter(&"tint", color)
	p.mat.set_shader_parameter(&"life", 0.0)
	p.mat.set_shader_parameter(&"soft", 1.0 if kind == &"ball" or kind == &"beam" else 0.0)


## The visible blade arc of a swing. It covers exactly the area the hit query sweeps.
func slash(at: Vector3, forward: Vector3, reach: float, from: float, to: float, dur: float, tilt: float, type: StringName, weight: float) -> void:
	var s := _slashes[_next_slash]
	_next_slash = (_next_slash + 1) % _slashes.size()
	s.t = 0.0
	s.dur = dur
	var b := Basis.looking_at(forward if forward.length_squared() > 0.01 else Vector3.FORWARD)
	s.node.transform = Transform3D(b * Basis(Vector3(0, 0, 1), tilt), at)
	s.node.scale = Vector3.ONE * reach
	s.node.visible = true
	var c := color_of(type)
	c.a = clampf(0.45 + weight * 0.012, 0.5, 1.0)
	s.mat.set_shader_parameter(&"tint", c)
	s.mat.set_shader_parameter(&"a0", from)
	s.mat.set_shader_parameter(&"a1", to)
	s.mat.set_shader_parameter(&"inner", 0.42)
	s.mat.set_shader_parameter(&"head", 0.0)
	s.mat.set_shader_parameter(&"fade", 1.0)


## A hit on a body. strength: 0 chip, 1 normal, 2 heavy or critical.
func impact(type: StringName, at: Vector3, dir: Vector3, strength: float, spill := true) -> void:
	if Vfx.spawn(StringName("hit_" + String(type)), at, {"direction": dir, "strength": strength}):
		return
	var c := color_of(type)
	var s := 0.35 + 0.3 * strength
	shape(&"ball", at, Vector3.ONE * s * 0.5, Vector3.ONE * s, c, 0.14)
	var q := Basis.looking_at(dir if absf(dir.y) < 0.95 and dir.length_squared() > 0.01 else Vector3.FORWARD)
	for i in 2 + int(strength):
		shape(&"spark", at, Vector3.ONE * 0.4, Vector3(0.5, 0.5, 1.0 + strength), c, 0.2,
			q * Basis.from_euler(Vector3(randf_range(-0.9, 0.9), randf_range(-0.9, 0.9), 0.0)))
	if spill and type == &"physical":
		shape(&"spark", at, Vector3.ONE * 0.5, Vector3(1.4, 1.4, 0.9), color_of(&"blood"), 0.3, q)


func burst(id: StringName, type: StringName, at: Vector3, radius: float, life := 0.4) -> void:
	if Vfx.spawn(id, at, {"radius": radius, "type": type, "color": color_of(type)}):
		return
	var c := color_of(type)
	shape(&"ring", at + Vector3.UP * 0.15, Vector3(radius * 0.25, 1, radius * 0.25), Vector3(radius, 1, radius), c, life)
	c.a = 0.5
	shape(&"ball", at + Vector3.UP * 0.3, Vector3.ONE * radius * 0.3, Vector3(radius * 0.9, radius * 0.55, radius * 0.9), c, life * 0.8)


func line(id: StringName, type: StringName, a: Vector3, b: Vector3, width := 0.12, life := 0.22) -> void:
	if Vfx.spawn(id, a, {"to": b, "type": type, "width": width}):
		return
	var d := b - a
	var l := d.length()
	if l < 0.05:
		return
	var up := Vector3.UP if absf(d.y / l) < 0.98 else Vector3.RIGHT
	shape(&"beam", a, Vector3(width, width, l), Vector3(width * 0.3, width * 0.3, l), color_of(type), life, Basis.looking_at(d, up))


func spot(id: StringName, type: StringName, at: Vector3, size := 0.8, life := 0.35) -> void:
	if Vfx.spawn(id, at, {"type": type, "color": color_of(type)}):
		return
	shape(&"ball", at, Vector3.ONE * size * 0.4, Vector3.ONE * size, color_of(type), life)


static func _surface(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, i: PackedInt32Array) -> Mesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _ring(inner: float, outer: float, seg: int, sweep: float) -> Mesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for i in seg + 1:
		var a := sweep * i / seg
		var d := Vector3(sin(a), 0, cos(a))
		v.append_array([d * inner, d * outer])
		n.append_array([Vector3.UP, Vector3.UP])
		c.append_array([Color(1, 1, 1, 0.0 if inner > 0.0 else 0.35), Color(1, 1, 1, 1)])
		if i < seg:
			var k := i * 2
			idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	return _surface(v, n, c, idx)


static func _strip() -> Mesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in 33:
		for k in 3:
			uv.append(Vector2(i / 32.0, [0.0, 0.8, 1.0][k]))
			v.append(Vector3(i / 32.0, 0, k * 0.5))
		if i < 32:
			for k in 2:
				var q := i * 3 + k
				idx.append_array([q, q + 1, q + 3, q + 1, q + 4, q + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _ball() -> Mesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 14
	s.rings = 7
	var a := s.get_mesh_arrays()
	var c := PackedColorArray()
	c.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	c.fill(Color.WHITE)
	return _surface(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], c, a[Mesh.ARRAY_INDEX])


## Unit tube from the origin to -Z.
static func _tube() -> Mesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for i in 9:
		var a := TAU * i / 8
		var d := Vector3(cos(a), sin(a), 0)
		v.append_array([d, d + Vector3(0, 0, -1)])
		n.append_array([d, d])
		c.append_array([Color.WHITE, Color.WHITE])
		if i < 8:
			var k := i * 2
			idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	return _surface(v, n, c, idx)


## Thin diamond pointing along -Z.
static func _spark() -> Mesh:
	var v := PackedVector3Array([Vector3(0, 0, -1), Vector3(0.05, 0, -0.3), Vector3(0, 0.05, -0.3), Vector3(-0.05, 0, -0.3), Vector3(0, -0.05, -0.3), Vector3.ZERO])
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for i in 6:
		n.append(Vector3.UP)
		c.append(Color(1, 1, 1, 0.1 if i == 5 else 1.0))
	return _surface(v, n, c, PackedInt32Array([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 1, 5, 2, 1, 5, 3, 2, 5, 4, 3, 5, 1, 4]))
