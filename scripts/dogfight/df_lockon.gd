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
## hold running out CANCELS every lock (nothing fires); each hit is worth one step more than the
## last (capped). Each lock wears Gamma's marker: TWO WIREFRAME CUBES turning opposite ways.
## T (2026-12-05): "It shouldn't shoot many it should chain, and I want the reticle with the two
## wireframe cubes rotating" -> letting go fires ONE beam at lock 1; it CHAINS lock to lock in
## number order (Gamma fires a shot per lock: we do not).
##
## Pure rules (no nodes): DfGame owns one, feeds it the held button and the candidates, and runs the
## chain release() hands back (DfGame._chain_step). Knobs are the consts below.

const HOLD_MAX := 5.0          # s the normal laser can be held (T); then the locks clear (FIZZLE)
const WARN_T := 1.0            # the last s of the hold: the beam and markers blink (Gamma: red -> blue)
const LOCK_EVERY := 0.13       # s between locks (Gamma: 8 steps at 60 Hz)
const NEAR_R := 220.0          # m: inside this, a target locks within NEAR_CONE of the nose
const NEAR_CONE := deg_to_rad(22.0)
const FAR_CONE := deg_to_rad(11.0)   # farther: within FAR_CONE of the nose AND LINE_R of the beam line
const LINE_R := 110.0
const RANGE := 1100.0          # = DfGame.LASER_RANGE
const CHAIN_HOP := 0.09        # s for the FIRST hop of the chain, lock to lock
const HOP_SPEEDUP := 0.92      # T (2026-12-05) picked "hops speed up": each hop takes 0.92 x the last...
const HOP_MIN := 0.03          # ...down to this. 4 locks = 0.25 s, 38 locks = ~1.5 s (was 3.4 s)
const COMBO_CAP := 5           # hop k of the chain scores min(k, COMBO_CAP) x the step
const COMBO_STEP := 25.0
const TRAIL := 5               # afterimages of the beam (the swept fan)
const FIZZLE_T := 0.45         # s the cleared markers take to fade
# the marker (Gamma: 2 cubes, the inner turned (Z, Y), the outer turned the other way; +0x200 / +0x300
# of 0x10000 per 60 Hz step = 169 / 253 deg/s; they grow in over 10 steps)
const CUBE_SPIN_Y := deg_to_rad(169.0)
const CUBE_SPIN_Z := deg_to_rad(253.0)
const CUBE_GROW := 0.167

var on := false                # the button is held and the sweep runs
var t := 0.0                   # s held
var cyan := false              # no cap
var locks: Array = []          # [{tg (target dict), age, n (number), fired}]
var cool := 0.0                # s to the next lock
var trail: Array = []          # past aim directions (Vector3), newest first
var chain_cyan := false        # the running chain came from a cyan hold
var chain_hits := 0            # hops scored in the running chain
var chain_score := 0.0
var fizzle: Array = []         # [{p: Vector3, age}] markers of a cleared sweep
var fizzle_t := 0.0

func reset() -> void:
	on = false
	t = 0.0
	cyan = false
	locks = []
	cool = 0.0
	trail = []
	chain_cyan = false
	chain_hits = 0
	chain_score = 0.0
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
## sees `on` go false with no chain).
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

## Let go: the CHAIN, in lock-number order (one beam to the first, then hop to hop). The markers
## stay until the chain reaches them.
func release() -> Array:
	on = false
	trail = []
	var list: Array = []
	for l in locks:
		list.append(l.tg)
		l.fired = true
	chain_cyan = cyan
	chain_hits = 0
	chain_score = 0.0
	return list

## A chain hop landed: its combo score (hop k is worth min(k, COMBO_CAP) steps).
func hit_score() -> float:
	chain_hits += 1
	var s := COMBO_STEP * mini(chain_hits, COMBO_CAP)
	chain_score += s
	return s

## s before hop to lock index i (i = 1: the first hop after the beam reached lock 0). Speeds up.
static func hop_time(i: int) -> float:
	return maxf(HOP_MIN, CHAIN_HOP * pow(HOP_SPEEDUP, maxi(i - 1, 0)))

## s the whole chain takes after the beam lands on lock 1, for n locks.
static func chain_time(n: int) -> float:
	var s := 0.0
	for i in range(1, n):
		s += hop_time(i)
	return s

## The two cubes of a marker: 8 corners each (unit cube, turned), for a lock `age` s old, number n.
## [inner corners, outer corners]: the inner turns (Z, then Y), the outer the opposite way.
static func cube_corners(age: float, n: int) -> Array:
	var ph := float(n) * 0.7
	var ay := CUBE_SPIN_Y * age + ph
	var az := CUBE_SPIN_Z * age + ph * 1.3
	var bi := Basis(Vector3.BACK, az) * Basis(Vector3.UP, ay)
	var bo := Basis(Vector3.BACK, -ay) * Basis(Vector3.UP, -az)
	var ci := PackedVector3Array()
	var co := PackedVector3Array()
	for k in 8:
		var c := Vector3(1.0 if k & 1 else -1.0, 1.0 if k & 2 else -1.0, 1.0 if k & 4 else -1.0)
		ci.append(bi * c)
		co.append(bo * c)
	return [ci, co]

## The 12 edges of a cube as corner index pairs (corners as in cube_corners: bit 0 x, 1 y, 2 z).
const CUBE_EDGES := [0, 1, 2, 3, 4, 5, 6, 7, 0, 2, 1, 3, 4, 6, 5, 7, 0, 4, 1, 5, 2, 6, 3, 7]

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
