"""The Crucible Stag — biomech. Blender -b -P build.py; REARVIEW_OUT optional."""
from pathlib import Path
exec((Path(__file__).resolve().parents[1]/'_guardian_studio.py').read_text())


def stag(charge, broken):
    copper = paint('c2642b',.65)
    bone = paint('e7e1b2',.36)
    iron = paint('374736',.74)
    black = paint('162221',.43)
    hot = paint('ffa32d',glow=1.15)
    green = paint('8eff46',glow=3.4 if charge else .69)
    orb((0,.05,0),2.32,2.91,1.27,black)
    for s in (-1,1):
        for j in range(3):
            # Hinged legs and segmented pistons.
            y = (1-j)*1.43
            x = 3.66 if j==1 else 3.19
            q = y+.51+.3*charge
            end = q-1.47
            if broken and (s==1 and j==1 or s==-1 and j==2):
                continue
            tube([(s*1.44,y,0),(s*x,q,.23)],.23,bone,False)
            tube([(s*1.52,y-.28,-.1),(s*(x-.58),q-.55,.1),(s*x,q,.13)],.104,copper)
            tube([(s*2.03,y+.18,.14),(s*(x-.43),q-.12,.18)],.304,iron,False)
            orb((s*x,q,.22),.48,.49,.53,copper)
            disc((s*x,q,.71),.33,.17,black,6)
            disc((s*x,q,.81),.19,.07,hot,6)
            tube([(s*x,q,.11),(s*(x+.48),q-.68,.23,.84),(s*(x+.1),end,.81,.01)],.31,iron)
            tube([(s*(x+.12),q,.33),(s*(x+.47),q-.7,.47,.56),(s*(x+.1),end,.81,.01)],.12,bone)
        # Double branching horn, gapped wing shells, exposed rib cage.
        offset = .44*charge
        tube([(s*.81,1.84,.1),(s*(1.68+offset),3.05,.4,.85),
              (s*(1.57+offset),3.79,.7,.53),(s*(.61+offset),4.33,.94,.015)],.49,copper)
        tube([(s*(1.64+offset),3.14,.52),(s*(1.12+offset),3.32,.74,.66),
              (s*(.64+offset),3.78,.84,.02)],.25,bone)
        orb((s*.85,1.95,.9),.86,.94,.64,iron,-s*.38)
        orb((s*.89,2.21,1.41),.51,.22,.22,green,s*.55)
        orb((s*1.61,-.12,.86),.85,2.31,.93,copper,s*.08)
        for j in range(5):
            y = 1.42-j*.74
            x = 1.9-abs(y)*.18
            if broken and (j==1 or j==3 and s==1):
                tube([(s*x,y,1.81),(s*1.66,y-.27,1.92),(s*1.24,y+.08,1.92)],.059,hot,False)
                continue
            disc((s*x,y,1.74),.29,.17,black,6)
            disc((s*x,y,1.85),.175,.1,green if charge else hot,6)
            tube([(s*2.32,y,.97,.32),(s*2.1,y+.27,1.54),
                  (s*1.5,y+.3,1.84),(s*(1.11+offset),y+.07,2.18,.13)],.135,bone)
        tube([(s*1.67,-1.4,.72),(s*1.31,-2.51,1.14,.86),(s*.71,-3.31,1.47,.025)],.38,bone)
    for j in range(4):
        orb((0,-2.02-.48*j,0),1.26-.21*j,.69,.79,copper if j%2 else iron)
        disc((0,-2.22-.48*j,.79),.16,.1,hot,6)
    disc((0,0,1.49),1.45,.5,iron,6,pi/6)
    disc((0,0,1.77),1.23,.24,bone,6,pi/6)
    disc((0,0,1.94),1.08,.17,black,6,pi/6)
    if charge:
        disc((0,0,2),1.04,.24,paint('baff83',glow=3),6,pi/6)
    else:
        for j in range(7):
            disc(polar(.585 if j else 0,j*pi/3,2.08),.308,.19,green,6,pi/6)


render(stag,'8aff64',6)
