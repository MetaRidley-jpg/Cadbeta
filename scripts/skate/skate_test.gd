class_name SkateTestScene
extends Control
## THE SKATE PHYSICS TEST scene (T 2026-12-05). docs/skate-test.md.
## Open: `godot --path . res://scenes/skate_test.tscn`, `--skate` on the main scene, or `?skate`
## in the web address. Renders at 1/SHRINK resolution with nearest filter (chunky pixels).
## Keys: W / UP push (on a slope = pump), S / DOWN brake, A D / LEFT RIGHT carve + air spin,
## SPACE hold = crouch, release = ollie, S in the air = FAST FALL, R = reset, 1-6 = SPOTS (start, rails, mega ramp, big pipe,
## spine, gap). Grinding: A D = BALANCE. SHIFT / E = BOOST (spends FLOW, pass 4).
## Phone: left thumb stick, right OLLIE, BOOST above it, DRIFT left of it, top right RESET / SPOT.
## Debug: --skdemo[=rails|riders|flip|deck|drift|mega|bigpipe|poses|...] (scripted runs for recordings), --skspot=N, --skflow=N,
## --skpose=NAME (hold a SkateRig pose, board still), --skposecam=YAW[,PITCH,DIST] (a camera round her), --skrigdbg (skin colours),
## --skat=x,z  --skyaw=DEG (start spot). --skscale=K (park scale, default SkatePark.DEFAULT_K; pass 6).

const SHRINK := 3
# THE CAMERA (T 2026-12-07: "More stylized close in camera with fov coming out when you speed up"):
# close and low behind the rider, looking a little AHEAD (the rider sits low in the frame). Speed opens
# the FOV wide and pulls the camera IN a little (half a dolly zoom: the rider keeps its size, the world
# stretches). BOOST / DASH / LAUNCH punch the FOV. The camera carries along with the rider before it
# smooths: no lag at speed (a lagging camera trails v / rate m: 6 m at 36 m/s, the opposite of close).
# THE CAMERA STUDY (T 2026-12-08: "the base game's camera is unnamed PowerPC assembly ... Figure it out"):
# SHAPES read out of the Riders TE decomp assembly (docs/skate-test.md "Camera study"). Our own code and values.
# 1 TWO RIGS: a CALM rig and a FAST rig. Speed blends EVERY field LINEARLY (distance, height, look point,
#   look-ahead, FOV, follow stiffness). 2 STIFFNESS EASES: it loosens fast and tightens slowly.
# 3 TURN SWING: a held turn winds the rig round (dead zone, cap); a long full turn adds a 2nd stage. The rig
#   orbits OUT and looks INTO the turn; let go and it unwinds faster. 4 NO ROLL on a plain carve (the studied
#   game banks only on its ride-along tracks); our drift banks slow in, fast out. 5 A RAIL = a stiffer follow.
const CAM_CALM := {"back": 3.6, "up": 2.0, "look_up": 1.1, "lead": 2.5, "fov": 56.0, "follow": 6.0}
const CAM_FAST := {"back": 2.7, "up": 1.7, "look_up": 1.0, "lead": 5.5, "fov": 100.0, "follow": 9.0}   # FOV VERTICAL: ~127 deg across at 16:9
const CAM_RAIL_STIFF := 2.0                      # x follow stiffness on a rail (ride-along = stiffer)
const FOLLOW_LOOSEN := 8.0                       # 1/s: the stiffness drops fast ...
const FOLLOW_TIGHTEN := 1.5                      # ... and comes back slow (no snap after a landing)
const SWING_DEG := 9.0                           # TURN SWING: full wind = this yaw (deg) ...
const SWING_EXTRA_DEG := 5.0                     # ... + this after a long full turn (2nd stage)
const SWING_WIND := 1.4                          # 1/s x |turn|: full wind in ~0.7 s of full turn
const SWING_UNWIND := 2.5                        # 1/s: no turn = unwind (faster than the wind)
const SWING_DEAD := 0.1                          # |swing| under this = no yaw (no twitch)
const SWING_EXTRA_WIND := 1.6                    # 1/s while the swing sits at full
const SWING_EXTRA_UNWIND := 4.8                  # 1/s once it leaves full
const FOV_KICK := 12.0                          # BOOST / DASH / LAUNCH: a punch, eases out
const CAM_SPEED_LO := 6.0                       # speed band (m/s, x sk) for the rig blend: under = CALM ...
const CAM_SPEED_HI := 32.0                      # ... over = FAST (SkateBoard.CHAIN_MAX: the top of a boost chain)
const DRIFT_CAM_SWING := 1.3                   # DRIFT camera (our own model): swing this far OUT (m) ...
const DRIFT_CAM_ROLL := 7.0                    # ... bank this far INTO the turn (deg) ...
const DRIFT_ROLL_IN := 2.5                     # ... slowly (1/s) ...
const DRIFT_ROLL_OUT := 10.0                   # ... and come back level fast
const DRIFT_FOV_IN := 6.0
## TRICK CAMERA (Riders gameplay frames + the sub-agent review, docs/riders-gameplay-notes.md): no
## cuts (a cut hides the yaw you must fix before landing). A FREE air (it can carve) PULLS OUT
## behind and up; a SET ARC air (LAUNCH / CANNON: its line is fixed) rises to a HIGH SHOT that looks
## DOWN on the rider and the landing ahead. Both hand back to the chase CAM_HANDBACK s before the
## predicted touchdown (a ray down + the fall time), so the landing is always seen from behind.
const PULL_BACK := 2.2                         # free air: this much further back (m, x sk) ...
const PULL_UP := 1.6                           # ... and up
const PULL_AFTER := 0.3                        # ... after this long in the air (s)
const HIGH_UP := 2.0                           # SET ARC air: the high shot sits this high over the rider (m, x sk) ...
const HIGH_BACK := 3.2                         # ... this far behind ...
const HIGH_LOOK := 0.12                        # ... and looks at where the rider will be in this long (s). FIX (T 2026-12-09
											   # "fix the trick cam"): 6 m up + 0.6 s ahead (24 m at 40 m/s) put the rider
											   # tiny on the BOTTOM EDGE of the frame through THE LEDGE's 22 m line drop
const TRICK_FOV := 62.0                        # in a trick air (pull / high) the FOV closes to this (deg, vertical): the
											   # speed rig's 100 deg made the rider a speck
const HIGH_AFTER := 0.25
const CAM_HANDBACK := 0.75                     # back to the chase this long before touchdown (s): 0.4 + the blend
const MODE_IN := 0.5                           # blend in (s)
const MODE_OUT := 0.3                          # blend out (s)
var cam_mode := "chase"                        # chase / pull / high (tests, HUD debug)
var _pull := 0.0
var _high := 0.0                      # ... and squeeze the FOV (deg): the boost punch pays it back

var board: SkateBoard
var cam: Camera3D
var _cam_dir := Vector3.FORWARD
var _hud: Label
var _pop: Label
var _pop_t := 0.0
var _touch: SkateTouch
var _demo := false
var _demo_t := 0.0
var _start := SkatePark.START
var _start_dir := Vector3.FORWARD
var _shake := 0.0
var _dust: CPUParticles3D
var _cam_target := Vector3.ZERO
var _cam_prev_p := Vector3.ZERO                  # the rider last frame: the camera carries along first
var _fov_kick := 0.0
var _cam_lead: float = CAM_CALM.lead
var _cam_follow: float = CAM_CALM.follow     # the follow stiffness now (eases to the rig's)
var _swing := 0.0                                # TURN SWING -1 .. 1 (+ = right)
var _swing2 := 0.0                               # its 2nd stage 0 .. 1
var _demo_loop := 0
var _cam_drift := 0.0                            # -1 .. 1: the drift's side, smoothed
var _cam_roll := 0.0
var _demo_kind := ""
var _demo_boost := false
var _demo_drift := false           # demos: the DRIFT BUTTON
var _no_ac := false                              # --skac=0: SOFT TRICK AUTOCORRECT off (A/B)
var _manual := false                             # --skmanual: no AUTO-ACCELERATE (W pushes again)
var layout: Dictionary
var score := SkateScore.new()
var _spot := 0
var _spot_custom := false
var _combo_lbl: Label
const SECTION_NAMES := false                     # T 2026-12-15: "the names on each section should go away entirely
                                                 # externally": no section / spot banners (code names stay)
var feed := SkateFeed.new()                     # THE FEED: words, axes, rank, banner, sign (docs/riders-gameplay-notes.md)
var _feed_view: FeedView
var course: SkateCourse                         # THE BEAN only: hard turns, sections, BIT arcs
var _bits_mm: MultiMeshInstance3D
var _bal: BalanceBar
var _keys_was := {}
var _flow_bar: FlowBar
var _boost_bar: FlowBar                          # the BOOST gauge (the button spends only this; FLOW = lasting speed)
var _start_flow := 0.0
var _demo_lands := 0
var _demo_land_t := 0.0
var _track := false                             # THE BEAN track (--sktrack, ?skate&track, key T)
var _dbg := false                               # --skdbg
var _dbg_pose := "ride"
var _sidehop := false                           # --sksidehop: the circuit demo side-exits DOME RAIL (away from its wall)
var run: SkateRun                                # THE RUN: out of bounds, laps, the ghost, telemetry -> T's server
var _ghost: Node3D                               # the best lap's rider (THE CIRCUIT)
var _runs_url := ""                              # --skruns=URL / ?runs=URL (else SkateRun.RUNS_URL)
var _run_dump := ""                              # --skrundump=DIR
var _lap_lbl: Label
var _oob_test := -1.0                            # --skoobtest: the demo is thrown off the road once (a frame check)
var _dbg_next := 0.0
var _circuit := false                           # THE CIRCUIT test map (--skcircuit, ?skate&circuit, key T: park > bean > circuit); sets _track too
var _cst := {}                                  # THE CIRCUIT demo: the autopilot's progress (SkateCircuit.steer_seq)
static var _track_toggle := -1                  # key T: survives the scene reload
var _route := PackedVector3Array()              # track demos: the line the autopilot follows
var _boost_full := false                         # BOOST FULL! pops once each time the gauge fills
var _cam_shot := PackedFloat32Array()          # --skcam=x,y,z,lx,ly,lz: a fixed debug camera (map checks)
var _holes := false                            # --skholes: a MAGENTA void + no fog (a hole in the map = magenta under geometry)
var _overview := false                          # --skview=top: a fixed camera high over the track
var _sideview := false                          # --skview=side: a debug camera 7 m to the board's side (trail checks)
var _side_dir := Vector3.ZERO
var _pose_hold := ""                            # --skpose=NAME: hold a RIG pose, board still (SkateRig.POSES)
var _pose_cam := PackedFloat32Array()           # --skposecam=YAW[,PITCH,DIST]: a camera round the rider (0 = in front of the nose)
var wk := SkatePark.DEFAULT_K                   # pass 6: park scale
var sk := sqrt(SkatePark.DEFAULT_K)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.stretch_shrink = SHRINK
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	var sv := SubViewport.new()
	sv.msaa_3d = Viewport.MSAA_DISABLED
	svc.add_child(sv)
	var world := Node3D.new()
	sv.add_child(world)
	_read_args()
	if _circuit:
		_track = true                               # THE CIRCUIT: a track (K 3, course reading, the track camera)
	_build_env(world)
	if _track:
		wk = SkateTrack.K
		sk = sqrt(wk)
		if _circuit:
			layout = SkateCircuit.build_circuit(world)
			_route = SkateCircuit.lap_route()
		else:
			layout = SkateTrack.build(world)
		if SkateTrack.ROUTES.has(_demo_kind) and not _circuit:
			_route = SkateTrack.route(SkateTrack.ROUTES[_demo_kind])
	else:
		layout = SkatePark.build(world, wk)
	board = SkateBoard.new()
	board.autocorrect = not _no_ac
	board.auto_accel = not _manual and (not _demo or _demo_kind == "pin" or _demo_kind == "circuit" or _demo_kind == "wall")   # T: "auto accellerate" (scripted demos keep their own push)
	board.auto_step = false
	if _pose_hold != "":
		board.pose_hold = _pose_hold
		board.auto_accel = false                    # a still board: the pose is the picture
	board.set_world_scale(wk)
	board.rails = layout.rails                      # the world sits at the origin: local = world
	board.pads = layout.pads
	board.launchers = layout.get("launchers", [])
	board.crests = layout.get("crests", [])
	board.hoops = layout.get("hoops", [])
	if _circuit:
		board.fwd_hint = SkateCircuit.road_dir_at   # a head-on barricade hit slides the course way
		board.air_carve = false                     # a spin never bends the line (T: tricks threw her into the bank)
	world.add_child(board)
	cam = Camera3D.new()
	cam.fov = CAM_CALM.fov
	cam.far = 400.0 * wk
	world.add_child(cam)
	if _demo_kind == "wall":                        # WALL GLANCE demo: nose-first at THE DROP straight's right barricade, hands off
		var wi := SkateCircuit.at("THE DROP", 70.0)
		var wd := SkateCircuit.dir(wi)
		_start = SkateCircuit.pos(wi) + wd.cross(Vector3.UP) * 5.0 + Vector3.UP * 0.4
		_start_dir = wd.rotated(Vector3.UP, -deg_to_rad(60.0))
		_spot_custom = true
	_reset()
	_build_hud()
	_build_dust(world)
	if _track:
		course = SkateCourse.new()
		course.setup(layout.paths, layout.get("course", {}))
		_build_course(world)
		course.arc_done.connect(func(): _popup("FULL ARC!", Color(0.45, 0.95, 1)))
		course.bit_taken.connect(func(): Sfx.play("tap", -14.0))
	board.landed.connect(_on_landed)
	_dbg = OS.get_cmdline_user_args().has("--skdbg")
	_sidehop = OS.get_cmdline_user_args().has("--sksidehop")
	if _dbg:
		board.took_off.connect(func(vert): print("DBG off t %.2f line %s vert %s pos %s v %s n %s walls %d" % [_demo_t, board.on_line, vert, board.global_position.snapped(Vector3.ONE * 0.01), board.velocity.snapped(Vector3.ONE * 0.1), board.n.snapped(Vector3.ONE * 0.01), board.get_slide_collision_count()]))
	board.landed.connect(func(c, info):
		if c and info.air > 0.3:
			_demo_lands += 1
			_demo_land_t = _demo_t)
	board.bailed.connect(func(): _popup("BAIL!", Color(1, 0.35, 0.3)))
	score.attach(board)
	score.banked.connect(func(pts, _names, mult): feed.bank(pts, mult))
	score.lost.connect(func(_names): _popup("COMBO LOST", Color(1, 0.35, 0.3)))
	feed.attach(board)                              # the pop grade, LAUNCH, spins, flips, CATCH, grinds = WORDS
	board.boosted.connect(func(): _popup("GRIND DASH!" if board.grind_dashed else ("BOOST CHAIN X%d!" % (board.boost_chain + 1) if board.boost_chain > 0 else "BOOST!"), Color(0.4, 0.9, 1)))
	board.dashed.connect(func(c): _popup("DASH!" if c < 1.0 else "MAX DASH!", Color(1, 0.8, 0.3)))
	board.door_hit.connect(func(): _popup("DOOR SLAM!", Color(1, 0.35, 0.3)))
	for sg in [board.boosted, board.launched]:
		sg.connect(func(): _fov_kick = FOV_KICK)
	board.dashed.connect(func(c): _fov_kick = FOV_KICK * c)
	board.drift_boosted.connect(func(tier): _fov_kick = FOV_KICK * (0.8 if tier == 1 else 1.2))
	board.drift_boosted.connect(func(tier): _popup("DRIFT BOOST!" if tier == 1 else "MAX DRIFT BOOST!", Color(0.3, 0.95, 1) if tier == 1 else Color(1, 0.35, 0.9)))
	board.flow = _start_flow
	board.boost_gauge = _start_flow
	_hook_sound()
	_build_run(world)

func _read_args() -> void:
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("window.location.search", true)
		_track = q is String and String(q).contains("track")
		_circuit = q is String and String(q).contains("circuit")
		if q is String and String(q).contains("runs="):     # ?runs=https://... (T's server; overrides SkateRun.RUNS_URL)
			_runs_url = String(q).get_slice("runs=", 1).get_slice("&", 0).uri_decode()
	if _track_toggle >= 0:
		_track = _track_toggle >= 1
		_circuit = _track_toggle == 2
	for a in OS.get_cmdline_user_args():
		if a == "--sktrack":
			_track = true
		elif a == "--skcircuit":
			_circuit = true
		elif a.begins_with("--skcam="):
			for v in a.trim_prefix("--skcam=").split(","):
				_cam_shot.append(float(v))
			_overview = true
		elif a == "--skholes":
			_holes = true
		elif a == "--skview=top":
			_overview = true
		elif a == "--skview=side":
			_sideview = true
		elif a == "--skdemo" or a.begins_with("--skdemo="):
			_demo = true
			_demo_kind = a.trim_prefix("--skdemo").trim_prefix("=")
			_spot = {"spring": 6, "rails": 1, "riders": 1, "mega": 2, "bigpipe": 3, "low": 2, "sky": 4, "deck": 6, "drift": 7}.get(_demo_kind, 0)
			if _demo_kind == "pin":
				_start_flow = SkateBoard.FLOW_MAX       # THE PIN demo: a BOOST into THE ROLLERS
			if _demo_kind == "riders":
				_start_flow = SkateBoard.FLOW_MAX
			if _demo_kind in ["track", "low", "sky", "deck", "drift", "pin"]:
				_track = true
			if _demo_kind == "circuit" or _demo_kind == "wall":
				_circuit = true
				_track = true
		elif a.begins_with("--skpose="):
			_pose_hold = a.trim_prefix("--skpose=")
		elif a.begins_with("--skposecam="):
			for v in a.trim_prefix("--skposecam=").split(","):
				_pose_cam.append(float(v))
		elif a == "--skrigdbg":
			SkateRig.debug_colors = true            # the auto-skin: one colour per bone
		elif a.begins_with("--skscale="):
			wk = clampf(float(a.trim_prefix("--skscale=")), 0.5, 4.0)
			sk = sqrt(wk)
		elif a.begins_with("--skflow="):
			_start_flow = clampf(float(a.trim_prefix("--skflow=")), 0.0, SkateBoard.FLOW_MAX)
		elif a.begins_with("--skspot="):
			_spot = clampi(int(a.trim_prefix("--skspot=")), 0, 15)   # _reset clamps to the layout
		elif a == "--skac=0":
			_no_ac = true
		elif a == "--skmanual":
			_manual = true
		elif a.begins_with("--skruns="):
			_runs_url = a.trim_prefix("--skruns=")
		elif a == "--skoobtest":
			_oob_test = 2.5                       # OUT OF BOUNDS check: throw the board off the road at this demo time
		elif a.begins_with("--skrundump="):
			_run_dump = a.trim_prefix("--skrundump=")
		elif a.begins_with("--skat="):
			var p := a.trim_prefix("--skat=").split(",")
			if p.size() >= 2:
				_start = Vector3(float(p[0]), 0.35, float(p[1]))
				_spot_custom = true
		elif a.begins_with("--skyaw="):
			var yaw := deg_to_rad(float(a.trim_prefix("--skyaw=")))
			_start_dir = Vector3(-sin(yaw), 0, -cos(yaw))   # 0 = north (-Z), 90 = west
			_spot_custom = true

func _build_env(world: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.72, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.78)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.72, 0.86)
	env.fog_density = 0.0016 if _track else 0.006   # the track: see the floating cubes
	if _holes:
		env.background_color = Color(1, 0, 1)
		env.fog_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	world.add_child(sun)

func _build_hud() -> void:
	_hud = Label.new()
	_hud.add_theme_font_override("font", DfPix.font())
	_hud.add_theme_font_size_override("font_size", DfPix.size(54))
	_hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_hud.add_theme_constant_override("shadow_offset_x", 3)
	_hud.add_theme_constant_override("shadow_offset_y", 3)
	_hud.position = Vector2(36, 30)
	add_child(_hud)
	_lap_lbl = _hud.duplicate() as Label          # LAP + BEST + the ghost delta: top right (the left stack ran into FLOW)
	_lap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lap_lbl.text = ""
	add_child(_lap_lbl)
	_pop = Label.new()
	_pop.add_theme_font_override("font", DfPix.font())
	_pop.add_theme_font_size_override("font_size", DfPix.size(108))
	_pop.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_pop.add_theme_constant_override("shadow_offset_x", 6)
	_pop.add_theme_constant_override("shadow_offset_y", 6)
	_pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pop.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pop.position.y = 150
	add_child(_pop)
	_combo_lbl = Label.new()                        # the live combo, bottom centre
	_combo_lbl.add_theme_font_override("font", DfPix.font())
	_combo_lbl.add_theme_font_size_override("font_size", DfPix.size(54))
	_combo_lbl.add_theme_color_override("font_color", Color(1, 0.92, 0.35))
	_combo_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_combo_lbl.add_theme_constant_override("shadow_offset_x", 3)
	_combo_lbl.add_theme_constant_override("shadow_offset_y", 3)
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_combo_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_combo_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_combo_lbl.position.y -= 150
	add_child(_combo_lbl)
	_feed_view = FeedView.new()
	_feed_view.feed = feed
	_feed_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_feed_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed_view)
	_flow_bar = FlowBar.new()
	_flow_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flow_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flow_bar)
	_boost_bar = FlowBar.new()
	_boost_bar.label = "BOOST"
	_boost_bar.y0 = 330.0                         # the old RUSH slot (T 2026-12-10: "Change RUSH to BOOST")
	_boost_bar.notch = true
	_boost_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boost_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boost_bar)
	_bal = BalanceBar.new()
	_bal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bal)
	var touch_on := Game.is_phone() or OS.get_cmdline_user_args().has("--phone")   # phones + --phone (PC: keys only; the skate boot skips main._debug_setup)
	_touch = SkateTouch.new()
	_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch.visible = touch_on
	add_child(_touch)
	if not touch_on:
		var help := Label.new()
		help.text = ("W PUSH" if _manual else "AUTO  W PUMP") + "  S BRAKE/DASH  Q+A/D DRIFT  A D TURN  AIR: W S FLIP\nSPACE OLLIE  SHIFT BOOST  R RESET  T %s" % ("PARK" if _circuit else ("CIRCUIT" if _track else "TRACK"))   # 2 lines: 1 line ran off both edges
		help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		help.add_theme_font_override("font", DfPix.font())
		help.add_theme_font_size_override("font_size", DfPix.size(54))
		help.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
		help.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		help.position.y -= 110
		help.grow_horizontal = Control.GROW_DIRECTION_BOTH
		add_child(help)

func _reset() -> void:
	_spot = clampi(_spot, 0, layout.spots.size() - 1)
	var sp: Dictionary = layout.spots[_spot]
	var pos: Vector3 = _start if _spot_custom else sp.pos
	var dir: Vector3 = _start_dir if _spot_custom else sp.dir
	if sp.has("wall_n") and not _spot_custom:
		board.place_on_wall(pos, sp.wall_n, dir)
	else:
		board.place(pos, dir, sp.get("speed", 0.0))
	var hd := Vector3(dir.x, 0, dir.z)
	_cam_dir = hd.normalized() if hd.length() > 0.1 else Vector3(sp.wall_n.x, 0, sp.wall_n.z).normalized()
	cam.global_position = pos - _cam_dir * CAM_CALM.back + Vector3.UP * CAM_CALM.up
	_swing = 0.0
	_swing2 = 0.0
	_cam_follow = CAM_CALM.follow
	_cam_target = cam.global_position
	_cam_prev_p = pos
	cam.look_at(pos + Vector3.UP, Vector3.UP)
	_demo_t = 0.0
	_demo_lands = 0
	_cst = {}

func _physics_process(dt: float) -> void:
	_input_to_board(dt)
	board.step(dt)
	if _dbg and board.rig_pose != _dbg_pose:         # --skdbg: the RIG pose changes
		_dbg_pose = board.rig_pose
		print("DBG pose t %.2f %s air %.2f grind %.2f line %s arc %s" % [_demo_t, _dbg_pose, board.air_time, board.grind_time, board.on_line, board.set_arc])
	if _oob_test > 0.0 and _demo_t > _oob_test:
		_oob_test = -1.0
		var ob := board.global_position + board.velocity.normalized().cross(Vector3.UP) * 40.0 + Vector3.UP * 6.0
		board.place(ob, board.velocity, board.speed())
	if run != null:
		run.tick(dt, board)
		_ghost_tick()
	score.tick(dt, board)
	feed.tick(dt, board)
	if course != null:
		var cgain := course.tick(dt, board.global_position, board.velocity)   # BITs fill BOOST only: FLOW = tricks
		board.boost_gauge = minf(SkateBoard.FLOW_MAX, board.boost_gauge + cgain)
		for nm in course.sections_hit(board.global_position, board.velocity):
			if SECTION_NAMES:                    # T 2026-12-15: no section names on screen
				feed.show_banner(nm)
		var td := course.turn_ahead(board.global_position, board.velocity) if board.grounded or board.grinding else 0
		if td != 0:
			feed.warn_turn(td)
	_camera_dir(dt)

## COURSE visuals: BIT gems (one MultiMesh; a taken bit scales to 0) + chevron boards on the
## outside of every hard turn (our own sign: black plate, yellow rim, stepped chevrons).
func _build_course(world: Node3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var gem := BoxMesh.new()
	gem.size = Vector3.ONE * 0.55
	mm.mesh = gem
	var n := 0
	for a in course.arcs:
		n += a.bits.size()
	mm.instance_count = n
	_bits_mm = MultiMeshInstance3D.new()
	_bits_mm.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.45, 0.95, 1.0)
	_bits_mm.material_override = mat
	world.add_child(_bits_mm)
	_tick_bits()
	var tex := ImageTexture.create_from_image(_chevron_img())
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_texture = tex
	cmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var flip_mat := cmat.duplicate()
	flip_mat.uv1_scale = Vector3(-1, 1, 1)      # the same art, pointing the other way
	for t in course.turns:
		var run: PackedVector3Array = t.run
		for i in 3:                               # 3 boards on the outside of the turn's first half, along the road
			var j := clampi(int(run.size() * (0.12 + i * 0.16)), 1, run.size() - 2)
			var p: Vector3 = run[j]
			var d: Vector3 = run[j + 1] - run[j - 1]
			d.y = 0.0
			d = d.normalized()
			var right := d.cross(Vector3.UP).normalized()
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(4.0, 2.0)
			q.mesh = qm
			q.material_override = cmat if t.side < 0 else flip_mat
			world.add_child(q)
			var at: Vector3 = p - right * t.side * (SkateTrack.ROAD_W * 0.5 + 2.5) + Vector3.UP * 1.6
			q.global_position = at
			q.look_at(at + d, Vector3.UP)          # the face looks back at the rider coming in

## The chevron board art (32 x 16 px): black plate, yellow rim, 2 stepped chevrons pointing LEFT.
static func _chevron_img() -> Image:
	var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	var y := Color(1, 0.85, 0.15)
	img.fill(y)
	img.fill_rect(Rect2i(1, 1, 30, 14), Color(0.07, 0.06, 0.1))
	for c in 2:
		var cx := 9 + c * 11
		for r in range(-4, 4):
			var x := cx + absi(r if r >= 0 else r + 1) * 1
			img.fill_rect(Rect2i(x, 8 + r, 3, 1), y)
	return img

func _tick_bits() -> void:
	if _bits_mm == null:
		return
	var mm := _bits_mm.multimesh
	var spin := Time.get_ticks_msec() * 0.003
	var i := 0
	for a in course.arcs:
		for bt in a.bits:
			var bs := Basis(Vector3.UP, spin).rotated(Vector3.RIGHT, 0.6) * (0.0 if bt.taken else 1.0)
			mm.set_instance_transform(i, Transform3D(bs, bt.pos))
			i += 1

## Landing dust: one reused burst of chunky cubes.
func _build_dust(world: Node3D) -> void:
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.one_shot = true
	_dust.amount = 16
	_dust.lifetime = 0.55
	_dust.explosiveness = 1.0
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.14
	_dust.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.82, 0.78)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dust.material_override = mat
	_dust.direction = Vector3.UP
	_dust.spread = 80.0
	_dust.flatness = 0.7
	_dust.initial_velocity_min = 2.0
	_dust.initial_velocity_max = 4.5
	_dust.gravity = Vector3.DOWN * 6.0
	_dust.damping_min = 3.0
	_dust.damping_max = 5.0
	_dust.scale_amount_min = 0.6
	_dust.scale_amount_max = 1.3
	world.add_child(_dust)

func _input_to_board(dt: float) -> void:
	if Input.is_key_pressed(KEY_R) and not _demo:
		_reset()
	var tk := Input.is_key_pressed(KEY_T)
	if tk and not _keys_was.get("t", true) and not _demo:   # T: park > track > circuit > park
		_track_toggle = 2 if (_track and not _circuit) else (0 if _circuit else 1)
		get_tree().reload_current_scene.call_deferred()
	_keys_was["t"] = tk
	for k in 6:                                     # 1-6: spots (on the key press)
		var down := Input.is_key_pressed(KEY_1 + k)
		if down and not _keys_was.get(k, false) and not _demo:
			_go_spot(k)
		_keys_was[k] = down
	var push := 0.0
	var turn := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		push += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		push -= 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		turn -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		turn += 1.0
	var jump := Input.is_key_pressed(KEY_SPACE)
	var boost := Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_E)
	var drift := Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_CTRL)   # DRIFT BUTTON (T 2026-12-14)
	if _touch and _touch.visible:
		push = clampf(push + _touch.stick.y, -1.0, 1.0)
		turn = clampf(turn + _touch.stick.x, -1.0, 1.0)
		jump = jump or _touch.jump
		boost = boost or _touch.boost
		drift = drift or _touch.drift
		_touch.drifting = board.drifting
		_touch.drift_tier = board.drift_tier
		_touch.charge = board.charge
		_touch.boost_ready = board.boost_gauge >= (SkateBoard.GRIND_DASH_COST if board.grinding else SkateBoard.BOOST_COST)
		if _touch.reset_hit:
			_touch.reset_hit = false
			_reset()
		if _touch.spot_hit:
			_touch.spot_hit = false
			_go_spot((_spot + 1) % layout.spots.size())
	if _demo:
		var d := _demo_inputs(dt)
		push = d.x
		turn = d.y
		jump = d.z > 0.5
		boost = _demo_kind == "" and _demo_lands >= 1 and _demo_t > _demo_land_t + 0.6 and _demo_t < _demo_land_t + 0.7   # a FLOW dash
		if _demo_kind == "pin" or _demo_kind == "circuit":
			boost = _demo_boost
		if _demo_kind == "riders":
			boost = (_demo_t > 0.3 and _demo_t < 0.4) or (_demo_t > 1.2 and _demo_t < 1.3) or (board.grinding and board.grind_time > 0.1 and board.grind_time < 0.15)
	if _demo:
		drift = _demo_drift
	board.in_push = push
	board.in_drift = drift
	board.in_boost = boost
	board.in_turn = turn
	board.in_jump = jump

func _go_spot(i: int) -> void:
	_spot = i
	_spot_custom = false
	_reset()
	if SECTION_NAMES:
		feed.show_banner(layout.spots[i].name)

## Grind balance autopilot (demos + tests): lean against the balance.
static func balance_input(b: SkateBoard) -> float:
	return clampf(b.balance * 3.0 + b.balance_v * 1.0, -1.0, 1.0)

## --skdemo: push into the kicker with an ollie at the lip + a 360, then a quarter pipe air.
## =rails: ollie onto the flat rail, balance, pop off the end. =mega: the mega ramp.
## =bigpipe: drop in on the big half pipe and pump. =dash: brake-charge, DASH, kicker (pass 6).
func _demo_inputs(dt: float) -> Vector3:
	_demo_t += dt
	_demo_drift = false
	var t := _demo_t
	if _demo_kind == "wall":
		return Vector3.ZERO                       # hands off: AUTO pushes into the wall
	if _demo_kind == "poses":                       # THE RIG in a real trick flow (T 2026-12-14): CROUCH on each run-up,
		if _demo_loop < 2:                          # a lip pop + 360 (LOOK SPIN), a lip pop + BACKFLIP (BOARD HUG), then the
			if _demo_lands >= 1 and t > _demo_land_t + 1.2:   # FLAT RAIL lane: a set line hands off (HANDSTAND) + a long grind (LAY)
				_demo_loop += 1
				if _demo_loop == 2:
					_go_spot(1)
				else:
					_reset()
				return Vector3.ZERO
			var plz := (SkatePark.KICKER.z - SkatePark.KICKER_L) * wk + 0.27 + board.speed() * 0.03
			if not board.grounded:
				if _demo_loop == 0:
					return Vector3(0, 1.0 if board.air_time > 0.15 and absf(board.air_spin) < TAU - 0.1 else 0.0, 0)
				return Vector3(-1.0 if board.air_time > 0.1 and absf(board.air_flip) < TAU - 0.3 else 0.0, 0, 0)
			return Vector3(1.0 if t < 2.2 * sk else 0.0, 0, 1.0 if t > 1.0 * sk and _demo_lands == 0 and board.global_position.z > plz else 0.0)
		if board.grinding or not board.grounded:
			return Vector3.ZERO                       # hands off: the set line + TRUCKS LOCK
		return Vector3(1.0 if t < 1.6 * sk else 0.0, 0, 1.0 if t > 0.4 * sk and board.global_position.z > 2.0 * wk and t < 3.0 * sk else 0.0)
	if _demo_kind == "rails" or _demo_kind == "riders":   # riders: + BOOST, BOOST CHAIN, GRIND DASH
		if board.grinding:
			if _demo_kind == "rails":                 # RAIL PASS: no balance input (TRUCKS LOCK) + a RAIL HOP in line
				return Vector3(0, 0, 1.0 if board.grind_time < 0.25 and board.global_position.z > -15.0 * wk else 0.0)
			return Vector3(0, balance_input(board), 0)
		var z := board.global_position.z
		return Vector3(1.0 if t < 1.6 * sk else 0.0, 0, 1.0 if t > 0.4 * sk and z > 2.0 * wk and t < 3.0 * sk else 0.0)
	if _demo_kind == "circuit":                     # THE CIRCUIT: a whole lap on AUTO: steer, pop at every kicker lip + THE LEDGE, a 360 in each LAUNCH air
		var clp := board.global_position          # the kit: DOME RAIL, the TRENCH pipe walls, a crest boost
		var cside := 0.0
		var cjump := 0.0
		var si := SkateCircuit.at(SkateCircuit.RAILS[4][1], SkateCircuit.RAILS[4][2])   # DOME RAIL's start
		var s_al := (clp - SkateCircuit.pos(si)).dot(SkateCircuit.dir(si))
		if Vector2(clp.x - SkateCircuit.pos(si).x, clp.z - SkateCircuit.pos(si).z).length() < 110.0 and absf(clp.y - SkateCircuit.pos(si).y) < 8.0 and s_al > -45.0 and s_al < 150.0:   # (any speed: the ENTRY LINE sets the arc, the lane check keeps it lined up)
			cside = SkateCircuit.RAILS[4][4]             # ride DOME RAIL's ENTRY LANE (+5.5): a pop in it = a set line onto the rail
			var s_off := (clp - SkateCircuit.pos(si)).dot(SkateCircuit.dir(si).cross(Vector3.UP))
			cjump = 1.0 if board.grounded and s_al > -12.0 and s_al < -4.0 and absf(s_off - cside) < SkateCircuit.RAIL_ENTRY[2] - 0.3 else 0.0   # only IN the lane (the magnet is contact only)
		var wi := SkateCircuit.at("THE TRENCH", 110.0)
		var w_al := (clp - SkateCircuit.pos(wi)).dot(SkateCircuit.dir(wi))
		if Vector2(clp.x - SkateCircuit.pos(wi).x, clp.z - SkateCircuit.pos(wi).z).length() < 60.0 and absf(clp.y - SkateCircuit.pos(wi).y) < 6.0 and w_al > -20.0 and w_al < 0.0:   # (THE SADDLE crosses 22 m over it)
			cside = -14.0                                # up ONE pipe wall (a weave into both at 36 m/s flew along a wall top)
		var hi := SkateCircuit.at(SkateCircuit.CRESTS[0][0], SkateCircuit.CRESTS[0][1])   # THE RISE's top
		var h_al := (clp - SkateCircuit.pos(hi)).dot(SkateCircuit.dir(hi))
		_demo_boost = board.grounded and board.boost_t <= 0.0 and board.speed() < SkateBoard.AUTO_CRUISE * sk * 1.05 and h_al > -30.0 and h_al < 5.0 and Vector2(clp.x - SkateCircuit.pos(hi).x, clp.z - SkateCircuit.pos(hi).z).length() < 40.0 and absf(clp.y - SkateCircuit.pos(hi).y) < 6.0 and board.speed() > 25.0   # a boost = a crest air
		var hs := SkateCircuit.hoop_side(clp)        # the HOOP chain: thread each ring
		if not is_nan(hs):
			cside = hs
		var cturn := SkateCircuit.steer_seq(board, _route, Vector3.ZERO, _cst, cside, clampi(int(board.speed() * 0.4), 10, 24))   # look further at speed (10 m at 52 m/s overshot the hoop S off the road)
		if _dbg and _demo_t >= _dbg_next:            # --skdbg: a lap trace (1 line a second)
			_dbg_next = floorf(_demo_t) + 1.0
			print("DBG lap t %.0f idx %d pos %s v %.1f %s%s" % [_demo_t, _cst.get("i", 0), clp.snapped(Vector3.ONE * 0.1), board.speed(), "G" if board.grounded else "A", " GRIND" if board.grinding else ""])
		if _sidehop and board.grinding and board.grind_name == "DOME RAIL" and board.grind_time > 1.0 and not board.get_meta("hop_done", false):
			if board.grind_time >= 1.15:
				board.set_meta("hop_done", true)
			return Vector3(0, -1.0, 1.0 if board.grind_time < 1.15 else 0.0)   # stick held AWAY from the wall + a hop
		if not board.grounded:
			return Vector3(0, 1.0 if board.set_arc and board.air_time > 0.15 and absf(board.air_spin) < TAU - 0.1 and board.velocity.y > -6.0 * sk else 0.0, 0)   # spin on LAUNCH airs only: a free air spin bends the line (off the high road)
		var cdr := SkateCircuit.drift_input(board, clp, cturn)   # DRIFT-MATCHED TURNS: every turn in a drift
		if not is_nan(cdr.x):
			_demo_drift = cdr.x <= -0.5                   # the demo drifts on the DRIFT BUTTON (not the brake)
			return Vector3(0.0 if _demo_drift else cdr.x, cdr.y, 0.0)
		var lips: Array = layout.kickers.map(func(k): return {"lip": k.lip, "dir": k.dir, "l": SkateTrack.KICK_L})
		var lgi := SkateCircuit.at("THE LEDGE")
		lips.append({"lip": SkateCircuit.pos(lgi), "dir": SkateCircuit.dir(lgi), "l": 2.0})
		var chold := 0.0
		for lp in lips:
			var rel: Vector3 = board.global_position - lp.lip
			var along: float = rel.dot(lp.dir)
			if absf(rel.dot(lp.dir.cross(Vector3.UP))) < 6.0 and absf(rel.y) < 4.0 and along > -(lp.l + 10.0) and along < -board.speed() * 0.03:
				chold = 1.0                          # hold on the run-up, let go AT the lip (a lip pop)
		return Vector3(0, cturn, maxf(chold, cjump))
	if _demo_kind == "spring":                      # THE SPRING: ollie onto the lead-in, ride up, ONE hop halfway
		if board.rail_hop:
			_demo_loop = 1
		if board.grinding:
			var hy := board.global_position.y
			return Vector3(0, 0, 1.0 if _demo_loop == 0 and hy > 6.0 * wk and hy < 6.6 * wk else 0.0)
		var sz := board.global_position.z
		var rel := (SkatePark.SPRING_C.z + SkatePark.SPRING_LEAD + 7.0) * wk
		return Vector3(1.0 if t < 1.6 * sk else 0.0, 0, 1.0 if t > 0.4 * sk and sz > rel and board.grounded and _demo_loop == 0 and t < 5.0 * sk else 0.0)
	if _demo_kind == "mega":
		var mspin := 1.0 if board.air_time > 0.3 and board.air_time < 0.3 + SkateBoard.wind_time(TAU, SkateBoard.SPIN_RATE) and not board.grounded and board.global_position.z < SkatePark.MEGA_KICK_Z * wk else 0.0
		return Vector3(0, mspin, 0)
	if _demo_kind == "bigpipe":
		return Vector3(1.0 if board.grounded and board.velocity.y < -0.3 else 0.0, 0, 0)
	if _demo_kind == "drift":                       # DRIFT: THE BEND (the left lobe): one drift a loop, let go charged
		var near_d3 := false
		for d in layout.doors:
			near_d3 = near_d3 or board.global_position.distance_to(d.pos) < 30.0
		if (near_d3 or _demo_t > 5.0) and not board.drifting:
			_demo_loop += 1
			_reset()                                  # loop the bend before DOOR 3 (its apex)
			return Vector3.ZERO
		var hold_to := SkateBoard.DRIFT_T1               # (a MAX drift needs 1.8 s: DOOR 3 comes first; the tests cover it)
		var dt_turn := SkateTrack.steer(board, _route, Vector3.ZERO, false, -3.0, 12)
		if board.drifting:
			if board.drift_t < hold_to + 0.05:
				return Vector3(-1.0, dt_turn, 0)          # hold: steer inside the drift (into = tighter)
			return Vector3(0, dt_turn, 0)                 # the bend ends: let go = DRIFT BOOST
		if board.grounded and board.drift_t == 0.0 and _demo_t > 0.3 and absf(dt_turn) > 0.02 and board.speed() > SkateBoard.DRIFT_MIN * board.sk + 3.0:
			return Vector3(-1.0, signf(dt_turn), 0)       # a bend at speed: start a drift
		return Vector3(1.0 if board.grounded else 0.0, dt_turn, 0)
	if _demo_kind == "deck":                        # THE SPLIT: pop = THE LAUNCH (a double backflip) onto THE DECK, then a late pop
		var foot := SkateTrack._main(SkateTrack.SPLIT_U)   # off the end ledge + a FRONTFLIP
		var sdir := SkateTrack.dir_at("main", SkateTrack.SPLIT_U)
		var along := (board.global_position - foot).dot(sdir)
		var de: Array = SkateTrack.deck_ends()
		var to_end := (de[1] as Vector3).distance_to(board.global_position)
		var dside := SkateTrack.SPLIT_SIDE if along < SkateTrack.SPLIT_L else 0.0
		var dturn := SkateTrack.steer(board, _route, Vector3.ZERO, false, dside)
		var djump := 0.0
		if along < SkateTrack.SPLIT_L - board.speed() * 0.1 and along > -40.0:
			djump = 1.0                               # hold on the way in, let go just before the lip
		elif board.global_position.y > SkateTrack.DECK_H - 1.0 and to_end < 20.0:
			djump = 1.0                               # hold to the ledge: let go just after it (a late pop)
		if not board.grounded and board.global_position.y < SkateTrack.DECK_H + 0.5 and _demo_lands >= 2 and board.air_time < 0.1:
			djump = 0.0
		var dpush := 1.0 if board.grounded and (along < -2.0 or along > SkateTrack.SPLIT_L + 2.0) else 0.0
		if not board.grounded and _demo_lands >= 2 and board.air_time > 0.15 and absf(board.air_flip) < TAU - 0.3:
			dpush = 1.0                               # off the ledge: FRONTFLIP
		if not board.grounded and _demo_lands == 1 and board.global_position.y > 4.0 and board.air_flip > -2.0 * TAU + 0.15:
			dpush = -1.0                              # THE LAUNCH (~3 s of air): a DOUBLE BACKFLIP
		return Vector3(dpush, dturn, djump)
	if _demo_kind == "pin":                         # THE PIN on AUTO: weave the pipe walls, drift the hairpin, BOOST over the rollers
		var pp := board.global_position
		var in_pipe := pp.x < SkateTrack.PIN_X + 12.0 and pp.z < SkateTrack.PIPE_Z[0] + 4.0 and pp.z > SkateTrack.PIPE_Z[1] + 12.0
		var pside := (12.0 if fmod(t, 3.0) < 1.5 else -12.0) if in_pipe else 0.0   # up the walls
		if pp.z > -100.0 and pp.x < SkateTrack._main(SkateTrack.PIN_U[0]).x:
			pside = -4.0                              # the left lane to the fork (the kicker at u -1.95 is inside)
		var cannon := pp.x < SkateTrack.PIN_X + 8.0 and pp.z < SkateTrack.CANNON_Z + 40.0 and pp.z > SkateTrack.CANNON_Z - SkateTrack.KICK_L - 2.0
		if cannon:
			pside = 0.0                               # THE CANNON: the centre of the kicker
		var pturn := SkateTrack.steer(board, _route, Vector3.ZERO, false, pside, 3 if in_pipe else 8)
		if cannon and board.grounded:                 # hold the ollie, let go 0.1 s before the lip: LAUNCH
			return Vector3(0, pturn, 1.0 if pp.z > SkateTrack.CANNON_Z - SkateTrack.KICK_L + board.speed() * 0.1 else 0.0)
		if not board.grounded and pp.y > 8.0 and board.set_arc:   # the CANNON arc: a
			if absf(board.air_spin) < 2.0 * TAU - 0.05:   # WIND-UP 720 (slow, then faster), then a BACKFLIP
				return Vector3(0, 1.0, 0)
			if absf(board.air_flip) < TAU - 0.3 and board.velocity.y > -SkateBoard.FLIP_VY * board.sk:
				return Vector3(-1.0, 0, 0)
			if board.flipping and absf(board.air_flip) < TAU - 0.3:
				return Vector3(-1.0, 0, 0)
		var near_pin := pp.z < SkateTrack.PIN_ZH + 6.0 and pp.x > SkateTrack.PIN_X - 6.0 and pp.x < SkateTrack.PIN_X + 2.0 * SkateTrack.PIN_R + 6.0
		if board.drifting:
			return Vector3(-1.0 if near_pin or board.drift_t < SkateBoard.DRIFT_T1 + 0.05 else 0.0, pturn, 0)
		if near_pin and board.grounded and board.drift_t == 0.0 and absf(pturn) > 0.1 and board.speed() > SkateBoard.DRIFT_MIN * board.sk + 3.0:
			return Vector3(-1.0, signf(pturn), 0)   # THE HAIRPIN: drift it
		var on_back := pp.x > SkateTrack.PIN_X + SkateTrack.PIN_R + 10.0 and pp.z < SkateTrack.ROLL_Z[0] + 2.0 and pp.z > SkateTrack.PIN_ZH - 4.0
		_demo_boost = on_back and board.grounded and board.boost_t <= 0.0
		return Vector3(0, pturn, 0)
	if not _route.is_empty():                       # track demos: follow the route, ollie + spin
		var turn := SkateTrack.steer(board, _route, Vector3.ZERO, false, _demo_side())
		var near_door := false
		for d in layout.doors:
			if board.global_position.distance_to(d.pos) < 50.0:
				near_door = true
		var cyc := fmod(t, 2.6)
		var jump := 1.0 if board.grounded and not near_door and t > 1.5 and cyc > 0.2 and cyc < 0.5 else 0.0
		if not board.grounded and board.air_time > 0.12:   # spin: more RUSH = more turns in the same air
			var want := PI * (1.0 + floorf((board.trick_k - 1.0) * 4.0))
			turn = 1.0 if absf(board.air_spin) < want - 0.05 else 0.0
		return Vector3(1.0, turn, jump)
	if _demo_kind == "dash":                        # pass 6: roll, hold the brake 0.8 s (CHARGE), let go = DASH,
		var lz := (SkatePark.KICKER.z - SkatePark.KICKER_L) * wk + 0.27 + board.speed() * 0.03
		var dpush := 1.0 if t < 0.8 else (-1.0 if t < 1.75 else 0.0)   # then a lip pop off the kicker
		return Vector3(dpush, 0, 1.0 if t > 1.8 and board.global_position.z > lz and _demo_lands == 0 else 0.0)
	if _demo_kind == "flip":                        # flips: a lip pop + BACKFLIP, then a lip pop + FRONTFLIP
		var flz := (SkatePark.KICKER.z - SkatePark.KICKER_L) * wk + 0.27 + board.speed() * 0.03
		if not board.grounded:
			var fdir := -1.0 if _demo_lands == 0 else 1.0
			return Vector3(fdir if board.air_time > 0.1 and absf(board.air_flip) < TAU - 0.3 else 0.0, 0, 0)
		if _demo_lands == 1 and t > _demo_land_t + 1.0:   # come back round to the kicker: hold the dash
			return Vector3(0, 0, 0)
		return Vector3(1.0 if t < 2.2 * sk else 0.0, 0, 1.0 if t > 1.0 * sk and _demo_lands == 0 and board.global_position.z > flz else 0.0)
	# pass 4: release AT the kicker lip (a PERFECT lip pop), a 360, then a FLOW boost.
	var lip_z := (SkatePark.KICKER.z - SkatePark.KICKER_L) * wk + 0.27 + board.speed() * 0.03
	var push := 1.0 if t < 2.2 * sk or (_demo_lands >= 1 and t < _demo_land_t + 5.0 * sk) else 0.0
	var jump := 1.0 if t > 1.0 * sk and _demo_lands == 0 and board.global_position.z > lip_z else 0.0
	var spin_to := deg_to_rad(116.0) if _demo_kind == "ac" else TAU - 0.1   # =ac: let a 120 go (AUTOCORRECT; A/B with --skac=0)
	var turn := (0.5 if _demo_kind == "ac" else 1.0) if not board.grounded and _demo_lands == 0 and board.air_time > 0.15 and absf(board.air_spin) < spin_to else 0.0
	if _demo_lands >= 1 and t < _demo_land_t + 3.0 * sk and board.grounded:   # after the 360: steer back to north (-Z)
		var h := Vector3(board.velocity.x, 0, board.velocity.z)
		if h.length() > 1.0:
			var err := h.signed_angle_to(Vector3.FORWARD, Vector3.UP)
			turn = clampf(-err * 2.0, -1.0, 1.0)
	return Vector3(push, turn, jump)

## Track demos: which side of the road (m, + = right) to take through the doors.
func _demo_side() -> float:
	for d in layout.doors:
		if board.global_position.distance_to(d.pos) < 45.0:
			return SkateTrack.with_spin_side(d)
	return 0.0

## Physics tick: which way the camera looks (follows the motion, not the nose).
func _camera_dir(dt: float) -> void:
	var v := board.velocity
	var h := Vector3(v.x, 0, v.z)
	if (board.grounded or board.grinding or board.rail_hop) and h.length() > 1.0:   # a RAIL HOP is still on the line
		_cam_dir = _cam_dir.slerp(h.normalized(), minf(1.0, (2.5 if board.drifting else 4.0) * dt)).normalized()   # a drift: the camera lags = swings out
	elif board.grounded and h.length() <= 1.0 and v.length() < 0.5:
		var nose := -board.board.z
		nose.y = 0.0
		if nose.length() > 0.1:
			_cam_dir = _cam_dir.slerp(nose.normalized(), minf(1.0, 2.0 * dt)).normalized()

## Render frame: place the camera from the INTERPOLATED skater (smooth on 120 Hz screens).
func _camera(dt: float) -> void:
	if _overview and _cam_shot.size() == 6:
		cam.fov = 70.0
		cam.global_position = Vector3(_cam_shot[0], _cam_shot[1], _cam_shot[2])
		cam.look_at(Vector3(_cam_shot[3], _cam_shot[4], _cam_shot[5]), Vector3.UP)
		return
	if _overview:
		cam.fov = 62.0
		if _circuit:                                # THE CIRCUIT is long (north-south): straight down from high up
			cam.global_position = Vector3(-55, 720, -190)
			cam.look_at(Vector3(-55, 0, -191), Vector3.UP)
			return
		cam.global_position = Vector3(0, 215, 205)
		cam.look_at(Vector3(0, 0, 15), Vector3.UP)
		return
	var p := board.render_pos()
	if not _pose_cam.is_empty():                  # --skposecam: round the rider, 0 = in front of the nose
		var nose := -board.board.z
		nose = Vector3(nose.x, 0, nose.z).normalized()
		var cd := nose.rotated(Vector3.UP, deg_to_rad(_pose_cam[0]))
		var pit := deg_to_rad(_pose_cam[1] if _pose_cam.size() > 1 else 12.0)
		var dist := _pose_cam[2] if _pose_cam.size() > 2 else 3.2
		var aim := p + Vector3.UP * 0.55
		cam.fov = 50.0
		cam.global_position = aim + (cd * cos(pit) + Vector3.UP * sin(pit)) * dist
		cam.look_at(aim, Vector3.UP)
		return
	if _sideview:                                 # debug: from the side, the travel line slowly followed
		var vh := Vector3(board.velocity.x, 0, board.velocity.z)
		if vh.length() > 1.0:
			_side_dir = vh.normalized() if _side_dir == Vector3.ZERO else _side_dir.slerp(vh.normalized(), minf(1.0, 1.5 * dt)).normalized()
		var sd := _side_dir.cross(Vector3.UP) if _side_dir != Vector3.ZERO else Vector3.RIGHT
		cam.fov = 60.0
		cam.global_position = p + sd * 7.0 + Vector3.UP * 3.0 - _side_dir * 2.0
		cam.look_at(p - _side_dir * 2.5, Vector3.UP)
		return
	var k := cam_speed_k(board.speed(), board.sk)
	var rig := cam_rig(k)
	var on := (board.grounded or board.grinding) and not board.drifting   # the drift has its own camera
	var sw := swing_step(_swing, _swing2, board.in_turn if on else 0.0, dt)
	_swing = sw.x
	_swing2 = sw.y
	var d := _cam_dir.rotated(Vector3.UP, -deg_to_rad(swing_deg(_swing, _swing2)))   # + = right: orbit out, look in
	_cam_target += p - _cam_prev_p                  # carry along (no lag at speed), then smooth
	_cam_prev_p = p
	var target: Vector3 = p - d * rig.back + Vector3.UP * rig.up
	_cam_drift = lerpf(_cam_drift, board.drift_dir if board.drifting else 0.0, 1.0 - exp(-4.0 * dt))
	target -= d.cross(Vector3.UP) * _cam_drift * DRIFT_CAM_SWING   # out of the turn: see the slide
	if board.vert_air:                              # vert: pull back and up, see the whole air
		target += (Vector3.UP * 1.5 - d * 1.5) * sk
	var air := not board.grounded and not board.grinding and not board.rail_hop and board.bail_t <= 0.0   # a hop: chase
	var t_hit := (board.line_left() if board.on_line else time_to_ground(ground_below(board), board.velocity.y)) if air else 0.0
	cam_mode = cam_air_mode(air and not board.vert_air, board.set_arc, board.air_time, t_hit)
	_pull = move_toward(_pull, 1.0 if cam_mode == "pull" else 0.0, dt / (MODE_IN if cam_mode == "pull" else MODE_OUT))
	_high = move_toward(_high, 1.0 if cam_mode == "high" else 0.0, dt / (MODE_IN if cam_mode == "high" else MODE_OUT))
	var pk := _pull * _pull * (3.0 - 2.0 * _pull)   # eased blends
	var hk := _high * _high * (3.0 - 2.0 * _high)
	target += (Vector3.UP * PULL_UP - d * PULL_BACK) * sk * pk
	var vh := Vector3(board.velocity.x, 0, board.velocity.z)
	var hs := high_shot(p, vh, d, sk)
	target = target.lerp(hs[0], hk)
	var follow_to: float = rig.follow * (CAM_RAIL_STIFF if board.grinding or board.rail_hop else 1.0)
	_cam_follow = lerpf(_cam_follow, follow_to, 1.0 - exp(-(FOLLOW_TIGHTEN if follow_to > _cam_follow else FOLLOW_LOOSEN) * dt))
	_cam_target = _cam_target.lerp(target, 1.0 - exp(-_cam_follow * dt))
	_cam_target.y = maxf(_cam_target.y, 0.6)
	_shake = maxf(0.0, _shake - dt * 2.5)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * _shake * 0.35
	cam.global_position = _cam_target + jolt
	var lead_to: float = rig.lead if (board.grounded or board.grinding or board.rail_hop) else CAM_CALM.lead * 0.4
	_cam_lead = lerpf(_cam_lead, lead_to, 1.0 - exp(-3.0 * dt))   # air: look back at the rider (big airs, flips)
	var eye: Vector3 = p + Vector3.UP * rig.look_up
	var look := eye + d * _cam_lead
	look = look.lerp(hs[1], maxf(hk, pk))           # both trick shots look AT the rider (a hair ahead): T's phone
	                                                # (2026-12-10): a free drop off THE LEDGE fell out of the frame
	if _track:                                      # K 3 doors are 7.5 m tall: never film the inside of a wing
		cam.global_position = cam_clear(board, eye, cam.global_position)
	var roll_to := -_cam_drift * DRIFT_CAM_ROLL     # a plain carve does not bank (the study)
	_cam_roll = lerpf(_cam_roll, roll_to, 1.0 - exp(-(DRIFT_ROLL_IN if absf(roll_to) > absf(_cam_roll) else DRIFT_ROLL_OUT) * dt))
	if cam.global_position.distance_to(look) > 0.5:
		cam.look_at(look, Vector3.UP)
		cam.rotate_object_local(Vector3.BACK, deg_to_rad(_cam_roll))   # bank
	_fov_kick *= exp(-3.0 * dt)
	var fov_to: float = lerpf(rig.fov + _fov_kick - absf(_cam_drift) * DRIFT_FOV_IN, TRICK_FOV, maxf(pk, hk))   # a trick air: tight
	cam.fov = lerpf(cam.fov, fov_to, 1.0 - exp(-(5.0 if fov_to > cam.fov else 2.0) * dt))   # opens fast, closes slow

## CAMERA CLEAR: pull the camera in front of a solid thing between it and the rider. The INVISIBLE
## barricade walls (group "skate_wall", 40 m tall) are SEEN THROUGH: on T's phone the ray hit one and
## put the camera INSIDE the rider. A hit closer than CAM_MIN_CLEAR to the rider lifts the camera instead.
const CAM_MIN_CLEAR := 2.0
static func cam_clear(b: SkateBoard, eye: Vector3, want: Vector3) -> Vector3:
	var ex: Array[RID] = [b.get_rid()]
	var space := b.get_world_3d().direct_space_state
	for _i in 4:
		var q := PhysicsRayQueryParameters3D.create(eye, want, b.collision_mask, ex)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return want
		var o: Object = hit.collider
		if o is Node and (o as Node).is_in_group("skate_wall"):
			ex.append(hit.rid)
			continue
		var hp: Vector3 = hit.position
		if hp.distance_to(eye) >= CAM_MIN_CLEAR:
			return hp.lerp(eye, 0.15)
		return eye + Vector3.UP * CAM_MIN_CLEAR * 1.2   # too close: over the rider, looking down
	return want

## The HIGH SHOT: [camera spot, look point] for a rider at p moving vh (horizontal), camera heading d.
static func high_shot(p: Vector3, vh: Vector3, d: Vector3, s: float) -> Array:
	return [p + Vector3.UP * HIGH_UP * s - d * HIGH_BACK * s, p + vh * HIGH_LOOK]

## The camera mode in the air: "pull" (a free air), "high" (a SET ARC air), "chase" near touchdown / on the ground.
static func cam_air_mode(air: bool, set_arc: bool, air_t: float, t_hit: float) -> String:
	if not air or t_hit < CAM_HANDBACK:
		return "chase"
	if set_arc:
		return "high" if air_t >= HIGH_AFTER else "chase"
	return "pull" if air_t >= PULL_AFTER else "chase"

## Height (m) of the board over the ground under it (a ray straight down); INF = nothing under it.
static func ground_below(b: SkateBoard) -> float:
	var from := b.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 200.0, b.collision_mask, [b.get_rid()])
	var hit := b.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return INF
	return from.y - (hit.position as Vector3).y - SkateBoard.RADIUS

## Seconds until a fall of h metres at vertical speed vy (+ = up) lands (falling gravity; the apex
## hang makes the real air a bit longer, so this hands back EARLY, never late).
static func time_to_ground(h: float, vy: float) -> float:
	if h == INF:
		return INF
	var g := SkateBoard.G * SkateBoard.FALL_K
	return (vy + sqrt(maxf(0.0, vy * vy + 2.0 * g * maxf(h, 0.0)))) / g

## The rig for a speed share k: every field of CAM_CALM lerped LINEARLY toward CAM_FAST.
static func cam_rig(k: float) -> Dictionary:
	var r := {}
	for key in CAM_CALM:
		r[key] = lerpf(CAM_CALM[key], CAM_FAST[key], k)
	return r

## TURN SWING step: (swing, stage 2) -> new (swing, stage 2). A held turn winds up; no turn unwinds faster.
static func swing_step(s: float, s2: float, turn: float, dt: float) -> Vector2:
	if absf(turn) >= SWING_DEAD:
		s = clampf(s + turn * SWING_WIND * dt, -1.0, 1.0)
	else:
		s = move_toward(s, 0.0, SWING_UNWIND * dt)
	if absf(s) >= 1.0 and absf(turn) >= SWING_DEAD:
		s2 = minf(1.0, s2 + SWING_EXTRA_WIND * dt)
	else:
		s2 = maxf(0.0, s2 - SWING_EXTRA_UNWIND * dt)
	return Vector2(s, s2)

## The swing's yaw in degrees (+ = right). Under SWING_DEAD: none.
static func swing_deg(s: float, s2: float) -> float:
	if absf(s) < SWING_DEAD:
		return 0.0
	return signf(s) * (absf(s) * SWING_DEG + s2 * SWING_EXTRA_DEG)

## The camera's speed share 0..1, LINEAR (the study): CAM_SPEED_LO .. CAM_SPEED_HI x the world speed scale.
static func cam_speed_k(spd: float, s: float) -> float:
	return clampf((spd - CAM_SPEED_LO * s) / ((CAM_SPEED_HI - CAM_SPEED_LO) * s), 0.0, 1.0)

## The FOV for a speed share (before the BOOST / DASH / LAUNCH punch).
static func cam_fov(k: float) -> float:
	return lerpf(CAM_CALM.fov, CAM_FAST.fov, k)

func _process(dt: float) -> void:
	_camera(dt)
	var state := "GROUND"
	if board.bail_t > 0.0:
		state = "BAIL"
	elif board.drifting:
		state = ["DRIFT", "DRIFT *", "DRIFT **"][board.drift_tier]
	elif board.boost_t > 0.0:
		state = "BOOST"
	elif board.grinding:
		state = board.grind_kind
	elif not board.grounded:
		state = "FLIP" if board.flipping else ("FAST FALL" if board.fast_falling else ("VERT AIR" if board.vert_air else "AIR"))
	elif board.dash_charge > 0.0:
		state = "CHARGE %d%%" % roundi(board.dash_charge * 100.0)
	elif board.pumping:
		state = "PUMP"
	elif board.fakie:
		state = "FAKIE"
	var lines := "%d KM/H  %s" % [roundi(board.speed() * 3.6), state]
	if not board.grounded and not board.grinding and board.bail_t <= 0.0:
		lines += "\nAIR %.1fS  %.1fM" % [board.air_time, board.air_peak - board._takeoff_y]
	lines += "\nSCORE %d" % score.score
	if course != null:
		lines += "  BITS %d" % course.bits_taken
	var lap_txt := ""
	if run != null and run.lap_on:
		lap_txt = "LAP %d  %s" % [run.lap_n + 1, lap_str(run.lap_t)]
		if run.best < INF:
			lap_txt += "\nBEST %s" % lap_str(run.best)
			var dg := run.delta()
			if not is_nan(dg):
				lap_txt += "  %s%.2f" % ["+" if dg >= 0.0 else "-", absf(dg)]
	_lap_lbl.text = lap_txt
	_lap_lbl.size = Vector2.ZERO
	_lap_lbl.position = Vector2(size.x - 36.0 - _lap_lbl.get_combined_minimum_size().x, 30.0)
	_hud.text = lines
	_combo_lbl.text = score.live_text(board)
	_combo_lbl.visible = feed.words.is_empty()       # one trick read-out at a time (phone: no HUD pile-up)
	_sound_loops()
	_tick_bits()
	_flow_bar.value = board.flow
	_boost_bar.value = board.boost_gauge
	_boost_bar.boosting = board.boost_t > 0.0
	var bfull := board.boost_gauge >= SkateBoard.FLOW_MAX - 0.01
	if bfull and not _boost_full:
		_popup("BOOST FULL!", Color(1, 0.85, 0.25))
		Sfx.play("power_up", -4.0)
	_boost_full = bfull
	_flow_bar.boosting = board.boost_t > 0.0
	_bal.value = board.balance
	_bal.visible = board.grinding and SkateBoard.GRIND_BALANCE   # TRUCKS LOCK: no balance game, no bar
	_pop_t -= dt
	_pop.modulate.a = clampf(_pop_t * 2.0, 0.0, 1.0)

## Pass 5: sound, from the game's own effect set (audio/sfx). Loops: the wheels roll (pitch
## follows speed), the grind scrape. One-shots: pop, land (louder = harder), bail, boost, the lip
## grade, a high rank, the combo bank / loss.
func _hook_sound() -> void:
	board.popped.connect(func(_late): Sfx.play("tap", -6.0))
	board.lip_popped.connect(func(g, _q): Sfx.play("hoop" if g == "PERFECT" else "ui_ok", -4.0))
	board.pad_hit.connect(func(): Sfx.play("ui_ok", -8.0))
	board.hoop_passed.connect(func(_c, link, done):
		Sfx.play("hoop", -4.0 if done else -8.0)
		feed.show_banner("LINK BOOST!" if done else "LINK %d" % link))
	board.landed.connect(func(clean, info):
		if clean:
			Sfx.play("crunch", clampf(-16.0 + info.impact, -14.0, -2.0))
			if SkateBoard.RANKS.find(info.get("rank", "C")) >= 5:
				Sfx.play("power_up", -6.0))
	board.bailed.connect(func(): Sfx.play("impact_rumble", -4.0))
	board.boosted.connect(func(): Sfx.play("drift_boost", -4.0))
	board.launched.connect(func(): Sfx.play("power_up", -6.0))
	board.drift_charged.connect(func(tier): Sfx.play("ui_ok", -10.0 + tier * 2.0))
	board.drift_boosted.connect(func(tier): Sfx.play("drift_boost", -6.0 + tier * 2.0))
	board.door_hit.connect(func(): Sfx.play("explosion", -8.0))
	board.caught.connect(func(): Sfx.play("ui_ok", -4.0))
	board.dashed.connect(func(c): Sfx.play("laser_fire", -8.0 + c * 4.0))
	board.grind_started.connect(func(_k, _n): Sfx.play("zap", -10.0))
	score.banked.connect(func(pts, _n, mult): Sfx.play("cheer" if mult >= 3 or pts >= 3000 else "buy", -6.0))
	score.lost.connect(func(_n): Sfx.play("lose", -8.0))

func _sound_loops() -> void:
	var sp := board.speed()
	Sfx.loop("roll", board.grounded and not board.grinding and board.bail_t <= 0.0 and sp > 1.0, clampf(-22.0 + sp, -22.0, -8.0), 0.7 + sp * 0.03)
	Sfx.loop("boost_loop", board.grinding, -12.0, 0.5 + sp * 0.02)
	Sfx.loop("laser_charge", board.dash_charge > 0.0, -14.0, 0.6 + board.dash_charge * 0.6)

func _exit_tree() -> void:
	Sfx.stop_loops()

func _on_landed(clean: bool, info: Dictionary) -> void:
	if OS.get_cmdline_user_args().has("--skdbg"):
		print("DBG land t %.2f clean %s %s pos %s n %s" % [_demo_t, clean, str(info), board.global_position.snapped(Vector3.ONE * 0.1), board.n.snapped(Vector3.ONE * 0.01)])
	if info.impact > 4.0:                           # hard landings jolt the camera
		_shake = clampf(info.impact * 0.06, 0.0, 0.9)
	if puff_on_land(clean, info):                   # LANDING PUFF (Riders gameplay: every landing), size = impact
		_dust.global_position = board.global_position + Vector3.DOWN * (SkateBoard.RADIUS - 0.05)
		_dust.amount = clampi(int(info.impact * 2.0), 8, 24)
		_dust.restart()
		puffs += 1

var puffs := 0                                   # landing puffs fired (tests)

## A puff on every clean landing after a real air, and on any hard landing.
static func puff_on_land(clean: bool, info: Dictionary) -> bool:
	return info.impact > 4.0 or (clean and info.air >= 0.2)

## m:ss.cc
static func lap_str(sec: float) -> String:
	var cs := roundi(sec * 100.0)
	return "%d:%02d.%02d" % [cs / 6000, (cs / 100) % 60, cs % 100]

## THE RUN (T 2026-12-14): out of bounds, laps + the ghost (THE CIRCUIT), telemetry to T's server.
func _build_run(world: Node3D) -> void:
	run = SkateRun.new()
	add_child(run)
	if _demo:
		run.save_ghost = false                  # a demo never writes the player's ghost or queue
	run.url = _runs_url if _runs_url != "" else (SkateRun.RUNS_URL if not _demo else "")
	run.dump_dir = _run_dump
	if _circuit:
		run.attach(board, score, "circuit", SkateCircuit.plan().pts, SkateCircuit.at("START"), SkateCircuit.half_w)
	else:
		run.attach(board, score, "bean" if _track else "park")
	run.out_of_bounds.connect(_on_oob)
	run.lap_done.connect(func(time, is_best):
		_popup(("NEW BEST  %s" if is_best else "LAP  %s") % lap_str(time), Color(1, 0.85, 0.25) if is_best else Color(1, 1, 1))
		Sfx.play("cheer" if is_best else "buy", -6.0))
	if _circuit:
		_ghost = _ghost_node()
		world.add_child(_ghost)

## The ghost: T's rider + a deck, see-through, flat cyan. Never collides.
func _ghost_node() -> Node3D:
	var g := Node3D.new()
	g.name = "Ghost"
	g.visible = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.45, 0.95, 1.0, 0.4)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(SkateBoard.RIDER_MESH):
		var rm := MeshInstance3D.new()
		rm.mesh = load(SkateBoard.RIDER_MESH)
		var rmat := mat.duplicate() as StandardMaterial3D
		rmat.albedo_texture = load(SkateBoard.RIDER_MESH_TEX)
		rm.material_override = rmat
		rm.rotation_degrees.y = 180.0
		rm.position.y = SkateBoard.RADIUS * 0.4
		g.add_child(rm)
	var deck := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.25, 0.04, 0.85)
	deck.mesh = bm
	deck.material_override = mat
	g.add_child(deck)
	return g

func _ghost_tick() -> void:
	if _ghost == null:
		return
	var gp := run.ghost_pose(run.lap_t) if run.lap_on else {"ok": false}
	_ghost.visible = gp.ok
	if gp.ok:
		_ghost.global_position = gp.pos + Vector3.DOWN * (SkateBoard.RADIUS - 0.05)
		var nose := Vector3(cos(gp.yaw), 0.0, sin(gp.yaw))
		_ghost.global_basis = Basis.looking_at(nose, Vector3.UP)

## OUT OF BOUNDS: back on the road at the last safe point, facing the course; costs like a bail.
func _on_oob(pos: Vector3, dir: Vector3) -> void:
	board.out_of_bounds_cost()                    # its bailed signal pops BAIL!: the OOB word goes on top
	_popup("OUT OF BOUNDS", Color(1, 0.35, 0.3))
	if pos == Vector3.INF:
		_reset()
		return
	board.place(pos + Vector3.UP * 0.4, dir, SkateBoard.AUTO_CRUISE * board.sk * SkateRun.RESPAWN_SPEED_K)
	_cam_dir = dir
	cam.global_position = pos - dir * CAM_CALM.back + Vector3.UP * CAM_CALM.up
	_cam_target = cam.global_position
	_cam_prev_p = pos
	_swing = 0.0
	_swing2 = 0.0
	cam.look_at(pos + Vector3.UP, Vector3.UP)

func _notification(what: int) -> void:
	if run != null and (what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE):
		run.flush("end")                          # the phone app switch / tab close: send what we have

func _popup(text: String, c: Color) -> void:
	_pop.text = text
	_pop.add_theme_color_override("font_color", c)
	_pop.size.x = 0
	_pop.position.x = (size.x - _pop.get_combined_minimum_size().x) * 0.5
	_pop_t = 1.6

const RANK_COL := {
	"C": Color(0.7, 0.7, 0.75), "B": Color(0.55, 0.8, 1), "A": Color(0.45, 1, 0.55),
	"A+": Color(0.6, 1, 0.3), "S": Color(1, 0.92, 0.35), "S+": Color(1, 0.65, 0.25), "X": Color(1, 0.35, 0.8),
}
const LIP_COL := {
	"PERFECT": Color(0.45, 1, 0.55), "GOOD": Color(1, 0.92, 0.35), "EARLY": Color(1, 0.6, 0.3), "LATE": Color(1, 0.6, 0.3),
}

## Phone controls: left half = a floating thumb stick (x = carve, up = push, down = brake),
## right half = OLLIE (hold = crouch, the ring fills with the charge). Top right = RESET.
class SkateTouch extends Control:
	var stick := Vector2.ZERO               # x = turn, y = push (+ = push)
	var jump := false
	var boost := false
	var drift := false                      # DRIFT BUTTON held
	var drifting := false                   # the board's state (the ring lights)
	var drift_tier := 0
	var boost_ready := false
	var charge := 0.0
	var reset_hit := false
	var spot_hit := false
	var _stick_id := -1
	var _stick_o := Vector2.ZERO
	var _stick_p := Vector2.ZERO
	var _jump_id := -1
	var _boost_id := -1
	var _drift_id := -1
	const R := 130.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _input(e: InputEvent) -> void:
		if not visible:
			return
		if e is InputEventScreenTouch:
			var p: Vector2 = e.position
			if e.pressed:
				if p.x > size.x - 220 and p.y < 160:
					reset_hit = true
				elif p.x > size.x - 220 and p.y < 300:
					spot_hit = true
				elif p.x < size.x * 0.5 and _stick_id < 0:
					_stick_id = e.index
					_stick_o = p
					_stick_p = p
				elif p.x >= size.x * 0.5 and p.distance_to(_drift_c()) < 95.0 and _drift_id < 0:
					_drift_id = e.index
					drift = true
				elif p.x >= size.x * 0.5 and p.distance_to(_boost_c()) < 90.0 and _boost_id < 0:
					_boost_id = e.index
					boost = true
				elif p.x >= size.x * 0.5 and _jump_id < 0:
					_jump_id = e.index
					jump = true
			else:
				if e.index == _stick_id:
					_stick_id = -1
					stick = Vector2.ZERO
				if e.index == _jump_id:
					_jump_id = -1
					jump = false
				if e.index == _boost_id:
					_boost_id = -1
					boost = false
				if e.index == _drift_id:
					_drift_id = -1
					drift = false
			queue_redraw()
		elif e is InputEventScreenDrag and e.index == _stick_id:
			_stick_p = e.position
			var d: Vector2 = (_stick_p - _stick_o) / R
			if d.length() > 1.0:
				d = d.normalized()
			stick = Vector2(d.x, -d.y)
			queue_redraw()

	func _boost_c() -> Vector2:
		return Vector2(size.x * 0.84, size.y * 0.72 - 230.0)

	## DRIFT sits left of OLLIE on the bottom row: the right thumb rocks DRIFT -> OLLIE.
	func _drift_c() -> Vector2:
		return Vector2(size.x * 0.84 - 250.0, size.y * 0.72 + 40.0)

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var col := Color(1, 1, 1, 0.5)
		if _stick_id >= 0:
			draw_arc(_stick_o, R, 0, TAU, 24, col, 9.0)
			draw_circle(_stick_o + Vector2(stick.x, -stick.y) * R, 48, Color(1, 1, 1, 0.6))
		else:
			draw_arc(Vector2(size.x * 0.18, size.y * 0.72), R, 0, TAU, 24, Color(1, 1, 1, 0.2), 9.0)
		var bc := Vector2(size.x * 0.84, size.y * 0.72)
		draw_arc(bc, 110, 0, TAU, 24, Color(1, 1, 1, 0.55 if jump else 0.3), 12.0)
		if charge > 0.0:
			draw_arc(bc, 110, -PI * 0.5, -PI * 0.5 + TAU * charge, 24, Color(1, 0.9, 0.3), 18.0)
		var f := DfPix.font()
		var fs := DfPix.size(54)
		var w := f.get_string_size("OLLIE", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, bc + Vector2(-w * 0.5, fs * 0.35), "OLLIE", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.8))
		var bo := _boost_c()
		var bcol := Color(0.4, 0.9, 1, 0.9 if boost else 0.6) if boost_ready else Color(1, 1, 1, 0.2)
		draw_arc(bo, 75, 0, TAU, 20, bcol, 12.0)
		var bw := f.get_string_size("BOOST", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, bo + Vector2(-bw * 0.5, fs * 0.35), "BOOST", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, bcol)
		var dc := _drift_c()
		var dcol := Color(1, 1, 1, 0.55 if drift else 0.3)
		if drifting:
			dcol = [Color(1, 0.6, 0.2, 0.9), Color(0.3, 0.95, 1, 0.95), Color(1, 0.35, 0.9, 0.95)][clampi(drift_tier, 0, 2)]
		draw_arc(dc, 85, 0, TAU, 20, dcol, 14.0 if drifting else 12.0)
		var dw := f.get_string_size("DRIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, dc + Vector2(-dw * 0.5, fs * 0.35), "DRIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, dcol)
		draw_string(f, Vector2(size.x - 200, 90), "RESET", HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(54), Color(1, 1, 1, 0.6))
		draw_string(f, Vector2(size.x - 200, 230), "SPOT", HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(54), Color(1, 1, 1, 0.6))

## The grind balance meter: a chunky bar, top centre; the marker slides with the lean.
## Green centre, then yellow, then red at the ends (= bail).
class BalanceBar extends Control:
	var value := 0.0
	const W := 540.0
	const H := 36.0
	const CELLS := 15

	func _process(_dt: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		var x0 := size.x * 0.5 - W * 0.5
		var y0 := 330.0
		var cw := W / CELLS
		for i in CELLS:
			var d := absf((i + 0.5) / CELLS - 0.5) * 2.0
			var c := Color(0.3, 0.85, 0.4) if d < 0.35 else (Color(1, 0.85, 0.25) if d < 0.75 else Color(1, 0.3, 0.25))
			draw_rect(Rect2(x0 + i * cw + 3, y0, cw - 6, H), c)
		var mx := x0 + (clampf(value, -1.0, 1.0) * 0.5 + 0.5) * W
		draw_rect(Rect2(mx - 9, y0 - 18, 18, H + 36), Color(1, 1, 1))
		draw_rect(Rect2(mx - 3, y0 - 12, 6, H + 24), Color(0.1, 0.1, 0.15))

## Pass 4: the FLOW meter, top left under the HUD lines. Chunky cells; a notch at BOOST_COST
## (a dash is ready past it). Cyan while dashing.
class FlowBar extends Control:
	var value := 0.0
	var boosting := false
	var label := "FLOW"
	var y0 := 270.0
	var notch := false                  # the BOOST gauge: lit gold + the cost notch when a boost is ready
	const CELLS := 20
	const CW := 21.0
	const H := 30.0

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var x0 := 36.0
		var f := DfPix.font()
		var fs := DfPix.size(54)
		draw_string(f, Vector2(x0, y0 + H - 2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85))
		x0 += 180.0                             # clears the 5-letter BOOST label
		draw_rect(Rect2(x0 - 6, y0 - 6, CELLS * CW + 9, H + 12), Color(0, 0, 0, 0.55))
		var lit := int(value / SkateBoard.FLOW_MAX * CELLS)
		var ready := notch and value >= SkateBoard.BOOST_COST
		for i in CELLS:
			var c := Color(1, 1, 1, 0.12)
			if i < lit:
				if not notch:
					c = Color(0.75, 0.6, 0.3)
				else:
					c = Color(0.4, 0.9, 1) if boosting else (Color(1, 0.85, 0.25) if ready else Color(0.75, 0.6, 0.3))
			draw_rect(Rect2(x0 + i * CW, y0, CW - 4, H), c)
		if notch:
			var nx := x0 + SkateBoard.BOOST_COST / SkateBoard.FLOW_MAX * CELLS * CW - 3
			draw_rect(Rect2(nx, y0 - 9, 4, H + 18), Color(1, 1, 1, 0.9))
		else:                                   # FLOW = the trick speed (T 2026-12-10)
			var fpct := int(roundf((SkateBoard.flow_speed(value) - 1.0) * 100.0))
			if fpct > 0:
				draw_string(f, Vector2(x0 + CELLS * CW + 18, y0 + H - 2), "SPEED +%d%%" % fpct, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.85, 0.45))

## THE FEED drawn (SkateFeed has the logic). Lanes, in UI units (1280 tall):
## WORDS = a staircase, left; AXES = live degree lines, right; RANK + BANK = centre; BANNER = centre
## top; SIGN = top centre. Words, rank and banner are DfPixText (banded, slanted, cached textures).
class FeedView extends Control:
	var feed: SkateFeed
	const PX := 3.0                     # one texture px = 3 UI units (the 1/3-res world pixel)
	const WORD_S := 2                   # word font scale (font px -> texture px)
	const WORD_X := 36.0
	const WORD_Y := 400.0
	const WORD_DY := 78.0               # staircase: each word one line lower ...
	const WORD_DX := 54.0               # ... and this much further right
	const SLIDE := 420.0                # a new word starts this far right and steps in
	const RANK_Y := 400.0
	const AXIS_Y := 420.0
	const AXIS_DY := 70.0
	const SIGN_Y := 24.0
	const SIGN_S := 120.0
	const STYLE := {"pop": "sk_pop", "move": "sk_move", "spin": "sk_spin", "flip": "sk_flip", "grind": "name"}
	const RANK_STYLE := {"C": "dim", "B": "rank", "A": "sk_pop", "A+": "sk_pop", "S": "rank_gold", "S+": "rank_gold", "X": "sk_x"}

	func _process(_dt: float) -> void:
		queue_redraw()

	func _tex_at(tx: Texture2D, p: Vector2, a := 1.0) -> Vector2:
		var sz := tx.get_size() * PX
		draw_texture_rect(tx, Rect2(p, sz), false, Color(1, 1, 1, a))
		return sz

	func _draw() -> void:
		if feed == null:
			return
		var f := DfPix.font()
		var fs := DfPix.size(54)
		# WORDS: the staircase. A new word steps in from the right (4 hard steps) behind stepped speed bars.
		for i in feed.words.size():
			var w: Dictionary = feed.words[i]
			var k := clampf(w.age / SkateFeed.WORD_IN, 0.0, 1.0)
			var step := floorf(k * 4.0) / 4.0             # 4 hard steps, no smooth slide
			var p := Vector2(WORD_X + i * WORD_DX + (1.0 - step) * SLIDE, WORD_Y + i * WORD_DY)
			var sz := _tex_at(DfPixText.tex(w.text, WORD_S, STYLE.get(w.kind, "name")), p)
			if w.age < SkateFeed.WORD_IN * 2.0:           # speed bars trail to the right, then cut off
				var c: Color = w.col
				for j in 3:
					var bl: float = [150.0, 100.0, 60.0][j] * (1.0 - step * 0.5)
					draw_rect(Rect2(p.x + sz.x + 12.0, p.y + sz.y * (0.25 + j * 0.22), bl, 9.0), Color(c.r, c.g, c.b, [0.9, 0.6, 0.35][j]))
		# AXES: one line per axis, live = bright, frozen = white.
		for i in feed.axes.size():
			var ax: Dictionary = feed.axes[i]
			var t := "%s %d" % [ax.name, roundi(ax.deg)]
			var col := Color(1, 1, 1, 0.9) if ax.frozen else (SkateFeed.COL_SPIN if ax.name == "SPIN" else SkateFeed.COL_FLIP)
			var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var ap := Vector2(size.x - 60.0 - tw, AXIS_Y + i * AXIS_DY)
			draw_rect(Rect2(ap.x - 15.0, ap.y - fs * 0.8, tw + 30.0, fs * 1.05), Color(0, 0, 0, 0.45))
			draw_string(f, ap, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		# RANK: "RANK" + the big letter + the trick line; the BANK count-up under it.
		var ry := RANK_Y
		if feed.rank_t > 0.0:
			var a := 1.0 if feed.rank_t > 0.3 else 0.5     # 2 hard steps out, no fade ramp
			var lt := DfPixText.tex(feed.rank, 6, RANK_STYLE.get(feed.rank, "name"))
			var lsz := lt.get_size() * PX
			var rw := f.get_string_size("RANK", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var x0 := size.x * 0.5 - (lsz.x + rw + 24.0) * 0.5
			draw_string(f, Vector2(x0, ry + lsz.y * 0.55), "RANK", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85 * a))
			_tex_at(lt, Vector2(x0 + rw + 24.0, ry), a)
			ry += lsz.y + 12.0
			var lw := f.get_string_size(feed.rank_line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, Vector2(size.x * 0.5 - lw * 0.5, ry + fs * 0.8), feed.rank_line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85 * a))
			ry += fs * 1.2
		else:
			ry += 180.0
		if feed.bank_t >= 0.0:
			var bt := DfPixText.tex("+%d" % feed.bank_shown(), 3, "score")
			var bsz := bt.get_size() * PX
			_tex_at(bt, Vector2(size.x * 0.5 - bsz.x * 0.5, ry))
			var mt := "X%d COMBO" % feed.bank_mult
			var mw := f.get_string_size(mt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, Vector2(size.x * 0.5 - mw * 0.5, ry + bsz.y + fs), mt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.45, 1, 0.55))
		# BANNER: a section / spot name, big, centre top.
		if feed.banner_t > 0.0:
			var bn := DfPixText.tex(feed.banner, 4, "title")
			var bns := bn.get_size() * PX
			_tex_at(bn, Vector2(size.x * 0.5 - bns.x * 0.5, 270.0), 1.0 if feed.banner_t > 0.3 else 0.5)
		# SIGN: a turn warning, top centre. A black plate, a yellow rim, 2 stepped chevrons; blinks in 2 hard steps.
		if feed.sign_dir != 0 and int(Time.get_ticks_msec() / 160) % 3 != 2:
			var c0 := Vector2(size.x * 0.5 - SIGN_S * 0.5, SIGN_Y)
			draw_rect(Rect2(c0, Vector2(SIGN_S, SIGN_S)), Color(1, 0.85, 0.15))
			draw_rect(Rect2(c0 + Vector2(9, 9), Vector2(SIGN_S - 18, SIGN_S - 18)), Color(0.07, 0.06, 0.1))
			for j in 2:
				_chevron(c0 + Vector2(SIGN_S * (0.38 + j * 0.26), SIGN_S * 0.5), feed.sign_dir)

	## One chevron of square blocks pointing left (-1) or right (+1).
	func _chevron(c: Vector2, dir: int) -> void:
		const B := 12.0
		for r in range(-3, 4):
			var x := c.x + dir * (3 - absi(r)) * B * 0.7   # the tip (row 0) points the turn's way
			draw_rect(Rect2(x - B * 0.5, c.y + r * B - B * 0.5, B, B), Color(1, 0.85, 0.15))
