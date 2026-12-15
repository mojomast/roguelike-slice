"""Piston Heart / Neural Spire."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _fork_studio import *

palette = '08180f 827338 c7ff89 ff9228'
ink, brass, acid, amber = map(rgb,palette.split())


def profile(x,z,i):
    if i:
        x,z = z,x
    u = abs(x)*1.34
    r = sqrt(u*u+maximum(abs(z)*1.06-.37*u,0)**2)
    return r,np.arctan2(z,x)/(2*pi)


def casing(r,t,i):
    q = (t*(26+6*i)+.5)%1-.5
    tooth = sqrt(sat(1-(q/.46)**2))
    d = r+.024*tooth
    h = sqrt(sat(1-((d-.828)/.13)**2))*tooth
    chrome = relief(h,4)
    p = mix(ink,brass,chrome*h*2)
    p += (h*chrome**4)[...,None]*rgb('f9f0c4')
    p = mix(p,ink,abs(d-.822)<.026)
    p += glow(d-.822,.012)[...,None]*acid
    p = mix(p,brass,abs(d-.704)<.027)
    p += glow(d-.696,.006)[...,None]*amber
    bead = ((r-.889)/.034)**2+(q/.234)**2
    p = mix(p,ink,bead<1.22)
    p += exp(-bead*2)[...,None]*amber*1.45
    return p,(r>.679-.045*tooth)&(r<.849+.103*tooth)


def landscape(x,z,rng):
    sky = mix(ink,rgb('6b8b44'),glow(z-.12,.45)*(.8+.15*sin(x*22+z*3)))
    # Successive ranks of suspended nerve towers with illuminated tips.
    for k in range(3):
        t = x*(8-2*k)+.33*k
        u = abs(t%1-.5)
        v = z+.18+.27*k-.21*sin(np.floor(t)*67)-.26*abs(x)
        tip = sqrt(u*u+v*v*2)
        hull = (u<.11-.24*v+.025*sin(v*92))&(v<0)
        metal = mix(ink,brass,.28+.15*cos(u*52)-.06*k)
        sky = mix(sky,metal,hull|(tip<.158))
        sky += glow(tip,.089)[...,None]*acid*.77
        sky += (glow(u-.052,.014)*(v<0))[...,None]*amber*.52
    flecks(sky,x,z,rng,540,amber)
    drift = np.zeros_like(sky)
    mask = np.zeros_like(x,dtype=bool)
    for i in range(3):
        q = z*7+i*2.1
        u = abs(x)-.824-.105*sin(q)-.04*cos(2*q+x)
        nerve = sqrt((u/.068)**2+(sin(2*q)/.49)**2)
        cable = mix(ink,brass,glow(u+.009,.009))
        cable = mix(cable,ink,nerve<1)
        cable += glow(nerve-.78,.11)[...,None]*brass
        cable += glow(nerve,.46)[...,None]*acid
        cover = (abs(u)<.019)|(nerve<1)
        drift = mix(drift,cable,cover)
        mask |= cover
    return sky,drift,mask


build(__file__,profile,casing,landscape,palette)
