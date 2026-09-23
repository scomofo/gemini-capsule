"""Delivered media must match provenance and work in a plain Git checkout."""
import hashlib
import json
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]


class RuntimeMediaTests(unittest.TestCase):
    def test_world_assets_match_source_and_runtime_hashes(self):
        data = json.loads((ROOT / 'assets/data/presentation/world_assets.json').read_text())
        for row in data['assets']:
            with self.subTest(path=row['path']):
                paths = [('path', 'sha256'), ('source_path', 'source_sha256')]
                if row.get('source_distribution') == 'download_on_rebuild':
                    # This one source master is deliberately external. Runtime
                    # media and the smaller source images must still be bundled.
                    self.assertEqual(row['source_path'], 'reference/BLUEMARBLE/BMNG-JUNE-2004.jpg')
                    self.assertEqual(row['source_bytes'], 22548491)
                    manifest = (ROOT / 'reference/BLUEMARBLE/SOURCE.txt').read_text()
                    for field, value in [('Source URL', row['source_url']),
                                         ('SHA-256', row['source_sha256']),
                                         ('Bytes', row['source_bytes'])]:
                        self.assertIn(f'{field}: {value}\n', manifest)
                    if not (ROOT / row['source_path']).exists():
                        paths = [('path', 'sha256')]
                for path_key, hash_key in paths:
                    payload = (ROOT / row[path_key]).read_bytes()
                    self.assertTrue(payload.startswith(b'\xff\xd8'), row[path_key])
                    self.assertEqual(hashlib.sha256(payload).hexdigest(), row[hash_key])
                if row['transform'].startswith('Exact copy'):
                    self.assertEqual(row['sha256'], row['source_sha256'])

    def test_archived_speech_is_an_ogg_payload_matching_its_derivation(self):
        provenance = json.loads((ROOT / 'art/audio/provenance/GT4_CRO_28.json').read_text())
        self.assertEqual(provenance['derivation']['duration_s'], 237.0)
        for path in sorted((ROOT / 'art/audio/provenance').glob('GT4_CRO_*.json')):
            with self.subTest(cue=path.stem):
                provenance = json.loads(path.read_text())
                payload = (ROOT / provenance['output']['asset_path'].removeprefix('res://')).read_bytes()
                self.assertTrue(payload.startswith(b'OggS'))
                self.assertEqual(hashlib.sha256(payload).hexdigest(), provenance['output']['sha256'])
                self.assertFalse(provenance['derivation']['time_stretch'])

    def test_delivered_media_do_not_require_lfs(self):
        if not (ROOT / '.git').exists():
            self.skipTest('ZIP checkout has no Git attribute resolver')
        paths = [str(p.relative_to(ROOT)) for p in sorted((ROOT / 'assets/audio/comms/gemini_4').glob('GT4_*'))
                 if p.suffix in ('.ogg', '.mp3')]
        paths += [str(p.relative_to(ROOT)) for p in (ROOT / 'assets/textures/world').glob('*.jpg')]
        paths += [str(p.relative_to(ROOT)) for folder in ['BLUEMARBLE', 'STARS']
                  for p in (ROOT / 'reference' / folder).glob('*.jpg')]
        lines = subprocess.check_output(['git', 'check-attr', 'filter', '--', *paths],
                                        cwd=ROOT, text=True).splitlines()
        self.assertEqual(len(lines), len(paths))
        for line in lines:
            self.assertTrue(line.endswith(': filter: unset'), line)


if __name__ == '__main__':
    unittest.main()
