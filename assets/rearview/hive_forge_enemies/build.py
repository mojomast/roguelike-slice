from pathlib import Path
exec(Path(__file__).parents[1].joinpath('_enemy_studio.py').read_text())

bronze = paint('d36b28',.67)
chrome = paint('aed1bc',.84,.17)
shell = paint('78ac44',.49)
bone = paint('e2dbaf',.25)
joint = paint('1a302a',.66)
lime = paint('93ff38',glow=1.5)


def cell(x,y,d,r):
    for i,(scale,mat) in enumerate([(1,bronze),(.8,joint),(.54,lime),(.3,white)]):
        rod((x,y,d-.21),(x,y,d+i*.037),r*scale,mat,n=6,bevel=r*.08)


def forge():
    orb(0,0,0,.74,joint,.86)
    for s in sides:
        for j in range(4):
            x = s*(.42+.09*sin(j))
            y = .52-.32*j
            orb(x,y,.29,.33,shell,.193,.31,s*.39)
            orb(x,y,.56,.18,bone,.058,.1,s*.4)
        rod((s*.63,0,0),(s*1.11,0,.05),.127,chrome)
        orb(s*1.13,0,.09,.21,bronze,.56)
        rod((s*1.13,0,0),(s*1.49,0,.18),.17,chrome,.003)
        cell(s*1.13,.03,.29,.137)
    cell(0,.14,.78,.445)
    for j in range(3):
        box(0,-.34-.137*j,.65-j*.09,.44-.08*j,.08,.24,bronze)


def rivet():
    orb(0,0,0,.87,bronze)
    for i,(x,y) in enumerate(radial(10,tau/20)):
        rod((x*.72,y*.72,0),(x*1.2,y*1.2,0),.103,joint)
        if i%2:
            rod((x*.94,y*.94,0),(x*1.47,y*1.47,0),.172,bone,0)
        else:
            rod((x*1.1,y*1.1,0),(x*1.33,y*1.33,0),.21,chrome,n=6)
        orb(x*.72,y*.72,.41,.164,shell)
        orb(x*.72,y*.72,.54,.072,lime)
    cell(0,.15,.84,.564)


def wasp():
    for s in sides:
        for y in [-.6,.84]:
            orb(.76*s,y*.62,-.08,.79,chrome,.187,.17,s*y*.71)
            orb(.8*s,y*.62,.043,.53,shell,.083,.09,s*y*.71)
        orb(.3*s,.07,.32,.253,bronze,.403,.23,-s*.46)
        cell(.295*s,.12,.55,.184)
        rod((s*.34,-.15,.31),(s*.2,-.85,.5),.124,bone,0)
    orb(0,0,.04,.38,joint,.68)
    for j in range(4):
        orb(0,.49-j*.18,.46,.196-.028*j,chrome,.103,.145)


def turret():
    orb(0,-.44,0,.92,shell,.55)
    for s in sides:
        rod((s*.56,-.49,0),(s*1.14,-.82,.27),.253,bronze,.143)
        rod((s*1.14,-.82,.27),(s*1.01,-1.17,.53),.164,chrome,.023)
        for j in range(3):
            x = (.49+j*.21)*s
            rod((x,-.38,.04),(x*.77,1.16-.31*j,.02),.216,bone,.027)
            orb(x,-.29,.22,.177,joint)
            cell(x,-.29,.38,.116)
    for j in range(4):
        rod((0,.19,.15*j-.15),(0,.19,.15*j+.06),.54-.043*j,bronze if j%2 else joint,n=12)
    cell(0,.19,.61,.42)
    for j in range(3):
        box(0,-.48-j*.145,.84-.12*j,.66-.1*j,.101,.34,bone)


build([forge,rivet,wasp,turret],['ffb92b','85ff46'],'90d254')
