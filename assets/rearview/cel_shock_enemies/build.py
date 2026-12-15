from pathlib import Path
exec(Path(__file__).parents[1].joinpath('_enemy_studio.py').read_text())

ink = paint('170d39',rough=.66)
violet = paint('8537e5',glow=.26)
pink = paint('ff1487',glow=.24)
gold = paint('ffb908',glow=.38)
teal = paint('22dfec',glow=.22)


def scowl(d,y):
    for s in sides:
        for i,mat in enumerate([ink,white]):
            orb(.259*s,y,d+.044*i,.3-.053*i,mat,.193-.046*i,.08,.42*s)
        orb(.21*s,y,d+.105,.088,ink,.127,.062)
        orb(.22*s-.03,y+.061,d+.16,.035,white)


def rubber():
    rod((0,.55,0),(0,1.1,0),.056,ink)
    orb(0,1.13,0,.177,gold)
    for s in sides:
        orb(.91*s,.03,0,.43,violet,.215,.23,s*.31)
        orb(.82*s,.01,.12,.18,gold,.37)
    orb(0,0,0,.88,pink,.84,.72)
    orb(0,-.49,.39,.52,gold,.3,.27)
    orb(0,-.39,.56,.29,ink,.114,.142)
    scowl(.7,.23)
    orb(-.35,.58,.46,.174,white,.055,.06,.5)


def blot():
    for i,(x,y) in enumerate(radial(11)):
        r = 1.12+.22*sin(7*i)
        rod((.35*x,.35*y,0),(r*x,r*y,0),.3,ink,.055)
        orb(x*r,y*r,0,.114+.075*cos(i*2),violet if i%3==0 else ink)
    orb(0,0,.1,.81,ink,.74,.61)
    scowl(.65,.23)
    for j in range(-2,3):
        box(j*.157,-.22+.029*j*j,.696,.137,.19,.2,teal if j==2 else white)
    orb(-.29,.53,.5,.195,violet,.069,.052,.46)


def dart():
    for s in sides:
        plate([(s*x,y) for x,y in [(.1,.28),(.67,.08),(1.46,.63),(1.17,-.26),(.11,-.37)]],0,.32,violet)
        rod((1.32*s,.67,-.71),(.56*s,-.14,.27),.185,gold,n=6)
        rod((1.32*s,.67,-.71),(1.22*s,.57,-.59),.19,pink,n=6)
        rod((.56*s,-.14,.27),(.29*s,-.43,.67),.19,white,0,6)
    rod((0,0,-.71),(0,0,.36),.606,pink,n=6)
    rod((0,0,.35),(0,-.29,1.18),.606,gold,.16,6)
    rod((0,-.29,1.18),(0,-.48,1.56),.167,ink,0,6)
    scowl(.72,.27)


def press():
    box(0,-.47,0,2.3,.55,.86,violet,.12)
    box(0,-.75,.075,2.1,.23,.8,pink,.08)
    box(0,-.925,0,2.21,.152,.79,ink)
    box(0,.05,.35,1.38,.86,.68,pink,.14)
    box(0,.58,.25,.57,.56,.44,gold)
    box(0,.88,.36,1.56,.49,.69,violet,.19)
    box(0,.91,.4,.73,.103,.1,teal)
    scowl(.43,.13)
    for j in range(-4,5):
        box(j*.23,-.4,.45,.112,.18,.06,gold if j%2 else ink)


build([rubber,blot,dart,press],['ffda09','09ddea'],'ff2690','cel')
