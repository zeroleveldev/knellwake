extends RefCounted
## Mirrors CharacterData.xp_to_next so that tables can be built without loading CharacterData (which loads DB, which loads tables).
## tests/test_rpg.gd fails if the two ever differ.
const MAX_LEVEL := 30

static func xp_to_next(lvl: int) -> int:
	return roundi(60.0 * pow(lvl, 1.65) + 40.0 * lvl)
