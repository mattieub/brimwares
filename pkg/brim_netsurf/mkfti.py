#!/usr/bin/env python3
"""Logo NetSurf (SVG) -> badge IRIX netsurf.fti.

Couleurs IRIX : color(n) n=0..15 = palette de base ; color(-(16*a+b)) =
tramage 50/50 des couleurs a et b (vérifié avec un nuancier sur IRIX 6.5.30).
Polygones convexes uniquement (le GL d'IRIX ne remplit pas les concaves).
"""
import math, re, sys

SVG = sys.argv[1] if len(sys.argv) > 1 else "logo.svg"
OUT = sys.argv[2] if len(sys.argv) > 2 else "netsurf.fti"

s = open(SVG, encoding="latin-1").read()
paths = re.findall(r'<path d="([^"]+)"', s)
nums = lambda d: [float(x) for x in re.findall(r"-?\d+\.?\d*", d)]

# --- géométrie source (repère du SVG avant retournement : y vers le haut)
# globe : cercle décrit par 4 courbes de Bézier
g = nums(paths[0])
xs, ys = g[0::2], g[1::2]
gcx, gcy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
gR = (max(xs) - min(xs)) / 2
STROKE = 88.3516
FOCUS = (1431.0469, 2198.4453)      # centre du dégradé radial
GRAD_R = 2142.9219
star = list(zip(nums(paths[1])[0::2], nums(paths[1])[1::2]))[:16]
dashes = [list(zip(nums(d)[0::2], nums(d)[1::2]))[:4] for d in paths[2:]]

# --- placement dans la boîte 100 x 100 d'IconSmith (au-dessus du tapis)
SIZE = 60.0                          # diamètre extérieur du globe
CX, CY = 50.0, 63.0
k = SIZE / (2 * gR + STROKE)
T = lambda p: (CX + (p[0] - gcx) * k, CY + (p[1] - gcy) * k)

def circle(cx, cy, r, n=72):
    return [(cx + r * math.cos(2 * math.pi * i / n),
             cy + r * math.sin(2 * math.pi * i / n)) for i in range(n)]

def clip(poly, clipper):
    """Sutherland-Hodgman : poly découpé par un polygone convexe (sens direct)."""
    out = poly
    for i in range(len(clipper)):
        a, b = clipper[i], clipper[(i + 1) % len(clipper)]
        inside = lambda p: (b[0]-a[0])*(p[1]-a[1]) - (b[1]-a[1])*(p[0]-a[0]) >= 0
        def inter(p, q):
            x1, y1, x2, y2 = p[0], p[1], q[0], q[1]
            x3, y3, x4, y4 = a[0], a[1], b[0], b[1]
            den = (x1-x2)*(y3-y4) - (y1-y2)*(x3-x4)
            t = ((x1-x3)*(y3-y4) - (y1-y3)*(x3-x4)) / den
            return (x1 + t*(x2-x1), y1 + t*(y2-y1))
        src, out = out, []
        for j in range(len(src)):
            p, q = src[j], src[(j + 1) % len(src)]
            if inside(q):
                if not inside(p):
                    out.append(inter(p, q))
                out.append(q)
            elif inside(p):
                out.append(inter(p, q))
        if not out:
            break
    return out

def convex(poly):
    sgn = 0
    for i in range(len(poly)):
        a, b, c = poly[i], poly[(i+1) % len(poly)], poly[(i+2) % len(poly)]
        cr = (b[0]-a[0])*(c[1]-b[1]) - (b[1]-a[1])*(c[0]-b[0])
        if abs(cr) > 1e-9:
            if sgn == 0:
                sgn = 1 if cr > 0 else -1
            elif (cr > 0) != (sgn > 0):
                return False
    return True

shapes = []   # (commentaire, couleur, points, contour)

# 0. ombre portée du globe sur le tapis (ellipse isométrique 2:1)
shadow = [(52 + 23 * math.cos(2 * math.pi * i / 48),
           31 + 11.5 * math.sin(2 * math.pi * i / 48)) for i in range(48)]
shapes.append(("Globe - ombre", "shadowcolor", shadow, None))

# 1. bord noir épais (disque légèrement plus grand)
outer = circle(*T((gcx, gcy)), (gR + STROKE / 2) * k)
shapes.append(("Globe - bord", "outlinecolor", outer, None))

# 2. globe : anneaux du dégradé radial, centrés sur le foyer, découpés
#    par le disque du globe. Couleurs tramées IRIX, du bord vers le centre :
#    -70 = bleu+cyan (~#0080ff), -108 = cyan+12 (bleu ciel), -103 = cyan+blanc
globe = circle(*T((gcx, gcy)), (gR - STROKE / 2) * k)
rings = [(1.00, -70), (0.62, -108), (0.34, -103)]   # rayon relatif du dégradé
fx, fy = T(FOCUS)
for frac, col in rings:
    disc = circle(fx, fy, GRAD_R * frac * k)
    part = clip(disc, globe)
    if len(part) >= 3:
        shapes.append(("Globe - degrade %.2f" % frac, str(col), part, None))

# 3. étoile blanche : octogone central + 8 pointes (polygones convexes)
st = [T(p) for p in star]            # alterne pointe / creux, pointe en 0
inner = [st[i] for i in range(1, 16, 2)]
shapes.append(("Etoile - centre", "7", inner, None))
for i in range(0, 16, 2):
    tri = [st[(i - 1) % 16], st[i], st[(i + 1) % 16]]
    shapes.append(("Etoile - pointe", "7", tri, None))

# 4. tirets noirs de la trajectoire
for i, d in enumerate(dashes):
    shapes.append(("Trajectoire %d" % (i + 1), "0", [T(p) for p in d], None))

with open(OUT, "w") as f:
    f.write("#\tNetSurf - badge d'application (genere depuis le logo NetSurf)\n")
    for name, col, pts, _ in shapes:
        assert len(pts) <= 255
        assert convex(pts), name
        f.write("\n#\t%s\n\t\tcolor(%s);\n\t\tbgnpolygon();\n" % (name, col))
        for x, y in pts:
            f.write("\t\t\tvertex(%.2f, %.2f);\n" % (x, y))
        f.write("\t\tendpolygon();\n")
print("ecrit", OUT, len(shapes), "polygones")
