class_name OrderQueue
extends Node
## A unit's orders, first one active. Plain data the OrderBrain works through; the CommandIssuer fills it. Simulation.

## Times the queue was cleared (Stop): an idle unit's brain starts afresh on a change.
var clears: int = 0

var _orders: Array[Order] = []


func replace(order: Order) -> void:
	_orders.clear()
	_orders.append(order)


func append(order: Order) -> void:
	_orders.append(order)


func clear() -> void:
	_orders.clear()
	clears += 1


## Drops the active order (it is done).
func finish() -> void:
	if not _orders.is_empty():
		_orders.pop_front()


func is_idle() -> bool:
	return _orders.is_empty()


## The active order, or null.
func current() -> Order:
	return null if _orders.is_empty() else _orders[0]


func size() -> int:
	return _orders.size()
