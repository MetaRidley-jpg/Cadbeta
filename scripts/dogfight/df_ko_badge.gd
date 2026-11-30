class_name DfKoBadge
extends Control
## T's KO badge (sketch IMG_5769, 2026-11-30): "KO x1, make it change color and escalate in
## gradient to higher counts". Then: "Redraw but do you like". Redrawn as pixel art, then "Do another one" /
## "Closer to my style" (v2), then "That k is fucked up look at jet grind radios logo": v3, in
## use (tools/ui/make_ko_logo_v3.py, art/ui/ko3_*.png): graffiti traits (fat bouncing letters, heavy
## outline, 3D block shadow, a hard two-tone split, shine ticks). v1 / v2 stay on disk.
## Layout (T: "Big and on the right with a timer until it runs out right below and next to the x
## number that changes with the gradient as well but flashes when it goes up"): the logo, under it
## the "xN" count and a TIMER bar (the combo window left). Both take the tier colour; both flash
## white when the count goes up. Masks are tinted here, so one drawing serves every tier.
## The COMBO: every KO within DfGame.KO_WINDOW of the last one adds 1. The colours climb a
## stepped heat ramp (no smooth gradients): x1 = T's red + orange, ... x9 = white-hot, x10+ =
## the ramp cycles (rainbow). Each KO punches the badge; the shake grows with the count.

const BLOCK := preload("res://art/ui/ko3_block.png")
const OUTLINE := preload("res://art/ui/ko3_outline.png")
const FILL := preload("res://art/ui/ko3_fill.png")
const LOWER := preload("res://art/ui/ko3_lower.png")
const OUTLINE_IN := preload("res://art/ui/ko3_outline_in.png")   # T: "colored outlines"
const TOP0 := preload("res://art/ui/ko3_top0.png")               # T: "gradient across the top black
const TOP1 := preload("res://art/ui/ko3_top1.png")               # white to band colors" (hard steps)
const TOP2 := preload("res://art/ui/ko3_top2.png")
const SHINE := preload("res://art/ui/ko3_shine.png")
const DIGITS := preload("res://art/ui/ko_digits.png")     # "x0123456789", 5x7 each, 6 px pitch
## [fill, inner line] per count: 1 .. 9 (stepped heat ramp)
const TIERS := [
	[Color("e23428"), Color("f08a24")],   # x1  T's red + orange
	[Color("f26a1b"), Color("ffc83d")],   # x2  orange
	[Color("ffc83d"), Color("fff6c8")],   # x3  yellow
	[Color("9cf23a"), Color("f2ff9a")],   # x4  lime
	[Color("39f3c4"), Color("e6fff8")],   # x5  mint
	[Color("39c8ff"), Color("e0f8ff")],   # x6  cyan
	[Color("5a6bff"), Color("b8c4ff")],   # x7  blue
	[Color("b04dff"), Color("ff8ae0")],   # x8  purple
	[Color("ffe3a0"), Color("ff7a3d")],   # x9  white-hot (a warm cream: no pure white, T)
]
const PUNCH_T := 0.16
const HOLD_FADE := 0.4                 # s of fade at the end of the window

var count := 0
var life := 0.0                        # s left before the combo ends (set by DfGame)
var window := 3.0
var _punch := 0.0
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

## A KO landed: n = the new combo count.
func pop(n: int, window_s: float) -> void:
	count = n
	window = window_s
	life = window_s
	_punch = PUNCH_T
	visible = true

func tier_colors(n: int) -> Array:
	if n <= 0:
		return TIERS[0]
	if n <= TIERS.size():
		return TIERS[n - 1]
	return TIERS[int(_t * 12.0) % TIERS.size()]           # x10+: the ramp cycles

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	_t += real
	_punch = maxf(0.0, _punch - real)
	life = maxf(0.0, life - real)
	if life <= 0.0 and count > 0:
		count = 0
	visible = count > 0
	modulate.a = clampf(life / HOLD_FADE, 0.0, 1.0)
	queue_redraw()

const ROW_GAP := 3                    # logo px between the logo and the count row
const DIG := 2                        # the count is drawn at 2x the logo pixel
const FLASH_T := 0.3                  # s of white flash when the count goes up

func _draw() -> void:
	if count <= 0:
		return
	var design_h := float(FILL.get_height() + ROW_GAP + 7 * DIG + 2)
	var px := maxf(2.0, floorf(size.y / design_h))                   # whole-pixel scale
	var logo := Vector2(FILL.get_width(), FILL.get_height()) * px
	var k := 1.0 + 0.3 * (_punch / PUNCH_T)                           # the punch on each KO
	var shake := Vector2.ZERO
	if _punch > 0.0 or count >= 5:
		var amp := minf(1.0 + count * 0.4, 6.0) * (1.0 if _punch > 0.0 else 0.35)
		shake = Vector2(sin(_t * 61.0), cos(_t * 53.0)) * amp
	var org := Vector2(size.x - logo.x, 0.0) + shake                 # right-aligned
	var cols := tier_colors(count)
	var fill: Color = cols[0]
	var acc: Color = cols[1]
	var flash := (PUNCH_T + FLASH_T - _punch_age()) > 0.0 and fmod(_punch_age(), 0.1) < 0.05
	# T: "No pure white or black": every dark is a deep shade of the tier colour, every light a tint
	var deep := fill.lerp(Color.BLACK, 0.78)
	var hi := fill.lerp(Color.WHITE, 0.72)
	# the logo (punch scales round its centre)
	draw_set_transform((org + logo * 0.5 * (1.0 - k)).round(), 0.0, Vector2(k, k))
	var r := Rect2(Vector2.ZERO, logo)
	draw_texture_rect(BLOCK, r, false, fill.lerp(Color.BLACK, 0.55))
	draw_texture_rect(OUTLINE, r, false, deep)
	draw_texture_rect(OUTLINE_IN, r, false, hi if flash else acc)
	draw_texture_rect(FILL, r, false, fill)
	draw_texture_rect(LOWER, r, false, acc)
	draw_texture_rect(TOP0, r, false, fill.lerp(deep, 0.5))      # T: "Turn down the gradient": 1 / 1 / 2 px,
	draw_texture_rect(TOP1, r, false, fill.lerp(Color.WHITE, 0.55))   # tinted steps, not black + white
	draw_texture_rect(TOP2, r, false, fill.lerp(Color.WHITE, 0.25))
	draw_texture_rect(SHINE, r, false, hi)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# the row under it: "xN" (tier colour, flashes white on a new count) + the TIMER bar
	var dp := px * DIG
	var row_y := org.y + logo.y + ROW_GAP * px
	var txt := "x%d" % count
	var tw := (txt.length() * 6 - 1) * dp
	var tx := org.x + 6.0 * px
	var num_col := hi if flash else fill
	for pass_i in 2:
		for i in txt.length():
			var gi := "x0123456789".find(txt[i])
			var src := Rect2(gi * 6, 0, 5, 7)
			var dst := Rect2(Vector2(tx + i * 6 * dp, row_y).round(), Vector2(5, 7) * dp)
			if pass_i == 0:
				for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(2, 2)]:
					draw_texture_rect_region(DIGITS, Rect2(dst.position + o * px, dst.size), src, deep)
			else:
				draw_texture_rect_region(DIGITS, dst, src, num_col)
	# timer: a chunky segmented bar from after the number to the logo's right edge
	var bx := tx + tw + 4.0 * px
	var bw := org.x + logo.x - 2.0 * px - bx
	var bh := 4.0 * dp * 0.5 + 2.0 * px
	var by := row_y + 7.0 * dp - bh - px
	if bw > 8.0 * px:
		var frac := clampf(life / maxf(window, 0.01), 0.0, 1.0)
		draw_rect(Rect2(Vector2(bx - px, by - px), Vector2(bw + 2.0 * px, bh + 2.0 * px)).abs(), deep)
		draw_rect(Rect2(Vector2(bx, by), Vector2(bw, bh)), fill.darkened(0.6))
		var fw := roundf(bw * frac / (2.0 * px)) * 2.0 * px                # steps of 2 logo px (chunky)
		draw_rect(Rect2(Vector2(bx, by), Vector2(fw, bh)), hi if flash else fill)
		draw_rect(Rect2(Vector2(bx, by), Vector2(fw, px)), acc)            # a hard top band, not a gradient
		var seg := bx + 6.0 * px
		while seg < bx + bw:                                              # segment ticks
			draw_rect(Rect2(Vector2(seg, by), Vector2(px, bh)), Color(deep, 0.5))
			seg += 6.0 * px

## s since the last pop (for the flash)
func _punch_age() -> float:
	return window - life
