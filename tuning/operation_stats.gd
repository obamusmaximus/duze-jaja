class_name OperationStats
extends Resource
## Tunable numbers for the operation runner (operations/), held by `Operations` (tuning/operation_default.tres).

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"guard_radius"]

@export_group("Operations")
## How often the runner looks at each operation: sends orders and moves on to the next step.
@export_range(0.05, 3.0, 0.05, "suffix:s") var check_interval: float = 0.5
## A unit left idle short of what its step needs (off the point or guard spot, still loaded, not landed) is given the
## order again no sooner than this after the last time.
@export_range(1.0, 60.0, 0.5, "suffix:s") var resend_delay: float = 8.0
## On a guard step, a ground unit idle further than this from the spot is sent back to it.
@export_range(5.0, 200.0, 1.0, "suffix:m") var guard_radius: float = 35.0
