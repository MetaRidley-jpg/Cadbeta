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

## Knobs
R1-R6: `PLAIN_MAX` 125, `PADS` + `PAD_ADD` 6.9 + `PAD_W` 9, `TUBE` + `TUBE_H` 9, `HOOPS` + `HOOP_R` 3.5 + `HOOP_Y` 3.3 (+ `SkateBoard.HOOP_*`), `ARROW_R` 60, `START_PAST` 12, wiggle degrees in `PLAN`.
`PLAN` (the shape), `CUBE_*`, `DOME_*` (the solid), `CUT_K` 1.6, `CUT_A`, `FILL_K` 1, `FILL_MAX` 8 (the carve), `ROOF_H` 24, `LEDGE_H` 22, `SADDLE_Y` 18, `DOME_Y` 31, `RISE_H` 6, `TRENCH_Y` -4, `CLIMB_L` 175, `DROP_VY` 14, `DROP_H` [26, 30], `C_KICKERS`, `RAILS`, `TRENCH_WALL`, `CRESTS` + `CREST_FLY` 36 / `CREST_VY` 2 / `CREST_VY_MAX` 8, `C_SPOTS`, `C_ARCS`, `C_SECTIONS`.

## Tests (skate suite)
- The plan closes (THE LEDGE ends 12 m over the road start). A lap is 40-70 s at cruise. Every crest holds at CHAIN_MAX (v2/R 9.2 < g 16). THE CLIMB is 17 m+ clear of roads below. ONE hard turn a lap (THE HAIRPIN). No spot in a kicker.
- Rides on AUTO, no bail, on the road: THE BLOCKS, THE HAIRPIN, START under THE BRIDGE (no hop), THE LEDGE rolled off (clean, 1.6 s), THE LEDGE popped (one set arc, clean on the straight, 2.6 s).
- The test lanes now use 27 of 32 physics layers (a check guards it).
- LANDFORM (2026-12-09): the plan closes; lap 40-70 s; 6+ height legs + 40 m climb; overlapping roads level or 12 m+ apart; the carved land never covers the road; a 20 m+ cut; one signed turn; AUTO lanes on every section; THE ROOF crosses THE CLIMB's top with no hop; THE DROP roll vs pop; DOME RAIL 100 m+ over the top; a TRENCH wall air; THE RISE crest: no air at cruise, one clean air on a boost, small at the cap. Skate 255 -> 259. Lanes past their end mark keep a +150 m route.
- R1-R6 (2026-12-09): R1 longest plain stretch <= 125 m; R2 40-60 % straight; R3 from a standstill at START the first air comes 3-7 s in (`circ_go`); R4 + R5 through THE TUBE the pads add speed, no air (`circ_roof`); HOOPS: LINK 1-2-3 + the burst, speed up, the centre line misses (`circ_hoops`, `circ_hairpin`); R6 13 bends with boards. Skate 259 -> 267.
