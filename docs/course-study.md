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

## THE CIRCUIT (built)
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

## Knobs
`PLAN` (the shape), `PLAZA_W` 44, `LEDGE_H` 12, `TUBE_L` 100, `TUBE_H` 9, `DROP_VY` 14, `DROP_H` [26, 30], `C_KICKERS`, `RAILS`, `C_SPOTS`, `C_ARCS`, `C_SECTIONS`.

## Tests (skate suite)
- The plan closes (THE LEDGE ends 12 m over the road start). A lap is 40-70 s at cruise. Every crest holds at CHAIN_MAX (v2/R 9.2 < g 16). THE CLIMB is 17 m+ clear of roads below. ONE hard turn a lap (THE HAIRPIN). No spot in a kicker.
- Rides on AUTO, no bail, on the road: THE BLOCKS, THE HAIRPIN, START under THE BRIDGE (no hop), THE LEDGE rolled off (clean, 1.6 s), THE LEDGE popped (one set arc, clean on the straight, 2.6 s).
- The test lanes now use 27 of 32 physics layers (a check guards it).
