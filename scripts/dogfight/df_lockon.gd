class_name DfLockOn
extends RefCounted
## LOCK-ON SWEEP (T 2026-12-05, docs/lock-on.md): "When you are using the laser you can hold it to hit
## multiple targets. This will make the power curve actually sustainable. The regular laser can only
## be held for 5 seconds before dying off and targets clear and you must press again to try to fire.
## Cyan will have no cap and if you hold the laser and aim at everything yes you can blow everything up."
##
## The rhythm comes from E-102 Gamma (Sonic Adventure), read MECHANICALLY from its source (not copied):
## hold = a beam sweeps out of the nose and locks ONE target per LOCK_EVERY (the nearest to the
## beam), each lock gets a NUMBER; the beam changes colour over the last WARN_T of the hold; the
## hold running out CANCELS every lock (nothing fires); letting go fires a RIPPLE at the locks,
## and each hit is worth one step more than the last (capped).
##
## Pure rules (no nodes): DfGame owns one, feeds it the held button and the candidates, and fires
## what fire_next() hands back. Knobs are the consts below.

const HOLD_MAX := 5.0          # s the normal laser can be held (T); then the locks clear (FIZZLE)
const WARN_T := 1.0            # the last s of the hold: the beam and markers blink (Gamma: red -> blue)
const LOCK_EVERY := 0.13       # s between locks (Gamma: 8 steps at 60 Hz)
const NEAR_R := 220.0          # m: inside this, a target locks within NEAR_CONE of the nose
const NEAR_CONE := deg_to_rad(22.0)
const FAR_CONE := deg_to_rad(11.0)   # farther: within FAR_CONE of the nose AND LINE_R of the beam line
const LINE_R := 110.0
const RANGE := 1100.0          # = DfGame.LASER_RANGE
const VOLLEY_GAP := 0.09       # s between the shots of the ripple
const COMBO_CAP := 5           # hit k of a volley scores min(k, COMBO_CAP) x the step
const COMBO_STEP := 25.0
const TRAIL := 5               # afterimages of the beam (the swept fan)
const FIZZLE_T := 0.45         # s the cleared markers take to fade

var on := false                # the button is held and the sweep runs
var t := 0.0                   # s held
var cyan := false              # no cap
var locks: Array = []          # [{tg (target dict), age, n (number), fired}]
var cool := 0.0                # s to the next lock
var trail: Array = []          # past aim directions (Vector3), newest first
var volley: Array = []         # targets still to fire, in order
var volley_cyan := false
var volley_cool := 0.0
var volley_hits := 0           # hits scored in the running volley
var volley_score := 0.0
var fizzle: Array = []         # [{p: Vector3, age}] markers of a cleared sweep
var fizzle_t := 0.0

func reset() -> void:
	on = false
	t = 0.0
	cyan = false
	locks = []
	cool = 0.0
	trail = []
	volley = []
	volley_cool = 0.0
	volley_hits = 0
	volley_score = 0.0
	fizzle = []
	fizzle_t = 0.0

func start(is_cyan: bool) -> void:
	on = true
	t = 0.0
	cyan = is_cyan
	locks = []
	cool = 0.0                 # the first lock lands at once: a TAP still fires a single shot
	trail = []

## 0..1 of the hold left (1 = full). Cyan: always 1.
func left_k() -> float:
	return 1.0 if cyan else clampf(1.0 - t / HOLD_MAX, 0.0, 1.0)

func warning() -> bool:
	return on and not cyan and t >= HOLD_MAX - WARN_T

## Score of a target for the beam: the angle off the nose (radians), or -1 when the beam does not
## reach it. Near: a wide cone. Far: a narrow cone AND close to the beam's line.
static func reach(origin: Vector3, aim: Vector3, p: Vector3) -> float:
	var to := p - origin
	var d := to.length()
	if d < 1.0 or d > RANGE:
		return -1.0
	var ang := aim.angle_to(to)
	if d <= NEAR_R:
		return ang if ang <= NEAR_CONE else -1.0
	if ang > FAR_CONE:
		return -1.0
	var off := (to - aim * to.dot(aim)).length()
	return ang if off <= LINE_R else -1.0

## One tick while held. cands: [[target dict, world pos, key]] of live targets. Returns the lock
## made this tick (a target dict) or null. Ends in a FIZZLE when a normal hold runs out (the caller
## sees `on` go false with no volley).
func step(dt: float, origin: Vector3, aim: Vector3, cands: Array, keys_of_locks: Array) -> Variant:
	t += dt
	trail.push_front(aim)
	if trail.size() > TRAIL:
		trail.resize(TRAIL)
	for l in locks:
		l.age = float(l.age) + dt
	if not cyan and t >= HOLD_MAX:
		_clear_to_fizzle()
		return null
	cool -= dt
	if cool > 0.0:
		return null
	var best: Variant = null
	var best_a := INF
	for c in cands:
		if keys_of_locks.has(c[2]):
			continue
		var a := reach(origin, aim, c[1])
		if a >= 0.0 and a < best_a:
			best_a = a
			best = c[0]
	if best == null:
		return null
	locks.append({"tg": best, "age": 0.0, "n": locks.size() + 1, "fired": false})
	cool = LOCK_EVERY
	return best

## Let go: the locks become a volley (nearest number first). Returns how many.
func release() -> int:
	on = false
	trail = []
	volley = []
	for l in locks:
		volley.append(l.tg)
	volley_cyan = cyan
	volley_cool = 0.0
	volley_hits = 0
	volley_score = 0.0
	return volley.size()

## The volley's next target when its gap is up (else null).
func fire_next(dt: float) -> Variant:
	if volley.is_empty():
		return null
	volley_cool -= dt
	if volley_cool > 0.0:
		return null
	volley_cool = VOLLEY_GAP
	var tg: Variant = volley.pop_front()
	for l in locks:
		if l.tg == tg:
			l.fired = true
	return tg

## A volley shot landed: its combo score (hit k is worth min(k, COMBO_CAP) steps).
func hit_score() -> float:
	volley_hits += 1
	var s := COMBO_STEP * mini(volley_hits, COMBO_CAP)
	volley_score += s
	return s

## The positions the markers had when the hold ran out (the HUD fades them).
func _clear_to_fizzle() -> void:
	on = false
	fizzle = []
	for l in locks:
		fizzle.append({"tg": l.tg, "age": 0.0})
	fizzle_t = FIZZLE_T
	locks = []
	trail = []

func tick_fizzle(dt: float) -> void:
	if fizzle_t > 0.0:
		fizzle_t = maxf(0.0, fizzle_t - dt)
		if fizzle_t == 0.0:
			fizzle = []
