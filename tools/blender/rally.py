"""Track pieces for Jugaad Rally. Seen from the side: x runs along the track, z comes towards the camera, and the track is 3.2 m deep.
Everything here is made for ROAMSA: toy blocks, clay pots, sweets, drums and temple bells."""
from kit import *
from buildings import FONT

CREAM, RED, MARI, TEAL, ROSE, IRIS, LEAFC, INK, GOLD, WOOD, SKY = "#fff1dc", "#d8323c", "#ffb52e", "#22b3a6", "#ee5a86", "#7566dd", "#4bb35a", "#1c1746", "#f2b632", "#b9774a", "#56b4f0"


def facing(m, z):
    """Draw with y pointing at the camera, for discs and flowers on a front face."""
    return m.push((0, 0, z), rx=90)


def sun(m, z, r, c1=MARI, c2=RED, c3=CREAM, n=12, x=0, y=0):
    with m.push((x, y, z), rx=90):
        m.cyl((0, 0, 0), r * .52, .03, c1, segs=20, bevel=.01); m.cyl((0, .03, 0), r * .26, .02, c3, segs=14, bevel=0)
        for i in range(n): a = math.tau * i / n; m.ball((math.sin(a) * r * .78, .01, math.cos(a) * r * .78), (r * .13, .02, r * .13), c2 if i % 2 else c1, segs=8, rings=4, grad=0)


def wheel():
    m = Model("rally_wheel")
    with m.push((0, 0, 0), rx=90):
        w = .62; m.lathe((0, -w / 2, 0), [(.60, .02), (.80, 0), (.93, w * .12), (.96, w * .30), (.96, w * .70), (.93, w * .88), (.80, w), (.60, w - .02)], "#3a3560", segs=28, grad=0)
        for i in range(14):
            for q in (-1, 1):
                with m.push((0, 0, 0), ry=360 / 14 * (i + .25 * q)): m.box((0, q * w * .27 - w * .20, .955), (.20, w * .40, .10), "#2a2650", bevel=.025, seg=1, grad=0)
        m.lathe((0, -w / 2 - .02, 0), [(.60, .02), (.60, w + .02), (.52, w + .05), (0, w + .05)], CREAM, segs=28, kind=GLOSS, grad=0)
        for i in range(10): a = math.tau * i / 10; m.ball((math.sin(a) * .38, w / 2 + .05, math.cos(a) * .38), (.115, .05, .115), (MARI, ROSE)[i % 2], segs=10, rings=5, grad=0)
        m.cyl((0, w / 2 + .03, 0), .21, .07, TEAL, segs=16, bevel=.02); m.cyl((0, w / 2 + .10, 0), .09, .03, CREAM, segs=10, bevel=.01)
    return m


def crate(tag, c, c2):
    m = Model("rally_crate_" + tag); m.box((0, 0, 0), (1, 1, 2), c, bevel=.06, seg=2, grad=.16)
    for q in (-1, 1): m.box((q * .43, .02, 1.0), (.12, .96, .05), c2, bevel=.02, seg=1); m.box((0, .485 + q * .43 - .06, 1.0), (.94, .12, .05), c2, bevel=.02, seg=1)
    sun(m, 1.0, .30, c2, CREAM, c, y=.5); return m


def matka():
    m = Model("rally_matka"); m.lathe((0, -1, 0), [(0, 0), (.42, .02), (.80, .28), (.98, .74), (.98, 1.10), (.78, 1.52), (.46, 1.72), (.40, 1.80), (.56, 1.94), (.52, 2.0), (.36, 1.94), (.32, 1.70), (0, 1.66)], "#cf6a3f", segs=26, grad=.16)
    for y, r, c in ((.74, .99, CREAM), (1.10, .99, CREAM), (1.52, .80, MARI)): m.lathe((0, y - 1.03, 0), [(r - .02, 0), (r + .012, .02), (r + .012, .06), (r - .02, .08)], c, segs=26, grad=0)
    for i in range(14): a = math.tau * i / 14; m.ball((math.sin(a) * .985, -.08, math.cos(a) * .985), (.07, .07, .07), (CREAM, MARI)[i % 2], segs=7, rings=4, grad=0)
    return m


def laddoo():
    m = Model("rally_laddoo"); r = random.Random(4); m.ball((0, 0, 0), .95, "#f39a1f", segs=22, rings=14, grad=.12)
    for i in range(150):
        y = 1 - 2 * (i + .5) / 150; a = i * 2.39996; k = math.sqrt(1 - y * y); s = r.uniform(.07, .10); c = "#6fae3c" if i % 13 == 0 else ("#fff0cf" if i % 17 == 0 else shade("#ffb03a", r.uniform(.86, 1.08)))
        m.ball((math.sin(a) * k * .94, y * .94, math.cos(a) * k * .94), (s, s, s), c, segs=6, rings=4, grad=0)
    return m


def plank():
    m = Model("rally_plank")
    for i, z in enumerate((-.88, 0, .88)): m.box((0, -.12, z), (1, .24, .84), shade(WOOD, (.94, 1.08, 1.0)[i]), bevel=0, grad=.06)
    m.box((0, -.13, 1.30), (1, .26, .06), MARI, bevel=0, grad=0); return m


def biscuit():
    m = Model("rally_biscuit"); m.box((0, -.12, 0), (.96, .24, 2.6), "#e9b56a", bevel=.05, seg=2, grad=.1)
    for x in (-.24, 0, .24): m.ball((x, 0, 1.31), (.05, .05, .02), "#a8702f", segs=7, rings=4, grad=0)
    for x in (-.25, .25):
        for z in (-.9, -.3, .3, .9): m.cyl((x, .115, z), .05, .012, "#a8702f", segs=8, bevel=0, grad=0)
    return m


def pivot():
    m = Model("rally_pivot")
    for z in (-1.55, 1.55): m.prism([(-1.0, -2.3), (1.0, -2.3), (.20, .10), (-.20, .10)], .22, IRIS, pos=(0, 0, z - .11), bevel=.04, seg=1)
    with m.push((0, 0, -1.8), rx=90): m.cyl((0, 0, 0), .10, 3.6, GOLD, segs=12, bevel=.02)
    sun(m, 1.70, .34); return m


def hub():
    m = Model("rally_hub")
    with m.push((0, 0, -1.6), rx=90): m.cyl((0, 0, 0), .55, 3.2, IRIS, segs=24, bevel=.06)
    sun(m, 1.62, .56, MARI, ROSE, TEAL); return m


def bell():
    m = Model("rally_bell"); m.lathe((0, -1, 0), [(0, .10), (.86, .10), (.98, 0), (1.04, .06), (.94, .34), (.74, .80), (.66, 1.24), (.52, 1.62), (.26, 1.84), (.16, 1.90), (.16, 2.06), (0, 2.10)], GOLD, segs=28, kind=GLOSS, grad=.14)
    for y, r in ((.40, .93), (1.22, .68)): m.lathe((0, y - 1, 0), [(r - .03, 0), (r + .03, .03), (r + .03, .09), (r - .03, .12)], RED, segs=28, grad=0)
    m.ball((0, -1.02, 0), .20, INK, segs=12, rings=8, grad=0)
    for i in range(12): a = math.tau * i / 12; m.ball((math.sin(a) * .79, -.18, math.cos(a) * .79), (.06, .06, .06), CREAM, segs=7, rings=4, grad=0)
    return m


def rope(): m = Model("rally_rope"); m.cyl((0, -1, 0), .07, 1, "#8c2f3d", segs=8, bevel=0, grad=0); return m


def beam():
    m = Model("rally_beam"); m.box((0, -16, -2.3), (.7, 16.4, .7), IRIS, bevel=.10); m.box((0, .10, -1.0), (.55, .45, 3.3), IRIS, bevel=.10); m.box((0, .52, -1.0), (.75, .14, 3.5), CREAM, bevel=.05, seg=1)
    m.tube([(0, -2.0, -2.2), (0, -.2, -.7)], .12, MARI, segs=8); m.ball((0, .1, .62), .24, GOLD, segs=12, rings=8, kind=GLOSS); return m


def tabla():
    m = Model("rally_tabla"); m.lathe((0, 0, 0), [(1.0, 0), (1.02, .10), (.98, .16), (.86, .18), (.40, .18)], RED, segs=30, grad=0); m.lathe((0, 0, 0), [(.88, .185), (0, .195)], CREAM, segs=30, grad=0); m.lathe((0, 0, 0), [(.40, .20), (0, .205)], INK, segs=20, grad=0)
    for i in range(16): a = math.tau * i / 16; m.box((math.sin(a) * 1.0, .02, math.cos(a) * 1.0), (.10, .10, .10), MARI, bevel=.03, seg=1, ry=math.degrees(a)) if False else m.ball((math.sin(a) * 1.0, .08, math.cos(a) * 1.0), (.07, .07, .07), MARI, segs=7, rings=4, grad=0)
    m.prism([(-1.0, -.75), (1.0, -.75), (1.12, -.06), (-1.12, -.06)], .10, RED, pos=(0, 0, 1.62), bevel=.03, seg=1)
    for i in range(7): x = -.84 + i * .28; m.tube([(x * .95, -.70, 1.76), (x * 1.08 + .07, -.10, 1.76)], .028, CREAM, segs=5, grad=0)
    return m


def mirchi():
    m = Model("rally_mirchi")
    for z in (-1.0, 0, 1.0): m.tube([(-.36, .09, z), (-.12, .13, z), (.14, .11, z), (.36, .07, z + .02), (.47, .05, z + .05)], [.10, .125, .105, .055, .012], "#e5232f", segs=9, kind=GLOSS); m.ball((-.38, .10, z), (.05, .10, .10), LEAFC, segs=8, rings=5, grad=0); m.tube([(-.40, .10, z), (-.50, .16, z)], .028, LEAFC, segs=5, grad=0)
    return m


def cooker():
    m = Model("rally_cooker"); m.lathe((0, 0, 0), [(1.0, 0), (1.04, .06), (1.0, .12), (.80, .14), (.80, .06), (0, .06)], "#c9d2e0", segs=30, kind=GLOSS, grad=0)
    for i in range(5): m.box((-.56 + i * .28, .06, 0), (.10, .07, 1.3 - .3 * abs(i - 2)), INK, bevel=.02, seg=1, grad=0)
    m.prism([(-1.0, -.90), (1.0, -.90), (1.06, -.04), (-1.06, -.04)], .10, "#c9d2e0", pos=(0, 0, 1.62), bevel=.04, seg=1, kind=GLOSS); m.box((1.20, -.42, 1.66), (.5, .16, .16), INK, bevel=.05); m.box((0, -.56, 1.74), (1.9, .10, .03), RED, bevel=0, grad=0); return m


def steam():
    m = Model("rally_steam"); r = random.Random(9)
    for i in range(13): t = i / 12; m.blob((math.sin(i * 1.9) * .42 * (.4 + t), .2 + 5.5 * t, r.uniform(-.3, .4)), (.34 + .42 * t, .40 + .26 * t, .34 + .42 * t), mix("#ffffff", "#d5e6fb", (i % 3) / 4), seed=i, rough=.10, sub=2, grad=.12)
    return m


def sign():
    m = Model("rally_sign"); [m.box((q * 1.5, 0, 0), (.16, 1.5, .16), WOOD, bevel=.03, seg=1) for q in (-1, 1)]; m.box((0, 1.28, 0), (4.7, 1.42, .14), MARI, bevel=.10, seg=2); m.box((0, 1.40, .06), (4.44, 1.18, .05), CREAM, bevel=.08, seg=2, grad=0); return m


def gate():
    """The finish: a painted torana behind the track, with marigolds and chequered cloth."""
    m = Model("rally_finish"); z = -1.95
    for q in (-1, 1):
        m.box((q * 1.7, 0, z), (.62, 5.0, .55), ROSE, bevel=.08); m.box((q * 1.7, 0, z), (.92, .5, .85), CREAM, bevel=.08); m.box((q * 1.7, 4.7, z), (.92, .4, .85), CREAM, bevel=.08)
        for k in range(4): sun(m, z + .28, .22, MARI, CREAM, TEAL, n=8, x=q * 1.7, y=1.1 + k * .95)
        m.lathe((q * 1.7, 5.1, z), [(.34, 0), (.44, .22), (.32, .52), (.08, .74), (.05, .98), (0, 1.05)], GOLD, segs=16, kind=GLOSS)
    m.box((0, 4.05, z), (3.0, .75, .40), IRIS, bevel=.08); m.box((0, 4.80, z), (4.6, .22, .70), CREAM, bevel=.06)
    for i in range(10):
        for j in range(2): m.box((-1.305 + i * .29, 4.10 + j * .30, z + .21), (.27, .28, .03), (CREAM, INK)[(i + j) % 2], bevel=0, grad=0)
    with m.push((0, 5.75, z), rx=90):
        m.cyl((0, -.12, 0), .98, .24, MARI, segs=32, bevel=.05); m.cyl((0, .12, 0), .62, .05, CREAM, segs=26, bevel=.01); m.cyl((0, .17, 0), .30, .05, TEAL, segs=20, bevel=.01)
        for i in range(12): a = math.tau * i / 12; m.ball((math.sin(a) * 1.02, 0, math.cos(a) * 1.02), (.16, .10, .16), (RED, MARI)[i % 2], segs=9, rings=5, grad=0)
    for k in range(3):
        for i in range(9):
            t = i / 8; x = -1.3 + 2.6 * (k + t) / 3; y = 3.98 - .42 * math.sin(math.pi * t); m.ball((x, y, z + .20), .095, (MARI, "#ff7a2e", ROSE)[i % 3], segs=7, rings=5, grad=0)
    return m


def isle():
    """Grassy island for the background. Radius 10 at the waterline."""
    m = Model("rally_isle"); r = random.Random(2); prof = [(10.6, -2.0), (10.2, .3), (9.6, .9), (8.6, 1.2), (6.0, 2.3), (3.0, 3.3), (0, 3.7)]
    m.lathe((0, 0, 0), prof[:3], "#f0d59a", segs=36, grad=.05); m.lathe((0, 0, 0), prof[2:], "#62bf52", segs=36, grad=.10, kind=GRASS)
    for i in range(9): a = r.uniform(0, 6.28); d = r.uniform(3, 8.4); m.blob((math.sin(a) * d, 1.4 + (9 - d) * .28, math.cos(a) * d), (1.0, .8, 1.0), shade("#4bb35a", r.uniform(.85, 1.1)), seed=i, sub=2, kind=LEAF, par=.4)
    return m


ALL = [wheel, lambda: crate("red", "#ee5a4c", MARI), lambda: crate("teal", TEAL, CREAM), lambda: crate("gold", MARI, ROSE), matka, laddoo, plank, biscuit, pivot, hub, bell, rope, beam, tabla, mirchi, cooker, steam, sign, gate, isle]


def build(out):
    for fn in ALL: finish(fn(), out, None, dist=1.2, rays=16, ground=False)
