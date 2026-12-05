class_name DfControls
extends Control
## Multi-touch flight controls. Left side: floating stick (drag up = climb).
## Right side: BOOST (hold), DRIFT (hold), SPIN (tap: barrel roll), LASER (tap when charged + locked).
## T (2026-11-28): "replace bomb button with spin". The bomb is disconnected from touch, not
## deleted (keyboard B still drops one; bomb_queued stays for that path).
## PC: mouse works the same (touch emulation). Keyboard handled in df_game.gd.

const STICK_RADIUS_BASE := 95.0
const BUTTON_R_BASE := {"boost": 62.0, "drift": 50.0, "spin": 44.0, "laser": 46.0}
## T (2026-11-30): "make buttons smaller mobile / widescreen make mobile buttons larger".
## DfGame sets this each HUD tick: phone portrait 0.8, phone landscape 1.3.
var ui_scale := 1.0
var STICK_RADIUS: float:
	get: return STICK_RADIUS_BASE * ui_scale
var BUTTON_R: Dictionary:
	get:
		var d := {}
		for k in BUTTON_R_BASE:
			d[k] = BUTTON_R_BASE[k] * ui_scale
		return d

var turn := 0.0
var pitch := 0.0
var boost := false
var drift := false
var bomb_queued := false
var spin_lit := 0.0             # SPIN button glow after a tap (set by DfGame)
var laser_queued := false
var laser_held := false     # the LASER button is down (LOCK-ON SWEEP: hold = sweep, let go = fire)
var roll_queued := false    # double-tap the stick = barrel roll
var _last_stick_up := -10.0
var laser_charge := 0.0     # set by the game (0..1)
var laser_locked := false
var laser_cyan := false      # supercharged by a ring course
var laser_sweep := -1        # LOCK-ON SWEEP: the locks held (-1 = no sweep)
var enabled := true

var _touches := {}          # index -> role
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _stick_index := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## T (2026-11-30): "remove them on pc". Touch buttons show only on a phone or a touch screen
## (an iPad in desktop mode reports as a Mac, so the touch-screen check catches it).
## PC flies with the keyboard (WASD / arrows, Shift boost, Space drift, Q/E roll, L laser).
## (DisplayServer.is_touchscreen_available() is no use: the PC mouse emulates touch, so it is
## always true. On web, ask the browser for real touch points.)
static var _web_touch := -1
static func touch_ui() -> bool:
	if Game.is_phone():
		return true
	if OS.has_feature("web"):
		if _web_touch < 0:
			var n: Variant = JavaScriptBridge.eval("navigator.maxTouchPoints || 0", true)
			_web_touch = 1 if (n is float or n is int) and int(n) > 0 else 0
		return _web_touch == 1
	return false

## SETTINGS (DfShell): "swap" puts the buttons on the LEFT and the stick on the right.
static func swapped() -> bool:
	return bool(Game.dset("swap"))

func button_centers() -> Dictionary:
	var s := size
	var u := ui_scale
	var d := {
		"boost": Vector2(s.x - 92.0 * u, s.y - 110.0 * u),
		"drift": Vector2(s.x - 228.0 * u, s.y - 82.0 * u),
		"spin": Vector2(s.x - 92.0 * u, s.y - 250.0 * u),
		"laser": Vector2(s.x - 228.0 * u, s.y - 214.0 * u),
	}
	if swapped():
		for k in d:
			d[k].x = s.x - d[k].x
	return d

## Width the button block takes from the right edge (the HUD cluster keeps clear of it).
func block_width() -> float:
	return (228.0 + 50.0 + 18.0) * ui_scale

func _role_at(p: Vector2) -> String:
	var bc := button_centers()
	var br := BUTTON_R
	for k in bc:
		if p.distance_to(bc[k]) < br[k] + 18.0 * ui_scale:
			return k
	var on_side := p.x > size.x * 0.4 if swapped() else p.x < size.x * 0.6
	if on_side and p.y > size.y * 0.45:
		return "stick"
	return ""

func _input(e: InputEvent) -> void:
	if not enabled or not is_visible_in_tree() or not touch_ui():
		return
	if e is InputEventScreenTouch:
		var lp: Vector2 = e.position - global_position
		if e.pressed:
			if not Rect2(Vector2.ZERO, size).has_point(lp):
				return
			var role := _role_at(lp)
			if role == "":
				return
			_touches[e.index] = role
			match role:
				"stick":
					_stick_index = e.index
					_stick_origin = lp
					_stick_pos = lp
					var now := Time.get_ticks_msec() / 1000.0
					if now - _last_stick_up < 0.28:
						roll_queued = true          # second tap: barrel roll
				"boost":
					boost = true
				"drift":
					drift = true
				"spin":
					roll_queued = true          # barrel roll (dodges bullets and the Queen's pellets)
				"laser":
					laser_held = true           # the game starts the sweep on the hold (docs/lock-on.md)
					laser_queued = true         # a tap shorter than a frame still fires one shot
			get_viewport().set_input_as_handled()
		elif _touches.has(e.index):
			var role: String = _touches[e.index]
			_touches.erase(e.index)
			match role:
				"stick":
					_stick_index = -1
					_last_stick_up = Time.get_ticks_msec() / 1000.0
					turn = 0.0
					pitch = 0.0
				"boost":
					boost = false
				"drift":
					drift = false
				"laser":
					laser_held = false
			get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and e.index == _stick_index:
		_stick_pos = e.position - global_position
		var d := (_stick_pos - _stick_origin) / STICK_RADIUS
		if d.length() > 1.0:
			d = d.normalized()
		turn = d.x
		pitch = -d.y          # drag up = climb
		get_viewport().set_input_as_handled()
	queue_redraw()

func release_all() -> void:
	_touches.clear()
	_stick_index = -1
	turn = 0.0
	pitch = 0.0
	boost = false
	drift = false
	bomb_queued = false
	laser_queued = false
	laser_held = false
	roll_queued = false
	queue_redraw()

## Drawn on the PIXEL-TRUE HUD layer (DfPix): input stays here in the main view (touch is not
## touched), a DfControlsView in the HUD layer calls draw_into(itself) every frame.
var draw_proxy: Control = null
func _draw() -> void:
	if draw_proxy == null:
		draw_into(self)

func draw_into(ci: CanvasItem) -> void:
	if not enabled or not touch_ui():
		return
	var font := DfPix.font()
	var white := Color(1, 1, 1, 0.85)
	var dim := Color(1, 1, 1, 0.22)
	if _stick_index >= 0:
		ci.draw_arc(_stick_origin, STICK_RADIUS, 0, TAU, 40, white, DfPix.w(3.0))
		var k := _stick_origin + (_stick_pos - _stick_origin).limit_length(STICK_RADIUS)
		ci.draw_circle(k, 34.0 * ui_scale, Color(1, 1, 1, 0.5))
	else:
		var c := Vector2(size.x * (0.75 if swapped() else 0.25), size.y - 120.0 * ui_scale)
		ci.draw_arc(c, STICK_RADIUS, 0, TAU, 40, dim, DfPix.w(2.0))
		ci.draw_string(font, c + Vector2(-70, 6), "DRAG TO STEER", HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(27), dim)
		ci.draw_string(font, c + Vector2(-70, 6 + 42), "DOUBLE-TAP: SPIN", HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(27), dim)
	var bc := button_centers()
	var BR := BUTTON_R
	var cols := {"boost": Color("f26a1b"), "drift": Color("43c6b8"), "spin": Color("b48cff"), "laser": Color("39f3ff") if laser_cyan else Color("ff1f4b")}
	var ready := laser_charge >= 1.0
	var on := {"boost": boost, "drift": drift, "spin": spin_lit > 0.0, "laser": ready and laser_locked}
	for k in bc:
		var col: Color = cols[k]
		ci.draw_circle(bc[k], BR[k], Color(col, 0.55 if on[k] else 0.22))
		ci.draw_arc(bc[k], BR[k], 0, TAU, 40, Color(col, 0.95), DfPix.w(3.0))
		if k == "laser":   # charge ring
			ci.draw_arc(bc[k], BR[k] + 7.0, -PI * 0.5, -PI * 0.5 + TAU * laser_charge, 40,
				Color(col, 1.0 if ready else 0.6), DfPix.w(5.0))
		var t: String = k.to_upper()
		if k == "laser" and ready:
			t = ("CHAIN!" if laser_cyan else "FIRE!") if laser_locked else ("CYAN" if laser_cyan else "READY")
		if k == "laser" and laser_sweep >= 0:
			t = "x%d" % laser_sweep
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(27)).x
		ci.draw_string(font, bc[k] + Vector2(-tw / 2.0, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(27), white)
