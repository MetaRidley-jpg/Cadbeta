class_name SwarmView
extends Node2D
## BROODRUSH drawing (docs/broodrush.md). Lives in the low-res SubViewport (1 world unit = 1 px),
## positioned at the world's offset. Draws ALL units / buildings / effects in ONE _draw from ONE
## atlas (SwarmArt), so the batcher keeps draw calls low. Behind it (show_behind_parent):
##   ground  baked once
##   creep   2x2 px cells, grows with time + brood count, recoloured a few times a second
##   decals  gib splats + husks that stay and fade in STEPS; the last step bakes in for good
## The HUD draws on a second node (HudLayer) over the whole viewport.

const W := 416
const H := 234
const CREEP_DT := 0.25                  # creep update period (sim s)
const CREEP_BASE := 22.0                # creep radius at start (px)
const CREEP_PER_S := 0.16               # + px per sim second
const CREEP_PER_UNIT := 0.35            # + px per brood mover
const CREEP_MAX := 138.0
const DECAL_STEPS := [10.0, 26.0, 48.0] # age (s) where a splat drops a step
const DECAL_ALPHA := [1.0, 0.72, 0.5]
const DECAL_KEEP := 0.32                # the stain that stays for good
const DECAL_MAX := 420
const PART_MAX := 520
const HP_COLS := ["e03a3a", "f0c040", "9cf05a"]

var scene: Node                         # SwarmScene (selection, modes, layout, buttons)
var sim: SwarmSim
var art: SwarmArt
var tex: ImageTexture
var hud: Node2D

var _ground: Sprite2D
var _creep_spr: Sprite2D
var _decal_spr: Sprite2D
var _creep_img: Image
var _creep_tex: ImageTexture
var _buckets: Array = []
var _creep_r := 0.0
var _creep_done := -1                   # highest bucket already coloured
var _creep_clock := 0.0
var _decal_img: Image
var _perm_img: Image
var _decal_tex: ImageTexture
var _decals: Array = []                 # {px: PackedInt32Array (x,y pairs), cols: Array[Color], age, step}
var _decal_clock := 0.0
var _decal_dirty := false

var parts: Array = []                   # {p, v, life, max, c}
var tracers: Array = []                 # {a, b, life, c}
var pings: Array = []                   # {p, age, attack}
var flashes: Array = []                 # {p, age, c, big}
var aim := {}                           # turret id -> angle
var shake := 0.0
var _rng := RandomNumberGenerator.new()
var _buckets_y: Array = []
var _font: Font
var _cols := {}
var _bflash := false
var hud_us := 0
var _ring_col := Color.GREEN
var draw_us := 0                        # profiling: the last world _draw cost (us)                    # the building being drawn flickers a half-white tint

func setup(sc: Node, a: SwarmArt) -> void:
	scene = sc
	art = a
	tex = a.tex
	_font = DfPix.font()
	_ground = Sprite2D.new()
	_ground.centered = false
	_ground.show_behind_parent = true
	add_child(_ground)
	_creep_spr = Sprite2D.new()
	_creep_spr.centered = false
	_creep_spr.scale = Vector2(2, 2)
	_creep_spr.show_behind_parent = true
	add_child(_creep_spr)
	_decal_spr = Sprite2D.new()
	_decal_spr.centered = false
	_decal_spr.show_behind_parent = true
	add_child(_decal_spr)
	_buckets_y.resize(H + 40)
	for i in _buckets_y.size():
		_buckets_y[i] = []

func reset(s: SwarmSim, seed_v: int) -> void:
	sim = s
	_rng.seed = seed_v * 31 + 5
	_ground.texture = ImageTexture.create_from_image(SwarmArt.ground(W, H, seed_v, SwarmSim.CORE_POS))
	_creep_img = Image.create(W / 2, H / 2 + 1, false, Image.FORMAT_RGBA8)
	_creep_img.fill(Color(0, 0, 0, 0))
	_creep_tex = ImageTexture.create_from_image(_creep_img)
	_creep_spr.texture = _creep_tex
	_buckets = SwarmArt.creep_buckets(W / 2, H / 2 + 1, SwarmSim.HIVE_POS / 2.0, seed_v)
	_creep_r = 0.0
	_creep_done = -1
	_creep_clock = 0.0
	_perm_img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_perm_img.fill(Color(0, 0, 0, 0))
	_decal_img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_decal_img.fill(Color(0, 0, 0, 0))
	_decal_tex = ImageTexture.create_from_image(_decal_img)
	_decal_spr.texture = _decal_tex
	_decals.clear()
	parts.clear()
	tracers.clear()
	pings.clear()
	flashes.clear()
	aim.clear()
	shake = 0.0
	_grow_creep(true)

func c(k: String) -> Color:
	if not _cols.has(k):
		_cols[k] = Color.html(SwarmArt.C[k]) if SwarmArt.C.has(k) else Color.html(k)
	return _cols[k]

# ---------------------------------------------------------------- events -> effects
func on_event(e: Dictionary) -> void:
	var p: Vector2 = e["pos"]
	match String(e["type"]):
		"order":
			pings.append({"p": p, "age": 0.0, "attack": bool(e.get("attack", false))})
		"rally":
			pings.append({"p": p, "age": 0.0, "attack": true})
		"hatch":
			var n := 10 + int(e.get("n", 1)) * 4
			for i in n:
				var a := _rng.randf_range(0, TAU)
				_part(p, Vector2(cos(a), sin(a)) * _rng.randf_range(14, 40), _rng.randf_range(0.15, 0.4), ["bb", "bk", "bh", "bm"][i % 4])
			flashes.append({"p": p, "age": 0.0, "c": c("bk"), "big": false})
			_splat(p, 3, 5, ["bd", "bp", "bs"], 0)        # the husk stays
		"death":
			_death(p, String(e.get("kind", "")), int(e.get("team", 0)), bool(e.get("big", false)))
		"shot":
			var to: Vector2 = e["to"]
			var kind := String(e.get("kind", ""))
			var from := p + Vector2(0, -1)
			if kind == "turret":
				var best: SwarmSim.Unit = null
				for u: SwarmSim.Unit in sim.units:
					if u.kind == "turret" and u.pos.distance_squared_to(p) < 4.0:
						best = u
						break
				var ang := (to - p).angle()
				if best != null:
					aim[best.id] = ang
				from = p + Vector2(cos(ang), sin(ang)) * 6.0 + Vector2(0, -1)
			tracers.append({"a": from, "b": to + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)), "life": 0.08, "c": c("cy") if kind == "turret" else c("r4")})
			flashes.append({"p": from, "age": 0.0, "c": c("w"), "big": false})
			_part(to, Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-20, 20)), 0.12, "r4" if kind == "guard" else "cy")
		"bite":
			if _rng.randf() < 0.45:
				var mine := String(e.get("kind", "")) in ["skitter", "drone"]
				_part(p + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)), Vector2(_rng.randf_range(-16, 16), _rng.randf_range(-16, 16)), 0.12, "bb" if mine else "r3")
		"pit_done":
			for i in 18:
				var a2 := _rng.randf_range(0, TAU)
				_part(p, Vector2(cos(a2), sin(a2)) * _rng.randf_range(10, 30), 0.4, ["bk", "bh", "bb"][i % 3])
		"win", "lose":
			shake = 3.0

func _death(p: Vector2, kind: String, team: int, big: bool) -> void:
	var cols: Array
	var spark: Array
	if team == 0:
		cols = ["bd", "bp", "bm", "bp", "bd", "bb"]
		spark = ["bm", "bh", "bk", "bb"]
	else:
		cols = ["ro", "s0", "r1", "s1", "r2", "s2"]
		spark = ["r3", "r4", "s3", "cy"]
	var n := 8
	var rad := 3
	var cnt := 9
	match kind:
		"hive", "core":
			n = 70
			rad = 16
			cnt = 170
			shake = maxf(shake, 4.0)
		"turret", "pit":
			n = 34
			rad = 8
			cnt = 60
			shake = maxf(shake, 2.0)
		"nest", "cocoon", "guard":
			n = 16
			rad = 5
			cnt = 18
		"worker":
			n = 12
			rad = 4
			cnt = 13
	for i in n:
		var a := _rng.randf_range(0, TAU)
		var sp := _rng.randf_range(10, 34) * (2.0 if big else 1.0)
		_part(p, Vector2(cos(a), sin(a)) * sp, _rng.randf_range(0.18, 0.5 if big else 0.35), spark[i % spark.size()])
	if big:
		flashes.append({"p": p, "age": 0.0, "c": c("w"), "big": true})
		_scorch(p, rad, team)
	_splat(p, rad, cnt, cols, 1 if team == 0 else 2)

## A splat decal: clumps of pixels round p. style 0 husk, 1 goo, 2 scrap.
func _splat(p: Vector2, rad: int, cnt: int, cols: Array, style: int) -> void:
	var px := PackedInt32Array()
	var cl: Array = []
	var cx := int(p.x)
	var cy := int(p.y)
	for i in cnt:
		var a := _rng.randf_range(0, TAU)
		var d := _rng.randf_range(0, float(rad)) * (0.6 if i % 3 == 0 else 1.0)
		var x := cx + int(round(cos(a) * d))
		var y := cy + int(round(sin(a) * d * 0.75))
		if x < 0 or y < 0 or x >= W or y >= H:
			continue
		px.append(x)
		px.append(y)
		cl.append(c(cols[i % cols.size()]))
		if style == 1 and _rng.randf() < 0.35 and x + 1 < W:        # goo clumps 2 wide
			px.append(x + 1)
			px.append(y)
			cl.append(c(cols[0]))
	var dc := {"px": px, "cols": cl, "age": 0.0, "step": 0}
	_decals.append(dc)
	_stamp(_decal_img, dc, DECAL_ALPHA[0])
	_decal_dirty = true
	if _decals.size() > DECAL_MAX:
		_bake(_decals.pop_front())

## A building's wreck: a dense dark crater (flat ellipse, ragged edge) + bright bits.
func _scorch(p: Vector2, rad: int, team: int) -> void:
	var px := PackedInt32Array()
	var cl: Array = []
	var dark := [c("0c0a0e"), c("bo") if team == 0 else c("ro"), c("0c0a0e"), c("s0") if team == 1 else c("bd")]
	var bits := ["bb", "bk", "bm"] if team == 0 else ["s2", "r3", "cy", "s3"]
	var ry := maxf(2.0, float(rad) * 0.7)
	for y in range(-int(ry) - 1, int(ry) + 2):
		for x in range(-rad - 1, rad + 2):
			var d := Vector2(float(x) / float(rad), float(y) / ry).length()
			if d > 1.0 - _rng.randf() * 0.25:
				continue
			var wx := int(p.x) + x
			var wy := int(p.y) + y
			if wx < 0 or wy < 0 or wx >= W or wy >= H:
				continue
			px.append(wx)
			px.append(wy)
			if _rng.randf() < 0.08:
				cl.append(c(bits[_rng.randi() % bits.size()]))
			else:
				cl.append(dark[0] if d < 0.55 else dark[1 + _rng.randi() % 3])
	var dc := {"px": px, "cols": cl, "age": 0.0, "step": 0}
	_decals.append(dc)
	_stamp(_decal_img, dc, DECAL_ALPHA[0])
	_decal_dirty = true

func _stamp(img: Image, dc: Dictionary, alpha: float) -> void:
	var px: PackedInt32Array = dc["px"]
	var cl: Array = dc["cols"]
	for i in cl.size():
		var col: Color = cl[i]
		img.set_pixel(px[i * 2], px[i * 2 + 1], Color(col.r, col.g, col.b, alpha))

func _bake(dc: Dictionary) -> void:
	_stamp(_perm_img, dc, DECAL_KEEP)

func _part(p: Vector2, v: Vector2, life: float, ck: String) -> void:
	if parts.size() >= PART_MAX:
		return
	parts.append({"p": p, "v": v, "life": life, "max": life, "c": c(ck)})

# ---------------------------------------------------------------- per frame
func advance(dt: float) -> void:
	if dt <= 0.0:
		return
	var keep: Array = []
	for pa in parts:
		pa["life"] -= dt
		if pa["life"] > 0.0:
			pa["p"] += pa["v"] * dt
			pa["v"] *= maxf(0.0, 1.0 - dt * 5.0)
			keep.append(pa)
	parts = keep
	var kt: Array = []
	for t in tracers:
		t["life"] -= dt
		if t["life"] > 0.0:
			kt.append(t)
	tracers = kt
	var kp: Array = []
	for pg in pings:
		pg["age"] += dt
		if pg["age"] < 0.36:
			kp.append(pg)
	pings = kp
	var kf: Array = []
	for f in flashes:
		f["age"] += dt
		if f["age"] < (0.2 if f["big"] else 0.07):
			kf.append(f)
	flashes = kf
	shake = maxf(0.0, shake - dt * 8.0)
	_creep_clock += dt
	if _creep_clock >= CREEP_DT:
		_creep_clock = 0.0
		_grow_creep(false)
	_decal_clock += dt
	for dc in _decals:
		dc["age"] += dt
	if _decal_clock >= 1.0:
		_decal_clock = 0.0
		_fade_decals()
	if _decal_dirty:
		_decal_dirty = false
		_decal_tex.update(_decal_img)

func _fade_decals() -> void:
	var changed := false
	var keep: Array = []
	for dc in _decals:
		var st := 0
		while st < DECAL_STEPS.size() and dc["age"] >= DECAL_STEPS[st]:
			st += 1
		if st != dc["step"]:
			changed = true
			dc["step"] = st
		if st >= DECAL_STEPS.size():
			_bake(dc)
		else:
			keep.append(dc)
	_decals = keep
	if changed:
		_decal_img.copy_from(_perm_img)
		for dc in _decals:
			_stamp(_decal_img, dc, DECAL_ALPHA[dc["step"]])
		_decal_dirty = true

func _grow_creep(force: bool) -> void:
	var movers := 0
	for u: SwarmSim.Unit in sim.units:
		if u.team == 0 and not u.is_building():
			movers += 1
	var want := CREEP_BASE + sim.time * CREEP_PER_S + float(movers) * CREEP_PER_UNIT
	if not sim.hive.alive():
		want = _creep_r
	want = minf(want, CREEP_MAX)
	var r := maxf(_creep_r, minf(want, _creep_r + 1.5)) if not force else want
	var top := int(r)
	if top == _creep_done and not force:
		return
	var cw := W / 2
	for b in range(0 if force else maxi(0, top - 9), mini(top + 1, _buckets.size())):
		var t := r - float(b)
		for idx in (_buckets[b] as Array):
			var x: int = idx % cw
			var y: int = idx / cw
			var k := "c1"
			if t < 2.0: k = "c4"
			elif t < 4.0: k = "c3"
			elif t < 7.0: k = "c2"
			else:
				var hsh := (x * 7 + y * 13 + (x * y) % 5) % 9
				k = "c2" if hsh == 0 else ("c0" if hsh < 3 else "c1")
			_creep_img.set_pixel(x, y, c(k))
	_creep_r = r
	_creep_done = top
	_creep_tex.update(_creep_img)

# ---------------------------------------------------------------- draw helpers
func spr(ci: CanvasItem, name: String, at: Vector2, white := false, mod := Color.WHITE) -> void:
	var r: Rect2 = art.wreg[name] if white else art.reg[name]
	ci.draw_texture_rect_region(tex, Rect2(at, r.size), r, mod)

## A building sprite: + a flat half-white flicker when it is being hit.
func bspr(name: String, at: Vector2, mod := Color.WHITE) -> void:
	spr(self, name, at, false, mod)
	if _bflash:
		spr(self, name, at, true, Color(1, 1, 1, 0.5))

func rect(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_texture_rect_region(tex, r, art.reg["px"], col)

func px(ci: CanvasItem, x: int, y: int, col: Color) -> void:
	ci.draw_texture_rect_region(tex, Rect2(x, y, 1, 1), art.reg["px"], col)

func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	var x0 := int(a.x)
	var y0 := int(a.y)
	var x1 := int(b.x)
	var y1 := int(b.y)
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	var guard := 0
	while guard < 600:
		guard += 1
		px(ci, x0, y0, col)
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy

func box(ci: CanvasItem, r: Rect2, col: Color) -> void:
	rect(ci, Rect2(r.position.x, r.position.y, r.size.x, 1), col)
	rect(ci, Rect2(r.position.x, r.end.y - 1, r.size.x, 1), col)
	rect(ci, Rect2(r.position.x, r.position.y, 1, r.size.y), col)
	rect(ci, Rect2(r.end.x - 1, r.position.y, 1, r.size.y), col)

static func dir8(v: Vector2) -> int:
	return posmod(roundi(v.angle() / (PI / 4.0)), 8)

# ---------------------------------------------------------------- the world
func _draw() -> void:
	if sim == null:
		return
	var t0 := Time.get_ticks_usec()
	_draw_world()
	draw_us = Time.get_ticks_usec() - t0

func _draw_world() -> void:
	var t := sim.time
	# bio patches
	for pa: Dictionary in sim.patches:
		var b: float = pa["bio"]
		var st := 3 if b > SwarmSim.PATCH_BIO * 0.6 else (2 if b > SwarmSim.PATCH_BIO * 0.25 else (1 if b > 0.0 else 0))
		var pp: Vector2 = pa["pos"]
		spr(self, "patch_%d" % st, (pp - Vector2(6, 5)).floor())
	# the rally flag (only once skitters can exist)
	if sim.pit_state() != "none" or scene.rally_armed:
		var rp := sim.rally.floor()
		if int(t * 3.0) % 2 == 0:
			spr(self, "ring_4", rp - Vector2(4, 1), false, c("bm"))
		spr(self, "flag_%d" % (int(t * 4.0) % 2), rp - Vector2(1, 7))
	# y-sort: buckets by foot y
	for bk in _buckets_y:
		(bk as Array).clear()
	for u: SwarmSim.Unit in sim.units:
		var fy := clampi(int(u.pos.y + u.r), 0, _buckets_y.size() - 1)
		(_buckets_y[fy] as Array).append(u)
	var sel: Dictionary = scene.sel
	_ring_col = c("v3") if sel.size() <= 24 else c("v1")
	for bk in _buckets_y:
		for u: SwarmSim.Unit in bk:
			_unit(u, t, sel.has(u.id))
	# tracers + flashes + particles over the units
	for tr in tracers:
		line(self, tr["a"], tr["b"], tr["c"])
	for f in flashes:
		var fp: Vector2 = (f["p"] as Vector2).floor()
		if f["big"]:
			var fr := 3 if f["age"] < 0.07 else (2 if f["age"] < 0.14 else 1)
			spr(self, "ping_%d" % (3 - fr), fp - Vector2(5, 5), false, f["c"])
			rect(self, Rect2(fp - Vector2(2, 2), Vector2(5, 5)), c("bk") if f["age"] < 0.1 else c("r4"))
		else:
			rect(self, Rect2(fp - Vector2(1, 1), Vector2(2, 2)) if f["c"] != c("w") else Rect2(fp, Vector2(1, 1)), f["c"])
	for pa2 in parts:
		var pp2: Vector2 = pa2["p"]
		px(self, int(pp2.x), int(pp2.y), pa2["c"])
	for pg in pings:
		var fi := 0 if pg["age"] < 0.1 else (1 if pg["age"] < 0.2 else 2)
		spr(self, "ping_%d" % fi, (pg["p"] as Vector2).floor() - Vector2(5, 5), false, c("e03a3a") if pg["attack"] else c("v3"))
	# the drag box
	if scene.box_on:
		var r: Rect2 = scene.box_world()
		box(self, Rect2(r.position.floor(), r.size.floor() + Vector2.ONE), c("v3"))

func _unit(u: SwarmSim.Unit, t: float, selected: bool) -> void:
	var p := u.pos.floor()
	var fl := u.hit_flash > 0.0
	_bflash = fl and u.is_building() and u.kind != "cocoon"
	if _bflash:
		fl = false                      # big things: no solid white block (they are hit all the time)
		_bflash = int(t * 15.0) % 2 == 0
	match u.kind:
		"skitter", "drone", "worker", "guard":
			if selected:                # a big pack gets a dim ring (a wall of bright rings hides the swarm)
				spr(self, "ring_3" if u.kind == "skitter" else "ring_4", p - Vector2(3 if u.kind == "skitter" else 4, 1), false, _ring_col)
			var moving := u.vel.length_squared() > 9.0
			var fr := (int(t * (10.0 if u.kind == "skitter" else 6.0) + float(u.id)) % 2) if moving else 0
			if u.kind == "drone" and not moving:
				fr = int(t * 2.0 + float(u.id)) % 2 if u.order == "harvest" and u.timer > 0.0 else 0
			spr(self, "%s_%d_%d" % [u.kind, fr, dir8(u.face)], p - Vector2(5, 5), fl)
			if u.carry > 0.0 and not fl:
				var bp := (u.pos - u.face * 2.5).floor() - Vector2(1, 2)
				spr(self, "carry" if u.team == 0 else "carry_o", bp)
			if u.hp < u.max_hp:
				_hp(u, p + Vector2(0, -5), 5 if u.kind == "skitter" else 6)
		"cocoon":
			var pulse := int(t * 3.0 + float(u.id) * 0.7) % 2
			var top := p - Vector2(3, 5)
			spr(self, "cocoon_%d" % pulse, top, fl)
			if not fl:
				var n := ceili(u.progress() * 7.0)
				if n > 0:
					var lr: Rect2 = art.reg["cocoon_lit"]
					draw_texture_rect_region(tex, Rect2(top + Vector2(0, 8 - n), Vector2(7, n)), Rect2(lr.position + Vector2(0, 8 - n), Vector2(7, n)), Color.WHITE)
			if u.hp < u.max_hp:
				_hp(u, p + Vector2(0, -7), 6)
		"hive":
			spr(self, "shadow_l", p + Vector2(-12, 7), false, Color(0, 0, 0, 0.45))
			if selected:
				spr(self, "ring_14", p - Vector2(14, -1), false, c("v3"))
			bspr("hive_%d" % (int(t * 1.2) % 2), p - Vector2(14, 12))
			if u.hp < u.max_hp:
				_hp(u, p + Vector2(0, -15), 22)
		"pit":
			if u.done:
				bspr("pit", p - Vector2(9, 6))
			else:
				bspr("pit", p - Vector2(9, 6), Color(0.5, 0.45, 0.55))
				_bar(p + Vector2(0, 8), 16, u.progress(), c("bk"))
			if u.hp < u.max_hp and u.done:
				_hp(u, p + Vector2(0, -8), 14)
		"nest":
			var bob := int(t * 2.0 + float(u.id)) % 2
			spr(self, "shadow_m", p + Vector2(-4, 4), false, Color(0, 0, 0, 0.4))
			spr(self, "nest_%d" % (int(t * 1.5 + float(u.id)) % 2), p - Vector2(6, 13 + bob), fl)
			if int(t * 3.0 + float(u.id)) % 3 != 0:
				px(self, int(p.x) - 2, int(p.y) - 2 - bob, c("bp"))
				px(self, int(p.x) + 1, int(p.y) - 1 - bob, c("bp"))
			if u.hp < u.max_hp:
				_hp(u, p + Vector2(0, -16), 10)
		"core":
			spr(self, "shadow_l", p + Vector2(-12, 9), false, Color(0, 0, 0, 0.5))
			bspr("core_%d" % (int(t * 2.0) % 2), p - Vector2(13, 16))
			if u.hp < u.max_hp:
				_hp(u, p + Vector2(0, -18), 24)
		"turret":
			spr(self, "shadow_m", p + Vector2(-4, 3), false, Color(0, 0, 0, 0.45))
			bspr("turret", p - Vector2(5, 5))
			var ang: float = aim.get(u.id, PI)
			var tip := u.pos + Vector2(cos(ang), sin(ang)) * 6.0 + Vector2(0, -1)
			line(self, u.pos + Vector2(0, 0), tip + Vector2(0, 1), c("s0"))
			line(self, u.pos + Vector2(0, -1), tip, c("w") if _bflash else c("s4"))
			if u.hp < u.max_hp:
				_hp(u, p + Vector2(0, -8), 12)

## A 1 px health bar, stepped: whole px, 3 colours by thirds.
func _hp(u: SwarmSim.Unit, at: Vector2, w: int) -> void:
	var f := clampf(u.hp / u.max_hp, 0.0, 1.0)
	var x := int(at.x) - w / 2
	var n := maxi(1, ceili(f * float(w)))
	rect(self, Rect2(x, at.y, w, 1), c("bo") if u.team == 0 else c("ro"))
	rect(self, Rect2(x, at.y, n, 1), c(HP_COLS[mini(2, int(f * 3.0))]))

func _bar(at: Vector2, w: int, f: float, col: Color) -> void:
	var x := int(at.x) - w / 2
	rect(self, Rect2(x - 1, at.y - 1, w + 2, 3), c("bo"))
	var n := int(f * float(w))
	if n > 0:
		rect(self, Rect2(x, at.y, n, 1), col)

# ---------------------------------------------------------------- HUD (over the whole viewport)
class HudLayer extends Node2D:
	var view: SwarmView
	func _draw() -> void:
		var t0 := Time.get_ticks_usec()
		view.draw_hud(self)
		view.hud_us = Time.get_ticks_usec() - t0

func text(ci: CanvasItem, at: Vector2, s: String, col: Color, shadow := true) -> void:
	var asc := _font.get_ascent(DfPix.FONT_PX)
	if shadow:
		ci.draw_string(_font, at + Vector2(1, asc + 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.FONT_PX, c("bo"))
	ci.draw_string(_font, at + Vector2(0, asc), s, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.FONT_PX, col)

func tw(s: String) -> int:
	return int(_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.FONT_PX).x)

func draw_hud(ci: CanvasItem) -> void:
	if sim == null:
		return
	var L: Dictionary = scene.lay
	var vw: int = L["vw"]
	var top: Rect2 = L["top"]
	# ---- the top bar
	rect(ci, top, c("bo"))
	rect(ci, Rect2(top.position.x, top.end.y - 1, top.size.x, 1), c("bd"))
	var x := int(top.position.x) + 3
	var y := int(top.position.y) + 1
	spr(ci, "bio_icon", Vector2(x, y + 2))
	x += 6
	text(ci, Vector2(x, y), str(int(sim.bio)), c("v3"))
	x += maxi(tw(str(int(sim.bio))), tw("0000")) + 7
	var fu := sim.food_used()
	var fc := sim.food_cap()
	text(ci, Vector2(x, y), "FOOD", c("bs"))
	x += tw("FOOD") + 3
	var fs := "%s/%d" % [_num(fu), int(fc)]
	text(ci, Vector2(x, y), fs, c("r4") if fu >= fc - 0.01 else c("bb"))
	x += maxi(tw(fs), tw("00/00")) + 7
	text(ci, Vector2(x, y), "EGGS", c("bs"))
	x += tw("EGGS") + 3
	var ew := SwarmSim.EGG_MAX * 6 - 1
	for i in SwarmSim.EGG_MAX:
		spr(ci, "egg_full" if i < sim.eggs else "egg_empty", Vector2(x + i * 6, y))
	# the next-egg fill: 1 px, stepped in 8 parts
	if sim.eggs < SwarmSim.EGG_MAX:
		var seg := int(sim.egg_timer / SwarmSim.EGG_TIME * 8.0)
		rect(ci, Rect2(x, y + 7, ew, 1), c("bd"))
		rect(ci, Rect2(x, y + 7, int(float(ew) * float(seg) / 8.0), 1), c("bh"))
	x += ew + 8
	text(ci, Vector2(x, y), "PIT", c("bs"))
	x += tw("PIT") + 3
	var ps := sim.pit_state()
	var pv := "--"
	var pc := c("s2")
	if ps == "building":
		pv = "%d%%" % int(sim.pit().progress() * 100.0)
		pc = c("bh")
	elif ps == "done":
		pv = "OK"
		pc = c("v3")
	text(ci, Vector2(x, y), pv, pc)
	x += maxi(tw(pv), tw("00%")) + 7
	text(ci, Vector2(x, y), "SWARM", c("bs"))
	x += tw("SWARM") + 3
	text(ci, Vector2(x, y), str(sim.count("skitter")), c("bk"))
	var tt := sim.end_time if sim.state != "play" else sim.time
	var ts := "%d:%02d" % [int(tt) / 60, int(tt) % 60]
	text(ci, Vector2(int(top.end.x) - tw(ts) - 4, y), ts, c("bb"))
	# ---- the buttons (the end screen draws its RETRY over the panel)
	if not scene.end_shown:
		for b: Dictionary in scene.buttons:
			_button(ci, b)
	# ---- message + selection line
	var my: int = L["msg_y"]
	if scene.msg_t > 0.0 and scene.msg != "":
		var m: String = scene.msg
		text(ci, Vector2(vw / 2 - tw(m) / 2, my), m, scene.msg_col)
	var ns: int = scene.sel.size()
	if ns > 0 and sim.state == "play":
		var ss := "%d SELECTED" % ns
		text(ci, Vector2(int(L["world"].position.x) + 3, my), ss, c("v3"))
	# ---- the end screen
	if scene.end_shown:
		_end_panel(ci, L)
		for b2: Dictionary in scene.buttons:
			_button(ci, b2)

func _num(f: float) -> String:
	return str(int(f)) if is_equal_approx(f, roundf(f)) else "%.1f" % f

func _button(ci: CanvasItem, b: Dictionary) -> void:
	var r: Rect2 = b["rect"]
	var on: bool = b["enabled"]
	var hot: bool = b["hot"]
	var go: bool = b.get("go", false)
	var face := c("bd")
	var lit := c("bp")
	var dark := c("bo")
	if not on:
		face = c("s0")
		lit = c("s1")
	if go and on:
		face = c("bm")
		lit = c("bh")
	if hot:
		face = c("bh")
		lit = c("bk")
	rect(ci, r, dark)
	var inner := r.grow(-1)
	rect(ci, inner, face)
	rect(ci, Rect2(inner.position, Vector2(inner.size.x, 2)), lit)
	rect(ci, Rect2(inner.position.x, inner.end.y - 2, inner.size.x, 2), Color(0, 0, 0, 0.35))
	var label: String = b["label"]
	var sub: String = b["sub"]
	var lc := c("bb") if on else c("s2")
	var tall := r.size.y >= 22
	var ly := int(r.position.y + r.size.y * 0.5) - (10 if tall and sub != "" else 5)
	text(ci, Vector2(int(r.position.x + r.size.x * 0.5) - tw(label) / 2, ly), label, lc)
	var key: String = b.get("key", "")
	if key != "" and scene.show_keys and r.size.x - tw(label) >= 2 * tw(key) + 8:
		text(ci, Vector2(int(r.position.x) + 3, int(r.position.y) + 2), key, c("bs") if on else c("s1"), false)
	if sub != "" and tall:
		var sc: Color = b.get("sub_col", c("v3"))
		text(ci, Vector2(int(r.position.x + r.size.x * 0.5) - tw(sub) / 2, ly + 10), sub, sc if on or b.get("reason", false) else c("s1"))

func _end_panel(ci: CanvasItem, L: Dictionary) -> void:
	var vw: int = L["vw"]
	var vh: int = L["vh"]
	rect(ci, Rect2(0, 0, vw, vh), Color(0.02, 0.0, 0.04, 0.6))
	var win := sim.state == "win"
	var band := Rect2(0, vh / 2 - 66, vw, 132)
	rect(ci, band, c("bo"))
	rect(ci, Rect2(0, band.position.y, vw, 1), c("bh") if win else c("r2"))
	rect(ci, Rect2(0, band.end.y - 1, vw, 1), c("bh") if win else c("r2"))
	var title := "RUSH CLEAR!" if win else "THE HIVE FELL"
	var tx := DfPixText.tex(title, 3, "sk_x" if win else "dim")
	ci.draw_texture_rect(tx, Rect2(Vector2(vw / 2 - tx.get_width() / 2, band.position.y + 6).floor(), tx.get_size()), false)
	var tt := sim.end_time
	var lines := [
		["TIME", "%d:%02d" % [int(tt) / 60, int(tt) % 60]],
		["KILLS", str(sim.kills)],
		["LOST", str(sim.lost)],
		["SWARM HATCHED", str(sim.hatched)],
	]
	var yy := int(band.position.y) + 6 + tx.get_height() + 4
	for ln in lines:
		var a: String = ln[0]
		var v: String = ln[1]
		text(ci, Vector2(vw / 2 - 4 - tw(a), yy), a, c("bs"))
		text(ci, Vector2(vw / 2 + 4, yy), v, c("bb"))
		yy += 10
