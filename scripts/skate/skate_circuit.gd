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
##   THE DROP (22 m, off the dome's edge) > THE BLOCKS > THE KICK > THE RISE (over the dome's flank, 6 m) > THE BORE (a tunnel)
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
## DRIFT-MATCHED TURNS (T 2026-12-09: "make turns match drift closer even if it adjusts road"): every
## TURN piece (the 90s, THE HAIRPIN) has the radius a drift holds at cruise with the stick CENTRED:
## AUTO_CRUISE x sqrt K / DRIFT_RATE = 31.2 / 1.3 = 24 m, less ~1 m for the drift's own drag over a 90.
## So a drift with no stick follows the road; stick in = tighter (to 14 m), out = wider (to 100 m).
## A 90 takes ~1.2 s (DRIFT BOOST, tier 1); THE HAIRPIN ~2.3 s (MAX DRIFT BOOST, tier 2).
const DRIFT_R := 23.0
const BASE_RUN := 61.0                  # the leg north to THE BASE: keeps THE CLIMB at z -346 (on the cube's face)

## The turtle. s = straight (m), a = arc radius + deg (+ = right), to_x / to_z = straight until the
## coordinate is reached, y = height at the END of the piece (smoothstep), mark = a named spot here.
const PLAN := [
	{"mark": "THE DROP"},
	{"s": DROP_RUN},
	{"mark": "THE BLOCKS"},
	{"a": DRIFT_R, "deg": -90.0},
	{"s": 10.0},
	{"a": DRIFT_R, "deg": -90.0},
	{"s": 10.0},
	{"a": DRIFT_R, "deg": 90.0},
	{"s": 10.0},
	{"a": DRIFT_R, "deg": -90.0},
	{"mark": "THE KICK"},
	{"s": 40.0},
	{"mark": "THE RISE"},
	{"s": RISE_L, "y": RISE_H},
	{"s": RISE_L, "y": 0.0},
	{"to_z": -217.0},
	{"a": DRIFT_R, "deg": -90.0},
	{"mark": "THE TRENCH"},
	{"s": TRENCH_IN, "y": TRENCH_Y},
	{"s": TRENCH_FLAT},
	{"s": TRENCH_IN, "y": 0.0, "wig": 20.0},         # R1-R6 rebuild: the way out WIGGLES (R 50)
	{"to_x": -190.0},
	{"a": DRIFT_R, "deg": 90.0},
	{"s": BASE_RUN},                                # (the drift-radius turns moved THE CLIMB off the cube: this puts it back)
	{"mark": "THE BASE"},                           # the old START (the gate moved to the dome: R3)
	{"a": DRIFT_R, "deg": 90.0},
	{"mark": "THE CLIMB"},
	{"s": CLIMB_L, "y": ROOF_H, "wig": 16.0},       # the climb WIGGLES up the cube's face (R 157)
	{"to_x": 3.0 + DRIFT_R},                    # (the plan closes over the start: x = this + R - 2 R = 3) 40 m+ of LEVEL roof before THE ROOF crosses it (a rising climb = a step)
	{"a": DRIFT_R, "deg": -90.0},
	{"mark": "THE PLAZA"},
	{"s": PLAZA_L},
	{"mark": "THE RUNWAY"},
	{"s": RUNWAY_L},
	{"mark": "THE HAIRPIN"},
	{"a": DRIFT_R, "deg": -180.0},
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
## SCRIPTED RAMP LINES (T 2026-12-09, SkateBoard.LINE_*): every RAMP on the circuit (both kickers, THE
## LEDGE) puts the board on an authored line to a SET landing spot on the road centre (+ the take-off's
## side offset). [pop land m, pop h m, roll land m, roll h m]: land = metres of road past the lip (the
## ledge: past THE DROP), h = the apex over the higher end. A pop = the high line, a roll-off = the low.
const KICK_LINE := [85.0, 16.0, 45.0, 5.0]
const DROP_LINE := [90.0, 6.0, 60.0, 1.0]
const RAILS := [["PLAZA RAIL L", "THE PLAZA", 6.0, 74.0, -14.0], ["PLAZA RAIL R", "THE PLAZA", 6.0, 74.0, 14.0],
		["CLIMB RAIL", "THE CLIMB", 4.0, 170.0, 5.5], ["TRENCH RAIL", "THE TRENCH", 80.0, 170.0, -5.5],
		["DOME RAIL", "THE SADDLE", 100.0, 255.0, 5.5]]   # name, mark, from, to, side (DOME RAIL: over the top, on the RIGHT:
																# the hoop line (last hoop +3) flows onto it; on the left a 50 m/s rider could not cross over)
## RAIL ENTRIES (T 2026-12-14: "The magnet needs to be like 0.01 meters and very weak not pull you from across the
## track and throw you into a wall, improve track"): the grind magnet is deck CONTACT only, so a rail is hit BY
## DESIGN: a painted ENTRY LANE in front of each rail start; a pop in the lane rides one set arc ONTO the rail
## (a ramp-like scripted line, landing ON the rail = it locks). Outside the lane a pop is a free ollie.
## zone from (m before the rail start), to (m before), lane half width (m), landing (m into the rail), apex (m)
const RAIL_ENTRY := [16.0, 2.0, 1.6, 5.0, 1.2]
const TRENCH_WALL := ["THE TRENCH", 75.0, 175.0]  # mark, from, to (m): the pipe walls (on the flat floor)
const WALL_APRON := 9.5                 # behind a pipe wall the land is AT ITS TOP (WALL_TOP up, this wide: the
const WALL_TOP := 6.98                  # wall + its 2 m deck): a wall air that goes long lands on land, not in a gap
## CREST GATES (was THE HUMP): over a crest you ride at cruise; a BOOST over CREST_FLY = one set pop up.
const CRESTS := [["THE RISE", RISE_L]]   # mark, metres past it (the top). THE DOME's gate is gone (2026-12-09): at a
										# boost speed its air flew 3 s, over THE LEDGE and its scripted line, 13 m off the road below
## SET CHANGES (T 2026-12-10: "Remember Ramps and set changes should have scripted not free jumps"): every
## crest + edge where the road changes level gets a POP line: an ollie in its zone (or a free air that flies
## INTO it) rides one authored arc to a set landing on the road. mark, m (the top), zone start (m before),
## landing (m past), apex (m). Landings are short where the road bends (the chord must stay on the road).
## Opt. 6th field: {"keep_speed": a quick hop at YOUR speed (no float), "tight": the zone box hugs the road
## edges (no margin along the road: another road crosses close before it), "lift": the line ends this many m
## higher (with apex 0 the line PEAKS at its end, then a short set fall lands it)}.
## THE SADDLE's start (2026-12-14): the roof edge, 24 > 18 m. Its first line landed 45 m out and SKIPPED the
## first HOOP (22 m). This one is a short hop that lands at SADDLE_SET[3] m, BEFORE hoop 1, on your side of
## the road (the chain still links). The zone starts 5 m before the edge: THE CLIMB's top crosses THE ROOF
## 14 m before it at grade (its edge is 6 m before), so the box is "tight". An earlier pop on the roof flies
## INTO the zone and is caught onto the line (SkateBoard._capture_line). Apex 0 + lift: a steep line end on
## this DOWNSLOPE skimmed 17 m (SkateBoard._no_snap stays 0.15 s after a pop line: it does not count down ON
## the line), past hoop 1 at 45 m/s. Lands ~+12 m at cruise, ~+19 m at 45 m/s.
const SADDLE_SET := ["THE SADDLE", 0.0, 5.0, 5.0, 0.0, {"keep_speed": true, "tight": true, "lift": 0.25}]
const SET_CHANGES := [["THE TRENCH", 5.0, 12.0, 45.0, 3.0], ["THE TRENCH", 245.0, 30.0, 35.0, 3.0],
		["THE CLIMB", 165.0, 30.0, 45.0, 3.0], ["THE RISE", RISE_L, 30.0, 45.0, 3.0], SADDLE_SET]
const CREST_FLY := 36.0                 # an air over a top only above this (m/s: cruise is 31, a boost adds 8)
const CREST_VY := 2.0                   # up speed = (speed - CREST_FLY) x this: 40 m/s = 8 m/s up, ~1 s air
const CREST_VY_MAX := 8.0               # ... never more (m/s): a boost CHAIN at 53 m/s threw the demo 79 m up
const CREST_LINE := [70.0, 2.5]         # SCRIPTED (2026-12-09): a crest gate's air is a ROLL line (land m past the top, apex m
										# over it): the capped arc floated 3.4 s at 50 m/s and landed IN THE BORE's portal
## THE R1-R6 KIT (T 2026-12-09: "yes rebuild it", after the MEASURED NOTES in docs/course-study.md: a
## Riders straight is short and FULL). R1 = no plain stretch over PLAIN_MAX m (~4 s at cruise).
const PLAIN_MAX := 125.0
const PAD_ADD := 6.9                    # R5 SPEED PADS on the floor: each ADDS this (m/s, = 4 x sqrt K) once per entry
const PAD_W := 9.0
const PADS := [["THE RISE", 120.0, 24.0, 0.0], ["THE TRENCH", 8.0, 24.0, 0.0], ["THE CLIMB", 30.0, 24.0, -2.5],  # RISE pads sit AFTER the crest: before it they fed a 50 / 50 crest air at cruise
		["THE CLIMB", 110.0, 24.0, -2.5], ["THE ROOF", 40.0, 24.0, 0.0],   # mark, from (m), length, side
		["START", 40.0, 24.0, 0.0]]   # SWARM 2026-12-15: the dome run-down (START > THE LEDGE) was a 53 m plain stretch (R1 #2)
const TUBE := ["THE ROOF", 10.0, 120.0]  # R4 THE TUBE: mark, from, to (m): a roofed stretch on the cube's top
const TUBE_H := 9.0                     # inside height (an ollie at K 3 peaks ~5 m)
const HOOPS := [[["THE SADDLE", 22.0, 3.0], ["THE SADDLE", 45.0, -3.0], ["THE SADDLE", 68.0, 3.0]],   # chains: [mark, m, side]
		[["THE TRENCH", 193.0, 3.0], ["THE TRENCH", 215.0, -3.0], ["THE TRENCH", 237.0, 3.0]]]   # CHAIN 2 (2026-12-15): the trench
## way out WIGGLES (+180 .. +250 m, R 50): a ring 3 m to the inside of each bend, as THE SADDLE's. The demo lap had no thing
## to do from THE RISE (19 s) to THE PLAZA (40 s); the LINK burst feeds the BASE drift turns.
## THE GAP (T 2026-12-15: "swarm the stage with improvements and additions"): THE RISE's run-out was the longest plain stretch
## (89 m, R1) and the lap had no air from THE KICK's landing to THE PLAZA. The road BREAKS over a pit: GAP_FLOOR is deeper than
## SkateRun.OOB_DROP, so a fall in = out (a respawn behind the lip). A SPLIT at the lip (P3):
##   THE JUMP (the left 11 m): a launch zone like THE LEDGE. A pop at the lip = the HIGH line (GAP_LINE pop: time for a trick),
##   a roll-off = the LOW line. Both are SET lines: they always clear the pit (ramps are scripted, T 2026-12-09).
##   THE PLANK (the right PLANK_W m): a narrow deck ACROSS the pit, a speed pad on it. No line, no air: ride it, keep on it.
##   A drift off its inside edge past the lip = the pit. Harder + faster (the pad; a pop line is a SET time, ~1.7 s).
const GAP := ["THE RISE", 184.0, 18.0]    # mark, the lip (m past it), the gap length (m): ~0.5 s at cruise. The lip sits 24 m past
										# THE RISE's crest-line landing (+160): at CHAIN_MAX that landing SKIMS ~14 m down the slope
										# (at +174 a 55 m/s board reached the lip still in the air, set arc on: no line, into the pit)
const GAP_LINE := [26.0, 5.0, 12.0, 1.5]  # [pop land m past the FAR lip, pop apex m, roll land m, roll apex m]: the pop lands 17 m
										# before THE BORE's portal
const GAP_ZONE := 13.0                    # the launch zone starts this far before the lip (THE LEDGE's: 13 m) ...
const GAP_ZONE_PAST := 4.0                # ... and ends this far past it (a roll-off is seen up to ~1 m past the lip at 45 m/s:
										# a zone that ended 1 m past it missed a boost-speed roll-off and the board fell in)
const GAP_FLOOR := -16.0                  # the pit floor (m, under ROAD_Y 0.1): 12 m+ under the road = out
const PLANK_W := 5.0                      # THE PLANK: a deck this wide on the RIGHT edge (the line into THE BORE's left turn)
const GAP_SAFE := 8                       # plan points past the far lip with no SAFE point (SkateRun respawns 6 back: never over the pit)
const HOOP_R := 3.5                     # ring radius (m); its centre sits HOOP_Y over the road
const HOOP_Y := 3.3
const ARROW_R := 60.0                   # R6: chevron boards on every bend this tight or tighter (THE HAIRPIN has its own)
## THE BORE (T 2026-12-09: "make and underground section"): the road dives UNDER the dome's east flank.
## The land stays ON TOP (a lid at its natural height, 13-30 m over the road), a tunnel inside (walls + a
## ceiling BORE_H up), a portal face at each end. It holds THE TRENCH's drift turn and a speed pad: a
## drift in the dark. It starts past THE RISE's crest-air landing (a capped crest air peaks ~11 m: never
## into the portal) and ends before THE TRENCH's pipe walls (their wall airs need the sky).
const BORE := ["THE RISE", 245.0, "THE TRENCH", 60.0]   # mark, m, mark, m (in: 20 m past the furthest capped crest-air landing)
const BORE_H := 9.0
## BARRICADES (T 2026-12-09: "make wall barricades in open sections"): a BAR_H wall on each road edge
## where no cut bank stands beside the road (there the bank IS the wall), never where another road meets
## this one at grade (THE ROOF over THE CLIMB's top), and not in THE TUBE / THE BORE / the pipe walls.
const BAR_H := 2.0
const BAR_T := 1.0
const BAR_COL_H := 40.0                 # its COLLISION is this tall (invisible over the 2 m wall): no air reaches its top
										# (the demo landed ON a 2 m top at 41 m/s and was thrown off the map; at 6 m a crest air
										# came to REST on the invisible top, hanging in the air). Scripted lines are placed: not stopped.
const BAR_STEP := 4                     # plan points (m) per wall block
## DETAIL (T 2026-12-09: "add more detail to map"): lamps on the barricades, section gantries, a scatter
## of monoliths on the land away from the roads, light strips + lamps + ribs inside THE TUBE and THE BORE.
const LAMP_EVERY := 6                   # a lamp post every N barricade blocks (24 m), sides alternate
const PROP_N := 240                     # monoliths on the land ...
const PROP_CLEAR := 24.0                # ... at least this far (m) from any road point
## Spawn spots: [mark, metres past it, speed]. Never inside a ramp.
const C_SPOTS := [["START", 0.0, 0.0], ["THE PLAZA", -20.0, 22.0], ["THE BLOCKS", -10.0, 22.0], ["THE HAIRPIN", -30.0, 22.0],
		["THE CLIMB", 0.0, 24.0], ["THE TRENCH", 20.0, 26.0], ["THE SADDLE", 0.0, 26.0], ["THE RISE", 0.0, 24.0]]
## Bit arcs (SkateCourse): [mark, metres past it, side].
const C_ARCS := [["THE ROOF", 60.0, 1.0], ["THE RISE", 220.0, -1.0], ["THE TRENCH", 240.0, 1.0], ["THE DOME", 50.0, -1.0], ["THE DROP", 110.0, 1.0]]
const C_SECTIONS := ["THE BLOCKS", "THE RISE", "THE BORE", "THE TRENCH", "THE CLIMB", "THE PLAZA", "THE HAIRPIN", "THE DOME"]

static var _plan_cache := {}
static var _land_cache := {}
static var _bar_cache := []

## The plan as {pts (1 m), marks {name: index}}.
static func plan() -> Dictionary:
	if not _plan_cache.is_empty():
		return _plan_cache
	var pts := PackedVector3Array()
	var marks := {}
	var turns := []                                # [i0, i1, side (+1 right), radius] of every "a" piece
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
			turns.append([pts.size() - 1, pts.size() - 1 + n, sgn, c.a])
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
	marks["START"] = marks["THE DOME"] + int(START_PAST / PLAN_STEP)
	marks["THE GAP"] = marks[GAP[0]] + int(GAP[1] / PLAN_STEP)       # THE GAP: the near lip ...
	marks["THE GAP END"] = marks["THE GAP"] + int(GAP[2] / PLAN_STEP) # ... and the far lip
	marks["THE BORE"] = marks[BORE[0]] + int(BORE[1] / PLAN_STEP)   # R3: the gate just over the dome top (on the flat top a
	_plan_cache = {"pts": pts, "marks": marks, "turns": turns}                         # board at rest drifted back and turned round)
	return _plan_cache

## The plan index `m` metres past a mark (negative = before it).
static func at(mark: String, m := 0.0) -> int:
	var pl := plan()
	var pts: PackedVector3Array = pl.pts
	return clampi(int(pl.marks[mark]) + int(roundf(m / PLAN_STEP)), 0, pts.size() - 1)

## The road's half width at plan index i (THE PLAZA is wider). SkateRun's out-of-bounds test.
static func half_w(i: int) -> float:
	if i >= at("THE GAP", -2.0) and i <= at("THE GAP END", GAP_SAFE):
		return 0.0                                  # THE GAP: never a SAFE point over the pit (OOB still at 10 m out)
	return PLAZA_W * 0.5 if (i >= at("THE PLAZA", -4.0) and i <= at("THE PLAZA", PLAZA_L + 4.0)) else ROAD_W * 0.5

## A box round the road from plan index i0 to i1: its edge points (half width hw) + 0.5 m under, 5 m over.
static func road_box(i0: int, i1: int, hw: float) -> AABB:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in range(i0, i1 + 1):
		var rt := dir(i).cross(Vector3.UP)
		for e in [-1.0, 1.0]:
			var q: Vector3 = pos(i) + rt * e * hw
			lo = lo.min(q)
			hi = hi.max(q)
	return AABB(lo - Vector3.UP * 0.5, hi - lo + Vector3.UP * 5.5)

## A SET CHANGE's launch zone (SET_CHANGES entry -> a layout launcher, local coords). Static: tests read it.
static func set_change_zone(sc: Array) -> Dictionary:
	var so: Dictionary = sc[5] if sc.size() > 5 else {}
	var sbox: AABB
	if so.get("tight", false):
		sbox = road_box(at(sc[0], sc[1] - sc[2]), at(sc[0], sc[1] + 3.0), ROAD_W * 0.5 + 1.0)
	else:
		var s0 := pos(at(sc[0], sc[1] - sc[2]))
		var s1 := pos(at(sc[0], sc[1] + 3.0))
		var sw := Vector3(ROAD_W * 0.5 + 1.0, 0, ROAD_W * 0.5 + 1.0)
		sbox = AABB(s0.min(s1) - sw - Vector3.UP * 0.5, (s1 - s0).abs() + sw * 2.0 + Vector3.UP * 5.0)
	var sl := {"pop": [pos(at(sc[0], sc[1] + sc[3])) + Vector3.UP * so.get("lift", 0.0), sc[4]], "dir": dir(at(sc[0], sc[1] + sc[3])), "centre": pos(at(sc[0], sc[1])), "side_max": ROAD_W * 0.5 - 2.0}
	if so.get("keep_speed", false):
		sl["keep_speed"] = true
	return {"aabb": sbox, "dir": dir(at(sc[0], sc[1])), "vy": 0.0, "h_min": 0.0, "h_max": 0.0, "set_change": true, "line": sl}

static func pos(i: int) -> Vector3:
	return (plan().pts as PackedVector3Array)[i]

## The heading at plan index i (horizontal, unit).
static func dir(i: int) -> Vector3:
	var pts: PackedVector3Array = plan().pts
	var a := pts[maxi(i - 1, 0)]
	var b := pts[mini(i + 1, pts.size() - 1)]
	return Vector3(b.x - a.x, 0, b.z - a.z).normalized()

## A ride route: plan indices i0 .. i1 (i1 < i0 = wrap past THE LEDGE onto the road below).
## The road's forward at a point (the nearest plan point; height counts half: stacked roads). WALL GLANCE hint.
static func road_dir_at(p: Vector3) -> Vector3:
	var pts: PackedVector3Array = plan().pts
	var best := 0
	var bd := INF
	for i in pts.size():
		var d := Vector3(pts[i].x - p.x, (pts[i].y - p.y) * 2.0, pts[i].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = i
	return dir(best)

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
	# THE GAP: the pit under the break (the road's width + its 1 m apron; the cut banks are its side walls)
	var ga := pts[at("THE GAP")]
	var gb := pts[at("THE GAP END")]
	var gu := Vector2(gb.x - ga.x, gb.z - ga.z)
	var gl := gu.length()
	gu /= gl
	for j in LAND_NZ:
		var gz := LAND_Z0 + j * LAND_CELL
		for i in LAND_NX:
			var gx := LAND_X0 + i * LAND_CELL
			var gr := Vector2(gx - ga.x, gz - ga.z)
			var g_al := gr.dot(gu)
			if g_al > 0.5 and g_al < gl - 0.5 and absf(gr.cross(gu)) < ROAD_W * 0.5 + 1.0:
				h[j * LAND_NX + i] = minf(h[j * LAND_NX + i], ROAD_Y + GAP_FLOOR)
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
	var road_mat := SkatePark._checker(Color(0.86, 0.86, 0.9), Color(0.62, 0.64, 0.74), 0.125)
	_road(pts.slice(0, at("THE GAP") + 1), false, 0.0, road_mat, kerb)   # THE GAP breaks the slab: 2 slabs, the pit between
	_road(pts.slice(at("THE GAP END")), false, 0.0, road_mat, kerb)
	_section_bands(pts)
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
		var klip := kfoot + d * KICK_L + Vector3.UP * KICK_H
		layout.launchers.append({"aabb": AABB(Vector3(kc.x - kext.x, kc.y - 0.5, kc.z - kext.z), Vector3(kext.x * 2.0, KICK_H + 5.0, kext.z * 2.0)),
				"dir": d, "vy": C_KICK_VY, "vy_max": C_KICK_VY, "h_min": C_KICK_H[0], "h_max": C_KICK_H[1],
				"line": {"pop": [pos(at(kp[0], kp[1] + KICK_L + KICK_LINE[0])), KICK_LINE[1]],
						"roll": [pos(at(kp[0], kp[1] + KICK_L + KICK_LINE[2])), KICK_LINE[3]],
						"dir": d, "centre": klip, "side_max": 1.5 * K}})
	var steel := SkatePark._flat(Color(0.98, 0.84, 0.3))
	for rr in RAILS:
		var rp: Array = []
		for i in range(at(rr[1], rr[2]), at(rr[1], rr[3]) + 1, 3):
			rp.append(pos(i) + dir(i).cross(Vector3.UP) * rr[4] + Vector3.UP * RAIL_H)
		SkatePark._rail(self, layout, rr[0], rp, steel)
		# its ENTRY LANE: a pop in it rides a set line onto the rail (the magnet is contact only)
		var ea := at(rr[1], rr[2] - RAIL_ENTRY[0])
		var eb := at(rr[1], rr[2] - RAIL_ENTRY[1])
		var qa: Vector3 = pos(ea) + dir(ea).cross(Vector3.UP) * rr[4]
		var qb: Vector3 = pos(eb) + dir(eb).cross(Vector3.UP) * rr[4]
		var el := at(rr[1], rr[2] + RAIL_ENTRY[3])
		var ew := Vector3(RAIL_ENTRY[2], 0, RAIL_ENTRY[2])
		layout.launchers.append({"aabb": AABB(qa.min(qb) - ew - Vector3.UP * 0.5, (qb - qa).abs() + ew * 2.0 + Vector3.UP * 5.0),
				"lane": [qa, qb, RAIL_ENTRY[2]], "rail_entry": rr[0], "dir": dir(eb), "vy": 0.0, "h_min": 0.0, "h_max": 0.0,
				"line": {"pop": [pos(el) + dir(el).cross(Vector3.UP) * rr[4] + Vector3.UP * RAIL_H, RAIL_ENTRY[4]],
						"dir": dir(el), "centre": qb, "side_max": 0.0, "keep_speed": true}})   # a quick hop at YOUR speed (a set float braked 42 m/s to 14)
		if with_bg:
			_pad_strip(ea, eb, rr[4], RAIL_ENTRY[2] * 2.0, Color(0.98, 0.84, 0.3), Color(0.12, 0.1, 0.16))
	if with_bg:
		_rail_cues()
	# P6 THE LEDGE: a pop near the lip = one set arc over the drop (the board's LAUNCH zone)
	var li := at("THE LEDGE")
	var ld := dir(li)
	var lc := pos(li) - ld * 6.0
	var lext := (ld * 7.0).abs() + (ld.cross(Vector3.UP) * (ROAD_W * 0.5 + 1.0)).abs()
	layout.launchers.append({"aabb": AABB(Vector3(lc.x - lext.x, lc.y - 0.5, lc.z - lext.z), Vector3(lext.x * 2.0, 5.0, lext.z * 2.0)),
			"dir": ld, "vy": DROP_VY, "h_min": DROP_H[0], "h_max": DROP_H[1],
			"line": {"pop": [pos(at("THE DROP", DROP_LINE[0])), DROP_LINE[1]], "roll": [pos(at("THE DROP", DROP_LINE[2])), DROP_LINE[3]],
					"dir": dir(at("THE DROP", DROP_LINE[0])), "centre": pos(li), "side_max": ROAD_W * 0.5 - 2.0}})
	_ledge_lip(pos(li), ld)
	_gap(layout, kerb, with_bg)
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
		var gext := (hd * 3.0).abs() + (hd.cross(Vector3.UP) * (ROAD_W * 0.5 + 1.0)).abs()   # the gate's air = a ROLL line (no pop line:
		layout.launchers.append({"aabb": AABB(Vector3(hc.x - gext.x, hc.y - 0.5, hc.z - gext.z), Vector3(gext.x * 2.0, 4.0, gext.z * 2.0)),   # an ollie on a crest stays free)
				"dir": hd, "vy": 0.0, "h_min": 0.0, "h_max": 0.0,
				"line": {"roll": [pos(at(cg[0], cg[1] + CREST_LINE[0])), CREST_LINE[1]], "dir": dir(at(cg[0], cg[1] + CREST_LINE[0])), "centre": hc, "side_max": ROAD_W * 0.5 - 1.0, "keep_speed": true}})
	for sc in SET_CHANGES:                            # SET CHANGES: a pop over a level change = its scripted line
		layout.launchers.append(set_change_zone(sc))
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
	if with_bg:
		_interior(at(TUBE[0], TUBE[1]), at(TUBE[0], TUBE[2]), TUBE_H)
	# THE BORE: the tunnel, its lid (the land on top) and portals
	_bore(with_bg)
	# BARRICADES on the open road edges
	layout["barricades"] = _barricade_build(with_bg)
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
		if i >= at("THE GAP", -3.0) and i <= at("THE GAP END", 3.0):
			continue                                 # THE GAP: the pit (THE PLANK spans it)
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
		_signs()
		_props()
		_background()
		for b in bg:                                 # SkateTrack's cubes ring the origin: move them round
			var nd: Node3D = b.node                  # this map's centre, further out and up (over the land)
			nd.position = Vector3(nd.position.x * 1.25 - 40.0, nd.position.y + 30.0, nd.position.z * 1.25 - 200.0)
	for sp in C_SPOTS:
		var i := at(sp[0], sp[1])
		layout.spots.append({"name": sp[0], "pos": pos(i) + Vector3.UP * 0.35, "dir": dir(i), "speed": sp[2]})
	layout.course = course_spec()
	SkateDress.dress(self, with_bg)                 # T 2026-12-15 set dressing (look only): scripts/skate/skate_dress.gd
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

## SECTION BANDS (T 2026-12-09 "enhance further"): each section gets its own colour,
## as 2 solid bands just inside the kerbs (look only, no collision, 2 cm up).
## You read which section you are in at speed, without the banner.
const SECTION_COL := {
	"THE BLOCKS": Color(0.98, 0.82, 0.22), "THE RISE": Color(0.95, 0.45, 0.2),
	"THE BORE": Color(0.2, 0.85, 0.95), "THE TRENCH": Color(0.55, 0.35, 0.85),
	"THE CLIMB": Color(0.98, 0.35, 0.55), "THE PLAZA": Color(0.25, 0.8, 0.6),
	"THE HAIRPIN": Color(0.95, 0.25, 0.25), "THE DOME": Color(0.4, 0.55, 0.98)}
const BAND_W := 1.0          # band width (m)
const BAND_IN := 1.2         # inner edge of the kerb, from the road edge (m)

## The sections in lap order: [[name, first plan index, last plan index], ...].
static func section_spans() -> Array:
	var order := []
	for nm in C_SECTIONS:
		order.append([nm, at(nm)])
	order.sort_custom(func(a, b): return a[1] < b[1])
	var n: int = (plan().pts as PackedVector3Array).size()
	var out := []
	for k in order.size():
		var i1: int = order[k + 1][1] if k + 1 < order.size() else n - 1
		out.append([order[k][0], order[k][1], i1])
	return out

func _section_bands(pts: PackedVector3Array) -> void:
	var hw := ROAD_W * 0.5
	var a := hw - BAND_IN
	var b := a - BAND_W
	var g0 := at("THE GAP")
	var g1 := at("THE GAP END")
	var spans := []
	for sp in section_spans():                     # THE GAP: a band stops at the lip, starts again at the far lip
		if int(sp[1]) < g0 and int(sp[2]) > g1:
			spans.append([sp[0], sp[1], g0])
			spans.append([sp[0], g1, sp[2]])
		else:
			spans.append(sp)
	for sp in spans:
		var seg := pts.slice(int(sp[1]), int(sp[2]) + 1)
		if seg.size() < 2:
			continue
		var path := Path3D.new()
		var c := Curve3D.new()
		var n := seg.size()
		for i in n:
			var pa := seg[maxi(i - 1, 0)]
			var pb := seg[mini(i + 1, n - 1)]
			c.add_point(seg[i], -(pb - pa) / 6.0, (pb - pa) / 6.0)
		path.curve = c
		add_child(path)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = SECTION_COL.get(sp[0], Color.WHITE)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for sgn: float in [-1.0, 1.0]:
			var poly := PackedVector2Array([Vector2(b * sgn, 0.0), Vector2(a * sgn, 0.0), Vector2(a * sgn, 0.02), Vector2(b * sgn, 0.02)])
			if sgn < 0.0:
				poly.reverse()
			_sweep(path, poly, mat, false)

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

## THE BORE's plan indices (x = in, y = out).
static func bore_span() -> Vector2i:
	return Vector2i(at(BORE[0], BORE[1]), at(BORE[2], BORE[3]))

## Plan index i is in a stretch with its own walls (THE BORE, THE TUBE, the pipe walls): no barricade.
static func walled(i: int) -> bool:
	var b := bore_span()
	if i >= b.x - 2 and i <= b.y + 2:
		return true
	if i >= at(TUBE[0], TUBE[1]) - 2 and i <= at(TUBE[0], TUBE[2]) + 2:
		return true
	return i >= at(TRENCH_WALL[0], TRENCH_WALL[1]) and i <= at(TRENCH_WALL[0], TRENCH_WALL[2])

## BARRICADE blocks (static: the build + tests): {"pos" (the block's foot centre), "fwd" (along, unit,
## with the slope), "right", "len", "side", "i"}.
static func _edge_right(pts: PackedVector3Array, k: int) -> Vector3:
	var t := pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]
	return Vector3(t.x, 0, t.z).normalized().cross(Vector3.UP).normalized()

static func barricades() -> Array:
	if not _bar_cache.is_empty():
		return _bar_cache
	var pts: PackedVector3Array = plan().pts
	var grid := {}                                    # plan points by 8 m cell: the at-grade meeting test
	for k in pts.size():
		var key := Vector2i(floori(pts[k].x / 8.0), floori(pts[k].z / 8.0))
		if not grid.has(key):
			grid[key] = []
		grid[key].append(k)
	var plaza0 := at("THE PLAZA", -4.0)
	var plaza1 := at("THE PLAZA", PLAZA_L + 4.0)
	var gap0 := at("THE GAP")
	var gap1 := at("THE GAP END")
	var out := []
	var i := 0
	while i + BAR_STEP < pts.size():
		var j := i + BAR_STEP
		if walled(i) or walled(j):
			i = j
			continue
		var a := pts[i]
		var b := pts[j]
		var fwd := (b - a).normalized()
		var right := Vector3(fwd.x, 0, fwd.z).normalized().cross(Vector3.UP).normalized()
		var hw := PLAZA_W * 0.5 if (i >= plaza0 and j <= plaza1) else ROAD_W * 0.5
		var over_gap := j > gap0 and i < gap1               # THE GAP: the right wall runs on (THE PLANK's rail), none over the pit
		var ra := _edge_right(pts, i)                 # each block spans its two EDGE points: a centre-line chord left
		var rb := _edge_right(pts, j)                 # 0.9 m gaps on the outside of a drift turn (a board went through)
		for sd in [-1.0, 1.0]:
			if over_gap and sd < 0.0:
				continue
			var ea: Vector3 = a + ra * sd * (hw + BAR_T * 0.5)
			var eb: Vector3 = b + rb * sd * (hw + BAR_T * 0.5)
			var e: Vector3 = (ea + eb) * 0.5
			var q: Vector3 = e + right * sd * 3.0
			# (a cut bank is NOT a wall: T's phone, 2026-12-10: trick airs on the bend after THE TRENCH flew
			# into the bank and bailed; T: "add a long wall here". Every open edge gets its barricade now.)
			var meets := false
			var col_h := BAR_COL_H                    # the invisible wall stops 2 m under any road ABOVE it (a 40 m wall
			var key := Vector2i(floori(e.x / 8.0), floori(e.z / 8.0))   # under THE ROOF / THE BLOCKS stood up through the road)
			for gx in range(-3, 4):
				for gz in range(-3, 4):
					for k in grid.get(key + Vector2i(gx, gz), []):
						var hd := Vector2(pts[k].x - e.x, pts[k].z - e.z).length()
						if absi(k - i) > 40 and absf(pts[k].y - e.y) < 6.0 and hd < ROAD_W * 0.5 + 3.0:
							meets = true
						if pts[k].y > e.y + 4.0 and hd < ROAD_W * 0.5 + 6.0:
							col_h = minf(col_h, pts[k].y - e.y - 2.0)
			if meets:
				continue                              # another road meets this one at grade
			var efw := (eb - ea).normalized()
			out.append({"pos": e, "fwd": efw, "right": Vector3(efw.x, 0, efw.z).normalized().cross(Vector3.UP).normalized(), "len": ea.distance_to(eb) + 0.6, "side": sd, "i": i, "col_h": maxf(col_h, BAR_H)})
		i = j
	_bar_cache = out
	return out

## The barricades in the scene: one collision shape (closed boxes) + one MultiMesh, + lamp posts (with_bg).
func _barricade_build(draw: bool) -> Array:
	var bars := barricades()
	var faces := PackedVector3Array()
	var xfs: Array[Transform3D] = []
	for bb in bars:
		var bs := Basis(bb.right * BAR_T, Vector3.UP * (BAR_H + 0.5), bb.fwd * bb.len)
		var xf := Transform3D(bs, bb.pos + Vector3.UP * (BAR_H - 0.5) * 0.5)   # 0.5 m under the road: no gap
		xfs.append(xf)
		var ch: float = bb.col_h
		var cb := Basis(bb.right * BAR_T, Vector3.UP * (ch + 0.5), bb.fwd * bb.len)
		faces.append_array(_box_faces(Transform3D(cb, bb.pos + Vector3.UP * (ch - 0.5) * 0.5)))
	_static_faces("Barricades", faces, "skate_wall")
	if draw:
		_multi(xfs, BoxMesh.new(), _stripes(Color(0.98, 0.82, 0.22), Color(0.14, 0.14, 0.2), 0.5))
		var posts: Array[Transform3D] = []
		var heads: Array[Transform3D] = []
		var n := 0
		for bb in bars:
			n += 1
			if n % LAMP_EVERY != 0 or int(bb.side) != (1 if (n / LAMP_EVERY) % 2 == 0 else -1):
				continue
			var base: Vector3 = bb.pos + bb.right * bb.side * 0.2
			posts.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.35, 8.0, 0.35)), base + Vector3.UP * 4.0))
			heads.append(Transform3D(Basis(bb.right, Vector3.UP, bb.right.cross(Vector3.UP)).scaled(Vector3(2.4, 0.45, 0.9)), base - bb.right * bb.side * 0.9 + Vector3.UP * 8.0))
		_multi(posts, BoxMesh.new(), SkatePark._flat(Color(0.2, 0.2, 0.28)))
		_multi(heads, BoxMesh.new(), _glow(Color(1.0, 0.93, 0.62)))
	return bars

## THE BORE: walls + a ceiling (collision), the lid (the land on top, collision), 2 portal faces, its
## inside dressed (with_bg).
func _bore(draw: bool) -> void:
	var b := bore_span()
	var faces := PackedVector3Array()
	var walls: Array[Transform3D] = []
	var i := b.x
	while i < b.y:
		var j := mini(i + BAR_STEP, b.y)
		var a := pos(i)
		var c := pos(j)
		var fwd := (c - a).normalized()
		var right := Vector3(fwd.x, 0, fwd.z).normalized().cross(Vector3.UP).normalized()
		var mid := (a + c) * 0.5
		var ln := a.distance_to(c) + 2.4                # overlap: no wedge gaps on the outside of the R 23 turn
		for sd in [-1.0, 1.0]:
			walls.append(Transform3D(Basis(right * 1.0, Vector3.UP * (BORE_H + 1.0), fwd * ln), mid + right * sd * (ROAD_W * 0.5 + 0.5) + Vector3.UP * (BORE_H - 1.0) * 0.5))
		walls.append(Transform3D(Basis(right * (ROAD_W + 3.0), Vector3.UP * 1.0, fwd * ln), mid + Vector3.UP * (BORE_H + 0.5)))
		i = j
	for xf in walls:
		faces.append_array(_box_faces(xf))
	# the portals: a face over the mouth (to the land's top) + a block each side of it
	var portal: Array[Transform3D] = []
	for e in [[b.x, -1.0], [b.y, 1.0]]:
		var pp := pos(e[0])
		var d: Vector3 = dir(e[0]) * e[1]               # pointing OUT of the bore
		var rt := d.cross(Vector3.UP).normalized()
		var top := land_h(pp.x, pp.z) + 0.5
		var w := ROAD_W
		while w < 140.0 and land_at(pp.x + rt.x * w * 0.5, pp.z + rt.z * w * 0.5) < land_h(pp.x + rt.x * w * 0.5, pp.z + rt.z * w * 0.5) - 0.5:
			w += 4.0                                    # as wide as the cut is at the portal
		var inside := pp - d * 1.5
		var half := (w + 6.0) * 0.5                    # MAP HOLES fix (T 2026-12-09): the face is 2 m STRIPS, each up to
		var o := -half + 1.0                           # the land at its own column (one slab to the highest point stood
		while o < half:                                # up like a billboard where the land beside the mouth is lower)
			var cq := inside + rt * o
			var over_road := absf(o) < ROAD_W * 0.5 + 1.0
			var col_top := maxf(land_h(cq.x, cq.z), top - 0.5) + 0.3 if over_road else land_h(cq.x, cq.z) - 0.2   # a side strip stays
																																# UNDER the land (0.3 m over it = a tick line across the dome)
			var y0 := pp.y + BORE_H if absf(o) < ROAD_W * 0.5 + 1.0 else pp.y - 0.5   # over the road: above the mouth
			if col_top - y0 > (0.3 if absf(o) < ROAD_W * 0.5 + 1.0 else 1.5):   # (a low side strip filled nothing: a
																			   # striped line ran across the flat ground)
				portal.append(Transform3D(Basis(rt * 2.2, Vector3.UP * (col_top - y0), d * 3.0), cq + Vector3.UP * ((y0 + col_top) * 0.5 - pp.y)))
			o += 2.0
	for xf in portal:
		faces.append_array(_box_faces(xf))
	_static_faces("Bore", faces)
	var lid := bore_lid()
	_static_faces("BoreLid", lid)
	if draw:
		_multi(walls, BoxMesh.new(), _tiles(Color(0.2, 0.19, 0.28), Color(0.16, 0.15, 0.23), Color(0.09, 0.09, 0.13), 0.125))
		_multi(portal, BoxMesh.new(), _stripes(Color(0.98, 0.82, 0.22), Color(0.14, 0.14, 0.2), 0.25))
		_lid_mesh(lid)
		_interior(b.x, b.y, BORE_H)
		if SkateTestScene.SECTION_NAMES:          # T 2026-12-15: no section names
			var lbl := _label("THE BORE", 36)
			var pp0 := pos(b.x)
			var d0 := dir(b.x)
			add_child(lbl)
			lbl.global_position = pp0 + Vector3.UP * (BORE_H + 3.0) - d0 * 3.2
			lbl.look_at(lbl.global_position + d0, Vector3.UP)

## THE BORE's lid: the natural land over the bore's cut (triangles, world): every 2 m cell whose
## carved height is under the natural one and whose nearest road point is INSIDE the bore.
static func bore_lid() -> PackedVector3Array:
	var ld := land()
	var h: PackedFloat32Array = ld.h
	var nat: PackedFloat32Array = ld.nat
	var b := bore_span()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for k in range(b.x, b.y + 1, 2):
		var q := pos(k)
		lo = lo.min(Vector2(q.x, q.z))
		hi = hi.max(Vector2(q.x, q.z))
	var i0 := clampi(int((lo.x - 70.0 - LAND_X0) / LAND_CELL), 0, LAND_NX - 1)
	var i1 := clampi(int((hi.x + 70.0 - LAND_X0) / LAND_CELL), 0, LAND_NX - 1)
	var j0 := clampi(int((lo.y - 70.0 - LAND_Z0) / LAND_CELL), 0, LAND_NZ - 1)
	var j1 := clampi(int((hi.y + 70.0 - LAND_Z0) / LAND_CELL), 0, LAND_NZ - 1)
	var all: PackedVector3Array = plan().pts
	var nx := i1 - i0 + 1
	var mask := PackedByteArray()
	mask.resize(nx * (j1 - j0 + 1))
	var ly := PackedFloat32Array()                    # the lid height: the land, or a BERM over the tunnel where
	ly.resize(nx * (j1 - j0 + 1))                     # the land is thin (the outside of the turn: 7.5 m of cover)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var c := j * LAND_NX + i
			if nat[c] - h[c] < 0.5:
				continue
			var x := LAND_X0 + i * LAND_CELL
			var z := LAND_Z0 + j * LAND_CELL
			var best := -1
			var bd := INF
			for k in range(maxi(b.x - 60, 0), mini(b.y + 60, all.size() - 1), 2):
				var dd := Vector2(all[k].x - x, all[k].z - z).length_squared()
				if dd < bd:
					bd = dd
					best = k
			if best > b.x + 1 and best < b.y - 1 and bd < 70.0 * 70.0:
				mask[(j - j0) * nx + (i - i0)] = 1
				var berm := all[best].y + BORE_H + 1.5 if bd < pow(ROAD_W * 0.5 + 4.0, 2.0) else -INF
				ly[(j - j0) * nx + (i - i0)] = maxf(nat[c], berm)
	var tri := PackedVector3Array()
	for j in range(j0, j1):
		for i in range(i0, i1):
			var m := (j - j0) * nx + (i - i0)
			var corners := [[m, j * LAND_NX + i], [m + 1, j * LAND_NX + i + 1], [m + nx, (j + 1) * LAND_NX + i], [m + nx + 1, (j + 1) * LAND_NX + i + 1]]
			var n_in := 0
			var seal := true                          # MAP HOLES fix (T 2026-12-09): the EDGE ring of the lid is drawn too,
			var cy := PackedFloat32Array()            # its outside corners at the land (a jagged crack showed the cut below);
			for cr in corners:                        # never where an outside corner is CUT (the open mouth at a portal)
				if mask[cr[0]] == 1:
					n_in += 1
					cy.append(ly[cr[0]])
				else:
					cy.append(h[cr[1]])
					if nat[cr[1]] - h[cr[1]] >= 0.5:
						seal = false
			if n_in == 0 or not seal:
				continue
			var v00 := Vector3(LAND_X0 + i * LAND_CELL, cy[0], LAND_Z0 + j * LAND_CELL)
			var v10 := Vector3(v00.x + LAND_CELL, cy[1], v00.z)
			var v01 := Vector3(v00.x, cy[2], v00.z + LAND_CELL)
			var v11 := Vector3(v00.x + LAND_CELL, cy[3], v00.z + LAND_CELL)
			tri.append_array([v00, v10, v01, v10, v11, v01])
	return tri

## The lid drawn with the land's look (its colours + the banded land shader).
func _lid_mesh(tri: PackedVector3Array) -> void:
	if tri.is_empty():
		return
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for t in range(0, tri.size(), 3):
		var nn := (tri[t + 2] - tri[t]).cross(tri[t + 1] - tri[t]).normalized()
		if nn.y < 0.0:
			nn = -nn
		for k in 3:
			norms.append(nn)
			cols.append(Color(0.88, 0.52, 0.38) if land_part(tri[t + k].x, tri[t + k].z) == 2 else Color(0.3, 0.32, 0.4))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = tri
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sh := Shader.new()
	sh.code = LAND_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "BoreLidMesh"
	mi.mesh = mesh
	add_child(mi)

## An enclosed stretch's inside (THE TUBE, THE BORE): a light strip on each wall, a lamp on the ceiling
## every 8 m, a striped rib every 16 m. Look only.
func _interior(i0: int, i1: int, h: float) -> void:
	var strips: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	var ribs: Array[Transform3D] = []
	var i := i0
	var k := 0
	while i < i1:
		var j := mini(i + BAR_STEP, i1)
		var a := pos(i)
		var c := pos(j)
		var fwd := (c - a).normalized()
		var right := Vector3(fwd.x, 0, fwd.z).normalized().cross(Vector3.UP).normalized()
		var mid := (a + c) * 0.5
		var ln := a.distance_to(c) + 0.2
		for sd in [-1.0, 1.0]:
			strips.append(Transform3D(Basis(right * 0.15, Vector3.UP * 0.45, fwd * ln), mid + right * sd * (ROAD_W * 0.5 - 0.05) + Vector3.UP * 2.6))
		if k % 2 == 0:
			lamps.append(Transform3D(Basis(right * 3.0, Vector3.UP * 0.3, fwd * 1.2), mid + Vector3.UP * (h - 0.2)))
		if k % 4 == 0:
			for sd in [-1.0, 1.0]:
				ribs.append(Transform3D(Basis(right * 0.6, Vector3.UP * h, fwd * 0.9), mid + right * sd * (ROAD_W * 0.5 + 0.1) + Vector3.UP * h * 0.5))
			ribs.append(Transform3D(Basis(right * ROAD_W, Vector3.UP * 0.8, fwd * 0.9), mid + Vector3.UP * (h - 0.4)))
		k += 1
		i = j
	_multi(strips, BoxMesh.new(), _glow(Color(0.35, 0.9, 1.0)))
	_multi(lamps, BoxMesh.new(), _glow(Color(1.0, 0.9, 0.6)))
	_multi(ribs, BoxMesh.new(), _stripes(Color(0.95, 0.35, 0.6), Color(0.18, 0.14, 0.26), 0.5))

## Section gantries: 2 posts + a beam + the name (pixel font), 30 m before each section (not inside a
## walled stretch).
func _signs() -> void:
	var posts: Array[Transform3D] = []
	for nm in C_SECTIONS:
		var i := at(nm, -30.0)
		if walled(i) or nm == "THE BORE":
			continue
		var p := pos(i)
		var d := dir(i)
		var rt := d.cross(Vector3.UP).normalized()
		var hw := (PLAZA_W if nm == "THE PLAZA" else ROAD_W) * 0.5 + 2.0
		for sd in [-1.0, 1.0]:
			posts.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.8, 12.0, 0.8)), p + rt * sd * hw + Vector3.UP * 6.0))
		posts.append(Transform3D(Basis(rt * (hw * 2.0 + 1.0), Vector3.UP * 3.2, rt.cross(Vector3.UP) * 0.6), p + Vector3.UP * 11.0))
		if SkateTestScene.SECTION_NAMES:          # T 2026-12-15: the gantries stay, the names go
			var lbl := _label(nm, 27)
			add_child(lbl)
			lbl.global_position = p + Vector3.UP * 11.0 - d * 0.4
			lbl.look_at(lbl.global_position + d, Vector3.UP)
	_multi(posts, BoxMesh.new(), SkatePark._checker(Color(0.16, 0.16, 0.24), Color(0.98, 0.82, 0.22), 0.5))

## Monoliths on the land (look only): tall slabs on the ground, low vents on the cube, short stacks on the
## dome; never within PROP_CLEAR m of a road (an 8 m occupancy grid). Seeded: the same map every run.
func _props() -> void:
	var occ := {}
	var r := int(ceilf(PROP_CLEAR / 8.0))
	for q in (plan().pts as PackedVector3Array):
		var key := Vector2i(floori(q.x / 8.0), floori(q.z / 8.0))
		for gx in range(-r, r + 1):
			for gz in range(-r, r + 1):
				occ[key + Vector2i(gx, gz)] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tall: Array[Transform3D] = []
	var vents: Array[Transform3D] = []
	var stacks: Array[Transform3D] = []
	var x1 := LAND_X0 + (LAND_NX - 1) * LAND_CELL
	var z1 := LAND_Z0 + (LAND_NZ - 1) * LAND_CELL
	var tries := 0
	while tall.size() + vents.size() + stacks.size() < PROP_N and tries < PROP_N * 6:
		tries += 1
		var x := rng.randf_range(LAND_X0 + 10.0, x1 - 10.0)
		var z := rng.randf_range(LAND_Z0 + 10.0, z1 - 10.0)
		if occ.has(Vector2i(floori(x / 8.0), floori(z / 8.0))):
			continue
		var g := land_at(x, z)
		var part := land_part(x, z)
		var yaw := Basis(Vector3.UP, rng.randf() * TAU)
		if part == 0:
			var hh := rng.randf_range(5.0, 22.0)
			tall.append(Transform3D(yaw.scaled(Vector3(rng.randf_range(3.0, 7.0), hh, rng.randf_range(3.0, 7.0))), Vector3(x, g + hh * 0.5 - 0.3, z)))
		elif part == 1:
			var vh := rng.randf_range(1.5, 4.0)
			vents.append(Transform3D(yaw.scaled(Vector3(rng.randf_range(4.0, 9.0), vh, rng.randf_range(4.0, 9.0))), Vector3(x, g + vh * 0.5 - 0.3, z)))
		else:
			var sh := rng.randf_range(2.0, 6.0)
			stacks.append(Transform3D(yaw.scaled(Vector3(rng.randf_range(2.0, 4.0), sh, rng.randf_range(2.0, 4.0))), Vector3(x, g + sh * 0.5 - 0.6, z)))
	_multi(tall, BoxMesh.new(), _tiles(Color(0.42, 0.4, 0.58), Color(0.36, 0.34, 0.5), Color(0.95, 0.4, 0.55), 0.25))
	_multi(vents, BoxMesh.new(), _stripes(Color(0.5, 0.54, 0.8), Color(0.3, 0.32, 0.5), 0.5))
	_multi(stacks, BoxMesh.new(), _tiles(Color(0.98, 0.66, 0.45), Color(0.88, 0.56, 0.4), Color(0.55, 0.28, 0.25), 0.25))

## A box's 12 triangles (world), from a transform over the unit box.
static func _box_faces(xf: Transform3D) -> PackedVector3Array:
	var c := []
	for k in 8:
		c.append(xf * Vector3(0.5 if k & 1 else -0.5, 0.5 if k & 2 else -0.5, 0.5 if k & 4 else -0.5))
	var out := PackedVector3Array()
	for q in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		out.append_array([c[q[0]], c[q[1]], c[q[2]], c[q[0]], c[q[2]], c[q[3]]])
	return out

## One static body with one concave shape (both faces collide).
func _static_faces(nm: String, faces: PackedVector3Array, group := "") -> void:
	if faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = nm
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	if group != "":
		body.add_to_group(group)                  # "skate_wall": the board GLANCES off it; the camera sees through it
	add_child(body)

## Many copies of one mesh in ONE draw call.
func _multi(xfs: Array[Transform3D], mesh: Mesh, mat: Material) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for k in xfs.size():
		mm.set_instance_transform(k, xfs[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)

## A lit-looking (unshaded) flat colour: lamps, light strips.
static func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m

## A sign in the pixel font (nearest filter, whole-number size).
static func _label(text: String, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = DfPix.font()
	l.font_size = size
	l.pixel_size = 0.1
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.modulate = Color(1.0, 0.95, 0.7)
	l.outline_size = 0
	l.shaded = false
	return l

## A speed pad's look: short tilted plates along the road (they follow its slope and bends).
func _pad_strip(i0: int, i1: int, side: float, w := PAD_W, c0 := Color(1, 0.2, 0.7), c1 := Color(1, 0.85, 0.2)) -> void:
	var img := Image.create(1, 4, false, Image.FORMAT_RGB8)
	for y in 4:
		img.set_pixel(0, y, c0 if y < 2 else c1)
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
		bm.size = Vector3(w, 0.02, a.distance_to(b) + 0.05)
		plate.mesh = bm
		plate.material_override = m
		add_child(plate)
		var c := (a + b) * 0.5 + Vector3.UP * 0.03
		plate.global_position = c
		plate.look_at(c + (b - a), Vector3.UP)

## RAIL ENTRY CUES (2026-12-14: at 150+ km/h a lane is crossed in ~0.3 s and nothing said you were in
## one). Look only, no collision, map only (no HUD): CUE_CHEV chunky chevrons painted IN each lane, pointing
## at the rail, and an overhead RAIL board on an arm over the lane where it starts (CUE_SIGN_H m up: an
## ollie at K 3 peaks ~5 m). Flat colours, hard pixel edges.
const CUE_CHEV := [13.0, 9.0, 5.0]       # chevrons: metres before the rail start (the lane is RAIL_ENTRY[0] .. [1])
const CUE_CHEV_SIZE := Vector2(2.8, 2.4) # chevron decal (m): across, along
const CUE_SIGN_H := 7.0                  # the board's centre over the road (m)
const CUE_SIGN := Vector2(5.0, 2.6)      # the board (m)
const CUE_COL := Color(0.3, 0.95, 1.0)   # cyan: reads on the lane's yellow AND dark bands (the hoop colour)
const CUE_INK := Color(0.08, 0.07, 0.12)
const CUE_YEL := Color(0.98, 0.84, 0.3)

## A chevron pointing UP the image (= along the road on a flat decal; DOWN on the board when `down`).
static func cue_chevron_img(down := false) -> Image:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var inside := func(x: int, y: int) -> bool:
		var yy := 15 - y if down else y
		var d := yy - 2 - absf(x - 7.5)
		return d >= -0.5 and d < 4.0 and yy <= 13
	for y in 16:
		for x in 16:
			if inside.call(x, y):
				img.set_pixel(x, y, CUE_COL)
			else:
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = Vector2i(x, y) + o
					if q.x >= 0 and q.x < 16 and q.y >= 0 and q.y < 16 and inside.call(q.x, q.y):
						img.set_pixel(x, y, CUE_INK)        # a 1 px ink outline
						break
	return img

## The board face: a 2 px yellow frame, ink inside, 3 cyan down-chevrons in the lower half ("RAIL" is a label).
static func cue_board_img() -> Image:
	var img := Image.create(40, 20, false, Image.FORMAT_RGBA8)
	img.fill(CUE_YEL)
	img.fill_rect(Rect2i(2, 2, 36, 16), CUE_INK)
	var ch := cue_chevron_img(true)
	for k in 3:
		for y in 8:
			for x in 8:
				var c := ch.get_pixel(x * 2, y * 2 + 1)
				if c.a > 0.5 and c != CUE_INK:
					img.set_pixel(8 + k * 9 + x, 10 + y - 1, CUE_COL)
	return img

static func _cue_mat(img: Image) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Where the cues sit (static: tests read it): per rail {"name", "chev": [Transform3D] (flat decals, local),
## "post", "arm", "board" (Transform3D), "label" (Vector3), "face" (the way the board faces = toward the rider)}.
static func rail_cues() -> Array:
	var out := []
	for rr in RAILS:
		var cue := {"name": rr[0], "chev": []}
		for m in CUE_CHEV:
			var i := at(rr[1], rr[2] - m)
			var f := (pos(mini(i + 1, plan().pts.size() - 1)) - pos(maxi(i - 1, 0))).normalized()   # along, with the slope
			var rt := dir(i).cross(Vector3.UP).normalized()
			var up := rt.cross(f).normalized()
			cue.chev.append(Transform3D(Basis(rt * CUE_CHEV_SIZE.x, f * CUE_CHEV_SIZE.y, up), pos(i) + rt * rr[4] + up * 0.05))
		var si := at(rr[1], rr[2] - RAIL_ENTRY[0])
		var d := dir(si)
		var rt2 := d.cross(Vector3.UP).normalized()
		var sg := signf(rr[4])
		var post_off: float = sg * maxf(half_w(si) + 1.6, absf(rr[4]) + 2.5)   # outside the road edge (and the barricade)
		var base := pos(si)
		var top := CUE_SIGN_H + CUE_SIGN.y * 0.5 + 0.4
		cue.post = Transform3D(Basis.IDENTITY.scaled(Vector3(0.5, top, 0.5)), base + rt2 * post_off + Vector3.UP * top * 0.5)
		var arm_l: float = absf(post_off - rr[4]) + CUE_SIGN.x * 0.5
		cue.arm = Transform3D(Basis(rt2 * arm_l, Vector3.UP * 0.4, d * 0.4), base + rt2 * (post_off - sg * arm_l * 0.5) + Vector3.UP * (top - 0.2))
		var bc: Vector3 = base + rt2 * rr[4] + Vector3.UP * CUE_SIGN_H
		cue.board = Transform3D(Basis(rt2 * CUE_SIGN.x, Vector3.UP * CUE_SIGN.y, -d), bc)
		cue.backing = Transform3D(Basis(rt2 * (CUE_SIGN.x + 0.2), Vector3.UP * (CUE_SIGN.y + 0.2), d * 0.25), bc + d * 0.14)
		cue.label = bc + Vector3.UP * CUE_SIGN.y * 0.22 - d * 0.05
		cue.face = -d
		out.append(cue)
	return out

func _rail_cues() -> void:
	var chev: Array[Transform3D] = []
	var steel: Array[Transform3D] = []
	var boards: Array[Transform3D] = []
	var backs: Array[Transform3D] = []
	for cue in rail_cues():
		for xf in cue.chev:
			chev.append(xf)
		steel.append(cue.post)
		steel.append(cue.arm)
		boards.append(cue.board)
		backs.append(cue.backing)
		var lbl := _label("RAIL", 18)
		lbl.modulate = CUE_YEL
		add_child(lbl)
		lbl.global_position = cue.label
		lbl.look_at(cue.label - (cue.face as Vector3), Vector3.UP)
	_multi(chev, QuadMesh.new(), _cue_mat(cue_chevron_img()))
	_multi(steel, BoxMesh.new(), SkatePark._checker(Color(0.16, 0.16, 0.24), CUE_YEL, 0.5))
	_multi(boards, QuadMesh.new(), _cue_mat(cue_board_img()))
	_multi(backs, BoxMesh.new(), SkatePark._flat(CUE_INK))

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
			var at_p: Vector3 = p - right * bd[2] * (ROAD_W * 0.5 + 2.5) + Vector3.UP * (BAR_H + 1.4)   # over the barricade
			q.global_position = at_p
			q.look_at(at_p + d, Vector3.UP)

## The TURN pieces: [i0, i1, side (+1 = right), radius].
static func turns() -> Array:
	return plan().turns

## DRIFT AUTOPILOT (demo + tests): in a TURN piece (seen a few m early), brake + the turn's side = a
## drift; then `steer` (the line autopilot) trims the drift rate; let go past the turn's end = the
## DRIFT BOOST. Returns Vector2(push, turn), or Vector2(NAN, 0) outside a turn.
static func drift_input(b: SkateBoard, p: Vector3, steer: float) -> Vector2:
	if not b.grounded or b.grinding:
		return Vector2(NAN, 0.0)
	var n: int = plan().pts.size()
	var best := -1
	var bd := INF
	var bt: Array = []
	for tn in turns():                              # the NEAREST road point (a turn +- 8 m): 10 m straights
		for i in range(maxi(tn[0] - 8, 0), mini(tn[1] + 8, n - 1) + 1):   # between turns must read as straight
			var q := pos(i)
			if absf(q.y - p.y) > 3.0:
				continue
			var d := Vector2(q.x - p.x, q.z - p.z).length_squared()
			if d < bd:
				bd = d
				best = i
				bt = tn
	if best < 0 or bd > pow(ROAD_W * 0.5 + 2.0, 2.0) or best < bt[0] - 3 or best > bt[1]:
		return Vector2(NAN, 0.0)
	if b.drifting and b.drift_dir != bt[2]:
		return Vector2(0.0, steer)                    # a drift the wrong way (an S): let go first
	if not b.drifting:
		return Vector2(-1.0, bt[2])
	return Vector2(-1.0, clampf(steer, -1.0, 1.0))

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
	out.append([0, at("THE DROP", DROP_LINE[0]), "drop air"])
	for kp in C_KICKERS:
		out.append([at(kp[0], kp[1] - 15.0), at(kp[0], kp[1] + KICK_L + KICK_LINE[0]), "kicker " + kp[0]])
	for rr in RAILS:
		out.append([at(rr[1], rr[2] - 10.0), at(rr[1], rr[3]), "rail " + rr[0]])
	out.append([at(TRENCH_WALL[0], TRENCH_WALL[1] - 10.0), at(TRENCH_WALL[0], TRENCH_WALL[2]), "pipe walls"])
	for cg in CRESTS:
		out.append([at(cg[0], cg[1] - 30.0), at(cg[0], cg[1] + 20.0), "crest " + cg[0]])
	for pd in PADS:
		out.append([at(pd[0], pd[1] - 15.0), at(pd[0], pd[1] + pd[2]), "pads " + pd[0]])
	out.append([at(TUBE[0], TUBE[1] - 10.0), at(TUBE[0], TUBE[2]), "tube"])
	out.append([at(BORE[0], BORE[1] - 10.0), at(BORE[2], BORE[3]), "bore"])
	for chain in HOOPS:
		out.append([at(chain[0][0], chain[0][1] - 15.0), at(chain[-1][0], chain[-1][1] + 5.0), "hoops"])
	for bd in bends():
		out.append([bd[0] - 10, bd[1], "bend"])
	out.append([at("THE GAP", -GAP_ZONE - 10.0), at("THE GAP END", GAP_LINE[0]), "gap"])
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

## THE GAP's launch zone (static: tests read it): THE LEDGE's shape, only over the PIT part of the road (a
## "lane": a pop on THE PLANK's lane is a free ollie). Pop = the high line, roll-off = the low line.
static func gap_zone() -> Dictionary:
	var g0 := at("THE GAP")
	var gd := dir(g0)
	var grt := gd.cross(Vector3.UP)
	var hole_c := -PLANK_W * 0.5                     # the pit part's centre line (m right of the road centre)
	var za := pos(at("THE GAP", -GAP_ZONE)) + grt * hole_c
	var zb := pos(at("THE GAP", GAP_ZONE_PAST)) + grt * hole_c
	var lp := at("THE GAP END", GAP_LINE[0])
	return {"aabb": road_box(at("THE GAP", -GAP_ZONE), at("THE GAP", GAP_ZONE_PAST), ROAD_W * 0.5 + 1.0), "dir": gd, "vy": 0.0, "h_min": 0.0, "h_max": 0.0,
			"lane": [za, zb, ROAD_W * 0.5 - PLANK_W * 0.5 + 0.2], "gap": true,
			"line": {"pop": [pos(lp), GAP_LINE[1]], "roll": [pos(at("THE GAP END", GAP_LINE[2])), GAP_LINE[3]], "dir": dir(lp),
					"centre": pos(g0), "side_max": ROAD_W * 0.5 - 2.0}}

## THE PLANK's centre line (plan points + the side offset), 1 m into the road at each end (no crack at a lip).
static func plank_pts() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(at("THE GAP", -1.0), at("THE GAP END", 1.0) + 1):
		out.append(pos(i) + dir(i).cross(Vector3.UP) * (ROAD_W * 0.5 - PLANK_W * 0.5))
	return out

## THE GAP in the scene: THE PLANK (a deck, collision), its pad, the launch zone; drawn: lip boards over the
## pit part, chevrons in the jump lane, a hazard floor in the pit.
func _gap(layout: Dictionary, kerb: Material, draw: bool) -> void:
	var g0 := at("THE GAP")
	var g1 := at("THE GAP END")
	var side := ROAD_W * 0.5 - PLANK_W * 0.5
	_road(plank_pts(), false, -0.01, _stripes(Color(0.98, 0.82, 0.22), Color(0.14, 0.14, 0.2), 0.5), kerb, PLANK_W)
	layout.launchers.append(gap_zone())
	var pa := at("THE GAP", -6.0)                    # the PAD: starts in the plank's lane on the road (you see the lane)
	var pb := at("THE GAP END", -2.0)
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in range(pa, pb + 1):
		var rt := dir(i).cross(Vector3.UP)
		for e in [-1.0, 1.0]:
			var q: Vector3 = pos(i) + rt * (side + e * (PLANK_W - 1.0) * 0.5)
			lo = lo.min(q)
			hi = hi.max(q)
	layout.pads.append({"aabb": AABB(lo - Vector3(0, 0.5, 0), hi - lo + Vector3(0, 2.0, 0)), "dir": dir(pa), "speed": 0.0, "add": PAD_ADD})
	if not draw:
		return
	_pad_strip(pa, pb, side, PLANK_W - 1.0)
	var lip_mat := _stripes(Color(0.98, 0.8, 0.2), Color(0.15, 0.15, 0.2), 0.25)
	var pit_w := ROAD_W - PLANK_W                    # the pit part of the road
	for e in [[g0, 1.0], [g1, -1.0]]:
		var lp := pos(e[0])
		var d := dir(e[0])
		var rt := d.cross(Vector3.UP)
		var lip := CSGBox3D.new()
		lip.size = Vector3(pit_w, 0.8, 1.2)
		lip.rotation = Vector3(0, atan2(d.x, d.z), 0)
		lip.position = lp + rt * (-PLANK_W * 0.5) - d * float(e[1]) * 0.6 + Vector3.DOWN * (ROAD_T + 0.4)
		lip.material = lip_mat
		add_child(lip)
	var chev: Array[Transform3D] = []
	for m in [11.0, 7.0, 3.0]:                       # chevrons in the jump lane, pointing at the lip
		var i := at("THE GAP", -m)
		var f := dir(i)
		var rt := f.cross(Vector3.UP).normalized()
		chev.append(Transform3D(Basis(rt * CUE_CHEV_SIZE.x * 1.6, f * CUE_CHEV_SIZE.y * 1.6, Vector3.UP), pos(i) + rt * (-PLANK_W * 0.5) + Vector3.UP * 0.05))
	_multi(chev, QuadMesh.new(), _cue_mat(cue_chevron_img()))
	var mid := (pos(g0) + pos(g1)) * 0.5             # the pit floor: a hazard plate (look only)
	var d0 := dir(g0)
	var floor_box := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(ROAD_W + 2.0, 0.2, pos(g0).distance_to(pos(g1)) - 1.0)
	floor_box.mesh = fm
	floor_box.material_override = _stripes(Color(0.95, 0.25, 0.3), Color(0.12, 0.08, 0.14), 1.0)
	add_child(floor_box)
	floor_box.global_position = Vector3(mid.x, ROAD_Y + GAP_FLOOR + 0.15, mid.z)
	floor_box.look_at(floor_box.global_position + d0, Vector3.UP)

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
