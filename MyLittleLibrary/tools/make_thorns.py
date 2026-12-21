"""Make media/ThornBand.tga (128x32): a straight thorny vine with one leaf, drawn across the top and bottom of
the bound Green Hills of Stranglethorn book's spine in place of the plain bands (Jon, 21 Dec 2026). A woody stem
from edge to edge, sharp thorns on both sides leaning one way, and a green leaf rising off it. Dark outline so it
reads on the green cover. The bottom band uses the same picture turned upside down.

Drawn at 1024x256 and shrunk with premultiplied alpha, so it stays smooth at the 10-12 px it is shown at.

Usage: python -I make_thorns.py [media dir]
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

BW, BH, OW, OH = 1024, 256, 128, 32
here = os.path.dirname(os.path.abspath(__file__))
CY = 150                                   # the stem's line, a little below the middle (the leaf rises above)


def leaf(cx, cy, length, width, angle):
    pts = []
    for side in (1, -1):
        rng = range(41) if side == 1 else range(40, -1, -1)
        for i in rng:
            t = i / 40
            pts.append((t * length, side * width / 2 * math.sin(math.pi * t) ** 0.85))
    a = math.radians(angle)
    return [(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in pts]


stem = Image.new("L", (BW, BH), 0)
thorns = Image.new("L", (BW, BH), 0)
leaves = Image.new("L", (BW, BH), 0)
vein = Image.new("L", (BW, BH), 0)
light = Image.new("L", (BW, BH), 0)
ds, dt, dl, dv, dh = (ImageDraw.Draw(im) for im in (stem, thorns, leaves, vein, light))

ds.rectangle((-10, CY - 22, BW + 10, CY + 22), fill=255)
dh.line([(0, CY - 8), (BW, CY - 8)], fill=255, width=8)
for j, x in enumerate(range(40, BW, 92)):
    up = j % 2 == 0
    y0 = CY - 18 if up else CY + 18
    tip = (x + 34, CY - 86 if up else CY + 86)
    dt.polygon([(x - 26, y0), (x + 22, y0), tip], fill=255)
lx, ly = 600, CY - 18                    # the leaf: a short stalk, then the blade rising up and right
ds.line([(lx, CY), (lx + 30, ly - 30)], fill=255, width=16)
dl.polygon(leaf(lx + 26, ly - 26, 250, 110, -28), fill=255)
dv.line([(lx + 30, ly - 30), (lx + 30 + 210 * math.cos(math.radians(-28)), ly - 30 + 210 * math.sin(math.radians(-28)))], fill=255, width=8)

shape = ImageChops.lighter(ImageChops.lighter(stem, thorns), leaves).filter(ImageFilter.GaussianBlur(2))
grow = shape.filter(ImageFilter.MaxFilter(21)).filter(ImageFilter.GaussianBlur(3))
alpha = ImageChops.lighter(shape, grow)

def solid(c):
    return [Image.new("L", (BW, BH), v) for v in c]

ink, bark, thornc, green, pale, veinc = (18, 12, 6), (104, 64, 28), (66, 36, 14), (86, 176, 72), (176, 136, 84), (40, 110, 40)
rgb = solid(ink)
for col, mask in ((bark, stem), (thornc, thorns), (pale, light.filter(ImageFilter.GaussianBlur(3))), (green, leaves),
                  (veinc, vein.filter(ImageFilter.GaussianBlur(2)))):
    m = mask.filter(ImageFilter.GaussianBlur(1.5))
    rgb = [Image.composite(s, d, m) for s, d in zip(solid(col), rgb)]
pre = [ImageChops.multiply(ch, alpha) for ch in rgb]
small = [ch.resize((OW, OH), Image.LANCZOS) for ch in pre + [alpha]]
A = small[3].load(); C = [c.load() for c in small[:3]]
out = Image.new("RGBA", (OW, OH)); O = out.load()
for y in range(OH):
    for x in range(OW):
        al = A[x, y]
        O[x, y] = (0, 0, 0, 0) if al == 0 else tuple(min(255, C[i][x, y] * 255 // al) for i in range(3)) + (al,)
dest = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "media")
out.save(os.path.join(dest, "ThornBand.tga"))
print("wrote", os.path.join(dest, "ThornBand.tga"))
