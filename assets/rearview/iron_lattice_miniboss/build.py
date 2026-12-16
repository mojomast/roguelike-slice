"""Portcullis Nine — hardsurface_pixel. Blender -b -P build.py; REARVIEW_OUT optional."""
from pathlib import Path
exec((Path(__file__).resolve().parents[1]/'_guardian_studio.py').read_text())


def gate(charge, broken):
    steel = paint('92abc9',.75)
    red = paint('e63725',.45)
    hull = paint('344762',.67)
    black = paint('111828')
    lamp = paint('ffaa34',glow=4 if charge else 1)
    heat = paint('ff5422',glow=3)
    disc((0,0,0),3.1,1,hull,8,pi/8,.18)
    for s in (-1,1):
        box((3*s,0,-.4),1.84,3.5,1.16,black)
        box((3.72*s,0,.3),.88,2.12,.8,hull,0,.17)
        for j in range(-3,4):
            box((s*3.74,j*.24,.74),.59,.135,.14,steel if j%3 else lamp)
        for t in (-1,1):
            y = t*(2.22+.36*charge)
            box((s*1.66,y,-.24),3.2,1.27,1.16,steel,0,.13)
            box((s*3.64,t*1.73,-.12),1.34,1.05,1.1,hull,0,.18)
            box((s*3.64,t*1.73,.5),1.07,.76,.21,black)
            for j in (-1,0,1):
                box((s*3.64+j*.265,t*1.73,.62),.13,.45,.08,lamp,-s*t*.34,.02)
            for j in range(4):
                box((s*(2.12+j*.23),t*1.11,.48),.13,1.88,.34,hull)
            if broken and s==t:
                for j in range(4):
                    tube([(s*.7,y,.5),(s*1.1,y+j*.12,.66),(s*2,y-.4,.63),(s*2.6,y,.5)],.062,heat if j==1 else black)
                continue
            outline = [(.1,-.55),(.1,.68),(.48,1.05),(2.08,1.05),(3,.16),(3,-.55)]
            plate((0,y,.63),[(s*x,t*v) for x,v in outline],.75,red,0,.11)
            box((1.58*s,y-t*.29,1.01),2.38,.22,.09,black)
            box((1.58*s,y-t*.29,1.07),1.91,.07,.05,lamp)
            for j in range(3):
                box(((1.44+j*.25)*s,y+t*.53,1.02),.14,.49,.08,steel,-s*t*.64,.02)
            disc((2.68*s,y,1.02),.137,.08,hull,6)
        box((2.54*s,0,.94),.86,1.81,.55,steel,0,.11)
        box((2.54*s,0,1.23),.59,1.44,.11,black)
        for i in range(-2,3):
            box((2.54*s,i*.255,1.31),.44,.13,.09,red if not charge else lamp)
    for z,r,m in [(1,2.08,black),(1.2,1.84,steel),(1.34,1.61,hull),(1.44,1.33,black)]:
        disc((0,0,z),r,.25,m,8,pi/8)
    for i in range(8):
        a = i*pi/4
        box(polar(1.49,a,1.58),.32,.79,.26,red if i%2 else steel,a)
        box(polar(1.49,a,1.73),.09,.52,.04,lamp,a)
    disc((0,0,1.61),1.09 if charge else .84,.18,paint('fff2aa' if charge else 'ff7816',glow=4 if charge else .64),8,pi/8)
    if not charge:
        for j in (-1,1):
            box((0,j*.27,1.74),1.48,.07,.05,black)
        box((0,0,1.75),.72,.33,.08,lamp)
    if broken:
        tube([(-1.5,1.28,1.84),(-.84,.56,1.84),(-.96,.21,1.84),(-.21,-.61,1.84)],.055,heat,False)


render(gate,'ffaa32',8)
