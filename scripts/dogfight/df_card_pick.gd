class_name DfCardPick
extends Control
## T's SPARKLING GREEN CARDS: the pick screen (a cleared portal offers 2, a PERFECT clear 3) and
## the small chips of the cards you hold (next to the hex panel). Placeholder pixel art in code;
## T's card art replaces it last.
## Each card face is BAKED once into a small Image (CW x CH card pixels, drawn NEAREST at P units
## per pixel): outline, mint border, emerald foil stripes, slot tag, dark icon window, icon. Per
## frame only the moving shine band and a few sparkles are drawn (iPhone draw-call budget).
## No pure white or black (T): darks are deep greens, lights are creams.

const CW := 56
const CH := 78
const DEEP := Color("0b3d22")
const MINT := Color("5df28a")
const BODY := Color("1e9e57")
const FOIL := Color("34c16f")
const WIN := Color("0f5530")
const CREAM := Color("eaffd9")
const AMBER := Color("ffcf6b")
const SPARK := Color("f4ffe0")
## 'x' = main, '+' = accent
const ICONS := {
	"gatling": [".........", "..#######", "++.......", "++#######", "++.......", "..#######", "........."],
	"slug": ["....+....", ".+.....+.", "...###...", "+.#####.+", "..#####..", "...###...", ".+.....+.", "....+...."],
	"rockets": [".#...#...#.", ".#...#...#.", "###.###.###", "###.###.###", "###.###.###", "#.#.#.#.#.#", ".+...+...+.", "+.+.+.+.+.+"],
	"lance": ["+...+...+", "#########", "#########", "#########", "+...+...+"],
	"sling": ["..####...", ".#....#..", "#......#.", "#.....###", "#......#.", ".#.......", "..####...", "+.+.+...."],
	"flare": ["....+....", ".+..#..+.", "...###...", "+.#####.+", "...###...", ".+..#..+.", "....+...."],
	"overcharge": [".....##", "....##.", "...##..", "..#####", "....##.", "...##..", "..##...", ".##...."],
}
const ICON_MAIN := Color("f4ffe0")
const ICON_ACC := Color("ffcf6b")
const INPUT_DELAY := 0.35            # s before a pick counts (a held fire / laser tap must not pick)

var game: Node                         # DfGame (the dogfight scene script has no class_name)
var sel := 0
var _shown_t := 0.0
var _was_open := false
var _tex := {}                       # card id -> ImageTexture (the baked face)
var _chip := {}                      # card id -> ImageTexture (the small chip)
var _t := 0.0
var _rects: Array = []               # card rects on screen (for taps)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func is_open() -> bool:
	return game != null and not game.card_offer.is_empty()

func _process(delta: float) -> void:
	_t += delta
	var open := is_open()
	if open and not _was_open:
		_shown_t = 0.0
		sel = 0
		Sfx.play("card", -4.0, 0.0)
	_was_open = open
	if open:
		_shown_t += delta
		if game.demo == "cards":            # the demo picks for you: look, move, take the middle card
			sel = 1 if _shown_t > 1.6 else 0
			if _shown_t > 2.8:
				_pick(1)
	mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	for m in [game.center_msg, game.sub_msg] if game != null else []:   # the title owns the centre
		(m as Control).self_modulate.a = 0.0 if open else 1.0
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_open() or _shown_t < INPUT_DELAY:
		return
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo:
		var n: int = game.card_offer.size()
		match ke.keycode:
			KEY_1, KEY_2, KEY_3:
				var i := int(ke.keycode - KEY_1)
				if i < n:
					_pick(i)
			KEY_LEFT, KEY_A:
				sel = (sel + n - 1) % n
				Sfx.play("tap", -10.0, 0.0)
			KEY_RIGHT, KEY_D:
				sel = (sel + 1) % n
				Sfx.play("tap", -10.0, 0.0)
			KEY_ENTER, KEY_SPACE, KEY_KP_ENTER:
				_pick(sel)

func _gui_input(event: InputEvent) -> void:
	if not is_open():
		return
	var pos := Vector2.INF
	var mm := event as InputEventMouseMotion
	var mb := event as InputEventMouseButton
	var st := event as InputEventScreenTouch
	if mm != null:
		for i in _rects.size():
			if (_rects[i] as Rect2).has_point(mm.position):
				sel = i
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		pos = mb.position
	elif st != null and st.pressed:
		pos = st.position
	if pos != Vector2.INF and _shown_t >= INPUT_DELAY:
		for i in _rects.size():
			if (_rects[i] as Rect2).has_point(pos):
				_pick(i)
				accept_event()
				return

func _pick(i: int) -> void:
	game.pick_card(i)
	_rects = []

# ---------------------------------------------------------------- the baked faces
static func _cut(x: int, y: int, w: int, h: int, c: int) -> bool:
	## true = outside the card (corners cut c px: pixel-rounded)
	var dx := mini(x, w - 1 - x)
	var dy := mini(y, h - 1 - y)
	return dx + dy < c

func _face(id: String) -> ImageTexture:
	if _tex.has(id):
		return _tex[id]
	var img := Image.create(CW, CH, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in CH:
		for x in CW:
			if _cut(x, y, CW, CH, 3):
				continue
			var c := BODY
			if _cut(x, y, CW, CH, 4) or x == 0 or y == 0 or x == CW - 1 or y == CH - 1:
				c = DEEP
			elif x <= 2 or y <= 2 or x >= CW - 3 or y >= CH - 3 or _cut(x, y, CW, CH, 6):
				c = MINT
			elif (x + y) % 12 < 2:
				c = FOIL                                  # foil stripes (stepped, diagonal)
			img.set_pixel(x, y, c)
	# slot tag plate (top) and the icon window
	_box(img, Rect2i(16, 5, 24, 7), DEEP)
	_box(img, Rect2i(6, 14, CW - 12, 28), DEEP)
	_box(img, Rect2i(7, 15, CW - 14, 26), WIN)
	var ic: Array = ICONS.get(id, [])
	if not ic.is_empty():
		var iw := String(ic[0]).length() * 2
		var ih := ic.size() * 2
		var ox := (CW - iw) / 2
		var oy := 15 + (26 - ih) / 2
		for r in ic.size():
			var row := String(ic[r])
			for k in row.length():
				var ch := row[k]
				if ch == ".":
					continue
				_box(img, Rect2i(ox + k * 2, oy + r * 2, 2, 2), ICON_MAIN if ch == "#" else ICON_ACC)
	var tex := ImageTexture.create_from_image(img)
	_tex[id] = tex
	return tex

func _chip_tex(id: String) -> ImageTexture:
	if _chip.has(id):
		return _chip[id]
	var w := 16
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			if _cut(x, y, w, h, 2):
				continue
			var c := BODY
			if _cut(x, y, w, h, 3) or x == 0 or y == 0 or x == w - 1 or y == h - 1:
				c = DEEP
			elif x == 1 or y == 1 or x == w - 2 or y == h - 2:
				c = MINT
			img.set_pixel(x, y, c)
	var ic: Array = ICONS.get(id, [])
	if not ic.is_empty():
		var ox := (w - String(ic[0]).length()) / 2
		var oy := (h - ic.size()) / 2
		for r in ic.size():
			var row := String(ic[r])
			for k in row.length():
				if row[k] != ".":
					img.set_pixel(ox + k, oy + r, ICON_MAIN if row[k] == "#" else ICON_ACC)
	var tex := ImageTexture.create_from_image(img)
	_chip[id] = tex
	return tex

static func _box(img: Image, r: Rect2i, c: Color) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				img.set_pixel(x, y, c)

# ---------------------------------------------------------------- drawing
func _draw() -> void:
	if game == null:
		return
	if is_open():
		_draw_pick()
	else:
		_draw_chips()

func _draw_pick() -> void:
	var offer: Array = game.card_offer
	var n := offer.size()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.1, 0.06, 0.62))
	var font := DfPix.font()
	var P := maxf(DfPix.PX, floorf(size.y * 0.5 / CH / DfPix.PX) * DfPix.PX)   # whole HUD pixels
	var cw := CW * P
	var ch := CH * P
	var gap := P * 12.0
	var total := n * cw + (n - 1) * gap
	var x0 := roundf((size.x - total) * 0.5)
	var y0 := roundf(size.y * 0.5 - ch * 0.5 + P * 4.0)
	var title := "PERFECT!  PICK 1 OF 3" if n >= 3 else "PORTAL CLEAR  ·  PICK A CARD"
	var ts := DfPix.size(P * 4.0)
	draw_string(font, Vector2(0, y0 - P * 7.0) + Vector2(DfPix.PX, DfPix.PX), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, ts, DEEP)
	draw_string(font, Vector2(0, y0 - P * 7.0), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, ts, MINT)
	_rects = []
	for i in n:
		var id: String = offer[i]
		var d: Dictionary = DfCards.CARDS[id]
		var appear := clampf((_shown_t - i * 0.08) / 0.22, 0.0, 1.0)     # pops in, one after another
		var lift := (P * 3.0 if i == sel else 0.0) + (1.0 - appear) * P * 20.0
		var org := Vector2(x0 + i * (cw + gap), y0 - lift).round()
		var r := Rect2(org, Vector2(cw, ch))
		_rects.append(Rect2(Vector2(x0 + i * (cw + gap), y0 - P * 3.0), Vector2(cw, ch + P * 3.0)))
		var a := appear
		if i == sel:                                   # a tight stepped glow round the chosen card
			draw_rect(r.grow(P * 2.0), Color(MINT, 0.18 * a))
			draw_rect(r.grow(P), Color(MINT, 0.35 * a))
		draw_texture_rect(_face(id), r, false, Color(1, 1, 1, a) if i == sel else Color(0.82, 0.88, 0.84, a))
		_draw_shine(org, P, i, a)
		_draw_sparkles(org, P, i, a)
		# text: the slot tag, the name, what it does, what it costs, what it replaces
		var tw := cw - P * 8.0
		var tx := org.x + P * 4.0
		draw_string(font, Vector2(org.x, org.y + P * 10.5), String(d.slot), HORIZONTAL_ALIGNMENT_CENTER, cw, DfPix.size(P * 2.6), Color(MINT, a))
		# rows in TEXT-LINE units (the pixel font: 10 HUD px a line), not card units: no overlap at any size
		var lh := (DfPix.FONT_PX + 1) * DfPix.PX
		var ny := org.y + P * 45.0
		var fy := ny + lh * 1.15
		var cy2 := fy + lh * 3.1
		draw_string(font, Vector2(tx, ny) + Vector2(DfPix.PX, DfPix.PX), String(d.name), HORIZONTAL_ALIGNMENT_CENTER, tw, DfPix.size(27), Color(DEEP, a))
		draw_string(font, Vector2(tx, ny), String(d.name), HORIZONTAL_ALIGNMENT_CENTER, tw, DfPix.size(27), Color(CREAM, a))
		draw_multiline_string(font, Vector2(tx, fy), String(d.fx), HORIZONTAL_ALIGNMENT_CENTER, tw, DfPix.size(27), 3, Color(CREAM, a))
		draw_multiline_string(font, Vector2(tx, cy2), "- " + String(d.cost), HORIZONTAL_ALIGNMENT_CENTER, tw, DfPix.size(27), 2, Color(AMBER, a))
		var old: String = game.cards.get(String(d.slot), "")
		if old != "":
			draw_string(font, Vector2(org.x, org.y + ch + P * 4.5), "REPLACES " + String(DfCards.CARDS[old].name), HORIZONTAL_ALIGNMENT_CENTER, cw, DfPix.size(P * 2.3), Color(AMBER, a))
		draw_string(font, Vector2(org.x, org.y + ch + (P * 9.0 if old != "" else P * 4.5)), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, cw, DfPix.size(P * 2.6), Color(MINT, 0.7 * a))

## The foil shine: a stepped diagonal band that sweeps across the card (one rect per card row).
func _draw_shine(org: Vector2, P: float, i: int, a: float) -> void:
	var ph := fmod(_t * 0.6 + i * 0.37, 1.6)                 # sweep, then a pause
	if ph > 1.0:
		return
	var cx := lerpf(-30.0, CW + 30.0, ph)
	for y in range(4, CH - 4, 2):
		var x := cx - (y - CH * 0.5) * 0.5
		var x1 := clampf(x - 3.0, 4.0, CW - 4.0)
		var x2 := clampf(x + 3.0, 4.0, CW - 4.0)
		if x2 - x1 >= 1.0:
			draw_rect(Rect2(org + Vector2(roundf(x1), y) * P, Vector2(roundf(x2 - x1), 2.0) * P), Color(SPARK, 0.16 * a))

## Sparkles: 4-point stars that twinkle at spots that move each cycle.
func _draw_sparkles(org: Vector2, P: float, i: int, a: float) -> void:
	for k in 5:
		var cyc := _t * 1.3 + k * 0.41 + i * 0.23
		var n := int(cyc)
		var f := cyc - n
		var tw := sin(f * PI)                                   # grow, then fade
		if tw < 0.15:
			continue
		var h := hash(Vector3i(n, k, i))
		var px := 5 + (h % (CW - 10))
		var py := 5 + ((h / 97) % (CH - 10))
		var arm := 1 if tw < 0.6 else 2
		var c := Color(SPARK, a * tw)
		var p := org + Vector2(px, py) * P
		draw_rect(Rect2(p - Vector2(arm, 0) * P, Vector2(arm * 2 + 1, 1) * P), c)
		draw_rect(Rect2(p - Vector2(0, arm) * P, Vector2(1, arm * 2 + 1) * P), c)

## The cards you hold: small chips beside the hex panel (slot order).
func _draw_chips() -> void:
	if game.cards.is_empty() or game.hex_panel == null or not game.hex_panel.visible:
		return
	var hr: Rect2 = game.hex_panel.get_global_rect()
	var inv := get_global_transform().affine_inverse()
	var tl: Vector2 = inv * hr.position
	var br: Vector2 = inv * hr.end
	var P := maxf(DfPix.PX, floorf((br.y - tl.y) * 0.42 / 20.0 / DfPix.PX) * DfPix.PX)
	var x := br.x + P * 3.0
	var k := 0
	for slot in DfCards.SLOTS:
		if not game.cards.has(slot):
			continue
		var cy := br.y - 20.0 * P * (1 + k % 2) - P * 2.0 * (k % 2)
		var cx := x + 18.0 * P * (k / 2)
		draw_texture_rect(_chip_tex(String(game.cards[slot])), Rect2(Vector2(cx, cy).round(), Vector2(16, 20) * P), false)
		k += 1
