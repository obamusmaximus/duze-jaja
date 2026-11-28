class_name LiveOperationBook
extends OperationBook
## The match's operations and squads as the planning views see them: reads `Operations`, `SquadRegistry` and the
## units (found by group, as they join after the HUD is built) and changes them only with orders through the
## `CommandIssuer`.

## Any node in the match's tree, to look the others up from.
var _anchor: Node
var _operations: Operations
var _issuer: CommandIssuer
var _squads: SquadRegistry
var _units: UnitRegistry


func _init(anchor: Node) -> void:
	_anchor = anchor


func is_ready() -> bool:
	return _ops() != null and _orders() != null


func operations_of(team: int) -> Array[Operation]:
	var out: Array[Operation] = []
	if _ops() != null:
		out = _ops().of_team(team)
	return out


func get_operation(id: int) -> Operation:
	return _ops().get_operation(id) if _ops() != null else null


func squads_of(team: int) -> Array[SquadRecord]:
	var out: Array[SquadRecord] = []
	if _registry() != null:
		out = _registry().of_team(team)
	return out


func squad_line(squad: SquadRecord) -> String:
	return "%s · %s" % [squad.tag(), "ABOARD" if squad.aboard else "%d UNITS" % squad.unit_ids.size()]


## Its members' middle on the map, else a carryall holding it.
func squad_spot(squad_id: int) -> Vector3:
	var squad: SquadRecord = _registry().get_squad(squad_id) if _registry() != null else null
	if _units == null:
		_units = _anchor.get_tree().get_first_node_in_group(&"unit_registry") as UnitRegistry
	if squad == null or _units == null:
		return Vector3.INF
	var sum := Vector3.ZERO
	var count: int = 0
	for id: int in squad.unit_ids:
		var unit: Unit = _units.get_unit(id)
		if unit != null:
			sum += unit.global_position
			count += 1
	if count > 0:
		return sum / float(count)
	for id: int in squad.carrier_ids:
		var carrier: Unit = _units.get_unit(id)
		if carrier != null:
			return carrier.global_position
	return Vector3.INF


## The squads of the selected units, and those aboard selected carryalls.
func selected_squads(selection: Selection, team: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if _registry() == null:
		return out
	for unit: Unit in selection.units:
		if unit.team != team:
			continue
		if unit.squad_id != 0 and not out.has(unit.squad_id):
			out.append(unit.squad_id)
		elif unit.carryall != null:
			for squad: SquadRecord in _registry().of_team(team):
				if squad.aboard and squad.carrier_ids.has(unit.id) and not out.has(squad.id):
					out.append(squad.id)
	return out


func submit(order: Order) -> bool:
	return _orders() != null and _orders().issue(order)


func _ops() -> Operations:
	if _operations == null:
		_operations = _anchor.get_tree().get_first_node_in_group(&"operations") as Operations
	return _operations


func _orders() -> CommandIssuer:
	if _issuer == null:
		_issuer = _anchor.get_tree().get_first_node_in_group(&"command_issuer") as CommandIssuer
	return _issuer


func _registry() -> SquadRegistry:
	if _squads == null:
		_squads = _anchor.get_tree().get_first_node_in_group(&"squads") as SquadRegistry
	return _squads
