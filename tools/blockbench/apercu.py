"""Relit un .bbmodel dans Blender : ombres de contact, rendus de contrôle, export glTF.

  blender -b --factory-startup -P tools/blockbench/apercu.py -- modele.bbmodel [--ombres f.png] [--rendus dossier] [--glb f.glb] [--jeu f.glb]

--ombres-sommets oui : avec --jeu, ombres de contact dans les couleurs des sommets (matières partagées).
--sol : avec --decor, hauteur du sol (0 par défaut).
--jeu : un seul maillage par os, sans matière (elle est dans materials/pecheur.tres), verre de la lanterne à part.
"""
import base64
import json
import math
import os
import sys

import bpy
from mathutils import Euler, Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
opt = {args[i]: args[i + 1] if args[i] in ("--vues", "--decor", "--sol") else os.path.abspath(args[i + 1]) for i in range(1, len(args) - 1, 2)}
doc = json.load(open(args[0], encoding="utf-8"))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
size = doc["resolution"]["width"]
FIX = Matrix.Rotation(math.pi / 2, 4, "X")          # Y en haut (Blockbench) -> Z en haut (Blender)
tmp = os.path.join(bpy.app.tempdir, "tex.png")
open(tmp, "wb").write(base64.b64decode(doc["textures"][0]["source"].split(",")[1]))
img = bpy.data.images.load(tmp)
img.pack()
mat = bpy.data.materials.new(doc["name"])
mat.use_nodes = True
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Roughness"].default_value = 0.82
bsdf.inputs["Specular IOR Level"].default_value = 0.25
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = img
nt.links.new(tex.outputs[0], bsdf.inputs["Base Color"])

groups = {g["uuid"]: g for g in doc["groups"]}
elems = {e["uuid"]: e for e in doc["elements"]}
objs = []
DECOR = "--decor" in opt          # décor : feuillages adoucis, soleil, sol, caméras données par --decor
root = bpy.data.objects.new(doc["name"], None)
sc.collection.objects.link(root)
root.matrix_world = FIX


def build(e, parent, origin):
    keys = {k: i for i, k in enumerate(e["vertices"])}
    faces = list(e["faces"].values())
    me = bpy.data.meshes.new(e["name"])
    me.from_pydata([Vector(p) / 16 for p in e["vertices"].values()], [], [[keys[k] for k in f["vertices"]] for f in faces])
    uv = me.uv_layers.new()
    for poly, f in zip(me.polygons, faces):
        poly.use_smooth = True
        for li in poly.loop_indices:
            u, v = UV(f, names[e["uuid"]], me.loops[li].vertex_index)
            uv.data[li].uv = (u / size, 1 - v / size)
    me.materials.append(mat)
    o = bpy.data.objects.new(e["name"], me)
    sc.collection.objects.link(o)
    o.parent = parent
    o.location = (Vector(e["origin"]) - origin) / 16
    o.hide_render = not e.get("visibility", True)
    if not o.hide_render:
        objs.append(o)


names = {u: list(e["vertices"]) for u, e in elems.items()}


def UV(f, nm, i):
    return f["uv"][nm[i]]


def walk(node, parent, origin):
    if isinstance(node, str):
        return build(elems[node], parent, origin)
    g = groups[node["uuid"]]
    o = bpy.data.objects.new(g["name"], None)
    sc.collection.objects.link(o)
    o.parent = parent
    o.location = (Vector(g["origin"]) - origin) / 16
    o.rotation_euler = Euler([math.radians(a) for a in g["rotation"]], "XYZ")
    for c in node["children"]:
        walk(c, o, Vector(g["origin"]))


for n in doc["outliner"]:
    walk(n, root, Vector((0, 0, 0)))


def soften():
    """Normales des feuillages arrondies vers l'extérieur de l'arbre : lumière douce, sans facettes de feuilles."""
    for bone in [o for o in sc.objects if o.type == "EMPTY"]:
        leaves = [o for o in bone.children if o.type == "MESH" and o.name.split(".")[0] == "feuilles"]
        for o in leaves:
            me = o.data
            pts = [v.co for v in me.vertices]
            lo, hi = [min(p[k] for p in pts) for k in range(3)], [max(p[k] for p in pts) for k in range(3)]
            mid = Vector(((lo[0] + hi[0]) / 2, lo[1] + (hi[1] - lo[1]) * 0.35, (lo[2] + hi[2]) / 2))
            half = [max((hi[k] - lo[k]) / 2, 0.05) for k in range(3)]
            normals = []
            for v in me.vertices:
                r = Vector([(v.co[k] - mid[k]) / half[k] ** 2 for k in range(3)])
                n = v.normal if v.normal.dot(r) > 0 else -v.normal
                normals.append((n * 0.45 + r.normalized() * 0.55).normalized())
            me.normals_split_custom_set_from_vertices(normals)


if DECOR:
    soften()
bpy.context.view_layer.update()

if "--glb" in opt:
    bpy.ops.export_scene.gltf(filepath=opt["--glb"], export_format="GLB", export_yup=True, export_animations=False)

if "--ombres" in opt:
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.world = bpy.data.worlds.new("W")
    sc.world.light_settings.distance = 0.5 if DECOR else 0.22
    ao = bpy.data.images.new("ao", 1024, 1024)
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = ao
    nt.nodes.active = node
    # Une seule copie fusionnée : bien plus rapide que pièce par pièce.
    me = bpy.data.meshes.new("tout")
    import bmesh
    bm = bmesh.new()
    for o in objs:
        t = o.data.copy()
        t.transform(o.matrix_world)
        bm.from_mesh(t)
    for o in objs:                               # sinon les deux surfaces se superposent et se noircissent
        sc.collection.objects.unlink(o)
    bm.to_mesh(me)
    me.materials.append(mat)
    whole = bpy.data.objects.new("tout", me)
    sc.collection.objects.link(whole)
    bpy.ops.object.select_all(action="DESELECT")
    whole.select_set(True)
    bpy.context.view_layer.objects.active = whole
    sc.render.bake.margin = 3
    sc.render.bake.use_clear = False
    bpy.ops.object.bake(type="AO")
    ao.filepath_raw = opt["--ombres"]
    ao.file_format = "PNG"
    ao.save()
    nt.nodes.remove(node)
    bpy.data.objects.remove(whole)
    for o in objs:
        sc.collection.objects.link(o)

if "--jeu" in opt:
    for bone in [o for o in sc.objects if o.type == "EMPTY"]:
        parts = [o for o in bone.children if o.type == "MESH" and o.name != "lanterne_verre"]
        if not parts:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in parts:
            o.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        if len(parts) > 1:
            bpy.ops.object.join()
        parts[0].name = "maille_" + bone.name
    if "--ombres-sommets" in opt:
        sc.render.engine = "CYCLES"
        sc.cycles.samples = 24
        sc.world = sc.world or bpy.data.worlds.new("W")
        sc.world.light_settings.distance = 0.9
        sc.render.bake.target = "VERTEX_COLORS"
        for o in [o for o in sc.objects if o.type == "MESH"]:
            col = o.data.color_attributes.new("ombre", "FLOAT_COLOR", "POINT")
            o.data.color_attributes.active_color = col
            o.hide_render = False
            bpy.ops.object.select_all(action="DESELECT")
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.bake(type="AO")
            for d in o.data.color_attributes["ombre"].data:
                k = 0.38 + 0.62 * d.color[0]
                d.color = (k, k, k, 1)
    # L'export remet Y en haut dans chaque maillage : on l'annule d'avance, ils y sont déjà.
    for me in {o.data for o in sc.objects if o.type == "MESH"}:
        me.transform(FIX)
    bpy.ops.export_scene.gltf(filepath=opt["--jeu"], export_format="GLB", export_yup=True, export_animations=False, export_materials="NONE",
                              export_vertex_color="ACTIVE" if "--ombres-sommets" in opt else "NONE", export_active_vertex_color_when_no_material=True)

if "--rendus" in opt:
    os.makedirs(opt["--rendus"], exist_ok=True)
    sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in {i.identifier for i in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items} else "BLENDER_EEVEE_NEXT"
    sc.eevee.taa_render_samples = 24
    sc.world = sc.world or bpy.data.worlds.new("W")
    sc.world.use_nodes = True
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.10, 0.125, 0.16, 1)
    bg.inputs[1].default_value = 1.0

    def P(x, y, z):
        return FIX @ Vector((x, y, z))
    if DECOR:
        for ang, e, col in (((50, -14, 25), 2.6, (1, .95, .87)), ((62, 0, 205), 0.7, (.7, .8, 1))):
            l = bpy.data.lights.new("l", "SUN")
            l.energy, l.color, l.angle = e, col, 0.05
            o = bpy.data.objects.new("l", l)
            sc.collection.objects.link(o)
            o.rotation_euler = [math.radians(a) for a in ang]
        bg.inputs[0].default_value = (0.20, 0.25, 0.32, 1)
        bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, float(opt.get("--sol", 0))))
        g = bpy.data.materials.new("sol")
        g.use_nodes = True
        gb = next(n for n in g.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        gb.inputs["Base Color"].default_value = (0.055, 0.075, 0.05, 1)
        gb.inputs["Roughness"].default_value = 1.0
        gb.inputs["Specular IOR Level"].default_value = 0.0
        bpy.context.object.data.materials.append(g)
    for pos, e, s, col in () if DECOR else (((2.2, 3.0, -3.0), 230, 1.6, (1, .93, .82)), ((-3.0, 1.6, -1.8), 70, 2.0, (.72, .83, 1)), ((0.5, 2.8, 3.0), 170, 1.2, (.85, .92, 1)), ((-1.5, 2.5, 3.0), 60, 1.2, (1, .85, .7))):
        l = bpy.data.lights.new("l", "AREA")
        l.energy, l.size, l.color = e, s, col
        o = bpy.data.objects.new("l", l)
        sc.collection.objects.link(o)
        o.location = P(*pos)
        o.rotation_euler = (P(0, 1.2, 0) - o.location).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x = sc.render.resolution_y = 1000
    views = {"face34": ((1.75, 1.4, -4.2), (0, 1.03, 0), 73), "dos34": ((-2.0, 1.5, 4.0), (0, 1.03, 0), 73), "buste": ((-1.0, 1.55, -2.3), (0, 1.33, 0), 60),
             "tete": ((0.42, 1.80, -1.25), (0, 1.74, -.05), 52), "face": ((0, 1.76, -1.4), (0, 1.74, 0), 60), "main": ((0.75, 0.95, -0.75), (0.30, 0.86, -0.08), 60),
             "botte": ((0.55, 0.45, -1.1), (0.05, 0.25, 0), 45), "dos": ((-0.7, 1.2, 1.5), (0, 1.12, 0), 45)}
    if DECOR:                         # nom:x,y,z:cible:focale:débuts des noms à montrer;...
        views, shown = {}, {}
        for part in opt["--decor"].split(";"):
            n, p, t, f, only = part.split(":")
            shown[n] = tuple(only.split(","))
            views[n] = (tuple(map(float, p.split(","))), tuple(map(float, t.split(","))), float(f))
        sc.render.resolution_x, sc.render.resolution_y = 1600, 800
        opt.pop("--vues", None)
    for n in (opt.get("--vues") or ",".join(views)).split(","):
        p, t, f = views[n]
        for o in objs if DECOR else ():
            o.hide_render = not o.parent.name.startswith(shown[n])
        cam.location = P(*p)
        cam.data.lens = f
        cam.rotation_euler = (P(*t) - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(opt["--rendus"], n + ".png")
        bpy.ops.render.render(write_still=True)
