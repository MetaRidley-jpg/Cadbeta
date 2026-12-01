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
const FONT := preload("res://art/ui/ko_font.png")        # T: "different font for x1": bold italic,
const GW := 9                                             # "x0123456789", 9 x 8 per glyph, 9 px pitch
const GH := 8
const ADV := 8                                            # advance (the slant may overlap 1 px)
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

const GROW_FROM := 0.6                    # T: "60% size -> 100%"
const GROW_TO_COUNT := 10              # full size at the rainbow tier
func grow_k(n: int) -> float:
	return lerpf(GROW_FROM, 1.0, clampf(float(n - 1) / float(GROW_TO_COUNT - 1), 0.0, 1.0))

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

const ROW_GAP := 3                    # logo px between the logo and the timer row
const BAR_H := 2                      # logo px: the timer bar is THIN (T: "shrink vertically")
const FLASH_T := 0.3                  # s of light flash when the count goes up

## T (2026-11-30): "fill box shrink vertically and stretch horizontally the bars. Make it different
## from UI. One flat horizontal gradient bar. Text on right side of bar, smaller than bar by 30%".
## The row under the logo: ONE flat bar (no outline, no segments, unlike the HUD bars) that runs
## the logo's width and drains right to left, coloured in 1-pixel steps from a deep shade to a
## light tint of the tier; the "xN" sits at its right end, ~30% smaller than before.
func _draw() -> void:
	if count <= 0:
		return
	var lw := float(FILL.get_width())
	var lh := float(FILL.get_height())
	var full := minf(size.x / lw, size.y / (lh + ROW_GAP + 10.0))
	# T: "I meant 60% size -> 100%": x1 = 60 %, the rainbow tier = 100 % (whole-pixel steps: crisp)
	var px := maxf(DfPix.PX, floorf(full * grow_k(count) / DfPix.PX) * DfPix.PX)   # whole HUD pixels (pixel-true HUD)
	var logo := Vector2(lw, lh) * px
	var dp := maxf(DfPix.PX, roundf(px * 1.2 / DfPix.PX) * DfPix.PX)                             # the count (~30% smaller than the old 2x)
	var block_h := logo.y + ROW_GAP * px + GH * dp
	var k := 1.0 + 0.3 * (_punch / PUNCH_T)                           # the punch on each KO
	var shake := Vector2.ZERO
	if _punch > 0.0 or count >= 5:
		var amp := minf(1.0 + count * 0.4, 6.0) * (1.0 if _punch > 0.0 else 0.35)
		shake = Vector2(sin(_t * 61.0), cos(_t * 53.0)) * amp
	var org := ((size - Vector2(logo.x, block_h)) * 0.5 + shake).round()   # centred in its box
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
	# the row: [ flat gradient bar ............ ] xN
	var row_y := org.y + logo.y + ROW_GAP * px
	var txt := "x%d" % count
	var tw := ((txt.length() - 1) * ADV + GW) * dp
	var tx := org.x + logo.x - tw
	var bx := org.x + 3.0 * px
	var bw := tx - 4.0 * px - bx
	var bh := BAR_H * px
	var by := roundf(row_y + GH * dp * 0.5 - bh * 0.5)                # centred on the count
	if bw > 8.0 * px:
		var frac := clampf(life / maxf(window, 0.01), 0.0, 1.0)
		# T: "a rounded colored border that is solid dark matching color": a deep shade of the tier,
		# 1 logo px thick, corners cut (pixel-rounded)
		draw_rect(Rect2(Vector2(bx - px, by - px), Vector2(bw + 2.0 * px, bh + 2.0 * px)), deep)
		draw_rect(Rect2(Vector2(bx - 2.0 * px, by), Vector2(bw + 4.0 * px, bh)), deep)
		draw_rect(Rect2(Vector2(bx, by), Vector2(bw, bh)), fill.lerp(deep, 0.65))          # the empty track
		var fw := roundf(bw * frac / px) * px
		var x := 0.0
		while x < fw:                                                 # 1-pixel colour steps along the bar
			var c := fill.lerp(Color.BLACK, 0.35).lerp(fill.lerp(Color.WHITE, 0.45), x / bw)
			draw_rect(Rect2(Vector2(bx + x, by), Vector2(minf(px, fw - x), bh)), hi if flash else c)
			x += px
	var num_col := hi if flash else fill
	for pass_i in 2:
		for i in txt.length():
			var gi := "x0123456789".find(txt[i])
			var src := Rect2(gi * GW, 0, GW, GH)
			var dst := Rect2(Vector2(tx + i * ADV * dp, row_y).round(), Vector2(GW, GH) * dp)
			if pass_i == 0:
				for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
					draw_texture_rect_region(FONT, Rect2(dst.position + o * px, dst.size), src, deep)
			else:
				draw_texture_rect_region(FONT, dst, src, num_col)

## s since the last pop (for the flash)
func _punch_age() -> float:
	return window - life
