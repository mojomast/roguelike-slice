"""Ink Gate / Balloon Sky."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _fork_studio import *

palette = '170b2b 8241bb 53efff ffdd36'
ink, violet, blue, yellow = map(rgb,palette.split())
pink = rgb('ff389a')


def profile(x,z,i):
    u = x+(.2 if i else -.2)*z
    v = z*1.33+(i-.5)*.19*x
    return (u**8+v**8)**.125,np.arctan2(v,u)/(2*pi)


def casing(r,t,i):
    q = (t*8+i*.5)%1
    outer = .837+.061*(q<.46)
    p = mix(pink,blue,(t*4+.23+i*.5)%1>.5)
    dots = (sin(t*2*pi*119)+cos(203*r))>1.02
    p = mix(p,violet,dots&(r>.743))
    p = mix(p,yellow,(q<.42)&(q>.08))
    p = mix(p,ink,(q<.05)|(r<.689)|(r>outer-.024))
    p = mix(p,rgb('fffee1'),(abs(r-.711)<.011)&(q<.8))
    # Broken diagonal ink hatching and registration marks.
    p = mix(p,ink,((t*88+r*7)%1<.33)&(q>.55)&(r>.771))
    p = mix(p,ink,abs(r-.792)+abs(q-.245)*.37<.044)
    p = mix(p,pink,abs(r-.792)+abs(q-.245)*.37<.023)
    return p,(r>.656)&(r<outer)


def landscape(x,z,rng):
    sky = mix(rgb('35206d'),rgb('fd7fa0'),.59-.46*z)
    t = np.arctan2(z+.28,x-.29)
    sky += (sin(t*22)>0)[...,None]*yellow*.076
    sky = mix(sky,violet,(cos(x*203)+sin(z*203)>1.4)&(z>.39))
    d = sqrt((x-.29)**2+(z+.28)**2)
    sky = mix(sky,ink,d<.4)
    sky = mix(sky,yellow,d<.385)
    for j in range(3):
        u = x*(10-j*3)+j*.5
        top = -.29-j*.17+.14*sin(np.floor(u)*77)+abs(x)*.23
        wall = mix(ink,violet,.77-j*.31+.22*(u%1<.31))
        wall = mix(wall,blue*.8,(u*3%1<.4)&(z*24%1<.41)&(sin(u*3)>0))
        sky = mix(sky,ink,z<top)
        sky = mix(sky,wall,(z<top-.017)&(u%1>.055))
    drift = np.zeros_like(sky)
    mask = np.zeros_like(x,dtype=bool)
    for i in range(12):
        near = i>=6
        h = .117 if near else .057
        u = (x-(-1)**i*(.76+.107*sin(i*7) if near else .25+.43*cos(i*6)))/h
        v = (z-((i%6)//2-.8)*.61-.12*cos(i))/h
        rope = (abs(u-.14*sin(v*2))<.038)&(v<0)&(v>-3)
        d = u*u+.67*v*v
        paint = mix(ink,[blue,pink,yellow][i%3],d<.83)
        paint = mix(paint,violet,(d<.82)&(u-v>.61))
        paint = mix(paint,rgb('fffdeb'),(u+.42)**2+(v-.52)**2<.036)
        if near:
            drift = mix(drift,paint,(d<1)|rope)
            mask |= (d<1)|rope
        else:
            sky = mix(sky,paint,(d<1)|rope)
    return sky*.78,drift,mask


build(__file__,profile,casing,landscape,palette)
