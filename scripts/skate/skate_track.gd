class_name SkateTrack
extends Node3D
## THE BEAN: a skate test TRACK (T 2026-12-07, docs/skate-test.md "Track: the bean").
## A closed loop shaped like a bean (an ellipse with a dent in one long side), roads as slabs
## (CSGPolygon3D swept along Path3D), 3 levels and 5 paths:
##   MAIN      the loop, on the ground, except the right lobe = HIGH ROAD (6 m)
##   LOW ROAD  splits inside the right lobe and stays on the ground (a revolving door on it)
##   SKY DECK  splits outside the left lobe and climbs to 11 m (a boost pad at its foot)
## Rule that keeps the levels clean (checked in the prototype + the tests): a road only changes
## height once it is 17 m clear (centre to centre) of every other road; 16 m wide roads.
## 3 REVOLVING DOORS: 2 wings (AnimatableBody3D) turn inside a drum with 2 openings. A hard hit
## on a wing = a bail ("DOOR SLAM", SkateBoard.door_hit). RIDE WITH THE SPIN: on the side where
## the wings move your way about half of blind runs get through (time it: brake, DASH); on the
## other side almost none (a 4-wing door let 0-17 % through at skate speed: the prototype).
## Background: floating cubes with cuts (CSG subtract) and merged blocks (CSG union), turning.
## Built at its final size for the board at world scale K (SkateBoard.set_world_scale(K)).
## Knobs: the constants below. The path shapes: _main / _inner / _outer.

const K := 3.0                          # board world scale (T 2026-12-07 "Faster": 2 -> 3). Rider-sized
                                        # parts below scale with it: kickers, rail height, door height, pad
const BEAN_A := 170.0                   # half length (x)
const BEAN_B := 95.0                    # half width (z)
const DENT := 50.0                      # the bean's dent (into +z side, at u = PI / 2)
const DENT_W := 0.55                    # dent width (rad)
const ROAD_W := 16.0
const ROAD_T := 0.6                     # slab thickness
const ROAD_Y := 0.1                     # a ground road's top (a 10 cm step: the sphere rolls up it)
const HIGH_H := 6.0
const HIGH_U := [-0.85, -0.2, 0.2, 0.85]        # main: climb from .. to, descend from .. to (u)
const SPLIT := 22.0                     # side paths: offset from main (centre to centre)
const LOW_U := [-1.25, 1.25]            # LOW ROAD span (u), edges 32 % of the span
const LOW_EDGE := 0.32
const SKY_H := 11.0
const SKY_U := [PI - 1.35, PI + 1.35]   # SKY DECK span (u), edges 22 %
const SKY_EDGE := 0.22
const SKY_F := [0.16, 0.42, 0.58, 0.84] # SKY DECK: climb / descend (share of its span)
const STEP := 2.0                       # path point spacing (m)
const SWEEP_STEP := 1.0                 # road slab sample spacing (m)
const DOOR_R := 7.6                     # wing length
const DOOR_H := 2.5 * K                 # x K: airs are K x high (a flat ollie must not clear it)
const DOOR_OPEN_DEG := 55.0             # drum opening, each side of the road axis
const WINGS := 2
const DOORS := [                        # path, u, rate (rad/s), phase (rad)
	{"path": "main", "u": -PI * 0.5, "rate": 0.8, "phase": 0.2},
	{"path": "low", "u": 0.0, "rate": -0.8, "phase": 0.0},
	{"path": "main", "u": PI, "rate": 0.8, "phase": 0.5},
]
const PAD_SPEED_1 := 17.0               # boost pad at the SKY DECK foot (m/s at K 1; x sqrt K)
const KICK_L := 3.0 * K                 # kickers (the park's 1x kicker x K)
const KICK_H := 1.0 * K
const RAIL_H := 0.55 * K
## Grind rails: name, path, u from, u to, side (m right of the path). LOW RAIL sits on the INSIDE (+5): on
## the left its entry lane lay over MAIN (the two roads still overlap 16 m before the rail start).
const BEAN_RAILS := [["HIGH RAIL", "main", -0.2, 0.2, 5.0], ["LOW RAIL", "low", -0.75, -0.25, 5.0], ["DENT RAIL", "main", 1.45, 1.75, -5.5]]
## RAIL ENTRY LANES (T 2026-12-14, the CIRCUIT model, SkatePark.rail_entry): a painted lane before each rail
## start; a pop in it rides one set arc ONTO the rail. Outside it a pop is a free ollie. (The DENT RAIL lane
## covers the dent kicker: its pop or roll-off air rides onto the rail.) Same numbers as SkateCircuit.RAIL_ENTRY (BEAN_ names: SkateCircuit extends this class and has its own RAILS):
## zone from (m before the rail start), to (m before), lane half width (m), landing (m into the rail), apex (m)
const BEAN_ENTRY := [16.0, 2.0, 1.6, 5.0, 1.2]
# THE SPLIT (T 2026-12-07, a sketch: "ramp to both depending on jump arc" + "top path ... skips the turn
# back"; then "Higher and wider more exaggerated" + "It should be a big gap"): a LAUNCH ramp across the
# road before the dent. A POP off it = THE LAUNCH (the board's launch zone sets one big arc at any speed)
# over a big gap up onto THE DECK, a wide deck on tall pillars straight across the dent, ending at a
# ledge over the road (a big drop back down). No pop = a low hop off the ramp, under the deck, round the dent.
const SPLIT_U := 0.93                   # the ramp foot (main u): the bean's highest z point = a straight bit
const SPLIT_L := 5.0 * K                # ramp length + height: a no-pop hop stays far under the deck
const SPLIT_H := 0.5 * K
const SPLIT_W := 9.0                    # ramp width: the outside 9 m (the LOW ROAD merges on the inside here)
const SPLIT_SIDE := -3.5                # m right of the road centre (- = outside): -8 .. +1 m
const DECK_H := 6.0 * K                 # deck top height: far above any ollie (a flat ollie at K: ~1.7 x K)
const DECK_W := 26.0                    # deck width (the roads are ROAD_W)
const DECK_GAP := 35.0                  # ramp lip -> deck front edge (m): THE GAP
const DECK_END_U := 2.1                 # the deck ends (a ledge) over the road here
const LAUNCH_VY := 28.0                 # THE LAUNCH: up (m/s) ...
const LAUNCH_H := [24.0, 28.0]          # ... and along the deck (m/s, clamped): the same arc at any speed
# THE PIN (T 2026-12-08: "auto accellerate, make a track" + "add portions to the test level"): a detour
# off the far side of the bean (it skips DOOR 1). Out through THE PIPE (a half-pipe channel), round THE
# HAIRPIN (180 deg, R 24 m: the drift corner), back over THE ROLLERS (crests that hold you at cruise and
# throw you at boost speed), into main. Built for AUTO-ACCELERATE: no push needed, steering is the game.
const PIN_U := [-1.9, -1.25]            # leaves main here (to the outside = left) .. joins main here
const PIN_X := -25.0                    # the out leg runs -z at this x ...
const PIN_R := 24.0                     # ... THE HAIRPIN turns right round (PIN_X + R, PIN_ZH) ...
const PIN_Z0 := -135.0                  # ... the legs run from here ...
const PIN_ZH := -215.0                  # ... to here
const PIN_BEZ := 28.0                   # the entry / merge curves (bezier handle, m)
const CANNON_Z := -136.0                # THE CANNON (T 2026-12-08 "demo more extreme things"): a kicker at the
const CANNON_VY := 26.0                 # mouth of THE PIPE. Pop = a set arc ~24 m up (m/s up) ...
const CANNON_H := [14.0, 16.0]          # ... and along (m/s): you drop into THE PIPE. No pop = a plain kicker air.
const CANNON_ROLL := 26.0               # ... capped at this take-off speed (m/s; the old cruise): at 31 m/s it flew past THE HAIRPIN
const PIPE_Z := [-142.0, -210.0]        # THE PIPE: wall span (z) on the out leg
const PIPE_R := 2.5 * K                 # wall transition radius (7.5 m)
const PIPE_DEG := 86.0                  # nearly vert: an air off the wall comes back in
const ROLL_Z := [-212.0, -136.0]        # THE ROLLERS: span (z) on the back leg, 2 rollers of 38 m
const PIN_SWEEP := 0.5                  # THE PIN slab facets (m). The FLING check reads the turn between two
                                        # ticks: a facet edge over 0.02 rad = a "corner" at any speed > ~13 m/s.
                                        # 1 m facets on the rollers (0.022 rad) flung the board at cruise; 0.5 m
                                        # (0.011) holds it, and a boost (2 edges in one tick) flies
const ROLL_H := 1.2                     # crest height (m). Cruise 26 m/s stays down. Air over a crest comes
                                        # from THE CRESTS speed gate (ROLL_FLY), not from the fling rule:
                                        # 1.4 m held a boost down and 1.5 m flew at cruise (a knife edge)
const ROLL_FLY := 35.0                  # (was 29 with cruise 26 m/s; cruise is 31 now) THE CRESTS (T 2026-12-08 "make it fun"): over a roller top faster than
                                        # this (m/s) = an air. A speed gate, not the fling rule: the fling
                                        # window (crest height vs facet vs tick) was a 0.1 m knife edge.
const ROLL_VY := 1.0                    # crest air: up speed = (speed - ROLL_FLY) x this (speed = air)
const KICKERS := [[1.38, -4.5], [2.45, 3.5], [-2.45, 3.5], [-1.95, 3.5]]   # the 2.05 kicker moved to 2.45: it sat under the deck   # [u, side]: + = right = INSIDE

var doors: Array = []                   # {body, rate, phase}
var bg: Array = []                      # {node, axis, rate}
var t := 0.0                            # physics time (doors are a function of it)

## Builds the track under `parent`. Returns the layout (rails, pads, spots, paths), all in
## parent-local metres. `with_bg` false = no background cubes (tests).
static func build(parent: Node3D, with_bg := true) -> Dictionary:
	var tr := SkateTrack.new()
	tr.name = "Track"
	parent.add_child(tr)
	return tr._build(with_bg)

# ------------------------------------------------------------------ path shapes
static func _wrap(a: float) -> float:
	return wrapf(a, -PI, PI)

static func _ss(e0: float, e1: float, x: float) -> float:
	return smoothstep(e0, e1, x)

static func bean(u: float) -> Vector2:
	return Vector2(BEAN_A * cos(u), BEAN_B * sin(u) - DENT * exp(-pow(_wrap(u - PI * 0.5) / DENT_W, 2.0)))

static func bean_tan(u: float) -> Vector2:
	return (bean(u + 0.0001) - bean(u - 0.0001)).normalized()

## 0 outside [a, b], 1 inside, smooth edges `edge` x the span wide.
static func _bump(u: float, a: float, b: float, edge: float) -> float:
	var w := (b - a) * edge
	return _ss(a, a + w, u) * (1.0 - _ss(b - w, b, u))

static func _main(u: float) -> Vector3:
	var p := bean(u)
	var uu := _wrap(u)
	var h := HIGH_H * _ss(HIGH_U[0], HIGH_U[1], uu) * (1.0 - _ss(HIGH_U[2], HIGH_U[3], uu))
	return Vector3(p.x, ROAD_Y + h, p.y)

static func _inner(u: float) -> Vector3:            # LOW ROAD: inside (the rider's RIGHT: u runs anticlockwise from above)
	var p := bean(u)
	var tg := bean_tan(u)
	var o := SPLIT * _bump(u, LOW_U[0], LOW_U[1], LOW_EDGE)
	var q := p + Vector2(-tg.y, tg.x) * o
	return Vector3(q.x, ROAD_Y, q.y)              # coplanar with main (collision); drawn 1 cm under

static func _outer(u: float) -> Vector3:            # SKY DECK: outside (the rider's LEFT)
	var p := bean(u)
	var tg := bean_tan(u)
	var o := SPLIT * _bump(u, SKY_U[0], SKY_U[1], SKY_EDGE)
	var q := p + Vector2(tg.y, -tg.x) * o
	var f := (u - SKY_U[0]) / (SKY_U[1] - SKY_U[0])
	var h := SKY_H * _ss(SKY_F[0], SKY_F[1], f) * (1.0 - _ss(SKY_F[2], SKY_F[3], f))
	return Vector3(q.x, ROAD_Y + h, q.y)          # coplanar with main (collision); drawn 1 cm over

## THE DECK: a straight line at DECK_H (u 0 = the front edge, 1 = the end ledge), along the road
## heading at SPLIT_U (= -x there: the bean's top).
static func deck_ends() -> Array:
	var foot := _main(SPLIT_U)
	var d := (bean(PI - SPLIT_U) - bean(SPLIT_U)).normalized()   # the chord over the dent (the bean is mirror-symmetric)
	var a := Vector2(foot.x, foot.z) + d * (SPLIT_L + DECK_GAP)
	var e := _main(DECK_END_U)
	var b := a + d * (d.dot(Vector2(e.x, e.z) - a))
	return [Vector3(a.x, DECK_H, a.y), Vector3(b.x, DECK_H, b.y)]

static func _deck(u: float) -> Vector3:
	var de := deck_ends()
	return (de[0] as Vector3).lerp(de[1], u)

## THE PIN as a dense polyline (built once): [points, cumulative lengths].
static var _pin_cache: Array = []
static func _pin_poly() -> Array:
	if not _pin_cache.is_empty():
		return _pin_cache
	var pts := PackedVector3Array()
	var a := _main(PIN_U[0])
	var ta := dir_at("main", PIN_U[0])
	var b := Vector3(PIN_X, ROAD_Y, PIN_Z0)
	_bez(pts, a, a + ta * PIN_BEZ, b + Vector3.BACK * PIN_BEZ, b)              # entry: turn left, head -z
	var hz := Vector3(PIN_X, ROAD_Y, PIN_ZH)
	_line(pts, b, hz)                                                          # the out leg (THE PIPE)
	var c := Vector3(PIN_X + PIN_R, ROAD_Y, PIN_ZH)
	for i in range(1, 49):                                                     # THE HAIRPIN: -z -> +x -> +z
		var ang := PI * i / 48.0
		pts.append(c + Vector3(-cos(ang), 0, -sin(ang)) * PIN_R)
	var back0 := Vector3(PIN_X + 2.0 * PIN_R, ROAD_Y, PIN_ZH)
	var back1 := Vector3(PIN_X + 2.0 * PIN_R, ROAD_Y, PIN_Z0)
	_line(pts, back0, back1)                                                   # the back leg (THE ROLLERS)
	var d := _main(PIN_U[1])
	var td := dir_at("main", PIN_U[1])
	_bez(pts, back1, back1 + Vector3.BACK * PIN_BEZ, d - td * PIN_BEZ, d)      # merge: turn left into main
	var lens := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		var e := pts[i] - pts[i - 1]
		lens.append(lens[i - 1] + Vector2(e.x, e.z).length())
	for i in pts.size():                                                       # THE ROLLERS: the back leg's height
		var q := pts[i]
		if q.x > PIN_X + PIN_R and q.z > ROLL_Z[0] and q.z < ROLL_Z[1]:
			pts[i].y = ROAD_Y + ROLL_H * pow(sin(PI * 2.0 * (q.z - ROLL_Z[0]) / (ROLL_Z[1] - ROLL_Z[0])), 2.0)
	_pin_cache = [pts, lens]
	return _pin_cache

static func _bez(pts: PackedVector3Array, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	for i in range(0 if pts.is_empty() else 1, 65):
		var t := i / 64.0
		var m := 1.0 - t
		pts.append(p0 * m * m * m + p1 * 3.0 * m * m * t + p2 * 3.0 * m * t * t + p3 * t * t * t)

static func _line(pts: PackedVector3Array, p0: Vector3, p1: Vector3) -> void:
	var n := maxi(1, int(p0.distance_to(p1) / 0.5))
	for i in range(1, n + 1):
		pts.append(p0.lerp(p1, float(i) / n))

## THE PIN at u 0..1 (by length).
static func _pin(u: float) -> Vector3:
	var pl := _pin_poly()
	var pts: PackedVector3Array = pl[0]
	var lens: PackedFloat32Array = pl[1]
	var want := clampf(u, 0.0, 1.0) * lens[-1]
	var i := clampi(lens.bsearch(want), 1, pts.size() - 1)
	var f := (want - lens[i - 1]) / maxf(0.0001, lens[i] - lens[i - 1])
	return pts[i - 1].lerp(pts[i], f)

## The PIN u where its length reaches `z` on a leg: out = the out leg (heading -z), else the back leg.
static func pin_u_at(z: float, out: bool) -> float:
	var pl := _pin_poly()
	var pts: PackedVector3Array = pl[0]
	var lens: PackedFloat32Array = pl[1]
	for i in pts.size():
		var on_leg := pts[i].x < PIN_X + 1.0 if out else pts[i].x > PIN_X + 2.0 * PIN_R - 1.0
		if on_leg and absf(pts[i].z - z) < 0.3 and absf(pts[i].x - (PIN_X if out else PIN_X + 2.0 * PIN_R)) < 0.5:
			return lens[i] / lens[-1]
	return -1.0

static func point(path: String, u: float) -> Vector3:
	match path:
		"deck":
			return _deck(u)
		"low":
			return _inner(u)
		"sky":
			return _outer(u)
		"pin":
			return _pin(u)
	return _main(u)

## Points every STEP m (horizontal) along a path from u0 to u1.
static func dense(path: String, u0: float, u1: float) -> PackedVector3Array:
	var pts := PackedVector3Array([point(path, u0)])
	var u := u0
	while u < u1:
		u += 0.0005
		var p := point(path, u)
		if Vector2(p.x - pts[-1].x, p.z - pts[-1].z).length() >= STEP:
			pts.append(p)
	return pts

## A ROUTE: path pieces [[path, u0, u1], ...] joined into one line (demos + tests follow it).
static func route(segs: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for sg in segs:
		out.append_array(dense(sg[0], sg[1], sg[2]))
	return out

## Demo / test routes (u ranges; main wraps, so u can pass PI).
## Spawn spots: name, path, u, speed. Never inside a ramp (THE DENT at u 1.0 sat in the 9 m split
## ramp once: the rider spawned stuck; a test checks every spot against the ramp's box).
const SPOTS := [["START", "main", -2.15, 0.0], ["HIGH ROAD", "main", -0.15, 14.0], ["LOW ROAD", "low", -0.55, 10.0],
		["SKY DECK", "sky", PI - 0.05, 14.0], ["THE DENT", "main", 1.15, 12.0], ["DOOR 3", "main", PI - 0.4, 10.0],
		["THE SPLIT", "main", 0.55, 22.0], ["THE BEND", "main", 2.55, 22.0],
		["THE CANNON", "pin", 0.12, 26.0], ["THE HAIRPIN", "pin", 0.35, 26.0], ["THE ROLLERS", "pin", 0.6, 26.0]]   # THE PIN   # THE BEND: the left lobe, past the 2.45 kicker (DRIFT demo)

const ROUTES := {
	"track": [["main", -2.15, 1.5]],                                  # START, DOOR 1, HIGH ROAD, the dent
	"low": [["low", -0.55, 1.25], ["main", 1.25, 1.6]],               # LOW ROAD through DOOR 2
	"sky": [["main", 1.15, SKY_U[0]], ["sky", SKY_U[0], SKY_U[1]], ["main", SKY_U[1], SKY_U[1] + 0.6]],
	"deck": [["main", 0.3, SPLIT_U], ["deck", 0.0, 1.0], ["main", DECK_END_U + 0.08, 2.9]],
	"drift": [["main", 2.55, 3.02]],
	"pin": [["main", -2.15, PIN_U[0]], ["pin", 0.0, 1.0], ["main", PIN_U[1], -0.6]],   # THE PIN, START to the HIGH ROAD                                  # DRIFT demo: the left lobe (before DOOR 3)
}

static func span(path: String) -> Array:
	match path:
		"low":
			return LOW_U
		"sky":
			return SKY_U
		"deck", "pin":
			return [0.0, 1.0]
	return [-PI, PI - 0.002]

## The heading at u along a path (horizontal, unit).
static func dir_at(path: String, u: float) -> Vector3:
	var d := point(path, u + 0.002) - point(path, u - 0.002)
	return Vector3(d.x, 0, d.z).normalized()

# ------------------------------------------------------------------ autopilot (demos + tests)
## Steer input that follows `pts` (local), `side` m right of the line, looking `look` points ahead.
static func steer(b: SkateBoard, pts: PackedVector3Array, origin: Vector3, closed: bool, side := 0.0, look := 6) -> float:
	if not b.grounded and not b.grinding:
		return 0.0                                # turn in the air = a SPIN: never steer there
	var p := b.global_position - origin
	var best := 0
	var bd := INF
	for i in pts.size():
		var d := Vector2(pts[i].x - p.x, pts[i].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = i
	var n := pts.size()
	var j := (best + look) % n if closed else mini(best + look, n - 1)
	var j2 := (j + 1) % n if closed else mini(j + 1, n - 1)
	var tg := Vector3(pts[j2].x - pts[j].x, 0, pts[j2].z - pts[j].z).normalized()
	var aim := Vector3(pts[j].x, 0, pts[j].z) + tg.cross(Vector3.UP) * side - Vector3(p.x, 0, p.z)
	var h := Vector3(b.velocity.x, 0, b.velocity.z)
	if h.length() < 1.0:
		h = -b.board.z
		h.y = 0.0
	if aim.length() < 0.1 or h.length() < 0.01:
		return 0.0
	var err := h.signed_angle_to(aim, Vector3.UP)
	return clampf(-err * 2.5, -1.0, 1.0)

## The lane (m right of the road centre) where a door's wings move WITH you: + rate = right.
static func with_spin_side(door: Dictionary) -> float:
	return 4.5 * signf(door.rate)

## Side distance (m, horizontal) from p (local) to the nearest point of pts.
static func off_line(p: Vector3, pts: PackedVector3Array) -> float:
	var bd := INF
	for q in pts:
		bd = minf(bd, Vector2(q.x - p.x, q.z - p.z).length())
	return bd

# ------------------------------------------------------------------ build
func _build(with_bg: bool) -> Dictionary:
	var paths := {
		"main": dense("main", -PI, PI - 0.002),
		"low": dense("low", LOW_U[0], LOW_U[1]),
		"sky": dense("sky", SKY_U[0], SKY_U[1]),
		"deck": dense("deck", 0.0, 1.0),
		"pin": dense("pin", 0.0, 1.0),
	}
	var layout := {"rails": [], "pads": [], "launchers": [], "crests": [], "spots": [], "paths": paths, "doors": []}
	var tiles := _tiles(Color(0.36, 0.38, 0.46), Color(0.31, 0.33, 0.4), Color(0.2, 0.21, 0.27), 0.0625)
	var floor_box := CSGBox3D.new()
	floor_box.size = Vector3(720, 1, 520)
	floor_box.position = Vector3(0, -0.5, 0)
	floor_box.use_collision = true
	floor_box.material = tiles
	add_child(floor_box)
	var kerb := _stripes(Color(0.95, 0.95, 0.92), Color(0.9, 0.2, 0.25), 0.25)
	_road(paths.main, true, 0.0, SkatePark._checker(Color(0.86, 0.86, 0.9), Color(0.62, 0.64, 0.74), 0.125), kerb)
	_road(paths.low, false, -0.01, _tiles(Color(0.25, 0.72, 0.6), Color(0.2, 0.62, 0.52), Color(0.1, 0.3, 0.27), 0.125), kerb)
	_road(paths.sky, false, 0.01, _stripes(Color(0.95, 0.45, 0.75), Color(0.98, 0.86, 0.6), 0.125), kerb)
	_road(paths.pin, false, -0.01, SkatePark._checker(Color(0.98, 0.9, 0.55), Color(0.9, 0.72, 0.35), 0.125), kerb, ROAD_W, PIN_SWEEP)
	var cfoot := Vector3(PIN_X, ROAD_Y - 0.02, CANNON_Z)    # THE CANNON: kicker + launch zone (THE LAUNCH system)
	SkatePark._ramp(self, SkatePark._kicker(KICK_L, KICK_H), 3.0 * K, cfoot, Vector3.FORWARD, SkatePark._checker(Color(0.98, 0.3, 0.35), Color(0.85, 0.2, 0.3), 0.25))
	var cc := cfoot + Vector3.FORWARD * (KICK_L + 1.0)
	layout.launchers.append({"aabb": AABB(Vector3(cc.x - 1.5 * K - 1.0, cc.y - 0.5, cc.z - 8.0), Vector3(3.0 * K + 2.0, KICK_H + 5.0, 16.0)),
			"dir": Vector3.FORWARD, "vy": CANNON_VY, "h_min": CANNON_H[0], "h_max": CANNON_H[1], "roll_max": CANNON_ROLL})
	for cu in [0.25, 0.75]:                                 # THE CRESTS: the two roller tops on the back leg
		var cz: float = ROLL_Z[0] + (ROLL_Z[1] - ROLL_Z[0]) * cu
		var cx := PIN_X + 2.0 * PIN_R
		layout.crests.append({"aabb": AABB(Vector3(cx - ROAD_W * 0.5 - 1.0, ROAD_Y + ROLL_H - 0.5, cz - 1.5), Vector3(ROAD_W + 2.0, 3.0, 3.0)),
				"v_min": ROLL_FLY, "vy_k": ROLL_VY})
	var plum := SkatePark._checker(Color(0.55, 0.3, 0.7), Color(0.45, 0.22, 0.6), 0.25)
	var pipe_l := PIPE_Z[0] - PIPE_Z[1]                     # THE PIPE: two walls along the out leg (heading -z)
	var pipe_c := (PIPE_Z[0] + PIPE_Z[1]) * 0.5
	SkatePark._ramp(self, SkatePark._quarter(PIPE_R, PIPE_DEG, 2.0), pipe_l, Vector3(PIN_X - ROAD_W * 0.5, ROAD_Y - 0.02, pipe_c), Vector3.LEFT, plum)
	SkatePark._ramp(self, SkatePark._quarter(PIPE_R, PIPE_DEG, 2.0), pipe_l, Vector3(PIN_X + ROAD_W * 0.5, ROAD_Y - 0.02, pipe_c), Vector3.RIGHT, plum)
	_road(paths.deck, false, 0.0, SkatePark._checker(Color(0.55, 0.4, 0.95), Color(0.4, 0.3, 0.75), 0.125), kerb, DECK_W)
	var orange0 := SkatePark._checker(Color(0.93, 0.55, 0.2), Color(0.85, 0.47, 0.16), 0.25)
	var sd := dir_at("main", SPLIT_U)
	var sfoot := _main(SPLIT_U) + sd.cross(Vector3.UP) * SPLIT_SIDE
	SkatePark._ramp(self, SkatePark._kicker(SPLIT_L, SPLIT_H), SPLIT_W, sfoot - Vector3.UP * 0.02, sd, orange0)
	var lc := sfoot + sd * (SPLIT_L + 1.0)                  # THE LAUNCH zone: the ramp's top half + past the lip
	var lside := sd.cross(Vector3.UP)
	var lext := (sd * 8.0).abs() + (lside * (SPLIT_W * 0.5 + 1.0)).abs()
	layout.launchers.append({"aabb": AABB(Vector3(lc.x - lext.x, lc.y - 0.5, lc.z - lext.z), Vector3(lext.x * 2.0, SPLIT_H + 5.0, lext.z * 2.0)),
			"dir": (deck_ends()[1] - deck_ends()[0]).normalized(), "vy": LAUNCH_VY, "h_min": LAUNCH_H[0], "h_max": LAUNCH_H[1]})
	var pillar := _stripes(Color(0.98, 0.8, 0.2), Color(0.15, 0.15, 0.2), 0.5)
	var dk: PackedVector3Array = paths.deck                 # deck pillars: at both edges, never on a road
	for i in range(0, dk.size(), 6):
		var dd := dir_at("deck", 0.5)
		for sgn in [-1.0, 1.0]:
			var pp: Vector3 = dk[i] + dd.cross(Vector3.UP) * sgn * (DECK_W * 0.5 - 1.0)
			if off_line(pp, paths.main) < ROAD_W * 0.5 + 2.0 or off_line(pp, paths.sky) < ROAD_W * 0.5 + 2.0:
				continue
			var pc := CSGBox3D.new()
			pc.size = Vector3(1.6, DECK_H - ROAD_T, 1.6)
			pc.position = Vector3(pp.x, (DECK_H - ROAD_T) * 0.5, pp.z)
			pc.use_collision = true
			pc.material = pillar
			add_child(pc)
	for nm in ["main", "sky"]:
		var pts: PackedVector3Array = paths[nm]
		for i in range(0, pts.size(), 6):
			var top := pts[i].y - ROAD_T
			if top < 1.2:
				continue
			var pb := CSGBox3D.new()
			pb.size = Vector3(1.6, top, 1.6)
			pb.position = Vector3(pts[i].x, top * 0.5, pts[i].z)
			pb.use_collision = true
			pb.material = pillar
			add_child(pb)
	# trick kit: kickers on the dent side + bottom, rails on the HIGH ROAD and the LOW ROAD
	var orange := SkatePark._checker(Color(0.93, 0.55, 0.2), Color(0.85, 0.47, 0.16), 0.25)
	for kp in KICKERS:                           # [u on main, side]: never in a side road's lane
		var u: float = kp[0]
		var f := _main(u)
		var d := dir_at("main", u)
		SkatePark._ramp(self, SkatePark._kicker(KICK_L, KICK_H), 3.0 * K, f + d.cross(Vector3.UP) * kp[1] - Vector3.UP * 0.02, d, orange)
	var steel := SkatePark._flat(Color(0.98, 0.84, 0.3))
	for rr in BEAN_RAILS:
		_side_rail(layout, rr[0], rr[1], rr[2], rr[3], rr[4], RAIL_H, steel)
		var lane := entry_lane(rr)                # its ENTRY LANE (the magnet is contact only)
		layout.launchers.append(SkatePark.rail_entry(rr[0], Array(layout.rails[-1].pts), lane[0], lane[1], BEAN_ENTRY[2], BEAN_ENTRY[3], BEAN_ENTRY[4]))
		if with_bg:
			SkatePark._lane_strip(self, lane[2], BEAN_ENTRY[2] * 2.0)
	# the boost pad at the SKY DECK foot
	var pu: float = lerpf(SKY_U[0], SKY_U[1], SKY_F[0] - 0.035)
	var pp := _outer(pu)
	var pd := dir_at("sky", pu)
	SkatePark._pad(self, layout, pp, Vector3(10, 0, 10), pd, PAD_SPEED_1 * sqrt(K))
	# doors
	for dd in DOORS:
		var dp := point(dd.path, dd.u)
		var body := _door(dp, dir_at(dd.path, dd.u))
		doors.append({"body": body, "rate": dd.rate, "phase": dd.phase})
		layout.doors.append({"pos": dp, "dir": dir_at(dd.path, dd.u), "path": dd.path, "rate": dd.rate})
	_tick_doors()
	if with_bg:
		_background()
	# spots: name, path, u, speed
	for sp in SPOTS:
		var p := point(sp[1], sp[2])
		layout.spots.append({"name": sp[0], "pos": p + Vector3.UP * 0.35, "dir": dir_at(sp[1], sp[2]), "speed": sp[3]})
	return layout

## A road: a slab swept along pts, plus visual kerb strips on both edges. Collision is ALWAYS at
## pts (all roads coplanar where they overlap): a 1 cm step between two road slabs tilted the
## contact normal 15 deg (a 30 cm sphere on the step's edge) and hopped + bailed a fast board.
## `vis_dy` != 0: the collision slab is hidden and a no-collision copy is drawn vis_dy higher
## (no z-fight in the overlaps).
func _road(pts: PackedVector3Array, closed: bool, vis_dy: float, mat: Material, kerb: Material, w := ROAD_W, step := SWEEP_STEP) -> void:
	var path := Path3D.new()
	var c := Curve3D.new()                       # smooth (Catmull-Rom handles): straight 2 m pieces gave
	var n := pts.size()                          # tiny convex kinks that FLING a fast board (22 m/s)
	for i in n + (1 if closed else 0):
		var p := pts[i % n]
		var a := pts[(i - 1 + n) % n] if (closed or i > 0) else p
		var b := pts[(i + 1) % n] if (closed or i < n - 1) else p
		var tg := (b - a) / 6.0
		c.add_point(p, -tg, tg)
	path.curve = c
	add_child(path)
	var hw := w * 0.5
	var top := PackedVector2Array([Vector2(-hw, -ROAD_T)])   # top in 2 m strips: a climbing curve twists
	for i in 9:                                              # each quad (inside edge steeper); one 16 m quad
		top.append(Vector2(-hw + w * i / 8.0, 0.0))     # gave 1.5 deg triangle kinks = FLING at speed
	top.append(Vector2(hw, -ROAD_T))
	var slab := _sweep(path, top, mat, true)
	slab.path_interval = step
	slab.path_joined = closed
	if vis_dy != 0.0:
		slab.visible = false
		var vtop := PackedVector2Array()
		for v in top:
			vtop.append(v + Vector2(0, vis_dy))
		var vis := _sweep(path, vtop, mat, false)
		vis.path_interval = SWEEP_STEP
		vis.path_joined = closed
	for s: float in [-1.0, 1.0]:
		var a := hw * s
		var b := (hw - 1.0) * s
		var poly := PackedVector2Array([Vector2(minf(a, b), vis_dy), Vector2(minf(a, b), vis_dy + 0.03), Vector2(maxf(a, b), vis_dy + 0.03), Vector2(maxf(a, b), vis_dy)])
		var kb := _sweep(path, poly, kerb, false)
		kb.path_joined = closed

func _sweep(path: Path3D, poly: PackedVector2Array, mat: Material, collide: bool) -> CSGPolygon3D:
	# the slab samples every SWEEP_STEP m; kerbs (no collision) every STEP
	var cs := CSGPolygon3D.new()
	cs.polygon = poly
	cs.mode = CSGPolygon3D.MODE_PATH
	cs.path_interval_type = CSGPolygon3D.PATH_INTERVAL_DISTANCE
	cs.path_interval = SWEEP_STEP if collide else STEP
	cs.path_rotation = CSGPolygon3D.PATH_ROTATION_PATH
	cs.path_local = true
	cs.material = mat
	cs.use_collision = collide
	add_child(cs)
	cs.path_node = cs.get_path_to(path)
	return cs

## A rail's ENTRY LANE (rr = a BEAN_RAILS row): [lane start, lane end, the paint points every STEP m], on the road
## surface, the rail's side off the path.
static func entry_lane(rr: Array) -> Array:
	var ua := along(rr[1], rr[2], -BEAN_ENTRY[0])
	var ub := along(rr[1], rr[2], -BEAN_ENTRY[1])
	var paint: Array = []
	var u := ua
	while u < ub:
		paint.append(point(rr[1], u) + dir_at(rr[1], u).cross(Vector3.UP) * rr[4])
		u = minf(along(rr[1], u, STEP), ub)
	var qb: Vector3 = point(rr[1], ub) + dir_at(rr[1], ub).cross(Vector3.UP) * rr[4]
	paint.append(qb)
	return [paint[0], qb, paint]

## The u `m` metres (horizontal) along a path from u (m < 0 = back).
static func along(path: String, u: float, m: float) -> float:
	var s := 0.0
	var du := 0.0005 * signf(m)
	var prev := point(path, u)
	while s < absf(m):
		u += du
		var p := point(path, u)
		s += Vector2(p.x - prev.x, p.z - prev.z).length()
		prev = p
	return u

## A grind rail `side` m right of a path, h m over it, from u0 to u1.
func _side_rail(layout: Dictionary, nm: String, path: String, u0: float, u1: float, side: float, h: float, mat: Material) -> void:
	var pts: Array = []
	var n := 24
	for i in n + 1:
		var u := lerpf(u0, u1, float(i) / n)
		var p := point(path, u)
		var d := dir_at(path, u)
		pts.append(p + d.cross(Vector3.UP) * side + Vector3.UP * h)
	SkatePark._rail(self, layout, nm, pts, mat)   # (posts run from y 0: on the HIGH ROAD they pass
                                                  # through the slab, thin sticks under it)

## A revolving door at p, road heading d: the turning wings + the drum.
func _door(p: Vector3, d: Vector3) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = true
	body.add_to_group("skate_door")
	body.position = p
	add_child(body)
	var hazard := _stripes(Color(1, 0.84, 0.15), Color(0.12, 0.12, 0.16), 1.0)
	for i in WINGS:
		var a := i * TAU / WINGS
		var off := Vector3(cos(a), 0, sin(a)) * (DOOR_R * 0.5 + 0.4)
		var bs := BoxShape3D.new()
		bs.size = Vector3(DOOR_R - 0.8, DOOR_H, 0.5)
		var col := CollisionShape3D.new()
		col.shape = bs
		col.transform = Transform3D(Basis(Vector3.UP, -a), off + Vector3.UP * DOOR_H * 0.5)
		body.add_child(col)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bs.size
		mi.mesh = bm
		mi.material_override = hazard
		mi.transform = col.transform
		body.add_child(mi)
	var hub := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.8
	cy.height = DOOR_H + 0.6
	hub.shape = cy
	hub.position = Vector3.UP * (DOOR_H + 0.6) * 0.5
	body.add_child(hub)
	var hm := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.8
	cm.bottom_radius = 0.8
	cm.height = DOOR_H + 0.6
	hm.mesh = cm
	hm.material_override = SkatePark._flat(Color(0.15, 0.15, 0.2))
	hm.position = hub.position
	body.add_child(hm)
	# the drum: a ring wall with two openings along the road, a lintel over them
	var drum := CSGCylinder3D.new()
	drum.radius = DOOR_R + 1.1
	drum.height = DOOR_H + 1.4
	drum.sides = 32
	drum.use_collision = true
	drum.material = SkatePark._checker(Color(0.3, 0.32, 0.6), Color(0.22, 0.24, 0.5), 0.5)
	drum.position = p + Vector3.UP * (DOOR_H + 1.4) * 0.5
	drum.rotation.y = atan2(-d.x, -d.z)
	add_child(drum)
	var inner := CSGCylinder3D.new()
	inner.operation = CSGShape3D.OPERATION_SUBTRACTION
	inner.radius = DOOR_R + 0.4
	inner.height = DOOR_H + 3.0
	inner.sides = 32
	drum.add_child(inner)
	var ow := 2.0 * (DOOR_R + 1.1) * sin(deg_to_rad(DOOR_OPEN_DEG))
	var cut := CSGBox3D.new()
	cut.operation = CSGShape3D.OPERATION_SUBTRACTION
	cut.size = Vector3(ow, DOOR_H + 0.2, (DOOR_R + 3.0) * 2.0)
	cut.position = Vector3(0, -0.7 - 0.1, 0)
	drum.add_child(cut)
	return body

func _tick_doors() -> void:
	for d in doors:
		var b: AnimatableBody3D = d.body
		b.rotation.y = d.phase + d.rate * t

func _physics_process(dt: float) -> void:
	t += dt
	_tick_doors()

func _process(dt: float) -> void:
	for c in bg:
		var nd: Node3D = c.node
		nd.rotate(c.axis, c.rate * dt)

## Floating cubes far out: each is a CUT cube (a box minus slots / notches / a hole) or MERGED
## blocks (2-4 boxes in one union). Checkers, stripes, tiles. They turn slowly. No collision.
func _background() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pal := [
		SkatePark._checker(Color(0.95, 0.4, 0.55), Color(0.98, 0.85, 0.9), 0.05),
		_stripes(Color(0.3, 0.8, 0.85), Color(0.12, 0.25, 0.45), 0.08),
		_tiles(Color(0.98, 0.78, 0.3), Color(0.92, 0.66, 0.2), Color(0.45, 0.25, 0.1), 0.04),
		SkatePark._checker(Color(0.55, 0.45, 0.95), Color(0.25, 0.2, 0.5), 0.05),
		_stripes(Color(0.98, 0.98, 0.95), Color(0.95, 0.35, 0.3), 0.06),
		_tiles(Color(0.5, 0.9, 0.6), Color(0.4, 0.8, 0.5), Color(0.1, 0.35, 0.2), 0.05),
	]
	var count := 18
	for i in count:
		var ang := TAU * i / count + rng.randf_range(-0.12, 0.12)
		var r := rng.randf_range(270.0, 460.0)
		var s := rng.randf_range(26.0, 70.0)
		var root := CSGCombiner3D.new()
		root.position = Vector3(cos(ang) * r * 1.2, rng.randf_range(35.0, 150.0), sin(ang) * r)
		root.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		root.material_override = pal[i % pal.size()]
		add_child(root)
		var main := CSGBox3D.new()
		main.size = Vector3.ONE * s
		root.add_child(main)
		if i % 2 == 0:                           # CUT: slots, a corner notch, a hole
			for k in rng.randi_range(1, 3):
				var cut := CSGBox3D.new()
				cut.operation = CSGShape3D.OPERATION_SUBTRACTION
				var axis := k % 3
				var sz := Vector3.ONE * s * 1.2
				sz[axis] = s * rng.randf_range(0.14, 0.3)
				sz[(axis + 1) % 3] = s * rng.randf_range(0.3, 0.6)
				cut.size = sz
				cut.position = Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * s
				root.add_child(cut)
			var notch := CSGBox3D.new()
			notch.operation = CSGShape3D.OPERATION_SUBTRACTION
			notch.size = Vector3.ONE * s * 0.5
			notch.position = Vector3(0.5, 0.5, 0.5) * s
			root.add_child(notch)
		else:                                    # MERGED: more blocks in one union
			for k in rng.randi_range(2, 4):
				var bl := CSGBox3D.new()
				bl.size = Vector3(rng.randf_range(0.3, 0.8), rng.randf_range(0.3, 0.8), rng.randf_range(0.3, 0.8)) * s
				var o := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * s * 0.55
				bl.position = o
				root.add_child(bl)
			var hole := CSGBox3D.new()             # one cut through the merged block too
			hole.operation = CSGShape3D.OPERATION_SUBTRACTION
			hole.size = Vector3(s * 0.25, s * 2.0, s * 0.25)
			root.add_child(hole)
		var axis_v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		bg.append({"node": root, "axis": axis_v, "rate": rng.randf_range(0.04, 0.16) * (1 if i % 3 else -1)})

# ------------------------------------------------------------------ materials (world triplanar, nearest = chunky)
static func _tex_mat(img: Image, scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 1.0
	return m

## 2-colour stripes, 4 texels a period: 1 texel = 1 / (4 x scale) m.
static func _stripes(a: Color, b: Color, scale: float) -> StandardMaterial3D:
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	for y in 4:
		for x in 4:
			img.set_pixel(x, y, a if ((x + y) % 4) < 2 else b)   # diagonal: reads on every face
	return _tex_mat(img, scale)

## Tiles: 8x8 texels, 4 tiles of 2 shades with 1-texel grout.
static func _tiles(a: Color, b: Color, grout: Color, scale: float) -> StandardMaterial3D:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 8:
			var c := a if (x / 4 + y / 4) % 2 == 0 else b
			if x % 4 == 0 or y % 4 == 0:
				c = grout
			img.set_pixel(x, y, c)
	return _tex_mat(img, scale)
