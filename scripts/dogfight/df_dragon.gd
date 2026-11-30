class_name DfDragon
extends RefCounted
## T's SNAKE DRAGON (sketch 2026-11-30): the ZONE 4 boss (T chose zone 4, build now).
## "my snake dragon boss for the islands" + "big green laser". From the sketch: a long serpent,
## rainbow bands (tail -> neck: blue, purple, red, orange, yellow, lime), a green spiky mane, a grey
## armoured head with a yellow eye, ONE arm with 3 claws, a big green laser from the mouth.
## Placeholder art drawn in code (DfRender._draw_dragon_seg); T's art replaces it last.
##   BODY    the head coils a figure-8 over zone 4's base; BANDS follow its trail SEG_GAP apart.
##   BANDS   shoot them off (BAND_HP each); a dead band turns grey. The HEAD is armoured until
##           all 6 are down, then it takes damage (DfPlane "dragon" hp).
##   LASER   every LASER_EVERY s: CHARGE (it slows, the mane glows, the head turns to you), then
##           FIRE: a wide green beam (BEAM_W) out to BEAM_RANGE that sweeps toward you at
##           BEAM_SWEEP rad/s. You beat it by leaving its line, not by speed.
##   CLAW    the arm swipes (CLAW_TELL s warning) when you are within CLAW_RANGE of it.
##   BODY    flying into a band costs hull.
## DfGame owns the plane (kind "dragon", position = the head) and applies the damage.

const BANDS := 6
const BAND_COLS := [Color("b6f23a"), Color("ffe02a"), Color("ff8a1c"), Color("f2262e"), Color("9a4fd0"), Color("3a5cf0")]   # neck -> tail
const MANE := Color("2fb84a")
const HEAD := Color("6e7378")
const EYE := Color("ffe02a")
const BEAM := Color("5df26a")
const SEG_GAP := 30.0              # m between band centres
const BAND_R := 16.0               # hit sphere of a band
const HEAD_R := 20.0
const BAND_HP := 120.0
const SPEED := 70.0 * DfPlane.SPEED_K
const PATH_R := 520.0              # the figure-8 size
const ALT := 120.0
const LASER_EVERY := 9.0
const CHARGE_T := 2.0
const FIRE_T := 2.6
const BEAM_RANGE := 1700.0
const BEAM_W := 20.0               # m: half width of the beam
const BEAM_SWEEP := 0.38           # rad/s the beam turns toward you
const BEAM_DPS := 45.0
const CLAW_RANGE := 85.0
const CLAW_TELL := 0.55
const CLAW_EVERY := 4.0
const CLAW_DMG := 22.0
const BODY_DMG := 12.0
const SPOT := 1700.0               # wakes when you are this close to its lair
const SCORE := 3000.0

var lair := Vector3.ZERO           # figure-8 centre (zone 4's base, raised)
var head := Vector3.ZERO
var fwd := Vector3.FORWARD
var trail: Array = []              # head history, newest first, ~3 m apart
var bands: Array = []              # hp per band, neck first
var a := 0.0                       # path phase
var t := 0.0
var laser := "idle"                # idle / charge / fire
var laser_t := 0.0
var beam_dir := Vector3.FORWARD
var claw := "ready"                # ready / tell / cool
var claw_t := 0.0
var body_cd := 0.0

func setup(lair_pos: Vector3) -> void:
	lair = lair_pos
	bands = []
	for k in BANDS:
		bands.append(BAND_HP)
	a = 0.0
	head = path(a)
	fwd = (path(a + 0.01) - head).normalized()
	trail = []
	for k in int(SEG_GAP * (BANDS + 1) / 4.0) + 2:      # lay the body out behind the head
		trail.append(head - fwd * 4.0 * k)
	laser = "idle"
	laser_t = LASER_EVERY * 0.6
	claw = "ready"

func path(ph: float) -> Vector3:
	return lair + Vector3(PATH_R * cos(ph), 35.0 * sin(ph * 1.7), PATH_R * 0.7 * sin(ph * 2.0))

func bands_up() -> int:
	var n := 0
	for h in bands:
		if float(h) > 0.0:
			n += 1
	return n

## Band k centre (0 = neck, BANDS-1 = tail end).
func band_pos(k: int) -> Vector3:
	return along(SEG_GAP * (k + 1))

## The point d m back along the head's trail (measured, so uneven steps do not matter).
func along(d: float) -> Vector3:
	var prev: Vector3 = head
	var acc := 0.0
	for p in trail:
		var l := prev.distance_to(p)
		if acc + l >= d and l > 0.001:
			return prev.lerp(p, (d - acc) / l)
		acc += l
		prev = p
	return prev

## The claw arm: hangs under the neck, reaching forward.
func arm_pos() -> Vector3:
	return head.lerp(band_pos(0), 0.5) + Vector3.DOWN * 22.0 + fwd * 10.0

func mouth() -> Vector3:
	return head + fwd * HEAD_R * 0.9

## Advance. Returns events for DfGame: [["claw_hit"], ["beam_start"], ...].
func step(dt: float, player_pos: Vector3) -> Array:
	var ev: Array = []
	t += dt
	body_cd = maxf(0.0, body_cd - dt)
	var slow := 0.3 if laser != "idle" else 1.0
	a += SPEED * slow * dt / (PATH_R * 1.4)
	var nh := path(a)
	if laser == "charge":                                  # turn the head toward you while charging
		var to := (player_pos - head).normalized()
		fwd = fwd.slerp(to, clampf(dt * 2.0, 0.0, 1.0)).normalized()
		head = head.lerp(nh, clampf(dt * 0.6, 0.0, 1.0))
	elif laser == "fire":
		head = head.lerp(nh, clampf(dt * 0.6, 0.0, 1.0))
	else:
		var mv := nh - head
		if mv.length() > 0.01:
			fwd = fwd.slerp(mv.normalized(), clampf(dt * 4.0, 0.0, 1.0)).normalized()
		head = nh
	if trail.is_empty() or head.distance_to(trail[0]) >= 3.0:
		trail.push_front(head)
		var need := SEG_GAP * (BANDS + 1) + 20.0                 # drop history past the tail
		var acc := 0.0
		for i in range(1, trail.size()):
			acc += (trail[i - 1] as Vector3).distance_to(trail[i])
			if acc > need:
				trail.resize(i + 1)
				break
	# the big green laser
	laser_t -= dt
	match laser:
		"idle":
			if laser_t <= 0.0 and head.distance_to(player_pos) < BEAM_RANGE:
				laser = "charge"
				laser_t = CHARGE_T
				ev.append(["charge"])
		"charge":
			if laser_t <= 0.0:
				laser = "fire"
				laser_t = FIRE_T
				beam_dir = fwd
				ev.append(["fire"])
		"fire":
			var want := (player_pos - mouth()).normalized()
			var ang := beam_dir.angle_to(want)
			if ang > 0.001:
				beam_dir = beam_dir.slerp(want, clampf(BEAM_SWEEP * dt / ang, 0.0, 1.0)).normalized()
			if laser_t <= 0.0:
				laser = "idle"
				laser_t = LASER_EVERY
	# the claw
	claw_t -= dt
	match claw:
		"ready":
			if arm_pos().distance_to(player_pos) < CLAW_RANGE:
				claw = "tell"
				claw_t = CLAW_TELL
				ev.append(["claw_tell"])
		"tell":
			if claw_t <= 0.0:
				claw = "cool"
				claw_t = CLAW_EVERY
				ev.append(["claw_hit"] if arm_pos().distance_to(player_pos) < CLAW_RANGE * 0.85 else ["claw_miss"])
		"cool":
			if claw_t <= 0.0:
				claw = "ready"
	return ev

## Is p inside the beam now?
func in_beam(p: Vector3) -> bool:
	if laser != "fire":
		return false
	var m := mouth()
	var along := (p - m).dot(beam_dir)
	if along < 0.0 or along > BEAM_RANGE:
		return false
	return (p - (m + beam_dir * along)).length() < BEAM_W

## Band (k >= 0) or head (-1) touching p, else -2.
func touching(p: Vector3, margin := 0.0) -> int:
	if p.distance_to(head) < HEAD_R + margin:
		return -1
	for k in BANDS:
		if p.distance_to(band_pos(k)) < BAND_R + margin:
			return k
	return -2

## The nearest LIVE band to p (or -1).
func nearest_band(p: Vector3) -> int:
	var ri := -1
	var rd := INF
	for k in BANDS:
		if float(bands[k]) > 0.0 and band_pos(k).distance_to(p) < rd:
			rd = band_pos(k).distance_to(p)
			ri = k
	return ri

## Damage band k. True if it just broke.
func hit_band(k: int, dmg: float) -> bool:
	if k < 0 or float(bands[k]) <= 0.0:
		return false
	bands[k] = float(bands[k]) - dmg
	return float(bands[k]) <= 0.0
