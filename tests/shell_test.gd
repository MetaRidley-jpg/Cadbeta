extends Node
## THE SHELL tests (DfShell + DfRecords, docs/shell.md): title + attract demos, run start,
## pause, settings, the checkpoint, run end, initials, the board, victory, credits, save code,
## the first-run training. Run: godot --headless --path . res://tests/shell_test.tscn --quit-after 20000 -- --fresh

var fails := 0
var passes := 0

func check(c: bool, msg: String) -> void:
	if c:
		passes += 1
	else:
		fails += 1
		printerr("FAIL: ", msg)

var df
var sh: DfShell

## Real time for the shell (the wipe, the screen input delay).
func tick_shell(sec: float) -> void:
	var t := 0.0
	while t < sec:
		sh._process(0.05)
		t += 0.05

func sim(sec: float) -> void:
	var t := 0.0
	while t < sec and df.state != "over":
		df.sim_step(1.0 / 30.0)
		df._update_camera(1.0 / 30.0)
		t += 1.0 / 30.0

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	sh._input(e)

func _ready() -> void:
	Game.autosave_enabled = false
	Challenges.enabled = false
	Game.df_board = []
	Game.df_run_save = {}
	Game.df_tut_done = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	df = main.get_node("%DogfightPage")
	df.set_process(false)
	sh = df.shell
	sh.set_process(false)
	df.size = Vector2(2275, 1280)            # headless: give the game + the shell a real UI size
	df._fit_pixel_hud()
	sh.size = Vector2(2275, 1280)
	check(sh != null and sh.get_parent() == df.hud_vp, "the shell lives in the pixel HUD layer")
	check(sh.get_index() == df.hud_vp.get_child_count() - 1, "the shell is on top of the HUD layer")

	# ---------------- DfRecords: the board
	var r0 := DfRecords.insert({"i": "AAA", "s": 100})
	var r1 := DfRecords.insert({"i": "BBB", "s": 300})
	var r2 := DfRecords.insert({"i": "CCC", "s": 200})
	check(r0 == 0 and r1 == 0 and r2 == 1, "rows go in sorted (best first)")
	check(String(Game.df_board[0].i) == "BBB" and String(Game.df_board[2].i) == "AAA", "board order 300, 200, 100")
	for k in 12:
		DfRecords.insert({"i": "ZZZ", "s": 1000 + k})
	check(Game.df_board.size() == DfRecords.BOARD_N, "the board keeps the top %d" % DfRecords.BOARD_N)
	check(not DfRecords.qualifies(50) and DfRecords.qualifies(5000), "a full board: only a better score qualifies")
	check(not DfRecords.qualifies(0), "a zero score never qualifies")
	check(DfRecords.insert({"i": "LOW", "s": 1}) == -1, "a score under the last row is not inserted")
	check(DfRecords.clean_ini("t!l") == "TLA" and DfRecords.clean_ini("abcd") == "ABC", "initials: 3 letters, upper case, padded")
	check(DfRecords.medal_for(60.0) == "gold" and DfRecords.medal_for(DfRecords.GOLD_T + 1.0) == "silver" and DfRecords.medal_for(DfRecords.SILVER_T + 1.0) == "bronze", "medals by run time")
	# the SCORE RANKING (T: "Score screen closer to this"): grades + the chunky slanted text
	check(DfRecords.grade({"win": true, "t": 60.0}) == "S" and DfRecords.grade({"win": true, "t": DfRecords.SILVER_T}) == "A" \
		and DfRecords.grade({"win": true, "t": DfRecords.SILVER_T + 1.0}) == "B", "a clear grades S / A / B by its medal time")
	check(DfRecords.grade({"p": 7}) == "C" and DfRecords.grade({"p": 4}) == "D" and DfRecords.grade({"p": 1}) == "E" and DfRecords.grade({}) == "E", "a run that did not clear grades C / D / E by progress")
	# the ranking backdrop (T: "seamless scrolling"): the tile wraps on its period in x and y
	var tim := DfShell.tile_img()
	var tc := DfShell.TILE / 2
	var seam_ok := DfShell.TILE % 2 == 0
	# the pattern repeats every half period along the diagonal; with a wrap at the tile edge this only
	# holds if the tile edge is no seam
	for sy in DfShell.TILE:
		for sx in DfShell.TILE:
			if not tim.get_pixel(sx, sy).is_equal_approx(tim.get_pixel((sx + tc) % DfShell.TILE, (sy + tc) % DfShell.TILE)):
				seam_ok = false
	check(seam_ok, "ranking tile has no seam (the diagonal pattern wraps across the tile edge)")
	var ttx := DfShell.tiles_tex(300, 200)
	check(ttx.get_width() >= 300 + DfShell.TILE * 2 and ttx.get_height() >= 200 + DfShell.TILE * 2, "ranking tiles keep a 1-period margin for the scroll and the wave (%s)" % str(ttx.get_size()))
	check(DfShell.tiles_tex(300, 200) == ttx, "ranking tiles are cached (built once per screen size)")
	var ptx := DfPixText.tex("ACE", 3, "name")
	check(ptx != null and ptx.get_height() == 9 * 3 + 2 + 2 and ptx.get_width() > 3 * 5 * 3, "pixel text: 9 font rows x 3 + outline + shadow (%s)" % str(ptx.get_size()))
	check(DfPixText.tex("ACE", 3, "name") == ptx, "pixel text is cached (built once, not per frame)")
	var pim := ptx.get_image()
	var lit := 0
	for py in pim.get_height():
		for px2 in pim.get_width():
			if pim.get_pixel(px2, py).a > 0.5:
				lit += 1
	check(lit > 200, "pixel text has ink (%d px)" % lit)
	Game.df_board = []

	# ---------------- boot: the title + attract demos (T: "High impact Demos should play on title screen")
	var runs0: int = Game.df_runs
	var best0: int = Game.df_best_score
	sh.boot(false)
	check(sh.scr == "title" and sh.sub == "press", "boot -> the title (press start)")
	check(df.attract and df.demo != "", "an attract demo runs behind the title")
	check(Game.radio_quiet and Game.sfx_attract_mute, "attract: no radio, no sound")
	sh._process(0.05)
	check(not df.hud.visible, "attract: no HUD")
	var seen := {}
	for k in DfShell.ATTRACT.size():
		var nm: String = DfShell.ATTRACT[k]
		df.attract_run(nm)
		sim(4.0)
		seen[nm] = df.world != null
	check(seen.size() == DfShell.ATTRACT.size(), "every attract demo starts and flies 4 s (%s)" % ", ".join(seen.keys()))
	df.attract_run("warp")
	check(df.rail_on, "the warp attract demo is inside the warp tunnel")
	df.attract_run("bossko")
	sim(40.0)
	check(Game.df_runs == runs0 and Game.df_best_score == best0 and Game.df_board.is_empty(), "attract demos touch no records")
	# ---------------- the ARCADE MONTAGE (T: "a title screen demo that shows 2-3 second demos in many scenes like an arcade screen")
	sh.boot(false)
	var mo_cuts := 0
	var mo_worst := 0.0
	var mo_names := {}
	for k in int(DfShell.ATTRACT_T * 20.0) + 2:              # the logo demo runs out -> the clips
		sh._process(0.05)
	check(sh.sub == "clips" and df.attract, "title: after the logo demo comes the montage (sub = clips)")
	var mo_last := sh.clip_name()
	for k in 600:                                            # up to 30 s of title time
		var mo_t0 := Time.get_ticks_usec()
		sh._process(0.05)
		var mo_ms := (Time.get_ticks_usec() - mo_t0) / 1000.0
		if sh.sub == "clips" and sh.clip_name() != mo_last:
			mo_cuts += 1
			mo_worst = maxf(mo_worst, mo_ms)
			mo_last = sh.clip_name()
			mo_names[mo_last] = true
		if sh.sub == "board":
			break
	check(sh.sub == "board" and mo_cuts == DfShell.MONTAGE_RUN - 1, "montage: %d clips (2-3 s each), then the board (sub %s, clip_k %d)" % [mo_cuts + 1, sh.sub, sh._clip_k])
	check(mo_worst < 350.0 and df.world._cached, "montage: a cut costs %.0f ms at worst (the map is cached)" % mo_worst)
	var mo_seg := 0
	var mo_ok := true
	var mo_cine_bad: Array = []
	var mo_skip_bad: Array = []
	var mo_rock := false
	for k in DfShell.MONTAGE.size():
		var mc: Dictionary = DfShell.MONTAGE[k]
		df.attract_clip(mc)
		if int(mc.get("seg", -1)) >= 0:
			mo_seg += 1
			mo_ok = mo_ok and df.rail_on
		elif df.sim_time < float(mc.get("at", 0.0)) - 0.05 and df.state != "replay" and df.state != "crash" and df.state != "over" and df._replay_at < 0.0:
			mo_skip_bad.append("%s %.1f/%.1f" % [mc.n, df.sim_time, float(mc.get("at", 0.0))])   # the skip stopped early ("intro" once stopped it at 0)
		if String(mc.get("d", "")) == "asteroid":
			mo_rock = df.weather.asteroid_active
		sim(1.0)
		# T: "Use cinematic shots for everything in the video": each clip flies a cine shot, and the
		# jet is IN it (a shot nearer than CINE_MIN hit the sprite near clip: the jet vanished in segments)
		var mo_cam: String = df.cine
		var mo_pp: Vector3 = df.render.project(df.player.position)
		var mo_dist: float = df.render.cam_pos.distance_to(df.player.position)
		if not df.CINE_SHOTS.has(mo_cam):
			mo_cine_bad.append("%s: no shot" % mc.n)
		elif df.state != "replay" and df.state != "crash" and mo_cam != "into_frame" and (mo_pp.z <= 0.0 or df.render.near_clipped(df.player.sprites(), mo_pp.z) or not df.render.on_screen(Vector2(mo_pp.x, mo_pp.y))):
			mo_cine_bad.append("%s/%s: %.0f m, z %.0f" % [mc.n, mo_cam, mo_dist, mo_pp.z])
		sim(float(mc.get("t", DfShell.CLIP_T)) - 1.0)
		mo_ok = mo_ok and df.world != null and df.attract and df.state != "over"
		check(float(mc.get("t", DfShell.CLIP_T)) >= 2.0 and float(mc.get("t", DfShell.CLIP_T)) <= 3.0, "clip %s is 2-3 s" % mc.n)
	check(mo_ok and mo_seg == 5, "every montage clip starts and flies its time (%d clips, all 5 levels inside their segment)" % DfShell.MONTAGE.size())
	check(mo_skip_bad.is_empty(), "every demo clip skips on to its 'at' time %s" % str(mo_skip_bad))
	check(mo_rock, "the ASTEROID clip has the rock in the sky (the title runs wave 1: the demo drops it)")
	check(mo_cine_bad.is_empty(), "every montage clip is a cine shot with the jet on screen and drawn (not near-clipped) %s" % str(mo_cine_bad))
	df.attract_run("beach")
	check(df.cine == "", "attract_run clears the shot (the clip / the title picks one)")
	# OPTIMIZE (T 2026-12-09: "Optimize"): the skip places the shot ONCE at its end (it used to run the
	# camera every skipped tick: into_frame fixed its camera where the jet was at demo time 0)
	var op_ring: Dictionary = {}
	for op_c in DfShell.MONTAGE:
		if String(op_c.get("cam", "")) == "into_frame" and float(op_c.get("at", 0.0)) >= 1.0:
			op_ring = op_c
			break
	df.attract_clip(op_ring)
	var op_ahead: float = (df._cine_fix - df.player.position).dot(df.player.forward()) if df._cine_fix != Vector3.INF else -1.0e9
	check(op_ahead > 0.0, "into_frame (%s) fixes its camera AHEAD of the jet after the skip (%.0f m ahead; the old skip left it behind)" % [op_ring.get("n", "?"), op_ahead])
	# the replay copies only turrets a replay camera can see (a deep copy of all 94 was 80 % of a tick's record)
	df.attract_run("dragon")                          # (a demo WITH the ground turrets: beach clears them)
	df.replay.record(df)
	var op_fr: Dictionary = df.replay.frames[df.replay.frames.size() - 1]
	var op_near := 0
	var op_far := 0
	var op_ok: bool = (op_fr.ships as Array).size() == df.ships.size()
	for op_i in df.ships.size():
		var op_d: float = (df.ships[op_i].pos as Vector3).distance_to(df.player.position)
		var op_same: bool = is_same(op_fr.ships[op_i], df.ships[op_i])
		if op_d < DfReplay.SHIP_REC_R - 1.0:
			op_near += 1
			op_ok = op_ok and not op_same
		elif op_d > DfReplay.SHIP_REC_R + 1.0:
			op_far += 1
			op_ok = op_ok and op_same
	check(op_ok and op_near > 0 and op_far > 0, "replay record: %d near turrets copied, %d far ones kept as references" % [op_near, op_far])
	sh.debug_open("montage")
	for k in 10:
		sh._process(0.05)
	key(KEY_ENTER)
	check(sh.sub == "menu", "a key during the montage opens the menu")
	check(Game.df_runs == runs0 and Game.df_best_score == best0 and Game.df_board.is_empty(), "the montage touches no records")
	sh.boot(false)

	# ---------------- the title menu
	sh.t = 1.0
	key(KEY_ENTER)
	check(sh.sub == "menu", "a key on the title opens the menu")
	var ids: Array = sh.items.map(func(it): return it.id)
	check(ids.has("fly") and ids.has("settings") and ids.has("records") and ids.has("credits"), "menu: FLY, RECORDS, SETTINGS, CREDITS")
	check(not ids.has("continue"), "no CONTINUE without a saved run")
	check(not ids.has("zone"), "START ZONE is locked until a run is cleared")

	# ---------------- FLY: a run starts
	sh.sel = ids.find("fly")
	key(KEY_ENTER)
	tick_shell(1.0)
	check(sh.scr == "", "FLY: the shell closes")
	check(not df.attract and df.demo == "" and df.state == "intro", "FLY: a real run (no demo)")
	check(Game.df_runs == runs0 + 1 and df.run_no == Game.df_runs, "FLY counts a run (RUN %d)" % df.run_no)
	check(not Game.radio_quiet and not Game.sfx_attract_mute, "the run has radio + sound")
	check(DfRecords.valid(Game.df_run_save), "the run start saves a checkpoint")
	sh._process(0.05)
	check(df.hud.visible and df.controls.enabled, "in play: HUD + controls on")

	# ---------------- PAUSE
	sh.t = 1.0
	key(KEY_ESCAPE)
	check(sh.scr == "pause" and df.paused, "Esc pauses")
	check(not df.controls.enabled, "paused: the touch controls are off")
	df.set_process(true)
	var st0: float = df.sim_time
	await get_tree().process_frame
	await get_tree().process_frame
	check(df.sim_time == st0, "paused: the game clock stops")
	sh.t = 1.0
	key(KEY_ESCAPE)
	check(sh.scr == "" and not df.paused, "Esc again resumes")
	for k in 4:
		await get_tree().process_frame
	check(df.sim_time > st0, "resumed: the clock runs")
	df.set_process(false)
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_START
	jb.pressed = true
	sh._input(jb)
	check(sh.scr == "pause", "pad START pauses")
	sh.resume()
	df.quit_button.pressed.emit()
	check(sh.scr == "pause", "the II button pauses")
	sh.resume()
	sh.auto_pause()                          # (headless has no focus events: the notification path calls this)
	check(sh.scr == "pause", "losing focus pauses (a call, the lock button, another app)")
	sh.resume()

	# ---------------- SETTINGS
	sh._ret = "pause"
	sh._open("settings")
	var sids: Array = sh.items.map(func(it): return it.id)
	for want in ["sfx", "music", "assist", "replays", "invert", "fps", "vibe", "btn", "swap", "shake", "flash", "controls", "code", "reset", "training", "back"]:
		check(sids.has(want), "settings has %s" % want)
	var v0 := int(Game.dset("sfx"))
	sh._set_step("sfx", -1)
	check(int(Game.dset("sfx")) == v0 - 1, "SOUND steps down")
	Game.df_set.sfx = 0
	Game.apply_audio()
	check(not Game.sfx_on, "SOUND 0 = no sound")
	Game.df_set.sfx = 8
	Game.apply_audio()
	check(Game.sfx_on and AudioServer.get_bus_index("SFX") >= 0 and AudioServer.get_bus_index("Music") >= 0, "the SFX + Music buses exist")
	# invert pitch
	df.controls.pitch = 0.0
	Input.action_release("ui_up")
	df.controls.pitch = 1.0
	df._read_inputs()
	var pin0: float = df.player.pitch_in
	sh._set_step("invert", 1)
	df._read_inputs()
	check(pin0 > 0.5 and df.player.pitch_in < -0.5, "INVERT PITCH flips the stick")
	sh._set_step("invert", 1)
	df.controls.pitch = 0.0
	# swap: buttons on the left
	df.controls.size = Vector2(1600, 900)
	var bx0: float = df.controls.button_centers().boost.x
	sh._set_step("swap", 1)
	var bx1: float = df.controls.button_centers().boost.x
	check(bx0 > 800.0 and bx1 < 800.0, "BUTTONS ON LEFT mirrors the touch buttons")
	sh._set_step("swap", 1)
	# button size
	Game.df_set.btn = "L"
	check(df.btn_k() > 1.0, "BUTTON SIZE L is bigger")
	Game.df_set.btn = "M"
	# shake + flash
	Game.df_set.shake = 0
	df._shake = 1.0
	var cam0: Vector3 = df._cam_pos
	df._update_camera(0.0)
	check(DfGame_shake_k() == 0.0, "SCREEN SHAKE OFF = no shake")
	Game.df_set.shake = 2
	Game.df_set.flash = 0
	df._white_flash = 1.0
	df._update_hud(0.016)
	check(df.flash_rect.color.a < 0.2, "FLASHES MIN dims the white flash (a %.2f)" % df.flash_rect.color.a)
	Game.df_set.flash = 2
	df._white_flash = 0.0
	# assist
	var as0: bool = Game.df_assist
	sh._set_step("assist", 1)
	check(Game.df_assist != as0 and df.player.assist == Game.df_assist, "ASSIST switches live")
	sh._set_step("assist", 1)
	# navigation in the 2-column grid
	sh.sel = sids.find("sfx")
	var right := sh._nav_from(sh.sel, Vector2.RIGHT)
	check(String(sh.items[right].id) == "btn", "RIGHT from SOUND goes to the next column (BUTTON SIZE)")
	var down := sh._nav_from(sh.sel, Vector2.DOWN)
	check(String(sh.items[down].id) == "music", "DOWN from SOUND goes to MUSIC")
	sh._back()
	check(sh.scr == "pause", "BACK from settings returns to the pause menu")
	sh.resume()

	# ---------------- the CHECKPOINT (a mid-run save)
	df.bases_down = [0, 1]
	df.portals_done = [2]
	df.give_card("lance")
	df.score = 4321.0
	df.sim_time = 600.0
	df.waves_cleared = 5
	df.queen_done = true
	df._add_ally("IRON SHRIKE")
	sh.save_checkpoint()
	var snap: Dictionary = Game.df_run_save.duplicate(true)
	check(DfRecords.valid(snap) and int(snap.seed) == df.world_seed, "the checkpoint keeps the world seed")
	var seed0: int = df.world_seed
	var isl0: Vector3 = df.world.islands[0].pos
	df.begin_run(snap)
	check(df.world_seed == seed0 and df.world.islands[0].pos == isl0, "CONTINUE rebuilds the same world")
	check(df.bases_down.has(0) and df.bases_down.has(1) and df.portals_done.has(2), "CONTINUE: bases + portals back")
	check(df.has_card("lance") and int(df.score) == 4321 and is_equal_approx(df.sim_time, 600.0), "CONTINUE: cards, score, time back")
	check(df.queen_done and df.allies.size() == 1, "CONTINUE: the Queen stays down, the ally flies with you")
	check(df.wave == 5, "CONTINUE: the next wave is the one after the last cleared")
	df.wave = 5
	df._next_wave()
	check(df.boss == null, "CONTINUE: a taken base 0 keeps the gunship down on its boss wave")
	# quit to title keeps it; the title offers CONTINUE
	sh.open_pause()
	sh._activate(sh.items.map(func(it): return it.id).find("quit"))
	check(sh.scr == "confirm", "QUIT TO TITLE asks first")
	sh._activate(0)
	tick_shell(1.0)
	check(sh.scr == "title" and df.attract, "QUIT -> the title (attract again)")
	check(DfRecords.valid(Game.df_run_save), "QUIT keeps the checkpoint")
	sh.sub = "menu"
	sh._build()
	check(String(sh.items[0].id) == "continue", "the title offers CONTINUE first")
	sh._activate(0)
	tick_shell(1.0)
	check(sh.scr == "" and df.bases_down.size() == 2 and not df.attract, "CONTINUE resumes the saved run")

	# ---------------- run end: crash -> RUN OVER -> initials -> the board
	Game.df_board = []
	df.score = 9000.0
	df.player.hp = 0.0
	df._crash()
	sim(4.0)
	check(df.state == "over", "the crash ends the run")
	check(sh.scr == "over", "the shell shows RUN OVER")
	check(not DfRecords.valid(Game.df_run_save), "a run over clears the checkpoint")
	check(int(sh.end.score) == 9000 and bool(sh.end.best_score) == (9000 > 0), "the end screen has the score")
	sh.t = 1.0
	sh._activate(0)
	check(sh.scr == "initials", "a high score asks for initials")
	sh.t = 1.0
	for ch in ["Z", "A", "P"]:
		var ke := InputEventKey.new()
		ke.pressed = true
		ke.unicode = ch.unicode_at(0)
		ke.keycode = OS.find_keycode_from_string(ch)
		sh._input(ke)
	check(sh._ini == "ZAP", "typed initials (%s)" % sh._ini)
	sh._submit_initials()
	check(sh.scr == "board" and sh.board_hi == 0 and String(Game.df_board[0].i) == "ZAP", "the board shows your row (1st)")
	check(Game.df_last_ini == "ZAP", "the initials are remembered for next time")
	# arrows: up / down change a letter
	sh._open("initials")
	sh._ini = "AAA"
	sh._ini_i = 0
	sh._ini_letter(1)
	check(sh._ini == "BAA", "UP changes the letter")
	sh._ini_letter(-1)
	sh._ini_letter(-1)
	check(sh._ini == ".AA", "letters wrap round")
	# FLY AGAIN
	sh._open("board")
	sh._activate(0)
	tick_shell(1.0)
	check(sh.scr == "" and df.state == "intro" and not df.attract, "FLY AGAIN starts a new run")

	# ---------------- VICTORY (until the final boss: catching the prism wins)
	var clears0: int = Game.df_clears
	df.score = 20000.0
	df.sim_time = 900.0
	df._win()
	check(df.state == "over" and df.won, "the run is won")
	tick_shell(1.0)
	check(sh.scr == "victory", "the shell shows RUN CLEAR")
	check(Game.df_clears == clears0 + 1 and String(sh.end.medal) == "gold", "a clear counts, gold under %d min" % int(DfRecords.GOLD_T / 60.0))
	check(Game.df_best_time > 0.0 and Game.df_best_time <= 900.0, "the best time is kept")
	sh.t = 1.0
	sh._activate(0)
	check(sh.scr == "credits", "victory -> the credits")
	var joined := "\n".join(sh._cred)
	check(joined.contains("LICENCES") and joined.contains("Godot Engine contributors"), "the credits carry the Godot licence")
	check(joined.contains("FreeType") or joined.contains("FREETYPE"), "the credits carry the third-party licences")
	sh._credits_done()
	check(sh.scr == "initials" or sh.scr == "board", "after the credits: initials / the board")
	check(Game.df_clears >= 1, "a cleared run unlocks START ZONE")
	sh.open_title(true)
	sh._build()
	check(sh.items.map(func(it): return it.id).has("zone"), "START ZONE shows after a clear")

	# ---------------- start zone
	Game.df_set.zone = 2
	df.begin_run({})
	check(DfWorld.zone_of(df.player.position) == 2, "START: SKY ISLES puts you in zone 2")
	Game.df_set.zone = 0

	# ---------------- SAVE CODE round trip
	Game.df_best_score = 77777
	var code := DfShell.export_code()
	check(code.begins_with(DfShell.CODE_TAG), "an export code")
	Game.df_best_score = 1
	check(DfShell.import_code(code) and Game.df_best_score == 77777, "the code loads the save back")
	check(not DfShell.import_code("CDV1:garbage") and not DfShell.import_code("hello"), "a bad code is refused")

	# ---------------- the first-run TRAINING (1.0 item 8)
	Game.df_tut_done = false
	df.begin_run({})
	check(df.tut_on and df.tut_i == 0, "the first run starts with training")
	var tm0: float = df._timer
	df.player.turn = 1.0
	for k in 30:
		df._tut_tick(1.0 / 30.0)
	df.sim_step(1.0 / 30.0)
	check(df.state == "intro" and df._timer >= tm0 - 0.001, "training: the first wave waits")
	df.player.turn = 1.0                     # sim_step read the (empty) input again
	for k in 30:
		df._tut_tick(1.0 / 30.0)
	check(df.tut_i == 1, "STEER done -> CLIMB")
	df.player.turn = 0.0
	df.player.pitch_in = 1.0
	for k in 40:
		df._tut_tick(1.0 / 30.0)
	check(df.tut_i == 2, "CLIMB done -> BOOST")
	df.player.boosting = true
	for k in 35:
		df._tut_tick(1.0 / 30.0)
	df.player.boosting = false
	check(df.tut_i == 3, "BOOST done -> DRIFT")
	df.player.drift = true
	df.player.turn = 1.0
	for k in 30:
		df._tut_tick(1.0 / 30.0)
	df.player.drift = false
	df.player.turn = 0.0
	check(df.tut_i == 4, "DRIFT done -> SPIN")
	df.player.roll_in = 1
	df.player.step(1.0 / 30.0)
	df._tut_tick(1.0 / 30.0)
	check(df.tut_i == 5, "SPIN done -> LASER")
	df._tut_tick(1.0 / 30.0)
	check(df._tut_drone != null and df.enemies.has(df._tut_drone), "LASER: a still drone appears")
	check(df._tut_drone.hp >= df.TUT_DRONE_HP, "LASER: the drone has %.0f hp (the guns cannot kill it)" % df._tut_drone.hp)
	var tu_d0: DfPlane = df._tut_drone
	tu_d0.alive = false                                   # killed, but NOT by the laser
	df._tut_tick(1.0 / 30.0)
	check(df.tut_i == 5 and df._tut_drone != tu_d0 and df._tut_drone.alive, "T: a drone killed by anything but the laser comes back")
	var tu_d1: DfPlane = df._tut_drone
	df.player.yaw += PI                                   # leave it behind
	for k in int(30 * (df.TUT_BEHIND_T + 0.5)):
		df._tut_tick(1.0 / 30.0)
	check(df._tut_drone != tu_d1 and df._tut_drone.alive, "T: a drone left behind respawns ahead")
	df._tut_drone.set_meta2("by_laser", true)
	df._tut_drone.alive = false
	df._tut_tick(1.0 / 30.0)
	check(df.tut_i == 6 and df._tut_drones.size() == 3, "laser kill -> LOCK-ON: 3 drones")
	df._tut_drones[0].set_meta2("by_laser", true)
	df._tut_drones[0].alive = false
	df._tut_tick(1.0 / 30.0)
	check(df.tut_i == 6 and df._tut_drones.size() == 3 and df._tut_drones[0].alive, "LOCK-ON: one single shot does not count, the 3 come back")
	for tu_e in df._tut_drones:
		tu_e.set_meta2("by_laser", true)
		tu_e.alive = false
	df.lock.chain_hits = 3
	df._tut_tick(1.0 / 30.0)
	check(df.tut_i == 7, "LOCK-ON: all 3 in one chain -> GOAL")
	for k in 30 * 4 + 2:
		df._tut_tick(1.0 / 30.0)
	check(not df.tut_on and Game.df_tut_done and df._tut_drones.is_empty(), "GOAL read: training done, the drones are gone")
	# SAFE: no damage, no crash on the ground
	Game.df_tut_done = false
	df.begin_run({})
	check(df.player.position.y - df.world.ground_y(df.player.position) >= df.TUT_ALT - 1.0 and Game.radio_quiet, "training starts high, the radio quiet")
	var tu_hp: float = df.player.hp
	df._hit_player(50.0, false)
	check(df.player.hp == tu_hp, "training: no damage")
	df.player.position.y = df.world.ground_y(df.player.position) + 0.5
	df.sim_step(1.0 / 30.0)
	check(df.state != "crash" and df._tut_saves >= 1 and df.player.position.y > df.world.ground_y(df.player.position) + 30.0, "training: the ground = PULL UP!, not a crash")
	df.tut_skip()
	check(not Game.radio_quiet, "skip: the radio is back")
	Game.df_tut_done = false
	df.begin_run({})
	df.tut_skip()
	check(not df.tut_on and Game.df_tut_done, "SKIP TRAINING ends it")
	var tst: Dictionary = {}
	Game.df_tut_done = false
	df.begin_run({})
	tst = df.tut_step()
	check(not tst.is_empty() and String(tst.title) == "STEER", "the training panel text")
	df.tut_skip()

	# ---------------- RESTART asks, then starts fresh
	sh._close()
	sh.open_pause()
	sh._activate(sh.items.map(func(it): return it.id).find("restart"))
	check(sh.scr == "confirm", "RESTART asks first")
	sh._activate(1)
	check(sh.scr == "pause", "NO goes back to the pause menu")
	sh.resume()

	print("shell_test: %d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)

func DfGame_shake_k() -> float:
	return df.SHAKE_K[clampi(int(Game.dset("shake")), 0, 2)]
