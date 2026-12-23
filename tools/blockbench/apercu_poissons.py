"""Relit les poissons (.bbmodel) dans Blender : planches de contrôle et export glTF pour le jeu.

  blender -b --factory-startup -P tools/blockbench/apercu_poissons.py -- [--planche nom:colonnes:focale:id,id,... ...] [--sortie dossier] [--jeu dossier]

--planche : poissons rangés en grille, de trois quarts, ramenés à la même longueur. « id@lacet@tangage » tourne un poisson.
--jeu : un .glb par espèce, un seul maillage, sans matière (elle est dans le jeu).
"""
import base64
import glob
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FIX = Matrix.Rotation(math.pi / 2, 4, "X")
opt = {k: [args[i + 1] for i in range(len(args) - 1) if args[i] == k] for k in ("--planche", "--sortie", "--jeu")}
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def load(id):
    """Un poisson = un seul maillage lisse."""
    doc = json.load(open(os.path.join(ROOT, "art", "poissons", id + ".bbmodel"), encoding="utf-8"))
    size = doc["resolution"]["width"]
    tmp = os.path.join(bpy.app.tempdir, id + ".png")
    open(tmp, "wb").write(base64.b64decode(doc["textures"][0]["source"].split(",")[1]))
    mat = bpy.data.materials.new(id)
    mat.use_nodes = True
    nt = mat.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = 0.42
    b.inputs["Specular IOR Level"].default_value = 0.45
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(tmp)
    nt.links.new(tex.outputs[0], b.inputs["Base Color"])
    V, F, T = [], [], []
    for e in doc["elements"]:
        keys = {}
        for k, p in e["vertices"].items():
            keys[k] = len(V)
            V.append(Vector(p) / 16)
        for f in e["faces"].values():
            F.append([keys[k] for k in f["vertices"]])
            T.append([f["uv"][k] for k in f["vertices"]])
    me = bpy.data.meshes.new(id)
    me.from_pydata(V, [], F)
    uv = me.uv_layers.new()
    for poly, t in zip(me.polygons, T):
        poly.use_smooth = True
        for li, (x, y) in zip(poly.loop_indices, t):
            uv.data[li].uv = (x / size, 1 - y / size)
    me.materials.append(mat)
    o = bpy.data.objects.new(id, me)
    sc.collection.objects.link(o)
    return o


if opt["--jeu"]:
    out = os.path.abspath(opt["--jeu"][0])
    os.makedirs(out, exist_ok=True)
    for path in sorted(glob.glob(os.path.join(ROOT, "art", "poissons", "*.bbmodel"))):
        id = os.path.basename(path)[:-8]
        o = load(id)
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        o.data.transform(FIX)
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, id + ".glb"), export_format="GLB", export_yup=True, use_selection=True, export_animations=False, export_materials="NONE")
        bpy.data.objects.remove(o)

if opt["--planche"]:
    sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in {i.identifier for i in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items} else "BLENDER_EEVEE_NEXT"
    sc.eevee.taa_render_samples = 24
    sc.view_settings.view_transform = "Standard"
    sc.world = bpy.data.worlds.new("W")
    sc.world.use_nodes = True
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.10, 0.13, 0.17, 1)
    for ang, e, col in (((48, -18, 20), 2.9, (1, .95, .87)), ((70, 0, 200), 1.6, (.65, .78, 1)), ((100, 0, -40), 0.7, (.8, .9, 1))):
        l = bpy.data.lights.new("l", "SUN")
        l.energy, l.color = e, col
        o = bpy.data.objects.new("l", l)
        sc.collection.objects.link(o)
        o.rotation_euler = [math.radians(a) for a in ang]
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    for part in opt["--planche"]:
        name, cols, height, ids = part.split(":")
        cols, height = int(cols), float(height)
        shown = []
        ids = ids.split(",")
        for k, q in enumerate(ids):
            id, yaw, pitch = (q.split("@") + ["-20", "8"])[:3] if q.count("@") == 2 else (q, "-20", "8")
            o = load(id)
            xs = [v.co.x for v in o.data.vertices]
            ys = [v.co.y for v in o.data.vertices]
            mid = Vector(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, 0))
            s = 1.0 / (max(xs) - min(xs))
            turn = Matrix.Rotation(math.radians(float(pitch)), 4, "X") @ Matrix.Rotation(math.radians(float(yaw)), 4, "Y")
            at = Vector((1.10 * (k % cols - (cols - 1) / 2), -height * (k // cols), 0))
            o.matrix_world = FIX @ Matrix.Translation(at) @ turn @ Matrix.Scale(s, 4) @ Matrix.Translation(-mid)
            shown.append(o)
        n = (len(ids) + cols - 1) // cols
        cam.location = FIX @ Vector((0, -height * (n - 1) / 2, 6))
        cam.rotation_euler = (math.pi / 2, 0, 0)
        w, h = 1.10 * cols, height * n
        cam.data.ortho_scale = max(w, h)
        sc.render.resolution_x = 2000
        sc.render.resolution_y = int(2000 * h / w)
        cam.data.sensor_fit = "HORIZONTAL"
        cam.data.ortho_scale = w
        sc.render.filepath = os.path.join(os.path.abspath(opt["--sortie"][0]), name + ".png")
        bpy.ops.render.render(write_still=True)
        for o in shown:
            bpy.data.objects.remove(o)
