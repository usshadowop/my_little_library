"""Draw the loose-page and map art for the shelf window (our own drawing, no game art):
  media/Page.tga       128x64  a single sheet with faint ruled lines
  media/PageTorn.tga   128x64  the same sheet with a ragged, torn right edge
  media/PageBurnt.tga  128x64  a sheet with charred, eaten edges
  media/Map.tga        128x128 an old map: coastline, river, dotted path and a red cross

Usage: python -I make_pages.py <media dir>
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_letters import tga  # noqa: E402  (same writer as the envelope)


def noise(x, y, s=1.0):
    return (math.sin(x * 0.9 * s + y * 0.37) + math.sin(y * 1.3 * s - x * 0.21) + math.sin((x + y) * 0.53)) / 3


def paper(x, y, base=(234, 220, 186)):
    g = noise(x, y) * 6
    return [c + g for c in base]


def ruled(col, y, top=14, step=9, until=58):
    if top <= y <= until and abs((y - top) % step) < 0.7:
        return [c - 22 for c in col[:2]] + [col[2] - 8]
    return col


def page(x, y):
    if x < 3 or x > 125 or y < 2 or y > 62:
        return None
    col = ruled(paper(x, y), y)
    if x < 4 or x > 124 or y < 3 or y > 61:
        col = [c - 40 for c in col]
    return tuple(max(0, min(255, int(c))) for c in col)


def page_torn(x, y):
    edge = 114 + 3 * math.sin(y * 0.45) + 2 * math.sin(y * 1.1 + 1) + 1.2 * math.sin(y * 2.7)
    if x < 3 or x > edge or y < 2 or y > 62:
        return None
    col = ruled(paper(x, y), y)
    if x > edge - 2.5:
        col = [c - 30 for c in col]  # the fibres at the tear
    elif x < 4 or y < 3 or y > 61:
        col = [c - 40 for c in col]
    return tuple(max(0, min(255, int(c))) for c in col)


def page_burnt(x, y):
    # distance to the nearest edge, eaten away unevenly by fire
    d = min(x - 2, 126 - x, y - 1, 63 - y)
    bite = 4 + 2.5 * math.sin(x * 0.13 + y * 0.07) + 2 * math.sin(x * 0.29 - y * 0.21) + 1.2 * math.sin(x * 0.7 + y * 0.5)
    if d < bite - 3:
        return None
    col = ruled(paper(x, y, (226, 206, 166)), y)
    if d < bite:
        col = [30, 20, 14]          # charcoal rim
    elif d < bite + 4:
        t = (d - bite) / 4
        col = [c * t + 95 * (1 - t) for c in (col[0], col[1] * 0.8, col[2] * 0.6)]  # scorched brown
    return tuple(max(0, min(255, int(c))) for c in col)


def map_tex(x, y):
    if x < 2 or x > 126 or y < 2 or y > 126:
        return None
    col = paper(x, y, (222, 200, 150))
    # coastline: land on the left of a wavy line, a little darker and greener
    coast = 60 + 18 * math.sin(y * 0.07) + 8 * math.sin(y * 0.19 + 2)
    if x < coast:
        col = [col[0] - 18, col[1] - 8, col[2] - 30]
    if abs(x - coast) < 1.1:
        col = [90, 62, 38]
    # sea hatching
    if x > coast + 4 and (x + y) % 9 < 0.9:
        col = [c - 18 for c in col]
    # a river into the sea
    rx = 30 + 14 * math.sin(y * 0.05 + 1)
    if y > 40 and abs(x - rx - (y - 40) * 0.25) < 1.0 and x < coast:
        col = [70, 90, 120]
    # dotted path to the cross
    for t in range(0, 40):
        px, py = 22 + t * 1.0, 100 - t * 1.4 + 6 * math.sin(t * 0.3)
        if t % 3 == 0 and (x - px) ** 2 + (y - py) ** 2 < 1.4:
            col = [120, 40, 30]
    cx, cy = 62, 44
    if abs((x - cx) - (y - cy)) < 1.3 and abs(x - cx) < 6 or abs((x - cx) + (y - cy)) < 1.3 and abs(x - cx) < 6:
        col = [170, 25, 20]
    # a small compass star in the corner
    sx, sy = 106, 104
    r = math.hypot(x - sx, y - sy)
    if r < 10 and (abs(x - sx) < 1 or abs(y - sy) < 1):
        col = [80, 55, 35]
    # border
    if x < 5 or x > 123 or y < 5 or y > 123:
        col = [c - 35 for c in col]
    return tuple(max(0, min(255, int(c))) for c in col)


def quill(x, y):
    # a feather quill on the diagonal: nib at bottom left, plume to top right (y grows downward here)
    u = (x + (31 - y)) / 2.0          # along the shaft, 0 at the nib corner
    v = (x - (31 - y)) / 1.414        # across the shaft
    if u < 2 or u > 30:
        return None
    if u < 7:                          # the dark nib, tapering to a point
        if abs(v) < (u - 2) * 0.35 + 0.4:
            return (40, 30, 25, 255)
        return None
    width = 5.5 * math.sin(min(1, (u - 7) / 21) * math.pi) + 0.8
    if abs(v) < 0.8:
        return (120, 80, 40, 255)      # the shaft
    if abs(v) < width:
        shade = 235 - int(abs(v) * 10) - (12 if int(u * 1.5) % 3 == 0 else 0)
        return (shade, shade - 10, shade - 30, 255)
    return None


out = sys.argv[1]
tga(os.path.join(out, "Page.tga"), 128, 64, page)
tga(os.path.join(out, "PageTorn.tga"), 128, 64, page_torn)
tga(os.path.join(out, "PageBurnt.tga"), 128, 64, page_burnt)
tga(os.path.join(out, "Map.tga"), 128, 128, map_tex)
tga(os.path.join(out, "Quill.tga"), 32, 32, quill)
print("ok")
