class_name SwarmBot
extends RefCounted
## BROODRUSH bot: plays team 0 through the PUBLIC order API only (morph, build_pit, order,
## set_rally, order_harvest ...), like a player at the screen. Call tick() once per sim step,
## BEFORE sim.step(). It thinks at THINK_HZ (a human-ish rate), not every step.
##
## Plans:
##   rush    : 1 extra drone -> pit at 150 bio -> every egg to skitters, a nest when food blocks.
##             Hold the pack at the STAGE point until PACK skitters, then GO: attack-move the core,
##             rally = attack-move to the core (the stream). A wiped wave regroups and goes again.
##   greedy  : drones to GREEDY_DRONES (nests for food) -> late pit -> mass to GREEDY_PACK -> GO.
##   trickle : a sloppy rush: one egg of skitters at a time, the rally is the core, so each pair
##             runs in alone (2 at a time). It must LOSE units and not kill the core.
##   stream  : full rush production, but no pack: the rally is the core from the first hatch.
##   idle    : does nothing (loss tests: the outpost push must kill the hive).

const THINK_HZ := 10.0
const STAGE := Vector2(196, 117)        # out of guard + turret reach; the pack waits here
const RUSH_DRONES := 5                  # drones before the pit (the pit eats one)
const PACK := 12                        # skitters at the stage before the first GO
const REGROUP := 6                      # a later wave goes again at this many
const GREEDY_DRONES := 10
const GREEDY_PACK := 30
const DEFEND_R := 90.0                  # outpost units this close to the hive: the army comes home

var sim: SwarmSim
var plan := "rush"
# knobs (start from the consts; a test may change them after new())
var pack := PACK
var drones_before_pit := RUSH_DRONES
var stage := STAGE
var rng := RandomNumberGenerator.new()  # human slop: seeded from the sim seed, so still deterministic
var phase := "eco"                      # eco | gather | go | defend (look only: tests + view)
var waves := 0                          # times the bot said GO
var go_time := -1.0                     # sim time of the first GO
var first_hatch := -1.0                 # sim time of the first skitter hatch
var _acc := 0.0

func _init(s: SwarmSim, plan_name := "rush") -> void:
	sim = s
	plan = plan_name
	rng.seed = s.rng.seed + 7919
	if plan == "greedy":
		pack = GREEDY_PACK
		drones_before_pit = GREEDY_DRONES
	pack += rng.randi_range(-1, 1)      # a human never counts exactly
	stage += Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-30.0, 30.0))
	_acc = rng.randf_range(0.0, 1.0 / THINK_HZ)

func tick() -> void:
	if sim == null or sim.state != "play" or plan == "idle":
		return
	if first_hatch < 0.0 and sim.hatched > 0:
		first_hatch = sim.time
	_acc += SwarmSim.TICK
	if _acc < 1.0 / THINK_HZ:
		return
	_acc -= 1.0 / THINK_HZ
	_economy()
	_army()

# ---------------------------------------------------------------- economy
func _economy() -> void:
	var drones := sim.count("drone") + _cocoons("drone")
	var pit_s := sim.pit_state()
	if pit_s == "none":
		if drones < drones_before_pit:
			if not _morph_or_nest("drone"):
				return
			return
		if sim.pit_block() == "":
			sim.build_pit()
		return
	# pit building or done: every egg to skitters; a nest when food blocks
	if pit_s == "done":
		if plan == "trickle" and _cocoons("skitter") > 0:
			sim.order_harvest([])
			return                      # sloppy: one pair at a time, each runs in alone
		while sim.eggs > 0:
			if not _morph_or_nest("skitter"):
				break
	sim.order_harvest([])               # idle drones back to work

## Morph `kind`; on NEED NEST start a nest instead (one at a time). True if an egg was used.
func _morph_or_nest(kind: String) -> bool:
	var why := sim.morph_block(kind)
	if why == "":
		return sim.morph(kind)
	if why == "NEED NEST" and _cocoons("nest") == 0 and sim.morph_block("nest") == "":
		return sim.morph("nest")
	return false

func _cocoons(kind: String) -> int:
	var n := 0
	for u: SwarmSim.Unit in sim.units:
		if u.team == 0 and u.kind == "cocoon" and u.into == kind:
			n += 1
	return n

# ---------------------------------------------------------------- army
func _army() -> void:
	var ids := sim.army_ids()
	# defend: outpost units near the hive pull the whole army home
	if _threat_at_hive():
		if phase != "defend":
			phase = "defend"
			sim.order(ids, SwarmSim.HIVE_POS, true)
			sim.set_rally(SwarmSim.HIVE_POS, true)
		else:
			_resend_idle(ids, SwarmSim.HIVE_POS)
		return
	if plan == "trickle" or plan == "stream":
		if phase != "go" and sim.pit_state() == "done":
			phase = "go"
			waves += 1
			go_time = sim.time
			sim.set_rally(sim.core.pos, true)
		if phase == "go":
			_resend_idle(ids, sim.core.pos)
		return
	match phase:
		"eco", "defend":
			phase = "gather"
			sim.set_rally(stage, true)
			sim.order(ids, stage, true)
		"gather":
			_resend_idle(ids, stage, 30.0)
			var at_stage := 0
			for id in ids:
				var u := sim.unit_by_id(id)
				if u != null and u.pos.distance_to(stage) < 40.0:
					at_stage += 1
			var need := pack if waves == 0 else mini(pack, REGROUP)
			if at_stage >= need:
				phase = "go"
				waves += 1
				if go_time < 0.0:
					go_time = sim.time
				sim.order(ids, sim.core.pos, true)
				sim.set_rally(sim.core.pos, true)
		"go":
			_resend_idle(ids, sim.core.pos)
			_focus_turret(ids)
			# a wiped wave (nothing near the core, few left) regroups at the stage
			var front := 0
			for id in ids:
				var u2 := sim.unit_by_id(id)
				if u2 != null and u2.pos.distance_to(sim.core.pos) < 140.0:
					front += 1
			if front == 0 and ids.size() < REGROUP:
				phase = "gather"
				sim.set_rally(stage, true)
				sim.order(ids, stage, true)

## Skitters standing idle (arrived, target died) attack-move to p again. A unit already
## within `near` of p is left alone (a pack at the stage stays put).
func _resend_idle(ids: Array, p: Vector2, near := 0.0) -> void:
	var lazy: Array = []
	for id in ids:
		var u := sim.unit_by_id(id)
		if u != null and u.order == "idle" and u.pos.distance_to(p) > near:
			lazy.append(id)
	if not lazy.is_empty():
		sim.order(lazy, p, true)

## Micro: once the guards and workers near the core are dead, bite the turret before the core
## (biters on attack-move chew whatever building is nearest, which lets a turret eat them).
func _focus_turret(ids: Array) -> void:
	var turret: SwarmSim.Unit = null
	var td := 90.0
	for u: SwarmSim.Unit in sim.units:
		if u.team != 1:
			continue
		if not u.is_building() and u.pos.distance_to(sim.core.pos) < 70.0:
			return                      # defenders first: auto-targeting already does that
		if u.kind == "turret" and u.pos.distance_to(sim.core.pos) < td:
			td = u.pos.distance_to(sim.core.pos)
			turret = u
	if turret == null:
		return
	var go: Array = []
	for id in ids:
		var s := sim.unit_by_id(id)
		if s != null and s.target != turret and s.pos.distance_to(turret.pos) < 90.0:
			go.append(id)
	if not go.is_empty():
		sim.order_target(go, turret)

func _threat_at_hive() -> bool:
	for u: SwarmSim.Unit in sim.units:
		if u.team == 1 and not u.is_building() and u.pos.distance_to(SwarmSim.HIVE_POS) < DEFEND_R:
			return true
	return false
