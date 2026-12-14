"""Measure how far the spine titles sit from the middle of each spine, from a bookshelf screenshot.

Usage: python -I measure_spines.py <screenshot.png> <text top y> <text bottom y> <spine row y>
  text top/bottom: a band of rows that crosses the titles; spine row y: a row inside the spines
  (below the text, above the bottom band) used to find each spine's edges.
Prints, per spine: its edges and middle, the text's left/right and middle, and the offset
(text middle minus spine middle) in screen pixels; positive means the text sits right of centre.
Divide by the UI scale (shelf plank width in pixels / 544) to get game units.
"""
import zlib, struct, sys
def load(p):
    b=open(p,"rb").read(); i=8; idat=b""
    while i<len(b):
        n,t=struct.unpack(">I4s",b[i:i+8]); d=b[i+8:i+8+n]; i+=12+n
        if t==b"IHDR": w,h,bd,ct=struct.unpack(">IIBB",d[:10])
        elif t==b"IDAT": idat+=d
    bpp={2:3,6:4}[ct]; raw=zlib.decompress(idat); rows=[]; prev=bytearray(w*bpp); k=0
    for y in range(h):
        f=raw[k]; k+=1; line=bytearray(raw[k:k+w*bpp]); k+=w*bpp
        for x in range(len(line)):
            a=line[x-bpp] if x>=bpp else 0; c=prev[x-bpp] if x>=bpp else 0; up=prev[x]
            if f==1: line[x]=(line[x]+a)&255
            elif f==2: line[x]=(line[x]+up)&255
            elif f==3: line[x]=(line[x]+(a+up)//2)&255
            elif f==4:
                p=a+up-c; pa,pb,pc=abs(p-a),abs(p-up),abs(p-c)
                line[x]=(line[x]+(a if pa<=pb and pa<=pc else up if pb<=pc else c))&255
        rows.append(line); prev=line
    return w,h,bpp,rows

def main():
    path, y0, y1, yb = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4])
    w, h, bpp, rows = load(path)
    def px(x, y): r = rows[y]; return r[x * bpp], r[x * bpp + 1], r[x * bpp + 2]
    edges = [x for x in range(1, w) if sum(abs(a - b) for a, b in zip(px(x - 1, yb), px(x, yb))) > 40]
    bright = [x for x in range(w) if sum(1 for y in range(y0, y1) if sum(px(x, y)) > 560) >= 2]
    # spines: gaps of more than 20 px between edges
    spans = [(a, b) for a, b in zip(edges, edges[1:]) if b - a > 20]
    offs = []
    for a, b in spans:
        t = [x for x in bright if a < x < b]
        if not t: continue
        mid, tm = (a + b) / 2, (min(t) + max(t)) / 2
        offs.append(tm - mid)
        print("spine %4d-%4d mid %6.1f  text %4d-%4d mid %6.1f  offset %+.1f" % (a, b, mid, min(t), max(t), tm, tm - mid))
    if offs: print("mean offset %+.2f px over %d spines" % (sum(offs) / len(offs), len(offs)))

main()
