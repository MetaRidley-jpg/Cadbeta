# Beams + screen markers rework

T (2026-11-30, iPhone shot IMG_5777): "A lot of reticles are drawn in the incorrect spots and lasers are whole, they are flat planes that rotate and aren't visible a lot of the time. We need to rework beams" / "Visually".

## Reticles in the wrong spots (fixed)
- Cause: the notch fix moved the WHOLE HUD layer in by the safe-area inset (`hud.offset_left`). Brackets / reticles are drawn on that layer in GAME-VIEW coordinates, so on an iPhone every marker sat one notch width (~110 px) beside its target. PC has no inset, so it never showed in tests.
- Fix: the HUD layer stays on the game view. Only edge items move in from the notch: the top block, the altimeter, the ally roster, edge arrows (`arrow_rect`) and the touch controls (`controls.offset_*`).
- Debug: `--safel=N` fakes a left notch of N UI units.

## Beams (reworked)
One path for big beams (`DfRender._queue_beam`, `_beam_extent`, `_draw_beam_piece`):
- Depth-sorted pieces, each CLIPPED at the near plane (pieces with one end behind the camera used to be dropped: holes, a beam that vanished as it swept past you).
- On-screen width from the beam's real CROSS-SECTION seen from the camera: `hw*|side.n| + hh*|up.n|`. The Queen's slab (70 x 56 m, the same box the rules use) reads as a slab from every side; a flat beam never thins to an edge-on line.
- `MIN_BEAM_PX` floor (far beams stay readable). `BEAM_NEAR_FADE`: pieces right beside you fade to 35 % so the screen is not one colour.
- Stepped colour bands (no smooth gradients). The Queen's old 2x outer glow is gone (it made the slab look twice its deadly size).
- Uses: Queen beams, the dragon's green beam, sniper sight lines (now a thin pulsing red beam, 2+ px, not a 1 px flicker). The gunship beam keeps its own bent-beam path, plus the width floor.

## Flat squares (fixed)
- Explosion smoke / ember puffs were flat squares up to 70 render px (210 px on screen) next to the camera. Cap `PUFF_CAP` 16, big puffs drawn round, stronger fade at the lens.
- Lava blobs and flak: round with an outline (were squares; lava grew without a cap).

## Knobs
`DfRender.MIN_BEAM_PX, NEAR_Z, BEAM_NEAR_FADE, PUFF_CAP`.
