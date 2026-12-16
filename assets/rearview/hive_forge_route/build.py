"""Coolant return: pleated membranes and brass coupling valves."""
from math import cos, sin, tau
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from _route_studio import Press, build

COLORS = '040904 12241c 203c31 456d51 86401e d88338 84cc52 8cff73 ffefbb'


def gland(p,x,z,r,layer):
    for j,c in enumerate((0,4,5,0,6,7,8)):
        w = r*(1,.84,.73,.58,.43,.29,.16)[j]
        p.oval(c,layer+j,x,z,w,w,12)


def ring(b):
    p = Press(lambda a: 2.28+.36*cos((3 if b else 2)*a+.46)+.13*cos(6*a))
    for i,(c,lo,hi) in enumerate([(0,0,.58),(2,.07,.5),(3,.05,.16),
                                   (1,.22,.45),(4,.45,.54),(6,.054,.088)]):
        p.trim(c,i,lo,hi)
    for i in range(36):
        t = i/36
        if i%(6 if b else 4):
            for j,c in enumerate((0,3,2)):
                w = .012-j*.003
                p.stamp(c,7+j,[p.at(t-w,.53),p.at(t,.75),p.at(t+w,.53),
                               p.at(t+.013,.11),p.at(t+.004,.21)])
        else:
            gland(p,*p.at(t,.31),.41,12)
    return p


def hazard(b):
    p = Press()
    if b:  # Pinched double piston
        for s in (-1,1):
            p.box(2,1,0,s*1.1,1.61,2.12)
            for i in range(5):
                p.box(3,2,0,s*(.37+i*.39),1.92,.25)
                p.box(6,3,0,s*(.41+i*.39),1.84,.055)
            p.box(4,4,0,s*2.14,2.68,.46)
            p.box(5,5,0,s*2.16,2.48,.16)
        gland(p,0,0,1.15,6)
    else:  # Centrifugal impeller
        for i in range(6):
            a = i*tau/6
            for j,c in enumerate((0,4,5,3)):
                pts = [(.49,0),(1.8,-.6),(2.37,-.28),(1.6,-.22),(1.4,.24),(.41,.62)]
                p.stamp(c,j,[(r*cos(a+u),r*sin(a+u)) for r,u in
                              [(r-j*.065,u*.91**j) for r,u in pts]])
            gland(p,1.47*cos(a-.23),1.47*sin(a-.23),.24,5)
        gland(p,0,0,1.02,14)
    return p


build(__file__,COLORS,ring,hazard)
