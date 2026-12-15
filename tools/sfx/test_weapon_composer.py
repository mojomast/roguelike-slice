"""Tests for the offline modular weapon audio composer (EVO-AUD-1)."""
import array
import json
import math
import os
import subprocess
import sys
import tempfile
import unittest
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
COMPOSER = os.path.join(ROOT, 'tools', 'sfx', 'weapon_composer.py')
RECIPE_FILE = os.path.join(ROOT, 'tools', 'sfx', 'weapon_recipes.json')

LAYERS = [
    'attack', 'body', 'element', 'accent',
    'charge_start', 'charge_sustain', 'charge_threshold',
    'release', 'impact', 'tail', 'reflect', 'overload',
]
WEAPONS = ['mirror_engine', 'solar_lance', 'graviton_well', 'chrono_fracture']
MODIFIERS = ['split', 'ricochet', 'pierce', 'chain', 'homing', 'returning', 'perfect_reflect']
RECIPES = WEAPONS + MODIFIERS
PEAK_LIMIT_DBFS = -1.0


def run_composer(out_dir, extra=None):
    cmd = [sys.executable, COMPOSER, '--out', out_dir]
    if extra:
        cmd.extend(extra)
    proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=300)
    if proc.returncode != 0:
        raise AssertionError('composer failed (%s): %s' % (proc.returncode, proc.stderr))


def read_wav(path):
    with wave.open(path, 'rb') as handle:
        channels = handle.getnchannels()
        width = handle.getsampwidth()
        rate = handle.getframerate()
        frames = handle.getnframes()
        raw = handle.readframes(frames)
    samples = array.array('h')
    samples.frombytes(raw)
    if sys.byteorder != 'little':
        samples.byteswap()
    return list(samples), channels, width, rate, frames


def peak_dbfs(samples):
    top = max(abs(v) for v in samples) if samples else 0
    if top == 0:
        return -120.0
    return 20.0 * math.log10(top / 32768.0)


def rms_dbfs(samples):
    if not samples:
        return -120.0
    energy = sum(float(v) * float(v) for v in samples) / len(samples)
    if energy <= 0.0:
        return -120.0
    return 10.0 * math.log10(energy / (32768.0 * 32768.0))


def fft_in_place(values):
    n = len(values)
    j = 0
    for i in range(1, n):
        bit = n >> 1
        while j & bit:
            j ^= bit
            bit >>= 1
        j ^= bit
        if i < j:
            values[i], values[j] = values[j], values[i]
    length = 2
    while length <= n:
        angle = -2.0 * math.pi / length
        w_step = complex(math.cos(angle), math.sin(angle))
        half = length // 2
        for start in range(0, n, length):
            w = 1.0 + 0.0j
            for i in range(start, start + half):
                u = values[i]
                v = values[i + half] * w
                values[i] = u + v
                values[i + half] = u - v
                w *= w_step
        length <<= 1


def band_profile(samples, sr=44100, fft_size=2048):
    if len(samples) > fft_size:
        start = (len(samples) - fft_size) // 2
        seg = [float(v) for v in samples[start:start + fft_size]]
    else:
        seg = [float(v) for v in samples] + [0.0] * (fft_size - len(samples))
    windowed = []
    denom = max(1, len(seg) - 1)
    for i, value in enumerate(seg):
        windowed.append(complex(value * (0.5 - 0.5 * math.cos(2.0 * math.pi * i / denom)), 0.0))
    fft_in_place(windowed)
    edges = [0.0, 150.0, 350.0, 800.0, 1800.0, 4000.0, 8000.0, sr / 2.0]
    bins = [0.0] * (len(edges) - 1)
    bin_hz = sr / fft_size
    for k in range(fft_size // 2):
        freq = k * bin_hz
        power = windowed[k].real * windowed[k].real + windowed[k].imag * windowed[k].imag
        for b in range(len(bins)):
            if edges[b] <= freq < edges[b + 1]:
                bins[b] += power
                break
    total = math.sqrt(sum(v * v for v in bins))
    if total <= 0.0:
        return [0.0] * len(bins)
    return [v / total for v in bins]


def cosine(a, b):
    return sum(x * y for x, y in zip(a, b))


class WeaponComposerTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.out = cls.tmp.name
        run_composer(cls.out)
        with open(os.path.join(cls.out, 'manifest.json'), 'r', encoding='utf-8') as handle:
            cls.manifest = json.load(handle)
        with open(RECIPE_FILE, 'r', encoding='utf-8') as handle:
            cls.data = json.load(handle)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_every_recipe_has_all_twelve_layers(self):
        default_variations = int(self.data['default_variations'])
        self.assertEqual(default_variations, 4)
        for recipe_id in RECIPES:
            self.assertIn(recipe_id, self.data['recipes'])
            recipe = self.data['recipes'][recipe_id]
            self.assertEqual(set(recipe['layers'].keys()), set(LAYERS), recipe_id)
            self.assertIn(recipe_id, self.manifest['recipes'])
            manifest_recipe = self.manifest['recipes'][recipe_id]
            self.assertEqual(set(manifest_recipe['layers'].keys()), set(LAYERS), recipe_id)
            for layer in LAYERS:
                layer_manifest = manifest_recipe['layers'][layer]
                entries = layer_manifest['variations']
                self.assertEqual(len(entries), default_variations)
                expected_loop = (layer == 'charge_sustain')
                self.assertEqual(bool(layer_manifest['loop']), expected_loop)
                for k, entry in enumerate(entries):
                    expected_name = '%s__%s__v%d.wav' % (recipe_id, layer, k)
                    self.assertEqual(entry['file'], expected_name)
                    self.assertTrue(os.path.isfile(os.path.join(self.out, expected_name)))
                    for key in ('peak_dbfs', 'rms', 'rms_dbfs', 'duration', 'loop'):
                        self.assertIn(key, entry)
                    self.assertEqual(bool(entry['loop']), expected_loop)
                    self.assertGreater(entry['duration'], 0.0)
                    self.assertLessEqual(entry['peak_dbfs'], PEAK_LIMIT_DBFS + 1e-3)

    def test_render_is_deterministic_and_unclipped(self):
        with tempfile.TemporaryDirectory() as second_out:
            run_composer(second_out)
            first_names = sorted(os.listdir(self.out))
            second_names = sorted(os.listdir(second_out))
            self.assertEqual(first_names, second_names)
            for name in first_names:
                with open(os.path.join(self.out, name), 'rb') as a, open(os.path.join(second_out, name), 'rb') as b:
                    self.assertEqual(a.read(), b.read(), name)

        with open(os.path.join(self.out, 'manifest.json'), 'r', encoding='utf-8') as handle:
            manifest = json.load(handle)
        for recipe_id in RECIPES:
            for layer in LAYERS:
                for entry in manifest['recipes'][recipe_id]['layers'][layer]['variations']:
                    path = os.path.join(self.out, entry['file'])
                    samples, channels, width, rate, frames = read_wav(path)
                    self.assertEqual(channels, 1)
                    self.assertEqual(width, 2)
                    self.assertEqual(rate, 44100)
                    self.assertGreater(frames, 0)
                    top = max(abs(v) for v in samples)
                    self.assertGreater(top, 0)
                    self.assertLessEqual(top, int(math.floor(10.0 ** (PEAK_LIMIT_DBFS / 20.0) * 32767.0)))
                    peak = peak_dbfs(samples)
                    self.assertLessEqual(peak, PEAK_LIMIT_DBFS + 1e-6, entry['file'])
                    self.assertAlmostEqual(round(peak, 4), entry['peak_dbfs'], places=2)
                    self.assertAlmostEqual(round(rms_dbfs(samples), 4), entry['rms_dbfs'], places=2)
                    self.assertAlmostEqual(frames / 44100.0, entry['duration'], places=5)
                    if not entry['loop']:
                        self.assertLessEqual(abs(samples[0]), 1, entry['file'])
                        self.assertLessEqual(abs(samples[-1]), 1, entry['file'])

    def test_variations_differ_but_share_identity(self):
        for recipe_id in RECIPES:
            for layer in LAYERS:
                entries = self.manifest['recipes'][recipe_id]['layers'][layer]['variations']
                reference, _, _, _, _ = read_wav(os.path.join(self.out, entries[0]['file']))
                ref_profile = band_profile(reference)
                ref_peak = peak_dbfs(reference)
                ref_rms = rms_dbfs(reference)
                for entry in entries[1:]:
                    other, _, _, _, _ = read_wav(os.path.join(self.out, entry['file']))
                    self.assertEqual(len(other), len(reference), entry['file'])
                    self.assertNotEqual(other, reference, entry['file'])
                    mean_diff = sum(abs(a - b) for a, b in zip(other, reference)) / len(reference)
                    self.assertGreater(mean_diff, 5.0, entry['file'])
                    self.assertAlmostEqual(peak_dbfs(other), ref_peak, delta=0.15)
                    self.assertAlmostEqual(rms_dbfs(other), ref_rms, delta=3.5)
                    similarity = cosine(ref_profile, band_profile(other))
                    self.assertGreater(similarity, 0.8, '%s similarity %.3f' % (entry['file'], similarity))

    def test_sustain_loop_is_seamless(self):
        for recipe_id in RECIPES:
            entries = self.manifest['recipes'][recipe_id]['layers']['charge_sustain']['variations']
            for entry in entries:
                self.assertTrue(bool(entry['loop']))
                samples, _, _, _, _ = read_wav(os.path.join(self.out, entry['file']))
                self.assertGreater(len(samples), 1000)
                boundary = abs(samples[0] - samples[-1])
                diffs = [abs(samples[i + 1] - samples[i]) for i in range(len(samples) - 1)]
                mean_diff = sum(diffs) / len(diffs)
                max_diff = max(diffs)
                self.assertLessEqual(boundary, max(80.0, 4.0 * mean_diff), entry['file'])
                self.assertLessEqual(boundary, max_diff * 1.25 + 40.0, entry['file'])
                window = min(len(samples) // 4, int(0.05 * 44100))
                head = samples[:window]
                tail_tail = samples[-window:]
                overall = rms_dbfs(samples)
                self.assertGreater(rms_dbfs(head), overall - 12.0, entry['file'])
                self.assertGreater(rms_dbfs(tail_tail), overall - 12.0, entry['file'])
                self.assertAlmostEqual(rms_dbfs(head), rms_dbfs(tail_tail), delta=6.0, msg=entry['file'])
                self.assertGreater(abs(samples[0]) + abs(samples[-1]), 0, entry['file'])

        for recipe_id in RECIPES:
            for layer in LAYERS:
                if layer == 'charge_sustain':
                    continue
                entry = self.manifest['recipes'][recipe_id]['layers'][layer]['variations'][0]
                self.assertFalse(bool(entry['loop']))


if __name__ == '__main__':
    unittest.main()
