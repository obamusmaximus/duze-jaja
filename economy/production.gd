class_name Production
extends Node
## The production lines of every team's mothership. `queue` pays for a squad or squadron and puts it on a line. A
## squadron's aircraft appear one by one on the mothership's helipads (`add_helipads`), and the line pauses while none
## is free. When a ground squad's job reaches
## the front it gets a free carryall on a pad of the team's mothership (waiting while no pad is free), and the line
## builds the squad's units one by one into that carryall's hold on the fixed tick. A carryall that takes off early
## stops the job and refunds `takeoff_refund` of the unbuilt units. Reached only through `CommandIssuer` (`produce` and
## `cancel` orders). Simulation. A playtest probe (events `produce`, `cancel`, `squad_ready`, `takeoff`). Group `production`.

signal playtest_event(event: StringName, data: Dictionary)
## A team's lines or aboard squads changed (for the HUD).
signal changed(team: int)

var economy: Economy
var squads: SquadRegistry
var fleet: CarryallFleet
var _stats: EconomyStats
var _units: UnitRegistry
## Team to the Airfield of its mothership's helipads.
var _helipads: Dictionary = {}
## Team to Array[ProductionLine].
var _lines: Dictionary = {}
var _next_ticket: int = 1


## `line_counts` is team to the number of lines (a mothership's production bays).
func setup(economy_node: Economy, squad_registry: SquadRegistry, carryalls: CarryallFleet, registry: UnitRegistry,
		line_counts: Dictionary) -> void:
	economy = economy_node
	squads = squad_registry
	fleet = carryalls
	_units = registry
	fleet.took_off.connect(_on_took_off)
	_stats = economy.stats
	add_to_group(&"production")
	add_to_group(&"playtest_probe")
	for team: int in line_counts:
		var lines: Array[ProductionLine] = []
		for i: int in int(line_counts[team]):
			lines.append(ProductionLine.new(team, i))
		_lines[team] = lines


## `field` is the helipads on `team`'s mothership; without them a team's squadrons are refused.
func add_helipads(team: int, field: Airfield) -> void:
	_helipads[team] = field


## The helipads on `team`'s mothership, or null.
func helipads_of(team: int) -> Airfield:
	return _helipads.get(team)


func _physics_process(delta: float) -> void:
	for team: int in _lines:
		for line: ProductionLine in _lines[team]:
			var job: ProductionLine.Job = line.current()
			if job == null:
				continue
			if job.squadron:
				_build_aircraft(job, line, delta)
				continue
			if job.reinforce != null and squads.get_squad(job.reinforce.id) != job.reinforce:
				_drop_orphan(job, line) # The squad it was for is gone.
				continue
			if not _ensure_carryall(team, job, line):
				continue
			var built: UnitStats = job.step(delta)
			if built == null:
				continue
			var entry := CargoEntry.new(0, built)
			entry.squad_id = job.squad.id
			entry.supply = job.reinforce != null
			if job.carryall.unit.cargo.load_entry(entry):
				if entry.supply:
					job.squad.supply += 1
				else:
					job.squad.entries.append(entry)
					job.squad.roster.append(String(UnitCatalog.id_of(built)))
			if job.done():
				line.jobs.erase(job)
				job.carryall.building = false
				playtest_event.emit(&"squad_ready", {"team": team, "line": line.index, "squad": job.squad.id, "name": job.squad.display_name})
			changed.emit(team)


## The teams with production lines.
func teams() -> Array[int]:
	var out: Array[int] = []
	out.assign(_lines.keys())
	return out


func lines_of(team: int) -> Array[ProductionLine]:
	var out: Array[ProductionLine] = []
	out.assign(_lines.get(team, []))
	return out


## Pays for `spec` and queues it. Returns the ticket, or 0 if refused (no such team or line, a bad squad, a full
## queue, not enough credits). `line_index` -1 picks the shortest queue.
func queue(team: int, spec: SquadSpec, line_index: int = -1) -> int:
	var lines: Array[ProductionLine] = lines_of(team)
	if lines.is_empty() or spec == null or spec.validate(_stats) != "":
		return 0
	var squadron: bool = spec.is_squadron()
	if squadron and not _helipads.has(team):
		return 0
	var line: ProductionLine = _pick(lines, line_index)
	if line == null or line.length() >= _stats.queue_length:
		return 0
	if not squadron and not Cargo.new(fleet_hold()).fits_all(spec.types()):
		return 0 # One squad rides one carryall.
	var job: ProductionLine.Job = _add_job(line, spec)
	return job.ticket if job != null else 0


## Queues replacements for `squad` (ground units that fit one hold, `spec`) on the shortest line: they are built into a
## carryall like a squad, but belong to `squad`. Paid at the usual price. Null if refused (no line with room, they
## don't fit, or the bank is short). Guard supply's way in (`GuardSupply`), which flies the carryall there.
func reinforce(squad: SquadRecord, spec: SquadSpec) -> ProductionLine.Job:
	var line: ProductionLine = _pick(lines_of(squad.team), -1)
	if line == null or spec.type_ids.is_empty() or spec.is_squadron() or not Cargo.new(fleet_hold()).fits_all(spec.types()):
		return null
	return _add_job(line, spec, squad)


## Whether `job` is still on one of `team`'s lines.
func has_job(team: int, job: ProductionLine.Job) -> bool:
	return lines_of(team).any(func(line: ProductionLine) -> bool: return line.jobs.has(job))


## Pays for `spec` and puts its job on `line`; null if the bank is short.
func _add_job(line: ProductionLine, spec: SquadSpec, reinforced: SquadRecord = null) -> ProductionLine.Job:
	var cost: int = spec.cost()
	if not economy.spend(line.team, cost):
		return null
	var job := ProductionLine.Job.new()
	job.ticket = _next_ticket
	_next_ticket += 1
	job.spec = spec
	job.reinforce = reinforced
	job.cost = cost
	job.total = spec.build_seconds(_stats.build_time_scale)
	job.left = job.total
	job.types = spec.types()
	job.squadron = spec.is_squadron()
	if job.squadron: # Built in the order of command: fixed wings first, as they can't wait for a leader.
		job.types.assign(job.types.filter(_is_plane) + job.types.filter(func(type: UnitStats) -> bool: return not _is_plane(type)))
	job.scale = _stats.build_time_scale
	line.add(job)
	playtest_event.emit(&"produce", {"team": line.team, "line": line.index, "ticket": job.ticket, "squad": spec.to_dict(),
			"cost": cost, "reinforces": reinforced.id if reinforced != null else 0})
	changed.emit(line.team)
	return job


## A supply job whose squad was wiped out: the unbuilt units are refunded.
func _drop_orphan(job: ProductionLine.Job, line: ProductionLine) -> void:
	line.jobs.erase(job)
	if job.carryall != null and is_instance_valid(job.carryall.unit):
		job.carryall.building = false
	economy.deposit(line.team, job.unbuilt_cost())
	changed.emit(line.team)


## Takes the job with `ticket` off its line and refunds `cancel_refund` of its cost; of a squadron's, only of the
## aircraft not built yet (the built ones stay). False if the team has no such job.
func cancel(team: int, ticket: int) -> bool:
	for line: ProductionLine in lines_of(team):
		var job: ProductionLine.Job = line.find(ticket)
		if job == null:
			continue
		line.jobs.erase(job)
		var refundable: int = job.cost
		if job.squadron:
			refundable = job.unbuilt_cost()
			if job.started():
				squads.finish_building(job.squad)
		elif job.started(): # Scrapped: what was built so far is lost, the carryall stays empty on its pad.
			_scrap(job)
		economy.deposit(team, int(round(float(refundable) * _stats.cancel_refund)))
		playtest_event.emit(&"cancel", {"team": team, "line": line.index, "ticket": ticket})
		changed.emit(team)
		return true
	return false


## One step of a squadron: it builds only while a helipad is free, and each finished aircraft appears on one.
func _build_aircraft(job: ProductionLine.Job, line: ProductionLine, delta: float) -> void:
	var field: Airfield = _helipads[line.team]
	var waiting: bool = field.free_pads() == 0
	if waiting != job.waiting_for_pad:
		job.waiting_for_pad = waiting
		changed.emit(line.team)
	if waiting:
		return
	var built: UnitStats = job.step(delta)
	if built == null:
		return
	if job.squad == null:
		job.squad = squads.create_squadron(line.team, job.spec)
	var unit: Unit = _units.spawn(built, line.team, field.global_position)
	unit.landing.dock(field, field.request_pad(unit.id))
	squads.attach(job.squad.id, unit)
	if job.done():
		line.jobs.erase(job)
		squads.finish_building(job.squad)
		playtest_event.emit(&"squad_ready", {"team": line.team, "line": line.index, "squad": job.squad.id, "name": job.squad.display_name})
	changed.emit(line.team)


static func _is_plane(type: UnitStats) -> bool:
	return type.flight_style == UnitStats.FlightStyle.FIXED_WING


## The line asked for, or the one with the shortest queue that has room.
func _pick(lines: Array[ProductionLine], index: int) -> ProductionLine:
	if index >= 0:
		return lines[index] if index < lines.size() else null
	var best: ProductionLine = null
	for line: ProductionLine in lines:
		if line.length() < _stats.queue_length and (best == null or line.length() < best.length()):
			best = line
	return best


## The hold a squad must fit: the carryall type's own.
func fleet_hold() -> CargoStats:
	return CarryallFleet.carryall_type().cargo


## Gives the job at the front of `line` its carryall and squad record once a pad is free; false while it waits (or
## when its carryall was lost, which drops the job).
func _ensure_carryall(team: int, job: ProductionLine.Job, line: ProductionLine) -> bool:
	if job.started():
		if is_instance_valid(job.carryall.unit) and job.carryall.unit.alive:
			return true
		line.jobs.erase(job) # The carryall was shot down with the squad half built: the credits are gone.
		changed.emit(line.team)
		return false
	var carryall: Carryall = fleet.claim_on_pad(team)
	if carryall == null:
		return false
	job.carryall = carryall
	carryall.building = true
	if job.reinforce != null:
		job.squad = job.reinforce
	else:
		job.squad = squads.create(team, job.spec)
		job.squad.carrier_ids.append(carryall.unit.id)
	changed.emit(team)
	return true


## A started job stops: its squad record and the hold are emptied; the carryall stays.
func _scrap(job: ProductionLine.Job) -> void:
	job.carryall.building = false
	job.carryall.unit.cargo.clear()
	if job.reinforce != null:
		job.squad.supply = maxi(job.squad.supply - job.built, 0)
		squads.disband_if_empty(job.squad)
	else:
		squads.disband(job.squad)


## A carryall left its pad: if a line was loading it, the squad stays as built so far and the line moves on.
func _on_took_off(carryall: Carryall) -> void:
	for team: int in _lines:
		for line: ProductionLine in _lines[team]:
			var job: ProductionLine.Job = line.current()
			if job == null or job.carryall != carryall:
				continue
			line.jobs.erase(job)
			var refund: int = int(round(float(job.unbuilt_cost()) * _stats.takeoff_refund))
			economy.deposit(team, refund)
			if job.reinforce == null and job.squad.entries.is_empty():
				squads.disband(job.squad)
			playtest_event.emit(&"takeoff", {"team": team, "line": line.index, "squad": job.squad.id, "built": job.built, "of": job.types.size(), "refund": refund})
			changed.emit(team)
			return
