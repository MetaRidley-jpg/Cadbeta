extends Node
## WORLD SHOTS (3D testing, T 2026-12-06): one full frame per world prop, the same poses every
## run, for before / after art checks. Not a test suite (no checks): it saves PNGs.
## Run: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 1280x720
##      res://tests/world_shots.tscn -- --fresh --dogfight --nosplash --dfgod --shotdir=/abs/dir
var df
var out := "/tmp/world_shots"
var flyby := false               # --flyby: a fly-in per prop instead of stills
const FLY_FRAMES := 80
func fr(n: int) -> void:
	for k in n:
		await get_tree().process_frame
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--flyby":
			flyby = true
		if a.begins_with("--shotdir="):
			out = a.trim_prefix("--shotdir=")
	DirAccess.make_dir_recursive_absolute(out)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await fr(40)
	df = main.find_children("*", "DfMinimap", true, false)[0]
	while df != null and not df.has_method("gate_center"):
		df = df.get_parent()
	var w = df.world
	var shots := []
	var g: Vector3 = df.gate_center(0)
	if g != Vector3.INF:
		shots.append(["portal", g + Vector3(40, 15, 300), g])
		var gb := Vector3(g.x, maxf(w.ground_y(g), 0.0), g.z)     # the plinth under the gate
		shots.append(["plinth", gb + Vector3(70, 55, 230), gb + Vector3(0, 25, 0)])
	var v: Vector3 = w.volcano.pos
	shots.append(["volcano", v + Vector3(250, 110, 650), v + Vector3(0, 90, 0)])
	var pk: Dictionary = w.palms[w.palms.size() / 3]
	shots.append(["palms", pk.pos + Vector3(70, 25, 70), pk.pos + Vector3(0, 12, 0)])
	for sp in w.spires:
		if not sp.get("alien", false):
			shots.append(["spire", sp.pos + Vector3(220, 70, 160), sp.pos + Vector3(0, float(sp.height) * 0.5, 0)])
			break
	for sp in w.spires:
		if sp.get("alien", false):
			shots.append(["alien_cliff", sp.pos + Vector3(260, 90, 200), sp.pos + Vector3(0, float(sp.height) * 0.5, 0)])
			break
	if not w.portal_isle.is_empty():
		var pi: Vector3 = w.portal_isle.pos
		shots.append(["sky_isles", pi + Vector3(200, 60, 420), pi])
	shots.append(["rings", Vector3.ZERO, Vector3.ZERO])
	for s in shots:
		var name: String = s[0]
		var at: Vector3 = s[1]
		var look: Vector3 = s[2]
		df.enemies.clear()
		if name == "rings":
			at = DfWorld.wk(Vector3(-200, 140, 600))
			look = at + Vector3(0, 0, -400)
			df.rings.spawn(at + Vector3(0, 0, -260), Vector3.FORWARD, "slalom")
		if flyby:                    # --flyby: fly in from 2.2x to 0.6x the shot distance (record with --write-movie)
			var off := at - look
			for k in FLY_FRAMES:
				var u := k / float(FLY_FRAMES - 1)
				var e := u * u * (3.0 - 2.0 * u)
				var fp := look + off * lerpf(2.2, 0.6, e) + Vector3(0, 0, 0)
				fp.y = maxf(fp.y, look.y + 8.0)
				df.player.position = fp
				df.player.basis = Basis.looking_at((look - fp).normalized(), Vector3.UP)
				df.player.vel = df.player.forward() * 0.01
				await get_tree().process_frame
			continue
		for k in 50:
			df.player.position = at
			df.player.basis = Basis.looking_at((look - at).normalized(), Vector3.UP)
			df.player.vel = df.player.forward() * 0.01
			await get_tree().process_frame
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(out + "/" + name + ".png")
		printerr("SHOT ", name)
	get_tree().quit()
