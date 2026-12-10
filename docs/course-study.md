# Course study + THE CIRCUIT (skate test map)

T (2026-12-09): "look at metal cities layout and create a mock version using shapes"
T (2026-12-09, after Claude declined a copy of one course and offered a study): "if youre gonna do that study multiple courses and create one test map"

Rule (T): "do not copy code only study and apply I want it to be my own game". So: no course is traced. The study reads SHAPES and TIMINGS across 6 courses. THE CIRCUIT is our own layout that applies the patterns.

## Source
- One race video: an SGDQ 2016 story-mode run (PC, 720p60, 17 min, archive.org). It holds 6 race courses, 3 laps each.
- Read: contact sheets every 4 s (the whole run), lap-1 sheets every 2 s per course (the game view + the minimap), and the 6 MINIMAPS cleaned with a 30th-percentile stack of the lap frames (the outline stays, the moving background drops out).
- Sheets live in the scratchpad (`ref/cs/`), not in the repo (not our art).
- Course names are not used here. Each course has a letter and a one-word look.

## Per course (shape only)
| Course | Look | Lap (s, laps 1/2/3) | Minimap shape | Seen in lap 1 |
|---|---|---|---|---|
| A | city | ~41 each | LONG + THIN: a 4:1 out-and-back, 2 tight ends; thin PARALLEL lines beside the main road; one wide bulge mid-way | a trick ramp 4 s in; a tube tunnel; a signed U-turn; a ramp over a drop; a rail run; "FINAL LAP" banner |
| B | forest, falls | 57 / 50 / 47 | a BOW: one straight leg + one wavy outer arc; a hairpin at one end, a 180 at the other; the road WIDTH changes a lot | water sections; a fly-hoop chain (LINK 1, 2); a cave tunnel; trick airs in 2 clusters |
| C | factory | 43 / 41 / 44 | a MAZE of right angles; the road crosses over itself | 90-degree corners in a row; a tunnel; rails; a signed U-turn; fire; a jump |
| D | night jungle | 43 / 47 / 47 | a big ROUND ROOM (open area) + a spiral + S-curves; one piece not joined (a drop) | fly-hoop chain (LINK 1 to 3); big vertical drops; a signed turn |
| E | desert, ruins | ~49 each | PIECES with GAPS: a long straight with a T top, then round ROOMS on a line, then a J hook | open sand; a dark interior; airs at the room exits; 2 signed turns |
| F | sky, storm | ~53 each | PIECES with GAPS + a self-crossing V; wiggles | long drops between pieces; flight sections; a long straight |

## Patterns (in 3 or more of the 6)
| # | Pattern | Courses | Our rule |
|---|---|---|---|
| P1 | LONG + THIN: out-and-back, not a circle | A, B, E (C, F partly) | 3:1 or longer. The two legs sit far apart. |
| P2 | ROOMS: the road widens into a room, then narrows | A, B, D, E | 1 room a lap, ~2.5 x the road width, 60-100 m long. A room = a choice. |
| P3 | SPLIT LANES / a PARALLEL line that rejoins | A, B, C | inside a room, or a rail beside a long straight. Rejoin within ~1/4 lap. |
| P4 | SIGNED hard turns: 1-2 a lap | A, C, D, E, F | 1 hairpin a lap under `SkateCourse.TURN_R` (a sign + chevrons). Every other bend stays open (no sign). |
| P5 | The road CROSSES over itself | C, F (+ D, E stacked pieces) | 1 bridge over an earlier part. |
| P6 | DROPS / GAPS (the map line breaks) | D, E, F | 1 ledge a lap with a set arc on a pop. |
| P7 | A TECHNICAL BLOCK of tight corners | C (+ B wiggles, F wiggles) | 4 right angles in a row, open radius (a flow test, not a brake test). |
| rhythm | an air every ~10-15 s; 1 tunnel a lap (A, B, C); a trick ramp in the first ~5 s; laps 41-57 s | all | trick spots ~300-400 m apart at cruise; 1 calm tube; 1 early kit |

## THE CIRCUIT (built; REPLACED by THE LANDFORM below)
`SkateCircuit` (`scripts/skate/skate_circuit.gd`, extends `SkateTrack`: it reuses the road sweep, kerbs, materials, cubes). Open it: `--skcircuit`, `?skate&circuit` on the web, key T (park > bean > circuit), demo `--skdemo=circuit` (one lap on AUTO), `--skcircuit --skview=top` (the whole map from above).

- **PLAN** = a turtle: straights, arcs (radius + degrees), "straight until x / z", heights at piece ends (smoothstep), named MARKS. 1 m points. The lap is ONE open polyline: it starts on the ground UNDER THE LEDGE and ends at THE LEDGE, so the whole road is one slab (no seams).
- Order (lap 1718 m; 55 s at the 31 m/s cruise (2026-12-09), ~46 s at TRICK SPEED x1.2):
  1. START (a gate) - 140 m straight, UNDER THE BRIDGE (P5).
  2. THE PLAZA (P2 + P3): 44 m wide for 80 m. Left lane: PLAZA RAIL. Right lane: 2 kickers.
  3. THE S: 2 open 45-degree bends (R 60).
  4. THE BLOCKS (P7): 4 right angles (R 30, open: no sign).
  5. THE HAIRPIN (P4): 180 degrees at R 26 = the one signed turn.
  6. THE KICK: a reward kicker on the hairpin exit.
  7. THE CLIMB: 12 m up over 120 m, CLIMB RAIL on the right (P3).
  8. THE TUBE: 100 m tunnel, high and calm (the rest before the drop).
  9. THE BRIDGE: a right turn, then straight over the START straight (P5).
  10. THE LEDGE (P6): the bridge ends 12 m up. Roll off = a 1.6 s drop. Pop at the lip = a set arc (`DROP_VY` 14, 26-30 m/s along) = 2.6 s, lands ~100 m on.
  11. THE DROP road, SOUTH RUN (a kicker), 3 open left turns (R 40) back to START.
- Bit arcs: 5 (START, PLAZA, THE S, THE TUBE, SOUTH RUN). Section banners: 6.
- Autopilot: `SkateCircuit.steer_seq` keeps a PROGRESS index (the bridge sits over START: a whole-route search grabbed the road 12 m away) and never looks across the ledge jump (it aimed back under the ledge and swerved off the lip).

## ENHANCE: more to do (2026-12-09; REPLACED by THE LANDFORM below)
T (2026-12-09): "Enhance the course" (picked: "More to do")
- Audit of the demo lap first: 4 airs in 58 s; from the plaza air to THE KICK (~17 s) and on the way back to START (~13 s) there was nothing to do. The study's rhythm: an air every ~10-15 s.
- **S RAIL** (`RAILS`): a curved rail on the left of THE S (S +6 .. +92 m). Ollie onto it after the plaza air: a ~66 m grind at rail speed. `S_OUT` 70 m of straight after THE S: the rail exit at 34 m/s flies ~50 m (with 0 m it landed in the first block corner).
- **SOUTH PIPE** (`SOUTH_WALL`): SOUTH RUN is a half-pipe channel (a quarter-pipe on each edge, 90 m) with SOUTH RAIL inside: a lane choice (the rail, the walls, or the middle). One wall alone failed: a board that rode it came down at speed, crossed the road and flew off the far side.
- **THE HUMP** (`HUMP_H` 1.2 m, `HUMP_L` 80 m, a crest gate `HUMP_FLY` 36 m/s, `HUMP_VY` 2, `HUMP_VY_MAX` 8): a smooth hump on the START straight. At cruise (31 m/s) it is ridden. A BOOST over it = one small air. The climb is CAPPED: a boost chain at 53 m/s threw the first demo 79 m up (new crest key `vy_max`). At the boost cap (55 m/s) the air peaks ~6 m and can clear the plaza kicker (a boost or the kicker: a choice). On the 80 m back straight a boost air flew past its end, so it moved to the 140 m START straight.
- New lap (1859 m, 59.6 s at cruise): THE HUMP 0.3 s (boost only) - plaza air 4.8 s - S RAIL 9-12 s - THE BLOCKS + THE HAIRPIN (carve) - THE KICK 25.8 s + CLIMB RAIL - THE TUBE 30-40 s (calm) - THE LEDGE 43 s - SOUTH PIPE + rail 48-52 s - START. Longest gaps: 13 s (the carve block, the calm tube).
- The demo lap uses all of it: the S RAIL grind, both pipe walls, and a boost over THE HUMP on lap 2.
- Tests: SHARED circuit lanes (`"share"`: a 2nd board on an earlier lane's map and physics layer, on a far part of the lap; the 32 layers were nearly full). S RAIL grind 50 m+; a pipe-wall air, back on the road; THE HUMP ridden at cruise, one clean air on a boost, a small air at the boost cap; the hump crest holds the road at CHAIN_MAX.

## THE LANDFORM: the circuit rebuilt on a solid (2026-12-09)
T (2026-12-09): "I think elevation changes is what's bothering me we need way more. Structure the stage cut out of a cut and oval put together instead and then use that elevated cut shape as a guide for the stage design following riders rules as well. I think this is a good scheme" (picked: "3D landform"; map: "Integegrate/slash" = rebuild THE CIRCUIT)
- **The shape**: ONE solid = a CUBE (THE BLOCK, `CUBE_C` / `CUBE_HALF`, a 24 m roof, faces `CUBE_RUN` 10 m) fused with an OVAL DOME (`DOME_C` / `DOME_R`, `DOME_H` 32 m). land = max(cube, dome). The road is CARVED into it.
- **The carve** (`SkateCircuit.land()`, a 2 m heightmap, ~0.2 s): per road piece, a CUT where the land is higher (a curved foot `CUT_A`, then slope `CUT_K` 1.6) and a FILL where the land is a little lower (`FILL_K` 1, up to `FILL_MAX` 8 m; higher = a bridge with pillars). The lower road wins where two cuts meet. Collision = `HeightMapShape3D`.
- **The lap** (2114 m, 67.8 s at cruise, a figure 8): THE DROP (22 m off the dome's edge) > THE BLOCKS > THE KICK > THE RISE (a 6 m crest) > THE TRENCH (a sunken half-pipe at -4 m, cut through the dome, walls + TRENCH RAIL) > START > THE CLIMB (a cut up the cube, 0 > 24 m, CLIMB RAIL) > THE PLAZA (on the roof: kickers + 2 rails) > THE HAIRPIN > THE ROOF (crosses the top of THE CLIMB at grade) > THE SADDLE (24 > 18 m, a bridge 22 m over THE TRENCH) > THE DOME (31 m, DOME RAIL over the top) > THE LEDGE.
- **Elevation**: height -4 .. 31 m (was 0 .. 12). Climb a lap 47 m (was 13). 6 height legs + THE DROP. Deepest cut 27.6 m.
- **Riders rules kept**: every crest holds v2/R < g at CHAIN_MAX (worst 15.1 vs 16); roads that overlap are level (THE ROOF over THE CLIMB) or 12 m+ apart (THE SADDLE over THE TRENCH); 120 m straight after each kicker; ONE signed turn (THE HAIRPIN); the ledge drop comes right after the highest point.
- **Cut**: THE S + S RAIL, THE TUBE, THE BRIDGE, SOUTH PIPE + SOUTH RAIL, THE HUMP. Their kit moved: the pipe walls -> THE TRENCH, the boost-only crest -> THE RISE (+ a gate on THE DOME), the long rail -> DOME RAIL.
- **Found while building**: a 32 cm step where THE ROOF crossed a climb that still rose (the climb's flat top now runs to x 25); a pipe-wall air landed behind the wall in a gap (the land behind the walls is filled to the wall top); the autopilot weave steered off the saddle bridge (it now checks height).

## MEASURED NOTES: what fills a lap (2026-12-09)
T (2026-12-09): "Does riders have this many stretches of straight forward areas? I feel like you're not even really taking notes"
- **T was right.** The first study recorded map SHAPES and a list of events. It never measured how long a plain stretch lasts, or what sits on a straight. The air rhythm ("an air every 10-15 s") was then used as if airs were the only events. That is how THE LANDFORM got 74 % straight road with long empty stretches.
- **Method (this pass):** every 2 s tile of lap 1 of all 6 courses (the existing lap sheets, 21-29 tiles each). Each tile is logged as ROAD (straight / bend / hard turn) + THING (anything the rider must read or can use). A tile with a plain road and nothing on it = EMPTY.
- A frame-shift yaw measure on the video was tried first and dropped: its match quality was 0.08 (motion blur, trick airs), and a U-turn read as ~1/3 of its real angle. The tile log is the measure used.

### The 2 s logs (shape words only)
| Course | Lap 1 (2 s tiles) |
|---|---|
| A (long + thin) | start - straight + rails - TRICK AIR (4 s) - straight + FLOOR SPEED PADS - straight + sign - air landing, level-up - wide straight + rails - boost - HOOP ahead - SPEED PADS - TUBE - wide boost zone - TRICK AIR - rail, bend - U-TURN SIGN + pads - straight - wide + pads - air over a gap - TRICK AIR in a pipe - landing pad - finish |
| B (bow, water) | start - bend + ring - HOOP - TRICK AIR (6 s) - SPEED PADS - TRICK AIR off a ramp - air rank - (crash + pause, 8 s, runner error) - wall bank - WATER turn - water + TURN ARROWS - splash - rapids - open ROOM - water boost - grass bend - straight + item - grass bank - TUBE - dark CAVE - cave exit - TRICK AIR off a fall - air rank - water + TURN SIGN - frame TUBE - lap 2 |
| C (right angles) | start - pads + bend - TRICK AIR (4 s) - TUBE + pad - FLOOR ARROWS - RAIL - arrows - bend + pad - TRICK AIR - red TUBE - long DROP in the dark - HOOP + dash - TUBE mouth, turning - HOOP CHAIN 2 - grating straight - turn - turn + arrows - hazard, slow - RAIL - turn - U-TURN SIGN - finish |
| D (round room, spirals) | start - TUBE - bend + ramp - TRICK AIR (6 s) - DROP in the dark - U-TURN SIGN + ring - bend - wide straight + boost - HOOP - HOOP CHAIN 2 - TUBE - item - ROLLER bridge + TURN ARROWS - same, side arrows - curved tube - wall + arrow - HOOP - HOOP CHAIN 3 - grating straight - BIG DROP AIR (6 s long) - same - same - finish |
| E (pieces, rooms) | start - OPEN SAND (empty) - sand + boost + arch - sand straight, pillars (empty) - cave + ARROWS - TRICK AIR (10 s) - ruins + wire - sand + rings - dune (empty) - dark interior, item - TRICK AIR off a ramp - air rank - dark + ring line - glow corridor + HOOP - gate - DROP AIR in a big room - torch corridor - ARROWS - U-TURN SIGN - straight + chevrons - STAIRS - crash - light gate - arena - lap 2 |
| F (sky pieces) | start - boost straight - tile straight - TRICK AIR (6 s) - air rank, TUBE - DROP air - RAILS (2) - straight + pads (empty-ish) - TUBE WALL RIDE - open + rails - speed sign, boost - tower - WIND TUNNEL - FLIGHT (8 s, 4 tiles) - flight HOOPS - flight - flight down - straight + gates - RAIL GRIND - rail grind - straight + HOOP - bend + HOOP - TRICK AIR - straight (empty) - U-TURN SIGN - finish |

### What the logs say
| Measure | Riders (6 courses) | THE LANDFORM (ours) |
|---|---|---|
| Plain road with NOTHING on it | 0-3 tiles a lap; longest ~4-6 s (E's open sand, B's grass) | up to ~10 s (THE ROOF, THE TRENCH run-in, THE RISE run-out) |
| Straight road | A and E: mostly straight. B, C, D: bend in most tiles. F: mixed | 74 % straight; longest straights 16.3, 9.2, 8.6, 7.0 s |
| A straight is ... | SHORT in time and FULL: floor speed pads, rails beside it, a hoop, a tube, a gap, arrows | long and bare: one rail or one crest per 150-300 m |
| First trick air from the start | 4-10 s (A 4, C 4, B 6, D 6, F 6, E 10) | ~11 s (THE PLAZA kicker) |
| Trick airs a lap | 3-4, + 1-2 DROPS | 4 (plaza, ledge, KICK, RISE on a boost) |
| TUBES (enclosed road) | every course, 1-3 a lap | 0 (THE TUBE was cut) |
| FLOOR SPEED PADS | A, B, C, D, E, F | 0 on the circuit |
| HOOP chains | C, D, F (2-3 linked) | 0 |
| TURN ARROWS / chevron walls on bends | all 6 | chevrons on THE HAIRPIN only |
| Signed U-turn | 1 a lap, all 6 | 1 (THE HAIRPIN) |
| Other | water (B), a wall-ride tube (F), flight (F), stairs (E), crash hazards (C, E) | pipe walls (THE TRENCH) |

### New rules (replace the loose "air every 10-15 s")
- **R1 THE 4 SECOND RULE:** no plain stretch over ~4 s (~125 m at cruise). Every straight carries a thing: speed pads, a rail beside it, a hoop, a gap, a tube.
- **R2 STRAIGHT SHARE:** a "long + thin" course may be mostly straight only if R1 holds. A mixed course: ~50 % straight, bends between.
- **R3 FIRST AIR at 4-6 s** from the start.
- **R4 A TUBE a lap** (at least one enclosed stretch).
- **R5 SPEED PADS** on the floor of straights: they are the most common thing in all 6 logs.
- **R6 ARROWS ON EVERY BEND** that needs a read (not only the signed U-turn).

## THE R1-R6 REBUILD (2026-12-09)
T (2026-12-09): "yes rebuild it" (after the MEASURED NOTES; T before that: "Does riders have this many stretches of straight forward areas? I feel like you're not even really taking notes")
- **Result**: straight 74 % -> 53 %; longest plain stretch ~10 s -> 76 m (2.4 s, limit `PLAIN_MAX` 125 m); first air from the gate 4.6 s (from a standstill); 13 bends with chevron boards; lap 68 s (unchanged).
- **R2 WIGGLES** (a new plan piece `"wig": deg`: bends +w, -2w, +w with ONE smoothstep height; heading AND line come back, so the crossings stay put): THE TRENCH's way out (20 deg, R 50), THE CLIMB (16 deg, R 157), THE SADDLE (24 deg, R 54, the hoop line), THE DOME climb (10 deg, R 179; 16 deg + a hoop burst threw the demo off the dome at 54 m/s).
- **R3 START** moved to the dome top (`START_PAST` 12 m past it: on the flat top a board at rest drifted back and turned round). The ledge pop comes ~5 s after the go. The old start is THE BASE.
- **R4 THE TUBE** (`TUBE`): 110 m roofed on the cube's top (THE ROOF), with pads inside.
- **R5 SPEED PADS** (`PADS`, `PAD_ADD` 6.9 m/s = 4 x sqrt K): ADD pads (`SkateBoard._burst`, once per entry, `pad_hit`). 5 strips: after THE RISE's crest (before it they fed a 50 / 50 crest air at cruise), THE TRENCH run-in, 2 on THE CLIMB, 1 in THE TUBE.
- **HOOP CHAIN** (`HOOPS`, `HOOP_R` 3.5): 3 rings on THE SADDLE's wiggle, 3 m to the inside of each bend. In order = LINK 1, 2, 3 (`SkateBoard.hoop_passed`); the 3rd = the LINK burst. A chain = ONE boost (`HOOP_ADD` 1 + 1 + (1 + `HOOP_CHAIN_ADD` 5)) x sqrt K. The centre line misses them: a line to read.
- **R6 ARROWS** (`ARROW_R` 60, `SkateCircuit.bends()`): chevron boards on the outside of every bend at R 60 or tighter (THE HAIRPIN keeps its sign + boards).
- `SkateCircuit.things()` + `plain_gaps()` = the R1 count (what covers each metre of the lap). A test fails if a stretch goes over `PLAIN_MAX`.

## SCRIPTED RAMPS, DRIFT TURNS, THE BORE, BARRICADES (2026-12-09)
T (2026-12-09): "im pretty sure the ramps in riders are scripted lines, please follow this for ramps but free jumps still are in place, add more detail to map, make turns match drift closer even if it adjusts road, make wall barricades in open sections, decorate the interior sections and make and underground section"
- **SCRIPTED RAMP LINES** (`SkateBoard.LINE_*`, launch zone key `"line"`): every RAMP on the circuit (both kickers, THE LEDGE) puts the board on an AUTHORED line from the lip to a SET landing spot on the road centre (+ the take-off's side offset, max `side_max`). A pop = the high line, a roll-off = the low line (`KICK_LINE` [85 m, 16 m, 45 m, 5 m], `DROP_LINE` [90, 6, 60, 1]: land m past the lip, apex m over the higher end). The board is PLACED on the line each tick (never pushed off it); its time comes from the apex (`LINE_T_K` 1.15 x a fall from the apex), the apex slows (`LINE_WARP` 0.3); at the end the speed you came in with is kept for the landing. Tricks spin and flip on the line; the stick never steers it. Free ollies, crest airs and wall airs stay physics. The camera and the autocorrect read the exact time left (`line_left()`).
- **DRIFT-MATCHED TURNS** (`DRIFT_R` 23 m): every TURN piece (the 4 BLOCKS 90s, THE RISE / TRENCH / BASE / CLIMB 90s, THE HAIRPIN) has the radius a drift holds at cruise with the stick CENTRED (31.2 m/s / `DRIFT_RATE` 1.3 = 24 m, less ~1 m for the drift's drag). A 90 = ~1.2 s = a DRIFT BOOST; THE HAIRPIN ~2.3 s = MAX. The road moved: the lap is 2013 m (was 2117); `BASE_RUN` 61 m keeps THE CLIMB on the cube's face. The turn SIGN now marks only turns of 135 deg+ (`SkateCourse.TURN_MIN_DEG`: a 90 at the drift radius is read by the drift). `SkateCircuit.turns()` + `drift_input()` = the drift autopilot (demo + tests).
- **THE BORE** (`BORE` RISE 245 -> TRENCH 60, 95 m, `BORE_H` 9): the road dives under the dome's east flank. The heightmap stays CUT; a LID (the natural land, a berm where the cover is under `BORE_H` + 1.5: the outside of the turn) sits on top with its own collision; walls + a ceiling inside; a hazard portal face at each end. It holds THE TRENCH's drift turn and a pad. It starts 20 m past the furthest capped crest-air landing.
- **BARRICADES** (`BAR_H` 2, `BAR_T` 1, blocks of `BAR_STEP` 4 m): a wall on EVERY road edge (since 2026-12-10, T: "add a long wall here": a cut bank is not a wall, trick airs flew into it); none in THE TUBE / THE BORE / the pipe walls, none where another road meets at grade (THE ROOF over THE CLIMB's top). 612 blocks: one concave collision shape + one MultiMesh. The chevron boards moved up over them.
- **DETAIL**: a lamp post every 24 m on the barricades (sides alternate), a gantry with the section name (pixel font) 30 m before each section, 240 monoliths on the land (tall slabs on the ground, vents on the cube, stacks on the dome; seeded, 24 m+ from any road). INTERIORS (THE TUBE + THE BORE): a cyan light strip on each wall, a ceiling lamp every 8 m, a striped rib every 16 m. All MultiMesh: a few draw calls.

## Knobs
- **LATE FIXES (from the demo lap, 2026-12-09):**
  - **THE RISE crest air is a ROLL line now** (`CREST_LINE` [70 m, 2.5 m], line key `keep_speed`). The capped physics arc floated 3.4 s at 50 m/s and landed in THE BORE's portal. A crest line keeps the entry speed (its time = distance / speed), has no apex slow-down (it dipped 48 m/s to 34 at the top), and adds the drop it flies over back as speed. An ollie on the crest stays a free jump (no pop line).
  - **The gate on THE DOME is gone.** A 46 m/s air off it flew over THE LEDGE and landed 13 m off the road below.
  - **DOME RAIL moved to the right** (+5.5 m). The third hoop sits at +3, so a rider can reach the rail from the hoop line.
  - **Barricade collision** is a tall invisible wall (`BAR_COL_H` 40 m): a crest air came to rest on a 6 m one. It stops 2 m under any road above it. Each block spans its two EDGE points: centre-line chords left 0.9 m gaps on the outside of the drift turns, and a board went through one.
  - **The demo autopilot** looks further ahead at speed (`speed x 0.4` points, 10 to 24). It tries DOME RAIL only under 45 m/s, and only once it is lined up within 1.5 m.

Ramps / turns / bore / walls: `KICK_LINE`, `DROP_LINE` (+ `SkateBoard.LINE_WARP` 0.3, `LINE_T_K` 1.15, `LINE_END` 0.25), `DRIFT_R` 23, `BASE_RUN` 61, `BORE` + `BORE_H` 9, `BAR_H` 2 + `BAR_T` 1 + `BAR_STEP` 4 + `BAR_BANK` 3 + `BAR_COL_H` 40, `CREST_LINE` [70, 2.5], `LAMP_EVERY` 6, `PROP_N` 240 + `PROP_CLEAR` 24.
R1-R6: `PLAIN_MAX` 125, `PADS` + `PAD_ADD` 6.9 + `PAD_W` 9, `TUBE` + `TUBE_H` 9, `HOOPS` + `HOOP_R` 3.5 + `HOOP_Y` 3.3 (+ `SkateBoard.HOOP_*`), `ARROW_R` 60, `START_PAST` 12, wiggle degrees in `PLAN`.
`PLAN` (the shape), `CUBE_*`, `DOME_*` (the solid), `CUT_K` 1.6, `CUT_A`, `FILL_K` 1, `FILL_MAX` 8 (the carve), `ROOF_H` 24, `LEDGE_H` 22, `SADDLE_Y` 18, `DOME_Y` 31, `RISE_H` 6, `TRENCH_Y` -4, `CLIMB_L` 175, `DROP_VY` 14, `DROP_H` [26, 30], `C_KICKERS`, `RAILS`, `TRENCH_WALL`, `CRESTS` + `CREST_FLY` 36 / `CREST_VY` 2 / `CREST_VY_MAX` 8, `C_SPOTS`, `C_ARCS`, `C_SECTIONS`.

## Tests (skate suite)
- The plan closes (THE LEDGE ends 12 m over the road start). A lap is 40-70 s at cruise. Every crest holds at CHAIN_MAX (v2/R 9.2 < g 16). THE CLIMB is 17 m+ clear of roads below. ONE hard turn a lap (THE HAIRPIN). No spot in a kicker.
- Rides on AUTO, no bail, on the road: THE BLOCKS, THE HAIRPIN, START under THE BRIDGE (no hop), THE LEDGE rolled off (clean, 1.6 s), THE LEDGE popped (one set arc, clean on the straight, 2.6 s).
- The test lanes now use 27 of 32 physics layers (a check guards it).
- LANDFORM (2026-12-09): the plan closes; lap 40-70 s; 6+ height legs + 40 m climb; overlapping roads level or 12 m+ apart; the carved land never covers the road; a 20 m+ cut; one signed turn; AUTO lanes on every section; THE ROOF crosses THE CLIMB's top with no hop; THE DROP roll vs pop; DOME RAIL 100 m+ over the top; a TRENCH wall air; THE RISE crest: no air at cruise, one clean air on a boost, small at the cap. Skate 255 -> 259. Lanes past their end mark keep a +150 m route.
- RAMPS / TURNS / BORE / WALLS (2026-12-09): the line maths (apex = h over the higher end, ends ON the spot); THE KICK at a boost speed with a held spin lands within 6 m of the cruise no-spin landing (`circ_line_fast`, 2.7 m); every turn piece within 10 % of the drift radius; THE BLOCKS in drifts = 3+ DRIFT BOOSTS, on the road (`circ_drift`); THE BORE 80 m+, cover over `BORE_H` + 2, its lid never down into the tunnel, ridden through with its turn in a drift (`circ_bore`); barricades on both edges of THE DROP straight, none in a walled stretch or across the at-grade crossing; steering hard at one keeps the board ON the road (`circ_wall`); the crest air lands 10 m+ before THE BORE's portal. Skate 267 -> 275.
- R1-R6 (2026-12-09): R1 longest plain stretch <= 125 m; R2 40-60 % straight; R3 from a standstill at START the first air comes 3-7 s in (`circ_go`); R4 + R5 through THE TUBE the pads add speed, no air (`circ_roof`); HOOPS: LINK 1-2-3 + the burst, speed up, the centre line misses (`circ_hoops`, `circ_hairpin`); R6 13 bends with boards. Skate 259 -> 267.

## MAP HOLES + SECTION BANDS (2026-12-09)
T: "Fix map holes and push" + "And enhance further"
- THE BORE lid: the edge ring of cells now draws (a cell with 1+ corner over the tunnel); portals are 2 m strips (over the road: tunnel roof to land; at the sides: under the land).
- Debug: `--skholes` (magenta void, no fog) + `--skcam=x,y,z,lx,ly,lz` (fixed camera). Scan a demo lap with both after any land / lid change.
- SECTION BANDS: `SECTION_COL` (one colour per section), 2 bands of `BAND_W` 1 m, `BAND_IN` 1.2 m in from the road edge, from `section_spans()` (plan index ranges in lap order). Look only. Note: THE TRENCH mark sits 35 m inside THE BORE, so the tunnel's back half is TRENCH purple.
