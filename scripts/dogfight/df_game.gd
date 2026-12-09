extends Control
## DOGFIGHT: survive the waves. Cadavire flies the jet; you steer.
## Look: SEGA "Super Scaler" 3D (After Burner / Galaxy Force): Mode-7 ground with a rolling
## horizon, every object a baked pixel-stack sprite, scaled with hard pixels (DfRender).
## Feel: Star Fox / Burnout chase cam, boost from flying dangerously (low flying, drifting,
## hoops, takedowns), slow-motion takedowns, orbiting crash cam.
## Weather marks time passing: morning, rain, fog+thunder, volcano, asteroid, night.

signal finished(result_text: String)
## THE SHELL (DfShell, docs/shell.md): title, pause, settings, run end, the high score board.
signal checkpoint                     # run progress changed: the shell saves the mid-run checkpoint
signal victory                        # the run is won (the shell shows the victory screens)
## Until 1.0 item 6 (the final boss) is built, the run ENDS when you catch the prism (item 5).
## Set false when the final boss exists: then its KO wins the run (final_done).
const VICTORY_AT_HARD := true
var shell: DfShell
var world_seed := 0                   # the world this run was built from (the checkpoint keeps it)
var run_no := 0                       # RUN N (Game.df_runs at the start)
var run_aces: Array = []              # aces you shot down this run (names, for the end screen)
var last_open_pos := Vector3.ZERO     # the last open-sky position (a checkpoint inside a segment uses it)
## SETTINGS knobs (Game.df_set): shake / flash 0 off, 1 low, 2 full; the pad stick dead zone.
const SHAKE_K := [0.0, 0.4, 1.0]
const FLASH_K := [0.15, 0.5, 1.0]
const PAD_DEAD := 0.2
## VIBRATION (setting): Android browsers and phones buzz; iPhone Safari has no vibration API (a no-op).
func btn_k() -> float:                # SETTINGS: touch button size S / M / L
	return {"S": 0.85, "M": 1.0, "L": 1.18}.get(String(Game.dset("btn")), 1.0)
func buzz(ms: int) -> void:
	if bool(Game.dset("vibe")) and demo == "" and not attract:
		Input.vibrate_handheld(ms)
var paused := false                   # the shell's PAUSE: the game clock stops (the tree does not pause)
var attract := false                  # the title's ATTRACT demos: no records, no radio, no sound

const SHRINK := 3                 # world renders at 1/3 res, nearest filter = 1 art px = 3 screen px
const AREA_RADIUS := DfWorld.AREA_RADIUS
const K := DfPlane.SPEED_K       # slice 16t: +30% tempo (speeds and turn rates)
const CEILING := 300.0
const WAVE_BREAK := 5.0
const BULLET_SPEED := 950.0 * DfPlane.SPEED_K
const BULLET_LIFE := 0.7
const BULLET_DMG := 5.0
const FIRE_INTERVAL := 0.07
const GUN_CONE := deg_to_rad(13.0)   # T: "a little wider than the reticle shows" (was 11)
const RETICLE_TO_CONE := 1.2           # the gun cone is at least 20% wider than the idle reticle
const RETICLE_MAX := 56.0              # px half-size cap: a cone-sized box (~90 px) hid the jet
const GUN_RANGE := 650.0
const ENEMY_BULLET_SPEED := 650.0 * DfPlane.SPEED_K
const ENEMY_BULLET_DMG := 3.0
const ENEMY_FIRE_INTERVAL := 0.24
const ENEMY_GUN_CONE := deg_to_rad(5.0)
const ENEMY_GUN_RANGE := 450.0
const FLAK_SPEED := 380.0 * DfPlane.SPEED_K
const FLAK_RADIUS := 26.0
const FLAK_DMG := 16.0
const SHIP_FIRE_INTERVAL := 2.8
const SHIP_RANGE := 750.0
const SHIP_HP := 60.0
## Slice 16v: alien ground units live in `ships` (same hits / bombs / laser / lock-on) with
## kind + fixed = true (they never block a wave clear). Per kind: hp, range, fire interval.
const GROUND := {
	"gatling": {"hp": 60.0, "range": 650.0, "cd": 2.2, "burst": 6, "pts": 120.0, "msg": "GATLING DOWN!"},
	"cannon":  {"hp": 90.0, "range": 1150.0, "cd": 3.2, "burst": 1, "pts": 150.0, "msg": "CANNON DOWN!"},
	"hydra":   {"hp": 70.0, "range": 800.0, "cd": 2.6, "burst": 3, "pts": 130.0, "msg": "HYDRA DOWN!"},
	# slice 16z sky isles: a long red sight line for SNIPER_AIM s, then one fast, heavy bolt
	"sniper":  {"hp": 50.0, "range": 1600.0, "cd": 3.6, "burst": 1, "pts": 140.0, "msg": "SNIPER DOWN!"},
}
const SNIPER_AIM := 1.0           # s of red sight line before a sniper fires
const SNIPER_DMG := 22.0
const GATLING_GAP := 0.09          # s between gatling rounds in a burst
const HYDRA_DMG := 7.0             # each of the 3 spit globs
const UNIT_ARROW_RANGE := 900.0    # HUD edge arrows only for ground units this close ...
const UNIT_ARROW_MAX := 3          # ... and only the nearest few (30 arrows stacked on the edges)
const DRONE_DMG := 8.0
const SWARM_SIZE := 6   # HUD edge arrows only for ground units this close
const BOMB_COOLDOWN := 1.0
const BOMB_RADIUS := 34.0
const BOMB_DMG := 90.0
const KAMIKAZE_DMG := 34.0
const LAVA_RADIUS := 26.0
const LAVA_DMG := 28.0
const ASTEROID_RADIUS := 300.0
const ATTRACT_ROCK_T := 7.0          # s: the title's ASTEROID clip drops a faster rock (the clip skips on to ~5 s: 16 s of sim at a cut cost ~0.2 s on desktop, more on a phone)
const ASTEROID_WARN := 18.0         # countdown (s): the rock is in the sky the whole time (was 10)
const SHOCK_SPEED := 850.0          # m/s: the impact shockwave racing out over the water
const SHOCK_MAX := 2800.0           # m: it fades out here
const DEBRIS_COUNT := 34
const DEBRIS_GRAV := 70.0           # m/s² (slower than real: the arcs hang in the air)
const DEBRIS_HIT := 9.0             # damage if a burning rock hits you (a barrel roll dodges it)
# ---- QUAD GUNSHIP boss (wave 6). T: "Quad helicopter boss, boss meter in middle of screen, along
# with his charged meter, shoots a blue laser out of a bottom mounted cannon bigger than yours and
# the only way to dodge is top speed hard turn or a well tuned drift boost"
const BOSS_CHARGE := 8.0            # s to fill the cannon meter
const BOSS_CHARGE2 := 6.0           # phase 2: faster cannon
const BOSS_WARN := 2.8              # s from LOCK to FIRE: react (~0.3 s), drift 2.2 s (tier 2), let go ~0.3 s early
const BOSS_LOCK_FOLLOW := 8.0       # the lock lags you by ~1/8 s
const BOSS_TRACK := 240.0           # m/s: the beam's aim chases your LEAD point this fast. The beam's
                                    # light takes time to fly out (it bends), which costs it ~10 m/s,
                                    # so 240 here = the old 230 feel (T: "Yes" to 230). Measured over a
                                    # full 2 s shot: cruise 125 dead, boost 2 (220) half a hull, top
                                    # speed 255 across it escapes with ~16 m to spare.
const BOSS_NEAR_MISS := 30.0        # m past the edge of the beam: a near miss (slow-mo, +350)
const BOSS_BEAM_TIME := 2.0
const BOSS_BEAM_TIME2 := 2.4
const BOSS_ORBIT_R2 := 430.0
const BOSS_PHASE2_HP := 0.55        # phase 2 at 55% hull, or with 2 rotors down
const ROTOR_HP := 150.0             # each rotor: a weak spot (bolts x2 on it, x1.5 to the hull)
const ROTOR_HIT_R := 12.0
const ROTOR_HULL_DMG := 150.0       # losing a rotor also costs the hull this much
const BOSS_BEAM_R := 10.0           # m: hit radius round the beam line = the visible cyan core (yours is ~3 m)
const BOSS_BEAM_DPS := 55.0         # a full hit is ~a whole hull; a barrel roll does NOT dodge it
const BOSS_BEAM_RANGE := 2400.0
const BOSS_BEAM_SPEED := 2200.0     # m/s the beam's light flies: a sweep BENDS it; the gunner leads you by this
const BOSS_ORBIT_R := 650.0
const BOSS_ALT := 235.0
const LASER_BOSS_DMG := 260.0       # your super laser on the boss (5-6 lasers, or guns)
const LASER_ROTOR_DMG := 100.0      # ...and on the rotor nearest you
const BOSS_MUZZLE := Vector3(0.0, 2.5, -21.0) * DfPlane.BOSS_PX   # belly cannon tip (art px -> m; the stack's origin is its bottom slice)
const LOW_ALT := 14.0
const BOOST_LOW := 26.0
const BOOST_DRIFT := 16.0
const BOOST_HOOP := 30.0
const BOOST_KILL := 18.0
const BOOST_TAKEDOWN := 30.0
const HEAL_BETWEEN := 25.0
# Big laser (T's sheet): charges, locks on (red sparks in the reticle, target glows),
# then a homing beam bends into the target.
const LASER_CHARGE_TIME := 9.0
const KINDS_HP_KAMI := 18.0
const LASER_CONE := deg_to_rad(32.0)
const LASER_RANGE := 1100.0
const LASER_TRAVEL := 0.42      # seconds for the beam head to reach the target
const LASER_LINGER := 0.45
const LASER_BURST := 0.45       # seconds of the burst out of the cyclops visor
const VISOR_FWD := 9.0          # m from jet center to the cyclops visor
const LASER_SHIP_DMG := 80.0
# Cyan laser (T, 2026-11-26): a cleared ring course supercharges the laser: big and cyan, the
# jet sparks until it fires. "The cyan laser can chain multiple enemies possibly combo all of
# them. The enemies will spark blue instead of red if they will chain. When the cyan laser
# makes contact with enemy ship thunder also strikes the ship".
const CYAN := Color("39f3ff")
const CHAIN_RANGE := 380.0      # m from one chained enemy to the next
const CHAIN_HOP := 0.13         # s between hops
const CYAN_BOSS_DMG := 420.0    # cyan hit on the gunship hull (normal laser: 260)
const CYAN_SHIP_DMG := 240.0
const STRIKE_LIFE := 0.4
const ARC_LIFE := 0.35
const CHAIN_SCORE := 120.0      # per hop, times the hop number (combo)
const BOOST_FOV := [70.0, 82.0, 90.0, 104.0]
const WARP_FOV := [88.0, 100.0]                  # the warp: cruise / DASH (the kick sells the dash)

@onready var viewport: SubViewport = %Viewport
@onready var hud: Control = %Hud
@onready var controls: Control = %Controls
@onready var wave_label: Label = %WaveLabel
@onready var score_label: Label = %ScoreLabel
@onready var hp_bar: ProgressBar = %HpBar
@onready var boost_bar: ProgressBar = %BoostBar
var sheath_meter: DfSheathMeter    # T's katana laser meter (under the bars)
var minimap: DfMinimap
var hex_panel: DfHexPanel
var _ace_beaten_run := false      # the hex panel's 2nd square
var hard_done := false            # 1.0 item 5 (the hard section) sets it
var final_done := false           # 1.0 item 6 (the final boss) sets it
var progress_label: Label         # "BASES n/4 · PORTALS n/4" (1.0 run progress)
const HUD_MAX_W := 760.0          # wide screens: the top HUD block stays this wide (top-left)
## Gap under the phone HUD cluster (map + hexes) and the screen bottom edge.
const CLUSTER_LIFT := 64.0
const CLUSTER_LIFT_WIDE := 72.0
const TOP_RIGHT_PAD := 14.0             # wide: the map's gap from the top / right edge
const HEX_K := 0.75                      # wide: the hex panel (quest screen) = 25 % smaller than the map's height (T)
const WIDE_MAP_K := 1.93                 # wide screens: the map + hex panel scale (T: "bigger", then "33% bigger")
var status_bars: DfStatusBars      # T's 3-row HUD (shield / hull / boost); the old bars are hidden
var _hull_ghost := 100.0
var _ghost_hold := 0.0
var _ghost_hp_seen := 100.0
@onready var center_msg: Label = %CenterMsg
@onready var sub_msg: Label = %SubMsg
@onready var enemies_label: Label = %EnemiesLabel
@onready var rings_label: Label = %RingsLabel
@onready var flash_rect: ColorRect = %Flash
@onready var quit_button: Button = %QuitButton

var render: DfRender
var world: DfWorld
var weather: DfWeather
var fx: DfFx
var player: DfPlane
var enemies: Array = []
## T (2026-12-01): "lots of issues with the instance after warping back bosses bug out". A segment
## is an INSTANCE: on the way in, the open world's enemies (bosses too) are put aside here and the
## world's wave timers + boss triggers pause; on the way out they come back as they were.
var _world_enemies: Array = []
var ships: Array = []           # {node, pos, hp, alive, cd, bob}
var projectiles: Array = []     # {p, v, life, kind, dmg}
var state := "idle"             # idle, intro, wave, break, crash, over
var wave := 0
var waves_cleared := 0
var score := 0.0
var kills := 0
var takedowns := 0
var autopilot := false
var rng := RandomNumberGenerator.new()
var _timer := 0.0
var _fire_cd := 0.0
var _bomb_cd := 0.0
var _shake := 0.0
var _slowmo_until := 0
var _msg_t := 0.0
var _crash_point := Vector3.ZERO
var _crash_t := 0.0
var _cam_pos := Vector3.ZERO
var _cam_f := Vector3.ZERO                    # the trailing "behind" direction (SRB2 study)
var _warp_bank := 0.0                          # the warp camera's bank (rad) into the track's bends
var _cam_prev_player := Vector3.INF            # the rail camera carries along with the jet
const CAM_TURN_K := 6.0                       # how fast it catches up (1/s): lower = more trail
var _cam_yaw := 0.0
var _cam_up := Vector3.UP
var _look_ahead := 60.0
var _roll_key_was := 0
var dodge_t := 0.0                # "DODGE!" flash timer
var _cam_fov := 70.0
var _lava_t := 0.0
var _hit_say_cd := 0.0
var _low_say_cd := 0.0
var _hoop_say_cd := 0.0
var _red_flash := 0.0
var _white_flash := 0.0
# asteroid show (slice 14d, T: "Go nuts")
var ast_glance_t := 0.0             # > 0: the camera glances at the incoming rock (warning start)
var _ast_beep := 0                  # last countdown second that beeped
var shock: Dictionary = {}          # {center, r, alive}: the impact shockwave ring
var debris: Array = []              # {pos, vel, spin, size, trail: PackedVector3Array}
# KO replay (slice 15, T: "cinematic replay on ko like a fighting game and bars on top and bottom")
var sim_time := 0.0                 # seconds of simulated match time
var replay := DfReplay.new()
var _replay_at := -1.0              # sim_time when the pending replay starts (-1 = none)
var _ko: Dictionary = {}
var _last_kill: Dictionary = {}     # {t, pos, id}: the most recent kill (the KO candidate)
var _replay_back := ""              # state to go back to after the replay
var _after_replay_msg: Array = []   # [text, time, sub]: shown when the replay ends
var _lb := 0.0                      # letterbox bars 0..1
var debug_crash_at := -1.0          # --dfcrashat=S: wreck the jet at S s of match time (replay tests)
var boss: DfPlane = null            # the QUAD GUNSHIP while it lives
var boss_center := Vector3.ZERO    # its orbit centre: zone 0's base (DfWorld.base_point)
var boss_st: Dictionary = {}        # {charge, phase: charge|lock|fire|cool, aim, t, orbit, hit, beam_end, rotors, phase2, min_d, near}
var _ko_by := ""
var _lb_strip := 0.0                # 0..1: how far the bars have closed to the movie strip                    # what killed you ("beam" = the boss cannon), for the KO replay
var _lb_top: ColorRect
var _lb_bot: ColorRect
var _lb_label: Label
var _lb_caption: Label              # film-style caption in the bottom bar ("LASERED BY THE QUAD GUNSHIP")
var _lb_director: Label             # debug builds: the replay director's pick + score (tuning)
var _lb_rule_t: ColorRect           # thin gold rules on the strip edges
var _lb_rule_b: ColorRect
const LB_RATIO := 2.39              # the replay strip is a real movie frame
var _bomb_key_was := false
var _quit_armed := 0.0
var _target_lock: Variant = null
var laser_charge := 0.0          # 0..1
var laser_target: Variant = null # {"e": DfPlane} or {"s": ship dict}
var lasers: Array = []           # {t, target, end: Vector3, hit: bool}
var muzzle_t := 0.0              # muzzle flash timer (render)
var laser_burst_t := 0.0         # visor burst timer (render), counts down from LASER_BURST
var laser_burst_cyan := false
var cyan_laser := false          # supercharged by a ring course; spent by the next shot
# ---- T's SPARKLING GREEN CARDS (DfCards): the portal reward, per run, one per slot
var cards := {}                      # slot -> card id
var card_offer: Array = []           # ids on the pick screen (not empty = the game waits for a pick)
var card_pick: DfCardPick
var lance_t := 0.0                   # > 0: the LANCE beam is on (it follows your nose)
var _lance_hit := {}                 # what this lance shot already hit (once each)
var flare_t := 0.0                   # > 0: FLARES are burning; nearby enemies chase them, not you
var flare_pos := Vector3.ZERO
var _flare_decoy: DfPlane = null
var _gat_heat := 0.0                 # BURST GATLING: s of fire in this burst
var _gat_cool := 0.0                 # > 0: cooling between bursts

# ---------------------------------------------------------------- THE PIXEL-TRUE HUD (DfPix)
## T (2026-12-01): "All of the above make sure 5 is done consistently across the whole hud". The
## HUD, the card pick and the touch controls' drawing render in their own SubViewport at the
## world's 1/3 resolution (SHRINK), with the layout still in UI units (size_2d_override): one HUD
## pixel = one world pixel. Labels get the pixel font at whole sizes; outlines become 1 px shadows.
var hud_box: SubViewportContainer
var hud_vp: SubViewport
var _pix_theme: Theme
func _build_pixel_hud() -> void:
	hud_box = SubViewportContainer.new()
	hud_box.name = "PixelHud"
	hud_box.stretch = true
	hud_box.stretch_shrink = SHRINK
	hud_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud_box.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(hud_box)
	move_child(hud_box, hud.get_index())
	hud_vp = SubViewport.new()
	hud_vp.name = "PixelHudView"
	hud_vp.transparent_bg = true
	hud_vp.disable_3d = true
	hud_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	hud_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hud_vp.size_2d_override_stretch = true
	hud_box.add_child(hud_vp)
	_pix_theme = Theme.new()
	_pix_theme.default_font = DfPix.font()
	_pix_theme.default_font_size = DfPix.size(27)
	hud.reparent(hud_vp)
	var cv := DfControlsView.new()
	cv.name = "ControlsView"
	cv.src = controls
	controls.set("draw_proxy", cv)
	hud_vp.add_child(cv)
	card_pick.reparent(hud_vp)
	for c in [hud, cv, card_pick]:
		(c as Control).theme = _pix_theme
	_pixelize(hud)
	get_tree().node_added.connect(func(n: Node) -> void:
		if hud_vp != null and is_instance_valid(hud_vp) and hud_vp.is_ancestor_of(n):
			_pixelize(n))
	_fit_pixel_hud()

## Labels / buttons: the pixel font at a whole size; an outline becomes a 1 px drop shadow
## (a bitmap font has no outline).
func _pixelize(n: Node) -> void:
	if n is Label or n is Button or n is RichTextLabel:
		var c := n as Control
		var fs := c.get_theme_font_size("font_size") if c.has_theme_font_size_override("font_size") else 27
		c.add_theme_font_override("font", DfPix.font())
		c.add_theme_font_size_override("font_size", DfPix.size(fs))
		if c.has_theme_constant_override("outline_size") and c.get_theme_constant("outline_size") > 0:
			c.add_theme_color_override("font_shadow_color", c.get_theme_color("font_outline_color"))
			c.add_theme_constant_override("shadow_offset_x", int(DfPix.PX))
			c.add_theme_constant_override("shadow_offset_y", int(DfPix.PX))
			c.add_theme_constant_override("outline_size", 0)
	for ch in n.get_children():
		_pixelize(ch)

## The HUD layer's 2D size = the container's size in UI units (rendered at 1 / SHRINK).
func _fit_pixel_hud() -> void:
	if hud_box == null:
		return
	var want := Vector2i(size)                     # the dogfight's own rect (hud_box fills it)
	if want.x > 0 and want.y > 0 and hud_vp.size_2d_override != want:
		hud_vp.size_2d_override = want

func has_card(id: String) -> bool:
	return cards.values().has(id)

func give_card(id: String) -> void:
	cards[DfCards.slot_of(id)] = id

func offer_cards(n: int) -> void:
	card_offer = DfCards.offer(cards, n, rng)

## The pick (tap a card, or 1 / 2 / 3). A card in a full slot replaces the old one.
func pick_card(i: int) -> void:
	if i < 0 or i >= card_offer.size():
		return
	var id: String = card_offer[i]
	var old: String = cards.get(DfCards.slot_of(id), "")
	give_card(id)
	card_offer = []
	if controls != null:                 # the tap that picked must not also fire the laser / a bomb
		controls.laser_queued = false
		controls.bomb_queued = false
	Sfx.play("card", -2.0, 0.0)
	Sfx.play("power_up", -8.0, 0.0)
	checkpoint.emit()
	_show_msg(String(DfCards.CARDS[id].name), 2.0, ("replaces " + String(DfCards.CARDS[old].name)) if old != "" else String(DfCards.CARDS[id].fx))
	Game.radio_say("%s card. %s." % [String(DfCards.CARDS[id].name).capitalize(), DfCards.CARDS[id].fx])

func laser_charge_time() -> float:
	var t := LASER_CHARGE_TIME
	if has_card("overcharge"):
		t *= DfCards.OVER_CHARGE_K
	if has_card("lance"):
		t *= DfCards.LANCE_CHARGE_K
	return t

func boost_cap() -> float:
	return DfCards.OVER_BOOST_CAP if has_card("overcharge") else 100.0

## FLARES: aliens (the hive's skin, the Queen) are not fooled.
func is_alien(e: DfPlane) -> bool:
	return e.skin == "akami" or e.kind == "queen"

func flared(e: DfPlane) -> bool:
	return flare_t > 0.0 and not is_alien(e) and e.position.distance_to(flare_pos) < DfCards.FLARE_R

func _decoy() -> DfPlane:
	if _flare_decoy == null:
		_flare_decoy = DfPlane.new()
		_flare_decoy.setup("drone", flare_pos, 0.0)
	_flare_decoy.position = flare_pos
	_flare_decoy.vel = Vector3.ZERO
	return _flare_decoy
var chain_preview: Array = []    # targets the armed cyan laser would chain (sparks blue)
var zaps: Array = []             # {a, b, t, life, kind: "arc" | "strike", seed}
var _chain: Dictionary = {}      # running chain: {list, i, t, last, hits}
var rings := DfRings.new()
var _laser_key_was := false
var lock := DfLockOn.new()       # LOCK-ON SWEEP (T 2026-12-05, docs/lock-on.md): hold the laser, sweep, let go
var lock_hold := false           # demos / tests: the laser button is held
var _lock_held_was := false
var force_boost := false         # debug / screenshots
var debug_stage := 0             # debug: pin the boost stage (1..3)
var demo := ""                   # scripted demo for GIFs ("kami"); empty = normal play
var _demo_t := 0.0
var _demo_phase := ""
var demo_log: Array = []
var debug_orbit := -1.0          # debug: look at the jet from this angle (rad, 0 = behind, PI = front)
var debug_orbit_spin := 0.0      # debug: the orbit angle turns this fast (rad / s): an in-game turnaround
var _wave_def := {}

func _ready() -> void:
	tick_hz = wanted_tick_hz()                       # the game clock: 30 Hz (or ?fps=60 / --dffps=60)
	Game.radio.connect(_pilot_on_radio)
	render = DfRender.new()
	viewport.add_child(render)
	hud.draw.connect(_draw_hud)
	var bars_box: Control = boost_bar.get_parent()
	for ch in bars_box.get_children():
		ch.visible = false
	status_bars = DfStatusBars.new()
	status_bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_box.add_child(status_bars)
	sheath_meter = DfSheathMeter.new()               # T's katana = the laser meter
	bars_box.add_sibling(sheath_meter)
	progress_label = Label.new()                     # 1.0: run progress under the katana
	progress_label.add_theme_font_size_override("font_size", 14)
	progress_label.add_theme_color_override("font_color", Color("e8dcc0"))
	progress_label.add_theme_color_override("font_outline_color", Color.BLACK)
	progress_label.add_theme_constant_override("outline_size", 4)
	progress_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheath_meter.add_sibling(progress_label)
	ko_badge = DfKoBadge.new()                       # T's KO combo badge (sketch IMG_5769)
	ko_badge.name = "KoBadge"
	hud.add_child(ko_badge)
	ko_badge.visible = false
	card_pick = DfCardPick.new()                     # T's green cards: the pick screen + held chips
	card_pick.name = "CardPick"
	card_pick.game = self
	add_child(card_pick)                             # after Controls: on top, gets the taps first
	_build_pixel_hud()
	hex_panel = DfHexPanel.new()                     # T's hex panel = run completion (phone: right of the minimap)
	hex_panel.game = self
	hud.add_child(hex_panel)
	minimap = DfMinimap.new()                        # T: "between buttons and top right on pc"
	minimap.game = self
	hud.add_child(minimap)
	shell = DfShell.new()                            # the SHELL: title, pause, settings, the board (on top)
	shell.name = "Shell"
	shell.game = self
	hud_vp.add_child(shell)
	shell.theme = _pix_theme
	quit_button.pressed.connect(func() -> void:
		if shell != null:
			shell.open_pause()
		else:
			_on_quit())
	# cinematic letterbox bars (KO + replay), on top of everything
	_lb_top = ColorRect.new()
	_lb_bot = ColorRect.new()
	for r in [_lb_top, _lb_bot]:
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.visible = false
		add_child(r)
	_lb_label = Label.new()
	_lb_label.text = "REPLAY"
	_lb_label.add_theme_font_size_override("font_size", 26)
	_lb_label.add_theme_color_override("font_color", Color("ffe14a"))
	_lb_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_lb_label.add_theme_constant_override("outline_size", 9)
	_lb_label.visible = false
	_lb_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lb_label)
	_lb_caption = Label.new()
	_lb_caption.add_theme_font_size_override("font_size", 24)
	_lb_caption.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	_lb_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lb_caption.visible = false
	_lb_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lb_caption)
	_lb_director = Label.new()
	_lb_director.add_theme_font_size_override("font_size", 14)
	_lb_director.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_lb_director.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_director.visible = false
	_lb_director.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lb_director)
	_lb_rule_t = ColorRect.new()
	_lb_rule_b = ColorRect.new()
	for r in [_lb_rule_t, _lb_rule_b]:
		r.color = Color(1.0, 0.8, 0.35, 0.55)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.visible = false
		add_child(r)

# =====================================================================
# Setup
# =====================================================================
func start(seed_value := -1) -> void:
	# T (2026-11-30): "when you respawn you respawn in the tunnel". A new match must leave any
	# segment: the crash ends the match, but rail_on / seg used to survive into the next one.
	rail_on = false
	seg = null
	_world_enemies = []
	ko_combo = 0
	# A real match (not a title demo) never starts under a shell screen: a start from outside the
	# shell (the debug flags, the tests) must not leave the radio quiet or an end screen up.
	if not attract:
		Game.radio_quiet = false
		Game.sfx_attract_mute = false
		if shell != null and shell.scr != "":
			shell._close()
	ko_cheers = 0
	_ko_last_t = -INF
	rail_s = 0.0
	rail_off = Vector2.ZERO
	rail_result = ""
	seg_clear_at = -INF
	_seg_next = 0
	seg_spawned = 0
	laser_charge = 0.0
	lasers = []
	laser_target = null
	lock.reset()
	lock_hold = false
	_lock_held_was = false
	muzzle_t = 0.0
	_gate_pts = {}                   # a new world: its gates
	rainbow_open_at = -1.0           # 1.0 item 4: sealed again
	rainbow_entered = false
	cards = {}                       # T: cards last one run
	run_aces = []
	paused = false
	won = false
	tut_on = false                   # a crash in training must not leave the next match waiting
	_tut_drone = null
	card_offer = []
	lance_t = 0.0
	_lance_hit = {}
	flare_t = 0.0
	_gat_heat = 0.0
	_gat_cool = 0.0
	if seed_value >= 0:
		rng.seed = seed_value
		seed(seed_value)
		weather_rng.seed = seed_value * 7919 + 13
	else:
		rng.randomize()
		weather_rng.randomize()
	weather_log = []
	world = DfWorld.new()
	world_seed = rng.randi_range(1, 9999) if seed_value < 0 else seed_value
	world.build(world_seed, attract)          # the title: a cached map (montage cuts every 2.5 s)
	weather = DfWeather.new()
	weather.setup(world)
	rings.setup(func(p: Vector3) -> float: return world.ground_y(p), (seed_value if seed_value >= 0 else rng.randi()) + 77, world.spires)
	rings.highway = true            # slice 16u: courses are highways between zones (demos override the kind: plain)
	cyan_laser = false
	chain_preview = []
	zaps = []
	_chain = {}
	weather.lightning.connect(_on_lightning)
	weather.asteroid_impact.connect(_on_impact)
	fx = DfFx.new()
	player = DfPlane.new()
	player.setup("player", DfWorld.wk(Vector3(0, 90, 900)), 0.0)
	_hull_ghost = player.hp
	_ghost_hp_seen = player.hp
	player.free = true                # full 360 flight
	player.assist = Game.df_assist
	_cam_up = Vector3.UP
	player.boost = 40.0
	_cam_pos = player.position + Vector3(0, 8, 34)
	_cam_yaw = player.yaw
	render.setup(self)
	enemies.clear()
	ships.clear()
	_add_ground_units()
	queen = null
	queen_done = false
	mill = null
	mill_done = false
	mill_st = {}
	dragon = null
	dragon_done = false
	drg = null
	hive_kills = 0
	_aces_out.clear()
	bases_down.clear()
	portals_done.clear()
	_ace_beaten_run = false
	hard_done = false
	prism_out_t = -1.0
	prism_sparks.clear()
	final_done = false
	killed_by_ace = {}
	allies.clear()
	_allies_joined.clear()
	_last_src = null
	_pilot_hit_t = 0.0
	_pilot_kill_t = 0.0
	_pilot_ear_t = 0.0
	_pilot_shock_t = 0.0
	projectiles.clear()
	wave = 0
	waves_cleared = 0
	score = 0.0
	kills = 0
	takedowns = 0
	state = "intro"
	_timer = 3.0
	_crash_t = 0.0
	sim_time = 0.0
	boss = null
	boss_st = {}
	_ko_by = ""
	replay = DfReplay.new()
	replay.full_frame = Game.is_phone()
	_replay_at = -1.0
	_last_kill = {}
	_lb = 0.0
	_quit_armed = 0.0
	quit_button.text = "II"                 # the shell's PAUSE button (QUIT is in the pause menu)
	# T: "Make sure the wave 1 weather loads on boot": roll wave 1 now and show it during
	# GET READY (it used to start in morning and switch when the wave began).
	_wave1_plan = wave_plan(1)
	weather.set_preset(_wave1_plan.preset, true)
	_update_camera(0.0)
	controls.release_all()
	controls.enabled = true
	Engine.time_scale = 1.0
	_show_msg("GET READY", 2.5, "Drag left side to steer · BOOST · DRIFT · SPIN")
	Game.say.emit("df_start", 3)

# =====================================================================
# Main loop
# =====================================================================
## THE GAME CLOCK (T 2026-12-01: "We need to smooth the motion and camera totally" + "Maybe a
## locked framerate?"). Mechanics studied in SRB2's source (not copied): real time fills a bucket;
## each 1 / tick_hz s in it runs ONE fixed game tick (sim + camera), so the speed and the camera's
## feel never depend on the frame rate. At most MAX_TICKS per frame; a longer stall is dropped (no
## catch-up spiral). The renderer redraws only when a tick ran, and the display is capped to
## tick_hz: one even step per drawn frame. Slow-mo keeps ticking at the real rate, each tick shorter.
## 30 Hz by default; `?fps=60` (web) or `--dffps=60` (PC) to compare.
const MAX_TICKS := 3
var tick_hz := 30
var _tick_acc := 0.0
var _cam_look := Vector3.INF
var render_due := true                       # DfRender: redraw this frame?
var frame_dt := 0.0                          # DfRender: game time advanced this frame

static func wanted_tick_hz() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dffps="):
			return clampi(int(a.trim_prefix("--dffps=")), 20, 120)
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("window.location.search", true)
		if q is String and String(q).contains("fps=60"):
			return 60
	return 30

func _process(delta: float) -> void:
	render_due = true
	frame_dt = delta
	_fit_pixel_hud()                         # first: a pause / an end screen in frame 1 must not see a 0-size HUD layer
	if state == "idle" or state == "over" or world == null:
		if Engine.max_fps != 0:
			Engine.max_fps = 0                     # menus: the screen's own rate
		_letterbox(delta)
		return
	if Engine.max_fps != tick_hz:
		Engine.max_fps = tick_hz
	if paused:                          # the shell's PAUSE: the world holds its last frame
		render_due = false
		_letterbox(delta)
		return
	if state == "replay":
		if replay.step(self, delta):
			var c: Array = replay.camera(self)
			# the replay gives a HORIZONTAL fov (it fills the 2.39:1 strip); the renderer wants vertical
			var vs: Vector2 = render.view_size
			var vfov := rad_to_deg(2.0 * atan(tan(deg_to_rad(float(c[2])) * 0.5) * vs.y / maxf(1.0, vs.x)))
			render.set_camera_frame(c[0], c[1], c[3] if c.size() > 3 else Vector3.UP, minf(vfov, 150.0))
		else:
			_end_replay()
		_letterbox(delta)
		return
	if not card_offer.is_empty():       # the card pick: the world waits
		render_due = false
		_update_hud(delta)
		_letterbox(delta)
		return
	var pt := DfProf.t0()
	var ts := maxf(Engine.time_scale, 0.01)
	_tick_acc += delta / ts                      # real time (slow-mo: same tick rate, shorter ticks)
	var step := 1.0 / tick_hz
	var n := 0
	frame_dt = 0.0
	while _tick_acc >= step and n < MAX_TICKS:
		_tick_acc -= step
		n += 1
		var d := step * ts
		sim_step(d)
		frame_dt += d
		if _replay_at >= 0.0 and sim_time >= _replay_at:
			break
		_update_camera(d)
		if state == "replay" or not card_offer.is_empty():
			break
	if _tick_acc >= step:
		_tick_acc = fmod(_tick_acc, step)            # a long stall: drop it, do not catch up
	render_due = n > 0
	DfProf.add("sim", pt)
	if _replay_at >= 0.0 and sim_time >= _replay_at:
		_replay_at = -1.0
		_begin_replay()
		_letterbox(delta)
		return
	pt = DfProf.t0()
	_fit_pixel_hud()
	_update_hud(delta)
	DfProf.add("camera+hud", pt)
	DfProf.tick()
	_letterbox(delta)
	if _slowmo_until > 0 and Time.get_ticks_msec() > _slowmo_until:
		Engine.time_scale = 1.0
		_slowmo_until = 0

var _radio_zone := -1
# ---------------------------------------------------------------- 1.0 item 2: THE MILLSTONE
## The Sky Isles boss: a fortress island with a giant windmill on zone 2's base. Its 4 SAILS
## shield the purple mine CORE under the island: shoot the sails down (hubs), then the core.
## Attacks: GUST (the mill spins up and shoves you away when you are in front of the sails),
## MINE CARTS (slow shells from the mine tracks underneath), 2 rim snipers. Wakes at MILL_SPOT.
const MILL_SPOT := 1500.0
const MILL_SAIL_HP := 140.0
const MILL_SAIL_R := 70.0          # m from the sail centre to a hub
const MILL_HUB_R := 16.0           # hit sphere of a sail hub
const MILL_SPIN := 0.6             # rad/s; x3 in a gust
const MILL_GUST_EVERY := 7.0
const MILL_GUST_T := 2.5
const MILL_GUST_PUSH := 55.0       # m/s shove
const MILL_GUST_RANGE := 1000.0
const MILL_CART_EVERY := 3.5
const MILL_CART_DMG := 14.0
const MILL_SCORE := 2500.0
var mill: DfPlane = null
var mill_done := false
var mill_st := {}                  # sails [hp x4], spin, t, gust_t, cart_t, gusting

func mill_center() -> Vector3:     # the fortress top centre
	return world.fortress.pos
func mill_normal() -> Vector3:     # the way the sails face (turns slowly)
	var y: float = float(mill_st.get("t", 0.0)) * 0.12
	return Vector3(sin(y), 0.0, cos(y))
func mill_sail_center() -> Vector3:
	return mill_center() + Vector3.UP * 92.0 + mill_normal() * 14.0
func mill_hub(k: int) -> Vector3:
	var n := mill_normal()
	var r := n.cross(Vector3.UP).normalized()
	var a: float = float(mill_st.get("spin", 0.0)) + PI * 0.5 * k
	return mill_sail_center() + (r * cos(a) + Vector3.UP * sin(a)) * MILL_SAIL_R
func mill_core() -> Vector3:
	return mill_center() - Vector3.UP * world.fortress.depth * 0.55
func mill_sails_up() -> int:
	var n := 0
	for h in mill_st.get("sails", []):
		if float(h) > 0.0:
			n += 1
	return n

func _mill_spawn() -> void:
	mill = DfPlane.new()
	mill.setup("millstone", mill_core(), 0.0)
	enemies.append(mill)
	mill_st = {"sails": [MILL_SAIL_HP, MILL_SAIL_HP, MILL_SAIL_HP, MILL_SAIL_HP], "spin": 0.0, "t": 0.0, "gust_t": MILL_GUST_EVERY, "cart_t": 2.0, "gusting": 0.0}
	_show_msg("THE MILLSTONE", 2.5, "Shoot the sails, then the core")
	Game.radio_say("THE MILLSTONE wakes. Its sails shield the core: cut them down. Stay out of the wind.")
	Sfx.play("warning", -4.0, 0.0)

func _mill_step(e: DfPlane, dt: float) -> void:
	var st := mill_st
	st.t = float(st.t) + dt
	e.position = mill_core()
	var gusting: float = maxf(0.0, float(st.gusting) - dt)
	st.gusting = gusting
	if mill_sails_up() > 0:
		st.spin = float(st.spin) + MILL_SPIN * (3.0 if gusting > 0.0 else 1.0) * dt
		st.gust_t = float(st.gust_t) - dt
		if float(st.gust_t) <= 0.0:
			st.gust_t = MILL_GUST_EVERY
			st.gusting = MILL_GUST_T
			Sfx.play("boost_loop", -8.0, 0.0)
		if gusting > 0.0 and state == "wave":   # GUST: shove the jet away from the sails
			var c := mill_sail_center()
			var to := player.position - c
			if to.length() < MILL_GUST_RANGE and to.dot(mill_normal()) > 0.0:
				player.position += Vector3(to.x, 0.0, to.z).normalized() * MILL_GUST_PUSH * dt
	st.cart_t = float(st.cart_t) - dt
	if float(st.cart_t) <= 0.0 and state == "wave" and player.position.distance_to(mill_core()) < MILL_SPOT:
		st.cart_t = MILL_CART_EVERY
		for k in 2:                                 # MINE CARTS from the tracks underneath
			var from := mill_core() + Vector3(rng.randf_range(-40, 40), -10.0, rng.randf_range(-40, 40))
			var spd := FLAK_SPEED * 0.7
			var t := from.distance_to(player.position) / spd
			var aim: Vector3 = player.position + player.vel * t * 0.8
			projectiles.append({"p": from, "v": (aim - from).normalized() * spd, "life": t, "kind": "flak", "dmg": MILL_CART_DMG})

func _mill_hit_sail(k: int, dmg: float) -> void:
	var sails: Array = mill_st.sails
	if float(sails[k]) <= 0.0:
		return
	sails[k] = float(sails[k]) - dmg
	if float(sails[k]) <= 0.0:
		fx.explosion(mill_hub(k), 1.8)
		_shake = maxf(_shake, 0.5)
		var up := mill_sails_up()
		_show_msg("SAIL DOWN!", 1.2, "%d left" % up if up > 0 else "THE CORE IS EXPOSED")
		if up == 0:
			Game.radio_say("The sails are down. The core under the island is open: hit it!")

## The nearest live sail to p (or -1).
func _mill_nearest_sail(p: Vector3) -> int:
	var ri := -1
	var rd := INF
	for k in 4:
		if float(mill_st.sails[k]) > 0.0 and mill_hub(k).distance_to(p) < rd:
			rd = mill_hub(k).distance_to(p)
			ri = k
	return ri

func _mill_down(e: DfPlane) -> void:
	mill_done = true
	_take_base(DfWorld.SKY_ZONE)
	score += MILL_SCORE
	kills += 1
	for k in 5:
		fx.explosion(e.position + Vector3(rng.randf_range(-40, 40), rng.randf_range(-20, 30), rng.randf_range(-40, 40)), 2.4)
	_shake = maxf(_shake, 1.2)
	Sfx.play("explosion_big", -3.0, 0.0)
	_takedown("MILLSTONE DOWN!", 600.0, true)
	mill = null
# ---------------------------------------------------------------- 1.0 item 3: T's SNAKE DRAGON
## Zone 4's boss (T, 2026-11-30: "Zone 4 boss", "Build it now"). Rules + motion: DfDragon.
## Here: wake-up, hit routing (bands first, then the armoured head), its attacks on you, the end.
var dragon: DfPlane = null
var dragon_done := false
var drg: DfDragon = null
var _drg_beam_t := 0.2
# ---------------------------------------------------------------- T's KO COMBO (2026-11-30)
## "KO x1, make it change color and escalate in gradient to higher counts". Every KO within
## KO_WINDOW s of the last adds 1 (DfKoBadge shows it, colours climb a stepped heat ramp).
## Each step past x1 adds KO_COMBO_BONUS of the kill's points.
## T: "Meter timer shrinks as you go along": the window gets KO_WINDOW_STEP shorter per step
## (KO_WINDOW_MIN floor). "cheers play if you hit rainbow and repeat for each hit": from x
## KO_RAINBOW (the badge's rainbow tier) every KO plays the crowd cheer.
const KO_WINDOW := 3.0
const KO_WINDOW_STEP := 0.15
const KO_WINDOW_MIN := 1.4
const KO_RAINBOW := 10
const KO_COMBO_BONUS := 0.1
var ko_badge: DfKoBadge
var ko_combo := 0
var ko_cheers := 0                    # cheers played this match (tests)
var _ko_last_t := -INF

## The window for the NEXT KO when the chain stands at n.
func ko_window(n: int) -> float:
	return maxf(KO_WINDOW_MIN, KO_WINDOW - KO_WINDOW_STEP * maxi(0, n - 1))

func _ko_hit(pts: float) -> void:
	if sim_time - _ko_last_t > ko_window(ko_combo):
		ko_combo = 0
	ko_combo += 1
	_ko_last_t = sim_time
	score += pts * KO_COMBO_BONUS * (ko_combo - 1)
	if ko_combo >= KO_RAINBOW:
		ko_cheers += 1
		Sfx.play("cheer", -3.0, 0.08)
	if ko_badge != null:
		ko_badge.pop(ko_combo, ko_window(ko_combo))
const DRAGON_ZONE := 3

func dragon_lair() -> Vector3:
	var b := DfWorld.base_point(DRAGON_ZONE).lerp(DfWorld.zone_center(DRAGON_ZONE), 0.35)
	return Vector3(b.x, DfDragon.ALT, b.z)

func _dragon_spawn() -> void:
	drg = DfDragon.new()
	drg.setup(dragon_lair())
	dragon = DfPlane.new()
	dragon.setup("dragon", drg.head, 0.0)
	enemies.append(dragon)
	_show_msg("SNAKE DRAGON", 2.5, "Shoot off its bands, then the head")
	Game.radio_say("Something huge in the clouds... a SNAKE DRAGON. Its bands armour the head: shoot them off. Stay out of that mouth.")
	Sfx.play("warning", -4.0, 0.0)

func _dragon_step(e: DfPlane, dt: float) -> void:
	var ev: Array = drg.step(dt, player.position)
	e.position = drg.head
	e.yaw = atan2(-drg.fwd.x, -drg.fwd.z)
	for x in ev:
		match x[0]:
			"charge":
				Sfx.play("laser_charge", -2.0, 0.0)
				Game.radio_say("Its mane's lighting up. Get off its line!")
			"fire":
				Sfx.play("laser_fire", -1.0, 0.0)
				_shake = maxf(_shake, 0.5)
			"claw_tell":
				Sfx.play("warning", -6.0, 0.0)
			"claw_hit":
				if (state == "wave" or state == "break") and not player.rolling():
					_hit_player(DfDragon.CLAW_DMG, false, drg.arm_pos())
					player.position += (player.position - drg.arm_pos()).normalized() * 18.0
					_shake = maxf(_shake, 0.7)
	if state != "wave" and state != "break":               # it fights on between waves too
		return
	if drg.in_beam(player.position):                          # the big green laser: hits in 0.2 s ticks
		_drg_beam_t += dt                                      # (one flash + sound per tick, not per frame)
		if _drg_beam_t >= 0.2:
			_drg_beam_t -= 0.2
			_hit_player(DfDragon.BEAM_DPS * 0.2, false, drg.mouth())
	else:
		_drg_beam_t = 0.2                                      # the first frame in the beam hits at once
	if drg.body_cd <= 0.0 and drg.touching(player.position, player.radius) >= -1:
		drg.body_cd = 0.8
		_hit_player(DfDragon.BODY_DMG, false, drg.head)
		_shake = maxf(_shake, 0.4)

func _dragon_hit_band(k: int, dmg: float) -> void:
	if drg.hit_band(k, dmg):
		fx.explosion(drg.band_pos(k), 2.0)
		_shake = maxf(_shake, 0.5)
		var up := drg.bands_up()
		_show_msg("BAND DOWN!", 1.2, "%d left" % up if up > 0 else "THE HEAD IS OPEN")
		if up == 0:
			Game.radio_say("Every band's off. The head is open: finish it!")

## Guns / laser / cyan on the dragon: a live band takes it, else the head (armoured while bands stand).
func _dragon_take(e: DfPlane, dmg: float, near: Vector3) -> void:
	if drg.bands_up() > 0:
		_dragon_hit_band(drg.nearest_band(near), dmg * 0.6)
	elif e.damage(dmg):
		_kill_enemy(e, "player")

func _dragon_down(e: DfPlane) -> void:
	dragon_done = true
	_take_base(DRAGON_ZONE)
	score += DfDragon.SCORE
	kills += 1
	for k in DfDragon.BANDS:
		fx.explosion(drg.band_pos(k), 2.2)
	fx.explosion(e.position, 3.0)
	_shake = maxf(_shake, 1.2)
	Sfx.play("explosion_big", -3.0, 0.0)
	_takedown("DRAGON DOWN!", 600.0, true)
	dragon = null
# ---------------------------------------------------------------- DOGFIGHT 1.0: RUN PROGRESS
## T: "a full run to be all bosses all portals". Per RUN (not saved): the 4 bases (boss down)
## and the 4 portals (linear segment cleared). All 8 -> the rainbow gate (1.0 item 4).
## Zone bosses: 0 gunship, 1 Queen, 2 + 3 not built yet. Portals: 2 (Sky Isles) built.
const ZONES := 4
var bases_down: Array = []         # zone ints, this run
var portals_done: Array = []       # zone ints, this run
const BOSS_BUILT := [true, true, true, true]
const PORTAL_BUILT := [true, true, true, true]       # T: "a city one and a cave one for sure" + "and a space one"

func _take_base(z: int) -> void:
	if bases_down.has(z):
		return
	bases_down.append(z)
	checkpoint.emit()
	Game.radio_say("BASE TAKEN: %s. Bases %d/%d, portals %d/%d." % [DfWorld.ZONE_NAMES[z], bases_down.size(), ZONES, portals_done.size(), ZONES])
	_check_gate()

func _clear_portal(z: int) -> void:
	if portals_done.has(z):
		return
	portals_done.append(z)
	_check_gate()
	checkpoint.emit()

func run_complete() -> bool:
	return bases_down.size() >= ZONES and portals_done.size() >= ZONES

func _check_gate() -> void:
	if run_complete() and rainbow_open_at < 0.0:
		rainbow_open_at = sim_time
		Game.radio_say("All bases, all portals. The RAINBOW GATE is open. Center of the map, pilot.")
		_show_msg("RAINBOW GATE OPEN", 3.0, "the middle of the map")
		Sfx.play("win", -2.0, 0.0)
		Sfx.play("power_up", -4.0, 0.0)

# ---------------------------------------------------------------- 1.0 ITEM 4: THE RAINBOW GATE
## docs/dogfight-1.0.md: "All 4 bases + all 4 portals -> the RAINBOW GATE opens (in the middle of
## the diamond)". It stands in the middle from the start, SEALED: 8 lamps round its rim (4 bases,
## 4 portals) light as you take each one, so the run's progress shows in the world. At 8/8 it
## opens: 7 rainbow bands unfurl, a rainbow light column. Through it: the hard section (1.0 item 5).
const RAINBOW_R := 90.0
const RAINBOW_ALT := 170.0                   # m over the ground
const RAINBOW_IN := 0.85                     # fly closer than R x this to its centre
var rainbow_open_at := -1.0                  # sim_time it opened (-1 = sealed); the unfurl animation
var rainbow_entered := false
func rainbow_center() -> Vector3:
	var c := DfWorld.center()
	c.y = (world.ground_y(c) if world != null else 0.0) + RAINBOW_ALT
	return c
func rainbow_normal() -> Vector3:
	var d := player.position - rainbow_center() if player != null else Vector3.BACK
	d.y = 0.0
	return d.normalized() if d.length() > 0.1 else Vector3.BACK
func rainbow_open() -> bool:
	return run_complete()
## The 8 lamps: [bases 0..3, portals 0..3], true = lit.
func rainbow_locks() -> Array:
	var out: Array = []
	for z in ZONES:
		out.append(bases_down.has(z))
	for z in ZONES:
		out.append(portals_done.has(z))
	return out

func _enter_rainbow() -> void:
	rainbow_entered = true
	_white_flash = maxf(_white_flash, 1.0)
	_shake = maxf(_shake, 0.6)
	Sfx.play("power_up", 0.0, 0.0)
	Sfx.play("thunder", -6.0, 0.0)
	_enter_rail(DfSegment.WARP)                       # 1.0 item 5: THE WARP TUNNEL (T: "a fast warp tunnel")
	Game.radio_say("WARP TUNNEL! Find the gap in every gate. It only gets faster.")
# ---------------------------------------------------------------- NEMESIS ACES (DfAces)
const ACE_CHANCE := 0.45          # per wave from wave 2 (the first wave 2 of a match: always, if you have one)
var _last_src: Variant = null     # who hit you last (a DfPlane), for the ace promotion
var _last_src_t := -99.0
var _aces_out: Array = []         # ace names flown this match
var killed_by_ace := {}
const TENUOUS_HP := 0.6
const TENUOUS_T := 15.0
# ---------------------------------------------------------------- ALLIES (beaten aces fly with you)
## T: "When they are beaten they will be attainable allies that join you after completing a
## vertical section on a run. You can have up to 3 allies with small health and shield bars.
## They cannot shoot lasers. They instead have faster speed and will sometimes maneuver around
## you to help kill swamped enemies but mostly fly on their own and try to kill enemies with
## their guns". One joins per linear segment cleared (`_exit_rail`), from Game.df_aces_beaten.
const MAX_ALLIES := 3
const ALLY_HP := 40.0
const ALLY_SHIELD := 20.0
const ALLY_SPEED := 1.25            # x a fighter's speed
const ALLY_FIRE := 0.35             # s between rounds
const ALLY_DMG := 3.0
const SWAMP_R := 450.0              # enemies this close to you ...
const SWAMP_N := 3                  # ... this many = you are swamped
const HELP_CHANCE := 0.35           # per re-think (every ALLY_THINK s) when swamped
const ALLY_THINK := 2.5
var allies: Array = []              # DfPlane, is_ally
var _allies_joined: Array = []      # names that joined this run

func _add_ally(name: String) -> DfPlane:
	var a := DfPlane.new()
	a.setup("fighter", player.position - player.forward() * 60.0 + player.right() * (25.0 * (allies.size() + 1)), player.yaw)
	a.is_ally = true
	a.ace = {"name": name, "rank": 0}
	a.max_hp = ALLY_HP
	a.hp = ALLY_HP
	a.shield = ALLY_SHIELD
	a.ace_mult = ALLY_SPEED
	a.set_meta2("target", null)
	a.set_meta2("think", 0.0)
	a.fire_cd = 0.0
	allies.append(a)
	_allies_joined.append(name)
	return a

func _maybe_join_ally() -> void:
	if allies.size() >= MAX_ALLIES:
		return
	for b in Game.df_aces_beaten:
		if not _allies_joined.has(String(b.name)):
			_add_ally(String(b.name))
			Game.radio_say("%s flies with you now. Old grudges, new wing." % b.name)
			return

func _ally_down(a: DfPlane) -> void:
	a.alive = false
	fx.explosion(a.position, 1.0)
	Game.radio_say("%s is down! Back next run." % a.ace.name)

## Who an enemy chases / shoots: you, or a much closer ally.
func _enemy_target(e: DfPlane) -> DfPlane:
	if flared(e):
		return _decoy()                    # FLARES: it chases (and shoots) the flares
	var t: DfPlane = player
	var best := e.position.distance_to(player.position) * 0.7
	for a in allies:
		if a.alive:
			var d: float = e.position.distance_to(a.position)
			if d < best:
				best = d
				t = a
	return t

func _allies_step(dt: float) -> void:
	var swamped := 0
	for e in enemies:
		if e.alive and e.position.distance_to(player.position) < SWAMP_R:
			swamped += 1
	for a in allies:
		if not a.alive:
			continue
		var think: float = float(a.get_meta2("think")) - dt
		var tgt: Variant = a.get_meta2("target")
		if think <= 0.0 or tgt == null or not (tgt as DfPlane).alive:
			think = ALLY_THINK
			tgt = null
			var from: Vector3 = a.position
			if swamped >= SWAMP_N and rng.randf() < HELP_CHANCE:
				from = player.position                    # swing round and help you
			var best := INF
			for e in enemies:
				if e.alive and e.kind != "queen" and e.kind != "boss":
					var d: float = e.position.distance_to(from)
					if d < best:
						best = d
						tgt = e
			a.set_meta2("target", tgt)
		a.set_meta2("think", think)
		var chase: DfPlane = tgt if tgt != null else player
		a.ai_think(chase, world.ground_y, dt)
		a.step(dt)
		a.position = DfWorld.clamp_inside(a.position, 60.0)
		if a.position.y < world.ground_y(a.position) + 8.0:
			a.position.y = world.ground_y(a.position) + 8.0
		a.fire_cd -= dt
		if tgt != null and a.fire_cd <= 0.0:
			var te: DfPlane = tgt
			var d2: float = a.position.distance_to(te.position)
			if d2 < ENEMY_GUN_RANGE * 1.2 and a.angle_to_point(te.position) < ENEMY_GUN_CONE * 2.0:
				a.fire_cd = ALLY_FIRE
				var mz: Vector3 = a.position + a.forward() * 6.0
				var aim: Vector3 = te.position + te.vel * (d2 / BULLET_SPEED)
				projectiles.append({"p": mz, "v": (aim - mz).normalized() * BULLET_SPEED, "life": BULLET_LIFE, "kind": "bullet", "dmg": ALLY_DMG, "ally": true})
	for a in allies.duplicate():
		if not a.alive:
			allies.erase(a)

func _maybe_send_ace() -> void:
	var waiting: Array = Game.df_aces.filter(func(a): return not _aces_out.has(String(a.name)))
	if waiting.is_empty():
		return
	if not (wave == 2 and _aces_out.is_empty()) and rng.randf() > ACE_CHANCE:
		return
	var ad: Dictionary = waiting[rng.randi() % waiting.size()]
	_aces_out.append(String(ad.name))
	var kind := String(ad.get("kind", "fighter"))
	_spawn_enemy("fighter" if kind != "kamikaze" else "kamikaze")
	var e: DfPlane = enemies[enemies.size() - 1]
	var rank := int(ad.rank)
	e.ace = ad
	e.max_hp = DfAces.hp_for(DfPlane.KINDS[e.kind].hp, rank)
	e.hp = e.max_hp
	e.ace_mult = 1.0 + 0.05 * rank
	if rank >= 5:                                   # commander: 2 wingmen
		for k in 2:
			_spawn_enemy("fighter")
	_pilot_shock_t = 1.0
	var tr := DfAces.traits(rank)
	Game.radio_say("ACE %s is back. Rank %d%s. It remembers you." % [ad.name, rank, (": " + ", ".join(tr)) if not tr.is_empty() else ""])
	_show_msg("NEMESIS: %s" % ad.name, 2.5, "Rank %d. Settle it." % rank)

## The jet that just shot you down becomes an ace (or ranks up if it already is one). Saved.
func _promote_killer() -> void:
	killed_by_ace = {}
	if demo != "" or not (_last_src is DfPlane) or sim_time - _last_src_t > 3.0:
		return
	var k: DfPlane = _last_src
	if not is_instance_valid(k) or not (k.kind == "fighter" or k.kind == "kamikaze"):
		return
	if not k.ace.is_empty():
		# T: "Nemesis aces get stronger when they beat you in tenuous combat": a rank only for a
		# hard-won kill (you had it under TENUOUS_HP of its hull, or the duel lasted TENUOUS_T s)
		var tenuous: bool = k.hp < k.max_hp * TENUOUS_HP or k.duel_t >= TENUOUS_T
		for a in Game.df_aces:
			if a.name == k.ace.name:
				if tenuous:
					a.rank = mini(DfAces.MAX_RANK, int(a.rank) + 1)
				a.kills = int(a.kills) + 1
				killed_by_ace = a.duplicate()
				killed_by_ace.tenuous = tenuous
	else:
		var taken: Array = Game.df_aces.map(func(a): return a.name) + Game.df_aces_beaten.map(func(a): return a.name)
		var nd := {"name": DfAces.new_name(rng, taken), "rank": 1, "kills": 1, "kind": k.kind, "zone": DfWorld.zone_of(k.position)}
		Game.df_aces.append(nd)
		while Game.df_aces.size() > DfAces.MAX_ACES:
			Game.df_aces.pop_front()
		killed_by_ace = nd
	Game.save_game()

func _ace_down(e: DfPlane) -> void:
	var ad: Dictionary = e.ace
	for a in Game.df_aces.duplicate():
		if a.name == ad.name:
			Game.df_aces.erase(a)
	Game.df_aces_beaten.append({"name": ad.name, "rank": int(ad.rank)})
	_ace_beaten_run = true
	run_aces.append({"name": String(ad.name), "rank": int(ad.rank)})
	score += 500.0 * int(ad.rank)
	_pilot_kill_t = 1.5
	_shake = maxf(_shake, 0.8)
	fx.explosion(e.position, 2.2)
	_show_msg("NEMESIS DOWN!", 2.5, "%s is gone for good" % ad.name)
	Game.radio_say("%s is down for good. That one had it coming." % ad.name)
	Game.save_game()
# ---------------------------------------------------------------- slice 16za / 2026-11-30: LINEAR SEGMENT
## T (16za): "The portal takes us to our first linear segment" (Star Fox / Kid Icarus style).
## T (2026-11-30): "The portal is impossible to read correctly to dive in and the linear segments
## should be 40 second linear levels you get teleported to ... a new area and a new instance".
## PORTAL: a big upright HEX GATE (T's first portal idea: mint green + blue, grey frame) stands
## over the purple pool and turns to face you. Fly through it (GATE_R). Closed once cleared.
## SEGMENT: DfSegment, a 40 s level built off the map; you are teleported to its start, ride its
## rail at RAIL_SPEED, the stick moves you inside RAIL_BOX, rocks cost hull (no crash). The end
## pays Marrow and teleports you back out through the gate.
const PORTAL_R := 17.0                       # the pool (decor now; the gate is the way in)
const GATE_R := 34.0                         # m: the hex gate's radius (the way in: < GATE_R * GATE_IN)
const GATE_IN := 0.85
const GATE_UP := 50.0                        # m: gate centre above the pool
const RAIL_SPEED := 95.0 * DfPlane.SPEED_K
const RAIL_BOX := Vector2(60.0, 40.0)        # m: half width, half height of the move box
const RAIL_MOVE := 75.0                      # m/s at full stick
const RAIL_SPAWN := 3.5                      # s between enemy groups
const RAIL_MARROW := 20
const RAIL_MARROW_KILL := 2
const RAIL_ROCK_DMG := 15.0
var rail_on := false
var rail_pts := PackedVector3Array()         # dense polyline (the segment's path)
var rail_len := PackedFloat32Array()         # cumulative length at each point
var rail_s := 0.0
var rail_off := Vector2.ZERO
var rail_kills0 := 0
var _rail_spawn_t := 0.0
var _rail_hit_cd := 0.0
var rail_result := ""
var seg: DfSegment = null                    # the level you are in (null = open sky)
var seg_clear_at := -INF                     # sim_time of the last cleared segment (hex panel shine)
var _seg_next := 0                           # next event in the segment's spawn list
var seg_spawned := 0
var seg_kills := 0
var _seg_exit_dir := Vector3.FORWARD

## ONE HEX GATE PER ZONE (2026-12-01, T: "go portals" + "a city one and a cave one for sure" +
## "and a space one"). Zone 2's gate stands over the Sky Isles pool; zones 0 / 1 / 3 get a gate
## between the zone centre and the arena centre (away from the zone's boss base), GATE_ALT over
## the ground. z = -1 means the gate nearest to you.
const GATE_ALT := 120.0
var _gate_pts := {}                          # zone -> gate centre (built once per world)
func gate_points() -> Dictionary:
	if _gate_pts.is_empty() and world != null:
		for z in ZONES:
			if z == DfWorld.SKY_ZONE:
				if not world.portal_isle.is_empty():
					_gate_pts[z] = world.portal_isle.pos + Vector3.UP * GATE_UP
				continue
			var p := DfWorld.zone_center(z).lerp(DfWorld.center(), 0.3)
			p.y = maxf(world.ground_y(p) + GATE_ALT, 140.0)
			_gate_pts[z] = p
	return _gate_pts
func nearest_gate() -> int:
	var best := -1
	var bd := INF
	var gp := gate_points()
	for z in gp:
		var d: float = (gp[z] as Vector3).distance_to(player.position) if player != null else 0.0
		if d < bd:
			bd = d
			best = z
	return best
func gate_center(z := -1) -> Vector3:
	if z < 0:
		z = nearest_gate()
	return gate_points().get(z, Vector3.INF)
## The way the gate faces: toward you, flat (so it always reads as a hex you can fly through).
func gate_normal(z := -1) -> Vector3:
	var d := player.position - gate_center(z) if player != null else Vector3.BACK
	d.y = 0.0
	return d.normalized() if d.length() > 0.1 else Vector3.BACK
func gate_open(z := -1) -> bool:
	if z < 0:
		z = nearest_gate()
	return gate_points().has(z) and not portals_done.has(z)
var _seg_zone := DfWorld.SKY_ZONE            # the zone whose gate you went through

## Build the segment level for the portal's zone into rail_pts / rail_len.
func build_rail(z := -1) -> void:
	seg = DfSegment.new()
	if z < 0:
		z = nearest_gate() if nearest_gate() >= 0 else DfWorld.SKY_ZONE
	_seg_zone = z
	seg.build(z, DfWorld.center(), RAIL_SPEED, RAIL_BOX, int(rng.randi()))
	rail_pts = seg.pts
	rail_len = seg.lens

func rail_point(s: float) -> Vector3:
	var i := clampi(rail_len.bsearch(s), 1, rail_pts.size() - 1)
	var l0 := rail_len[i - 1]
	var l1 := rail_len[i]
	return rail_pts[i - 1].lerp(rail_pts[i], clampf((s - l0) / maxf(0.01, l1 - l0), 0.0, 1.0))

## The rail's speed now: slower in the cave's drill room (T: "its slower sequence"); the warp
## tunnel: 3 x, a DASH on the warp gauge, slowed by a snag.
func rail_speed() -> float:
	if seg != null and seg.finale and rail_s > seg.lane_len:
		return RAIL_SPEED * DfSegment.ROOM_SPEED_K
	var v := RAIL_SPEED * (float(seg.theme.get("speed_k", 1.0)) if seg != null else 1.0)
	if seg != null and seg.zone == DfSegment.WARP:
		if dash_on:
			v *= DfSegment.DASH_K
		if snag_t > 0.0:
			v *= DfSegment.SNAG_K
	return v

# ---------------------------------------------------------------- THE PRISM CHASE (warp tunnel)
## T: "look at sonic heroes special stages" + "combine with that". See DfSegment's PRISM knobs.
var prism_s := 0.0                           # the prism's distance along the tube
var warp_gauge := 0.0                        # 0..1 (cyan orbs fill it)
var dash_on := false
var snag_t := 0.0
var prism_won := false
# THE CATCH (T 2026-12-02: "when it completes it swirls around you and shrinks and goes faster until
# its not visible and have sparkles, then teleport back" + "no the prism"): the caught prism ORBITS
# your jet, faster and faster, in a shrinking spiral; it sheds sparkles and shrinks to nothing (a
# last sparkle burst), then a white flash and back to the rainbow gate.
const PRISM_OUT_T := 2.6                     # s, the whole catch
const PRISM_OUT_R := 24.0                    # m: the orbit's start radius round the jet (wider passes the camera)
const PRISM_OUT_W := [3.0, 20.0]             # rad/s: the orbit speed, start -> end (it speeds up; > ~20 at 30 fps strobes backwards)
var prism_out_t := -1.0                      # < 0: no catch running
var prism_out_spin := 0.0
var prism_out_from := Vector3.ZERO           # the prism's start, in the jet's rail frame (x right, y up, z ahead)
var prism_sparks: Array = []                 # {p, v (rail frame), age, life, col, size}
var _spark_burst := false
var prism_pop_t := -1.0                      # the vanish POP (an expanding white ring), s since it
var prism_pop_p := Vector3.ZERO              # where (rail frame)
var _orb_i := 0
var _snag_i := 0
func _warp_tick(dt: float) -> void:
	if seg == null:
		return
	if prism_out_t >= 0.0:                                     # the catch is playing
		_prism_out_tick(dt)
		return
	prism_s = minf(prism_s + RAIL_SPEED * DfSegment.PRISM_K * dt, seg.total())
	snag_t = maxf(0.0, snag_t - dt)
	var want_dash: bool = player.boost_in or (controls != null and controls.boost)
	dash_on = want_dash and warp_gauge > 0.0 and snag_t <= 0.0
	if dash_on:
		warp_gauge = maxf(0.0, warp_gauge - DfSegment.GAUGE_DRAIN * dt)
		_shake = maxf(_shake, 0.15)
	while _orb_i < seg.orbs.size() and float(seg.orbs[_orb_i].s) < rail_s - 12.0:
		_orb_i += 1
	var oi := _orb_i
	while oi < seg.orbs.size() and float(seg.orbs[oi].s) < rail_s + 12.0:
		var o: Dictionary = seg.orbs[oi]
		if not o.got and absf(float(o.s) - rail_s) < 10.0 and Vector2(o.x, o.y).distance_to(rail_off) < DfSegment.ORB_R:
			o.got = true
			if o.gold:
				score += 100.0
				Sfx.play("hoop", -6.0, 0.05)
			else:
				warp_gauge = minf(1.0, warp_gauge + DfSegment.ORB_GAUGE)
				score += 20.0
				Sfx.play("tap", -8.0, 0.1)
		oi += 1
	while _snag_i < seg.snags.size() and float(seg.snags[_snag_i].s) < rail_s - 12.0:
		_snag_i += 1
	var si := _snag_i
	while si < seg.snags.size() and float(seg.snags[si].s) < rail_s + 12.0:
		var sn: Dictionary = seg.snags[si]
		if not sn.hit and absf(float(sn.s) - rail_s) < 10.0 and Vector2(sn.x, sn.y).distance_to(rail_off) < 14.0:
			sn.hit = true
			snag_t = DfSegment.SNAG_T
			_hit_player(6.0, false)
			Sfx.play("crunch", -4.0, 0.1)
			_shake = maxf(_shake, 0.5)
		si += 1
	if prism_s >= seg.total() - 1.0:                         # it reached the end first: it ESCAPED
		prism_won = false
		_exit_rail()
	elif rail_s < seg.total() and prism_s - rail_s < DfSegment.CATCH:   # CAUGHT: the prism swirls round you first
		_begin_prism_out()

## The jet's rail frame: v (x right, y up, z ahead) -> a world point round the jet.
func rail_local_to_world(v: Vector3) -> Vector3:
	var fr: Array = seg.frame_at(minf(rail_s, seg.total())) if seg != null else [player.position, player.forward(), player.right()]
	var t: Vector3 = fr[1]
	var r: Vector3 = fr[2]
	return player.position + r * v.x + r.cross(t).normalized() * v.y + t * v.z

func _begin_prism_out() -> void:
	prism_won = true
	prism_out_t = 0.0
	prism_out_spin = 0.0
	_spark_burst = false
	prism_pop_t = -1.0
	prism_sparks.clear()
	var fr: Array = seg.frame_at(minf(prism_s, seg.total()))
	var d: Vector3 = (fr[0] as Vector3) - player.position
	var t: Vector3 = fr[1]
	var r: Vector3 = fr[2]
	prism_out_from = Vector3(d.dot(r), d.dot(r.cross(t).normalized()), d.dot(t))
	for e in enemies:                                          # the catch blows the tube clear
		if e.alive:
			fx.puff(e.position, Color(1.0, 0.9, 1.0, 0.9), 3.0, 8.0, 0.6, Vector3.ZERO, 30.0, 10.0)
	enemies.clear()
	projectiles.clear()
	dash_on = false
	Sfx.play("power_up", -2.0, 0.0)
	_shake = maxf(_shake, 0.4)

## 0..1 through the catch.
func prism_out_k() -> float:
	return clampf(prism_out_t / PRISM_OUT_T, 0.0, 1.0) if prism_out_t >= 0.0 else 0.0

## The caught prism, in the jet's rail frame: from where it was, into a shrinking, speeding orbit.
func prism_out_local() -> Vector3:
	var k := prism_out_k()
	var r := PRISM_OUT_R * (1.0 - smoothstep(0.15, 0.85, k))
	var a := prism_out_spin
	# T: "No man it should go flat around you clock wise": a FLAT ring round the jet (the up axis),
	# CLOCKWISE seen from above: in front -> right -> behind you -> left. Centred 8 m ahead (the back
	# of the ring stays ~11 m off the camera), 5 m up (it passes over the jet's tail, not through it).
	var orbit := Vector3(sin(a) * r, 5.0, 8.0 + cos(a) * r)
	return prism_out_from.lerp(orbit, smoothstep(0.0, 0.22, k))

## Its size (1 -> 0): it shrinks to nothing.
func prism_out_scale() -> float:
	return 1.0 - smoothstep(0.35, 0.85, prism_out_k())

func _prism_out_tick(dt: float) -> void:
	prism_out_t += dt
	var k := prism_out_k()
	prism_out_spin += lerpf(PRISM_OUT_W[0], PRISM_OUT_W[1], k * k) * dt
	var pl := prism_out_local()
	if prism_out_scale() > 0.02:                               # sparkles shed off it (more as it speeds up)
		for n in 1 + int(k * 4.0):
			prism_sparks.append({"p": pl + Vector3(rng.randf_range(-3, 3), rng.randf_range(-3, 3), rng.randf_range(-3, 3)),
				"v": Vector3(rng.randf_range(-8, 8), rng.randf_range(-4, 10), rng.randf_range(-40.0, -15.0)),
				"age": 0.0, "life": rng.randf_range(0.4, 0.9), "col": rng.randi() % 7, "size": rng.randf_range(2.2, 3.6)})
	elif not _spark_burst:                                     # gone: one last burst where it vanished
		_spark_burst = true
		prism_pop_t = 0.0
		prism_pop_p = pl
		Sfx.play("hoop", -2.0, 0.0)
		for n in 72:
			var dv := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(30.0, 90.0)
			prism_sparks.append({"p": pl, "v": dv, "age": 0.0, "life": rng.randf_range(0.5, 1.1), "col": rng.randi() % 7, "size": rng.randf_range(3.0, 5.0)})
	if prism_pop_t >= 0.0:
		prism_pop_t += dt
	for sp in prism_sparks:
		sp.age = float(sp.age) + dt
		sp.p = (sp.p as Vector3) + (sp.v as Vector3) * dt
		sp.v = (sp.v as Vector3) * (1.0 - 1.5 * dt)
	prism_sparks = prism_sparks.filter(func(q): return float(q.age) < float(q.life))
	if int(prism_out_t * 8.0) != int((prism_out_t - dt) * 8.0) and prism_out_scale() > 0.02:
		Sfx.play("tap", -10.0, 0.25)                            # sparkle ticks (8 a second)
	_white_flash = maxf(_white_flash, smoothstep(0.86, 1.0, k))
	if k >= 1.0:
		prism_out_t = -1.0
		prism_sparks.clear()
		_exit_rail()

func rail_total() -> float:
	return rail_len[rail_len.size() - 1] if not rail_len.is_empty() else 0.0

func _enter_rail(z := -1) -> void:
	_cam_prev_player = Vector3.INF
	_warp_bank = 0.0
	var hv := Vector3(player.vel.x, 0.0, player.vel.z)
	_seg_exit_dir = hv.normalized() if hv.length() > 1.0 else player.forward()
	build_rail(z)
	if rail_pts.size() < 4:
		return
	rail_on = true
	lock.reset()                     # a sweep must not carry locks across instances (docs/lock-on.md)
	player.position = rail_pts[0]
	var st0 := (rail_pts[1] - rail_pts[0]).normalized()
	player.yaw = atan2(-st0.x, -st0.z)
	player.pitch = 0.0
	player.vel = st0 * RAIL_SPEED
	_update_camera(0.0)                  # teleported: snap the camera
	rail_s = 0.0
	rail_off = Vector2.ZERO
	rail_kills0 = kills
	prism_s = DfSegment.PRISM_START
	prism_out_t = -1.0
	prism_sparks.clear()
	warp_gauge = 0.0
	dash_on = false
	snag_t = 0.0
	prism_won = false
	_orb_i = 0
	_snag_i = 0
	_shell_broken = 0
	_pack_next = 0
	_finale_said = false
	_rail_spawn_t = 1.5
	_seg_next = 0
	seg_spawned = 0
	seg_kills = 0
	rail_result = ""
	_world_enemies = enemies                       # the open world waits (bosses keep their state)
	enemies = []
	projectiles.clear()
	_white_flash = maxf(_white_flash, 0.8)
	Sfx.play("power_up", -4.0, 0.0)
	_show_msg(seg.theme.name, 2.5, "30 seconds at warp speed: fly the gaps" if seg.zone == DfSegment.WARP else "40 seconds: dodge the rocks, shoot what comes")
	Game.radio_say("Through the gate. %s. Stay in the lane, pilot." % seg.theme.name)

func _rail_move(dt: float) -> void:
	rail_s = minf(rail_s + rail_speed() * dt, rail_total()) if prism_out_t >= 0.0 else rail_s + rail_speed() * dt
	var s2 := minf(rail_s, rail_total())
	var p := rail_point(s2)
	var t := (rail_point(minf(s2 + 6.0, rail_total())) - p)
	t = t.normalized() if t.length() > 0.01 else player.forward()
	var right := t.cross(Vector3.UP).normalized()
	var up := right.cross(t).normalized()
	rail_off += Vector2(player.turn, player.pitch_in) * RAIL_MOVE * (float(seg.theme.get("move_k", 1.0)) if seg != null else 1.0) * dt
	rail_off = rail_off.clamp(-RAIL_BOX, RAIL_BOX)
	var np := p + right * rail_off.x + up * rail_off.y
	player.vel = (np - player.position) / maxf(dt, 0.001)
	player.position = np
	player.speed = RAIL_SPEED
	# barrel roll still works on the rail (SPIN)
	player.roll_cd = maxf(0.0, player.roll_cd - dt)
	if player.roll_in != 0 and player.roll_cd <= 0.0 and player.roll_t <= 0.0:
		player.roll_dir = signf(player.roll_in)
		player.roll_t = DfPlane.ROLL_TIME
		player.roll_cd = DfPlane.ROLL_COOLDOWN
	player.roll_in = 0
	var roll_a := 0.0
	if player.roll_t > 0.0:
		player.roll_t -= dt
		roll_a = player.roll_dir * TAU * (1.0 - maxf(0.0, player.roll_t) / DfPlane.ROLL_TIME)
	var look := (t + right * player.turn * 0.25 + up * player.pitch_in * 0.2).normalized()
	if seg != null and seg.finale and rail_s > seg.lane_len:      # T's drill room: face in, toward the sun
		var k_in := clampf((rail_s - seg.lane_len) / 250.0, 0.0, 1.0)
		look = (look + right * 1.0 * k_in).normalized()      # the sun on the right, the packs ahead
	var bank_a := -_warp_bank if (seg != null and seg.zone == DfSegment.WARP) else 0.0   # the jet banks with the track
	player.basis = Basis.looking_at(look, Vector3.UP) * Basis(Vector3(0, 0, -1), -player.turn * 0.6 + roll_a + bank_a)
	_rail_hit_cd = maxf(0.0, _rail_hit_cd - dt)
	var rock := seg.hit(np, 3.0) if seg != null else world.sky_hit(np, 3.0)
	if rock and _rail_hit_cd <= 0.0 and prism_out_t < 0.0:
		_rail_hit_cd = 0.6
		_hit_player(RAIL_ROCK_DMG, false, np - up * 10.0)
		rail_off *= 0.4
		_shake = maxf(_shake, 0.6)

var _shell_broken := 0                       # finale: chunks broken so far
var _pack_next := 0                          # finale: the next pack in DfSegment.ROOM_PACKS
var _finale_said := false
func _rail_tick(dt: float) -> void:
	if seg != null:                                   # the segment's own spawn list (Star Fox style)
		var t_in := rail_s / RAIL_SPEED
		for sev in seg.tick(t_in, rail_s, dt):         # moving props: the cave's stalactites
			match String(sev[0]):
				"tell":
					Sfx.play("impact_rumble", -8.0, 0.1)
					for k in 5:
						fx.puff(sev[1] + Vector3(rng.randf_range(-6, 6), 30.0, rng.randf_range(-6, 6)), Color(0.45, 0.32, 0.25, 0.8), 2.0, 5.0, 1.0, Vector3.DOWN * 25.0, 20.0, 18.0)
				"fall":
					Sfx.play("crunch", -6.0, 0.1)
		if seg.finale:
			_finale_tick(dt)
		if seg.zone == DfSegment.WARP:
			_warp_tick(dt)
			if not rail_on or prism_out_t >= 0.0:              # the catch: no more spawns
				return
		var sc: Array = seg.script()
		while _seg_next < sc.size() and t_in >= float(sc[_seg_next][0]):
			_seg_spawn(sc[_seg_next])
			_seg_next += 1
		for e in enemies.duplicate():                  # passed and gone: out of the level
			if e.alive and (e.position - player.position).dot(player.vel.normalized()) < -450.0:
				enemies.erase(e)
		if rail_s >= rail_total():
			if seg.finale:
				_finale_burst()
			_exit_rail()
		return
	_rail_spawn_t -= dt
	if _rail_spawn_t <= 0.0 and rail_s < rail_total() - 700.0:
		_rail_spawn_t = RAIL_SPAWN
		var ahead := rail_point(rail_s + 650.0)
		if rng.randf() < 0.55:
			for k in 5:
				var e := DfPlane.new()
				var to := player.position - ahead
				e.setup("drone", ahead + Vector3(rng.randf_range(-30, 30), rng.randf_range(-15, 15), rng.randf_range(-30, 30)), atan2(-to.x, -to.z))
				enemies.append(e)
		else:
			for k in 2:
				var e2 := DfPlane.new()
				var to2 := player.position - ahead
				e2.setup("fighter", ahead + Vector3((k * 2 - 1) * 40.0, 10.0, 0.0), atan2(-to2.x, -to2.z))
				enemies.append(e2)
	if rail_s >= rail_total():
		_exit_rail()

## T's DRILL ROOM (the cave's finale): chunks of the shell break as you circle; sparks fly where
## the drill bites.
func _finale_tick(dt: float) -> void:
	if rail_s <= seg.lane_len:
		return
	if not _finale_said:
		_finale_said = true
		enemies.clear()
		_pack_next = 0
		Game.radio_say("What IS that? They're drilling into a SUN. Circle it, pilot.")
		Sfx.play("impact_rumble", -2.0, 0.0)
	var in_room := (rail_s - seg.lane_len) / (RAIL_SPEED * DfSegment.ROOM_SPEED_K)
	while _pack_next < DfSegment.ROOM_PACKS.size() and in_room >= float(DfSegment.ROOM_PACKS[_pack_next][0]):
		var pk: Array = DfSegment.ROOM_PACKS[_pack_next]
		_seg_spawn([0.0, "pack", pk[1], pk[2], pk[3]])     # T: "enemies hover and attack you in packs"
		_pack_next += 1
	var want := int((1.0 - seg.shell_left(rail_s)) * DfSegment.SHELL_N)
	while _shell_broken < want:
		_shell_broken += 1
		Sfx.play("crunch", -8.0, 0.15)
		_shake = maxf(_shake, 0.25)
	if rng.randf() < dt * 30.0:                       # drill sparks
		var tipp: Vector3 = seg.room_c + Vector3.UP * DfSegment.SUN_R * 0.97
		fx.puff(tipp, Color("ffd23f") if rng.randf() < 0.5 else Color("fff1c2"), 1.4, 0.4, 0.7,
			Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.2), rng.randf_range(-1, 1)) * 70.0, 60.0, 6.0)
	if seg.shell_left(rail_s) <= 0.0 and int(sim_time * 4.0) % 2 == 0:
		_shake = maxf(_shake, 0.4)                       # bare: it shakes the room

## The end: the rock explodes in a white flash; you are sent back unharmed.
func _finale_burst() -> void:
	_white_flash = maxf(_white_flash, 1.4)
	_shake = maxf(_shake, 1.4)
	for k in 6:
		fx.explosion(seg.room_c + DfSegment.shell_dir(k * 4) * DfSegment.SUN_R, 3.0)
	Sfx.play("explosion_big", 0.0, 0.0)
	Sfx.play("thunder", -2.0, 0.0)
	Game.radio_say("The rock's gone - it's LOOSE! Whatever that was, it's out now.")

func _seg_spawn(ev: Array) -> void:
	var form := String(ev[1])
	var s0 := clampf(rail_s + (-260.0 if form == "tail" else (DfSegment.PACK_AHEAD if form == "pack" else seg.ahead())), 0.0, seg.total())
	var fr0: Array = seg.frame_at(s0)
	for f in seg.formation(ev, rail_s, RAIL_BOX, rng):
		var e := DfPlane.new()
		e.setup(String(f[0]), f[1], float(f[2]))
		if f[3]:
			e.set_meta2("hold", true)                  # a fence: holds its place
		e.set_meta2("seg", true)
		var skins: Dictionary = seg.theme.get("skin", {})
		if skins.has(e.kind):
			e.skin = String(skins[e.kind])                # DEEP SPACE: alien rammers (flares do not fool them)
		# STAR FOX PATH: the start point in LANE coords (rs along the rail, lx right, ly up)
		var d: Vector3 = f[1] - fr0[0]
		var lx := d.dot(fr0[2])
		var ly := d.y
		e.set_meta2("rs", s0 + d.dot(fr0[1]))
		e.set_meta2("lx", lx)
		e.set_meta2("ly", ly)
		e.set_meta2("mt", 0.0)
		e.set_meta2("age", 0.0)
		e.set_meta2("ph", rng.randf() * TAU)
		var mode := "come"
		if f[3]:
			mode = "hold"
		elif form == "tail":
			mode = "tail"
		elif form == "pincer":
			mode = "pincer"
			e.set_meta2("tx", signf(lx) * rng.randf_range(0.25, 0.8) * RAIL_BOX.x)
			e.set_meta2("ty", clampf(ly, -RAIL_BOX.y, RAIL_BOX.y) * 0.6)
		elif form == "pack":                           # the drill room: hover ahead, attack, then go
			mode = "station"
			e.set_meta2("st_off", d.dot(fr0[1]))
			e.set_meta2("st_t", DfSegment.PACK_HOLD)
			e.set_meta2("pack", true)
		elif e.kind == "fighter":
			mode = "station"
			e.set_meta2("st_off", d.dot(fr0[1]))       # keeps the V's shape while it holds station
		e.set_meta2("mode", mode)
		e.fire_cd = 0.6
		enemies.append(e)
		seg_spawned += 1
	if String(ev[4]) != "":
		Game.radio_say(String(ev[4]))

## STAR FOX FLIGHT PATHS (T, 2026-11-30: "I struggled to get to the end due to things circling
## behind and hovering they should reset like starfox"). Segment enemies do NOT use the dogfight
## AI (it turned them round to chase you, so they circled you to the exit). Each one flies a short
## path in LANE coords (rs = m along the rail, lx / ly = right / up of the lane centre), then
## LEAVES: it passes you, or it peels off out of the lane. Gone = gone (no KO credit, no PERFECT).
## Nothing ever turns round to chase you.
##   come     straight down the lane at you (drones weave; a kamikaze steers at your spot in the
##            lane, but once it is past you it is gone)
##   station  fighters: fly in to SEG_STATION m ahead, hold there at your speed and shoot for
##            SEG_STATION_T s, then leave
##   pincer   slide in from outside the lane, then come
##   tail     from behind: overtake you to SEG_TAIL_TURN m ahead, then turn and come
##   hold     the mine fence: fixed in the lane (you fly past it)
##   leave    peel off: out and up, gone after SEG_LEAVE_T
const SEG_CLOSE := 45.0              # m/s an enemy flies AT you (you close at this + RAIL_SPEED)
const SEG_STATION := 230.0
const SEG_STATION_T := 2.6
const SEG_TAIL_FAST := 120.0         # m/s faster than you while it overtakes (~4 s on your six)
const SEG_TAIL_TURN := 260.0
const SEG_LEAVE_T := 1.4
const SEG_PASSED := 40.0             # m behind you: gone
const SEG_LIFE := 12.0               # s: anything still here this long leaves
const SEG_FIRE := 0.85               # s between a fighter's shots (the AI gun is 0.24: a held aim is lethal)
const SEG_HOME := 28.0               # m/s a kamikaze slides toward your spot in the lane

## One scripted step. True = it left the level (remove it, no credit).
func _seg_enemy_step(e: DfPlane, dt: float) -> bool:
	var rs: float = e.get_meta2("rs", rail_s)
	var lx: float = e.get_meta2("lx", 0.0)
	var ly: float = e.get_meta2("ly", 0.0)
	var mode: String = e.get_meta2("mode", "come")
	var mt: float = float(e.get_meta2("mt", 0.0)) + dt
	var age: float = float(e.get_meta2("age", 0.0)) + dt
	var ph: float = e.get_meta2("ph", 0.0)
	if age > SEG_LIFE and mode != "hold" and mode != "leave":
		mode = "leave"
		mt = 0.0
	match mode:
		"hold":
			pass
		"come":
			rs -= SEG_CLOSE * dt
			if (e.kind == "kamikaze" or e.get_meta2("pack", false)) and not flared(e):
				lx = move_toward(lx, rail_off.x, SEG_HOME * dt)
				ly = move_toward(ly, rail_off.y, SEG_HOME * dt)
			elif e.kind == "drone":
				lx += sin(age * 2.2 + ph) * 9.0 * dt
		"station":
			var want := rail_s + SEG_STATION + float(e.get_meta2("st_off", 0.0))
			if e.get_meta2("held", false):
				rs = want                                  # flies with you, facing you
				lx += sin(age * 1.6 + ph) * 14.0 * dt
				ly += cos(age * 1.3 + ph) * 8.0 * dt
				if mt > float(e.get_meta2("st_t", SEG_STATION_T)):
					mode = "come" if (e.get_meta2("pack", false) and e.kind != "fighter") else "leave"   # pack drones dive at you
					mt = 0.0
			else:
				rs -= SEG_CLOSE * dt
				if rs <= want:
					rs = want
					e.set_meta2("held", true)
					mt = 0.0
		"pincer":
			rs -= SEG_CLOSE * dt
			lx = move_toward(lx, float(e.get_meta2("tx", 0.0)), 95.0 * dt)
			ly = move_toward(ly, float(e.get_meta2("ty", 0.0)), 40.0 * dt)
			if absf(lx - float(e.get_meta2("tx", 0.0))) < 1.0:
				mode = "come"
				mt = 0.0
		"tail":
			rs += (rail_speed() + SEG_TAIL_FAST) * dt
			if rs > rail_s + SEG_TAIL_TURN:
				mode = "come"
				mt = 0.0
		"leave":
			rs += rail_speed() * dt                          # keeps pace while it peels away
			lx += (1.0 if lx >= 0.0 else -1.0) * 110.0 * dt
			ly += 60.0 * dt
			if mt > SEG_LEAVE_T:
				return true
	if mode != "tail" and mode != "hold" and rs < rail_s - SEG_PASSED:
		return true                                        # past you: out of the level
	if mode == "hold" and rs < rail_s - SEG_PASSED:
		return true
	e.set_meta2("rs", rs)
	e.set_meta2("lx", lx)
	e.set_meta2("ly", ly)
	e.set_meta2("mode", mode)
	e.set_meta2("mt", mt)
	e.set_meta2("age", age)
	var fr: Array = seg.frame_at(clampf(rs, 0.0, seg.total()))
	var np: Vector3 = fr[0] + fr[2] * lx + Vector3.UP * ly
	e.vel = (np - e.position) / maxf(dt, 0.001)
	e.position = np
	e.speed = e.vel.length()
	var look := e.vel
	if e.kind == "fighter" and (mode == "station" or mode == "come" or mode == "pincer"):
		look = _enemy_target(e).position - np              # guns on you (or on your flares)
	if look.length() > 0.5:
		var ln := look.normalized()
		e.basis = Basis.looking_at(ln, Vector3.UP if absf(ln.y) < 0.98 else Vector3.FORWARD)
	e.fire_cd = maxf(0.0, e.fire_cd - dt)
	if mode == "leave" or mode == "tail" or (mode == "station" and not e.get_meta2("held", false) and rs - rail_s > SEG_STATION + 200.0):
		e.fire_cd = maxf(e.fire_cd, 0.2)                    # no shots while leaving / overtaking
	e.last_hit_by_player += dt
	return false

func _exit_rail() -> void:
	rail_on = false
	lock.reset()                     # a sweep must not carry locks across instances (docs/lock-on.md)
	var down := maxi(0, kills - rail_kills0)
	var got := RAIL_MARROW + RAIL_MARROW_KILL * down
	var perfect := seg != null and seg_spawned > 0 and down >= seg_spawned
	if perfect:
		got += DfSegment.PERFECT_MARROW
	Game.add_marrow(got)
	rail_result = ("%d/%d DOWN · " % [down, seg_spawned] if seg != null else "") + ("PERFECT! " if perfect else "") + "+%d MARROW" % got
	seg_clear_at = sim_time
	var was_warp := _seg_zone == DfSegment.WARP
	enemies = []                                   # the segment's own are gone...
	for we in _world_enemies:                      # ...the open world's come back, bosses included
		if we.alive:
			enemies.append(we)
	_world_enemies = []
	projectiles.clear()
	seg = null
	if was_warp:                                   # the warp tunnel: back out of the RAINBOW GATE
		player.position = rainbow_center() + _seg_exit_dir * (RAINBOW_R + 160.0) + Vector3.UP * 10.0
		player.yaw = atan2(-_seg_exit_dir.x, -_seg_exit_dir.z)
		player.pitch = 0.0
	elif gate_center(_seg_zone) != Vector3.INF:     # teleported back: out through the gate, the way you went in
		player.position = gate_center(_seg_zone) + _seg_exit_dir * (GATE_R + 120.0) + Vector3.UP * 10.0
		player.yaw = atan2(-_seg_exit_dir.x, -_seg_exit_dir.z)
		player.pitch = 0.0
	player.vel = player.forward() * player.speed
	_white_flash = maxf(_white_flash, 0.8)
	_update_camera(0.0)
	if was_warp and prism_won:                     # 1.0 item 5 done: the hard section
		hard_done = true
		_show_msg("PRISM CAUGHT!", 3.0, rail_result)
		Game.radio_say("You caught the prism! The way to the end is open.")
		Sfx.play("win", -2.0, 0.0)
		if VICTORY_AT_HARD and demo == "" and not attract:
			_win()
		return
	if was_warp:                                   # it got away: the rainbow stays open, try again
		rainbow_entered = false
		_show_msg("THE PRISM GOT AWAY", 3.0, "the rainbow gate is still open: try again")
		Game.radio_say("It got away! Grab more cyan orbs and DASH. The rainbow's still open.")
		Sfx.play("lose", -4.0, 0.0)
		return
	_show_msg("SEGMENT CLEAR!", 2.5, rail_result)
	Game.radio_say("Segment clear. %s. Back to open sky." % rail_result)
	_maybe_join_ally()                     # T: a beaten ace joins after a cleared segment
	_clear_portal(_seg_zone)
	Sfx.play("win", -4.0, 0.0)
	if demo == "":                         # T: green cards are the portal reward (PERFECT: 1 of 3)
		offer_cards(3 if perfect else 2)
# ---------------------------------------------------------------- T's mute pilot (portrait)
var _pilot_hit_t := 0.0
var _pilot_hit_side := 1.0
var _pilot_kill_t := 0.0
var _pilot_ear_t := 0.0
var _pilot_shock_t := 0.0

## What T's pilot portrait shows now (DfPilotPortrait). Priority: KO > radio (glove to ear) >
## shield broke (shock) > hit (looks toward the hit) > kill (grin) > idle. hurt 0..3 = hull.
func pilot_state() -> Dictionary:
	var f := player.hp / maxf(1.0, player.max_hp) if player != null else 1.0
	var hurt := 0 if f > 0.75 else (1 if f > 0.5 else (2 if f > 0.25 else 3))
	var s := "idle"
	if state == "crash" or state == "over":
		s = "ko"
	elif _pilot_ear_t > 0.0:
		s = "ear"
	elif _pilot_shock_t > 0.0:
		s = "shock"
	elif _pilot_hit_t > 0.0:
		s = "look_l" if _pilot_hit_side < 0.0 else "look_r"
	elif _pilot_kill_t > 0.0:
		s = "grin"
	return {"state": s, "hurt": hurt}

func _pilot_tick(dt: float) -> void:
	_pilot_hit_t = maxf(0.0, _pilot_hit_t - dt)
	_pilot_kill_t = maxf(0.0, _pilot_kill_t - dt)
	_pilot_ear_t = maxf(0.0, _pilot_ear_t - dt)
	_pilot_shock_t = maxf(0.0, _pilot_shock_t - dt)

func _pilot_on_radio(_text: String) -> void:
	_pilot_ear_t = 2.4
# ---------------------------------------------------------------- slice 16w: the hive QUEEN
## T: "Instead of volcano the queen hatches and shoots 3 rotating red pink lasers that sweep
## horizontally out of 3 mouths in a triangle spinning shape". She hatches from the mound
## (QUEEN_TRIGGER_KILLS hive units destroyed, or you fly within QUEEN_TRIGGER_DIST), rises
## to QUEEN_ALT, spins (QUEEN_SPIN) and bobs (QUEEN_BOB). Cycle: charge (thin aim lines) ->
## fire (3 flat beams straight out of the mouths; the spin sweeps them) -> rest. Dodge by
## height (she bobs, so the beam plane moves) or by staying out of a beam's arc.
const QUEEN_TRIGGER_KILLS := 6
const QUEEN_TRIGGER_DIST := 350.0
const QUEEN_RISE := 3.0
const QUEEN_ALT := 150.0
const QUEEN_BOB := 45.0
const QUEEN_SPIN := 0.32           # rad/s: a beam sweeps a full circle in ~20 s
const QUEEN_MOUTH := 26.0          # m from her centre to each mouth
## T: "big laser beams. 3 that don't lock on but have massive width height and range. When it
## is charging she spins the opposite direction and flings spinning pellets at you" / "she
## spins when she spots them": dormant until you are within QUEEN_SPOT, again past QUEEN_LOSE.
const QUEEN_SPOT := 1600.0
const QUEEN_LOSE := 2200.0
const QUEEN_CHARGE := 2.4
const QUEEN_FIRE := 3.4
const QUEEN_REST := 1.8
const QUEEN_SPIN_REV := 0.9        # rad/s, the other way, while charging
const QUEEN_BEAM_LEN := 2200.0
const QUEEN_BEAM_W := 35.0         # m half width (a 70 m wide slab)
const QUEEN_BEAM_H := 28.0         # m half height (56 m tall)
const QUEEN_BEAM_DMG := 18.0       # per tick
const QUEEN_BEAM_TICK := 0.3
const PELLET_GAP := 0.12           # s between pellets while charging
const PELLET_SPEED := 230.0 * DfPlane.SPEED_K
const PELLET_DMG := 5.0
const PELLET_SPREAD := 0.09        # rad
const QUEEN_SCORE := 2500.0
var queen: DfPlane = null
var queen_done := false
var hive_kills := 0
var queen_st := {}                 # t, phase, phase_t, ang, hit_cd

func _queen_hatch() -> void:
	queen = DfPlane.new()
	queen.setup("queen", world.mound.pos + Vector3.UP * float(world.mound.height), 0.0)
	enemies.append(queen)
	queen_st = {"t": 0.0, "phase": "rise", "phase_t": 0.0, "ang": 0.0, "hit_cd": 0.0, "pellet_cd": 0.0, "mouth": 0}
	fx.explosion(queen.position, 2.6)
	_shake = maxf(_shake, 1.0)
	Sfx.play("explosion_big", -4.0, 0.0)
	_show_msg("THE QUEEN HATCHES!", 2.5, "Dodge the sweeping beams")
	Game.radio_say("THE QUEEN IS HATCHING. Three beams, they sweep flat: change height!")

## The 3 mouths (world positions) and their outward beam directions (flat).
func queen_mouths() -> Array:
	var out: Array = []
	if queen == null:
		return out
	for k in 3:
		var a: float = float(queen_st.ang) + TAU * k / 3.0
		var d := Vector3(cos(a), 0.0, sin(a))
		out.append([queen.position + d * QUEEN_MOUTH + Vector3.UP * 6.0, d])
	return out

func queen_firing() -> bool:
	return queen != null and queen.alive and queen_st.get("phase", "") == "fire"

func queen_charging() -> bool:
	return queen != null and queen.alive and queen_st.get("phase", "") == "charge"

func _queen_step(e: DfPlane, dt: float) -> void:
	var st := queen_st
	st.t = float(st.t) + dt
	st.phase_t = float(st.phase_t) + dt
	st.hit_cd = maxf(0.0, float(st.hit_cd) - dt)
	var base: Vector3 = world.mound.pos + Vector3.UP * float(world.mound.height)
	if st.phase == "rise":
		var u := clampf(float(st.phase_t) / QUEEN_RISE, 0.0, 1.0)
		e.position = base.lerp(Vector3(base.x, QUEEN_ALT, base.z), u * u * (3.0 - 2.0 * u))
		if u >= 1.0:
			st.phase = "dormant"                             # waits until she spots you
			st.phase_t = 0.0
		return
	e.position = Vector3(base.x, QUEEN_ALT + sin(float(st.t) * 0.45) * QUEEN_BOB, base.z)
	var pd := Vector2(player.position.x - base.x, player.position.z - base.z).length()
	if st.phase == "dormant":
		e.yaw = -float(st.ang)
		if pd < QUEEN_SPOT and player.alive:
			st.phase = "rest"; st.phase_t = 0.0
			Game.radio_say("She has spotted you. Here come the beams!")
			Sfx.play("warning", -4.0, 0.0)
		return
	if pd > QUEEN_LOSE:
		st.phase = "dormant"; st.phase_t = 0.0
		return
	if st.phase == "charge":
		st.ang = float(st.ang) - QUEEN_SPIN_REV * dt          # winds up the other way ...
		st.pellet_cd = float(st.pellet_cd) - dt
		if float(st.pellet_cd) <= 0.0 and state == "wave":
			st.pellet_cd = PELLET_GAP
			st.mouth = (int(st.mouth) + 1) % 3
			var mo: Array = queen_mouths()[int(st.mouth)]
			var from: Vector3 = mo[0]
			var lead: Vector3 = player.position + player.vel * (from.distance_to(player.position) / PELLET_SPEED)
			var dir := (lead - from).normalized().rotated(Vector3.UP, rng.randf_range(-PELLET_SPREAD, PELLET_SPREAD))
			dir = dir.rotated(dir.cross(Vector3.UP).normalized(), rng.randf_range(-PELLET_SPREAD, PELLET_SPREAD) * 0.6)
			projectiles.append({"p": from, "v": dir * PELLET_SPEED, "life": 4.0, "kind": "pellet", "dmg": PELLET_DMG, "spin": rng.randf() * TAU})
	else:
		st.ang = float(st.ang) + QUEEN_SPIN * dt              # ... then the beams sweep forward
	e.yaw = -float(st.ang)
	match String(st.phase):
		"rest":
			if float(st.phase_t) >= QUEEN_REST:
				st.phase = "charge"; st.phase_t = 0.0
				Sfx.play("warning", -6.0, 0.0)
		"charge":
			if float(st.phase_t) >= QUEEN_CHARGE:
				st.phase = "fire"; st.phase_t = 0.0
				_shake = maxf(_shake, 0.35)
		"fire":
			if float(st.phase_t) >= QUEEN_FIRE:
				st.phase = "rest"; st.phase_t = 0.0
			elif float(st.hit_cd) <= 0.0 and state == "wave" and _queen_beam_hits(player.position, player.radius):
				st.hit_cd = QUEEN_BEAM_TICK
				_red_flash = maxf(_red_flash, 0.6)
				_hit_player(QUEEN_BEAM_DMG, false)

## Is point p (radius r) inside one of the 3 beams? A beam is a flat slab: QUEEN_BEAM_W to
## each side, QUEEN_BEAM_H up and down, QUEEN_BEAM_LEN out from the mouth.
func _queen_beam_hits(p: Vector3, r: float) -> bool:
	for m in queen_mouths():
		var a: Vector3 = m[0]
		var d: Vector3 = m[1]
		var rel := p - a
		var t := rel.dot(d)
		if t < 0.0 or t > QUEEN_BEAM_LEN:
			continue
		var side := Vector3(-d.z, 0.0, d.x)
		if absf(rel.dot(side)) < QUEEN_BEAM_W + r and absf(rel.y) < QUEEN_BEAM_H + r:
			return true
	return false

func _queen_down(e: DfPlane) -> void:
	queen_done = true
	_take_base(1)
	score += QUEEN_SCORE
	kills += 1
	fx.explosion(e.position, 3.2)
	fx.explosion(e.position + Vector3(20, 10, 0), 2.0)
	_shake = maxf(_shake, 1.2)
	Sfx.play("explosion_big", -3.0, 0.0)
	_takedown("QUEEN DOWN!", 600.0, true)
	Game.radio_say("QUEEN DOWN. The hive is quiet. +%d" % int(QUEEN_SCORE))
	queen = null
var _radio_course := Vector3.INF
func sim_step(dt: float) -> void:
	sim_time += dt
	if not rail_on and player != null:
		last_open_pos = player.position
	if flare_t > 0.0:
		flare_t = maxf(0.0, flare_t - dt)
		flare_pos += Vector3.DOWN * 12.0 * dt          # the flares fall
	_pilot_tick(dt)
	if tut_on:
		_tut_tick(dt)
	if (demo == "" or demo == "sky" or demo == "rail") and state == "wave" and not rail_on:
		var gz := nearest_gate()
		if gz >= 0 and gate_open(gz) and player.position.distance_to(gate_center(gz)) < GATE_R * GATE_IN:
			_enter_rail(gz)
	if state == "wave" or state == "break":           # 1.0 item 4: fly through the open RAINBOW GATE
		if not rail_on and not rainbow_entered and rainbow_open() and player.position.distance_to(rainbow_center()) < RAINBOW_R * RAINBOW_IN:
			_enter_rainbow()
	if rail_on:
		_rail_tick(dt)
	if (demo == "" or demo == "dragon") and state in ["wave", "break"] and dragon == null and not dragon_done and not rail_on:
		if player.position.distance_to(dragon_lair()) < DfDragon.SPOT:
			_dragon_spawn()
	if (demo == "" or demo == "mill") and state in ["wave", "break"] and mill == null and not mill_done and not world.fortress.is_empty() and not rail_on:
		var mb: Vector3 = world.fortress.pos
		if DfWorld.zone_of(player.position) == DfWorld.SKY_ZONE and Vector2(player.position.x - mb.x, player.position.z - mb.z).length() < MILL_SPOT:
			_mill_spawn()
	if (demo == "" or demo == "queen") and state in ["wave", "break"] and queen == null and not queen_done and not rail_on:
		if hive_kills >= QUEEN_TRIGGER_KILLS or Vector2(player.position.x - world.mound.pos.x, player.position.z - world.mound.pos.z).length() < QUEEN_TRIGGER_DIST:
			_queen_hatch()
	if demo == "" and state in ["wave", "break"]:       # radio: zone changes (T: the text box carries the dogfight)
		var zn := DfWorld.zone_of(player.position)
		if zn != _radio_zone and not rail_on:
			if _radio_zone >= 0:
				if gate_open(zn):
					Game.radio_say("ENTERING %s. The portal's up: the green hex. Fly through it." % DfWorld.ZONE_NAMES[zn])
				else:
					Game.radio_say("ENTERING %s." % DfWorld.ZONE_NAMES[zn])
			_radio_zone = zn
	if debug_crash_at > 0.0 and sim_time >= debug_crash_at and state == "wave":
		debug_crash_at = -1.0
		player.hp = 0.0
		_crash()
	world.tick(dt)
	weather.tick(dt)
	fx.tick(dt)
	_zaps_step(dt)
	match state:
		"intro":
			if not rail_on and not tut_on:        # the open world waits in a segment and in TRAINING
				_timer -= dt
			if _timer <= 0.0:
				_next_wave()
		"break":
			if not rail_on:
				_timer -= dt
			if _timer <= 0.0:
				_next_wave()
		"crash":
			_crash_t += dt
			if _crash_t > 2.6:
				_finish()
				return
	if state != "crash":
		_player_step(dt)
	_enemies_step(dt)
	if not rail_on:                       # allies wait in the open sky while you are in a segment
		_allies_step(dt)
	_ships_step(dt)
	_projectiles_step(dt)
	_hazards_step(dt)
	if weather.asteroid_active:   # countdown alarm: a red pulse + beep each second for the last 5 s
		var left := int(ceil(weather.asteroid_time - weather.asteroid_t))
		if left <= 5 and left < _ast_beep:
			_ast_beep = left
			_red_flash = maxf(_red_flash, 0.45)
			Sfx.play("warning", -2.0, 0.0)
	ast_glance_t = maxf(0.0, ast_glance_t - dt)
	_shock_step(dt)
	_debris_step(dt)
	if state == "wave" and not rail_on and demo != "beach" and demo != "queen" and demo != "queen_attack" and demo != "pilot" and demo != "sky" and demo != "rail" and demo != "ace" and demo != "allies" and demo != "mill" and demo != "dragon" and demo != "cards" and demo != "lockon" and not (demo == "rings" and _demo_phase != "chain_done") and enemies.is_empty() and _ships_alive() == 0 and not weather.asteroid_active:
		_on_wave_clear()
	_hit_say_cd = maxf(0.0, _hit_say_cd - dt)
	_low_say_cd = maxf(0.0, _low_say_cd - dt)
	_hoop_say_cd = maxf(0.0, _hoop_say_cd - dt)
	if state in ["wave", "break", "crash"]:
		replay.record(self)

# =====================================================================
# Player
# =====================================================================
func _player_step(dt: float) -> void:
	if demo != "":
		_demo_inputs(dt)
	elif autopilot:
		_autopilot()
	else:
		_read_inputs()
	if player.position.y > CEILING and not rail_on:        # push the nose down (in the jet's frame: works inverted)
		var fl := Vector3(player.forward().x, 0.0, player.forward().z).normalized() if absf(player.forward().y) < 0.99 else Vector3.FORWARD
		player.pitch_in = player.steer_to(player.position + fl * 200.0 + Vector3.DOWN * 90.0).y
	if force_boost:
		player.boost = maxf(player.boost, 60.0)   # debug hold: never runs dry
	if debug_stage > 0:
		player.boost = 100.0
		player.boost_time = [0.0, 0.1, 1.3, 2.6][debug_stage]
	dodge_t = maxf(0.0, dodge_t - dt)
	var prev := player.position
	var was_rolling := player.rolling()
	if rail_on:
		_rail_move(dt)
	else:
		player.step(dt)
		_glide_wall(dt)
	if player.rolling() and not was_rolling:
		Sfx.play("roll", -3.0)
		_on_spin()
	var bs := player.boost_stage()
	Sfx.loop("boost_loop", bs > 0, -10.0 + bs * 2.0, 0.85 + bs * 0.15)
	if player.drift_boost_fired > 0:       # drift boost just fired
		var tier := player.drift_boost_fired
		player.drift_boost_fired = 0
		_show_msg("DRIFT BOOST!" if tier == 1 else "MEGA DRIFT BOOST!", 0.8)
		Sfx.play("drift_boost", -2.0)
		_shake = maxf(_shake, 0.25 + 0.15 * tier)
		if _hoop_say_cd <= 0.0 and rng.randf() < 0.5:
			Game.say.emit("df_driftboost", 1)
			_hoop_say_cd = 8.0
	var ground := world.ground_y(player.position)
	var alt := player.position.y - ground
	if alt < 1.2 or (world.sky_hit(player.position) and not rail_on):
		if tut_on:
			_tut_save()                                   # training: back up, no crash
		else:
			_crash()
			return
	if alt < LOW_ALT:
		player.boost += BOOST_LOW * dt
		score += 12.0 * dt
		sub_msg.text = "LOW FLYING!"
		if _low_say_cd <= 0.0 and rng.randf() < 0.01:
			_low_say_cd = 20.0
			Game.say.emit("df_low", 1)
	elif sub_msg.text == "LOW FLYING!":
		sub_msg.text = ""
	if player.drift and absf(player.turn) > 0.3:
		player.boost += BOOST_DRIFT * dt * absf(player.turn)
		score += 4.0 * dt
	player.boost = minf(player.boost, boost_cap())     # OVERCHARGE: a smaller meter
	# ring courses (DfRings): fly the next ring, all of them in time = cyan laser
	if state in ["wave", "break", "intro"] and demo == "" and not rail_on:
		if rings.tick(dt, player.position, player.forward()) == "fail":
			_show_msg("RINGS RESET", 1.2, "Too slow: start again from ring 1")
			Sfx.play("lose", -8.0, 0.0)
		if rings.active() and rings.origin != _radio_course:
			_radio_course = rings.origin
			if rings.target != Vector3.INF:
				Game.radio_say("HIGHWAY to %s: %s ahead. Clear it for a launch." % [DfWorld.ZONE_NAMES[rings.target_zone], DfRings.TITLES[rings.kind]])
	if rings.active() and rings.crossed(prev, player.position):
		var done := rings.pass_ring()
		player.boost = minf(100.0, player.boost + BOOST_HOOP)
		player.speed += 25.0
		score += 50.0
		Sfx.play("hoop", -4.0, 0.0)
		for k in 8:                  # gold flecks fly out of the ring (one big puff this close to the camera drew a box)
			var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(4.0, 10.0)
			fx.puff(player.position + player.forward() * 10.0 + off, Color("ffd23f") if k % 2 else Color.WHITE, 0.5, 0.1, 0.4, player.vel + off * 6.0, 0.0, 5.0)
		_ring_launch(done)
		if done:
			_supercharge()
		else:
			_show_msg("RING %d/%d" % [rings.next, rings.rings.size()], 0.9, "+BOOST")
			if _hoop_say_cd <= 0.0:
				_hoop_say_cd = 15.0
				Game.say.emit("df_hoop", 1)
	# guns: auto-fire at anything inside the cone
	_guns_step(dt)
	muzzle_t = maxf(0.0, muzzle_t - dt)
	laser_burst_t = maxf(0.0, laser_burst_t - dt)
	_laser_step(dt)
	_bomb_cd -= dt
	var bomb_key := Input.is_key_pressed(KEY_B)
	if (controls.bomb_queued or (bomb_key and not _bomb_key_was)) and _bomb_cd <= 0.0:
		_drop_bomb()
	controls.bomb_queued = false
	_bomb_key_was = bomb_key

# =====================================================================
# Scripted demo (GIFs). "kami": a kamikaze dives at you, you drift out of
# its path, swing round while it turns back, then the super laser stops it.
# =====================================================================
func start_demo(name: String) -> void:
	# demos keep the old fixed weather order: drop the random wave-1 roll, start in the
	# scripted sky of the wave being played (the demo code may set its own after this)
	_wave1_plan = {}
	weather.set_preset(wave_def(maxi(wave, 1)).preset, true)
	if name == "volcano":
		_start_demo_volcano()
		return
	if name == "loop":
		_start_demo_loop()
		return
	if name == "koi":
		_start_demo_koi()
		return
	if name == "pilot":                  # T's pilot reactions + the katana meter, one after another
		demo = "pilot"
		_demo_t = 0.0
		_demo_phase = ""
		enemies.clear()
		state = "wave"
		weather.set_preset("morning", true)
		player.position = DfWorld.wk(Vector3(-200, 160, 600))
		player.yaw = 0.0
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		return
	if name == "rainbow":                # 1.0 item 4: the gate opens (all 8), then you fly through it
		demo = "rainbow"
		_demo_t = 0.0
		enemies.clear()
		state = "wave"
		weather.set_preset("morning", true)
		bases_down = [0, 1, 2]
		portals_done = [0, 1, 2]
		var rc := rainbow_center()
		player.position = rc + DfWorld.wk(Vector3(920, 10, 920))        # a diagonal: the zone portals sit on the axes
		var tor := rc - player.position
		player.yaw = atan2(-tor.x, -tor.z)
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		return
	if name == "lockon":                 # LOCK-ON SWEEP (docs/lock-on.md): sweep + chain, a hold that runs out, cyan no cap
		demo = "lockon"
		# open sea: of 16 headings from the spawn, the one with the lowest ground and no hex gate
		# within 1 km ahead (the first cut flew into the gate's pool)
		var sp := player.position + Vector3.UP * 40.0
		var best_yaw := player.yaw
		var best_cost := INF
		for k in 16:
			var yw := TAU * k / 16.0
			var fw := Vector3(-sin(yw), 0.0, -cos(yw))
			var cost := 0.0
			for d in range(100, 1100, 100):
				var q := sp + fw * float(d)
				cost = maxf(cost, world.ground_y(q))
				for gz in gate_points():
					if (gate_points()[gz] as Vector3).distance_to(q) < 350.0:
						cost += 1000.0
				if not DfWorld.inside(q):
					cost += 1000.0
			if cost < best_cost:
				best_cost = cost
				best_yaw = yw
		_dlk0 = {"pos": sp, "yaw": best_yaw}
		_demo_t = 0.0
		_demo_phase = ""
		enemies.clear()
		state = "wave"
		weather.set_preset("morning", true)
		_update_camera(0.0)
		return
	if name == "cards":                  # T's green cards: the pick, then each card in action
		demo = "cards"
		_demo_t = 0.0
		_demo_phase = ""
		enemies.clear()
		state = "wave"
		weather.set_preset("morning", true)
		player.position = DfWorld.wk(Vector3(-200, 170, 600))
		player.yaw = 0.0
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		card_offer = ["gatling", "lance", "flare"]
		return
	if name == "dragon":                 # 1.0 item 3: T's SNAKE DRAGON: laser, bands break, the head goes
		demo = "dragon"
		_demo_t = 0.0
		enemies.clear()
		state = "wave"
		weather.set_preset("morning", true)
		var dl := dragon_lair()
		player.position = dl + Vector3(0, 30, 900)
		var tod := dl - player.position
		player.yaw = atan2(-tod.x, -tod.z)
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		return
	if name == "mill":                   # 1.0 item 2: THE MILLSTONE wakes; its sails break; the core goes
		demo = "mill"
		_demo_t = 0.0
		enemies.clear()
		state = "wave"
		weather.set_preset("morning", true)
		var fp: Vector3 = world.fortress.pos
		player.position = fp + Vector3(0, 40, 1300)
		player.yaw = 0.0
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		return
	if name == "allies":                 # 3 beaten aces fly with you through a wave
		demo = "allies"
		_demo_t = 0.0
		enemies.clear()
		state = "wave"
		weather.set_preset("morning", true)
		player.position = DfWorld.wk(Vector3(0, 150, 300))
		player.yaw = PI * 0.25
		player.vel = player.forward() * player.speed
		for nm in ["IRON SHRIKE", "ASH MANTIS", "SALT KITE"]:
			_add_ally(nm)
		for k in 6:
			_spawn_enemy("fighter" if k % 2 else "drone")
		_update_camera(0.0)
		return
	if name == "ace":                    # NEMESIS ACES: your rank-3 nemesis comes back; you settle it
		demo = "ace"
		_demo_t = 0.0
		enemies.clear()
		state = "wave"
		wave = 1
		weather.set_preset("morning", true)
		if Game.df_aces.is_empty():
			Game.df_aces.append({"name": "RED VULTURE", "rank": 3, "kills": 3, "kind": "fighter", "zone": 0})
		_aces_out.clear()
		player.position = DfWorld.wk(Vector3(0, 150, 300))
		player.yaw = PI * 0.25
		player.vel = player.forward() * player.speed
		var keep_demo := demo
		demo = ""
		wave = 1
		_next_wave()
		demo = keep_demo
		for e7 in enemies.duplicate():
			if e7.ace.is_empty():
				enemies.erase(e7)
		if not enemies.is_empty():
			var ac: DfPlane = enemies[0]
			ac.position = player.position + player.forward() * 320.0 + Vector3(40, 15, 0)
			ac.yaw = player.yaw
			ac.vel = ac.forward() * ac.speed
		_update_camera(0.0)
		return
	if name == "rail":                   # slice 16za: dive into the pool -> the linear segment
		start_demo("sky")
		demo = "rail"
		var pr: Dictionary = world.portal_isle
		player.position = pr.pos + Vector3(0, 28, 160)
		player.yaw = 0.0
		player.pitch = -0.15
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		return
	if name == "sky":                    # slice 16z: a flyby over the sky isles' portal island
		demo = "sky"
		_demo_t = 0.0
		enemies.clear()
		state = "wave"
		weather.set_preset("morning", true)
		var pi: Dictionary = world.portal_isle
		player.position = pi.pos + Vector3(0, 45, 650)
		player.yaw = 0.0
		player.pitch = -0.05
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		return
	if name == "queen_attack":           # slow head-on approach just above her beams: one full cycle
		start_demo("queen")
		demo = "queen_attack"
		var mq: Vector3 = world.mound.pos
		player.position = Vector3(mq.x, QUEEN_ALT + QUEEN_BOB + QUEEN_BEAM_H + 25.0, mq.z + 1250.0)
		player.yaw = 0.0
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		return
	if name == "queen":                  # slice 16w: flybys above beam height, she hatches
		demo = "queen"
		_demo_t = 0.0
		_demo_phase = "in"
		enemies.clear()
		state = "wave"
		wave = 1
		weather.set_preset("morning", true)
		var mp: Vector3 = world.mound.pos
		player.position = Vector3(mp.x, QUEEN_ALT + QUEEN_BOB + 70.0, mp.z + 620.0)
		player.yaw = 0.0
		player.pitch = -0.1
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		return
	if name == "asteroid":
		_start_demo_asteroid()
		return
	if name == "boss":
		_start_demo_boss()
		return
	if name == "bossko":
		_start_demo_boss(true)
		return
	if name == "fog":
		_start_demo_fog()
		return
	if name == "beach":
		_start_demo_beach()
		return
	if name.begins_with("ringsreplay"):    # "ringsreplay[_<kind>]": a KO-style replay right after ring 4
		_demo_ring_replay = true
		_start_demo_rings(name.trim_prefix("ringsreplay").trim_prefix("_"))
		return
	if name.begins_with("rings"):          # "rings" or "rings_<kind>": a course, then a cyan chain
		_start_demo_rings(name.trim_prefix("rings").trim_prefix("_"))
		return
	demo = name
	_demo_t = 0.0
	_demo_phase = "approach"
	demo_log.clear()
	enemies.clear()
	ships.clear()
	state = "wave"
	wave = 2
	_msg_t = 0.0
	center_msg.modulate.a = 0.0
	player.position = Vector3(player.position.x, 95.0, player.position.z)
	player.pitch = 0.0
	player.speed = 125.0 * K
	player.vel = player.forward() * 125.0
	var k := DfPlane.new()
	var f := player.forward()
	var p := player.position + f * 640.0 + f.cross(Vector3.UP) * 20.0 + Vector3.UP * 6.0
	k.setup("kamikaze", p, player.yaw + PI)
	k.hp = 5000.0                # demo: gun bolts flash on it, only the super laser stops it
	enemies.append(k)
	laser_charge = 0.93          # finishes charging during the approach: you see it get ready

## "volcano": the volcano erupts ahead. Two kamikazes dive out of the smoke. Drift through
## the first one (S-drift, let go: DRIFT BOOST), super laser on the second, then drift
## round and take the first one down with the guns.
var _dk1: DfPlane
var _dk2: DfPlane
var _demo_pt := 0.0          # time in the current phase

## "loop" (slice 13): a full loop, a barrel roll through a burst of enemy bolts (DODGE!),
## a half loop released at the top (ASSIST rolls upright: an Immelmann), then a charged
## drift so the contrails change color.
func _start_demo_loop() -> void:
	demo = "loop"
	_demo_t = 0.0
	_demo_phase = "level"
	demo_log.clear()
	enemies.clear()
	ships.clear()
	state = "wave"
	wave = 1
	_msg_t = 0.0
	center_msg.modulate.a = 0.0
	player.position = DfWorld.wk(Vector3(-150.0, 72.0, 520.0))   # low: the loops stay under the 300 m ceiling
	player.yaw = 0.35
	player.pitch = 0.0
	player.speed = 125.0 * K
	player.vel = player.forward() * 125.0
	player.assist = true
	_cam_up = Vector3.UP
	for k in 3:                # a few fighters around, for the sky to have something in it
		var e := DfPlane.new()
		e.setup("fighter", player.position + player.forward() * (500.0 + k * 140.0) + Vector3(k * 60.0 - 60.0, 60.0 + k * 25.0, 0.0), player.yaw + PI * 0.5)
		e.hp = 5000.0
		enemies.append(e)

func _demo_loop(dt: float) -> void:
	var t := _demo_t
	player.turn = 0.0
	player.pitch_in = 0.0
	player.drift = false
	player.boost_in = false
	for e in enemies:              # keep the extras out of the way
		e.turn = 0.4
		e.pitch_in = 0.0
		e.fire_cd = 99.0
	if t < 1.0:
		_demo_phase = "level"
	elif t < 1.0 + TAU / DfPlane.FREE_PITCH_RATE:
		if _demo_phase != "loop":
			_demo_phase = "loop"
			_show_msg("LOOP", 0.8)
		player.pitch_in = 1.0
	elif t < 6.4:
		_demo_phase = "level2"
	elif t < 7.6:
		if _demo_phase != "roll":
			_demo_phase = "roll"
			var f := player.forward()
			for k in 4:               # a burst of bolts straight at you
				var from := player.position + f * (70.0 + k * 9.0) + player.right() * (k - 1.5) * 1.2
				projectiles.append({"p": from, "v": (player.position + player.vel * 0.12 - from).normalized() * ENEMY_BULLET_SPEED, "life": 0.6, "kind": "enemy_bullet", "dmg": ENEMY_BULLET_DMG})
			player.roll_in = 1
			demo_log.append("roll at %.2f s" % t)
	elif t < 7.6 + PI / DfPlane.FREE_PITCH_RATE:
		if _demo_phase != "half":
			_demo_phase = "half"
			_show_msg("HALF LOOP...", 0.8)
		player.pitch_in = 1.0
	elif t < 11.6:
		if _demo_phase != "immelmann":
			_demo_phase = "immelmann"
			_show_msg("LET GO: ASSIST ROLLS YOU UP", 1.4)
			demo_log.append("inverted at %.2f s, canopy y %.2f" % [t, player.up().y])
	elif t < 14.0:
		_demo_phase = "drift"
		player.drift = true
		player.turn = -1.0
	else:
		player.turn = 0.0

## "koi" (slice 14): nose up at the sky, a giant koi swims across, a laser-size blast goes off
## next to it and it bolts away and up, tail thrashing, then calms down.
func _start_demo_koi() -> void:
	demo = "koi"
	_demo_t = 0.0
	_demo_phase = "watch"
	demo_log.clear()
	enemies.clear()
	ships.clear()
	state = "wave"
	wave = 1
	_msg_t = 0.0
	center_msg.modulate.a = 0.0
	player.position = DfWorld.wk(Vector3(0.0, 150.0, 700.0))
	player.yaw = 0.0
	player.pitch = 0.3
	player.speed = 110.0 * K
	player.vel = player.forward() * 110.0
	_cam_up = Vector3.UP
	var f: Dictionary = render.koi.fish[0]
	var h: Vector3 = player.position + player.forward() * 900.0
	f.radius = 700.0
	f.dir = 1.0
	f.ang = PI * 0.5 + 0.06
	f.center = Vector2(h.x, h.z) - Vector2(cos(f.ang), sin(f.ang)) * 700.0
	f.alt = h.y
	f.lift = 0.0
	f.length = 320.0

## "asteroid" (T: "Can I see asteroid event?"): jump to wave 5, put the jet 2.6 km out
## facing the main island, and fly in. The warning runs 10 s, the rock comes down on the
## island, the blast and the crater, the koi scatter; then a drift turn round the crater.
## "boss" (T: the QUAD GUNSHIP): 1) fly at it, drift-turn hard on the LOCK, let go just
## before it fires: drift boost at 255 m/s across the beam = (CLOSE) DODGED. 2) nose on two
## rotors (guns aim at the one nearest your nose): ROTOR DOWN x2 -> PHASE 2. 3) super laser
## = BOSS DOWN -> KO replay. Rotor hull is set low so the demo stays short.
## "bossko": the same fight, but you cruise straight at it: the cannon LASERS you -> KO replay.
func _start_demo_boss(ko := false) -> void:
	demo = "bossko" if ko else "boss"
	_demo_t = 0.0
	_demo_phase = "pass"
	demo_log.clear()
	enemies.clear()
	ships.clear()
	boss = null
	_spawn_boss()
	state = "wave"
	var b := boss.position
	var inward := Vector3(-b.x, 0.0, -b.z).normalized()
	var side := inward.cross(Vector3.UP).normalized()
	player.position = Vector3(b.x, 222.0, b.z) + inward * 620.0 + side * 40.0
	var to := -inward
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = 0.0
	player.speed = 125.0 * K
	player.vel = player.forward() * 125.0
	boss_st.charge = 0.30
	boss_st.phase = "charge"
	if ko:
		player.hp = 70.0              # already roughed up by the escorts
	_cam_up = Vector3.UP
	_update_camera(0.0)

var _demo_ext := false

func _demo_boss(dt: float) -> void:
	var t := _demo_t
	player.turn = 0.0
	player.boost_in = false
	player.drift = false
	player.pitch_in = clampf((222.0 - player.position.y) * 0.02, -0.25, 0.25)
	if boss == null:
		player.turn = 0.3
		return
	var fire_at := (1.0 - 0.30) * BOSS_CHARGE           # first shot (lock 3.2 s, fire 5.6 s)
	if demo == "bossko":
		# a FAILED dodge: on the lock it breaks across the beam with boost, but it never reaches
		# top speed (capped at 215 m/s, like boost stage 2). The beam whips after it, BENDING,
		# and catches it -> LASERED -> beam KO replay.
		if boss_st.get("phase", "") == "charge" and t < 4.0:
			var stk := player.steer_to(boss.position + Vector3(0, -40, 0), 1.2)
			player.turn = stk.x * 0.4
		else:
			var away_k := boss.position - player.position
			away_k.y = 0.0
			var perp_k := away_k.normalized().cross(Vector3.UP)
			var stk2 := player.steer_to(player.position + perp_k * 800.0, 1.5)
			player.turn = clampf(stk2.x * 2.0, -1.0, 1.0)
			player.boost_in = true
			player.speed_cap = 215.0 * K
		return
	if _demo_phase == "pass":
		var away := boss.position - player.position
		away.y = 0.0
		var perp := away.normalized().cross(Vector3.UP)  # across the beam's line
		# a human timing: react 0.3 s after the LOCK, a full tier-2 drift, let go 0.3 s before the shot
		var d_on := BOSS_WARN - 0.3
		var d_off := 0.3
		if t < fire_at - d_on:
			var st0 := player.steer_to(boss.position, 1.5)
			player.turn = st0.x * 0.5
		elif t < fire_at - d_off:                        # hard drift turn through the lock...
			player.drift = true
			var st1 := player.steer_to(player.position + perp * 800.0, 1.5)
			player.turn = clampf(st1.x * 3.0, -1.0, 1.0)
		else:                                            # ...let go just before it fires, keep boosting
			var st2 := player.steer_to(player.position + perp * 800.0, 1.5)
			player.turn = clampf(st2.x, -0.6, 0.6)
			player.boost_in = true
		if t > fire_at + 2.4:
			_demo_phase = "rotors"
			for k in 4:
				boss_st.rotors[k] = 25.0
			demo_log.append("dodge: hit=%s near=%s" % [boss_st.get("hit", "?"), boss_st.get("near", "?")])
	elif _demo_phase == "rotors":
		var tgt := -1                                    # nose on the nearest live rotor
		var bd := INF
		for k in 4:
			if float(boss_st.rotors[k]) > 0.0 and boss_hub(k).distance_to(player.position) < bd:
				bd = boss_hub(k).distance_to(player.position)
				tgt = k
		var dist_b := player.position.distance_to(boss.position)
		if dist_b < 300.0:
			_demo_ext = true                             # attack run over: extend out...
		elif dist_b > 520.0:
			_demo_ext = false                            # ...then turn back in
		if _demo_ext:
			var away_p := player.position + (player.position - boss.position).normalized() * 600.0
			away_p.y = 222.0
			var st5 := player.steer_to(away_p, 1.5)
			player.turn = st5.x
		elif tgt >= 0:
			var st3 := player.steer_to(boss_hub(tgt), 1.8)
			player.turn = st3.x
			player.pitch_in = clampf(st3.y, -0.4, 0.4)
		if boss_st.get("phase2", false) and boss_rotors_down() >= 2:
			_demo_phase = "kill"
			boss.hp = 240.0
			laser_charge = 1.0
			demo_log.append("phase 2 at t=%.1f" % t)
	elif _demo_phase == "kill":
		var st4 := player.steer_to(boss.hit_center(), 1.8)
		player.turn = st4.x
		player.pitch_in = clampf(st4.y, -0.4, 0.4)
		laser_charge = 1.0
		if laser_ready() and _find_laser_target() != null and player.angle_to_point(boss.position) < 0.25:
			fire_laser()
			_demo_phase = "done"

## "beach" (art review, T's tropical-cove references): no enemies, a slow low pass along
## the main island's shore, ~60 m up, the beach on the left: shallows, sand, sea stacks, palms.
func _start_demo_beach() -> void:
	demo = "beach"
	_demo_t = 0.0
	enemies.clear()
	ships.clear()
	state = "wave"
	var isl: Dictionary = world.islands[0]
	var r: float = isl.radius * 1.12
	var c: Vector3 = isl.pos
	player.position = c + Vector3(r, 60.0, 0.0)
	var tang := Vector3(0, 0, -1)
	player.yaw = atan2(-tang.x, -tang.z)
	player.pitch = 0.0
	player.speed = 70.0 * K
	player.speed_cap = 70.0 * K
	player.vel = player.forward() * 70.0
	_cam_up = Vector3.UP
	_update_camera(0.0)

## "rings" (slice 16n, T: rings that move + twinkle, a cleared course = cyan chain laser):
## fly one course ring by ring, get supercharged, then 5 jets show up ahead in a loose line
## and the cyan laser chains them, lightning on each.
var _demo_ring_replay := false

func _start_demo_rings(kind := "") -> void:
	demo = "rings"
	wave = 1
	_demo_t = 0.0
	_demo_phase = "rings"
	demo_log.clear()
	enemies.clear()
	ships.clear()
	weather.set_preset("morning", true)
	state = "wave"
	player.position = DfWorld.wk(Vector3(0, 140, 600))
	player.yaw = 0.0
	player.pitch = 0.0
	player.speed = 95.0 * K
	player.vel = player.forward() * 95.0
	rings.spawn(player.position - player.forward() * 300.0, player.forward(), kind if kind != "" else "slalom")
	_cam_up = Vector3.UP
	_update_camera(0.0)

func _demo_rings(dt: float) -> void:
	player.boost_in = false
	player.drift = false
	match _demo_phase:
		"rings":
			player.speed_cap = 95.0 * K
			rings.tick(dt, player.position, player.forward())
			if rings.next < rings.rings.size():
				var nx: Vector3 = rings.pose(rings.next, rings.t + 0.35)[0]       # lead the moving ring
				var st := player.steer_to(nx, 2.6)
				player.turn = st.x
				player.pitch_in = st.y
			if _demo_ring_replay and rings.next == 4 and _replay_at < 0.0:
				_demo_ring_replay = false        # show the course in a replay (rings 1-4 + launches)
				_ko = {"kind": "wave", "t": sim_time, "pos": player.position, "victim": player.get_instance_id(), "boss": false}
				_replay_at = sim_time + 0.3
				_after_replay_msg = ["RING REPLAY", 1.2, ""]
			if cyan_laser:
				demo_log.append("course clear %.2f s" % _demo_t)
				_demo_phase = "chain"
				_demo_t = 0.0
				var f := player.forward()
				var sd := f.cross(Vector3.UP).normalized()
				for k in 4:                  # 4: the chain clears the wave, so the KO replay shows the rings
					var e := DfPlane.new()
					var ep := player.position + f * (520.0 + 170.0 * k) + sd * (60.0 if k % 2 else -60.0)
					ep.y = maxf(player.position.y, world.ground_y(ep) + 90.0) + 10.0 * k      # above the terrain
					e.setup("fighter", ep, 0.0)
					e.yaw = player.yaw + PI
					e.speed = 40.0 * K
					e.speed_cap = 40.0 * K
					e.vel = e.forward() * 40.0
					enemies.append(e)
		"chain":
			player.speed_cap = 80.0 * K
			if not enemies.is_empty():
				var st2 := player.steer_to(enemies[0].position, 1.6)
				player.turn = st2.x
				player.pitch_in = st2.y
			if cyan_laser and laser_target != null and (chain_preview.size() >= 4 or _demo_t > 2.5):
				demo_log.append("cyan fired, chain %d" % chain_preview.size())
				fire_laser()
				_demo_phase = "chain_done"
		"chain_done":                     # hold a safe altitude (the pilot used to fly into an island)
			player.speed_cap = 80.0 * K
			var f2 := Vector3(player.forward().x, 0.0, player.forward().z).normalized()
			var safe := maxf(world.ground_y(player.position + f2 * 300.0), world.ground_y(player.position)) + 140.0
			var st3 := player.steer_to(player.position + f2 * 300.0 + Vector3.UP * (safe - player.position.y), 1.4)
			player.turn = st3.x
			player.pitch_in = st3.y

func _demo_beach() -> void:
	var isl: Dictionary = world.islands[0]
	var c: Vector3 = isl.pos
	var r: float = isl.radius * 1.12
	var rel := player.position - c
	rel.y = 0.0
	var a := atan2(rel.z, rel.x) - 0.25          # aim a bit ahead along the circle (counter-clockwise)
	var tgt := c + Vector3(cos(a) * r, 60.0, sin(a) * r)
	var st := player.steer_to(tgt, 1.5)
	player.turn = st.x
	player.pitch_in = clampf((60.0 - player.position.y) * 0.03, -0.3, 0.3)
	player.boost_in = false
	player.drift = false
	enemies.clear()

## "fog" (T: "lights should pierce fog"): thickest fog (storm), the jet crawling, the
## gunship 1.4 km out (past the fog: its hull is gone, its beacons + cannon glow are not),
## and explosions going off at 400 m, 900 m and 1.6 km every 0.7 s.
func _start_demo_fog() -> void:
	demo = "fog"
	_demo_t = 0.0
	demo_log.clear()
	enemies.clear()
	ships.clear()
	weather.set_preset("storm", true)
	boss = null
	_spawn_boss()
	state = "wave"
	player.position = DfWorld.wk(Vector3(0, 200, 700))
	player.yaw = 0.0
	player.pitch = 0.0
	player.speed = 60.0 * K
	player.speed_cap = 60.0 * K
	player.vel = player.forward() * 60.0
	boss.position = player.position + Vector3(120, 40, -1400)
	boss_st.orbit = atan2(boss.position.z - boss_center.z, boss.position.x - boss_center.x)
	boss_st.charge = 0.6
	_cam_up = Vector3.UP
	_update_camera(0.0)

func _demo_fog() -> void:
	player.turn = 0.0
	player.boost_in = false
	player.pitch_in = clampf((200.0 - player.position.y) * 0.02, -0.2, 0.2)
	if boss != null:
		boss.position = player.position + Vector3(120, 40, -1400)
		boss.vel = Vector3.ZERO
	var slot := int(_demo_t / 0.7)
	if slot > int((_demo_t - 1.0 / 30.0) / 0.7):
		var dists := [400.0, 900.0, 1600.0]
		var d: float = dists[slot % 3]
		var side := -180.0 + 120.0 * float((slot / 3) % 4)
		var p := player.position + Vector3(side, randf_range(-30, 30), -d)
		if slot % 2 == 0:
			fx.laser_explosion(p)
		else:
			fx.explosion(p, 2.0)

func _start_demo_asteroid() -> void:
	demo = "asteroid"
	_demo_t = 0.0
	demo_log.clear()
	var isl: Vector3 = world.islands[0].pos
	# start on the far side of the map from the island, inside the area (no TURN BACK)
	var away := Vector3(-isl.x, 0.0, -isl.z)
	var from_dir := away.normalized() if away.length() > 50.0 else Vector3(0.6, 0.0, 0.8).normalized()
	var p0 := isl + from_dir * 1500.0
	var flat := Vector2(p0.x, p0.z).limit_length(AREA_RADIUS - 120.0)   # stays in the islands quadrant
	player.position = Vector3(flat.x, 120.0, flat.y)
	var to := isl - player.position
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = 0.0
	player.speed = 125.0 * K
	player.vel = player.forward() * 125.0
	_cam_up = Vector3.UP
	if attract and not weather.asteroid_active:  # the title starts at wave 1 (no IMPACT wave): drop the rock here, or the ASTEROID clip has no asteroid
		weather.start_asteroid(isl + Vector3(-90, 0, 30), ATTRACT_ROCK_T, player.position)
	_update_camera(0.0)

func _start_demo_volcano() -> void:
	demo = "volcano"
	_demo_t = 0.0
	_demo_pt = 0.0
	_demo_phase = "approach"
	demo_log.clear()
	enemies.clear()
	ships.clear()
	state = "wave"
	wave = 4
	weather.set_preset("eruption", true)
	_msg_t = 0.0
	center_msg.modulate.a = 0.0
	player.position = DfWorld.wk(Vector3(250.0, 100.0, 330.0))
	var to: Vector3 = world.volcano.pos - player.position
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = 0.06
	player.speed = 125.0 * K
	player.vel = player.forward() * 125.0
	var f := player.forward()
	f.y = 0.0
	f = f.normalized()
	var r := f.cross(Vector3.UP)
	_dk1 = DfPlane.new()
	_dk1.setup("kamikaze", player.position + f * 560.0 + r * 12.0 + Vector3.UP * 4.0, player.yaw + PI)
	_dk1.hp = 5000.0           # survives the head-on pass; the guns get it later
	_dk2 = DfPlane.new()
	_dk2.setup("kamikaze", player.position + f * 980.0 - r * 70.0 + Vector3.UP * 18.0, player.yaw + PI)
	_dk2.hp = 5000.0           # only the super laser stops this one
	enemies.append(_dk1)
	enemies.append(_dk2)
	laser_charge = 0.82
	_show_msg("WAVE 4 · THE VOLCANO WAKES", 1.6)

func _bearing(p: Vector3) -> float:
	var to := p - player.position
	var r := player.forward().cross(Vector3.UP).normalized()
	return clampf(to.normalized().dot(r) * 3.0, -1.0, 1.0)

func _demo_volcano(dt: float) -> void:
	_demo_pt += dt
	var ph := _demo_phase
	match _demo_phase:
		"approach":
			player.boost_in = true
			if _dk1.alive and _dk1.position.distance_to(player.position) < 290.0:
				_demo_phase = "dodge"
		"dodge":                       # S-drift: left, then back right; keep drifting to charge
			player.drift = true
			player.turn = -1.0 if _demo_pt < 0.7 else 1.0
			var passed := (_dk1.position - player.position).dot(player.forward()) < 0.0
			if player.drift_tier() >= 1 and passed and _demo_pt > 1.25:
				_demo_phase = "release"
		"release":                     # let go: DRIFT BOOST
			player.turn = _bearing(_dk2.position) * 0.6
			if _demo_pt > 0.5:
				_demo_phase = "laser"
		"laser":
			player.turn = _bearing(_dk2.position) * 0.8
			if laser_ready() and _dk2.alive and player.angle_to_point(_dk2.position) < LASER_CONE * 0.7:
				laser_target = {"e": _dk2}
				fire_laser()
				_demo_phase = "after_laser"
		"after_laser":
			player.turn = 0.0
			if not _dk2.alive and _demo_pt > 0.9:
				_demo_phase = "turn"
		"turn":                        # drift round to face the first kamikaze again
			player.drift = true
			player.turn = signf(_bearing(_dk1.position)) if absf(_bearing(_dk1.position)) > 0.05 else 1.0
			if player.angle_to_point(_dk1.position) < deg_to_rad(20.0) and _demo_pt > 0.6:
				_demo_phase = "guns"
		"guns":                        # regular takedown: aim, the guns do the rest
			player.turn = _bearing(_dk1.position)
			# stay ~14 m under it: the kill shows ABOVE your jet, not hidden behind it
			player.pitch_in = clampf((_dk1.position.y - 14.0 - player.position.y) * 0.03, -0.6, 0.6)
			if _dk1.hp > KINDS_HP_KAMI and _dk1.position.distance_to(player.position) < 320.0:
				_dk1.hp = KINDS_HP_KAMI      # close enough to see it: now the bolts can finish it
			if not _dk1.alive:
				_demo_phase = "done"
		"done":
			player.boost_in = _demo_pt > 0.6
	if ph != _demo_phase:
		demo_log.append("%s at %.2f s" % [_demo_phase, _demo_t])
		_demo_pt = 0.0

## The "cards" demo: one stage per card (CARD_STAGES), targets set up so the effect reads.
## "lockon": 3 stages. SWEEP: hold, sweep the nose across an arc of 8 drones, let go at 4.2 s = a
## chain of 8. LOST: hold past 5 s: the locks clear, nothing fires. CYAN: no cap: hold 7 s through a
## ring of 14 drones, let go = all of them. [name, start s, hold from, hold to (s after start)]
const LOCK_STAGES := [["sweep", 0.0, 0.8, 4.2], ["lost", 7.0, 0.8, 6.6], ["cyan", 14.6, 0.8, 8.2], ["", 26.0, 0.0, 0.0]]
var _dlk := {}
var _dlk0 := {}

func _demo_lockon() -> void:
	player.boost_in = false
	player.drift = false
	player.speed_cap = 55.0 * K
	var cur := ""
	var t0 := 0.0
	var hold := Vector2.ZERO
	for st in LOCK_STAGES:
		if _demo_t >= float(st[1]):
			cur = st[0]
			t0 = float(st[1])
			hold = Vector2(st[2], st[3])
	var lt := _demo_t - t0
	if cur != _demo_phase:
		_demo_phase = cur
		enemies.clear()
		projectiles.clear()
		lock.reset()
		lock_hold = false
		if cur == "":
			return
		player.position = _dlk0.pos
		player.yaw = _dlk0.yaw
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		laser_charge = 1.0
		cyan_laser = cur == "cyan"
		var f := player.forward()
		var r := player.right()
		var o := player.position
		_dlk = {"o": o, "f": f, "r": r}
		match cur:
			"sweep":                       # an arc 480 m out, -30 .. +30 deg (5000 hp: the guns cannot take them, the laser can)
				for k in 8:
					var a := deg_to_rad(-30.0 + 60.0 * k / 7.0)
					_demo_target("drone", o + (f * cos(a) + r * sin(a)) * 480.0 + Vector3.UP * (10.0 * sin(k * 1.3)), true, 5000.0)
			"lost":
				for k in 6:
					var a2 := deg_to_rad(-28.0 + 56.0 * k / 5.0)
					_demo_target("drone", o + (f * cos(a2) + r * sin(a2)) * 520.0, true, 5000.0)
			"cyan":                        # everywhere: wide, high and low
				for k in 14:
					var a3 := deg_to_rad(-55.0 + 110.0 * k / 13.0)
					var up := 45.0 * sin(k * 1.9)
					_demo_target("drone" if k % 3 else "fighter", o + (f * cos(a3) + r * sin(a3)) * (430.0 + 80.0 * (k % 3)) + Vector3.UP * up, true, 5000.0)
	if cur == "":
		return
	lock_hold = lt >= hold.x and lt < hold.y
	# the nose sweeps along the arc: left -> right (cyan: left -> right -> back, high and low)
	var o2: Vector3 = _dlk.o
	var f2: Vector3 = _dlk.f
	var r2: Vector3 = _dlk.r
	var u := clampf((lt - 0.6) / 3.4, 0.0, 1.0)
	var ang := deg_to_rad(-38.0 + 76.0 * u)
	var hgt := 0.0
	if cur == "lost":
		ang = deg_to_rad(-34.0 + 50.0 * clampf((lt - 0.6) / 6.0, 0.0, 1.0))
	elif cur == "cyan":
		var w := clampf((lt - 0.6) / 7.0, 0.0, 1.0)
		ang = deg_to_rad(-62.0 + 124.0 * w)
		hgt = 50.0 * sin(w * TAU * 1.5)
	var aimp := o2 + (f2 * cos(ang) + r2 * sin(ang)) * 480.0 + Vector3.UP * hgt
	var stv := player.steer_to(aimp, 2.6)
	player.turn = stv.x
	player.pitch_in = stv.y

const CARD_STAGES := [["gatling", 0.0], ["slug", 5.5], ["rockets", 11.0], ["lance", 16.5], ["flare", 22.0], ["sling", 28.5], ["", 33.0]]
func _demo_cards() -> void:
	player.turn = 0.0
	player.pitch_in = clampf((170.0 - player.position.y) * 0.02, -0.25, 0.25)
	player.boost_in = false
	player.drift = false
	player.speed_cap = 60.0 * K
	var cur := ""
	var t0 := 0.0
	for st in CARD_STAGES:
		if _demo_t >= float(st[1]):
			cur = st[0]
			t0 = float(st[1])
	var lt := _demo_t - t0
	if cur != _demo_phase:
		_demo_phase = cur
		enemies.clear()
		projectiles.clear()
		cards = {}
		if cur == "":
			return
		give_card(cur)
		_show_msg(String(DfCards.CARDS[cur].name), 2.2, String(DfCards.CARDS[cur].fx))
		player.position = DfWorld.wk(Vector3(-200, 170, 600))            # every stage from the start point (35 s straight hit the wall)
		player.yaw = 0.0
		player.vel = player.forward() * player.speed
		_update_camera(0.0)
		var f := player.forward()
		var r := player.right()
		var base := player.position + Vector3.DOWN * 4.0
		match cur:
			"gatling":
				for k in 5:
					_demo_target("drone", base + f * (330.0 + 90.0 * k) + r * (k - 2) * 26.0, true)
			"slug":
				for k in 7:
					_demo_target("drone", base + f * 380.0 + r * rng.randf_range(-35, 35) + Vector3(0, rng.randf_range(-15, 15), 0) + f * rng.randf_range(-30, 30), true)
			"rockets":
				for k in 3:
					_demo_target("fighter", base + f * 420.0 + r * (k - 1) * 120.0 + Vector3.UP * (k % 2) * 30.0, true, 5000.0)
			"lance":
				for k in 4:
					_demo_target("fighter", base + f * (260.0 + 150.0 * k) + r * sin(k * 1.7) * 6.0, true, 5000.0)
			"flare":                                   # they come at you from ahead: the "?" stays on screen
				for k in 3:
					_demo_target("fighter", player.position + f * 650.0 + r * (k - 1) * 70.0 + Vector3.UP * 15.0, false, 5000.0)
	match cur:
		"rockets", "lance":
			if lt < 1.4:
				laser_charge = 1.0
			if lt > 1.4 and lt < 1.5:
				controls.laser_queued = true
		"flare":
			if lt > 1.2 and lt < 1.3:
				player.roll_in = 1
		"sling":
			if lt > 1.0 and lt < 1.1:
				player.speed_cap = INF
				player.roll_in = 1
			if lt > 1.0:
				player.speed_cap = INF

func _demo_target(kind: String, pos: Vector3, frozen: bool, hp := -1.0) -> void:
	var e := DfPlane.new()
	var to := player.position - pos
	e.setup(kind, pos, atan2(-to.x, -to.z))
	if hp > 0.0:
		e.hp = hp
		e.max_hp = hp
	if frozen:
		e.set_meta2("frozen", true)
	enemies.append(e)

func _demo_inputs(dt: float) -> void:
	if demo == "lockon":
		_demo_t += dt
		_demo_lockon()
		return
	if demo == "fog":
		_demo_t += dt
		_demo_fog()
		return
	if demo == "beach":
		_demo_t += dt
		_demo_beach()
		return
	if demo == "rings":
		_demo_t += dt
		_demo_rings(dt)
		return
	if demo == "boss" or demo == "bossko":
		_demo_t += dt
		_demo_boss(dt)
		return
	if demo == "asteroid":
		_demo_t += dt
		var isl: Vector3 = world.islands[0].pos
		player.boost_in = false
		player.drift = false
		player.speed_cap = 62.0 * K if weather.asteroid_active else INF    # slow, so the impact is still ahead of us
		if weather.asteroid_active:   # watch the rock all the way down (its path ends on the island)
			var st := player.steer_to(weather.asteroid_position(), 1.8)
			player.turn = st.x
			player.pitch_in = clampf(st.y, -0.3, 0.6) if player.position.y < 240.0 else minf(st.y, -0.1)
		elif _demo_t < ASTEROID_WARN + 1.5:
			var si2 := player.steer_to(isl + Vector3(0.0, 150.0, 0.0), 1.5)
			player.turn = si2.x
			player.pitch_in = clampf((150.0 - player.position.y) * 0.02, -0.25, 0.25)
		else:                          # then a wide drift turn round the crater
			player.turn = 0.55
			player.drift = _demo_t > ASTEROID_WARN + 2.0 and _demo_t < ASTEROID_WARN + 4.0
			player.pitch_in = clampf((170.0 - player.position.y) * 0.02, -0.25, 0.25)
		return
	if demo == "cards":
		_demo_t += dt
		_demo_cards()
		return
	if demo == "rainbow":                # sealed with 6/8 lit; the last base + portal fall; it opens; fly in
		_demo_t += dt
		player.boost_in = false
		player.drift = false
		player.speed_cap = 55.0 * K
		if _demo_t > 2.5 and not bases_down.has(3):
			_take_base(3)
		if _demo_t > 4.5 and not portals_done.has(3):
			_clear_portal(3)
		var rs := player.steer_to(rainbow_center(), 1.6)
		player.turn = rs.x
		player.pitch_in = rs.y
		return
	if demo == "pilot":
		_demo_t += dt
		player.turn = 0.0
		player.pitch_in = 0.0
		player.boost_in = false
		laser_charge = clampf(fmod(_demo_t, 6.0) / 3.0, 0.0, 1.0)      # draw the blade, then 3 s ready
		var steps := ["idle", "radio", "hit_r", "hit_l", "grin", "shock", "hurt1", "hurt2", "hurt3"]
		var i := mini(int(_demo_t / 1.6), steps.size() - 1)
		if steps[i] != _demo_phase:
			_demo_phase = steps[i]
			match _demo_phase:
				"radio": Game.radio_say("Incoming from command. Glove to the ear.")
				"hit_r": _pilot_hit_t = 1.4; _pilot_hit_side = 1.0
				"hit_l": _pilot_hit_t = 1.4; _pilot_hit_side = -1.0
				"grin": _pilot_kill_t = 1.4
				"shock": _pilot_shock_t = 1.4
				"hurt1": player.hp = 70.0
				"hurt2": player.hp = 45.0
				"hurt3": player.hp = 20.0
		return
	if demo == "dragon":
		_demo_t += dt
		player.boost_in = false
		player.speed_cap = 75.0 * K
		if drg != null and dragon != null:
			var near := drg.band_pos(DfDragon.BANDS - 1) + Vector3.UP * 60.0      # shadow its tail, stay off the head's line
			if drg.laser != "idle":                                   # the laser: break off its line
				near = player.position + drg.beam_dir.cross(Vector3.UP).normalized() * 400.0 + Vector3.UP * 40.0
			var std := player.steer_to(near, 1.6)
			player.turn = std.x
			player.pitch_in = std.y
			if _demo_t > 1.0 and _demo_t < 1.05:
				drg.laser_t = 0.0                                  # show the big green laser early
			if _demo_t > 6.0 and int(_demo_t * 10.0) % 5 == 0:
				var bk := drg.nearest_band(player.position)
				if bk >= 0:
					_dragon_hit_band(bk, 12.0)
				elif _demo_t > 16.0:
					dragon.damage(99999.0)
					_kill_enemy(dragon, "player")
		return
	if demo == "mill":
		_demo_t += dt
		player.boost_in = false
		player.speed_cap = 75.0 * K
		var fpp: Vector3 = world.fortress.pos
		var aimm := fpp + Vector3.UP * 140.0
		if Vector2(player.position.x - fpp.x, player.position.z - fpp.z).length() < 420.0:
			aimm = player.position + player.forward() * 400.0 + Vector3.UP * 30.0    # fly past, then come round
		var stm := player.steer_to(aimm, 1.8)
		player.turn = stm.x
		player.pitch_in = stm.y
		if mill != null and mill.alive:
			if _demo_t > 3.0 and int(_demo_t * 10.0) % 4 == 0:
				var sk := _mill_nearest_sail(player.position)
				if sk >= 0:
					_mill_hit_sail(sk, 9.0)
				elif _demo_t > 12.0:
					mill.damage(99999.0)
					_kill_enemy(mill, "player")
			if _demo_t > 2.0 and _demo_t < 2.1:
				mill_st.gust_t = 0.0
		return
	if demo == "allies":
		_demo_t += dt
		player.boost_in = false
		player.speed_cap = 90.0 * K
		var cz := Vector3(0, 150, -100)
		var sa := player.steer_to(cz + Vector3(cos(_demo_t * 0.3), 0, sin(_demo_t * 0.3)) * 500.0, 1.6)
		player.turn = sa.x
		player.pitch_in = sa.y
		return
	if demo == "ace":
		_demo_t += dt
		player.boost_in = _demo_t < 5.0
		if not enemies.is_empty():
			var at2 := player.steer_to(enemies[0].position, 2.2)
			player.turn = at2.x
			player.pitch_in = at2.y
			if _demo_t > 6.5 and enemies[0].alive:
				enemies[0].damage(99999.0)
				_kill_enemy(enemies[0], "player")
		return
	if demo == "rail":
		_demo_t += dt
		player.boost_in = false
		player.speed_cap = 70.0 * K
		if not rail_on and rail_result == "":
			var pa: Vector3 = gate_center()                                  # fly at the hex gate
			var str2 := player.steer_to(pa, 2.2)
			player.turn = str2.x
			player.pitch_in = str2.y
		elif rail_on and seg != null and seg.zone == DfSegment.WARP:      # the warp: steer for the next gate's gap
			var ng: Dictionary = {}
			for g in seg.wgates:
				if float(g.s) > rail_s + 5.0:
					ng = g
					break
			var want_off := Vector2.ZERO
			for o in seg.orbs:                                          # the next orb (cyan first)
				if not o.got and float(o.s) > rail_s + 20.0 and float(o.s) < rail_s + 900.0:
					want_off = Vector2(o.x, o.y)
					break
			player.boost_in = warp_gauge > 0.3 or dash_on
			if not ng.is_empty() and float(ng.s) - rail_s < 600.0:
				var gt: float = (float(ng.s) - rail_s) / rail_speed()
				var ga: float = float(ng.a0) + float(ng.spin) * (seg.t + gt)
				want_off = (Vector2(cos(ga), sin(ga)) * 42.0).clamp(-RAIL_BOX, RAIL_BOX)
			var dv := (want_off - rail_off) / 25.0
			player.turn = clampf(dv.x, -1.0, 1.0)
			player.pitch_in = clampf(dv.y, -1.0, 1.0)
		elif not rail_on:                                                # back out: fly level
			player.turn = 0.0
			player.pitch_in = clampf(-player.pitch * 2.0, -1.0, 1.0)
		elif rail_on:                                                    # weave a little on the rail
			player.turn = sin(_demo_t * 0.9) * 0.6
			player.pitch_in = sin(_demo_t * 0.6) * 0.4
		return
	if demo == "sky":
		_demo_t += dt
		player.boost_in = false
		player.speed_cap = 70.0 * K
		var pi2: Dictionary = world.portal_isle
		var aims: Vector3 = pi2.pos + Vector3.UP * 40.0 if _demo_t < 6.0 else player.position + player.forward() * 300.0 + Vector3.DOWN * 20.0
		aims.y = maxf(aims.y, float(pi2.pos.y) - float(pi2.depth) - 30.0)
		var sts := player.steer_to(aims, 1.6)
		player.turn = sts.x
		player.pitch_in = sts.y
		return
	if demo == "queen_attack":
		_demo_t += dt
		player.boost_in = false
		player.drift = false
		player.speed_cap = 60.0 * K
		if queen == null and not queen_done:
			_queen_hatch()
			queen_st.phase = "dormant"                      # skip the rise: she is up, then spots you
			queen.position = Vector3(world.mound.pos.x, QUEEN_ALT, world.mound.pos.z)
		var aimq: Vector3 = world.mound.pos
		aimq.y = QUEEN_ALT + QUEEN_BOB + QUEEN_BEAM_H + 25.0
		var stq := player.steer_to(aimq, 2.0)
		player.turn = stq.x
		player.pitch_in = stq.y
		return
	if demo == "queen":
		_demo_t += dt
		player.boost_in = false
		player.drift = false
		player.speed_cap = 120.0 * K
		if _demo_t > 1.0 and queen == null and not queen_done:
			_queen_hatch()
		# flybys: dive at her (above beam height), pass over, turn back at 900 m
		var mp2: Vector3 = world.mound.pos
		var flat := Vector3(player.position.x - mp2.x, 0.0, player.position.z - mp2.z)
		if flat.length() > 900.0:
			_demo_phase = "in"
		elif flat.length() < 120.0:
			_demo_phase = "out"
		var aim := mp2 if _demo_phase != "out" else player.position + player.forward() * 400.0
		aim.y = QUEEN_ALT + QUEEN_BOB + 70.0
		var st := player.steer_to(aim, 2.0)
		player.turn = st.x
		player.pitch_in = st.y
		return
	if demo == "koi":
		_demo_t += dt
		player.turn = 0.0
		player.drift = false
		player.boost_in = false
		player.pitch_in = clampf((0.3 - player.pitch) * 3.0, -1.0, 1.0)
		if _demo_t > 2.6 and _demo_phase == "watch":
			_demo_phase = "boom"
			var f: Dictionary = render.koi.fish[0]
			var hp := render.koi.spine(f, 0.0)[3]
			fx.laser_explosion(hp + Vector3(30.0, -40.0, 20.0))
			Sfx.play("explosion_big", -5.0, 0.0)
			demo_log.append("boom at %.1f s, koi %s" % [_demo_t, String(f.pal.name)])
		return
	if demo == "loop":
		_demo_t += dt
		_demo_loop(dt)
		return
	if demo == "volcano":
		_demo_t += dt
		player.pitch_in = clampf((100.0 - player.position.y) * 0.04, -0.5, 0.5)
		player.drift = false
		player.boost_in = false
		player.turn = 0.0
		_demo_volcano(dt)
		return
	_demo_t += dt
	player.pitch_in = clampf((95.0 - player.position.y) * 0.04, -0.5, 0.5)
	player.drift = false
	player.boost_in = false
	player.turn = 0.0
	if enemies.is_empty():
		player.boost_in = _demo_t < 99.0
		return
	var k: DfPlane = enemies[0]
	var d := k.position.distance_to(player.position)
	var ang := player.angle_to_point(k.position)
	match _demo_phase:
		"approach":
			player.boost_in = true          # boost 1 flames toward it
			if d < 260.0:
				_demo_phase = "dodge"
				demo_log.append("dodge at %.2f s, %.0f m" % [_demo_t, d])
		"dodge":
			player.drift = true
			player.turn = -1.0
			var to_k := k.position - player.position
			if to_k.dot(player.forward()) < 0.0 and d > 120.0:
				_demo_phase = "swing"
				demo_log.append("passed at %.2f s, %.0f m" % [_demo_t, d])
		"swing":
			player.drift = true
			player.turn = -1.0
			if ang < LASER_CONE * 0.8 and laser_ready():
				_demo_phase = "fire"
		"fire":
			player.turn = 0.0
			controls.laser_queued = true
			demo_log.append("fire at %.2f s, %.0f m" % [_demo_t, d])
			_demo_phase = "after"
		"after":
			player.boost_in = true

func _read_inputs() -> void:
	var kt := 0.0
	var kp := 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kt += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kt -= 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kp += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kp -= 1.0
	# a game pad (DfShell bindings): left stick steers, RT boost, LT drift, LB / RB roll, A laser
	var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var jy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(jx) > PAD_DEAD:
		kt += (jx - signf(jx) * PAD_DEAD) / (1.0 - PAD_DEAD)
	if absf(jy) > PAD_DEAD:
		kp -= (jy - signf(jy) * PAD_DEAD) / (1.0 - PAD_DEAD)     # stick up = climb (like the touch stick)
	if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT):
		kt -= 1.0
	if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT):
		kt += 1.0
	if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP):
		kp += 1.0
	if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN):
		kp -= 1.0
	player.turn = clampf(controls.turn + kt, -1.0, 1.0)
	var pin := clampf(controls.pitch + kp, -1.0, 1.0)
	player.pitch_in = -pin if bool(Game.dset("invert")) else pin      # SETTINGS: invert pitch
	# barrel roll: Q / E, or double-tap the stick (rolls toward the side you steer); pad LB / RB
	var rk := (1 if Input.is_key_pressed(KEY_E) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER) else 0) \
		- (1 if Input.is_key_pressed(KEY_Q) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER) else 0)
	if rk != 0 and _roll_key_was == 0:
		player.roll_in = rk
	_roll_key_was = rk
	if controls.roll_queued:
		controls.roll_queued = false
		player.roll_in = -1 if player.turn < -0.15 else 1
		controls.spin_lit = 0.25
	controls.spin_lit = maxf(0.0, controls.spin_lit - get_process_delta_time())
	player.boost_in = controls.boost or Input.is_key_pressed(KEY_SHIFT) or force_boost or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.4
	player.drift = controls.drift or Input.is_key_pressed(KEY_SPACE) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.4

## Test / demo pilot: chase the nearest target, avoid terrain, use boost, drift, bombs.
func _autopilot() -> void:
	var target := Vector3.ZERO
	var best := INF
	var is_ship := false
	for e in enemies:
		var d: float = e.position.distance_to(player.position)
		if d < best:
			best = d
			target = e.position + e.vel * 0.4
			is_ship = false
	for s in ships:
		if s.alive and not s.get("fixed", false):        # the test pilot fights the wave, not the zones' turrets
			var d: float = s.pos.distance_to(player.position) * 1.3
			if d < best:
				best = d
				target = s.pos + Vector3.UP * 40.0
				is_ship = true
	if best == INF:
		target = Vector3(0, 110, 0)
	if DfWorld.zone_of(player.position) != 0:      # the test pilot defends the home zone (it died in the hive)
		target = Vector3(0, 120, -150)
	var st := player.steer_to(target, 2.0)
	player.turn = st.x
	player.pitch_in = clampf(st.y, -0.28, 0.28) if absf(st.y) < 0.9 else st.y   # gentle: keeps ASSIST on
	var climb := player.steer_to(player.position + Vector3(player.forward().x, 0.0, player.forward().z).normalized() * 200.0 + Vector3.UP * 120.0, 2.5)
	for ahead in [60.0, 150.0, 260.0]:
		var p: Vector3 = player.position + player.forward() * ahead
		if p.y < world.ground_y(p) + 30.0:
			player.pitch_in = climb.y
			player.turn = climb.x
			break
	if player.position.y < 35.0:
		player.pitch_in = climb.y
	var l := player.basis.inverse() * (target - player.position)
	player.drift = absf(atan2(l.x, -l.z)) > 1.2
	player.boost_in = player.boost > 55.0 and best > 450.0
	if laser_ready() and laser_target != null:
		controls.laser_queued = true
	if is_ship:
		for s in ships:
			if s.alive and Vector2(s.pos.x - player.position.x, s.pos.z - player.position.z).length() < 90.0:
				controls.bomb_queued = true
	if weather.asteroid_active:
		var a := weather.asteroid_target
		if Vector2(a.x - player.position.x, a.z - player.position.z).length() < ASTEROID_RADIUS + 120.0:
			var away := player.position + (player.position - a) * Vector3(1, 0, 1)
			player.turn = player.steer_to(away).x
			player.boost_in = true

func _gun_target() -> Variant:
	var best: Variant = null
	var best_a := GUN_CONE
	for e in enemies:
		if not e.alive:
			continue
		var d: float = e.position.distance_to(player.position)
		if d > GUN_RANGE:
			continue
		if e.kind == "dragon":        # aim at a live band, or the head once they are down
			var dpts: Array = []
			for k in DfDragon.BANDS:
				if float(drg.bands[k]) > 0.0:
					dpts.append(drg.band_pos(k))
			if dpts.is_empty():
				dpts.append(e.position)
			for dp in dpts:
				var da := player.angle_to_point(dp)
				if da < best_a:
					best_a = da
					best = {"pos": dp, "vel": Vector3.ZERO}
			continue
		if e.kind == "millstone":     # aim at a live sail hub, or the core once they are down
			var mpts: Array = []
			for k in 4:
				if float(mill_st.sails[k]) > 0.0:
					mpts.append(mill_hub(k))
			if mpts.is_empty():
				mpts.append(e.position)
			for mp in mpts:
				var ma := player.angle_to_point(mp)
				if ma < best_a:
					best_a = ma
					best = {"pos": mp, "vel": Vector3.ZERO}
			continue
		if e.kind == "boss":          # aim at the point nearest your nose: a live rotor or the hull
			var pts: Array = [e.hit_center()]
			for k in 4:
				if float(boss_st.rotors[k]) > 0.0:
					pts.append(boss_hub(k))
			for pt in pts:
				var ap := player.angle_to_point(pt)
				if ap < best_a:
					best_a = ap
					best = {"pos": pt, "vel": e.vel}
			continue
		var a := player.angle_to_point(e.position)
		if a < best_a:
			best_a = a
			best = {"pos": e.position, "vel": e.vel}
	for s in ships:
		if not s.alive:
			continue
		var d: float = s.pos.distance_to(player.position)
		if d > GUN_RANGE:
			continue
		var a := player.angle_to_point(s.pos)
		if a < best_a:
			best_a = a
			best = {"pos": s.pos + Vector3.UP * 2.0, "vel": Vector3.ZERO}
	return best

## Your guns (auto-aim): the GUN card changes the cadence.
func _guns_step(dt: float) -> void:
	_fire_cd -= dt
	_target_lock = _gun_target()
	var gun_iv := FIRE_INTERVAL
	if has_card("gatling"):               # BURST GATLING: double rate for GAT_ON s, then cool
		gun_iv = DfCards.GAT_INTERVAL
		if _gat_cool > 0.0:
			_gat_cool -= dt
		elif _target_lock != null:
			_gat_heat += dt
			if _gat_heat >= DfCards.GAT_ON:
				_gat_heat = 0.0
				_gat_cool = DfCards.GAT_OFF
		else:
			_gat_heat = maxf(0.0, _gat_heat - dt)
	elif has_card("slug"):
		gun_iv = DfCards.SLUG_EVERY
	if has_card("gatling"):               # can fire 2 rounds in one frame: keep the leftover time
		while _target_lock != null and _fire_cd <= 0.0 and _gat_cool <= 0.0:
			_fire_cd += gun_iv
			_fire_player(_target_lock)
		_fire_cd = maxf(_fire_cd, -gun_iv)    # no banked rounds while you have no target
	elif _target_lock != null and _fire_cd <= 0.0:
		_fire_cd = gun_iv
		_fire_player(_target_lock)

func _fire_player(t: Dictionary) -> void:
	var kind := "bullet"
	var spd := BULLET_SPEED
	var dmg := BULLET_DMG
	var life := BULLET_LIFE
	var spread := 0.6
	if has_card("gatling"):
		dmg = DfCards.GAT_DMG
		spread = 1.4
		Sfx.play("gun", -12.0, 0.15)
	elif has_card("slug"):
		kind = "slug"
		spd = DfCards.SLUG_SPEED * DfPlane.SPEED_K
		dmg = DfCards.SLUG_DMG
		life = DfCards.SLUG_LIFE
		spread = 0.3
		Sfx.play("bomb_drop", -8.0, 0.1)
	else:
		Sfx.play("gun", -10.0, 0.1)
	var muzzle := player.position + player.forward() * 6.0
	var tp: Vector3 = t.pos
	var lead_t := tp.distance_to(muzzle) / spd
	var aim: Vector3 = tp + (t.vel as Vector3) * lead_t
	var dir := (aim - muzzle).normalized()
	dir = dir.rotated(Vector3.UP, deg_to_rad(rng.randf_range(-spread, spread)))
	projectiles.append({"p": muzzle, "v": dir * spd, "life": life, "kind": kind, "dmg": dmg})
	muzzle_t = 0.05

# =====================================================================
# Big laser
# =====================================================================
func laser_ready() -> bool:
	return laser_charge >= 1.0

func target_pos(t: Variant) -> Vector3:
	if t == null:
		return Vector3.ZERO
	if t.has("e"):
		return (t.e as DfPlane).position
	return t.s.pos + Vector3.UP * 3.0

func _target_alive(t: Variant) -> bool:
	if t == null:
		return false
	return (t.e as DfPlane).alive if t.has("e") else bool(t.s.alive)

func _find_laser_target() -> Variant:
	var best: Variant = null
	var best_a := LASER_CONE
	for e in enemies:
		if e.alive and e.position.distance_to(player.position) < LASER_RANGE:
			var a := player.angle_to_point(e.position)
			if a < best_a:
				best_a = a
				best = {"e": e}
	for sh in ships:
		if sh.alive and sh.pos.distance_to(player.position) < LASER_RANGE:
			var a := player.angle_to_point(sh.pos)
			if a < best_a * 0.9:     # jets first
				best_a = a
				best = {"s": sh}
	return best

func _laser_step(dt: float) -> void:
	var was_ready := laser_charge >= 1.0
	laser_charge = minf(1.0, laser_charge + dt / laser_charge_time())
	if laser_charge >= 1.0 and not was_ready:
		Sfx.play("laser_charge", -6.0, 0.0)
	laser_target = _find_laser_target()
	chain_preview = _chain_from(laser_target) if cyan_laser and laser_target != null else []
	controls.laser_cyan = cyan_laser
	controls.laser_charge = laser_charge
	controls.laser_locked = laser_target != null or lock.on
	controls.laser_sweep = lock.locks.size() if lock.on else -1
	controls.queue_redraw()
	var key := Input.is_key_pressed(KEY_L) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)   # not E: E is SPIN (it was both)
	# LOCK-ON SWEEP (docs/lock-on.md): HOLD the laser = sweep and lock, LET GO = the chain. A plain
	# tap (laser_queued with no hold: the autopilot, demos, tests) still fires one shot at once.
	var held: bool = key or controls.laser_held or lock_hold
	var sweep_card := not cyan_laser and (has_card("rockets") or has_card("lance"))   # these cards fire on the press
	if lock.on:
		_lock_sweep_step(dt)
		if lock.on and not held:
			_lock_release()
	elif held and not _lock_held_was and laser_ready() and not sweep_card:
		_lock_start()
	elif (controls.laser_queued or (held and not _lock_held_was)) and laser_ready() and (laser_target != null or (has_card("lance") and not cyan_laser)):
		fire_laser()
	_lock_held_was = held
	lock.tick_fizzle(dt)
	if lance_t > 0.0:
		lance_t = maxf(0.0, lance_t - dt)
		_lance_step()
	controls.laser_queued = false
	_laser_key_was = key
	var keep: Array = []
	for b in lasers:
		b.t += dt
		if _target_alive(b.target):
			b.end = target_pos(b.target)
		if not b.hit and b.t >= LASER_TRAVEL and b.has("lockchain"):
			# LOCK-ON CHAIN (T: "It shouldn't shoot many it should chain"): the beam hits lock 1, then
			# the chain hops lock to lock in number order (_chain_step)
			b.hit = true
			var lcy: bool = b.get("cyan", false)
			_shake = maxf(_shake, 0.9 if lcy else 0.7)
			if _target_alive(b.target):
				if lcy:
					_cyan_hit(b.target)
				else:
					fx.laser_explosion(b.end)
					Sfx.play("explosion_big", -5.0, 0.05)
					_laser_hit(b.target)
			score += lock.hit_score()
			_lock_drop(b.target)
			_chain = {"list": b.lockchain, "i": 1, "t": 0.0, "last": b.end, "hits": 1, "lock": true, "red": not lcy}
			if b.lockchain.size() <= 1:
				_chain_step(0.0)               # nothing to hop: end it now
		if not b.hit and b.t >= LASER_TRAVEL and b.get("cyan", false):
			b.hit = true
			_shake = maxf(_shake, 0.9)
			if _target_alive(b.target):
				_cyan_hit(b.target)
			_chain = {"list": b.chain, "i": 1, "t": 0.0, "last": b.end, "hits": 1}
		if not b.hit and b.t >= LASER_TRAVEL:
			b.hit = true
			fx.laser_explosion(b.end)
			Sfx.play("explosion_big", -5.0, 0.05)
			_shake = maxf(_shake, 0.7)
			_laser_hit(b.target)
		if b.t < LASER_TRAVEL + LASER_LINGER:
			keep.append(b)
	lasers = keep
	_chain_step(dt)

## The super laser's hit on one target (also SWARM ROCKETS and the LANCE: k scales boss / ship
## damage; a normal enemy always dies).
func _laser_hit(t: Variant, km := 1.0) -> void:
	if _target_alive(t):
		if t.has("e"):
			var e: DfPlane = t.e
			e.last_hit_by_player = 0.0
			if e.kind == "boss":          # the laser also cooks the rotor nearest you
				var ri := -1
				var rd := INF
				for k in 4:
					if float(boss_st.rotors[k]) > 0.0 and boss_hub(k).distance_to(player.position) < rd:
						rd = boss_hub(k).distance_to(player.position)
						ri = k
				if ri >= 0:
					boss_st.rotors[ri] = float(boss_st.rotors[ri]) - LASER_ROTOR_DMG * km
					if float(boss_st.rotors[ri]) <= 0.0:
						_rotor_down(e, ri)
			if boss == null and e.kind == "boss":
				pass                          # the rotor blast finished it
			elif e.kind == "millstone":
				if mill_sails_up() > 0:
					_mill_hit_sail(_mill_nearest_sail(player.position), LASER_BOSS_DMG * km * 0.6)
				elif e.damage(LASER_BOSS_DMG * km):
					_kill_enemy(e, "player")
			elif e.kind == "dragon":
				_dragon_take(e, LASER_BOSS_DMG * km, player.position)
			elif e.damage(LASER_BOSS_DMG * km if (e.kind == "boss" or e.kind == "queen") else 9999.0):
				if e.has_meta2("tut"):
					e.set_meta2("by_laser", true)            # training drones count laser kills only
				_kill_enemy(e, "player")
			elif e.kind == "boss":
				_check_phase2()
		else:
			_damage_ship(t.s, LASER_SHIP_DMG * km)

## LANCE: [start, end] of the straight beam (from the visor along your nose).
func lance_line() -> Array:
	var a := visor_pos()
	return [a, a + player.forward() * DfCards.LANCE_RANGE]

## Everything inside the beam takes one hit per shot (things that fly into it too).
func _lance_step() -> void:
	var ln := lance_line()
	var a: Vector3 = ln[0]
	var b: Vector3 = ln[1]
	for e in enemies.duplicate():
		if not e.alive:
			continue
		if e.kind == "dragon":                         # its bands are the targets
			for k in DfDragon.BANDS:
				var key := "band%d" % k
				if float(drg.bands[k]) > 0.0 and not _lance_hit.has(key) and _seg_hit(a, b, drg.band_pos(k), DfDragon.BAND_R + DfCards.LANCE_R):
					_lance_hit[key] = true
					_dragon_hit_band(k, LASER_BOSS_DMG * DfCards.LANCE_BOSS_K * 0.6)
					fx.laser_explosion(drg.band_pos(k))
			if drg.bands_up() > 0:
				continue
		var id: int = e.get_instance_id()
		if _lance_hit.has(id) or not _seg_hit(a, b, e.hit_center(), e.radius + DfCards.LANCE_R):
			continue
		_lance_hit[id] = true
		fx.laser_explosion(e.hit_center())
		_laser_hit({"e": e}, DfCards.LANCE_BOSS_K)
	for sh in ships:
		var sid := "s%d" % hash(sh.pos)
		if sh.alive and not _lance_hit.has(sid) and _seg_hit(a, b, sh.pos, 10.0 + DfCards.LANCE_R):
			_lance_hit[sid] = true
			_laser_hit({"s": sh}, DfCards.LANCE_BOSS_K)

## Up to n laser targets, nearest your nose first.
func _find_laser_targets(n: int) -> Array:
	var c: Array = []
	for e in enemies:
		if e.alive and e.position.distance_to(player.position) < LASER_RANGE:
			var ang := player.angle_to_point(e.position)
			if ang < LASER_CONE * 1.3:
				c.append([ang, {"e": e}])
	for sh in ships:
		if sh.alive and sh.pos.distance_to(player.position) < LASER_RANGE:
			var ang2 := player.angle_to_point(sh.pos)
			if ang2 < LASER_CONE * 1.3:
				c.append([ang2 * 1.1, {"s": sh}])
	c.sort_custom(func(x, y): return x[0] < y[0])
	var out: Array = []
	for it in c:
		if out.size() < n:
			out.append(it[1])
	return out

func _fire_rockets() -> void:
	Sfx.play("laser_fire", -4.0, 0.15)
	laser_charge = 0.0
	laser_burst_t = LASER_BURST
	_shake = maxf(_shake, 0.3)
	var tg := _find_laser_targets(DfCards.ROCKETS)
	if tg.is_empty() and laser_target != null:
		tg = [laser_target]
	var side := player.right()
	for k in DfCards.ROCKETS:
		var t: Variant = tg[k % tg.size()] if not tg.is_empty() else null
		var d := (player.forward() + side * (k - 1) * 0.55 + player.up() * 0.25).normalized()
		projectiles.append({"p": visor_pos() + side * (k - 1) * 3.0, "v": d * DfCards.ROCKET_SPEED * DfPlane.SPEED_K,
			"life": DfCards.ROCKET_LIFE, "kind": "rocket", "target": t, "dmg": 0.0, "trail": []})
	score += 25.0

func _fire_lance() -> void:
	Sfx.play("laser_fire", 2.0, 0.0)
	Sfx.play("thunder", -8.0, 0.0)
	laser_charge = 0.0
	laser_burst_t = DfCards.LANCE_T
	lance_t = DfCards.LANCE_T
	_lance_hit = {}
	_shake = maxf(_shake, 0.8)
	score += 25.0

## MAG SLUG: the slug bursts into seeking pellets.
func _slug_burst(p: Vector3, v: Vector3) -> Array:
	var out: Array = []
	var f := v.normalized()
	for k in DfCards.MAG_N:
		var r := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		out.append({"p": p, "v": (f * 0.5 + r).normalized() * DfCards.MAG_SPEED, "life": DfCards.MAG_LIFE, "kind": "mag", "dmg": DfCards.MAG_DMG})
	fx.puff(p, Color("8dffb6"), 2.0, 5.0, 0.25, Vector3.ZERO, 0.0, 30.0)
	Sfx.play("zap", -10.0, 0.2)
	return out

## Spin (barrel roll) cards: SLINGSHOT or FLARES (one SPIN slot).
func _on_spin() -> void:
	if has_card("sling"):
		player.roll_cd = DfCards.SLING_CD
		if not rail_on:
			player.drift_boost_t = DfCards.SLING_T
			Sfx.play("drift_boost", -6.0, 0.0)
	elif has_card("flare"):
		player.roll_cd = DfCards.FLARE_CD
		flare_t = DfCards.FLARE_T
		flare_pos = player.position - player.forward() * 10.0
		for k in 12:
			var r := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1), rng.randf_range(-1, 1)).normalized()
			fx.puff(flare_pos, Color("ffb347") if k % 2 else Color("fff1c2"), 1.6, 0.6, 1.3, player.vel * 0.25 + r * 30.0, 25.0, 8.0)
		Sfx.play("zap", -6.0, 0.1)

func fire_laser() -> void:
	if not cyan_laser and has_card("rockets"):
		_fire_rockets()
		return
	if not cyan_laser and has_card("lance"):
		_fire_lance()
		return
	Sfx.play("laser_fire", 0.0, 0.0)
	if demo != "":
		demo_log.append("laser fired %.2f s" % _demo_t)
	laser_charge = 0.0
	laser_burst_t = LASER_BURST
	_shake = maxf(_shake, 0.35)
	var beam := {"t": 0.0, "target": laser_target, "end": target_pos(laser_target), "hit": false,
		"curl": rng.randf_range(-1.0, 1.0)}
	laser_burst_cyan = cyan_laser
	if cyan_laser:
		beam.cyan = true
		beam.chain = _chain_from(laser_target)
		cyan_laser = false
		chain_preview = []
		Sfx.play("zap", -2.0, 0.0)
	lasers.append(beam)
	score += 25.0
	Game.say.emit("df_laser", 2)

# ---------------------------------------------------------------- LOCK-ON SWEEP (docs/lock-on.md)
func _lock_start() -> void:
	lock.start(cyan_laser)
	Sfx.play("laser_charge", -8.0, 0.0)
	if laser_target != null:                       # the old single-shot target locks at once: a tap = 1 shot
		lock.locks.append({"tg": laser_target, "age": 0.0, "n": 1, "fired": false})
		lock.cool = DfLockOn.LOCK_EVERY
		Sfx.play("tap", -4.0, 0.0)
	if demo != "":
		demo_log.append("sweep start %.2f s" % _demo_t)

## Live targets the beam can lock: [[target, pos, key]] (jets + ground units; allies are not in enemies).
func _lock_cands() -> Array:
	var out: Array = []
	for e in enemies:
		if e.alive:
			out.append([{"e": e}, e.position, _target_key({"e": e})])
	for sh in ships:
		if sh.alive:
			out.append([{"s": sh}, sh.pos, _target_key({"s": sh})])
	return out

func _lock_keys() -> Array:
	var ks: Array = []
	for l in lock.locks:
		ks.append(_target_key(l.tg))
	return ks

func _lock_sweep_step(dt: float) -> void:
	# a lock whose target died before the chain drops out
	var live: Array = []
	for l in lock.locks:
		if _target_alive(l.tg):
			live.append(l)
	lock.locks = live
	var was_warn := lock.warning()
	var got: Variant = lock.step(dt, visor_pos(), player.forward(), _lock_cands(), _lock_keys())
	if got != null:
		Sfx.play("tap", -4.0 + minf(6.0, lock.locks.size() * 0.5), 0.0)
	if lock.warning() and not was_warn:
		Sfx.play("warning", -8.0, 0.0)
	if not lock.on:                                 # the hold ran out: every lock clears (T: "dying off")
		Sfx.play("zap", -6.0, 0.0)
		_show_msg("LOCK LOST", 1.0, "let go sooner")
		if demo != "":
			demo_log.append("sweep fizzled %.2f s" % _demo_t)

## Let go: ONE beam to lock 1; when it lands, the chain hops the rest in number order.
func _lock_release() -> void:
	var list := lock.release()
	if list.is_empty():
		return                                      # nothing locked: the charge stays
	var first: Variant = list[0]
	if not _target_alive(first):                   # lock 1 died: start from the first live one
		while not list.is_empty() and not _target_alive(list[0]):
			_lock_drop(list[0])
			list.pop_front()
		if list.is_empty():
			return
		first = list[0]
	laser_charge = 0.0
	laser_burst_t = LASER_BURST
	laser_burst_cyan = lock.chain_cyan
	_shake = maxf(_shake, 0.35)
	Sfx.play("laser_fire", 0.0, 0.0)
	var beam := {"t": 0.0, "target": first, "end": target_pos(first), "hit": false, "curl": rng.randf_range(-1.0, 1.0), "lockchain": list}
	if lock.chain_cyan:
		beam.cyan = true
		cyan_laser = false
		chain_preview = []
		Sfx.play("zap", -2.0, 0.0)
	lasers.append(beam)
	Game.say.emit("df_laser", 2)
	if demo != "":
		demo_log.append("chain of %d at %.2f s" % [list.size(), _demo_t])

func _lock_drop(tg: Variant) -> void:
	var k: Variant = _target_key(tg)
	var keep: Array = []
	for l in lock.locks:
		if _target_key(l.tg) != k:
			keep.append(l)
	lock.locks = keep

func visor_pos() -> Vector3:
	return player.position + player.forward() * VISOR_FWD + player.up() * 0.6

## Beam path: leaves the cyclops visor going forward, then bends into the target (cubic bezier).
func laser_point(b: Dictionary, u: float) -> Vector3:
	var p0 := visor_pos()
	var f := player.forward()
	var side := f.cross(Vector3.UP).normalized()
	var p1 := p0 + f * 140.0 + Vector3.UP * 35.0 + side * 60.0 * float(b.curl)
	var p3: Vector3 = b.end
	var p2 := p3 + (p0 - p3) * 0.25 + Vector3.UP * 45.0 - side * 30.0 * float(b.curl)
	var v := 1.0 - u
	return p0 * v * v * v + p1 * 3.0 * v * v * u + p2 * 3.0 * v * u * u + p3 * u * u * u

## Ring launch: aim at where the next ring will be when you get there, and throw the jet
## at it (DfPlane.launch: straight line, >= 210 m/s, the nose swings onto it). The last
## ring throws you straight ahead.
## T (option 3): keep the exact launches, make courses rarer in later waves. Seconds until
## the next course after one is cleared: 6 s in waves 1-3, then +7 s per wave, max 40 s.
static func course_gap(w: int) -> float:
	return DfRings.RESPAWN if w <= 3 else minf(40.0, DfRings.RESPAWN + (w - 3) * 7.0)

const HIGHWAY_LAUNCH := 1.0        # s at top speed toward the target zone after a highway course
func _ring_launch(done: bool) -> void:
	if done and rings.target != Vector3.INF:
		var hd := rings.target - player.position
		hd = Vector3(hd.x, 0.0, hd.z).normalized() + Vector3.UP * 0.05
		var top: float = DfPlane.BOOST_STAGE_SPEED[3]
		player.launch(safe_launch_dir(player.position, hd, top, HIGHWAY_LAUNCH), HIGHWAY_LAUNCH, top)
		player.drift_boost_t = maxf(player.drift_boost_t, HIGHWAY_LAUNCH)   # counts as top speed: flame, lines, then the boost hold
		Game.radio_say("HIGHWAY LAUNCH: next stop %s." % DfWorld.ZONE_NAMES[rings.target_zone])
		return
	if done or rings.next >= rings.rings.size():
		var f := player.forward()
		if f.y < 0.0:                # the last loop-wheel ring points down: throw ahead, not at the sea
			f = Vector3(f.x, 0.0, f.z) if Vector2(f.x, f.z).length() > 0.05 else rings.axis
		player.launch(safe_launch_dir(player.position, f, 230.0 * K, 0.3 / K), 0.3 / K, 230.0 * K)
		return
	var p: Vector3 = rings.rings[rings.next].pos
	for k in 3:                      # lead: predict the ring at arrival (3 passes converge)
		var tt: float = player.position.distance_to(p) / (210.0 * K)
		p = rings.pose(rings.next, rings.t + tt)[0]
	player.launch(safe_launch_dir(player.position, p - player.position, 210.0 * K, 0.55 / K), 0.55 / K, 210.0 * K)   # same throw length, faster
	Sfx.play("drift_boost", -6.0, 0.05)

## T: "stop it from aiming into the ground". A launch is a straight throw at >= 210 m/s; the
## jet needs about a second after it to pull out. Sample that whole line (launch + 1.2 s);
## while any point is closer than LAUNCH_CLEAR to the ground or a spire top, tip the aim up
## 5 degrees (max 16 steps = 80 degrees).
const LAUNCH_CLEAR := 35.0
func safe_launch_dir(from: Vector3, dir: Vector3, spd: float, time: float) -> Vector3:
	if dir.length() < 0.01:
		return dir
	var d := dir.normalized()
	var reach := spd * (time + 1.2 / K)
	for it in 16:
		var ok := true
		for k in range(1, 9):
			var q := from + d * reach * k / 8.0
			if q.y - world.ground_y(q) < LAUNCH_CLEAR:
				ok = false
				break
		if ok:
			return d
		var right := d.cross(Vector3.UP)
		if right.length() < 0.01:
			return Vector3.UP
		d = d.rotated(right.normalized(), deg_to_rad(5.0))
	return d

## Arena wall (slice 16t). T: "a transparent grid appears and limits movement without
## harming you ... it should glide against the wall". At the wall the jet is held inside,
## the part of its velocity into the wall is removed, and its nose turns along the wall: it
## slides, no damage, no speed loss. The grid shows within WALL_SHOW m (DfRender draws it).
const WALL_SHOW := 170.0
const WALL_TURN := 5.0             # rad/s: how fast the nose turns along the wall
const WALL_GAP := 40.0             # the jet stops this far inside the drawn grid (a camera ON the wall saw the grid edge-on)
var wall_near := 0.0               # 0..1 grid strength (1 = touching)
var wall_point := Vector3.ZERO     # nearest point on the nearest wall
var wall_n := Vector3.ZERO         # that wall's outward normal

func _glide_wall(dt: float) -> void:
	var p := player.position
	var l := DfWorld.to_local(p)                      # the diamond's walls, in its own frame
	var dists := [l.x - DfWorld.ARENA_MIN.x - WALL_GAP, DfWorld.ARENA_MAX.x - WALL_GAP - l.x, l.z - DfWorld.ARENA_MIN.y - WALL_GAP, DfWorld.ARENA_MAX.y - WALL_GAP - l.z]
	var ns := [DfWorld.dir_to_world(Vector3.LEFT), DfWorld.dir_to_world(Vector3.RIGHT), DfWorld.dir_to_world(Vector3.FORWARD), DfWorld.dir_to_world(Vector3.BACK)]
	var best := 0
	for i in 4:
		if dists[i] < dists[best]:
			best = i
	wall_n = ns[best]
	wall_near = clampf(1.0 - float(dists[best]) / WALL_SHOW, 0.0, 1.0)
	wall_point = p + wall_n * (float(dists[best]) + WALL_GAP)
	if DfWorld.inside(p, WALL_GAP):
		return
	player.position = DfWorld.clamp_inside(p, WALL_GAP)
	wall_near = 1.0
	for i in 4:                     # every wall you are past (a corner = 2)
		if float(dists[i]) < 0.0:
			var n: Vector3 = ns[i]
			var vn := player.vel.dot(n)
			if vn > 0.0:
				player.vel -= n * vn
			var f := player.forward()
			var fo := f.dot(n)
			if fo > 0.0:
				var along := f - n * fo
				if along.length() < 0.05:
					along = n.cross(Vector3.UP)          # nose straight at the wall: pick a side
				var tgt := Basis.looking_at(along.normalized(), Vector3.UP if absf(along.normalized().y) < 0.95 else player.up())
				player.basis = player.basis.slerp(tgt, clampf(WALL_TURN * dt, 0.0, 1.0)).orthonormalized()

# ---------------------------------------------------------------- cyan laser
func _supercharge() -> void:
	if demo == "":
		Game.radio_say("COURSE CLEAR. Laser supercharged: cyan chain ready.")
	cyan_laser = true
	laser_charge = 1.0
	score += 500.0
	_show_msg("COURSE CLEAR!", 2.2, "LASER SUPERCHARGED · CYAN CHAIN")
	Sfx.play("power_up", 0.0, 0.0)
	for k in 10:                     # a crackle of cyan flecks around the jet (a blast this close filled the screen)
		var off := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 0.8), rng.randf_range(-1, 1)).normalized() * rng.randf_range(6.0, 14.0)
		fx.puff(player.position + off, CYAN if k % 3 else Color(0.8, 1.0, 1.0), 0.5, 0.1, 0.45, player.vel + off * 5.0, 0.0, 5.0)
	Game.say.emit("df_supercharge", 2)

func _target_key(t: Variant) -> Variant:
	return t.e if t.has("e") else t.s

## The chain the cyan laser would follow from `first`: each hop jumps to the nearest live
## enemy (jet, kamikaze, boss or ship) within CHAIN_RANGE of the last one. No cap: one shot
## can chain the whole wave.
func _chain_from(first: Variant) -> Array:
	if first == null or not _target_alive(first):
		return []
	var out: Array = [first]
	var used: Array = [_target_key(first)]
	var cur := target_pos(first)
	while true:
		var best: Variant = null
		var bd := CHAIN_RANGE
		for e in enemies:
			if e.alive and not used.has(e):
				var d: float = e.position.distance_to(cur)
				if d < bd:
					bd = d
					best = {"e": e}
		for sh in ships:
			if sh.alive and not used.has(sh):
				var d: float = (sh.pos as Vector3).distance_to(cur)
				if d < bd:
					bd = d
					best = {"s": sh}
		if best == null:
			break
		out.append(best)
		used.append(_target_key(best))
		cur = target_pos(best)
	return out

func _chain_step(dt: float) -> void:
	if _chain.is_empty():
		return
	_chain.t += dt
	var list: Array = _chain.list
	var is_lock: bool = _chain.get("lock", false)       # a LOCK-ON chain (docs/lock-on.md): hops the locks in order
	var red: bool = _chain.get("red", false)            # ...from the normal laser: red laser hops, not lightning
	var hop: float = DfLockOn.hop_time(int(_chain.i)) if is_lock else CHAIN_HOP
	while _chain.t >= hop and int(_chain.i) < list.size():
		_chain.t -= hop
		var tgt: Variant = list[_chain.i]
		_chain.i = int(_chain.i) + 1
		if is_lock:
			hop = DfLockOn.hop_time(int(_chain.i))       # each lock hop is quicker than the last
		if not _target_alive(tgt):
			if is_lock:
				_lock_drop(tgt)
			continue                       # died on the way: the arc skips it
		var p := target_pos(tgt)
		zaps.append({"a": _chain.last, "b": p, "t": 0.0, "life": ARC_LIFE, "kind": "redhop" if red else "arc", "seed": rng.randi()})
		_chain.last = p
		_chain.hits = int(_chain.hits) + 1
		if is_lock:
			score += lock.hit_score()
			_lock_drop(tgt)
		else:
			score += CHAIN_SCORE * float(_chain.hits)
		if red:
			Sfx.play("laser_fire", -6.0, 0.1)
			fx.laser_explosion(p)
			_laser_hit(tgt)
		else:
			Sfx.play("zap", -6.0, 0.15)
			_cyan_hit(tgt)
	if int(_chain.i) >= list.size():
		if is_lock:
			lock.locks = []
			if lock.chain_hits >= 2:
				_show_msg("CHAIN x%d!" % lock.chain_hits, 1.4, "+%d" % int(lock.chain_score))
		elif int(_chain.hits) >= 2:
			_show_msg("CHAIN x%d!" % int(_chain.hits), 1.4, "+%d" % int(CHAIN_SCORE * _chain.hits * (_chain.hits + 1) / 2.0))
		_chain = {}

## One cyan hit: lightning strikes from the sky, a blue blast, heavy damage.
func _cyan_hit(t: Variant) -> void:
	var p := target_pos(t)
	zaps.append({"a": p + Vector3(rng.randf_range(-40, 40), 420.0, rng.randf_range(-40, 40)), "b": p, "t": 0.0, "life": STRIKE_LIFE, "kind": "strike", "seed": rng.randi()})
	fx.beam_explosion(p, 0.8)
	Sfx.play("thunder", -3.0, 0.1)
	_white_flash = maxf(_white_flash, 0.35)
	_shake = maxf(_shake, 0.8)
	if t.has("e"):
		var e: DfPlane = t.e
		e.last_hit_by_player = 0.0
		if e.kind == "boss":
			for k in 4:                      # the strike fries every live rotor a little
				if float(boss_st.rotors[k]) > 0.0:
					boss_st.rotors[k] = float(boss_st.rotors[k]) - LASER_ROTOR_DMG * 0.5
					if float(boss_st.rotors[k]) <= 0.0:
						_rotor_down(e, k)
			if boss != null and e.alive:
				if e.damage(CYAN_BOSS_DMG):
					_kill_enemy(e, "player")
				else:
					_check_phase2()
		elif e.kind == "millstone":
			if mill_sails_up() > 0:
				_mill_hit_sail(_mill_nearest_sail(player.position), CYAN_BOSS_DMG * 0.6)
			elif e.damage(CYAN_BOSS_DMG):
				_kill_enemy(e, "player")
		elif e.kind == "dragon":
			_dragon_take(e, CYAN_BOSS_DMG, player.position)
		elif e.damage(CYAN_BOSS_DMG if e.kind == "queen" else 9999.0):
			_kill_enemy(e, "player")
	else:
		_damage_ship(t.s, CYAN_SHIP_DMG)

func _zaps_step(dt: float) -> void:
	if zaps.is_empty():
		return
	var keep: Array = []
	for z in zaps:
		z.t = float(z.t) + dt
		if float(z.t) < float(z.life):
			keep.append(z)
	zaps = keep

func _drop_bomb() -> void:
	Sfx.play("bomb_drop", -6.0)
	_bomb_cd = BOMB_COOLDOWN
	projectiles.append({"p": player.position + Vector3.DOWN * 2.0, "v": player.vel * 0.85, "life": 12.0, "kind": "bomb", "dmg": BOMB_DMG})

# =====================================================================
# Enemies + ships
# =====================================================================
func _spawn_enemy(kind: String) -> void:
	var e := DfPlane.new()
	var ang := rng.randf() * TAU
	var r := rng.randf_range(650.0, 950.0)
	var p := player.position + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
	p = DfWorld.clamp_inside(p, 150.0)        # fights follow you, anywhere on the map
	p.y = maxf(world.ground_y(p) + 50.0, rng.randf_range(70.0, 180.0))
	var to := player.position - p
	e.setup(kind, p, atan2(-to.x, -to.z))
	e.fire_cd = rng.randf_range(0.5, 2.0)
	enemies.append(e)

func _enemies_step(dt: float) -> void:
	var dead: Array = []
	for e in enemies:
		if not e.alive:
			dead.append(e)
			continue
		if e.kind == "boss":
			_boss_step(e, dt)
			continue
		if e.kind == "queen":
			_queen_step(e, dt)
			continue
		if e.kind == "millstone":
			_mill_step(e, dt)
			continue
		if e.kind == "dragon":
			_dragon_step(e, dt)
			continue
		if not e.ace.is_empty() and e.position.distance_to(player.position) < 700.0:
			e.duel_t += dt                         # a close duel: counts toward "tenuous combat"
		# T: "make enemies respawn in a new position if out of range for a certain time"
		if demo == "" and not rail_on and e.position.distance_to(player.position) > FAR_RANGE:
			e.far_t += dt
			if e.far_t >= FAR_TIME:
				_respawn_near(e)
		else:
			e.far_t = 0.0
		if e.get_meta2("frozen", false):              # demo targets: hold still
			pass
		elif e.has_meta2("rs"):                         # a segment enemy: a Star Fox path, not the AI
			if seg == null or not rail_on or _seg_enemy_step(e, dt):
				e.alive = false                           # left the level (no credit, no boom)
				dead.append(e)
				continue
		else:
			if state != "crash":
				e.ai_think(_enemy_target(e), world.ground_y, dt)
			e.step(dt)
		if e.position.y < world.ground_y(e.position) + 1.0 or world.sky_hit(e.position) or (seg != null and rail_on and not e.has_meta2("rs") and seg.hit(e.position)):
			_kill_enemy(e, "terrain")
			dead.append(e)
			continue
		var d: float = e.position.distance_to(player.position)
		if (e.kind == "kamikaze" or e.kind == "drone") and state != "crash" and d < e.radius + player.radius and not player.rolling():
			fx.explosion(e.position, 1.3 if e.kind == "kamikaze" else 0.6)
			e.alive = false
			dead.append(e)
			_shake += 0.8 if e.kind == "kamikaze" else 0.3
			Game.say.emit("df_hit", 1)
			_last_src = e
			_last_src_t = sim_time
			_hit_player(KAMIKAZE_DMG if e.kind == "kamikaze" else DRONE_DMG)
			continue
		if e.kind == "kamikaze" and d < 260.0 and not e.has_meta2("warned"):
			e.set_meta2("warned", true)
			Sfx.play("warning", -6.0, 0.0)
			if rng.randf() < 0.4:
				Game.say.emit("df_kamikaze", 1)
		var et: DfPlane = _enemy_target(e)
		var dt2: float = e.position.distance_to(et.position)
		if e.kind == "fighter" and state != "crash" and e.fire_cd <= 0.0 \
				and dt2 < ENEMY_GUN_RANGE and e.angle_to_point(et.position) < ENEMY_GUN_CONE:
			e.fire_cd = ENEMY_FIRE_INTERVAL * (0.6 if int(e.ace.get("rank", 0)) >= 3 else 1.0)   # sharpshooter ace
			var muzzle: Vector3 = e.position + e.forward() * 6.0
			var aim: Vector3 = et.position + et.vel * (dt2 / ENEMY_BULLET_SPEED)
			var dir := (aim - muzzle).normalized().rotated(Vector3.UP, deg_to_rad(rng.randf_range(-1.8, 1.8)))
			dir = dir.rotated(Vector3.RIGHT, deg_to_rad(rng.randf_range(-1.2, 1.2)))
			projectiles.append({"p": muzzle, "v": dir * ENEMY_BULLET_SPEED, "life": 0.9, "kind": "enemy_bullet", "dmg": ENEMY_BULLET_DMG, "src": e})
			if e.has_meta2("rs"):
				e.fire_cd = SEG_FIRE
			if e.position.distance_to(player.position) < 500.0:
				Sfx.play("enemy_gun", -14.0, 0.1)
		if not e.alive:
			dead.append(e)
	for e in dead:
		enemies.erase(e)

func _kill_enemy(e: DfPlane, how: String) -> void:
	Sfx.play("explosion", -7.0, 0.12)
	if not is_instance_valid(e):
		return
	e.alive = false
	_last_kill = {"t": sim_time, "pos": e.position, "id": e.get_instance_id(), "boss": e.kind == "boss"}
	if e.kind == "boss":
		_boss_down(e)
	if e.kind == "queen":
		_queen_down(e)
		return
	if e.kind == "millstone":
		_mill_down(e)
		return
	if e.kind == "dragon":
		_dragon_down(e)
		return
	fx.explosion(e.position, 1.0)
	if e.position.y < 3.0:
		fx.splash(e.position, 1.4)
	var pts := 100.0 if e.kind == "fighter" else (40.0 if e.kind == "drone" else 80.0)
	match how:
		"player":
			kills += 1
			score += pts
			player.boost = minf(100.0, player.boost + BOOST_KILL)
			_takedown("", 0.0, e.kind == "boss")    # the KO badge shows it (T's design), not text
			_ko_hit(pts)
		"terrain":
			if e.last_hit_by_player < 4.0 or e.position.distance_to(player.position) < 160.0:
				kills += 1
				score += pts
				player.boost = minf(100.0, player.boost + BOOST_TAKEDOWN)
				_takedown("", 150.0, e.kind == "boss")
				_ko_hit(pts)
		"asteroid":
			score += 50.0
			_show_msg("ASTEROID KO!", 1.2)

	if not e.ace.is_empty():
		_ace_down(e)                       # last, so NEMESIS DOWN is the title you read (not "KO!")

## T (2026-12-05): "I'm over the slowdown, only need to do that for bosses" -> the kill slow-mo
## runs on a BOSS kill only (gunship, Queen, Millstone, Dragon). Normal kills: shake + badge, no slow-mo.
func _takedown(text: String, bonus: float, boss := false) -> void:
	_pilot_kill_t = 0.9
	takedowns += 1
	score += bonus
	if text != "":
		_show_msg(text, 1.0)
	_shake = maxf(_shake, 0.45)
	if boss and (state == "wave" or state == "break") and not rail_on:   # no slow-mo in a segment: it stretched the 40 s level
		Engine.time_scale = 0.3
		_slowmo_until = Time.get_ticks_msec() + 380
	if rng.randf() < 0.45:
		Game.say.emit("df_takedown", 1)

const FAR_RANGE := 1800.0          # an enemy this far from you ...
const FAR_TIME := 8.0              # ... for this long respawns near you, at a new spot

func _respawn_near(e: DfPlane) -> void:
	var ang := rng.randf() * TAU
	var p := DfWorld.clamp_inside(player.position + Vector3(cos(ang), 0.0, sin(ang)) * rng.randf_range(650.0, 950.0), 150.0)
	p.y = maxf(world.ground_y(p) + 50.0, rng.randf_range(70.0, 180.0))
	var to := player.position - p
	e.position = p
	e.yaw = atan2(-to.x, -to.z)
	e.vel = e.forward() * e.speed
	e.far_t = 0.0

## A swarm: SWARM_SIZE drones from one point, close together, all diving at you.
func _spawn_swarm() -> void:
	var ang := rng.randf() * TAU
	var c := DfWorld.clamp_inside(player.position + Vector3(cos(ang), 0.0, sin(ang)) * rng.randf_range(700.0, 950.0), 150.0)
	c.y = maxf(world.ground_y(c) + 60.0, rng.randf_range(90.0, 190.0))
	var to := player.position - c
	for k in SWARM_SIZE:
		var e := DfPlane.new()
		e.setup("drone", c + Vector3(rng.randf_range(-25, 25), rng.randf_range(-12, 12), rng.randf_range(-25, 25)), atan2(-to.x, -to.z) + rng.randf_range(-0.2, 0.2))
		enemies.append(e)

func _spawn_ship() -> void:
	var p := Vector3.ZERO
	for tries in 60:
		var ang := rng.randf() * TAU
		var r := rng.randf_range(350.0, 1100.0)    # near you (slice 16t: fights follow you)
		p = DfWorld.clamp_inside(player.position + Vector3(cos(ang) * r, 0.0, sin(ang) * r), 150.0)
		p.y = 0.0
		var clear := true
		for off in [Vector3(40, 0, 0), Vector3(-40, 0, 0), Vector3(0, 0, 40), Vector3(0, 0, -40), Vector3.ZERO]:
			if not world.is_sea(p + off):
				clear = false
		if clear:
			break
	ships.append({"pos": p + Vector3.UP * 2.0, "hp": SHIP_HP, "alive": true, "cd": rng.randf_range(1.0, 3.0),
		"bob": rng.randf() * TAU, "yaw": rng.randf() * TAU})

func _ships_alive() -> int:
	var n := 0
	for s in ships:
		if s.alive and not s.get("fixed", false):
			n += 1
	return n

func _add_ground_units() -> void:
	for u in world.ground_units:
		var g: Dictionary = GROUND[u.kind]
		ships.append({"pos": u.pos, "hp": g.hp, "alive": true, "cd": rng.randf_range(0.5, float(g.cd)), "bob": 0.0,
			"yaw": rng.randf() * TAU, "kind": u.kind, "fixed": true, "burst": 0, "flash": 0.0})

func _ships_step(dt: float) -> void:
	var pz := DfWorld.zone_of(player.position)  # once per tick, not once per turret (94 turrets)
	for s in ships:
		if not s.alive:
			continue
		s.bob += dt
		if s.get("fixed", false):
			_ground_unit_step(s, dt, pz)
			continue
		if state != "wave":
			continue
		s.cd -= dt
		var d: float = s.pos.distance_to(player.position)
		if s.cd <= 0.0 and d < SHIP_RANGE:
			s.cd = SHIP_FIRE_INTERVAL
			var t := d / FLAK_SPEED
			var aim: Vector3 = player.position + player.vel * t + Vector3(rng.randf_range(-10, 10), rng.randf_range(-6, 6), rng.randf_range(-10, 10))
			var from: Vector3 = s.pos + Vector3.UP * 5.0
			projectiles.append({"p": from, "v": (aim - from).normalized() * FLAK_SPEED, "life": t, "kind": "flak", "dmg": FLAK_DMG})
			fx.puff(from, Color(1, 0.8, 0.4, 1), 2.0, 4.0, 0.15)

func _ground_unit_step(s: Dictionary, dt: float, pz := -1) -> void:
	s.flash = maxf(0.0, float(s.flash) - dt)
	var to: Vector3 = player.position - s.pos
	var d := to.length()
	if d < 2500.0:
		s.yaw = lerp_angle(float(s.yaw), atan2(-to.x, -to.z), clampf(2.0 * dt, 0.0, 1.0))   # turn to face you
	if state != "wave" or not player.alive:
		return
	if not s.has("zone"):
		s.zone = DfWorld.zone_of(s.pos)          # a turret never moves: its zone once
	if pz < 0:
		pz = DfWorld.zone_of(player.position)    # (a direct call: _ships_step passes it once per tick)
	if pz != int(s.zone):
		s.aim = 0.0
		return                                   # a zone's turrets defend THEIR zone (no cross-border sniping)
	var g: Dictionary = GROUND[s.kind]
	s.cd -= dt
	if s.cd > 0.0 or d > float(g.range):
		return
	var from: Vector3 = s.pos + Vector3.UP * 4.0
	match String(s.kind):
		"gatling":                       # a burst of rounds, one every GATLING_GAP
			var lead: Vector3 = player.position + player.vel * (d / ENEMY_BULLET_SPEED)
			var dir := (lead - from).normalized().rotated(Vector3.UP, rng.randf_range(-0.03, 0.03))
			projectiles.append({"p": from, "v": dir * ENEMY_BULLET_SPEED, "life": float(g.range) / ENEMY_BULLET_SPEED + 0.2, "kind": "enemy_bullet", "dmg": ENEMY_BULLET_DMG})
			s.burst = int(s.burst) + 1
			s.cd = GATLING_GAP
			if int(s.burst) >= int(g.burst):
				s.burst = 0
				s.cd = float(g.cd)
		"cannon":                        # one big flak shell
			var t := d / FLAK_SPEED
			var aim: Vector3 = player.position + player.vel * t
			projectiles.append({"p": from, "v": (aim - from).normalized() * FLAK_SPEED, "life": t, "kind": "flak", "dmg": FLAK_DMG * 1.3})
			fx.puff(from, Color(1, 0.5, 0.8, 1), 3.0, 5.0, 0.2)
			s.cd = float(g.cd)
		"sniper":                        # aims first (DfRender draws the sight line), then one bolt
			if float(s.get("aim", 0.0)) <= 0.0:
				s.aim = SNIPER_AIM
				s.cd = SNIPER_AIM
				return
			s.aim = 0.0
			var spd := ENEMY_BULLET_SPEED * 2.2
			var lead2: Vector3 = player.position + player.vel * (d / spd)
			projectiles.append({"p": from + Vector3.UP * 10.0, "v": (lead2 - from).normalized() * spd, "life": d / spd + 0.3, "kind": "enemy_bullet", "dmg": SNIPER_DMG})
			s.cd = float(g.cd)
		"hydra":                         # 3 heads spit 3 slow globs in a fan
			var t2 := d / (FLAK_SPEED * 0.8)
			for h in 3:
				var aim2: Vector3 = player.position + player.vel * t2 + Vector3(0, 0, 0).rotated(Vector3.UP, 0) + (Vector3(cos(TAU * h / 3.0), 0.3, sin(TAU * h / 3.0)) * 18.0)
				projectiles.append({"p": from + Vector3.UP * 8.0, "v": (aim2 - from).normalized() * FLAK_SPEED * 0.8, "life": t2, "kind": "flak", "dmg": HYDRA_DMG})
			fx.puff(from + Vector3.UP * 8.0, Color(1, 0.3, 0.6, 1), 2.5, 5.0, 0.2)
			s.cd = float(g.cd)

func _damage_ship(s: Dictionary, v: float) -> void:
	if not s.alive:
		return
	s.hp -= v
	s.flash = 0.08
	if s.hp <= 0.0 and s.get("fixed", false):
		s.alive = false
		hive_kills += 1
		var g: Dictionary = GROUND[s.kind]
		_last_kill = {"t": sim_time, "pos": s.pos, "id": 0}
		kills += 1
		score += float(g.pts)
		player.boost = minf(100.0, player.boost + BOOST_KILL)
		fx.explosion(s.pos + Vector3.UP * 4.0, 1.3)
		_takedown(String(g.msg), 0.0)
		return
	if s.hp <= 0.0:
		s.alive = false
		_last_kill = {"t": sim_time, "pos": s.pos, "id": 0}
		kills += 1
		score += 150.0
		player.boost = minf(100.0, player.boost + BOOST_KILL)
		fx.explosion(s.pos, 1.6)
		fx.splash(s.pos, 2.0)
		_takedown("SHIP SUNK!", 0.0)

# =====================================================================
# Projectiles + hazards
# =====================================================================
func _projectiles_step(dt: float) -> void:
	var keep: Array = []
	var born: Array = []                   # MAG SLUG pellets (added after the loop)
	for pr in projectiles:
		var a: Vector3 = pr.p
		if pr.kind == "mag":                # magnet pellets bend to the nearest enemy
			var mt: Variant = null
			var md := DfCards.MAG_SEEK
			for e in enemies:
				if e.alive and e.hit_center().distance_to(a) < md:
					md = e.hit_center().distance_to(a)
					mt = e
			if mt != null:
				var want := ((mt as DfPlane).hit_center() - a).normalized() * DfCards.MAG_SPEED
				pr.v = (pr.v as Vector3).lerp(want, minf(1.0, dt * 7.0))
		elif pr.kind == "rocket":           # SWARM ROCKETS home on their target
			if pr.target != null and _target_alive(pr.target):
				var sp: float = (pr.v as Vector3).length()
				var want2 := (target_pos(pr.target) - a).normalized() * sp
				pr.v = (pr.v as Vector3).lerp(want2, minf(1.0, dt * DfCards.ROCKET_TURN)).normalized() * sp
			var tr: Array = pr.trail
			tr.push_front(a)
			if tr.size() > 7:
				tr.resize(7)
		if pr.kind == "bomb":
			pr.v += Vector3.DOWN * 38.0 * dt
		elif pr.kind == "lava":
			pr.v += Vector3.DOWN * 26.0 * dt
		pr.p = a + (pr.v as Vector3) * dt
		pr.life -= dt
		var b: Vector3 = pr.p
		var gone := false
		match pr.kind:
			"rocket":
				if pr.target != null and _target_alive(pr.target) and _seg_hit(a, b, target_pos(pr.target), 12.0):
					fx.explosion(b, 1.4)
					Sfx.play("explosion_big", -8.0, 0.1)
					_laser_hit(pr.target, DfCards.ROCKET_BOSS_K)
					gone = true
			"bullet", "slug", "mag":
				if mill != null and mill.alive:
					for k in 4:
						if float(mill_st.sails[k]) > 0.0 and _seg_hit(a, b, mill_hub(k), MILL_HUB_R):
							_mill_hit_sail(k, pr.dmg)
							fx.puff(b, Color("ffd23f"), 1.0, 2.5, 0.12)
							gone = true
							break
				if not gone and dragon != null and dragon.alive:       # the dragon's bands (dead ones = grey rock)
					for k in DfDragon.BANDS:
						if _seg_hit(a, b, drg.band_pos(k), DfDragon.BAND_R):
							if float(drg.bands[k]) > 0.0:
								_dragon_hit_band(k, pr.dmg)
								fx.puff(b, Color("ffd23f"), 1.0, 2.5, 0.12)
							else:
								fx.puff(b, Color("9aa0a6"), 1.0, 2.5, 0.12)
							gone = true
							break
				for e in enemies:
					if gone:
						break
					if e.alive and _seg_hit(a, b, e.hit_center(), e.radius + 1.0):
						if e.kind == "dragon" and drg.bands_up() > 0:
							fx.puff(b, Color("9aa0a6"), 1.0, 2.5, 0.12)     # armoured head: the bands still stand
							gone = true
							break
						if e.kind == "millstone" and mill_sails_up() > 0:
							fx.puff(b, Color("b06cff"), 1.0, 2.5, 0.12)     # shielded: the sails still stand
							gone = true
							break
						if int(e.ace.get("rank", 0)) >= 2 and rng.randf() < 0.25:
							continue                       # evasive ace: the round slips past
						e.last_hit_by_player = 0.0
						fx.puff(b, Color("ffd23f"), 1.0, 2.5, 0.12)
						if e.kind == "boss":
							_boss_bullet(e, b, pr.dmg, a)
						elif e.damage(pr.dmg):
							_kill_enemy(e, "player")
						gone = true
						break
				if not gone:
					for s in ships:
						if s.alive and _seg_hit(a, b, s.pos, 10.0):
							fx.puff(b, Color("ffd23f"), 1.0, 2.5, 0.12)
							_damage_ship(s, pr.dmg * 0.6)
							gone = true
							break
			"enemy_bullet":
				if state != "crash" and _seg_hit(a, b, player.position, player.radius):
					_last_src = pr.get("src")
					_last_src_t = sim_time
					_hit_player(pr.dmg, true, a)
				else:
					for al in allies:
						if al.alive and _seg_hit(a, b, al.position, al.radius):
							if al.damage(pr.dmg):
								_ally_down(al)
							gone = true
							break
					gone = not player.rolling()      # a roll lets the bolt fly past
			"pellet":                            # the Queen's spinning pellets (a roll dodges them too)
				pr.spin = float(pr.get("spin", 0.0)) + 14.0 * dt
				if state != "crash" and _seg_hit(a, b, player.position, player.radius + 2.0):
					_hit_player(pr.dmg, true, a)
					gone = not player.rolling()
			"flak":
				if pr.life <= 0.0:
					fx.flak_burst(b)
					var d := b.distance_to(player.position)
					if d < FLAK_RADIUS and state != "crash":
						_hit_player(FLAK_DMG * (1.0 - d / FLAK_RADIUS))
					gone = true
			"bomb", "lava":
				var g := world.ground_y(b)
				var hit_air: bool = pr.kind == "lava" and state != "crash" and b.distance_to(player.position) < player.radius + 3.0
				if b.y <= g or hit_air:
					var big: bool = pr.kind == "bomb"
					if g <= 0.0 and not hit_air:
						fx.splash(b, 1.6 if big else 1.0)
					fx.explosion(Vector3(b.x, maxf(b.y, g), b.z), 1.4 if big else 0.9)
					if big:
						for s in ships:
							var ds: float = s.pos.distance_to(Vector3(b.x, g, b.z))
							if ds < BOMB_RADIUS:
								_damage_ship(s, pr.dmg * (1.0 - ds / BOMB_RADIUS) + 20.0)
						for e in enemies:
							if e.alive and e.position.distance_to(b) < BOMB_RADIUS:
								if e.damage(pr.dmg):
									_kill_enemy(e, "player")
					else:
						var dp := b.distance_to(player.position)
						if (dp < LAVA_RADIUS or hit_air) and state != "crash":
							_hit_player(LAVA_DMG * (1.0 if hit_air else (1.0 - dp / LAVA_RADIUS)), false)
					gone = true
		if pr.kind == "slug" and (gone or pr.life <= 0.0):
			born.append_array(_slug_burst(b, pr.v))
			gone = true
		if not gone and pr.life <= 0.0:
			gone = true
		if not gone and (pr.kind in ["bullet", "enemy_bullet", "pellet", "slug", "mag", "rocket"]) and b.y < world.ground_y(b):
			if world.ground_y(b) <= 0.0:
				fx.puff(Vector3(b.x, 0.5, b.z), Color(0.9, 0.97, 1, 0.8), 1.0, 2.0, 0.3)
			gone = true
		if not gone:
			keep.append(pr)
	keep.append_array(born)
	projectiles = keep

static func _seg_hit(a: Vector3, b: Vector3, c: Vector3, r: float) -> bool:
	var ab := b - a
	var t := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return (a + ab * t).distance_to(c) < r

func _hazards_step(dt: float) -> void:
	if weather.erupting and state in ["wave", "break"]:
		_lava_t -= dt
		if _lava_t <= 0.0:
			_lava_t = rng.randf_range(0.5, 1.3)
			var ang := rng.randf() * TAU
			var r := rng.randf_range(0.0, 420.0)
			var p := player.position + Vector3(cos(ang) * r, 0.0, sin(ang) * r) + player.vel * 3.0
			p.y = 420.0
			projectiles.append({"p": p, "v": Vector3(rng.randf_range(-25, 25), -80.0, rng.randf_range(-25, 25)), "life": 20.0, "kind": "lava", "dmg": LAVA_DMG})

## dodge: bullets, flak and kamikazes miss you during a barrel roll (lava and the asteroid do not).
func _hit_player(v: float, dodge := true, from := Vector3.INF) -> void:
	if state == "crash" or state == "over" or tut_on:     # training: no damage
		return
	if not (dodge and player.rolling()):
		_pilot_hit_t = 0.7
		_pilot_hit_side = signf((from - player.position).dot(player.right())) if from != Vector3.INF else (1.0 if rng.randf() < 0.5 else -1.0)
		if player.shield > 0.0 and player.shield <= v:
			_pilot_shock_t = 0.7                     # the shield just broke
	if dodge and player.rolling():
		if dodge_t <= 0.0:
			_show_msg("DODGE!", 0.5)
			Sfx.play("dodge", -4.0, 0.0)
			score += 15.0
		dodge_t = 0.4
		return
	_red_flash = minf(1.0, _red_flash + 0.35)
	Sfx.play("hit", -4.0)
	_shake = maxf(_shake, 0.25)
	buzz(35)
	if player.damage(v):
		_crash()
		return
	if player.hp < 35.0 and _hit_say_cd <= 0.0:
		_hit_say_cd = 12.0
		Game.say.emit("df_hit", 1)

func _crash() -> void:
	if state != "crash" and state != "over":
		_promote_killer()
	Sfx.play("explosion_big", -3.0, 0.0)
	Sfx.loop("boost_loop", false)
	if state == "crash" or state == "over":
		return
	state = "crash"
	_crash_t = 0.0
	player.alive = false
	_crash_point = player.position
	if _ko_by == "beam":
		fx.beam_explosion(player.position, 1.3)
	else:
		fx.explosion(player.position, 2.2)
	if player.position.y < 4.0:
		fx.splash(player.position, 2.5)
	player.visible = false
	_shake = 1.2
	buzz(220)
	Engine.time_scale = 0.45
	_slowmo_until = Time.get_ticks_msec() + 1300
	controls.release_all()
	controls.enabled = false
	_show_msg("LASERED" if _ko_by == "beam" else "WRECKED", 3.0, "")
	Game.say.emit("df_beam_ko" if _ko_by == "beam" else "df_crash", 3)
	if _ko_ready():
		_ko = {"kind": "crash", "t": sim_time, "pos": player.position, "victim": player.get_instance_id(), "by": _ko_by}
		_replay_at = sim_time + 1.4
		_after_replay_msg = ["K.O.", 1.2, ""]

# =====================================================================
# Waves + weather
# =====================================================================
# ---- Random weather (T, 2026-11-26: "Weather should be random")
# Each wave rolls its weather; never the same twice in a row. The asteroid wave keeps its
# "impact" sky (that is the event, not weather). Demos keep the old fixed order.
const WEATHER_POOL := ["morning", "rain", "storm", "eruption", "night"]
const WEATHER_TITLE := {"morning": "CLEAR SKIES", "rain": "RAIN ROLLS IN", "storm": "FOG + THUNDER",
	"eruption": "THE VOLCANO WAKES", "night": "NIGHTFALL"}
const WEATHER_SAY := {"morning": "", "rain": "df_rain", "storm": "df_storm", "eruption": "df_volcano", "night": "df_storm"}
var fixed_weather := false          # true = the old scripted order (demos, some tests)
var weather_rng := RandomNumberGenerator.new()
var weather_log: Array = []         # presets rolled this match (tests)
var _wave1_plan: Dictionary = {}    # wave 1 is rolled at start() so its sky shows on boot

func roll_weather() -> String:
	var last: String = weather_log.back() if not weather_log.is_empty() else ""
	var pool: Array = WEATHER_POOL.filter(func(p): return p != last)
	return pool[weather_rng.randi_range(0, pool.size() - 1)]

## The wave's content (enemies, boss, asteroid) with this match's weather applied.
func wave_plan(w: int) -> Dictionary:
	var d := wave_def(w)
	if fixed_weather or demo != "" or d.get("asteroid", false):
		return d
	var p := roll_weather()
	d.preset = p
	if not d.get("boss", false):
		d.title = "WAVE %d · %s" % [w, WEATHER_TITLE[p]]
		d.say = WEATHER_SAY[p]
	return d

func wave_def(w: int) -> Dictionary:
	match w:
		1:
			return {"preset": "morning", "fighters": 3, "kamikaze": 0, "ships": 0, "title": "WAVE 1 · MORNING", "say": ""}
		2:
			return {"preset": "rain", "fighters": 4, "kamikaze": 2, "ships": 0, "title": "WAVE 2 · RAIN ROLLS IN", "say": "df_rain"}
		3:
			return {"preset": "storm", "fighters": 3, "kamikaze": 3, "ships": 2, "title": "WAVE 3 · FOG + THUNDER", "say": "df_storm"}
		4:
			return {"preset": "eruption", "fighters": 4, "kamikaze": 3, "ships": 2, "title": "WAVE 4 · THE VOLCANO WAKES", "say": "df_volcano"}
		5:
			return {"preset": "impact", "fighters": 5, "kamikaze": 4, "ships": 3, "title": "WAVE 5 · IMPACT", "say": "df_asteroid_warn", "asteroid": true}
		6:
			return {"preset": "night", "fighters": 2, "kamikaze": 2, "ships": 0, "title": "WAVE 6 · BOSS: QUAD GUNSHIP", "say": "df_boss", "boss": true}
	return {"preset": "night", "fighters": 3 + w, "kamikaze": 2 + w / 2, "ships": 2 + w / 3, "title": "WAVE %d · NIGHT" % w, "say": "df_storm"}

func _next_wave() -> void:
	wave += 1
	if wave == 1 and not _wave1_plan.is_empty() and demo == "":
		_wave_def = _wave1_plan
	else:
		_wave_def = wave_plan(wave)
	_wave1_plan = {}
	weather_log.append(_wave_def.preset)
	rings.respawn = course_gap(wave)
	if _wave_def.preset != weather.preset:
		weather.set_preset(_wave_def.preset)
	for k in int(_wave_def.fighters):
		_spawn_enemy("fighter")
	for k in int(_wave_def.kamikaze):
		_spawn_enemy("kamikaze")
	if demo == "" and DfWorld.zone_of(player.position) == DfWorld.ALIEN_ZONE:
		for k in 1 + wave / 3:                  # the hive answers with swarms
			_spawn_swarm()
		for e3 in enemies:                      # hive kamikazes wear the alien skin
			if e3.kind == "kamikaze":
				e3.skin = "akami"
	for k in int(_wave_def.ships):
		_spawn_ship()
	state = "wave"
	_show_msg(_wave_def.title, 2.5)
	if demo == "":
		Game.radio_say("%s. %s. %d hostiles." % [_wave_def.title, DfWorld.ZONE_NAMES[DfWorld.zone_of(player.position)], int(_wave_def.fighters) + int(_wave_def.kamikaze)])
	if demo == "" and not attract:
		checkpoint.emit()
	if demo == "" and wave >= 2:
		_maybe_send_ace()                      # after the wave's own radio + title, so the nemesis line is the one you read
	if _wave_def.say != "":
		Game.say.emit(_wave_def.say, 2)
	if _wave_def.get("boss", false) and not bases_down.has(0):   # a checkpoint run: the gunship stays down
		_spawn_boss()
	if _wave_def.get("asteroid", false):
		var main_isl: Dictionary = world.islands[0]
		weather.start_asteroid(main_isl.pos + Vector3(-90, 0, 30), ASTEROID_WARN, player.position)
		ast_glance_t = 2.4
		_ast_beep = int(ASTEROID_WARN) + 1
		_show_msg("INCOMING!", 2.2, "Look up")

func _on_wave_clear() -> void:
	waves_cleared += 1
	score += 250.0 * wave
	state = "break"
	_timer = WAVE_BREAK
	player.hp = minf(player.max_hp, player.hp + HEAL_BETWEEN)
	ships.clear()
	if _ko_ready() and not _last_kill.is_empty() and sim_time - float(_last_kill.t) < 1.5:
		# the kill that cleared the wave is a KO: slow-mo + "K.O." now, the replay in 0.9 s
		_ko = {"kind": "wave", "t": _last_kill.t, "pos": _last_kill.pos, "victim": _last_kill.id, "boss": _last_kill.get("boss", false)}
		_replay_at = sim_time + 0.9
		_after_replay_msg = ["WAVE %d CLEAR" % wave, 2.5, "+%d HULL" % int(HEAL_BETWEEN)]
		_show_msg("K.O.", 1.4, "")
		if _ko.boss:                       # T: slow-mo for bosses only (the replay still plays)
			Engine.time_scale = 0.3
			_slowmo_until = Time.get_ticks_msec() + 700
	else:
		_show_msg("WAVE %d CLEAR" % wave, 2.5, "+%d HULL" % int(HEAL_BETWEEN))
	Game.say.emit("df_wave_clear", 2)

func _on_lightning() -> void:
	_white_flash = 0.6

func _on_impact(point: Vector3) -> void:
	_white_flash = 0.75                  # short: you should SEE the island break, not a white screen
	_shake = 2.6
	fx.explosion(point + Vector3.UP * 20.0, 7.0)
	fx.splash(point, 6.0)
	# a column of fire climbing out of the crater
	for k in 7:
		var j := Vector3(randf_range(-40, 40), 0.0, randf_range(-40, 40))
		fx.blasts.append({"pos": point + j + Vector3.UP * (40.0 + k * 75.0), "t": -0.1 * k, "life": 1.3 + 0.1 * k, "size": 9.0 - k * 0.6, "kind": "fire"})
	# the shockwave ring and the debris
	shock = {"center": Vector3(point.x, 0.0, point.z), "r": 0.0, "alive": true, "hit_player": false, "hit": {}}
	debris.clear()
	for k in DEBRIS_COUNT:
		var a := randf() * TAU
		var out := randf_range(55.0, 190.0)
		debris.append({"pos": point + Vector3(cos(a), 0.0, sin(a)) * randf_range(20.0, 120.0) + Vector3.UP * 40.0,
			"vel": Vector3(cos(a) * out, randf_range(110.0, 260.0), sin(a) * out),
			"spin": randf() * TAU, "size": randf_range(0.12, 0.42), "trail": PackedVector3Array()})
	Sfx.play("impact_rumble", 0.0, 0.0)
	# (no slow-mo as it lands: T, bosses only)
	world.carve(point, ASTEROID_RADIUS)
	var dead: Array = []
	for e in enemies:
		if Vector2(e.position.x - point.x, e.position.z - point.z).length() < ASTEROID_RADIUS + 40.0:
			_kill_enemy(e, "asteroid")
			dead.append(e)
	for e in dead:
		enemies.erase(e)
	for s in ships:
		if s.alive and Vector2(s.pos.x - point.x, s.pos.z - point.z).length() < ASTEROID_RADIUS + 40.0:
			_damage_ship(s, 999.0)
	var dp := Vector2(player.position.x - point.x, player.position.z - point.z).length()
	if dp < ASTEROID_RADIUS + 70.0:
		_hit_player(55.0 * (1.0 - dp / (ASTEROID_RADIUS + 70.0)) + 10.0, false)
	_show_msg("IMPACT!", 2.0, "Half the island is gone")
	Game.say.emit("df_asteroid_hit", 3)

## The shockwave: a ring racing out at SHOCK_SPEED. As it passes a jet it shoves it away
## and up (no damage); passing you: a big shake and "SHOCKWAVE!".
func _shock_step(dt: float) -> void:
	if shock.is_empty() or not shock.alive:
		return
	var r0: float = shock.r
	shock.r = r0 + SHOCK_SPEED * dt
	if shock.r > SHOCK_MAX:
		shock.alive = false
		return
	var c: Vector3 = shock.center
	var dp := Vector2(player.position.x - c.x, player.position.z - c.z).length()
	if not shock.hit_player and dp >= r0 and dp < shock.r and state != "crash":
		shock.hit_player = true
		var away := Vector3(player.position.x - c.x, 0.0, player.position.z - c.z).normalized()
		player.vel += away * 55.0 + Vector3.UP * 25.0
		_shake = maxf(_shake, 1.4)
		_show_msg("SHOCKWAVE!", 0.9)
		Sfx.play("hit", -2.0, 0.0)
	for e in enemies:
		var key: int = e.get_instance_id()
		if shock.hit.has(key):
			continue
		var de := Vector2(e.position.x - c.x, e.position.z - c.z).length()
		if de >= r0 and de < shock.r:
			shock.hit[key] = true
			var aw := Vector3(e.position.x - c.x, 0.0, e.position.z - c.z).normalized()
			e.vel += aw * 70.0 + Vector3.UP * 30.0

## Burning rocks thrown out of the crater: ballistic arcs with fire trails. Each one
## blows up where it lands (a splash on water). One that hits you does DEBRIS_HIT damage;
## a barrel roll dodges it.
func _debris_step(dt: float) -> void:
	if debris.is_empty():
		return
	var keep: Array = []
	for d in debris:
		var tr: PackedVector3Array = d.trail
		tr.insert(0, d.pos)
		if tr.size() > 8:
			tr.resize(8)
		d.trail = tr
		d.vel += Vector3.DOWN * DEBRIS_GRAV * dt
		d.pos += d.vel * dt
		d.spin += dt * 3.0
		var gy := world.ground_y(d.pos)
		if d.pos.y <= gy + 1.0:
			fx.explosion(Vector3(d.pos.x, gy + 4.0, d.pos.z), 1.3 + float(d.size) * 2.0)
			if gy <= 0.5:
				fx.splash(Vector3(d.pos.x, 0.0, d.pos.z), 1.5)
			continue
		if state != "crash" and d.pos.distance_to(player.position) < 10.0 + float(d.size) * 40.0:
			_hit_player(DEBRIS_HIT)
			if not player.rolling():
				fx.explosion(d.pos, 1.2)
				continue
		keep.append(d)
	debris = keep

# =====================================================================
# QUAD GUNSHIP boss
# =====================================================================
func _spawn_boss() -> void:
	var e := DfPlane.new()
	boss_center = DfWorld.base_point(0)                            # T: bosses sit on the diamond's bases
	var a := atan2(player.position.z - boss_center.z, player.position.x - boss_center.x) + PI      # across its orbit from you
	e.setup("boss", boss_center + Vector3(cos(a) * BOSS_ORBIT_R, BOSS_ALT, sin(a) * BOSS_ORBIT_R), 0.0)
	Game.radio_say("A gunship on the top base. Follow the minimap.")
	e.vel = Vector3.ZERO
	enemies.append(e)
	boss = e
	boss_st = {"charge": 0.25, "phase": "charge", "aim": player.position, "t": 0.0, "orbit": a, "hit": false,
		"beam_end": Vector3.ZERO, "fx_t": 0.0, "rotors": [ROTOR_HP, ROTOR_HP, ROTOR_HP, ROTOR_HP],
		"phase2": false, "min_d": INF, "near": false, "smoke_t": 0.0, "parts": [], "beam_t": 0.0}

func boss_muzzle() -> Vector3:
	return boss.position + boss.basis * BOSS_MUZZLE

## World position of rotor i's hub (0/2 left, 1/3 right; 0/1 back, 2/3 front).
func boss_hub(i: int) -> Vector3:
	return boss.position + boss.basis * (DfRender.ROTOR_HUBS[i] as Vector3)

func boss_charge_time() -> float:
	return BOSS_CHARGE2 if boss_st.get("phase2", false) else BOSS_CHARGE

## The lock always comes BOSS_WARN s before the shot (enough for a full tier-2 drift).
func boss_lock_at() -> float:
	return 1.0 - BOSS_WARN / boss_charge_time()

func boss_rotors_down() -> int:
	var n := 0
	for r in boss_st.get("rotors", []):
		if float(r) <= 0.0:
			n += 1
	return n

## The beam: from the belly cannon through the aim point, out to range or the ground.
## The beam is light that FLIES out of the cannon (T: "the beam doesn't bend"). Each step the
## cannon emits a part along its current aim; a part's light travels BOSS_BEAM_SPEED along its
## own direction and stops where it hits the ground. The beam = the line through the parts,
## so when the gunship sweeps after you, the far end lags behind and the beam BENDS like a hose.
func _beam_emit() -> void:
	var m := boss_muzzle()
	var d: Vector3 = ((boss_st.aim as Vector3) - m).normalized()
	var ln := BOSS_BEAM_RANGE
	for k in 48:
		var p := m + d * BOSS_BEAM_RANGE * (k + 1) / 48.0
		if p.y <= world.ground_y(p):
			ln = BOSS_BEAM_RANGE * (k + 1) / 48.0
			break
	(boss_st.parts as Array).push_front({"o": m, "d": d, "t0": float(boss_st.beam_t), "len": ln})

## The beam as a polyline: the cannon first (while firing), then each part's light, newest to
## oldest, ending at the newest part that already hit the ground. After the shot the tail
## (no cannon point) keeps flying until every part has landed.
func boss_beam_pts() -> PackedVector3Array:
	var pts := PackedVector3Array()
	if boss == null:
		return pts
	var bs := boss_st
	if bs.get("phase", "") == "fire":
		pts.append(boss_muzzle())
	for p in bs.get("parts", []):
		var r := minf((float(bs.beam_t) - float(p.t0)) * BOSS_BEAM_SPEED, float(p.len))
		pts.append((p.o as Vector3) + (p.d as Vector3) * r)
		if r >= float(p.len) - 0.01:
			break
	return pts

## Drop parts behind the newest landed one (they are under the ground); count kept parts.
func _beam_prune() -> void:
	var keep := 0
	var parts: Array = boss_st.get("parts", [])
	for p in parts:
		keep += 1
		if (float(boss_st.beam_t) - float(p.t0)) * BOSS_BEAM_SPEED >= float(p.len) - 0.01:
			break
	if keep < parts.size():
		boss_st.parts = parts.slice(0, keep)

## Distance from you to the (bent) beam, and the nearest point on it.
func boss_beam_dist() -> Array:
	var pts := boss_beam_pts()
	var best := INF
	var near := boss_muzzle() if boss != null else Vector3.ZERO
	for k in pts.size() - 1:
		var a := pts[k]
		var ab := pts[k + 1] - a
		var u := 0.0 if ab.length_squared() < 0.0001 else clampf((player.position - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var q := a + ab * u
		var d := q.distance_to(player.position)
		if d < best:
			best = d
			near = q
	return [best, near]

func _boss_step(e: DfPlane, dt: float) -> void:
	var bs := boss_st
	var p2: bool = bs.phase2
	# hover: a slow circle round the map (phase 2: closer and faster), bobbing; nose on you,
	# tilted by its motion and by lost rotors (it sags toward the dead corners)
	bs.orbit = float(bs.orbit) + dt * (0.09 if p2 else 0.05)
	var r := BOSS_ORBIT_R2 if p2 else BOSS_ORBIT_R
	var want := boss_center + Vector3(cos(bs.orbit) * r, BOSS_ALT + sin(sim_time * 0.6) * 8.0, sin(bs.orbit) * r)
	e.vel = e.vel.lerp((want - e.position).limit_length(48.0 if p2 else 32.0), clampf(dt * 0.8, 0.0, 1.0))
	e.position += e.vel * dt
	var to := player.position - e.position
	var yaw_w := atan2(-to.x, -to.z)
	var y := lerp_angle(e.yaw, yaw_w, clampf(dt * 1.2, 0.0, 1.0))
	var lv := Basis.from_euler(Vector3(0.0, y, 0.0)).inverse() * e.vel
	var sag := Vector3.ZERO
	for i in 4:
		if float(bs.rotors[i]) <= 0.0:
			sag += (DfRender.ROTOR_HUBS[i] as Vector3).normalized()
	e.basis = Basis.from_euler(Vector3(-0.05 + lv.z * 0.004 - sag.z * 0.09 + sin(sim_time * 7.0) * 0.01 * sag.length(), y, lv.x * 0.006 + sag.x * 0.09))
	e.roll_vis = 0.0
	bs.fx_t = maxf(0.0, float(bs.fx_t) - dt)
	bs.smoke_t = float(bs.smoke_t) - dt
	if bs.smoke_t <= 0.0:                 # dead rotors trail black smoke and sparks
		bs.smoke_t = 0.09
		for i in 4:
			if float(bs.rotors[i]) <= 0.0:
				var h := boss_hub(i)
				fx.puff(h + Vector3(randf_range(-3, 3), 2.0, randf_range(-3, 3)), Color(0.12, 0.1, 0.12, 0.8), 5.0, 16.0, 1.4)
				if randf() < 0.35:
					fx.puff(h, Color("ffb000"), 1.0, 2.0, 0.25)
	match String(bs.phase):
		"charge":
			bs.charge = float(bs.charge) + dt / boss_charge_time()
			if bs.charge >= boss_lock_at() and state != "crash":
				bs.phase = "lock"
				bs.aim = player.position
				Sfx.play("laser_charge", -2.0, 0.0)
				_show_msg("CANNON LOCK!", 1.2, "Top speed. Hard turn.")
		"lock":
			bs.charge = float(bs.charge) + dt / boss_charge_time()
			# the lock already LEADS you (the ring sits ahead of your nose): a hard turn throws it off
			var lk_t := clampf(boss_muzzle().distance_to(player.position) / BOSS_BEAM_SPEED, 0.0, 1.2)
			bs.aim = (bs.aim as Vector3).lerp(player.position + player.vel * lk_t, clampf(dt * BOSS_LOCK_FOLLOW, 0.0, 1.0))
			if bs.charge >= 1.0:
				bs.charge = 1.0
				bs.phase = "fire"
				bs.t = 0.0
				bs.parts = []
				bs.beam_t = 0.0
				bs.hit = false
				bs.near = false
				bs.min_d = INF
				_shake = maxf(_shake, 0.9)
				Sfx.play("laser_fire", 2.0, 0.0)
				Sfx.play("explosion_big", -8.0, 0.0)
		"fire":
			bs.t = float(bs.t) + dt
			bs.beam_t = float(bs.get("beam_t", 0.0)) + dt
			if not bs.has("parts"):
				bs.parts = []
			# the gunner LEADS you by the light's flight time: steady flight gets hit; a hard
			# turn swings your future point away faster than the aim can follow (T's dodge)
			var lead_t := clampf(boss_muzzle().distance_to(player.position) / BOSS_BEAM_SPEED, 0.0, 1.2)
			var lead_pt := player.position + player.vel * lead_t
			bs.aim = (bs.aim as Vector3).move_toward(lead_pt, BOSS_TRACK * dt)
			_beam_emit()
			_beam_prune()
			var bpts := boss_beam_pts()
			var bd := boss_beam_dist()
			bs.beam_end = bpts[bpts.size() - 1]
			if float(bs.fx_t) <= 0.0:     # the beam scorches where it ends
				bs.fx_t = 0.07
				var be: Vector3 = bs.beam_end
				if be.y <= world.ground_y(be) + 1.0:
					fx.puff(be + Vector3.UP * 3.0, Color("7fe9ff"), 6.0, 22.0, 0.5)
					if world.ground_y(be) <= 0.5:
						fx.splash(be, 1.2)
			if state != "crash":
				var dist: float = bd[0]
				var hit_r := BOSS_BEAM_R + player.radius
				bs.min_d = minf(float(bs.min_d), dist)
				if dist < hit_r:
					if not bs.hit:
						_show_msg("CANNON HIT!", 0.9)
						Game.say.emit("df_hit", 0)     # priority 0: dropped, not queued (no "hull's crunchy" after a KO)
					bs.hit = true
					_beam_hit(BOSS_BEAM_DPS * dt)
				elif dist < hit_r + BOSS_NEAR_MISS and not bs.near and not bs.hit and bs.t > 0.15:
					bs.near = true                 # it went right past you: a beat of slow motion
					Engine.time_scale = 0.35
					_slowmo_until = Time.get_ticks_msec() + 450
					Sfx.play("dodge", 0.0, 0.0)
			if bs.t >= (BOSS_BEAM_TIME2 if p2 else BOSS_BEAM_TIME):
				bs.phase = "cool"
				bs.t = 0.0
				bs.charge = 0.0
				if not bs.hit and state != "crash":
					if bs.near:
						_show_msg("CLOSE DODGE!", 1.1, "+350")
						score += 350.0
					else:
						_show_msg("DODGED!", 1.0, "+200")
						score += 200.0
					player.boost = minf(100.0, player.boost + 15.0)
		"cool":
			bs.t = float(bs.t) + dt
			if not (bs.get("parts", []) as Array).is_empty():   # the cut-off tail flies on, then lands
				bs.beam_t = float(bs.get("beam_t", 0.0)) + dt
				_beam_prune()
				if bs.t > 1.1:
					bs.parts = []
			if bs.t > 1.2:
				bs.phase = "charge"

## Your bolt hit the gunship at point p. Rotors are weak spots: a bolt within ROTOR_HIT_R of a
## live hub hurts that rotor x2 and the hull x1.5. Elsewhere it is armour (x1).
func _boss_bullet(e: DfPlane, p: Vector3, dmg: float, from: Variant = null) -> void:
	var best := -1
	var bd := ROTOR_HIT_R
	var a: Vector3 = p if from == null else from     # measure along the bolt's whole step
	var ab := p - a
	for i in 4:
		if float(boss_st.rotors[i]) <= 0.0:
			continue
		var h := boss_hub(i)
		var u := 0.0 if ab.length_squared() < 0.001 else clampf((h - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := h.distance_to(a + ab * u)
		if d < bd:
			bd = d
			best = i
	var hull := dmg
	if best >= 0:
		hull = dmg * 1.5
		boss_st.rotors[best] = float(boss_st.rotors[best]) - dmg * 2.0
		fx.puff(p, Color("9df4ff"), 1.5, 4.0, 0.15)
		if float(boss_st.rotors[best]) <= 0.0:
			_rotor_down(e, best)
	if boss != null and e.damage(hull):
		_kill_enemy(e, "player")
	elif boss != null:
		_check_phase2()

func _rotor_down(e: DfPlane, i: int) -> void:
	boss_st.rotors[i] = 0.0
	var h := boss_hub(i)
	fx.explosion(h, 2.4)
	fx.laser_explosion(h)
	score += 300.0
	_shake = maxf(_shake, 1.0)
	Sfx.play("explosion_big", -3.0, 0.0)
	_show_msg("ROTOR DOWN!", 1.1, "+300")
	if e.damage(ROTOR_HULL_DMG):
		_kill_enemy(e, "player")
		return
	_check_phase2()

func _check_phase2() -> void:
	if boss == null or boss_st.get("phase2", false):
		return
	if boss.hp <= boss.max_hp * BOSS_PHASE2_HP or boss_rotors_down() >= 2:
		boss_st.phase2 = true
		_shake = maxf(_shake, 1.4)
		Sfx.play("impact_rumble", -6.0, 0.0)
		_show_msg("PHASE 2", 1.6, "It's enraged: faster cannon, closer orbit")
		Game.say.emit("df_boss_phase2", 2)
		if boss_st.phase == "charge":       # keep the meter where it is on the new, faster clock
			boss_st.charge = minf(float(boss_st.charge), boss_lock_at() - 0.05)

## Beam damage, every frame you are in it: no roll dodge, one hit sound per 0.15 s, a steady
## red flash (not stacked per frame), and a constant shake.
func _beam_hit(v: float) -> void:
	if state == "crash" or state == "over" or tut_on:
		return
	_red_flash = maxf(_red_flash, 0.6)
	_shake = maxf(_shake, 0.5)
	var now := Time.get_ticks_msec()
	if now - int(boss_st.get("snd_ms", 0)) > 150:
		boss_st.snd_ms = now
		Sfx.play("hit", -6.0)
	if player.damage(v):
		_ko_by = "beam"
		_crash()

func _boss_down(e: DfPlane) -> void:
	_take_base(0)
	fx.laser_explosion(e.position)
	for k in 6:
		var j := Vector3(randf_range(-25, 25), randf_range(-10, 15), randf_range(-25, 25))
		fx.blasts.append({"pos": e.position + j, "t": -0.12 * k, "life": 1.2, "size": 5.0 + k * 0.5, "kind": "fire" if k % 2 else "laser"})
	for k in 18:                      # wreckage falls out of the sky
		var a := randf() * TAU
		debris.append({"pos": e.position, "vel": Vector3(cos(a) * randf_range(30, 90), randf_range(20, 90), sin(a) * randf_range(30, 90)),
			"spin": randf() * TAU, "size": randf_range(0.08, 0.22), "trail": PackedVector3Array()})
	score += 2500.0
	_shake = maxf(_shake, 2.0)
	Sfx.play("impact_rumble", -2.0, 0.0)
	_show_msg("BOSS DOWN!", 2.0, "QUAD GUNSHIP destroyed")
	Game.say.emit("df_boss_down", 3)
	Challenges.bump("df_boss")
	boss = null
	boss_st = {}

# =====================================================================
# KO replay + letterbox
# =====================================================================
func _ko_ready() -> bool:
	return Game.df_replays and not rail_on and (demo == "" or demo == "ko" or demo == "boss" or demo == "bossko" or demo == "rings")

func _begin_replay() -> void:
	if not replay.can_play(float(_ko.t)):
		_show_after_replay()
		return
	_replay_back = state
	state = "replay"
	Engine.time_scale = 1.0
	_slowmo_until = 0
	replay.begin(self, _ko)
	if _ko.get("by", "") == "beam":
		_lb_caption.text = "LASERED BY THE QUAD GUNSHIP"
	elif _ko.kind == "crash":
		_lb_caption.text = "WRECKED · WAVE %d" % maxi(wave, 1)
	elif _ko.get("boss", false):
		_lb_caption.text = "BOSS DOWN · QUAD GUNSHIP"
	else:
		_lb_caption.text = "K.O. · WAVE %d CLEAR" % maxi(wave, 1)
	hud.visible = false
	controls.visible = false
	center_msg.modulate.a = 0.0
	sub_msg.modulate.a = 0.0
	Sfx.loop("boost_loop", false)

func _end_replay() -> void:
	if state != "replay":
		return
	replay.end(self)
	state = _replay_back
	hud.visible = true
	controls.visible = true
	_update_camera(0.0)
	_show_after_replay()

func _show_after_replay() -> void:
	if not _after_replay_msg.is_empty():
		_show_msg(_after_replay_msg[0], _after_replay_msg[1], _after_replay_msg[2])
		_after_replay_msg = []

## Tap anywhere to skip the replay.
func _input(event: InputEvent) -> void:
	if state != "replay":
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		_end_replay()
		get_viewport().set_input_as_handled()

## Bars slide in for the KO slow-mo and the replay, out again after.
func _letterbox(delta: float) -> void:
	if _lb_top == null:
		return
	var want := 1.0 if (state == "replay" or _replay_at >= 0.0) else 0.0
	_lb = move_toward(_lb, want, delta * 3.5)
	var e := _lb * _lb * (3.0 - 2.0 * _lb)
	# KO slow-mo: thin bars (12%). Replay: the bars close to a 2.39:1 strip.
	# Phones: no bars at all, the replay is full screen with a REPLAY tag (PC keeps the film look).
	var phone := Game.is_phone()
	var strip_h := 0.0 if phone else (size.y - size.x / LB_RATIO) * 0.5
	var h := 0.0 if phone else size.y * 0.12 * e
	if state == "replay":
		_lb_strip = move_toward(_lb_strip, 1.0, delta * 2.2)
	else:
		_lb_strip = move_toward(_lb_strip, 0.0, delta * 3.0)
	var se := _lb_strip * _lb_strip * (3.0 - 2.0 * _lb_strip)
	h = lerpf(h, strip_h, se)
	_lb_top.visible = h > 0.5
	_lb_bot.visible = h > 0.5
	_lb_top.position = Vector2.ZERO
	_lb_top.size = Vector2(size.x, h)
	_lb_bot.position = Vector2(0.0, size.y - h)
	_lb_bot.size = Vector2(size.x, h)
	_lb_label.visible = state == "replay"
	_lb_caption.visible = state == "replay" and se > 0.6 and not phone
	_lb_rule_t.visible = _lb_caption.visible
	_lb_rule_b.visible = _lb_caption.visible
	if _lb_label.visible:
		_lb_label.position = Vector2(24.0, 96.0) if phone else Vector2(24.0, h - 44.0)
		_lb_label.modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.008)
	_lb_director.visible = _lb_caption.visible and OS.is_debug_build()
	if _lb_director.visible:
		_lb_director.text = replay.director_label()
		_lb_director.position = Vector2(0.0, h - 30.0)
		_lb_director.size = Vector2(size.x - 16.0, 24.0)
	if _lb_caption.visible:
		_lb_caption.modulate.a = clampf((se - 0.6) * 2.5, 0.0, 1.0)
		_lb_caption.position = Vector2(0.0, size.y - h + 18.0)
		_lb_caption.size = Vector2(size.x, 40.0)
		_lb_rule_t.position = Vector2(0.0, h)
		_lb_rule_t.size = Vector2(size.x, 2.0)
		_lb_rule_b.position = Vector2(0.0, size.y - h - 2.0)
		_lb_rule_b.size = Vector2(size.x, 2.0)

# =====================================================================
# End
# =====================================================================
func _finish() -> void:
	state = "over"
	Engine.time_scale = 1.0
	_slowmo_until = 0
	controls.release_all()
	if attract or demo != "":               # the title's demos (and GIF demos) touch no records
		finished.emit("")
		return
	Game.df_run_save = {}                   # the run is over: no checkpoint to continue
	last_end = _end_stats(false)
	var s := int(score)
	var best := s > Game.df_best_score
	Game.df_best_score = maxi(Game.df_best_score, s)
	Game.df_best_wave = maxi(Game.df_best_wave, waves_cleared)
	var reward := Game.end_minigame(waves_cleared >= 1, 0.5 + 0.5 * waves_cleared)
	Challenges.bump("df_matches")
	Game.say.emit("df_over", 3)
	var txt := "Waves survived: %d\nKOs: %d · Score: %d%s\n%s" % [waves_cleared, takedowns, s, "  NEW BEST!" if best else "", reward]
	if not killed_by_ace.is_empty():                # the nemesis hook, at the moment it hurts most
		txt += "\n\nShot down by ACE %s (rank %d).\n%s" % [killed_by_ace.name, int(killed_by_ace.rank), "A hard fight: it grew stronger." if killed_by_ace.get("tenuous", false) else "It barely tried. It will be waiting."]
	finished.emit(txt)

## The end screen's numbers (taken BEFORE the records update, so NEW BEST can be shown).
var last_end := {}
func _end_stats(win: bool) -> Dictionary:
	var s := int(score)
	var prog := bases_down.size() + portals_done.size()
	var best_p := 0
	for row in Game.df_board:
		best_p = maxi(best_p, int(row.get("p", 0)))
	return {"score": s, "time": sim_time, "waves": waves_cleared, "kills": kills, "kos": takedowns, "progress": prog,
		"aces": run_aces.duplicate(), "killer": killed_by_ace.duplicate(), "win": win, "run": run_no,
		"best_score": s > Game.df_best_score and s > 0, "best_wave": waves_cleared > Game.df_best_wave, "best_prog": prog > best_p and prog > 0}

# ---------------------------------------------------------------- THE SHELL's run flow
## The title's ATTRACT demos (DfShell): a silent demo with no HUD, no radio, no records.
## bossko must be able to die (the KO replay); the others fly in god mode.
const ATTRACT_SEED := 5
## CINEMATIC SHOTS (T 2026-12-06: "Use cinematic shots for everything in the video also"):
## the title's demos and montage clips fly a LIVE version of the KO replay director's shots
## (DfReplay._shot_cam: side, front, chase, into_frame, low, overhead, orbit), framed each
## tick round the jet. "two" = a two-shot: the jet in front, the boss / dragon / Queen / mill
## behind it. The camera's heading follows the jet SMOOTHED (CINE_TURN), so loops do not whip it.
const CINE_SHOTS := ["side", "front", "into_frame", "low", "chase", "orbit", "overhead", "two", "wide"]
const CINE_WIDE := 110.0                     # m: the WIDE shot (T: "A few wider shots"): the jet small, the scene big
const CINE_WIDE_RAIL := 64.0
const CINE_D := 32.0                         # m: framing distance (a 9 m jet ~1/5 of the frame)
const CINE_D_RAIL := 24.0                    # m: inside a segment (the walls are close)
const CINE_MIN := 30.0                       # m: no shot comes nearer: < ~28 m the jet sprite hits DfRender's near clip (k > 6) and VANISHES
const CINE_TURN := 2.5                       # 1 / s: the shot heading follows the jet's
var cine := ""                               # the shot ("" = the game camera)
var _cine_t := 0.0
var _cine_flat := Vector3.ZERO
var _cine_fix := Vector3.INF
var _cine_side := 1.0
var _cine_subj := Vector3.INF                # the two-shot's last subject
var cine_lift := 0.0                         # the look point rises by this x the shot distance: the jet sits LOWER in the frame (the logo demo: under the logo)
func cine_shot(kind: String, side := 1.0) -> void:
	cine = kind
	cine_lift = 0.0
	_cine_t = 0.0
	_cine_flat = Vector3.ZERO
	_cine_fix = Vector3.INF
	_cine_subj = Vector3.INF
	_cine_side = side
## The scene's big subject (a boss), for two-shots: or Vector3.INF.
func cine_subject() -> Vector3:
	if boss != null and boss.alive:
		return boss.position
	if queen != null and queen.alive:
		return queen.position
	if drg != null:
		return drg.head
	if mill != null:
		return mill_sail_center()
	if weather.asteroid_active:                  # the falling rock (the ASTEROID clip)
		return weather.asteroid_position()
	if demo == "koi" and not render.koi.fish.is_empty():   # the sky koi's head (the SKY KOI clip)
		return render.koi.spine(render.koi.fish[0], 0.0)[3]
	return Vector3.INF
func _cine_camera(dt: float) -> void:
	_cine_t += dt
	var p := player.position
	var fwd := player.forward()
	var fl := Vector3(fwd.x, 0.0, fwd.z)
	fl = fl.normalized() if fl.length() > 0.1 else (_cine_flat if _cine_flat != Vector3.ZERO else Vector3.FORWARD)
	if _cine_flat == Vector3.ZERO:
		_cine_flat = fl
	_cine_flat = _cine_flat.lerp(fl, clampf(CINE_TURN * dt, 0.0, 1.0)).normalized()
	var flat := _cine_flat
	var right := flat.cross(Vector3.UP).normalized()
	var d := CINE_D_RAIL if rail_on else CINE_D
	var sg := _cine_side
	var u := clampf(_cine_t / 2.5, 0.0, 1.0)
	var cam: Vector3
	var look := p
	var up := Vector3.UP
	var fov := 58.0
	var subj := cine_subject()
	if subj == Vector3.INF:                      # the subject just died / hit: hold on its last spot, no jump mid-shot
		subj = _cine_subj
	_cine_subj = subj
	match cine:
		"side":        # wing-on, tracking; the jet drifts across the frame
			cam = p + right * d * sg + Vector3.UP * d * 0.1 - flat * d * lerpf(0.35, -0.2, u)
		"front":       # head-on, looking back at the jet (and what chases it)
			cam = p + flat * d * 1.1 + Vector3.UP * d * 0.14 + right * d * 0.16 * sg
		"into_frame":  # a fixed camera where the jet is about to be: it flies past
			if _cine_fix == Vector3.INF:
				_cine_fix = p + player.vel * 1.2 + right * d * 0.8 * sg + Vector3.UP * d * 0.18
			cam = _cine_fix
		"low":         # under and to the side, the jet against the sky, pushing in
			cam = p + right * d * lerpf(0.95, 0.7, u) * sg - flat * d * 0.3 + Vector3.DOWN * d * 0.38
			look = p + Vector3.UP * 3.0
			fov = 62.0
		"chase":       # high over the tail, a long lens
			cam = p - flat * d * 1.5 + Vector3.UP * d * 0.45 + right * d * 0.2 * sg
			look = p + flat * d * 0.6
			fov = 48.0
		"orbit":       # a slow arc round the jet
			var ang := _cine_t * 0.55 * sg + 0.8
			cam = p + (right * cos(ang) + flat * sin(ang)) * d * 1.1 + Vector3.UP * d * 0.22
		"overhead":    # a crane from above, the jet pointing up the frame
			cam = p + Vector3.UP * d * lerpf(2.6, 2.0, u) - flat * d * 0.3
			up = flat
			fov = 60.0
		"wide":        # high and far, a wide lens: the jet low in the frame, the scene (or the boss) round it
			var dw := CINE_WIDE_RAIL if rail_on else CINE_WIDE
			cam = p - flat * dw * lerpf(0.5, 0.35, u) + right * dw * 0.8 * sg + Vector3.UP * dw * 0.42
			look = p + flat * dw * 0.45 if subj == Vector3.INF else p.lerp(subj, 0.5)
			fov = 70.0
			var dpw := (p - cam).normalized()    # the jet stays inside 60 % of the half-frame
			var dlw := (look - cam).normalized()
			var ang_w := dpw.angle_to(dlw)
			var max_w := deg_to_rad(fov * 0.5 * 0.6)
			if ang_w > max_w:
				look = cam + dpw.slerp(dlw, max_w / ang_w) * cam.distance_to(p)
		"two":         # the jet in front, the boss behind it (no boss: a high side shot)
			if subj != Vector3.INF:
				var dir := subj - p
				dir.y = 0.0
				dir = dir.normalized() if dir.length() > 1.0 else flat
				cam = p - dir * d * 1.3 + Vector3.UP * d * 0.3 + dir.cross(Vector3.UP) * d * 0.35 * sg
				look = p.lerp(subj, 0.45)
				fov = 62.0
				var dp := (p - cam).normalized()     # a far subject (the koi, the rock high up) must not turn the jet out of frame:
				var dl := (look - cam).normalized()  # the jet stays inside 60 % of the half-frame
				var ang_l := dp.angle_to(dl)
				var max_l := deg_to_rad(fov * 0.5 * 0.6)
				if ang_l > max_l:
					look = cam + dp.slerp(dl, max_l / ang_l) * cam.distance_to(p)
			else:
				cam = p + right * d * 1.2 * sg + Vector3.UP * d * 0.5
	if cine != "into_frame":                     # (into_frame: the jet flies past the lens on purpose)
		var off := cam - p
		if off.length() < CINE_MIN:
			cam = p + (off.normalized() if off.length() > 0.1 else -flat) * CINE_MIN
	if not rail_on:
		cam.y = maxf(cam.y, world.ground_y(cam) + 8.0)
	if cine_lift != 0.0:
		look += up * cam.distance_to(p) * cine_lift
	render.set_camera_frame(cam, look, up, fov)

func attract_run(name: String) -> void:
	attract = true
	cine = ""                                    # the clip / the title picks its shot after this
	debug_orbit = -1.0                           # a montage clip's orbit camera must not stay
	debug_orbit_spin = 0.0
	Game.radio_quiet = true
	Game.sfx_attract_mute = true
	paused = false
	tut_on = false
	start(ATTRACT_SEED)
	autopilot = false
	force_boost = false
	debug_crash_at = -1.0
	if name != "bossko":
		player.max_hp = 1.0e9
		player.hp = 1.0e9
	if name == "warp":                           # the WARP TUNNEL + the prism chase (as --dfseg=4 --dfdemo=rail)
		_enter_rail(DfSegment.WARP)
		start_demo("rail")
	else:
		start_demo(name)
	hud.visible = false
	controls.enabled = false
	controls.release_all()

## ARCADE MONTAGE (T 2026-12-06: "a title screen demo that shows 2-3 second demos in many scenes
## like an arcade screen"): one clip = a demo (or a segment level, "seg"), run on "at" seconds to
## its action, sim only (no frames drawn), behind a hard cut. "orbit" / "spin" = a turning 3D camera.
func attract_clip(c: Dictionary) -> void:
	var seg_z := int(c.get("seg", -1))
	attract_run("rail" if seg_z >= 0 else String(c.get("d", "beach")))
	cine_shot(String(c.get("cam", "side")), float(c.get("side", 1.0)))
	var at := float(c.get("at", 0.0))
	if seg_z >= 0:                               # as --dfseg=Z --dfrailat=AT
		_enter_rail(seg_z)
		if rail_on:
			rail_s = at * RAIL_SPEED
			var sc: Array = seg.script()
			while _seg_next < sc.size() and float(sc[_seg_next][0]) < at:
				_seg_next += 1
			_rail_move(0.0)
			_update_camera(0.0)
		return
	var step := 1.0 / tick_hz
	for k in int(at * tick_hz):
		sim_step(step)
		if cine == "":
			_update_camera(step)                     # (a cine shot is placed ONCE after the skip: it used to "play" during
			                                         # the skip, so into_frame fixed its camera where the jet was at t 0)
		if state == "crash" or state == "over" or state == "replay" or (_replay_at >= 0.0 and sim_time >= _replay_at):
			break                                    # a crash / a KO replay: stop here. NOT on "intro" / "break": the asteroid clip starts in
			                                         # "intro" and the koi demo drops to "break" in tick 1 (both were never skipped on)
	_cam_prev_player = Vector3.INF
	if cine != "" and state != "replay":
		_update_camera(0.0)                          # the shot starts HERE, at the clip's first frame

## A real run (FLY / CONTINUE / FLY AGAIN): a fresh match, or a checkpoint put back (DfRecords).
func begin_run(snap := {}) -> void:
	attract = false
	Game.radio_quiet = false
	Game.sfx_attract_mute = false
	demo = ""
	_demo_t = 0.0
	_demo_phase = ""
	autopilot = false
	force_boost = false
	debug_crash_at = -1.0
	debug_orbit = -1.0
	hud.visible = true
	if DfRecords.valid(snap):
		start(int(snap.seed))
		DfRecords.apply(self, snap)
		_show_msg("RUN %d" % run_no, 2.5, "CONTINUED: %d / 8 DONE" % (bases_down.size() + portals_done.size()))
	else:
		start()
		Game.df_runs += 1
		run_no = Game.df_runs
		var z := clampi(int(Game.dset("zone")), 0, 3) if Game.df_clears > 0 else 0
		if z != 0:                               # START ZONE (unlocked by a cleared run)
			var zc := DfWorld.zone_center(z)
			player.position = Vector3(zc.x, maxf(world.ground_y(zc) + 90.0, 120.0), zc.z)
			var to := DfWorld.center() - player.position
			player.yaw = atan2(-to.x, -to.z)
			player.vel = player.forward() * player.speed
			_cam_pos = player.position + Vector3(0, 8, 34)
			_update_camera(0.0)
		_show_msg("RUN %d" % run_no, 2.5, "4 BASES · 4 PORTALS · THE RAINBOW GATE")
		if not Game.df_tut_done:
			tut_begin()
	Game.start_minigame()
	controls.enabled = true
	checkpoint.emit()

# ---------------------------------------------------------------- 1.0 item 8: the first-run TRAINING
## T's list: "First run: the tutorial runs before the open world, and you can skip it after
## that". ~30 s, one move at a time: steer, climb, boost, drift, spin, laser (a still drone).
## The waves wait (the intro timer holds). Skip: the pause menu. Done once (Game.df_tut_done);
## SETTINGS > PLAY TRAINING plays it again on the next run.
const TUT := [
	{"id": "steer", "title": "STEER", "touch": "DRAG THE LEFT SIDE LEFT AND RIGHT", "keys": "A / D OR LEFT / RIGHT", "pad": "LEFT STICK LEFT / RIGHT", "need": 1.2},
	{"id": "climb", "title": "CLIMB AND DIVE", "touch": "DRAG UP TO CLIMB, DOWN TO DIVE", "keys": "W / S OR UP / DOWN", "pad": "LEFT STICK UP / DOWN", "need": 1.0},
	{"id": "boost", "title": "BOOST", "touch": "HOLD BOOST", "keys": "HOLD SHIFT", "pad": "HOLD RT", "need": 1.0},
	{"id": "drift", "title": "DRIFT: A TIGHT TURN", "touch": "HOLD DRIFT AND STEER", "keys": "HOLD SPACE AND STEER", "pad": "HOLD LT AND STEER", "need": 0.8},
	{"id": "spin", "title": "SPIN: IT DODGES BULLETS", "touch": "TAP SPIN (OR DOUBLE-TAP THE STICK)", "keys": "Q OR E", "pad": "LB OR RB", "need": 1.0},
	{"id": "laser", "title": "LASER: SHOOT THE DRONE", "touch": "AIM AT IT, TAP LASER WHEN THE BOX LOCKS", "keys": "AIM AT IT, TAP L WHEN THE BOX LOCKS", "pad": "AIM AT IT, TAP A WHEN THE BOX LOCKS", "need": 1.0},
	{"id": "lockon", "title": "LOCK-ON: ONE CHAIN, ALL 3", "touch": "HOLD LASER, SWEEP OVER ALL 3, LET GO", "keys": "HOLD L, SWEEP OVER ALL 3, LET GO", "pad": "HOLD A, SWEEP OVER ALL 3, LET GO", "need": 1.0},
	{"id": "goal", "title": "YOUR RUN: 4 BASES + 4 PORTALS", "touch": "MAP AND QUEST HEXES: TOP RIGHT", "keys": "MAP AND QUEST HEXES: TOP RIGHT", "pad": "MAP AND QUEST HEXES: TOP RIGHT", "need": 4.0},
]
## T (2026-12-05): "Tutorial has holes is broken" + "Make sure the drone respawns or doesn't die unless
## it's a laser". Training is SAFE: it starts high (TUT_ALT), you take no damage, and the ground /
## the ceiling bounce you back up (PULL UP!) instead of ending the run. Its drones have TUT_DRONE_HP
## (the guns cannot kill them, the laser can), and come back when lost, left behind or killed by
## anything but the laser. The radio is quiet while it runs.
const TUT_ALT := 150.0          # m over the ground at the start
const TUT_DRONE_HP := 5000.0    # the laser does 9999, a gun bolt does not dent it
const TUT_BEHIND_T := 4.0       # s a drone may sit behind you before it comes back ahead
var tut_on := false
var tut_i := 0
var tut_prog := 0.0
var _tut_drone: DfPlane = null   # the LASER step's drone (and the first of the LOCK-ON three)
var _tut_drones: Array = []      # the live training drones
var _tut_behind := 0.0
var _tut_saves := 0              # PULL UP! bounces (tests)

func tut_begin() -> void:
	tut_on = true
	tut_i = 0
	tut_prog = 0.0
	_tut_drone = null
	_tut_drones = []
	_tut_behind = 0.0
	_tut_saves = 0
	_timer = maxf(_timer, 3.0)
	Game.radio_quiet = true                              # no zone / highway lines over the lesson
	player.position.y = maxf(player.position.y, world.ground_y(player.position) + TUT_ALT)
	player.vel = player.forward() * player.speed
	_cam_pos = player.position + Vector3(0, 8, 34)

func _tut_end() -> void:
	tut_on = false
	Game.df_tut_done = true
	Game.radio_quiet = attract
	for e in _tut_drones:
		enemies.erase(e)
	_tut_drones = []
	_tut_drone = null
	_timer = 3.0

func tut_skip() -> void:
	if not tut_on:
		return
	_tut_end()
	_show_msg("GET READY", 2.5, "the first wave is coming")

## Training: the ground / ceiling sends you back up instead of a crash.
func _tut_save() -> void:
	_tut_saves += 1
	if world.sky_hit(player.position, 20.0):                  # inside a sky isle: back out, turned round
		player.position -= player.forward() * 80.0
		player.yaw += PI
	var g := world.ground_y(player.position)
	player.position.y = maxf(player.position.y, g + 60.0)
	player.pitch = 0.0
	player.vel = player.forward() * player.speed
	_shake = maxf(_shake, 0.3)
	_show_msg("PULL UP!", 1.0, "training: no crash")

## For the shell's panel: {i, n, title, how, k (0..1)}; {} = off.
func tut_step() -> Dictionary:
	if not tut_on or tut_i >= TUT.size():
		return {}
	var st: Dictionary = TUT[tut_i]
	var how := String(st.touch) if DfControls.touch_ui() else (String(st.pad) if not Input.get_connected_joypads().is_empty() else String(st.keys))
	return {"i": tut_i, "n": TUT.size(), "title": st.title, "how": how, "k": tut_prog / float(st.need)}

## n still drones ahead (an arc the sweep can cover), laser-only.
func _tut_spawn(n: int) -> void:
	for e in _tut_drones:
		enemies.erase(e)
	_tut_drones = []
	_tut_behind = 0.0
	var f := player.forward()
	f.y = 0.0
	f = f.normalized() if f.length() > 0.1 else Vector3.FORWARD
	var r := Vector3(-f.z, 0.0, f.x)
	for k in n:
		var side := (float(k) - (n - 1) * 0.5) * 55.0
		var pos := player.position + f * (300.0 + 30.0 * absf(side) / 55.0) + r * side
		pos.y = maxf(player.position.y, world.ground_y(pos) + 60.0)
		_demo_target("drone", pos, true, TUT_DRONE_HP)
		var e: DfPlane = enemies[enemies.size() - 1]
		e.set_meta2("tut", true)
		_tut_drones.append(e)
	_tut_drone = _tut_drones[0] if not _tut_drones.is_empty() else null

## The training drones still up; a drone killed by anything but the laser (it cannot be, but a
## future weapon might) or lost respawns the whole set.
func _tut_drones_check(n: int, dt: float) -> int:
	var down := 0
	var bad := _tut_drones.is_empty()
	var behind := true
	for e in _tut_drones:
		var de: DfPlane = e
		if not de.alive:
			if de.get_meta2("by_laser", false):
				down += 1
			else:
				bad = true
		else:
			var to := de.position - player.position
			if to.length() > 1100.0:
				bad = true
			if to.dot(player.forward()) > 0.0:
				behind = false
	_tut_behind = _tut_behind + dt if behind and down < _tut_drones.size() else 0.0
	if bad or _tut_behind > TUT_BEHIND_T:
		_tut_spawn(n)
		return 0
	return down

func _tut_tick(dt: float) -> void:
	if rail_on or state == "crash" or state == "over":
		return
	var st: Dictionary = TUT[tut_i]
	match String(st.id):
		"steer":
			tut_prog += absf(player.turn) * dt if absf(player.turn) > 0.3 else 0.0
		"climb":
			tut_prog += absf(player.pitch_in) * dt if absf(player.pitch_in) > 0.3 else 0.0
		"boost":
			tut_prog += dt if player.boosting else 0.0
			player.boost = maxf(player.boost, 30.0)          # never empty in training
		"drift":
			tut_prog += dt if player.drift and absf(player.turn) > 0.3 else 0.0
		"spin":
			if player.rolling():
				tut_prog = 1.0
		"laser":
			if not lock.on and _chain.is_empty():
				laser_charge = maxf(laser_charge, 1.0)
			if _tut_drones_check(1, dt) >= 1:
				tut_prog = 1.0
		"lockon":
			if not lock.on and _chain.is_empty():
				laser_charge = maxf(laser_charge, 1.0)
				var dn := _tut_drones_check(3, dt)
				if dn >= 3 and lock.chain_hits >= 3:
					tut_prog = 1.0
				elif dn > 0 and dn < 3:
					_show_msg("ONE CHAIN!", 1.2, "hold, sweep all 3, then let go")
					_tut_spawn(3)                          # a single shot does not count: all 3 in one chain
		"goal":
			tut_prog += dt
	if tut_prog >= float(st.need):
		tut_i += 1
		tut_prog = 0.0
		Sfx.play("hoop", -6.0, 0.0)
		if tut_i < TUT.size():
			match String(TUT[tut_i].id):
				"laser":
					_tut_spawn(1)
				"lockon":
					lock.chain_hits = 0
					_tut_spawn(3)
				_:
					pass
		else:
			_tut_end()
			_show_msg("TRAINING DONE", 2.5, "good luck, pilot")
			Game.radio_say("Training done. Four bases, four portals. Go.")

## The run is WON (VICTORY_AT_HARD: the prism is caught; later: the final boss). The world stops,
## the shell shows victory -> medal -> credits -> the board.
var won := false
func _win() -> void:
	if state == "over":
		return
	won = true
	final_done = true
	state = "over"
	Engine.time_scale = 1.0
	_slowmo_until = 0
	controls.release_all()
	controls.enabled = false
	Sfx.loop("boost_loop", false)
	Game.df_run_save = {}
	last_end = _end_stats(true)
	Game.df_best_score = maxi(Game.df_best_score, int(score))
	Game.df_best_wave = maxi(Game.df_best_wave, waves_cleared)
	Game.end_minigame(true, 1.0 + 0.5 * waves_cleared)
	victory.emit()

func _on_quit() -> void:
	if state == "over" or state == "idle":
		return
	if _quit_armed > 0.0:
		_quit_armed = 0.0
		if state != "crash":
			_crash()
		_finish()
		return
	_quit_armed = 3.0
	quit_button.text = "SURE?"

func stop() -> void:
	Sfx.loop("boost_loop", false)
	## Called when leaving the screen.
	state = "idle"
	Engine.time_scale = 1.0
	_slowmo_until = 0
	if replay.active:
		replay.end(self)
	_replay_at = -1.0
	shock = {}
	debris.clear()
	ast_glance_t = 0.0
	boss = null
	boss_st = {}
	render.clear()
	world = null
	enemies.clear()
	ships.clear()
	projectiles.clear()

# =====================================================================
# Camera + HUD
# =====================================================================
## Star Fox / Burnout chase cam: close behind and a little above, springy, swings out in
## drifts, the horizon rolls with your bank (After Burner), wider FOV on boost.
## Crash = orbit around the wreck.
func _update_camera(dt: float) -> void:
	_shake = maxf(0.0, _shake - dt * 1.8)
	# a SMOOTH shake (sum of sines), not white noise: white noise read as jitter
	var st := sim_time
	var shake_v: Vector3 = Vector3(sin(st * 41.0) + 0.5 * sin(st * 67.0 + 1.3), sin(st * 37.0 + 2.1) + 0.5 * sin(st * 59.0), sin(st * 47.0 + 0.7)) * 0.67 * _shake * 2.5 * SHAKE_K[clampi(int(Game.dset("shake")), 0, 2)]
	if state == "crash":
		_cam_yaw += dt * 0.9
		var cp := _crash_point + Vector3(cos(_cam_yaw) * 70.0, 28.0, sin(_cam_yaw) * 70.0)
		cp.y = maxf(cp.y, world.ground_y(cp) + 6.0)
		render.set_camera(cp + shake_v, _crash_point, 0.0, 70.0)
		return
	var f := player.forward()
	if attract and cine != "":   # the title video: a cinematic shot (T: "Use cinematic shots for everything in the video")
		_cine_camera(dt)
		return
	if debug_orbit >= 0.0:   # screenshot orbit: show the nose / visor
		debug_orbit = fposmod(debug_orbit + debug_orbit_spin * dt, TAU)
		var back := (-f).rotated(Vector3.UP, debug_orbit)
		render.set_camera(player.position + back * 30.0 + Vector3.UP * 6.0, player.position, 0.0, 70.0)
		return
	# 360: the camera's "up" follows the jet's canopy (smoothed), so loops and rolls turn
	# the world around you. The cosmetic bank is followed at 85% (After Burner roll).
	var want_up: Vector3 = (player.basis * Basis(Vector3(0, 0, -1), -player.roll_vis * 0.85)).y
	if player.rolling():
		want_up = _cam_up             # the camera does not spin with a barrel roll: you see the jet roll
	if rail_on and seg != null and seg.zone == DfSegment.WARP:
		# the warp track BANKS into its bends (a roller coaster): the turn over the next 120 m
		var t0: Vector3 = seg.frame_at(rail_s)[1]
		var t1: Vector3 = seg.frame_at(minf(rail_s + 120.0, seg.total()))[1]
		var bank_want := clampf(t0.cross(t1).y * 2.6, -0.55, 0.55)
		_warp_bank = bank_want if dt <= 0.0 else lerpf(_warp_bank, bank_want, 1.0 - exp(-3.0 * dt))
		want_up = (Basis(f, -_warp_bank) * Vector3.UP).normalized()   # lean INTO the turn
	# (near-parallel vectors: slerp's axis is a tiny cross product that rounds to "not normalized")
	# smoothing as 1 - exp(-k dt): the same feel at any tick rate
	_cam_up = want_up.normalized() if dt <= 0.0 or _cam_up.dot(want_up) > 0.99995 else _cam_up.slerp(want_up, 1.0 - exp(-7.0 * dt)).normalized()
	# SRB2 study: the chase camera TRAILS turns (SRB2 turns it at 75 % of the input): it swings
	# round behind the jet a little late, so a turn shows the jet banking across the frame
	_cam_f = f if dt <= 0.0 or _cam_f == Vector3.ZERO or _cam_f.dot(f) < -0.2 else _cam_f.slerp(f, 1.0 - exp(-CAM_TURN_K * dt)).normalized()
	var warp_cam := rail_on and seg != null and seg.zone == DfSegment.WARP
	var desired := player.position - _cam_f * (27.0 if warp_cam else 34.0) + _cam_up * (6.5 if warp_cam else 7.5)   # the warp: closer (the jet reads)
	if player.drift:
		desired += player.vel.normalized().cross(_cam_up) * player.turn * -10.0
	if rail_on and dt > 0.0 and _cam_prev_player != Vector3.INF:
		# a rail level moves you FAST (the warp: 3x): carry the camera with you first, so the
		# smoothing only eases turns and side moves (else it lags v/k m behind: a tiny jet)
		_cam_pos += player.position - _cam_prev_player
	_cam_prev_player = player.position
	_cam_pos = desired if dt <= 0.0 else _cam_pos.lerp(desired, 1.0 - exp(-(4.0 if player.drift else 9.0) * dt))
	# a lagging camera falls far to the side in a long hard drift (the jet slides off screen):
	# keep it within 28 deg of the spot behind the jet, and at least 30 m away
	var off := _cam_pos - player.position
	var back := desired - player.position
	var ang := off.angle_to(back)
	if ang > 0.49:
		off = back.normalized().slerp(off.normalized(), 0.49 / ang) * off.length()
	_cam_pos = player.position + off.normalized() * maxf(off.length(), 30.0)
	_cam_pos.y = maxf(_cam_pos.y, world.ground_y(_cam_pos) + 3.0)
	var stage := player.boost_stage()
	var fov_want: float = (WARP_FOV[1] if dash_on else WARP_FOV[0]) if warp_cam else BOOST_FOV[stage]   # the warp: wide, wider on a DASH
	_cam_fov = lerpf(_cam_fov, fov_want, 1.0 - exp(-4.0 * dt))
	if stage == 3:
		_shake = maxf(_shake, 0.12)
	# long hard drifts swing the camera out; look nearer the jet then, so it stays in frame
	_look_ahead = lerpf(_look_ahead, 30.0 if player.drift else 60.0, 1.0 - exp(-3.0 * dt)) if dt > 0.0 else 60.0
	var look := player.position + f * _look_ahead + _cam_up * 3.0
	if boss != null and boss_st.get("phase", "") == "fire" and state != "crash":
		# the beam is passing close: glance toward it (up to 35%), so you SEE what you dodge
		var bd := boss_beam_dist()
		var gw := clampf(1.0 - (float(bd[0]) - BOSS_BEAM_R) / 140.0, 0.0, 1.0) * 0.35
		if gw > 0.0:
			var d0 := (look - _cam_pos).normalized()
			var d1 := ((bd[1] as Vector3) - _cam_pos).normalized()
			look = _cam_pos + d0.slerp(d1, gw) * 100.0
	if ast_glance_t > 0.0 and weather.asteroid_active:
		# the warning: the camera glances up at the incoming rock (2.4 s, eases in and out),
		# you keep control of the jet the whole time
		var g := ast_glance_t
		var w := smoothstep(0.0, 0.6, g) * smoothstep(2.4, 1.9, g) * 0.75
		var d0 := (look - _cam_pos).normalized()
		var d1 := (weather.asteroid_position() - _cam_pos).normalized()
		look = _cam_pos + d0.slerp(d1, w) * 100.0
	# the look point is smoothed too (it swung straight with the nose: snappy turns); a cut snaps it
	_cam_look = look if dt <= 0.0 or _cam_look == Vector3.INF else _cam_look.lerp(look, 1.0 - exp(-14.0 * dt))
	render.set_camera_frame(_cam_pos + shake_v, _cam_look, _cam_up, _cam_fov)

## T (2026-11-26): dogfight text "yellow with black outlines and fade faster".
## Messages hold for MSG_TIME of their asked time (min 0.45 s) and fade in the last MSG_FADE s.
const MSG_TIME := 0.65
const MSG_FADE := 0.25
const MSG_YELLOW := Color("ffe14a")

## T: "have enemies remaining in the right side top". Jets + kamikazes + ships + the boss.
## Shown during a wave; pops white and big for a moment when the count drops.
var _left_last := -1
var _left_pop := 0.0
func enemies_left() -> int:
	var n := _ships_alive()
	for e in enemies:
		if e.alive:
			n += 1
	return n

func _update_enemies_left(real: float) -> void:
	if enemies_label == null:
		return
	if rings_label != null:
		rings_label.visible = rings.active() and rings.timer >= 0.0 and state in ["wave", "break", "intro"]
		if rings_label.visible:
			rings_label.text = "RINGS %d/%d · %ds" % [rings.next, rings.rings.size(), int(ceil(rings.time_left()))]
			rings_label.add_theme_color_override("font_color", Color("ff4b4b") if rings.time_left() < 6.0 else Color("ffd23f"))
	if rail_on and seg != null:                      # a segment: how far through it you are, not a kill count
		enemies_label.visible = state == "wave" or state == "break"
		enemies_label.text = "%s %d%%" % [seg.theme.name, int(clampf(rail_s / maxf(1.0, rail_total()), 0.0, 1.0) * 100.0)]
		enemies_label.add_theme_color_override("font_color", MSG_YELLOW)
		enemies_label.scale = Vector2.ONE
		return
	var n := enemies_left()
	enemies_label.visible = state == "wave" and n > 0
	if n < _left_last:
		_left_pop = 0.35
	_left_last = n
	_left_pop = maxf(0.0, _left_pop - real)
	enemies_label.text = "ENEMIES LEFT %d" % n
	if progress_label != null:
		progress_label.text = "BASES %d/%d · PORTALS %d/%d" % [bases_down.size(), ZONES, portals_done.size(), ZONES]
	var k := _left_pop / 0.35
	enemies_label.add_theme_color_override("font_color", MSG_YELLOW.lerp(Color.WHITE, k))
	enemies_label.pivot_offset = enemies_label.size * Vector2(1.0, 0.5)
	enemies_label.scale = Vector2.ONE * (1.0 + 0.25 * k)

func _show_msg(text: String, time: float, sub := "") -> void:
	center_msg.text = text
	center_msg.modulate.a = 1.0
	sub_msg.modulate.a = 1.0
	_msg_t = maxf(0.45, time * MSG_TIME)
	sub_msg.text = sub

## THE PRISM CHASE HUD: the distance to the prism and the warp gauge (pixel-true).
func _draw_warp_hud() -> void:
	if not rail_on or seg == null or seg.zone != DfSegment.WARP:
		return
	var font := DfPix.font()
	var gap := maxf(0.0, prism_s - rail_s)
	var txt := "PRISM %d m" % int(gap)
	if prism_out_t >= 0.0:                                     # the catch: the readout says so (no gauge)
		var ct := "PRISM CAUGHT!"
		var cfs := DfPix.size(54)
		var cw := font.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
		var cx := DfPix.snap(Vector2((hud.size.x - cw) * 0.5, 240.0))
		hud.draw_string(font, cx + Vector2(DfPix.PX, DfPix.PX), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color("1a0f3a"))
		hud.draw_string(font, cx, ct, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color("ffe14a") if int(prism_out_t * 6.0) % 2 == 0 else Color("ffe6ff"))
		return
	var fs := DfPix.size(54)
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x0 := DfPix.snap(Vector2((hud.size.x - tw) * 0.5, 240.0))      # under the radio pop-up
	hud.draw_string(font, x0 + Vector2(DfPix.PX, DfPix.PX), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("1a0f3a"))
	hud.draw_string(font, x0, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ffe6ff") if gap > 200.0 else Color("ffe14a"))
	var bw := 360.0
	var bp := DfPix.snap(Vector2((hud.size.x - bw) * 0.5, 264.0))
	hud.draw_rect(Rect2(bp - Vector2(DfPix.PX, DfPix.PX), Vector2(bw, 21.0) + Vector2(DfPix.PX, DfPix.PX) * 2.0), Color("1a0f3a"))
	var fill := roundf(bw * warp_gauge / DfPix.PX) * DfPix.PX
	var steps := 8
	for k in steps:                                       # stepped cyan, not a gradient
		var x1 := bw * k / steps
		var x2 := bw * (k + 1) / steps
		if fill <= x1:
			break
		var col := Color("39c8ff").lerp(Color("e6fff8"), float(k) / steps)
		if dash_on:
			col = col.lerp(Color("ff6ad5"), 0.5)
		hud.draw_rect(Rect2(bp + Vector2(x1, 0), Vector2(minf(x2, fill) - x1, 21.0)), col)
	hud.draw_string(font, bp + Vector2(bw + 12.0, 20.0), "DASH" if warp_gauge > 0.0 else "", HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(27), Color("39c8ff"))

func _update_hud(delta: float) -> void:
	_fit_pixel_hud()
	var real := delta / maxf(Engine.time_scale, 0.01)
	wave_label.text = "WAVE %d" % maxi(wave, 1)
	_update_enemies_left(real)
	score_label.text = "%d" % int(score)
	hp_bar.value = player.hp
	boost_bar.value = player.boost
	# T's bars: the hull ghost (grey) holds 0.5 s after a hit, then drains at 40/s
	if player.hp > _hull_ghost:
		_hull_ghost = player.hp
	elif player.hp < _hull_ghost:
		if _ghost_hp_seen > player.hp + 0.01:
			_ghost_hold = 0.5
		_ghost_hold -= real
		if _ghost_hold <= 0.0:
			_hull_ghost = maxf(player.hp, _hull_ghost - 40.0 * real)
	_ghost_hp_seen = player.hp
	if sheath_meter != null:
		sheath_meter.set_values(laser_charge, laser_ready(), cyan_laser)
		sheath_meter.visible = false                  # T (2026-12-05): "Remove sword meter" (code kept, hidden)
	# T (2026-11-30): "ui needs to be scaled much smaller than the whole screen". On a wide screen
	# the top HUD (bars, katana, wave / score / QUIT, counters) keeps a portrait-like width,
	# top-left, instead of stretching across the whole screen.
	var top_box := boost_bar.get_parent().get_parent() as Control
	if top_box != null:
		var wide: bool = hud.size.x > hud.size.y * 1.05
		top_box.offset_left = 12.0 + Game.safe_lr.x
		top_box.offset_right = -(hud.size.x - HUD_MAX_W) if wide and hud.size.x > HUD_MAX_W else -12.0 - Game.safe_lr.y   # -12 = the scene's margin
	if ko_badge != null:                                # T's KO badge: in the box T drew (IMG_5770): right of
		if hud.size.x > hud.size.y:                         # the jet, ~63-86 % across, 28-69 % down
			ko_badge.size = Vector2(roundf(hud.size.x * 0.23), roundf(hud.size.y * 0.41))
			ko_badge.position = Vector2(roundf(hud.size.x * 0.633), roundf(hud.size.y * 0.28))
		else:                                               # tall: the upper right
			ko_badge.size = Vector2(roundf(hud.size.x * 0.42), roundf(hud.size.y * 0.16))
			ko_badge.position = Vector2(roundf(hud.size.x * 0.55), roundf(hud.size.y * 0.16))
	# web: keep the HUD clear of the notch. NOT by moving the whole HUD layer: the reticles and
	# brackets are drawn on it in game-view coordinates, so shifting it put every marker one notch
	# width beside its target (T's iPhone shot, 2026-11-30). Only the edge items move in.
	hud.offset_left = 0.0
	hud.offset_right = 0.0
	if controls != null:                               # the touch buttons / stick: clear of the notch
		controls.offset_left = Game.safe_lr.x
		controls.offset_right = -Game.safe_lr.y
	if minimap != null:
		var mz := DfMinimap.SIZE
		var wide2: bool = hud.size.x > hud.size.y * 1.05
		if wide2:
			# T (2026-11-30): "widescreen first from now on no vertical, health bars on bottom map
			# and hex bigger above". PC and phone landscape share this bottom-centre cluster:
			#   [ map | hexes ]   (bigger)
			#   [   katana    ]
			#   [    bars     ]   (a quarter of the screen wide)
			controls.ui_scale = 1.3 * btn_k()              # T: "widescreen make mobile buttons larger"
			var kw := WIDE_MAP_K
			var msw := mz * kw
			var cxw := roundf(hud.size.x * 0.5)
			var qww := roundf(hud.size.x * 0.25)
			var bars_h: float = status_bars.custom_minimum_size.y if status_bars != null else 0.0
			var bars_y := hud.size.y - CLUSTER_LIFT_WIDE - bars_h
			if status_bars != null:
				if status_bars.get_parent() != hud:
					status_bars.reparent(hud)
				status_bars.size = Vector2(qww, bars_h)
				status_bars.position = Vector2(cxw - qww * 0.5, bars_y)
			# T (2026-12-05): "Move minimap to top right and the quest screen 25% smaller below aligned
			# to right. Remove sword meter" -> the map in the top-right corner (clear of the notch), the
			# hex panel (the quest screen) at HEX_K under it, both flush right; the bars stay bottom centre.
			var rxw := hud.size.x - TOP_RIGHT_PAD - Game.safe_lr.y
			minimap.scale = Vector2(kw, kw)
			minimap.position = Vector2(roundf(rxw - msw), TOP_RIGHT_PAD)
			if hex_panel != null:
				hex_panel.visible = true
				hex_panel.size = Vector2(roundf(msw * HEX_K * DfHexPanel.ASPECT), roundf(msw * HEX_K))
				hex_panel.position = Vector2(roundf(rxw - hex_panel.size.x), roundf(TOP_RIGHT_PAD + msw + 10.0))
			if progress_label != null:
				progress_label.visible = false               # the hex panel shows it
		elif Game.is_phone():
			# Portrait phone (kept as a fallback; T plays wide now). A bottom-centre cluster:
			# [katana] / [bars] / [map | hexes], in the gap between the stick and the buttons.
			controls.ui_scale = 0.8 * btn_k()              # T: "make buttons smaller mobile"
			var k := 0.82
			var ms := mz * k
			var cx := roundf(hud.size.x * 0.5)
			cx = minf(cx, hud.size.x - controls.block_width() - 8.0 - ms * DfHexPanel.ASPECT - 5.0)   # keep clear of LASER / DRIFT
			# T: "meters can go up a bit and the hex and map dont have to be right on the border"
			var my := hud.size.y - ms - CLUSTER_LIFT
			minimap.scale = Vector2(k, k)
			minimap.position = Vector2(cx - ms - 5.0, my)
			if hex_panel != null:
				hex_panel.visible = true
				hex_panel.size = Vector2(roundf(ms * DfHexPanel.ASPECT), ms)
				hex_panel.position = Vector2(cx + 5.0, my)
			var qw := roundf(hud.size.x * 0.25)
			if status_bars != null:
				if status_bars.get_parent() != hud:
					status_bars.reparent(hud)
				status_bars.size = Vector2(qw, status_bars.custom_minimum_size.y)
				status_bars.position = Vector2(cx - qw * 0.5, my - status_bars.size.y - 12.0)
			if progress_label != null:
				progress_label.visible = false
		else:                                        # PC, tall window: top right (under ENEMIES LEFT)
			minimap.position = Vector2(hud.size.x - mz - 14.0, 235.0)
			if hex_panel != null:
				hex_panel.visible = true
				hex_panel.size = Vector2(roundf(mz * DfHexPanel.ASPECT), mz)
				hex_panel.position = Vector2(hud.size.x - mz * (1.0 + DfHexPanel.ASPECT) - 24.0, 235.0)
	if status_bars != null:
		status_bars.set_values(player.shield / DfPlane.SHIELD_MAX, player.hp / player.max_hp, _hull_ghost / player.max_hp, player.boost / 100.0)
	_msg_t -= real
	center_msg.modulate.a = clampf(_msg_t / MSG_FADE, 0.0, 1.0)
	sub_msg.modulate.a = 1.0 if sub_msg.text == "LOW FLYING!" else center_msg.modulate.a
	if _msg_t < 0.0 and sub_msg.text != "LOW FLYING!":
		sub_msg.text = ""
	_red_flash = maxf(0.0, _red_flash - real * 2.5)
	_white_flash = maxf(_white_flash, weather.flash_amount() * 0.5)
	_white_flash = maxf(0.0, _white_flash - real * 1.6)
	var fk: float = FLASH_K[clampi(int(Game.dset("flash")), 0, 2)]      # SETTINGS: flash strength
	flash_rect.color = Color(1, 1, 1, _white_flash * 0.7 * fk) if _white_flash > _red_flash else Color(0.9, 0.1, 0.1, _red_flash * 0.35 * fk)
	%ViewContainer.modulate = weather.cur.tint
	if _quit_armed > 0.0:
		_quit_armed -= real
		if _quit_armed <= 0.0:
			quit_button.text = "QUIT"
	hud.queue_redraw()

## Markers for enemies (brackets on screen, arrows at the edge when off screen).
func _draw_hud() -> void:
	var pt := DfProf.t0()
	_draw_hud_body()
	_draw_warp_hud()
	DfProf.add("hud draw", pt)
	if DfProf.on and world != null:
		var font := DfPix.font()
		var y := hud.size.y * 0.2
		for line in DfProf.readout():
			hud.draw_string(font, (Vector2(34, y)) + Vector2(DfPix.PX, DfPix.PX), line, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(13), Color(0, 0, 0, 0.85))
			hud.draw_string(font, Vector2(34, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(13), Color("7dffb0"))
			y += 33.0                                 # one pixel-font line

func _draw_hud_body() -> void:
	if world == null or state == "idle" or state == "over":
		return
	var rect := Rect2(Vector2.ZERO, hud.size)
	# edge arrows stay clear of the notch; on-screen markers use the full view (they sit ON targets)
	var arrow_rect := Rect2(Vector2(Game.safe_lr.x, 0.0), hud.size - Vector2(Game.safe_lr.x + Game.safe_lr.y, 0.0))
	var _center := hud.size * 0.5
	var font := DfPix.font()
	var items: Array = []
	for e in enemies:
		if e.alive:
			items.append([e.position, Color("2fa8ff") if e.kind == "boss" else (Color("ff1f4b") if e.kind == "fighter" else Color("ffb000")), 3.0 if e.kind == "boss" else 1.0])
	var near_units: Array = []
	for s in ships:
		if s.alive:
			if s.get("fixed", false):
				var ud: float = s.pos.distance_to(player.position)
				if ud < UNIT_ARROW_RANGE:
					near_units.append([ud, s.pos])
			else:
				items.append([s.pos, Color("d6dde8"), 1.3])
	near_units.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(UNIT_ARROW_MAX, near_units.size()):
		items.append([near_units[k][1], Color("ff4f9e"), 1.0])      # alien ground units: pink, nearest few
	if weather.asteroid_active:
		items.append([weather.asteroid_position(), Color("ff3c00"), 2.2])
	if rings.active() and rings.next < rings.rings.size():
		items.append([rings.rings[rings.next].pos, Color("ffd23f"), 2.0])   # the next ring
	var volcano_marker := false
	if weather.erupting:
		var vp: Vector3 = world.volcano.pos + Vector3(0, world.volcano.height, 0)
		if not rect.grow(-30.0).has_point(render.world_to_screen(vp) * SHRINK):
			items.append([vp, Color("ff6a00"), 1.0])
			volcano_marker = true
	for it in items:
		var sp: Vector2 = render.world_to_screen(it[0]) * SHRINK
		var col: Color = it[1]
		if rect.grow(-30.0).has_point(sp):
			var pr := render.project(it[0])
			var hsz := clampf(render.focal * SHRINK * 9.0 / maxf(pr.z, 1.0), 10.0, 40.0) * float(it[2])
			draw_bracket(sp, hsz, col)
		else:
			_draw_edge_arrow(it[0], col, arrow_rect)
	var tagged: Array = enemies + allies
	for ae in tagged:                                    # NEMESIS ACE (gold) + ALLY (cyan) name tags
		if ae.alive and not ae.ace.is_empty():
			var asp: Vector2 = render.world_to_screen(ae.position) * SHRINK
			if rect.grow(-30.0).has_point(asp):
				var at: String = ae.ace.name if ae.is_ally else "%s  R%d" % [ae.ace.name, int(ae.ace.rank)]
				var aw := font.get_string_size(at, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(14)).x
				hud.draw_string(font, (asp + Vector2(-aw * 0.5, -30)) + Vector2(DfPix.PX, DfPix.PX), at, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(14), Color(0, 0, 0, 0.9))
				hud.draw_string(font, asp + Vector2(-aw * 0.5, -30), at, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(14), Color("39f3ff") if ae.is_ally else Color("ffc83d"))
	# ALLY roster: name + small hull (green, red when low) and shield (orange) bars, T's colours
	var ry := 300.0
	var rx := 34.0 + Game.safe_lr.x
	for al2 in allies:
		if not al2.alive:
			continue
		hud.draw_string(font, (Vector2(rx, ry)) + Vector2(DfPix.PX, DfPix.PX), String(al2.ace.name), HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(12), Color(0, 0, 0, 0.9))
		hud.draw_string(font, Vector2(rx, ry), String(al2.ace.name), HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(12), Color("39f3ff"))
		var bw := 90.0
		hud.draw_rect(Rect2(rx, ry + 4, bw, 4), DfStatusBars.C_GREY)
		hud.draw_rect(Rect2(rx, ry + 4, roundf(bw * al2.shield / ALLY_SHIELD), 4), DfStatusBars.C_ORANGE)
		hud.draw_rect(Rect2(rx, ry + 9, bw, 5), DfStatusBars.C_BLACK)
		var hf: float = al2.hp / al2.max_hp
		hud.draw_rect(Rect2(rx, ry + 9, roundf(bw * hf), 5), DfStatusBars.C_RED if hf < DfStatusBars.LOW else DfStatusBars.C_GREEN)
		ry += 30.0
	# T's lock-on reticle: red corner brackets + center dot. On the gun target when
	# locked, else dim at the aim point. Laser ready: red electric sparks on its target.
	if state != "crash":
		var red := Color("ff1f2e")
		if _target_lock != null:
			var tp: Vector3 = _target_lock.pos
			var sp: Vector2 = render.world_to_screen(tp) * SHRINK
			var pr := render.project(tp)
			var hsz := clampf(render.focal * SHRINK * 10.0 / maxf(pr.z, 1.0), 22.0, 48.0)
			draw_reticle(sp, hsz, red)
		else:
			var ap: Vector2 = render.world_to_screen(player.position + player.forward() * 300.0) * SHRINK
			draw_reticle(ap, idle_reticle_size(), Color(red, 0.55))
		var sweep_ui := lock.on or not lock.locks.is_empty() or lock.fizzle_t > 0.0
		if sweep_ui:
			_draw_lock_ui(red)
		if laser_ready() and laser_target != null and not sweep_ui:
			# cyan armed: every enemy the chain will reach sparks BLUE (normal laser: red)
			var marks: Array = chain_preview if cyan_laser and not chain_preview.is_empty() else [laser_target]
			var mcol := CYAN if cyan_laser else red
			for mk in marks:
				var lp := target_pos(mk)
				var ls: Vector2 = render.world_to_screen(lp) * SHRINK
				var lz := render.project(lp)
				if lz.z > 0.0:
					var lsz := clampf(render.focal * SHRINK * 10.0 / maxf(lz.z, 1.0), 26.0, 52.0) + 6.0
					draw_reticle(ls, lsz, mcol)
					draw_sparks(ls, lsz * 0.85, mcol)
		if cyan_laser and player.alive:      # supercharged: the jet crackles
			var pp := render.project(player.position)
			if pp.z > 0.0:
				var ps: Vector2 = render.world_to_screen(player.position) * SHRINK
				var pr2 := clampf(render.focal * SHRINK * 12.0 / maxf(pp.z, 1.0), 30.0, 90.0)
				hud.draw_circle(ps, pr2 * 0.9, Color(CYAN, 0.08 + 0.05 * sin(Time.get_ticks_msec() * 0.02)))
				draw_sparks(ps, pr2, CYAN)
				draw_sparks(ps + Vector2(randf_range(-pr2, pr2) * 0.4, 0), pr2 * 0.7, Color(0.75, 1.0, 1.0))
	# altimeter: left edge
	var top_y := 150.0
	var bot_y := rect.size.y - 330.0
	var sl := Game.safe_lr.x                            # the notch side (web)
	hud.draw_rect(Rect2(14 + sl, top_y, 10, bot_y - top_y), Color(0, 0, 0, 0.35))
	var g := world.ground_y(player.position)
	var gy := lerpf(bot_y, top_y, clampf(g / CEILING, 0.0, 1.0))
	hud.draw_rect(Rect2(14 + sl, gy, 10, bot_y - gy), Color("ffd23f") if g > 0.0 else Color("21b6ff"))
	var py := lerpf(bot_y, top_y, clampf(player.position.y / CEILING, 0.0, 1.0))
	hud.draw_rect(Rect2(8 + sl, py - 3, 22, 6), Color("ff6a00"))
	hud.draw_string(font, Vector2(8 + sl, top_y - 8), "ALT", HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(16), Color.WHITE)
	if boss != null and boss.alive:
		_draw_beam_glow(rect)
		_draw_boss_meters(rect, font)
	if weather.asteroid_active:
		var left := weather.asteroid_time - weather.asteroid_t
		var txt := "ASTEROID  %.1f" % left
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(26)).x
		hud.draw_string(font, Vector2((rect.size.x - tw) / 2.0, 190.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(26), Color("ff3c00"))

## While the beam fires it is often behind the camera (a good dodge puts the gunship off to
## your side). A blue glow on the screen edge shows where it is; brighter = closer.
func _draw_beam_glow(rect: Rect2) -> void:
	if boss_st.get("phase", "") != "fire":
		return
	var bdg := boss_beam_dist()
	var near: Vector3 = bdg[1]
	var dist: float = bdg[0]
	var k := clampf(1.0 - (dist - BOSS_BEAM_R) / 160.0, 0.0, 1.0)
	if k <= 0.0:
		return
	var p0 := render.project(player.position)
	var p1 := render.project(player.position + (near - player.position).normalized() * 12.0)
	var sd := Vector2(p1.x - p0.x, p1.y - p0.y)
	if p1.z <= 1.0 or sd.length() < 0.01:
		sd = Vector2(-1.0 if randf() < 0.5 else 1.0, 0.0)
	var horiz := absf(sd.x) >= absf(sd.y)
	var depth := (rect.size.x if horiz else rect.size.y) * 0.22
	var fl := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.05)
	for i in 14:
		var t0 := i / 14.0
		var a := (1.0 - t0) * (1.0 - t0) * 0.55 * k * fl
		var c := Color(0.2, 0.6, 1.0, a)
		var w := depth / 14.0
		var r := Rect2()
		if horiz:
			r = Rect2((t0 * depth) if sd.x < 0.0 else (rect.size.x - (t0 * depth) - w), 0, w + 1, rect.size.y)
		else:
			r = Rect2(0, (t0 * depth) if sd.y < 0.0 else (rect.size.y - (t0 * depth) - w), rect.size.x, w + 1)
		hud.draw_rect(r, c)

## Boss meters, top middle: the name, his hull (red) and his cannon charge (blue).
## The charge bar flashes LOCK! when he locks on and FIRING while the beam is out.
func _draw_boss_meters(rect: Rect2, font: Font) -> void:
	var w := rect.size.x * 0.62
	var x := (rect.size.x - w) * 0.5
	var y := 128.0
	var p2: bool = boss_st.get("phase2", false)
	var name_txt := "QUAD GUNSHIP · ENRAGED" if p2 else "QUAD GUNSHIP"
	var nw := font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(20)).x
	var nc := Color(1.0, 0.35 + 0.3 * sin(Time.get_ticks_msec() * 0.012), 0.35) if p2 else Color.WHITE
	hud.draw_string(font, Vector2((rect.size.x - nw) * 0.5, y), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(20), nc)
	y += 8.0
	var hpk := clampf(boss.hp / boss.max_hp, 0.0, 1.0)
	hud.draw_rect(Rect2(x - 3, y - 3, w + 6, 22), Color(0, 0, 0, 0.6))
	hud.draw_rect(Rect2(x, y, w, 16), Color("3a0d18"))
	hud.draw_rect(Rect2(x, y, w * hpk, 16), Color("ff2e4a"))
	hud.draw_rect(Rect2(x, y, w * hpk, 4), Color("ff8fa0"))
	hud.draw_line(Vector2(x + w * BOSS_PHASE2_HP, y - 2), Vector2(x + w * BOSS_PHASE2_HP, y + 18), Color(1, 1, 1, 0.45), DfPix.w(1.0))
	for i in 4:                          # rotor pips, right of the hull bar: cyan = up, red X = down
		var rp := Vector2(x + w + 10.0 + (i % 2) * 14.0, y - 2.0 + (1 - i / 2) * 10.0)
		var up: bool = float(boss_st.rotors[i]) > 0.0
		hud.draw_rect(Rect2(rp, Vector2(10, 8)), Color("2fa8ff") if up else Color("5a1020"))
		if not up:
			hud.draw_line(rp, rp + Vector2(10, 8), Color("ff2e4a"), DfPix.w(2.0))
			hud.draw_line(rp + Vector2(0, 8), rp + Vector2(10, 0), Color("ff2e4a"), DfPix.w(2.0))
	y += 22.0
	var ch: float = boss_st.get("charge", 0.0)
	var phase: String = boss_st.get("phase", "charge")
	var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)
	var cc := Color("2fa8ff")
	if phase == "lock":
		cc = Color("2fa8ff").lerp(Color.WHITE, blink * 0.7)
	elif phase == "fire":
		cc = Color("9df4ff")
	hud.draw_rect(Rect2(x - 3, y - 3, w + 6, 14), Color(0, 0, 0, 0.6))
	hud.draw_rect(Rect2(x, y, w, 8), Color("0d2340"))
	hud.draw_rect(Rect2(x, y, w * (1.0 if phase == "fire" else ch), 8), cc)
	hud.draw_line(Vector2(x + w * boss_lock_at(), y - 2), Vector2(x + w * boss_lock_at(), y + 10), Color(1, 1, 1, 0.6), DfPix.w(1.0))
	var tag := "CANNON"
	var tagc := Color("7fd0ff")
	if phase == "lock":
		tag = "LOCK!"
		tagc = Color(1, 1, 1, 0.5 + 0.5 * blink)
	elif phase == "fire":
		tag = "FIRING"
		tagc = Color("9df4ff")
	hud.draw_string(font, Vector2(x, y + 26), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(16), tagc)

## Off-screen marker: an arrow that slides around the screen border and points at the
## enemy. Direction comes from camera space, so enemies behind you still point the right way.
const ARROW_MARGIN := Vector4(26.0, 118.0, 26.0, 40.0)   # left, top, right, bottom (px)

func _draw_edge_arrow(pos: Vector3, col: Color, rect: Rect2) -> void:
	var v: Vector3 = pos - render.cam_pos
	var dir := Vector2(v.dot(render.cam_right), -v.dot(render.cam_up))
	if v.dot(render.cam_fwd) < 0.0 and dir.length() < v.length() * 0.35:
		dir.y = absf(dir.y) + v.length() * 0.35       # nearly straight behind: bottom edge
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	dir = dir.normalized()
	var inner := Rect2(rect.position + Vector2(ARROW_MARGIN.x, ARROW_MARGIN.y),
		rect.size - Vector2(ARROW_MARGIN.x + ARROW_MARGIN.z, ARROW_MARGIN.y + ARROW_MARGIN.w))
	var c := inner.get_center()
	var tx := (inner.size.x * 0.5) / maxf(absf(dir.x), 0.0001)
	var ty := (inner.size.y * 0.5) / maxf(absf(dir.y), 0.0001)
	var p := c + dir * minf(tx, ty)
	var dist := pos.distance_to(player.position)
	var s := clampf(1.6 - dist / 1200.0, 0.8, 1.5)
	if col == Color("ffb000") and dist < 450.0:            # kamikaze close: pulse
		s *= 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.02)
	var side := dir.orthogonal()
	var tri := PackedVector2Array([p + dir * 16.0 * s, p - dir * 9.0 * s + side * 11.0 * s, p - dir * 9.0 * s - side * 11.0 * s])
	hud.draw_colored_polygon(tri, Color("1a0f2e"))
	var small := PackedVector2Array()
	for q in tri:
		small.append(p + (q - p) * 0.72)
	hud.draw_colored_polygon(small, col)

## LOCK-ON SWEEP UI (docs/lock-on.md). T: "I want the reticle with the two wireframe cubes rotating".
## On each lock: Gamma's marker = TWO WIREFRAME CUBES turning opposite ways (inner red, outer yellow;
## they grow in over 0.17 s; over the last second of the hold both go BLUE, in 4 steps), + its NUMBER.
## The sweep reticle at the aim point: 2 small cubes inside 12 chunky segments = the hold left (5 s;
## cyan: all lit, one gap turning = no cap), LOCK nn beside it, LET GO! over it in the last second.
## A hold that runs out: the outer cubes go grey, grow and fade.
const CUBE_RED := Color("ff1f2e")
const CUBE_YELLOW := Color("ffd800")
const CUBE_BLUE := Color("3a6bff")
func _draw_lock_ui(_red: Color) -> void:
	var cyan_on := lock.cyan if lock.on else lock.chain_cyan
	# T (2026-12-05): "Make the timer in the regular laser hud blink red and yellow and make it yellow
	# to start, blue one is fine" -> normal: YELLOW; the last WARN_T: blinks red / yellow; cyan: as before
	var warn := lock.warning()
	var blink := fmod(Time.get_ticks_msec() * 0.008, 1.0) < 0.5
	var col := CYAN if cyan_on else (CUBE_RED if warn and blink else CUBE_YELLOW)
	# Gamma's timing cue: the cubes go red / yellow -> blue over the last WARN_T (4 flat steps)
	var blue := 0.0
	if warn:
		blue = floorf(clampf((lock.t - (DfLockOn.HOLD_MAX - DfLockOn.WARN_T)) / DfLockOn.WARN_T, 0.0, 1.0) * 4.0) / 4.0
	var c_in := CYAN if cyan_on else CUBE_RED.lerp(CUBE_BLUE, blue)
	var c_out := Color("e8fbff") if cyan_on else CUBE_YELLOW.lerp(CUBE_BLUE, blue)
	var font := DfPix.font()
	for l in lock.locks:
		var lp := target_pos(l.tg)
		var lz := render.project(lp)
		if lz.z <= 0.0:
			continue
		var ls: Vector2 = render.world_to_screen(lp) * SHRINK
		var h := clampf(render.focal * SHRINK * 12.0 / maxf(lz.z, 1.0), 26.0, 52.0)
		var lc := col
		draw_cubes(ls.round(), h * minf(1.0, float(l.age) / DfLockOn.CUBE_GROW), float(l.age), int(l.n), c_in, c_out)
		var num := str(int(l.n))
		var ns := DfPix.size(24)
		var tw := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x
		var np := (ls + Vector2(h * 0.75, -h * 0.75)).round()
		hud.draw_rect(Rect2(np + Vector2(-3, -ns + 1), Vector2(tw + 6, ns + 2)), Color(0.05, 0.03, 0.08, 0.8))
		hud.draw_string(font, np, num, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, lc)
	if lock.fizzle_t > 0.0:
		var fa := lock.fizzle_t / DfLockOn.FIZZLE_T
		for f in lock.fizzle:
			if not _target_alive(f.tg):
				continue
			var fz := render.project(target_pos(f.tg))
			if fz.z <= 0.0:
				continue
			var fs: Vector2 = render.world_to_screen(target_pos(f.tg)) * SHRINK
			var fcs: Array = DfLockOn.cube_corners(2.0 - fa, 3)
			_cube_lines(fs.round(), 30.0 + 40.0 * (1.0 - fa), fcs[1], Color(0.75, 0.72, 0.8, fa))   # lost: the outer cube, grey, grows and fades
	if not lock.on:
		return
	# far down the nose (900 m): the chase cam puts the 300 m point right on the jet, which hid the ring
	var ap: Vector2 = (render.world_to_screen(player.position + player.forward() * 900.0) * SHRINK).round()
	var R := 66.0
	var lit := 12 if lock.cyan else int(ceilf(12.0 * lock.left_k()))
	var gap := int(Time.get_ticks_msec() / 90) % 12
	for k in 12:
		var a0 := -PI * 0.5 + TAU * k / 12.0 + 0.06
		var a1 := a0 + TAU / 12.0 - 0.12
		var on_seg := k < lit and not (lock.cyan and k == gap)
		hud.draw_arc(ap, R, a0, a1, 4, Color(col, 1.0) if on_seg else Color(0.1, 0.08, 0.14, 0.55), DfPix.w(8.0))
	draw_cubes(ap, 30.0, lock.t, 0, c_in, c_out)            # the aim: Gamma's 2 cubes, turning
	var txt := "LOCK %02d" % lock.locks.size()
	var ts := DfPix.size(24)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
	hud.draw_rect(Rect2(ap + Vector2(R + 10.0, -ts * 0.5 - 3.0), Vector2(w + 10.0, ts + 6.0)), Color(0.05, 0.03, 0.08, 0.75))
	hud.draw_string(font, (ap + Vector2(R + 15.0, ts * 0.5 - 2.0)).round(), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, col)
	if lock.cyan:
		var nc := "NO CAP"
		var nw := font.get_string_size(nc, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(20)).x
		hud.draw_string(font, (ap + Vector2(-nw * 0.5, -R - 12.0)).round(), nc, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(20), CYAN)
	elif warn and blink:
		var lg := "LET GO!"
		var lw := font.get_string_size(lg, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(18)).x
		hud.draw_string(font, (ap + Vector2(-lw * 0.5, -R - 12.0)).round(), lg, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(18), Color("fff1c2"))

## Gamma's lock marker: 2 wireframe cubes of the same size, turning opposite ways, drawn flat
## (orthographic) at the target's screen point, h = half the size. Outer yellow under, inner red over.
func draw_cubes(c: Vector2, h: float, age: float, n: int, c_in: Color, c_out: Color) -> void:
	if h < 2.0:
		return
	var cs: Array = DfLockOn.cube_corners(age, n)
	_cube_lines(c, h, cs[1], c_out)
	_cube_lines(c, h, cs[0], c_in)

func _cube_lines(c: Vector2, h: float, corners: PackedVector3Array, col: Color) -> void:
	var k := h / 1.5                                # a turned unit cube reaches ~1.5 across: fit it in h
	var e: Array = DfLockOn.CUBE_EDGES
	for i in range(0, e.size(), 2):
		var a: Vector3 = corners[e[i]]
		var b: Vector3 = corners[e[i + 1]]
		hud.draw_line((c + Vector2(a.x, -a.y) * k).round(), (c + Vector2(b.x, -b.y) * k).round(), col, DfPix.w(3.0))

## Half-size (screen px) of the dim aim reticle: the gun cone on screen / RETICLE_TO_CONE,
## so a target inside the brackets always locks, with a little room to spare.
func idle_reticle_size() -> float:
	return clampf(render.focal * SHRINK * tan(GUN_CONE) / RETICLE_TO_CONE, 20.0, RETICLE_MAX)

func draw_reticle(c: Vector2, h: float, col: Color) -> void:
	var l := h * 0.5
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := c + Vector2(sx * h, sy * h)
			hud.draw_line(corner, corner - Vector2(sx * l, 0), col, DfPix.w(5.0))
			hud.draw_line(corner, corner - Vector2(0, sy * l), col, DfPix.w(5.0))
	hud.draw_circle(c, 5.0, col)

## Electric sparks inside the reticle (new random bolts every frame).
func draw_sparks(c: Vector2, r: float, col: Color) -> void:
	for k in 4:
		var a := randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * randf_range(0.0, r * 0.4)
		var pts := PackedVector2Array([p])
		for i in 4:
			a += randf_range(-1.2, 1.2)
			p += Vector2(cos(a), sin(a)) * r * 0.22
			pts.append(p)
		hud.draw_polyline(pts, Color(1, 1, 1, 0.9) if k == 0 else col, DfPix.w(2.0))

func draw_bracket(c: Vector2, h: float, col: Color) -> void:
	var l := h * 0.45
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := c + Vector2(sx * h, sy * h)
			hud.draw_line(corner, corner - Vector2(sx * l, 0), col, DfPix.w(2.0))
			hud.draw_line(corner, corner - Vector2(0, sy * l), col, DfPix.w(2.0))
