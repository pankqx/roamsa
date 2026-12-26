"""Street furniture, plants and the big moving landmarks."""
from kit import *
from buildings import *
from buildings import FONT


def tree(name, crown, c, h=5.2, seed_=1):
    m = Model(name); r = random.Random(seed_); s = Solids(); s.cyl((0, 0, 0), .32, 3)
    m.tube([(0, -.1, 0), (.06, h * .22, .04), (-.05, h * .42, 0), (.03, h * .60, -.03)], [.36, .24, .20, .15], "#8a5a3c", segs=9)
    for i in range(3): a = math.tau * i / 3 + .4; m.tube([(0, h * .40, 0), (math.sin(a) * .5, h * .56, math.cos(a) * .5), (math.sin(a) * 1.0, h * .70, math.cos(a) * 1.0)], [.13, .10, .06], "#8a5a3c", segs=6)
    for i, (x, y, z, R) in enumerate(crown): m.blob((x, y, z), (R, R * .82, R), shade(c, .84 + .30 * (y / h - .5) + r.uniform(-.04, .06)), seed=seed_ * 10 + i, rough=.20, sub=3, kind=LEAF, par=lambda p: .4 + .12 * p[1], grad=.16)
    return m, s


def palm():
    m = Model("palm"); s = Solids(); s.cyl((0, 0, 0), .28, 5); P = [(0, -.2, 0), (.18, 1.8, .05), (.55, 3.6, .1), (1.1, 5.3, .1), (1.75, 6.8, .05)]
    m.tube(P, [.30, .22, .19, .17, .16], "#b98a5a", segs=9); top = Vector(P[-1])
    for i in range(9):
        a = math.tau * i / 9; d = Vector((math.sin(a), 0, math.cos(a))); vs, fs = [], []; n = 7; side = Vector((d.z, 0, -d.x))
        for j in range(n):
            t = j / (n - 1); p = top + d * (3.1 * t) + Vector((0, 1.05 * math.sin(t * 2.2) - 1.75 * t * t, 0)); w = .52 * math.sin(math.pi * (t * .86 + .10)) ** .8
            vs += [tuple(p - side * w + Vector((0, -.20 * w, 0))), tuple(p + Vector((0, .10, 0))), tuple(p + side * w + Vector((0, -.20 * w, 0)))]
        for j in range(n - 1): fs += [[j * 3, j * 3 + 1, j * 3 + 4, j * 3 + 3], [j * 3 + 1, j * 3 + 2, j * 3 + 5, j * 3 + 4]]
        c = shade("#3fae5a", .92 + .16 * (i % 3) / 2); sway = lambda p: min(2.2, (Vector(p) - top).length * .8)
        m.add(vs, fs, c, kind=LEAF, par=sway, grad=.08); m.add([(x, y - .035, z) for x, y, z in vs], [f[::-1] for f in fs], shade(c, .72), kind=LEAF, par=sway, grad=0)
    for i in range(4): a = i * 1.6; m.ball((top.x + math.sin(a) * .22, top.y - .18, top.z + math.cos(a) * .22), .15, "#8a5a3c", segs=9, rings=6)
    return m, s


def banyan():
    m = Model("banyan"); s = Solids(); s.cyl((0, 0, 0), 1.5, 5); r = random.Random(3); b = "#8a5a3c"
    m.lathe((0, 0, 0), [(4.2, 0), (4.2, .42), (4.0, .50), (3.5, .50), (3.5, .40), (0, .42)], CREAM, segs=28); s.cyl((0, 0, 0), 4.2, .5, 16); m.lathe((0, .30, 0), [(3.45, .1), (3.4, .22), (0, .30)], "#8b5a3a", segs=28, grad=0)
    m.tube([(0, .3, 0), (.1, 2, 0), (0, 3.6, .1), (.1, 5.0, 0)], [1.5, 1.0, .95, .8], b, segs=14)
    for i in range(9): a = math.tau * i / 9; m.tube([(math.sin(a) * 1.9, .45, math.cos(a) * 1.9), (math.sin(a) * 1.05, 1.0, math.cos(a) * 1.05), (math.sin(a) * .85, 2.6, math.cos(a) * .85)], [.12, .34, .22], b, segs=7)
    for i in range(8):
        a = math.tau * i / 8 + .2; d = r.uniform(3.6, 5.0); m.tube([(0, 4.0, 0), (math.sin(a) * d * .5, 5.2, math.cos(a) * d * .5), (math.sin(a) * d, 6.2, math.cos(a) * d)], [.55, .36, .2], b, segs=8)
        for k in range(3):
            q = d * (.45 + .2 * k) + r.uniform(-.2, .2); aa = a + r.uniform(-.2, .2); y0 = 5.0 + .3 * k; L = r.uniform(1.6, 3.4); m.tube([(math.sin(aa) * q, y0, math.cos(aa) * q), (math.sin(aa) * q + .05, y0 - L, math.cos(aa) * q)], [.06, .025], shade(b, 1.12), segs=5, kind=LEAF, par=lambda p: max(0, 5 - p[1]) * .25, grad=0)
        m.blob((math.sin(a) * d, 7.0 + r.uniform(-.2, .5), math.cos(a) * d), (2.6, 1.8, 2.6), shade("#3f9d4a", r.uniform(.86, 1.08)), seed=i, rough=.18, sub=3, kind=LEAF, par=lambda p: .1 * p[1], grad=.18)
        x, z = math.sin(a) * d * .82, math.cos(a) * d * .82; m.cyl((x, 4.1, z), .015, 1.6, INK, segs=4, grad=0); lantern(m, (x, 3.6, z), (MARI, ROSE, "#7fe3d4", CORAL)[i % 4])
    m.blob((0, 8.6, 0), (3.6, 2.2, 3.6), shade("#3f9d4a", 1.10), seed=77, rough=.16, sub=3, kind=LEAF, par=.9, grad=.16); return m, s


def lantern(m, p, c, r=.24): m.lathe(p, [(r * .4, 0), (r * .9, r * .5), (r, r), (r * .9, r * 1.6), (r * .4, r * 2.1)], c, segs=12, kind=LAMP, grad=0); [m.lathe((p[0], p[1] + y, p[2]), [(r * .46, 0), (r * .46, r * .22)], GOLD, segs=10, grad=0) for y in (-r * .15, r * 2.05)]


def streetlight():
    m = Model("streetlight"); s = Solids(); s.cyl((0, 0, 0), .16, 5); c = "#22577a"
    m.lathe((0, 0, 0), [(.26, 0), (.26, .22), (.18, .34), (.12, .60), (.085, .9), (.07, 4.5), (.10, 4.6)], c, segs=12)
    for q in (-1, 1):
        m.tube([(0, 4.3, 0), (q * .35, 4.62, 0), (q * .80, 4.72, 0), (q * 1.05, 4.50, 0), (q * 1.02, 4.32, 0)], .045, c, segs=7, grad=0); m.tube([(0, 3.9, 0), (q * .28, 4.0, 0), (q * .42, 4.25, 0), (q * .30, 4.42, 0)], .028, c, segs=6, grad=0); lantern(m, (q * 1.02, 3.72, 0), "#ffd98a", .26)
    m.lathe((0, 4.6, 0), [(.12, 0), (.16, .12), (.06, .25), (.10, .36), (0, .62)], GOLD, segs=10, kind=GLOSS, grad=0); return m, s


def lamp_string():
    """Two poles with bulbs between them, 11 m apart, for the market street."""
    m = Model("lamp_string"); [string_lights(m, (-5.5, 6.2 + z * 0, z), (5.5, 6.2, z + 1.2), .9, 12, ("#ffcf7a", "#ff8fb0", "#8fe3ff", "#b7f08a"), .12) for z in (-1.2, .8)]; return m, None


def banner_pole():
    m = Model("banner_pole"); s = Solids(); s.cyl((0, 0, 0), .14, 5); m.lathe((0, 0, 0), [(.20, 0), (.20, .20), (.08, .36), (.06, 6.2), (.12, 6.3), (0, 6.5)], IRIS, segs=8)
    for f, o in (([0, 1, 2, 3, 4], .02), ([4, 3, 2, 1, 0], -.02)): m.add([(.08, 5.8, o), (.08, 3.9, o), (.52, 4.2, o), (.96, 3.9, o), (.96, 5.8, o)], [f], ROSE, kind=CLOTH, par=lambda p: p[0] * .5, grad=.04)
    m.tube([(0, 5.85, 0), (1.0, 5.85, 0)], .025, GOLD, segs=5, grad=0); return m, s


def bench():
    m = Model("bench"); s = Solids(); s.box((0, 0, 0), (1.9, .5, .6)); [m.box((0, .44, -.17 + i * .17), (1.9, .06, .14), "#c9824d", bevel=.02, seg=1) for i in range(3)]; [m.box((0, .62 + i * .17, -.30 - i * .04), (1.9, .14, .05), "#c9824d", bevel=.02, seg=1) for i in range(2)]
    for q in (-1, 1): m.box((q * .8, 0, 0), (.10, .46, .5), TEAL, bevel=.04); m.box((q * .8, .4, -.33), (.09, .52, .08), TEAL, bevel=.03, seg=1); m.tube([(q * .8, .46, .22), (q * .8, .70, .24), (q * .8, .72, -.28)], .03, TEAL, segs=6, grad=0)
    return m, s


def planter(): m = Model("planter"); s = Solids(); s.box((0, 0, 0), (1.9, .7, .9)); m.box((0, 0, 0), (1.9, .62, .9), CREAM, bevel=.12, seg=3); m.box((0, .5, 0), (1.7, .16, .7), "#8b5a3a", bevel=.04, seg=1); [m.blob((-.6 + i * .4, .82, (-1) ** i * .1), (.36, .32, .34), shade(LEAFC, .9 + .06 * i), seed=i, sub=2, kind=LEAF, par=.3) for i in range(4)]; [m.ball((-.72 + i * .24, 1.08 + (i % 2) * .08, .16 * (-1) ** i), .10, (ROSE, MARI, "#ffffff")[i % 3], segs=8, rings=5, kind=LEAF, par=.4, grad=0) for i in range(7)]; return m, s


def bush(): m = Model("bush"); [m.blob((x, .42 * k, z), (.75 * k, .62 * k, .70 * k), shade("#4fae4a", .92 + .06 * i), seed=i, sub=2, kind=LEAF, par=.35, grad=.16) for i, (x, z, k) in enumerate(((0, 0, 1), (.7, .2, .75), (-.65, .15, .8)))]; return m, None


def flowers():
    m = Model("flowers"); r = random.Random(5)
    for i in range(16): x, z = r.uniform(-.8, .8), r.uniform(-.8, .8); h = r.uniform(.22, .42); m.tube([(x, 0, z), (x + .02, h, z)], .015, LEAFC, segs=3, kind=LEAF, par=lambda p: p[1], grad=0); m.lathe((x + .02, h, z), [(.03, 0), (.10, .05), (.07, .09), (0, .08)], (MARI, ROSE, CORAL, "#ffffff", IRIS)[i % 5], segs=6, kind=LEAF, par=.4, grad=0)
    return m, None


def hydrant(): m = Model("hydrant"); s = Solids(); s.cyl((0, 0, 0), .2, .8); m.lathe((0, 0, 0), [(.20, 0), (.20, .08), (.14, .12), (.14, .50), (.18, .54), (.18, .60), (.13, .70), (.05, .78), (0, .80)], RED, segs=14, kind=GLOSS); [m.ball((q * .16, .40, 0), (.07, .065, .065), MARI, segs=8, rings=6, kind=GLOSS) for q in (-1, 1)]; return m, s


def bin_(): m = Model("bin"); s = Solids(); s.cyl((0, 0, 0), .32, .9); m.lathe((0, 0, 0), [(.24, 0), (.30, .06), (.32, .78), (.34, .80), (.34, .86)], TEAL, segs=16); m.lathe((0, .86, 0), [(.35, 0), (.33, .10), (.18, .20), (0, .22)], CREAM, segs=16); m.box((0, .86, .28), (.26, .08, .14), INK, bevel=.02, seg=1, grad=0); return m, s


def postbox(): m = Model("postbox"); s = Solids(); s.cyl((0, 0, 0), .32, 1.5); m.lathe((0, 0, 0), [(.32, 0), (.32, .16), (.27, .20), (.27, 1.15), (.34, 1.20), (.34, 1.27), (.24, 1.40), (0, 1.46)], RED, segs=20, kind=GLOSS); m.box((0, 1.0, .255), (.30, .05, .04), INK, bevel=.01, seg=1, grad=0); m.box((0, .62, .262), (.24, .22, .02), CREAM, bevel=.01, seg=1, grad=0); return m, s


def traffic_light():
    m = Model("traffic_light"); s = Solids(); s.cyl((0, 0, 0), .15, 4); m.lathe((0, 0, 0), [(.20, 0), (.20, .16), (.09, .30), (.07, 3.4)], INK, segs=10); m.box((0, 2.9, .10), (.42, 1.15, .30), INK, bevel=.10, seg=3)
    for i, c in enumerate(("#3ddc84", "#ffb703", "#ff4b3e")): m.ball((0, 3.10 + i * .35, .24), (.12, .12, .06), c, segs=12, rings=6, kind=NEON if i == 0 else MATTE, grad=0); m.lathe((0, 3.10 + i * .35 + .10, .26), [(.13, 0), (.13, .02)], INK, segs=10, grad=0)
    return m, s


def bus_stop():
    m = Model("bus_stop"); s = Solids(); s.box((0, 0, -.8), (4.2, 2.6, .15)); m.box((0, .1, -.80), (4.0, 2.2, .06), "#bfe6f7", bevel=.02, seg=1, kind=GLOSS); [m.box((q * 2.0, 0, z), (.12, 2.5, .12), IRIS, bevel=.03, seg=1) for q in (-1, 1) for z in (-.8, .5)]
    with m.push((0, 2.55, -.15), rx=-5): m.slab(rrect(4.7, 2.0, .35, 4), .16, MARI, bevel=.05)
    m.box((0, .42, -.45), (3.0, .09, .42), CORAL, bevel=.03, seg=1); [m.box((q * 1.2, 0, -.45), (.10, .44, .36), INK, bevel=.02, seg=1) for q in (-1, 1)]; m.text("SUNWHEEL", (0, 2.92, .86), .32, INK, depth=.05, font=FONT, grad=0); return m, s


def chai_stall():
    m = Model("chai_stall"); s = Solids(); s.box((0, 0, 0), (3.0, 1.2, 1.4)); m.box((0, .28, 0), (3.0, .85, 1.3), TEAL, bevel=.10); m.box((0, 1.12, .05), (3.3, .10, 1.6), "#c9824d", bevel=.03, seg=1); [m.box((q * 1.45, 1.1, z), (.09, 1.55, .09), CREAM, bevel=.02, seg=1) for q in (-1, 1) for z in (-.6, .6)]
    for q in (-1, 1): 
        with m.push((q * 1.05, .32, .72), rx=90): m.cyl((0, 0, -.32 + .32), .34, .08, INK, segs=18, bevel=.02); m.cyl((0, .03, 0), .10, .08, GOLD, segs=10, bevel=.02)
    with m.push((0, 0, -.55)): awning(m, 0, 3.05, 3.7, 2.2, RED, MARI, .55)
    m.lathe((-.7, 1.22, 0), [(.20, 0), (.27, .10), (.27, .30), (.17, .44), (.10, .46), (.10, .52), (0, .56)], CHROME_, segs=18, kind=GLOSS); m.tube([(-.45, 1.40, 0), (-.28, 1.52, .02), (-.22, 1.62, .03)], [.05, .035, .025], CHROME_, segs=7, kind=GLOSS, grad=0); [m.lathe((.1 + (i % 4) * .17, 1.22, -.1 + (i // 4) * .22), [(.05, 0), (.07, .13)], "#d9843b", segs=8, kind=GLOSS, grad=0) for i in range(8)]
    m.lathe((1.05, 1.22, .05), [(.15, 0), (.19, .04), (.19, .36), (.16, .40), (.16, .46), (0, .46)], "#f7c873", segs=16, kind=GLOSS, grad=0); sign(m, 0, .70, .66, "CUTTING CHAI", 2.0, .42, CREAM, RED, neon=False, size=.26); [lantern(m, (q * 1.3, 2.1, .95), MARI, .16) for q in (-1, 1)]
    for q in (-1, 1): m.cyl((q * .9, 0, 1.75), .20, .46, CORAL, segs=12, bevel=.05)
    return m, s


CHROME_ = "#d5dbe6"


def cart(name, c, goods):
    m = Model(name); s = Solids(); s.box((0, 0, 0), (2.2, 1.2, 1.2)); m.box((0, .62, 0), (2.2, .34, 1.15), c, bevel=.08); m.box((0, .94, 0), (2.3, .08, 1.25), "#c9824d", bevel=.02, seg=1)
    for q in (-1, 1):
        with m.push((q * .75, .38, .58), rx=90): m.lathe((0, 0, 0), [(.30, 0), (.38, .01), (.38, .07), (.30, .08)], INK, segs=20, grad=0); [m.box((0, .02, 0), (.05, .04, .66), CREAM, bevel=0, grad=0)]; m.box((0, .02, 0), (.66, .04, .05), CREAM, bevel=0, grad=0)
        m.box((q * 1.0, .9, 0), (.06, 1.45, .06), CREAM, bevel=.01, seg=1)
    r = random.Random(len(name))
    for i in range(6):
        for j in range(3): m.ball((-.85 + i * .34 + r.uniform(-.03, .03), 1.08 + r.uniform(0, .08), -.36 + j * .34), .15, goods[(i + j) % len(goods)], segs=9, rings=6, kind=GLOSS)
    m.lathe((0, 2.25, 0), [(1.45, 0), (1.40, .06), (.8, .42), (0, .60)], goods[0], segs=8); return m, s


def pigeon():
    m = Model("pigeon"); g = "#8f9bb8"
    m.ball((0, .15, .01), (.075, .075, .125), g, segs=10, rings=7); m.ball((0, .235, -.095), (.045, .055, .05), "#5c6a94", segs=9, rings=6); m.ball((0, .195, -.075), (.052, .05, .05), "#3fae9a", segs=9, rings=5, kind=GLOSS)
    m.lathe((0, 0, 0), [(0, 0)] * 1 + [(1e-6, 0)], g, segs=3) if False else None
    with m.push((0, .230, -.140), rx=-90): m.lathe((0, 0, 0), [(.013, 0), (0, .040)], GOLD, segs=6, grad=0)
    m.box((0, .15, .155), (.08, .02, .11), "#5c6a94", bevel=.008, seg=1, grad=0); [m.cyl((q * .028, 0, 0), .007, .09, CORAL, segs=5, grad=0) for q in (-1, 1)]; [m.ball((q * .038, .245, -.108), .009, INK, segs=5, rings=4, grad=0) for q in (-1, 1)]; return m, None


def pigeon_wing():
    m = Model("pigeon_wing"); m.ball((.10, 0, .02), (.115, .012, .065), "#a9b4cc", segs=10, rings=5, grad=0); m.ball((.17, .002, .035), (.06, .011, .05), "#5c6a94", segs=8, rings=4, grad=0); return m, None


def hill_letters():
    """Tall letters on the mountainside."""
    m = Model("hill_letters"); s = Solids(); x = -39
    for i, c in enumerate("ROAMSA"):
        w = 13.6 if c != "M" else 15.6; dy = (0, 1.2, .4, 1.6, .2, 1.0)[i]
        m.text(c, (x + w / 2, 7.6 + dy, 0), 17.5, CREAM, depth=2.2, font=FONT, grad=.05); m.text(c, (x + w / 2, 7.6 + dy, 1.16), 15.2, "#ffd98a", depth=.12, font=FONT, kind=LAMP, grad=0)
        for q in (-1, 1): m.cyl((x + w / 2 + q * 3.2, -16, -1.0), .55, 20 + dy, "#a8623a", segs=8, grad=0)
        s.box((x + w / 2, 0, 0), (w, 15, 2.5)); x += w + .1
    return m, s


def billboard():
    m = Model("billboard"); [m.cyl((q * 3.0, 0, -.2), .16, 3.2, INK, segs=8, grad=0) for q in (-1, 1)]; m.box((0, 2.6, 0), (9.2, 4.8, .45), INK, bevel=.12); m.box((0, 2.85, .22), (8.7, 4.3, .06), "#ff6f91", bevel=0, grad=.12)
    m.ball((2.6, 4.9, .28), (1.25, 1.25, .05), MARI, segs=28, rings=5, grad=0); m.prism([(-4.3, 0), (4.3, 0), (4.3, 1.0), (2.4, 1.9), (.6, .9), (-1.6, 2.3), (-4.3, .8)], .04, TEAL, pos=(0, 2.87, .28), grad=0); m.text("CHAI FIRST", (-1.1, 5.9, .36), 1.15, CREAM, depth=.08, font=FONT, kind=NEON, grad=0); m.text("then everything else", (-1.1, 5.0, .36), .52, INK, depth=.05, font=FONT, grad=0)
    for q in (-3, 0, 3): m.tube([(q, 7.4, 0), (q, 7.9, .5), (q, 7.8, 1.1)], .05, INK, segs=5, grad=0); m.ball((q, 7.7, 1.15), .18, "#ffe2a0", segs=8, rings=5, kind=LAMP, grad=0)
    return m, None


def billboard_sea():
    m = Model("billboard_sea"); [m.cyl((q * 3.0, 0, -.2), .16, 3.2, INK, segs=8, grad=0) for q in (-1, 1)]; m.box((0, 2.6, 0), (9.2, 4.8, .45), INK, bevel=.12); m.box((0, 2.85, .22), (8.7, 4.3, .06), "#4a3aa8", bevel=0, grad=.12)
    m.tube([(math.sin(math.tau * i / 28) * 1.5 - 2.5, 5.0 + math.cos(math.tau * i / 28) * 1.5, .32) for i in range(28)], .09, MARI, closed=True, segs=6, kind=NEON, grad=0); [m.tube([(-2.5, 5.0, .32), (-2.5 + math.sin(a) * 1.5, 5.0 + math.cos(a) * 1.5, .32)], .05, ROSE, segs=5, kind=NEON, grad=0) for a in [math.tau * i / 8 for i in range(8)]]
    m.text("THE BIG WHEEL", (1.6, 5.5, .36), .78, "#ffe08a", depth=.07, font=FONT, kind=NEON, grad=0); m.text("top of the pier, top of the world", (1.6, 4.6, .36), .33, CREAM, depth=.04, font=FONT, grad=0); return m, None


def kite(): 
    m = Model("kite")
    for f, o in (([0, 1, 2, 3], 0), ([3, 2, 1, 0], -.01)): m.add([(0, .7, o), (-.5, 0, o), (0, -.7, o), (.5, 0, o)], [f], lambda p: ROSE if p[0] <= 0 else MARI, kind=CLOTH, par=.3, grad=0)
    for i in range(5): m.ball((math.sin(i) * .08, -.9 - i * .28, 0), .07, (TEAL, IRIS)[i % 2], segs=6, rings=4, kind=CLOTH, par=1.0, grad=0)
    return m, None


def sunwheel():
    """The great wheel of the plaza. Turns around Z. Origin at the axle."""
    m = Model("sunwheel"); R = 4.6; d = .55
    for r, w, c in ((R, .50, GOLD), (R - .62, .16, CORAL), (1.15, .34, GOLD)):
        for z in (-1, 1): pass
        n = 48; vs, fs = [], []; prof = [(r - w, -d / 2), (r - w * .2, -d / 2 - .06), (r, -d / 2 + .08), (r, d / 2 - .08), (r - w * .2, d / 2 + .06), (r - w, d / 2)]
        for i in range(n):
            a = math.tau * i / n
            for q, z in prof: vs.append((math.sin(a) * q, math.cos(a) * q, z))
        k = len(prof)
        for i in range(n):
            for j in range(k): fs.append([i * k + j, i * k + (j + 1) % k, ((i + 1) % n) * k + (j + 1) % k, ((i + 1) % n) * k + j])
        m.add(vs, fs, c, kind=GLOSS, grad=0)
    for i in range(16):
        with m.push((0, 0, 0), rz=22.5 * i):
            big = i % 2 == 0; m.prism([(-.12, 1.0), (.12, 1.0), (.26 if big else .12, 2.4), (.10, 3.95), (-.10, 3.95), (-.26 if big else -.12, 2.4)], .34, GOLD if big else CORAL, pos=(0, 0, -.17), bevel=.06, kind=GLOSS, grad=0)
            if big: [m.ball((0, 2.4, z), (.22, .22, .09), "#fff0b8", segs=14, rings=6, kind=LAMP, grad=0) for z in (-.19, .19)]
            [m.ball((0, 4.36, z), .13, TEAL if big else "#fff0b8", segs=8, rings=5, kind=LAMP, grad=0) for z in (-.33, .33)]; m.ball((0, R + .10, 0), .20, GOLD, segs=8, rings=6, kind=GLOSS, grad=0)
    [m.ball((0, 0, z), (.86, .86, .34), "#ffe08a", segs=24, rings=10, kind=LAMP, grad=0) for z in (-.2, .2)]; return m, None


def ferris_wheel():
    m = Model("ferris_wheel"); R = 11
    for z in (-.9, .9):
        m.tube([(math.sin(math.tau * i / 48) * R, math.cos(math.tau * i / 48) * R, z) for i in range(48)], .17, CREAM, segs=6, closed=True, grad=0); m.tube([(math.sin(math.tau * i / 36) * R * .62, math.cos(math.tau * i / 36) * R * .62, z) for i in range(36)], .10, ROSE, segs=6, closed=True, grad=0)
        for i in range(12): a = math.tau * i / 12; m.tube([(0, 0, z * .9), (math.sin(a) * R, math.cos(a) * R, z)], .09, (ROSE, MARI, TEAL)[i % 3], segs=6, grad=0)
        for i in range(48): a = math.tau * i / 48; m.ball((math.sin(a) * R, math.cos(a) * R, z * 1.18), .15, ("#ffe08a", "#ff8fb0", "#8fe3ff", "#c9f08a")[i % 4], segs=6, rings=4, kind=NEON, grad=0)
    with m.push((0, 0, -1.3), rx=90): m.cyl((0, 0, 0), .8, 2.6, GOLD, segs=20, bevel=.2, kind=GLOSS, grad=0)
    return m, None


def ferris_frame():
    m = Model("ferris_frame"); s = Solids()
    for z in (-1.9, 1.9):
        for q in (-1, 1): m.tube([(q * 6, 0, z * 1.5), (0, 13, z)], [.42, .32], IRIS, segs=10); s.box((q * 5.6, 0, z * 1.45), (1.2, 3, 1.2))
    m.box((0, 0, 0), (9, .5, 5), CREAM, bevel=.15); s.box((0, 0, 0), (9, .5, 5)); return m, s


def ferris_cabin():
    m = Model("ferris_cabin"); m.tube([(0, 0, -.95), (0, 0, .95)], .06, INK, segs=6, grad=0); [m.tube([(0, 0, z), (0, -.75, z)], .05, INK, segs=6, grad=0) for z in (-.6, .6)]
    m.lathe((0, -1.0, 0), [(1.1, 0), (1.05, .10), (.55, .34), (0, .40)], "#ffffff", segs=14); [m.cyl((math.sin(a) * .88, -1.9, math.cos(a) * .88), .05, .95, CREAM, segs=6, grad=0) for a in [math.tau * i / 6 for i in range(6)]]; m.lathe((0, -2.6, 0), [(.55, 0), (.92, .18), (1.0, .55), (1.0, .72), (.9, .74), (.84, .4), (0, .30)], "#ffffff", segs=16, kind=GLOSS); m.ball((0, -1.25, 0), .16, "#ffe2a0", segs=8, rings=6, kind=LAMP, grad=0); return m, None


def pavilion():
    m = Model("pavilion"); s = Solids(); m.lathe((0, 0, 0), [(4.4, 0), (4.4, .18), (4.0, .20), (4.0, .38), (3.6, .40), (3.6, .55)], CREAM, segs=8); s.cyl((0, 0, 0), 3.7, .55, 8); s.cyl((0, 0, 0), 4.2, .2, 8)
    for i in range(8): a = math.tau * i / 8; x, z = math.sin(a) * 3.0, math.cos(a) * 3.0; column(m, (x, .55, z), .16, 3.2, CREAM, CORAL); s.cyl((x, 0, z), .25, 3.5)
    m.lathe((0, 3.75, 0), [(3.5, 0), (3.7, .10), (3.7, .34), (3.4, .44)], CORAL, segs=8); dome(m, (0, 4.3, 0), 2.7, TEAL, segs=24, ribs=16); [lantern(m, (math.sin(a) * 3.0, 3.0, math.cos(a) * 3.0), MARI, .20) for a in [math.tau * (i + .5) / 8 for i in range(8)]]; return m, s


def rail_pillar(): m = Model("rail_pillar"); s = Solids(); s.box((0, 0, 0), (1.3, 9, 1.3)); m.box((0, 0, 0), (1.7, .5, 1.7), CREAM, bevel=.12); m.lathe((0, .4, 0), [(.62, 0), (.52, .5), (.48, 5.6), (.62, 6.6), (1.15, 7.4)], CREAM, segs=12); m.box((0, 7.6, 0), (2.6, .55, 1.1), CORAL, bevel=.16, seg=3); return m, s


def rock(): m = Model("rock"); m.blob((0, .35, 0), (1.0, .75, .85), "#b9a795", seed=2, rough=.42, sub=2, grad=.12); m.blob((.8, .18, .3), (.5, .40, .45), "#a8957f", seed=5, rough=.4, sub=1, grad=.1); return m, None


def umbrella(name, c): m = Model(name); m.cyl((0, 0, 0), .05, 2.5, CREAM, segs=8, grad=0); n = 10; [m.add([(0, 2.75, 0), (math.sin(math.tau * i / n) * 1.6, 2.15, math.cos(math.tau * i / n) * 1.6), (math.sin(math.tau * (i + 1) / n) * 1.6, 2.15, math.cos(math.tau * (i + 1) / n) * 1.6), (0, 2.70, 0), (math.sin(math.tau * i / n) * 1.58, 2.10, math.cos(math.tau * i / n) * 1.58), (math.sin(math.tau * (i + 1) / n) * 1.58, 2.10, math.cos(math.tau * (i + 1) / n) * 1.58)], [[0, 1, 2], [5, 4, 3]], c if i % 2 else CREAM, grad=.05) for i in range(n)]; m.box((1.1, .0, .3), (.75, .28, 1.9), c, bevel=.10); m.box((1.1, .26, -.45), (.75, .22, .5), CREAM, bevel=.08); return m, None


CROWN_A = [(0, 4.6, 0, 1.75), (1.1, 4.0, .4, 1.2), (-1.0, 4.1, .5, 1.25), (.2, 3.9, -1.1, 1.2), (-.1, 5.5, .1, 1.15)]
CROWN_B = [(0, 4.2, 0, 1.5), (.9, 3.7, .7, 1.1), (-.9, 3.8, -.4, 1.15), (.3, 5.2, -.2, 1.2), (-.4, 4.7, .8, 1.0), (.7, 4.5, -.9, .95)]
ALL = [lambda: tree("tree_round", CROWN_A, "#5fc04f", 5.2, 1), lambda: tree("tree_gulmohar", CROWN_B, "#ff6a3d", 5.2, 2), lambda: tree("tree_jacaranda", CROWN_B, "#a583f0", 5.4, 3), lambda: tree("tree_deep", CROWN_A, "#33a06a", 5.8, 4),
       palm, banyan, streetlight, lamp_string, banner_pole, bench, planter, bush, flowers, hydrant, bin_, postbox, traffic_light, bus_stop, chai_stall, lambda: cart("cart_fruit", LEAFC, (CORAL, MARI, "#e4002b")), lambda: cart("cart_flowers", IRIS, (ROSE, MARI, "#ffffff")), kite, pigeon, pigeon_wing, hill_letters, billboard, billboard_sea,
       sunwheel, ferris_wheel, ferris_frame, ferris_cabin, pavilion, rail_pillar, rock, lambda: umbrella("umbrella_red", CORAL), lambda: umbrella("umbrella_blue", "#4aa8ea")]


def build(out):
    for fn in ALL: m, s = fn(); finish(m, out, s, dist=1.6, rays=18)
