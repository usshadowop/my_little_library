"""Make media/SkullBones.tga (128x128): the skull and crossbones the owner chose (tools/art/skull_source.png,
a black silhouette on a baked-in checkerboard), as a black skull with a thin pale outline so it shows on the
dark library list and on the parchment pages alike.

Usage: python -I make_skull.py [media dir]
"""
import os, sys
from PIL import Image, ImageFilter

here = os.path.dirname(os.path.abspath(__file__))
src = Image.open(os.path.join(here, "art", "skull_source.png")).convert("L")
mask = src.point(lambda v: 255 if v < 110 else 0)      # the black silhouette; the checkerboard is light
bbox = mask.getbbox()
mask = mask.crop(bbox)
S, PADPX = 128, 6
w, h = mask.size
k = (S - 2 * PADPX) / max(w, h)
mask = mask.resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)
canvas = Image.new("L", (S, S), 0)
canvas.paste(mask, ((S - mask.width) // 2, (S - mask.height) // 2))
outline = canvas.filter(ImageFilter.MaxFilter(5))      # 2 px round the silhouette
out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
out.paste(Image.new("RGBA", (S, S), (232, 220, 190, 255)), (0, 0), outline)
out.paste(Image.new("RGBA", (S, S), (12, 10, 8, 255)), (0, 0), canvas)
dest = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "media")
out.save(os.path.join(dest, "SkullBones.tga"))
print("wrote", os.path.join(dest, "SkullBones.tga"))
