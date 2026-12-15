"""Freight lock: pressed steel sluices with staggered inspection markings."""
from math import cos, sin, tau
from pathlib import Path
import sys

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from _route_studio import Press, build

COLORS = '060910 0e1624 1c2b40 364b65 8196ad 742130 e34a31 f99523 fff0b9'


def ring(b):
    def profile(a):
        x,z = abs(cos(a)),abs(sin(a))
        return min(2.08/x if x else 9, 2.55/z if z else 9, 2.91/(x+z)) if b else min(
            2.64/x if x else 9,1.94/z if z else 9,3.72/(x+z))
    p = Press(profile)
    p.trim(0,0,0,.53)
    p.trim(3,1,.025,.065)
    p.trim(1,1,.11,.49)
    for j in range(32):
        t = j/32
        p.trim(2,2,.13,.42,t+.001,t+.029)
        p.trim(3,3,.36,.41,t+.001,t+.028)
        if (j+b)%4 == 0:
            p.trim(5,4,.07,.55,t+.002,t+.028)
            p.trim(6,5,.43,.51,t+.003,t+.027)
            for d in (.007,.013,.019):
                p.trim(7,6,.15,.32,t+d,t+d+.003)
        else:
            p.trim(0,4,.18,.31,t+.005,t+.025)
            p.trim(4 if j%2 else 7,5,.215,.256,t+.008,t+.021)
    return p


def hazard(b):
    p = Press()
    if b:  # Chained lifting clamp
        for s in (-1,1):
            for j,c in enumerate((0,3,5,6)):
                p.stamp(c,j,[(s*x*(1-j*.054),z*(1-j*.063)) for x,z in
                              [(.22,1.85),(1.78,.65),(1.9,-.92),(.45,-2.02),
                               (.92,-.68),(.85,.12),(.18,.68)]])
            for i in range(3):
                p.box(1,5,1.35*s,-.12-i*.23,.54,.11)
        p.box(2,6,0,1.31,1.38,1.95)
        for i in range(4):
            p.box(7,7,0,2.12-.25*i,1.08,.12)
    else:  # Sliding barricade
        for layer,(c,w,h) in enumerate([(0,4.6,1.85),(3,4.46,1.71),(1,4.26,1.51)]):
            p.box(c,layer,0,0,w,h)
        for i in range(-4,5):
            x = .4*i
            p.stamp(7,4,[(x-.38,-.62),(x-.18,-.62),(x+.38,.62),(x+.18,.62)])
        for s in (-1,1):
            p.box(5,5,2*s,0,.49,2.66)
            p.box(6,6,2*s,0,.32,2.41)
            p.box(8,7,2*s,0,.12,1.7)
    for i,c in enumerate([0,4,2,0,7,8]):
        p.oval(c,8+i,0,b*.87,.83-i*.125,.83-i*.125,8)
    return p


build(__file__,COLORS,ring,hazard)
