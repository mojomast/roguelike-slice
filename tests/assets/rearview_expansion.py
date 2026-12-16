"""Shared image contracts for the level 2–5 rear-camera assets (stdlib only)."""
from itertools import combinations
from math import hypot
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from tests.assets.test_rearview_neon_reef import read_png

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'assets/rearview'
THRESHOLD = bytes(int(i >= 128) for i in range(256))


def mask(rows):
    return b''.join(row[3::4] for row in rows).translate(THRESHOLD)


def overlap(a, b):
    left, right = int.from_bytes(mask(a), 'big'), int.from_bytes(mask(b), 'big')
    return (left & right).bit_count() / (left | right).bit_count()


def light(rows, center=False):
    n = len(rows)
    lo, hi = (n*7//16, n*9//16) if center else (0, n)
    value = count = 0
    for row in rows[lo:hi:2]:
        for i in range(lo*4, len(row) if not center else hi*4, 8):
            if center or row[i+3] >= 128:
                value += (299*row[i]+587*row[i+1]+114*row[i+2])*row[i+3]
                count += 1
    return value/(255000*count)


def clearance(rows):
    """Radius of the largest centered empty disk, measured in pixels."""
    c = len(rows)//2
    return min(hypot(x-c,y-c) for y,row in enumerate(rows)
               for x,a in enumerate(row[3::4]) if a >= 128)


class Set:
    @classmethod
    def setUpClass(cls):
        cls.source = ART / (cls.level+'_'+cls.kind)
        cls.out = cls.source
        if os.getenv('REARVIEW_SKIP_RENDER') != '1':
            tmp = tempfile.TemporaryDirectory()
            cls.addClassCleanup(tmp.cleanup)
            cls.out = Path(tmp.name)
            blender = os.getenv('BLENDER') or shutil.which('blender')
            if not blender:
                raise AssertionError('Set BLENDER or REARVIEW_SKIP_RENDER=1')
            subprocess.run([blender,'-b','--factory-startup','-noaudio','--python-exit-code',
                            '1','-P',cls.source/'build.py'], cwd=ROOT, check=True,
                           env=dict(os.environ,REARVIEW_OUT=tmp.name), timeout=840,
                           stdout=subprocess.DEVNULL)

    def image(self, name, size=1024, opaque=False, overlay=False):
        w,h,kind,rows = read_png(str(self.out/(name+'.png')))
        self.assertEqual((w,h), (size,size) if isinstance(size,int) else size, name)
        self.assertEqual(kind,6,name)
        self.assertIsNotNone(rows,name)
        alpha = b''.join(r[3::4] for r in rows)
        if opaque:
            self.assertEqual(min(alpha),255,name)
        else:
            self.assertLess(max(alpha[0],alpha[w-1],alpha[-w],alpha[-1]),16,name)
            self.assertGreater(alpha.count(0),.1*w*h,name)
            if not overlay:
                self.assertGreater(sum(alpha.count(i) for i in range(250,256)),.005*w*h,name)
        return rows

    def test_sheet_and_sources(self):
        for f in ('NOTES.md','build.py'):
            self.assertTrue((self.source/f).is_file())
        self.image('contact_sheet',(1280,720) if self.kind=='enemies' else (1600,900),True)


class Enemies(Set):
    kind = 'enemies'

    def test_front_views(self):
        craft = {}
        for name in ('drone_a','drone_b','interceptor','turret_pod'):
            rows = craft[name] = self.image(name,512)
            mass = mask(rows)
            pixels = mass.count(1)
            self.assertGreater(pixels,.04*512**2,name)
            for coord in (lambda i: i%512, lambda i: i//512):
                mean = sum(coord(i) for i,a in enumerate(mass) if a)/pixels
                self.assertLess(abs(mean-255.5),.12*512,name)
        for a,b in combinations(craft,2):
            self.assertLess(overlap(craft[a],craft[b]),.86,(a,b))

    def test_projectile_shapes(self):
        def roundness(key):
            m = mask(self.image('shot_'+key,128))
            r = max(hypot(i%128-63.5,i//128-63.5) for i,a in enumerate(m) if a)
            return m.count(1)/(3.141593*r*r)
        circle, spikes = roundness('reflectable'), roundness('unreflectable')
        self.assertGreater(circle,.85)
        self.assertLess(spikes,.75)
        self.assertGreater(circle-spikes,.18)


class Miniboss(Set):
    kind = 'miniboss'

    def test_guardian(self):
        poses = [self.image('miniboss_'+s) for s in ('idle','windup','damaged')]
        for pose in poses:
            self.assertGreater(mask(pose).count(1),.08*1024**2)
            self.assertGreater(light(pose,True),35)
            self.assertGreater(pose[512][512*4+3],200)
        idle, charge, damaged = poses
        self.assertGreater(light(charge,True),light(idle,True)*1.10)
        self.assertTrue(damaged != idle and damaged != charge)

    def test_weakpoint(self):
        rows = self.image('miniboss_weakpoint',256,overlay=True)
        alpha = b''.join(row[3::4] for row in rows)
        self.assertGreater(max(alpha),128)
        self.assertLess(alpha.count(255),.25*256**2)
        self.assertGreater(sum(0<a<250 for a in alpha),.01*256**2)


class Scenery(Set):
    def rings(self, prefix):
        pair = [self.image(prefix+'_ring_'+s) for s in 'ab']
        for rows in pair:
            self.assertEqual(rows[512][512*4+3],0)
            self.assertGreater(clearance(rows),150)
            self.assertGreater(mask(rows).count(0),.20*1024**2)
        self.assertLess(overlap(*pair),.86)
        return pair

    def reference(self, name):
        path = Path(os.getenv('REARVIEW_MAIN_ROOT',ART))/self.level/('tunnel_'+name+'.png')
        if path.exists() or 'REARVIEW_MAIN_ROOT' in os.environ:
            return read_png(str(path))[3]


class Branch(Scenery):
    kind = 'branch'

    def test_fork(self):
        fork = self.image('fork_gate')
        for y in range(480,544):
            for x in (256,768):
                self.assertLess(max(fork[y][(x-32)*4+3:(x+32)*4:4]),16)
            self.assertGreater(fork[y][512*4+3],240)

    def test_scenery(self):
        pair = self.rings('enclosed')
        for letter in 'ab':
            ref = self.reference('ring_'+letter)
            if ref:
                for ring in pair:
                    self.assertLess(overlap(ref,ring),.86)
        inside = self.image('enclosed_far',opaque=True)
        outside = self.image('open_far',opaque=True)
        self.assertGreater(sum(abs(i-j) for a,b in zip(inside[::8],outside[::8])
                               for i,j in zip(a[::8],b[::8])),8*128*512)
        layer = self.image('open_parallax',overlay=True)
        alpha = b''.join(r[3::4] for r in layer)
        self.assertGreater(alpha.count(0),.65*1024**2)
        self.assertGreater(sum(alpha),255*.001*1024**2)


class Route(Scenery):
    kind = 'route'

    def test_tighter_and_darker(self):
        # Conservative rounded-down visible lumas from main tunnel art (d6957d4)
        # keep this test useful even before the other art branch lands.
        for i,rows in enumerate(self.rings('route')):
            ref = self.reference('ring_'+'ab'[i])
            self.assertLess(clearance(rows),clearance(ref) if ref else 340)
            self.assertLessEqual(light(rows),.90*(light(ref) if ref else self.baseline[i]))
        far = self.image('route_far',opaque=True)
        ref = self.reference('far')
        self.assertLess(light(far),light(ref) if ref else self.baseline[2])

    def test_hazards(self):
        self.assertLess(overlap(self.image('hazard_a',512),self.image('hazard_b',512)),.86)
