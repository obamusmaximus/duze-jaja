class_name IsthmusPlan
extends RefCounted
## The isthmus level's plan: nine capture points in a lattice (a home point on each team's plateau, a northern front
## through the Narrows, a southern one over the wide Saddle, and a lagoon islet only flyers reach). Not mirrored: the
## two sides differ in shape but not in what they offer. Move a point here after repainting: markers and the reference
## layers follow. `IsthmusBlockout` also flattens the sample's ground under each point.


static func make() -> LevelPlan:
	var plan := LevelPlan.new()
	plan.add_point("W HOME", Vector2(-1180.0, 0.0)) # 0
	plan.add_point("E HOME", Vector2(1180.0, 20.0)) # 1
	plan.add_point("NW", Vector2(-720.0, -600.0)) # 2
	plan.add_point("NARROWS", Vector2(0.0, -765.0)) # 3
	plan.add_point("NE", Vector2(690.0, -640.0)) # 4
	plan.add_point("SW", Vector2(-700.0, 580.0)) # 5
	plan.add_point("SADDLE", Vector2(0.0, 660.0)) # 6
	plan.add_point("SE", Vector2(700.0, 600.0)) # 7
	plan.add_point("LAGOON", Vector2(20.0, -50.0)) # 8
	plan.links.assign([Vector2i(0, 2), Vector2i(2, 3), Vector2i(3, 4), Vector2i(4, 1),
			Vector2i(0, 5), Vector2i(5, 6), Vector2i(6, 7), Vector2i(7, 1)])
	plan.places = {"NORTH LINK (CHOKE)": Vector2(-40.0, -960.0), "SOUTH LINK (WIDE)": Vector2(-40.0, 930.0),
			"LAGOON": Vector2(-60.0, -330.0)}
	return plan
