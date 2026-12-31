"""Draw the trinket shelf's four containers, closed and open, empty (Jon, 31 Dec 2026: the pieces show in a window as game icons): media/Case_{Jewels,Arms,Tools,Clothes}{,Open}.tga (256x128).
Our own drawings, made four times too large and scaled down for smooth edges.
Usage: python3 -I make_cases.py <media dir> [preview dir]"""
import os, sys
from PIL import Image, ImageDraw
out, prev = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None
S = 4
OUT = (24, 13, 7, 255)
def new():
    im = Image.new("RGBA", (256 * S, 128 * S), (24, 13, 7, 0)); return im, ImageDraw.Draw(im)
def P(*v): return [x * S for x in v]
def poly(d, pts, fill, w=2):
    q = [(x * S, y * S) for x, y in pts]; d.polygon(q, fill=fill); d.line(q + [q[0], q[1]], fill=OUT, width=w * S, joint="curve")
def box(d, a, b, c, e, fill, w=2, r=0): d.rounded_rectangle(P(a, b, c, e), radius=r * S, fill=fill, outline=OUT, width=w * S)
def line(d, pts, fill, w):
    d.line([(x * S, y * S) for x, y in pts], fill=OUT, width=(w + 3) * S); d.line([(x * S, y * S) for x, y in pts], fill=fill, width=w * S)
def dot(d, x, y, r, fill, w=2): d.ellipse(P(x - r, y - r, x + r, y + r), fill=fill, outline=OUT, width=w * S)
GOLD, GOLD2, STEEL, STEEL2 = (222, 176, 66), (150, 104, 30), (186, 194, 204), (112, 120, 134)
WOOD, WOOD2, WOOD3 = (120, 70, 32), (84, 46, 20), (156, 98, 48)

def jewels(op):
    im, d = new()
    if op:
        poly(d, [(54, 8), (202, 8), (212, 62), (44, 62)], (92, 24, 46))
        poly(d, [(64, 15), (192, 15), (200, 58), (56, 58)], (142, 40, 78), 1)
        box(d, 44, 56, 212, 74, (60, 14, 30))
    else:
        d.pieslice(P(44, 24, 212, 120), 180, 360, fill=(120, 34, 60), outline=OUT, width=2 * S)
        d.arc(P(58, 34, 198, 116), 180, 360, fill=(166, 62, 96), width=2 * S)
        for x in (84, 164): box(d, x, 27, x + 8, 72, GOLD)
    box(d, 40, 70, 216, 116, (110, 28, 52), r=3)
    box(d, 40, 70, 216, 78, GOLD); box(d, 40, 108, 216, 116, GOLD2)
    for x in (84, 164): box(d, x, 78, x + 8, 108, GOLD2)
    for x in (50, 198): box(d, x, 114, x + 12, 124, GOLD, r=3)
    box(d, 116, 68, 140, 94, GOLD, r=3); dot(d, 128, 78, 3, OUT, 0); d.polygon([(128*S, 78*S), (132*S, 89*S), (124*S, 89*S)], fill=OUT)
    return im

def arms(op):
    im, d = new()
    box(d, 30, 14, 226, 114, WOOD2)
    for x in (62, 95, 128, 161, 194): d.line(P(x, 16, x, 112), fill=(66, 35, 15), width=S)
    box(d, 24, 4, 34, 122, WOOD); box(d, 222, 4, 232, 122, WOOD)
    if op:
        for x in (46, 78, 111, 145, 178, 210): dot(d, x, 26, 3, GOLD2, 1)  # empty pegs
    else:
        # doors shut across the rack
        box(d, 36, 16, 127, 112, WOOD); box(d, 129, 16, 220, 112, WOOD)
        box(d, 44, 24, 119, 104, WOOD3, 1); box(d, 137, 24, 212, 104, WOOD3, 1)
        for x in (112, 138): box(d, x, 52, x + 6, 78, STEEL2, 1, 2)  # iron handles
        for y in (30, 92):
            box(d, 34, y, 56, y + 6, STEEL2); box(d, 200, y, 222, y + 6, STEEL2)
    if op:
        box(d, 30, 34, 226, 40, WOOD3); box(d, 30, 88, 226, 94, WOOD3)
    box(d, 20, 114, 236, 124, WOOD)
    return im

def tools(op):
    im, d = new()
    R, R2 = (162, 52, 36), (112, 32, 24)
    if op:
        poly(d, [(58, 18), (198, 18), (212, 62), (44, 62)], R2); poly(d, [(68, 25), (188, 25), (199, 60), (57, 60)], (70, 20, 16), 1)
        box(d, 44, 58, 212, 74, (40, 14, 12))
        poly(d, [(36, 68), (20, 50), (28, 44), (50, 62)], R2); poly(d, [(220, 68), (236, 50), (228, 44), (206, 62)], R2)
    else:
        d.arc(P(92, 18, 164, 78), 180, 360, fill=OUT, width=10 * S); d.arc(P(94, 20, 162, 76), 180, 360, fill=STEEL2, width=6 * S)
        poly(d, [(56, 46), (200, 46), (222, 70), (34, 70)], R)
        d.line(P(62, 51, 194, 51), fill=(206, 96, 72), width=2 * S)
    box(d, 34, 68, 222, 120, R, r=3); box(d, 34, 68, 222, 76, R2)
    box(d, 48, 84, 208, 112, R2, 1, 2)
    for x in (70, 170): box(d, x, 62, x + 16, 84, STEEL, r=2); dot(d, x + 8, 76, 2, OUT, 0)
    dot(d, 128, 98, 8, STEEL2)
    for x, y in ((40, 82), (216, 82), (40, 114), (216, 114)): dot(d, x, y, 2, STEEL, 1)
    return im

def clothes(op):
    im, d = new()
    box(d, 60, 10, 196, 118, WOOD2)
    if op:
        box(d, 68, 18, 188, 112, (44, 24, 11), 1)
        for s in (1, -1):  # doors swung wide
            c = lambda x: 128 + s * x
            poly(d, [(c(68), 12), (c(108), 4), (c(108), 124), (c(68), 116)], WOOD)
            poly(d, [(c(75), 22), (c(101), 16), (c(101), 112), (c(75), 106)], WOOD3, 1); dot(d, c(98), 66, 3, GOLD, 1)
        line(d, [(70, 27), (186, 27)], STEEL2, 3)
        box(d, 70, 96, 186, 100, WOOD3, 1)  # an empty shelf under the rail
    else:
        for a, b in ((66, 127), (129, 190)):
            box(d, a, 16, b, 112, WOOD); box(d, a + 8, 24, b - 8, 58, WOOD3, 1); box(d, a + 8, 66, b - 8, 104, WOOD3, 1)
        dot(d, 121, 62, 3, GOLD, 1); dot(d, 135, 62, 3, GOLD, 1)
    box(d, 54, 4, 202, 14, WOOD); box(d, 56, 114, 200, 121, WOOD)
    for x in (62, 182): box(d, x, 120, x + 12, 126, WOOD2)
    return im

for name, f in (("Clothes", clothes), ("Jewels", jewels), ("Arms", arms), ("Tools", tools)):
    for op in (0, 1):
        im = f(op).resize((256, 128), Image.LANCZOS)
        im.save(os.path.join(out, f"Case_{name}{'Open' if op else ''}.tga"))
        if prev: im.save(os.path.join(prev, f"{name}{op}.png"))
