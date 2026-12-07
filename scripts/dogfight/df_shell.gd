class_name DfShell
extends Control
## THE SHELL (docs/shell.md): everything round the flying. T (2026-12-04): "High impact Demos
## should play on title screen yes all of the above high score board with 3 initials, top 3 are
## stylized bronze silver golds". Screens: SPLASH -> TITLE (attract demos play behind it) ->
## a run -> PAUSE (button / Esc / P / pad Start / the app loses focus) -> RUN OVER or VICTORY ->
## 3 INITIALS -> the HIGH SCORE BOARD. Also SETTINGS, CONTROLS, SAVE CODE, RECORDS, CREDITS.
##
## It lives in DfGame's pixel HUD layer (DfPix): 1 shell pixel = 1 world pixel, the pixel font,
## chunky panels, Bayer-dither fades (df_dither.gdshader). Layout in UI units (720 tall).
## Input: touch, mouse, keys (arrows / WASD, Enter / Space, Esc / Backspace) and a pad (d-pad /
## left stick, A, B, Start) on every screen. The world does not pause the tree: DfGame.paused
## stops the game clock.

const PX := DfPix.PX
# ---- the palette (the HUD's): dark ink panels, cream text, yellow / orange highlight
const INK := Color("12101a")
const PANEL := Color("1d1a2e")
const PANEL_HI := Color("2a2640")
const EDGE := Color("4a4466")
const CREAM := Color("e8dcc0")
const DIM := Color("8a84a8")
const YEL := Color("ffe14a")
const ORANGE := Color("f26a1b")
const CYAN := Color("39f3ff")
const RED := Color("ff3b4f")
const GREEN := Color("5cff8a")
## Metal bands for the top 3 (T: "top 3 are stylized bronze silver golds"): light, mid, dark, deep.
const GOLD := [Color("fff6b0"), Color("ffd23a"), Color("c98a0e"), Color("6e4304")]
const SILVER := [Color("ffffff"), Color("cfd8e6"), Color("8c98ac"), Color("4a5266")]
const BRONZE := [Color("ffd2a8"), Color("e0894a"), Color("9e5228"), Color("552a12")]
const RAINBOW := [Color("ff3b4f"), Color("ff9a2e"), Color("ffe14a"), Color("5cff8a"), Color("39f3ff"), Color("b48cff")]

## ATTRACT MODE (T: "High impact Demos should play on title screen"): the scripted demos, one
## after another, silent, no records. ATTRACT_T s each; the board shows every ATTRACT_BOARD demos.
const ATTRACT := ["dragon", "bossko", "warp", "rings", "mill", "queen_attack", "rainbow", "volcano"]
const ATTRACT_T := 8.0              # the logo demo (then the montage)
## ARCADE MONTAGE (T 2026-12-06: "a title screen demo that shows 2-3 second demos in many scenes
## like an arcade screen"): after the logo demo, MONTAGE_RUN clips with hard cuts and a caption,
## then the board. Each pass goes on down the list (all clips in ~3 passes).
## A clip: d = demo, seg = segment level (0-4), at = s run on to the action, t = s on screen,
## cam = the cinematic shot (DfGame.CINE_SHOTS), side = +1 / -1 (which side), n = the caption. Skip-in times were picked
## from probe frames (rainbow + allies were dropped: the gate / the wingmen never read in 2.5 s).
const MONTAGE := [
	{"d": "dragon", "at": 8.0, "t": 2.2, "cam": "two", "n": "THE SNAKE DRAGON"},
	{"seg": 4, "at": 8.0, "cam": "front", "n": "WARP TUNNEL"},
	{"d": "rings_corkscrew", "at": 1.5, "t": 2.2, "cam": "into_frame", "n": "RING COURSE"},
	{"d": "queen_attack", "at": 4.0, "cam": "two", "side": -1.0, "n": "THE QUEEN"},
	{"seg": 0, "at": 12.0, "cam": "low", "n": "LAVA TUBES"},
	{"d": "volcano", "at": 3.0, "cam": "wide", "n": "THE VOLCANO WAKES"},
	{"d": "lockon", "at": 4.0, "cam": "chase", "n": "LOCK-ON"},
	{"d": "beach", "at": 2.0, "cam": "wide", "side": -1.0, "n": "ISLANDS"},
	{"d": "mill", "at": 10.0, "cam": "two", "n": "THE MILLSTONE"},
	{"seg": 1, "at": 12.0, "cam": "side", "side": -1.0, "n": "DEEP SPACE"},
	{"d": "kami", "at": 2.0, "cam": "into_frame", "side": -1.0, "n": "KAMIKAZE"},
	{"d": "koi", "at": 1.5, "cam": "two", "side": -1.0, "n": "SKY KOI"},   # (later than ~5 s the jet climbs over the 300 m ceiling: a white sky)
	{"seg": 2, "at": 10.0, "cam": "wide", "n": "CLOUD RIVER"},
	{"d": "asteroid", "at": 5.0, "cam": "two", "side": -1.0, "n": "ASTEROID"},
	{"d": "boss", "at": 19.0, "cam": "two", "n": "THE GUNSHIP"},
	{"seg": 3, "at": 12.0, "cam": "front", "side": -1.0, "n": "SKYLINE"},
	{"d": "immelmann", "at": 1.0, "cam": "wide", "n": "IMMELMANN"},
	{"d": "sky", "at": 2.0, "cam": "wide", "side": -1.0, "n": "SKY ISLES"},
]
## The LOGO demo flies a slow shot too (T: "cinematic shots for everything in the video").
const LOGO_SHOTS := ["orbit", "side", "front", "low"]
const LOGO_LIFT := 0.45              # the logo demo looks above the jet: the jet flies UNDER the logo, not behind it
const CLIP_T := 2.5                  # s per clip (a clip may set its own "t")
const MONTAGE_RUN := 8               # clips per pass
const CUT_FLASH := 0.07              # s of black at a cut (hides the run-on frame)
const ATTRACT_BOARD := 2
const BOARD_SHOW_T := 7.0
const MENU_IDLE_T := 30.0            # the title menu goes back to "press start" after this
const SPLASH_T := 1.8
const WIPE_T := 0.42                 # the pixel wipe: in, swap, out
const INPUT_DELAY := 0.18            # a new screen ignores input this long (one tap = one action)
const ROW_H := 66.0                  # a menu row (a thumb on the phone: ~36 px)
const CRED_SPEED := 46.0             # credits scroll, UI units / s (held = x6)
const ZONE_NAMES := ["ISLANDS", "ALIEN HIVE", "SKY ISLES", "ZONE 4"]

var game: Node                       # DfGame (the dogfight scene script has no class_name)
var scr := ""                        # "" = playing; splash title pause settings controls code confirm records credits over initials board victory
var sub := ""                        # title: press | menu | board
var sel := 0
var items: Array = []                # {id, text, kind: btn | val | bar | up | dn, r: Rect2, val, slot}
var t := 0.0                         # real s on this screen
var _ret := ""                       # where settings / controls / code / records / credits go back to
var _confirm := {}                   # {title, text, yes: Callable, no: Callable}
var _toast := ""
var _toast_t := 0.0
var _last_tap := 0
var _pad_latch := Vector2.ZERO
var _held_fast := false
# the wipe + the dim (Bayer dither)
var _wipe: ColorRect
var _dim: ColorRect
var _wipe_t := -1.0
var _wipe_fn: Callable
var _wipe_fired := false
var _dim_a := 0.0
# attract
var _att_i := 0
var _att_t := 0.0
var _att_n := 0
var _clip_i := 0                     # the montage: next clip (goes on across passes)
var _clip_k := 0                     # clips shown in this pass
var _clip_t := CLIP_T                # this clip's time on screen
var _cut_t := 0.0                    # the cut's black flash
var _idle := 0.0
# run end
var end := {}                        # DfGame.last_end
var _ini := "AAA"
var _ini_i := 0
var board_hi := -1                   # the row you just made (it blinks)
var _after_credits := ""
var _cred: PackedStringArray = []
var _cred_y := 0.0
var _code_edit: LineEdit
var _logo: Texture2D = null
## THE SHELL SCALE: touch screens draw everything at 2x (one canvas transform: a 2x step keeps
## every pixel on the grid). The UI is 1280 units tall on PC and phone; on an iPhone held
## sideways 1 unit is ~0.3 css px, so a 1x 66-unit row would be ~20 px (too small for a thumb).
## Layout and input work in DESIGN units = UI units / U.
var U := 1.0
func dsize() -> Vector2:
	return size / U

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh: Shader = load("res://scripts/dogfight/df_dither.gdshader")
	_dim = ColorRect.new()                         # a FLAT dim in 10% steps (a dither over a moving world read as a screen door)
	_dim.color = Color(INK, 0.0)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.show_behind_parent = true                 # under the shell's own drawing
	add_child(_dim)
	_wipe = ColorRect.new()
	_wipe.material = ShaderMaterial.new()
	(_wipe.material as ShaderMaterial).shader = sh
	(_wipe.material as ShaderMaterial).set_shader_parameter("sweep", 0.6)
	_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wipe.z_index = 10
	_wipe.visible = false
	add_child(_wipe)
	_code_edit = LineEdit.new()
	_code_edit.visible = false
	_code_edit.placeholder_text = "PASTE A SAVE CODE HERE"
	_code_edit.add_theme_font_override("font", DfPix.font())
	_code_edit.add_theme_font_size_override("font_size", DfPix.size(27))
	add_child(_code_edit)
	if ResourceLoader.exists("res://art/ui/title_logo.png"):
		_logo = load("res://art/ui/title_logo.png")
	game.finished.connect(_on_finished)
	game.checkpoint.connect(save_checkpoint)
	game.victory.connect(_on_victory)
	_web_hooks()

# =====================================================================
# Flow
# =====================================================================
## The real boot (main.gd): the splash, then the title with the attract demos.
func boot(splash := true) -> void:
	_att_i = 0
	_attract_next()
	if splash:
		_open("splash")
	else:
		open_title()

func open_title(menu := false) -> void:
	if not game.attract:
		_attract_next()
	_open("title")
	sub = "menu" if menu else "press"
	_idle = 0.0
	if menu:
		sel = 0

func covering() -> bool:             # the radio pop-up hides while a screen is up
	return scr != ""

func playing_run() -> bool:
	return game.demo == "" and not game.attract and game.state in ["intro", "wave", "break", "crash", "replay"] and game.world != null

func open_pause() -> void:
	if scr != "" or not playing_run() or game.paused:
		return
	game.paused = true
	game.controls.release_all()
	Sfx.stop_loops()
	save_checkpoint()
	_open("pause")
	Sfx.play("ui_back", -6.0, 0.0)

## Lost focus (a call, the lock button, another app or tab): pause + save the checkpoint.
func auto_pause() -> void:
	if scr == "" and playing_run():
		open_pause()
	elif playing_run():
		save_checkpoint()

func resume() -> void:
	game.paused = false
	game._tick_acc = 0.0
	_close()

func _open(name: String) -> void:
	scr = name
	t = 0.0
	sel = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	if game.controls != null:
		game.controls.release_all()
		game.controls.enabled = false
	_code_edit.visible = false
	Game.radio_quiet = true
	_build()
	queue_redraw()

func _close() -> void:
	scr = ""
	sub = ""
	items = []
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_code_edit.visible = false
	Game.radio_quiet = false
	if game.controls != null:
		game.controls.enabled = game.state != "crash" and game.state != "over"
	queue_redraw()

## The pixel wipe: cover -> fn() -> uncover.
func wipe_to(fn: Callable) -> void:
	if _wipe_t >= 0.0:
		return
	_wipe_t = 0.0
	_wipe_fn = fn
	_wipe_fired = false
	_wipe.visible = true

func _begin_run(snap: Dictionary) -> void:
	wipe_to(func() -> void:
		Game.sfx_attract_mute = false
		_close()
		game.begin_run(snap))

func _to_title(menu := true) -> void:
	wipe_to(func() -> void:
		game.paused = false
		open_title(menu))

# ---------------------------------------------------------------- attract mode
func _clip_next() -> void:
	var c: Dictionary = MONTAGE[_clip_i % MONTAGE.size()]
	_clip_i += 1
	_clip_k += 1
	_att_t = 0.0
	_clip_t = float(c.get("t", CLIP_T))
	_cut_t = CUT_FLASH
	game.attract_clip(c)
func clip_name() -> String:
	return String(MONTAGE[(_clip_i - 1 + MONTAGE.size()) % MONTAGE.size()].get("n", ""))
func _attract_next() -> void:
	var name: String = ATTRACT[_att_i % ATTRACT.size()]
	_att_i += 1
	_att_n += 1
	_att_t = 0.0
	game.attract_run(name)
	game.cine_shot(LOGO_SHOTS[_att_i % LOGO_SHOTS.size()], 1.0 if _att_i % 2 == 0 else -1.0)
	game.cine_lift = LOGO_LIFT

# ---------------------------------------------------------------- the checkpoint (DfRecords)
func save_checkpoint() -> void:
	if not playing_run() or game.state == "crash" or game.won:
		return
	Game.df_run_save = DfRecords.snapshot(game)
	if Game.autosave_enabled:
		Game.save_game()

# ---------------------------------------------------------------- run end
func _on_finished(_txt: String) -> void:
	if not Game.dogfight_focus:
		return                               # the old minigame path: main.gd's popup
	if game.attract:
		if scr == "title" and sub == "clips":
			_clip_next()                     # a clip's demo ended early: cut to the next clip
		else:
			_attract_next()                  # a demo ended (bossko: the KO): the next one
		return
	if game.demo != "":
		return
	end = game.last_end.duplicate()
	if Game.autosave_enabled:
		Game.save_game()
	_open("over")

func _on_victory() -> void:
	if not Game.dogfight_focus:
		return
	end = game.last_end.duplicate()
	var medal := DfRecords.medal_for(float(end.get("time", 0.0)))
	end["medal"] = medal
	Game.df_clears += 1
	Game.df_medals[medal] = int(Game.df_medals.get(medal, 0)) + 1
	if Game.df_best_time <= 0.0 or float(end.time) < Game.df_best_time:
		Game.df_best_time = float(end.time)
		end["best_time"] = true
	if Game.autosave_enabled:
		Game.save_game()
	wipe_to(func() -> void: _open("victory"))

func _after_stats() -> void:
	if DfRecords.qualifies(int(end.get("score", 0))):
		_ini = Game.df_last_ini
		_ini_i = 0
		_open("initials")
	else:
		board_hi = -1
		_open("board")

func _submit_initials() -> void:
	_ini = DfRecords.clean_ini(_ini)
	Game.df_last_ini = _ini
	board_hi = DfRecords.insert({"i": _ini, "s": int(end.get("score", 0)), "p": int(end.get("progress", 0)),
		"t": float(end.get("time", 0.0)), "win": bool(end.get("win", false)), "d": int(Time.get_unix_time_from_system())})
	if Game.autosave_enabled:
		Game.save_game()
	Sfx.play("win", -4.0, 0.0)
	_open("board")

# =====================================================================
# Per frame
# =====================================================================
func _process(delta: float) -> void:
	var d := delta / maxf(Engine.time_scale, 0.01)          # real time: the KO slow-mo must not slow menus
	U = 2.0 if DfControls.touch_ui() else 1.0
	t += d
	_toast_t = maxf(0.0, _toast_t - d)
	if _wipe_t >= 0.0:
		_wipe_t += d
		var k := _wipe_t / WIPE_T
		var amt := clampf(k * 2.0, 0.0, 1.0) if k < 0.5 else clampf(2.0 - k * 2.0, 0.0, 1.0)
		if k >= 0.5 and not _wipe_fired:
			_wipe_fired = true
			if _wipe_fn.is_valid():
				_wipe_fn.call()
		(_wipe.material as ShaderMaterial).set_shader_parameter("amount", amt)
		if k >= 1.0:
			_wipe_t = -1.0
			_wipe.visible = false
	# the dim: a dither over the world (pause / end screens); the title keeps the demo bright
	var want_dim := 0.0
	match scr:
		"pause", "settings", "controls", "code", "confirm":
			want_dim = 0.6
		"records", "over", "initials", "board", "victory":
			want_dim = 0.7
		"credits":
			want_dim = 0.85
		"splash":
			want_dim = 1.0
		"title":
			want_dim = 0.6 if sub == "board" else (0.3 if sub == "menu" else 0.0)
	_dim_a = move_toward(_dim_a, want_dim, d * 3.0)
	_dim.color = Color(INK, snappedf(_dim_a, 0.1))
	_dim.visible = _dim_a > 0.04
	# the HUD: on in play and under PAUSE (and its settings); off on the title and the end screens
	var show_hud: bool = not game.attract and (scr == "" or scr == "pause" or (_ret == "pause" and scr in ["settings", "controls", "code", "confirm"]))
	if game.hud.visible != show_hud:
		game.hud.visible = show_hud
	match scr:
		"splash":
			if t > SPLASH_T:
				_splash_done()
		"title":
			_att_t += d
			_cut_t = maxf(0.0, _cut_t - d)
			if sub == "press" and _att_t > ATTRACT_T and _wipe_t < 0.0:
				sub = "clips"                    # the logo demo -> the arcade montage
				_clip_k = 0
				_clip_next()
			elif sub == "clips" and _att_t > _clip_t:
				if _clip_k >= MONTAGE_RUN:
					sub = "board"                # the last clip flies on (dimmed) under the board
					t = 0.0
				else:
					_clip_next()                 # a hard cut, arcade style
			elif sub == "board" and t > BOARD_SHOW_T and _wipe_t < 0.0:
				_att_n += 1
				wipe_to(func() -> void:
					sub = "press"
					_attract_next())
			if sub == "menu":
				_idle += d
				if _idle > MENU_IDLE_T:
					sub = "press"
					_build()
		"credits":
			_cred_y += CRED_SPEED * d * (6.0 if _held_fast else 1.0)
			if _cred_y > _cred_h() + dsize().y * 0.5:
				_credits_done()
		"pause":
			if game.player != null and not game.paused:
				game.paused = true
	if scr != "" or _toast_t > 0.0 or (game.tut_on and game.state != "over"):
		_build()
		queue_redraw()
	_code_edit_layout()

func _splash_done() -> void:
	if scr == "splash":
		wipe_to(func() -> void: open_title())
		scr = "splash_out"

# =====================================================================
# Items (the menu rows of each screen)
# =====================================================================
func _btn(id: String, text: String, r: Rect2, kind := "btn") -> Dictionary:
	return {"id": id, "text": text, "kind": kind, "r": r, "val": "", "slot": -1}

func _column(ids: Array, texts: Array, cx: float, top: float, w: float, h := ROW_H, gap := 8.0) -> Array:
	var out: Array = []
	for i in ids.size():
		out.append(_btn(ids[i], texts[i], _snap_r(Rect2(cx - w * 0.5, top + i * (h + gap), w, h))))
	return out

func _build() -> void:
	var W := dsize().x
	var H := dsize().y
	var keep := sel
	items = []
	match scr:
		"title":
			if sub == "menu":
				var ids: Array = []
				var tx: Array = []
				if DfRecords.valid(Game.df_run_save):
					ids.append("continue")
					tx.append("CONTINUE RUN %d" % int(Game.df_run_save.get("run", 0)))
				ids.append_array(["fly"])
				tx.append_array(["FLY"])
				if Game.df_clears > 0:
					ids.append("zone")
					tx.append("START: %s" % ZONE_NAMES[clampi(int(Game.dset("zone")), 0, 3)])
				ids.append_array(["records", "settings", "credits"])
				tx.append_array(["RECORDS", "SETTINGS", "CREDITS"])
				var top := H * 0.36
				items = _column(ids, tx, W * 0.5, top, 480.0, minf(ROW_H, (H - top - 30.0) / ids.size() - 8.0))
				for it in items:
					if it.id == "zone":
						it.kind = "val"
		"pause":
			var pid := ["resume", "settings", "restart", "quit"]
			var ptx := ["RESUME", "SETTINGS", "RESTART RUN", "QUIT TO TITLE"]
			if game.tut_on:
				pid.insert(1, "skip")
				ptx.insert(1, "SKIP TRAINING")
			items = _column(pid, ptx, _left_x() + 230.0, H * 0.1 + 100.0, 420.0, minf(ROW_H, (H * 0.74 - 100.0) / pid.size() - 8.0))
		"settings":
			_build_settings(W, H)
		"controls", "records":
			items = [_btn("back", "BACK", _snap_r(Rect2(W * 0.5 - 150.0, H - ROW_H - 24.0, 300.0, ROW_H)))]
		"code":
			items = _column(["copy", "paste", "load", "back"], ["COPY MY SAVE CODE", "PASTE A CODE", "LOAD THE PASTED CODE", "BACK"],
				W * 0.5, H * 0.3, 560.0)
		"confirm":
			items = [_btn("yes", "YES", _snap_r(Rect2(W * 0.5 - 330.0, H * 0.58, 300.0, ROW_H))),
				_btn("no", "NO", _snap_r(Rect2(W * 0.5 + 30.0, H * 0.58, 300.0, ROW_H)))]
			keep = 1 if t < 0.05 else keep              # NO is the safe default
		"credits":
			items = [_btn("back", "SKIP", _snap_r(Rect2(W - 220.0 - _safe_r(), 24.0, 190.0, 60.0)))]
		"over", "victory":
			items = [_btn("next", "NEXT", _snap_r(Rect2(W * 0.5 - 170.0, H - ROW_H - 30.0, 340.0, ROW_H)))]
		"initials":
			var cw := 120.0
			var x0 := W * 0.5 - cw * 1.5
			var y0 := H * 0.36
			for i in 3:
				var up := _btn("up", "", _snap_r(Rect2(x0 + i * cw + 12.0, y0 - 78.0, cw - 24.0, 66.0)), "up")
				up.slot = i
				var dn := _btn("dn", "", _snap_r(Rect2(x0 + i * cw + 12.0, y0 + 132.0, cw - 24.0, 66.0)), "dn")
				dn.slot = i
				items.append(up)
				items.append(dn)
			items.append(_btn("ok", "OK", _snap_r(Rect2(W * 0.5 - 150.0, H - ROW_H - 30.0, 300.0, ROW_H))))
			keep = items.size() - 1 if t < 0.05 else keep
		"board":
			items = [_btn("again", "FLY AGAIN", _snap_r(Rect2(W * 0.5 - 330.0, H - ROW_H - 24.0, 310.0, ROW_H))),
				_btn("title", "TITLE", _snap_r(Rect2(W * 0.5 + 20.0, H - ROW_H - 24.0, 310.0, ROW_H)))]
	sel = clampi(keep, 0, maxi(0, items.size() - 1))

const SET_ROWS := [
	["sfx", "SOUND", "bar"], ["music", "MUSIC", "bar"], ["assist", "ASSIST", "val"], ["replays", "KO REPLAYS", "val"],
	["invert", "INVERT PITCH", "val"], ["fps", "SHOW FPS", "val"], ["vibe", "VIBRATION", "val"], ["training", "PLAY TRAINING", "btn"],
	["btn", "BUTTON SIZE", "val"], ["swap", "BUTTONS ON", "val"], ["shake", "SCREEN SHAKE", "val"], ["flash", "FLASHES", "val"],
	["controls", "CONTROLS", "btn"], ["code", "SAVE CODE", "btn"], ["reset", "RESET SAVE", "btn"], ["back", "BACK", "btn"],
]

func _build_settings(W: float, H: float) -> void:
	var cols := 2
	var rows := ceili(SET_ROWS.size() / float(cols))
	var top := 96.0
	var gap := 6.0
	var h := minf(ROW_H, (H - top - 20.0) / rows - gap)
	var cw := minf(600.0, (W - _safe_l() - _safe_r() - 80.0) / cols)
	var x0 := W * 0.5 - cw * cols * 0.5 - 10.0
	for i in SET_ROWS.size():
		var c := i / rows
		var r := i % rows
		var row: Array = SET_ROWS[i]
		var it := _btn(row[0], row[1], _snap_r(Rect2(x0 + c * (cw + 20.0), top + r * (h + gap), cw, h)), row[2])
		it.val = _set_val(row[0])
		items.append(it)

func _set_val(id: String) -> String:
	match id:
		"sfx", "music":
			return str(int(Game.dset(id)))
		"assist":
			return "ON" if Game.df_assist else "OFF"
		"replays":
			return "ON" if Game.df_replays else "OFF"
		"invert", "fps", "vibe":
			return "ON" if bool(Game.dset(id)) else "OFF"
		"btn":
			return {"S": "SMALL", "M": "MEDIUM", "L": "LARGE"}.get(String(Game.dset("btn")), "MEDIUM")
		"swap":
			return "LEFT" if bool(Game.dset("swap")) else "RIGHT"
		"shake":
			return ["OFF", "LOW", "FULL"][clampi(int(Game.dset("shake")), 0, 2)]
		"flash":
			return ["MIN", "LOW", "FULL"][clampi(int(Game.dset("flash")), 0, 2)]
	return ""

## Change one setting (dir +1 / -1). Saved at once.
func _set_step(id: String, dir: int) -> void:
	match id:
		"sfx", "music":
			Game.df_set[id] = clampi(int(Game.dset(id)) + dir, 0, 10)
			Game.apply_audio()
		"assist":
			Game.df_assist = not Game.df_assist
			if game.player != null:
				game.player.assist = Game.df_assist
		"replays":
			Game.df_replays = not Game.df_replays
		"invert", "vibe":
			Game.df_set[id] = not bool(Game.dset(id))
		"fps":
			Game.df_set.fps = not bool(Game.dset("fps"))
			DfProf.on = bool(Game.df_set.fps) or DfProf._detect()
		"btn":
			var order := ["S", "M", "L"]
			Game.df_set.btn = order[posmod(order.find(String(Game.dset("btn"))) + dir, 3)]
		"swap":
			Game.df_set.swap = not bool(Game.dset("swap"))
		"shake", "flash":
			Game.df_set[id] = posmod(int(Game.dset(id)) + dir, 3)
		"zone":
			Game.df_set.zone = posmod(int(Game.dset("zone")) + dir, 4)
	if Game.autosave_enabled:
		Game.save_game()

# =====================================================================
# Actions
# =====================================================================
func _activate(i: int, dir := 1) -> void:
	if i < 0 or i >= items.size():
		return
	var it: Dictionary = items[i]
	var id: String = it.id
	Sfx.play("ui_ok", -6.0, 0.0)
	match scr:
		"title":
			match id:
				"continue":
					_begin_run(Game.df_run_save)
				"fly":
					if DfRecords.valid(Game.df_run_save):
						_ask("NEW RUN?", "YOUR SAVED RUN %d IS LOST." % int(Game.df_run_save.get("run", 0)), func() -> void:
							Game.df_run_save = {}
							_begin_run({}), func() -> void: open_title(true))
					else:
						_begin_run({})
				"zone":
					_set_step("zone", dir)
				"records":
					_ret = "title"
					_open("records")
				"settings":
					_ret = "title"
					_open("settings")
				"credits":
					_after_credits = "title"
					_open_credits()
		"pause":
			match id:
				"resume":
					resume()
				"skip":
					game.tut_skip()
					resume()
				"settings":
					_ret = "pause"
					_open("settings")
				"restart":
					_ask("RESTART?", "THIS RUN IS LOST.", func() -> void:
						Game.df_run_save = {}
						game.paused = false
						_begin_run({}), func() -> void: _open("pause"))
				"quit":
					_ask("QUIT TO TITLE?", "YOUR RUN IS SAVED: CONTINUE IT FROM THE TITLE.", func() -> void:
						save_checkpoint()
						game.paused = false
						Game.minigame_active = false
						_to_title(true), func() -> void: _open("pause"))
		"settings":
			match id:
				"back":
					_back()
				"controls":
					_open("controls")
				"code":
					_open("code")
				"training":
					Game.df_tut_done = false
					if Game.autosave_enabled:
						Game.save_game()
					toast("TRAINING PLAYS ON YOUR NEXT RUN")
				"reset":
					_ask("RESET SAVE?", "ALL RECORDS, ACES, MEDALS AND SETTINGS ARE DELETED.", _reset_save, func() -> void: _open("settings"))
				_:
					_set_step(id, dir)
		"controls", "records":
			_back()
		"code":
			match id:
				"copy":
					var code := export_code()
					DisplayServer.clipboard_set(code)
					_code_edit.text = code
					_code_edit.visible = true
					toast("COPIED (OR SELECT THE TEXT AND COPY IT)")
				"paste":
					_code_edit.text = ""
					_code_edit.visible = true
					_code_edit.grab_focus()
				"load":
					if import_code(_code_edit.text):
						toast("SAVE LOADED")
						get_tree().reload_current_scene.call_deferred()
					else:
						toast("THAT CODE DOES NOT WORK")
				"back":
					_back()
		"confirm":
			var fn: Callable = _confirm.yes if id == "yes" else _confirm.no
			if fn.is_valid():
				fn.call()
		"credits":
			_credits_done()
		"over":
			_after_stats()
		"victory":
			_after_credits = "initials"
			_open_credits()
		"initials":
			match id:
				"up", "dn":
					_ini_i = int(it.slot)
					_ini_letter(1 if id == "up" else -1)
				"ok":
					_submit_initials()
		"board":
			match id:
				"again":
					_begin_run({})
				"title":
					_to_title(true)

func _back() -> void:
	Sfx.play("ui_back", -6.0, 0.0)
	match scr:
		"title":
			if sub == "menu":
				sub = "press"
		"pause":
			resume()
		"settings", "controls", "code", "records":
			if scr in ["controls", "code"]:
				_open("settings")
			elif _ret == "pause":
				_open("pause")
			else:
				open_title(true)
		"confirm":
			var fn: Callable = _confirm.no
			if fn.is_valid():
				fn.call()
		"credits":
			_credits_done()
		"initials":
			_ini_i = maxi(0, _ini_i - 1)

func _ask(title: String, text: String, yes: Callable, no: Callable) -> void:
	_confirm = {"title": title, "text": text, "yes": yes, "no": no}
	_open("confirm")
	sel = 1

func toast(text: String) -> void:
	_toast = text
	_toast_t = 2.4

func _ini_letter(dir: int) -> void:
	var L := DfRecords.LETTERS
	var chars := _ini.split("")
	var cur := L.find(chars[_ini_i])
	chars[_ini_i] = L[posmod(cur + dir, L.length())]
	_ini = "".join(chars)
	Sfx.play("tap", -10.0, 0.0)

func _reset_save() -> void:
	Game.wipe_save()
	Game.from_dict({})
	Game.df_run_save = {}
	Game.save_game()
	get_tree().reload_current_scene.call_deferred()

## SAVE CODE (Safari can wipe a web save after 7 days without a visit): the whole save as text.
const CODE_TAG := "CDV1:"
static func export_code() -> String:
	var raw := JSON.stringify(Game.to_dict()).to_utf8_buffer()
	return CODE_TAG + Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))

static func import_code(code: String) -> bool:
	var c := code.strip_edges().replace(" ", "").replace("\n", "")
	if not c.begins_with(CODE_TAG):
		return false
	var b64 := c.trim_prefix(CODE_TAG)
	var re := RegEx.create_from_string("^[A-Za-z0-9+/]+=*$")
	if b64.length() % 4 != 0 or re.search(b64) == null:      # not base64: refuse before the engine complains
		return false
	var bytes := Marshalls.base64_to_raw(b64)
	if bytes.is_empty():
		return false
	var raw := bytes.decompress_dynamic(8 * 1024 * 1024, FileAccess.COMPRESSION_DEFLATE)
	var data: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not data is Dictionary or not (data as Dictionary).has("v"):
		return false
	Game.from_dict(data)
	Game.save_game()
	return true

# ---------------------------------------------------------------- credits
func _open_credits() -> void:
	_cred = credits_lines(maxi(30, int((dsize().x - 120.0) / 19.0)))
	_cred_y = 0.0
	_open("credits")

func _cred_h() -> float:
	return _cred.size() * 36.0

func _credits_done() -> void:
	if scr != "credits":
		return
	if _after_credits == "initials":
		_after_credits = ""
		_after_stats()
	else:
		open_title(true)

## The credits + every licence the engine needs (Godot's MIT licence and its third-party parts).
const CREDITS := [
	"#CADAVIRE: DOGFIGHT", "",
	"*DIRECTION, DESIGN AND ART", "METARIDLEY", "",
	"*CODE", "CLAUDE (ANTHROPIC)", "",
	"*PIXEL FONT, SOUNDS, SPRITE STACKS", "MADE FOR THIS GAME WITH ITS OWN TOOLS", "",
	"*ENGINE", "GODOT ENGINE 4 (MIT LICENCE)", "",
	"#THANK YOU FOR PLAYING", "", "", "",
	"*(C) 2026 METARIDLEY. ALL RIGHTS RESERVED.", "", "",
	"#LICENCES", "",
]
static func credits_lines(wrap: int) -> PackedStringArray:
	var out := PackedStringArray()
	for l in CREDITS:
		out.append(l)
	out.append("*GODOT ENGINE")
	for l in _wrap(Engine.get_license_text(), wrap):
		out.append(l)
	out.append("")
	var used := {}
	for comp in Engine.get_copyright_info():
		out.append("*" + String(comp.get("name", "")).to_upper())
		for part in comp.get("parts", []):
			for cr in part.get("copyright", []):
				for l in _wrap("(C) " + String(cr), wrap):
					out.append(l)
			var lic := String(part.get("license", ""))
			out.append("LICENCE: " + lic)
			used[lic] = true
		out.append("")
	var info := Engine.get_license_info()
	for lic in info:
		out.append("*" + String(lic).to_upper())
		for l in _wrap(String(info[lic]), wrap):
			out.append(l)
		out.append("")
	return out

static func _wrap(text: String, n: int) -> PackedStringArray:
	var out := PackedStringArray()
	for para in text.split("\n"):
		var line := ""
		for w in para.split(" ", false):
			if line.length() + w.length() + 1 > n and line != "":
				out.append(line)
				line = ""
			line = (line + " " + w) if line != "" else w
		out.append(line)
	return out

# ---------------------------------------------------------------- debug (screenshots, tests)
func debug_board() -> void:
	Game.df_board = []
	var names := ["MRY", "ACE", "ZAP", "KOI", "RAY", "MOX", "BUG", "DOT", "JET", "SKY"]
	for i in 10:
		DfRecords.insert({"i": names[i], "s": 48000 - i * 4100 - (i * i) * 90, "p": 8 - i / 2, "t": 1100.0 + i * 140.0, "win": i < 2, "d": 0})

func debug_end(win: bool) -> Dictionary:
	return {"score": 31250, "time": 1394.0, "waves": 9, "kills": 61, "kos": 7, "progress": 8 if win else 5, "run": 12,
		"aces": [{"name": "IRON SHRIKE", "rank": 3}], "killer": {} if win else {"name": "ASH MANTIS", "rank": 2}, "win": win,
		"best_score": true, "best_wave": false, "best_prog": win, "medal": "silver"}

func debug_open(name: String) -> void:
	match name:
		"menu":
			boot(false)
			sub = "menu"
			_build()
		"title":
			boot(false)
		"montage":                           # straight into the arcade montage (frames / tests)
			boot(false)
			sub = "clips"
			_clip_k = 0
			_clip_next()
		"board_attract":
			boot(false)
			sub = "board"
		"pause", "training":
			game.begin_run({})
			if name == "training":
				game.tut_begin()
			else:
				await get_tree().create_timer(1.0).timeout      # let the world draw first (a real pause comes mid-flight)
				game.run_no = 12
				game.give_card("lance")
				game.give_card("flare")
				game.bases_down = [0, 2]
				game.portals_done = [1]
				open_pause()
		"over", "victory":
			end = debug_end(name == "victory")
			_open(name)
		"initials":
			end = debug_end(false)
			_ini = "ACE"
			_open("initials")
		"board":
			end = debug_end(false)
			board_hi = 3
			_open("board")
		"credits":
			_after_credits = "title"
			_open_credits()
		_:
			_ret = "title"
			_open(name)

# =====================================================================
# Input
# =====================================================================
func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	var jb := event as InputEventJoypadButton
	var jm := event as InputEventJoypadMotion
	if scr == "":
		if not playing_run():
			return
		if (k != null and k.pressed and not k.echo and k.keycode in [KEY_ESCAPE, KEY_P]) \
				or (jb != null and jb.pressed and jb.button_index == JOY_BUTTON_START):
			open_pause()
			get_viewport().set_input_as_handled()
		return
	if t < INPUT_DELAY or _wipe_t >= 0.0:
		return
	if _code_edit.visible and _code_edit.has_focus():
		if k != null and k.pressed and k.keycode == KEY_ESCAPE:
			_code_edit.release_focus()
		return
	var nav := Vector2.ZERO
	var ok := false
	var back := false
	if k != null:
		if scr == "credits":
			_held_fast = k.pressed and k.keycode in [KEY_DOWN, KEY_S, KEY_SPACE]
		if not k.pressed:
			return
		if scr == "initials" and k.unicode > 0 and not k.echo:
			var ch := String.chr(k.unicode).to_upper()
			if DfRecords.LETTERS.contains(ch) and ch != " ":
				var chars := _ini.split("")
				chars[_ini_i] = ch
				_ini = "".join(chars)
				_ini_i = mini(2, _ini_i + 1)
				Sfx.play("tap", -10.0, 0.0)
				get_viewport().set_input_as_handled()
				return
		match k.keycode:
			KEY_UP, KEY_W: nav = Vector2.UP
			KEY_DOWN, KEY_S: nav = Vector2.DOWN
			KEY_LEFT, KEY_A: nav = Vector2.LEFT
			KEY_RIGHT, KEY_D: nav = Vector2.RIGHT
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: ok = not k.echo
			KEY_ESCAPE, KEY_BACKSPACE: back = not k.echo
			KEY_P:
				back = scr == "pause" and not k.echo
	elif jb != null:
		if scr == "credits":
			_held_fast = jb.pressed and jb.button_index == JOY_BUTTON_DPAD_DOWN
		if not jb.pressed:
			return
		match jb.button_index:
			JOY_BUTTON_DPAD_UP: nav = Vector2.UP
			JOY_BUTTON_DPAD_DOWN: nav = Vector2.DOWN
			JOY_BUTTON_DPAD_LEFT: nav = Vector2.LEFT
			JOY_BUTTON_DPAD_RIGHT: nav = Vector2.RIGHT
			JOY_BUTTON_A: ok = true
			JOY_BUTTON_B: back = true
			JOY_BUTTON_START: ok = scr != "pause"; back = scr == "pause"
	elif jm != null and (jm.axis == JOY_AXIS_LEFT_X or jm.axis == JOY_AXIS_LEFT_Y):
		var v := jm.axis_value
		var ax := 0 if jm.axis == JOY_AXIS_LEFT_X else 1
		if absf(v) < 0.3:
			_pad_latch[ax] = 0.0
		elif absf(v) > 0.6 and _pad_latch[ax] == 0.0:
			_pad_latch[ax] = signf(v)
			nav = Vector2(signf(v), 0.0) if ax == 0 else Vector2(0.0, signf(v))
	else:
		return
	if nav == Vector2.ZERO and not ok and not back:
		return
	get_viewport().set_input_as_handled()
	_idle = 0.0
	if scr == "splash":
		_splash_done()
		return
	if scr == "title" and sub != "menu":
		sub = "menu"
		sel = 0
		_build()
		Sfx.play("ui_ok", -6.0, 0.0)
		return
	if back:
		_back()
		return
	if scr == "initials":
		if nav.y != 0.0:
			_ini_letter(1 if nav.y < 0.0 else -1)
		elif nav.x != 0.0:
			_ini_i = clampi(_ini_i + int(nav.x), 0, 2)
			Sfx.play("ui_move", -8.0, 0.0)
		elif ok:
			if _ini_i < 2:
				_ini_i += 1
			else:
				_submit_initials()
		return
	if ok:
		_activate(sel)
		return
	if items.is_empty():
		return
	var cur: Dictionary = items[sel]
	if nav.x != 0.0 and cur.kind in ["val", "bar"]:
		_activate(sel, int(nav.x))
		return
	sel = _nav_from(sel, nav)
	Sfx.play("ui_move", -8.0, 0.0)

## The nearest item in a direction (menus are columns, settings a grid, confirm a row).
func _nav_from(i: int, dir: Vector2) -> int:
	var c0: Vector2 = (items[i].r as Rect2).get_center()
	var best := i
	var bd := INF
	for j in items.size():
		if j == i:
			continue
		var c: Vector2 = (items[j].r as Rect2).get_center()
		var dv := c - c0
		if dv.dot(dir) <= 1.0:
			continue
		var along := absf(dv.dot(dir))
		var side := absf(dv.dot(Vector2(-dir.y, dir.x)))
		var score := along + side * 3.0
		if score < bd:
			bd = score
			best = j
	if best == i and dir.y != 0.0:            # wrap round a column
		best = posmod(i + int(dir.y), items.size())
	return best

func _gui_input(event: InputEvent) -> void:
	if scr == "":
		return
	var mm := event as InputEventMouseMotion
	if mm != null and mm.button_mask == 0:
		for i in items.size():
			if (items[i].r as Rect2).has_point(mm.position / U) and sel != i:
				sel = i
		return
	var pos := Vector2.INF
	var mb := event as InputEventMouseButton
	var st := event as InputEventScreenTouch
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if scr == "credits":
			_held_fast = mb.pressed
		if mb.pressed:
			pos = mb.position / U
	elif st != null:
		if scr == "credits":
			_held_fast = st.pressed
		if st.pressed:
			pos = st.position / U
	if pos == Vector2.INF:
		return
	accept_event()
	var now := Time.get_ticks_msec()
	if now - _last_tap < 150 or t < INPUT_DELAY or _wipe_t >= 0.0:     # one tap = one action (touch + its mouse twin)
		return
	_last_tap = now
	_idle = 0.0
	if scr == "splash":
		_splash_done()
		return
	if scr == "title" and sub != "menu":
		sub = "menu"
		sel = 0
		_build()
		Sfx.play("ui_ok", -6.0, 0.0)
		return
	for i in items.size():
		var r: Rect2 = items[i].r
		if not r.has_point(pos):
			continue
		sel = i
		var it: Dictionary = items[i]
		if it.kind == "bar":
			var bar := _bar_rect(r)
			if pos.x >= bar.position.x - 30.0:
				var v := clampi(roundi((pos.x - bar.position.x) / bar.size.x * 10.0), 0, 10)
				Game.df_set[it.id] = v
				Game.apply_audio()
				if Game.autosave_enabled:
					Game.save_game()
				Sfx.play("ui_move", -6.0, 0.0)
			return
		if it.kind == "val":
			var lax := r.end.x - 20.0 - 48.0 - _tw(String(it.val), 27)
			if absf(pos.x - lax) < 34.0:
				_activate(i, -1)                 # the "<" arrow
				return
		_activate(i, 1)
		return

# ---------------------------------------------------------------- web: a hidden tab = pause + save
var _js_cb = null
func _web_hooks() -> void:
	if not OS.has_feature("web"):
		return
	_js_cb = JavaScriptBridge.create_callback(func(_args: Array) -> void:
		var hidden: Variant = JavaScriptBridge.eval("document.hidden", true)
		if hidden is bool and hidden:
			auto_pause())
	var doc: JavaScriptObject = JavaScriptBridge.get_interface("document")
	if doc != null:
		doc.addEventListener("visibilitychange", _js_cb)
	var win: JavaScriptObject = JavaScriptBridge.get_interface("window")
	if win != null:
		win.addEventListener("pagehide", _js_cb)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_inside_tree() and game != null and DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--nofocuspause"):
			auto_pause()

func _code_edit_layout() -> void:
	if not _code_edit.visible:
		return
	_code_edit.position = _snap(Vector2(dsize().x * 0.5 - 420.0, dsize().y * 0.3 - 84.0)) * U
	_code_edit.size = Vector2(840.0, 60.0) * U
	_code_edit.add_theme_font_size_override("font_size", DfPix.size(27.0 * U))

# =====================================================================
# Drawing
# =====================================================================
func _snap(v: Vector2) -> Vector2:
	return DfPix.snap(v)

func _snap_r(r: Rect2) -> Rect2:
	return Rect2(_snap(r.position), _snap(r.size))

func _safe_l() -> float:
	return Game.safe_lr.x / U

func _safe_r() -> float:
	return Game.safe_lr.y / U

func _left_x() -> float:
	return maxf(60.0, _safe_l() + 40.0)

func _font() -> Font:
	return DfPix.font()

func _tw(text: String, sz: int) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x

## Text: pos.y = the TOP of the line; align 0 left, 1 centre, 2 right; a 1 px shadow.
func _t(text: String, pos: Vector2, sz: int, col: Color, align := 0, shadow := true) -> void:
	var f := _font()
	var w := _tw(text, sz)
	var x := pos.x - (w * 0.5 if align == 1 else (w if align == 2 else 0.0))
	var p := _snap(Vector2(x, pos.y + f.get_ascent(sz)))
	if shadow:
		draw_string(f, p + Vector2(PX, PX) * float(sz / 27), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, 0.85 * col.a))
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

## Metal text (gold / silver / bronze): a dark bottom edge, a light top edge, the mid body.
func _metal(text: String, pos: Vector2, sz: int, bands: Array, align := 0, thin := false) -> void:
	var o := PX * (1.0 if thin else float(sz / 27))     # thin: a 1 world-px bevel (big letters on a dark slot)
	_t(text, pos + Vector2(0, o), sz, bands[3], align, false)
	_t(text, pos + Vector2(o, o * 2.0), sz, Color(0, 0, 0, 0.8), align, false)
	_t(text, pos + Vector2(0, -o), sz, bands[0], align, false)
	_t(text, pos, sz, bands[1], align, false)

## A chunky panel: cut corners, a 1 px edge, a light top band, a dark bottom band.
func _panel(r: Rect2, fill := PANEL, edge := EDGE) -> void:
	r = _snap_r(r)
	draw_rect(Rect2(r.position + Vector2(PX, 0), Vector2(r.size.x - PX * 2.0, r.size.y)), edge)
	draw_rect(Rect2(r.position + Vector2(0, PX), Vector2(r.size.x, r.size.y - PX * 2.0)), edge)
	var ri := r.grow(-PX)
	draw_rect(ri, fill)
	draw_rect(Rect2(ri.position, Vector2(ri.size.x, PX)), fill.lightened(0.18))
	draw_rect(Rect2(ri.position + Vector2(0, ri.size.y - PX), Vector2(ri.size.x, PX)), fill.darkened(0.35))

## A pixel arrow (a stack of rects): dir 1 right, -1 left, 2 up, -2 down.
func _arrow(c: Vector2, dir: int, col: Color, s := 1) -> void:
	c = _snap(c)
	for k in 4:
		var len := float((4 - k) * 2 - 1) * PX * s
		var off := float(k) * PX * s - PX * s * 1.5
		var r: Rect2
		match dir:
			1: r = Rect2(c + Vector2(off, -len * 0.5), Vector2(PX * s, len))
			-1: r = Rect2(c + Vector2(-off - PX * s, -len * 0.5), Vector2(PX * s, len))
			2: r = Rect2(c + Vector2(-len * 0.5, -off - PX * s), Vector2(len, PX * s))
			_: r = Rect2(c + Vector2(-len * 0.5, off), Vector2(len, PX * s))
		draw_rect(_snap_r(r), col)

func _draw_item(it: Dictionary, on: bool) -> void:
	var r: Rect2 = it.r
	var fill := ORANGE if on else PANEL
	var edge := YEL if on else EDGE
	if it.kind == "up" or it.kind == "dn":
		_panel(r, PANEL_HI if on else PANEL, edge)
		_arrow(r.get_center(), 2 if it.kind == "up" else -2, YEL if on else CREAM, 2)
		return
	_panel(r, fill, edge)
	var tc := INK if on else CREAM
	var ty := r.position.y + (r.size.y - 27.0) * 0.5 - PX
	if it.kind == "btn":
		_t(String(it.text), Vector2(r.get_center().x, ty), 27, tc, 1, not on)
		if on:
			_arrow(Vector2(r.position.x + 24.0, r.get_center().y), 1, INK)
		return
	_t(String(it.text), Vector2(r.position.x + 22.0, ty), 27, tc, 0, not on)
	if it.kind == "bar":
		var bar := _bar_rect(r)
		var v := int(Game.dset(String(it.id)))
		for k in 10:
			var seg := _snap_r(Rect2(bar.position.x + k * bar.size.x / 10.0, bar.position.y, bar.size.x / 10.0 - PX, bar.size.y))
			draw_rect(seg, (INK if on else YEL) if k < v else Color(tc, 0.25))
		_t(str(v), Vector2(r.end.x - 20.0, ty), 27, tc, 2, not on)
	else:
		var vx := r.end.x - 20.0
		var val := String(it.val)
		_t(val, Vector2(vx - 30.0, ty), 27, tc, 2, not on)
		_arrow(Vector2(vx - 6.0, r.get_center().y), 1, tc)
		_arrow(Vector2(vx - 48.0 - _tw(val, 27), r.get_center().y), -1, tc)

func _bar_rect(r: Rect2) -> Rect2:
	var w := minf(220.0, r.size.x * 0.42)
	return _snap_r(Rect2(r.end.x - 70.0 - w, r.get_center().y - 9.0, w, 18.0))

func _draw() -> void:
	if scr == "" and _toast_t <= 0.0 and not game.tut_on:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(U, U))
	var W := dsize().x
	var H := dsize().y
	match scr:
		"splash", "splash_out":
			draw_rect(Rect2(Vector2.ZERO, dsize()), INK)
			_metal("METARIDLEY", Vector2(W * 0.5, H * 0.42), 81, GOLD, 1)
			_t("PRESENTS", Vector2(W * 0.5, H * 0.42 + 110.0), 27, DIM, 1)
		"title":
			_draw_title(W, H)
		"pause":
			_draw_pause(W, H)
		"settings":
			_head("SETTINGS", W)
			for i in items.size():
				_draw_item(items[i], i == sel)
		"controls":
			_draw_controls(W, H)
		"code":
			_head("SAVE CODE", W)
			_t("A BACKUP: SAFARI CAN DELETE A WEB SAVE AFTER 7 DAYS AWAY.", Vector2(W * 0.5, H * 0.3 - 140.0), 27, DIM, 1)
			for i in items.size():
				_draw_item(items[i], i == sel)
		"confirm":
			_panel(Rect2(W * 0.5 - 420.0, H * 0.26, 840.0, H * 0.48), PANEL, YEL)
			_t(String(_confirm.get("title", "")), Vector2(W * 0.5, H * 0.3), 54, YEL, 1)
			_t(String(_confirm.get("text", "")), Vector2(W * 0.5, H * 0.3 + 90.0), 27, CREAM, 1)
			for i in items.size():
				_draw_item(items[i], i == sel)
		"records":
			_draw_records(W, H)
		"credits":
			_draw_credits(W, H)
		"over":
			_draw_over(W, H, false)
		"victory":
			_draw_over(W, H, true)
		"initials":
			_draw_initials(W, H)
		"board":
			_draw_ranking(W, H, board_hi, H - ROW_H - 40.0)
			for i in items.size():
				_draw_item(items[i], i == sel)
	if scr == "" and game.tut_on:
		_draw_training(W, H)
	if _toast_t > 0.0 and _toast != "":
		var tw := _tw(_toast, 27) + 60.0
		_panel(Rect2(W * 0.5 - tw * 0.5, H - 150.0, tw, 54.0), INK, YEL)
		_t(_toast, Vector2(W * 0.5, H - 150.0 + 12.0), 27, YEL, 1)

func _head(text: String, W: float) -> void:
	_t(text, Vector2(W * 0.5, 26.0), 54, YEL, 1)

## The LOGO: T's art slot art/ui/title_logo.png (tools/ui/make_title_logo.py makes the placeholder).
func _draw_logo(c: Vector2, k: int) -> void:
	if _logo != null:
		var s := _logo.get_size() * PX * float(k)          # WHOLE steps only: 1 logo px = k world px
		draw_texture_rect(_logo, _snap_r(Rect2(c - s * 0.5, s)), false)
	else:
		_metal("CADAVIRE", c - Vector2(0, 54.0 * k), 54 * k, GOLD, 1)

func _draw_title(W: float, H: float) -> void:
	var blink := fmod(t, 1.0) < 0.62
	if sub == "board":                       # the attract ranking: full screen
		_draw_ranking(W, H, -1, H - 90.0)
		if blink:
			_t("TAP TO START" if DfControls.touch_ui() else "PRESS ANY KEY", Vector2(W * 0.5, H - 62.0), 27, YEL, 1)
		return
	if sub == "clips":                       # the montage: the scene's name + press start, no logo
		if _cut_t > 0.0:
			draw_rect(Rect2(Vector2.ZERO, dsize()), INK)
			return
		var cx := 60.0 + _safe_l()
		_metal(clip_name(), Vector2(cx, H - 150.0), 54, GOLD, 0)
		_t("DEMO", Vector2(cx, H - 190.0), 27, Color(CREAM, 0.8))
		if blink:
			_t("TAP TO START" if DfControls.touch_ui() else "PRESS ANY KEY", Vector2(W * 0.5, H - 62.0), 27, YEL, 1)
		return
	if sub == "menu":
		_draw_logo(Vector2(W * 0.5, H * 0.18), 1)
		for i in items.size():
			_draw_item(items[i], i == sel)
	else:
		_draw_logo(Vector2(W * 0.5, H * 0.3), 2 if W >= 1400.0 else 1)
		if blink:
			_t("TAP TO START" if DfControls.touch_ui() else "PRESS ANY KEY", Vector2(W * 0.5, H * 0.66), 54, YEL, 1)
		if not Game.df_board.is_empty():
			var top: Dictionary = Game.df_board[0]
			_metal("HI-SCORE  %s  %d" % [String(top.get("i", "AAA")), int(top.get("s", 0))], Vector2(W * 0.5, H * 0.66 + 84.0), 27, GOLD, 1)
	_t("(C) 2026 METARIDLEY", Vector2(W * 0.5, H - 40.0), 27, Color(CREAM, 0.6), 1)

func _draw_pause(W: float, H: float) -> void:
	var lx := _left_x()
	var ph := H * 0.8
	if not items.is_empty():
		ph = (items[items.size() - 1].r as Rect2).end.y + 36.0 - H * 0.1
	_panel(Rect2(lx, H * 0.1, 460.0, ph), PANEL, YEL)
	_t("PAUSED", Vector2(lx + 230.0, H * 0.1 + 26.0), 54, YEL, 1)
	for i in items.size():
		_draw_item(items[i], i == sel)
	# the run, on the right (T's list item 10: the pause panel shows the run)
	var rx := lx + 500.0
	var rw := minf(560.0, W - rx - 40.0 - _safe_r())
	if rw < 300.0:
		return
	var need := 106.0 + 6.0 * 40.0 + 50.0 + 40.0 * maxi(1, game.cards.size()) + 60.0
	_panel(Rect2(rx, H * 0.1, rw, clampf(need, ph, H * 0.88)), Color(PANEL, 0.92), EDGE)
	var y := H * 0.1 + 26.0
	_t("RUN %d" % game.run_no, Vector2(rx + 26.0, y), 54, CREAM)
	y += 80.0
	var lines := [
		["TIME", DfRecords.fmt_time(game.sim_time)], ["SCORE", str(int(game.score))],
		["BASES", "%d / 4" % game.bases_down.size()], ["PORTALS", "%d / 4" % game.portals_done.size()],
		["WAVES", str(game.waves_cleared)], ["KOS", str(game.takedowns)],
	]
	for l in lines:
		_t(l[0], Vector2(rx + 26.0, y), 27, DIM)
		_t(l[1], Vector2(rx + rw - 26.0, y), 27, CREAM, 2)
		y += 40.0
	y += 10.0
	_t("CARDS", Vector2(rx + 26.0, y), 27, GREEN)
	y += 40.0
	if game.cards.is_empty():
		_t("NONE YET (CLEAR A PORTAL)", Vector2(rx + 26.0, y), 27, DIM)
		y += 40.0
	for slot in game.cards:
		_t(String(DfCards.CARDS[game.cards[slot]].name), Vector2(rx + 26.0, y), 27, CREAM)
		y += 40.0
	var al: Array = []
	for a in game.allies:
		if a.alive:
			al.append(String(a.ace.get("name", "")))
	if not al.is_empty():
		_t("ALLIES: " + ", ".join(al), Vector2(rx + 26.0, y + 10.0), 27, CYAN)

func _draw_controls(W: float, H: float) -> void:
	_head("CONTROLS", W)
	var cols := [
		["KEYBOARD", ["STEER  WASD / ARROWS", "BOOST  SHIFT", "DRIFT  SPACE", "SPIN  Q / E", "LASER  L", "PAUSE  ESC / P"]],
		["GAME PAD", ["STEER  L STICK / D-PAD", "BOOST  RT", "DRIFT  LT", "SPIN  LB / RB", "LASER  A", "PAUSE  START"]],
		["TOUCH", ["STEER  DRAG LEFT SIDE", "BOOST  HOLD BOOST", "DRIFT  HOLD DRIFT", "SPIN  SPIN / DOUBLE-TAP", "LASER  TAP WHEN LOCKED", "PAUSE  II (TOP)"]],
	]
	var cw := minf(440.0, (W - 80.0) / 3.0)
	var x0 := W * 0.5 - cw * 1.5
	var compact := H < 900.0
	var step := 44.0 if compact else 74.0
	for i in 3:
		var x := x0 + i * cw
		_panel(Rect2(x + 8.0, 100.0, cw - 16.0, 80.0 + 6.0 * step))    # fits the 6 rows
		_t(cols[i][0], Vector2(x + cw * 0.5, 120.0), 27, YEL, 1)
		var y := 170.0 if compact else 180.0
		for l in cols[i][1]:
			var parts := String(l).split("  ")
			_t(parts[0], Vector2(x + 28.0, y), 27, DIM)
			if compact:                          # a phone: label and value on one line
				_t(parts[1], Vector2(x + cw - 28.0, y), 27, CREAM, 2)
			else:
				_t(parts[1], Vector2(x + 28.0, y + 32.0), 27, CREAM)
			y += step
	_t("REMAPPING COMES AFTER 1.0.", Vector2(W * 0.5, 100.0 + 80.0 + 6.0 * step + 24.0), 27, DIM, 1)
	for i in items.size():
		_draw_item(items[i], i == sel)

## The HIGH SCORE BOARD. Rows 1-3: gold, silver, bronze plates (T). hi = a row that blinks.
# ---------------------------------------------------------------- THE SCORE RANKING
# T (2026-12-04): "Score screen closer to this" (an arcade SCORE RANKING screen). Its mechanics, our
# art: a red header band, big slanted banded letters (DfPixText), an ordinal rank, the initials on a
# slanted plate with speed lines, a big score, a grade pill (+ a star for a clear), an icon.
# T's earlier ask stays: the top 3 plates are gold / silver / bronze with a medal.
const RANK_TITLE := "PILOT RANKING"
const PLATE_RED := [Color("ff9a8a"), Color("e0283c"), Color("9a1828"), Color("4a0a14")]
const PLATE_EMPTY := [Color("5a5478"), Color("3a3456"), Color("2a2640"), Color("12101a")]
const PILL := [Color("c8a8ff"), Color("8a4cff"), Color("5a2ad0"), Color("24104a")]
const HEAD_RED := [Color("4a0a14"), Color("ff8a7a"), Color("e8283c"), Color("c01e30"), Color("8a1222"), Color("12101a")]

## A DfPixText texture at pos (design units, TOP-left); align 0 left, 1 centre, 2 right. Returns its width.
func _ptext(text: String, pos: Vector2, s: int, style: String, align := 0, mod := Color.WHITE) -> float:
	var tx := DfPixText.tex(text, s, style)
	var sz := Vector2(tx.get_size()) * PX
	var x := pos.x - (sz.x * 0.5 if align == 1 else (sz.x if align == 2 else 0.0))
	draw_texture_rect(tx, Rect2(_snap(Vector2(x, pos.y)), sz), false, mod)
	return sz.x

func _ptext_h(s: int) -> float:
	return (DfPix.FONT_PX * s + 4) * PX

## The header: a full-width red band in hard steps, the title in big slanted blue letters over it.
func _rank_header(y: float, h: float, W: float, s: int, title: String) -> void:
	var r := _snap_r(Rect2(0.0, y, W, h))
	var bands := [[0.0, 0.03], [0.03, 0.10], [0.10, 0.45], [0.45, 0.78], [0.78, 0.95], [0.95, 1.0]]
	for i in bands.size():
		var b: Array = bands[i]
		draw_rect(_snap_r(Rect2(r.position.x, r.position.y + r.size.y * b[0], r.size.x, r.size.y * (b[1] - b[0]) + PX)), HEAD_RED[i])
	# slanted cut marks at both ends (the band reads as moving)
	for k in 3:
		var cx := 40.0 + k * 34.0
		_plate(Rect2(cx, y + h * 0.2, 16.0, h * 0.6), [HEAD_RED[1], HEAD_RED[1], HEAD_RED[3], HEAD_RED[4]])
		_plate(Rect2(W - cx - 16.0, y + h * 0.2, 16.0, h * 0.6), [HEAD_RED[1], HEAD_RED[1], HEAD_RED[3], HEAD_RED[4]])
	_ptext(title, Vector2(W * 0.5, y + (h - _ptext_h(s)) * 0.5 + PX), s, "title", 1)

## A slanted plate: rows of 1 world px, each shifted for the lean (a stepped edge, no smooth slant).
## bands: [light, mid, dark, deep]: a light top line, the mid body, a dark lower third, a deep edge.
func _plate(r: Rect2, bands: Array, lean := 0.5) -> void:
	r = _snap_r(r)
	var rows := int(r.size.y / PX)
	for j in rows:
		var off := floorf(float(rows - 1 - j) * lean) * PX
		var tt := float(j) / float(maxi(1, rows))
		var c: Color = bands[1]
		if j == 0 or j == rows - 1:
			c = bands[3]
		elif j == 1:
			c = bands[0]
		elif tt > 0.62:
			c = bands[2]
		draw_rect(Rect2(r.position.x + off, r.position.y + j * PX, r.size.x, PX), c)

## A purple pill with the grade letter (and a star for a clear).
func _pill(r: Rect2, g: String, star: bool, s: int) -> void:
	r = _snap_r(r)
	draw_rect(Rect2(r.position + Vector2(PX, 0), r.size - Vector2(PX * 2.0, 0)), PILL[3])
	draw_rect(Rect2(r.position + Vector2(0, PX), r.size - Vector2(0, PX * 2.0)), PILL[3])
	var ri := r.grow(-PX)
	draw_rect(ri, PILL[1])
	draw_rect(Rect2(ri.position, Vector2(ri.size.x, PX)), PILL[0])
	draw_rect(Rect2(ri.position + Vector2(0, ri.size.y * 0.6), Vector2(ri.size.x, ri.size.y * 0.4)), PILL[2])
	var th := _ptext_h(s)
	var sk := maxf(PX, snappedf(r.size.y / 7.0, PX))
	_ptext(g, Vector2(ri.get_center().x - (sk * 3.0 if star else 0.0), r.position.y + (r.size.y - th) * 0.5 + PX), s, "pill", 1)
	if star:
		_star(Vector2(ri.end.x - sk * 6.5, r.position.y + (r.size.y - sk * 4.0) * 0.5), sk)

## A pixel star (5 x 5 cells).
func _star(c: Vector2, k: float) -> void:
	var rows := ["..#..", "#####", ".###.", ".#.#."]
	c = _snap(c)
	c.x += k * 2.0
	for y in rows.size():
		for x in 5:
			if rows[y][x] == "#":
				draw_rect(Rect2(c + Vector2((x - 2) * k + k, y * k + k), Vector2(k, k)), INK)
	for y in rows.size():
		for x in 5:
			if rows[y][x] == "#":
				draw_rect(Rect2(c + Vector2((x - 2) * k, y * k), Vector2(k, k)), YEL if y > 0 else Color("fff6d0"))

## The ranking, full screen: header + rows between y0 and bottom. A short screen (a phone) shows
## 5 rows per page: your page, or the pages in turn.
func _draw_ranking(W: float, H: float, hi: int, bottom: float, title := RANK_TITLE, x0 := -1.0, rw_max := 1760.0) -> float:
	var compact := H < 900.0
	var hy := 14.0 if compact else 24.0
	var hh := 84.0 if compact else 120.0
	_rank_backdrop(W, H, hy + hh, bottom + 20.0)
	_rank_header(hy, hh, W, 2 if compact else 3, title)
	var per := 5 if compact else DfRecords.BOARD_N
	var pages := ceili(float(DfRecords.BOARD_N) / per)
	var page := 0
	if pages > 1:
		page = hi / per if hi >= 0 else int(t / (BOARD_SHOW_T * 0.5)) % pages
		_t("%d-%d" % [page * per + 1, mini(DfRecords.BOARD_N, page * per + per)], Vector2(W - 170.0 - _safe_r(), hy + (hh - 27.0) * 0.5 - PX), 27, Color("fff6d0"), 2)   # the page, inside the band
	var y0 := hy + hh + (22.0 if compact else 30.0)
	var rw := minf(W - 80.0 - _safe_l() - _safe_r(), rw_max)
	var bx := W * 0.5 - rw * 0.5 + (_safe_l() - _safe_r()) * 0.5 if x0 < 0.0 else x0
	_draw_board(Rect2(bx, y0, rw, bottom - y0), hi, per, page)
	return y0

## THE BACKDROP. T (2026-12-04): "make it look better diagonal blue tiles banner waving in background
## and seamless scrolling", then: "It should be one object just the checkered background waving like a
## banner not a literal banner, much more zoomed in" + "Waves in the background and it scrolls".
## ONE object: big diagonal blue tiles that scroll without a seam AND wave like a flag. The screen is a
## row of thin strips; each strip edge samples the tiles with a wave offset (whole texels: the pixels
## stay square) and each strip takes a flat shade from the slope (light bands roll across, no gradient).
const TILE := 112                          # art px: one period of the pattern (2 diamonds, 56 px each)
const TILE_SPEED := 10.0                   # art px per s, along the diagonal
const WAVE_LEN := 0.95                     # wave length, x the screen width
const WAVE_HZ := 0.3                       # wave speed (cycles per s)
const WAVE_AMP := 9.0                      # art px: how far the cloth pulls the tiles
const STRIP := 4                           # art px per strip (the cloth bends at strip edges)
const SHADES := [0.68, 0.8, 0.9, 1.0]      # the flat light bands (dark side -> lit side)
static var _tiles_tex: ImageTexture = null
static var _tiles_key := Vector2i(-1, -1)

## One tile period: squares turned 45 deg in 2 blues; the 2 top sides get a 3 px light bevel, the
## 2 lower sides a 3 px dark bevel; a small glint in the top corner of the light diamonds.
static func tile_img() -> Image:
	var c := TILE / 2
	var e := 3
	var img := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
	var A := [Color("0d2860"), Color("1a4088"), Color("081a42")]   # base, light bevel, dark bevel
	var B := [Color("1c4c9e"), Color("3070cc"), Color("11316c")]
	for y in TILE:
		for x in TILE:
			var p := x + y
			var q := x - y + TILE
			var odd := (p / c + q / c) % 2 == 1
			var k: Array = B if odd else A
			var col: Color = k[0]
			var pm := p % c
			var qm := q % c
			if pm < e or qm >= c - e:
				col = k[1]
			elif pm >= c - e or qm < e:
				col = k[2]
			if odd and pm >= e + 3 and pm < e + 7 and absi(qm - c / 2) <= 1:
				col = Color("4a84e0")                             # the glint
			img.set_pixel(x, y, col)
	return img

## The tiles for a screen of w x h art px, + a margin of one period on every side: the scroll window
## and the wave offsets never sample outside it.
static func tiles_tex(w: int, h: int) -> ImageTexture:
	var key := Vector2i(w, h)
	if _tiles_tex != null and _tiles_key == key:
		return _tiles_tex
	var tile := tile_img()
	var nx := w / TILE + 4
	var ny := h / TILE + 4
	var img := Image.create(nx * TILE, ny * TILE, false, Image.FORMAT_RGBA8)
	for j in ny:
		for i in nx:
			img.blit_rect(tile, Rect2i(0, 0, TILE, TILE), Vector2i(i * TILE, j * TILE))
	_tiles_tex = ImageTexture.create_from_image(img)
	_tiles_key = key
	return _tiles_tex

func _rank_backdrop(W: float, H: float, top: float, _bottom: float) -> void:
	var aw := ceili(W / PX)
	var ah := ceili(H / PX)
	var tx := tiles_tex(aw, ah)
	var ts := tx.get_size()
	var o := float(TILE + int(t * TILE_SPEED) % TILE)       # the scroll (whole px, wraps on the period)
	var k := TAU / (aw * WAVE_LEN)
	var wt := t * TAU * WAVE_HZ
	# a flag wave: vertical strips; each strip edge pulls the tiles up / down (and a little sideways) by
	# whole texels, and each strip takes a flat shade from the slope there. One draw for the whole screen.
	var n := ceili(float(aw) / STRIP)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	pts.resize(n * 4)
	cols.resize(n * 4)
	uvs.resize(n * 4)
	idx.resize(n * 6)
	var du := PackedFloat32Array()
	var dv := PackedFloat32Array()
	du.resize(n + 1)
	dv.resize(n + 1)
	for i in n + 1:
		var ph := k * i * STRIP - wt
		dv[i] = roundf(WAVE_AMP * sin(ph))
		du[i] = roundf(WAVE_AMP * 0.4 * cos(ph))
	for i in n:
		var x0 := float(i * STRIP)
		var x1 := float(mini(aw, (i + 1) * STRIP))
		var ph := k * (i + 0.5) * STRIP - wt
		var lv: float = SHADES[clampi(int((cos(ph) + 1.0) * 0.5 * SHADES.size()), 0, SHADES.size() - 1)]
		var c := Color(lv, lv, lv)
		var b := i * 4
		pts[b] = Vector2(x0 * PX, 0.0)
		pts[b + 1] = Vector2(x1 * PX, 0.0)
		pts[b + 2] = Vector2(x1 * PX, ah * PX)
		pts[b + 3] = Vector2(x0 * PX, ah * PX)
		uvs[b] = Vector2((x0 + o + du[i]) / ts.x, (o + dv[i]) / ts.y)
		uvs[b + 1] = Vector2((x1 + o + du[i + 1]) / ts.x, (o + dv[i + 1]) / ts.y)
		uvs[b + 2] = Vector2((x1 + o + du[i + 1]) / ts.x, (ah + o + dv[i + 1]) / ts.y)
		uvs[b + 3] = Vector2((x0 + o + du[i]) / ts.x, (ah + o + dv[i]) / ts.y)
		for v in 4:
			cols[b + v] = c
		var q := i * 6
		idx[q] = b
		idx[q + 1] = b + 1
		idx[q + 2] = b + 2
		idx[q + 3] = b
		idx[q + 4] = b + 2
		idx[q + 5] = b + 3
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(), PackedFloat32Array(), tx.get_rid())
	draw_rect(_snap_r(Rect2(0.0, top, W, PX * 2.0)), INK)

## The rows (also the RECORDS screen's left column). The letter size steps with the room: s 3 / 2 / 1.
## T (2026-12-04): "1st should be bigger and gold, 2nd should only be slightly bigger, 3rd same size".
## Letters only grow in whole font-px steps (s 3 -> 4 = +33 %), so: 1st = one step bigger + a gold
## rank; 2nd = the same letters with a 2 px outline on a taller row + plate (reads slightly bigger).
const ROW_W1 := 1.4                       # row height weights: 1st, 2nd (the rest = 1)
const ROW_W2 := 1.15

func _draw_board(r: Rect2, hi: int, per := DfRecords.BOARD_N, page := 0) -> void:
	var b: Array = Game.df_board
	var wsum := float(per) + ((ROW_W1 - 1.0) + (ROW_W2 - 1.0) if page == 0 else 0.0)
	var rh0 := minf(100.0, r.size.y / wsum)
	var rw := r.size.x
	var s0 := 3 if (rw >= 1300.0 and rh0 >= 90.0) else (2 if (rw >= 700.0 and rh0 >= 62.0) else 1)
	var L := r.position.x
	var y := r.position.y
	for k in per:
		var i := page * per + k
		if i >= DfRecords.BOARD_N:
			break
		var rh := rh0 * (ROW_W1 if i == 0 else (ROW_W2 if i == 1 else 1.0))
		var room: bool = rw >= float([0.0, 0.0, 700.0, 1000.0, 1450.0][mini(4, s0 + 1)])   # the 1st's step up must fit
		var s := s0 + 1 if (i == 0 and room) else s0
		var hv := "_h" if i == 1 else ""               # the 2nd row: a heavier outline
		var th := _ptext_h(s) + (PX * 2.0 if i == 1 else 0.0)
		var row: Dictionary = b[i] if i < b.size() else {}
		var empty := row.is_empty()
		var bands: Array = PLATE_EMPTY if empty else PLATE_RED
		if i < 3:
			bands = [GOLD, SILVER, BRONZE][i]
		var on := i == hi
		var show := not on or fmod(t, 0.5) < 0.36          # your new row blinks
		var ty := y + (rh - th) * 0.5
		# the plate + speed lines (behind the rank)
		var pr := Rect2(L + rw * 0.12, y + rh * 0.16, rw * (0.25 if i == 0 else 0.22), rh * 0.68)
		for ln in 3:
			var ll: float = rw * [0.07, 0.11, 0.05][ln]
			var ly: float = pr.position.y + pr.size.y * [0.22, 0.5, 0.74][ln]
			draw_rect(_snap_r(Rect2(pr.position.x - ll, ly, ll - PX * 2.0, PX * (2.0 if s > 1 else 1.0))), Color(bands[1], 0.85))
		_plate(pr, bands)
		if on:
			_arrow(Vector2(L - 22.0, y + rh * 0.5), 1, YEL, 2)
		# the rank: the number + a small raised ordinal (1st in gold)
		var rs := "%d" % (i + 1)
		var ord: String = ["ST", "ND", "RD"][i] if i < 3 else "TH"
		var rst := "dim" if empty else ("rank_gold" if i == 0 else "rank" + hv)
		var nw := _ptext(rs, Vector2(L, ty), s, rst)
		_ptext(ord, Vector2(L + nw - PX * 2.0, ty), maxi(1, s - 1), rst)
		if empty:
			_ptext("---", Vector2(pr.position.x + rw * 0.035, ty), s, "dim")
			y += rh
			continue
		if show:
			_ptext(String(row.get("i", "")), Vector2(pr.position.x + rw * 0.035, ty), s, "name" + hv)
			_ptext(str(int(row.get("s", 0))), Vector2(L + rw * 0.68, ty), s, "score" + hv, 2)
		# the grade pill, the time, the icon
		var ph := maxf(PX * 10.0, snappedf(rh0 * 0.5, PX))
		_pill(Rect2(L + rw * 0.71, y + (rh - ph) * 0.5, rw * 0.085, ph), DfRecords.grade(row), bool(row.get("win", false)), maxi(1, s0 - 1))
		var tm := DfRecords.fmt_time(float(row.get("t", 0.0)))
		_t(tm, Vector2(L + rw * 0.815, y + (rh - 27.0) * 0.5 - PX), 27 if s0 < 3 else 54, CREAM if s0 < 3 else Color(CREAM, 0.9))
		if i < 3:
			_medal(Vector2(L + rw - 30.0 * (float(s) / 3.0 + 0.4), y + rh * 0.5 + 4.0), bands, i + 1, 0.6 + 0.3 * s)
		y += rh

## A pixel medal: a ribbon and a banded disc with the place number.
func _medal(c: Vector2, bands: Array, place: int, k := 1.0) -> void:
	c = _snap(c)
	var rr := 15.0 * k
	draw_rect(_snap_r(Rect2(c + Vector2(-rr * 0.6, -rr * 1.5), Vector2(rr * 0.5, rr))), RED)
	draw_rect(_snap_r(Rect2(c + Vector2(rr * 0.1, -rr * 1.5), Vector2(rr * 0.5, rr))), Color("3a6cff"))
	for yy in range(-int(rr / PX), int(rr / PX) + 1):
		var y := float(yy) * PX
		var hw := sqrt(maxf(0.0, rr * rr - y * y))
		var col: Color = bands[3]
		draw_rect(_snap_r(Rect2(c + Vector2(-hw, y), Vector2(hw * 2.0, PX))), col)
		var hw2 := maxf(0.0, hw - PX)
		col = bands[0] if y < -rr * 0.35 else (bands[1] if y < rr * 0.35 else bands[2])
		draw_rect(_snap_r(Rect2(c + Vector2(-hw2, y), Vector2(hw2 * 2.0, PX))), col)
	_t(str(place), c - Vector2(0, 13.0 * k), 27 if k < 2.0 else 54, bands[3], 1, false)

func _draw_records(W: float, H: float) -> void:
	# the ranking on the left (70 % wide: big letters on PC, 5-row pages on a phone), the stats on the right
	var bx := _left_x() + 30.0
	var bw := (W - bx - 40.0 - _safe_r()) * 0.7
	var top := _draw_ranking(W, H, -1, H - ROW_H - 40.0, "RECORDS", bx, bw)
	var rx := bx + bw + 30.0
	var rw := W - rx - 40.0 - _safe_r()
	if rw < 260.0:
		return
	var need := 20.0 + 6.0 * 40.0 + 30.0 + 80.0 + (36.0 + 34.0 * mini(3, Game.df_aces.size()) if not Game.df_aces.is_empty() else 0.0)
	_panel(Rect2(rx, top - 8.0, rw, need))
	var y := top + 20.0
	var bt := DfRecords.fmt_time(Game.df_best_time) if Game.df_best_time > 0.0 else "--"
	var lines := [["RUNS", str(Game.df_runs)], ["CLEARED", str(Game.df_clears)], ["BEST TIME", bt],
		["BEST SCORE", str(Game.df_best_score)], ["BEST WAVE", str(Game.df_best_wave)], ["ACES BEATEN", str(Game.df_aces_beaten.size())]]
	for l in lines:
		_t(l[0], Vector2(rx + 24.0, y), 27, DIM)
		_t(l[1], Vector2(rx + rw - 24.0, y), 27, CREAM, 2)
		y += 40.0
	y += 30.0
	var mk := [["gold", GOLD], ["silver", SILVER], ["bronze", BRONZE]]
	for i in 3:
		var mx := rx + 50.0 + i * (rw - 60.0) / 3.0
		_medal(Vector2(mx, y + 26.0), mk[i][1], i + 1)
		_t("x%d" % int(Game.df_medals.get(mk[i][0], 0)), Vector2(mx + 26.0, y + 12.0), 27, CREAM)
	y += 80.0
	if not Game.df_aces.is_empty():
		_t("NEMESES", Vector2(rx + 24.0, y), 27, RED)
		y += 36.0
		var ac: Array = Game.df_aces.duplicate()
		ac.sort_custom(func(a, b): return int(a.rank) > int(b.rank))
		for i in mini(3, ac.size()):
			_t("%s  R%d" % [String(ac[i].name), int(ac[i].rank)], Vector2(rx + 24.0, y), 27, CREAM)
			y += 34.0
	for i in items.size():
		_draw_item(items[i], i == sel)

func _draw_credits(W: float, H: float) -> void:
	var y0 := H - _cred_y
	for i in _cred.size():
		var y := y0 + i * 36.0
		if y < -40.0 or y > H + 10.0:
			continue
		var l: String = _cred[i]
		if l.begins_with("#"):
			_metal(l.substr(1), Vector2(W * 0.5, y - 12.0), 54, GOLD, 1)
		elif l.begins_with("*"):
			_t(l.substr(1), Vector2(W * 0.5, y), 27, YEL, 1)
		else:
			_t(l, Vector2(W * 0.5, y), 27, CREAM, 1)
	for i in items.size():
		_draw_item(items[i], i == sel)

func _draw_over(W: float, H: float, win: bool) -> void:
	var y := 40.0
	if win:
		var c: int = int(t * 8.0)
		var title := "RUN CLEAR!"
		var x := W * 0.5 - _tw(title, 81) * 0.5
		for i in title.length():
			var ch := title[i]
			var bands := [RAINBOW[(i + c) % 6].lightened(0.5), RAINBOW[(i + c) % 6], RAINBOW[(i + c) % 6].darkened(0.4), INK]
			_metal(ch, Vector2(x, y), 81, bands)
			x += _tw(ch, 81)
	else:
		_metal("RUN OVER", Vector2(W * 0.5, y), 81, [Color("ffb0b8"), RED, Color("9a1828"), INK], 1)
	y += 120.0
	var compact := H < 900.0                     # a phone at 2x: 640 design units tall
	var ls := 36.0 if compact else 44.0
	var ph := maxf(6.0 * ls + 66.0, 0.0 if compact else 360.0)
	var pw := 640.0
	var px := W * 0.5 - pw * 0.5
	if win:
		px = W * 0.5 - pw - 20.0
	_panel(Rect2(px, y - 16.0, pw, ph))
	var best_s: bool = end.get("best_score", false)
	var best_w: bool = end.get("best_wave", false)
	var lines := [
		["SCORE", str(int(end.get("score", 0))), best_s], ["TIME", DfRecords.fmt_time(float(end.get("time", 0.0))), bool(end.get("best_time", false))],
		["PROGRESS (BASES + PORTALS)" if pw > 900.0 else "PROGRESS", "%d / 8" % int(end.get("progress", 0)), bool(end.get("best_prog", false))],
		["WAVES", str(int(end.get("waves", 0))), best_w], ["KILLS", str(int(end.get("kills", 0))), false], ["KOS", str(int(end.get("kos", 0))), false],
	]
	for l in lines:
		_t(l[0], Vector2(px + 26.0, y), 27, DIM)
		_t(l[1], Vector2(px + pw - 26.0, y), 27, CREAM, 2)
		if l[2] and fmod(t, 0.8) < 0.55:
			_t("NEW BEST!", Vector2(px + pw - 176.0, y), 27, YEL, 2)     # right of the label, left of the value
		y += ls
	var aces: Array = end.get("aces", [])
	if not aces.is_empty():
		var top: Dictionary = aces[0]
		for a in aces:
			if int(a.rank) > int(top.rank):
				top = a
		_t("BEST ACE DOWN: %s (R%d)" % [String(top.name), int(top.rank)], Vector2(px + 26.0, y + 6.0), 27, CYAN)
	elif not (end.get("killer", {}) as Dictionary).is_empty():
		var kb: Dictionary = end.killer
		_t("SHOT DOWN BY ACE %s (R%d)" % [String(kb.get("name", "")), int(kb.get("rank", 0))], Vector2(px + 26.0, y + 6.0), 27, RED)
	if win:
		var medal: String = end.get("medal", "bronze")
		var bands: Array = {"gold": GOLD, "silver": SILVER, "bronze": BRONZE}[medal]
		var mc := Vector2(W * 0.5 + 20.0 + 300.0, 144.0 + ph * (0.36 if compact else 0.4))
		var pop := clampf((t - 0.6) * 3.0, 0.0, 1.0)
		_panel(Rect2(mc.x - 300.0, 144.0, 600.0, ph), Color(PANEL, 0.94))
		if pop > 0.0:
			_medal(mc, bands, {"gold": 1, "silver": 2, "bronze": 3}[medal], 1.0 + (1.0 if compact else 2.0) * pop)
			_metal(medal.to_upper() + " MEDAL", Vector2(mc.x, mc.y + (50.0 if compact else 90.0)), 54, bands, 1)
			_t("GOLD UNDER %s  SILVER UNDER %s" % [DfRecords.fmt_time(DfRecords.GOLD_T), DfRecords.fmt_time(DfRecords.SILVER_T)], Vector2(mc.x, 144.0 + ph - 44.0), 27, DIM, 1)
	if DfRecords.qualifies(int(end.get("score", 0))) and fmod(t, 0.8) < 0.55:
		var hy := 144.0 + ph + 22.0 if compact else H - ROW_H - 80.0
		_t("A HIGH SCORE! ENTER YOUR INITIALS", Vector2(W * 0.5, hy), 27, YEL, 1)
	for i in items.size():
		_draw_item(items[i], i == sel)

func _draw_initials(W: float, H: float) -> void:
	_head("ENTER YOUR INITIALS", W)
	_t("SCORE %d" % int(end.get("score", 0)), Vector2(W * 0.5, 96.0), 27, CREAM, 1)
	var cw := 120.0
	var x0 := W * 0.5 - cw * 1.5
	var y0 := H * 0.36
	for i in 3:
		var r := _snap_r(Rect2(x0 + i * cw + 8.0, y0 - 4.0, cw - 16.0, 128.0))
		var on := i == _ini_i
		_panel(r, PANEL_HI if on else PANEL, YEL if on else EDGE)
		if on and fmod(t, 0.6) < 0.4:
			draw_rect(_snap_r(Rect2(r.position.x + 12.0, r.end.y - 18.0, r.size.x - 24.0, PX * 2.0)), YEL)
		_metal(_ini[i], Vector2(r.get_center().x, y0 + 18.0), 81, GOLD if on else SILVER, 1, true)
	for i in items.size():
		_draw_item(items[i], i == sel)
	var hint := "TAP THE ARROWS" if DfControls.touch_ui() else "UP / DOWN: LETTER   LEFT / RIGHT: SLOT   OR TYPE"
	var hw := _tw(hint, 27) + 48.0
	_panel(Rect2(W * 0.5 - hw * 0.5, H * 0.36 + 210.0, hw, 50.0), Color(PANEL, 0.94))
	_t(hint, Vector2(W * 0.5, H * 0.36 + 222.0), 27, CREAM, 1)

# ---------------------------------------------------------------- the first-run TRAINING (1.0 item 8)
## The free band [left, right] (shell units) between the top-left score row and the top-right map.
func _tut_gap(W: float) -> Vector2:
	if game == null or game.minimap == null or game.hud.size.x <= 0.0:
		return Vector2(60.0, W - 60.0)
	var k: float = dsize().x / game.hud.size.x          # HUD units -> shell units
	var left: float = (minf(game.HUD_MAX_W, game.hud.size.x * 0.5) + 12.0 + Game.safe_lr.x) * k + 8.0
	var right: float = (game.minimap.position.x - 16.0) * k
	if right - left < 420.0:                            # a tall phone: no room, use the width
		return Vector2(30.0, W - 30.0)
	return Vector2(left, right)

func _draw_training(W: float, _H: float) -> void:
	var step: Dictionary = game.tut_step()
	if step.is_empty():
		return
	# T (2026-12-05): "the ui is not aligned for the phone" -> the panel sits at the TOP, in the gap
	# between the score row (top left) and the map (top right), not over the reticle; the radio is
	# quiet in training
	var gap := _tut_gap(W)
	var pw := minf(760.0, gap.y - gap.x)
	var r := Rect2(roundf((gap.x + gap.y) * 0.5 - pw * 0.5), 10.0, pw, 118.0)
	_panel(r, Color(INK, 0.92), CYAN)
	_t("TRAINING %d / %d" % [int(step.i) + 1, int(step.n)], Vector2(r.position.x + 22.0, r.position.y + 14.0), 27, CYAN)
	_t("SKIP: PAUSE (II)" if DfControls.touch_ui() else "SKIP: PAUSE (ESC)", Vector2(r.end.x - 22.0, r.position.y + 14.0), 27, DIM, 2)
	_t(String(step.title), Vector2(r.position.x + 22.0, r.position.y + 50.0), 27, YEL)
	_t(String(step.how), Vector2(r.position.x + 22.0, r.position.y + 82.0), 27, CREAM)
	var k := clampf(float(step.k), 0.0, 1.0)
	draw_rect(_snap_r(Rect2(r.position.x + PX, r.end.y - PX * 3.0, (r.size.x - PX * 2.0) * k, PX * 2.0)), CYAN)
