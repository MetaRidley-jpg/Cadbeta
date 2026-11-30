class_name DfSheathMeter
extends Control
## T's laser meter: his katana (art/blade/blade.png, from tools/blade/make_blade.py) on the same
## sky under his HUD bars (no plate: T, "the block is weird"). T picked option B (2026-11-28, "I feel like the sword meter looks
## weird" -> mockups -> "B"): the whole blade always shows; the uncharged part is dark, the
## charged part lit (hilt -> tip). Ready: a light band runs hilt -> tip (2 hard steps). Cyan
## (supercharged by a ring course): the blade is tinted cyan. (The first version, a red sheath
## behind the blade, read as "a sword on a shelf".)
const BLADE := "res://art/blade/blade.png"
const HILT_W := 42.0               # blade.png: columns before the blade (pommel, grip, hex collar, guard)
var charge := 0.0                  # 0..1
var lit := false               # laser ready: the blade shimmers
var cyan := false
var _tex: Texture2D
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(BLADE):
		_tex = load(BLADE)
	elif FileAccess.file_exists(ProjectSettings.globalize_path(BLADE)):
		_tex = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(BLADE)))
	custom_minimum_size = Vector2(183, 26)   # 1x pixels (it scales to its size)
	size_flags_horizontal = Control.SIZE_SHRINK_END     # right side: clear of the ALT label

func set_values(c: float, r: bool, cy: bool) -> void:
	charge = clampf(c, 0.0, 1.0)
	lit = r
	cyan = cy

func _process(d: float) -> void:
	_t += d
	queue_redraw()

func _draw() -> void:
	if _tex == null:
		return
	var tw := _tex.get_width()
	var th := _tex.get_height()
	var sc := minf(size.x / tw, size.y / th)     # fit the box (a quarter of the screen on phones)
	if sc >= 1.0:
		sc = floorf(sc)
	var o := Vector2(0, roundf((size.y - th * sc) * 0.5))
	var blade_w := tw - HILT_W
	# the whole blade, dark (uncharged)
	draw_texture_rect_region(_tex, Rect2(o + Vector2(HILT_W * sc, 0), Vector2(blade_w, th) * sc), Rect2(HILT_W, 0, blade_w, th), Color(0.25, 0.25, 0.3))
	# hilt (always)
	draw_texture_rect_region(_tex, Rect2(o, Vector2(HILT_W, th) * sc), Rect2(0, 0, HILT_W, th))
	# blade: the drawn part (out of the sheath)
	var out_w := roundf(blade_w * charge)
	if out_w >= 1.0:
		var tint := Color(0.7, 1.15, 1.3) if cyan else Color.WHITE
		draw_texture_rect_region(_tex, Rect2(o + Vector2(HILT_W * sc, 0), Vector2(out_w, th) * sc), Rect2(HILT_W, 0, out_w, th), tint)
		if lit:                                                # shimmer: a light band hilt -> tip
			var head := fmod(_t * 0.9, 1.3) * blade_w - 10.0
			for band in [[1.0, 1.4]]:                       # a thin 2 px glint (T: the wide box "is weird")
				var x0 := clampf(head - band[0], 0.0, blade_w)
				var x1 := clampf(head + band[0], 0.0, blade_w)
				if x1 > x0:
					draw_texture_rect_region(_tex, Rect2(o + Vector2((HILT_W + x0) * sc, 0), Vector2(x1 - x0, th) * sc), Rect2(HILT_W + x0, 0, x1 - x0, th), tint * Color(band[1], band[1], band[1]))
