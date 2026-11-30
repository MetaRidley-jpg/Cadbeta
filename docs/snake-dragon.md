# THE SNAKE DRAGON (zone 4 boss, 1.0 item 3)

T (2026-11-30, with a sketch): "my snake dragon boss for the islands" / "big green laser". Then, asked where: "Zone 4 boss", "Build it now". Then: "MP4 dragon fight".

## From T's sketch
A long serpent. Rainbow bands, tail to neck: blue, purple, red, orange, yellow, lime. A green spiky mane. A grey armoured head with a yellow eye. ONE arm with 3 claws. A BIG GREEN LASER from the mouth. Placeholder art is drawn in code (`DfRender._draw_dragon_seg / _arm / _beam`); T's art replaces it last.

## Fight
- **Wakes** when you come within `DfDragon.SPOT` (1.7 km) of its lair (zone 4's base, raised to `ALT`). Radio + "SNAKE DRAGON".
- **Body:** the head coils a figure-8 (`PATH_R`); 6 BANDS follow its trail `SEG_GAP` apart (measured along the trail).
- **Bands first:** guns, laser and cyan hit a live band (`BAND_HP` each). A broken band turns grey and stops bullets. The HEAD is armoured (bullets spark) until all 6 are off; then it takes damage (DfPlane "dragon", 650 hp).
- **Big green laser** every `LASER_EVERY` (9 s): CHARGE 2 s (it slows, the mane flashes, the head turns to you, a thin aim line shows where it will fire), then FIRE 2.6 s: a wide beam (`BEAM_W` 20 m half width, `BEAM_RANGE` 1.7 km) that sweeps toward you at `BEAM_SWEEP` 0.38 rad/s. Damage `BEAM_DPS` 45/s in 0.2 s ticks. You beat it by leaving its line.
- **Claw:** within `CLAW_RANGE` of the arm, the claws open red (`CLAW_TELL` 0.55 s), then swipe (`CLAW_DMG`, a shove). A barrel roll dodges it.
- **Body contact:** `BODY_DMG`, 0.8 s cooldown.
- **Down:** +3000, "DRAGON DOWN!", zone 4's base taken (BASES n/4, the hex panel's bottom hex fills).
- Demo: `--dfdemo=dragon`. Knobs: `DfDragon.*`.

## Also fixed
- The Millstone core is an invisible "plane" under the island. The renderer drew it as a player-jet sprite and baked that sprite LIVE in the middle of the fight (a freeze of up to ~1 s). Invisible bosses (millstone, dragon) now skip the jet sprite and the wing trails. This is the most likely cause of T's "windmill is buggy".
