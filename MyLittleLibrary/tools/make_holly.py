"""Make media/Holly.tga (64x64): a small holly sprig (two spiky leaves and three red berries) for the spine
of the Feast of Winter Veil book. Dark green leaves with a pale vein, bright berries with a white glint, and a
thin dark outline round the whole sprig so it reads on the red spine.

Drawn at 512 px and shrunk with premultiplied alpha, so it stays smooth at the 16-20 px it is shown at.

Usage: python -I make_holly.py [media dir]
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

BIG, OUT = 512, 64
here = os.path.dirname(os.path.abspath(__file__))


def leaf(cx, cy, length, width, angle, spikes=3):
    """A holly leaf: a pointed oval whose edge dips in between spikes, as a polygon."""
    pts = []
    n = 120
    for side in (1, -1):
        rng = range(n + 1) if side == 1 else range(n, -1, -1)
        for i in rng:
            t = i / n                      # 0 at the stem, 1 at the tip
            half = width / 2 * math.sin(math.pi * t) ** 0.8
            # scallops: the edge pulls in between the spikes
            dip = 1 - 0.32 * abs(math.sin(math.pi * (spikes + 0.5) * t)) ** 0.6
            pts.append(((t - 0.5) * length, side * half * dip))
    a = math.radians(angle)
    return [(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in pts]


def vein(cx, cy, length, angle):
    a = math.radians(angle)
    return [(cx + d * math.cos(a), cy + d * math.sin(a)) for d in (-length * 0.42, length * 0.42)]


shape = Image.new("L", (BIG, BIG), 0)      # the whole sprig, for the outline
leaves = Image.new("L", (BIG, BIG), 0)
veins = Image.new("L", (BIG, BIG), 0)
berries = Image.new("L", (BIG, BIG), 0)
glint = Image.new("L", (BIG, BIG), 0)
dl, dv, db, dg = (ImageDraw.Draw(im) for im in (leaves, veins, berries, glint))

L1 = (176, 236, 300, 128, -48)   # cx, cy, length, width, angle: up and to the left
L2 = (336, 236, 300, 128, 228)   # mirror: up and to the right
for cx, cy, ln, wd, ang in (L1, L2):
    dl.polygon(leaf(cx, cy, ln, wd, ang), fill=255)
    dv.line(vein(cx, cy, ln, ang), fill=255, width=9)
BR = 46
for bx, by in ((256, 318), (208, 362), (304, 362)):
    db.ellipse((bx - BR, by - BR, bx + BR, by + BR), fill=255)
    dg.ellipse((bx - 24, by - 26, bx - 6, by - 8), fill=255)

shape = ImageChops.lighter(leaves, berries).filter(ImageFilter.GaussianBlur(1.5))
grow = shape.filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.GaussianBlur(3))
alpha = ImageChops.lighter(shape, grow)

def solid(c):
    return [Image.new("L", (BIG, BIG), v) for v in c]

ink, green, pale, red, white = (22, 12, 8), (28, 104, 40), (120, 190, 110), (226, 24, 28), (255, 235, 225)
rgb = solid(ink)
for col, mask in ((green, leaves), (pale, veins.filter(ImageFilter.GaussianBlur(2))),
                  (ink, berries.filter(ImageFilter.MaxFilter(9))), (red, berries),
                  (white, glint.filter(ImageFilter.GaussianBlur(3)))):
    m = mask.filter(ImageFilter.GaussianBlur(1.2))
    rgb = [Image.composite(s, d, m) for s, d in zip(solid(col), rgb)]
pre = [ImageChops.multiply(ch, alpha) for ch in rgb]
small = [ch.resize((OUT, OUT), Image.LANCZOS) for ch in pre + [alpha]]
A = small[3].load(); C = [c.load() for c in small[:3]]
out = Image.new("RGBA", (OUT, OUT)); O = out.load()
for y in range(OUT):
    for x in range(OUT):
        al = A[x, y]
        O[x, y] = (0, 0, 0, 0) if al == 0 else tuple(min(255, C[i][x, y] * 255 // al) for i in range(3)) + (al,)
dest = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "media")
out.save(os.path.join(dest, "Holly.tga"))
print("wrote", os.path.join(dest, "Holly.tga"))
