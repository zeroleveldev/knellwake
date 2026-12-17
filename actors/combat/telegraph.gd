class_name Telegraph
extends MeshInstance3D
## Ground marker for an incoming attack. Pooled by CombatDirector. The fill grows from the caster outward and the rim
## flashes as it completes. The mesh is draped over the ground once, when shown.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform vec4 tint : source_color = vec4(1.0, 0.25, 0.1, 1.0);
uniform float fill = 0.0;
uniform float fade = 1.0;
void fragment() {
	float rim = smoothstep(0.90, 0.97, UV.x) + smoothstep(0.955, 0.99, UV.y);
	float body = step(UV.x, fill) * (0.16 + 0.22 * smoothstep(fill - 0.35, fill, UV.x)) + 0.07;
	float flash = smoothstep(0.9, 1.0, fill);
	ALBEDO = mix(tint.rgb, vec3(1.0), flash * 0.45 + rim * 0.15);
	ALPHA = clamp(max(body + flash * 0.2, rim * 0.75), 0.0, 1.0) * fade * tint.a;
}
"""
const RINGS := 3
static var _shader: Shader

var time := 0.0
var total := 1.0
var active := false
var follow: Node3D ## optional: cancelled when this actor dies or is staggered
var _fade := 0.0
var _mat := ShaderMaterial.new()
var _arrays := []


func _init() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_mat.shader = _shader
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = ArrayMesh.new()
	visible = false


## shape: "circle" {radius}, "cone" {radius, angle in degrees}, "line" {length, width}
func show_shape(shape: String, at: Vector3, dir: Vector3, size: float, extra: float, seconds: float, color: Color) -> void:
	time = 0.0
	total = maxf(0.05, seconds)
	active = true
	_fade = 1.0
	follow = null
	visible = true
	global_position = at
	_mat.set_shader_parameter(&"tint", color)
	_mat.set_shader_parameter(&"fill", 0.0)
	_mat.set_shader_parameter(&"fade", 1.0)
	_build(shape, dir, size, extra)


func cancel() -> void:
	if active:
		time = total
		_fade = minf(_fade, 0.5)


func tick(delta: float) -> void:
	time += delta
	if is_instance_valid(follow) and follow is Actor and (follow as Actor).combatant.dead:
		cancel()
		follow = null
	if time >= total:
		_fade -= delta * 5.0
		_mat.set_shader_parameter(&"fade", maxf(0.0, _fade))
		if _fade <= 0.0:
			active = false
			visible = false
	_mat.set_shader_parameter(&"fill", clampf(time / total, 0.0, 1.0))


func _build(shape: String, dir: Vector3, size: float, extra: float) -> void:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var yaw := atan2(-dir.x, -dir.z)
	var cols := 24
	for r in RINGS + 1:
		var f := float(r) / RINGS
		for c in cols + 1:
			var u := float(c) / cols
			var p: Vector3
			var edge := 0.0
			if shape == "line":
				p = Vector3((u - 0.5) * extra, 0.0, -f * size)
				edge = absf(u * 2.0 - 1.0)
			else:
				var half := deg_to_rad(extra if shape == "cone" else 360.0) * 0.5
				var a := lerpf(-half, half, u)
				p = Vector3(-sin(a), 0.0, -cos(a)) * size * f
				if shape == "cone":
					edge = absf(u * 2.0 - 1.0) * clampf(0.75 + 0.25 * f, 0.0, 1.0)
			verts.append(p.rotated(Vector3.UP, yaw))
			uvs.append(Vector2(f, edge))
	_drape(verts, cols)
	for r in RINGS:
		for c in cols:
			var i := r * (cols + 1) + c
			idx.append_array([i, i + 1, i + cols + 1, i + 1, i + cols + 2, i + cols + 1])
	_arrays.resize(Mesh.ARRAY_MAX)
	_arrays[Mesh.ARRAY_VERTEX] = verts
	_arrays[Mesh.ARRAY_TEX_UV] = uvs
	_arrays[Mesh.ARRAY_INDEX] = idx
	var m := mesh as ArrayMesh
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)


## Casts a ray for every fourth column and interpolates the rest.
func _drape(verts: PackedVector3Array, cols: int) -> void:
	for r in RINGS + 1:
		var row := r * (cols + 1)
		var prev := 0.0
		for c in range(0, cols + 1, 4):
			var p := global_position + verts[row + c]
			var g := HitQuery.ground(self, p, 1.6, 3.5)
			var y := (g - global_position.y if not is_nan(g) else 0.0) + 0.07
			verts[row + c].y = y
			if c > 0:
				for k in range(1, 4):
					verts[row + c - 4 + k].y = lerpf(prev, y, k / 4.0)
			prev = y
