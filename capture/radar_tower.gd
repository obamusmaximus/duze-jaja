class_name RadarTower
extends VisionSensor
## A capture point's radar tower (`docs/mechanics/capture.md`): a sensor for the point's owner that detects aircraft
## and ground machinery (any armor type but infantry) much further than any unit, by line of sight over the terrain
## to their signature. Its team is the point's owner (`CapturePoints` sets it when the point flips); a neutral
## point's tower sees for nobody. It looks at each unit it doesn't already see once a `tower_sweep`, along a coarser
## sight line, to stay cheap. Simulation: no node; it looks from `tower_height` above the point.

var stats: CaptureStats
## Its point, held weakly: the point holds the tower.
var _point: WeakRef


func _init(of_point: CapturePoint, capture_stats: CaptureStats) -> void:
	super(CapturePoint.NOBODY, null, Callable(), Callable())
	_point = weakref(of_point)
	stats = capture_stats


func reach() -> float:
	return stats.tower_range


func eye() -> Vector3:
	var point: CapturePoint = _point.get_ref()
	var ground: Vector3 = point.position if point != null else Vector3.ZERO
	return ground + Vector3.UP * stats.tower_height


func spots(type: UnitStats) -> bool:
	return type.armor != UnitStats.ArmorType.INFANTRY


func max_range(_usual: float) -> float:
	return stats.tower_max_range


func sight_step(_usual: float) -> float:
	return stats.tower_sight_step


func sweep_checks() -> int:
	return stats.tower_sweep_checks


func watches_ground() -> bool:
	return false
