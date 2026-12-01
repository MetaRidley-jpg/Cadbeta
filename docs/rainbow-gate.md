# The RAINBOW GATE (1.0 item 4)

T (2026-12-01): "go rainbow gate". The 1.0 list: "All 4 bases + all 4 portals -> the RAINBOW GATE opens (in the middle of the diamond)."

## Shape
- **Where:** the middle of the diamond (`DfWorld.center()`), `RAINBOW_ALT` 170 m over the ground. A hexagon, `RAINBOW_R` 90 m (the zone portals are 34 m). It turns to face you.
- **Sealed (from the start of a run):** a grey stone frame, a grey iris of 7 bands, a dark core. **8 LAMPS** round the rim: 4 for the bases (zone colours), 4 for the portals (the same colours, lighter). Each lights when you take that base / clear that portal, so the gate shows the run's progress in the world. Far away it reads "SEALED n/8".
- **Open (8/8, `run_complete()`):** a radio call, "RAINBOW GATE OPEN", a win sound. The 7 bands unfurl from the rim in, 0.25 s apart, in hard rainbow colours (red to violet), turning slowly, alternate ways. A soft core, a 7-stripe rainbow light column to the sky. Far away it reads "RAINBOW GATE". The minimap marks it: grey sealed, gold open. The hex panel's gate hex fills gold.
- **Through it** (closer than `RAINBOW_R x RAINBOW_IN`, open only): a white flash, then (until 1.0 item 5 exists) a message that the hard section is the next build. Once per run (`rainbow_entered`).
- A new match seals it again (`start()` resets `rainbow_open_at`, `rainbow_entered`).

## Code
- `DfGame`: `RAINBOW_R / RAINBOW_ALT / RAINBOW_IN`, `rainbow_center / rainbow_normal / rainbow_open / rainbow_locks`, `rainbow_open_at`, `rainbow_entered`, `_enter_rainbow`; `_check_gate()` opens it.
- `DfRender._draw_rainbow` (bands, lamps, column, label). `DfMinimap`: the centre mark.
- Debug: `--dfrun` (all 8 done: the gate opens), `--dfdemo=rainbow` (6/8 lit; the last base + portal fall; it unfurls; you fly through).

## Next
- 1.0 item 5: the scripted hard section behind the gate (built on the rail system).
