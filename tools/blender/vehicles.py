"""Vehicles. Facing -Z like every Godot character. Wheels are separate files so they can spin."""
from kit import *
from buildings import CREAM, INK, GOLD, RED, CORAL, MARI, TEAL, ROSE, IRIS, MINT, SKY, FONT
TYRE, CHROME, DARKGLASS = "#23263a", "#d5dbe6", "#4a86b8"


def profile_body(m, side, w, color, bevel=.14, x=0, kind=GLOSS, seg=3):
    """Extrude a side view (z, y) across the width, rounded on both flanks."""
    bm = bmesh.new(); L = [bm.verts.new((x - w / 2, y, z)) for z, y in side]; Rr = [bm.verts.new((x + w / 2, y, z)) for z, y in side]; n = len(side)
    a = bm.faces.new(L); b = bm.faces.new(Rr[::-1])
    for i in range(n): bm.faces.new([L[i], Rr[i], Rr[(i + 1) % n], L[(i + 1) % n]])
    bmesh.ops.bevel(bm, geom=list(a.edges) + list(b.edges), offset=bevel, segments=seg, profile=.5, affect='EDGES', clamp_overlap=True); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return m.from_bm(bm, color, kind=kind, grad=.07)


def smooth(pts, r=.12, n=3):
    """Round the corners of a closed outline."""
    out = []; k = len(pts)
    for i in range(k):
        p, a, b = Vector((*pts[i], 0)), Vector((*pts[i - 1], 0)), Vector((*pts[(i + 1) % k], 0)); ra = min(r, (a - p).length * .45); rb = min(r, (b - p).length * .45)
        s, e = p + (a - p).normalized() * ra, p + (b - p).normalized() * rb
        for j in range(n + 1): t = j / n; q = s.lerp(p, t).lerp(p.lerp(e, t), t); out.append((q.x, q.y))
    return out


def wheel(name, r, w, hub=CHROME, spokes=5):
    m = Model(name)
    with m.push((0, 0, 0), rz=90):
        m.lathe((0, -w / 2, 0), [(r * .60, .01), (r * .82, 0), (r * .96, w * .14), (r, w * .32), (r, w * .68), (r * .96, w * .86), (r * .82, w), (r * .60, w - .01)], TYRE, segs=20, grad=0)
        m.lathe((0, -w / 2 + .015, 0), [(r * .62, 0), (r * .60, w * .10), (r * .60, w * .84), (r * .62, w - .03)], hub, segs=20, kind=GLOSS, grad=0); m.lathe((0, -w * .53, 0), [(r * .18, 0), (r * .2, .02), (r * .2, w * 1.04), (r * .18, w * 1.06)], shade(hub, .8), segs=10, kind=GLOSS, grad=0)
        for i in range(spokes):
            with m.push((0, 0, 0), ry=360 / spokes * i): m.box((0, -w * .48, r * .36), (r * .20, w * .96, r * .5), shade(hub, .92), bevel=.02, seg=1, kind=GLOSS, grad=0)
    return m


def scooter():
    m = Model("scooter"); c, c2 = "#ff5d3b", CREAM
    # leg shield, floor, rear body
    side = smooth([(-.62, .30), (-.58, .92), (-.50, .98), (-.42, .40), (-.30, .30), (.18, .30), (.30, .62), (.80, .66), (.92, .52), (.78, .30), (.40, .20), (-.40, .20)], .09)
    profile_body(m, side, .40, c, .10)
    m.ball((0, .56, .52), (.29, .24, .44), c, segs=18, rings=12, kind=GLOSS, grad=.06); [m.ball((q * .22, .50, .56), (.10, .15, .26), c2, segs=14, rings=8, kind=GLOSS, grad=0) for q in (-1, 1)]
    m.box((0, .31, -.10), (.36, .04, .50), INK, bevel=.015, seg=1, grad=0); m.ball((0, .62, -.60), (.25, .32, .10), c, segs=16, rings=10, kind=GLOSS); m.box((0, .40, -.705), (.09, .42, .03), c2, bevel=.012, seg=1, kind=GLOSS, grad=0)
    # seat
    m.ball((0, .80, .30), (.17, .075, .26), "#7a3b22", segs=16, rings=8); m.ball((0, .815, .66), (.165, .075, .24), "#7a3b22", segs=16, rings=8)
    # fenders, tail, plate, rack
    m.ball((0, .36, -.80), (.115, .15, .27), c, segs=14, rings=8, kind=GLOSS); m.box((0, .52, .94), (.17, .09, .05), "#ff3030", bevel=.025, kind=LAMP, grad=0); m.box((0, .36, .95), (.20, .12, .02), CREAM, bevel=.008, seg=1, grad=0); m.tube([(-.13, .72, .92), (-.13, .82, 1.06), (.13, .82, 1.06), (.13, .72, .92)], .015, CHROME, segs=6, kind=GLOSS, grad=0)
    m.tube([(-.18, .20, .22), (-.24, .20, .55), (-.24, .26, .92)], [.03, .05, .055], CHROME, segs=10, kind=GLOSS, grad=0); m.tube([(.14, .22, .05), (.26, .05, .10)], .016, CHROME, segs=6, grad=0)
    b = Model("scooter_bars")     # turns with the front wheel. Origin at the steering axis.
    b.tube([(0, .30, -.10), (0, .98, .06)], .035, CHROME, segs=8, kind=GLOSS, grad=0); b.ball((0, 1.02, .02), (.17, .115, .15), c, segs=16, rings=10, kind=GLOSS); b.cyl((0, 1.02, -.10), .001, .001, INK) if False else None
    with b.push((0, 1.02, -.115), rx=-90): b.cyl((0, 0, 0), .095, .045, CHROME, segs=16, bevel=.012, kind=GLOSS, grad=0); b.lathe((0, .04, 0), [(.08, 0), (.06, .02), (0, .03)], "#fff2c4", segs=16, kind=LAMP, grad=0)
    for q in (-1, 1): b.tube([(q * .10, 1.02, .04), (q * .22, 1.06, .08), (q * .30, 1.045, .15)], .018, CHROME, segs=6, kind=GLOSS, grad=0); b.tube([(q * .28, 1.048, .13), (q * .37, 1.03, .20)], .027, INK, segs=8, grad=0); b.tube([(q * .20, 1.08, .06), (q * .27, 1.24, .04)], .009, CHROME, segs=5, grad=0); b.ball((q * .28, 1.28, .04), (.065, .05, .018), CHROME, segs=12, rings=7, kind=GLOSS, grad=0)
    b.box((0, 1.115, .05), (.14, .03, .08), INK, bevel=.012, seg=1, grad=0); b.box((0, 1.14, .055), (.11, .008, .055), "#8ff0e0", bevel=0, kind=NEON, grad=0)
    b.tube([(-.07, .22, -.13), (-.05, .5, -.06)], .022, CHROME, segs=6, kind=GLOSS, grad=0)
    return [m, b, wheel("scooter_wheel", .225, .13)]


def hatch(name, c, roof=None):
    m = Model(name); L = 1.95
    profile_body(m, smooth([(-L, .34), (-L - .03, .62), (-1.75, .82), (-.95, .92), (1.55, .96), (1.92, .86), (L, .55), (1.86, .32)], .13), 1.66, c, .20)
    cab = [(-1.02, .88), (-.42, 1.44), (1.05, 1.48), (1.62, .92)]
    profile_body(m, smooth(cab, .16), 1.44, DARKGLASS, .16, kind=WINDOW)
    profile_body(m, smooth([(-.56, 1.36), (-.38, 1.50), (1.04, 1.54), (1.22, 1.38)], .06), 1.40, roof or c, .10)
    for q in (-1, 1):
        for z0, z1, y0, y1 in ((-1.0, -.44, .90, 1.44), (.34, .30, .90, 1.46), (1.60, 1.10, .92, 1.46)): m.tube([(q * .735, y0, z0), (q * .665, y1, z1)], .042, roof or c, segs=6, kind=GLOSS, grad=0)
        m.ball((q * .60, .66, -1.90), (.17, .15, .10), "#fff6d5", segs=14, rings=8, kind=LAMP, grad=0); m.ball((q * .62, .72, 1.90), (.12, .14, .07), "#ff3b30", segs=12, rings=7, kind=LAMP, grad=0); m.ball((q * .90, .98, -.72), (.09, .08, .06), c, segs=10, rings=6, kind=GLOSS)
        for z in (-1.18, 1.18): m.ball((q * .70, .36, z), (.16, .42, .42), TYRE, segs=18, rings=10, grad=0)
        m.box((q * .835, .78, -.05), (.03, .04, .18), CHROME, bevel=.012, seg=1, kind=GLOSS, grad=0); m.box((q * .835, .78, .80), (.03, .04, .18), CHROME, bevel=.012, seg=1, kind=GLOSS, grad=0)
    m.box((0, .34, -1.97), (1.35, .16, .10), CREAM, bevel=.05, seg=2); m.box((0, .34, 1.95), (1.35, .16, .10), CREAM, bevel=.05, seg=2); m.box((0, .56, -1.985), (.55, .09, .04), INK, bevel=.03, seg=1, grad=0)
    return m


def rickshaw(name="rickshaw", c=MARI, c2="#1f8f5f"):
    m = Model(name)
    profile_body(m, smooth([(-1.12, .30), (-1.18, .62), (-.98, 1.02), (-.86, 1.05), (-.72, .38), (-.35, .30), (.35, .30), (.42, .92), (1.18, .98), (1.26, .5), (1.12, .28)], .10), 1.18, c2, .13)
    profile_body(m, smooth([(-1.05, 1.62), (-.92, 1.80), (1.10, 1.82), (1.27, 1.62), (1.28, .95), (1.14, .95), (1.10, 1.58)], .10), 1.26, c, .10, kind=MATTE)
    m.add([(-.54, 1.04, -.96), (.54, 1.04, -.96), (.50, 1.64, -.94), (-.50, 1.64, -.94)], [[1, 0, 3, 2]], DARKGLASS, kind=WINDOW, par=.4, grad=0)
    for q in (-1, 1): m.tube([(q * .56, 1.02, -.96), (q * .56, 1.68, -.95)], .03, INK, segs=6, grad=0); m.tube([(q * .56, .9, .40), (q * .57, 1.68, .30)], .03, INK, segs=6, grad=0); m.ball((q * .40, .72, -1.13), (.085, .085, .05), "#fff2c4", segs=12, rings=6, kind=LAMP, grad=0); m.ball((q * .45, .62, 1.24), (.07, .09, .04), "#ff3b30", segs=10, rings=6, kind=LAMP, grad=0); m.box((q * .60, .40, 0), (.03, .10, 2.0), MARI, bevel=.01, seg=1, grad=0)
    m.ball((0, .80, -1.12), (.13, .13, .08), "#fff2c4", segs=14, rings=8, kind=LAMP, grad=0); m.box((0, .52, .78), (1.02, .30, .46), "#c2255c", bevel=.10); m.box((0, .75, 1.02), (1.02, .55, .16), "#c2255c", bevel=.07); m.box((0, .50, -.30), (.46, .26, .40), "#c2255c", bevel=.08)
    for i in range(7): m.ball((-.48 + i * .16, 1.60 - .05 * (1 - abs(i - 3) / 3), -1.03), .055, (RED, MARI, "#ffffff")[i % 3], segs=7, rings=4, kind=CLOTH, par=.12, grad=0)
    m.box((0, 1.84, 0), (.5, .05, 1.2), c2, bevel=.02, seg=1); m.ball((0, .34, -.92), (.13, .19, .24), c2, segs=12, rings=8, kind=GLOSS)
    return m


def bus():
    m = Model("bus"); c = RED; L = 4.6
    profile_body(m, smooth([(-L, .42), (-L, 2.75), (-L + .25, 3.0), (L - .15, 3.0), (L, 2.8), (L, .42)], .22), 2.36, c, .22); profile_body(m, smooth([(-L - .02, 1.62), (-L - .02, 2.62), (L + .01, 2.62), (L + .01, 1.62)], .10), 2.40, CREAM, .12)
    for q in (-1, 1):
        for i in range(7): m.box((q * 1.205, 1.72, -3.55 + i * 1.16), (.04, .80, .98), DARKGLASS, bevel=0, kind=WINDOW, par=.92, grad=0)
        m.ball((q * .85, .78, -L - .01), (.17, .17, .08), "#fff6d5", segs=14, rings=8, kind=LAMP, grad=0); m.box((q * .95, .72, L), (.22, .34, .06), "#ff3b30", bevel=.04, kind=LAMP, grad=0); m.box((q * 1.20, 1.0, 0), (.05, .16, 8.6), GOLD, bevel=.02, seg=1, grad=0)
        for z in (-2.9, 2.7): m.ball((q * 1.06, .48, z), (.18, .56, .56), TYRE, segs=18, rings=10, grad=0)
        m.box((q * 1.36, 1.9, -4.5), (.12, .42, .22), INK, bevel=.04)
    m.box((0, 1.45, -L - .02), (2.0, 1.12, .06), DARKGLASS, bevel=.02, seg=1, kind=WINDOW, par=.92, grad=0); m.box((0, 2.62, -L - .03), (1.7, .30, .08), INK, bevel=.03, seg=1); m.text("7  SUNWHEEL", (0, 2.77, -L - .10), .22, "#ffcf4a", depth=.03, ry=180, font=FONT, kind=NEON, grad=0); m.box((0, 1.6, L + .02), (1.8, .8, .04), DARKGLASS, bevel=0, kind=WINDOW, par=.9, grad=0); m.box((0, .40, -L - .02), (2.2, .24, .14), CREAM, bevel=.06)
    return m


def van():
    m = Model("van"); c = TEAL
    profile_body(m, smooth([(-2.05, .36), (-2.1, .92), (-1.72, 1.22), (-1.20, 2.02), (2.0, 2.06), (2.1, 1.9), (2.1, .36)], .16), 1.76, c, .18); profile_body(m, smooth([(-2.07, .36), (-2.12, .84), (2.12, .84), (2.12, .36)], .08), 1.80, CREAM, .14)
    m.add([(-.70, 1.26, -1.72), (.70, 1.26, -1.72), (.64, 1.92, -1.295), (-.64, 1.92, -1.295)], [[1, 0, 3, 2]], DARKGLASS, kind=WINDOW, par=.4, grad=0)
    for q in (-1, 1): m.box((q * .885, 1.24, -.72), (.03, .58, .86), DARKGLASS, bevel=0, kind=WINDOW, par=.93, grad=0); m.ball((q * .62, .68, -2.06), (.16, .15, .08), "#fff6d5", segs=12, rings=7, kind=LAMP, grad=0); m.box((q * .72, .92, 2.09), (.14, .30, .05), "#ff3b30", bevel=.03, kind=LAMP, grad=0); [m.ball((q * .76, .38, z), (.15, .42, .42), TYRE, segs=16, rings=9, grad=0) for z in (-1.25, 1.25)]; m.text("MANGO EXPRESS", (q * .90, 1.42, .78), .27, CREAM, depth=.02, ry=q * 90, font=FONT, grad=0)
    for i in range(3): m.ball((-.35 + i * .35, 2.18 + (i % 2) * .05, .6), (.20, .24, .18), (MARI, CORAL, MARI)[i], segs=12, rings=8)
    return m


def train():
    """One car of the sky-rail. It hangs over a single beam."""
    m = Model("train"); L = 5.6
    profile_body(m, smooth([(-L, .55), (-L, 2.5), (-L + .3, 2.85), (L - .3, 2.85), (L, 2.5), (L, .55), (L - .3, .30), (-L + .3, .30)], .30), 2.6, CREAM, .42, seg=4); profile_body(m, smooth([(-L - .02, .50), (-L - .02, 1.02), (L + .02, 1.02), (L + .02, .50)], .12), 2.64, CORAL, .20); m.box((0, 2.84, 0), (1.6, .22, 8), IRIS, bevel=.09)
    for q in (-1, 1):
        m.box((q * 1.30, 1.22, 0), (.05, 1.05, 10.0), "#6fb9e6", bevel=.02, seg=1, kind=WINDOW, par=.93, grad=0); [m.box((q * 1.31, 1.18, z), (.07, 1.12, .16), CREAM, bevel=.02, seg=1, grad=0) for z in (-3.6, -1.8, 0, 1.8, 3.6)]; m.box((q * 1.31, .62, 0), (.05, .12, 10.6), GOLD, bevel=.02, seg=1, kind=GLOSS, grad=0); m.box((q * .55, -.55, 0), (.30, 1.0, 9.4), INK, bevel=.10)
        for z in (-1, 1): m.box((0, 1.25, z * (L + .01)), (1.9, .95, .05), "#6fb9e6", bevel=.02, seg=1, kind=WINDOW, par=.93, grad=0); m.ball((q * .8, .78, z * L), (.17, .13, .07), "#fff6d5", segs=12, rings=6, kind=LAMP, grad=0)
    return m


def boat():
    m = Model("boat"); n = 9; vs, fs = [], []
    for i in range(n):
        t = i / (n - 1) * 2 - 1; w = .72 * (1 - abs(t) ** 2.4) + .02; y = .30 + .55 * t ** 4; z = t * 2.6
        vs += [(-w, y + .30, z), (-w * .7, y - .22, z * .96), (0, y - .38, z * .93), (w * .7, y - .22, z * .96), (w, y + .30, z), (w * .86, y + .30, z * .97), (w * .55, y - .10, z * .92), (-w * .55, y - .10, z * .92), (-w * .86, y + .30, z * .97)]
    for i in range(n - 1):
        for k in range(9): fs.append([i * 9 + k, i * 9 + (k + 1) % 9, (i + 1) * 9 + (k + 1) % 9, (i + 1) * 9 + k])
    m.add(vs, fs, lambda p: RED if p[1] < .35 else MARI, grad=.05); [m.box((0, .28, z), (1.15, .07, .32), "#a8623a", bevel=.03, seg=1) for z in (-1, .2, 1.3)]; m.cyl((0, .1, -.35), .06, 3.6, "#a8623a", segs=8, grad=0)
    for f in ([0, 1, 2], [2, 1, 0]): m.add([(0, .9, -.30 + .02 * f[0]), (0, 3.6, -.33 + .02 * f[0]), (0, .95, 1.9 + .02 * f[0])], [f], CREAM, kind=CLOTH, par=lambda p: .6 if p[2] > 1 else 0, grad=.05)
    m.ball((.03, 1.75, .35), (.03, .32, .32), CORAL, segs=16, rings=8, grad=0); m.ball((-.03, 1.75, .35), (.03, .32, .32), CORAL, segs=16, rings=8, grad=0)
    return m


def build(out):
    L = scooter() + [hatch("car_coral", CORAL, CREAM), hatch("car_sky", "#4aa8ea", "#ffffff"), hatch("car_iris", IRIS), hatch("car_mint", "#5fd0a5", CREAM), rickshaw(), rickshaw("rickshaw_blue", "#4aa8ea", INK), bus(), van(), train(), boat(),
                     wheel("wheel_car", .34, .24), wheel("wheel_small", .25, .16), wheel("wheel_bus", .48, .30)]
    for m in L: finish(m, out, None, ground=False, dist=1.2, rays=20)
