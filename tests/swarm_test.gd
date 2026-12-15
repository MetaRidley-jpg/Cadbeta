extends Node
## BROODRUSH tests: the SwarmSim rules, the SwarmBot plans (rush / trickle / stream / greedy /
## idle), the balance windows and a perf check. Headless, deterministic, ~20 s.
## Run: godot --headless --path . res://tests/swarm_test.tscn --quit-after 100000 -- --fresh

const RUSH_SEEDS := [1, 2, 3, 4, 5, 6]
const RUSH_WIN := Vector2(100.0, 180.0)     # the rush clear window (s): 1:40 .. 3:00
const FIRST_HATCH := Vector2(55.0, 70.0)    # first skitters out
const IDLE_LOSS := Vector2(240.0, 330.0)    # the outpost push kills an idle hive
const PERF_UNITS := 350
const PERF_STEPS := 300
const PERF_FAIL_MS := 25.0                  # hard fail (a regression); the 2 ms goal is reported

var passed := 0
var failed := 0

func check(c: bool, msg: String) -> void:
	if c:
		passed += 1
		print("  ok   ", msg)
	else:
		failed += 1
		print("  FAIL ", msg)
		printerr("FAIL: ", msg)

func _ready() -> void:
	Game.autosave_enabled = false
	Challenges.enabled = false
	Game.set_process(false)
	var t0 := Time.get_ticks_msec()
	print("SWARM TESTS")
	_t_start()
	_t_eggs()
	_t_morph_drone()
	_t_need_pit()
	_t_pit()
	_t_food()
	_t_mining()
	_t_select()
	_t_orders()
	_t_rally()
	_t_workers_fight()
	_t_turret()
	_t_push_clock()
	_t_determinism()
	_t_rush()
	_t_pack_matters()
	_t_trickle()
	_t_stream()
	_t_greedy()
	_t_idle()
	_t_perf()
	print("SWARM TESTS took %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

# ---------------------------------------------------------------- helpers
func steps(sim: SwarmSim, seconds: float) -> void:
	var n := int(ceil(seconds / SwarmSim.TICK))
	for i in n:
		sim.step()

## Play a bot game to the end (or max_t). Returns {state, t, kills, lost, hatch1, waves, big_hatch, ms}.
func play(seed_value: int, plan: String, max_t := 420.0, pack := -1) -> Dictionary:
	var sim := SwarmSim.new(seed_value)
	var bot := SwarmBot.new(sim, plan)
	if pack > 0:
		bot.pack = pack
	var big := 0                            # most skitter eggs hatching in one step
	var t0 := Time.get_ticks_usec()
	var n := 0
	while sim.state == "play" and sim.time < max_t:
		bot.tick()
		sim.step()
		n += 1
		var hatches := 0
		for e: Dictionary in sim.take_events():
			if e["type"] == "hatch" and e["kind"] == "skitter":
				hatches += 1
		big = maxi(big, hatches)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / maxf(1.0, float(n))
	return {"state": sim.state, "t": sim.time, "kills": sim.kills, "lost": sim.lost, "hatch1": bot.first_hatch,
		"waves": bot.waves, "big_hatch": big, "ms": ms, "core": sim.core.hp, "hatched": sim.hatched}

func fmt(r: Dictionary) -> String:
	return "%s at %d:%02d (%.1f s), hatch1 %.1f, waves %d, kills %d, lost %d, core %d, big hatch %d eggs" % [
		r["state"], int(r["t"]) / 60, int(r["t"]) % 60, r["t"], r["hatch1"], r["waves"], r["kills"], r["lost"], r["core"], r["big_hatch"]]

# ---------------------------------------------------------------- rules
func _t_start() -> void:
	var sim := SwarmSim.new(1)
	check(sim.count("drone") == 4, "start: 4 drones")
	check(sim.eggs == 1, "start: 1 egg")
	check(is_equal_approx(sim.bio, 50.0), "start: bio 50")
	check(is_equal_approx(sim.food_cap(), 10.0), "start: food cap 10")
	check(is_equal_approx(sim.food_used(), 4.0), "start: food used 4 (the drones)")
	check(sim.state == "play" and sim.hive.alive() and sim.core.alive(), "start: play, hive + core alive")
	check(sim.pit_state() == "none", "start: no pit")
	sim.step()
	check(sim.count("worker", 1) == 3, "start: the outpost has 3 workers after the first step")

func _t_eggs() -> void:
	var sim := SwarmSim.new(1)
	steps(sim, SwarmSim.EGG_TIME + 0.1)
	check(sim.eggs == 2, "eggs: +1 after EGG_TIME (%d)" % sim.eggs)
	steps(sim, SwarmSim.EGG_TIME * (SwarmSim.EGG_MAX + 2))
	check(sim.eggs == SwarmSim.EGG_MAX, "eggs: grow to EGG_MAX %d and stop (%d)" % [SwarmSim.EGG_MAX, sim.eggs])

func _t_morph_drone() -> void:
	var sim := SwarmSim.new(1)
	check(sim.morph_block("drone") == "", "morph: a drone can morph at start")
	check(sim.morph("drone"), "morph: drone ok")
	check(is_equal_approx(sim.bio, 0.0) and sim.eggs == 0, "morph: costs 50 bio + an egg")
	check(sim.count("cocoon") == 1, "morph: a cocoon is there")
	check(is_equal_approx(sim.food_used(), 5.0), "morph: the cocoon holds its food")
	check(sim.morph_block("drone") == "NO EGG", "morph: no egg -> NO EGG")
	check(not sim.morph("drone"), "morph: refused when blocked")
	steps(sim, float(SwarmSim.KINDS["drone"]["time"]) - 0.5)
	check(sim.count("drone") == 4, "morph: not hatched before its time")
	steps(sim, 0.6)
	check(sim.count("drone") == 5 and sim.count("cocoon") == 0, "morph: hatched after its time (8 s)")

func _t_need_pit() -> void:
	var sim := SwarmSim.new(1)
	sim.bio = 500.0
	check(sim.morph_block("skitter") == "NEED PIT", "skitter: NEED PIT before the pit")
	check(not sim.morph("skitter") and is_equal_approx(sim.bio, 500.0), "skitter: refused, no bio spent")

func _t_pit() -> void:
	var sim := SwarmSim.new(1)
	check(sim.pit_block() == "NEED BIO", "pit: NEED BIO at 50")
	sim.bio = 200.0
	check(sim.build_pit(), "pit: build ok")
	sim.step()                              # the used drone is culled in the step
	check(sim.count("drone") == 3, "pit: consumes a drone")
	check(is_equal_approx(sim.bio, 50.0), "pit: costs 150")
	check(sim.pit_state() == "building", "pit: building")
	check(sim.pit_block() == "HAVE PIT", "pit: a second pit is blocked")
	sim.bio = 500.0
	check(sim.morph_block("skitter") == "NEED PIT", "pit: skitters wait for the pit to finish")
	var hp0 := sim.pit().hp
	steps(sim, SwarmSim.PIT_TIME + 0.2)
	check(sim.pit_state() == "done", "pit: done after PIT_TIME")
	check(sim.pit().hp > hp0, "pit: hp grows while it builds")
	check(sim.morph_block("skitter") == "", "pit: skitters unlocked")
	check(sim.morph("skitter"), "pit: skitter morph ok")
	steps(sim, float(SwarmSim.KINDS["skitter"]["time"]) + 0.1)
	check(sim.count("skitter") == 2 and sim.hatched == 2, "pit: one egg = 2 skitters")

func _t_food() -> void:
	var sim := SwarmSim.new(1)
	sim.bio = 5000.0
	sim.build_pit()
	steps(sim, SwarmSim.PIT_TIME + 0.2)
	var made := 0
	for i in 20:
		sim.eggs = 1
		if not sim.morph("skitter"):
			break
		made += 1
	# 3 drones (3 food) + 7 eggs x 2 x 0.5 = 10
	check(made == 7, "food: 7 skitter eggs fill the cap of 10 (%d)" % made)
	sim.eggs = 1
	check(sim.morph_block("skitter") == "NEED NEST", "food: NEED NEST at the cap")
	check(sim.morph("nest"), "food: a nest needs no food")
	steps(sim, float(SwarmSim.KINDS["nest"]["time"]) + 0.1)
	check(is_equal_approx(sim.food_cap(), 18.0), "food: a nest lifts the cap to 18")
	sim.eggs = 1
	check(sim.morph_block("skitter") == "", "food: skitters again after the nest")

func _t_mining() -> void:
	var sim := SwarmSim.new(1)
	steps(sim, 5.0)                         # walk to the patches
	var b0 := sim.bio
	steps(sim, 60.0)
	var rate := (sim.bio - b0) / 60.0
	print("  .... 4 drones mine %.2f bio/s" % rate)
	check(rate > 3.0 and rate < 9.0, "mining: 4 drones give a sane rate 3..9 bio/s (%.2f)" % rate)
	check(is_equal_approx(sim.bio_mined, sim.bio - 50.0), "mining: bio_mined counts deposits")

func _t_select() -> void:
	var sim := SwarmSim.new(1)
	var d: SwarmSim.Unit = null
	for u: SwarmSim.Unit in sim.units:
		if u.kind == "drone":
			d = u
			break
	var sk := sim.spawn("skitter", 0, d.pos + Vector2(3, 0))
	var box := Rect2(d.pos - Vector2(10, 10), Vector2(20, 20))
	var sel := sim.select_rect(box)
	check(sel.has(sk.id) and not sel.has(d.id), "select: a box prefers the army over drones")
	var sel_all := sim.select_rect(box, false)
	check(sel_all.has(sk.id) and sel_all.has(d.id), "select: army_first false takes both")
	sk.hp = 0.0
	sim.step()
	var sel_dr := sim.select_rect(box)
	check(sel_dr.has(d.id), "select: with no army in the box, drones count")
	var sel_hive := sim.select_rect(Rect2(SwarmSim.HIVE_POS - Vector2(3, 3), Vector2(6, 6)))
	check(not sel_hive.has(sim.hive.id), "select: buildings are never selected")
	check(sim.army_ids().is_empty(), "select: army_ids empty after the skitter died")

func _t_orders() -> void:
	var sim := SwarmSim.new(1)
	var sk := sim.spawn("skitter", 0, Vector2(150, 60))
	var goal := Vector2(190, 60)
	sim.order([sk.id], goal, false)
	check(sk.order == "move" and sk.goal == goal, "order: move sets order + goal")
	steps(sim, 2.0)
	check(sk.pos.distance_to(goal) < 6.0 and sk.order == "idle", "order: the unit arrives and idles (%.1f px)" % sk.pos.distance_to(goal))
	sim.order([sk.id], Vector2(-50, 999), true)
	check(sk.order == "amove" and sk.goal.x >= 0.0 and sk.goal.y <= SwarmSim.H, "order: attack-move, goal clamped into the world")
	var en := sim.spawn("guard", 1, Vector2(200, 60))
	en.order = "idle"
	sim.order_target([sk.id], en)
	check(sk.order == "attack" and sk.target == en, "order_target: attack that unit")
	sim.order([en.id], Vector2(10, 10), false)
	check(en.order == "idle" and en.goal != Vector2(10, 10), "order: enemy ids are ignored")
	# drones: harvest order back to work
	var dr: SwarmSim.Unit = null
	for u: SwarmSim.Unit in sim.units:
		if u.kind == "drone":
			dr = u
			break
	sim.order([dr.id], Vector2(120, 200), false)
	check(dr.order == "move", "order: a drone can be moved")
	sim.order_target([dr.id], sim.hive)
	check(dr.order == "harvest", "order_target: a drone on own stuff goes back to work")
	sim.order([dr.id], Vector2(120, 200), false)
	steps(sim, 4.0)
	sim.order_harvest([])
	check(dr.order == "harvest", "order_harvest([]): idle drones back to work")
	check(sim.unit_by_id(sim.hive.id) == sim.hive and sim.unit_by_id(999999) == null, "unit_by_id finds + misses")
	var ev := sim.take_events()
	check(not ev.is_empty() and sim.take_events().is_empty(), "take_events returns and empties")

func _t_rally() -> void:
	var sim := SwarmSim.new(1)
	sim.set_rally(Vector2(999, -5), true)
	check(sim.rally.x <= SwarmSim.W - 4.0 and sim.rally.y >= 4.0 and sim.rally_attack, "rally: clamped, attack on")
	sim.set_rally(Vector2(160, 150), true)
	sim.bio = 1000.0
	sim.build_pit()
	steps(sim, SwarmSim.PIT_TIME + 0.2)
	sim.morph("skitter")
	steps(sim, float(SwarmSim.KINDS["skitter"]["time"]) + 0.2)
	var ids := sim.army_ids()
	var ok_r := ids.size() == 2
	for id in ids:
		var u := sim.unit_by_id(id)
		ok_r = ok_r and u.goal == sim.rally and u.order == "amove"
	check(ok_r, "rally: new skitters attack-move to the rally")
	steps(sim, 6.0)
	var near := 0
	for id in ids:
		if sim.unit_by_id(id).pos.distance_to(sim.rally) < 12.0:
			near += 1
	check(near == 2, "rally: they get there")

func _t_workers_fight() -> void:
	var sim := SwarmSim.new(1)
	steps(sim, 30.0)                        # 5 workers out, mining
	var ids: Array = []
	for i in 3:
		ids.append(sim.spawn("skitter", 0, SwarmSim.CORE_POS + Vector2(-40, -4 + i * 4)).id)
	sim.order(ids, SwarmSim.CORE_POS, true)
	steps(sim, 1.0)
	var fighting := 0
	for u: SwarmSim.Unit in sim.units:
		if u.kind == "worker" and u.order == "attack":
			fighting += 1
	check(fighting >= 4, "workers: pulled to fight biters at the core (%d)" % fighting)
	steps(sim, 12.0)
	check(sim.army_ids().is_empty(), "workers: 3 skitters die to the worker pull")
	check(sim.core.hp > sim.core.max_hp * 0.95, "workers: the core barely got bitten (%d)" % sim.core.hp)
	steps(sim, 4.0)
	var back := 0
	for u: SwarmSim.Unit in sim.units:
		if u.kind == "worker" and u.order == "harvest":
			back += 1
	check(back == sim.count("worker", 1), "workers: back to mining when the threat is gone")

func _t_turret() -> void:
	var sim := SwarmSim.new(1)
	var tu := sim.spawn("turret", 1, Vector2(220, 200))
	var sk := sim.spawn("skitter", 0, Vector2(185, 200))
	steps(sim, 6.0)
	check(not sk.alive(), "turret: kills a lone skitter")
	check(tu.alive() and tu.hp > tu.max_hp * 0.85, "turret: survives it (%d hp)" % tu.hp)

func _t_push_clock() -> void:
	var sim := SwarmSim.new(1)
	steps(sim, SwarmSim.AI_PUSH_AT - 1.0)
	var holding := 0
	for u: SwarmSim.Unit in sim.units:
		if u.kind == "guard" and u.order == "guard":
			holding += 1
	check(holding >= 6, "outpost: guards hold the base before the push (%d)" % holding)
	check(sim.count("turret", 1) == 3, "outpost: 3 turrets by the push")
	steps(sim, 1.5)
	var marching := 0
	for u: SwarmSim.Unit in sim.units:
		if u.kind == "guard" and u.order == "amove" and u.goal == sim.hive.pos:
			marching += 1
	check(marching == sim.count("guard", 1), "outpost: at AI_PUSH_AT every guard marches on the hive")

# ---------------------------------------------------------------- bot + balance
func _t_determinism() -> void:
	var r1 := play(3, "rush")
	var r2 := play(3, "rush")
	check(r1["t"] == r2["t"] and r1["kills"] == r2["kills"] and r1["lost"] == r2["lost"],
		"determinism: same seed + same bot = same game (%.2f / %.2f s)" % [r1["t"], r2["t"]])

func _t_rush() -> void:
	var ts: Array = []
	var ms := 0.0
	for sd in RUSH_SEEDS:
		var r := play(sd, "rush", 300.0)
		print("  .... rush seed %d: %s" % [sd, fmt(r)])
		ts.append(r["t"])
		ms += r["ms"]
		check(r["state"] == "win", "rush seed %d wins" % sd)
		check(r["t"] >= RUSH_WIN.x and r["t"] <= RUSH_WIN.y, "rush seed %d clears inside %d..%d s (%.1f)" % [sd, RUSH_WIN.x, RUSH_WIN.y, r["t"]])
		check(r["hatch1"] >= FIRST_HATCH.x and r["hatch1"] <= FIRST_HATCH.y, "rush seed %d: first skitters out at %.1f s" % [sd, r["hatch1"]])
		check(r["big_hatch"] >= 3, "rush seed %d: a big hatch (%d eggs at once)" % [sd, r["big_hatch"]])
	print("  .... rush clear times %s, %.3f ms / step in a real game" % [str(ts), ms / RUSH_SEEDS.size()])

func _t_pack_matters() -> void:
	var small := play(1, "rush", 300.0, 8)
	var big := play(1, "rush", 300.0, 12)
	print("  .... pack 8: %s" % fmt(small))
	check(small["waves"] > big["waves"] and small["t"] > big["t"] and small["lost"] > big["lost"],
		"pack: a pack of 8 needs more waves, more time and more dead than a pack of 12")

func _t_trickle() -> void:
	for sd in [1, 2]:
		var r := play(sd, "trickle")
		print("  .... trickle seed %d: %s" % [sd, fmt(r)])
		check(r["state"] != "win", "trickle seed %d: 2 at a time never kills the core" % sd)
		check(r["lost"] >= 20 and r["lost"] > r["kills"] * 2, "trickle seed %d: it bleeds skitters (lost %d, kills %d)" % [sd, r["lost"], r["kills"]])
		check(r["core"] >= 800.0, "trickle seed %d: the core stays healthy (%d)" % [sd, r["core"]])

func _t_stream() -> void:
	var r := play(1, "stream")
	print("  .... stream (no pack, rally on the core): %s" % fmt(r))
	check(r["state"] != "win", "stream: the first hatch run in alone fails")

func _t_greedy() -> void:
	var rush_t := play(1, "rush")["t"] as float
	for sd in [1, 2]:
		var r := play(sd, "greedy")
		print("  .... greedy seed %d: %s" % [sd, fmt(r)])
		check(r["state"] == "win", "greedy seed %d: one big late flood wins" % sd)
		check(r["t"] > rush_t + 60.0 and r["t"] < SwarmSim.AI_PUSH_AT, "greedy seed %d: later than the rush, before the push (%.1f s)" % [sd, r["t"]])

func _t_idle() -> void:
	var r := play(1, "idle")
	print("  .... idle: %s" % fmt(r))
	check(r["state"] == "lose", "idle: the outpost push kills the hive")
	check(r["t"] >= IDLE_LOSS.x and r["t"] <= IDLE_LOSS.y, "idle: dead at %d:%02d (window %d..%d s)" % [int(r["t"]) / 60, int(r["t"]) % 60, IDLE_LOSS.x, IDLE_LOSS.y])

func _t_perf() -> void:
	var sim := SwarmSim.new(3)
	for i in PERF_UNITS:
		var u := sim.spawn("skitter", 0, Vector2(80 + (i % 25) * 6, 30 + int(i / 25) * 12))
		u.order = "amove"
		u.goal = sim.core.pos
	for k in 20:
		var g := sim.spawn("guard", 1, sim.core.pos + Vector2(-30, -40 + k * 4))
		g.order = "guard"
	sim.core.hp = 1e9                       # the worst case: the whole swarm piles on a core that never dies
	sim.core.max_hp = 1e9
	var t0 := Time.get_ticks_usec()
	for i in PERF_STEPS:
		sim.step()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / PERF_STEPS
	print("  .... PERF %d skitters + 20 guards, %d steps: %.3f ms / step (goal 2 ms)" % [PERF_UNITS, PERF_STEPS, ms])
	check(ms < PERF_FAIL_MS, "perf: %.2f ms / step under the %.0f ms regression limit" % [ms, PERF_FAIL_MS])
	check(sim.state == "play" and sim.units.size() > PERF_UNITS, "perf: the stress game still runs")
