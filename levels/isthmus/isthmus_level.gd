class_name IsthmusLevel
extends BattlefieldLevel
## The isthmus battlefield and the main scene: two team islands joined by two land links round a lagoon, on a
## heightmap PNG (`levels/isthmus/heightmap.png`). Its sizes and spots are in `tuning/battlefield_isthmus.tres`.


func _level_title() -> String:
	return "Isthmus"


func make_plan() -> LevelPlan:
	return IsthmusPlan.make()


func trial_plans() -> Array[OpeningPlan]:
	return IsthmusOpenings.plans(make_plan())


func ai_openings(team: int) -> Array[OpeningPlan]:
	return IsthmusOpenings.catalogue(make_plan(), team)


func _make_draft() -> TerrainHeights:
	return IsthmusBlockout.make(battlefield, heightmap)
