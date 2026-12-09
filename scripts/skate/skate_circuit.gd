class_name SkateCircuit
extends SkateTrack
## THE CIRCUIT: a skate TEST MAP built from a study of 6 race courses (T 2026-12-09: "look at metal
## cities layout and create a mock version using shapes" -> no copy of one course; then "if youre gonna
## do that study multiple courses and create one test map"). docs/course-study.md has the study.
## THE LANDFORM (T 2026-12-09: "I think elevation changes is what's bothering me we need way more.
## Structure the stage cut out of a cube and oval put together instead and then use that elevated cut
## shape as a guide for the stage design following riders rules as well"): the map is ONE SOLID, a
## CUBE (THE BLOCK, a 24 m roof) fused with an OVAL DOME (32 m), and the road is CARVED into it. It
## climbs the cube's side in a cut, crosses its roof, rolls over the dome and drops off its edge.
## The land is a heightmap (2 m cells): the solid, then every road CUTS it (a bank where the land is
## higher) or FILLS it (an embankment where it is a little lower); a road high over the land = a bridge.
## Lap order (a figure 8; 8 height changes a lap, ~one every 8 s):
##   THE DROP (22 m, off the dome's edge) > THE BLOCKS > THE KICK > THE RISE (over the dome's flank, 9 m)
##   > THE TRENCH (a sunken half-pipe at -4 m, cut through the dome, UNDER the saddle road) > START
##   > THE CLIMB (a cut up into the cube, 0 > 24 m) > THE PLAZA (on the roof) > THE HAIRPIN > THE ROOF
##   (crosses the top of THE CLIMB at grade) > THE SADDLE (24 > 18 m, a bridge over THE TRENCH)
##   > THE DOME (31 m crest) > THE LEDGE
## The 7 study PATTERNS still hold: P1 long + thin (out and back legs), P2 a room (THE PLAZA), P3 split
## lanes (plaza rails + kicker, rails beside the climb, the trench and the dome), P4 ONE signed hairpin,
## P5 cross overs (THE SADDLE over THE TRENCH; THE ROOF over the top of THE CLIMB, level), P6 a drop
## (THE LEDGE), P7 a technical block (THE BLOCKS). One calm stretch: THE ROOF.
## RIDERS RULES kept: every crest holds v2/R < g at CHAIN_MAX (a smoothstep of height H over L m has
## R = L^2 / (6 H): L >= sqrt(6 H x 189)); roads that overlap are level or 12 m+ apart; a kicker has
## KICK_RUNOUT m of straight road; nothing that launches sits under a deck.
## Geometry: one open polyline (PLAN, a turtle), 1 m points, ground at ROAD_Y. It starts on the ground
## UNDER the ledge and ends at the ledge, so the whole lap is ONE road slab (no seams).
## Reuses SkateTrack's road sweep, kerbs, materials. World scale K (SkateTrack.K 3).

const PLAZA_W := 44.0                   # THE PLAZA width (the road is ROAD_W 16)
const PLAZA_L := 80.0
const RUNWAY_L := 60.0                  # straight after THE PLAZA: the plaza kicker's landing
const ROOF_H := 24.0                    # THE BLOCK's roof (the cube)
const LEDGE_H := 22.0                   # THE LEDGE: the road end over the road below
const SADDLE_Y := 18.0                  # THE SADDLE's low point (between the roof and the dome top)
const DOME_Y := 31.0                    # the road over the dome's top
const RISE_H := 6.0                     # THE RISE: along the dome's east foot (a crest gate on top)
const TRENCH_Y := -4.0                  # THE TRENCH: a sunken half-pipe (below the ground)
const CLIMB_L := 175.0                  # crest lengths (smoothstep L >= sqrt(6 H 189)): 0 > 24 m
const SADDLE_L := 90.0                  # 24 > 18
const DOME_UP := 125.0                  # 18 > 31
const DOME_DOWN := 114.0                # 31 > 22 (+4 m: the wiggles before it shorten the line; the ledge stays over the start)
const RISE_L := 90.0                    # 0 > 6, then 6 > 0 (its crest air at CHAIN_MAX lands before the trench turn)
const TRENCH_IN := 70.0                 # 0 > -4 (and -4 > 0 out)
const TRENCH_FLAT := 110.0              # the flat floor (the pipe walls)
const DROP_RUN := 130.0                 # straight road after THE LEDGE (a pop lands ~80 m out)
const DROP_VY := 14.0                   # THE DROP: a pop at the ledge = a set arc (up m/s) ...
const DROP_H := [26.0, 30.0]            # ... and along (m/s, clamped): lands on the straight below at any speed
const START_PAST := 12.0                # START sits this far past the dome top, on the way down: the ledge pop ~5 s after the go
const PLAN_STEP := 1.0                  # point spacing (m)

## The turtle. s = straight (m), a = arc radius + deg (+ = right), to_x / to_z = straight until the
## coordinate is reached, y = height at the END of the piece (smoothstep), mark = a named spot here.
const PLAN := [
	{"mark": "THE DROP"},
	{"s": DROP_RUN},
	{"mark": "THE BLOCKS"},
	{"a": 30.0, "deg": -90.0},
	{"s": 10.0},
	{"a": 30.0, "deg": -90.0},
	{"s": 10.0},
	{"a": 30.0, "deg": 90.0},
	{"s": 10.0},
	{"a": 30.0, "deg": -90.0},
	{"mark": "THE KICK"},
	{"s": 40.0},
	{"mark": "THE RISE"},
	{"s": RISE_L, "y": RISE_H},
	{"s": RISE_L, "y": 0.0},
	{"to_z": -217.0},
	{"a": 45.0, "deg": -90.0},
	{"mark": "THE TRENCH"},
	{"s": TRENCH_IN, "y": TRENCH_Y},
	{"s": TRENCH_FLAT},
	{"s": TRENCH_IN, "y": 0.0, "wig": 20.0},         # R1-R6 rebuild: the way out WIGGLES (R 50)
	{"to_x": -190.0},
	{"a": 45.0, "deg": 90.0},
	{"mark": "THE BASE"},                           # the old START (the gate moved to the dome: R3)
	{"a": 40.0, "deg": 90.0},
	{"mark": "THE CLIMB"},
	{"s": CLIMB_L, "y": ROOF_H, "wig": 16.0},       # the climb WIGGLES up the cube's face (R 157)
	{"to_x": 25.0},                             # 40 m+ of LEVEL roof before THE ROOF crosses it (a rising climb = a step)
	{"a": 30.0, "deg": -90.0},
	{"mark": "THE PLAZA"},
	{"s": PLAZA_L},
	{"mark": "THE RUNWAY"},
	{"s": RUNWAY_L},
	{"mark": "THE HAIRPIN"},
	{"a": 26.0, "deg": -180.0},
	{"mark": "THE ROOF"},
	{"to_z": -332.0},
	{"mark": "THE SADDLE"},
	{"s": SADDLE_L, "y": SADDLE_Y, "wig": 24.0},    # the HOOP chain rides this wiggle's line (R 54)
	{"s": DOME_UP, "y": DOME_Y, "wig": 10.0},       # (R 179: gentle, DOME RAIL rides it at speed)
	{"mark": "THE DOME"},
	{"s": DOME_DOWN, "y": LEDGE_H},
	{"mark": "THE LEDGE"},
]
## THE LANDFORM: the solid the road is carved from (x, z centre; half sizes; heights).
const CUBE_C := Vector2(-20.0, -444.0)  # THE BLOCK: a square-ish cube, roof ROOF_H, faces CUBE_RUN m wide
const CUBE_HALF := Vector2(110.0, 112.0)
const CUBE_RUN := 10.0
const DOME_C := Vector2(5.0, -139.5)  # THE DOME: half an ellipsoid (an oval), DOME_H high; its north end
const DOME_R := Vector2(140.0, 182.5)   # touches the cube's foot (the two are ONE solid); THE LEDGE sits on its
const DOME_H := 32.0                    # south flank where it is LEDGE_H high
const LAND_X0 := -340.0                 # the heightmap: x, z of cell 0, cell size, cell counts
const LAND_Z0 := -640.0
const LAND_CELL := 2.0
const LAND_NX := 291                    # x -340 .. 240
const LAND_NZ := 461                    # z -640 .. 280
const CUT_K := 1.6                      # a cut bank's slope (58 deg) ...
const CUT_A := 0.133                    # ... after a curved foot (height = CUT_A e^2 for the first CUT_K / (2 CUT_A) = 6 m)
const FILL_K := 1.0                     # an embankment's slope (45 deg) ...
const FILL_MAX := 8.0                   # ... only where the road is this close over the land (higher = a bridge)
const CARVE_SEG := 4                    # carve segment length (plan points)
## Trick kit, by [mark, metres past it, side (m right of centre)].
## A kicker air at K 3 flies 100-130 m and its arc is SET (no steering): every kicker sits on the road
## centre with KICK_RUNOUT m+ of STRAIGHT road after its lip.
const C_KICKERS := [["THE PLAZA", 8.0, 0.0], ["THE KICK", 8.0, 0.0]]
const C_KICK_VY := 24.0                 # KICKER LAUNCH (2026-12-09): a pop off a circuit kicker = a SET arc: up (m/s) ...
const C_KICK_H := [20.0, 24.0]          # ... along (m/s, clamped): ~18 m up, ~70 m long at ANY speed (at 31 m/s cruise a
										# free pop flew 5.4 s, 40 m up, and a held spin bent it 29 m off the road). No ROLL CAP
										# here: a capped no-pop roll-off clipped a climb and was knocked 48 m off.
const KICK_RUNOUT := 120.0
const RAILS := [["PLAZA RAIL L", "THE PLAZA", 6.0, 74.0, -14.0], ["PLAZA RAIL R", "THE PLAZA", 6.0, 74.0, 14.0],
		["CLIMB RAIL", "THE CLIMB", 4.0, 170.0, 5.5], ["TRENCH RAIL", "THE TRENCH", 80.0, 170.0, -5.5],
		["DOME RAIL", "THE SADDLE", 100.0, 255.0, -5.5]]   # name, mark, from, to, side (DOME RAIL: over the top)
const TRENCH_WALL := ["THE TRENCH", 75.0, 175.0]  # mark, from, to (m): the pipe walls (on the flat floor)
const WALL_APRON := 9.5                 # behind a pipe wall the land is AT ITS TOP (WALL_TOP up, this wide: the
const WALL_TOP := 6.98                  # wall + its 2 m deck): a wall air that goes long lands on land, not in a gap
## CREST GATES (was THE HUMP): over a crest you ride at cruise; a BOOST over CREST_FLY = one set pop up.
const CRESTS := [["THE RISE", RISE_L], ["THE DOME", 0.0]]   # mark, metres past it (the top)
const CREST_FLY := 36.0                 # an air over a top only above this (m/s: cruise is 31, a boost adds 8)
const CREST_VY := 2.0                   # up speed = (speed - CREST_FLY) x this: 40 m/s = 8 m/s up, ~1 s air
const CREST_VY_MAX := 8.0               # ... never more (m/s): a boost CHAIN at 53 m/s threw the demo 79 m up
## THE R1-R6 KIT (T 2026-12-09: "yes rebuild it", after the MEASURED NOTES in docs/course-study.md: a
## Riders straight is short and FULL). R1 = no plain stretch over PLAIN_MAX m (~4 s at cruise).
const PLAIN_MAX := 125.0
const PAD_ADD := 6.9                    # R5 SPEED PADS on the floor: each ADDS this (m/s, = 4 x sqrt K) once per entry
const PAD_W := 9.0
const PADS := [["THE RISE", 120.0, 24.0, 0.0], ["THE TRENCH", 8.0, 24.0, 0.0], ["THE CLIMB", 30.0, 24.0, -2.5],  # RISE pads sit AFTER the crest: before it they fed a 50 / 50 crest air at cruise
		["THE CLIMB", 110.0, 24.0, -2.5], ["THE ROOF", 40.0, 24.0, 0.0]]   # mark, from (m), length, side
const TUBE := ["THE ROOF", 10.0, 120.0]  # R4 THE TUBE: mark, from, to (m): a roofed stretch on the cube's top
const TUBE_H := 9.0                     # inside height (an ollie at K 3 peaks ~5 m)
const HOOPS := [[["THE SADDLE", 22.0, 3.0], ["THE SADDLE", 45.0, -3.0], ["THE SADDLE", 68.0, 3.0]]]   # chains: [mark, m, side]
const HOOP_R := 3.5                     # ring radius (m); its centre sits HOOP_Y over the road
const HOOP_Y := 3.3
const ARROW_R := 60.0                   # R6: chevron boards on every bend this tight or tighter (THE HAIRPIN has its own)
const AIR_RUN := 85.0                   # a launch air covers this much road after its lip (for the R1 count)
## Spawn spots: [mark, metres past it, speed]. Never inside a ramp.
const C_SPOTS := [["START", 0.0, 0.0], ["THE PLAZA", -20.0, 22.0], ["THE BLOCKS", -10.0, 22.0], ["THE HAIRPIN", -30.0, 22.0],
		["THE CLIMB", 0.0, 24.0], ["THE TRENCH", 20.0, 26.0], ["THE SADDLE", 0.0, 26.0], ["THE RISE", 0.0, 24.0]]
## Bit arcs (SkateCourse): [mark, metres past it, side].
const C_ARCS := [["THE ROOF", 60.0, 1.0], ["THE RISE", 200.0, -1.0], ["THE TRENCH", 240.0, 1.0], ["THE DOME", 50.0, -1.0], ["THE DROP", 110.0, 1.0]]
const C_SECTIONS := ["THE BLOCKS", "THE RISE", "THE TRENCH", "THE CLIMB", "THE PLAZA", "THE HAIRPIN", "THE DOME"]

static var _plan_cache := {}
static var _land_cache := {}

## The plan as {pts (1 m), marks {name: index}}.
static func plan() -> Dictionary:
	if not _plan_cache.is_empty():
		return _plan_cache
	var pts := PackedVector3Array()
	var marks := {}
	var p := Vector3(3.0, ROAD_Y, -7.0)             # under THE LEDGE (the plan closes there: a test checks it)
	var h := Vector3.BACK                          # heading south, away from the dome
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
		if c.has("wig"):                         # a WIGGLE: bends +w, -2w, +w deg (R = s / (4 w)): heading AND line
			var wk := deg_to_rad(c.wig) * 4.0 / length   # come back; ONE smoothstep height over the whole piece
			var step := length / n
			for i in n:
				var u := (i + 0.5) * step
				var sg := 1.0 if (u < length * 0.25 or u >= length * 0.75) else -1.0
				h = h.rotated(Vector3.UP, -sg * wk * step * 0.5)
				p += h * step
				h = h.rotated(Vector3.UP, -sg * wk * step * 0.5)
				p.y = lerpf(y0, y1, smoothstep(0.0, 1.0, float(i + 1) / n))
				pts.append(p)
		elif c.has("a"):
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
	marks["START"] = marks["THE DOME"] + int(START_PAST / PLAN_STEP)   # R3: the gate just over the dome top (on the flat top a
	_plan_cache = {"pts": pts, "marks": marks}                         # board at rest drifted back and turned round)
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

## THE LANDFORM's natural height at x, z (before the roads carve it): the cube and the oval, fused (max).
static func land_h(x: float, z: float) -> float:
	var dc := maxf(absf(x - CUBE_C.x) - CUBE_HALF.x, absf(z - CUBE_C.y) - CUBE_HALF.y)
	var hc := clampf(ROOF_H * (1.0 - dc / CUBE_RUN), 0.0, ROOF_H)
	var r2 := pow((x - DOME_C.x) / DOME_R.x, 2.0) + pow((z - DOME_C.y) / DOME_R.y, 2.0)
	var hd := DOME_H * sqrt(maxf(0.0, 1.0 - r2))
	return maxf(hc, hd)

## Which solid owns x, z: 0 ground, 1 the cube, 2 the dome (for the land colours).
static func land_part(x: float, z: float) -> int:
	var dc := maxf(absf(x - CUBE_C.x) - CUBE_HALF.x, absf(z - CUBE_C.y) - CUBE_HALF.y)
	var hc := clampf(ROOF_H * (1.0 - dc / CUBE_RUN), 0.0, ROOF_H)
	var r2 := pow((x - DOME_C.x) / DOME_R.x, 2.0) + pow((z - DOME_C.y) / DOME_R.y, 2.0)
	var hd := DOME_H * sqrt(maxf(0.0, 1.0 - r2))
	if maxf(hc, hd) < 0.3:
		return 0
	return 1 if hc >= hd else 2

## The CARVED land: {"h": heights (LAND_NX x LAND_NZ, x fastest), "nat": the solid before the carve}.
## Built once (static cache). Every road segment cuts a bank where the land is higher than the road and
## fills an embankment where it is a little lower (FILL_MAX); where two roads overlap, the LOWER one wins
## (the upper one is a bridge over it).
static func land() -> Dictionary:
	if not _land_cache.is_empty():
		return _land_cache
	var n := LAND_NX * LAND_NZ
	var nat := PackedFloat32Array()
	nat.resize(n)
	for j in LAND_NZ:
		for i in LAND_NX:
			nat[j * LAND_NX + i] = land_h(LAND_X0 + i * LAND_CELL, LAND_Z0 + j * LAND_CELL)
	var cut := PackedFloat32Array()
	cut.resize(n)
	cut.fill(INF)
	var fill := PackedFloat32Array()
	fill.resize(n)
	fill.fill(-INF)
	var pts: PackedVector3Array = plan().pts
	var plaza0 := at("THE PLAZA", -4.0)
	var plaza1 := at("THE PLAZA", PLAZA_L + 4.0)
	var wall0 := at(TRENCH_WALL[0], TRENCH_WALL[1] - 4.0)
	var wall1 := at(TRENCH_WALL[0], TRENCH_WALL[2] + 4.0)
	var foot := CUT_K / (2.0 * CUT_A)                    # the curved foot of a cut bank (m)
	var foot_h := CUT_A * foot * foot
	var k := 0
	while k < pts.size() - 1:
		var k1 := mini(k + CARVE_SEG, pts.size() - 1)
		var a := pts[k]
		var b := pts[k1]
		var hw := ROAD_W * 0.5
		if k1 >= plaza0 and k <= plaza1:
			hw = PLAZA_W * 0.5
		var apron := 1.0
		if k1 >= wall0 and k <= wall1:
			apron = WALL_APRON
		# how far the banks reach: the land's highest point near the segment above the road (a cut)
		var ylo := minf(a.y, b.y)
		var reach := 0.0
		for sx in [-1.0, 1.0]:
			var side: Vector3 = Vector3(b.z - a.z, 0, a.x - b.x).normalized() * sx
			for rr in [hw + apron + 4.0, hw + apron + 12.0, hw + apron + 24.0, hw + apron + 40.0]:
				var q: Vector3 = (a + b) * 0.5 + side * rr
				var dh: float = land_h(q.x, q.z) - ylo
				if dh > 0.0:
					reach = maxf(reach, foot + maxf(0.0, dh - foot_h) / CUT_K + 2.0)
				elif dh > -FILL_MAX - 1.0:
					reach = maxf(reach, -dh / FILL_K + 2.0)
		var r := hw + apron + minf(reach, 48.0) + 2.0
		var i0 := clampi(int(floorf((minf(a.x, b.x) - r - LAND_X0) / LAND_CELL)), 0, LAND_NX - 1)
		var i1 := clampi(int(ceilf((maxf(a.x, b.x) + r - LAND_X0) / LAND_CELL)), 0, LAND_NX - 1)
		var j0 := clampi(int(floorf((minf(a.z, b.z) - r - LAND_Z0) / LAND_CELL)), 0, LAND_NZ - 1)
		var j1 := clampi(int(ceilf((maxf(a.z, b.z) + r - LAND_Z0) / LAND_CELL)), 0, LAND_NZ - 1)
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ab2 := maxf(ab.length_squared(), 0.0001)
		for j in range(j0, j1 + 1):
			var cz := LAND_Z0 + j * LAND_CELL
			for i in range(i0, i1 + 1):
				var cx := LAND_X0 + i * LAND_CELL
				var t := clampf(((cx - a.x) * ab.x + (cz - a.z) * ab.y) / ab2, 0.0, 1.0)
				var dx := cx - (a.x + ab.x * t)
				var dz := cz - (a.z + ab.y * t)
				var d := sqrt(dx * dx + dz * dz)
				if d > r:
					continue
				var yq := lerpf(a.y, b.y, t)
				var c := j * LAND_NX + i
				var e := d - hw - apron
				var top := yq - 0.3 if d < hw - 0.5 else yq - 0.05      # under the slab / the flush apron
				var walled := apron > 1.0 and d > hw                      # behind a pipe wall: land at its top
				var base := top + WALL_TOP if walled else top
				var cv := base
				if e > 0.0:
					cv = base + (CUT_A * e * e if e < foot else foot_h + (e - foot) * CUT_K)
				if cv < cut[c]:
					cut[c] = cv
				var gap := yq - nat[c]
				if gap < FILL_MAX or walled:                             # an embankment (a bridge when higher)
					var fv := base - maxf(e, 0.0) * FILL_K
					if not walled:
						fv = lerpf(nat[c], fv, clampf((FILL_MAX - gap) / 3.0, 0.0, 1.0))
					if fv > fill[c]:
						fill[c] = fv
		k = k1
	var h := PackedFloat32Array()
	h.resize(n)
	for c in n:
		h[c] = minf(maxf(nat[c], fill[c]), cut[c])
	_land_cache = {"h": h, "nat": nat}
	return _land_cache

## The carved land height at x, z (bilinear).
static func land_at(x: float, z: float) -> float:
	var h: PackedFloat32Array = land().h
	var fx := clampf((x - LAND_X0) / LAND_CELL, 0.0, LAND_NX - 1.001)
	var fz := clampf((z - LAND_Z0) / LAND_CELL, 0.0, LAND_NZ - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var c := j * LAND_NX + i
	return lerpf(lerpf(h[c], h[c + 1], u), lerpf(h[c + LAND_NX], h[c + LAND_NX + 1], u), v)

## Builds the map under `parent`. Same layout keys as SkateTrack.build, plus "course" (SkateCourse spec)
## and "kickers" (lip points, for demos + tests). with_bg false (tests): the land collides but is not drawn.
static func build_circuit(parent: Node3D, with_bg := true) -> Dictionary:
	var tr := SkateCircuit.new()
	tr.name = "Circuit"
	parent.add_child(tr)
	return tr._build_circuit(with_bg)

func _build_circuit(with_bg: bool) -> Dictionary:
	var pts: PackedVector3Array = plan().pts
	var layout := {"rails": [], "pads": [], "launchers": [], "crests": [], "spots": [], "paths": {"main": pts}, "doors": [], "kickers": []}
	_land_body(with_bg)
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
		var kfoot: Vector3 = pos(i) + d.cross(Vector3.UP) * kp[2]
		SkatePark._ramp(self, SkatePark._kicker(KICK_L, KICK_H), 3.0 * K, kfoot - Vector3.UP * 0.02, d, orange)
		layout.kickers.append({"lip": kfoot + d * KICK_L + Vector3.UP * KICK_H, "foot": kfoot, "dir": d})
		var kc := kfoot + d * (KICK_L + 1.0)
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
	# THE TRENCH: a quarter-pipe on each edge of its flat floor: ride up = a wall air, it comes back in
	var w0 := at(TRENCH_WALL[0], TRENCH_WALL[1])
	var w1 := at(TRENCH_WALL[0], TRENCH_WALL[2])
	var wr := dir(w0).cross(Vector3.UP)
	var plum := SkatePark._checker(Color(0.55, 0.3, 0.7), Color(0.45, 0.22, 0.6), 0.25)
	for ws in [1.0, -1.0]:
		var wc: Vector3 = (pos(w0) + pos(w1)) * 0.5 + wr * ws * ROAD_W * 0.5
		SkatePark._ramp(self, SkatePark._quarter(PIPE_R, PIPE_DEG, 2.0), pos(w0).distance_to(pos(w1)), Vector3(wc.x, pos(w0).y - 0.02, wc.z), wr * ws, plum)
	# CREST GATES: no air at cruise (GROUND LOCK + the gate); a boost = a set pop up
	for cg in CRESTS:
		var gi := at(cg[0], cg[1])
		var hc := pos(gi)
		var hd := dir(gi)
		var hext := (hd * 1.5).abs() + (hd.cross(Vector3.UP) * (ROAD_W * 0.5 + 1.0)).abs()
		layout.crests.append({"aabb": AABB(Vector3(hc.x - hext.x, hc.y - 0.5, hc.z - hext.z), Vector3(hext.x * 2.0, 3.0, hext.z * 2.0)),
				"v_min": CREST_FLY, "vy_k": CREST_VY, "vy_max": CREST_VY_MAX})
	# R5 SPEED PADS (ADD pads): a striped strip on the road, one burst per entry
	for pd in PADS:
		var pi0 := at(pd[0], pd[1])
		var pi1 := at(pd[0], pd[1] + pd[2])
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for i in range(pi0, pi1 + 1):
			var rt := dir(i).cross(Vector3.UP)
			for e in [-1.0, 1.0]:
				var q: Vector3 = pos(i) + rt * (pd[3] + e * PAD_W * 0.5)
				lo = lo.min(q)
				hi = hi.max(q)
		layout.pads.append({"aabb": AABB(lo - Vector3(0, 0.5, 0), hi - lo + Vector3(0, 2.0, 0)), "dir": dir(pi0), "speed": 0.0, "add": PAD_ADD})
		if with_bg:
			_pad_strip(pi0, pi1, pd[3])
	# R4 THE TUBE
	_tube(pts, at(TUBE[0], TUBE[1]), at(TUBE[0], TUBE[2]))
	# HOOP chains (in order = a LINK; the whole chain = a burst)
	layout["hoops"] = []
	var ring := _stripes(Color(0.3, 0.95, 1.0), Color(1.0, 0.3, 0.75), 0.5)
	for ci in HOOPS.size():
		var chain: Array = HOOPS[ci]
		for hi in chain.size():
			var hh: Array = chain[hi]
			var ix := at(hh[0], hh[1])
			var hd := dir(ix)
			var hc: Vector3 = pos(ix) + hd.cross(Vector3.UP) * hh[2] + Vector3.UP * HOOP_Y
			layout.hoops.append({"pos": hc, "dir": hd, "r": HOOP_R, "chain": ci, "i": hi, "n": chain.size()})
			var tm := TorusMesh.new()
			tm.inner_radius = HOOP_R - 0.35
			tm.outer_radius = HOOP_R
			tm.rings = 24
			var mi := MeshInstance3D.new()
			mi.mesh = tm
			mi.material_override = ring
			var hr := hd.cross(Vector3.UP)
			mi.transform = Transform3D(Basis(hr, hd, hr.cross(hd)), hc)
			add_child(mi)
	# R6 ARROWS: chevron boards on the outside of every bend at ARROW_R or tighter
	if with_bg:
		_arrows()
	# pillars under a BRIDGE (the road high over the carved land), never on a lower road
	var pillar := _stripes(Color(0.98, 0.8, 0.2), Color(0.15, 0.15, 0.2), 0.5)
	for i in range(0, pts.size(), 6):
		var bot := pts[i].y - ROAD_T
		var gnd := land_at(pts[i].x, pts[i].z)
		if bot - gnd < 1.2:
			continue
		var on_lower := false
		for j in range(0, pts.size(), 2):
			if pts[j].y < pts[i].y - 4.0 and Vector2(pts[j].x - pts[i].x, pts[j].z - pts[i].z).length() < ROAD_W * 0.5 + 2.0:
				on_lower = true
				break
		if on_lower:
			continue
		var pb := CSGBox3D.new()
		pb.size = Vector3(1.6, bot - gnd + 1.0, 1.6)
		pb.position = Vector3(pts[i].x, (bot + gnd - 1.0) * 0.5, pts[i].z)
		pb.use_collision = true
		pb.material = pillar
		add_child(pb)
	_gate(pos(at("START", 2.0)), dir(at("START", 2.0)))
	if with_bg:
		_background()
		for b in bg:                                 # SkateTrack's cubes ring the origin: move them round
			var nd: Node3D = b.node                  # this map's centre, further out and up (over the land)
			nd.position = Vector3(nd.position.x * 1.25 - 40.0, nd.position.y + 30.0, nd.position.z * 1.25 - 200.0)
	for sp in C_SPOTS:
		var i := at(sp[0], sp[1])
		layout.spots.append({"name": sp[0], "pos": pos(i) + Vector3.UP * 0.35, "dir": dir(i), "speed": sp[2]})
	layout.course = course_spec()
	return layout

## THE LANDFORM in the scene: one heightmap collider (2 m cells) + the drawn land (with_bg) + a floor
## frame round it (a fall off the map edge lands on something).
func _land_body(draw: bool) -> void:
	var ld := land()
	var hs := HeightMapShape3D.new()
	hs.map_width = LAND_NX
	hs.map_depth = LAND_NZ
	hs.map_data = ld.h
	var body := StaticBody3D.new()
	body.name = "Land"
	body.position = Vector3(LAND_X0 + (LAND_NX - 1) * LAND_CELL * 0.5, 0.0, LAND_Z0 + (LAND_NZ - 1) * LAND_CELL * 0.5)
	var cs := CollisionShape3D.new()
	cs.shape = hs
	cs.scale = Vector3(LAND_CELL, 1.0, LAND_CELL)
	body.add_child(cs)
	add_child(body)
	var x1 := LAND_X0 + (LAND_NX - 1) * LAND_CELL
	var z1 := LAND_Z0 + (LAND_NZ - 1) * LAND_CELL
	var tiles := _tiles(Color(0.34, 0.36, 0.44), Color(0.3, 0.32, 0.39), Color(0.2, 0.21, 0.27), 0.0625)
	for f in [[LAND_X0 - 300.0, LAND_Z0 - 300.0, x1 + 300.0, LAND_Z0], [LAND_X0 - 300.0, z1, x1 + 300.0, z1 + 300.0],
			[LAND_X0 - 300.0, LAND_Z0, LAND_X0, z1], [x1, LAND_Z0, x1 + 300.0, z1]]:
		var fb := CSGBox3D.new()
		fb.size = Vector3(f[2] - f[0], 1.0, f[3] - f[1])
		fb.position = Vector3((f[0] + f[2]) * 0.5, -0.5, (f[1] + f[3]) * 0.5)
		fb.use_collision = true
		fb.material = tiles
		add_child(fb)
	if draw:
		_land_mesh(ld)

## The land drawn: one mesh, a vertex per grid point (flat ground runs merged into long quads), coloured
## by the solid (cube slate, dome clay, ground dark; a carved face darker) and banded by height in the
## shader (4 m bands, strata on steep cut faces; chunky, no smooth gradient).
func _land_mesh(ld: Dictionary) -> void:
	var h: PackedFloat32Array = ld.h
	var nat: PackedFloat32Array = ld.nat
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var tint := [Color(0.3, 0.32, 0.4), Color(0.44, 0.48, 0.72), Color(0.88, 0.52, 0.38)]
	var tint_cut := [Color(0.22, 0.23, 0.3), Color(0.3, 0.32, 0.52), Color(0.62, 0.32, 0.27)]
	for j in LAND_NZ:
		for i in LAND_NX:
			var c := j * LAND_NX + i
			var x := LAND_X0 + i * LAND_CELL
			var z := LAND_Z0 + j * LAND_CELL
			verts.append(Vector3(x, h[c], z))
			var hl := h[c - 1] if i > 0 else h[c]
			var hr := h[c + 1] if i < LAND_NX - 1 else h[c]
			var hu := h[c - LAND_NX] if j > 0 else h[c]
			var hdn := h[c + LAND_NX] if j < LAND_NZ - 1 else h[c]
			norms.append(Vector3(hl - hr, 2.0 * LAND_CELL, hu - hdn).normalized())
			var part := land_part(x, z)
			cols.append(tint_cut[part] if absf(h[c] - nat[c]) > 0.5 else tint[part])
	for j in LAND_NZ - 1:
		var run0 := -1
		for i in LAND_NX:
			var c := j * LAND_NX + i
			var flat := i < LAND_NX - 1 and h[c] == 0.0 and h[c + 1] == 0.0 and h[c + LAND_NX] == 0.0 and h[c + LAND_NX + 1] == 0.0
			if flat:
				if run0 < 0:
					run0 = i
				continue
			if run0 >= 0:                                # one long quad for a flat run
				var v := verts.size()
				for q in [Vector2i(run0, j), Vector2i(i, j), Vector2i(run0, j + 1), Vector2i(i, j + 1)]:
					verts.append(Vector3(LAND_X0 + q.x * LAND_CELL, 0.0, LAND_Z0 + q.y * LAND_CELL))
					norms.append(Vector3.UP)
					cols.append(tint[0])
				idx.append_array([v, v + 1, v + 2, v + 1, v + 3, v + 2])
				run0 = -1
			if i < LAND_NX - 1:
				idx.append_array([c, c + 1, c + LAND_NX, c + 1, c + LAND_NX + 1, c + LAND_NX])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sh := Shader.new()
	sh.code = LAND_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "LandMesh"
	mi.mesh = mesh
	add_child(mi)

const LAND_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 c = COLOR.rgb;
	float band = floor(wp.y / 4.0);
	c *= mod(band, 2.0) < 1.0 ? 1.0 : 0.86;                 // 4 m height bands
	if (fract(wp.y / 4.0) < 0.06) { c *= 0.7; }             // a dark line on each band edge
	if (wn.y < 0.75) {                                       // a steep (cut) face: 1 m strata
		c *= mod(floor(wp.y), 2.0) < 1.0 ? 0.84 : 0.74;
	} else {
		c *= 1.0 - 0.06 * mod(floor(wp.x / 8.0) + floor(wp.z / 8.0), 2.0);   // an 8 m floor checker
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""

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

## THE TUBE: 2 walls + a roof over a straight stretch (collision on: a wall is a wall).
func _tube(pts: PackedVector3Array, i0: int, i1: int) -> void:
	var mat := _stripes(Color(0.2, 0.22, 0.32), Color(0.35, 0.85, 0.95), 0.25)
	var roof := _tiles(Color(0.16, 0.17, 0.25), Color(0.13, 0.14, 0.2), Color(0.35, 0.85, 0.95), 0.125)
	var a := pts[i0]
	var b := pts[i1]
	var mid := (a + b) * 0.5
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var l := d.length()
	var yaw := atan2(d.x, d.z)
	for sd in [-1.0, 1.0]:
		var w := CSGBox3D.new()
		w.size = Vector3(1.0, TUBE_H, l)
		w.rotation = Vector3(0, yaw, 0)
		w.position = mid + Basis(Vector3.UP, yaw) * Vector3(sd * (ROAD_W * 0.5 + 0.5), TUBE_H * 0.5, 0)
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

## A speed pad's look: short tilted plates along the road (they follow its slope and bends).
func _pad_strip(i0: int, i1: int, side: float) -> void:
	var img := Image.create(1, 4, false, Image.FORMAT_RGB8)
	for y in 4:
		img.set_pixel(0, y, Color(1, 0.2, 0.7) if y < 2 else Color(1, 0.85, 0.2))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.5
	for i in range(i0, i1, 3):
		var j := mini(i + 3, i1)
		var a: Vector3 = pos(i) + dir(i).cross(Vector3.UP) * side
		var b: Vector3 = pos(j) + dir(j).cross(Vector3.UP) * side
		var plate := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(PAD_W, 0.02, a.distance_to(b) + 0.05)
		plate.mesh = bm
		plate.material_override = m
		add_child(plate)
		var c := (a + b) * 0.5 + Vector3.UP * 0.03
		plate.global_position = c
		plate.look_at(c + (b - a), Vector3.UP)

## R6 bends: runs of plan points turning at ARROW_R or tighter (one sign), not THE HAIRPIN.
## [i0, i1, side] (side +1 = a right bend).
static func bends() -> Array:
	var cp: PackedVector3Array = plan().pts
	var out := []
	var h0 := at("THE HAIRPIN")
	var h1 := at("THE ROOF")
	var run0 := -1
	var run_s := 0.0
	for i in range(1, cp.size() - 1):
		var d0 := Vector3(cp[i].x - cp[i - 1].x, 0, cp[i].z - cp[i - 1].z).normalized()
		var d1 := Vector3(cp[i + 1].x - cp[i].x, 0, cp[i + 1].z - cp[i].z).normalized()
		var k := d1.dot(d0.cross(Vector3.UP)) / PLAN_STEP       # + = turning right (1 / radius)
		var sg := signf(k) if absf(k) >= 1.0 / ARROW_R - 0.0005 and (i < h0 or i > h1) else 0.0
		if sg != run_s:
			if run_s != 0.0 and i - run0 > 8:
				out.append([run0, i - 1, run_s])
			run0 = i
			run_s = sg
	return out

func _arrows() -> void:
	var tex := ImageTexture.create_from_image(SkateTestScene._chevron_img())
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_texture = tex
	cmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var flip_mat := cmat.duplicate()
	flip_mat.uv1_scale = Vector3(-1, 1, 1)
	for bd in bends():
		var n := clampi(int((bd[1] - bd[0]) / 20), 2, 4)
		for k in n:
			var j: int = bd[0] + int((bd[1] - bd[0]) * (0.1 + 0.8 * k / maxf(1.0, n - 1.0)))
			var p := pos(j)
			var d := dir(j)
			var right := d.cross(Vector3.UP).normalized()
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(4.0, 2.0)
			q.mesh = qm
			q.material_override = cmat if bd[2] < 0.0 else flip_mat
			add_child(q)
			var at_p: Vector3 = p - right * bd[2] * (ROAD_W * 0.5 + 2.5) + Vector3.UP * 1.6
			q.global_position = at_p
			q.look_at(at_p + d, Vector3.UP)

## HOOP line (demo + tests): the side (m right of centre) of the next hoop ahead within 45 m, else NAN.
static func hoop_side(p: Vector3) -> float:
	for chain in HOOPS:
		for hh in chain:
			var ix := at(hh[0], hh[1])
			var hp := pos(ix)
			var al := (p - hp).dot(dir(ix))
			if al < 1.5 and al > -45.0 and absf(p.y - hp.y) < 8.0 and Vector2(p.x - hp.x, p.z - hp.z).length() < 50.0:
				return hh[2]
	return NAN

## R1: what fills the lap. [i0, i1, kind] spans of plan indices (a thing is seen a little before it).
static func things() -> Array:
	var n: int = plan().pts.size()
	var out := []
	out.append([at("THE LEDGE", -20.0), n - 1, "ledge"])
	out.append([0, at("THE DROP", AIR_RUN), "drop air"])
	for kp in C_KICKERS:
		out.append([at(kp[0], kp[1] - 15.0), at(kp[0], kp[1] + AIR_RUN), "kicker " + kp[0]])
	for rr in RAILS:
		out.append([at(rr[1], rr[2] - 10.0), at(rr[1], rr[3]), "rail " + rr[0]])
	out.append([at(TRENCH_WALL[0], TRENCH_WALL[1] - 10.0), at(TRENCH_WALL[0], TRENCH_WALL[2]), "pipe walls"])
	for cg in CRESTS:
		out.append([at(cg[0], cg[1] - 30.0), at(cg[0], cg[1] + 20.0), "crest " + cg[0]])
	for pd in PADS:
		out.append([at(pd[0], pd[1] - 15.0), at(pd[0], pd[1] + pd[2]), "pads " + pd[0]])
	out.append([at(TUBE[0], TUBE[1] - 10.0), at(TUBE[0], TUBE[2]), "tube"])
	for chain in HOOPS:
		out.append([at(chain[0][0], chain[0][1] - 15.0), at(chain[-1][0], chain[-1][1] + 5.0), "hoops"])
	for bd in bends():
		out.append([bd[0] - 10, bd[1], "bend"])
	out.append([at("THE HAIRPIN", -30.0), at("THE ROOF"), "hairpin"])
	out.append([at("THE PLAZA", -10.0), at("THE PLAZA", PLAZA_L), "plaza"])
	return out

## R1: the plain stretches (nothing in `things()`), longest first: [length m, from index].
static func plain_gaps() -> Array:
	var n: int = plan().pts.size()
	var cov := PackedByteArray()
	cov.resize(n)
	for t in things():
		for i in range(maxi(0, t[0]), mini(n - 1, t[1]) + 1):
			cov[i] = 1
	var gaps := []
	var g0 := -1
	for i in n:
		if cov[i] == 0 and g0 < 0:
			g0 = i
		elif cov[i] == 1 and g0 >= 0:
			gaps.append([(i - g0) * PLAN_STEP, g0])
			g0 = -1
	if g0 >= 0:
		gaps.append([(n - g0) * PLAN_STEP, g0])
	gaps.sort_custom(func(x, y): return x[0] > y[0])
	return gaps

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

## Autopilot for a route with STACKED parts (THE SADDLE over THE TRENCH, THE LEDGE over THE DROP): it keeps a progress index in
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
