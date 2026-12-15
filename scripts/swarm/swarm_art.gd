class_name SwarmArt
extends RefCounted
## BROODRUSH art: every sprite is built in code ONCE at start into ONE atlas ImageTexture
## (+ a white silhouette of each sprite for the hit flash). Never per frame.
## Look rules (T): pixel art, stepped colour bands, no smooth gradients, no anti-aliasing.
## Use: var art := SwarmArt.new(); art.reg["skitter_0_1"] -> Rect2 in art.tex; art.wreg[...] = white.
## Movers come in 8 directions: dir 0 = E, then clockwise on screen (1 = SE, 2 = S ... 7 = NE).

# ---------------------------------------------------------------- palette
const C := {
	# ground (deep teal-grey) + letterbox
	"g0": "141e20", "g1": "1a2729", "g2": "203033", "g3": "283b3e", "g4": "33494c", "box": "0a0d10",
	# the brood
	"bo": "1a0c22", "bd": "34163f", "bp": "5a2470", "bm": "8e3290", "bh": "c650b4", "bk": "f08ade",
	"bb": "e6dac4", "bs": "aa9a86",
	# creep
	"c0": "26132f", "c1": "2c1636", "c2": "381c45", "c3": "4f245e", "c4": "6e2e7e",
	# bio
	"v0": "16301a", "v1": "2c6a2a", "v2": "4eae3a", "v3": "9cf05a", "v4": "e2ffaa",
	# the outpost
	"ro": "24100a", "r1": "5a2410", "r2": "8e3c18", "r3": "d0682a", "r4": "f4a85a",
	"s0": "1c2226", "s1": "343e46", "s2": "5a6874", "s3": "8e9eac", "s4": "c8d4dc",
	"cy": "48f4ff", "cd": "1a8ca4",
	"w": "ffffff",
}
static var _cols := {}

static func col(k: String) -> Color:
	if not _cols.has(k):
		_cols[k] = Color.html(C[k])
	return _cols[k]

# ---------------------------------------------------------------- the atlas
const ATLAS_W := 256
var img: Image
var tex: ImageTexture
var reg := {}                       # name -> Rect2 (colour sprite)
var wreg := {}                      # name -> Rect2 (white silhouette, same size)
var _sx := 1
var _sy := 1
var _row_h := 0

func _init() -> void:
	img = Image.create(ATLAS_W, 512, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(0, 0, 4, 4), Color.WHITE)       # the white px (rects, lines, pixels)
	reg["px"] = Rect2(1, 1, 1, 1)
	_sx = 6
	_build_movers()
	_build_buildings()
	_build_small()
	var used := _sy + _row_h + 1
	var out := Image.create(ATLAS_W, used, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(0, 0, ATLAS_W, used), Vector2i.ZERO)
	img = out
	tex = ImageTexture.create_from_image(img)

## Place a sprite (an Image) and its white silhouette in the atlas.
func put(name: String, s: Image) -> void:
	var w := s.get_width()
	var h := s.get_height()
	if _sx + w * 2 + 3 > ATLAS_W:
		_sx = 1
		_sy += _row_h + 1
		_row_h = 0
	img.blit_rect(s, Rect2i(0, 0, w, h), Vector2i(_sx, _sy))
	reg[name] = Rect2(_sx, _sy, w, h)
	var wx := _sx + w + 1
	for y in h:
		for x in w:
			if s.get_pixel(x, y).a > 0.0:
				img.set_pixel(wx + x, _sy + y, Color.WHITE)
	wreg[name] = Rect2(wx, _sy, w, h)
	_sx = wx + w + 1
	_row_h = maxi(_row_h, h)

## A pixel map (rows of chars) -> Image. key: char -> palette key; "." = clear.
static func from_rows(rows: Array, key: Dictionary) -> Image:
	var h := rows.size()
	var w := 0
	for r in rows:
		w = maxi(w, String(r).length())
	var s := Image.create(w, h, false, Image.FORMAT_RGBA8)
	s.fill(Color(0, 0, 0, 0))
	for y in h:
		var r: String = rows[y]
		for x in r.length():
			var ch := r[x]
			if ch != "." and key.has(ch):
				s.set_pixel(x, y, col(key[ch]))
	return s

## Exact 90 deg turn clockwise (screen, y down) of a square sprite.
static func rot90(s: Image) -> Image:
	var n := s.get_width()
	var c := (n - 1) / 2
	var o := Image.create(n, n, false, Image.FORMAT_RGBA8)
	o.fill(Color(0, 0, 0, 0))
	for y in n:
		for x in n:
			var dx := x - c
			var dy := y - c
			o.set_pixel(c - dy, c + dx, s.get_pixel(x, y))
	return o

## 45 deg turn clockwise by nearest sampling (the diagonal frame; looked at by hand).
static func rot45(s: Image) -> Image:
	var n := s.get_width()
	var c := float(n - 1) * 0.5
	var o := Image.create(n, n, false, Image.FORMAT_RGBA8)
	o.fill(Color(0, 0, 0, 0))
	var k := cos(PI / 4.0)
	for y in n:
		for x in n:
			var dx := float(x) - c
			var dy := float(y) - c
			var sx := roundi(c + dx * k + dy * k)
			var sy := roundi(c - dx * k + dy * k)
			if sx >= 0 and sy >= 0 and sx < n and sy < n:
				o.set_pixel(x, y, s.get_pixel(sx, sy))
	return o

## 8 directions from an E-facing frame (and an optional hand-drawn SE frame).
func put_dirs(base: String, east: Image, se: Image = null) -> void:
	var e := east
	var d := se if se != null else rot45(east)
	for i in 4:
		put("%s_%d" % [base, i * 2], e)
		put("%s_%d" % [base, i * 2 + 1], d)
		e = rot90(e)
		d = rot90(d)

# ---------------------------------------------------------------- movers
func _build_movers() -> void:
	# SKITTER: a 4 px biter, bone head + mandibles, magenta back stripe. 2 leg frames.
	var sk := {"o": "bo", "d": "bd", "p": "bp", "m": "bm", "h": "bh", "b": "bb", "l": "bh"}
	var sk_a := ["...........", "...........", "...........", "...l..l....", "....pmmb...", "...dpmhbb..", "....pmmb...", "....l..l...", "...........", "...........", "..........."]
	var sk_b := ["...........", "...........", "...........", "....l..l...", "....pmmb...", "...dpmhbb..", "....pmmb...", "...l..l....", "...........", "...........", "..........."]
	var sk_se_a := ["...........", "...........", "...........", "....l......", "....pm..l..", "...dpmm....", "....mhmb...", ".....mbbb..", "..l...b....", "...........", "..........."]
	var sk_se_b := ["...........", "...........", "...........", "......l....", "....pm.....", "..ldpmm....", "....mhmb...", ".....mbbb..", "......b.l..", "...........", "..........."]
	put_dirs("skitter_0", from_rows(sk_a, sk), from_rows(sk_se_a, sk))
	put_dirs("skitter_1", from_rows(sk_b, sk), from_rows(sk_se_b, sk))
	# DRONE: a bone grub-beetle with a purple back stripe, pink eyes, 2 leg frames.
	var dr := {"s": "bs", "b": "bb", "p": "bp", "m": "bm", "h": "bh", "e": "bk", "l": "bs"}
	var dr_a := ["...........", "...........", "....l..l...", "...sbbbb...", "..sbpppbb..", "..sbmmmbhe.", "..sbpppbb..", "...sbbbb...", "...l..l....", "...........", "..........."]
	var dr_b := ["...........", "...........", "...l..l....", "...sbbbb...", "..sbpppbb..", "..sbmmmbhe.", "..sbpppbb..", "...sbbbb...", "....l..l...", "...........", "..........."]
	put_dirs("drone_0", from_rows(dr_a, dr))
	put_dirs("drone_1", from_rows(dr_b, dr))
	# WORKER (outpost): a little rust crawler on treads, cyan nose light.
	var wk := {"k": "s0", "t": "s2", "r": "r2", "o": "r3", "l": "r4", "c": "cy"}
	var wk_a := ["...........", "...........", "...ktktk...", "...rooor...", "...rolooc..", "...rooor...", "...ktktk...", "...........", "...........", "...........", "..........."]
	var wk_b := ["...........", "...........", "...tktkt...", "...rooor...", "...rolooc..", "...rooor...", "...tktkt...", "...........", "...........", "...........", "..........."]
	put_dirs("worker_0", from_rows(_shift(wk_a, 2), wk))
	put_dirs("worker_1", from_rows(_shift(wk_b, 2), wk))
	# GUARD (outpost): a steel trooper, cyan visor, a gun forward. 2 step frames.
	var gd := {"k": "s0", "s": "s1", "S": "s2", "L": "s3", "c": "cy", "g": "s4", "r": "r2"}
	var gd_a := ["...........", "...........", "...k.ss....", "...sSLSs...", "...sSLcSggg", "...sSSSs...", "...rss.k...", "...........", "...........", "...........", "..........."]
	var gd_b := ["...........", "...........", "....ss.k...", "...sSLSs...", "...sSLcSggg", "...sSSSs...", "...k.ssr...", "...........", "...........", "...........", "..........."]
	put_dirs("guard_0", from_rows(_shift(gd_a, 2), gd))
	put_dirs("guard_1", from_rows(_shift(gd_b, 2), gd))

static func _shift(rows: Array, dy: int) -> Array:
	var out: Array = []
	var w := String(rows[0]).length()
	for i in rows.size():
		var j := i - dy
		out.append(rows[j] if j >= 0 and j < rows.size() else ".".repeat(w))
	return out

# ---------------------------------------------------------------- buildings
func _build_buildings() -> void:
	put("hive_0", _blob(28, 22, 11.0, 13.0, 9.0, ["bo", "bd", "bp", "bm", "bh"], 1.7, false))
	put("hive_1", _blob(28, 22, 11.0, 13.0, 9.0, ["bo", "bd", "bp", "bm", "bh"], 1.7, true))
	put("nest_0", _blob(13, 12, 4.0, 5.5, 4.5, ["bo", "bp", "bm", "bh", "bk"], 2.3, false))
	put("nest_1", _blob(13, 12, 4.0, 5.5, 4.5, ["bo", "bp", "bm", "bh", "bk"], 2.3, true))
	put("pit", _pit())
	put("core_0", _core(false))
	put("core_1", _core(true))
	put("turret", _turret())
	var co := {"o": "bo", "d": "bd", "p": "bp", "m": "bm", "h": "bh", "k": "bk", "b": "bb"}
	var coc := [".ddd.", "dppmd", "dpmpd", "dmppd", "dppmd", "dpmpd", ".ddd."]
	var coc_lit := [".ddd.", "dhhkd", "dhkhd", "dkhhd", "dhhkd", "dhkhd", ".ddd."]
	var coc_big := [".ddd.", "dmpmd", "dpmhd", "dmhmd", "dhmpd", "dpmpd", ".ddd."]
	put("cocoon_0", from_rows(_pad(coc, 7, 9), co))
	put("cocoon_1", from_rows(_pad(coc_big, 7, 9), co))
	put("cocoon_lit", from_rows(_pad(coc_lit, 7, 9), co))
	# bio patches: 3 sizes + the dry stain
	put("patch_3", _patch(5, 31))
	put("patch_2", _patch(3, 47))
	put("patch_1", _patch(1, 59))
	put("patch_0", _patch(0, 61))

static func _pad(rows: Array, w: int, h: int) -> Array:
	var out: Array = []
	var top := (h - rows.size()) / 2
	var left := (w - String(rows[0]).length()) / 2
	for y in h:
		var j := y - top
		if j >= 0 and j < rows.size():
			var r := ".".repeat(left) + String(rows[j])
			out.append(r + ".".repeat(w - r.length()))
		else:
			out.append(".".repeat(w))
	return out

## An organic lump: lumpy ellipse, light from the top left in STEPPED bands, dark outline,
## glowing vents. bands = palette keys dark -> light. live = the breathing frame (vents hot).
static func _blob(w: int, h: int, seed_v: float, rx: float, ry: float, bands: Array, vent_k: float, live: bool) -> Image:
	var s := Image.create(w, h, false, Image.FORMAT_RGBA8)
	s.fill(Color(0, 0, 0, 0))
	var cx := float(w - 1) * 0.5
	var cy := float(h - 1) * 0.5 + 0.5
	var grow := 0.5 if live else 0.0
	var inside := {}
	for y in h:
		for x in w:
			var nx := (float(x) - cx) / (rx + grow)
			var ny := (float(y) - cy) / (ry + grow)
			var a := atan2(ny, nx)
			var lump := 1.0 + 0.10 * sin(a * 5.0 + seed_v) + 0.06 * sin(a * 9.0 + seed_v * 2.3)
			if nx * nx + ny * ny < lump * lump:
				inside[Vector2i(x, y)] = Vector2(nx, ny) / lump
	var light := Vector3(-0.55, -0.7, 0.6).normalized()
	for p: Vector2i in inside:
		var v: Vector2 = inside[p]
		var edge := false
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not inside.has(p + o):
				edge = true
		if edge:
			s.set_pixel(p.x, p.y, col(bands[0]))
			continue
		var z := sqrt(maxf(0.0, 1.0 - v.length_squared()))
		var l := Vector3(v.x, v.y, z).normalized().dot(light)
		var bi := clampi(int(floor((l + 0.25) * 3.2)) + 1, 1, bands.size() - 1)
		# ridges: rings of the lump (organic folds)
		if absf(fmod(v.length() * 4.0 + atan2(v.y, v.x) * 0.6 + seed_v, 1.0)) < 0.12 and bi > 1:
			bi -= 1
		s.set_pixel(p.x, p.y, col(bands[bi]))
	# vents: dark hole + hot ring (the brood glows inside)
	var vents := [Vector2(-0.35, 0.05), Vector2(0.3, -0.25), Vector2(0.15, 0.4)]
	for vv: Vector2 in vents:
		var vx := roundi(cx + vv.x * rx)
		var vy := roundi(cy + vv.y * ry)
		var hot := "bk" if live else "bh"
		for o in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			if inside.has(Vector2i(vx, vy) + o):
				s.set_pixel(vx + o.x, vy + o.y, col(hot))
		if vent_k < 2.0 and inside.has(Vector2i(vx, vy)):
			s.set_pixel(vx, vy, col("bo"))
		elif inside.has(Vector2i(vx, vy)):
			s.set_pixel(vx, vy, col("bb" if live else "bk"))
	# bone spikes on the top rim
	if w > 20:
		for sx in [7, 12, 17, 21]:
			for y in h:
				if inside.has(Vector2i(sx, y)):
					if y - 1 >= 0: s.set_pixel(sx, y - 1, col("bb"))
					if y - 2 >= 0 and sx % 2 == 1: s.set_pixel(sx, y - 2, col("bs"))
					break
	return s

static func _pit() -> Image:
	var w := 19
	var h := 13
	var s := Image.create(w, h, false, Image.FORMAT_RGBA8)
	s.fill(Color(0, 0, 0, 0))
	var cx := 9.0
	var cy := 6.0
	for y in h:
		for x in w:
			var nx := (float(x) - cx) / 9.0
			var ny := (float(y) - cy) / 6.0
			var d := nx * nx + ny * ny
			if d >= 1.0:
				continue
			var k := "bo"
			if d > 0.82: k = "bo"
			elif d > 0.55: k = "bm" if ny < 0.0 else "bp"
			elif d > 0.40: k = "bd"
			else: k = "bo" if (x + y) % 2 == 0 or d < 0.25 else "bd"
			s.set_pixel(x, y, col(k))
	# teeth on the inner rim, pointing in
	for i in 10:
		var a := TAU * float(i) / 10.0 + 0.3
		var p := Vector2(cx + cos(a) * 9.0 * 0.66, cy + sin(a) * 6.0 * 0.66)
		var q := Vector2(cx + cos(a) * 9.0 * 0.5, cy + sin(a) * 6.0 * 0.5)
		s.set_pixel(roundi(p.x), roundi(p.y), col("bb"))
		s.set_pixel(roundi(q.x), roundi(q.y), col("bs"))
	return s

static func _core(lit: bool) -> Image:
	var w := 26
	var h := 26
	var s := Image.create(w, h, false, Image.FORMAT_RGBA8)
	s.fill(Color(0, 0, 0, 0))
	var top := 4                          # antenna room
	# body box x 1..24, y top..top+21: top face 7 rows, front face below
	for y in range(top, h):
		for x in range(1, w - 1):
			var k := ""
			var ly := y - top
			if x == 1 or x == w - 2 or y == h - 1 or ly == 0:
				k = "s0"
			elif ly <= 7:                 # the top face (lit)
				k = "s3" if ly == 1 or x == 2 else "s2"
				if (x - 2) % 7 == 0 and ly > 1: k = "s1"             # plate seams
				if ly == 7: k = "s1"
			else:                         # the front face
				k = "s1"
				if x == 2: k = "s2"
				if x == w - 3: k = "s0"
				if ly >= 17: k = "r3" if (x + ly) % 4 < 2 else "s0"     # hazard band
				elif ly >= 15: k = "r2"
				if (x >= 4 and x <= 7 or x >= 18 and x <= 21) and ly >= 9 and ly <= 13:
					k = "r2" if ly > 9 else "r3"                      # rust plates
			s.set_pixel(x, y, col(k))
	# the cyan eye on the front
	for y in range(top + 9, top + 14):
		for x in range(10, 16):
			var e := x == 10 or x == 15 or y == top + 9 or y == top + 13
			s.set_pixel(x, y, col("s0" if e else ("cy" if lit else "cd")))
	if lit:
		s.set_pixel(11, top + 10, col("w"))
		s.set_pixel(12, top + 10, col("w"))
	# antenna + tip
	for y in range(0, top + 1):
		s.set_pixel(19, y, col("s3"))
	s.set_pixel(19, 0, col("cy" if lit else "cd"))
	s.set_pixel(18, 0, col("cd" if lit else "s1"))
	# vents on the top face
	for x in range(5, 9):
		s.set_pixel(x, top + 3, col("s0"))
		s.set_pixel(x, top + 5, col("s0"))
	return s

static func _turret() -> Image:
	var rows := [
		"...kkkkk...",
		"..kSSSSSk..",
		".kSrrrrrSk.",
		"kSrsLLLsrSk",
		"kSrLcLLLrSk",
		"kSrsLLLsrSk",
		".kSrrrrrSk.",
		"..kSSSSSk..",
		"...kkkkk...",
	]
	return from_rows(rows, {"k": "s0", "S": "s2", "r": "r2", "s": "s1", "L": "s3", "c": "cy"})

static func _patch(n: int, seed_v: int) -> Image:
	var w := 13
	var h := 10
	var s := Image.create(w, h, false, Image.FORMAT_RGBA8)
	s.fill(Color(0, 0, 0, 0))
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	if n == 0:                            # dry stain
		for i in 9:
			s.set_pixel(r.randi_range(3, 9), r.randi_range(4, 7), col("v0"))
		return s
	var spots := [Vector2(6, 5), Vector2(3.5, 6.5), Vector2(9, 6.5), Vector2(5, 3), Vector2(8.5, 3.5)]
	for i in n:
		var c: Vector2 = spots[i]
		var rad := 2.4 if i == 0 else 1.8
		for y in h:
			for x in w:
				var d := Vector2(x, y) - c
				if d.length() <= rad:
					var k := "v2"
					if d.x + d.y > rad * 0.6: k = "v1"
					elif d.x + d.y < -rad * 0.5: k = "v3"
					if d.length() > rad - 0.8 and d.y > 0: k = "v0"
					s.set_pixel(x, y, col(k))
		s.set_pixel(roundi(c.x - 1), roundi(c.y - 1), col("v4"))
	return s

# ---------------------------------------------------------------- small bits
func _build_small() -> void:
	var fl := {"b": "bb", "m": "bm", "h": "bh", "d": "bd"}
	put("flag_0", from_rows(["bhhhh", "bhmmh", "bmmh.", "b....", "b....", "b....", "d...."], fl))
	put("flag_1", from_rows(["bhhh.", "bmhhh", "bmmmh", "b....", "b....", "b....", "d...."], fl))
	# pings (white, tinted green / red): 3 frames, closing in
	for f in 3:
		var r := 5 - f * 2
		var s := Image.create(11, 11, false, Image.FORMAT_RGBA8)
		s.fill(Color(0, 0, 0, 0))
		for y in 11:
			for x in 11:
				if absi(x - 5) + absi(y - 5) == r:
					s.set_pixel(x, y, Color.WHITE)
		if f == 2:
			s.set_pixel(5, 5, Color.WHITE)
		put("ping_%d" % f, s)
	# selection rings: flat ellipses (top-down), white
	for rr in [3, 4, 5, 6, 8, 10, 14, 16]:
		put("ring_%d" % rr, _ring(rr, maxi(2, roundi(rr * 0.6))))
	# shadows (drawn tinted dark)
	put("shadow_s", _ellipse(5, 2))
	put("shadow_m", _ellipse(9, 3))
	put("shadow_l", _ellipse(25, 6))
	# HUD egg icons
	var eg := {"o": "bs", "b": "bb", "h": "bh", "m": "bm"}
	put("egg_full", from_rows([".ooo.", "obbbo", "obbho", "obhho", "ohhmo", ".ooo."], eg))
	put("egg_empty", from_rows([".mmm.", "m...m", "m...m", "m...m", "m...m", ".mmm."], eg))
	put("bio_icon", from_rows([".vv.", "vVWv", "vVVv", ".vv."], {"v": "v1", "V": "v2", "W": "v4"}))
	put("carry", from_rows([".v.", "vWv", ".v."], {"v": "v2", "W": "v4"}))
	put("carry_o", from_rows([".v.", "vWv", ".v."], {"v": "r3", "W": "r4"}))

static func _ring(rx: int, ry: int) -> Image:
	var w := rx * 2 + 1
	var h := ry * 2 + 1
	var s := Image.create(w, h, false, Image.FORMAT_RGBA8)
	s.fill(Color(0, 0, 0, 0))
	var ins := func(x: int, y: int) -> bool:
		var nx := float(x - rx) / (float(rx) + 0.5)
		var ny := float(y - ry) / (float(ry) + 0.5)
		return nx * nx + ny * ny <= 1.0
	for y in h:
		for x in w:
			if ins.call(x, y) and (not ins.call(x + 1, y) or not ins.call(x - 1, y) or not ins.call(x, y + 1) or not ins.call(x, y - 1)):
				s.set_pixel(x, y, Color.WHITE)
	return s

static func _ellipse(w: int, h: int) -> Image:
	var s := Image.create(w, h, false, Image.FORMAT_RGBA8)
	s.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var nx := (float(x) + 0.5 - float(w) * 0.5) / (float(w) * 0.5)
			var ny := (float(y) + 0.5 - float(h) * 0.5) / (float(h) * 0.5)
			if nx * nx + ny * ny <= 1.0:
				s.set_pixel(x, y, Color.WHITE)
	return s

# ---------------------------------------------------------------- ground + creep bakes
## The ground: deep teal-grey, value noise cut into 3 bands with an ordered dither at each band
## edge, pebbles, cracks, and the outpost's steel plating round the core. Baked once.
static func ground(w: int, h: int, seed_v: int, core_pos: Vector2) -> Image:
	var s := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = 0.035
	n.fractal_octaves = 3
	var n2 := FastNoiseLite.new()
	n2.seed = seed_v + 7
	n2.frequency = 0.11
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var bands := [col("g0"), col("g1"), col("g2"), col("g3")]
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	for y in h:
		for x in w:
			var v := n.get_noise_2d(x, y) * 0.5 + 0.5           # 0..1
			var f := v * 3.0 + 0.2
			var bi := int(f)
			var frac := f - float(bi)
			var th := (float(bayer[(y % 4) * 4 + (x % 4)]) + 0.5) / 16.0
			if frac > 0.62 and (frac - 0.62) / 0.38 > th:       # dither into the next band near the edge
				bi += 1
			bi = clampi(bi, 0, 2)
			if n2.get_noise_2d(x, y) > 0.55 and bi < 2:
				bi += 1
			s.set_pixel(x, y, bands[bi])
	# pebbles + cracks
	for i in 260:
		var px := r.randi_range(0, w - 2)
		var py := r.randi_range(0, h - 2)
		s.set_pixel(px, py, bands[3])
		if r.randf() < 0.4:
			s.set_pixel(px + 1, py + 1, bands[0])
	for i in 18:
		var p := Vector2(r.randf_range(0, w), r.randf_range(0, h))
		var a := r.randf_range(0, TAU)
		for j in r.randi_range(6, 16):
			a += r.randf_range(-0.6, 0.6)
			p += Vector2(cos(a), sin(a))
			if p.x >= 0 and p.y >= 0 and p.x < w and p.y < h:
				s.set_pixel(int(p.x), int(p.y), bands[0])
	# the outpost pad: steel plates, seams, rust stains
	var pad := Rect2i(int(core_pos.x) - 50, int(core_pos.y) - 44, 100, 88)
	for y in range(maxi(0, pad.position.y), mini(h, pad.end.y)):
		for x in range(maxi(0, pad.position.x), mini(w, pad.end.x)):
			var lx := x - pad.position.x
			var ly := y - pad.position.y
			# a ragged edge: plates break up toward the border
			var edge_d := mini(mini(lx, pad.size.x - 1 - lx), mini(ly, pad.size.y - 1 - ly))
			if edge_d < 6 and n2.get_noise_2d(x * 3, y * 3) * 0.5 + 0.5 > float(edge_d) / 6.0:
				continue
			var k := "s1"
			if lx % 16 == 0 or ly % 12 == 0: k = "s0"
			elif lx % 16 == 1 or ly % 12 == 1: k = "s2"
			elif n.get_noise_2d(x * 2, y * 2) > 0.35: k = "r1"
			s.set_pixel(x, y, col(k))
	return s

## Creep cells (2x2 px blocks): each cell gets a threshold radius (distance from the hive,
## bent by noise). The creep at radius R = every cell with threshold < R. Bucketed by whole
## threshold so growing the creep never needs a sort.
static func creep_buckets(cw: int, ch: int, hive_cell: Vector2, seed_v: int) -> Array:
	var n := FastNoiseLite.new()
	n.seed = seed_v + 3
	n.frequency = 0.06
	var buckets: Array = []
	buckets.resize(400)
	for i in 400:
		buckets[i] = []
	for y in ch:
		for x in cw:
			var d := (Vector2(x, y) - hive_cell).length() * 2.0          # in world px
			var t := d * (1.0 + 0.22 * n.get_noise_2d(x, y)) + 5.0 * n.get_noise_2d(x * 2 + 50, y * 2)
			var b := clampi(int(t), 0, 399)
			(buckets[b] as Array).append(y * cw + x)
	return buckets
