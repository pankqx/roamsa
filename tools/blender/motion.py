"""Animation clips written as functions of time.

Rotations are given in game axes, as if the parent bone were unrotated:
  +rx tips forwards (a hanging limb swings BACK), +ry turns to the character's left, +rz rolls to the character's right.
Walk, run and sprint solve the legs with IK from a foot path, so planted feet do not slide when the clip plays at its own speed.
"""
import math
import bpy
from mathutils import Matrix, Vector
from people import J, D, joint

PI, TAU = math.pi, math.tau
C = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
SIDES = ((".L", 1), (".R", -1))
L1, L2, HIP_Y, ANK = .432, .402, .915, .085
# Ground covered by one full cycle, in metres. characters/avatar.gd needs the same numbers.
STRIDE = {"walk": 1.46, "run": 2.75, "sprint": 3.65}

sin, cos, rad = math.sin, math.cos, math.radians
def ease(t): t = max(0, min(1, t)); return t * t * (3 - 2 * t)
def lerp(a, b, t): return a + (b - a) * t


def R(x=0, y=0, z=0):
    return Matrix.Rotation(rad(y), 3, 'Y') @ Matrix.Rotation(rad(x), 3, 'X') @ Matrix.Rotation(rad(z), 3, 'Z')


def bend(side, deg):
    """Elbow flexion towards the front."""
    return Matrix.Rotation(rad(deg), 3, Vector((-.8, -.6 * side, 0)))


def curl(side, deg):
    d = Vector((D.x * side, D.y, 0)); n = d.cross(Vector((0, 0, 1))) * side
    if n.x * side > 0: n = -n
    return Matrix.Rotation(rad(deg), 3, d.cross(n))


def arms(pose, k, s, swing=0, drop=26, out=0, elbow=18, twist=0, hand=0, fist=14):
    """drop: how far the arm comes down from the rest pose. swing: forwards is positive."""
    pose["arm" + k] = R(-swing, s * twist, 0) @ R(0, 0, -s * (drop - out)); pose["forearm" + k] = bend(s, elbow)
    pose["hand" + k] = bend(s, hand); pose["fingers" + k] = curl(s, fist)


def leg_ik(pose, k, s, z, y, pitch, hip_y, pelvis=0, spread=0, toe=0):
    """Ankle at (z forward, y up). pitch > 0 points the toe down."""
    dy = hip_y - y; dist = min(math.hypot(z, dy), (L1 + L2) * .9995)
    knee = PI - math.acos(max(-1, min(1, (L1 ** 2 + L2 ** 2 - dist ** 2) / (2 * L1 * L2))))
    lead = math.acos(max(-1, min(1, (L1 ** 2 + dist ** 2 - L2 ** 2) / (2 * L1 * dist))))
    a = math.atan2(z, dy) + lead
    pose["thigh" + k] = R(-math.degrees(a) - pelvis, 0, s * spread); pose["shin" + k] = R(math.degrees(knee))
    pose["foot" + k] = R(pitch + math.degrees(a) - math.degrees(knee), 0, -s * spread); pose["toe" + k] = R(-toe)


_reached = {}


def reach(pose, k, s, target, elbow_out=20):
    """Put the palm on `target` (x to the side, y up, z forward, metres) by trying arm angles and keeping the best. Solved once for each target."""
    key = (k, tuple(target), elbow_out)
    if key not in _reached:
        at = joint("hips")[1]; turn = pose.get("hips", R()); last = at
        for bone in ("spine", "chest", "shoulder" + k, "arm" + k):
            here = joint(bone)[1]; at = at + turn @ (here - last); last = here; turn = turn @ (pose.get(bone, R()) if bone != "arm" + k else R())
        d = Vector((D.x * s, D.y, 0)); goal = Vector((target[0] * s, target[1], target[2]))
        def miss(a):
            upper = turn @ (R(-a[0], 0, 0) @ R(0, 0, -s * a[1])); fore = upper @ bend(s, a[2]); palm = at + upper @ (d * .275) + fore @ (d * .315)
            return (palm - goal).length + .0004 * abs(a[1] - elbow_out) + .00005 * abs(a[2] - 25)
        best, step = [70, elbow_out, 25], 24
        while step > .2:
            tries = [[best[j] + (q * step if j == i else 0) for j in range(3)] for i in range(3) for q in (1, -1)]; tries = [t for t in tries if 4 <= t[2] <= 140]; new = min(tries, key=miss)
            if miss(new) < miss(best): best = new
            else: step *= .6
        _reached[key] = best
        if miss(best) > .03: print("reach: %s misses by %.0f mm" % (k, miss(best) * 1000))
    a = _reached[key]; pose["arm" + k] = R(-a[0], 0, 0) @ R(0, 0, -s * a[1]); pose["forearm" + k] = bend(s, a[2])


def gait(p, kind):
    c = dict(
        walk=dict(st=.60, lift=.075, bob=.018, lean=3, yaw=9, arm=30, el=(16, 30), low=.018, roll=4, drop=27, heel=20, toeoff=38),
        run=dict(st=.34, lift=.27, bob=.048, lean=11, yaw=13, arm=50, el=(78, 100), low=.045, roll=5, drop=20, heel=8, toeoff=52),
        sprint=dict(st=.27, lift=.36, bob=.055, lean=19, yaw=16, arm=68, el=(82, 112), low=.060, roll=6, drop=16, heel=-6, toeoff=62))[kind]
    pose = {}; st = c["st"]; half = STRIDE[kind] * st / 2
    if kind == "walk": bob = -c["low"] - c["bob"] * cos(TAU * 2 * (p - .02))
    else: bob = -c["low"] - c["bob"] * cos(TAU * 2 * (p - st / 2))      # lowest at mid-stance, highest in flight
    yaw = c["yaw"] * cos(TAU * p); hip_y = HIP_Y + bob
    pelvis = c["lean"] * .35
    sway = .016 * sin(TAU * (p + .02)) * (1 if kind == "walk" else .6)
    pose["hips"] = R(pelvis, -yaw * .7, c["roll"] * .6 * sin(TAU * p)); pose["_hips"] = (sway, bob, 0)
    pose["spine"] = R(c["lean"] * .35, yaw * .7, -c["roll"] * .5 * sin(TAU * p)); pose["chest"] = R(c["lean"] * .30, yaw * .95, -c["roll"] * .4 * sin(TAU * p))
    pose["neck"] = R(-c["lean"] * .5, -yaw * .45, 0); pose["head"] = R(-c["lean"] * .45 + 2 * cos(TAU * 2 * p), -yaw * .45, c["roll"] * .2 * sin(TAU * p))
    for k, s in SIDES:
        q = (p + (0 if s > 0 else .5)) % 1
        if q < st:                                     # planted
            t = q / st; z = half - 2 * half * t
            up = ease((t - .55) / .45); y = ANK + .075 * up ** 1.5; pitch = lerp(-c["heel"], 0, ease(t / .22)) + c["toeoff"] * up; toe = 34 * up
        else:                                          # swinging
            t = (q - st) / (1 - st); e = t - sin(TAU * t) / TAU * .55
            z = -half + 2 * half * e + (.10 if kind != "walk" else .02) * sin(PI * t) * (t - .35)
            y = ANK + lerp(.075, 0, ease(t * 1.6)) + c["lift"] * sin(PI * min(1, t * 1.04)) ** 1.3 * (1.15 - .55 * t)
            pitch = lerp(c["toeoff"] * (1 if kind == "walk" else 1.15), -c["heel"], ease(t * 1.15)); toe = 34 * (1 - ease(t * 4))
        leg_ik(pose, k, s, z, max(ANK - .01, y), pitch, hip_y, pelvis, spread=1.5, toe=toe)
        a = -cos(TAU * (q - .045)); sw = c["arm"] * a      # arms oppose legs, a little late
        el = lerp(c["el"][0], c["el"][1], (a + 1) / 2)
        pose["shoulder" + k] = R(0, s * 6 * a, -s * 2)
        arms(pose, k, s, swing=sw * .92 + (4 if kind == "walk" else -8), drop=c["drop"], elbow=el, twist=-10 if kind != "walk" else 0, hand=6 * a, fist=18 if kind == "walk" else 62)
    return pose


def stand(pose, hip=0, sway=0, turn=0, spread=2.0, stance=.0):
    for k, s in SIDES: leg_ik(pose, k, s, stance * s, ANK, 0, HIP_Y + hip, 0, spread=spread + (-sway * 60 * s))


def idle(p):
    b = sin(TAU * p * 2); w = sin(TAU * p); pose = {}; hip = -.012 - .004 * b
    pose["_hips"] = (.018 * w, hip, 0); pose["hips"] = R(0, 3 * w, -2.0 * w)
    pose["spine"] = R(1 + .8 * b, -1.5 * w, 1.6 * w); pose["chest"] = R(-2.2 - 1.6 * b, -2 * w, 1.4 * w)
    look = sin(TAU * (p - .1)) * 9; pose["neck"] = R(1, look * .4, 0); pose["head"] = R(1 + 1.2 * b, look * .7, -1.6 * w)
    for k, s in SIDES:
        leg_ik(pose, k, s, .035 * s, ANK, 0, HIP_Y + hip, 0, spread=3.0 - 1.4 * w * s)
        pose["shoulder" + k] = R(0, 0, s * 1.6 * b); arms(pose, k, s, swing=3 + 2 * sin(TAU * p + s), drop=25 - 1.2 * b, elbow=17 + 2.5 * b, twist=-8, fist=24)
    return pose


def jump(p):
    """Crouch, launch, tuck. The controller holds the last frame."""
    t = p; pose = {}; crouch = max(0, 1 - abs(t - .12) / .12) if t < .24 else 0; air = ease((t - .16) / .5)
    hip = -.13 * crouch; pose["_hips"] = (0, hip, 0); pose["hips"] = R(8 * crouch - 3 * air); pose["spine"] = R(12 * crouch - 5 * air); pose["chest"] = R(8 * crouch - 6 * air)
    pose["neck"] = R(-8 * crouch); pose["head"] = R(-8 * crouch - 2 * air)
    for k, s in SIDES:
        f = 1 if s > 0 else -1
        z = lerp(0, .24 if f > 0 else -.20, air); y = lerp(ANK, .40 if f > 0 else .22, air); leg_ik(pose, k, s, z, y, lerp(0, 26 if f > 0 else 48, air), HIP_Y + hip, 0, spread=3)
        arms(pose, k, s, swing=lerp(-34 * crouch, 58 if f < 0 else 22, air), drop=lerp(22, -22, air), elbow=lerp(30, 52, air), fist=30)
    return pose


def fall(p):
    w = sin(TAU * p); pose = {"_hips": (0, 0, 0), "hips": R(5), "spine": R(-3 + w), "chest": R(-5), "neck": R(8), "head": R(8 + w)}
    for k, s in SIDES:
        leg_ik(pose, k, s, .13 * s + .015 * w, .22 + .05 * s, 34, HIP_Y, 5, spread=6)
        arms(pose, k, s, swing=12 + 5 * w * s, drop=-46 + 7 * w, elbow=34, fist=8)
    return pose


def land(p):
    c = sin(PI * min(1, p * 1.0)) ** .8 * (1 - p * .35); hip = -.012 - .15 * c; pose = {"_hips": (0, hip, 0), "hips": R(10 * c), "spine": R(13 * c), "chest": R(6 * c), "neck": R(-9 * c), "head": R(-10 * c)}
    for k, s in SIDES:
        leg_ik(pose, k, s, .05 * s, ANK, 0, HIP_Y + hip, 10 * c, spread=3 + 4 * c); arms(pose, k, s, swing=4 - 18 * c, drop=25 - 34 * c, elbow=18 + 26 * c, fist=20)
    return pose


def seated(pose, hip=-.36, knee_z=.36, foot_y=.10):
    for k, s in SIDES: leg_ik(pose, k, s, knee_z, HIP_Y + hip - .34 + foot_y - .1, 0, HIP_Y + hip, 0, spread=5)


def ride(p):
    """Hands on the bars. The scooter supplies the motion."""
    b = sin(TAU * p); pose = {"_hips": (0, 0, 0), "hips": R(-2), "spine": R(14 + .5 * b), "chest": R(15), "neck": R(-11), "head": R(-15)}
    for k, s in SIDES:
        leg_ik(pose, k, s, .36, HIP_Y - .535, 2, HIP_Y, -2, spread=5)
        pose["shoulder" + k] = R(0, -20 * s, 0); reach(pose, k, s, (.325, 1.010, .600)); pose["hand" + k] = bend(s, -16); pose["fingers" + k] = curl(s, 70)
    return pose


def sit(p):
    b = sin(TAU * p); pose = {"_hips": (0, 0, 0), "hips": R(-3), "spine": R(3 + b), "chest": R(1 - b), "neck": R(1), "head": R(1, 6 * b)}
    for k, s in SIDES:
        leg_ik(pose, k, s, .425, HIP_Y - .515, 0, HIP_Y, -3, spread=4); pose["arm" + k] = R(-26, 0, 0) @ R(0, 0, -s * 22); pose["forearm" + k] = bend(s, 52); pose["fingers" + k] = curl(s, 26)
    return pose


def wave(p):
    pose = idle(p); u = ease(p / .16) * ease((1 - p) / .16); s, k = -1, ".R"; q = sin(TAU * p * 3.5)
    a = R(-12, 0, 0) @ R(0, 0, lerp(26, -98, u)); pose["arm" + k] = a; pose["forearm" + k] = bend(s, lerp(18, 62, u)) @ R(0, 0, 20 * q * u); pose["hand" + k] = R(0, 0, 14 * q * u); pose["fingers" + k] = curl(s, lerp(24, -4, u))
    pose["chest"] = R(-3, 0, -5 * u); pose["head"] = R(-2, -4 * u, 7 * u)
    return pose


def talk(p):
    pose = idle(p); a = sin(TAU * p * 2); b = sin(TAU * p * 3 + 1)
    for k, s in SIDES:
        g = .5 + .5 * sin(TAU * p * (2 if s > 0 else 3) + s); pose["arm" + k] = R(-16 - 16 * g, 0, 0) @ R(0, 0, -s * 21); pose["forearm" + k] = bend(s, 62 + 26 * g); pose["hand" + k] = bend(s, -14 * g); pose["fingers" + k] = curl(s, 26 - 22 * g)
    pose["head"] = R(3 * b, 6 * a, 4 * sin(TAU * p)); return pose


def dance(p):
    beat = TAU * p * 4; side = sin(TAU * p * 2); bounce = abs(sin(beat / 2)); hip = -.035 - .045 * (1 - bounce)
    pose = {"_hips": (.055 * side, hip, 0), "hips": R(0, 12 * side, -7 * side), "spine": R(3, -8 * side, 5 * side), "chest": R(-3, -10 * side, 6 * side), "neck": R(4 * (1 - bounce), 6 * side), "head": R(4 * (1 - bounce), 8 * side, -8 * side)}
    for k, s in SIDES:
        lift = max(0, -side * s); leg_ik(pose, k, s, .03 * s, ANK + .035 * lift, 16 * lift, HIP_Y + hip, 0, spread=7 - 7 * side * s)
        up = .5 + .5 * sin(TAU * p * 2 + (0 if s > 0 else PI)); pose["arm" + k] = R(-22 - 20 * up, 0, 0) @ R(0, 0, -s * lerp(12, -80, up)); pose["forearm" + k] = bend(s, lerp(74, 58, up)); pose["fingers" + k] = curl(s, 34)
    return pose


CLIPS = [  # name, seconds, loops, function
    ("idle", 5.0, 1, idle), ("walk", 1.0, 1, lambda p: gait(p, "walk")), ("run", 1.0, 1, lambda p: gait(p, "run")), ("sprint", 1.0, 1, lambda p: gait(p, "sprint")),
    ("jump", .5, 0, jump), ("fall", 1.0, 1, fall), ("land", .34, 0, land), ("ride", 3.0, 1, ride), ("sit", 4.0, 1, sit), ("wave", 2.0, 0, wave), ("talk", 4.0, 1, talk), ("dance", 2.0, 1, dance)]


def animate(rig):
    fps = 30; sc = bpy.context.scene; sc.render.fps = fps; rig.animation_data_create()
    B = {b.name: b.matrix_local.to_3x3() for b in rig.data.bones}; Bi = {n: m.inverted() for n, m in B.items()}; Ci = C.inverted()
    for pb in rig.pose.bones: pb.rotation_mode = 'QUATERNION'
    for name, secs, loop, fn in CLIPS:
        act = bpy.data.actions.new(name + ("-loop" if loop else "")); act.use_fake_user = True; rig.animation_data.action = act
        n = max(2, round(secs * fps)); step = 1 if secs <= 1 else 2; last = {}
        for f in range(0, n + 1, step):
            pose = fn((f / n) % 1 if loop else f / n)
            for pb in rig.pose.bones:
                if pb.name == "root": continue
                r = pose.get(pb.name)
                q = (Bi[pb.name] @ (C @ r @ Ci) @ B[pb.name]).to_quaternion() if r else Matrix.Identity(3).to_quaternion()
                if pb.name in last and last[pb.name].dot(q) < 0: q.negate()
                last[pb.name] = q; pb.rotation_quaternion = q; pb.keyframe_insert("rotation_quaternion", frame=f)
            hb = rig.pose.bones["hips"]; hb.location = Bi["hips"] @ (C @ Vector(pose.get("_hips", (0, 0, 0)))); hb.keyframe_insert("location", frame=f)
    rig.animation_data.action = None
    for pb in rig.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
