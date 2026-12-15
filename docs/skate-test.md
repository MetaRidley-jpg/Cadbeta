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

## Track: THE BEAN (2026-12-07)
T (2026-12-07): "Next make a test track that's a bean shape with some large revolving door sections multiple levels and paths, make it so the more tricks you do the faster you can do tricks. Mainly use checkers and stripes and tiles, floating rotating cubes in background with cuts in them and blocks merged together"
T (mid-slice): "Pssst look at riders"

Open: `--skate --sktrack`, key T (park <-> track), web https://metaridley-jpg.github.io/Cadbeta/skate/track/ (= `?skate&track`). Demos `--skdemo=track|low|sky`. `--skview=top` = a camera high over the track. `--skdbg` logs every take-off and landing.
Code: `scripts/skate/skate_track.gd` (`SkateTrack`). Built at its final size for the board at world scale `K` 2.

**Shape:** an ellipse 340 x 190 m with a dent in one long side (`BEAN_A/B`, `DENT`). Lap 837 m (about 50 s at top speed). Roads are 16 m slabs swept along a Path3D (CSGPolygon3D, path mode), with red / white kerb strips.
**Levels + paths (3 levels, 5 paths):**
- MAIN: the loop, on the ground, except the right lobe = HIGH ROAD at 6 m (climb about 10 deg).
- LOW ROAD: splits inside the right lobe and stays on the ground. DOOR 2 sits on it.
- SKY DECK: splits outside the left lobe and climbs to 11 m. A boost pad (24 m/s) sits at its foot: without it you do not crest.
- The rule that keeps the levels clean: a road changes height only once it is 17 m clear of every other road (prototype check: 0 conflicts). Every slope is 10.3 deg or less, and every curve radius is 31 m or more.
- Trick kit: 4 kickers (never in a side road's lane), 3 rails (HIGH, LOW, DENT), the pad. The dent kicker lines up with the DENT RAIL.
**Revolving doors (3):** 2 wings (AnimatableBody3D, +-0.8 rad/s) inside a drum with 2 openings. A wing or hub hit faster than `SkateBoard.DOOR_BAIL` 6 x sqrt(K) m/s = DOOR SLAM bail. RIDE WITH THE SPIN: the lane where the wings move your way passes about half of blind runs; the other lane almost none. Prototype: a 4-wing door passed 0-17 % at skate speed (the quadrant you enter is always shut by the next wing), so 4 wings were dropped.
**RUSH** (`SkateScore`): every trick adds `RUSH_STEP` 0.1 to a multiplier (x1 .. `RUSH_MAX` x2) on spin rate and ollie charge speed (`SkateBoard.trick_k`). It holds `RUSH_HOLD` 3 s after the last trick, then drains 0.25 / s. MAX RUSH! at the cap. HUD: the pink RUSH bar under FLOW. Measured: six 180s in a row take 0.45 -> 0.42 -> 0.38 -> 0.35 -> 0.33 -> 0.30 s. More spin in the same air = more points, so it feeds itself.
**Riders study, applied in our own form (T: "look at riders"):** shapes only, from the TE decomp (`magneticimpulse.cpp`, `lcanceling.cpp`, `dash/flyhoopdash.cpp`). No code or values copied.
- CATCH (the L-cancel shape): tap OLLIE within `CATCH_WIN` 0.12 s before a landing that would bail = a SKETCHY save ("CAUGHT!"), costs `CATCH_FLOW` 10 FLOW. A tap locks the catch out for `CATCH_LOCK` 0.5 s (no mashing). This answers the RUSH risk: faster spins give more bad landings.
- RUSH loss: a bail RESETS RUSH to x1 (`RUSH_KEEP` 0, T 2026-12-09; it kept half before, the impulse shape).
- Not built: fly hoops (Riders reaches high routes through a launch and a guided hoop line, not a long climb). Parking lot.
**Look:** checkers (main road, kickers, drums), stripes (sky deck, pillars, hazard wings, kerbs), tiles (floor, low road). 18 floating cubes, 270-460 m out, turning slowly: CUT cubes (a box minus slots, a corner notch) and MERGED blocks (2-4 boxes in one union with a hole through). Fog 0.0016 on the track (the park keeps 0.006).
**Bugs found and fixed in this slice (each one now has a test):**
- Godot's axes: riding the bean anticlockwise, the OUTSIDE is the rider's LEFT. A kicker meant to sit clear of the sky road sat in its lane.
- Straight 2 m path pieces + out-of-step sampling = tiny convex kinks: the FLING rule launched a 22 m/s board. Fix: smooth curve handles, slab sampled every 1 m.
- A climbing curve twists a 16 m quad (the inside edge is steeper): 1.5 deg triangle kinks. Fix: the slab top in 2 m strips (pitch now rises smoothly, 0 -> 9 deg).
- A 1 cm step between overlapping roads tilted the contact normal 15 deg (a 30 cm sphere on the edge): hop + bail. Fix: all road collision coplanar; side roads are DRAWN 1 cm off (no z-fight).
- The autopilot steered in the air (turn in the air = a spin). It now sends no turn while airborne.
**Cost:** build 42 ms, first frame 439 ms (CSG meshing) on desktop. 63 CSG roots, 63k triangles.

## Track K 3: "Faster" (2026-12-07)
T (2026-12-07): "Faster" -> chose "Track K 3 (faster + bigger)"
- `SkateTrack.K` 2 -> 3: the board on the track runs at world scale 3 (speeds x1.73 of base, airs x3 high). The bean keeps its size (lap 837 m, about 29 s flat out).
- Rider-sized parts scale with K: kickers `3 x K` long, `1 x K` high; rails `RAIL_H` 0.55 x K; door wings `DOOR_H` 2.5 x K (a flat ollie must not clear a wing); the sky pad `PAD_SPEED_1` 17 x sqrt K.
- **Crest fix:** at K 3 the HIGH ROAD descent crest (smoothstep over 0.45 rad = about 43 m, crest radius about 51 m) flung a 28+ m/s board (v² / R > g). One jitter seed of 8 hopped. `HIGH_U` now climbs and descends over 0.65 rad (crest radius about 107 m = safe to about 41 m/s). 8 / 8 seeds: 0 hops.
- **Door camera:** wings are now 7.5 m tall, so the chase camera sat inside a wing. On the track the camera casts a ray from the rider to the camera and pulls in in front of any hit.
- `track_low` now runs on past the low road onto the main loop (the faster board ran out of route).

## Study: Riders, thoroughly (2026-12-07, no code change)
T (2026-12-07): "Look at riders thoroughly"
Source: the Riders TE decompilation (`src/tweaks/player`, `src/tweaks/stage`, `src/tweaks/typeshortcuts`, `src/mechanics`). SHAPES only: no code, no values. Earlier passes already took: lip timing, ranks, push tiers, the FLOW meter, speed-set arcs, fast fall, the L-cancel (our CATCH), the impulse loss (our RUSH keep).

| # | Riders system (file) | The shape | Ours today | Verdict |
|---|---|---|---|---|
| 1 | Additive dash panels (`additive_dashpanels`) | Under a floor: SET to the floor. Over it: ADD a bonus. A fast rider still gains. | Pads push UP TO a speed (a floor only). At K 3 + RUSH, a fast rider gets nothing. | **Apply** (ADD-ON PADS) |
| 2 | Boost chain (`boostchainmultiplier`) | A boost while already at boost speed gives a little MORE than boost speed (a small multiplier, per rider type). | BOOST pushes up to 19 x sqrt K; a second boost adds nothing. | **Apply** (BOOST CHAIN, small cap) |
| 3 | Rail dash (`dash/grindraildash`) | Tap a button on a rail: a speed burst along the rail, pays from the meter. | BOOST works on the ground only. | **Apply** (GRIND DASH) |
| 4 | Impulse hold (`magneticimpulse`) | Slow fill to max, a GUARANTEED hold at max, a 1 s buffer before it turns on or off (no flicker). | RUSH holds 3 s after any trick, then drains. | **Apply** (MAX RUSH LOCK: a longer hold at the cap) |
| 5 | Weight on slopes (`weight`) | Heavy = falls faster, gains MORE downhill than it loses uphill. | Real gravity along the slope (symmetric) + the PUMP. | Skip: PUMP already gives the downhill gain, with timing. |
| 6 | Rail exit fall (`rail_fastfall`) | Extra gravity in the fall right after a rail (per stage). | Rail end = a small pop. | Skip: our rail exits are trick airs. |
| 7 | Ramp distance per ramp (`rampdistance`) | Each ramp type has its own distance knob, per stage. | All kickers launch by physics. | Parking: a per-kicker knob only if one kicker misbehaves. |
| 8 | Overtricking (impulse trick air) | Past N tricks in one air, each extra trick pays more. | Points per spin, no bonus band. | Parking (RUSH already rewards spin count). |
| 9 | Slipstream (`slipstream`) | Behind a rival in a cone, aligned, near = a speed lift. | No rivals. | Parking: a GHOST lap could give a draft line. |
| 10 | Speed levels (`runspeed`, `driftcap`) | A resource LEVEL (1-3) raises base speed and caps. | One speed table (x sqrt K). | **Replaced** (T 2026-12-09): TRICK SPEED: RUSH raises top speed, a bail resets it. |
| 11 | Rider types (`archetype`, `customboostduration`) | Types change boost time, chain, drift cap, trick windows. | One rider. | Parking: BOARDS (a board = a knob set). |
| 12 | Power objects (`typeshortcut_modifications`) | Break objects in a row; each linked object pays LESS. | None. | Parking. |
| 13 | Fly hoops (`flyhoopspeeds`, `dash/flyhoopdash`) | Launch + a guided hoop line to a high route. | Long climbs. | Parking (as before). |

**Built (T picked 3 of 4, 2026-12-07; ADD-ON PADS not picked):**
- **BOOST CHAIN** (2026-12-09: now ADDITIVE, see FLIP CARRY + ADDITIVE BOOSTS; `CHAIN_K` removed, `CHAIN_MAX` 32) (`CHAIN_WIN` 0.5 s, `CHAIN_K` 1.12, `CHAIN_MAX` 25 x sqrt K): a BOOST pressed during a dash, or up to 0.5 s after it, while at 95 % of boost speed or more, dashes to the current speed x 1.12 (never past `CHAIN_MAX`). Each boost still pays `BOOST_COST`, so 100 FLOW = 1 boost + 1 chain. A press too early (still under boost speed) is a plain boost. Pop-up "BOOST CHAIN X2!". Measured: 22.4 m/s (plain boost 19.0).
- **GRIND DASH** (`GRIND_DASH_COST` 20): BOOST on a rail pushes the grind speed along the line up to the boost cap. Cheaper than a ground boost (a rail refills FLOW). Pop-up "GRIND DASH!". Before this, a BOOST on a rail spent 35 FLOW and did nothing (a bug). Measured: 19.1 m/s on the flat rail (13.8 without).
- **MAX RUSH LOCK** (`SkateScore.RUSH_LOCK` 8 s): a trick that lands AT the cap (x2) holds it 8 s, not 3. The RUSH bar flashes yellow and reads "X2.0 LOCK". A bail still cuts it.
- Demo `--skdemo=riders`: the rails spot, full FLOW: BOOST, BOOST CHAIN, then a GRIND DASH.
- Test harness: a scale twin (`*_k2`) now reuses its base case's jitter nudge (x k). Independent nudges made the quarter-pipe air ratio drift past +-12 % on one seed.

Read: Riders keeps speed earned. It almost never SETS speed down to a fixed value; it sets a floor and adds on top. Our pads and BOOST still SET to a floor, so at K 3 they go dead for a fast rider. Items 1-4 fix that, each under 1 h.

## THE SPLIT + THE DECK (2026-12-07)
T (2026-12-07, a sketch): "top down path" / "top path" / "bottom path" / "ramp to both depending on jump arc" / "top path pops out of the ceiling and skips the turn back". Then: "Add it to THE BEAN", "No, open deck".
- **Where:** the dent (the bean's only "turn back"). The bean is mirror-symmetric, so the chord across the dent at its highest z point (u 0.93 and PI - 0.93) is a straight 198 m line that meets the road at both ends.
- **THE SPLIT** (`SPLIT_U` 0.93, `SPLIT_L` 4 x K, `SPLIT_H` 0.3 x K, `SPLIT_W` 7 m, `SPLIT_SIDE` -4.5 = the outside lane): a LOW launch ramp. The inside lane stays clear (no-ollie routes never touch it).
- **THE DECK** (`DECK_H` 2.3 x K = 6.9 m, `DECK_GAP` 26 m after the lip, purple checker): an open deck on pillars along the chord. Pillars sit at both deck edges, never within 10 m of a road. It ends at a LEDGE over the road at `DECK_END_U` 2.1: drop off (or late-pop off it) back onto the road past the dent = the shortcut.
- **The arc rule:** a POP off the ramp lands on the deck; no pop = a low arc (peak about 3 m) that passes under it. A flat ollie at K 3 reaches about 5.2 m: the deck cannot be reached without the ramp. Measured (tests): pop at 15 / 30 / 36 m/s lands on the deck clean; no pop at 15 / 22 m/s peaks 3.1 m and stays on the road; 36 m/s drops off the ledge clean, 125 m on.
- First try (ramp 0.5 x K, deck 2.5 x K, gap 18 m): at 30 m/s the pop hit the deck's front edge (still rising) and bailed; no-pop airs were 60 m long and left the road. Lower ramp + longer gap fixed both.
- The dent kickers: the one at u 2.05 sat under the deck: moved to 2.45. A pillar line or the deck never sits over a kicker's launch.
- Spot 7 "THE SPLIT" (u 0.55, 22 m/s). Demo `--skdemo=deck`: pop onto the deck (GOOD POP), ride it, late pop off the ledge + FRONTFLIP = PERFECT, 2.75 s air.

### THE LAUNCH: a big gap (2026-12-07, pass 2)
T (2026-12-07): "Higher and wider more exaggerated" + "It should be a big gap you haven't grasped that yet"
- **The flaw in pass 1:** a pop only adds about 12 m/s up, and the ramp adds speed x slope. So the arc was set by the rider's speed, and a big gap was not possible: a high deck caught fast riders on its front edge, and slow riders fell short.
- **The fix = an arcade launcher (our own rule):** a pop inside the ramp's LAUNCH zone (`SkateBoard.launchers`, `layout.launchers`) SETS the arc: up = at least `LAUNCH_VY` 28 m/s, along the deck = speed clamped to `LAUNCH_H` 24..28 m/s, apex hang `HANG_SLOW` (a 4.5 s float felt like a wait; now about 3 s). The same big arc at any speed. Popup "LAUNCH!", sfx power_up.
- **The numbers:** ramp `SPLIT_L` 5 x K, `SPLIT_H` 0.5 x K, `SPLIT_W` 9 m at `SPLIT_SIDE` -3.5 (-8..+1 m: the LOW ROAD merges on the inside here; a full-width ramp hopped it). Deck `DECK_H` 6 x K = 18 m (was 6.9), `DECK_W` 26 m (was 16), `DECK_GAP` 35 m (was 26), 137 m long. Pillars are 18 m tall.
- **Measured (tests):** a pop at 15 / 30 / 36 m/s peaks 25.6 m and lands on the deck clean. No pop at 15 / 22 m/s peaks 3.0-3.4 m, under the deck. The 18 m ledge drop at 28 m/s lands clean on the road past the dent (`deck_drop` case).
- Demo `--skdemo=deck`: LAUNCH! + DOUBLE BACKFLIP = X RANK PERFECT, 2.8 s, 22.6 m; then a late pop off the ledge + FRONTFLIP.

## TRAIL: Riders emission, energy bands (2026-12-08)
T (2026-12-08): "Adjust the emission and flow of it to be like decomp riders however the color for us will be tied to built up/charged momentum, it will shift in bands to show you storing up drift or trick energy"
- **Riders shape** (TE `src/cosmetics/player/exhaustTrail.cpp`, `include/riders/gear.hpp` `GearExhaustTrail`; asm `EffectBoardRibbon_Task`): per board, a RIDE preset and a TRICK preset. Each preset: emitter offsets (2 at the tail corners), a width per emitter, a set trail length (the trick preset is short). Each frame the ribbon strength = (air gauge / max air) mapped on a straight line, capped at full. Some movement states switch an emitter off. A fade value rises at a fixed rate when emission starts; the colour blends from a base to a second colour by it. A hook picks the colour from the gear state (rings, type).
- **Ours** (`SkateBoard.TRAIL_*`, `trail_energy()`, `trail_band_now()`, `energy_band()`, `trail_strength()`):
  - Emission: 2 ribbons at the tail corners (`TRAIL_SPREAD` 0.1 m), one point per physics tick. RIDE = `TRAIL_N` 27 (0.45 s), TRICK (air) = `TRAIL_N_AIR` 9 (0.15 s). Fade-in `TRAIL_FADE_IN` 0.2 s. Cleared on a bail, reset or teleport; none under `TRAIL_MIN_V` 4 m/s x sqrt K.
  - Strength = `lerp(TRAIL_LO 0.45, 1, energy)`: width (`TRAIL_W` 0.2 m) and alpha.
  - Colour = ENERGY BAND (`TRAIL_BANDS`, 6 steps). Drifting: the drift charge, band edges `TRAIL_DRIFT_AT` (0, 0.3, 0.6, 0.9 = DRIFT BOOST, 1.35, 1.8 = MAX). Else FLOW / FLOW_MAX + in the air `TRAIL_SPIN_E` 0.1 per half spin + `TRAIL_FLIP_E` 0.2 per flip. Band 5 only at full.
  - Each point keeps its band: the ribbon shows the charge history as STRIPES. Along the length: 3 stepped age bands of width + alpha.
  - The ribbons face the camera. They stop `TRAIL_CAM_NEAR` 2.5 m from the lens.
- Check views: `--skview=side` (debug: 7 m to the side), the drift demo shows cyan -> green -> yellow -> slate (boost spent).

## COURSE STUDY + THE CIRCUIT (2026-12-09)
T (2026-12-09): "look at metal cities layout and create a mock version using shapes"
T (2026-12-09): "if youre gonna do that study multiple courses and create one test map"
- The study (6 courses, shapes only) and the map: `docs/course-study.md`.
- THE CIRCUIT = `SkateCircuit` (`scripts/skate/skate_circuit.gd`, extends `SkateTrack`). `--skcircuit`, `?skate&circuit`, key T cycles park > bean > circuit. Demo `--skdemo=circuit`. Top view `--skcircuit --skview=top`.
- One open polyline from a turtle `PLAN` (1 m points): it starts under THE LEDGE and ends at it, so the lap is one road slab.
- Autopilot `SkateCircuit.steer_seq`: a progress index (THE BRIDGE sits over START) and no look across a route jump.

## AUTOCORRECT FIX + TRICK SPEED (2026-12-09)
T (2026-12-09): "there is no auto correct yet"
T (2026-12-09): "instead of rings increasing the speed over time like riders, speed is temorarily increased based on your successful tricks, resetting when you bail"
- **Why T saw no autocorrect:** it waited for a LET-GO. On the phone the thumb rests on the stick (no dead zone), and players hold the spin into the ground. Both read as "still spinning", so the pull never ran.
- **AIR DEAD ZONE** (`SkateBoard.AIR_TURN_DEAD` 0.2): in the air, a stick under 20 % = let go. A resting thumb (0.12) now gets the same help as a real let-go.
- **LANDING WINDOW** (`SkateBoard.AC_LAND_T` 0.25 s, `_ground_h`, `time_to_ground`): in the last 0.25 s before the ground, a HELD spin or flip that is within the help range STOPS, and the pull takes over. A spin out of range keeps turning (a real miss still bails).
- Measured (kicker, stick held the whole air): stick 0.6: OFF = BAIL 63 deg off, ON = CLEAN 5 deg (25 deg help). Full stick: OFF = SKETCHY 540, ON = PERFECT 360.
- **TRICK SPEED** (`SkateScore.SPEED_K` 0.2, `SkateBoard.speed_k`, `SkateScore.speed_mult()`): RUSH now drives top speed too. The AUTO cruise and the pump cap are x (1 + 0.2 x the RUSH share): x1.2 at MAX RUSH (park 15 -> 18 m/s; the bean 94 -> 112 km/h).
  - TEMPORARY: it rises and falls with RUSH (hold 3 s after a trick, 8 s at the cap, then drains). Cruise only PUSHES up to the target: when RUSH drains, friction slows you; nothing brakes you.
  - A bail RESETS it: `RUSH_KEEP` 0.5 -> 0 (RUSH and speed back to x1). This replaces the Riders impulse "keep half" shape.
  - Replaces the Riders SPEED LEVELS shape (table row 10): no level is kept, no rings.
  - HUD: the RUSH bar reads "X1.6  SPEED +12%".
  - One meter, not two: RUSH already counted successful tricks. A second meter would double the HUD and the rule.
- Side effect: at x1.2 on the bean (31 m/s) THE CRESTS (`ROLL_FLY` 29) throw a small air. Trick speed opens the crest airs; at x1 they stay ridden.
- Tests 227 (+6): held spin saved, full-stick hold lands, resting thumb = let-go, RUSH raises speed_k, a bail resets it, a drain removes it, full-RUSH cruise = x1.2. 8 jitter seeds pass.

## SOFT TRICK AUTOCORRECT + slower wind-up (2026-12-09)
T (2026-12-08): "need a soft trick autocorrect"
T (2026-12-08): "also trick ramp up needs to be slower"
- **SOFT TRICK AUTOCORRECT** (`SkateBoard.AC_*`, `_ac_spin`, `ac_spin_err`; on by default, `--skac=0` = off; demo `--skdemo=ac`, a 120 let go). Acts ONLY in a TRICK air (some spin input) and only with the stick LET GO (spin wind run down, no flip input):
  - SPIN: the nose OR the tail (fakie), whichever is nearer, is pulled onto the line of motion if it is within `AC_SPIN_RANGE` 65 deg; `AC_SPIN_K` 6 /s of the error, capped `AC_SPIN_MAX` 3 rad/s. The turn counts as spin (a 120 becomes a 180).
  - FLIP: a flip let go within `AC_FLIP_RANGE` 80 deg of a whole flip levels out at `AC_FLIP_K` 2.5 /s (inside `FLIP_SNAP` 34 deg it is the old full-rate level). The flip counter follows the deck.
  - COST: help over `AC_FREE` 15 deg = no PERFECT (CLEAN at best). Landing info carries `assist` (deg).
  - The range is the line between a near miss and a mistake: 80 deg first saved a 110 (combo_lost lane); 65 does not. A 90 still bails.
- Measured (kicker, 1x): a 130 let go: OFF = SKETCHY 47 deg off, ON = CLEAN 0.6 deg (46 deg help). A ~120 (62 deg off): OFF = BAIL, ON = CLEAN. A back flip let go 46 deg short: OFF = SKETCHY 44 deg, ON = CLEAN 28 deg.
- **SLOWER WIND-UP:** `WIND_T` 0.35 -> 0.7 s (time to the top spin / flip rate). From rest: a 180 0.51 -> 0.67 s, a 360 0.86 -> 1.02 s, a flip 0.95 -> 1.11 s (kicker air 1.33 s: a flip still fits).
- Test note: the 1x QUARTER air-time twin moves with the body count (seed 2, same lane: 0 vs 6 extra lanes = 1.53 vs 1.72 s; its k 2 twin 2.08 s both). Its tolerance is now +-16 % (others +-12 %). Tests 221, 8 jitter seeds pass.

## THE SPRING + RAIL LEAN (2026-12-08)
T (2026-12-08): "Make a tall spring shaped rail for testing purposes, you should lean visually when on the rails but your jump isn't effecyed"
- **THE SPRING** (`SkatePark.SPRING_*`, `spring_pts()`, `spring_frame(i)`): a helix rail on a mast with spokes, NE corner of the park (1x centre x 125, z -140). Lead-in 10 m straight at 0.55 m, 3 1/3 turns of R 8 m rising 4.5 m a turn (top 15.6 m; 31 m in the game park at K 2), then a 10 m straight run-out on the tangent. No posts (they would stab the turns below). Spot 7 "SPRING" (`--skspot=6`). Demo `--skdemo=spring`: ollie on, ride up, one hop halfway, off the top.
- Why 3 1/3 turns: 3 whole turns left the run-out heading north; the landing rolled off the floor edge. Now it heads back into the park.
- Why the run-out: it ends 4.8 m off the turn below. Without it, a fall from the top end is pulled by the air magnet back onto the last turn (an endless ride).
- **RAIL LEAN** (`SkateBoard.RAIL_LEAN_K` 0.6, `RAIL_LEAN_MAX` 0.7 rad = 40 deg, `RAIL_LEAN_RATE` 8 /s; `rail_curve()`): on a curved line the drawn rider + deck lean into the curve by atan(v² x curvature / g) x K, capped. VISUAL ONLY: it turns the drawn basis (`_vis_basis`), never `board`. The pop uses `n` = UP, so a jump while leaning 40 deg goes straight up (test: pop dv = (0, 6.43, 0) at -40 deg). The lean eases out in the air.
- **RAIL HOP on curves:** the board turns with the rail under the hop (the nose keeps its angle to the line), so a 50-50 re-locks as a 50-50 (before: a FEEBLE after a 90 deg turn). The hop tracks its own segment (`_hop_seg`, searches the next few only): a whole-rail search grabbed the run-out 2 turns up and the rider fell. The camera treats a hop as "on the line" (chase, follows the motion, rail stiffness): before, it stayed on the take-off heading and lost the rider.
- Tests (213): ride (climbs, 1 lock, no bail), lean (> 29 deg, capped), physics roll 0, the pop is straight up while leaning, the hop follows the helix (0.068 m = the chord sag), re-locks as a 50-50, a hop under the run-out's angle stays on its turn (fails with the old search: 4.8 m off), the top exit lands and stays on the floor. A full ride is ~12 s at 1x, so the lanes test parts (ride / hop / dropped on the last half turn). 8 jitter seeds pass.

## RAIL PASS: easier, faster, trucks lock, in-line hop (2026-12-08)
T (2026-12-08): "I also want grinding to be easier and faster like riders but with trucks that don't make you fall off, jumping keeps you in line with the rail tightly"
- Riders shape studied (not copied): a rail has its own SET speed; you cannot fall off; a jump on a rail is a normal jump. Our rules below.
- **EASIER LOCK:** magnet `GRIND_SNAP` 0.8 -> 1.4 m sideways, `GRIND_ABOVE` 1.0 -> 1.6 m, angle 70 -> 75 deg (`GRIND_ALIGN_COS` 0.26). Air pull `GRIND_ASSIST_R` 2.5 -> 3.5 m, `GRIND_ASSIST_K` 6 -> 9 /s.
- **RAIL SPEED** (`RAIL_SPEED` 17 m/s x sk, `RAIL_ACCEL` 16 m/s² x sk; `SkateBoard.rail_speed_step`): a slow entry is pulled UP to the rail speed. Over it, slope + friction act as before, but never under the floor. K 1 park: 61 km/h; K 3 bean: 106 km/h. GRIND DASH caps at `GRIND_DASH_K` 1.4 x rail speed.
- **TRUCKS LOCK** (`GRIND_BALANCE` false): no balance bail. The stick only leans the rider (style). The balance bar is hidden. `true` = the old pass-3 balance game.
- **RAIL HOP:** a jump on a rail with the stick neutral = an ollie held IN LINE with the rail (`rail_hop`, `_hop_hold`: sideways offset + sideways speed removed every tick). No air carve. It locks back on to the same rail from `HOP_RELOCK` 0.6 m above, even in the lock cooldown. Past either rail end the hold lets go.
- **SIDE EXIT:** stick past `HOP_SIDE_IN` 0.5 at the jump = jump OFF to that side at `HOP_SIDE_V` 4 m/s x sk. That rail is skipped by the magnet and the lock until the board lands (`_side_rail`): before, the magnet pulled the side jump back on.
- Tests (204): hop stays < 5 cm off line (measured 0.000 m) and re-locks (2 starts, 0 bails); side exit (1 start, > 1 m off); rail speed unit check; a slow entry rides at rail speed; no balance input = no bail. The 2 new lanes are `late_row` (outside the park grid: a new grid row moves every lane and broke the big pipe checks). 8 jitter seeds pass.
- Demo: `--skdemo=rails` = no balance input + one hop in line, then the HIGH RAIL kicker.

## RIDERS GAMEPLAY PASS: feed, scrub, course reading, trick camera (2026-12-08)
T (2026-12-08): "Everything except blur take more notes and deliberate with a sub agent first and make a todo list as well as show me the notes discussions and demos"
Notes, the sub-agent review and my calls: `docs/riders-gameplay-notes.md`. Our own words, layout and pixel look.
- **THE FEED** (`SkateFeed`, `scripts/skate/skate_feed.gd`; drawn by `SkateTestScene.FeedView`): HUD LANES, so nothing overwrites anything.
  - WORDS: a staircase, left. One word per trick EVENT: the pop grade, LAUNCH, SPIN n, a flip, CATCH, a grind. A spin / flip word GROWS in place. Max `WORDS_MAX` 4; the oldest drops off the top. A new word steps in from the right in 4 hard steps behind 3 stepped speed bars. `DfPixText` styles `sk_*` (banded, slanted). Clears `WORDS_HOLD` 1 s after the landing. Words count only between `took_off` and `landed` (`in_air`): a ground-lock wobble once re-added old words.
  - AXES: `SPIN n` / `FLIP n` lines, right. Live = coloured, FROZEN (no change for `AXIS_STILL` 0.15 s) = white.
  - RANK: centre, "RANK" + the big letter + grade / air / height, `RANK_HOLD` 1.2 s. The combo BANK counts up (+0 -> total over `COUNT_T` 0.5 s) under it.
  - BANNER: section / spot names (`DfPixText` "title"), `BANNER_COOL` 8 s per name. SIGN: a turn warning, top centre (black plate, yellow rim, 2 stepped chevrons, 2-step blink).
  - The live combo line hides while words show (one trick read-out at a time).
- **LANDING PUFF:** the dust fires on every clean landing after 0.2 s+ of air (size = impact), not only hard ones.
- **TURN SCRUB** (`SkateBoard.SCRUB_*`; the speed shape "lose less speed"): a carve faster than `SCRUB_DEAD` 0.9 rad/s, HELD over `SCRUB_HOLD` 0.2 s, at `SCRUB_MIN_V` 12 x sk m/s+, loses `SCRUB_K` 1.0 x the speed per radian over the dead zone. AUTO does not push while scrubbing. Every bean curve at cruise is free (R 31 m+ = 0.84 rad/s); THE HAIRPIN costs 13 %; AUTO brings it back. Steering taps are free (the hold). Before: a carve kept ALL speed, so no line beat another.
- **COURSE READING** (`SkateCourse`, `scripts/skate/skate_course.gd`):
  - Hard turns are FOUND from the path shape (radius under `TURN_R` 27 m, 45 deg+). Today: THE HAIRPIN only. The SIGN shows `SIGN_LEAD` 0.9 s ahead; 3 chevron boards stand on the outside of each hard turn.
  - SECTIONS (THE PIN, THE ROLLERS, LOW ROAD, SKY DECK, THE DECK, HIGH ROAD): a banner on entry. Each entry sits 11 m+ clear of every other road (a test: THE PIN at u 0.015 sat ON the main road and fired from it).
  - BITS: 6 arcs x 8 small cyan gems across the road (edge -> centre -> edge = the line). A bit = `BIT_FLOW` 2 FLOW; a WHOLE arc = `ARC_FLOW` 12 more + "FULL ARC!". Arcs come back `ARC_BACK` 12 s after the last pick. No currency.
- **TRICK CAMERA** (`SkateTestScene.cam_air_mode`, `PULL_*`, `HIGH_*`): no cuts. A FREE air PULLS OUT (2.2 m back, 1.6 m up, x sk) after 0.3 s. A SET ARC air (LAUNCH, CANNON) rises to a HIGH SHOT (6 m up, 3 m back, x sk) that looks down the line 0.6 s ahead. Both hand back to the chase `CAM_HANDBACK` 0.75 s before the predicted touchdown (a ray down + the fall time). Tested: 0.75 s on THE CANNON.
- **NOT built (challenged in the deliberation, waiting for T):** fly hoops, countdown + running start, fixed-camera replay; water spray (no water yet). Blur: not built (T).
- Tests: skate 177 -> 199. Jitter 8 / 8 after the scrub.

## TRAIL from GAMEPLAY: streak + hairline (2026-12-08)
T (2026-12-08): "We're getting there look at gameplay" + "No you need to find a video of good gameplay and watch it frame by frame"
- **Footage read frame by frame:** an SGDQ 2016 Riders run (720p60) and a PS2 replay (172 s, replay cameras). Shapes only.
- **What the gameplay shows (not the code):**
  - ON THE GROUND: ONE streak, as wide as the board. A bright core, a coloured edge. Flat on the ground, see-through. LONG: it runs from the board past the camera to the screen bottom. After a landing it grows out of the board in about 3 frames.
  - IN THE AIR: the ground streak is gone. A thin pale HAIRLINE from the board traces the spin as loops, about one turn long.
  - From high above the streak reads as a thin white line; head-on, as a wide coloured band.
- **Ours now** (`SkateBoard.TRAIL_*`, `LINE_*`):
  - RIDE STREAK: one ribbon, `TRAIL_W` 0.3 m, flat on the ground (`TRAIL_LIFT` 0.03 m up), `TRAIL_N` 42 points = 0.7 s. No camera cut: it runs past the lens. 2 stepped bands ACROSS it: the edge = the band colour, the core (`TRAIL_CORE` 40 % of the width) = the band colour `TRAIL_CORE_WHITE` 0.6 to white. 3 stepped age bands along it. Per-point energy band colour (T's rule) and strength stay.
  - AIR: the streak drains `TRAIL_DRAIN` 3 points a tick (gone in ~0.25 s). The HAIRLINE (`LINE_W` 0.05 m, camera-facing, `LINE_N` 24 = 0.4 s) comes from the board NOSE. Colour = the energy band, `LINE_WHITE` 0.65 to white. 2 age bands. It stops `TRAIL_CAM_NEAR` 2.5 m from the lens.
  - `LINE_CARRY` 0.85: old hairline points move with the board by 85 % of its travel. Without it, 0.4 s at 25 m/s stretched the spin loops into a straight 10 m line (seen in frames). With it, the loops read as loops.
  - Landing: the streak regrows from the board as points build up (fade-in `TRAIL_FADE_IN` 0.2 s).
- **Removed:** the 2 tail-corner ribbons (`TRAIL_SPREAD`), the short TRICK preset (`TRAIL_N_AIR`). Riders has one wide ground streak, and no ground ribbon in the air.
- **Tests:** in cannon_pop, after 0.3 s of air the streak has 0 points and the hairline is full (24); on the ground the streak is full (42) and no hairline.
- **Not built (seen in the footage, possible follow-ups):** a white puff on landing; the low trick camera; per-axis degree counters; stacked trick-name words; motion blur at top speed.

## GROUND LOCK + TRAIL (2026-12-08)
T (2026-12-08): "Create a ground lock that stops the small himps from creating tricks and makes them be wavy as you ride across them, and a trail emitting from behind the board"
- **GROUND LOCK** (`SkateBoard._small_hop`, `_lock_hold`, `_lock_snap`; knobs `LOCK_T` 0.5 s, `LOCK_SAMPLES` 4, `LOCK_H` 0.35 m, `LOCK_SNAP` 0.5 m; `ground_lock` on by default). Only a take-off with NO ollie asks: a fling (convex floor), a crest gate, a roll-off past the snap. It samples the free arc (the kick included) at 4 points over `LOCK_T` x sqrt K. A ray at each point looks for ground within `LOCK_H` x K under the board. Ground meets the arc, or the arc stays low all the way = a small hop: the board keeps its speed along the floor and stays down (the deck follows the hump: wavy). Any point clears by more = a real air. Walls (n.y < `VERT_NY`) never lock.
- Shape check: a kicker throws vy x `KICK_VY_K`, so its arc clears fast: it flies. A ledge drop clears the ground below at once: it flies. A roller crest at 31 m/s (gate lift 2 m/s) stays within 1 m of the falling roller: ridden.
- **TRAIL** (`SkateBoard._trail_*`, `TRAIL_N` 27, `TRAIL_W` 0.3 m, `TRAIL_MIN_V` 4 m/s x sqrt K): an ImmediateMesh ribbon, rebuilt each frame from one point per physics tick at the deck tail, flat to the deck. 3 stepped bands, no gradient. Colour = state (cruise cyan, dash magenta, drift tier, grind orange). `trail_on` turns it off.
- Tests (+3): see the build log. The lock-off twin lane was dropped (a knife edge, and it moved the quarter-pipe twin).

## SCRIPTED RAMP LINES (2026-12-09)
T (2026-12-09): "im pretty sure the ramps in riders are scripted lines, please follow this for ramps but free jumps still are in place, add more detail to map, make turns match drift closer even if it adjusts road, make wall barricades in open sections, decorate the interior sections and make and underground section"
- A launch zone with a `"line"` {"pop": [land, h], "roll": [land, h], "dir", "centre", "side_max"} puts a take-off from its ramp on an AUTHORED line (`SkateBoard._start_line`): from the board to the SET landing point (+ its side offset from `centre`, clamped to `side_max`), h m over the higher end. `line_shape(p0, p1, h)` = the bump height + the time (`LINE_T_K` x a fall from the apex); `line_at` warps time so the apex slows (`LINE_WARP`). The board is PLACED on the line each tick (`_line_tick`; `_move` is skipped), then released `LINE_END` m over the spot with the entry speed along `dir`: physics lands it (grades as usual). No gravity, drag or fast fall on a line; spin + flip work; `set_arc` stays true (no air carve, the HIGH camera shot). `line_left()` = the exact time left: the trick camera hand-back and the autocorrect landing window read it. A pop in the zone = the pop line, a roll-off (`_kick`) = the roll line; a lip pop on the way up re-starts the pop line from there. Test lanes offset the line points with the lane (like the AABB).
- Circuit only for now (kickers + THE LEDGE). THE BEAN's split ramp and the park still use the old set-arc launch.

## THE R1-R6 REBUILD (2026-12-09)
T (2026-12-09): "yes rebuild it" (after the MEASURED NOTES; T before that: "Does riders have this many stretches of straight forward areas? I feel like you're not even really taking notes")
- New board kit: `SkateBoard._burst(spd, add, t)` = an ADDITIVE burst (part at once, the rest pushed `t` s, never past CHAIN_MAX). ADD PADS: a pad with `"add"` fires one burst per entry (`pad_hit`); old floor pads (`"speed"`) are unchanged. HOOPS: `SkateBoard.hoops` (`pos`, `dir`, `r`, `chain`, `i`, `n`); a forward pass through the ring plane inside `HOOP_SIDE` 2.4 m = a hoop; in order = `hoop_passed(chain, link, done)`; done = the LINK burst.
- Layout key `"hoops"` (the scene and the test lanes copy it like pads). Detail + rules: `docs/course-study.md` "THE R1-R6 REBUILD".

## THE LANDFORM (2026-12-09)
T (2026-12-09): "I think elevation changes is what's bothering me we need way more. Structure the stage cut out of a cut and oval put together instead and then use that elevated cut shape as a guide for the stage design following riders rules as well. I think this is a good scheme" (picked: "3D landform"; map: "Integegrate/slash" = rebuild THE CIRCUIT)
- `SkateCircuit` is now carved into ONE solid (a cube + an oval dome). Detail, knobs, tests: `docs/course-study.md` "THE LANDFORM".
- Physics: the land is a `HeightMapShape3D` (2 m cells, scaled by its CollisionShape3D); the road slab sits on top. Off the road the land is rideable (faceted).
- Test kit: circuit lanes now follow a route 150 m PAST their end mark (a lane that runs long stayed "off road" before). New shared lane `circ_roof` (THE ROOF crossing).

## THE CIRCUIT: more to do (2026-12-09)
T (2026-12-09): "Enhance the course" (picked: "More to do")
- S RAIL (a curved grind through THE S), SOUTH PIPE (walls on both edges of SOUTH RUN + the rail), THE HUMP (a boost-only air on the START straight). Detail, numbers and the bugs found: `docs/course-study.md` "ENHANCE".
- Crest gates take an optional `vy_max` (`SkateBoard._crest`): a boost chain at 53 m/s threw the board 79 m up without it.
- Test lanes may SHARE a circuit lane (`"share": "<lane>"`): same map, same physics layer, a far part of the lap. Use it for new circuit lanes: 29 of 32 layers are taken.
- Skate 249 -> 255. 8 jitter seeds pass (the hump boost lane starts at 46 m/s: the jitter's -15 % start speed fell under the 36 m/s gate at 41).

## FLIP CARRY + ADDITIVE BOOSTS + faster cruise (2026-12-09)
T (2026-12-09): "held forward and back buttons dont card into tricks either"
T (2026-12-09): "drift boost speed needs to be additive and feel like a good burst, apply the same change to boost and increase overall base speed"
- **FLIP CARRY** (`SkateBoard.CARRY_K` 1.0, `air_left()`): push or brake HELD from the ground now carries into a flip. The decision is made ONCE, at `FLIP_MIN_AIR` 0.12 s into the air. The flip starts only if the air left is at least one whole flip from rest (`wind_time(TAU, FLIP_RATE)`). A short hop (a curb) never flips. `air_left` simulates the real arc: the apex hang and the faster fall (`time_to_ground` ignored the hang and read ~40 % short). A held brake waits for the carry decision before it can FAST FALL. A spawn never carries. This replaces the old "a fresh press only" rule.
- **ADDITIVE BOOSTS:** a boost now ADDS speed; it never only sets a floor.
  - BOOST: + `BOOST_ADD` 8 m/s x sk. From a slow roll it still dashes to at least `BOOST_SPEED` 21.
  - DRIFT BOOST: + `DRIFT_ADD` 6 (tier 1) / 10 (MAX) m/s x sk at the release speed.
  - THE BURST: `BURST_KICK` 0.55 of the add comes AT ONCE (the punch). The rest is pushed over the boost time.
  - Cap `CHAIN_MAX` 32 m/s x sk (55 m/s on the bean). A boost in a dash still counts as a chain (`CHAIN_K` and `DRIFT_CAP` / `DRIFT_OVER` are gone).
  - Measured: drift boost 9.7 -> 16.3 m/s, MAX 8.2 -> 18.9 (park). Boost from 6 m/s -> 21; a late plain boost +8; a chain 30.3.
- **Faster cruise:** `AUTO_CRUISE` 15 -> 18 (x sk: 31 m/s = 112 km/h on the bean), `PUMP_MAX` 20, `RAIL_SPEED` 20, `SCRUB_DEAD` 1.05 rad/s (the bean curves stay free at the new speed), `SkateTrack.ROLL_FLY` 35 (a crest air needs a boost, as before), camera `CAM_SPEED_HI` 32.
- **ROLL CAP** (`launchers[].roll_max`, `SkateTrack.CANNON_ROLL` 26): at 31 m/s a NO-POP roll off THE CANNON flew 100 m, past THE HAIRPIN. A launch zone now caps a roll-off at the speed it was tuned for. A pop still sets the launch arc (peak 26 m).
- **KICKER LAUNCH on THE CIRCUIT** (`SkateCircuit.C_KICK_VY` 24, `C_KICK_H` 20-24): the demo lap at 31 m/s found it. A free lip pop off THE KICK flew 5.4 s and 40 m up, and a held spin bent the line 90 deg: the board landed 29 m off the road, under the high road, and stuck on a pillar. Both circuit kickers are now LAUNCH zones: a pop = one SET arc (~21 m up, ~70 m long) at any speed, and a spin cannot bend it. A launch zone's new `vy_max` caps the climb (a set arc only set a MINIMUM climb, so a fast pop still went 39 m up). No ROLL CAP on these kickers: a capped no-pop roll-off clipped the start of THE CLIMB and was knocked 48 m off.
- **Demo:** the circuit demo spins only in LAUNCH airs (a free-air spin bends the line off the high road). `steer_seq` LAP WRAP: at the route end, back at the start (or down below THE LEDGE) = the progress index restarts (the demo lap ended circling at START).
- Tests (+6 since the circuit): the carry (push = front flip, brake = back flip, a hop = none), additive drift and boost, the speed-aware interpolation check (one tick = speed / tick rate). Lanes made longer: at 31 m/s the board ran past the route end and circled (that read as a hairpin miss).

## Trick system study + TRICK WIND-UP (2026-12-08)
T (2026-12-08): "Tricks need to start slower and get faster again look at riders were studying the system as a whole not bits"
T (2026-12-08, before): "Make it better and faster and demo more extreme things test make it fun"

**The Riders trick system, as one loop** (read from `asm/_Main/text.s`: `Action_TrickSpin`, `TrickDirectControl`, `PlayerTrickAction`, `func_GetDirectTrickBonus`, `PlayerCtrl_JumpAndTrick`; data tables in `data.s`). Shapes only; no code and no values are copied.
1. **Take-off sets the trajectory.** The ramp type picks a trajectory class. The class holds a height and a frame count. The game computes a rise where the up speed falls as a SQUARE of the frames left: fast off the lip, a slow hang into the apex. After the apex, gravity is set so the drop takes a known time (with a floor). The line follows a path to a landing point found at take-off: the trick input does not steer it.
2. **Trick input = rotation.** The stick picks the axes (spin, flip, both). The rate comes from a table by trajectory class, times a factor by which axes are held (one axis vs both). The rate is clamped between a floor and a ceiling.
3. **Each whole turn counts.** A running total of rotation gives the turns done. Each turn is a trick (the trick count). In Riders each turn LOWERS the next turn's rate by a step (down to the floor).
4. **Rank + landing.** The trick count and the trajectory class give a rank (C .. X). The rank sets the landing speed bonus and the gauge gain. A missed landing = trick fail: no bonus.
- **Where T's "start slow, get faster" is in Riders:** not in the spin rate (Riders steps it DOWN per turn). It is in the take-off shape (the square-law rise into a hang) and the animation. We apply T's request directly to the rotation (below), and we keep the Riders hang (`HANG_*`, built earlier) and the set line (new, SET ARC).

**Built (our own values):**
- **TRICK WIND-UP** (`SkateBoard.WIND_*`): a held spin or flip starts at `WIND_LO` 0.3 of its top rate. It eases up as a square over `WIND_T` 0.35 s. Each whole turn in this air adds `WIND_REV` 0.12 to the top rate, up to `WIND_CAP` 1.5 (the CONTRARY of Riders: T wants faster, not slower). No input = the wind drains in `WIND_DROP` 0.15 s; a reverse starts slow again. Top rates: spin 7 -> 9 rad/s, flip 6 -> 8 rad/s, so a 360 still takes 0.86 s. `SkateBoard.wind_time(angle, rate)` gives the time for an angle (tests and demos use it).
- **SET ARC** (`SkateBoard.set_arc`): on a LAUNCH arc the stick only spins; the air carve is off. A 720 on THE CANNON carved the board off THE PIN before this.
- **THE CANNON** (`SkateTrack.CANNON_*`): a kicker at the mouth of THE PIPE with a LAUNCH zone. Pop = up 26 m/s, along 14-16 m/s: a 29 m peak; it lands in THE PIPE. Roll over = a 15 m kicker air.
- **THE CRESTS** (`layout.crests`, `SkateBoard._crest`, `SkateTrack.ROLL_FLY` 29 / `ROLL_VY` 1.0): over a roller top above 29 m/s = an air; up speed = (speed - 29) x 1.0. Rollers 1.6 -> 1.2 m (cruise 26 m/s stays down).
- **Faster:** `AUTO_CRUISE` 15 (x sqrt K: 26 m/s = 94 km/h on the bean), `AUTO_ACCEL` 12. (2026-12-09: 18 = 31 m/s.)
- **Found on the way:** the fling rule is a bad gate for crest air. Its window (crest height vs facet size vs tick length) was 0.1 m wide: 1.4 m held a boost down, 1.5 m flew at cruise. A speed gate is explicit and holds under jitter.
- Tests (+7): the wind-up curve (slow start, squared ease, faster per turn, cap, fill and drain, 360 time); THE CANNON pop (20 m+ up, clean, lands in THE PIPE) and roll (10 m+ lower, no launch). PIN lanes now start at 26 m/s. Skate 162 -> 169. Jitter 8 / 8.

## AUTO-ACCELERATE + THE PIN (2026-12-08)
T (2026-12-08): "auto accellerate, make a track" + "and by that i mean add portions to the test level"
- **AUTO-ACCELERATE** (`SkateBoard.auto_accel`, on in play; `--skmanual` = off): the board pushes itself with the push tiers up to `PUSH_MAX` x sqrt K (cruise: 20.8 m/s = 75 km/h on the bean), on the floor and slopes up to `AUTO_NY` 0.8 (not on walls). Over cruise it adds nothing (slopes, pumps, boosts and drifts take you past it). S (brake) beats it. W = PUMP only (no flat push on auto). Scripted demos keep their own push; tests set `auto` per case.
- **THE PIN** (`SkateTrack` path `"pin"`, 359 m): a detour off the far side of the bean. It leaves main at u -1.9 to the LEFT (outside) and joins it again at u -1.25, so it skips DOOR 1 (a choice: the door or the loop). Three portions:
  - **THE PIPE** (the out leg, heading -z): two quarter-pipe walls (R 7.5 m, 86 deg) along 68 m of road. Carve up a wall = an air off it.
  - **THE HAIRPIN** (a 180 deg right turn, R 24 m): a carve makes it at cruise; a drift makes it a DRIFT BOOST.
  - **THE ROLLERS** (the back leg, heading +z): 2 crests, 1.6 m high, 38 m long. At cruise you stay down; at boost speed a crest throws an air (the bean's v²/R < g rule is broken HERE on purpose: speed = air).
- **Found on the way (physics rule):** the FLING check reads the turn of the floor normal between two ticks. On a swept road, each facet edge is a "corner": over 0.02 rad, it flings the board at any speed over ~13 m/s. 1 m facets on the rollers (0.022 rad) flung the board at cruise. THE PIN is swept in 0.5 m facets (`PIN_SWEEP`): 0.011 rad holds at cruise, and a boost crosses two edges in one tick and flies. Rule: a crest with radius R and facet f flings above ~13 m/s if f / R > 0.02.
- **Found on the way (layout):** the u -1.95 kicker (inside) sits just before the fork. Ride the left lane to take THE PIN; the centre lane hits the kicker and flies past the fork.
- Spots 9 / 10 / 11: THE PIPE, THE HAIRPIN, THE ROLLERS (21 m/s). Route + demo `pin` (`--skdemo=pin`: weave the walls, drift the hairpin, BOOST over the rollers).
- Help bar: 2 lines (1 line ran off both edges).
- Tests (+7): AUTO holds cruise from a stand, the brake beats AUTO, the fork from a stand onto THE PIN at cruise, a pipe wall air (clean), the hairpin on the road at cruise (max 1.5 m off the line), no airs on the rollers at cruise, a clean air at 40 m/s. The new cases are appended LAST, and the PIN lanes sit at the origin (each on its own layer): inserting them mid-list moved older lanes, and the half-pipe twin check (position-sensitive physics) broke. Skate 155 -> 162. Jitter 8 / 8.

## Camera study: the Riders camera, decoded (2026-12-08)
T (2026-12-08): "Camera: the base game's camera is unnamed PowerPC assembly with raw number tables. I could not read its behaviour reliably. I did not guess and call it Riders. Figure it out"
Source: the Riders TE decomp, `asm/_Main/text.s` (main module, unnamed functions) + `rodata.s` / `bss.s`. SHAPES only: no code, no values copied.
**How it was read:** every label is `.global`, so functions were split at the `stwu r1` prologue. `lfs` loads were resolved against the rodata table (base `lbl_001C1198`). Player fields came from the `/* 0xNNN */` offsets in `include/riders/player.hpp`. The per-player camera block is 0x25C bytes (`playerCameraStruct`).
**What the assembly does (decoded):**
- `UpdateCamera` (0x2434), per player: pick a mode (motion-path playback, normal, others), then ALWAYS run the follow update (0x3AFC), then a per-mode function, then build the final eye / target / up (0x1438, 0x6118). The FOV is a field of the camera block.
- **Speed blend (0x4F78):** k = (speed - 100) / (gear top speed - 100) (speed units /216). k > 0 loads a FAST preset and blends toward it; k >= 1 = the fast preset whole. The blend (0x49E4) is a plain LINEAR lerp of EVERY field: eye offset, target offset, FOV, follow rates.
- **Presets** are records (flags, offsets, FOV, rates) behind a pointer table in BSS. They are filled at RUN TIME (from the disc data). **Their numbers are NOT in the decomp.** Base vs fast distance / FOV cannot be read.
- **Stiffness easing (0x481C):** a new follow rate higher than the current one: 0.8 old + 0.2 new (slow). Lower: 0.2 old + 0.8 new (fast). Snap to 1 over 0.999. So the camera loosens fast and tightens slowly.
- **Turn swing (0x3DAC + 0x1810):** the lean input (-100..100) feeds a wind-up value (rate x lean / 100 per frame, cap +-60; no lean = back 2 per frame). At the cap, a second value builds 1 per frame (cap 60; back 3 per frame). Output: yaw = (wind / 60) x 15 deg (dead zone 0.1), + up to 5 deg from the second value over 20. The yaw turns the camera's base direction (the rig orbits).
- **Roll (0x415C + 0x1A98):** a spring on the lean: target = K x lean / 100, a slow rate outward and a fast rate back. Values (rodata, set per game mode): K = **0 in normal riding**, 16 deg on turbulence; rate out 0.0025, back 0.5 per frame. So the game does NOT bank on a normal turn; it banks only on the ride-along turbulence.
- **Turbulence / one player flag (0x4D58):** follow rates x2 (stiffer). On turbulence the eye also swings sideways by a lateral value x (speed / 140)², at a fixed distance.
- **Up vector (0x1964):** chosen by preset flags: world up, a point, the board's own up, or a stored normal. Which one a normal race uses sits in the run-time presets: not known.
- **Not decoded:** the trick / ramp camera (0x2BD0), the motion-path playback detail, the final position build (0x6118, ~1500 instructions). The SIGN of the swing (into or out of the turn) is not proven.
**Applied (ours, `SkateTestScene`):** `CAM_CALM` / `CAM_FAST` rigs (back 3.6 / 2.7 m, up 2.0 / 1.7, look-up 1.1 / 1.0, lead 2.5 / 5.5, FOV 56 / 100, follow 6 / 9), `cam_rig(k)` lerps every field; `cam_speed_k` is LINEAR now (was smoothstep). Follow stiffness eases (`FOLLOW_LOOSEN` 8 / `FOLLOW_TIGHTEN` 1.5 per s). TURN SWING `swing_step` / `swing_deg`: `SWING_WIND` 1.4 / s x turn (full in 0.72 s), `SWING_UNWIND` 2.5 / s (0.40 s), `SWING_DEG` 9 + `SWING_EXTRA_DEG` 5, dead zone 0.1. Our sign: the rig orbits OUT and looks INTO the turn (it opens the bend). No bank on a carve (`TURN_CAM_ROLL` removed). The drift bank: `DRIFT_ROLL_IN` 2.5 / `DRIFT_ROLL_OUT` 10 per s. A rail: `CAM_RAIL_STIFF` x2 (our stand-in for the ride-along).
Tests: the rig blend is linear in every field; swing winds in 0.4..1 s, unwinds faster, reaches 9 + 5 deg, has a dead zone, follows the side. Skate 152 -> 155.

## DRIFT + DRIFT BOOST (2026-12-08)
T (2026-12-08): "Look how riders moves the camera, also add drifting" + "With boost after drift" + "Youre looking at zero gravity look at riders decomp"
Source: the Riders TE decomp (`driftcap.cpp`, `initgeardata.cpp`, `specialflagtweaks.cpp`, `exhaustTrail.cpp`). SHAPES only: no code, no values.
- **What the decomp shows (shapes):** drift = the brake button + a direction (the brake alone brakes). A drift costs air each frame and still decelerates (one gear sets the decel to 0 while drifting). The Drift Dash needs a charge time (a base of 1 s, plus a per-gear offset). On release: speed under the drift cap = SET to the cap; over it = a share of the excess ADDED (never a loss). Holding past the charge = overcharge (one gear has charge levels every 30 frames). The exhaust trail changes when the dash is charged.
- **Ours:** S (brake) + A / D at 7 m/s x sqrt K or more, on the floor = DRIFT. S alone is still the DASH. The drift turns at 0.3 .. 2.3 rad/s (the stick INTO the turn = tighter, against = wider), and speed does NOT cut that rate. A carve's rate drops with speed, so at speed the drift is the sharp turn. The deck slides 0.45 rad into the turn; the rider leans in. Drag 1.2 m/s² x sqrt K. No FLOW cost (FLOW is earned by tricks; the drift is the beginner's speed tool, a deliberate difference).
- **Charge:** 0.9 s = DRIFT BOOST, 1.8 s = MAX DRIFT BOOST. Let go of S = the boost: (2026-12-09: ADDS 6 / 10 m/s x sqrt K, see ADDITIVE BOOSTS; was: a floor of 15.5 / 18 + 0.3 x the excess). The push uses the FLOW dash's push (0.35 s), so a BOOST in it CHAINS. Sparks: white -> cyan (charged) -> magenta (overcharged). HUD: DRIFT / DRIFT * / DRIFT **.
- **Our drift camera** (the Riders camera is unnamed PowerPC assembly in the decomp: `UpdateCamera` + unnamed helpers + raw float tables. Its shape cannot be read reliably, so this model is OUR OWN): the camera lags the turn (swings out), sits 1.3 m to the OUTSIDE (you see the slide), banks 7 deg INTO the turn, and squeezes the FOV 6 deg while charging. The boost's FOV punch pays the squeeze back. A plain carve banks 2 deg x speed (removed 2026-12-08: the camera study).
- **Track rule found:** a drift slides INWARD. A kicker on the inside of a bend (u 2.45) launched the first drift demo. THE DENT spawn spot (u 1.0) sat inside the 9 m split ramp and spawned the rider stuck: moved to 1.15; a test checks every spot against the ramp.
- Spot 8 THE BEND (the left lobe, 22 m/s). Demo `--skdemo=drift` (loops the bend before DOOR 3).
- Tests: DRIFT BOOST (tier 1, floor reached), MAX (tier 2), a short drift = no boost, the drift beats a carve at 16 m/s (103 vs 74 deg), too slow = no drift; no spot in the ramp. Skate 145 -> 152. Jitter 8 / 8 (the deck-drop check now ignores a DOOR 3 slam 5 s after the drop: new cases shifted its nudge).

## The camera: close in, FOV out with speed (2026-12-07)
T (2026-12-07): "More stylized close in camera with fov coming out when you speed up"
- **Close and over the head:** `CAM_BACK` 3.6 m (was 5.2), `CAM_UP` 2.0 m. It looks `CAM_LEAD` 2.5 m (+3 m at speed) AHEAD of the rider, so the rider sits in the lower third and the road ahead stays open. In the air the lead drops to 1 m (big airs and flips stay in frame).
- **The FOV opens with speed:** `FOV_SLOW` 56 -> `FOV_FAST` 100 (vertical; about 127 deg across at 16:9) over `CAM_SPEED_LO` 6 .. `CAM_SPEED_HI` 25 m/s (x sqrt K; 25 = the top of a boost chain). It opens fast and closes slow.
- **Half a dolly zoom:** at speed the camera comes 0.9 m CLOSER while the FOV widens. The rider keeps its size and the world stretches.
- **The punch:** BOOST, LAUNCH (and a DASH, x its charge) kick the FOV +12 deg, easing out.
- **No lag at speed:** the camera carries along with the rider before it smooths (the old lerp trailed v / 6 m: 6 m at 36 m/s, the opposite of close). The door pull-in ray now runs from the rider, not the look point.
- Tests: the FOV rises with speed (56 / 83 / 100 at stand / pump max / chain max); the camera is under 4 m and closer at speed. Skate 143 -> 145.

## Flips (2026-12-07)
T (2026-12-07): "i cant front or back flip"
Flips did not exist: the air had only flat spins. Now (our own rules):
- In the air: PUSH (W / stick up) = FRONTFLIP, BRAKE (S / stick down) = BACKFLIP. Hold to turn (`FLIP_RATE` 6 rad/s x RUSH = about 1 s a flip). Let go within `FLIP_SNAP` 0.6 rad of a whole flip and the deck levels out for the landing. Let go upside down = bail.
- **A fresh press only:** push or brake HELD from the ground into the air does NOT flip (`_flip_block`). Without this, every rider who holds W off a kicker front-flipped by accident. **Replaced 2026-12-09 by FLIP CARRY** (T): a held input now flips if the air is long enough for a whole flip.
- **BACKFLIP vs FAST FALL:** a brake press while rising (vy > -`FLIP_VY` 1 m/s x sqrt K) = back flip; a press on the way down = FAST FALL. Brake held from the ground = FAST FALL (as before). Once a flip starts, that air never fast falls.
- Score: `RP_FLIP` 1.5 rank points a flip (a 180 = 0.5), `FLIP_PTS` 300. Names: BACKFLIP, FRONTFLIP, DOUBLE / TRIPLE ..., 360 BACKFLIP, VERT BACKFLIP. HUD state FLIP.
- Demo `--skdemo=flip`: PERFECT lip pop + BACKFLIP = X RANK, 13 m, 3.1 s (park K 2).
- **No flip by accident:** no flip in the first `FLIP_MIN_AIR` 0.12 s of an air (a curb, a 5 cm drop), and a stick held when the board spawns must be let go first. CI bug (2026-12-07): test boards spawn a few cm up with push held; on the CI CPU they front-flipped in that drop and rode BACKWARDS (32 checks failed; local runs passed). Test `spawn_drop` reproduces it (fails without the fix).
- Measured (k=1 kicker): back flip and front flip land clean (1.33 s air); a half flip bails; push held off the kicker = no flip. A fast fall pressed on the way down now cuts a flat ollie 1.08 -> 0.93 s (held from the ground: 0.40 s).

## The park (`scripts/skate/skate_park.gd`, `SkatePark`)
The layout below is the 1x layout. The game builds it at K = 2 (pass 6): multiply positions by 2.
CSG shapes with collision; each ramp = a 2D side profile pushed out sideways (`_ramp`, `_kicker`, `_quarter`).
Start (0, 0, 0) facing north (-Z). Kicker (z -20), small kicker (x 12, z -60), GAP (x -14: launch ramp 1.6 m, 4 m gap, landing deck + down ramp), BANK / funbox (x -35), HALF PIPE (x 30, runs along X), quarter pipes at both ends (z -110, z +20). Quarter pipes: radius 3.4 m, 86 deg at the top.

## Tests: `bash tools/run_tests.sh skate` (175 checks, ~12 s, in the CI gate)
Track pass adds (track lanes each on their own physics layer): HIGH ROAD reached + stays on the road; LOW ROAD passes DOOR 2 riding with the spin; the hub = DOOR SLAM; the pad crests the SKY DECK; no hops on any track ride without ollies; RUSH makes later 180s faster; CATCH saves a 90-degree landing, a 0.35 s early tap does not; a bail keeps half the RUSH. Jitter audit: 8 seeds, 121 / 121 each (before the no-hop check).
Pass 6 adds: a full charge dashes to DASH_HI; a brake tap does not dash; the dash at k=2 is x1.41; SCALE TWINS (flat ollie, kicker, quarter pipe at k=2): height x2 and air x1.41 (+-12 %), clean landing. Jitter audit: 8 seeds, 108 / 108 each.
Pass 5 adds: a soft brake in the air does not fast fall; a full-rail grind exit lands rank A or better. Margin audit: `godot --headless --path . res://tests/skate_test.tscn -- --fresh --skjitter=SEED`.
Arc pass adds: hang set by take-off speed, FAST FALL shortens the air and lands clean, the same ollie hangs longer at 12 m/s than at 3 m/s.
Pass 4 adds: PERFECT lip pop (and higher than a late pop), rank A+ or better + the exit speed floor, FLOW fill, a too-early release = plain ollie, a coyote pop is a timed LATE pop, flat ollie ranks C / B, SKETCHY = C, an X rank sample, push tiers + 9 m/s at 1 s, boost reaches BOOST_SPEED and costs BOOST_COST, no boost under the cost, grinds fill FLOW, a bail halves FLOW.
Pass 3 adds: 50-50 rides the flat rail and banks a score, no balance = bail, BOARDSLIDE, ollie off mid-grind, combo LOST on a bail, boost pad + kink rail, curve rail (> 150 deg), ledge, kicker onto the high rail, mega ramp (air, gap, clean, height), big pipe (vert airs on both walls, 2.5 m over the lip), spine transfer, kicker 360 score. Lanes now sit round the origin (lanes 2 km out caught more mesh seams).
Every case runs in its own copy of the park, all at once, on real physics ticks (`tests/skate_test.gd`). Lanes sit on a grid 200 m apart (lanes 4 km out lost float precision in the ramp collision). Pass 2 adds: timed vs wrong pump, late pop, buffered pop, SKETCHY / PERFECT grades, air line control, spin not spoiled by line control, render interpolation, and a twin lane (position independence). Pass 1 cases: flat ollie height (1.1 .. 2.6 m) + clean land, push top speed, kicker air > 0.5 s + clean, the gap is cleared onto the landing ramp, the quarter pipe gives a vert air > 0.5 m over the lip and rides back out fakie, the half pipe swings 3+ times with no input and no bail, a held 180 lands fakie and counts 180, a 90 deg sideways landing bails and stands up, a 1 s carve turns 90-180 deg and keeps the speed.

Measured (2026-12-05): flat ollie 1.8 m / 1.1 s air. Kicker at 12 m/s: 1.0 s air. Quarter pipe at 14 m/s: 1.7 m over the lip, 1.3 s air.

## Trick camera fix (2026-12-09)
T (2026-12-09): "fix the trick cam"
- The HIGH SHOT (SET ARC airs: lines, THE CANNON) now sits `HIGH_UP` 2 m x sk over and `HIGH_BACK` 3.2 m x sk behind the rider, and looks `HIGH_LOOK` 0.12 s ahead: the rider stays near the frame centre. Before: 6 m up and 0.6 s ahead, so the rider fell off the bottom edge on a 22 m drop.
- `TRICK_FOV` 62 deg: a trick air (pull or high) closes the FOV to it; the ground speed rig (up to 100 deg) comes back at the hand-back.

## Wall glance + camera clear (2026-12-09)
T (2026-12-09): a phone video (34 s, iPhone, upright), no words.
- WALL GLANCE: a barricade hit slides you along it (nose turned along it, a small push off). Scrapes keep speed; a head-on hit keeps 55 %. A head-on hit goes the course way (`fwd_hint`). Knobs: `WALL_KEEP` 0.9, `WALL_KEEP_MIN` 0.55, `WALL_HIT` 2, `WALL_PUSH` 1.5, `WALL_NOSE_COS` 0.5.
- CAMERA CLEAR: the camera sees through the invisible barricade walls; a solid thing closer than 2 m to the rider lifts the camera.
- Demo: `--skdemo=wall`.

## Rider cut-out (T 2026-12-09)
T: "I don't really trust you to not make her scary can you just cut out the image"
- T's character render, background removed: `art/skate/rider_cutout.png`. A billboard on the deck (`SkateBoard.RIDER_TEX`, `RIDER_CUTOUT`, `RIDER_H` 1.75 m). The capsule + visor stay built and hidden.
- Limit: one front view. It always faces the camera, so the rider never shows her back or a spin; the deck still spins.

## Rider 3D model (T 2026-12-09)
T: "Use forma 3d to try to replicate my image as closely as possible even using it as a texture to make sure it's an exact match"
- `art/skate/rider3d/rider.obj` (Forma, fitted to the cut-out's outline; built by `tools/forma/rider/`, `docs/forma-experiment.md`). Front faces = T's picture, side / back = T's Meshy views (unshaded, nearest). DESIGN DETAILS from T's sheet (T 2026-12-09 "Fix design details"): drill-curl hair, purple socks + bare feet, a skull belt buckle: flat-shaded paint + pixel decals, not projected.
- `SkateBoard.RIDER_MODEL` / `RIDER_MESH` / `RIDER_MESH_TEX`: on the deck, facing the nose, turning with the board. Off = the cut-out billboard (`RIDER_CUTOUT`), then the capsule.
- 2026-12-09: painted from 4 views: front = T's render, right / back / left = T's Meshy viewer recording (`art/skate/rider_views/`, `tools/forma/rider/cut_views.py`). One unshaded atlas.


## Phone lap fixes (T 2026-12-10)
T: "Fix above bug and add a long wall here", "Also the tricks always shoots me to left into the wall there", "Remember Ramps and set changes should have scripted not free jumps".
- Walls on every road edge (a cut bank is not a wall). SET CHANGES = pop lines at each level change + mid-air capture (`_capture_line`). `air_carve` false on THE CIRCUIT. A bail gets up facing `fwd_hint`. The free-air camera aims at the rider.

## BOOST gauge + drift spike (T 2026-12-10)
T: "Lastly make it so boosting doesn't drain flow only boost gauge", "And drift boost should be a faster top speed with a sharp short decline".
- `boost_gauge` fills like FLOW; boosts spend only it (HUD bar BOOST). `DRIFT_ADD` 9 / 15; after the push a fall to cruise in `DRIFT_FALL_T` 0.5 s.

## FLOW = base speed (T 2026-12-10)
T: "Flow increase your base speed as you do tricks boost is a additive boost you use with the button".
- `speed_k = flow_speed(flow)` (x1 .. x1.2). Tricks fill FLOW; a bail empties it. RUSH = score + spin speed only. BOOST = the button, spends `boost_gauge` (BITs fill it).

## RUSH -> BOOST, FLOW lasting (T 2026-12-10)
T: "Dude you're not getting it boost and flow are different. Change RUSH to BOOST the BOOST only takes from the BOOST meter FLOW is a permanent boost for good performance. Fast racers need both".
- Two meters, two jobs. FLOW = a LASTING cruise raise (x1 .. x1.2), filled by tricks, never spent, no drain; a bail keeps `FLOW_BAIL_KEEP` 0.5. BOOST = the button's fuel (`boost_gauge`), filled by tricks + BITs, spent only by a boost; "BOOST FULL!" when full.
- RUSH is removed. Its HUD slot is the BOOST bar. `trick_k` stays x1 (no faster spins from a trick chain any more).

## Runs: less rail magnet, out of bounds, laps + ghost, run data (T 2026-12-14)
T: "rails magnet pulling, out of bounds and add a ghost function that you could tap the data from", "should show device played on", "not to player to backend".
- Rails: `GRIND_SNAP` 0.9 m; the air pull 1.5 m / 6 per s, only after a pop (`air_popped`). `air_carve` false by default: a spin never bends the line on any map (the strong magnet had hidden that bent line).
- Out of bounds, laps, the ghost and the run data: `SkateRun`, `docs/skate-runs.md`. Server: `tools/run_server/`.

## Contact magnet + rail entry lanes (T 2026-12-14)
T (2026-12-14): "The magnet needs to be like 0.01 meters and very weak not pull you from across the track and throw you into a wall, improve track".
- The grind reach is CONTACT: the deck's reach across the line + 0.01 m (`GRIND_SNAP`), never x the world scale. The air nudge is the same reach at 2 / s. A catch from above stays 1.6 m.
- THE CIRCUIT: rails are hit BY DESIGN: a painted ENTRY LANE before each rail; a pop in it = a set line onto the rail (`SkateCircuit.RAIL_ENTRY`, `SkateBoard.in_lane`). Knobs: zone 16 .. 2 m before the rail, half width 1.6 m, landing 5 m into the rail, apex 1.2 m over it.

## Rail side exits never fly into a wall (T 2026-12-14)
T (2026-12-14): "look for similar bugs" (after "The magnet needs to be like 0.01 meters and very weak not pull you from across the track and throw you into a wall").
- A side exit drifts sideways only as far as the ROOM to the nearest wall (`_side_room`, less `HOP_SIDE_MARGIN` 2 m); then it flies straight (`_side_left`). Under `HOP_SIDE_MIN` 1.5 m of room the hop stays in line. `--sksidehop` records it.

## Drift button + air road follow (T 2026-12-14)
T (2026-12-14): "I want a drift button and continue improvements".
- DRIFT = hold the DRIFT button (Q / Ctrl; phone: left of OLLIE) + steer past 0.3. Let go = DRIFT BOOST. Brake + turn still drifts (`BRAKE_DRIFT`).
- A free air on a track bends with the road at up to 1.3 rad/s (`road_follow`, `AIR_FOLLOW_*`), so a drift-turn ollie lands on the bend. Set arcs, lines, rail hops and side exits are never bent.

## Swarm round: rider trim, park + bean lanes, SADDLE line, lane cues (T 2026-12-14)
T (2026-12-14): "Swarm it" (continue improvements).
- Park + bean rails all have entry lanes (pop in the paint = onto the rail). The park HIGH RAIL + kicker moved 10 m north; the bean LOW RAIL moved to the inside.
- THE SADDLE pop is a set line that lands before hoop 1. Circuit lanes have chevrons + a RAIL board.
- A pop line's end clears the no-land window (`_no_snap`).
- The rider is 2,200 tris; the curls read apart from behind.

## The rig and the poses (T 2026-12-14)

- **FORWARD LOCK** (`SkateBoard.FORWARD_LOCK`, `_turn_round`): a tail-first landing turns the board round at once; no fakie. Lore: BEAM STREAM PORTS (cyan, both deck ends) let the board ride either way.
- **THE RIG** (`SkateRig`, `scripts/skate/skate_rig.gd`): 19 bones, rigid skin from `art/skate/rider3d/rider_rig.json` (`vertex_joint`), or a region rule (99.8 % match). The web export ships `rider.obj` + the json.
- **9 POSES** (visual only, 0.12 s blend): REST (the model), RIDE (SIDEWAYS stance, `STANCE_YAW` -100, soft crouch), POP (deep crouch), JUMP (a plain air), LAND (a 0.3 s absorb after a 0.25 s+ air), BOARD HUG (flip), LOOK SPIN (spin > 90 deg, head to the camera), ONE-HAND HANDSTAND (a line air, hands off), LAY / BACK LAY (a grind > 1 s; grinds take turns). Debug: `--skpose=NAME`, `--skposecam=YAW[,PITCH,DIST]`, `--skrigdbg`, `--skdemo=poses`.
- **Model polish + front fix** (2 workers): fists + thumbs, bare feet, tapered socks; the shoulder box, hip flap and briefs wedge T circled are gone (the torso loft rings now have left / right half-widths and end at the crotch). 2,476 tris.
- Tests: skate 340 (9 poses, sideways feet, crouch order, both lays, jump + land). All 10 suites pass; 8 jitter seeds pass.

## Trick cap + ramp crash (T 2026-12-15)
> T: "If you jump into a ramp you should not bounce up again, you should crash, make normal jumps limited to 1 trick 2 if fully charged, ramps stay as is"

- **TRICK CAP** (`SkateBoard.TRICKS_NORMAL` 1, `TRICKS_FULL` 2, `TRICK_UNIT` = one full turn of spin + flip together, `CHARGE_FULL_AT` 0.95): a FREE air (a road ollie, a drop, a roll-off) stops new spin / flip input at the cap (`capped()`); the autocorrect can still land it. RAMP airs have no cap: a lip pop, a launch / set line, a vert air, a rail hop, or a take-off from a face steeper than `RAMP_AIR_DEG` 14.
- **RAMP CRASH** (`into_ramp()`, `RAMP_CRASH_DEG` 15, `RAMP_CRASH_INTO` 0.5): a free air that comes down head on into a face that rises ahead BAILS (`info.ramp_crash`); no bounce back up. Down-slopes, roads (max 11.6 deg on THE CIRCUIT), set lines and vert airs never crash.
- Tests: `cap_drop` (1 trick = 360), `cap_drop2` (2 tricks), the kicker roll-off is a ramp air, `ramp_crash` (bails), unit checks on `capped()` / `into_ramp()`.
