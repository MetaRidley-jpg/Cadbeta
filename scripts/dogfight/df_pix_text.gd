class_name DfPixText
## CHUNKY PIXEL TEXT (docs/shell.md, the score ranking): our own pixel font, built into a cached
## texture. Each font px = s x s texture px (1 texture px = 1 world px), colour BANDS top -> bottom,
## a light top edge on each stroke, an italic SLANT that steps once per font row (blocks stay
## square-edged), a 1 px outline (+ an optional 2nd outline) and a hard drop shadow.
## Use: var tx := DfPixText.tex("1ST", 3, "rank"); draw_texture_rect(tx, Rect2(pos, tx.get_size() * PX), false)
## Built once per (text, s, style); never per frame. The cache clears itself past CACHE_MAX.

const CACHE_MAX := 256
const SLANT := 1.0                      # > 0: slanted (1 px per font row); 0: upright

const STYLES := {
	"title": {"bands": ["ffffff", "c8f0ff", "6ec8ff", "2f8cff", "2a4cd8"], "out": "fff6d0", "out2": "12101a", "shadow": "0a0818"},
	"rank": {"bands": ["ffffff", "9fe4ff", "48a8ff", "2f5cd8"], "out": "12101a", "out2": "", "shadow": "0a0818"},
	"name": {"bands": ["fff6d0", "ffe14a", "ffb02e", "f26a1b"], "out": "12101a", "out2": "", "shadow": "0a0818"},
	"score": {"bands": ["fffbe0", "fff07a", "ffd23a", "f0a020"], "out": "12101a", "out2": "", "shadow": "0a0818"},
	# T (2026-12-04): "1st should be bigger and gold, 2nd should only be slightly bigger, 3rd same size"
	"rank_gold": {"bands": ["fffbe0", "ffe14a", "ffc020", "c98a0e"], "out": "12101a", "out2": "", "shadow": "0a0818"},
	"rank_h": {"bands": ["ffffff", "9fe4ff", "48a8ff", "2f5cd8"], "out": "12101a", "out2": "12101a", "shadow": "0a0818"},
	"name_h": {"bands": ["fff6d0", "ffe14a", "ffb02e", "f26a1b"], "out": "12101a", "out2": "12101a", "shadow": "0a0818"},
	"score_h": {"bands": ["fffbe0", "fff07a", "ffd23a", "f0a020"], "out": "12101a", "out2": "12101a", "shadow": "0a0818"},
	"dim": {"bands": ["8a84a8", "6a6488", "524c70"], "out": "12101a", "out2": "", "shadow": "0a0818"},
	"pill": {"bands": ["ffffff", "e8e0ff"], "out": "", "out2": "", "shadow": "2a1060"},
	# SKATE FEED (docs/riders-gameplay-notes.md): one band set per word kind / rank
	"sk_spin": {"bands": ["ffffff", "b8f6ff", "5ce0ff", "1ea0d8"], "out": "12101a", "out2": "", "shadow": "0a0818"},
	"sk_flip": {"bands": ["ffffff", "ffc8f0", "ff7ad8", "d83aa8"], "out": "12101a", "out2": "", "shadow": "0a0818"},
	"sk_move": {"bands": ["ffffff", "e0d0ff", "b48cff", "7a4cd8"], "out": "12101a", "out2": "", "shadow": "0a0818"},
	"sk_pop": {"bands": ["ffffff", "d0ffd8", "74f088", "2eb84a"], "out": "12101a", "out2": "", "shadow": "0a0818"},
	"sk_x": {"bands": ["ffffff", "ffd0f4", "ff5ad8", "c0189a"], "out": "fff6d0", "out2": "12101a", "shadow": "0a0818"},
}

static var _cache := {}
static var _img: Image = null

static func tex(text: String, s: int, style: String, slant := SLANT) -> ImageTexture:
	var key := "%s|%d|%s|%.2f" % [text, s, style, slant]
	if _cache.has(key):
		return _cache[key]
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	var it := ImageTexture.create_from_image(build(text, maxi(1, s), STYLES.get(style, STYLES["name"]), slant))
	_cache[key] = it
	return it

## The text as a 0/1 mask in font px (9 rows: the font's line). Returns {w, m: PackedByteArray}.
static func mask(text: String) -> Dictionary:
	var f := DfPix.font() as FontFile
	var fs := DfPix.FONT_PX
	var sz := Vector2i(fs, 0)
	if _img == null:
		_img = f.get_texture_image(0, sz, 0)
	var asc := int(f.get_cache_ascent(0, fs))
	var w := 0
	var gl: Array = []
	for i in text.length():
		var g := f.get_glyph_index(fs, text.unicode_at(i), 0)
		var adv := int(f.get_glyph_advance(0, fs, g).x)
		gl.append([g, w])
		w += adv
	w = maxi(w, 1)
	var m := PackedByteArray()
	m.resize(w * fs)
	for e in gl:
		var uv := f.get_glyph_uv_rect(0, sz, e[0])
		var off := f.get_glyph_offset(0, sz, e[0])
		for yy in int(uv.size.y):
			for xx in int(uv.size.x):
				if _img.get_pixel(int(uv.position.x) + xx, int(uv.position.y) + yy).a > 0.5:
					var row := asc + int(off.y) + yy
					var col: int = e[1] + int(off.x) + xx
					if row >= 0 and row < fs and col >= 0 and col < w:
						m[row * w + col] = 1
	return {"w": w, "m": m}

static func build(text: String, s: int, st: Dictionary, slant: float) -> Image:
	var fs := DfPix.FONT_PX
	var mk := mask(text)
	var mw: int = mk.w
	var m: PackedByteArray = mk.m
	var top := fs
	var bot := -1
	for r in fs:
		for c in mw:
			if m[r * mw + c] != 0:
				top = mini(top, r)
				bot = maxi(bot, r)
				break
	var bands: Array = st.bands
	var has_out: bool = String(st.out) != ""
	var has_out2: bool = String(st.out2) != ""
	var pad := (1 if has_out else 0) + (1 if has_out2 else 0)
	var d := 1 if s == 1 else 2                                       # the drop shadow (px)
	# the lean: 1 whole px per font row (1 per 2 rows at s 1). More breaks the strokes: a 3 px stem
	# shifted 2 px per row keeps 1 px of overlap; 1.5 px alternates 1 / 2 and looks broken.
	var div := 0 if slant <= 0.0 else (2 if s == 1 else 1)
	var lean := 0 if div == 0 else (fs - 1) / div
	var W := mw * s + lean + pad * 2 + d
	var H := fs * s + pad * 2 + d
	# layer 0 = empty, 1 = body: build the body first (colours), then grow the rims from it
	var body := PackedColorArray()
	body.resize(W * H)
	var lay := PackedByteArray()                                    # 0 none, 1 body, 2 out, 3 out2, 4 shadow
	lay.resize(W * H)
	if bot >= top:
		for y in fs * s:
			var fy := y / s
			if fy < top or fy > bot:
				continue
			var off := 0 if div == 0 else (fs - 1 - fy) / div
			var tt := float(y - top * s) / float((bot - top + 1) * s)
			var col := Color(String(bands[mini(bands.size() - 1, int(tt * bands.size()))]))
			for x in mw * s:
				var fx := x / s
				if m[fy * mw + fx] == 0:
					continue
				var c := col
				if y % s == 0 and (fy == 0 or m[(fy - 1) * mw + fx] == 0):
					c = col.lightened(0.25)                          # a light top edge (chunky, not flat)
				var px := pad + x + off
				var py := pad + y
				body[py * W + px] = c
				lay[py * W + px] = 1
	if has_out:
		_grow(lay, W, H, 1, 2)
	if has_out2:
		_grow(lay, W, H, 2, 3)
	# the shadow: down-right of everything drawn so far
	var src := lay.duplicate()
	for y in H:
		for x in W:
			if src[y * W + x] == 0:
				continue
			for k in range(1, d + 1):
				var qx := x + k
				var qy := y + k
				if qx < W and qy < H and lay[qy * W + qx] == 0:
					lay[qy * W + qx] = 4
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var oc := Color(String(st.out)) if has_out else Color.TRANSPARENT
	var oc2 := Color(String(st.out2)) if has_out2 else Color.TRANSPARENT
	var sc := Color(String(st.shadow))
	for y in H:
		for x in W:
			match lay[y * W + x]:
				1: img.set_pixel(x, y, body[y * W + x])
				2: img.set_pixel(x, y, oc)
				3: img.set_pixel(x, y, oc2)
				4: img.set_pixel(x, y, sc)
	return img

## Mark every empty 8-neighbour of a cell with layer <= from_max as layer `to`.
static func _grow(lay: PackedByteArray, W: int, H: int, from_max: int, to: int) -> void:
	var src := lay.duplicate()
	for y in H:
		for x in W:
			var v := src[y * W + x]
			if v == 0 or v > from_max:
				continue
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var qx: int = x + dx
					var qy: int = y + dy
					if qx >= 0 and qy >= 0 and qx < W and qy < H and lay[qy * W + qx] == 0:
						lay[qy * W + qx] = to
