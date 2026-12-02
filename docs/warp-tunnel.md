# The WARP TUNNEL + THE PRISM CHASE (1.0 item 5, the hard section)

T (2026-12-01): "hard section is a fast warp tunnel" + "swirling effects far off backgrounds that move slowly mixed with blurry things close by" + "game speed should be way faster" + "look at sonic heroes special stages" + "combine with that".

Read as: the section behind the RAINBOW GATE is a 30 s warp tunnel at 3x rail speed, with a Sonic-Heroes-style special stage CHASE on top (studied for its mechanics, nothing copied). "Way faster" was read as the warp only (3x). T: say if the whole game must be faster.

## Shape
- **Enter:** fly through the open RAINBOW GATE (`_enter_rainbow` -> `_enter_rail(DfSegment.WARP)`). A separate instance, like every segment (`docs/linear-segments.md`).
- **The tube** (`df_super.gdshader`, `seg_floor` 5): a round tube, `WARP_R` 80 m. Hard rainbow bands, seams, a SLOW far swirl (the background turns at ~0.06 per s). Close by, see-through STREAKS whip past (`streaks`, drawn with `_queue_beam`). Boost afterimages are on. The camera sits at top-speed FOV.
- **Speed:** `speed_k` 3.0 (about 370 m/s), side moves x `move_k` 1.6. The camera now carries along with the jet on every rail level (it lagged v/k m behind: a tiny jet at 3x).
- **WARP GATES** (every `WARP_GATE_EVERY` 1400 m): spinning discs, solid but for a GAP in the outer ring (cyan edges). The gap shrinks (`WARP_GAP_W` 1.9 -> 1.15 rad) and spins faster (`WARP_SPIN` 0.35 -> 1.3 rad/s) along the tube. Hit the solid part = a crash.
- **Enemies:** a hard fixed spawn list (`SCRIPTS[4]`, 11 events to 25.5 s).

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
- **Win:** catch the prism before it leaves the tube -> "PRISM CAUGHT!", `hard_done` = true (the hex panel's hard-section hex lights). Out through the rainbow gate.
- **Lose:** the prism reaches the end first -> "THE PRISM GOT AWAY", back out, the rainbow stays open: fly in again.
- **HUD** (`_draw_warp_hud`): "PRISM n m" + a stepped DASH gauge under it (pixel-true, `DfPix`).
- **The prism** (`DfRender._draw_prism`): a spinning rainbow gem built round its projected centre (always a full diamond). It sorts as if no farther than 30 m, so a gate between you and it does not hide the goal (only a gate you are passing).
- **Tuning (measured):** the `rail` demo (near-perfect: it takes most orbs and dodges snags) catches it at ~71 % of the tube. A player who misses ~20 % of the orbs catches it near the end; a snag costs ~170 m.

## Debug
`--dogfight --dfgod --dfseg=4 --dfdemo=rail` (straight into the warp; the demo steers for orbs and gate gaps and dashes).

## Risks (hostile audit)
- One knob decides the whole chase (`ORB_GAUGE`). The demo is not a human: tune on T's phone, not on the demo.
- At 370 m/s a 30 Hz tick moves you ~12 m per tick. A gate check per tick is fine; a thin object (< 12 m deep) can be skipped. The orb / snag scans use a +-10 m window round `rail_s` for this reason.
- A lost chase sends you back out. Without a limit, the hard section can be retried forever at no cost. That is kind, but it is not "hard". Option: a retry costs Marrow or one hull bar.
- The finale is the final boss (1.0 item 6). The chase must not end the run by itself.
