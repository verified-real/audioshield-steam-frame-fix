#!/bin/bash
# audioshield-frame-fix.sh - lets Audioshield (Steam app 412740) run standalone on the Steam Frame.
#
#   bash audioshield-frame-fix.sh           apply the fix
#   bash audioshield-frame-fix.sh --check   show the current state, change nothing
#   bash audioshield-frame-fix.sh --undo    put the original files back
#   bash audioshield-frame-fix.sh --music   let the game's "My Music" show the headset's ~/Music folder
#
# Runs on the headset itself. Needs no root, no download and no other program: only bash and python3 (part of SteamOS).
# It contains no game files. The repaired files are made on your headset from your own copy of the game.
# Unofficial, use at your own risk. Not affiliated with Audiosurf LLC, Un4seen Developments or Valve.
command -v python3 >/dev/null || { echo "python3 not found."; exit 1; }
exec python3 -I - "$@" <<'PY'
import hashlib, struct
M32=0xffffffff
class Cpu:
    """Just enough of a 32-bit x86 to run the start-up stub of a Petite-packed DLL, one instruction at a time."""
    def __init__(s, packed, base):
        d=packed; pe=struct.unpack_from('<I',d,60)[0]; s.base=base; s.pref=struct.unpack_from('<I',d,pe+52)[0]
        s.size=struct.unpack_from('<I',d,pe+80)[0]; s.ep=struct.unpack_from('<I',d,pe+40)[0]
        s.m=bytearray(s.size+0x240000); n=struct.unpack_from('<H',d,pe+6)[0]; so=pe+24+struct.unpack_from('<H',d,pe+20)[0]
        hs=struct.unpack_from('<I',d,pe+84)[0]; s.m[:hs]=d[:hs]; s.sec=[]
        for i in range(n):
            vs,va,rs,ro=struct.unpack_from('<4I',d,so+40*i+8); s.sec.append((va,vs)); s.m[va:va+rs]=d[ro:ro+rs]
        s.reloc(struct.unpack_from('<2I',d,pe+24+96+40),(base-s.pref)&M32)
        s.api={}; s.mods={}; s.next=0xE0000000; s.heap=s.size+0x40000
        q=struct.unpack_from('<I',d,pe+24+96+8)[0]
        while True:
            o,_,_,nm,ft=struct.unpack_from('<5I',s.m,q)
            if not nm: break
            dll=s.cs(nm); j=0
            while True:
                t=struct.unpack_from('<I',s.m,(o or ft)+4*j)[0]
                if not t: break
                f=t&0xffff if t>>31 else s.cs(t+2); struct.pack_into('<I',s.m,ft+4*j,s.new(dll,f)); j+=1
            q+=20
        s.r=[0]*8; s.r[4]=base+s.size+0x3f000; s.cf=s.zf=s.sf=s.of=s.pf=0; s.df=1
        for v in (0,1,base,0xDEAD0000): s.push(v)
        s.teb=base+s.size+0x20000; s.wr(s.teb,4,M32); s.wr(s.teb+0x18,4,s.teb); s.wr(s.teb+0x30,4,s.teb+0x1000)   # an empty thread block
        s.seg=0; s.eip=base+s.ep; s.count=0
    def reloc(s,dr,delta):
        a,n=dr; e=a+n
        while n and a<e:
            p,k=struct.unpack_from('<2I',s.m,a)
            if not k: break
            for i in range((k-8)//2):
                w=struct.unpack_from('<H',s.m,a+8+2*i)[0]
                if w>>12==3: struct.pack_into('<I',s.m,p+(w&0xfff),(struct.unpack_from('<I',s.m,p+(w&0xfff))[0]+delta)&M32)
            a+=k
    def cs(s,o): return s.m[o:s.m.index(0,o)].decode('latin1')
    def new(s,dll,f):
        for a,v in s.api.items():
            if v==(dll.lower(),f): return a
        s.next+=16; s.api[s.next]=(dll.lower(),f); return s.next
    def module(s,n):
        # a stand-in for a system DLL: a header that points to an empty export table; names are looked up in call()
        o=s.heap; s.heap+=0x200; struct.pack_into('<I',s.m,o+0x3c,0x80); struct.pack_into('<I',s.m,o+0x80+0x78,0x140); s.mods[n]=s.base+o; return s.base+o
    def rd(s,a,w):
        o=(a&M32)-s.base
        if o<0 or o+w>len(s.m): raise MemoryError(f'read {a:x} at {s.eip-s.base:x}')
        return int.from_bytes(s.m[o:o+w],'little')
    def wr(s,a,w,v):
        o=(a&M32)-s.base
        if o<0 or o+w>len(s.m): raise MemoryError(f'write {a:x} at {s.eip-s.base:x}')
        s.m[o:o+w]=(v&((1<<8*w)-1)).to_bytes(w,'little')
    def push(s,v,w=4): s.r[4]=(s.r[4]-w)&M32; s.wr(s.r[4],w,v)
    def pop(s,w=4): v=s.rd(s.r[4],w); s.r[4]=(s.r[4]+w)&M32; return v
    def f(s,w):
        v=s.rd(s.eip,w); s.eip+=w; return v
    def fs(s,w):
        v=s.f(w); return v-(1<<8*w) if v>>(8*w-1) else v
    def gr(s,i,w):
        if w==4: return s.r[i]
        if w==2: return s.r[i]&0xffff
        return (s.r[i&3]>>(8 if i&4 else 0))&0xff
    def sr(s,i,w,v):
        if w==4: s.r[i]=v&M32
        elif w==2: s.r[i]=s.r[i]&0xffff0000|v&0xffff
        elif i&4: s.r[i&3]=s.r[i&3]&~0xff00|(v&0xff)<<8
        else: s.r[i]=s.r[i]&~0xff|v&0xff
    def modrm(s):
        b=s.f(1); mod,reg,rm=b>>6,b>>3&7,b&7
        if mod==3: return reg,rm,None
        if rm==4:
            q=s.f(1); i=q>>3&7; a=0 if i==4 else s.r[i]<<(q>>6)
            a+=s.f(4) if (q&7)==5 and mod==0 else s.r[q&7]
        elif rm==5 and mod==0: a=s.f(4)
        else: a=s.r[rm]
        if mod==1: a+=s.fs(1)
        elif mod==2: a+=s.f(4)
        return reg,rm,(a+s.seg)&M32
    def ge(s,rm,a,w): return s.gr(rm,w) if a is None else s.rd(a,w)
    def se(s,rm,a,w,v): s.sr(rm,w,v) if a is None else s.wr(a,w,v)
    def szp(s,v,w): v&=(1<<8*w)-1; s.zf=v==0; s.sf=v>>(8*w-1); s.pf=not bin(v&0xff).count('1')&1; return v
    def alu(s,op,x,y,w):
        k=8*w; t=k-1
        if op in(0,2):
            c=s.cf if op==2 else 0; z=x+y+c; s.cf=z>>k&1; v=s.szp(z,w); s.of=((x^v)&(y^v))>>t&1
        elif op in(3,5,7):
            c=s.cf if op==3 else 0; z=x-y-c; s.cf=int(z<0); v=s.szp(z,w); s.of=((x^y)&(x^v))>>t&1
        else: v=s.szp((x|y) if op==1 else (x&y) if op==4 else x^y,w); s.cf=s.of=0
        return v
    def shift(s,op,x,n,w):
        k=8*w; n&=31
        if not n: return x
        if op==0: n%=k; v=(x<<n|x>>(k-n))&((1<<k)-1); s.cf=v&1; return v
        if op==1: n%=k; v=(x>>n|x<<(k-n))&((1<<k)-1); s.cf=v>>(k-1); return v
        if op in(2,3):
            for _ in range(n):
                if op==2: c=x>>(k-1)&1; x=(x<<1|s.cf)&((1<<k)-1)
                else: c=x&1; x=x>>1|s.cf<<(k-1)
                s.cf=c
            return x
        if op in(4,6): s.cf=x<<n>>k&1; v=s.szp(x<<n,w); s.of=(v>>(k-1))^s.cf; return v
        if op==5: s.cf=x>>(n-1)&1; s.of=x>>(k-1); return s.szp(x>>n,w)
        y=x-(1<<k) if x>>(k-1) else x; s.cf=y>>(n-1)&1; s.of=0; return s.szp(y>>n,w)
    def cond(s,c):
        v=(s.of,s.cf,s.zf,s.cf or s.zf,s.sf,s.pf,s.sf!=s.of,s.zf or s.sf!=s.of)[c>>1]; return bool(v)!=bool(c&1)
    def call(s):
        dll,fn=s.api[s.eip]; ret=s.pop(); a=lambda i:s.rd(s.r[4]+4*i,4); st=lambda p:s.cs(p-s.base)
        if fn in('GetModuleHandleA','LoadLibraryA'):
            n=st(a(0)).lower(); n+='' if '.' in n else '.dll'; v=s.mods.get(n) or s.module(n); k=1
        elif fn=='GetProcAddress':
            h=[n for n,x in s.mods.items() if x==a(0)][0]; p=a(1); v=s.new(h,p if p<0x10000 else st(p)); k=2
        elif fn=='VirtualProtect': s.wr(a(3),4,4); v=1; k=4
        elif fn=='GlobalAlloc': v=s.base+s.heap; s.heap+=(a(1)+31)&~15; k=2
        elif fn=='GlobalFree': v=0; k=1
        else: raise RuntimeError(f'the stub called {dll}!{fn}')
        s.r[0]=v; s.r[4]+=4*k; s.eip=ret
    def run(s,oep):
        end=s.base+oep
        while s.eip!=end:
            if s.eip in s.api: s.call(); continue
            s.step(); s.count+=1
            if s.count>60_000_000: raise RuntimeError('stub does not finish')
    def step(s):
        at=s.eip; w=4; rep=0; s.seg=0; b=s.f(1)
        while b in(0x66,0xf2,0xf3,0x2e,0x3e,0x26,0x36,0x64):
            if b==0x64: s.seg=s.teb
            if b==0x66: w=2
            elif b in(0xf2,0xf3): rep=b
            b=s.f(1)
        if b<0x40 and b&7<6:
            op=b>>3; v=w if b&1 else 1
            if b&4: x,y=s.gr(0,v),s.f(v); z=s.alu(op,x,y,v); op!=7 and s.sr(0,v,z)
            else:
                g,rm,a=s.modrm()
                if b&2: z=s.alu(op,s.gr(g,v),s.ge(rm,a,v),v); op!=7 and s.sr(g,v,z)
                else: z=s.alu(op,s.ge(rm,a,v),s.gr(g,v),v); op!=7 and s.se(rm,a,v,z)
        elif 0x40<=b<0x50: c=s.cf; s.sr(b&7,w,s.alu(5 if b&8 else 0,s.gr(b&7,w),1,w)); s.cf=c
        elif b<0x58 and b>=0x50: s.push(s.gr(b&7,w),w)
        elif b<0x60 and b>=0x58: s.sr(b&7,w,s.pop(w))
        elif b==0x60:
            e=s.r[4]
            for i in range(8): s.push(e if i==4 else s.r[i])
        elif b==0x61:
            for i in range(7,-1,-1):
                v=s.pop()
                if i!=4: s.r[i]=v
        elif b==0x68: s.push(s.f(w),w)
        elif b==0x6a: s.push(s.fs(1),w)
        elif b in(0x69,0x6b):
            g,rm,a=s.modrm(); x=s.ge(rm,a,w); y=s.f(w) if b==0x69 else s.fs(1); s.sr(g,w,x*y)
        elif 0x70<=b<0x80: d=s.fs(1); s.eip=(s.eip+d)&M32 if s.cond(b&15) else s.eip
        elif 0x80<=b<=0x83:
            v=1 if b in(0x80,0x82) else w; g,rm,a=s.modrm(); y=s.f(v) if b!=0x83 else s.fs(1)&((1<<8*v)-1); z=s.alu(g,s.ge(rm,a,v),y,v); g!=7 and s.se(rm,a,v,z)
        elif b in(0x84,0x85): v=w if b&1 else 1; g,rm,a=s.modrm(); s.alu(4,s.ge(rm,a,v),s.gr(g,v),v)
        elif b in(0x86,0x87): v=w if b&1 else 1; g,rm,a=s.modrm(); x=s.ge(rm,a,v); s.se(rm,a,v,s.gr(g,v)); s.sr(g,v,x)
        elif 0x88<=b<=0x8b:
            v=w if b&1 else 1; g,rm,a=s.modrm(); s.sr(g,v,s.ge(rm,a,v)) if b&2 else s.se(rm,a,v,s.gr(g,v))
        elif b==0x8d: g,rm,a=s.modrm(); s.sr(g,w,a-s.seg)
        elif b==0x8f: g,rm,a=s.modrm(); s.se(rm,a,w,s.pop(w))
        elif b==0x90: pass
        elif 0x91<=b<0x98: x=s.gr(0,w); s.sr(0,w,s.gr(b&7,w)); s.sr(b&7,w,x)
        elif b==0x99: s.r[2]=M32 if s.r[0]>>31 else 0
        elif b==0x9c: s.push(2|int(bool(s.cf))|int(bool(s.pf))<<2|int(bool(s.zf))<<6|int(bool(s.sf))<<7|int(s.df<0)<<10|int(bool(s.of))<<11)
        elif b==0x9d: v=s.pop(); s.cf,s.pf,s.zf,s.sf,s.of=v&1,v>>2&1,v>>6&1,v>>7&1,v>>11&1; s.df=-1 if v>>10&1 else 1
        elif b in(0xa0,0xa1): v=w if b&1 else 1; s.sr(0,v,s.rd(s.f(4)+s.seg,v))
        elif b in(0xa2,0xa3): v=w if b&1 else 1; s.wr(s.f(4)+s.seg,v,s.gr(0,v))
        elif b in(0xa4,0xa5,0xaa,0xab,0xac,0xad,0xae,0xaf,0xa6,0xa7):
            v=w if b&1 else 1; t=b&0xfe; d=v*s.df
            while not rep or s.r[1]:
                if t==0xa4: s.wr(s.r[7],v,s.rd(s.r[6],v))
                elif t==0xaa: s.wr(s.r[7],v,s.gr(0,v))
                elif t==0xac: s.sr(0,v,s.rd(s.r[6],v))
                elif t==0xae: s.alu(7,s.gr(0,v),s.rd(s.r[7],v),v)
                else: s.alu(7,s.rd(s.r[6],v),s.rd(s.r[7],v),v)
                if t in(0xa4,0xac,0xa6): s.r[6]=(s.r[6]+d)&M32
                if t!=0xac: s.r[7]=(s.r[7]+d)&M32
                if not rep: break
                s.r[1]=(s.r[1]-1)&M32
                if t in(0xae,0xa6) and bool(s.zf)!=(rep==0xf3): break
        elif b in(0xa8,0xa9): v=w if b&1 else 1; s.alu(4,s.gr(0,v),s.f(v),v)
        elif 0xb0<=b<0xb8: s.sr(b&7,1,s.f(1))
        elif 0xb8<=b<0xc0: s.sr(b&7,w,s.f(w))
        elif b in(0xc0,0xc1,0xd0,0xd1,0xd2,0xd3):
            v=w if b&1 else 1; g,rm,a=s.modrm(); n=s.f(1) if b<0xd0 else 1 if b<0xd2 else s.r[1]&0xff; s.se(rm,a,v,s.shift(g,s.ge(rm,a,v),n,v))
        elif b==0xc3: s.eip=s.pop()
        elif b==0xc2: n=s.f(2); s.eip=s.pop(); s.r[4]+=n
        elif b in(0xc6,0xc7): v=w if b&1 else 1; g,rm,a=s.modrm(); s.se(rm,a,v,s.f(v))
        elif b==0xc9: s.r[4]=s.r[5]; s.r[5]=s.pop()
        elif b==0xe2: d=s.fs(1); s.r[1]=(s.r[1]-1)&M32; s.eip+=d if s.r[1] else 0
        elif b==0xe3: d=s.fs(1); s.eip+=d if not s.r[1] else 0
        elif b==0xe8: d=s.fs(4); s.push(s.eip); s.eip=(s.eip+d)&M32
        elif b==0xe9: d=s.fs(4); s.eip=(s.eip+d)&M32
        elif b==0xeb: d=s.fs(1); s.eip=(s.eip+d)&M32
        elif b in(0xf5,0xf8,0xf9): s.cf=0 if b==0xf8 else 1 if b==0xf9 else 1-int(bool(s.cf))
        elif b in(0xfc,0xfd): s.df=1 if b==0xfc else -1
        elif b in(0xf6,0xf7):
            v=w if b&1 else 1; g,rm,a=s.modrm(); x=s.ge(rm,a,v)
            if g<2: s.alu(4,x,s.f(v),v)
            elif g==2: s.se(rm,a,v,~x)
            elif g==3: s.se(rm,a,v,s.alu(5,0,x,v))
            elif g in(4,5) and v==4:
                y=s.r[0]
                if g==5: x-=(x>>31)<<32; y-=(y>>31)<<32
                z=x*y; s.r[0]=z&M32; s.r[2]=z>>32&M32; s.cf=s.of=int(s.r[2]!=0)
            elif g==6 and v==4: n=s.r[2]<<32|s.r[0]; s.r[0]=n//x&M32; s.r[2]=n%x
            else: raise NotImplementedError(f'f7/{g} at {at-s.base:x}')
        elif b in(0xfe,0xff):
            v=w if b&1 else 1; g,rm,a=s.modrm(); x=s.ge(rm,a,v)
            if g<2: c=s.cf; s.se(rm,a,v,s.alu(5 if g else 0,x,1,v)); s.cf=c
            elif g==2: s.push(s.eip); s.eip=x
            elif g==4: s.eip=x
            elif g==6: s.push(x,v)
            else: raise NotImplementedError(f'ff/{g}')
        elif b==0x0f:
            b=s.f(1)
            if 0x80<=b<0x90: d=s.fs(4); s.eip=(s.eip+d)&M32 if s.cond(b&15) else s.eip
            elif 0x90<=b<0xa0: g,rm,a=s.modrm(); s.se(rm,a,1,int(s.cond(b&15)))
            elif b in(0xb6,0xb7,0xbe,0xbf):
                v=2 if b&1 else 1; g,rm,a=s.modrm(); x=s.ge(rm,a,v); x-=(x>>(8*v-1)<<8*v) if b&8 else 0; s.sr(g,w,x)
            elif b in(0xba,0xa3,0xab,0xb3,0xbb):
                g,rm,a=s.modrm(); n=s.f(1) if b==0xba else s.gr(g,w); op=g-4 if b==0xba else (b-0xa3)>>3
                if a is not None and b!=0xba: a+=(n>>5)*4
                n&=31; x=s.ge(rm,a,w); s.cf=x>>n&1
                if op: s.se(rm,a,w,(x|1<<n,x&~(1<<n),x^1<<n)[op-1])
            elif b==0xaf: g,rm,a=s.modrm(); s.sr(g,w,s.gr(g,w)*s.ge(rm,a,w))
            elif 0xc8<=b<0xd0: s.r[b&7]=int.from_bytes(s.r[b&7].to_bytes(4,'little'),'big')
            else: raise NotImplementedError(f'0f {b:x} at {at-s.base:x}')
        else: raise NotImplementedError(f'{b:02x} at {at-s.base:x}: {s.m[at-s.base:at-s.base+8].hex()}')
def unpack(packed, oep):
    """Run the stub at two load addresses; what differs between the runs is what needs relocating."""
    pe=struct.unpack_from('<I',packed,60)[0]; base=struct.unpack_from('<I',packed,pe+52)[0]; runs=[]
    for b in (base,base+0x5000000):
        c=Cpu(packed,b); c.run(oep); runs.append(c)
    a,b=runs; A=bytearray(a.m[:a.size]); B=bytes(b.m[:b.size]); d=b.base-a.base
    sec=a.sec; stub=sec[-1][0]; rsrc=sec[1][0]; end0=sec[0][0]+sec[0][1]; r4=lambda m,o:struct.unpack_from('<I',m,o)[0]
    def name(o):
        v=r4(A,o)
        if stub<=v-base<a.size and A[v-base]==0xe9: v=(v+5+r4(A,v-base+1))&M32   # some imports go through a jump in the stub
        return a.api.get(v)
    slots=[o for o in range(0x1000,end0,4) if name(o)]; groups=[]
    for o in slots:
        n=name(o)
        if groups and groups[-1][-1][0]==o-4 and groups[-1][-1][1][0]==n[0]: groups[-1].append((o,n))
        else: groups.append([(o,n)])
    used={x for o in slots for x in range(o,o+4)}; rel=[]; i=0x1000
    while i<rsrc-3:
        x=r4(A,i)
        if i not in used and base<=x<=base+a.size and (r4(B,i)-x)&M32==d: rel.append(i); i+=4
        else: i+=1
    al=lambda x,y:(x+y-1)//y*y
    text=slots[0]&~0xfff; idv=al(len(A),0x1000); desc=bytearray(20*(len(groups)+1)); body=bytearray(); off=len(desc)
    for k,g in enumerate(groups):
        dn=off+len(body); body+=g[0][1][0].encode()+b'\0'; body+=b'\0'*(len(body)%2); th=[]
        for o,(m,f) in g:
            if isinstance(f,int): th.append(0x80000000|f); continue
            th.append(idv+off+len(body)); body+=b'\0\0'+f.encode()+b'\0'; body+=b'\0'*(len(body)%2)
        body+=b'\0'*(-(off+len(body))%4); il=off+len(body); body+=b''.join(struct.pack('<I',x) for x in th)+bytes(4)
        for (o,_),x in zip(g,th): struct.pack_into('<I',A,o,x)
        struct.pack_into('<5I',desc,20*k,idv+il,0,0,idv+dn,g[0][0])
    idata=bytes(desc+body); rlv=al(idv+len(idata),0x1000); rl=bytearray(); pages={}
    for r in rel: pages.setdefault(r&~0xfff,[]).append(r&0xfff)
    for p in sorted(pages):
        x=[0x3000|o for o in pages[p]]; x+=[0]*(len(x)%2); rl+=struct.pack('<II',p,8+2*len(x))+b''.join(struct.pack('<H',w) for w in x)
    so=pe+24+struct.unpack_from('<H',packed,pe+20)[0]; h=bytearray(packed[:so]); D=pe+120
    secs=[(b'.text',0x1000,text-0x1000,0x60000020,A[0x1000:text]),(b'.data',text,rsrc-text,0xc0000040,A[text:rsrc]),(b'.rsrc',rsrc,stub-rsrc,0xc0000040,A[rsrc:stub]),
          (b'.pdat',stub,len(A)-stub,0xc0000040,A[stub:]),(b'.idata',idv,len(idata),0x40000040,idata),(b'.reloc',rlv,len(rl),0x42000040,rl)]
    struct.pack_into('<H',h,pe+6,len(secs)); struct.pack_into('<H',h,pe+22,struct.unpack_from('<H',h,pe+22)[0]&~1)
    for o,v in ((40,oep),(60,0x200),(80,al(rlv+len(rl),0x1000)),(84,0x400),(88,0)): struct.pack_into('<I',h,pe+o,v)
    for o,v,n in ((8,idv,len(desc)),(40,rlv,len(rl)),(96,slots[0],slots[-1]+4-slots[0]),(32,0,0)): struct.pack_into('<2I',h,D+o,v,n)
    tab=out=b''; fo=0x400
    for n,v,vs,fl,data in secs:
        raw=bytes(data).rstrip(b'\0') if n in(b'.data',b'.pdat') else bytes(data); raw+=bytes(-len(raw)%0x200)
        tab+=struct.pack('<8s6I2HI',n,vs,v,len(raw),fo if raw else 0,0,0,0,0,fl); out+=raw; fo+=len(raw)
    f=bytes(h)+tab; return f+bytes(0x400-len(f))+out
import os, re, shutil, sys
APP='412740'; WAIT=10.0
DLLS={'bassflac.dll':(0x9c3f,'50af8a7d49e83a723ed0f70fb682dcfb','5e3d01a273d3a9226c149be29fcaa04a'),
      'basswma.dll':(0x577e,'7b52be6d702aa590db57a0e135f81c45','0a46859240e118792cf076bbc5fefc18')}
CODE=('d6614a3d590f42a9e1f89cd8cd601ea4','87b85719f4c643bcd8b82ba8fce97d82')
md5=lambda b:hashlib.md5(b).hexdigest()
def stop(t): sys.exit('\n'+t+'\nNothing was changed.')
def read(p):
    with open(p,'rb') as f: return f.read()
def libraries():
    seen=[]
    for root in ('~/.local/share/Steam','~/.steam/steam','~/.steam/root'):
        root=os.path.realpath(os.path.expanduser(root)); vdf=os.path.join(root,'steamapps/libraryfolders.vdf')
        for p in [root]+(re.findall(r'"path"\s+"([^"]+)"',open(vdf,encoding='utf-8',errors='replace').read()) if os.path.isfile(vdf) else []):
            p=os.path.realpath(p)
            if p not in seen: seen.append(p)
    return seen
def running():
    for p in os.listdir('/proc'):
        if p.isdigit():
            try: c=read(f'/proc/{p}/cmdline')
            except OSError: continue
            if re.search(rb'Audioshield[\\/]Audioshield\.exe',c): return True
def patch_code(d):
    """Start_GetActiveController.Start: always wait WAIT seconds before the switch to the song menu."""
    pat=re.compile(rb'\x22\x00\x00\x40\x41\x43....\x38....\x7e....\x7b....\x3a....\x7e....\x7b....\x16\x3f....',re.S); m=list(pat.finditer(d))
    if len(m)!=1: stop('The place to patch was not found in Assembly-CSharp.dll.')
    p=m[0].start(); d=bytearray(d); struct.pack_into('<f',d,p+1,WAIT)
    d[p+15]=0x38; struct.pack_into('<i',d,p+16,0x3d5-0x414); d[p+20:p+46]=bytes(26); return bytes(d)
def state(path,orig,fixed):
    if not os.path.isfile(path): return 'missing'
    h=md5(read(path)); return 'original' if h==orig else 'fixed' if h==fixed else 'unknown'
def write(path,data):
    t=path+'.new'
    with open(t,'wb') as f: f.write(data)
    shutil.copymode(path,t); os.replace(t,path)
def main():
    mode=sys.argv[1] if len(sys.argv)>1 else '--apply'
    if mode not in('--apply','--check','--undo','--music') or len(sys.argv)>2: sys.exit('Usage: bash audioshield-frame-fix.sh [--check | --undo | --music]')
    lib=[l for l in libraries() if os.path.isfile(l+'/steamapps/common/Audioshield/Audioshield.exe')]
    if not lib: stop('Audioshield is not installed on this device. Install it in Steam first.')
    game=lib[0]+'/steamapps/common/Audioshield'; print('Game folder:',game)
    if mode=='--music': return music(lib[0])
    files=[(f'{game}/{s}{n}',n)+DLLS[n] for s in('','Audioshield_Data/Plugins/') for n in DLLS]+[(f'{game}/Audioshield_Data/Managed/Assembly-CSharp.dll','Assembly-CSharp.dll',None)+CODE]
    st={p:state(p,o,f) for p,_,_,o,f in files}
    for p,*_ in files: print(f'  {st[p]:9}',p[len(game)+1:])
    if mode=='--check': return
    bad=[p for p in st if st[p] in('unknown','missing')]
    if bad: stop('These files are not from the game version this fix was made for (build 4391036).\nIn Steam, use Properties > Installed Files > Verify integrity, then try again.')
    if running(): stop('Audioshield is running. Close the game first.')
    if mode=='--undo':
        todo=[(p,o) for p,_,_,o,_ in files if st[p]=='fixed']
        for p,o in todo:
            if state(p+'.original',o,'')!='original': stop(f'The backup {p}.original is missing. Use Verify integrity in Steam instead.')
        for p,_ in todo: os.replace(p+'.original',p)
        for p,*_ in files:
            if os.path.isfile(p+'.original'): os.remove(p+'.original')
        print('\nDone. The original files are back.' if todo else '\nThe game is already in its original state.'); return
    if all(s=='fixed' for s in st.values()): print('\nThe fix is already in place.'); return
    made={}
    for p,n,oep,o,f in files:
        if st[p]=='original' and n not in made:
            print('Building the repaired',n,'...',flush=True); made[n]=patch_code(read(p)) if oep is None else unpack(read(p),oep)
            if md5(made[n])!=f: stop(f'The repaired {n} is not what it should be.')
    for p,n,_,_,_ in files:
        if st[p]=='original': shutil.copy2(p,p+'.original'); write(p,made[n])
    print('\nDone. Start Audioshield from Steam. Loading takes about 25 seconds.\nIf the picture stands still, close the SteamVR menu: the game pauses while it is open.')
def music(lib):
    user=lib+f'/steamapps/compatdata/{APP}/pfx/drive_c/users/steamuser'; link=user+'/Music'; home=os.path.expanduser('~/Music')
    if not os.path.isdir(user): stop('Start the game once first, so that Steam creates its folders.')
    if os.path.realpath(link)==os.path.realpath(home): print('\n"My Music" already shows',home); return
    if os.path.islink(link) or os.path.isdir(link) and os.listdir(link): stop(f'There is already music in\n{link}\nMove it to {home} first.')
    if running(): stop('Audioshield is running. Close the game first.')
    os.makedirs(home,exist_ok=True)
    if os.path.isdir(link): os.rmdir(link)
    os.symlink(home,link); print('\nDone. "My Music" in the game now shows',home)
main()
PY
