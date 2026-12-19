"""Draw media/SkullBones.tga (64x64): a skull and crossbones, the mark of a wanted poster whose quest
is done. Our own drawing, no game art.

Usage: python -I make_skull.py <media dir>
"""
import math, os, struct, sys

SS = 4
W = H = 64
BONE = (236, 228, 204)
EDGE = (38, 26, 16)
HOLE = (30, 20, 14)


def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def bone(x, y, ax, ay, bx, by, r):
    """Distance-like value: < 0 inside a bone (a bar with two knobs at each end)."""
    d = seg_dist(x, y, ax, ay, bx, by) - r
    ux, uy = (bx - ax), (by - ay)
    n = math.hypot(ux, uy); ux, uy = ux / n, uy / n
    px, py = -uy, ux
    for ex, ey in ((ax, ay), (bx, by)):
        for s in (-1, 1):
            d = min(d, math.hypot(x - (ex + px * s * r * 1.1), y - (ey + py * s * r * 1.1)) - r * 1.35)
    return d


def skull(x, y):
    cx = 32
    d = math.hypot((x - cx) / 1.0, (y - 25) / 1.05) - 15          # the cranium
    jaw = max(abs(x - cx) - 9, abs(y - 41) - 6)                   # the jaw
    return min(d, jaw)


def shade(x, y):
    b1 = bone(x, y, 10, 50, 54, 14, 3.2)
    b2 = bone(x, y, 10, 14, 54, 50, 3.2)
    s = skull(x, y)
    col = None
    for d in (min(b1, b2),):
        if d < 1.6:
            col = EDGE if d > 0 else BONE
    if s < 1.8:
        col = EDGE if s > 0 else BONE
        # eye sockets, nose, teeth
        if math.hypot(x - 25.5, y - 27) < 4.6 or math.hypot(x - 38.5, y - 27) < 4.6:
            col = HOLE
        if abs(x - 32) + (y - 32) * 0.7 < 2.6 and 31 < y < 36:
            col = HOLE
        if 38.5 < y < 45 and abs(x - 32) < 8 and int(x) % 4 == 0:
            col = EDGE
        if col is BONE:
            col = tuple(min(255, int(c * (1.0 - 0.18 * max(0, (y - 12) / 40)))) for c in BONE)
    return col


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "media")
    px = bytearray()
    for row in range(H):
        y = H - 1 - row
        for x in range(W):
            acc, a = [0, 0, 0], 0
            for sy in range(SS):
                for sx in range(SS):
                    s = shade(x + (sx + 0.5) / SS, y + (sy + 0.5) / SS)
                    if s:
                        a += 1
                        for i in range(3): acc[i] += s[i]
            if a:
                r, g, b = (int(v / a) for v in acc)
                px += bytes((b, g, r, 255 * a // (SS * SS)))
            else:
                px += bytes((0, 0, 0, 0))
    path = os.path.join(out, "SkullBones.tga")
    open(path, "wb").write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, W, H, 32, 8) + px)
    print("wrote", path)


main()
