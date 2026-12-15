"""Contractile valve / Clot Fields."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _fork_studio import *

palette = '170417 9d102c ff8881 ffc988'
black, red, rose, pearl = map(rgb,palette.split())


def profile(x,z,i):
    if i:
        x,z = z,x
    t = np.arctan2(z,x)
    y = abs(z)*1.23
    radius = .46*y+sqrt(x*x+.54*y*y)
    return radius+.018*cos(t*6+i), t/(2*pi)


def casing(r,t,i):
    a = t*2*pi
    p = a*(19+4*i)+1.3*sin(a*5)+.8*sin(a*8+1)
    lip = r+.019*sin(p)+.014*cos(3*a)
    muscle = sqrt(sat(1-((lip-.808)/.145)**2))
    folds = .6+.24*cos(p)+.09*cos(p*2)+.05*sin(6*p+lip*65)
    h = muscle*folds+.27*glow(lip-.712,.024)+.035*sin(r*229+sin(p)*2)
    hue = mix(black,red, .16+.86*h)
    spec = relief(h,6)
    hue = mix(hue,rose,spec*h*.88)+pearl*(glow(lip-.71,.007)*spec)[...,None]*.75
    bead = ((lip-.84)/.042)**2+(sin(p*.5)/.4)**2
    hue += (glow(bead-.77,.25)*.42+exp(-bead*3)*.74)[...,None]*rose
    hue += glow(bead-.3,.15)[...,None]*pearl*.4
    return hue,(lip>.67)&(lip<.934+.019*cos(p*2))


def landscape(x,z,rng):
    sky = mix(black,red,glow(z+.18+.14*sin(x*3),.63)*.77)
    # Capillary fans arch away from the current.
    for j in range(9):
        d = abs(z-.34*sin(x*(2+j*.32)+j)-.059*sin(12*x+j)-(-1)**j*(.59+.038*j))
        sky = mix(sky,black,glow(d,.04+j*.009)*.78)
        sky += glow(d-.048,.009)[...,None]*red*.29
    flecks(sky,x,z,rng,630,rose)
    drift = np.zeros_like(sky)
    mask = np.zeros_like(x,dtype=bool)
    for i in range(66):
        near = i>=56
        cx,cz = rng.uniform(-1,1,2)
        if near:
            cx = (-1)**i*rng.uniform(.64,.97)
            cz = (i//2-30)*.39+rng.uniform(-.1,.1)
        size = rng.uniform(.07,.161) if near else rng.uniform(.018,.087)
        a = rng.uniform(-1.2,1.2)
        u = ((x-cx)*cos(a)+(z-cz)*sin(a))/size
        v = ((z-cz)*cos(a)-(x-cx)*sin(a))/size*1.64
        d = sqrt(u*u+v*v)
        cell = mix(black,red,glow(d-.68,.31)*(.81+.28*v-.3*u))
        cell += glow(d-.76,.089)[...,None]*rose*sat(v-u)[...,None]*.73
        if near:
            drift = mix(drift,cell,d<1)
            mask |= d<1
        else:
            sky = mix(sky,cell,sat((1-d)*7)*.68)
    return sky,drift,mask


build(__file__,profile,casing,landscape,palette)
