class_name SwarmSim
extends RefCounted
## BROODRUSH: the swarm-rush game rules (docs/broodrush.md). No drawing, no input: the view
## reads this state and calls the order functions. Fixed step (`TICK`), seeded: the same orders
## give the same game, so tests can run it headless and fast.
##
## Shape: your HIVE grows EGGS (max EGG_MAX). Spend BIO on an egg: a DRONE (works the BIO patches),
## a pair of SKITTERS (cheap fast biters, needs the SPAWN PIT), or a NEST (+food cap).
## The PIT costs a drone. The OUTPOST (AI) on the right grows guards and turrets on a clock:
## hit it early with a flood, or later with a bigger flood. Kill its CORE = win.

# ---------------------------------------------------------------- BALANCE (tuning knobs)
const TICK := 1.0 / 30.0
const W := 416.0                        # world size in low-res pixels (the view draws 1 unit = 1 px)
const H := 234.0
const HIVE_POS := Vector2(56, 117)
const CORE_POS := Vector2(360, 117)
const START_BIO := 50.0
const START_DRONES := 4
const EGG_MAX := 4
const EGG_TIME := 8.0                   # one new egg every N s while under EGG_MAX
const HIVE_FOOD := 10.0
const NEST_FOOD := 8.0
const PATCHES := 6                      # BIO patches round the hive
const PATCH_BIO := 1500.0
const PATCH_R := 30.0                   # patch ring radius from the hive
const MINE_TIME := 2.0
const CARRY := 5.0
const PIT_COST := 150.0
const PIT_TIME := 30.0
const MAX_UNITS := 400                  # hard cap (perf); food cap bites far before this

# kind -> stats. cost = bio, food = food used, time = morph / build seconds,
# n = units out of one egg, aggro = range at which an attack-move or idle unit picks a fight.
const KINDS := {
	"drone":   {"hp": 30.0,  "r": 2.0, "speed": 34.0, "dps": 4.0,  "range": 3.0,  "period": 0.8, "cost": 50.0,  "food": 1.0, "time": 8.0,  "n": 1, "aggro": 20.0},
	"skitter": {"hp": 32.0,  "r": 1.6, "speed": 48.0, "dps": 10.0, "range": 3.0,  "period": 0.5, "cost": 50.0,  "food": 0.5, "time": 11.0, "n": 2, "aggro": 46.0},
	"nest":    {"hp": 120.0, "r": 4.0, "speed": 10.0, "dps": 0.0,  "range": 0.0,  "period": 1.0, "cost": 100.0, "food": 0.0, "time": 14.0, "n": 1, "aggro": 0.0},
	"cocoon":  {"hp": 60.0,  "r": 2.5, "speed": 0.0,  "dps": 0.0,  "range": 0.0,  "period": 1.0, "cost": 0.0,   "food": 0.0, "time": 0.0,  "n": 1, "aggro": 0.0},
	"hive":    {"hp": 1500.0,"r": 12.0,"speed": 0.0,  "dps": 0.0,  "range": 0.0,  "period": 1.0, "cost": 0.0,   "food": 0.0, "time": 0.0,  "n": 1, "aggro": 0.0},
	"pit":     {"hp": 500.0, "r": 7.0, "speed": 0.0,  "dps": 0.0,  "range": 0.0,  "period": 1.0, "cost": 150.0, "food": 0.0, "time": 30.0, "n": 1, "aggro": 0.0},
	# the OUTPOST (team 1)
	"core":    {"hp": 1000.0,"r": 12.0,"speed": 0.0,  "dps": 0.0,  "range": 0.0,  "period": 1.0, "cost": 0.0,   "food": 0.0, "time": 0.0,  "n": 1, "aggro": 0.0},
	"worker":  {"hp": 50.0,  "r": 2.0, "speed": 30.0, "dps": 6.0,  "range": 3.0,  "period": 0.8, "cost": 0.0,   "food": 0.0, "time": 0.0,  "n": 1, "aggro": 0.0},
	"guard":   {"hp": 70.0,  "r": 2.5, "speed": 26.0, "dps": 9.0,  "range": 30.0, "period": 0.9, "cost": 0.0,   "food": 0.0, "time": 0.0,  "n": 1, "aggro": 44.0},
	"turret":  {"hp": 320.0, "r": 5.0, "speed": 0.0,  "dps": 16.0, "range": 46.0, "period": 0.7, "cost": 0.0,   "food": 0.0, "time": 0.0,  "n": 1, "aggro": 46.0},
}
# The OUTPOST clock: [time s, kind, where] where = offset from the core. Repeats after the list:
# a guard every AI_GUARD_EVERY s. At AI_PUSH_AT the guards walk out and hunt your hive.
const AI_PLAN := [
	[0.0, "worker", Vector2(-10, -16)], [0.0, "worker", Vector2(-10, 16)], [0.0, "worker", Vector2(14, -18)],
	[10.0, "worker", Vector2(14, 18)], [22.0, "worker", Vector2(-12, 0)],
	[36.0, "worker", Vector2(0, -22)], [60.0, "worker", Vector2(0, 22)],
	[50.0, "guard", Vector2(-24, -8)], [70.0, "guard", Vector2(-24, 8)],
	[95.0, "turret", Vector2(-30, -20)], [110.0, "guard", Vector2(-28, 0)],
	[140.0, "turret", Vector2(-30, 20)], [160.0, "guard", Vector2(-22, -14)],
	[185.0, "turret", Vector2(-42, 0)],
]
const AI_GUARD_EVERY := 16.0
const AI_GUARD_FROM := 175.0
const AI_PUSH_AT := 240.0               # guards march on the hive from here (a late game punishes)
const AI_PULL_R := 60.0                 # workers fight back when a biter is this close to the core

const SEP_R := 4.5                      # boids: separation radius
const SEP_K := 60.0
const SEP_MAX := 10                     # perf: a unit is pushed by at most N neighbours a step (dense piles)
const GRID := 8.0                       # spatial hash cell

# ---------------------------------------------------------------- state
class Unit extends RefCounted:
	var id := 0
	var team := 0                       # 0 = the brood (you), 1 = the outpost (AI)
	var kind := ""
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var face := Vector2.RIGHT           # last move direction (the view turns sprites with it)
	var hp := 1.0
	var max_hp := 1.0
	var r := 2.0
	var speed := 0.0
	var dps := 0.0
	var range := 0.0
	var period := 1.0
	var aggro := 0.0
	var cool := 0.0                     # attack cooldown
	var order := "idle"                 # idle move amove attack harvest
	var goal := Vector2.ZERO
	var target: Unit = null
	var carry := 0.0                    # drones / workers: bio in hand
	var patch := -1
	var timer := 0.0                    # mining / morph / build progress (s)
	var build_time := 0.0               # cocoon + pit: total time (progress = timer / build_time)
	var into := ""                      # cocoon: what it hatches into
	var done := true                    # buildings: false while being built
	var hit_flash := 0.0                # view: seconds of white flash left
	var age := 0.0
	var anchor := Vector2.ZERO          # outpost units: home spot
	func alive() -> bool: return hp > 0.0
	func is_building() -> bool: return kind == "hive" or kind == "pit" or kind == "core" or kind == "turret" or kind == "cocoon"
	func is_army() -> bool: return kind == "skitter"
	func progress() -> float: return clampf(timer / build_time, 0.0, 1.0) if build_time > 0.0 else 1.0

var rng := RandomNumberGenerator.new()
var units: Array = []                   # Array[Unit], alive only (dead are removed each step)
var patches: Array = []                 # [{"pos": Vector2, "bio": float, "team": int, "busy": Unit}]
var bio := START_BIO
var bio_mined := 0.0                    # total, for the end screen
var eggs := 1
var egg_timer := 0.0
var rally := Vector2(140, 117)
var rally_attack := false               # true: new skitters attack-move to the rally point
var time := 0.0
var state := "play"                     # play | win | lose
var end_time := 0.0
var kills := 0
var lost := 0
var hatched := 0                        # skitters hatched (the swarm counter)
var hive: Unit
var core: Unit
var _next_id := 1
var _events: Array = []                 # view effects: {"type", "pos", ...}; take_events() empties it
var _ai_step := 0
var _ai_next_guard := AI_GUARD_FROM
var _mgrid: Array = [{}, {}]            # perf: per team, cell -> living movers (see _build_grid)
const EGRID := 32.0                     # perf: coarse cell for enemy searches (aggro radii are 20..80)
var _emov: Array = [{}, {}]             # perf: per team, coarse cell -> movers (enemy searches)
var _ebld: Array = [[], []]             # perf: per team, buildings (enemy searches)
var _by_id := {}                        # perf: id -> Unit for unit_by_id (spawn adds, _cull drops)
var _blocks: Array = []                 # perf: buildings that push movers (not cocoons), set per step

func _init(seed_value := 1) -> void:
	rng.seed = seed_value
	hive = spawn("hive", 0, HIVE_POS)
	core = spawn("core", 1, CORE_POS)
	for i in PATCHES:                   # a half ring behind the hive (the left edge side)
		var a := PI * 0.5 + PI * (float(i) + 0.5) / PATCHES
		patches.append({"pos": HIVE_POS + Vector2(cos(a), sin(a)) * PATCH_R, "bio": PATCH_BIO, "team": 0, "busy": null})
	for i in 5:
		var a2 := -PI * 0.5 + PI * (float(i) + 0.5) / 5.0
		patches.append({"pos": CORE_POS + Vector2(cos(a2), sin(a2)) * PATCH_R, "bio": PATCH_BIO, "team": 1, "busy": null})
	for i in START_DRONES:
		var d := spawn("drone", 0, HIVE_POS + Vector2(14, -6 + i * 4))
		d.order = "harvest"

# ---------------------------------------------------------------- queries (the view uses these)
func food_used() -> float:
	var f := 0.0
	for u: Unit in units:
		if u.team == 0:
			f += float(KINDS[u.kind]["food"]) if u.kind != "cocoon" else float(KINDS[u.into]["food"]) * float(KINDS[u.into]["n"])
	return f

func food_cap() -> float:
	var c := HIVE_FOOD
	for u: Unit in units:
		if u.team == 0 and u.kind == "nest":
			c += NEST_FOOD
	return c

func pit_state() -> String:             # none | building | done
	for u: Unit in units:
		if u.team == 0 and u.kind == "pit":
			return "done" if u.done else "building"
	return "none"

func pit() -> Unit:
	for u: Unit in units:
		if u.team == 0 and u.kind == "pit":
			return u
	return null

func count(kind: String, team := 0) -> int:
	var n := 0
	for u: Unit in units:
		if u.team == team and u.kind == kind:
			n += 1
	return n

## Why a morph cannot happen now ("" = it can). Reasons are short HUD words.
func morph_block(kind: String) -> String:
	if state != "play": return "OVER"
	if eggs <= 0: return "NO EGG"
	if bio < float(KINDS[kind]["cost"]): return "NEED BIO"
	if kind == "skitter" and pit_state() != "done": return "NEED PIT"
	var add := float(KINDS[kind]["food"]) * float(KINDS[kind]["n"])
	if add > 0.0 and food_used() + add > food_cap() + 0.001: return "NEED NEST"
	if units.size() >= MAX_UNITS: return "MAX"
	return ""

func pit_block() -> String:
	if state != "play": return "OVER"
	if pit_state() != "none": return "HAVE PIT"
	if bio < PIT_COST: return "NEED BIO"
	if _pick_drone() == null: return "NO DRONE"
	return ""

func unit_by_id(id: int) -> Unit:
	return _by_id.get(id) as Unit

## Team-0 movable units inside a rect. army_only skips drones (a box over the mineral line
## picks the army, like a real player wants; with no army in it, drones count).
func select_rect(rect: Rect2, army_first := true) -> Array:
	var ids: Array = []
	var drones: Array = []
	var rr := rect.abs()
	for u: Unit in units:
		if u.team != 0 or u.is_building() or u.kind == "nest":
			continue
		if rr.grow(u.r).has_point(u.pos):
			if u.kind == "drone": drones.append(u.id)
			else: ids.append(u.id)
	if ids.is_empty() or not army_first:
		ids.append_array(drones)
	return ids

## The unit nearest to p within radius (any team), or null. For click-select and right-click targets.
func unit_at(p: Vector2, radius := 6.0, team := -1) -> Unit:
	var best: Unit = null
	var bd := radius
	for u: Unit in units:
		if team >= 0 and u.team != team:
			continue
		var d := u.pos.distance_to(p) - u.r
		if d < bd:
			bd = d
			best = u
	return best

func army_ids() -> Array:
	var ids: Array = []
	for u: Unit in units:
		if u.team == 0 and u.is_army():
			ids.append(u.id)
	return ids

func take_events() -> Array:
	var e := _events
	_events = []
	return e

# ---------------------------------------------------------------- orders (the view calls these)
func morph(kind: String) -> bool:
	if morph_block(kind) != "":
		return false
	bio -= float(KINDS[kind]["cost"])
	eggs -= 1
	var c := spawn("cocoon", 0, _egg_spot())
	c.into = kind
	c.build_time = float(KINDS[kind]["time"])
	_event("morph", c.pos, {"kind": kind})
	return true

func build_pit() -> bool:
	if pit_block() != "":
		return false
	var d := _pick_drone()
	bio -= PIT_COST
	var p := spawn("pit", 0, HIVE_POS + Vector2(22, 26))
	p.done = false
	p.build_time = PIT_TIME
	p.hp = p.max_hp * 0.2
	_free_patch(d)
	_kill(d, false)                     # the drone BECOMES the pit
	_event("build", p.pos, {})
	return true

func order(ids: Array, p: Vector2, attack_move: bool) -> void:
	p = Vector2(clampf(p.x, 2, W - 2), clampf(p.y, 2, H - 2))
	for id in ids:
		var u := unit_by_id(id)
		if u == null or u.team != 0 or u.speed <= 0.0:
			continue
		_free_patch(u)
		u.order = "amove" if attack_move else "move"
		u.goal = p
		u.target = null
	_event("order", p, {"attack": attack_move})

func order_target(ids: Array, t: Unit) -> void:
	for id in ids:
		var u := unit_by_id(id)
		if u == null or u.team != 0 or u.speed <= 0.0:
			continue
		_free_patch(u)
		if t.team == 0 and u.kind == "drone":
			u.order = "harvest"         # right-click own stuff with drones = back to work
			continue
		u.order = "attack"
		u.target = t
		u.goal = t.pos
	_event("order", t.pos, {"attack": true})

## Drones back to work (any selected drones, or all idle ones if ids is empty).
func order_harvest(ids: Array) -> void:
	for u: Unit in units:
		if u.team == 0 and u.kind == "drone" and (ids.has(u.id) or (ids.is_empty() and u.order == "idle")):
			u.order = "harvest"
			u.target = null

func set_rally(p: Vector2, attack := true) -> void:
	rally = Vector2(clampf(p.x, 4, W - 4), clampf(p.y, 4, H - 4))
	rally_attack = attack
	_event("rally", rally, {})

# ---------------------------------------------------------------- the step
func step(dt := TICK) -> void:
	if state != "play":
		time += dt                      # keep effects alive on the end screen
		return
	time += dt
	if eggs < EGG_MAX:
		egg_timer += dt
		if egg_timer >= EGG_TIME:
			egg_timer -= EGG_TIME
			eggs += 1
			_event("egg", HIVE_POS, {})
	else:
		egg_timer = 0.0
	_ai(dt)
	_build_grid()
	for u: Unit in units:
		if u.alive():
			_unit(u, dt)
	_cull()
	if not core.alive() and state == "play":
		state = "win"
		end_time = time
		_event("win", core.pos, {})
	elif not hive.alive() and state == "play":
		state = "lose"
		end_time = time
		_event("lose", hive.pos, {})

func _unit(u: Unit, dt: float) -> void:
	u.age += dt
	u.hit_flash = maxf(0.0, u.hit_flash - dt)
	u.cool = maxf(0.0, u.cool - dt)
	match u.kind:
		"cocoon":
			u.timer += dt
			if u.timer >= u.build_time:
				_hatch(u)
			return
		"pit":
			if not u.done:
				u.timer += dt
				u.hp = minf(u.max_hp, u.hp + u.max_hp * 0.8 / PIT_TIME * dt)
				if u.timer >= u.build_time:
					u.done = true
					_event("pit_done", u.pos, {})
			return
		"hive", "core":
			return
		"turret":
			_fight_from_spot(u)
			return
	# movers
	var want := Vector2.ZERO            # desired velocity
	match u.order:
		"harvest":
			want = _harvest(u, dt)
		"move":
			want = _seek(u, u.goal, 1.5)
			if u.pos.distance_to(u.goal) < 3.0 + _crowd(u):
				u.order = "idle"
		"amove":
			var t := _nearest_enemy(u, u.aggro)
			if t != null:
				want = _engage(u, t)
			else:
				want = _seek(u, u.goal, 1.5)
				if u.pos.distance_to(u.goal) < 4.0 + _crowd(u):
					u.order = "idle"
		"attack":
			if u.target == null or not u.target.alive():
				u.order = "amove" if u.team == 0 else "idle"
				u.goal = u.pos if u.team == 0 else u.anchor
				u.target = null
			else:
				want = _engage(u, u.target)
		"guard":                        # outpost units: hold the anchor, fight what comes in range
			var g := _nearest_enemy(u, u.aggro)
			if g != null and g.pos.distance_to(core.pos) < 110.0:
				want = _engage(u, g)
			else:
				want = _seek(u, u.anchor, 2.0)
		"idle":
			if u.aggro > 0.0 and (u.team == 0 or u.kind != "worker"):
				var t2 := _nearest_enemy(u, u.aggro * (0.6 if u.kind == "drone" else 1.0))
				if t2 != null and (u.kind != "drone" or t2.pos.distance_to(u.pos) < 12.0):
					want = _engage(u, t2)
	# boids separation (same team, not buildings)
	var sep := Vector2.ZERO
	if not (u.order == "harvest" and u.timer > 0.0):   # a miner on its patch is not shoved off
		var mg: Dictionary = _mgrid[u.team]   # perf: same-team movers only, no per-pair filters
		var up := u.pos
		var hr := SEP_R + u.r * 0.5
		var gx := int(up.x / GRID)
		var gy := int(up.y / GRID)
		var contacts := 0
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var cell: Variant = mg.get(Vector2i(gx + dx, gy + dy))
				if cell == null:
					continue
				for o: Unit in cell:
					var d := up - o.pos
					var rr := hr + o.r * 0.5
					if d.length_squared() >= rr * rr or o == u:
						continue
					var l := d.length()
					if l < 0.01:
						d = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
						l = d.length() + 0.01
					sep += d / l * (rr - l) / rr
					contacts += 1
					if contacts >= SEP_MAX:
						break
				if contacts >= SEP_MAX:
					break
			if contacts >= SEP_MAX:
				break
	var v := want + sep * SEP_K
	if v.length() > u.speed * 1.3:
		v = v.normalized() * u.speed * 1.3
	u.vel = u.vel.lerp(v, clampf(dt * 12.0, 0.0, 1.0))
	u.pos += u.vel * dt
	# buildings push movers out
	for b: Unit in _blocks:
		if b != u:
			var d2 := u.pos - b.pos
			var minr := b.r + u.r * 0.5
			if d2.length_squared() < minr * minr and d2.length_squared() > 0.0001:
				u.pos = b.pos + d2.normalized() * minr
	u.pos = Vector2(clampf(u.pos.x, 1, W - 1), clampf(u.pos.y, 1, H - 1))
	if u.vel.length_squared() > 4.0:
		u.face = u.vel.normalized()

func _seek(u: Unit, p: Vector2, slow_r: float) -> Vector2:
	var d := p - u.pos
	var l := d.length()
	if l < 0.01:
		return Vector2.ZERO
	return d / l * u.speed * clampf(l / slow_r, 0.0, 1.0)

## Rough radius of the crowd: many units sharing one goal stop in a disc, not a dot.
func _crowd(u: Unit) -> float:
	var n := 0
	var mg: Dictionary = _mgrid[u.team]
	var gx := int(u.pos.x / GRID)
	var gy := int(u.pos.y / GRID)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var cell: Variant = mg.get(Vector2i(gx + dx, gy + dy))
			if cell != null:
				n += (cell as Array).size()
	return sqrt(float(n)) * 2.5

## Close in and hit. Melee units spread round the target: each aims at its own spot on a ring.
func _engage(u: Unit, t: Unit) -> Vector2:
	var reach := u.range + u.r + t.r
	var d := t.pos - u.pos
	var l := d.length()
	if l <= reach + 0.5:
		if u.cool <= 0.0:
			_hit(u, t)
		if u.range > 6.0:
			return Vector2.ZERO          # ranged: stand and shoot
		return d.normalized() * 4.0 if l > reach * 0.7 else Vector2.ZERO
	if u.range <= 6.0 and l < reach + 18.0:
		# surround: aim at a spot on the ring, offset by the unit's id (stable, spreads them).
		# Golden-ratio steps: every id gets its own angle (a fixed set of spots piled the swarm up)
		var a := d.angle() + PI + (fposmod(float(u.id) * 0.618034, 1.0) - 0.5) * 3.8
		var spot := t.pos + Vector2(cos(a), sin(a)) * reach * 0.9
		return _seek(u, spot, 1.0)
	return d / l * u.speed

func _fight_from_spot(u: Unit) -> void:
	if u.cool > 0.0:
		return
	var t := _nearest_enemy(u, u.range + 4.0)
	if t != null and u.pos.distance_to(t.pos) <= u.range + u.r + t.r:
		_hit(u, t)

func _hit(u: Unit, t: Unit) -> void:
	u.cool = u.period
	var dmg := u.dps * u.period
	t.hp -= dmg
	t.hit_flash = 0.12
	if u.range > 6.0:
		_event("shot", u.pos, {"to": t.pos, "kind": u.kind})
	else:
		_event("bite", t.pos, {"kind": u.kind})
	if t.hp <= 0.0:
		if t.team == 1: kills += 1
		else: lost += 1
		_kill(t, true)
	elif t.team == 1 and u.team == 0 and t.order == "harvest":
		t.order = "attack"              # a hit worker turns on its biter
		t.target = u

func _nearest_enemy(u: Unit, radius: float) -> Unit:
	var et := 1 - u.team
	var best_unit: Unit = null          # non-buildings first: biters go for what shoots back
	var bdu := radius * radius
	# perf: enemy movers from the coarse grid. The grid holds step-start cells; the +4 margin
	# covers a step of motion, the exact distance test below decides (ties may break differently).
	var g: Dictionary = _emov[et]
	var reach := radius + 4.0
	var x1 := int(floorf((u.pos.x + reach) / EGRID))
	var y0 := int(floorf((u.pos.y - reach) / EGRID))
	var y1 := int(floorf((u.pos.y + reach) / EGRID))
	for cx in range(int(floorf((u.pos.x - reach) / EGRID)), x1 + 1):
		for cy in range(y0, y1 + 1):
			var cell: Variant = g.get(Vector2i(cx, cy))
			if cell == null:
				continue
			for o: Unit in cell:
				if o.hp <= 0.0:
					continue
				var d := u.pos.distance_squared_to(o.pos)
				if d < bdu:
					bdu = d
					best_unit = o
	if best_unit != null:
		return best_unit
	var best: Unit = null
	var bd := radius * radius
	for b: Unit in _ebld[et]:
		if b.hp <= 0.0:
			continue
		var d2 := u.pos.distance_squared_to(b.pos)
		if d2 < bd:
			bd = d2
			best = b
	return best

# ---------------------------------------------------------------- economy
func _harvest(u: Unit, dt: float) -> Vector2:
	var home := hive if u.team == 0 else core
	if u.carry > 0.0:
		if u.pos.distance_to(home.pos) <= home.r + u.r + 2.0:
			if u.team == 0:
				bio += u.carry
				bio_mined += u.carry
				_event("deposit", u.pos, {"amount": u.carry})
			u.carry = 0.0
			return Vector2.ZERO
		return _seek(u, home.pos, 1.0)
	if u.patch < 0 or patches[u.patch]["bio"] <= 0.0:
		u.patch = _free_patch_for(u)
		if u.patch < 0:
			return _seek(u, home.pos + (u.pos - home.pos).normalized() * (home.r + 8.0), 2.0)
	var pa: Dictionary = patches[u.patch]
	if pa["busy"] != null and pa["busy"] != u and not (pa["busy"] as Unit).alive():
		pa["busy"] = null
	var at: Vector2 = pa["pos"]
	if u.pos.distance_to(at) > 4.0:
		u.timer = 0.0
		return _seek(u, at, 2.0)
	if pa["busy"] == null:
		pa["busy"] = u
	if pa["busy"] != u:                 # wait a moment beside it
		return Vector2.ZERO
	u.timer += dt
	if u.timer >= MINE_TIME:
		u.timer = 0.0
		var take := minf(CARRY, pa["bio"])
		pa["bio"] -= take
		u.carry = take
		pa["busy"] = null
	return Vector2.ZERO

func _free_patch_for(u: Unit) -> int:
	# the patch with the fewest claims, then the nearest
	var claims := {}
	for o: Unit in units:
		if o.team == u.team and o.patch >= 0 and o != u:
			claims[o.patch] = int(claims.get(o.patch, 0)) + 1
	var best := -1
	var bs := INF
	for i in patches.size():
		var pa: Dictionary = patches[i]
		if pa["team"] != u.team or pa["bio"] <= 0.0:
			continue
		var s := float(claims.get(i, 0)) * 1000.0 + u.pos.distance_to(pa["pos"])
		if s < bs:
			bs = s
			best = i
	return best

func _free_patch(u: Unit) -> void:
	if u.patch >= 0 and patches[u.patch]["busy"] == u:
		patches[u.patch]["busy"] = null
	u.patch = -1
	u.timer = 0.0

func _pick_drone() -> Unit:
	var best: Unit = null
	var bd := INF
	var spot := HIVE_POS + Vector2(22, 26)
	for u: Unit in units:
		if u.team == 0 and u.kind == "drone":
			var d := u.pos.distance_to(spot)
			if d < bd:
				bd = d
				best = u
	return best

func _egg_spot() -> Vector2:
	var n := count("cocoon")
	var a := -1.0 + float(n % 6) * 0.42
	return HIVE_POS + Vector2(cos(a), sin(a)) * (KINDS["hive"]["r"] + 5.0 + float(n / 6) * 5.0)

func _hatch(c: Unit) -> void:
	var kind := c.into
	var n := int(KINDS[kind]["n"])
	for i in n:
		var u := spawn(kind, 0, c.pos + Vector2(i * 2.5 - (n - 1) * 1.25, 0))
		if kind == "drone":
			u.order = "harvest"
		elif kind == "skitter":
			hatched += 1
			u.order = "amove" if rally_attack else "move"
			u.goal = rally
		elif kind == "nest":
			u.order = "move"
			u.goal = HIVE_POS + Vector2(-20 + count("nest") * 9, -40)
	_event("hatch", c.pos, {"kind": kind, "n": n})
	_kill(c, false)

# ---------------------------------------------------------------- the OUTPOST AI
func _ai(dt: float) -> void:
	while _ai_step < AI_PLAN.size() and time >= float(AI_PLAN[_ai_step][0]):
		var e: Array = AI_PLAN[_ai_step]
		_ai_spawn(e[1], CORE_POS + (e[2] as Vector2))
		_ai_step += 1
	if time >= _ai_next_guard:
		_ai_next_guard += AI_GUARD_EVERY
		_ai_spawn("guard", CORE_POS + Vector2(-26 + rng.randf_range(-6, 6), rng.randf_range(-22, 22)))
	var threat := false                 # a biter near the core: pull the workers
	for u: Unit in units:
		if u.team == 0 and u.pos.distance_to(core.pos) < AI_PULL_R and not u.is_building():
			threat = true
			break
	for u: Unit in units:
		if u.team != 1:
			continue
		if u.kind == "worker":
			if threat and (u.order == "harvest" or u.order == "idle"):
				var t := _nearest_enemy(u, AI_PULL_R + 20.0)
				if t != null:
					_free_patch(u)
					u.order = "attack"
					u.target = t
			elif not threat and u.order != "harvest":
				u.order = "harvest"
				u.target = null
		elif u.kind == "guard" and time >= AI_PUSH_AT and u.order == "guard":
			u.order = "amove"
			u.goal = hive.pos
			u.aggro = 40.0

func _ai_spawn(kind: String, p: Vector2) -> void:
	if not core.alive():
		return
	var u := spawn(kind, 1, p)
	u.anchor = p
	if kind == "worker":
		u.order = "harvest"
	elif kind == "guard":
		u.order = "amove" if time >= AI_PUSH_AT else "guard"
		u.goal = hive.pos
	_event("ai_spawn", p, {"kind": kind})

# ---------------------------------------------------------------- bookkeeping
func spawn(kind: String, team: int, p: Vector2) -> Unit:
	var s: Dictionary = KINDS[kind]
	var u := Unit.new()
	u.id = _next_id
	_next_id += 1
	u.kind = kind
	u.team = team
	u.pos = p
	u.goal = p
	u.anchor = p
	u.max_hp = s["hp"]
	u.hp = u.max_hp
	u.r = s["r"]
	u.speed = s["speed"]
	u.dps = s["dps"]
	u.range = s["range"]
	u.period = s["period"]
	u.aggro = s["aggro"]
	u.face = Vector2.RIGHT if team == 0 else Vector2.LEFT
	u.cool = rng.randf_range(0.0, u.period)   # desync first swings
	units.append(u)
	_by_id[u.id] = u
	_index_enemy(u)                     # visible to enemy searches at once (a mid-step hatch too)
	return u

func _index_enemy(u: Unit) -> void:
	if u.is_building():
		(_ebld[u.team] as Array).append(u)
		return
	var g: Dictionary = _emov[u.team]
	var k := Vector2i(int(floorf(u.pos.x / EGRID)), int(floorf(u.pos.y / EGRID)))
	var cell: Variant = g.get(k)
	if cell == null:
		g[k] = [u]
	else:
		(cell as Array).append(u)

func _kill(u: Unit, effect: bool) -> void:
	u.hp = 0.0
	_free_patch(u)
	if effect:
		_event("death", u.pos, {"kind": u.kind, "team": u.team, "big": u.is_building()})

func _cull() -> void:
	var keep: Array = []
	for u: Unit in units:
		if u.alive():
			keep.append(u)
		else:
			_by_id.erase(u.id)
	units = keep

func _event(type: String, p: Vector2, extra: Dictionary) -> void:
	var e := {"type": type, "pos": p, "t": time}
	e.merge(extra)
	_events.append(e)
	if _events.size() > 600:
		_events = _events.slice(_events.size() - 300)

## Per step: the buildings that push movers, and one spatial hash per team of the living MOVERS
## (not buildings). Separation and _crowd only ever look at same-team movers, so they read one grid.
func _build_grid() -> void:
	_blocks.clear()
	_emov = [{}, {}]
	_ebld = [[], []]
	var g0 := {}
	var g1 := {}
	for u: Unit in units:
		if u.alive():
			_index_enemy(u)
		if u.is_building():
			if u.kind != "cocoon":
				_blocks.append(u)   # the old push loop did not skip dead buildings either
			continue
		if not u.alive():
			continue
		var g: Dictionary = g0 if u.team == 0 else g1
		var k := Vector2i(int(u.pos.x / GRID), int(u.pos.y / GRID))
		var cell: Variant = g.get(k)
		if cell == null:
			g[k] = [u]
		else:
			(cell as Array).append(u)
	_mgrid = [g0, g1]

## Movers of both teams in the 3x3 cells round p (debug / tools; the step reads _mgrid directly).
func _near(p: Vector2) -> Array:
	var out: Array = []
	var cx := int(p.x / GRID)
	var cy := int(p.y / GRID)
	for g: Dictionary in _mgrid:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var a: Variant = g.get(Vector2i(cx + dx, cy + dy))
				if a != null:
					out.append_array(a)
	return out
