# LOCK-ON SWEEP (hold the laser, lock many, let go)

T (2026-12-05): "I also simultaneously want to run a new demo on a ui for aiming. When you are using the laser you can hold it to hit multiple targets. This will make the power curve actually sustainable. The regular laser can only be held for 5 seconds before dying off and targets clear and you must press again to try to fire. Cyan will have no cap and if you hold the laser and aim at everything yes you can blow everything up."
T: "Look at footage of e102 gamma gameplay from sonic adventure dx for the aiming reticle and timing. If you can find a code base analyze".

Demo: `--dogfight --dfdemo=lockon` (26 s, 3 stages). Code: `scripts/dogfight/df_lockon.gd` (`DfLockOn`, pure rules + knobs), `DfGame._lock_*` (input, volley, HUD `_draw_lock_ui`), `DfRender` "sweep" (the beam). Tests: dogfight_test (23 checks).

## How it plays
| Input | Result |
|---|---|
| Laser charged, HOLD the button (PC: E / L / pad A; phone: hold LASER) | The SWEEP starts. The old single-shot target (if any) locks at once (#1). A thin beam runs off the nose; each `LOCK_EVERY` (0.13 s) the target nearest the beam locks and gets the next NUMBER. |
| Let go | The VOLLEY: one homing beam per lock, `VOLLEY_GAP` (0.09 s) apart. Hit k of the volley scores `min(k, 5) x 25` (1, 2, 3, 4, 5, 5, ...). The charge is spent once. |
| Hold past 5 s (normal laser) | LOCK LOST: every lock clears, nothing fires, the CHARGE STAYS. Holding on does nothing: you must press again. The last 1 s: the beam and markers blink pale, LET GO! shows. |
| Cyan laser (a cleared ring course) | NO CAP: hold as long as you want, lock everything, let go = all of it. The first beam also chains (the old cyan chain). |
| A quick TAP | One shot at once, exactly as before (the autopilot, the old demos and the tests use this path). |
| ROCKETS / LANCE card (not cyan) | Fire on the press, as before (no sweep). |

## The aiming UI (`DfGame._draw_lock_ui`)
- On each lock: a DIAMOND of 4 corner chevrons that snaps in (2.5x -> 1x in 0.12 s) + its NUMBER on a dark tag. Fired = white. A beam lands = the marker goes.
- The SWEEP RETICLE, 900 m down the nose (at 300 m the chase cam put it ON the jet): 12 chunky segments = the hold left (they go dark one by one); 4 ticks pointing in and a centre dot; `LOCK 07` beside it. Cyan: all segments lit, one gap turning, NO CAP over it.
- Lock lost: the diamonds break (2 corners) and fade in 0.45 s; LOCK LOST / let go sooner.
- The beam: 1 render px lines off the visor, the newest bright and 4 older ones fading (the swept fan). Red; cyan when cyan.
- Touch: the LASER button shows `x7` (the locks) while you hold.

## What Gamma does (read mechanically from the Sonic Adventure decompilation, `src/player/e102_aim.c`, `e102_shot.c`, `e102_bonus.c`; not copied)
| Gamma | Value | Ours |
|---|---|---|
| Hold time | 3 s (180 steps), then CANCEL: the locks are released, nothing fires | 5 s (T), the same cancel |
| Lock pace | one lock each 8 steps (0.133 s), the NEAREST target the beam reaches | 0.13 s, the target nearest the beam's line (angle) |
| Reach | near (< 50 u): 30 deg off the aim; far: 12 deg AND within 60 u of the beam's line; beam 250 u | near (< 220 m): 22 deg; far: 11 deg AND within 110 m of the line; 1100 m |
| Max locks | 32; numbers up to 99 | no count cap (5 s x 7.7 / s = ~38 max) |
| The beam | a new line each step from the muzzle, fading over 5 steps = a swept fan | the same: 5 afterimages |
| Timing cue | the beam goes red -> blue over the last 1 s | the beam + markers blink pale over the last 1 s, LET GO! |
| The volley | one homing shot each ~14 steps (0.23 s), nearest lock first | 0.09 s apart (a jet closes faster), lock order |
| Reward | each hit worth 1 s more than the last, capped at 5 s (time bonus) | each hit worth 25 more, capped at 125 (score) |

## Knobs (`DfLockOn` consts)
`HOLD_MAX` 5 · `WARN_T` 1 · `LOCK_EVERY` 0.13 · `NEAR_R` 220 / `NEAR_CONE` 22 deg · `FAR_CONE` 11 deg / `LINE_R` 110 · `VOLLEY_GAP` 0.09 · `COMBO_CAP` 5 / `COMBO_STEP` 25 · `TRAIL` 5 · `FIZZLE_T` 0.45. Render: `DfRender.SWEEP_LEN` 520.

## Edges handled
- A locked target that dies before the volley drops out. A beam fired at a dead target is skipped.
- A hex gate (segment in / out) resets the sweep: locks never cross instances.
- A volley's later cyan beams do not cut the first beam's chain.
- `DfGame.start()` resets the sweep (match state rule).

## Risks (hostile audit)
- **The normal laser is now a wave clear.** 5 s at 7.7 locks / s = ~38 locks; one charge can empty a wave that sits in front of you. "Sustainable power curve" can become "no curve": the gun matters less. Knobs that bite: a lock cap per charge (Gamma: 32), a slower `LOCK_EVERY`, or a charge cost per lock.
- **The 9 s charge is the only real limit now.** If the charge time is not raised, the laser becomes the main weapon. That is the 1.0 item 9 (difficulty) question, not a UI question.
- **Phone:** holding LASER with the right thumb while you steer with the left stick and sweep is a 2-thumb task; the sweep is the stick itself. That is fine. Holding LASER + DRIFT at once is not possible on one thumb.
- **The reticle sits over the horizon, the jet below it.** In a hard bank the camera rolls and the ring drifts off centre. It still points along the nose (that is the truth), but it can feel loose.
- **Cyan NO CAP + a long hold = a ring-course reward that clears a boss wave.** Bosses take `LASER_BOSS_DMG` per lock (once each), so a boss does not melt. Waves do.
- **The tap path stays.** A tap is one shot, a hold is a sweep. A player who always taps never finds the sweep: the tutorial (item 8) must teach the hold.
- Outside the 1.0 list (T asked for it). It moves item 9 (balance) and item 8 (tutorial text), it does not tick any.
