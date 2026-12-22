"""Shared modelling tools for make_nature.py.

Everything is authored in GODOT axes (x right, y up, z towards the camera) as numpy arrays and only
turned into Blender axes when an object is made. Each vertex carries:
  uv    texture position
  uv2   x = how much the wind may move it (0..1), y = ambient occlusion (1 = open sky)
  col   rgb tint (linear), a = leaf flutter (cards) or snow/moss permission (solid things)
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

UP = np.array([0.0, 1.0, 0.0])
TAU = math.tau


def nrm(a):
    a = np.asarray(a, float)
    return a / (np.linalg.norm(a, axis=-1, keepdims=True) + 1e-12)


def lerp(a, b, t):
    return a + (b - a) * t


def sstep(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lin(r, g, b):
    """0-255 sRGB to linear."""
    c = np.array([r, g, b], float) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def wob(p, scale, seed=0.0, octaves=3):
    """Smooth 3D noise in about -1..1 for many points."""
    p = np.asarray(p, float) * scale + seed * 17.31
    return np.array([noise.fractal(Vector(q), 0.9, 2.1, octaves, noise_basis="PERLIN_ORIGINAL") for q in p.reshape(-1, 3)]).reshape(p.shape[:-1])


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def rot_z(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def basis_to(d, roll=0.0):
    """Rotation whose +y looks along d."""
    y = nrm(d)
    h = np.array([0.0, 0.0, 1.0]) if abs(y[1]) > 0.94 else UP
    x = nrm(np.cross(y, h)) if abs(y[1]) <= 0.94 else nrm(np.cross(y, h))
    z = np.cross(x, y)
    c, s = math.cos(roll), math.sin(roll)
    x2, z2 = x * c + z * s, -x * s + z * c
    return np.stack([x2, y, z2], 1)


# ------------------------------------------------------------------ the mesh collector

class Part:
    def __init__(self):
        self.v, self.n, self.uv, self.uv2, self.c, self.f, self.m = [], [], [], [], [], [], []
        self.mats = []
        self.count = 0

    def add(self, v, f, mat, n=None, uv=None, col=(1, 1, 1), a=1.0, sway=0.0, ao=1.0, angle=40.0):
        """v (n, 3), f triangles (k, 3). Without normals they are smoothed up to `angle` degrees."""
        v = np.asarray(v, float)
        f = np.asarray(f, int)
        k = len(v)
        full = lambda q, w: np.broadcast_to(np.asarray(q, float).reshape(-1, w) if np.ndim(q) > 0 else np.full((1, w), float(q)), (k, w)).copy()
        uv = full(0.0, 2) if uv is None else np.asarray(uv, float)
        col = full(col, 3)
        a, sway, ao = full(a, 1), full(sway, 1), full(ao, 1)
        if n is None:
            v, f, n, idx = split_normals(v, f, angle)
            uv, col, a, sway, ao = uv[idx], col[idx], a[idx], sway[idx], ao[idx]
        if mat not in self.mats:
            self.mats.append(mat)
        self.v.append(v)
        self.n.append(np.asarray(n, float))
        self.uv.append(uv)
        self.uv2.append(np.concatenate([sway, ao], 1))
        self.c.append(np.concatenate([col, a], 1))
        self.f.append(f + self.count)
        self.m.append(np.full(len(f), self.mats.index(mat)))
        self.count += len(v)

    def data(self):
        return [np.concatenate(q) for q in (self.v, self.n, self.uv, self.uv2, self.c, self.f, self.m)]

    def merge(self, other, M=None, t=(0, 0, 0), s=1.0):
        """Put a copy of another part in here, turned by M, scaled by s and moved by t."""
        v, n, uv, uv2, c, f, m = other.data()
        M = np.eye(3) if M is None else M
        v = v * s @ M.T + np.asarray(t, float)
        n = n @ M.T
        for i, name in enumerate(other.mats):
            sel = m == i
            if not sel.any():
                continue
            used, inv = np.unique(f[sel], return_inverse=True)
            self.add(v[used], inv.reshape(-1, 3), name, n[used], uv[used], c[used, :3], c[used, 3:], uv2[used, :1], uv2[used, 1:])

    def tris(self):
        return sum(len(q) for q in self.f)

    def shade(self, rays=40, reach=2.5, floor=True, mats=None, strength=1.0, low=0.12, seed=3):
        """Bakes ambient occlusion into uv2.y by shooting rays at the model itself."""
        v, n, _uv, uv2, _c, f, m = self.data()
        bvh = BVHTree.FromPolygons([Vector(q) for q in v], [tuple(int(j) for j in q) for q in f])
        r = np.random.default_rng(seed)
        d = nrm(r.normal(size=(rays, 3)))
        sel = np.zeros(len(v), bool)
        for i, name in enumerate(self.mats):
            if mats is None or name in mats:
                sel[np.unique(f[m == i])] = True
        cache = {}
        ao = np.ones(len(v))
        for i in np.nonzero(sel)[0]:
            key = tuple(np.round(np.concatenate([v[i], n[i] * 2]), 2))
            if key in cache:
                ao[i] = cache[key]
                continue
            q = nrm(d + n[i] * 1.02)
            o = Vector(v[i] + n[i] * 0.015 * max(reach, 0.4))
            open_ = 0.0
            for w in q:
                hit = bvh.ray_cast(o, Vector(w), reach)[3]
                lim = reach if hit is None else hit
                if floor and w[1] < -1e-3:
                    lim = min(lim, max(o.y, 0) / -w[1])
                open_ += min(1.0, lim / reach) ** 0.7
            cache[key] = open_ / rays
            ao[i] = cache[key]
        ao = np.clip(1 - (1 - ao) * strength, low, 1)
        at = 0
        for q in self.uv2:
            s2 = sel[at:at + len(q)]
            q[s2, 1] *= ao[at:at + len(q)][s2]
            at += len(q)

    def under(self, blobs, r, mats, dens=1.1):
        """Things inside a leaf crown get its shade."""
        for i, q in enumerate(self.uv2):
            if self.mats[self.m[i][0]] in mats:
                q[:, 1] *= np.clip(0.18 + sky_open(self.v[i], blobs, r, 16, dens), 0, 1)

    def warp(self, fn):
        """Move every vertex (normals are kept)."""
        for i in range(len(self.v)):
            self.v[i] = fn(self.v[i])


def split_normals(v, f, angle):
    """Smooth shading that breaks at sharp edges; returns split vertices."""
    p0, p1, p2 = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    fn = np.cross(p1 - p0, p2 - p0)
    keep = np.linalg.norm(fn, axis=1) > 1e-10
    f, fn = f[keep], fn[keep]
    area = np.linalg.norm(fn, axis=1)
    fu = fn / area[:, None]
    _u, pid = np.unique(np.round(v, 4), axis=0, return_inverse=True)
    pid = pid.reshape(-1)
    corner = pid[f]                                    # (k, 3)
    order = np.argsort(corner.ravel(), kind="stable")
    faces = order // 3
    keys = corner.ravel()[order]
    start = np.searchsorted(keys, np.arange(keys.max() + 2))
    cosA = math.cos(math.radians(angle))
    out = np.zeros((len(f), 3, 3))
    for p in range(len(start) - 1):
        a, b = start[p], start[p + 1]
        if a == b:
            continue
        g = faces[a:b]
        w = (fu[g] @ fu[g].T) >= cosA
        nn = w.astype(float) @ (fu[g] * area[g][:, None])
        out[g, order[a:b] % 3] = nn
    out = nrm(out)
    flat = np.concatenate([f.reshape(-1, 1), np.round(out.reshape(-1, 3) * 200)], 1)
    _q, first, inv = np.unique(flat, axis=0, return_index=True, return_inverse=True)
    idx = f.reshape(-1)[first]
    return v[idx], inv.reshape(-1, 3), out.reshape(-1, 3)[first], idx


def make_object(name, part, coll=None):
    v, n, uv, uv2, c, f, m = part.data()
    me = bpy.data.meshes.new(name)
    me.from_pydata(np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).tolist(), [], f.tolist())
    for mat in part.mats:
        me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
    me.polygons.foreach_set("material_index", m.astype(np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(f), bool))
    loops = f.ravel()
    lay = me.uv_layers.new(name="UVMap")
    lay.data.foreach_set("uv", np.stack([uv[loops, 0], 1 - uv[loops, 1]], 1).ravel())
    lay = me.uv_layers.new(name="UV2")
    lay.data.foreach_set("uv", np.stack([uv2[loops, 0], 1 - uv2[loops, 1]], 1).ravel())
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", np.clip(c, 0, 1).ravel())
    me.color_attributes.active_color = ca
    me.uv_layers.active_index = 0
    me.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1).tolist())
    ob = bpy.data.objects.new(name, me)
    (coll or bpy.context.scene.collection).objects.link(ob)
    return ob


def export(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_normals=True,
                              export_tangents=False, export_texcoords=True, export_animations=False, export_skins=False,
                              export_morph=False, export_cameras=False, export_lights=False, export_extras=False)


# ------------------------------------------------------------------ shapes

def grid_faces(rows, cols, flip=False):
    """Triangles for a rows x cols grid of vertices."""
    i = np.arange((rows - 1) * cols).reshape(rows - 1, cols)[:, :-1].ravel()
    a, b, c, d = i, i + 1, i + cols, i + cols + 1
    f = np.concatenate([np.stack([a, c, b], 1), np.stack([b, c, d], 1)])
    return f[:, ::-1] if flip else f


def bezier(p, n):
    """Points on a Bezier curve through any number of control points."""
    p = np.asarray(p, float)
    t = np.linspace(0, 1, n)[:, None]
    k = len(p) - 1
    return sum(math.comb(k, i) * (1 - t) ** (k - i) * t ** i * p[i] for i in range(k + 1))


def smooth_path(p, n):
    """Catmull-Rom through all points."""
    p = np.asarray(p, float)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for x in np.linspace(0, len(p) - 1 - 1e-6, n):
        i = int(x)
        t = x - i
        a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


def frames(path):
    """Tangent and two side axes that do not twist."""
    t = nrm(np.gradient(path, axis=0))
    ref = np.array([0.0, 0.0, 1.0]) if abs(t[0][2]) < 0.9 else np.array([1.0, 0.0, 0.0])
    a = nrm(np.cross(ref, t[0]))
    A = [a]
    for i in range(1, len(path)):
        a = nrm(A[-1] - t[i] * np.dot(A[-1], t[i]))
        A.append(a)
    A = np.array(A)
    return t, A, np.cross(t, A)


def tube(part, path, radius, sides, mat, uscale=1.0, vscale=1.0, col=(1, 1, 1), sway=0.0, mod=None, cap=True, a=1.0, ao=1.0, angle=60.0, squash=1.0, voff=0.0):
    """A bent pipe. mod(angle, t) multiplies the radius. uscale = texture repeats around."""
    path = np.asarray(path, float)
    k = len(path)
    radius = np.broadcast_to(radius, (k,)).astype(float)
    _t, A, B = frames(path)
    th = np.linspace(0, TAU, sides + 1)
    seg = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    tt = seg / seg[-1]
    m = np.ones((k, sides + 1)) if mod is None else np.array([[mod(q % TAU, s) for q in th] for s in tt])
    rr = radius[:, None] * m
    v = path[:, None] + (A[:, None] * np.cos(th)[None, :, None] + B[:, None] * np.sin(th)[None, :, None] * squash) * rr[..., None]
    uv = np.stack(np.broadcast_arrays(th[None] / TAU * uscale, voff - (seg / vscale)[:, None]), -1)
    f = grid_faces(k, sides + 1, flip=True)
    v, uv = v.reshape(-1, 3), uv.reshape(-1, 2)
    rep = lambda q, w: np.repeat(np.broadcast_to(np.asarray(q, float).reshape(-1, w), (k, w)), sides + 1, 0)
    sw, cc, aa = rep(sway, 1), rep(col, 3), rep(ao, 1)
    if cap and radius[-1] > 1e-3:
        tip = path[-1] + _t[-1] * radius[-1] * 0.55
        c = len(v)
        base = (k - 1) * (sides + 1)
        v = np.vstack([v, tip])
        uv = np.vstack([uv, uv[base] + [uscale * 0.5, -radius[-1] / vscale]])
        f = np.vstack([f, [[base + j, base + j + 1, c] for j in range(sides)]])
        sw, cc, aa = np.vstack([sw, sw[-1:]]), np.vstack([cc, cc[-1:]]), np.vstack([aa, aa[-1:]])
    part.add(v, f, mat, None, uv, cc, a, sw, aa, angle)


def ico(sub):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    v = np.array([q.co[:] for q in bm.verts])
    f = np.array([[q.index for q in p.verts] for p in bm.faces])
    bm.free()
    return v, f


def ball(part, c, r, mat, sub=2, col=(1, 1, 1), M=None, fn=None, **kw):
    """An ellipsoid; r is a number or three."""
    v, f = ico(sub)
    if fn is not None:
        v = fn(v)
    v = v * np.asarray(r, float)
    if M is not None:
        v = v @ M.T
    part.add(v + np.asarray(c, float), f, mat, None, v[:, :2] * 0.5, col, angle=180, **kw)


def lathe(part, profile, sides, mat, col=(1, 1, 1), c=(0, 0, 0), angle=35.0, uscale=1.0, vscale=1.0, fn=None, turn=0.0, M=None, **kw):
    """profile: list of (radius, height) from bottom to top."""
    pr = np.asarray(profile, float)
    k = len(pr)
    th = np.linspace(0, TAU, sides + 1) + turn
    v = np.stack([np.outer(pr[:, 0], np.sin(th)), np.repeat(pr[:, 1:2], sides + 1, 1), np.outer(pr[:, 0], np.cos(th))], -1)
    seg = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))])
    uv = np.stack(np.broadcast_arrays(((th - turn) / TAU * uscale)[None], (-seg / vscale)[:, None]), -1)
    v = v.reshape(-1, 3)
    if fn is not None:
        v = fn(v)
    if M is not None:
        v = v @ np.asarray(M).T
    part.add(v + np.asarray(c, float), grid_faces(k, sides + 1, flip=True), mat, None, uv.reshape(-1, 2), col, angle=angle, **kw)


_boxes = {}


def bevel_box(size, bevel, seg=1):
    key = (tuple(np.round(size, 4)), round(bevel, 4), seg)
    if key not in _boxes:
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
        if bevel > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=seg, profile=0.6, affect="EDGES", clamp_overlap=True)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.verts.index_update()
        v = np.array([q.co[:] for q in bm.verts])
        f = np.array([[q.index for q in p.verts] for p in bm.faces])
        bm.free()
        _boxes[key] = (v, f)
    return _boxes[key]


def box(part, c, size, mat, bevel=0.03, col=(1, 1, 1), M=None, seg=1, uv_per=1.0, uv_turn=False, jag=0.0, seed=0, **kw):
    """A bevelled block centred at c. UVs are box-projected, uv_per units per texture repeat."""
    v, f = bevel_box(size, bevel, seg)
    v = v.copy()
    if jag:
        v += np.random.default_rng(seed).normal(0, jag, v.shape)
    p = Part()
    p.add(v, f, mat, None, None, col, angle=50, **kw)
    n = p.n[0]
    q = p.v[0]
    ax = np.abs(n)
    off = np.random.default_rng(seed + 9).random(2)
    x = np.where((ax[:, 0] > ax[:, 1]) & (ax[:, 0] >= ax[:, 2]), q[:, 2], q[:, 0])
    y = np.where((ax[:, 1] >= ax[:, 0]) & (ax[:, 1] >= ax[:, 2]), q[:, 2], -q[:, 1])
    p.uv[0] = np.stack([y, x] if uv_turn else [x, y], 1) / uv_per + off
    M = np.eye(3) if M is None else np.asarray(M)
    part.merge(p, M, c)


def outline(part, pts, depth, mat, z=0.0, col=(1, 1, 1), bevel=0.0, uv_per=1.0, c=(0, 0, 0), M=None, **kw):
    """A flat shape in the x/y plane (counter-clockwise, may have a hole-free concave outline), extruded back by depth."""
    bm = bmesh.new()
    vs = [bm.verts.new((p[0], p[1], 0)) for p in pts]
    face = bm.faces.new(vs)
    bm.normal_update()
    if face.normal.z < 0:
        face.normal_flip()
    got = bmesh.ops.extrude_face_region(bm, geom=[face])
    top = [q for q in got["geom"] if isinstance(q, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=top, vec=(0, 0, depth))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0:
        rim = [e for e in bm.edges if all(abs(q.co.z - depth) < 1e-5 for q in e.verts)]
        bmesh.ops.bevel(bm, geom=rim, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.verts.index_update()
    v = np.array([q.co[:] for q in bm.verts])
    f = np.array([[q.index for q in p.verts] for p in bm.faces])
    bm.free()
    v[:, 2] += z - depth
    uv = np.stack([v[:, 0] + v[:, 2], -v[:, 1]], 1) / uv_per
    if M is not None:
        v = v @ np.asarray(M).T
    part.add(v + np.asarray(c, float), f, mat, None, uv, col, angle=40, **kw)


def blob_mesh(shapes, voxel=0.05, tris=600, smooth=2):
    """Melts several (v, f) solids into one clay-like skin (voxel remesh), then thins it out."""
    vs, fs, at = [], [], 0
    for v, f in shapes:
        vs.append(v)
        fs.append(np.asarray(f) + at)
        at += len(v)
    me = bpy.data.meshes.new("tmp")
    me.from_pydata(np.concatenate(vs).tolist(), [], np.concatenate(fs).tolist())
    ob = bpy.data.objects.new("tmp", me)
    bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new("r", "REMESH")
    m.mode = "VOXEL"
    m.voxel_size = voxel
    if smooth:
        s = ob.modifiers.new("s", "SMOOTH")
        s.factor = 0.5
        s.iterations = smooth
    t = ob.modifiers.new("t", "TRIANGULATE")
    dg = bpy.context.evaluated_depsgraph_get()
    n = len(ob.evaluated_get(dg).data.polygons)
    d = ob.modifiers.new("d", "DECIMATE")
    d.ratio = min(1.0, tris / max(n, 1))
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg).to_mesh()
    ev.calc_loop_triangles()
    v = np.array([q.co[:] for q in ev.vertices])
    f = np.array([q.vertices[:] for q in ev.loop_triangles])
    ob.evaluated_get(dg).to_mesh_clear()
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return v, f


def ell(c, r, M=None, sub=3):
    """An ellipsoid for blob_mesh."""
    v, f = ico(sub)
    v = v * np.asarray(r, float)
    if M is not None:
        v = v @ np.asarray(M).T
    return v + np.asarray(c, float), f


def limb(a, b, ra, rb, n=7):
    """A chain of balls between two points, for blob_mesh."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    return [ell(lerp(a, b, t), lerp(ra, rb, t), sub=2) for t in np.linspace(0, 1, n)]


def decimate(v, f, tris):
    me = bpy.data.meshes.new("tmp")
    me.from_pydata(v.tolist(), [], f.tolist())
    ob = bpy.data.objects.new("tmp", me)
    bpy.context.scene.collection.objects.link(ob)
    d = ob.modifiers.new("d", "DECIMATE")
    d.ratio = min(1.0, tris / len(f))
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg).to_mesh()
    ev.calc_loop_triangles()
    v = np.array([q.co[:] for q in ev.vertices])
    f = np.array([q.vertices[:] for q in ev.loop_triangles])
    ob.evaluated_get(dg).to_mesh_clear()
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return v, f


def rock_shape(seed, size, sub=4, cuts=14, rough=0.06, tris=400, flat=0.0, sink=0.16, depth=(0.72, 0.95)):
    """A boulder: a ball cut by random planes, roughened, thinned, sitting on y = 0."""
    r = np.random.default_rng(seed)
    v, f = ico(sub)
    v = v * (1 + 0.16 * wob(v, 0.9, seed)[:, None])
    dirs = nrm(r.normal(size=(cuts, 3)) * [1, 0.8, 1])
    for d in dirs:
        lim = r.uniform(*depth)
        over = np.maximum(v @ d - lim, 0)
        v = v - np.outer(over * 0.94, d)
    if flat:
        v[:, 1] = np.where(v[:, 1] > flat, flat + (v[:, 1] - flat) * 0.12, v[:, 1])
    v = v * (1 + rough * wob(v, 2.6, seed + 5, 4)[:, None])
    low = np.clip(-v[:, 1], 0, 1)                          # stand broad on the ground, not on a point
    ax = nrm(v * [1, 0, 1])
    v = v + ax * (np.minimum(low * 0.55, 0.42) * np.linalg.norm(v * [1, 0, 1], axis=1) ** 0.5)[:, None]
    v[:, 1] = np.where(v[:, 1] < 0, v[:, 1] * 0.62, v[:, 1])
    v = v * np.asarray(size, float)
    lo = v[:, 1].min()
    v[:, 1] -= lo + sink * size[1]
    v[:, 1] = np.where(v[:, 1] < 0, v[:, 1] * 0.25, v[:, 1])
    return decimate(v, f, tris)


# ------------------------------------------------------------------ leaf crowns

# atlas cells in leaves.png: (u0, v0, u1, v1), top-left origin
CELL = {"oak": (0.0, 0.0, 0.5, 0.5), "oak2": (0.5, 0.0, 1.0, 0.5), "birch": (0.0, 0.5, 0.5, 1.0), "bush": (0.5, 0.5, 1.0, 1.0)}


def sky_open(p, blobs, r, rays=28, dens=1.1):
    """How much sky reaches points inside a cloud of ellipsoid leaf blobs."""
    C = np.array([b[0] for b in blobs])
    R = np.array([b[1] for b in blobs])
    d = nrm(r.normal(size=(rays, 3)) + [0, 0.75, 0])
    tot = np.zeros(len(p))
    for w in d:
        o = (p[:, None] - C[None]) / R[None]
        q = w[None] / R
        A = (q * q).sum(-1)
        B = (o * q[None]).sum(-1)
        D = B * B - A * ((o * o).sum(-1) - 1)
        s = np.sqrt(np.maximum(D, 0))
        t0, t1 = np.maximum((-B - s) / A, 0), np.maximum((-B + s) / A, 0)
        tot += np.exp(-dens * ((t1 - t0) * (D > 0)).sum(1))
    return tot / rays


def crown(part, blobs, count, size, cells, r, mat="leaf", core=(0, 0, 0), inner=0.72, tilt=0.5, under=0.35, sway=(0.35, 1.0), tint=0.10, cup=0.16, blend=0.45, lift=0.18, dens=1.1, warm=1.0, droop=0.0):
    """Covers a cloud of ellipsoids [(centre, radii)] with leaf cards whose normals point out of the crown."""
    C = np.array([b[0] for b in blobs], float)
    R = np.array([b[1] for b in blobs], float)
    core = np.asarray(core, float)
    span = np.linalg.norm(C - core, axis=1).max() + R.max()
    area = (R[:, 0] * R[:, 1] + R[:, 0] * R[:, 2] + R[:, 1] * R[:, 2])
    pts = []
    guard = 0
    while len(pts) < count and guard < count * 60:
        guard += 1
        i = r.choice(len(C), p=area / area.sum())
        d = nrm(r.normal(size=3))
        if d[1] < -0.35 and r.random() > under:
            continue
        p = C[i] + d * R[i] * r.uniform(0.80, 1.0)
        q = np.linalg.norm((p - C) / R, axis=1)
        q[i] = 9
        if q.min() < inner:
            continue
        if any(np.sum((p - o[0]) ** 2) < (size * 0.20) ** 2 for o in pts[-90:]):       # not on top of each other
            continue
        pts.append((p, d, i))
    V, N, UV, Fc, SW, AL, TI = [], [], [], [], [], [], []
    for j, (p, d, i) in enumerate(pts):
        out = nrm(d * R[i][::-1].mean() / R[i])
        fn = nrm(out + r.normal(0, tilt, 3) + UP * 0.22)
        M = basis_to(fn, r.random() * TAU)
        s = size * r.uniform(0.78, 1.22) * 0.5
        quad = np.array([[-1, 0, -1], [1, 0, -1], [1, 0, 1], [-1, 0, 1], [0, 0, 0]], float) * s
        quad[:4, 1] -= cup * s * 2
        v = quad @ M.T + p
        if droop:
            v[:, 1] -= droop * np.linalg.norm(quad[:, [0, 2]], axis=1)
        n1 = nrm((v - C[i]) / R[i])
        n2 = nrm(v - core)
        n = nrm(n1 * (1 - blend) + n2 * blend + UP * lift)
        u0, v0, u1, v1 = CELL[cells[r.integers(len(cells))]]
        uv = np.array([[u0, v0], [u1, v0], [u1, v1], [u0, v1], [(u0 + u1) / 2, (v0 + v1) / 2]])
        k = j * 5
        V.append(v)
        N.append(n)
        UV.append(uv)
        up = fn[1] >= -2
        Fc += [[k + a, k + 4, k + b] if up else [k + b, k + 4, k + a] for a, b in ((0, 1), (1, 2), (2, 3), (3, 0))]
        w = lerp(sway[0], sway[1], min(1, np.linalg.norm(p - core) / span))
        SW.append(np.full((5, 1), w))
        AL.append(np.array([[1], [1], [1], [1], [0.25]], float))
        g = r.normal(0, tint)
        hue = r.normal(0, tint * 0.6)
        TI.append(np.repeat([[1 + g + hue * 0.9, 1 + g, 1 + g - hue]], 5, 0))
    V, N, UV, SW, AL, TI = (np.concatenate(q) for q in (V, N, UV, SW, AL, TI))
    ao = sky_open(V, blobs, r, dens=dens)
    ao = np.clip((ao - 0.05) / 0.62, 0, 1)
    # sunlit outer leaves are warmer and lighter, buried ones bluish and dark
    sun = ao[:, None]
    TI = TI * lerp(np.array([0.62, 0.74, 0.80]), np.array([1.06, 1.02, 0.86]) if warm else np.ones(3), sun)
    part.add(V, np.array(Fc), mat, N, UV, np.clip(TI * 0.86, 0, 1), AL, SW, np.clip(0.22 + 0.78 * ao, 0, 1)[:, None])
    return len(pts)
