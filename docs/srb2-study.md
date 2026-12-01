# SRB2 study (mechanics only, no code copied)

T (2026-12-01): "study srb2s visual texture" + "and techniques for drawing" + "Research it more it's open source" + "Don't copy it explicitly understand it mechanically" + "Study srb2 more".
Source read: Sonic Robo Blast 2 (GPL-2.0), github.com/STJr/SRB2. Nothing copied; our own code only.

| # | SRB2 mechanic | How it works | Use for Cadavire |
|---|---|---|---|
| 1 | Fixed game clock | Real time fills a bucket; each 1/35 s = one tic of logic. A long stall runs 1 tic, not a burst. | DONE: 30 Hz clock (`docs/motion.md`) |
| 2 | Frame blending | Objects keep the last 2 tic states; each drawn frame blends them by the leftover fraction. A teleport = "do not blend" for one frame. | Later, for 60 fps: store old positions, blend in the renderer |
| 3 | Chase camera | Moves 30 % of the way to its target PER TIC. Turns at 75 % of the input (`cam_turnmultiplier`): it trails turns. Kept inside floor + ceiling. | DONE (per-tick smoothing). Next: a turn multiplier, a floor clamp |
| 4 | Sprite angle pick | The view angle selects 1 of 8 (or 16) drawings; the buckets are offset by half a step. NO blending: it snaps. | Our islands snap the same way. SRB2 hides it: BIG things are level GEOMETRY, only small things are sprites. Our giant islands are sprites: that is the jar |
| 5 | Sub-pixel sprites | The sprite starts on a whole screen column, but its TEXTURE start carries the fraction (`startfrac`): crisp pixels that still move smoothly. | Draw at the rounded spot, shift the source rect by the fraction: crisp + smooth, no shimmer |
| 6 | Afterimages | A "ghost" = a copy of the sprite at 50 % translucency with a short life. Speed with no blur. | Boost / drift ghosts of the jet |
| 7 | Translucency in steps | Only 10 %, 20 % ... 90 % (lookup tables). | Snap our alphas to 10 % steps |
| 8 | Pixel-true HUD | The HUD is drawn on a 320 x 200 base, scaled by a WHOLE number (screen / 320 or / 200, the smaller). HUD pixels = world pixels. | Our UI scales by ~0.56 (not whole): hi-res text next to low-res world. A pixel HUD at a whole-number scale fixes the clash |
| 9 | Light in steps | 32 light levels picked by distance; each remaps colours to darker palette colours. | Stepped fog (the SRB2 look kit) |
| 10 | One palette | 256 colours for everything. | The SRB2 look kit |

## Built (2026-12-01)
T (2026-12-01): "All of the above make sure 5 is done consistently across the whole hud".
- **Sub-pixel sprites** (`DfRender._draw_sprite`): a sprite sits on whole screen pixels (crisp), its source rect shifts by the leftover fraction (smooth motion, no shimmer).
- **Alpha in 10 % steps** (`DfRender.step_alpha`): sprites, smoke / embers, contrails.
- **Afterimages** (`DfRender.ghosts`): at boost stage 2+ or a drift boost, cyan copies of the jet every 0.035 s, 40 % -> 0 over 0.14 s.
- **The camera trails turns** (`DfGame._cam_f`, `CAM_TURN_K` 6): the "behind" direction catches up with the nose a little late.

## Built: the pixel-true HUD (2026-12-01)
T (2026-12-01): "All of the above make sure 5 is done consistently across the whole hud".
- **The pixel-true HUD** (SRB2 study item 5): one HUD pixel = one world pixel, everywhere.
  - `DfGame._build_pixel_hud`: the HUD, the card pick and the touch controls' drawing render in their own SubViewport at the world's 1/3 resolution (`SHRINK`), nearest-upscaled. The layout stays in UI units (`size_2d_override` = the dogfight rect, `_fit_pixel_hud`), so the HUD code did not move.
  - The touch controls keep their INPUT in the main view (touch is not touched); `DfControlsView` draws them in the layer (`DfControls.draw_into`).
  - `main._popup_pixel`: in the landscape dogfight the radio pop-up moves into its own 1/3 layer too (the app theme copied, the font swapped); portrait puts it back.
  - **Our own pixel font**: `tools/ui/make_pixel_font.py` -> `art/ui/pixel_font.png/.fnt` (5x7, proportional, 98 glyphs, whole-number scaling only). No third-party font.
  - `DfPix`: `font()`, `size()` (text at whole multiples: 27 / 54 / 81 UI units = 9 / 18 / 27 px), `w()` (lines in whole pixels), `snap()`. Label outlines became 1 px dark shadows (a bitmap font has no outline). KO badge and card pick scale in whole HUD pixels; card text rows in text-line units. The gate labels in the world use the font at 1 px = 1 world px.
- Tests: dogfight 482 (the HUD layer, the font, the snapping, the pop-up layer in landscape and back in portrait).

## Built: islands as geometry (2026-12-01)
T (2026-12-01): "All of the above" (SRB2 study item 1: big things are geometry, not sprites).
- **Floating islands are GEOMETRY** (`DfRender._queue_isle3d / _draw_isle3d`): the old voxel shape (`_isle_model`) rebuilt as projected faces: a flat grass top (rock rim, two greens, a stone path; drawn only from above), an underside cone in chunky alternating rock bands (sun-lit / shaded sides), the mine path winding round, tunnel mouths; the windmill's stone tower + wooden cap; the portal island's basin ring + 3 cottages with red roofs (`_draw_box_c`). Back faces skipped, one batched call per island, 10 x 3 faces when far (16 x 5 near). Sky isles, the Millstone's island, Cloud River's isles and rocks.
- They NEVER snap between baked angles (the "jarring" islands). The 4 island atlases are gone (~600 KB less to download).
- Cost: ~+0.4 ms script in the Millstone fight (desktop).
