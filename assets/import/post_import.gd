@tool
extends EditorScenePostImport
## Runs on every GLB in assets/. Vertex colour as albedo, loop flags, Skeleton3D.motion_scale for shared animations.
const HUMAN_HIPS := 0.96

func _post_import(scene: Node) -> Object:
	var src := get_source_file()
	var model := src.get_file().get_basename()
	var timing: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/anims/timing.json"))
	for n: Node in _all(scene):
		if n is MeshInstance3D:
			var m: Mesh = n.mesh
			for i in m.get_surface_count():
				var mat := m.surface_get_material(i) as BaseMaterial3D
				if mat:
					mat.vertex_color_use_as_albedo = true   # COLOR_0 is linear, so vertex_color_is_srgb stays false
					mat.vertex_color_is_srgb = false
					if model == "humanoid":
						n.mesh = null
						break
		elif n is Skeleton3D:
			var h: int = n.find_bone("Hips")
			if h >= 0 and n.find_bone("UpperLeg.L") >= 0:
				n.motion_scale = n.get_bone_rest(h).origin.y / HUMAN_HIPS
		elif n is AnimationPlayer:
			for a: StringName in n.get_animation_list():
				var key := String(a) if model == "humanoid" else model + "/" + a
				var t: Variant = timing.get(key) if timing is Dictionary else null
				n.get_animation(a).loop_mode = Animation.LOOP_LINEAR if t is Dictionary and t.get("loop", false) else Animation.LOOP_NONE
	return scene

func _all(n: Node) -> Array[Node]:
	var r: Array[Node] = [n]
	for c in n.get_children():
		r.append_array(_all(c))
	return r
