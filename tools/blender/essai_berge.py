# Essai Blender : éléments de berge de l'étang (arbre mort, saule pleureur, rochers, souche).
#
# Lancement, sans interface :
#   blender -b --factory-startup -P tools/blender/essai_berge.py
#
# Produit :
#   - art/essai_berge/*.glb : les modèles, couleurs portées par les sommets (comme LowPolyMesh),
#     ombre ambiante précalculée dans ces couleurs ;
#   - captures/blender_essai/ : rendus « avant » (style actuel du jeu, approché) et « après », de nuit et de jour,
#     et les comparaisons côte à côte.
#
# Les couleurs viennent de resources/palette.tres : aucune couleur n'est écrite ici.

import math
import os
import random
import re

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_MODELS = os.path.join(ROOT, "art", "essai_berge")
OUT_SHOTS = os.path.join(ROOT, "captures", "blender_essai")
SEED = 7

# Budget de triangles par modèle (le jeu doit tourner sur de petits ordinateurs).
BUDGET = {"arbre_mort": 1600, "saule": 3600, "rocher": 320, "souche": 700}


# --- Palette ---------------------------------------------------------------------------

def read_palette() -> dict:
    pal = {}
    with open(os.path.join(ROOT, "resources", "palette.tres"), encoding="utf-8") as f:
        for line in f:
            m = re.match(r"^(\w+) = Color\(([^)]*)\)", line.strip())
            if m:
                r, g, b, _a = (float(x) for x in m.group(2).split(","))
                pal[m.group(1)] = (r, g, b)
    return pal


PAL = read_palette()


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def darker(c, k):
    return tuple(x * (1.0 - k) for x in c)


def lighter(c, k):
    return tuple(x + (1.0 - x) * k for x in c)


def to_linear(c):
    def one(x):
        return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
    return tuple(one(x) for x in c)


# --- Outils de maillage ----------------------------------------------------------------

def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def mesh_object(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return link(bpy.data.objects.new(name, me))


def bake(obj):
    """Applique tous les modificateurs (sans passer par les opérateurs)."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev)
    old = obj.data
    obj.modifiers.clear()
    obj.data = me
    bpy.data.meshes.remove(old)
    return obj


def tri_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def decimate_to(obj, budget):
    tris = tri_count(obj)
    if tris > budget:
        mod = obj.modifiers.new("decim", "DECIMATE")
        mod.ratio = budget / tris
        mod.use_collapse_triangulate = True
        bake(obj)


def set_kind(obj, kind):
    me = obj.data
    attr = me.attributes.get("kind") or me.attributes.new("kind", "INT", "FACE")
    attr.data.foreach_set("value", [kind] * len(me.polygons))


def flat(obj):
    me = obj.data
    me.polygons.foreach_set("use_smooth", [False] * len(me.polygons))


def join(objs, name):
    for o in objs:
        for k in ("kind",):
            if o.data.attributes.get(k) is None:
                set_kind(o, 0)
    with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, selected_objects=objs):
        bpy.ops.object.join()
    objs[0].name = name
    objs[0].data.name = name
    return objs[0]


# --- Squelette et peau (troncs, branches, racines d'un seul tenant) ----------------------

class Skeleton:
    def __init__(self):
        self.pos = []
        self.rad = []
        self.edges = []

    def add(self, p, r, parent=None):
        self.pos.append(Vector(p))
        self.rad.append(max(r, 0.035))
        i = len(self.pos) - 1
        if parent is not None:
            self.edges.append((parent, i))
        return i

    def chain(self, start, points, radii):
        idx = [start]
        for p, r in zip(points, radii):
            idx.append(self.add(p, r, idx[-1]))
        return idx

    def skin(self, name, subdiv=1, bark_noise=0.05):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(p) for p in self.pos], self.edges, [])
        obj = link(bpy.data.objects.new(name, me))
        mod = obj.modifiers.new("peau", "SKIN")
        if len(me.skin_vertices) == 0:
            # Selon la version, le calque des rayons n'est créé que par l'opérateur.
            obj.modifiers.remove(mod)
            with bpy.context.temp_override(object=obj, active_object=obj):
                bpy.ops.object.modifier_add(type="SKIN")
            mod = obj.modifiers[-1]
        mod.branch_smoothing = 0.35
        layer = me.skin_vertices[0].data
        for i, r in enumerate(self.rad):
            layer[i].radius = (r, r)
        layer[0].use_root = True
        if subdiv > 0:
            sub = obj.modifiers.new("lisse", "SUBSURF")
            sub.levels = subdiv
            sub.render_levels = subdiv
        bake(obj)
        # Écorce : relief irrégulier, plus marqué sur les gros troncs.
        rng = random.Random(len(self.pos))
        off = Vector((rng.uniform(0, 100), rng.uniform(0, 100), rng.uniform(0, 100)))
        for v in obj.data.vertices:
            n = noise.noise(v.co * 3.1 + off)
            stripe = noise.noise(Vector((v.co.x * 9.0, v.co.y * 9.0, v.co.z * 1.2)) + off)
            v.co += v.normal * (n * bark_noise + stripe * bark_noise * 0.6)
        return obj

    def cones(self, name, sides=7):
        """Style actuel du jeu (approché) : un cône par segment, posés bout à bout sans raccord."""
        bm = bmesh.new()
        for a, b in self.edges:
            pa, pb = self.pos[a], self.pos[b]
            d = pb - pa
            if d.length < 1e-4:
                continue
            rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
            m = Matrix.Translation((pa + pb) * 0.5) @ rot
            bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=sides,
                                  radius1=self.rad[a], radius2=self.rad[b], depth=d.length, matrix=m)
        return mesh_object(name, bm)


def wander(rng, start, direction, length, step, up_bias=0.0, jitter=0.35, gravity=0.0):
    """Ligne brisée qui part de `start` en suivant `direction` avec des à-coups."""
    pts = []
    p = Vector(start)
    d = Vector(direction).normalized()
    n = max(2, int(length / step))
    for _k in range(n):
        d = (d + Vector((rng.uniform(-jitter, jitter), rng.uniform(-jitter, jitter),
                         rng.uniform(-jitter, jitter) * 0.5 + up_bias - gravity))).normalized()
        p = p + d * (length / n)
        pts.append(p.copy())
    return pts


def grow(sk, rng, parent, direction, length, radius, depth, tips):
    pts = wander(rng, sk.pos[parent], direction, length, 0.55, up_bias=0.05, jitter=0.28)
    radii = [radius * (1.0 - 0.62 * (k + 1) / len(pts)) for k in range(len(pts))]
    idx = sk.chain(parent, pts, radii)
    if depth == 0:
        tips.append(sk.pos[idx[-1]])
        return
    for f in (rng.uniform(0.45, 0.6), rng.uniform(0.72, 0.9)):
        k = max(1, int(f * (len(idx) - 1)))
        a = rng.uniform(0, math.tau)
        nd = (Vector(direction).normalized() * 0.6 + Vector((math.cos(a), math.sin(a), rng.uniform(0.1, 0.8)))).normalized()
        grow(sk, rng, idx[k], nd, length * rng.uniform(0.5, 0.66), sk.rad[idx[k]] * 0.72, depth - 1, tips)


def add_roots(sk, rng, base, count, reach, radius):
    for k in range(count):
        a = math.tau * k / count + rng.uniform(-0.35, 0.35)
        out = Vector((math.cos(a), math.sin(a), 0.0))
        r = reach * rng.uniform(0.75, 1.2)
        pts, radii = [], []
        for s in range(1, 5):
            t = s / 4.0
            p = sk.pos[base] + out * (0.25 + r * t) + Vector((0, 0, 0.25 - 0.55 * t - 0.12 * math.sin(t * math.pi)))
            p += Vector((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), 0))
            pts.append(p)
            radii.append(radius * (1.0 - 0.78 * t))
        sk.chain(base, pts, radii)


# --- Modèles ---------------------------------------------------------------------------

def dead_tree_skeleton(rng):
    sk = Skeleton()
    base = sk.add((0, 0, -0.35), 0.44)
    foot = sk.add((0, 0, 0.35), 0.4, base)
    add_roots(sk, rng, foot, 5, 1.7, 0.3)
    trunk = wander(rng, sk.pos[foot], (0.15, 0.05, 1.0), 5.2, 0.6, up_bias=0.12, jitter=0.22)
    radii = [0.38 * (1.0 - 0.75 * (k + 1) / len(trunk)) for k in range(len(trunk))]
    idx = sk.chain(foot, trunk, radii)
    tips = []
    for f, depth in ((0.38, 2), (0.55, 2), (0.7, 1), (0.85, 1)):
        k = int(f * (len(idx) - 1))
        a = rng.uniform(0, math.tau)
        grow(sk, rng, idx[k], (math.cos(a), math.sin(a), 0.7), rng.uniform(1.8, 2.8), sk.rad[idx[k]] * 0.7, depth, tips)
    return sk


def make_dead_tree(rng, old=False):
    sk = dead_tree_skeleton(rng)
    if old:
        obj = sk.cones("avant_arbre_mort")
        set_kind(obj, 0)
        return obj
    obj = sk.skin("arbre_mort", subdiv=1, bark_noise=0.045)
    decimate_to(obj, BUDGET["arbre_mort"])
    set_kind(obj, 0)
    # Creux noir dans le tronc, comme l'arbre mort actuel du hameau.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0,
                               matrix=Matrix.Translation((0.3, -0.18, 1.0)) @ Matrix.Diagonal((0.1, 0.1, 0.24, 1.0)))
    hole = mesh_object("creux", bm)
    set_kind(hole, 3)
    return join([obj, hole], "arbre_mort")


def willow_parts(rng):
    sk = Skeleton()
    base = sk.add((0, 0, -0.35), 0.62)
    foot = sk.add((0.05, 0, 0.5), 0.56, base)
    add_roots(sk, rng, foot, 6, 1.3, 0.36)
    trunk = sk.chain(foot, [Vector((0.25, 0.05, 1.5)), Vector((0.45, 0.1, 2.4))], [0.5, 0.44])
    tips = []
    for k in range(4):
        a = math.tau * k / 4 + rng.uniform(-0.3, 0.3)
        out = Vector((math.cos(a), math.sin(a), 0))
        start = sk.pos[trunk[-1]]
        pts, radii = [], []
        for s in range(1, 6):
            t = s / 5.0
            pts.append(start + out * (2.6 * t) + Vector((0, 0, 2.3 * t - 0.9 * t * t)) +
                       Vector((rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), 0)))
            radii.append(0.3 * (1.0 - 0.7 * t))
        idx = sk.chain(trunk[-1], pts, radii)
        tips.extend(sk.pos[i] for i in idx[2:])
        grow(sk, rng, idx[2], out + Vector((0, 0, 0.9)), 1.4, sk.rad[idx[2]] * 0.7, 0, tips)
    return sk, tips


def foliage(rng, tips, name):
    """Saule : un houppier bosselé d'un seul tenant, puis trois rideaux de rameaux fins qui retombent."""
    bm = bmesh.new()
    center = sum(tips, Vector()) / len(tips)
    flat_tips = [Vector((t.x - center.x, t.y - center.y, 0)) for t in tips]
    radius = max(v.length for v in flat_tips) + 0.7
    top = center + Vector((0, 0, 0.5))
    height = 1.45
    m = Matrix.Translation(top) @ Matrix.Diagonal((radius, radius, height, 1.0))
    res = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0, matrix=m)
    off = Vector((rng.uniform(0, 50), rng.uniform(0, 50), rng.uniform(0, 50)))
    for v in res["verts"]:
        local = v.co - top
        # Bosses du feuillage ; dessous relevé en plateau pour laisser voir le tronc.
        v.co += local.normalized() * noise.noise(v.co * 0.9 + off) * 0.45
        if v.co.z < top.z - height * 0.25:
            v.co.z = top.z - height * 0.25 + (v.co.z - (top.z - height * 0.25)) * 0.25
    for ring, count, reach, length in ((0, 44, 0.97, (2.6, 3.8)), (1, 30, 0.78, (2.0, 3.0)), (2, 16, 0.55, (1.4, 2.2))):
        for k in range(count):
            a = math.tau * (k + rng.uniform(-0.35, 0.35)) / count + ring * 0.37
            out = Vector((math.cos(a), math.sin(a), 0))
            o = top + out * radius * reach + Vector((0, 0, -height * (0.2 + 0.05 * ring)))
            ln = rng.uniform(*length)
            width = rng.uniform(0.13, 0.2)
            bend = rng.uniform(0.25, 0.5)
            for plane in range(2):
                side = (out.cross(Vector((0, 0, 1))) if plane == 0 else out) * 1.0
                col = []
                for s_ in range(5):
                    t = s_ / 4.0
                    # Courbe : le rameau part un peu vers l'extérieur puis tombe droit.
                    c = o + out * bend * math.sin(t * math.pi * 0.5) + Vector((0, 0, -ln * t))
                    w = width * (1.0 - 0.75 * t)
                    col.append((bm.verts.new(c - side * w), bm.verts.new(c + side * w)))
                for s_ in range(4):
                    bm.faces.new((col[s_][0], col[s_][1], col[s_ + 1][1], col[s_ + 1][0]))
    obj = mesh_object(name, bm)
    return obj


def make_willow(rng, old=False):
    sk, tips = willow_parts(rng)
    if old:
        trunk = sk.cones("avant_saule")
        set_kind(trunk, 0)
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0,
                                   matrix=Matrix.Translation((0.4, 0.1, 4.6)) @ Matrix.Diagonal((3.1, 3.1, 1.6, 1.0)))
        crown = mesh_object("avant_houppier", bm)
        set_kind(crown, 1)
        return join([trunk, crown], "avant_saule")
    trunk = sk.skin("saule", subdiv=1, bark_noise=0.05)
    decimate_to(trunk, int(BUDGET["saule"] * 0.35))
    set_kind(trunk, 0)
    leaves = foliage(rng, tips, "saule_feuilles")
    set_kind(leaves, 1)
    return join([trunk, leaves], "saule")


def make_rock(rng, name, old=False):
    bm = bmesh.new()
    sx, sy, sz = rng.uniform(0.9, 1.3), rng.uniform(0.8, 1.1), rng.uniform(0.55, 0.8)
    res = bmesh.ops.create_icosphere(bm, subdivisions=1 if old else 4, radius=1.0)
    off = Vector((rng.uniform(0, 80), rng.uniform(0, 80), rng.uniform(0, 80)))
    for v in res["verts"]:
        p = v.co.copy()
        if old:
            v.co = Vector((p.x * sx, p.y * sy, p.z * sz)) * rng.uniform(0.9, 1.08)
            continue
        # Bosses, arêtes vives (bruit « ridged ») et strates.
        bump = noise.fractal(p * 1.3 + off, 0.6, 2.0, 4)
        ridge = 1.0 - abs(noise.noise(p * 2.4 + off * 0.5))
        p = p * (1.0 + 0.22 * bump + 0.12 * ridge)
        p = Vector((p.x * sx, p.y * sy, p.z * sz))
        layer = 0.16
        p.z = p.z + (round(p.z / layer) * layer - p.z) * 0.45
        p.z = max(p.z, -0.25)
        v.co = p
    obj = mesh_object(name, bm)
    set_kind(obj, 2)
    if not old:
        decimate_to(obj, BUDGET["rocher"])
    return obj


def make_stump(rng, old=False):
    sk = Skeleton()
    base = sk.add((0, 0, -0.3), 0.5)
    top = sk.add((0.04, 0.02, 0.75), 0.46, base)
    add_roots(sk, rng, base, 5, 1.1, 0.26)
    if old:
        obj = sk.cones("avant_souche")
        set_kind(obj, 0)
        return obj
    obj = sk.skin("souche", subdiv=1, bark_noise=0.04)
    # Coupe nette en haut : on aplatit ce qui dépasse et on la peint en bois clair.
    for v in obj.data.vertices:
        if v.co.z > 0.62:
            v.co.z = 0.62 + (v.co.z - 0.62) * 0.08
    decimate_to(obj, BUDGET["souche"])
    set_kind(obj, 0)
    me = obj.data
    kinds = [0] * len(me.polygons)
    for p in me.polygons:
        if p.normal.z > 0.85 and p.center.z > 0.55:
            kinds[p.index] = 4
    me.attributes["kind"].data.foreach_set("value", kinds)
    return obj


# --- Couleurs : teinte par face, ombre ambiante par sommet -----------------------------

HEMI = []


def hemisphere(n=28):
    if HEMI:
        return HEMI
    golden = math.pi * (3.0 - math.sqrt(5.0))
    for i in range(n):
        z = 1.0 - (i + 0.5) / n
        r = math.sqrt(max(0.0, 1.0 - z * z))
        a = golden * i
        HEMI.append(Vector((math.cos(a) * r, math.sin(a) * r, z)))
    return HEMI


def ambient_occlusion(obj, reach=2.2, ground=True):
    """Occlusion par lancers de rayons : creux, dessous et pied du modèle plus sombres."""
    me = obj.data
    verts = [v.co.copy() for v in me.vertices]
    polys = [tuple(p.vertices) for p in me.polygons]
    if ground:
        g = 12.0
        base = len(verts)
        verts += [Vector((-g, -g, 0.0)), Vector((g, -g, 0.0)), Vector((g, g, 0.0)), Vector((-g, g, 0.0))]
        polys.append((base, base + 1, base + 2, base + 3))
    bvh = BVHTree.FromPolygons(verts, polys)
    dirs = hemisphere()
    ao = []
    for v in me.vertices:
        n = v.normal if v.normal.length > 0.5 else Vector((0, 0, 1))
        q = n.to_track_quat("Z", "Y")
        hit = 0.0
        for d in dirs:
            w = q @ d
            loc, _n, _i, dist = bvh.ray_cast(v.co + n * 0.015, w, reach)
            if loc is not None:
                hit += 1.0 - 0.5 * (dist / reach)
        ao.append(1.0 - hit / len(dirs))
    return ao


def face_color(kind, p, rng):
    """Teinte de base d'une face, d'après son rôle (écorce, feuilles, pierre, creux, coupe)."""
    up = p.normal.z
    if kind == 0:
        c = PAL["dead_bark"]
        if up > 0.45 and p.center.z < 1.6:
            c = mix(c, PAL["ground_moss"], 0.55)
        return mix(c, lighter(c, 0.12), rng.random())
    if kind == 1:
        leaf = mix(PAL["grass"], PAL["water_deep"], 0.32)
        leaf = darker(leaf, 0.08)
        if up > 0.4:
            leaf = lighter(leaf, 0.08)
        elif up < -0.3:
            leaf = darker(leaf, 0.14)
        return mix(leaf, darker(leaf, 0.12), rng.random())
    if kind == 2:
        c = PAL["rock"]
        if up > 0.6:
            c = mix(c, PAL["ground_moss"], 0.5 + 0.3 * rng.random())
        return mix(darker(c, 0.06), lighter(c, 0.06), rng.random())
    if kind == 3:
        return PAL["folk_robe"]
    if kind == 4:
        return lighter(PAL["wood"], 0.25)
    return PAL["grass"]


def paint(obj, seed, use_ao=True):
    rng = random.Random(seed)
    me = obj.data
    ao = ambient_occlusion(obj) if use_ao else [1.0] * len(me.vertices)
    kinds = [0] * len(me.polygons)
    if me.attributes.get("kind") is not None:
        me.attributes["kind"].data.foreach_get("value", kinds)
    attr = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    cols = [0.0] * (len(me.loops) * 4)
    for p in me.polygons:
        base = face_color(kinds[p.index], p, rng)
        for li in p.loop_indices:
            shade = 0.38 + 0.62 * ao[me.loops[li].vertex_index] if use_ao else 1.0
            lin = to_linear(tuple(c * shade for c in base))
            cols[li * 4:li * 4 + 4] = [lin[0], lin[1], lin[2], 1.0]
    attr.data.foreach_set("color", cols)
    try:
        me.color_attributes.active_color = attr
        me.color_attributes.render_color_index = me.color_attributes.find("Col")
    except (AttributeError, TypeError):
        pass
    flat(obj)
    obj.data.materials.clear()
    obj.data.materials.append(vertex_material())


_MAT = []


def vertex_material():
    if _MAT:
        return _MAT[0]
    mat = bpy.data.materials.new("couleurs_sommets")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    col = nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    mat.node_tree.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.92
    _MAT.append(mat)
    return mat


# --- Scène de comparaison --------------------------------------------------------------

def shore(x, y):
    """Distance signée à la rive (positive sur la terre ferme)."""
    return x + 1.6 + noise.noise(Vector((x * 0.12, y * 0.12, 3.0))) * 1.6


def ground_height(x, y):
    s = shore(x, y)
    h = -0.12 + 0.42 * math.tanh(s / 2.2)
    h += noise.fractal(Vector((x * 0.08, y * 0.08, 1.0)), 0.5, 2.0, 3) * 0.35 * min(1.0, max(0.0, s / 4.0))
    return h


def make_ground():
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=110, y_segments=110, size=34.0)
    for v in bm.verts:
        v.co.z = ground_height(v.co.x, v.co.y)
    obj = mesh_object("sol", bm)
    me = obj.data
    rng = random.Random(3)
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    cols = [0.0] * (len(me.loops) * 4)
    for p in me.polygons:
        c = p.center
        s = shore(c.x, c.y)
        n = noise.noise(Vector((c.x * 0.18, c.y * 0.18, 7.0)))
        base = mix(PAL["grass"], PAL["ground_moss"], 0.5 + 0.5 * n)
        if noise.noise(Vector((c.x * 0.4, c.y * 0.4, 11.0))) > 0.35:
            base = mix(base, PAL["ground_dry"], 0.5)
        if s < 1.4:
            base = mix(PAL["sand"], darker(PAL["ground_moss"], 0.3), max(0.0, min(1.0, 0.5 - s * 0.3)))
        base = mix(base, darker(base, 0.1), rng.random())
        lin = to_linear(base)
        for li in p.loop_indices:
            cols[li * 4:li * 4 + 4] = [lin[0], lin[1], lin[2], 1.0]
    attr.data.foreach_set("color", cols)
    flat(obj)
    obj.data.materials.append(vertex_material())
    return obj


def make_water():
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=34.0,
                          matrix=Matrix.Translation((0, 0, -0.08)))
    obj = mesh_object("eau", bm)
    mat = bpy.data.materials.new("eau")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*to_linear(darker(PAL["water_deep"], 0.55)), 1.0)
    bsdf.inputs["Roughness"].default_value = 0.08
    obj.data.materials.append(mat)
    return obj


def place(obj, x, y, rot=0.0, scale=1.0):
    obj.location = (x, y, ground_height(x, y))
    obj.rotation_euler = (0, 0, rot)
    obj.scale = (scale, scale, scale)
    return obj


def set_light(night):
    scene = bpy.context.scene
    for o in [o for o in scene.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(o)
    world = scene.world or bpy.data.worlds.new("monde")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if night:
        bg.inputs["Color"].default_value = (*to_linear(PAL["dread_ambient"]), 1.0)
        bg.inputs["Strength"].default_value = 0.22
        sun = bpy.data.lights.new("lune", "SUN")
        sun.color = to_linear(PAL["dread_moon"])
        sun.energy = 1.6
        sun.angle = math.radians(2.0)
        o = link(bpy.data.objects.new("lune", sun))
        o.rotation_euler = (math.radians(52), 0, math.radians(-130))
        lamp = bpy.data.lights.new("lanterne", "POINT")
        lamp.color = to_linear(PAL["folk_flame"])
        lamp.energy = 120.0
        lamp.shadow_soft_size = 0.08
        o = link(bpy.data.objects.new("lanterne", lamp))
        o.location = (3.2, 1.6, ground_height(3.2, 1.6) + 1.05)
    else:
        bg.inputs["Color"].default_value = (*to_linear(PAL["sky_horizon"]), 1.0)
        bg.inputs["Strength"].default_value = 0.9
        sun = bpy.data.lights.new("soleil", "SUN")
        sun.color = to_linear(PAL["sun"])
        sun.energy = 3.4
        sun.angle = math.radians(1.5)
        o = link(bpy.data.objects.new("soleil", sun))
        o.rotation_euler = (math.radians(48), 0, math.radians(-120))


def setup_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.film_transparent = False
    try:
        scene.view_settings.view_transform = "AgX"
    except TypeError:
        pass
    cam_data = bpy.data.cameras.new("camera")
    cam_data.sensor_fit = "VERTICAL"
    cam_data.angle = math.radians(45.0)
    cam = link(bpy.data.objects.new("camera", cam_data))
    cam.location = (10.5, -9.5, 3.6)
    target = Vector((0.6, 4.8, 1.9))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def side_by_side(left, right, out):
    a = bpy.data.images.load(left)
    b = bpy.data.images.load(right)
    w, h = a.size
    img = bpy.data.images.new("comparaison", w * 2, h)
    pa, pb = list(a.pixels), list(b.pixels)
    px = [0.0] * (w * 2 * h * 4)
    row = w * 4
    for y in range(h):
        px[y * row * 2:y * row * 2 + row] = pa[y * row:(y + 1) * row]
        px[y * row * 2 + row:(y + 1) * row * 2] = pb[y * row:(y + 1) * row]
    img.pixels = px
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()


def export(obj, name):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    keep = (obj.location.copy(), obj.rotation_euler.copy(), obj.scale.copy())
    obj.location, obj.rotation_euler, obj.scale = (0, 0, 0), (0, 0, 0), (1, 1, 1)
    path = os.path.join(OUT_MODELS, name + ".glb")
    args = dict(filepath=path, use_selection=True, export_format="GLB", export_yup=True, export_apply=True)
    try:
        bpy.ops.export_scene.gltf(**args, export_vertex_color="ACTIVE")
    except TypeError:
        bpy.ops.export_scene.gltf(**args)
    obj.location, obj.rotation_euler, obj.scale = keep
    print("export %s : %d triangles" % (name, tri_count(obj)))


# --- Programme principal ---------------------------------------------------------------

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT_MODELS, exist_ok=True)
    os.makedirs(OUT_SHOTS, exist_ok=True)
    with open(os.path.join(OUT_MODELS, ".gdignore"), "w", encoding="utf-8") as f:
        f.write("")

    layout = [  # (fabrique, nom, x, y, rotation, échelle)
        (make_dead_tree, "arbre_mort", 4.2, 7.0, 0.4, 1.0),
        (make_willow, "saule", -0.6, 11.0, 2.2, 1.0),
        (make_stump, "souche", 2.4, 1.2, 0.9, 1.0),
    ]
    rocks = [(-1.7, 3.0, 0.9), (-2.4, 5.6, 1.3), (0.4, 1.6, 0.55), (6.4, 3.2, 0.7)]

    after, before = [], []
    for k, (make, name, x, y, rot, s) in enumerate(layout):
        new = make(random.Random(SEED + k))
        paint(new, SEED + k)
        after.append(place(new, x, y, rot, s))
        old = make(random.Random(SEED + k), old=True)
        paint(old, SEED + k, use_ao=False)
        before.append(place(old, x, y, rot, s))
    for k, (x, y, s) in enumerate(rocks):
        new = make_rock(random.Random(100 + k), "rocher_%d" % (k + 1))
        paint(new, 100 + k)
        after.append(place(new, x, y, k * 1.7, s))
        old = make_rock(random.Random(100 + k), "avant_rocher_%d" % (k + 1), old=True)
        paint(old, 100 + k, use_ao=False)
        before.append(place(old, x, y, k * 1.7, s))

    make_ground()
    make_water()
    setup_render()

    for o in after:
        if not o.name.startswith("rocher") or o.name in ("rocher_1", "rocher_2"):
            export(o, o.name)

    for night, tag in ((True, "nuit"), (False, "jour")):
        set_light(night)
        for o in before:
            o.hide_render = False
        for o in after:
            o.hide_render = True
        render(os.path.join(OUT_SHOTS, "avant_%s.png" % tag))
        for o in before:
            o.hide_render = True
        for o in after:
            o.hide_render = False
        render(os.path.join(OUT_SHOTS, "apres_%s.png" % tag))
        side_by_side(os.path.join(OUT_SHOTS, "avant_%s.png" % tag), os.path.join(OUT_SHOTS, "apres_%s.png" % tag),
                     os.path.join(OUT_SHOTS, "comparaison_%s.png" % tag))
    for o in after:
        print("%-12s %6d triangles" % (o.name, tri_count(o)))
    print("ESSAI TERMINE")


main()
