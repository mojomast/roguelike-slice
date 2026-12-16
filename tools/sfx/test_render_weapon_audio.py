"""Tests for the committed Program E / WI-AUDIO-PROD weapon audio render."""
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
SCRIPT = os.path.join(ROOT, 'tools', 'sfx', 'render_weapon_audio.py')
RECIPE_FILE = os.path.join(ROOT, 'tools', 'sfx', 'weapon_recipes.json')
ASSET_DIR = os.path.join(ROOT, 'assets', 'audio', 'weapons')
SIZE_BUDGET_BYTES = 12 * 1024 * 1024
SR = 44100

LAYERS = [
    'attack', 'body', 'element', 'accent',
    'charge_start', 'charge_sustain', 'charge_threshold',
    'release', 'impact', 'tail', 'reflect', 'overload',
    'evolution', 'synergy',
]


def run_renderer(out_dir):
    cmd = [sys.executable, SCRIPT, '--out', out_dir]
    proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=300)
    if proc.returncode != 0:
        raise AssertionError('renderer failed (%s): %s' % (proc.returncode, proc.stderr))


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


def expected_file_names(data):
    names = []
    contract = data['variation_contract']
    v2_layers = set(contract['archetype_v2_layers'])
    for recipe_id in data['archetypes']:
        for layer in LAYERS:
            names.append('%s__%s__v1.wav' % (recipe_id, layer))
            if layer in v2_layers:
                names.append('%s__%s__v2.wav' % (recipe_id, layer))
    for recipe_id in sorted(data['recipes']):
        recipe = data['recipes'][recipe_id]
        kind = str(recipe.get('kind', 'weapon'))
        if kind == 'modifier':
            for variation in contract['modifier_variations']:
                names.append('%s__accent__v%d.wav' % (recipe_id, variation))
        elif kind == 'element':
            for layer in contract['element_layers']:
                for variation in contract['element_variations']:
                    names.append('%s__%s__v%d.wav' % (recipe_id, layer, variation))
    return names


class RenderWeaponAudioTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.rendered = cls.tmp.name
        run_renderer(cls.rendered)
        with open(RECIPE_FILE, 'r', encoding='utf-8') as handle:
            cls.data = json.load(handle)
        with open(os.path.join(ASSET_DIR, 'manifest.json'), 'r', encoding='utf-8') as handle:
            cls.manifest = json.load(handle)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_rendered_set_matches_manifest_and_recipes(self):
        expected = expected_file_names(self.data)
        self.assertEqual(len(expected), 374)
        self.assertEqual(len(set(expected)), 374)

        actual_wavs = sorted(name for name in os.listdir(ASSET_DIR) if name.endswith('.wav'))
        self.assertEqual(actual_wavs, sorted(expected))

        self.assertTrue(os.path.isfile(os.path.join(ASSET_DIR, 'README.md')))
        with open(os.path.join(ASSET_DIR, 'README.md'), 'r', encoding='utf-8') as handle:
            readme = handle.read()
        self.assertIn('python3 tools/sfx/render_weapon_audio.py', readme)
        self.assertIn('374 WAV files', readme)

        self.assertEqual(self.manifest['sample_rate'], 44100)
        self.assertEqual(self.manifest['bit_depth'], 16)
        self.assertEqual(self.manifest['channels'], 1)
        self.assertEqual(list(self.manifest['layer_names']), LAYERS)
        self.assertEqual(self.manifest['loop_layer'], 'charge_sustain')
        self.assertEqual(self.manifest['variation_labels'], 'v1-based')
        self.assertEqual(self.manifest['aliases']['archetype_mirror_engine'], 'mirror_engine')
        self.assertEqual(len(self.manifest['aliases']), 12)

        entries = self.manifest['files']
        self.assertEqual(len(entries), len(expected))
        listed_names = [entry['file'] for entry in entries]
        self.assertEqual(sorted(listed_names), sorted(expected))
        self.assertEqual(len(set(listed_names)), len(expected))

        loud = self.data['loudness']
        peak_limit = float(loud['peak_dbfs'])
        self.assertAlmostEqual(float(self.manifest['peak_dbfs_limit']), peak_limit, places=4)
        max_int = int(math.floor(10.0 ** (peak_limit / 20.0) * 32767.0))
        v2_layers = set(self.data['variation_contract']['archetype_v2_layers'])

        recipes = self.data['recipes']
        for recipe_id in self.data['archetypes']:
            self.assertIn(recipe_id, recipes)
            expected_seed = int(recipes[recipe_id]['seed'])
            self.assertEqual(int(self.manifest['composer_seeds'][recipe_id]), expected_seed)
        for recipe_id in recipes:
            if recipes[recipe_id].get('kind') in ('modifier', 'element'):
                self.assertIn(recipe_id, self.manifest['composer_seeds'])

        for entry in entries:
            path = os.path.join(ASSET_DIR, entry['file'])
            stem = entry['file'][:-len('.wav')]
            recipe_id, layer, version = stem.split('__')
            variation = int(version[1:])
            self.assertGreaterEqual(variation, 1, entry['file'])
            self.assertEqual(entry['recipe'], recipe_id, entry['file'])
            self.assertEqual(entry['layer'], layer, entry['file'])
            self.assertEqual(int(entry['variation']), variation, entry['file'])
            self.assertIn(recipe_id, recipes, entry['file'])
            recipe = recipes[recipe_id]
            self.assertIn(layer, recipe['layers'], entry['file'])
            self.assertEqual(int(entry['seed']), int(recipe['seed']), entry['file'])
            self.assertEqual(bool(entry['loop']), layer == 'charge_sustain', entry['file'])
            self.assertEqual(entry['kind'], str(recipe.get('kind', 'weapon')), entry['file'])
            if recipe_id in self.data['archetypes']:
                if layer in v2_layers:
                    self.assertIn(variation, (1, 2), entry['file'])
                else:
                    self.assertEqual(variation, 1, entry['file'])
            elif recipe.get('kind') == 'modifier':
                self.assertEqual(layer, 'accent', entry['file'])
                self.assertIn(variation, (1, 2), entry['file'])
            else:
                self.assertIn(layer, ('element', 'accent'), entry['file'])
                self.assertIn(variation, (1, 2), entry['file'])

            self.assertAlmostEqual(float(entry['target_loudness_dbfs']),
                                   float(loud['targets'][layer]), places=3, msg=entry['file'])
            self.assertLessEqual(abs(float(entry['loudness_error_db'])),
                                 float(loud['tolerance_db']) + 1e-3, entry['file'])
            samples, channels, width, rate, frames = read_wav(path)
            self.assertEqual(channels, 1, entry['file'])
            self.assertEqual(width, 2, entry['file'])
            self.assertEqual(rate, 44100, entry['file'])
            self.assertGreater(frames, 0, entry['file'])
            self.assertAlmostEqual(frames / 44100.0, float(entry['duration']), places=5, msg=entry['file'])
            peak = peak_dbfs(samples)
            self.assertAlmostEqual(round(peak, 4), float(entry['peak_dbfs']), places=2, msg=entry['file'])
            self.assertAlmostEqual(round(rms_dbfs(samples), 4), float(entry['rms_dbfs']), places=2, msg=entry['file'])
            loudness = loudness_dbfs(samples, float(loud.get('window_s', 0.03)))
            self.assertAlmostEqual(round(loudness, 3), float(entry['loudness_dbfs']), delta=0.01, msg=entry['file'])
            self.assertLessEqual(top_or_zero(samples), max_int, entry['file'])
            self.assertLessEqual(peak, peak_limit + 1e-3, entry['file'])
            if not entry['loop']:
                self.assertLessEqual(abs(samples[0]), 1, entry['file'])
                self.assertLessEqual(abs(samples[-1]), 1, entry['file'])

    def test_render_is_byte_identical_and_unclipped(self):
        with tempfile.TemporaryDirectory() as second_out:
            run_renderer(second_out)
            first_names = sorted(os.listdir(self.rendered))
            second_names = sorted(os.listdir(second_out))
            # Godot writes <file>.import sidecars next to imported WAVs; they are not renderer output.
            committed_names = sorted(n for n in os.listdir(ASSET_DIR) if not n.endswith('.import'))
            self.assertEqual(first_names, second_names)
            self.assertEqual(first_names, committed_names)
            self.assertIn('manifest.json', first_names)
            self.assertIn('README.md', first_names)
            for name in first_names:
                with open(os.path.join(self.rendered, name), 'rb') as a, \
                        open(os.path.join(second_out, name), 'rb') as b, \
                        open(os.path.join(ASSET_DIR, name), 'rb') as c:
                    data_a = a.read()
                    self.assertEqual(data_a, b.read(), name)
                    self.assertEqual(data_a, c.read(), name)

        peak_limit = float(self.data['loudness']['peak_dbfs'])
        max_int = int(math.floor(10.0 ** (peak_limit / 20.0) * 32767.0))
        for entry in self.manifest['files']:
            samples, channels, width, rate, frames = read_wav(os.path.join(self.rendered, entry['file']))
            self.assertEqual(channels, 1, entry['file'])
            self.assertEqual(width, 2, entry['file'])
            self.assertEqual(rate, 44100, entry['file'])
            self.assertGreater(frames, 0, entry['file'])
            top = max(abs(v) for v in samples)
            self.assertGreater(top, 0, entry['file'])
            self.assertLessEqual(top, max_int, entry['file'])
            peak = peak_dbfs(samples)
            self.assertLessEqual(peak, peak_limit + 1e-6, entry['file'])
            self.assertAlmostEqual(round(peak, 4), float(entry['peak_dbfs']), places=2, msg=entry['file'])

    def test_sustain_loops_are_seamless_and_size_budget_holds(self):
        total_size = 0
        wav_size = 0
        for name in os.listdir(ASSET_DIR):
            path = os.path.join(ASSET_DIR, name)
            if os.path.isfile(path):
                size = os.path.getsize(path)
                total_size += size
                if name.endswith('.wav'):
                    wav_size += size
        self.assertLess(total_size, SIZE_BUDGET_BYTES)
        self.assertLess(wav_size, SIZE_BUDGET_BYTES)

        loop_entries = [entry for entry in self.manifest['files'] if entry['loop']]
        self.assertEqual(len(loop_entries), len(self.data['archetypes']))
        for entry in self.manifest['files']:
            expected_loop = entry['layer'] == 'charge_sustain'
            self.assertEqual(bool(entry['loop']), expected_loop, entry['file'])

        for entry in loop_entries:
            self.assertEqual(entry['layer'], 'charge_sustain', entry['file'])
            self.assertEqual(entry['variation'], 1, entry['file'])
            samples, _, _, _, _ = read_wav(os.path.join(ASSET_DIR, entry['file']))
            self.assertGreater(len(samples), 1000, entry['file'])
            boundary = abs(samples[0] - samples[-1])
            diffs = [abs(samples[i + 1] - samples[i]) for i in range(len(samples) - 1)]
            mean_diff = sum(diffs) / len(diffs)
            max_diff = max(diffs)
            self.assertLessEqual(boundary, max(80.0, 4.0 * mean_diff), entry['file'])
            self.assertLessEqual(boundary, max_diff * 1.25 + 40.0, entry['file'])
            window = min(len(samples) // 4, int(0.05 * 44100))
            head = samples[:window]
            tail = samples[-window:]
            overall = rms_dbfs(samples)
            self.assertGreater(rms_dbfs(head), overall - 12.0, entry['file'])
            self.assertGreater(rms_dbfs(tail), overall - 12.0, entry['file'])
            self.assertAlmostEqual(rms_dbfs(head), rms_dbfs(tail), delta=6.0, msg=entry['file'])
            self.assertGreater(abs(samples[0]) + abs(samples[-1]), 0, entry['file'])


def top_or_zero(samples):
    return max(abs(v) for v in samples) if samples else 0


if __name__ == '__main__':
    unittest.main()
