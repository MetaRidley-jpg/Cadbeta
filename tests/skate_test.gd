extends Node3D
## Skate physics test suite (docs/skate-test.md). Every case runs in its own copy of the park
## (LANE metres apart), all at the same time, on real physics ticks. Each case = a start state,
## an input script (t -> push, turn, jump) and checks on the event log.

const LANE := 400.0
const SIM_TIME := 9.0

var passed := 0
var failed := 0
var cases: Array[Dictionary] = []

func _ready() -> void:
	var specs := [
		{"name": "flat_ollie", "at": Vector3(-60, 0.35, 0), "dir": Vector3.FORWARD, "speed": 3.0,
			"input": func(t): return Vector3(0, 0, 1.0 if t > 0.3 and t < 0.8 else 0.0)},
		{"name": "kicker", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t): return Vector3(1.0 if t < 1.8 else 0.0, 0, 0)},
		{"name": "gap", "at": Vector3(SkatePark.GAP_X, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t): return Vector3(1.0 if t < 2.6 else 0.0, 0, 0)},
		{"name": "quarter", "at": Vector3(0, 0.35, SkatePark.NORTH_QP_Z + 14.0), "dir": Vector3.FORWARD, "speed": 14.0,
			"input": func(_t): return Vector3.ZERO},
		{"name": "halfpipe", "at": Vector3(SkatePark.HP_X, 0.35, SkatePark.HP_Z), "dir": Vector3.RIGHT, "speed": 11.0,
			"input": func(_t): return Vector3.ZERO},
		{"name": "spin180", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 5.0,
			"input": func(t): return Vector3(0, 1.0 if t > 0.62 and t <= 0.62 + PI / SkateBoard.SPIN_RATE else 0.0, 1.0 if t > 0.2 and t < 0.6 else 0.0)},
		{"name": "sideways_bail", "at": Vector3(60, 3.0, 0), "dir": Vector3.RIGHT, "speed": 0.0,
			"vel": Vector3(0, 0, -8), "input": func(_t): return Vector3.ZERO},
		{"name": "push_max", "at": Vector3(60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t): return Vector3(1.0 if t < 3.0 else 0.0, 0, 0)},
		{"name": "carve", "at": Vector3(-60, 0.35, -80), "dir": Vector3.FORWARD, "speed": 8.0,
			"input": func(t): return Vector3(0, 1.0 if t < 1.0 else 0.0, 0)},
	]
	for i in specs.size():
		var sp: Dictionary = specs[i]
		var lane := Node3D.new()
		lane.position = Vector3(i * LANE, 0, 0)
		add_child(lane)
		SkatePark.build(lane)
		var b := SkateBoard.new()
		lane.add_child(b)
		b.place(lane.position + sp.at, sp.dir, sp.speed)
		if sp.has("vel"):
			b.velocity = sp.vel
		var c := {"name": sp.name, "b": b, "input": sp.input, "t": 0.0, "lands": [], "takeoffs": [],
			"bails": 0, "peak": -INF, "min_y": INF, "max_speed": 0.0, "xs": [], "zs": [], "start": b.global_position,
			"lane": lane.position, "grounded_at_end": false, "nose0": -b.board.z}
		b.landed.connect(func(clean, info): c.lands.append({"clean": clean, "info": info, "t": c.t, "pos": b.global_position}))
		b.took_off.connect(func(vert): c.takeoffs.append({"vert": vert, "t": c.t, "pos": b.global_position}))
		b.bailed.connect(func(): c.bails += 1)
		cases.append(c)
	_run.call_deferred()

func _physics_process(dt: float) -> void:
	for c in cases:
		var b: SkateBoard = c.b
		var inp: Vector3 = c.input.call(c.t)
		b.in_push = inp.x
		b.in_turn = inp.y
		b.in_jump = inp.z > 0.5
		c.t += dt
		c.peak = maxf(c.peak, b.global_position.y)
		c.min_y = minf(c.min_y, b.global_position.y)
		if c.t < 3.2:
			c.max_speed = maxf(c.max_speed, b.speed())
		if c.t <= 1.05:
			c["speed_1s"] = b.speed()
		c.xs.append(b.global_position.x - c.lane.x)
		c.zs.append(b.global_position.z)

func _run() -> void:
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
	check(c.b.fakie or c.b.speed() < 0.5, "after a 180 the board rolls fakie")

	c = _case("sideways_bail")
	print("sideways_bail: bails %d, lands %s" % [c.bails, str(c.lands.map(func(x): return x.clean))])
	check(c.bails == 1, "landing 90 deg sideways is a bail")
	check(c.grounded_at_end and c.b.bail_t <= 0.0, "after the bail the board is back up and grounded")

	c = _case("carve")
	var nose: Vector3 = -(c.b as SkateBoard).board.z
	var turned := rad_to_deg(c.nose0.signed_angle_to(nose, Vector3.UP))
	print("carve: turned %.1f deg, speed after 1 s %.2f" % [turned, c.speed_1s])
	check(turned < -90.0 and turned > -180.0, "one second of right carve turns 90-180 deg to the right")
	check(c.speed_1s > 7.0, "a 1 s carve keeps most of the speed (8 -> over 7 m/s)")
