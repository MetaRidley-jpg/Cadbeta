class_name SkateDress
extends RefCounted
## THE CIRCUIT's SET DRESSING (T 2026-12-15: "swarm the stage with improvements and additions").
## LOOK ONLY: no collision, no physics, no text. Every piece is a box, a hex column or a prism in ONE
## shared unshaded shader (flat stepped face shading + chunky pixel bands, colours per INSTANCE), batched
## into one MultiMesh per (section, mesh): about 25 draw calls for the whole lap, nothing built per frame.
## Layers: ROADSIDE (barricade caps, cat's-eye studs, fence posts: the speed rhythm, in the section colour),
## SECTION KIT (BLOCKS crates + ziggurats, RISE fins + mast, BORE + TUBE chase lamps, portal frames and
## signal lamps, TRENCH pylons, CLIMB arches, PLAZA pylons + planters, HAIRPIN tower, DOME obelisks +
## LEDGE pylons), LAND DETAIL (roof panels, dome terraces, ground plates) and a far SKYLINE ring.
## `--skdress=0` = off (before / after checks); `--skdressperf` prints draw calls + primitives every 2 s.

const INK := Color(0.14, 0.14, 0.2)          # the barricade's dark
const LIGHT := Color(0.98, 0.96, 0.9)
## Shader patterns (INSTANCE_CUSTOM.a = mode / 8).
enum {M_FLAT, M_BAND4, M_BAND8, M_DIAG, M_CHASE, M_WBAND, M_GLOW, M_CHECK, M_FARBAND}
const CHASE_L := 16.0                        # chase lamps: one lit run per this many m; it travels at 2 x CHASE_L m/s
const POST_EVERY := 2                        # a fence post on every Nth barricade block (8 m), a stud on the others
const LAND_STEP := 13.0                      # land detail grid (m), jittered
const LAND_CLEAR := 14.0                     # land detail stays this far (m) from any road point
const SKY_N := 44                            # skyline towers

static var _items: Array = []
static var _grid := {}
static var _spans: Array = []

## Builds the dressing under `c` (THE CIRCUIT). draw false (tests, no visuals) = nothing.
static func dress(c: Node3D, draw := true) -> void:
	if not draw:
		return
	var ua := OS.get_cmdline_user_args()
	if ua.has("--skdressperf"):
		var t := Timer.new()
		t.wait_time = 2.0
		t.autostart = true
		t.timeout.connect(func() -> void:
			print("DRESSPERF frame=%d draws=%d prims=%d objects=%d fps=%d" % [Engine.get_process_frames(),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				Performance.get_monitor(Performance.TIME_FPS)]))
		c.add_child(t)
	if ua.has("--skdress=0"):
		return
	var root := Node3D.new()
	root.name = "Dress"
	c.add_child(root)
	var hex := CylinderMesh.new()
	hex.top_radius = 0.5
	hex.bottom_radius = 0.5
	hex.height = 1.0
	hex.radial_segments = 6
	hex.rings = 0
	var meshes := {"box": BoxMesh.new(), "hex": hex, "prism": PrismMesh.new()}
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	for key in buckets():
		var arr: Array = buckets()[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = meshes[arr[0].m]
		mm.instance_count = arr.size()
		for k in arr.size():
			var it: Dictionary = arr[k]
			mm.set_instance_transform(k, it.xf)
			var c1: Color = it.c1
			c1.a = it.ph
			mm.set_instance_color(k, c1)
			var c2: Color = it.c2
			c2.a = float(it.mode) / 8.0
			mm.set_instance_custom_data(k, c2)
		var mi := MultiMeshInstance3D.new()
		mi.name = String(key).replace("|", "_").replace(" ", "_")
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

## The items grouped by MultiMesh: {"<bucket>|<mesh>": [item, ...]}.
static func buckets() -> Dictionary:
	var out := {}
	for it in items():
		var key: String = it.b + "|" + it.m
		if not out.has(key):
			out[key] = []
		out[key].append(it)
	return out

## Every dressing piece (static, cached, seeded: the same map every run):
## {"m": mesh, "xf": unit-mesh transform (world), "c1", "c2", "mode", "ph", "b": bucket, "k": kind, "over": spans the road high up}.
static func items() -> Array:
	if not _items.is_empty():
		return _items
	var out := []
	_roadside(out)
	_blocks(out)
	_rise(out)
	_bore(out)
	_trench(out)
	_climb(out)
	_plaza(out)
	_hairpin(out)
	_dome(out)
	_land(out)
	_skyline(out)
	_items = out
	return out

# ------------------------------------------------------------------ helpers
static func _add(out: Array, m: String, xf: Transform3D, c1: Color, c2: Color, mode: int, b: String, k: String, over := false, ph := 0.0) -> void:
	out.append({"m": m, "xf": xf, "c1": c1, "c2": c2, "mode": mode, "ph": ph, "b": b, "k": k, "over": over})

## A box-shaped transform: centre, size along (right, up, fwd).
static func _xf(ctr: Vector3, right: Vector3, fwd: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(Basis(right.normalized() * size.x, Vector3.UP * size.y, fwd.normalized() * size.z), ctr)

static func _right(i: int) -> Vector3:
	return SkateCircuit.dir(i).cross(Vector3.UP).normalized()

static func col(sec: String) -> Color:
	return SkateCircuit.SECTION_COL.get(sec, LIGHT)

## The section of plan index i (THE DROP, before THE BLOCKS, dresses as THE BLOCKS).
static func sec_of(i: int) -> String:
	if _spans.is_empty():
		_spans = SkateCircuit.section_spans()
	for sp in _spans:
		if i >= sp[1] and i <= sp[2]:
			return sp[0]
	return "THE BLOCKS"

static func _road_grid() -> Dictionary:
	if _grid.is_empty():
		var pts: PackedVector3Array = SkateCircuit.plan().pts
		for k in pts.size():
			var key := Vector2i(floori(pts[k].x / 8.0), floori(pts[k].z / 8.0))
			if not _grid.has(key):
				_grid[key] = []
			_grid[key].append(k)
	return _grid

## The horizontal distance from x, z to the nearest road CENTRE point (any height), capped at `cap`.
static func clear_dist(x: float, z: float, cap: float) -> float:
	var pts: PackedVector3Array = SkateCircuit.plan().pts
	var g := _road_grid()
	var r := int(ceilf(cap / 8.0))
	var key := Vector2i(floori(x / 8.0), floori(z / 8.0))
	var best := cap * cap
	for gx in range(-r, r + 1):
		for gz in range(-r, r + 1):
			for k in g.get(key + Vector2i(gx, gz), []):
				var d := Vector2(pts[k].x - x, pts[k].z - z).length_squared()
				if d < best:
					best = d
	return sqrt(best)

## The horizontal distance from x, z to the nearest road EDGE (centre distance - half_w), capped at `cap`.
static func edge_dist(x: float, z: float, cap: float) -> float:
	var pts: PackedVector3Array = SkateCircuit.plan().pts
	var g := _road_grid()
	var p0 := SkateCircuit.at("THE PLAZA", -4.0)
	var p1 := SkateCircuit.at("THE PLAZA", SkateCircuit.PLAZA_L + 4.0)
	var r := int(ceilf(cap / 8.0))
	var key := Vector2i(floori(x / 8.0), floori(z / 8.0))
	var best := cap
	for gx in range(-r, r + 1):
		for gz in range(-r, r + 1):
			for k in g.get(key + Vector2i(gx, gz), []):
				var hw := SkateCircuit.PLAZA_W * 0.5 if (k >= p0 and k <= p1) else SkateCircuit.ROAD_W * 0.5
				best = minf(best, Vector2(pts[k].x - x, pts[k].z - z).length() - hw)
	return best

## True if the item's mesh sits ON a road: a sample point of its box (<= 1.5 m apart) inside a road's
## width (half_w - margin), from 0.6 m under the deck to 7 m over it. An "over" item (a gantry beam)
## counts only below 7 m. Tests + build checks.
static func road_hit(xf: Transform3D, margin := 0.3) -> bool:
	var ab := xf * AABB(-Vector3.ONE * 0.5, Vector3.ONE)
	var pts: PackedVector3Array = SkateCircuit.plan().pts
	var g := _road_grid()
	var reach := SkateCircuit.PLAZA_W * 0.5 + 1.0
	var near := []
	for gx in range(floori((ab.position.x - reach) / 8.0), floori((ab.end.x + reach) / 8.0) + 1):
		for gz in range(floori((ab.position.z - reach) / 8.0), floori((ab.end.z + reach) / 8.0) + 1):
			for k in g.get(Vector2i(gx, gz), []):
				if ab.end.y >= pts[k].y - 0.6 and ab.position.y <= pts[k].y + 7.0:
					near.append(k)
	if near.is_empty():
		return false
	var n := []
	for ax in 3:
		n.append(clampi(int(ceilf(xf.basis[ax].length() / 1.5)), 1, 40))
	for a in n[0] + 1:
		for b in n[1] + 1:
			for c in n[2] + 1:
				var q: Vector3 = xf * (Vector3(float(a) / n[0], float(b) / n[1], float(c) / n[2]) - Vector3.ONE * 0.5)
				for k in near:
					var p := pts[k]
					if q.y < p.y - 0.6 or q.y > p.y + 7.0:
						continue
					if Vector2(q.x - p.x, q.z - p.z).length() < SkateCircuit.half_w(k) - margin:
						return true
	return false

## The natural land is untouched here (no cut, no fill, no bore lid).
static func _uncut(x: float, z: float) -> bool:
	return absf(SkateCircuit.land_at(x, z) - SkateCircuit.land_h(x, z)) < 0.25

static func _in_land(x: float, z: float, pad := 8.0) -> bool:
	return x > SkateCircuit.LAND_X0 + pad and x < SkateCircuit.LAND_X0 + (SkateCircuit.LAND_NX - 1) * SkateCircuit.LAND_CELL - pad \
			and z > SkateCircuit.LAND_Z0 + pad and z < SkateCircuit.LAND_Z0 + (SkateCircuit.LAND_NZ - 1) * SkateCircuit.LAND_CELL - pad

## A landmark spot beside plan indices i0 .. i1: uncut land, `need` m clear of every road, `offs` m out,
## not within 60 m of a spot in `avoid`. Middle of the stretch first. Vector3.INF = none.
static func _far_spot(i0: int, i1: int, need: float, offs: Array, avoid: Array = []) -> Vector3:
	var mid := (i0 + i1) / 2
	var order := []
	for i in range(i0, i1 + 1, 8):
		order.append(i)
	order.sort_custom(func(a, b): return absi(a - mid) < absi(b - mid))
	for o in offs:
		for i in order:
			for sd in [1.0, -1.0]:
				var q: Vector3 = SkateCircuit.pos(i) + _right(i) * sd * float(o)
				if not _in_land(q.x, q.z, 20.0) or not _uncut(q.x, q.z):
					continue
				if clear_dist(q.x, q.z, need + 1.0) < need:
					continue
				var far := true
				for a in avoid:
					if Vector2(a.x - q.x, a.z - q.z).length() < 60.0:
						far = false
				if far:
					return Vector3(q.x, SkateCircuit.land_at(q.x, q.z), q.z)
	return Vector3.INF

## A stepped landmark: hex tiers (width, height) from the ground up, banded, a glow cap on top.
static func _tower(out: Array, b: String, p: Vector3, tiers: Array, c1: Color, c2: Color, cap: Color, mode := M_BAND8) -> void:
	var y := p.y - 1.0
	for t in tiers:
		var w: float = t[0]
		var h: float = t[1]
		_add(out, "hex", _xf(Vector3(p.x, y + h * 0.5, p.z), Vector3.RIGHT, Vector3.BACK, Vector3(w, h, w)), c1, c2, mode, b, "landmark")
		y += h
	var cw: float = tiers[-1][0] * 0.7
	_add(out, "box", _xf(Vector3(p.x, y + 1.2, p.z), Vector3.RIGHT, Vector3.BACK, Vector3(cw, 2.4, cw)), cap, cap, M_GLOW, b, "landmark")

# ------------------------------------------------------------------ ROADSIDE (every open edge)
## On each barricade block: a cap in the section colour; on every POST_EVERY-th block a banded fence post
## through it, on the others a cat's-eye stud on its road face. 4 m blocks = the rhythm that shows speed.
static func _roadside(out: Array) -> void:
	var n := 0
	for bb in SkateCircuit.barricades():
		n += 1
		var sec := sec_of(bb.i)
		var c := col(sec)
		var r: Vector3 = bb.right
		var f: Vector3 = bb.fwd
		var sd: float = bb.side
		var bp: Vector3 = bb.pos
		var top := SkateCircuit.BAR_H                   # the block spans 0.5 m under the road .. BAR_H over it
		_add(out, "box", Transform3D(Basis(r * (SkateCircuit.BAR_T + 0.24), Vector3.UP * 0.3, f * float(bb.len)), bp + Vector3.UP * (top + 0.15)), c, c, M_FLAT, sec, "cap")
		if n % POST_EVERY == 0:
			_add(out, "box", Transform3D(Basis(r * 0.36, Vector3.UP * 1.8, f * 0.36), bp + Vector3.UP * (top + 0.9)), c, INK, M_BAND4, sec, "post")
		else:
			var face := bp - r * sd * (SkateCircuit.BAR_T * 0.5 + 0.04)
			_add(out, "box", Transform3D(Basis(r * 0.08, Vector3.UP * 0.45, f * 1.0), face + Vector3.UP * 1.1), LIGHT, LIGHT, M_GLOW, sec, "stud")

# ------------------------------------------------------------------ THE BLOCKS (yellow)
## Crate stacks beside the S of 90s (and THE DROP straight), 2 stepped ziggurats off the road.
static func _blocks(out: Array) -> void:
	var sec := "THE BLOCKS"
	var c := col(sec)
	var c_dk := c.darkened(0.35)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var side := 1.0
	for i in range(10, SkateCircuit.at("THE RISE"), 17):
		side = -side
		if SkateCircuit.walled(i):
			continue
		var p := SkateCircuit.pos(i)
		var off := SkateCircuit.ROAD_W * 0.5 + 4.5 + rng.randf_range(0.0, 7.0)
		var q := p + _right(i) * side * off
		var g := SkateCircuit.land_at(q.x, q.z)
		if g < p.y - 1.0 or g > p.y + 4.0 or clear_dist(q.x, q.z, off) < off - 0.5:
			continue
		var y := g - 0.2
		var s := rng.randf_range(3.0, 4.6)
		for k in rng.randi_range(1, 3):
			var yaw := Basis(Vector3.UP, rng.randf_range(-0.4, 0.4))
			var cc := c if k % 2 == 0 else c_dk
			_add(out, "box", Transform3D(yaw.scaled(Vector3(s, s * 0.8, s)), Vector3(q.x, y + s * 0.4, q.z) + yaw.x * rng.randf_range(-0.4, 0.4)), cc, INK, M_BAND4 if k == 1 else M_FLAT, sec, "crate")
			y += s * 0.8
			s *= 0.72
	var avoid := []
	for k in 2:
		var spot := _far_spot(SkateCircuit.at("THE BLOCKS"), SkateCircuit.at("THE RISE"), 20.0, [34.0, 46.0, 60.0], avoid)
		if spot == Vector3.INF:
			continue
		avoid.append(spot)
		for t in 4:
			var w := 18.0 - 4.0 * t
			_add(out, "box", _xf(spot + Vector3.UP * (6.0 * t + 2.0), Vector3.RIGHT, Vector3.BACK, Vector3(w, 6.0, w)), c if t % 2 == 0 else c_dk, INK, M_FLAT, sec, "landmark")
		_add(out, "box", _xf(spot + Vector3.UP * 25.0, Vector3.RIGHT, Vector3.BACK, Vector3(3.0, 2.0, 3.0)), LIGHT, LIGHT, M_GLOW, sec, "landmark")

# ------------------------------------------------------------------ THE RISE (orange)
## Prism fins both sides every 12 m, taller as the road climbs (you see the crest coming), a banded mast.
static func _rise(out: Array) -> void:
	var sec := "THE RISE"
	var c := col(sec)
	var i0 := SkateCircuit.at("THE RISE", 0.0)
	var i1 := SkateCircuit.at("THE RISE", SkateCircuit.RISE_L * 2.0 + 20.0)
	for i in range(i0, i1, 12):
		var p := SkateCircuit.pos(i)
		var f := SkateCircuit.dir(i)
		var r := _right(i)
		for sd in [-1.0, 1.0]:
			var q: Vector3 = p + r * sd * (SkateCircuit.ROAD_W * 0.5 + 3.6)
			var g := minf(SkateCircuit.land_at(q.x, q.z), p.y) - 0.3
			var top := p.y + 3.0 + (p.y - SkateCircuit.ROAD_Y) * 1.2
			_add(out, "prism", Transform3D(Basis(f * 5.0, Vector3.UP * (top - g), r * 0.8), Vector3(q.x, (top + g) * 0.5, q.z)), c, Color(1.0, 0.76, 0.36), M_BAND4, sec, "fin")
	var spot := _far_spot(i0, i1, 16.0, [40.0, 55.0, 70.0])
	if spot != Vector3.INF:
		_tower(out, sec, spot, [[5.0, 8.0], [3.0, 46.0]], c, LIGHT, Color(1.0, 0.9, 0.5))

# ------------------------------------------------------------------ THE BORE (cyan) + its portals
## Chase lamps low on both walls (a lit run that travels WITH you at ~cruise), a chunky frame on each
## mouth, 3 signal lamps on the entry frame (they blink top to bottom).
static func _bore(out: Array) -> void:
	var sec := "THE BORE"
	var c := col(sec)
	var b := SkateCircuit.bore_span()
	_chase(out, sec, b.x, b.y, Color(0.6, 1.0, 1.0), Color(0.1, 0.38, 0.48))
	var hw := SkateCircuit.ROAD_W * 0.5
	var bh := SkateCircuit.BORE_H
	for e in [[b.x, -1.0], [b.y, 1.0]]:
		var pp := SkateCircuit.pos(e[0])
		var d: Vector3 = SkateCircuit.dir(e[0]) * e[1]      # out of the bore
		var rt := d.cross(Vector3.UP).normalized()
		var fc := pp + d * 1.0
		for sd in [-1.0, 1.0]:
			var pc: Vector3 = fc + rt * sd * (hw + 1.6)
			_add(out, "box", _xf(pc + Vector3.UP * ((bh + 2.5 - 0.5) * 0.5), rt, d, Vector3(2.2, bh + 3.0, 1.6)), c, INK, M_BAND4, sec, "portal")
			if e[1] < 0.0:                                   # the entry: signal lamps facing the rider
				var lamp := [Color(1.0, 0.3, 0.3), Color(1.0, 0.85, 0.3), Color(0.4, 1.0, 0.5)]
				for k in 3:
					_add(out, "box", _xf(pc + d * 0.9 + Vector3.UP * (6.8 - 1.4 * k), rt, d, Vector3(1.3, 1.0, 0.2)), lamp[k], lamp[k].darkened(0.75), M_CHASE, sec, "signal", false, k / 3.0)
		_add(out, "box", _xf(fc + Vector3.UP * (bh + 1.4), rt, d, Vector3(SkateCircuit.ROAD_W + 5.4, 2.2, 1.6)), c, INK, M_DIAG, sec, "portal", true)

## Chase lamps on the inside of a walled stretch's walls (inner face at the road edge), plan i0 .. i1.
static func _chase(out: Array, sec: String, i0: int, i1: int, on: Color, off: Color) -> void:
	var hw := SkateCircuit.ROAD_W * 0.5
	for i in range(i0 + 1, i1, 2):
		var p := SkateCircuit.pos(i)
		var f := SkateCircuit.dir(i)
		var r := _right(i)
		var ph := fposmod((i - i0) * SkateCircuit.PLAN_STEP / CHASE_L, 1.0)
		for sd in [-1.0, 1.0]:
			_add(out, "box", _xf(p + r * sd * (hw - 0.06) + Vector3.UP * 1.0, r, f, Vector3(0.14, 0.8, 1.6)), on, off, M_CHASE, sec, "chase", false, ph)

# ------------------------------------------------------------------ THE TRENCH (purple)
## Banded pylons with glow caps behind both pipe walls (past the wall apron), a stepped monolith off road.
static func _trench(out: Array) -> void:
	var sec := "THE TRENCH"
	var c := col(sec)
	var w0 := SkateCircuit.at(SkateCircuit.TRENCH_WALL[0], SkateCircuit.TRENCH_WALL[1])
	var w1 := SkateCircuit.at(SkateCircuit.TRENCH_WALL[0], SkateCircuit.TRENCH_WALL[2])
	for i in range(w0 + 4, w1, 12):
		var p := SkateCircuit.pos(i)
		var f := SkateCircuit.dir(i)
		var r := _right(i)
		for sd in [-1.0, 1.0]:
			var q: Vector3 = p + r * sd * (SkateCircuit.ROAD_W * 0.5 + SkateCircuit.WALL_APRON + 2.2)
			var g := SkateCircuit.land_at(q.x, q.z) - 0.3
			_add(out, "box", _xf(Vector3(q.x, g + 5.0, q.z), r, f, Vector3(1.4, 10.0, 1.4)), c, INK, M_BAND8, sec, "pylon")
			_add(out, "box", _xf(Vector3(q.x, g + 10.3, q.z), r, f, Vector3(2.2, 0.6, 2.2)), Color(0.85, 0.7, 1.0), LIGHT, M_GLOW, sec, "pylon")
	var spot := _far_spot(SkateCircuit.at("THE TRENCH"), SkateCircuit.at("THE CLIMB"), 22.0, [40.0, 55.0, 70.0])
	if spot != Vector3.INF:
		_tower(out, sec, spot, [[16.0, 6.0], [12.0, 10.0], [8.0, 14.0], [4.0, 10.0]], c, c.darkened(0.4), Color(0.85, 0.7, 1.0), M_BAND4)

# ------------------------------------------------------------------ THE CLIMB (pink)
## Arches over the road every 25 m up the cube's face (the beam 12 m up: an ollie peaks ~5 m).
static func _climb(out: Array) -> void:
	var sec := "THE CLIMB"
	var c := col(sec)
	var hw := SkateCircuit.ROAD_W * 0.5
	var hgt := 12.0
	for m in range(20, int(SkateCircuit.CLIMB_L) + 60, 25):
		var i := SkateCircuit.at("THE CLIMB", float(m))
		if sec_of(i) != sec:
			break
		var p := SkateCircuit.pos(i)
		var f := SkateCircuit.dir(i)
		var r := _right(i)
		var legs := []
		for sd in [-1.0, 1.0]:
			var q: Vector3 = p + r * sd * (hw + 2.4)
			var base := clampf(SkateCircuit.land_at(q.x, q.z), p.y - 20.0, p.y - 0.5)
			var top := p.y + hgt + 1.0
			legs.append(_xf(Vector3(q.x, (base + top) * 0.5, q.z), r, f, Vector3(1.0, top - base, 1.0)))
		if road_hit(legs[0]) or road_hit(legs[1]):
			continue                                      # (near THE PLAZA's corner a leg stood on the wide slab)
		for lg in legs:
			_add(out, "box", lg, c, INK, M_BAND4, sec, "arch")
		_add(out, "box", _xf(p + Vector3.UP * (hgt + 0.3), r, f, Vector3(SkateCircuit.ROAD_W + 5.8, 1.4, 1.2)), c, LIGHT, M_DIAG, sec, "arch", true)

# ------------------------------------------------------------------ THE PLAZA (green)
## 4 corner pylons, planter boxes along both edges (on the cube's roof).
static func _plaza(out: Array) -> void:
	var sec := "THE PLAZA"
	var c := col(sec)
	var hwp := SkateCircuit.PLAZA_W * 0.5
	for m in [0.0, SkateCircuit.PLAZA_L]:
		var i := SkateCircuit.at("THE PLAZA", m)
		var p := SkateCircuit.pos(i)
		for sd in [-1.0, 1.0]:
			var q: Vector3 = p + _right(i) * sd * (hwp + 4.5)
			_tower(out, sec, Vector3(q.x, SkateCircuit.land_at(q.x, q.z), q.z), [[3.4, 3.0], [2.4, 15.0]], c, INK, Color(0.7, 1.0, 0.8))
	for m in range(6, int(SkateCircuit.PLAZA_L), 12):
		var i := SkateCircuit.at("THE PLAZA", float(m))
		var p := SkateCircuit.pos(i)
		var f := SkateCircuit.dir(i)
		var r := _right(i)
		for sd in [-1.0, 1.0]:
			var q: Vector3 = p + r * sd * (hwp + 2.8)
			_add(out, "box", _xf(q + Vector3.UP * 0.4, r, f, Vector3(2.2, 1.4, 3.2)), c.darkened(0.45), INK, M_FLAT, sec, "planter")
			_add(out, "box", _xf(q + Vector3.UP * 1.6, r, f, Vector3(1.6, 1.2, 2.4)), c.lightened(0.15), c, M_FLAT, sec, "planter")

# ------------------------------------------------------------------ THE HAIRPIN (red) + THE TUBE + THE SADDLE
## A tall banded tower in the hairpin's centre (you ride straight at it down THE RUNWAY), chase lamps
## and entry signals in THE TUBE.
static func _hairpin(out: Array) -> void:
	var sec := "THE HAIRPIN"
	var c := col(sec)
	var h0 := SkateCircuit.at("THE HAIRPIN")
	for tn in SkateCircuit.turns():
		if int(tn[0]) == h0:
			var ctr: Vector3 = SkateCircuit.pos(h0) + _right(h0) * float(tn[2]) * float(tn[3])
			_tower(out, sec, Vector3(ctr.x, SkateCircuit.land_at(ctr.x, ctr.z), ctr.z), [[8.0, 16.0], [6.0, 14.0], [4.0, 12.0]], c, LIGHT, Color(1.0, 0.85, 0.5))
	var t0 := SkateCircuit.at(SkateCircuit.TUBE[0], SkateCircuit.TUBE[1])
	var t1 := SkateCircuit.at(SkateCircuit.TUBE[0], SkateCircuit.TUBE[2])
	_chase(out, sec, t0, t1, Color(1.0, 0.6, 0.45), Color(0.45, 0.12, 0.16))
	var a := SkateCircuit.pos(t0)
	var f := SkateCircuit.dir(t0)
	var r := _right(t0)
	var lamp := [Color(1.0, 0.3, 0.3), Color(1.0, 0.85, 0.3), Color(0.4, 1.0, 0.5)]
	for sd in [-1.0, 1.0]:
		for k in 3:
			_add(out, "box", _xf(a - f * 0.15 + r * sd * (SkateCircuit.ROAD_W * 0.5 + 0.5) + Vector3.UP * (6.6 - 1.3 * k), r, f, Vector3(0.8, 0.9, 0.2)), lamp[k], lamp[k].darkened(0.75), M_CHASE, sec, "signal", false, k / 3.0)

# ------------------------------------------------------------------ THE DOME (blue) + THE LEDGE
## A ring of obelisks round the dome's top (off the road), 2 tall pylons beside THE LEDGE's lip.
static func _dome(out: Array) -> void:
	var sec := "THE DOME"
	var c := col(sec)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for k in 14:
		var ang := TAU * k / 14.0 + rng.randf_range(-0.1, 0.1)
		var rr := rng.randf_range(0.45, 0.7)
		var x := SkateCircuit.DOME_C.x + cos(ang) * SkateCircuit.DOME_R.x * rr
		var z := SkateCircuit.DOME_C.y + sin(ang) * SkateCircuit.DOME_R.y * rr
		if not _uncut(x, z) or clear_dist(x, z, 16.0) < 15.0 or SkateCircuit.land_part(x, z) != 2:
			continue
		var g := SkateCircuit.land_at(x, z)
		_tower(out, sec, Vector3(x, g, z), [[3.6, 7.0 + rng.randf_range(0.0, 5.0)], [2.2, 4.0]], c, LIGHT, Color(0.7, 0.85, 1.0), M_BAND4)
	var li := SkateCircuit.at("THE LEDGE")
	var p := SkateCircuit.pos(li)
	var f := SkateCircuit.dir(li)
	var r := _right(li)
	for sd in [-1.0, 1.0]:
		var q: Vector3 = p - f * 2.0 + r * sd * (SkateCircuit.ROAD_W * 0.5 + 3.4)
		var base := clampf(SkateCircuit.land_at(q.x, q.z), p.y - 26.0, p.y - 0.5)
		var top := p.y + 11.0
		_add(out, "box", _xf(Vector3(q.x, (base + top) * 0.5, q.z), r, f, Vector3(1.6, top - base, 1.6)), c, LIGHT, M_BAND8, sec, "ledge")
		_add(out, "box", _xf(Vector3(q.x, top + 0.6, q.z), r, f, Vector3(2.4, 1.2, 2.4)), Color(0.7, 0.85, 1.0), LIGHT, M_GLOW, sec, "ledge")

# ------------------------------------------------------------------ LAND DETAIL
## A jittered grid over the untouched land, LAND_CLEAR m from any road: roof panels on the cube's top,
## low terrace steps on the dome, checker plates on the ground. Bucketed in 200 x 230 m tiles (culling).
static func _land(out: Array) -> void:
	var start := out.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var nx := int((SkateCircuit.LAND_NX - 1) * SkateCircuit.LAND_CELL / LAND_STEP)
	var nz := int((SkateCircuit.LAND_NZ - 1) * SkateCircuit.LAND_CELL / LAND_STEP)
	for gz in nz:
		for gx in nx:
			var x := SkateCircuit.LAND_X0 + (gx + 0.5) * LAND_STEP + rng.randf_range(-3.0, 3.0)
			var z := SkateCircuit.LAND_Z0 + (gz + 0.5) * LAND_STEP + rng.randf_range(-3.0, 3.0)
			var roll := rng.randf()
			if not _in_land(x, z) or not _uncut(x, z) or clear_dist(x, z, LAND_CLEAR) < LAND_CLEAR:
				continue
			var g := SkateCircuit.land_at(x, z)
			var part := SkateCircuit.land_part(x, z)
			var b := "land_%d_%d" % [int((x - SkateCircuit.LAND_X0) / 291.0), int((z - SkateCircuit.LAND_Z0) / 307.0)]
			if part == 1:
				if SkateCircuit.land_h(x, z) < SkateCircuit.ROOF_H - 0.05:
					continue                              # the cube's faces: bare
				_add(out, "box", _xf(Vector3(x, g + 0.1, z), Vector3.RIGHT, Vector3.BACK, Vector3(7.0, 0.5, 7.0)), Color(0.55, 0.58, 0.86), Color(0.42, 0.45, 0.72), M_CHECK, b, "panel")
			elif part == 2:
				var slope := absf(SkateCircuit.land_h(x + 3.0, z) - SkateCircuit.land_h(x - 3.0, z)) + absf(SkateCircuit.land_h(x, z + 3.0) - SkateCircuit.land_h(x, z - 3.0))
				if slope > 2.4 or roll > 0.7:
					continue
				var to_c := Vector3(SkateCircuit.DOME_C.x - x, 0, SkateCircuit.DOME_C.y - z).normalized()
				var cc := Color(0.98, 0.68, 0.5) if int(floorf(g / 4.0)) % 2 == 0 else Color(0.72, 0.38, 0.32)
				_add(out, "box", _xf(Vector3(x, g, z), to_c.cross(Vector3.UP), to_c, Vector3(6.0, 2.2, 2.6)), cc, cc, M_FLAT, b, "terrace")
			else:
				if roll > 0.28:
					continue
				var s := Vector3(rng.randf_range(5.0, 9.0), 0.3, rng.randf_range(5.0, 9.0))
				_add(out, "box", _xf(Vector3(x, g + 0.05, z), Vector3.RIGHT, Vector3.BACK, s), Color(0.37, 0.39, 0.49), Color(0.25, 0.27, 0.34), M_CHECK, b, "plate")
	for k in range(out.size() - 1, start - 1, -1):     # 4 m clear of every road's EDGE (THE PLAZA is 44 m wide)
		var ab: AABB = out[k].xf * AABB(-Vector3.ONE * 0.5, Vector3.ONE)
		var hd := Vector2(ab.size.x, ab.size.z).length() * 0.5
		if edge_dist(ab.get_center().x, ab.get_center().z, hd + 4.0 + SkateCircuit.PLAZA_W * 0.5) < hd + 4.0:
			out.remove_at(k)

# ------------------------------------------------------------------ SKYLINE
## A ring of stepped towers round the land (on the floor frame), banded in 12 m steps, each capped with
## the colour of the nearest section: from anywhere you see which way the next section lies.
static func _skyline(out: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	var pts: PackedVector3Array = SkateCircuit.plan().pts
	var ctr := Vector2(-50.0, -180.0)
	for k in SKY_N:
		var ang := TAU * k / SKY_N + rng.randf_range(-0.04, 0.04)
		var rk := 1.0 + rng.randf_range(0.0, 0.18)
		var x := ctr.x + cos(ang) * 470.0 * rk
		var z := ctr.y + sin(ang) * 620.0 * rk
		var best := 0
		var bd := INF
		for i in range(0, pts.size(), 20):
			var d := Vector2(pts[i].x - x, pts[i].z - z).length_squared()
			if d < bd:
				bd = d
				best = i
		var cap := col(sec_of(best))
		var w := rng.randf_range(30.0, 56.0)
		var h := rng.randf_range(44.0, 100.0)
		var yaw := Basis(Vector3.UP, rng.randf() * TAU)
		var c1 := Color(0.42, 0.44, 0.64) if k % 2 == 0 else Color(0.36, 0.37, 0.56)
		var c2 := c1.lightened(0.12)
		var y := -2.0
		for t in rng.randi_range(2, 3):
			_add(out, "box", Transform3D(yaw.scaled(Vector3(w, h, w * 0.8)), Vector3(x, y + h * 0.5, z)), c1, c2, M_FARBAND, "sky", "sky")
			if t == 0:                                   # a lit band in the cap colour round the base tier
				_add(out, "box", Transform3D(yaw.scaled(Vector3(w + 0.6, 3.0, w * 0.8 + 0.6)), Vector3(x, y + h * 0.72, z)), cap.darkened(0.15), cap, M_GLOW, "sky", "sky")
			y += h
			w *= 0.62
			h *= 0.45
		_add(out, "box", Transform3D(yaw.scaled(Vector3(w * 0.9, 4.0, w * 0.75)), Vector3(x, y + 2.0, z)), cap, cap, M_GLOW, "sky", "sky")

## One shader for every piece: flat face shading in 4 steps (no smooth light), pixel bands per mode,
## colours from the instance (sRGB in, linear out). Unshaded = cheap on a phone.
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, specular_disabled;
varying vec3 wp;
varying vec3 wn;
varying float ly;
varying vec4 ca;
varying vec4 cb;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = MODEL_NORMAL_MATRIX * NORMAL;
	ly = VERTEX.y + 0.5;
	ca = COLOR;
	cb = INSTANCE_CUSTOM;
}
void fragment() {
	int mode = int(round(cb.a * 8.0));
	vec3 a = ca.rgb;
	vec3 b = cb.rgb;
	vec3 c = a;
	if (mode == 1) { c = mod(floor(ly * 4.0), 2.0) < 1.0 ? a : b; }
	else if (mode == 2) { c = mod(floor(ly * 8.0), 2.0) < 1.0 ? a : b; }
	else if (mode == 3) { c = mod(floor((wp.x + wp.y + wp.z) * 0.8), 2.0) < 1.0 ? a : b; }
	else if (mode == 4) { c = fract(ca.a - TIME * 2.0) < 0.375 ? a : b; }
	else if (mode == 5) { c = mod(floor(wp.y * 0.5), 2.0) < 1.0 ? a : b; }
	else if (mode == 7) { c = mod(floor(wp.x * 0.5) + floor(wp.z * 0.5), 2.0) < 1.0 ? a : b; }
	else if (mode == 8) { c = mod(floor(wp.y / 12.0), 2.0) < 1.0 ? a : b; }
	float f = 1.0;
	if (mode != 4 && mode != 6) {
		vec3 n = normalize(wn);
		if (n.y > 0.6) { f = 1.0; }
		else if (n.y < -0.6) { f = 0.62; }
		else {
			float s = dot(normalize(n.xz + vec2(0.0001)), vec2(0.6, 0.8));
			f = 0.78 + 0.06 * floor(s * 1.5 + 1.5);   // 4 flat steps, 0.78 .. 0.96
		}
	}
	ALBEDO = pow(c * f, vec3(2.2));
}
"""
