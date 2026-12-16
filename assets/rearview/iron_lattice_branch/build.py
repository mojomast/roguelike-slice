"""Ore lock / orbital drydock."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _fork_studio import *

palette = '080e20 415778 b4cfe3 ff9938'
ink, steel, rim, fire = map(rgb, palette.split())


def profile(x,z,i):
    x,z = (x*1.14,z) if i else (x,z*1.13)
    return (abs(x)**1.34+abs(z)**1.34)**(1/1.34), np.arctan2(z,x)/(2*pi)


def casing(r,t,i):
    q = abs((t*(12+i*4)+.5)%1-.5)
    y = r-.038*(q>.32)
    hull = (y>.677)&(y<.921-.043*(q>.4))
    p = mix(ink,steel,.35+.38*cos(12*pi*t))
    plate = minimum(.39-q,.069-abs(y-.825))
    p = mix(p,steel,plate>0)
    p = mix(p,rim*.82,(plate>0)&(plate<.009))
    p = mix(p,rgb('aa3028'),(q<.225)&(abs(y-.829)<.052))
    p = mix(p,ink,(abs(y-.831)<.025)&(q<.181))
    p = mix(p,fire,(abs(y-.831)<.015)&(q<.153)&(t*160%1<.76))
    p = mix(p,rim,(abs(y-.715)<.006)|(abs(y-.91)<.005))
    p = mix(p,fire,(abs(y-.691)<.007)&(q<.27))
    bolt = ((q-.3)*.36)**2+(y-.824)**2
    p = mix(mix(p,ink,bolt<.00032),rim,bolt<.0001)
    return p,hull


def landscape(x,z,rng):
    sky = mix(ink,rgb('5276a0'),glow(z+.31,.46))
    planet = sqrt((x+.56)**2+(z+.68)**2)
    sky += glow(planet-.99,.065)[...,None]*rim*.42
    sky = mix(sky,mix(ink,steel,.48+.27*sin(z*50+x*7)),planet<.99)
    sky += glow(planet-.99,.009)[...,None]*rim*.66
    flecks(sky,x,z,rng,380,rim)
    for j in range(3):
        k = x*(19-6*j)+j*.43
        roof = -.32-.18*j+.11*sin(np.floor(k)*44)+abs(x)*.32
        a = abs(k%1-.5)
        wall = mix(ink,steel,(.87-.27*j)*(.43+.49*(a>.32)))
        wall = mix(wall,fire*.74,(z*39%1<.17)&(a<.25)&(sin(k*2)>0))
        sky = mix(sky,wall,z<roof)
    # Foreground cantilevers and beacon mast.
    u = abs(x)-.86+.055*sin(4*z)
    v = z*4%1
    bars = (abs(abs(u)-.082)<.017)|(abs(abs(u)*6-abs(v-.5))<.08)
    frame = mix(steel*.59,rim*.67,abs(u+.081)<.006)
    frame = mix(frame,fire,(v<.06)&(abs(u)>.052))
    return sky,frame,bars&(abs(u)<.1)&(abs(z-.15*x)>.13)


build(__file__,profile,casing,landscape,palette,pixel=True)
