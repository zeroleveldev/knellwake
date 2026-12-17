"""Blender side: scene reset, armature, actions, mesh creation, vertex-colour materials, GLB export."""
import bpy, os, json
import numpy as np
from mathutils import Matrix, Vector
from .mx import *
from .anim import FPS, reduce_quat, reduce_vec

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
ASSETS = os.path.join(ROOT, "assets")

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.render.fps = FPS

def armature(bones, name="Rig"):
    """bones: list of (name, parent, head, R(3x3 world rest), length)"""
    a = bpy.data.armatures.new(name); o = bpy.data.objects.new(name, a); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode="EDIT")
    for n, p, h, R, l in bones:
        e = a.edit_bones.new(n); e.head = Vector(h); e.tail = Vector(np.asarray(h) + R[:, 1] * l); e.align_roll(Vector(R[:, 2])); e.use_deform = True
        if p: e.parent = a.edit_bones[p]
    bpy.ops.object.mode_set(mode="OBJECT"); return o

def rig_bones(rig):
    from .rig import BONES
    return [(b, p, rig.P[b], rig.R[b], rig.len[b]) for b, p in BONES]

def action(obj, name, T, quats, pos, rest_local_R, rest_pos_local, parent_R=None, tol=.2, ptol=.0008):
    """quats: bone -> (n,4) absolute local rotations; pos: bone -> (n,3) absolute local positions in parent space"""
    act = bpy.data.actions.new(name); act.use_fake_user = True
    if obj.animation_data is None: obj.animation_data_create()
    n = 0
    def curve(path, idx, grp, t, y):
        fc = act.fcurves.new(path, index=idx, action_group=grp); fc.keyframe_points.add(len(t)); co = np.empty(2 * len(t)); co[0::2] = t * FPS; co[1::2] = y
        fc.keyframe_points.foreach_set("co", co); fc.keyframe_points.foreach_set("interpolation", [1] * len(t)); fc.update()
    for b, Q in quats.items():
        ri = m2q(rest_local_R[b].T); w, x, y, z = ri
        M = np.array([[w,-x,-y,-z],[x,w,-z,y],[y,z,w,-x],[z,-y,x,w]]); q = Q @ M.T
        for i in range(1, len(q)):
            if q[i] @ q[i-1] < 0: q[i] = -q[i]
        k = reduce_quat(T, q, tol); n += len(k)
        for i in range(4): curve(f'pose.bones["{b}"].rotation_quaternion', i, b, T[k], q[k][:, i])
    for b, V in pos.items():
        d = (V - rest_pos_local[b]) @ rest_local_R[b]; k = reduce_vec(T, d, ptol); n += len(k)
        for i in range(3): curve(f'pose.bones["{b}"].location', i, b, T[k], d[k][:, i])
    obj.animation_data.action = act; obj.animation_data.action_slot = act.slots[0]; obj.animation_data.action = None
    return n

# ---- materials --------------------------------------------------------------------------------------------------
MATS = {}
def srgb(h):
    """'#rrggbb' or tuple in sRGB -> linear rgb array"""
    if isinstance(h, str): h = [int(h.lstrip("#")[i:i+2], 16) / 255 for i in (0, 2, 4)]
    c = np.asarray(h, float)[:3]; return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)

def material(name, color="#ffffff", rough=.85, metal=0., emit=None, strength=1., twoside=False):
    """Final colour = baseColorFactor (this colour, the tint) * COLOR_0 (relative shading painted on the mesh)."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); b = nt.nodes.new("ShaderNodeBsdfPrincipled"); nt.links.new(b.outputs[0], out.inputs[0])
    c = srgb(color); b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if emit: b.inputs["Emission Color"].default_value = (*srgb(emit), 1); b.inputs["Emission Strength"].default_value = strength
    m.use_backface_culling = not twoside
    return m

def mesh_object(name, V, F, fmat, cols_corner, mats, weights=None, arm=None, sharp=38., keys=None):
    """V (n,3); F list of index tuples; fmat per-face index in mats; cols_corner (sum len(F),3) linear; weights: list of {bone:w}"""
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(p) for p in V], [], F); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    for m in mats: me.materials.append(m)
    me.polygons.foreach_set("material_index", fmat)
    at = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); c = np.ones((len(cols_corner), 4)); c[:, :3] = np.clip(cols_corner, 0, 1); at.data.foreach_set("color", c.ravel())
    me.polygons.foreach_set("use_smooth", [True] * len(F))
    if sharp < 180: me.set_sharp_from_angle(angle=np.radians(sharp))
    me.validate(); me.update()
    if weights is not None:
        vg = {}
        for i, w in enumerate(weights):
            top = sorted(w.items(), key=lambda a: -a[1])[:4]; tot = sum(a for _, a in top)
            for b, a in top:
                if a / tot > .01:
                    if b not in vg: vg[b] = o.vertex_groups.new(name=b)
                    vg[b].add([i], a / tot, "REPLACE")
    if arm:
        o.parent = arm; md = o.modifiers.new("Armature", "ARMATURE"); md.object = arm
    if keys:
        o.shape_key_add(name="Basis")
        for kn, KV in keys.items():
            k = o.shape_key_add(name=kn); k.data.foreach_set("co", np.asarray(KV, float).ravel()); k.value = 0
    return o

def export(path, anims=False, objects=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    kw = {}
    if objects is not None:
        bpy.ops.object.select_all(action="DESELECT")
        for o in objects: o.select_set(True)
        kw["use_selection"] = True
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_texcoords=False, export_normals=True, export_tangents=False,
        export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=anims, export_animation_mode="ACTIONS",
        export_force_sampling=False, export_optimize_animation_size=False, export_skins=True, export_def_bones=False, export_rest_position_armature=True,
        export_morph=True, export_morph_normal=False, export_apply=False, export_cameras=False, export_lights=False, export_extras=False, export_frame_range=False, **kw)
    print("EXPORTED", os.path.relpath(path, ROOT), os.path.getsize(path) // 1024, "KB")

def tris(o): return sum(len(p.vertices) - 2 for p in o.data.polygons)

IMPORT_TMPL = '''[remap]

importer="scene"
importer_version=1
type="PackedScene"

[params]

nodes/root_type=""
nodes/root_name=""
nodes/apply_root_scale=true
nodes/root_scale=1.0
nodes/use_name_suffixes=false
meshes/ensure_tangents=false
meshes/generate_lods=false
meshes/create_shadow_meshes=true
meshes/light_baking=0
meshes/force_disable_compression=false
skins/use_named_skins=true
animation/import=true
animation/fps=30
animation/trimming=false
animation/remove_immutable_tracks=false
animation/import_rest_as_RESET=false
import_script/path="res://assets/import/post_import.gd"
'''
def write_import(path):
    """Seed the .import file so Godot runs our post-import script; Godot fills in the rest and keeps these params."""
    p = path + ".import"
    if not os.path.exists(p): open(p, "w").write(IMPORT_TMPL)
