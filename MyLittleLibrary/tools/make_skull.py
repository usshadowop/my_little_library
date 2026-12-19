"""Make media/SkullBones.tga (64x64): the skull and crossbones the owner chose (tools/art/skull_source.png,
a black silhouette on a baked-in checkerboard), as a black skull with a thin pale outline so it shows on the
dark library list and on the parchment pages alike.

Drawn at 512 px with soft edges and shrunk with premultiplied alpha, so it stays smooth at 13-30 px in game
(the first cut, a hard-edged 128 px image, looked jagged: Jon, 19 Dec).

Usage: python -I make_skull.py [media dir]
"""
import os, sys
from PIL import Image, ImageFilter, ImageChops

here = os.path.dirname(os.path.abspath(__file__))
src = Image.open(os.path.join(here, "art", "skull_source.png")).convert("L")
# soft silhouette: black = 255, the light checkerboard = 0, a ramp between
soft = src.point(lambda v: max(0, min(255, int((150 - v) * 255 / 70))))
soft = soft.crop(soft.point(lambda v: 255 if v > 128 else 0).getbbox())
BIG, PAD, OUT = 512, 40, 64
k = (BIG - 2 * PAD) / max(soft.size)
soft = soft.resize((round(soft.width * k), round(soft.height * k)), Image.LANCZOS)
skull = Image.new("L", (BIG, BIG), 0)
skull.paste(soft, ((BIG - soft.width) // 2, (BIG - soft.height) // 2))
skull = skull.filter(ImageFilter.GaussianBlur(1.6)).point(lambda v: max(0, min(255, (v - 128) * 3 + 128)))
# the outline: the silhouette grown by ~14 px (about 1.7 px at 64), with soft edges
grow = skull.filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.GaussianBlur(3))
alpha = ImageChops.lighter(skull, grow)
r = Image.new("L", (BIG, BIG), 0); g = Image.new("L", (BIG, BIG), 0); b = Image.new("L", (BIG, BIG), 0)
pale, ink = (232, 220, 190), (14, 11, 9)
# colour: ink where the skull is, pale elsewhere, mixed by the skull's softness; premultiplied by alpha
mix = lambda c0, c1: Image.composite(Image.new("L", (BIG, BIG), c1), Image.new("L", (BIG, BIG), c0), skull)
rgb = [ImageChops.multiply(mix(pale[i], ink[i]), alpha) for i in range(3)]
small = [ch.resize((OUT, OUT), Image.LANCZOS) for ch in rgb + [alpha]]
a = small[3]
A = a.load(); C = [c.load() for c in small[:3]]
out = Image.new("RGBA", (OUT, OUT))
O = out.load()
for y in range(OUT):
    for x in range(OUT):
        al = A[x, y]
        if al == 0:
            O[x, y] = (0, 0, 0, 0)
        else:
            O[x, y] = tuple(min(255, C[i][x, y] * 255 // al) for i in range(3)) + (al,)
dest = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "media")
out.save(os.path.join(dest, "SkullBones.tga"))
print("wrote", os.path.join(dest, "SkullBones.tga"))
