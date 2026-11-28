extends SceneTree
## Debug: the full-scale check (`docs/plans/battlefield.md` step 11). Loads the isthmus with test units, keeps both motherships producing,
## carryalls delivering, a `FIGHT_PER_TEAM`-a-side battle topped up on team 0's island and the level's other units
## moving, then measures. Everything it changes stays in memory.
##   godot --headless --fixed-fps 60 --script res://debug/benchmark/stress.gd 2>&1 | grep STRESS
##   godot --resolution 1920x1080 --script res://debug/benchmark/stress.gd 2>&1 | grep STRESS
## Arguments (after `--`): `profile` also times every script's process functions and the parts of the unit loop (it
## drives them by hand, so take totals from a run without it). `nocoverage` stops the coverage sweeps, to see what
## they cost the rest. `shots=<dir>` saves a screenshot of each rendered view.

const LEVEL: String = "res://levels/isthmus/isthmus.tscn"
const FIGHT_PER_TEAM: int = 50
const GROUND: Array[String] = ["unit_trooper.tres", "unit_rover.tres", "unit_ifv.tres", "unit_tank.tres"]
## Ticks before measuring, and measured (headless).
const WARM_UP: int = 900
const TICKS: int = 1800
## Seconds measured per rendered view.
const VIEW_SECONDS: float = 12.0
## Half the gap between the two sides' start lines, and their depth and width, metres.
const LINE_GAP: float = 24.0

var _level: Node
var _registry: UnitRegistry
var _issuer: CommandIssuer
var _map: MapGrid
var _centre: Vector3
var _fighters: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _random := RandomNumberGenerator.new()
var _step: int = 0
var _spawned: int = 0

# Profile mode.
var _profile: bool = false
var _no_coverage: bool = false
var _shot_dir: String = ""
var _physics_nodes: Array[Node] = []
var _process_nodes: Array[Node] = []
var _cost: Dictionary = {}
var _recording: bool = false
var _unit_tick: int = 0


func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "profile":
			_profile = true
		elif arg == "nocoverage":
			_no_coverage = true
		elif arg.begins_with("shots="):
			_shot_dir = arg.trim_prefix("shots=")
	_run.call_deferred()


func _run() -> void:
	await process_frame # Autoloads register.
	_random.seed = 7
	var headless: bool = DisplayServer.get_name() == "headless"
	var economy_stats: EconomyStats = load("res://tuning/economy_default.tres")
	economy_stats.build_time_scale = 0.2 # So squads finish and their carryalls fly within the run.
	var load_started: int = Time.get_ticks_msec()
	_level = (load(LEVEL) as PackedScene).instantiate()
	root.add_child(_level)
	if not _level.get(&"is_loaded"):
		await _level.loaded
	print("STRESS load_s=%.1f" % ((Time.get_ticks_msec() - load_started) / 1000.0))
	# Loaded, not named: naming the class would compile the level before the autoloads exist.
	load("res://debug/test_units/test_unit_spawner.gd").spawn(_level, load("res://tuning/test_units_default.tres"))
	for i: int in 30:
		await physics_frame
	_registry = _level.get_node("Units")
	_issuer = _level.get_node("CommandIssuer")
	_map = _level.get_node("MapGrid")
	if _no_coverage:
		_level.coverage.process_mode = Node.PROCESS_MODE_DISABLED
	_centre = _battle_centre()
	_top_up()
	_drive()
	if _profile:
		_take_over(root)
		node_added.connect(func(node: Node) -> void: _take_over.call_deferred(node))
		physics_frame.connect(_run_physics)
		process_frame.connect(_run_process)
	if not headless:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i: int in WARM_UP:
		await _tick()
	if headless:
		await _measure_headless()
	else:
		await _measure_rendered()
	quit()


## One physics tick, with the scenario kept going every second.
func _tick() -> void:
	await physics_frame
	_step += 1
	if _step % 60 == 0:
		_drive()


## Production, deliveries, the battle's reinforcements and the movement elsewhere.
func _drive() -> void:
	var second: int = _step / 60
	for team: int in 2:
		_level.economy.deposit(team, 5000)
		var lines: Array = _level.production.lines_of(team)
		for i: int in lines.size():
			if lines[i].length() < 2:
				var ground: Array = SquadPresets.ALL.filter(
						func(preset: SquadStats) -> bool: return not preset.to_spec().is_squadron())
				_issuer.issue(Order.produce(team, ground[(second + i) % ground.size()].to_spec(), i))
		for carryall: Carryall in _level.fleet.of_team(team):
			if not carryall.building and carryall.unit.orders.is_idle() and not carryall.unit.cargo.entries.is_empty():
				var at: Vector3 = _centre + Vector3((-90.0 if team == 0 else 90.0) + _random.randf_range(-30.0, 30.0), 0.0,
						_random.randf_range(-90.0, 90.0))
				_issuer.issue(Order.deliver(team, PackedInt32Array([carryall.unit.id]), at))
	_top_up()
	if second % 8 == 0:
		_march()
	if second % 10 == 0:
		_wander()


## Where the fight is: the middle of team 0's ground units, moved onto walkable ground.
func _battle_centre() -> Vector3:
	var sum := Vector3.ZERO
	var count: int = 0
	for unit: Unit in _registry.all_units():
		if unit.team == 0 and unit.stats.resource_path.get_file() in GROUND:
			sum += unit.global_position
			count += 1
	var cell: Vector2i = _map.nearest_walkable(_map.cell_of(sum / count), 64)
	return _map.cell_center(cell)


## Keeps each side of the battle at `FIGHT_PER_TEAM` living units, new ones on its own start line.
func _top_up() -> void:
	var region: int = _map.region_at_point(_centre, 8)
	for team: int in 2:
		var living := PackedInt32Array()
		for id: int in _fighters[team]:
			if _registry.get_unit(id) != null:
				living.append(id)
		var fresh := PackedInt32Array()
		var tries: int = 0
		while living.size() + fresh.size() < FIGHT_PER_TEAM and tries < 600:
			tries += 1
			var side: float = -1.0 if team == 0 else 1.0
			var at: Vector3 = _centre + Vector3(side * (LINE_GAP + _random.randf_range(0.0, 20.0)), 0.0,
					_random.randf_range(-40.0, 40.0))
			var cell: Vector2i = _map.cell_of(at)
			if not _map.is_walkable(cell) or _map.region_at_point(at, 0) != region:
				continue
			var type: UnitStats = load("res://tuning/" + GROUND[_spawned % GROUND.size()])
			_spawned += 1
			fresh.append(_registry.spawn(type, team, _map.cell_center(cell)).id)
		living.append_array(fresh)
		_fighters[team] = living
		if not fresh.is_empty():
			_issuer.issue(Order.attack_move(team, fresh, _centre - Vector3((-1.0 if team == 0 else 1.0) * LINE_GAP, 0.0, 0.0)))


## Both sides push through the middle again, and the combat flyers come over the fight.
func _march() -> void:
	for team: int in 2:
		var across := Vector3((LINE_GAP if team == 0 else -LINE_GAP) * _random.randf_range(-0.5, 1.0), 0.0,
				_random.randf_range(-20.0, 20.0))
		_issuer.issue(Order.attack_move(team, _fighters[team], _centre + across))
		var flyers := PackedInt32Array()
		for unit: Unit in _registry.all_units():
			if unit.alive and unit.team == team and unit.stats.resource_path.get_file() in ["unit_fighter.tres", "unit_vtol.tres"]:
				flyers.append(unit.id)
		if not flyers.is_empty():
			_issuer.issue(Order.attack_move(team, flyers, _centre + across * 2.0))


## A quarter of the other ground units move somewhere near where they are.
func _wander() -> void:
	for unit: Unit in _registry.all_units():
		if not unit.alive or unit.stats.flying or _random.randf() > 0.25 or not unit.orders.is_idle() \
				or _fighters[unit.team].has(unit.id):
			continue
		var at: Vector3 = unit.global_position + Vector3(_random.randf_range(-80.0, 80.0), 0.0, _random.randf_range(-80.0, 80.0))
		_issuer.issue(Order.move(unit.team, PackedInt32Array([unit.id]), at))


func _census() -> String:
	var flying: int = 0
	for unit: Unit in _registry.all_units():
		if unit.stats.flying:
			flying += 1
	var carryalls: int = 0
	var aloft: int = 0
	for team: int in 2:
		for carryall: Carryall in _level.fleet.of_team(team):
			carryalls += 1
			if not carryall.unit.landing.is_down():
				aloft += 1
	return "units=%d flyers=%d carryalls=%d aloft=%d projectiles=%d paths_pending=%d fight_spawned=%d" % [
			_registry.count(), flying, carryalls, aloft, _level.get_node("Shots").count(),
			_level.get_node("PathService").pending(), _spawned]


func _measure_headless() -> void:
	var vision: Node = get_first_node_in_group(&"vision")
	var coverage: CoverageMap = _level.coverage
	var paths: PathService = _level.get_node("PathService")
	var before: Array[int] = [_registry.step_usec, vision.get("step_usec"), coverage.step_usec, coverage.sweep_usec,
			coverage.sweeps, paths.searches, paths.shared_hits]
	print("STRESS start ", _census())
	var times := PackedFloat32Array()
	_recording = true
	var last: int = Time.get_ticks_usec()
	for i: int in TICKS:
		await _tick()
		var now: int = Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	_recording = false
	print("STRESS end ", _census())
	print("STRESS headless%s ticks=%d wall_ms %s memory_mb=%.0f" % [" (profile)" if _profile else "", TICKS,
			_spread(times), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	var sweeps: int = coverage.sweeps - before[4]
	print("STRESS per_tick_ms unit_loop=%.2f vision=%.2f coverage_main=%.3f coverage_worker_ms_per_sweep=%.0f sweeps_per_s=%.1f searches=%d shared=%d" % [
			(_registry.step_usec - before[0]) / 1000.0 / TICKS, (int(vision.get("step_usec")) - before[1]) / 1000.0 / TICKS,
			(coverage.step_usec - before[2]) / 1000.0 / TICKS, (coverage.sweep_usec - before[3]) / 1000.0 / maxi(sweeps, 1),
			sweeps / (TICKS / 60.0), paths.searches - before[5], paths.shared_hits - before[6]])
	_print_costs(TICKS)


func _measure_rendered() -> void:
	var rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var rig: CameraRig = _level.get_node("CameraRig")
	print("STRESS window=%s render_size=%s" % [DisplayServer.window_get_size(), root.get_texture().get_size()])
	await _measure_view("rts_battle", rig, rid, func() -> void: rig.focus_on(_centre, true))
	await _measure_view("rts_far", rig, rid, func() -> void:
		rig.focus_on(_centre, true)
		rig.set_distance(100000.0))
	await _measure_view("birds_eye", rig, rid, func() -> void: _level.views.switch_to(ViewSwitcher.View.BIRDS_EYE, Vector2(_centre.x, _centre.z)))


func _measure_view(label: String, _rig: CameraRig, rid: RID, enter: Callable) -> void:
	enter.call()
	var settle: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - settle < 4000:
		await process_frame
		_catch_up()
	var times := PackedFloat32Array()
	var cpu: float = 0.0
	var gpu: float = 0.0
	var setup_cpu: float = 0.0
	var draws: float = 0.0
	var primitives: float = 0.0
	_cost.clear()
	_recording = true
	var started: int = Time.get_ticks_usec()
	var last: int = started
	while Time.get_ticks_usec() - started < VIEW_SECONDS * 1000000.0:
		await process_frame
		_catch_up()
		var now: int = Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		setup_cpu += RenderingServer.get_frame_setup_time_cpu()
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	_recording = false
	var frames: int = times.size()
	print("STRESS view=%s frames=%d frame_ms %s" % [label, frames, _spread(times)])
	print("STRESS view=%s render_cpu_ms=%.2f render_gpu_ms=%.2f draw_calls=%.0f primitives_k=%.0f video_mb=%.0f memory_mb=%.0f nodes=%.0f" % [
			label, (cpu + setup_cpu) / frames, gpu / frames, draws / frames, primitives / frames / 1000.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	print("STRESS view=%s %s" % [label, _census()])
	_print_costs(frames)
	await _measure_frozen(label)
	if _shot_dir != "":
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png(_shot_dir.path_join(label + ".png"))


## The same view with the simulation all but stopped (one tick a second): what drawing and the views cost alone.
func _measure_frozen(label: String) -> void:
	var rate: int = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 1
	var settle: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - settle < 2000:
		await process_frame
	var times := PackedFloat32Array()
	var draws: float = 0.0
	var started: int = Time.get_ticks_usec()
	var last: int = started
	while Time.get_ticks_usec() - started < VIEW_SECONDS * 500000.0:
		await process_frame
		var now: int = Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	print("STRESS view=%s frozen draw_calls=%.0f frame_ms %s" % [label, draws / times.size(), _spread(times)])
	Engine.physics_ticks_per_second = rate
	_frames_seen = Engine.get_physics_frames()


## Rendered runs count physics ticks from the engine, to keep the scenario's once-a-second pace.
var _frames_seen: int = 0

func _catch_up() -> void:
	var now: int = Engine.get_physics_frames()
	var passed: int = now - _frames_seen if _frames_seen > 0 else 1
	_frames_seen = now
	for i: int in passed:
		_step += 1
		if _step % 60 == 0:
			_drive()


func _spread(times: PackedFloat32Array) -> String:
	var sorted: PackedFloat32Array = times.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for value: float in sorted:
		sum += value
	var over: int = 0
	for value: float in sorted:
		if value > 16.7:
			over += 1
	return "mean=%.2f p50=%.2f p95=%.2f p99=%.2f max=%.1f over_16.7=%.1f%%" % [sum / sorted.size(),
			sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.95)], sorted[int(sorted.size() * 0.99)],
			sorted[sorted.size() - 1], 100.0 * over / sorted.size()]


# --- Profile mode: the scripts' process functions are switched off and called from here, timed. ---

func _take_over(node: Variant) -> void:
	if not is_instance_valid(node):
		return
	var script: Script = node.get_script()
	if script != null and script != get_script():
		if node.has_method(&"_physics_process") and node.is_physics_processing():
			node.set_physics_process(false)
			_physics_nodes.append(node)
			_sort(_physics_nodes, true)
		if node.has_method(&"_process") and node.is_processing():
			node.set_process(false)
			_process_nodes.append(node)
			_sort(_process_nodes, false)
	for child: Node in node.get_children():
		_take_over(child)


func _sort(nodes: Array[Node], physics: bool) -> void:
	nodes.sort_custom(func(a: Node, b: Node) -> bool:
		return (a.process_physics_priority < b.process_physics_priority) if physics else (a.process_priority < b.process_priority))


func _run_physics() -> void:
	_call_all(_physics_nodes, &"_physics_process", 1.0 / Engine.physics_ticks_per_second, "phys ")


func _run_process() -> void:
	_call_all(_process_nodes, &"_process", root.get_process_delta_time(), "proc ")


func _call_all(nodes: Array[Node], method: StringName, delta: float, prefix: String) -> void:
	for i: int in range(nodes.size() - 1, -1, -1):
		if not is_instance_valid(nodes[i]):
			nodes.remove_at(i)
	for node: Node in nodes.duplicate():
		if not is_instance_valid(node) or not node.is_inside_tree() or not node.can_process():
			continue
		var name: String = prefix + (node.get_script() as Script).resource_path.get_file()
		var started: int = Time.get_ticks_usec()
		if node is UnitRegistry and method == &"_physics_process":
			_unit_loop(node as UnitRegistry, delta)
		else:
			node.call(method, delta)
		_add(name, Time.get_ticks_usec() - started)


func _add(key: String, usec: int) -> void:
	if not _recording:
		return
	var row: Array = _cost.get(key, [0, 0])
	row[0] += usec
	row[1] = maxi(row[1], usec)
	_cost[key] = row


## A copy of `UnitRegistry._physics_process` and `Unit.think` with each part timed; keep it in step with them.
func _unit_loop(registry: UnitRegistry, delta: float) -> void:
	var sums: Dictionary = {}
	var t: int = Time.get_ticks_usec()
	registry.get("_hash").rebuild(registry.get("_units"))
	t = _lap(sums, "unit.hash", t)
	_unit_tick += 1
	for unit: Unit in registry.get("_units"):
		if not unit.alive:
			continue
		if unit.full_rate or (unit.id & 1) == (_unit_tick & 1):
			var dt: float = delta if unit.full_rate else delta * 2.0
			t = Time.get_ticks_usec()
			if unit.carryall != null:
				unit.carryall.step(dt)
			if unit.explorer != null:
				unit.explorer.step(dt)
			if unit.landing != null:
				unit.landing.step(dt)
				if unit.explorer != null and unit.landing.phase == Landing.Phase.NONE:
					unit.landing = null
			if unit.ability != null:
				unit.ability.step(dt)
			t = _lap(sums, "unit.extras", t)
			unit.targeting.step(dt)
			t = _lap(sums, "unit.targeting." + _kind(unit), t)
			unit.movement.decide(dt)
			t = _lap(sums, "unit.decide." + _kind(unit), t)
			var fires: bool = true
			if unit.jetpack != null and unit.movement.flight == null:
				unit.jetpack.step(dt, unit.movement.flat_velocity())
				if unit.jetpack.afterburning():
					unit.weapon.cool(dt)
					fires = false
			if fires:
				unit.weapon.step(dt)
			t = _lap(sums, "unit.weapon", t)
		t = Time.get_ticks_usec()
		unit.movement.integrate(delta)
		t = _lap(sums, "unit.integrate." + _kind(unit), t)
	for key: String in sums:
		_add(key, sums[key])


func _kind(unit: Unit) -> String:
	return "air" if unit.stats.flying else "ground"


func _lap(sums: Dictionary, key: String, since: int) -> int:
	var now: int = Time.get_ticks_usec()
	sums[key] = int(sums.get(key, 0)) + now - since
	return now


## Mean milliseconds per sample (tick headless, frame rendered) and the worst single call, costliest first.
func _print_costs(samples: int) -> void:
	if not _profile:
		return
	var keys: Array = _cost.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return _cost[a][0] > _cost[b][0])
	for key: String in keys:
		var mean: float = _cost[key][0] / 1000.0 / samples
		if mean >= 0.03 or _cost[key][1] >= 4000:
			print("STRESS   %-42s mean=%.3f max=%.2f" % [key, mean, _cost[key][1] / 1000.0])
