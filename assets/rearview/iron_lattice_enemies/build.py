from pathlib import Path
exec(Path(__file__).parents[1].joinpath('_enemy_studio.py').read_text())

steel = paint('92b4da',.68)
red = paint('ef3729',.45)
carbon = paint('172039',.56)
amber = paint('ff920a',glow=2)


def beacon(x,y,d,r):
    for i,(scale,mat) in enumerate([(1,steel),(.82,carbon),(.54,amber),(.32,white)]):
        rod((x,y,d-.12),(x,y,d+i*.042),r*scale,mat,n=8)


def cockpit():
    plate([(-.52,.18),(-.28,.5),(.28,.5),(.52,.18),(.28,-.4),(0,-.58),(-.28,-.4)],.45,.95,red,.085)
    box(0,.08,.55,.88,.29,.25,carbon,.07)
    box(0,.08,.57,.67,.069,.04,amber)
    beacon(0,.07,.62,.22)
    for s in sides:
        box(.31*s,.32,.48,.09,.12,.08,steel)


def hornet():
    cockpit()
    for s in sides:
        plate([(s*x,y) for x,y in [(.22,.09),(1.48,.84),(1.36,.14),(.47,-.26)]],.08,.34,steel)
        plate([(s*x,y) for x,y in [(.3,-.05),(1.01,-.43),(1.21,-.89),(.43,-.41)]],.06,.3,red)
        box(s*.86,.08,.26,.36,.71,.84,carbon,.08)
        beacon(s*.86,.1,.31,.185)
        for j in range(3):
            box(s*1.29,.36+j*.1,.12,.16,.043,.06,red)


def sentinel():
    cockpit()
    for s in sides:
        box(s*.64,.02,.15,.63,.35,.47,steel)
        plate([(x*s,y) for x,y in [(.68,.86),(.99,1.23),(1.18,.27),(1,-.49),(.74,-1.25),(.61,-.27)]],.28,.56,red)
        box(s*.88,.11,.45,.46,.86,.57,carbon,.1)
        for j in range(4):
            box(s*.88,.38-j*.17,.49,.33,.088,.12,amber if j==0 else steel)
        rod((s*.83,-.34,.2),(s*.75,-1.36,.38),.15,steel,.01,6)


def lancer():
    for s in sides:
        plate([(s*x,y) for x,y in [(0,.39),(.25,.76),(1.5,-.54),(.61,-.45),(0,-.06)]],.13,.39,red)
        plate([(s*x,y) for x,y in [(.37,.37),(1.34,-.44),(.68,-.31)]],.18,.12,steel)
        box(s*.64,-.14,.34,.19,.39,.69,carbon)
        box(s*.64,-.14,.36,.09,.21,.07,amber)
    cockpit()
    rod((0,-.19,.43),(0,-.3,1.38),.29,steel,.06,6)
    beacon(0,-.3,1.4,.09)


def bulwark():
    for x,y in radial(8):
        rod((.6*x,.6*y,0),(1.18*x,1.18*y,0),.13,carbon)
        rod((1.09*x,1.09*y,0),(1.3*x,1.3*y,0),.21,steel,n=8)
        beacon(1.19*x,1.19*y,.18,.095)
    rod((0,0,-.42),(0,0,.32),.96,red,n=8,bevel=.11)
    beacon(0,0,.44,.59)
    for s in sides:
        box(s*.66,0,.54,.25,1,.48,steel,.07)
        for j in range(4):
            box(s*.66,.27-.18*j,.56,.15,.07,.06,carbon)


build([hornet,sentinel,lancer,bulwark],['ff890d','ff3022'],'f24832','pixel')
