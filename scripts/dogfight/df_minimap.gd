class_name DfMinimap
extends Control
## T (2026-11-29): "Minimap between buttons and top right on pc". The whole 4600 m arena, its
## 4 zones tinted, chunky pixels (no smoothing): you (arrow), enemies (red), the Queen / the
## gunship (big), the next ring (gold), the portal pool (purple), the hatch mound (pink).
## Phone: bottom middle (T). PC: top right. The map is a DIAMOND of 4 quadrants (T).
const SIZE := 112.0
const ZONE_TINT := [Color("2f6b3a"), Color("4a2257"), Color("2c5a86"), Color("3a3a46")]   # islands, hive, sky isles, zone 4
const EDGE := Color("0b0a10")
var game: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(SIZE, SIZE)

func _process(_d: float) -> void:
	queue_redraw()

## World -> minimap pixels. The arena is a diamond in the world, so drawing world positions
## straight onto the square gives the diamond (zone 0 at the top).
const HALF_DIAG := DfWorld.QUAD * 2.0 * 1.41421356 * 0.5
func to_map(p: Vector3) -> Vector2:
	var c := DfWorld.center()
	return (Vector2(SIZE, SIZE) * 0.5 + Vector2(p.x - c.x, p.z - c.z) / HALF_DIAG * SIZE * 0.5).round()

func _quad_poly(z: int) -> PackedVector2Array:
	var o := DfWorld.zone_origin(z)
	var pts := PackedVector2Array()
	for c in [Vector2(0, 0), Vector2(DfWorld.QUAD, 0), Vector2(DfWorld.QUAD, DfWorld.QUAD), Vector2(0, DfWorld.QUAD)]:
		pts.append(to_map(DfWorld.to_world(Vector3(o.x + c.x, 0.0, o.y + c.y))))
	return pts

func _draw() -> void:
	if game == null or game.world == null:
		return
	if game.rail_on:                                         # T (2026-11-30): in a segment the map greys out
		for z in 4:
			var gp := _quad_poly(z)
			var gl: float = ZONE_TINT[z].get_luminance()
			draw_colored_polygon(gp, Color(gl, gl, gl, 0.55))
			gp.append(gp[0])
			draw_polyline(gp, Color(EDGE, 0.6), DfPix.w(2.0))
		return
	for z in 4:                                              # 4 diamond quadrants, dark rim
		var poly := _quad_poly(z)
		draw_colored_polygon(poly, Color(ZONE_TINT[z], 0.85))
	for z in 4:
		var poly2 := _quad_poly(z)
		poly2.append(poly2[0])
		draw_polyline(poly2, EDGE, DfPix.w(2.0))
	var w: DfWorld = game.world
	for isl in w.islands:                                    # land islands: small light blobs
		var c := to_map(isl.pos)
		var r := maxf(1.0, roundf(float(isl.radius) / (DfWorld.QUAD * 2.0) * SIZE))
		draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), Color(1, 1, 1, 0.18))
	for si in w.sky_islands:
		var c2 := to_map(si.pos)
		draw_rect(Rect2(c2 - Vector2(2, 2), Vector2(4, 4)), Color(0.85, 0.9, 1.0, 0.45))
	var rbm := to_map(game.rainbow_center())                  # 1.0 item 4: the rainbow gate (gold = open)
	draw_rect(Rect2(rbm - Vector2(3, 3), Vector2(7, 7)), Color(0.15, 0.17, 0.2))
	draw_rect(Rect2(rbm - Vector2(2, 2), Vector2(5, 5)), Color("ffd23f") if game.rainbow_open() else Color(0.55, 0.6, 0.66))
	var gpts: Dictionary = game.gate_points()                 # a portal per zone: green = open, grey = cleared
	for gz in gpts:
		var pc := to_map(gpts[gz])
		draw_rect(Rect2(pc - Vector2(2, 2), Vector2(5, 5)), Color("6ff2c4") if game.gate_open(gz) else Color(0.6, 0.65, 0.7, 0.6))
	var mc := to_map(w.mound.pos)
	draw_rect(Rect2(mc - Vector2(2, 2), Vector2(5, 5)), Color("ff4f9e") if game.queen == null else Color(1, 0.3, 0.6, 0.4))
	if game.rings.active() and game.rings.next < game.rings.rings.size():
		var rc := to_map(game.rings.rings[game.rings.next].pos)
		draw_rect(Rect2(rc - Vector2(2, 2), Vector2(4, 4)), Color("ffd23f"))
	for z in 4:                                             # the 4 bases: red = boss alive, green = taken, grey = not built
		var bp := to_map(DfWorld.base_point(z))
		var bc := Color("5bba90") if game.bases_down.has(z) else (Color("e03c3c") if game.BOSS_BUILT[z] else Color("92919b"))
		draw_rect(Rect2(bp - Vector2(3, 3), Vector2(6, 6)), DfMinimap.EDGE)
		draw_rect(Rect2(bp - Vector2(2, 2), Vector2(4, 4)), bc)
	for e in game.enemies:
		if not e.alive:
			continue
		var ec := to_map(e.position)
		if e.kind == "boss" or e.kind == "queen":
			draw_rect(Rect2(ec - Vector2(3, 3), Vector2(7, 7)), Color("ff2a6a"))
		elif not e.ace.is_empty():
			draw_rect(Rect2(ec - Vector2(2, 2), Vector2(5, 5)), Color("ffc83d"))        # a nemesis ace
		else:
			draw_rect(Rect2(ec - Vector2(1, 1), Vector2(2, 2)), Color("ff3b3b"))
	for al in game.allies:                                  # allies: cyan
		if al.alive:
			var alc := to_map(al.position)
			draw_rect(Rect2(alc - Vector2(1, 1), Vector2(3, 3)), Color("39f3ff"))
	# you: a 3-pixel arrow pointing where you fly
	var p: Vector3 = game.player.position
	var f: Vector3 = game.player.forward()
	var d := Vector2(f.x, f.z).normalized() if Vector2(f.x, f.z).length() > 0.05 else Vector2.UP
	var pc2 := to_map(p)
	var n := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([pc2 + d * 6.0, pc2 - d * 3.0 + n * 3.5, pc2 - d * 3.0 - n * 3.5]), Color.WHITE)
	draw_polyline(PackedVector2Array([pc2 + d * 6.0, pc2 - d * 3.0 + n * 3.5, pc2 - d * 3.0 - n * 3.5, pc2 + d * 6.0]), EDGE, DfPix.w(1.0))
