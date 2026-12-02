# The WARP TUNNEL + THE PRISM CHASE (1.0 item 5, the hard section)

T (2026-12-01): "hard section is a fast warp tunnel" + "swirling effects far off backgrounds that move slowly mixed with blurry things close by" + "game speed should be way faster" + "look at sonic heroes special stages" + "combine with that".

Read as: the section behind the RAINBOW GATE is a 30 s warp tunnel at 3x rail speed, with a Sonic-Heroes-style special stage CHASE on top (studied for its mechanics, nothing copied). "Way faster" was read as the warp only (3x). T: say if the whole game must be faster.

## Shape (v2, T 2026-12-02: "this is really flat and boring not really what i described")
v1 was a straight, closed rainbow tube: the vanishing point never moved (370 m/s read as a still dartboard), the walls hid the far background, and the "blurry things" were thin lines. v2:
- **Enter:** fly through the open RAINBOW GATE (`_enter_rainbow` -> `_enter_rail(DfSegment.WARP)`). A separate instance, like every segment (`docs/linear-segments.md`).
- **FAR: the VORTEX** (`df_super.gdshader`, `seg_floor` 5): the whole sky. Two spiral layers round the warp's mean heading turn slowly against each other (0.03 / 0.05 per s), in 5 stepped colour bands with a 4x4 Bayer dither (pixel art, no smooth gradient); a 2nd hue on some arms; a white-hot core in hard rings; warp stars stream out of the core. The track bends, so the core swings round the screen.
- **THE TRACK** (`DfRender._draw_warp_track`, Sonic Heroes: a pipe through the sky): a half-pipe, `WARP_R` 80 m. Floor = sectors 195-345 deg in a 2-tone dark checker (`TRK_STEP` 30 m: ~6 checkers a second at speed); 2 thin rim RAILS in a rainbow hue that changes every 4 rings; a thin SPEED BAR across the floor every 4 rings; RIBS arch over the open top (every 2nd ring). Far rings step out (alpha 1 / .75 / .5 / .25) into the vortex. Sorted as the floor (drawn first).
- **The path bends** (`WARP_BEND` 520 / 230 m side, 60 m up / down; min radius ~500 m). **The camera BANKS** into the bend (`_warp_bank`: the turn over the next 120 m, max 0.55 rad); the jet banks with it.
- **NEAR: BLURS** (`DfSegment.blurs`, drawn as "wblur"): soft rainbow smears in 3 stepped alpha layers, on 3 HELIX strands round the track (`BLUR_TWIST` 0.006 rad per m: at speed they swirl round you), outside the pipe (seen through the open top) and by the rims. The old white streaks stay inside the pipe.
- **Camera:** closer in the warp (27 m, not 34) so the jet reads; FOV 88, 100 on a DASH (`WARP_FOV`). It carries along with the jet on every rail level.
- **Speed:** `speed_k` 3.0 (about 370 m/s), side moves x `move_k` 1.6.
- **WARP GATES** (every `WARP_GATE_EVERY` 1400 m): spinning discs, a hot magenta striped WALL but for a GAP in the outer ring (cyan edges). The gap shrinks (`WARP_GAP_W` 1.9 -> 1.15 rad) and spins faster (`WARP_SPIN` 0.35 -> 1.3 rad/s). Hit the wall = a crash.
- **Enemies:** a hard fixed spawn list (`SCRIPTS[4]`, 11 events to 25.5 s).
- **Cost (desktop, `--dfprof`):** draw 3.7 ms average, 6.7 ms peak.

## THE PRISM CHASE (the Sonic Heroes part)
| Knob (`DfSegment`) | Value | What |
|---|---|---|
| `PRISM_START` | 750 m | the prism's lead at the start |
| `PRISM_K` | 3.0 | its speed (x RAIL_SPEED): the same as yours, so only DASHES close the gap |
| `DASH_K` | 1.6 | hold BOOST: your speed while the gauge lasts |
| `ORB_GAUGE` | 0.06 | one CYAN orb: 6 % of the gauge |
| `GAUGE_DRAIN` | 0.4 / s | a full gauge = 2.5 s of dash |
| `SNAG_K`, `SNAG_T` | 0.6, 1 s | a SNAG (dark spiked mine): slowed + 6 damage, no dash |
| `CATCH` | 45 m | closer than this = CAUGHT |

- **Orbs** come in lines, rings and spirals every 200-260 m. Cyan fill the gauge; gold are score only.
- **Win:** catch the prism before it leaves the tube -> THE CATCH (below), then "PRISM CAUGHT!", `hard_done` = true (the hex panel's hard-section hex lights). Out through the rainbow gate.
- **Lose:** the prism reaches the end first -> "THE PRISM GOT AWAY", back out, the rainbow stays open: fly in again.
- **HUD** (`_draw_warp_hud`): "PRISM n m" + a stepped DASH gauge under it (pixel-true, `DfPix`).
- **The prism** (`DfRender._draw_prism`): a spinning rainbow gem built round its projected centre (always a full diamond). It sorts as if no farther than 30 m, so a gate between you and it does not hide the goal (only a gate you are passing).
- **Tuning (measured):** the `rail` demo (near-perfect: it takes most orbs and dodges snags) catches it at ~66 % of the bent track (71 % on the straight v1). A player who misses ~20 % of the orbs catches it near the end; a snag costs ~170 m.

## THE CATCH (T 2026-12-02)
T: "when it completes it swirls around you and shrinks and goes faster until its not visible and have sparkles, then teleport back" + "no the prism" + "not the tunnel".
- `PRISM_OUT_T` 2.6 s (`DfGame._begin_prism_out / _prism_out_tick`). You keep flying; gates, orbs, snags and enemies are gone (no hits).
- The prism eases from where it was into a FLAT ORBIT round your jet, CLOCKWISE seen from above: front -> right -> behind you -> left (T: "No man it should go flat around you clock wise"). `PRISM_OUT_R` 24 m, centred 8 m ahead and 5 m up (it passes over the tail, ~11 m off the camera). The orbit speeds up (`PRISM_OUT_W` 3 -> 20 rad/s: faster strobes backwards at 30 fps) and closes in (radius -> 0 by 85 %). It shrinks to nothing (35 % -> 85 %). True depth: it passes in front of and behind the jet.
- SPARKLES shed off it, more as it speeds up (`prism_sparks`, in the jet's rail frame so they stay with you; 4-arm pixel stars that twinkle and step out). At the vanish: a white POP ring + a 72-sparkle burst + a chime. Then a white flash ramps in (86 -> 100 %) and you are back at the rainbow gate.
- HUD: "PRISM CAUGHT!" blinks in place of the distance.

## Debug
`--dogfight --dfgod --dfseg=4 --dfdemo=rail` (straight into the warp; the demo steers for orbs and gate gaps and dashes).

## Risks (hostile audit)
- v2 is BUSY: vortex + checker + ribs + blurs + enemies + orbs. On a small phone the gate gap and the snags can drown. If T loses gates, cut the blurs first (they are pure mood).
- The track draws ~40 rings x (10 floor + 2 rail + bar) quads per frame in GDScript: 3.7 ms on desktop can be ~10 ms on an iPhone. Knobs: `TRK_FAR`, `TRK_STEP`.
- One knob decides the whole chase (`ORB_GAUGE`). The demo is not a human: tune on T's phone, not on the demo.
- At 370 m/s a 30 Hz tick moves you ~12 m per tick. A gate check per tick is fine; a thin object (< 12 m deep) can be skipped. The orb / snag scans use a +-10 m window round `rail_s` for this reason.
- A lost chase sends you back out. Without a limit, the hard section can be retried forever at no cost. That is kind, but it is not "hard". Option: a retry costs Marrow or one hull bar.
- The finale is the final boss (1.0 item 6). The chase must not end the run by itself.
