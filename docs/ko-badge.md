# KO combo badge

T (2026-11-30, sketch IMG_5769): "KO x1, make it change color and escalate in gradient to higher counts". Then: "Redraw but do you like" · "Do another one" · "Closer to my style" · "That k is fucked up look at jet grind radios logo" · "Big and on the right with a timer until it runs out right below and next to the x number that changes with the gradient as well but flashes when it goes up" · "Yes but remove the line through it and gradient across the top black white to band colors" · "And colored outlines" · "Turn down the gradient and clean up" · "No pure white or black". Then (IMG_5770, a red box drawn right of the jet): "Too far to the right, fill box shrink vertically and stretch horizontally the bars. Make it different from UI. One flat horizontal gradient bar. Text on right side of bar, smaller than bar by 30%".

## What it is
- A **KO COMBO**: every KO (yours, or an enemy you drove into terrain) within `DfGame.KO_WINDOW` (3 s) of the last adds 1. A longer gap starts again at x1. Each step past x1 pays `KO_COMBO_BONUS` (10%) of the kill's points.
- `DfKoBadge` replaces the old "KO!" text. **In T's box** (wide: 63-86 % across, 28-69 % down, right of the jet; tall: upper right), centred in it. Under the logo: ONE thin flat TIMER bar (no outline, no segments, so it does not look like the HUD bars) across the logo's width, coloured in 1-pixel steps from a deep shade to a light tint of the tier, draining right to left; **xN** at its right end (~30% smaller than before). Bar and count flash a light tint when the count goes up. The logo punches on every KO; the shake grows with the count.
- **Colours: a stepped heat ramp** (no smooth gradients): x1 T's red + orange, x2 orange, x3 yellow, x4 lime, x5 mint, x6 cyan, x7 blue, x8 purple, x9 warm cream; x10+ cycles the ramp.

## The art (v3, in use)
Pixel masks from `tools/ui/make_ko_logo_v3.py` -> `art/ui/ko3_*.png`, tinted per tier in code (one drawing serves every tier). Graffiti traits (Jet Set Radio-style, not a copy of any logo): fat bouncing letters, a 3D block shadow, a hard two-tone split, an inner COLOURED outline + a thin deep outer outline, thin stepped top bands, small shine ticks. **No pure black or white**: darks are deep shades of the tier colour, lights are tints. v1 (`make_ko_logo.py`, clean) and v2 (`make_ko_logo_v2.py`, closest to the sketch) stay on disk. Count font: `art/ui/ko_font.png` from `tools/ui/make_ko_font.py` (bold 2 px strokes, italic slant, a small x; 9x8 per glyph). The timer bar has a solid deep border in the tier's own shade, corners cut (pixel-rounded).

## Pressure + payoff (2026-11-30)
- The window SHRINKS as the chain grows: `ko_window(n)` = `KO_WINDOW` (3 s) - `KO_WINDOW_STEP` (0.15 s) per step, floor `KO_WINDOW_MIN` (1.4 s). The timer bar shows the current window.
- From `KO_RAINBOW` (x10, the rainbow tier) every KO plays a crowd CHEER (`audio/sfx/cheer.wav`, synthesized in `tools/make_sfx.py`, appended at the end).
- The badge starts at 60 % size (`GROW_FROM`) and grows to full at x10, in whole-pixel steps (crisp).

## Knobs
`DfGame.KO_WINDOW, KO_WINDOW_STEP, KO_WINDOW_MIN, KO_RAINBOW, KO_COMBO_BONUS` · `DfKoBadge.TIERS, GROW_FROM, GROW_TO_COUNT, PUNCH_T, FLASH_T, HOLD_FADE, DIG, ROW_GAP`. Screenshot a tier: `--dfko=N`.
