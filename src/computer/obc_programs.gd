## Program identity/applicability, not a promise that an executable is present.
## IBM software-history memo 1966-02-10 p.2; SEDR 300 pp.8-103/8-108.
extends RefCounted


static func historical_status(spacecraft: int, mode: int) -> String:
	if spacecraft != 4:
		return "VARIANT_UNRESEARCHED"
	if mode in [2, 3]:
		return "NOT_FLOWN_ON_SC4"
	return "PROGRAM_SOURCE_UNAVAILABLE"


static func program_identity(spacecraft: int) -> String:
	return "MF-3 Mod II / 6444909 C" if spacecraft == 4 else "UNKNOWN"
