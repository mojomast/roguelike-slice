"""Paint Factory after hours: the misprint chute."""
from math import cos, sin, tau
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from _route_studio import Press, build

COLORS = '0d041a 221038 401a64 6139a1 9958ec ff3699 33f2ff ffdb27 fff7e8'


def ring(b):
    def profile(a):
        # Squashed, canted picture frame vs. torn diamond panel.
        x,z = abs(cos(a+.18)),abs(sin(a+.18))
        if b:
            return 2.84/(x+z)+.11*cos(16*a)
        return 1/((x/2.75)**5+(z/1.78)**5)**.2
    p = Press(profile)
    for i,(c,lo,hi) in enumerate([(0,0,.66),(3,.07,.56),(2,.16,.42),(0,.12,.2),
                                   (5 if b else 4,.055,.12),(1,.46,.55)]):
        p.trim(c,i,lo,hi)
    for i in range(48):
        t = i/48
        if i%6:
            p.oval(0,6,*p.at(t,.32),.059,.059)
        else:
            bolt = [(t-.019,.31),(t+.012,.8),(t+.006,.45),
                    (t+.024,.46),(t-.01,-.14),(t-.004,.29)]
            for j,c in enumerate([0,7 if b else 6]):
                p.stamp(c,7+j,[p.at(t+(u-t)*(1-.33*j),.34+(v-.34)*(1-.33*j)) for u,v in bolt])
    return p


def hazard(b):
    p = Press()
    if b:  # Splat with teeth
        for i,c in enumerate([0,3,2]):
            def radius(a):
                return (1-i*.1)*(1.86+.4*cos(9*a)+.18*sin(5*a))
            p.stamp(c,i,[(radius(a)*cos(a),radius(a)*sin(a)) for a in
                         [j*tau/200 for j in range(200)]])
        p.oval(0,4,0,-.44,1.13,.68)
        for i in range(-2,3):
            x = i*.38
            p.stamp(8,5,[(x-.18,-.12),(x+.18,-.12),(x,-.53)])
        for s in (-1,1):
            p.oval(7,5,.57*s,.54,.56,.32,angle=s*.39)
            p.oval(0,6,.46*s,.55,.13,.22)
    else:  # Paint roller with hanging drops
        for i,c in enumerate([0,4,0,5]):
            p.box(c,i,0,.46,4.72-.24*i,2.22-.24*i)
        for i in range(-3,4):
            x = .45*i
            h = 1.45+.78*cos(3*i)
            p.box(5,5,x,.41-h/2,.32,h)
            p.oval(5,6,x,.41-h,.16,.22)
            p.oval(8,7,x-.04,.46-h,.036,.065)
        p.box(8,8,0,.95,3.58,.13)
        for s in (-1,1):
            p.box(7,9,s*1.82,.44,.22,1.78)
    return p


build(__file__,COLORS,ring,hazard)
