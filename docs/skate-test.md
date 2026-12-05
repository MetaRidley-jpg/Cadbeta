# Skate physics test

T (2026-12-05): "Build a skate game physic test with a capsule character for now, ramps jumps, should be slightly exaggerated"

A separate test scene. It does not touch the dogfight or the tycoon. Code: `scripts/skate/`.

## Open it
- PC: `godot --path . res://scenes/skate_test.tscn`, or the main scene with `-- --skate`.
- Phone (web): https://metaridley-jpg.github.io/Cadbeta/?skate
- Recording: `--skate --skdemo` (push, ollie at the kicker lip + 360, then the north quarter pipe). Start spot: `--skat=x,z --skyaw=DEG` (0 = north).

## Controls
- PC: W / UP push (on a slope = PUMP), S / DOWN brake, A D / LEFT RIGHT carve (ground) or spin (air), SPACE hold = crouch, release = ollie (the hold charges it), R reset.
- Phone: left half = floating thumb stick (x = turn, up = push, down = brake). Right half = OLLIE (the ring fills with the charge). Top right = RESET.

## The system (shape + knobs)
All knobs are constants at the top of `scripts/skate/skate_board.gd` (`SkateBoard`).
- **Body = a sphere** (`RADIUS` 0.3). A sphere slides cleanly over curved ramps; an upright capsule body snags on the concave wall of a quarter pipe. The capsule is only the visual (child `Visual`): bone white, cyan visor = the nose side.
- **Ground:** `up_direction` = the ground normal, so floor snap follows a ramp up to near-vertical. Gravity acts along the slope (`G` 16). Grip (`GRIP` 10/s) turns the motion to the nose, or to the tail = FAKIE. Push to `PUSH_MAX` 12 m/s on the flat; push on a slope = pump to `PUMP_MAX` 17 m/s.
- **Lips:** grounded, a face more than `GROUND_MAX_DEG` 40 off the current normal is not floor (the vertical back of a kicker). An outward speed over `LIP_KEEP` 0.5 m/s survives, so the board launches at the lip angle and does not glue down the back.
- **Air (the exaggeration):** gravity x `HANG_K` 0.55 near the apex (|vy| < `HANG_BAND` 2.5) = float; x `FALL_K` 1.2 on the way down = snap. Ollie `OLLIE_MIN` 4.5 .. `OLLIE_MAX` 7.2 m/s (full charge in `CHARGE_TIME` 0.35 s) = about 1.8 m on the flat (a real ollie is ~0.5 m). Spin `SPIN_RATE` 7 rad/s (400 deg/s). In the air the deck levels to the ground below (`AIR_LEVEL_RATE`).
- **Vert air:** take off from a wall steeper than `VERT_NY` (n.y 0.45) = the speed out of the wall goes (plus `VERT_DRIFT` 0.4 m/s out), so you fly straight up and come back down onto the same ramp, fakie.
- **Landing:** clean if the deck is within 50 deg of the ground (`LAND_UP_COS`) AND the nose or tail is within 55 deg of the motion (`LAND_YAW_COS`). Clean = the nose snaps to the motion (arcade) + squash. Else BAIL: the capsule tips over, 1.4 s, then it stands up where it fell.
- **Camera:** chase, follows the horizontal motion (not the nose, so spins do not whip it), pulls back on vert air, FOV 68 -> 84 with speed.
- **Look:** renders at 1/3 resolution, nearest filter (chunky pixels). Flat 2-tone checker on every surface so speed reads.

## Pass 2: "Improve" (2026-12-05)
T (2026-12-05): "Improve"
I fixed the flaws from the first report's audit, then tightened the feel. Everything below has a test.
- **Smooth render:** the visual is top level and drawn BETWEEN the last two physics ticks (`render_pos()`, `Engine.get_physics_interpolation_fraction()`). The camera moves per render frame from that position. Before, the skater moved 60 times a second, so it judders on a 120 Hz iPhone screen. (Correction to pass 1: physics was never frame-rate dependent; Godot ticks it at a fixed 60 Hz.)
- **Pump needs timing:** push on a slope adds speed only on the way DOWN (`PUMP_MIN_VY`). Push held up the wall does nothing. Half pipe, 9 s: timed pump = 4.0 m late peak, no input = 1.9 m, wrong timing = 2.1 m.
- **FLING over convex curves:** leave the surface when v² x curvature > `FLING_K` x g x n.y. Before, the sphere could roll over the coping onto the deck, and IF it did depended on WHERE the ramp sat in the world (the step size over the corner). Now a coping = a vert air.
- **STICK (0.1 m/s into the surface):** motion exactly along a ramp face read as "moving away" through float noise; the snap let go = random small hops on curved walls, again position-dependent. Test: the same run in two lanes ends 4 mm apart.
- **COYOTE 0.12 s:** release the ollie just AFTER rolling off a lip = a late pop (starts from level). Kicker + late pop: 5.4 m peak vs 2.2 m.
- **BUFFER 0.12 s:** release just BEFORE a landing = it pops on the landing. Charge can build in the air.
- **Landing grades:** error = the larger of deck-vs-ground and nose-vs-motion. PERFECT < 12 deg: speed x1.08 (never past `PUMP_MAX`: no kicker farming). SKETCHY > 32 deg: speed x0.7 + an arms-out wobble. CLEAN between. The popup shows the grade (green / yellow / orange).
- **Air line control (`AIR_CARVE` 0.7 rad/s):** the turn input bends the line a little in the air. The board turns WITH the line, so only the spin counts against the landing (otherwise a full 360 landed SKETCHY).
- **Bail tumble:** the capsule falls the way it was moving.
- **Feel:** blob shadow straight below (reads the height), landing dust (chunky cubes), camera jolt on hard landings, PUMP shows in the HUD.

## The park (`scripts/skate/skate_park.gd`, `SkatePark`)
CSG shapes with collision; each ramp = a 2D side profile pushed out sideways (`_ramp`, `_kicker`, `_quarter`).
Start (0, 0, 0) facing north (-Z). Kicker (z -20), small kicker (x 12, z -60), GAP (x -14: launch ramp 1.6 m, 4 m gap, landing deck + down ramp), BANK / funbox (x -35), HALF PIPE (x 30, runs along X), quarter pipes at both ends (z -110, z +20). Quarter pipes: radius 3.4 m, 86 deg at the top.

## Tests: `bash tools/run_tests.sh skate` (41 checks, ~10 s, in the CI gate)
Every case runs in its own copy of the park, all at once, on real physics ticks (`tests/skate_test.gd`). Lanes sit on a grid 200 m apart (lanes 4 km out lost float precision in the ramp collision). Pass 2 adds: timed vs wrong pump, late pop, buffered pop, SKETCHY / PERFECT grades, air line control, spin not spoiled by line control, render interpolation, and a twin lane (position independence). Pass 1 cases: flat ollie height (1.1 .. 2.6 m) + clean land, push top speed, kicker air > 0.5 s + clean, the gap is cleared onto the landing ramp, the quarter pipe gives a vert air > 0.5 m over the lip and rides back out fakie, the half pipe swings 3+ times with no input and no bail, a held 180 lands fakie and counts 180, a 90 deg sideways landing bails and stands up, a 1 s carve turns 90-180 deg and keeps the speed.

Measured (2026-12-05): flat ollie 1.8 m / 1.1 s air. Kicker at 12 m/s: 1.0 s air. Quarter pipe at 14 m/s: 1.7 m over the lip, 1.3 s air.
