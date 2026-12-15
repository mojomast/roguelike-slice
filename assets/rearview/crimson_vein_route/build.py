"""Peristaltic passage through the clot fields."""
from math import cos, sin, tau
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from _route_studio import Press, build

COLORS = '130408 27060c 4e0e19 801427 bd263a e4727d bc8648 f3ce79 ffe7d5'


def blister(p,x,z,r,layer):
    for j,col in enumerate((0,2,3,4,5,8)):
        w = r*(1,.91,.77,.56,.28,.13)[j]
        p.oval(col,layer+j,x-j*r*.069,z+j*r*.082,w,w*.92,22)


def ring(b):
    p = Press(lambda a: 2.32+(.38 if b else -.42)*cos(2*a)+.125*sin(5*a)+
              .06*cos(9*a)+.055*sin(18*a+b))
    for i,(lo,hi,c) in enumerate([(0,.64,0),(.025,.59,1),(.05,.46,2),(.12,.36,3),
                                   (.18,.29,4),(.196,.222,5),(.49,.56,3)]):
        p.trim(c,i,lo,hi)
    for i in range(32):
        t = i/32
        if i%4 == 0:
            # Calcified cusps grow across the lumen.
            tip = p.at(t+.014,-.28)
            p.stamp(6,8,[p.at(t-.013,.22),p.at(t+.014,.24),tip])
            p.stamp(8,9,[p.at(t-.009,.19),p.at(t+.003,.15),tip])
        blister(p,*p.at(t,.47+.09*sin(i)),.115+.12*cos(i*3)**4,12)
    return p


def hazard(b):
    p = Press()
    if b:  # A curtain of palatine hooks
        for i in range(-3,4):
            x = i*.61
            h = 1.1+.87*cos(i*3)
            for j,c in enumerate((2,6,7,8)):
                w = .36-j*.078
                p.stamp(c,j,[(x-w,1.42),(x+w,1.42),(x+w*.5,-h*.46),
                             (x+.21,-h),(x-w,-h*.33)])
            blister(p,x,1.45,.52,6+6*(i+3))
    else:
        for i in range(13):
            a = tau*i/13
            def point(r,t):
                return r*cos(a+t),r*sin(a+t)
            p.stamp(4,0,[point(1,-.25),point(2.27,.18),point(1,.25)])
            p.stamp(5,1,[point(1,-.15),point(2.27,.18),point(1,.02)])
            blister(p,*point(1.29,0),.395,2+6*i)
        blister(p,0,0,1.22,84)
        for i,c in enumerate([0,6,7,8,0]):
            r = .77-i*.13
            p.oval(c,91+i,0,0,r,r if i<4 else .46)
    return p


build(__file__,COLORS,ring,hazard)
