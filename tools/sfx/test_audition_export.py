"""Offline reference audition exporter tests (WI-AUDIO-AUDITION).

These tests exercise the Python reference only. GDScript AuditionPlan/runtime
parity remains a separate runtime integration responsibility.
"""
import array
import glob
import json
import math
import os
import re
import subprocess
import sys
import tempfile
import unittest
import wave
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import audition_export as ae  # noqa: E402

EXPORT = os.path.join(ROOT, 'tools', 'sfx', 'audition_export.py')
RECIPE_FILE = os.path.join(ROOT, 'tools', 'sfx', 'weapon_recipes.json')
ASSET_DIR = os.path.join(ROOT, 'assets', 'audio', 'weapons')
ARCHETYPES = [
    'mirror_engine', 'solar_lance', 'graviton_well', 'chrono_fracture',
    'blood_bloom', 'orbital_foundry', 'phase_guillotine', 'prismatic_choir',
    'singularity_driver', 'storm_harvester', 'thunder_cathedral', 'void_anchors',
]
ELEMENTS = ['bleed', 'burn', 'freeze', 'poison', 'shock', 'void']


def run_export(out_path, wav_dir, weapon='archetype_solar_lance',
               modifiers='split,chain,ricochet', charge=4, scenario='dense_combat',
               seed=7):
    cmd = [
        sys.executable, EXPORT,
        '--weapon', weapon,
        '--modifiers', modifiers,
        '--charge', str(charge),
        '--scenario', scenario,
        '--seed', str(seed),
        '--out', out_path,
        '--wav-dir', wav_dir,
    ]
    return subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          text=True, timeout=300)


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


def scan_accent_keys():
    keys = set()
    for path in glob.glob(os.path.join(ROOT, 'data', 'modifier_families', '*.tres')):
        with open(path, 'r', encoding='utf-8') as handle:
            text = handle.read()
        keys.update(re.findall(r'"audio_accent": &"([^"]+)"', text))
    return keys


def max_concurrent_from_voices(voices):
    points = []
    for voice in voices:
        points.append((voice['start_s'], 1))
        points.append((voice['end_s'], -1))
    points.sort(key=lambda item: (item[0], item[1]))
    current = 0
    maximum = 0
    for _time, delta in points:
        current += delta
        if current > maximum:
            maximum = current
    return maximum


class TestAuditionExport(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.cfg = ae.load_reference_config(ASSET_DIR)
        with open(os.path.join(ASSET_DIR, 'manifest.json'), 'r', encoding='utf-8') as handle:
            cls.manifest = json.load(handle)
        cls.committed = set(entry['file'] for entry in cls.manifest['files'])

    def test_authored_variation_and_alias_mapping(self):
        mods = [
            'split', 'chain', 'homing', 'returning', 'perfect_reflect',
            'ricochet', 'pierce', 'reflect', 'burn', 'freeze', 'poison',
            'void', 'bleed', 'shock', 'graze', 'combo',
        ]
        for archetype_id in ARCHETYPES:
            bare = ae.build_events(archetype_id, mods, 3, 'single', 7, self.cfg)
            aliased = ae.build_events('archetype_' + archetype_id, mods, 3,
                                      'single', 7, self.cfg)
            self.assertEqual(bare, aliased, archetype_id)
            for event in bare:
                recipe = self.cfg['recipes'][event['recipe']]
                self.assertEqual(event['recipe'],
                                 ae.canonical_recipe_id(self.cfg, event['recipe']))
                labels = ae.authored_variations(self.cfg, event['recipe'], event['layer'])
                self.assertIn(event['variation'], labels, event)
                self.assertIn(event['variation'], (1, 2), event)
                filename = '%s__%s__v%d.wav' % (
                    event['recipe'], event['layer'], event['variation'])
                self.assertIn(filename, self.committed, event)
                if recipe['kind'] in ('modifier', 'element'):
                    self.assertEqual(event['layer'], 'accent', event)
                    self.assertNotIn(event['layer'], ('impact', 'reflect'))
        for layers in ae.MODIFIER_LAYERS.values():
            self.assertEqual(layers, ['accent'])

        keys = scan_accent_keys()
        self.assertEqual(len(keys), 32)
        for key in sorted(keys):
            events = ae.build_events('mirror_engine', [key], 0, 'single', 7, self.cfg)
            accents = [event for event in events if event['layer'] == 'accent']
            self.assertEqual(len(accents), 1, key)
            event = accents[0]
            recipe = self.cfg['recipes'][event['recipe']]
            self.assertIn(recipe['kind'], ('modifier', 'element'), key)
            self.assertIn('accent', recipe['layers'], key)
            self.assertIn(event['variation'], (1, 2), key)
            self.assertIn('%s__accent__v%d.wav' % (event['recipe'], event['variation']),
                          self.committed, key)
        for element_id in ELEMENTS:
            events = ae.build_events('mirror_engine', [element_id], 0, 'single', 7, self.cfg)
            accents = [event for event in events if event['layer'] == 'accent']
            self.assertEqual(len(accents), 1, element_id)
            expected = self.cfg['element_recipes'][element_id]['recipe']
            self.assertEqual(accents[0]['recipe'], expected, element_id)
        for legacy_id in ('ricochet', 'pierce', 'perfect_reflect'):
            events = ae.build_events('mirror_engine', [legacy_id], 0, 'single', 7, self.cfg)
            accents = [event for event in events if event['layer'] == 'accent']
            self.assertEqual(len(accents), 1, legacy_id)
            self.assertEqual(accents[0]['recipe'], legacy_id)
            self.assertEqual(accents[0]['layer'], 'accent')

        for seed in range(4):
            for shot in range(12):
                value = ae.variation_for(seed, 'mirror_engine', 'attack', shot, (1, 2))
                self.assertIn(value, (1, 2))
                self.assertEqual(
                    ae.variation_for(seed, 'mirror_engine', 'body', shot, (1,)), 1)
        with self.assertRaises(ValueError):
            ae.variation_for(7, 'mirror_engine', 'attack', 0, ())
        with self.assertRaises(ValueError):
            ae.variation_for(True, 'mirror_engine', 'attack', 0, (1, 2))

    def test_missing_layer_regenerates_identical_bytes_for_1_based_variation(self):
        with tempfile.TemporaryDirectory() as tmp:
            empty_dir = os.path.join(tmp, 'empty_wavs')
            os.makedirs(empty_dir)
            cache = ae._LayerCache(empty_dir)
            try:
                triples = [
                    ('mirror_engine', 'attack', 1),
                    ('mirror_engine', 'attack', 2),
                    ('blood_bloom', 'attack', 2),
                    ('archetype_mirror_engine', 'charge_sustain', 1),
                    ('chain', 'accent', 2),
                    ('element_burn', 'accent', 1),
                ]
                for raw_recipe, layer, variation in triples:
                    recipe = ae.canonical_recipe_id(self.cfg, raw_recipe)
                    filename = '%s__%s__v%d.wav' % (recipe, layer, variation)
                    committed_path = os.path.join(ASSET_DIR, filename)
                    generated = cache.samples(raw_recipe, layer, variation)
                    committed = ae._read_wav(committed_path)
                    self.assertEqual(list(generated), list(committed), filename)
                    rendered_path = cache._rendered.get(filename)
                    self.assertIsNotNone(rendered_path, filename)
                    with open(rendered_path, 'rb') as a, open(committed_path, 'rb') as b:
                        self.assertEqual(a.read(), b.read(), filename)
                    self.assertAlmostEqual(
                        cache.duration_s(raw_recipe, layer, variation),
                        len(committed) / float(ae.SR), places=6)
                with self.assertRaises(ValueError):
                    cache.samples('mirror_engine', 'attack', 0)
                with self.assertRaises(ValueError):
                    cache.samples('mirror_engine', 'attack', 3)
                with self.assertRaises(ValueError):
                    cache.samples('mirror_engine', 'body', 2)
                with self.assertRaises(ValueError):
                    cache.samples('chain', 'impact', 1)
                with self.assertRaises(ValueError):
                    cache.samples('element_burn', 'body', 1)
                with self.assertRaises(ValueError):
                    cache.samples('archetype_unknown', 'attack', 1)
            finally:
                cache.close()

            out_missing = os.path.join(tmp, 'missing.wav')
            out_committed = os.path.join(tmp, 'committed.wav')
            report_missing = ae.render_plan(
                'mirror_engine', ['split', 'burn'], 2, 'single', 7,
                out_missing, empty_dir)
            report_committed = ae.render_plan(
                'mirror_engine', ['split', 'burn'], 2, 'single', 7,
                out_committed, ASSET_DIR)
            self.assertEqual(report_missing, report_committed)
            with open(out_missing, 'rb') as a, open(out_committed, 'rb') as b:
                self.assertEqual(a.read(), b.read())

    def test_denied_and_coalesced_events_are_silent(self):
        with tempfile.TemporaryDirectory() as tmp:
            out_path = os.path.join(tmp, 'dense.wav')
            original = ae._LayerCache.samples
            calls = []

            def spy(cache, recipe_id, layer, variation):
                calls.append((ae.canonical_recipe_id(cache.cfg, recipe_id),
                              layer, int(variation)))
                return original(cache, recipe_id, layer, variation)

            with mock.patch.object(ae._LayerCache, 'samples', new=spy):
                report = ae.render_plan(
                    'solar_lance', ['split', 'chain', 'ricochet'], 4,
                    'dense_combat', 7, out_path, ASSET_DIR)
            self.assertGreater(report['coalesced'], 0)
            self.assertGreater(report['denied'], 0)
            allowed = set((v['recipe'], v['layer'], int(v['variation']))
                          for v in report['voices'])
            self.assertEqual(set(calls), allowed,
                             'only audible/admitted voice layers may be loaded/mixed')
            self.assertEqual(report['played'] + report['coalesced'] + report['denied'],
                             report['events_total'])
            self.assertEqual(report['mixed_voices'] + report['canceled_before_start'],
                             report['played'])
            self.assertEqual(report['mixed_voices'], len(report['voices']))
            voice_ids = set(v['voice_id'] for v in report['voices'])
            for event in report['events']:
                if event['coalesced'] or event['denied']:
                    self.assertFalse(event['admitted'], event)
                    self.assertEqual(event['voice_id'], -1, event)
                    self.assertIsNone(event['actual_start_s'], event)
                    self.assertIsNone(event['actual_end_s'], event)
                    self.assertEqual(event['mixed_duration_s'], 0.0, event)
                    self.assertNotIn(event['voice_id'], voice_ids)
                elif event['admitted']:
                    self.assertGreater(event['voice_id'], 0, event)
            admitted_canceled = [e for e in report['events']
                                 if e['admitted'] and e['canceled_before_start']]
            self.assertEqual(len(admitted_canceled), report['canceled_before_start'])
            for event in admitted_canceled:
                self.assertIsNone(event['actual_start_s'], event)
                self.assertEqual(event['mixed_duration_s'], 0.0, event)

    def test_stolen_voice_retires_with_bounded_fade(self):
        with tempfile.TemporaryDirectory() as tmp:
            out_path = os.path.join(tmp, 'dense.wav')
            report = ae.render_plan(
                'phase_guillotine', ['split', 'chain', 'burn'], 4,
                'dense_combat', 11, out_path, ASSET_DIR)
        self.assertGreater(report['stolen'], 0)
        stolen_voices = [v for v in report['voices'] if v['stolen_at_s'] is not None]
        self.assertEqual(len(stolen_voices), report['stolen'])
        self.assertLessEqual(ae.STEAL_FADE_S, 0.03)
        truncated = False
        for voice in report['voices']:
            if voice['stolen_at_s'] is None:
                self.assertAlmostEqual(voice['mixed_duration_s'],
                                       voice['full_duration_s'], places=6)
            else:
                self.assertLessEqual(voice['end_s'] - voice['stolen_at_s'],
                                     ae.STEAL_FADE_S + 1e-9)
                self.assertAlmostEqual(voice['fade_end_s'], voice['end_s'], places=6)
                self.assertAlmostEqual(voice['mixed_duration_s'],
                                       voice['end_s'] - voice['start_s'], places=6)
                if voice['full_duration_s'] > voice['mixed_duration_s'] + 0.005:
                    truncated = True
        self.assertTrue(truncated, 'a long voice should be truncated by steal retirement')

        class FakeCache:
            def samples(self, recipe, layer, variation):
                return array.array('h', [32767] * int(0.05 * ae.SR))

        total_frames = int(round(0.05 * ae.SR))
        stolen_voice = {
            'voice_id': 1, 'recipe': 'mirror_engine', 'layer': 'attack',
            'variation': 1, 'gain': 1.0, 'start_s': 0.0, 'end_s': 0.015,
            'full_duration_s': 0.2, 'stolen_at_s': 0.0, 'fade_end_s': 0.015,
        }
        mix = ae._mix_voice_segments([stolen_voice], total_frames, FakeCache())
        fade_frames = int(round(0.015 * ae.SR))
        self.assertGreater(mix[0], 0.5)
        self.assertGreater(mix[0], mix[fade_frames // 2])
        self.assertGreater(mix[fade_frames // 2], mix[fade_frames - 1])
        self.assertTrue(all(value == 0.0 for value in mix[fade_frames:]))
        full_voice = {
            'voice_id': 2, 'recipe': 'mirror_engine', 'layer': 'attack',
            'variation': 1, 'gain': 1.0, 'start_s': 0.0, 'end_s': 0.03,
            'full_duration_s': 0.03, 'stolen_at_s': None, 'fade_end_s': None,
        }
        full_mix = ae._mix_voice_segments([full_voice], total_frames, FakeCache())
        end_frame = int(round(0.03 * ae.SR))
        self.assertGreater(full_mix[end_frame - 1], 0.5)
        self.assertTrue(all(value == 0.0 for value in full_mix[end_frame:]))

    def test_all_twelve_dense_mixes_have_zero_final_clipping_and_bounded_actual_voices(self):
        loud = self.cfg['loudness']
        peak_limit = float(loud['peak_dbfs'])
        max_int = int(math.floor(10.0 ** (peak_limit / 20.0) * 32767.0))
        observed_max = []
        raw_overloads = []
        with tempfile.TemporaryDirectory() as tmp:
            for index, archetype_id in enumerate(ARCHETYPES):
                out_path = os.path.join(tmp, archetype_id + '.wav')
                weapon = ('archetype_' + archetype_id) if index % 2 == 0 else archetype_id
                report = ae.render_plan(
                    weapon, ['split', 'chain', 'ricochet', 'burn'], 4,
                    'dense_combat', 7, out_path, ASSET_DIR)
                self.assertEqual(report['clipped_samples'], 0, archetype_id)
                self.assertLessEqual(report['peak_dbfs'], peak_limit + 1e-3, archetype_id)
                self.assertEqual(report['raw_overload'],
                                 report['raw_clipped_samples'] > 0, archetype_id)
                self.assertGreaterEqual(report['raw_peak_dbfs'],
                                        report['peak_dbfs'] - 1e-3, archetype_id)
                raw_overloads.append(report['raw_clipped_samples'])
                self.assertGreaterEqual(report['max_voices'], 1, archetype_id)
                self.assertLessEqual(report['max_voices'], ae.BUDGET_MAX_VOICES, archetype_id)
                self.assertLessEqual(report['budget_max_voices'],
                                     ae.BUDGET_MAX_VOICES, archetype_id)
                recomputed = max_concurrent_from_voices(report['voices'])
                self.assertEqual(recomputed, report['max_voices'], archetype_id)
                self.assertEqual(report['played'] + report['coalesced'] + report['denied'],
                                 report['events_total'], archetype_id)
                self.assertEqual(report['mixed_voices'] + report['canceled_before_start'],
                                 report['played'], archetype_id)
                by_slot = {}
                for voice in report['voices']:
                    self.assertGreaterEqual(voice['slot'], 0)
                    self.assertLess(voice['slot'], ae.BUDGET_MAX_VOICES)
                    by_slot.setdefault(voice['slot'], []).append(voice)
                for segments in by_slot.values():
                    segments.sort(key=lambda v: v['start_s'])
                    for i in range(len(segments) - 1):
                        self.assertLessEqual(segments[i]['end_s'], segments[i + 1]['start_s'])
                samples, channels, width, rate, frames = read_wav(out_path)
                self.assertEqual((channels, width, rate), (1, 2, ae.SR))
                self.assertEqual(frames, int(round(report['duration'] * ae.SR)))
                peak_int = max(abs(v) for v in samples)
                self.assertLessEqual(peak_int, max_int, archetype_id)
                peak = 20.0 * math.log10(peak_int / 32768.0) if peak_int else -120.0
                self.assertAlmostEqual(round(peak, 4), report['peak_dbfs'],
                                       delta=0.01, msg=archetype_id)
                self.assertLessEqual(peak, peak_limit + 1e-3, archetype_id)
                observed_max.append(report['max_voices'])
        self.assertLessEqual(max(observed_max), ae.BUDGET_MAX_VOICES)
        self.assertGreater(max(observed_max), 1)
        self.assertGreater(max(raw_overloads), 0,
                           'raw pre-limiter overload should be reported separately')

    def test_export_is_deterministic_pcm_and_report(self):
        with tempfile.TemporaryDirectory() as tmp:
            out_a = os.path.join(tmp, 'a.wav')
            out_b = os.path.join(tmp, 'b.wav')
            report_a = ae.render_plan(
                'archetype_solar_lance', ['split', 'chain', 'ricochet'], 4,
                'dense_combat', 7, out_a, ASSET_DIR)
            report_b = ae.render_plan(
                'archetype_solar_lance', ['split', 'chain', 'ricochet'], 4,
                'dense_combat', 7, out_b, ASSET_DIR)
            self.assertEqual(report_a, report_b)
            with open(out_a, 'rb') as a, open(out_b, 'rb') as b:
                self.assertEqual(a.read(), b.read())
            self.assertFalse(report_a['runtime_mixer_proof'])
            self.assertEqual(report_a['listening_status'], 'pending')
            for key in ('peak_dbfs', 'clipped_samples', 'max_voices',
                        'raw_peak_dbfs', 'raw_clipped_samples', 'raw_overload',
                        'limiter_reduction_db', 'played', 'coalesced', 'denied',
                        'budget_max_voices', 'mixed_voices', 'events_total'):
                self.assertIn(key, report_a)

            out_cli = os.path.join(tmp, 'cli.wav')
            out_direct = os.path.join(tmp, 'direct.wav')
            proc = run_export(
                out_cli, ASSET_DIR, weapon='archetype_mirror_engine',
                modifiers='split,burn', charge=2, scenario='rapid_fire', seed=7)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            lines = [line.strip() for line in proc.stdout.splitlines() if line.strip()]
            cli_report = json.loads(lines[-1])
            direct_report = ae.render_plan(
                'archetype_mirror_engine', ['split', 'burn'], 2, 'rapid_fire',
                7, out_direct, ASSET_DIR)
            self.assertEqual(cli_report, direct_report)
            with open(out_cli, 'rb') as a, open(out_direct, 'rb') as b:
                self.assertEqual(a.read(), b.read())

    def test_invalid_recipe_and_input_are_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            out_path = os.path.join(tmp, 'invalid.wav')
            invalid_plans = [
                ('no_such_recipe', [], 0, 'single', 7),
                ('archetype_no_such_recipe', [], 0, 'single', 7),
                ('element_burn', [], 0, 'single', 7),
                ('mirror_engine', ['no_such_modifier'], 0, 'single', 7),
                ('mirror_engine', [], -1, 'single', 7),
                ('mirror_engine', [], 5, 'single', 7),
                ('mirror_engine', [], 1.5, 'single', 7),
                ('mirror_engine', [], True, 'single', 7),
                ('mirror_engine', [], 0, 'no_such_scenario', 7),
                ('mirror_engine', [], 0, 'single', True),
            ]
            for args in invalid_plans:
                with self.assertRaises(ValueError):
                    ae.plan_report(*args, wav_dir=ASSET_DIR)
                with self.assertRaises(ValueError):
                    ae.render_plan(*args, out_path, ASSET_DIR)
            self.assertFalse(os.path.exists(out_path))

            bad_weapon = run_export(out_path, ASSET_DIR, weapon='no_such_recipe')
            self.assertNotEqual(bad_weapon.returncode, 0)
            self.assertIn('Unknown', bad_weapon.stderr)
            self.assertFalse(os.path.exists(out_path))
            bad_modifier = run_export(out_path, ASSET_DIR, modifiers='split,no_such_modifier')
            self.assertNotEqual(bad_modifier.returncode, 0)
            self.assertIn('Unknown', bad_modifier.stderr)
            self.assertFalse(os.path.exists(out_path))

            cache = ae._LayerCache(ASSET_DIR)
            try:
                with self.assertRaises(ValueError):
                    cache.samples('mirror_engine', 'attack', 4)
                with self.assertRaises(ValueError):
                    cache.samples('mirror_engine', 'not_a_layer', 1)
            finally:
                cache.close()


if __name__ == '__main__':
    unittest.main()
