# KO combo badge

T (2026-11-30, sketch IMG_5769): "KO x1, make it change color and escalate in gradient to higher counts". Then: "Redraw but do you like" · "Do another one" · "Closer to my style" · "That k is fucked up look at jet grind radios logo" · "Big and on the right with a timer until it runs out right below and next to the x number that changes with the gradient as well but flashes when it goes up" · "Yes but remove the line through it and gradient across the top black white to band colors" · "And colored outlines" · "Turn down the gradient and clean up" · "No pure white or black".

## What it is
- A **KO COMBO**: every KO (yours, or an enemy you drove into terrain) within `DfGame.KO_WINDOW` (3 s) of the last adds 1. A longer gap starts again at x1. Each step past x1 pays `KO_COMBO_BONUS` (10%) of the kill's points.
- `DfKoBadge` replaces the old "KO!" text. **Big, on the right** (fighting-game combo spot, clear of the centre messages and the reticle). Under the logo: **xN** and a **TIMER bar** (the window left). Both take the tier colour and flash a light tint when the count goes up. The logo punches on every KO; the shake grows with the count.
- **Colours: a stepped heat ramp** (no smooth gradients): x1 T's red + orange, x2 orange, x3 yellow, x4 lime, x5 mint, x6 cyan, x7 blue, x8 purple, x9 warm cream; x10+ cycles the ramp.

## The art (v3, in use)
Pixel masks from `tools/ui/make_ko_logo_v3.py` -> `art/ui/ko3_*.png`, tinted per tier in code (one drawing serves every tier). Graffiti traits (Jet Set Radio-style, not a copy of any logo): fat bouncing letters, a 3D block shadow, a hard two-tone split, an inner COLOURED outline + a thin deep outer outline, thin stepped top bands, small shine ticks. **No pure black or white**: darks are deep shades of the tier colour, lights are tints. v1 (`make_ko_logo.py`, clean) and v2 (`make_ko_logo_v2.py`, closest to the sketch) stay on disk. Digits: `art/ui/ko_digits.png` (5x7 pixel font).

## Knobs
`DfGame.KO_WINDOW, KO_COMBO_BONUS` · `DfKoBadge.TIERS, PUNCH_T, FLASH_T, HOLD_FADE, DIG, ROW_GAP`. Screenshot a tier: `--dfko=N`.
