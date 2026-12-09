class_name SkateCircuit
extends SkateTrack
## THE CIRCUIT: a skate TEST MAP built from a study of 6 race courses (T 2026-12-09: "look at metal
## cities layout and create a mock version using shapes" -> no copy of one course; then "if youre gonna
## do that study multiple courses and create one test map"). docs/course-study.md has the study.
## Our own layout. It applies the 7 PATTERNS of the study, not any course's shape:
##   P1 LONG + THIN       an out leg and a back leg ~90 m apart, joined by a hairpin and a west loop
##   P2 ROOMS             THE PLAZA: the road widens to PLAZA_W for 80 m (a choice room) ...
##   P3 SPLIT LANES       ... a rail lane each side, the kicker in the middle; THE CLIMB + SOUTH RUN have rail lines
##   P4 SIGNED HAIRPIN    THE HAIRPIN (R 26 m: under SkateCourse.TURN_R = a sign + chevrons)
##   P5 CROSS OVER        THE BRIDGE crosses over the START straight
##   P6 DROP              THE BRIDGE ends at a LEDGE 12 m up; the road goes on below (a pop = a set arc)
##   P7 TECHNICAL BLOCK   THE BLOCKS: 4 right angles (R 30 m) in a row
## Rhythm (study: an air every 10-15 s, one calm stretch, one signed turn a lap): the trick spots sit
## ~300-400 m apart; THE TUBE is the calm stretch before THE DROP.
## Geometry: one open polyline (PLAN, a turtle), 1 m points, ground at ROAD_Y. It starts on the ground
## UNDER the ledge and ends at the ledge, so the whole lap is ONE road slab (no seams).
## Reuses SkateTrack's road sweep, kerbs, materials. World scale K (SkateTrack.K 3).

const PLAZA_W := 44.0                   # THE PLAZA width (the road is ROAD_W 16)
const PLAZA_L := 80.0
const LEDGE_H := 12.0                   # THE CLIMB / TUBE / BRIDGE height
const TUBE_L := 100.0                   # the tunnel over the high back leg (m)
const TUBE_H := 9.0                     # inside height (an ollie at K 3 peaks ~5 m)
const TUBE_IN := 55.0                   # the tube starts this far past THE TUBE mark (clear of THE KICK's arc)
const DROP_VY := 14.0                   # THE DROP: a pop at the ledge = a set arc (up m/s) ...
const DROP_H := [26.0, 30.0]            # ... and along (m/s, clamped): lands on the straight below at any speed
const PLAN_STEP := 1.0                  # point spacing (m)

## The turtle. s = straight (m), a = arc radius + deg (+ = right), to_x / to_z = straight until the
## coordinate is reached, y = height at the END of the piece (smoothstep), mark = a named spot here.
const PLAN := [
	{"mark": "THE DROP"},
	{"s": 90.0},
	{"a": 40.0, "deg": -90.0},
	{"mark": "SOUTH RUN"},
	{"to_z": 40.0},
	{"a": 40.0, "deg": -90.0},
	{"to_x": -40.0},
	{"a": 40.0, "deg": -90.0},
	{"to_z": 0.0},
	{"mark": "START"},
	{"s": 10.0},
	{"mark": "THE HUMP"},
	{"s": HUMP_L * 0.5, "y": HUMP_H},
	{"s": HUMP_L * 0.5, "y": 0.0},
	{"s": 140.0 - 10.0 - HUMP_L},
	{"mark": "THE PLAZA"},
	{"s": PLAZA_L},
	{"mark": "THE RUNWAY"},
	{"s": RUNWAY_L},
	{"mark": "THE S"},
	{"a": 60.0, "deg": 45.0},
	{"a": 60.0, "deg": -45.0},
	{"s": S_OUT},
	{"mark": "THE BLOCKS"},
	{"a": 30.0, "deg": -90.0},
	{"s": 10.0},
	{"a": 30.0, "deg": 90.0},
	{"s": 10.0},
	{"a": 30.0, "deg": 90.0},
	{"s": 10.0},
	{"a": 30.0, "deg": -90.0},
	{"s": 20.0},
	{"mark": "THE HAIRPIN"},
	{"a": 26.0, "deg": 180.0},
	{"mark": "THE KICK"},
	{"s": 60.0},
	{"mark": "THE CLIMB"},
	{"s": 120.0, "y": LEDGE_H},
	{"mark": "THE TUBE"},
	{"to_z": -150.0},
	{"a": 40.0, "deg": 90.0},
	{"mark": "THE BRIDGE"},
	{"to_x": -40.0},
	{"mark": "THE LEDGE"},
]
## Trick kit, by [mark, metres past it, side (m right of centre)].
## A kicker air at K 3 flies 100-130 m and its arc is SET (no steering): every kicker sits on the road
## centre with KICK_RUNOUT m+ of STRAIGHT road after its lip (the demo's first lap landed a kicker 18 m
## after the hairpin beside the climb: the board was not lined up yet).
const C_KICKERS := [["THE PLAZA", 8.0, 0.0], ["THE KICK", 40.0, 0.0]]
const C_KICK_VY := 24.0                 # KICKER LAUNCH (2026-12-09): a pop off a circuit kicker = a SET arc: up (m/s) ...
const C_KICK_H := [20.0, 24.0]          # ... along (m/s, clamped): ~18 m up, ~70 m long at ANY speed (at 31 m/s cruise a
										# free pop flew 5.4 s, 40 m up, and a held spin bent it 29 m off the road). No ROLL CAP
										# here: a capped no-pop roll-off clipped the start of THE CLIMB and was knocked 48 m off.
const KICK_RUNOUT := 120.0
const RAILS := [["PLAZA RAIL L", "THE PLAZA", 6.0, 74.0, -14.0], ["PLAZA RAIL R", "THE PLAZA", 6.0, 74.0, 14.0],
		["CLIMB RAIL", "THE CLIMB", 4.0, 116.0, 5.5], ["SOUTH RAIL", "SOUTH RUN", 10.0, 90.0, -5.5],
		["S RAIL", "THE S", 6.0, 92.0, -5.5]]   # name, mark, from, to, side
## ENHANCE (T 2026-12-09: "Enhance the course" -> "More to do"): the demo lap had 4 airs in 58 s and
## 17 s of nothing from THE S to THE KICK; the back half had ~13 s. Three new things to do:
##   S RAIL      a curved rail along the left of THE S (a grind between the plaza air and THE BLOCKS);
##               S_OUT m of straight after it (the rail exit flew into the first block corner)
##   SOUTH PIPE  SOUTH RUN is a half-pipe channel (a wall each side) + SOUTH RAIL: one wall alone threw a
##               board that came down it across the road and off the far side at 31 m/s
##   THE HUMP    a smooth hump on the START straight: ridden at cruise, an air ONLY on a boost (a crest gate;
##               on the 80 m back straight a boost air flew past its end)
const SOUTH_WALL := ["SOUTH RUN", 10.0, 100.0]  # mark, from, to (m): the pipe walls
const S_OUT := 70.0                     # straight between THE S and THE BLOCKS (a rail exit at 34 m/s flies ~50 m)
const HUMP_H := 1.2                     # THE HUMP height (m): smoothstep crest R = L^2 / (6 H) = 222 m: v^2/R 13.6 < g at CHAIN_MAX
const HUMP_L := 80.0                    # its length (m, up + down)
const HUMP_FLY := 36.0                  # an air over its top only above this (m/s: cruise is 31, a boost adds 8)
const HUMP_VY := 2.0                    # up speed = (speed - HUMP_FLY) x this: 40 m/s = 8 m/s up, ~1 s air
const HUMP_VY_MAX := 8.0                # ... never more (m/s): a boost CHAIN at 53 m/s threw the demo 79 m up
const RUNWAY_L := 60.0                  # straight after THE PLAZA: the plaza kicker's landing
## Spawn spots: [mark, metres past it, speed]. Never inside a ramp.
const C_SPOTS := [["START", 0.0, 0.0], ["THE PLAZA", -25.0, 22.0], ["THE BLOCKS", -10.0, 22.0], ["THE HAIRPIN", -30.0, 22.0],
		["THE CLIMB", 0.0, 24.0], ["THE TUBE", 20.0, 26.0], ["THE BRIDGE", 0.0, 26.0], ["SOUTH RUN", 0.0, 24.0]]
## Bit arcs (SkateCourse): [mark, metres past it, side].
const C_ARCS := [["START", 60.0, 1.0], ["THE S", 40.0, 1.0], ["THE BLOCKS", 70.0, -1.0], ["THE TUBE", 90.0, -1.0], ["THE DROP", 60.0, 1.0]]
const C_SECTIONS := ["THE PLAZA", "THE BLOCKS", "THE HAIRPIN", "THE CLIMB", "THE TUBE", "THE BRIDGE"]

static var _plan_cache := {}

## The plan as {pts (1 m), marks {name: index}}.
static func plan() -> Dictionary:
	if not _plan_cache.is_empty():
		return _plan_cache
	var pts := PackedVector3Array()
	var marks := {}
	var p := Vector3(-30.0, ROAD_Y, -110.0)
	var h := Vector3.LEFT                          # heading west (under THE LEDGE)
	pts.append(p)
	for c in PLAN:
		if c.has("mark"):
			marks[c.mark] = pts.size() - 1
			continue
		var y0 := p.y
		var y1: float = ROAD_Y + c.get("y", p.y - ROAD_Y)
		var length := 0.0
		if c.has("s"):
			length = c.s
		elif c.has("to_x"):
			length = (c.to_x - p.x) / h.x
		elif c.has("to_z"):
			length = (c.to_z - p.z) / h.z
		elif c.has("a"):
			length = deg_to_rad(absf(c.deg)) * c.a
		var n := maxi(1, int(roundf(length / PLAN_STEP)))
		if c.has("a"):
			var sgn := signf(c.deg)
			var right := h.cross(Vector3.UP)
			var ctr: Vector3 = p + right * sgn * c.a
			var d_ang := -sgn * deg_to_rad(absf(c.deg)) / n
			for i in n:
				var off: Vector3 = (p - ctr).rotated(Vector3.UP, d_ang)
				h = h.rotated(Vector3.UP, d_ang)
				p = ctr + off
				p.y = lerpf(y0, y1, smoothstep(0.0, 1.0, float(i + 1) / n))
				pts.append(p)
		else:
			var step := length / n
			for i in n:
				p += h * step
				p.y = lerpf(y0, y1, smoothstep(0.0, 1.0, float(i + 1) / n))
				pts.append(p)
	_plan_cache = {"pts": pts, "marks": marks}
	return _plan_cache

## The plan index `m` metres past a mark (negative = before it).
static func at(mark: String, m := 0.0) -> int:
	var pl := plan()
	var pts: PackedVector3Array = pl.pts
	return clampi(int(pl.marks[mark]) + int(roundf(m / PLAN_STEP)), 0, pts.size() - 1)

static func pos(i: int) -> Vector3:
	return (plan().pts as PackedVector3Array)[i]

## The heading at plan index i (horizontal, unit).
static func dir(i: int) -> Vector3:
	var pts: PackedVector3Array = plan().pts
	var a := pts[maxi(i - 1, 0)]
	var b := pts[mini(i + 1, pts.size() - 1)]
	return Vector3(b.x - a.x, 0, b.z - a.z).normalized()

## A ride route: plan indices i0 .. i1 (i1 < i0 = wrap past THE LEDGE onto the road below).
static func route_idx(i0: int, i1: int) -> PackedVector3Array:
	var pts: PackedVector3Array = plan().pts
	if i1 >= i0:
		return pts.slice(i0, i1 + 1)
	var out := pts.slice(i0)
	out.append_array(pts.slice(0, i1 + 1))
	return out

## The whole lap from START (the demo).
static func lap_route() -> PackedVector3Array:
	return route_idx(at("START"), at("START") - 1)

## Builds the map under `parent`. Same layout keys as SkateTrack.build, plus "course" (SkateCourse spec)
## and "kickers" (lip points, for demos + tests).
static func build_circuit(parent: Node3D, with_bg := true) -> Dictionary:
	var tr := SkateCircuit.new()
	tr.name = "Circuit"
	parent.add_child(tr)
	return tr._build_circuit(with_bg)

func _build_circuit(with_bg: bool) -> Dictionary:
	var pts: PackedVector3Array = plan().pts
	var layout := {"rails": [], "pads": [], "launchers": [], "crests": [], "spots": [], "paths": {"main": pts}, "doors": [], "kickers": []}
	var tiles := _tiles(Color(0.34, 0.36, 0.44), Color(0.3, 0.32, 0.39), Color(0.2, 0.21, 0.27), 0.0625)
	var floor_box := CSGBox3D.new()
	floor_box.size = Vector3(520, 1, 760)
	floor_box.position = Vector3(-30, -0.5, -220)
	floor_box.use_collision = true
	floor_box.material = tiles
	add_child(floor_box)
	var kerb := _stripes(Color(0.95, 0.95, 0.92), Color(0.9, 0.2, 0.25), 0.25)
	_road(pts, false, 0.0, SkatePark._checker(Color(0.86, 0.86, 0.9), Color(0.62, 0.64, 0.74), 0.125), kerb)
	# P2 THE PLAZA: a wide slab, coplanar with the road (drawn 1 cm under it)
	var plaza := pts.slice(at("THE PLAZA", -4.0), at("THE PLAZA", PLAZA_L + 4.0) + 1)
	_road(plaza, false, -0.01, _tiles(Color(0.25, 0.72, 0.6), Color(0.2, 0.62, 0.52), Color(0.1, 0.3, 0.27), 0.125), kerb, PLAZA_W)
	# trick kit
	var orange := SkatePark._checker(Color(0.93, 0.55, 0.2), Color(0.85, 0.47, 0.16), 0.25)
	for kp in C_KICKERS:
		var i := at(kp[0], kp[1])
		var d := dir(i)
		var foot: Vector3 = pos(i) + d.cross(Vector3.UP) * kp[2]
		SkatePark._ramp(self, SkatePark._kicker(KICK_L, KICK_H), 3.0 * K, foot - Vector3.UP * 0.02, d, orange)
		layout.kickers.append({"lip": foot + d * KICK_L + Vector3.UP * KICK_H, "foot": foot, "dir": d})
		var kc := foot + d * (KICK_L + 1.0)
		var kext := (d * 8.0).abs() + (d.cross(Vector3.UP) * (1.5 * K + 1.0)).abs()
		layout.launchers.append({"aabb": AABB(Vector3(kc.x - kext.x, kc.y - 0.5, kc.z - kext.z), Vector3(kext.x * 2.0, KICK_H + 5.0, kext.z * 2.0)),
				"dir": d, "vy": C_KICK_VY, "vy_max": C_KICK_VY, "h_min": C_KICK_H[0], "h_max": C_KICK_H[1]})
	var steel := SkatePark._flat(Color(0.98, 0.84, 0.3))
	for rr in RAILS:
		var rp: Array = []
		for i in range(at(rr[1], rr[2]), at(rr[1], rr[3]) + 1, 3):
			rp.append(pos(i) + dir(i).cross(Vector3.UP) * rr[4] + Vector3.UP * RAIL_H)
		SkatePark._rail(self, layout, rr[0], rp, steel)
	# P6 THE LEDGE: a pop near the lip = one set arc over the drop (the board's LAUNCH zone)
	var li := at("THE LEDGE")
	var ld := dir(li)
	var lc := pos(li) - ld * 6.0
	var lext := (ld * 7.0).abs() + (ld.cross(Vector3.UP) * (ROAD_W * 0.5 + 1.0)).abs()
	layout.launchers.append({"aabb": AABB(Vector3(lc.x - lext.x, lc.y - 0.5, lc.z - lext.z), Vector3(lext.x * 2.0, 5.0, lext.z * 2.0)),
			"dir": ld, "vy": DROP_VY, "h_min": DROP_H[0], "h_max": DROP_H[1]})
	_ledge_lip(pos(li), ld)
	# SOUTH PIPE: a quarter-pipe on each edge of SOUTH RUN (straight): ride up = a wall air, it comes back in
	var w0 := at(SOUTH_WALL[0], SOUTH_WALL[1])
	var w1 := at(SOUTH_WALL[0], SOUTH_WALL[2])
	var wr := dir(w0).cross(Vector3.UP)
	var plum := SkatePark._checker(Color(0.55, 0.3, 0.7), Color(0.45, 0.22, 0.6), 0.25)
	for ws in [1.0, -1.0]:
		var wc: Vector3 = (pos(w0) + pos(w1)) * 0.5 + wr * ws * ROAD_W * 0.5
		SkatePark._ramp(self, SkatePark._quarter(PIPE_R, PIPE_DEG, 2.0), pos(w0).distance_to(pos(w1)), Vector3(wc.x, ROAD_Y - 0.02, wc.z), wr * ws, plum)
	# THE HUMP: the crest gate (no air at cruise: GROUND LOCK + the gate; a boost = a set pop up)
	var hc := pos(at("THE HUMP", HUMP_L * 0.5))
	var hd := dir(at("THE HUMP", HUMP_L * 0.5))
	var hext := (hd * 1.5).abs() + (hd.cross(Vector3.UP) * (ROAD_W * 0.5 + 1.0)).abs()
	layout.crests.append({"aabb": AABB(Vector3(hc.x - hext.x, hc.y - 0.5, hc.z - hext.z), Vector3(hext.x * 2.0, 3.0, hext.z * 2.0)),
			"v_min": HUMP_FLY, "vy_k": HUMP_VY, "vy_max": HUMP_VY_MAX})
	# pillars under the high road: at its centre line, never on a ground road
	var ground := PackedVector3Array()
	for q in pts:
		if q.y < 1.0:
			ground.append(q)
	var pillar := _stripes(Color(0.98, 0.8, 0.2), Color(0.15, 0.15, 0.2), 0.5)
	for i in range(0, pts.size(), 8):
		var top := pts[i].y - ROAD_T
		if top < 1.2 or off_line(pts[i], ground) < ROAD_W * 0.5 + 2.0:
			continue
		var pb := CSGBox3D.new()
		pb.size = Vector3(1.6, top, 1.6)
		pb.position = Vector3(pts[i].x, top * 0.5, pts[i].z)
		pb.use_collision = true
		pb.material = pillar
		add_child(pb)
	_tube(pts, at("THE TUBE", TUBE_IN), at("THE TUBE", TUBE_IN + TUBE_L))
	_gate(pos(at("START", 2.0)), dir(at("START", 2.0)))
	if with_bg:
		_background()
		for b in bg:                                 # SkateTrack's cubes ring the origin: move them round
			var nd: Node3D = b.node                  # this map's centre, further out (no road inside a cube)
			nd.position = Vector3(nd.position.x * 1.25 - 30.0, nd.position.y + 20.0, nd.position.z * 1.25 - 220.0)
	for sp in C_SPOTS:
		var i := at(sp[0], sp[1])
		layout.spots.append({"name": sp[0], "pos": pos(i) + Vector3.UP * 0.35, "dir": dir(i), "speed": sp[2]})
	layout.course = course_spec()
	return layout

## SkateCourse spec: section entries + bit arcs, from the plan (SkateCourse.setup reads it).
static func course_spec() -> Dictionary:
	var secs := []
	for nm in C_SECTIONS:
		var i := at(nm)
		secs.append({"name": nm, "pos": pos(i), "dir": dir(i)})
	var arcs := []
	for a in C_ARCS:
		var bits := []
		for k in SkateCourse.ARC_N:
			var f := float(k) / (SkateCourse.ARC_N - 1)
			var i := at(a[0], a[1] + (f - 0.5) * SkateCourse.ARC_LEN)
			var off: float = a[2] * cos(f * PI) * SkateCourse.ARC_SWING * ROAD_W
			bits.append(pos(i) + dir(i).cross(Vector3.UP) * off + Vector3.UP * SkateCourse.BIT_H)
		arcs.append(bits)
	return {"sections": secs, "arcs": arcs}

## THE TUBE: two walls + a roof over the high road from plan index i0 to i1 (collide: a wall keeps you in).
func _tube(pts: PackedVector3Array, i0: int, i1: int) -> void:
	var mat := _stripes(Color(0.2, 0.22, 0.32), Color(0.35, 0.85, 0.95), 0.25)
	var roof := _tiles(Color(0.16, 0.17, 0.25), Color(0.13, 0.14, 0.2), Color(0.35, 0.85, 0.95), 0.125)
	var a := pts[i0]
	var b := pts[i1]
	var mid := (a + b) * 0.5
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var l := d.length()
	var yaw := atan2(d.x, d.z)
	for s in [-1.0, 1.0]:
		var w := CSGBox3D.new()
		w.size = Vector3(1.0, TUBE_H, l)
		w.rotation = Vector3(0, yaw, 0)
		w.position = mid + Basis(Vector3.UP, yaw) * Vector3(s * (ROAD_W * 0.5 + 0.5), TUBE_H * 0.5, 0)
		w.use_collision = true
		w.material = mat
		add_child(w)
	var r := CSGBox3D.new()
	r.size = Vector3(ROAD_W + 2.0, 1.0, l)
	r.rotation = Vector3(0, yaw, 0)
	r.position = mid + Vector3.UP * (TUBE_H + 0.5)
	r.use_collision = true
	r.material = roof
	add_child(r)

## A striped lip board across the ledge end (look only: you see where the road stops).
func _ledge_lip(p: Vector3, d: Vector3) -> void:
	var lip := CSGBox3D.new()
	lip.size = Vector3(ROAD_W, 0.8, 1.2)
	lip.rotation = Vector3(0, atan2(d.x, d.z), 0)
	lip.position = p + Vector3.DOWN * (ROAD_T + 0.4)
	lip.material = _stripes(Color(0.98, 0.8, 0.2), Color(0.15, 0.15, 0.2), 0.25)
	add_child(lip)

## The START gate: 2 posts + a checker bar (look only, no collision).
func _gate(p: Vector3, d: Vector3) -> void:
	var right := d.cross(Vector3.UP)
	var mat := SkatePark._checker(Color(0.98, 0.98, 0.95), Color(0.1, 0.1, 0.14), 0.25)
	for s in [-1.0, 1.0]:
		var post := CSGBox3D.new()
		post.size = Vector3(1.2, 14.0, 1.2)
		post.position = p + right * s * (ROAD_W * 0.5 + 1.5) + Vector3.UP * 7.0
		post.material = mat
		add_child(post)
	var bar := CSGBox3D.new()
	bar.size = Vector3(ROAD_W + 4.2, 2.0, 1.2)
	bar.rotation = Vector3(0, atan2(d.x, d.z), 0)
	bar.position = p + Vector3.UP * 13.0
	bar.material = mat
	add_child(bar)

## Autopilot for a route with STACKED parts (THE BRIDGE over START): it keeps a progress index in
## `st` and only looks a little ahead of it (SkateTrack.steer searches the whole route = it can grab
## the road 12 m above or below).
static func steer_seq(b: SkateBoard, pts: PackedVector3Array, origin: Vector3, st: Dictionary, side := 0.0, look := 10) -> float:
	var p := b.global_position - origin
	var i0: int = st.get("i", 0)
	var span := 60
	if i0 >= pts.size() - 3 and b.grounded and (absf(p.y - pts[i0].y) > 4.0 or p.distance_to(pts[0]) < 12.0):
		i0 = 0                                        # LAP WRAP: at the end, back at the route start (a lap route) or
		span = 200                                    # down on the road below THE LEDGE (the drop lands ~60 m out)
	var best := i0
	var bd := INF
	for i in range(maxi(i0 - 5, 0), mini(i0 + span, pts.size())):
		var d := Vector3(pts[i].x - p.x, (pts[i].y - p.y) * 0.5, pts[i].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = i
	st.i = best
	if not b.grounded and not b.grinding:
		return 0.0
	var j := mini(best, pts.size() - 2)
	while j < mini(best + look, pts.size() - 2):      # never look across a JUMP in the route (THE LEDGE:
		if pts[j + 1].distance_to(pts[j]) > 3.0:      # the next point is the road 12 m below and 10 m
			break                                     # BACK): aim straight off the lip instead
		j += 1
	if j < pts.size() - 1 and pts[j + 1].distance_to(pts[j]) > 3.0:
		j = maxi(j - 1, 0)
	var tg := Vector3(pts[j + 1].x - pts[j].x, 0, pts[j + 1].z - pts[j].z).normalized()
	var aim := Vector3(pts[j].x, 0, pts[j].z) + tg.cross(Vector3.UP) * side - Vector3(p.x, 0, p.z)
	var h := Vector3(b.velocity.x, 0, b.velocity.z)
	if h.length() < 1.0:
		h = -b.board.z
		h.y = 0.0
	if aim.length() < 0.1 or h.length() < 0.01:
		return 0.0
	return clampf(-h.signed_angle_to(aim, Vector3.UP) * 2.5, -1.0, 1.0)
