"""Draw the special book covers for the bookshelf (Jon, 21 Dec 2026): for each design a small picture for the top of
the spine (64x64, like media/Holly) and/or a pictured band for the top and bottom of the spine (128x32, like
media/ThornBand). Each is drawn large and shrunk with premultiplied alpha, with a thin dark outline so it reads on
the cover colour.

Usage: python -I make_covers.py <out dir> [png]   (png: also write .png copies, for the picker page)
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

out_dir = sys.argv[1]
want_png = len(sys.argv) > 2 and sys.argv[2] == "png"
INK = (18, 12, 8)


def canvas(w, h):
    return Image.new("L", (w, h), 0)


def finish(name, layers, size, outline=15):
    """layers: [(rgb, mask)] painted in order; the union of masks gets a dark outline. size: (w, h) out."""
    W, H = layers[0][1].size
    union = canvas(W, H)
    for _, m in layers:
        union = ImageChops.lighter(union, m)
    union = union.filter(ImageFilter.GaussianBlur(1.5))
    grow = union.filter(ImageFilter.MaxFilter(outline)).filter(ImageFilter.GaussianBlur(3)) if outline else union
    alpha = ImageChops.lighter(union, grow)
    rgb = [Image.new("L", (W, H), v) for v in INK]
    for col, m in layers:
        m = m.filter(ImageFilter.GaussianBlur(1.3))
        rgb = [Image.composite(Image.new("L", (W, H), c), d, m) for c, d in zip(col, rgb)]
    pre = [ImageChops.multiply(ch, alpha) for ch in rgb]
    small = [ch.resize(size, Image.LANCZOS) for ch in pre + [alpha]]
    A = small[3].load(); C = [c.load() for c in small[:3]]
    img = Image.new("RGBA", size); O = img.load()
    for y in range(size[1]):
        for x in range(size[0]):
            al = A[x, y]
            O[x, y] = (0, 0, 0, 0) if al == 0 else tuple(min(255, C[i][x, y] * 255 // al) for i in range(3)) + (al,)
    img.save(os.path.join(out_dir, name + ".tga"))
    if want_png:
        img.save(os.path.join(out_dir, name + ".png"))


def icon(name, draw_fn):
    """draw_fn(new) -> layers; new() makes a fresh 512x512 mask with its ImageDraw."""
    def new():
        m = canvas(512, 512)
        return m, ImageDraw.Draw(m)
    finish(name, draw_fn(new), (64, 64))


def band(name, draw_fn):
    def new():
        m = canvas(1024, 256)
        return m, ImageDraw.Draw(m)
    finish(name, draw_fn(new), (128, 32), outline=13)


def rot(pts, cx, cy, ang):
    a = math.radians(ang)
    return [(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in pts]


def leafpts(length, width, n=40):
    pts = []
    for side in (1, -1):
        rng = range(n + 1) if side == 1 else range(n, -1, -1)
        for i in rng:
            t = i / n
            pts.append((t * length, side * width / 2 * math.sin(math.pi * t) ** 0.85))
    return pts


# ---------------------------------------------------------------- icons

def emerald_eye(new):
    white, d1 = new(); iris, d2 = new(); pupil, d3 = new(); glint, d4 = new()
    eye = [(256 + 220 * math.cos(t / 60 * 2 * math.pi), 256 + 120 * math.sin(t / 60 * 2 * math.pi) * abs(math.sin(t / 60 * 2 * math.pi)) ** 0.2) for t in range(60)]
    d1.polygon(eye, fill=255)
    d2.ellipse((166, 166, 346, 346), fill=255)
    d3.ellipse((236, 176, 276, 336), fill=255)
    d4.ellipse((290, 196, 326, 232), fill=255)
    return [((200, 236, 190), white), ((30, 170, 70), iris), ((10, 30, 14), pupil), ((240, 255, 240), glint)]


def fish_hook(new):
    hook, d1 = new(); line, d2 = new()
    d2.line([(256, 0), (256, 90)], fill=255, width=14)
    d1.ellipse((236, 70, 276, 110), outline=255, width=16)
    d1.line([(256, 110), (256, 330)], fill=255, width=30)
    d1.arc((136, 230, 376, 470), 0, 180, fill=255, width=30)
    d1.polygon([(140, 350), (100, 260), (176, 330)], fill=255)
    return [((200, 200, 210), line), ((190, 196, 208), hook)]


def dragon_claw(new):
    claw, d1 = new(); paw, d2 = new()
    d2.ellipse((140, 40, 372, 230), fill=255)
    for x0, ang in ((150, 100), (256, 90), (362, 80)):
        pts = [(0, -22), (180, -10), (250, 30), (170, 18), (0, 22)]
        d1.polygon(rot(pts, x0, 170, ang), fill=255)
    return [((150, 30, 26), paw), ((236, 226, 196), claw)]


def titan_rune(new):
    ring, d1 = new(); rune, d2 = new()
    d1.ellipse((56, 56, 456, 456), outline=255, width=40)
    d2.line([(256, 120), (256, 392)], fill=255, width=34)
    d2.line([(256, 140), (150, 260)], fill=255, width=30)
    d2.line([(256, 140), (362, 260)], fill=255, width=30)
    d2.line([(180, 330), (332, 330)], fill=255, width=30)
    return [((214, 170, 70), ring), ((246, 214, 110), rune)]


def cook_pot(new):
    pot, d1 = new(); steam, d2 = new(); rim, d3 = new()
    d1.chord((96, 150, 416, 470), 0, 180, fill=255)
    d1.rectangle((96, 300, 416, 312), fill=255)
    d3.rectangle((80, 280, 432, 320), fill=255)
    d1.ellipse((40, 300, 110, 350), outline=255, width=20); d1.ellipse((402, 300, 472, 350), outline=255, width=20)
    for x in (190, 256, 322):
        d2.line([(x, 250), (x - 20, 200), (x + 10, 150), (x - 10, 90)], fill=255, width=18, joint="curve")
    return [((236, 236, 236), steam), ((60, 60, 66), pot), ((120, 120, 130), rim)]


def bomb(new):
    ball, d1 = new(); fuse, d2 = new(); spark, d3 = new(); shine, d4 = new()
    d1.ellipse((70, 140, 400, 470), fill=255)
    d1.rectangle((260, 120, 330, 190), fill=255)
    d2.line([(300, 130), (340, 70), (400, 60)], fill=255, width=18, joint="curve")
    pts = []
    for i in range(16):
        r = 80 if i % 2 == 0 else 32
        a = i / 16 * 2 * math.pi
        pts.append((410 + r * math.cos(a), 56 + r * math.sin(a)))
    d3.polygon(pts, fill=255)
    d4.ellipse((140, 210, 200, 270), fill=255)
    return [((40, 40, 46), ball), ((160, 120, 70), fuse), ((255, 210, 40), spark), ((150, 150, 160), shine)]


def potato_skull(new):
    spud, d1 = new(); holes, d2 = new(); spots, d3 = new()
    d1.ellipse((60, 70, 452, 450), fill=255)
    d2.ellipse((140, 170, 230, 270), fill=255); d2.ellipse((282, 170, 372, 270), fill=255)
    d2.polygon([(256, 280), (230, 330), (282, 330)], fill=255)
    for x in range(180, 340, 40):
        d2.rectangle((x, 360, x + 26, 400), fill=255)
    for x, y in ((110, 330), (380, 340), (300, 110)):
        d3.ellipse((x, y, x + 22, y + 18), fill=255)
    return [((176, 130, 76), spud), ((110, 74, 40), spots), ((30, 20, 12), holes)]


def tusks(new):
    t, d1 = new()
    for side in (1, -1):
        pts = [(0, 0), (60, -40), (150, -170), (190, -330), (120, -190), (30, -60), (-10, 40)]
        d1.polygon([(256 - side * 70 + side * x * -1, 470 + y) for x, y in pts], fill=255)
    return [((240, 230, 200), t)]


def reptile_eye(new):
    eye, d1 = new(); slit, d2 = new(); crack, d3 = new()
    d1.ellipse((60, 110, 452, 402), fill=255)
    d2.ellipse((236, 120, 276, 392), fill=255)
    d3.line([(80, 300), (150, 330), (190, 390)], fill=255, width=10)
    d3.line([(420, 200), (380, 160), (400, 120)], fill=255, width=10)
    return [((236, 196, 40), eye), ((90, 90, 90), crack), ((14, 12, 8), slit)]


def gear(new):
    g, d1 = new(); hole, d2 = new()
    pts = []
    for i in range(48):
        a = i / 48 * 2 * math.pi
        r = 230 if (i // 3) % 2 == 0 else 180
        pts.append((256 + r * math.cos(a), 256 + r * math.sin(a)))
    d1.polygon(pts, fill=255)
    d2.ellipse((186, 186, 326, 326), fill=255)
    return [((206, 160, 70), g), ((60, 40, 20), hole)]


def skull(color_eyes):
    def draw(new):
        sk, d1 = new(); eyes, d2 = new()
        d1.ellipse((96, 50, 416, 360), fill=255)
        d1.rectangle((160, 300, 352, 440), fill=255)
        d2.ellipse((150, 170, 240, 270), fill=255); d2.ellipse((272, 170, 362, 270), fill=255)
        d2.polygon([(256, 280), (232, 330), (280, 330)], fill=255)
        for x in range(176, 352, 36):
            d2.line([(x, 380), (x, 440)], fill=255, width=10)
        return [((232, 226, 206), sk), (color_eyes, eyes)]
    return draw


def sunburst(new):
    rays, d1 = new(); core, d2 = new()
    for i in range(12):
        a = i / 12 * 2 * math.pi
        w = 0.13
        d1.polygon([(256, 256), (256 + 250 * math.cos(a - w), 256 + 250 * math.sin(a - w)),
                    (256 + 250 * math.cos(a + w), 256 + 250 * math.sin(a + w))], fill=255)
    d2.ellipse((156, 156, 356, 356), fill=255)
    return [((246, 214, 110), rays), ((255, 244, 190), core)]


def fel_flame(new):
    outer, d1 = new(); inner, d2 = new(); horns, d3 = new()
    d1.polygon([(256, 30), (330, 170), (400, 150), (390, 330), (256, 470), (122, 330), (112, 150), (182, 170)], fill=255)
    d2.polygon([(256, 160), (310, 280), (256, 420), (202, 280)], fill=255)
    return [((60, 200, 40), outer), ((200, 255, 120), inner)]


def lava_drop(new):
    drop, d1 = new(); glow, d2 = new()
    d1.polygon([(256, 30)] + [(256 + 170 * math.sin(t / 30 * math.pi), 300 - 170 * math.cos(t / 30 * math.pi)) for t in range(-12, 13)], fill=255)
    d1.ellipse((86, 130, 426, 470), fill=255)
    d2.ellipse((170, 260, 300, 400), fill=255)
    return [((220, 70, 20), drop), ((255, 200, 60), glow)]


def anchor(new):
    a, d1 = new()
    d1.ellipse((216, 30, 296, 110), outline=255, width=22)
    d1.line([(256, 110), (256, 440)], fill=255, width=34)
    d1.line([(160, 170), (352, 170)], fill=255, width=28)
    d1.arc((80, 230, 432, 470), 20, 160, fill=255, width=32)
    d1.polygon([(90, 310), (60, 380), (130, 350)], fill=255); d1.polygon([(422, 310), (452, 380), (382, 350)], fill=255)
    return [((206, 200, 180), a)]


def spider(new):
    body, d1 = new(); legs, d2 = new(); drip, d3 = new()
    d1.ellipse((196, 120, 316, 220), fill=255); d1.ellipse((176, 200, 336, 380), fill=255)
    for side in (1, -1):
        for k, (ya, yb) in enumerate(((170, 60), (200, 150), (240, 260), (270, 380))):
            d2.line([(256, ya + 20), (256 + side * 150, ya - 30 + k * 10), (256 + side * 220, yb)], fill=255, width=16, joint="curve")
    d3.polygon([(256, 380), (226, 450), (256, 490), (286, 450)], fill=255)
    return [((34, 24, 40), legs), ((50, 34, 60), body), ((110, 230, 60), drip)]


def artichoke(new):
    base, d1 = new(); leaves, d2 = new(); frost, d3 = new()
    d1.polygon([(256, 40), (400, 220), (340, 420), (172, 420), (112, 220)], fill=255)
    for y, w in ((120, 70), (200, 110), (280, 140), (350, 120)):
        d2.arc((256 - w, y - 40, 256 + w, y + 40), 20, 160, fill=255, width=12)
    d1.rectangle((236, 410, 276, 480), fill=255)
    d3.ellipse((330, 60, 380, 110), fill=255); d3.ellipse((120, 330, 160, 370), fill=255)
    return [((110, 160, 70), base), ((60, 110, 40), leaves), ((220, 240, 255), frost)]


def wisp(new):
    halo, d1 = new(); core, d2 = new(); spark, d3 = new()
    d1.ellipse((96, 96, 416, 416), fill=255)
    d2.ellipse((186, 186, 326, 326), fill=255)
    for cx, cy, r in ((256, 256, 250), (400, 110, 70), (120, 400, 50)):
        d3.polygon([(cx, cy - r), (cx + r * 0.18, cy - r * 0.18), (cx + r, cy), (cx + r * 0.18, cy + r * 0.18),
                    (cx, cy + r), (cx - r * 0.18, cy + r * 0.18), (cx - r, cy), (cx - r * 0.18, cy - r * 0.18)], fill=255)
    return [((110, 190, 255), halo), ((200, 236, 255), spark), ((250, 254, 255), core)]


def snowflake(new):
    s, d1 = new()
    for i in range(6):
        a = i / 6 * 2 * math.pi
        x, y = 256 + 220 * math.cos(a), 256 + 220 * math.sin(a)
        d1.line([(256, 256), (x, y)], fill=255, width=26)
        for f in (0.55, 0.8):
            mx, my = 256 + 220 * f * math.cos(a), 256 + 220 * f * math.sin(a)
            for s2 in (-1, 1):
                b = a + s2 * 0.7
                d1.line([(mx, my), (mx + 60 * math.cos(b), my + 60 * math.sin(b))], fill=255, width=18)
    return [((220, 240, 255), s)]


# ---------------------------------------------------------------- bands (1024x256, a strip across the middle)

def rope(new):
    r, d1 = new(); shade, d2 = new()
    d1.rectangle((-10, 96, 1034, 160), fill=255)
    for x in range(-40, 1060, 44):
        d2.line([(x, 160), (x + 40, 96)], fill=255, width=10)
    return [((196, 160, 100), r), ((130, 96, 50), shade)]


def scales(new):
    s, d1 = new(); edge, d2 = new()
    d1.rectangle((-10, 80, 1034, 176), fill=255)
    for row, y in enumerate((80, 128)):
        for x in range(-40 + row * 32, 1060, 64):
            d2.arc((x, y - 20, x + 64, y + 44), 0, 180, fill=255, width=8)
    return [((120, 20, 18), s), ((230, 160, 60), edge)]


def rune_strip(new):
    s, d1 = new(); g, d2 = new()
    d1.rectangle((-10, 92, 1034, 164), fill=255)
    for i, x in enumerate(range(20, 1024, 70)):
        k = i % 3
        d2.line([(x, 104), (x, 152)], fill=255, width=9)
        if k == 0: d2.line([(x, 104), (x + 26, 128)], fill=255, width=8)
        elif k == 1: d2.line([(x - 16, 128), (x + 16, 128)], fill=255, width=8)
        else: d2.line([(x, 152), (x + 26, 128)], fill=255, width=8)
    return [((130, 120, 110), s), ((246, 214, 110), g)]


def checker(new):
    red, d1 = new(); white, d2 = new()
    for i, x in enumerate(range(0, 1024, 64)):
        for j, y in enumerate((72, 128)):
            (d1 if (i + j) % 2 == 0 else d2).rectangle((x, y, x + 64, y + 56), fill=255)
    return [((200, 40, 36), red), ((240, 236, 224), white)]


def zigzag(new):
    b, d1 = new(); z, d2 = new()
    d1.rectangle((-10, 84, 1034, 172), fill=255)
    pts = [(x, 104 if (x // 48) % 2 == 0 else 152) for x in range(-48, 1080, 48)]
    d2.line(pts, fill=255, width=16)
    return [((90, 56, 30), b), ((230, 200, 110), z)]


def stone_crack(new):
    s, d1 = new(); c, d2 = new()
    d1.rectangle((-10, 76, 1034, 180), fill=255)
    for x in range(40, 1024, 180):
        d2.line([(x, 76), (x + 30, 120), (x + 10, 150), (x + 50, 180)], fill=255, width=8)
    return [((140, 140, 136), s), ((70, 70, 70), c)]


def cogs(new):
    b, d1 = new(); t, d2 = new()
    d1.rectangle((-10, 104, 1034, 152), fill=255)
    for x in range(0, 1024, 48):
        d2.rectangle((x, 84, x + 24, 172), fill=255)
    return [((150, 110, 50), t), ((206, 160, 70), b)]


def bones(new):
    b, d1 = new()
    for x in range(30, 1024, 170):
        d1.line([(x + 20, 128), (x + 130, 128)], fill=255, width=26)
        for ex in (x + 20, x + 130):
            d1.ellipse((ex - 22, 96, ex + 2, 124), fill=255); d1.ellipse((ex - 22, 132, ex + 2, 160), fill=255)
    return [((232, 226, 206), b)]


def lava(new):
    rock, d1 = new(); glow, d2 = new()
    d1.rectangle((-10, 76, 1034, 180), fill=255)
    pts = [(x, 128 + (30 if (x // 70) % 2 else -30)) for x in range(-70, 1100, 70)]
    d2.line(pts, fill=255, width=20)
    return [((40, 24, 20), rock), ((255, 120, 20), glow)]


def waves(new):
    w, d1 = new(); foam, d2 = new()
    d1.rectangle((-10, 110, 1034, 180), fill=255)
    for x in range(-80, 1100, 120):
        d1.chord((x, 70, x + 120, 150), 180, 360, fill=255)
        d2.arc((x, 70, x + 120, 150), 200, 340, fill=255, width=12)
    return [((40, 110, 150), w), ((220, 240, 250), foam)]


def linen(new):
    l, d1 = new(); line, d2 = new()
    d1.rectangle((-10, 72, 1034, 184), fill=255)
    for x in range(-200, 1100, 70):
        d2.line([(x, 184), (x + 110, 72)], fill=255, width=7)
    return [((222, 206, 168), l), ((150, 130, 96), line)]


def icicles(new):
    i, d1 = new()
    d1.rectangle((-10, 60, 1034, 104), fill=255)
    for k, x in enumerate(range(0, 1024, 64)):
        d1.polygon([(x + 6, 104), (x + 58, 104), (x + 32, 160 + (40 if k % 2 else 0))], fill=255)
    return [((210, 236, 255), i)]


def fel_band(new):
    b, d1 = new(); f, d2 = new()
    d1.rectangle((-10, 100, 1034, 156), fill=255)
    for x in range(0, 1024, 80):
        d2.polygon([(x + 10, 110), (x + 40, 50), (x + 70, 110)], fill=255)
    return [((30, 30, 30), b), ((90, 220, 50), f)]


def lich_helm(new):
    """The Lich King's spiked helm with glowing eyes (The Birth of the Lich King)."""
    h, d1 = new(); e, d2 = new(); g, d3 = new()
    # crown spikes
    for x, top in ((110, 60), (178, 30), (256, 10), (334, 30), (402, 60)):
        d1.polygon([(x - 34, 250), (x, top), (x + 34, 250)], fill=255)
    # helm face: wide brow narrowing to a pointed chin
    d1.polygon([(90, 220), (422, 220), (400, 340), (330, 420), (256, 500), (182, 420), (112, 340)], fill=255)
    # dark face slot
    d2.polygon([(150, 290), (362, 290), (330, 360), (256, 440), (182, 360)], fill=255)
    # glowing eyes
    d3.polygon([(170, 300), (240, 318), (226, 340), (180, 326)], fill=255)
    d3.polygon([(342, 300), (272, 318), (286, 340), (332, 326)], fill=255)
    return [((120, 140, 160), h), ((14, 18, 26), e), ((130, 220, 255), g)]


def frostmourne(new):
    """Frostmourne, point down, with frost-blue runes on the blade."""
    b, d1 = new(); hilt, d2 = new(); r, d3 = new()
    d1.polygon([(206, 150), (306, 150), (290, 440), (256, 505), (222, 440)], fill=255)
    d2.polygon([(110, 120), (402, 120), (360, 170), (152, 170)], fill=255)   # cross-guard
    d2.polygon([(120, 120), (90, 60), (170, 110)], fill=255); d2.polygon([(392, 120), (422, 60), (342, 110)], fill=255)
    d2.rectangle((236, 40, 276, 120), fill=255)                              # grip
    d2.ellipse((222, 6, 290, 66), fill=255)                                  # pommel
    for y in range(200, 420, 48):
        d3.line([(256, y), (256, y + 26)], fill=255, width=12)
        d3.line([(240, y + 6), (272, y + 20)], fill=255, width=9)
    return [((170, 190, 210), b), ((70, 80, 96), hilt), ((120, 220, 255), r)]


def frost_runes(new):
    """A dark saronite strip with glowing frost runes."""
    s, d1 = new(); g, d2 = new()
    d1.rectangle((-10, 92, 1034, 164), fill=255)
    for i, x in enumerate(range(24, 1024, 64)):
        k = i % 4
        if k == 0: d2.polygon([(x, 104), (x + 16, 128), (x, 152), (x - 16, 128)], outline=255, width=7)
        elif k == 1: d2.line([(x - 14, 108), (x + 14, 148)], fill=255, width=8); d2.line([(x + 14, 108), (x - 14, 148)], fill=255, width=8)
        elif k == 2: d2.line([(x, 104), (x, 152)], fill=255, width=8); d2.line([(x - 14, 116), (x + 14, 116)], fill=255, width=7)
        else: d2.line([(x - 12, 104), (x + 12, 128), (x - 12, 152)], fill=255, width=8)
    return [((40, 48, 60), s), ((130, 220, 255), g)]


def frostmourne_band(new):
    """Frostmourne lying across the top of the spine, hilt to the left, icicles hanging from the blade."""
    b, d1 = new(); hilt, d2 = new(); r, d3 = new(); ice, d4 = new()
    d1.polygon([(250, 70), (930, 70), (1015, 105), (930, 140), (250, 140)], fill=255)          # blade
    d2.polygon([(200, 20), (250, 50), (250, 160), (200, 190), (225, 105)], fill=255)          # cross-guard
    d2.polygon([(200, 20), (160, 0), (215, 60)], fill=255); d2.polygon([(200, 190), (160, 210), (215, 150)], fill=255)
    d2.rectangle((70, 85, 205, 125), fill=255)                                                # grip
    d2.ellipse((10, 70, 80, 140), fill=255)                                                   # pommel
    for x in range(300, 900, 60):                                                             # runes
        d3.line([(x, 105), (x + 30, 105)], fill=255, width=12)
        d3.line([(x + 8, 88), (x + 22, 122)], fill=255, width=9)
    for k, x in enumerate(range(260, 960, 44)):                                               # icicles
        d4.polygon([(x, 138), (x + 36, 138), (x + 18, 190 + (45 if k % 2 else 0))], fill=255)
    return [((210, 236, 255), ice), ((170, 190, 210), b), ((70, 80, 96), hilt), ((120, 220, 255), r)]


ICONS = {"EmeraldEye": emerald_eye, "FishHook": fish_hook, "DragonClaw": dragon_claw, "TitanRune": titan_rune,
         "CookPot": cook_pot, "Bomb": bomb, "PotatoSkull": potato_skull, "Tusks": tusks, "ReptileEye": reptile_eye,
         "Gear": gear, "Deathstone": skull((80, 230, 90)), "Sunburst": sunburst, "Skull": skull((30, 20, 20)),
         "FelFlame": fel_flame, "LavaDrop": lava_drop, "Anchor": anchor, "Spider": spider, "Artichoke": artichoke,
         "Wisp": wisp, "Snowflake": snowflake, "LichHelm": lich_helm, "Frostmourne": frostmourne}
BANDS = {"Rope": rope, "Scales": scales, "RuneStrip": rune_strip, "Checker": checker, "Zigzag": zigzag,
         "StoneCrack": stone_crack, "Cogs": cogs, "Bones": bones, "Lava": lava, "Waves": waves, "Linen": linen,
         "Icicles": icicles, "FelBand": fel_band, "FrostRunes": frost_runes, "Frostmourne": frostmourne_band}
only = set(sys.argv[3:])
for k, f in ICONS.items():
    if not only or k in only: icon("Cover_" + k, f)
for k, f in BANDS.items():
    if not only or k in only: band("Band_" + k, f)
print("drew", len(ICONS), "icons and", len(BANDS), "bands")
