class_name SkatePark
## The test park for the skate physics test (docs/skate-test.md). Built from CSG shapes with
## collision. Every ramp is a 2D side profile (u = along the run, y = up) pushed out sideways.
## Start: (0, 0, 0), facing -Z (north). Layout, seen from above:
##
##            [ NORTH QUARTER PIPE  z -110 ]
##   [BANK x-35]        [kicker x12 z-60]       [ HALF PIPE x 30, runs along X ]
##   [GAP: launch x-14 z-30, gap 4 m, landing]  [kicker x0 z-20]
##   [MEGA x-100]               START (0,0,0)         [RAIL GARDEN x 55..125]
##   [SPINE x-50 z30]   [ SOUTH QUARTER PIPE  z +20 ]     [BIG HALF PIPE x 70 z 70]
##
## build() returns the LAYOUT (parent-local): "rails" (grind lines), "pads" (boost), "spots" (spawns).

const START := Vector3(0, 0.35, 0)
const KICKER := Vector3(0, 0, -20)              # foot of the kicker; it rises to -Z
const KICKER_L := 3.0
const KICKER_H := 1.0
const GAP_X := -14.0
const GAP_LAUNCH_Z := -30.0                     # foot of the launch ramp
const GAP_L := 5.0
const GAP_H := 1.6
const GAP := 4.0                                # open gap between the lip and the landing deck
const NORTH_QP_Z := -110.0                      # foot of the north quarter pipe
const SOUTH_QP_Z := 20.0
const QP_R := 3.4                               # quarter pipe transition radius
const QP_DEG := 86.0                            # quarter pipe: the top of the curve is this steep
const HP_X := 30.0                              # half pipe centre (x)
const HP_Z := -40.0
const HP_FLAT := 6.0

# pass 3 (T 2026-12-06: "Next pass more items grind rails interesting things. Jumps and halfpipes
# more exaggerated")
const FLOOR_SIZE := 300.0
const RAIL_X := 60.0                            # flat rail: x 60, z -5 .. -35, top 0.55 m
const RAIL_H := 0.55
const KINK_X := 75.0
const LEDGE_X := 90.0
const CURVE_C := Vector3(110, 0, -60)           # curved rail: a half circle round this point
const CURVE_R := 14.0
const HIGH_KICK_Z := -60.0                      # kicker (x 60, foot here) up onto a 1.6 m rail. Was -50 / -56: the FLAT
const HIGH_RAIL_Z := -66.0                      # RAIL's 20 m/s exit air flew 13 m, into the HIGH RAIL's entry lane (caught onto it)
const MEGA_X := -100.0
const MEGA_H := 12.0                            # the drop-in tower
const MEGA_KICK_Z := 20.0                       # foot of the mega kicker (rises to -Z): 20 m run-out
const MEGA_KICK_L := 6.0
const MEGA_KICK_H := 3.0
const MEGA_GAP := 9.0
const BIG_HP := Vector3(70, 0, 70)              # big half pipe centre; runs along X
const BIG_HP_R := 5.5
const BIG_HP_DEG := 88.0
const BIG_HP_FLAT := 8.0
const BIG_HP_DROP_DEG := 86.0                   # the BIG PIPE spot: on the wall, near the coping
const SPINE := Vector3(-50, 0, 30)              # spine ridge; quarters face +X and -X
const SPINE_R := 3.0
const SPINE_DEG := 55.0                         # shallow top: you TRANSFER over, not vert

# T 2026-12-08: "Make a tall spring shaped rail for testing purposes, you should lean visually when
# on the rails but your jump isn't effecyed". A helix round a mast: a short straight lead-in at the
# foot, SPRING_TURNS turns up, then a straight run-out at the top that points OUT, away from the
# loop below (else the air magnet locks a fall from the top back onto the last turn: an endless ride).
const SPRING_C := Vector3(125, 0, -140)         # mast (1x); entry at x C.x + R, heading -Z
const SPRING_R := 8.0
const SPRING_N := 24                            # points per turn (15 deg each)
const SPRING_STEPS := 80                        # 3 1/3 turns: the top run-out heads back INTO the park (3 whole
                                                # turns ended heading north: the landing rolled off the floor edge)
const SPRING_RISE := 4.5                        # per turn (m, 1x): top 15.6 m (31 m in the game park)
const SPRING_LEAD := 10.0                       # straight lead-in at the foot (m)
const SPRING_OUT := 10.0                        # straight run-out at the top: ends 4.8 m off the loop

## RAIL ENTRY LANES (T 2026-12-14: "The magnet needs to be like 0.01 meters and very weak"): the grind
## magnet is deck CONTACT only, so a rail is hit BY DESIGN, the CIRCUIT model (SkateCircuit.RAIL_ENTRY):
## a painted lane in front of each rail start; a pop in it rides ONE set arc onto the rail (a line, side
## 0 = it lands ON the rail = it locks). Outside the lane a pop is a free ollie. 1x metres (x k in the game):
## zone from (m before the rail start), to (m before), lane half width, landing (m into the rail), apex.
## The half width stays under 0.45 m (1x): the 0.5 m-beside test ollie (rail_near) must stay free.
const RAIL_ENTRY := [8.0, 0.7, 0.4, 1.5, 0.5]
const LANE_C := [Color(0.98, 0.84, 0.3), Color(0.12, 0.1, 0.16)]   # the lane paint: rail yellow + dark bands

## Pass 6 (T 2026-12-07: "I want faster and bigger" / "Kirby air ride speed and scale"): the park is
## built at 1x into a child node scaled by k (DEFAULT_K in the game, 1 in the base tests). The rider
## does NOT scale: a small rider in a big park. SkateBoard.set_world_scale(k) scales its speeds by
## sqrt(k) (the scale law: same gravity, every arc and pipe keeps its shape). The returned layout
## is in parent-local metres AT scale k.
const DEFAULT_K := 2.0

static func build(parent: Node3D, k := 1.0) -> Dictionary:
	var root := Node3D.new()
	root.name = "Park"
	root.scale = Vector3.ONE * k
	parent.add_child(root)
	var l1 := _build_1x(root)
	var sk := sqrt(k)
	var out := {"rails": [], "pads": [], "spots": [], "launchers": []}
	for r in l1.rails:
		var pts := PackedVector3Array()
		for q in r.pts:
			pts.append(q * k)
		out.rails.append({"name": r.name, "kind": r.kind, "pts": pts})
	for pd in l1.pads:
		var bb: AABB = pd.aabb
		out.pads.append({"aabb": AABB(bb.position * k, bb.size * k), "dir": pd.dir, "speed": pd.speed * sk})
	for ln in l1.launchers:                         # RAIL ENTRY lanes: every length x k (the arc keeps its shape)
		var lb: AABB = ln.aabb
		var lw: Dictionary = ln.duplicate(true)
		lw.aabb = AABB(lb.position * k, lb.size * k)
		lw.lane = [ln.lane[0] * k, ln.lane[1] * k, ln.lane[2] * k]
		lw.line.pop = [ln.line.pop[0] * k, ln.line.pop[1] * k]
		lw.line.centre = ln.line.centre * k
		out.launchers.append(lw)
	for sp in l1.spots:
		var o: Dictionary = sp.duplicate()
		if sp.has("wall_n"):
			var w := wall_spot(sp.foot * k, sp.rise, sp.r * k, sp.deg)
			o.pos = w.pos
		else:
			var p: Vector3 = sp.pos
			o.pos = Vector3(p.x * k, (p.y - 0.35) * k + 0.35, p.z * k)   # the rider radius does not scale
		if sp.has("speed"):
			o.speed = sp.speed * sk
		out.spots.append(o)
	return out

## Park-local point of a 1x layout point at scale k (tests and demos use the 1x constants).
static func at_k(p: Vector3, k: float) -> Vector3:
	return Vector3(p.x * k, (p.y - 0.35) * k + 0.35, p.z * k) if absf(p.y - 0.35) > 0.001 else Vector3(p.x * k, 0.35, p.z * k)

static func _build_1x(parent: Node3D) -> Dictionary:
	var layout := {"rails": [], "pads": [], "spots": [], "launchers": []}
	var floor_box := CSGBoxWithCollision.make(Vector3(FLOOR_SIZE, 1, FLOOR_SIZE), Vector3(0, -0.5, -45))
	floor_box.material = _checker(Color(0.42, 0.42, 0.46), Color(0.36, 0.36, 0.4), 0.25)
	parent.add_child(floor_box)
	var orange := _checker(Color(0.93, 0.55, 0.2), Color(0.85, 0.47, 0.16), 0.5)
	var teal := _checker(Color(0.2, 0.62, 0.62), Color(0.16, 0.54, 0.55), 0.5)
	var plum := _checker(Color(0.55, 0.3, 0.6), Color(0.48, 0.25, 0.53), 0.5)
	var sand := _checker(Color(0.86, 0.78, 0.6), Color(0.78, 0.7, 0.52), 0.5)
	# kicker in front of the start
	_ramp(parent, _kicker(KICKER_L, KICKER_H), 4.0, KICKER, Vector3.FORWARD, orange)
	# a second kicker
	_ramp(parent, _kicker(2.4, 0.7), 3.0, Vector3(12, 0, -60), Vector3.FORWARD, orange)
	# the gap: launch ramp, open gap, landing deck + down ramp
	_ramp(parent, _kicker(GAP_L, GAP_H), 5.0, Vector3(GAP_X, 0, GAP_LAUNCH_Z), Vector3.FORWARD, teal)
	var land := PackedVector2Array([Vector2(0, 0), Vector2(0, GAP_H), Vector2(2.0, GAP_H), Vector2(9.0, 0)])
	_ramp(parent, land, 5.0, Vector3(GAP_X, 0, GAP_LAUNCH_Z - GAP_L - GAP), Vector3.FORWARD, teal)
	# quarter pipes at both ends
	_ramp(parent, _quarter(QP_R, QP_DEG, 2.0), 40.0, Vector3(0, 0, NORTH_QP_Z), Vector3.FORWARD, plum)
	_ramp(parent, _quarter(QP_R, QP_DEG, 2.0), 40.0, Vector3(0, 0, SOUTH_QP_Z), Vector3.BACK, plum)
	# half pipe: two quarter pipes face each other across X
	_ramp(parent, _quarter(QP_R, QP_DEG, 2.0), 14.0, Vector3(HP_X + HP_FLAT * 0.5, 0, HP_Z), Vector3.RIGHT, teal)
	_ramp(parent, _quarter(QP_R, QP_DEG, 2.0), 14.0, Vector3(HP_X - HP_FLAT * 0.5, 0, HP_Z), Vector3.LEFT, teal)
	# bank / funbox: up, deck, down
	var bank := PackedVector2Array([Vector2(0, 0), Vector2(4, 1.2), Vector2(8, 1.2), Vector2(12, 0)])
	_ramp(parent, bank, 8.0, Vector3(-35, 0, -64), Vector3.FORWARD, orange)

	# --- RAIL GARDEN (east) ---
	var steel := _flat(Color(0.98, 0.84, 0.3))      # grindable = bright yellow (reads at 1/3 res)
	_rail(parent, layout, "FLAT RAIL", [Vector3(RAIL_X, RAIL_H, -5), Vector3(RAIL_X, RAIL_H, -35)], steel)
	_rail(parent, layout, "KINK RAIL", [Vector3(KINK_X, 1.0, -5), Vector3(KINK_X, 1.0, -15), Vector3(KINK_X, 0.45, -30), Vector3(KINK_X, 0.45, -38)], steel)
	var ledge := CSGBoxWithCollision.make(Vector3(1.0, 0.5, 30), Vector3(LEDGE_X, 0.25, -25))
	ledge.material = sand
	parent.add_child(ledge)
	for sx in [-0.5, 0.5]:                        # yellow coping strips on the grind edges
		var cop := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.1, 0.06, 30)
		cop.mesh = cm
		cop.material_override = steel
		cop.position = Vector3(LEDGE_X + sx, 0.5, -25)
		parent.add_child(cop)
	for sx in [-0.5, 0.5]:
		layout.rails.append({"name": "LEDGE", "kind": "ledge", "pts": PackedVector3Array([Vector3(LEDGE_X + sx, 0.5, -10), Vector3(LEDGE_X + sx, 0.5, -40)])})
	var arc: Array = []
	for i in 25:
		var a := PI * i / 24.0                   # a half circle, open to +Z: enter at x 96, leave at x 124
		arc.append(CURVE_C + Vector3(-CURVE_R * cos(a), 0.7, -CURVE_R * sin(a)))
	_rail(parent, layout, "CURVE RAIL", arc, steel)
	_ramp(parent, _kicker(2.4, 0.8), 3.0, Vector3(RAIL_X, 0, HIGH_KICK_Z), Vector3.FORWARD, orange)
	_rail(parent, layout, "HIGH RAIL", [Vector3(RAIL_X, 1.6, HIGH_RAIL_Z), Vector3(RAIL_X, 1.6, HIGH_RAIL_Z - 24)], steel)
	_pad(parent, layout, Vector3(KINK_X, 0, 18), Vector3(4, 0, 6), Vector3.FORWARD, 16.0)
	_spring(parent, layout, steel)
	for r in layout.rails:                        # every rail + both ledge edges: an ENTRY LANE before its start
		var rp: PackedVector3Array = r.pts
		var rd := Vector3(rp[1].x - rp[0].x, 0, rp[1].z - rp[0].z).normalized()
		var rf := Vector3(rp[0].x, 0, rp[0].z)
		var qa := rf - rd * RAIL_ENTRY[0]
		var qb := rf - rd * RAIL_ENTRY[1]
		layout.launchers.append(rail_entry(r.name, Array(rp), qa, qb, RAIL_ENTRY[2], RAIL_ENTRY[3], RAIL_ENTRY[4]))
		_lane_strip(parent, [qa, qb], RAIL_ENTRY[2] * 2.0)

	# --- MEGA RAMP (west): drop-in tower, run-out, mega kicker, gap, landing ---
	_ramp(parent, _scurve(22.0, MEGA_H), 8.0, Vector3(MEGA_X, 0, 40), Vector3.BACK, sand)
	var tower := CSGBoxWithCollision.make(Vector3(8, MEGA_H, 7), Vector3(MEGA_X, MEGA_H * 0.5, 65.5))
	tower.material = sand
	parent.add_child(tower)
	_ramp(parent, _kicker(MEGA_KICK_L, MEGA_KICK_H), 8.0, Vector3(MEGA_X, 0, MEGA_KICK_Z), Vector3.FORWARD, orange)
	var mland := PackedVector2Array([Vector2(0, 0), Vector2(0, MEGA_KICK_H), Vector2(1.5, MEGA_KICK_H), Vector2(19.5, 0)])
	_ramp(parent, mland, 8.0, Vector3(MEGA_X, 0, MEGA_KICK_Z - MEGA_KICK_L - MEGA_GAP), Vector3.FORWARD, orange)

	# --- BIG HALF PIPE (south-east), runs along X ---
	_ramp(parent, _quarter(BIG_HP_R, BIG_HP_DEG, 2.5), 16.0, BIG_HP + Vector3(BIG_HP_FLAT * 0.5, 0, 0), Vector3.RIGHT, plum)
	_ramp(parent, _quarter(BIG_HP_R, BIG_HP_DEG, 2.5), 16.0, BIG_HP - Vector3(BIG_HP_FLAT * 0.5, 0, 0), Vector3.LEFT, plum)

	# --- SPINE: two quarters back to back (transfer over the ridge) ---
	var su := SPINE_R * sin(deg_to_rad(SPINE_DEG))
	_ramp(parent, _quarter(SPINE_R, SPINE_DEG, 0.0), 10.0, SPINE - Vector3(su, 0, 0), Vector3.RIGHT, teal)
	_ramp(parent, _quarter(SPINE_R, SPINE_DEG, 0.0), 10.0, SPINE + Vector3(su, 0, 0), Vector3.LEFT, teal)

	# --- SPOTS (spawn points: keys 1-6, phone SPOT) ---
	var spots: Array = layout.spots
	spots.append({"name": "START", "pos": START, "dir": Vector3.FORWARD})
	spots.append({"name": "RAILS", "pos": Vector3(RAIL_X, 0.35, 15), "dir": Vector3.FORWARD})
	spots.append({"name": "MEGA RAMP", "pos": Vector3(MEGA_X, MEGA_H + 0.35, 63), "dir": Vector3.FORWARD, "speed": 5.0})
	var wall := wall_spot(BIG_HP - Vector3(BIG_HP_FLAT * 0.5, 0, 0), Vector3.LEFT, BIG_HP_R, BIG_HP_DROP_DEG)
	wall.name = "BIG PIPE"
	wall.foot = BIG_HP - Vector3(BIG_HP_FLAT * 0.5, 0, 0)       # for build() to redo it at scale k
	wall.rise = Vector3.LEFT
	wall.r = BIG_HP_R
	wall.deg = BIG_HP_DROP_DEG
	spots.append(wall)
	spots.append({"name": "SPINE", "pos": Vector3(SPINE.x + 14, 0.35, SPINE.z), "dir": Vector3.LEFT})
	spots.append({"name": "GAP", "pos": Vector3(GAP_X, 0.35, 0), "dir": Vector3.FORWARD})
	spots.append({"name": "SPRING", "pos": Vector3(SPRING_C.x + SPRING_R, 0.35, SPRING_C.z + SPRING_LEAD + 28.0), "dir": Vector3.FORWARD})
	return layout

## THE SPRING (1x points): lead-in, helix, run-out. Static so the tests can measure it.
static func spring_pts() -> Array:
	var pts: Array = [Vector3(SPRING_C.x + SPRING_R, RAIL_H, SPRING_C.z + SPRING_LEAD)]
	for i in SPRING_STEPS + 1:
		pts.append(spring_frame(i)[0])
	var top: Vector3 = pts[pts.size() - 1]
	pts.append(top + (spring_frame(SPRING_STEPS)[1] as Vector3) * SPRING_OUT)   # straight on along the tangent
	return pts

## THE SPRING at step i (SPRING_N steps a turn, from the foot): [point on the rail, horizontal tangent].
static func spring_frame(i: float) -> Array:
	var a := TAU * i / SPRING_N
	return [SPRING_C + Vector3(SPRING_R * cos(a), RAIL_H + SPRING_RISE * i / SPRING_N, -SPRING_R * sin(a)), Vector3(-sin(a), 0.0, -cos(a))]

## The spring: its rail with no posts (posts would stab the loops below), on a mast with spokes.
static func _spring(parent: Node3D, layout: Dictionary, mat: Material) -> void:
	var pts := spring_pts()
	_rail(parent, layout, "SPRING", pts, mat, false)
	var top_y: float = (pts[pts.size() - 1] as Vector3).y
	var mast := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.5, top_y + 1.0, 0.5)
	mast.mesh = mm
	mast.material_override = mat
	mast.position = Vector3(SPRING_C.x, (top_y + 1.0) * 0.5, SPRING_C.z)
	parent.add_child(mast)
	for i in range(1, pts.size() - 1, 4):         # a spoke every 60 deg, mast -> rail, just under the bar
		var q: Vector3 = pts[i]
		var hub := Vector3(SPRING_C.x, q.y - 0.12, SPRING_C.z)
		var tip := Vector3(q.x, q.y - 0.12, q.z)
		var spoke := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.08, 0.08, hub.distance_to(tip))
		spoke.mesh = sm
		spoke.material_override = mat
		spoke.transform = Transform3D(Basis.looking_at(tip - hub, Vector3.UP), (hub + tip) * 0.5)
		parent.add_child(spoke)
	for e in [pts[0], pts[pts.size() - 1]]:        # the two straight ends get one post each
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.08, e.y, 0.08)
		post.mesh = pm
		post.material_override = mat
		post.position = Vector3(e.x, e.y * 0.5 - 0.05, e.z)
		parent.add_child(post)

## A RAIL ENTRY launch zone (SkateBoard: "lane" + a POP-only "line"): the lane qa -> qb (on the ground, in
## front of the rail start), half_w wide each side; a pop in it rides one set arc to `land` m along the
## rail's grind line `pts`, `apex` m over the higher end, at the rider's own speed (keep_speed). No "roll":
## a roll-off a kicker under a lane stays physics (a FREE air into the lane is caught: _capture_line).
static func rail_entry(rname: String, pts: Array, qa: Vector3, qb: Vector3, half_w: float, land: float, apex: float) -> Dictionary:
	var lp := poly_at(pts, land)
	var ew := Vector3(half_w, 0, half_w)
	return {"aabb": AABB(qa.min(qb) - ew - Vector3.UP * 0.5, (qb - qa).abs() + ew * 2.0 + Vector3.UP * 5.0),
			"lane": [qa, qb, half_w], "rail_entry": rname, "dir": Vector3(qb.x - qa.x, 0, qb.z - qa.z).normalized(),
			"vy": 0.0, "h_min": 0.0, "h_max": 0.0,
			"line": {"pop": [lp[0], apex], "dir": lp[1], "centre": qb, "side_max": 0.0, "keep_speed": true}}

## [point, horizontal heading] `m` metres along a polyline from its first point (clamped to its ends).
static func poly_at(pts: Array, m: float) -> Array:
	var left := m
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var l := a.distance_to(b)
		if left <= l or i == pts.size() - 2:
			return [a.lerp(b, clampf(left / maxf(l, 0.0001), 0.0, 1.0)), Vector3(b.x - a.x, 0, b.z - a.z).normalized()]
		left -= l
	return [pts[0], Vector3.FORWARD]

## A RAIL ENTRY lane's paint: flat plates along pts (parent-local, on the ground), w wide, rail yellow +
## dark bands (the CIRCUIT's lane look). Visual only.
static func _lane_strip(parent: Node3D, pts: Array, w: float) -> void:
	var m := _band_mat(LANE_C[0], LANE_C[1])
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var plate := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, 0.02, a.distance_to(b) + 0.05)
		plate.mesh = bm
		plate.material_override = m
		plate.transform = Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5 + Vector3.UP * 0.03)
		parent.add_child(plate)

## Two-colour bands (1 x 4 texels), world triplanar, unshaded: pads + lanes.
static func _band_mat(c0: Color, c1: Color) -> StandardMaterial3D:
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
	return m

## A spot ON a quarter pipe wall (a drop-in): foot, rising dir, radius, angle up the curve.
static func wall_spot(foot: Vector3, dir: Vector3, r: float, deg: float) -> Dictionary:
	var a := deg_to_rad(deg)
	var surf := foot + dir * (r * sin(a)) + Vector3.UP * (r * (1.0 - cos(a)))
	var nrm := (-dir * sin(a) + Vector3.UP * cos(a)).normalized()
	var down := -(dir * cos(a) + Vector3.UP * sin(a)).normalized()
	return {"name": "", "pos": surf + nrm * (SkateBoard.RADIUS + 0.02), "dir": down, "wall_n": nrm}

## A grind rail: a steel bar along `pts` (parent-local) on posts, plus its grind line.
static func _rail(parent: Node3D, layout: Dictionary, name: String, pts: Array, mat: Material, posts := true) -> void:
	layout.rails.append({"name": name, "kind": "rail", "pts": PackedVector3Array(pts)})
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 0.14, a.distance_to(b) + 0.07)
		bar.mesh = bm
		bar.material_override = mat
		var up := Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT
		bar.transform = Transform3D(Basis.looking_at(b - a, up), (a + b) * 0.5 - Vector3.UP * 0.05)
		parent.add_child(bar)
		if not posts:
			continue
		var steps := maxi(1, int(a.distance_to(b) / 3.0))
		for k in steps + 1:
			if k == steps and i < pts.size() - 2:
				continue                          # the next segment puts a post here
			var p := a.lerp(b, float(k) / steps)
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.08, p.y, 0.08)
			post.mesh = pm
			post.material_override = mat
			post.position = Vector3(p.x, p.y * 0.5 - 0.05, p.z)
			parent.add_child(post)

## A boost pad: a flat strip; standing on it pushes you to `speed` along `dir`.
static func _pad(parent: Node3D, layout: Dictionary, center: Vector3, size: Vector3, dir: Vector3, speed: float) -> void:
	layout.pads.append({"aabb": AABB(center - Vector3(size.x * 0.5, 0.5, size.z * 0.5), Vector3(size.x, 1.5, size.z)), "dir": dir, "speed": speed})
	var m := _band_mat(Color(1, 0.2, 0.7), Color(1, 0.85, 0.2))
	var strip := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(size.x, 0.02, size.z)
	strip.mesh = sm
	strip.material_override = m
	strip.position = center + Vector3.UP * 0.01
	parent.add_child(strip)

static func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	m.metallic = 0.3
	return m

## A drop-in: an S curve, flat at both ends (smoothstep), many points so the convex top rolls
## over smoothly (each polygon vertex is a small corner for the FLING rule).
static func _scurve(l: float, h: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 33:
		var t := i / 32.0
		p.append(Vector2(l * t, h * (3.0 * t * t - 2.0 * t * t * t)))
	p.append(Vector2(l, 0))
	return p

## A curved kicker: y = h (u / l)², launch angle atan(2h / l).
static func _kicker(l: float, h: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 9:
		var u := l * i / 8.0
		p.append(Vector2(u, h * pow(u / l, 2.0)))
	p.append(Vector2(l, 0))
	return p

## A quarter pipe: a circle of radius r from flat to `deg`, then a deck `deck` m long.
static func _quarter(r: float, deg: float, deck: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	var steps := 14
	var top := Vector2.ZERO
	for i in steps + 1:
		var a := deg_to_rad(deg) * i / steps
		top = Vector2(r * sin(a), r * (1.0 - cos(a)))
		p.append(top)
	if deck > 0.01:
		p.append(Vector2(top.x + deck, top.y))
	p.append(Vector2(top.x + deck, 0))
	return p

## Place a profile: its foot (u = 0) at `foot`, rising along horizontal `dir`, `width` wide.
static func _ramp(parent: Node3D, profile: PackedVector2Array, width: float, foot: Vector3, dir: Vector3, mat: Material) -> CSGPolygon3D:
	var c := CSGPolygon3D.new()
	c.polygon = profile
	c.depth = width
	c.use_collision = true
	c.material = mat
	var yaw := atan2(-dir.z, dir.x)                # local +X -> dir
	var b := Basis(Vector3.UP, yaw)
	c.transform = Transform3D(b, foot + b * Vector3(0, 0, width * 0.5))   # extrusion runs to -Z: centre it
	parent.add_child(c)
	return c

## Flat 2-tone checker, world-space triplanar, 1 texel = 1 / (4 * scale) m. Nearest filter = chunky.
static func _checker(a: Color, b: Color, scale: float) -> StandardMaterial3D:
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
	for y in 4:
		for x in 4:
			img.set_pixel(x, y, a if (x / 2 + y / 2) % 2 == 0 else b)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 1.0
	return m

class CSGBoxWithCollision:
	static func make(size: Vector3, pos: Vector3) -> CSGBox3D:
		var b := CSGBox3D.new()
		b.size = size
		b.position = pos
		b.use_collision = true
		return b
