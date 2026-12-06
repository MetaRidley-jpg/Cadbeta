extends Node
## Dogfight tests: flight model, weapons, hazards, and full autopilot matches.
## Run: godot --headless --path . --quit-after 400000 res://tests/dogfight_test.tscn -- --fresh

var fails := 0
var passes := 0

func check(c: bool, msg: String) -> void:
	if c:
		passes += 1
	else:
		fails += 1
		printerr("FAIL: ", msg)

func _ready() -> void:
	Game.autosave_enabled = false
	Challenges.enabled = false   # no auto-breaks while tests drive the game
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var df = main.get_node("%DogfightPage")
	df.set_process(false)

	# ---------------- flight model
	var p := DfPlane.new()
	p.setup("player", Vector3(0, 100, 0), 0.0)
	for k in 60:
		p.step(1.0 / 30.0)
	check(p.position.z < -50.0 and absf(p.position.x) < 1.0, "flies forward along -Z")
	p.drift = true
	p.turn = 1.0
	for k in 60:
		p.step(1.0 / 30.0)
	var slip := p.vel.normalized().angle_to(p.forward())
	check(p.speed < 110.0 * DfPlane.SPEED_K, "drift slows the jet below cruise (%.1f)" % p.speed)
	p.drift_time = 0.0      # no drift boost here: this checks the plain boost
	p.drift = false
	p.turn = 0.0
	p.boost = 50.0
	p.boost_in = true
	for k in 30:
		p.step(1.0 / 30.0)
	check(p.speed > 90.0 and p.boost < 50.0, "boost speeds up and drains the meter")
	print("drift slip angle seen: %.1f deg" % rad_to_deg(slip))

	# ---------------- sound effects load (placeholders from tools/make_sfx.py)
	var missing: Array = []
	for nm in ["gun", "enemy_gun", "laser_charge", "laser_fire", "explosion", "explosion_big", "boost_loop", "drift_boost", "roll", "dodge", "hoop", "hit", "bomb_drop", "warning", "card", "chips", "win", "lose", "tap", "buy", "crunch"]:
		if Sfx._stream(nm) == null:
			missing.append(nm)
	check(missing.is_empty(), "every sound effect loads (missing: %s)" % ", ".join(missing))
	check(ResourceLoader.exists(DfRender.BLAST_PATH), "explosion sheet exists")

	# ---------------- sky koi (slice 14): scenery above the clouds
	var kk := DfKoi.new()
	kk.build(5)
	var low := 9999.0
	for f in kk.fish:
		for kp in kk.spine(f, 10.0):
			low = minf(low, kp.y)
	check(kk.fish.size() == 6 and low > 335.0, "6 koi, all above the clouds (lowest %.0f m, clouds top out at 330)" % low)
	var sp0: PackedVector3Array = kk.spine(kk.fish[0], 0.0)
	var sp1: PackedVector3Array = kk.spine(kk.fish[0], 1.0)
	check(sp0[0].distance_to(sp1[0]) > 2.0 and sp0[0].distance_to(sp0[DfKoi.SEGS - 1]) > float(kk.fish[0].length) * 0.6, "koi swim (head moves) and are giant (body %.0f m)" % sp0[0].distance_to(sp0[DfKoi.SEGS - 1]))
	kk.step(1.0, "morning", [])   # calm: they keep swimming
	var kf0: Dictionary = kk.fish[0]
	var head0: Vector3 = kk.spine(kf0, 0.0)[0]
	kk.step(0.1, "morning", [{"pos": head0 + Vector3(80, -20, 0), "power": 2.6}])
	check(float(kf0.scare) > 0.5 and kf0.push_v.x < -50.0, "a laser blast next to a koi spooks it and pushes it away (scare %.2f)" % kf0.scare)
	var a0: float = kf0.ang
	kk.step(0.5, "morning", [])
	check(absf(float(kf0.ang) - a0) > float(kf0.speed) * 0.5 * 2.0, "a spooked koi swims much faster (%.3f rad in 0.5 s)" % absf(float(kf0.ang) - a0))
	for k in 40:
		kk.step(0.5, "storm", [])
	check(float(kk.fish[1].lift) > 150.0, "in the storm the koi climb away (lift %.0f m)" % kk.fish[1].lift)
	check(DfKoi.alpha_at(kf0, 3, 0.0) > 0.45 and DfKoi.alpha_at(kf0, 3, 0.0) < 0.9, "koi are semi-translucent")
	var cset := {}
	for i in DfKoi.SEGS:
		cset[DfKoi.color(kf0, i, 0.0).to_html()] = true
	check(cset.size() >= 2, "koi are multicolored (%d colors on one fish)" % cset.size())

	# ---------------- 360 flight (slice 13)
	var lp := DfPlane.new()
	lp.setup("player", Vector3(0, 300, 0), 0.0)
	lp.free = true
	lp.speed = 125.0
	var lf0 := lp.forward()
	var min_up := 1.0
	var max_fy := 0.0
	lp.pitch_in = 1.0
	var steps := int(TAU / DfPlane.FREE_PITCH_RATE * 30.0)
	for k in steps:
		lp.step(1.0 / 30.0)
		min_up = minf(min_up, lp.up().y)
		max_fy = maxf(max_fy, lp.forward().y)
	check(max_fy > 0.99 and min_up < -0.99, "full pull: straight up, then inverted (nose y %.2f, canopy y %.2f)" % [max_fy, min_up])
	check(lp.forward().dot(lf0) > 0.97 and lp.up().y > 0.97, "a full loop ends where it started (dot %.2f)" % lp.forward().dot(lf0))
	# half loop, let go: ASSIST rolls you upright (Immelmann)
	lp.basis = Basis.IDENTITY
	lp.pitch_in = 1.0
	for k in int(PI / DfPlane.FREE_PITCH_RATE * 30.0):
		lp.step(1.0 / 30.0)
	check(lp.up().y < -0.9, "top of the half loop: inverted (%.2f)" % lp.up().y)
	lp.pitch_in = 0.0
	for k in 75:
		lp.step(1.0 / 30.0)
	check(lp.up().y > 0.95 and absf(lp.forward().y) < 0.2, "ASSIST: let go inverted -> half roll upright, nose level (%.2f)" % lp.up().y)
	# ASSIST off: stays inverted
	lp.basis = Basis(Vector3(0, 0, -1), PI)
	lp.assist = false
	for k in 60:
		lp.step(1.0 / 30.0)
	check(lp.up().y < -0.95, "ASSIST off: inverted flight holds (%.2f)" % lp.up().y)
	# steering works upside down (the stick is in the jet's frame)
	var st := lp.steer_to(lp.position + Vector3(0, 100, -300))
	check(st.y < -0.3, "inverted: a target above you needs a push, not a pull (%.2f)" % st.y)
	lp.assist = true
	# barrel roll: one full turn, a sideways kick, then back to the same attitude
	lp.basis = Basis.IDENTITY
	lp.vel = lp.forward() * 125.0
	lp.roll_in = 1
	lp.step(1.0 / 30.0)
	check(lp.rolling() and lp.vel.x > 30.0, "barrel roll starts with a sideways kick (vx %.0f)" % lp.vel.x)
	var min_up_r := 1.0
	for k in 20:
		lp.step(1.0 / 30.0)
		min_up_r = minf(min_up_r, lp.up().y)
	check(not lp.rolling() and min_up_r < -0.9 and lp.up().y > 0.97, "the roll turns all the way over and ends level (%.2f)" % lp.up().y)
	lp.roll_in = 1
	lp.step(1.0 / 30.0)
	check(not lp.rolling(), "roll has a cooldown")
	# old code that writes yaw / pitch still works
	lp.yaw = 1.0
	lp.pitch = 0.3
	check(absf(lp.yaw - 1.0) < 0.001 and absf(lp.pitch - 0.3) < 0.001 and absf(lp.up().dot(lp.forward().cross(Vector3.UP).normalized())) < 0.001, "yaw/pitch setters give a level jet")

	# ---------------- T's jet: 3 boost stages (boost 1, boost 2, top speed)
	var q := DfPlane.new()
	q.setup("player", Vector3(0, 100, 0), 0.0)
	q.boost = 100.0
	q.boost_in = true
	var seen := {}
	var speeds := {}
	for k in 120:
		q.step(1.0 / 30.0)
		q.boost = 100.0
		seen[q.boost_stage()] = true
		speeds[q.boost_stage()] = q.speed
	check(seen.has(1) and seen.has(2) and seen.has(3), "holding BOOST walks through stages 1, 2, 3")
	check(speeds[3] > speeds[1] + 30.0, "top speed is faster than boost 1 (%.0f vs %.0f)" % [speeds[3], speeds[1]])
	q.boost_in = false
	q.step(1.0 / 30.0)
	check(q.boost_stage() == 0 and q.boost_time == 0.0, "letting go resets the stage")
	# T: "let speed hold over longer when letting go": hold, then a gentle coast to cruise
	var co := DfPlane.new()
	co.setup("player", Vector3(0, 300, 0), 0.0)
	co.boost = 100.0
	co.boost_in = true
	for k in 150:                      # 5 s: top speed reached
		co.step(1.0 / 30.0)
		co.boost = 100.0
	var co_top := co.speed
	co.boost_in = false
	var co_at := {}
	var co_cruise_t := -1.0
	for k in 300:                      # 10 s after letting go, level flight
		co.step(1.0 / 30.0)
		co.position.y = 300.0
		var co_s := (k + 1) / 30.0
		for mark in [1.0, 2.5]:
			if absf(co_s - mark) < 0.017:
				co_at[mark] = co.speed
		if co_cruise_t < 0.0 and co.speed <= DfPlane.KINDS.player.speed + 1.0:
			co_cruise_t = co_s
	check(co_at[1.0] >= co_top - 3.0, "top speed HOLDS 1 s after letting go (%.0f of %.0f)" % [co_at[1.0], co_top])
	check(co_at[2.5] > 200.0, "it coasts down slowly (%.0f m/s at 2.5 s; old: cruise by 1.9 s)" % co_at[2.5])
	check(co_cruise_t > 4.0 and co_cruise_t < 6.0, "back at cruise in ~5 s (%.1f s)" % co_cruise_t)
	# drift still brakes at once (no coast)
	var cd := DfPlane.new()
	cd.setup("player", Vector3(0, 300, 0), 0.0)
	cd.boost = 100.0
	cd.boost_in = true
	for k in 150:
		cd.step(1.0 / 30.0)
		cd.boost = 100.0
	cd.boost_in = false
	cd.drift = true
	for k in 30:
		cd.step(1.0 / 30.0)
		cd.position.y = 300.0
	check(cd.speed < co_top - 50.0 and not cd.coasting, "drift cancels the hold: it brakes (%.0f m/s after 1 s)" % cd.speed)
	# drift boost: drift long enough, let go -> top speed for a moment + some meter back
	var dq := DfPlane.new()
	dq.setup("player", Vector3(0, 100, 0), 0.0)
	dq.boost = 30.0
	dq.drift = true
	dq.turn = 1.0
	for k in 15:     # 0.5 s: too short
		dq.step(1.0 / 30.0)
	dq.drift = false
	dq.step(1.0 / 30.0)
	check(dq.drift_boost_t == 0.0 and dq.boost == 30.0, "a short drift gives no drift boost")
	dq.drift = true
	for k in 40:     # 1.33 s: tier 1
		dq.step(1.0 / 30.0)
	check(dq.drift_tier() == 1, "1.1 s of drift charges tier 1")
	dq.drift = false
	dq.turn = 0.0
	dq.step(1.0 / 30.0)
	check(dq.drift_boost_t > 0.8 and dq.boost_stage() == 3, "letting go fires a top-speed drift boost")
	check(is_equal_approx(dq.boost, 42.0), "drift boost gives 12 boost back (%.1f)" % dq.boost)
	for k in 10:
		dq.step(1.0 / 30.0)
	check(dq.speed > 230.0, "the jet snaps to top speed (%.0f)" % dq.speed)
	dq.drift = true
	for k in 70:     # 2.33 s: tier 2
		dq.step(1.0 / 30.0)
	check(dq.drift_tier() == 2, "2.2 s of drift charges tier 2")
	dq.drift = false
	dq.step(1.0 / 30.0)
	check(dq.drift_boost_t > 1.3, "tier 2 drift boost lasts longer")
	# visor mask: T's visor pixels are baked with the marker alpha
	var vimg: Image = q.sprites().atlas.get_image()
	var vis := 0
	for y in range(0, vimg.get_height(), 1):
		for x in range(0, vimg.get_width(), 2):
			var a := vimg.get_pixel(x, y).a
			if a > 0.975 and a < 0.99:
				vis += 1
	check(vis > 100, "cyclops visor pixels marked for the red shimmer (%d)" % vis)

	# ---------------- start a real match
	main.start_dogfight(11)
	check(main.in_minigame and df.visible and Game.minigame_active, "dogfight starts in match mode")
	check(main.get_node("%DialogueBox").is_visible_in_tree(), "dialogue slot stays visible")
	var w: DfWorld = df.world
	check(w.ground_y(w.volcano.pos) > 100.0, "volcano cone is tall (%.0f)" % w.ground_y(w.volcano.pos))
	check(w.ground_y(Vector3(0, 0, 1100)) == 0.0, "open ocean is at 0")
	check(w.band_at(w.islands[0].pos) >= 3, "main island center is grass or rock")
	check(w.palms.size() > 60, "islands have palm trees (%d)" % w.palms.size())
	var spr: DfSprites = df.player.sprites()
	check(spr.frames.size() == 32 * 8, "jet baked to 32 headings x 8 heights (%d frames)" % spr.frames.size())
	var f0: Dictionary = spr.frame_for(0.0, deg_to_rad(18.0))
	check((f0.rect as Rect2).size.x >= 18.0, "rear view frame is wide enough (%s)" % str((f0.rect as Rect2).size))
	check(DfRender.spr.has("volcano") and DfRender.spr.has("palm"), "scenery sprites baked")
	df._update_camera(0.0)

	# ---------------- lock-on + big laser
	df.set_process(false)
	var tgt: DfPlane = DfPlane.new()
	tgt.setup("fighter", df.player.position + df.player.forward() * 300.0 + Vector3.UP * 5.0, df.player.yaw)
	df.enemies.append(tgt)
	df.laser_charge = 0.0
	df._laser_step(0.1)
	check(not df.laser_ready() and df.laser_target != null, "laser locks a target ahead but is not charged yet")
	df.laser_charge = 1.0
	df.controls.laser_queued = true
	df._laser_step(0.0)
	check(df.lasers.size() == 1 and df.laser_charge == 0.0, "LASER fires when charged + locked, charge resets")
	var mid: Vector3 = df.laser_point(df.lasers[0], 0.5)
	var straight: Vector3 = (df.player.position + tgt.position) * 0.5
	check(mid.distance_to(straight) > 10.0, "laser path bends (homing curve)")
	for k in 20:
		df._laser_step(1.0 / 30.0)
	check(not tgt.alive, "laser kills the locked jet")
	check(df.laser_point({"end": tgt.position, "curl": 0.3}, 1.0).distance_to(tgt.position) < 0.01, "beam ends on the target")
	df.enemies.erase(tgt)
	for k in 30:
		df._laser_step(1.0 / 30.0)
	check(df.lasers.is_empty(), "beam fades out")
	# ---------------- LOCK-ON SWEEP (T 2026-12-05, docs/lock-on.md): hold = sweep + lock, let go = ONE beam that CHAINS lock to lock
	var lk_saved_e: Array = df.enemies.duplicate()
	var lk_saved_s: Array = df.ships.duplicate()
	df.enemies.clear()
	df.ships.clear()
	var lk_o: Vector3 = df.visor_pos()
	var lk_f: Vector3 = df.player.forward()
	var lk_r: Vector3 = df.player.right()
	check(DfLockOn.reach(lk_o, lk_f, lk_o + lk_f * 150.0 + lk_r * 40.0) >= 0.0, "sweep: a near target 15 deg off the nose locks (near cone 22 deg)")
	check(DfLockOn.reach(lk_o, lk_f, lk_o + lk_f * 600.0 + lk_r * 160.0) < 0.0, "sweep: a far target 15 deg off does not (far cone 11 deg)")
	check(DfLockOn.reach(lk_o, lk_f, lk_o + lk_f * 600.0 + lk_r * 60.0) >= 0.0, "sweep: a far target near the beam line locks")
	check(DfLockOn.reach(lk_o, lk_f, lk_o - lk_f * 200.0) < 0.0 and DfLockOn.reach(lk_o, lk_f, lk_o + lk_f * 1500.0) < 0.0, "sweep: nothing behind you or past the range")
	var lk_ts: Array = []
	for k in 4:
		var lk_e: DfPlane = DfPlane.new()
		lk_e.setup("fighter", df.player.position + lk_f * (380.0 + 40.0 * k) + lk_r * (k - 1.5) * 12.0 + Vector3.UP * 4.0, df.player.yaw)
		lk_e.set_meta2("frozen", true)
		df.enemies.append(lk_e)
		lk_ts.append(lk_e)
	var lk_score0: float = df.score
	df.laser_charge = 1.0
	df.cyan_laser = false
	df.lock_hold = true
	df._laser_step(1.0 / 30.0)
	check(df.lock.on and df.lock.locks.size() == 1, "sweep: the hold starts it; the first lock lands at once (%d)" % df.lock.locks.size())
	for k in 8:
		df._laser_step(1.0 / 30.0)
	check(df.lock.locks.size() == 3, "sweep: one more lock every %.2f s (3 after 0.3 s, got %d)" % [DfLockOn.LOCK_EVERY, df.lock.locks.size()])
	var lk_nums: Array = []
	for l in df.lock.locks:
		lk_nums.append(int(l.n))
	check(lk_nums == [1, 2, 3], "sweep: each lock gets its number in order (%s)" % str(lk_nums))
	check(df.lasers.is_empty() and df.laser_charge == 1.0, "sweep: nothing fires while you hold, the charge waits")
	for k in 6:
		df._laser_step(1.0 / 30.0)
	check(df.lock.locks.size() == 4, "sweep: all 4 in the beam locked (%d)" % df.lock.locks.size())
	df.lock_hold = false
	df._laser_step(1.0 / 30.0)
	check(not df.lock.on and df.laser_charge == 0.0 and df.lasers.size() == 1, "let go: ONE beam goes out (to lock 1), the charge is spent")
	var lk_hop := false
	var lk_beams := 0
	for k in 40:
		df._laser_step(1.0 / 30.0)
		lk_beams = maxi(lk_beams, df.lasers.size())
		for z in df.zaps:
			if str(z.kind) == "redhop":
				lk_hop = true
	check(lk_beams == 1, "chain: never more than one beam (it does not shoot many: %d)" % lk_beams)
	check(lk_hop, "chain: red hops (zap 'redhop') carry it lock to lock")
	var lk_dead := 0
	for e in lk_ts:
		lk_dead += 0 if e.alive else 1
	check(lk_dead == 4, "chain: all 4 locked targets die (%d)" % lk_dead)
	check(df.lock.chain_hits == 4 and df.lock.chain_score == DfLockOn.COMBO_STEP * (1 + 2 + 3 + 4) and df.score - lk_score0 >= df.lock.chain_score, "chain: each hop is worth one step more (%s)" % df.lock.chain_score)
	check(df.lock.locks.is_empty(), "chain: the markers clear as the chain reaches them")
	check(DfLockOn.hop_time(2) < DfLockOn.hop_time(1) and DfLockOn.hop_time(60) == DfLockOn.HOP_MIN, "chain: each hop is quicker than the last, down to %.2f s" % DfLockOn.HOP_MIN)
	check(DfLockOn.chain_time(38) < 1.7 and DfLockOn.chain_time(4) < 0.3, "chain: 38 locks in %.2f s, 4 in %.2f s (T: hops speed up)" % [DfLockOn.chain_time(38), DfLockOn.chain_time(4)])
	# Gamma's marker: 2 wireframe cubes, turning opposite ways
	var lk_c0: Array = DfLockOn.cube_corners(0.0, 1)
	var lk_c1: Array = DfLockOn.cube_corners(0.25, 1)
	var lk_len_ok := true
	for lk_arr in [lk_c0[0], lk_c0[1], lk_c1[0], lk_c1[1]]:
		lk_len_ok = lk_len_ok and lk_arr.size() == 8
		for lk_v in lk_arr:
			lk_len_ok = lk_len_ok and absf(lk_v.length() - sqrt(3.0)) < 0.001
	check(lk_len_ok and DfLockOn.CUBE_EDGES.size() == 24, "cubes: 2 cubes of 8 corners (all at sqrt 3), 12 edges")
	check(lk_c1[0][0].distance_to(lk_c0[0][0]) > 0.1 and lk_c1[0][0].distance_to(lk_c1[1][0]) > 0.1, "cubes: they turn with age, and inner != outer")
	for e in lk_ts:
		df.enemies.erase(e)
	# the hold runs out: every lock clears, nothing fires, the charge stays
	var lk_e2: DfPlane = DfPlane.new()
	lk_e2.setup("fighter", df.player.position + lk_f * 400.0, df.player.yaw)
	lk_e2.set_meta2("frozen", true)
	df.enemies.append(lk_e2)
	for k in 40:
		df._laser_step(1.0 / 30.0)
	df.lasers.clear()
	df.laser_charge = 1.0
	df.lock_hold = true
	for k in 30 * 5 + 3:
		df._laser_step(1.0 / 30.0)
	check(not df.lock.on and df.lock.locks.is_empty() and df.lasers.is_empty() and lk_e2.alive, "a normal hold past %.0f s: the locks clear, nothing fires" % DfLockOn.HOLD_MAX)
	check(df.laser_charge == 1.0 and df.lock.fizzle_t > 0.0, "...the charge stays, the markers fade (FIZZLE)")
	df._laser_step(1.0 / 30.0)
	check(not df.lock.on, "...you must press again (holding on does not restart it)")
	df.lock_hold = false
	df._laser_step(1.0 / 30.0)
	df.lock_hold = true
	df._laser_step(1.0 / 30.0)
	check(df.lock.on and df.lock.locks.size() == 1, "...a new press starts a new sweep")
	df.lock_hold = false
	df._laser_step(1.0 / 30.0)
	for k in 30:
		df._laser_step(1.0 / 30.0)
	check(not lk_e2.alive, "...and letting go fires it")
	df.enemies.erase(lk_e2)
	# CYAN: no cap
	var lk_e3: DfPlane = DfPlane.new()
	lk_e3.setup("fighter", df.player.position + lk_f * 400.0, df.player.yaw)
	lk_e3.set_meta2("frozen", true)
	df.enemies.append(lk_e3)
	df.lasers.clear()
	df.laser_charge = 1.0
	df.cyan_laser = true
	df.lock_hold = true
	for k in 30 * 7:
		df._laser_step(1.0 / 30.0)
	check(df.lock.on and df.lock.cyan and df.lock.locks.size() == 1 and df.lock.left_k() == 1.0, "cyan: still holding after 7 s (no cap)")
	df.lock_hold = false
	for k in 30:
		df._laser_step(1.0 / 30.0)
	check(not lk_e3.alive and not df.cyan_laser, "cyan: let go = it fires, the cyan charge is spent")
	df.enemies.erase(lk_e3)
	# a TAP (no hold) still fires one shot at once
	var lk_e4: DfPlane = DfPlane.new()
	lk_e4.setup("fighter", df.player.position + lk_f * 300.0, df.player.yaw)
	df.enemies.append(lk_e4)
	df.lasers.clear()
	df.laser_charge = 1.0
	df._laser_step(0.0)
	df.controls.laser_queued = true
	df._laser_step(0.0)
	check(df.lasers.size() == 1 and not df.lock.on, "a tap (no hold) fires one shot at once, no sweep")
	df.enemies.erase(lk_e4)
	for k in 40:
		df._laser_step(1.0 / 30.0)
	df.lasers.clear()
	# touch: the LASER button down / up drives the hold
	df.controls.laser_held = true
	df.laser_charge = 1.0
	df._laser_step(1.0 / 30.0)
	check(df.lock.on, "touch: holding the LASER button starts the sweep")
	df.controls.laser_held = false
	df._laser_step(1.0 / 30.0)
	check(not df.lock.on and df.laser_charge == 1.0, "touch: letting go with nothing locked fires nothing, the charge stays")
	df.controls.laser_queued = false
	df.enemies = lk_saved_e
	df.ships = lk_saved_s
	df.lock.reset()
	var ahead: Vector3 = df.render.project(df.player.position + df.player.forward() * 60.0 + Vector3.UP * 3.0)
	check(ahead.z > 0.0 and absf(ahead.x - df.render.anchor.x) < 2.0, "chase cam looks along the jet")
	# 360 renderer: a level jet's frame turn matches the old horizon roll; inverted camera
	var rr = df.render
	rr.set_camera_frame(Vector3(0, 100, 50), Vector3(0, 100, 0), Vector3(0.3, 1, 0).normalized())
	var lvl := Basis.from_euler(Vector3(0, 0.7, 0))
	var vv: Vector3 = (lvl.inverse() * (rr.cam_pos - Vector3(0, 100, 0))).normalized()
	check(absf(wrapf(rr._frame_turn(lvl, vv) - rr._screen_roll, -PI, PI)) < 0.02, "level jet: sprite turn = horizon roll")
	var inv := lvl * Basis(Vector3(0, 0, -1), PI)
	check(absf(absf(wrapf(rr._frame_turn(inv, vv) - rr._frame_turn(lvl, vv), -PI, PI)) - PI) < 0.05, "inverted jet: sprite turned 180 deg")
	rr.set_camera_frame(Vector3(0, 100, 50), Vector3(0, 100, 0), Vector3.DOWN)
	check(rr.cam_up.y < -0.99 and rr.project(Vector3(0, 120, 0)).y > rr.anchor.y, "camera upside down: things above you are low on screen")
	rr.set_camera_frame(Vector3(0, 100, 0), Vector3(0, 300, -0.0001), Vector3(0, 0, -1))
	check(rr.cam_fwd.y > 0.99 and is_finite(rr.cam_right.x), "camera straight up stays valid")
	# ring courses (slice 16n): bigger, moving, in order, 4 variations
	check(w.hoops.is_empty(), "the old static hoops are gone")
	var rc := DfRings.new()
	rc.setup(func(pp: Vector3) -> float: return w.ground_y(pp), 5)
	var ring_kinds := {}
	for rkind in DfRings.KINDS:
		rc.spawn(Vector3(0, 100, 0), Vector3.FORWARD, rkind)
		ring_kinds[rc.kind] = true
		var rp0: Vector3 = rc.rings[1].pos
		rc.tick(1.0, Vector3(0, 100, 0), Vector3.FORWARD)
		check(rc.rings[1].pos.distance_to(rp0) > 3.0, "%s rings move on their path (%.1f m in 1 s)" % [rkind, rc.rings[1].pos.distance_to(rp0)])
		var lowc := INF
		for rr2 in rc.rings:
			lowc = minf(lowc, rr2.pos.y - w.ground_y(rr2.pos))
		check(lowc > 15.0, "%s rings stay above the ground (%.0f m)" % [rkind, lowc])
	check(ring_kinds.size() == 7, "7 ring course variations (%d)" % ring_kinds.size())
	# T: "figure 8, big loop and helix": the right ring count, no two rings overlap, under the
	# ceiling, and each one really has its shape
	for nk in ["figure8", "bigloop", "helix"]:
		rc.spawn(Vector3(0, 100, 0), Vector3.FORWARD, nk)
		var nk_gap := INF
		var nk_top := -INF
		for a_i in rc.rings.size():
			nk_top = maxf(nk_top, rc.rings[a_i].pos.y + DfRings.RING_RADIUS)
			for b_i in range(a_i + 1, rc.rings.size()):
				nk_gap = minf(nk_gap, rc.rings[a_i].pos.distance_to(rc.rings[b_i].pos))
		check(rc.rings.size() == DfRings.count_for(nk) and nk_gap > DfRings.RING_RADIUS * 2.0, "%s: %d rings, none overlap (closest %.0f m)" % [nk, rc.rings.size(), nk_gap])
		check(nk_top <= 300.0, "%s stays under the 300 m ceiling (top %.0f m)" % [nk, nk_top])
		var nk_r: Array = rc.rings
		var nk_ok := false
		match nk:
			"figure8":     # the line crosses itself: rings on both sides, and the heading turns both ways
				var nk_l := 0
				var nk_rt := 0
				for r in nk_r:
					if (r.pos - rc.origin).dot(rc.side) > 20.0: nk_rt += 1
					if (r.pos - rc.origin).dot(rc.side) < -20.0: nk_l += 1
				nk_ok = nk_l >= 3 and nk_rt >= 3
			"bigloop":     # goes over the top: a ring flown upside down (normal pointing back)
				var nk_back := false
				for r in nk_r:
					if r.normal.dot(rc.axis) < -0.5: nk_back = true
				nk_ok = nk_back and nk_r[3].pos.y > nk_r[0].pos.y + 150.0
			"helix":       # climbs every ring and turns > 270 deg
				nk_ok = true
				for k in range(1, nk_r.size()):
					if nk_r[k].pos.y <= nk_r[k - 1].pos.y - 6.0: nk_ok = false
				nk_ok = nk_ok and nk_r[nk_r.size() - 1].normal.dot(rc.axis) > 0.6 and nk_r[3].normal.dot(rc.axis) < -0.6
		check(nk_ok, "%s has its shape" % nk)
	check(DfRings.RING_RADIUS > w.HOOP_RADIUS * 1.5, "rings are bigger than the old hoops")
	rc.spawn(Vector3(0, 100, 0), Vector3.FORWARD, "slalom")
	var rg1: Dictionary = rc.rings[1]
	check(not rc.crossed(rg1.pos - rg1.normal * 5.0, rg1.pos + rg1.normal * 5.0), "ring 2 does not count before ring 1")
	var rdone := false
	for i in DfRings.RINGS:
		var rgi: Dictionary = rc.rings[i]
		var rok := rc.crossed(rgi.pos - rgi.normal * 5.0, rgi.pos + rgi.normal * 5.0)
		check(rok, "ring %d in order is detected" % (i + 1))
		rdone = rc.pass_ring()
	check(rdone and rc.completed == 1 and rc.last_event == "done", "all rings = course done")
	rc.spawn(Vector3(0, 100, 0), Vector3.FORWARD, "loop")
	var rg0: Dictionary = rc.rings[0]
	check(not rc.crossed(rg0.pos - rg0.normal * 5.0 + Vector3.UP * 60.0, rg0.pos + rg0.normal * 5.0 + Vector3.UP * 60.0), "missing the ring is not a pass")
	rc.pass_ring()
	for k in 26:
		rc.tick(1.0, Vector3(0, 100, 0), Vector3.FORWARD)
	check(rc.next == 0 and not rc.rings[0].passed, "out of time: the course resets")

	# run the intro and wave 1 start
	for k in 100:
		df.sim_step(1.0 / 30.0)
	check(df.state == "wave" and df.wave == 1 and df.enemies.size() == 3, "wave 1 spawns 3 fighters")

	# ---------------- KO replay (slice 15)
	var live_player: DfPlane = df.player
	var live_enemies: Array = df.enemies
	var n_live: int = df.enemies.size()
	for k in 60:
		df.sim_step(1.0 / 30.0)
	check(df.replay.frames.size() >= 60, "the replay buffer records every step (%d frames)" % df.replay.frames.size())
	df._ko = {"kind": "wave", "t": df.sim_time - 0.6, "pos": df.player.position + df.player.forward() * 200.0, "victim": 0}
	var back_state: String = df.state
	df._begin_replay()
	check(df.state == "replay" and not df.hud.visible, "KO: the game freezes into the replay, HUD hidden")
	# every shot in the library frames the target from a sane distance (16g)
	var shots_ok := true
	var shot_log := ""
	for sk in ["side", "overhead", "into_frame", "front", "chase", "orbit", "low"]:
		df.replay._plan = [[sk, 10.0], [sk, 10.0], [sk, 10.0]]
		df.replay._fixed.clear()
		var sc: Array = df.replay.camera(df)
		var sv: Vector3 = df.replay.victim_pos(df)
		var sdist: float = (sc[0] as Vector3).distance_to(sv)
		shot_log += "%s %.0fm " % [sk, sdist]
		if not is_finite(sdist) or sdist < 40.0 or sdist > 450.0 * DfPlane.SPEED_K or (sc[0] as Vector3).distance_to(sc[1]) < 1.0:
			shots_ok = false
	check(shots_ok, "every replay shot frames the target at a readable distance (%s)" % shot_log)
	df.replay._plan = []
	var ok_steps := 0
	var moved := false
	var p_start := Vector3.INF
	while df.replay.step(df, 1.0 / 30.0) and ok_steps < 600:
		if p_start == Vector3.INF:
			p_start = df.player.position
		var cam: Array = df.replay.camera(df)
		if not (cam[0] is Vector3 and is_finite(cam[0].x)):
			break
		ok_steps += 1
	moved = df.player.position.distance_to(p_start) > 1.0
	check(ok_steps > 60 and moved, "the replay plays the recorded jets back (%d frames)" % ok_steps)
	check(df.player != live_player, "during the replay the renderer draws ghost jets")
	df._letterbox(1.0)
	check(df._lb >= 1.0 and df._lb_label.visible, "letterbox bars + REPLAY tag are in during the replay")
	df._end_replay()
	check(df.state == back_state and df.player == live_player and df.enemies == live_enemies and df.enemies.size() == n_live and df.hud.visible, "after the replay the live match comes back exactly")
	df._letterbox(1.0)
	check(df._lb <= 0.0 and not df._lb_label.visible, "the bars go away again")
	Game.df_replays = false
	check(not df._ko_ready(), "KO REPLAY: OFF turns it off")
	Game.df_replays = true

	# ---------------- QUAD GUNSHIP boss (slice 16)
	check(df.wave_def(6).get("boss", false), "wave 6 is the boss wave")
	var bn0: int = df.enemies.size()
	df._spawn_boss()
	var bg: DfPlane = df.boss
	check(bg != null and bg.kind == "boss" and bg.hp == 1400.0 and df.enemies.size() == bn0 + 1, "the gunship spawns with 1400 hull")
	check(bg.sprites() != null, "the gunship art bakes")
	var bpos0: Vector3 = bg.position
	for k in 30:
		df._boss_step(bg, 1.0 / 30.0)
	check(bg.alive and bg.position.distance_to(bpos0) < 60.0 and absf(bg.position.y - df.BOSS_ALT) < 30.0, "it hovers near its orbit, not flying off like a jet")
	# beam test: 400 m in front of the boss, under it; lock lag = aim 1/3 s behind you
	var bphp: float = df.player.hp
	var bres := {}
	for spd in [125.0, 220.0, 255.0]:
		df.player.alive = true
		df.player.hp = 100.0
		df.state = "wave"
		var bm: Vector3 = df.boss_muzzle()
		var side := (bg.basis.x).normalized()
		df.player.position = bm + (-bg.basis.z) * 400.0 + Vector3.DOWN * 60.0
		df.player.vel = side * spd
		df.boss_st.phase = "fire"
		df.boss_st.charge = 1.0
		df.boss_st.t = 0.0
		df.boss_st.parts = []
		df.boss_st.beam_t = 0.0
		df.boss_st.min_d = INF
		df.boss_st.near = false
		df.boss_st.hit = false
		var lk: float = df.boss_muzzle().distance_to(df.player.position) / df.BOSS_BEAM_SPEED
		df.boss_st.aim = df.player.position + df.player.vel * lk - df.player.vel / df.BOSS_LOCK_FOLLOW   # the lock leads you, lagging 1/8 s
		for k in 60:                    # the full 2 s shot
			df.player.position += df.player.vel / 30.0
			df._boss_step(bg, 1.0 / 30.0)
		bres[spd] = [df.boss_st.hit, df.player.hp]
	check(bres[125.0][0] and bres[125.0][1] < 100.0, "the beam catches a cruising jet in a turn (hp %.0f)" % bres[125.0][1])
	check(bres[220.0][0], "boost stage 2 (220 m/s) is NOT enough: the beam tracks at %.0f" % df.BOSS_TRACK)
	# the 255 run swept the beam after a jet crossing it: the beam must be BENT, not a rod
	var bpts: PackedVector3Array = df.boss_beam_pts()
	var bend := 0.0
	if bpts.size() > 2:
		var c0 := bpts[0]
		var c1 := bpts[bpts.size() - 1]
		for bq in bpts:
			var bu := clampf((bq - c0).dot(c1 - c0) / (c1 - c0).length_squared(), 0.0, 1.0)
			bend = maxf(bend, bq.distance_to(c0 + (c1 - c0) * bu))
	check(bpts.size() > 5 and bend > 8.0, "a sweeping beam bends like a hose (%d points, bows %.0f m)" % [bpts.size(), bend])
	check(not bres[255.0][0] and bres[255.0][1] == 100.0, "top speed / drift boost across the beam dodges it")
	df.player.hp = 100.0
	df.player.roll_t = 0.3
	df.player.position = df.boss_muzzle() + (-bg.basis.z) * 300.0
	df.player.vel = Vector3.ZERO
	df.boss_st.aim = df.player.position
	df.boss_st.phase = "fire"
	df.boss_st.t = 0.0
	df.boss_st.parts = []
	df.boss_st.beam_t = 0.0
	for k in 8:                         # the light needs ~0.14 s to fly 300 m
		df.player.roll_t = 0.3
		df._boss_step(bg, 1.0 / 30.0)
	check(df.player.hp < 100.0, "a barrel roll does NOT dodge the beam")
	df.player.roll_t = 0.0
	check(not bg.damage(df.LASER_BOSS_DMG) and absf(bg.hp - (1400.0 - df.LASER_BOSS_DMG)) < 0.1, "your super laser takes a chunk, not an instant kill")
	check(absf(df.boss_lock_at() * df.BOSS_CHARGE - (df.BOSS_CHARGE - df.BOSS_WARN)) < 0.01, "the lock comes 2.8 s before the shot (react + a full tier-2 drift)")
	# rotors are weak spots; 2 down = phase 2 (faster cannon, same 2.4 s warning)
	bg.hp = 1400.0
	var rhp0: float = bg.hp
	df._boss_bullet(bg, df.boss_hub(0), 10.0)
	check(df.boss_st.rotors[0] == df.ROTOR_HP - 20.0 and absf(bg.hp - (rhp0 - 15.0)) < 0.01, "a bolt on a rotor: x2 to the rotor, x1.5 to the hull")
	var rhp1: float = bg.hp
	df._boss_bullet(bg, df.boss.hit_center(), 10.0)
	check(df.boss_st.rotors[0] == df.ROTOR_HP - 20.0 and absf(bg.hp - (rhp1 - 10.0)) < 0.01, "a bolt on the armour: x1, no rotor damage")
	df.boss_st.rotors[0] = 5.0
	df._boss_bullet(bg, df.boss_hub(0), 10.0)
	check(df.boss_rotors_down() == 1 and not df.boss_st.phase2 and bg.hp < rhp1 - 150.0, "ROTOR DOWN: the rotor is gone and the hull loses 150")
	df.boss_st.rotors[3] = 5.0
	df._boss_bullet(bg, df.boss_hub(3), 10.0)
	check(df.boss_st.phase2 and df.boss_charge_time() == df.BOSS_CHARGE2, "2 rotors down = PHASE 2, faster cannon")
	check(absf((1.0 - df.boss_lock_at()) * df.BOSS_CHARGE2 - df.BOSS_WARN) < 0.01, "phase 2 still warns 2.8 s before the shot")
	df.player.position = df.boss_hub(1) + (df.boss_hub(1) - bg.position).normalized() * 300.0
	df.player.basis = Basis.looking_at(df.boss_hub(1) - df.player.position, Vector3.UP)
	var gt = df._gun_target()
	check(gt != null and (gt.pos as Vector3).distance_to(df.boss_hub(1)) < 0.1, "nose near a live rotor: the guns aim at that rotor")
	# beam KO goes into the replay with the gunship and its beam
	df._ko_by = "beam"
	df.replay.record(df)
	var last: Dictionary = df.replay.frames[df.replay.frames.size() - 1]
	check(int(last.boss_id) == bg.get_instance_id() and String(last.boss_st.phase) != "", "the replay records the gunship and its cannon state")
	df._ko_by = ""
	var bscore: float = df.score
	var bdeb: int = df.debris.size()
	bg.damage(99999.0)
	df._kill_enemy(bg, "player")
	check(df.boss == null and df.score >= bscore + 2500.0 and df.debris.size() > bdeb, "BOSS DOWN: score, wreckage, boss cleared")
	df.enemies.erase(bg)
	df.debris.clear()
	df.player.hp = bphp
	df.player.alive = true
	df.state = "wave"

	# lights pierce fog (T 2026-11-26): solid things fade out at fog_end, lights do not
	var rnd = df.render
	check(rnd.light_end >= rnd.fog_end * 2.9, "lights reach ~3x past the fog (fog %.0f m, lights %.0f m)" % [rnd.fog_end, rnd.light_end])
	check(rnd._fade(rnd.fog_end * 1.5) == 0.0 and rnd._light_fade(rnd.fog_end * 1.5) > 0.95, "past the fog: a jet is gone, an explosion still burns at full strength")

	# replay clouds (T 2026-11-26): see-through, nearly clear where they cover the action
	rnd._rp_pts = [[Vector2(100, 100), 500.0]]
	var ca_over: float = rnd._replay_cloud_alpha(Vector2(100, 100), 200.0, Vector2(80, 50))
	var ca_side: float = rnd._replay_cloud_alpha(Vector2(400, 100), 200.0, Vector2(80, 50))
	var ca_back: float = rnd._replay_cloud_alpha(Vector2(100, 100), 800.0, Vector2(80, 50))
	check(ca_over < 0.15 and ca_side > 0.4 and ca_side < 0.5 and ca_back <= 0.6, "replay clouds: clear over the action %.2f, translucent %.2f, behind %.2f" % [ca_over, ca_side, ca_back])
	# replay: a sea stack in front of the KO is ghosted; one off to the side stays solid
	var st_was: String = df.state
	df.state = "replay"
	rnd.set_camera_frame(Vector3(0, 50, 0), Vector3(0, 50, -100), Vector3.UP, 60.0)
	var fc: Vector3 = rnd.project(Vector3(0, 50, -600))
	rnd._rp_pts = [[Vector2(fc.x, fc.y), fc.z]]
	var oa_front: float = rnd._replay_occluder_alpha(Vector3(0, 0, -300), 100.0, 50.0)
	var oa_side: float = rnd._replay_occluder_alpha(Vector3(400, 0, -300), 100.0, 50.0)
	var oa_behind: float = rnd._replay_occluder_alpha(Vector3(0, 0, -900), 100.0, 50.0)
	check(oa_front <= 0.31 and oa_side == 1.0 and oa_behind == 1.0, "replay: a stack in front of the KO ghosts (%.2f), others stay solid (%.2f, %.2f)" % [oa_front, oa_side, oa_behind])
	df.state = st_was
	rnd._rp_pts = []

	# replay shot library (16g): 3 random shots, no repeat back to back, framed so the jet is 8-12 px
	var rp2 := DfReplay.new()
	var plan_ok := true
	for k in 20:
		rp2._make_plan()
		var pl: Array = rp2._plan
		if pl.size() != 3 or pl[0][0] == pl[1][0] or pl[1][0] == pl[2][0] or not (pl[2][0] in DfReplay.SHOTS_KO):
			plan_ok = false
		var pxs: float = pl[0][1]
		var dd: float = rp2._dist_for(df, pxs, 60.0)
		var got: float = ((df.render.view_size.x * 0.5) / tan(deg_to_rad(60.0) * 0.5)) / dd * DfReplay.JET_M
		if absf(got - pxs) > 0.01 or pxs < 8.0 or pxs > 12.0:
			plan_ok = false
	check(plan_ok, "replay plans: 3 random shots, no back-to-back repeat, the jet framed at 8-12 px")
	# replay director (16h): events + more planes in frame score more, repeats cost points,
	# the plan stays within the budget. A hand-made 2 s recording: the victim flies past the
	# island with a wingman beside it; you are far behind.
	var rd := DfReplay.new()
	var vpos := Vector3(0, 120, -150)
	var mk_frames := func(with_wing: bool, with_blast: bool) -> Array:
		var fr: Array = []
		for k in 21:
			var tt := k * 0.1
			var vp: Vector3 = vpos + Vector3(-60.0 + 60.0 * tt, 0, 0)
			var en: Array = [{"id": 101, "st": {"position": vp, "basis": Basis.from_euler(Vector3(0, -PI / 2, 0)), "alive": true, "kind": "fighter"}}]
			if with_wing:
				en.append({"id": 102, "st": {"position": vp + Vector3(0, 6, 25), "basis": Basis.IDENTITY, "alive": true, "kind": "fighter"}})
			var bl: Array = []
			if with_blast:
				bl.append({"pos": vp + Vector3(10, 0, 0), "t": 0.3, "life": 1.0, "size": 2.0, "kind": "fire"})
			fr.append({"t": tt, "player": {"id": 1, "st": {"position": vp + Vector3(-900, 0, 0), "basis": Basis.IDENTITY, "alive": true, "kind": "player"}},
				"enemies": en, "blasts": bl, "lasers": [], "projectiles": [], "boss_st": {}})
		return fr
	rd.ko = {"kind": "wave", "t": 2.0, "pos": vpos + Vector3(60, 0, 0), "victim": 101}
	rd.frames = mk_frames.call(false, false)
	var s_alone: float = rd.score_shot(df, "side", 9.0, 1)
	rd.frames = mk_frames.call(true, false)
	var s_pair: float = rd.score_shot(df, "side", 9.0, 1)
	rd.frames = mk_frames.call(true, true)
	var s_blast: float = rd.score_shot(df, "side", 9.0, 1)
	check(s_pair > s_alone and s_blast > s_pair, "director: a 2nd plane in frame scores more (%.0f > %.0f), a blast more again (%.0f)" % [s_pair, s_alone, s_blast])
	DfReplay.history = []
	var h0: float = rd._history_penalty("side")
	DfReplay.history = ["side", "side", "front"]
	check(h0 == 0.0 and rd._history_penalty("side") > rd._history_penalty("front") and rd._history_penalty("front") > 0.0, "director: recently used shots lose points (side %.0f, front %.0f)" % [rd._history_penalty("side"), rd._history_penalty("front")])
	DfReplay.history = []
	var budget_ok := true
	var kinds_seen := {}
	for k in 12:
		rd._make_plan_scored(df)
		var pl2: Array = rd._plan
		var cost: int = DfReplay.SHOT_COST[pl2[0][0]] + DfReplay.SHOT_COST[pl2[1][0]] + DfReplay.SHOT_COST[pl2[2][0]]
		if pl2.size() != 3 or cost > DfReplay.BUDGET or not (pl2[2][0] in DfReplay.SHOTS_KO):
			budget_ok = false
		for pq in pl2:
			kinds_seen[pq[0]] = true
	check(budget_ok, "director: every plan stays within the budget (%d)" % DfReplay.BUDGET)
	check(kinds_seen.size() >= 4, "director: the history penalty rotates shots over 12 replays (%d kinds used)" % kinds_seen.size())
	DfReplay.history = []

	# weather ambient (16g): every preset has one; storm and night are darker than morning
	var amb_ok := true
	for pn in DfWeather.PRESETS:
		if not DfWeather.PRESETS[pn].has("ambient"):
			amb_ok = false
	var lum := func(c: Color) -> float: return (c.r + c.g + c.b) / 3.0
	check(amb_ok and lum.call(DfWeather.PRESETS.night.ambient) < 0.65 and lum.call(DfWeather.PRESETS.storm.ambient) < 0.65 and lum.call(DfWeather.PRESETS.morning.ambient) > 0.99, "weather ambient: beach colors dim in storm / at night")

	# barrel roll dodges a bolt; contrails follow the jets
	var php0: float = df.player.hp
	df.player.roll_t = 0.3
	df._hit_player(20.0)
	check(df.player.hp == php0, "barrel roll: the bolt misses")
	df._hit_player(5.0, false)
	check(df.player.hp < php0, "lava / asteroid still hurt during a roll")
	df.player.hp = php0
	df.player.roll_t = 0.0
	for k in 10:
		df.render._step_trails(1.0 / 30.0)
	check(df.render.trails.has(df.player.get_instance_id()) and df.render.trails[df.player.get_instance_id()].size() == 10, "contrails: the player leaves a trail")
	check(df.render.trails.size() >= 4, "every jet has a trail (%d)" % df.render.trails.size())

	# bullet kills an enemy
	var e: DfPlane = df.enemies[0]
	e.position = df.player.position + df.player.forward() * 80.0
	e.hp = 4.0
	df.projectiles.append({"p": df.player.position + df.player.forward() * 70.0, "v": df.player.forward() * 600.0, "life": 1.0, "kind": "bullet", "dmg": 5.0})
	var kills0: int = df.kills
	df.sim_step(1.0 / 30.0)
	check(df.kills == kills0 + 1, "bullet hit kills a weak enemy")
	check(df.takedowns >= 1, "kill counts as a KO")
	Engine.time_scale = 1.0

	# kamikaze hits the player
	df._spawn_enemy("kamikaze")
	var kz: DfPlane = df.enemies[-1]
	kz.position = df.player.position + Vector3(2, 0, 0)
	var hp0: float = df.player.hp
	df.sim_step(1.0 / 30.0)
	check(df.player.hp < hp0 and not df.enemies.has(kz), "kamikaze contact hurts you and dies")

	# bomb sinks a ship
	df._spawn_ship()
	var s: Dictionary = df.ships[-1]
	df.projectiles.append({"p": s.pos + Vector3.UP * 3.0, "v": Vector3.DOWN * 40.0, "life": 5.0, "kind": "bomb", "dmg": 90.0})
	for k in 10:
		df.sim_step(1.0 / 30.0)
	check(not s.alive, "bomb sinks a ship")

	# asteroid crater
	var palms0: int = w.palms_alive()
	var changed: int = w.carve(w.islands[0].pos, 300.0)
	check(changed > 1000 and w.palms_alive() < palms0, "asteroid paints a crater and flattens palms (%d px, palms %d -> %d)" % [changed, palms0, w.palms_alive()])
	# ---------------- asteroid show (slice 14d)
	df.debris.clear()
	df.shock = {}
	var ipt: Vector3 = df.world.islands[0].pos
	df.player.position = ipt + Vector3(600.0, 150.0, 0.0)
	df.player.roll_t = 0.0
	df._on_impact(Vector3(ipt.x, 0.0, ipt.z))
	check(Engine.time_scale == 1.0, "impact: no slow-mo (T: bosses only)")
	var sm_state: String = df.state
	var sm_rail: bool = df.rail_on
	df.state = "wave"
	df.rail_on = false
	df._takedown("", 0.0)
	check(Engine.time_scale == 1.0, "a normal kill: no slow-mo (T: \"I'm over the slowdown, only need to do that for bosses\")")
	df._takedown("QUEEN DOWN!", 0.0, true)
	check(Engine.time_scale < 1.0, "a BOSS kill: slow-mo (%.2f)" % Engine.time_scale)
	df.state = sm_state
	df.rail_on = sm_rail
	Engine.time_scale = 1.0
	df._slowmo_until = 0
	check(df.debris.size() == df.DEBRIS_COUNT and df.shock.alive, "impact: %d burning rocks + a shockwave" % df.debris.size())
	var pv0: Vector3 = df.player.vel
	for k in 30:
		df._shock_step(1.0 / 30.0)
	check(df.shock.hit_player and (df.player.vel - pv0).length() > 40.0, "the shockwave reaches you 600 m out and shoves you (%.0f m/s)" % (df.player.vel - pv0).length())
	var dsteps := 0
	while not df.debris.is_empty() and dsteps < 600:
		df._debris_step(1.0 / 30.0)
		dsteps += 1
	check(df.debris.is_empty() and dsteps > 60, "the debris arcs up and comes down (%.1f s)" % (dsteps / 30.0))
	for k in 200:
		df._shock_step(1.0 / 30.0)
	check(not df.shock.alive, "the shockwave dies out at %.0f m" % df.SHOCK_MAX)
	df.player.hp = df.player.max_hp

	df._on_impact(w.islands[0].pos + Vector3(-90, 0, 30))
	Engine.time_scale = 1.0

	# crash into the sea ends the run
	df.player.position = DfWorld.wk(Vector3(300, 0.5, 1000))
	df.sim_step(1.0 / 30.0)
	check(df.state == "crash", "touching water = crash")
	for k in 120:
		df.sim_step(1.0 / 30.0)
	check(df.state == "over", "crash leads to the end screen")
	check(df.shell.scr == "over" and not main.get_node("%PopupLayer").visible, "focus mode: the SHELL shows RUN OVER (not the old popup)")
	check(not Game.minigame_active, "minigame flag cleared")
	df.shell._open("board")
	check(String(df.shell.items[0].id) == "again", "the board offers FLY AGAIN")
	df.shell._activate(0)
	for k in 20:
		df.shell._process(0.05)
	check(main.in_minigame and df.state != "over" and Engine.time_scale == 1.0, "FLY AGAIN restarts the dogfight (T: focus on dogfight)")
	df.shell._close()
	# the old path still works with the focus off (disconnected, not deleted)
	Game.dogfight_focus = false
	df.player.hp = 0.0
	df._crash()
	for k in 120:
		df.sim_step(1.0 / 30.0)
	main.get_node("%PopupButton").pressed.emit()
	await get_tree().process_frame
	check(not main.in_minigame and Engine.time_scale == 1.0, "focus off: BACK restores the screen and time scale")
	Game.dogfight_focus = true
	check(not main.get_node("%Portrait").visible, "Cadavire's portrait is disconnected (hidden, not deleted)")

	# ---------------- full autopilot matches
	var results: Array = []
	var ap_kills := 0
	for m in 3:
		main.start_dogfight(100 + m)
		df.set_process(false)
		df.autopilot = true
		var t := 0.0
		var saw: Dictionary = {}
		var crater := false
		while df.state != "over" and t < 900.0:
			df.sim_step(1.0 / 30.0)
			df._update_camera(1.0 / 30.0)
			t += 1.0 / 30.0
			saw[df.weather.preset] = true
			if df.wave >= 5 and not df.weather.asteroid_active and df.waves_cleared >= 4:
				crater = true
		Engine.time_scale = 1.0
		ap_kills += df.kills
		results.append("seed %d: %.0fs, waves %d, kills %d, score %d, weather %s" % [100 + m, t, df.waves_cleared, df.kills, int(df.score), str(saw.keys())])
		check(t < 900.0 or df.state != "over", "match %d ends or runs cleanly" % m)
		if df.state != "over":
			df._crash()
			for k in 120:
				df.sim_step(1.0 / 30.0)
		main.get_node("%PopupButton").pressed.emit()
		await get_tree().process_frame
	for r in results:
		print(r)
	# weather is random per match, so one seed can die early: the loop works if any seed clears
	# a wave OR the pilot gets 6+ kills over the 3 seeds (this check gates every web deploy)
	check(Game.df_best_wave >= 1 or ap_kills >= 6, "autopilot fights and wins (best wave %d, %d kills)" % [Game.df_best_wave, ap_kills])

	# perf: one sim step with a busy wave
	main.start_dogfight(3)
	df.set_process(false)
	df.wave = 7
	df._next_wave()
	var t0 := Time.get_ticks_usec()
	for k in 60:
		df.sim_step(1.0 / 30.0)
	var per_step := (Time.get_ticks_usec() - t0) / 60.0 / 1000.0
	print("busy wave 8: %.2f ms per sim step (%d enemies, %d ships)" % [per_step, df.enemies.size(), df._ships_alive()])
	check(per_step < 12.0, "sim step fast enough for 30+ fps")
	df.stop()
	Engine.time_scale = 1.0

	# ---------------- slice 16k: T's iPhone notes
	# random weather: varies across matches, never repeats back to back, asteroid wave keeps "impact"
	var all_seen := {}
	var repeats := 0
	for sd in 8:
		df.start(200 + sd)
		df.set_process(false)
		for wi in 6:
			df._next_wave()
			all_seen[df._wave_def.preset] = true
		for k in range(1, df.weather_log.size()):
			if df.weather_log[k] == df.weather_log[k - 1] and df.weather_log[k] != "impact":
				repeats += 1
		check(df.weather_log[4] == "impact", "asteroid wave keeps the impact sky (%s)" % str(df.weather_log))
		check(df.wave_plan(6).title.begins_with("WAVE 6 · BOSS"), "boss wave keeps its title")
		df.stop()
	check(all_seen.size() >= 5, "weather is random: %d different skies over 8 matches (%s)" % [all_seen.size(), str(all_seen.keys())])
	check(repeats == 0, "the same weather never runs twice in a row (%d)" % repeats)
	df.start(1)
	df.set_process(false)
	df.demo = "beach"
	df._next_wave()
	check(df._wave_def.preset == "morning", "demos keep the fixed weather order")
	df.demo = ""
	df.stop()
	# gun cone wider than the idle reticle
	df.start(2)
	df.set_process(false)
	var cone_px: float = df.render.focal * df.SHRINK * tan(df.GUN_CONE)
	check(cone_px > df.idle_reticle_size() * 1.15, "auto-target cone (%.0f px) is wider than the reticle (%.0f px)" % [cone_px, df.idle_reticle_size()])
	check(df.GUN_CONE > deg_to_rad(11.5), "gun cone widened from 11 deg")
	# message timing: shorter hold, quick fade
	df._show_msg("TEST", 2.5, "sub")
	check(df._msg_t < 2.0 and df._msg_t >= 0.45, "messages hold shorter (%.2f s for a 2.5 s ask)" % df._msg_t)
	var mc: Color = df.center_msg.get_theme_color("font_color")
	check(absf(mc.r - 1.0) < 0.01 and absf(mc.g - 0.882) < 0.01 and absf(mc.b - 0.29) < 0.01, "dogfight text is yellow (%s)" % str(mc))
	check(df.center_msg.get_theme_color("font_shadow_color").get_luminance() < 0.2 and df.center_msg.get_theme_constant("shadow_offset_x") == int(DfPix.PX), "dogfight text has a dark 1 px shadow (the pixel-true HUD: a bitmap font has no outline)")
	check(df.hud.get_parent() == df.hud_vp and df.hud_box.stretch_shrink == df.SHRINK and df.center_msg.get_theme_font("font") == DfPix.font(), "the HUD draws in its own 1/3-res layer, the pixel font (T: \"consistently across the whole hud\")")
	check(DfPix.size(16) == 27 and DfPix.size(50) == 54 and DfPix.w(1.0) == 3.0, "HUD text and lines snap to whole HUD pixels")
	df.stop()
	# phones: no cinematic bars, the replay director judges the full frame
	Game.force_phone = true
	df.start(3)
	df.set_process(false)
	check(df.replay.full_frame, "phone: replay uses the full frame")
	df.state = "replay"
	df._lb_strip = 1.0
	df._letterbox(0.1)
	check(not df._lb_top.visible and not df._lb_caption.visible and df._lb_label.visible, "phone: no bars, no film caption, REPLAY tag shown")
	df.state = "wave"
	df.stop()
	Game.force_phone = false
	df.start(3)
	df.set_process(false)
	check(not df.replay.full_frame, "PC: replay keeps the 2.39:1 strip")
	df.size = Vector2(720, 1100)
	df.state = "replay"
	for k in 30:
		df._letterbox(0.1)
	check(df._lb_top.visible and df._lb_top.size.y > 100.0, "PC: the strip bars close (%.0f px)" % df._lb_top.size.y)
	df.state = "wave"
	df.stop()
	Engine.time_scale = 1.0

	# ---------------- T (2026-11-30): widescreen first; bars at the bottom, map + hexes bigger above
	check(not df.controls.touch_ui(), "PC: no touch buttons (keyboard flies)")
	check(absf(DfHexPanel.ASPECT - 1.168) < 0.01, "hex panel keeps T's frame ratio")
	df.start(3)
	df.set_process(false)
	df.size = Vector2(2276, 1280)
	df.hud.size = Vector2(2276, 1280)
	df._update_hud(0.016)
	var wm_w: float = DfMinimap.SIZE * df.WIDE_MAP_K
	check(df.minimap.position.y < 40.0 and absf(df.minimap.position.x + wm_w - (df.hud.size.x - df.TOP_RIGHT_PAD)) < 1.0, "wide: the map sits in the TOP RIGHT corner (T)")
	check(absf(df.hex_panel.size.y - wm_w * 0.75) < 1.0 and df.hex_panel.position.y >= df.minimap.position.y + wm_w and absf(df.hex_panel.position.x + df.hex_panel.size.x - (df.hud.size.x - df.TOP_RIGHT_PAD)) < 1.0, "wide: the hex panel is 25 % smaller, under the map, flush right (T)")
	check(not df.sheath_meter.visible, "the katana meter is gone (T: \"Remove sword meter\")")
	check(df.status_bars.position.y + df.status_bars.size.y <= df.hud.size.y - df.CLUSTER_LIFT_WIDE + 0.5, "wide: the cluster is off the bottom edge")
	check(is_equal_approx(df.controls.ui_scale, 1.3), "wide: touch buttons scale up (1.3)")
	Game.force_phone = true
	df.size = Vector2(720, 1280)
	df.hud.size = Vector2(720, 1280)
	df._update_hud(0.016)
	check(is_equal_approx(df.controls.ui_scale, 0.8), "phone tall: touch buttons scale down (0.8)")
	var tall_bc: Dictionary = df.controls.button_centers()
	check(df.hex_panel.position.x + df.hex_panel.size.x < tall_bc.drift.x - df.controls.BUTTON_R.drift, "phone tall: the hex panel stays clear of DRIFT")
	Game.force_phone = false
	df.stop()

	# ---------------- slice 16m: boot weather, smooth blends, KO text, enemies left
	df.start(321)
	df.set_process(false)
	var boot_sky: String = df.weather.preset
	check(df._wave1_plan.get("preset", "") == boot_sky and df.weather.blend_progress() >= 1.0, "wave 1 weather is on screen at boot (%s)" % boot_sky)
	df._next_wave()
	check(df.wave == 1 and df.weather.preset == boot_sky and df.weather_log[0] == boot_sky, "wave 1 keeps the boot sky (no switch when the wave starts)")
	df.weather.set_preset("morning", true)
	df.weather.set_preset("storm")
	for k in 30:
		df.weather.tick(0.1)          # 3 s in
	check(df.weather.blend_progress() < 0.4, "weather blend is long (%.2f done after 3 s)" % df.weather.blend_progress())
	check(df.weather.rain_amt > 0.0 and df.weather.rain_amt < 0.5, "rain fades in (%.2f after 3 s)" % df.weather.rain_amt)
	check(not df.weather.thunder_on, "no thunder until the storm has built up")
	for k in 120:
		df.weather.tick(0.1)          # 15 s in
	check(df.weather.blend_progress() >= 1.0 and df.weather.rain_amt >= 1.0 and df.weather.thunder_on, "storm fully in after 15 s")
	df.weather.set_preset("morning")
	df.weather.tick(1.0)
	check(df.weather.rain_on and df.weather.rain_amt < 1.0, "rain fades out instead of stopping at once")
	df._update_hud(0.016)
	check(df.enemies_label.visible == (df.enemies_left() > 0), "enemies-left counter shows during a wave")
	check(df.enemies_label.text == "ENEMIES LEFT %d" % df.enemies_left(), "counter text (%s)" % df.enemies_label.text)
	var n0: int = df.enemies_left()
	for en in df.enemies:
		if en.alive:
			en.alive = false
			break
	df._update_hud(0.016)
	check(df.enemies_left() == n0 - 1 and df._left_pop > 0.0, "the counter drops and pops on a kill")
	df.stop()

	# ---------------- slice 16n: course clear -> cyan laser chain + lightning
	df.start(77)
	df.set_process(false)
	df.state = "wave"
	df.enemies.clear()
	var lineup: Array = []
	for k in 4:                       # 4 jets in a rough line ahead, 250 m apart
		var cen := DfPlane.new()
		cen.setup("fighter", df.player.position + df.player.forward() * (300.0 + 250.0 * k) + Vector3(30.0 * k, 0, 0), 0.0)
		df.enemies.append(cen)
		lineup.append(cen)
	var farj := DfPlane.new()          # too far from the chain: must not be hit
	farj.setup("fighter", df.player.position + df.player.forward() * 300.0 + Vector3(1500, 0, 0), 0.0)
	df.enemies.append(farj)
	df.rings.spawn(df.player.position, df.player.forward(), "slalom")
	for i in DfRings.RINGS:
		df.rings.pass_ring()
	df._supercharge()
	check(df.cyan_laser and df.laser_ready(), "course clear: laser supercharged (cyan, charged)")
	df._laser_step(0.0)
	check(df.laser_target != null, "cyan laser locks the nearest jet")
	check(df.chain_preview.size() == 4, "chain preview covers the 4 lined-up jets, not the far one (%d)" % df.chain_preview.size())
	check(df.controls.laser_cyan, "laser button turns cyan")
	df.fire_laser()
	check(not df.cyan_laser and df.lasers[0].get("cyan", false) and df.laser_burst_cyan, "the shot is cyan and spends the supercharge")
	var nstrikes := 0
	var narcs := 0
	var csc0: float = df.score
	for k in 60:
		df._laser_step(1.0 / 30.0)
		df._zaps_step(1.0 / 30.0)
		for z in df.zaps:
			if float(z.t) == 0.0 or float(z.t) <= 1.0 / 30.0 + 0.001:
				if z.kind == "strike":
					nstrikes += 1
				else:
					narcs += 1
	var ndead := 0
	for cen in lineup:
		if not cen.alive:
			ndead += 1
	check(ndead == 4, "the chain KOs all 4 jets (%d)" % ndead)
	check(farj.alive, "the far jet is out of chain range and survives")
	check(nstrikes >= 4, "lightning strikes every chained jet (%d)" % nstrikes)
	check(narcs >= 3, "cyan arcs jump jet to jet (%d)" % narcs)
	check(df.score - csc0 > 3.0 * df.CHAIN_SCORE, "chain combo scores (+%d)" % int(df.score - csc0))
	df.laser_charge = 1.0
	df._laser_step(0.0)
	check(df.chain_preview.is_empty(), "a normal laser shows no chain")
	df.stop()

	# ---------------- slice 16o: skinny, larger rings that launch you to the next one
	check(DfRings.RING_RADIUS >= 40.0, "rings are larger (hit radius %.0f m)" % DfRings.RING_RADIUS)
	df.autopilot = false
	df.start(91)
	df.set_process(false)
	df.state = "wave"
	df.enemies.clear()
	df.rings.spawn(df.player.position - df.player.forward() * 600.0, df.player.forward(), "slalom")
	var lr0: Dictionary = df.rings.rings[0]
	df.player.position = lr0.pos - lr0.normal * 30.0
	df.player._set_yp(atan2(-lr0.normal.x, -lr0.normal.z), 0.0)
	df.player.vel = df.player.forward() * 150.0
	df.player.speed = 150.0
	var lsteps := 0
	while df.rings.next == 0 and lsteps < 60:
		df.sim_step(1.0 / 30.0)
		lsteps += 1
	check(df.rings.next == 1 and df.player.launch_t > 0.0, "a ring pass launches the jet")
	for k in 9:
		df.sim_step(1.0 / 30.0)
	var to_next: Vector3 = (df.rings.rings[1].pos - df.player.position).normalized()
	check(df.player.forward().angle_to(to_next) < deg_to_rad(18.0), "after 0.3 s the nose points at the next ring (%.0f deg off)" % rad_to_deg(df.player.forward().angle_to(to_next)))
	check(df.player.speed >= 200.0, "launch speed (%.0f m/s)" % df.player.speed)
	var lst := 0
	while df.rings.next == 1 and lst < 45:
		df.sim_step(1.0 / 30.0)
		lst += 1
	check(df.rings.next == 2, "the launch carries you through the next ring (%.1f s)" % (lst / 30.0))
	df.stop()

	# ---------------- slice 16p: courses rarer in later waves (T picked option 3)
	check(df.course_gap(1) == 6.0 and df.course_gap(3) == 6.0, "waves 1-3: next course after 6 s")
	check(df.course_gap(4) == 13.0 and df.course_gap(6) == 27.0 and df.course_gap(12) == 40.0, "later waves: 13 s, 27 s, max 40 s")
	df.start(5)
	df.set_process(false)
	df.wave = 5
	df._next_wave()
	check(df.rings.respawn == 27.0, "wave 6 sets the course gap (%.0f s)" % df.rings.respawn)
	df.rings.spawn(df.player.position, df.player.forward(), "slalom")
	for i in DfRings.RINGS:
		df.rings.pass_ring()
	check(df.rings.cooldown == 27.0, "after a course in wave 6, the next one waits 27 s")
	df.stop()

	# ---------------- slice 16q: ring courses play back in replays
	df.autopilot = false
	df.start(44)
	df.set_process(false)
	df.state = "wave"
	df.rings.spawn(df.player.position, df.player.forward(), "corkscrew")
	var rpos_at := {}
	for k in 60:
		df.sim_step(1.0 / 30.0)          # records a replay frame each step
		if k == 30:
			rpos_at = {"t": df.sim_time, "p": df.rings.rings[2].pos, "kind": df.rings.kind}
	df.rings.spawn(df.player.position + Vector3(900, 0, 0), df.player.forward(), "loop")   # the live course changes
	var live_kind: String = df.rings.kind
	df.replay.begin(df, {"t": df.sim_time - 0.2, "victim": 0, "by": "", "boss": false})
	df.replay.rt = float(rpos_at.t)
	df.replay._apply(df)
	check(df.rings.kind == rpos_at.kind, "replay shows the recorded ring course (%s)" % df.rings.kind)
	check(df.rings.active() and df.rings.rings[2].pos.distance_to(rpos_at.p) < 1.0, "replayed rings sit where they were (%.2f m)" % df.rings.rings[2].pos.distance_to(rpos_at.p))
	var rp_a: Vector3 = df.rings.rings[2].pos
	df.replay.rt = float(rpos_at.t) + 0.5
	df.replay._apply(df)
	check(df.rings.rings[2].pos.distance_to(rp_a) > 2.0, "replayed rings move along their path")
	df.replay.end(df)
	check(df.rings.kind == live_kind, "after the replay the live course is back")
	df.stop()

	# ---------------- slice 16r: frame cost + baked atlases
	# sprites() is a cache hit (it re-read the PNG strip every frame = ~25 ms at wave 8)
	var bk_p := DfPlane.new()
	bk_p.kind = "fighter"
	var bk_first := bk_p.sprites()
	var bk_t0 := Time.get_ticks_usec()
	for k in 200:
		bk_p.sprites()
	var bk_us := (Time.get_ticks_usec() - bk_t0) / 200.0
	check(bk_p.sprites() == bk_first and bk_us < 50.0, "jet sprites() is a cache lookup (%.1f us per call)" % bk_us)
	# every atlas the match uses came from a FRESH baked file (stale = run tools/bake_sprites.sh)
	DfRender.bake_all()
	for k in ["player", "fighter", "kamikaze", "boss", "drone", "queen", "akami"]:
		DfPlane.sprites_for(k)
	DfWeather.rock_sprites()
	check(DfSprites.stats.baked == 0 and DfSprites.stats.loaded >= 10, "all sprite atlases load from fresh art/baked files (live bakes this run %d, loaded %d)" % [DfSprites.stats.baked, DfSprites.stats.loaded])
	# 2026-12-06 world models (Forma): the variants, the torus ring and the gate plinth come from strips
	var wm_ok := true
	for wm_n in ["palm_lean", "spire_rock", "ring", "portal_plinth"]:
		wm_ok = wm_ok and DfSprites.has_strip(wm_n) and DfRender.spr.has(wm_n) and DfRender.spr[wm_n].frames.size() > 0
	check(wm_ok, "world models: palm_lean / spire_rock / ring / portal_plinth bake from their Forma strips")
	var wm_ext := DfSprites.extent(DfRender._plinth_model()) * DfRender.PLINTH_M_PER_PX
	check(DfRender.RING_GEM and DfRender.RING_GEMS >= 8 and DfRender.GEM_R * 2.0 < TAU * DfRings.RING_RADIUS / DfRender.RING_GEMS,
		"prism rings: %d small prisms on the %.0f m ring, with gaps between them" % [DfRender.RING_GEMS, DfRings.RING_RADIUS])
	check(wm_ext > 60.0 and wm_ext < 100.0, "portal plinth is %.0f m across (wider than the %.0f m gate hex)" % [wm_ext, 2.0 * 34.0])
	# a baked file is pixel-identical to a live bake (code model + carved strip)
	for bk_key in ["art_hoop", "art_kamikaze"]:
		var bk_loaded: DfSprites = DfSprites._cache[bk_key]
		var bk_name: String = bk_key.substr(4)
		var bk_vox := DfSprites.strip_voxels(bk_name)
		var bk_fb: Dictionary = DfRender._hoop_model() if bk_name == "hoop" else DfPlane.model("kamikaze")
		var bk_live := DfSprites._bake_now(bk_vox, bk_loaded.yaw_count, [-30, 0, 20, 45, 75] if bk_name == "hoop" else [-80, -55, -25, 0, 18, 38, 65, 80],
			(2.0 if bk_name == "hoop" else DfPlane.JET_M_PER_PX) * DfSprites.extent(bk_fb) / maxf(1.0, DfSprites.extent(bk_vox)), false)
		var bk_a := bk_loaded.atlas.get_image()
		var bk_b := bk_live.atlas.get_image()
		bk_a.convert(Image.FORMAT_RGBA8)
		var bk_same := bk_a.get_size() == bk_b.get_size() and bk_loaded.frames.size() == bk_live.frames.size()
		if bk_same:
			for y in bk_a.get_height():
				for x in bk_a.get_width():
					var ca := bk_a.get_pixel(x, y)
					var cb := bk_b.get_pixel(x, y)
					if ca.a8 != cb.a8 or (cb.a8 > 0 and ca.to_rgba32() != cb.to_rgba32()):
						bk_same = false
						break
				if not bk_same:
					break
			for i in bk_live.frames.size():
				if bk_loaded.frames[i].rect != bk_live.frames[i].rect or bk_loaded.frames[i].anchor.distance_to(bk_live.frames[i].anchor) > 0.001:
					bk_same = false
		check(bk_same and absf(bk_loaded.m_per_px - bk_live.m_per_px) < 1e-6, "baked %s = live bake (pixels, frames, scale)" % bk_key)

	# flyable: the demo pilot (no boost, 95 m/s cap, plain steer-to-next-ring) clears each new
	# course in time, with the ring launches
	for fk in DfRings.KINDS:
		df.start(12)
		df.set_process(false)
		df.start_demo("rings_" + fk)
		var fk_t := 0.0
		var fk_crash := false
		while fk_t < 40.0 and not df.cyan_laser:
			df.sim_step(1.0 / 30.0)
			fk_t += 1.0 / 30.0
			if df.state == "crash" or df.state == "over":
				fk_crash = true
				break
		check(df.cyan_laser and not fk_crash, "%s course is flyable: the demo pilot clears it (%.1f s, ring %d/%d%s)" % [fk, fk_t, df.rings.next, df.rings.rings.size(), ", CRASHED" if fk_crash else ""])
		df.stop()

	# ---------------- T: "rings can spawn out of bounds" + "stop it from aiming into the ground"
	var ob_rc := DfRings.new()
	ob_rc.setup(Callable(), 99)
	var ob_out_m := 0.0                 # worst distance OUTSIDE the arena walls (0 = all inside)
	var ob_n := 0
	var ob_c := DfWorld.center()
	for ob_kind in DfRings.KINDS:
		for ob_a in 16:                   # spawn points on and past the square walls + corners, heading out
			var ob_ang := TAU * ob_a / 16.0
			var ob_out := Vector3(cos(ob_ang), 0.0, sin(ob_ang))
			for ob_r in [2100.0 * DfWorld.WORLD_K, 2300.0 * DfWorld.WORLD_K, 2600.0 * DfWorld.WORLD_K]:
				var ob_pos: Vector3 = ob_c + ob_out * float(ob_r) + Vector3.UP * 150.0
				ob_rc.spawn(ob_pos, ob_out.rotated(Vector3.UP, 0.3), ob_kind)
				for ob_t in [0.0, 3.0, 7.0, 12.0, 20.0]:
					for i in ob_rc.rings.size():
						var ob_p: Vector3 = ob_rc.pose(i, ob_t)[0]
						var ob_q := DfWorld.clamp_inside(ob_p, 50.0)
						ob_out_m = maxf(ob_out_m, Vector2(ob_p.x - ob_q.x, ob_p.z - ob_q.z).length())
						ob_n += 1
	check(ob_out_m <= 0.01, "ring courses stay 50 m inside the arena walls, even spawned at the edge heading out (worst %.0f m out, %d ring poses)" % [ob_out_m, ob_n])
	df.start(3)
	df.set_process(false)
	# final ring with the nose pointing down (the loop wheel's last ring): thrown ahead, not down
	df.player.position = Vector3(0, 160, 300)
	df.player.yaw = 0.0
	df.player.pitch = -1.2
	df.rings.spawn(df.player.position + Vector3(0, 0, 400), Vector3.FORWARD, "loop")
	df._ring_launch(true)
	check(df.player.launch_dir.y >= 0.0, "last-ring launch never points down (y %.2f)" % df.player.launch_dir.y)
	# a ring-to-ring launch aimed at the sea from low: tipped up until the whole throw is clear
	var gl_from := Vector3(200, 70, 200)
	var gl_d: Vector3 = df.safe_launch_dir(gl_from, Vector3(0, -1, -1.2), 210.0, 0.55)
	var gl_min := INF
	for k in range(1, 9):
		var gl_q := gl_from + gl_d * 210.0 * 1.75 * k / 8.0
		gl_min = minf(gl_min, gl_q.y - df.world.ground_y(gl_q))
	check(gl_min >= df.LAUNCH_CLEAR, "a launch aimed into the sea is tipped up (min clearance %.0f m)" % gl_min)
	# a safe launch is untouched (T: keep the exact launches)
	var gl_ok: Vector3 = df.safe_launch_dir(Vector3(0, 200, 0), Vector3(0.2, 0.05, -1.0), 210.0, 0.55)
	check(gl_ok.is_equal_approx(Vector3(0.2, 0.05, -1.0).normalized()), "a launch with room to spare keeps its exact aim")
	df.stop()

	# ---------------- slice 16t: 4x map (4 quadrants), glide wall, +30% tempo, culling
	df.start(21)
	df.set_process(false)
	var w4: DfWorld = df.world
	check(is_equal_approx(DfWorld.ARENA_MAX.x - DfWorld.ARENA_MIN.x, 4600.0 * DfWorld.WORLD_K) and DfWorld.zone_of(DfWorld.wk(Vector3(0, 0, -150))) == 0, "the arena is a %.0f m diamond (4600 x WORLD_K); the old islands are zone 0" % (DfWorld.ARENA_MAX.x - DfWorld.ARENA_MIN.x))
	var dm_ok := true
	for di in w4.islands:
		if DfWorld.zone_of(di.pos) == 0 and not DfWorld.inside(di.pos, 0.0):
			dm_ok = false
	check(dm_ok and DfWorld.zone_of(DfWorld.zone_center(1)) == 1 and DfWorld.zone_center(0).z < DfWorld.zone_center(3).z - 3000.0, "diamond: zone 0 on top, zone 3 at the bottom, the old islands still inside")
	var w4_zones := {}
	for isl in w4.islands:
		w4_zones[DfWorld.zone_of(isl.pos)] = true
		check(DfWorld.inside(isl.pos, isl.radius), "island %s sits inside the arena" % str(isl.pos))
	for si in w4.sky_islands:
		w4_zones[DfWorld.zone_of(si.pos)] = true
	check(w4_zones.size() == 4, "every quadrant has islands (land or floating) (%d zones)" % w4_zones.size())
	check(absf(DfPlane.KINDS.player.speed - 125.0 * DfPlane.SPEED_K) < 0.01 and absf(DfPlane.KINDS.player.speed / DfPlane.KINDS.player.turn - 125.0 / 1.15) < 0.01, "+%d%% speed, same turn radius" % int(roundf((DfPlane.SPEED_K - 1.0) * 100.0)))
	# ground_y with the cell grid = brute force over every spire
	var gy_bad := 0
	var gy_rng := RandomNumberGenerator.new()
	gy_rng.seed = 3
	for k in 400:
		var gy_sp: Dictionary = w4.spires[gy_rng.randi() % w4.spires.size()]
		var gy_p: Vector3 = gy_sp.pos + Vector3(gy_rng.randf_range(-30, 30), 0, gy_rng.randf_range(-30, 30))
		var gy_brute := 0.0
		for s2 in w4.spires:
			if s2.alive and Vector2(gy_p.x - s2.pos.x, gy_p.z - s2.pos.z).length() < s2.radius:
				gy_brute = maxf(gy_brute, s2.height)
		if w4.ground_y(gy_p) < gy_brute - 0.01:
			gy_bad += 1
	check(gy_bad == 0, "ground_y (cell grid) finds every spire (%d misses of 400)" % gy_bad)
	# glide wall: fly straight at the east wall for 4 s -> held inside, no damage, keeps speed, slides along
	df.state = "wave"
	df.enemies.clear()
	df.player.position = DfWorld.to_world(Vector3(DfWorld.ARENA_MAX.x - 60.0, 150.0, 1500.0))   # near the diamond's +x (local) wall
	df.player.basis = Basis.looking_at(DfWorld.dir_to_world(Vector3(1, 0, 0.25).normalized()), Vector3.UP)
	df.player.vel = df.player.forward() * df.player.speed
	var gw_hp: float = df.player.hp
	var gw_z0: float = DfWorld.to_local(df.player.position).z
	var gw_max_x := -INF
	for k in 120:
		df.player.turn = 0.0
		df.player.pitch_in = 0.0
		df.player.step(1.0 / 30.0)
		df._glide_wall(1.0 / 30.0)
		gw_max_x = maxf(gw_max_x, DfWorld.to_local(df.player.position).x)
	check(gw_max_x <= DfWorld.ARENA_MAX.x - df.WALL_GAP + 0.01, "the wall holds the jet inside (max x %.1f of %.0f)" % [gw_max_x, DfWorld.ARENA_MAX.x])
	check(df.player.hp == gw_hp and df.player.speed > DfPlane.KINDS.player.speed - 5.0, "the wall does no damage and keeps speed (%.0f m/s)" % df.player.speed)
	var gw_l: Vector3 = DfWorld.to_local(df.player.position)
	var gw_f: Vector3 = DfWorld.to_local(df.player.forward())
	check(gw_l.z - gw_z0 > 250.0 and gw_f.x < 0.1, "the jet glides along the wall (%.0f m along, nose x %.2f)" % [gw_l.z - gw_z0, gw_f.x])
	check(df.wall_near >= 0.97, "the wall grid shows at full strength on contact (%.2f)" % df.wall_near)
	# fights follow you: in the far SE quadrant, enemies spawn near you and inside the arena
	df.player.position = DfWorld.zone_center(3) + Vector3(0, 150, 0)
	for k in 6:
		df._spawn_enemy("fighter")
	var fy_ok := true
	for fy_e in df.enemies:
		if fy_e.position.distance_to(df.player.position) > 1100.0 or not DfWorld.inside(fy_e.position):
			fy_ok = false
	check(fy_ok, "enemies spawn near you, even in the far quadrant")
	df.stop()

	# ---------------- T's HUD: shield / hull / boost
	var sh := DfPlane.new()
	sh.setup("player", Vector3(0, 300, 0), 0.0)
	check(sh.shield == DfPlane.SHIELD_MAX, "the shield starts full")
	sh.damage(20.0)
	check(sh.hp == sh.max_hp and absf(sh.shield - (DfPlane.SHIELD_MAX - 20.0)) < 0.01, "a hit drains the shield first (hull untouched)")
	sh.damage(30.0)
	check(sh.shield == 0.0 and absf(sh.hp - (sh.max_hp - (30.0 - (DfPlane.SHIELD_MAX - 20.0)))) < 0.01, "the rest of the hit goes to the hull (%.0f)" % sh.hp)
	for k in 90:                      # 3 s: still inside the delay
		sh.step(1.0 / 30.0)
	check(sh.shield == 0.0, "no refill during the delay")
	for k in 150:                     # +5 s
		sh.step(1.0 / 30.0)
	check(sh.shield > DfPlane.SHIELD_MAX * 0.9, "then the shield refills (%.0f)" % sh.shield)
	var fe := DfPlane.new()
	fe.setup("fighter", Vector3.ZERO, 0.0)
	fe.damage(10.0)
	check(fe.hp == fe.max_hp - 10.0, "enemies have no shield")
	df.start(4)
	df.set_process(false)
	check(df.status_bars != null and df.status_bars.is_inside_tree() and not df.hp_bar.visible, "T's 3-row bars replace the old HULL / BOOST bars")
	df.player.shield = 0.0
	df.player.damage(30.0)
	df._update_hud(1.0 / 30.0)
	check(df.status_bars.ghost > df.status_bars.hull + 0.2, "the grey ghost shows the damage just taken")
	for k in 90:
		df._update_hud(1.0 / 30.0)
	check(absf(df.status_bars.ghost - df.status_bars.hull) < 0.01, "then the ghost drains to the hull")
	df.stop()

	# ---------------- slice 16u: ring course highways
	df.start(31)
	df.set_process(false)
	df.state = "wave"
	df.enemies.clear()
	df.player.position = Vector3(0, 150, 300)
	var hw_ok := 0
	var hw_zones := {}
	for k in 12:
		df.rings.spawn(df.player.position, df.player.forward())
		var hw_dir: Vector3 = df.rings.target - df.player.position
		hw_dir.y = 0.0
		if df.rings.target != Vector3.INF and df.rings.target_zone != 0 and df.rings.axis.dot(hw_dir.normalized()) > 0.85:
			hw_ok += 1
		hw_zones[df.rings.target_zone] = true
	check(hw_ok == 12 and hw_zones.size() == 3, "game courses are highways: each points at another zone (%d/12, %d zones)" % [hw_ok, hw_zones.size()])
	df.rings.spawn(df.player.position, df.player.forward())
	var hw_t: Vector3 = df.rings.target
	df._ring_launch(true)
	var hw_to: Vector3 = hw_t - df.player.position
	hw_to.y = 0.0
	check(df.player.launch_t > 0.9 and df.player.launch_dir.dot(hw_to.normalized()) > 0.95 and df.player.launch_speed >= DfPlane.BOOST_STAGE_SPEED[3] - 0.1, "clearing a highway launches you toward its zone at top speed")
	df.rings.spawn(df.player.position, df.player.forward(), "slalom")
	check(df.rings.target == Vector3.INF, "a fixed course (demos, tests) is a plain course")
	df.stop()

	# ---------------- slice 16v: alien hive (zone 1)
	df.start(41)
	df.set_process(false)
	var ah_w: DfWorld = df.world
	var ah_creep := 0
	var ah_land := 0
	for isl in ah_w.islands:
		if DfWorld.zone_of(isl.pos) == DfWorld.ALIEN_ZONE:
			var ah_px := Vector2i(int((isl.pos.x - ah_w.map_origin.x) / DfWorld.MAP_M), int((isl.pos.z - ah_w.map_origin.y) / DfWorld.MAP_M))
			ah_land += 1
			if ah_w.map_img.get_pixelv(ah_px).b8 == 255:
				ah_creep += 1
	check(ah_land > 0 and ah_creep == ah_land, "alien islands are creep (%d/%d)" % [ah_creep, ah_land])
	var ah_cliffs := 0
	var ah_bad_spire := 0
	for sp in ah_w.spires:
		if sp.get("alien", false):
			ah_cliffs += 1
			if DfWorld.zone_of(sp.pos) != DfWorld.ALIEN_ZONE:
				ah_bad_spire += 1
	check(ah_cliffs >= 6 and ah_bad_spire == 0, "alien cliffs only in the hive (%d)" % ah_cliffs)
	var ah_kinds := {}
	for u in df.ships:
		if u.get("fixed", false):
			ah_kinds[u.kind] = int(ah_kinds.get(u.kind, 0)) + 1
	check(ah_kinds.has("gatling") and ah_kinds.has("cannon") and ah_kinds.has("hydra"), "the hive has gatlings, cannons and hydras %s" % str(ah_kinds))
	check(df._ships_alive() == 0, "ground units never block a wave clear")
	# each kind fires at you in range, not out of range
	df.state = "wave"
	df.enemies.clear()
	for ah_kind in ["gatling", "cannon", "hydra"]:
		var ah_u: Dictionary = {}
		for u in df.ships:
			if u.get("kind", "") == ah_kind:
				ah_u = u
				break
		df.projectiles.clear()
		df.player.position = ah_u.pos + Vector3(0, 120, 300)
		ah_u.cd = 0.0
		df._ground_unit_step(ah_u, 1.0 / 30.0)
		var ah_n_near: int = df.projectiles.size()
		df.projectiles.clear()
		df.player.position = ah_u.pos + Vector3(0, 120, 2400)
		ah_u.cd = 0.0
		df._ground_unit_step(ah_u, 1.0 / 30.0)
		check(ah_n_near >= 1 and df.projectiles.size() == 0, "%s fires in range (%d), not at 2.4 km" % [ah_kind, ah_n_near])
		var ah_score: float = df.score
		df._damage_ship(ah_u, 999.0)
		check(not ah_u.alive and df.score > ah_score, "%s can be destroyed for points" % ah_kind)
	# swarms: a wave started in the hive brings drones in packs; a drone ram hurts a little
	df.demo = ""                      # an earlier test left a demo name set
	df.player.position = DfWorld.wk(Vector3(2600, 150, -400))
	df.enemies.clear()
	df.wave = 2
	df._next_wave()
	var ah_drones := 0
	for e2 in df.enemies:
		if e2.kind == "drone":
			ah_drones += 1
	check(ah_drones >= df.SWARM_SIZE, "a hive wave brings a swarm (%d drones)" % ah_drones)
	df.stop()

	# ---------------- slice 16w: the hive QUEEN
	df.start(51)
	df.set_process(false)
	df.demo = ""
	df.state = "wave"
	df.enemies.clear()
	var qm: Dictionary = df.world.mound
	check(DfWorld.zone_of(qm.pos) == DfWorld.ALIEN_ZONE and df.world.ground_y(qm.pos) > 50.0, "the hatch mound stands in the hive")
	df.player.position = qm.pos + Vector3(0, 250, 1500)
	df.sim_step(1.0 / 30.0)
	check(df.queen == null, "no Queen before the trigger")
	df.hive_kills = df.QUEEN_TRIGGER_KILLS
	df.sim_step(1.0 / 30.0)
	check(df.queen != null and df.enemies.has(df.queen), "destroying %d hive units hatches the Queen" % df.QUEEN_TRIGGER_KILLS)
	for k in int((df.QUEEN_RISE + 0.5) * 30.0):
		df._queen_step(df.queen, 1.0 / 30.0)
	check(absf(df.queen.position.y - df.QUEEN_ALT) <= df.QUEEN_BOB + 1.0, "she rises to her hover height (%.0f m)" % df.queen.position.y)
	# dormant until she spots you; then spin forward; charging = the other way + pellets
	df.player.position = df.world.mound.pos + Vector3(0, 250, 2500)
	var q_ang0: float = df.queen_st.ang
	for k in 30:
		df._queen_step(df.queen, 1.0 / 30.0)
	check(df.queen_st.phase == "dormant" and float(df.queen_st.ang) == q_ang0, "she is dormant when you are far (2.5 km)")
	df.player.position = df.world.mound.pos + Vector3(0, 250, 900)
	df._queen_step(df.queen, 1.0 / 30.0)
	check(df.queen_st.phase == "rest", "she spots you at 900 m")
	var q_a1: float = df.queen_st.ang
	for k in 30:
		df._queen_step(df.queen, 1.0 / 30.0)
	check(float(df.queen_st.ang) > q_a1, "then she spins (forward)")
	df.state = "wave"
	df.projectiles.clear()
	df.queen_st.phase = "charge"
	df.queen_st.phase_t = 0.0
	var q_a2: float = df.queen_st.ang
	for k in 30:
		df._queen_step(df.queen, 1.0 / 30.0)
	var q_pel := 0
	for pr in df.projectiles:
		if pr.kind == "pellet":
			q_pel += 1
	check(float(df.queen_st.ang) < q_a2 and q_pel >= 5, "charging: she spins the other way and flings pellets (%d in 1 s)" % q_pel)
	# a pellet on the player hurts; a roll dodges it
	df.player.shield = 0.0
	df.player.hp = df.player.max_hp
	df.projectiles = [{"p": df.player.position + Vector3(0, 0, -6), "v": Vector3(0, 0, 400), "life": 1.0, "kind": "pellet", "dmg": df.PELLET_DMG, "spin": 0.0}]
	df._projectiles_step(1.0 / 30.0)
	check(df.player.hp < df.player.max_hp, "a pellet hits")
	# the beams: a 70 m wide, 56 m tall slab, 2.2 km long
	var q_m: Array = df.queen_mouths()[0]
	var q_side := Vector3(-q_m[1].z, 0.0, q_m[1].x)
	var q_in: Vector3 = q_m[0] + q_m[1] * 1800.0 + q_side * 30.0 + Vector3.UP * 20.0
	check(df._queen_beam_hits(q_in, 0.0), "a beam is massive: hit 1.8 km out, 30 m to the side, 20 m up")
	check(not df._queen_beam_hits(q_m[0] + q_m[1] * 500.0 + Vector3.UP * 45.0, 7.0), "a beam misses 45 m above its centre (dodge by height)")
	# a firing beam that holds the player loses hull over time
	df.state = "wave"                 # the sim steps above may have moved the wave on
	df.queen_st.phase = "fire"
	df.queen_st.phase_t = 0.0
	df.player.shield = 0.0
	var q_hp: float = df.player.hp
	for k in 15:
		df.player.position = df.queen_mouths()[0][0] + df.queen_mouths()[0][1] * 300.0
		df._queen_step(df.queen, 1.0 / 30.0)
	check(df.player.hp < q_hp, "her beam burns the hull (%.0f -> %.0f)" % [q_hp, df.player.hp])
	# the laser is not a one-shot on her; enough damage kills her for the big score
	df.player.hp = df.player.max_hp
	var q_hp0: float = df.queen.hp
	df.queen.damage(df.LASER_BOSS_DMG)
	check(df.queen.alive and df.queen.hp < q_hp0, "one laser hurts her but does not kill her")
	var q_score: float = df.score
	df.queen.damage(9999.0)
	df._kill_enemy(df.queen, "player")
	check(df.queen_done and df.queen == null and df.score >= q_score + df.QUEEN_SCORE, "QUEEN DOWN pays %d" % int(df.QUEEN_SCORE))
	df.sim_step(1.0 / 30.0)
	check(df.queen == null, "she hatches only once per match")
	# T: "replace bomb button with spin": SPIN = barrel roll; no BOMB touch button
	var sp_bc: Dictionary = df.controls.button_centers()
	check(sp_bc.has("spin") and not sp_bc.has("bomb") and df.controls._role_at(sp_bc.spin) == "spin", "the SPIN button replaces BOMB")
	df.player.roll_t = 0.0
	df.player.roll_cd = 0.0
	df.controls.roll_queued = true
	df._read_inputs()
	df.player.step(1.0 / 30.0)
	check(df.player.rolling(), "a SPIN tap starts a barrel roll")
	# hive kamikazes wear the alien skin
	df.player.position = DfWorld.wk(Vector3(2600, 150, -400))
	df.enemies.clear()
	df.wave = 3
	df._next_wave()
	var q_skin := 0
	for e4 in df.enemies:
		if e4.kind == "kamikaze" and e4.skin == "akami":
			q_skin += 1
	check(q_skin > 0, "hive kamikazes are alien (%d)" % q_skin)
	df.stop()

	# ---------------- T's mute pilot + katana laser meter
	df.start(61)
	df.set_process(false)
	df.state = "wave"
	check(df.pilot_state().state == "idle" and df.pilot_state().hurt == 0, "pilot: idle and unhurt at the start")
	Game.radio_say("test line")
	check(df.pilot_state().state == "ear", "pilot: glove to his ear when the radio comes in")
	df._pilot_ear_t = 0.0
	df.player.shield = 0.0
	df._hit_player(5.0, false, df.player.position + df.player.right() * 50.0)
	check(df.pilot_state().state == "look_r", "pilot: looks toward a hit from the right")
	df._pilot_hit_t = 0.0
	df._takedown("KO!", 0.0)
	check(df.pilot_state().state == "grin", "pilot: grins on a kill")
	df._pilot_kill_t = 0.0
	df.player.hp = 20.0
	check(df.pilot_state().hurt == 3, "pilot: badly hurt face at low hull")
	df.player.hp = df.player.max_hp
	for pk in ["idle", "look_l", "grin", "ear", "shock", "ko"]:
		var pim := DfPilotPortrait.placeholder(pk, 2)
		check(pim.get_width() == DfPilotPortrait.W and pim.get_height() == DfPilotPortrait.H, "pilot placeholder %s builds" % pk)
	check(main.pilot_portrait != null and not main.get_node("%Portrait").visible, "the pilot takes the portrait slot")
	check(df.sheath_meter != null and df.sheath_meter.is_inside_tree(), "the katana laser meter still exists (hidden; T: remove it from view)")
	df.laser_charge = 0.5
	df._update_hud(1.0 / 30.0)
	check(absf(df.sheath_meter.charge - 0.5) < 0.01 and not df.sheath_meter.lit, "the blade is half drawn at half charge")
	df.stop()

	# ---------------- slice 16z: SKY ISLES (zone 2)
	df.start(71)
	df.set_process(false)
	var sk: DfWorld = df.world
	var sk_in := 0
	for si2 in sk.sky_islands:
		if DfWorld.zone_of(si2.pos) == DfWorld.SKY_ZONE:
			sk_in += 1
	check(sk.sky_islands.size() >= 6 and sk_in == sk.sky_islands.size(), "floating islands in the sky isles (%d)" % sk.sky_islands.size())
	var sk_i: Dictionary = sk.sky_islands[0]
	check(sk.sky_hit(sk_i.pos - Vector3.UP * 5.0), "flying into an island's rock crashes")
	check(not sk.sky_hit(sk_i.pos - Vector3.UP * (float(sk_i.depth) + 15.0)), "flying under an island is free")
	check(not sk.sky_hit(sk_i.pos + Vector3.UP * 10.0), "flying over an island is free")
	check(sk.bridges.size() >= 1 and not sk.portal_isle.is_empty() and sk.lanterns.size() == 6, "bridges, a portal island with its pool, 6 lanterns")
	var sk_sn: Dictionary = {}
	for u2 in df.ships:
		if u2.get("kind", "") == "sniper":
			sk_sn = u2
	check(not sk_sn.is_empty(), "sniper towers stand on the sky isles")
	df.state = "wave"
	df.projectiles.clear()
	df.player.position = sk_sn.pos + Vector3(0, 60, 900)
	sk_sn.cd = 0.0
	df._ground_unit_step(sk_sn, 1.0 / 30.0)
	check(df.projectiles.is_empty() and float(sk_sn.aim) > 0.0, "a sniper aims first (red sight line), no shot yet")
	for k in int(df.SNIPER_AIM * 30.0) + 2:
		df._ground_unit_step(sk_sn, 1.0 / 30.0)
	check(df.projectiles.size() == 1 and df.projectiles[0].dmg == df.SNIPER_DMG, "then one heavy bolt")
	df.stop()

	# ---------------- slice 16za: the portal -> the first LINEAR SEGMENT
	df.start(81)
	df.set_process(false)
	df.demo = ""
	df.state = "wave"
	df.enemies.clear()
	# T (2026-11-30): a readable HEX GATE, and the segment is its own 40 s level off the map
	var rl_gc: Vector3 = df.gate_center(DfWorld.SKY_ZONE)
	check(df.gate_open(DfWorld.SKY_ZONE) and rl_gc.y > df.world.portal_isle.pos.y + 30.0, "the hex gate stands over the pool, open")
	df.player.position = df.world.portal_isle.pos + Vector3(0, 8, 0)
	df.sim_step(1.0 / 30.0)
	check(not df.rail_on, "the flat pool alone is not the way in any more")
	df.player.position = rl_gc + Vector3(0, 0, 5)
	df.player.vel = Vector3(0, 0, -60)
	df.sim_step(1.0 / 30.0)
	check(df.rail_on and df.seg != null, "flying through the hex gate starts the segment")
	var rl_secs: float = float(df.rail_total()) / float(df.RAIL_SPEED)
	check(absf(rl_secs - DfSegment.SECONDS) < 1.5, "the segment is a 40 s level (%.1f s)" % rl_secs)
	check(df.player.position.distance_to(DfWorld.center()) > 10000.0 and not DfWorld.inside(df.player.position, 0.0), "you are teleported off the map (a new area)")
	check(df.seg.arches.is_empty(), "no arches (T: \"im not a fan of the arches\")")
	var rl_rocks_in: bool = df.seg.rocks.size() >= 8
	for rl_rk in df.seg.rocks:
		if rl_rk.pos.distance_to(DfWorld.center()) < 10000.0:
			rl_rocks_in = false
	check(rl_rocks_in, "rocks to dodge sit in the lane (%d)" % df.seg.rocks.size())
	check(df.seg.isles.size() >= 10, "islands pass at the sides (%d)" % df.seg.isles.size())
	# the stick moves you inside the box, not out of it
	df.player.turn = 1.0
	df.player.pitch_in = 1.0
	for k in 90:
		df._rail_move(1.0 / 30.0)
	check(df.rail_off.is_equal_approx(df.RAIL_BOX), "the stick moves you to the edge of the box, no further")
	var rl_s0: float = df.rail_s
	df.player.turn = 0.0
	df.player.pitch_in = 0.0
	df._rail_move(1.0)
	check(absf(df.rail_s - rl_s0 - df.RAIL_SPEED) < 0.5, "the rail runs at a fixed speed")
	# rock costs hull, it does not crash you
	df.player.shield = 0.0
	df.player.hp = df.player.max_hp
	df._rail_hit_cd = 0.0
	df.rail_s = 0.0
	df._rail_hit_cd = 0.0
	var rl_hp0: float = df.player.hp
	df.player.position = df.seg.rocks[0].pos
	if df.seg.hit(df.player.position, 3.0):
		df._hit_player(df.RAIL_ROCK_DMG, false)
	check(df.state == "wave" and df.player.hp < rl_hp0, "rock on the rail costs hull, no crash")
	# enemies spawn ahead; the end pays Marrow and frees you
	df.rail_s = df.RAIL_SPEED * 3.0                  # past the first event of the spawn list
	df._rail_spawn_t = 0.0
	df._rail_tick(1.0 / 30.0)
	check(df.enemies.size() >= 2, "enemies spawn ahead on the rail")
	var rl_m0: int = Game.marrow
	df.rail_s = df.rail_total() + 1.0
	df._rail_tick(1.0 / 30.0)
	check(not df.rail_on and Game.marrow >= rl_m0 + df.RAIL_MARROW, "the end of the segment pays Marrow (+%d)" % (Game.marrow - rl_m0))
	check(df.seg == null and df.player.position.distance_to(df.gate_center(DfWorld.SKY_ZONE)) < 300.0, "the end teleports you back out through the gate")
	check(not df.gate_open(DfWorld.SKY_ZONE), "a cleared gate closes (no Marrow farming)")
	check(df.seg_clear_at == df.sim_time, "the clear time is kept (the hex panel square shines green)")
	# T (2026-11-30): "Create a spawn list" - a timed Star Fox script per segment
	df.enemies.clear()
	df._enter_rail()
	var sl_sc: Array = df.seg.script()
	var sl_sorted := sl_sc.size() >= 8
	for sl_i in range(1, sl_sc.size()):
		if float(sl_sc[sl_i][0]) < float(sl_sc[sl_i - 1][0]):
			sl_sorted = false
	check(sl_sorted and float(sl_sc[sl_sc.size() - 1][0]) < DfSegment.SECONDS - 3.0, "the spawn list is in time order and ends before the exit (%d events)" % sl_sc.size())
	var sl_rng := RandomNumberGenerator.new()
	var sl_wall: Array = df.seg.formation([0.0, "wall", "drone", 20, ""], 500.0, df.RAIL_BOX, sl_rng)
	var sl_held := 0
	for sl_f in sl_wall:
		if sl_f[3]:
			sl_held += 1
	check(sl_wall.size() == 16 and sl_held == 16, "the fence holds 16 drones with a 2 x 2 gap")
	var sl_tail: Array = df.seg.formation([0.0, "tail", "kamikaze", 2, ""], 1000.0, df.RAIL_BOX, sl_rng)
	var sl_fr: Array = df.seg.frame_at(1000.0)
	check((sl_tail[0][1] - sl_fr[0]).dot(sl_fr[1]) < 0.0, "a tail group starts behind you")
	var sl_line: Array = df.seg.formation([0.0, "line", "drone", 5, ""], 1000.0, df.RAIL_BOX, sl_rng)
	var sl_fr2: Array = df.seg.frame_at(1000.0 + DfSegment.AHEAD)
	var sl_in := true
	for sl_l in sl_line:
		if absf((sl_l[1] - sl_fr2[0]).dot(sl_fr2[2])) > df.RAIL_BOX.x + 1.0:
			sl_in = false
	check(sl_in, "a line spans the lane, ahead of you")
	var sl_k0: int = df.kills
	while df.rail_on and df.rail_s < df.rail_total() - 10.0:
		df.rail_s = minf(df.rail_s + df.RAIL_SPEED * 0.25, df.rail_total() - 5.0)
		df._rail_tick(0.25)
	check(df.seg_spawned == df.seg.script_total(), "the whole list spawns (%d of %d)" % [df.seg_spawned, df.seg.script_total()])
	df.kills = sl_k0 + df.seg_spawned
	df.rail_s = df.rail_total() + 1.0
	df._rail_tick(0.1)
	check(not df.rail_on and df.rail_result.contains("PERFECT") and df.rail_result.contains("/%d DOWN" % df.seg_spawned), "every enemy down = PERFECT + the tally (%s)" % df.rail_result)
	# T (2026-11-30): "things circling behind and hovering they should reset like starfox"
	df._enter_rail()
	df.enemies.clear()
	df.rail_s = 600.0
	df._seg_spawn([0.0, "v", "fighter", 3, ""])
	df._seg_spawn([0.0, "line", "drone", 5, ""])
	df._seg_spawn([0.0, "tail", "kamikaze", 2, ""])
	df._seg_spawn([0.0, "pincer", "fighter", 4, ""])
	var sf_n0: int = df.enemies.size()
	var sf_behind := false
	var sf_tail_ahead := false
	var sf_held := false
	var sf_ai := false
	for sf_i in 30 * 14:
		df.rail_s += df.RAIL_SPEED / 30.0
		df._enemies_step(1.0 / 30.0)
		for sf_e in df.enemies:
			var sf_rel: float = float(sf_e.get_meta2("rs", 0.0)) - df.rail_s
			if sf_rel < -df.SEG_PASSED - 1.0 and sf_e.get_meta2("mode", "") != "tail":
				sf_behind = true
			if sf_e.kind == "kamikaze" and sf_rel > 100.0:
				sf_tail_ahead = true
			if sf_e.get_meta2("held", false):
				sf_held = true
			if not sf_e.has_meta2("rs"):
				sf_ai = true
	check(sf_n0 == 14 and df.enemies.is_empty() and not sf_ai, "Star Fox paths: every segment enemy leaves the level by itself (%d spawned, %d left after 14 s)" % [sf_n0, df.enemies.size()])
	check(not sf_behind, "nothing circles behind you: gone once it is past")
	check(sf_tail_ahead, "a tail group overtakes you, then comes at you")
	check(sf_held, "fighters hold station ahead of you, then peel off")
	df.rail_s = df.rail_total() + 1.0
	df._rail_tick(0.1)
	df.card_offer = []
	# T's SPARKLING GREEN CARDS (2026-11-30): "Cards in 1.0" + "yes portal reward"
	var cd_rng := RandomNumberGenerator.new()
	cd_rng.seed = 5
	var cd_off: Array = DfCards.offer({}, 2, cd_rng)
	check(cd_off.size() == 2 and DfCards.slot_of(cd_off[0]) != DfCards.slot_of(cd_off[1]), "a card offer: 2 cards from different slots")
	var cd_off3: Array = DfCards.offer({"GUN": "gatling"}, 3, cd_rng)
	check(cd_off3.size() == 3 and not cd_off3.has("gatling"), "a PERFECT offer: 3 cards, none you hold")
	df.cards = {}
	df._enter_rail()
	df.rail_s = df.rail_total() + 1.0
	df._rail_tick(0.1)
	check(df.card_offer.size() >= 2, "a cleared portal offers green cards (%d)" % df.card_offer.size())
	var cd_t0: float = df.sim_time
	df._process(1.0 / 30.0)
	check(df.sim_time == cd_t0, "the world waits while you pick a card")
	var cd_id: String = df.card_offer[0]
	df.pick_card(0)
	check(df.has_card(cd_id) and df.card_offer.is_empty(), "a pick holds the card (%s)" % cd_id)
	df.cards = {}
	df.give_card("gatling")
	df.give_card("slug")
	check(df.cards.size() == 1 and df.has_card("slug") and not df.has_card("gatling"), "one card per slot: SLUG replaced GATLING")
	df.give_card("sling")
	df.give_card("flare")
	check(df.has_card("flare") and not df.has_card("sling"), "spin cards never stack (one SPIN slot)")
	# OVERCHARGE
	df.cards = {}
	var cd_ct: float = df.laser_charge_time()
	df.give_card("overcharge")
	check(df.laser_charge_time() < cd_ct * 0.7 and df.boost_cap() == DfCards.OVER_BOOST_CAP, "OVERCHARGE: a faster laser, a 65 boost meter")
	# LANCE
	df.cards = {}
	df.give_card("lance")
	check(df.laser_charge_time() > cd_ct * 1.4, "LANCE charges slower")
	df.enemies.clear()
	for cd_k in 3:
		var cd_e := DfPlane.new()
		cd_e.setup("fighter", df.visor_pos() + df.player.forward() * (200.0 + 150.0 * cd_k), 0.0)
		df.enemies.append(cd_e)
	var cd_kills: int = df.kills
	df._fire_lance()
	df._lance_step()
	check(df.kills - cd_kills == 3 and df.lance_t > 0.0, "LANCE: one shot downs 3 jets in a line (%d)" % (df.kills - cd_kills))
	# SWARM ROCKETS
	df.cards = {}
	df.give_card("rockets")
	df.enemies.clear()
	df.projectiles.clear()
	for cd_j in 3:
		var cd_e2 := DfPlane.new()
		cd_e2.setup("fighter", df.visor_pos() + df.player.forward() * 320.0 + df.player.right() * (cd_j - 1) * 70.0, 0.0)
		df.enemies.append(cd_e2)
	df.laser_target = df._find_laser_target()
	cd_kills = df.kills
	df.fire_laser()
	var cd_r := 0
	for cd_p in df.projectiles:
		if cd_p.kind == "rocket":
			cd_r += 1
	for cd_i in 120:
		df._projectiles_step(1.0 / 30.0)
	check(cd_r == 3 and df.kills - cd_kills == 3, "SWARM ROCKETS: the laser fires 3 rockets, they down 3 jets (%d rockets, %d down)" % [cd_r, df.kills - cd_kills])
	# MAG SLUG
	df.cards = {}
	df.give_card("slug")
	df.enemies.clear()
	df.projectiles.clear()
	var cd_s := DfPlane.new()
	cd_s.setup("fighter", df.player.position + df.player.forward() * 150.0, 0.0)
	df.enemies.append(cd_s)
	df._fire_player({"pos": cd_s.position, "vel": Vector3.ZERO})
	var cd_mag := 0
	for cd_i2 in 30:
		df._projectiles_step(1.0 / 30.0)
		for cd_p2 in df.projectiles:
			if cd_p2.kind == "mag":
				cd_mag = maxi(cd_mag, 1)
	check(cd_mag > 0 and not cd_s.alive, "MAG SLUG: the slug bursts into magnet pellets and downs the jet")
	# BURST GATLING: bursts, then it cools
	df.cards = {}
	df.give_card("gatling")
	df.enemies.clear()
	df.projectiles.clear()
	var cd_g := DfPlane.new()
	cd_g.setup("drone", df.player.position + df.player.forward() * 200.0, 0.0)
	cd_g.hp = 1e9
	df.enemies.append(cd_g)
	df._fire_cd = 0.0
	var cd_shots := 0
	var cd_cooled := false
	for cd_i3 in 33:
		var cd_n0: int = df.projectiles.size()
		df._guns_step(1.0 / 30.0)
		cd_shots += df.projectiles.size() - cd_n0
		if df._gat_cool > 0.0:
			cd_cooled = true
	check(cd_shots >= 18 and cd_cooled, "BURST GATLING: a fast burst (%d rounds in 1.1 s), then it cools" % cd_shots)
	df.projectiles.clear()
	# SLINGSHOT + FLARES
	df.cards = {}
	df.give_card("sling")
	df.player.drift_boost_t = 0.0
	df._on_spin()
	check(df.player.drift_boost_t > 0.0 and df.player.roll_cd == DfCards.SLING_CD, "SLINGSHOT: a spin gives a short boost (longer spin cooldown)")
	df.cards = {}
	df.give_card("flare")
	df.enemies.clear()
	var cd_f := DfPlane.new()
	cd_f.setup("fighter", df.player.position + df.player.forward() * 300.0, 0.0)
	var cd_a := DfPlane.new()
	cd_a.setup("kamikaze", df.player.position + df.player.forward() * 300.0, 0.0)
	cd_a.skin = "akami"
	df._on_spin()
	check(df._enemy_target(cd_f) != df.player and df._enemy_target(cd_a) == df.player, "FLARES: jets chase the flares, aliens do not")
	df.flare_t = 0.0
	check(df._enemy_target(cd_f) == df.player, "the flares burn out: they find you again")
	df.start(3)
	check(df.cards.is_empty() and df.card_offer.is_empty(), "cards last one run (a new match clears them)")
	# T (2026-12-01): "lots of issues with the instance after warping back bosses bug out"
	df.start(6)
	df.state = "wave"
	df._spawn_boss()
	var in_boss: DfPlane = df.boss
	var in_hp: float = in_boss.hp
	var in_n: int = df.enemies.size()
	df.state = "break"
	df._timer = 0.2
	var in_wave: int = df.wave
	df._enter_rail(DfWorld.SKY_ZONE)
	check(not df.enemies.has(in_boss) and df._world_enemies.has(in_boss), "in a segment the open world waits: the boss is put aside, not wiped")
	for in_i in 60:
		df.sim_step(1.0 / 30.0)
	check(df.wave == in_wave and df._timer > 0.0, "the world's wave timer pauses inside a segment (no wave spawns into it)")
	df.rail_s = df.rail_total() + 1.0
	df._rail_tick(0.1)
	df.card_offer = []
	check(not df.rail_on and df.enemies.has(in_boss) and df.boss == in_boss and in_boss.alive and in_boss.hp == in_hp and df.enemies.size() >= in_n, "warped back: the boss is there as it was (and can be hit)")
	# T (2026-12-01): "We need to smooth the motion and camera totally" + "Maybe a locked framerate?"
	df.start(7)
	df.state = "wave"
	df.card_offer = []
	df._replay_at = -1.0
	df._tick_acc = 0.0
	var ck_t0: float = df.sim_time
	df._process(0.2)
	check(df.render_due and absf(df.sim_time - ck_t0 - df.MAX_TICKS / float(df.tick_hz)) < 0.001 and df._tick_acc < 1.0 / df.tick_hz, "a 0.2 s stall runs at most %d fixed ticks and drops the rest (no catch-up spiral)" % df.MAX_TICKS)
	var ck_t1: float = df.sim_time
	df._process(0.004)
	check(not df.render_due and df.sim_time == ck_t1, "a frame shorter than a tick runs no tick and does not redraw")
	df._tick_acc = 0.0
	Engine.time_scale = 0.3
	var ck_t2: float = df.sim_time
	df._process(0.3 / df.tick_hz)
	check(df.render_due and absf(df.sim_time - ck_t2 - 0.3 / df.tick_hz) < 0.0005, "slow-mo: ticks keep the real rate, each one shorter")
	Engine.time_scale = 1.0
	# 1.0 ITEM 4: THE RAINBOW GATE
	df.start(4)
	df.state = "wave"
	var rb_c: Vector3 = df.rainbow_center()
	check(Vector2(rb_c.x - DfWorld.center().x, rb_c.z - DfWorld.center().z).length() < 1.0 and rb_c.y - df.world.ground_y(rb_c) > 120.0 and not df.world.sky_hit(rb_c, df.RAINBOW_R), "the rainbow gate stands in the middle of the diamond, high and clear")
	check(not df.rainbow_open() and df.rainbow_locks().count(true) == 0, "a run starts with it SEALED, 0/8 lamps")
	df.bases_down = [0, 2]
	df.portals_done = [1]
	var rb_l: Array = df.rainbow_locks()
	check(rb_l.count(true) == 3 and rb_l[0] and rb_l[2] and rb_l[5], "its lamps show the run: 2 bases + 1 portal = 3 lit (%s)" % str(rb_l))
	df.player.position = rb_c
	df.sim_step(1.0 / 30.0)
	check(not df.rainbow_entered, "sealed: flying at it does nothing")
	df.bases_down = [0, 1, 2]
	df.portals_done = [0, 1, 2, 3]
	df._take_base(3)
	check(df.rainbow_open() and df.rainbow_open_at >= 0.0, "the 8th lamp opens it")
	df.player.position = rb_c + Vector3(0, 0, 2)
	df.sim_step(1.0 / 30.0)
	check(df.rainbow_entered and df._white_flash > 0.5, "open: fly through it (a white flash)")
	df.start(5)
	check(not df.rainbow_open() and not df.rainbow_entered and df.rainbow_open_at < 0.0, "a new match seals it again")
	# 1.0 ITEM 5: THE WARP TUNNEL (T: "hard section is a fast warp tunnel" + "game speed should be way faster")
	df.state = "wave"
	df.bases_down = [0, 1, 2, 3]
	df.portals_done = [0, 1, 2, 3]
	df._check_gate()
	df.player.position = df.rainbow_center() + Vector3(0, 0, 2)
	df.sim_step(1.0 / 30.0)
	check(df.rail_on and df.seg != null and df.seg.zone == DfSegment.WARP and df.rail_speed() > df.RAIL_SPEED * 2.5, "through the rainbow: the WARP TUNNEL, at %.0f m/s" % df.rail_speed())
	var wt_g: Dictionary = df.seg.wgates[0]
	var wt_fr: Array = df.seg.frame_at(float(wt_g.s))
	var wt_ga: float = df.seg.gate_gap_angle(wt_g)
	var wt_in: Vector3 = (wt_fr[0] as Vector3) + (wt_fr[2] as Vector3) * cos(wt_ga) * 50.0 + Vector3.UP * sin(wt_ga) * 50.0
	var wt_out: Vector3 = (wt_fr[0] as Vector3) + (wt_fr[2] as Vector3) * cos(wt_ga + PI) * 50.0 + Vector3.UP * sin(wt_ga + PI) * 50.0
	check(df.seg.wgates.size() >= 5 and not df.seg.hit(wt_in) and df.seg.hit(wt_out) and df.seg.hit(wt_fr[0]), "warp gates: solid but for the gap in the outer ring (the centre is solid too)")
	check(float(df.seg.wgates[df.seg.wgates.size() - 1].gap) < float(wt_g.gap) and absf(float(df.seg.wgates[df.seg.wgates.size() - 1].spin)) > absf(float(wt_g.spin)), "the gaps narrow and spin faster further in")
	# WARP v2 (T: "this is really flat and boring"): the track BENDS, the camera BANKS, blurs swirl close by
	var wb_dev := 0.0
	var wb_k := 0.0
	while wb_k < df.seg.total():
		wb_dev = maxf(wb_dev, absf(df.seg.point(wb_k).x - df.seg.point(0.0).x))
		wb_k += 100.0
	check(wb_dev > 300.0, "the warp track bends (%.0f m off its start line)" % wb_dev)
	var wb_bad := 0
	for wb_b in df.seg.blurs:
		if float(wb_b.rad) > DfSegment.WARP_R and sin(float(wb_b.ang)) < -0.15:
			wb_bad += 1
	check(df.seg.blurs.size() > 200 and wb_bad == 0, "near blurs: %d, none hidden under the floor" % df.seg.blurs.size())
	var wb_s0: float = df.rail_s
	var wb_best := 0.0
	for wb_i in 240:                              # 8 s of the bent track: the camera leans into the bends
		df.rail_s = wb_s0 + wb_i * 45.0
		df._update_camera(1.0 / 30.0)
		wb_best = maxf(wb_best, absf(df._warp_bank))
	df.rail_s = wb_s0
	check(wb_best > 0.15, "the warp camera banks into the bends (max %.2f rad)" % wb_best)
	var wt_sc: Array = DfSegment.SCRIPTS[DfSegment.WARP]
	check(float(wt_sc[wt_sc.size() - 1][0]) < 28.0, "the warp's spawn list ends before its exit")
	# THE PRISM CHASE (T: "look at sonic heroes special stages" + "combine with that")
	check(df.seg.orbs.size() >= 40 and df.seg.snags.size() >= 5 and df.prism_s - df.rail_s > 600.0, "the warp: orbs, snags, the prism ahead (%d orbs)" % df.seg.orbs.size())
	var pc_v0: float = df.rail_speed()
	df.warp_gauge = 1.0
	df.player.boost_in = true
	df._warp_tick(0.0)
	check(df.dash_on and df.rail_speed() > pc_v0 * 1.5, "BOOST dashes on the gauge (%.0f -> %.0f m/s)" % [pc_v0, df.rail_speed()])
	df.player.boost_in = false
	df.dash_on = false
	df.warp_gauge = 0.0
	var pc_o: Dictionary = {}
	for pc_k in df.seg.orbs:
		if not pc_k.gold:
			pc_o = pc_k
			break
	df.rail_s = float(pc_o.s)
	df.rail_off = Vector2(pc_o.x, pc_o.y)
	df._orb_i = 0
	df.prism_s = df.rail_s + 600.0
	df._warp_tick(0.0)
	check(pc_o.got and df.warp_gauge > 0.04, "a cyan orb fills the warp gauge")
	var pc_sn: Dictionary = df.seg.snags[0]
	df.rail_s = float(pc_sn.s)
	df.rail_off = Vector2(pc_sn.x, pc_sn.y)
	df._snag_i = 0
	df.prism_s = df.rail_s + 600.0
	df._warp_tick(0.0)
	check(df.snag_t > 0.0 and df.rail_speed() < pc_v0, "a snag slows you")
	df.snag_t = 0.0
	df.prism_s = df.rail_s + 600.0
	df.rail_s = df.rail_total() + 1.0
	df._rail_tick(0.1)
	check(not df.rail_on and not df.hard_done and not df.rainbow_entered and df.rainbow_open(), "the tunnel ends first: the prism got away; the rainbow stays open (try again)")
	df.player.position = df.rainbow_center() + Vector3(0, 0, 2)
	df.sim_step(1.0 / 30.0)
	df.prism_s = df.rail_s + 10.0
	df._warp_tick(1.0 / 30.0)
	check(df.rail_on and df.prism_out_t >= 0.0 and df.prism_won and df.enemies.is_empty(), "catch: the prism's catch sequence starts (still in the tube)")
	var po_r0: float = df.prism_out_local().length()
	var po_w0: float = df.prism_out_spin
	for po_i in 12:
		df._rail_tick(1.0 / 30.0)
	var po_w1: float = df.prism_out_spin - po_w0
	for po_i2 in 30:
		df._rail_tick(1.0 / 30.0)
	var po_mid_sparks: int = df.prism_sparks.size()
	var po_w2a: float = df.prism_out_spin
	df._rail_tick(1.0 / 30.0)
	var po_w2: float = df.prism_out_spin - po_w2a
	check(po_w2 > po_w1 / 12.0 * 2.0 and po_mid_sparks > 5, "it orbits you faster and faster, shedding sparkles (%d)" % po_mid_sparks)
	for po_i3 in 24:
		df._rail_tick(1.0 / 30.0)
	check(df.prism_out_scale() < 0.05 and df.prism_out_local().length() < po_r0, "it shrinks to nothing as the orbit closes in")
	for po_i4 in 40:
		if df.rail_on:
			df._rail_tick(1.0 / 30.0)
	check(not df.rail_on and df.hard_done and df.card_offer.is_empty() and df.player.position.distance_to(df.rainbow_center()) < 400.0, "catch the prism: the hard section done, back at the rainbow gate, no card")
	df.start(5)                                        # fresh gates for the tests below
	# PORTALS IN EVERY ZONE (2026-12-01, T: "go portals" + "a city one and a cave one for sure" + "and a space one")
	var pz_pts: Dictionary = df.gate_points()
	var pz_ok := pz_pts.size() == 4
	for pz_z in pz_pts:
		var pz_p: Vector3 = pz_pts[pz_z]
		if DfWorld.zone_of(pz_p) != pz_z or pz_p.y - df.world.ground_y(pz_p) < 40.0 or df.world.sky_hit(pz_p, 10.0) or not df.gate_open(pz_z):
			pz_ok = false
	check(pz_ok, "a hex gate in each of the 4 zones: in its zone, over the ground, open")
	var pz_names := {}
	df.state = "wave"
	for pz_z2 in [0, 1, 3]:
		df.player.position = df.gate_center(pz_z2) + Vector3(0, 0, 3)
		df.player.vel = Vector3.FORWARD * 100.0
		df.sim_step(1.0 / 30.0)
		pz_names[pz_z2] = df.seg.theme.name if df.rail_on and df.seg != null and df.seg.zone == pz_z2 else "?"
		df.rail_s = df.rail_total() + 1.0
		df._rail_tick(0.1)
		df.card_offer = []
		check(not df.rail_on and df.portals_done.has(pz_z2) and not df.gate_open(pz_z2) and df.player.position.distance_to(df.gate_center(pz_z2)) < 300.0,
			"zone %d's gate: in, through %s, back out of the same gate, cleared" % [pz_z2, pz_names[pz_z2]])
	check(pz_names.get(0) == "LAVA TUBES" and pz_names.get(1) == "DEEP SPACE" and pz_names.get(3) == "SKYLINE", "cave / space / city by zone (%s)" % str(pz_names))
	var pz_sc_ok := true
	for pz_z3 in [0, 1, 2, 3]:
		var pz_sc: Array = DfSegment.SCRIPTS[pz_z3]
		var pz_end := (DfSegment.CAVE_LANE_S if pz_z3 == 0 else DfSegment.SECONDS) - 2.0
		for pz_i in pz_sc.size():
			if float(pz_sc[pz_i][0]) > pz_end or (pz_i > 0 and float(pz_sc[pz_i][0]) < float(pz_sc[pz_i - 1][0])):
				pz_sc_ok = false
	check(pz_sc_ok, "every spawn list is in time order and ends before its lane does (the cave: before the drill room)")
	# CAVE: stalactites drop as you come (a shake first)
	var cv := DfSegment.new()
	cv.build(0, DfWorld.center(), df.RAIL_SPEED, df.RAIL_BOX, 7)
	var cv_len: float = df.RAIL_SPEED * (DfSegment.CAVE_LANE_S + DfSegment.ROOM_SPEED_K * DfSegment.FINALE_S)
	check(cv.finale and cv.drops.size() >= 4 and absf(cv.total() - cv_len) < cv_len * 0.03, "LAVA TUBES: droppers in a straight tunnel, then the slower drill room (%d drops)" % cv.drops.size())
	var cv_straight := true
	for cv_q in range(0, int(cv.lens.bsearch(cv.lane_len))):
		if absf(cv.pts[cv_q].x - cv.tunnel_c.x) > 0.5 or absf(cv.pts[cv_q].y - cv.tunnel_c.y) > 0.5:
			cv_straight = false
	check(cv_straight and DfSegment.HEX_A > df.RAIL_BOX.x * 0.866 + df.RAIL_BOX.y * 0.5, "the hex tunnel is straight, and tight but round the whole move box")
	var cv_d: Dictionary = cv.drops[0]
	var cv_s := float(cv_d.s) - DfSegment.DROP_WAKE + 10.0
	cv.tick(cv_s / df.RAIL_SPEED, cv_s, 0.1)
	var cv_tell: bool = cv_d.state == "tell"
	for cv_i in 40:
		cv.tick(cv_s / df.RAIL_SPEED, cv_s, 0.05)
	var cv_tip: Vector3 = cv.drop_tip(cv_d)
	check(cv_tell and cv_d.state == "fall" and cv_tip.y < float(cv_d.pos.y) - 5.0 and cv.hit(cv_tip + Vector3.UP * 10.0), "a stalactite shakes, then falls, and hits")
	# the drill room: the shell comes off as you circle; the end bursts it and sends you back unharmed
	check(cv.shell_left(cv.lane_len - 1.0) == 1.0 and cv.shell_left((cv.lane_len + cv.total()) * 0.5) < 0.7 and cv.shell_left(cv.total()) == 0.0, "the sun's shell comes off as you circle")
	var cv_ring := true
	for cv_k in range(int(cv.lens.bsearch(cv.lane_len)) + 2, cv.pts.size()):
		if absf(Vector2(cv.pts[cv_k].x - cv.room_c.x, cv.pts[cv_k].z - cv.room_c.z).length() - DfSegment.ROOM_R) > 3.0:
			cv_ring = false
	check(cv_ring, "the drill room is one circle round the sun")
	df.portals_done.clear()
	df._enter_rail(0)
	df.player.hp = df.player.max_hp
	df.player.shield = 0.0
	var cv_hp: float = df.player.hp
	df._white_flash = 0.0
	df.rail_s = df.rail_total() + 1.0
	df._rail_tick(0.1)
	df.card_offer = []
	check(not df.rail_on and df._white_flash > 1.0 and df.player.hp == cv_hp and df.portals_done.has(0), "the rock bursts: a white flash, you are back, unharmed")
	# T: "its slower sequence and enemies hover and attack you in packs"
	df.portals_done.clear()
	df._enter_rail(0)
	df.rail_s = df.seg.lane_len - 1.0
	var pk_v0: float = df.rail_speed()
	df.rail_s = df.seg.lane_len + 1.0
	check(df.rail_speed() < pk_v0 * 0.8, "the drill room is slower (%.0f -> %.0f m/s)" % [pk_v0, df.rail_speed()])
	df.enemies.clear()
	var pk_held := false
	var pk_seen := 0
	for pk_i in 30 * 12:
		df.rail_s += df.rail_speed() / 30.0
		df._rail_tick(1.0 / 30.0)
		df._enemies_step(1.0 / 30.0)
		pk_seen = maxi(pk_seen, df.enemies.size())
		for pk_e in df.enemies:
			if pk_e.get_meta2("pack", false) and pk_e.get_meta2("held", false) and float(pk_e.get_meta2("rs", 0.0)) > df.rail_s:
				pk_held = true
	check(df._pack_next >= 3 and pk_seen >= 3 and pk_held, "packs arrive in the room and hover ahead of you (%d packs, up to %d at once)" % [df._pack_next, pk_seen])
	df.rail_s = df.rail_total() + 1.0
	df._rail_tick(0.1)
	df.card_offer = []
	# SPACE: asteroids cross the lane when you get there; alien rammers
	var sp := DfSegment.new()
	sp.build(1, DfWorld.center(), df.RAIL_SPEED, df.RAIL_BOX, 8)
	var sp_rd: Dictionary = sp.roids[0]
	sp.t = float(sp_rd.s) / df.RAIL_SPEED
	var sp_fr: Array = sp.frame_at(float(sp_rd.s))
	var sp_at: Vector3 = sp.roid_pos(sp_rd, df.RAIL_SPEED)
	var sp_off: float = (sp_at - sp_fr[0]).dot(sp_fr[2])
	sp.t += 3.0
	var sp_moved: float = sp.roid_pos(sp_rd, df.RAIL_SPEED).distance_to(sp_at)
	check(sp.roids.size() >= 8 and absf(sp_off - float(sp_rd.x)) < 1.0 and sp_moved > 100.0, "DEEP SPACE: asteroids drift across the lane, through their spot as you arrive")
	df._enter_rail(1)
	df.enemies.clear()
	df._seg_spawn([0.0, "line", "kamikaze", 3, ""])
	check(df.enemies.size() == 3 and df.enemies[0].skin == "akami" and df.is_alien(df.enemies[0]), "DEEP SPACE rammers are aliens (flares do not fool them)")
	df.enemies.clear()
	df.rail_s = df.rail_total() + 1.0
	df._rail_tick(0.1)
	df.card_offer = []
	# CITY: sky bridges high / low, always a way past
	var ct := DfSegment.new()
	ct.build(3, DfWorld.center(), df.RAIL_SPEED, df.RAIL_BOX, 9)
	var ct_ok := ct.bridges.size() >= 5 and ct.towers.size() >= 20
	for ct_i in range(1, ct.bridges.size()):
		if signf(float(ct.bridges[ct_i].y)) == signf(float(ct.bridges[ct_i - 1].y)):
			ct_ok = false
	for ct_b in ct.bridges:
		var ct_free: Vector3 = ct_b.pos + Vector3.UP * (-signf(float(ct_b.y)) * df.RAIL_BOX.y * 0.6 - float(ct_b.y) * 0.0)
		if ct.hit(ct_b.pos) == false or ct.hit(ct_free):
			ct_ok = false
	for ct_t in ct.towers:
		var ct_c: Vector3 = ct_t.pos
		var ct_fr: Array = ct.frame_at(clampf(ct.lens[clampi(ct.lens.bsearch(0.0), 0, ct.lens.size() - 1)], 0.0, ct.total()))
		if absf((ct_c - ct.point(0.0)).dot(ct_t.r)) < df.RAIL_BOX.x + 40.0 and ct_c.distance_to(ct.point(0.0)) < 50.0:
			ct_ok = false
	check(ct_ok, "SKYLINE: sky bridges alternate high / low (a slab you hit, a gap you fly); towers line the avenue")
	# T (2026-11-30): "when you respawn you respawn in the tunnel" + the 3 audit fixes
	df._enter_rail()
	check(df.rail_on, "(in a segment again)")
	var fx_eg: Array = df.seg.exit_gate()
	check(fx_eg[0].distance_to(df.seg.point(df.rail_total())) < 5.0, "an EXIT gate ends the lane")
	df.state = "wave"
	Engine.time_scale = 1.0
	df._takedown("KO!", 0.0)
	check(Engine.time_scale == 1.0, "no kill slow-mo inside a segment (it stretched the 40 s)")
	df._takedown("BOSS!", 0.0, true)
	check(Engine.time_scale == 1.0, "...not even a boss kill inside a segment")
	df._update_enemies_left(0.016)
	check(df.enemies_label.text.begins_with(df.seg.theme.name) and df.enemies_label.text.ends_with("%"), "the counter shows segment progress, not ENEMIES LEFT (%s)" % df.enemies_label.text)
	df.player.hp = 0.0
	df._crash()
	df.stop()
	df.start(82)
	df.set_process(false)
	check(not df.rail_on and df.seg == null and DfWorld.inside(df.player.position, 0.0), "a new match starts in the open sky, not in the tunnel")
	df.stop()

	# ---------------- T's iPhone (2026-11-30): reticles beside their targets + beams
	df.start(151)
	df.set_process(false)
	Game.safe_lr = Vector2(120.0, 0.0)                  # a notch on the left
	df._update_hud(0.016)
	check(df.hud.position.x == 0.0 and df.hud.size.x == df.size.x, "the HUD layer stays on the game view with a notch (markers on their targets)")
	check(df.controls.offset_left == 120.0, "the touch controls move in from the notch")
	Game.safe_lr = Vector2.ZERO
	df._update_hud(0.016)
	var bm_r: DfRender = df.render
	bm_r.set_camera(Vector3(0, 100, 0), Vector3(0, 100, -100), 0.0)
	var bm_list: Array = []
	bm_r._queue_beam(bm_list, "qbeam", Vector3(0, 100, 50), Vector3(0, 100, -2000), 16, 35.0, 28.0, Vector3.RIGHT, false)
	check(bm_list.size() >= 14, "a beam passing through the camera is clipped, not dropped (%d of 16 pieces)" % bm_list.size())
	var bm_side: float = bm_r._beam_extent(Vector3(0, 100, -500), Vector3(0, 0, -1), Vector3.RIGHT, Vector3.UP, 35.0, 28.0)
	check(bm_side >= 28.0 - 0.01, "a slab seen from any side keeps at least its thin half size (%.1f m)" % bm_side)
	var bm_edge: float = bm_r._beam_extent(Vector3(0, 0, -500), Vector3(0, 0, -1), Vector3.RIGHT, Vector3.UP, 35.0, 4.0)
	check(bm_edge >= 4.0 - 0.01, "edge-on, a flat beam never thins below its real height")
	df.stop()

	# ---------------- T's KO combo badge (2026-11-30)
	df.start(141)
	df.set_process(false)
	df.demo = ""
	df.state = "wave"
	var ko_e1 := DfPlane.new()
	ko_e1.setup("fighter", df.player.position + Vector3(0, 0, -300), 0.0)
	df.enemies.append(ko_e1)
	var ko_s0: float = df.score
	df._kill_enemy(ko_e1, "player")
	check(df.ko_combo == 1 and df.ko_badge.count == 1 and df.ko_badge.visible and df.center_msg.text != "KO!", "a KO shows T's badge (x1), not the KO! text")
	for k in 4:
		df.sim_time += 1.0
		var ko_ek := DfPlane.new()
		ko_ek.setup("drone", df.player.position + Vector3(20 * k, 0, -300), 0.0)
		df.enemies.append(ko_ek)
		df._kill_enemy(ko_ek, "player")
	check(df.ko_combo == 5 and df.ko_badge.count == 5, "KOs inside the window chain: x5")
	check(df.score > ko_s0 + 100.0 + 4 * 40.0, "a chain pays a combo bonus")
	var ko_c1: Array = df.ko_badge.tier_colors(1)
	var ko_c5: Array = df.ko_badge.tier_colors(5)
	var ko_c9: Array = df.ko_badge.tier_colors(9)
	check(ko_c1[0] != ko_c5[0] and ko_c5[0] != ko_c9[0] and ko_c1[0] == Color("e23428"), "the colour climbs with the count (x1 = T's red)")
	df.sim_time += df.KO_WINDOW + 0.5
	var ko_e2 := DfPlane.new()
	ko_e2.setup("drone", df.player.position + Vector3(0, 0, -300), 0.0)
	df.enemies.append(ko_e2)
	df._kill_enemy(ko_e2, "player")
	check(df.ko_combo == 1, "a gap longer than the window starts again at x1")
	check(df.ko_window(1) == df.KO_WINDOW and df.ko_window(6) < df.ko_window(2) and df.ko_window(40) == df.KO_WINDOW_MIN, "the window shrinks as the chain grows (%.2f s at x6), to a floor" % df.ko_window(6))
	check(is_equal_approx(df.ko_badge.grow_k(1), 0.6) and df.ko_badge.grow_k(10) == 1.0, "the badge starts at 60% and grows to full at the rainbow tier")
	var ko_ch0: int = df.ko_cheers
	for k in 11:
		df.sim_time += 0.5
		var ko_er := DfPlane.new()
		ko_er.setup("drone", df.player.position + Vector3(10 * k, 0, -300), 0.0)
		df.enemies.append(ko_er)
		df._kill_enemy(ko_er, "player")
	check(df.ko_combo == 12 and df.ko_cheers - ko_ch0 == 3, "the crowd cheers at x10 and on every hit after (%d cheers)" % (df.ko_cheers - ko_ch0))
	df.stop()

	# ---------------- 1.0 item 3: T's SNAKE DRAGON (zone 4)
	df.start(131)
	df.set_process(false)
	df.demo = ""
	df.state = "wave"
	df.enemies.clear()
	check(df.BOSS_BUILT[3], "zone 4 has a boss now")
	df.player.position = df.dragon_lair() + Vector3(0, 300, 3000)
	df.sim_step(1.0 / 30.0)
	check(df.dragon == null, "the dragon sleeps while you are far")
	df.player.position = df.dragon_lair() + Vector3(0, 40, 800)
	df.sim_step(1.0 / 30.0)
	check(df.dragon != null and df.drg != null and df.drg.bands_up() == DfDragon.BANDS, "close to its lair it wakes, 6 bands up")
	for k in 60:
		df.drg.step(1.0 / 30.0, df.player.position + Vector3(0, 500, 0))
	var dr_gap: float = df.drg.band_pos(0).distance_to(df.drg.band_pos(1))
	check(absf(dr_gap - DfDragon.SEG_GAP) < 8.0 and df.drg.head.distance_to(df.drg.band_pos(DfDragon.BANDS - 1)) > DfDragon.SEG_GAP * 4.0, "the bands follow the head's trail (%.0f m apart)" % dr_gap)
	var dr_hp0: float = df.dragon.hp
	df._dragon_take(df.dragon, 50.0, df.drg.band_pos(2))
	check(is_equal_approx(df.dragon.hp, dr_hp0) and float(df.drg.bands[2]) < DfDragon.BAND_HP, "the head is armoured: damage goes to the nearest band")
	for k in DfDragon.BANDS:
		df._dragon_hit_band(k, 9999.0)
	check(df.drg.bands_up() == 0, "all 6 bands shot off")
	df._dragon_take(df.dragon, 50.0, df.drg.head)
	check(df.dragon.hp < dr_hp0, "then the head takes damage")
	# the big green laser: charge -> fire; in its line hurts, out of it does not
	df.drg.laser = "idle"
	df.drg.laser_t = 0.0
	var dr_far: Vector3 = df.drg.head + df.drg.fwd * 600.0
	df.drg.step(0.01, dr_far)
	check(df.drg.laser == "charge", "the laser charges first (a warning)")
	df.drg.laser_t = 0.0
	df.drg.step(0.01, dr_far)
	check(df.drg.laser == "fire", "then fires")
	var dr_in: Vector3 = df.drg.mouth() + df.drg.beam_dir * 500.0
	var dr_out: Vector3 = dr_in + df.drg.beam_dir.cross(Vector3.UP).normalized() * (DfDragon.BEAM_W + 15.0)
	check(df.drg.in_beam(dr_in) and not df.drg.in_beam(dr_out), "in the beam's line hurts, beside it does not")
	df.player.position = dr_in
	df.player.shield = 0.0
	df.player.hp = df.player.max_hp
	df.player.max_hp = 1e6
	df.player.hp = 1e6
	for k in 30:
		df._dragon_step(df.dragon, 1.0 / 30.0)
		df.drg.laser = "fire"
		df.drg.laser_t = 1.0
	check(df.player.hp < 1e6 - DfDragon.BEAM_DPS * 0.7 and df._red_flash <= 1.0, "1 s in the beam costs ~%d hull, in ticks (hp %.1f, state %s, in %s)" % [int(DfDragon.BEAM_DPS), df.player.hp, df.state, str(df.drg.in_beam(df.player.position))])
	df.player.max_hp = 100.0
	df.player.hp = 100.0
	var dr_d0: Vector3 = df.drg.beam_dir
	var dr_side: Vector3 = df.drg.mouth() + df.drg.beam_dir.cross(Vector3.UP).normalized() * 600.0
	df.drg.step(0.5, dr_side)
	var dr_turn: float = dr_d0.angle_to(df.drg.beam_dir)
	check(dr_turn > 0.05 and dr_turn <= DfDragon.BEAM_SWEEP * 0.5 + 0.02, "the beam sweeps toward you, but slowly (%.2f rad in 0.5 s)" % dr_turn)
	# the claw: a warning, then a swipe
	df.drg.claw = "ready"
	var dr_arm: Vector3 = df.drg.arm_pos()
	df.drg.step(0.01, dr_arm)
	check(df.drg.claw == "tell", "close to the arm: the claws open (a warning)")
	df.drg.claw_t = 0.0
	var dr_ev: Array = df.drg.step(0.01, df.drg.arm_pos())
	check(dr_ev.size() > 0 and dr_ev.any(func(x): return x[0] == "claw_hit"), "then it swipes")
	# down: zone 4's base
	df.dragon.damage(99999.0)
	df._kill_enemy(df.dragon, "player")
	check(df.dragon_done and df.dragon == null and df.bases_down.has(3), "DRAGON DOWN takes zone 4's base")
	df.stop()

	# ---------------- minimap + far enemies respawn (T, 2026-11-29)
	df.start(91)
	df.set_process(false)
	df.demo = ""
	df.state = "wave"
	check(df.minimap != null and df.minimap.is_inside_tree(), "the minimap is in the HUD")
	var mm_pts: Array = []
	for mm_c in [Vector2(DfWorld.ARENA_MIN.x, DfWorld.ARENA_MIN.y), Vector2(DfWorld.ARENA_MAX.x, DfWorld.ARENA_MIN.y), Vector2(DfWorld.ARENA_MAX.x, DfWorld.ARENA_MAX.y), Vector2(DfWorld.ARENA_MIN.x, DfWorld.ARENA_MAX.y)]:
		mm_pts.append(df.minimap.to_map(DfWorld.to_world(Vector3(mm_c.x, 0, mm_c.y))))
	var mm_s := DfMinimap.SIZE
	var mm_ok := true
	for mp in mm_pts:
		if mp.x < -1.0 or mp.y < -1.0 or mp.x > mm_s + 1.0 or mp.y > mm_s + 1.0:
			mm_ok = false
	check(mm_ok and (mm_pts[0] as Vector2).distance_to(Vector2(mm_s * 0.5, 0)) < 2.0, "the minimap is a diamond: the 4 corners touch its edges, zone 0 at the top %s" % str(mm_pts))
	df.enemies.clear()
	df.player.position = Vector3(0, 150, 0)
	var fr_e := DfPlane.new()
	fr_e.setup("fighter", DfWorld.wk(Vector3(2500, 150, 2500)), 0.0)
	df.enemies.append(fr_e)
	for k in int(df.FAR_TIME * 30.0) - 10:
		df._enemies_step(1.0 / 30.0)
	check(fr_e.position.distance_to(df.player.position) > df.FAR_RANGE, "a far enemy waits FAR_TIME before it moves")
	for k in 20:
		df._enemies_step(1.0 / 30.0)
	var fr_d: float = fr_e.position.distance_to(df.player.position)
	check(fr_d > 500.0 and fr_d < 1000.0, "then it respawns near you, at a new spot (%.0f m)" % fr_d)
	df.stop()

	# bosses on the diamond's bases (T)
	df.start(93)
	df.set_process(false)
	df._spawn_boss()
	var bb0 := DfWorld.base_point(0)
	check(DfWorld.zone_of(bb0) == 0 and df.boss_center.is_equal_approx(bb0) and absf(Vector2(df.boss.position.x - bb0.x, df.boss.position.z - bb0.z).length() - df.BOSS_ORBIT_R) < 1.0, "the gunship orbits zone 0's base (top tip)")
	check(DfWorld.zone_of(df.world.mound.pos) == 1 and df.world.mound.pos.distance_to(DfWorld.base_point(1)) < 1.0, "the Queen's mound sits on zone 1's base")
	var bb_ins := true
	for bz in 4:
		if not DfWorld.inside(DfWorld.base_point(bz), 600.0) or DfWorld.zone_of(DfWorld.base_point(bz)) != bz:
			bb_ins = false
	check(bb_ins, "4 bases, one per quadrant, well inside the walls")
	df.stop()

	# ---------------- NEMESIS ACES (retention, not Marrow)
	Game.df_aces = []
	Game.df_aces_beaten = []
	df.start(95)
	df.set_process(false)
	df.demo = ""
	df.state = "wave"
	df.enemies.clear()
	df._spawn_enemy("fighter")
	var na_k: DfPlane = df.enemies[0]
	df._last_src = na_k
	df._last_src_t = df.sim_time
	df.player.hp = 0.0
	df._crash()
	check(Game.df_aces.size() == 1 and int(Game.df_aces[0].rank) == 1, "the jet that shot you down becomes an ACE (%s)" % (Game.df_aces[0].name if not Game.df_aces.is_empty() else "none"))
	check(Game.to_dict().has("df_aces") and (Game.to_dict().df_aces as Array).size() == 1, "aces are saved")
	var na_name: String = Game.df_aces[0].name if not Game.df_aces.is_empty() else ""
	df.stop()
	df.start(96)
	df.set_process(false)
	df.demo = ""
	df.enemies.clear()
	df.wave = 1
	df._next_wave()
	var na_e: DfPlane = null
	for e5 in df.enemies:
		if not e5.ace.is_empty():
			na_e = e5
	check(na_e != null and na_e.ace.name == na_name and na_e.max_hp > DfPlane.KINDS.fighter.hp, "next match, wave 2: the ace comes back, tougher")
	na_e.hp = na_e.max_hp * 0.4                    # a hard fight (tenuous combat)
	df._last_src = na_e
	df._last_src_t = df.sim_time
	df.state = "wave"
	df.player.hp = 0.0
	df._crash()
	check(int(Game.df_aces[0].rank) == 2 and not df.killed_by_ace.is_empty(), "it gets you again: rank 2")
	df.stop()
	df.start(97)
	df.set_process(false)
	df.demo = ""
	df.enemies.clear()
	df.wave = 1
	df._next_wave()
	var na_e2: DfPlane = null
	for e6 in df.enemies:
		if not e6.ace.is_empty():
			na_e2 = e6
	var na_sc: float = df.score
	na_e2.damage(99999.0)
	df._kill_enemy(na_e2, "player")
	check(Game.df_aces.is_empty() and Game.df_aces_beaten.size() == 1 and df.score >= na_sc + 1000.0, "shoot it down: NEMESIS DOWN, gone for good, in the record")
	df.stop()
	Game.df_aces = []
	Game.df_aces_beaten = []

	# ---------------- tenuous rank-ups + ALLIES (T)
	Game.df_aces = [{"name": "TEST HOUND", "rank": 1, "kills": 1, "kind": "fighter", "zone": 0}]
	Game.df_aces_beaten = []
	df.start(98)
	df.set_process(false)
	df.demo = ""
	df.enemies.clear()
	df.wave = 1
	df._next_wave()
	var tn_e: DfPlane = null
	for e8 in df.enemies:
		if not e8.ace.is_empty():
			tn_e = e8
	df._last_src = tn_e
	df._last_src_t = df.sim_time
	df.state = "wave"
	df.player.hp = 0.0
	df._crash()
	check(int(Game.df_aces[0].rank) == 1 and not df.killed_by_ace.tenuous, "an easy win does not rank the ace up")
	df.stop()
	df.start(99)
	df.set_process(false)
	df.demo = ""
	df.enemies.clear()
	df.wave = 1
	df._next_wave()
	for e9 in df.enemies:
		if not e9.ace.is_empty():
			tn_e = e9
	tn_e.hp = tn_e.max_hp * 0.4                     # you had it badly hurt: tenuous combat
	df._last_src = tn_e
	df._last_src_t = df.sim_time
	df.state = "wave"
	df.player.hp = 0.0
	df._crash()
	check(int(Game.df_aces[0].rank) == 2 and df.killed_by_ace.tenuous, "a hard-won kill ranks the ace up")
	df.stop()
	# allies: beaten aces join after a cleared segment, max 3
	Game.df_aces = []
	Game.df_aces_beaten = [{"name": "A ONE", "rank": 1}, {"name": "A TWO", "rank": 2}, {"name": "A THREE", "rank": 1}, {"name": "A FOUR", "rank": 3}]
	df.start(100)
	df.set_process(false)
	df.demo = ""
	df.state = "wave"
	df.enemies.clear()
	for k in 5:
		df._enter_rail()
		df.rail_s = df.rail_total() + 1.0
		df._rail_tick(1.0 / 30.0)
	check(df.allies.size() == df.MAX_ALLIES, "a beaten ace joins after each cleared segment, up to 3 (%d)" % df.allies.size())
	var al_a: DfPlane = df.allies[0]
	check(al_a.is_ally and al_a.shield > 0.0 and al_a.ace_mult > 1.0, "allies have a shield and fly faster")
	al_a.damage(10.0)
	check(al_a.hp == df.ALLY_HP and al_a.shield < df.ALLY_SHIELD, "an ally's shield soaks hits first")
	# an ally hunts: aimed at an enemy ahead, it fires guns (no laser)
	df.enemies.clear()
	df._spawn_enemy("fighter")
	var al_t: DfPlane = df.enemies[0]
	al_t.position = al_a.position + al_a.forward() * 200.0
	df.projectiles.clear()
	for k in 30:
		df._allies_step(1.0 / 30.0)
	var al_shots := 0
	for pr2 in df.projectiles:
		if pr2.get("ally", false):
			al_shots += 1
	check(al_shots > 0, "allies shoot enemies with guns (%d rounds)" % al_shots)
	df.stop()
	Game.df_aces = []
	Game.df_aces_beaten = []

	# landscape layout (T: "Landscape test")
	main._apply_orientation(1)
	var ls_stage: Control = main.get_node_or_null("Root/Stage")
	if ls_stage == null and main._popup_vp != null:
		ls_stage = main._popup_vp.get_child(0)
	var ls_pop: Control = main._popup_pix if main._popup_pix != null else ls_stage
	check(main.landscape and ls_pop.top_level and ls_stage.get_parent() == main._popup_vp, "landscape: the radio box leaves the layout (a pop-up in its own pixel layer), the game fills the screen")
	Game.radio_say("pop-up test")
	main._radio_popup_tick(0.1)
	check(ls_stage.visible and ls_stage.modulate.a > 0.9, "a radio line pops the box up")
	var ls_vw: float = main.get_viewport_rect().size.x
	check(ls_pop.size.y <= main.POPUP_SIZE.y + 0.5 and absf(ls_pop.position.x + ls_pop.size.x * 0.5 - ls_vw * 0.5) < 2.0, "landscape: the radio box is small and centred (Star Fox) (%s)" % str(ls_pop.size))
	main.get_node("%DialogueBox").complete()
	for k in 40:
		main._radio_popup_tick(0.2)
	check(not ls_stage.visible or main.get_node("%DialogueBox").is_busy(), "then it fades away")
	var hb_top := df.boost_bar.get_parent().get_parent() as Control
	df.hud.size = Vector2(2200, 1100)
	df._update_hud(1.0 / 30.0)
	check(hb_top.size.x <= df.HUD_MAX_W + 1.0 or hb_top.offset_right < 0.0, "wide screen: the top HUD stays compact (%.0f wide)" % hb_top.size.x)
	main._apply_orientation(-1)
	check(not main.landscape and not ls_stage.top_level and ls_stage.visible and ls_stage.modulate.a == 1.0 and main.get_node_or_null("Root/Stage") == ls_stage, "portrait: the box sits at the top again (back in the layout)")

	# 1.0 item 1: run progress (all bases + all portals, per run)
	df.start(110)
	df.set_process(false)
	df.demo = ""
	df.state = "wave"
	check(df.bases_down.is_empty() and df.portals_done.is_empty() and not df.run_complete(), "a run starts with 0 bases, 0 portals")
	df._spawn_boss()
	df._boss_down(df.boss)
	check(df.bases_down == [0], "the gunship down takes base 0")
	df.queen_done = false
	df._queen_hatch()
	df._queen_down(df.queen)
	check(df.bases_down.has(1), "the Queen down takes base 1")
	df._enter_rail(DfWorld.SKY_ZONE)
	df.rail_s = df.rail_total() + 1.0
	df._rail_tick(1.0 / 30.0)
	check(df.portals_done.has(DfWorld.SKY_ZONE), "clearing the Sky Isles segment clears its portal")
	df._update_hud(1.0 / 30.0)
	check(df.progress_label.text == "BASES 2/4 · PORTALS 1/4", "the HUD shows run progress (%s)" % df.progress_label.text)
	for z in 4:
		df._take_base(z)
		df._clear_portal(z)
	check(df.run_complete(), "all 4 bases + all 4 portals = the run is complete (the gate opens)")
	df.stop()
	df.start(111)
	check(df.bases_down.is_empty() and df.portals_done.is_empty(), "progress does not carry into the next run")
	df.stop()

	# ---------------- 1.0 item 2: THE MILLSTONE (Sky Isles boss)
	df.start(120)
	df.set_process(false)
	df.demo = ""
	df.state = "wave"
	df.enemies.clear()
	var ms_f: Dictionary = df.world.fortress
	check(not ms_f.is_empty() and DfWorld.zone_of(ms_f.pos) == DfWorld.SKY_ZONE and Vector2(ms_f.pos.x, ms_f.pos.z).distance_to(Vector2(DfWorld.base_point(2).x, DfWorld.base_point(2).z)) < 1.0, "the Millstone's fortress sits on the Sky Isles base")
	check(df.world.sky_hit(ms_f.pos - Vector3.UP * 10.0), "its rock is solid")
	df.player.position = ms_f.pos + Vector3(0, 60, 1900)
	df.sim_step(1.0 / 30.0)
	check(df.mill == null, "it sleeps while you are far")
	df.player.position = ms_f.pos + Vector3(0, 60, 1100)
	if DfWorld.zone_of(df.player.position) != DfWorld.SKY_ZONE:
		df.player.position = ms_f.pos + DfWorld.dir_to_world(Vector3(0, 0, 1)) * -1100.0 + Vector3.UP * 60.0
	df.sim_step(1.0 / 30.0)
	check(df.mill != null and df.enemies.has(df.mill), "it wakes when you come within 1.5 km")
	var ms_hp: float = df.mill.hp
	df.projectiles = [{"p": df.mill.position + Vector3(0, 0, 30), "v": Vector3(0, 0, -900), "life": 1.0, "kind": "bullet", "dmg": 50.0}]
	df._projectiles_step(1.0 / 30.0)
	check(df.mill.hp == ms_hp, "the core is shielded while the sails stand")
	df.projectiles = [{"p": df.mill_hub(0) + Vector3(0, 0, 30), "v": Vector3(0, 0, -900), "life": 1.0, "kind": "bullet", "dmg": 50.0}]
	df.mill_st.spin = 0.0
	df.projectiles[0].p = df.mill_hub(0) + df.mill_normal() * 30.0
	df.projectiles[0].v = -df.mill_normal() * 900.0
	df._projectiles_step(1.0 / 30.0)
	check(float(df.mill_st.sails[0]) < df.MILL_SAIL_HP, "a round on a sail hub damages that sail")
	# the gust shoves you
	df.state = "wave"
	df.mill_st.gusting = 1.0
	df.player.position = df.mill_sail_center() + df.mill_normal() * 300.0
	var ms_p0: Vector3 = df.player.position
	df._mill_step(df.mill, 0.5)
	check(df.player.position.distance_to(ms_p0) > 10.0, "a gust shoves you away from the sails")
	df.mill_st.gusting = 0.0
	df.projectiles.clear()
	df.mill_st.cart_t = 0.0
	df._mill_step(df.mill, 1.0 / 30.0)
	check(df.projectiles.size() == 2, "mine carts drop from underneath")
	for k in 4:
		df._mill_hit_sail(k, 9999.0)
	check(df.mill_sails_up() == 0, "all 4 sails down")
	df.mill.damage(99999.0)
	df._kill_enemy(df.mill, "player")
	check(df.mill_done and df.mill == null and df.bases_down.has(DfWorld.SKY_ZONE), "the core down takes the Sky Isles base")
	df.build_rail()
	var ms_rail_ok := true
	for rq in df.rail_pts:
		if Vector2(rq.x - ms_f.pos.x, rq.z - ms_f.pos.z).length() < 60.0:
			ms_rail_ok = false
	check(ms_rail_ok, "the portal rail does not route through the Millstone")
	df.stop()

	print("DOGFIGHT TESTS: %d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)
