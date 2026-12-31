"""Draw the trinket shelf's four containers, closed and open: media/Case_{Jewels,Arms,Tools,Clothes}{,Open}.tga (256x128).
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
        for x in (96, 128, 160): dot(d, x, 36, 3, GOLD, 1)
        box(d, 44, 56, 212, 74, (60, 14, 30))
        # a heap of jewels in the box
        d.arc(P(66, 42, 110, 84), 180, 360, fill=OUT, width=6 * S); d.arc(P(67, 43, 109, 83), 180, 360, fill=GOLD, width=3 * S)
        for x, y, c in ((84, 58, (70, 150, 220)), (150, 54, (210, 50, 60)), (176, 60, (90, 190, 110))): poly(d, [(x - 8, y), (x - 4, y - 7), (x + 4, y - 7), (x + 8, y), (x, y + 10)], c, 1)
        for i in range(9): dot(d, 104 + i * 5, 62 - abs(4 - i) * -1.6, 3.4, (240, 234, 220), 1)
        d.ellipse(P(118, 40, 138, 60), outline=OUT, width=6 * S); d.ellipse(P(119, 41, 137, 59), outline=GOLD, width=3 * S)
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

def sword(d, x, y0, y1):
    poly(d, [(x - 4, y0 + 10), (x, y0), (x + 4, y0 + 10), (x + 4, y1 - 20), (x - 4, y1 - 20)], STEEL); d.line(P(x, y0 + 8, x, y1 - 22), fill=STEEL2, width=S)
    box(d, x - 12, y1 - 22, x + 12, y1 - 17, GOLD); box(d, x - 3, y1 - 17, x + 3, y1 - 4, WOOD2); dot(d, x, y1 - 2, 4, GOLD)
def axe(d, x, y0, y1):
    line(d, [(x, y0 + 2), (x, y1)], WOOD3, 4)
    poly(d, [(x + 3, y0 + 8), (x + 22, y0), (x + 26, y0 + 18), (x + 22, y0 + 36), (x + 3, y0 + 28)], STEEL)
    poly(d, [(x - 3, y0 + 12), (x - 14, y0 + 18), (x - 3, y0 + 24)], STEEL2)
def mace(d, x, y0, y1):
    line(d, [(x, y0 + 8), (x, y1)], WOOD3, 4)
    for a in ((-15, 12), (15, 12), (0, -3), (-10, 1), (10, 1)): line(d, [(x, y0 + 12), (x + a[0], y0 + a[1])], STEEL2, 3)
    dot(d, x, y0 + 12, 10, STEEL)
def spear(d, x, y0, y1):
    line(d, [(x, y0 + 14), (x, y1)], WOOD3, 3); poly(d, [(x, y0), (x + 7, y0 + 14), (x, y0 + 22), (x - 7, y0 + 14)], STEEL)
def shield(d, x, y):
    poly(d, [(x - 20, y - 22), (x, y - 27), (x + 20, y - 22), (x + 18, y + 6), (x, y + 26), (x - 18, y + 6)], (54, 84, 142)); 
    d.line(P(x, y - 24, x, y + 22), fill=GOLD, width=4 * S); d.line(P(x - 18, y - 6, x + 18, y - 6), fill=GOLD, width=4 * S); dot(d, x, y - 6, 6, GOLD)

def arms(op):
    im, d = new()
    box(d, 30, 14, 226, 114, WOOD2)
    for x in (62, 95, 128, 161, 194): d.line(P(x, 16, x, 112), fill=(66, 35, 15), width=S)
    box(d, 24, 4, 34, 122, WOOD); box(d, 222, 4, 232, 122, WOOD)
    if op:
        sword(d, 54, 10, 112); axe(d, 88, 12, 112); mace(d, 194, 12, 112); spear(d, 164, 4, 116); shield(d, 130, 50)
    else:
        # doors shut across the rack, crossed swords on them
        box(d, 36, 16, 127, 112, WOOD); box(d, 129, 16, 220, 112, WOOD)
        box(d, 44, 24, 119, 104, WOOD3, 1); box(d, 137, 24, 212, 104, WOOD3, 1)
        for s in (1, -1):
            c = lambda x, y: (128 + s * x, y)
            line(d, [c(-30, 34), c(22, 82)], STEEL, 6); line(d, [c(14, 90), c(30, 74)], GOLD, 4); line(d, [c(24, 84), c(34, 93)], WOOD2, 4)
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
        # tools standing in the tray
        line(d, [(76, 70), (76, 24)], WOOD3, 6); box(d, 58, 10, 94, 28, STEEL, r=2)
        line(d, [(112, 72), (112, 30)], STEEL, 7); d.pieslice(P(98, 6, 126, 34), -50, 230, fill=STEEL, outline=OUT, width=2 * S)
        box(d, 140, 8, 152, 40, (222, 160, 40), r=4); line(d, [(146, 42), (146, 72)], STEEL, 3)
        poly(d, [(170, 70), (182, 14), (204, 22), (184, 70)], STEEL); box(d, 178, 6, 206, 24, WOOD3, r=5)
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
        def coat(x, col, col2, low):
            d.arc(P(x - 4, 22, x + 4, 32), 90, 330, fill=STEEL, width=2 * S)
            poly(d, [(x - 5, 32), (x + 5, 32), (x + 17, 40), (x + 14, 62), (x + 10, 58), (x + 12, low), (x - 12, low), (x - 10, 58), (x - 14, 62), (x - 17, 40)], col)
            d.line(P(x, 34, x, low - 2), fill=col2, width=2 * S)
        coat(88, (52, 92, 152), GOLD, 88); coat(128, (150, 46, 40), (226, 200, 150), 94); coat(168, (64, 118, 66), (32, 66, 36), 84)
        for x in (84, 102):  # boots
            poly(d, [(x - 5, 96), (x + 4, 96), (x + 4, 105), (x + 11, 108), (x + 11, 112), (x - 5, 112)], (104, 62, 30), 1)
        poly(d, [(150, 98), (174, 98), (180, 112), (144, 112)], (170, 126, 72), 1); d.arc(P(154, 90, 170, 106), 180, 360, fill=OUT, width=2 * S)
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
