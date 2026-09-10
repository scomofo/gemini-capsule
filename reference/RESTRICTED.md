# Restricted-reference register

Source directories under `reference/` whose material carries usage
conditions. See the rights tiers in [README.md](README.md).

**While this register is non-empty the repository must stay private.** Before
any public distribution, delete the listed directories, empty the table, and
re-check `tests/python/test_reference_restrictions.py`.

Facts extracted from restricted material (a dimension, a material identity, a
layout observation) are not themselves restricted and stay in the datum sheet
with their locator. Only the bytes are.

| Source ID | Rights basis | Obligation | Status |
|---|---|---|---|
| NASM | Smithsonian National Air and Space Museum imagery and object record; the institution marks its imagery "usage conditions apply" | Reference/evidence use only. Not redistributable. Remove before public release. Derived measurements may be retained with their locator. | registered ahead of ingest in PR #66 |

A row may be registered before its directory exists, so that an in-flight
acquisition lands against an agreed obligation rather than after the fact.
