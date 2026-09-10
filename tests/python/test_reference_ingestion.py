import hashlib
import sys
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import ingest_reference  # noqa: E402


class ReferenceIngestionTests(unittest.TestCase):
    def _registry(self, root: Path) -> Path:
        path = root / "REFERENCE_SOURCES.md"
        path.write_text(
            "# Sources\n\n| ID | Title | Use |\n|---|---|---|\n"
            "| NASA-IMG | NASA Image Library | photographs |\n",
            encoding="utf-8",
        )
        return path

    def test_ingest_copies_exact_bytes_and_records_checksums(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            downloaded = root / "downloaded.jpg"
            payload = b"synthetic image bytes\x00\x01\x02"
            downloaded.write_bytes(payload)
            library = root / "reference"
            registry = self._registry(root)

            result = ingest_reference.ingest_reference(
                downloaded,
                source_id="NASA-IMG",
                asset_id="S65-29642",
                source_url="https://images-assets.nasa.gov/example/S65-29642.jpg",
                licence="NASA public domain",
                retrieved_utc="2026-09-10T14:30:00Z",
                notes="Synthetic unit-test payload; not real NASA image bytes.",
                reference_root=library,
                sources_doc=registry,
            )

            self.assertEqual(result.destination, library / "NASA-IMG" / "S65-29642.jpg")
            self.assertEqual(result.destination.read_bytes(), payload)
            self.assertEqual(result.sha256, hashlib.sha256(payload).hexdigest())
            self.assertEqual(result.sha512, hashlib.sha512(payload).hexdigest())
            self.assertEqual(result.byte_count, len(payload))

            manifest = result.manifest.read_text(encoding="utf-8")
            self.assertIn("Format: gemini-capsule-reference-source-v1", manifest)
            self.assertIn("Source ID: NASA-IMG", manifest)
            self.assertIn("[asset S65-29642]", manifest)
            self.assertIn("Source URL: https://images-assets.nasa.gov/example/S65-29642.jpg", manifest)
            self.assertIn("Retrieved UTC: 2026-09-10T14:30:00Z", manifest)
            self.assertIn("Licence: NASA public domain", manifest)
            self.assertIn(f"SHA-256: {hashlib.sha256(payload).hexdigest()}", manifest)
            self.assertIn(f"SHA-512: {hashlib.sha512(payload).hexdigest()}", manifest)

    def test_second_asset_appends_without_mutating_first_record(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            registry = self._registry(root)
            library = root / "reference"
            first = root / "first.png"
            second = root / "second.png"
            first.write_bytes(b"first")
            second.write_bytes(b"second")

            ingest_reference.ingest_reference(
                first,
                source_id="NASA-IMG",
                asset_id="S65-29642",
                source_url="https://images-assets.nasa.gov/one.png",
                licence="NASA public domain",
                reference_root=library,
                sources_doc=registry,
            )
            ingest_reference.ingest_reference(
                second,
                source_id="NASA-IMG",
                asset_id="S65-29650",
                source_url="https://images-assets.nasa.gov/two.png",
                licence="NASA public domain",
                reference_root=library,
                sources_doc=registry,
            )

            manifest = (library / "NASA-IMG" / "SOURCE.txt").read_text(encoding="utf-8")
            self.assertEqual(manifest.count("[asset S65-29642]"), 1)
            self.assertEqual(manifest.count("[asset S65-29650]"), 1)
            self.assertLess(manifest.index("[asset S65-29642]"), manifest.index("[asset S65-29650]"))

    def test_duplicate_asset_is_refused_instead_of_overwritten(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            registry = self._registry(root)
            library = root / "reference"
            first = root / "first.jpg"
            replacement = root / "replacement.jpg"
            first.write_bytes(b"reviewed")
            replacement.write_bytes(b"changed upstream bytes")

            ingest_reference.ingest_reference(
                first,
                source_id="NASA-IMG",
                asset_id="S65-29642",
                source_url="https://images-assets.nasa.gov/one.jpg",
                licence="NASA public domain",
                reference_root=library,
                sources_doc=registry,
            )
            with self.assertRaises(ingest_reference.IngestError):
                ingest_reference.ingest_reference(
                    replacement,
                    source_id="NASA-IMG",
                    asset_id="S65-29642",
                    source_url="https://images-assets.nasa.gov/one.jpg",
                    licence="NASA public domain",
                    reference_root=library,
                    sources_doc=registry,
                )
            self.assertEqual((library / "NASA-IMG" / "S65-29642.jpg").read_bytes(), b"reviewed")

    def test_source_and_asset_ids_cannot_escape_reference_root(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            downloaded = root / "image.jpg"
            downloaded.write_bytes(b"x")
            registry = self._registry(root)
            for source_id, asset_id in [
                ("../NASA-IMG", "S65-29642"),
                ("NASA-IMG", "../S65-29642"),
                ("NASA/IMG", "S65-29642"),
            ]:
                with self.subTest(source_id=source_id, asset_id=asset_id):
                    with self.assertRaises(ingest_reference.IngestError):
                        ingest_reference.ingest_reference(
                            downloaded,
                            source_id=source_id,
                            asset_id=asset_id,
                            source_url="https://images-assets.nasa.gov/example.jpg",
                            licence="NASA public domain",
                            reference_root=root / "reference",
                            sources_doc=registry,
                        )

    def test_unlisted_source_id_is_refused(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            downloaded = root / "image.jpg"
            downloaded.write_bytes(b"x")
            with self.assertRaises(ingest_reference.IngestError):
                ingest_reference.ingest_reference(
                    downloaded,
                    source_id="UNKNOWN",
                    asset_id="example",
                    source_url="https://example.com/image.jpg",
                    licence="public domain",
                    reference_root=root / "reference",
                    sources_doc=self._registry(root),
                )

    def test_materialized_reference_directories_have_source_txt(self) -> None:
        missing = ingest_reference.directories_missing_source_txt(ROOT / "reference")
        relative = [str(path.relative_to(ROOT)) for path in missing]
        self.assertEqual(
            relative,
            [],
            "materialized reference directories need local SOURCE.txt provenance; "
            "reference/incoming is the only staging exemption",
        )

    def test_source_txt_coverage_rule_exempts_only_incoming_staging(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            reference = Path(temp) / "reference"
            (reference / "NASA-IMG").mkdir(parents=True)
            (reference / "NASA-IMG" / "photo.jpg").write_bytes(b"x")
            (reference / "incoming" / "sc4").mkdir(parents=True)
            (reference / "incoming" / "sc4" / "locator.txt").write_text("lead", encoding="utf-8")

            self.assertEqual(
                ingest_reference.directories_missing_source_txt(reference),
                [reference / "NASA-IMG"],
            )
            (reference / "NASA-IMG" / "SOURCE.txt").write_text("Source ID: NASA-IMG\n", encoding="utf-8")
            self.assertEqual(ingest_reference.directories_missing_source_txt(reference), [])


if __name__ == "__main__":
    unittest.main()
