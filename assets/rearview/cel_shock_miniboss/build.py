"""Tempo Imp — toon_cel. Blender -b -P build.py; REARVIEW_OUT optional."""
from pathlib import Path
exec((Path(__file__).resolve().parents[1]/'_guardian_studio.py').read_text())


def imp(charge, broken):
    ink = paint('200f39',0,.95)
    grape = paint('8e33ff',0,.8,.4)
    pink = paint('ff218a',0,.7,.46)
    mint = paint('13ecff',0,.8,.65)
    yellow = paint('ffcc21',0,.77,.58)
    shine = paint('fffaec',glow=1)
    box((0,3.29,0),.39,1.18,.36,yellow)
    for s in (-1,1):
        ring((s*.65,3.64,0),.55,.19,ink)
        ring((s*.65,3.64,.14),.55,.128,yellow)
        # Concertina arms with detached cuff stripes.
        h = 1.36 if charge else -.7
        for j in range(6):
            orb((s*(1.86+j*.29),h*j/5,0),.39,.49,.42,ink)
            orb((s*(1.86+j*.29),h*j/5,.13),.33,.41,.4,mint if j%2 else grape)
        if broken and s==1:
            for a in (-.62,.62):
                box((3.39,h,.6),1,.23,.12,pink,a)
        else:
            orb((s*3.59,h,.63),.85,1,.74,ink)
            orb((s*3.59,h,.8),.77,.91,.73,pink)
            for j in (-1,0,1):
                orb((s*(3.65+j*.42),h+.27,1.26),.29,.52,.28,pink)
                orb((s*(3.6+j*.42),h+.55,1.49),.094,.13,.07,shine)
            orb((s*3.22,h-.37,1.39),.44,.34,.29,grape,s*.53)
        orb((s*1,-2.29,0),.44,.82,.43,yellow)
        orb((s*1.3,-2.96,.16),1.04,.63,.65,ink,s*-.16)
        orb((s*1.3,-2.93,.34),.96,.54,.6,grape,s*-.16)
        orb((s*1.5,-3.17,.77),.81,.22,.28,mint,s*-.16)
        plate((s*1.17,-3.49,0),[(-.32,0),(.32,0),(0,-.76)],.27,pink)
    orb((0,.17,0),2.41,2.78,1.35,ink)
    orb((0,.17,.22),2.29,2.66,1.28,grape)
    orb((0,-.32,.64),2.13,1.97,1.19,pink)
    orb((0,1.79,1.18),1.85,.81,.62,ink)
    for s in (-1,1):
        box((s*.72,1.98,1.88),.91,.28,.18,mint,s*.39,.084)
        if broken and s==1:
            box((s*.72,1.98,1.95),.88,.24,.17,mint,-.95)
        for j in range(3):
            disc((s*(1.77+j*.097),.31-j*.26,1.53),.074,.11,ink)
    for radius,z,m in [(1.33,1.92,ink),(1.21,2.04,yellow)]:
        for i in range(10):
            a = tau*i/10+.18*charge
            if broken and i in (1,4,6,7):
                continue
            box(polar(radius,a,z),.53,.53,.19,m,a)
        disc((0,0,z),radius,.21,m)
    disc((0,0,2.22),1.02,.21,ink)
    if charge:
        disc((0,0,2.37),.97,.19,paint('fff58b',glow=4))
    else:
        disc((0,0,2.37),.82,.18,grape)
        plate((0,0,2.51),[(-.13,.68),(.43,.68),(.1,.09),(.49,.09),(-.34,-.73),(-.14,-.12),(-.49,-.12)],.08,yellow)
    if broken:
        tube([(-1.26,.96,2.64),(-.59,.67,2.64),(-.88,.39,2.64),(-.43,-.18,2.64),(-.8,-1.22,2.64)],.067,ink,False)


render(imp,'ffe327',5)
