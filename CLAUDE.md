# CLAUDE.md — Cadavire (Godot 4.7.2, PC + phone)

Read this first. Then `docs/build-log.md` (what was built, slice by slice) and `docs/todo.md` (what is next).

## Who you work with
- **T** (also TLC). Call him T. T gives creative direction; you build. T reviews, diagnoses and tests on his iPhone. T is strong in Photoshop / Illustrator / Figma, reads some code, is weak at writing code.
- **Write in ASD-STE100 Simplified Technical English.** Short sentences, one instruction per sentence, active voice, approved words.
- **No sycophancy.** Do not validate an approach because T suggested it. Act as a hostile auditor: find the biggest mechanical flaws, say where a system breaks under real pressure, offer a contrary model when it is useful. End each slice report with a short "Risks (hostile audit)" list.
- T is a systems thinker, not a linear one: give the shape of a system and its knobs, not long step lists. He has ADHD: keep reports short, lead with the result.
- T does not want "AI slop" art or UI. Pixel art, chunky bands, no smooth generic gradients.
- Before any server / CLI work: check that a command is correct (docs, forums) before you give it. Commands are one line unless they must be split. Always say in one line what a command does.

## Project rules (from T)
1. **Things are functional and bug-tested before T sees them.** Run the test suites. Record and look at the result.
2. **Screenshots every slice.** Record frames with the movie command below and LOOK at full frames (not only contact sheets: a misread contact sheet once produced a false bug report). Send T the screenshot / GIF.
3. **DOCUMENT EVERYTHING.** Every slice: a build-log entry (`docs/build-log.md`), the feature doc in `docs/`, `docs/todo.md`, and the README slice section. Quote T's exact request at the top of each feature section.

## The game (short)
- AdCap-style idle tycoon: earn **Bones** from buildings (gag + industrial + "bone laundering" schemes). Secondary currency **Marrow** is wagered in minigames and buys **costumes** for Cadavire (stat boosts).
- **Cadavire**: the host. Flirty but never says she has a crush, complicated, excited-shy, never sad. **Fever** meter fills slowly; full = personality shift, UI change, cheaper prices. Gifts raise Fever a lot. Dialogue boxes sit in the same place on every screen.
- Minigames: Pool (PvP / PvE), Dogfight (the big one), Blackjack + Texas Hold'em (Marrow wagers, card room), Pinball (not built).
- Details: `docs/minigames.md`, `docs/managers-and-loyalty.md`, `docs/challenges.md`, `docs/holdem.md`, `docs/card-room.md`.

## Current mode (T, 2026-11-29): FINISH THE DOGFIGHT (1.0)
- The goal is Dogfight 1.0: `docs/dogfight-1.0.md` (the finish line, build order, SOFT FREEZE, parking lot). Build the 1.0 list in order. Small ideas (< ~1 h) may go in; big new ideas go to the parking lot unless T says they replace a 1.0 item. Every report says which 1.0 item it moved. Bosses: gunship (0), Queen (1), THE MILLSTONE (2), T's SNAKE DRAGON (3, `DfDragon`, `docs/snake-dragon.md`). All 4 built. A RUN = all 4 bases + all 4 portals (`DfGame.bases_down / portals_done / run_complete`), nothing carries over. T's art comes LAST.
- The SHELL is built (2026-12-04, `docs/shell.md`): boot -> splash -> title with attract demos -> menu -> run -> pause / run over / RUN CLEAR! -> initials -> board. Catching the prism wins the run (`VICTORY_AT_HARD`) until the final boss (1.0 item 6) exists.

## Mode details (T, 2026-11-28)
- **Cadavire is disconnected** (`Game.cadavire_on = false`) and the app **boots into the dogfight** (`Game.dogfight_focus`). The text box is RADIO (`Game.radio_say`). The portrait slot shows T's mute pilot (`DfPilotPortrait`, art slots in `art/pilot/`); T's katana laser meter (`DfSheathMeter`) is HIDDEN since 2026-12-05 (T: "Remove sword meter"; code kept). Do not delete her code. `--tycoon` opens the old screens.

## Code map
- `scripts/game.gd` — autoload `Game`: save, economy, `is_phone()`, wagers, settings.
- `scripts/main.gd` — main UI, tabs, Play home (`_build_play`), debug command-line flags (`args.has(...)`), touch-scroll fix.
- `scripts/sfx.gd` — autoload `Sfx`. Sounds in `audio/sfx/` (from `tools/make_sfx.py`; append new sounds at the END).
- `scripts/cards/` — blackjack, hold'em, the 3D card room (`card_room_view.gd`, batched drawing).
- `scripts/dogfight/` — `df_game.gd` (rules, waves, boss, rings, cyan laser, demos), `df_plane.gd`, `df_render.gd` (software Mode-7 + sprite stacks, 1/3 res), `df_replay.gd` (KO replay + director), `df_rings.gd`, `df_dragon.gd` (zone 4 boss), `df_ko_badge.gd` (KO combo badge; art from `tools/ui/make_ko_logo_v3.py`), `df_lockon.gd` (`DfLockOn`: the LOCK-ON SWEEP, hold the laser = sweep + numbered locks, let go = ONE beam that chains lock to lock, markers = 2 turning wireframe cubes; 5 s cap, cyan none; `docs/lock-on.md`), `df_cards.gd` + `df_card_pick.gd` (T's green cards: the portal reward, `docs/green-cards.md`), `df_segment.gd` (40 s linear segment LEVELS, built off the map; `docs/linear-segments.md`), `df_shell.gd` + `df_records.gd` (title, menus, pause, run end, the SCORE RANKING board; `docs/shell.md`), `df_pix_text.gd` (`DfPixText`: big slanted banded pixel text, cached textures), `df_weather.gd`, `df_world.gd`, `df_fx.gd`, `df_koi.gd`, `df_controls.gd`, `df_super.gdshader`, `df_prof.gd` (profiler: `--dfprof` or `?prof` on web).
- `scripts/skate/` — the SKATE PHYSICS TEST (separate scene `scenes/skate_test.tscn`, `--skate` / `?skate`): `skate_board.gd` (`SkateBoard`: sphere body, capsule visual, all knobs), `skate_park.gd` (`SkatePark`: CSG ramps, rails, pads, spots), `skate_score.gd` (`SkateScore`: tricks + combo + rank multiplier), `skate_test.gd` (`SkateTestScene`: scene, camera, HUD, balance bar, phone stick; TRICK CAMERA `cam_air_mode` pull-out / HIGH SHOT on SET ARC airs, hand-back before touchdown), `skate_feed.gd` (`SkateFeed`: the HUD lanes: trick-word staircase, axis counters, rank + bank count-up, banner, turn sign; words count only between took_off and landed), `skate_course.gd` (`SkateCourse`: hard turns found from the path shape, section banners, BIT arcs; a section entry must sit 11 m+ clear of other roads), RAILS = `SkateBoard.RAIL_SPEED` floor + `GRIND_BALANCE` false (trucks lock) + RAIL HOP (`rail_hop`: a jump on a rail is held in line, re-locks; stick held = side exit, `_side_rail` skipped until landing); THE SPRING = `SkatePark.SPRING_*` (helix rail, spot 7, `--skdemo=spring`; a run-out on the tangent so a top fall cannot re-lock the turn below; the hop tracks `_hop_seg`, never a whole-rail search: stacked turns); SOFT TRICK AUTOCORRECT = `SkateBoard.AC_*` (trick airs only, after let-go; spin to nose / tail within 65 deg, flip levels within 80 deg; help > 15 deg = no PERFECT; air stick under `AIR_TURN_DEAD` 0.2 = let go; a held spin in range STOPS in the last `AC_LAND_T` 0.25 s; `--skac=0`, `--skdemo=ac`); TRICK SPEED = `SkateScore.SPEED_K` (RUSH also scales the AUTO cruise + pump cap via `SkateBoard.speed_k`, x1.2 at the cap; a bail resets RUSH to x1, `RUSH_KEEP` 0); RAIL LEAN = `SkateBoard.RAIL_LEAN_*` (visual only: `_vis_basis`, never `board`); a new park test lane that must not move the grid = `"late_row": true`; TURN SCRUB = `SkateBoard.SCRUB_*` (a hard HELD carve at speed costs speed; AUTO waits; bean curves free); Riders gameplay notes + the sub-agent review: `docs/riders-gameplay-notes.md`, `skate_track.gd` (`SkateTrack`: THE BEAN track, `--sktrack` / key T / `?skate&track`, revolving doors, RUSH, world scale `SkateTrack.K` 3; roads must stay coplanar where they overlap; crests must keep v²/R < g at top speed; THE DECK over the dent: nothing that launches may sit under it; THE LAUNCH = `layout.launchers` zones that SET the arc on a pop, so the gap does not depend on speed; camera = close in + FOV out with speed, `SkateTestScene.CAM_CALM` / `CAM_FAST` rigs blended linearly by speed + TURN SWING `SWING_*` (shapes decoded from the Riders asm, `docs/skate-test.md` "Camera study"); DRIFT = brake + turn at speed, `SkateBoard.DRIFT_*`; AUTO-ACCELERATE = `SkateBoard.auto_accel` (on in play, `--skmanual` off; cruise `AUTO_CRUISE` 15 x sqrt K); TRICK WIND-UP = `SkateBoard.WIND_*` (a spin / flip starts slow and speeds up; time an angle with `SkateBoard.wind_time`, never `angle / SPIN_RATE`); SET ARC = a LAUNCH air cannot be carved; GROUND LOCK = `SkateBoard.LOCK_*` (a no-ollie take-off whose arc stays under 0.35 m x K is ridden, not flown); TRAIL = `SkateBoard.TRAIL_*` + `LINE_*` (from Riders GAMEPLAY frames: on the ground ONE wide flat streak, light core + band edge, 0.7 s, no camera cut; in the air it drains and a thin camera-facing HAIRLINE from the nose loops with the spin, `LINE_CARRY`; strength linear in energy; colour = stored drift / trick ENERGY in 6 stepped bands kept per point; `--skview=side` to look at it); the quarter-pipe twin air check moves when lanes are added (solver order): re-run 8 jitter seeds after any new lane; THE CANNON (`CANNON_*`) + THE CRESTS (`layout.crests`: a speed gate, not the fling rule); THE PIN = path `"pin"` (pipe, hairpin, rollers; swept at 0.5 m: a facet over 0.02 rad on a crest FLINGS at >13 m/s); spawn spots = `SkateTrack.SPOTS`, never inside a ramp). Demos `--skdemo[=rails|riders|flip|deck|drift|pin|mega|bigpipe|dash|track|low|sky]`, `--skview=top`, `--skdbg`, `--skspot=N`, `--skflow=N`. Pass 4 (Riders study): lip pop timing, ranks C..X (min exit speed), FLOW + BOOST. Pass 6: park scale K 2 (`SkatePark.DEFAULT_K`, `--skscale=K`; rider not scaled, speeds x sqrt K), charge DASH (`--skdemo=dash`). `docs/skate-test.md`.
- `art/baked/*` — pre-baked sprite atlases (PNG + JSON). Rebuild with `bash tools/bake_sprites.sh` after any change to `art/stacks/*` or a code sprite model. Detail: `docs/dogfight-performance.md`.
- `data/*.json` — dialogue, buildings, costumes, managers, card_table lines. `art/stacks/*` — pixel-stack sprites. `art/fx/*` — explosion sheets.
- `tools/forma/` — Forma (outside GPL tool, NOT vendored) OBJ -> art/stacks strip converter + its test + example models (`examples/world/`: ring, portal plinth, palm_lean, spire_rock are IN the game); `tests/stack_preview.tscn` = stack turnarounds through the game baker; `tests/world_shots.tscn` = fixed-pose full frames per world prop (`--shotdir=/abs`; `--flyby` + `--write-movie` = a fly-in video), for before / after art checks (`docs/forma-experiment.md`).
- `tools/` — art generators, carver (`carve_all.sh`, `ONLY=<name>`), vector import (`import_vector.py`), redraw kit (`tools/redraw/`), `record_demo.sh`, `setup_godot.sh`.

## Set up a new machine
`bash tools/setup_godot.sh` — installs Godot 4.7.2 + web templates + xvfb / rsvg / ffmpeg / Pillow, then imports. In a Claude Code cloud session it runs by itself (SessionStart hook in `.claude/settings.json`), without the web templates (~1 GB; only a local web export needs them). If `godot` is not found after it ran, use `~/godot/godot` or `export PATH="$HOME/.local/bin:$PATH"`.

## Tests (run before every push)
**One command: `bash tools/run_tests.sh`** — runs all 10 suites in parallel (~20 s), prints a PASS/FAIL table, exits 1 on any failure. Logs: `build/test-logs/<name>.log`. Pick suites: `bash tools/run_tests.sh rules df`. CI gate only: `CI=1 bash tools/run_tests.sh`. Timings: `SERIAL=1`. A broken suite is killed after 120 s.

Suites (name: scene, about how many checks). A pass prints `N passed, 0 failed` (ui: `ALL PASSED`).
`rules` test_runner 366 · `df` dogfight_test 535 · `touch` touch_test 27 · `ui` ui_smoke · `cards` cards_test 57 · `pool` pool_test 19 · `chal` challenges_test 116 · `holdem` holdem_test 54 (seeded: the same hands every run) · `shell` shell_test 155 · `skate` skate_test 227 (real-time physics, ~10 s).
- To add a suite: add one line to `SUITES` in `tools/run_tests.sh`.
- cards_test prints one harmless "Drawing is only allowed inside _draw" error: the test times `_draw_room()` directly.
- One suite by hand: `godot --headless --path . res://tests/<scene>.tscn --quit-after 30000 -- --fresh`.
- `tests/holdem_stress.tscn` is optional and slow. CI gate (`.github/workflows/web.yml`): `CI=1 bash tools/run_tests.sh` (rules + df + touch + shell + skate).

## Record screenshots / video
```
xvfb-run -a -s "-screen 0 1280x1400x24" godot --path . --rendering-method gl_compatibility --resolution 1280x720 --write-movie /tmp/probe/NAME/f.png --fixed-fps 30 --quit-after FRAMES -- --fresh ARGS
```
Frames come out 1280x720 (the window is WIDE since 2026-11-30; `--resolution 720x1280` makes a tall window that the movie writer CROPS into a zoomed wrong-layout frame; for a tall frame use a temporary `override.cfg` with 540x960). GIF: `bash tools/record_demo.sh NAME FRAMES ARGS` (prefix `xvfb-run -a`). A `.avi` output records sound too. Add `--phone` to get the phone layout on desktop.

Useful ARGS:
- Dogfight: `--dfyaw=DEG` (heading), `--dfat=x,y,z`. `--dogfight --dfwave=N --dfgod --dfdemo=NAME`. Demos: `dragon kami loop roll half immelmann fog beach rings[_slalom|_corkscrew|_loop|_stairs|_figure8|_bigloop|_helix] ringsreplay[_kind] queen queen_attack pilot sky rail ace allies mill boss bossko asteroid koi volcano ko lockon`. Also `--dfseg=Z` (straight into zone Z's level: 0 LAVA TUBES, 1 DEEP SPACE, 2 CLOUD RIVER, 3 SKYLINE, 4 WARP TUNNEL = the hard section, `docs/warp-tunnel.md`), `--dfrailat=N` (start N s into the segment, with `--dfdemo=rail`), `--dfcrashat=7`, `--dfsim=3`, `--dfhold`, `--dforbit=165`, `--dforbitspin=90` (with `--dforbit=0`: the orbit camera turns N deg / s = an in-game turnaround). Demos keep the fixed weather order; real play rolls weather per wave.
- Cards: `--dfcards=lance,flare` (hold cards), `--dfpick[=3]` (the pick screen). Demo `cards`.
- Run end: `--dfrun` (all bases + portals: the RAINBOW GATE opens, `docs/rainbow-gate.md`). Demo `rainbow`.
- HUD: `--safel=N` (fake a left notch; markers must stay on targets), `--dfko=N` (T's KO combo badge at count N, `DfKoBadge`, `docs/ko-badge.md`), `--dfhurt=hp,shield` (T's bar states), `--dfhex` (hex panel with some progress). WIDE HUD (PC + phone) = minimap TOP RIGHT (`WIDE_MAP_K` 1.93, `TOP_RIGHT_PAD`), `DfHexPanel` (the quest screen) `HEX_K` 0.75 under it, flush right (T 2026-12-05); bars bottom centre (1/4 width). Tall phone fallback: bars / [map | hex]. Touch buttons `DfControls.ui_scale` 1.3 wide / 0.8 tall, none on PC (`touch_ui()`). Upright real phone = TURN YOUR PHONE cover + pause.
- SHELL (`docs/shell.md`): `--dogfight --shell=NAME` (menu title montage board_attract pause training over victory initials board credits settings records controls code), `--dfboard` (sample board), `--nosplash`, `--nofocuspause`, `--title` (boot the shell with `--dogfight`; never with `--shell=`). A plain boot = splash -> title with attract demos.
- UI: `--tab=N`, `--playopts`, `--fever`, `--marrow=N`, `--memlog` (MEM lines), `--phone`.
- Cards: `--holdem --hebuy=5 --heauto --fast`, `--cards --bjauto`.
- Full list: `grep -rhoE 'args\.has\("[a-z_]+"\)' scripts/`.

## Web build (T plays here on his iPhone)
- Push to `main` on `MetaRidley-jpg/Cadbeta` → GitHub Actions runs the gate, exports "Web", publishes to https://metaridley-jpg.github.io/Cadbeta/ (~1 min). Check with `gh run list --limit 3` / `gh run view <id> --log-failed`.
- Web uses `gl_compatibility`, threads OFF. Details: `docs/web-build.md`.

## Git
- Branch `main`. Commit with `git -c user.name="Claude" -c user.email="noreply@anthropic.com" commit`. End every commit message with the attribution lines the session gives you.
- Ignored: `build/`, `tools/demos/`, `tools/redraw/backup/`. `*.import` and `export_presets.cfg` ARE committed.

## Known traps (each one cost time before)
- **Test variable names must be unique** inside a test function (GDScript parse error kills the whole suite).
- **A new `class_name`** needs `godot --headless --path . --import` once, or other scripts cannot see it.
- **The renderer's FOV is vertical.** On a portrait phone a "78°" shot is ~60° across. Replay shots give a horizontal FOV and convert.
- **Any folder the game reads by path at runtime** (json, stacks) must be in the Web preset's include filter, or the web build cannot find it.
- **Touch:** controls inside a ScrollContainer are switched to `MOUSE_FILTER_PASS` on `node_added`. A control that needs its own drag must set its filter after `add_child`.
- **Touch tests:** event positions go through `get_viewport().get_final_transform()`.
- **CI grep:** use `"passed, 0 failed"`; `"0 failed"` matches `"10 failed"`.
- **Match state must reset in `DfGame.start()`:** a crash ends the match; anything not reset there (it was `rail_on` / `seg`) leaks into the next match.
- **Demos vs real play:** check `demo == ""` before random systems (weather roll), and `start_demo` resets them.
- **Stack sprites** have their origin at the bottom slice (hit centres, muzzles).
- **Stale baked sprites:** change art or a sprite model → run `bash tools/bake_sprites.sh`, or dogfight_test fails ("all sprite atlases load from fresh art/baked files"). Dev runs still work (they bake live, with a WARN).
- **Per-frame work:** never load, decode or build models in a per-frame path. Profile with `--dfprof` before you guess (the old "16 ms draw cost" was a PNG re-read, not drawing).
- **Speed scaling (`DfPlane.SPEED_K`):** scale speeds AND rates by K, and DURATIONS of motion (launch times) by 1/K, or geometry changes and flight tests fail.
- **World scale (`DfWorld.WORLD_K` 1.5, T 2026-12-06):** a hard-coded 1x world position goes through `DfWorld.wk(p)` (x, z scaled, y kept). `SPEED_K` is 1.4: 1.45+ crashes the loop ring course.
- **Arena is a DIAMOND** (T): `ARENA_MIN/MAX` are in a LOCAL frame turned 45 deg. Always go through `DfWorld.to_local / to_world / clamp_inside / inside / zone_of / zone_center / base_point`; never compare world x/z with `ARENA_MIN/MAX`. Zone 0 = top, 1 = right, 2 = left, 3 = bottom. `AREA_RADIUS` now means zone 0 only.
- **Ring courses must fit under the 300 m ceiling.** A round upright loop maxes out at ~95 m radius. New shapes: run the flyability test (all `DfRings.KINDS`); curves tighter than ~110 m radius crash the pilot.
- **HUD markers are drawn in GAME-VIEW coordinates:** never offset the whole HUD layer (the notch fix did; every marker sat ~110 px off on iPhone). Move edge items only. Beams: use `DfRender._queue_beam` (near-plane clipping, cross-section width), `docs/beams-and-markers.md`.
- **A segment is an INSTANCE:** the open world's enemies wait in `_world_enemies` and the world's timers / boss triggers pause while `rail_on`. Never `enemies.clear()` on the way in or out (bosses were lost).
- **The game clock** (`docs/motion.md`): sim + camera run in fixed ticks (`tick_hz` 30, `?fps=60`); the renderer redraws only when `render_due`. Use `frame_dt` for per-frame effects in DfRender, never the raw delta.
- **The pixel-true HUD** (`DfPix`, `docs/srb2-study.md`): HUD nodes live in `DfGame.hud_vp` (1/3 res, layout in UI units). New HUD text: `DfPix.font()` + `DfPix.size(s)`; lines: `DfPix.w(w)`; never `ThemeDB.fallback_font` or a raw small size. The landscape radio pop-up is in `main._popup_vp` (not `Root/Stage`). Font: `python3 tools/ui/make_pixel_font.py`.
- **The warp track is GEOMETRY** (`DfRender._draw_warp_track`, sorted at INF = the floor), not a shader tube: the path BENDS, and a shader tube can only follow a straight axis. The shader draws only the vortex sky (`seg_floor` 5).
- **Rail camera at high speed:** the camera carries along with the jet before it smooths (`_cam_prev_player`); without it, it lags v/k m behind (a tiny jet in the 3x warp).
- **Draw-list sort:** packed keys (native), not `sort_custom` with a lambda. Contrails: one item per run.
- **The SHELL (`DfShell`, `docs/shell.md`):** DfGame has NO class_name (type it `Node`). The UI is 1280 units tall; the shell draws at U = 2 on touch and lays out in `dsize()` units. Pause is `DfGame.paused` (not a tree pause). `_fit_pixel_hud()` runs first in `DfGame._process` (a pause in frame 1 drew 3x zoomed). A real `start()` resets `Game.radio_quiet` and closes the shell; attract demos set `attract` before `start()`.
- **Pixel italic (`DfPixText`):** slant 1 whole px per font row (1 per 2 rows at s 1). 1.5 or 2 px per row breaks the strokes.
- **Match keys in DfRender `_draw_units` must be unique:** a duplicate key silently sends items to the first branch ("spark" did).
- **Phone frames:** a temporary `override.cfg` with ONLY `window_width_override` / `window_height_override` (1280x592) + `--phone`. Changing `viewport_*` changes the UI base and gives a wrong, 2x-too-big layout. Delete the file after; never commit it.
- **Touch buttons are DRAWN on the pixel HUD (`DfControlsView`) but take taps on `DfControls`:** the view must draw at DfControls' offset (the notch moves DfControls in). Without it every button drew one notch width off its tap area on iPhone ("the buttons are mismapped"). Check taps vs drawn circles with `--safel=120`.
- **Rings are PRISMS** (`DfRender.RING_GEM`, T 2026-12-06): 12 screen-space prism gems per ring, queued as `rgem` items; the hit test is still the DfRings circle. `RING_GEM` false = the torus sprite.
- **The title MONTAGE (`DfShell.MONTAGE`, T 2026-12-06):** clips skip in by sim ticks (`DfGame.attract_clip`); their `at` times fit today's demos: change a demo, re-check its clip frames. Attract worlds reuse a cached map (`DfWorld._map_cache`, one entry): never mutate `map_img` outside `carve()` (it marks the cache dirty).
- **Skate test lanes:** APPEND new cases at the END of `specs` (a mid-list insert moves later lanes; the position-sensitive twin check broke). Keep test lanes near the origin; lanes 2 km out caught mesh seams the in-game park (at the origin) never sees. Test boards spawn a few cm UP: an input held at spawn must never start a trick (a CI-only front flip once failed 32 checks). The CI log shows only the last 40 lines: for a full log, run the suite in a temporary branch workflow.
- **Draw call count:** the card room crashed iPhone Safari at ~14k draw calls; batch with `RenderingServer.canvas_item_add_triangle_array`.

## Open work (see docs/todo.md)
- T phone-tests rings / cyan laser / course gap (slice 16p).
- Dogfight frame cost: fixed in slice 16r (sprites() cache + baked atlases). T phone-tests with `?prof`. Koi draw is the top cost now.
- 4x world: `docs/world-4x.md`. Zone 3 = SKY ISLES (16z built). 16za built; 2026-11-30: a HEX GATE over the pool teleports you to a 40 s `DfSegment` level off the map (`DfGame.rail_*`, `seg`). Next: water hands, the landing saucer, seeds, a Marrow sink. T reference art: `art/ref/` (ignored by Godot and the export).
- Retention = NEMESIS ACES (`DfAces`, `Game.df_aces`), not Marrow (T): rank up only on hard-won kills; beaten aces join as ALLIES after a cleared linear segment (max 3). Zone turrets fire only inside their zone. LANDSCAPE: `main._apply_orientation` (the game fills the screen; the pilot + radio box POPS UP small at TOP CENTRE (Star Fox comm shape, `POPUP_SIZE`) on a radio line, `_radio_popup_tick`; the top HUD keeps `HUD_MAX_W` 760 wide); test with a temporary `override.cfg` window size.
- Enemy AI depth, dogfight-only rewards, more Cadavire in the dogfight, Pinball.
