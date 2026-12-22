"""Models of the small baddies and hazards -> models/foes.glb
Run:  blender --background --factory-startup --python make_foes.py
(the bosses are in make_bosses.py; the shapes toolbox is foe_kit.py)"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from foe_kit import *   # noqa


def circle_pts(cx, cy, r, a0, a1, n):
    return [(cx + math.cos(math.radians(a0 + (a1 - a0) * i / n)) * r,
             cy + math.sin(math.radians(a0 + (a1 - a0) * i / n)) * r) for i in range(n + 1)]


def boot(w, h, d, mat="steel_light", sole="dark"):
    """Chunky robot foot standing on y = 0, toe toward +z."""
    top = box(w, h, d, b=min(w, h) * 0.36, s=2).move(0, h / 2, 0)
    top.warp(lambda x, y, z: (x * (1 + 0.10 * (z / d)), y * (1 - 0.32 * np.clip(z / d + 0.1, 0, 1) * (y > h * 0.4)), z))
    s = box(w * 1.10, h * 0.30, d * 1.08, b=h * 0.10, s=1).move(0, h * 0.15, 0).mat(sole)
    return top.mat(mat) + s


# ------------------------------------------------------------------ bot

def bot():
    k = Kind("bot")
    hullp = [(0, .115), (.27, .115, .05), (.345, .19, .06), (.35, .405)]
    S = Surf(hullp, 3.0, 1, .88)
    hull = turn(hullp, 32, 3.0, 1, .88).mat("steel")
    flange = turn([(.33, .395), (.382, .40, .012), (.382, .438, .012), (.34, .45)], 32, 3.0, 1, .88, n=2).mat("steel_light")
    shell = turn([(.35, .435), (.366, .447, .008), (.366, .475), (.355, .479), (.355, .487), (.366, .491)]
                 + dome(.366, .50, .25, 2.7, 8), 32, 2.9, 1, .88, n=2, e_top=2.3).mat("cyan_stripe")
    visor = patch(S, 0, .275, .54, .215, .010, 11, 4).mat("screen_bot")
    fr = frame(S, 0, .275, .555, .23, .019, .004, n=36, seg=5).mat("steel_light")
    ears = rod((.33, .285, 0), (.405, .285, 0), .082, 16, .25) .mat("steel_dark") + rod((.39, .285, 0), (.425, .285, 0), .05, 12, .4).mat("brass")
    bolts = M([], [])
    dome_s = Surf([(.366, .447), (.366, .5)], 2.9, 1, .88)
    for a in (-62, -31, 31, 62):
        p, n = dome_s.side(a, .418)
        bolts = bolts + rivet(.017, .7, 7).stick(p * [1.045, 1, 1.045], n).mat("steel_light")
    back = rod((0, .34, -.28), (0, .34, -.345), .07, 14, .2).mat("steel_dark")
    k.part("body", (0, .16, 0), hull + flange + shell + fr + ears.both() + bolts + back)
    k.part("face", (0, .275, .28), visor, "body")
    # wind-up key
    wing = tube(spline([(.0, .0, 0), (.055, .062, 0), (.125, .062, 0), (.155, 0, 0), (.125, -.062, 0), (.055, -.062, 0)], 18, True), .021, 7, closed=True, up=(0, 0, 1))
    key = rod((0, 0, 0), (0, 0, -.20), .026, 8).mat("brass") + (wing.both() + ball(.036, 10, 6)).move(0, 0, -.20).mat("brass")
    k.part("key", (0, .34, -.33), key.move(0, .34, -.33), "body")
    # antenna on a spring
    coil = tube([(math.cos(i * .9) * .024, i * .0036, math.sin(i * .9) * .024) for i in range(29)], .0075, 5).move(0, .74, 0).mat("steel_light")
    base = turn([(.05, .725), (.05, .752, .012), (0, .76)], 12, n=2).mat("steel_dark")
    k.part("antenna", (0, .74, 0), coil + base, "body")
    k.part("bulb", (0, .845, 0), ball(.042, 12, 8).move(0, .875, 0).mat("glow_red"), "antenna")
    for sx, nm in ((-1, "leg_l"), (1, "leg_r")):
        leg = rod((0, .19, 0), (0, .07, 0), .05, 10, .1).mat("steel_dark") + torus(.052, .012, 12, 6).rx(90).move(0, .135, 0).mat("steel_light")
        leg = leg + boot(.2, .125, .285).move(0, 0, .035)
        k.part(nm, (sx * .165, .185, 0), leg.move(sx * .165, 0, 0))
    return k


# ------------------------------------------------------------------ bigbot: a wind-up bull

def bigbot():
    k = Kind("bigbot", wear=(7, 26), ao=.6)
    hullp = [(0, .20), (.50, .20, .08), (.63, .34, .10), (.65, .70)]
    S = Surf(hullp, 3.4, 1, .84)
    hull = turn(hullp, 36, 3.4, 1, .84).mat("steel")
    flange = turn([(.60, .67), (.70, .675, .02), (.70, .745, .02), (.62, .76)], 36, 3.4, 1, .84, n=2).mat("steel_light")
    shp = [(.64, .74), (.672, .752, .012), (.672, .82), (.655, .826), (.655, .838), (.672, .844)] + dome(.672, .86, .50, 2.9, 9)
    DS = Surf(shp, 3.2, 1, .84, e_top=2.5)
    shell = turn(shp, 40, 3.2, 1, .84, n=2, e_top=2.5)
    dents(shell, [(.45, 1.2, .35), (-.6, 1.0, .15)], .035, .16)
    shell.mat("cyan_stripe")
    # raised spine over the head, bolted on
    spine = M([], [])
    pts = [(0, .90, DS.z(0, .90))] + [(0, y, DS.z(0, y)) for y in (1.02, 1.14, 1.24, 1.31)] + [(0, 1.365, .12), (0, 1.365, -.12), (0, 1.31, -DS.z(0, 1.31)), (0, 1.14, -DS.z(0, 1.14))]
    spine = tube(spline(pts, 22), .075, 8, flat=.42, up=(1, 0, 0)).mat("steel_light")
    bolts = M([], [])
    for a in (-75, -52, -30, 30, 52, 75, 130, 180, 230):
        p, n = Surf([(.70, .60), (.70, .80)], 3.4, 1, .84).side(a, .71)
        bolts = bolts + rivet(.028, .7, 8).stick(p, n).mat("steel_dark")
    # dark band the headlights sit in
    band = patch(S, 0, .555, .98, .26, .010, 14, 5, 6).mat("dark")
    bandf = frame(S, 0, .555, 1.0, .28, .026, .008, n=48, k=6).mat("steel_light")
    vents = M([], [])
    for i in range(4):
        v = box(.05, .022, .16, .01).mat("dark")
        vents = vents + v.move(.665, .43 + i * .055, -.02)
    drum = rod((.60, .42, .22), (.74, .42, .22), .13, 18, .18).mat("steel_dark") + rod((.72, .42, .22), (.765, .42, .22), .07, 12, .3).mat("brass")
    k.part("body", (0, .24, 0), hull + flange + shell + spine + bolts + band + bandf + (vents + drum).both())
    for sx, nm in ((-1, "eye_l"), (1, "eye_r")):
        p = S.at(sx * .235, .555, .012)
        ring = turn([(.135, -.06), (.145, .03, .015), (.112, .055, .012), (.106, .01)], 22, n=2).rx(90).mat("brass")
        k.part("lamp" + nm[3:], tuple(p), ring.move(*p), "body")
        k.part(nm, tuple(p + [0, 0, .02]), disc(.112, .045, 20, 4).move(p[0], p[1], p[2] + .012).mat("lens_big"), "body")
    # one heavy brow over both eyes
    bx = [(-.50, .02), (-.27, -.035), (0, -.075), (.27, -.035), (.50, .02), (.47, .13), (.25, .115), (0, .095), (-.25, .115), (-.47, .13)]
    brow = prism(bx, .17, .035, 2)
    brow.warp(lambda x, y, z: (x, y, z - x * x * .42))
    k.part("brow", (0, .70, .52), brow.move(0, .705, .575).mat("cyan_dark"), "body")
    # ram jaw
    jaw = box(1.14, .27, .36, .075, 2, 3)
    jaw.warp(lambda x, y, z: (x, y + .05 * np.abs(x / .57) ** 2 * (y > 0), z - x * x * .34 + (y < 0) * .05))
    jaw.move(0, .285, .585).mat("steel_dark")
    lip = box(1.06, .075, .09, .03, 1, 5).warp(lambda x, y, z: (x, y, z - x * x * .34)).move(0, .205, .80).mat("hazard")
    tusk = M([], [])
    t = tube(spline([(.40, .30, .66), (.47, .33, .74), (.485, .43, .77), (.44, .55, .745)], 12), [.085 - .0052 * i for i in range(13)], 10).mat("bone")
    small = M([], [])
    for x in (-.24, -.08, .08, .24):
        c = turn([(0, 0), (.055, 0, .01), (.038, .085, .02), (0, .10)], 8, 3, 1, .7, n=1).move(x, .405, .68 - x * x * .3)
        small = small + c.mat("bone")
    pist = rod((.655, .30, .30), (.655, .40, .16), .045, 10).mat("steel_light")
    k.part("jaw", (0, .36, .20), jaw + lip + t.both() + small + pist.both(), "body")
    for sx, nm in ((-1, "pipe_l"), (1, "pipe_r")):
        path = spline([(.50, .82, -.40), (.57, 1.02, -.50), (.60, 1.24, -.50), (.64, 1.44, -.56)], 12)
        p = tube(path, .072, 12, cap=False).mat("exhaust")
        d = path[-1] - path[-2]
        d = d / np.linalg.norm(d)
        cup = turn([(.05, -.10), (.075, -.10, .01), (.105, .0, .02), (.115, .05, .008), (.092, .05, .008), (.06, -.06), (0, -.06)], 16, n=2).rx(90)
        c = cup.stick(path[-1], d).mat("exhaust").mat_where("dark", lambda q: np.dot(q - path[-1], d) < -.01 and np.linalg.norm(np.cross(q - path[-1], d)) < .055)
        col = torus(.078, .02, 14, 6).stick(path[3], path[4] - path[2]).mat("brass")
        q = p + c + col
        if sx < 0:
            q = q.mx()
        k.part(nm, (sx * .50, .84, -.40), q, "body")
        leg = rod((0, .32, 0), (0, .12, 0), .11, 14, .1).mat("steel_dark") + torus(.115, .025, 16, 6).rx(90).move(0, .235, 0).mat("steel_light")
        leg = leg + boot(.40, .215, .62).move(0, 0, .05) + rivet(.03).move(0, .13, .372).mat("steel_dark")
        k.part("leg" + nm[4:], (sx * .335, .30, 0), leg.move(sx * .335, 0, 0))
    return k


# ------------------------------------------------------------------ drill: do not stomp

def drillbot():
    k = Kind("drill")
    hullp = [(0, .09), (.28, .09, .04), (.325, .15, .04), (.335, .355)]
    S = Surf(hullp, 3.0, 1, .90)
    hull = turn(hullp, 32, 3.0, 1, .90).mat("steel")
    flange = turn([(.31, .345), (.372, .35, .012), (.372, .385, .012), (.32, .395)], 32, 3.0, 1, .9, n=2).mat("steel_light")
    shell = turn([(.34, .385), (.356, .396, .008)] + dome(.356, .41, .20, 2.5, 8, .12), 32, 2.7, 1, .9, n=2, e_top=2.0).mat("red_paint")
    visor = patch(S, 0, .255, .47, .185, .010, 11, 4).mat("screen_drill")
    fr = frame(S, 0, .255, .485, .20, .018, .004, n=36, seg=5).mat("steel_light")
    brow = prism([(-.27, .035), (-.13, .0), (0, -.045), (.13, 0), (.27, .035), (.25, .085), (0, .035), (-.25, .085)], .09, .02, 2)
    brow.warp(lambda x, y, z: (x, y, z - x * x * 1.0)).move(0, .345, .325).mat("red_dark")
    collar = turn([(.15, .575), (.215, .58, .015), (.225, .625, .015), (.15, .645)], 28, n=2).mat("hazard_ring")
    bolts = M([], [])
    for a in (-60, -20, 20, 60):
        p, n = Surf([(.372, .3), (.372, .5)], 3.0, 1, .9).side(a, .367)
        bolts = bolts + rivet(.016, .7, 7).stick(p, n).mat("steel_dark")
    ex = rod((.20, .42, -.24), (.22, .60, -.30), .034, 10).mat("exhaust") + torus(.036, .012, 12, 5).stick((.22, .60, -.30), (.1, .9, -.3)).mat("steel_light")
    k.part("body", (0, .14, 0), hull + flange + shell + fr + brow + collar + bolts + ex.both())
    k.part("face", (0, .255, .29), visor, "body")
    bit = drill(.182, .44, 3, 1.35, 27, 16, .30).move(0, .635, 0).mat("drill_steel")
    shaft = turn([(0, .60), (.13, .60, .01), (.13, .645)], 18, n=1).mat("steel_dark")
    k.part("bit", (0, .635, 0), bit + shaft, "body")
    for sx, nm in ((-1, "track_l"), (1, "track_r")):
        b = belt(.62, .235, .155, 56, .018).move(sx * .315, 0, 0).mat("tread")
        k.part(nm, (sx * .315, .118, 0), b, ao=True)
        side = M([], [])
        for z in (-.19, 0, .19):
            side = side + rod((.075, .118, z), (.092, .118, z), .078, 12, .2).mat("steel_light") + rod((.088, .118, z), (.104, .118, z), .035, 8, .3).mat("red_paint")
        o = [(math.cos(a) * .095 + (.19 if math.cos(a) > 0 else -.19), math.sin(a) * .095) for a in np.linspace(-math.pi / 2 + .001, 1.5 * math.pi + .001, 14, endpoint=False)]
        side = side + prism(o, .10, .01, 1).ry(90).move(.02, .118, 0).mat("steel_dark")
        guard = box(.13, .05, .52, .02, 1).move(-.02, .235, 0).mat("red_dark")
        g = (side + guard)
        g = g + side.mx()
        k.part("wheels" + nm[5:], (sx * .315, .118, 0), g.move(sx * .315, 0, 0))
    return k


# ------------------------------------------------------------------ shooter: one-eyed alien

def shooter():
    k = Kind("shooter")
    suit = turn([(0, .10), (.17, .10, .06), (.225, .22, .08), (.19, .34, .03), (0, .35)], 28, 2.3, 1, .9).mat("suit")
    belt_ = turn([(.20, .175), (.232, .18, .012), (.236, .215, .012), (.20, .225)], 28, 2.3, 1, .9, n=2).mat("dark")
    buckle = box(.09, .06, .03, .012, 2).move(0, .198, .212).mat("brass")
    collar = turn([(.17, .315), (.262, .318, .016), (.275, .345, .016), (.262, .378, .016), (.20, .382)], 32, n=2).mat("steel_light")
    pack = box(.26, .24, .13, .045, 2).move(0, .27, -.235).mat("steel") + rod((.075, .20, -.32), (.075, .36, -.32), .045, 12, .5).both().mat("brass")
    k.part("body", (0, .12, 0), suit + belt_ + buckle + collar + pack)
    head = ball(1, 28, 14, 2.6, ev=2.6).scale(.262, .235, .215)
    head.warp(lambda x, y, z: (x * (1 + .10 * np.clip(-y / .2, 0, 1)), y, z))
    H = head.copy().move(0, .60, 0)
    spots = M([], [])
    cheek = ball(.036, 10, 6).scale(1, .75, .35)
    ch = cheek.copy().move(.165, .515, .178).mat("cheek")
    k.part("head", (0, .42, 0), H.mat("skin") + ch.both(), "body", casts=True)
    k.part("eyeball", (0, .63, .135), ball(.128, 22, 11).rx(0).move(0, .63, .135).mat("eyeball"), "head")
    lid = turn([(.0, .0), (.139, 0)] + dome(.139, 0.0, .139, 2, 6), 20).mat("skin_dark")
    k.part("lid_top", (0, .63, .135), lid.copy().move(0, .63, .135), "head", ao=False, casts=False)
    k.part("lid_low", (0, .63, .135), lid.copy().scale(1, -1, 1).move(0, .63, .135), "head", ao=False, casts=False)
    mouth = ball(1, 16, 8).scale(.052, .026, .02).mat("mouth")
    k.part("mouth", (0, .465, .200), mouth.move(0, .465, .197), "head")
    for sx, nm in ((-1, "feeler_l"), (1, "feeler_r")):
        st = tube(spline([(.10, .80, 0), (.125, .87, .0), (.15, .905, .01)], 6), .0135, 7).mat("skin_dark") + ball(.032, 10, 7).move(.155, .915, .01).mat("skin_light")
        k.part(nm, (sx * .10, .80, 0), st if sx > 0 else st.mx(), "head")
    bub = []
    for i in range(17):
        a = math.radians(-46 + 136 * i / 16)
        bub.append((max(.375 * math.cos(a), 0) if i < 16 else 0, .635 + .375 * math.sin(a)))
    k.part("bubble", (0, .36, 0), turn(bub, 30).mat("glass"), "body", ao=False, casts=False)
    # plasma cannon held in both mitts
    gun = turn([(0, 0), (.078, 0, .02), (.084, .13, .02), (.062, .15, .01), (.062, .20), (.082, .22, .014), (.082, .285, .014), (.05, .29, .006), (.046, .24), (0, .24)], 16, n=1).rx(90)
    gun.mat("steel").mat_where("glow_plasma", lambda c: c[2] > .235 and math.hypot(c[0], c[1]) < .052)
    ringg = (torus(.086, .012, 18, 6).move(0, 0, .065) + torus(.080, .010, 18, 6).move(0, 0, .105)).mat("glow_plasma")
    fin = box(.022, .06, .12, .01).move(0, .09, .06).mat("steel_light")
    mitt = ball(1, 12, 8).scale(.052, .056, .062).move(.105, -.01, .10).mat("skin")
    arm = tube(spline([(.225, .02, -.16), (.235, -.02, -.02), (.12, -.01, .09)], 8), .040, 8).mat("suit")
    k.part("gun", (0, .245, .22), (gun + ringg + fin + (mitt + arm).both()).move(0, .245, .22), "body")
    for sx, nm in ((-1, "leg_l"), (1, "leg_r")):
        leg = rod((0, .16, 0), (0, .06, 0), .06, 10, .1).mat("suit") + boot(.165, .115, .235, "skin", "suit_dark").move(0, 0, .03)
        k.part(nm, (sx * .125, .15, 0), leg.move(sx * .125, 0, 0))
    return k


# ------------------------------------------------------------------ bat

def feather(ln, w, tip=.35, th=.016, curve=.12):
    """Metal feather pointing along +x, rounded tip, slightly cupped."""
    o = [(0, -w * .30, 0), (0, w * .30, 0), (ln * .30, w * .5, .05), (ln * .72, w * .42, .08), (ln, w * .02, .006), (ln * .78, -w * .36, .08), (ln * .34, -w * .5, .06)]
    m = prism(fillet(o, 2, True), th, th * .45, 1)
    m = m + tube([(ln * q, w * (.02 - .02 * q), th * .5) for q in (0, .3, .6, .92)], [w * .075, w * .065, w * .05, w * .02], 5)
    m.warp(lambda x, y, z: (x, y, z - curve * (x / ln) ** 2 * ln * .5 - (y / w) ** 2 * w * .25))
    return m


def bat():
    k = Kind("bat")
    S = Surf([(p[0], p[1] + .33) for p in [(max(math.cos(math.radians(a)), 0) ** .86 * .245, math.sin(math.radians(a)) * .235) for a in range(-90, 91, 10)]], 2.5, 1, .92)
    top = ball(1, 30, 16, 2.5, ev=2.3).scale(.245, .235, .225).move(0, .33, 0)
    top.mat("copper").mat_where("maroon", lambda c: c[1] < .215)
    band = turn([(.21, .195), (.243, .198, .01), (.247, .228, .01), (.22, .236)], 30, 2.5, 1, .92, n=2).mat("steel_light")
    cap = turn([(.20, .465), (.232, .468, .012)] + dome(.226, .478, .115, 2.2, 7), 28, 2.4, 1, .92, n=2, e_top=2.0).mat("maroon")
    visor = patch(S, 0, .345, .36, .165, .010, 11, 4).mat("screen_bat")
    fr = frame(S, 0, .345, .375, .18, .017, .006, n=32, seg=5).mat("brass")
    ear = prism(spline([(0, 0, 0), (.052, .02, 0), (.045, .11, 0), (.055, .20, 0), (-.01, .13, 0), (-.05, .03, 0)], 16, True), .045, .02, 2, 0)
    earin = prism(spline([(0, .02, 0), (.03, .035, 0), (.03, .10, 0), (.036, .15, 0), (-.0, .10, 0), (-.025, .04, 0)], 12, True), .02, .008, 1, 0).move(0, 0, .018)
    fang = turn([(0, 0), (.016, .045, .006), (0, .055)], 7, n=1).rx(180).move(.05, .215, .195).mat("bone")
    bolts = M([], [])
    for a in (-70, 70):
        p, n = S.side(a, .27)
        bolts = bolts + rivet(.02, .7, 8).stick(p, n).mat("brass")
    k.part("body", (0, .33, 0), top + band + cap + fr + fang.both() + bolts)
    k.part("face", (0, .345, .215), visor, "body")
    for sx, nm in ((-1, "l"), (1, "r")):
        e = ear.copy().rz(-14).move(.115, .53, 0).mat("maroon") + earin.copy().rz(-14).move(.115, .53, 0).mat("copper")
        k.part("ear_" + nm, (sx * .115, .545, 0), e if sx > 0 else e.mx(), "body")
        # wing: shoulder ball, arm strut, plates; elbow; fan of steel feathers
        sh = (.215, .385, -.05)
        el = (.455, .50, -.06)
        w = ball(.045, 12, 8).move(*sh).mat("brass") + rod(sh, el, .024, 8).mat("steel_dark")
        for i, (a, ln, t) in enumerate([(-80, .24, .22), (-68, .30, .52), (-56, .35, .84)]):
            q = feather(ln, .125)
            p = [sh[j] + (el[j] - sh[j]) * t for j in range(3)]
            w = w + q.rz(a).move(p[0], p[1], p[2] - .008 * i).mat("feather")
        o = ball(.036, 10, 8).move(*el).mat("brass") + rod(el, (.60, .515, -.06), .02, 8).mat("steel_dark")
        for i, (a, ln, t) in enumerate([(-46, .37, .1), (-30, .40, .4), (-13, .40, .7), (4, .34, 1.0)]):
            q = feather(ln, .125)
            o = o + q.rz(a).move(el[0] + .13 * t, el[1] + .015 * t, -.066 - .008 * i).mat("feather")
        if sx < 0:
            w, o = w.mx(), o.mx()
        k.part("wing_" + nm, (sx * sh[0], sh[1], sh[2]), w, "body", casts=False)
        k.part("tip_" + nm, (sx * el[0], el[1], el[2]), o, "wing_" + nm, casts=False)
        f = tube(spline([(.07, .125, .02), (.075, .07, .03), (.085, .045, .06)], 6), .013, 6).mat("steel_dark")
        for dx in (-.022, .0, .022):
            f = f + turn([(.011, 0), (0, .045)], 6).rx(90).move(.083 + dx, .042, .055).mat("steel_light")
        k.part("foot_" + nm, (sx * .07, .125, .02), f if sx > 0 else f.mx(), "body")
    return k


# ------------------------------------------------------------------ ghost

def ghost():
    k = Kind("ghost", ao=.3)
    p = [(.40, -.02), (.385, .06), (.365, .16), (.345, .27), (.335, .38), (.33, .50), (.328, .62)]
    p = [(q[0], q[1]) for q in p] + [(q[0], q[1]) for q in dome(.328, .68, .38, 2.15, 9)]
    # even rows for the wavy hem
    rows = spline([(q[0], q[1], 0) for q in p], 30)
    rows[-1][0] = 0.0
    m = turn([(max(q[0], 0), q[1]) for q in rows], 40, uv=True, sz=.86)
    y0, y1 = m.v[:, 1].min(), m.v[:, 1].max()
    m.uv = np.stack([m.uv[:, 0], (m.v[:, 1] - y0) / (y1 - y0)], 1)
    a = np.arctan2(m.v[:, 2], m.v[:, 0])
    kk = np.clip(1 - m.uv[:, 1] / .5, 0, 1)
    r = 1 + (np.cos(a * 7) * .10 + np.cos(a * 3 + 1) * .05) * kk
    m.v[:, 0] *= r
    m.v[:, 2] *= r
    m.v[:, 1] += np.cos(a * 7) * .05 * kk ** 2
    k.part("body", (0, .5, 0), m.mat("ghost"), casts=False, ao=False)
    k.parts[-1]["mesh"].v[:, 1] += 0.02
    S = Surf([(max(q[0], 0), q[1] + .02) for q in rows], 2.0, 1, .86)
    for sx, nm in ((-1, "l"), (1, "r")):
        s = ball(1, 18, 10).scale(.062, .098, .035)
        c = S.at(sx * .135, .735, -.012)
        s = s.stick(c, S.n(sx * .135, .735)).mat("ghost_dark")
        k.part("eye_" + nm, tuple(c), s, "body", ao=False)
        g = ball(1, 12, 8).scale(.026, .040, .022)
        c2 = S.at(sx * .135, .735, .012)
        k.part("pupil_" + nm, tuple(c2), g.stick(c2, S.n(sx * .135, .735)).mat("glow_ghost"), "body", ao=False)
        arm = turn([(0, -.04), (.075, -.02), (.082, .05), (.070, .12), (.045, .19), (.018, .235), (0, .245)], 14, uv=True)
        arm.uv = np.stack([arm.uv[:, 0], 0.55 + .45 * arm.uv[:, 1]], 1)
        arm.rz(-58).ry(-30).move(.285, .47, .10)
        k.part("arm_" + nm, (sx * .285, .47, .10), (arm if sx > 0 else arm.mx()).mat("ghost"), "body", ao=False)
    c = S.at(0, .575, -.008)
    k.part("mouth", tuple(c), ball(1, 16, 10).scale(.042, .052, .03).move(*c).mat("ghost_dark"), "body", ao=False)
    return k


# ------------------------------------------------------------------ thwomp

def thwomp():
    k = Kind("thwomp", wear=(7, 26), ao=.5)
    W, H, D = 1.72, 1.78, 1.36
    core = box(W - .20, H - .20, D - .16, .07, 1, 5).move(0, H / 2, 0)
    core.mat("block")
    fr = M([], [])
    t = .19
    a, b, c = W / 2 - t / 2, H / 2 - t / 2, D / 2 - t / 2
    for sy in (-1, 1):
        for sz in (-1, 1):
            fr = fr + box(W - .1, t, t, .045, 1).move(0, H / 2 + sy * b, sz * c)
    for sx in (-1, 1):
        for sz in (-1, 1):
            fr = fr + box(t, H - .1, t, .045, 1).move(sx * a, H / 2, sz * c)
        for sy in (-1, 1):
            fr = fr + box(t, t, D - .1, .045, 1).move(sx * a, H / 2 + sy * b, 0)
    fr.mat("block_frame")
    corner = M([], [])
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                corner = corner + box(.33, .33, .26, .06, 1).move(sx * (W / 2 - .145), H / 2 + sy * (H / 2 - .145), sz * (D / 2 - .105)).mat("block_frame")
            corner = corner + rivet(.082, .62, 14).move(sx * (W / 2 - .15), H / 2 + sy * (H / 2 - .15), D / 2 + .024).mat("block_rivet")
    # small studs along the frame
    for sx in (-1, 1):
        for y in (.62, .89, 1.16):
            corner = corner + rivet(.032, .6, 8).move(sx * a, y, D / 2).mat("block_rivet")
    for x in (-.34, 0, .34):
        for y in (t / 2, H - t / 2):
            corner = corner + rivet(.032, .6, 8).move(x, y, D / 2).mat("block_rivet")
    z = D / 2 - .08
    # sunken eye sockets with a hard rim
    sock = box(.30, .25, .06, .03, 2).move(.27, 1.05, z).mat("dark") + \
        tube([(p[0] + .27, p[1] + 1.05, z + .025) for p in spline([(-.15, -.125, 0), (.15, -.125, 0), (.15, .125, 0), (-.15, .125, 0)], 1, True)] if False else
             [(.27 + math.copysign(abs(math.cos(q)) ** .4, math.cos(q)) * .158, 1.05 + math.copysign(abs(math.sin(q)) ** .4, math.sin(q)) * .132, z + .02) for q in np.linspace(0, 2 * math.pi, 28, endpoint=False)], .024, 6, closed=True, up=(0, 0, 1)).mat("block_frame")
    k.part("body", (0, 0, 0), core + fr + corner + sock.both())
    for sx, nm in ((-1, "l"), (1, "r")):
        e = box(.13, .15, .05, .024, 2).move(sx * .25, 1.03, z + .035).mat("block_eye")
        k.part("eye_" + nm, (sx * .25, 1.03, z + .035), e, "body")
        o = [(-.20, -.055), (.17, -.075), (.215, .01), (.19, .075), (-.17, .065), (-.215, .02)]
        br = prism(fillet([(q[0], q[1], .03) for q in o], 2, True), .16, .035, 2).mat("block_frame")
        k.part("brow_" + nm, (sx * .27, 1.235, z + .06), (br if sx > 0 else br.mx()).move(sx * .27, 1.235, z + .06), "body")
    # calm mouth: a grumpy slot, a few teeth
    def slot(w, h, n=26, sag=0.0):
        o = []
        for q in np.linspace(0, 2 * math.pi, n, endpoint=False):
            x = math.copysign(abs(math.cos(q)) ** .5, math.cos(q)) * w / 2
            o.append((x, math.copysign(abs(math.sin(q)) ** .55, math.sin(q)) * h / 2 - sag * (x / w * 2) ** 2))
        return o
    m = prism(slot(.56, .135, sag=.06), .05, .015, 1).mat("dark")
    m = m + tube([(q[0] * 1.05, q[1] * 1.12, .02) for q in slot(.56, .15, 30, .06)], .026, 6, closed=True, up=(0, 0, 1)).mat("block_frame")
    for i in range(4):
        x = (i - 1.5) * .118
        m = m + box(.104, .062, .06, .016, 1).move(x, .012 - .06 * (x / .28) ** 2, .022).mat("bone")
    k.part("calm", (0, .60, z), m.move(0, .60, z), "body", casts=False)
    g = prism(slot(.86, .40, 30, -.03), .05, .015, 1).mat("dark")
    g = g + tube([(q[0] * 1.03, q[1] * 1.05, .02) for q in slot(.86, .41, 34, -.03)], .034, 6, closed=True, up=(0, 0, 1)).mat("block_frame")
    for i in range(6):
        x = (i - 2.5) * .134
        q = 1 - .30 * (abs(x) / .40) ** 3
        g = g + box(.122, .155 * q, .10, .026, 1).move(x, .083 * q + .03 * (x / .43) ** 2, .03).mat("bone")
        g = g + box(.122, .155 * q, .10, .026, 1).move(x, -.083 * q + .03 * (x / .43) ** 2, .03).mat("bone")
    k.part("grit", (0, .58, z), g.move(0, .58, z), "body", casts=False)
    # winter dress: snow on the head and icicles under the frame (only shown in the snow theme)
    sn = box(W * .98, .16, D * .98, .075, 1, 9).move(0, H + .02, 0)
    rough(sn, .035, 5.0, 4)
    drip = M([], [])
    rnd = random.Random(5)
    for i in range(9):
        x = -W / 2 + .12 + i * (W - .24) / 8
        ln = rnd.uniform(.10, .26)
        drip = drip + turn([(0, 0), (.022, ln * .5), (.05, ln, .01), (0, ln + .02)], 8).move(x, H - .17 - ln, D / 2 + .012).mat("ice")
    k.part("winter", (0, H, 0), sn.mat("snow") + drip, "body", casts=False, ao=False)
    return k


# ------------------------------------------------------------------ spark ball, chain, post

def spark():
    k = Kind("spark")
    prof = [(math.cos(math.radians(a)) * .295 if abs(a) < 90 else 0, math.sin(math.radians(a)) * .295) for a in range(-90, 91, 10)]
    S = Surf(prof)
    b = turn(prof, 32).mat("ball_steel")
    face = M([], [])
    top = lambda x: -.055 + .30 * x * x
    bot_ = lambda x: -.175 + 1.75 * x * x
    face = face + strip(S, -.215, .215, top, bot_, .003, 14, 4).mat("dark")
    for i in range(6):
        x = (i - 2.5) * .066
        x0, x1 = x - .029, x + .029
        face = face + strip(S, x0, x1, lambda q: top(q) - .010, lambda q: max(bot_(q) + .012, -.150 + .2 * q * q) if abs(x) < .12 else bot_(q) + .02, .014, 2, 2, .016).mat("bone")
    for sx in (-1, 1):
        lo = lambda x: .015
        e = strip(S, .055, .185, lambda x: .062 + (x - .055) * .50, lambda x: .022 + .12 * (x - .12) ** 2 * 8, .004, 8, 3).mat("glow_spark")
        lid = tube([S.at(x, .068 + (x - .045) * .52, .010) for x in np.linspace(.035, .205, 7)], .020, 7).mat("steel_dark")
        q = e + lid
        face = face + (q if sx > 0 else q.mx())
    k.part("ball", (0, 0, 0), b + face)
    ring = M([], [])

    def spike(ln, r):
        c = turn([(0, -.03), (r * 1.35, -.03, .008), (r * 1.35, .022, .010), (r, .028), (r * .55, ln * .55), (0.006, ln), (0, ln + .004)], 9, n=1)
        return c.rx(90)
    for i in range(8):
        a = i * math.pi / 4
        d = np.array([math.cos(a), math.sin(a), 0])
        ring = ring + spike(.155 if i % 2 == 0 else .115, .055 if i % 2 == 0 else .044).stick(d * .29, d).mat("spike")
    for zz, n, off in ((-.60, 6, .3), (.62, 5, math.pi / 2)):
        for i in range(n):
            a = off + i * 2 * math.pi / n
            q = math.sqrt(1 - zz * zz)
            d = np.array([math.cos(a) * q, math.sin(a) * q, zz])
            if zz > 0 and i != 0:
                continue
            ring = ring + spike(.11, .042).stick(d * .29, d).mat("spike")
    band = turn([(.27, -.045), (.306, -.042, .010), (.306, .042, .010), (.27, .045)], 36, n=2).rx(90).mat("steel_dark")
    k.part("spikes", (0, 0, 0), ring + band)
    # one chain link: long axis x, ready to be repeated every 0.27
    c = Kind("chain_link")
    path = []
    L, R, r = .20, .075, .030
    for i in range(9):
        a = -math.pi / 2 + math.pi * i / 8
        path.append((L / 2 + math.cos(a) * R, math.sin(a) * R, 0))
    for i in range(9):
        a = math.pi / 2 + math.pi * i / 8
        path.append((-L / 2 + math.cos(a) * R, math.sin(a) * R, 0))
    c.part("link", (0, 0, 0), tube(path, r, 9, closed=True, up=(0, 0, 1)).mat("chain"))
    p = Kind("chain_post", wear=(9, 34))
    hub = turn([(0, -.17), (.15, -.17, .03), (.17, -.08, .02), (.17, .08, .02), (.13, .17, .03), (0, .18)], 24, n=2).rx(90).mat("steel_dark")
    cap = turn([(.0, .17), (.085, .17), (.085, .20, .02), (0, .215)], 6, n=2).rx(90).mat("brass")
    ring2 = torus(.185, .032, 26, 8).mat("steel_light")
    for i in range(6):
        a = i * math.pi / 3 + .5
        ring2 = ring2 + rivet(.02).move(math.cos(a) * .125, math.sin(a) * .125, .155).mat("steel_light")
    p.part("hub", (0, 0, 0), hub + cap + ring2)
    return k


# ------------------------------------------------------------------ icicle, jet, arc

def icicle():
    k = Kind("icicle", ao=.25)
    def spike(ln, r, seed, seg=11):
        prof = []
        rows = 12
        for i in range(rows + 1):
            t = i / rows
            prof.append((r * t ** .72 * (1 + .10 * math.sin(t * 17 + seed)), ln * t))
        prof[0] = (0, 0)
        prof.append((0, ln + .01))
        m = turn(prof, seg, 2.2)
        rough(m, r * .10, 9.0, seed)
        return m
    m = spike(.80, .155, 1, 14).mat("ice_clear")
    m = m + spike(.36, .070, 4, 9).rz(4).move(.145, .43, .03).mat("ice_clear")
    m = m + spike(.26, .060, 7, 9).rz(-6).move(-.150, .53, .02).mat("ice_clear")
    m = m + spike(.22, .055, 9, 8).move(.03, .56, .13).mat("ice_clear")
    m.v[:, :] -= 0
    cap = ball(1, 20, 10, 2.2).scale(.245, .075, .20).move(0, .80, 0)
    rough(cap, .028, 9.0, 3)
    m = m + cap.mat("snow")
    m.v[:, 0] -= m.v[np.argmin(m.v[:, 1]), 0]
    m.v[:, 1] -= m.v[:, 1].min()
    k.part("ice", (0, .82, 0), m)
    return k


def jet():
    k = Kind("jet", wear=(9, 34))
    base = turn([(0, 0), (.36, 0, .01), (.36, .07, .018), (.29, .095, .02), (.26, .20, .03), (.215, .235, .01)], 8 * 4, 8, n=2, phase=0).mat("iron")
    base = turn([(0, 0), (.36, 0, .01), (.36, .07, .018), (.285, .095, .02), (.255, .19, .03), (.20, .22)], 32, 2.0, n=2).mat("iron")
    noz = turn([(.215, .19), (.235, .20, .012), (.250, .325, .018), (.225, .350, .014), (.175, .345, .014), (.155, .24), (0, .225)], 32, n=2).mat("iron")
    noz.mat_where("soot", lambda c: math.hypot(c[0], c[2]) < .165)
    fins = M([], [])
    for i in range(6):
        f = prism(fillet([(0, 0, .0), (.135, 0, .02), (.12, .035, .02), (.025, .155, .03), (0, .16, 0)], 2, True), .05, .012, 1)
        fins = fins + f.move(.222, .075, 0).ry(i * 60 + 30).mat("iron_dark")
    bolts = M([], [])
    for i in range(6):
        a = i * math.pi / 3
        bolts = bolts + rivet(.026, .7, 6).rx(-90).move(math.cos(a) * .322, .075, math.sin(a) * .322).mat("steel_light")
    k.part("base", (0, 0, 0), base + noz + fins + bolts)
    ring = (torus(.200, .017, 28, 7).rx(90).move(0, .350, 0) + torus(.252, .012, 28, 6).rx(90).move(0, .262, 0)).mat("glow_heat")
    bars = M([], [])
    for i in range(5):
        x = (i - 2) * .062
        ln = math.sqrt(max(.17 ** 2 - x * x, 0))
        bars = bars + rod((x, .300, -ln), (x, .300, ln), .012, 6).mat("glow_heat")
    core = turn([(0, .252), (.15, .252)], 20).flip().face_to((0, 1, 0)).mat("glow_heat")
    k.part("ring", (0, .3, 0), ring + bars + core, ao=False, casts=False)
    return k


def arc():
    k = Kind("arc", wear=(9, 34))
    post = turn([(0, 0), (.20, 0, .02), (.20, .10, .02), (.145, .14, .02), (.13, .34, .02), (.085, .37)], 24, n=2).mat("iron")
    for i in range(4):
        a = i * math.pi / 2 + .78
        post = post + rivet(.022, .7, 6).rx(-90).move(math.cos(a) * .17, .105, math.sin(a) * .17).mat("steel_light")
    ins = [(.06, .36)]
    for i in range(5):     # white ceramic discs
        y = .38 + i * .075
        ins += [(.062, y), (.118, y + .018, .012), (.118, y + .040, .012), (.062, y + .055)]
    ins += [(.06, .78)]
    cer = turn(ins, 22, n=2).mat("ceramic")
    mast = rod((0, .74, 0), (0, 2.1, 0), .058, 14, .1).mat("steel_dark")
    coil = tube([(math.cos(i * .5236) * .088, .86 + i * .0083, math.sin(i * .5236) * .088) for i in range(127)], .0215, 5).mat("copper_wire")
    capz = turn([(.05, 1.93), (.125, 1.95, .02), (.125, 1.99, .02), (.06, 2.03)], 22, n=2).mat("brass") + turn([(.05, .79), (.125, .80, .02), (.125, .84, .02), (.06, .86)], 22, n=2).mat("brass")
    tor = torus(.135, .050, 26, 10).rx(90).move(0, 2.13, 0).mat("steel_light")
    cage = M([], [])
    for i in range(3):
        a = i * 2 * math.pi / 3 + .5
        cage = cage + tube(spline([(math.cos(a) * .10, 2.12, math.sin(a) * .10), (math.cos(a) * .15, 2.27, math.sin(a) * .15), (math.cos(a) * .10, 2.43, math.sin(a) * .10), (0, 2.485, 0)], 8), .013, 6).mat("brass")
    st = post + cer + mast + coil + capz + tor + cage
    k.part("post_l", (-.475, 0, 0), st.copy().move(-.475))
    k.part("post_r", (.475, 0, 0), st.copy().ry(180).move(.475))
    for sx, nm in ((-1, "l"), (1, "r")):
        k.part("bulb_" + nm, (sx * .475, 2.30, 0), ball(.115, 18, 12).move(sx * .475, 2.30, 0).mat("glass_tip"), "post_" + nm, ao=False, casts=False)
        k.part("tip_" + nm, (sx * .475, 2.30, 0), ball(.055, 12, 8).move(sx * .475, 2.30, 0).mat("glow_arc"), "post_" + nm, ao=False, casts=False)
    return k


if __name__ == "__main__":
    for fn in (bot, bigbot, drillbot, shooter, bat, ghost, thwomp, spark, icicle, jet, arc):
        fn()
    export(os.path.join(HERE, "..", "models", "foes.glb"))
