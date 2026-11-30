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

## Next
- Themes + gates for the hive (zone 1) and zone 4 (1.0 item 1b). One theme exists: zone 2 CLOUD RIVER.
- A scripted spawn list per segment (now: random groups every `RAIL_SPAWN` s).
