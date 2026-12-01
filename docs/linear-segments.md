# Linear segments + the hex gate

T (2026-11-30): "Windmill is buddy and the islands bobble around. The portal is impossible to read correctly to dive in and the linear segments should be 40 second linear levels you get teleported to. The idea is right structurally but it needs to be new area and a new instance basically. We can cheese this by having them load in rectangles/hallways under the map".
T: "Make the mini map greyed out and a square on the hex panel begin blinking blue if you enter and haven't completed yet, it shines green and then settles on completion".

## Shape
- **The way in: the HEX GATE** (`DfGame.gate_center / gate_normal / gate_open`). T's first portal idea: a hexagon, mint green + blue, grey frame. It stands `GATE_UP` (50 m) over the purple pool, turns to face you, has a light column to the sky, and a PORTAL label when far. Fly through it: closer than `GATE_R * GATE_IN` (29 m) to its centre. A cleared gate turns grey and closes (no Marrow farming). The radio names it when you enter its zone.
- **The level: `DfSegment`** (`scripts/dogfight/df_segment.gd`). Built off the map, `ORIGIN_OFF` (14 km) east of the arena: the open world is past the fog there. This is the "hallway under the map" cheese, sideways (the Mode-7 floor is one plane, so "under" is not possible).
  - Path: gentle S-curves, `SECONDS` (40) x `RAIL_SPEED` long.
  - ARCHES: OFF in every theme (T 2026-12-01: "im not a fan of the arches though"; `DfSegment.ARCHES`).
  - ROCKS inside the move box every ~`ROCK_EVERY` m: the obstacles (hull damage, no crash).
  - ISLES at the sides: scenery.
  - Its own look: `THEMES[zone]` sets the floor (the shader's `seg_floor` 1 = a cloud sea in 3 hard bands), the sky bands and the fog. No rain from the open world.
- **Teleport:** enter = a white flash, you start at the path start, the camera snaps. Exit = Marrow, the gate closes, you come out past the gate the way you flew in.
- **While inside:** allies wait in the open sky; the minimap is greyed out; hex panel square 1 blinks blue. On the clear it shines green (`DfHexPanel.SHINE_T` 1.6 s), then stays green. (Square 2 = nemesis aces now.)

## Islands bobble (fixed)
- Islands are big on screen: the old 8 x 5 baked views jumped when the camera turned or climbed. Now 16 x 12 views (`DfRender.ISLE_YAWS / ISLE_ELEVS`), and each island is PINNED at its top surface (`_queue_sprite(..., pin_h)`), not its bottom tip. The pool, windmill blades and Millstone sails stay on their island.

## Knobs
`DfSegment.SECONDS, ORIGIN_OFF, ALT, ARCH_EVERY, ROCK_EVERY, ARCH_PAD, THEMES` · `DfGame.GATE_R, GATE_IN, GATE_UP, RAIL_BOX, RAIL_SPEED, RAIL_SPAWN` · `DfHexPanel.SEG_BLUE, SEG_GREEN, SHINE_T`.

## Spawn list (2026-11-30)
T: "Create a spawn list".
- `DfSegment.SCRIPTS[zone]`: rows of `[t, formation, kind, count, radio line]`. `t` = seconds into the segment. A group appears `AHEAD` (650 m, ~2.5 s) up the lane, or 260 m behind you for `tail`.
- Formations: `line` (abreast across the lane), `v` (fighters, lead in the middle), `pincer` (both sides, angled in), `swarm` (a loose cluster to one side), `wall` (a HELD 5 x 4 fence with a random 2 x 2 gap: fly the gap or shoot a hole), `tail` (from behind, they overtake).
- CLOUD RIVER (40 s): 2.5 line of drones · 6 V of 3 fighters · 9.5 swarm · 12.5 pincer fighters · 16 FENCE · (breather) · 22 two kamikazes on your six · 25 V of 5 · 28.5 big swarm · 31.5 kamikaze pincer · 35 FENCE + V of 3 ("Last push").
- Enemies fly STAR FOX PATHS (see below); once past you they leave the level. The end shows the tally: "n/total DOWN · +Marrow"; all down = PERFECT (+`PERFECT_MARROW` 10).
- To write a new list: add a row, keep rows in time order, end before `SECONDS - 3`. The test checks both.

## Fixes after T's tunnel MP4 (2026-11-30)
T: "Yes all of the above and also note that when you respawn you respawn in the tunnel".
- **Respawn in the tunnel:** a crash ends the match, but `start()` kept `rail_on` / `seg`, so the next match began inside the segment. `start()` now clears all segment state.
- **No kill slow-mo inside a segment** (`_takedown`): it stretched the 40 s level to ~50 s+ and made the flow stutter.
- **A finish line:** an EXIT hex gate (`DfSegment.exit_gate()`, as wide as the lane, light column, EXIT label) ends the lane; the arches run up to it.
- **The counter** shows "CLOUD RIVER 63%" (progress) inside a segment, not ENEMIES LEFT (it counted the fence drones you had passed).
- Debug: `--dfrailat=N` starts N s into the portal's segment (use with `--dfdemo=rail`).

## Star Fox flight paths (2026-11-30)
T: "I struggled to get to the end due to things circling behind and hovering they should reset like starfox".
- Segment enemies do NOT use the dogfight AI (it chased you, so enemies circled behind you to the exit). `DfGame._seg_enemy_step` moves each one in LANE coords: `rs` (m along the rail), `lx` / `ly` (right / up of the lane centre).
- Modes: `come` (down the lane at you; drones weave; a kamikaze slides toward your spot but cannot turn back), `station` (fighters: hold `SEG_STATION` 230 m ahead at your speed for `SEG_STATION_T` 2.6 s, guns on you, then leave), `pincer` (slide in from outside the lane, then come), `tail` (overtake at +`SEG_TAIL_FAST` 120 m/s to 260 m ahead, then come), `hold` (the fence), `leave` (peel out and up, gone after 1.4 s).
- The reset rule: `SEG_PASSED` 40 m behind you = gone; anything alive after `SEG_LIFE` 12 s leaves. Gone = no KO credit, so PERFECT still needs every kill.
- Knobs: `SEG_CLOSE` 45 m/s (closing speed = this + RAIL_SPEED), `SEG_FIRE` 0.85 s between a fighter's shots, `SEG_HOME` 28 m/s kamikaze steer.
- Enemies on a path ignore rocks and arches (no free terrain KOs).

## A portal in every zone (2026-12-01)
T (2026-12-01): "go portals" + "i want a city one and a cave one for sure" + "and a space one" + "cave ends with a big circle room of a big drill drilling into a sun like sphere peering through the rocks, more and more is uncovered as you circle, and eventually the rock explodes with a white flash and youre sent back unharmed" + "im not a fan of the arches though".
- **One hex gate per zone** (`DfGame.gate_points / gate_center(z) / gate_open(z) / gate_normal(z)`, `z = -1` = the nearest). Zone 2's stands over the Sky Isles pool; zones 0 / 1 / 3 get one between the zone centre and the arena centre (away from the boss base), `GATE_ALT` 120 m over the ground. Each gate shows its level's name; the minimap marks each (green = open, grey = cleared). `_seg_zone` = the gate you went through: you come back out of it, and it clears.
- **The themes** (`DfSegment.THEMES[zone]`: `mode` for the shader, `alt`, `skin`):

| Zone | Level | Look | Mechanic |
|---|---|---|---|
| 0 islands | LAVA TUBES | T: "cave is mostly enclosed" + "going through a tunnel" + "tighter hexagon tunnel smaller spikes": a straight HEX TUNNEL (`HEX_A` 84 m apothem, flat roof + floor, just round the move box; the shader draws all 6 faces per pixel, no draw calls), lava veins, small stalactites (`DROP_LEN` 26 m) | DROPPERS: stalactites in the lane shake (`DROP_TELL` 1 s, rumble, dust), then fall through the lane. Ends in T's DRILL ROOM |
| 1 hive | DEEP SPACE | the void, a nebula band, pixel stars, a ringed planet | ASTEROIDS drift across the lane (`ROID_DRIFT` 38 m/s) and pass their lane spot as you arrive. Rammers are ALIENS: flares do not work |
| 2 sky isles | CLOUD RIVER | the cloud sea at sunset | rocks, islands |
| 3 zone 4 | SKYLINE | street grid, towers with lit windows | SKY BRIDGES across the avenue, high / low in turn: over, under, over |

- **T's DRILL ROOM** (T (2026-12-01): "tighter hexagon tunnel smaller spikes, bigger llonger driller, thicker metal pipe connector, you enter the room not with a flash, and its slower sequence and enemies hover and attack you in packs" + "sun should be way bigger and more obscured, buried in the floor, beacons of light slowly fill the room coming from the semisphere in the floor".): the tunnel flows straight into a tall CYLINDER (no flash: only the debug jump flashes); your circle is `ROOM_R` 520 m, the wall 140 m past it, the roof 700 m. The rail slows to `ROOM_SPEED_K` 0.7 for `FINALE_S` 30 s. The SUN is a DOME (`SUN_R` 200 m) half buried in the floor, drawn as hot latitude bands, fully covered by `SHELL_N` 40 rock chunks. A giant drill (`DRILL_LEN` 190 m bit, `DRILL_R` 62 m) on a thick riveted metal pipe (`PIPE_R` 34 m) bites its top. As you circle, chunks break in the order you pass them; each opening sends up a BEACON of light (fades in over 3 s) and the air warms to gold. PACKS (`ROOM_PACKS`: 5 packs of 3-6) arrive `PACK_AHEAD` 420 m ahead, HOVER and attack for `PACK_HOLD` 7 s, then fighters leave and drones dive at you. At the end the rock bursts: a white flash, you are back at the gate, unharmed.
- Debug: `--dfseg=Z` (straight into zone Z's level; add `--dfrailat=N` and `--dfdemo=rail`).
- Found on the way: the jet's flame drew a polygon that could fold over itself ("triangulation failed" every frame in some views); it is a triangle fan now (`DfRender._fan`).

## Next
- T plays each level on the phone: difficulty, the droppers' tell, the bridge spacing.
- Snipers on the side islands; a mid-segment set piece (a big ship to fly under).
