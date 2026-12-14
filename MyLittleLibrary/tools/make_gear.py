"""Draw the settings cog: a yellow, stylized gear (our own art), saved as a 64x64 32-bit TGA with alpha.

Usage: python -I make_gear.py <out.tga>
WoW loads uncompressed 32-bit TGA files with power-of-two sizes as textures.
"""
import math, struct, sys

N, SS = 64, 4                     # size, supersampling per axis
TEETH = 8
R_OUT, R_ROOT, R_HOLE = 29.0, 22.0, 8.0   # tooth tip, gear body, centre hole
R_RIM = 13.5                      # inner ring line

def tooth_radius(a):
    """Radius of the gear outline at angle a: flat-topped teeth with slanted sides."""
    t = (a * TEETH / (2 * math.pi)) % 1.0     # 0..1 across one tooth period
    d = abs(t - 0.5) * 2                       # 0 at tooth centre, 1 at the gap centre
    if d < 0.38: return R_OUT
    if d < 0.62: return R_OUT - (R_OUT - R_ROOT) * (d - 0.38) / 0.24
    return R_ROOT

def shade(x, y):
    """Colour and coverage at a sample point (centre at 0,0)."""
    r = math.hypot(x, y)
    if r < R_HOLE: return None
    a = math.atan2(y, x)
    edge = tooth_radius(a)
    if r > edge: return None
    # Dark outline near every edge.
    if r > edge - 1.6 or r < R_HOLE + 1.6 or abs(r - R_RIM) < 0.8:
        return (70, 40, 0)
    # Yellow-gold body, lit from the top left.
    light = 0.5 + 0.5 * ((-x - y) / (math.hypot(x, y) + 1e-6)) * min(1.0, r / R_OUT)
    base = (255, 205, 40)
    hi = (255, 245, 170)
    lo = (200, 130, 10)
    if light > 0.5:
        k = (light - 0.5) * 2
        return tuple(int(base[i] + (hi[i] - base[i]) * k * 0.6) for i in range(3))
    k = (0.5 - light) * 2
    return tuple(int(base[i] + (lo[i] - base[i]) * k) for i in range(3))

def main(out):
    px = bytearray()
    c = (N - 1) / 2
    for row in range(N):                 # TGA origin bottom-left: write bottom row first
        y = (N - 1 - row) - c
        for col in range(N):
            x = col - c
            acc, n = [0, 0, 0], 0
            for sy in range(SS):
                for sx in range(SS):
                    s = shade(x + (sx + 0.5) / SS - 0.5, -(y + (sy + 0.5) / SS - 0.5))
                    if s:
                        n += 1
                        for i in range(3): acc[i] += s[i]
            if n:
                r, g, b = (v // n for v in acc)
                px += bytes((b, g, r, 255 * n // (SS * SS)))
            else:
                px += bytes((0, 0, 0, 0))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, N, N, 32, 8)
    open(out, "wb").write(header + px)

main(sys.argv[1])
