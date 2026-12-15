extends Node3D
## Skate physics test suite (docs/skate-test.md). Every case runs in its own copy of the park
## (LANE metres apart), all at the same time, on real physics ticks. Each case = a start state,
## an input script (t -> push, turn, jump) and checks on the event log.

const LANE := 320.0                     # lanes sit on a grid round the origin (park floor 300 m);
const LANE_COLS := 8                    # far lanes (2 km out) caught more mesh seams; 1.6 km out
                                        # broke floor normals on the CI CPU (2026-12-07): keep the grid square
const SIM_TIME := 9.0
const RADIUS_LIP := 0.27                # the sphere leaves the kicker this far before the lip line (m)

var passed := 0
var failed := 0
var cases: Array[Dictionary] = []

func _ready() -> void:
	var specs := [
		{"name": "flat_ollie", "at": Vector3(-60, 0.35, 0), "dir": Vector3.FORWARD, "speed": 3.0,
			"input": func(t, _b): return Vector3(0, 0, 1.0 if t > 0.3 and t < 0.8 else 0.0)},
		{"name": "kicker", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 1.8 else 0.0, 0, 0)},
		{"name": "gap", "at": Vector3(SkatePark.GAP_X, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 2.6 else 0.0, 0, 0)},
		{"name": "quarter", "at": Vector3(0, 0.35, SkatePark.NORTH_QP_Z + 14.0), "dir": Vector3.FORWARD, "speed": 14.0,
			"input": func(_t, _b): return Vector3.ZERO},
		{"name": "halfpipe", "at": Vector3(SkatePark.HP_X, 0.35, SkatePark.HP_Z), "dir": Vector3.RIGHT, "speed": 11.0,
			"input": func(_t, _b): return Vector3.ZERO},
		{"name": "spin180", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 5.0,
			"input": func(t, _b): return Vector3(0, 1.0 if t > 0.62 and t <= 0.62 + SkateBoard.wind_time(PI, SkateBoard.SPIN_RATE) else 0.0, 1.0 if t > 0.2 and t < 0.6 else 0.0)},
		{"name": "sideways_bail", "at": Vector3(30, 3.0, 0), "dir": Vector3.RIGHT, "speed": 0.0, "flow": 80.0,
			"vel": Vector3(0, 0, -8), "input": func(_t, _b): return Vector3.ZERO},
		{"name": "push_max", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 3.0 else 0.0, 0, 0)},
		{"name": "carve", "at": Vector3(-60, 0.35, -80), "dir": Vector3.FORWARD, "speed": 8.0,
			"input": func(t, _b): return Vector3(0, 1.0 if t < 1.0 else 0.0, 0)},
		{"name": "halfpipe_twin", "at": Vector3(SkatePark.HP_X, 0.35, SkatePark.HP_Z), "dir": Vector3.RIGHT, "speed": 11.0,
			"input": func(_t, _b): return Vector3.ZERO},
		{"name": "pump_timed", "at": Vector3(SkatePark.HP_X, 0.35, SkatePark.HP_Z), "dir": Vector3.RIGHT, "speed": 11.0,
			"input": func(_t, b): return Vector3(1.0 if b.grounded and b.velocity.y < -0.3 else 0.0, 0, 0)},
		{"name": "pump_wrong", "at": Vector3(SkatePark.HP_X, 0.35, SkatePark.HP_Z), "dir": Vector3.RIGHT, "speed": 11.0,
			"input": func(_t, b): return Vector3(1.0 if b.grounded and b.velocity.y > 0.3 else 0.0, 0, 0)},
		{"name": "late_pop", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return Vector3(1.0 if t < 1.8 else 0.0, 0, 1.0 if t > 1.0 and (b.grounded or b.air_time < 0.06) and t < 3.0 else 0.0)},
		{"name": "buffer", "at": Vector3(-60, 0.35, 0), "dir": Vector3.FORWARD, "speed": 3.0,
			"input": func(t, b): return Vector3(0, 0, 1.0 if (t > 0.3 and t < 0.8) or (t > 1.0 and not b.grounded and b.air_time > 0.3 and not (b.velocity.y < 0.0 and b.global_position.y < 1.0)) else 0.0)},
		{"name": "sketchy", "at": Vector3(-30, 3.0, 10), "dir": Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(40)), "speed": 0.0,
			"vel": Vector3(0, 0, -8), "input": func(_t, _b): return Vector3.ZERO},
		{"name": "air_carve", "at": Vector3(-60, 5.0, -60), "dir": Vector3.FORWARD, "speed": 8.0,
			"input": func(t, _b): return Vector3(0, 1.0 if t < 0.5 else 0.0, 0)},
		# --- pass 3: grinds, items, score ---
		{"name": "grind_flat", "at": Vector3(SkatePark.RAIL_X, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return _rail_run(t, b, 2.0, true, 0.0, false)},
		{"name": "grind_nobal", "at": Vector3(SkatePark.RAIL_X, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return _rail_run(t, b, 2.0, false, 0.0, false)},
		{"name": "boardslide", "at": Vector3(SkatePark.RAIL_X, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return _rail_run(t, b, 2.0, true, PI * 0.5, false)},
		{"name": "rail_pop", "at": Vector3(SkatePark.RAIL_X, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return _rail_run(t, b, 2.0, true, 0.0, true)},
		{"name": "combo_lost", "at": Vector3(SkatePark.RAIL_X, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return _rail_run(t, b, 2.0, true, 0.0, false) if b.grinding or c_ended(b) == 0 else Vector3(0, 1.0 if not b.grounded and b.bail_t <= 0.0 and b.air_time < SkateBoard.wind_time(PI * 0.5, SkateBoard.SPIN_RATE) else 0.0, 0)},
		{"name": "kink", "at": Vector3(SkatePark.KINK_X, 0.35, 30), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return _rail_run(t, b, -1.5, true, 0.0, false)},
		{"name": "curve", "at": Vector3(SkatePark.CURVE_C.x - SkatePark.CURVE_R, 0.35, -38), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return _rail_run(t, b, SkatePark.CURVE_C.z + 6.0, true, 0.0, false)},
		{"name": "ledge", "at": Vector3(SkatePark.LEDGE_X + 0.5, 0.35, 12), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return _rail_run(t, b, -8.0, true, 0.0, false)},
		{"name": "high_rail", "at": Vector3(SkatePark.RAIL_X, 0.35, -38), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return Vector3(0, SkateTestScene.balance_input(b), 0) if b.grinding else Vector3(1.0 if t < 1.4 else 0.0, 0, 0)},
		{"name": "mega", "at": Vector3(SkatePark.MEGA_X, SkatePark.MEGA_H + 0.35, 63), "dir": Vector3.FORWARD, "speed": 5.0,
			"input": func(_t, _b): return Vector3.ZERO},
		{"name": "bigpipe", "wall": true, "at": Vector3.ZERO, "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(_t, b): return Vector3(1.0 if b.grounded and b.velocity.y < -0.3 else 0.0, 0, 0)},
		{"name": "spine", "at": Vector3(SkatePark.SPINE.x + 14, 0.35, SkatePark.SPINE.z), "dir": Vector3.LEFT, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 1.5 else 0.0, 0, 0)},
		{"name": "score_360", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 2.4 else 0.0, 1.0 if t > 2.25 and t < 2.25 + SkateBoard.wind_time(TAU, SkateBoard.SPIN_RATE) else 0.0, 1.0 if t > 1.85 and t < 2.2 else 0.0)},
		# --- pass 4 (Riders study): lip timing, ranks, push tiers, FLOW + boost ---
		{"name": "lip_perfect", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return Vector3(1.0 if t < 1.8 else 0.0, 0, 1.0 if t > 1.0 and _lz(b) > SkatePark.KICKER.z - SkatePark.KICKER_L + RADIUS_LIP + b.speed() * 0.03 else 0.0)},
		{"name": "lip_too_early", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return Vector3(1.0 if t < 1.8 else 0.0, 0, 1.0 if t > 1.0 and _lz(b) > SkatePark.KICKER.z - 0.3 else 0.0)},
		{"name": "fastfall", "at": Vector3(-60, 0.35, 0), "dir": Vector3.FORWARD, "speed": 3.0,
			"input": func(t, b): return Vector3(-1.0 if t > 0.8 and not b.grounded and b.velocity.y < -SkateBoard.FLIP_VY * 1.2 else 0.0, 0, 1.0 if t > 0.3 and t < 0.8 else 0.0)},
		{"name": "fastfall_held", "at": Vector3(-60, 0.35, 80), "dir": Vector3.FORWARD, "speed": 3.0,
			"input": func(t, b): return Vector3(-1.0 if t > 0.7 and (t < 1.0 or not b.grounded) else 0.0, 0, 1.0 if t > 0.3 and t < 0.8 else 0.0)},
		{"name": "fastfall_soft", "at": Vector3(-60, 0.35, 40), "dir": Vector3.FORWARD, "speed": 3.0,
			"input": func(t, b): return Vector3(-0.5 if t > 0.8 and not b.grounded else 0.0, 0, 1.0 if t > 0.3 and t < 0.8 else 0.0)},
		{"name": "fast_ollie", "at": Vector3(-60, 0.35, -80), "dir": Vector3.FORWARD, "speed": 12.0,
			"input": func(t, _b): return Vector3(0, 0, 1.0 if t > 0.3 and t < 0.8 else 0.0)},
		{"name": "boost", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 6.0, "flow": 100.0,
			"input": func(_t, _b): return Vector3.ZERO, "boost": func(t, _b): return t > 0.5 and t < 0.6},
		{"name": "boost_empty", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 6.0, "flow": 20.0,
			"input": func(_t, _b): return Vector3.ZERO, "boost": func(t, _b): return t > 0.5 and t < 0.6},
		# --- Riders study (2026-12-07): BOOST CHAIN + GRIND DASH ---
		{"name": "boost_chain", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 6.0, "flow": 100.0,
			"input": func(_t, _b): return Vector3.ZERO, "boost": func(t, _b): return (t > 0.5 and t < 0.6) or (t > 1.0 and t < 1.1)},
		{"name": "boost_late", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 6.0, "flow": 100.0,
			"input": func(_t, _b): return Vector3.ZERO, "boost": func(t, _b): return (t > 0.5 and t < 0.6) or (t > 2.5 and t < 2.6)},
		{"name": "grind_dash", "at": Vector3(SkatePark.RAIL_X, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0, "flow": 100.0,
			"input": func(t, b): return _rail_run(t, b, 2.0, true, 0.0, false),
			"boost": func(_t, b): return b.grinding and b.grind_time > 0.1 and b.grind_time < 0.15},
		# --- flips (T 2026-12-07: "i cant front or back flip"): off the kicker ---
		{"name": "backflip", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return Vector3(_flip_in(t, b, -1.0, TAU), 0, 0)},
		{"name": "frontflip", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return Vector3(_flip_in(t, b, 1.0, TAU), 0, 0)},
		{"name": "halfflip", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, b): return Vector3(_flip_in(t, b, -1.0, PI), 0, 0)},
		{"name": "spawn_drop", "at": Vector3(-60, 0.9, -40), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 1.0 else 0.0, 0, 0)},
		{"name": "kicker_held", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 4.0 else 0.0, 0, 0)},
		# --- pass 6: the charge DASH (hold the hard brake, let go) + the SCALE TWINS (k = 2) ---
		{"name": "dash", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 4.0,
			"input": func(t, _b): return Vector3(-1.0 if t > 0.2 and t < 1.05 else 0.0, 0, 0)},
		{"name": "dash_tap", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 4.0,
			"input": func(t, _b): return Vector3(-1.0 if t > 0.2 and t < 0.3 else 0.0, 0, 0)},
		# DRIFT (T 2026-12-08): brake + turn at speed; let go = the DRIFT BOOST (tier by charge time)
		{"name": "drift_boost", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 12.0,
			"input": func(t, _b): return Vector3(-1.0, 1.0, 0) if t > 0.2 and t < 1.4 else Vector3.ZERO},
		{"name": "drift_max", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 12.0,
			"input": func(t, _b): return Vector3(-1.0, 1.0, 0) if t > 0.2 and t < 2.3 else Vector3.ZERO},
		{"name": "drift_short", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 12.0,
			"input": func(t, _b): return Vector3(-1.0, 1.0, 0) if t > 0.2 and t < 0.7 else Vector3.ZERO},
		{"name": "drift_fast", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 16.0,
			"input": func(t, _b): return Vector3(-1.0, 1.0, 0) if t > 0.2 and t < 1.0 else Vector3.ZERO},
		{"name": "carve_fast", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 16.0,
			"input": func(t, _b): return Vector3(0, 1.0, 0) if t > 0.2 and t < 1.0 else Vector3.ZERO},
		{"name": "drift_slow", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 4.0,
			"input": func(t, _b): return Vector3(-1.0, 1.0, 0) if t > 0.2 and t < 1.4 else Vector3.ZERO},
		{"name": "dash_k2", "k": 2.0, "at": SkatePark.at_k(Vector3(-60, 0.35, -40), 2.0), "dir": Vector3.FORWARD, "speed": 4.0 * sqrt(2.0),
			"input": func(t, _b): return Vector3(-1.0 if t > 0.2 and t < 1.05 else 0.0, 0, 0)},
		{"name": "flat_ollie_k2", "k": 2.0, "at": SkatePark.at_k(Vector3(-60, 0.35, 0), 2.0), "dir": Vector3.FORWARD, "speed": 3.0 * sqrt(2.0),
			"input": func(t, _b): return Vector3(0, 0, 1.0 if t > 0.3 and t < 0.8 else 0.0)},
		{"name": "kicker_k2", "k": 2.0, "at": SkatePark.at_k(Vector3(0, 0.35, 0), 2.0), "dir": Vector3.FORWARD, "speed": 0.0,
			"input": func(t, _b): return Vector3(1.0 if t < 1.8 * sqrt(2.0) else 0.0, 0, 0)},
		# --- track pass: THE BEAN (SkateTrack, own physics layers) + RUSH ---
		{"name": "track_high", "track": [["main", -0.95, 0.9]], "speed": 15.0,
			"input": func(_t, b): return _track_in(b, "none")},
		{"name": "track_low", "track": [["low", -0.55, 1.25], ["main", 1.25, 2.4]], "speed": 12.0,
			"input": func(_t, b): return _track_in(b, "with")},
		{"name": "track_slam", "track": [["low", -0.55, 1.25]], "speed": 12.0,
			"input": func(_t, b): return _track_in(b, "none")},
		{"name": "track_sky", "track": [["sky", SkateTrack.SKY_U[0] + 0.1, SkateTrack.SKY_U[1]]], "speed": 15.0,
			"input": func(_t, b): return _track_in(b, "none")},
		{"name": "split_pop_15", "track": [["main", 0.75, SkateTrack.SPLIT_U], ["deck", 0.0, 1.0], ["main", SkateTrack.DECK_END_U + 0.08, 2.6]], "speed": 15.0,
			"input": func(_t, b): return _split_in(b, true)},
		{"name": "split_nopop_15", "track": [["main", 0.75, 2.6]], "speed": 15.0,
			"input": func(_t, b): return _split_in(b, false)},
		{"name": "split_nopop_22", "track": [["main", 0.75, 2.6]], "speed": 22.0,
			"input": func(_t, b): return _split_in(b, false)},
		{"name": "split_pop_30", "track": [["main", 0.75, SkateTrack.SPLIT_U], ["deck", 0.0, 1.0], ["main", SkateTrack.DECK_END_U + 0.08, 2.6]], "speed": 30.0,
			"input": func(_t, b): return _split_in(b, true)},
		{"name": "split_pop_36", "track": [["main", 0.75, SkateTrack.SPLIT_U], ["deck", 0.0, 1.0], ["main", SkateTrack.DECK_END_U + 0.08, 2.6]], "speed": 36.0,
			"input": func(_t, b): return _split_in(b, true)},
		{"name": "deck_drop", "track": [["deck", 0.75, 1.0], ["main", SkateTrack.DECK_END_U + 0.08, 2.6]], "speed": 28.0,
			"input": func(_t, b): return Vector3(1.0 if b.grounded else 0.0, SkateTrack.steer(b, b.get_meta("route"), (b.get_parent() as Node3D).global_position, false, 0.0), 0)},
		{"name": "rush", "at": Vector3(-60, 0.35, 0), "dir": Vector3.FORWARD, "speed": 3.0,
			"input": func(t, b): return _rush_in(t, b)},
		{"name": "catch_save", "at": Vector3(-60, 0.35, 0), "dir": Vector3.FORWARD, "speed": 3.0, "flow": 50.0,
			"input": func(t, b): return _catch_in(t, b, 0.06)},
		{"name": "catch_late", "at": Vector3(-60, 0.35, 0), "dir": Vector3.FORWARD, "speed": 3.0, "flow": 50.0,
			"input": func(t, b): return _catch_in(t, b, 0.35)},
		{"name": "quarter_k2", "k": 2.0, "at": SkatePark.at_k(Vector3(0, 0.35, SkatePark.NORTH_QP_Z + 14.0), 2.0), "dir": Vector3.FORWARD, "speed": 14.0 * sqrt(2.0),
			"input": func(_t, _b): return Vector3.ZERO},
		# --- (appended LAST: older lanes keep their grid slots; physics is position-sensitive) AUTO-ACCELERATE + THE PIN (T 2026-12-08: "auto accellerate, make a track" + "add portions to the test level") ---
		{"name": "auto_flat", "at": Vector3(-60, 0.35, 40), "dir": Vector3.FORWARD, "speed": 0.0, "auto": true,
			"input": func(_t, _b): return Vector3.ZERO},
		{"name": "auto_brake", "at": Vector3(-60, 0.35, 40), "dir": Vector3.FORWARD, "speed": 0.0, "auto": true,
			"input": func(t, _b): return Vector3(-0.6 if t > 4.0 else 0.0, 0, 0)},
		{"name": "pin_fork", "track": [["main", -2.15, SkateTrack.PIN_U[0]], ["pin", 0.0, 0.75]], "speed": 0.0, "auto": true, "origin": true,
			"input": func(_t, b): return _pin_in(b, 0.0)},
		{"name": "pin_pipe", "track": [["pin", 0.17, 0.7]], "speed": 26.0, "auto": true, "origin": true,
			"input": func(t, b): return _pin_in(b, (12.0 if fmod(t, 3.0) < 1.5 else -12.0) if t < 4.0 else 0.0)},
		{"name": "pin_hairpin", "track": [["pin", 0.33, 1.0], ["main", SkateTrack.PIN_U[1], -0.3]], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "origin": true,
			"input": func(_t, b): return _pin_in(b, 0.0)},
		{"name": "pin_rollers", "track": [["pin", 0.6, 1.0], ["main", SkateTrack.PIN_U[1], -0.3]], "speed": 26.0, "auto": true, "origin": true,
			"input": func(_t, b): return _pin_in(b, 0.0)},
		{"name": "pin_rollers_boost", "track": [["pin", 0.6, 1.0], ["main", SkateTrack.PIN_U[1], -0.6]], "speed": 40.0, "auto": true, "origin": true,
			"input": func(_t, b): return _pin_in(b, 0.0)},
		# THE CANNON (T 2026-12-08 "demo more extreme things"): pop on the kicker = the set arc; roll = a kicker air
		{"name": "cannon_pop", "track": [["pin", 0.04, 1.0]], "speed": 26.0, "auto": true, "origin": true,
			"input": func(_t, b): return _cannon_in(b, true)},
		{"name": "cannon_roll", "track": [["pin", 0.04, 1.0]], "speed": 26.0, "auto": true, "origin": true,
			"input": func(_t, b): return _cannon_in(b, false)},
		# GROUND LOCK (T 2026-12-08: "stops the small humps from creating tricks ... wavy"): the rollers just
		# over the crest gate: ridden (wavy). lock_n > 0 = the lock held a take-off down. (A lock-off twin
		# lane sat on a knife edge at 31 m/s and its extra bodies moved the quarter-pipe twin result.)
		{"name": "lock_rollers", "track": [["pin", 0.6, 1.0], ["main", SkateTrack.PIN_U[1], -0.3]], "speed": SkateTrack.ROLL_FLY + 2.0, "auto": true, "origin": true,
			"input": func(_t, b): return _pin_in(b, 0.0)},
		# RAIL PASS (T 2026-12-08: "jumping keeps you in line with the rail tightly"): a hop mid-grind
		# with the stick neutral stays on the line and locks back on; the stick held = jump OFF sideways.
		{"name": "rail_hop", "at": Vector3(SkatePark.RAIL_X, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return Vector3(0, 0, 1.0 if b.grind_time < 0.25 else 0.0) if b.grinding else _rail_run(t, b, 2.0, false, 0.0, false)},   # an EARLY hop: it lands back on the 30 m rail
		{"name": "rail_side", "at": Vector3(SkatePark.RAIL_X, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return Vector3(0, 1.0, 1.0 if b.grind_time < 0.6 else 0.0) if b.grinding else (_rail_run(t, b, 2.0, false, 0.0, false) if c_ended(b) == 0 else Vector3.ZERO)},
		# THE SPRING (T 2026-12-08: "Make a tall spring shaped rail for testing purposes, you should lean
		# visually when on the rails but your jump isn't effecyed"). A full ride is ~12 s (> SIM_TIME):
		# ride = the climb + the lean; hop = an early hop in turn 1; top = dropped onto the last half turn.
		{"name": "spring_ride", "at": Vector3(SkatePark.SPRING_C.x + SkatePark.SPRING_R, 0.35, SkatePark.SPRING_C.z + SkatePark.SPRING_LEAD + 28.0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _rail_run(t, b, SkatePark.SPRING_C.z + SkatePark.SPRING_LEAD + 7.0, false, 0.0, false)},
		{"name": "spring_hop", "at": Vector3(SkatePark.SPRING_C.x + SkatePark.SPRING_R, 0.35, SkatePark.SPRING_C.z + SkatePark.SPRING_LEAD + 28.0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _spring_hop_in(t, b)},
		{"name": "spring_top", "at": (SkatePark.spring_frame(SkatePark.SPRING_STEPS - 12)[0] as Vector3) + Vector3.UP * 0.9, "dir": SkatePark.spring_frame(SkatePark.SPRING_STEPS - 12)[1], "speed": SkateBoard.RAIL_SPEED, "late_row": true,
			"input": func(_t, _b): return Vector3.ZERO},
		{"name": "spring_hop_out", "at": Vector3(SkatePark.SPRING_C.x + SkatePark.SPRING_R, 0.35, SkatePark.SPRING_C.z + SkatePark.SPRING_LEAD + 28.0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _spring_hop_in(t, b, 5.9, 6.3)},   # a hop in turn 2 that passes under the run-out's angle
		# SOFT TRICK AUTOCORRECT (T 2026-12-08: "need a soft trick autocorrect"): off the kicker, on vs off
		{"name": "ac_spin", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _spin_to(t, b, deg_to_rad(130.0))},
		{"name": "ac_spin_off", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true, "ac": false,
			"input": func(t, b): return _spin_to(t, b, deg_to_rad(130.0))},
		{"name": "ac_flip", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return Vector3(_flip_in(t, b, -1.0, TAU - 0.9), 0, 0)},
		{"name": "ac_save", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _spin_to(t, b, deg_to_rad(116.0), 0.5)},
		{"name": "ac_save_off", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true, "ac": false,
			"input": func(t, b): return _spin_to(t, b, deg_to_rad(116.0), 0.5)},
		# T 2026-12-09 "there is no auto correct yet": the stick HELD into the landing, and a resting phone thumb
		{"name": "ac_hold", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _spin_hold(t, b, 1.0)},
		{"name": "ac_hold_off", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true, "ac": false,
			"input": func(t, b): return _spin_hold(t, b, 1.0)},
		{"name": "ac_hold_slow", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _spin_hold(t, b, 0.6)},
		{"name": "ac_hold_slow_off", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true, "ac": false,
			"input": func(t, b): return _spin_hold(t, b, 0.6)},
		{"name": "ac_thumb", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _spin_to(t, b, deg_to_rad(130.0), 1.0, 0.12)},
		# TRICK SPEED (T 2026-12-09): a full RUSH raises the AUTO cruise
		{"name": "speed_rush", "at": Vector3(-60, 0.35, 40), "dir": Vector3.FORWARD, "speed": 0.0, "auto": true, "late_row": true, "flow": SkateBoard.FLOW_MAX,
			"input": func(_t, _b): return Vector3.ZERO},
		# THE CIRCUIT (T 2026-12-09: "study multiple courses and create one test map"): ride its pieces on AUTO
		{"name": "circ_blocks", "circuit": ["THE BLOCKS", -10.0, "THE RISE", 40.0], "speed": 22.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "")},
		{"name": "circ_hairpin", "circuit": ["THE HAIRPIN", -30.0, "THE SADDLE", 40.0], "speed": 22.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "")},
		{"name": "circ_drop", "circuit": ["THE DOME", 40.0, "THE BLOCKS", 30.0], "speed": 26.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "")},
		{"name": "circ_drop_pop", "circuit": ["THE DOME", 40.0, "THE BLOCKS", 30.0], "speed": 26.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "pop")},
		{"name": "circ_start", "circuit": ["THE BASE", 0.0, "THE PLAZA", 0.0], "speed": 0.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "")},
		# FLIP CARRY (T 2026-12-09: "held forward and back buttons dont carry into tricks"): brake held from the ramp
		{"name": "kicker_held_brake", "at": Vector3(0, 0.35, 0), "dir": Vector3.FORWARD, "speed": 6.0, "late_row": true,
			"input": func(t, b): return Vector3(-1.0 if (b.global_position.z - (b.get_parent() as Node3D).global_position.z < SkatePark.KICKER.z - SkatePark.KICKER_L + 0.6 or not b.grounded) and t < 4.0 else (1.0 if t < 4.0 else 0.0), 0, 0)},
		{"name": "circ_plaza_pop", "circuit": ["THE PLAZA", -40.0, "THE HAIRPIN", 20.0], "speed": 26.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "kick")},
		{"name": "circ_kick_pop", "circuit": ["THE KICK", 0.0, "THE TRENCH", 40.0], "speed": 24.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "kick")},
		# ENHANCE (T 2026-12-09: "Enhance the course" -> "More to do"). SHARED lanes: each rides a part of the
		# map far from the lane it shares (no new physics layer).
		# THE LANDFORM (T 2026-12-09: "a cube and oval put together"): the kit moved onto the carved solid.
		{"name": "circ_dome_rail", "share": "circ_blocks", "circuit": ["THE SADDLE", 40.0, "THE DOME", 80.0], "speed": 26.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "drail")},
		{"name": "circ_trench_wall", "share": "circ_hairpin", "circuit": ["THE TRENCH", 50.0, "THE BASE", -10.0], "speed": 26.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "wall")},
		{"name": "circ_crest", "share": "circ_plaza_pop", "circuit": ["THE RISE", -10.0, "THE TRENCH", 20.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "")},
		{"name": "circ_crest_boost", "share": "circ_drop_pop", "circuit": ["THE RISE", 30.0, "THE TRENCH", 20.0], "speed": SkateCircuit.CREST_FLY + 10.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "")},
		{"name": "circ_crest_max", "share": "circ_start", "circuit": ["THE RISE", 30.0, "THE TRENCH", 20.0], "speed": SkateBoard.CHAIN_MAX * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "")},
		{"name": "circ_roof", "share": "circ_kick_pop", "circuit": ["THE ROOF", 40.0, "THE SADDLE", 60.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "")},
		# THE R1-R6 REBUILD (T 2026-12-09: "yes rebuild it"): the hoop chain, the start on the dome
		{"name": "circ_hoops", "share": "circ_blocks", "circuit": ["THE SADDLE", -10.0, "THE DOME", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "hoops")},
		{"name": "circ_go", "share": "circ_start", "circuit": ["START", 0.0, "THE DROP", 60.0], "speed": 0.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "pop")},
		# SCRIPTED RAMP LINES (T 2026-12-09: "the ramps in riders are scripted lines"): THE KICK at a boost
		# speed, spinning: the SAME landing spot as circ_kick_pop (cruise, no spin)
		{"name": "circ_line_fast", "share": "circ_hairpin", "circuit": ["THE KICK", 0.0, "THE RISE", 120.0], "speed": 45.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "kickspin")},
		# DRIFT-MATCHED TURNS (T 2026-12-09: "make turns match drift closer"): THE BLOCKS (4 x 90) in drifts
		{"name": "circ_drift", "share": "circ_kick_pop", "circuit": ["THE BLOCKS", -10.0, "THE KICK", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "drift")},
		# THE BORE + BARRICADES (T 2026-12-09: "make wall barricades in open sections ... make and underground section")
		{"name": "circ_bore", "share": "circ_hairpin", "circuit": ["THE RISE", 200.0, "THE TRENCH", 80.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "drift")},
		{"name": "circ_wall", "share": "circ_kick_pop", "circuit": ["THE DROP", 50.0, "THE BLOCKS", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "wallhug")},
		# WALL GLANCE (T's phone video 2026-12-09: nose-first into a barricade = stuck ~5 s): hands off, AUTO on
		{"name": "circ_wall_glance", "share": "circ_kick_pop", "circuit": ["THE DROP", 70.0, "THE BLOCKS", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"spawn_side": 4.0, "spawn_yaw": 55.0, "input": func(_t, _b): return Vector3.ZERO},
		{"name": "circ_wall_nose", "share": "circ_kick_pop", "circuit": ["THE DROP", 70.0, "THE BLOCKS", 0.0], "speed": 0.5, "auto": true, "late_row": true,
			"spawn_side": 6.5, "spawn_yaw": 90.0, "input": func(_t, _b): return Vector3.ZERO},
		# T's phone (2026-12-10): "the tricks always shoots me to left into the wall there": a held spin in a
		# FREE air bent the line. On a track the line is SET in every air: a spin held all air long moves nothing.
		{"name": "circ_spin_line", "share": "circ_kick_pop", "circuit": ["THE DROP", 40.0, "THE BLOCKS", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _spin_line_in(t, b)},
		# ... and a crash that leaves the nose pointing BACK up the course gets up facing the course way (not FAKIE)
		{"name": "circ_bail_face", "share": "circ_kick_pop", "circuit": ["THE DROP", 70.0, "THE BLOCKS", 0.0], "speed": 0.5, "auto": true, "late_row": true,
			"spawn_yaw": 180.0, "input": func(t, b): return _bail_face_in(t, b)},
		# DRIFT BOOST SPIKE (T 2026-12-10: "drift boost should be a faster top speed with a sharp short decline")
		{"name": "drift_spike", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 12.0, "late_row": true,
			"input": func(t, b): return _spike_in(t, b)},
		# SET CHANGES are SCRIPTED (T 2026-12-10): T's bail = a pop up the trench exit at 164 km/h, a free air into
		# the bank. A pop before a level change rides its line; an EARLY pop before THE LEDGE is caught onto its line.
		{"name": "circ_set_trench", "share": "circ_kick_pop", "circuit": ["THE TRENCH", 215.0, "THE TRENCH", 330.0], "speed": 45.0, "auto": true, "late_row": true,
			"input": func(t, b): return _set_pop_in(t, b, "THE TRENCH", 245.0, 8.0, 20.0)},
		{"name": "circ_set_ledge", "share": "circ_start", "circuit": ["THE DOME", 40.0, "THE BLOCKS", 30.0], "speed": 26.0, "auto": true, "late_row": true,
			"input": func(t, b): return _set_pop_in(t, b, "THE LEDGE", 0.0, 20.0, 32.0)},
		{"name": "rail_wide", "at": Vector3(SkatePark.RAIL_X + 2.2, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _rail_run(t, b, 2.0, false, 0.0, false)},
		# T 2026-12-14: "The magnet needs to be like 0.01 meters and very weak": 0.5 m beside = past the deck = no grind, no yank
		{"name": "rail_near", "at": Vector3(SkatePark.RAIL_X + 0.5, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _rail_run(t, b, 2.0, false, 0.0, false)},
		# ... and on the circuit a pop in the road's MIDDLE beside the DOME RAIL entry lane is a free ollie
		# a rail SIDE EXIT never flies into a near wall: DOME RAIL is 2.5 m from its barricade (T 2026-12-14)
		{"name": "circ_hop_wall", "share": "circ_plaza_pop", "circuit": ["THE SADDLE", 40.0, "THE DOME", 80.0], "speed": 26.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "drail_hopR")},
		{"name": "circ_hop_away", "share": "circ_hairpin", "circuit": ["THE SADDLE", 40.0, "THE DOME", 80.0], "speed": 26.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "drail_hopL")},
		{"name": "circ_entry_mid", "share": "circ_kick_pop", "circuit": ["THE SADDLE", 40.0, "THE DOME", 80.0], "speed": 26.0, "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "drail_mid")},
		# DRIFT BUTTON (T 2026-12-14: "I want a drift button"): held + a turn = drift, no brake; let go = the boost
		{"name": "drift_btn", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 12.0, "late_row": true,
			"input": func(t, _b): return Vector3(0, 1.0, 0) if t > 0.2 and t < 1.4 else Vector3.ZERO,
			"drift": func(t, _b): return t > 0.2 and t < 1.4},
		{"name": "drift_btn_none", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 12.0, "late_row": true,
			"input": func(_t, _b): return Vector3.ZERO,
			"drift": func(t, _b): return t > 0.2 and t < 1.4},
		{"name": "drift_btn_push", "at": Vector3(-60, 0.35, -40), "dir": Vector3.FORWARD, "speed": 12.0, "late_row": true,
			"input": func(t, _b): return Vector3(1.0, -1.0, 0) if t > 0.2 and t < 2.3 else Vector3.ZERO,
			"drift": func(t, _b): return t > 0.2 and t < 2.3},
		# AIR ROAD FOLLOW (2026-12-14): T's phone: an ollie mid drift-turn in THE BLOCKS flew straight into a wall
		{"name": "circ_drift_ollie", "share": "circ_hairpin", "circuit": ["THE BLOCKS", -10.0, "THE KICK", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "drift_ollie")},
		{"name": "circ_drift_ollie_off", "share": "circ_plaza_pop", "circuit": ["THE BLOCKS", -10.0, "THE KICK", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true, "road_follow": false,
			"input": func(t, b): return _circ_in(t, b, "drift_ollie")},
		# RAIL ENTRY LANES on THE PARK + THE BEAN (T 2026-12-14, the contact magnet): a pop IN a rail's painted lane
		# 0.25 m beside the rail (past the deck's reach) rides the set arc onto it; 0.6 m beside (out of the lane) = free
		{"name": "park_lane_in", "at": Vector3(SkatePark.RAIL_X + 0.25, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _rail_run(t, b, -1.0, false, 0.0, false)},
		{"name": "park_lane_out", "at": Vector3(SkatePark.RAIL_X + 0.6, 0.35, 15), "dir": Vector3.FORWARD, "speed": 0.0, "late_row": true,
			"input": func(t, b): return _rail_run(t, b, -1.0, false, 0.0, false)},
		{"name": "track_rail_lane", "track": [["main", -0.8, 0.6]], "speed": 15.0, "late_row": true,
			"input": func(t, b): return _entry_in(t, b, SkateTrack.BEAN_RAILS[0])},
		# THE SADDLE SET LINE (2026-12-14, T: "Ramps and set changes should have scripted not free jumps"): a pop
		# at the roof edge rides a short set hop that lands BEFORE hoop 1; the hoop chain still links (LINK burst).
		# At a boost speed (45 m/s) it still lands before hoop 1. An EARLY pop (over THE CLIMB's crossing) flies
		# into the zone and is caught onto the line.
		{"name": "circ_saddle_pop", "share": "circ_drop", "circuit": ["THE SADDLE", -40.0, "THE DOME", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _saddle_in(t, b, -3.0, 0.0)},
		{"name": "circ_saddle_fast", "share": "circ_drop_pop", "circuit": ["THE SADDLE", -50.0, "THE DOME", 0.0], "speed": 45.0, "auto": true, "late_row": true,
			"input": func(t, b): return _saddle_in(t, b, -3.0, 0.0)},
		{"name": "circ_saddle_early", "share": "circ_start", "circuit": ["THE SADDLE", -50.0, "THE DOME", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _saddle_in(t, b, -13.0, -9.0)},
		# --- TRICK CAP + RAMP CRASH (T 2026-12-15): a free air = 1 trick (2 after a full-charge pop); ramps no cap ---
		{"name": "cap_drop", "at": Vector3(-60, 26.0, -40), "dir": Vector3.FORWARD, "speed": 5.0, "late_row": true,
			"input": func(t, _b): return Vector3(0, 1.0 if t > 0.1 else 0.0, 0)},
		{"name": "cap_drop2", "at": Vector3(-60, 26.0, -40), "dir": Vector3.FORWARD, "speed": 5.0, "late_row": true,
			"input": func(t, b):
				b.trick_cap = SkateBoard.TRICKS_FULL      # what a full-charge pop sets (a drop has no pop)
				return Vector3(0, 1.0 if t > 0.1 else 0.0, 0)},
		{"name": "ramp_crash", "at": Vector3(0, 3.0, SkatePark.KICKER.z + 3.0), "dir": Vector3.FORWARD, "speed": 7.0, "late_row": true,
			"input": func(_t, _b): return Vector3.ZERO},
		# SWARM (T 2026-12-15: "swarm the stage with improvements and additions"): THE GAP on THE RISE's run-out (roll =
		# the low line, pop = the high line, THE PLANK = ride across + a pad, off THE PLANK mid-gap = the pit), HOOP CHAIN 2
		# on THE TRENCH's way out. Shared maps: each lane's map has no other board near it in its 9 s.
		{"name": "circ_gap_roll", "share": "circ_blocks", "circuit": ["THE RISE", 146.0, "THE TRENCH", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _gap_in(t, b, "roll")},
		{"name": "circ_gap_pop", "share": "circ_drop", "circuit": ["THE RISE", 146.0, "THE TRENCH", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _gap_in(t, b, "pop")},
		{"name": "circ_gap_plank", "share": "circ_kick_pop", "circuit": ["THE RISE", 146.0, "THE TRENCH", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _gap_in(t, b, "plank")},
		{"name": "circ_gap_fall", "share": "circ_plaza_pop", "circuit": ["THE RISE", 146.0, "THE TRENCH", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"drift": func(_t, b): return _gap_fall_drift(b),
			"input": func(t, b): return _gap_in(t, b, "fall")},
		{"name": "circ_hoops2", "share": "circ_drop", "circuit": ["THE TRENCH", 150.0, "THE CLIMB", 0.0], "speed": SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K), "auto": true, "late_row": true,
			"input": func(t, b): return _circ_in(t, b, "hoops")},
	]
	var park_n := specs.filter(func(x): return not x.get("origin", false) and not x.get("late_row", false)).size()   # a "late_row" lane sits past the grid: it never moves the others (a new row moved every lane and broke the big pipe)
	var gi := 0
	for i in specs.size():
		var sp: Dictionary = specs[i]
		var shared: Dictionary = _shared.get(sp.get("share", ""), {})   # SHARED circuit lane: a 2nd board on an
		var lane: Node3D                                                 # earlier lane's map + layer (32 layers max)
		if not shared.is_empty():
			lane = shared.node
		else:
			lane = Node3D.new()
			var rows := (park_n + LANE_COLS - 1) / LANE_COLS
			if sp.get("origin", false):               # THE PIN lanes: at the origin, each on its own physics layer
				lane.position = Vector3.ZERO
			else:
				lane.position = Vector3((gi % LANE_COLS - (LANE_COLS - 1) * 0.5) * LANE, 0, (gi / LANE_COLS - (rows - 1) * 0.5) * LANE)   # centred: 8 x 8 within 1.12 km
				gi += 1
			add_child(lane)
		var kk: float = sp.get("k", 1.0)
		var on_track := sp.has("track")
		var on_circ := sp.has("circuit")
		if on_track or on_circ:
			kk = SkateTrack.K
		var layout: Dictionary = shared.layout if not shared.is_empty() else (SkateTrack.build(lane, false) if on_track else (SkateCircuit.build_circuit(lane, false) if on_circ else SkatePark.build(lane, kk)))
		var b := SkateBoard.new()
		b.set_world_scale(kk)
		b.auto_accel = sp.get("auto", false)
		b.road_follow = sp.get("road_follow", true)
		b.autocorrect = sp.get("ac", true)
		b.ground_lock = sp.get("lock", true)
		if on_track:
			var rt := SkateTrack.route(sp.track)
			b.set_meta("route", rt)
			b.set_meta("doors", layout.doors)
			sp.at = rt[0] + Vector3.UP * 0.35
			sp.dir = Vector3(rt[1].x - rt[0].x, 0, rt[1].z - rt[0].z).normalized()
		if on_circ:
			var c_n: int = SkateCircuit.plan().pts.size()
			var crt := SkateCircuit.route_idx(SkateCircuit.at(sp.circuit[0], sp.circuit[1]), (SkateCircuit.at(sp.circuit[2], sp.circuit[3]) + 150) % c_n)   # +150 m: a lane that runs past its mark stays on a route (steer + off-road check)
			b.set_meta("route", crt)
			b.set_meta("cst", {})
			b.set_meta("layout", layout)
			var c_org: Vector3 = lane.position
			b.fwd_hint = func(wp: Vector3) -> Vector3: return SkateCircuit.road_dir_at(wp - c_org)
			b.air_carve = false                   # as the game: the line is SET in every air on THE CIRCUIT
			sp.at = crt[0] + Vector3.UP * 0.35
			sp.dir = Vector3(crt[1].x - crt[0].x, 0, crt[1].z - crt[0].z).normalized()
			sp.at += sp.dir.cross(Vector3.UP) * sp.get("spawn_side", 0.0)       # + = right of the road centre
			sp.dir = sp.dir.rotated(Vector3.UP, -deg_to_rad(sp.get("spawn_yaw", 0.0)))   # + = turned right
		if not shared.is_empty():
			b.collision_layer = shared.bits
			b.collision_mask = shared.bits
		elif kk != 1.0:                           # a scaled park (600 m floor) overlaps its neighbours:
			_k_layer += 1                         # it gets its own physics layer, so does its board
			_set_layer(lane, 1 << _k_layer)
			b.collision_layer = 1 << _k_layer
			b.collision_mask = 1 << _k_layer
			if on_circ:
				_shared[sp.name] = {"node": lane, "layout": layout, "bits": 1 << _k_layer}
		lane.add_child(b)
		for r in layout.rails:                    # grind lines + pads in WORLD coords
			var wpts := PackedVector3Array()
			for q in r.pts:
				wpts.append(q + lane.position)
			b.rails.append({"name": r.name, "kind": r.kind, "pts": wpts})
		for pd in layout.pads:
			b.pads.append({"aabb": AABB(pd.aabb.position + lane.position, pd.aabb.size), "dir": pd.dir, "speed": pd.speed, "add": pd.get("add", 0.0)})
		for hp in layout.get("hoops", []):
			var hpw: Dictionary = hp.duplicate()
			hpw.pos = hp.pos + lane.position
			b.hoops.append(hpw)
		for cr in layout.get("crests", []):
			var crw: Dictionary = cr.duplicate()
			crw.aabb = AABB(cr.aabb.position + lane.position, cr.aabb.size)
			b.crests.append(crw)
		for ln in layout.get("launchers", []):
			var lnw: Dictionary = ln.duplicate()
			lnw.aabb = AABB(ln.aabb.position + lane.position, ln.aabb.size)
			if ln.has("line"):                        # SCRIPTED LINE points are world points too
				var lw: Dictionary = ln.line.duplicate()
				for lk in ["pop", "roll"]:
					if ln.line.has(lk):
						lw[lk] = [ln.line[lk][0] + lane.position, ln.line[lk][1]]
				lw.centre = ln.line.centre + lane.position
				lnw.line = lw
			if ln.has("lane"):                        # a RAIL ENTRY lane: world points too
				lnw.lane = [ln.lane[0] + lane.position, ln.lane[1] + lane.position, ln.lane[2]]
			b.launchers.append(lnw)
		if sp.get("wall", false):
			var ws := SkatePark.wall_spot(SkatePark.BIG_HP - Vector3(SkatePark.BIG_HP_FLAT * 0.5, 0, 0), Vector3.LEFT, SkatePark.BIG_HP_R, SkatePark.BIG_HP_DROP_DEG)
			b.place_on_wall(lane.position + ws.pos, ws.wall_n, ws.dir)
		else:
			var jv := Vector3.ZERO if sp.name.begins_with("halfpipe") else _jit()   # the twin pair must stay identical
			if sp.name.ends_with("_k2") and _jits.has(sp.name.trim_suffix("_k2")):   # a scale twin: its base's nudge, x k
				jv = _jits[sp.name.trim_suffix("_k2")] * sp.get("k", 1.0)
			_jits[sp.name] = jv
			b.place(lane.position + sp.at + jv, sp.dir, sp.speed * (1.0 + jv.x / sp.get("k", 1.0) * 0.5))
		if sp.has("vel"):
			b.velocity = sp.vel
		b.flow = sp.get("flow", 0.0)
		if sp.has("trick_cap"):
			b.trick_cap = sp.trick_cap                # TRICK CAP lanes: the cap a full-charge pop would set
		b.boost_gauge = sp.get("flow", 0.0)
		var c := {"name": sp.name, "b": b, "input": sp.input, "t": 0.0, "lands": [], "takeoffs": [],
			"bails": 0, "peak": -INF, "min_y": INF, "max_speed": 0.0, "xs": [], "zs": [], "start": b.global_position,
			"lane": lane.position, "grounded_at_end": false, "door_hits": 0, "ys": [], "nose0": -b.board.z, "pops": [], "vel_05": Vector3.ZERO, "tbands": {}}
		b.landed.connect(func(_cl, _inf): c["ramp_air"] = c.get("ramp_air", false) or b._ramp_air)
		b.landed.connect(func(clean, info): c.lands.append({"clean": clean, "info": info, "t": c.t, "pos": b.global_position - lane.position}))
		b.took_off.connect(func(vert): c.takeoffs.append({"vert": vert, "t": c.t, "pos": b.global_position - lane.position, "v": b.velocity, "hang": b.hang_k}))
		c.bail_ts = []
		b.bailed.connect(func():
			c.bails += 1
			c.bail_ts.append(c.t))
		b.door_hit.connect(func(): c.door_hits += 1)
		c.launches = []
		b.launched.connect(func(): c.launches.append({"t": c.t, "pos": b.global_position - lane.position, "v": b.velocity}))
		b.popped.connect(func(late): c.pops.append({"late": late, "t": c.t, "grounded_before": b.grounded, "grinding": b.grinding}))
		c.hoops = []                              # THE R1-R6 KIT: hoop passes + speed pad bursts
		c.pad_hits = []
		b.hoop_passed.connect(func(ch, link, done): c.hoops.append({"chain": ch, "link": link, "done": done, "t": c.t, "speed": b.speed()}))
		b.pad_hit.connect(func(): c.pad_hits.append({"t": c.t, "speed": b.speed()}))
		c.lips = []
		c.drifts = []
		c.drift_t1 = []
		b.drift_boosted.connect(func(tier): c.drifts.append({"tier": tier, "t": c.t, "speed": b.speed()}))
		b.drift_charged.connect(func(tier): c.drift_t1.append({"tier": tier, "t": c.t}))
		b.lip_popped.connect(func(g, q): c.lips.append({"grade": g, "q": q, "t": c.t}))
		c.sp_pops = []                            # the pop velocity change (THE SPRING: straight up even when leaning)
		b.popped.connect(func(_late): c.sp_pops.append({"dv": b.velocity - c.get("prev_v", b.velocity), "lean": b.rail_lean, "grind": b.grinding or b._g_cd > 0.0, "t": c.t}))
		c.boost = sp.get("boost", func(_t, _b): return false)
		c.drift_in = sp.get("drift", func(_t, _b): return false)
		c.grinds = []
		c.grind_starts = []
		b.grind_started.connect(func(kind, rname): c.grind_starts.append({"kind": kind, "name": rname, "t": c.t, "v": b.velocity}))
		b.grind_ended.connect(func(info):
			info.v = b.velocity
			info.t_end = c.t
			c.grinds.append(info))
		c.score = SkateScore.new()
		c.score.attach(b)
		c.lost = []
		c.score.lost.connect(func(names): c.lost.append(names))
		cases.append(c)
	_run.call_deferred()

func _physics_process(dt: float) -> void:
	for c in cases:
		var b: SkateBoard = c.b
		c.score.tick(dt, b)
		var inp: Vector3 = c.input.call(c.t, b)
		b.in_push = inp.x
		b.in_turn = inp.y
		b.in_jump = inp.z > 0.5
		b.in_boost = c.boost.call(c.t, b)
		b.in_drift = c.drift_in.call(c.t, b)
		c.t += dt
		c.peak = maxf(c.peak, b.global_position.y)
		if c.t > SIM_TIME - 4.0:
			c["late_peak"] = maxf(c.get("late_peak", -INF), b.global_position.y)
		c.min_y = minf(c.min_y, b.global_position.y)
		if c.t < 3.2:
			c.max_speed = maxf(c.max_speed, b.speed())
		c["vmax_all"] = maxf(c.get("vmax_all", 0.0), b.speed())
		if c.t <= 1.05:
			c["speed_1s"] = b.speed()
		if c.t <= 0.5:
			c.vel_05 = b.velocity
		if not c.has("speed_after_land") and c.lands.any(func(x): return x.info.air > 0.2):
			c["speed_after_land"] = b.speed()
		c.xs.append(b.global_position.x - c.lane.x)
		c.zs.append(b.global_position.z - c.lane.z)
		c.ys.append(b.global_position.y - c.lane.y)
		if not b._trail_pts.is_empty():
			c.tbands[b.trail_band] = true
		if c.t > 0.5:
			c["min_speed"] = minf(c.get("min_speed", INF), b.speed())
		if c.name.begins_with("circ_") and b.grounded and not b.grinding:   # THE CIRCUIT: grounded = on the road
			var crt: PackedVector3Array = b.get_meta("route")
			var coff := SkateTrack.off_line(b.global_position - c.lane, crt)
			if coff > c.get("circ_off", 0.0):
				c["circ_off"] = coff
				c["circ_off_at"] = (b.global_position - c.lane).snapped(Vector3.ONE * 0.1)
		if c.name.begins_with("spring"):             # THE SPRING: lean (visual), roll (physics), climb, hop line
			var sp_l: Vector3 = b.global_position - c.lane - SkatePark.SPRING_C
			var sp_off := absf(Vector2(sp_l.x, sp_l.z).length() - SkatePark.SPRING_R)
			if b.grinding and b.grind_name == "SPRING" and sp_l.y > 1.5:
				c["lean_max"] = maxf(c.get("lean_max", 0.0), absf(b.rail_lean))
				c["roll_max"] = maxf(c.get("roll_max", 0.0), absf(b.board.x.y))
			if b.rail_hop:
				c["sp_hop_off"] = maxf(c.get("sp_hop_off", 0.0), sp_off)
				c["sp_hop_ticks"] = c.get("sp_hop_ticks", 0) + 1
			c["prev_v"] = b.velocity
		if b.rail_hop and not c.name.begins_with("spring"):
			c["hop_off_max"] = maxf(c.get("hop_off_max", 0.0), absf(b.global_position.x - c.lane.x - SkatePark.RAIL_X))
			c["hop_ticks"] = c.get("hop_ticks", 0) + 1
		if c.name == "rail_side" and not c.grinds.is_empty() and not b.grinding:
			c["side_off_max"] = maxf(c.get("side_off_max", 0.0), absf(b.global_position.x - c.lane.x - SkatePark.RAIL_X))
		if c.name.begins_with("cannon_"):              # TRICK CAMERA modes along a real air
			var cm_air := not b.grounded and not b.grinding and b.bail_t <= 0.0
			var cm := SkateTestScene.cam_air_mode(cm_air and not b.vert_air, b.set_arc, b.air_time, SkateTestScene.time_to_ground(SkateTestScene.ground_below(b), b.velocity.y) if cm_air else 0.0)
			if not c.has("cam_modes"):
				c["cam_modes"] = {}
			c.cam_modes[cm] = true
			if cm != "chase":
				c["cam_last_mode_t"] = c.t
		if not b.grounded and not b.grinding and b.air_time > 0.3:      # Riders: in the air the streak is gone
			c["air_ground_max"] = maxi(c.get("air_ground_max", 0), b._trail_pts.size())
			c["air_line_max"] = maxi(c.get("air_line_max", 0), b._line_pts.size())
		elif b.grounded and c.t > 1.0:
			c["ground_line_max"] = maxi(c.get("ground_line_max", 0), b._line_pts.size())
			c["ground_pts_max"] = maxi(c.get("ground_pts_max", 0), b._trail_pts.size())
		if not c.has("rig_poses"):                     # THE RIG: the poses each case shows, the pose just before each landing
			c["rig_poses"] = {}
			c["rig_land"] = []
			c["rig_nl"] = 0
		c.rig_poses[b.rig_pose] = c.rig_poses.get(b.rig_pose, 0) + 1
		if c.lands.size() > c.rig_nl:
			c.rig_nl = c.lands.size()
			if c.lands[-1].info.air > 0.5:
				c.rig_land.append(c.get("rig_prev", "ride"))
		c["rig_prev"] = b.rig_pose

## Local z of a board in its lane.
## --skjitter=SEED: nudge every start by up to JIT_M and its speed by up to JIT_M / 2 as a share (a margin audit:
## a check that flips under this is on a knife edge). 0 / absent = no jitter.
var _jrng: RandomNumberGenerator
const JIT_M := 0.05                    # jitter size (m); speed jitter = half of this as a share
var _jits := {}                        # case name -> its start nudge (scale twins reuse their base's)
func _jit() -> Vector3:
	if _jrng == null:
		_jrng = RandomNumberGenerator.new()
		_jrng.seed = 0
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--skjitter="):
				_jrng.seed = int(a.trim_prefix("--skjitter="))
	if _jrng.seed == 0:
		return Vector3.ZERO
	return Vector3(_jrng.randf_range(-JIT_M, JIT_M), 0.0, _jrng.randf_range(-JIT_M, JIT_M))

## Track cases: push, follow the route; door lanes: "with" the spin, "against" it, or "none" (centre).
func _track_in(b: SkateBoard, lane_mode: String) -> Vector3:
	var side := 0.0
	var lp: Vector3 = b.global_position - (b.get_parent() as Node3D).global_position
	for d in b.get_meta("doors"):
		if lane_mode != "none" and lp.distance_to(d.pos) < 45.0:
			side = SkateTrack.with_spin_side(d) * (1.0 if lane_mode == "with" else -1.0)
	return Vector3(1.0, SkateTrack.steer(b, b.get_meta("route"), (b.get_parent() as Node3D).global_position, false, side), 0)

## THE PIN cases: AUTO (no push), follow the route `side` m right; the left lane up to the fork (the u -1.95 kicker is inside).
func _pin_in(b: SkateBoard, side: float) -> Vector3:
	var org := (b.get_parent() as Node3D).global_position
	var lp: Vector3 = b.global_position - org
	if lp.z > -100.0 and lp.x < SkateTrack._main(SkateTrack.PIN_U[0]).x:
		side = -4.0
	return Vector3(0, SkateTrack.steer(b, b.get_meta("route"), org, false, side, 3 if absf(side) > 5.0 else 6), 0)

## THE CANNON: centre lane; `pop` holds the ollie to the kicker and lets go 0.1 s before the lip.
func _cannon_in(b: SkateBoard, pop: bool) -> Vector3:
	var org := (b.get_parent() as Node3D).global_position
	var lz: float = b.global_position.z - org.z
	var jump := 1.0 if pop and b.grounded and lz > SkateTrack.CANNON_Z - SkateTrack.KICK_L + b.speed() * 0.1 and lz < SkateTrack.CANNON_Z + 30.0 else 0.0
	return Vector3(0, SkateTrack.steer(b, b.get_meta("route"), org, false, 0.0, 6), jump)

## THE SPLIT: ride the outside lane (SPLIT_SIDE) into the split ramp. `pop`: hold the ollie on the
## way in, let go on the ramp (the lip pop waits for the lip). Then follow the route, centre lane.
func _split_in(b: SkateBoard, pop: bool) -> Vector3:
	var org := (b.get_parent() as Node3D).global_position
	var lp: Vector3 = b.global_position - org
	var foot := SkateTrack._main(SkateTrack.SPLIT_U)
	var before := (foot - lp).dot(SkateTrack.dir_at("main", SkateTrack.SPLIT_U)) > -SkateTrack.SPLIT_L
	var side := SkateTrack.SPLIT_SIDE if before else (0.0 if pop else 3.0)   # no pop: the inside lane (the dent kicker is outside)
	var jump := 0.0
	if pop and before and not b.get_meta("popped", false):
		jump = 1.0
		var along := (lp - foot).dot(SkateTrack.dir_at("main", SkateTrack.SPLIT_U))
		if along > SkateTrack.SPLIT_L - b.speed() * 0.1:   # let go 0.1 s before the lip (the pop waits for it)
			jump = 0.0
			b.set_meta("popped", true)
	return Vector3(1.0 if b.grounded else 0.0, SkateTrack.steer(b, b.get_meta("route"), org, false, side), jump)

## RUSH case: ollie every 1.5 s, spin a 180 in each air; log how long each 180 took.
func _rush_in(t: float, b: SkateBoard) -> Vector3:
	if b.grounded:
		b.set_meta("spun", false)
		return Vector3(0, 0, 1.0 if fmod(t, 1.5) > 0.1 and fmod(t, 1.5) < 0.45 else 0.0)
	if absf(b.air_spin) < PI:
		return Vector3(0, 1.0, 0)
	if not b.get_meta("spun", false):
		b.set_meta("spun", true)
		var log: Array = b.get_meta("t180", [])
		log.append(b.air_time)
		b.set_meta("t180", log)
	return Vector3.ZERO

## FLIP cases: push to the kicker, let go; in the air press flip `dir` until `amount` rad (less a snap).
## Kicker run, then spin (stick right) until the spin reaches `amount` (rad), then let go.
func _spin_to(t: float, b: SkateBoard, amount: float, stick := 1.0, rest := 0.0) -> Vector3:
	if b.grounded:
		return Vector3(1.0 if t < 1.8 else 0.0, 0, 0)
	return Vector3(0, stick if b.air_time > 0.08 and absf(b.air_spin) < amount and b.bail_t <= 0.0 else rest, 0)

## THE CIRCUIT lanes: follow the route (steer_seq keeps a progress index: THE BRIDGE sits over START).
## mode "pop": hold the ollie on the ledge run-up, let go at the lip (= THE DROP's set arc).
func _spin_line_in(t: float, b: SkateBoard) -> Vector3:
	if not b.grounded and b.air_time > 0.05 and not b.has_meta("h0"):
		b.set_meta("h0", Vector3(b.velocity.x, 0, b.velocity.z).normalized())
	if not b.grounded and b.air_time > 0.05:
		b.set_meta("h1", Vector3(b.velocity.x, 0, b.velocity.z).normalized())
		b.set_meta("spun", b.air_spin)
	var pop := 1.0 if t > 0.4 and b.grounded and not b.get_meta("popped", false) else 0.0
	if pop > 0.0:
		b.set_meta("popped", true)
	return Vector3(0, -1.0 if not b.grounded else 0.0, pop)    # hold LEFT the whole air

func _set_pop_in(t: float, b: SkateBoard, mark: String, m: float, d_lo: float, d_hi: float) -> Vector3:
	var org := (b.get_parent() as Node3D).global_position
	var dd := (SkateCircuit.pos(SkateCircuit.at(mark, m)) - (b.global_position - org)).length()
	var v := _circ_in(t, b, "")
	v.z = 0.0
	if b.grounded and dd > d_lo and dd < d_hi and not b.get_meta("popped", false):
		b.set_meta("popped", true)
		b.set_meta("pop_d", dd)
		v.z = 1.0
	if b.on_line:
		b.set_meta("lined", true)
	if not b.grounded and not b.on_line and b.get_meta("popped", false) and not b.get_meta("lined", false):
		b.set_meta("free_t", b.air_time)            # time flown FREE before the line caught it
	if not b.grounded:
		v.y = -1.0                                  # a spin held all air long (T spins left)
	return v

func _spike_in(t: float, b: SkateBoard) -> Vector3:
	if t > 2.3:
		var sv: Array = b.get_meta("sv", [])
		sv.append([t, b.speed()])
		b.set_meta("sv", sv)
	return Vector3(-1.0, 1.0, 0) if t > 0.2 and t < 2.3 else Vector3.ZERO

func _bail_face_in(t: float, b: SkateBoard) -> Vector3:
	if t > 0.3 and not b.get_meta("crashed", false):
		b.set_meta("crashed", true)
		b._bail(Vector3.ZERO)
	return Vector3.ZERO

func _circ_in(_t: float, b: SkateBoard, mode: String) -> Vector3:
	var org := (b.get_parent() as Node3D).global_position
	var lp0 := b.global_position - org
	var side := 0.0
	var jump := 0.0
	if mode == "drail" or mode == "drail_mid" or mode.begins_with("drail_hop"):   # DOME RAIL: line up in its ENTRY LANE, ollie once before its start
		var si := SkateCircuit.at(SkateCircuit.RAILS[4][1], SkateCircuit.RAILS[4][2])
		var s_al := (lp0 - SkateCircuit.pos(si)).dot(SkateCircuit.dir(si))
		side = SkateCircuit.RAILS[4][4] if s_al > -45.0 and s_al < 150.0 and mode != "drail_mid" else 0.0
		jump = 1.0 if b.grounded and s_al > -9.0 and s_al < -3.0 and not b.get_meta("popped", false) else 0.0
		if jump > 0.0:
			b.set_meta("popped", true)
	if mode == "wall":                           # THE TRENCH: steer up its right wall once, mid-way (TRENCH RAIL is on the left)
		var wi := SkateCircuit.at("THE TRENCH", 110.0)
		var w_al := (lp0 - SkateCircuit.pos(wi)).dot(SkateCircuit.dir(wi))
		side = 14.0 if w_al > -20.0 and w_al < 0.0 else 0.0
	if mode == "wallhug":                        # THE DROP straight: steer hard at the right barricade (past it)
		var wh := SkateCircuit.at("THE DROP", 60.0)
		var wh_al := (lp0 - SkateCircuit.pos(wh)).dot(SkateCircuit.dir(wh))
		side = 16.0 if wh_al > 0.0 and wh_al < 55.0 else 0.0
	if mode == "hoops":                          # the HOOP chain: thread each ring (its side of the road)
		var hs := SkateCircuit.hoop_side(lp0)
		side = 0.0 if is_nan(hs) else hs
	var turn := SkateCircuit.steer_seq(b, b.get_meta("route"), org, b.get_meta("cst"), side, 10 if mode.begins_with("drift") else clampi(int(b.speed() * 0.4), 10, 24))   # (drift lanes: the 10-point aim the drift tests were tuned on)
	if mode == "kickspin" and not b.grounded and b.air_time > 0.1 and b.air_time < 0.8:
		turn = 1.0                                 # a spin held on the line: it must not move the line
	if mode == "drift_ollie":                    # drift a turn, then OLLIE mid-drift (a free air over the bend)
		var dro := SkateCircuit.drift_input(b, lp0, turn)
		if b.drifting and b.drift_t > 0.35 and not b.has_meta("dro_t"):
			b.set_meta("dro_t", _t)
		if b.has_meta("dro_t") and _t - float(b.get_meta("dro_t")) < 0.1:
			return Vector3(0, turn, 1.0)           # a quick press = an ollie
		if not is_nan(dro.x) and not b.has_meta("dro_t"):
			return Vector3(dro.x, dro.y, 0.0)
	if mode == "drift":                          # every TURN piece in a drift (SkateCircuit.drift_input)
		var dr := SkateCircuit.drift_input(b, lp0, turn)
		if OS.has_environment("SKDBG") and Engine.get_physics_frames() % 6 == 0:
			print("DR t %.2f p %s v %.1f g %s d %s tier %d in %s steer %.2f" % [_t, lp0.snapped(Vector3.ONE * 0.1), b.speed(), b.grounded, b.drifting, b.drift_tier, dr, turn])
		if not is_nan(dr.x):
			return Vector3(dr.x, dr.y, 0.0)
	if (mode == "pop") and b.grounded:
		var li := SkateCircuit.at("THE LEDGE")
		var along := (b.global_position - org - SkateCircuit.pos(li)).dot(SkateCircuit.dir(li))
		jump = 1.0 if along > -12.0 and along < -b.speed() * 0.03 else 0.0
	if (mode == "kick" or mode == "kickspin") and b.grounded:   # hold on the kicker run-up, let go at the lip (a lip pop)
		for kk in (b.get_meta("layout") as Dictionary).kickers:
			var ka: float = (b.global_position - org - kk.lip).dot(kk.dir)
			if ka > -(SkateTrack.KICK_L + 10.0) and ka < -b.speed() * 0.03:
				jump = 1.0
	if mode.begins_with("drail_hop") and b.grinding and b.grind_name == "DOME RAIL" and b.grind_time > 1.0 and not b.get_meta("hop_done", false):
		var hsg := 1.0 if mode == "drail_hopR" else -1.0   # a SIDE EXIT: the stick held to one side at the hop
		turn = hsg
		jump = 1.0 if b.grind_time < 1.15 else 0.0
		if jump == 0.0:
			b.set_meta("hop_done", true)
			b.set_meta("hop_right", (b.board.x * hsg).dot(SkateCircuit.road_dir_at(lp0).cross(Vector3.UP)))   # > 0 = toward DOME RAIL's wall
	return Vector3(0, turn, jump)

## The stick HELD the whole air (never let go): a phone player who keeps the thumb on.
func _spin_hold(t: float, b: SkateBoard, stick: float) -> Vector3:
	if b.grounded:
		return Vector3(1.0 if t < 1.8 else 0.0, 0, 0)
	return Vector3(0, stick if b.air_time > 0.08 and b.bail_t <= 0.0 else 0.0, 0)

func _flip_in(t: float, b: SkateBoard, dir: float, amount: float) -> float:
	if b.grounded:
		return 1.0 if t < 1.8 else 0.0
	if b.air_time > 0.08 and absf(b.air_flip) < amount - 0.3:
		return dir
	return 0.0

## CATCH cases: an ollie, a 90 (a sure bail), then ONE ollie tap `lead` s before the ground.
func _catch_in(t: float, b: SkateBoard, lead: float) -> Vector3:
	var jump := 1.0 if t > 0.3 and t < 0.8 else 0.0
	if b.grounded or t < 0.8:
		return Vector3(0, 0, jump)
	var turn := 1.0 if absf(b.air_spin) < PI * 0.5 else 0.0
	var tap := 0.0
	if b.velocity.y < 0.0 and not b.get_meta("tapped", false) and b.global_position.y - 0.35 < -b.velocity.y * lead:
		b.set_meta("tapped", true)
		tap = 1.0
	return Vector3(0, turn, tap)

var _k_layer := 0
var _shared := {}                       # circuit lanes a later lane may "share" (name -> node, layout, layer bits)
func _set_layer(n: Node, bits: int) -> void:
	if n is CSGShape3D:
		n.collision_layer = bits
		n.collision_mask = bits
	elif n is CollisionObject3D:
		n.collision_layer = bits
		n.collision_mask = bits
	for ch in n.get_children():
		_set_layer(ch, bits)

func _lz3(b: SkateBoard) -> Vector3:
	return (b.global_position - b.get_parent().global_position).snapped(Vector3(0.1, 0.1, 0.1))

## THE SPRING hop lane: on the spring, one hop low in turn 1 (stick neutral); else the rail approach.
func _spring_hop_in(t: float, b: SkateBoard, lo := 2.0, hi := 2.4) -> Vector3:
	if b.rail_hop:
		b.set_meta("hopped", true)
	if b.grinding:
		var y: float = b.global_position.y - (b.get_parent() as Node3D).global_position.y
		return Vector3(0, 0, 1.0 if not b.has_meta("hopped") and y > lo and y < hi else 0.0)
	return _rail_run(t, b, SkatePark.SPRING_C.z + SkatePark.SPRING_LEAD + 7.0, false, 0.0, false)

func _lz(b: SkateBoard) -> float:
	return b.global_position.z - b.get_parent().global_position.z

## How many grinds this board finished (for input scripts).
func c_ended(b: SkateBoard) -> int:
	for c in cases:
		if c.b == b:
			return c.grinds.size()
	return 0

## Rail approach: push, hold the ollie, release once local z < pop_z; spin `spin` rad in the
## air; balance (or not) on the line; `pop_mid` = ollie off the line after 0.8 s of grind.
func _rail_run(t: float, b: SkateBoard, pop_z: float, bal: bool, spin: float, pop_mid: bool) -> Vector3:
	if b.grinding:
		var j := 1.0 if pop_mid and b.grind_time < 0.8 else 0.0
		return Vector3(0, SkateTestScene.balance_input(b) if bal else 0.0, j)
	var turn := 1.0 if spin > 0.0 and not b.grounded and t > 0.5 and b.air_time < SkateBoard.wind_time(spin, SkateBoard.SPIN_RATE) and c_ended(b) == 0 else 0.0
	var jump := 1.0 if t > 0.4 and _lz(b) > pop_z and t < 4.0 and b.grounded else 0.0
	return Vector3(1.0 if t < 1.6 else 0.0, turn, jump)

func _run() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	while cases[0].t < SIM_TIME:              # SIMULATED time, not wall time: a slow CI runner
		await get_tree().physics_frame        # drops physics ticks under load (a real-time timer
	await get_tree().physics_frame            # then ended the run early)
	for c in cases:
		c.grounded_at_end = c.b.grounded
	_checks()
	print("SKATE TEST: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func _case(name: String) -> Dictionary:
	for c in cases:
		if c.name == name:
			return c
	return {}

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", what)

func _first_land(c: Dictionary) -> Dictionary:
	for l in c.lands:
		if l.info.air > 0.2:
			return l
	return {}

func _checks() -> void:
	var c := _case("flat_ollie")
	var l := _first_land(c)
	print("flat_ollie: peak %.2f m, land %s" % [c.peak - c.start.y, str(l.get("info", {}))])
	check(c.peak - c.start.y > 1.1, "a charged ollie on the flat clears 1.1 m (exaggerated)")
	check(c.peak - c.start.y < 2.6, "a flat ollie stays under 2.6 m (slightly, not wildly, exaggerated)")
	check(not l.is_empty() and l.clean, "a flat ollie lands clean")
	check(c.grounded_at_end and c.bails == 0, "after the ollie the board rolls on")

	c = _case("push_max")
	print("push_max: max speed %.2f" % c.max_speed)
	check(c.max_speed > SkateBoard.PUSH_MAX - 0.5 and c.max_speed < SkateBoard.PUSH_MAX + 0.6, "pushing tops out at PUSH_MAX on the flat")

	c = _case("kicker")
	l = _first_land(c)
	print("kicker: takeoffs %s  land %s" % [str(c.takeoffs.map(func(x): return x.pos)), str(l.get("info", {}))])
	check(not c.takeoffs.is_empty(), "the kicker launches the board")
	check(not l.is_empty() and l.info.air > 0.5, "kicker air time over 0.5 s")
	check(not l.is_empty() and l.clean, "kicker air lands clean with no input")
	check(not l.is_empty() and l.pos.z < SkatePark.KICKER.z - SkatePark.KICKER_L - 2.0, "the board lands well past the kicker lip")

	c = _case("gap")
	l = _first_land(c)
	print("gap: takeoffs %s lands %s min_y %.2f max speed %.1f peak %.2f end %s" % [str(c.takeoffs.map(func(x): return x.pos)), str(c.lands.map(func(x): return [x.pos, x.info.air, x.clean])), c.min_y, c.max_speed, c.peak, str(c.b.global_position)])
	var land_start := SkatePark.GAP_LAUNCH_Z - SkatePark.GAP_L - SkatePark.GAP
	check(not l.is_empty() and l.pos.z < land_start + 0.2, "full push clears the gap")
	check(not l.is_empty() and l.pos.y > 0.4, "the gap landing is on the landing ramp, not the floor")
	check(not l.is_empty() and l.clean, "the gap landing is clean")
	check(c.min_y > 0.2, "the board never drops into the gap")

	c = _case("quarter")
	var vert_t: Array = c.takeoffs.filter(func(x): return x.vert)
	l = _first_land(c)
	print("quarter: peak %.2f (lip %.2f) takeoffs %d vert %d land %s" % [c.peak, SkatePark.QP_R * (1.0 - cos(deg_to_rad(SkatePark.QP_DEG))), c.takeoffs.size(), vert_t.size(), str(l.get("info", {}))])
	check(vert_t.size() >= 1, "the quarter pipe gives a VERT air")
	check(c.peak > SkatePark.QP_R * (1.0 - cos(deg_to_rad(SkatePark.QP_DEG))) + 0.5, "vert air clears the lip by 0.5 m")
	check(not l.is_empty() and l.clean, "vert air lands back on the ramp clean")
	check(c.zs[-1] > SkatePark.NORTH_QP_Z + 6.0 and c.grounded_at_end, "after the vert air the board rides back out (fakie)")
	check(c.bails == 0, "no bail on the quarter pipe")

	c = _case("halfpipe")
	var crossings := 0
	for i in range(1, c.xs.size()):
		if signf(c.xs[i] - SkatePark.HP_X) != signf(c.xs[i - 1] - SkatePark.HP_X):
			crossings += 1
	print("halfpipe: crossings %d, bails %d, peak %.2f, x range %.1f..%.1f" % [crossings, c.bails, c.peak, c.xs.min(), c.xs.max()])
	check(crossings >= 3, "the half pipe swings the board back and forth (3+ crossings)")
	check(c.bails == 0, "no bail in the half pipe with no input")
	check(c.xs.min() > SkatePark.HP_X - 12.0 and c.xs.max() < SkatePark.HP_X + 12.0, "the board stays inside the half pipe")

	c = _case("spin180")
	l = _first_land(c)
	print("spin180: land %s" % str(l.get("info", {})))
	check(not l.is_empty() and l.info.spin == 180, "a held spin counts as a 180")
	check(not l.is_empty() and l.clean, "a 180 lands clean (fakie)")
	check(not l.is_empty() and l.info.grade != "SKETCHY", "air line control does not spoil a full-input spin (board turns with the line)")
	var f180_nose: Vector3 = -(c.b.board.z as Vector3)
	print("spin180: turned round %d, fakie %s, nose . motion %.2f" % [c.b.turned_round, str(c.b.fakie), f180_nose.dot(c.b.velocity.normalized()) if c.b.speed() > 0.5 else 1.0])
	check(c.b.speed() < 0.5 or (c.b.turned_round >= 1 and not c.b.fakie and f180_nose.dot(c.b.velocity.normalized()) > 0.9), "FORWARD LOCK (T 2026-12-14): a 180 lands tail first, the board turns round at once and rides on FORWARD (beam ports at both ends)")

	c = _case("sideways_bail")
	print("sideways_bail: bails %d, lands %s" % [c.bails, str(c.lands.map(func(x): return x.clean))])
	check(c.bails == 1, "landing 90 deg sideways is a bail")
	check(c.grounded_at_end and c.b.bail_t <= 0.0, "after the bail the board is back up and grounded")

	var twin := _case("halfpipe_twin")
	var saves := 0
	for cc in cases:
		saves += (cc.b as SkateBoard).seam_saves
	print("halfpipe_twin: end x %.3f vs %.3f  (seam saves, all lanes: %d)" % [twin.xs[-1], _case("halfpipe").xs[-1], saves])
	check(absf(twin.xs[240] - _case("halfpipe").xs[240]) < 0.01, "the same run in another lane: identical for 4 s (no position-dependent physics)")
	check(absf(twin.xs[-1] - _case("halfpipe").xs[-1]) < 1.0, "... and within 1 m after 9 s (swings grow tiny float differences; 4 m before the seam guard)")
	var hp_peak: float = _case("halfpipe").late_peak
	c = _case("pump_timed")
	print("pump_timed: late peak %.2f vs no input %.2f" % [c.late_peak, hp_peak])
	check(c.late_peak > hp_peak + 0.5, "pumping on the way down builds height in the half pipe")
	c = _case("pump_wrong")
	print("pump_wrong: late peak %.2f vs no input %.2f" % [c.late_peak, hp_peak])
	check(c.late_peak < hp_peak + 0.1, "holding push on the way UP adds nothing (pump needs timing)")

	var kick_peak: float = _case("kicker").peak
	c = _case("late_pop")
	print("late_pop: pops %s peak %.2f vs kicker %.2f" % [str(c.pops), c.peak, kick_peak])
	check(c.pops.size() >= 1 and c.pops[0].late, "releasing just after the lip = a late (coyote) pop")
	check(c.peak > kick_peak + 0.8, "a late pop off the kicker goes higher than no pop")

	c = _case("buffer")
	print("buffer: pops %s lands %s" % [str(c.pops), str(c.lands.map(func(x): return [x.t, x.info.grade]))])
	check(c.pops.size() >= 2, "an early release before the landing pops on the landing (buffer)")

	c = _case("sketchy")
	l = _first_land(c)
	print("sketchy: land %s speed after %.2f" % [str(l.get("info", {})), c.b.speed()])
	check(not l.is_empty() and l.clean and l.info.grade == "SKETCHY", "a 40 deg off landing is clean but SKETCHY")
	check(c.b.speed() < 8.0 * SkateBoard.SKETCHY_KEEP + 0.3, "SKETCHY costs speed")
	check(_case("flat_ollie").lands.any(func(x): return x.info.grade == "PERFECT"), "a straight flat ollie lands PERFECT")

	c = _case("air_carve")
	var h0: Vector3 = Vector3(c.vel_05.x, 0, c.vel_05.z)
	var turned_air := rad_to_deg(Vector3.FORWARD.angle_to(h0))
	print("air_carve: line bent %.1f deg" % turned_air)
	check(turned_air < 2.0, "a turn in the air does NOT bend the line (the line is SET in every air, T 2026-12-14)")

	var far := 0.0
	for cc in cases:
		var bb: SkateBoard = cc.b
		far = maxf(far, bb.render_pos().distance_to(bb.global_position) - bb.velocity.length() / float(Engine.physics_ticks_per_second))
	print("render offset max past one tick %.3f" % far)
	check(far < 0.1, "the drawn skater stays within one tick of the body (interpolation; a tick is speed / tick rate: 0.6 m at 37 m/s)")
	check((_case("kicker").b as SkateBoard).get_node("Visual").top_level, "the visual is top level (drawn interpolated)")

	_checks_pass3()
	_checks_pass4()
	_checks_arcs()
	_checks_circuit()
	_checks_run()

	_checks_entry()
	_checks_rig()
	_checks_trick_cap()
	_checks_swarm()
	_checks_dress()

	c = _case("carve")
	var nose: Vector3 = -(c.b as SkateBoard).board.z
	var turned := rad_to_deg(c.nose0.signed_angle_to(nose, Vector3.UP))
	print("carve: turned %.1f deg, speed after 1 s %.2f" % [turned, c.speed_1s])
	check(turned < -90.0 and turned > -180.0, "one second of right carve turns 90-180 deg to the right")
	check(c.speed_1s > 7.0, "a 1 s carve keeps most of the speed (8 -> over 7 m/s)")

func _checks_pass3() -> void:
	var c := _case("grind_flat")
	print("grind_flat: starts %s grinds %s score %d lands %s" % [str(c.grind_starts.map(func(x): return [x.kind, x.name])), str(c.grinds.map(func(x): return [x.kind, snappedf(x.dist, 0.1), x.bailed])), c.score.score, str(c.lands.map(func(x): return [snappedf(x.t, 0.01), x.info.grade]))])
	check(c.grind_starts.size() >= 1 and c.grind_starts[0].name == "FLAT RAIL" and c.grind_starts[0].kind == "50-50", "an ollie onto the flat rail locks a 50-50")
	check(c.grinds.size() >= 1 and not c.grinds[0].bailed and c.grinds[0].dist > 25.0, "with balance input the 50-50 rides the whole rail (> 25 m)")
	check(c.lands.any(func(x): return x.t > 2.0 and x.clean), "after the rail end the board lands clean")
	check(c.score.score + c.score.combo_pts > 0, "a grind + landing scores (banked, or still in the live combo: the faster rail now chains into the HIGH RAIL)")
	check(c.bails == 0, "no bail on the flat rail with balance")

	c = _case("grind_nobal")
	print("grind_nobal: grinds %s bails %d" % [str(c.grinds.map(func(x): return [snappedf(x.time, 0.01), x.bailed])), c.bails])
	check(c.grinds.size() >= 1 and not c.grinds[0].bailed and c.bails == 0, "TRUCKS LOCK (T): no balance input still rides the rail, no bail")

	c = _case("boardslide")
	print("boardslide: starts %s" % str(c.grind_starts.map(func(x): return x.kind)))
	check(c.grind_starts.size() >= 1 and c.grind_starts[0].kind == "BOARDSLIDE", "a 90 deg board onto the rail = BOARDSLIDE")
	check(c.grinds.size() >= 1 and not c.grinds[0].bailed, "a balanced boardslide rides out")

	var rwc := _case("rail_wide")
	print("rail_wide: pops %d grinds %d" % [rwc.pops.size(), rwc.grinds.size()])
	check(rwc.pops.size() >= 1 and rwc.grinds.is_empty(), "LESS RAIL MAGNET: an ollie 2.2 m beside a rail does not get pulled onto it (T 2026-12-14)")
	var rnc := _case("rail_near")
	var rn_dx: float = rnc.b.global_position.x - rnc.lane.x - (SkatePark.RAIL_X + 0.5)
	print("rail_near: pops %d grinds %d | sideways drift %.3f m" % [rnc.pops.size(), rnc.grinds.size(), rn_dx])
	check(rnc.pops.size() >= 1 and rnc.grinds.is_empty() and absf(rn_dx) < 0.1, "CONTACT MAGNET: an ollie 0.5 m beside a rail (past the deck) is not grabbed or pulled sideways (T: 0.01 m)")
	check(SkateBoard.GRIND_SNAP <= 0.011 and SkateBoard.GRIND_ASSIST_R <= 0.011 and SkateBoard.GRIND_ASSIST_K <= 2.0, "CONTACT MAGNET: the grind reach is the deck + 0.01 m, the air nudge is weak, neither scales with the world")
	c = _case("rail_pop")
	print("rail_pop: pops %s grinds %s" % [str(c.pops), str(c.grinds.map(func(x): return snappedf(x.dist, 0.1)))])
	check(c.grinds.size() >= 1 and c.pops.any(func(x): return absf(x.t - c.grinds[0].t_end) < 0.02), "an ollie mid-grind pops off the line")
	check(c.grinds.size() >= 1 and c.grinds[0].dist < 20.0 and not c.grinds[0].bailed, "the pop ends the grind early, no bail")

	c = _case("combo_lost")
	print("combo_lost: lost %s bails %d score %d" % [str(c.lost), c.bails, c.score.score])
	check(c.bails >= 1 and c.lost.size() >= 1 and "50-50" in c.lost[0], "grind, then a sideways landing = bail, the combo is LOST")
	check(c.score.score == 0, "a lost combo banks nothing")

	c = _case("kink")
	print("kink: max speed %.1f starts %s grinds %s" % [c.max_speed, str(c.grind_starts.map(func(x): return x.name)), str(c.grinds.map(func(x): return [snappedf(x.dist, 0.1), x.bailed]))])
	check(c.max_speed > 15.0, "the boost pad pushes the speed past 15 m/s")
	check(c.grinds.size() >= 1 and c.grinds[0].name == "KINK RAIL" and c.grinds[0].dist > 25.0 and not c.grinds[0].bailed, "the kink rail carries over both kinks (> 25 m)")

	c = _case("curve")
	var cv := 0.0
	if c.grinds.size() >= 1 and c.grind_starts.size() >= 1:
		var v0: Vector3 = c.grind_starts[0].v
		var v1: Vector3 = c.grinds[0].v
		cv = rad_to_deg(Vector3(v0.x, 0, v0.z).angle_to(Vector3(v1.x, 0, v1.z)))
	print("curve: grinds %s turned %.0f deg" % [str(c.grinds.map(func(x): return [x.name, snappedf(x.dist, 0.1), x.bailed])), cv])
	check(c.grinds.size() >= 1 and c.grinds[0].name == "CURVE RAIL" and c.grinds[0].dist > 35.0, "the curved rail grinds most of the half circle (> 35 m)")
	check(cv > 150.0, "the curved rail turns the board round (> 150 deg)")

	c = _case("ledge")
	print("ledge: starts %s grinds %s" % [str(c.grind_starts.map(func(x): return [x.kind, x.name])), str(c.grinds.map(func(x): return snappedf(x.dist, 0.1)))])
	check(c.grind_starts.size() >= 1 and c.grind_starts[0].name == "LEDGE", "an ollie onto the ledge grinds its edge")

	c = _case("high_rail")
	print("high_rail: takeoffs %s starts %s grinds %s" % [str(c.takeoffs.map(func(x): return x.pos)), str(c.grind_starts.map(func(x): return x.name)), str(c.grinds.map(func(x): return [snappedf(x.dist, 0.1), x.bailed]))])
	check(c.grind_starts.size() >= 1 and c.grind_starts[0].name == "HIGH RAIL", "the kicker launches the board onto the 1.6 m rail (no ollie)")

	c = _case("mega")
	var ml := {}
	var kick_t := INF
	for tk in c.takeoffs:
		if tk.pos.z < SkatePark.MEGA_KICK_Z:
			kick_t = minf(kick_t, tk.t)
	for ld in c.lands:
		if ld.t > kick_t:
			ml = ld
			break
	var mgap_end := SkatePark.MEGA_KICK_Z - SkatePark.MEGA_KICK_L - SkatePark.MEGA_GAP
	print("mega: tk %s\nmega: takeoffs %s land %s at %s max speed %.1f" % [str(c.takeoffs.map(func(x): return [snappedf(x.t,0.01), x.v.snapped(Vector3.ONE*0.1), snappedf(x.hang,0.01)])), str(c.takeoffs.map(func(x): return x.pos.snapped(Vector3.ONE * 0.1))), str(ml.get("info", {})), str(ml.get("pos", "")), c.max_speed])
	check(not ml.is_empty() and ml.info.air > 1.5, "the mega ramp gives over 1.5 s of air")
	check(not ml.is_empty() and ml.pos.z < mgap_end and ml.pos.y > 0.4, "the mega jump clears the gap onto the landing ramp")
	check(not ml.is_empty() and ml.clean, "the mega landing is clean")
	check(not ml.is_empty() and ml.info.height > 3.0, "mega air: over 3.0 m above the lip (exaggerated; the drop-in bumps move it +-0.3 m, so no tight line)")

	c = _case("bigpipe")
	var lip := SkatePark.BIG_HP_R * (1.0 - cos(deg_to_rad(SkatePark.BIG_HP_DEG)))
	var verts: Array = c.takeoffs.filter(func(x): return x.vert)
	print("bigpipe: vert airs %d peak %.2f (lip %.2f) bails %d" % [verts.size(), c.peak, lip, c.bails])
	check(verts.size() >= 2, "the big half pipe gives vert airs on both walls")
	check(c.peak > lip + 2.5, "pumped big pipe airs go 2.5 m over the lip (exaggerated)")
	check(c.bails == 0, "no bail in the big pipe")

	c = _case("spine")
	var sl := _first_land(c)
	print("spine: x %.1f..%.1f takeoffs %s land %s" % [c.xs.min(), c.xs.max(), str(c.takeoffs.map(func(x): return [x.vert, x.pos.snapped(Vector3.ONE * 0.1)])), str(sl.get("info", {}))])
	check(c.xs.min() < SkatePark.SPINE.x - 2.0, "the board transfers over the spine")
	check(not sl.is_empty() and sl.clean and not sl.info.vert, "the spine transfer is a clean (not vert) air")

	c = _case("score_360")
	print("score_360: score %d" % c.score.score)
	check(c.score.score >= 300, "a kicker 360 banks a score")


func _checks_pass4() -> void:
	var kick_pk: float = _case("kicker").peak
	var c := _case("lip_perfect")
	var lp := _first_land(c)
	print("lip_perfect: lips %s peak %.2f (kicker %.2f, late pop %.2f) land %s speed after %.2f" % [str(c.lips), c.peak, kick_pk, _case("late_pop").peak, str(lp.get("info", {})), c.b.speed()])
	check(c.lips.size() == 1 and c.lips[0].grade == "PERFECT", "a release just before the kicker lip waits for it = PERFECT POP")
	check(c.peak > _case("late_pop").peak + 0.2, "a PERFECT lip pop goes higher than a late pop")
	check(not lp.is_empty() and lp.clean and SkateBoard.RANKS.find(lp.info.rank) >= 3, "a PERFECT lip pop lands rank A+ or better")
	check(not lp.is_empty() and c.speed_after_land >= SkateBoard.RANK_SPEED[SkateBoard.RANKS.find(lp.info.rank)] - 0.3, "the rank sets the minimum exit speed")
	check(c.b.flow > 0.0, "a ranked landing fills FLOW")

	c = _case("lip_too_early")
	print("lip_too_early: lips %s pops %d peak %.2f" % [str(c.lips), c.pops.size(), c.peak])
	check(c.lips.is_empty() and c.pops.size() >= 1, "a release far below the lip times out = a plain ramp ollie, no lip pop")
	check(c.peak < _case("lip_perfect").peak - 0.3, "too early pops lower than a PERFECT lip pop")

	c = _case("late_pop")
	print("late_pop: lips %s" % str(c.lips))
	check(c.lips.size() == 1 and c.lips[0].grade != "PERFECT", "a coyote pop after the lip is a timed lip pop, not PERFECT")

	var flat_l := _first_land(_case("flat_ollie"))
	check(not flat_l.is_empty() and SkateBoard.RANKS.find(flat_l.info.rank) <= 1, "a plain flat ollie ranks C or B (no free speed)")
	check(SkateBoard.rank_of({"air": 1.0, "height": 2.0, "spin": 720, "grade": "SKETCHY", "lip": 1.0}) == 0, "SKETCHY = rank C")
	check(SkateBoard.rank_of({"air": 2.5, "height": 5.0, "spin": 360, "grade": "PERFECT", "lip": 1.0}) == 6, "a long PERFECT lip-popped 360 = rank X")

	check(SkateBoard.push_accel(1.0) > SkateBoard.push_accel(6.0) and SkateBoard.push_accel(6.0) > SkateBoard.push_accel(10.0), "push tiers: hard from a stand, a creep near the top")
	check(SkateBoard.push_accel(SkateBoard.PUSH_MAX) == 0.0, "no push past PUSH_MAX")
	print("push_max: speed at 1 s %.2f" % _case("push_max").speed_1s)
	check(_case("push_max").speed_1s > 9.0, "tiered push: over 9 m/s after 1 s from a stand")

	c = _case("boost")
	print("boost: max speed %.2f flow %.1f" % [c.max_speed, c.b.flow])
	check(c.max_speed > SkateBoard.BOOST_SPEED - 1.5, "a FLOW boost dashes to near BOOST_SPEED")
	check(absf(c.b.boost_gauge - (100.0 - SkateBoard.BOOST_COST)) < 0.01, "a boost spends BOOST_COST from the BOOST gauge")
	check(c.b.flow >= 100.0 - 0.01, "a boost never spends FLOW (T: \"boosting doesn't drain flow only boost gauge\")")
	c = _case("boost_empty")
	print("boost_empty: max speed %.2f" % c.max_speed)
	check(c.max_speed < 6.5 and c.b.boost_gauge == 20.0, "under BOOST_COST: no boost")
	var bc := _case("boost_chain")
	var bl := _case("boost_late")
	print("boost_chain: max %.2f chain %d flow %.0f | boost_late: max %.2f chain %d" % [bc.max_speed, bc.b.boost_chain, bc.b.flow, bl.max_speed, bl.b.boost_chain])
	check(bc.b.boost_chain == 1 and bc.max_speed > SkateBoard.BOOST_SPEED + 1.5, "BOOST CHAIN: a boost during a dash goes past BOOST_SPEED")
	check(bc.max_speed < SkateBoard.CHAIN_MAX + 0.5 and absf(bc.b.boost_gauge - (100.0 - 2.0 * SkateBoard.BOOST_COST)) < 0.01, "BOOST CHAIN: ... under CHAIN_MAX, and each boost pays")
	check(bl.b.boost_chain == 0 and bl.max_speed < SkateBoard.BOOST_SPEED + SkateBoard.BOOST_ADD + 0.5, "BOOST CHAIN: a boost long after the dash is a plain boost (it ADDS BOOST_ADD once, no chain)")
	var gd := _case("grind_dash")
	var gf := _case("grind_flat")
	print("grind_dash: max %.2f (no dash %.2f) dashed %s" % [gd.max_speed, gf.max_speed, str(gd.b.grind_dashed)])
	check(gd.b.grind_dashed and gd.max_speed > gf.max_speed + 3.0, "GRIND DASH: BOOST on a rail pushes along the rail")
	check(gd.bails == 0, "GRIND DASH: ... without a bail")

	# --- RAIL PASS (T 2026-12-08: "grinding easier and faster like riders ... trucks that don't make you fall off, jumping keeps you in line") ---
	var rh := _case("rail_hop")
	var rs := _case("rail_side")
	var rh_flat: Array = rh.grind_starts.filter(func(x): return x.name == "FLAT RAIL")
	var rs_flat: Array = rs.grind_starts.filter(func(x): return x.name == "FLAT RAIL")
	print("rails: hop starts %d on FLAT RAIL, hop ticks %d, max off line %.3f m, bails %d | side starts %d, off %.1f m | rail speed %.1f" % [rh_flat.size(), rh.get("hop_ticks", 0), rh.get("hop_off_max", -1.0), rh.bails, rs_flat.size(), rs.get("side_off_max", 0.0), SkateBoard.RAIL_SPEED])
	check(rh.get("hop_ticks", 0) > 10 and rh.get("hop_off_max", 1.0) < 0.05, "RAIL HOP: a jump on the rail (stick neutral) stays IN LINE with it (< 5 cm off)")
	check(rh_flat.size() >= 2 and rh.bails == 0, "RAIL HOP: ... and locks back on to the same rail")
	check(rs_flat.size() == 1 and rs.get("side_off_max", 0.0) > 1.0, "RAIL HOP: the stick held at the jump = jump OFF to that side")
	check(SkateBoard.rail_speed_step(5.0, 0.0, 0.1, 1.0) > 5.0 and SkateBoard.rail_speed_step(SkateBoard.RAIL_SPEED, 0.3, 1.0, 1.0) == SkateBoard.RAIL_SPEED and SkateBoard.rail_speed_step(30.0, -0.2, 0.1, 1.0) > 30.0, "RAIL SPEED: a slow grind is pulled up to it; uphill never drops under it; downhill gains")
	check(_case("grind_flat").max_speed >= SkateBoard.RAIL_SPEED * 0.98, "RAIL SPEED: a slow entry rides the rail at rail speed (faster grinds)")

	# --- THE SPRING (T 2026-12-08): a tall helix rail; the rider LEANS (visual only), the jump does not ---
	var spr := _case("spring_ride")
	var sph := _case("spring_hop")
	var spt := _case("spring_top")
	var spr_on: Array = spr.grind_starts.filter(func(x): return x.name == "SPRING")
	var sph_on: Array = sph.grind_starts.filter(func(x): return x.name == "SPRING")
	var spt_on: Array = spt.grind_starts.filter(func(x): return x.name == "SPRING")
	var sph_pop: Array = sph.sp_pops.filter(func(x): return x.grind)
	print("spring: ride starts %d peak %.1f m lean %.0f deg roll %.3f bails %d | hop starts %s pops %s off %.3f m ticks %d | top starts %d lands %d grounded %s bails %d" % [spr_on.size(), spr.peak - spr.lane.y, rad_to_deg(spr.get("lean_max", 0.0)), spr.get("roll_max", -1.0), spr.bails, str(sph_on.map(func(x): return x.kind)), str(sph_pop.map(func(x): return [snappedf(x.dv.x, 0.01), snappedf(x.dv.y, 0.01), snappedf(x.dv.z, 0.01), snappedf(rad_to_deg(x.lean), 1)])), sph.get("sp_hop_off", -1.0), sph.get("sp_hop_ticks", 0), spt_on.size(), spt.lands.size(), str(spt.grounded_at_end), spt.bails])
	check(spr_on.size() == 1 and spr.bails == 0 and spr.peak - spr.lane.y > 7.0, "THE SPRING: an ollie onto the foot rides it up (> 7 m in 9 s), no bail, no input")
	check(spr.get("lean_max", 0.0) > 0.5 and spr.get("lean_max", 0.0) <= SkateBoard.RAIL_LEAN_MAX + 0.001, "RAIL LEAN: the rider leans into the helix (> 29 deg, capped at RAIL_LEAN_MAX)")
	check(spr.get("roll_max", 1.0) < 0.02, "RAIL LEAN: ... VISUAL only: the physics board does not roll")
	check(sph_pop.size() >= 1 and absf(sph_pop[0].lean) > 0.3 and Vector2(sph_pop[0].dv.x, sph_pop[0].dv.z).length() < 0.3 and sph_pop[0].dv.y > 3.0, "THE SPRING: a jump while LEANING pops straight UP (the lean does not tilt the jump)")
	check(sph.get("sp_hop_ticks", 0) > 10 and sph.get("sp_hop_off", 1.0) < 0.1, "THE SPRING: the hop follows the CURVED rail (< 10 cm off the helix)")
	check(sph_on.size() >= 2 and sph_on[1].kind == "50-50" and sph.bails == 0, "THE SPRING: ... and locks back on as a 50-50 (the board turns with the rail in the hop)")
	check(spt_on.size() == 1 and spt.bails == 0 and spt.lands.size() >= 1, "THE SPRING: off the top run-out = one grind, then a landing (no endless re-lock on the turn below)")
	check(spt.grounded_at_end, "THE SPRING: ... the run-out points INTO the park (the board is still on the floor at the end)")
	var spo := _case("spring_hop_out")
	var spo_on: Array = spo.grind_starts.filter(func(x): return x.name == "SPRING")
	print("spring_hop_out: starts %s hop ticks %d off %.3f lands %s bails %d / hop lane lands %s" % [str(spo_on.map(func(x): return [x.kind, snappedf(x.t, 0.01)])), spo.get("sp_hop_ticks", 0), spo.get("sp_hop_off", -1.0), str(spo.lands.map(func(x): return [snappedf(x.t, 0.01), x.pos.snapped(Vector3.ONE * 0.1)])), spo.bails, str(_case("spring_hop").lands.map(func(x): return [snappedf(x.t, 0.01), x.pos.snapped(Vector3.ONE * 0.1)]))])
	check(spo.get("sp_hop_ticks", 0) > 10 and spo_on.size() >= 2 and not spo.lands.any(func(x): return x.t > 1.0) and spo.bails == 0, "THE SPRING: a hop under the run-out's angle stays on ITS turn and locks back on (it once followed the run-out 2 turns up and fell)")

	# --- SOFT TRICK AUTOCORRECT (T 2026-12-08: "need a soft trick autocorrect") ---
	var acs := _first_land(_case("ac_spin"))
	var acs0 := _first_land(_case("ac_spin_off"))
	var acf := _first_land(_case("ac_flip"))
	for acn in [["spin", acs], ["spin OFF", acs0], ["flip", acf]]:
		var acl: Dictionary = acn[1]
		print("autocorrect %s: %s" % [acn[0], "no landing" if acl.is_empty() else "%s err %.1f assist %.1f spin %d flip %d" % [acl.info.grade, acl.info.err, acl.info.assist, acl.info.spin, acl.info.flip]])
	check(not acs.is_empty() and acs.clean and acs.info.spin == 180 and acs.info.assist > 15.0, "AUTOCORRECT: a 130 let go is pulled round to a clean 180 (help > 15 deg)")
	check(not acs.is_empty() and not acs0.is_empty() and acs.info.err < acs0.info.err - 10.0, "AUTOCORRECT: ... a better landing than the same spin with it OFF")
	check(not acs.is_empty() and acs.info.grade != "PERFECT", "AUTOCORRECT: ... and the help costs the PERFECT")
	check(not acf.is_empty() and acf.clean and acf.info.flip == -1, "AUTOCORRECT: a back flip let go short levels out and lands")
	check(not acf.is_empty() and not _first_land(_case("halfflip")).get("clean", false), "AUTOCORRECT: ... (a HALF flip, 180 off, still bails: out of range)")
	var acv := _first_land(_case("ac_save"))
	var acv0 := _first_land(_case("ac_save_off"))
	print("autocorrect save band: on %s | off %s" % [str([acv.info.grade, snappedf(acv.info.err, 0.1), snappedf(acv.info.assist, 0.1)]) if not acv.is_empty() else "-", str([acv0.info.grade, snappedf(acv0.info.err, 0.1)]) if not acv0.is_empty() else "-"])
	check(not acv.is_empty() and acv.clean and not acv0.is_empty() and not acv0.clean, "AUTOCORRECT: a ~120 (~60 deg off: a bail with it OFF) is SAVED with it on")
	for ach in ["ac_hold", "ac_hold_off", "ac_hold_slow", "ac_hold_slow_off", "ac_thumb"]:
		var ahl := _first_land(_case(ach))
		print("autocorrect %s: %s" % [ach, "no landing" if ahl.is_empty() else "%s clean %s err %.1f assist %.1f spin %d" % [ahl.info.grade, ahl.clean, ahl.info.err, ahl.info.assist, ahl.info.spin]])
	var ahs := _first_land(_case("ac_hold_slow"))
	var ahs0 := _first_land(_case("ac_hold_slow_off"))
	check(not ahs.is_empty() and ahs.clean and not ahs0.is_empty() and not ahs0.clean, "AUTOCORRECT: a spin HELD into the landing stops in the landing window and is saved (OFF: a bail)")
	check(_first_land(_case("ac_hold")).get("clean", false), "AUTOCORRECT: ... a full stick held the whole air lands too")
	var ath := _first_land(_case("ac_thumb"))
	check(not ath.is_empty() and ath.clean and ath.info.spin == 180 and ath.info.assist > 15.0, "AUTOCORRECT: a resting phone thumb (stick 0.12, under AIR_TURN_DEAD) counts as a let-go")
	check(_case("combo_lost").bails >= 1, "AUTOCORRECT: a ~70 deg miss (combo_lost: past the 65 deg range) still bails: soft, not a snap")
	check(absf(SkateBoard.ac_spin_err(Vector3.FORWARD, Vector3.FORWARD.rotated(Vector3.UP, 0.3)) - 0.3) < 0.001 and absf(SkateBoard.ac_spin_err(Vector3.FORWARD, Vector3.BACK.rotated(Vector3.UP, 0.3)) - 0.3) < 0.001, "AUTOCORRECT: the pull aims at the NEAREST of nose / tail")

	check(_case("grind_flat").b.flow > 0.0, "a grind fills FLOW")
	print("sideways_bail: flow %.1f" % _case("sideways_bail").b.flow)
	var sbf: float = _case("sideways_bail").b.flow
	check(sbf > 0.0 and sbf <= 80.0 * SkateBoard.FLOW_BAIL_KEEP + 0.01 and is_equal_approx(_case("sideways_bail").b.speed_k, SkateBoard.flow_speed(sbf)), "FLOW is lasting: a bail costs a share (keeps %.0f%%), and the cruise follows FLOW" % (SkateBoard.FLOW_BAIL_KEEP * 100.0))


func _checks_arcs() -> void:
	var fl := _first_land(_case("flat_ollie"))
	var ff := _first_land(_case("fastfall"))
	var fo := _first_land(_case("fast_ollie"))
	print("arcs: flat ollie %s | fast fall %s | fast ollie %s" % [str(fl.get("info", {})), str(ff.get("info", {})), str(fo.get("info", {}))])
	check(SkateBoard.hang_for(2.0) > SkateBoard.hang_for(12.0) and SkateBoard.hang_for(30.0) == SkateBoard.HANG_FAST, "the apex hang is set by take-off speed (fast = floatier)")
	check(not ff.is_empty() and not fl.is_empty() and ff.info.air < fl.info.air - 0.07, "brake pressed on the way DOWN = FAST FALL: a shorter air")
	check(not ff.is_empty() and ff.clean, "a fast fall still lands clean")
	var ffh := _first_land(_case("fastfall_held"))
	print("fastfall_held: %s" % str(ffh.get("info", {})))
	check(not ffh.is_empty() and ffh.info.air < fl.info.air - 0.2 and ffh.info.get("flip", 0) == 0, "brake HELD from the ground into the air = FAST FALL, not a back flip")
	var bf := _first_land(_case("backflip"))
	var frf := _first_land(_case("frontflip"))
	var hf := _case("halfflip")
	var kh := _first_land(_case("kicker_held"))
	print("flips: back %s | front %s | half bails %d | held push %s" % [str(bf.get("info", {})), str(frf.get("info", {})), hf.bails, str(kh.get("info", {}))])
	check(not bf.is_empty() and bf.clean and bf.info.flip == -1, "BACKFLIP: brake in the air off the kicker = a whole back flip, landed clean")
	check(not frf.is_empty() and frf.clean and frf.info.flip == 1, "FRONTFLIP: push in the air off the kicker = a whole front flip, landed clean")
	check(SkateScore.trick_name(bf.get("info", {"spin": 0, "flip": -1, "vert": false, "height": 0.0})) == "BACKFLIP", "a back flip is named BACKFLIP")
	check(hf.bails >= 1, "a half flip (upside down) bails")
	var khb := _first_land(_case("kicker_held_brake"))
	print("flip carry: brake held %s" % str(khb.get("info", {})))
	check(not khb.is_empty() and khb.clean and khb.info.get("flip", 0) == -1, "FLIP CARRY: brake HELD from the ramp carries into a back flip, landed clean")
	check(not kh.is_empty() and kh.clean and kh.info.get("flip", 0) == 1, "FLIP CARRY: push HELD off the kicker carries into a front flip, landed clean (T: \"held forward and back buttons dont carry into tricks\")")
	# TRICK WIND-UP (T 2026-12-08: "Tricks need to start slower and get faster")
	var w_start := SkateBoard.wind_rate(0.0, 0.0)
	var w_top := SkateBoard.wind_rate(1.0, 0.0)
	var w_rev := SkateBoard.wind_rate(1.0, TAU * 2.0)
	var w_half := SkateBoard.wind_step(0.0, true, SkateBoard.WIND_T * 0.5)
	var w_drop := SkateBoard.wind_step(1.0, false, SkateBoard.WIND_DROP)
	var t360 := SkateBoard.wind_time(TAU, SkateBoard.SPIN_RATE)
	var t720 := SkateBoard.wind_time(TAU * 2.0, SkateBoard.SPIN_RATE)
	print("wind: start %.2f top %.2f after 2 turns %.2f | 360 in %.2f s, 720 in %.2f s" % [w_start, w_top, w_rev, t360, t720])
	check(w_start < 0.5 * w_top and SkateBoard.wind_rate(0.5, 0.0) < 0.5 * (w_start + w_top), "WIND-UP: a trick starts slow and eases up (squared, slow first)")
	check(w_rev > w_top and SkateBoard.wind_rate(1.0, TAU * 99.0) <= SkateBoard.WIND_CAP + 0.001, "WIND-UP: each whole turn spins faster again, up to the cap")
	check(absf(w_half - 0.5) < 0.01 and w_drop == 0.0, "WIND-UP: the wind fills over WIND_T held and drains on let go")
	check(t360 > 0.9 and t360 < 1.2 and t720 - t360 < t360, "WIND-UP: a 360 takes 0.9..1.2 s (T: \"trick ramp up needs to be slower\": was 0.7..1.0); the second turn is quicker than the first")
	var sp_on := []
	for nm in ["split_pop_15", "split_pop_30", "split_pop_36", "split_nopop_15", "split_nopop_22"]:
		var sc := _case(nm)
		print("%s: lands %s bails %d peak %.1f end %s" % [nm, str(sc.lands.map(func(x): return [snappedf(x.t, 0.01), snappedf(x.pos.y, 0.1), x.clean])), sc.bails, sc.peak, str(_lz3(sc.b))])
		var high: Array = sc.lands.filter(func(x): return x.t > 1.0 and x.pos.y > SkateTrack.DECK_H - 1.0)
		if nm.begins_with("split_pop"):
			check(not high.is_empty() and high[0].clean and sc.bails == 0 and sc.peak > SkateTrack.DECK_H + 4.0, "THE SPLIT: a pop = THE LAUNCH, a big arc over the gap onto THE DECK, clean (%s)" % nm)
		else:
			check(high.is_empty() and sc.peak < SkateTrack.DECK_H - 2.0 and sc.bails == 0, "THE SPLIT: no pop = a low arc under the deck, stays on the road (%s)" % nm)
	# --- the camera (T: "More stylized close in camera with fov coming out when you speed up") ---
	var cs3 := sqrt(SkateTrack.K)
	var fov_lo := SkateTestScene.cam_fov(SkateTestScene.cam_speed_k(3.0 * cs3, cs3))
	var fov_mid := SkateTestScene.cam_fov(SkateTestScene.cam_speed_k(SkateBoard.PUMP_MAX * cs3, cs3))
	var fov_hi := SkateTestScene.cam_fov(SkateTestScene.cam_speed_k(SkateBoard.CHAIN_MAX * cs3, cs3))
	print("camera fov: slow %.1f pump max %.1f chain max %.1f" % [fov_lo, fov_mid, fov_hi])
	var calm: Dictionary = SkateTestScene.CAM_CALM
	var fast: Dictionary = SkateTestScene.CAM_FAST
	check(fov_lo == calm.fov and fov_hi == fast.fov and fov_lo < fov_mid and fov_mid < fov_hi, "camera: the FOV opens with speed (slow = CAM_CALM.fov, the top of a boost chain = CAM_FAST.fov)")
	check(fast.back < calm.back and calm.back < 4.0, "camera: close in (under 4 m), and closer at speed (half a dolly zoom)")
	# --- the camera study (T: "the base game's camera is unnamed PowerPC assembly ... Figure it out") ---
	var kq := SkateTestScene.cam_speed_k((SkateTestScene.CAM_SPEED_LO * 0.75 + SkateTestScene.CAM_SPEED_HI * 0.25) * cs3, cs3)
	var rig_q := SkateTestScene.cam_rig(0.25)
	var rig_ok := absf(kq - 0.25) < 0.001 and calm.keys().all(func(key): return absf(rig_q[key] - lerpf(calm[key], fast[key], 0.25)) < 0.001)
	check(rig_ok and fast.follow > calm.follow, "camera study: speed blends EVERY rig field LINEARLY from CALM to FAST (a quarter of the band = a quarter of the blend)")
	var sw_t := 0.0
	var sw := Vector2.ZERO
	while sw.x < 1.0 and sw_t < 3.0:
		sw = SkateTestScene.swing_step(sw.x, sw.y, 1.0, 1.0 / 60.0)
		sw_t += 1.0 / 60.0
	var wind_t := sw_t
	for _i in 60:
		sw = SkateTestScene.swing_step(sw.x, sw.y, 1.0, 1.0 / 60.0)
	var full_deg := SkateTestScene.swing_deg(sw.x, sw.y)
	var un_t := 0.0
	while sw.x > 0.0 and un_t < 3.0:
		sw = SkateTestScene.swing_step(sw.x, sw.y, 0.0, 1.0 / 60.0)
		un_t += 1.0 / 60.0
	var tiny := SkateTestScene.swing_deg(SkateTestScene.SWING_DEAD * 0.5, 0.0)
	var left := SkateTestScene.swing_deg(-1.0, 0.0)
	print("camera swing: wind %.2f s, full %.1f deg, unwind %.2f s" % [wind_t, full_deg, un_t])
	check(wind_t > 0.4 and wind_t < 1.0 and un_t < wind_t and absf(full_deg - SkateTestScene.SWING_DEG - SkateTestScene.SWING_EXTRA_DEG) < 0.01, "camera study: a held turn winds the swing up (then a 2nd stage), and it unwinds faster than it wound")
	check(tiny == 0.0 and left == -SkateTestScene.SWING_DEG, "camera study: the swing has a dead zone, and it follows the turn's side")
	var ddc := _case("deck_drop")             # the launch arc is ~3 s and the deck is 137 m: its own case
	print("deck_drop: lands %s bails %d end %s" % [str(ddc.lands.map(func(x): return [snappedf(x.t, 0.01), snappedf(x.pos.y, 0.1), x.clean])), ddc.bails, str(_lz3(ddc.b))])
	var drop: Array = ddc.lands.filter(func(x): return x.t > 0.5 and x.pos.y < 1.0)
	var drop_ok: bool = not drop.is_empty() and drop[0].clean and ddc.bail_ts.all(func(bt): return bt > drop[0].t + 1.5)   # the route ends at 2.6: a DOOR 3 slam 5 s later is not the drop
	check(drop_ok and _lz3(ddc.b).x < SkateTrack._main(SkateTrack.DECK_END_U).x - 10.0, "THE DECK: off the end ledge, a clean drop onto the road past the dent (the shortcut)")
	var sd := _case("spawn_drop")
	print("spawn_drop: lands %s end z %.1f" % [str(sd.lands.map(func(x): return x.info.get("flip", 0))), _lz(sd.b)])
	check(sd.lands.all(func(x): return x.info.get("flip", 0) == 0) and _lz(sd.b) < -40.0 - 3.0, "a spawn in the air with push held: no flip, it pushes FORWARD (CI bug 2026-12-07)")
	var fl2 := _first_land(_case("fastfall_soft"))
	print("fastfall_soft: %s" % str(fl2.get("info", {})))
	check(not fl2.is_empty() and absf(fl2.info.air - fl.info.air) < 0.05, "a little brake (stick 50 % down, a carve) does NOT fast fall")
	var rl: Array = _case("grind_flat").lands.filter(func(x): return x.t > 2.0 and x.clean)
	print("grind exit land: %s" % str(rl.map(func(x): return [x.info.rank, snappedf(x.info.grind, 0.01)])))
	check(not rl.is_empty() and rl[0].info.grind > 1.0 and SkateBoard.RANKS.find(rl[0].info.rank) >= 2, "a full-rail grind exit carries rank points: rank A or better (rails pay)")
	check(not fo.is_empty() and not fl.is_empty() and fo.info.air > fl.info.air + 0.1, "the same ollie at 12 m/s hangs longer than at 3 m/s")

	var sfoot := SkateTrack._main(SkateTrack.SPLIT_U)
	var sdir := SkateTrack.dir_at("main", SkateTrack.SPLIT_U)
	var in_ramp := []
	for spt in SkateTrack.SPOTS:
		var spp := SkateTrack.point(spt[1], spt[2]) - sfoot
		var s_along := spp.dot(sdir)
		var s_side := spp.dot(sdir.cross(Vector3.UP))
		if s_along > -1.0 and s_along < SkateTrack.SPLIT_L + 1.0 and absf(s_side - SkateTrack.SPLIT_SIDE) < SkateTrack.SPLIT_W * 0.5 + 1.0:
			in_ramp.append(spt[0])
	check(in_ramp.is_empty(), "track: no spawn spot sits inside the split ramp (THE DENT did: a stuck spawn) %s" % str(in_ramp))
	# --- DRIFT (T 2026-12-08: "add drifting" + "With boost after drift") ---
	var dbc := _case("drift_boost")
	var dmc := _case("drift_max")
	var dsc := _case("drift_short")
	print("drift: boost %s max %s short %s | max speed %.1f / %.1f / %.1f | charged %s" % [str(dbc.drifts), str(dmc.drifts), str(dsc.drifts), dbc.max_speed, dmc.max_speed, dsc.max_speed, str(dmc.drift_t1)])
	check(dbc.drifts.size() == 1 and dbc.drifts[0].tier == 1 and dbc.bails == 0, "DRIFT: brake + turn at speed, held past the charge, let go = DRIFT BOOST (tier 1)")
	var db_v0: float = dbc.drifts[0].speed if not dbc.drifts.is_empty() else 0.0
	var dm_v0: float = dmc.drifts[0].speed if not dmc.drifts.is_empty() else 0.0
	check(dbc.vmax_all > db_v0 + SkateBoard.DRIFT_ADD[1] * dbc.b.sk * 0.9, "DRIFT BOOST: ADDITIVE: + %.1f on the release speed %.1f (max %.1f)" % [SkateBoard.DRIFT_ADD[1] * dbc.b.sk, db_v0, dbc.vmax_all])
	check(dmc.drifts.size() == 1 and dmc.drifts[0].tier == 2 and dmc.vmax_all > dm_v0 + SkateBoard.DRIFT_ADD[2] * dmc.b.sk * 0.9 and dmc.bails == 0, "DRIFT: held past the overcharge = MAX DRIFT BOOST (tier 2, a bigger add)")
	check(dsc.drifts.is_empty() and dsc.max_speed < 12.5, "DRIFT: let go before the charge = no boost (a short drift only costs speed)")
	var dfc := _case("drift_fast")
	var cfc := _case("carve_fast")
	var ang_d := rad_to_deg(Vector2(dfc.b.velocity.x, dfc.b.velocity.z).angle_to(Vector2(0, -1)))
	var ang_c := rad_to_deg(Vector2(cfc.b.velocity.x, cfc.b.velocity.z).angle_to(Vector2(0, -1)))
	print("drift vs carve at 16 m/s, 0.8 s: drift %.0f deg, carve %.0f deg" % [absf(ang_d), absf(ang_c)])
	check(absf(ang_d) > absf(ang_c) + 15.0 and dfc.bails == 0, "DRIFT turns tighter than a carve at speed (the carve rate drops with speed; the drift's does not)")
	check(_case("drift_slow").drift_t1.is_empty() and _case("drift_slow").drifts.is_empty(), "DRIFT: too slow = no drift (brake + turn at 4 m/s stays a brake / DASH)")
	var dbb := _case("drift_btn")
	var dbn := _case("drift_btn_none")
	var dbp := _case("drift_btn_push")
	var dbb_v0: float = dbb.drifts[0].speed if not dbb.drifts.is_empty() else 0.0
	print("drift button: %s (max %.1f) | no turn %s | + push held %s" % [str(dbb.drifts), dbb.vmax_all, str(dbn.drifts), str(dbp.drifts)])
	check(dbb.drifts.size() == 1 and dbb.drifts[0].tier == 1 and dbb.bails == 0 and dbb.vmax_all > dbb_v0 + SkateBoard.DRIFT_ADD[1] * dbb.b.sk * 0.9, "DRIFT BUTTON: held + a turn, NO brake = a drift; let go = DRIFT BOOST (tier 1)")
	check(dbn.drifts.is_empty() and dbn.drift_t1.is_empty() and dbn.bails == 0, "DRIFT BUTTON: held with the stick centred = no drift (the stick picks the side)")
	check(dbp.drifts.size() == 1 and dbp.drifts[0].tier == 2 and dbp.bails == 0, "DRIFT BUTTON: push held through it = still a drift (the button, not the brake, holds it): MAX DRIFT BOOST")
	var cdo := _case("circ_drift_ollie")
	var cdf := _case("circ_drift_ollie_off")
	var cdo_air: Array = cdo.takeoffs.filter(func(x): return x.t > float(cdo.b.get_meta("dro_t", 99.0)) - 0.05)
	print("drift ollie: road follow ON off-road %.1f m (bails %d, airs %d, lands %s) | OFF off-road %.1f m (bails %d, walls %d)" % [cdo.get("circ_off", 0.0), cdo.bails, cdo_air.size(), str(cdo.lands.map(func(x): return x.clean)), cdf.get("circ_off", 0.0), cdf.bails, cdf.get("wall_hits", 0)])
	check(cdo.b.has_meta("dro_t") and not cdo_air.is_empty() and cdo.bails == 0 and cdo.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5 - 1.0, "AIR ROAD FOLLOW: an ollie mid drift-turn in THE BLOCKS bends with the road (lands on it, clear of the walls)")
	check(cdf.get("circ_off", 0.0) > cdo.get("circ_off", 0.0), "AIR ROAD FOLLOW: without it the same ollie flies further off the line (the bug T hit)")

	# --- AUTO-ACCELERATE + THE PIN ---
	var afc := _case("auto_flat")
	var abc := _case("auto_brake")
	var cruise1 := SkateBoard.AUTO_CRUISE
	print("auto: speed at 1 s %.1f, max %.1f (cruise %.1f) | brake end %.1f" % [afc.speed_1s, afc.b.speed(), cruise1, abc.b.speed()])
	check(afc.b.speed() > cruise1 - 0.6 and afc.b.speed() < cruise1 + 0.3 and afc.bails == 0, "AUTO: no input, the board pushes itself up to cruise (AUTO_CRUISE) and holds there")
	check(abc.b.speed() < 2.0, "AUTO: the brake (S) beats the auto push")
	var tsr := _case("speed_rush")
	print("trick speed: cruise at full FLOW %.1f (x1 cruise %.1f, speed_k %.2f)" % [tsr.b.speed(), afc.b.speed(), tsr.b.speed_k])
	check(tsr.b.speed() > cruise1 * (1.0 + SkateBoard.FLOW_SPEED_K) - 0.6 and tsr.b.speed() < cruise1 * (1.0 + SkateBoard.FLOW_SPEED_K) + 0.3 and tsr.bails == 0, "TRICK SPEED: at full FLOW the AUTO cruise is x%.1f (T: \"Flow increase your base speed\")" % (1.0 + SkateBoard.FLOW_SPEED_K))
	check(is_equal_approx(tsr.b.flow, SkateBoard.FLOW_MAX), "FLOW is lasting: a lap stretch with no tricks does not drain it")
	var pfc := _case("pin_fork")
	var pin_pts: PackedVector3Array = SkateTrack.dense("pin", 0.0, 1.0)
	var pf_end := _lz3(pfc.b)
	print("pin_fork: end %s max speed %.1f bails %d" % [str(pf_end), pfc.max_speed, pfc.bails])
	check(pfc.bails == 0 and pf_end.z < -115.0 and SkateTrack.off_line(pf_end, pin_pts) < SkateTrack.ROAD_W * 0.5 and pfc.max_speed > (cruise1 - 1.0) * sqrt(SkateTrack.K), "THE PIN: from a stand on AUTO, the left fork leads onto THE PIN at cruise")
	var ppc := _case("pin_pipe")
	var pp_air: Array = ppc.takeoffs.filter(func(x): return x.pos.z > SkateTrack.PIPE_Z[1] and x.pos.z < SkateTrack.PIPE_Z[0])
	print("pin_pipe: takeoffs %s" % str(ppc.takeoffs.map(func(x): return [snappedf(x.t, 0.01), x.pos.snapped(Vector3.ONE * 0.1)])))
	print("pin_pipe: wall airs %d, peak %.1f, lands %s, bails %d" % [pp_air.size(), ppc.peak - ppc.lane.y, str(ppc.lands.map(func(x): return x.clean)), ppc.bails])
	check(not pp_air.is_empty() and ppc.peak - ppc.lane.y > 2.0 and ppc.bails == 0 and ppc.lands.all(func(x): return x.clean), "THE PIPE: carve up a wall = an air off the wall, clean landings")
	var phc := _case("pin_hairpin")
	var ph_off := 0.0
	for i in range(0, phc.xs.size(), 10):
		if phc.zs[i] < SkateTrack.PIN_Z0:   # the legs + THE HAIRPIN (past the merge the lane rides main)
			ph_off = maxf(ph_off, SkateTrack.off_line(Vector3(phc.xs[i], 0, phc.zs[i]), pin_pts))
	print("pin_hairpin: max off line %.1f m, end vel %s, bails %d" % [ph_off, str(phc.b.velocity.snapped(Vector3.ONE * 0.1)), phc.bails])
	check(phc.bails == 0 and ph_off < SkateTrack.ROAD_W * 0.5 and phc.b.velocity.z > 5.0, "THE HAIRPIN: a carve at cruise makes the 180 on the road")
	var prc := _case("pin_rollers")
	var prb := _case("pin_rollers_boost")
	var pr_airs: Array = prc.takeoffs.filter(func(x): return x.pos.z > SkateTrack.ROLL_Z[0] and x.pos.z < SkateTrack.ROLL_Z[1])
	var prb_airs: Array = prb.takeoffs.filter(func(x): return x.pos.z > SkateTrack.ROLL_Z[0] and x.pos.z < SkateTrack.ROLL_Z[1])
	print("pin_rollers: takeoffs %s" % str(prc.takeoffs.map(func(x): return [snappedf(x.t, 0.01), x.pos.snapped(Vector3.ONE * 0.1), snappedf(x.v.length(), 0.1)])))
	print("pin_rollers: airs at cruise %d, at 40 m/s %d (lands %s, bails %d)" % [pr_airs.size(), prb_airs.size(), str(prb.lands.map(func(x): return x.clean)), prb.bails])
	print("pin_rollers_boost: takeoffs %s bails at %s end %s" % [str(prb.takeoffs.map(func(x): return [snappedf(x.t, 0.01), x.pos.snapped(Vector3.ONE * 0.1), snappedf(x.v.length(), 0.1)])), str(prb.bail_ts), str(_lz3(prb.b))])
	check(pr_airs.is_empty() and prc.bails == 0, "THE ROLLERS: at cruise the board stays down over the crests")
	var prb_ok: bool = prb.bail_ts.all(func(bt): return bt > 5.0) and prb.lands.filter(func(x): return x.t < 5.0).all(func(x): return x.clean)   # past the route end (~5 s) the HIGH ROAD is not this test
	check(not prb_airs.is_empty() and prb_ok, "THE ROLLERS: at boost speed a crest throws an air, clean landing")

	var cpc := _case("cannon_pop")
	var crc := _case("cannon_roll")
	var cp_l: Dictionary = cpc.launches[0] if not cpc.launches.is_empty() else {}
	var cp_land: Dictionary = cpc.lands.filter(func(x): return x.t > cp_l.get("t", 99.0))[0] if not cp_l.is_empty() and cpc.lands.any(func(x): return x.t > cp_l.t) else {}
	print("cannon_pop: launch %s | peak %.1f | first land %s | bails %d" % [str(cp_l), cpc.peak - cpc.lane.y, str(cp_land.get("pos", "-")) + " " + str(cp_land.get("clean", "-")), cpc.bails])
	print("cannon_roll: launches %d | peak %.1f | takeoffs %s | bails %d" % [crc.launches.size(), crc.peak - crc.lane.y, str(crc.takeoffs.map(func(x): return [snappedf(x.t, 0.01), x.pos.snapped(Vector3.ONE * 0.1)])), crc.bails])
	check(not cp_l.is_empty() and cpc.peak - cpc.lane.y > 20.0 and not cp_land.is_empty() and cp_land.clean and cpc.bails == 0, "THE CANNON: a pop on the kicker = the set arc (20 m+ up), a clean landing")
	check(not cp_land.is_empty() and cp_land.pos.z < SkateTrack.PIPE_Z[0] and cp_land.pos.z > SkateTrack.PIPE_Z[1] - 20.0, "THE CANNON: the arc drops you into THE PIPE")
	check(crc.launches.is_empty() and crc.peak < cpc.peak - 10.0 and crc.bails == 0, "THE CANNON: no pop = a plain kicker air (10 m+ lower), no launch")

	var lrc := _case("lock_rollers")
	var in_roll := func(x): return x.pos.z > SkateTrack.ROLL_Z[0] and x.pos.z < SkateTrack.ROLL_Z[1]
	var lr_air: Array = lrc.takeoffs.filter(in_roll)
	var lr_y := [INF, -INF]
	for i in lrc.zs.size():
		if lrc.zs[i] > SkateTrack.ROLL_Z[0] and lrc.zs[i] < SkateTrack.ROLL_Z[1] and lrc.xs[i] > SkateTrack.PIN_X + SkateTrack.PIN_R:
			lr_y = [minf(lr_y[0], lrc.ys[i]), maxf(lr_y[1], lrc.ys[i])]
	print("lock_rollers: airs %d | lock ticks %d | ride y %.2f..%.2f | bails %d" % [lr_air.size(), lrc.b.lock_n, lr_y[0], lr_y[1], lrc.bails])
	check(lr_air.is_empty() and lrc.b.lock_n > 0 and lrc.bails == 0, "GROUND LOCK: small crest hops are ridden (no air, no trick)")
	check(lr_y[1] - lr_y[0] > SkateTrack.ROLL_H * 0.8, "GROUND LOCK: the ride is WAVY (the board rides up and down the rollers)")
	var lk_kick := _case("cannon_roll")
	check(lk_kick.peak - lk_kick.lane.y > 10.0 and lk_kick.b.ground_lock, "GROUND LOCK: a kicker roll-off still flies")

	# --- TRAIL: Riders emission shape, colour = stored energy in bands (T 2026-12-08) ---
	var tdb: Array = _case("drift_boost").tbands.keys()
	var tdm: Array = _case("drift_max").tbands.keys()
	tdb.sort()
	tdm.sort()
	var tbo := SkateBoard.new()
	tbo.grounded = false
	tbo.air_spin = TAU * 2.0
	tbo.air_flip = -TAU
	var te_air := tbo.trail_energy()
	tbo.flow = SkateBoard.FLOW_MAX
	tbo.boost_gauge = SkateBoard.FLOW_MAX
	var te_full := tbo.trail_energy()
	tbo.free()
	print("trail: drift_boost bands %s | drift_max bands %s | 720 + backflip energy %.2f (band %d) | strength %.2f..%.2f" % [str(tdb), str(tdm), te_air, SkateBoard.energy_band(te_air), SkateBoard.trail_strength(0.0), SkateBoard.trail_strength(1.0)])
	check(tdb.has(3) and not tdb.has(5) and tdm.has(5) and tdm.has(0) and tdm.size() >= 5, "TRAIL: the drift charge climbs the bands (DRIFT BOOST = band 3, MAX = band 5)")
	check(SkateBoard.energy_band(te_air) == 3 and te_full == 1.0 and SkateBoard.energy_band(te_full) == 5 and SkateBoard.energy_band(0.99) == 4, "TRAIL: trick energy (turns in the air + FLOW) climbs the bands; band 5 only when full")
	check(SkateBoard.trail_strength(0.0) == SkateBoard.TRAIL_LO and SkateBoard.trail_strength(1.0) == 1.0 and SkateBoard.trail_strength(2.0) == 1.0, "TRAIL: strength is a straight line in energy, capped (Riders shape)")
	var tca := _case("cannon_pop")
	print("trail air: streak max %d (0 = gone) | hairline max %d of %d | ground: streak max %d of %d, hairline max %d" % [tca.get("air_ground_max", -1), tca.get("air_line_max", -1), SkateBoard.LINE_N, tca.get("ground_pts_max", -1), SkateBoard.TRAIL_N, tca.get("ground_line_max", -1)])
	check(tca.get("air_ground_max", -1) == 0 and tca.get("air_line_max", 0) == SkateBoard.LINE_N, "TRAIL: in the air the ground streak is gone and the hairline traces the trick (Riders gameplay)")
	check(tca.get("ground_pts_max", 0) == SkateBoard.TRAIL_N and tca.get("ground_line_max", -1) == 0, "TRAIL: on the ground the long streak runs and no hairline")

	# --- TURN SCRUB (Riders gameplay: "lose less speed"; docs/riders-gameplay-notes.md) ---
	var sc_hp := _case("pin_hairpin")
	var sc_drop: float = 1.0 - sc_hp.min_speed / (SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K))
	print("scrub: hairpin min %.1f m/s (drop %d %%), lost %.1f, end %.1f | bean low lost %.1f | rollers min %.1f | boost rollers lost %.1f" % [sc_hp.min_speed, roundi(sc_drop * 100.0), sc_hp.b.scrub_lost, sc_hp.b.speed(), _case("track_low").b.scrub_lost, _case("pin_rollers").min_speed, _case("pin_rollers_boost").b.scrub_lost])
	check(SkateBoard.scrub(SkateBoard.SCRUB_DEAD, 30.0, 1.0) == 0.0 and SkateBoard.scrub(2.0, SkateBoard.SCRUB_MIN_V - 1.0, 1.0) == 0.0 and SkateBoard.scrub(1.5, 30.0, 1.0) > 0.0, "TURN SCRUB: free inside the dead zone and at low speed; a hard carve at speed costs")
	check(sc_drop > 0.08 and sc_drop < 0.35, "TURN SCRUB: THE HAIRPIN at cruise costs 8-35 % of the speed")
	check(sc_hp.b.speed() > SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K) * 0.95, "TURN SCRUB: AUTO brings the speed back after the hairpin")
	check(_case("track_low").b.scrub_lost < 0.5 and _case("pin_rollers").min_speed > 26.0 * 0.9, "TURN SCRUB: bean curves and straights at cruise are free (steering taps under SCRUB_HOLD cost nothing)")
	# --- THE FEED (T 2026-12-08: "Everything except blur ..."; docs/riders-gameplay-notes.md) ---
	var fdb := SkateBoard.new()
	var fd := SkateFeed.new()
	fd.attach(fdb)
	fdb.grounded = false
	fdb.lip_popped.emit("PERFECT", 1.0)                  # the real order: the pop grade, then the take-off
	fdb.took_off.emit(false)
	fdb.launched.emit()
	var fd_spin_words := 0
	for _i in 60:                                       # a 720
		fdb.air_spin += deg_to_rad(12.0)
		fd.tick(1.0 / 60.0, fdb)
		fd_spin_words = maxi(fd_spin_words, fd.words.filter(func(w): return w.kind == "spin").size())
	var fd_mid_axes := []
	for _i in 20:                                       # then a backflip, the spin held
		fdb.air_flip -= deg_to_rad(18.0)
		fd.tick(1.0 / 60.0, fdb)
		if _i == 12:
			fd_mid_axes = fd.axes.map(func(a): return [a.name, a.frozen])
	var fd_texts: Array = fd.words.map(func(w): return w.text)
	fdb.caught.emit()                                    # a 5th word: the oldest drops off the top
	var fd_texts5: Array = fd.words.map(func(w): return w.text)
	fdb.grounded = true
	fdb.landed.emit(true, {"air": 3.0, "height": 20.0, "rank": "X", "grade": "PERFECT", "impact": 2.0})
	var fd_rank := fd.rank_t > 0.0 and fd.rank == "X" and not fd.words.is_empty()
	for _i in 66:
		fd.tick(1.0 / 60.0, fdb)
	var fd_cleared := fd.words.is_empty() and fd.axes.is_empty()
	fd.bank(1000, 2)
	fd.tick(0.25, fdb)
	var fd_half := fd.bank_shown()
	fd.tick(0.5, fdb)
	var fd_full := fd.bank_shown()
	var fd_b1 := fd.show_banner("THE PIN")
	var fd_b2 := fd.show_banner("THE PIN")
	for _i in 9:
		fd.tick(1.0, fdb)
	var fd_b3 := fd.show_banner("THE PIN")
	fdb.free()
	print("feed: words %s -> %s | spin words max %d | mid axes %s | rank %s cleared %s | bank %d / %d | banner %s %s %s" % [str(fd_texts), str(fd_texts5), fd_spin_words, str(fd_mid_axes), fd_rank, fd_cleared, fd_half, fd_full, fd_b1, fd_b2, fd_b3])
	check(fd_texts == ["PERFECT POP", "LAUNCH", "SPIN 720", "BACKFLIP"], "FEED: one word per trick event, in order (pop grade, LAUNCH, spin, flip)")
	check(fd_spin_words == 1, "FEED: a spin GROWS in place (one word, never one per 180)")
	check(fd_texts5.size() == SkateFeed.WORDS_MAX and fd_texts5[0] == "LAUNCH" and fd_texts5[-1] == "CATCH", "FEED: past 4 words the oldest drops off the top")
	check(fd_mid_axes == [["SPIN", true], ["FLIP", false]], "FEED: axis counters: the spin line FREEZES when it stops, the flip line counts live under it")
	check(fd_rank and fd_cleared, "FEED: the rank shows at the landing; the words clear 1 s after it")
	check(fd_half > 300 and fd_half < 700 and fd_full == 1000, "FEED: the combo bank COUNTS UP to the total and never past it")
	check(fd_b1 and not fd_b2 and fd_b3, "FEED: a banner does not repeat within its cooldown")
	check(SkateTestScene.puff_on_land(true, {"impact": 1.0, "air": 0.5}) and not SkateTestScene.puff_on_land(true, {"impact": 1.0, "air": 0.1}) and SkateTestScene.puff_on_land(false, {"impact": 5.0, "air": 1.0}), "LANDING PUFF: every clean landing after a real air (+ any hard landing)")

	# --- TRICK CAMERA: pull-out on free airs, high shot on SET ARC airs, chase before touchdown ---
	var tc_pop := _case("cannon_pop")
	var tc_roll := _case("cannon_roll")
	var tc_land: Array = tc_pop.lands.filter(func(l): return l.info.get("air", 0.0) > 1.0)
	var tc_gap: float = (tc_land[0].t - tc_pop.get("cam_last_mode_t", INF)) if not tc_land.is_empty() else -1.0
	print("trick cam: cannon_pop modes %s, chase %.2f s before touchdown | cannon_roll modes %s" % [str(tc_pop.get("cam_modes", {}).keys()), tc_gap, str(tc_roll.get("cam_modes", {}).keys())])
	check(tc_pop.cam_modes.has("high") and not tc_pop.cam_modes.has("pull"), "TRICK CAMERA: a SET ARC air (THE CANNON) rises to the HIGH SHOT")
	check(tc_roll.cam_modes.has("pull") and not tc_roll.cam_modes.has("high"), "TRICK CAMERA: a free air (can carve) only PULLS OUT behind, never the high shot")
	check(tc_gap >= 0.4, "TRICK CAMERA: back to the chase at least 0.4 s before the touchdown")
	var hsk := sqrt(SkateTrack.K)                  # T 2026-12-09 "fix the trick cam": the HIGH SHOT frames the RIDER (it sat 10 m up
	var hs_p := Vector3(0, 20, 0)                  # and looked 24 m ahead: the rider was a speck on the frame's bottom edge)
	var hs_v := Vector3(0, 0, -40.0)
	var hs: Array = SkateTestScene.high_shot(hs_p, hs_v, Vector3.FORWARD, hsk)
	var hs_off := rad_to_deg(((hs[1] as Vector3) - (hs[0] as Vector3)).angle_to(hs_p + Vector3.UP * 0.9 - (hs[0] as Vector3)))
	var hs_d := (hs[0] as Vector3).distance_to(hs_p)
	print("trick cam: high shot %.1f m from the rider, rider %.1f deg off the look axis, trick FOV %.0f" % [hs_d, hs_off, SkateTestScene.TRICK_FOV])
	check(hs_d < 7.0 and hs_off < 12.0 and SkateTestScene.TRICK_FOV <= 70.0, "TRICK CAMERA: the high shot sits close (under 7 m) and keeps the rider near the frame centre (under 12 deg) with a tight FOV")
	check(SkateTestScene.cam_air_mode(false, true, 2.0, 5.0) == "chase" and SkateTestScene.time_to_ground(0.0, 0.0) == 0.0 and absf(SkateTestScene.time_to_ground(SkateBoard.G * SkateBoard.FALL_K * 0.5, 0.0) - 1.0) < 0.001, "TRICK CAMERA: on the ground = chase; the fall-time maths")

	# --- COURSE READING: hard turns, the SIGN, sections, BIT arcs (docs/riders-gameplay-notes.md) ---
	var cr_paths := {"main": SkateTrack.dense("main", -PI, PI - 0.002), "low": SkateTrack.dense("low", SkateTrack.LOW_U[0], SkateTrack.LOW_U[1]),
		"sky": SkateTrack.dense("sky", SkateTrack.SKY_U[0], SkateTrack.SKY_U[1]), "deck": SkateTrack.dense("deck", 0.0, 1.0), "pin": SkateTrack.dense("pin", 0.0, 1.0)}
	var cr := SkateCourse.new()
	cr.setup(cr_paths)
	var cr_hair := Vector3(SkateTrack.PIN_X, SkateTrack.ROAD_Y, SkateTrack.PIN_ZH)
	var cr_main_turns := SkateCourse.find_turns(cr_paths.main).size()
	var cr_hp: Array = cr.turns.filter(func(t): return Vector2(t.pos.x - cr_hair.x, t.pos.z - cr_hair.z).length() < 15.0)
	print("course: %d hard turns %s | main %d" % [cr.turns.size(), str(cr.turns.map(func(t): return [t.pos.snapped(Vector3.ONE), t.side, roundi(t.deg), roundi(t.r)])), cr_main_turns])
	check(cr_main_turns == 0 and cr_hp.size() == 1 and cr_hp[0].side == 1 and cr_hp[0].deg > 150.0, "COURSE: THE HAIRPIN is found from the path shape (a right 180); no bean curve is a hard turn")
	var cr_v := Vector3(0, 0, -26.0)
	var cr_near := cr.turn_ahead(cr_hair + Vector3(0, 0.3, 26.0 * 0.6), cr_v)
	var cr_far := cr.turn_ahead(cr_hair + Vector3(0, 0.3, 26.0 * 2.5), cr_v)
	var cr_back := cr.turn_ahead(cr_hair + Vector3(0, 0.3, 26.0 * 0.6), -cr_v)
	check(cr_near == 1 and cr_far == 0 and cr_back == 0, "COURSE: the turn SIGN shows ~0.6 s before the hairpin (right), not 2.5 s out, not riding away")
	var cr_off := 0.0
	for a in cr.arcs:
		for bt in a.bits:
			var bo := INF
			for pn in cr_paths:
				bo = minf(bo, SkateTrack.off_line(bt.pos, cr_paths[pn]))
			cr_off = maxf(cr_off, bo)
	check(cr_off < SkateTrack.ROAD_W * 0.5 - 1.0, "COURSE: every BIT floats over a road (worst %.1f m off a line)" % cr_off)
	var cr_full := SkateCourse.new()
	cr_full.setup(cr_paths)
	var cr_arc: Array = cr_full.arcs[0].bits
	var cr_gain := 0.0
	for i in cr_arc.size():                             # ride through every bit of arc 0, in order
		var cr_dv: Vector3 = (cr_arc[mini(i + 1, cr_arc.size() - 1)].pos - cr_arc[maxi(i - 1, 0)].pos).normalized() * 26.0
		cr_gain += cr_full.tick(0.05, cr_arc[i].pos, cr_dv)
	var cr_miss := SkateCourse.new()
	cr_miss.setup(cr_paths)
	var cr_marc: Array = cr_miss.arcs[0].bits
	var cr_mgain := 0.0
	for i in cr_marc.size():                            # skip bit 3: no FULL ARC
		var cr_mv: Vector3 = (cr_marc[mini(i + 1, cr_marc.size() - 1)].pos - cr_marc[maxi(i - 1, 0)].pos).normalized() * 26.0
		cr_mgain += cr_miss.tick(0.05, cr_marc[i].pos + (Vector3.UP * 5.0 if i == 3 else Vector3.ZERO), cr_mv)
	print("course: full arc FLOW %.0f | a missed bit %.0f" % [cr_gain, cr_mgain])
	check(cr_gain == SkateCourse.ARC_N * SkateCourse.BIT_FLOW + SkateCourse.ARC_FLOW and cr_mgain == (SkateCourse.ARC_N - 1) * SkateCourse.BIT_FLOW, "COURSE: BITS feed FLOW; only a WHOLE arc pays the FULL ARC bonus")
	var cr_s: Dictionary = cr.sections[0]
	var cr_h1 := cr.sections_hit(cr_s.pos, cr_s.dir * 20.0)
	var cr_h2 := cr.sections_hit(cr_s.pos + cr_s.dir, cr_s.dir * 20.0)
	check(cr_h1 == [cr_s.name] and cr_h2.is_empty(), "COURSE: a section banner fires once per entry")
	var cr_sec_worst := INF
	var cr_sec_txt := []
	for cr_sd in SkateCourse.SECTIONS:                     # an entry must sit clear of every OTHER road (no false banner)
		var cr_sp3 := SkateTrack.point(cr_sd[1], cr_sd[2])
		for cr_pn in cr_paths:
			if cr_pn != cr_sd[1]:
				var cr_so := INF
				for cr_q in cr_paths[cr_pn]:
					cr_so = minf(cr_so, cr_sp3.distance_to(cr_q))
				cr_sec_worst = minf(cr_sec_worst, cr_so)
				cr_sec_txt.append("%s/%s %.0f" % [cr_sd[0], cr_pn, cr_so])
	print("course sections: " + ", ".join(cr_sec_txt))
	check(cr_sec_worst > SkateCourse.SECTION_R + 2.0, "COURSE: every section entry sits clear of the other roads (worst %.1f m)" % cr_sec_worst)

	# --- pass 6: the charge DASH ---
	var dc := _case("dash")
	print("dash: max speed %.2f (DASH_HI %.1f)" % [dc.max_speed, SkateBoard.DASH_HI])
	check(dc.max_speed > SkateBoard.DASH_HI - 0.5, "a full charge (brake held 0.8 s) dashes to DASH_HI")
	check(dc.bails == 0 and dc.grounded_at_end, "the dash rolls on, no bail")
	var dtc := _case("dash_tap")
	print("dash_tap: max speed %.2f" % dtc.max_speed)
	check(dtc.max_speed < 5.0, "a short brake tap is only a brake (no dash under DASH_MIN; a dash gives 8+)")
	var dk := _case("dash_k2")
	print("dash_k2: max speed %.2f (want %.2f)" % [dk.max_speed, SkateBoard.DASH_HI * sqrt(2.0)])
	check(dk.max_speed > (SkateBoard.DASH_HI - 0.5) * sqrt(2.0), "at k = 2 the dash is x1.41 faster")

	# --- pass 6: SCALE TWINS. The park x2, the same rider: heights x2, air time x1.41 ---
	for pair in [["flat_ollie", "flat_ollie_k2"], ["kicker", "kicker_k2"], ["quarter", "quarter_k2"]]:
		var c1 := _case(pair[0])
		var c2 := _case(pair[1])
		var l1 := _first_land(c1)
		var l2 := _first_land(c2)
		var h1: float = c1.peak - c1.start.y
		var h2: float = c2.peak - c2.start.y
		var a1: float = l1.info.air if not l1.is_empty() else 0.0
		var a2: float = l2.info.air if not l2.is_empty() else 0.0
		print("twin %s: height %.2f -> %.2f (x%.2f)  air %.2f -> %.2f (x%.2f)  clean %s  lock %d / %d" % [pair[0], h1, h2, h2 / maxf(h1, 0.01), a1, a2, a2 / maxf(a1, 0.01), str(l2.get("clean", false)), c1.b.lock_n, c2.b.lock_n])
		check(h2 / maxf(h1, 0.01) > 1.75 and h2 / maxf(h1, 0.01) < 2.25, "scale twin %s: height x2 (+-12 %%)" % pair[0])
		var air_tol: float = 0.16 if pair[0] == "quarter" else 0.12   # the 1x QUARTER air moves with the BODY COUNT (solver
		# order), not the game: seed 2, same lane, 0 vs 6 extra lanes = 1.53 vs 1.72 s (k 2 twin 2.08 s both). 2026-12-08.
		check(a2 / maxf(a1, 0.01) > 1.41 * (1.0 - air_tol) and a2 / maxf(a1, 0.01) < 1.41 * (1.0 + air_tol), "scale twin %s: air time x1.41 (+-%d %%)" % [pair[0], int(air_tol * 100.0)])
		check(not l2.is_empty() and l2.clean and c2.bails == 0, "scale twin %s: lands clean" % pair[0])

	# --- track pass: THE BEAN ---
	for nm in ["track_high", "track_low", "track_slam", "track_sky"]:
		var tc := _case(nm)
		var rt: PackedVector3Array = tc.b.get_meta("route")
		var worst := 0.0
		var top := -INF
		for i in range(0, tc.xs.size(), 5):
			worst = maxf(worst, SkateTrack.off_line(Vector3(tc.xs[i], 0, tc.zs[i]), rt))
			top = maxf(top, tc.ys[i])
		tc["off"] = worst
		tc["top"] = top
		print("%s: top %.2f m, worst off-line %.1f m, bails %d, door hits %d, end speed %.1f" % [nm, top, worst, tc.bails, tc.door_hits, tc.b.speed()])
	var hops: int = _case("track_high").takeoffs.size() + _case("track_low").takeoffs.size() + _case("track_sky").takeoffs.size()
	print("track hops (no ollies): high %d low %d sky %d" % [_case("track_high").takeoffs.size(), _case("track_low").takeoffs.size(), _case("track_sky").takeoffs.size()])
	print("track_high takeoffs: %s lands: %s" % [str(_case("track_high").takeoffs.map(func(x): return [snapped(x.t,0.01), x.pos, x.v])), str(_case("track_high").lands.map(func(x): return [snapped(x.get("t",0.0),0.01), x.pos, x.info.get("clean")]))])
	check(hops == 0, "track: with no ollies the board never leaves the road (no seams, steps or kinks: they once hopped + bailed it)")
	var th := _case("track_high")
	check(th.top > SkateTrack.HIGH_H + SkateTrack.ROAD_Y + 0.3 and th.bails == 0, "track: push up onto the HIGH ROAD (6 m), no bail")
	check(th.off < 6.0, "track: the HIGH ROAD line stays on the 16 m road (under 6 m off the centre)")
	var tl := _case("track_low")
	check(tl.bails == 0 and tl.door_hits == 0 and tl.off < 6.0 and tl.top < 1.0, "track: the LOW ROAD stays low, and riding WITH the spin gets through DOOR 2")
	var past := SkateTrack.off_line(Vector3(tl.xs[-1], 0, tl.zs[-1]), PackedVector3Array([tl.b.get_meta("doors")[1].pos])) > 15.0
	check(past and tl.zs[-1] > tl.b.get_meta("doors")[1].pos.z, "track: ... and the board ends well past the door")
	var tsl := _case("track_slam")
	check(tsl.door_hits >= 1 and tsl.bails >= 1, "track: riding into the door's hub = a DOOR SLAM bail")
	var tsk := _case("track_sky")
	check(tsk.top > SkateTrack.SKY_H + SkateTrack.ROAD_Y - 0.3 and tsk.bails == 0 and tsk.off < 6.0, "track: the pad carries you up the SKY DECK (11 m), no bail, on the road")
	var rc := _case("rush")
	var t180: Array = rc.b.get_meta("t180", [])
	var clean_airs: Array = rc.lands.filter(func(x): return x.clean and x.info.air > 0.35)
	print("rush lane (RUSH gone): 180 times %s, trick_k %.2f, flow %.0f, boost %.0f, clean airs %d, bails %d" % [str(t180.map(func(x): return snappedf(x, 0.01))), rc.b.trick_k, rc.b.flow, rc.b.boost_gauge, clean_airs.size(), rc.bails])
	check(clean_airs.size() >= 4 and rc.bails == 0, "trick chain: 4+ clean 180s in a row")
	check(is_equal_approx(rc.b.trick_k, 1.0), "RUSH is gone: tricks no longer change the spin speed")
	check(rc.b.flow > 0.0 and rc.b.boost_gauge > 0.0, "trick chain: tricks fill BOTH meters, FLOW and BOOST")

	# --- track pass: CATCH + RUSH loss (Riders shapes, our values) ---
	var cs := _case("catch_save")
	var cl1 := _first_land(cs)
	print("catch_save: land %s, flow %.0f" % [str([cl1.get("clean"), cl1.get("info", {}).get("grade"), cl1.get("info", {}).get("caught")]), cs.b.flow])
	check(not cl1.is_empty() and cl1.clean and cl1.info.caught and cl1.info.grade == "SKETCHY", "catch: an OLLIE tap just before a 90-degree landing saves it (SKETCHY)")
	check(cs.bails == 0 and cs.b.flow < 50.0 + 0.1, "catch: ... no bail, and it costs FLOW")
	var clt := _case("catch_late")
	var cl2 := _first_land(clt)
	check(not cl2.is_empty() and not cl2.clean and clt.bails >= 1, "catch: a tap too early (0.35 s) does not save it")
	check(is_equal_approx(SkateBoard.flow_speed(0.0), 1.0) and is_equal_approx(SkateBoard.flow_speed(SkateBoard.FLOW_MAX), 1.0 + SkateBoard.FLOW_SPEED_K) and is_equal_approx(SkateBoard.flow_speed(SkateBoard.FLOW_MAX * 0.5), 1.0 + SkateBoard.FLOW_SPEED_K * 0.5),
			"FLOW sets the cruise, x1 empty .. x%.1f full" % (1.0 + SkateBoard.FLOW_SPEED_K))

# --- THE CIRCUIT (T 2026-12-09: "study multiple courses and create one test map"; docs/course-study.md) ---
func _checks_circuit() -> void:
	var cp: PackedVector3Array = SkateCircuit.plan().pts
	var c_le := cp[cp.size() - 1]
	var c_st := cp[0]
	check(Vector2(c_le.x - c_st.x, c_le.z - c_st.z).length() < 12.0 and absf(c_le.y - c_st.y - SkateCircuit.LEDGE_H) < 0.05, "CIRCUIT: the plan closes: THE LEDGE ends %d m over the start of the road below" % int(SkateCircuit.LEDGE_H))
	var lap := 0.0
	for i in range(1, cp.size()):
		lap += cp[i].distance_to(cp[i - 1])
	var lap_t := lap / (SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K))
	var c_vmax := SkateBoard.CHAIN_MAX * sqrt(SkateTrack.K)
	var c_ypp := 0.0
	for i in range(1, cp.size() - 1):
		c_ypp = maxf(c_ypp, -(cp[i + 1].y - 2.0 * cp[i].y + cp[i - 1].y) / pow(SkateCircuit.PLAN_STEP, 2.0))
	print("circuit: lap %.0f m = %.1f s at cruise; worst crest v2/R %.1f at %.0f m/s (g %.0f)" % [lap, lap_t, c_vmax * c_vmax * c_ypp, c_vmax, SkateBoard.G])
	check(lap_t > 40.0 and lap_t < 70.0, "CIRCUIT: a lap at cruise takes 40-70 s (the study: 41-56 s laps at race speed)")
	check(c_vmax * c_vmax * c_ypp < SkateBoard.G, "CIRCUIT: every crest holds the board down even at CHAIN_MAX (v2/R < g)")
	# THE LANDFORM (T 2026-12-09: "elevation changes ... we need way more"): the road's height legs (4 m+ hysteresis)
	var legs := []
	var ext := cp[0].y
	var dirn := 0
	for q in cp:
		if dirn >= 0 and q.y > ext:
			ext = q.y
			dirn = 1 if dirn == 0 and ext > cp[0].y + 4.0 else dirn
		elif dirn <= 0 and q.y < ext:
			ext = q.y
		if dirn >= 0 and q.y < ext - 4.0:
			legs.append(ext)
			ext = q.y
			dirn = -1
		elif dirn <= 0 and q.y > ext + 4.0:
			legs.append(ext)
			ext = q.y
			dirn = 1
	legs.append(ext)
	var climb := 0.0
	for i in range(1, cp.size()):
		climb += maxf(0.0, cp[i].y - cp[i - 1].y)
	print("circuit landform: height turning points %s, climb a lap %.0f m, height %.0f..%.0f m" % [str(legs.map(func(x): return snappedf(x, 0.1))), climb, Array(cp).map(func(q): return q.y).min(), Array(cp).map(func(q): return q.y).max()])
	check(legs.size() >= 6 and climb > 40.0, "CIRCUIT LANDFORM: 6+ height legs a lap (+ THE DROP) and a 40 m+ climb (the flat map: 4 turns, 13 m)")
	var c_bad := 0                                  # roads that overlap in plan: LEVEL (a junction) or 12 m+ apart (a bridge)
	var c_bad_at := Vector3.ZERO
	for i in range(0, cp.size(), 2):
		for j in range(i + 60, cp.size(), 2):
			if Vector2(cp[i].x - cp[j].x, cp[i].z - cp[j].z).length() < SkateTrack.ROAD_W:
				var dy := absf(cp[i].y - cp[j].y)
				if dy > 0.3 and dy < 12.0:
					c_bad += 1
					c_bad_at = cp[i]
	check(c_bad == 0, "CIRCUIT: where two roads overlap they are level (THE ROOF over THE CLIMB's top) or 12 m+ apart (THE SADDLE over THE TRENCH) (%d bad, at %s)" % [c_bad, str(c_bad_at)])
	var c_cover := -INF                             # the carved land never covers the road
	var c_cut := 0.0
	for q in cp:
		c_cover = maxf(c_cover, SkateCircuit.land_at(q.x, q.z) - q.y)
		c_cut = maxf(c_cut, SkateCircuit.land_h(q.x, q.z) - q.y)
	print("circuit land: worst land over the road %.2f m, deepest cut %.1f m" % [c_cover, c_cut])
	check(c_cover < 0.0, "CIRCUIT LANDFORM: the carved land stays under the road everywhere")
	check(c_cut > 20.0, "CIRCUIT LANDFORM: the road is CARVED into the solid (a cut 20 m+ deep: THE TRENCH, THE CLIMB)")
	var c_turns := SkateCourse.find_turns(cp)
	var c_hp := SkateCircuit.pos(SkateCircuit.at("THE HAIRPIN"))
	check(c_turns.size() == 1 and (c_turns[0].pos as Vector3).distance_to(c_hp) < 10.0, "CIRCUIT: ONE signed hard turn a lap, THE HAIRPIN (the study: 1-2 signs a lap; found %d)" % c_turns.size())
	var c_spot_ok := true
	for sp in SkateCircuit.C_SPOTS:
		var spp := SkateCircuit.pos(SkateCircuit.at(sp[0], sp[1]))
		for kp in SkateCircuit.C_KICKERS:
			var ki := SkateCircuit.at(kp[0], kp[1])
			var kf: Vector3 = SkateCircuit.pos(ki) + SkateCircuit.dir(ki).cross(Vector3.UP) * kp[2]
			if Vector2(spp.x - kf.x, spp.z - kf.z).length() < SkateTrack.KICK_L + 5.0:
				c_spot_ok = false
	check(c_spot_ok, "CIRCUIT: no spawn spot sits in a kicker")
	for cn in ["circ_blocks", "circ_hairpin", "circ_drop", "circ_drop_pop", "circ_start", "circ_plaza_pop", "circ_kick_pop"]:
		var cc := _case(cn)
		print("%s: bails %d, off road %.1f m at %s, speed end %.1f, lands %s, launches %d" % [cn, cc.bails, cc.get("circ_off", 0.0), str(cc.get("circ_off_at", Vector3.ZERO)), cc.b.speed(), str(cc.lands.map(func(x): return [x.pos.snapped(Vector3.ONE * 0.1), x.clean, snappedf(x.info.air, 0.01)])), cc.launches.size()])
		check(cc.bails == 0 and cc.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5, "CIRCUIT %s: ridden on AUTO, no bail, on the road" % cn)
	var cs := _case("circ_start")                   # START > THE CLIMB (0 > 24 m in a cut), from a standstill
	var cs_top: float = cs.ys.max()
	print("circ_start: top %.1f m, airs %d" % [cs_top, cs.takeoffs.size()])
	check(cs.takeoffs.is_empty() and cs_top > SkateCircuit.ROOF_H, "CIRCUIT: START climbs THE CLIMB (a 24 m cut) from a standstill, no hop")
	var chp := _case("circ_roof")                   # THE ROOF rolls over THE CLIMB's level top: a crossing, not a step
	var x_cr := SkateCircuit.pos(SkateCircuit.at("THE ROOF")).x
	var c_cross_z := SkateCircuit.pos(SkateCircuit.at("THE CLIMB", SkateCircuit.CLIMB_L)).z
	var chp_past := false
	for i in chp.zs.size():
		if chp.zs[i] > c_cross_z + 10.0 and absf(chp.xs[i] - x_cr) < 6.0:
			chp_past = true
	var chp_hop: Array = chp.takeoffs.filter(func(x): return absf(x.pos.z - c_cross_z) < 25.0)
	print("circ_roof: past the crossing %s, airs at it %d, bails %d, off road %.1f at %s" % [str(chp_past), chp_hop.size(), chp.bails, chp.get("circ_off", 0.0), str(chp.get("circ_off_at", Vector3.ZERO))])
	check(chp_past and chp_hop.is_empty() and chp.bails == 0 and chp.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5, "CIRCUIT: THE ROOF rolls over the level crossing on THE CLIMB's top (no hop, no step)")
	var big_land := func(cx): return cx.lands.filter(func(x): return x.info.air > 1.0).front() if cx.lands.any(func(x): return x.info.air > 1.0) else {}
	var cdr := _case("circ_drop")
	var cdl: Dictionary = big_land.call(cdr)       # the first big air (a spawn on the dome's slope gives a short hop first)
	check(not cdl.is_empty() and cdl.clean and cdl.pos.y < 1.5 and cdr.launches.is_empty(), "CIRCUIT: rolling off THE LEDGE (no pop) drops %d m onto the road below, clean" % int(SkateCircuit.LEDGE_H))
	var cdp := _case("circ_drop_pop")
	var cpl: Dictionary = big_land.call(cdp)
	var c_drop0 := SkateCircuit.pos(SkateCircuit.at("THE DROP"))
	check(cdp.launches.size() == 1 and not cpl.is_empty() and cpl.clean and cpl.pos.z > c_drop0.z + 40.0 and cpl.pos.z < c_drop0.z + SkateCircuit.DROP_RUN - 20.0 and absf(cpl.pos.x - c_drop0.x) < 8.0, "CIRCUIT: a pop at THE LEDGE = THE DROP's set arc, clean on the straight below")
	check(not cpl.is_empty() and not cdl.is_empty() and cpl.info.air > cdl.info.air + 0.5, "CIRCUIT: ... a longer air than rolling off (time for a trick)")
	for kn in ["circ_plaza_pop", "circ_kick_pop"]:
		var kc := _case(kn)
		var kl := _first_land(kc)
		var k_rail: bool = not kc.grind_starts.is_empty()
		check(kc.peak - kc.lane.y - kc.start.y > 15.0 and kc.bails == 0 and (k_rail or (not kl.is_empty() and kl.clean)), "CIRCUIT %s: a lip pop off the kicker = a big air (peak %.0f m), then a clean landing or a rail catch ON the road" % [kn, kc.peak - kc.lane.y - kc.start.y])
	# --- SCRIPTED RAMP LINES ---
	var lsh := SkateBoard.line_shape(Vector3.ZERO, Vector3(0, -22, 90), 6.0, sqrt(SkateTrack.K))
	var l_top := -INF
	for li in 101:
		l_top = maxf(l_top, SkateBoard.line_at(Vector3.ZERO, Vector3(0, -22, 90), lsh.x, li / 100.0).y)
	var lsu := SkateBoard.line_shape(Vector3.ZERO, Vector3(0, 5, 85), 16.0, sqrt(SkateTrack.K))
	var lu_top := -INF
	for lj in 101:
		lu_top = maxf(lu_top, SkateBoard.line_at(Vector3.ZERO, Vector3(0, 5, 85), lsu.x, lj / 100.0).y)
	check(absf(l_top - 6.0) < 0.1 and absf(lu_top - 21.0) < 0.1 and SkateBoard.line_at(Vector3.ZERO, Vector3(0, -22, 90), lsh.x, 1.0).distance_to(Vector3(0, -22, 90)) < 0.001 and lsh.y > 2.0 and lsh.y < 4.0,
			"SCRIPTED LINE maths: the apex is h m over the higher end (drop %.2f, rise %.2f), it ends ON the landing spot, %.1f s" % [l_top, lu_top, lsh.y])
	var lf := _case("circ_line_fast")
	var lk := _case("circ_kick_pop")
	var lf_l := _first_land(lf)
	var lk_l := _first_land(lk)
	var lf_v0: float = lf.launches[0].v.length() if not lf.launches.is_empty() else 0.0
	print("circ_line_fast: launches %d | land %s (circ_kick_pop %s) | spin %.0f | launch speed %.1f | bails %d" % [lf.launches.size(), str(lf_l.get("pos", Vector3.ZERO)), str(lk_l.get("pos", Vector3.ZERO)), absf(lf_l.get("info", {}).get("spin", 0.0)) if lf_l.has("info") else 0.0, lf_v0, lf.bails])
	check(not lf_l.is_empty() and not lk_l.is_empty() and Vector2(lf_l.pos.x - lk_l.pos.x, lf_l.pos.z - lk_l.pos.z).length() < 6.0 and lf.launches.size() == 1 and lf.bails == 0 and lf_l.clean,
			"SCRIPTED LINE: THE KICK at a boost speed WITH a held spin lands on the SAME spot as at cruise with no spin (%.1f m apart)" % (Vector2(lf_l.get("pos", Vector3.ZERO).x - lk_l.get("pos", Vector3.ZERO).x, lf_l.get("pos", Vector3.ZERO).z - lk_l.get("pos", Vector3.ZERO).z).length() if not lf_l.is_empty() and not lk_l.is_empty() else -1.0))
	# --- DRIFT-MATCHED TURNS ---
	var dr_r := SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K) / SkateBoard.DRIFT_RATE
	var dr_ok := not SkateCircuit.turns().is_empty()
	for tn in SkateCircuit.turns():
		dr_ok = dr_ok and absf(tn[3] - dr_r) < dr_r * 0.1
	check(dr_ok, "DRIFT TURNS: every turn piece (%d) is within 10%% of the centred-stick drift radius at cruise (%.1f m)" % [SkateCircuit.turns().size(), dr_r])
	var spk := _case("drift_spike")
	var spk_sv: Array = spk.b.get_meta("sv", [])
	var spk_rel: float = spk.drifts[0].speed if spk.drifts.size() > 0 else 0.0
	var spk_peak := 0.0
	var spk_peak_t := 0.0
	for e in spk_sv:
		if e[1] > spk_peak:
			spk_peak = e[1]
			spk_peak_t = e[0]
	var spk_back := 99.0                         # seconds from the peak until the speed is back near the release speed
	for e in spk_sv:
		if e[0] > spk_peak_t and e[1] < spk_rel + 1.5:
			spk_back = e[0] - spk_peak_t
			break
	print("drift_spike: release %.1f, peak %.1f (+%.1f), back to the release speed %.2f s after the peak" % [spk_rel, spk_peak, spk_peak - spk_rel, spk_back])
	check(spk.drifts.size() == 1 and spk.drifts[0].tier == 2 and spk_peak - spk_rel > SkateBoard.DRIFT_ADD[1] * spk.b.sk and spk_back < SkateBoard.DRIFT_FALL_T + 0.3,
			"DRIFT BOOST SPIKE: a max drift boost peaks higher than a tier-1 add, then falls SHARPLY back in under %.2f s" % (SkateBoard.DRIFT_FALL_T + 0.3))
	var cdft := _case("circ_drift")
	print("circ_drift: drifts %s | bails %d | off road %.1f at %s | speed end %.1f | lands %s" % [str(cdft.drifts.map(func(x): return [x.tier, snappedf(x.speed, 0.1)])), cdft.bails, cdft.get("circ_off", 0.0), str(cdft.get("circ_off_at", Vector3.ZERO)), cdft.b.speed(), str(cdft.lands.map(func(x): return [x.info.get("grade", "?"), x.clean]))])
	check(cdft.drifts.size() >= 3 and cdft.drifts.all(func(x): return x.tier >= 1) and cdft.bails == 0 and cdft.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5 and cdft.b.speed() > SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K) - 1.0,
			"DRIFT TURNS: THE BLOCKS in drifts = 3+ DRIFT BOOSTS (a 90 at 45 m/s+ is too short to charge), on the road, no bail, out at cruise (a spike falls back to it)")
	# --- THE BORE ---
	var bsp := SkateCircuit.bore_span()
	var b_cover := INF
	for bi in range(bsp.x, bsp.y + 1):
		var bq := SkateCircuit.pos(bi)
		b_cover = minf(b_cover, SkateCircuit.land_h(bq.x, bq.z) - bq.y)
	var b_lid := SkateCircuit.bore_lid()
	var lid_low := INF
	var b_all: PackedVector3Array = SkateCircuit.plan().pts
	for lv in range(0, b_lid.size(), 9):
		var lq: Vector3 = b_lid[lv]
		var lbest := INF
		var ly := 0.0
		for bk in range(bsp.x, bsp.y + 1, 2):
			var ld2 := Vector2(b_all[bk].x - lq.x, b_all[bk].z - lq.z).length_squared()
			if ld2 < lbest:
				lbest = ld2
				ly = b_all[bk].y
		if lbest < pow(SkateTrack.ROAD_W * 0.5 + 2.0, 2.0):
			lid_low = minf(lid_low, lq.y - ly)
	print("THE BORE: %d m long, cover %.1f m min, lid %d triangles, lowest lid over the road %.1f m" % [bsp.y - bsp.x, b_cover, b_lid.size() / 3, lid_low])
	check(bsp.y - bsp.x > 80 and b_cover > SkateCircuit.BORE_H + 2.0 and b_lid.size() > 300 and lid_low > SkateCircuit.BORE_H + 1.0,
			"THE BORE: an underground stretch (80 m+) with the land on top (cover over BORE_H + 2 m, its lid never down into the tunnel)")
	var cbo := _case("circ_bore")
	var bo_end := Vector3(cbo.xs[-1], cbo.ys[-1], cbo.zs[-1])
	var bo_i := 0
	var bo_d := INF
	for bk2 in range(bsp.x - 100, mini(bsp.y + 300, b_all.size())):
		var bd2 := bo_end.distance_squared_to(b_all[bk2])
		if bd2 < bo_d:
			bo_d = bd2
			bo_i = bk2
	var bo_off := 0.0                               # off the road line INSIDE the bore (past it: THE TRENCH's pipe walls)
	var bo_off_at := Vector3.ZERO
	for si in cbo.xs.size():
		var sp3 := Vector3(cbo.xs[si], cbo.ys[si], cbo.zs[si])
		var sbest := INF
		var sbi := 0
		for bk3 in range(bsp.x - 40, bsp.y + 40, 2):
			var sd3 := sp3.distance_squared_to(b_all[bk3])
			if sd3 < sbest:
				sbest = sd3
				sbi = bk3
		if sbi >= bsp.x and sbi <= bsp.y and sqrt(sbest) > bo_off:
			bo_off = sqrt(sbest)
			bo_off_at = sp3
	print("circ_bore: drifts %s | bails %d | off the line in the bore %.1f at %s | end at plan %d (bore out %d) | airs %d" % [str(cbo.drifts.map(func(x): return [x.tier, snappedf(x.speed, 0.1)])), cbo.bails, bo_off, str(bo_off_at.snapped(Vector3.ONE * 0.1)), bo_i, bsp.y, cbo.takeoffs.size()])
	check(cbo.bails == 0 and bo_off < SkateTrack.ROAD_W * 0.5 and bo_i > bsp.y and not cbo.drifts.is_empty(),
			"THE BORE: ridden through at cruise, its turn in a drift (a DRIFT BOOST underground), out the far portal, no bail")
	# --- BARRICADES ---
	var bars := SkateCircuit.barricades()
	var bar_walled := bars.filter(func(x): return SkateCircuit.walled(x.i))
	var bar_drop := [0, 0]
	for bb in bars:
		if bb.i >= SkateCircuit.at("THE DROP", 60.0) and bb.i <= SkateCircuit.at("THE DROP", 120.0):
			bar_drop[0 if bb.side < 0.0 else 1] += 1
	var cross_i := SkateCircuit.at("THE ROOF", 0.0)
	var x_ok := true                                # no wall where THE ROOF meets THE CLIMB's top at grade
	for bb2 in bars:
		for ck in range(SkateCircuit.at("THE CLIMB", 0.0), SkateCircuit.at("THE PLAZA", 0.0), 3):
			if absi(bb2.i - ck) > 40 and absf(SkateCircuit.pos(ck).y - bb2.pos.y) < 3.0 and Vector2(SkateCircuit.pos(ck).x - bb2.pos.x, SkateCircuit.pos(ck).z - bb2.pos.z).length() < SkateTrack.ROAD_W * 0.5 - 1.0:
				x_ok = false
	print("BARRICADES: %d blocks, %d inside walled stretches, THE DROP straight L %d R %d, crossing clear %s" % [bars.size(), bar_walled.size(), bar_drop[0], bar_drop[1], x_ok])
	check(bars.size() > 200 and bar_walled.is_empty() and bar_drop[0] >= 12 and bar_drop[1] >= 12 and x_ok,
			"BARRICADES: walls on both edges of the open road (THE DROP straight), none in a walled stretch, none across a road that meets at grade")
	for wgn in ["circ_wall_glance", "circ_wall_nose"]:
		var wgc := _case(wgn)
		var wg_far := 0.0
		for wgi in wgc.xs.size():
			var wg_d := SkateTrack.off_line(Vector3(wgc.xs[wgi], wgc.ys[wgi], wgc.zs[wgi]), SkateCircuit.plan().pts)   # (the whole lap: it runs past its route)
			if OS.has_environment("SKDBG") and wgi % 10 == 0:
				print("  %s %d %s off %.1f" % [wgn, wgi, str(Vector3(wgc.xs[wgi], wgc.ys[wgi], wgc.zs[wgi]).snapped(Vector3.ONE * 0.1)), wg_d])
			wg_far = maxf(wg_far, wg_d)
		var wg_pts: PackedVector3Array = SkateCircuit.plan().pts
		var wg_i := [0, 0]
		for wge in 2:                            # metres FORWARD along the road (plan points are 1 m apart)
			var wgp := Vector3(wgc.xs[0 if wge == 0 else -1], wgc.ys[0 if wge == 0 else -1], wgc.zs[0 if wge == 0 else -1])
			var wg_bd := INF
			for wgk in wg_pts.size():
				var wgdd := Vector3(wg_pts[wgk].x - wgp.x, (wg_pts[wgk].y - wgp.y) * 2.0, wg_pts[wgk].z - wgp.z).length_squared()
				if wgdd < wg_bd:
					wg_bd = wgdd
					wg_i[wge] = wgk
		var wg_run: int = wg_i[1] - wg_i[0]
		print("%s: glances %d, speed end %.1f, ran %d m forward, furthest off the line %.1f, bails %d" % [wgn, wgc.b.wall_glances, wgc.b.speed(), wg_run, wg_far, wgc.bails])
		check(wgc.b.wall_glances > 0 and wgc.b.speed() > 15.0 and wg_run > 40.0 and wg_far < SkateTrack.ROAD_W * 0.5 + 0.2 and wgc.bails == 0,
				"WALL GLANCE %s: a board driven at a barricade (hands off, AUTO on) slides along it and rolls on, never stuck" % wgn)
	var sl_b: SkateBoard = _case("circ_spin_line").b
	var sl_turn := rad_to_deg((sl_b.get_meta("h0", Vector3.FORWARD) as Vector3).angle_to(sl_b.get_meta("h1", Vector3.BACK)))
	print("circ_spin_line: spun %.0f deg in a free air, the line turned %.2f deg" % [rad_to_deg(absf(sl_b.get_meta("spun", 0.0))), sl_turn])
	check(sl_b.has_meta("h1") and absf(sl_b.get_meta("spun", 0.0)) > 1.5 and sl_turn < 1.0,
			"SET LINE: a spin held all air long on THE CIRCUIT does not bend the line (T: tricks threw her into the bank)")
	var bf := _case("circ_bail_face")
	var bf_org: Vector3 = (bf.b.get_parent() as Node3D).global_position
	var bf_fw: Vector3 = SkateCircuit.road_dir_at((bf.b.global_position as Vector3) - bf_org)
	var bf_nose: Vector3 = -(bf.b.board.z as Vector3)
	print("circ_bail_face: bails %d, nose . course %.2f, speed %.1f along the course %.1f, fakie %s" % [bf.bails, bf_nose.dot(bf_fw), bf.b.speed(), bf.b.velocity.dot(bf_fw), str(bf.b.fakie)])
	check(bf.bails == 1 and bf.b.bail_t <= 0.0 and bf_nose.dot(bf_fw) > 0.9 and bf.b.velocity.dot(bf_fw) > 3.0 and not bf.b.fakie,
			"BAIL FACE: a crash with the nose pointing back up THE CIRCUIT gets up facing the course way and rolls forward (not FAKIE)")
	for scn in ["circ_set_trench", "circ_set_ledge"]:
		var scc := _case(scn)
		var sc_far := 0.0
		for sci in scc.xs.size():
			sc_far = maxf(sc_far, SkateTrack.off_line(Vector3(scc.xs[sci], scc.ys[sci], scc.zs[sci]), SkateCircuit.plan().pts))
		print("%s: popped %.1f m before the top, free %.2f s, on its line %s, bails %d, furthest off the line %.1f" % [scn, scc.b.get_meta("pop_d", -1.0), scc.b.get_meta("free_t", 0.0), str(scc.b.get_meta("lined", false)), scc.bails, sc_far])
		check(scc.b.get_meta("popped", false) and scc.b.get_meta("lined", false) and scc.bails == 0 and sc_far < SkateTrack.ROAD_W * 0.5,
				"SET CHANGE %s: a pop before a level change (with a spin held) rides a SCRIPTED line onto the road, no bail" % scn)
	var clr_b: SkateBoard = _case("circ_wall_glance").b    # CAMERA CLEAR (T's phone video: the camera ended INSIDE the rider)
	var cc_org := (clr_b.get_parent() as Node3D).global_position
	var cc_bar: Dictionary = SkateCircuit.barricades()[0]
	for cbb in SkateCircuit.barricades():
		if (cbb.pos as Vector3).distance_to(clr_b.global_position - cc_org) < (cc_bar.pos as Vector3).distance_to(clr_b.global_position - cc_org):
			cc_bar = cbb
	var cc_eye: Vector3 = cc_org + cc_bar.pos - (cc_bar.right as Vector3) * cc_bar.side * 3.0 + Vector3.UP * 1.5   # 3 m inside the wall
	var cc_want: Vector3 = cc_eye + (cc_bar.right as Vector3) * cc_bar.side * 8.0                            # 5 m outside it
	var cc_got := SkateTestScene.cam_clear(clr_b, cc_eye, cc_want)
	var cc_low := SkateTestScene.cam_clear(clr_b, cc_eye, cc_eye + Vector3.DOWN * 6.0)                       # into the road: solid
	print("camera clear: through a barricade %.2f m off the wanted spot | into the road -> %.1f m over the eye" % [cc_got.distance_to(cc_want), cc_low.y - cc_eye.y])
	check(cc_got.distance_to(cc_want) < 0.01 and cc_low.y > cc_eye.y, "CAMERA CLEAR: the camera sees THROUGH the invisible barricade walls, and a solid hit close to the rider lifts it (never inside the rider)")
	var cwl := _case("circ_wall")
	var cw_route: PackedVector3Array = cwl.b.get_meta("route")
	var cw_far := 0.0
	var cw_at := Vector3.ZERO
	for wi2 in cwl.xs.size():
		var cw_d := SkateTrack.off_line(Vector3(cwl.xs[wi2], cwl.ys[wi2], cwl.zs[wi2]), cw_route)
		if cw_d > cw_far:
			cw_far = cw_d
			cw_at = Vector3(cwl.xs[wi2], cwl.ys[wi2], cwl.zs[wi2])
	print("circ_wall: furthest off the line %.1f m (road edge %.1f) at %s | bails %d | speed end %.1f" % [cw_far, SkateTrack.ROAD_W * 0.5, str(cw_at), cwl.bails, cwl.b.speed()])
	check(cw_far < SkateTrack.ROAD_W * 0.5 + 0.2 and cwl.bails == 0 and cwl.b.speed() > 15.0,
			"BARRICADES: steering hard at one on an open straight, the board stays ON the road (no bail, still rolling)")
	var c_run_ok := true                            # every kicker: KICK_RUNOUT m of straight road after its lip
	for kp in SkateCircuit.C_KICKERS:
		var k0 := SkateCircuit.at(kp[0], kp[1])
		var k1 := SkateCircuit.at(kp[0], kp[1] + SkateTrack.KICK_L + SkateCircuit.KICK_RUNOUT)
		if SkateCircuit.dir(k0).dot(SkateCircuit.dir(k1)) < 0.999:
			c_run_ok = false
	check(c_run_ok, "CIRCUIT: every kicker has %d m of straight road after its lip" % int(SkateCircuit.KICK_RUNOUT))
	# --- the kit on the landform (shared lanes) ---
	var cdrl := _case("circ_dome_rail")
	var d_grind: Array = cdrl.grinds.filter(func(g): return g.name == "DOME RAIL")
	var d_dist: float = d_grind.reduce(func(acc, g): return acc + g.dist, 0.0)
	print("circ_dome_rail: grinds %s | bails %d | off road %.1f at %s | peak %.1f | lands %s" % [str(cdrl.grinds.map(func(g): return [g.name, snappedf(g.dist, 0.1), g.bailed])), cdrl.bails, cdrl.get("circ_off", 0.0), str(cdrl.get("circ_off_at", Vector3.ZERO)), cdrl.peak - cdrl.lane.y, str(cdrl.lands.map(func(x): return [x.pos.snapped(Vector3.ONE * 0.1), x.clean]))])
	check(d_dist > 100.0 and cdrl.peak - cdrl.lane.y > SkateCircuit.DOME_Y + SkateTrack.RAIL_H - 1.0 and cdrl.bails == 0 and cdrl.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5, "CIRCUIT DOME RAIL: an ollie in its ENTRY LANE rides a set line onto it, a 100 m+ grind OVER the dome's top, back on the road")
	var cem := _case("circ_entry_mid")
	print("circ_entry_mid: grinds %s | bails %d | off road %.1f | pops %d" % [str(cem.grinds.map(func(g): return g.name)), cem.bails, cem.get("circ_off", 0.0), cem.pops.size()])
	check(cem.pops.size() >= 1 and cem.grinds.is_empty() and cem.bails == 0 and cem.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5, "RAIL ENTRY LANE: a pop in the road's middle beside it is a free ollie (no line onto a rail 5.5 m away)")
	for hop_n in ["circ_hop_wall", "circ_hop_away"]:
		var hc := _case(hop_n)
		var h_dome: Array = hc.grinds.filter(func(g): return g.name == "DOME RAIL")
		var h_right: float = hc.b.get_meta("hop_right", 0.0)
		print("%s: hop toward wall %s | DOME grinds %d %s | bails %d | off road %.1f" % [hop_n, str(h_right > 0.0), h_dome.size(), str(h_dome.map(func(g): return snappedf(g.dist, 0.1))), hc.bails, hc.get("circ_off", 0.0)])
		if h_right > 0.0:
			check(h_dome.size() >= 2 and hc.bails == 0 and hc.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5, "RAIL SIDE EXIT toward a near wall: refused, the hop stays in line and re-locks (no throw into the wall)")
		else:
			check(h_dome.size() == 1 and hc.bails == 0 and hc.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5 - 1.0, "RAIL SIDE EXIT away from the wall: it jumps off onto the open road and stops drifting short of the far wall")
	var ent_ok := true
	for rr in SkateCircuit.RAILS:
		var e_a := SkateCircuit.at(rr[1], rr[2] - SkateCircuit.RAIL_ENTRY[0])
		var e_b := SkateCircuit.at(rr[1], rr[2] - SkateCircuit.RAIL_ENTRY[1])
		var e_lane := {"lane": [SkateCircuit.pos(e_a) + SkateCircuit.dir(e_a).cross(Vector3.UP) * rr[4], SkateCircuit.pos(e_b) + SkateCircuit.dir(e_b).cross(Vector3.UP) * rr[4], SkateCircuit.RAIL_ENTRY[2]]}
		var e_mid := (e_a + e_b) / 2
		var e_on: Vector3 = SkateCircuit.pos(e_mid) + SkateCircuit.dir(e_mid).cross(Vector3.UP) * rr[4]
		var e_off: Vector3 = SkateCircuit.pos(e_mid) + SkateCircuit.dir(e_mid).cross(Vector3.UP) * (rr[4] - signf(rr[4]) * 3.0)
		if not SkateBoard.in_lane(e_lane, e_on) or SkateBoard.in_lane(e_lane, e_off):
			ent_ok = false
	check(ent_ok, "RAIL ENTRY LANES: every circuit rail's lane holds its own line and NOT a point 3 m toward the road's middle")
	var csw := _case("circ_trench_wall")
	var sw_route: PackedVector3Array = csw.b.get_meta("route")
	var sw_air: Array = csw.takeoffs.filter(func(x): return SkateTrack.off_line(x.pos, sw_route) > SkateTrack.ROAD_W * 0.5 - 1.0)   # an air off a wall (its foot is the road edge)
	var sw_end := Vector3(csw.xs[-1], csw.ys[-1], csw.zs[-1])
	print("circ_trench_wall: wall airs %d (%s) | lands %s | bails %d | end off road %.1f" % [sw_air.size(), str(sw_air.map(func(x): return x.pos.snapped(Vector3.ONE * 0.1))), str(csw.lands.map(func(x): return [x.pos.snapped(Vector3.ONE * 0.1), x.clean])), csw.bails, SkateTrack.off_line(sw_end, sw_route)])
	check(not sw_air.is_empty() and csw.bails == 0 and SkateTrack.off_line(sw_end, sw_route) < SkateTrack.ROAD_W * 0.5, "CIRCUIT TRENCH WALL: steer into a pipe wall of THE TRENCH = a wall air, it comes back in, no bail, back on the road")
	# THE R1-R6 REBUILD (T 2026-12-09: "Does riders have this many stretches of straight forward areas?" ->
	# the MEASURED NOTES -> "yes rebuild it")
	var c_gaps := SkateCircuit.plain_gaps()
	var c_gap0: Array = c_gaps[0] if not c_gaps.is_empty() else [0.0, 0]
	var c_str := 0
	for i in range(2, cp.size() - 2):
		var sa := Vector2(cp[i].x - cp[i - 2].x, cp[i].z - cp[i - 2].z).normalized()
		var sb := Vector2(cp[i + 2].x - cp[i].x, cp[i + 2].z - cp[i].z).normalized()
		if absf(sa.angle_to(sb)) / 2.0 < 1.0 / 300.0:
			c_str += 1
	var c_str_k := float(c_str) / cp.size()
	var go_t := (SkateCircuit.at("THE LEDGE") - SkateCircuit.at("START")) * SkateCircuit.PLAN_STEP / (SkateBoard.AUTO_CRUISE * sqrt(SkateTrack.K))
	print("circuit R1-R6: longest plain %.0f m at %s (max %.0f) | straight %.0f %% | start > ledge %.1f s at cruise | bends with arrows %d" % [c_gap0[0], str(cp[c_gap0[1]].snapped(Vector3.ONE)), SkateCircuit.PLAIN_MAX, 100.0 * c_str_k, go_t, SkateCircuit.bends().size()])
	check(c_gap0[0] <= SkateCircuit.PLAIN_MAX, "CIRCUIT R1: no plain stretch over %d m (~4 s at cruise): every straight carries a thing" % int(SkateCircuit.PLAIN_MAX))
	check(c_str_k > 0.4 and c_str_k < 0.6, "CIRCUIT R2: about half the lap is straight (was 74 %)")
	check(SkateCircuit.bends().size() >= 8, "CIRCUIT R6: chevron boards on every bend at R %d or tighter (%d bends)" % [int(SkateCircuit.ARROW_R), SkateCircuit.bends().size()])
	var cgo := _case("circ_go")
	var go_l: Dictionary = cgo.launches[0] if not cgo.launches.is_empty() else {}
	print("circ_go: first launch at %s s, bails %d, lands %s" % [str(go_l.get("t", -1.0)), cgo.bails, str(cgo.lands.map(func(x): return [x.pos.snapped(Vector3.ONE * 0.1), x.clean]))])
	check(not go_l.is_empty() and go_l.t > 3.0 and go_l.t < 7.0 and cgo.bails == 0, "CIRCUIT R3: from a standstill at the START gate, the first air (THE LEDGE pop) comes 3-7 s in")
	var croof := _case("circ_roof")
	print("circ_roof (THE TUBE + pads): pad bursts %s, airs %d %s, bails %d" % [str(croof.pad_hits.map(func(x): return snappedf(x.speed, 0.1))), croof.takeoffs.size(), str(croof.takeoffs.map(func(x): return x.pos.snapped(Vector3.ONE * 0.1))), croof.bails])
	var t_a := SkateCircuit.pos(SkateCircuit.at(SkateCircuit.TUBE[0], SkateCircuit.TUBE[1]))
	var t_b := SkateCircuit.pos(SkateCircuit.at(SkateCircuit.TUBE[0], SkateCircuit.TUBE[2]))
	var tube_airs: Array = croof.takeoffs.filter(func(x): return absf(x.pos.y - t_a.y) < 4.0 and (x.pos - t_a).dot(t_b - t_a) > 0.0 and (x.pos - t_b).dot(t_a - t_b) > 0.0)
	check(croof.pad_hits.size() >= 1 and tube_airs.is_empty() and croof.bails == 0, "CIRCUIT R4 + R5: through THE TUBE on the roof, its floor SPEED PADS add speed, no air in it, no bail")
	var chs := _case("circ_hoops")
	var chp_miss := _case("circ_hairpin")
	print("circ_hoops: passes %s | bails %d | off road %.1f | centre line (circ_hairpin) passes %d" % [str(chs.hoops.map(func(x): return [x.link, x.done, snappedf(x.speed, 0.1)])), chs.bails, chs.get("circ_off", 0.0), chp_miss.hoops.size()])
	check(chs.hoops.size() == 3 and chs.hoops[-1].done and chs.hoops[-1].link == 3 and chs.bails == 0 and chs.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5, "CIRCUIT HOOPS: thread the 3 rings on THE SADDLE in order = LINK 1, 2, 3 + the LINK burst")
	check(chs.hoops.size() == 3 and chs.hoops[-1].speed > chs.hoops[0].speed + 3.0, "CIRCUIT HOOPS: ... the chain adds speed")
	check(chp_miss.hoops.is_empty(), "CIRCUIT HOOPS: the centre line misses them (a ring sits 3 m to one side: a line to read)")
	var crest_top := SkateCircuit.pos(SkateCircuit.at(SkateCircuit.CRESTS[0][0], SkateCircuit.CRESTS[0][1]))
	var near_crest := func(x): return Vector2(x.pos.x - crest_top.x, x.pos.z - crest_top.z).length() < 25.0
	var ccr := _case("circ_crest")
	var ccb := _case("circ_crest_boost")
	var cb_air: Array = ccb.takeoffs.filter(near_crest)
	var cb_land := _first_land(ccb)
	print("circ_crest: cruise airs %d, off road %.1f, bails %d | boost airs %d %s, peak %.1f, land %s, off road %.1f, bails %d" % [ccr.takeoffs.filter(near_crest).size(), ccr.get("circ_off", 0.0), ccr.bails, cb_air.size(), str(cb_air.map(func(x): return x.v.snapped(Vector3.ONE * 0.1))), ccb.peak - ccb.lane.y, str(cb_land.get("pos", Vector3.ZERO)), ccb.get("circ_off", 0.0), ccb.bails])
	check(ccr.takeoffs.filter(near_crest).is_empty() and ccr.bails == 0 and ccr.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5, "CIRCUIT THE RISE: at cruise its crest is ridden (no air)")
	check(cb_air.size() == 1 and ccb.peak - ccb.lane.y > SkateCircuit.RISE_H + 2.0 and ccb.bails == 0 and not cb_land.is_empty() and cb_land.clean and ccb.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5, "CIRCUIT THE RISE: on a boost (over CREST_FLY) its crest gives one air, landed clean on the road")
	var ccm := _case("circ_crest_max")
	var cm_land := _first_land(ccm)
	var cm_peak: float = ccm.ys.slice(0, mini(ccm.ys.size(), 120)).max() - ccm.lane.y   # the first 2 s: the crest air
	var c_turn_z := SkateCircuit.pos(SkateCircuit.at("THE TRENCH")).z + SkateCircuit.DRIFT_R   # where the trench turn starts
	print("circ_crest_max: start %.0f m/s, crest air peak %.1f m, land %s, bails %d" % [SkateBoard.CHAIN_MAX * sqrt(SkateTrack.K), cm_peak, str(cm_land.get("pos", Vector3.ZERO)), ccm.bails])
	var c_bore_z := SkateCircuit.pos(SkateCircuit.bore_span().x).z                   # THE BORE's portal (the road runs -z here)
	check(cm_peak < SkateCircuit.RISE_H + 6.0 and ccm.bails == 0 and not cm_land.is_empty() and cm_land.clean and cm_land.pos.z > c_turn_z and cm_land.pos.z > c_bore_z + 10.0, "CIRCUIT THE RISE: at the boost cap (CHAIN_MAX) the crest air stays small (vy_max) and lands before THE TRENCH turn, 10 m+ before THE BORE's portal")
	var crest_worst := 0.0
	for cg in SkateCircuit.CRESTS:
		for hi in range(SkateCircuit.at(cg[0], cg[1] - 60.0), SkateCircuit.at(cg[0], cg[1] + 60.0)):
			var y_dd := (cp[hi + 1].y - 2.0 * cp[hi].y + cp[hi - 1].y) / (SkateCircuit.PLAN_STEP * SkateCircuit.PLAN_STEP)
			if y_dd < 0.0:
				crest_worst = maxf(crest_worst, -y_dd * pow(SkateBoard.CHAIN_MAX * sqrt(SkateTrack.K), 2.0))
	print("circuit crests: worst v2/R %.1f at CHAIN_MAX (g %.0f)" % [crest_worst, SkateBoard.G])
	check(crest_worst < SkateBoard.G, "CIRCUIT CREST GATES: THE RISE + THE DOME tops hold the road at CHAIN_MAX (v2/R < g: no fling, only the boost gate)")
	print("circuit physics layers used: %d (max 31)" % _k_layer)
	check(_k_layer <= 31, "test lanes fit in the 32 physics layers")
	# THE SADDLE SET LINE (2026-12-14): lands before hoop 1, the chain still links
	var sd_h1 := SkateCircuit.at(SkateCircuit.HOOPS[0][0][0], SkateCircuit.HOOPS[0][0][1])
	var sd_li := SkateCircuit.at(SkateCircuit.SADDLE_SET[0], SkateCircuit.SADDLE_SET[1] + SkateCircuit.SADDLE_SET[3])
	check(sd_li < sd_h1 - 3, "SADDLE SET LINE: its landing (%d m) is set BEFORE the first HOOP (%d m)" % [int(SkateCircuit.SADDLE_SET[3]), int(SkateCircuit.HOOPS[0][0][1])])
	for sd_n in ["circ_saddle_pop", "circ_saddle_fast", "circ_saddle_early"]:
		var sdc := _case(sd_n)
		var sd_b: SkateBoard = sdc.b
		var sd_land: Vector3 = sd_b.get_meta("land_p", Vector3.INF)
		var sd_to_h1 := (sd_land - SkateCircuit.pos(sd_h1)).dot(SkateCircuit.dir(sd_h1)) if sd_land != Vector3.INF else INF
		var sd_side := (sd_land - SkateCircuit.pos(sd_li)).dot(SkateCircuit.dir(sd_li).cross(Vector3.UP)) if sd_land != Vector3.INF else INF
		print("%s: pop at %.1f m, line from %.1f m (side %.1f), landed %.1f m before hoop 1 (side %.1f) | hoops %s | bails %d | off road %.1f" % [sd_n, sd_b.get_meta("pop_al", NAN), sd_b.get_meta("line_al", NAN), sd_b.get_meta("line_side", NAN), -sd_to_h1, sd_side,
				str(sdc.hoops.map(func(x): return [x.link, x.done, snappedf(x.speed, 0.1)])), sdc.bails, sdc.get("circ_off", 0.0)])
		check(sd_b.has_meta("line_al") and sd_to_h1 < -2.0 and sd_to_h1 > SkateCircuit.SADDLE_SET[3] - SkateCircuit.HOOPS[0][0][1] - 2.0 and sdc.bails == 0, "SADDLE SET LINE %s: a pop at THE SADDLE's edge rides a SCRIPTED line that lands before hoop 1, no bail" % sd_n)
		if sd_n == "circ_saddle_fast":
			continue                              # (the hoop autopilot cannot weave the S at 45 m/s, line or not)
		check(sdc.hoops.size() == 3 and sdc.hoops[-1].done and sdc.hoops[-1].link == 3 and sdc.hoops[-1].speed > sdc.hoops[0].speed + 3.0 and sdc.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5,
				"SADDLE SET LINE %s: ... then the HOOP chain links 1, 2, 3 = the LINK burst" % sd_n)
	var sd_zone := SkateCircuit.set_change_zone(SkateCircuit.SADDLE_SET)
	var sd_box: AABB = sd_zone.aabb
	var sd_z0 := SkateCircuit.at(SkateCircuit.SADDLE_SET[0], SkateCircuit.SADDLE_SET[1] - SkateCircuit.SADDLE_SET[2])
	var sd_other := 0
	for sd_i in cp.size():
		if absi(sd_i - sd_z0) > 40 and sd_box.grow(SkateTrack.ROAD_W * 0.5 - 1.0).has_point(cp[sd_i]) and absf(cp[sd_i].y - sd_box.position.y) < 6.0:
			sd_other += 1
	check(sd_other == 0, "SADDLE SET LINE: its zone does not reach THE CLIMB's road where it crosses THE ROOF (%d points of another road)" % sd_other)
	# RAIL ENTRY CUES (2026-12-14): chevrons IN each lane, the RAIL board over the lane, its post off the road
	var cue_ok := true
	var cue_all := SkateCircuit.rail_cues()
	for cue_k in cue_all.size():
		var cue_rr: Array = SkateCircuit.RAILS[cue_k]
		var cue_a := SkateCircuit.at(cue_rr[1], cue_rr[2] - SkateCircuit.RAIL_ENTRY[0])
		var cue_b := SkateCircuit.at(cue_rr[1], cue_rr[2] - SkateCircuit.RAIL_ENTRY[1])
		var cue_lane := {"lane": [SkateCircuit.pos(cue_a) + SkateCircuit.dir(cue_a).cross(Vector3.UP) * cue_rr[4], SkateCircuit.pos(cue_b) + SkateCircuit.dir(cue_b).cross(Vector3.UP) * cue_rr[4], SkateCircuit.RAIL_ENTRY[2]]}
		for cue_xf in cue_all[cue_k].chev:
			if not SkateBoard.in_lane(cue_lane, (cue_xf as Transform3D).origin) or ((cue_xf as Transform3D).basis.y.normalized()).dot(SkateCircuit.dir(cue_b)) < 0.9:
				cue_ok = false
		var cue_bd: Vector3 = (cue_all[cue_k].board as Transform3D).origin
		var cue_post: Vector3 = (cue_all[cue_k].post as Transform3D).origin
		var cue_side := (cue_post - SkateCircuit.pos(cue_a)).dot(SkateCircuit.dir(cue_a).cross(Vector3.UP))
		if not SkateBoard.in_lane(cue_lane, cue_bd) or cue_bd.y - SkateCircuit.pos(cue_a).y < 6.0 or absf(cue_side) < SkateCircuit.half_w(cue_a) + 1.0:
			cue_ok = false
	check(cue_all.size() == SkateCircuit.RAILS.size() and cue_ok, "RAIL ENTRY CUES: every lane has %d chevrons IN it pointing at the rail + a RAIL board 6 m+ over it, its post off the road" % SkateCircuit.CUE_CHEV.size())

## THE RUN (T 2026-12-14: "out of bounds and add a ghost function that you could tap the data from",
## "should show device played on", "not to player to backend"). Made-up positions along THE CIRCUIT plan.
func _checks_run() -> void:
	var rpts: PackedVector3Array = SkateCircuit.plan().pts
	var rn := rpts.size()
	var rs0 := SkateCircuit.at("START")
	var rdt := 1.0 / 30.0
	var up := Vector3.UP * 0.35
	var srun := SkateRun.new()
	srun.save_ghost = false
	add_child(srun)
	var srb := SkateBoard.new()
	srb.grounded = true
	srun.attach(srb, SkateScore.new(), "circuit", rpts, rs0, SkateCircuit.half_w)
	var lap_log: Array = []
	var oob_log: Array = []
	srun.lap_done.connect(func(time, is_best): lap_log.append([time, is_best]))
	srun.out_of_bounds.connect(func(pos, dir): oob_log.append([pos, dir]))
	for k in rn + 20:                               # one lap at 1 plan point (1 m) a tick = 30 m/s
		srun.feed(rdt, srb, rpts[posmod(rs0 + k, rn)] + up)
	print("run: lap %s (n %d pts = %.2f s), ghost rows %d, oob %d" % [str(lap_log), rn, rn * rdt, srun.ghost.size() / SkateRun.GHOST_W, oob_log.size()])
	check(lap_log.size() == 1 and absf(lap_log[0][0] - rn * rdt) < 0.1 and lap_log[0][1], "LAPS: a spawn at START + one whole lap = one lap, timed to the tick, a NEW BEST")
	check(oob_log.is_empty(), "OUT OF BOUNDS: riding the road centre line never trips it (the ledge drop included)")
	var gpm := srun.ghost_pose(rn * rdt * 0.5)
	var gref := rpts[posmod(rs0 + roundi(rn * 0.5), rn)]
	check(gpm.ok and (gpm.pos as Vector3).distance_to(gref + up) < 2.0, "GHOST: the best lap replays on its line (mid-lap pose within 2 m)")
	for k in 300:                                   # lap 2, same pace: the live delta sits at ~0
		srun.feed(rdt, srb, rpts[posmod(rs0 + 20 + k, rn)] + up)
	check(not is_nan(srun.delta()) and absf(srun.delta()) < 0.2, "GHOST: the live delta to the best lap at the same pace is ~0 (%.2f)" % srun.delta())
	var on_i := srun.idx
	var side := SkateCircuit.dir(on_i).cross(Vector3.UP) * 30.0
	srb.on_line = true
	for k in 30:
		srun.feed(rdt, srb, rpts[on_i] + side + up)
	check(oob_log.is_empty(), "OUT OF BOUNDS: never on a SCRIPTED LINE (a set air can leave the road)")
	srb.on_line = false
	for k in 18:
		srun.feed(rdt, srb, rpts[on_i] + side + up)
	check(oob_log.size() == 1, "OUT OF BOUNDS: 30 m off the road for %.1f s = out, once" % SkateRun.OOB_GRACE)
	check(not oob_log.is_empty() and (oob_log[0][0] as Vector3).distance_to(rpts[on_i]) < 12.0 and (oob_log[0][0] as Vector3).distance_to(rpts[on_i]) > 3.0 and (oob_log[0][1] as Vector3).dot(SkateCircuit.dir(on_i)) > 0.8,
			"OUT OF BOUNDS: back on the road a few metres behind the last safe point, facing the course")
	oob_log.clear()
	for k in 3:                                     # back on the road (the scene would have put it here)
		srun.feed(rdt, srb, rpts[on_i] + up)
	for k in 18:                                    # 0.6 s: one trip (the scene respawns at once in play)
		srun.feed(rdt, srb, rpts[on_i] + Vector3.DOWN * 20.0)
	check(oob_log.size() == 1, "OUT OF BOUNDS: 20 m under the road = out (a fall off a bridge / the dome)")
	# a short cut: over START with under LAP_COVER of the lap = no lap
	var srun2 := SkateRun.new()
	srun2.save_ghost = false
	add_child(srun2)
	srun2.attach(srb, SkateScore.new(), "circuit", rpts, rs0, SkateCircuit.half_w)
	var lap2: Array = []
	srun2.lap_done.connect(func(time, _b): lap2.append(time))
	for k in 60:
		srun2.feed(rdt, srb, rpts[posmod(rs0 + k, rn)] + up)
	for k in 40:                                    # back up behind START, then ride over it again
		srun2.feed(rdt, srb, rpts[posmod(rs0 + 60 - k * 2, rn)] + up)
	for k in 40:
		srun2.feed(rdt, srb, rpts[posmod(rs0 - 20 + k, rn)] + up)
	check(lap2.is_empty() and srun2.lap_n == 0, "LAPS: over START again after a short ride (a back-up, a short cut) is not a lap")
	# the park / the bean: no route, KILL_Y only
	var srun3 := SkateRun.new()
	srun3.save_ghost = false
	add_child(srun3)
	srun3.attach(srb, SkateScore.new(), "park")
	var oob3: Array = []
	srun3.out_of_bounds.connect(func(pos, _d): oob3.append(pos))
	for k in 30:
		srun3.feed(rdt, srb, Vector3(0, SkateRun.KILL_Y - 5.0, 0))
	check(oob3.size() == 1 and oob3[0] == Vector3.INF, "OUT OF BOUNDS: a map with no route = under KILL_Y only; the scene resets to its spot")
	# TELEMETRY: the chunk shape + the device (backend only) + the queue with no URL
	var ch := srun.chunk("chunk")
	var rows: Array = ch.rows
	print("run chunk: rows %d, events %d, laps %s, device %s" % [rows.size(), (ch.events as Array).size(), str(ch.laps), str((ch.device as Dictionary).keys())])
	check(ch.key == SkateRun.RUNS_KEY and ch.cols.size() == SkateRun.SAMPLE_W and rows.size() > 100 and (rows[0] as Array).size() == SkateRun.SAMPLE_W, "TELEMETRY: a chunk = %d Hz rows of %s" % [SkateRun.SAMPLE_HZ, str(SkateRun.COLS)])
	check((ch.events as Array).any(func(e): return e[1] == "lap") and (ch.events as Array).any(func(e): return e[1] == "oob"), "TELEMETRY: laps and out-of-bounds are events in the chunk")
	check((ch.device as Dictionary).has("os") and (ch.device as Dictionary).has("model") and (ch.device as Dictionary).has("renderer"), "TELEMETRY: the chunk names the DEVICE it was played on (os, model, renderer; backend only)")
	var parsed: Variant = JSON.parse_string(JSON.stringify(ch))
	check(parsed is Dictionary and (parsed as Dictionary).session == srun.session, "TELEMETRY: the chunk is plain JSON")
	srun.url = ""
	var q0 := srun.queued
	var sq0 := srun.seq
	srun.flush("chunk")
	check(srun.queued == q0 + 1 and srun.samples.is_empty() and srun.seq == sq0 + 1, "BACKEND: with no URL a chunk waits in the queue (and the next chunk starts empty)")
	srb.free()
	for r in [srun, srun2, srun3]:
		r.queue_free()

## THE BEAN rail entry lane: push, ride `side` m off the route (the rail's side), hold the ollie, let go
## half way along the rail's ENTRY LANE (rr = a SkateTrack.BEAN_RAILS row).
func _entry_in(t: float, b: SkateBoard, rr: Array) -> Vector3:
	if not b.has_meta("lane"):
		b.set_meta("lane", SkateTrack.entry_lane(rr))
	var ln: Array = b.get_meta("lane")
	var org := (b.get_parent() as Node3D).global_position
	var lp: Vector3 = b.global_position - org
	var ab := Vector2(ln[1].x - ln[0].x, ln[1].z - ln[0].z)
	var f := Vector2(lp.x - ln[0].x, lp.z - ln[0].z).dot(ab) / ab.length_squared()
	var jump := 1.0 if t > 0.4 and b.grounded and f < 0.5 else 0.0
	return Vector3(1.0 if b.grounded else 0.0, SkateTrack.steer(b, b.get_meta("route"), org, false, rr[4]), jump)

## RAIL ENTRY LANES (T 2026-12-14): the park + the bean rails are hit by design (the magnet is contact only).
func _checks_entry() -> void:
	var pli := _case("park_lane_in")
	var plo := _case("park_lane_out")
	var trl := _case("track_rail_lane")
	for en in [pli, plo, trl]:
		print("%s: pops %d launches %s grinds %s bails %d" % [en.name, en.pops.size(), str(en.launches.map(func(x): return x.pos.snapped(Vector3.ONE * 0.1))), str(en.grind_starts.map(func(x): return [x.name, snappedf(x.t, 0.01)])), en.bails])
	check(pli.launches.size() >= 1 and pli.launches[0].pos.z > -5.0 and pli.grind_starts.size() >= 1 and pli.grind_starts[0].name == "FLAT RAIL" and pli.bails == 0, "RAIL ENTRY LANE (park): a pop in the FLAT RAIL lane 0.25 m beside the rail rides the set arc onto it (a 50-50, no bail)")
	check(plo.pops.size() >= 1 and plo.launches.is_empty() and plo.grind_starts.is_empty() and plo.bails == 0, "RAIL ENTRY LANE (park): a pop 0.6 m beside the rail, just out of its lane, is a free ollie (no line, no grind)")
	check(trl.launches.size() == 1 and trl.grind_starts.any(func(x): return x.name == "HIGH RAIL") and trl.bails == 0, "RAIL ENTRY LANE (bean): a pop in the HIGH RAIL lane rides onto the rail (no bail)")
	var pk_n := Node3D.new()
	var pk := SkatePark.build(pk_n, 2.0)
	pk_n.free()
	var e_names: Array = pk.launchers.map(func(x): return x.rail_entry)
	var e_ok: bool = pk.rails.all(func(r): return e_names.has(r.name)) and pk.launchers.size() == pk.rails.size()
	for pi in mini(pk.rails.size(), pk.launchers.size()):   # (at the game's k 2) lane i = rail i: its set arc lands ON it
		var p_land: Vector3 = SkatePark.poly_at(Array(pk.rails[pi].pts), SkatePark.RAIL_ENTRY[3] * 2.0)[0]
		if pk.launchers[pi].rail_entry != pk.rails[pi].name or p_land.distance_to(pk.launchers[pi].line.pop[0]) > 0.01:
			e_ok = false
	for tr in SkateTrack.BEAN_RAILS:
		e_ok = e_ok and SkateTrack.entry_lane(tr)[0].distance_to(SkateTrack.entry_lane(tr)[1]) > SkateTrack.BEAN_ENTRY[0] - SkateTrack.BEAN_ENTRY[1] - 2.0
	check(e_ok, "RAIL ENTRY LANES: every park rail (both ledge edges too) and every bean rail has a lane")
	var main_pts := SkateTrack.dense("main", -PI, PI - 0.002)
	var e_main := INF
	for tr in SkateTrack.BEAN_RAILS:
		if tr[1] != "main":
			for q in SkateTrack.entry_lane(tr)[2]:
				e_main = minf(e_main, SkateTrack.off_line(q, main_pts))
	print("bean entry lanes off MAIN: %.1f m (edge + lane %.1f)" % [e_main, SkateTrack.ROAD_W * 0.5 + SkateTrack.BEAN_ENTRY[2]])
	check(e_main > SkateTrack.ROAD_W * 0.5 + SkateTrack.BEAN_ENTRY[2], "RAIL ENTRY LANES (bean): a side road's lane never lies over MAIN (a main rider never pops onto the LOW RAIL)")

## THE SADDLE SET LINE lanes: thread the hoops (their side of the road); ONE pop when the board is
## `lo` .. `hi` m along from THE SADDLE's top (- = before it). Logs the line + the first landing after it.
func _saddle_in(t: float, b: SkateBoard, lo: float, hi: float) -> Vector3:
	var org := (b.get_parent() as Node3D).global_position
	var lp := b.global_position - org
	var top := SkateCircuit.at(SkateCircuit.SADDLE_SET[0], SkateCircuit.SADDLE_SET[1])
	var al := (lp - SkateCircuit.pos(top)).dot(SkateCircuit.dir(top))
	var v := _circ_in(t, b, "hoops")
	v.z = 0.0
	if b.grounded and al > lo and al < hi and not b.get_meta("popped", false):
		b.set_meta("popped", true)
		b.set_meta("pop_al", al)
		v.z = 1.0
	if b.on_line and not b.has_meta("line_al"):
		b.set_meta("line_al", al)                 # where the line took over (a capture: in the air)
		b.set_meta("line_side", (lp - SkateCircuit.pos(top)).dot(SkateCircuit.dir(top).cross(Vector3.UP)))
	if b.has_meta("line_al") and b.grounded and not b.has_meta("land_p"):
		b.set_meta("land_p", lp)
	return v

## THE RIG (T 2026-12-14): the temporary universal skeleton + the trick poses (SkateRig, visual only).
func _checks_rig() -> void:
	var rb: SkateBoard = _case("flat_ollie").b
	var rg: SkateRig = rb.rig
	check(rg != null and rg.skeleton.get_bone_count() == SkateRig.BONES.size() and rg.skeleton.find_bone("hand_l") >= 0 and rg.skeleton.find_bone("foot_r") >= 0, "RIG: the rider has the skeleton (%d bones: hips .. head, both arms, both legs)" % SkateRig.BONES.size())
	if rg == null:
		return
	var fmt: int = rg.mesh_inst.mesh.surface_get_format(0)
	check((fmt & Mesh.ARRAY_FORMAT_BONES) != 0 and (fmt & Mesh.ARRAY_FORMAT_WEIGHTS) != 0 and rg.mesh_inst.skin != null and rg.mesh_inst.get_node_or_null(rg.mesh_inst.skeleton) == rg.skeleton, "RIG: the rider mesh is skinned (bones + weights) and bound to the skeleton")
	var per := {}
	var bad := 0
	for bv in rg.bone_of:
		if bv < 0 or bv >= SkateRig.BONES.size():
			bad += 1
		else:
			per[SkateRig.BONES[bv][0]] = per.get(SkateRig.BONES[bv][0], 0) + 1
	print("RIG skin: %d verts, json hits %d, per bone %s" % [rg.bone_of.size(), rg.json_hits, str(per)])
	check(bad == 0 and rg.bone_of.size() == rg.rest_verts.size() and ["hips", "chest", "head", "hand_l", "hand_r", "forearm_l", "forearm_r", "thigh_l", "shin_r", "foot_l", "foot_r"].all(func(x): return per.get(x, 0) > 0), "RIG: every vertex has a bone, and every limb part has vertices")
	var js := SkateRig.json_skin()                  # web has no raw OBJ: the region rules must match the model's own skin
	if not js.is_empty():
		var mesh := load(SkateBoard.RIDER_MESH) as Mesh
		var arr := mesh.surface_get_arrays(0)
		var rv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var rule := SkateRig.skin_bones(rv, arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(), SkateRig.load_joints())
		var agree := 0
		for vi in rv.size():
			if js.get(SkateRig._pkey(rv[vi]), -1) == rule[vi]:
				agree += 1
		print("RIG skin rules vs rider_rig.json: %.1f %%" % (100.0 * agree / maxf(rv.size(), 1.0)))
		check(agree >= rv.size() * 0.97, "RIG: the region skin rules agree with rider_rig.json's vertex_joint on 97 %+ of the vertices (the web build uses the rules)")
	var pose_ok := true
	for pn in SkateRig.ORDER:
		pose_ok = pose_ok and SkateRig.POSES.has(pn)
		for pv in rg.pose_verts(pn):
			pose_ok = pose_ok and pv.is_finite()
	check(pose_ok and SkateRig.ORDER.size() == 10 and ["ride", "front", "pop", "jump", "land", "hug", "look", "handstand", "lay", "backlay"].all(func(x): return SkateRig.ORDER.has(x)), "RIG: the 10 poses exist (ride front pop jump land hug look handstand lay backlay) and solve finite")
	var ride := rg.pose_verts("rest")
	var ride_d := 0.0
	for vi in ride.size():
		ride_d = maxf(ride_d, ride[vi].distance_to(rg.rest_verts[vi]))
	check(ride_d < 0.0005, "RIG: REST = the model as it was (no vertex moves %.4f m)" % ride_d)
	var side_ok := true                            # SIDEWAYS STANCE (T 2026-12-14): RIDE / POP / JUMP / LAND stand across the
	var sole := 0.0                                # deck (the feet line up nose to tail) with both soles at deck height
	for pn in ["ride", "pop", "jump", "land"]:
		var fl := rg.pose_point(pn, "foot_l", "foot_l")
		var fr := rg.pose_point(pn, "foot_r", "foot_r")
		side_ok = side_ok and absf(fl.z - fr.z) > absf(fl.x - fr.x) and fl.z > fr.z
		sole = maxf(sole, maxf(absf(fl.y - 0.10), absf(fr.y - 0.10)))
	check(side_ok and sole < 0.02, "RIG: RIDE, POP, JUMP and LAND stand SIDEWAYS (feet nose to tail, her left foot to the nose) with the soles on the deck (off by %.3f m)" % sole)
	var crouch := []
	for pn in ["ride", "jump", "pop", "land"]:
		crouch.append(rg.pose_point(pn, "hips", "hips").y)
	check(crouch[0] > crouch[2] and crouch[2] > crouch[3], "RIG: the crouch deepens RIDE > POP > LAND (hips %s m)" % str(crouch))
	var plant := 0.0
	for pn in ["hug"]:
		for sd in ["l", "r"]:
			plant = maxf(plant, rg.pose_point(pn, "foot_" + sd, "foot_" + sd).distance_to(rg.joints["foot_" + sd]))
	check(plant < 0.01, "RIG: BOARD HUG keeps both feet planted on the deck (off by %.3f m)" % plant)
	var hand := rg.pose_point("handstand", "hand_l", "hand_tip_l")
	check(absf(hand.y - SkateRig.DECK_Y) < 0.05 and absf(hand.x) < SkateRig.DECK_HALF.x and absf(hand.z) < SkateRig.DECK_HALF.z, "RIG: HANDSTAND = one hand on the deck (%s)" % str(hand.snapped(Vector3.ONE * 0.01)))
	var clips := {}
	for pn in SkateRig.ORDER:
		var cl: Dictionary = rg.deck_clips(pn)
		var nclip := 0
		for k in cl:
			nclip += cl[k]
		clips[pn] = nclip
	print("RIG deck clips (vertices through the deck / ground): %s" % str(clips))
	check(clips.values().all(func(x): return x <= 6), "RIG: no pose puts a limb, the head or the hair through the deck or the ground (6 vertices of slack)")
	var tb := SkateRig.new()                        # a BLEND through every pose stays finite + unit
	rb.get_parent().add_child(tb)
	tb._build(load(SkateBoard.RIDER_MESH) as Mesh, null)
	var blend_ok := true
	for pn in SkateRig.ORDER + ["ride", "lay", "look", "hug"]:
		tb.set_pose(pn)
		for k in 5:
			tb.update(0.03)
			for qq in tb.current().q:
				blend_ok = blend_ok and qq.is_finite() and absf(qq.length() - 1.0) < 0.001
	tb.queue_free()
	check(blend_ok, "RIG: a pose BLEND through all poses stays finite (unit rotations)")
	var seen := {}
	for c in cases:
		for k in c.get("rig_poses", {}):
			if not seen.has(k):
				seen[k] = []
			if (seen[k] as Array).size() < 4:
				seen[k].append(c.name)
	print("RIG poses seen in lanes: %s" % str(seen))
	check(_case("spin180").rig_poses.has("look") and _case("spin180").rig_poses.has("pop"), "RIG: an ollie charge shows the CROUCH, a spin past 90 deg (a flat 180) shows LOOK SPIN")
	check(_case("backflip").rig_poses.has("hug") and _case("frontflip").rig_poses.has("hug"), "RIG: a flip shows the BOARD HUG")
	check(_case("grind_flat").rig_poses.has("lay") or _case("grind_flat").rig_poses.has("backlay"), "RIG: a long grind shows LAY or BACK LAY")
	var lay_kinds := {}
	for c in cases:
		for k in ["lay", "backlay"]:
			if c.get("rig_poses", {}).has(k):
				lay_kinds[k] = true
	check(lay_kinds.has("lay") and lay_kinds.has("backlay"), "RIG: grinds take turns: belly LAY and BACK LAY both show (%s)" % str(lay_kinds.keys()))
	var fr_l := rg.pose_point("front", "foot_l", "foot_l")
	var fr_r := rg.pose_point("front", "foot_r", "foot_r")
	var fr_h := rg.pose_point("front", "head", "head")
	check(fr_l.x < fr_r.x and absf(fr_l.y - 0.10) < 0.02 and absf(fr_r.y - 0.10) < 0.02 and absf(fr_h.x) < 0.1 and absf(fr_l.x) < SkateRig.DECK_HALF.x and absf(fr_r.x) < SkateRig.DECK_HALF.x, "RIG: FRONT faces the tail (her left foot on the -X side), both soles on the deck (%s %s)" % [str(fr_l.snapped(Vector3.ONE * 0.01)), str(fr_r.snapped(Vector3.ONE * 0.01))])
	var fr_seen := false
	for c in cases:
		fr_seen = fr_seen or c.get("rig_poses", {}).has("front")
	check(fr_seen, "RIG: a calm straight shows the FRONT pose in some lane")
	check(_case("flat_ollie").rig_poses.has("jump") and _case("flat_ollie").rig_poses.has("land"), "RIG: a plain ollie shows the JUMP pose, then the LAND absorb (%s)" % str(_case("flat_ollie").rig_poses.keys()))
	check(_case("grind_flat").rig_poses.has("handstand"), "RIG: the FLAT RAIL entry line, hands off, shows the HANDSTAND")
	var lands_n := 0
	var lands_ride := 0
	var not_ride := []
	for c in cases:
		for lp in c.get("rig_land", []):
			lands_n += 1
			if lp == "ride":
				lands_ride += 1
			elif not_ride.size() < 6:
				not_ride.append("%s:%s" % [c.name, lp])
	print("RIG landings in RIDE: %d / %d %s" % [lands_ride, lands_n, str(not_ride)])
	check(lands_n > 20 and lands_ride >= lands_n * 0.9, "RIG: 90 %%+ of airs are back in RIDE before the landing (%d / %d)" % [lands_ride, lands_n])


## TRICK CAP + RAMP CRASH (T 2026-12-15): "If you jump into a ramp you should not bounce up again, you
## should crash, make normal jumps limited to 1 trick 2 if fully charged, ramps stay as is".
func _checks_trick_cap() -> void:
	var tc1 := _case("cap_drop")
	var tc2 := _case("cap_drop2")
	var tc1_spin: float = absf(tc1.lands[0].info.spin) if tc1.lands.size() > 0 else -1.0
	var tc2_spin: float = absf(tc2.lands[0].info.spin) if tc2.lands.size() > 0 else -1.0
	print("trick cap: free drop spin %s (cap 1) | %s (cap 2) | kicker ramp air %s" % [tc1_spin, tc2_spin, _case("kicker").get("ramp_air", false)])
	check(tc1_spin >= 300.0 and tc1_spin <= 360.0 + 70.0, "TRICK CAP: a free air with the spin held allows ONE trick (%d deg)" % tc1_spin)
	check(tc2_spin > 360.0 + 70.0 and tc2_spin <= 720.0 + 70.0, "TRICK CAP: a fully charged pop allows TWO (%d deg)" % tc2_spin)
	check(_case("kicker").get("ramp_air", false), "TRICK CAP: a kicker roll-off is a RAMP air (no cap: ramps stay as is)")
	var tcb := SkateBoard.new()
	tcb.n = Vector3.UP
	tcb.trick_cap = 1
	tcb.air_spin = TAU * 0.6
	tcb.air_flip = TAU * 0.45
	var tc_a := tcb.capped()
	tcb.trick_cap = 2
	var tc_b := tcb.capped()
	tcb._ramp_air = true
	tcb.trick_cap = 1
	var tc_c := tcb.capped()
	tcb.free()
	check(tc_a and not tc_b and not tc_c, "TRICK CAP: spin + flip count together (1.05 turns: capped at 1, free at 2, free on a ramp)")
	var rc := _case("ramp_crash")
	var rc_hit: bool = rc.lands.size() > 0 and rc.lands[0].info.get("ramp_crash", false)
	print("ramp crash: lands %s bails %d" % [str(rc.lands.map(func(l): return [l.clean, l.info.get("ramp_crash"), l.pos.snapped(Vector3.ONE * 0.1), l.t])), rc.bails])
	check(rc_hit and not rc.lands[0].clean and rc.bails >= 1, "RAMP CRASH: a free air into a kicker face BAILS (no bounce back up)")
	var rcb := SkateBoard.new()
	var rc_up := rcb.into_ramp(Vector3(0, -3, -9), Vector3(0, 0.95, -0.31).normalized())   # landing on a down-slope: fine
	var rc_road := rcb.into_ramp(Vector3(0, -3, -9), Vector3(0, 0.98, 0.2).normalized())  # an 11.5 deg climb: fine
	var rc_face := rcb.into_ramp(Vector3(0, -3, -9), Vector3(0, 0.95, 0.31).normalized())  # an 18 deg face ahead: crash
	rcb.set_arc = true
	var rc_line := rcb.into_ramp(Vector3(0, -3, -9), Vector3(0, 0.95, 0.31).normalized())  # a set line: never
	rcb.free()
	check(not rc_up and not rc_road and rc_face and not rc_line, "RAMP CRASH: only a face steeper than 15 deg, met head on, on a free air (down-slopes, roads and set lines never)")

## SWARM (2026-12-15) THE GAP lanes: "roll" (the centre, off the lip), "pop" (a lip pop), "plank" (THE PLANK's line),
## "fall" (THE PLANK, then hard left off its inside edge mid-gap).
func _gap_in(_t: float, b: SkateBoard, mode: String) -> Vector3:
	var org := (b.get_parent() as Node3D).global_position
	var lp := b.global_position - org
	var gi := SkateCircuit.at("THE GAP")
	var al := (lp - SkateCircuit.pos(gi)).dot(SkateCircuit.dir(gi))
	var side := 0.0
	if mode == "plank":
		side = SkateTrack.ROAD_W * 0.5 - SkateCircuit.PLANK_W * 0.5
	if mode == "fall":                             # on THE PLANK, 1 m in from its inside edge
		side = SkateTrack.ROAD_W * 0.5 - SkateCircuit.PLANK_W + 0.6
	var turn := SkateCircuit.steer_seq(b, b.get_meta("route"), org, b.get_meta("cst"), side, clampi(int(b.speed() * 0.4), 10, 24))
	if mode == "fall" and al > 2.0 and al < SkateCircuit.GAP[2]:   # on THE PLANK, past the jump lane (a DRIFT: see _gap_fall_drift)
		turn = -1.0
	var jump := 0.0
	if mode == "pop" and b.grounded and al > -10.0 and al < -b.speed() * 0.03:
		jump = 1.0                                 # hold on the run-up, let go AT the lip (a lip pop)
	return Vector3(0, turn, jump)

## THE PLANK fall lane: hold DRIFT on the plank (a tighter turn than a carve: the board clears the plank's
## inside edge on every jitter seed; a plain carve only reached the edge, and riding it stays up).
func _gap_fall_drift(b: SkateBoard) -> bool:
	var lp := b.global_position - (b.get_parent() as Node3D).global_position
	var gi := SkateCircuit.at("THE GAP")
	var al := (lp - SkateCircuit.pos(gi)).dot(SkateCircuit.dir(gi))
	return al > 2.0 and al < SkateCircuit.GAP[2]

## The lowest point a case reached over THE GAP's pit (its plan span, the road's width), or INF.
func _gap_min_y(c: Dictionary) -> float:
	var g0 := SkateCircuit.at("THE GAP")
	var ga := SkateCircuit.pos(g0)
	var gd := SkateCircuit.dir(g0)
	var gl := SkateCircuit.GAP[2]
	var lo := INF
	for k in c.xs.size():
		var q := Vector3(c.xs[k], c.ys[k], c.zs[k])
		var al := (q - ga).dot(gd)
		if al > 1.0 and al < gl - 1.0 and absf((q - ga).dot(gd.cross(Vector3.UP))) < SkateTrack.ROAD_W * 0.5:
			lo = minf(lo, q.y)
	return lo

## The time (s) a case first passed `m` m past `mark` (on that road), or -1.
func _t_past(c: Dictionary, mark: String, m: float) -> float:
	var i := SkateCircuit.at(mark, m)
	var q0 := SkateCircuit.pos(i)
	var d := SkateCircuit.dir(i)
	for k in c.xs.size():
		var q := Vector3(c.xs[k], c.ys[k], c.zs[k])
		if (q - q0).dot(d) >= 0.0 and absf((q - q0).dot(d.cross(Vector3.UP))) < 12.0 and absf(q.y - q0.y) < 8.0:
			return float(k) / Engine.physics_ticks_per_second
	return -1.0

func _checks_swarm() -> void:
	var g0 := SkateCircuit.at("THE GAP")
	var g1 := SkateCircuit.at("THE GAP END")
	var ga := SkateCircuit.pos(g0)
	var gd := SkateCircuit.dir(g0)
	var grt := gd.cross(Vector3.UP)
	var road_y := ga.y
	# the pit: deeper than SkateRun's OOB_DROP everywhere under the gap (a fall in = out), the road whole up to each lip
	var pit_hi := -INF
	for pk in range(1, int(SkateCircuit.GAP[2]) - 1):
		for px in [-7.0, -3.0, 0.0, 3.0, 7.0]:
			var pq: Vector3 = ga + gd * pk + grt * px
			pit_hi = maxf(pit_hi, SkateCircuit.land_at(pq.x, pq.z))
	print("THE GAP: lip %s .. %s (%d m), pit top %.1f m (road %.1f), plain gaps %s" % [str(ga.snapped(Vector3.ONE)), str(SkateCircuit.pos(g1).snapped(Vector3.ONE)), g1 - g0, pit_hi, road_y, str(SkateCircuit.plain_gaps().slice(0, 3).map(func(x): return x[0]))])
	check(pit_hi < road_y - SkateRun.OOB_DROP - 1.0, "THE GAP: the pit under the break is deeper than SkateRun.OOB_DROP (a fall in = out)")
	var g_left := 0
	var g_right := 0
	for bb in SkateCircuit.barricades():
		if int(bb.i) + SkateCircuit.BAR_STEP > g0 and int(bb.i) < g1:
			if bb.side < 0.0:
				g_left += 1
			else:
				g_right += 1
	check(g_left == 0 and g_right >= 3, "THE GAP: no barricade over the pit, THE PLANK's outer wall runs on (left %d, right %d)" % [g_left, g_right])
	var gz := SkateCircuit.gap_zone()
	var plank_c: Vector3 = ga + gd * 2.0 + grt * (SkateTrack.ROAD_W * 0.5 - SkateCircuit.PLANK_W * 0.5)
	var hole_c: Vector3 = ga + gd * 2.0 + grt * (-SkateCircuit.PLANK_W * 0.5)
	check(SkateBoard.in_lane(gz, hole_c) and not SkateBoard.in_lane(gz, plank_c) and (gz.aabb as AABB).has_point(ga + gd * 2.0 + Vector3.UP * 0.4) and (gz.aabb as AABB).has_point(ga - gd * 12.0 + Vector3.UP * 0.4),
			"THE GAP: its launch zone covers the pit part of the road, 12 m before the lip to 2 m past it, and NOT THE PLANK's lane")
	var g_pop: Vector3 = gz.line.pop[0]
	var g_roll: Vector3 = gz.line.roll[0]
	var g_bore := SkateCircuit.pos(SkateCircuit.bore_span().x)
	check((g_roll - ga).dot(gd) > SkateCircuit.GAP[2] + 5.0 and (g_pop - g_roll).dot(gd) > 8.0 and (g_bore - g_pop).dot(gd) > 10.0,
			"THE GAP: the low line lands past the far lip, the high line further on, 10 m+ before THE BORE's portal")
	check(SkateCircuit.half_w(g0 + 5) == 0.0 and SkateCircuit.half_w(g1 + 3) == 0.0 and SkateCircuit.half_w(g0 - 10) > 0.0, "THE GAP: no SAFE point over the pit (a respawn is never put over it)")
	# SkateRun: ride THE PLANK, fall into the pit mid-gap = out once, back on the road BEFORE the lip
	var rpts: PackedVector3Array = SkateCircuit.plan().pts
	var grun := SkateRun.new()
	grun.save_ghost = false
	add_child(grun)
	var grb := SkateBoard.new()
	grb.grounded = true
	grun.attach(grb, SkateScore.new(), "circuit", rpts, SkateCircuit.at("THE RISE", 100.0), SkateCircuit.half_w)
	var g_oob: Array = []
	grun.out_of_bounds.connect(func(pos, dir): g_oob.append([pos, dir]))
	var g_up := Vector3.UP * 0.35
	var g_ps := SkateTrack.ROAD_W * 0.5 - SkateCircuit.PLANK_W * 0.5
	for gk in range(SkateCircuit.at("THE RISE", 100.0), g0 + 10):
		grun.feed(1.0 / 30.0, grb, SkateCircuit.pos(gk) + SkateCircuit.dir(gk).cross(Vector3.UP) * (g_ps if gk > g0 - 40 else 0.0) + g_up)
	for gk in 30:
		grun.feed(1.0 / 30.0, grb, SkateCircuit.pos(g0 + 10) + Vector3.DOWN * (1.0 + gk))
	var g_back := -1
	if not g_oob.is_empty():
		var g_bd := INF
		for gi in rpts.size():
			var gdd := (g_oob[0][0] as Vector3).distance_squared_to(rpts[gi])
			if gdd < g_bd:
				g_bd = gdd
				g_back = gi
	print("THE GAP run: oob %d, respawn at plan %d (lip %d)" % [g_oob.size(), g_back, g0])
	check(g_oob.size() == 1 and g_back >= 0 and g_back < g0, "THE GAP: a fall into the pit = OUT once; the respawn is on the road BEFORE the lip")
	# the rides
	var cgr := _case("circ_gap_roll")
	var cgp := _case("circ_gap_pop")
	var cgk := _case("circ_gap_plank")
	var cgf := _case("circ_gap_fall")
	var near_gap := func(x): return absf((x.pos - ga).dot(gd)) < 6.0
	var past_gap := func(cx: Dictionary) -> Dictionary:       # the first landing past the far lip (a spawn on the slope hops first)
		for lx in cx.lands:
			if (lx.pos - ga).dot(gd) > SkateCircuit.GAP[2] and (lx.pos - ga).dot(gd) < SkateCircuit.GAP[2] + 60.0:
				return lx
		return {}
	var grl: Dictionary = past_gap.call(cgr)
	var gpl: Dictionary = past_gap.call(cgp)
	var gr_t := _t_past(cgr, "THE GAP END", SkateCircuit.GAP_LINE[0])
	var gp_t := _t_past(cgp, "THE GAP END", SkateCircuit.GAP_LINE[0])
	var gk_t := _t_past(cgk, "THE GAP END", SkateCircuit.GAP_LINE[0])
	print("circ_gap_roll: airs %d, land %s air %.2f, bails %d, pit low %.1f | pop: launches %d, land %s air %.2f, bails %d | plank: airs %d, pads %d, pit low %.1f, bails %d | fall: low %.1f | at far+%d m: roll %.2f s, pop %.2f s, plank %.2f s"
			% [cgr.takeoffs.filter(near_gap).size(), str(grl.get("pos", Vector3.ZERO)), grl.get("info", {}).get("air", 0.0), cgr.bails, _gap_min_y(cgr), cgp.launches.size(), str(gpl.get("pos", Vector3.ZERO)), gpl.get("info", {}).get("air", 0.0), cgp.bails,
			cgk.takeoffs.filter(func(x): return (x.pos - ga).dot(gd) > -2.0 and (x.pos - ga).dot(gd) < SkateCircuit.GAP[2] + 2.0).size(), cgk.pad_hits.size(), _gap_min_y(cgk), cgk.bails, _gap_min_y(cgf), int(SkateCircuit.GAP_LINE[0]), gr_t, gp_t, gk_t])
	check(cgr.takeoffs.filter(near_gap).size() == 1 and cgr.launches.is_empty() and not grl.is_empty() and grl.clean and cgr.bails == 0 and _gap_min_y(cgr) > road_y - 1.0
			and absf((grl.pos - g_roll).dot(gd)) < 6.0, "THE GAP: a roll-off at the lip = the LOW line over the pit, a clean landing on its spot")
	check(cgp.launches.size() == 1 and not gpl.is_empty() and gpl.clean and cgp.bails == 0 and _gap_min_y(cgp) > road_y - 1.0 and absf((gpl.pos - g_pop).dot(gd)) < 6.0
			and gpl.info.air > grl.get("info", {}).get("air", 9.0) + 0.4, "THE GAP: a pop at the lip = the HIGH line (one set air, longer than the low line), clean on its spot")
	check(cgk.takeoffs.filter(func(x): return (x.pos - ga).dot(gd) > -2.0 and (x.pos - ga).dot(gd) < SkateCircuit.GAP[2] + 2.0).is_empty() and cgk.pad_hits.size() >= 1 and cgk.bails == 0 and _gap_min_y(cgk) > road_y - 0.5 and gk_t > 0.0,
			"THE PLANK: ridden across the pit on the ground (no air), its pad fires, no bail")
	check(gk_t > 0.0 and gr_t > 0.0 and gp_t > 0.0 and gk_t < gp_t - 0.1 and gk_t < gr_t, "THE PLANK is the FAST line: past the high line's landing first (plank %.2f s, low line %.2f s, high line %.2f s)" % [gk_t, gr_t, gp_t])
	var cgf_ok: bool = _gap_min_y(cgf) < road_y - SkateRun.OOB_DROP or (cgf.bails >= 1 and cgf.lands.filter(func(l): return l.clean and l.t < cgf.bail_ts[0] and (l.pos - ga).dot(gd) > SkateCircuit.GAP[2] - 2.0).is_empty())
	check(cgf_ok, "THE PLANK: steer off its inside edge mid-gap = down into the pit, or a CRASH into the far lip (never a bounce back up onto the road)")
	for gn in ["circ_crest_boost", "circ_crest_max", "circ_line_fast", "circ_kick_pop", "circ_crest"]:
		var gcx := _case(gn)
		var g_lo := _gap_min_y(gcx)
		check(g_lo == INF or g_lo > road_y - 1.0, "THE GAP: %s (an older lane that now runs over it) never drops into the pit (low %.1f)" % [gn, g_lo])
	# HOOP CHAIN 2 (THE TRENCH's way out)
	var ch2 := _case("circ_hoops2")
	var ch2h: Array = ch2.hoops.filter(func(x): return x.chain == 1)
	print("circ_hoops2: passes %s | bails %d | off road %.1f at %s" % [str(ch2h.map(func(x): return [x.link, x.done, snappedf(x.speed, 0.1)])), ch2.bails, ch2.get("circ_off", 0.0), str(ch2.get("circ_off_at", Vector3.ZERO))])
	check(ch2h.size() == 3 and ch2h[-1].done and ch2h[-1].link == 3 and ch2h[-1].speed > ch2h[0].speed + 3.0 and ch2.bails == 0 and ch2.get("circ_off", 0.0) < SkateTrack.ROAD_W * 0.5,
			"HOOP CHAIN 2: thread the 3 rings on THE TRENCH's way out = LINK 1, 2, 3 + the burst, on the road, no bail")
	# START PADS: the dome run-down to THE LEDGE
	var cgo2 := _case("circ_go")
	check(cgo2.pad_hits.size() >= 1, "START PADS: from a standstill at START the pad on the run-down fires (%d)" % cgo2.pad_hits.size())
	var g_gaps := SkateCircuit.plain_gaps()
	check(not g_gaps.is_empty() and g_gaps[0][0] <= 60.0, "R1 SWARM: the longest plain stretch is 60 m or less now (%.0f m; was 89)" % (g_gaps[0][0] if not g_gaps.is_empty() else -1.0))

## THE CIRCUIT's SET DRESSING (SkateDress, T 2026-12-15): look only, off the road, inside the phone budget.
func _checks_dress() -> void:
	var dr_items := SkateDress.items()
	var dr_tris := 0
	var dr_kinds := {}
	for it in dr_items:
		dr_tris += {"box": 12, "hex": 24, "prism": 8}[it.m]
		dr_kinds[it.k] = dr_kinds.get(it.k, 0) + 1
	print("DRESS: %d pieces, %d triangles, %d MultiMeshes %s" % [dr_items.size(), dr_tris, SkateDress.buckets().size(), str(dr_kinds)])
	check(dr_items.size() > 1000 and dr_tris <= 40000, "DRESS: the set dressing is built and stays in the triangle budget (%d <= 40000)" % dr_tris)
	check(int(dr_kinds.get("cap", 0)) == SkateCircuit.barricades().size(), "DRESS: every barricade block has its section-colour cap")
	var dr_kits := ["crate", "fin", "chase", "portal", "signal", "pylon", "arch", "planter", "ledge", "landmark", "panel", "terrace", "plate", "sky"]
	var dr_missing := []
	for kd in dr_kits:
		if not dr_kinds.has(kd):
			dr_missing.append(kd)
	check(dr_missing.is_empty(), "DRESS: every section kit is placed (missing: %s)" % str(dr_missing))
	var dr_hits := []
	for it in dr_items:
		if it.k in ["cap", "stud", "post"]:
			continue                                  # these ride the barricade blocks themselves
		if SkateDress.road_hit(it.xf):
			dr_hits.append("%s %s" % [it.k, str(it.xf.origin.snapped(Vector3.ONE * 0.1))])
	check(dr_hits.is_empty(), "DRESS: nothing stands on a road (deck - 0.6 .. + 7 m, inside half width - 0.3): %s" % str(dr_hits.slice(0, 6)))
	var dr_root := Node3D.new()
	add_child(dr_root)
	SkateDress.dress(dr_root, true)
	var dr_bad := []
	var dr_mmi := 0
	var dr_stack: Array[Node] = [dr_root]
	while not dr_stack.is_empty():
		var nd: Node = dr_stack.pop_back()
		if nd is CollisionObject3D or nd is CollisionShape3D or nd is CSGShape3D or nd is Label3D:
			dr_bad.append(nd.get_class())
		if nd is MultiMeshInstance3D:
			dr_mmi += 1
			if (nd as MultiMeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				dr_bad.append("shadow " + nd.name)
		dr_stack.append_array(nd.get_children())
	check(dr_bad.is_empty() and dr_mmi > 0 and dr_mmi <= 30, "DRESS: no collision, no text, no shadows; %d MultiMeshes (<= 30 draw calls) %s" % [dr_mmi, str(dr_bad)])
	var dr_none := Node3D.new()
	add_child(dr_none)
	SkateDress.dress(dr_none, false)
	check(dr_none.get_child_count() == 0, "DRESS: a map built without visuals (tests) gets no dressing")
	dr_root.queue_free()
	dr_none.queue_free()
