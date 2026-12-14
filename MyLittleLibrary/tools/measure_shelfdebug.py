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
w,h,bpp,rows=load(sys.argv[1]); x0,x1,y0,y1,ex0,ex1=map(int,sys.argv[2:8])
def px(x,y): r=rows[y]; return r[x*bpp],r[x*bpp+1],r[x*bpp+2]
cy=[x for x in range(x0,x1) if sum(1 for y in range(y0,y1) if (lambda c: c[0]<90 and c[1]>180 and c[2]>180)(px(x,y)))>(y1-y0)*0.5]
red=[x for x in range(x0,x1) if sum(1 for y in range(y0,y1) if (lambda c: c[0]>200 and c[1]<60 and c[2]<60)(px(x,y)))>(y1-y0)*0.3]
def white(c): return c[0]>215 and c[1]>205 and c[2]>180 and abs(c[0]-c[2])<60
txt={x:sum(1 for y in range(y0,y1) if not(ex0<=y<ex1) and white(px(x,y))) for x in range(x0,x1)}
def group(xs):
    g=[];s=p=None
    for x in xs:
        if s is None: s=p=x
        elif x>p+1: g.append((s+p)/2); s=p=x
        else: p=x
    if s is not None: g.append((s+p)/2)
    return g
cyan=group(cy); reds=group(red)
print("red",reds); print("cyan",cyan)
offs=[]
for c in cyan:
    # text column around this cyan line: weighted centre of white pixels within +-8 px
    ws=[(x,txt[x]) for x in range(int(c)-8,int(c)+9) if x in txt]
    tot=sum(n for _,n in ws)
    if tot: m=sum(x*n for x,n in ws)/tot; offs.append(m-c); print("cyan %.1f text centre %.1f off %+.2f"%(c,m,m-c))
print("mean %+.2f px"%(sum(offs)/len(offs)))
