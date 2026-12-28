"""Buildings. Front faces +Z, origin at the centre of the footprint."""
import math, random
from kit import *

FONT = str(__import__("pathlib").Path(__file__).resolve().parents[2] / "game/assets/fonts/LeagueSpartan-ExtraBold.ttf")
CREAM, INK, GOLD, RED, LEAFC, WOOD, STONE = "#fff1dc", "#1b2a49", "#ffb703", "#e4002b", "#4fb34a", "#a8623a", "#e9d8c0"
CORAL, MARI, TEAL, ROSE, IRIS, MINT, SKY = "#ff8a5b", "#ffd166", "#3fc1c0", "#f25f7a", "#6a5acd", "#9be0b4", "#7cc6f2"
GLASS = "#7fc4e8"
rnd = random.Random(1)
def seed(): return round(rnd.uniform(.02, .98), 3)


# ---- pieces, all drawn on a wall at z = 0 facing +Z ---------------------------
def window(m, x, y, w, h, frame=CREAM, style="arch", sill=True, box=None, z=0):
    """y is the bottom of the opening."""
    if style == "arch":
        m.prism(arch(w + .34, h + .26, .22, 7), .16, frame, pos=(x, y - .1, z - .02), bevel=.05, seg=1)
        m.prism(arch(w, h, .22, 7), .03, GLASS, pos=(x, y, z + .125), kind=WINDOW, par=seed(), grad=0)
    elif style == "round":
        m.prism(rrect(w + .30, h + .30, .28, 3, 0, h / 2), .16, frame, pos=(x, y, z - .02), bevel=.05, seg=1)
        m.prism(rrect(w, h, .18, 3, 0, h / 2), .03, GLASS, pos=(x, y, z + .125), kind=WINDOW, par=seed(), grad=0)
    else:
        m.box((x, y - .13, z), (w + .28, h + .26, .22), frame, bevel=.05, seg=1)
        m.box((x, y, z + .08), (w, h, .08), GLASS, bevel=0, kind=WINDOW, par=seed(), grad=0)
    m.box((x, y, z + .13), (.07, h * .92, .06), frame, bevel=.015, seg=1, grad=0)
    if h > 1.3: m.box((x, y + h * .52, z + .13), (w * .98, .07, .06), frame, bevel=.015, seg=1, grad=0)
    if sill: m.box((x, y - .2, z + .10), (w + .5, .14, .34), shade(frame, .93), bevel=.04, seg=1)
    if box: flowerbox(m, x, y - .06, z + .20, w + .1, box)


def flowerbox(m, x, y, z, w, flower):
    m.box((x, y - .16, z), (w, .24, .26), WOOD, bevel=.05, seg=1)
    n = max(3, int(w / .42))
    for i in range(n):
        q = x - w / 2 + w * (i + .5) / n
        m.ball((q, y + .14, z), (.21, .17, .17), shade(LEAFC, rnd.uniform(.85, 1.08)), segs=7, rings=4, kind=LEAF, par=.2)
        if i % 2 == 0: m.ball((q + .04, y + .28, z + .06), .085, flower, segs=5, rings=3, kind=LEAF, par=.2, grad=0)


def awning(m, x, y, w, d, c1, c2=CREAM, drop=.55, z=0):
    n = max(4, int(w / .5)); n += n % 2 == 0; s = w / n
    for i in range(n):
        a = x - w / 2 + s * i; b = a + s; c = c1 if i % 2 == 0 else c2
        for lift in (0,):
            m.add([(a, y, z), (b, y, z), (b, y - drop, z + d), (a, y - drop, z + d), (a, y - .07, z), (b, y - .07, z), (b, y - drop - .07, z + d), (a, y - drop - .07, z + d)],
                  [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5]], c, grad=.05)
        pts = [(a, y - drop)] + [(a + s / 2 - math.cos(math.pi * j / 6) * s / 2, y - drop - .10 - math.sin(math.pi * j / 6) * .16) for j in range(7)] + [(b, y - drop)]
        m.prism(pts, .05, c, pos=(0, 0, z + d - .03), kind=CLOTH, par=.25, grad=.03)


def dome(m, pos, r, color, finial=GOLD, onion=.14, segs=18, ribs=0):
    p = []
    for i in range(11):
        t = i / 10; a = t * math.pi / 2
        p.append((r * (math.cos(a) ** .85) * (1 + onion * math.sin(t * math.pi)), r * (.06 + 1.12 * math.sin(a) ** 1.15)))
    x, y, z = pos
    m.lathe(pos, [(r * 1.10, -.10 * r), (r * 1.16, -.04 * r), (r * 1.10, .05 * r)], shade(color, 1.18), segs=segs, grad=0)
    m.lathe(pos, p[:-1] + [(0, r * 1.20)], color, segs=segs, kind=GLOSS if ribs == 0 else MATTE)
    for i in range(ribs):
        a = math.tau * i / ribs; m.tube([(x + math.sin(a) * q * 1.01, y + h, z + math.cos(a) * q * 1.01) for q, h in p[:-1]], r * .028, shade(color, 1.2), segs=5, grad=0)
    if finial:
        k = r * .16; m.lathe((x, y + r * 1.14, z), [(k * 1.5, 0), (k * .5, k * .5), (k * .5, k), (k * 1.1, k * 1.7), (k * .35, k * 2.4), (k * .55, k * 3.0), (0, k * 4.6)], finial, segs=10, kind=GLOSS, grad=0)


def column(m, pos, r, h, color, trim=None):
    trim = trim or shade(color, 1.15)
    m.lathe(pos, [(r * 1.5, 0), (r * 1.55, .08), (r * 1.25, .16), (r * 1.05, .22), (r, .3), (r * .86, h * .6), (r * .84, h - .3), (r * 1.1, h - .2), (r * 1.45, h - .08), (r * 1.5, h)], color, segs=12)
    m.lathe((pos[0], pos[1] + h * .32, pos[2]), [(r * .98, 0), (r * 1.10, .05), (r * .97, .10)], trim, segs=12, grad=0)


def chhatri(m, pos, w, h, wall, top, n=4):
    x, y, z = pos
    m.box((x, y, z), (w + .3, .22, w + .3), shade(wall, 1.1), bevel=.06, seg=1)
    for i in (-1, 1):
        for j in (-1, 1): column(m, (x + i * w * .42, y + .2, z + j * w * .42), w * .055, h, wall)
    m.box((x, y + h + .18, z), (w + .55, .20, w + .55), shade(wall, 1.12), bevel=.07, seg=1)
    dome(m, (x, y + h + .42, z), w * .46, top)


def jharokha(m, x, y, wall, trim, roof, w=2.1):
    """A little enclosed balcony with a dome, hanging off the wall."""
    d = 1.05
    for i in range(4): m.box((x, y - .22 * (i + 1), (d - .22 * i) / 2 - .05), (w * (1 - .17 * i), .24, d - .22 * i), shade(trim, 1 - .04 * i), bevel=.07, seg=1)
    m.box((x, y, d / 2 - .05), (w + .16, .85, d + .1), wall, bevel=.07)
    m.box((x, y + .78, d / 2 - .05), (w + .30, .12, d + .22), trim, bevel=.04, seg=1)
    m.box((x, y + .85, d / 2 - .12), (w - .2, 1.35, d - .24), GLASS, bevel=0, kind=WINDOW, par=seed(), grad=0)
    for q in (-1, -.34, .34, 1): m.cyl((x + q * (w / 2 - .06), y + .9, d - .06), .065, 1.3, trim, segs=8, grad=0)
    for q in (-1, 1): m.cyl((x + q * (w / 2 - .06), y + .9, .10), .065, 1.3, trim, segs=8, grad=0)
    m.box((x, y + 2.15, d / 2 - .03), (w + .5, .18, d + .42), trim, bevel=.06, seg=1)
    with m.push((x, y + 2.36, d / 2 - .1), s=(1, 1, .72)): dome(m, (0, 0, 0), w * .44, roof, segs=12)


def balcony(m, x, y, w, floor=CREAM, rail=INK, d=1.25, plants=True, cloth=None):
    m.box((x, y - .22, d / 2), (w, .22, d + .1), floor, bevel=.06, seg=1)
    m.box((x, y + .92, d - .02), (w, .09, .10), rail, bevel=.03, seg=1, grad=0)
    for q in (-1, 1): m.box((x + q * (w / 2 - .05), y + .92, d / 2), (.09, .09, d), rail, bevel=.03, seg=1, grad=0)
    n = int(w / .36)
    for i in range(n + 1): m.box((x - w / 2 + .05 + (w - .1) * i / n, y, d - .02), (.05, .94, .05), rail, bevel=0, grad=0)
    for q in (-1, 1):
        for j in range(3): m.box((x + q * (w / 2 - .05), y, .25 + j * .38), (.055, .94, .055), rail, bevel=0, grad=0)
    m.box((x, y, .02), (min(w * .55, 1.7), 2.25, .12), GLASS, bevel=0, kind=WINDOW, par=seed(), grad=0)
    m.box((x, y + 2.2, .05), (min(w * .55, 1.7) + .3, .16, .22), floor, bevel=.04, seg=1)
    if plants:
        q = rnd.choice((-1, 1)); px = x + q * (w / 2 - .38)
        m.cyl((px, y, d - .42), .17, .32, rnd.choice((CORAL, TEAL, CREAM)), r2=.22, segs=10); m.blob((px, y + .62, d - .42), (.34, .42, .34), LEAFC, seed=int(px * 9), sub=1, kind=LEAF, par=.3)
    if cloth:
        for i, c in enumerate(cloth):
            cx = x - w * .30 + i * .62
            for f, o in (([0, 3, 2, 1], 0), ([0, 1, 2, 3], -.02)):
                m.add([(cx - .25, y + .98, d + .06 + o), (cx + .25, y + .98, d + .06 + o), (cx + .25, y + .28, d + .10 + o), (cx - .25, y + .28, d + .10 + o)], [f], c, kind=CLOTH, par=lambda p: .1 if p[1] > y + .9 else 1.0, grad=.05)


def cornice(m, y, w, d, color, out=.35, h=.34, teeth=None):
    m.box((0, y, 0), (w + out * 2, h, d + out * 2), color, bevel=.10, seg=2)
    if teeth:
        for (L, off, ry) in ((w, d / 2, 0), (w, d / 2, 180), (d, w / 2, 90), (d, w / 2, 270)):
            n = int(L / .8)
            with m.push((0, 0, 0), ry=ry):
                for i in range(n): m.box((-L / 2 + L * (i + .5) / n, y - .26, off + out * .45), (.26, .28, out * .9), teeth, bevel=0, grad=0)


def ac(m, x, y, z=0):
    m.box((x, y, z + .28), (.92, .62, .46), "#f4f2ea", bevel=.07); m.cyl((x - .14, y + .31, z + .50), .001, .02, INK)
    with m.push((x - .13, y + .31, z + .51), rx=90): m.cyl((0, 0, 0), .23, .03, "#8d97ad", segs=14, bevel=.01, grad=0); m.cyl((0, .02, 0), .07, .03, "#f4f2ea", segs=8, bevel=.01, grad=0)


def tank(m, x, y, z, color=INK, r=.85):
    for i in (-1, 1):
        for j in (-1, 1): m.box((x + i * r * .6, y, z + j * r * .6), (.12, .8, .12), "#8d97ad", bevel=0, grad=0)
    m.lathe((x, y + .8, z), [(r * .94, 0), (r, .08), (r, .5), (r * 1.03, .55), (r, .6), (r, 1.1), (r * 1.03, 1.15), (r, 1.2), (r, 1.55), (r * .55, 1.85), (r * .28, 1.88), (r * .28, 2.0), (0, 2.02)], color, segs=16)


def pots(m, x, y, z, c=CORAL, h=1.0):
    m.lathe((x, y, z), [(.18, 0), (.30, .14), (.32, .34), (.24, .46), (.30, .52)], c, segs=12)
    m.blob((x, y + .5 + h * .4, z), (.42, h * .55, .42), LEAFC, seed=int(x * 7 + z * 3), sub=2, kind=LEAF, par=.5)


def string_lights(m, a, b, sag=.6, n=9, colors=("#ffcf7a",), r=.09):
    a, b = Vector(a), Vector(b); P = [a.lerp(b, i / (n * 2)) - Vector((0, sag * 4 * (i / (n * 2)) * (1 - i / (n * 2)), 0)) for i in range(n * 2 + 1)]
    m.tube([tuple(p) for p in P], .018, INK, segs=4, grad=0)
    for i in range(1, n * 2, 2): m.ball((P[i].x, P[i].y - .10, P[i].z), r, colors[(i // 2) % len(colors)], segs=8, rings=5, kind=LAMP, grad=0)


def sign(m, x, y, z, text, w, h, back, fore, neon=True, size=None):
    m.prism(rrect(w, h, min(.35, h * .35), 4), .16, back, pos=(x, y, z), bevel=.05)
    m.prism(rrect(w - .18, h - .18, min(.28, h * .28), 4), .03, shade(back, 1.12), pos=(x, y, z + .15), grad=0)
    m.text(text, (x, y - h * .02, z + .22), size or h * .62, fore, depth=.09, font=FONT, kind=NEON if neon else MATTE, grad=0)


def door(m, x, w=1.5, h=2.5, color=TEAL, frame=CREAM, z=0, glass=False):
    m.prism(arch(w + .5, h + .35, .2, 8), .22, frame, pos=(x, 0, z - .02), bevel=.07)
    m.prism(arch(w, h, .2, 8), .06, GLASS if glass else color, pos=(x, 0, z + .16), kind=WINDOW if glass else MATTE, par=.9, grad=0 if glass else .08)
    if not glass:
        for q in (-1, 1):
            m.box((x + q * w * .24, .25, z + .22), (w * .34, h * .30, .05), shade(color, 1.15), bevel=.03, seg=1); m.box((x + q * w * .24, h * .42, z + .22), (w * .34, h * .26, .05), shade(color, 1.15), bevel=.03, seg=1)
            m.ball((x + q * .10, h * .42, z + .27), .055, GOLD, segs=8, rings=5, kind=GLOSS, grad=0)
    m.box((x, 0, z + .35), (w + .8, .14, .8), STONE, bevel=.04, seg=1)


def shopfront(m, x, w, h, frame, awn, name=None, back=INK, fore=GOLD):
    m.box((x, 0, .02), (w, .55, .20), shade(frame, .85), bevel=.05, seg=1)
    dw = 1.25; gx = x - (dw / 2 + .1)
    m.box((gx, .55, .02), (w - dw - .35, h - 1.25, .10), GLASS, bevel=0, kind=WINDOW, par=.97, grad=0)
    m.box((x + w / 2 - dw / 2 - .08, 0, .02), (dw, h - .72, .12), GLASS, bevel=0, kind=WINDOW, par=.95, grad=0)
    for q in (x - w / 2 + .06, x + w / 2 - .06, x + w / 2 - dw - .10): m.box((q, 0, .06), (.16, h - .6, .24), frame, bevel=.05, seg=1)
    m.box((x + w / 2 - dw + .10, 1.0, .12), (.05, .5, .08), GOLD, bevel=.02, seg=1, kind=GLOSS, grad=0)
    # goods in the window
    for i in range(int((w - dw) / .55)):
        c = rnd.choice((CORAL, MARI, TEAL, ROSE, IRIS)); m.box((x - w / 2 + .45 + i * .55, .56, .12), (.34, rnd.uniform(.25, .7), .10), c, bevel=.05, seg=1)
    awning(m, x, h - .1, w + .1, 1.35, awn, z=.06)
    if name: sign(m, x, h + .42, .06, name, min(w - .2, len(name) * .36 + .7), .72, back, fore)


def sides(w, d):
    """(rotation, wall length, distance to wall, is_front)"""
    return ((0, w, d / 2, True), (90, d, w / 2, False), (180, w, d / 2, False), (270, d, w / 2, False))


# ---- buildings -----------------------------------------------------------------
def flats(name, wall, trim, accent, floors=5, w=15, d=13, shops=None):
    m = Model(name); s = Solids(); g, f = 4.2, 3.2; H = g + f * floors
    m.box((0, 0, 0), (w + .3, g, d + .3), shade(trim, .96), bevel=.16, seg=2); m.box((0, g - .1, 0), (w, H - g + .1, d), wall, bevel=.28, seg=3); s.box((0, 0, 0), (w + .3, H, d + .3))
    cornice(m, g - .15, w, d, trim, .32, .36)
    for q in (-1, 1):       # corner bands
        for r in (-1, 1): m.box((q * (w / 2 - .28), g, r * (d / 2 - .28)), (.78, H - g - .2, .78), accent, bevel=.12, seg=1, grad=.06)
    for ry, L, off, front in sides(w, d):
        with m.push((0, 0, 0), ry=ry):
            with m.push((0, 0, off)):
                n = int((L - 1.6) / 2.75)
                for fl in range(floors):
                    y = g + f * fl + .75
                    for i in range(n):
                        x = -L / 2 + .8 + (L - 1.6) * (i + .5) / n
                        if front and i % 2 == 0: balcony(m, x, y - .62, 2.5, trim, accent, cloth=[rnd.choice((ROSE, SKY, MARI, CREAM, MINT)) for _ in range(3)] if rnd.random() < .35 else None)
                        elif front or ry != 180 or i % 2: window(m, x, y, 1.15, 1.55, trim, "arch" if fl == floors - 1 else "round", box=rnd.choice((ROSE, MARI, CREAM, None)) if front else None)
                        if not front and rnd.random() < .22: ac(m, x + .1, y - 1.05)
                with m.push((0, 0, .15)):
                    if front:
                        if shops:
                            q = (L - 3.2) / 2; shopfront(m, -L / 2 + q / 2 + .3, q, 3.7, trim, shops[0][1], shops[0][0], shops[0][2]); shopfront(m, L / 2 - q / 2 - .3, q, 3.7, trim, shops[1][1], shops[1][0], shops[1][2])
                        else:
                            for i in (-2, -1, 1, 2): window(m, i * L * .185, .9, 1.4, 2.0, CREAM, "arch", box=ROSE)
                        door(m, 0, 1.6, 2.7, accent)
                    else:
                        for i in range(n): window(m, -L / 2 + .8 + (L - 1.6) * (i + .5) / n, 1.2, 1.2, 1.6, CREAM, "round", sill=False)
    cornice(m, H - .1, w, d, trim, .45, .42, teeth=accent)
    m.box((0, H + .3, 0), (w - .1, .85, d - .1), wall, bevel=.10); m.box((0, H + 1.05, 0), (w + .2, .16, d + .2), trim, bevel=.05, seg=1); m.box((0, H + 1.13, 0), (w - .8, .10, d - .8), "#d8c3ab", bevel=0, grad=0)
    y = H + 1.2; m.box((-w * .22, y, -d * .15), (4.2, 2.5, 3.6), trim, bevel=.14); tank(m, -w * .22, y + 2.5, -d * .15, accent)
    for i in range(4): pots(m, w * .10 + i * 1.3, y, d * .34, rnd.choice((CORAL, TEAL, MARI)), .9)
    for q in (0, 1): m.cyl((w * .06 + q * 5.2, y, d * .10), .07, 2.6, WOOD, segs=6, grad=0)
    string_lights(m, (w * .06, y + 2.5, d * .10), (w * .06 + 5.2, y + 2.5, d * .10), .5, 8)
    return m, s


def haveli(name, wall, trim, roof, floors=3, w=15, d=13):
    m = Model(name); s = Solids(); g, f = 4.6, 3.5; H = g + f * floors
    m.box((0, 0, 0), (w, H, d), wall, bevel=.25, seg=2); m.box((0, 0, 0), (w + .5, .9, d + .5), shade(trim, .92), bevel=.12); s.box((0, 0, 0), (w + .4, H, d + .4))
    for i in range(floors + 1): cornice(m, g + f * i - .18, w, d, trim, .28 if i < floors else .6, .32, teeth=roof if i in (0, floors) else None)
    for ry, L, off, front in sides(w, d):
        with m.push((0, 0, 0), ry=ry):
            with m.push((0, 0, off)):
                n = 5 if front else 4
                for i in range(n):          # tall arcade
                    x = -L / 2 + L * (i + .5) / n
                    if front and i == 2: door(m, x, 1.8, 3.2, IRIS if wall != IRIS else TEAL, trim, z=.05)
                    else:
                        m.prism(arch(2.25, 3.75, .30, 8), .20, trim, pos=(x, .3, 0), bevel=.07); m.prism(arch(1.75, 3.35, .30, 8), .06, shade(wall, .62), pos=(x, .35, .16), grad=.12)
                        window(m, x, 1.3, .95, 1.7, trim, "arch", sill=False, z=.14)
                for fl in range(floors):
                    y = g + f * fl + .85
                    for i in range(n):
                        x = -L / 2 + L * (i + .5) / n
                        if front and ((fl + i) % 2 == 0) and fl < floors: jharokha(m, x, y, wall, trim, roof)
                        elif not front and i in (1, 2) and fl == 1: jharokha(m, x, y, wall, trim, roof)
                        else: window(m, x, y + .15, 1.05, 1.65, trim, "arch")
    m.box((0, H + .1, 0), (w - .3, .9, d - .3), wall, bevel=.1); y = H + 1.0
    n = 9
    for ry, L, off, front in sides(w, d):    # petal parapet
        with m.push((0, 0, 0), ry=ry):
            k = int(L / 1.05)
            for i in range(k): m.prism(arch(.86, 1.0, .5, 5), .20, trim, pos=(-L / 2 + L * (i + .5) / k, y - .05, off - .32), bevel=.05)
    for i in (-1, 1):
        for j in (-1, 1): chhatri(m, (i * (w / 2 - 1.5), y - .1, j * (d / 2 - 1.5)), 2.1, 1.7, trim, roof)
    m.lathe((0, y - .1, 0), [(3.0, 0), (3.0, 1.5), (3.2, 1.6), (3.2, 1.8)], wall, segs=20); 
    for i in range(10):
        with m.push((0, y + .1, 0), ry=36 * i): m.prism(arch(.8, 1.2, .3, 5), .08, GLASS, pos=(0, 0, 2.97), kind=WINDOW, par=seed(), grad=0)
    dome(m, (0, y + 1.75, 0), 2.75, roof, segs=26, ribs=12)
    return m, s


def shoprow(name, walls, trim, names, w=18, d=11):
    """Three narrow fronts joined together, like a street that grew by itself."""
    m = Model(name); s = Solids(); k = len(names); L = w / k
    for i, (nm, awn, back) in enumerate(names):
        x = -w / 2 + L * (i + .5); fl = (2, 3, 2)[i % 3]; H = 4.3 + 3.1 * fl; wall = walls[i % len(walls)]
        with m.push((x, 0, 0)):
            m.box((0, 0, 0), (L - .06, H, d), wall, bevel=.20, seg=2)
            with m.push((0, 0, d / 2)):
                shopfront(m, 0, L - .5, 3.6, trim, awn, nm, back, CREAM if back != CREAM else RED)
                for f in range(fl):
                    y = 5.35 + 3.1 * f; st = ("arch", "round", "square")[i % 3]
                    if (f + i) % 2 == 0: balcony(m, 0, y - .55, L - 1.1, trim, INK if i % 2 else back, cloth=[rnd.choice((ROSE, SKY, MARI, MINT)) for _ in range(4)] if rnd.random() < .5 else None)
                    else:
                        for q in (-1, 1): window(m, q * L * .23, y, 1.25, 1.6, trim, st, box=rnd.choice((ROSE, MARI, CREAM)))
            with m.push((0, 0, -d / 2), ry=180):
                for f in range(fl + 1):
                    for q in (-1, 1): window(m, q * L * .23, 1.3 + 3.2 * f, 1.0, 1.4, trim, "square", sill=False)
                ac(m, .3, 4.6)
            cornice(m, H - .12, L - .5, d, trim, .30, .36, teeth=shade(trim, .85))
            top = i % 3
            if top == 0: m.prism([(-L * .36, 0), (L * .36, 0), (L * .36, .7), (L * .22, 1.0), (L * .12, 1.7), (0, 1.95), (-L * .12, 1.7), (-L * .22, 1.0), (-L * .36, .7)][::1], .45, wall, pos=(0, H + .15, d / 2 - .45), bevel=.10); m.ball((0, H + 1.15, d / 2 + .02), (.36, .36, .10), trim, segs=14, rings=6)
            elif top == 1: chhatri(m, (0, H + .2, d * .22), 2.6, 1.9, trim, back)
            else:
                m.box((0, H + .15, 0), (L - .4, .7, d - .4), trim, bevel=.08, seg=1); tank(m, -.8, H + .8, -d * .2, back)
                for q in range(3): pots(m, -1.2 + q * 1.2, H + .8, d * .34, CORAL, .8)
        s.box((x, 0, 0), (L, H, d))
    return m, s


def tower(name, skin, frame, accent, tiers, crown="terrace", round_=1.6):
    """Glass tower made of stacked rounded tiers. tiers: (width, depth, floors)."""
    m = Model(name); s = Solids(); y = 0.0; f = 3.3
    w, d, _ = tiers[0]
    m.slab(rrect(w + 1.2, d + 1.2, round_ + .4, 4), .5, STONE, bevel=.08); s.box((0, 0, 0), (w + .6, .5, d + .6)); y = .5
    for ti, (w, d, n) in enumerate(tiers):
        r = min(round_, w * .3); g = 5.2 if ti == 0 else 0
        if ti == 0:
            m.slab(rrect(w - 1.6, d - 1.6, r, 5), g, skin, y=y, kind=WINDOW, par=.96, grad=0)
            for x, z in rrect(w - .5, d - .5, r, 1): m.cyl((x, y, z), .34, g, frame, segs=12)
            for q in (-.25, 0, .25): m.cyl((q * w, y, d / 2 - .3), .28, g, frame, segs=12); m.cyl((q * w, y, -d / 2 + .3), .28, g, frame, segs=12)
            m.slab(rrect(w + 1.6, 2.2, .5, 3, 0, d / 2 + .5), .28, accent, y=y + 3.6, bevel=.08)
            y += g
        H = f * n; s.box((0, y if ti else .5, 0), (w, H + (g if ti == 0 else 0), d))
        pts = rrect(w, d, r, 5)
        for fl in range(n):
            yy = y + f * fl; m.slab(rrect(w + .35, d + .35, r + .1, 5), .62, frame if fl % 5 else accent, y=yy, bevel=.10, grad=.03)
            # individually lit panes
            P = []
            for i in range(len(pts)):
                a, b = Vector((*pts[i], 0)), Vector((*pts[(i + 1) % len(pts)], 0)); L = (b - a).length; k = max(1, round(L / 1.9))
                P += [(a.lerp(b, j / k), a.lerp(b, (j + 1) / k), L > 1.5) for j in range(k)]
            for a, b, wide in P:
                m.add([(a.x, yy + .6, a.y), (b.x, yy + .6, b.y), (b.x, yy + f, b.y), (a.x, yy + f, a.y)], [[3, 2, 1, 0]], skin, kind=WINDOW, par=seed(), grad=0)
                if wide and fl % 1 == 0: m.box((a.x, yy + .55, a.y), (.12, f - .5, .12), frame, bevel=0, grad=0)
        y += H
        m.slab(rrect(w + .5, d + .5, r + .15, 5), .7, frame, y=y, bevel=.14); y += .7
        nxt = tiers[ti + 1] if ti + 1 < len(tiers) else (0, 0, 0)
        for i in range(10):     # terrace garden round the next tier
            a = math.tau * i / 10 + .3; x, z = math.sin(a) * w * .43, math.cos(a) * d * .43
            if abs(x) > nxt[0] / 2 + .4 or abs(z) > nxt[1] / 2 + .4:
                m.blob((x, y + .35, z), (.9, .75, .9), shade(LEAFC, rnd.uniform(.85, 1.1)), seed=i, sub=2, kind=LEAF, par=.4)
    w, d, _ = tiers[-1]
    if crown == "dome":
        m.lathe((0, y, 0), [(w * .40, 0), (w * .40, 2.2), (w * .43, 2.4), (w * .43, 2.8)], frame, segs=24)
        for i in range(12):
            with m.push((0, y + .3, 0), ry=30 * i): m.prism(arch(w * .13, 1.7, .3, 5), .08, skin, pos=(0, 0, w * .395), kind=WINDOW, par=seed(), grad=0)
        dome(m, (0, y + 2.75, 0), w * .38, accent, segs=28, ribs=14)
    elif crown == "ring":
        for i in range(3): m.lathe((0, y + 1.0 + i * 1.7, 0), [(w * (.42 - .08 * i), 0), (w * (.45 - .08 * i), .15), (w * (.45 - .08 * i), .5), (w * (.42 - .08 * i), .65)], (accent, frame, accent)[i], segs=28, kind=(LAMP, MATTE, LAMP)[i])
        m.cyl((0, y, 0), .35, 6.0, frame, segs=10); m.lathe((0, y + 6, 0), [(.35, 0), (.14, .6), (.10, 7), (0, 7.4)], frame, segs=8); m.ball((0, y + 13.4, 0), .28, RED, segs=10, rings=6, kind=NEON, grad=0)
    else:
        m.box((0, y, 0), (w * .45, 2.6, d * .45), frame, bevel=.3, seg=3)
        for i in (-1, 1): chhatri(m, (i * w * .30, y, d * .24), 2.4, 2.0, frame, accent)
    return m, s


def cinema(name="cinema"):
    m = Model(name); s = Solids(); w, d, H = 20, 16, 11; s.box((0, 0, 0), (w, H, d))
    m.box((0, 0, 0), (w, H, d), "#5a3fa8", bevel=.6, seg=4); m.box((0, 0, 0), (w + .3, 1.0, d + .3), INK, bevel=.12)
    for ry, L, off in ((90, d, w / 2), (270, d, w / 2), (180, w, d / 2)):     # striped flanks with porthole windows and posters
        with m.push((0, 0, 0), ry=ry):
            for i in range(int(L / 2.4)):
                x = -L / 2 + 1.5 + i * (L - 3) / (int(L / 2.4) - 1); m.box((x, .6, off - .06), (.42, H - 1.2, .22), ("#7a5cd0", "#ffb703")[i % 3 == 1], bevel=.08, seg=1)
                if i % 2: m.cyl((x + 1.15, 0, 0), .001, .001, INK) if False else None
            for i in range(int(L / 4.8)):
                x = -L / 2 + 3.4 + i * 4.8
                with m.push((x, 8.0, off - .02), rx=90): m.cyl((0, 0, 0), .95, .16, CREAM, segs=22, bevel=.05); m.cyl((0, .12, 0), .72, .06, GLASS, segs=22, bevel=.01, kind=WINDOW, par=seed(), grad=0)
                m.box((x, 1.7, off + .02), (2.5, 3.8, .14), GOLD, bevel=.06, seg=1); m.box((x, 1.85, off + .08), (2.2, 3.5, .10), (TEAL, ROSE, CORAL, IRIS)[i % 4], bevel=.03, seg=1, grad=.18); m.ball((x, 3.9, off + .18), (.62, .62, .06), MARI, segs=18, rings=5, grad=0); m.prism([(-.95, 0), (.95, 0), (.3, 1.2), (0, .7), (-.35, 1.0)], .05, INK, pos=(x, 1.9, off + .17), grad=0)
    m.box((0, H - .1, 0), (w + .4, .5, d + .4), MARI, bevel=.12); m.box((-4, H + .3, -3), (5, 2.2, 4), "#7a5cd0", bevel=.25, seg=3); [ac(m, 2 + i * 1.6, H + .35, -4) for i in range(4)]; tank(m, 6.5, H + .3, 2.0, ROSE, 1.0)
    for i in range(7):      # ribbed deco front
        h = H + 5.5 - abs(i - 3) * 1.55; m.box(((i - 3) * 1.75, 0, d / 2 - .2), (1.62, h, 1.5), (ROSE, "#ff8fa3")[i % 2], bevel=.35, seg=4)
    for q in (-1, 1): m.box((q * 7.0, .0, d / 2), (.30, H + 1.5, .5), MARI, bevel=.10, kind=NEON, grad=0)
    with m.push((0, 0, d / 2 + .55)):
        m.box((0, 4.3, 1.3), (13.4, 1.7, 2.9), CREAM, bevel=.25, seg=3); m.box((0, 4.15, 1.3), (13.6, .2, 3.1), GOLD, bevel=.08, kind=GLOSS)
        for i in range(22): m.ball((-6.3 + i * .6, 4.22, 2.88), .10, "#ffd98a", segs=7, rings=4, kind=NEON, grad=0)
        m.text("TONIGHT: MONSOON EXPRESS", (0, 5.15, 2.78), .78, INK, depth=.08, font=FONT, grad=0)
        m.text("RANG MAHAL", (0, 9.6, .34), 1.95, "#ffe08a", depth=.22, font=FONT, kind=NEON, grad=0)
        for q in (-1.6, 0, 1.6): m.box((q, .1, .22), (1.4, 3.1, .12), GLASS, bevel=0, kind=WINDOW, par=.97, grad=0); m.box((q - .74, .1, .25), (.12, 3.2, .18), GOLD, bevel=.03, seg=1, kind=GLOSS, grad=0)
        for q in (-1, 1):
            for i, c in enumerate((TEAL, CORAL)):
                x = q * (4.1 + i * 1.75); m.box((x, .9, .10), (1.35, 2.2, .12), GOLD, bevel=.05, seg=1); m.box((x, 1.0, .16), (1.15, 2.0, .06), c, bevel=.02, seg=1); m.ball((x, 2.2, .22), (.36, .36, .05), MARI, segs=14, rings=5, grad=0); m.box((x, 1.2, .21), (.8, .16, .03), CREAM, bevel=0, grad=0)
    return m, s


def fuel_station(name="fuel_station"):
    m = Model(name); s = Solids()
    for q in (-1, 1):
        column(m, (q * 4.6, .14, 0), .34, 4.7, CREAM, RED); s.cyl((q * 4.6, 0, 0), .5, 5)
        m.box((q * 2.6, .14, 0), (1.3, .22, 3.2), STONE, bevel=.10); m.box((q * 2.6, .36, 0), (.95, 1.75, .75), RED if q < 0 else TEAL, bevel=.18, seg=3, kind=GLOSS); s.box((q * 2.6, 0, 0), (1.1, 2.1, 1.0))
        for z in (-1, 1):
            m.box((q * 2.6, 1.25, z * .37), (.66, .52, .06), "#dff6ff", bevel=.04, kind=NEON, grad=0); m.box((q * 2.6, .75, z * .37), (.5, .30, .05), CREAM, bevel=.03, seg=1, grad=0)
        m.tube([(q * 2.6 + .5, 1.6, 0), (q * 2.6 + .85, 1.3, .1), (q * 2.6 + .82, .7, .2), (q * 2.6 + .58, .95, .28)], .045, INK, segs=6, grad=0); m.box((q * 2.6 + .55, .92, .28), (.12, .34, .14), INK, bevel=.03, seg=1, grad=0)
        m.ball((q * 2.6, 2.32, 0), (.32, .26, .32), MARI, segs=12, rings=8, kind=LAMP, grad=0)
    m.slab(rrect(13.4, 8.2, 1.4, 6), .75, CREAM, y=4.8, bevel=.16); m.slab(rrect(13.7, 8.5, 1.5, 6), .32, RED, y=5.0, bevel=.08); m.slab(rrect(12.2, 7.0, 1.0, 5), .06, "#fff4d0", y=4.75, kind=LAMP, grad=0)
    m.text("FULL TANK", (0, 5.95, 3.9), 1.15, RED, depth=.25, font=FONT, kind=NEON, grad=0); m.text("FULL TANK", (0, 5.95, -3.9), 1.15, RED, depth=.25, ry=180, font=FONT, kind=NEON, grad=0)
    with m.push((0, .14, -8.6)):     # kiosk
        m.box((0, 0, 0), (9, 3.4, 4.2), TEAL, bevel=.3, seg=3); m.box((0, 3.3, 0), (9.5, .4, 4.7), CREAM, bevel=.12)
        with m.push((0, 0, 2.1)): shopfront(m, -1.9, 4.6, 3.1, CREAM, RED); shopfront(m, 2.6, 3.4, 3.1, CREAM, MARI)
        s.box((0, 0, -8.6), (9, 3.7, 4.2))
    return m, s


# ---- buildings you can walk into ----------------------------------------------------
def loom_and_lane():
    """Clothes shop. Hollow ground floor, open front door on +Z."""
    m = Model("loom_and_lane"); s = Solids(); w, d, H, wall, trim = 16, 13, 5.0, "#ff6f91", CREAM; t = .4
    fl = "#f7d9b8"
    # floor, ceiling, walls
    m.box((0, 0, 0), (w, .16, d), fl, bevel=.02, seg=1, grad=0); s.box((0, 0, 0), (w, .16, d))
    for i in range(8):
        for j in range(6):
            if (i + j) % 2: m.box((-w / 2 + 1 + i * 2, .155, -d / 2 + 1.08 + j * 2.16), (1.96, .012, 2.12), "#ffe9cf", bevel=0, grad=0)
    m.box((0, H - .3, 0), (w, .3, d), "#fff7ea", bevel=0, grad=0)
    for x in (-1, 1): m.box((x * (w / 2 - t / 2), 0, 0), (t, H, d), wall, bevel=.06, seg=1, grad=.05); s.box((x * (w / 2 - t / 2), 0, 0), (t, H, d)); m.box((x * (w / 2 - t - .04), .16, 0), (.08, H - .5, d - .9), "#ffe3ea", bevel=0, grad=.04)
    m.box((0, 0, -d / 2 + t / 2), (w, H, t), wall, bevel=.06, seg=1); s.box((0, 0, -d / 2 + t / 2), (w, H, t)); m.box((0, .16, -d / 2 + t + .04), (w - .9, H - .5, .08), "#3fc1c0", bevel=0, grad=.06)
    # front: two display windows and a wide doorway
    z = d / 2 - t / 2
    for q in (-1, 1):
        m.box((q * (w / 2 - .5), 0, z), (1.0, H, t), wall, bevel=.06, seg=1); s.box((q * (w / 2 - .5), 0, z), (1.0, H, t))
        m.box((q * 4.45, 0, z), (5.2, .55, t), trim, bevel=.06, seg=1); s.box((q * 4.45, 0, z), (5.2, 4, t)); m.box((q * 1.75, 0, z), (.30, 3.9, .5), trim, bevel=.07, seg=1); m.box((q * 4.45, 3.7, z), (5.4, .22, .5), trim, bevel=.06, seg=1)
        for i in range(3): m.box((q * (1.95 + i * 1.72 + .82), .5, z), (.05, 3.3, .08), trim, bevel=0, grad=0)
        # display plinths with mannequins
        for i, c in enumerate((IRIS, MARI)):
            x = q * (3.2 + i * 2.4); m.cyl((x, .16, z - 1.2), .72, .30, CREAM, segs=20); mannequin(m, (x, .46, z - 1.2), c, (TEAL, ROSE)[i])
    m.box((0, 3.9, z), (w, H - 3.9, t), wall, bevel=.06, seg=1); s.box((0, 3.9, z), (w, H - 3.9, t))
    # rails of clothes
    for x, zz, ry in ((-6.6, -1.0, 90), (-6.6, 2.4, 90), (6.6, -1.0, 270), (6.6, 2.4, 270), (-2.4, .6, 0), (2.4, .6, 0)):
        with m.push((x, .16, zz), ry=ry): rail(m)
        s.box((x, 0, zz), (2.4, 1.5, .6), ry=ry)
    # shelves of shoes on the back wall
    for r in range(3):
        for c in (-1, 1):
            m.box((c * 5.0, .9 + r * 1.0, -d / 2 + .75), (4.2, .10, .60), WOOD, bevel=.03, seg=1)
            for i in range(6):
                q = c * 5.0 - 1.7 + i * .68; col = rnd.choice((RED, MARI, IRIS, TEAL, ROSE, CREAM))
                for k in (-.10, .10): m.ball((q + k, 1.09 + r * 1.0, -d / 2 + .78), (.075, .085, .17), col, segs=8, rings=6); m.box((q + k, 1.0 + r * 1.0, -d / 2 + .78), (.15, .05, .36), CREAM, bevel=.02, seg=1, grad=0)
    # counter, mirror, stool, lamps
    m.box((0, .16, -4.0), (3.6, 1.05, .9), IRIS, bevel=.14, seg=3); m.box((0, 1.2, -4.0), (3.9, .12, 1.15), CREAM, bevel=.05); s.box((0, 0, -4.0), (3.8, 1.3, 1.1)); m.box((.9, 1.32, -4.0), (.55, .36, .35), INK, bevel=.06); m.box((.9, 1.45, -3.81), (.42, .22, .03), "#9ff0e6", bevel=0, kind=NEON, grad=0)
    m.text("LOOM & LANE", (0, 3.25, -d / 2 + .60), .78, "#fff3c4", depth=.12, font=FONT, kind=NEON, grad=0)
    m.prism(arch(1.9, 2.9, .2, 10), .14, GOLD, pos=(-6.0, .16, -4.6), bevel=.05); m.prism(arch(1.55, 2.65, .2, 10), .02, "#cfeaf7", pos=(-6.0, .22, -4.46), kind=GLOSS, grad=.05)
    m.cyl((4.6, .16, 3.3), .55, .45, TEAL, segs=20, bevel=.14); s.cyl((4.6, 0, 3.3), .5, .6)
    m.lathe((0, .175, 1.9), [(1.75, 0), (1.75, .015)], ROSE, segs=32, grad=0); m.lathe((0, .185, 1.9), [(1.35, 0), (1.35, .012)], MARI, segs=32, grad=0); m.lathe((0, .195, 1.9), [(.9, 0), (.9, .012)], CREAM, segs=32, grad=0)
    for x in (-5, 0, 5):
        for zz in (-2.4, 2.4): m.cyl((x, H - 1.25, zz), .02, .95, INK, segs=5, grad=0); m.lathe((x, H - 1.65, zz), [(.48, 0), (.44, .12), (.16, .40), (0, .44)], GOLD, segs=18, kind=GLOSS); m.ball((x, H - 1.62, zz), .20, "#ffe2a0", segs=12, rings=6, kind=NEON, grad=0)
    # upper floors and roof
    m.box((0, H, 0), (w + .1, 6.6, d + .1), wall, bevel=.26, seg=3); s.box((0, H, 0), (w, 6.6, d)); cornice(m, H - .15, w, d, trim, .34, .4)
    for ry, L, off, front in sides(w, d):
        with m.push((0, 0, 0), ry=ry):
            with m.push((0, 0, off + .05)):
                n = 5 if front else 4
                for i in range(n):
                    x = -L / 2 + 1 + (L - 2) * (i + .5) / n
                    window(m, x, H + 1.0, 1.35, 1.9, trim, "arch", box=(MARI, CREAM, ROSE)[i % 3] if front else None); window(m, x, H + 4.3, 1.15, 1.45, trim, "round")
    cornice(m, H + 6.4, w, d, trim, .45, .42, teeth=GOLD)
    m.box((0, H + 6.8, 0), (w - .4, .7, d - .4), trim, bevel=.1)
    with m.push((0, 0, d / 2)):
        awning(m, 0, 4.15, w - .6, 1.7, IRIS, z=.12); sign(m, 0, 5.10, .32, "LOOM & LANE", 7.4, 1.35, INK, "#ffd98a", size=.98)
        for q in (-1, 1): pots(m, q * 2.55, 0.0, 1.1, TEAL, 1.1)
    # giant button-and-thread sign on the roof
    with m.push((0, H + 9.6, d / 2 - 2.2)):
        m.box((0, -2.2, 0), (.5, 1.2, .5), INK, bevel=.08); m.lathe((0, 0, 0), [(0, 0)] * 1 + [(1e-6, 0)], MARI, segs=4) if False else None
        with m.push((0, 0, -.3), rx=90): m.cyl((0, 0, 0), 1.7, .5, MARI, segs=32, bevel=.16, kind=GLOSS); m.lathe((0, .5, 0), [(1.35, 0), (1.35, .001)], shade(MARI, .88), segs=32, grad=0); [m.cyl((x, .46, y), .24, .08, INK, segs=14, grad=0) for x in (-.45, .45) for y in (-.45, .45)]
        m.tube([(-.45, .45, .28), (0, 0, .42), (.45, -.45, .28)], .11, RED, segs=8, grad=0); m.tube([(-.45, -.45, .28), (0, 0, .36), (.45, .45, .28)], .11, RED, segs=8, grad=0)
    return m, s


def mannequin(m, pos, top, bottom):
    with m.push(pos):
        m.cyl((0, 0, 0), .05, .9, GOLD, segs=8, kind=GLOSS, grad=0); m.lathe((0, .55, 0), [(.30, 0), (.22, .30), (.17, .50)], bottom, segs=16); m.lathe((0, 1.02, 0), [(.17, 0), (.15, .12), (.21, .34), (.20, .44), (.08, .52), (.06, .60)], top, segs=16, squash=.72)
        for q in (-1, 1): m.tube([(q * .17, 1.42, 0), (q * .27, 1.18, .02), (q * .25, .94, .08)], [.07, .06, .045], top, segs=8)
        m.ball((0, 1.76, 0), (.13, .17, .14), CREAM, segs=14, rings=9, kind=GLOSS)


def rail(m):
    for q in (-1, 1): m.cyl((q * 1.1, 0, 0), .035, 1.45, GOLD, segs=8, kind=GLOSS, grad=0); m.box((q * 1.1, 0, 0), (.08, .06, .55), GOLD, bevel=.02, seg=1, grad=0)
    m.tube([(-1.15, 1.45, 0), (1.15, 1.45, 0)], .03, GOLD, segs=8, kind=GLOSS, grad=0)
    for i in range(13):
        c = (CORAL, MARI, TEAL, ROSE, IRIS, MINT, SKY, CREAM)[(i * 3 + int(m.stack[-1][0][3])) % 8]; x = -.96 + i * .16
        m.box((x, .62 + (i % 3) * .05, 0), (.10, .78 - (i % 3) * .05, .44), c, bevel=.045, seg=1)


def residency():
    """Marigold Residency. A lobby at street level and the player's flat on the third floor, open to a balcony."""
    m, s0 = Model("residency"), None; s = Solids(); w, d, g, f, n = 18, 14, 4.4, 3.4, 5; wall, trim, acc = MARI, CREAM, "#d9480f"; H = g + f * n; t = .35
    yf = g + f * 1       # the flat's floor
    m.box((0, 0, 0), (w + .3, g, d + .3), "#ffb35c", bevel=.16); s.box((0, 0, 0), (w + .3, g, d + .3))
    m.box((0, g - .05, 0), (w, f * 1 - .15, d), wall, bevel=.10); s.box((0, g - .05, 0), (w, f - .1, d))
    top = yf + f; m.box((0, top + .1, 0), (w, H - top - .1, d), wall, bevel=.26, seg=3); s.box((0, top + .1, 0), (w, H - top, d))
    # flat shell: floor, ceiling, side and back walls
    m.box((0, yf - .2, 0), (w, .2, d), "#c98b57", bevel=0, grad=0); s.box((0, yf - .2, 0), (w, .2, d)); m.box((0, top, 0), (w, .15, d), "#fff6e6", bevel=0, grad=0)
    for q in (-1, 1): m.box((q * (w / 2 - t / 2), yf, 0), (t, f, d), wall, bevel=.03, seg=1, grad=.04); s.box((q * (w / 2 - t / 2), yf, 0), (t, f, d)); m.box((q * (w / 2 - t - .03), yf, 0), (.06, f, d - .7), "#cfeee6" if q < 0 else "#ffe0d0", bevel=0, grad=.04)
    m.box((0, yf, -d / 2 + t / 2), (w, f, t), wall, bevel=.03, seg=1, grad=.04); s.box((0, yf, -d / 2 + t / 2), (w, f, t)); m.box((0, yf, -d / 2 + t + .03), (w - .7, f, .06), "#fff1dc", bevel=0, grad=.04)
    for i in range(24): m.box((0, yf - .002, -d / 2 + .5 + i * .56), (w - .7, .014, .53), shade("#d99a62", rnd.uniform(.92, 1.08)), bevel=0, grad=0)
    # front wall with a wide opening to the balcony
    z = d / 2 - t / 2
    for q in (-1, 1): m.box((q * 6.6, yf, z), (4.8, f, t), wall, bevel=.03, seg=1, grad=.04); s.box((q * 6.6, yf, z), (4.8, f, t)); m.box((q * 4.1, yf, z), (.24, f - .3, .5), trim, bevel=.06, seg=1)
    m.box((0, yf + f - .5, z), (8.4, .5, t), wall, bevel=0); s.box((0, yf + f - .5, z), (8.4, .5, t))
    with m.push((0, yf, d / 2)):
        m.box((0, -.24, 1.4), (10, .24, 2.9), trim, bevel=.08); s.box((0, yf - .24, d / 2 + 1.4), (10, .24, 2.9)); s.box((0, yf, d / 2 + 2.8), (10, 1.05, .15)); [s.box((q * 4.95, yf, d / 2 + 1.4), (.15, 1.05, 2.9)) for q in (-1, 1)]
        m.box((0, .95, 2.78), (10, .11, .14), acc, bevel=.04, seg=1); [m.box((-4.9 + i * .326, 0, 2.78), (.07, .97, .07), acc, bevel=0, grad=0) for i in range(31)]
        for q in (-1, 1): m.box((q * 4.93, .95, 1.4), (.14, .11, 2.8), acc, bevel=.04, seg=1); [m.box((q * 4.93, 0, .2 + i * .33), (.07, .97, .07), acc, bevel=0, grad=0) for i in range(8)]; pots(m, q * 4.2, 0, 2.1, TEAL, 1.2); pots(m, q * 3.3, 0, 2.3, ROSE, .7)
        string_lights(m, (-4.9, 2.9, 2.7), (4.9, 2.9, 2.7), .5, 13, ("#ffcf7a", "#ff8fb0", "#8fe3ff")); m.box((2.0, 0, 1.4), (.9, .45, .9), WOOD, bevel=.08); m.cyl((2.0, .45, 1.4), .09, .14, CREAM, segs=10)
    # living room
    with m.push((0, yf, 0)):
        def solid(p, sz): s.box((p[0], yf + p[1], p[2]), sz)
        m.lathe((0, .012, 1.9), [(2.3, 0), (2.3, .02)], ROSE, segs=36, grad=0); m.lathe((0, .034, 1.9), [(1.9, 0), (1.9, .012)], CREAM, segs=36, grad=0); m.lathe((0, .047, 1.9), [(1.45, 0), (1.45, .012)], TEAL, segs=36, grad=0)
        m.box((-1.0, .12, -.5), (3.0, .42, 1.15), IRIS, bevel=.16, seg=3); m.box((-1.0, .4, -.95), (3.0, .75, .36), IRIS, bevel=.16, seg=3); solid((-1.0, 0, -.6), (3.0, 1.0, 1.0))
        for q in (-1, 1): m.box((-1.0 + q * 1.42, .3, -.5), (.34, .46, 1.15), shade(IRIS, 1.1), bevel=.14, seg=3); m.box((-1.0 + q * .75, .54, -.62), (.52, .50, .20), (MARI, ROSE)[q > 0], bevel=.09, seg=3)
        m.cyl((-.9, .02, 1.6), .62, .08, WOOD, segs=22); m.cyl((-.9, .06, 1.6), .08, .34, WOOD, segs=8); m.cyl((-.9, .38, 1.6), .72, .09, WOOD, segs=24); m.box((-1.05, .47, 1.5), (.34, .05, .26), RED, bevel=.02, seg=1); m.cyl((-.65, .47, 1.75), .07, .12, CREAM, segs=10); solid((-.9, 0, 1.6), (1.2, .5, 1.2))
        m.box((3.1, .02, 3.6), (.45, .55, 2.6), WOOD, bevel=.06); m.box((3.18, .75, 3.6), (.12, 1.15, 2.0), INK, bevel=.05); m.box((3.11, .82, 3.6), (.03, 1.0, 1.84), "#7fe7ff", bevel=0, kind=NEON, grad=0); solid((3.1, 0, 3.6), (.5, 1.9, 2.6))
        # low wall and arch to the bedroom (east)
        for zc, L in ((-4.6, 4.2), (1.0, 2.6)): m.box((4.4, 0, zc), (.22, f, L), "#ffe0d0", bevel=.03, seg=1, grad=.03); solid((4.4, 0, zc), (.22, f, L))
        m.box((4.4, 2.5, -1.4), (.22, f - 2.5, 2.4), "#ffe0d0", bevel=0)
        m.box((7.0, .02, -3.6), (2.3, .42, 3.4), WOOD, bevel=.08); m.box((7.0, .36, -3.55), (2.15, .30, 3.2), CREAM, bevel=.12, seg=3); m.box((7.0, .50, -2.9), (2.22, .22, 2.0), TEAL, bevel=.10, seg=3); m.box((7.0, .3, -5.4), (2.5, 1.25, .22), acc, bevel=.10, seg=3); solid((7.0, 0, -3.6), (2.3, .8, 3.6))
        for q in (-.55, .55): m.box((7.0 + q, .60, -4.7), (.85, .24, .55), "#ffffff", bevel=.11, seg=3)
        m.box((5.35, .02, -5.0), (.55, .55, .55), WOOD, bevel=.06); m.lathe((5.35, .57, -5.0), [(.05, 0), (.05, .25), (.24, .26), (.15, .52)], MARI, segs=16, kind=NEON, grad=0); solid((5.35, 0, -5.0), (.6, .7, .6))
        m.box((8.2, .02, 3.2), (.75, 2.4, 2.4), "#a8623a", bevel=.08); [m.box((7.80, .15, 3.2 + q * .6), (.05, 2.1, 1.1), shade("#a8623a", 1.18), bevel=.03, seg=1) for q in (-1, 1)]; [m.ball((7.76, 1.2, 3.2 + q * .12), .04, GOLD, segs=8, rings=5, kind=GLOSS, grad=0) for q in (-1, 1)]; solid((8.2, 0, 3.2), (.75, 2.4, 2.4))
        # kitchen (west, back)
        m.box((-6.2, .02, -5.9), (4.6, .95, .75), TEAL, bevel=.05); m.box((-6.2, .96, -5.88), (4.7, .09, .85), CREAM, bevel=.03, seg=1); solid((-6.2, 0, -5.9), (4.6, 1.1, .8)); m.box((-7.9, .02, -3.9), (.95, 2.1, .95), RED, bevel=.18, seg=4, kind=GLOSS); m.box((-7.40, 1.1, -4.2), (.05, .6, .06), CREAM, bevel=.02, seg=1, kind=GLOSS, grad=0); solid((-7.9, 0, -3.9), (.95, 2.1, .95))
        for i in range(4): m.box((-7.7 + i * 1.05, 1.95, -6.1), (.98, .85, .42), CREAM, bevel=.05); m.ball((-7.35 + i * 1.05, 2.08, -5.87), .035, GOLD, segs=6, rings=4, grad=0)
        m.cyl((-5.5, 1.05, -5.9), .19, .16, "#c9ced8", segs=16, kind=GLOSS); m.lathe((-6.6, 1.05, -5.9), [(.10, 0), (.17, .10), (.13, .24), (.05, .28)], CORAL, segs=12, kind=GLOSS); m.box((-5.0, .02, -2.2), (1.9, .78, 1.0), WOOD, bevel=.08); solid((-5.0, 0, -2.2), (1.9, .85, 1.0)); [m.cyl((-5.0 + q * .55, .02, -1.25), .22, .48, MARI, segs=14, bevel=.06) for q in (-1, 1)]
        for i in range(3): m.ball((-5.2 + i * .17, .88, -2.2), .10, (RED, GOLD, LEAFC)[i], segs=10, rings=7)
        # wall art, shelf, lift doors
        m.box((-1.0, 1.55, -d / 2 + .42), (2.2, 1.2, .08), INK, bevel=.03, seg=1); m.box((-1.0, 1.62, -d / 2 + .47), (2.04, 1.06, .02), "#ff9a5b", bevel=0, grad=.2); m.ball((-.6, 2.1, -d / 2 + .50), (.30, .30, .02), MARI, segs=18, rings=4, grad=0); m.box((-1.0, 1.62, -d / 2 + .495), (2.04, .32, .02), TEAL, bevel=0, grad=0)
        m.box((2.4, 0, -d / 2 + .42), (2.3, 2.7, .18), "#c9ced8", bevel=.05); [m.box((2.4 + q * .50, .05, -d / 2 + .52), (.94, 2.45, .05), "#aeb7c9", bevel=.02, seg=1, kind=GLOSS) for q in (-1, 1)]; m.box((3.8, 1.15, -d / 2 + .42), (.16, .28, .06), GOLD, bevel=.02, seg=1, kind=NEON, grad=0)
        for q in (-3, 1.4, 6.6): m.cyl((q, f - .75, 1.2 if q < 5 else -2.5), .015, .75, INK, segs=5, grad=0); m.lathe((q, f - 1.05, 1.2 if q < 5 else -2.5), [(.30, 0), (.34, .18), (.12, .34)], "#ffe2a0", segs=18, kind=NEON, grad=0)
    cornice(m, g - .15, w, d, trim, .34, .38); cornice(m, top - .05, w, d, trim, .22, .26)
    for ry, L, off, front in sides(w, d):
        with m.push((0, 0, 0), ry=ry):
            with m.push((0, 0, off)):
                k = 6 if front else 4
                for fl in range(n):
                    if fl == 1: continue
                    y = g + f * fl + .8
                    for i in range(k):
                        x = -L / 2 + 1 + (L - 2) * (i + .5) / k
                        if front and i in (1, 4) and fl != 0: balcony(m, x, y - .6, 2.6, trim, acc, cloth=[rnd.choice((ROSE, SKY, MINT)) for _ in range(3)] if fl == 3 else None)
                        else: window(m, x, y, 1.2, 1.6, trim, "arch" if fl == n - 1 else "round", box=(ROSE, CREAM, None)[i % 3] if front else None)
                with m.push((0, 0, .15)):
                    if front:
                        for i in (-1, 1): [window(m, i * (3.6 + j * 2.7), .9, 1.7, 2.3, trim, "arch", box=ROSE) for j in range(2)]
                        door(m, 0, 2.4, 3.1, acc, trim, glass=True); m.box((0, 3.55, 1.0), (5.2, .22, 2.2), acc, bevel=.08); [m.cyl((q * 2.3, 0, 1.8), .11, 3.6, trim, segs=10) for q in (-1, 1)]
                        m.text("MARIGOLD RESIDENCY", (0, 4.02, 2.0), .50, "#fff3c4", depth=.12, font=FONT, kind=NEON, grad=0)
                    else: [window(m, -L / 2 + 1 + (L - 2) * (i + .5) / k, 1.2, 1.2, 1.7, trim, "round", sill=False) for i in range(k)]
    cornice(m, H - .1, w, d, trim, .5, .45, teeth=acc); m.box((0, H + .3, 0), (w - .1, .9, d - .1), wall, bevel=.1); m.box((0, H + 1.12, 0), (w + .2, .16, d + .2), trim, bevel=.05, seg=1); y = H + 1.1
    for q in (-1, 1): chhatri(m, (q * (w / 2 - 2.2), y, d / 2 - 2.2), 2.8, 2.1, trim, acc)
    m.box((0, y, -1.5), (5, 2.7, 4), trim, bevel=.15); tank(m, 0, y + 2.7, -1.5, TEAL, 1.0); [pots(m, -3 + i * 1.5, y, 4.4, CORAL, 1.0) for i in range(5)]
    return m, s


def zenith():
    """Zenith House. A glass lobby you can walk into under a stepped tower."""
    m = Model("zenith"); s = Solids(); w, d, g = 20, 18, 6.4; skin, frame, acc = "#6fc3ea", "#f4f7fb", IRIS
    m.slab(rrect(w + 1.4, d + 1.4, 2.2, 5), .16, STONE, bevel=.03); s.box((0, 0, 0), (w, .16, d))
    for i in range(9):
        for j in range(8):
            if (i + j) % 2 == 0: m.box((-w / 2 + 1.5 + i * 2.12, .155, -d / 2 + 1.5 + j * 2.12), (2.08, .012, 2.08), "#f7ecdc", bevel=0, grad=0)
    # core, back wall and glass sides
    m.box((0, 0, -d / 2 + 1.6), (w - 1.2, g, 2.8), INK, bevel=.10); s.box((0, 0, -d / 2 + 1.6), (w - 1.2, g, 2.8)); m.box((0, .16, -d / 2 + 3.05), (w - 1.6, g - .3, .10), WOOD, bevel=0, grad=.06)
    for i in range(30): m.box((-9 + i * .62, .16, -d / 2 + 3.13), (.16, g - .3, .10), shade(WOOD, 1.15), bevel=0, grad=0)
    for q in (-1, 1):
        s.box((q * (w / 2 - .5), 0, .9), (.3, g, d - 3)); m.box((q * (w / 2 - .5), .16, .9), (.08, g - .2, d - 3.2), "#bfe6f7", bevel=0, kind=WINDOW, par=.99, grad=0)
        for i in range(5): m.box((q * (w / 2 - .5), .16, -5.2 + i * 3.1), (.24, g - .2, .24), frame, bevel=.05, seg=1, grad=0)
        s.box((q * 6.1, 0, d / 2 - .5), (7.6, g, .3)); m.box((q * 6.1, .16, d / 2 - .5), (7.2, g - .2, .08), "#bfe6f7", bevel=0, kind=WINDOW, par=.99, grad=0); [m.box((q * (2.4 + i * 2.45), .16, d / 2 - .5), (.24, g - .2, .24), frame, bevel=.05, seg=1, grad=0) for i in range(4)]
    m.box((0, 3.6, d / 2 - .5), (4.6, g - 3.6, .10), "#bfe6f7", bevel=0, kind=WINDOW, par=.99, grad=0)
    for q in (-1, 1):
        for z in (-1.5, 4.5): column(m, (q * 6.0, .16, z), .42, g - .2, frame, acc); s.cyl((q * 6.0, 0, z), .55, g)
    m.box((0, g - .15, 0), (w - .8, .15, d - .8), "#fff7ea", bevel=0, grad=0)
    # reception, sofas, lift, hanging sun
    m.box((0, .16, -3.2), (5.4, 1.15, 1.1), acc, bevel=.30, seg=4); m.box((0, 1.28, -3.2), (5.7, .12, 1.4), frame, bevel=.05); s.box((0, 0, -3.2), (5.6, 1.4, 1.3)); [m.box((q * 1.3, 1.4, -3.3), (.7, .46, .08), INK, bevel=.03, seg=1) for q in (-1, 1)]; m.text("ZENITH", (0, 4.2, -d / 2 + 3.32), 1.15, "#ffe08a", depth=.14, font=FONT, kind=NEON, grad=0)
    for q in (-1, 1):
        m.lathe((q * 5.8, .172, 1.6), [(2.0, 0), (2.0, .012)], (ROSE, TEAL)[q > 0], segs=32, grad=0); m.box((q * 7.0, .16, 1.6), (1.0, .46, 2.6), MARI, bevel=.18, seg=3); m.box((q * 7.45, .5, 1.6), (.32, .62, 2.6), MARI, bevel=.14, seg=3); s.box((q * 7.1, 0, 1.6), (1.1, .9, 2.6)); m.cyl((q * 5.4, .16, 1.6), .55, .40, frame, segs=22); pots(m, q * 8.6, .16, 6.6, frame, 1.8); pots(m, q * 3.4, .16, 7.3, acc, 1.2)
        m.box((q * 4.2, .16, -d / 2 + 3.15), (2.2, 2.9, .20), "#c9ced8", bevel=.05); [m.box((q * 4.2 + k * .5, .2, -d / 2 + 3.27), (.94, 2.6, .05), "#aeb7c9", bevel=.02, seg=1, kind=GLOSS) for k in (-1, 1)]
    for i, r in enumerate((1.7, 1.2, .7)): m.lathe((0, g - 1.5 - i * .5, 1.6), [(r - .10, 0), (r, .06), (r, .20), (r - .10, .26)], ("#ffe2a0", "#ffc37a", "#ffe2a0")[i], segs=32, kind=NEON, grad=0); m.cyl((0, g - 1.5 - i * .5, 1.6), .012, 1.4 + i * .5, INK, segs=4, grad=0)
    # tower above
    y = g; f = 3.3
    m.slab(rrect(w + 1.0, 3.2, .8, 4, 0, d / 2 + 1.0), .34, acc, y=4.6, bevel=.10); m.text("ZENITH HOUSE", (0, 5.6, d / 2 + 2.3), 1.05, "#ffffff", depth=.22, font=FONT, kind=NEON, grad=0); [m.cyl((q * 8.6, 0, d / 2 + 2.0), .20, 4.7, frame, segs=12) for q in (-1, 1)]
    for ti, (tw, td, n) in enumerate(((w, d, 6), (w - 4, d - 4, 6), (w - 8.5, d - 7, 5))):
        s.box((0, y, 0), (tw, f * n, td)); pts = rrect(tw, td, 2.2, 5)
        for fl in range(n):
            yy = y + f * fl; m.slab(rrect(tw + .4, td + .4, 2.3, 5), .62, acc if fl == 0 else frame, y=yy, bevel=.10, grad=.03)
            for i in range(len(pts)):
                a, b = Vector((*pts[i], 0)), Vector((*pts[(i + 1) % len(pts)], 0)); L = (b - a).length; k = max(1, round(L / 1.9))
                for j in range(k):
                    p, q = a.lerp(b, j / k), a.lerp(b, (j + 1) / k); m.add([(p.x, yy + .6, p.y), (q.x, yy + .6, q.y), (q.x, yy + f, q.y), (p.x, yy + f, p.y)], [[3, 2, 1, 0]], skin, kind=WINDOW, par=seed(), grad=0)
                    if L > 1.5: m.box((p.x, yy + .55, p.y), (.13, f - .5, .13), frame, bevel=0, grad=0)
        y += f * n; m.slab(rrect(tw + .6, td + .6, 2.4, 5), .8, frame, y=y, bevel=.15); y += .8
        for i in range(14):
            a = math.tau * i / 14; x, z = math.sin(a) * tw * .45, math.cos(a) * td * .45
            if ti < 2: m.blob((x, y + .4, z), (1.0, .85, 1.0), shade(LEAFC, rnd.uniform(.85, 1.12)), seed=i, sub=2, kind=LEAF, par=.4)
    m.lathe((0, y, 0), [(4.2, 0), (4.2, 2.4), (4.5, 2.6), (4.5, 3.0)], frame, segs=28); dome(m, (0, y + 3.0, 0), 4.0, GOLD, segs=30, ribs=16)
    return m, s


def zenith_office():
    """Level 12 of Zenith House. Sits inside the second tier of the tower: the tower's glass faces outwards, so from in here you see the whole city."""
    m = Model("zenith_office"); s = Solids(); X, Z, H = 7.6, 6.6, 2.66; frame, acc = "#f4f7fb", IRIS
    m.box((0, 0, 0), (2 * X, .05, 2 * Z), "#c98d5b", bevel=0, grad=0); s.box((0, -.3, 0), (2 * X, .35, 2 * Z)); s.box((0, H, 0), (2 * X, .2, 2 * Z))
    for i in range(19): m.box((-X + .4 + i * .8, .05, 0), (.03, .004, 2 * Z), "#a56f42", bevel=0, grad=0)
    m.box((0, H - .04, 0), (2 * X, .04, 2 * Z), "#fff7ea", bevel=0, grad=0)
    for q in (-1, 1): s.box((q * X, 0, 0), (.2, H, 2 * Z)); s.box((0, 0, q * Z), (2 * X, H, .2)); m.box((q * (X - .12), .05, 0), (.34, .42, 2 * Z), frame, bevel=.05, seg=1)
    m.box((0, .05, Z - .12), (2 * X, .42, .34), frame, bevel=.05, seg=1)
    # core with two lifts, a mural of the sunwheel and shelves
    m.box((0, .05, -Z + .5), (2 * X, H - .09, 1.0), acc, bevel=.05, seg=1, grad=.05); s.box((0, 0, -Z + .5), (2 * X, H, 1.0)); f = -Z + 1.0
    for q in (-1, 1):
        m.box((q * 1.25, .05, f), (1.5, 2.25, .14), "#c9ced8", bevel=.04, seg=1); [m.box((q * 1.25 + k * .34, .07, f + .08), (.64, 2.1, .04), "#aeb7c9", bevel=.015, seg=1, kind=GLOSS) for k in (-1, 1)]
    m.box((0, 1.05, f + .02), (.16, .30, .04), INK, bevel=.02, seg=1); m.ball((0, 1.24, f + .05), (.03, .03, .012), "#8ff0e0", segs=8, rings=5, kind=NEON, grad=0); m.text("12", (0, 1.95, f + .06), .52, "#ffe08a", depth=.05, font=FONT, kind=NEON, grad=0)
    with m.push((4.75, 1.40, f + .03), rx=90):
        m.cyl((0, 0, 0), .92, .05, MARI, segs=32, bevel=.02); m.cyl((0, .05, 0), .42, .04, CREAM, segs=24, bevel=.01)
        for i in range(12):
            a = math.tau * i / 12; m.box((math.sin(a) * .68, .04, math.cos(a) * .68), (.10, .04, .30), RED, bevel=.02, seg=1, ry=math.degrees(a)) if False else m.ball((math.sin(a) * .68, .06, math.cos(a) * .68), (.075, .03, .075), RED, segs=10, rings=5, grad=0)
    for r in range(4):
        m.box((-4.9, .55 + r * .52, f + .20), (3.2, .05, .36), WOOD, bevel=.015, seg=1); x = -6.4
        while x < -3.5:
            w = rnd.uniform(.05, .11); h = rnd.uniform(.26, .40)
            if rnd.random() < .82: m.box((x + w / 2, .60 + r * .52, f + .20), (w * .92, h, .24), rnd.choice((RED, MARI, TEAL, ROSE, CREAM, SKY, INK)), bevel=.008, seg=1, grad=0)
            x += w
    for q in (-1, 1): m.box((-4.9 + q * 1.62, .05, f + .20), (.06, 2.2, .38), WOOD, bevel=.015, seg=1)
    s.box((-4.9, 0, f + .2), (3.4, 2.2, .4))

    def desk(x, z, ry, c, busy=True):
        with m.push((x, .05, z), ry=ry):
            m.box((0, .70, 0), (1.7, .06, .80), CREAM, bevel=.025, seg=2); [m.box((q * .74, 0, 0), (.06, .70, .66), WOOD, bevel=.02, seg=1) for q in (-1, 1)]; m.box((0, .30, -.34), (1.42, .40, .03), c, bevel=.01, seg=1)
            m.box((0, .98, -.20), (.66, .40, .035), INK, bevel=.015, seg=1); m.box((0, 1.005, -.18), (.60, .34, .01), "#9ff0e6" if busy else "#ffd98a", bevel=0, kind=NEON, grad=0); m.box((0, .76, -.20), (.05, .24, .04), INK, bevel=0, grad=0); m.box((0, .76, -.19), (.24, .015, .16), INK, bevel=0, grad=0)
            m.box((0, .765, .12), (.46, .018, .15), "#d9dcea", bevel=.006, seg=1, grad=0); m.cyl((.55, .76, .10), .045, .10, c, segs=12, bevel=.01); m.box((-.55, .762, .06), (.24, .03, .32), "#ffffff", bevel=.004, seg=1, grad=0); m.box((-.54, .79, .05), (.22, .02, .30), c, bevel=.004, seg=1, grad=0)
            chair(0, .62, 180, c)
        s.box((x, 0, z), (1.8, 1.0, .9) if ry % 180 == 0 else (.9, 1.0, 1.8))

    def chair(x, z, ry, c):
        with m.push((x, 0, z), ry=ry):
            m.box((0, .44, 0), (.50, .09, .48), c, bevel=.04, seg=2); m.box((0, .58, -.24), (.46, .46, .07), c, bevel=.035, seg=2); m.cyl((0, .10, 0), .03, .34, INK, segs=8, grad=0)
            for i in range(5): a = math.tau * i / 5; m.tube([(0, .10, 0), (math.sin(a) * .26, .04, math.cos(a) * .26)], .018, INK, segs=5, grad=0)
    # six desks in two rows facing the west and east glass, and yours by the south window
    for q, c in ((-1, TEAL), (1, ROSE)):
        for i in range(3): desk(q * 5.6, -3.1 + i * 2.6, -q * 90, (c, MARI, SKY)[i], i != 1)
    desk(0, 4.7, 180, RED); m.box((0, .86, 4.92), (.60, .10, .03), GOLD, bevel=.01, seg=1)
    # the table where nothing gets decided
    m.lathe((0, .055, .3), [(1.9, 0), (1.9, .010)], IRIS, segs=36, grad=0); m.lathe((0, .065, .3), [(1.6, 0), (1.6, .008)], ROSE, segs=36, grad=0); m.lathe((0, .073, .3), [(1.2, 0), (1.2, .008)], MARI, segs=36, grad=0)
    m.cyl((0, .70, .3), .80, .06, CREAM, segs=30, bevel=.025); m.cyl((0, .05, .3), .10, .66, WOOD, segs=12); s.cyl((0, 0, .3), .85, .8)
    for i in range(4): a = math.tau * (i + .5) / 4; chair(math.sin(a) * 1.15, .3 + math.cos(a) * 1.15, math.degrees(a) + 180, (TEAL, MARI, TEAL, MARI)[i])
    m.box((.15, .77, .15), (.34, .18, .20), CORAL, bevel=.03, seg=1); [m.box((-.28 + k * .13, .77, .45), (.09, .12 + .07 * k, .09), (TEAL, MARI, ROSE)[k], bevel=.012, seg=1) for k in range(3)]   # a model of the next block
    # tea corner, water, plants, lamps
    m.box((6.6, .05, 5.5), (1.5, .95, .7), WOOD, bevel=.04); s.box((6.6, 0, 5.5), (1.5, 1.1, .7)); m.box((6.6, 1.0, 5.5), (1.6, .05, .8), CREAM, bevel=.02, seg=1); m.ball((6.3, 1.17, 5.5), (.15, .13, .15), RED, segs=14, rings=8, kind=GLOSS); m.tube([(6.42, 1.18, 5.5), (6.56, 1.26, 5.5)], .02, RED, segs=6, grad=0); [m.cyl((6.75 + k * .13, 1.05, 5.45), .04, .08, (TEAL, MARI, ROSE)[k], segs=10, bevel=.008) for k in range(3)]
    for x, z in ((-6.8, 5.7), (-2.5, 5.8), (2.5, 5.8), (6.9, -4.9), (-2.35, -5.1), (2.35, -5.1)): pots(m, x, .05, z, (TEAL, CORAL, MARI)[int(abs(x)) % 3], .62); s.cyl((x, 0, z), .3, .9)
    for x, z in ((-5.6, -.5), (5.6, -.5), (0, .3), (0, 4.4)): m.cyl((x, H - .5, z), .012, .46, INK, segs=5, grad=0); m.lathe((x, H - .72, z), [(.34, 0), (.31, .08), (.12, .24), (0, .27)], GOLD, segs=20, kind=GLOSS); m.ball((x, H - .70, z), .13, "#ffe2a0", segs=12, rings=6, kind=NEON, grad=0)
    return m, s


# ---- landmark -------------------------------------------------------------------------
def sun_gate():
    """The gate at the end of the avenue. The road passes through the middle arch."""
    m = Model("sun_gate"); s = Solids(); wall, trim, roof, deep = "#ffc48a", CREAM, "#e2543c", "#c9704a"; d = 13
    def arch_wall(x, w, h, aw, ah, z0, z1, color):
        """A wall with one pointed opening, as a solid ring of quads."""
        o = arch(aw, ah, .32, 14); n = len(o) - 2; top = o[2:]
        for z, flip in ((z1, False), (z0, True)):
            pts = [(x + w / 2, 0, z)] + [(x + p[0], p[1], z) for p in [o[1]] + top + [o[0]]] + [(x - w / 2, 0, z), (x - w / 2, h, z), (x + w / 2, h, z)]
            # split into strips so it triangulates cleanly
            L = [o[1]] + top + [o[0]]
            for i in range(len(L) - 1):
                a, b = L[i], L[i + 1]; ax = x + (w / 2 if i == 0 else a[0]); 
                m.add([(x + a[0], a[1], z), (x + a[0], h, z), (x + b[0], h, z), (x + b[0], b[1], z)], [[0, 1, 2, 3]], color, grad=.05, flip=flip)
            for q in (-1, 1): m.add([(x + q * aw / 2, 0, z), (x + q * w / 2, 0, z), (x + q * w / 2, h, z), (x + q * aw / 2, h, z)], [[0, 1, 2, 3]], color, grad=.08, flip=flip != (q < 0))
        L = [o[1]] + top + [o[0]]
        for i in range(len(L) - 1):
            a, b = L[i], L[i + 1]; m.add([(x + a[0], a[1], z0), (x + a[0], a[1], z1), (x + b[0], b[1], z1), (x + b[0], b[1], z0)], [[0, 1, 2, 3]], shade(color, .86), grad=0, flip=False)
        m.tube([(x + p[0], p[1], z1 + .05) for p in L], .42, trim, segs=8, grad=0); m.tube([(x + p[0], p[1], z0 - .05) for p in L], .42, trim, segs=8, grad=0)
    arch_wall(0, 17, 25, 12.6, 19, -d / 2, d / 2, wall)
    for q in (-1, 1):
        arch_wall(q * 14, 11, 16, 5.4, 9.5, -d / 2 + 1, d / 2 - 1, wall)
        s.box((q * 7.4, 0, 0), (2.2, 25, d)); s.box((q * 10.0, 0, 0), (3.0, 16, d - 2)); s.box((q * 18.1, 0, 0), (2.8, 16, d - 2)); s.box((q * 23.2, 0, 0), (8, 30, 8))
        # flanking towers
        for i, (r, y0, h) in enumerate(((4.4, 0, 13), (3.9, 13, 9), (3.3, 22, 7))):
            m.lathe((q * 23.2, y0, 0), [(r + .5, 0), (r + .5, .8), (r, 1.2), (r, h - 1.2), (r + .5, h - .5), (r + .7, h - .3), (r + .7, h)], wall if i % 2 == 0 else shade(wall, 1.12), segs=8)
            for k in range(8):
                with m.push((q * 23.2, y0, 0), ry=45 * k + 22.5):
                    zz = r * .925; m.prism(arch(1.9, h * .55, .35, 7), .22, trim, pos=(0, 2.0, zz), bevel=.06); m.prism(arch(1.35, h * .55 - .6, .35, 7), .08, GLASS, pos=(0, 2.2, zz + .17), kind=WINDOW, par=seed(), grad=0)
                    if i == 1: jharokha(m, 0, 1.6, wall, trim, roof, 1.9) if k % 2 == 0 else None
        dome(m, (q * 23.2, 29.2, 0), 3.5, roof, segs=24, ribs=12)
        m.box((q * 14, 15.8, 0), (12, .9, d - 1), trim, bevel=.2)
        for k in range(3): chhatri(m, (q * (10.6 + k * 3.3), 16.6, d / 2 - 2.4), 2.3, 2.0, trim, (TEAL, roof, TEAL)[k])
        for z in (-1, 1):
            for k in range(3): m.lathe((q * (9.9 + k * 4.1), 0, z * (d / 2 - .8)), [(.62, 0), (.62, .5), (.42, .9), (.36, 14.6), (.62, 15.2), (.62, 15.8)], trim, segs=10)
        # elephants stand guard
        with m.push((q * 9.2, 0, d / 2 + 2.6), ry=0, s=1.25): elephant(m, deep)
        s.box((q * 9.2, 0, d / 2 + 2.6), (2.6, 4.2, 3.6))
    m.box((0, 24.8, 0), (19, 1.2, d + 1.2), trim, bevel=.25)
    for i in range(13): m.prism(arch(1.25, 1.7, .5, 6), .5, trim, pos=(-8.4 + i * 1.4, 26, d / 2 - .4), bevel=.10); m.prism(arch(1.25, 1.7, .5, 6), .5, trim, pos=(-8.4 + i * 1.4, 26, -d / 2 - .1), bevel=.10)
    m.lathe((0, 26, 0), [(5.4, 0), (5.4, 3.6), (5.9, 4.0), (5.9, 4.6)], wall, segs=28)
    for k in range(14):
        with m.push((0, 26.4, 0), ry=360 / 14 * k): m.prism(arch(1.5, 2.8, .3, 6), .12, GLASS, pos=(0, 0, 5.36), kind=WINDOW, par=seed(), grad=0)
    dome(m, (0, 30.4, 0), 5.3, GOLD, segs=36, ribs=20)
    for z, ry in ((d / 2 + .1, 0), (-d / 2 - .1, 180)):       # sun over the arch
        with m.push((0, 21.6, z), ry=ry):
            m.ball((0, 0, .1), (1.35, 1.35, .35), GOLD, segs=26, rings=10, kind=LAMP, grad=0)
            for i in range(16):
                a = math.tau * i / 16; L = 2.5 if i % 2 == 0 else 2.05; c, q = math.cos(a), math.sin(a); P = [(-.20, 1.5), (.20, 1.5), (.06, L), (-.06, L)]
                m.prism([(x * c - y * q, x * q + y * c) for x, y in P], .18, GOLD, kind=GLOSS, grad=0)
            for sx in (-1, 1): m.ball((sx * 4.3, .1, .05), (.8, .8, .18), TEAL, segs=20, rings=8); m.ball((sx * 4.3, .1, .16), (.4, .4, .14), MARI, segs=14, rings=6)
    for q in (-1, 1): string_lights(m, (q * 6.0, 14.5, d / 2 + .3), (0, 18.4, d / 2 + .3), 1.0, 9, ("#ffcf7a", "#ff8fb0"), .16)
    return m, s


def elephant(m, c):
    m.box((0, 0, 0), (2.3, .5, 3.0), CREAM, bevel=.12); lt = shade(c, 1.25)
    m.ball((0, 2.0, -.2), (.82, .85, 1.15), c, segs=18, rings=12); [m.cyl((x, .5, z), .27, 1.3, c, segs=12) for x in (-.42, .42) for z in (-.85, .55)]
    m.ball((0, 2.55, 1.0), (.55, .60, .55), c, segs=16, rings=10); m.tube([(0, 2.5, 1.45), (0, 1.9, 1.75), (0, 1.25, 1.72), (0, .95, 1.95), (0, 1.12, 2.15)], [.26, .21, .16, .13, .10], c, segs=10)
    for q in (-1, 1): m.ball((q * .68, 2.55, .85), (.14, .58, .48), lt, segs=14, rings=8); m.tube([(q * .26, 2.2, 1.45), (q * .32, 1.95, 1.8), (q * .30, 2.02, 2.05)], [.09, .07, .02], CREAM, segs=8); m.ball((q * .30, 2.72, 1.44), .06, INK, segs=8, rings=5, grad=0)
    m.box((0, 2.72, -.25), (1.15, .16, 1.3), RED, bevel=.06); m.box((0, 2.2, -.25), (1.72, .66, 1.05), RED, bevel=.10); m.box((0, 2.14, -.25), (1.76, .12, 1.15), GOLD, bevel=.04, seg=1); m.ball((0, 3.06, 1.05), (.22, .14, .24), GOLD, segs=12, rings=6, kind=GLOSS)


def spire():
    m = Model("spire"); s = Solids(); y = 0; s.cyl((0, 0, 0), 13, 30, 12)
    tiers = [(12.0, 14, "#ffc48a"), (9.6, 13, "#ff9e7a"), (7.4, 12, "#f27d86"), (5.5, 11, "#c56bb0"), (3.9, 10, "#8a68c9")]
    for i, (r, h, c) in enumerate(tiers):
        n = 12
        m.lathe((0, y, 0), [(r + 1.2, 0), (r + 1.2, .9), (r + .3, 1.4), (r, 1.8), (r * .93, h - 2), (r * .95, h - 1.2), (r + .5, h - .7), (r + .8, h - .3), (r + .8, h)], c, segs=n)
        for k in range(n):
            with m.push((0, y, 0), ry=360 / n * k + 180 / n):
                z = r * .955; w = r * .30; hh = h * .58; m.prism(arch(w + .7, hh + .5, .4, 8), .3, CREAM, pos=(0, 2.1, z), bevel=.08); m.prism(arch(w, hh, .4, 8), .10, GLASS, pos=(0, 2.4, z + .24), kind=WINDOW, par=seed(), grad=0)
                m.prism(arch(w * .9, 1.6, .5, 6), .35, CREAM, pos=(0, h - .1, r + .25), bevel=.08)
            with m.push((0, y, 0), ry=360 / n * k):
                if i < 4 and k % 2 == 0:
                    with m.push((0, h, r - .2)): m.cyl((0, 0, 0), .5, 1.6, CREAM, segs=10); dome(m, (0, 1.7, 0), .8, TEAL, segs=12)
        m.lathe((0, y + h * .80, 0), [(r * .955, 0), (r * 1.0, .2), (r * 1.0, .6), (r * .95, .8)], "#ffe08a", segs=n, kind=LAMP, grad=0); y += h
    m.lathe((0, y, 0), [(3.6, 0), (3.6, 1.6), (4.1, 2.0), (4.1, 2.6)], CREAM, segs=20); dome(m, (0, y + 2.6, 0), 3.5, GOLD, segs=30, ribs=14, finial=None); y += 6.6
    m.lathe((0, y, 0), [(.9, 0), (.5, 1), (.5, 2.5), (1.2, 3.2), (.4, 4.2), (.7, 5.0), (.28, 6.0), (.16, 15), (0, 16)], GOLD, segs=12, kind=GLOSS)
    return m, s


ALL = [
    lambda: flats("flats_coral", CORAL, CREAM, "#c8452f", 5), lambda: flats("flats_teal", TEAL, CREAM, "#1f6f8b", 4, shops=(("CHAI", RED, INK), ("KITES", IRIS, "#b3203d"))),
    lambda: flats("flats_iris", "#8f7fe8", CREAM, "#4a3aa8", 6), lambda: flats("flats_mint", MINT, CREAM, "#2f8f6b", 5, shops=(("BOOKS", TEAL, "#7a2e52"), ("FRUIT", LEAFC, "#c8452f"))),
    lambda: haveli("haveli_rose", "#ff9aa8", CREAM, "#c2255c"), lambda: haveli("haveli_sand", "#ffd9a0", "#fffaf0", TEAL, 4), lambda: haveli("haveli_blue", "#7cb8f2", CREAM, "#ff7a3d"),
    lambda: shoprow("shops_market", (MARI, ROSE, TEAL), CREAM, (("BAKERY", ROSE, "#7a2e52"), ("MUSIC", IRIS, INK), ("SPICES", RED, "#b34700"))),
    lambda: shoprow("shops_corner", (SKY, CORAL, MINT), CREAM, (("CYCLES", TEAL, "#1f4f8b"), ("TOYS", MARI, "#c2255c"), ("TAILOR", LEAFC, "#2f5d3a"))),
    lambda: shoprow("shops_old", ("#ffb35c", "#b59cf0", "#ff8fa3"), CREAM, (("ARCADE", IRIS, "#3a1f8a"), ("SWEETS", ROSE, "#a61e4d"), ("LAMPS", MARI, INK))),
    lambda: tower("tower_glass", "#6fc3ea", "#f4f7fb", TEAL, ((17, 15, 5), (14, 12, 6), (10, 9, 5)), "ring"), lambda: tower("tower_sunset", "#ffb48a", "#fff4e6", ROSE, ((16, 16, 7), (12, 12, 7)), "dome"),
    lambda: tower("tower_violet", "#a9a0f5", "#f3f0ff", GOLD, ((15, 15, 9), (11, 11, 9), (7, 7, 5)), "ring", 2.6), lambda: tower("tower_leaf", "#8fdcc8", "#f6fff9", "#2f8f6b", ((18, 14, 4), (14, 14, 4), (14, 10, 4), (10, 8, 3))),
    cinema, fuel_station, loom_and_lane, residency, zenith, zenith_office, sun_gate, spire,
]


def build(out):
    rnd.seed(1)
    for fn in ALL:
        m, s = fn(); finish(m, out, s, dist=2.6, rays=18, strength=1.05)
    build_far(out)


def build_far(out):
    """The light versions, `<name>_far`. City draws them from a distance and lets them cast the shadows."""
    rnd.seed(1)  # the same windows light up as in the full versions
    for fn in ALL:
        with far_away(): m, _ = fn()
        m.name += "_far"; finish(m, out, None, dist=2.6, rays=12, strength=1.05)
