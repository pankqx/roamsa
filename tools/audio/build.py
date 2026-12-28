"""Every sound in ROAMSA, made from arithmetic.   python tools/audio/build.py
Needs numpy and ffmpeg. Original compositions. (c) 2026 K S Pankaj, see LICENSE."""
import pathlib, subprocess, sys
import numpy as np

SR = 44100
OUT = pathlib.Path(__file__).resolve().parents[2] / "game/assets/audio"; OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(7)


def T(s): return np.arange(int(s * SR)) / SR
def noise(s): return rng.uniform(-1, 1, int(s * SR)).astype("f4")
def hz(m): return 440.0 * 2 ** ((m - 69) / 12)


def band(x, lo=0, hi=SR / 2, soft=.25):
    """Filter in the frequency domain. Wraps around, so loops stay seamless."""
    f = np.fft.rfftfreq(len(x), 1 / SR); g = np.ones_like(f)
    if lo: g *= 1 / (1 + (lo / np.maximum(f, 1e-3)) ** (2 / soft))
    if hi < SR / 2: g *= 1 / (1 + (f / hi) ** (2 / soft))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def env(n, a=.005, d=.2, curve=5.0):
    t = np.arange(n) / SR; return np.minimum(1, t / a) * np.exp(-np.maximum(0, t - a) * curve / d)


def save(name, x, peak=.8, q=4):
    x = np.asarray(x, "f4"); x = x if x.ndim == 2 else np.stack([x, x], 1); x = x / max(1e-6, np.abs(x).max()) * peak
    p = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", str(q), str(OUT / (name + ".ogg"))], input=x.tobytes())
    if p.returncode: sys.exit("ffmpeg failed on " + name)


# ---- instruments --------------------------------------------------------------
def pluck(m, s, bright=.5):
    t = T(s); f = hz(m); return sum(np.sin(2 * np.pi * f * k * t * (1 + .0004 * k * k)) * bright ** (k - 1) / k * np.exp(-t * (2.2 + 1.5 * k)) for k in range(1, 8)) * np.minimum(1, t / .003)


def mallet(m, s): t = T(s); f = hz(m); return (np.sin(2 * np.pi * f * t) * np.exp(-t * 4) + .35 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t * 14)) * np.minimum(1, t / .002)


def pad(notes, s, bright=900, sweep=0):
    t = T(s); L = np.zeros(len(t)); Rr = np.zeros(len(t))
    for m in notes:
        for d, w in ((-.07, 0), (.0, .5), (.08, 1)):
            f = hz(m + d); p = rng.uniform(0, 6.28); w_ = sum(np.sin(2 * np.pi * f * k * t + p * k) / k for k in range(1, 9)); L += w_ * (1 - w * .7); Rr += w_ * (.3 + w * .7)
    e = np.minimum(1, t / (s * .18)) * np.minimum(1, (s - t) / (s * .18)); return np.stack([band(L, 80, bright), band(Rr, 80, bright)], 1) * e[:, None]


def saw(m, s, cut=1800, a=.01, d=1.0):
    t = T(s); f = hz(m); x = sum(np.sin(2 * np.pi * f * (1 + dt) * k * t) / k for k in range(1, 14) for dt in (-.003, .003) if f * k < 9000); return band(x, 60, cut) * env(len(t), a, d, 3)


def brass(m, s): t = T(s); f = hz(m) * (1 + .006 * np.sin(2 * np.pi * 5.5 * t) * np.minimum(1, t / .25)); ph = 2 * np.pi * np.cumsum(f) / SR; b = np.minimum(1, t / .05); return sum(np.sin(ph * k) / k ** (1.7 - .7 * b) for k in range(1, 10)) * np.minimum(1, t / .02) * np.minimum(1, (s - t) / .05)


def bass(m, s, d=.6): t = T(s); f = hz(m); return (np.sin(2 * np.pi * f * t) + .35 * np.sin(4 * np.pi * f * t) + .12 * np.sin(6 * np.pi * f * t)) * env(len(t), .006, d, 3) * np.minimum(1, (s - t) / .02)


def kick(p=1): t = T(.32); return np.sin(2 * np.pi * (48 * t + 26 * (1 - np.exp(-t * 38)) / 9)) * np.exp(-t * 11) * p
def snare(p=1): t = T(.22); return (band(noise(.22), 900, 8000) * np.exp(-t * 20) * 1.4 + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 26) * .5) * p
def hat(p=1, d=.05): t = T(d * 3); return band(noise(d * 3), 6500, 15000) * np.exp(-t / d * 2.4) * p
def dhol_lo(p=1): t = T(.38); return (np.sin(2 * np.pi * (72 * t + 18 * (1 - np.exp(-t * 22)) / 9)) * np.exp(-t * 9) + .2 * band(noise(.38), 200, 900) * np.exp(-t * 40)) * p
def dhol_hi(p=1): t = T(.12); return (np.sin(2 * np.pi * 420 * t) * np.exp(-t * 40) + band(noise(.12), 1500, 6000) * np.exp(-t * 55)) * p
def tabla(m, p=1): t = T(.5); f = hz(m); return (np.sin(2 * np.pi * f * t) + .5 * np.sin(2 * np.pi * f * 2.01 * t) + .3 * np.sin(2 * np.pi * f * 3.02 * t)) * np.exp(-t * 9) * np.minimum(1, t / .002) * p


class Song:
    """A loop. Notes past the end wrap to the start, so there is no gap."""
    def __init__(s, bpm, beats): s.b = 60 / bpm; s.n = int(beats * s.b * SR); s.x = np.zeros((s.n, 2)); s.beats = beats
    def add(s, beat, snd, vol=1.0, pan=0.0):
        snd = snd if snd.ndim == 2 else np.stack([snd * min(1, 1 - pan), snd * min(1, 1 + pan)], 1); i = (int(beat * s.b * SR) + np.arange(len(snd))) % s.n; np.add.at(s.x, i, snd * vol)
    def echo(s, beats=.75, k=.3, n=3):
        y = s.x.copy()
        for i in range(1, n + 1): y += np.roll(s.x, int(beats * i * s.b * SR), 0)[:, ::-1 if i % 2 else 1] * k ** i
        s.x = y
    def room(s, k=.22, size=1.6):
        t = T(size); ir = np.stack([noise(size), noise(size)], 1) * np.exp(-t * 4.2 / size)[:, None]; ir /= np.sqrt((ir ** 2).sum(0)); pad_ = np.zeros((s.n, 2)); m = min(s.n, len(ir)); pad_[:m] = ir[:m]
        s.x = s.x + np.fft.irfft(np.fft.rfft(s.x, axis=0) * np.fft.rfft(pad_, axis=0), s.n, 0) * k


def chord(root, kind="maj7"): return [root + i for i in {"maj7": (0, 4, 7, 11), "min7": (0, 3, 7, 10), "add9": (0, 4, 7, 14), "sus": (0, 5, 7, 12), "dom": (0, 4, 7, 10)}[kind]]


# ---- music ------------------------------------------------------------------------
def music():
    # Menu and opening: wide, hopeful, unhurried
    s = Song(76, 64); prog = [(50, "add9"), (57, "add9"), (47, "min7"), (55, "maj7")] * 2
    for i, (r, k) in enumerate(prog):
        c = chord(r, k); s.add(i * 8, pad([n + 12 for n in c] + [c[0]], 8.4 * s.b, 700 + 300 * (i > 3)), .05); s.add(i * 8, bass(r - 12, 7.5 * s.b, 4), .30); [s.add(i * 8 + j * .5, pluck([c[0], c[2], c[1] + 12, c[3], c[2] + 12, c[3], c[1] + 12, c[2]][j % 8] + 12, 1.6, .45), .13 + .03 * (j % 4 == 0), -.35 + .1 * (j % 8)) for j in range(16)]
    for b, n, d in [(0, 78, 2), (3, 76, 1), (4, 74, 3), (8, 73, 2), (11, 74, 1), (12, 76, 3.5), (16, 78, 1.5), (18, 81, 1.5), (20, 78, 3), (24, 76, 2), (27, 74, 1), (28, 71, 3.5)]:
        for o in (0, 32): s.add(b + o, mallet(n, d * s.b + 1.2), .24, .15); s.add(b + o, brass(n - 12, d * s.b), .035 if o == 0 else .075, -.15)
    [s.add(32 + b, kick(), .4) for b in range(0, 32, 4)]; [s.add(b + .5, tabla(62 if b % 2 else 57), .10, .3) for b in range(32, 64)]; s.echo(.75, .32); s.room(.35, 2.6); save("music_menu", s.x, .75)

    # Day: light, sunny, walking pace
    s = Song(92, 64); prog = [(48, "maj7"), (45, "min7"), (53, "maj7"), (55, "dom")] * 4
    for i, (r, k) in enumerate(prog):
        c = chord(r + 12, k); [s.add(i * 4 + b, pluck(n, 1.2, .5), .10, -.3 + .2 * j) for b in (0, 1.5, 2.5) for j, n in enumerate(c)]; [s.add(i * 4 + b, bass(r - 12 + o, .8 * s.b, .5), .34) for b, o in ((0, 0), (1.5, 7), (2.5, 12), (3.5, 7))]
        [s.add(i * 4 + b, kick(), .42) for b in (0, 2.5)]; [s.add(i * 4 + b, snare(.5), .22) for b in (1, 3)]; [s.add(i * 4 + b * .5, hat(1, .03), .07 if b % 2 else .04, .3) for b in range(8)]; s.add(i * 4, pad(c, 4.2 * s.b, 600), .018)
    for b, n in [(0, 76), (.5, 79), (1.5, 76), (3, 74), (4, 72), (5.5, 74), (6.5, 76), (8, 77), (8.5, 81), (9.5, 77), (11, 76), (12, 74), (13.5, 71), (14.5, 74)]:
        for o in (16, 48): s.add(b + o, mallet(n, 1.6), .24, .2)
        if b < 8: s.add(b + 32, mallet(n + 12, 1.2), .10, -.4)
    s.echo(.75, .25); s.room(.2); save("music_day", s.x, .7)

    # Night: slow, warm, neon
    s = Song(72, 64); prog = [(45, "min7"), (41, "maj7"), (48, "maj7"), (43, "add9")] * 4
    for i, (r, k) in enumerate(prog):
        c = chord(r + 12, k); s.add(i * 4, pad(c, 4.3 * s.b, 750), .06); s.add(i * 4, bass(r - 12, 3.6 * s.b, 2), .36); s.add(i * 4 + 2.5, bass(r - 5, 1.2 * s.b, .8), .22); [s.add(i * 4 + .5 + j * .5, pluck(c[(j * 3) % 4] + 12, 1.4, .3), .08, (-.5, .5)[j % 2]) for j in range(7)]; [s.add(i * 4 + b, kick(.8), .34) for b in (0, 1.75)]; s.add(i * 4 + 2, snare(.4), .15)
    for b, n in [(2, 76), (3, 79), (5, 81), (7, 79), (9, 76), (10.5, 74), (13, 71), (14, 74)]: [s.add(b + o, mallet(n, 2.4), .17, .25) for o in (16, 48)]
    s.echo(1.5, .4); s.room(.4, 2.8); save("music_night", s.x, .7)

    # Marigold FM: dhol and brass
    s = Song(126, 64); root = 50
    for bar in range(16):
        o = bar * 4; [s.add(o + b, dhol_lo(), .60) for b in (0, .75, 1.5, 2, 3)]; [s.add(o + b, dhol_hi(), .26, .25) for b in (.5, 1, 1.25, 1.75, 2.5, 2.75, 3.25, 3.5, 3.75)]; [s.add(o + b, hat(1, .02), .09, -.3) for b in np.arange(.5, 4, 1)]
        r = root + (0, 0, 5, 7)[bar // 2 % 4]; [s.add(o + b, bass(r - 12, .45 * s.b, .3), .40) for b in (0, 1.5, 2, 3, 3.5)]; [s.add(o + b, saw(n, .3, 1500, .01, .2), .035, (-.4, .4)[j % 2]) for b in (1, 3) for j, n in enumerate((r + 12, r + 16, r + 19))]
    riff = [(0, 74, .5), (.5, 74, .5), (1, 78, .5), (1.5, 81, 1), (3, 79, .5), (3.5, 78, .5), (4, 76, 1), (5.5, 74, .5), (6, 76, 1.5), (8, 74, .5), (8.5, 78, .5), (9, 81, .5), (9.5, 83, 1), (11, 81, .5), (11.5, 79, .5), (12, 78, 1), (13.5, 76, .5), (14, 74, 1.5)]
    for o in (0, 16, 48): [s.add(b + o, brass(n, d * s.b), .15, .1) or s.add(b + o, brass(n - 12, d * s.b), .11, -.1) for b, n, d in riff]
    [s.add(32 + i * .5, pluck((74, 78, 81, 86)[i % 4] + (0, 2)[i // 16 % 2], .7, .6), .17, (-.4, .4)[i % 2]) for i in range(32)]; s.room(.12, 1.0); save("radio_marigold", np.tanh(s.x * 1.5), .8)

    # Neon Tide: synthwave
    s = Song(104, 64); prog = [45, 41, 48, 43]
    for bar in range(16):
        r = prog[bar % 4]; o = bar * 4; [s.add(o + b * .5, saw(r - 12 + (12 if b % 4 == 3 else 0), .26, 700, .005, .18), .13) for b in range(8)]; [s.add(o + b, kick(), .60) for b in range(4)]; [s.add(o + b, snare(), .32) for b in (1, 3)]; [s.add(o + b + .5, hat(1, .04), .12, .2) for b in range(4)]
        s.add(o, pad(chord(r + 12, "add9" if bar % 4 else "min7"), 4.2 * s.b, 1600), .035); [s.add(o + b * .25, saw((r + 24, r + 31, r + 36, r + 31)[b % 4], .2, 2600, .004, .12), .030, (-.6, .6)[b % 2]) for b in range(16)]
    for b, n, d in [(0, 76, 3), (3, 74, 1), (4, 72, 3), (7, 71, 1), (8, 72, 2), (10, 74, 2), (12, 71, 4)]: [s.add(b + o, saw(n, d * s.b, 2200, .03, 2), .085) for o in (16, 48)]
    s.echo(.75, .3); s.room(.22, 1.8); save("radio_neon", np.tanh(s.x * 1.4), .8)

    # Chai & Chill: lo-fi
    s = Song(78, 64); prog = [(53, "maj7"), (52, "min7"), (50, "min7"), (48, "maj7")]
    for bar in range(16):
        r, k = prog[bar % 4]; o = bar * 4; c = chord(r + 7, k); sw = .08
        for b in (0, 1.5 + sw, 2.75): [s.add(o + b + j * .02, mallet(n, 1.8), .13, -.2 + .12 * j) for j, n in enumerate(c)]
        s.add(o, bass(r - 5, 1.4 * s.b, 1), .40); s.add(o + 2.5 + sw, bass(r + 2, 1.0 * s.b, .8), .26); [s.add(o + b, kick(.9), .50) for b in (0, 2.5 + sw)]; [s.add(o + b, band(snare(), 200, 3500), .34) for b in (1, 3)]; [s.add(o + b * .5 + (sw if b % 2 else 0), hat(1, .025), .06, .25) for b in range(8)]; [s.add(o + b, tabla(n, .8), .09, -.35) for b, n in ((.75, 62), (1.75 + sw, 57), (3.5 + sw, 62), (3.75, 65))]
    for b, n in [(1, 76), (2, 79), (3.5, 76), (5, 74), (7, 72), (9, 76), (10.5, 81), (12, 79), (14, 76)]: [s.add(b + o, pluck(n, 1.6, .35), .16, .3) for o in (16, 32)]
    s.room(.25, 1.5); n = band(noise(s.n / SR + .01)[:s.n], 1500, 6000) * .010; s.x[:, 0] = band(s.x[:, 0], 40, 5200) + n; s.x[:, 1] = band(s.x[:, 1], 40, 5200) + n; save("radio_chai", s.x, .78)


# ---- ambience ------------------------------------------------------------------------
def ambience():
    def swell(n, lo, hi, k): t = np.arange(n) / n; return lo + (hi - lo) * (.5 + .5 * np.sin(2 * np.pi * k * t + rng.uniform(0, 6)))
    s = 24; n = int(s * SR); x = np.stack([band(noise(s), 40, 420) * swell(n, .5, 1, 3) + .25 * band(noise(s), 500, 1800) * swell(n, .2, 1, 5) for _ in range(2)], 1)
    for _ in range(5): i = rng.integers(0, n - SR * 5); t = T(4); w = band(noise(4), 100, 900) * np.exp(-((t - 2) / .8) ** 2) * 1.2; p = rng.uniform(.2, .8); x[i:i + len(t), 0] += w * p; x[i:i + len(t), 1] += w * (1 - p)
    save("city", x, .5, 2)
    x = np.zeros((n, 2))
    for _ in range(46):
        i = rng.integers(0, n - SR); f = rng.uniform(2300, 4600); k = rng.integers(2, 7); p = rng.uniform(.1, .9); v = rng.uniform(.2, 1)
        for j in range(k): t = T(.09); c = np.sin(2 * np.pi * (f * t + rng.uniform(300, 1400) * np.sin(np.pi * t / .09) * .02)) * np.sin(np.pi * t / .09) ** 2 * v; a = i + int(j * .13 * SR); x[a:a + len(t), 0] += c[:max(0, n - a)] * p; x[a:a + len(t), 1] += c[:max(0, n - a)] * (1 - p)
    save("birds", x, .5, 2)
    t = T(12); x = np.stack([np.sin(2 * np.pi * 4300 * t) * (np.sin(2 * np.pi * 21 * t) > 0) * (np.sin(2 * np.pi * .75 * t) > -.2) + .6 * np.sin(2 * np.pi * 3700 * t) * (np.sin(2 * np.pi * 17 * t) > .2) * (np.sin(2 * np.pi * .5 * t + 1) > 0), .8 * np.sin(2 * np.pi * 4000 * t) * (np.sin(2 * np.pi * 19 * t) > 0) * (np.sin(2 * np.pi * .5 * t + 2) > 0)], 1); save("crickets", np.stack([band(x[:, i], 2500, 6000) for i in (0, 1)], 1), .35, 2)
    x = np.stack([band(noise(s), 60, 1100) * swell(n, .15, 1, 3) ** 2 + .5 * band(noise(s), 900, 5000) * swell(n, 0, 1, 3) ** 4 for _ in range(2)], 1); save("sea", x, .6, 2)
    x = np.stack([band(noise(12), 700, 9000) * .7 + band(noise(12), 100, 500) * .5 for _ in range(2)], 1); m = len(x)
    for _ in range(500): i = rng.integers(0, m - 900); x[i:i + 800, rng.integers(0, 2)] += np.sin(2 * np.pi * rng.uniform(900, 2600) * T(800 / SR)[:800]) * np.exp(-np.arange(800) / 130) * rng.uniform(.3, 1.3)
    save("rain", x, .5, 3)


# ---- effects ----------------------------------------------------------------------------
def effects():
    t = T(.09); save("step", band(noise(.09), 120, 1500) * np.exp(-t * 60) + np.sin(2 * np.pi * 95 * t) * np.exp(-t * 50) * .8, .7)
    t = T(.18); save("jump", np.sin(2 * np.pi * (260 * t + 900 * t * t)) * np.sin(np.pi * t / .18) * .5 + band(noise(.18), 800, 4000) * np.sin(np.pi * t / .18) ** 2 * .3, .5)
    t = T(.24); save("land", np.sin(2 * np.pi * (70 * t + 12 * (1 - np.exp(-t * 30)) / 6)) * np.exp(-t * 18) + band(noise(.24), 150, 1300) * np.exp(-t * 30) * .7, .8)
    t = T(.08); save("click", (np.sin(2 * np.pi * 880 * t) + .5 * np.sin(2 * np.pi * 1320 * t)) * np.exp(-t * 70), .6); save("hover", np.sin(2 * np.pi * 1400 * t) * np.exp(-t * 90), .4); save("radio_click", band(noise(.08), 500, 5000) * np.exp(-t * 80) + np.sin(2 * np.pi * 300 * t) * np.exp(-t * 90), .5)
    x = np.zeros(int(.7 * SR)); [np.add.at(x, int(i * .055 * SR) + np.arange(int(.35 * SR)), np.sin(2 * np.pi * f * T(.35)) * np.exp(-T(.35) * 16)) for i, f in enumerate((1318, 1760, 2093, 2637))]; save("coins", x, .6)
    x = np.zeros(int(.5 * SR)); [np.add.at(x, int(i * .08 * SR) + np.arange(int(.3 * SR)), mallet(m, .3)) for i, m in enumerate((72, 76, 79))]; save("pickup", x, .6)
    t = T(.22); save("cloth", band(noise(.22), 1200, 7000) * np.sin(np.pi * t / .22) ** 2 * (1 + .5 * np.sin(2 * np.pi * 40 * t)), .4)
    x = np.zeros(int(.6 * SR)); [np.add.at(x, int(i * .10 * SR) + np.arange(int(.08 * SR)), sum(np.sin(2 * np.pi * f * k * T(.08)) / k for k in (1, 2, 3)) * np.sin(np.pi * T(.08) / .08)) for i, f in enumerate((310, 380, 340, 420, 330))]; save("talk", band(x, 200, 2400), .5)
    t = T(1.4); save("swoosh", band(noise(1.4), 200, 2600) * np.sin(np.pi * (t / 1.4) ** .6) ** 2 + np.sin(2 * np.pi * (90 * t - 20 * t * t)) * np.sin(np.pi * t / 1.4) * .4, .6)
    t = T(1.1); save("lift", (mallet(76, 1.1) + np.roll(mallet(72, 1.1), int(.28 * SR)) * (t > .28)), .5)
    t = T(1.6); save("fuel", band(noise(1.6), 300, 1600) * (1 + .4 * np.sin(2 * np.pi * 11 * t)) * np.minimum(1, t * 6) * np.minimum(1, (1.6 - t) * 5) + (t > 1.45) * np.sin(2 * np.pi * 900 * t) * np.exp(-(t - 1.45) * 60) * 2, .5)
    t = T(.3); save("bonk", np.sin(2 * np.pi * (110 * t + 10 * (1 - np.exp(-t * 30)) / 6)) * np.exp(-t * 14) + band(noise(.3), 300, 3000) * np.exp(-t * 28) * .8, .8)
    t = T(.42); save("horn", sum(np.sign(np.sin(2 * np.pi * f * t)) * .5 + np.sin(2 * np.pi * f * t) for f in (392, 494)) * np.minimum(1, t * 60) * np.minimum(1, (.42 - t) * 30), .4)
    t = T(.7); w = band(noise(.7), 500, 3500); save("flap", w * (np.sin(2 * np.pi * 14 * t) > .3) * np.exp(-t * 3), .4)
    t = T(.8); f = 40 + 60 * np.minimum(1, t / .5); ph = 2 * np.pi * np.cumsum(f) / SR; save("engine_start", (np.sin(ph) + .6 * np.sin(2 * ph) + .4 * np.sin(3 * ph)) * np.minimum(1, t * 20) * np.minimum(1, (.8 - t) * 6) * (1 + .5 * (np.sin(2 * np.pi * 13 * t) > 0) * (t < .4)), .6)
    t = T(2.0); ph = 2 * np.pi * 60 * t; x = sum(np.sin(ph * k + .7 * k * k) / k ** .9 for k in range(1, 16)) * (1 + .25 * np.sin(ph / 4)) + band(noise(2.0), 100, 1200) * .5; save("engine", band(x, 45, 1500), .6)
    t = T(1.5); x = band(noise(1.5), 900, 3200) + .8 * np.sin(2 * np.pi * 1000 * t + 5 * np.sin(2 * np.pi * 14 * t)); save("skid", band(x, 700, 3800), .5)


# ---- jugaad rally ------------------------------------------------------------------
def rally():
    t = T(.7); save("crash", band(noise(.7), 200, 5200) * np.exp(-t * 9) + np.sin(2 * np.pi * (85 * t + 14 * (1 - np.exp(-t * 20)) / 6)) * np.exp(-t * 8) * 1.2 + sum(np.sin(2 * np.pi * f * t) * np.exp(-t * 13) for f in (1130, 1720, 2390)) * .22, .85)
    t = T(.9); save("splash", band(noise(.9), 350, 4200) * np.minimum(1, t * 40) * np.exp(-t * 5.5) + np.sin(2 * np.pi * (70 * t + 40 * t * t)) * np.exp(-t * 9) * .7, .7)
    x = np.zeros(int(.8 * SR)); y = tabla(50, 1.2); x[:len(y)] += y; y = tabla(62, .8); i = int(.05 * SR); x[i:i + len(y)] += y; t = T(.8); x += np.sin(2 * np.pi * (170 * t + 420 * t * t)) * np.exp(-t * 7) * .5; save("tabla", x, .85)
    s = Song(150, 8); [s.add(b, brass(n, d * s.b), .30) for b, n, d in ((0, 74, .5), (.5, 74, .5), (1, 78, .5), (1.5, 81, 2.2), (4, 79, .5), (4.5, 81, 2.4))]; [s.add(b, dhol_lo(), .55) for b in (0, 1, 1.5, 2.5, 4, 4.5)]; [s.add(b, dhol_hi(), .4) for b in (.5, 1.25, 2, 2.75, 3, 3.25, 3.5, 3.75)]
    [s.add(b, mallet(n, 1.0), .22, .3) for b, n in ((1.5, 86), (2, 90), (2.5, 93), (4.5, 98))]; x = s.x * np.minimum(1, (s.n - np.arange(s.n)) / (SR * .5))[:, None]; save("win", np.tanh(x * 1.5), .75)
    # The rally tune: dhol, bass and a cheeky reed, 132 beats a minute
    s = Song(132, 64); prog = [(50, "add9"), (50, "add9"), (55, "maj7"), (57, "dom")] * 4
    for i, (r, k) in enumerate(prog):
        c = chord(r + 12, k); o = i * 4
        [s.add(o + b, dhol_lo(), .40) for b in (0, 1.5, 2, 3.5)]; [s.add(o + b, dhol_hi(p), .26, .2) for b, p in ((.5, .7), (.75, .5), (1, 1), (1.25, .5), (2.5, .7), (2.75, .5), (3, 1), (3.25, .6), (3.75, .6))]
        [s.add(o + b, bass(r - 12 + n, .42 * s.b, .3), .34) for b, n in ((0, 0), (.75, 0), (1.5, 7), (2, 12), (2.75, 7), (3.5, 5))]; [s.add(o + b, pluck(n, .5, .55), .07, -.4 + .2 * j) for b in (.5, 1.5, 2.5, 3.5) for j, n in enumerate(c)]
        [s.add(o + b * .5, hat(1, .025), .05, .35) for b in range(8)]
    tune = [(0, 74, .5), (.5, 76, .5), (1, 78, 1), (2, 81, .5), (2.5, 78, .5), (3, 76, 1), (4, 78, .5), (4.5, 76, .5), (5, 74, 1.5), (7, 69, .5), (7.5, 71, .5), (8, 74, .5), (8.5, 74, .5), (9, 79, 1), (10, 78, .5), (10.5, 76, .5), (11, 78, 1), (12, 76, .5), (12.5, 78, .5), (13, 76, .5), (13.5, 73, .5), (14, 74, 1.5)]
    for b, n, d in tune: s.add(16 + b, brass(n, d * s.b * .92), .10, -.1); s.add(48 + b, brass(n, d * s.b * .92), .10, -.1); s.add(48 + b, mallet(n + 12, .7), .13, .35)
    s.echo(.75, .2, 2); s.room(.14, 1.1); save("music_rally", np.tanh(s.x * 1.3), .72)


if __name__ == "__main__":
    if sys.argv[1:]: [globals()[name]() for name in sys.argv[1:]]
    else: music(); ambience(); effects(); rally()
    print(len(list(OUT.glob("*.ogg"))), "sounds,", sum(f.stat().st_size for f in OUT.glob("*.ogg")) // 1024, "KB")
