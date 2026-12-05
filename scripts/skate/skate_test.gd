extends Control
## THE SKATE PHYSICS TEST scene (T 2026-12-05). docs/skate-test.md.
## Open: `godot --path . res://scenes/skate_test.tscn`, `--skate` on the main scene, or `?skate`
## in the web address. Renders at 1/SHRINK resolution with nearest filter (chunky pixels).
## Keys: W / UP push (on a slope = pump), S / DOWN brake, A D / LEFT RIGHT carve + air spin,
## SPACE hold = crouch, release = ollie, R = reset. Phone: left thumb stick, right OLLIE button.
## Debug: --skdemo (a scripted run for recordings), --skat=x,z  --skyaw=DEG (start spot).

const SHRINK := 3
const CAM_BACK := 5.2
const CAM_UP := 2.1
const FOV_SLOW := 68.0
const FOV_FAST := 84.0                          # FOV kick with speed (exaggerated)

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
	_build_env(world)
	SkatePark.build(world)
	board = SkateBoard.new()
	board.auto_step = false
	world.add_child(board)
	cam = Camera3D.new()
	cam.fov = FOV_SLOW
	cam.far = 400.0
	world.add_child(cam)
	_read_args()
	_reset()
	_build_hud()
	board.landed.connect(_on_landed)
	board.bailed.connect(func(): _popup("BAIL!", Color(1, 0.35, 0.3)))

func _read_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--skdemo":
			_demo = true
		elif a.begins_with("--skat="):
			var p := a.trim_prefix("--skat=").split(",")
			if p.size() >= 2:
				_start = Vector3(float(p[0]), 0.35, float(p[1]))
		elif a.begins_with("--skyaw="):
			var yaw := deg_to_rad(float(a.trim_prefix("--skyaw=")))
			_start_dir = Vector3(-sin(yaw), 0, -cos(yaw))   # 0 = north (-Z), 90 = west

func _build_env(world: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.72, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.78)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.72, 0.86)
	env.fog_density = 0.006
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
	var touch_on := Game.is_phone()                 # phones + --phone (PC: keys only)
	_touch = SkateTouch.new()
	_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch.visible = touch_on
	add_child(_touch)
	if not touch_on:
		var help := Label.new()
		help.text = "W PUSH  S BRAKE  A D TURN  SPACE OLLIE  R RESET"
		help.add_theme_font_override("font", DfPix.font())
		help.add_theme_font_size_override("font_size", DfPix.size(54))
		help.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
		help.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		help.position.y -= 60
		help.grow_horizontal = Control.GROW_DIRECTION_BOTH
		add_child(help)

func _reset() -> void:
	board.place(_start, _start_dir)
	_cam_dir = _start_dir
	cam.global_position = _start - _start_dir * CAM_BACK + Vector3.UP * CAM_UP
	cam.look_at(_start + Vector3.UP, Vector3.UP)
	_demo_t = 0.0

func _physics_process(dt: float) -> void:
	_input_to_board(dt)
	board.step(dt)
	_camera(dt)

func _input_to_board(dt: float) -> void:
	if Input.is_key_pressed(KEY_R) and not _demo:
		_reset()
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
	if _touch and _touch.visible:
		push = clampf(push + _touch.stick.y, -1.0, 1.0)
		turn = clampf(turn + _touch.stick.x, -1.0, 1.0)
		jump = jump or _touch.jump
		_touch.charge = board.charge
		if _touch.reset_hit:
			_touch.reset_hit = false
			_reset()
	if _demo:
		var d := _demo_inputs(dt)
		push = d.x
		turn = d.y
		jump = d.z > 0.5
	board.in_push = push
	board.in_turn = turn
	board.in_jump = jump

## --skdemo: push into the kicker with an ollie at the lip + a 360, then a quarter pipe air.
func _demo_inputs(dt: float) -> Vector3:
	_demo_t += dt
	var t := _demo_t
	var push := 1.0 if t < 2.4 or (t > 4.2 and t < 9.5) else 0.0
	var jump := 1.0 if t > 1.85 and t < 2.2 else 0.0
	var turn := 1.0 if t > 2.25 and t < 2.25 + TAU / SkateBoard.SPIN_RATE else 0.0
	return Vector3(push, turn, jump)

func _camera(dt: float) -> void:
	var v := board.velocity
	var h := Vector3(v.x, 0, v.z)
	if board.grounded and h.length() > 1.0:
		_cam_dir = _cam_dir.slerp(h.normalized(), minf(1.0, 4.0 * dt)).normalized()
	elif board.grounded and h.length() <= 1.0 and v.length() < 0.5:
		var nose := -board.board.z
		nose.y = 0.0
		if nose.length() > 0.1:
			_cam_dir = _cam_dir.slerp(nose.normalized(), minf(1.0, 2.0 * dt)).normalized()
	var p := board.global_position
	var target := p - _cam_dir * CAM_BACK + Vector3.UP * CAM_UP
	if board.vert_air:                              # vert: pull back and up, see the whole air
		target += Vector3.UP * 1.5 - _cam_dir * 1.5
	cam.global_position = cam.global_position.lerp(target, minf(1.0, 6.0 * dt))
	cam.global_position.y = maxf(cam.global_position.y, 0.6)
	var look := p + Vector3.UP * 0.9
	if cam.global_position.distance_to(look) > 0.5:
		cam.look_at(look, Vector3.UP)
	var k := clampf(board.speed() / SkateBoard.PUMP_MAX, 0.0, 1.0)
	cam.fov = lerpf(cam.fov, lerpf(FOV_SLOW, FOV_FAST, k * k), minf(1.0, 3.0 * dt))

func _process(dt: float) -> void:
	var state := "GROUND"
	if board.bail_t > 0.0:
		state = "BAIL"
	elif not board.grounded:
		state = "VERT AIR" if board.vert_air else "AIR"
	elif board.fakie:
		state = "FAKIE"
	var lines := "%d KM/H  %s" % [roundi(board.speed() * 3.6), state]
	if not board.grounded and board.bail_t <= 0.0:
		lines += "\nAIR %.1fS  %.1fM  %d" % [board.air_time, board.air_peak - board._takeoff_y, roundi(absf(rad_to_deg(board.air_spin)))]
	_hud.text = lines
	_pop_t -= dt
	_pop.modulate.a = clampf(_pop_t * 2.0, 0.0, 1.0)

func _on_landed(clean: bool, info: Dictionary) -> void:
	if not clean or info.air < 0.35:
		return
	var s := ""
	if info.spin >= 180:
		s += "%d " % info.spin
	s += "VERT AIR" if info.vert else "AIR"
	_popup("%s\n%.1fS  %.1fM" % [s, info.air, info.height], Color(1, 0.92, 0.35))

func _popup(text: String, c: Color) -> void:
	_pop.text = text
	_pop.add_theme_color_override("font_color", c)
	_pop.size.x = 0
	_pop.position.x = (size.x - _pop.get_combined_minimum_size().x) * 0.5
	_pop_t = 1.6

## Phone controls: left half = a floating thumb stick (x = carve, up = push, down = brake),
## right half = OLLIE (hold = crouch, the ring fills with the charge). Top right = RESET.
class SkateTouch extends Control:
	var stick := Vector2.ZERO               # x = turn, y = push (+ = push)
	var jump := false
	var charge := 0.0
	var reset_hit := false
	var _stick_id := -1
	var _stick_o := Vector2.ZERO
	var _stick_p := Vector2.ZERO
	var _jump_id := -1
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
				elif p.x < size.x * 0.5 and _stick_id < 0:
					_stick_id = e.index
					_stick_o = p
					_stick_p = p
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
			queue_redraw()
		elif e is InputEventScreenDrag and e.index == _stick_id:
			_stick_p = e.position
			var d: Vector2 = (_stick_p - _stick_o) / R
			if d.length() > 1.0:
				d = d.normalized()
			stick = Vector2(d.x, -d.y)
			queue_redraw()

	func _process(_dt: float) -> void:
		if jump:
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
		draw_string(f, Vector2(size.x - 200, 90), "RESET", HORIZONTAL_ALIGNMENT_LEFT, -1, DfPix.size(27), Color(1, 1, 1, 0.6))
