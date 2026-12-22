"""Models of the four bosses -> models/bosses.glb
Run:  blender --background --factory-startup --python make_bosses.py"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from foe_kit import *            # noqa
from make_foes import boot, feather   # noqa


def bolts_round(surf, y, angles, r=.03, mat="steel_dark"):
    m = M([], [])
    for a in angles:
        p, n = surf.side(a, y)
        m = m + rivet(r, .7, 7).stick(p, n).mat(mat)
    return m


def fist(s=1.0, glove="leather_tan"):
    """A big blocky fist, knuckles toward +z, thumb toward -x."""
    m = box(.36, .34, .30, .10, 2).mat(glove)
    for i in range(4):
        m = m + box(.095, .19, .20, .042, 1).move(-.141 + i * .094, .035, .165).mat(glove)
    th = box(.12, .20, .13, .05, 1).rz(28).rx(-12).move(-.20, .02, .10).mat(glove)
    return (m + th).scale(s)


# ------------------------------------------------------------------ Captain Clank

def clank():
    k = Kind("clank", wear=(4.5, 17), ao=.9)
    hp = [(0, .32), (.62, .32, .10), (.82, .52, .14), (.86, .90, .10), (.86, 1.30)]
    S = Surf(hp, 3.2, 1, .84)
    hull = turn(hp, 40, 3.2, 1, .84).mat("steel")
    rib = M([], [])
    for a in (-90, -62, 62, 90, 135, 180, 225):
        pts = [S.side(a, y, .0)[0] for y in (.60, .80, 1.0, 1.28)]
        rib = rib + tube(pts, .035, 6).mat("steel_dark")
    FS = Surf([(.93, 1.2), (.93, 1.5)], 3.2, 1, .84)
    flange = turn([(.80, 1.275), (.925, 1.285, .03), (.925, 1.385, .03), (.82, 1.40)], 40, 3.2, 1, .84, n=2).mat("brass")
    fb = bolts_round(FS, 1.335, (-80, -60, -40, 40, 60, 80, 110, 145, 180, 215, 250), .03, "steel_light")
    shp = [(.84, 1.37), (.885, 1.39, .02), (.885, 1.47), (.862, 1.478), (.862, 1.492), (.885, 1.50)] + dome(.885, 1.53, .46, 2.9, 9)
    D = Surf(shp, 3.0, 1, .84, e_top=2.4)
    shell = turn(shp, 40, 3.0, 1, .84, n=2, e_top=2.4)
    dents(shell, [(.72, 1.66, .45), (-.80, 1.62, .2), (.35, 1.93, .5), (-.3, 1.8, .66)], .06, .20)
    shell.mat("cyan")
    # a welded repair plate
    pl = patch(D, .47, 1.68, .36, .24, .022, 5, 4, 6, .04).mat("cyan_dark")
    for x, y in ((.33, 1.60), (.61, 1.60), (.33, 1.77), (.60, 1.76)):
        pl = pl + rivet(.022, .7, 7).stick(D.at(x, y, .022), D.n(x, y)).mat("steel_light")
    band = patch(S, 0, 1.085, 1.34, .37, .012, 14, 5, 6).mat("dark")
    bf = frame(S, 0, 1.085, 1.37, .40, .034, .008, n=44, k=6, seg=6).mat("steel_light")
    port = torus(.155, .032, 20, 7).mat("brass") + disc(.145, .03, 18, 2).mat("glow_port")
    ports = M([], [])
    for y, z in ((.86, .12),):
        q = port.copy().ry(90).move(.865, y, z)
        ports = ports + q
        for i in range(6):
            a = i * math.pi / 3
            ports = ports + rivet(.018, .7, 6).ry(90).move(.89, y + math.sin(a) * .155, z + math.cos(a) * .155).mat("steel_dark")
    # sockets for shoulders
    sh = rod((.80, 1.14, 0), (.95, 1.14, 0), .20, 18, .15).mat("steel_dark")
    k.part("body", (0, .46, 0), hull + rib + flange + fb + shell + pl + band + bf + (ports + sh).both())
    # the monocle: a great brass eye, and a small tired one
    e1 = S.at(.29, 1.09, .0)
    ring = turn([(.25, -.10), (.275, .06, .03), (.235, .125, .03), (.205, .10, .015), (.195, .02)], 28, n=2).rx(90).mat("brass")
    for i in range(8):
        a = i * math.pi / 4
        ring = ring + rivet(.017, .8, 6).move(math.cos(a) * .247, math.sin(a) * .247, .095).mat("steel_dark")
    chain = M([], [])
    path = spline([(.50, 1.02, .79), (.62, .84, .80), (.74, .78, .72), (.82, .95, .56)], 11)
    for i, p in enumerate(path):
        chain = chain + ball(.022, 6, 4).move(*p).mat("brass")
    k.part("monocle", tuple(e1), ring.move(*e1) + chain, "body")
    k.part("eye", tuple(e1 + [0, 0, .05]), disc(.207, .08, 24, 4).move(e1[0], e1[1], e1[2] + .045).mat("lens_big"), "body")
    e2 = S.at(-.34, 1.075, .0)
    ring2 = turn([(.14, -.06), (.15, .03, .015), (.115, .055, .012), (.108, .01)], 20, n=2).rx(90).mat("steel_light")
    k.part("eye2", tuple(e2 + [0, 0, .02]), disc(.113, .045, 18, 3).move(e2[0], e2[1], e2[2] + .015).mat("lens_big") + M([], []), "body")
    k.part("ring2", tuple(e2), ring2.move(*e2), "body")
    for sx, nm, cx in ((-1, "l", -.34), (1, "r", .30)):
        o = [(-.30, -.02, .03), (.30, -.07, .03), (.33, .07, .04), (.05, .135, .05), (-.31, .11, .04)]
        b = prism(fillet(o, 2, True), .20, .045, 2).mat("cyan_dark")
        b.warp(lambda x, y, z: (x, y, z - (x * .5) ** 2 * 1.1))
        b = b + rivet(.026, .7, 7).move(-.2, .04, .085).mat("steel_light") + rivet(.026, .7, 7).move(.18, .035, .08).mat("steel_light")
        if sx > 0:
            b = b.mx()
        p = S.at(cx, 1.30, .06)
        k.part("brow_" + nm, tuple(p), b.move(*p), "body")
    # jaw
    jaw = box(1.52, .40, .52, .11, 2, 3)
    jaw.warp(lambda x, y, z: (x * (1 - .06 * (y < 0)), y + .07 * np.abs(x / .76) ** 2 * (y > 0), z - x * x * .26 + (y < 0) * .05))
    jaw.move(0, .66, .74).mat("steel")
    trim = tube(spline([(-.72, .875, .80), (-.40, .845, .965), (0, .835, 1.01), (.40, .845, .965), (.72, .875, .80)], 14), .034, 7).mat("brass")
    chin = box(.52, .20, .10, .04, 2).move(0, .60, 1.02).mat("cyan")
    for i in range(3):
        chin = chin + box(.40, .022, .03, .01, 1).move(0, .55 + i * .05, 1.07).mat("dark")
    teeth = M([], [])
    for i in range(6):
        x = (i - 2.5) * .215
        big = i in (0, 5)
        c = turn([(0, 0), (.085, 0, .015), (.070 if not big else .05, .13 if not big else .22, .025), (0, .145 if not big else .26)], 9, 3, 1, .72, n=1)
        teeth = teeth + c.move(x, .855 + .05 * (x / .6) ** 2, .885 - x * x * .28).mat("brass" if i == 3 else "bone")
    hinge = rod((.80, .74, .18), (.93, .74, .18), .13, 16, .2).mat("steel_dark") + rod((.92, .74, .18), (.96, .74, .18), .065, 6, .2).mat("brass")
    side = tube([(.84, .74, .18), (.80, .72, .45), (.70, .70, .66)], .075, 8).mat("steel_dark")
    k.part("jaw", (0, .74, .18), jaw + trim + chin + teeth + (hinge + side).both(), "body")
    # captain's hat, a size too small and worn at an angle
    hx, hy, hz = .10, 1.94, .02
    bandh = turn([(.0, -.04), (.40, -.04, .02), (.415, .12, .02), (0, .14)], 30, sz=.92, n=2).mat("navy")
    braid = turn([(.40, -.025), (.422, -.02, .006), (.424, .012, .006), (.40, .016)], 30, sz=.92, n=1).mat("brass")
    crown = turn([(.40, .10), (.44, .13, .03), (.60, .285, .07), (.52, .37, .06), (0, .355)], 34, sz=.94, n=3).mat("white_cloth")
    crown.warp(lambda x, y, z: (x, y + .10 * np.clip(z / .5, -.6, 1) * (y > .16), z))
    piping = turn([(.585, .262), (.612, .272, .01), (.612, .298, .01), (.585, .305)], 34, sz=.94, n=1).mat("navy")
    piping.warp(lambda x, y, z: (x, y + .10 * np.clip(z / .5, -.6, 1), z))
    vis = []
    vz = 9
    v, f = [], []
    for j in range(5):
        for i in range(vz * 2 + 1):
            a = math.radians(-78 + 156 * i / (vz * 2))
            r = .40 + .25 * j / 4 * (math.cos(a) ** .6 if math.cos(a) > 0 else 0)
            v.append((math.sin(a) * r, -.03 - .11 * (j / 4) ** 1.2 * max(math.cos(a), 0), math.cos(a) * r * .95))
    w = vz * 2 + 1
    for j in range(4):
        for i in range(vz * 2):
            q = j * w + i
            f.append((q, q + w, q + w + 1, q + 1))
    top = M(v, f).face_to((0, 1, .2))
    low = top.copy().flip().move(0, -.022, 0)
    edge = tube([v[4 * w + i] for i in range(w)], .016, 5).move(0, -.01, 0)
    visor = (top + low + edge).mat("patent")
    badge = prism(fillet([(math.cos(math.pi / 2 + i * math.pi / 5) * (.105 if i % 2 == 0 else .062), math.sin(math.pi / 2 + i * math.pi / 5) * (.105 if i % 2 == 0 else .062), .01) for i in range(10)], 1, True), .035, .012, 1)
    badge = (badge.rx(-14).move(0, .185, .47) + torus(.115, .016, 18, 6).rx(-14).move(0, .185, .455)).mat("brass")
    wing = prism(fillet([(.10, .0, 0), (.25, .055, .02), (.27, .02, .01), (.20, -.02, .01), (.10, -.05, 0)], 2, True), .025, .008, 1).rx(-14).move(0, .18, .445).mat("brass")
    wing.warp(lambda x, y, z: (x, y, z - x * x * .55))
    btn = rivet(.03, .8, 8).ry(70).move(.395, .04, .13).mat("brass")
    hat = bandh + braid + crown + piping + visor + badge + wing.both() + btn.both()
    k.part("hat", (hx, hy, hz), hat.rx(6).move(hx, hy, hz), "body")
    # steamboat stacks
    for sx, nm in ((-1, "l"), (1, "r")):
        st = turn([(.10, 0), (.10, .62), (.15, .66, .02), (.15, .72, .02), (.115, .74), (.125, .84), (.19, .95, .02), (.165, .96, .01), (.09, .82), (0, .80)], 16, n=2)
        st.mat("steel_dark").mat_where("red_paint", lambda c: .16 < c[1] < .60).mat_where("brass", lambda c: .64 < c[1] < .73).mat_where("soot", lambda c: c[1] > .76 and math.hypot(c[0], c[2]) < .15)
        elbow = tube(spline([(0, .02, 0), (0, -.10, .02), (0, -.17, .14)], 5), .10, 14).mat("steel_dark")
        st = (st + elbow).rx(-8).rz(-sx * 7).move(sx * .52, 1.42, -.84)
        k.part("stack_" + nm, (sx * .52, 1.30, -.80), st, "body")
        # arms
        s0 = (sx * 1.00, 1.14, 0)
        pad = ball(1, 20, 12, 2.3).scale(.27, .22, .29).move(1.02, 1.25, 0)
        pad.mat("cyan")
        rim = torus(.275, .030, 24, 6).rx(90).scale(1, 1, 1.05).move(1.02, 1.205, 0).mat("brass")
        fr = M([], [])
        for i in range(9):     # epaulette fringe
            a = math.radians(-70 + i * 17.5)
            fr = fr + rod((1.02 + math.cos(a) * .285, 1.20, math.sin(a) * .30), (1.02 + math.cos(a) * .305, 1.075, math.sin(a) * .32), .026, 5).mat("brass")
        epa = ball(1, 14, 8, 2.6).scale(.17, .05, .16).move(.98, 1.455, 0).mat("brass")
        arm = pad + rim + fr + epa + rod((1.03, 1.12, 0), (1.10, .80, .07), .092, 12, .1).mat("steel_dark")
        for q in (.3, .55, .8):
            arm = arm + torus(.10, .02, 12, 5).stick((1.03 + .07 * q, 1.12 - .32 * q, .07 * q), (.07, -.32, .07)).mat("steel_light")
        el = (1.10, .78, .07)
        fore = ball(.135, 14, 10).move(*el).mat("brass")
        fa = turn([(0, 0), (.13, 0, .02), (.215, .10, .04), (.225, .36, .03), (.17, .42, .02), (0, .43)], 20, 2.6, n=2)
        fa.mat("cyan").mat_where("steel", lambda c: c[1] < .10)
        cuff = turn([(.20, .30), (.248, .31, .015), (.248, .375, .015), (.20, .385)], 20, 2.6, n=2).mat("brass")
        fa = (fa + cuff).rx(90)
        hand = fist(1.12, "steel").move(0, .0, .56)
        kn = M([], [])
        for i in range(4):
            kn = kn + rivet(.034, .8, 7).move((-.141 + i * .094) * 1.12, .09, .80).mat("brass")
        grp = (fa + hand + kn).rx(26).move(*el)
        if sx < 0:
            arm, fore, grp = arm.mx(), fore.mx(), grp.mx()
        k.part("arm_" + nm, s0, arm, "body")
        k.part("fore_" + nm, (sx * el[0], el[1], el[2]), fore + grp, "arm_" + nm)
        leg = rod((0, .56, 0), (0, .20, 0), .16, 16, .1).mat("steel_dark")
        for y in (.32, .41):
            leg = leg + torus(.165, .03, 16, 5).rx(90).move(0, y, 0).mat("steel_light")
        cuffb = turn([(.17, .24), (.25, .25, .02), (.25, .33, .02), (.17, .34)], 20, 2.6, n=2).mat("brass")
        b = boot(.56, .30, .84, "navy_paint", "dark").move(0, 0, .06)
        cap = box(.50, .20, .22, .08, 2).move(0, .125, .40).mat("brass")
        k.part("leg_" + nm, (sx * .44, .48, 0), (leg + cuffb + b + cap).move(sx * .44, 0, 0))
    return k


# ------------------------------------------------------------------ The Drill Sergeant

def drill_boss():
    k = Kind("drill_boss", wear=(4.5, 17), ao=.9)
    # chassis and tracks
    ch = box(1.10, .42, 1.10, .08, 2).move(0, .42, 0).mat("steel_dark")
    plate = box(.86, .30, .12, .04, 2).rx(-18).move(0, .40, .58).mat("hazard")
    turret = turn([(.50, .60), (.62, .61, .02), (.62, .69, .02), (.5, .70)], 30, n=2).mat("steel_light")
    k.part("base", (0, 0, 0), ch + plate + turret)
    for sx, nm in ((-1, "l"), (1, "r")):
        k.part("track_" + nm, (sx * .70, .28, 0), belt(1.56, .56, .40, 80, .045).move(sx * .70, 0, 0).mat("tread_big"), "base")
        g = M([], [])
        for z, r in ((-.50, .20), (-.02, .17), (.50, .20)):
            g = g + rod((.18, .28 if r > .18 else .20, z), (.225, .28 if r > .18 else .20, z), r, 18, .15).mat("steel")
            g = g + rod((.215, .28 if r > .18 else .20, z), (.255, .28 if r > .18 else .20, z), r * .42, 6, .25).mat("brass")
            for i in range(5):
                a = i * 2 * math.pi / 5 + .3
                g = g + rivet(.022, .7, 6).ry(90).move(.225, (.28 if r > .18 else .20) + math.sin(a) * r * .72, z + math.cos(a) * r * .72).mat("steel_light")
        o = [(math.cos(a) * .235 + (.50 if math.cos(a) > 0 else -.50), math.sin(a) * .235) for a in np.linspace(-math.pi / 2 + .001, 1.5 * math.pi + .001, 20, endpoint=False)]
        g = g + prism(o, .24, .02, 1).ry(90).move(.04, .28, 0).mat("steel_dark")
        fen = box(.46, .07, 1.30, .03, 1, 4).warp(lambda x, y, z: (x, y - .16 * np.clip(np.abs(z) - .35, 0, 1) ** 1.3 * 1.6, z)).move(.02, .615, 0).mat("red_paint")
        g = g + fen
        g = (g if sx > 0 else g.mx()).move(sx * .70, 0, 0)
        k.part("wheels_" + nm, (sx * .70, .28, 0), g, "base")
    bp = [(0, .66), (.60, .66, .04), (.74, .78, .10), (.80, 1.06, .20), (.76, 1.36, .15), (.62, 1.60, .1), (0, 1.68)]
    S = Surf(bp, 2.6, 1, .92)
    body = turn(bp, 40, 2.6, 1, .92)
    dents(body, [(.62, 1.42, .4), (-.74, 1.0, .35)], .05, .18)
    body.mat("red_paint")
    BS = Surf([(.775, .6), (.775, 1.0)], 2.6, 1, .92)
    beltb = turn([(.70, .755), (.772, .76, .02), (.80, .885, .02), (.74, .90)], 40, 2.6, 1, .92, n=2).mat("leather_dark")
    buck = box(.27, .20, .06, .025, 2).move(0, .825, .755).mat("brass") + box(.15, .09, .05, .015, 1).move(0, .825, .785).mat("leather_dark")
    eyeband = patch(S, 0, 1.31, 1.0, .25, .010, 12, 4, 4).mat("dark")
    nose = ball(1, 18, 12).scale(.125, .105, .13).move(0, 1.175, .80).mat("nose")
    exh = M([], [])
    e = rod((.40, 1.10, -.66), (.46, 1.62, -.80), .075, 12).mat("exhaust") + torus(.085, .028, 14, 6).stick((.46, 1.62, -.80), (.06, .52, -.14)).mat("steel_light")
    exh = e.both()
    shoulder = rod((.68, 1.10, 0), (.86, 1.10, 0), .16, 16, .2).mat("steel_dark").both()
    k.part("body", (0, .68, 0), body + beltb + buck + eyeband + nose + exh + shoulder, "base")
    for sx, nm in ((-1, "l"), (1, "r")):
        p = S.at(sx * .25, 1.30, .012)
        k.part("eye_" + nm, tuple(p), disc(.134, .06, 20, 3).move(p[0], p[1], p[2] + .01).mat("lens_big") + turn([(.127, -.03), (.158, .0, .012), (.143, .035, .01), (.127, .02)], 20, n=1).rx(90).move(*p).mat("steel_dark"), "body")
        # brows of steel wire
        br = M([], [])
        rnd = random.Random(4)
        for i in range(9):
            x = -.20 + i * .046
            br = br + tube([(x, -.055, .02), (x + .02, .0, .085), (x + .07, .045, .09), (x + .13, .055 + rnd.random() * .03, .06)], [.034, .042, .032, .008], 5).mat("bristle" if i % 3 != 1 else "bristle_dark")
        p2 = S.at(sx * .26, 1.435, .06)
        k.part("brow_" + nm, tuple(p2), (br if sx > 0 else br.mx()).move(*p2), "body")
        # moustache: a brush of curved steel bristles
        ms = M([], [])
        for i in range(13):
            q = i / 12
            a0 = (.02 + .10 * q, .055 - .09 * q, .0 + .02 * math.sin(i * 2.1))
            ln = .62 - .20 * abs(q - .35)
            path = spline([a0, (.16 + .05 * q, .035 - .13 * q, .085), (ln * .62, -.06 - .15 * q, .045), (ln * .92, -.10 - .16 * q + .06 * (1 - q), -.06), (ln * 1.04, -.02 - .20 * q + .10 * (1 - q), -.13)], 6)
            ms = ms + tube(path, [.030, .044, .046, .040, .030, .018, .005], 5).mat("bristle" if i % 3 else "bristle_dark")
        p3 = (0, 1.075, .785)
        k.part("stache_" + nm, p3, (ms if sx > 0 else ms.mx()).move(*p3), "body")
        # arms and big leather gloves
        s0 = (sx * .84, 1.10, 0)
        el = (1.12, .86, .22)
        arm = ball(.19, 16, 10).move(.88, 1.10, 0).mat("red_paint") + tube(spline([(.90, 1.08, 0), (1.06, .98, .06), el], 8), .082, 10).mat("steel_dark")
        for i in range(4):
            q = .2 + i * .2
            path = spline([(.90, 1.08, 0), (1.06, .98, .06), el], 20)
            j = int(q * 20)
            arm = arm + torus(.092, .017, 14, 5).stick(path[j], path[j + 1] - path[j - 1]).mat("steel")
        strp = torus(.192, .024, 20, 6).ry(90).move(.885, 1.10, 0).mat("brass")
        cuffg = turn([(.10, -.02), (.165, .0, .02), (.205, .16, .02), (.18, .175, .01), (.13, .10)], 18, n=2).rx(90).mat("leather_dark")
        cuffg = cuffg + turn([(.17, .055), (.192, .06, .006), (.2, .085, .006), (.18, .09)], 18, n=1).rx(90).mat("brass")
        gl = fist(1.15).move(0, .0, .30)
        grp = (cuffg.flip().flip() + gl).ry(-12).rx(-16).move(*el) + ball(.10, 12, 8).move(*el).mat("steel_dark")
        a2 = arm + strp
        k.part("arm_" + nm, s0, a2 if sx > 0 else a2.mx(), "body")
        k.part("fore_" + nm, (sx * el[0], el[1], el[2]), grp if sx > 0 else grp.mx(), "arm_" + nm)
    # shouting jaw
    jaw = box(.56, .20, .26, .075, 2, 2).warp(lambda x, y, z: (x, y, z - x * x * .5)).move(0, .955, .70).mat("steel")
    t = M([], [])
    for i in range(5):
        x = (i - 2) * .092
        t = t + box(.080, .075, .05, .016, 1).move(x, 1.055, .775 - x * x * .5).mat("bone")
    k.part("jaw", (0, 1.0, .45), jaw + t, "body")
    # medals and a whistle
    md = M([], [])
    cols = ["ribbon_red", "ribbon_blue", "ribbon_gold"]
    for i in range(3):
        x = .30 + i * .125
        md = md + box(.095, .13, .025, .008, 1).move(x, .02 + .0 * i, -.02 * i).mat(cols[i])
        if i == 1:
            star = prism(fillet([(math.cos(math.pi / 2 + j * math.pi / 5) * (.072 if j % 2 == 0 else .036), math.sin(math.pi / 2 + j * math.pi / 5) * (.072 if j % 2 == 0 else .036), .006) for j in range(10)], 1, True), .03, .01, 1)
            md = md + star.move(x, -.10, .006 - .02 * i).mat("brass")
        else:
            md = md + rod((x, -.095, -.012 - .02 * i), (x, -.095, .020 - .02 * i), .052, 14, .4).mat("brass" if i == 0 else "steel_light")
    md = md + box(.40, .028, .03, .01, 1).move(.425, .085, -.015).ry(0).mat("brass")
    md.ry(24)
    pm = S.at(.40, 1.02, .03)
    md.move(pm[0] - .40, 1.02, pm[2] + .16)
    k.part("medals", (pm[0], 1.10, pm[2]), md, "body")
    # campaign hat with the drill for a crown
    hy = 1.63
    brim = turn([(.40, .0), (.98, -.015, .0), (1.03, .0, .012), (1.03, .022, .012), (.98, .028), (.44, .045)], 44, n=2)
    brim.warp(lambda x, y, z: (x, y + .10 * (np.abs(x) / 1.0) ** 2.2 - .02 * (np.abs(z) / 1.0) ** 2, z * .98))
    brim.mat("felt")
    cr = turn([(.60, .02), (.565, .10, .05), (.52, .25, .05), (.42, .29, .03), (.36, .29)], 32, n=3)
    cr.warp(lambda x, y, z: (x * (1 - .06 * np.cos(np.arctan2(z, x) * 4)), y, z * (1 - .06 * np.cos(np.arctan2(z, x) * 4)))).mat("felt")
    hb = turn([(.55, .045), (.602, .05, .01), (.588, .12, .01), (.54, .13)], 32, n=1).mat("leather_dark")
    bd = rod((0, .10, .56), (0, .10, .615), .085, 16, .3).mat("brass") + rod((0, .10, .60), (0, .10, .625), .045, 5, .3).mat("steel_light")
    colr = turn([(.30, .25), (.445, .27, .02), (.455, .345, .02), (.36, .37)], 30, n=2).mat("hazard_ring")
    cord = tube([(math.cos(a) * .615, .135 + .012 * math.sin(a * 2), math.sin(a) * .605) for a in np.linspace(0, 2 * math.pi, 30, endpoint=False)], .016, 5, closed=True).mat("brass")
    k.part("hat", (0, hy, 0), (brim + cr + hb + bd + colr + cord).rx(5).move(0, hy, 0), "body")
    bit = drill(.385, .76, 3, 1.55, 33, 22, .30).move(0, hy + .37, 0).mat("drill_steel")
    base = turn([(0, .30), (.33, .30), (.33, .385)], 24).move(0, hy, 0).mat("steel_dark")
    k.part("bit", (0, hy + .36, 0), bit + base, "hat")
    return k


# ------------------------------------------------------------------ Blockhead the Cold

def chunk(w, h, d, seed, amt=.10, b=.08):
    """A roughly hewn stone."""
    m = box(w, h, d, b, 1, 3)
    return rough(m, amt * min(w, h, d), 2.6 / max(min(w, h, d), .2), seed)


def crystal(r, ln, sides=6, lean=0.0):
    m = turn([(0, 0), (r * .86, 0), (r, ln * .55), (r * .82, ln * .72), (0, ln)], sides, phase=.3)
    return m


def block():
    k = Kind("block", wear=(4.0, 15), ao=1.0, smooth=30)
    H = 2.89
    core = box(2.46, 2.40, 2.20, .16, 2, 7).move(0, 1.52, 0)
    rough(core, .05, 1.7, 2)
    core.mat("ice_boss")
    st = M([], [])
    n = 0
    for sx in (-1, 1):
        for sy in (0, 1):
            for sz in (-1, 1):
                n += 1
                q = chunk(.74, .66 if sy else .58, .74, n * 7, .11, .10)
                st = st + q.rz(sx * 3 * (1 if sy else -1)).move(sx * 1.10, 2.56 if sy else .36, sz * .93)
    # broken edges
    for sx in (-1, 1):
        st = st + chunk(.36, .92, .40, 31 + sx, .12, .07).move(sx * 1.24, 1.98, .98) + chunk(.40, .62, .42, 41 + sx, .12, .07).move(sx * 1.24, .90, .98)
        st = st + chunk(.34, 1.3, .36, 51 + sx, .1, .07).move(sx * 1.22, 1.45, -.98)
    st = st + chunk(1.30, .30, .44, 61, .10, .07).move(-.12, .27, .98) + chunk(1.6, .34, .5, 62, .10, .07).move(0, 2.70, -.8)
    st.mat("stone_boss")
    spikes = M([], [])
    rnd = random.Random(9)
    for i in range(13):
        x, z = rnd.uniform(-.85, .85), rnd.uniform(-.7, .85)
        ln = rnd.uniform(.20, .40)
        spikes = spikes + turn([(0, 0), (.035, ln * .5), (.085, ln, .02), (0, ln + .02)], 7).move(x, .40 - ln, z).mat("ice")
    zf = 1.10
    # deep-set eye holes in a stone mask
    for sx in (-1, 1):
        rim = tube([(sx * .52 + math.copysign(abs(math.cos(a)) ** .5, math.cos(a)) * .30, 1.72 + math.copysign(abs(math.sin(a)) ** .5, math.sin(a)) * .235, zf + .05) for a in np.linspace(0, 2 * math.pi, 18, endpoint=False)], .075, 6, closed=True, up=(0, 0, 1))
        rough(rim, .02, 4.0, 8 + sx)
        st = st + rim.mat("stone_boss")
        st = st + box(.54, .42, .06, .02, 1).move(sx * .52, 1.72, zf + .015).mat("ice_dark")
    # frost and snow lying on the head
    sn = box(1.7, .16, 1.5, .075, 1, 8).move(.05, 2.76, .05)
    rough(sn, .05, 3.0, 4)
    k.part("body", (0, 0, 0), core + st + spikes + sn.mat("snow"))
    for sx, nm in ((-1, "l"), (1, "r")):
        e = box(.25, .21, .10, .045, 2).move(sx * .49, 1.70, zf + .07).mat("boss_eye")
        k.part("eye_" + nm, (sx * .49, 1.70, zf + .07), e, "body", ao=False, casts=False)
        o = [(-.44, -.05, .04), (.36, -.12, .05), (.46, .02, .04), (.38, .16, .05), (-.36, .18, .06), (-.48, .07, .04)]
        b = prism(fillet(o, 2, True), .40, .06, 1)
        rough(b, .035, 3.5, 21 + sx)
        ic = M([], [])
        for i in range(4):
            ln = .10 + .05 * ((i * 7) % 3)
            ic = ic + turn([(0, 0), (.018, ln * .5), (.042, ln)], 6).move(-.24 + i * .16, -.08 - ln, .13).mat("ice")
        sc = box(.72, .06, .28, .028, 1, 4).move(-.02, .175, .02)
        rough(sc, .02, 5.0, 3)
        b = b.mat("stone_boss") + ic + sc.mat("snow")
        if sx < 0:
            b = b.mx()
        k.part("brow_" + nm, (sx * .52, 2.06, zf + .10), b.move(sx * .52, 2.06, zf + .10), "body")
    # calm mouth: two slabs pressed together
    m = M([], [])
    for i, (x, w) in enumerate(((-.34, .50), (.12, .40), (.46, .30))):
        m = m + chunk(w, .13, .20, 70 + i, .12, .035).move(x, .985 + .015 * (i % 2), zf + .06) + chunk(w * 1.02, .13, .22, 80 + i, .12, .035).move(x + .02, .80 - .012 * (i % 2), zf + .06)
    m.mat("stone_boss")
    m = m + box(1.12, .05, .06, .02, 1).move(0, .893, zf + .05).mat("glow_core")
    k.part("calm", (0, .9, zf), m, "body", casts=False)
    # roaring mouth: a cave full of icicles with the core's light behind them
    r = prism([(math.copysign(abs(math.cos(a)) ** .55, math.cos(a)) * .74, .88 + math.copysign(abs(math.sin(a)) ** .6, math.sin(a)) * .37) for a in np.linspace(0, 2 * math.pi, 28, endpoint=False)], .06, .02, 1).move(0, 0, zf + .02).mat("throat")
    lip = tube([(math.copysign(abs(math.cos(a)) ** .55, math.cos(a)) * .80, .88 + math.copysign(abs(math.sin(a)) ** .6, math.sin(a)) * .43, zf + .06) for a in np.linspace(0, 2 * math.pi, 26, endpoint=False)], .105, 7, closed=True, up=(0, 0, 1))
    rough(lip, .035, 3.2, 12)
    r = r + lip.mat("stone_boss")
    for i in range(7):
        x = (i - 3) * .19
        ln = [.17, .33, .22, .28, .20, .36, .18][i]
        r = r + turn([(0, 0), (.045, ln * .5), (.082, ln)], 7).move(x, 1.235 - ln - abs(x) ** 3 * .25, zf + .10).mat("fang")
        ln2 = [.13, .20, .27, .15, .24, .19, .12][i]
        r = r + turn([(.082, 0), (.045, ln2 * .5), (0, ln2)], 7).move(x + .04, .53 + abs(x) ** 3 * .25, zf + .11).mat("fang")
    k.part("roar", (0, .88, zf), r, "body", casts=False)
    # crown of ice crystals
    cr = M([], [])
    for i, (x, z, rr, ln, lz, lx) in enumerate(((-.78, .30, .17, .52, 22, 8), (-.42, .10, .22, .80, 10, -4), (.02, .22, .25, 1.02, -2, 6), (.46, .06, .21, .74, -12, -6), (.82, .28, .16, .50, -24, 8), (-.18, -.30, .20, .72, 5, -18), (.30, -.36, .18, .62, -8, -20), (-.60, .45, .10, .28, 26, 16), (.60, .48, .11, .30, -22, 18))):
        cr = cr + crystal(rr * .95, ln * .72).rx(lx).rz(lz).move(x, 2.66, z)
    k.part("crown", (0, 2.7, 0), cr.mat("ice_boss_clear"), "body")
    rnd = random.Random(2)
    for i in range(5):
        s = chunk(.34, .26, .28, 90 + i, .10, .06).mat("stone_boss") if i % 2 else crystal(.13, .40).move(0, -.2, 0).mat("ice_boss_clear")
        k.part("shard%d" % i, (0, 0, 0), s, ao=False, casts=False)
    return k


# ------------------------------------------------------------------ Baron von Flap

def flap():
    k = Kind("flap", wear=(5, 20), ao=.7)
    cy = .78
    prof = [(max(math.cos(math.radians(a)), 0) ** .88 * .56, math.sin(math.radians(a)) * .56 + cy) for a in range(-90, 91, 9)]
    S = Surf(prof, 2.3, 1, .92)
    body = turn(prof, 36, 2.3, 1, .92)
    body.mat("plum_coat").mat_where("copper", lambda c: c[1] > .74)
    # coat edge, buttons, shirt front
    hem = turn([(.53, .715), (.585, .72, .015), (.585, .765, .015), (.54, .775)], 36, 2.3, 1, .92, n=2).mat("brass")
    shirt = strip(S, -.17, .17, lambda x: .72, lambda x: .36 + abs(x) * 1.1, .012, 8, 5, .03).mat("white_cloth")
    lap = M([], [])
    lp_ = [S.at(.045 + .16 * q, .40 + .33 * q, .02) for q in np.linspace(0, 1, 7)]
    lap = tube(lp_, [.03, .04, .046, .05, .05, .046, .04], 6, flat=.5, up=(0, 0, 1)).mat("plum_dark")
    bt = M([], [])
    for i in range(3):
        for sx in (-1, 1):
            p = S.at(sx * (.27 - i * .035), .62 - i * .09, .004)
            bt = bt + rivet(.026, .8, 8).stick(p, S.n(p[0], p[1])).mat("brass")
    # cravat with a ruby
    cv = M([], [])
    for i, (x, y, w, h, a) in enumerate(((0, .60, .15, .22, 0), (-.05, .635, .13, .17, 16), (.05, .635, .13, .17, -16), (0, .665, .20, .10, 0))):
        q = ball(1, 12, 8, 2.6).scale(w / 2, h / 2, .045).rz(a)
        p = S.at(x, y, .02 + .012 * i)
        cv = cv + q.move(p[0], p[1], p[2]).mat("white_cloth")
    p = S.at(0, .67, .085)
    ruby = ball(1, 8, 5).scale(.036, .044, .03).move(*p).mat("glow_ruby") + torus(.044, .010, 14, 5).move(p[0], p[1], p[2] - .006).mat("brass")
    # brow ridge line of the copper mask and cheek plates
    seam = tube([S.at(x, .80 + .0 * x, .004) for x in np.linspace(-.42, .42, 13)], .008, 5).mat("maroon")
    nose = ball(1, 18, 10, 2.0).scale(.085, .062, .07)
    nose.warp(lambda x, y, z: (x * (1 + 3.5 * y), y, z)).move(*S.at(0, .885, .035)).mat("nose_dark")
    sock = M([], [])
    for sx in (-1, 1):
        q = S.at(sx * .20, 1.02, -.005)
        sock = sock + turn([(.135, -.05), (.168, .0, .015), (.155, .035, .012), (.13, .02)], 24, n=2).rx(90).stick(q, S.n(sx * .20, 1.02) * [1, .5, 1]).mat("maroon")
    # stand-up villain collar behind the head
    v, f, uv = [], [], []
    na, nb = 16, 5
    for j in range(nb + 1):
        for i in range(na + 1):
            a = math.radians(-128 + 256 * i / na)
            fl = 1 - abs(i / na * 2 - 1) ** 3 * .75
            h = .50 * fl * (j / nb)
            r = .565 + .20 * (j / nb) ** 1.2
            v.append((math.sin(a) * r, .74 + h, -math.cos(a) * r * .95))
            uv.append((i / na, .3 * j / nb))
    for j in range(nb):
        for i in range(na):
            q = j * (na + 1) + i
            f.append((q, q + 1, q + na + 2, q + na + 1))
    col = M(v, f, uv).face_to((0, 0, -1))
    k.part("body", (0, cy, 0), body + hem + shirt + lap.both() + bt + cv + ruby + seam + nose + sock)
    k.part("collar", (0, .76, -.2), col.mat("cape"), "body")
    # eyes with heavy, snooty lids
    for sx, nm in ((-1, "l"), (1, "r")):
        q = S.at(sx * .20, 1.02, -.070)
        k.part("ball_" + nm, tuple(q), ball(.150, 20, 12).move(*q).mat("eyeball_baron"), "body")
        lid = turn([(0, 0), (.160, 0)] + dome(.160, 0, .160, 2, 6), 20).mat("lid_plum")
        k.part("lid_top_" + nm, tuple(q), lid.copy().move(*q), "body", ao=False, casts=False)
        k.part("lid_low_" + nm, tuple(q), lid.copy().scale(1, -1, 1).move(*q), "body", ao=False, casts=False)
        # moustache: waxed and curled
        path = [(.0, 0, 0), (.09, -.035, .035), (.20, -.045, .02), (.31, .0, -.035), (.36, .085, -.06), (.325, .155, -.055), (.265, .145, -.035), (.262, .095, -.03)]
        pp = spline(path, 20)
        rr = [.030 + .028 * math.sin(math.pi * min(i / 20 * 1.9, 1)) if i < 11 else .058 * (1 - (i - 10) / 10.5) ** .8 + .006 for i in range(21)]
        ms = tube(pp, rr, 8).mat("wax_black")
        p0 = S.at(0, .815, .045)
        k.part("stache_" + nm, tuple(p0), (ms if sx > 0 else ms.mx()).move(*p0), "body")
        # ears
        ear = prism(spline([(0, 0, 0), (.13, .05, 0), (.13, .24, 0), (.15, .46, 0), (-.02, .31, 0), (-.11, .07, 0)], 20, True), .09, .04, 2, 0)
        inn = prism(spline([(.0, .05, 0), (.075, .08, 0), (.085, .22, 0), (.10, .35, 0), (.0, .24, 0), (-.06, .09, 0)], 14, True), .03, .012, 1, 0).move(0, 0, .04)
        e = (ear.mat("maroon") + inn.mat("copper")).rz(-30).move(.36, 1.17, -.03)
        k.part("ear_" + nm, (sx * .36, 1.18, -.03), e if sx > 0 else e.mx(), "body")
        # wings
        s0, el, wr = (.46, .92, -.16), (.88, 1.18, -.20), (1.20, 1.22, -.20)
        w = ball(.095, 14, 10).move(*s0).mat("brass") + rod(s0, el, .048, 10).mat("steel_dark")
        w = w + rod((.50, .87, -.13), (.80, 1.06, -.16), .022, 8).mat("steel_light")
        for i, (a, ln, t) in enumerate(((-88, .46, .10), (-78, .56, .36), (-68, .64, .62), (-58, .70, .88))):
            q = feather(ln, .215, th=.024, curve=.10)
            c = [s0[j] + (el[j] - s0[j]) * t for j in range(3)]
            w = w + q.rz(a).move(c[0], c[1], c[2] - .014 * i).mat("feather_big")
            w = w + rivet(.022, .8, 7).move(c[0], c[1] - .01, c[2] + .045).mat("brass")
        o = ball(.075, 14, 8).move(*el).mat("brass") + rod(el, wr, .038, 10).mat("steel_dark") + ball(.05, 10, 7).move(*wr).mat("brass")
        for i, (a, ln, t) in enumerate(((-52, .72, .08), (-41, .78, .30), (-29, .82, .52), (-17, .80, .74), (-4, .74, .94), (10, .60, 1.04))):
            q = feather(ln, .205, th=.024, curve=.10)
            c = [el[j] + (wr[j] - el[j]) * t for j in range(3)]
            o = o + q.rz(a).move(c[0], c[1], c[2] - .014 * i - .01).mat("feather_big")
        if sx < 0:
            w, o = w.mx(), o.mx()
        k.part("wing_" + nm, (sx * s0[0], s0[1], s0[2]), w, "body", casts=False)
        k.part("tip_" + nm, (sx * el[0], el[1], el[2]), o, "wing_" + nm, casts=False)
        # little boots with spats
        lg = tube([(.19, .30, .02), (.20, .20, .02), (.20, .11, .04)], .032, 8).mat("steel_dark")
        bt2 = boot(.155, .115, .25, "patent", "dark").move(.20, 0, .07) + turn([(.05, .085), (.068, .09, .01), (.055, .165, .01), (.03, .17)], 14, n=1).move(.20, 0, .035).mat("white_cloth")
        lg = lg + bt2
        k.part("foot_" + nm, (sx * .19, .30, .02), lg if sx > 0 else lg.mx(), "body")
    # monocle on a chain (his left eye)
    q = S.at(.20, 1.02, .10)
    mono = torus(.165, .020, 28, 8).mat("brass")
    glass = disc(.16, .03, 20, 2).mat("glass_mono")
    ch = M([], [])
    for pt in spline([(.16, -.05, 0), (.25, -.18, -.03), (.30, -.33, -.10), (.22, -.44, -.08)], 13):
        ch = ch + ball(.0125, 6, 4).move(*pt).mat("brass")
    k.part("monocle", tuple(q), (mono + glass + ch).ry(16).move(*q), "body", casts=False)
    # mouth with two proper fangs
    q = S.at(0, .775, .0)
    jw = strip(S, -.13, .13, lambda x: .785 - .05 * (x / .13) ** 2 * 0, lambda x: .735 + .04 * (x / .13) ** 2, .010, 8, 2, .02).mat("mouth")
    for sx in (-1, 1):
        jw = jw + turn([(0, 0), (.020, .055, .006), (0, .065)], 7, n=1).rx(180).move(sx * .08, .795, S.z(.08, .78) + .02).mat("bone")
    k.part("mouth", (0, .785, q[2]), jw, "body")
    # top hat with aviator goggles
    hx, hy = -.02, 1.285
    brim = turn([(0, .0), (.30, .0), (.37, .0, .01), (.40, .018, .014), (.37, .034, .01), (.24, .036)], 32, n=2)
    brim.warp(lambda x, y, z: (x, y + .28 * np.abs(x) ** 2.2, z * .92))
    tube_ = turn([(.245, .02), (.225, .16), (.255, .44, .025), (.235, .455, .012), (0, .45)], 30, n=2)
    bnd = turn([(.23, .035), (.247, .038, .006), (.236, .115, .006), (.22, .12)], 30, n=1).mat("ribbon_red")
    gog = M([], [])
    strap = turn([(.215, .175), (.236, .18, .006), (.240, .225, .006), (.22, .23)], 30, n=1).mat("leather_dark")
    for sx in (-1, 1):
        c = (sx * .098, .225, .235)
        gog = gog + turn([(.07, -.06), (.088, .0, .012), (.082, .035, .01), (.066, .02)], 18, n=2).rx(90).ry(sx * 16).move(*c).mat("brass") + disc(.068, .02, 16, 2).ry(sx * 16).move(c[0], c[1], c[2] + .015).mat("goggle")
    gog = gog + box(.05, .03, .03, .01, 1).move(0, .23, .255).mat("brass")
    ft = feather(.30, .085, th=.012, curve=.3).rz(66).ry(-20).move(.235, .09, .02).mat("feather_big")
    hat = (brim + tube_).mat("silk") + bnd + strap + gog + ft
    k.part("hat", (hx, hy, -.02), hat.rx(-5).rz(9).move(hx, hy, -.02), "body")
    # cape
    v, f, uv = [], [], []
    na, nb = 14, 12
    for j in range(nb + 1):
        q = j / nb
        for i in range(na + 1):
            a = math.radians(-92 + 184 * i / na)
            r = .57 + .16 * q + .035 * math.cos(i * math.pi * 2 / 3.5) * q
            v.append((math.sin(a) * r * (1 + .12 * q), .80 - .86 * q * (1 - .12 * abs(i / na * 2 - 1) ** 2), -math.cos(a) * r * .92 - .10 * q))
            uv.append((i / na, q))
    for j in range(nb):
        for i in range(na):
            q = j * (na + 1) + i
            f.append((q, q + 1, q + na + 2, q + na + 1))
    cape = M(v, f, uv).face_to((0, 0, -1))
    k.part("cape", (0, .80, -.3), cape.mat("cape"), "body", ao=False, casts=False)
    return k


if __name__ == "__main__":
    Kind.all.clear()
    for fn in (clank, drill_boss, block, flap):
        fn()
    export(os.path.join(HERE, "..", "models", "bosses.glb"))
