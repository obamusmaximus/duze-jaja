class_name BaseLayout
extends RefCounted
## Places a battlefield's bases at load (`airfield.md`): an airfield per team where the level's stats put it, each
## mothership's carryall pads, helipads and Explorer pad as deck airfields, and the sensors of both.


## One airfield per team, at `spots` (x, z, team order), ids from 1.
static func build_airfields(parent: Node, spots: Array[Vector2], stats: AirfieldStats, map: MapGrid,
		units: UnitRegistry) -> void:
	for team: int in spots.size():
		var field := Airfield.new()
		field.name = "Airfield%d" % team
		field.team = team
		field.airfield_id = team + 1
		field.stats = stats
		parent.add_child(field)
		field.setup(spots[team], map, units)


## Each mothership's pads, as airfields with ids from `first_id`: its carryall pads and its helipads (where its
## squadrons are built), then its Explorer pad, which isn't listed: nothing lands there.
static func build_deck_pads(parent: Node, first_id: int, stats: AirfieldStats, units: UnitRegistry,
		production: Production, explorer_yard: ExplorerYard) -> void:
	var next_id: int = first_id
	for node: Node in parent.get_tree().get_nodes_in_group(&"motherships"):
		var ship: Mothership = node as Mothership
		# Carryalls sit along the hull; the helipads' craft face out toward the land.
		var out: Vector3 = ship.side_direction()
		var layouts: Array[Array] = [["CarryallPad", ship.stats.carryall_pads, ship.stats.carryall_pad, 0.0],
				["HeliPad", ship.stats.helipads, ship.stats.helipad, atan2(-out.x, -out.z)]]
		for i: int in layouts.size():
			var deck := DeckAirfield.new()
			deck.name = "%sPads%d" % [layouts[i][0], ship.team]
			deck.stats = stats
			deck.for_carryalls = i == 0
			deck.airfield_id = next_id
			next_id += 1
			parent.add_child(deck)
			deck.setup_on_deck(ship, layouts[i][0], layouts[i][1], layouts[i][2], layouts[i][3], units)
			if not deck.for_carryalls:
				production.add_helipads(ship.team, deck)
		var explorer_deck := DeckAirfield.new() # Lies along the ship.
		explorer_deck.name = "ExplorerPad%d" % ship.team
		explorer_deck.stats = stats
		parent.add_child(explorer_deck)
		explorer_deck.setup_on_deck(ship, "ExplorerPad", 1, ship.stats.explorer_pad, 0.0, units, false)
		explorer_yard.add_pad(ship.team, explorer_deck)


## What sees besides units: each ground airfield and each mothership (whose sensor covers its decks).
static func add_base_sensors(tree: SceneTree, vision: Vision) -> void:
	for node: Node in tree.get_nodes_in_group(&"airfields"):
		var field := node as Airfield
		if field is DeckAirfield:
			continue
		vision.add_sensor(VisionSensor.new(field.team, field, func() -> float: return field.stats.sensor_range,
				func() -> float: return field.stats.sensor_height))
	for node: Node in tree.get_nodes_in_group(&"motherships"):
		var ship := node as Mothership
		vision.add_sensor(VisionSensor.new(ship.team, ship, func() -> float: return ship.stats.sensor_range,
				func() -> float: return 0.0))
