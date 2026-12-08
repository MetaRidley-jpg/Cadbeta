class_name SkateFeed
extends RefCounted
## THE FEED: what the HUD says about your riding, in fixed LANES (docs/riders-gameplay-notes.md).
## T (2026-12-08): "Everything except blur take more notes and deliberate with a sub agent first ..."
## Shapes read off Riders gameplay frames; our own words, layout and pixel look.
## Pure logic (no drawing): SkateTestScene.FeedView draws it, tests/skate_test.gd checks it.
## LANES (each has its own slot, so nothing overwrites anything else):
##   WORDS    left column, a STAIRCASE: one word per trick EVENT (pop grade, LAUNCH, spin, flip,
##            CATCH, grind). A spin / flip word GROWS IN PLACE (SPIN 180 -> 360), never a word per
##            180. Max WORDS_MAX; the oldest drops off the top. Clears WORDS_HOLD s after a landing.
##   AXES     live degree counters, one line per axis (SPIN, FLIP) in the order they started.
##            A line FREEZES when its axis stops turning (AXIS_STILL s with no change).
##   RANK     the landing rank (big letter) + the trick line, RANK_HOLD s. Then the combo BANK
##            count-up (+0 -> +total over COUNT_T s) in the same slot.
##   BANNER   a section / spot name, BANNER_HOLD s; the same name again within BANNER_COOL s is skipped.
##   SIGN     a turn warning (dir -1 left / +1 right), set by the scene from the path ahead.

const WORDS_MAX := 4
const WORDS_HOLD := 1.0         # words stay this long after the landing
const WORD_IN := 0.2            # a new word slides in over this (s)
const SPIN_WORD_AT := 150.0     # a spin word shows past this (the board rounds to the nearest 180)
const FLIP_WORD_AT := 300.0     # a flip word shows past this many degrees (the board rounds a flip from 180)
const AXIS_STILL := 0.15        # an axis with no change for this long = frozen
const AXIS_MIN := 20.0          # an axis line opens past this many degrees
const RANK_HOLD := 1.2
const COUNT_T := 0.5            # the bank count-up runs this long
const BANK_HOLD := 1.4          # the bank line stays this long (count-up included)
const BANNER_HOLD := 1.4
const BANNER_COOL := 8.0
const SIGN_HOLD := 0.6          # a sign stays up this long after its last trigger

var words: Array = []           # [{text, kind, age, col}] oldest first
var axes: Array = []            # [{name, deg, still, frozen}] in start order
var rank := ""                  # "" = none
var rank_line := ""
var rank_t := 0.0
var bank_total := 0
var bank_mult := 0
var bank_t := -1.0              # < 0 = no bank shown; else time since the bank
var banner := ""
var banner_t := 0.0
var _banner_seen := {}          # name -> time left on its cooldown
var sign_dir := 0
var sign_t := 0.0
var _clear_t := -1.0            # >= 0: words + axes clear when it runs out
var in_air := false             # between took_off and landed (a ground-lock wobble is not an air)
var _spin_word := -1
var _flip_word := -1

const COL_POP := {"PERFECT": Color(0.45, 1, 0.55), "GOOD": Color(1, 0.92, 0.35), "EARLY": Color(1, 0.6, 0.3), "LATE": Color(1, 0.6, 0.3)}
const COL_SPIN := Color(0.45, 0.95, 1.0)
const COL_FLIP := Color(1.0, 0.55, 0.9)
const COL_MOVE := Color(0.75, 0.55, 1.0)
const COL_GRIND := Color(1.0, 0.75, 0.3)

func attach(b: SkateBoard) -> void:
	b.took_off.connect(func(_v):
		_air_start()
		in_air = true)
	b.lip_popped.connect(func(g, _q): add_word("%s POP" % g, "pop", COL_POP.get(g, Color.WHITE)))
	b.launched.connect(func(): add_word("LAUNCH", "move", COL_MOVE))
	b.caught.connect(func(): add_word("CATCH", "move", Color(1, 0.85, 0.3)))
	b.grind_started.connect(func(k, _n):
		_air_start()
		add_word(k, "grind", COL_GRIND))
	b.grind_ended.connect(func(_i): _clear_t = WORDS_HOLD)
	b.landed.connect(_on_landed)
	b.bailed.connect(func():
		in_air = false
		clear_words())

## A new air or grind: stop a pending clear; a fresh air starts fresh counters.
func _air_start() -> void:
	if _clear_t >= 0.0:                              # the last trick's words are still up: drop them now
		clear_words()
	_clear_t = -1.0
	axes.clear()
	_spin_word = -1
	_flip_word = -1

func clear_words() -> void:
	words.clear()
	axes.clear()
	_spin_word = -1
	_flip_word = -1
	_clear_t = -1.0

## Add a word at the bottom of the staircase; past WORDS_MAX the oldest drops off the top.
func add_word(text: String, kind: String, col: Color) -> int:
	if _clear_t >= 0.0:                              # the last trick's words are still up: a new trick replaces them
		clear_words()
	words.append({"text": text, "kind": kind, "age": 0.0, "col": col})
	while words.size() > WORDS_MAX:
		words.pop_front()
		_spin_word -= 1
		_flip_word -= 1
	return words.size() - 1

## Grow a word in place (its age is kept: it does not slide in again). Index < 0 = add it.
func _grow(i: int, text: String, kind: String, col: Color) -> int:
	if i >= 0 and i < words.size():
		words[i].text = text
		return i
	return add_word(text, kind, col)

## The spin word: half-turns (rounded, as the board scores them) -> "SPIN 180", "SPIN 360" ... (our own words).
static func spin_word(deg: float) -> String:
	return "SPIN %d" % (int(roundf(absf(deg) / 180.0)) * 180)   # the board's own count (it rounds)

## The flip word: whole flips done (signed: + front) -> "BACKFLIP", "DOUBLE BACKFLIP" ...
static func flip_word(n: int) -> String:
	return ["", "", "DOUBLE ", "TRIPLE ", "QUAD "][mini(absi(n), 4)] + ("FRONTFLIP" if n > 0 else "BACKFLIP")

func tick(dt: float, b: SkateBoard) -> void:
	for w in words:
		w.age += dt
	if in_air and not b.grounded and not b.grinding and b.bail_t <= 0.0:
		var sd := rad_to_deg(b.air_spin)
		var fd := rad_to_deg(b.air_flip)
		_axis("SPIN", absf(sd), dt)
		_axis("FLIP", absf(fd), dt)
		if absf(sd) >= SPIN_WORD_AT:
			_spin_word = _grow(_spin_word, spin_word(sd), "spin", COL_SPIN)
		var nf := int(roundf(b.air_flip / TAU)) if absf(fd) >= FLIP_WORD_AT else 0   # the board's own count (it rounds)
		if nf != 0:
			_flip_word = _grow(_flip_word, flip_word(nf), "flip", COL_FLIP)
	if _clear_t >= 0.0:
		_clear_t -= dt
		if _clear_t < 0.0:
			clear_words()
	rank_t = maxf(0.0, rank_t - dt)
	if bank_t >= 0.0:
		bank_t += dt
		if bank_t > BANK_HOLD:
			bank_t = -1.0
	banner_t = maxf(0.0, banner_t - dt)
	for k in _banner_seen.keys():
		_banner_seen[k] -= dt
		if _banner_seen[k] <= 0.0:
			_banner_seen.erase(k)
	sign_t = maxf(0.0, sign_t - dt)
	if sign_t <= 0.0:
		sign_dir = 0

## One axis line: opens past AXIS_MIN, counts live, freezes when it stops changing.
func _axis(name: String, deg: float, dt: float) -> void:
	var ax: Dictionary = {}
	for a in axes:
		if a.name == name:
			ax = a
	if ax.is_empty():
		if deg < AXIS_MIN:
			return
		ax = {"name": name, "deg": deg, "still": 0.0, "frozen": false}
		axes.append(ax)
		return
	if absf(deg - ax.deg) < 0.5:
		ax.still += dt
		ax.frozen = ax.still >= AXIS_STILL
	else:
		ax.still = 0.0
		ax.frozen = false
	ax.deg = deg

func _on_landed(clean: bool, info: Dictionary) -> void:
	in_air = false
	for a in axes:
		a.frozen = true
	if not clean:
		clear_words()
		return
	_clear_t = WORDS_HOLD
	if info.air >= SkateScore.MIN_AIR:
		rank = info.get("rank", "C")
		rank_line = "%s  %.1fS  %.1fM" % [info.get("grade", ""), info.air, info.height]
		rank_t = RANK_HOLD

## The combo banked: the count-up runs in the rank slot.
func bank(total: int, mult: int) -> void:
	bank_total = total
	bank_mult = mult
	bank_t = 0.0

## The count-up value now (0 -> total over COUNT_T, never past it).
func bank_shown() -> int:
	if bank_t < 0.0:
		return 0
	return int(round(bank_total * clampf(bank_t / COUNT_T, 0.0, 1.0)))

## A section / spot banner (skipped if the same name showed within BANNER_COOL s). True = shown.
func show_banner(name: String) -> bool:
	if _banner_seen.has(name):
		return false
	banner = name
	banner_t = BANNER_HOLD
	_banner_seen[name] = BANNER_COOL
	return true

## A turn warning (dir -1 = left, +1 = right); the scene calls it every frame the turn is ahead.
func warn_turn(dir: int) -> void:
	sign_dir = dir
	sign_t = SIGN_HOLD
