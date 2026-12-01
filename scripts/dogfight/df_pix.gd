class_name DfPix
## THE PIXEL-TRUE HUD (T 2026-12-01: "All of the above make sure 5 is done consistently across the
## whole hud"; SRB2 study item 5: SRB2 draws its HUD on a 320x200 base at a WHOLE-number scale, so
## HUD pixels = world pixels). Our HUD draws in its own SubViewport at the world's 1/3 resolution
## (DfGame._build_pixel_hud) with its layout still in UI units: 1 HUD pixel = SHRINK (3) UI units =
## 1 world pixel. These helpers keep every HUD drawing on that grid:
##   font()     our pixel font (tools/ui/make_pixel_font.py), whole-number scaling only
##   size(s)    a font size in UI units, snapped to whole multiples of the font (27, 54, 81)
##   w(w)       a line width in UI units, snapped to whole HUD pixels (min 1 px = 3 units)
##   snap(v)    a position in UI units, snapped to the HUD pixel grid

const PX := 3.0                         # UI units per HUD pixel (= DfGame.SHRINK)
const FONT_PX := 9                      # the font's native height (px)
static var _font: FontFile = null

static func font() -> Font:
	if _font == null:
		_font = load("res://art/ui/pixel_font.fnt")
		_font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	return _font

## A font size in UI units, as a whole multiple of the font's native size in HUD pixels.
static func size(s: float) -> int:
	var unit := FONT_PX * PX                 # 27 UI units = the font at 1x
	return int(maxf(1.0, roundf(s / unit)) * unit)

static func w(width: float) -> float:
	return maxf(1.0, roundf(width / PX)) * PX

static func snap(v: Vector2) -> Vector2:
	return (v / PX).round() * PX
