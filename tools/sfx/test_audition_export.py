"""Tests for the offline audition exporter (EVO-AUD-4)."""
import json
import os
import subprocess
import sys
import tempfile
import unittest
import wave

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
EXPORT = os.path.join(ROOT, 'tools', 'sfx', 'audition_export.py')


def run_export(out_path, wav_dir):
    cmd = [
        sys.executable, EXPORT,
        '--weapon', 'solar_lance',
        '--modifiers', 'split,chain,ricochet',
        '--charge', '4',
        '--scenario', 'dense_combat',
        '--seed', '99',
        '--out', out_path,
        '--wav-dir', wav_dir,
    ]
    proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          text=True, timeout=600)
    if proc.returncode != 0:
        raise AssertionError('audition_export failed (%s): %s' % (proc.returncode, proc.stderr))
    lines = [line.strip() for line in proc.stdout.splitlines() if line.strip()]
    return json.loads(lines[-1])


class TestAuditionExport(unittest.TestCase):
    def test_export_is_deterministic_and_reports_clipping(self):
        with tempfile.TemporaryDirectory(prefix='audition_test_') as tmp:
            wav_dir = os.path.join(tmp, 'missing_wavs')
            os.makedirs(wav_dir)
            out_a = os.path.join(tmp, 'a.wav')
            out_b = os.path.join(tmp, 'b.wav')
            report_a = run_export(out_a, wav_dir)
            report_b = run_export(out_b, wav_dir)

            self.assertEqual(set(report_a.keys()),
                             {'peak_dbfs', 'clipped_samples', 'max_voices'})
            self.assertEqual(report_a, report_b, 'report is deterministic for the same arguments')
            with open(out_a, 'rb') as handle_a, open(out_b, 'rb') as handle_b:
                self.assertEqual(handle_a.read(), handle_b.read(),
                                 'mixed WAV bytes are identical across runs')

            with wave.open(out_a, 'rb') as handle:
                self.assertEqual(handle.getnchannels(), 1)
                self.assertEqual(handle.getsampwidth(), 2)
                self.assertEqual(handle.getframerate(), 44100)
                self.assertEqual(handle.getnframes(), 2 * 44100)

            self.assertGreater(report_a['clipped_samples'], 0,
                               'dense combat overload reports clipped samples')
            self.assertLessEqual(report_a['peak_dbfs'], 0.0,
                                 'reported peak never exceeds full scale')
            self.assertGreater(report_a['peak_dbfs'], -20.0,
                               'dense combat is loud enough to be measurable')
            self.assertGreater(report_a['max_voices'], 1,
                               'dense combat stacks voices')
            self.assertLessEqual(report_a['max_voices'], 24,
                                 'reported max voices respects the VoiceBudget cap')


if __name__ == '__main__':
    unittest.main()
