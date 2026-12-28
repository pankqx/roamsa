"""ROAMSA modelling kit.

Everything is authored in game space: Y up, metres, facing +Z, origin on the ground.
A Model is a list of painted parts. Each corner carries a colour, a paint kind (UV.x) and a parameter (UV.y).
"""
import math, random
import bpy  # must come before bmesh when Blender runs as a module
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

MATTE, GLOSS, WINDOW, LAMP, NEON, LEAF, CLOTH, ROAD, DECAL, PAVING, GRASS, SAND = range(12)
UP = (0, 1, 0)

# While FAR is on, every part comes out plain: no rounded edges, fewer sides, and nothing smaller than SPECK metres.
# The same building functions then give the light version that is drawn from a distance and that casts the shadows.
FAR = False
SPECK = 0.55


class far_away:
    def __enter__(self): globals()["FAR"] = True
    def __exit__(self, *a): globals()["FAR"] = False


def fewer(n, least=6): return max(least, n // 2) if FAR else n


def rgb(c):
    if isinstance(c, str):
        c = c.lstrip("#")
        return tuple(int(c[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return tuple(c[:3])


def mix(a, b, t):
    a, b = rgb(a), rgb(b)
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def shade(c, k):
    """k < 1 darkens towards a cool shadow, k > 1 lightens towards warm light."""
    c = rgb(c)
    if k < 1:
        return tuple(max(0, v * (k + (1 - k) * w)) for v, w in zip(c, (0.0, 0.03, 0.14)))
    return tuple(min(1, v + (w - v) * (k - 1)) for v, w in zip(c, (1.0, 0.97, 0.88)))


# The travel poster is printed in few colours. Every paint leans towards the nearest one, and greys become cream or slate.
# The same table is in game/characters/avatar.gdshader, for clothes.
POSTER_AT = (0, 24, 44, 105, 168, 208, 256, 330, 360)
POSTER_TO = np.array(((.72, .29, .21), (.86, .54, .34), (.92, .75, .45), (.47, .54, .30), (.25, .52, .50), (.42, .60, .67), (.66, .54, .56), (.84, .50, .43), (.72, .29, .21)))


def poster(col):
    """Repaint an (n, 3) array of colours, 0 to 1."""
    hi, lo = col.max(1), col.min(1); d = hi - lo; k = np.maximum(d, 1e-6); r, g, b = col.T
    hue = np.where(d < 1e-3, 0, np.where(hi == r, ((g - b) / k) % 6, np.where(hi == g, (b - r) / k + 2, (r - g) / k + 4))) * 60
    full = np.stack([np.interp(hue, POSTER_AT, POSTER_TO[:, i]) for i in range(3)], 1); h = hi[:, None]
    grey = np.array((.10, .13, .14)) + (np.array((.94, .88, .75)) - np.array((.10, .13, .14))) * h
    dark = full * np.array((.30, .34, .38)); strong = dark + (full * 1.10 - dark) * h ** 1.5
    t = np.clip((d / np.maximum(hi, 1e-3) - .04) / .58, 0, 1)[:, None]; t = t * t * (3 - 2 * t)
    return np.clip(grey + (strong - grey) * t, 0, 1)


def rot(ax=0, ay=0, az=0):
    return Matrix.Rotation(math.radians(ay), 3, 'Y') @ Matrix.Rotation(math.radians(ax), 3, 'X') @ Matrix.Rotation(math.radians(az), 3, 'Z')


class Model:
    def __init__(self, name):
        self.name = name
        self.v, self.f, self.col, self.kind, self.par, self.wts = [], [], [], [], [], []
        self.cloth = None     # set to [] to record garment coordinates (UV2, centimetres)
        self.stack = [Matrix.Identity(4)]
        self.skin = None      # current skin function: pos -> {bone: weight}
        self.shapes = {}      # shape key name -> {vertex index: offset}

    # ---- transform stack -------------------------------------------------
    def push(self, pos=(0, 0, 0), ry=0, rx=0, rz=0, s=1):
        s = (s, s, s) if not isinstance(s, (tuple, list)) else s
        m = Matrix.Translation(pos) @ rot(rx, ry, rz).to_4x4() @ Matrix.Diagonal((*s, 1))
        self.stack.append(self.stack[-1] @ m)
        return self

    def pop(self):
        self.stack.pop()

    def __enter__(self): return self
    def __exit__(self, *a): self.pop()

    # ---- core ------------------------------------------------------------
    def add(self, verts, faces, color, kind=MATTE, par=0.0, grad=0.10, flip=False, uv2=None):
        """color/par may be a value or a function of the local vertex position."""
        m = self.stack[-1]
        if m.to_3x3().determinant() < 0: flip = not flip
        base = len(self.v)
        if FAR:
            q = [m @ Vector(p) for p in verts]
            size = sorted(max(p[a] for p in q) - min(p[a] for p in q) for a in range(3))
            if size[2] < SPECK or (size[1] < .17 and size[2] < 2.4): return range(base, base)  # specks, and thin rods
        ys = [p[1] for p in verts]
        lo, hi = min(ys), max(ys)
        span = max(hi - lo, 1e-6)
        for n_, p in enumerate(verts):
            if self.cloth is not None:
                q = m @ Vector(p); self.cloth.append(uv2[n_] if uv2 else (math.atan2(q.x, q.z) * math.hypot(q.x, q.z) * 100, q.y * 100))
            c = color(p) if callable(color) else color
            t = (p[1] - lo) / span
            if grad: c = shade(c, 1 - grad + 2 * grad * t * 0.8)
            self.v.append(m @ Vector(p))
            self.col.append(rgb(c))
            self.kind.append(kind)
            self.par.append(par(p) if callable(par) else par)
            self.wts.append(self.skin(m @ Vector(p)) if self.skin else None)
        for f in faces:
            f = [base + i for i in f]
            self.f.append(f[::-1] if flip else f)
        return range(base, len(self.v))

    def from_bm(self, bm, color, **kw):
        bm.verts.ensure_lookup_table(); bm.verts.index_update()
        vs = [tuple(v.co) for v in bm.verts]
        fs = [[v.index for v in f.verts] for f in bm.faces]
        bm.free()
        return self.add(vs, fs, color, **kw)

    # ---- solids ----------------------------------------------------------
    def box(self, pos, size, color, bevel=0.06, seg=2, **kw):
        """Rounded box. pos is the centre of the BASE."""
        x, y, z = pos; w, h, d = size
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts: v.co = Vector((v.co.x * w, v.co.y * h, v.co.z * d))
        b = min(bevel, w * .49, h * .49, d * .49)
        if b > 0.002 and not FAR:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=seg, profile=0.5, affect='EDGES', clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if FAR and sorted(size)[1] < .17: bmesh.ops.delete(bm, geom=sorted(bm.faces, key=lambda f: f.calc_area())[:2], context='FACES_ONLY')
        for v in bm.verts: v.co += Vector((x, y + h / 2, z))
        return self.from_bm(bm, color, **kw)

    def lathe(self, pos, profile, color, segs=16, squash=1.0, arc=360, **kw):
        """Spin [(radius, y), ...] around Y. Closed at the ends when radius > 0."""
        x, y, z = pos; vs, fs = [], []
        if FAR:
            widest = max(r for r, _ in profile); segs = fewer(segs, 5 if widest < .45 else 7)
            if widest < .45: profile = [(widest * .8, profile[0][1]), (widest * .8, profile[-1][1])]
            elif len(profile) > 4: profile = profile[:1] + profile[1:-1][::2] + profile[-1:]
        n = segs
        for r, h in profile:
            for i in range(n):
                a = math.tau * i / n * arc / 360
                vs.append((x + math.sin(a) * r, y + h, z + math.cos(a) * r * squash))
        for j in range(len(profile) - 1):
            for i in range(n if arc == 360 else n - 1):
                a, b = j * n + i, j * n + (i + 1) % n
                r0, r1 = profile[j][0], profile[j + 1][0]
                if r0 < 1e-5: fs.append([a, b + n, a + n])
                elif r1 < 1e-5: fs.append([a, b, a + n])
                else: fs.append([a, b, b + n, a + n])
        if profile[0][0] > 1e-5: fs.append(list(range(n))[::-1])
        if profile[-1][0] > 1e-5: fs.append([(len(profile) - 1) * n + i for i in range(n)])
        return self.add(vs, fs, color, **kw)

    def cyl(self, pos, r, h, color, r2=None, segs=14, bevel=0.04, **kw):
        r2 = r if r2 is None else r2
        b = min(bevel, r * .45, max(r2, .01) * .45, h * .45)
        p = [(r, 0), (r2, h)] if FAR else [(r - b, 0), (r - b * .3, b * .3), (r, b), (r2, h - b), (r2 - b * .3, h - b * .3), (r2 - b, h)]
        return self.lathe(pos, p, color, segs=segs, **kw)

    def ball(self, pos, r, color, segs=14, rings=9, **kw):
        segs, rings = fewer(segs), fewer(rings, 4)
        rx, ry, rz = (r, r, r) if not isinstance(r, (tuple, list)) else r
        x, y, z = pos; vs, fs = [(x, y - ry, z)], []
        for j in range(1, rings):
            t = math.pi * j / rings
            for i in range(segs):
                a = math.tau * i / segs
                vs.append((x + math.sin(t) * math.sin(a) * rx, y - math.cos(t) * ry, z + math.sin(t) * math.cos(a) * rz))
        vs.append((x, y + ry, z)); top = len(vs) - 1
        for i in range(segs):
            k = (i + 1) % segs
            fs.append([0, 1 + k, 1 + i])
            for j in range(rings - 2):
                a = 1 + j * segs
                fs.append([a + i, a + k, a + k + segs, a + i + segs])
            a = 1 + (rings - 2) * segs
            fs.append([a + i, a + k, top])
        return self.add(vs, fs, color, **kw)

    def blob(self, pos, r, color, seed=0, rough=.16, sub=2, **kw):
        """Lumpy sphere for leaves, clouds and rocks."""
        rx, ry, rz = (r, r, r) if not isinstance(r, (tuple, list)) else r
        rnd = random.Random(seed)
        k = [Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))).normalized() for _ in range(9)]
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=max(1, sub - 1) if FAR else sub, radius=1)
        for v in bm.verts:
            n = v.co.normalized()
            d = 1 + rough * (max(n.dot(q) for q in k) - .72) * 2.2
            v.co = Vector((pos[0] + n.x * rx * d, pos[1] + n.y * ry * d, pos[2] + n.z * rz * d))
        return self.from_bm(bm, color, **kw)

    def prism(self, poly, depth, color, pos=(0, 0, 0), bevel=0.0, seg=2, **kw):
        """Extrude a 2D outline (x, y) along +Z from pos.z. Bevels the front rim."""
        bm = bmesh.new()
        back = [bm.verts.new((x + pos[0], y + pos[1], pos[2])) for x, y in poly]
        front = [bm.verts.new((x + pos[0], y + pos[1], pos[2] + depth)) for x, y in poly]
        n = len(poly)
        ff = bm.faces.new(front)
        if FAR and depth < .06: return self.from_bm(bm, color, **kw)  # a pane: only its face can be seen
        bm.faces.new(back[::-1])
        for i in range(n):
            bm.faces.new([back[i], back[(i + 1) % n], front[(i + 1) % n], front[i]])
        if bevel > 0 and not FAR:
            bmesh.ops.bevel(bm, geom=list(ff.edges), offset=min(bevel, depth * .9), segments=seg, profile=.5, affect='EDGES', clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.from_bm(bm, color, **kw)

    def slab(self, poly, h, color, y=0.0, bevel=0.0, **kw):
        """Extrude a ground outline (x, z) upwards."""
        bm = bmesh.new()
        lo = [bm.verts.new((x, y, z)) for x, z in poly]
        hi = [bm.verts.new((x, y + h, z)) for x, z in poly]
        n = len(poly)
        bm.faces.new(lo[::-1]); ff = bm.faces.new(hi)
        for i in range(n): bm.faces.new([lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]])
        if bevel > 0 and not FAR:
            bmesh.ops.bevel(bm, geom=list(ff.edges), offset=min(bevel, h * .9), segments=2, profile=.5, affect='EDGES', clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.from_bm(bm, color, **kw)

    def flat(self, poly, y, color, grad=0, **kw):
        """A painted shape lying on the ground, facing up."""
        a = sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))
        p = poly if a < 0 else poly[::-1]
        return self.add([(x, y, z) for x, z in p], [list(range(len(p)))], color, grad=grad, **kw)

    def ring(self, r0, r1, y, color, segs=48, a0=0, a1=360, grad=0, **kw):
        vs, fs = [], []; segs = fewer(segs, 8)
        full = abs(a1 - a0) >= 360
        n = segs if full else segs + 1
        for i in range(n):
            a = math.radians(a0 + (a1 - a0) * i / segs)
            vs += [(math.sin(a) * r0, y, math.cos(a) * r0), (math.sin(a) * r1, y, math.cos(a) * r1)]
        for i in range(segs):
            j = (i + 1) % n
            fs.append([2 * i, 2 * i + 1, 2 * j + 1, 2 * j])
        return self.add(vs, fs, color, grad=grad, **kw)

    def quad(self, a, b, c, d, color, **kw):
        kw.setdefault("grad", 0)
        return self.add([a, b, c, d], [[0, 1, 2, 3]], color, **kw)

    def tube(self, path, r, color, segs=8, closed=False, **kw):
        """Sweep a circle along a path. r may be a list."""
        segs = 4 if FAR else segs
        P = [Vector(p) for p in path]; n = len(P); vs, fs = [], []
        R = r if isinstance(r, (list, tuple)) else [r] * n
        prev = None
        for i, p in enumerate(P):
            t = (P[(i + 1) % n] - P[i - 1]) if closed else (P[min(i + 1, n - 1)] - P[max(i - 1, 0)])
            t.normalize()
            u = prev - t * prev.dot(t) if prev is not None else (Vector((0, 1, 0)) if abs(t.y) < .9 else Vector((1, 0, 0))).cross(t)
            u.normalize(); prev = u; w = t.cross(u)
            for k in range(segs):
                a = math.tau * k / segs
                vs.append(tuple(p + (u * math.cos(a) + w * math.sin(a)) * R[i]))
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            for k in range(segs):
                q = (k + 1) % segs
                fs.append([i * segs + k, i * segs + q, j * segs + q, j * segs + k])
        if not closed:
            fs.append(list(range(segs))[::-1]); fs.append([(n - 1) * segs + k for k in range(segs)])
        return self.add(vs, fs, color, **kw)

    def text(self, s, pos, size, color, depth=.05, ry=0, font=None, kind=MATTE, **kw):
        cu = bpy.data.curves.new("t", 'FONT'); cu.body = s; cu.size = size; cu.extrude = depth / 2
        cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.resolution_u = 1 if FAR else 2
        if font: cu.font = bpy.data.fonts.load(font, check_existing=True)
        ob = bpy.data.objects.new("t", cu); bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.update()
        me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        vs = [tuple(v.co) for v in me.vertices]; fs = [list(p.vertices) for p in me.polygons]
        bpy.data.objects.remove(ob); bpy.data.curves.remove(cu)
        with self.push(pos, ry=ry): return self.add(vs, fs, color, kind=kind, **kw)

    # ---- finish ----------------------------------------------------------
    def merge(self, other, pos=(0, 0, 0), ry=0, s=1):
        with self.push(pos, ry=ry, s=s):
            m = self.stack[-1]; base = len(self.v)
            self.v += [m @ v for v in other.v]
            self.f += [[base + i for i in f] for f in other.f]
            self.col += other.col; self.kind += other.kind; self.par += other.par; self.wts += other.wts

    def tris(self): return sum(len(f) - 2 for f in self.f)

    def _normals(self, limit=48):
        fn, fa = [], []
        for f in self.f:
            n = Vector((0, 0, 0)); o = self.v[f[0]]
            for i in range(1, len(f) - 1): n += (self.v[f[i]] - o).cross(self.v[f[i + 1]] - o)
            a = n.length; fa.append(a); fn.append(n / a if a > 1e-12 else Vector((0, 1, 0)))
        # Garments have a seam with doubled points, so match those by position to keep them smooth.
        key = (lambda v: tuple(round(c, 5) for c in self.v[v])) if self.cloth is not None else (lambda v: v)
        by = {}
        for i, f in enumerate(self.f):
            for v in f: by.setdefault(key(v), []).append(i)
        c = math.cos(math.radians(limit)); out = []
        for i, f in enumerate(self.f):
            for v in f:
                n = Vector((0, 0, 0))
                for j in by[key(v)]:
                    if fn[i].dot(fn[j]) > c: n += fn[j] * fa[j]
                out.append(n.normalized() if n.length > 1e-12 else fn[i])
        return out

    def _ao(self, normals, dist, rays, ground, strength):
        bvh_v = list(self.v); bvh_f = list(self.f)
        if ground:
            b = len(bvh_v); L = 200
            bvh_v += [Vector((-L, -.01, -L)), Vector((-L, -.01, L)), Vector((L, -.01, L)), Vector((L, -.01, -L))]; bvh_f.append([b, b + 1, b + 2, b + 3])
        tree = BVHTree.FromPolygons(bvh_v, bvh_f)
        rnd = random.Random(7); dirs = []
        for i in range(rays):
            u = (i + .5) / rays; a = i * 2.39996
            r = math.sqrt(u); dirs.append((r * math.cos(a), r * math.sin(a), math.sqrt(1 - u)))
        cache, out, k = {}, [], 0
        for f in self.f:
            for v in f:
                n = normals[k]; k += 1
                key = (v, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                if key not in cache:
                    t = n.orthogonal().normalized(); b = n.cross(t); o = self.v[v] + n * .012; occ = 0
                    for dx, dy, dz in dirs:
                        q = t * dx + b * dy + n * dz; h = tree.ray_cast(o, q, dist)
                        # A hit on the back of a face means this corner is buried inside another part: not occlusion.
                        if h[0] is not None and h[1].dot(q) < 0: occ += (1 - h[3] / dist) ** .6
                    cache[key] = max(0.0, 1 - strength * occ / rays)
                out.append(cache[key])
        return out

    def build(self, ao=True, dist=3.0, rays=22, ground=True, strength=1.0, armature=None):
        me = bpy.data.meshes.new(self.name)
        n = self._normals()
        occ = self._ao(n, dist, rays, ground, strength) if ao else [1.0] * len(n)
        z = lambda p: (p.x, -p.z, p.y)  # game space -> Blender space
        me.from_pydata([z(v) for v in self.v], [], self.f)
        ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER'); uv = me.uv_layers.new(name="UVMap")
        li = np.fromiter((i for f in self.f for i in f), int)
        col = np.array(self.col)
        if not any(self.wts): col = poster(col)  # people are dyed in the game, by their own shader
        col = col[li]
        lin = np.where(col <= .04045, col / 12.92, ((col + .055) / 1.055) ** 2.4)
        ca.data.foreach_set("color", np.hstack([lin, np.array(occ)[:, None]]).astype('f').ravel())
        # glTF flips V, so store 1 - v
        uv.data.foreach_set("uv", np.stack([np.array(self.kind, float)[li], 1 - np.array(self.par, float)[li]], 1).astype('f').ravel())
        if self.cloth is not None:
            uv2 = me.uv_layers.new(name="Cloth"); a = np.array(self.cloth, float)[li]; uv2.data.foreach_set("uv", np.stack([a[:, 0], 1 - a[:, 1]], 1).astype('f').ravel()); me.uv_layers.active = uv
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.normals_split_custom_set([z(q) for q in n])
        me.color_attributes.active_color = ca
        ob = bpy.data.objects.new(self.name, me); bpy.context.collection.objects.link(ob)
        ob.data.materials.append(_mat())
        if armature:
            groups = {}
            for i, w in enumerate(self.wts):
                for b, x in (w or {}).items():
                    if x > .001:
                        g = groups.get(b) or groups.setdefault(b, ob.vertex_groups.new(name=b)); g.add([i], x, 'REPLACE')
            ob.parent = armature; ob.modifiers.new("Armature", 'ARMATURE').object = armature
        if self.shapes:
            ob.shape_key_add(name="Basis", from_mix=False)
            for name, d in self.shapes.items():
                k = ob.shape_key_add(name=name, from_mix=False)
                for i, o in d.items(): k.data[i].co = Vector(z(self.v[i] + Vector(o)))
        return ob


def _mat():
    m = bpy.data.materials.get("paint")
    if not m: m = bpy.data.materials.new("paint")
    return m


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(path, **kw):
    a = dict(filepath=str(path), export_format='GLB', export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False,
             export_materials='EXPORT', export_animations=False, export_apply=False, export_normals=True)
    a.update(kw)
    bpy.ops.export_scene.gltf(**a)


# ---- 2D outlines ---------------------------------------------------------
def circle(r, n=24, cx=0, cy=0, a0=0):
    n = fewer(n, 8)
    return [(cx + math.sin(math.tau * i / n + a0) * r, cy + math.cos(math.tau * i / n + a0) * r) for i in range(n)][::-1]


def arch(w, h, pointed=.35, n=8, foot=0):
    """Door/window outline standing on y=foot. pointed > 0 gives an ogee tip."""
    n = 4 if FAR else n
    r = w / 2; spring = h - r * (1 + pointed)
    pts = [(-r, foot), (r, foot)]
    for i in range(n + 1):
        a = math.pi * i / n; x, y = math.cos(a) * r, math.sin(a) * r
        y += pointed * r * max(0, 1 - abs(x) / r) ** 1.4 * 1.0
        pts.append((x, spring + y))
    return pts


def rrect(w, h, r, n=4, cx=0, cy=0):
    out = []; r = min(r, w / 2 - 1e-3, h / 2 - 1e-3); n = 1 if FAR else n
    for (sx, sy, a) in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n + 1):
            t = math.radians(a + 90 * i / n)
            out.append((cx + sx * (w / 2 - r) + math.cos(t) * r, cy + sy * (h / 2 - r) + math.sin(t) * r))
    return out


# ---- collision and tessellation -------------------------------------------
class Solids:
    """Simple boxes and cylinders exported as `<name>-colonly`, which Godot turns into static collision."""
    def __init__(self): self.m = Model("solids")
    def box(self, pos, size, ry=0, rx=0):
        with self.m.push(pos, ry=ry, rx=rx): self.m.box((0, 0, 0), size, "#ffffff", bevel=0, grad=0)
    def cyl(self, pos, r, h, n=10): self.m.lathe(pos, [(r, 0), (r, h)], "#ffffff", segs=n, grad=0)

    def build(self, name):
        me = bpy.data.meshes.new(name + "-colonly")
        me.from_pydata([(p.x, -p.z, p.y) for p in self.m.v], [], self.m.f)
        ob = bpy.data.objects.new(name + "-colonly", me); bpy.context.collection.objects.link(ob); return ob


def tessellate(m, step=5.0, y_only=None):
    """Cut faces on a world grid so large surfaces can follow the planet's curve."""
    bm = bmesh.new(); lay_c = bm.verts.layers.float_vector.new("c"); lay_k = bm.verts.layers.float_vector.new("k")
    vs = []
    for v, c, k, p in zip(m.v, m.col, m.kind, m.par):
        b = bm.verts.new(v); b[lay_c] = Vector(c); b[lay_k] = Vector((k, p, 0)); vs.append(b)
    for f in m.f:
        try: bm.faces.new([vs[i] for i in f])
        except ValueError: pass
    for ax in (0, 2):
        lo = min(v.co[ax] for v in bm.verts); hi = max(v.co[ax] for v in bm.verts)
        k = math.ceil(lo / step) * step; n = Vector((1, 0, 0)) if ax == 0 else Vector((0, 0, 1))
        while k < hi:
            bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), dist=1e-4, plane_co=n * k, plane_no=n); k += step
    bm.verts.index_update()
    m.v = [v.co.copy() for v in bm.verts]; m.col = [tuple(v[lay_c]) for v in bm.verts]; m.kind = [round(v[lay_k].x) for v in bm.verts]; m.par = [v[lay_k].y for v in bm.verts]
    m.wts = [None] * len(m.v); m.f = [[v.index for v in f.verts] for f in bm.faces]; bm.free()


def finish(m, out, solids=None, **kw):
    """Build one model (and its collision) into its own file."""
    reset(); m.build(**kw)
    if solids: solids.build(m.name)
    export(out / (m.name + ".glb")); print(f"  {m.name}: {m.tris()} tris")
