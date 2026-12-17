"""Build assets/anims/humanoid.glb + timing.json. blender --background --python tools/blender/humanoid_anims.py"""
import sys, os, json; sys.path.insert(0, os.path.dirname(__file__))
from kw.anim import *
from kw import bl, clips
import time

def main():
    t0 = time.time(); bl.reset(); arm = bl.armature(bl.rig_bones(HUMAN)); n = 0
    Rl, off = HUMAN.Rl, {"Hips": HUMAN.off["Hips"], "Root": HUMAN.off["Root"]}
    for c in CLIPS.values():
        T, q, hips, _ = c.bake()
        n += bl.action(arm, c.name, T, q, {"Hips": (hips - HUMAN.P["Root"]) @ HUMAN.R["Root"], "Root": np.zeros((len(T), 3))}, Rl, off)
    # a one-triangle skinned mesh keeps importers happy; the Godot import script strips it
    bl.mesh_object("proxy", np.array([(0,0,0),(.01,0,0),(0,0,.01)]), [(0,1,2)], [0], np.ones((3,3)), [bl.material("skin")], [{"Root": 1.}]*3, arm)
    p = f"{bl.ASSETS}/anims/humanoid.glb"; bl.export(p, anims=True); bl.write_import(p)
    tp = f"{bl.ASSETS}/anims/timing.json"; old = json.load(open(tp)) if os.path.exists(tp) else {}
    new = {k: x for k, x in old.items() if "/" in k}; new.update({c.name: c.timing() for c in CLIPS.values()})
    open(tp, "w").write("{\n" + ",\n".join(f'"{k}": {json.dumps(new[k])}' for k in sorted(new)) + "\n}\n")
    print(f"{len(CLIPS)} clips, {n} bone keys, {sum(c.len for c in CLIPS.values()):.1f}s, built in {time.time()-t0:.1f}s")
main()
