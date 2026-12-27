"""Characters: one skeleton, one body, and wearables that fit it. Facing +Z, +X is the character's left.

Clothes and heads are drawn on a compact pattern figure, then `fit()` moves every point onto the adult body:
about 6.6 heads tall, 1.76 m. Arms are drawn at final size and marked as already fitted.
"""
import math
import bpy
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree
from kit import Model, mix, shade, reset, export

V = Vector
W = (1, 1, 1)
SKIN, EYE, HAIR = 1, 2, 3        # tint slots on the body mesh
A, B, C = 1, 2, 3                # tint slots on wearables: primary, secondary, trim

J = {  # joints: name -> (parent, head, tail)
    "root": (None, (0, 0, 0), (0, .2, 0)),
    "hips": ("root", (0, .84, 0), (0, .94, 0)),
    "spine": ("hips", (0, .94, 0), (0, 1.07, 0)),
    "chest": ("spine", (0, 1.07, 0), (0, 1.23, 0)),
    "neck": ("chest", (0, 1.23, 0), (0, 1.30, 0)),
    "head": ("neck", (0, 1.30, .01), (0, 1.60, .01)),
    "hair1": ("head", (0, 1.44, -.17), (0, 1.22, -.21)),
    "hair2": ("hair1", (0, 1.22, -.21), (0, 1.00, -.21)),
}
D = V((.60, -.80, 0))
SH = V((.166, 1.362, -.006)); EL = SH + D * .275; WR = EL + D * .245       # final size
FITTED = set()        # bones already at final size
YMAP = ((-1, -.85), (0, 0), (.105, .085), (.455, .485), (.82, .915), (.94, 1.025), (1.07, 1.195), (1.175, 1.385), (1.23, 1.440), (1.30, 1.505), (3, 3.2))
HEAD_AT, HEAD_TO, HEAD_K = V((0, 1.30, .01)), V((0, 1.505, .008)), .60


def fit(p, w):
    """Pattern space -> adult body. w are the bone weights of the point."""
    for (a, A_), (b, B_) in zip(YMAP, YMAP[1:]):
        if p[1] <= b: y = A_ + (B_ - A_) * (p[1] - a) / (b - a); break
    q = V((p[0], y, p[2] * .94)); foot = sum(x for n, x in w.items() if n[:4] in ("foot", "toe.")); head = sum(x for n, x in w.items() if n in ("head", "hair1", "hair2"))
    if foot > 0: side = 1 if p[0] > 0 else -1; q.x += (side * .100 + (p[0] - side * .102) * .80 - q.x) * min(1, foot)
    if head > 0: q += (HEAD_TO + (V(p) - HEAD_AT) * HEAD_K - q) * head
    return q


for s, k in ((1, ".L"), (-1, ".R")):
    m = lambda p: (p[0] * s, p[1], p[2])
    J["shoulder" + k] = ("chest", m((.03, 1.375, 0)), m(SH))
    J["arm" + k] = ("shoulder" + k, m(SH), m(EL))
    J["forearm" + k] = ("arm" + k, m(EL), m(WR))
    J["hand" + k] = ("forearm" + k, m(WR), m(WR + D * .095))
    J["fingers" + k] = ("hand" + k, m(WR + D * .095), m(WR + D * .185))
    for n_ in ("shoulder", "arm", "forearm", "hand", "fingers"): FITTED.add(n_ + k)
    J["thigh" + k] = ("hips", m((.092, .82, 0)), m((.098, .455, .008)))
    J["shin" + k] = ("thigh" + k, m((.098, .455, .008)), m((.098, .105, -.012)))
    J["foot" + k] = ("shin" + k, m((.098, .105, -.012)), m((.105, .035, .11)))
    J["toe" + k] = ("foot" + k, m((.105, .035, .11)), m((.105, .035, .19)))


def joint(n):
    par, h, t = J[n]
    if n in FITTED: return par, V(h), V(t)
    w = {n: 1.0} if n in ("head", "hair1", "hair2") else {}
    return par, fit(h, w), fit(t, w)


def armature():
    ad = bpy.data.armatures.new("rig"); ob = bpy.data.objects.new("rig", ad)
    bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    z = lambda p: (p[0], -p[2], p[1])
    for n in J:
        par, h, t = joint(n); b = ad.edit_bones.new(n); b.head, b.tail = z(h), z(t)
        if par: b.parent = ad.edit_bones[par]
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob


# ---- lofting with weights ------------------------------------------------
def loft(m, rings, color, slot=0, shine=0, segs=16, caps=(True, True), grad=.05, side=None):
    """rings: (centre, rx, rz, weights[, power[, basis]]). basis = (u, w) axes of the ring, default X and Z."""
    vs, fs, wt, uv = [], [], [], []; col = segs + 1; run = 0; girth = sum((q[1] + q[2]) / 2 for q in rings) / len(rings) * math.tau * 100
    for n_, ring in enumerate(rings):
        run += (V(ring[0]) - V(rings[n_ - 1][0])).length * 100 if n_ else 0
        c, rx, rz, w = ring[:4]; pw = ring[4] if len(ring) > 4 and ring[4] else 2.0
        u, q = ring[5] if len(ring) > 5 else (V((1, 0, 0)), V((0, 0, 1)))
        for i in range(col):      # starts at the back, where a garment has its seam
            a = math.tau * (i % segs) / segs + math.pi; sa, ca = math.sin(a), math.cos(a); e = 2 / pw; uv.append((girth * i / segs, run))
            p = V(c) + u * math.copysign(abs(sa) ** e, sa) * rx + q * math.copysign(abs(ca) ** e, ca) * rz
            vs.append(tuple(p)); wt.append(w)
    n = len(rings)
    for j in range(n - 1):
        for i in range(segs):
            fs.append([j * col + i, j * col + i + 1, (j + 1) * col + i + 1, (j + 1) * col + i])
    if caps[0]: fs.append(list(range(segs))[::-1])
    if caps[1]: fs.append([(n - 1) * col + i for i in range(segs)])
    # orientation check: make faces point outwards
    c0, c1 = V(rings[0][0]), V(rings[-1][0]); f = fs[len(fs) // 3]
    nrm = (V(vs[f[1]]) - V(vs[f[0]])).cross(V(vs[f[2]]) - V(vs[f[0]]))
    mid = sum((V(vs[i]) for i in f), V()) / len(f); jn = (len(fs) // 3) // segs
    out = mid - (V(rings[min(jn, n - 1)][0]) + V(rings[min(jn + 1, n - 1)][0])) / 2
    r = m.add(vs, fs, color, kind=slot, par=shine, grad=grad, flip=nrm.dot(out) < 0, uv2=uv)
    for i, idx in enumerate(r): m.wts[idx] = wt[i]
    return r


def along(path, radii, weights, flat=1.0, power=2.0, up=None):
    """Rings that follow a path."""
    P = [V(p) for p in path]; out = []; prev = None
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        ref = V(up) if up else V((0, 0, 1))
        if prev is not None and not up: ref = prev
        q = ref - t * ref.dot(t)
        if q.length < 1e-4: q = t.orthogonal()
        q.normalize(); prev = q; u = q.cross(t).normalized()
        r = radii[i]; r = r if isinstance(r, tuple) else (r, r * flat)
        out.append((p, r[0], r[1], weights[i] if isinstance(weights, list) else weights, power, (u, q)))
    return out


class Garment(Model):
    """Remembers which points are already at final size, and fits the rest just before building."""
    fitted = False

    def __init__(s, name): super().__init__(name); s.final = []

    def add(s, verts, *a, **k): idx = super().add(verts, *a, **k); s.final += [s.fitted] * len(idx); return idx

    def fit(s):
        for name, sh in s.shapes.items(): s.shapes[name] = {i: tuple(V(o) * HEAD_K) for i, o in sh.items()}
        s.v = [p if done else fit(p, w or {}) for p, w, done in zip(s.v, s.wts, s.final)]


def garment(name):
    m = Garment(name); m.cloth = []; return m


def rigid(m, bone):
    class S:
        def __enter__(s): s.old = m.skin; m.skin = lambda p: {bone: 1.0} if isinstance(bone, str) else bone
        def __exit__(s, *a): m.skin = s.old
    return S()


# ---- head ------------------------------------------------------------------
HC = V((0, 1.505, .012)); HR = V((.176, .238, .205))


def bump(x, y, cx, cy, sx, sy): return math.exp(-((x - cx) / sx) ** 2 - ((y - cy) / sy) ** 2)
def ramp(a, b, t): t = max(0, min(1, (t - a) / (b - a))); return t * t * (3 - 2 * t)


def head_point(d, face=True):
    """Unit direction -> point on the head. The face is a set of soft bumps, in units of half a head."""
    x, y, z = d; p = V((x * HR.x, y * HR.y, z * HR.z))
    p.x *= 1 + .04 * math.exp(-((y - .32) / .40) ** 2)
    if y < -.05:
        k = (-.05 - y) / .95; p.x *= 1 - .36 * k ** 1.7
        if z > 0: p.z *= 1 - .03 * k; p.z += .012 * k
        else: p.z *= 1 - .42 * min(1, k * 1.3) ** 1.2              # the skull curves in to the neck
    p.y += .010 * ramp(-.80, -1, y)                                   # flat under the chin
    if face and z > 0:
        X, Y, a = p.x / HR.x, y, abs(p.x / HR.x); w = ramp(.12, .50, z); down = ramp(.13, -.26, Y)
        f = .010 * bump(a, Y, .38, .19, .34, .075) - .024 * bump(a, Y, .42, .035, .23, .105)
        f += (.012 + .050 * down) * math.exp(-(X / (.095 + .035 * down)) ** 2) * ramp(.22, .10, Y) * ramp(-.355, -.285, Y)
        f += .020 * bump(a, Y, .155, -.275, .075, .050) + .010 * bump(a, Y, .62, -.12, .24, .14) - .009 * bump(a, Y, .66, -.48, .20, .18)
        f += .014 * bump(X, Y, 0, -.51, .34, .17) + .008 * bump(X, Y, 0, -.475, .20, .032) + .012 * bump(X, Y, 0, -.590, .17, .042) - .010 * bump(X, Y, 0, -.685, .20, .040)
        f += .016 * bump(X, Y, 0, -.86, .23, .11)
        p.z += f * w
    return HC + p


def face_dirs(segs=64, rings=66):
    """Directions packed closer together at the front."""
    out = [(0, -1, 0)]
    for j in range(1, rings):
        t = math.pi * j / rings
        for i in range(segs): u = math.tau * i / segs; a = u - .52 * math.sin(u); out.append((math.sin(t) * math.sin(a), -math.cos(t), math.sin(t) * math.cos(a)))
    return out + [(0, 1, 0)]


def sphere_dirs(segs, rings):
    out = [(0, -1, 0)]
    for j in range(1, rings):
        t = math.pi * j / rings
        out += [(math.sin(t) * math.sin(math.tau * i / segs), -math.cos(t), math.sin(t) * math.cos(math.tau * i / segs)) for i in range(segs)]
    return out + [(0, 1, 0)]


def sphere_faces(segs, rings):
    fs = []; top = 1 + (rings - 1) * segs
    for i in range(segs):
        k = (i + 1) % segs; fs.append([0, 1 + k, 1 + i])
        for j in range(rings - 2):
            a = 1 + j * segs; fs.append([a + i, a + k, a + k + segs, a + i + segs])
        a = 1 + (rings - 2) * segs; fs.append([a + i, a + k, top])
    return fs


def strong(p, brow=0.0):
    """Where a point on the head moves to for a broad, heavy-jawed face. A smooth field, so eyes, brows, lips and beard all travel with the skin."""
    X, Y = p.x / HR.x, (p.y - HC.y) / HR.y; a = abs(X); front = ramp(-.35, .25, (p.z - HC.z) / HR.z); d = V((0, 0, 0))
    d.x += p.x * (.19 * math.exp(-((Y + .66) / .30) ** 2) + .05 * math.exp(-((Y + .10) / .30) ** 2)) * front            # jaw and cheekbones
    d.y -= .012 * ramp(-.45, -.95, Y) * front; d.z += .010 * bump(X, Y, 0, -.86, .34, .16)                                  # longer, squarer chin
    if front > 0:
        d.z += (.009 * bump(a, Y, .34, .215, .32, .075) + .010 * bump(X, Y, 0, -.05, .10, .20)) * front                    # brow ridge, stronger nose bridge
        d.x += p.x * .22 * bump(X, Y, 0, -.27, .22, .10) * front                                                            # wider nose
        d.y -= (p.y - 1.3790) * .30 * bump(X, Y, 0, (1.3790 - HC.y) / HR.y, .42, .11) * front                              # thinner lips
        d.y -= (p.y - EYE_Y) * .32 * bump(a, Y, EYE_X / HR.x, (EYE_Y - HC.y) / HR.y, .36, .11) * front                    # narrower eyes
        d.y -= .0075 * bump(a, Y, .42, .235, .50, .085) * front                                                             # lower brows
    if brow: d.y += (p.y - brow) * .55
    return d


def add_strong(m, idx=None):
    sh = m.shapes.setdefault("strong", {})
    for i in (idx if idx is not None else range(len(m.v))):
        d = strong(V(m.v[i]))
        if d.length > .0002: sh[i] = tuple(d)


_face = None


def on_face(x, y, off=0.0):
    """Project (x, y) onto the front of the head."""
    global _face
    if _face is None:
        _face = BVHTree.FromPolygons([head_point(d) for d in face_dirs(96, 120)], sphere_faces(96, 120))
    h = _face.ray_cast(V((x, y, 1)), V((0, 0, -1)))
    if h[0] is None: return V((x, y, HC.z))
    return h[0] + h[1] * off * (1 if h[1].z > 0 else -1)


def body():
    m = garment("body"); W_ = {"head": 1.0}
    dirs = face_dirs(); vs = [head_point(d) for d in dirs]

    def tone(p):
        """Painted shadow planes: sockets, side of the nose, under the nose, lip and jaw."""
        X, Y, a = p[0] / HR.x, (p[1] - HC.y) / HR.y, abs(p[0] / HR.x); c = W
        if p[2] < .05: return shade(W, .97)
        k = .55 * bump(a, Y, .27, .07, .12, .07) + .35 * bump(a, Y, .44, .11, .22, .05) + .50 * bump(X, Y, 0, -.345, .15, .035) + .45 * bump(X, Y, 0, -.690, .16, .035) + .28 * bump(X, Y, .13, -.12, .05, .16)
        c = mix(c, (.72, .50, .55), min(.8, k)); c = mix(c, (1, .74, .70), .42 * bump(a, Y, .60, -.22, .20, .12)); return mix(c, (1, .97, .90), .5 * bump(X, Y, 0, -.20, .05, .10))
    idx = m.add([tuple(v) for v in vs], sphere_faces(64, 66), tone, kind=SKIN, par=.10, grad=0)
    for i in idx: m.wts[i] = W_
    with rigid(m, "head"):
        for q in (-1, 1):   # ears
            with m.push((q * .172, 1.480, -.012), ry=q * 22, rz=-q * 8, rx=-8):
                m.ball((0, 0, 0), (.015, .048, .030), (1, .92, .90), segs=12, rings=8, kind=SKIN, par=.1, grad=0); m.ball((q * .009, .004, .004), (.008, .032, .018), (.72, .50, .50), segs=10, rings=6, kind=SKIN, par=0, grad=0)
    eyes(m); brows(m); mouth(m); add_strong(m)
    for i in m.brow_at: m.shapes["strong"][i] = tuple(strong(V(m.v[i]), m.brow_at[i]))
    m.fitted = True; neck = len(m.v)
    loft(m, [((0, 1.355, -.012), .072, .062, {"chest": 1}), ((0, 1.415, -.010), .060, .056, {"chest": .6, "neck": .4}), ((0, 1.47, -.004), .055, .055, {"neck": 1}), ((0, 1.53, .002), .054, .058, {"neck": .5, "head": .5}), ((0, 1.575, .004), .052, .058, {"head": 1})], shade(W, .92), slot=SKIN, shine=.08, segs=18)
    for i in range(neck, len(m.v)): x, y, z = m.v[i]; m.shapes["strong"][i] = (x * .17 / HEAD_K, 0, (z + .002) * .14 / HEAD_K)   # and a thicker neck
    m.fitted = False
    for q, k in ((1, ".L"), (-1, ".R")): arm(m, q, k); leg(m, q, k)
    # simple torso so cropped or open tops never show a hole
    loft(m, [((0, .80, 0), .118, .085, {"hips": 1}), ((0, .92, 0), .104, .076, {"hips": .5, "spine": .5}), ((0, 1.05, 0), .118, .080, {"spine": .4, "chest": .6}), ((0, 1.15, 0), .140, .078, {"chest": 1}), ((0, 1.20, 0), .085, .060, {"chest": 1})], W, slot=SKIN, shine=.1)
    return m


def patch(m, grid, cols, rows, color, slot=0, shine=.1):
    """A skin-tight sheet on the face. grid is a row-major list of points."""
    f = [[j * cols + i, j * cols + i + 1, (j + 1) * cols + i + 1, (j + 1) * cols + i] for j in range(rows - 1) for i in range(cols - 1)]; mid = f[(rows - 1) // 2 * (cols - 1) + (cols - 1) // 2]
    a, b, d = (V(grid[i]) for i in (mid[0], mid[1], mid[3])); n = (b - a).cross(d - a)
    idx = m.add([tuple(p) for p in grid], f, color, kind=slot, par=shine, grad=0, flip=n.z < 0)
    for i in idx: m.wts[i] = {"head": 1.0}
    return idx


def morph(m, name, idx, rest, goal):
    sh = m.shapes.setdefault(name, {})
    for i, a, b in zip(idx, rest, goal): sh[i] = tuple(V(b) - V(a))


EYE_X, EYE_Y, EYE_W = .0765, 1.5120, .0480


def eyes(m):
    n = 15
    for q in (1, -1):
        def ball(u, y, off=0.0):
            """u runs from the inner corner (-1) to the outer (1). The eye is drawn on the face with a slight bulge, so nothing hides it."""
            x = q * (EYE_X + u * EYE_W); p = on_face(x, EYE_Y + y); return V((x, EYE_Y + y, p.z + .0020 + .0050 * max(0, 1 - u * u) + off))
        upper = lambda u: .0272 * max(0, 1 - abs(u + .10) ** 2.3 / 1.22) ** .72 + .0060 * u          # almond, outer corner a little higher
        lower = lambda u: -.0178 * max(0, 1 - abs(u - .12) ** 2.4 / 1.30) ** .8 + .0060 * u
        U = [-1 + 2 * i / (n - 1) for i in range(n)]
        patch(m, [ball(u, lower(u) + (upper(u) - lower(u)) * j / 6) for j in range(7) for u in U], n, 7, lambda p: mix((.97, .95, .95), (.66, .60, .72), ramp(EYE_Y + .004, EYE_Y + .018, p[1])), shine=.3)

        def disc(cu, cy, rad, col, off, slot=0, rings=4, seg=20, clip=True, shine=.4):
            pts = []
            for j in range(rings + 1):
                for i in range(seg + 1):
                    a = math.tau * i / seg; u = cu + math.sin(a) * rad * j / rings / EYE_W; y = cy + math.cos(a) * rad * j / rings; u = max(-.98, min(.98, u))
                    if clip: y = max(lower(u) + .0004, min(upper(u) - .0004, y))
                    pts.append(ball(u, y, off))
            patch(m, pts, seg + 1, rings + 1, col, slot=slot, shine=shine)
        gy = .0040
        disc(-.02, gy, .0238, (.05, .03, .05), .0007); disc(-.02, gy, .0212, lambda p: mix((.42, .40, .42), W, ramp(EYE_Y + .012, EYE_Y - .010, p[1])), .0013, slot=EYE); disc(-.02, gy, .0100, (.015, .01, .02), .0019)
        disc(-.02 - q * .12, gy + .0085, .0046, (1, 1, 1), .0027, rings=2, seg=10, clip=False); disc(-.02 + q * .14, gy - .0095, .0022, (.8, .85, .95), .0027, rings=1, seg=8, clip=False)
        # lids: a strong upper lash line that wings out, a thin lower line, a crease
        lash = [ball(max(-1.0, min(1.10, u * 1.05)), 0, .0) for u in U]
        def line(curve, thick, off, col, slot=0, lift=0.0, ends=(-1.0, 1.0)):
            g = []
            for j in range(3):
                for i in range(n):
                    u = ends[0] + (ends[1] - ends[0]) * i / (n - 1); t = thick(u); uu = max(-1.0, min(1.0, u)); p = ball(uu, curve(uu) + lift + t * (j / 2), off)
                    if abs(u) > 1: p += V((q * (u - uu) * EYE_W, (u - uu) * EYE_W * .55, -.004))
                    g.append(p)
            return g
        shut = lambda u: lower(u) + .0010
        th = lambda u: .0040 + .0070 * ramp(-1.0, .55, u) * ramp(1.32, .80, u)
        a = line(upper, th, .0034, None, ends=(-1.0, 1.24)); b = line(shut, th, .0050, None, ends=(-1.0, 1.24)); morph(m, "blink", patch(m, a, n, 3, (.05, .025, .04)), a, b)
        g = line(lower, lambda u: -.0015 - .0010 * ramp(-.2, .9, u), .0020, None); patch(m, g, n, 3, (.40, .22, .24), slot=SKIN)
        g = line(upper, lambda u: .0016 * ramp(-1, -.3, u) * ramp(1.05, .4, u) + .0003, .0015, None, lift=.0132); patch(m, g, n, 3, (.52, .32, .34), slot=SKIN)
        # the lid itself, folded away until a blink
        rest = [ball(u, upper(u) + .0012 * (1 - j / 5), .0024) for j in range(6) for u in U]; down = [ball(u, upper(u) + .004 + (shut(u) - upper(u) - .004) * j / 5, .0042) for j in range(6) for u in U]
        morph(m, "blink", patch(m, rest, n, 6, (.86, .70, .68), slot=SKIN), rest, down)


def brows(m):
    n = 13; m.brow_at = {}
    for q in (1, -1):
        def grid(up, angle):
            g = []
            for j in range(3):
                for i in range(n):
                    t = i / (n - 1); x = .026 + .108 * t; y = 1.5600 + .0140 * math.sin(min(1, t * 1.35) * 2.2) - .013 * ramp(.62, 1, t) + up + angle * (1 - t); th = .0185 * (1 - .80 * ramp(.35, 1, t)) * ramp(-.06, .10, t); g.append(on_face(q * x, y + th * (j / 2 - .5), .0022))
            return g
        rest = grid(0, 0); idx = patch(m, rest, n, 3, (.80, .80, .80), slot=HAIR, shine=.05); morph(m, "brow_up", idx, rest, grid(.012, .002)); morph(m, "brow_down", idx, rest, grid(-.005, -.010))
        for i in range(n):
            for j in range(3): m.brow_at[idx[j * n + i]] = rest[n + i].y


def mouth(m):
    n = 21; U = [-1 + 2 * i / (n - 1) for i in range(n)]; cy = 1.3790

    def shape(w=.0505, corner=.0050, open_=0.0, top=1.0, bot=1.0, drop=0.0):
        seam = lambda u: cy + corner * abs(u) ** 2.2 - .0022 * math.cos(u * 2.6) * (1 - abs(u)) - drop
        cup = lambda u: .0150 * top * max(0, 1 - abs(u) ** 1.7) * (1 - .26 * math.exp(-(u / .15) ** 2)); full = lambda u: .0205 * bot * max(0, 1 - abs(u) ** 2.2) ** .8; gap = lambda u: open_ * max(0, 1 - abs(u) ** 2.4) ** .6
        P = lambda u, y, o: on_face(u * w, y, o)
        up = [P(u, seam(u) + gap(u) * .32 + cup(u) * j / 4, .0016) for j in range(5) for u in U]; lo = [P(u, seam(u) - gap(u) * .68 - full(u) * j / 4, .0016) for j in range(5) for u in U]
        ins = [P(u, seam(u) + gap(u) * .32 - gap(u) * j / 6, .0008) for j in range(7) for u in U]; ln = [P(u, seam(u) + gap(u) * .32 + (.0011 - .0022 * j) * (1.15 - .55 * abs(u)), .0024) for j in range(2) for u in U]
        return up, lo, ins, ln
    rest = shape(); forms = {"grin": shape(.0640, .0125, .0215, .80, .85, .001), "talk": shape(.0460, .0010, .0240, .95, .95, .002), "ooh": shape(.0300, 0, .0230, 1.15, 1.15, .002)}
    up = patch(m, rest[0], n, 5, lambda p: (.66, .33, .35), slot=SKIN, shine=.15); lo = patch(m, rest[1], n, 5, lambda p: mix((.70, .36, .38), (.90, .52, .52), ramp(cy - .002, cy - .012, p[1])), slot=SKIN, shine=.35); ln = patch(m, rest[3], n, 2, (.22, .07, .10), slot=0)
    it = iter([c for j in range(7) for c in [((.97, .95, .93) if j < 3 else (.30, .06, .09) if j < 5 else (.72, .30, .33))] * n]); ins = patch(m, rest[2], n, 7, lambda p: next(it))
    for name, g in forms.items():
        for idx, a, b in zip((up, lo, ins, ln), rest, g): morph(m, name, idx, a, b)


# ---- limbs -------------------------------------------------------------------
def arm_path(s, k, ts):
    """Points and weights along shoulder -> elbow -> wrist. t: 0 shoulder, 1 elbow, 2 wrist."""
    P, Wt = [], []
    for t in ts:
        p = SH + (EL - SH) * t if t <= 1 else EL + (WR - EL) * (t - 1)
        if t < 0: p = SH + V((t * .30, -t * .055, 0))              # inside the shoulder the sleeve runs level towards the neck
        P.append((p.x * s, p.y, p.z))
        if t <= .30: w = {"arm" + k: .55 + 1.5 * max(t, 0), "chest": .45 - 1.5 * max(t, 0)} if t > 0 else {"chest": .5, "arm" + k: .5}
        elif t < .84: w = {"arm" + k: 1.0}
        elif t < 1.16: q = (t - .84) / .32; w = {"arm" + k: 1 - q, "forearm" + k: q}
        elif t < 1.92: w = {"forearm" + k: 1.0}
        else: w = {"forearm" + k: .5, "hand" + k: .5}
        P[-1] = tuple(P[-1]); Wt.append(w)
    return P, Wt


def arm(m, s, k):
    ts = [-.05, .15, .45, .8, 1.0, 1.2, 1.5, 1.8, 2.0]
    m.fitted = True; P, w = arm_path(s, k, ts)
    loft(m, along(P, [.046, .049, .043, .036, .034, .038, .036, .028, .026], w), W, slot=SKIN, shine=.12, segs=14, grad=0)
    d = V((D.x * s, D.y, 0)); side = V((0, 0, 1)); nrm = d.cross(side) * s   # palm faces the body
    if nrm.x * s > 0: nrm = -nrm
    w0 = V((WR.x * s, WR.y, WR.z)); hw = {"hand" + k: 1.0}; H = .93
    ax = (side, nrm)
    loft(m, [(w0 - d * .004, .026, .021, {"forearm" + k: .4, "hand" + k: .6}, 2.2, ax), (w0 + d * .025, .040 * H, .021 * H, hw, 2.4, ax), (w0 + d * .070, .047 * H, .021 * H, hw, 2.6, ax),
             (w0 + d * .104, .045 * H, .018 * H, hw, 2.6, ax), (w0 + d * .117, .036 * H, .015 * H, hw, 2.4, ax)], W, slot=SKIN, shine=.12, segs=14, grad=0)
    for i in range(4):   # fingers, gently curled towards the palm
        z = (.034 - .0225 * i) * H; L = (.066, .074, .070, .056)[i] * H; r = (.0112 if i < 3 else .0100) * H
        b = w0 + d * .102 + side * z
        pts, wt = [], []
        for j in range(6):
            t = j / 5; pts.append(tuple(b + d * (L * t * (1 - .12 * t)) + nrm * (.036 * t * t) + side * z * .10 * t))
            wt.append({"hand" + k: 1 - min(1, t * 2.5), "fingers" + k: min(1, t * 2.5)})
        loft(m, along(pts, [r * .95, r, r, r * .98, r * .86, r * .45], wt), W, slot=SKIN, shine=.12, segs=8, grad=0)
    b = w0 + d * .032 + side * .040      # thumb
    pts = [tuple(b + side * (.036 * t) + d * (.066 * t) + nrm * (.014 * t)) for t in (0, .25, .5, .75, .95, 1.05)]
    loft(m, along(pts, [.0155, .0162, .0155, .0142, .0115, .0056], hw), W, slot=SKIN, shine=.12, segs=8, grad=0); m.fitted = False


def leg_path(s, k, ts):
    H, K, N = V((.092, .82, 0)), V((.098, .455, .008)), V((.098, .105, -.012)); P, Wt = [], []
    for t in ts:
        p = H + (K - H) * t if t <= 1 else K + (N - K) * (t - 1); P.append((p.x * s, p.y, p.z))
        if t < .28: q = max(0, t) / .28; w = {"hips": .5 - .5 * q, "thigh" + k: .5 + .5 * q}
        elif t < .84: w = {"thigh" + k: 1.0}
        elif t < 1.16: q = (t - .84) / .32; w = {"thigh" + k: 1 - q, "shin" + k: q}
        elif t < 1.9: w = {"shin" + k: 1.0}
        else: w = {"shin" + k: .6, "foot" + k: .4}
        Wt.append(w)
    return P, Wt


def leg(m, s, k):
    P, w = leg_path(s, k, [-.02, .2, .5, .85, 1.0, 1.15, 1.45, 1.8, 2.05])
    loft(m, along(P, [.060, .064, .055, .042, .040, .042, .043, .031, .029], w), W, slot=SKIN, shine=.12, segs=14, grad=0)


# ---- tops ------------------------------------------------------------------
def torso(m, rows, color=W, slot=A, segs=28, **kw):
    """rows: (y, rx, rz[, z offset])."""
    R = []
    for r in rows:
        y, rx, rz = r[:3]; z = r[3] if len(r) > 3 else 0
        if y < .86: w = {"hips": 1.0}
        elif y < 1.0: q = (y - .86) / .14; w = {"hips": 1 - q, "spine": q}
        elif y < 1.12: q = (y - 1.0) / .12; w = {"spine": 1 - q, "chest": q}
        else: w = {"chest": 1.0}
        R.append(((0, y, z), rx, rz, w, 2.35))
    return loft(m, R, color, slot=slot, segs=segs, **kw)


def sleeve(m, s, k, t1, radii, slot=A, cuff=None, t0=-.16, col=W, stripe=None, segs=16):
    m.fitted = True; radii = [q * .80 for q in radii]; n = len(radii); ts = [t0 + (t1 - t0) * i / (n - 1) for i in range(n)]
    r0 = radii[1]; ts = [-.34, -.20, -.08, .05, .16] + ts[2:]; full = [r0 * .74, r0 * .84, r0 * .92, r0 * .97, r0 * .99] + radii[2:]
    P, w = arm_path(s, k, ts)
    loft(m, along(P, full, w), col, slot=slot, segs=segs, grad=.03)
    if stripe:
        a, b, sl = stripe; ts2 = [a + (b - a) * i / 3 for i in range(4)]; P2, w2 = arm_path(s, k, ts2)
        rr = [radii[min(n - 1, max(0, int(round((t - t0) / (t1 - t0) * (n - 1)))))] + .004 for t in ts2]
        loft(m, along(P2, rr, w2), W, slot=sl, segs=segs, grad=0)
    if cuff:
        r, sl = cuff; r *= .80; ts2 = [t1 - .06, t1 - .03, t1 + .09, t1 + .12]; P2, w2 = arm_path(s, k, ts2)
        loft(m, along(P2, [r * .92, r, r * .96, r * .82], w2), W, slot=sl, segs=segs, grad=0)
    m.fitted = False


SIDES = ((1, ".L"), (-1, ".R"))
FIT = [(.835, .158, .118), (.90, .164, .126), (.98, .138, .110), (1.06, .150, .116), (1.13, .166, .118), (1.175, .160, .106), (1.205, .118, .088), (1.236, .076, .068)]


def emblem(m, y, z, s=1.0, slot=C):
    """The ROAMSA sun: a disc with rounded rays."""
    with rigid(m, "chest"):
        with m.push((0, y, z), rx=-4, s=(1, .78, 1)):
            m.prism([(math.sin(math.tau * i / 20) * .026 * s, math.cos(math.tau * i / 20) * .026 * s) for i in range(20)][::-1], .006, W, bevel=.002, kind=slot, grad=0)
            for i in range(8):
                a = math.tau * i / 8; c, d = math.cos(a), math.sin(a)
                q = [(-.006, .034), (.006, .034), (.004, .052), (-.004, .052)]
                m.prism([((x * c - y_ * d) * s, (x * d + y_ * c) * s) for x, y_ in q], .006, W, kind=slot, grad=0)


def top_hoodie():
    m = garment("top_hoodie")
    torso(m, [(.800, .150, .112), (.812, .166, .126), (.850, .172, .131), (.93, .172, .130), (1.02, .166, .126), (1.10, .174, .124), (1.165, .166, .112), (1.21, .120, .092), (1.238, .086, .078)])
    torso(m, [(.782, .148, .108), (.790, .158, .118), (.826, .160, .121), (.838, .150, .112)], slot=B)
    for s, k in SIDES:
        sleeve(m, s, k, 1.86, [.058, .078, .073, .068, .066, .067, .064, .058, .050], cuff=(.046, B))
    # pocket
    with rigid(m, {"spine": .5, "hips": .5}):
        with m.push((0, .845, .116), rx=2):
            m.prism([(-.092, 0), (.092, 0), (.092, .035), (.062, .092), (-.062, .092), (-.092, .035)], .017, shade(W, .97), bevel=.010, kind=A, grad=.04)
    # hood: a fat collar that opens at the front, plus the folded back
    pts, rad = [], []
    for i in range(19):
        a = math.radians(26 + 308 * i / 18); b = (1 - math.cos(a)) / 2
        pts.append((math.sin(a) * (.092 + .012 * b), 1.216 + .050 * b, math.cos(a) * .080 - .018 * b)); rad.append((.020 + .017 * b, .024 + .022 * b))
    loft(m, along(pts, rad, {"chest": 1.0}, up=(0, 1, 0)), W, slot=A, segs=12, grad=.03)
    with rigid(m, "chest"):
        m.ball((0, 1.165, -.128), (.098, .082, .052), shade(W, .98), segs=18, rings=10, kind=A, grad=.05)
        m.ball((0, 1.236, -.092), (.074, .040, .044), shade(W, .72), segs=14, rings=8, kind=B, grad=0)
        for s in (-1, 1):
            m.tube([(s * .034, 1.200, .096), (s * .040, 1.165, .122), (s * .042, 1.10, .131)], .0052, W, kind=C, segs=6, grad=0)
            m.ball((s * .042, 1.094, .131), .009, W, segs=8, rings=5, kind=C, grad=0)
    emblem(m, 1.055, .121, .85)
    return m


def top_tee():
    m = garment("top_tee")
    torso(m, [(.812, .152, .112), (.820, .164, .122)] + FIT[1:])
    for s, k in SIDES: sleeve(m, s, k, .78, [.054, .076, .073, .071, .070], cuff=(.0715, B))
    pts = [(math.sin(math.tau * i / 20) * .076, 1.232 + .010 * (1 - math.cos(math.tau * i / 20)) / 2, math.cos(math.tau * i / 20) * .068) for i in range(21)]
    loft(m, along(pts, [.0105] * 21, {"chest": 1.0}, up=(0, 1, 0)), W, slot=B, segs=8, grad=0)
    emblem(m, 1.05, .118, 1.25)
    return m


def top_jacket():
    m = garment("top_jacket")
    torso(m, [(.812, .146, .106), (.90, .150, .110), (1.0, .148, .110), (1.13, .156, .106), (1.19, .130, .090), (1.225, .082, .070)], slot=B)     # inner tee
    # open shell: an arc that skips the front
    n = 25; a0, a1 = math.radians(24), math.radians(336)
    rows = [(.815, .166, .124), (.85, .178, .134), (.93, .178, .133), (1.02, .172, .130), (1.11, .178, .124), (1.165, .166, .112), (1.205, .120, .092), (1.232, .090, .080)]
    vs, wt = [], []
    for inner in (0, .012):
        for y, rx, rz in rows:
            w = {"hips": 1.0} if y < .87 else {"spine": .7, "hips": .3} if y < 1.0 else {"chest": 1.0} if y > 1.05 else {"spine": .5, "chest": .5}
            for i in range(n):
                a = a0 + (a1 - a0) * i / (n - 1); e = 2 / 2.35; sa, ca = math.sin(a), math.cos(a)
                vs.append((math.copysign(abs(sa) ** e, sa) * (rx - inner), y, math.copysign(abs(ca) ** e, ca) * (rz - inner))); wt.append(w)
    r = len(rows); o = r * n; f = []
    for j in range(r - 1):
        for i in range(n - 1):
            q = [j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i]; f.append(q); f.append([o + x for x in q[::-1]])
        for i, fl in ((0, 0), (n - 1, 1)):
            q = [j * n + i, (j + 1) * n + i, o + (j + 1) * n + i, o + j * n + i]; f.append(q[::-1] if fl else q)
    for i in range(n - 1): f.append([i, o + i, o + i + 1, i + 1])
    idx = m.add(vs, f, W, kind=A, grad=.05)
    for i, q in enumerate(idx): m.wts[q] = wt[i]
    # ribbed hem, collar, zip edges
    def band(y, rx, rz, h, w, slot=C):
        pts = [(math.sin(a0 + (a1 - a0) * i / 24) * rx, y, math.cos(a0 + (a1 - a0) * i / 24) * rz) for i in range(25)]
        loft(m, along(pts, [(h, .013)] * 25, w, up=(0, 1, 0)), W, slot=slot, segs=8, grad=0)
    # `along` puts the first radius sideways, so swap for a tall band
    pts = [(math.sin(a0 + (a1 - a0) * i / 24) * .170, .815, math.cos(a0 + (a1 - a0) * i / 24) * .128) for i in range(25)]
    loft(m, along(pts, [(.012, .026)] * 25, {"hips": 1.0}, up=(0, 1, 0)), W, slot=C, segs=8, grad=0)
    pts = [(math.sin(a0 + (a1 - a0) * i / 24) * .088, 1.245, math.cos(a0 + (a1 - a0) * i / 24) * .078) for i in range(25)]
    loft(m, along(pts, [(.012, .028)] * 25, {"chest": 1.0}, up=(0, 1, 0)), W, slot=C, segs=8, grad=0)
    for s, k in SIDES: sleeve(m, s, k, 1.86, [.056, .077, .074, .070, .068, .068, .064, .057, .049], slot=A, cuff=(.047, C), stripe=(.45, .75, C))
    with rigid(m, "chest"): m.ball((.088, 1.10, .118), (.020, .020, .008), W, segs=12, rings=6, kind=C, grad=0)
    return m


def top_kurta():
    m = garment("top_kurta"); segs = 28; R = []
    for y, rx, rz in [(.50, .206, .168), (.51, .216, .176), (.60, .209, .168), (.70, .200, .156), (.80, .182, .136)]:
        R.append((y, rx, rz))
    vs, f, wt, uv = [], [], [], []; rows = R + FIT[1:]; col = segs + 1
    for y, rx, rz in rows:
        for i in range(col):
            a = math.tau * (i % segs) / segs + math.pi; e = 2 / 2.3; sa, ca = math.sin(a), math.cos(a)
            x = math.copysign(abs(sa) ** e, sa) * rx; vs.append((x, y, math.copysign(abs(ca) ** e, ca) * rz)); uv.append((104 * i / segs, y * 100))
            if y < .80:
                q = min(1, (.80 - y) / .22) * .72; l = .5 + .5 * max(-1, min(1, x / .09)); wt.append({"hips": 1 - q, "thigh.L": q * l, "thigh.R": q * (1 - l)})
            elif y < .92: wt.append({"hips": .7, "spine": .3})
            elif y < 1.08: wt.append({"spine": .6, "chest": .4})
            else: wt.append({"chest": 1.0})
    for j in range(len(rows) - 1):
        for i in range(segs): f.append([j * col + i, j * col + i + 1, (j + 1) * col + i + 1, (j + 1) * col + i])
    f.append([(len(rows) - 1) * col + i for i in range(segs)]); f.append(list(range(segs))[::-1])
    cols = lambda p: W
    idx = m.add(vs, f, cols, kind=A, grad=.05, uv2=uv)
    for i, q in enumerate(idx): m.wts[q] = wt[i]
    pts = [(vs[i][0] * 1.012, .524, vs[i][2] * 1.012) for i in range(segs)] + [(vs[0][0] * 1.012, .524, vs[0][2] * 1.012)]
    loft(m, along(pts, [(.006, .016)] * (segs + 1), [wt[i % segs] for i in range(segs + 1)], up=(0, 1, 0)), W, slot=C, segs=6, grad=0)
    with rigid(m, "chest"):
        m.box((0, 1.02, .116), (.040, .195, .016), W, bevel=.006, kind=C, grad=0)
        for i in range(4): m.ball((0, 1.05 + .042 * i, .128 - .003 * i), .0085, W, segs=8, rings=5, kind=B, grad=0)
        m.tube([(math.sin(a) * .073, 1.240 + .008 * (1 - math.cos(a)) / 2, math.cos(a) * .064) for a in [math.radians(14 + 332 * i / 18) for i in range(19)]], .013, W, kind=C, segs=8, grad=0)
    for s, k in SIDES: sleeve(m, s, k, 1.72, [.054, .073, .068, .064, .062, .063, .062, .061], cuff=(.063, C))
    return m


# ---- bottoms -------------------------------------------------------------------
def seat(m, slot=A, r=1.0):
    loft(m, [((0, .745, 0), .040 * r, .066 * r, {"hips": 1}, 2.4), ((0, .775, -.002), .128 * r, .104 * r, {"hips": 1}, 2.5), ((0, .83, -.004), .150 * r, .116 * r, {"hips": 1}, 2.5), ((0, .885, 0), .146 * r, .110 * r, {"hips": 1}, 2.5)], W, slot=slot, segs=24, grad=.03)
    loft(m, [((0, .868, 0), .148 * r, .112 * r, {"hips": 1}, 2.5), ((0, .876, 0), .153 * r, .117 * r, {"hips": 1}, 2.5), ((0, .902, 0), .152 * r, .116 * r, {"hips": 1}, 2.5), ((0, .908, 0), .142 * r, .106 * r, {"hips": 1}, 2.5)], W, slot=C, segs=24, grad=0)


def trouser(m, s, k, ts, radii, slot=A, **kw):
    P, w = leg_path(s, k, ts); loft(m, along(P, [q * (.97 if t < .3 else .88) for q, t in zip(radii, ts)], w, power=2.2), W, slot=slot, segs=18, grad=.03, **kw)


def bottom_jeans():
    m = garment("bottom_jeans"); seat(m)
    for s, k in SIDES:
        trouser(m, s, k, [-.06, .12, .35, .65, .9, 1.0, 1.1, 1.4, 1.75, 1.86], [.070, .087, .084, .076, .072, .071, .071, .069, .067, .067])
        trouser(m, s, k, [1.77, 1.79, 1.95, 1.97], [.068, .077, .077, .066], slot=B)
        with rigid(m, "hips"):
            m.tube([(s * .085, .862, .106), (s * .108, .835, .100), (s * .138, .826, .070)], .004, W, kind=C, segs=6, grad=0)
            with m.push((s * .070, .80, -.118), rx=-4): m.prism([(-.034, -.034), (.034, -.034), (.034, .030), (0, .040), (-.034, .030)][::-1], -.010, shade(W, .92), kind=A, grad=0)
    return m


def bottom_joggers():
    m = garment("bottom_joggers"); seat(m)
    for s, k in SIDES:
        trouser(m, s, k, [-.06, .12, .35, .65, .9, 1.0, 1.1, 1.4, 1.68, 1.82, 1.86], [.070, .089, .088, .082, .077, .075, .074, .070, .062, .054, .046])
        trouser(m, s, k, [1.80, 1.82, 1.94, 1.96], [.044, .047, .046, .040], slot=B)
        ts = [.06, .3, .6, .9, 1.0, 1.1, 1.4, 1.7]; P, w = leg_path(s, k, ts)
        P = [(x + s * r, y, z) for (x, y, z), r in zip(P, [.080, .076, .069, .063, .061, .060, .057, .049])]
        loft(m, along(P, [(.009, .020)] * 8, w, up=(0, 0, 1)), W, slot=C, segs=8, grad=0)
    return m


def bottom_shorts():
    m = garment("bottom_shorts"); seat(m, r=1.02)
    for s, k in SIDES:
        trouser(m, s, k, [-.06, .12, .35, .6, .82], [.072, .091, .092, .091, .092])
        trouser(m, s, k, [.76, .78, .86, .88], [.090, .096, .096, .086], slot=B)
    return m


def bottom_skirt():
    m = garment("bottom_skirt"); seat(m); n = 32; vs, f, wt = [], [], []
    rows = [(.90, .146, .110, 0), (.80, .176, .142, .003), (.68, .212, .180, .009), (.56, .240, .212, .014), (.55, .232, .204, .014)]
    col = n + 1; uv = []
    for y, rx, rz, pl in rows:
        for i in range(col):
            a = math.tau * (i % n) / n + math.pi; g = 1 + (pl / rx) * (1 if i % 2 else -1); x = math.sin(a) * rx * g; vs.append((x, y, math.cos(a) * rz * g)); uv.append((117 * i / n, y * 100))
            q = min(1, max(0, (.86 - y) / .25)) * .7; l = .5 + .5 * max(-1, min(1, x / .10)); wt.append({"hips": 1 - q, "thigh.L": q * l, "thigh.R": q * (1 - l)})
    for j in range(len(rows) - 1):
        for i in range(n): f.append([j * col + i, (j + 1) * col + i, (j + 1) * col + i + 1, j * col + i + 1])
    f.append([(len(rows) - 1) * col + i for i in range(n)][::-1])
    idx = m.add(vs, f, W, kind=A, grad=.06, uv2=uv)
    for i, q in enumerate(idx): m.wts[q] = wt[i]
    pts = [vs[3 * col + i] for i in range(n)] + [vs[3 * col]]
    loft(m, along([(x * 1.01, .572, z * 1.01) for x, y, z in pts], [(.006, .012)] * (n + 1), [wt[3 * col + i % n] for i in range(n + 1)], up=(0, 1, 0)), W, slot=B, segs=6, grad=0)
    return m


# ---- shoes ----------------------------------------------------------------------
def shoe(m, s, k, high=False, runner=False):
    x = s * .102; fw, tw = {"foot" + k: 1.0}, {"foot" + k: .35, "toe" + k: .65}
    X, Y = V((1, 0, 0)), V((0, 1, 0)); basis = (X, Y)
    # upper: rings from heel to toe
    prof = [(-.072, .034, .036, .052), (-.062, .050, .056, .060), (-.03, .060, .064, .068), (.02, .060, .058, .062), (.06, .062, .045, .050), (.10, .066, .037, .044), (.145, .064, .032, .040), (.180, .050, .025, .034), (.194, .030, .014, .030)]
    loft(m, [((x + s * .004 * i / 8, .030 + cy, z), rx, ry, fw if z < .09 else tw, 2.5, basis) for i, (z, rx, ry, cy) in enumerate(prof)], W, slot=A, shine=.15, segs=18, grad=.04)
    # sole
    b = 1.12; sole = [(-.080, .036), (-.068, .056), (-.03, .066), (.03, .064), (.08, .070), (.13, .073), (.175, .062), (.203, .034)]
    loft(m, [((x + s * .004 * i / 7, (.026 if not runner else .030) + (.006 if z > .16 else 0) + (.010 if runner and z < -.03 else 0), z), rx, .026 if not runner else .031, fw if z < .09 else tw, 4.0, basis) for i, (z, rx) in enumerate(sole)], W, slot=B, shine=.1, segs=20, grad=.02)
    # toe cap, laces, tongue, tab
    with rigid(m, tw):
        m.ball((x + s * .004, .060, .158), (.056, .026, .038), W, segs=16, rings=8, kind=B if not runner else C, par=.2, grad=0)
    with rigid(m, fw):
        for i in range(4):
            z = .050 + .023 * i; y = .116 - .0135 * i
            m.tube([(x - .030, y - .006, z), (x, y + .003, z), (x + .030, y - .006, z)], .0062, W, kind=C, segs=6, grad=0)
        with m.push((x, .112, .034), rx=-22): m.box((0, 0, 0), (.050, .052, .016), W, bevel=.007, kind=B if not runner else A, grad=0)
        m.box((x, .080, -.080), (.026, .050, .014), W, bevel=.006, kind=C, grad=0)
        for q in (-1, 1):   # side flash
            with m.push((x + q * .0595, .074, .012), rz=0, rx=0): m.ball((0, 0, 0), (.006, .013, .040), W, segs=10, rings=6, kind=C, grad=0)
    top = [((x, .112, -.016), .046, .050), ((x, .132, -.016), .049, .052), ((x, .140, -.016), .040, .043)]
    if high: top = [((x, .100, -.014), .048, .053), ((x, .150, -.016), .050, .054), ((x, .190, -.017), .053, .056), ((x, .198, -.017), .045, .048)]
    loft(m, [(c, a, b_, {"foot" + k: .8, "shin" + k: .2} if c[1] > .13 else fw, 2.2) for c, a, b_ in top], W, slot=B if not high else A, shine=.1, segs=16, grad=0)
    if high:
        with rigid(m, {"foot" + k: .8, "shin" + k: .2}):
            m.ball((x + s * .050, .158, -.012), (.006, .018, .018), W, segs=12, rings=6, kind=C, grad=0)


def shoes_sneaker():
    m = garment("shoes_sneaker"); [shoe(m, s, k) for s, k in SIDES]; return m


def shoes_hightop():
    m = garment("shoes_hightop"); [shoe(m, s, k, high=True) for s, k in SIDES]; return m


def shoes_runner():
    m = garment("shoes_runner"); [shoe(m, s, k, runner=True) for s, k in SIDES]; return m


# ---- hair ------------------------------------------------------------------------
def scalp(m, off=.016, front=1.625, back=1.33, side=1.49, tone=W, slot=1, ear=.10):
    """A cap that follows the skull above a hairline."""
    segs, rings = 36, 26; dirs = sphere_dirs(segs, rings); pts = []

    def line(a):   # hairline height by angle: 0 = front, pi = back
        f = (1 + math.cos(a)) / 2
        return side + (front - side) * max(0, f * 2 - 1) ** .6 if f > .5 else back + (side - back) * (f * 2) ** 1.4
    keep = []
    for d in dirs:
        p = head_point(d, False); a = math.atan2(d[0], d[2]); h = line(a); above = p.y > h
        if not above and p.y > h - .09: p = sph(math.degrees(a), h, 1.0)   # points under the hairline slide up onto it, so the edge is smooth
        t = max(0, min(1, (p.y - h) / .05)); n = (p - HC).normalized(); pts.append(tuple(p + n * (off * t ** .5 + .001))); keep.append(above)
    f = [q for q in sphere_faces(segs, rings) if any(keep[i] for i in q)]
    used = sorted({i for q in f for i in q}); mp = {o: i for i, o in enumerate(used)}
    idx = m.add([pts[i] for i in used], [[mp[i] for i in q] for q in f], tone, kind=slot, par=.35, grad=.10)
    for i in idx: m.wts[i] = {"head": 1.0}


def lock(m, path, r, flat=.55, w=None, tone=W, slot=1, segs=10, n=9, taper=.9):
    """A chunky strand. path: 3-4 control points (Bezier)."""
    P = [V(p) for p in path]

    def bez(t):
        q = P[:]
        while len(q) > 1: q = [q[i].lerp(q[i + 1], t) for i in range(len(q) - 1)]
        return q[0]
    pts = [bez(i / (n - 1)) for i in range(n)]; rad = []
    for i in range(n):
        t = i / (n - 1); k = (math.sin(math.pi * min(1, .28 + t * .72)) ** .7) if t < .999 else .06
        k = max(.07, min(1, .16 + t * 4.0) ** .8 * (1 - taper * t ** 2.2)); rad.append((r * k, r * k * flat))
    ws = w if isinstance(w, list) else [w or {"head": 1.0}] * n
    c = HC; mid = pts[n // 2]; up = (mid - c).normalized()
    # rings: wide side lies flat against the skull
    R = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized(); q = up - t * up.dot(t)
        q = q.normalized() if q.length > 1e-3 else t.orthogonal().normalized(); u = q.cross(t).normalized()
        R.append((p, rad[i][0], rad[i][1], ws[i], 2.0, (u, q)))
    loft(m, R, tone, slot=slot, shine=.35, segs=segs, grad=.09)


def sph(a, h, r=1.0):
    """Point near the skull: angle a in degrees (0 front, 90 left), height h in metres, r scale."""
    y = max(-.98, min(.98, (h - HC.y) / HR.y)); c = math.sqrt(1 - y * y); t = math.radians(a)
    p = head_point((math.sin(t) * c, y, math.cos(t) * c), False); return HC + (p - HC) * r


def hair_quiff():
    """Swept up and back from the face in heavy strands, like it has seen some wind."""
    m = garment("hair_quiff"); scalp(m, off=.018, front=1.640, side=1.52, back=1.36); import random; rnd = random.Random(8)
    for row in range(3):
        n_ = 11 - row * 2
        for i in range(n_):
            a = (-60 + 120 * i / (n_ - 1)) * (1 - .10 * row); k = max(0, 1 - abs(a - 8) / 78); h = 1.652 + .034 * row - .040 * (abs(a) / 60) ** 2; up = (.052 + .062 * k) * (1 - .10 * row) + rnd.uniform(-.010, .012); lean = .030 + rnd.uniform(-.012, .016)
            p = sph(a, h, .995); q = sph(a, h + .012, 1.09) + V((lean * .2, up * .85, .012)); e = sph(a * .82 + 8, min(1.735, h + .05), 1.05) + V((lean, up * 1.05, -.045)); f = sph(180 - a * .55, 1.715, 1.04) + V((lean * 1.2, .012 + rnd.uniform(0, .018), .035 * (2 - row)))
            lock(m, [p, q, e, f], rnd.uniform(.036, .046), flat=.62, n=12, taper=.80)
    for a in range(-160, 181, 22):
        if abs(a) > 64: lock(m, [sph(a, 1.69, 1.0), sph(a + rnd.uniform(-6, 6), 1.60, 1.13), sph(a, 1.47, 1.08), sph(a + rnd.uniform(-5, 5), 1.365 if abs(a) > 100 else 1.44, 1.03)], rnd.uniform(.032, .040), flat=.40)
    for q in (1, -1): lock(m, [sph(q * 70, 1.60, 1.0), sph(q * 76, 1.55, 1.08), sph(q * 76, 1.47, 1.04), sph(q * 73, 1.425, 1.01)], .020, flat=.5); lock(m, [sph(q * 28, 1.645, 1.02), sph(q * 34, 1.655, 1.17), sph(q * 46, 1.600, 1.14), sph(q * 50, 1.560, 1.07)], .017, flat=.5)
    return m


def hair_crop():
    m = garment("hair_crop"); scalp(m, off=.013, front=1.630, side=1.515, back=1.36, tone=lambda p: mix((.62, .62, .62), W, max(0, min(1, (p[1] - 1.50) / .12))))
    for j, h in enumerate((1.665, 1.70, 1.728)):
        for i in range(9 - j * 2):
            a = -72 + 144 * i / max(1, 8 - j * 2); p = sph(a, h, 1.0); e = sph(a * .9, h - .012, 1.16) + V((0, .010, .012))
            lock(m, [p, sph(a, h + .02, 1.15), e], .034, flat=.6, n=6, segs=8)
    return m


def hair_curls():
    """Loose corkscrew curls to the shoulder."""
    m = garment("hair_curls"); scalp(m, off=.020, front=1.640, side=1.50, back=1.33); import random; rnd = random.Random(4); ws = strands(0)
    for ring, (h, n_, drop, r0) in enumerate([(1.735, 7, .30, .030), (1.700, 13, .34, .032), (1.640, 17, .30, .032), (1.560, 15, .22, .030)]):
        for i in range(n_):
            a = 360 * i / n_ + ring * 11 + rnd.uniform(-7, 7); aa = (a + 180) % 360 - 180; L = drop * rnd.uniform(.82, 1.12)
            if h < 1.65 and abs(aa) < 62: continue
            front = abs(aa) < 52
            if front: L *= .42; aa_ = aa + (26 if aa > 0 else -26)
            else: aa_ = aa * 1.03
            s = sph(aa, h, 1.02); o = V((math.sin(math.radians(aa_)), 0, math.cos(math.radians(aa_)))); t1 = V((0, 1, 0)); side = o.cross(t1); pts, rad = [], []; N = 15; turns = L * 9; ph = rnd.uniform(0, 6)
            base = sph(aa_, h, 1.16 if not front else 1.14)
            for j in range(N):
                t = j / (N - 1); out = o * (.030 * math.sin(math.pi * min(1, t * 1.4)) + .030 * t); q = s.lerp(base, min(1, t * 3.5)) + out + V((0, .022 * math.sin(math.pi * min(1, t * 2)) - L * t ** 1.15, 0)); w = .016 * min(1, t * 4); pts.append(q + side * (math.cos(ph + t * turns * math.tau) * w) + o * (math.sin(ph + t * turns * math.tau) * w)); rad.append(r0 * (.35 + .65 * math.sin(math.pi * min(1, .2 + t * .72)) ** .6) * rnd.uniform(.9, 1.1))
            W2 = [{"head": 1.0} if p.y > 1.40 else {"head": .5, "hair1": .5} for p in pts]; loft(m, along(pts, [(r, r * .8) for r in rad], W2), W, slot=1, shine=.35, segs=7, grad=.05)
    return m


def strands(ws_mode):
    return [{"head": 1.0}, {"head": 1.0}, {"head": .85, "hair1": .15}, {"head": .5, "hair1": .5}, {"hair1": 1.0}, {"hair1": .8, "hair2": .2}, {"hair1": .4, "hair2": .6}, {"hair2": 1.0}, {"hair2": 1.0}]


def fringe(m, part=1):
    for a, e, r in [(part * 12, -62, .058), (part * 6, -40, .050), (part * 16, 58, .054), (part * 20, 78, .048)]:
        lock(m, [sph(a, 1.735, 1.02), sph((a + e) / 2, 1.70, 1.17), sph(e, 1.62, 1.15), sph(e * 1.18, 1.525, 1.09)], r, flat=.42)


def hair_long():
    m = garment("hair_long"); scalp(m, off=.018, front=1.655, side=1.50, back=1.30); fringe(m, -1); ws = strands(0)
    for a in (84, 108, 132, 156, 180, 204, 228, 252, 276):
        s = sph(a, 1.68, 1.02); b = V((math.sin(math.radians(a)) * .195, 0, math.cos(math.radians(a)) * .17 - .05))
        side = abs(math.sin(math.radians(a)))
        lock(m, [s, sph(a, 1.56, 1.22), V((b.x * 1.04, 1.30, b.z)), V((b.x * .92, 1.13, b.z - .035)), V((b.x * .72, 1.00 + .05 * side, b.z - .012))], .062, flat=.42, w=ws, taper=.75)
    return m


def hair_bun():
    m = garment("hair_bun"); scalp(m, off=.018, front=1.655, side=1.505, back=1.33); fringe(m, 1)
    for a in range(95, 266, 24): lock(m, [sph(a, 1.40, 1.02), sph(a, 1.52, 1.14), sph(180 + (a - 180) * .5, 1.67, 1.13), V((0, 1.735, -.10))], .044, flat=.4)
    with rigid(m, "head"):
        m.blob((0, 1.790, -.105), (.090, .080, .085), W, seed=3, rough=.12, sub=3, kind=1, par=.35, grad=.12)
        with m.push((0, 1.735, -.095), rx=-32): m.tube([(math.sin(math.tau * i / 16) * .062, 0, math.cos(math.tau * i / 16) * .062) for i in range(16)], .015, W, closed=True, kind=2, segs=8, grad=0)
        for i in range(5):
            a = math.tau * i / 5; m.ball((.082 + math.cos(a) * .017, 1.752 + math.sin(a) * .017, -.045), .0125, W, segs=8, rings=5, kind=3, grad=0)
        m.ball((.084, 1.752, -.036), .010, "#ffc928", segs=8, rings=5, grad=0)
    return m


def hair_braid():
    m = garment("hair_braid"); scalp(m, off=.018, front=1.655, side=1.505, back=1.32); fringe(m, 1)
    for a in range(95, 266, 24): lock(m, [sph(a, 1.62, 1.02), sph(a, 1.56, 1.13), sph(180 + (a - 180) * .5, 1.46, 1.12), V((0, 1.40, -.205))], .044, flat=.4)
    n = 9
    for i in range(n):
        t = i / (n - 1); y = 1.395 - .40 * t; r = .046 * (1 - .42 * t); z = -.222 - .012 * math.sin(t * 3)
        w = {"head": 1 - min(1, t * 3), "hair1": min(1, t * 3)} if t < .34 else {"hair1": 1 - (t - .34) / .66, "hair2": (t - .34) / .66}
        with rigid(m, w):
            for s in (1, -1):
                with m.push((s * r * .42, y - (0 if s > 0 else .022), z), rz=s * 32): m.ball((0, 0, 0), (r * .72, r * .92, r * .66), W, segs=10, rings=7, kind=1, par=.35, grad=.08)
    with rigid(m, "hair2"):
        m.tube([(math.sin(math.tau * i / 12) * .024, .965, -.232 + math.cos(math.tau * i / 12) * .024) for i in range(12)], .011, W, closed=True, kind=2, segs=6, grad=0)
        m.ball((0, .925, -.232), (.028, .040, .026), W, segs=10, rings=7, kind=1, par=.35)
    with rigid(m, "head"):
        for i in range(6):   # jasmine at the top of the braid
            a = math.radians(-80 + 32 * i); m.ball((math.sin(a) * .060, 1.425 + math.cos(a) * .030, -.218), .015, "#fffdf2", segs=8, rings=5, grad=0)
    return m


def hair_bob():
    m = garment("hair_bob"); scalp(m, off=.018, front=1.655, side=1.49, back=1.31)
    for a in range(66, 295, 19):
        e = V((math.sin(math.radians(a)) * .200, 1.345, math.cos(math.radians(a)) * .190 - .012)); inn = e * 1; inn.x *= .90; inn.z *= .90; inn.y -= .038
        lock(m, [sph(a, 1.71, 1.02), sph(a, 1.60, 1.25), e + V((0, .07, 0)), e, inn], .058, flat=.45, taper=.55)
    for i in range(6):
        a = -45 + 18 * i; lock(m, [sph(a * .5, 1.735, 1.02), sph(a * .8, 1.70, 1.17), sph(a, 1.635, 1.12), sph(a * 1.05, 1.590, 1.07)], .044, flat=.4, taper=.6)
    return m


def hair_wrap():
    """A wrapped turban."""
    m = garment("hair_wrap"); scalp(m, off=.012, front=1.62, side=1.50, back=1.36, slot=1)
    for i in range(5):
        for s in (1, -1):
            h = 1.585 + .036 * i; r = 1.19 - .035 * i; pts = []
            for j in range(11):
                a = 180 * j / 10; pts.append(sph(s * a, h + .055 * (1 - j / 10) * (1 - i * .1) - .045 * (j / 10), r))
            lock(m, pts[::2], .046, flat=.55, n=13, taper=.12, tone=shade(W, .90 + .025 * i), slot=2 if i % 5 == 4 else 1)
    with rigid(m, "head"):
        m.ball((0, 1.700, -.006), (.178, .110, .190), shade(W, .94), segs=22, rings=12, kind=1, grad=.10)
        m.ball(tuple(sph(0, 1.655, 1.28)), (.022, .028, .012), W, segs=10, rings=6, kind=3, par=.8, grad=0)
    return m


# ---- facial hair --------------------------------------------------------------------
def beard_line(a):
    """Upper edge of a beard by angle in degrees: level with the lower lip in front, up past the mouth corners, then along the cheek to the ear."""
    a = abs(a); return 1.340 + .030 * ramp(6, 24, a) + .034 * ramp(22, 40, a) + .100 * ramp(48, 86, a)


def beard_sheet(m, thick, drop=0.0, wide=88, foot=1.262, line=beard_line, tone=W, seed=2, ragged=.004):
    import random; rnd = random.Random(seed); n, rows = 45, 9; g = []; jag = [rnd.uniform(-1, 1) * ragged for _ in range(n)]
    for j in range(rows):
        t = j / (rows - 1)
        for i in range(n):
            a = -wide + 2 * wide * i / (n - 1); hi = line(a) + jag[i] * .6; lo = min(hi - .012, foot + .058 * ramp(30, 88, abs(a)) + jag[i]); h = hi + (lo - hi) * t; p = sph(a, h, 1.0)
            if abs(a) < 60 and h > 1.29: f = on_face(p.x, h); p = V((p.x, h, max(p.z, f.z)))
            k = math.sin(math.pi * min(1, .10 + t * .75)) ** .6; o = V((math.sin(math.radians(a)), 0, math.cos(math.radians(a)))); g.append(p + o * (.0020 + thick * k) + V((0, -drop * t ** 1.5 * math.cos(math.radians(a * .9)) ** 2, 0)))
    patch(m, g, n, rows, tone, slot=1, shine=.12); return g


def moustache(m, wide=.066, r=.0135, curl=0.0):
    for q in (1, -1):
        for j, (dy, k) in enumerate(((.0050, 1.0), (-.0010, .9))):
            pts = [on_face(q * x, 1.4060 + dy - y, .0050) for x, y in ((.003, 0), (wide * .45, .004), (wide * .85, .016), (wide, .026))]
            if curl: pts[-1] += V((q * .016, curl, .004)); pts[-2] += V((q * .004, -.004, .002))
            lock(m, pts, r * k, flat=.60, n=10, segs=8, taper=.92)


def beard_moustache():
    m = garment("beard_moustache"); moustache(m, curl=.034); add_strong(m); return m


def beard_goatee():
    m = garment("beard_goatee"); moustache(m, wide=.058, r=.0095)
    beard_sheet(m, .011, drop=.012, wide=24, line=lambda a: 1.338 + .058 * ramp(12, 24, abs(a)), foot=1.262); add_strong(m); return m


def beard_stubble():
    m = garment("beard_stubble"); beard_sheet(m, .0022, ragged=.003); n = 23
    g = [on_face(-.062 + .124 * i / (n - 1), 1.4000 + .0130 * (1 - j) + .0030 * (1 - j) - .018 * abs(-1 + 2 * i / (n - 1)) ** 2.2, .0022) for j in range(3) for i in range(n)]
    patch(m, g, n, 3, W, slot=1, shine=.02); add_strong(m); return m


def beard_full():
    m = garment("beard_full"); beard_sheet(m, .024, drop=.052, ragged=.005); moustache(m, wide=.070, r=.0150); import random; rnd = random.Random(5)
    for i in range(17):   # locks give the lower edge a drawn outline
        a = -70 + 140 * i / 16; c = math.cos(math.radians(a)); s = sph(a, 1.325 + .030 * ramp(30, 70, abs(a)), 1.09); e = sph(a, 1.262 + .050 * ramp(30, 80, abs(a)), 1.07) + V((0, -.054 * c * c + rnd.uniform(-.008, .006), .010 * c)); lock(m, [s, (s + e) * .5 + V((math.sin(math.radians(a)) * .012, 0, .012 * c)), e], rnd.uniform(.020, .027), flat=.55, n=8, segs=8)
    add_strong(m); return m


# ---- accessories --------------------------------------------------------------------
def acc_glasses():
    m = garment("acc_glasses")
    with rigid(m, "head"):
        for s in (1, -1):
            c = on_face(s * EYE_X, 1.508); c.z += .030
            with m.push(tuple(c), ry=s * 13):
                m.tube([(math.sin(math.tau * i / 20) * .054, math.cos(math.tau * i / 20) * .047, 0) for i in range(20)], .0062, W, closed=True, kind=1, par=.6, segs=8, grad=0)
            m.tube([(c.x + s * .050, 1.515, c.z - .012), (s * .172, 1.512, .10), (s * .186, 1.500, -.01)], .0052, W, kind=1, par=.6, segs=6, grad=0)
        z = on_face(0, 1.505).z + .020
        m.tube([(-.022, 1.512, z), (0, 1.519, z + .004), (.022, 1.512, z)], .0052, W, kind=1, par=.6, segs=6, grad=0)
    return m


def acc_headphones():
    m = garment("acc_headphones")
    with rigid(m, "head"):
        m.tube([(math.sin(a) * .214, 1.485 + math.cos(a) * .292, -.012) for a in [math.radians(-92 + 184 * i / 20) for i in range(21)]], .0165, W, kind=1, par=.3, segs=10, grad=0)
        for s in (1, -1):
            with m.push((s * .186, 1.475, -.006), rz=-s * 90):
                m.cyl((0, 0, 0), .060, .036, W, segs=20, bevel=.014, kind=2, par=.1, grad=0); m.cyl((0, .030, 0), .053, .022, W, segs=20, bevel=.010, kind=1, par=.4, grad=0); m.cyl((0, .050, 0), .026, .006, W, segs=16, bevel=.003, kind=3, par=.6, grad=0)
    return m


def acc_backpack():
    m = garment("acc_backpack")
    with rigid(m, {"chest": .75, "spine": .25}):
        m.box((0, .885, -.196), (.225, .300, .115), W, bevel=.046, seg=4, kind=1, par=.1, grad=.05)
        m.box((0, .905, -.268), (.165, .125, .050), W, bevel=.020, seg=3, kind=2, par=.1, grad=.03)
        m.box((0, 1.118, -.205), (.200, .070, .116), W, bevel=.030, seg=3, kind=2, par=.1, grad=.03)
        m.box((0, 1.100, -.264), (.030, .060, .014), W, bevel=.005, kind=3, par=.6, grad=0)
        m.tube([(-.030, 1.188, -.185), (-.026, 1.220, -.185), (.026, 1.220, -.185), (.030, 1.188, -.185)], .008, W, kind=3, segs=6, grad=0)
        for s in (1, -1):
            P = [(s * .078, 1.165, -.150), (s * .092, 1.228, -.050), (s * .096, 1.205, .070), (s * .104, 1.110, .134), (s * .128, 1.000, .110), (s * .160, .925, .000), (s * .110, .915, -.150)]
            loft(m, along(P, [(.018, .010)] * 7, {"chest": .8, "spine": .2}, up=None), W, slot=2, segs=8, grad=0)
    return m


def acc_cap():
    m = garment("acc_cap")
    with rigid(m, "head"):
        with m.push((0, 1.596, -.006), rx=-9, s=(.86, 1, .985)):
            vs = [(.236, -.010), (.240, .02), (.234, .07), (.205, .13), (.140, .175), (.05, .195), (0, .197)]
            m.lathe((0, 0, 0), vs, W, segs=28, squash=1.02, kind=1, par=.05, grad=.05)
            m.lathe((0, 0, 0), [(.2405, -.014), (.2465, -.006), (.2465, .020), (.2405, .026)], W, segs=28, squash=1.02, kind=2, grad=0)
            m.ball((0, .198, 0), (.016, .009, .016), W, segs=10, rings=5, kind=2, grad=0)
            # brim
            n = 15; pts = []
            for y in (0, .012):
                for j, o in enumerate((0, .5, 1)):
                    for i in range(n):
                        a = math.radians(-62 + 124 * i / (n - 1)); r = .232 + .125 * o * math.cos(a * .95) ** .7
                        pts.append((math.sin(a) * (.232 + .02 * o), y - .010 * o - .030 * o * (math.sin(a) ** 2), math.cos(a) * r * 1.02))
            f = []; o = 3 * n
            for j in range(2):
                for i in range(n - 1):
                    q = [j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i]; f += [q, [o + x for x in q[::-1]]]
            for i in range(n - 1): f.append([2 * n + i, 2 * n + i + 1, o + 2 * n + i + 1, o + 2 * n + i])
            m.add(pts, f, W, kind=2, grad=0, flip=False)
        m.ball((0, 1.665, .222), (.030, .030, .010), W, segs=14, rings=6, kind=3, grad=0)
    return m


PARTS = [body, top_hoodie, top_tee, top_jacket, top_kurta, bottom_jeans, bottom_joggers, bottom_shorts, bottom_skirt, shoes_sneaker, shoes_hightop, shoes_runner,
         hair_quiff, hair_crop, hair_curls, hair_long, hair_bun, hair_braid, hair_bob, hair_wrap, beard_moustache, beard_goatee, beard_stubble, beard_full, acc_glasses, acc_headphones, acc_backpack, acc_cap]


def build(out):
    from motion import animate
    reset(); rig = armature(); total = {}
    for fn in PARTS:
        m = fn(); m.fit(); total[m.name] = m.tris(); m.build(ao=True, dist=.35, rays=26, ground=False, strength=1.0, armature=rig)
    animate(rig)
    export(out / "people.glb", export_animations=True, export_animation_mode='ACTIONS', export_skins=True, export_morph=True, export_morph_normal=False,
           export_force_sampling=True, export_optimize_animation_size=True, export_def_bones=False, export_rest_position_armature=True)
    print("people:", sum(total.values()), "triangles in", len(total), "parts;", {k: v for k, v in total.items() if v > 3500})
