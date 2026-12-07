# Skate physics test

T (2026-12-05): "Build a skate game physic test with a capsule character for now, ramps jumps, should be slightly exaggerated"

A separate test scene. It does not touch the dogfight or the tycoon. Code: `scripts/skate/`.

## Open it
- PC: `godot --path . res://scenes/skate_test.tscn`, or the main scene with `-- --skate`.
- Phone (web): https://metaridley-jpg.github.io/Cadbeta/?skate
- MP4 (T 2026-12-07: "MP4 demos"): write the movie as `.avi` (`--write-movie /tmp/x/f.avi --fixed-fps 30 --quit-after 360`), then `ffmpeg -i f.avi -c:v libx264 -crf 18 -pix_fmt yuv420p -c:a aac -movflags +faststart out.mp4` (H.264 + AAC: plays on iPhone).
- Recording: `--skate --skdemo` (push, ollie at the kicker lip + 360, then the north quarter pipe). Start spot: `--skat=x,z --skyaw=DEG` (0 = north).

## Web link
T (2026-12-06): "Can it be a different link on the same thing"
- https://metaridley-jpg.github.io/Cadbeta/skate/ = the same web build, opened as the skate test. The main link still opens the dogfight.
- How: `tools/web/skate/index.html` redirects to `../?skate`; the web workflow copies it to `build/web/skate/`. Live since 2026-12-07.

## Controls
- PC: W / UP push (on a slope = PUMP), S / DOWN brake, A D / LEFT RIGHT carve (ground) or spin (air), SPACE hold = crouch, release = ollie (the hold charges it; release on the way up a ramp = a timed LIP POP), SHIFT / E boost (spends FLOW), S / DOWN in the air = FAST FALL, S / DOWN held on the ground = CHARGE, let go = DASH, R reset.
- Phone: left half = floating thumb stick (x = turn, up = push, down = brake). Right half = OLLIE (the ring fills with the charge); BOOST above it (lit when FLOW has a dash). Top right = RESET.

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

## Pass 3: grinds, items, bigger air (2026-12-06)
T (2026-12-06): "Next pass more items grind rails interesting things. Jumps and halfpipes more exaggerated"

**Grinds** (`SkateBoard`, knobs `GRIND_*`, `BAL_*`):
- LOCK: in the air, feet within `GRIND_SNAP` 0.8 m sideways of a grind line (from 1.0 m above to 0.3 m below), motion within 70 deg of it, not rising fast. A MAGNET (`GRIND_ASSIST_R` 2.5 m, `GRIND_ASSIST_K`) pulls you sideways over a line below you (without it, air line control steered a spinning board off the rail).
- RIDE: gravity along the line, friction `GRIND_FRICTION`; kinks and curve points carry over. You keep 80 % of the air speed (exaggerated).
- BALANCE: an unstable lean (`BAL_K`) + a built-in wobble; A / D (or the stick) pushes it back (`BAL_CTRL`). Past the end = bail. BOARDSLIDE / FEEBLE / ledge slides balance `BAL_SLIDE_K` x harder. The meter: a chunky green / yellow / red bar, top centre.
- KIND by the board angle to the line: < 30 deg 50-50, > 55 deg BOARDSLIDE, between FEEBLE. On a ledge: 50-50 / SMITH / LIPSLIDE.
- EXIT: the rail end launches you (+ `GRIND_EXIT_POP` up; a late ollie still counts); an ollie pops off mid-line; under `GRIND_MIN_SPEED` you drop off. Sparks while grinding.

**Bigger air:** off a kicker lip, vertical speed x `KICK_VY_K` 1.35; vert airs x `VERT_VY_K` 1.3; hang band 3 m/s at x0.45 gravity; pump 10 m/s² (was 7). Kicker air 1.0 -> 1.4 s; flat ollie 1.8 -> 1.9 m; quarter pipe vert 1.7 -> 3.1 m over the lip.

**Vert landings fixed:** in vert air the deck now turns to the wall level with you (a ray back into the wall), so you land matched to the LOWER, less steep part of the curve. Before: 30 deg off = on the SKETCHY line.

**Seam guard:** a sphere on a mesh ramp can catch the seam between two faces: the speed collapsed 5.6 -> 0.27 m/s in one tick with no change of direction. A wheel rolls over a seam, so a grounded tick that loses > 7 % with no turn keeps its speed (`SEAM_LOSS`, `SEAM_DIR_COS`, counter `seam_saves`).

**New items** (`SkatePark`, all with spots):
| Item | Where | Notes |
|---|---|---|
| FLAT RAIL | x 60, z -5..-35, 0.55 m | approach from spot RAILS |
| KINK RAIL | x 75: flat 1.0 m, down to 0.45 m, flat | BOOST PAD before it (z 18, to 16 m/s) |
| LEDGE | x 90, 30 m, 0.5 m | grind lines on both top edges (yellow coping) |
| CURVE RAIL | half circle r 14 round (110, -60), 0.7 m | turns you 158 deg |
| HIGH RAIL | x 60, 1.6 m, behind a kicker | the kicker launches you onto it, no ollie |
| MEGA RAMP | x -100: 12 m drop-in, 20 m run-out, 3 m kicker, 9 m gap, landing ramp | 1.95 s air, 4.3 m over the lip |
| BIG HALF PIPE | (70, 70), r 5.5, 88 deg, flat 8 m | pump to 3.7 m over the lip |
| SPINE | (-50, 30), two r 3 quarters back to back, 55 deg | a transfer, not a vert |
| BOOST PAD | magenta / yellow strip | pushes ground speed up to its speed |

**Score + combo** (`SkateScore`): every clean air over 0.35 s and every grind adds a trick (AIR / BIG AIR / VERT AIR / 360 ..., grind kinds). The combo BANKS after 0.7 s rolling on the ground: points = sum x number of tricks. A bail LOSES it. HUD: SCORE top left, the live combo bottom centre, "+N XM COMBO" on bank.

**Spots:** keys 1-6 (START, RAILS, MEGA RAMP, BIG PIPE (a drop-in on the wall), SPINE, GAP); phone: SPOT (top right, under RESET). `--skspot=N`. Demos: `--skdemo=rails|mega|bigpipe`.

## Pass 4: Riders study: lip timing, ranks, push tiers, FLOW (2026-12-06)
T (2026-12-06): "Look at sonic riders speed and jumps" -> "Find a code base" -> "Ok apply notes"

Study source: the Sonic Riders Tournament Edition decompilation (`RidersBoulevard/sonicriderste`, GPL-3). We copied NO code and NO values; we copied only the SHAPE of 4 systems. The base-game jump function is still assembly there.

**LIP POP** (`LIP_EARLY` 0.15 s, `COYOTE` 0.12 s, `LIP_POP_K` 0.3, `LIP_PERFECT` 0.04 s): release the ollie AT the lip. A release on the way UP a ramp does not pop at once; it waits up to `LIP_EARLY` for the lip. A release after the lip (coyote) is a late lip pop. Error from the lip moment -> quality q (1 = dead on); pop x (1 + `LIP_POP_K` x q), straight up. Grades: PERFECT / GOOD / EARLY / LATE POP. Too early = the wait times out = a plain ramp ollie.

**RANK** C, B, A, A+, S, S+, X on every clean air over 0.3 s. Rank points = air x `RP_AIR` 0.5 + height x `RP_HEIGHT` 0.25 + 180s x `RP_SPIN` 0.5 + lip q x `RP_LIP` 1 + `RP_PERFECT` 0.5. Thresholds `RANK_AT`. SKETCHY = C.
- The rank SETS a minimum exit speed (`RANK_SPEED`: C, B none; A 10 .. X 16.5 m/s). A MINIMUM, not a fixed value: a fast skater never loses speed to a good rank (Riders sets a fixed value; on terrain that would fight momentum).
- Replaces the old PERFECT x1.08 boost. Score: trick points x (1 + 0.15 x rank index) (`SkateScore.RANK_K`).
- Measured: flat ollie = B, flat 180 = A, kicker no pop = B, PERFECT lip pop off the kicker = X (8.3 m, 2.5 s), mega ramp straight = A.

**PUSH TIERS** (`PUSH_TIERS`): 16 m/s² under 4 m/s, 10 under 8, 5 under 12 (`PUSH_MAX`). Hard from a stand, a creep near the top. 9.1 m/s after 1 s.

**FLOW meter** (0..`FLOW_MAX` 100): ranks fill it (`RANK_FLOW`, X = 40), grinds fill `GRIND_FLOW` 8 / s, a bail halves it. BOOST (SHIFT / E, phone: BOOST button above OLLIE) spends `BOOST_COST` 35 = a ground dash to `BOOST_SPEED` 19 m/s for `BOOST_TIME` 0.7 s. HUD: a chunky 20-cell bar top left, a notch at the cost, cyan while dashing. No passive drain (rolling is free on a board).

HUD: the landing pop-up now reads "S RANK / 360 AIR PERFECT / 2.5S 8.6M" in a rank colour. `--skflow=N` starts with FLOW. The default demo: a PERFECT lip pop + 360 (X RANK), then a BOOST.

## Study: jump arcs (2026-12-06, no code change yet)
T (2026-12-06): "Also study the jump arcs"

What the Riders TE decompilation shows (`src/handlers/player/SetPlayerState.cpp`, the Fall state; `asm/_Main/text.s` `PlayerCtrl_JumpAndTrick`; `src/mechanics/fastfall.cpp`). Shapes only:
1. **One gravity per jump, set at take-off by speed.** g = g0 x (1 - 0.825 x speed / top speed); at or over top speed a floor of 0.175 x g0. Fast = flat and long; slow = a short drop. No apex hang band.
2. **Turbulence exits use a heavier gravity** (base 0.8 instead of 0.4 = about 2x).
3. **Charge is BANDED.** The charge counts frames to 50 (0.83 s at 60 Hz). Take-off picks 1 of 4 trajectories at 25 / 40 / 45 frames.
4. **Charging costs speed.** Each charging frame bleeds speed by k x charge², down to a floor: risk vs reward.
5. **Fast-fall:** hold a button = a constant extra down accel (costs air).
6. **Rail exits get extra gravity** (per stage): you snap down off a rail.

Our arcs now: G 16, x0.45 while |vy| < 3 m/s (apex hang), x1.2 on the way down; speed does not change the arc. Simulated (matches the tests to 0.3 m):
| Launch | Now | Speed-set gravity (top 17 m/s) |
|---|---|---|
| Flat ollie, 3 m/s | 1.33 s, 1.89 m, 4.0 m long | 1.05 s, 1.84 m, 3.1 m |
| Kicker, no pop, 8.3 m/s | 1.37 s, 1.58 m, 11.3 m | 1.48 s, 2.11 m, 12.3 m |
| Kicker, PERFECT lip pop | 2.42 s, 8.01 m, 20.0 m | 3.35 s, 12.90 m, 27.7 m |

Chart: `build/skate_arcs.png` (script: re-run from the numbers above; not committed).
Read: our apex hang is the "float"; Riders floats by SPEED, not by apex. A straight port makes fast pops far bigger (12.9 m); it needs a lower `LIP_POP_K` or a higher floor than 0.175.

## Arc pass: our own jump arcs (2026-12-06)
T (2026-12-06): "Yes sir do not copy code only study and apply I want it to be my own game"

Our own rules, built from the arc study above (no code or values taken):
- **Speed-set apex hang** (`hang_for`, `HANG_SLOW` 0.7, `HANG_FAST` 0.35, `FLOAT_SPEED` 17 m/s): the apex gravity multiplier is set ONCE at take-off by the ROLLING speed just before it (2026-12-07: was horizontal speed, which gave steep kickers a slow hang). Slow airs snap, fast airs float. We KEPT the apex hang (it lets a slow air fit a spin); only its strength moves. Replaces the flat `HANG_K` 0.45. Break-even with the old feel: about 12 m/s.
- **FAST FALL** (`FAST_FALL` 22 m/s²): brake (S / stick down) held in the air pulls you down = pick your landing. No cost. HUD state FAST FALL. Not in vert air.
- **Smaller lip pops** (`LIP_BASE` 0.7 + `LIP_POP_K` 0.3 x q): a dead-on pop = x1.0, a sloppy one x0.7 (was x1.0 .. x1.3). `LIP_PERFECT` 0.04 -> 0.05 s (3 ticks; 2 ticks was luck).
- No charge speed bleed (it fights the pump).

Measured (tests): flat ollie 1.32 s / 1.9 m -> 1.08 s / 1.8 m; kicker no pop 1.4 -> 1.3 s; PERFECT lip pop 8.3 m / 2.5 s -> 6.2 m / 2.1 s (rank S+; with a 360 = X); same ollie at 12 m/s hangs 1.3 s; fast fall cuts a flat ollie to 0.4 s. Chart: `build/skate_arcs_after.png`.

## Pass 5: "More work" (2026-12-07)
T (2026-12-07): "More work"
Closes the open risks from the last reports:
- **Rails pay:** a grind carries rank points into the next landing (`RP_GRIND` 0.06 per metre, `RP_SLIDE` +0.5 for a slide). A full flat-rail 50-50 exit = A rank (was C), so it sets 10 m/s and fills FLOW.
- **FAST FALL threshold:** only at `FAST_FALL_IN` 0.7 brake or more (keyboard S = full). A carve with the stick 50 % down no longer cuts the air short.
- **Sound** (the game's own `audio/sfx`, no new files): wheel roll loop (pitch + volume follow speed), grind scrape loop, pop, land (louder = harder), bail, boost, PERFECT / GOOD POP, S+ / X rank, combo bank / loss. Loops stop when the scene closes. Measured on the start demo: peak -5.7 dB, mean -26 dB (no clipping).
- **Margin audit:** `--skjitter=SEED` nudges every test start by up to 5 cm and 2.5 % speed (`JIT_M`; the twin pair is never nudged). 8 seeds: 93 / 93 each. No check sits on a knife edge now.

## Pass 6: "Faster and bigger" (2026-12-07)
T (2026-12-07): "I want faster and bigger" + "Kirby air ride speed and scale"
Study only (genre mechanics, no code or values from that game): a big open map, auto speed, brake-and-charge. Our own model:
- **Scale law (ours):** the park is built at 1x into a node scaled K (`SkatePark.DEFAULT_K` 2.0). The rider does NOT scale. Speeds x sqrt(K), distances x K, gravity + accelerations the SAME, human timing (pop windows, spin rate) the SAME. Result: every air is K x higher and sqrt(K) x longer, and the rider looks small in a huge park.
  - Measured (k=1 -> k=2): flat ollie 1.72 -> 3.51 m, air 1.08 -> 1.55 s; kicker 2.69 -> 5.40 m; quarter pipe 5.84 -> 11.67 m, air 1.58 -> 2.22 s. Exactly x2 height, x1.41 air.
  - Speeds that scale: push tiers, PUMP_MAX, boost, pads, pops, lip keep, grind min / exit, rank exit floors. Distances: grind snap, assist radius, mega line, rank height points. Air drag / K (so drag deceleration stays the same).
  - `--skscale=K` (0.5..4) sets it. The test suite runs at k=1 (base physics); scale twins run at k=2.
- **Charge DASH (ours):** on the ground, hold the hard brake (S, stick 70 % down). It charges over 0.8 s (HUD "CHARGE N %", a charge hum). Let go at 25 % or more: speed jumps to at least 8..13 m/s x sqrt(K) along the nose ("DASH!" / "MAX DASH!"). A short tap = a plain brake. A bail, take-off or reset clears the charge.
- **Speed camera:** FOV 68 -> 96 with speed; the camera trails up to 2.6 m further at top speed; the vert pull-back scales with sqrt(K). Far plane 400 m x K.
- Board rays now use the board's collision mask (test lanes put each scaled park on its own physics layer).
- Demo `--skdemo=dash`: roll, charge, MAX DASH, PERFECT POP, 13 m air off the kicker.

## The park (`scripts/skate/skate_park.gd`, `SkatePark`)
The layout below is the 1x layout. The game builds it at K = 2 (pass 6): multiply positions by 2.
CSG shapes with collision; each ramp = a 2D side profile pushed out sideways (`_ramp`, `_kicker`, `_quarter`).
Start (0, 0, 0) facing north (-Z). Kicker (z -20), small kicker (x 12, z -60), GAP (x -14: launch ramp 1.6 m, 4 m gap, landing deck + down ramp), BANK / funbox (x -35), HALF PIPE (x 30, runs along X), quarter pipes at both ends (z -110, z +20). Quarter pipes: radius 3.4 m, 86 deg at the top.

## Tests: `bash tools/run_tests.sh skate` (108 checks, ~11 s, in the CI gate)
Pass 6 adds: a full charge dashes to DASH_HI; a brake tap does not dash; the dash at k=2 is x1.41; SCALE TWINS (flat ollie, kicker, quarter pipe at k=2): height x2 and air x1.41 (+-12 %), clean landing. Jitter audit: 8 seeds, 108 / 108 each.
Pass 5 adds: a soft brake in the air does not fast fall; a full-rail grind exit lands rank A or better. Margin audit: `godot --headless --path . res://tests/skate_test.tscn -- --fresh --skjitter=SEED`.
Arc pass adds: hang set by take-off speed, FAST FALL shortens the air and lands clean, the same ollie hangs longer at 12 m/s than at 3 m/s.
Pass 4 adds: PERFECT lip pop (and higher than a late pop), rank A+ or better + the exit speed floor, FLOW fill, a too-early release = plain ollie, a coyote pop is a timed LATE pop, flat ollie ranks C / B, SKETCHY = C, an X rank sample, push tiers + 9 m/s at 1 s, boost reaches BOOST_SPEED and costs BOOST_COST, no boost under the cost, grinds fill FLOW, a bail halves FLOW.
Pass 3 adds: 50-50 rides the flat rail and banks a score, no balance = bail, BOARDSLIDE, ollie off mid-grind, combo LOST on a bail, boost pad + kink rail, curve rail (> 150 deg), ledge, kicker onto the high rail, mega ramp (air, gap, clean, height), big pipe (vert airs on both walls, 2.5 m over the lip), spine transfer, kicker 360 score. Lanes now sit round the origin (lanes 2 km out caught more mesh seams).
Every case runs in its own copy of the park, all at once, on real physics ticks (`tests/skate_test.gd`). Lanes sit on a grid 200 m apart (lanes 4 km out lost float precision in the ramp collision). Pass 2 adds: timed vs wrong pump, late pop, buffered pop, SKETCHY / PERFECT grades, air line control, spin not spoiled by line control, render interpolation, and a twin lane (position independence). Pass 1 cases: flat ollie height (1.1 .. 2.6 m) + clean land, push top speed, kicker air > 0.5 s + clean, the gap is cleared onto the landing ramp, the quarter pipe gives a vert air > 0.5 m over the lip and rides back out fakie, the half pipe swings 3+ times with no input and no bail, a held 180 lands fakie and counts 180, a 90 deg sideways landing bails and stands up, a 1 s carve turns 90-180 deg and keeps the speed.

Measured (2026-12-05): flat ollie 1.8 m / 1.1 s air. Kicker at 12 m/s: 1.0 s air. Quarter pipe at 14 m/s: 1.7 m over the lip, 1.3 s air.
