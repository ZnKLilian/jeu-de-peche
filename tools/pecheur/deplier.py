"""Passe Blender de l'atelier du pêcheur : allège les volumes, les déplie, range tout dans la texture, calcule les ombres de contact.

  blender -b --factory-startup -P tools/pecheur/deplier.py -- <entrée.npz> <sortie.npz> <échantillons>
Lancé par faire.py ; ne connaît que des triangles.
"""
import os
import sys

import bmesh
import bpy
import numpy as np

src, dst, samples = sys.argv[sys.argv.index("--") + 1:][:3]
D = np.load(src, allow_pickle=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
out = {}


def activate(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def make(name, v, f):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(v)); me.vertices.foreach_set("co", v.astype(np.float32).ravel())
    n = f.shape[1]
    me.loops.add(len(f) * n); me.loops.foreach_set("vertex_index", f.astype(np.int32).ravel())
    me.polygons.add(len(f)); me.polygons.foreach_set("loop_start", np.arange(len(f), dtype=np.int32) * n)
    me.update(calc_edges=True); me.validate()
    o = bpy.data.objects.new(name, me); scene.collection.objects.link(o)
    return o


def area_uv(me):
    uv = np.zeros(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get("uv", uv)
    a = uv.reshape(-1, 3, 2); e, g = a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]
    return uv, np.abs(e[:, 0] * g[:, 1] - e[:, 1] * g[:, 0]).sum() / 2


groups = {}
for i in range(int(D["count"])):
    v, f, target, dens, grp = D[f"v{i}"], D[f"f{i}"], int(D[f"target{i}"]), float(D[f"dens{i}"]), str(D[f"grp{i}"])
    o = make(f"p{i}", v, f); activate([o]); me = o.data
    if f"uv{i}" in D:
        me.uv_layers.new(name="UV"); me.uv_layers.active.data.foreach_set("uv", D[f"uv{i}"].astype(np.float32).ravel())
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    else:
        if target and len(me.polygons) > target:
            m = o.modifiers.new("d", "DECIMATE"); m.ratio = target / len(me.polygons); m.use_collapse_triangulate = True
            if f"keep{i}" in D:                             # garde plus de finesse là où la pièce le demande
                g = o.vertex_groups.new(name="k"); k = np.round(np.clip(D[f"keep{i}"], 0, 1) * 10) / 10
                for q in np.unique(k):
                    g.add(np.nonzero(k == q)[0].tolist(), float(q), "REPLACE")
                m.vertex_group = "k"; m.invert_vertex_group = True; m.vertex_group_factor = 6.0
            bpy.ops.object.modifier_apply(modifier="d")
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        me.uv_layers.new(name="UV")
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=1.13, island_margin=0.004, area_weight=0.6, correct_aspect=False, scale_to_bounds=False)
        bpy.ops.object.mode_set(mode="OBJECT")
    me = o.data
    p = np.zeros(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", p); p = p.reshape(-1, 3)
    li = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", li); t = li.reshape(-1, 3)
    world = np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1).sum() / 2
    uv, flat = area_uv(me)
    me.uv_layers.active.data.foreach_set("uv", uv * dens * np.sqrt(world / max(flat, 1e-12)))
    me.attributes.new("piece", "INT", "FACE").data.foreach_set("value", np.full(len(me.polygons), i, np.int32))
    groups.setdefault(grp, []).append(o)
    print("piece", D[f"name{i}"], len(me.polygons), flush=True)

scene.render.engine = "CYCLES"; scene.cycles.samples = int(samples); scene.cycles.device = "CPU"
world = bpy.data.worlds.new("w"); scene.world = world; world.light_settings.distance = float(os.environ.get("AO_DISTANCE", "0.09"))
scene.render.bake.margin = 6; scene.render.bake.use_clear = True
done = {}
for grp, objs in groups.items():
    activate(objs)
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; o.name = grp; me = o.data
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.0012, shape_method="CONCAVE" if int(samples) > 20 else "AABB")
    bpy.ops.object.mode_set(mode="OBJECT")
    p = np.zeros(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", p)
    li = np.zeros(len(me.loops), np.int32); me.loops.foreach_get("vertex_index", li)
    uv, used = area_uv(me); pc = np.zeros(len(me.polygons), np.int32); me.attributes["piece"].data.foreach_get("value", pc)
    out.update({f"p_{grp}": p.reshape(-1, 3), f"t_{grp}": li.reshape(-1, 3), f"uv_{grp}": uv.reshape(-1, 3, 2), f"pc_{grp}": pc})
    print("texture", grp, len(me.polygons), "triangles, remplie à", round(float(used), 3), flush=True); done[grp] = o
for grp, o in done.items():
    if int(samples) < 1:
        continue
    size = 1024; img = bpy.data.images.new(grp, size, size, float_buffer=True, is_data=True)
    for poly in (o.data.polygons,):
        poly.foreach_set("use_smooth", np.ones(len(poly), bool))
    mat = bpy.data.materials.new(grp); mat.use_nodes = True; nt = mat.node_tree; node = nt.nodes.new("ShaderNodeTexImage"); node.image = img; nt.nodes.active = node
    o.data.materials.clear(); o.data.materials.append(mat); activate([o])
    bpy.ops.object.bake(type="AO")
    px = np.zeros(size * size * 4, np.float32); img.pixels.foreach_get(px); out[f"ao_{grp}"] = px.reshape(size, size, 4)[..., 0]
np.savez(dst, **out)
