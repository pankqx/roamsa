"""Central City's ground: island, roads, pavements, plaza, park and pier. x is east, z is south.

Large surfaces are cut on a 5 m grid so they can bend with the planet.
"""
from kit import *
from buildings import CREAM, INK, GOLD, RED, CORAL, MARI, TEAL, ROSE, IRIS, MINT, LEAFC, STONE

ROAD_HALF, INNER, OUTER, CIRCLE_IN, CIRCLE_OUT, KERB = 6, 78, 90, 26, 37, .14
C_ROAD, C_PAVE, C_KERB, C_GRASS, C_LINE = "#565c74", "#dfcaae", "#f6e8d2", "#7ccb5b", "#fff7e6"
SEA = -1.0


PEAKS = ((-92, -196, 66, 38), (-150, -170, 52, 40), (84, -204, 78, 40), (142, -176, 56, 42), (34, -232, 46, 34), (-34, -236, 50, 36), (176, -96, 34, 36), (-178, -84, 38, 38), (-172, 20, 20, 34), (172, 26, 18, 34))


def smoothstep(a, b, x): t = max(0, min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t)


def height(x, z):
    """Island surface. The district is flat, hills rise behind it and the south slopes into the sea."""
    dx, dn, ds = max(0, abs(x) - 118), max(0, -z - 124), max(0, z - 108)
    d = math.hypot(dx, dn); n = math.sin(x * .031 + 1.3) * math.cos(z * .027) + .5 * math.sin(x * .071 + z * .05)
    h = -.06 + smoothstep(0, 46, d) * (9 + 4 * n + (7 if z < -100 else 0))
    for px, pz, top, wide in PEAKS:        # mountains
        q = math.hypot(x - px, z - pz) / wide
        if q < 2.6 and d > 0: h += top * math.exp(-q * q * 1.25) * (1 + .16 * math.sin(x * .16 + z * .11) * q) * smoothstep(0, 26, d)
    p = math.hypot(x, z + 168); h = 7 + (h - 7) * smoothstep(20, 40, p) if p < 40 else h     # terrace for the spire
    ramp = smoothstep(9, 6, abs(x)) if -152 < z < -116 else 0
    if ramp and p >= 18: h = h + (-.06 + 7.06 * smoothstep(-120, -150, z) - h) * ramp
    r = math.hypot(x * .94, (z + 20) * (.84 if z < -20 else 1)); edge = 178 + 9 * math.sin(math.atan2(x, z) * 5) + 34 * smoothstep(60, -90, z)
    h = h * (1 - smoothstep(edge - 42, edge, r)) - 6 * smoothstep(edge - 26, edge + 26, r)
    if ds > 0: h = min(h, -.06 - ds * .058 - .0006 * ds * ds) if abs(x) < 118 else h - ds * .05 * smoothstep(190, 118, abs(x))
    return h


def corner(cx, cz, r, a0, a1, n=6): return [(cx + math.cos(math.radians(a0 + (a1 - a0) * i / n)) * r, cz + math.sin(math.radians(a0 + (a1 - a0) * i / n)) * r) for i in range(n + 1)]


def block(sx, sz, i=0.0):
    """One quadrant, inset by i metres, as an (x, z) outline."""
    a, b, R = ROAD_HALF + i, INNER - i, CIRCLE_OUT + i; e = math.sqrt(R * R - a * a); r1, r2 = max(1.5, 5 - i * .6), max(2, 8 - i * .6); t0 = math.degrees(math.atan2(a, e))
    p = [(math.cos(math.radians(t0 + (90 - 2 * t0) * k / 12)) * R, math.sin(math.radians(t0 + (90 - 2 * t0) * k / 12)) * R) for k in range(13)][::-1]
    p = [(e, a)] + corner(b - r1, a + r1, r1, -90, 0) + corner(b - r2, b - r2, r2, 0, 90) + corner(a + r1, b - r1, r1, 90, 180) + [(a, e)] + p[1:-1]
    p = [(x * sx, z * sz) for x, z in p]; return p if sx * sz > 0 else p[::-1]


def rounded(h, r, n=8): return corner(h - r, h - r, r, 0, 90, n) + corner(-h + r, h - r, r, 90, 180, n) + corner(-h + r, -h + r, r, 180, 270, n) + corner(h - r, -h + r, r, 270, 360, n)


def band(m, a, b, y, c, **kw):
    """Strip between two outlines with the same number of points."""
    n = len(a); v = [(x, y, z) for x, z in a] + [(x, y, z) for x, z in b]
    f = [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]; p, q, r = (Vector(v[i]) for i in f[0][:3])
    m.add(v, f, c, grad=0, flip=(q - p).cross(r - p).y < 0, **kw)


def skirt(m, a, y0, y1, c, out=0.0, **kw):
    n = len(a); cx, cz = sum(p[0] for p in a) / n, sum(p[1] for p in a) / n; o = []
    for i in range(n):
        (px, pz), (qx, qz) = a[i - 1], a[(i + 1) % n]; tx, tz = qx - px, qz - pz; L = math.hypot(tx, tz) or 1; nx, nz = tz / L, -tx / L; o.append((nx, nz))
    s = 1 if sum((a[i][0] - cx) * o[i][0] + (a[i][1] - cz) * o[i][1] for i in range(n)) > 0 else -1
    v = [(x, y1, z) for x, z in a] + [(a[i][0] + o[i][0] * s * out, y0, a[i][1] + o[i][1] * s * out) for i in range(n)]
    m.add(v, [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], c, grad=0, flip=s > 0, **kw)


def slab_block(m, col, outline, inner, top, kind, inner_c, inner_kind, y=KERB):
    m.flat(outline, y, top, kind=kind); band(m, outline, inner, y + .012, C_KERB, kind=DECAL); skirt(m, outline, -.02, y, shade(C_KERB, .88))
    col.flat(outline, y, "#ffffff"); skirt(col, outline, -.02, y, "#ffffff", out=.34)


def dashes(m, a, b, w=.18, on=2.2, off=2.6, y=.012, c=C_LINE):
    a, b = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1])); d = (b - a); L = d.length; d.normalize(); s = Vector((d.z, 0, -d.x)) * w / 2; t = off / 2
    while t + on < L:
        p, q = a + d * t, a + d * (t + on); m.flat([(v.x, v.z) for v in (p - s, q - s, q + s, p + s)], y, c, kind=DECAL); t += on + off


def zebra(m, x, z, along, w=11, n=9):
    """Crossing centred at x, z. `along` is the axis people walk on."""
    for i in range(n):
        o = -w / 2 + w * (i + .5) / n; cx, cz = (x + o, z) if along == 'x' else (x, z + o); hx, hz = (w / n * .29, 1.7) if along == 'x' else (1.7, w / n * .29)
        m.flat([(cx - hx, cz - hz), (cx + hx, cz - hz), (cx + hx, cz + hz), (cx - hx, cz + hz)], .014, C_LINE, kind=DECAL)


def zebra_diagonal(m, deg, r0=26.6, r1=36.4, n=8):
    """Crossing from the plaza to a block, across the circle."""
    a = math.radians(deg); d, s = (math.sin(a), math.cos(a)), (math.cos(a), -math.sin(a)); w = (r1 - r0) / n
    for i in range(n):
        r = r0 + w * (i + .5); m.flat([(d[0] * (r + q * w * .29) + s[0] * t, d[1] * (r + q * w * .29) + s[1] * t) for q, t in ((-1, -1.7), (1, -1.7), (1, 1.7), (-1, 1.7))], .014, C_LINE, kind=DECAL)


def petals(m, n, r0, r1, w, y, c, a0=0, cx=0, cz=0, tip=1.0):
    for i in range(n):
        a = math.tau * i / n + math.radians(a0); s, k = math.sin(a), math.cos(a); L = []
        for j in range(9):
            t = j / 8; L.append((w * math.sin(math.pi * t ** (.8 * tip)) ** .9, r0 + (r1 - r0) * t))
        o = [(q, r) for q, r in L] + [(-q, r) for q, r in L[1:-1]][::-1]; m.flat([(cx + r * s + q * k, cz + r * k - q * s) for q, r in o], y, c, kind=DECAL)


def disc(m, x, z, r, y, c, n=40, kind=DECAL): m.flat([(x + math.sin(math.tau * i / n) * r, z + math.cos(math.tau * i / n) * r) for i in range(n)], y, c, kind=kind)


def rangoli(m, x, z, R, y, pal, n=16):
    """A floor pattern in the spirit of a rangoli, built from circles and petals."""
    a, b, c, d = pal; k = .0022
    disc(m, x, z, R, y, a, 56); disc(m, x, z, R * .955, y + k, CREAM, 56); disc(m, x, z, R * .92, y + 2 * k, b, 56); petals(m, n, R * .60, R * .91, R * .085, y + 3 * k, CREAM, 0, x, z); petals(m, n, R * .66, R * .86, R * .045, y + 4 * k, c, 0, x, z); petals(m, n, R * .74, R * .905, R * .042, y + 3 * k, d, 180 / n, x, z)
    disc(m, x, z, R * .62, y + 5 * k, CREAM, 48); disc(m, x, z, R * .595, y + 6 * k, c, 48); petals(m, n // 2, R * .22, R * .58, R * .125, y + 7 * k, a, 0, x, z); petals(m, n // 2, R * .30, R * .52, R * .06, y + 8 * k, CREAM, 0, x, z); petals(m, n // 2, R * .36, R * .585, R * .055, y + 7 * k, b, 360 / n, x, z); disc(m, x, z, R * .26, y + 9 * k, d, 32); disc(m, x, z, R * .20, y + 10 * k, CREAM, 32); disc(m, x, z, R * .14, y + 11 * k, a, 24)


def island(out):
    m = Model("island"); s = 6.0; N = 46; idx = {}; V_, F = [], []
    for i in range(-N, N + 1):
        for j in range(-N, N + 1): idx[i, j] = len(V_); V_.append((i * s, height(i * s, j * s), j * s))
    for i in range(-N, N):
        for j in range(-N, N):
            q = [idx[i, j], idx[i, j + 1], idx[i + 1, j + 1], idx[i + 1, j]]
            if max(V_[k][1] for k in q) > SEA - 3.2: F.append(q)
    def paint(p):
        x, y, z = p; e = 1.5; slope = math.hypot(height(x + e, z) - height(x - e, z), height(x, z + e) - height(x, z - e)) / (2 * e)
        g = mix("#86d160", "#58ad4e", .5 + .5 * math.sin(x * .05) * math.cos(z * .06)); g = mix(g, "#c9b08c", smoothstep(.45, .8, slope)); g = mix(g, "#c79f7c", smoothstep(26, 44, y)); g = mix(g, "#fff3e6", smoothstep(56, 66, y + 5 * math.sin(x * .3) * math.cos(z * .27))); return mix("#ffe3ab", g, smoothstep(SEA + 1.1, SEA + 2.6, y) if z < 100 or abs(x) > 122 else 0)
    r = m.add(V_, F, paint, grad=0)
    for i in r: m.kind[i] = MATTE if m.v[i].y > 34 else GRASS if m.v[i].y > SEA + 1.6 and not (m.v[i].z > 100 and abs(m.v[i].x) < 122) else SAND
    used = sorted({i for f in m.f for i in f}); mp = {o: k for k, o in enumerate(used)}
    m.v, m.col, m.kind, m.par, m.wts = ([L[i] for i in used] for L in (m.v, m.col, m.kind, m.par, m.wts)); m.f = [[mp[i] for i in f] for f in m.f]
    reset(); ob = m.build(ao=False); me = bpy.data.meshes.new("island-colonly"); me.from_pydata([(p.x, -p.z, p.y) for p in m.v], [], m.f); o = bpy.data.objects.new("island-colonly", me); bpy.context.collection.objects.link(o)
    export(out / "island.glb"); print("  island:", m.tris(), "tris")


def streets(out):
    m, col = Model("streets"), Model("c"); y = 0
    # roads: one colour, so overlaps are invisible
    for q in (1, -1): m.flat([(-ROAD_HALF, q * 25), (ROAD_HALF, q * 25), (ROAD_HALF, q * 92 if q > 0 else -121), (-ROAD_HALF, q * 92 if q > 0 else -121)], y, C_ROAD, kind=ROAD); m.flat([(q * 25, -ROAD_HALF), (q * 85, -ROAD_HALF), (q * 85, ROAD_HALF), (q * 25, ROAD_HALF)], y, C_ROAD, kind=ROAD)
    m.ring(CIRCLE_IN - 1, CIRCLE_OUT + .5, y, C_ROAD, segs=72, kind=ROAD); band(m, rounded(OUTER, 20), rounded(INNER, 8), y, C_ROAD, kind=ROAD); col.flat([(-125, -125), (125, -125), (125, 112), (-125, 112)], 0, "#ffffff")
    for sx in (1, -1):     # flares where the blocks round off
        for sz in (1, -1): m.flat([(sx * 5, sz * 70), (sx * 14, sz * 70), (sx * 14, sz * 80), (sx * 5, sz * 80)], y - .004, C_ROAD, kind=ROAD); m.flat([(sx * 70, sz * 5), (sx * 80, sz * 5), (sx * 80, sz * 14), (sx * 70, sz * 14)], y - .004, C_ROAD, kind=ROAD)
    # markings
    for q in (1, -1): dashes(m, (0, q * 41), (0, q * 73)); dashes(m, (q * 41, 0), (q * 73, 0)); dashes(m, (0, -91) if q < 0 else (0, 91), (0, -120) if q < 0 else (0, 91.1)); zebra(m, 0, q * 40, 'x'); zebra(m, q * 40, 0, 'z'); zebra(m, 0, q * 75, 'x'); zebra(m, q * 75, 0, 'z'); zebra(m, q * 84, 9, 'x'); zebra(m, 9, q * 84, 'z'); zebra(m, q * 84, -44, 'x'); zebra(m, q * 84, 46, 'x'); zebra(m, 46 * q, 84, 'z'); zebra(m, 46 * q, -84, 'z'); zebra_diagonal(m, q * 45); zebra_diagonal(m, q * 135)
    c = rounded(84, 14, 10); n = len(c); L = 0
    for i in range(n): dashes(m, c[i], c[(i + 1) % n]) if math.dist(c[i], c[(i + 1) % n]) > 5 else None
    for r in (31.5,): [m.ring(r - .09, r + .09, .012, C_LINE, segs=2, a0=a, a1=a + 4, kind=DECAL) for a in range(8, 360, 9) if abs(a % 90 - 43) > 6]
    # quadrant blocks
    for sx, sz, inner_c, kind in ((1, 1, "#e8a87c", PAVING), (1, -1, "#dfe3ee", PAVING), (-1, -1, C_GRASS, GRASS), (-1, 1, C_GRASS, GRASS)):
        slab_block(m, col, block(sx, sz), block(sx, sz, .42), C_PAVE, PAVING, None, None); m.flat(block(sx, sz, 5.0), KERB + .02, inner_c, kind=kind); band(m, block(sx, sz, 5.0), block(sx, sz, 5.35), KERB + .034, C_KERB, kind=DECAL)
    # outer pavement and building plots
    a, b = rounded(OUTER, 20), rounded(95.5, 25.5); band(m, a, b, KERB, C_PAVE, kind=PAVING); band(m, rounded(OUTER + .42, 20.42), a, KERB + .012, C_KERB, kind=DECAL); skirt(m, a[::-1], -.02, KERB, shade(C_KERB, .88)); m.f[-len(a):] = [f[::-1] for f in m.f[-len(a):]]
    band(col, a, b, KERB, "#ffffff"); band(col, rounded(OUTER - .34, 19.66), a, 0, "#ffffff"); k = len(a)
    for i in range(k): col.v[-2 * k + k + i].y = KERB
    c = rounded(114, 30); band(m, b, c, KERB, "#d2bc9a", kind=PAVING); band(col, b, c, KERB, "#ffffff"); skirt(m, c, -.4, KERB, C_KERB); skirt(col, c, -.4, KERB, "#ffffff", out=.5)
    # the northern road cuts through the outer ring
    m.flat([(-ROAD_HALF, -121), (ROAD_HALF, -121), (ROAD_HALF, -89), (-ROAD_HALF, -89)], KERB + .012, C_ROAD, kind=ROAD); dashes(m, (0, -91), (0, -120), y=KERB + .026)
    # road up to the spire
    for i in range(12): z0, z1 = -121 - i * 2.6, -121 - (i + 1) * 2.6; m.add([(-4.5, height(0, z0) + .10, z0), (4.5, height(0, z0) + .10, z0), (4.5, height(0, z1) + .10, z1), (-4.5, height(0, z1) + .10, z1)], [[0, 1, 2, 3]], C_PAVE, kind=PAVING, grad=0)
    disc(m, 0, -168, 19, 7.10, C_PAVE, 48, PAVING)
    # plaza
    ring = circle(CIRCLE_IN, 72); m.flat(ring, KERB, C_PAVE, kind=PAVING); band(m, ring, circle(CIRCLE_IN - .42, 72), KERB + .012, C_KERB, kind=DECAL); skirt(m, ring, -.02, KERB, shade(C_KERB, .88)); col.flat(ring, KERB, "#ffffff"); skirt(col, ring, -.02, KERB, "#ffffff", out=.34)
    rangoli(m, 0, 0, 19.0, KERB + .02, (CORAL, "#6a4fc0", MARI, TEAL), 24)
    for i in range(8):
        a = math.radians(22.5 + 45 * i); rangoli(m, math.sin(a) * 22.6, math.cos(a) * 22.6, 1.9, KERB + .02, ((ROSE, TEAL, MARI, IRIS), (TEAL, CORAL, CREAM, ROSE))[i % 2], 10)
    for sx, sz, R, p in ((44, 40, 7, (ROSE, "#7a2e52", MARI, TEAL)), (42, -44, 7, (TEAL, "#1f4f8b", CREAM, GOLD)), (25, 68, 3.2, (MARI, RED, CREAM, TEAL))): rangoli(m, sx, sz, R, KERB + .036, p, 16)
    # stepped pool with the wheel's pedestal
    st = "#ffe7c4"
    for i, (r, h) in enumerate(((11.4, .16), (10.8, .32), (10.2, .48), (9.6, .64))): m.lathe((0, KERB, 0), [(r, h - .16), (r, h - .03), (r - .04, h), (r - .62 if i < 3 else 8.9, h)], shade(st, .92 + .04 * i), segs=48, grad=0); m.f.pop(); col.lathe((0, KERB, 0), [(r + .1, h - .16), (r - .12, h)], "#ffffff", segs=24, grad=0)
    m.lathe((0, KERB, 0), [(8.9, .64), (8.9, -.05)], "#2f9fb5", segs=48, grad=0); m.f[-2:] = []; col.lathe((0, KERB, 0), [(9.0, .64), (9.0, 1.1)], "#ffffff", segs=20, grad=0); [m.ball((math.sin(math.radians(i * 15)) * 9.25, KERB + .72, math.cos(math.radians(i * 15)) * 9.25), .13, "#ffd98a", segs=8, rings=5, kind=LAMP, grad=0) for i in range(24)]
    for z in (-1, 1):
        m.lathe((0, 0, z * 1.35), [(1.5, .1), (1.5, 1.2), (1.1, 1.6), (.72, 2.2), (.55, 5.4), (.85, 5.9), (.95, 6.4), (.6, 6.9), (0, 7.1)], CREAM, segs=16, squash=.42)
        for q in (-1, 1): m.lathe((q * 3.4, 0, z * 1.5), [(1.1, .1), (1.1, .9), (.8, 1.1), (.6, 1.5), (0, 1.7)], CORAL, segs=14)
    for i in range(10): a = i * 2.4; r = 4.2 + (i * 37 % 38) / 10; x, z = math.sin(a) * r, math.cos(a) * r; disc(m, x, z, .55, KERB + .50, "#3fa65a", 14, LEAF); [m.ball((x + math.sin(t) * .15, KERB + .60, z + math.cos(t) * .15), (.11, .20, .11), (ROSE, "#ffd1e0")[i % 2], segs=6, rings=5, grad=.1) for t in range(0, 6)] if i % 2 == 0 else None
    # park: paths, pond, forecourt
    P = "#f1d3a4"
    def path(pts, w):
        for a, b in zip(pts, pts[1:]):
            a, b = Vector((*a, 0)), Vector((*b, 0)); d = (b - a).normalized(); s = Vector((-d.y, d.x, 0)) * w / 2; m.flat([(p.x, p.y) for p in (a - s, b - s, b + s, a + s)], KERB + .036, P, kind=DECAL)
        for a in pts: disc(m, a[0], a[1], w / 2, KERB + .036, P, 20)
    path([(-30, 30), (-40, 38), (-50, 46), (-58, 50), (-72, 46)], 3.0); path([(-40, 38), (-30, 50), (-24, 60), (-12, 64)], 3.0); path([(-40, 38), (-46, 28), (-46, 12)], 3.0); disc(m, -40, 38, 7.2, KERB + .038, P, 40); disc(m, -24, 60, 5.6, KERB + .038, P, 32)
    disc(m, -60, 28, 9.4, KERB + .036, "#e6cfae", 40); disc(m, -60, 28, 8.7, KERB + .040, "#8b7a63", 40); m.lathe((-60, KERB, 28), [(9.4, 0), (9.4, .20), (9.2, .26), (8.8, .26), (8.7, .20), (8.7, .02)], CREAM, segs=36, grad=0); m.f[-2:] = []; col.lathe((-60, KERB, 28), [(9.5, 0), (9.3, .3), (8.9, .9), (0, .9)], "#ffffff", segs=20, grad=0)
    m.flat([(-73, 54), (-50, 54), (-50, 73), (-73, 73)], KERB + .036, "#aab0c0", kind=ROAD); [m.flat([(x, 66.3), (x + 3.6, 66.3), (x + 3.6, 66.55), (x, 66.55)], KERB + .05, MARI, kind=DECAL) for x in (-69, -58.6)]
    # promenade and pier
    m.flat([(-96, 95), (96, 95), (96, 108), (-96, 108)], KERB + .008, "#f3c99a", kind=PAVING); m.box((0, -.9, 108.2), (192, 1.04 + KERB, .5), C_KERB, bevel=0, grad=0); [m.box((x, KERB, 107.6), (.16, .95, .16), TEAL, bevel=0, grad=0) for x in range(-96, 97, 4) if abs(x) > 8 and abs(abs(x) - 48) > 3]
    for x0, x1 in ((-96, -52), (-44, -8), (8, 44), (52, 96)): m.box(((x0 + x1) / 2, KERB + .90, 107.6), (x1 - x0, .10, .16), CREAM, bevel=0, grad=0); m.box(((x0 + x1) / 2, KERB + .45, 107.6), (x1 - x0, .06, .08), TEAL, bevel=0, grad=0); col.box(((x0 + x1) / 2, 0, 107.6), (x1 - x0, 1.2, .2), "#ffffff", bevel=0, grad=0)
    for x in (-48, 48):     # steps to the sand
        for i in range(5): m.box((x, -.9, 108.6 + i * .5), (7, .95 + KERB - i * .20, .5), shade(CREAM, 1 - .02 * i), bevel=0, grad=0)
        col.add([(x - 3.5, KERB, 108), (x + 3.5, KERB, 108), (x + 3.5, -.9, 111.4), (x - 3.5, -.9, 111.4)], [[0, 3, 2, 1]], "#ffffff", grad=0)
    m.flat([(-7, 95), (7, 95), (7, 110), (-7, 110)], KERB + .02, "#d99a62", kind=PAVING); decks = ((-5, 5, 108, 140), (-15, 15, 140, 164))
    for x0, x1, z0, z1 in decks:
        w, d = x1 - x0, z1 - z0; m.box(((x0 + x1) / 2, KERB - .30, (z0 + z1) / 2), (w, .30, d), "#b9773f", bevel=0, grad=0); col.box(((x0 + x1) / 2, KERB - .30, (z0 + z1) / 2), (w, .30, d), "#ffffff", bevel=0, grad=0)
        for i in range(int(d / .8)): m.box(((x0 + x1) / 2, KERB, z0 + .4 + i * .8), (w - .1, .03, .72), shade("#d99a62", 1 + .10 * math.sin(i * 2.7)), bevel=0, grad=0)
        for z in range(int(z0) + 2, int(z1), 6): [m.cyl((x, -6, z), .28, 6, "#8a5a3c", segs=8, grad=0) for x in (x0 + .6, x1 - .6)]
    rails = [((-5, 109), (-5, 140)), ((5, 109), (5, 140)), ((-15, 140), (-5, 140)), ((5, 140), (15, 140)), ((-15, 140), (-15, 164)), ((15, 140), (15, 164)), ((-15, 164), (15, 164))]
    for a, b in rails:
        L = math.dist(a, b); cx, cz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2; h = a[0] == b[0]; sz = (.14, .10, L) if h else (L, .10, .14); m.box((cx, KERB + .95, cz), sz, CREAM, bevel=0, grad=0); m.box((cx, KERB + .5, cz), (sz[0] * (.5 if h else 1), .06, sz[2] * (1 if h else .5)), ROSE, bevel=0, grad=0); col.box((cx, KERB, cz), (sz[0], 1.1, sz[2]), "#ffffff", bevel=0, grad=0); k = int(L / 2.2)
        for i in range(k + 1): t = i / k; m.box((a[0] + (b[0] - a[0]) * t, KERB, a[1] + (b[1] - a[1]) * t), (.14, 1.0, .14), ROSE, bevel=0, grad=0)
    tessellate(m, 5.0)
    reset(); m.build(ao=True, dist=1.4, rays=14, ground=False, strength=.9); me = bpy.data.meshes.new("streets-colonly"); me.from_pydata([(p.x, -p.z, p.y) for p in col.v], [], col.f); o = bpy.data.objects.new("streets-colonly", me); bpy.context.collection.objects.link(o)
    export(out / "streets.glb"); print("  streets:", m.tris(), "tris")


def build(out): island(out); streets(out)
