class_name AiJournal
extends RefCounted
## An AI commander's decisions, newest last (`docs/mechanics/ai.md`): what it did and why, with match time and,
## for an order sent somewhere, from where to where. The debug overlay draws the recent ones; the commander also sends
## each to the playtest log. Keeps the last `capacity`. Simulation.

## A decision was noted.
signal added(entry: Entry)

## Entries kept.
const CAPACITY: int = 40


class Entry extends RefCounted:
	var time: float = 0.0
	## Short kind: "push", "go", "hold", "produce", "retreat" and the like.
	var what: String = ""
	var text: String = ""
	## A move it ordered (both zero for none).
	var from := Vector3.ZERO
	var to := Vector3.ZERO

	func has_move() -> bool:
		return from != Vector3.ZERO or to != Vector3.ZERO


var entries: Array[Entry] = []


func add(time: float, what: String, text: String, from: Vector3 = Vector3.ZERO, to: Vector3 = Vector3.ZERO) -> Entry:
	var entry := Entry.new()
	entry.time = time
	entry.what = what
	entry.text = text
	entry.from = from
	entry.to = to
	entries.append(entry)
	if entries.size() > CAPACITY:
		entries.remove_at(0)
	added.emit(entry)
	return entry
