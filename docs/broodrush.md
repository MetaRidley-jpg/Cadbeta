# BROODRUSH (swarm-rush game, 2026-12-15)

T (2026-12-15): "I want to create a small game to replicate the feeling of getting a Zerg rush going in StarCraft. Alien game same top down managing and making a lot of aliens. Download xqcswarms skills and swarm the game"

An ORIGINAL small top-down RTS. It copies the FEEL of an early mass rush, not any game's names, art or UI. Built OUTSIDE the dogfight 1.0 list (T asked directly), like the skate test.

## Open it
- PC: `godot --path . -- --swarm` or `godot --path . res://scenes/swarm.tscn`. Web: `?swarm` (https://metaridley-jpg.github.io/Cadbeta/?swarm).
- Demo (the rush bot plays): `--swdemo` (web `?swarm&swdemo`). `--swplan=rush|greedy|trickle|idle`, `--swseed=N`, `--swfast=N` (N sim steps per frame).

## The shape
- YOU (the brood, left): the HIVE grows EGGS (max 4, one per 8 s). Spend BIO on an egg:
  - GRUB 50: a worker. It mines the BIO patches round the hive.
  - SKITTERS 50: TWO cheap fast biters. They need THE MAW.
  - NEST 100: +8 food cap (hive gives 10; grub 1, skitter 0.5).
- THE MAW 150: a grub BECOMES it (you lose the worker). 30 s to grow. It unlocks skitters.
- THE OUTPOST (AI, right) grows workers, guards and 3 turrets on a fixed clock (`SwarmSim.AI_PLAN`). Its workers fight back when biters reach the core. From 4:00 its guards march on your hive.
- Kill its CORE = RUSH CLEAR. Lose the hive = THE HIVE FELL.
- The MAT (purple ground) spreads round the hive with time and with your swarm. Gibs stay on the ground: the field gets messy.

## Why it feels like a rush (the knobs)
- Eggs bank while THE MAW grows, so 4 eggs pop together = 8 skitters at once (the hatch moment).
- A PACK wins, a TRICKLE dies: the worker pull + guards eat skitters sent 2 at a time. Tests prove it (`trickle`, `stream` plans lose).
- The clock punishes waiting: turrets at 1:35, 2:20, 3:05; the push at 4:00.
- All knobs: the `# BALANCE` block at the top of `scripts/swarm/swarm_sim.gd`.

## Controls
- PC mouse: drag = box select (army first; grubs only if no army in the box). Click = select one. Right click = move / attack an enemy / grubs on a patch = mine. A + right click (or A then left click) = attack-move.
- PC keys: 1 grub, 2 skitters, 3 nest, 4 maw, Q all army, R rally (rally = attack-move), W grubs to work, SPACE = GO! (all army attack-move the core), Esc cancel, Enter retry.
- Touch (landscape): drag = box, tap own unit = select, tap ground = attack-move the selection, tap enemy = attack it, RALLY then tap = rally point. Buttons sit in side columns when the margins fit (else a bottom bar).

## Code
- `scripts/swarm/swarm_sim.gd` (`SwarmSim`): the rules. Fixed step (`TICK` 1/30), seeded, no drawing. Public API = queries (`morph_block`, `maw_block`, `food_used/cap`, `select_rect`, `unit_at`, `army_ids`) + orders (`morph`, `build_maw`, `order`, `order_target`, `order_harvest`, `set_rally`) + `take_events()` for the view.
- `scripts/swarm/swarm_bot.gd` (`SwarmBot`): plays team 0 through the public API only (demo + tests). Plans rush / greedy / idle / trickle / stream. Thinks 10x a second, seeded slop.
- `scripts/swarm/swarm_scene.gd` (`SwarmScene`): SubViewport, sim accumulator (max 3 catch-up steps), events -> effects + sounds, HUD layout, input (touch only on touch, mouse only on PC: no double fire).
- `scripts/swarm/swarm_view.gd` (`SwarmView`): one atlas, one `_draw`; mat, decals, effects, HUD. ~26 draw calls.
- `scripts/swarm/swarm_art.gd` (`SwarmArt`): all sprites built once into a 256x175 atlas (+ white flash copies), ground + mat bands.
- World = 416 x 234 px, shown at the biggest whole scale (1280x720 = x3).

## Tests
`bash tools/run_tests.sh swarm` (108 checks, ~17 s; in the CI gate). Rules, orders, selection, rally, worker pull, turret, push clock, determinism, every bot plan, perf.
- RUSH bot wins on seeds 1-6 at 1:45-2:09 (window 100-180 s). First skitters 62 s.
- TRICKLE + STREAM lose. IDLE loses at ~4:29. GREEDY wins later (~3:30, one 30-skitter flood).
- Perf: a real game 0.14 ms / step; 350 skitters piled on one core 6.2 ms / step (reported, fails only over 25 ms).

## Risks (hostile audit)
1. Grubs past ~5 are worthless: eggs (1 hive, 1 per 8 s) set production, not bio. "Greedy" is "turtle then mass", not economy. Fix needs a 2nd hive or an egg-speed upgrade.
2. A failed rush costs little: the outpost never counter-attacks before 4:00. The gamble is "fast or slow", rarely "win or lose".
3. Phone: the integer scale gives x2 on 1280x592; skitters are 4 px. Single units are hard to tap. Not tested on a real iPhone yet (hiDPI, safe area, home bar). The sim cost at 300+ units may be 20-30 ms on a phone (capped catch-up = slow motion, not a spiral).
