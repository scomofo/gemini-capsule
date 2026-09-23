"""Rights-tier policy for the reference library (reference/README.md).

A source directory is treated as restricted unless every licence it records
is plainly unrestricted. The check fails closed: an unfamiliar licence string
counts as restricted and must be registered in reference/RESTRICTED.md, so a
new ingest cannot quietly widen what the project may distribute.
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REFERENCE = ROOT / "reference"
REGISTER = REFERENCE / "RESTRICTED.md"
README = REFERENCE / "README.md"

# A licence line is unrestricted only if it says so in these terms.
UNRESTRICTED = ("public domain", "cc0", "original work")


def _licences(source_txt: Path) -> list[str]:
    out = []
    for line in source_txt.read_text(encoding="utf-8").splitlines():
        if line.startswith("Licence:"):
            out.append(line.split(":", 1)[1].strip())
    return out


def _is_unrestricted(licence: str) -> bool:
    # A licence is unrestricted only if one of its clauses states an
    # unrestricted term and nothing in that same clause negates it, so
    # "non-public-domain", "not in the public domain" and "no public domain
    # dedication" all stay restricted. "public-domain" is the same statement
    # as "public domain"; nothing else is folded. The check fails closed.
    low = licence.lower().replace("public-domain", "public domain")
    for clause in re.split(r"[;,.]", low):
        if re.search(r"\b(no|not|non|never|without)\b", clause):
            continue
        if any(token in clause for token in UNRESTRICTED):
            return True
    return False


def _registered_ids() -> set[str]:
    ids = set()
    for line in REGISTER.read_text(encoding="utf-8").splitlines():
        m = re.match(r"\|\s*([A-Za-z0-9][A-Za-z0-9._-]*)\s*\|", line)
        if m and m.group(1).lower() not in {"source id", "---"}:
            ids.add(m.group(1))
    return ids


def _source_dirs() -> list[Path]:
    return sorted(
        p.parent
        for p in REFERENCE.rglob("SOURCE.txt")
        if "incoming" not in p.relative_to(REFERENCE).parts
    )


class TestReferenceRestrictions(unittest.TestCase):
    def test_register_exists_and_states_the_distribution_obligation(self) -> None:
        self.assertTrue(REGISTER.is_file(), "reference/RESTRICTED.md must exist")
        text = REGISTER.read_text(encoding="utf-8").lower()
        self.assertIn("private", text, "register must state the private-repo obligation")
        self.assertIn("public distribution", text)

    def test_readme_documents_both_rights_tiers(self) -> None:
        text = README.read_text(encoding="utf-8").lower()
        self.assertIn("unrestricted", text)
        self.assertIn("restricted-reference", text)

    def test_every_asset_records_a_licence(self) -> None:
        for directory in _source_dirs():
            source_txt = directory / "SOURCE.txt"
            body = source_txt.read_text(encoding="utf-8")
            assets = sum(1 for ln in body.splitlines() if ln.startswith("[asset "))
            licences = _licences(source_txt)
            self.assertEqual(
                len(licences),
                assets,
                f"{source_txt}: {assets} asset blocks but {len(licences)} Licence lines",
            )
            for licence in licences:
                self.assertTrue(licence, f"{source_txt}: empty licence")

    def test_licence_classification_fails_closed(self) -> None:
        for licence in ["Public Domain Mark 1.0", "NASA public-domain imagery; credit NASA",
                        "CC0 1.0", "Original work"]:
            self.assertTrue(_is_unrestricted(licence), licence)
        for licence in ["non-public-domain", "Not public domain", "NASA non public-domain scan",
                        "no public domain dedication", "not in the public domain",
                        "usage conditions apply", "CC BY 4.0"]:
            self.assertFalse(_is_unrestricted(licence), licence)

    def test_restricted_sources_are_registered(self) -> None:
        registered = _registered_ids()
        for directory in _source_dirs():
            licences = _licences(directory / "SOURCE.txt")
            restricted = [lic for lic in licences if not _is_unrestricted(lic)]
            if restricted:
                self.assertIn(
                    directory.name,
                    registered,
                    f"{directory.name} records a licence that is not plainly "
                    f"unrestricted ({restricted[0]!r}) and is not listed in "
                    "reference/RESTRICTED.md. Register it with its obligation, "
                    "or record an unrestricted licence if that is the truth.",
                )


if __name__ == "__main__":
    unittest.main()
