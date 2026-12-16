from pathlib import Path
exec(Path(__file__).parents[1].joinpath('_enemy_studio.py').read_text())

blood = paint('b50723',rough=.18)
pink = paint('f66d83',rough=.24)
dark = paint('430423',rough=.2)
bone = paint('eed5b7')
bile = paint('ffb622',glow=.84)


def eye(x,y,d,r):
    for offset,scale,color in [(0,1,dark),(.19,.8,bone),(.43,.59,bile),(.61,.33,dark)]:
        orb(x,y+offset*r*.22,d+offset*r,r*scale,color,depth=.42*r)
    orb(x-.12*r,y+.37*r,d+r,.115*r,white)


def antibody():
    for x,y in radial(3,-tau/4):
        for j in range(6):
            r = .36+j*.163
            orb(x*r,y*r,-.15+j*.04,.28-.023*j,[blood,pink,dark][j%3])
        for sign in sides:
            rod((x*1.12,y*1.12,.04),(x*1.43+sign*y*.2,y*1.43-sign*x*.2,.25),.138,bone,.004)
    orb(0,0,.11,.62,blood)
    eye(0,.1,.63,.4)
    for x,y in radial(9):
        orb(.48*x,.48*y,.52,.087,pink)


def clotter():
    orb(0,0,0,.97,dark)
    for i,(x,y) in enumerate(radial(13)):
        r = .35+.11*sin(4*i)
        orb(.93*x,.84*y,.07,r,blood)
        orb(.85*x,.78*y,r,.39*r,pink)
        orb(1.04*x,.93*y,r,.16*r,bone)
    for s in sides:
        eye(.38*s,.31,.86,.36)
        eye(.28*s,-.27,.8,.23)


def leech():
    for s in sides:
        for j in range(12):
            t = j/11
            orb(s*(.55+.75*t),.63*sin(4*t)-.06,-.32*t,.26-.145*t,pink if j%3==0 else blood)
        orb(.39*s,0,.07,.32,blood,.68,.46,-s*.38)
    orb(0,0,.27,.59,pink,.65)
    orb(0,.07,.62,.49,dark,.54,.32)
    for x,y in radial(14):
        rod((x*.445,.13+y*.49,.77),(x*.255,.17+y*.27,1.09),.095,bone,.003)
    orb(0,.18,.94,.16,bile)


def spitter():
    for s in sides:
        orb(.65*s,-.28,0,.47,blood,.6)
        for j in range(4):
            orb((.91-.09*j)*s,-.54+.2*j,.39,.14,pink,.21,.12,s*.53)
        rod((s*.37,.53,0),(s*.59,1.31,.17),.23,bone,.005)
        eye(.4*s,.57,.36,.205)
    orb(0,.24,0,.63,blood,.79)
    for j in range(4):
        orb(0,-.12+j*.035,.35+.21*j,.535-j*.04,[dark,blood,pink,blood][j],depth=.29)
    orb(0,.035,1.18,.328,dark,depth=.18)
    orb(0,.09,1.33,.224,bile,depth=.125)
    for s in sides:
        orb(.225*s,-.24,1.18,.065,bile,.16)


build([antibody,clotter,leech,spitter],['efba22','fa2338'],'e94d73')
