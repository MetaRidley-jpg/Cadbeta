extends Node3D
## Skate physics test suite (docs/skate-test.md). Every case runs in its own copy of the park
## (LANE metres apart), all at the same time, on real physics ticks. Each case = a start state,
## an input script (t -> push, turn, jump) and checks on the event log.

const LANE := 200.0                     # lanes sit on a grid, 4 across: far lanes (4 km out) lost
const LANE_COLS := 4                    # float precision in the ramp collision
const SIM_TIME := 9.0

var passed := 0
var failed := 0
var cases: Array[Dictionary] = []

func _ready() -> void:
	var specs := [
		{"name": "flat_ollie", "at": Vector3(-60, 0.35, 0), "dir": Vector3.FORWARD, "speed": 3.0,
			"input": func(t, _b): return Vector3(0, 0, 1.0 if t > 0.3 and t < 0.8 else 0.0)},
		{"name": "kicker", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 1.8 else 0.0, 0, 0)},
		{"name": "gap", "at": Vector3(SkatePark.GAP_X, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 2.6 else 0.0, 0, 0)},
		{"name": "quarter", "at": Vector3(0, 0.35, SkatePark.NORTH_QP_Z + 14.0), "dir": Vector3.FORWARD, "speed": 14.0,
			"input": func(_t, _b): return Vector3.ZERO},
		{"name": "halfpipe", "at": Vector3(SkatePark.HP_X, 0.35, SkatePark.HP_Z), "dir": Vector3.RIGHT, "speed": 11.0,
			"input": func(_t, _b): return Vector3.ZERO},
		{"name": "spin180", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 5.0,
			"input": func(t, _b): return Vector3(0, 1.0 if t > 0.62 and t <= 0.62 + PI / SkateBoard.SPIN_RATE else 0.0, 1.0 if t > 0.2 and t < 0.6 else 0.0)},
		{"name": "sideways_bail", "at": Vector3(60, 3.0, 0), "dir": Vector3.RIGHT, "speed": 0.0,
			"vel": Vector3(0, 0, -8), "input": func(_t, _b): return Vector3.ZERO},
		{"name": "push_max", "at": Vector3(60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 3.0 else 0.0, 0, 0)},
		{"name": "carve", "at": Vector3(-60, 0.35, -80), "dir": Vector3.FORWARD, "speed": 8.0,
			"input": func(t, _b): return Vector3(0, 1.0 if t < 1.0 else 0.0, 0)},
		{"name": "halfpipe_twin", "at": Vector3(SkatePark.HP_X, 0.35, SkatePark.HP_Z), "dir": Vector3.RIGHT, "speed": 11.0,
			"input": func(_t, _b): return Vector3.ZERO},
		{"name": "pump_timed", "at": Vector3(SkatePark.HP_X, 0.35, SkatePark.HP_Z), "dir": Vector3.RIGHT, "speed": 11.0,
			"input": func(_t, b): return Vector3(1.0 if b.grounded and b.velocity.y < -0.3 else 0.0, 0, 0)},
		{"name": "pump_wrong", "at": Vector3(SkatePark.HP_X, 0.35, SkatePark.HP_Z), "dir": Vector3.RIGHT, "speed": 11.0,
			"input": func(_t, b): return Vector3(1.0 if b.grounded and b.velocity.y > 0.3 else 0.0, 0, 0)},
		{"name": "late_pop", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return Vector3(1.0 if t < 1.8 else 0.0, 0, 1.0 if t > 1.0 and (b.grounded or b.air_time < 0.06) and t < 3.0 else 0.0)},
		{"name": "buffer", "at": Vector3(-60, 0.35, 0), "dir": Vector3.FORWARD, "speed": 3.0,
			"input": func(t, b): return Vector3(0, 0, 1.0 if (t > 0.3 and t < 0.8) or (t > 1.0 and not b.grounded and b.air_time > 0.3 and not (b.velocity.y < 0.0 and b.global_position.y < 1.0)) else 0.0)},
		{"name": "sketchy", "at": Vector3(60, 3.0, 0), "dir": Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(40)), "speed": 0.0,
			"vel": Vector3(0, 0, -8), "input": func(_t, _b): return Vector3.ZERO},
		{"name": "air_carve", "at": Vector3(-60, 5.0, -60), "dir": Vector3.FORWARD, "speed": 8.0,
			"input": func(t, _b): return Vector3(0, 1.0 if t < 0.5 else 0.0, 0)},
	]
	for i in specs.size():
		var sp: Dictionary = specs[i]
		var lane := Node3D.new()
		lane.position = Vector3((i % LANE_COLS) * LANE, 0, (i / LANE_COLS) * LANE)
		add_child(lane)
		SkatePark.build(lane)
		var b := SkateBoard.new()
		lane.add_child(b)
		b.place(lane.position + sp.at, sp.dir, sp.speed)
		if sp.has("vel"):
			b.velocity = sp.vel
		var c := {"name": sp.name, "b": b, "input": sp.input, "t": 0.0, "lands": [], "takeoffs": [],
			"bails": 0, "peak": -INF, "min_y": INF, "max_speed": 0.0, "xs": [], "zs": [], "start": b.global_position,
			"lane": lane.position, "grounded_at_end": false, "nose0": -b.board.z, "pops": [], "vel_05": Vector3.ZERO}
		b.landed.connect(func(clean, info): c.lands.append({"clean": clean, "info": info, "t": c.t, "pos": b.global_position - lane.position}))
		b.took_off.connect(func(vert): c.takeoffs.append({"vert": vert, "t": c.t, "pos": b.global_position - lane.position}))
		b.bailed.connect(func(): c.bails += 1)
		b.popped.connect(func(late): c.pops.append({"late": late, "t": c.t, "grounded_before": b.grounded}))
		cases.append(c)
	_run.call_deferred()

func _physics_process(dt: float) -> void:
	for c in cases:
		var b: SkateBoard = c.b
		var inp: Vector3 = c.input.call(c.t, b)
		b.in_push = inp.x
		b.in_turn = inp.y
		b.in_jump = inp.z > 0.5
		c.t += dt
		c.peak = maxf(c.peak, b.global_position.y)
		if c.t > SIM_TIME - 4.0:
			c["late_peak"] = maxf(c.get("late_peak", -INF), b.global_position.y)
		c.min_y = minf(c.min_y, b.global_position.y)
		if c.t < 3.2:
			c.max_speed = maxf(c.max_speed, b.speed())
		if c.t <= 1.05:
			c["speed_1s"] = b.speed()
		if c.t <= 0.5:
			c.vel_05 = b.velocity
		c.xs.append(b.global_position.x - c.lane.x)
		c.zs.append(b.global_position.z - c.lane.z)

func _run() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().create_timer(SIM_TIME, true, true).timeout
	for c in cases:
		c.grounded_at_end = c.b.grounded
	_checks()
	print("SKATE TEST: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func _case(name: String) -> Dictionary:
	for c in cases:
		if c.name == name:
			return c
	return {}

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", what)

func _first_land(c: Dictionary) -> Dictionary:
	for l in c.lands:
		if l.info.air > 0.2:
			return l
	return {}

func _checks() -> void:
	var c := _case("flat_ollie")
	var l := _first_land(c)
	print("flat_ollie: peak %.2f m, land %s" % [c.peak - c.start.y, str(l.get("info", {}))])
	check(c.peak - c.start.y > 1.1, "a charged ollie on the flat clears 1.1 m (exaggerated)")
	check(c.peak - c.start.y < 2.6, "a flat ollie stays under 2.6 m (slightly, not wildly, exaggerated)")
	check(not l.is_empty() and l.clean, "a flat ollie lands clean")
	check(c.grounded_at_end and c.bails == 0, "after the ollie the board rolls on")

	c = _case("push_max")
	print("push_max: max speed %.2f" % c.max_speed)
	check(c.max_speed > SkateBoard.PUSH_MAX - 0.5 and c.max_speed < SkateBoard.PUSH_MAX + 0.6, "pushing tops out at PUSH_MAX on the flat")

	c = _case("kicker")
	l = _first_land(c)
	print("kicker: takeoffs %s  land %s" % [str(c.takeoffs.map(func(x): return x.pos)), str(l.get("info", {}))])
	check(not c.takeoffs.is_empty(), "the kicker launches the board")
	check(not l.is_empty() and l.info.air > 0.5, "kicker air time over 0.5 s")
	check(not l.is_empty() and l.clean, "kicker air lands clean with no input")
	check(not l.is_empty() and l.pos.z < SkatePark.KICKER.z - SkatePark.KICKER_L - 2.0, "the board lands well past the kicker lip")

	c = _case("gap")
	l = _first_land(c)
	print("gap: takeoffs %s lands %s min_y %.2f max speed %.1f peak %.2f end %s" % [str(c.takeoffs.map(func(x): return x.pos)), str(c.lands.map(func(x): return [x.pos, x.info.air, x.clean])), c.min_y, c.max_speed, c.peak, str(c.b.global_position)])
	var land_start := SkatePark.GAP_LAUNCH_Z - SkatePark.GAP_L - SkatePark.GAP
	check(not l.is_empty() and l.pos.z < land_start + 0.2, "full push clears the gap")
	check(not l.is_empty() and l.pos.y > 0.4, "the gap landing is on the landing ramp, not the floor")
	check(not l.is_empty() and l.clean, "the gap landing is clean")
	check(c.min_y > 0.2, "the board never drops into the gap")

	c = _case("quarter")
	var vert_t: Array = c.takeoffs.filter(func(x): return x.vert)
	l = _first_land(c)
	print("quarter: peak %.2f (lip %.2f) takeoffs %d vert %d land %s" % [c.peak, SkatePark.QP_R * (1.0 - cos(deg_to_rad(SkatePark.QP_DEG))), c.takeoffs.size(), vert_t.size(), str(l.get("info", {}))])
	check(vert_t.size() >= 1, "the quarter pipe gives a VERT air")
	check(c.peak > SkatePark.QP_R * (1.0 - cos(deg_to_rad(SkatePark.QP_DEG))) + 0.5, "vert air clears the lip by 0.5 m")
	check(not l.is_empty() and l.clean, "vert air lands back on the ramp clean")
	check(c.zs[-1] > SkatePark.NORTH_QP_Z + 6.0 and c.grounded_at_end, "after the vert air the board rides back out (fakie)")
	check(c.bails == 0, "no bail on the quarter pipe")

	c = _case("halfpipe")
	var crossings := 0
	for i in range(1, c.xs.size()):
		if signf(c.xs[i] - SkatePark.HP_X) != signf(c.xs[i - 1] - SkatePark.HP_X):
			crossings += 1
	print("halfpipe: crossings %d, bails %d, peak %.2f, x range %.1f..%.1f" % [crossings, c.bails, c.peak, c.xs.min(), c.xs.max()])
	check(crossings >= 3, "the half pipe swings the board back and forth (3+ crossings)")
	check(c.bails == 0, "no bail in the half pipe with no input")
	check(c.xs.min() > SkatePark.HP_X - 12.0 and c.xs.max() < SkatePark.HP_X + 12.0, "the board stays inside the half pipe")

	c = _case("spin180")
	l = _first_land(c)
	print("spin180: land %s" % str(l.get("info", {})))
	check(not l.is_empty() and l.info.spin == 180, "a held spin counts as a 180")
	check(not l.is_empty() and l.clean, "a 180 lands clean (fakie)")
	check(not l.is_empty() and l.info.grade != "SKETCHY", "air line control does not spoil a full-input spin (board turns with the line)")
	check(c.b.fakie or c.b.speed() < 0.5, "after a 180 the board rolls fakie")

	c = _case("sideways_bail")
	print("sideways_bail: bails %d, lands %s" % [c.bails, str(c.lands.map(func(x): return x.clean))])
	check(c.bails == 1, "landing 90 deg sideways is a bail")
	check(c.grounded_at_end and c.b.bail_t <= 0.0, "after the bail the board is back up and grounded")

	var twin := _case("halfpipe_twin")
	print("halfpipe_twin: end x %.3f vs %.3f" % [twin.xs[-1], _case("halfpipe").xs[-1]])
	check(absf(twin.xs[-1] - _case("halfpipe").xs[-1]) < 0.05, "the same run in another lane ends in the same place (no position-dependent physics)")
	var hp_peak: float = _case("halfpipe").late_peak
	c = _case("pump_timed")
	print("pump_timed: late peak %.2f vs no input %.2f" % [c.late_peak, hp_peak])
	check(c.late_peak > hp_peak + 0.5, "pumping on the way down builds height in the half pipe")
	c = _case("pump_wrong")
	print("pump_wrong: late peak %.2f vs no input %.2f" % [c.late_peak, hp_peak])
	check(c.late_peak < hp_peak + 0.25, "holding push on the way UP adds ~nothing (pump needs timing; 1 frame of flat push at the ramp foot)")

	var kick_peak: float = _case("kicker").peak
	c = _case("late_pop")
	print("late_pop: pops %s peak %.2f vs kicker %.2f" % [str(c.pops), c.peak, kick_peak])
	check(c.pops.size() >= 1 and c.pops[0].late, "releasing just after the lip = a late (coyote) pop")
	check(c.peak > kick_peak + 0.8, "a late pop off the kicker goes higher than no pop")

	c = _case("buffer")
	print("buffer: pops %s lands %s" % [str(c.pops), str(c.lands.map(func(x): return [x.t, x.info.grade]))])
	check(c.pops.size() >= 2, "an early release before the landing pops on the landing (buffer)")

	c = _case("sketchy")
	l = _first_land(c)
	print("sketchy: land %s speed after %.2f" % [str(l.get("info", {})), c.b.speed()])
	check(not l.is_empty() and l.clean and l.info.grade == "SKETCHY", "a 40 deg off landing is clean but SKETCHY")
	check(c.b.speed() < 8.0 * SkateBoard.SKETCHY_KEEP + 0.3, "SKETCHY costs speed")
	check(_case("flat_ollie").lands.any(func(x): return x.info.grade == "PERFECT"), "a straight flat ollie lands PERFECT")

	c = _case("air_carve")
	var h0: Vector3 = Vector3(c.vel_05.x, 0, c.vel_05.z)
	var turned_air := rad_to_deg(Vector3.FORWARD.angle_to(h0))
	print("air_carve: line bent %.1f deg" % turned_air)
	check(turned_air > 10.0 and turned_air < 40.0, "turn in the air bends the line 10-40 deg in 0.5 s")

	var far := 0.0
	for cc in cases:
		var bb: SkateBoard = cc.b
		far = maxf(far, bb.render_pos().distance_to(bb.global_position))
	print("render offset max %.3f" % far)
	check(far < 0.6, "the drawn skater stays within one tick of the body (interpolation)")
	check((_case("kicker").b as SkateBoard).get_node("Visual").top_level, "the visual is top level (drawn interpolated)")

	c = _case("carve")
	var nose: Vector3 = -(c.b as SkateBoard).board.z
	var turned := rad_to_deg(c.nose0.signed_angle_to(nose, Vector3.UP))
	print("carve: turned %.1f deg, speed after 1 s %.2f" % [turned, c.speed_1s])
	check(turned < -90.0 and turned > -180.0, "one second of right carve turns 90-180 deg to the right")
	check(c.speed_1s > 7.0, "a 1 s carve keeps most of the speed (8 -> over 7 m/s)")
