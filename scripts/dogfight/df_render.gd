class_name DfRender
extends Node2D
## SEGA "Super Scaler" renderer for the dogfight (no meshes).
## - Ground + sky: Mode-7 shader (df_super.gdshader) with camera roll.
## - Every object: a baked pixel-stack sprite (DfSprites). Per frame we project it
##   through the chase camera, pick the frame for the angle we see it from, scale it
##   with nearest filtering (chunky pixels up close) and draw far -> near.
## Runs in a 1/3-resolution viewport, upscaled with hard pixels.

const FOV := 70.0
const NEAR := 2.0

var game: Node
var cam_pos := Vector3(0, 60, 100)
var cam_right := Vector3.RIGHT
var cam_up := Vector3.UP
var cam_fwd := Vector3.FORWARD
var focal := 240.0
var view_size := Vector2(240, 346)
var anchor := Vector2(120, 173)     # screen center (HUD uses it)
var fog_end := 2400.0
# T 2026-11-26: "lights should pierce fog". Light sources (explosions, tracers, lasers, the
# boss beam, nav beacons, holo glow) are not faded by fog; they only fade at light_end, far
# past it. In fog they also get a scatter halo (fog_k = fog density, 0..1).
var light_end := 7200.0
var fog_k := 0.0
var _screen_roll := 0.0
var _bg: ColorRect
var _units: Node2D
var _koi_body: Node2D       # holo koi: translucent core (normal blend), behind everything else
var _koi_glow: Node2D       # holo koi: additive light (halo, rim, scan bands, strand fins)
var _rain: Array = []
var _ash: Array = []
var clouds: Array = []              # {pos, img_i, size}
var sparks: Array = []              # boost sparks {pos, vel, life, t, col}
var _motion: Array = []             # top-speed motion lines (screen space)
var _t := 0.0
const NOZZLE_BACK := 8.5            # m behind the jet center
# Boost flame layers per stage: [radius m, length m, color]  (T's sheet)
const FLAME := [
	[[0.3, 1.2, Color("ffb000")], [0.16, 0.6, Color("fff2c0")]],
	[[0.85, 4.5, Color("ff2a1a")], [0.55, 3.0, Color("ff9a00")], [0.28, 1.4, Color("fff27a")]],
	[[1.05, 7.0, Color("4a1590")], [0.72, 5.0, Color("a040ff")], [0.32, 2.0, Color("f0d0ff")]],
	[[1.35, 10.0, Color("1428c8")], [0.9, 7.0, Color("00d8ff")], [0.38, 2.8, Color("ffffff")]],
]
const SPARK_RATE := [0.0, 0.0, 22.0, 44.0]   # top speed: twice boost 2

static var spr := {}                # name -> DfSprites
static var cloud_tex: Array = []    # ImageTexture
const BLAST_PATHS := {"fire": "res://art/fx/explosion.png", "laser": "res://art/fx/explosion_laser.png", "beam": "res://art/fx/explosion_beam.png"}   # 8 square frames in a row (placeholders: tools/make_fx_art.py)
const BLAST_PATH := "res://art/fx/explosion.png"
const BLAST_FRAMES := 8
static var blast_tex: Texture2D
static var blast_texs := {}

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg = ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/dogfight/df_super.gdshader")
	_bg.material = m
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_koi_body = Node2D.new()
	add_child(_koi_body)
	_koi_body.draw.connect(_draw_koi_layer.bind(false))
	_koi_glow = Node2D.new()
	var km := CanvasItemMaterial.new()
	km.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_koi_glow.material = km
	add_child(_koi_glow)
	_koi_glow.draw.connect(_draw_koi_layer.bind(true))
	_units = Node2D.new()
	var um := ShaderMaterial.new()
	um.shader = preload("res://scripts/dogfight/df_units.gdshader")   # visor gradient
	_units.material = um
	add_child(_units)
	_units.draw.connect(_draw_units)
	for k in 160:
		_rain.append(Vector2(randf() * 400.0, randf() * 600.0))
	for k in 70:
		_ash.append(Vector2(randf() * 400.0, randf() * 600.0))

## Bake every static sprite once (cached across matches).
static func bake_all() -> void:
	if spr.has("palm"):
		return
	var pk := Time.get_ticks_usec()
	spr["palm"] = DfSprites.bake_art("palm", _palm_model, 16, [4, 20, 45, 75], 2.6)   # beach v2: tall leaning palms (~22 m)
	spr["spire"] = DfSprites.bake_art("spire", _spire_model, 8, [4, 20, 45, 75], 5.0)
	# 2026-12-06 (T: "low voxel filtered models, rings portals ... trees volcano etc, enhancing the world"):
	# Forma low-voxel variants (tools/forma/examples/world/). They MIX with the carved strips for variety.
	_checker()                                   # the prism-overlap checker, made once at load
	spr["palm_lean"] = DfSprites.bake_art("palm_lean", _palm_model, 16, [4, 20, 45, 75], 2.6)
	spr["spire_rock"] = DfSprites.bake_art("spire_rock", _spire_model, 8, [4, 20, 45, 75], 5.0)
	spr["portal_plinth"] = DfSprites.bake_art("portal_plinth", _plinth_model, 16, [4, 20, 45, 75], PLINTH_M_PER_PX)
	spr["volcano"] = DfSprites.bake_art("volcano", _volcano_model, 1, [2, 12, 25, 45, 75], 6.0)
	spr["ship"] = DfSprites.bake_art("ship", _ship_model, 16, [8, 25, 50, 80], 2.0)
	spr["hoop"] = DfSprites.bake_art("hoop", _hoop_model, 16, [-30, 0, 20, 45, 75], 2.0)
	spr["ring"] = DfSprites.bake_art("ring", _ring_model, 16, [-60, -30, 0, 20, 45, 75], 2.0)   # Forma torus: keeps a body edge-on
	# slice 16v: alien hive placeholders (T redraws later)
	spr["alien_spire"] = DfSprites.bake_art("alien_spire", _alien_spire_model, 8, [4, 20, 45, 75], 5.0)
	spr["gatling"] = DfSprites.bake_art("gatling", _gatling_model, 16, [8, 25, 50, 80], 1.2)
	spr["cannon"] = DfSprites.bake_art("cannon", _cannon_model, 16, [8, 25, 50, 80], 1.5)
	spr["hydra"] = DfSprites.bake_art("hydra", _hydra_model, 16, [8, 25, 50, 80], 1.4)
	spr["mound"] = DfSprites.bake_art("mound", _mound_model, 1, [2, 12, 25, 45, 75], 4.0)
	# slice 16z sky isles (placeholders; T redraws later). Island models are 26 px radius.
	# the floating islands are GEOMETRY now (`_draw_isle3d`); `_isle_model` stays as the shape reference
	spr["blades"] = DfSprites.bake_art("blades", _blades_model, 1, [0], 1.6)
	spr["sniper"] = DfSprites.bake_art("sniper", _sniper_model, 8, [8, 25, 50, 80], 1.4)
	spr["egg"] = DfSprites.bake_art("egg", _egg_model, 1, [2, 12, 25, 45, 75], 2.0)
	for k in 3:
		cloud_tex.append(ImageTexture.create_from_image(_cloud_image(k)))
	for kind in BLAST_PATHS:
		var path: String = BLAST_PATHS[kind]
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path)) if FileAccess.file_exists(path) else null
		if img != null:
			blast_texs[kind] = ImageTexture.create_from_image(img)
		elif ResourceLoader.exists(path):
			blast_texs[kind] = load(path)
	blast_tex = blast_texs.get("fire")
	if DfProf.on:
		print("PROF bake_scenery_ms=%.1f" % ((Time.get_ticks_usec() - pk) / 1000.0))

func setup(g: Node) -> void:
	trails.clear()
	koi.build(randi() % 100000)
	_koi_threats.clear()
	g.weather.lightning.connect(_on_koi_lightning)
	g.weather.asteroid_impact.connect(_on_koi_impact)
	game = g
	var pt := Time.get_ticks_usec()
	bake_all()
	for k in ["player", "fighter", "kamikaze", "boss", "drone", "queen", "akami"]:
		var pk := Time.get_ticks_usec()
		DfPlane.sprites_for(k)    # bake now, not on the jet's first frame on screen
		if DfProf.on:
			print("PROF bake_%s_ms=%.1f" % [k, (Time.get_ticks_usec() - pk) / 1000.0])
	DfWeather.rock_sprites()
	if DfProf.on:
		print("PROF bake_at_setup_ms=%.1f" % ((Time.get_ticks_usec() - pt) / 1000.0))
	var m: ShaderMaterial = _bg.material
	m.set_shader_parameter("world_map", g.world.map_tex)
	m.set_shader_parameter("map_origin", g.world.map_origin)
	m.set_shader_parameter("map_m", DfWorld.MAP_M)
	m.set_shader_parameter("map_px", float(DfWorld.MAP_PX))
	clouds.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for k in 46 * 4:                  # slice 16t: the same density over the 4x map
		var cxz := DfWorld.ARENA_MIN - Vector2(300, 300) + Vector2(rng.randf(), rng.randf()) * (DfWorld.ARENA_MAX - DfWorld.ARENA_MIN + Vector2(600, 600))
		clouds.append({"pos": DfWorld.to_world(Vector3(cxz.x, rng.randf_range(150.0, 330.0), cxz.y)), "img": k % 3, "size": rng.randf_range(2.6, 4.2)})

func clear() -> void:
	game = null

# ------------------------------------------------------------------ camera
func set_camera(pos: Vector3, target: Vector3, roll: float, fov_deg := FOV) -> void:
	cam_pos = pos
	var f := (target - pos).normalized()
	if absf(f.y) > 0.98:
		f = (f + Vector3(0, 0, -0.05)).normalized()
	var r := f.cross(Vector3.UP).normalized()
	var u := r.cross(f)
	r = r.rotated(f, roll)
	u = u.rotated(f, roll)
	cam_fwd = f
	cam_right = r
	cam_up = u
	focal = (view_size.y * 0.5) / tan(deg_to_rad(fov_deg) * 0.5)
	_screen_roll = atan2(Vector3.UP.dot(cam_right), Vector3.UP.dot(cam_up))

## Camera from a position, a look-at point and an "up" hint (any attitude: loops, inverted).
func set_camera_frame(pos: Vector3, target: Vector3, up_hint: Vector3, fov_deg := FOV) -> void:
	cam_pos = pos
	var f := (target - pos).normalized()
	var r := f.cross(up_hint)
	if r.length() < 0.01:
		r = f.cross(cam_up if absf(f.dot(cam_up)) < 0.99 else Vector3.FORWARD)
	r = r.normalized()
	cam_fwd = f
	cam_right = r
	cam_up = r.cross(f)
	focal = (view_size.y * 0.5) / tan(deg_to_rad(fov_deg) * 0.5)
	_screen_roll = atan2(Vector3.UP.dot(cam_right), Vector3.UP.dot(cam_up))

## (screen x, screen y, depth). depth <= 0 = behind the camera.
func project(p: Vector3) -> Vector3:
	var d := p - cam_pos
	var z := d.dot(cam_fwd)
	if z < NEAR:
		return Vector3(0, 0, -1)
	return Vector3(anchor.x + d.dot(cam_right) * focal / z, anchor.y - d.dot(cam_up) * focal / z, z)

## For the HUD: screen point, or a far point in the right direction when behind.
func world_to_screen(p: Vector3) -> Vector2:
	var pr := project(p)
	if pr.z > 0.0:
		return Vector2(pr.x, pr.y)
	var d := p - cam_pos
	return anchor + Vector2(d.dot(cam_right), -d.dot(cam_up)).normalized() * 9999.0

func on_screen(s: Vector2, margin := 0.0) -> bool:
	return Rect2(Vector2.ZERO, view_size).grow(margin).has_point(s)

# ------------------------------------------------------------------ frame
func _process(_d: float) -> void:
	if game == null or game.world == null:
		return
	if not game.render_due:                        # the game clock: redraw only when a tick ran
		return
	_d = game.frame_dt
	_t += _d
	var pt := DfProf.t0()
	_step_sparks(_d)
	_step_trails(_d)
	DfProf.add("trails", pt)
	pt = DfProf.t0()
	_step_koi(_d)
	DfProf.add("koi move", pt)
	view_size = get_viewport_rect().size
	anchor = view_size * 0.5
	_bg.size = view_size
	var w: DfWeather = game.weather
	var sg: DfSegment = game.seg if game.rail_on else null      # in a segment: its own sky + floor
	var fogc: Color = sg.theme.fog if sg != null else w.cur.fog
	if sg != null and sg.finale:                   # T: "beacons of light slowly fill the room": the air warms to gold
		fogc = fogc.lerp(Color(1.0, 0.78, 0.42, 0.72), (1.0 - sg.shell_left(game.rail_s)) * 0.75)
	fog_end = lerpf(2600.0, 700.0, fogc.a * fogc.a)
	light_end = maxf(3200.0, fog_end * 3.0)
	fog_k = clampf(fogc.a, 0.0, 1.0)
	var m: ShaderMaterial = _bg.material
	m.set_shader_parameter("cam_pos", cam_pos)
	m.set_shader_parameter("cam_right", cam_right)
	m.set_shader_parameter("cam_up", cam_up)
	m.set_shader_parameter("cam_fwd", cam_fwd)
	m.set_shader_parameter("focal", focal)
	m.set_shader_parameter("view_size", view_size)
	m.set_shader_parameter("sea_deep", w.cur.deep)
	m.set_shader_parameter("sea", w.cur.sea)
	m.set_shader_parameter("sea_light", w.cur.light)
	m.set_shader_parameter("sky_top", sg.theme.sky_top if sg != null else w.cur.sky_top)
	m.set_shader_parameter("sky_mid", sg.theme.sky_mid if sg != null else w.cur.sky_mid)
	m.set_shader_parameter("horizon", sg.theme.horizon if sg != null else w.cur.horizon)
	m.set_shader_parameter("seg_floor", int(sg.theme.get("mode", 1)) if sg != null else 0)
	m.set_shader_parameter("seg_ceil", float(sg.theme.get("ceil", 0.0)) if sg != null else 0.0)
	if sg != null and sg.zone == DfSegment.WARP:                   # the warp tube
		m.set_shader_parameter("cave_hex", Vector3(sg.tunnel_c.x, sg.tunnel_c.y, DfSegment.WARP_R))
	if sg != null and sg.finale:                                   # the cave: tunnel walls + the cylinder room
		m.set_shader_parameter("cave_hex", Vector3(sg.tunnel_c.x, sg.tunnel_c.y, DfSegment.HEX_A))
		m.set_shader_parameter("cave_z", sg.tunnel_z)
		m.set_shader_parameter("cave_room", Vector3(sg.room_c.x, sg.room_c.z, sg.room_wall))
		m.set_shader_parameter("cave_roof", float(sg.theme.get("ceil_room", 700.0)))
	if sg != null:
		m.set_shader_parameter("seg_a", sg.theme.floor[0])
		m.set_shader_parameter("seg_b", sg.theme.floor[1])
		m.set_shader_parameter("seg_c", sg.theme.floor[2])
	m.set_shader_parameter("fog", fogc)
	m.set_shader_parameter("fog_end", fog_end)
	m.set_shader_parameter("ambient", w.cur.get("ambient", Color.WHITE))
	_units.queue_redraw()
	_koi_body.queue_redraw()
	_koi_glow.queue_redraw()

# ------------------------------------------------------------------ contrails
## Two wingtip trails per jet. Faint in normal flight; bright when you pull hard, roll or
## drift (orange / blue once the drift is charged), cyan at top boost.
const TRAIL_LIFE := 0.9          # player
const TRAIL_LIFE_ENEMY := 1.4    # enemies: longer, so you can read where they came from
const TRAIL_TIP := 6.4          # m from the centre line (wingspan ~14 m)
var trails := {}                # plane instance id -> Array of {l, r, t, a, col}
var koi := DfKoi.new()          # giant sky koi (scenery)

func _step_trails(dt: float) -> void:
	var planes: Array = []
	if game.player.visible and game.player.alive and game.state != "crash":
		planes.append(game.player)
	for e in game.enemies:
		if e.alive and e.kind != "millstone" and e.kind != "dragon":
			planes.append(e)
	var live := {}
	for pl in planes:
		var key: int = pl.get_instance_id()
		live[key] = true
		if not trails.has(key):
			trails[key] = []
		var b: Basis = pl.vis_basis()
		var back: Vector3 = pl.position + b.z * 2.0
		var a := 0.55                    # fighters: white vapor
		var col := Color.WHITE
		var life := TRAIL_LIFE_ENEMY
		if pl.kind == "kamikaze":
			# kamikazes: thick smoke that always contrasts with the sky (dark by day,
			# pale ash in the storm, the eruption and at night)
			a = 0.7
			col = Color("3a2f38") if game.weather.cur.sky_mid.get_luminance() > 0.42 else Color("f1e4d2")
		if pl == game.player:
			life = TRAIL_LIFE
			a = 0.24
			if absf(pl.pitch_in) > 0.5 or pl.rolling():
				a = 0.6
			if pl.drift:
				a = 0.75
				var tier: int = pl.drift_tier()
				col = Color.WHITE if tier == 0 else (Color("ffb000") if tier == 1 else Color("5aa0ff"))
			elif pl.boost_stage() == 3:
				a = 0.55
				col = Color("7ff3ff")
		trails[key].append({"l": back - b.x * TRAIL_TIP, "r": back + b.x * TRAIL_TIP, "t": 0.0, "a": a, "col": col, "life": life})
	for key in trails.keys():
		var keep: Array = []
		for p in trails[key]:
			p.t += dt
			if p.t < float(p.get("life", TRAIL_LIFE)):
				keep.append(p)
		if keep.is_empty() and not live.has(key):
			trails.erase(key)
		else:
			trails[key] = keep

## PERF: one sorted item per unbroken RUN of a trail side (one draw_polyline_colors), not one per
## segment (a sky of contrails was ~500 sorted items).
func _queue_trails(list: Array) -> void:
	var pid: int = game.player.get_instance_id()
	for key in trails:
		var pts: Array = trails[key]
		for side in ["l", "r"]:
			var run := PackedVector2Array()
			var cols := PackedColorArray()
			var zsum := 0.0
			var wmax := 1.0
			for i in pts.size():
				var p0: Dictionary = pts[i]
				var a := project(p0[side])
				var ok := a.z > 0.5 and a.z <= fog_end
				if ok:
					var fade := 1.0 - float(p0.t) / float(p0.get("life", TRAIL_LIFE))
					var col: Color = p0.col
					col.a = step_alpha(float(p0.a) * fade * _fade(a.z) * smoothstep(8.0, 28.0, a.z))   # thin out next to the lens (10 % steps)
					run.append(Vector2(a.x, a.y))
					cols.append(col)
					zsum += a.z
					wmax = maxf(wmax, clampf(focal / a.z * (1.6 if p0.col != Color.WHITE and key != pid else 0.9), 1.0, 4.0))
				if (not ok or i == pts.size() - 1) and run.size() >= 2:
					list.append([zsum / run.size(), "trail2", run, cols, wmax])
				if not ok:
					run = PackedVector2Array()
					cols = PackedColorArray()
					zsum = 0.0

# ------------------------------------------------------------------ sky koi
var _koi_threats: Array = []     # queued by signals (lightning, asteroid impact)

func _step_koi(dt: float) -> void:
	var threats: Array = _koi_threats
	_koi_threats = []
	for bl in game.fx.blasts:
		if float(bl.t) >= 0.0 and not bl.has("koi"):
			bl["koi"] = true
			threats.append({"pos": bl.pos, "power": 2.6 if bl.get("kind", "fire") == "laser" else clampf(float(bl.size) / 1.2, 0.6, 2.0)})
	var w: DfWeather = game.weather
	if w.asteroid_active:
		threats.append({"pos": w.asteroid_position(), "power": 1.6})
	koi.step(dt, w.preset, threats, game.world.volcano.pos)

func _on_koi_lightning() -> void:
	# a strike somewhere in the sky near you: the koi close to it flinch and scatter
	var p: Vector3 = game.player.position
	_koi_threats.append({"pos": Vector3(p.x + randf_range(-700, 700), 470.0, p.z + randf_range(-700, 700)), "power": 1.3})

func _on_koi_impact(point: Vector3) -> void:
	_koi_threats.append({"pos": point + Vector3.UP * 300.0, "power": 4.0})
## The koi swim above everything (390-540 m), so they draw on their own two layers behind
## the jets and clouds: far to near, core first (normal blend), then light (additive).
func _draw_koi_layer(glow: bool) -> void:
	var pt := DfProf.t0()
	_draw_koi_layer_body(glow)
	DfProf.add("koi draw", pt)
	DfProf.add("koi glow" if glow else "koi body", pt)

func _draw_koi_layer_body(glow: bool) -> void:
	if game == null or game.world == null:
		return
	var ci: CanvasItem = _koi_glow if glow else _koi_body
	var items := _koi_items()
	for ii in items.size():                            # PERF: full detail for the 2 nearest only
		_draw_holo_koi(ci, items[ii][1], items[ii][2], glow, 2 if ii >= items.size() - 2 else 1)

## The visible koi, far to near, with their projected spines: built ONCE per frame and shared
## by the body + glow passes (each pass used to build it again: 2x the spines + projections).
var _koi_items_f := -1
var _koi_items_list: Array = []
func _koi_items() -> Array:
	var fr_n := Engine.get_process_frames()
	if fr_n == _koi_items_f:
		return _koi_items_list
	_koi_items_f = fr_n
	var items: Array = []
	for f in koi.fish:
		var sp := koi.spine(f, _t)
		var pr: Array = []
		var seen := false
		var ok := true
		for p in sp:
			var a := project(p)
			if a.z <= 0.0:
				ok = false
				break
			pr.append(a)
			seen = seen or on_screen(Vector2(a.x, a.y), 260.0)
		if ok and seen:
			items.append([pr[SEGS_HALF].z, f, pr])
	DfProf.val("n_koi", items.size())
	items.sort_custom(func(x, y): return x[0] > y[0])
	_koi_items_list = items
	return items

const SEGS_HALF := DfKoi.SEGS / 2

## 0 = bright day sky .. 1 = night. Steep: the storm and the night both count as dark.
func koi_dark() -> float:
	var lum := Color(game.weather.cur.sky_mid).get_luminance()
	return 1.0 - clampf((lum - 0.12) / 0.4, 0.0, 1.0)

## Holo koi (T's reference: glowing hologram koi with feathery betta fins).
## Two passes: glow=false draws on the normal-blend layer (the colored-glass body, fin
## membranes and markings; strongest by day), glow=true on the ADDITIVE layer (halo,
## bright edge light, scale lattice, scan bands, glowing fin rays, eyes, whiskers,
## sparkles; strongest at night, when it turns to neon).
func _draw_holo_koi(ci: CanvasItem, f: Dictionary, pr: Array, glow: bool, lod_cap := 2) -> void:
	var n := pr.size()
	var zm: float = pr[n / 2].z
	var fade := 1.0 - smoothstep(fog_end * 0.75, fog_end * 1.2, zm)
	if glow:                          # the hologram is light: its glow layer pierces fog
		fade = maxf(fade, 0.75 * _light_fade(zm))
	if fade <= 0.02:
		return
	var haze: Color = game.weather.cur.horizon
	var dark := koi_dark()
	var hz := clampf(zm / (fog_end * 1.2), 0.0, 1.0) * 0.25 * (1.0 - 0.8 * dark)
	var pal: Dictionary = f.pal
	var edge: Color = Color(pal.edge).lerp(haze, hz)
	var finc: Color = Color(pal.fin).lerp(haze, hz)
	var t := _t
	var ph: float = f.phase
	var wig: float = f.wig
	# PERF (T 2026-12-01): the geometry is computed ONCE per frame and shared by both passes
	var fr_n := Engine.get_process_frames()
	var kc: Dictionary = f.get("_kc", {})
	if int(kc.get("f", -1)) != fr_n:
		kc = _koi_geom(f, pr, haze, hz, lod_cap)
		kc["f"] = fr_n
		f["_kc"] = kc
	var pts: PackedVector2Array = kc.pts
	var rad: Array = kc.rad
	var side: Array = kc.side
	var left: PackedVector2Array = kc.left
	var right: PackedVector2Array = kc.right
	var lod: int = kc.lod
	var hf: Vector2 = kc.hf
	var back: Vector2 = kc.back
	var cols: Array = kc.cols
	var glitch := fmod(t * 0.7 + ph, 4.0) < 0.08
	var tl: float = rad[3] * 2.6
	# PERF: by day the light pass is "only a gleam" (30 %): draw just its rim lines + eyes
	var day_glow := glow and dark < 0.35
	if not day_glow:
		for fn in kc.fins:
			_fin_fan_rays(ci, fn[0], finc, edge, fn[1] * fade, dark, glow)
	if lod == 2 and not day_glow:   # dorsal crest: short swept strands along the back
		for i in range(3, 11):
			var dir: Vector2 = (side[i] * 0.7 + back * 0.7).normalized()
			if glow:
				_strand(ci, pts[i] + side[i] * rad[i] * 0.8, dir, rad[i] * (0.8 + 0.4 * sin(i * 0.9 + ph)), 0.25, wig * 1.2 - i * 0.4, Color(finc, 0.4 * fade * (0.6 + dark)), 4)
	# --- body
	if not glow:
		# colored glass: one smooth hue, solid by day, thin at night (the light takes over)
		for i in n - 1:
			var c0: Color = cols[i]
			var c1: Color = cols[i + 1]
			var a := lerpf(0.8, 0.14, dark) * (0.85 + 0.15 * sin(t * 2.2 - i * 0.7 + ph)) * fade
			c0.a = a
			c1.a = a
			var o: Vector2 = side[i] * 2.0 if glitch and i > 5 and i < 10 else Vector2.ZERO
			_qb_quad(left[i] + o, left[i + 1] + o, right[i + 1] + o, right[i] + o, c0, c1, c1, c0)
		_qb_flush(ci)
		var hc: Color = cols[0]
		hc.a = lerpf(0.8, 0.14, dark) * fade
		ci.draw_circle(pts[0] + hf * rad[0] * 0.25, rad[0] * 0.98, hc)
		# markings: soft patches on the back (edge color)
		if lod >= 1:
			for i in range(1, n - 4):
				for u in [-0.1]:
					var pw := DfKoi.patch(f, i, u)
					if pw > 0.0:
						ci.draw_circle(pts[i] + side[i] * rad[i] * u, rad[i] * 0.42 * pw, Color(edge, 0.35 * pw * fade * (1.0 - 0.6 * dark)))
		# a darker outline by day keeps the silhouette readable on a bright sky
		var ol := Color(Color(pal.body).darkened(0.45), (1.0 - dark) * 0.7 * fade)
		ci.draw_polyline(left, ol, 1.0)
		ci.draw_polyline(right, ol, 1.0)
		ci.draw_arc(pts[0] + hf * rad[0] * 0.25, rad[0] * 0.98, hf.angle() - PI * 0.5, hf.angle() + PI * 0.5, 10, ol, 1.0)
		if rad[0] > 3.0:   # pupils
			for sgn in [-1.0, 1.0]:
				ci.draw_circle(pts[0] + hf * rad[0] * 0.45 + side[0] * sgn * rad[0] * 0.52, maxf(1.0, rad[0] * 0.14), Color(0.02, 0.02, 0.06, 0.85 * fade))
		return
	# ===================== additive light =====================
	var gl := fade * lerpf(0.3, 1.9, dark)           # neon at night, only a gleam by day (additive washes colors out on a bright sky)
	# halo: soft glow that fades from the body edge out to nothing (a cheap bloom);
	# wider and stronger at night. Flat-alpha halos looked like a muddy box on a black sky.
	var hw := lerpf(1.6, 2.6, dark)
	for i in (0 if day_glow else n - 1):
		var c: Color = cols[i]
		c.a = lerpf(0.10, 0.28, dark) * gl
		var c0 := Color(c, 0.0)
		for sgn in [1.0, -1.0]:
			var e0: Vector2 = pts[i] + side[i] * rad[i] * sgn
			var e1: Vector2 = pts[i + 1] + side[i + 1] * rad[i + 1] * sgn
			var h0: Vector2 = pts[i] + side[i] * rad[i] * hw * sgn
			var h1: Vector2 = pts[i + 1] + side[i + 1] * rad[i + 1] * hw * sgn
			_qb_quad(e0, e1, h1, h0, c, c, c0, c0)
	# head glow
	var hgc := Color(DfKoi.color(f, 0, t), lerpf(0.10, 0.28, dark) * gl)
	var hpts := PackedVector2Array()
	var hcols := PackedColorArray()
	for k in 9:
		var ang := hf.angle() - PI * 0.5 + PI * k / 8.0
		hpts.append(pts[0] + hf * rad[0] * 0.25 + Vector2(cos(ang), sin(ang)) * rad[0])
	for k in (0 if day_glow else 8):
		var a0: Vector2 = hpts[k]
		var a1: Vector2 = hpts[k + 1]
		var c2: Vector2 = pts[0] + hf * rad[0] * 0.25
		_qb_quad(a0, a1, c2 + (a1 - c2) * hw, c2 + (a0 - c2) * hw, hgc, hgc, Color(hgc, 0.0), Color(hgc, 0.0))
	# body light: dim in the middle, BRIGHT at the edges (a hologram's fresnel rim)
	for i in (0 if day_glow else n - 1):
		var c: Color = cols[i]
		var mid := Color(c, lerpf(0.06, 0.55, dark) * gl)      # saturated body light (the neon core)
		var rimc := Color(edge.lerp(c, 0.35 * (1.0 - dark)), 0.8 * gl)
		var band := fmod((pts[i].y + pts[i + 1].y) * 0.5 + t * 22.0 + ph * 10.0, 9.0) < 2.0
		if band:
			mid.a += 0.18 * gl
		var o: Vector2 = side[i] * 2.0 if glitch and i > 5 and i < 10 else Vector2.ZERO
		for sgn in [1.0, -1.0]:
			var e0: Vector2 = pts[i] + side[i] * rad[i] * sgn + o
			var e1: Vector2 = pts[i + 1] + side[i + 1] * rad[i + 1] * sgn + o
			_qb_quad(e0, e1, pts[i + 1] + o, pts[i] + o, rimc, rimc, mid, mid)
	_qb_flush(ci)                                      # halo + head glow + body light: one call
	# scale lattice: little chevrons pointing at the head, twinkling in a wave
	if lod >= 1 and not day_glow:
		for i in range(2, n - 4):
			for u in ([-0.5, 0.0, 0.5] if lod == 2 else [0.0]):
				var tw := 0.5 + 0.5 * sin(t * 2.6 - i * 0.8 + u * 4.0 + ph)
				if tw < 0.35:
					continue
				var cpt: Vector2 = pts[i] + side[i] * rad[i] * (u + (0.25 if i % 2 else 0.0)) * 0.9
				var s2: float = maxf(1.0, rad[i] * 0.18)
				var sc := Color(edge, 0.45 * tw * gl)
				ci.draw_line(cpt + side[i] * s2 - hf * s2 * 0.6, cpt + hf * s2 * 0.4, sc, 1.0)
				ci.draw_line(cpt - side[i] * s2 - hf * s2 * 0.6, cpt + hf * s2 * 0.4, sc, 1.0)
	# rim lines + spine glow
	var rim := Color(edge, 0.9 * gl)
	ci.draw_polyline(left, rim, 1.0)
	ci.draw_polyline(right, rim, 1.0)
	ci.draw_polyline(pts.slice(1, n - 3), Color(edge, 0.2 * gl), 1.0)
	# head: snout rim, gill arc, glowing eye rings, whiskers
	var hc2: Vector2 = pts[0] + hf * rad[0] * 0.25
	ci.draw_arc(hc2, rad[0] * 0.98, hf.angle() - PI * 0.5, hf.angle() + PI * 0.5, 12, rim, 1.0)
	if rad[0] > 3.0:
		ci.draw_arc(pts[1] + hf * rad[1] * 0.1, rad[1] * 0.85, hf.angle() - 1.2, hf.angle() + 1.2, 8, Color(edge, 0.45 * gl), 1.0)   # gill line
		for sgn in [-1.0, 1.0]:
			var ec: Vector2 = pts[0] + hf * rad[0] * 0.45 + side[0] * sgn * rad[0] * 0.52
			ci.draw_arc(ec, maxf(1.5, rad[0] * 0.25), 0.0, TAU, 10, Color(edge, 1.0 * gl), 1.0)
			ci.draw_circle(ec, maxf(1.0, rad[0] * 0.08), Color(1, 1, 1, 0.8 * gl))
		for sgn in [-1.0, 1.0]:     # barbels: a long and a short whisker each side
			var wroot: Vector2 = pts[0] + hf * rad[0] * 1.1 + side[0] * sgn * rad[0] * 0.3
			_strand(ci, wroot, (side[0] * sgn * 0.45 - hf * 0.3 + hf * 0.15).normalized(), rad[0] * 1.9, 0.3, t * 2.0 + sgn, Color(edge, 0.8 * gl), 5)
			_strand(ci, wroot, (side[0] * sgn * 0.8 + hf * 0.2).normalized(), rad[0] * 0.9, 0.2, t * 2.3 - sgn, Color(edge, 0.6 * gl), 3)
	# sparkles shed from the fins, drifting back and fading
	if lod == 2 and not day_glow:
		for k in 14:
			var life := fmod(t * 0.7 + k * 0.137 + ph, 1.0)
			var src: Vector2 = pts[n - 2] if k % 2 else pts[4] + side[4] * (1.0 if k % 4 == 0 else -1.0) * rad[4] * 1.4
			var sp3: Vector2 = src + back.rotated(sin(k * 3.1) * 0.9) * tl * (0.4 + life * 1.6) + side[n - 1] * sin(k * 7.7 + t) * 4.0
			ci.draw_rect(Rect2(sp3.round(), Vector2.ONE * (2.0 if k % 3 == 0 else 1.0)), Color(edge, (1.0 - life) * 0.9 * gl))
	if glitch:
		for i in range(6, 10):
			ci.draw_line(left[i] + side[i] * 2.0, right[i] + side[i] * 2.0, Color(1, 1, 1, 0.35 * gl), 1.0)

## One fin: rays fan out from root along dirs; each ray is a wavy line (the wave lags down
## the ray so the fin flows). Normal layer: translucent membrane between the rays.
## Additive layer: a faint membrane glow + bright rays fading to the tips + a lit edge.
## PERF: one fish's screen geometry for this frame (spine, widths, sides, colours, fin rays).
func _koi_geom(f: Dictionary, pr: Array, haze: Color, hz: float, lod_cap := 2) -> Dictionary:
	var n := pr.size()
	var t := _t
	var ph: float = f.phase
	var wig: float = f.wig
	var pts := PackedVector2Array()
	var rad: Array = []
	var cols: Array = []
	for i in n:
		pts.append(Vector2(pr[i].x, pr[i].y))
		rad.append(maxf(1.0, DfKoi.width(f, i) * focal / pr[i].z))
		cols.append(DfKoi.color(f, i, t).lerp(haze, hz))
	var side: Array = []
	for i in n:
		var tg: Vector2 = pts[maxi(i - 1, 0)] - pts[mini(i + 1, n - 1)]
		tg = tg.normalized() if tg.length() > 0.001 else Vector2.RIGHT
		side.append(Vector2(-tg.y, tg.x))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n:
		left.append(pts[i] + side[i] * rad[i])
		right.append(pts[i] - side[i] * rad[i])
	var len_px: float = pts[0].distance_to(pts[n - 1])
	var lod := mini(lod_cap, 2 if len_px > 70.0 else (1 if len_px > 22.0 else 0))
	var hf: Vector2 = (pts[0] - pts[1]).normalized()
	var back: Vector2 = (pts[n - 1] - pts[n - 3]).normalized()
	var fins: Array = []    # [rays, membrane_alpha]
	var tl: float = rad[3] * 2.6
	var ntail := 9 if lod == 2 else (5 if lod == 1 else 4)
	var tdirs: Array = []
	var tlens: Array = []
	for k in ntail:
		var u := float(k) / (ntail - 1)
		var a := lerpf(-1.05, 1.05, u)
		tdirs.append(back.rotated(a * 0.85 + sin(wig - 2.5) * 0.15))
		var fork := 1.0 - 0.35 * exp(-pow(a / 0.25, 2.0))         # a soft fork in the middle
		tlens.append(tl * (1.0 + 0.25 * absf(a)) * fork * (0.9 + 0.1 * sin(k * 2.3)))
	fins.append([_fin_rays(pts[n - 2], tdirs, tlens, 0.22, wig * 1.1 + ph), 1.0])
	if lod >= 1:
		for sgn in [-1.0, 1.0]:
			var pd: Array = []
			var pl: Array = []
			var np := 4 if lod == 2 else 3
			for k in np:
				var a := lerpf(-0.45, 0.45, float(k) / (np - 1))
				pd.append((side[4] * sgn * 0.7 - hf * 0.7).normalized().rotated(a * sgn))
				pl.append(rad[4] * (1.9 + 0.35 * k / np))
			fins.append([_fin_rays(pts[4] + side[4] * sgn * rad[4] * 0.75, pd, pl, 0.3, wig * 0.9 + sgn), 0.8])
			if lod == 2:
				var vd: Array = []
				var vl: Array = []
				for k in 3:
					vd.append((side[10] * sgn * 0.55 + back * 0.85).normalized().rotated(0.18 * k * sgn))
					vl.append(rad[10] * (1.6 + 0.2 * k))
				fins.append([_fin_rays(pts[10] + side[10] * sgn * rad[10] * 0.7, vd, vl, 0.3, wig - sgn), 0.6])
	return {"pts": pts, "rad": rad, "side": side, "left": left, "right": right, "lod": lod, "hf": hf, "back": back, "cols": cols, "fins": fins}

const FIN_SEGS := 4
func _fin_rays(root: Vector2, dirs: Array, lens: Array, wave: float, phase: float) -> Array:
	var rays: Array = []
	for k in dirs.size():
		var d: Vector2 = dirs[k]
		var perp := Vector2(-d.y, d.x)
		var ln: float = lens[k]
		var pts := PackedVector2Array()
		for s in FIN_SEGS + 1:
			var u := float(s) / FIN_SEGS
			pts.append(root + d * ln * u + perp * sin(phase - u * 3.0 + k * 0.25) * wave * u * u * ln)
		rays.append(pts)
	return rays

func _fin_fan(ci: CanvasItem, root: Vector2, dirs: Array, lens: Array, wave: float, phase: float, finc: Color, edge: Color, a: float, dark: float, glow: bool) -> void:
	_fin_fan_rays(ci, _fin_rays(root, dirs, lens, wave, phase), finc, edge, a, dark, glow)

func _fin_fan_rays(ci: CanvasItem, rays: Array, finc: Color, edge: Color, a: float, dark: float, glow: bool) -> void:
	var nr := rays.size()
	var segs := FIN_SEGS
	for k in nr - 1:
		var r0: PackedVector2Array = rays[k]
		var r1: PackedVector2Array = rays[k + 1]
		for s in segs:
			var u0 := float(s) / segs
			var u1 := float(s + 1) / segs
			var m0: float
			var m1: float
			if glow:
				m0 = 0.10 * (1.0 - u0 * 0.6)
				m1 = 0.10 * (1.0 - u1 * 0.6)
			else:
				m0 = lerpf(0.34, 0.1, dark) * (1.0 - u0 * 0.7)
				m1 = lerpf(0.34, 0.1, dark) * (1.0 - u1 * 0.7)
			var c0 := Color(finc, m0 * a * (1.0 + dark if glow else 1.0))
			var c1 := Color(finc, m1 * a * (1.0 + dark if glow else 1.0))
			_qb_quad(r0[s], r0[s + 1], r1[s + 1], r1[s], c0, c1, c1, c0)
	_qb_flush(ci)
	if not glow:
		return
	var ga := a * lerpf(0.5, 1.3, dark)
	for k in nr:
		var cs := PackedColorArray()
		var r: PackedVector2Array = rays[k]
		var edge_ray: bool = k == 0 or k == nr - 1
		for s in segs + 1:
			var u := float(s) / segs
			cs.append(Color(edge if edge_ray else finc, (0.75 if edge_ray else 0.5) * ga * (1.0 - u * 0.8)))
		ci.draw_polyline_colors(r, cs, 1.0)
	var tips := PackedVector2Array()     # the fin's outer edge
	for k in nr:
		tips.append(rays[k][segs])
	ci.draw_polyline(tips, Color(edge, 0.28 * ga), 1.0)

## One glowing fin strand: a wavy line that thins and fades toward its tip.
func _strand(ci: CanvasItem, root: Vector2, dir: Vector2, length: float, wave: float, phase: float, col: Color, segs: int) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var p := PackedVector2Array()
	var cs := PackedColorArray()
	for k in segs + 1:
		var u := float(k) / segs
		p.append(root + dir * length * u + perp * sin(phase - u * 3.2) * wave * u * u * length)
		var c := col
		c.a = col.a * (1.0 - u * 0.85)
		cs.append(c)
	ci.draw_polyline_colors(p, cs, 1.0)

# ------------------------------------------------------------------ QUAD GUNSHIP boss
const ROTOR_HUBS := [Vector3(-15, 16, 14) * DfPlane.BOSS_PX, Vector3(15, 16, 14) * DfPlane.BOSS_PX,
	Vector3(-15, 16, -14) * DfPlane.BOSS_PX, Vector3(15, 16, -14) * DfPlane.BOSS_PX]   # art px -> m, up from the bottom slice
const ROTOR_R := 6.8 * DfPlane.BOSS_PX
const BOSS_BEAM_W := 10.0          # m: the beam's half width at the body (yours is ~1.4)

## Rotors (blur discs + 2 blades each, spinning), the cannon glow (grows with the charge), the
## lock-on line + target ring, and the beam (split into depth-sorted pieces).
func _queue_boss(list: Array, b: DfPlane) -> void:
	var pr := project(b.position)
	if pr.z <= 1.0 or pr.z > light_end:
		return
	for i in ROTOR_HUBS.size():
		var hub: Vector3 = b.position + b.basis * (ROTOR_HUBS[i] as Vector3)
		var hz := project(hub)
		if hz.z > 1.0 and hz.z < fog_end:
			list.append([hz.z - 3.0, "rotor", b, i])
		# nav beacon on the outer rim of each duct: left red, right cyan, blinking in turn
		var hubv: Vector3 = ROTOR_HUBS[i]
		var rim: Vector3 = b.position + b.basis * (hubv + Vector3(signf(hubv.x) * (ROTOR_R + 1.5), -1.0, 0.0))
		var rz := project(rim)
		var alive_r: bool = float(game.boss_st.get("rotors", [1, 1, 1, 1])[i]) > 0.0
		if rz.z > 1.0 and alive_r:
			list.append([rz.z - 5.0, "navlight", rz, i])
	var bs: Dictionary = game.boss_st
	if bs.is_empty():
		return
	var m: Vector3 = game.boss_muzzle()
	var mz := project(m)
	var ch: float = bs.charge
	if mz.z > 1.0 and (ch > 0.2 or bs.phase == "fire"):
		list.append([mz.z - 4.0, "bossglow", mz, ch, bs.phase])
	if bs.phase == "lock":
		list.append([1.0, "bosslock", m, bs.aim])
	var parts: Array = bs.get("parts", [])
	if bs.phase == "fire" or (bs.phase == "cool" and not parts.is_empty()):
		# the bent beam: one depth-sorted piece per pair of points, clipped at the near plane
		# (so a beam passing right by the camera fills the screen instead of vanishing)
		var pts: PackedVector3Array = game.boss_beam_pts()
		var grow := clampf(float(bs.t) / 0.12, 0.0, 1.0) if bs.phase == "fire" else 1.0
		for k in pts.size() - 1:
			var a3 := pts[k]
			var b3 := pts[k + 1]
			var pa := project(a3)
			var pb := project(b3)
			if pa.z <= 2.0 and pb.z <= 2.0:
				continue
			if pa.z <= 2.0:
				pa = project(a3.lerp(b3, (2.5 - pa.z) / (pb.z - pa.z)))
			elif pb.z <= 2.0:
				pb = project(b3.lerp(a3, (2.5 - pb.z) / (pa.z - pb.z)))
			if pa.z > 1.0 and pb.z > 1.0:
				list.append([(pa.z + pb.z) * 0.5, "bossbeam", pa, pb, grow])
		# the beam's head while its light is still flying out (not yet on the ground)
		if not parts.is_empty():
			var p0: Dictionary = parts[parts.size() - 1]
			var flown: float = (float(bs.beam_t) - float(p0.t0)) * float(game.BOSS_BEAM_SPEED)
			if flown < float(p0.len) - 0.01 and pts.size() > 0:
				var hz := project(pts[pts.size() - 1])
				if hz.z > 1.0:
					list.append([hz.z - 2.0, "bossglow", hz, 0.7, "fire"])

func _draw_rotor(ci: CanvasItem, b: DfPlane, i: int) -> void:
	var hub: Vector3 = b.position + b.basis * (ROTOR_HUBS[i] as Vector3)
	var ax: Vector3 = b.basis.x
	var az: Vector3 = b.basis.z
	var disc := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 16.0
		var p := project(hub + (ax * cos(a) + az * sin(a)) * ROTOR_R)
		if p.z <= 1.0:
			return
		disc.append(Vector2(p.x, p.y))
	var fade := _fade(project(hub).z)
	var rotors: Array = game.boss_st.get("rotors", [1, 1, 1, 1])
	if float(rotors[i]) <= 0.0:               # shot off: a dark, still, broken disc
		ci.draw_colored_polygon(disc, Color(0.08, 0.06, 0.08, 0.55 * fade))
		var a0 := 0.7 + i
		var p0 := project(hub + (ax * cos(a0) + az * sin(a0)) * ROTOR_R * 0.7)
		var p1 := project(hub - (ax * cos(a0) + az * sin(a0)) * ROTOR_R * 0.3)
		ci.draw_line(Vector2(p0.x, p0.y), Vector2(p1.x, p1.y), Color(0.3, 0.3, 0.35, fade), 1.0)
		return
	ci.draw_colored_polygon(disc, Color(0.75, 0.8, 0.9, 0.18 * fade))
	var spin := _t * (38.0 if i % 2 == 0 else -38.0) + i
	for k in 2:
		var a := spin + PI * 0.5 * k
		var p0 := project(hub + (ax * cos(a) + az * sin(a)) * ROTOR_R)
		var p1 := project(hub - (ax * cos(a) + az * sin(a)) * ROTOR_R)
		ci.draw_line(Vector2(p0.x, p0.y), Vector2(p1.x, p1.y), Color(0.9, 0.93, 1.0, 0.75 * fade), 1.0)
		var a2 := a - 0.25                               # motion smear
		var q0 := project(hub + (ax * cos(a2) + az * sin(a2)) * ROTOR_R)
		var q1 := project(hub - (ax * cos(a2) + az * sin(a2)) * ROTOR_R)
		ci.draw_line(Vector2(q0.x, q0.y), Vector2(q1.x, q1.y), Color(0.9, 0.93, 1.0, 0.25 * fade), 1.0)

func _draw_navlight(ci: CanvasItem, p: Vector3, i: int) -> void:
	var side_red := i % 2 == 0                         # hubs 0/2 are on the left (-x)
	var col := Color(1.0, 0.15, 0.2) if side_red else Color(0.3, 0.9, 1.0)
	var on := fmod(_t * 1.6 + (0.5 if i >= 2 else 0.0), 1.0) < 0.35     # front pair, then back pair
	var c2 := Vector2(p.x, p.y)
	var lf := _light_fade(p.z)
	var r := maxf(1.0, focal / p.z * 1.6)
	_halo(ci, c2, r * 3.0, Color(col, (1.0 if on else 0.25) * lf))
	if on:
		ci.draw_circle(c2, r * 1.8, Color(col, 0.35 * lf))
		ci.draw_rect(Rect2(c2.round() - Vector2.ONE, Vector2(2, 2)), Color(1, 1, 1, lf))
	else:
		ci.draw_rect(Rect2(c2.round() - Vector2(0.5, 0.5), Vector2(1, 1)), Color(col, 0.6 * lf))

func _draw_boss_glow(ci: CanvasItem, mz: Vector3, ch: float, phase: String) -> void:
	var c2 := Vector2(mz.x, mz.y)
	var r := focal / mz.z * lerpf(0.8, 3.6, ch) * (1.0 + 0.15 * sin(_t * (30.0 if phase == "lock" else 12.0)))
	if phase == "fire":
		r = focal / mz.z * 4.5 * (1.0 + 0.1 * sin(_t * 40.0))
	_halo(ci, c2, r * 2.0, Color(0.3, 0.7, 1.0, 1.0))
	ci.draw_circle(c2, r * 1.6, Color(0.2, 0.55, 1.0, 0.22))
	ci.draw_circle(c2, r, Color(0.45, 0.85, 1.0, 0.7))
	ci.draw_circle(c2, r * 0.45, Color(0.95, 1.0, 1.0, 0.95))

func _draw_boss_lock(ci: CanvasItem, m: Vector3, aim: Vector3) -> void:
	var a := project(m)
	var b := project(aim)
	if a.z <= 1.0 or b.z <= 1.0:
		return
	var on := fmod(_t * 8.0, 1.0) < 0.6
	ci.draw_line(Vector2(a.x, a.y), Vector2(b.x, b.y), Color(0.5, 0.9, 1.0, 0.85 if on else 0.35), 1.0)
	var rr := clampf(focal / b.z * 16.0, 4.0, 40.0)
	ci.draw_arc(Vector2(b.x, b.y), rr, 0.0, TAU, 20, Color(0.5, 0.9, 1.0, 0.9 if on else 0.4), 1.0)
	ci.draw_arc(Vector2(b.x, b.y), rr * 0.5, _t * 4.0, _t * 4.0 + PI, 10, Color(1, 1, 1, 0.8), 1.0)

## One piece of the beam: a quad whose width follows perspective at each end. Outer glow,
## cyan body, white core, plus a flicker. Bigger than the player's laser (9 m vs ~1.4 m).
# ------------------------------------------------------------------ BEAMS (rework, T 2026-11-30)
## T: "lasers ... are flat planes that rotate and aren't visible a lot of the time. We need to
## rework beams" / "Visually". Every big beam now goes through these two helpers:
##  * _queue_beam cuts the beam into depth-sorted pieces and CLIPS each piece at the near plane
##    (a piece with one end behind the camera used to be dropped: holes, a beam that vanished
##    just as it swept past you).
##  * the on-screen width comes from the beam's real CROSS-SECTION (half width hw along `side`,
##    half height hh across it), seen from the camera: hw*|side.n| + hh*|up.n|, n = the direction
##    across the beam on screen. A 70 x 56 m slab reads as a slab from every angle; it never
##    thins to an edge-on line. A round beam: hw == hh.
##  * a MIN_BEAM_PX floor so a far beam never drops below a readable line.
const SWEEP_LEN := 520.0              # m: the LOCK-ON SWEEP beam drawn off the nose (docs/lock-on.md)
const MIN_BEAM_PX := 1.5             # render px (x3 on screen) of half width, minimum
const NEAR_Z := 2.5
const PUFF_CAP := 16.0               # render px: the largest smoke / ember puff (x3 on screen)
const BEAM_NEAR_FADE := 140.0        # m: beam pieces closer than this fade (to 35 %) so the screen is not one colour

## Queue a straight beam a3 -> b3 as n pieces: items [z, kind, pa, pb, half_extent_a_m, half_extent_b_m, extra].
func _queue_beam(list: Array, kind: String, a3: Vector3, b3: Vector3, pieces: int, hw: float, hh: float, side: Vector3, extra: Variant) -> void:
	var d := (b3 - a3)
	if d.length() < 0.01:
		return
	var axis := d.normalized()
	var sd := (side - axis * side.dot(axis))
	sd = sd.normalized() if sd.length() > 0.001 else axis.cross(Vector3.UP).normalized()
	var up := sd.cross(axis).normalized()
	for k in pieces:
		var p0 := a3 + d * (float(k) / pieces)
		var p1 := a3 + d * (float(k + 1) / pieces)
		var pa := project(p0)
		var pb := project(p1)
		if pa.z <= NEAR_Z and pb.z <= NEAR_Z:
			continue
		if pa.z <= NEAR_Z:
			p0 = p0.lerp(p1, (NEAR_Z + 0.1 - pa.z) / (pb.z - pa.z))
			pa = project(p0)
		elif pb.z <= NEAR_Z:
			p1 = p1.lerp(p0, (NEAR_Z + 0.1 - pb.z) / (pa.z - pb.z))
			pb = project(p1)
		if pa.z <= 1.0 or pb.z <= 1.0 or (pa.z > light_end * 1.2 and pb.z > light_end * 1.2):
			continue
		list.append([(pa.z + pb.z) * 0.5, kind, pa, pb, _beam_extent(p0, axis, sd, up, hw, hh), _beam_extent(p1, axis, sd, up, hw, hh), extra])

## Half the beam's width (m) as the camera sees it at point p: the cross-section's support width
## across the screen direction of the beam.
func _beam_extent(p: Vector3, axis: Vector3, sd: Vector3, up: Vector3, hw: float, hh: float) -> float:
	var v := (p - cam_pos)
	var n := axis.cross(v)
	if n.length() < 0.001:
		return maxf(hw, hh)            # looking straight down the beam: its widest
	n = n.normalized()
	return hw * absf(sd.dot(n)) + hh * absf(up.dot(n))

## One piece as stepped colour bands. layers: [[width k, Color], ...] outside -> core.
func _draw_beam_piece(ci: CanvasItem, pa: Vector3, pb: Vector3, ea: float, eb: float, layers: Array, alpha: float, joints := true) -> void:
	var a := Vector2(pa.x, pa.y)
	var b := Vector2(pb.x, pb.y)
	var dd := b - a
	if dd.length() < 0.25:
		return
	var n := dd.orthogonal().normalized()
	var wa := maxf(MIN_BEAM_PX, focal / pa.z * ea)
	var wb := maxf(MIN_BEAM_PX, focal / pb.z * eb)
	alpha *= clampf(minf(pa.z, pb.z) / BEAM_NEAR_FADE, 0.35, 1.0)   # right beside you: see through it
	for L in layers:
		var k: float = L[0]
		var c: Color = L[1]
		c.a *= alpha
		ci.draw_primitive(PackedVector2Array([a + n * wa * k, b + n * wb * k, b - n * wb * k, a - n * wa * k]), PackedColorArray([c, c, c, c]), PackedVector2Array())
		if joints and c.a >= 0.9:                    # round joint: no notch where pieces meet
			ci.draw_circle(b, wb * k, c)

func _draw_boss_beam(ci: CanvasItem, pa: Vector3, pb: Vector3, grow: float) -> void:
	var a := Vector2(pa.x, pa.y)
	var b := Vector2(pb.x, pb.y)
	var d := b - a
	if d.length() < 0.5:
		return
	var n := Vector2(-d.y, d.x).normalized()
	var wa := maxf(MIN_BEAM_PX, focal / pa.z * BOSS_BEAM_W)        # a floor: a far beam stays readable
	var wb := maxf(MIN_BEAM_PX, focal / pb.z * BOSS_BEAM_W)
	var fl := (0.85 + 0.15 * sin(_t * 47.0)) * grow
	if fog_k > 0.05:                                     # fog scatters the beam into a wide blue haze
		var hk := 2.2 + 2.6 * fog_k
		var hc := Color(0.1, 0.4, 1.0, 0.14 * fog_k * grow)
		ci.draw_primitive(PackedVector2Array([a + n * wa * hk, b + n * wb * hk, b - n * wb * hk, a - n * wa * hk]), PackedColorArray([hc, hc, hc, hc]), PackedVector2Array())
	var layers := [[2.2, Color(0.05, 0.25, 1.0, 0.35)], [1.3, Color(0.1, 0.5, 1.0, 0.8)], [0.75, Color(0.35, 0.8, 1.0, 0.95)], [0.28, Color(0.9, 1.0, 1.0, 1)]]
	for L in layers:
		var k: float = L[0] * fl
		var c: Color = L[1]
		c.a *= grow
		ci.draw_primitive(PackedVector2Array([a + n * wa * k, b + n * wb * k, b - n * wb * k, a - n * wa * k]), PackedColorArray([c, c, c, c]), PackedVector2Array())
		if c.a >= 0.9:                                   # round joint: smooth bends in the solid core
			ci.draw_circle(b, wb * k, c)

## Queen beam piece: red-pink layers, a white-pink core; charging = a thin flickering aim line.
func _draw_queen_beam(ci: CanvasItem, pa: Vector3, pb: Vector3, charging: bool, ea := 35.0, eb := 35.0) -> void:
	var lf := _light_fade(pa.z)
	if charging:                       # the aim: a thin flickering line, 2 px so it reads on a phone
		if int(_t * 20.0) % 2 == 0:
			ci.draw_line(Vector2(pa.x, pa.y), Vector2(pb.x, pb.y), Color(1.0, 0.3, 0.6, 0.85 * lf), 2.0)
		return
	# ea / eb: the slab's half width as seen from here (_beam_extent). The outer glow no longer
	# doubles it (the old 2x halo made the slab look twice its real, deadly size).
	var fl := 0.92 + 0.08 * sin(_t * 41.0)
	_draw_beam_piece(ci, pa, pb, ea * fl, eb * fl, [[1.25, Color(0.9, 0.1, 0.35, 0.3)], [1.0, Color(1.0, 0.25, 0.55, 0.85)],
		[0.6, Color(1.0, 0.6, 0.8, 0.95)], [0.22, Color(1.0, 0.93, 0.96, 1.0)]], lf, false)

## The Millstone's sails turning before it wakes (the same geometry as DfGame.mill_hub).
func _mill_idle_hub(k: int, c: Vector3, n: Vector3) -> Vector3:
	var r := n.cross(Vector3.UP).normalized()
	var a := _t * 0.6 + PI * 0.5 * k
	return c + (r * cos(a) + Vector3.UP * sin(a)) * 70.0

## The purple swirling pool on the portal island: 3 spiral arms in 3 hard purple bands,
## turning; a bright core. Flat on the island's top (projected).
# ------------------------------------------------------------------ T's SNAKE DRAGON (zone 4)
## Placeholder drawn in code from T's sketch: spiky rainbow bands, a green mane, a grey head with
## a yellow eye, one 3-claw arm, the big green laser. Hard colours, no gradients. T redraws it last.
func _queue_dragon(list: Array) -> void:
	var d: DfDragon = game.drg
	if d == null:
		return
	for k in range(DfDragon.BANDS - 1, -1, -1):
		var bp := project(d.band_pos(k))
		if bp.z > 2.0 and bp.z < light_end:
			list.append([bp.z, "dseg", k, bp])
	var mp := project(d.head.lerp(d.band_pos(0), 0.45))
	if mp.z > 2.0:
		list.append([mp.z, "dseg", -2, mp])            # the mane
	var hp := project(d.head)
	if hp.z > 2.0:
		list.append([hp.z, "dseg", -1, hp])            # the head
	var ap := project(d.arm_pos())
	if ap.z > 2.0:
		list.append([ap.z, "darm"])
	if d.laser == "charge":                              # the aim line (thin)
		var mo := project(d.mouth())
		if mo.z > 2.0:
			list.append([mo.z - 5.0, "dbeam"])
	elif d.laser == "fire":                              # the beam: round, clipped, depth-sorted pieces
		_queue_beam(list, "dbeam2", d.mouth(), d.mouth() + d.beam_dir * DfDragon.BEAM_RANGE, 16, DfDragon.BEAM_W, DfDragon.BEAM_W, d.beam_dir.cross(Vector3.UP), null)

func _spiky(c: Vector2, r: float, n: int, inner: float, phase: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var a := phase + PI * i / n
		pts.append((c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * inner)).round())
	return pts

func _draw_dragon_seg(ci: CanvasItem, k: int, p: Vector3) -> void:
	var d: DfDragon = game.drg
	var c := Vector2(p.x, p.y)
	var fa := _fade(p.z)
	var dark := Color(DfPal.OUTLINE, fa)
	if k >= 0:                                          # a band: a spiky ring of fur
		var r := maxf(2.0, focal / p.z * DfDragon.BAND_R)
		var alive: bool = float(d.bands[k]) > 0.0
		var col: Color = DfDragon.BAND_COLS[k] if alive else Color("6b6f73")
		var star := _spiky(c, r * 1.15, 7, 0.72, k * 0.7 + _t * 0.6)
		ci.draw_colored_polygon(star, Color(col, fa))
		star.append(star[0])
		ci.draw_polyline(star, dark, maxf(1.0, r * 0.08))
		ci.draw_circle(c, r * 0.5, Color(col.darkened(0.25), fa))
	elif k == -2:                                       # the mane: big green spikes, glows when charging
		var r2 := maxf(2.0, focal / p.z * 24.0)
		var glow := d.laser == "charge" and fmod(_t, 0.2) < 0.1
		var mcol: Color = DfDragon.MANE.lightened(0.5) if glow else DfDragon.MANE
		var mane := _spiky(c, r2 * 1.3, 9, 0.55, -_t * 0.3)
		ci.draw_colored_polygon(mane, Color(mcol, fa))
		mane.append(mane[0])
		ci.draw_polyline(mane, dark, maxf(1.0, r2 * 0.07))
	else:                                               # the head: grey armour, a snout, a yellow eye
		var r3 := maxf(2.0, focal / p.z * DfDragon.HEAD_R)
		var mo := project(d.mouth())
		var sn := Vector2(mo.x, mo.y) if mo.z > 1.0 else c
		var dir := (sn - c).normalized() if sn.distance_to(c) > 0.5 else Vector2.RIGHT
		var side := Vector2(-dir.y, dir.x)
		var armour: bool = d.bands_up() > 0
		var hcol: Color = DfDragon.HEAD if armour else DfDragon.HEAD.lerp(Color("ff4f4f"), 0.35)
		var poly := PackedVector2Array()
		for i in 8:
			var a := TAU * i / 8.0 + PI / 8.0
			poly.append((c + Vector2(cos(a), sin(a)) * r3).round())
		ci.draw_colored_polygon(poly, Color(hcol, fa))
		var jaw := PackedVector2Array([(c + side * r3 * 0.7).round(), (sn + dir * r3 * 0.6).round(), (c - side * r3 * 0.7).round()])
		ci.draw_colored_polygon(jaw, Color(hcol.darkened(0.2), fa))
		poly.append(poly[0])
		ci.draw_polyline(poly, dark, maxf(1.0, r3 * 0.08))
		var eye := (c + dir * r3 * 0.35 - side * r3 * 0.3 + Vector2(0, -r3 * 0.25)).round()
		var es := maxf(1.0, roundf(r3 * 0.18))
		ci.draw_rect(Rect2(eye - Vector2(es, es), Vector2(es, es) * 2.0), Color(DfDragon.EYE, fa))
		if d.laser == "charge":                         # the mouth fills with green light
			var g := 1.0 - d.laser_t / DfDragon.CHARGE_T
			ci.draw_circle(sn, r3 * (0.3 + 0.6 * g), Color(DfDragon.BEAM, 0.8 * fa))
			ci.draw_circle(sn, r3 * (0.15 + 0.3 * g), Color(1, 1, 1, 0.9 * fa))

func _draw_dragon_arm(ci: CanvasItem) -> void:
	var d: DfDragon = game.drg
	var sh := project(d.head.lerp(d.band_pos(0), 0.5))
	var hand := project(d.arm_pos())
	if sh.z <= 1.0 or hand.z <= 1.0:
		return
	var fa := _fade(hand.z)
	var w := maxf(1.0, focal / hand.z * 4.0)
	var a := Vector2(sh.x, sh.y)
	var b := Vector2(hand.x, hand.y)
	var tell := d.claw == "tell"
	ci.draw_line(a, b, Color(DfDragon.HEAD.darkened(0.3), fa), w * 1.6)
	var dir := (b - a).normalized() if b.distance_to(a) > 0.5 else Vector2.DOWN
	var spread := 0.9 if tell else 0.4                   # the claws open before the swipe
	for i in 3:
		var ang := (i - 1) * spread
		var tip := b + dir.rotated(ang) * w * 4.5
		ci.draw_line(b, tip, Color(Color("ff4f4f") if tell else Color("f3efe6"), fa), maxf(1.0, w * 0.7))

func _draw_dragon_beam(ci: CanvasItem) -> void:
	var d: DfDragon = game.drg
	var m := d.mouth()
	var dir := d.beam_dir if d.laser == "fire" else d.fwd
	var far := DfDragon.BEAM_RANGE
	var e := project(m + dir * far)
	var tries := 0
	while e.z <= 2.0 and tries < 12:                     # clip the far end in front of the camera
		far *= 0.6
		e = project(m + dir * far)
		tries += 1
	var s0 := project(m)
	if s0.z <= 2.0 or e.z <= 2.0:
		return
	var a := Vector2(s0.x, s0.y)
	var b := Vector2(e.x, e.y)
	if d.laser == "charge":                              # a thin aim line: this is where it will fire
		ci.draw_line(a, b, Color(DfDragon.BEAM, 0.35), 2.0)
		return
	var n := (b - a).normalized().orthogonal() if b.distance_to(a) > 0.5 else Vector2.UP
	var wa := maxf(3.0, focal / s0.z * DfDragon.BEAM_W)
	var wb := maxf(2.0, focal / e.z * DfDragon.BEAM_W)
	ci.draw_colored_polygon(PackedVector2Array([a + n * wa, b + n * wb, b - n * wb, a - n * wa]), Color(DfDragon.BEAM, 0.75))
	ci.draw_colored_polygon(PackedVector2Array([a + n * wa * 0.4, b + n * wb * 0.4, b - n * wb * 0.4, a - n * wa * 0.4]), Color(1, 1, 1, 0.85))

## One floating island (open world or a segment), pinned at its top surface.
func _queue_isle(list: Array, isl: Dictionary, amb: Color) -> void:
	var sc: float = float(isl.r) / 83.0                             # model radius 26 px x 3.2 m
	# SRB2 study (T 2026-12-01: "All of the above"): BIG things are GEOMETRY, not sprites. A sprite
	# snapped between its 16 baked angles (the "jarring" islands); real geometry never snaps.
	_queue_isle3d(list, isl.pos, float(isl.r), float(isl.r) * 30.0 / 26.0, String(isl.kind), float(isl.yaw), amb)
	if isl.kind == "windmill":                                       # blades turn (screen rotation)
		var hub: Vector3 = isl.pos + Vector3(0.0, 44.0 * sc, 0.0) + Vector3(sin(float(isl.yaw)), 0, cos(float(isl.yaw))) * 6.0 * sc
		_queue_sprite(list, spr.blades, hub - Vector3.UP * 14.0 * sc, 0.0, sc, _t * 1.4, amb)
	if isl.kind == "portal":
		var pp := project(isl.pos + Vector3.UP * 1.5)
		if pp.z > 1.0 and pp.z < light_end:
			list.append([pp.z - 2.0, "pool", isl, pp])

## FLOATING ISLANDS AS GEOMETRY. The same shape as the old voxel model (`_isle_model`): a flat
## grass top (rock rim, a stone path), an underside cone (R x t^0.6) in chunky alternating rock
## bands with the mine path winding round and dark tunnel mouths; the windmill's stone tower; the
## portal island's basin + 3 cottages. Faces that look away are skipped; the top only from above.
## One batched triangle call per island (+ the props' boxes). Far islands use fewer faces.
const ISLE_ROCK := Color("6b5a4a")
const ISLE_ROCK_D := Color("4a3c32")
const ISLE_GRASS := Color("4fae4a")
const ISLE_GRASS_D := Color("3a8a3c")
const ISLE_STONE := Color("a8a49c")
const ISLE_WOOD := Color("8a5a32")
const ISLE_DARK := Color("1a1410")
func _queue_isle3d(list: Array, top: Vector3, r: float, depth: float, kind: String, yaw: float, amb: Color) -> void:
	var pr := project(top + Vector3.DOWN * depth * 0.4)
	if pr.z <= 2.0 or pr.z > fog_end * 1.05:
		return
	if not on_screen(Vector2(pr.x, pr.y), focal / pr.z * r * 1.6 + 8.0):
		return
	list.append([pr.z, "isle3d", top, r, depth, kind, yaw, amb])

func _draw_isle3d(ci: CanvasItem, top: Vector3, r: float, depth: float, kind: String, yaw: float, amb: Color) -> void:
	var zc := project(top).z
	var fa := step_alpha(_fade(zc))
	if fa <= 0.0:
		return
	var far := zc > 1400.0
	var ns := 10 if far else 16                       # segments round
	var nr := 3 if far else 5                         # rings down
	var sun := Vector3(-0.5, 0.0, -0.6).normalized()  # light from one side: chunky lit / shaded faces
	# the rings (t = 1 at the top rim, 0 at the tip)
	var rings: Array = []
	for k in nr + 1:
		var t := 1.0 - float(k) / nr
		var rr := r * pow(t, 0.6)
		var yy := top.y - depth * (1.0 - t)
		var ring: Array = []
		for sgi in ns:
			var a := yaw + TAU * sgi / ns
			ring.append(Vector3(top.x + cos(a) * rr, yy, top.z + sin(a) * rr))
		rings.append(ring)
	var pts: Array = []
	for ring in rings:
		var pr: Array = []
		for p in ring:
			pr.append(project(p))
		pts.append(pr)
	for k in nr:                                      # the underside: quads between rings
		var y0: float = (rings[k][0] as Vector3).y
		for sgi in ns:
			var j := (sgi + 1) % ns
			var p0: Vector3 = rings[k][sgi]
			var p1: Vector3 = rings[k][j]
			var p2: Vector3 = rings[k + 1][j]
			var mid := (p0 + p1 + p2) / 3.0
			var rad := Vector3(mid.x - top.x, 0.0, mid.z - top.z).normalized()
			var n := (rad + Vector3.DOWN * 0.45).normalized()
			if n.dot(cam_pos - mid) <= 0.0:
				continue
			var q0: Vector3 = pts[k][sgi]
			var q1: Vector3 = pts[k][j]
			var q2: Vector3 = pts[k + 1][j]
			var q3: Vector3 = pts[k + 1][sgi]
			if q0.z <= 1.0 or q1.z <= 1.0 or q2.z <= 1.0 or q3.z <= 1.0:
				continue
			var ang := yaw + TAU * (sgi + 0.5) / ns
			var c := ISLE_ROCK if (k + sgi / 2) % 2 == 0 else ISLE_ROCK_D      # chunky bands
			var spiral := fposmod((ang - yaw) * 4.0 - (top.y - y0) / depth * 13.0, TAU)
			if k > 0 and k < nr - 1 and spiral < 0.6:
				c = ISLE_WOOD                                                  # the mine path winding round
			elif k == 2 and sgi % 5 == 1:
				c = ISLE_DARK                                                  # a tunnel mouth
			if rad.dot(sun) > 0.25:
				c = c.lightened(0.12)
			elif rad.dot(sun) < -0.25:
				c = c.darkened(0.18)
			c = Color(c * amb, fa)
			_qb_quad(Vector2(q0.x, q0.y), Vector2(q1.x, q1.y), Vector2(q2.x, q2.y), Vector2(q3.x, q3.y), c, c, c, c)
	_qb_flush(ci)
	if cam_pos.y > top.y:                             # the top, seen from above
		var cp := project(top)
		if cp.z > 1.0:
			var rim := PackedVector2Array()
			var grass := PackedVector2Array()
			var ok := true
			for sgi in ns:
				var q: Vector3 = pts[0][sgi]
				if q.z <= 1.0:
					ok = false
					break
				rim.append(Vector2(q.x, q.y))
				var a2 := yaw + TAU * sgi / ns
				var g := project(top + Vector3(cos(a2), 0.0, sin(a2)) * r * 0.9)
				grass.append(Vector2(g.x, g.y))
			if ok:
				var c0 := Vector2(cp.x, cp.y)
				_fan(ci, c0, rim, Color(ISLE_ROCK * amb, fa))
				_fan(ci, c0, grass, Color(ISLE_GRASS * amb, fa))
				var inner := PackedVector2Array()                      # a darker inner disc: two greens
				for sgi in ns:
					var a3 := yaw + TAU * sgi / ns + 0.3
					var g2 := project(top + Vector3(cos(a3), 0.0, sin(a3)) * r * 0.55 + Vector3(r * 0.12, 0, 0))
					inner.append(Vector2(g2.x, g2.y))
				_fan(ci, c0 + (inner[0] - inner[0]), inner, Color(ISLE_GRASS_D * amb, fa))
				var pa := project(top + Vector3(cos(yaw + 0.3), 0.0, sin(yaw + 0.3)) * r * 0.85)     # the stone path
				var pb := project(top - Vector3(cos(yaw + 0.3), 0.0, sin(yaw + 0.3)) * r * 0.85)
				if pa.z > 1.0 and pb.z > 1.0:
					ci.draw_line(Vector2(pa.x, pa.y), Vector2(pb.x, pb.y), Color(ISLE_STONE * amb, fa), maxf(1.0, focal / cp.z * r * 0.07))
	var k1 := r / 26.0                                # model px -> m
	match kind:
		"windmill", "fortress":
			var tc := top + Vector3.UP * 7.5 * k1
			_draw_box_c(ci, tc, Vector3(4.0 * k1, 0, 0), Vector3(0, 7.5 * k1, 0), Vector3(0, 0, 4.0 * k1), ISLE_STONE * amb, Color("8e8a82") * amb, fa)
			_draw_box_c(ci, top + Vector3.UP * 15.5 * k1, Vector3(3.2 * k1, 0, 0), Vector3(0, 0.6 * k1, 0), Vector3(0, 0, 3.2 * k1), ISLE_WOOD * amb, ISLE_WOOD.darkened(0.3) * amb, fa)
		"portal":
			var ring := PackedVector2Array()
			for sgi in 12:
				var a4 := TAU * sgi / 12.0
				var q4 := project(top + Vector3(cos(a4), 0.05, sin(a4)) * 7.5 * k1)
				if q4.z <= 1.0:
					ring.clear()
					break
				ring.append(Vector2(q4.x, q4.y))
			if ring.size() == 12:
				ring.append(ring[0])
				ci.draw_polyline(ring, Color(ISLE_STONE * amb, fa), maxf(1.0, focal / zc * 1.5 * k1))
			for hk in 3:                                                   # 3 cottages, red roofs
				var a5 := TAU * hk / 3.0 + 0.6 + yaw
				var hc := top + Vector3(cos(a5), 0.0, sin(a5)) * 15.0 * k1
				_draw_box_c(ci, hc + Vector3.UP * 2.0 * k1, Vector3(3.0 * k1, 0, 0), Vector3(0, 2.0 * k1, 0), Vector3(0, 0, 3.0 * k1), Color("e8dcc0") * amb, Color("c8bca0") * amb, fa)
				_draw_box_c(ci, hc + Vector3.UP * 5.0 * k1, Vector3(3.3 * k1, 0, 0), Vector3(0, 1.0 * k1, 0), Vector3(0, 0, 3.3 * k1), Color("b8302c") * amb, Color("8a2020") * amb, fa)

## A box with explicit colours (top / sides lit from one side), drawn face by face (visible only).
func _draw_box_c(ci: CanvasItem, c: Vector3, ax: Vector3, ay: Vector3, az: Vector3, col: Color, col_d: Color, fa: float) -> void:
	var faces := [[ay, ax, az, col.lightened(0.12)], [ax, ay, az, col], [-ax, ay, az, col_d], [az, ay, ax, col_d], [-az, ay, ax, col]]
	for f in faces:
		var n: Vector3 = f[0]
		var fc := c + n
		if (cam_pos - fc).dot(n) <= 0.0:
			continue
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var q := PackedVector2Array()
		for cs in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var pv := project(fc + u * float(cs[0]) + v * float(cs[1]))
			if pv.z <= 1.0:
				return
			q.append(Vector2(pv.x, pv.y))
		var cc: Color = Color(f[3], fa)
		ci.draw_primitive(q, PackedColorArray([cc, cc, cc, cc]), PackedVector2Array())

## THE HEX GATE (T's portal: a hexagon, mint green + blue, grey frame). Upright, facing you,
## a light column down to the pool so it reads from far away. Closed (grey, no swirl) once cleared.
const GATE_GREY := Color("5d6a72")
const GATE_MINT := Color("6ff2c4")
const GATE_BLUE := Color("2f8cff")
func _hex_ring(c: Vector3, rgt: Vector3, r: float, spin: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 6:
		var a := spin + TAU * k / 6.0
		var q := project(c + (rgt * cos(a) + Vector3.UP * sin(a)) * r)
		if q.z <= 1.0:
			return PackedVector2Array()
		out.append(Vector2(q.x, q.y).round())
	return out

func _band(ci: CanvasItem, outer: PackedVector2Array, inner: PackedVector2Array, col: Color) -> void:
	for k in 6:
		var j := (k + 1) % 6
		# draw_primitive: a quad as 2 triangles, no triangulation (a far gate rounds to flat quads,
		# and draw_colored_polygon then logs "triangulation failed" every frame)
		ci.draw_primitive(PackedVector2Array([outer[k], outer[j], inner[j], inner[k]]), PackedColorArray([col, col, col, col]), PackedVector2Array())

func _draw_gate(ci: CanvasItem, c: Vector3, n: Vector3, open: bool, label := "PORTAL", radius := 0.0, base_y := NAN) -> void:
	var rgt := n.cross(Vector3.UP).normalized()
	var R: float = radius if radius > 0.0 else game.GATE_R
	var cp := project(c)
	var fa := _light_fade(cp.z)
	# the light column: pool -> gate -> sky (reads from across the zone)
	if open:
		var lo := project(c - Vector3.UP * game.GATE_UP if is_nan(base_y) else Vector3(c.x, base_y + 6.0, c.z))   # down to the plinth
		var hi := project(c + Vector3.UP * 900.0)
		if lo.z > 1.0 and hi.z > 1.0:
			var wcol := maxf(2.0, focal / cp.z * 10.0)
			ci.draw_line(Vector2(lo.x, lo.y), Vector2(hi.x, hi.y), Color(GATE_MINT, 0.35 * fa), wcol)
			ci.draw_line(Vector2(lo.x, lo.y), Vector2(hi.x, hi.y), Color(1, 1, 1, 0.5 * fa), maxf(1.0, wcol * 0.3))
	var spin := 0.0
	var r0 := _hex_ring(c, rgt, R, spin)
	var r1 := _hex_ring(c, rgt, R * 0.86, spin)
	var r2 := _hex_ring(c, rgt, R * 0.74, spin)
	var r3 := _hex_ring(c, rgt, R * 0.64, spin)
	if r0.is_empty() or r3.is_empty():
		return
	if open:                                    # the swirl inside: translucent blue + mint arms
		ci.draw_colored_polygon(r3, Color(GATE_BLUE, 0.35 * fa))
		for arm in 3:
			var pts := PackedVector2Array()
			for k in 12:
				var u := k / 11.0
				var a2 := -_t * 2.2 + arm * TAU / 3.0 + u * 3.6
				var q := project(c + (rgt * cos(a2) + Vector3.UP * sin(a2)) * R * 0.6 * (1.0 - u))
				pts.append(Vector2(q.x, q.y))
			ci.draw_polyline(pts, Color(GATE_MINT, 0.8 * fa), maxf(1.0, focal / cp.z * 2.5))
	_band(ci, r0, r1, Color(GATE_GREY, fa))
	_band(ci, r1, r2, Color(GATE_MINT if open else GATE_GREY.lightened(0.25), fa))
	_band(ci, r2, r3, Color(GATE_BLUE if open else GATE_GREY.darkened(0.2), fa))
	if open and cp.z > 600.0 and not game.attract:   # far: a label so you know what it is (not on the title)
		var font := DfPix.font()                    # the pixel font at its native size (1 px = 1 world px)
		var lp0 := Vector2(cp.x - 20, cp.y - focal / cp.z * R - 4).round()
		ci.draw_string(font, lp0 + Vector2.ONE, label, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.FONT_PX, Color(0, 0, 0, fa))
		ci.draw_string(font, lp0, label, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.FONT_PX, Color(GATE_MINT, fa))

## 1.0 ITEM 4: THE RAINBOW GATE. Sealed: a grey iris and 8 rim lamps (4 bases in the zone colours,
## 4 portals as bright cores) that light as the run goes. Open: 7 hard rainbow bands unfurl from
## the rim in (0.25 s apart), turning slowly in turn, a soft core, a rainbow light column.
const RAINBOW := [Color("e23428"), Color("f08a24"), Color("ffc83d"), Color("9cf23a"), Color("39c8ff"), Color("5a6bff"), Color("b04dff")]
const LAMP_C := [Color("5bba90"), Color("b06cff"), Color("52b4f8"), Color("e68c3c")]   # DfHexPanel.ZONE_C
func _draw_rainbow(ci: CanvasItem, c: Vector3, n: Vector3) -> void:
	var rgt := n.cross(Vector3.UP).normalized()
	var R: float = game.RAINBOW_R
	var cp := project(c)
	var fa := _light_fade(cp.z)
	var open: bool = game.rainbow_open()
	var since: float = float(game.sim_time) - float(game.rainbow_open_at) if open else 0.0
	if open:                                                          # the light column: 7 thin stripes
		var lo := project(c - Vector3.UP * game.RAINBOW_ALT)
		var hi := project(c + Vector3.UP * 1400.0)
		if lo.z > 1.0 and hi.z > 1.0:
			var wcol := maxf(1.0, focal / cp.z * 6.0)
			var side := Vector2(hi.x - lo.x, hi.y - lo.y).orthogonal().normalized()
			for i in 7:
				var o := side * wcol * (float(i) - 3.0)
				ci.draw_line(Vector2(lo.x, lo.y) + o, Vector2(hi.x, hi.y) + o, Color(RAINBOW[i], 0.45 * fa * clampf(since / 2.0, 0.0, 1.0)), wcol)
	var r0 := _hex_ring(c, rgt, R, 0.0)
	var r1 := _hex_ring(c, rgt, R * 0.9, 0.0)
	if r0.is_empty() or r1.is_empty():
		return
	_band(ci, r0, r1, Color(0.36, 0.4, 0.45, fa))                    # the stone frame
	var inner := R * 0.9
	var step := (R * 0.9 - R * 0.34) / 7.0
	for i in 7:
		var ro := R * 0.9 - step * i
		var ri := ro - step
		var spin := (_t * 0.25 * (1.0 if i % 2 == 0 else -1.0)) if open else 0.0
		var a := _hex_ring(c, rgt, ro, spin)
		var b := _hex_ring(c, rgt, ri, spin)
		if a.is_empty() or b.is_empty():
			continue
		var col := Color(0.42, 0.46, 0.5).darkened(0.08 * i)          # sealed: a grey iris
		if open and since > i * 0.25:
			col = RAINBOW[i]
		_band(ci, a, b, Color(col, fa))
		inner = ri
	var core := _hex_ring(c, rgt, inner, 0.0)
	if not core.is_empty():
		ci.draw_colored_polygon(core, Color(1.0, 0.97, 0.86, (0.55 + 0.1 * sin(_t * 4.0)) * fa) if open else Color(0.2, 0.22, 0.26, fa))
	var locks: Array = game.rainbow_locks()                          # the 8 rim lamps
	for k in 8:
		var la := TAU * k / 8.0 + PI / 8.0
		var lp := project(c + (rgt * cos(la) + Vector3.UP * sin(la)) * R * 1.1)
		if lp.z <= 1.0:
			continue
		var lr := maxf(2.0, focal / lp.z * R * 0.075)
		var lit: bool = locks[k]
		var lc: Color = LAMP_C[k % 4] if k < 4 else LAMP_C[k % 4].lerp(Color(1.0, 0.97, 0.86), 0.55)
		var hexp := PackedVector2Array()
		for v in 6:
			hexp.append(Vector2(lp.x, lp.y) + Vector2(cos(TAU * v / 6.0), sin(TAU * v / 6.0)) * lr)
		ci.draw_colored_polygon(hexp, Color(0.16, 0.18, 0.22, fa))
		if lit:
			var hexi := PackedVector2Array()
			for v in 6:
				hexi.append(Vector2(lp.x, lp.y) + Vector2(cos(TAU * v / 6.0), sin(TAU * v / 6.0)) * lr * 0.7)
			ci.draw_colored_polygon(hexi, Color(lc, fa))
	if cp.z > 700.0 and not game.attract:                              # far: a label (sealed: its count)
		var font := DfPix.font()
		var lit_n := 0
		for l in locks:
			if l:
				lit_n += 1
		var txt := "RAINBOW GATE" if open else "SEALED %d/8" % lit_n
		var lpos := Vector2(cp.x - 45, cp.y - focal / cp.z * R * 1.2 - 8)
		lpos = lpos.round()
		ci.draw_string(font, lpos + Vector2.ONE, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.FONT_PX, Color(0, 0, 0, fa))
		ci.draw_string(font, lpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.FONT_PX, Color(1.0, 0.85, 0.3, fa) if open else Color(0.8, 0.84, 0.9, fa))

## THE NEW SEGMENT THEMES (2026-12-01): cave stalactites, city towers + sky bridges, space
## asteroids + a planet, and T's drill room (the cave's finale).
var _chunk_t := {}                    # finale: chunk k -> the time it broke (for the fall)
func _queue_segment_props(list: Array, sg: DfSegment, amb: Color) -> void:
	var near := fog_end * 1.05
	var in_tunnel: bool = sg.finale and game.rail_s < sg.lane_len - 15.0
	for h in sg.hangs:                                              # cave decor stalactites
		if in_tunnel and float(h.top) > sg.ceil_y + 1.0:
			continue                                                # the room's (behind the tunnel walls)
		var hp := project(h.pos)
		if hp.z > 3.0 and hp.z < near:
			list.append([hp.z, "stal", h.pos, Vector3(h.pos.x, float(h.top), h.pos.z), float(h.r), 0.0, sg])
	for d in sg.drops:                                              # the droppers (shake = the tell)
		if d.state == "gone":
			continue
		var tip: Vector3 = sg.drop_tip(d)
		var dp := project(tip)
		if dp.z > 3.0 and dp.z < near:
			var shake := 1.0 if d.state == "tell" else 0.0
			list.append([dp.z, "stal", tip, tip + Vector3.UP * DfSegment.DROP_LEN, DfSegment.DROP_R, shake, sg])
	for tw in sg.towers:                                            # city towers (one box each)
		var c: Vector3 = tw.pos + Vector3.UP * float(tw.h) * 0.5
		var tp := project(c)
		if tp.z > 3.0 and tp.z < near * 1.2:
			list.append([tp.z, "box", c, (tw.r as Vector3) * float(tw.hx), Vector3.UP * float(tw.h) * 0.5, (tw.t as Vector3) * float(tw.hz), sg, int(tw.lit) + 1])
	for b in sg.bridges:                                            # sky bridges across the avenue
		var bp := project(b.pos)
		if bp.z > 3.0 and bp.z < near:
			list.append([bp.z, "box", b.pos, (b.r as Vector3) * float(b.w), Vector3.UP * DfSegment.BRIDGE_T * 0.5, (b.t as Vector3) * 6.0, sg, -1])
	for rd in sg.roids:                                             # drifting asteroids
		var rpos: Vector3 = sg.roid_pos(rd, game.RAIL_SPEED)
		_queue_sprite(list, DfWeather.rock_sprites(), rpos, float(rd.spin) + _t * 0.6, float(rd.r) / (9.3 * DfWeather.asteroid_sprites.m_per_px), 0.0, amb * Color(0.85, 0.85, 1.0))
	var catching: bool = game.prism_out_t >= 0.0                    # the prism catch: the course gets out of the way
	for g in (sg.wgates if not catching else []):                   # WARP: the spinning gates
		var gp := project(g.pos)
		if gp.z > 3.0 and gp.z < near * 1.3:
			list.append([gp.z, "wgate", g, sg])
	var rs: float = game.rail_s
	if sg.zone == DfSegment.WARP:                                   # THE PRISM CHASE: orbs, snags, the prism
		for o in (sg.orbs if not catching else []):
			if o.got or float(o.s) < rs - 20.0 or float(o.s) > rs + 1100.0:
				continue
			var fo: Array = sg.frame_at(float(o.s))
			var op: Vector3 = (fo[0] as Vector3) + (fo[2] as Vector3) * float(o.x) + Vector3.UP * float(o.y)
			var oq := project(op)
			if oq.z > 3.0:
				list.append([oq.z, "orb", oq, o.gold])
		for sn in (sg.snags if not catching else []):
			if sn.hit or float(sn.s) < rs - 20.0 or float(sn.s) > rs + 1100.0:
				continue
			var fs2: Array = sg.frame_at(float(sn.s))
			var spos: Vector3 = (fs2[0] as Vector3) + (fs2[2] as Vector3) * float(sn.x) + Vector3.UP * float(sn.y)
			var sq := project(spos)
			if sq.z > 3.0:
				list.append([sq.z, "snag", sq])
		if game.prism_out_t >= 0.0:                                 # CAUGHT: it orbits your jet (true depth: it passes behind)
			var sc: float = game.prism_out_scale()
			if sc > 0.02:
				var po: Vector3 = game.rail_local_to_world(game.prism_out_local())
				var poq := project(po)
				if poq.z > 1.5:
					list.append([poq.z, "prism", po, sc, true])
			if game.prism_pop_t >= 0.0 and game.prism_pop_t < 0.3:  # the vanish POP
				var ppw: Vector3 = game.rail_local_to_world(game.prism_pop_p)
				var ppq := project(ppw)
				if ppq.z > 1.5:
					list.append([ppq.z - 1.0, "pop", ppq, game.prism_pop_t / 0.3])
			for sp in game.prism_sparks:                            # the sparkles
				var spw: Vector3 = game.rail_local_to_world(sp.p)
				var spq := project(spw)
				if spq.z > 1.5:
					list.append([spq.z, "pspark", spq, sp])
		else:
			var ps2: float = game.prism_s
			var fp: Array = sg.frame_at(clampf(ps2, 0.0, sg.total()))
			var pp3: Vector3 = (fp[0] as Vector3) + (fp[2] as Vector3) * sin(_t * 0.9) * 20.0 + Vector3.UP * cos(_t * 0.7) * 14.0
			var pq := project(pp3)
			if pq.z > 3.0:
				list.append([minf(pq.z, 30.0), "prism", pp3, 1.0, false])   # the GOAL: drawn over all but a gate you are passing (< 30 m)
	if sg.zone == DfSegment.WARP:
		list.append([INF, "wtrack", sg])                            # the half-pipe track: drawn first (it is the floor)
		for bl in sg.blurs:                                         # T: "blurry things close by"
			var bs := float(bl.s)
			if bs < rs - 50.0 or bs > rs + 320.0:
				continue
			var frb: Array = sg.frame_at(clampf(bs, 0.0, sg.total()))
			var offb: Vector3 = (frb[2] as Vector3) * cos(float(bl.ang)) * float(bl.rad) + Vector3.UP * sin(float(bl.ang)) * float(bl.rad)
			var b0: Vector3 = (frb[0] as Vector3) + offb
			_queue_beam(list, "wblur", b0, b0 + (frb[1] as Vector3) * float(bl.len), 2, float(bl.size), float(bl.size), frb[2], int(bl.col))
	for st in sg.streaks:                                           # WARP: blurry streaks whipping past
		var ss := float(st.s)
		if ss < rs - 60.0 or ss > rs + 700.0:
			continue
		var frs: Array = sg.frame_at(clampf(ss, 0.0, sg.total()))
		var off: Vector3 = (frs[2] as Vector3) * cos(float(st.ang)) * float(st.rad) + Vector3.UP * sin(float(st.ang)) * float(st.rad)
		var p0: Vector3 = (frs[0] as Vector3) + off
		_queue_beam(list, "wstreak", p0, p0 + (frs[1] as Vector3) * float(st.len), 3, 2.2, 2.2, frs[2], null)
	if sg.zone == 1:                                                # a ringed planet, far off (drawn first)
		list.append([INF, "planet", sg])
	if sg.finale and game.rail_s > sg.lane_len - 15.0:              # T's DRILL ROOM (only from the mouth: the walls are background)
		var sp := project(sg.room_c)
		if sp.z > 3.0:
			list.append([sp.z + DfSegment.SUN_R * 0.3, "sun", sg.room_c, sg])
			var left: float = sg.shell_left(game.rail_s)
			var broken := int((1.0 - left) * DfSegment.SHELL_N)
			for k in DfSegment.SHELL_N:
				var gone_at: float = -1.0
				if int(sg.shell_rank[k]) < broken:
					if not _chunk_t.has(k):
						_chunk_t[k] = _t
					gone_at = _t - float(_chunk_t[k])
					if gone_at > 2.0:
						continue
				elif _chunk_t.has(k):
					_chunk_t.erase(k)
				var dk := DfSegment.shell_dir(k)
				var cpos: Vector3 = sg.room_c + dk * DfSegment.SUN_R * 1.0
				if gone_at >= 0.0:                                     # breaking off: it slides DOWN the dome and fades
					cpos += dk * 12.0 * gone_at + Vector3.DOWN * 70.0 * gone_at * gone_at
				if int(sg.shell_rank[k]) < broken:                     # T: a BEACON of light from the opening
					var since: float = _t - float(_chunk_t.get(k, _t))
					var b0: Vector3 = sg.room_c + dk * DfSegment.SUN_R
					var bd := (dk + Vector3.UP * 1.6).normalized()
					_queue_beam(list, "beacon", b0, b0 + bd * 700.0, 3, 16.0, 16.0, bd.cross(Vector3.UP), clampf(since / 3.0, 0.0, 1.0))
				var cp := project(cpos)
				if cp.z > 90.0:                                           # never a giant flat shape at the lens
					list.append([cp.z - (0.0 if dk.dot(cam_pos - sg.room_c) > 0.0 else -DfSegment.SUN_R * 2.0), "chunk", cpos, k, gone_at])
			var dtop := project(sg.room_c + Vector3.UP * (DfSegment.SUN_R + 40.0))
			if dtop.z > 3.0:
				list.append([dtop.z, "drill", sg])

## THE PRISM: a spinning rainbow octahedron (6 points, 8 faces in stepped rainbow colours) + a halo.
const PRISM_COLS := [Color("ff4058"), Color("ff9a2e"), Color("ffe14a"), Color("5df28a"), Color("39c8ff"), Color("8a6bff"), Color("ff6ad5"), Color("f4ffe0")]
## A SPARKLE (the prism catch): a 4-arm pixel star in whole pixels; it twinkles (the arms step
## long / short / a diagonal x) and steps out (10 % alpha steps) over its life.
func _draw_spark(ci: CanvasItem, q: Vector3, sp: Dictionary) -> void:
	var life := float(sp.life)
	var age := float(sp.age)
	var a := step_alpha(1.0 - age / life)
	if a <= 0.0:
		return
	var col: Color = Color("fffbe8") if int(sp.col) == 6 else PRISM_COLS[int(sp.col)]
	var L := roundf(clampf(focal / q.z * float(sp.size), 2.0, 6.0))
	var c := Vector2(roundf(q.x), roundf(q.y))
	var ph := int(age * 14.0 + float(sp.col)) % 3
	if ph == 1:
		L = maxf(1.0, L - 1.0)
	if ph == 2 and L >= 2.0:                                        # the twinkle: a small diagonal x
		for k in range(1, int(L)):
			for sgn in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				ci.draw_rect(Rect2(c + sgn * k, Vector2.ONE), Color(col, a))
	else:
		ci.draw_rect(Rect2(c - Vector2(L, 0), Vector2(L * 2.0 + 1.0, 1.0)), Color(col, a))
		ci.draw_rect(Rect2(c - Vector2(0, L), Vector2(1.0, L * 2.0 + 1.0)), Color(col, a))
		if L >= 3.0:                                                # a fat 3x3 heart on the big ones
			ci.draw_rect(Rect2(c - Vector2.ONE, Vector2(3, 3)), Color(col.lightened(0.5), a))
	ci.draw_rect(Rect2(c, Vector2.ONE), Color(1.0, 1.0, 1.0, a))

func _draw_prism(ci: CanvasItem, c3: Vector3, k_size := 1.0, caught := false) -> void:
	# THE PRISM: a spinning rainbow gem, built round its projected centre (screen space: it always
	# reads as a full diamond, at any range). Back facets first, then the front ones.
	var cp := project(c3)
	if cp.z <= 1.0:
		return
	var r := clampf(focal / cp.z * 20.0, 4.0, lerpf(90.0, 18.0, smoothstep(0.0, 0.2, game.prism_out_k())) if caught else 90.0) * k_size   # caught: eases down; never fills the screen
	if r < 0.6:
		return
	var c := Vector2(cp.x, cp.y)
	_halo(ci, c, r * 3.0, Color(1.0, 0.8, 1.0, 0.5))
	var a := _t * 2.2
	var top := c + Vector2(0.0, -r * 1.4)
	var bot := c + Vector2(0.0, r * 1.4)
	var eq: Array = []                         # 4 equator points: [screen point, depth (+ = toward you)]
	for k in 4:
		var ak := a + k * PI * 0.5
		eq.append([c + Vector2(cos(ak) * r, 0.0), sin(ak)])
	for pass_i in 2:                           # 0: back facets, 1: front facets
		for k in 4:
			var e0: Array = eq[k]
			var e1: Array = eq[(k + 1) % 4]
			var front := float(e0[1]) + float(e1[1]) > 0.0
			if front != (pass_i == 1):
				continue
			var ct: Color = PRISM_COLS[k]
			var cb: Color = PRISM_COLS[k + 4]
			if not front:
				ct = ct.darkened(0.4)
				cb = cb.darkened(0.4)
			ci.draw_primitive(PackedVector2Array([top, e0[0], e1[0]]), PackedColorArray([ct, ct, ct]), PackedVector2Array())
			ci.draw_primitive(PackedVector2Array([bot, e1[0], e0[0]]), PackedColorArray([cb, cb, cb]), PackedVector2Array())

## THE WARP TRACK (T: "look at sonic heroes special stages"): a half-pipe that bends through the
## vortex. A dark checker FLOOR (the lower arc), rainbow RIM rails, a bright speed bar every 4 rings,
## thin RIBS arching over the open top. Far rings step out (alpha 1 / .75 / .5 / .25) into the sky.
const TRK_STEP := 30.0                    # m between rings (a checker = 60 m: ~6 a second at 370 m/s)
const TRK_SECT := 24                      # sectors round the ring
const TRK_FAR := 1100.0
const TRK_FLOOR := [Color("140a30"), Color("261552")]
const TRK_J0 := 13                        # the floor: sectors 13..22 (195 .. 345 deg)
const TRK_J1 := 23
const TRK_RAIL := 0.07                    # rad: a rail's width (~5.6 m)
func _draw_warp_track(ci: CanvasItem, sg: DfSegment) -> void:
	var rs: float = game.rail_s
	var R := DfSegment.WARP_R
	var rings: Array = []                     # [s, projected points (TRK_SECT + 1)]
	var s := floorf((rs - 45.0) / TRK_STEP) * TRK_STEP
	var send := minf(rs + TRK_FAR, sg.total())
	while s <= send:
		var fr: Array = sg.frame_at(maxf(s, 0.0))
		var c: Vector3 = fr[0]
		var rg: Vector3 = fr[2]
		var pts: Array = []
		for j in TRK_SECT + 1:
			var a := TAU * j / TRK_SECT
			pts.append(project(c + rg * cos(a) * R + Vector3.UP * sin(a) * R))
		var rails: Array = []                                     # the 2 rim rails (a thin strip each)
		for ar in [TAU * TRK_J0 / TRK_SECT, TAU * TRK_J0 / TRK_SECT + TRK_RAIL, TAU * TRK_J1 / TRK_SECT - TRK_RAIL, TAU * TRK_J1 / TRK_SECT]:
			rails.append(project(c + rg * cos(ar) * R * 0.985 + Vector3.UP * sin(ar) * R * 0.985))
		var barp: Array = []                                      # the speed bar's back edge (6 m on)
		if int(floorf(s / TRK_STEP)) % 4 == 0:
			var fb: Array = sg.frame_at(maxf(s + 6.0, 0.0))
			for j in range(TRK_J0, TRK_J1 + 1):
				var ab := TAU * j / TRK_SECT
				barp.append(project((fb[0] as Vector3) + (fb[2] as Vector3) * cos(ab) * R * 0.99 + Vector3.UP * sin(ab) * R * 0.99))
		rings.append([s, pts, rails, barp])
		s += TRK_STEP
	for i in range(rings.size() - 2, -1, -1):             # far -> near
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var d := float(r0[0]) - rs
		var fa := 1.0 if d < 550.0 else (0.75 if d < 750.0 else (0.5 if d < 920.0 else 0.25))
		var ring_i := int(floorf(float(r0[0]) / TRK_STEP))
		var hue: Color = PRISM_COLS[int(floorf(float(r0[0]) / (TRK_STEP * 4.0))) % 6]
		var p0: Array = r0[1]
		var p1: Array = r1[1]
		for j in range(TRK_J0, TRK_J1):                         # the floor: a 2-tone checker
			var qa: Vector3 = p0[j]
			var qb: Vector3 = p0[j + 1]
			var qc: Vector3 = p1[j + 1]
			var qd: Vector3 = p1[j]
			if qa.z <= 1.0 or qb.z <= 1.0 or qc.z <= 1.0 or qd.z <= 1.0:
				continue
			var col: Color = TRK_FLOOR[(ring_i + j) % 2]
			col.a = fa
			_qb_quad(Vector2(qa.x, qa.y), Vector2(qb.x, qb.y), Vector2(qc.x, qc.y), Vector2(qd.x, qd.y), col, col, col, col)
		var rl0: Array = r0[2]
		var rl1: Array = r1[2]
		var bar := ring_i % 4 == 0
		for k in 2:                                               # the rim RAILS: thin, in the band's hue
			var ra: Vector3 = rl0[k * 2]
			var rb: Vector3 = rl0[k * 2 + 1]
			var rc: Vector3 = rl1[k * 2 + 1]
			var rd: Vector3 = rl1[k * 2]
			if ra.z <= 1.0 or rb.z <= 1.0 or rc.z <= 1.0 or rd.z <= 1.0:
				continue
			var rcol := Color(hue.lightened(0.15) if ring_i % 2 == 0 else hue, fa)
			_qb_quad(Vector2(ra.x, ra.y), Vector2(rb.x, rb.y), Vector2(rc.x, rc.y), Vector2(rd.x, rd.y), rcol, rcol, rcol, rcol)
		if bar:                                                   # a thin SPEED BAR across the floor (6 m deep)
			var bp: Array = r0[3]
			for j in range(TRK_J0, TRK_J1):
				var ba: Vector3 = p0[j]
				var bb: Vector3 = p0[j + 1]
				var bc: Vector3 = bp[j - TRK_J0 + 1]
				var bd: Vector3 = bp[j - TRK_J0]
				if ba.z <= 1.0 or bb.z <= 1.0 or bc.z <= 1.0 or bd.z <= 1.0:
					continue
				var bcol := Color(hue.darkened(0.2), fa)
				_qb_quad(Vector2(ba.x, ba.y), Vector2(bb.x, bb.y), Vector2(bc.x, bc.y), Vector2(bd.x, bd.y), bcol, bcol, bcol, bcol)
	_qb_flush(ci)
	for i in range(rings.size() - 1, -1, -1):             # the ribs over the top (every 2nd ring)
		var rr: Array = rings[i]
		if int(floorf(float(rr[0]) / TRK_STEP)) % 2 != 0:
			continue
		var dr := float(rr[0]) - rs
		var fr2 := 0.9 if dr < 550.0 else (0.6 if dr < 800.0 else 0.3)
		var pr: Array = rr[1]
		var arc := PackedVector2Array()
		var zmin := 1e9
		for jj in range(-1, TRK_SECT / 2 + 2):                # -15 deg .. 195 deg: one arc over the top
			var q: Vector3 = pr[(jj + TRK_SECT) % TRK_SECT]
			if q.z <= 1.0:
				arc = PackedVector2Array()
				break
			zmin = minf(zmin, q.z)
			arc.append(Vector2(q.x, q.y))
		if arc.size() >= 2:
			var hue2: Color = PRISM_COLS[int(floorf(float(rr[0]) / (TRK_STEP * 4.0))) % 6]
			ci.draw_polyline(arc, Color(hue2.lightened(0.35), fr2), clampf(focal / zmin * 1.6, 1.0, 6.0))

## A WARP GATE: a spinning disc, solid but for the GAP in its outer ring (bright rims show it).
func _draw_wgate(ci: CanvasItem, g: Dictionary, sg: DfSegment) -> void:
	var fr: Array = sg.frame_at(float(g.s))
	var c: Vector3 = fr[0]
	var rgt: Vector3 = fr[2]
	var cp := project(c)
	if cp.z <= 2.0:
		return
	var fa := step_alpha(_light_fade(cp.z))
	var gapa: float = sg.gate_gap_angle(g)
	var half := float(g.gap) * 0.5
	var n := 24
	var cc := Vector2(cp.x, cp.y)
	var base: Color = sg.theme.stone
	var rim := PackedVector2Array()
	for i in n + 1:
		var a := TAU * i / n
		var q := project(c + rgt * cos(a) * DfSegment.WARP_R + Vector3.UP * sin(a) * DfSegment.WARP_R)
		if q.z <= 1.0:
			return
		rim.append(Vector2(q.x, q.y))
	for i in n:
		var am := TAU * (i + 0.5) / n
		var gap := absf(wrapf(am - gapa, -PI, PI)) < half
		var hot: Color = sg.theme.stone_d                               # a hot magenta striped WALL: it must read as solid
		var col := Color(hot.darkened(0.3 if i % 2 == 0 else 0.55), 0.85 * fa)
		if gap:                                                         # the gap: only the inner hub is solid
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var q0 := project(c + rgt * cos(a0) * DfSegment.WARP_GAP_IN + Vector3.UP * sin(a0) * DfSegment.WARP_GAP_IN)
			var q1 := project(c + rgt * cos(a1) * DfSegment.WARP_GAP_IN + Vector3.UP * sin(a1) * DfSegment.WARP_GAP_IN)
			_qb_quad(cc, Vector2(q0.x, q0.y), Vector2(q1.x, q1.y), Vector2(q1.x, q1.y), col, col, col, col)
		else:
			_qb_quad(cc, rim[i], rim[i + 1], rim[i + 1], col, col, col, col)
	_qb_flush(ci)
	var lw := maxf(1.0, focal / cp.z * 2.5)
	ci.draw_polyline(rim, Color(sg.theme.stone_d, fa), lw)
	for e in [-half, half]:                                             # the gap's edges: bright cyan
		var ea: float = gapa + float(e)
		var qa := project(c + rgt * cos(ea) * DfSegment.WARP_GAP_IN + Vector3.UP * sin(ea) * DfSegment.WARP_GAP_IN)
		var qb := project(c + rgt * cos(ea) * DfSegment.WARP_R + Vector3.UP * sin(ea) * DfSegment.WARP_R)
		if qa.z > 1.0 and qb.z > 1.0:
			ci.draw_line(Vector2(qa.x, qa.y), Vector2(qb.x, qb.y), Color(0.4, 1.0, 1.0, fa), lw * 1.5)

## A stalactite: a rock spike from the ceiling down to its tip (a jagged triangle, outlined).
func _draw_stal(ci: CanvasItem, tip3: Vector3, top3: Vector3, r: float, shake: float, sg: DfSegment) -> void:
	var a := project(tip3)
	var b := project(top3)
	if a.z <= 1.0 or b.z <= 1.0:
		return
	var w := focal / b.z * r
	var jit := Vector2(sin(_t * 70.0) * 2.0, 0.0) * shake
	var tip := Vector2(a.x, a.y) + jit
	var top := Vector2(b.x, b.y) + jit
	var side := (tip - top).orthogonal().normalized() * w
	var fa := _fade(a.z)
	var col: Color = sg.theme.stone
	var dk: Color = sg.theme.stone_d
	ci.draw_primitive(PackedVector2Array([top - side * 1.15, top + side * 1.15, tip]), PackedColorArray([Color(dk, fa), Color(dk, fa), Color(dk, fa)]), PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([top - side, top + side * 0.2, tip]), PackedColorArray([Color(col, fa), Color(col, fa), Color(col, fa)]), PackedVector2Array())
	if shake > 0.0:                                                   # the tell: a hot crack at the root
		ci.draw_line(top - side * 0.6, top + side * 0.6, Color(1.0, 0.55, 0.2, fa), maxf(1.0, w * 0.25))

## A box (city towers, sky bridges): the faces you can see, flat colours, lit window rows.
## lit = 0 none, 1..3 window pattern, -1 = a bridge (a hazard stripe).
func _draw_box(ci: CanvasItem, c: Vector3, ax: Vector3, ay: Vector3, az: Vector3, sg: DfSegment, lit: int) -> void:
	var fa := _fade(project(c).z)
	var base: Color = sg.theme.stone
	var dark: Color = sg.theme.stone_d
	var faces := [[ay, ax, az, base.lightened(0.15)], [-ay, ax, az, dark], [ax, ay, az, base], [-ax, ay, az, base],
		[az, ay, ax, base.darkened(0.25)], [-az, ay, ax, base.darkened(0.25)]]
	for f in faces:
		var n: Vector3 = f[0]
		var fc := c + n
		if (cam_pos - fc).dot(n) <= 0.0:
			continue
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var q := PackedVector2Array()
		var ok := true
		for cs in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var pv := project(fc + u * float(cs[0]) + v * float(cs[1]))
			if pv.z <= 1.0:
				ok = false
				break
			q.append(Vector2(pv.x, pv.y).round())
		if not ok:
			continue
		var col: Color = f[3]
		ci.draw_primitive(q, PackedColorArray([Color(col, fa), Color(col, fa), Color(col, fa), Color(col, fa)]), PackedVector2Array())
		ci.draw_polyline(PackedVector2Array([q[0], q[1], q[2], q[3], q[0]]), Color(dark.darkened(0.4), fa), 1.0)
		if lit == -1 and absf(n.y) < 0.5:                             # a bridge's side: a hazard stripe
			var m0 := project(fc - u * 0.0 - v * 1.0)
			var m1 := project(fc - u * 0.0 + v * 1.0)
			if m0.z > 1.0 and m1.z > 1.0:
				ci.draw_line(Vector2(m0.x, m0.y), Vector2(m1.x, m1.y), Color(1.0, 0.8, 0.25, fa), maxf(1.0, focal / m0.z * 2.0))
		elif lit > 0 and absf(n.y) < 0.5 and project(fc).z < fog_end * 0.55:   # window rows (every ~16 m); PERF: near towers only
			var rows := mini(int(u.length() * 2.0 / 16.0), 14)
			for r in range(1, rows):
				var yy := -1.0 + 2.0 * float(r) / rows
				for k in 3:
					if (r * 7 + k * 3 + lit) % 4 == 0:
						continue
					var x0 := -0.7 + k * 0.5
					var w0 := project(fc + u * yy + v * x0)
					var w1 := project(fc + u * yy + v * (x0 + 0.38))
					if w0.z > 1.0 and w1.z > 1.0:
						ci.draw_line(Vector2(w0.x, w0.y), Vector2(w1.x, w1.y), Color(1.0, 0.85, 0.45, fa * 0.9), maxf(1.0, focal / w0.z * 3.0))

## DEEP SPACE: a ringed planet, far off (bands, a hard ring). Screen-fixed to the world's sky.
func _draw_planet(ci: CanvasItem, sg: DfSegment) -> void:
	var dirp := Vector3(0.55, 0.28, -1.0).normalized()
	var pp := project(cam_pos + dirp * 50000.0)
	if pp.z <= 0.0:
		return
	var c := Vector2(pp.x, pp.y)
	var R := focal * 0.22
	var bands := [Color("4a2f7a"), Color("7a4fb0"), Color("b07ad6"), Color("e8b6ff")]
	for i in 4:
		ci.draw_circle(c + Vector2(-R * 0.08, -R * 0.08) * i, R * (1.0 - i * 0.18), bands[i])
	var ring := PackedVector2Array()
	for k in 33:
		var a := TAU * k / 32.0
		ring.append(c + Vector2(cos(a) * R * 1.7, sin(a) * R * 0.32).rotated(-0.3))
	ci.draw_polyline(ring, Color("ffcf6b"), maxf(1.0, R * 0.06))

## T's SUN: a DOME half buried in the floor (T: "way bigger ... buried in the floor"). Drawn as
## latitude bands (hot core colours, outside in), only the faces that look at you; it sits on the floor.
const SUN_BANDS := [Color("fff1c2"), Color("ffe08a"), Color("ffc83d"), Color("ffa62e"), Color("ff8a1c"), Color("f2662a")]
func _draw_sun(ci: CanvasItem, c3: Vector3, sg: DfSegment) -> void:
	var R := DfSegment.SUN_R
	var fl := 1.0 + 0.02 * sin(_t * 23.0)
	var rings := 6
	var segs := 16
	for i in rings:                                   # i = 0 at the top
		var p0 := PI * 0.5 * (1.0 - float(i) / rings)
		var p1 := PI * 0.5 * (1.0 - float(i + 1) / rings)
		var col: Color = SUN_BANDS[mini(i, SUN_BANDS.size() - 1)]
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			var mid := Vector3(cos((a0 + a1) * 0.5) * cos((p0 + p1) * 0.5), sin((p0 + p1) * 0.5), sin((a0 + a1) * 0.5) * cos((p0 + p1) * 0.5))
			if mid.dot(cam_pos - (c3 + mid * R)) <= 0.0:
				continue
			var q := PackedVector2Array()
			var ok := true
			for v in [[a0, p0], [a1, p0], [a1, p1], [a0, p1]]:
				var dv := Vector3(cos(v[0]) * cos(v[1]), sin(v[1]), sin(v[0]) * cos(v[1]))
				var pv := project(c3 + dv * R * fl)
				if pv.z <= 1.0:
					ok = false
					break
				q.append(Vector2(pv.x, pv.y))
			if ok:
				ci.draw_primitive(q, PackedColorArray([col, col, col, col]), PackedVector2Array())

## A rock chunk of the shell: a jagged dark blob with a hot rim (gone_at >= 0: breaking off).
func _draw_chunk(ci: CanvasItem, c3: Vector3, k: int, gone_at: float) -> void:
	var p := project(c3)
	var R := focal / p.z * DfSegment.SUN_R * 0.42
	var c := Vector2(p.x, p.y)
	var spin := gone_at * 3.0 if gone_at >= 0.0 else 0.0
	var poly := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0 + spin + k
		var rr := R * (0.75 + 0.25 * fmod(float(hash(Vector2i(k, i)) % 100) / 100.0 + 0.3, 1.0))
		poly.append(c + Vector2(cos(a), sin(a)) * rr)
	var al := 1.0 if gone_at < 0.0 else clampf(1.0 - gone_at / 2.0, 0.0, 1.0)
	ci.draw_colored_polygon(poly, Color(0.23, 0.13, 0.1, al))
	poly.append(poly[0])
	ci.draw_polyline(poly, Color(1.0, 0.5, 0.15, al * 0.8), maxf(1.0, R * 0.08))

## T's BIG DRILL (T: "bigger longer driller, thicker metal pipe connector"): a long spiral bit
## biting the dome's top, a collar, and a THICK riveted metal pipe up to the roof.
const DRILL_LEN := 190.0               # m: the bit
const DRILL_R := 62.0                  # m: the bit's base radius
const PIPE_R := 34.0                   # m: the pipe
func _draw_drill(ci: CanvasItem, sg: DfSegment) -> void:
	var tip3: Vector3 = sg.room_c + Vector3.UP * DfSegment.SUN_R * 0.93
	var base3: Vector3 = tip3 + Vector3.UP * DRILL_LEN
	var top3: Vector3 = Vector3(sg.room_c.x, float(sg.theme.get("ceil_room", 700.0)), sg.room_c.z)   # up to the tall roof
	var a := project(tip3)
	var b := project(base3)
	var t := project(top3)
	if a.z <= 1.0 or b.z <= 1.0 or t.z <= 1.0:
		return
	var tip := Vector2(a.x, a.y)
	var bc := Vector2(b.x, b.y)
	var tc := Vector2(t.x, t.y)
	var side := (tip - bc).orthogonal().normalized()
	var bw := focal / b.z * DRILL_R
	var pw := focal / b.z * PIPE_R
	var pwt := focal / t.z * PIPE_R
	# the pipe: dark edges, a mid body, one light stripe (stepped, no gradient), ring bands + rivets
	ci.draw_primitive(PackedVector2Array([tc - side * pwt, tc + side * pwt, bc + side * pw, bc - side * pw]),
		PackedColorArray([Color("2a2f3c"), Color("2a2f3c"), Color("2a2f3c"), Color("2a2f3c")]), PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([tc - side * pwt * 0.8, tc + side * pwt * 0.8, bc + side * pw * 0.8, bc - side * pw * 0.8]),
		PackedColorArray([Color("5b6377"), Color("5b6377"), Color("5b6377"), Color("5b6377")]), PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([tc - side * pwt * 0.35, tc - side * pwt * 0.15, bc - side * pw * 0.15, bc - side * pw * 0.35]),
		PackedColorArray([Color("9aa3b6"), Color("9aa3b6"), Color("9aa3b6"), Color("9aa3b6")]), PackedVector2Array())
	for r in 12:                                                      # ring bands every ~40 m
		var u := float(r) / 12.0
		var m := bc.lerp(tc, u)
		var w := lerpf(pw, pwt, u)
		ci.draw_line(m - side * w * 1.06, m + side * w * 1.06, Color("1e222c"), maxf(1.0, w * 0.12))
		ci.draw_circle(m + side * w * 0.6, maxf(1.0, w * 0.06), Color("c9d0dc"))
	ci.draw_primitive(PackedVector2Array([bc - side * bw * 1.1, bc + side * bw * 1.1, bc + side * bw * 1.1 + (tip - bc) * 0.06, bc - side * bw * 1.1 + (tip - bc) * 0.06]),
		PackedColorArray([Color("3c4256"), Color("3c4256"), Color("3c4256"), Color("3c4256")]), PackedVector2Array())   # the collar
	ci.draw_primitive(PackedVector2Array([bc - side * bw, bc + side * bw, tip]), PackedColorArray([Color("8a93a6"), Color("8a93a6"), Color("c9d0dc")]), PackedVector2Array())
	for i in 7:                                                       # the spiral: bands that run down the bit
		var u := fmod(float(i) / 7.0 + _t * 0.9, 1.0)
		var m := bc.lerp(tip, u)
		var hw := bw * (1.0 - u)
		ci.draw_line(m - side * hw, m + side * hw + (tip - bc) * 0.06, Color("ffc83d"), maxf(1.0, bw * 0.1))
	ci.draw_polyline(PackedVector2Array([bc - side * bw, tip, bc + side * bw]), Color("2a2f3c"), maxf(1.0, bw * 0.06))

## A segment arch: 2 stone pillars + a lintel round the lane (the hallway).
func _queue_arch(list: Array, ar: Dictionary, sg: DfSegment) -> void:
	var pr := project(ar.pos)
	if pr.z <= 4.0 or pr.z > fog_end * 1.05:
		return
	list.append([pr.z, "arch", ar, sg])

func _draw_arch(ci: CanvasItem, ar: Dictionary, sg: DfSegment) -> void:
	var c: Vector3 = ar.pos
	var r: Vector3 = ar.r
	var t: Vector3 = ar.t
	var w: float = ar.w
	var h: float = ar.h
	var T: float = DfSegment.ARCH_T
	var fa := _fade(project(c).z)
	var stone: Color = sg.theme.stone
	var dark: Color = sg.theme.stone_d
	var front := -t * T * 0.5
	# boxes: [x0, x1, y0, y1] in the arch plane
	var boxes := [[-w - T, -w, -h - 80.0, h + T], [w, w + T, -h - 80.0, h + T], [-w - T, w + T, h, h + T]]
	for bx in boxes:
		var q := []
		for v in [[bx[0], bx[2]], [bx[1], bx[2]], [bx[1], bx[3]], [bx[0], bx[3]]]:
			var pv := project(c + front + r * float(v[0]) + Vector3.UP * float(v[1]))
			if pv.z <= 1.0:
				return
			q.append(Vector2(pv.x, pv.y).round())
		ci.draw_colored_polygon(PackedVector2Array(q), Color(stone, fa))
		ci.draw_polyline(PackedVector2Array([q[0], q[1], q[2], q[3], q[0]]), Color(dark, fa), maxf(1.0, focal / project(c).z * 2.0))

func _draw_pool(ci: CanvasItem, isl: Dictionary) -> void:
	var c: Vector3 = isl.pos + Vector3.UP * 1.5
	var R := 17.0
	var rim := PackedVector2Array()
	for k in 20:
		var a := TAU * k / 20.0
		var q := project(c + Vector3(cos(a), 0.0, sin(a)) * R)
		if q.z <= 0.5:
			return
		rim.append(Vector2(q.x, q.y))
	var pc := project(c)
	_fan(ci, Vector2(pc.x, pc.y), rim, Color("3a1260"))     # a fan: a far pool flattens to a line (triangulation failed)
	for arm in 3:
		for band in 3:
			var pts := PackedVector2Array()
			for k in 14:
				var u := k / 13.0
				var a2 := _t * 1.8 + arm * TAU / 3.0 + u * 4.2 + band * 0.18
				var q2 := project(c + Vector3(cos(a2), 0.0, sin(a2)) * R * (1.0 - u) * 0.95)
				pts.append(Vector2(q2.x, q2.y))
			ci.draw_polyline(pts, [Color("7b3fd1"), Color("b06cff"), Color("e3c4ff")][band], maxf(1.0, focal / project(c).z * 1.4))
	var cc := project(c)
	ci.draw_circle(Vector2(cc.x, cc.y), maxf(1.0, focal / cc.z * 2.5), Color("f3e6ff"))

# ------------------------------------------------------------------ asteroid
## The impact shockwave: a white foam ring racing out over the water with an orange fire
## ring inside it and a faint air ring above. Flat on the ground, so it is drawn with the
## ground shadows (under everything).
func _draw_shockwave(ci: CanvasItem) -> void:
	var sh: Dictionary = game.shock
	if sh.is_empty() or not sh.alive:
		return
	var r: float = sh.r
	var c: Vector3 = sh.center
	var k: float = r / float(game.SHOCK_MAX)
	# [radius, width px, color]: the white front, a foam band behind it, the fire ring, the air ring
	var rings := [[r, 4.0, Color(1, 1, 1, 0.95 * (1.0 - k))], [r - 22.0, 3.0, Color(0.8, 0.93, 1.0, 0.7 * (1.0 - k))],
		[r - 50.0, 2.0, Color(0.7, 0.88, 1.0, 0.45 * (1.0 - k))],
		[r * 0.62, 3.0, Color(1.0, 0.55, 0.15, 0.8 * (1.0 - k * 1.6))], [r * 0.9, 2.0, Color(1, 1, 1, 0.3 * (1.0 - k))]]
	for ri in rings.size():
		var rr: float = rings[ri][0]
		var col: Color = rings[ri][2]
		if rr <= 5.0 or col.a <= 0.01:
			continue
		var y := 0.6 if ri != 4 else 70.0           # the last one is the air ring, up in the sky
		var pts := PackedVector2Array()
		var segs := 72
		for s in segs + 1:
			var a := TAU * s / segs
			var p3 := project(c + Vector3(cos(a) * rr, y, sin(a) * rr))
			if p3.z <= 1.0 or p3.z > fog_end * 1.1:
				if pts.size() > 1:
					ci.draw_polyline(pts, col, float(rings[ri][1]))
				pts = PackedVector2Array()
				continue
			pts.append(Vector2(p3.x, p3.y))
		if pts.size() > 1:
			ci.draw_polyline(pts, col, float(rings[ri][1]))

## As the rock comes in, its glow lights the whole scene orange (stronger at the end).
func _draw_asteroid_tint(ci: CanvasItem) -> void:
	var w: DfWeather = game.weather
	if not w.asteroid_active:
		return
	var k := clampf(w.asteroid_t / w.asteroid_time, 0.0, 1.0)
	var a := 0.2 * k * k * k * (0.9 + 0.1 * sin(_t * 17.0))
	ci.draw_rect(Rect2(Vector2(-view_size.x, -view_size.y), view_size * 3.0), Color(1.0, 0.42, 0.1, a))
const ASTEROID_SCALE := 4.0          # the rock: ~300 m across, the size of its crater (was ~75 m)
const STREAK_LEN := 3600.0           # m of burning trail behind it (a long line across the sky)

## The burning streak: from the rock back along its path. Hot white-yellow at the rock,
## orange, red, then grey smoke that fades out. Ignores fog, so you see it from the
## start of the countdown. Drawn just behind the rock.
func _queue_asteroid_streak(list: Array) -> void:
	var w: DfWeather = game.weather
	var ap := w.asteroid_position()
	# full length from the first second (it has been burning on its way in), a bit longer
	# as it speeds up
	var back := (w.asteroid_start() - w.asteroid_target).normalized()
	var bl := STREAK_LEN * (0.7 + 0.3 * clampf(w.asteroid_t / w.asteroid_time, 0.0, 1.0))
	var pr := project(ap)
	if pr.z <= 1.0:
		return
	var pts: Array = []
	for k in 13:
		var u := float(k) / 12.0
		var p3 := project(ap + back * bl * u * u)     # denser near the rock
		if p3.z <= 1.0:
			break
		pts.append([Vector2(p3.x, p3.y), p3.z, u])
	if pts.size() < 2:
		return
	list.append([pr.z + 2.0, "streak", pts])

func _draw_asteroid_streak(ci: CanvasItem, pts: Array) -> void:
	var rock_r := 9.3 * DfWeather.asteroid_sprites.m_per_px * ASTEROID_SCALE   # m
	var cols := [Color(1.0, 0.98, 0.85), Color("ffd04a"), Color("ff7a1a"), Color("d8321e"), Color(0.32, 0.26, 0.26)]
	for k in range(pts.size() - 1, 0, -1):          # tail first, so the hot head sits on top
		var a: Array = pts[k - 1]
		var b: Array = pts[k]
		var u: float = a[2]
		var wpx := maxf(1.0, rock_r * 1.6 * (1.0 - u * 0.55) * focal / float(a[1]))
		var ci_f := u * (cols.size() - 1)
		var c: Color = (cols[int(ci_f)] as Color).lerp(cols[mini(int(ci_f) + 1, cols.size() - 1)], fmod(ci_f, 1.0))
		c.a = (1.0 - u) * (0.95 if u < 0.5 else 0.7)
		ci.draw_line(a[0], b[0], Color(c, c.a * 0.35), wpx * 1.8)     # glow
		ci.draw_line(a[0], b[0], c, wpx)
		if u < 0.35:
			ci.draw_line(a[0], b[0], Color(1, 1, 0.9, (0.35 - u) * 2.0), maxf(1.0, wpx * 0.35))   # white-hot core
	# the rock burns: an orange glow around it that flickers
	var h: Array = pts[0]
	var hr := rock_r * focal / float(h[1])
	var fl := 0.85 + 0.15 * sin(_t * 23.0)
	ci.draw_circle(h[0], hr * 1.55 * fl, Color(1.0, 0.45, 0.1, 0.22))
	ci.draw_circle(h[0], hr * 1.25 * fl, Color(1.0, 0.7, 0.25, 0.25))

# ------------------------------------------------------------------ replay clouds
# T: "Clouds need to be obscured or translucent in replays". In a replay every cloud is
# translucent; a cloud IN FRONT of the action that overlaps it on screen goes nearly clear
# around it (a soft window, so it reads as glass, not a hole).
var _rp_pts: Array = []        # [Vector2 screen pos, depth] of the victim, the attacker, the KO

func _replay_focus() -> void:
	_rp_pts.clear()
	if game.state != "replay":
		return
	var pts: Array = [game.replay.victim_pos(game), game.replay.attacker_pos(game), game.replay.ko.get("pos", Vector3.ZERO)]
	if game.boss != null:
		pts.append(game.boss.hit_center())
	for p in pts:
		var q := project(p)
		if q.z > 1.0:
			_rp_pts.append([Vector2(q.x, q.y), q.z])

## Replays: a sea stack / the volcano standing IN FRONT of the action and covering it on
## screen is ghosted to 30% (soft edge); everything else stays solid. Live play: always 1.
func _replay_occluder_alpha(base: Vector3, height_m: float, width_m: float) -> float:
	if game.state != "replay" or _rp_pts.is_empty():
		return 1.0
	var c := project(base + Vector3.UP * height_m * 0.5)
	if c.z <= 1.0:
		return 1.0
	var half := Vector2(width_m, height_m) * 0.5 * focal / c.z
	var a := 1.0
	for f in _rp_pts:
		if c.z < float(f[1]):
			var dn := ((f[0] as Vector2) - Vector2(c.x, c.y)) / half.max(Vector2.ONE)
			a = minf(a, lerpf(0.3, 1.0, smoothstep(0.7, 1.3, maxf(absf(dn.x), absf(dn.y)))))
	return a

func _replay_cloud_alpha(at: Vector2, depth: float, sz: Vector2) -> float:
	var a := 0.45
	var front := false
	var clear := 1.0
	for f in _rp_pts:
		if depth < float(f[1]):
			front = true
			# how far the action is from the cloud's center, in cloud half-sizes
			var dn := ((f[0] as Vector2) - at) / (sz * 0.5).max(Vector2.ONE)
			clear = minf(clear, smoothstep(0.35, 1.15, dn.length()))
	if not front:
		return 0.6                 # behind the action: scenery
	return lerpf(0.12, a, clear)

func _fade(depth: float) -> float:
	return 1.0 - smoothstep(fog_end * 0.55, fog_end, depth)

## Fade for light sources: they pierce fog and only drop out far beyond it.
func _light_fade(depth: float) -> float:
	return 1.0 - smoothstep(light_end * 0.7, light_end, depth)

## Fog scatter round a light: two soft discs, stronger in thick fog and at night.
func _halo(ci: CanvasItem, c2: Vector2, r: float, col: Color) -> void:
	var k := fog_k * (0.6 + 0.6 * koi_dark())
	if k <= 0.03 or r < 0.5:
		return
	var c := col
	c.a = col.a * 0.16 * k
	ci.draw_circle(c2, minf(r * 2.6, 260.0), c)
	c.a = col.a * 0.22 * k
	ci.draw_circle(c2, minf(r * 1.5, 180.0), c)

## The sprite NEAR CLIP: a jet passing the lens would fill the screen as giant pixels, so a
## sprite at depth z with more than 6 screen px per source px is not drawn (the title's cine
## shots keep DfGame.CINE_MIN away for this; shell_test checks every montage clip with it).
func near_clipped(s: DfSprites, z: float, scale_mult := 1.0) -> bool:
	return z < 5.0 or (focal / z * s.m_per_px * scale_mult > 6.0 and s.m_per_px < 3.0)

## Queue one sprite. yaw = object heading. bank = extra screen rotation (jets).
## sky = true: ignores fog (the asteroid burns through it and is seen from far away).
func _queue_sprite(list: Array, s: DfSprites, pos: Vector3, yaw: float, scale_mult := 1.0, bank := 0.0, mod := Color.WHITE, att: Variant = null, sky := false, pin_h := 0.0) -> void:
	var pr := project(pos)
	if pr.z <= 0.0 or (pr.z > fog_end * 1.05 and not sky):
		return
	var k: float = focal / pr.z * s.m_per_px * scale_mult
	if near_clipped(s, pr.z, scale_mult):
		return
	if not on_screen(Vector2(pr.x, pr.y), 70.0 * k + 8.0):
		return
	var c := mod
	if not sky:
		c.a *= _fade(pr.z)
	if att != null:     # full attitude (jets): pick the frame in the jet's own frame, then turn it
		var b: Basis = att
		var v := (b.inverse() * (cam_pos - pos)).normalized()
		var rel2 := atan2(v.x, v.z)
		var el2 := asin(clampf(v.y, -1.0, 1.0))
		var fr2: Dictionary = s.frame_for(rel2, el2)
		list.append([pr.z, "sprite", s, fr2, Vector2(pr.x, pr.y), k, _frame_turn(b, v) - _screen_roll, c])
		return
	var d_local := (cam_pos - pos).rotated(Vector3.UP, -yaw)
	var rel := atan2(d_local.x, d_local.z)
	var el := asin(clampf(d_local.y / maxf(d_local.length(), 0.001), -1.0, 1.0))
	var fr: Dictionary = s.frame_for(rel, el)
	if pin_h > 0.0:          # pos is the slice pin_h above the origin: move the anchor up to it
		fr = {"rect": fr.rect, "anchor": fr.anchor - Vector2(0.0, pin_h * cos(s.elev_for(el)))}
	list.append([pr.z, "sprite", s, fr, Vector2(pr.x, pr.y), k, bank * cos(rel), c])

## Screen rotation for a baked frame of an object with attitude b, seen along v (object ->
## camera, in the object's frame). Frames were baked with a level camera (its right axis
## horizontal in the model), so the only thing left is a turn about the view axis: match
## where one model axis (the canopy, or the nose when seen from above/below) points on
## the baked image vs on the real screen.
func _frame_turn(b: Basis, v: Vector3) -> float:
	var a := Vector3.UP if absf(v.y) < 0.8 else Vector3(0, 0, -1)
	var br := Vector3.UP.cross(v).normalized()
	var bu := v.cross(br)
	var ang_exp := atan2(a.dot(br), a.dot(bu))
	var aw := b * a
	var ang_act := atan2(aw.dot(cam_right), aw.dot(cam_up))
	return ang_act - ang_exp

func _draw_units() -> void:
	if game == null or game.world == null:
		return
	var ci := _units
	var world: DfWorld = game.world
	var weather: DfWeather = game.weather
	var list: Array = []
	var pt := DfProf.t0()
	# ground shadows (drawn first, they lie on the floor)
	var jets: Array = []
	for e in game.enemies:
		if e.alive:
			jets.append(e)
	if game.player.visible:
		jets.append(game.player)
	for al in game.allies:                       # beaten aces flying with you
		if al.alive:
			jets.append(al)
	for j in jets:
		var g := world.ground_y(j.position)
		if j.position.y - g < 260.0:
			_ground_disc(ci, Vector3(j.position.x, g + 0.3, j.position.z), 7.0, Color(DfPal.SHADOW, 0.45))
	_draw_shockwave(ci)
	if weather.asteroid_active:
		var ap := weather.asteroid_position()
		var grow := clampf(weather.asteroid_t / weather.asteroid_time, 0.0, 1.0)
		_ground_disc(ci, Vector3(ap.x, 0.3, ap.z), lerpf(40.0, 220.0, grow), Color(DfPal.SHADOW, 0.25 + 0.35 * grow))
	DfProf.add("shadows", pt)
	pt = DfProf.t0()
	# scenery
	var vp: Dictionary = world.volcano
	_replay_focus()
	var amb: Color = game.weather.cur.get("ambient", Color.WHITE)     # scenery takes the weather's daylight
	_queue_sprite(list, spr.volcano, vp.pos, 0.0, 1.0, 0.0, Color(amb, _replay_occluder_alpha(vp.pos, 190.0, 340.0)))
	var md: Dictionary = world.mound                                   # slice 16w: the hatch mound + egg
	_queue_sprite(list, spr.mound, md.pos, 0.0, 1.0, 0.0, amb)
	if game.queen == null and not game.queen_done:
		var eg := 1.0 + 0.35 * maxf(0.0, sin(_t * 3.0))                  # the egg pulses (hard 2 levels)
		_queue_sprite(list, spr.egg, md.pos + Vector3.UP * float(md.height), 0.0, 1.0, 0.0, Color(eg, 1.0, eg) * amb)
	var sg: DfSegment = game.seg if game.rail_on else null
	for isl in (sg.isles if sg != null else world.sky_islands):     # slice 16z sky isles (or the segment's)
		_queue_isle(list, isl, amb)
	if sg != null:                                                    # the segment's hallway: arches + rocks
		for ar in sg.arches:
			_queue_arch(list, ar, sg)
		for rk in sg.rocks:
			if sg.zone == 2:
				_queue_isle3d(list, rk.pos + Vector3.UP * float(rk.r) * 0.35, float(rk.r) * 1.3, float(rk.r) * 1.5, "plain", float(rk.r), amb)
			else:                                                   # cave boulders / space rocks
				_queue_sprite(list, DfWeather.rock_sprites(), rk.pos, float(rk.r) + _t * 0.2, float(rk.r) / (9.3 * DfWeather.asteroid_sprites.m_per_px), 0.0, amb * (Color(0.75, 0.6, 0.55) if sg.zone == 0 else Color(0.85, 0.85, 1.0)))
		_queue_segment_props(list, sg, amb)
		if not sg.finale and game.prism_out_t < 0.0:                 # (not during the prism catch)
			var ex: Array = sg.exit_gate()                              # the finish line: an EXIT hex gate
			var xp := project(ex[0])
			if xp.z > 1.0 and xp.z < fog_end * 1.1:                     # only near the end (space showed it from the start)
				list.append([xp.z, "gate", ex[0], -(ex[1] as Vector3), true, "EXIT", game.RAIL_BOX.x + 25.0])   # covers the whole lane
	else:                                                             # a HEX GATE per zone (the label: its level)
		var rbc: Vector3 = game.rainbow_center()                  # 1.0 item 4: the RAINBOW GATE (sealed or open)
		var rbp := project(rbc)
		if rbp.z > 1.0 and rbp.z < light_end * 2.0:
			list.append([rbp.z, "rainbow", rbc, game.rainbow_normal()])
		_chunk_t.clear()
		var gpts: Dictionary = game.gate_points()
		for gz in gpts:
			var gp := project(gpts[gz])
			if gp.z > 1.0 and gp.z < light_end * 1.5:
				var gbase := NAN
				if gz != DfWorld.SKY_ZONE:                           # a stone PLINTH on the ground under the gate
					var gg: Vector3 = gpts[gz]
					gbase = maxf(world.ground_y(gg), 0.0)
					_queue_sprite(list, spr.portal_plinth, Vector3(gg.x, gbase, gg.z), 0.0, 1.0, 0.0, amb)
				list.append([gp.z, "gate", gpts[gz], game.gate_normal(gz), game.gate_open(gz), String(DfSegment.THEMES.get(gz, {}).get("name", "PORTAL")), 0.0, gbase])
	if not world.fortress.is_empty() and not game.mill_done:          # THE MILLSTONE: sails + core
		var sc2: Vector3 = game.mill_sail_center()
		var nrm: Vector3 = game.mill_normal()
		var have: bool = game.mill != null
		for k in 4:
			if have and float(game.mill_st.sails[k]) <= 0.0:
				continue
			var hub: Vector3 = game.mill_hub(k) if have else _mill_idle_hub(k, sc2, nrm)
			var arm: Vector3 = hub - sc2
			var side: Vector3 = arm.cross(nrm).normalized() * 16.0
			var q := [sc2 + arm * 0.22, hub, hub + side, sc2 + arm * 0.22 + side]
			var pq: Array = []
			var ok := true
			for v in q:
				var pv := project(v)
				if pv.z <= 2.0:
					ok = false
				pq.append(pv)
			if ok and pq[0].z < fog_end:
				list.append([(pq[0].z + pq[1].z) * 0.5, "sail", pq, project(hub)])
		var cpp := project(game.mill_core() if have else world.fortress.pos - Vector3.UP * world.fortress.depth * 0.55)
		if cpp.z > 1.0 and cpp.z < light_end:
			list.append([cpp.z, "core", cpp, have and game.mill_sails_up() == 0])
		if have and float(game.mill_st.gusting) > 0.0:               # GUST: wind streaks off the sails
			for k in 14:
				var u := fmod(_t * 0.8 + k * 0.071, 1.0)
				var off := Vector3(sin(k * 7.3), sin(k * 3.1) * 0.6, cos(k * 5.7)) * 60.0
				var g0 := project(sc2 + off + nrm * (60.0 + u * 500.0))
				var g1 := project(sc2 + off + nrm * (100.0 + u * 500.0))
				if g0.z > 1.0 and g1.z > 1.0:
					list.append([g0.z, "gust", g0, g1])
	for br in world.bridges:
		for k in 8:
			var u0 := k / 8.0
			var u1 := (k + 1) / 8.0
			var a3: Vector3 = (br[0] as Vector3).lerp(br[1], u0) + Vector3.DOWN * 8.0 * sin(PI * u0)
			var b3: Vector3 = (br[0] as Vector3).lerp(br[1], u1) + Vector3.DOWN * 8.0 * sin(PI * u1)
			var pa := project(a3)
			var pb := project(b3)
			if pa.z > 2.0 and pb.z > 2.0 and pa.z < fog_end:
				list.append([(pa.z + pb.z) * 0.5, "bridge", pa, pb, a3.distance_to(b3)])
	for ln in world.lanterns:
		var lp := project(ln)
		if lp.z > 1.0 and lp.z < light_end:
			list.append([lp.z, "lantern", lp])
	for s in game.ships:                                               # sniper sight lines
		if s.alive and s.get("kind", "") == "sniper" and float(s.get("aim", 0.0)) > 0.0 and float(s.cd) > 0.0:
			# a thin red beam (1.2 m, clipped at the near plane) instead of a 1 px flicker
			_queue_beam(list, "sight", s.pos + Vector3.UP * 10.0, game.player.position, 4, 1.2, 1.2, Vector3.RIGHT, null)
	if game.queen != null and (game.queen_firing() or game.queen_charging()):
		var chg: bool = game.queen_charging()
		for m in game.queen_mouths():
			var a3: Vector3 = m[0]
			var d3: Vector3 = m[1]
			# the slab the rules use (DfGame._queen_beam_hits): QUEEN_BEAM_W across, QUEEN_BEAM_H up
			_queue_beam(list, "qbeam", a3, a3 + d3 * game.QUEEN_BEAM_LEN, 16, game.QUEEN_BEAM_W, game.QUEEN_BEAM_H,
				d3.cross(Vector3.UP), chg)
	if game.lance_t > 0.0:                                 # T's LANCE card: a huge straight beam off your nose
		var lnl: Array = game.lance_line()
		_queue_beam(list, "lance", lnl[0], lnl[1], 16, DfCards.LANCE_R, DfCards.LANCE_R, game.player.right(), game.lance_t / DfCards.LANCE_T)
	if game.lock.on:                                       # LOCK-ON SWEEP: the beam off the nose + its afterimages (the swept fan)
		var svp: Vector3 = game.visor_pos()
		var str_: Array = game.lock.trail
		for k in str_.size():
			_queue_beam(list, "sweep", svp, svp + (str_[k] as Vector3) * SWEEP_LEN, 6, 0.3, 0.3, game.player.right(), k)
	if game.flare_t > 0.0:                                 # FLARES: a "?" over each fooled enemy
		for fe in game.enemies:
			if fe.alive and game.flared(fe):
				var fq := project(fe.position + Vector3.UP * 12.0)
				if fq.z > 2.0 and fq.z < light_end:
					list.append([fq.z - 1.0, "qmark", fq])
	# slice 16t: 4x map = 4x scenery. Only grid cells inside the fog and not behind the camera.
	var cf := Vector2(cam_fwd.x, cam_fwd.z)
	var reach := fog_end * 1.05 + DfWorld.CELL * 0.75
	var c0 := DfWorld.cell_of(cam_pos - Vector3(reach, 0.0, reach))
	var c1 := DfWorld.cell_of(cam_pos + Vector3(reach, 0.0, reach))
	var n_cells := 0
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var cl: Variant = world.cells.get(Vector2i(cx, cz))
			if cl == null:
				continue
			var cc := Vector2((cx + 0.5) * DfWorld.CELL - cam_pos.x, (cz + 0.5) * DfWorld.CELL - cam_pos.z)
			if cc.length() > reach or (cf.length() > 0.2 and cc.dot(cf.normalized()) < -DfWorld.CELL * 0.75 and cam_fwd.y > -0.6):
				continue
			n_cells += 1
			for i in cl.spires:
				var sp: Dictionary = world.spires[i]
				if sp.alive:
					var sps: DfSprites = spr.alien_spire if sp.get("alien", false) else (spr.spire_rock if posmod(int(sp.pos.z), 2) == 0 else spr.spire)
					_queue_sprite(list, sps, sp.pos, float(int(sp.pos.x) % 8), sp.height / (80.0 if sp.get("alien", false) else 70.0), 0.0,
						Color(amb, _replay_occluder_alpha(sp.pos, sp.height, sp.height * 0.5)))
			for i in cl.palms:
				var p: Dictionary = world.palms[i]
				if p.alive:
					_queue_sprite(list, spr.palm_lean if posmod(int(p.pos.x * 7.0 + p.pos.z * 13.0), 5) < 2 else spr.palm, p.pos, float(p.get("yaw", float(int(p.pos.z) % 8))), 1.0, 0.0, amb)
	DfProf.val("n_cells", n_cells)
	for s in game.ships:
		if s.alive:
			var gk: String = s.get("kind", "ship")
			if gk == "ship":
				_queue_sprite(list, spr.ship, s.pos + Vector3(0, sin(s.bob * 1.3) * 0.8, 0), s.yaw)
			else:                      # alien ground units: aim (yaw) at the player; flash when hit
				var gm := Color(2.2, 2.2, 2.2) if float(s.get("flash", 0.0)) > 0.0 else amb
				_queue_sprite(list, spr[gk], s.pos, s.yaw, 1.0, 0.0, gm)
	# ring courses (DfRings): big moving rings; the next one is gold and twinkles hardest
	var rg: DfRings = game.rings
	if rg.active():
		_gem_items.clear()
		for i in rg.rings.size():
			var r: Dictionary = rg.rings[i]
			if r.passed and float(r.pop) <= 0.0:
				continue
			var n: Vector3 = r.normal
			var upv := Vector3.UP if absf(n.y) < 0.9 else rg.axis
			var att := Basis.looking_at(n, upv)
			if not r.passed:
				var is_next: bool = i == rg.next
				var mod := Color(1.4, 1.25, 0.7) if is_next else Color(1.0, 0.95, 0.9, 0.6)
				mod = mod * (1.0 + 0.15 * sin(_t * 6.0 + i))
				if RING_GEM:
					_queue_ring_gems(list, r, i, is_next, att)
				else:
					_queue_sprite(list, spr.ring, r.pos, 0.0, DfRings.RING_SCALE, 0.0, mod, att)
			var rp := project(r.pos)
			if rp.z > 0.5 and rp.z < light_end:
				list.append([rp.z - 0.5, "twinkle", r, rp, i == rg.next])
		if RING_GEM:
			_mark_gem_overlaps()
	DfProf.add("scenery", pt)
	pt = DfProf.t0()
	var glow_e: Variant = null
	var glow_set: Array = []
	if game.laser_ready() and game.laser_target != null and game.laser_target.has("e"):
		glow_e = game.laser_target.e
	if game.cyan_laser:
		for t in game.chain_preview:
			if t.has("e"):
				glow_set.append(t.e)
	for j in jets:
		var mod := Color.WHITE
		if j.is_ally:
			mod = Color(0.7, 1.25, 1.45)                # an ALLY: cyan
		elif not j.ace.is_empty():
			mod = Color(1.4, 1.15, 0.5)                 # a NEMESIS ACE: gold
		if j.kind != "player" and j.last_hit_by_player < 0.08:
			mod = Color(2.2, 2.2, 2.2)
		if glow_set.has(j):
			mod = Color(0.75, 1.5, 1.9)            # will chain: blue
			var gp := project(j.position)
			if gp.z > 0.0:
				list.append([gp.z + 0.5, "glow", gp, true])
		elif j == glow_e:
			mod = Color(1.6, 0.7, 0.7)
			var gp := project(j.position)
			if gp.z > 0.0:
				list.append([gp.z + 0.5, "glow", gp, false])
		if j.kind == "millstone":             # drawn as sails + core (an invisible plane: no jet sprite, no live bake)
			continue
		if j.kind == "dragon":                # T's snake dragon: drawn in parts
			_queue_dragon(list)
			continue
		_queue_sprite(list, j.sprites(), j.position, j.yaw, 1.0, 0.0, mod, j.vis_basis())
		if j.kind == "boss":
			_queue_boss(list, j)
	var pl: DfPlane = game.player
	for g in ghosts:                                 # afterimages: cyan, 50 % -> 0 in steps
		_queue_sprite(list, pl.sprites(), g.pos, 0.0, 1.0, 0.0, Color(0.6, 1.15, 1.35, 0.4 * (1.0 - float(g.t) / GHOST_LIFE)), g.basis)
	if pl.visible and pl.alive and game.state != "crash":
		var nz := project(pl.position - pl.forward() * NOZZLE_BACK + pl.up() * 0.4)
		if nz.z > 0.5:
			list.append([nz.z, "flame", pl])
		if game.muzzle_t > 0.0:
			var mz := project(pl.position + pl.forward() * 9.5)
			if mz.z > 0.5:
				list.append([mz.z, "muzzle", mz])
	for sk in sparks:
		var a := project(sk.pos)
		if a.z > 0.5 and a.z < light_end:
			list.append([a.z, "spark", sk, a])
	_queue_trails(list)
	# beam drawn just behind the player's jet: it leaves the nose, which the jet hides from the chase cam
	var pz := project(game.player.position).z
	for b in game.lasers:
		list.append([pz + 0.5 if pz > 0.0 else 0.01, "laser", b])
	for z in game.zaps:             # cyan chain arcs + lightning strikes (lights: they cut fog)
		var zb := project(z.b)
		var za := project(z.a)
		var zd := zb.z if zb.z > 0.0 else za.z
		if zd > 0.5 and zd < light_end:
			list.append([zd - 1.0, "zap", z])
	if game.laser_burst_t > 0.0:     # the burst sits ON TOP of the jet: it comes out of the visor
		var vz := project(game.visor_pos())
		if vz.z > 0.5:
			list.append([maxf(0.02, pz - 0.5), "burst", vz])
	if weather.asteroid_active:
		_queue_sprite(list, DfWeather.asteroid_sprites, weather.asteroid_position(), weather.asteroid_t * 0.8, ASTEROID_SCALE, 0.0, Color.WHITE, null, true)
		_queue_asteroid_streak(list)
	for d in game.debris:            # burning rocks thrown out of the crater
		_queue_sprite(list, DfWeather.rock_sprites(), d.pos, d.spin, d.size)
		var tr: PackedVector3Array = d.trail
		for k in tr.size() - 1:
			var a := project(tr[k])
			var b := project(tr[k + 1])
			if a.z > 2.0 and b.z > 2.0 and a.z < light_end:
				var u := float(k) / 7.0
				var c := Color("ffd04a").lerp(Color("d8321e"), u)
				c.a = (1.0 - u) * 0.9 * _light_fade(a.z)
				list.append([a.z + 0.5, "trail", Vector2(a.x, a.y), Vector2(b.x, b.y), c, clampf(focal / a.z * float(d.size) * 40.0, 2.0, 7.0)])
	for c in clouds:
		var pr := project(c.pos)
		if pr.z > 0.0 and pr.z < fog_end:
			list.append([pr.z, "cloud", c, pr])
	for pr in game.projectiles:
		var a := project(pr.p)
		if a.z > 0.0 and a.z < light_end:
			list.append([a.z, "proj", pr, a])
	for bl in game.fx.blasts:
		if float(bl.t) < 0.0:
			continue
		var a := project(bl.pos)
		if a.z > 1.0 and a.z < light_end:
			list.append([a.z, "blast", bl, a])
	for f in game.fx.puffs:
		var a := project(f.pos)
		if a.z > 0.0 and a.z < fog_end:
			list.append([a.z, "puff", f, a])
	DfProf.add("jets+fx", pt)
	DfProf.val("n_items", list.size())
	pt = DfProf.t0()
	# PERF (T 2026-12-01: "fix performance"): a native sort of packed keys, not sort_custom with a
	# script lambda (1000 items cost ~2 ms). key = depth (1/16 m) x 65536 + index; draw far first.
	var nl := list.size()
	var keys := PackedFloat64Array()
	keys.resize(nl)
	for i in nl:
		keys[i] = floorf(clampf(float(list[i][0]), 0.0, 1.0e6) * 16.0) * 65536.0 + i
	keys.sort()
	DfProf.add("sort", pt)
	pt = DfProf.t0()
	for ki in range(nl - 1, -1, -1):
		var it: Array = list[int(fposmod(keys[ki], 65536.0))]
		match it[1]:
			"sprite":
				_draw_sprite(ci, it[2], it[3], it[4], it[5], it[6], it[7])
			"cloud":
				var c: Dictionary = it[2]
				var a: Vector3 = it[3]
				var tex: ImageTexture = cloud_tex[c.img]
				var k: float = focal / a.z * c.size
				var sz := tex.get_size() * k
				var col := Color(1, 1, 1, _fade(a.z) * 0.95)
				if game.state == "replay":
					col.a *= _replay_cloud_alpha(Vector2(a.x, a.y), a.z, sz)
				ci.draw_set_transform(Vector2(a.x, a.y).round(), _screen_roll, Vector2.ONE)
				ci.draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, col)
				ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			"proj":
				_draw_projectile(ci, it[2], it[3])
			"blast":
				var bl: Dictionary = it[2]
				var bt: Texture2D = blast_texs.get(bl.get("kind", "fire"), blast_tex)
				if bt != null:
					var a: Vector3 = it[3]
					var c2 := Vector2(a.x, a.y)
					var k01 := float(bl.t) / float(bl.life)
					if bl.get("ring", false):     # laser kill: a shock ring races out first (red, or blue for the beam)
						var blue: bool = bl.get("kind", "") == "beam"
						var rr := focal / a.z * 26.0 * float(bl.size) * sqrt(k01)
						ci.draw_arc(c2, minf(rr, 400.0), 0.0, TAU, 32, (Color(0.2, 0.65, 1.0) if blue else Color(1.0, 0.12, 0.3)) * Color(1, 1, 1, (1.0 - k01) * _light_fade(a.z)), 2.0)
						ci.draw_arc(c2, minf(rr * 0.8, 320.0), 0.0, TAU, 32, (Color(0.8, 0.97, 1.0) if blue else Color(1.0, 0.75, 0.8)) * Color(1, 1, 1, (1.0 - k01) * 0.6 * _light_fade(a.z)), 1.0)
					var fs: float = bt.get_height()
					var fi := clampi(int(k01 * BLAST_FRAMES), 0, BLAST_FRAMES - 1)
					var px := minf(roundf(focal / a.z * 18.0 * float(bl.size)), 300.0)
					var lf := _light_fade(a.z)
					var hot := 1.0 - k01                       # the fireball is brightest early
					var bk: String = bl.get("kind", "fire")
					_halo(ci, c2, px * 0.55, Color(1.0, 0.35, 0.3, hot * lf) if bk == "laser" else (Color(0.3, 0.7, 1.0, hot * lf) if bk == "beam" else Color(1.0, 0.6, 0.2, hot * lf)))
					var col := Color(1, 1, 1, lf)
					ci.draw_texture_rect_region(bt, Rect2((c2 - Vector2(px, px) * 0.5).round(), Vector2(px, px)), Rect2(fi * fs, 0, fs, fs), col)
			"streak":
				_draw_asteroid_streak(ci, it[2])
			"rotor":
				_draw_rotor(ci, it[2], it[3])
			"bossglow":
				_draw_boss_glow(ci, it[2], it[3], it[4])
			"bosslock":
				_draw_boss_lock(ci, it[2], it[3])
			"bossbeam":
				_draw_boss_beam(ci, it[2], it[3], it[4])
			"navlight":
				_draw_navlight(ci, it[2], it[3])
			"trail":
				ci.draw_line(it[2], it[3], it[4], it[5])
			"trail2":
				ci.draw_polyline_colors(it[2], it[3], it[4])
			"qbeam":
				_draw_queen_beam(ci, it[2], it[3], it[6], it[4], it[5])
			"pool":
				_draw_pool(ci, it[2])
			"dseg":
				_draw_dragon_seg(ci, it[2], it[3])
			"dbeam":
				_draw_dragon_beam(ci)
			"dbeam2":
				_draw_beam_piece(ci, it[2], it[3], it[4], it[5], [[1.2, Color(DfDragon.BEAM, 0.3)], [1.0, Color(DfDragon.BEAM, 0.8)],
					[0.5, Color(DfDragon.BEAM.lightened(0.45), 0.95)], [0.2, Color(0.93, 1.0, 0.9, 1.0)]], _light_fade(it[2].z), false)
			"darm":
				_draw_dragon_arm(ci)
			"rainbow":
				_draw_rainbow(ci, it[2], it[3])
			"gate":
				_draw_gate(ci, it[2], it[3], it[4], it[5] if it.size() > 5 else "PORTAL", it[6] if it.size() > 6 else 0.0, it[7] if it.size() > 7 else NAN)
			"arch":
				_draw_arch(ci, it[2], it[3])
			"stal":
				_draw_stal(ci, it[2], it[3], it[4], it[5], it[6])
			"wgate":
				_draw_wgate(ci, it[2], it[3])
			"orb":                                                     # a warp orb: cyan (gauge) / gold (score)
				var oq2: Vector3 = it[2]
				var orr := clampf(focal / oq2.z * 3.0, 1.5, 18.0)
				var occ := Color("ffc83d") if it[3] else Color("39c8ff")
				ci.draw_circle(Vector2(oq2.x, oq2.y), orr + 1.0, Color("1a0f3a"))
				ci.draw_circle(Vector2(oq2.x, oq2.y), orr, occ)
				ci.draw_circle(Vector2(oq2.x, oq2.y) - Vector2(orr, orr) * 0.3, orr * 0.35, Color("f4ffe0"))
			"snag":                                                    # a snag: a dark spiked mine
				var sq2: Vector3 = it[2]
				var srr := clampf(focal / sq2.z * 6.0, 2.0, 40.0)
				var sc2 := Vector2(sq2.x, sq2.y)
				var spk := PackedVector2Array()
				for k8 in 16:
					var a8 := TAU * k8 / 16.0 + _t * 1.5
					spk.append(sc2 + Vector2(cos(a8), sin(a8)) * srr * (1.0 if k8 % 2 == 0 else 0.55))
				_fan(ci, sc2, spk, Color("2a1430"))
				ci.draw_circle(sc2, srr * 0.3, Color("ff3c6a"))
			"prism":
				_draw_prism(ci, it[2], it[3], it[4])
			"pspark":
				_draw_spark(ci, it[2], it[3])
			"pop":                                                     # a white ring that grows and steps out
				var pk: float = it[3]
				var pq3: Vector3 = it[2]
				var prr := roundf(focal / pq3.z * lerpf(3.0, 26.0, pk))
				var pa := step_alpha(1.0 - pk)
				ci.draw_circle(Vector2(roundf(pq3.x), roundf(pq3.y)), prr, Color(1.0, 1.0, 1.0, pa * 0.35))
				ci.draw_arc(Vector2(roundf(pq3.x), roundf(pq3.y)), prr, 0.0, TAU, 24, Color(1.0, 0.95, 1.0, pa), 2.0)
			"wtrack":
				_draw_warp_track(ci, it[2])
			"wblur":                                                   # a soft rainbow smear: 3 stepped layers, no gradient
				var bc: Color = PRISM_COLS[int(it[6]) % 6]
				_draw_beam_piece(ci, it[2], it[3], it[4], it[5], [[1.0, Color(bc, 0.14)], [0.6, Color(bc, 0.3)], [0.25, Color(bc.lightened(0.6), 0.5)]], 1.0, false)
			"wstreak":                                                 # a see-through smear: big + soft next to you
				_draw_beam_piece(ci, it[2], it[3], it[4], it[5], [[1.0, Color(1.0, 0.85, 1.0, 0.2)], [0.45, Color(1.0, 0.97, 1.0, 0.4)]], 1.0, false)
			"isle3d":
				_draw_isle3d(ci, it[2], it[3], it[4], it[5], it[6], it[7])
			"box":
				_draw_box(ci, it[2], it[3], it[4], it[5], it[6], it[7])
			"planet":
				_draw_planet(ci, it[2])
			"sun":
				_draw_sun(ci, it[2], it[3])
			"beacon":                                              # a slow column of sunlight (fades in over 3 s)
				var bk: float = it[6]
				_draw_beam_piece(ci, it[2], it[3], it[4] * (0.5 + 0.5 * bk), it[5] * (0.5 + 0.5 * bk),
					[[1.3, Color(1.0, 0.88, 0.5, 0.18)], [0.45, Color(1.0, 0.97, 0.8, 0.35)]], bk, false)
			"chunk":
				_draw_chunk(ci, it[2], it[3], it[4])
			"drill":
				_draw_drill(ci, it[2])
			"sail":                                                  # cloth panel on a timber arm + a dark hub
				var pq2: Array = it[2]
				var fa2 := _fade(pq2[0].z)
				var poly := PackedVector2Array([Vector2(pq2[0].x, pq2[0].y), Vector2(pq2[1].x, pq2[1].y), Vector2(pq2[2].x, pq2[2].y), Vector2(pq2[3].x, pq2[3].y)])
				ci.draw_colored_polygon(poly, Color(0.94, 0.9, 0.82, fa2))
				ci.draw_line(Vector2(pq2[0].x, pq2[0].y), Vector2(pq2[1].x, pq2[1].y), Color(0.45, 0.28, 0.15, fa2), maxf(1.0, focal / pq2[0].z * 3.0))
				var hb: Vector3 = it[3]
				var hs := clampf(focal / hb.z * 9.0, 2.0, 30.0)
				ci.draw_rect(Rect2(Vector2(hb.x, hb.y).round() - Vector2(hs, hs) * 0.5, Vector2(hs, hs)), Color(0.18, 0.12, 0.1, fa2))
			"core":                                                  # the mine core: 3 hard purple bands, pulsing
				var cc2: Vector3 = it[2]
				var open: bool = it[3]
				var cr := clampf(focal / cc2.z * 22.0, 2.0, 120.0) * (1.0 + (0.12 * sin(_t * 6.0) if open else 0.0))
				var ca := 1.0 if open else 0.45
				ci.draw_circle(Vector2(cc2.x, cc2.y), cr, Color(0.42, 0.13, 0.7, 0.5 * ca))
				ci.draw_circle(Vector2(cc2.x, cc2.y), cr * 0.66, Color(0.69, 0.42, 1.0, 0.8 * ca))
				ci.draw_circle(Vector2(cc2.x, cc2.y), cr * 0.33, Color(0.95, 0.85, 1.0, ca))
			"gust":
				var g0b: Vector3 = it[2]
				var g1b: Vector3 = it[3]
				ci.draw_line(Vector2(g0b.x, g0b.y), Vector2(g1b.x, g1b.y), Color(1, 1, 1, 0.6), 1.0)
			"bridge":
				var ba: Vector3 = it[2]
				var bb: Vector3 = it[3]
				var bw := maxf(1.0, focal / ba.z * 5.0)
				var ab := Vector2(bb.x - ba.x, bb.y - ba.y)
				var bn := ab.orthogonal().normalized() * bw
				var fa := _fade(ba.z)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(ba.x, ba.y) + bn, Vector2(bb.x, bb.y) + bn, Vector2(bb.x, bb.y) - bn, Vector2(ba.x, ba.y) - bn]), Color(0.55, 0.36, 0.2, fa))
				ci.draw_line(Vector2(ba.x, ba.y) + bn, Vector2(bb.x, bb.y) + bn, Color(0.3, 0.18, 0.1, fa), maxf(1.0, bw * 0.35))   # rope rail
				ci.draw_line(Vector2(ba.x, ba.y) - bn, Vector2(bb.x, bb.y) - bn, Color(0.3, 0.18, 0.1, fa), maxf(1.0, bw * 0.35))
				for q in 3:                                                    # plank gaps
					var m2 := Vector2(ba.x, ba.y).lerp(Vector2(bb.x, bb.y), (q + 0.5) / 3.0)
					ci.draw_line(m2 + bn, m2 - bn, Color(0.32, 0.2, 0.11, fa), 1.0)
			"lantern":
				var lc: Vector3 = it[2]
				var lr := clampf(focal / lc.z * 1.6, 1.0, 5.0)
				var fl := 0.85 + 0.15 * sin(_t * 9.0 + lc.x)
				_halo(ci, Vector2(lc.x, lc.y), lr * 2.0, Color(1.0, 0.7, 0.3, fl))
				ci.draw_rect(Rect2(Vector2(lc.x, lc.y).round() - Vector2(lr, lr) * 0.5, Vector2(lr, lr)), Color(1.0, 0.82, 0.45, fl))
			"sweep":                                   # 1 render px lines: newest bright, older ones fade (Gamma's beam steps)
				var age: int = it[6]
				var sc: Color = game.CYAN if game.lock.cyan else Color("ff1f2e")
				if game.lock.warning() and fmod(_t * 8.0, 1.0) < 0.5:
					sc = Color("fff1c2")                   # the last second: it blinks pale (Gamma: red -> blue)
				sc.a = [1.0, 0.55, 0.32, 0.18, 0.1][mini(age, 4)]
				ci.draw_line(Vector2(it[2].x, it[2].y), Vector2(it[3].x, it[3].y), sc, 1.0)
			"lance":
				var lw := 0.85 + 0.15 * sin(_t * 50.0)
				var la: float = minf(1.0, float(it[6]) * 2.5)        # fades in the last 40 %
				_draw_beam_piece(ci, it[2], it[3], it[4] * lw, it[5] * lw, [[1.25, Color(1.0, 0.12, 0.3, 0.3)], [1.0, Color(1.0, 0.12, 0.3, 0.85)],
					[0.55, Color(1.0, 0.55, 0.6, 0.95)], [0.22, Color(1.0, 0.93, 0.88, 1.0)]], la, false)
			"qmark":
				_draw_qmark(ci, it[2])
			"sight":
				var pulse := 0.65 + 0.35 * sin(_t * 18.0)
				_draw_beam_piece(ci, it[2], it[3], it[4], it[5], [[1.0, Color(1.0, 0.12, 0.2, 0.55 * pulse)], [0.4, Color(1.0, 0.75, 0.75, 0.9)]], 1.0, false)
			"flame":
				_draw_flame(ci, it[2])
			"spark":
				var sk: Dictionary = it[2]
				var a: Vector3 = it[3]
				var b3 := project(sk.pos - (sk.vel - game.player.vel) * 0.03)
				var col: Color = sk.col
				col.a = 1.0 - sk.t / sk.life
				if b3.z > 0.0:
					ci.draw_line(Vector2(a.x, a.y).round(), Vector2(b3.x, b3.y).round(), col, 1.0)
			"muzzle":
				var m: Vector3 = it[2]
				var mc := Vector2(m.x, m.y)
				var r := clampf(focal / m.z * 3.0, 3.0, 12.0)
				_halo(ci, mc, r, Color(1.0, 0.3, 0.25, 1.0))
				for k in 6:
					var ang := TAU * k / 6.0 + randf() * 0.6
					ci.draw_line(mc, mc + Vector2(cos(ang), sin(ang)) * r * randf_range(0.6, 1.4), Color("ff1f2e"), 1.0)
				ci.draw_rect(Rect2(mc.round() - Vector2.ONE, Vector2(2, 2)), Color("fff2c0"))
			"glow":
				var g: Vector3 = it[2]
				var blue: bool = it.size() > 3 and it[3]
				var gr := focal / g.z * 13.0 * (1.0 + 0.12 * sin(_t * 12.0))
				for k in 3:
					ci.draw_circle(Vector2(g.x, g.y), gr * (1.0 - k * 0.25), Color(0.2, 0.9, 1.0, 0.13 + k * 0.07) if blue else Color(1.0, 0.1, 0.15, 0.13 + k * 0.07))
			"twinkle":
				_draw_twinkle(ci, it[2], it[3], it[4])
			"rgem":
				_draw_ring_gem(ci, it[2], it[3], it[4], it[5])
			"zap":
				_draw_zap(ci, it[2])
			"laser":
				_draw_laser(ci, it[2])
			"burst":
				_draw_visor_burst(ci, it[2])
			"puff":
				var f: Dictionary = it[2]
				var a: Vector3 = it[3]
				var kk: float = f.t / f.life
				# T (2026-11-30): big flat squares of smoke / embers filled the screen when a blast was
				# near the camera. Cap PUFF_CAP (was 70), draw the big ones round, fade them at the lens.
				var cap: float = minf(float(f.get("cap", PUFF_CAP)), 4.0 if f.col == DfPal.OUTLINE else PUFF_CAP)
				var sz := clampf(roundf(lerpf(f.s0, f.s1, kk) * focal / a.z), 2.0 if cap < 10.0 and f.col != DfPal.OUTLINE else 1.0, cap)   # embers never shrink below 2 px
				var col: Color = f.col
				col.a = step_alpha(col.a * (1.0 - kk * kk) * _fade(a.z) * smoothstep(12.0, 60.0, a.z))
				if col.a <= 0.0:
					continue
				if sz > 6.0:
					ci.draw_circle(Vector2(a.x, a.y).round(), sz * 0.5, col)
				else:
					ci.draw_rect(Rect2((Vector2(a.x, a.y) - Vector2(sz, sz) * 0.5).round(), Vector2(sz, sz)), col)
	DfProf.add("draw", pt)
	pt = DfProf.t0()
	_draw_wall_grid(ci)
	if not game.rail_on:                 # a segment has its own sky: no rain from the open world
		_draw_weather(ci, weather)
		_draw_asteroid_tint(ci)
	DfProf.add("weather", pt)
	if game.state == "replay":
		_draw_replay_marks(ci)

## Replay glow trails: in the far shots a jet is a few pixels, so you and the victim get a
## light trail + a glowing dot (lights pierce fog). They fade out when the jet is big on screen.
func _draw_replay_marks(ci: CanvasItem) -> void:
	for tr in game.replay.trails(game):
		var pts: PackedVector3Array = tr[0]
		var col: Color = tr[1]
		if pts.size() < 2:
			continue
		var last := project(pts[pts.size() - 1])
		if last.z <= 1.0:
			continue
		var jet_px := focal / last.z * 9.0
		var vis := clampf(1.0 - (jet_px - 3.0) / 5.0, 0.0, 1.0)   # only when the jet is a dot (shots now frame it at 8-12 px)
		if vis <= 0.0:
			continue
		var prev := Vector3.ZERO
		for k in pts.size():
			var p := project(pts[k])
			if k > 0 and p.z > 1.0 and prev.z > 1.0:
				var u := float(k) / pts.size()
				var c := col
				c.a = vis * (0.2 + 0.8 * u)
				ci.draw_line(Vector2(prev.x, prev.y), Vector2(p.x, p.y), Color(col, c.a * 0.35), 3.0)   # soft glow
				ci.draw_line(Vector2(prev.x, prev.y), Vector2(p.x, p.y), c, 1.0)                        # core
			prev = p
		# the jet itself: halo, a dark ring (reads on bright sky AND on the blue beam), color, white core
		var c2 := Vector2(last.x, last.y).round()
		_halo(ci, c2, 6.0, Color(col, vis))
		ci.draw_circle(c2, 4.5, Color(col, 0.3 * vis))
		ci.draw_arc(c2, 3.5, 0.0, TAU, 12, Color(0.02, 0.02, 0.06, 0.8 * vis), 1.0)
		ci.draw_circle(c2, 2.5, Color(col, vis))
		ci.draw_rect(Rect2(c2 - Vector2.ONE, Vector2(2, 2)), Color(1, 1, 1, vis))

## SRB2 study (T 2026-12-01: "All of the above"): a sprite sits on WHOLE screen pixels (crisp),
## but its SOURCE rect is shifted by the leftover fraction, so the picture inside still moves
## smoothly (SRB2 does this with its texture start column). Alpha comes in 10 % steps (SRB2's
## translucency tables). No blur, no shimmer.
static func step_alpha(a: float) -> float:
	return clampf(roundf(a * 10.0) / 10.0, 0.0, 1.0)

func _draw_sprite(ci: CanvasItem, s: DfSprites, fr: Dictionary, at: Vector2, k: float, bank: float, col: Color) -> void:
	var rect: Rect2 = fr.rect
	var anc: Vector2 = fr.anchor
	col.a = step_alpha(col.a)
	if col.a <= 0.0:
		return
	if k * rect.size.x < 1.5:
		ci.draw_rect(Rect2(at.round(), Vector2.ONE), Color(DfPal.OUTLINE, col.a))
		return
	var ang := _screen_roll + bank
	var base := at.round()
	var frac := (at - base).rotated(-ang)                  # the leftover, in the sprite's own frame
	ci.draw_set_transform(base, ang, Vector2.ONE)
	var src := Rect2(rect.position - frac / maxf(k, 0.01), rect.size)
	ci.draw_texture_rect_region(s.atlas, Rect2((-anc * k).round(), (rect.size * k).round()), src, col)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

# =====================================================================
# T's effects: boost flames, sparks, laser
# =====================================================================
## SRB2 study: AFTERIMAGES ("ghosts"): at top boost or a drift boost, the jet leaves copies of
## itself at 50 % that fade out in 10 % steps. Speed with no blur.
const GHOST_EVERY := 0.035
const GHOST_LIFE := 0.14             # short: at top speed the jet outruns them toward the lens
var ghosts: Array = []                # {pos, basis, t}
var _ghost_t := 0.0
func _step_ghosts(dt: float) -> void:
	var pl: DfPlane = game.player
	var fast: bool = pl.alive and pl.visible and game.state != "crash" and (pl.boost_stage() >= 2 or pl.drift_boost_t > 0.0 or (game.rail_on and game.seg != null and game.seg.zone == DfSegment.WARP))
	_ghost_t -= dt
	if fast and _ghost_t <= 0.0:
		_ghost_t = GHOST_EVERY
		ghosts.append({"pos": pl.position, "basis": pl.vis_basis(), "t": 0.0})
	var keep: Array = []
	for g in ghosts:
		g.t = float(g.t) + dt
		if float(g.t) < GHOST_LIFE:
			keep.append(g)
	ghosts = keep

func _step_sparks(dt: float) -> void:
	_step_ghosts(dt)
	var pl: DfPlane = game.player
	var stage := pl.boost_stage() if (pl.alive and pl.visible) else 0
	var rate: float = SPARK_RATE[stage]
	var n := int(rate * dt) + (1 if randf() < fmod(rate * dt, 1.0) else 0)
	var f := pl.forward()
	var noz := pl.position - f * NOZZLE_BACK + pl.up() * 0.4
	for k in n:
		var spread := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (16.0 if stage == 3 else 10.0)
		sparks.append({"pos": noz, "vel": pl.vel * 0.8 - f * randf_range(15.0, 45.0) + spread,
			"life": randf_range(0.25, 0.45), "t": 0.0, "col": Color("00e5ff") if randf() < 0.75 else Color.WHITE})
	# drift charge sparks: orange once tier 1 is ready, blue at tier 2 (let go to boost)
	var tier := pl.drift_tier() if (pl.alive and pl.drift) else 0
	if tier > 0:
		var cn := int(30.0 * dt) + (1 if randf() < fmod(30.0 * dt, 1.0) else 0)
		for k in cn:
			var side := pl.right() * randf_range(-1.0, 1.0) * 14.0
			sparks.append({"pos": noz, "vel": pl.vel * 0.85 - f * randf_range(10.0, 30.0) + side + pl.up() * randf_range(-4, 8),
				"life": randf_range(0.2, 0.35), "t": 0.0, "col": Color("ffb000") if tier == 1 else Color("2a7bff")})
	var keep: Array = []
	for sk in sparks:
		sk.t += dt
		sk.pos += sk.vel * dt
		if sk.t < sk.life:
			keep.append(sk)
	sparks = keep

## A jagged flame shape around the nozzle, stretched toward the projected tail tip.
## Seen from behind it is a burst; from the side it is a cone.
func _draw_flame(ci: CanvasItem, pl: DfPlane) -> void:
	var stage := pl.boost_stage()
	var f := pl.forward()
	var nw := pl.position - f * NOZZLE_BACK + pl.up() * 0.4
	var n3 := project(nw)
	var c := Vector2(n3.x, n3.y)
	var k := focal / n3.z                 # px per meter at the nozzle
	var flick := 0.85 + 0.3 * randf()
	if stage == 3:                        # blast: spikes + shock ring around the outside
		var spikes := PackedVector2Array()
		var n := 20
		for i in n:
			var a := TAU * i / n + _t * 3.0
			var r := 1.7 * k * (1.9 if i % 2 == 0 else 0.9) * randf_range(0.8, 1.25)
			spikes.append(c + Vector2(cos(a), sin(a)) * r)
		_fan(ci, c, spikes, Color("1428c8", 0.75))
		var ring := fmod(_t * 3.5, 1.0)
		ci.draw_arc(c, k * (1.4 + ring * 2.4), 0.0, TAU, 24, Color(0.0, 0.85, 1.0, 1.0 - ring), 1.0)
	for layer in FLAME[stage]:
		var tip3 := project(nw - f * float(layer[1]) * flick)
		var axis := Vector2.ZERO if tip3.z <= 0.0 else Vector2(tip3.x, tip3.y) - c
		var r: float = float(layer[0]) * k * flick
		var pts := PackedVector2Array()
		var n2 := 14
		for i in n2:
			var a := TAU * i / n2
			var d := Vector2(cos(a), sin(a))
			var jag := randf_range(0.75, 1.2) if i % 2 == 0 else randf_range(0.5, 0.85)
			var p := c + d * r * jag
			var along := maxf(0.0, d.dot(axis.normalized())) if axis.length() > 0.5 else 0.0
			pts.append(p + axis * along * jag)
		_fan(ci, c, pts, layer[2])

## PERF: a QUAD BATCHER. Many small quads (koi fins / bodies, city boxes) go out as ONE
## canvas_item_add_triangle_array call instead of one draw_primitive each (the call overhead was
## most of the koi's ~4.5 ms). Same look: quads split 0-1-2 / 0-2-3 like draw_primitive. Flush
## before any other draw on the same canvas item, so the order stays the same.
var _qb_v := PackedVector2Array()
var _qb_c := PackedColorArray()
var _qb_i := PackedInt32Array()
func _qb_quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	var n := _qb_v.size()
	_qb_v.push_back(a)
	_qb_v.push_back(b)
	_qb_v.push_back(c)
	_qb_v.push_back(d)
	_qb_c.push_back(ca)
	_qb_c.push_back(cb)
	_qb_c.push_back(cc)
	_qb_c.push_back(cd)
	_qb_i.push_back(n)
	_qb_i.push_back(n + 1)
	_qb_i.push_back(n + 2)
	_qb_i.push_back(n)
	_qb_i.push_back(n + 2)
	_qb_i.push_back(n + 3)
func _qb_flush(ci: CanvasItem) -> void:
	if _qb_v.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _qb_i, _qb_v, _qb_c)
	_qb_v = PackedVector2Array()
	_qb_c = PackedColorArray()
	_qb_i = PackedInt32Array()

## A star-shaped outline as a triangle fan from its centre: one call, no triangulation (the
## flame's jagged outline can fold over itself; draw_colored_polygon then failed every frame).
func _fan(ci: CanvasItem, c: Vector2, pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
	var verts := PackedVector2Array([c])
	verts.append_array(pts)
	var idx := PackedInt32Array()
	for i in n:
		idx.append_array([0, 1 + i, 1 + (i + 1) % n])
	var cols := PackedColorArray()
	cols.resize(n + 1)
	cols.fill(col)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, verts, cols)

## Super laser: a thick beam (glow, bright red edge, dark core, hot center) with
## 4 twisting strands. Width follows distance, so it is huge near the jet.
func _draw_laser(ci: CanvasItem, b: Dictionary) -> void:
	var cyan: bool = b.get("cyan", false)
	var head := clampf(float(b.t) / game.LASER_TRAVEL, 0.0, 1.0)
	var fade := 1.0 - clampf((float(b.t) - game.LASER_TRAVEL) / game.LASER_LINGER, 0.0, 1.0)
	var pts: Array = []
	var ws: Array = []
	var steps := 28
	for i in steps + 1:
		var u := head * i / steps
		var p3 := project(game.laser_point(b, u))
		if p3.z > 0.5:
			pts.append(Vector2(p3.x, p3.y))
			var pulse: float = 1.0 + 0.18 * sin(_t * 50.0 + i * 0.8)
			ws.append(clampf(focal / p3.z * 2.8 * (1.7 if cyan else 1.0), 3.0, 36.0 if cyan else 22.0) * pulse * (0.35 + 0.65 * fade))
	if pts.size() < 2:
		return
	var layers := [[2.2, Color(1.0, 0.1, 0.2, 0.28 * fade)], [1.0, Color(1.0, 0.13, 0.2, fade)],
		[0.55, Color(0.54, 0.03, 0.15, fade)], [0.18, Color(1.0, 0.9, 0.92, fade)]]
	if cyan:     # supercharged: big cyan beam
		layers = [[2.4, Color(0.2, 0.95, 1.0, 0.3 * fade)], [1.0, Color(0.22, 0.95, 1.0, fade)],
			[0.55, Color(0.05, 0.45, 0.75, fade)], [0.2, Color(0.92, 1.0, 1.0, fade)]]
	for L in layers:
		for i in pts.size() - 1:
			var w: float = maxf(1.0, ws[i] * float(L[0]))
			ci.draw_line(pts[i], pts[i + 1], L[1], w)
			if w > 3.0:
				ci.draw_circle(pts[i + 1], w * 0.5, L[1])   # round joints, no gaps on the curve
	for strand in 4:
		var line := PackedVector2Array()
		for i in pts.size():
			var a: Vector2 = pts[i]
			var nx: Vector2 = pts[mini(i + 1, pts.size() - 1)]
			var pv: Vector2 = pts[maxi(i - 1, 0)]
			var nrm := (nx - pv).orthogonal().normalized()
			line.append(a + nrm * sin(i * 0.7 + _t * 30.0 + strand * 1.57) * float(ws[i]) * 0.95)
		ci.draw_polyline(line, Color(0.55, 1.0, 1.0, fade) if cyan else Color(1.0, 0.35, 0.4, fade), 1.0)
	var tip: Vector2 = pts[pts.size() - 1]
	var tw: float = ws[ws.size() - 1]
	ci.draw_circle(tip, tw * 1.3, Color(0.2, 0.9, 1.0, 0.5 * fade) if cyan else Color(1, 0.15, 0.25, 0.5 * fade))
	ci.draw_circle(tip, tw * 0.7, Color(0.92, 1, 1, fade) if cyan else Color(1, 0.9, 0.92, fade))

## Burst out of the cyclops visor when the super laser fires: flash, a horizontal
## lens streak across the visor, red rays and a shock ring.
func _draw_visor_burst(ci: CanvasItem, v: Vector3) -> void:
	var c := Vector2(v.x, v.y)
	var k := focal / v.z
	var u: float = 1.0 - game.laser_burst_t / game.LASER_BURST      # 0 -> 1
	var a := 1.0 - u
	if game.laser_burst_cyan:
		_draw_visor_burst_cyan(ci, c, k, u, a)
		return
	var grow := minf(1.0, u * 4.0)
	# horizontal cyclops streak
	var sw := k * 26.0 * grow
	ci.draw_rect(Rect2(c.x - sw, c.y - 2.0, sw * 2.0, 4.0), Color(1, 0.15, 0.2, 0.8 * a))
	ci.draw_rect(Rect2(c.x - sw * 0.7, c.y - 1.0, sw * 1.4, 2.0), Color(1, 0.95, 0.95, a))
	# rays
	var n := 14
	for i in n:
		var ang := TAU * i / n + sin(i * 7.3) * 0.2
		var length := k * (7.0 + 9.0 * absf(sin(i * 3.1 + _t * 20.0))) * grow
		var d := Vector2(cos(ang), sin(ang))
		ci.draw_line(c + d * k * 1.2, c + d * length, Color(1, 0.12, 0.2, a), maxf(1.0, k * 0.9 * a))
		ci.draw_line(c + d * k * 1.2, c + d * length * 0.6, Color(1, 0.9, 0.9, a), 1.0)
	# shock ring + core flash
	ci.draw_arc(c, k * (2.0 + 14.0 * u), 0.0, TAU, 32, Color(1, 0.3, 0.35, a), maxf(1.0, 2.0 * a))
	ci.draw_circle(c, k * 3.2 * (1.0 - u * 0.6), Color(1, 0.15, 0.25, 0.7 * a))
	ci.draw_circle(c, k * 1.8 * (1.0 - u * 0.6), Color(1, 1, 1, a))

func _draw_visor_burst_cyan(ci: CanvasItem, c: Vector2, k: float, u: float, a: float) -> void:
	var grow := minf(1.0, u * 4.0)
	var sw := k * 40.0 * grow
	ci.draw_rect(Rect2(c.x - sw, c.y - 3.0, sw * 2.0, 6.0), Color(0.2, 0.95, 1.0, 0.8 * a))
	ci.draw_rect(Rect2(c.x - sw * 0.7, c.y - 1.0, sw * 1.4, 2.0), Color(0.95, 1, 1, a))
	for i in 18:
		var ang := TAU * i / 18.0 + sin(i * 7.3) * 0.2
		var length := k * (10.0 + 14.0 * absf(sin(i * 3.1 + _t * 20.0))) * grow
		var d := Vector2(cos(ang), sin(ang))
		ci.draw_line(c + d * k * 1.2, c + d * length, Color(0.25, 0.95, 1.0, a), maxf(1.0, k * 1.1 * a))
	ci.draw_arc(c, k * (3.0 + 20.0 * u), 0.0, TAU, 32, Color(0.4, 1.0, 1.0, a), maxf(1.0, 2.5 * a))
	ci.draw_circle(c, k * 4.0 * (1.0 - u * 0.6), Color(0.2, 0.9, 1.0, 0.7 * a))
	ci.draw_circle(c, k * 2.2 * (1.0 - u * 0.6), Color(1, 1, 1, a))

## PRISM RINGS (T 2026-12-06: "Can rings be made of the same shape as prisms and same effect but
## yellow" + "No no many small prisms filling out the shape of a ring"): RING_GEMS small spinning
## prisms on the ring's circle (the DfRings hit radius, so you fly through the middle). Each one is
## the prism's gem (4 top + 4 bottom facets, back facets darker, a halo) in yellow bands. They ride
## slowly round the ring. RING_GEM false = the Forma torus sprite (spr.ring) again.
const RING_GEM := true
const RING_GEMS := 12               # prisms per ring
const GEM_R := 5.5                  # m: one prism's half width (its height = 1.4x, as the prism)
const GEM_RIDE := 0.25              # rad / s: the prisms ride round the ring
const GEM_TOP := [Color("fff7c4"), Color("ffe04a"), Color("ffd23a"), Color("f2ad14")]
const GEM_BOT := [Color("f2ad14"), Color("c2700c"), Color("ffe04a"), Color("a85a08")]
func _queue_ring_gems(list: Array, r: Dictionary, i: int, is_next: bool, att: Basis) -> void:
	var C: Vector3 = r.pos
	var R := DfRings.RING_RADIUS
	for k in RING_GEMS:
		var th := TAU * k / RING_GEMS + _t * GEM_RIDE
		var p3: Vector3 = C + (att.x * cos(th) + att.y * sin(th)) * R
		var q := project(p3)
		if q.z > 1.0 and q.z < fog_end:
			var gi: Array = [q.z, "rgem", q, is_next, float(k) * 1.7 + float(i) * 0.9, false, i]
			list.append(gi)
			_gem_items.append(gi)
## PRISM OVERLAP (T 2026-12-06: "If it's overlapping with the object that makes it blend it has a
## lightly opaque orange outline and checker pattern over it"; asked when: "Prismoverlap + a color
## detection from pov of viewer, just check camera against prism objects"). From the camera, a
## prism that covers a FARTHER prism of ANOTHER ring (the same yellow: it would blend in) gets a
## 1-px orange outline and an orange pixel checker over it, so the two read apart. Prisms of one
## ring never touch (gaps), so only other rings count. A screen grid keeps it ~O(n).
const GEM_MARK := Color(1.0, 0.45, 0.08)     # the orange
const GEM_MARK_A := 0.55                     # outline alpha
const GEM_CHECK_A := 0.4                     # checker alpha
const GEM_CELL := 24.0                       # px: overlap grid cell (1/3-res screen)
var _gem_items: Array = []                   # this frame's prism draw items (mutated: [5] = marked)
static var _checker_tex: Texture2D
func _mark_gem_overlaps() -> void:
	var grid := {}
	for gi in _gem_items:
		var q: Vector3 = gi[2]
		var key := Vector2i(int(floorf(q.x / GEM_CELL)), int(floorf(q.y / GEM_CELL)))
		if not grid.has(key):
			grid[key] = []
		grid[key].append(gi)
	for gi in _gem_items:
		var q: Vector3 = gi[2]
		var rr := focal / q.z * GEM_R
		if rr < 1.5:                             # too small to read either way
			continue
		var kx := int(floorf(q.x / GEM_CELL))
		var ky := int(floorf(q.y / GEM_CELL))
		var reach := int(ceilf(rr * 1.4 * 2.0 / GEM_CELL))   # a near prism can span cells
		var hit := false
		for gx in range(kx - reach, kx + reach + 1):
			for gy in range(ky - reach, ky + reach + 1):
				var cell: Variant = grid.get(Vector2i(gx, gy))
				if cell == null:
					continue
				for o in cell:
					if int(o[6]) == int(gi[6]):
						continue
					var qo: Vector3 = o[2]
					if qo.z <= q.z:                  # only a FARTHER prism (this one covers it)
						continue
					var ro := focal / qo.z * GEM_R
					var dx := absf(qo.x - q.x) / (rr + ro)
					var dy := absf(qo.y - q.y) / ((rr + ro) * 1.4)
					if dx + dy < 1.0:                 # two diamonds touch
						hit = true
						break
				if hit:
					break
			if hit:
				break
		gi[5] = hit
static func _checker() -> Texture2D:
	if _checker_tex == null:
		var row0 := PackedByteArray()          # 2 rows (white / clear alternating), repeated
		var row1 := PackedByteArray()
		for x in 256:
			row0.append_array(PackedByteArray([255, 255, 255, 255]) if x % 2 == 0 else PackedByteArray([0, 0, 0, 0]))
			row1.append_array(PackedByteArray([0, 0, 0, 0]) if x % 2 == 0 else PackedByteArray([255, 255, 255, 255]))
		var data := PackedByteArray()
		for y in 128:
			data.append_array(row0)
			data.append_array(row1)
		_checker_tex = ImageTexture.create_from_image(Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, data))
	return _checker_tex
func _draw_ring_gem(ci: CanvasItem, cp: Vector3, is_next: bool, phase: float, marked := false) -> void:
	var r := focal / cp.z * GEM_R
	if r < 0.6:
		return
	var alpha := (1.0 if is_next else 0.7) * _light_fade(cp.z)
	if alpha <= 0.02:
		return
	var c := Vector2(cp.x, cp.y)
	_halo(ci, c, r * 1.4, Color(1.0, 0.85, 0.3, 0.5 if is_next else 0.2))   # small: 12 prism-size halos fogged the ring
	var a := _t * (2.6 if is_next else 1.6) + phase
	var top := c + Vector2(0.0, -r * 1.4)
	var bot := c + Vector2(0.0, r * 1.4)
	var eq: Array = []
	for k in 4:
		var ak := a + k * PI * 0.5
		eq.append([c + Vector2(cos(ak) * r, 0.0), sin(ak)])
	for pass_i in 2:                           # back facets, then front (as the prism)
		for k in 4:
			var e0: Array = eq[k]
			var e1: Array = eq[(k + 1) % 4]
			var front := float(e0[1]) + float(e1[1]) > 0.0
			if front != (pass_i == 1):
				continue
			var ct: Color = GEM_TOP[k]
			var cb: Color = GEM_BOT[k]
			if not front:
				ct = ct.darkened(0.4)
				cb = cb.darkened(0.4)
			if not is_next:
				ct = ct.lerp(Color(0.85, 0.82, 0.7), 0.3)
				cb = cb.lerp(Color(0.85, 0.82, 0.7), 0.3)
			ct.a = alpha
			cb.a = alpha
			ci.draw_primitive(PackedVector2Array([top, e0[0], e1[0]]), PackedColorArray([ct, ct, ct]), PackedVector2Array())
			ci.draw_primitive(PackedVector2Array([bot, e1[0], e0[0]]), PackedColorArray([cb, cb, cb]), PackedVector2Array())
	if marked:                                   # covers a farther prism: orange checker + outline
		var xl := c.x
		var xr := c.x
		for e in eq:
			xl = minf(xl, (e[0] as Vector2).x)
			xr = maxf(xr, (e[0] as Vector2).x)
		var sil := PackedVector2Array([top, Vector2(xr, c.y), bot, Vector2(xl, c.y)])
		var org := Vector2(floorf((xl - 1.0) / 2.0) * 2.0, floorf((top.y - 1.0) / 2.0) * 2.0)   # screen-locked: no crawl
		var uv := PackedVector2Array()
		for v in sil:
			uv.append((v - org) / 256.0)
		ci.draw_colored_polygon(sil, Color(GEM_MARK, GEM_CHECK_A * alpha), uv, _checker())
		sil.append(top)
		ci.draw_polyline(sil, Color(GEM_MARK, GEM_MARK_A * alpha), 1.0)

## Ring sparkle: 4-point star glints that ride round the rim and pop in and out.
## The next ring gets more and bigger gold glints; a just-passed ring bursts outward.
func _draw_twinkle(ci: CanvasItem, r: Dictionary, p: Vector3, is_next: bool) -> void:
	var c := Vector2(p.x, p.y)
	var rad := focal / p.z * DfRings.RING_RADIUS * 0.95
	if rad < 2.0:
		return
	var lf := _light_fade(p.z)
	if r.passed:                                     # pop: a gold ring of sparks flies out
		var k: float = 1.0 - float(r.pop) / 0.5
		for i in 12:
			var ang := TAU * i / 12.0
			var d := Vector2(cos(ang), sin(ang))
			_star(ci, c + d * rad * (1.0 + k * 1.2), maxf(1.5, rad * 0.18 * (1.0 - k)), Color(1.0, 0.85, 0.3, (1.0 - k) * lf))
		return
	var n := 8 if is_next else 4
	var col := Color(1.0, 0.86, 0.3) if is_next else Color(0.75, 0.9, 1.0)
	for i in n:
		var ph := _t * (1.1 if is_next else 0.6) + i * TAU / n + float(r.pos.x) * 0.01
		var tw := sin(_t * 7.0 + i * 2.3 + float(r.pos.z) * 0.03)
		if tw < 0.1:
			continue                                 # twinkle: each glint blinks on and off
		var d := Vector2(cos(ph), sin(ph) * 0.85)
		_star(ci, c + d * rad, maxf(2.0, rad * (0.28 if is_next else 0.17) * tw), Color(col, tw * lf))

func _star(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_line(c - Vector2(s, 0), c + Vector2(s, 0), col, 1.0)
	ci.draw_line(c - Vector2(0, s), c + Vector2(0, s), col, 1.0)
	ci.draw_line(c - Vector2(s, s) * 0.35, c + Vector2(s, s) * 0.35, Color(col, col.a * 0.6), 1.0)
	ci.draw_line(c - Vector2(s, -s) * 0.35, c + Vector2(s, -s) * 0.35, Color(col, col.a * 0.6), 1.0)
	ci.draw_rect(Rect2(c.round() - Vector2.ONE, Vector2(2, 2)), Color(1, 1, 1, col.a))

## Cyan chain arc (enemy -> enemy) or a lightning strike (sky -> enemy): a jagged bolt with
## a branch, re-rolled a few times a second so it crackles. Glow + white core.
func _draw_zap(ci: CanvasItem, z: Dictionary) -> void:
	var a3 := project(z.a)
	var b3 := project(z.b)
	if b3.z <= 0.5:
		return
	var b := Vector2(b3.x, b3.y)
	var a := Vector2(a3.x, a3.y) if a3.z > 0.5 else b + Vector2(0, -view_size.y * 1.2)   # source behind the camera: from the top
	var k := 1.0 - float(z.t) / float(z.life)
	if z.kind == "redhop":           # a LOCK-ON chain hop (docs/lock-on.md): a straight red laser, stepped bands
		var hw := clampf(focal / b3.z * 2.4, 1.5, 7.0) * (0.6 + 0.4 * k)
		for L in [[2.4, Color(1.0, 0.12, 0.25, 0.3 * k)], [1.0, Color(1.0, 0.15, 0.3, k)], [0.4, Color(1.0, 0.92, 0.88, k)]]:
			ci.draw_line(a, b, L[1], maxf(1.0, roundf(hw * float(L[0]))))
		_halo(ci, b, clampf(focal / b3.z * 8.0, 5.0, 50.0) * k, Color(1.0, 0.25, 0.3, 0.55 * k))
		return
	var strike: bool = z.kind == "strike"
	var r := RandomNumberGenerator.new()
	r.seed = int(z.seed) + int(_t * 18.0)
	var segs := 9 if strike else 7
	var pts := PackedVector2Array([a])
	var dv := b - a
	var nrm := dv.orthogonal().normalized()
	var jag := clampf(dv.length() * 0.09, 3.0, 26.0)
	for i in range(1, segs):
		pts.append(a + dv * float(i) / segs + nrm * r.randf_range(-jag, jag))
	pts.append(b)
	var glow := Color(0.25, 0.9, 1.0, 0.35 * k)
	var core := Color(0.9, 1.0, 1.0, k)
	var w := clampf(focal / b3.z * (3.2 if strike else 2.2), 2.0, 10.0)
	ci.draw_polyline(pts, glow, w * 2.6)
	ci.draw_polyline(pts, Color(0.3, 0.95, 1.0, k), w)
	ci.draw_polyline(pts, core, maxf(1.0, w * 0.35))
	# one branch off the middle
	var m := pts[segs / 2]
	var br := PackedVector2Array([m])
	var bd := (dv.normalized().rotated(r.randf_range(-0.9, 0.9))) * dv.length() * 0.18
	for i in 3:
		br.append(m + bd * float(i + 1) / 3.0 + nrm * r.randf_range(-jag, jag) * 0.6)
	ci.draw_polyline(br, Color(0.3, 0.95, 1.0, 0.7 * k), maxf(1.0, w * 0.5))
	_halo(ci, b, clampf(focal / b3.z * 9.0, 6.0, 60.0) * k, Color(0.3, 0.9, 1.0, 0.6 * k))

## FLARES: a pixel "?" over an enemy that lost you (amber, deep outline).
const QMARK := [".##.", "#..#", "...#", "..#.", "....", "..#."]
func _draw_qmark(ci: CanvasItem, q: Vector3) -> void:
	var px := clampf(focal / q.z * 1.4, 1.0, 4.0)
	var org := Vector2(q.x, q.y).round() - Vector2(2.0, 6.0) * px
	for pass_i in 2:
		for r in QMARK.size():
			var row: String = QMARK[r]
			for k in row.length():
				if row[k] == "#":
					var rr := Rect2(org + Vector2(k, r) * px, Vector2(px, px))
					if pass_i == 0:
						ci.draw_rect(rr.grow(1.0), Color("3a2410"))
					else:
						ci.draw_rect(rr, Color("ffcf6b"))

func _draw_projectile(ci: CanvasItem, pr: Dictionary, a: Vector3) -> void:
	var at := Vector2(a.x, a.y).round()
	var size := clampf(focal / a.z * 1.2, 1.0, 4.0)
	if pr.kind == "bomb" and a.z > fog_end:
		return                        # a bomb is not a light: fog hides it
	var lf := _light_fade(a.z)
	match pr.kind:                    # tracers, flak and lava glow through fog
		"bullet":
			_halo(ci, at, 3.0, Color(1.0, 0.2, 0.25, lf))
		"enemy_bullet":
			_halo(ci, at, 3.0, Color(DfPal.ENEMY_BULLET, lf))
		"flak":
			_halo(ci, at, size * 2.0, Color(DfPal.FLAK, lf))
		"lava":
			_halo(ci, at, clampf(focal / a.z * 5.0, 2.0, 28.0), Color(1.0, 0.45, 0.1, lf))
		"pellet":
			_halo(ci, at, maxf(3.0, focal / a.z * 4.0), Color(1.0, 0.3, 0.6, lf))
		"slug", "mag":
			_halo(ci, at, maxf(3.0, focal / a.z * (5.0 if pr.kind == "slug" else 2.5)), Color(0.36, 1.0, 0.55, lf))
		"rocket":
			_halo(ci, at, maxf(3.0, focal / a.z * 3.0), Color(1.0, 0.55, 0.2, lf))
	match pr.kind:
		"slug":     # MAG SLUG: a fat green shell
			var sr := clampf(focal / a.z * 2.2, 2.0, 10.0)
			ci.draw_circle(at, sr + 1.0, Color("0b3d22"))
			ci.draw_circle(at, sr, Color("5df28a"))
			ci.draw_circle(at - Vector2(sr, sr) * 0.3, sr * 0.4, Color("eaffd9"))
		"mag":      # a magnet pellet
			var mr := clampf(focal / a.z * 1.0, 1.0, 4.0)
			ci.draw_circle(at, mr + 1.0, Color("0b3d22"))
			ci.draw_circle(at, mr, Color("8dffb6"))
		"rocket":   # SWARM ROCKET: smoke trail, a cream body, a flame
			var tr: Array = pr.get("trail", [])
			var prev := at
			for k in tr.size():
				var tq := project(tr[k])
				if tq.z <= 1.0:
					break
				var t2 := Vector2(tq.x, tq.y)
				ci.draw_line(prev, t2, Color(0.92, 0.9, 0.85, 0.55 * (1.0 - float(k) / tr.size())), clampf(focal / tq.z * 1.6, 1.0, 5.0))
				prev = t2
			var rb3 := project(pr.p - (pr.v as Vector3).normalized() * 3.0)
			var rb := at if rb3.z <= 0.0 else Vector2(rb3.x, rb3.y)
			var rw := clampf(focal / a.z * 1.6, 2.0, 6.0)          # min 2 px: a far rocket still reads
			ci.draw_line(rb, at, Color("3a1a14"), rw + 2.0)
			ci.draw_line(rb, at, Color("eaffd9"), rw)
			ci.draw_circle(at, rw * 0.6, Color("ff3b4f"))
			ci.draw_circle(rb, rw * (1.1 + 0.3 * sin(_t * 40.0)), Color(1.0, 0.6, 0.15, 0.95))
		"pellet":   # the Queen's spinning pellet: a 4-point pink star that turns
			var ps := clampf(focal / a.z * 3.0, 2.0, 9.0)
			var sa: float = pr.get("spin", 0.0)
			for k in 2:
				var dd := Vector2(cos(sa + k * PI * 0.5), sin(sa + k * PI * 0.5)) * ps
				ci.draw_line((at - dd).round(), (at + dd).round(), Color("ff4f9e"), maxf(1.0, ps * 0.45))
			ci.draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2)), Color("ffe0ef"))
		"bullet":   # T's bolt: pale capsule with a red outline
			var b3 := project(pr.p - (pr.v as Vector3) * 0.03)
			var b := at if b3.z <= 0.0 else Vector2(b3.x, b3.y).round()
			var w := clampf(focal / a.z * 1.6, 1.0, 5.0)
			ci.draw_line(at, b, Color("ff1f2e"), w + 2.0)
			ci.draw_line(at, b, Color("ffe0e4"), w)
		"enemy_bullet":
			var b3 := project(pr.p - (pr.v as Vector3) * 0.022)
			var b := at if b3.z <= 0.0 else Vector2(b3.x, b3.y).round()
			ci.draw_line(at, b, DfPal.BULLET if pr.kind == "bullet" else DfPal.ENEMY_BULLET, size)
		"flak":                        # a round shell (was a flat square)
			ci.draw_circle(at, size + 1.0, DfPal.OUTLINE)
			ci.draw_circle(at, size, DfPal.FLAK)
		"bomb":
			var s2 := maxf(2.0, size * 1.5)
			ci.draw_rect(Rect2(at - Vector2(s2, s2) * 0.5, Vector2(s2, s2)), DfPal.OUTLINE)
		"lava":                        # a round glowing blob with a cap (was a flat square that grew to fill the screen)
			var r3 := clampf(focal / a.z * 2.5, 1.5, 14.0)
			ci.draw_circle(at, r3 + 1.0, DfPal.OUTLINE)
			ci.draw_circle(at, r3, DfPal.LAVA)
			ci.draw_circle(at - Vector2(r3, r3) * 0.25, r3 * 0.45, Color("ffd23f"))

## A flat circle on the ground, projected (shadows, asteroid impact zone).
## Arena wall grid (slice 16t): a mint/cyan pixel grid on the wall plane round the nearest
## point, stronger as you close in (game.wall_near), fading out from the centre of the patch.
const WALL_GRID := 30.0            # m between grid lines
const WALL_PATCH := 260.0          # m: half width of the visible patch
func _draw_wall_grid(ci: CanvasItem) -> void:
	var s: float = game.wall_near
	if s <= 0.01 or game.state == "replay":
		return
	var n: Vector3 = game.wall_n
	var c: Vector3 = game.wall_point
	var t := n.cross(Vector3.UP).normalized()             # along the wall
	var a0 := snappedf(c.dot(t), WALL_GRID)
	var col := Color(0.55, 1.0, 0.85)
	# vertical lines (along t) and horizontal lines (heights), each split in 8 pieces
	for k in range(-9, 10):
		var u := a0 + k * WALL_GRID - c.dot(t)
		_wall_line(ci, c + t * u + Vector3.UP * 0.0, c + t * u + Vector3.UP * 320.0, c, col, s)
	for h in range(0, 11):
		var y := h * WALL_GRID + 10.0
		_wall_line(ci, Vector3(c.x, y, c.z) - t * WALL_PATCH, Vector3(c.x, y, c.z) + t * WALL_PATCH, c, col, s)

func _wall_line(ci: CanvasItem, a: Vector3, b: Vector3, c: Vector3, col: Color, s: float) -> void:
	for i in 8:
		var p0 := a.lerp(b, i / 8.0)
		var p1 := a.lerp(b, (i + 1) / 8.0)
		var mid := (p0 + p1) * 0.5
		var fall := 1.0 - clampf(Vector2(mid.x - c.x, mid.z - c.z).length() / WALL_PATCH, 0.0, 1.0)
		fall *= 1.0 - clampf(absf(mid.y - cam_pos.y) / 220.0, 0.0, 1.0) * 0.6
		if fall <= 0.02:
			continue
		var q0 := project(p0)
		var q1 := project(p1)
		if q0.z <= 0.5 or q1.z <= 0.5:
			continue
		ci.draw_line(Vector2(q0.x, q0.y).round(), Vector2(q1.x, q1.y).round(), Color(col, 0.85 * s * fall), 1.0)

func _ground_disc(ci: CanvasItem, c: Vector3, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 14:
		var a := TAU * k / 14.0
		var pr := project(c + Vector3(cos(a) * r, 0.0, sin(a) * r))
		if pr.z <= 0.0:
			return
		pts.append(Vector2(pr.x, pr.y).round())
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() < 4:
		return
	hull.remove_at(hull.size() - 1)   # convex_hull repeats the first point
	var area := 0.0
	for i in hull.size():
		area += hull[i].cross(hull[(i + 1) % hull.size()])
	if absf(area) < 4.0:
		return                         # a sliver near the horizon: skip
	col.a *= _fade(project(c).z)
	ci.draw_colored_polygon(hull, col)

func _draw_weather(ci: CanvasItem, weather: DfWeather) -> void:
	var dt := get_process_delta_time()
	if weather.rain_on:
		for i in int(_rain.size() * weather.rain_amt):
			var r: Vector2 = _rain[i] + Vector2(-90.0, 380.0) * dt
			if r.y > view_size.y:
				r = Vector2(randf() * (view_size.x + 90.0), -6.0)
			_rain[i] = r
			ci.draw_line(r.round(), (r + Vector2(-2, 7)).round(), DfPal.RAIN, 1.0)
	if weather.ash_amt > 0.01:
		for i in int(_ash.size() * weather.ash_amt):
			var a: Vector2 = _ash[i] + Vector2(10.0, 30.0) * dt
			if a.y > view_size.y:
				a = Vector2(randf() * view_size.x, -2.0)
			_ash[i] = a
			ci.draw_rect(Rect2(a.round(), Vector2(1, 1)), DfPal.SMOKE if i % 3 else DfPal.FIRE)
	# motion lines: only at TOP SPEED (boost stage 3 or a drift boost). They stream outward.
	var top: bool = game.player.boost_stage() == 3 and game.state != "crash"
	if top:
		for k in 4:
			_motion.append({"a": randf() * TAU, "r": randf_range(0.42, 0.6), "v": randf_range(1.6, 2.6),
				"l": randf_range(0.08, 0.2), "c": Color(0.75, 0.95, 1.0) if randf() < 0.3 else Color.WHITE})
	var half := view_size.length() * 0.5
	var keep: Array = []
	for m in _motion:
		m.r += m.v * dt
		if m.r < 1.15:
			keep.append(m)
			var d := Vector2(cos(m.a), sin(m.a))
			var a0: Vector2 = anchor + d * half * m.r
			var a1: Vector2 = anchor + d * half * (m.r + m.l)
			ci.draw_line(a0.round(), a1.round(), Color(m.c, 0.75), 1.0)
	_motion = keep
	# inside a cloud: white-out (not in replays: the cinematic camera flies through them)
	for c in clouds:
		if game.state == "replay":
			break
		if cam_pos.distance_to(c.pos) < 30.0 * c.size:
			ci.draw_rect(Rect2(Vector2.ZERO, view_size), Color(1, 1, 1, 0.55))
			break

# ------------------------------------------------------------------ pixel models
# ---- slice 16v alien placeholders. Palette: hive purples, pink veins / eyes, bone spikes.
const AL_DARK := Color("2a1433")
const AL_MID := Color("4f2160")
const AL_LIGHT := Color("7a3a8c")
const AL_PINK := Color("ff4f9e")
const AL_BONE := Color("e8dcc0")

static func _alien_spire_model() -> Dictionary:
	var v := {}
	for y in 16:
		var r := 4.2 - y * 0.16 + (0.5 if y % 5 == 2 else 0.0)    # lumpy, organic
		for x in range(-5, 6):
			for z in range(-5, 6):
				var d := Vector2(x, z).length()
				if d <= r and d > r - 1.6:
					var c := AL_MID if y % 4 else AL_DARK
					if (x * 3 + z * 7 + y * 5) % 11 == 0:
						c = AL_PINK                                   # glowing veins
					v[Vector3i(x, y, z)] = c
	for x in range(-2, 3):
		for z in range(-2, 3):
			if Vector2(x, z).length() <= 2.2:
				v[Vector3i(x, 16, z)] = AL_LIGHT
	return v

static func _gatling_model() -> Dictionary:
	var v := {}
	for x in range(-3, 4):
		for z in range(-3, 4):
			if Vector2(x, z).length() <= 3.2:
				v[Vector3i(x, 0, z)] = AL_DARK
				v[Vector3i(x, 1, z)] = AL_MID
	for x in range(-2, 3):
		for z in range(-2, 3):
			v[Vector3i(x, 2, z)] = AL_LIGHT
	for b in [-1, 1]:                      # twin barrels pointing forward (-z)
		for z in range(-7, 0):
			v[Vector3i(b, 3, z)] = AL_BONE
	v[Vector3i(0, 3, 0)] = AL_PINK
	v[Vector3i(0, 4, 0)] = AL_PINK
	return v

static func _cannon_model() -> Dictionary:
	var v := {}
	for x in range(-4, 5):
		for z in range(-4, 5):
			if Vector2(x, z).length() <= 4.3:
				v[Vector3i(x, 0, z)] = AL_DARK
				if Vector2(x, z).length() <= 3.4:
					v[Vector3i(x, 1, z)] = AL_MID
					v[Vector3i(x, 2, z)] = AL_MID if Vector2(x, z).length() > 1.5 else AL_PINK
	for k in 8:                            # thick barrel angled up and forward
		for t in [-1, 0, 1]:
			v[Vector3i(t, 3 + k / 2, -k)] = AL_LIGHT if t == 0 else AL_MID
	return v

static func _hydra_model() -> Dictionary:
	var v := {}
	for x in range(-3, 4):
		for z in range(-3, 4):
			if Vector2(x, z).length() <= 3.2:
				v[Vector3i(x, 0, z)] = AL_DARK          # root bulb
				if Vector2(x, z).length() <= 2.2:
					v[Vector3i(x, 1, z)] = AL_MID
	for h in 3:                                     # 3 necks, leaning out, each with a head
		var a := TAU * h / 3.0
		var dir := Vector2(cos(a), sin(a))
		for y in range(2, 11):
			var off := dir * (y - 2) * 0.45
			v[Vector3i(roundi(off.x), y, roundi(off.y))] = AL_LIGHT if y % 3 else AL_MID
		var hc := dir * 4.0
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				v[Vector3i(roundi(hc.x) + dx, 11, roundi(hc.y) + dz)] = AL_MID
		v[Vector3i(roundi(hc.x), 12, roundi(hc.y))] = AL_PINK  # the mouth glow
	return v

# ---- slice 16z sky isle placeholders. 26 px radius, flat top at y = 30; the underside tapers to
# a point at y = 0, with mine openings, timber frames and rails winding round it.
const ISLE_TOP := 30
## T (2026-11-30): "the islands bobble around". Islands are big on screen, so the 8 x 5 views
## jumped when the camera turned or climbed. They get 16 headings x 12 tilts (frames are tiny,
## ~57x75 px), and are PINNED at the top surface (pin_h), not at the bottom tip: the windmill,
## the pool, the blades and the Millstone sails stay where the 3D world puts them.
const ISLE_YAWS := 16
const ISLE_ELEVS := [-45, -30, -15, 0, 10, 20, 30, 40, 50, 60, 72, 85]
static func _isle_model(kind: String) -> Dictionary:
	var v := {}
	var R := 26.0
	var rock := Color("6b5a4a"); var rock_d := Color("4a3c32"); var grass := Color("4fae4a"); var grass_d := Color("3a8a3c")
	var stone := Color("a8a49c"); var wood := Color("8a5a32"); var dark := Color("1a1410")
	for y in range(0, ISLE_TOP):                        # underside shell
		var r := R * pow(float(y) / ISLE_TOP, 0.6)
		for x in range(-27, 28):
			for z in range(-27, 28):
				var d := Vector2(x, z).length()
				if d <= r and d > r - 1.8:
					var c := rock if (y / 3 + int(atan2(z, x) * 3.0)) % 2 == 0 else rock_d
					var ang := atan2(z, x)
					var spiral := fposmod(ang * 4.0 - y * 0.45, TAU)      # the mine path winding round
					if y > 4 and y < ISLE_TOP - 3 and spiral < 0.35:
						c = wood if (y % 4 == 0) else Color("5a4030")
					if y > 6 and y < ISLE_TOP - 4 and y % 7 == 3 and int(ang * 5.0 + 10.0) % 3 == 0:
						c = dark                                         # a tunnel mouth
					v[Vector3i(x, y, z)] = c
	for x in range(-26, 27):                            # flat top: grass, a stone path across it
		for z in range(-26, 27):
			var d2 := Vector2(x, z).length()
			if d2 <= R:
				var c2 := grass if (x + z) % 5 else grass_d
				if absi(x - z / 3) <= 1:
					c2 = stone
				if d2 > R - 1.5:
					c2 = rock
				v[Vector3i(x, ISLE_TOP, z)] = c2
	match kind:
		"windmill":                                     # a stone tower with a wooden cap
			for y in range(ISLE_TOP + 1, ISLE_TOP + 15):
				var rr := 4.0 - (y - ISLE_TOP) * 0.12
				for x in range(-5, 6):
					for z in range(-5, 6):
						var d3 := Vector2(x, z).length()
						if d3 <= rr and d3 > rr - 1.4:
							v[Vector3i(x, y, z)] = stone if y % 3 else Color("8e8a82")
			for x in range(-3, 4):
				for z in range(-3, 4):
					v[Vector3i(x, ISLE_TOP + 15, z)] = wood
		"portal":                                       # a basin ring for the pool + 3 cottages
			for x in range(-8, 9):
				for z in range(-8, 9):
					var d4 := Vector2(x, z).length()
					if d4 <= 7.5 and d4 > 6.0:
						v[Vector3i(x, ISLE_TOP + 1, z)] = stone
			for k in 3:
				var a := TAU * k / 3.0 + 0.6
				var cx := roundi(cos(a) * 15.0); var cz := roundi(sin(a) * 15.0)
				for x in range(-3, 4):
					for z in range(-3, 4):
						for y in range(ISLE_TOP + 1, ISLE_TOP + 5):
							if absi(x) == 3 or absi(z) == 3:
								v[Vector3i(cx + x, y, cz + z)] = Color("e8dcc0") if y < ISLE_TOP + 4 else Color("e8dcc0")
						for h in range(0, 3):                  # a red roof
							if absi(x) <= 3 - h and absi(z) <= 3:
								v[Vector3i(cx + x, ISLE_TOP + 5 + h, cz + z)] = Color("b8302c") if h % 2 == 0 else Color("8a2020")
				v[Vector3i(cx + 3, ISLE_TOP + 2, cz)] = Color("ffcc66")   # a lit window
		"sniper":
			pass                                        # the tower is a ground unit (its own sprite)
	return v

static func _blades_model() -> Dictionary:             # 4 cloth sails on a cross (seen face on)
	var v := {}
	for k in 4:
		var d := Vector2(cos(PI * 0.5 * k), sin(PI * 0.5 * k))
		var n := Vector2(-d.y, d.x)
		for t in range(1, 14):
			for w in range(0, 4):
				var p := d * t + n * w
				v[Vector3i(roundi(p.x), roundi(p.y) + 14, 0)] = Color("efe6d2") if w > 0 else Color("8a5a32")
	return v

static func _sniper_model() -> Dictionary:             # a stone sniper tower with a red lens
	var v := {}
	for y in 16:
		var r := 3.0 if y < 12 else 4.2
		for x in range(-5, 6):
			for z in range(-5, 6):
				var d := Vector2(x, z).length()
				if d <= r and d > r - 1.3:
					v[Vector3i(x, y, z)] = Color("8e8a82") if y % 4 else Color("6e6a64")
	for z in range(-7, -3):
		v[Vector3i(0, 13, z)] = Color("3a3a40")       # the barrel
	v[Vector3i(0, 13, -8)] = Color("ff2a3a")          # the lens
	return v

## Hatch mound: a fleshy hive dome with ribs and pink vents; the egg sits on top.
static func _mound_model() -> Dictionary:
	var v := {}
	for y in 18:
		var r := 32.0 * sqrt(maxf(0.0, 1.0 - float(y) / 18.0))
		for x in range(-33, 34):
			for z in range(-33, 34):
				var d := Vector2(x, z).length()
				if d <= r and d > r - 2.0:
					var rib := int(atan2(z, x) / TAU * 16.0 + 16.0) % 2 == 0
					var c := AL_MID if rib else AL_DARK
					if y % 6 == 3 and (x + z) % 7 == 0:
						c = AL_PINK
					v[Vector3i(x, y, z)] = c
	return v

static func _egg_model() -> Dictionary:
	var v := {}
	for y in 22:
		var r := 9.0 * sin(PI * (float(y) + 0.5) / 22.0) * (1.0 - float(y) / 60.0)
		for x in range(-10, 11):
			for z in range(-10, 11):
				var d := Vector2(x, z).length()
				if d <= r and d > r - 1.6:
					v[Vector3i(x, y, z)] = AL_PINK if (y + int(atan2(z, x) * 3.0)) % 5 == 0 else AL_LIGHT
	return v

static func _palm_model() -> Dictionary:
	var v := {}
	for y in 7:
		v[Vector3i(y / 3, y, 0)] = Color("bc5f21")
	var top := Vector3i(2, 7, 0)
	v[top] = DfPal.CYAN.lerp(Color("00ff80"), 0.8)
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
			Vector3i(1, 0, 1), Vector3i(-1, 0, -1), Vector3i(1, 0, -1), Vector3i(-1, 0, 1)]:
		for k in range(1, 4):
			v[top + d * k + Vector3i(0, -int(k > 1) - int(k > 2), 0)] = Color("00ff80") if k < 3 else Color("00b25f")
	return v

static func _spire_model() -> Dictionary:
	var v := {}
	for y in 14:
		var r := 3.6 - y * 0.12
		for x in range(-4, 5):
			for z in range(-4, 5):
				var d := Vector2(x, z).length()
				if d <= r and d > r - 1.5:
					var band := Color("b8afd5") if (y % 4 != 0) else Color("8f86b0")
					v[Vector3i(x, y, z)] = band
				elif y == 13 and d <= r:
					v[Vector3i(x, y, z)] = Color("2edf71")
	for x in range(-2, 3):
		for z in range(-2, 3):
			if Vector2(x, z).length() <= 2.2:
				v[Vector3i(x, 14, z)] = Color("2edf71")   # grass cap
	return v

## The portal PLINTH fallback (the Forma strip art/stacks/portal_plinth.* replaces it): a 6-sided
## stone base with a mint pool. Its extent (44 vox) x PLINTH_M_PER_PX sets the world size (~79 m).
const PLINTH_M_PER_PX := 1.8
static func _plinth_model() -> Dictionary:
	var v := {}
	for y in 4:
		for x in range(-22, 23):
			for z in range(-22, 23):
				var q := Vector2(x, z)
				var hexd := maxf(absf(q.x), absf(q.x) * 0.5 + absf(q.y) * 0.866)
				if hexd <= 22.0 - y * 2.0:
					v[Vector3i(x, y, z)] = Color("7a7c95") if y < 3 or hexd > 9.0 else Color("8ff5e8")
	return v

static func _volcano_model() -> Dictionary:
	var v := {}
	var R := 28.0
	var H := 32
	for y in H:
		var r := R * (1.0 - float(y) / (H + 4))
		var inner := r - 1.6
		var crater := y >= H - 5
		for x in range(-29, 30):
			for z in range(-29, 30):
				var d := Vector2(x, z).length()
				if d > r:
					continue
				if d < inner and y < H - 1 and not crater:
					continue
				if crater and d < r * 0.55:
					continue
				var c := Color("5c3a63") if (y % 3) else Color("3b2747")
				if y >= H - 6:
					c = Color("2e2433")
				v[Vector3i(x, y, z)] = c
	for x in range(-9, 10):
		for z in range(-9, 10):
			if Vector2(x, z).length() < 8.5:
				v[Vector3i(x, H - 5, z)] = Color("ff4d00") if (x + z) % 3 else Color("ffb000")   # lava pool
	return v

static func _ship_model() -> Dictionary:
	var v := {}
	for z in range(-9, 10):
		var half := 3 if absi(z) < 6 else (2 if absi(z) < 8 else 1)
		for x in range(-half, half + 1):
			v[Vector3i(x, 0, z)] = DfPal.HULL
			v[Vector3i(x, 1, z)] = DfPal.HULL if absi(x) == half else DfPal.DECK
	for z in range(-3, 4):
		for x in range(-1, 2):
			v[Vector3i(x, 2, z)] = DfPal.TURRET
	for z in range(-7, -2):
		v[Vector3i(0, 3, z)] = DfPal.TURRET
	for y in range(2, 6):
		v[Vector3i(0, y, 6)] = DfPal.HULL
	v[Vector3i(1, 5, 6)] = DfPal.FLAG
	v[Vector3i(2, 5, 6)] = DfPal.FLAG
	return v

## Ring courses (T: "skinnier and larger"): a thin ring, outer radius 14 px, band ~1.4 px,
## hot yellow on top, orange below, with 4 white studs at the quarters (they read at range).
static func _ring_model() -> Dictionary:
	var v := {}
	for y in range(-15, 16):
		for x in range(-15, 16):
			var e := Vector2(x, y).length()
			if e > 12.6 and e < 14.1:
				var stud := (absi(x) <= 0 or absi(y) <= 0) and e > 13.0
				v[Vector3i(x, y, 0)] = Color.WHITE if stud else (DfPal.HOOP_HOT if y < 0 else DfPal.HOOP)
	return v

static func _hoop_model() -> Dictionary:
	var v := {}
	for y in range(-9, 10):
		for x in range(-9, 10):
			var e := Vector2(x, y).length()
			if e > 6.6 and e < 8.6:
				v[Vector3i(x, y, 0)] = DfPal.HOOP_HOT if y < 0 else DfPal.HOOP
	return v

static func _cloud_image(k: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + k
	var img := Image.create(56, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var blobs: Array = []
	for b in 5:
		blobs.append([Vector2(rng.randf_range(12, 44), rng.randf_range(12, 18)), rng.randf_range(6, 11)])
	for y in 28:
		for x in 56:
			var inside := false
			var top := false
			for bl in blobs:
				var d := Vector2(x, y).distance_to(bl[0])
				if d < bl[1]:
					inside = true
					if y < (bl[0] as Vector2).y - 2:
						top = true
			if inside:
				img.set_pixel(x, y, Color("ffffff") if top else Color("d6e8ff"))
	return img
