class_name TestUnitStats
extends Resource
## Debug: how many test units the pause menu's Test units button puts on the level (`debug/test_units/`). Where they
## go is the level's own (`BattlefieldStats`, Test unit spots). One .tres (`tuning/test_units_default.tres`).

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"unit_count"]

@export_group("Ground")
## Ground units, split between the two teams and spread over each team's island.
@export_range(0, 400, 1) var unit_count: int = 100
## Test commandos (jetpack infantry) per team, beside their airfield.
@export_range(0, 20, 1) var commandos: int = 2

@export_group("Air")
## Carryalls per team hovering over its island, each with a hold full of troopers.
@export_range(0, 4, 1) var carryalls: int = 2
## Test fighters (fixed wing) per team.
@export_range(0, 20, 1) var fighters: int = 2
## Test VTOLs (hovering) per team.
@export_range(0, 20, 1) var vtols: int = 2
## Explorers per team, each with a demo hold (troopers, IFVs, a tank, a VTOL), parked on its island.
@export_range(0, 4, 1) var explorers: int = 1
