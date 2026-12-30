# Packs sculpted models (.npz from people.py or dragon.py) into one .glb that Godot opens.
# Run: Blender --background --python tools/blender/pack.py -- <out.glb> <model.npz>... [--light]
# With --light (people), head and body become separate models, so the game can mix them, each with a light copy for far away.
import bpy, sys, os, numpy as np
args = sys.argv[sys.argv.index("--") + 1:]; bpy.ops.wm.read_factory_settings(use_empty=True)
for path in [a for a in args[1:] if a != "--light"]:
  d = np.load(path); whole = os.path.basename(path)[:-4]; count = int(d["n"]); people = "--light" in sys.argv
  hair = next((i for i in range(count) if d[f"uv_{i}"][0, 0] > 1.5), count); head = [0, *range(hair, count)]   # the face, and everything from the hair on
  for name, pieces in (((whole + "_head", head), (whole + "_body", range(1, hair))) if people else ((whole, range(count)),)):
    objs = []
    for i in pieces:
        v, f = d[f"v_{i}"], d[f"f_{i}"]; me = bpy.data.meshes.new(f"{name}{i}"); me.from_pydata(v.tolist(), [], f.tolist()); col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); col.data.foreach_set("color", d[f"c_{i}"].astype(np.float32).ravel())
        loops = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", loops)
        for k, key in (("UVMap", "uv"), ("Move", "uv2")): me.uv_layers.new(name=k).data.foreach_set("uv", ((0, 1) + d[f"{key}_{i}"] * (1, -1) if key == "uv2" else d[f"{key}_{i}"])[loops].astype(np.float32).ravel())
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool)); o = bpy.data.objects.new(f"{name}{i}", me); bpy.context.collection.objects.link(o)
        keep = float(d[f"keep_{i}"])
        if keep < 1: m = o.modifiers.new("d", "DECIMATE"); m.ratio = keep; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="d")
        objs.append(o)
    bpy.ops.object.select_all(action="DESELECT"); [o.select_set(True) for o in objs]; bpy.context.view_layer.objects.active = objs[0]; bpy.ops.object.join(); objs[0].name = objs[0].data.name = name
    if "--light" in sys.argv:   # a light copy for people far away
        o = objs[0].copy(); o.data = objs[0].data.copy(); bpy.context.collection.objects.link(o); o.name = o.data.name = name + "_light"; m = o.modifiers.new("d", "DECIMATE"); m.ratio = .075; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="d")
    print("MODEL", name, len(objs[0].data.polygons), flush=True)
bpy.ops.export_scene.gltf(filepath=args[0], export_format="GLB", export_vertex_color="NAME", export_vertex_color_name="Col", export_materials="NONE", export_animations=False)
