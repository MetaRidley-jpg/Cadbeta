class_name DfHexPanel
extends Control
## T's HEX PANEL (art/ref/t_hex_panel.jpg; also the plate on his sword's hilt) as the RUN
## COMPLETION display (T, 2026-11-30: "put the hex icon grid i designed on the right. this
## can signal your completion requirements"). Grey frame, light-blue plate, his colours.
##   4 hexes (top / right / left / bottom, like the diamond) = the 4 zones:
##       outline = nothing yet, FILLED = boss down, + a bright centre = portal cleared too
##   2 more hexes = the RAINBOW GATE and the HARD SECTION (1.0 items 4-5)
##   the capsule = the FINAL BOSS; its 3 dots = your allies (cyan)
##   2 squares = NEMESIS ACES: an ace hunts you this run (gold), you beat one this run (green)
const FRAME := Color("5d6a72")
const PLATE := Color("8fb4c8")
const DARK := Color("3d474e")
const LIT := Color("f3e6ff")
const ZONE_C := [Color("5bba90"), Color("b06cff"), Color("52b4f8"), Color("e68c3c")]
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

func _draw() -> void:
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), FRAME)
	draw_rect(Rect2(Vector2(4, 4), s - Vector2(8, 8)), PLATE)
	var u := s.y / 100.0                                       # layout in a 100-tall box
	var bases: Array = game.bases_down if game != null else []
	var portals: Array = game.portals_done if game != null else []
	# 2 squares (aces) + the divider
	var ace_out: bool = game != null and not game._aces_out.is_empty()
	var ace_beat: bool = game != null and game.get("_ace_beaten_run") == true
	for k in 2:
		var r := Rect2(Vector2(9, 18 + k * 40) * u, Vector2(20, 20) * u)
		draw_rect(r, FRAME)
		draw_rect(r.grow(-3.0 * u), (Color("ffc83d") if ace_out else PLATE) if k == 0 else (Color("5bba90") if ace_beat else PLATE))
	draw_rect(Rect2(Vector2(36, 12) * u, Vector2(3, 76) * u), FRAME)
	# the ring of 6 hexes round the capsule
	var cc := Vector2(72, 50) * u
	var hr := 13.0 * u
	var spots := {0: cc + Vector2(0, -33) * u, 1: cc + Vector2(28, -16) * u, 4: cc + Vector2(28, 17) * u,
		3: cc + Vector2(0, 34) * u, 5: cc + Vector2(-28, 17) * u, 2: cc + Vector2(-28, -16) * u}
	for k in 6:
		var poly := _hex(spots[k], hr)
		if k < 4:                                               # a zone: 0 top, 1 right, 2 left, 3 bottom
			var down: bool = bases.has(k)
			if down:
				draw_colored_polygon(poly, ZONE_C[k])
			var ring := poly.duplicate()
			ring.append(ring[0])
			draw_polyline(ring, DARK, maxf(1.0, 2.0 * u))
			if portals.has(k):
				draw_colored_polygon(_hex(spots[k], hr * 0.45), LIT)
		else:                                                   # 4 = rainbow gate, 5 = hard section
			var on: bool = game != null and ((k == 4 and game.run_complete()) or (k == 5 and game.get("hard_done") == true))
			if on:
				draw_colored_polygon(poly, Color("ffd23f") if k == 4 else Color("ff4f9e"))
			var ring2 := poly.duplicate()
			ring2.append(ring2[0])
			draw_polyline(ring2, DARK, maxf(1.0, 2.0 * u))
	# the capsule (final boss) + 3 ally dots
	var cap := Rect2(cc - Vector2(9, 15) * u, Vector2(18, 30) * u)
	draw_rect(cap, FRAME)
	draw_rect(cap.grow(-3.0 * u), Color("ffffff") if (game != null and game.get("final_done") == true) else PLATE)
	var n_allies: int = 0
	if game != null:
		for a in game.allies:
			if a.alive:
				n_allies += 1
	for k in 3:
		draw_rect(Rect2(cc + Vector2(-2.5, -11 + k * 9) * u, Vector2(5, 5) * u), Color("39f3ff") if k < n_allies else DARK)
