class_name OrderStats
extends Resource
## Tunable numbers for how orders are carried out (orders/), held by the CommandIssuer
## (tuning/order_default.tres).

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"formation_spacing", &"squadron_back", &"squadron_side", &"max_markers"]

@export_group("Group move")
## Gap between the destinations of a group move, as a multiple of the largest unit's diameter in the group.
@export_range(1.0, 5.0, 0.05) var formation_spacing: float = 1.5

@export_group("Squads")
## How long after a member last fought an enemy (or was hit by it) the rest of its squad still go to help with it.
@export_range(0.1, 10.0, 0.1, "suffix:s") var squad_engage_memory: float = 1.5

@export_group("Squadron V")
## How far each row of the V is behind the one ahead.
@export_range(2.0, 60.0, 0.5, "suffix:m") var squadron_back: float = 9.0
## How much further out to the side each row of the V is.
@export_range(2.0, 60.0, 0.5, "suffix:m") var squadron_side: float = 8.0
## A leader's speed as a share of what its slowest follower can fly: the rest is what they catch up with.
@export_range(0.3, 1.0, 0.01) var squadron_cruise_share: float = 0.85
## The same while any follower is further than `squadron_steer_distance` from its place, so the V forms sooner.
@export_range(0.3, 1.0, 0.01) var squadron_forming_share: float = 0.65
## A follower on its wings aims this far ahead of its place: shorter holds it tighter, longer is smoother.
@export_range(5.0, 200.0, 1.0, "suffix:m") var squadron_steer_distance: float = 35.0
## How hard a follower makes up the distance to its place (per second).
@export_range(0.05, 4.0, 0.05) var squadron_catch_up: float = 0.8
## Behind a leader a player flies, a wingman may fly this many times the faster of its own top speed and the
## player's, to catch up (climbing and diving too).
@export_range(1.0, 2.0, 0.05) var squadron_wingman_overspeed: float = 1.35
## Behind a player, a plane slows to this share of its slowest speed; slower than that it circles them.
@export_range(0.2, 1.0, 0.05) var squadron_slow_share: float = 0.6
## A leading fixed wing's idle orbit speed, as a multiple of its slowest (the V's inside flies slower than it).
@export_range(1.0, 2.0, 0.05) var squadron_orbit_pace: float = 1.3
## An idle member re-forms on an idle leader no farther than this.
@export_range(0.0, 2000.0, 10.0, "suffix:m") var squadron_rejoin_distance: float = 500.0
## A squadron ordered to attack stays in its V until this far beyond weapon reach.
@export_range(0.0, 300.0, 5.0, "suffix:m") var squadron_break_distance: float = 40.0

## How far beyond weapon reach a member goes to take the target its squadron is on.
@export_range(0.0, 500.0, 5.0, "suffix:m") var squadron_focus_reach: float = 120.0

@export_group("Markers")
## Map markers a team may have at once; a new one beyond this takes the oldest away.
@export_range(1, 40, 1) var max_markers: int = 12
