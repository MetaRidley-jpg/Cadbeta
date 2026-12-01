# Motion + camera (the game clock)

T (2026-12-01): "We need to smooth the motion and camera totally" + "Maybe a locked framerate?" + "Research it more it's open source" + "Don't copy it explicitly understand it mechanically".

- **Studied (not copied):** SRB2's source. Mechanics: a fixed game clock (real time fills a bucket; each 1/35 s = one tic of logic); the leftover fraction is used to blend drawing between tics; a teleport sets "do not blend" for a frame; the chase camera moves a fixed part (30 %) of the way to its target PER TIC; a long stall runs one tic, not a catch-up burst; 32 light levels picked by distance.
- **Our game clock** (`DfGame._process`): real time fills `_tick_acc`; each `1 / tick_hz` s runs ONE tick (sim + camera). Max `MAX_TICKS` (3) per frame; a longer stall is dropped. The renderer redraws only when a tick ran (`render_due`, `frame_dt`); the display is capped to `tick_hz` (`Engine.max_fps`; 0 in menus). Slow-mo: the same tick rate, shorter ticks. Default 30 Hz; `?fps=60` (web) / `--dffps=60` (PC).
- **Camera:** smoothing is `1 - exp(-k dt)` (the same feel at any rate); the LOOK point is smoothed too (k 14: it swung straight with the nose); the shake is a sum of sines (it was white noise = jitter).
- Not yet: sprites between pixels (T to choose: smooth + slight shimmer, or crisp + jumps), island angle blending, frame blending for 60 fps.
