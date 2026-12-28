#!/usr/bin/env python3
"""Convert the original's tables into src/wavedata.s and src/tunedata.s.

The original is assembled first and the tables are read back out of its
memory image, so whatever its sources do to build them comes out right.
"""
import os
import re
import sys

T = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
sys.path.insert(0, os.path.join(T, "test"))
import beebasm_lite

_, g = beebasm_lite.build(os.path.join(T, "..", "bbc"))
m, s = g.mem, g.sym
L = lambda n: s[n]
sb = lambda v: v-256 if v>127 else v

o=[]
o.append("""; Wave, formation and flight path data.
; Converted from WAVE.asm, PATT.asm, PATDAT.asm and VECTORS.asm.

; ---------------------------------------------------------------------------
; Waves: alien slots in use, then the formations to launch in order.
; $ff ends the wave.
""")
for i in range(16):
    a=L(f"wave{i}"); b=[]
    while True:
        b.append(m[a]); a+=1
        if b[-1]==255: break
    o.append(f"wave{i}:\tdc.b\t"+",".join(map(str,b[:-1]))+",$ff")
o.append("""
; ---------------------------------------------------------------------------
; Formations: number of launchers, then for each launcher
;	start x, start y, delay, count, x step, y step, sprite, flight path
; A start x of 78 or 79 means a random column in the left or right part of
; the screen. MIRROR flips the flight path left to right.

MIRROR\tequ\t$80
""")
for i in range(46):
    a=L(f"patt{i}"); n=m[a]; a+=1
    o.append(f"patt{i}:\tdc.b\t{n}")
    for k in range(n):
        r=list(m[a:a+8]); a+=8
        p=r[7]; ps=f"MIRROR+{p&127}" if p&128 else str(p)
        o.append(f"\tdc.b\t{r[0]},{r[1]},{r[2]},{r[3]},{sb(r[4])},{sb(r[5])},{r[6]},{ps}")
    nxt = L(f"patt{i+1}") if i<45 else L("patdat0")
    assert nxt==a,(i,hex(nxt),hex(a))
o.append("""
; ---------------------------------------------------------------------------
; Flight paths. FLY steps,direction moves the alien; the rest are commands.
; Directions index addrelx/addrely; $40 and up hovers.

P_LOOP\tequ\t0\t\t; offset		restart the path from offset
P_PATH\tequ\t2\t\t; path		switch to another path
P_SPAWN\tequ\t4\t\t; path		launch a new alien from here
P_DIE\tequ\t6\t\t;		explode
P_BOMB\tequ\t8\t\t;		drop a bomb, one time in four
P_FOR\tequ\t10\t\t; count		start a counted loop
P_NEXT\tequ\t12\t\t;		end of the counted loop
P_JUMP\tequ\t14\t\t;		reappear at the left hand edge

FLY\tmacro
\tdc.b\t$80+\\1,\\2
\tendm
""")
names={0:("P_LOOP",1),2:("P_PATH",1),4:("P_SPAWN",1),6:("P_DIE",0),8:("P_BOMB",0),10:("P_FOR",1),12:("P_NEXT",0),14:("P_JUMP",0)}
for i in range(30):
    a=L(f"patdat{i}"); end=L(f"patdat{i+1}") if i<29 else L("vecwavl")
    o.append(f"patdat{i}:")
    while a<end:
        c=m[a]; a+=1
        if c&128:
            d=m[a]; a+=1
            o.append(f"\tFLY\t{c&127},{'$%x'%d if d>=64 else d}")
        else:
            n,k=names[c]
            if k: o.append(f"\tdc.b\t{n},{m[a]}"); a+=1
            else: o.append(f"\tdc.b\t{n}")
    assert a==end
o.append("\teven\n")
def vec(name,pre,n):
    o.append(f"{name}:")
    for i in range(0,n,8):
        o.append("\tdc.l\t"+",".join(f"{pre}{j}" for j in range(i,min(n,i+8))))
vec("vecwav","wave",16); vec("vecpat","patt",46); vec("vecpatd","patdat",30)
open(T+"/src/wavedata.s","w").write("\n".join(o)+"\n")

# music
o=["""; Tune data, converted from MUSIC1.asm, MUSIC2.asm and MUSIC3.asm.
; Each byte is a note (semitones, 63 = rest) plus a length: one of the four
; speeds that belong to the tune. 0 ends the channel.

T1\tequ\t0*64
T2\tequ\t1*64
T3\tequ\t2*64
T4\tequ\t3*64
REST\tequ\t63
"""]
order=sorted([(v,k) for k,v in s.items() if re.match(r"^(LOST|OVER|BETW|STRT|DEM[a-d]|ZONE)\d$",k)], key=lambda t:(t[0], t[1]!="OVER3"))
for v,k in order:
    a=v; o.append(f"{k}:")
    if k in("OVER1","OVER2"):
        o.append(f"\tdc.b\t{'REST' if m[a]&63==63 else m[a]&63}+T{(m[a]>>6)+1}"); 
        assert L("OVER2")==L("OVER1")+1 and L("OVER3")==L("OVER1")+2
        continue
    if k=="OVER3": assert L("LOST2")==v; continue
    row=[]
    while m[a]:
        b=m[a]; row.append(("REST" if b&63==63 else str(b&63))+f"+T{(b>>6)+1}"); a+=1
    for i in range(0,len(row),8): o.append("\tdc.b\t"+",".join(row[i:i+8]))
    o.append("\tdc.b\t0")
o.append("\teven")
open(T+"/src/tunedata.s","w").write("\n".join(o)+"\n")
