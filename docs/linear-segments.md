# Linear segments + the hex gate

T (2026-11-30): "Windmill is buddy and the islands bobble around. The portal is impossible to read correctly to dive in and the linear segments should be 40 second linear levels you get teleported to. The idea is right structurally but it needs to be new area and a new instance basically. We can cheese this by having them load in rectangles/hallways under the map".
T: "Make the mini map greyed out and a square on the hex panel begin blinking blue if you enter and haven't completed yet, it shines green and then settles on completion".

## Shape
- **The way in: the HEX GATE** (`DfGame.gate_center / gate_normal / gate_open`). T's first portal idea: a hexagon, mint green + blue, grey frame. It stands `GATE_UP` (50 m) over the purple pool, turns to face you, has a light column to the sky, and a PORTAL label when far. Fly through it: closer than `GATE_R * GATE_IN` (29 m) to its centre. A cleared gate turns grey and closes (no Marrow farming). The radio names it when you enter its zone.
- **The level: `DfSegment`** (`scripts/dogfight/df_segment.gd`). Built off the map, `ORIGIN_OFF` (14 km) east of the arena: the open world is past the fog there. This is the "hallway under the map" cheese, sideways (the Mode-7 floor is one plane, so "under" is not possible).
  - Path: gentle S-curves, `SECONDS` (40) x `RAIL_SPEED` long.
  - ARCHES every `ARCH_EVERY` m: the hallway. Their opening is the move box + `ARCH_PAD`, so they frame the lane and never hit you.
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

## Next
- Themes + gates for the hive (zone 1) and zone 4 (1.0 item 1b). One theme exists: zone 2 CLOUD RIVER.
- Snipers on the side islands; a mid-segment set piece (a big ship to fly under).
