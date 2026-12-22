"""Small Blender helpers shared by the bear scripts: make an object from arrays, primitives,
materials, joining and exporting. Positions go in as game space (see bear_shapes.py)."""
import math
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from bear_shapes import to_blender

MATS = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()


def mat(name, color=(0.8, 0.8, 0.8), rough=0.6, metal=0.0, emit=None):
    """A named material. Godot swaps in its own shaders by these names."""
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in color]
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*lin, 1)
        b.inputs["Emission Strength"].default_value = emit
    MATS[name] = m
    return m


def empty(name, pivot, parent=None):
    o = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(o)
    place(o, pivot, parent)
    return o


def place(o, pivot, parent):
    """Put an object's origin at pivot (game space), under parent."""
    o["pivot"] = [float(x) for x in pivot]
    base = Vector(to_blender(np.array(pivot, float)))
    if parent is not None:
        o.parent = parent
        base = base - Vector(to_blender(np.array(list(parent["pivot"]))))
    o.location = base


def mesh(name, V, faces, pivot, parent, material, uvs=None, N=None, colors=None, smooth=True):
    """colors: per vertex rgba, written as they are (the fur shader reads them as data)."""
    V = np.asarray(V, float)
    me = bpy.data.meshes.new(name)
    me.from_pydata(to_blender(V - np.asarray(pivot)).tolist(), [], [list(map(int, f)) for f in faces])
    if uvs is not None:
        lay = me.uv_layers.new(name="UVMap")
        lay.data.foreach_set("uv", np.asarray(uvs, float).ravel())
    if colors is not None:
        a = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        a.data.foreach_set("color", np.asarray(colors, float).ravel())
        me.color_attributes.active_color = a
        me.color_attributes.render_color_index = 0
    me.polygons.foreach_set("use_smooth", [smooth] * len(me.polygons))
    me.update()
    if N is not None:
        me.normals_split_custom_set_from_vertices(to_blender(N).tolist())
    mats = material if isinstance(material, list) else [material]
    for m in mats:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    place(o, pivot, parent)
    return o


# ------------------------------------------------------------------ parts lists (verts, faces, uv, mat)
class Build:
    """Collects simple solids into one mesh with several materials."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.mats = []

    def slot(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def _tag(self, geom, m, smooth=True):
        s = self.slot(m)
        for f in geom:
            f.material_index = s
            f.smooth = smooth

    def ball(self, c, r, m, seg=16, rings=10, rot=None):
        """Ellipsoid: c, r in game space. rot: a 3x3 game space rotation."""
        n0 = len(self.bm.faces)
        r = (r, r, r) if np.isscalar(r) else r
        R = np.eye(3) if rot is None else rot
        M = Matrix.Identity(4)
        A = to_blender((R @ np.diag(r)).T).T       # columns are the images of game axes
        # the unit ball is made in Blender axes with its poles on z = game y
        B = np.stack([A[:, 0], -A[:, 2], A[:, 1]], -1)
        for i in range(3):
            for j in range(3):
                M[i][j] = B[i, j]
        M.translation = Vector(to_blender(np.asarray(c, float)))
        bmesh.ops.create_uvsphere(self.bm, u_segments=seg, v_segments=rings, radius=1.0, matrix=M, calc_uvs=True)
        self.bm.faces.ensure_lookup_table()
        self._tag(self.bm.faces[n0:], m)

    def grid(self, P, m, close_u=False, uv_scale=(1, 1), smooth=True, flip=False, cap0=False, cap1=False):
        """Skin a [rows, cols, 3] array of game space points."""
        P = np.asarray(P, float)
        r, c = P.shape[:2]
        vs = [[self.bm.verts.new(to_blender(P[i, j])) for j in range(c)] for i in range(r)]
        s = self.slot(m)
        cols = c if close_u else c - 1
        out = []
        for i in range(r - 1):
            for j in range(cols):
                j2 = (j + 1) % c
                q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
                v = [vs[i][j], vs[i][j2], vs[i + 1][j2], vs[i + 1][j]]
                if flip:
                    q, v = q[::-1], v[::-1]
                try:
                    f = self.bm.faces.new(v)
                except ValueError:
                    continue
                for l, (a, b) in zip(f.loops, q):
                    l[self.uv].uv = (b / cols * uv_scale[0], a / (r - 1) * uv_scale[1])
                f.material_index = s
                f.smooth = smooth
                out.append(f)
        for on, row in ((cap0, vs[0][::-1]), (cap1, vs[-1])):
            if on:
                f = self.bm.faces.new(row if not flip else row[::-1])
                f.material_index = s
                f.smooth = False
        return out

    def lathe(self, prof, m, c=(0, 0, 0), seg=32, rot=None, scale=(1, 1), smooth=True, uv_scale=(1, 1), wobble=None):
        """Spin a profile [(radius, height)] round the y axis at c (game space).
        Go up the outside and down the inside for outward normals."""
        prof = np.asarray(prof, float)
        a = np.arange(seg) / seg * math.tau
        P = np.zeros((len(prof), seg, 3))
        P[..., 0] = prof[:, 0:1] * np.sin(a)[None] * scale[0]
        P[..., 1] = prof[:, 1:2]
        P[..., 2] = prof[:, 0:1] * np.cos(a)[None] * scale[1]
        if wobble:
            P = wobble(P, a)
        if rot is not None:
            P = P @ rot.T
        self.grid(P + np.asarray(c), m, close_u=True, smooth=smooth, uv_scale=uv_scale)

    def tube(self, path, r, m, seg=8, closed=False, caps=True, flat=1.0, up=None):
        """A round tube along points. r: number or one per point. flat squashes it."""
        path = np.asarray(path, float)
        n = len(path)
        r = np.full(n, r) if np.isscalar(r) else np.asarray(r, float)
        if closed:
            t = np.roll(path, -1, 0) - np.roll(path, 1, 0)
        else:
            t = np.gradient(path, axis=0)
        t /= np.linalg.norm(t, axis=1, keepdims=True)
        side = np.zeros_like(path)
        ref = np.array([0, 1, 0.0]) if up is None else np.asarray(up, float)
        if abs(t[0] @ ref) > 0.95:
            ref = np.array([0, 0, 1.0])
        for i in range(n):
            s = np.cross(ref, t[i])
            s /= max(np.linalg.norm(s), 1e-9)
            side[i] = s
            if up is None:
                ref = np.cross(t[i], s)
        a = np.arange(seg) / seg * math.tau
        nn = np.cross(t, side)
        P = path[:, None] + r[:, None, None] * (np.cos(a)[None, :, None] * side[:, None] + flat * np.sin(a)[None, :, None] * nn[:, None])
        if closed:
            P = np.concatenate([P, P[:1]], 0)
        self.grid(P, m, close_u=True, uv_scale=(1, n / 4))
        if caps and not closed:
            for i, s in ((0, -1), (n - 1, 1)):
                self.ball(path[i], r[i] * 0.98, m, seg=seg, rings=max(4, seg // 2))

    def box(self, c, half, m, bevel=0.01, seg=2, rot=None):
        """Bevelled box in game space."""
        b2 = bmesh.new()
        bmesh.ops.create_cube(b2, size=2.0)
        h = np.asarray(half, float)
        for v in b2.verts:
            v.co = Vector((v.co.x * h[0], v.co.y * h[1], v.co.z * h[2]))
        bmesh.ops.bevel(b2, geom=list(b2.edges) + list(b2.verts), offset=bevel, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
        R = np.eye(3) if rot is None else rot
        self._merge(b2, R, c, m, True)

    def _merge(self, b2, R, c, m, smooth):
        s = self.slot(m)
        c = np.asarray(c, float)
        vm = {}
        for v in b2.verts:
            vm[v] = self.bm.verts.new(to_blender(R @ np.array(v.co) + c))
        for f in b2.faces:
            g = self.bm.faces.new([vm[v] for v in f.verts])
            g.material_index = s
            g.smooth = smooth
            for l in g.loops:
                p = l.vert.co
                l[self.uv].uv = (p.x * 2 + p.y, p.z * 2)
        b2.free()

    def faces(self, V, F, m, smooth=True, uvs=None):
        vs = [self.bm.verts.new(to_blender(np.asarray(v, float))) for v in V]
        s = self.slot(m)
        k = 0
        for f in F:
            g = self.bm.faces.new([vs[i] for i in f])
            g.material_index = s
            g.smooth = smooth
            for l in g.loops:
                if uvs is not None:
                    l[self.uv].uv = uvs[k]
                k += 1

    def obj(self, name, pivot, parent=None, weighted=True, sharp=40):
        d = Vector(to_blender(np.asarray(pivot, float)))
        for v in self.bm.verts:
            v.co -= d
        me = bpy.data.meshes.new(name)
        self.bm.normal_update()
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        me.set_sharp_from_angle(angle=math.radians(sharp))
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        place(o, pivot, parent)
        if weighted:
            w = o.modifiers.new("wn", "WEIGHTED_NORMAL")
            w.keep_sharp = True
        return o


def rot(x=0.0, y=0.0, z=0.0):
    """Game space rotation in degrees, applied z then x then y (Godot's order)."""
    x, y, z = map(math.radians, (x, y, z))
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    X = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Y = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Z = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Y @ X @ Z


# ---------------------------------------------------------------- cape: hangs from the collar, spread behind him
def cape(name, parent, pivot, m, trim, y_top, y_bot, r_top, r_bot, span, folds, ragged=0.0, trim_r=0.02, zc=0.0, lining=None):
    """uv.y: 0 at the shoulders, 1 at the hem: the cloth shader swings it by that."""
    b = Build()
    n, k = 15, 37
    P = np.zeros((n, k, 3))
    for i in range(n):
        t = i / (n - 1)
        for j in range(k):
            u = j / (k - 1) * 2 - 1
            a = math.pi + u * math.radians(span) * (1 - 0.10 * t)
            wave = math.cos(u * folds * math.pi) * (0.004 + 0.026 * t)
            r = r_top + (r_bot - r_top) * (0.45 * math.sin(t * math.pi / 2) + 0.55 * t * t) + wave
            y = y_top + (y_bot - y_top) * t - 0.03 * (1 - abs(u)) * (1 - t)
            if i == n - 1:
                y += ragged * (abs(math.sin(u * 23.0)) * 0.6 + abs(math.sin(u * 9.0 + 1)) * 0.4)
            P[i, j] = [math.sin(a) * r * 1.02, y, math.cos(a) * r * 0.92 + zc]
    out = P - np.array([0, 0, zc])
    nrm = out * [1, 0, 1]
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    b.grid(P, m, flip=True, uv_scale=(1, 1))
    b.grid(P - nrm * 0.012, lining or m, flip=False, uv_scale=(1, 1))
    if trim is not None:
        path = np.concatenate([P[:, 0], P[-1, 1:-1], P[::-1, -1]]) - np.concatenate([nrm[:, 0], nrm[-1, 1:-1], nrm[::-1, -1]]) * 0.006
        v = np.concatenate([np.arange(n) / (n - 1), np.ones(k - 2), np.arange(n)[::-1] / (n - 1)])
        n0 = len(b.bm.faces)
        b.tube(path, trim_r, trim, seg=8, caps=False)
        b.bm.faces.ensure_lookup_table()
        seg = 8
        for fi, f in enumerate(b.bm.faces[n0:]):          # the trim swings with the cloth it is sewn to
            row = fi // seg
            for q, l in enumerate(f.loops):
                l[b.uv].uv = (l[b.uv].uv.x, v[min(row + (1 if q in (2, 3) else 0), len(v) - 1)])
    b.obj(name, pivot, parent, weighted=False, sharp=80)


def tris(o):
    dg = bpy.context.evaluated_depsgraph_get()
    me = o.evaluated_get(dg).to_mesh()
    return sum(len(p.vertices) - 2 for p in me.polygons)


def export(path):
    total = 0
    for o in bpy.data.objects:
        if o.type == "MESH":
            t = tris(o)
            total += t
            print("  %-16s %5d tris" % (o.name, t))
    print("  total", total)
    for o in bpy.data.objects:
        if "pivot" in o:
            del o["pivot"]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True,
        export_animations=False, export_skins=False, export_morph=False, export_tangents=False)
    print("wrote", path)
