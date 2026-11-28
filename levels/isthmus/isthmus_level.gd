class_name IsthmusLevel
extends AtollLevel
## The isthmus battlefield and the main scene: two team islands joined by two land links round a lagoon, on a
## heightmap PNG (`levels/isthmus/heightmap.png`). Everything but the plan and the first draft is `AtollLevel`'s; its
## sizes and spots are in `tuning/battlefield_isthmus.tres`.


func _level_title() -> String:
	return "Isthmus"


func _level_plan() -> LevelPlan:
	return IsthmusPlan.make()


func _trial_plans() -> Array[OpeningPlan]:
	return IsthmusOpenings.plans(_level_plan())


func _make_draft() -> TerrainHeights:
	return IsthmusBlockout.make(battlefield, heightmap)


func _ai_openings(team: int) -> Array[OpeningPlan]:
	return IsthmusOpenings.catalogue(_level_plan(), team)
