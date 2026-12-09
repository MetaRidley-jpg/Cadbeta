class_name SkateScore
extends RefCounted
## Trick score + COMBO chain for the skate test (pass 3, docs/skate-test.md).
## Every clean air (over MIN_AIR s) and every grind adds a trick to the live combo.
## The combo BANKS when you roll on the ground for COMBO_GRACE s: points = sum x tricks.
## A bail LOSES the live combo. Knobs: the constants below.
## RUSH (track pass, T: "the more tricks you do the faster you can do tricks"): every trick adds
## RUSH_STEP to a multiplier on the board's spin rate + ollie charge speed (SkateBoard.trick_k),
## up to RUSH_MAX. It holds RUSH_HOLD s after the last trick, then drains.
## TRICK SPEED (T 2026-12-09: "instead of rings increasing the speed over time like riders, speed is
## temorarily increased based on your successful tricks, resetting when you bail"): RUSH also raises the
## board's top speed (SkateBoard.speed_k = 1 + SPEED_K x the RUSH gain share). A bail RESETS RUSH to x1
## (RUSH_KEEP 0; it was 0.5, the Riders impulse shape). The speed goes when RUSH drains: no level kept.

signal banked(points: int, names: Array, mult: int)
signal lost(names: Array)

const COMBO_GRACE := 0.7        # seconds on the ground that end (bank) a combo
const MIN_AIR := 0.35           # shorter airs are not tricks
const AIR_PTS := 100.0          # per second of air
const HEIGHT_PTS := 60.0        # per metre of height
const SPIN_PTS := 150           # per 180
const FLIP_PTS := 300.0         # per whole flip
const RANK_K := 0.15            # pass 4: trick points x (1 + RANK_K x rank index); C = x1, X = x1.9
const GRIND_DIST_PTS := 25.0    # per metre of grind
const GRIND_TIME_PTS := 50.0    # per second of grind
const SLIDE_K := 1.5            # any grind but a 50-50
const BIG_AIR_M := 3.0          # height for "BIG AIR"

var score := 0
var best := 0
var combo: Array = []           # trick names
var combo_pts := 0
var _ground_t := 0.0
var wk := 1.0                   # pass 6: the park scale (BIG AIR height scales with it)
const RUSH_STEP := 0.1
const RUSH_MAX := 2.0
const RUSH_HOLD := 3.0
const RUSH_DRAIN := 0.25        # per second, after the hold
const RUSH_KEEP := 0.0          # a bail keeps this share of the RUSH gain (T 2026-12-09: a bail resets; was 0.5)
const SPEED_K := 0.2            # TRICK SPEED: at RUSH_MAX the cruise + pump top speeds are x (1 + this)
const RUSH_LOCK := 8.0          # MAX RUSH LOCK (Riders study, impulse shape): a trick AT the cap holds it this long
signal rush_max
var rush := 1.0
var _rush_hold := 0.0
var _b: SkateBoard

func attach(b: SkateBoard) -> void:
	wk = b.wk
	_b = b
	b.landed.connect(_on_landed)
	b.grind_ended.connect(_on_grind)
	b.bailed.connect(_on_bail)

func tick(dt: float, b: SkateBoard) -> void:
	if _rush_hold > 0.0:
		_rush_hold -= dt
	else:
		rush = maxf(1.0, rush - RUSH_DRAIN * dt)
	b.trick_k = rush
	b.speed_k = speed_mult()
	if combo.is_empty():
		return
	if b.grounded and not b.grinding and b.bail_t <= 0.0:
		_ground_t += dt
		if _ground_t >= COMBO_GRACE:
			_bank()
	else:
		_ground_t = 0.0

## The live combo line; a grind in progress shows at the end (it scores when it ends).
func live_text(b: SkateBoard = null) -> String:
	var names: Array = combo.duplicate()
	if b != null and b.grinding:
		names.append(b.grind_kind + "...")
	if names.is_empty():
		return ""
	return "%s\nX%d  %d" % [" + ".join(names), names.size(), combo_pts]

static func trick_name(info: Dictionary, k := 1.0) -> String:
	var name := ""
	if info.spin >= 180:
		name = "%d " % info.spin
	var fl: int = info.get("flip", 0)
	if fl != 0:
		name += ["", "", "DOUBLE ", "TRIPLE "][mini(absi(fl), 3)] + ("FRONTFLIP" if fl > 0 else "BACKFLIP")
		return ("VERT " if info.vert else "") + name
	if info.vert:
		name += "VERT AIR"
	elif info.height >= BIG_AIR_M * k:
		name += "BIG AIR"
	else:
		name += "AIR"
	return name

func _on_landed(clean: bool, info: Dictionary) -> void:
	if not clean or info.air < MIN_AIR:
		return
	var pts: float = info.air * AIR_PTS + maxf(info.height, 0.0) * HEIGHT_PTS + int(info.spin / 180) * SPIN_PTS + absi(info.get("flip", 0)) * FLIP_PTS
	pts *= 1.0 + RANK_K * SkateBoard.RANKS.find(info.get("rank", "C"))
	_add(trick_name(info, wk), int(pts))
	_ground_t = 0.0

func _on_grind(info: Dictionary) -> void:
	if info.bailed:
		return
	var pts: float = info.dist * GRIND_DIST_PTS + info.time * GRIND_TIME_PTS
	if info.kind != "50-50":
		pts *= SLIDE_K
	_add(info.kind, int(pts))

func _on_bail() -> void:
	rush = 1.0 + (rush - 1.0) * RUSH_KEEP
	_rush_hold = 0.0
	if _b:
		_b.trick_k = rush
		_b.speed_k = speed_mult()
	if not combo.is_empty():
		lost.emit(combo.duplicate())
	combo.clear()
	combo_pts = 0
	_ground_t = 0.0

func _add(name: String, pts: int) -> void:
	combo.append(name)
	combo_pts += pts
	var was := rush
	rush = minf(RUSH_MAX, rush + RUSH_STEP)
	if rush >= RUSH_MAX and was < RUSH_MAX:
		rush_max.emit()
	_rush_hold = RUSH_LOCK if rush >= RUSH_MAX else RUSH_HOLD
	if _b:
		_b.trick_k = rush
		_b.speed_k = speed_mult()

func _bank() -> void:
	var total := combo_pts * combo.size()
	score += total
	best = maxi(best, total)
	banked.emit(total, combo.duplicate(), combo.size())
	combo.clear()
	combo_pts = 0
	_ground_t = 0.0

## MAX RUSH LOCK on: the cap holds (the HUD bar flashes).
func rush_locked() -> bool:
	return rush >= RUSH_MAX and _rush_hold > 0.0

## TRICK SPEED: the top-speed multiplier this RUSH gives (x1 at no RUSH, x1 + SPEED_K at the cap).
func speed_mult() -> float:
	return 1.0 + SPEED_K * clampf((rush - 1.0) / (RUSH_MAX - 1.0), 0.0, 1.0)
