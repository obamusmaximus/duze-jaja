class_name MatchStats
extends Resource
## Tunable numbers for a match's opening and guard supply (`match/`, `tuning/match_default.tres`).

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"prep_time", &"opening_budget", &"supply_enabled"]

@export_group("Opening")
## Credits each team's opening plan is paid from, in place of the starting bank; what is left over stays in the bank.
@export_range(0, 100000, 100) var opening_budget: int = 10000
## The most carryalls one opening plan may use. Only the opening's limit: afterwards there are the mothership's pads.
@export_range(0, 24, 1) var opening_carryalls: int = 8
## Carryalls and aircraft that find no pad at the opening start beside the mothership: this far (metres) out from its
## side, toward the map.
@export_range(10.0, 400.0, 5.0, "suffix:m") var beside_gap: float = 90.0
## Spacing (metres) of those craft along the ship; aircraft form a second row this far further out.
@export_range(10.0, 150.0, 1.0, "suffix:m") var beside_spacing: float = 45.0

@export_group("Preparation")
## How long a match trial's preparation lasts before the plan is played as it stands. 0 skips preparation: both
## sides play their hand-written plans at once.
@export_range(0.0, 1800.0, 10.0, "suffix:s") var prep_time: float = 300.0

@export_group("Guard supply")
## Supply carryalls replace the losses of squads guarding a held point.
@export var supply_enabled: bool = true
## How often guarding squads are looked at.
@export_range(0.1, 10.0, 0.1, "suffix:s") var supply_check_interval: float = 1.0
## A squad's next supply run is ordered no sooner than this after its last one.
@export_range(0.0, 300.0, 1.0, "suffix:s") var supply_interval: float = 30.0
