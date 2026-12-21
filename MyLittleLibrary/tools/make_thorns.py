"""Make media/Thorns.tga (64x64): a thorny bramble for the top of the spine of the merged Green Hills of
Stranglethorn book. Two crossing woody stems with sharp hooked thorns and two small leaves, in dark brown and
green with a pale highlight, and a thin dark outline round it all so it reads on the green spine.

Drawn at 512 px and shrunk with premultiplied alpha, so it stays smooth at the 16-20 px it is shown at.

Usage: python -I make_thorns.py [media dir]
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

BIG, OUT = 512, 64
here = os.path.dirname(os.path.abspath(__file__))


def curve(p0, p1, p2, n=80):
    """Points along a quadratic Bezier from p0 to p2, pulled towards p1."""
    pts = []
    for i in range(n + 1):
        t = i / n
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        pts.append((x, y))
    return pts


def thorn(pts, i, side, size):
    """A hooked thorn on the stem at point i, on one side, leaning towards the stem's end."""
    (x0, y0), (x1, y1) = pts[i - 1], pts[i + 1]
    dx, dy = x1 - x0, y1 - y0
    ln = math.hypot(dx, dy) or 1
    tx, ty = dx / ln, dy / ln            # along the stem
    nx, ny = -ty * side, tx * side       # out from it
    cx, cy = pts[i]
    base = size * 0.55
    return [(cx - tx * base, cy - ty * base), (cx + tx * base, cy + ty * base),
            (cx + nx * size + tx * size * 0.55, cy + ny * size + ty * size * 0.55)]


def leaf(cx, cy, length, width, angle):
    pts = []
    for side in (1, -1):
        rng = range(41) if side == 1 else range(40, -1, -1)
        for i in rng:
            t = i / 40
            pts.append(((t - 0.5) * length, side * width / 2 * math.sin(math.pi * t) ** 0.9))
    a = math.radians(angle)
    return [(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in pts]


stems = Image.new("L", (BIG, BIG), 0)
thorns = Image.new("L", (BIG, BIG), 0)
leaves = Image.new("L", (BIG, BIG), 0)
light = Image.new("L", (BIG, BIG), 0)
ds, dt, dl, dh = (ImageDraw.Draw(im) for im in (stems, thorns, leaves, light))

S1 = curve((70, 430), (150, 120), (440, 80))
S2 = curve((440, 440), (330, 200), (80, 110))
for k, S in enumerate((S1, S2)):
    ds.line(S, fill=255, width=34, joint="curve")
    dh.line(S[5:-5], fill=255, width=8)
    for j, i in enumerate(range(8, len(S) - 6, 12)):
        dt.polygon(thorn(S, i, 1 if (j + k) % 2 == 0 else -1, 60), fill=255)
for cx, cy, ang in ((120, 250, -40), (390, 250, 220)):
    dl.polygon(leaf(cx, cy, 130, 60, ang), fill=255)

shape = ImageChops.lighter(ImageChops.lighter(stems, thorns), leaves).filter(ImageFilter.GaussianBlur(1.5))
grow = shape.filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.GaussianBlur(3))
alpha = ImageChops.lighter(shape, grow)

def solid(c):
    return [Image.new("L", (BIG, BIG), v) for v in c]

ink, bark, thornc, green, pale = (18, 12, 6), (96, 58, 26), (60, 32, 14), (80, 170, 70), (170, 130, 80)
rgb = solid(ink)
for col, mask in ((green, leaves), (bark, stems), (thornc, thorns), (pale, light.filter(ImageFilter.GaussianBlur(2)))):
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
out.save(os.path.join(dest, "Thorns.tga"))
print("wrote", os.path.join(dest, "Thorns.tga"))
