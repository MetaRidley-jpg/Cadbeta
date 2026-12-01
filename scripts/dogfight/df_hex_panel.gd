class_name DfHexPanel
extends Control
## T's HEX PANEL (art/ref/t_hex_panel.jpg; also the plate on his sword's hilt) as the RUN
## COMPLETION display (T, 2026-11-30: "put the hex icon grid i designed on the right. this
## can signal your completion requirements"). Grey frame, light-blue plate, his colours.
##   4 hexes (top / right / left / bottom, like the diamond) = the 4 zones:
##       outline = nothing yet, FILLED = boss down, + a bright centre = portal cleared too
##   2 more hexes = the RAINBOW GATE and the HARD SECTION (1.0 items 4-5)
##   the capsule = the FINAL BOSS; its 3 dots = your allies (cyan)
##   square 1 = the LINEAR SEGMENT (T, 2026-11-30: "a square on the hex panel begin blinking blue
##       if you enter and haven't completed yet, it shines green and then settles on completion"):
##       blinks blue inside a segment, shines green when you clear it, then stays green
##   square 2 = NEMESIS ACES: an ace hunts you this run (gold), you beat one this run (green)
## T (2026-11-30): "fix the hex square". Redrawn on his measured layout (559x491 reference):
## frame aspect 1.17, HOLLOW squares each with its own divider bar, hollow hex = not done,
## a 3-part capsule (small dot / big dot / small dot). All numbers are in a 100-tall box.
const FRAME := Color("5d6a72")
const PLATE := Color("8fb4c8")
const DARK := Color("3d474e")
const LIT := Color("f3e6ff")
const ZONE_C := [Color("5bba90"), Color("b06cff"), Color("52b4f8"), Color("e68c3c")]
const SEG_BLUE := Color("39a0ff")
const SEG_GREEN := Color("5df29a")
const SHINE_T := 1.6                                      # s of green shine after a cleared segment
const ASPECT := 1.168                                     # width / height of T's frame
const LINE := 2.1                                         # T's outline weight
## hex centres (100-tall box). 0 top, 1 right, 2 left, 3 bottom = zones; 4 gate, 5 hard section
const SPOT := {0: Vector2(73.9, 19.3), 1: Vector2(94.6, 31.2), 2: Vector2(53.5, 31.2),
	3: Vector2(73.9, 77.7), 4: Vector2(94.6, 65.9), 5: Vector2(53.5, 65.9)}
const HEX_R := 12.0
const CAP_C := Vector2(73.9, 48.5)
var game: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_d: float) -> void:
	queue_redraw()

func _hex(c: Vector2, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in 6:
		var a := TAU * k / 6.0
		p.append((c + Vector2(cos(a), sin(a)) * r).round())
	return p

## A closed outline (T draws every empty slot as a thick grey line).
func _outline(poly: PackedVector2Array, w: float) -> void:
	var ring := poly.duplicate()
	ring.append(ring[0])
	draw_polyline(ring, FRAME, DfPix.w(w), false)

func _draw() -> void:
	var s := size
	var u := s.y / 100.0                                       # layout in a 100-tall box
	var o := Vector2(roundf((s.x - 100.0 * ASPECT * u) * 0.5), 0.0)   # centre if the box is wider
	var lw := maxf(1.0, roundf(LINE * u))
	var bw := maxf(2.0, roundf(4.8 * u))
	draw_rect(Rect2(Vector2.ZERO, s), FRAME)
	draw_rect(Rect2(Vector2(bw, bw), s - Vector2(bw, bw) * 2.0), PLATE)
	var bases: Array = game.bases_down if game != null else []
	var portals: Array = game.portals_done if game != null else []
	# 2 hollow squares (aces), each with its own divider bar
	var ace_out: bool = game != null and not game._aces_out.is_empty()
	var ace_beat: bool = game != null and game.get("_ace_beaten_run") == true
	var seg_fill := Color(0, 0, 0, 0)
	var seg_glow := 0.0
	if game != null:
		var since: float = float(game.sim_time) - float(game.seg_clear_at)
		if game.rail_on:
			if fmod(float(game.sim_time), 0.6) < 0.36:           # blink blue
				seg_fill = SEG_BLUE
		elif since >= 0.0 and since < SHINE_T:                    # shine green, then settle
			var f := 1.0 - since / SHINE_T
			seg_fill = SEG_GREEN.lerp(Color.WHITE, 0.6 * f if fmod(since, 0.2) < 0.1 else 0.0)
			seg_glow = f
		elif not portals.is_empty():
			seg_fill = SEG_GREEN
	for k in 2:
		var r := Rect2(o + Vector2(9.1, 20.0 + k * 34.9) * u, Vector2(23.6, 23.6) * u)
		r = Rect2(r.position.round(), r.size.round())
		var fill := seg_fill if k == 0 else (Color("5bba90") if ace_beat else (Color("ffc83d") if ace_out else Color(0, 0, 0, 0)))
		if k == 0 and seg_glow > 0.0:                             # the shine: a halo round the square
			draw_rect(r.grow(lw * 2.0), Color(SEG_GREEN, 0.5 * seg_glow), false, DfPix.w(lw * 2.0))
		if fill.a > 0.0:
			draw_rect(r.grow(-lw), fill)
		draw_rect(r.grow(-lw * 0.5), FRAME, false, DfPix.w(lw))
		draw_rect(Rect2((o + Vector2(36.3, 16.6 + k * 34.9) * u).round(), Vector2(maxf(lw, roundf(1.4 * u)), roundf(30.2 * u))), FRAME)
	# the ring of 6 hexes round the capsule: hollow = not done, filled = done
	for k in 6:
		var c: Vector2 = o + SPOT[k] * u
		var poly := _hex(c, HEX_R * u)
		var fill := Color(0, 0, 0, 0)
		if k < 4 and bases.has(k):
			fill = ZONE_C[k]
		elif k == 4 and game != null and game.run_complete():
			fill = Color("ffd23f")
		elif k == 5 and game != null and game.get("hard_done") == true:
			fill = Color("ff4f9e")
		if fill.a > 0.0:
			draw_colored_polygon(poly, fill)
		_outline(_hex(c, HEX_R * u - lw * 0.5), lw)
		if k < 4 and portals.has(k):
			draw_colored_polygon(_hex(c, HEX_R * u * 0.42), LIT)
	# the capsule (final boss): a stretched octagon in 3 parts, 3 dots = allies
	var cc := o + CAP_C * u
	var hw := 11.8 * u
	var hh := 15.6 * u
	var ch := Vector2(3.9, 5.6) * u
	var cap := PackedVector2Array([cc + Vector2(-hw + ch.x, -hh), cc + Vector2(hw - ch.x, -hh), cc + Vector2(hw, -hh + ch.y),
		cc + Vector2(hw, hh - ch.y), cc + Vector2(hw - ch.x, hh), cc + Vector2(-hw + ch.x, hh), cc + Vector2(-hw, hh - ch.y), cc + Vector2(-hw, -hh + ch.y)])
	for i in cap.size():
		cap[i] = cap[i].round()
	if game != null and game.get("final_done") == true:
		draw_colored_polygon(cap, Color("ffffff"))
	_outline(cap, lw)
	for sy in [-1.0, 1.0]:                                     # the 2 bars that split it in 3
		draw_rect(Rect2((cc + Vector2(-hw, sy * 6.0 * u - lw * 0.5)).round(), Vector2(hw * 2.0, lw).round()), FRAME)
	var n_allies: int = 0
	if game != null:
		for a in game.allies:
			if a.alive:
				n_allies += 1
	var dots := [[Vector2(0, -10.0), 1.15], [Vector2(0, 0), 1.8], [Vector2(0, 9.8), 1.15]]
	for k in 3:
		var on2 := k < n_allies
		var dr: float = maxf(1.0 + float(k == 1), roundf(dots[k][1] * u * (1.25 if on2 else 1.0)))
		var dc: Vector2 = (cc + dots[k][0] * u).round()
		draw_rect(Rect2(dc - Vector2(dr, dr), Vector2(dr, dr) * 2.0), Color("39f3ff") if on2 else FRAME)   # pixel dots, not smooth circles
