"""Coronary Orchid — blood_flesh. Blender -b -P build.py; REARVIEW_OUT optional."""
from pathlib import Path
exec((Path(__file__).resolve().parents[1]/'_guardian_studio.py').read_text())


def flower(charge, broken):
    garnet = paint('62091f',0,.24)
    ruby = paint('c71832',0,.25)
    pink = paint('ff7778',0,.29)
    ivory = paint('ffe3b4',0,.31,.12)
    dark = paint('30061b',0,.2)
    sap = paint('ff6451',glow=2 if charge else .45)
    for s in (-1,1):
        for t in (-1,1):
            if broken and t==s:
                continue
            tube([(s*1.7,t,-.1,1.6),(s*3,t*1.5,0), (s*4,t*.86,.2,.66),
                  (s*4.25,t*1.74,.33,.33),(s*3.8,t*2.32,.46,.02)],.29,garnet)
            for i in range(3):
                orb((s*(3.42+i*.21),t*(1.03-.065*i),.38),.13,.17,.14,pink)
    orb((0,0,-.2),2.65,2.62,1.17,garnet)
    for i in range(10):
        a = tau*i/10+pi/10
        long = i%5==2
        r = (3 if long else 2.6)+charge*.24
        if broken and i in (0,4,7):
            for j in (-1,0,1):
                tube([polar(1.74,a,.89),polar(2.4,a+j*.16,.71),(*polar(3.24,a+j*.23-.16,.5),.02)],.13,sap if j==0 else dark)
            continue
        orb(polar(r,a,0),1.04,.78,.66,ruby,a)
        orb(polar(r+.29,a,.44),.57,.46,.32,pink,a)
        for j in range(3):
            orb(polar(r+.48-.16*j,a+.072*(j-1),.73),.165,.114,.11,ivory,a)
        orb(polar(r-.58,a,.79),.97,.66,.59,garnet,a)
        for j in (-1,1):
            tube([polar(r+.25,a+j*.19,.44),polar(r-.21,a+j*.21,1.08),
                  polar(r-.73,a+j*.14,1.32),(*polar(1.34,a,1.55),.06)],.09,ruby)
        tube([polar(r-.13,a,.86),polar(r-.61,a+.05,1.42),(*polar(1.6,a-.07,1.5),.1)],.047,sap)
    ring((0,0,1.05),1.49,.53,dark)
    for i in range(24):
        a = tau*i/24
        reach = 1.12+.31*charge-.2*(i%2)
        orb(polar(1.62,a,1.56),.41,.235,.24,ruby,a+.35)
        if broken and i%5==0:
            continue
        tube([polar(1.67,a,1.71),polar(1.48,a+.034,1.98),(*polar(reach,a+.14,2.08),.01)],.15,ivory)
    orb((0,0,1.41),1.19,1.19,.53,paint('fff4bf' if charge else 'f59c64',0,.19,3 if charge else .31))
    if not charge:
        orb((0,0,1.92),.32,.81,.16,dark)
        orb((-.12,.31,2.07),.12,.21,.055,ivory,-.5)
        orb((.07,-.23,2.08),.08,.095,.06,sap)


render(flower,'ffd5a1',10)
