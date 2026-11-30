class_name DfSegment
extends RefCounted
## A LINEAR SEGMENT as its own little level (T, 2026-11-30): "the linear segments should be 40
## second linear levels you get teleported to ... it needs to be new area and a new instance
## basically. We can cheese this by having them load in rectangles/hallways under the map".
## The cheese here: the level is built far OFF the map (ORIGIN_OFF east of the arena), where the
## world is out of fog range. The renderer swaps the floor (a cloud sea) and the sky colours, and
## draws only this level's props. DfGame runs it on its rail (rail_pts / rail_len).
##   path   gentle S-curves, length = speed x SECONDS
##   arches stone frames over the path every ARCH_EVERY m: the HALLWAY. Their opening is wider
##          than your move box, so they frame the lane and never hit you.
##   rocks  floating rocks INSIDE your move box: the obstacles (they cost hull, no crash)
##   isles  islands passing at the sides (scenery; windmills turn)
## Zone 2 theme: "CLOUD RIVER", a sunset over a sea of cloud. Other zones add themes later.

const SECONDS := 40.0
const ORIGIN_OFF := 14000.0          # m east of the arena centre: far past the fog
const ALT := 150.0
const ARCH_EVERY := 380.0
const ROCK_EVERY := 260.0
const LEAD_IN := 250.0               # m before the first prop / spawn
const ARCH_PAD := 18.0               # opening = move box + this (so arches only frame the lane)
const ARCH_T := 14.0                 # pillar / lintel thickness (m)
const THEMES := {
	2: {"name": "CLOUD RIVER",
		"floor": [Color("ffd2b0"), Color("f3eaff"), Color("b9a6e8")],     # peach / cloud white / lavender
		"sky_top": Color("3e2f86"), "sky_mid": Color("b47ac2"), "horizon": Color("ffc08e"),
		"fog": Color(1.0, 0.78, 0.62, 0.6), "stone": Color("b8a48c"), "stone_d": Color("7a6656")},
}

## SPAWN LISTS (T, 2026-11-30: "Create a spawn list"). One timed script per theme, Star Fox style:
## [t (s into the segment), formation, kind, count, radio line ("" = none)]. A group appears
## AHEAD m up the lane (about 2.5 s before it reaches you), or behind you for "tail".
##   line    abreast across the lane, coming at you
##   v       a V, lead in the middle (fighters shoot)
##   pincer  two groups from both sides, angled in
##   swarm   a loose cluster (offset to one side)
##   wall    a HELD fence that fills the lane, one gap (fly the gap or shoot a hole)
##   tail    from BEHIND you: they overtake (kamikazes ram)
const AHEAD := 650.0
const SCRIPTS := {
	2: [
		[2.5, "line", "drone", 5, ""],
		[6.0, "v", "fighter", 3, "Fighters, dead ahead."],
		[9.5, "swarm", "drone", 8, ""],
		[12.5, "pincer", "fighter", 4, "Both sides!"],
		[16.0, "wall", "drone", 20, "Mine fence. Find the gap or make one."],
		[22.0, "tail", "kamikaze", 2, "Two on your six! Roll!"],
		[25.0, "v", "fighter", 5, ""],
		[28.5, "swarm", "drone", 10, ""],
		[31.5, "pincer", "kamikaze", 6, "Rammers, both sides."],
		[35.0, "wall", "drone", 20, ""],
		[35.5, "v", "fighter", 3, "Last push. Give it everything."],
	],
}
const PERFECT_MARROW := 10           # every enemy in the script down

var zone := 2
var theme: Dictionary = THEMES[2]
var origin := Vector3.ZERO
var pts := PackedVector3Array()
var lens := PackedFloat32Array()
var arches: Array = []               # {pos, t (tangent), r (right), w (half width), h (half height)}
var rocks: Array = []                # {pos, r}
var isles: Array = []                # {pos, r, depth, kind, yaw}

static func center_of(arena_center: Vector3) -> Vector3:
	return Vector3(arena_center.x + ORIGIN_OFF, 0.0, arena_center.z)

## box = DfGame.RAIL_BOX (half width, half height of where the stick can put you).
func build(z: int, arena_center: Vector3, speed: float, box: Vector2, seed_v: int) -> void:
	zone = z
	theme = THEMES.get(z, THEMES[2])
	origin = center_of(arena_center)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var total := speed * SECONDS
	pts = PackedVector3Array()
	lens = PackedFloat32Array()
	var tot := 0.0
	var s := 0.0
	var ph := rng.randf() * TAU
	while s <= total + 8.0:
		var q := origin + Vector3(220.0 * sin(s / 700.0 + ph), ALT + 45.0 * sin(s / 520.0 + ph * 0.7), -s)
		if not pts.is_empty():
			tot += q.distance_to(pts[pts.size() - 1])
		pts.append(q)
		lens.append(tot)
		s += 8.0
	arches.clear()
	rocks.clear()
	isles.clear()
	var a := LEAD_IN
	while a < tot - 120.0:                  # arches run up to the EXIT gate
		var fr := frame_at(a)
		arches.append({"pos": fr[0], "t": fr[1], "r": fr[2], "w": box.x + ARCH_PAD, "h": box.y + ARCH_PAD})
		a += ARCH_EVERY
	var k := LEAD_IN + ROCK_EVERY * 0.5
	while k < tot - 200.0:
		var fr2 := frame_at(k)
		var off := Vector2(rng.randf_range(-box.x, box.x) * 0.85, rng.randf_range(-box.y, box.y) * 0.85)
		rocks.append({"pos": fr2[0] + fr2[2] * off.x + Vector3.UP * off.y, "r": rng.randf_range(10.0, 15.0)})
		k += ROCK_EVERY * rng.randf_range(0.8, 1.2)
	var i := 120.0
	var side := 1.0
	while i < tot + 300.0:
		var fr3 := frame_at(minf(i, tot))
		var r := rng.randf_range(45.0, 95.0)
		var kinds := ["plain", "windmill", "plain", "sniper"]
		var p: Vector3 = fr3[0] + fr3[2] * side * rng.randf_range(box.x + r + 90.0, box.x + r + 320.0) + Vector3.UP * rng.randf_range(-90.0, 40.0)
		isles.append({"pos": p, "r": r, "depth": r * 1.1, "kind": kinds[rng.randi() % kinds.size()], "yaw": rng.randf() * TAU})
		side = -side
		i += rng.randf_range(160.0, 260.0)

func script() -> Array:
	return SCRIPTS.get(zone, SCRIPTS[2])

## Enemy count of the whole script (for the "n / total DOWN" tally).
func script_total() -> int:
	var n := 0
	for ev in script():
		n += int(ev[3]) - (4 if ev[1] == "wall" else 0)
	return n

## Where each plane of one event starts: [[kind, pos, yaw, hold], ...]. s_here = your distance.
func formation(ev: Array, s_here: float, box: Vector2, rng: RandomNumberGenerator) -> Array:
	var form: String = ev[1]
	var kind: String = ev[2]
	var n: int = ev[3]
	var tail := form == "tail"
	var fr := frame_at(clampf(s_here + (-260.0 if tail else AHEAD), 0.0, total()))
	var c: Vector3 = fr[0]
	var t: Vector3 = fr[1]
	var r: Vector3 = fr[2]
	var face := -t if not tail else t                        # come at you / overtake you
	var yaw := atan2(-face.x, -face.z)
	var out: Array = []
	match form:
		"line":
			for k in n:
				var x := lerpf(-box.x, box.x, (k + 0.5) / n)
				out.append([kind, c + r * x, yaw, false])
		"v":
			for k in n:
				var row := (k + 1) / 2
				var side := 0.0 if k == 0 else (1.0 if k % 2 == 1 else -1.0)
				out.append([kind, c + r * side * row * 26.0 + t * row * 30.0 + Vector3.UP * row * 4.0, yaw, false])
		"pincer":
			for k in n:
				var sd := 1.0 if k % 2 == 0 else -1.0
				var p := c + r * sd * (box.x + 140.0 + (k / 2) * 30.0) + Vector3.UP * rng.randf_range(-15.0, 15.0)
				var to := (c - t * 200.0) - p
				out.append([kind, p, atan2(-to.x, -to.z), false])
		"swarm":
			var off := r * (box.x * 0.5 if rng.randf() < 0.5 else -box.x * 0.5) + Vector3.UP * rng.randf_range(-box.y, box.y) * 0.5
			for k in n:
				out.append([kind, c + off + Vector3(rng.randf_range(-25, 25), rng.randf_range(-15, 15), rng.randf_range(-25, 25)), yaw, false])
		"wall":                                                 # 5 x 4 fence, a 2 x 2 gap
			var gx := rng.randi_range(0, 3)
			var gy := rng.randi_range(0, 2)
			for ix in 5:
				for iy in 4:
					if (ix == gx or ix == gx + 1) and (iy == gy or iy == gy + 1):
						continue
					var x2 := lerpf(-box.x, box.x, ix / 4.0)
					var y2 := lerpf(-box.y, box.y, iy / 3.0)
					out.append([kind, c + r * x2 + Vector3.UP * y2, yaw, true])
		"tail":
			for k in n:
				out.append([kind, c + r * (k * 2 - 1) * 20.0, yaw, false])
	return out

## The finish line: an EXIT hex gate on the lane at the very end. [centre, tangent]
func exit_gate() -> Array:
	var fr := frame_at(maxf(0.0, total() - 2.0))
	return [fr[0], fr[1]]

func total() -> float:
	return lens[lens.size() - 1] if not lens.is_empty() else 0.0

func point(s: float) -> Vector3:
	var i := clampi(lens.bsearch(s), 1, pts.size() - 1)
	return pts[i - 1].lerp(pts[i], clampf((s - lens[i - 1]) / maxf(0.01, lens[i] - lens[i - 1]), 0.0, 1.0))

## [point, tangent, right] at distance s along the path.
func frame_at(s: float) -> Array:
	var p := point(s)
	var t := point(minf(s + 6.0, total())) - p
	t = t.normalized() if t.length() > 0.01 else Vector3.FORWARD
	return [p, t, t.cross(Vector3.UP).normalized()]

## Rock in the lane? (arches are wider than the move box; isles are outside it)
func hit(p: Vector3, margin := 0.0) -> bool:
	for r in rocks:
		if p.distance_to(r.pos) < float(r.r) + margin:
			return true
	for a in arches:
		var d: Vector3 = p - a.pos
		if absf(d.dot(a.t)) < ARCH_T * 0.5:
			var x := absf(d.dot(a.r))
			var y := d.y
			var in_pillar := x > float(a.w) and x < float(a.w) + ARCH_T and y > -float(a.h) - 80.0 and y < float(a.h) + ARCH_T
			var in_top := y > float(a.h) and y < float(a.h) + ARCH_T and x < float(a.w) + ARCH_T
			if in_pillar or in_top:
				return true
	return false
