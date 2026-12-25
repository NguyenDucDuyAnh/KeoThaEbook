#!/usr/bin/env python3
"""Kéo Thả Ebook: phần xử lý sách dùng chung cho Windows, Linux và macOS.

Không chạy trực tiếp. KeoThaEbook.ps1 / KeoThaEbook.sh gọi nó bằng Python có sẵn trong Calibre:

  calibre-debug -e KeoThaEbook-sach.py -- xep DANH_SACH KET_QUA [--koreader] [--quet] [--ca-ngan] [--pdf-cu]
      Xem từng file rồi quyết định: chép thẳng hay chuyển, để đọc bằng Kindle hay KOReader.
      DANH_SACH: mỗi dòng "F<tab>đường dẫn" (file thả lẻ) hoặc "D<tab>đường dẫn" (lấy từ thư mục).
      KET_QUA:   mỗi dòng "nơi đến<tab>cách làm<tab>lý do", đúng thứ tự.

  calibre-debug -e KeoThaEbook-sach.py -- pdf SACH.pdf THU_MUC_TAM TEN_SACH
      PDF có chữ -> THU_MUC_TAM/sach.html (câu văn liền mạch) và bia.jpg.

Phải chạy được trên Python 3.8 (Calibre 5) trở lên và chỉ dùng thư viện chuẩn.
Bản quyền (c) 2026 Nguyễn Đức Duy Anh. Điều khoản: xem LICENSE.txt.
"""
import html, os, re, shutil, struct, subprocess, sys, tempfile, time, unicodedata, zipfile
from collections import Counter
from concurrent.futures import ThreadPoolExecutor


def tool(name):
    """pdftohtml / pdftoppm / pdfinfo đi kèm Calibre (hoặc của hệ thống nếu Calibre cài từ kho Linux)."""
    try:
        from calibre.ebooks.pdf.pdftohtml import PDFTOHTML
        base = os.path.dirname(PDFTOHTML)
    except ImportError:
        base = os.environ.get("KTE_PDF_TOOLS", "")
    exe = name + (".exe" if os.name == "nt" else "")
    full = os.path.join(base, exe)
    return full if base and os.path.exists(full) else (shutil.which(name) or exe)


def run(name, args, cwd=None, timeout=None):
    return subprocess.run([tool(name)] + args, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, cwd=cwd, timeout=timeout)


def progress(n):
    print("%d%% " % n, flush=True)   # script chính đọc phần trăm từ dòng này


plain=lambda s: re.sub(r"\s+"," ",html.unescape(re.sub("<[^>]+>","",s))).strip()
END=re.compile(r'[.!?:;…]["”’»)\]*]*\d{0,2}$')
BUL=re.compile(r"^([•●▪■◦*+–—-]|\d{1,3}[.)]|[a-zđ][.)])\s"); DOT="•●▪■◦"
mode=lambda it,d=0: (Counter(it).most_common(1) or [(d,0)])[0][0]
def parse(path):
    for p in open(path,encoding="utf-8",errors="replace").read().split("<page ")[1:]:
        W=int(re.search(r'width="(\d+)"',p)[1]); H=int(re.search(r'height="(\d+)"',p)[1]); E=[]
        for m in re.finditer(r'<text top="(-?\d+)" left="(-?\d+)" width="(-?\d+)" height="(\d+)" font="\d+">(.*?)</text>',p,re.S):
            t,l,w,h=map(int,m.groups()[:4]); s=re.sub(r"</?a[^>]*>","",m[5])
            if plain(s) in ("","|") or w<=0 or not(0<=t<H): continue
            E.append((t,l,l+w,h,s))
        yield W,H,E
def split_cols(W,H,E0):
    """Gộp mảnh chữ rời thành đoạn dòng trước, vì nhiều PDF cắt vụn từng từ."""
    segs=[]
    for a in base_lines(E0):
        g=[]
        for c in a["c"]:
            if g and c[0]-g[-1][1]<a["h"]*1.1: g[-1][1]=max(g[-1][1],c[1]); g[-1][2].append(c)
            else: g.append([c[0],c[1],[c]])
        for l,r,cs in g: segs.append((a["t"],l,r,a["h"],cs))
    R,sp=split_cols1(W,H,segs)
    return [[(round(c[4]-c[2]*.8),c[0],c[1],c[2],c[3]) for s in r for c in s[4]] for r in R],sp
def split_cols1(W,H,E):
    """Trả về các vùng theo thứ tự đọc. Cột thật: hai bên đều nhiều dòng, dòng dài gần kín cột."""
    if len(E)<16: return [E],False
    best=None; x0=min(e[1] for e in E); x1=max(e[2] for e in E)
    for x in range(int(x0+(x1-x0)*.35),int(x0+(x1-x0)*.65),3):
        cross=sum(e[1]<x-1 and e[2]>x+1 for e in E); 
        k=(cross,abs(x-(x0+x1)/2))
        if best is None or k<best[0]: best=(k,x)
    (cross,_),x=best
    Lf=[e for e in E if e[2]<=x+1]; Rt=[e for e in E if e[1]>=x-1]
    spr=W>H*1.15 and cross==0
    if min(len(Lf),len(Rt))<4 or cross>len(E)*.25: return [E],False
    def fill(S,a,b):   # tỉ lệ dòng phủ gần kín bề ngang cột
        rows={}
        for e in S: rows.setdefault(round((e[0]+e[3])/6),[]).append(e)
        c=[max(e[2] for e in r)-min(e[1] for e in r) for r in rows.values()]
        return sum(v>(b-a)*.75 for v in c)/len(c)
    q=lambda v,p: sorted(v)[min(len(v)-1,int(len(v)*p))]
    a0,a1,b0,b1=q([e[1] for e in Lf],.1),q([e[2] for e in Lf],.9),q([e[1] for e in Rt],.1),q([e[2] for e in Rt],.9)
    if min(a1-a0,b1-b0)<(x1-x0)*.25: return [E],False
    need=.25 if spr else .45
    if fill(Lf,a0,a1)<need or fill(Rt,b0,b1)<need: return [E],False
    if cross==0: return [Lf,Rt],W>H*1.15
    sp=sorted((e for e in E if e[1]<x-1 and e[2]>x+1),key=lambda e:e[0]); out=[]; rest=[e for e in E if e not in sp]
    for s in sp+[None]:
        y=s[0] if s else 1e9
        band=[e for e in rest if e[0]<y]; rest=[e for e in rest if e[0]>=y]
        for part in([e for e in band if e[2]<=x+1],[e for e in band if e[1]>=x-1]):
            if part: out.append(part)
        if s: out.append([s])
    return out,False
def base_lines(E):
    L=[]
    for t,l,r,h,s in sorted(E,key=lambda e:(e[0]+e[3]*.8,e[1])):
        b=t+h*.8
        q=next((a for a in reversed(L[-4:]) if abs(a["b"]-b)<min(h,a["h"])*.4 or (t<a["b"] and b>a["t"]+a["h"]*.3 and min(h,a["h"])<max(h,a["h"])*.8 and abs(a["b"]-b)<a["h"]*.6)),None)
        if q: q["c"].append((l,r,h,s,b)); q["l"]=min(q["l"],l); q["r"]=max(q["r"],r)
        else: L.append(dict(t=t,b=b,l=l,r=r,h=h,c=[(l,r,h,s,b)]))
    for a in L:
        a["c"].sort(key=lambda c:c[0]); a["h"]=max(a["c"],key=lambda c:c[1]-c[0])[2]
        g=[]
        for l,r,h,s,b in a["c"]:
            if h<a["h"]*.8 and b<a["b"]-1 and re.fullmatch(r"\d{1,3}",plain(s)): s=f"<sup>{plain(s)}</sup>"
            if g and l-g[-1][1]<a["h"]*1.3: g[-1][2]+=(" " if l-g[-1][1]>a["h"]*.15 else "")+s; g[-1][1]=max(g[-1][1],r)
            else: g.append([l,r,s])
        a["cells"]=g; a["s"]=" ".join(x[2] for x in g)
    return L
def base_tables(L):
    """Gộp chuỗi dòng nhiều ô thành bảng. Các cột phải có khe trống thẳng hàng suốt bảng."""
    out=[]; i=0; N=len(L)
    def cells(a):
        g=[]
        for l,r,h,s,b in a["c"]:
            if g and l-g[-1][1]<a["h"]*.3: g[-1][1]=max(r,g[-1][1]); g[-1][2]+=" "*(l-g[-1][1]>0)+s
            else: g.append([l,r,s,b,h])
        return g
    C=[cells(a) for a in L]
    while i<N:
        if len(C[i])<2: out.append(L[i]); i+=1; continue
        # lùi lại: dòng đầu của ô dài hơn có thể nằm ngay trên
        j=i; last=i
        while j<N and j-last<=4 and (j==i or L[j]["b"]-L[j-1]["b"]<L[j]["h"]*3):
            if len(C[j])>1: last=j
            j+=1
        best=None
        for e in range(last+1,i+2,-1):
            blk=range(i,e); multi=sum(len(C[k])>1 for k in blk)
            if multi<3 or multi<len(blk)*.4: continue
            iv=[]
            for l,r in sorted((c[0],c[1]) for k in blk for c in C[k]):
                if iv and l<iv[-1][1]+3: iv[-1][1]=max(iv[-1][1],r)
                else: iv.append([l,r])
            if 2<=len(iv)<=10: best=(e,iv); break
        if best:
            e,iv=best; n=len(iv); items=[]
            for k in range(i,e):
                for c in C[k]: items.append((next(q for q in range(n) if iv[q][0]<=c[0]<=iv[q][1]),c[3]-c[4]*.8,c[3]+c[4]*.2,c[2]))
            c0=[plain(x[3]) for x in items if x[0]==0]
            lst=n==2 and sum(bool(re.fullmatch(r"[•●▪■◦*+–—-]|\(?\w{1,3}[.)]",x)) for x in c0)>=len(c0)*.6
            wide=n==2 and min(v[1]-v[0] for v in iv)>12*L[i]["h"] and len(items)>=8 and sum(len(plain(x[3]))>25 for x in items)>len(items)*.65
            if wide:   # thật ra là hai cột chữ: đọc hết cột trái rồi tới cột phải
                for q in(0,1):
                    for k in range(i,e):
                        cs=[c for c in C[k] if iv[q][0]<=c[0]<=iv[q][1]]
                        if cs: out.append(dict(t=L[k]["t"],b=cs[0][3],l=cs[0][0],r=cs[-1][1],h=L[k]["h"],s=" ".join(c[2] for c in cs),cells=cs,c=L[k]["c"],W2=iv[q][1]))
                i=e; continue
            if best:   # ô trong một cột phải thẳng hàng (trái hoặc giữa), và không để trống quá nhiều
                good=0
                for q in range(n):
                    cs=[c for k in range(i,e) for c in C[k] if iv[q][0]<=c[0]<=iv[q][1]]
                    al=max(Counter(round(c[0]/4) for c in cs).most_common(1)[0][1],Counter(round((c[0]+c[1])/8) for c in cs).most_common(1)[0][1])
                    good+=al>=len(cs)*.6
                if good<n or sum(len(C[k])>1 for k in range(i,e))<(e-i)*(.6 if n==2 else .4): best=None
            if lst: best=None
        if not best: out.append(L[i]); i+=1; continue
        ys=sorted({(x[1],x[2]) for x in items}); G=[]; end=ys[0][1]
        for t,b in ys[1:]: 
            G.append((t-end,t)); end=max(end,b)
        pos=sorted(g for g,_ in G); h=L[i]["h"]; lo=pos[0] if pos else 0; cut=[t for g,t in G if g>lo+h*.25]
        if not cut:
            if sum(len(C[k])>=max(2,n-1) for k in range(i,e))>=(e-i)*.7 : cut=[t for g,t in G if g>-h*.5]
            else: cut=sorted(x[1] for x in items if x[0]==0)[1:]
        rows=[[""]*n for _ in range(len(cut)+1)]
        for q,t,b,s in sorted(items,key=lambda x:x[1]):
            k=sum(t>=y-1 for y in cut); rows[k][q]=(rows[k][q]+" "+s).strip()
        rows=[r for r in rows if any(r)]
        out.append(dict(table=rows,t=L[i]["t"],b=L[e-1]["b"],l=L[i]["l"],r=L[e-1]["r"],h=h,s="")); i=e
    return out

def pages(pdf,f=None,l=None,cwd=None):
    a=["-gray","-r","108"]+(["-f",str(f)] if f else [])+(["-l",str(l)] if l else [])+[pdf]
    d=run("pdftoppm",a,cwd=cwd).stdout; p=0
    while p<len(d):
        m=re.compile(rb"P5\s+(\d+)\s+(\d+)\s+255\s").match(d,p)
        if not m: break
        W,H=int(m[1]),int(m[2]); q=m.end(); yield W,H,d[q:q+W*H]; p=q+W*H
DARK=bytes(1 if i<190 else 0 for i in range(256))
def runs(line,rx): return [(m.start(),m.end()) for m in rx.finditer(line)]
def merge(L):  # gộp đường dày nhiều điểm ảnh: (vị trí, a, b)
    out=[]
    for p,a,b in sorted(L):
        q=next((o for o in out if p-o[1]<=2 and a<o[3]+3 and b>o[2]-3),None)
        if q: q[1]=p; q[2]=min(a,q[2]); q[3]=max(b,q[3])
        else: out.append([p,p,a,b])
    return [((o[0]+o[1])/2,o[2],o[3],o[1]-o[0]+1) for o in out if o[1]-o[0]<8]
def grids(W,H,d):
    """Trả về các bảng kẻ: (xs, ys, hàm có-vạch-dọc)"""
    d=d.translate(DARK); rh=re.compile(rb"\x01{40,}"); rv=re.compile(rb"\x01{14,}")
    hs=merge([(y,a,b) for y in range(H) for a,b in runs(d[y*W:(y+1)*W],rh)])
    if len(hs)<3: return []
    vs=[v for v in merge([(x,a,b) for x in range(W) for a,b in runs(d[x::W],rv)]) if v[3]<=5]
    # đường dọc thật phải nối từ đường ngang này tới đường ngang khác (loại nét chữ)
    vs=[v for v in vs if sum(h[1]-4<=v[0]<=h[2]+4 and min(abs(v[1]-h[0]),abs(v[2]-h[0]))<=5 for h in hs)>=2]
    g=[]; used=set()
    # nhóm các đường ngang nối với nhau qua đường dọc
    par=list(range(len(hs)))
    def f(i):
        while par[i]!=i: i=par[i]
        return i
    touch=[[i for i,h in enumerate(hs) if h[1]-4<=v[0]<=h[2]+4 and v[1]-4<=h[0]<=v[2]+4] for v in vs]
    for t in touch:
        for a in t[1:]: par[f(a)]=f(t[0])
    for root in {f(i) for i in range(len(hs))}:
        I=[i for i in range(len(hs)) if f(i)==root]; V=[v for v,t in zip(vs,touch) if t and f(t[0])==root]
        def uniq(z):
            o=[]
            for q in sorted(z):
                if not o or q-o[-1]>5: o.append(q)
            return o
        ys=uniq(hs[i][0] for i in I); xs=uniq(v[0] for v in V)
        if len(ys)>=3 and len(xs)>=3 and ys[-1]-ys[0]>30: g.append((xs,ys,V,[hs[i] for i in I]))
    return g

def allgrids(pdf,n,cwd,step=8):
    """Lưới bảng của mọi trang: {trang: (W,H,[lưới])}. Chia cụm trang, tối đa 4 tiến trình."""
    done=[0]
    def one(a):
        r=[(a+i,W,H,grids(W,H,d)) for i,(W,H,d) in enumerate(pages(pdf,a,min(n,a+step-1),cwd))]
        done[0]+=step; progress(min(90,5+85*done[0]//max(n,1))); return r
    with ThreadPoolExecutor(min(4,os.cpu_count() or 1)) as e: return {p:(W,H,G) for r in e.map(one,range(1,n+1,step)) for p,W,H,G in r}

AB="abcdefghij"; MARK="\u2402"
enc=lambda n:MARK+"".join(AB[int(c)] for c in str(n)); 
def dec(s):
    m=re.fullmatch(MARK+"([a-j]+)",plain(s)); return int("".join(str(AB.index(c)) for c in m[1])) if m else None
def split_at(e,xs):
    """Cắt mẩu chữ vắt qua đường kẻ dọc, tại khoảng trắng gần nhất."""
    t,l,r,h,s=e
    for x in xs:
        if l+4<x<r-4:
            if "<" in s: 
                tag=re.fullmatch(r"((?:<[^>]+>)*)([^<]*)((?:</[^>]+>)*)",s)
                if not tag: return [e]
                A,s0,Z=tag.groups()
            else: A,s0,Z="",s,""
            sp=[m.start() for m in re.finditer(" +",s0.rstrip()) if m.start()>0]
            if not sp: return [e]
            k=min(sp,key=lambda k:abs(l+(r-l)*k/len(s0)-x))
            if abs(l+(r-l)*k/len(s0)-x)>max(30,(r-l)*.15): return [e]
            return [(t,l,min(r,int(x)-3),h,A+s0[:k]+Z)]+split_at((t,int(x)+3,r,h,A+s0[k:].strip()+Z),xs)
    return [e]
def sup(L):
    """Ký hiệu mũ / chỉ số nằm lệch dòng: gộp vào dòng chữ chính."""
    out=[]
    for a in L:
        p=out[-1] if out else None
        if p and min(p["t"]+p["h"],a["t"]+a["h"])-max(p["t"],a["t"])>=.4*min(p["h"],a["h"]) and (len(plain(a["s"]))<=2 or len(plain(p["s"]))<=2) and p["h"]!=a["h"]:
            x,y=(p,a) if p["h"]>a["h"] else (a,p); tag="sup" if y["b"]<x["b"] else "sub"
            k=f"<{tag}>{plain(y['s'])}</{tag}>"; x["s"]=k+x["s"] if y["l"]<x["l"] else x["s"].rstrip()+k; out[-1]=x
        else: out.append(a)
    return out
def fill(grid,E):
    xs,ys,V,Hs=grid; n,m=len(xs)-1,len(ys)-1
    wall=lambda i,j:any(abs(v[0]-xs[i])<=5 and v[1]<=(ys[j]+ys[j+1])/2<=v[2] for v in V)
    floor=lambda i,j:any(abs(h[0]-ys[j])<=5 and h[1]-3<=(xs[i]+xs[i+1])/2<=h[2]+3 for h in Hs)
    own={}; cells=[]
    for j in range(m):
        for i in range(n):
            if (i,j) in own: continue
            a=i+1
            while a<n and not wall(a,j) and (a,j) not in own: a+=1
            b=j+1
            while b<m and not any(floor(q,b) for q in range(i,a)): b+=1
            c=dict(i=i,j=j,cs=a-i,rs=b-j,e=[]); cells.append(c)
            for q in range(i,a):
                for w in range(j,b): own[q,w]=c
    for e0 in E:
        yc=e0[0]+e0[3]*.5; j=next((j for j in range(m) if ys[j]<=yc<ys[j+1]),None)
        if j is None: j=0 if yc<ys[0] else m-1
        bars=[xs[i] for i in range(1,n) if wall(i,j)]
        for e in split_at(e0,bars):
            xc=(max(e[1],xs[0])+min(e[2],xs[-1]))/2; i=next((i for i in range(n) if xs[i]<=xc<xs[i+1]),n-1); own[i,j]["e"].append(e)
    rows=[[] for _ in range(m)]
    for c in cells:
        s="<br/>".join(a["s"].strip() for a in base_lines(c["e"])) if c["e"] else ""
        # dòng gần kín bề ngang ô là do tự xuống dòng: nối lại
        L=sup(base_lines(c["e"])) if c["e"] else []; s=""; w=xs[c["i"]+c["cs"]]-xs[c["i"]]
        for k,a in enumerate(L):
            if k:
                nxt=plain(a["s"]).split(" ")[0]; room=xs[c["i"]+c["cs"]]-L[k-1]["r"]; cw=(a["r"]-a["l"])/max(1,len(plain(a["s"])))
                s+=" " if room<(len(nxt)+3)*cw+14 else "<br/>"
            s+=a["s"].strip()
        c["s"]=s; rows[c["j"]].append(c)
    return rows
def floats(E,body):
    """Khối chữ khác kiểu (đậm / khác cỡ), từ 2 dòng, đứng cạnh chữ thường: ô trích dẫn."""
    odd=lambda e:("<b>" in e[4] or abs(e[3]-body)>=3)
    A=[e for e in E if odd(e)]; O=[e for e in E if not odd(e)]
    par=list(range(len(A)))
    def f(i):
        while par[i]!=i: i=par[i]
        return i
    for i,a in enumerate(A):
        for j in range(i):
            b=A[j]
            if a[1]<b[2]+9 and b[1]<a[2]+9 and a[0]<b[0]+b[3]+body*.8 and b[0]<a[0]+a[3]+body*.8: par[f(i)]=f(j)
    out=[]
    for r in {f(i) for i in range(len(A))}:
        S=[a for i,a in enumerate(A) if f(i)==r]; y0=min(e[0] for e in S); y1=max(e[0]+e[3] for e in S); x0=min(e[1] for e in S); x1=max(e[2] for e in S)
        if len({e[0]//6 for e in S})<3 or y1-y0<body*2.2: continue
        if any(e[1]<x1-2 and e[2]>x0+2 and e[0]+e[3]*.5>y0 and e[0]+e[3]*.5<y1 for e in O): continue
        tx=plain(" ".join(e[4] for e in S)); let=len(re.findall(r"[^\W\d_]",tx))
        if let<40 or x1-x0<body*4 or let<len({e[0]//6 for e in S})*5: continue
        side=[e for e in O if e[0]<y1 and e[0]+e[3]>y0]
        if len({e[0]//6 for e in side})<2 or min(max(e[1]-x1,x0-e[2]) for e in side)<6: continue
        # nuốt luôn mẩu trang trí ngay trên ô
        out.append((x0,y0,x1,y1,S))
    return out
def images(xml,npages):
    """Ảnh trên từng trang: {trang: [(x0,y0,x1,y1,[file])]}; gộp các mảnh dính nhau, bỏ hình trang trí lặp lại."""
    R={}; seen=Counter()
    for i,p in enumerate(open(xml,encoding="utf-8",errors="replace").read().split("<page ")[1:]):
        W=int(re.search(r'width="(\d+)"',p)[1]); H=int(re.search(r'height="(\d+)"',p)[1]); B=[]
        for t,l,w,h,src in re.findall(r'<image top="(-?\d+)" left="(-?\d+)" width="(-?\d+)" height="(-?\d+)" src="([^"]+)"',p):
            x0,y0=max(0,int(l)),max(0,int(t)); x1,y1=min(W,int(l)+int(w)),min(H,int(t)+int(h))
            if x1-x0<24 or y1-y0<4: continue
            f=[html.unescape(src)]; again=True
            while again:      # gộp mảnh ảnh liền kề
                again=False
                for b in B:
                    if x0<=b[2]+2 and x1>=b[0]-2 and y0<=b[3]+2 and y1>=b[1]-2:
                        B.remove(b); x0,y0,x1,y1=min(x0,b[0]),min(y0,b[1]),max(x1,b[2]),max(y1,b[3]); f=b[4]+f; again=True; break
            B.append((x0,y0,x1,y1,f))
        R[i]=[b for b in B if b[3]-b[1]>=24]
        for b in R[i]: seen[tuple(v//6 for v in b[:4])]+=1
    lim=max(3,npages*.2)
    return {i:[b for b in B if seen[tuple(v//6 for v in b[:4])]<lim] for i,B in R.items()}
def rebuild(pdf,xml,cwd,title,author,info):
    def fix(s):   # dấu tiếng Việt rời -> liền; ký hiệu font Wingdings/Symbol
        s=unicodedata.normalize("NFC",s); s=re.sub("[\uf0b7\uf0a7\uf076]","•",s); return re.sub("[\ue000-\uf8ff]","",s)
    P=[(W,H,[e for e in ((a,b,c,d,fix(t)) for a,b,c,d,t in E) if plain(e[4])]) for W,H,E in parse(xml)]; allh=Counter()
    for _,_,E in P:
        for e in E: allh[e[3]]+=len(plain(e[4]))
    body=allh.most_common(1)[0][0]
    def dropcap(E):
        """Chữ cái đầu đoạn phóng to: ghép lại vào dòng bên cạnh, và coi các dòng cạnh nó như sát lề."""
        for c in [e for e in E if e[3]>=body*1.7 and re.fullmatch(r"[^\W\d_]",plain(e[4]))]:
            nb=[e for e in E if e is not c and e[3]<body*1.5 and e[0]+e[3]*.5>c[0] and e[0]+e[3]*.5<c[0]+c[3] and e[1]>=c[2]-6]
            if not nb: continue
            x=min(e[1] for e in nb if e[1]<c[2]+body*1.5) if any(e[1]<c[2]+body*1.5 for e in nb) else None
            if x is None: continue
            row=sorted((e for e in nb if abs(e[1]-x)<8),key=lambda e:e[0]); f0=row[0]
            E=[e for e in E if e is not c and e not in row]+[(e[0],c[1],e[2],e[3],(plain(c[4]) if e is f0 else "")+e[4]) for e in row]
        return E
    P=[(W,H,dropcap(E)) for W,H,E in P]
    T=[]; pages=[]; fig=0
    GG=allgrids(pdf,len(P),cwd); II=images(xml,len(P)); jobs=[]
    def crop(i,k,x0,y0,x1,y1,pad=4):
        """Chụp một vùng của trang thành ảnh (hình có chữ, hình ghép nhiều mảnh, bảng quá rối)."""
        fn="hinh%d-%d"%(i+1,len(T)); z=150/108/k
        jobs.append(["-r","150","-f",str(i+1),"-l",str(i+1),"-singlefile","-png","-x",str(max(0,int((x0-pad)*z))),"-y",str(max(0,int((y0-pad)*z))),"-W",str(int((x1-x0+2*pad)*z)),"-H",str(int((y1-y0+2*pad)*z)),pdf,fn])
        return fn+".png"
    for i,(W,H,E) in enumerate(P):
        w,h,gs=GG.get(i+1,(W,H,[])); boxes=[]
        k=W/w
        for xs,ys,V,Hs in gs:
            G=([x*k for x in xs],[y*k for y in ys],[(v[0]*k,v[1]*k,v[2]*k) for v in V],[(v[0]*k,v[1]*k,v[2]*k) for v in Hs]); xs,ys=G[0],G[1]
            x0,x1,y0,y1=xs[0],xs[-1],ys[0],ys[-1]
            if (x1-x0)*(y1-y0)>W*H*.8 and len(xs)*len(ys)<16: continue     # khung trang trí quanh trang
            In=[e for e in E if x0-3<=(e[1]+e[2])/2<=x1+3 and y0-3<=e[0]+e[3]/2<=y1+3]
            if not In: continue
            rows=fill(G,In); cl=[c for r in rows for c in r]; full=sum(bool(c["s"]) for c in cl)/len(cl)
            if len(cl)<4 : continue
            E=[e for e in E if e not in In]; n=len(T)
            if full<.35 or len(xs)>13:
                fn=crop(i,k,x0,y0,x1,y1)
                if not fn: E+=In; continue
                fig+=1; T.append(dict(img=fn))
            else: T.append(dict(rows=rows,n=len(xs)-1,xs=xs,page=i,y0=y0/H,y1=y1/H))
            T[n]["y1px"]=y1; E.append((int(y0),int(x0),int(x1),body,enc(n))); boxes.append((x0,y0,x1,y1))
        # ảnh minh hoạ
        for x0,y0,x1,y1,srcs in II.get(i,[]):
            if any(x0<b[2] and x1>b[0] and y0<b[3] and y1>b[1] for b in boxes): continue
            area=(x1-x0)*(y1-y0)/(W*H); In=[e for e in E if x0<(e[1]+e[2])/2<x1 and y0<e[0]+e[3]/2<y1 and dec(e[4]) is None]
            if sum(len(plain(e[4])) for e in In)>300 or (i==0 and area>.4): continue    # hình nền sau chữ; bìa đã có riêng
            fn=srcs[0] if len(srcs)==1 and not In else crop(i,k,x0,y0,x1,y1)
            if not fn: continue
            E=[e for e in E if e not in In]; n=len(T); fig+=1
            T.append(dict(img=fn,y1px=y1)); E.append((int(y0),int(x0),int(x1),body,enc(n)))
        pages.append((W,H,E))
    with ThreadPoolExecutor(min(4,os.cpu_count() or 1)) as e: list(e.map(lambda j:run("pdftoppm",j,cwd=cwd),jobs))
    progress(96); qs=[0]; L0=base_lines; tb0=base_tables
    def lines(E):
        if not lines.on: return L0(E)
        F=floats(E,body); out=[]; 
        for x0,y0,x1,y1,S in F: E=[e for e in E if e not in S]
        L=L0(E)
        for x0,y0,x1,y1,S in F:
            near=[a for a in L if a["t"]<y1+4 and a["t"]+a["h"]>y0-4]
            if not near: continue
            lf=(x0+x1)/2<sum((a["l"]+a["r"])/2 for a in near)/len(near)
            wrap=[a for a in near if (a["l"]>=x1-2 if lf else a["r"]<=x0+2)]
            if wrap:
                v=mode([a["l"] for a in wrap]) if lf else max(a["r"] for a in wrap)
                for a in wrap: a["L2" if lf else "R2"]=v
                # khung của ô rộng hơn chữ bên trong: các dòng sát trên/dưới cùng lề cũng thuộc vùng bị ép
                ks=[L.index(a) for a in wrap]
                for st,dr in((min(ks)-1,-1),(max(ks)+1,1)):
                    while 0<=st<len(L) and abs(st-(min(ks) if dr<0 else max(ks)))<=4 and (abs(L[st]["l"]-v)<4 or L[st]["l"]>v and dr<0 and L[st]["l"]-v<body*2.5 if lf else L[st]["r"]<=v+4 and L[st]["r"]>v-body): L[st]["L2" if lf else "R2"]=v; st+=dr
            txt=" ".join(a["s"].strip() for a in L0(S)); qs[0]+=1
            (wrap or near)[-1].setdefault("quote",[]).append(plain(txt))
        return L
    lines.on=False
    def tables(L):
        out=[]; buf=[]
        for a in L:
            n=dec(a["s"])
            if n is None: buf.append(a); continue
            out+=tb0(buf); buf=[]; out.append(dict(table=T[n],t=a["t"],b=a["b"],l=a["l"],r=a["r"],h=a["h"],s="",c=[],cells=[]))
        return out+tb0(buf)
    r=re.sub("(?<=[^\\W\\d_])((?:</?[bi]>)*) ?([\u0300-\u0323])",r"\2\1",core(pages,lines,tables,info,body)); r=unicodedata.normalize("NFC",r)
    r=r.replace("@@META@@","<title>%s</title>"%html.escape(title)+('<meta name="author" content="%s"/>'%html.escape(author) if author else "")); info.update(bang=len(T)-fig,hinh=fig,trichdan=qs[0]); return r
def core(pages,lines,tables,info,body):
    regs=[]; nc=0
    for W,H,E in pages:
        R,spread=split_cols(W,H,E); nc+=len(R)>1; lines.on=True
        for k,r in enumerate(R): regs.append([H,lines(r),spread or k==0])
        lines.on=False
    key=lambda s: re.sub(r"\d+","#",plain(s)).lower(); cnt=Counter(); pg=sum(1 for r in regs if r[2]) or 1
    for H,L,_ in regs:
        for k in {(key(a["s"]),round(a["t"]/8)) for a in L[:2]+L[-2:]}: cnt[k]+=1
    drop=0
    for H,L,_ in regs:
        for side in(0,-1):
            for _ in range(3):
                if not L: break
                a=L[side]; k=key(a["s"]); near=a["t"]<H*.1 or a["t"]>H*.87
                c=max(cnt[(k,round(a["t"]/8)+d)] for d in(-1,0,1))
                if dec(a["s"]) is None and "quote" not in a and near and (re.fullmatch(r"[-–—|\s]*(trang )?(#|[ivxlc]+)?[-–—|\s]*(/ ?#)?",k) or c>=max(3,pg*.04)): L.pop(side); drop+=1
                else: break
    nf=0
    for r in regs:
        H,L,_=r; r.append([]); k=len(L)
        while k>0 and L[k-1]["h"]<=body*.9 and len(L[k-1]["cells"])<3 and dec(L[k-1]["s"]) is None: k-=1
        while k<len(L) and not re.match(r"(<[^>]+>)*\s*(\d{1,3}|\*+|\[\d+\])",L[k]["s"].strip()): k+=1
        if 0<k<len(L) and L[k]["t"]>H*.35:
            for a in L[k:]:
                m=re.match(r"(\d{1,3}|\*+|\[\d+\])[\s.:]*(?=\D)",plain(a["s"]))
                if m or not r[3]: r[3].append(plain(a["s"])); nf+=1
                else: r[3][-1]+=" "+plain(a["s"])
            del L[k:]
    for r in regs: r[1]=tables(r[1])
    ok=lambda a:"table" not in a and abs(a["h"]-body)<=2
    step=mode([round(b["b"]-a["b"]) for r in regs for a,b in zip(r[1],r[1][1:]) if ok(a) and ok(b) and b["b"]-a["b"]>body*.5],body*1.2)
    out=[]; cur=prev=None; pend=[]
    bold=lambda s: bool(re.fullmatch(r"\s*(<i>)?\s*<b>[^<]*</b>\s*(</i>)?\s*",re.sub(r"</b>(\s*)<b>",r"\1",s)))
    def flush(): out.extend(pend); pend.clear()
    for H,L,ps,notes in regs:
        m=[a for a in L if ok(a) and "L2" not in a and "R2" not in a] or [a for a in L if "table" not in a]
        left=mode([a["l"] for a in m]); lm=min([a["l"] for a in m],default=0)
        if sum(abs(a["l"]-lm)<4 for a in m)>=max(3,len(m)*.2): left=lm
        rs=sorted(a["r"] for a in m); right=rs[int(len(rs)*.85)] if rs else 0
        # Chữ căn đều hai bên: dòng giữa đoạn luôn chạm lề phải, hụt vài điểm ảnh là đã hết đoạn
        just=len(m)>=8 and sum(right-5<=a["r"]<=right+5 for a in m)>=len(m)*.55
        if len(m)<5 and prev: right=max(right,left+prev["W"])
        first=True; LE,RI=left,right
        for a in L:
            left=a.get("L2",LE); right=a.get("R2",a.get("W2",RI)); a["R"]=right; a["W"]=RI-LE; a["J"]=just
            if "table" in a:
                t=a["table"]
                if isinstance(t,dict) and cur and not cur["hd"] and not END.search(cur["last"]):
                    # hình/bảng chen giữa câu đang dở (thường do sang trang): để sau đoạn văn, không cắt câu
                    pend.append(dict(table=t)); prev=dict(prev); prev["b"]=t.get("y1px",a["b"]); continue
                if isinstance(t,dict) and first and out and "table" in out[-1] and not pend and "rows" in t and isinstance(out[-1]["table"],dict) and out[-1]["table"].get("n")==t["n"] and all(abs(x-y)<8 for x,y in zip(t["xs"],out[-1]["table"]["xs"])):
                    out[-1]["table"]["rows"]+=t["rows"]     # bảng nối sang trang sau
                else: flush(); out.append(a)
                cur=None; prev=a; first=False; continue
            s=a["s"]; tx=plain(s)
            if tx:
                word=len(re.sub(r"\W","",tx))>1
                hd=word and (a["h"]>=body*1.25 or (bold(s) and len(tx)<120 and a["r"]<right-body))
                inb=cur and BUL.match(plain(cur["s"])+" ") and not END.search(cur["last"])
                ctr=a["l"]>left+body*2 and a["r"]<right-body*2 and abs(a["l"]+a["r"]-left-right)<body*2 and not inb and not(cur and not cur["ctr"] and abs(a["l"]-prev["l"])<4)
                if cur is None: new=True
                else:
                    pt=cur["last"]; full=prev["r"]>=prev["R"]-body*2.5; done=END.search(pt) and not (prev["r"]>=prev["R"]-5 if prev.get("J") else full); gap=a["b"]-prev["b"]
                    if hd!=cur["hd"] or (hd and abs(a["h"]-prev["h"])>2): new=True
                    elif hd: new=first or gap>a["h"]*2
                    elif tx[0] in DOT: new=True
                    elif BUL.match(tx+" "): new=not full or END.search(pt) is not None
                    elif ctr or cur["ctr"]: new=first or gap>step*1.35 or END.search(pt) is not None or prev["r"]-prev["l"]<(right-left)*.75
                    elif first: new=bool(done) or bool(END.search(pt)) and a["l"]>left+body*.6
                    else:
                        ind=a["l"]>left+body*.6 and (a["l"]>prev["l"]+body*.6 or "L2" in prev and "L2" not in a) and not BUL.match(plain(cur["s"])+" ")
                        new=(gap>step*1.35 and not(tx[0].islower() and not END.search(pt))) or ind or bool(done)
                if new: flush(); cur=dict(s=s.strip(),hd=hd,h=a["h"],ctr=ctr,last=tx); out.append(cur)
                else: cur["s"]=cur["s"].rstrip()+" "+s.strip(); cur["last"]=tx
                prev=a; first=False
            for q in a.get("quote",[]): pend.append(dict(q=q))
        pend+=[dict(note=f) for f in notes]
    flush(); info.update(cot=nc,chuthich=nf,bo=drop); r=[]
    cl=lambda s: re.sub(r"\s+"," ",re.sub(r"</(i|b)>(\s*)<\1>",r"\2",re.sub(r"\s+"," ",s)))
    for b in out:
        if "note" in b: r.append(f'<p class="n">{html.escape(b["note"],False)}</p>')
        elif "q" in b: r.append(f'<blockquote>{html.escape(b["q"],False)}</blockquote>')
        elif "table" in b:
            t=b["table"]
            if isinstance(t,list): r.append("<table>"+"".join("<tr>"+"".join(f"<td>{cl(c)}</td>" for c in x)+"</tr>" for x in t)+"</table>")
            elif "img" in t: r.append(f'<p class="c"><img src="{t["img"]}"/></p>')
            else: r.append("<table>"+"".join("<tr>"+"".join("<td"+(f' colspan="{c["cs"]}"' if c["cs"]>1 else "")+(f' rowspan="{c["rs"]}"' if c["rs"]>1 else "")+f'>{cl(c["s"])}</td>' for c in x)+"</tr>" for x in t["rows"])+"</table>")
        elif b["hd"]: t="h2" if b["h"]>=body*1.25 else "h3"; r.append(f"<{t}>{html.escape(plain(b['s']),False)}</{t}>")
        else: r.append(f'<p{" class=c" if b["ctr"] else ""}>{cl(b["s"])}</p>')
    return "<html><head><meta charset='utf-8'>@@META@@<style>p{margin:0 0 .6em;text-align:justify}.c{text-align:center}.n{font-size:.8em;margin-left:1.5em}blockquote{margin:.8em 1.5em;padding:.4em;border:1px solid #888;font-weight:bold;text-align:center}td{border:1px solid #888;padding:.2em;vertical-align:top}table{border-collapse:collapse;margin:.6em 0}img{max-width:100%}</style></head><body>\n"+"\n".join(r)+"\n</body></html>"

def lp(p):   # Windows giới hạn 260 ký tự: dùng tiền tố đường dẫn dài
    p=os.path.abspath(p); return p if os.name!="nt" or p.startswith("\\\\") else "\\\\?\\"+p
def words(p):
    """Số chữ ước lượng của file văn bản, chỉ đọc thông tin file chứ không đọc nội dung nếu tránh được."""
    e=os.path.splitext(p)[1][1:].lower(); n=os.path.getsize(p)
    if e=="docx":
        with zipfile.ZipFile(p) as z:
            i=next((x for x in z.infolist() if x.filename=="word/document.xml"),None)
            if not i: raise ValueError("file Word hỏng")
            try:
                m=re.search(rb"<Words>(\d+)</Words>",z.read("docProps/app.xml"))
                if m and int(m[1])>0: return int(m[1])
            except KeyError: pass
            return len(re.sub(rb"<[^>]+>",b" ",z.read(i)).split())
    return n//6 if e in("txt","md","markdown","html","htm","xhtml") else n//12
SHORT=int(os.environ.get("KTE_MIN_WORDS","8000"))   # dưới mức này coi là giấy tờ, ghi chú
def mobi_info(p):
    """(có DRM, bố cục cố định/truyện tranh)"""
    with open(p,"rb") as f:
        h=f.read(86); 
        if h[60:68] not in(b"BOOKMOBI",b"TEXtREAd"): raise ValueError("không phải file MOBI/AZW3")
        a,b=struct.unpack(">L",h[78:82])[0],None; n=struct.unpack(">H",h[76:78])[0]; f.seek(78); t=f.read(16) if n>1 else b""
        b=struct.unpack(">L",t[8:12])[0] if len(t)==16 else a+8192; f.seek(a); r=f.read(min(b-a,1<<20))
    drm=struct.unpack(">H",r[12:14])[0]!=0; ex={}
    if r[16:20]==b"MOBI" and struct.unpack(">L",r[128:132])[0]&0x40:
        q=16+struct.unpack(">L",r[20:24])[0]
        if r[q:q+4]==b"EXTH":
            c=struct.unpack(">L",r[q+8:q+12])[0]; q+=12
            for _ in range(c):
                k,l=struct.unpack(">LL",r[q:q+8])
                if l<8: break
                ex[k]=r[q+8:q+l]; q+=l
    fx=ex.get(122,b"").lower()==b"true" or ex.get(123,b"").lower()==b"comic"
    if not fx:   # file qua Calibre hay mất dấu này: nhận theo nội dung, nhiều ảnh mà rất ít chữ
        with open(p,"rb") as f:
            f.seek(78); t=f.read(8*n); img=0
            for i in range(1,n):
                f.seek(struct.unpack(">L",t[i*8:i*8+4])[0]); b=f.read(4); img+=b[:3]==b"\xff\xd8\xff" or b==b"\x89PNG" or b[:3]==b"GIF"
        fx=img>=20 and struct.unpack(">L",r[4:8])[0]/img<4000
    return drm,fx
def epub_info(p):
    with zipfile.ZipFile(p) as z:
        n=z.namelist(); drm=False
        if "META-INF/encryption.xml" in n:
            e=z.read("META-INF/encryption.xml").decode("utf-8","replace"); alg=re.findall(r'EncryptionMethod[^>]*Algorithm="([^"]+)"',e)
            drm="META-INF/rights.xml" in n or any("idpf.org/2008/embedding" not in a and "ns.adobe.com/pdf/enc" not in a for a in alg)
        opf=next((x for x in n if x.lower().endswith(".opf")),None)
        if not opf: raise ValueError("EPUB thiếu mục lục nội dung")
        o=z.read(opf).decode("utf-8","replace")
        return drm, bool(re.search(r"pre-paginated|name=.fixed-layout.\s+content=.true",o))
LEG=re.compile("[ñöïøùûõÑÖÏØÙÛÕäëüåæ®µ¸¶·¹¨»¾¼½ÆÇÈË×Þ÷ß«]"); VN=re.compile("[\u1ea0-\u1ef9ăđơưĂĐƠƯ]")

LEGACY=re.compile("[ñöïøùûõÑÖÏØÙÛÕäëüåæ®µ¸¶·¹¨»¾¼½ÆÇÈË×Þ÷ß«]"); VIET=re.compile("[\u1ea0-\u1ef9ăđơưĂĐƠƯ]")
def pdf_info(p):
    """(số trang, loại): chữ / scan / khoá / font cũ / chữ lỗi / ít chữ. Chỉ đọc vài cụm trang rải trong sách."""
    r=run("pdfinfo",[p],timeout=60).stdout.decode("utf-8","replace"); m=re.search(r"Pages:\s+(\d+)",r)
    if not m: raise ValueError("không mở được PDF (hỏng hoặc có mật khẩu)")
    n=int(m[1]); T=[]
    if re.search(r"Encrypted:\s+yes.*copy:no",r): return n,"khoá"
    for a in sorted({min(n,3),max(1,n//3),max(1,2*n//3)}):
        o=run("pdftohtml",["-xml","-i","-stdout","-enc","UTF-8","-f",str(a),"-l",str(min(n,a+4)),p],timeout=60).stdout.decode("utf-8","replace")
        T+=o.split("<page ")[1:]
    tx=[html.unescape(re.sub(r"<[^>]+>","",re.sub(r"^[^\n]*\n","",t))) for t in T]; ln=[len(re.sub(r"\s","",t)) for t in tx]; al="".join(tx)
    if not ln or sum(x<60 for x in ln)>=len(ln)*.6: return n,"scan"
    let=len(re.findall(r"[^\W\d_]",al)) or 1; leg=len(LEGACY.findall(al))
    if leg/let>.03 and leg>len(VIET.findall(al))*1.5: return n,"font cũ"
    if al.count("\ufffd")>let*.02 or let<sum(ln)*.45: return n,"chữ lỗi"
    if sorted(ln)[len(ln)//2]<350: return n,"ít chữ"
    return n,"chữ"

WHY={"khoá":"PDF khoá sao chép","scan":"PDF scan, không có chữ","font cũ":"PDF font cũ (VNI/TCVN3), chuyển sẽ lỗi chữ","chữ lỗi":"PDF lấy chữ ra bị lỗi","ít chữ":"PDF chủ yếu là hình"}
LETTERS="txt md markdown html htm xhtml docx doc odt rtf".split()
def classify(kind,path,o):
    """(nơi đến, cách làm, lý do). Nơi đến: kindle / koreader / bo / ngan. Cách làm: chep / azw3 / pdf / -"""
    p=lp(path); e=os.path.splitext(p)[1][1:].lower(); raw="koreader" if o["ko"] else "kindle"; small=""
    guard=kind=="D" and not o["short"]
    try:
        if os.path.getsize(p)==0: return "bo","-","file rỗng"
        if guard and e in LETTERS and words(p)<SHORT: return "ngan","azw3",small
        if e in("azw3","azw","mobi","prc"):
            drm,fixed=mobi_info(p)
            if drm: return "bo","-","có DRM (khoá bản quyền của cửa hàng)"
            return "kindle","chep","truyện tranh, chỉ hợp trình đọc Kindle" if fixed else "Kindle đọc được sẵn"
        if e=="epub":
            drm,fixed=epub_info(p)
            if drm: return "bo","-","có DRM (khoá bản quyền của cửa hàng)"
            if o["ko"] and not fixed: return "koreader","chep","KOReader đọc thẳng EPUB"
            return "kindle","azw3","EPUB bố cục cố định" if fixed else ""
        if e=="djvu" and o["ko"]: return "koreader","chep","KOReader đọc thẳng DJVU"
        if e=="pdf" and not o["oldpdf"]:
            q=p[4:] if p.startswith("\\\\?\\") else p
            if len(q)>240 or not q.isascii():      # công cụ PDF trên Windows kén đường dẫn: đọc qua bản sao tên ngắn
                with tempfile.TemporaryDirectory(prefix="keothaebook-xep-") as d:
                    q=os.path.join(d,"s.pdf"); shutil.copyfile(p,q); n,k=pdf_info(q)
            else: n,k=pdf_info(q)
            if k=="chữ": return ("ngan" if guard and n<16 else "kindle"),"pdf",small if guard and n<16 else "PDF chữ, %d trang"%n
            if o["scan"]: return "bo","-",WHY[k]+": giữ nguyên file"
            return ("ngan" if guard and n<4 else raw),"chep","%s, %d trang"%(WHY[k],n)
        return "kindle","azw3",""
    except Exception: return "kindle","azw3",""      # không xem được thì cứ để Calibre thử, hỏng thì nó báo lỗi

def main(a):
    if len(a)>=3 and a[0]=="xep":
        scan="--quet" in a      # quét sách có sẵn trên Kindle: chỉ chuyển tại chỗ, không chia sang KOReader
        o=dict(ko="--koreader" in a and not scan,scan=scan,short="--ca-ngan" in a,oldpdf="--pdf-cu" in a)
        L=[x.split("\t",1) for x in open(a[1],encoding="utf-8-sig").read().split("\n") if "\t" in x]; done=[0]
        def one(x):
            r=classify(x[0],x[1].rstrip("\r"),o); done[0]+=1; progress(100*done[0]//len(L)); return r
        with ThreadPoolExecutor(min(4,os.cpu_count() or 1)) as e: R=list(e.map(one,L))
        with open(a[2],"w",encoding="utf-8",newline="\n") as f: f.write("".join("\t".join(r)+"\n" for r in R))
        return 0
    if len(a)>=4 and a[0]=="pdf":
        d=os.path.abspath(a[2]); shutil.copyfile(lp(a[1]),os.path.join(d,"s.pdf")); progress(1)
        r=run("pdfinfo",["s.pdf"],cwd=d).stdout.decode("utf-8","replace"); m=re.search(r"^Author:\s+(\S.*)$",r,re.M)
        run("pdftohtml",["-xml","-enc","UTF-8","s.pdf","s"],cwd=d); progress(5)
        i={}; author=m[1].strip() if m and len(m[1].strip())>4 and not re.search(r"admin|user|\\|http|www|\ufffd",m[1],re.I) else ""
        h=rebuild("s.pdf",os.path.join(d,"s.xml"),d,a[3],author,i)
        if len(re.sub(r"<[^>]+>|\s","",h.split("<body>")[1]))<200: raise ValueError("không lấy được chữ")
        with open(os.path.join(d,"sach.html"),"w",encoding="utf-8") as f: f.write(h)
        run("pdftoppm",["-r","130","-f","1","-l","1","-singlefile","-jpeg","s.pdf","bia"],cwd=d); progress(100); print(i); return 0
    print(__doc__); return 2
if __name__=="__main__":
    for f in(sys.stdout,sys.stderr):
        try: f.reconfigure(encoding="utf-8",errors="replace")
        except Exception: pass
    sys.exit(main([x for x in sys.argv[1:] if x!="--"]))
