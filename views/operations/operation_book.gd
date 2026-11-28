class_name OperationBook
extends RefCounted
## What the operations panel and map plan with (`docs/mechanics/operations.md`, "The map"): a team's operations and
## squads, and where changes to them go. In a match it is the live one (`LiveOperationBook`); in the preparation
## phase the plan being made (`PlanOperationBook`). This base is the interface.


## Whether there is anything to plan with yet.
func is_ready() -> bool:
	return false


## Whether the operations are being carried out (so they can be paused, resumed and given the go).
func runs() -> bool:
	return true


func operations_of(_team: int) -> Array[Operation]:
	return []


func get_operation(_id: int) -> Operation:
	return null


func squads_of(_team: int) -> Array[SquadRecord]:
	return []


## A squad's line in a list: its name and where it is or what it holds.
func squad_line(squad: SquadRecord) -> String:
	return squad.tag()


## Where a squad is on the map, or `Vector3.INF`.
func squad_spot(_squad_id: int) -> Vector3:
	return Vector3.INF


## The team's squads the player has picked out ("ADD SELECTED", quick operations).
func selected_squads(_selection: Selection, _team: int) -> PackedInt32Array:
	return PackedInt32Array()


## Carries out an operation order. A saved new operation's id is written back on it. False if refused.
func submit(_order: Order) -> bool:
	return false


## One word or two for the list and the map.
func state_text(operation: Operation) -> String:
	return OperationGlyphs.state_text(operation)
