"""Draw the letter box art: media/Envelope.tga (128x64, a cream envelope with its flap shut)
and media/Seal.tga (32x32, a red wax seal). Our own drawing, no game art.

Usage: python -I make_letters.py <media dir>
"""
import math, os, struct, sys

SS = 4  # supersamples per axis


def tga(path, w, h, shade):
    px = bytearray()
    for row in range(h):  # TGA origin bottom-left: bottom row first
        y = h - 1 - row
        for x in range(w):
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
    open(path, "wb").write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8) + px)


def envelope(x, y):
    W, H = 128, 64
    if x < 1 or x > W - 1 or y < 1 or y > H - 1:
        return None
    base = (236, 222, 188)
    # a little grain so it reads as paper
    g = (math.sin(x * 1.7 + y * 0.3) + math.sin(y * 2.3 - x * 0.2)) * 3
    col = [min(255, max(0, c + g)) for c in base]
    tip = H * 0.56
    # the flap: a triangle from the top corners to the middle
    d = abs(x - W / 2) / (W / 2)
    edge = y - (tip * (1 - d))
    if edge < 0:
        col = [c - 14 for c in col]
        if edge > -1.6:
            col = [110, 82, 50]
    # the lower folds: faint lines from the bottom corners toward the middle
    fold = abs((H - y) - (H - tip) * (1 - d) * 0.9)
    if fold < 0.8 and y > tip:
        col = [c - 26 for c in col]
    # dark outline
    if x < 2 or x > W - 2 or y < 2 or y > H - 2:
        col = [120, 92, 58]
    return tuple(int(c) for c in col)


def seal(x, y):
    c = 16
    dx, dy = x - c, y - c
    r = math.hypot(dx, dy)
    a = math.atan2(dy, dx)
    rim = 13 + 1.2 * math.sin(a * 7) + 0.8 * math.sin(a * 3 + 1)  # wax is never round
    if r > rim:
        return None
    col = (150, 22, 20)
    if r > rim - 2.5:
        col = (120, 14, 12)
    elif 7.5 < r < 9:
        col = (115, 12, 10)  # the pressed ring
    elif r < 7.5:
        col = (172, 34, 28)
    light = max(0, -(dx + dy) / 30) * 40  # light from the top left
    return tuple(min(255, int(v + light)) for v in col)


if __name__ == "__main__":
    out = sys.argv[1]
    tga(os.path.join(out, "Envelope.tga"), 128, 64, envelope)
    tga(os.path.join(out, "Seal.tga"), 32, 32, seal)
    print("ok")
