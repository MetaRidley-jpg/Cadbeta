class_name SkateBoard
extends CharacterBody3D
## THE SKATE PHYSICS TEST (T 2026-12-05: "Build a skate game physic test with a capsule character
## for now, ramps jumps, should be slightly exaggerated"). docs/skate-test.md.
##
## Shape of the system:
##   BODY    a SPHERE (RADIUS) rolls the park. A sphere slides cleanly over curved ramps; an
##           upright capsule body would snag on the concave wall of a quarter pipe.
##   BOARD   `board` (Basis): y = deck normal, -z = nose. On the ground it sticks to the ground
##           normal `n`; in the air it spins about world UP and levels to the ground below.
##   GROUND  up_direction = the ground normal, so floor snap follows the ramp up to near-vertical.
##           Gravity acts along the slope. Grip turns the velocity to the nose (or tail = fakie).
##   FLING   over a convex curve (a coping, a deck edge) the board leaves the surface when
##           v² x curvature beats the gravity holding it down. Real physics, and it does not
##           depend on how the sphere's contact steps over the corner.
##   AIR     arcade gravity: HANG_K near the apex (float), FALL_K on the way down (snap).
##           Off a steep wall (VERT_NY) = VERT AIR: the speed out of the wall goes, so you fly
##           straight up and come back down onto the same ramp.
##   LAND    clean if the deck matches the ground (LAND_UP_COS) and the nose or tail matches the
##           motion (LAND_YAW_COS). A clean land snaps the nose to the motion. Else BAIL.
##   PUMP    push held on a slope adds speed ONLY on the way down a transition (timing matters;
##           holding it up the wall does nothing).
##   GRACE   COYOTE: release the ollie up to COYOTE s after rolling off a lip = a late pop.
##           BUFFER: release up to BUFFER s before a landing = it pops on the landing.
##   GRADE   a clean land is PERFECT (< PERFECT_DEG: speed x PERFECT_BOOST), CLEAN, or SKETCHY
##           (> SKETCHY_DEG: speed x SKETCHY_KEEP + a wobble).
##   VISUAL  the capsule (child "Visual", top level) only shows the board. It is drawn between the
##           last two physics ticks (no judder on 120 Hz screens). Blob shadow straight below.
##
## Input comes in through in_push / in_turn / in_jump (the scene or a test sets them).

signal took_off(vert: bool)
signal landed(clean: bool, info: Dictionary)
signal bailed
signal popped(late: bool)        # late = a coyote pop off a lip

# --- KNOBS (exaggerated on purpose) ---
const G := 16.0                 # gravity (m/s²)
const PUSH_ACCEL := 9.0         # push on the flat (m/s²)
const PUSH_MAX := 12.0          # pushing stops adding speed here (m/s)
const PUMP_ACCEL := 7.0         # push held on the way DOWN a slope = pump (m/s²)
const PUMP_MIN_VY := -0.3       # pump works only while vy is below this (going down)
const PUMP_MAX := 17.0          # pumping stops adding speed here (m/s)
const BRAKE := 14.0             # foot brake (m/s²)
const ROLL_DRAG := 0.25         # constant rolling loss (m/s²)
const AIR_DRAG := 0.003         # quadratic drag (1/m)
const TURN_RATE := 2.6          # carve (rad/s) at low speed
const TURN_FAST_K := 0.6        # carve rate multiplier at PUMP_MAX
const GRIP := 10.0              # how fast the velocity turns to the nose (1/s)
const OLLIE_MIN := 4.5          # tap ollie (m/s)
const OLLIE_MAX := 7.2          # fully charged ollie (m/s)
const CHARGE_TIME := 0.35       # hold time for a full charge (s)
const HANG_BAND := 2.5          # |vy| under this = apex hang (m/s)
const HANG_K := 0.55            # gravity multiplier in the hang band
const FALL_K := 1.2             # gravity multiplier on the way down
const SPIN_RATE := 7.0          # air spin (rad/s) = 400 deg/s
const AIR_LEVEL_RATE := 4.0     # how fast the deck levels to the ground below in the air (1/s)
const VERT_NY := 0.45           # take off from a wall steeper than this (n.y) = vert air
const VERT_DRIFT := 0.4         # vert air: drift out of the wall (m/s), off the coping
const LAND_UP_COS := 0.64       # cos 50 deg: deck vs ground tolerance
const LAND_YAW_COS := 0.57      # cos 55 deg: nose / tail vs motion tolerance
const WALL_FALL_SPEED := 2.5    # slower than this on an overhang = fall off
const RADIUS := 0.3             # the sphere body (m)
const LIP_KEEP := 0.5           # grounded: outward speed above this survives (m/s); snap then lets go
const FLING_K := 1.0            # convex curve: leave it when v² · curvature > FLING_K · g · n.y
const STICK := 0.1             # grounded: press this into the surface (m/s). Motion exactly along a
                                # face read as "moving away" by float noise, the snap let go = hops
const SNAP := 0.35              # floor snap length while grounded (m)
const GROUND_MAX_DEG := 40.0    # grounded: a face more than this off the current normal is not floor
                                # (a lip's vertical back face) = launch. Air: 89 (land on walls).
const COYOTE := 0.12            # late ollie window after rolling off a lip (s)
const BUFFER := 0.12            # early release window before a landing (s)
const AIR_CARVE := 0.7          # air: the turn input bends the line this much (rad/s)
const PERFECT_DEG := 12.0       # landing error under this = PERFECT
const PERFECT_BOOST := 1.08     # PERFECT landing speed bonus
const SKETCHY_DEG := 32.0       # landing error over this = SKETCHY
const SKETCHY_KEEP := 0.7       # SKETCHY landing keeps this share of the speed
const POP_NO_SNAP := 0.15       # no landing / snap for this long after a take-off (s)
const BAIL_TIME := 1.4          # bail lock-out (s)

# --- input ---
var in_push := 0.0              # -1 brake .. 1 push
var in_turn := 0.0              # -1 left .. 1 right
var in_jump := false            # held = charge, release = ollie
var auto_step := true           # false: the owner calls step() itself

# --- state ---
var board := Basis()
var grounded := false
var n := Vector3.UP
var fakie := false
var charge := 0.0
var vert_air := false
var air_time := 0.0
var air_spin := 0.0             # signed, radians
var air_peak := 0.0
var bail_t := 0.0
var squash := 1.0
var _squash_v := 0.0
var _jump_was := false
var _no_snap := 0.0
var _takeoff_y := 0.0
var _visual: Node3D
var _body_pivot: Node3D
var _vis_basis := Basis()
var _vis_prev_basis := Basis()
var _prev_pos := Vector3.ZERO
var _cur_pos := Vector3.ZERO
var _coyote := 0.0
var _buffer := 0.0
var _wobble := 0.0
var _shadow: MeshInstance3D
var last_grade := ""
var pumping := false             # this tick added pump speed (HUD)

func _ready() -> void:
	floor_max_angle = deg_to_rad(89.0)
	floor_stop_on_slope = false
	floor_constant_speed = false
	floor_block_on_wall = false
	max_slides = 6
	var shape := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = RADIUS
	shape.shape = sph
	add_child(shape)
	_build_visual()
	_takeoff_y = global_position.y
	air_peak = _takeoff_y

func _physics_process(dt: float) -> void:
	if auto_step:
		step(dt)

## Face a horizontal direction and stand still (reset / test setup).
func place(pos: Vector3, facing: Vector3, speed := 0.0) -> void:
	global_position = pos
	var f := Vector3(facing.x, 0.0, facing.z).normalized()
	board = Basis.looking_at(f, Vector3.UP)
	_vis_basis = board
	velocity = f * speed
	n = Vector3.UP
	grounded = false
	vert_air = false
	bail_t = 0.0
	charge = 0.0
	air_time = 0.0
	air_spin = 0.0
	_no_snap = 0.0
	_takeoff_y = pos.y
	air_peak = pos.y
	_coyote = 0.0
	_buffer = 0.0
	_wobble = 0.0
	_prev_pos = pos
	_cur_pos = pos
	_vis_prev_basis = board
	if _body_pivot:
		_body_pivot.basis = Basis()

func speed() -> float:
	return velocity.length()

func step(dt: float) -> void:
	_prev_pos = global_position
	_vis_prev_basis = _vis_basis
	if bail_t > 0.0:
		_bail_step(dt)
	else:
		if grounded:
			_ground(dt)
		else:
			_air(dt)
		_move(dt)
	_spring(dt)
	_cur_pos = global_position
	_tick_visual(dt)

## Where the skater is drawn this frame: between the last two physics ticks.
func render_pos() -> Vector3:
	return _prev_pos.lerp(_cur_pos, Engine.get_physics_interpolation_fraction())

func _process(_dt: float) -> void:
	if _visual == null:
		return
	var f := Engine.get_physics_interpolation_fraction()
	var p := render_pos()
	_visual.global_transform = Transform3D(_vis_prev_basis.slerp(_vis_basis, f).orthonormalized(), p)
	_place_shadow(p)

# ------------------------------------------------------------------ ground
func _ground(dt: float) -> void:
	var v := velocity
	var g := Vector3.DOWN * G
	v += (g - n * g.dot(n)) * dt                 # gravity along the slope
	var vn := v.dot(n)                            # stay on the surface, but a clear outward
	if vn < LIP_KEEP:                             # part (rounding a lip: the sphere's contact
		v -= n * (vn + STICK)                     # normal tilts flat) is kept = the launch
	var spd := v.length()
	if in_turn != 0.0:
		var k := TURN_RATE * lerpf(1.0, TURN_FAST_K, clampf(spd / PUMP_MAX, 0.0, 1.0))
		board = board.rotated(n, -in_turn * k * dt).orthonormalized()
	board = _align(board, n, 1.0)
	var nose := -board.z
	if spd > 0.05:                                # grip: motion follows the nose (or tail)
		fakie = v.dot(nose) < 0.0
		var dir := -nose if fakie else nose
		v = v.lerp(dir * spd, minf(1.0, GRIP * dt))
		if v.length() > 0.001:
			v = v.normalized() * spd
	var roll_dir := v.normalized() if spd > 0.5 else (-nose if fakie else nose)
	pumping = false
	if in_push > 0.0:
		if n.y > 0.995:                           # flat: push
			if spd < PUSH_MAX:
				v += roll_dir * PUSH_ACCEL * in_push * dt
		elif spd < PUMP_MAX and v.y < PUMP_MIN_VY:   # slope, on the way down: pump
			v += roll_dir * PUMP_ACCEL * in_push * dt
			pumping = true
	elif in_push < 0.0:
		spd = v.length()
		v = v.normalized() * maxf(0.0, spd - BRAKE * -in_push * dt) if spd > 0.0 else v
	spd = v.length()
	if spd > 0.0:
		v = v.normalized() * maxf(0.0, spd - (ROLL_DRAG + AIR_DRAG * spd * spd) * dt)
	velocity = v
	if in_jump:
		charge = minf(1.0, charge + dt / CHARGE_TIME)
	if _jump_was and not in_jump:
		_ollie()
	elif n.y < 0.0 and velocity.length() < WALL_FALL_SPEED:
		_take_off()                               # stalled on an overhang: fall off
	_jump_was = in_jump

func _ollie(late := false) -> void:
	var pop := lerpf(OLLIE_MIN, OLLIE_MAX, charge)
	if late:
		velocity.y = maxf(velocity.y, 0.0)        # a late pop starts from level, not from the drop
	velocity += (n + Vector3.UP).normalized() * pop   # pop off the deck, a little toward the sky
	charge = 0.0
	squash = 1.35
	_coyote = 0.0
	_buffer = 0.0
	_take_off()
	popped.emit(late)

func _take_off() -> void:
	grounded = false
	_no_snap = POP_NO_SNAP
	air_time = 0.0
	air_spin = 0.0
	_takeoff_y = global_position.y
	air_peak = _takeoff_y
	vert_air = n.y < VERT_NY and velocity.y > 0.0
	if vert_air:                                  # straight up, so you come back down the wall
		var nh := Vector3(n.x, 0.0, n.z).normalized()
		velocity -= nh * velocity.dot(nh)
		velocity += nh * VERT_DRIFT
	took_off.emit(vert_air)

# ------------------------------------------------------------------ air
func _air(dt: float) -> void:
	air_time += dt
	var vy := velocity.y
	var k := 1.0
	if absf(vy) < HANG_BAND:
		k = HANG_K
	elif vy < 0.0:
		k = FALL_K
	velocity.y -= G * k * dt
	velocity -= velocity * velocity.length() * AIR_DRAG * dt
	if in_turn != 0.0:
		var a := -in_turn * SPIN_RATE * dt
		board = board.rotated(Vector3.UP, a).orthonormalized()
		air_spin += a
		if not vert_air:                          # a little line control (exaggerated). The board
			var c := -in_turn * AIR_CARVE * dt    # turns with the line, so only the SPIN counts
			var h := Vector3(velocity.x, 0.0, velocity.z).rotated(Vector3.UP, c)   # against the landing
			velocity = Vector3(h.x, velocity.y, h.z)
			board = board.rotated(Vector3.UP, c).orthonormalized()
	if not vert_air:
		board = _align(board, _ground_below(), minf(1.0, AIR_LEVEL_RATE * dt))
	air_peak = maxf(air_peak, global_position.y)
	_coyote -= dt
	_buffer -= dt
	if in_jump:
		charge = minf(1.0, charge + dt / CHARGE_TIME)   # crouch in the air for the next pop
	elif _jump_was:
		if _coyote > 0.0:
			_ollie(true)                          # late pop off a lip
		else:
			_buffer = BUFFER                      # early release: pop on the landing
	_jump_was = in_jump

func _ground_below() -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 40.0)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	return hit.normal if hit else Vector3.UP

# ------------------------------------------------------------------ move + land
func _move(dt: float) -> void:
	_no_snap -= dt
	if grounded and _no_snap <= 0.0:
		up_direction = n
		floor_snap_length = SNAP
		floor_max_angle = deg_to_rad(GROUND_MAX_DEG)
	else:
		up_direction = Vector3.UP
		floor_snap_length = 0.0
		floor_max_angle = deg_to_rad(89.0)
	var pre_v := velocity
	move_and_slide()
	if grounded:
		if is_on_floor():
			var fn := get_floor_normal()
			if _flung(fn, pre_v, dt):
				_take_off()                       # keep the old normal: a coping fling = vert air
				if not vert_air:
					_coyote = COYOTE
			else:
				n = fn
		else:
			_take_off()                           # rolled off a lip: a late pop is still allowed
			if not vert_air:
				_coyote = COYOTE
	elif is_on_floor() and _no_snap <= 0.0:
		var fn := get_floor_normal()
		if pre_v.dot(fn) < 0.0:
			_land(pre_v, fn)

## The surface turns away under us (convex) faster than gravity can hold us on it.
func _flung(fn: Vector3, v: Vector3, dt: float) -> bool:
	var spd := v.length()
	if spd < 1.0:
		return false
	var turn := n.angle_to(fn)
	if turn < 0.02 or (fn - n).dot(v / spd) <= 0.0:
		return false                              # flat, or concave
	var curvature := turn / (spd * dt)
	return spd * spd * curvature > FLING_K * G * maxf(n.y, 0.05)

func _land(pre_v: Vector3, fn: Vector3) -> void:
	var vt := pre_v - fn * pre_v.dot(fn)
	var nose := -board.z
	nose = nose - fn * nose.dot(fn)
	var up_ok := board.y.dot(fn) > LAND_UP_COS
	var yaw_cos := 1.0
	if vt.length() > 1.5 and nose.length() > 0.01:
		yaw_cos = absf(nose.normalized().dot(vt.normalized()))
	var clean := up_ok and yaw_cos > LAND_YAW_COS
	var err := maxf(rad_to_deg(acos(clampf(board.y.dot(fn), -1.0, 1.0))), rad_to_deg(acos(clampf(yaw_cos, -1.0, 1.0))))
	var grade := "BAIL"
	if clean:
		grade = "PERFECT" if err < PERFECT_DEG else ("SKETCHY" if err > SKETCHY_DEG else "CLEAN")
	var info := {
		"air": air_time,
		"height": air_peak - _takeoff_y,
		"spin": int(roundf(absf(rad_to_deg(air_spin)) / 180.0)) * 180,
		"vert": vert_air,
		"impact": -pre_v.dot(fn),
		"grade": grade,
		"err": err,
	}
	last_grade = grade
	if clean:
		grounded = true
		n = fn
		velocity = vt
		board = _align(board, fn, 1.0)
		if vt.length() > 0.5:                      # arcade: snap the nose to the motion
			var face := vt.normalized()
			if (-board.z).dot(face) < 0.0:
				face = -face
			board = Basis.looking_at(face, fn)
		if info.air > 0.3:                         # grades only count on a real air
			if grade == "PERFECT":                 # bonus, but never past PUMP_MAX (no kicker farming)
				var sp := velocity.length()
				velocity = velocity.normalized() * maxf(sp, minf(sp * PERFECT_BOOST, PUMP_MAX))
			elif grade == "SKETCHY":
				velocity *= SKETCHY_KEEP
				_wobble = 1.0
		squash = clampf(1.0 - info.impact * 0.04, 0.55, 0.9)
		_no_snap = 0.0
	else:
		_bail(vt)
	vert_air = false
	landed.emit(clean, info)
	if clean and _buffer > 0.0:
		_ollie()                                   # buffered pop: released just before the land

# ------------------------------------------------------------------ bail
func _bail(vt: Vector3) -> void:
	bail_t = BAIL_TIME
	velocity = vt * 0.4
	grounded = false
	charge = 0.0
	bailed.emit()

func _bail_step(dt: float) -> void:
	bail_t -= dt
	velocity.y -= G * dt
	var h := Vector3(velocity.x, 0.0, velocity.z)
	velocity -= h * minf(1.0, 3.0 * dt)
	up_direction = Vector3.UP
	floor_snap_length = 0.0
	move_and_slide()
	if _body_pivot:                                # the capsule falls over, the way it was going
		var lv := _vis_basis.inverse() * velocity
		lv.y = 0.0
		var axis := Vector3.RIGHT if lv.length() < 0.3 else Vector3.UP.cross(lv.normalized()).normalized()
		var ang := 1.45 if lv.length() >= 0.3 else -1.45
		var target := Basis(axis, ang)
		_body_pivot.basis = _body_pivot.basis.orthonormalized().slerp(target, minf(1.0, 10.0 * dt)).orthonormalized()
	if bail_t <= 0.0:
		var f := -board.z
		f.y = 0.0
		if f.length() < 0.01:
			f = Vector3.FORWARD
		place(global_position + Vector3.UP * 0.05, f)

# ------------------------------------------------------------------ helpers
static func _align(b: Basis, up: Vector3, t: float) -> Basis:
	var cur := b.y.normalized()
	var axis := cur.cross(up)
	if axis.length() < 1e-5:
		return b
	return b.rotated(axis.normalized(), cur.angle_to(up) * t).orthonormalized()

func _spring(dt: float) -> void:
	var target := 1.0 - 0.3 * charge if grounded else 1.0
	_squash_v += ((target - squash) * 220.0 - _squash_v * 16.0) * dt
	squash += _squash_v * dt

# ------------------------------------------------------------------ visual
func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	_visual.top_level = true
	add_child(_visual)
	_shadow = MeshInstance3D.new()                # blob shadow straight down: reads the height
	var sm := CylinderMesh.new()
	sm.top_radius = 0.42
	sm.bottom_radius = 0.42
	sm.height = 0.01
	sm.radial_segments = 8
	sm.rings = 1
	_shadow.mesh = sm
	var shm := StandardMaterial3D.new()
	shm.albedo_color = Color(0.08, 0.05, 0.12, 0.55)
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shm.no_depth_test = false
	_shadow.material_override = shm
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	add_child(_shadow)
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.26, 0.05, 0.86)
	deck.mesh = dm
	deck.material_override = _mat(Color(0.55, 0.12, 0.14))
	deck.position = Vector3(0, -RADIUS + 0.1, 0)
	_visual.add_child(deck)
	for i in 4:
		var w := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.06, 0.07, 0.07)
		w.mesh = wm
		w.material_override = _mat(Color(0.95, 0.85, 0.4))
		w.position = Vector3(-0.1 if i % 2 == 0 else 0.1, -RADIUS + 0.04, -0.28 if i < 2 else 0.28)
		_visual.add_child(w)
	_body_pivot = Node3D.new()                     # pivot at the deck: squash + bail tip from here
	_body_pivot.position = Vector3(0, -RADIUS + 0.12, 0)
	_visual.add_child(_body_pivot)
	var cap := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.26
	cm.height = 1.55
	cm.radial_segments = 8
	cm.rings = 3
	cap.mesh = cm
	cap.material_override = _mat(Color(0.92, 0.9, 0.82))   # bone white
	cap.position = Vector3(0, 0.775, 0)
	cap.name = "Capsule"
	_body_pivot.add_child(cap)
	var visor := MeshInstance3D.new()              # shows which way the nose is
	var vm := BoxMesh.new()
	vm.size = Vector3(0.34, 0.12, 0.12)
	visor.mesh = vm
	visor.material_override = _mat(Color(0.1, 0.8, 0.85))
	visor.position = Vector3(0, 1.3, -0.22)
	_body_pivot.add_child(visor)

func _tick_visual(dt: float) -> void:
	if _visual == null:
		return
	_vis_basis = _vis_basis.slerp(board, minf(1.0, 20.0 * dt)).orthonormalized()
	_wobble = maxf(0.0, _wobble - dt * 1.4)
	var s := clampf(squash, 0.5, 1.5)
	var tilt := sin(_wobble * 40.0) * 0.35 * _wobble   # SKETCHY: arms-out wobble
	if bail_t <= 0.0:
		_body_pivot.basis = Basis(Vector3.FORWARD, tilt).scaled(Vector3(1.0 / sqrt(s), s, 1.0 / sqrt(s)))
	else:
		_body_pivot.basis = _body_pivot.basis.orthonormalized()

func _place_shadow(p: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 30.0)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	_shadow.visible = not hit.is_empty() and bail_t <= 0.0
	if _shadow.visible:
		var h: float = p.y - hit.position.y
		var k := clampf(1.0 - h / 8.0, 0.35, 1.0)
		var nrm: Vector3 = hit.normal
		var b := SkateBoard._align(Basis(), nrm, 1.0).scaled(Vector3(k, 1.0, k))
		_shadow.global_transform = Transform3D(b, hit.position + nrm * 0.03)

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m
