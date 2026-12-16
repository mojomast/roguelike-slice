"""Tests for the offline modular weapon audio composer (WI-AUDIO-PROD)."""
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

LEGACY_LAYERS = [
    'attack', 'body', 'element', 'accent',
    'charge_start', 'charge_sustain', 'charge_threshold',
    'release', 'impact', 'tail', 'reflect', 'overload',
]
LAYERS = LEGACY_LAYERS + ['evolution', 'synergy']
ARCHETYPES = [
    'mirror_engine', 'solar_lance', 'graviton_well', 'chrono_fracture',
    'blood_bloom', 'orbital_foundry', 'phase_guillotine', 'prismatic_choir',
    'singularity_driver', 'storm_harvester', 'thunder_cathedral', 'void_anchors',
]
PEAK_LIMIT_DBFS = -1.0
SR = 44100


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


def loudness_dbfs(samples, window_s=0.03):
    n = len(samples)
    if n <= 0:
        return -120.0
    window = max(1, min(n, int(round(window_s * SR))))
    energy = sum(float(samples[i]) * float(samples[i]) for i in range(window))
    best = energy
    for i in range(window, n):
        value = float(samples[i])
        old = float(samples[i - window])
        energy += value * value - old * old
        if energy > best:
            best = energy
    rms = math.sqrt(max(0.0, best) / window) / 32768.0
    return 20.0 * math.log10(rms) if rms > 0.0 else -120.0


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
        energy = sum(float(samples[i]) * float(samples[i]) for i in range(fft_size))
        best = energy
        start = 0
        for i in range(fft_size, len(samples)):
            value = float(samples[i])
            old = float(samples[i - fft_size])
            energy += value * value - old * old
            if energy > best:
                best = energy
                start = i - fft_size + 1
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


def spectral_centroid(samples, sr=44100, fft_size=2048):
    n = min(len(samples), fft_size)
    seg = [float(samples[i]) * (0.5 - 0.5 * math.cos(2.0 * math.pi * i / max(1, n - 1)))
           for i in range(n)] + [0.0] * (fft_size - n)
    values = [complex(v, 0.0) for v in seg]
    fft_in_place(values)
    num = 0.0
    den = 0.0
    for k in range(1, fft_size // 2):
        power = values[k].real * values[k].real + values[k].imag * values[k].imag
        num += (k * sr / fft_size) * power
        den += power
    return num / den if den > 0.0 else 0.0


class WeaponComposerTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.out = cls.tmp.name
        cls.selection = ','.join(ARCHETYPES)
        run_composer(cls.out, ['--recipe', cls.selection])
        with open(os.path.join(cls.out, 'manifest.json'), 'r', encoding='utf-8') as handle:
            cls.manifest = json.load(handle)
        with open(RECIPE_FILE, 'r', encoding='utf-8') as handle:
            cls.data = json.load(handle)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_every_recipe_has_all_twelve_layers(self):
        self.assertEqual(int(self.data['default_variations']), 2)
        self.assertEqual(list(self.data['layer_names']), LAYERS)
        self.assertEqual(list(self.data['archetypes']), ARCHETYPES)
        for recipe_id in ARCHETYPES:
            self.assertIn(recipe_id, self.data['recipes'])
            recipe = self.data['recipes'][recipe_id]
            self.assertEqual(set(recipe['layers'].keys()), set(LAYERS), recipe_id)
            self.assertIn(recipe_id, self.manifest['recipes'])
            manifest_recipe = self.manifest['recipes'][recipe_id]
            self.assertEqual(set(manifest_recipe['layers'].keys()), set(LAYERS), recipe_id)
            for layer in LAYERS:
                layer_manifest = manifest_recipe['layers'][layer]
                entries = layer_manifest['variations']
                self.assertEqual(len(entries), 2)
                expected_loop = (layer == 'charge_sustain')
                self.assertEqual(bool(layer_manifest['loop']), expected_loop)
                for k, entry in enumerate(entries):
                    expected_name = '%s__%s__v%d.wav' % (recipe_id, layer, k + 1)
                    self.assertEqual(entry['file'], expected_name)
                    self.assertEqual(int(entry['variation']), k + 1)
                    self.assertTrue(os.path.isfile(os.path.join(self.out, expected_name)))
                    for key in ('peak_dbfs', 'rms', 'rms_dbfs', 'loudness_dbfs',
                                'target_loudness_dbfs', 'loudness_error_db',
                                'duration', 'loop'):
                        self.assertIn(key, entry)
                    self.assertEqual(bool(entry['loop']), expected_loop)
                    self.assertGreater(entry['duration'], 0.0)
                    self.assertLessEqual(entry['peak_dbfs'], PEAK_LIMIT_DBFS + 1e-3)
                    targets = self.data['loudness']['targets']
                    self.assertAlmostEqual(entry['target_loudness_dbfs'], targets[layer], places=3)
                    self.assertLessEqual(abs(entry['loudness_error_db']),
                                         float(self.data['loudness']['tolerance_db']), entry['file'])

    def test_render_is_deterministic_and_unclipped(self):
        with tempfile.TemporaryDirectory() as second_out:
            run_composer(second_out, ['--recipe', self.selection])
            first_names = sorted(os.listdir(self.out))
            second_names = sorted(os.listdir(second_out))
            self.assertEqual(first_names, second_names)
            for name in first_names:
                with open(os.path.join(self.out, name), 'rb') as a, open(os.path.join(second_out, name), 'rb') as b:
                    self.assertEqual(a.read(), b.read(), name)

        with open(os.path.join(self.out, 'manifest.json'), 'r', encoding='utf-8') as handle:
            manifest = json.load(handle)
        loud_cfg = self.data['loudness']
        for recipe_id in ARCHETYPES:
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
                    loud = loudness_dbfs(samples, float(loud_cfg.get('window_s', 0.03)))
                    self.assertAlmostEqual(round(loud, 3), entry['loudness_dbfs'], delta=0.01, msg=entry['file'])
                    self.assertLessEqual(abs(loud - entry['target_loudness_dbfs']),
                                         float(loud_cfg['tolerance_db']) + 1e-3, entry['file'])
                    self.assertAlmostEqual(frames / 44100.0, entry['duration'], places=5)
                    if not entry['loop']:
                        self.assertLessEqual(abs(samples[0]), 1, entry['file'])
                        self.assertLessEqual(abs(samples[-1]), 1, entry['file'])

    def test_variations_differ_but_share_identity(self):
        var_cfg = self.data['variation']
        self.assertLessEqual(abs(float(var_cfg['detune_cents'])), 10.0)
        self.assertLessEqual(float(var_cfg['attack_jitter']), 0.15)
        self.assertLessEqual(float(var_cfg['decay_jitter']), 0.1)
        self.assertLessEqual(float(var_cfg['gain_jitter_db']), 1.0)
        for recipe_id in ARCHETYPES:
            for layer in LAYERS:
                entries = self.manifest['recipes'][recipe_id]['layers'][layer]['variations']
                reference, _, _, _, _ = read_wav(os.path.join(self.out, entries[0]['file']))
                ref_profile = band_profile(reference)
                ref_loud = loudness_dbfs(reference)
                ref_peak = peak_dbfs(reference)
                ref_centroid = spectral_centroid(reference)
                for entry in entries[1:]:
                    other, _, _, _, _ = read_wav(os.path.join(self.out, entry['file']))
                    self.assertEqual(len(other), len(reference), entry['file'])
                    self.assertNotEqual(other, reference, entry['file'])
                    mean_diff = sum(abs(a - b) for a, b in zip(other, reference)) / len(reference)
                    self.assertGreater(mean_diff, 5.0, entry['file'])
                    self.assertAlmostEqual(loudness_dbfs(other), ref_loud, delta=0.35, msg=entry['file'])
                    self.assertAlmostEqual(peak_dbfs(other), ref_peak, delta=4.0, msg=entry['file'])
                    similarity = cosine(ref_profile, band_profile(other))
                    self.assertGreater(similarity, 0.8, '%s similarity %.3f' % (entry['file'], similarity))
                    centroid = spectral_centroid(other)
                    ratio = max(centroid, ref_centroid) / max(1e-9, min(centroid, ref_centroid))
                    self.assertLess(ratio, 3.0, '%s centroid ratio %.2f' % (entry['file'], ratio))

    def test_sustain_loop_is_seamless(self):
        for recipe_id in ARCHETYPES:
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

        for recipe_id in ARCHETYPES:
            for layer in LAYERS:
                if layer == 'charge_sustain':
                    continue
                entry = self.manifest['recipes'][recipe_id]['layers'][layer]['variations'][0]
                self.assertFalse(bool(entry['loop']))


if __name__ == '__main__':
    unittest.main()
