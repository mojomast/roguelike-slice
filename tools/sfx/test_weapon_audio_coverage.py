"""Coverage/loudness/manifest contract tests for WI-AUDIO-PROD (audio_audit §7 Lease A)."""
import array
import glob
import json
import math
import os
import re
import sys
import tempfile
import unittest
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import weapon_composer as composer  # noqa: E402
import render_weapon_audio as renderer  # noqa: E402

RECIPE_FILE = os.path.join(ROOT, 'tools', 'sfx', 'weapon_recipes.json')
ASSET_DIR = os.path.join(ROOT, 'assets', 'audio', 'weapons')
SR = 44100
LAYERS = list(composer.LAYER_NAMES)
LEGACY_LAYERS = LAYERS[:12]

ARCHETYPES = [
    'mirror_engine', 'solar_lance', 'graviton_well', 'chrono_fracture',
    'blood_bloom', 'orbital_foundry', 'phase_guillotine', 'prismatic_choir',
    'singularity_driver', 'storm_harvester', 'thunder_cathedral', 'void_anchors',
]
OLD_ARCHETYPES = ('mirror_engine', 'solar_lance', 'graviton_well', 'chrono_fracture')
OLD_MODIFIERS = ('split', 'ricochet', 'pierce', 'chain', 'homing', 'returning', 'perfect_reflect')
ELEMENTS = ['bleed', 'burn', 'freeze', 'poison', 'shock', 'void']
REQUIRED_V2_LAYERS = ('attack', 'impact', 'accent', 'release', 'charge_threshold', 'reflect')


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


def spectral_centroid(samples, sr=SR, fft_size=2048):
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


def scan_archetype_defs():
    rows = {}
    for folder in ('data/archetypes', 'data/archetypes_pending'):
        for path in sorted(glob.glob(os.path.join(ROOT, folder, '*.tres'))):
            with open(path, encoding='utf-8') as handle:
                text = handle.read()
            rid = re.search(r'^id = &"([^"]+)"', text, re.M).group(1)
            recipe = re.search(r'^audio_recipe = &"([^"]+)"', text, re.M)
            evo_text = text.split('evolutions =', 1)[1] if 'evolutions =' in text else ''
            evolutions = re.findall(r'"id": &"([^"]+)"', evo_text)
            rows[rid] = {
                'audio_recipe': recipe.group(1) if recipe else '',
                'evolutions': evolutions,
            }
    return rows


def scan_modifier_accents():
    keys = set()
    for path in glob.glob(os.path.join(ROOT, 'data', 'modifier_families', '*.tres')):
        with open(path, encoding='utf-8') as handle:
            text = handle.read()
        keys.update(re.findall(r'"audio_accent": &"([^"]+)"', text))
    return keys


def scan_element_ids():
    ids = set()
    for path in glob.glob(os.path.join(ROOT, 'data', 'layers', 'elements', '*.tres')):
        with open(path, encoding='utf-8') as handle:
            text = handle.read()
        match = re.search(r'^id = &"([^"]+)"', text, re.M)
        if match:
            ids.add(match.group(1))
    return ids


def scan_combo_ids():
    ids = set()
    for path in glob.glob(os.path.join(ROOT, 'data', 'layers', 'combos', '*.tres')):
        with open(path, encoding='utf-8') as handle:
            text = handle.read()
        match = re.search(r'^id = &"([^"]+)"', text, re.M)
        if match:
            ids.add(match.group(1))
    return ids


def scan_overdrive_finales():
    path = os.path.join(ROOT, 'src', 'combat', 'pew_overdrive.gd')
    with open(path, encoding='utf-8') as handle:
        text = handle.read()
    block = text.split('ESSENCE_FINISHERS := {', 1)[1].split('}', 1)[0]
    return set(match[1] for match in re.findall(r'&"(\w+)": &"(\w+)"', block))


class WeaponAudioCoverageTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with open(RECIPE_FILE, 'r', encoding='utf-8') as handle:
            cls.cfg = json.load(handle)
        with open(os.path.join(ASSET_DIR, 'manifest.json'), 'r', encoding='utf-8') as handle:
            cls.manifest = json.load(handle)
        cls.files_by_name = {entry['file']: entry for entry in cls.manifest['files']}
        cls.archetype_defs = scan_archetype_defs()

    def _read_asset(self, filename):
        samples, channels, width, rate, frames = read_wav(os.path.join(ASSET_DIR, filename))
        self.assertEqual(channels, 1, filename)
        self.assertEqual(width, 2, filename)
        self.assertEqual(rate, 44100, filename)
        self.assertGreater(frames, 0, filename)
        return samples

    def test_all_twelve_archetype_recipes_have_twelve_plus_layers(self):
        self.assertEqual(len(LAYERS), 14)
        self.assertEqual(set(self.archetype_defs), set(ARCHETYPES))
        self.assertEqual(list(self.cfg['archetypes']), ARCHETYPES)
        self.assertEqual(list(self.cfg['layer_names']), LAYERS)
        for archetype_id, definition in sorted(self.archetype_defs.items()):
            self.assertEqual(definition['audio_recipe'], 'archetype_' + archetype_id)
            resolved = composer.resolve_recipe_id(self.cfg, definition['audio_recipe'])
            self.assertEqual(resolved, archetype_id)
            recipe = self.cfg['recipes'][archetype_id]
            self.assertEqual(str(recipe['kind']), 'weapon')
            self.assertEqual(set(recipe['layers'].keys()), set(LAYERS), archetype_id)
            self.assertTrue(set(LEGACY_LAYERS).issubset(recipe['layers'].keys()))
            self.assertTrue({'evolution', 'synergy'}.issubset(recipe['layers'].keys()))
            for layer in LAYERS:
                filename = '%s__%s__v1.wav' % (archetype_id, layer)
                self.assertIn(filename, self.files_by_name)
                self.assertTrue(os.path.isfile(os.path.join(ASSET_DIR, filename)))
            for layer in REQUIRED_V2_LAYERS:
                self.assertIn(layer, self.cfg['variation_contract']['archetype_v2_layers'])
                self.assertIn('%s__%s__v2.wav' % (archetype_id, layer), self.files_by_name)
            self.assertIn('%s__evolution__v2.wav' % archetype_id, self.files_by_name)
            self.assertIn('%s__synergy__v2.wav' % archetype_id, self.files_by_name)
            self.assertNotIn('%s__charge_sustain__v2.wav' % archetype_id, self.files_by_name)
            self.assertTrue(bool(self.files_by_name['%s__charge_sustain__v1.wav' % archetype_id]['loop']))

        # Distinct family design, not a single patch pitch-shifted twelve ways.
        voices = set()
        centroids = {}
        for archetype_id in ARCHETYPES:
            recipe = self.cfg['recipes'][archetype_id]
            archetype_voices = set(str(layer.get('voice', 'osc')) for layer in recipe['layers'].values())
            archetype_envs = set(str(layer.get('env', 'exp')) for layer in recipe['layers'].values())
            voices.update(archetype_voices)
            self.assertGreaterEqual(len(archetype_voices), 3, archetype_id)
            self.assertGreaterEqual(len(archetype_envs), 2, archetype_id)
            samples = self._read_asset('%s__attack__v1.wav' % archetype_id)
            centroids[archetype_id] = spectral_centroid(samples)
        self.assertGreaterEqual(len(voices), 6)
        self.assertGreater(max(centroids.values()) / min(centroids.values()), 5.0)

    def test_all_modifier_accent_keys_resolve_to_authored_accent(self):
        keys = scan_modifier_accents()
        self.assertEqual(len(keys), 32)
        self.assertEqual(set(self.cfg['accent_recipes'].keys()), keys)
        for key, target in sorted(self.cfg['accent_recipes'].items()):
            recipe_id = target['recipe']
            layer = target.get('layer', 'accent')
            self.assertIn(recipe_id, self.cfg['recipes'], key)
            recipe = self.cfg['recipes'][recipe_id]
            kind = str(recipe['kind'])
            self.assertIn(kind, ('modifier', 'element'), key)
            self.assertEqual(layer, 'accent', key)
            self.assertIn(layer, recipe['layers'], key)
            for variation in (1, 2):
                filename = '%s__%s__v%d.wav' % (recipe_id, layer, variation)
                self.assertIn(filename, self.files_by_name, key)
                self.assertTrue(os.path.isfile(os.path.join(ASSET_DIR, filename)), key)
                self.assertEqual(self.files_by_name[filename]['kind'], kind, filename)

        elements = scan_element_ids()
        self.assertEqual(elements, set(ELEMENTS))
        self.assertEqual(set(self.cfg['element_recipes'].keys()), elements)
        for element_id, target in sorted(self.cfg['element_recipes'].items()):
            recipe_id = target['recipe']
            layer = target.get('layer', 'element')
            self.assertIn(recipe_id, self.cfg['recipes'], element_id)
            self.assertEqual(str(self.cfg['recipes'][recipe_id]['kind']), 'element', element_id)
            self.assertIn(layer, self.cfg['recipes'][recipe_id]['layers'], element_id)
            for cue_layer in ('element', 'accent'):
                for variation in (1, 2):
                    filename = '%s__%s__v%d.wav' % (recipe_id, cue_layer, variation)
                    self.assertIn(filename, self.files_by_name, filename)
                    self.assertEqual(self.files_by_name[filename]['kind'], 'element', filename)

        for recipe_id in OLD_ARCHETYPES:
            for layer in LEGACY_LAYERS:
                self.assertIn('%s__%s__v1.wav' % (recipe_id, layer), self.files_by_name)
        for recipe_id in OLD_MODIFIERS:
            for variation in (1, 2):
                self.assertIn('%s__accent__v%d.wav' % (recipe_id, variation), self.files_by_name)

    def test_evolution_and_synergy_layers_render_deterministically(self):
        evolution_ids = set()
        for archetype_id, definition in self.archetype_defs.items():
            self.assertEqual(len(definition['evolutions']), 2, archetype_id)
            for evolution_id in definition['evolutions']:
                evolution_ids.add(evolution_id)
                cue = self.cfg['evolution_cues'][evolution_id]
                self.assertEqual(cue['recipe'], archetype_id)
                self.assertEqual(cue['layer'], 'evolution')
                self.assertIn(int(cue['variation']), (1, 2))
                filename = '%s__evolution__v%d.wav' % (archetype_id, int(cue['variation']))
                self.assertIn(filename, self.files_by_name, evolution_id)
        self.assertEqual(len(evolution_ids), 24)
        self.assertEqual(set(self.cfg['evolution_cues'].keys()), evolution_ids)

        combos = scan_combo_ids()
        self.assertEqual(len(combos), 14)
        self.assertEqual(set(self.cfg['synergy_cues'].keys()), combos)
        for combo_id, cue in self.cfg['synergy_cues'].items():
            self.assertIn(cue['recipe'], ARCHETYPES)
            self.assertEqual(cue['layer'], 'synergy')
            self.assertIn(int(cue['variation']), (1, 2))
            filename = '%s__synergy__v%d.wav' % (cue['recipe'], int(cue['variation']))
            self.assertIn(filename, self.files_by_name, combo_id)

        loud_cfg = self.cfg['loudness']
        for archetype_id in ARCHETYPES:
            recipe = self.cfg['recipes'][archetype_id]
            seed = int(recipe['seed'])
            for layer in ('evolution', 'synergy'):
                params = composer.merge_layer(recipe, layer, self.cfg['defaults'])
                for variation in (1, 2):
                    pcm_a, stats_a = composer.render_layer(layer, params, seed, variation - 1, self.cfg)
                    pcm_b, stats_b = composer.render_layer(layer, params, seed, variation - 1, self.cfg)
                    self.assertEqual(list(pcm_a), list(pcm_b), '%s %s v%d' % (archetype_id, layer, variation))
                    self.assertEqual(stats_a, stats_b)
                    self.assertGreater(len(pcm_a), 1000)
                    self.assertLessEqual(stats_a['peak_dbfs'], float(loud_cfg['peak_dbfs']) + 1e-3)
                    filename = '%s__%s__v%d.wav' % (archetype_id, layer, variation)
                    committed = self._read_asset(filename)
                    self.assertEqual(list(pcm_a), committed, filename)
                    self.assertTrue(bool(stats_a['loop']) == False)

    def test_layer_loudness_targets_and_reference_mix_headroom(self):
        loud = self.cfg['loudness']
        self.assertEqual(loud['metric'], 'loudest_30ms_rms_dbfs')
        self.assertEqual(set(loud['targets'].keys()), set(LAYERS))
        tolerance = float(loud['tolerance_db'])
        peak_limit = float(loud['peak_dbfs'])
        window_s = float(loud.get('window_s', 0.03))
        for entry in self.manifest['files']:
            layer = entry['layer']
            self.assertAlmostEqual(float(entry['target_loudness_dbfs']),
                                   float(loud['targets'][layer]), places=3, msg=entry['file'])
            self.assertLessEqual(abs(float(entry['loudness_error_db'])), tolerance + 1e-3, entry['file'])
            self.assertLessEqual(float(entry['peak_dbfs']), peak_limit + 1e-3, entry['file'])
            samples = self._read_asset(entry['file'])
            loudness = loudness_dbfs(samples, window_s)
            self.assertAlmostEqual(loudness, float(entry['loudness_dbfs']), delta=0.01, msg=entry['file'])
            self.assertLessEqual(abs(loudness - float(loud['targets'][layer])), tolerance + 1e-3, entry['file'])
            self.assertAlmostEqual(rms_dbfs(samples), float(entry['rms_dbfs']), delta=0.01, msg=entry['file'])

        sustain_tol = float(loud['sustain_balance_tolerance_db'])
        for archetype_id in ARCHETYPES:
            attack = self.files_by_name['%s__attack__v1.wav' % archetype_id]['loudness_dbfs']
            body = self.files_by_name['%s__body__v1.wav' % archetype_id]['loudness_dbfs']
            sustain = self.files_by_name['%s__charge_sustain__v1.wav' % archetype_id]['loudness_dbfs']
            self.assertLessEqual(abs(sustain - attack), sustain_tol, archetype_id)
            self.assertLessEqual(abs(sustain - body), sustain_tol, archetype_id)

        def load_samples(filename):
            return [v / 32768.0 for v in self._read_asset(filename)]

        def render_reference(layer_specs, duration):
            total = int(round(duration * SR))
            mix = [0.0] * total
            for filename, start_s, gain in layer_specs:
                samples = load_samples(filename)
                start = int(round(start_s * SR))
                count = min(len(samples), total - start)
                if count <= 0:
                    continue
                for i in range(count):
                    mix[start + i] += samples[i] * gain
            return mix

        single_specs = [
            ('mirror_engine__attack__v1.wav', 0.0, 0.80),
            ('mirror_engine__body__v1.wav', 0.01, 0.85),
            ('mirror_engine__element__v1.wav', 0.02, 0.65),
            ('mirror_engine__accent__v1.wav', 0.015, 0.60),
            ('mirror_engine__impact__v1.wav', 0.06, 0.70),
            ('mirror_engine__tail__v1.wav', 0.08, 0.60),
        ]
        single_raw = render_reference(single_specs, 0.8)
        single_out, single_stats = composer.master_bus(single_raw, peak_limit, float(loud['limiter_release_ms']))
        ceiling = 10.0 ** (peak_limit / 20.0)
        self.assertLessEqual(max(abs(v) for v in single_out), ceiling + 1e-9)
        self.assertEqual(sum(1 for v in single_out if abs(v) > 1.0), 0)
        self.assertGreater(composer.loudness_rms(single_out), 1e-4)

        dense_specs = []
        layers = [
            ('attack', 0.0, 0.80), ('body', 0.01, 0.85), ('element', 0.02, 0.65),
            ('accent', 0.015, 0.60), ('impact', 0.06, 0.70), ('tail', 0.08, 0.60),
        ]
        for shot in range(40):
            t0 = shot * 0.025
            for layer, offset, gain in layers:
                dense_specs.append(('%s__%s__v1.wav' % (ARCHETYPES[shot % len(ARCHETYPES)], layer),
                                    t0 + offset, gain))
        dense_raw = render_reference(dense_specs, 1.5)
        raw_peak = max(abs(v) for v in dense_raw)
        self.assertGreater(raw_peak, ceiling, 'dense reference mix should need bus headroom limiting')
        dense_out, dense_stats = composer.master_bus(dense_raw, peak_limit, float(loud['limiter_release_ms']))
        self.assertLessEqual(max(abs(v) for v in dense_out), ceiling + 1e-9)
        self.assertEqual(sum(1 for v in dense_out if abs(v) > 1.0), 0)
        self.assertLess(dense_stats['max_reduction_db'], 0.0)
        self.assertGreater(dense_stats['limited_samples'], 0)
        self.assertGreater(composer.loudness_rms(dense_out), 1e-3)

    def test_variation_file_labels_match_runtime_contract(self):
        contract = self.cfg['variation_contract']
        self.assertEqual(int(contract['label_start']), 1)
        self.assertEqual(int(self.cfg['default_variations']), 2)
        pattern = re.compile(r'^(.+)__([a-z_]+)__v([1-9][0-9]*)\.wav$')
        for name in sorted(os.listdir(ASSET_DIR)):
            if not name.endswith('.wav'):
                continue
            match = pattern.match(name)
            self.assertIsNotNone(match, name)
            self.assertNotIn('__v0.wav', name)
            variation = int(match.group(3))
            self.assertIn(variation, (1, 2), name)
            entry = self.files_by_name[name]
            self.assertEqual(int(entry['variation']), variation, name)
            self.assertEqual(entry['recipe'], match.group(1), name)
            self.assertEqual(entry['layer'], match.group(2), name)

        for archetype_id in ARCHETYPES:
            for layer in REQUIRED_V2_LAYERS:
                self.assertIn('%s__%s__v1.wav' % (archetype_id, layer), self.files_by_name)
                self.assertIn('%s__%s__v2.wav' % (archetype_id, layer), self.files_by_name)
            self.assertIn('%s__charge_sustain__v1.wav' % archetype_id, self.files_by_name)
            self.assertNotIn('%s__charge_sustain__v2.wav' % archetype_id, self.files_by_name)
        for recipe_id in OLD_MODIFIERS:
            self.assertIn('%s__accent__v1.wav' % recipe_id, self.files_by_name)
            self.assertIn('%s__accent__v2.wav' % recipe_id, self.files_by_name)

        with tempfile.TemporaryDirectory() as tmp:
            manifest = composer.compose(tmp, recipe_filter='mirror_engine', variations=2)
            self.assertEqual(manifest['variation_labels'], 'v1-based')
            names = sorted(os.listdir(tmp))
            self.assertIn('mirror_engine__attack__v1.wav', names)
            self.assertIn('mirror_engine__attack__v2.wav', names)
            self.assertNotIn('mirror_engine__attack__v0.wav', names)
            for layer in LAYERS:
                entries = manifest['recipes']['mirror_engine']['layers'][layer]['variations']
                self.assertEqual([int(e['variation']) for e in entries], [1, 2])
                self.assertEqual(entries[0]['file'], 'mirror_engine__%s__v1.wav' % layer)
            with open(os.path.join(tmp, 'mirror_engine__attack__v1.wav'), 'rb') as a, \
                    open(os.path.join(ASSET_DIR, 'mirror_engine__attack__v1.wav'), 'rb') as b:
                self.assertEqual(a.read(), b.read(), 'v1 label must map to composer variation index 0')

    def test_render_manifest_has_no_orphan_or_missing_assets(self):
        actual = set()
        for name in os.listdir(ASSET_DIR):
            if name.endswith('.import'):
                continue
            path = os.path.join(ASSET_DIR, name)
            if os.path.isfile(path):
                actual.add(name)
        listed = set(self.files_by_name.keys())
        self.assertEqual(actual, listed | {'manifest.json', 'README.md'})
        self.assertEqual(len(listed), len(self.manifest['files']), 'manifest lists duplicate files')
        for name in listed:
            self.assertTrue(name.endswith('.wav'), name)
            self.assertTrue(os.path.isfile(os.path.join(ASSET_DIR, name)), name)
            entry = self.files_by_name[name]
            recipe = self.cfg['recipes'][entry['recipe']]
            self.assertIn(entry['layer'], recipe['layers'], name)
            self.assertEqual(int(entry['seed']), int(recipe['seed']), name)
            self.assertEqual(entry['kind'], str(recipe.get('kind', 'weapon')), name)
            self.assertEqual(bool(entry['loop']), entry['layer'] == composer.LOOP_LAYER, name)
            self.assertGreater(float(entry['duration']), 0.0, name)

        self.assertEqual(self.manifest['aliases'], self.cfg['aliases'])
        self.assertEqual(self.manifest['element_recipes'], self.cfg['element_recipes'])
        self.assertEqual(self.manifest['accent_recipes'], self.cfg['accent_recipes'])
        self.assertEqual(self.manifest['overdrive_finales'], self.cfg['overdrive_finales'])
        self.assertEqual(self.manifest['evolution_cues'], self.cfg['evolution_cues'])
        self.assertEqual(self.manifest['synergy_cues'], self.cfg['synergy_cues'])
        self.assertEqual(self.manifest['archetypes'], ARCHETYPES)

        actual_finales = scan_overdrive_finales()
        self.assertEqual(len(actual_finales), 7)
        self.assertEqual(set(self.cfg['overdrive_finales'].keys()), actual_finales)
        for finale in actual_finales:
            cue = self.cfg['overdrive_finales'][finale]
            self.assertIn(cue['recipe'], ARCHETYPES)
            self.assertEqual(cue['layer'], 'release')
            self.assertIn(int(cue['variation']), (1, 2))
            filename = '%s__release__v%d.wav' % (cue['recipe'], int(cue['variation']))
            self.assertIn(filename, self.files_by_name, finale)

        with open(os.path.join(ASSET_DIR, 'README.md'), 'r', encoding='utf-8') as handle:
            readme = handle.read()
        self.assertIn('python3 tools/sfx/render_weapon_audio.py', readme)
        self.assertIn('%d WAV files' % len(self.manifest['files']), readme)
        self.assertIn('archetype_<id>', readme)
        self.assertIn('Import policy', readme)
        self.assertIn('loudness', readme.lower())


if __name__ == '__main__':
    unittest.main()
