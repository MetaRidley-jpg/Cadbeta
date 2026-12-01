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
