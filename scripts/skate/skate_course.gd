class_name SkateCourse
extends RefCounted
## COURSE READING for THE BEAN (docs/riders-gameplay-notes.md; T 2026-12-08: "Everything except blur ...").
## Shapes from Riders gameplay frames, our own rules and look:
##   TURNS    hard turns found from the path shape (radius under TURN_R). A rider heading into one
##            gets a SIGN ~SIGN_LEAD s before it (SkateFeed.warn_turn). Chevron boards stand on the
##            outside of each hard turn (built by SkateTrack).
##   SECTIONS named entries (THE PIN, LOW ROAD ...): passing one shows a BANNER (SkateFeed).
##   BITS     small gems in ARCS across the road that draw the fast line. A bit = BIT_FLOW FLOW;
##            a whole arc = ARC_FLOW more + "FULL ARC!". An arc comes back ARC_BACK s after its last pick.
##            No currency: they feed FLOW (the boost meter) only.
## Pure logic: the scene draws bits + the sign; tests check it headless.

const TURN_R := 27.0            # a turn tighter than this radius (m) is HARD (every bean curve is 31 m+)
const TURN_MIN_DEG := 135.0     # ... and turns at least this much in total (T 2026-12-09 drift turns: a 90 at the DRIFT radius is read by the drift, not signed; was 45)
const SIGN_LEAD := 0.9          # the sign shows this long (s at the current speed) before the turn ...
const SIGN_MIN_D := 6.0         # ... but not inside the last few metres (you are in it)
const SIGN_SIDE := 12.0         # the rider must be within this of the line into the turn (m)
const SECTION_R := 9.0          # a section entry triggers within this distance (m)
const BIT_R := 2.2              # pickup radius (m): bits are ~3 px at 1/3 res and 26+ m/s: generous
const BIT_H := 1.0              # bits float this high over the road (m)
const BIT_FLOW := 2.0           # FLOW per bit (FLOW_MAX 100)
const ARC_FLOW := 12.0          # FLOW for a whole arc
const ARC_BACK := 12.0          # an arc respawns this long after its last pick (s)
const ARC_N := 8                # bits per arc
const ARC_LEN := 24.0           # an arc spans this much road (m) ...
const ARC_SWING := 0.36         # ... and swings this share of ROAD_W either side of the centre

## [path, u, side]: arcs swing from `side` (+1 = right edge) through the centre to the other edge.
const ARCS := [["main", -1.75, 1.0], ["main", -0.45, -1.0], ["main", 0.35, 1.0], ["main", 2.05, -1.0],
		["pin", 0.45, 1.0], ["low", -0.2, -1.0]]
## [name, path, u]
const SECTIONS := [["THE PIN", "pin", 0.1], ["THE ROLLERS", "pin", 0.56], ["LOW ROAD", "low", -0.53],
		["SKY DECK", "sky", PI - 0.08], ["THE DECK", "deck", 0.04], ["HIGH ROAD", "main", -0.2]]

var turns: Array = []           # [{pos, dir, side (-1 left / +1 right), deg, r, end, run (the turn's own path points)}]
var sections: Array = []        # [{name, pos, dir}]
var arcs: Array = []            # [{bits: [{pos, taken}], back}]
var bits_taken := 0             # total picked (HUD)
var _sec_in := {}               # section name -> inside its radius last tick

signal bit_taken
signal arc_done

## Build from the track's dense paths (layout.paths). Turns come from the path SHAPE, not a list.
## `spec` (THE CIRCUIT, SkateCircuit.course_spec()): {"sections": [{name, pos, dir}], "arcs": [[bit pos, ...]]}
## replaces the bean's SECTIONS / ARCS lists.
func setup(paths: Dictionary, spec := {}) -> void:
	turns.clear()
	for pn in paths:
		turns.append_array(find_turns(paths[pn]))
	sections.clear()
	arcs.clear()
	if not spec.is_empty():
		sections = spec.sections.duplicate(true)
		for bl in spec.arcs:
			var sbits := []
			for bp in bl:
				sbits.append({"pos": bp, "taken": false})
			arcs.append({"bits": sbits, "back": 0.0})
		return
	for s in SECTIONS:
		sections.append({"name": s[0], "pos": SkateTrack.point(s[1], s[2]), "dir": SkateTrack.dir_at(s[1], s[2])})
	for a in ARCS:
		var bits := []
		for i in ARC_N:
			var k := float(i) / (ARC_N - 1)
			var ui := u_along(a[0], a[1], (k - 0.5) * ARC_LEN)   # follows the curve: bits stay on the road
			var p := SkateTrack.point(a[0], ui)
			var right := SkateTrack.dir_at(a[0], ui).cross(Vector3.UP).normalized()
			var off: float = a[2] * cos(k * PI) * ARC_SWING * SkateTrack.ROAD_W   # edge -> centre -> other edge
			bits.append({"pos": p + right * off + Vector3.UP * BIT_H, "taken": false})
		arcs.append({"bits": bits, "back": 0.0})

## The u `dist` m (horizontal, signed) along a path from u.
static func u_along(path: String, u: float, dist: float) -> float:
	var du := 0.0005 * signf(dist)
	var walked := 0.0
	var prev := SkateTrack.point(path, u)
	while walked < absf(dist) and du != 0.0:
		u += du
		var q := SkateTrack.point(path, u)
		walked += Vector2(q.x - prev.x, q.z - prev.z).length()
		prev = q
	return u

## Hard turns in a polyline: runs where the radius stays under TURN_R, turning TURN_MIN_DEG+ in all.
static func find_turns(pts: PackedVector3Array) -> Array:
	var out := []
	var run_start := -1
	var run_deg := 0.0
	var run_sgn := 0.0
	var run_rmin := INF
	for i in range(1, pts.size() - 1):
		var a := Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z)
		var b := Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z)
		if a.length() < 0.01 or b.length() < 0.01:
			continue
		var ang := a.angle_to(b)                  # + = clockwise on screen = a RIGHT turn seen from above (x right, z down)
		var seg := (a.length() + b.length()) * 0.5
		var r := seg / maxf(absf(ang), 0.0001)
		var hard := r < TURN_R and (run_start < 0 or signf(ang) == run_sgn)
		if hard:
			if run_start < 0:
				run_start = i
				run_deg = 0.0
				run_sgn = signf(ang)
				run_rmin = INF
			run_deg += rad_to_deg(absf(ang))
			run_rmin = minf(run_rmin, r)
		if (not hard or i == pts.size() - 2) and run_start >= 0:
			if run_deg >= TURN_MIN_DEG:
				var d := pts[run_start] - pts[run_start - 1]
				d.y = 0.0
				out.append({"pos": pts[run_start], "dir": d.normalized(), "side": int(run_sgn), "deg": run_deg, "r": run_rmin,
					"end": pts[i], "run": pts.slice(run_start - 1, i + 1)})
			run_start = -1
	return out

## The turn the rider is heading into within SIGN_LEAD s, as its side (-1 / +1); 0 = none.
func turn_ahead(p: Vector3, v: Vector3) -> int:
	var spd := Vector2(v.x, v.z).length()
	if spd < 3.0:
		return 0
	var h := Vector3(v.x, 0, v.z) / spd
	for t in turns:
		var to: Vector3 = t.pos - p
		to.y = 0.0
		var ahead: float = to.dot(t.dir)                # distance to the turn along its entry line
		var side: float = (to - t.dir * ahead).length()
		if ahead > SIGN_MIN_D and ahead < spd * SIGN_LEAD + SIGN_MIN_D and side < SIGN_SIDE and h.dot(t.dir) > 0.7 \
				and absf(p.y - t.pos.y) < 4.0:
			return t.side
	return 0

## Sections entered this tick (names). A section fires once per entry (inside its radius, moving along it).
func sections_hit(p: Vector3, v: Vector3) -> Array:
	var hit := []
	for s in sections:
		var inside: bool = p.distance_to(s.pos) < SECTION_R and v.dot(s.dir) > 0.0
		if inside and not _sec_in.get(s.name, false):
			hit.append(s.name)
		_sec_in[s.name] = inside
	return hit

## Pick up bits near p; returns the FLOW earned this tick. Arcs respawn after ARC_BACK s.
func tick(dt: float, p: Vector3, v: Vector3) -> float:
	_mark_missed(p, v)
	var gain := 0.0
	for a in arcs:
		var left := 0
		var picked := false
		for bt in a.bits:
			if bt.taken:
				continue
			if p.distance_to(bt.pos) < BIT_R:
				bt.taken = true
				bits_taken += 1
				gain += BIT_FLOW
				picked = true
				bit_taken.emit()
			else:
				left += 1
		if picked:
			a.back = ARC_BACK
			if left == 0 and not a.get("missed", false):
				gain += ARC_FLOW
				arc_done.emit()
		if not picked and a.back > 0.0:
			a.back -= dt
			if a.back <= 0.0:
				for bt in a.bits:
					bt.taken = false
				a.missed = false
	return gain

## An arc counts as FULL only if no bit was passed by: a bit left behind marks the arc missed.
func _mark_missed(p: Vector3, v: Vector3) -> void:
	for a in arcs:
		if a.get("missed", false):
			continue
		var any_taken := false
		for bt in a.bits:
			any_taken = any_taken or bt.taken
		if not any_taken:
			continue
		for bt in a.bits:
			if not bt.taken and (bt.pos - p).dot(v) < -BIT_R and p.distance_to(bt.pos) < 30.0:
				a.missed = true
