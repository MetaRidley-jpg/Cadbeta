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

## The park (`scripts/skate/skate_park.gd`, `SkatePark`)
CSG shapes with collision; each ramp = a 2D side profile pushed out sideways (`_ramp`, `_kicker`, `_quarter`).
Start (0, 0, 0) facing north (-Z). Kicker (z -20), small kicker (x 12, z -60), GAP (x -14: launch ramp 1.6 m, 4 m gap, landing deck + down ramp), BANK / funbox (x -35), HALF PIPE (x 30, runs along X), quarter pipes at both ends (z -110, z +20). Quarter pipes: radius 3.4 m, 86 deg at the top.

## Tests: `bash tools/run_tests.sh skate` (28 checks, ~10 s, in the CI gate)
Every case runs in its own copy of the park, all at once, on real physics ticks (`tests/skate_test.gd`): flat ollie height (1.1 .. 2.6 m) + clean land, push top speed, kicker air > 0.5 s + clean, the gap is cleared onto the landing ramp, the quarter pipe gives a vert air > 0.5 m over the lip and rides back out fakie, the half pipe swings 3+ times with no input and no bail, a held 180 lands fakie and counts 180, a 90 deg sideways landing bails and stands up, a 1 s carve turns 90-180 deg and keeps the speed.

Measured (2026-12-05): flat ollie 1.8 m / 1.1 s air. Kicker at 12 m/s: 1.0 s air. Quarter pipe at 14 m/s: 1.7 m over the lip, 1.3 s air.
