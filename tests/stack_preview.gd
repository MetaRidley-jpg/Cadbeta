extends Node2D
## STACK PREVIEW (dev tool, docs/forma-experiment.md): turnarounds of sprite-stack strips through
## the GAME'S OWN baker (DfSprites._bake_now: the same projection, voxel order, and outline as in
## play). It does not add the strip to the game.
## Run: godot --path . res://tests/stack_preview.tscn -- --strips=/abs/a.png,/abs/b.png [--turn=4]
## (+ --write-movie to record). Each strip needs its .json ({"slices": N}) beside it.
## Per model: a big spin at a low camera (20 deg) and a small spin from high up (55 deg).

const YAWS := 32
const ELEVS := [20.0, 55.0]
var models: Array = []        # [{name, spr: DfSprites, vox: int}]
var t := 0.0
var turn := 4.0               # s per full turn

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var paths: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--strips="):
			paths = a.substr(9).split(",")
		elif a.begins_with("--turn="):
			turn = float(a.substr(7))
	for p in paths:
		var vox := _strip_voxels(p)
		if vox.is_empty():
			push_error("stack_preview: no voxels in " + p)
			continue
		var t0 := Time.get_ticks_msec()
		var spr := DfSprites._bake_now(vox, YAWS, ELEVS, 1.0, false)
		print("PREVIEW %s: %d shell voxels, baked %d frames in %d ms" % [p.get_file(), vox.size(), spr.frames.size(), Time.get_ticks_msec() - t0])
		models.append({"name": p.get_file().get_basename(), "spr": spr, "vox": vox.size()})

## The same mapping as DfSprites.strip_voxels, from any path.
func _strip_voxels(path: String) -> Dictionary:
	var img := Image.load_from_file(path)
	if img == null:
		return {}
	img.convert(Image.FORMAT_RGBA8)
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename() + ".json"))
	var n := int(meta.slices)
	var w := img.get_width() / n
	var h := img.get_height()
	var v := {}
	for k in n:
		for row in h:
			for col in w:
				var c := img.get_pixel(k * w + col, row)
				if c.a > 0.5:
					v[Vector3i((w - 1) / 2 - col, k, (h - 1) / 2 - row)] = Color(c.r, c.g, c.b, 1.0)
	var shell := {}
	for p in v:
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if not v.has(p + d):
				shell[p] = v[p]
				break
	return shell

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _draw() -> void:
	var vs := get_viewport_rect().size
	# a backdrop in 2 flat sky tones + a ground band (no gradient)
	draw_rect(Rect2(Vector2.ZERO, vs), Color("2a4c8c"))
	draw_rect(Rect2(0, vs.y * 0.62, vs.x, vs.y * 0.38), Color("1e3a6e"))
	if models.is_empty():
		return
	var cw := vs.x / models.size()
	var yi := int(floorf(t / turn * YAWS)) % YAWS
	var font := ThemeDB.fallback_font
	for m in models.size():
		var spr: DfSprites = models[m].spr
		# one scale per model: the largest frame fills the cell
		var big := Vector2.ZERO
		for f in spr.frames:
			big = big.max(f.rect.size)
		var k_big := floorf(minf(cw * 0.86 / big.x, vs.y * 0.5 / big.y))
		var k_small := maxf(1.0, floorf(minf(k_big * 0.5, vs.y * 0.3 / big.y)))
		var cx := cw * (m + 0.5)
		_draw_frame(spr, 0, yi, Vector2(cx, vs.y * 0.33), maxf(1.0, k_big))
		_draw_frame(spr, 1, yi, Vector2(cx, vs.y * 0.8), k_small)
		var label := "%s  (%d vox)" % [models[m].name, models[m].vox]
		draw_string(font, Vector2(cx - cw * 0.45, 28), label, HORIZONTAL_ALIGNMENT_CENTER, cw * 0.9, 20, Color("fff6d0"))
	draw_string(font, Vector2(16, vs.y - 14), "game baker: %d yaws, camera %d / %d deg, frame %d" % [YAWS, ELEVS[0], ELEVS[1], yi], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("9fb4e0"))

## Drawn by the anchor (the model's ground centre, so it does not wobble while it spins), shifted by
## the average (anchor - frame centre) of this elevation, so a tall model sits centred in its cell.
func _draw_frame(spr: DfSprites, ei: int, yi: int, at: Vector2, k: float) -> void:
	var mean := Vector2.ZERO
	for i in YAWS:
		var g: Dictionary = spr.frames[ei * YAWS + i]
		mean += (g.anchor as Vector2) - (g.rect as Rect2).size * 0.5
	mean /= YAWS
	var f: Dictionary = spr.frames[ei * YAWS + yi]
	var r: Rect2 = f.rect
	# the anchor goes to at + mean * k: then the frame centre sits at `at` on average over the turn
	var pos := (at + (mean - (f.anchor as Vector2)) * k).floor()
	draw_texture_rect_region(spr.atlas, Rect2(pos, r.size * k), r)
