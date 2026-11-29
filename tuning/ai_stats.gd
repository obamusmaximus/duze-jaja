class_name AiStats
extends Resource
## Tunable numbers for the AI commander (`ai/`, `docs/mechanics/ai.md`), held by `AiCommander`
## (`tuning/ai_default.tres`, AI tab). A difficulty is another `.tres` of this class.

## The settings tuned most: first in the tuning panel, highlighted.
const KEY: Array[StringName] = [&"enabled", &"think_interval", &"push_ratio", &"hold_threshold", &"retreat_ratio"]

@export_group("Commander")
## The AI plays its team in a match trial. Off: the team only carries out its opening plan.
@export var enabled: bool = true
## How often the AI looks at the match and decides (its reaction time: the main difficulty knob).
@export_range(0.2, 20.0, 0.1, "suffix:s") var think_interval: float = 2.0
## The AI waits this long after its opening is ordered before its first decision.
@export_range(0.0, 300.0, 1.0, "suffix:s") var start_delay: float = 10.0
## Which opening plan it plays: 0 picks one at random each trial; 1 and up pick that plan of the level's list
## (wrapping round).
@export_range(0, 20, 1) var opening_pick: int = 0

@export_group("Picture")
## Enemy units this close to a capture point (flat distance) count toward its threat or defence.
@export_range(20.0, 1500.0, 5.0, "suffix:m") var threat_radius: float = 300.0
## Own units this close to a capture point count toward its own strength.
@export_range(20.0, 1500.0, 5.0, "suffix:m") var own_radius: float = 220.0
## A last-known record counts this share of the unit's strength when the contact is lost ...
@export_range(0.0, 1.0, 0.05) var memory_weight: float = 0.6
## ... fading to nothing over this long.
@export_range(1.0, 1200.0, 5.0, "suffix:s") var memory_fade: float = 180.0
## Enemy aircraft count this share of their strength toward a point's threat (they can't capture or hold it).
@export_range(0.0, 1.0, 0.05) var air_threat_weight: float = 0.5
## Defence assumed at a point the AI knows the enemy holds, on top of the enemy units it knows of there.
@export_range(0.0, 5000.0, 10.0) var held_point_prior: float = 500.0
## Defence assumed at a point whose owner the AI doesn't know (it may be held behind an unfound bubble).
@export_range(0.0, 5000.0, 10.0) var unknown_point_prior: float = 150.0

@export_group("Hold")
## A held point is threatened when the enemy strength near it passes its own strength times this.
@export_range(0.1, 5.0, 0.05) var hold_threshold: float = 1.0
## Reinforcements are sent until own strength there (with those on the way) reaches the threat times this.
@export_range(0.5, 5.0, 0.05) var hold_ratio: float = 1.3
## Score per point of strength the threat exceeds the defence by (hold goals are ranked by it).
@export_range(0.0, 10.0, 0.05) var hold_weight: float = 1.0
## A hold goal ends once the point has been out of danger this long.
@export_range(0.0, 300.0, 1.0, "suffix:s") var hold_calm_time: float = 30.0
## Squads kept on each frontier point (one linked to a point the team doesn't hold) when others need squads.
@export_range(0, 10, 1) var garrison_keep: int = 1
## Squads kept on each interior point (every linked neighbour is the team's) when others need squads.
@export_range(0, 10, 1) var interior_keep: int = 0
## Each point keeps at least this many ground squads with anti-air (flak), counting those `garrison_keep` and
## `interior_keep` already keep, so a push doesn't strip the point's air defence.
@export_range(0, 10, 1) var antiair_keep: int = 1

@export_group("Push")
## Push target score: this, scaled down by distance and defence (below).
@export_range(0.0, 10000.0, 10.0) var push_weight: float = 1000.0
## A target this far from the nearest own point (metres) scores half.
@export_range(50.0, 5000.0, 10.0, "suffix:m") var push_distance_scale: float = 900.0
## A target with this much estimated defence scores half.
@export_range(50.0, 10000.0, 10.0) var push_defence_scale: float = 1200.0
## The go is given once the strength gathered at the staging spot is the estimated defence times this.
@export_range(0.5, 5.0, 0.05) var push_ratio: float = 1.6
## A push never goes with less gathered strength than this, however weak the defence looks.
@export_range(0.0, 10000.0, 10.0) var min_push_strength: float = 700.0
## The staging spot lies this far short of the target, on the way from the nearest own point.
@export_range(30.0, 1500.0, 5.0, "suffix:m") var stage_distance: float = 260.0
## A squad within this of the staging spot counts as gathered.
@export_range(10.0, 500.0, 5.0, "suffix:m") var gather_radius: float = 90.0
## Gathering longer than this without enough strength calls the push off.
@export_range(10.0, 1200.0, 5.0, "suffix:s") var gather_timeout: float = 240.0
## An attack whose strength falls under the defence near the target times this pulls back.
@export_range(0.0, 3.0, 0.05) var retreat_ratio: float = 0.6
## A push that was called off or pulled back leaves its target alone this long.
@export_range(0.0, 1200.0, 5.0, "suffix:s") var retarget_cooldown: float = 120.0

@export_group("Production")
## Credits always left in the bank.
@export_range(0, 10000, 10) var bank_reserve: int = 200
## The most production jobs the AI keeps queued at once (all lines together).
@export_range(1, 20, 1) var max_queued: int = 2
## Presets it builds, picked at random by `preset_weights` (same order; a missing weight counts as 1).
@export var presets: Array[SquadStats] = []
## How often each preset is picked, relative to the others.
@export var preset_weights: PackedFloat32Array = PackedFloat32Array()
## Built instead when the enemy air it knows of passes `air_threat_share` of the enemy strength it knows of, or while
## its own ground anti-air is under `antiair_base_share`.
@export var antiair_preset: SquadStats
## Built anyway while its ground anti-air (flak, counting what is queued) is under this share of its ground strength,
## whether or not it has seen enemy air: the baseline that makes a carryall's way in costly.
@export_range(0.0, 1.0, 0.05) var antiair_base_share: float = 0.3
@export_range(0.0, 1.0, 0.05) var air_threat_share: float = 0.3
## ... and only once the enemy air it knows of is at least this strong (a lone scout doesn't count).
@export_range(0.0, 10000.0, 10.0) var air_threat_min: float = 600.0
