# The shell: title, menus, pause, run end, records (DfShell)

T (2026-12-03): "Dogfight and yes focus on container items" + "Make a long list with me first".
T (2026-12-03), on the list: "High impact Demos should play on title screen yes all of the above high score board with 3 initials, top 3 are stylized bronze silver golds tell me when you're done thanks".

The dogfight is the product. The shell is everything around a run: boot, title, menus, pause, settings, run end, records and saves.
Code: `scripts/dogfight/df_shell.gd` (`DfShell`), `scripts/dogfight/df_records.gd` (`DfRecords`), `scripts/dogfight/df_dither.gdshader`. Test: `tests/shell_test.tscn` (121 checks).

## Shape
- `DfShell` is one Control in DfGame's pixel HUD layer (`hud_vp`, 1/3 res). All screens are custom `_draw` in the pixel font. No Godot widgets (except a hidden LineEdit for paste on the SAVE CODE screen).
- **Scale:** the UI is 1280 units tall (PC ~2275 x 1280, phone landscape ~2767 x 1280). On touch the shell draws at `U = 2` (`DfControls.touch_ui()`), so rows are ~66 phone px tall. Layout uses design units = size / U (`dsize()`). Whole numbers only: the pixel grid holds.
- **Pause = `DfGame.paused`.** `_process` stops the game clock and the renderer. It is NOT a tree pause (the shell must still run). The rotate cover in main still uses a tree pause and also calls `shell.auto_pause()`.
- **Screens** (`scr`): splash, title (sub: press | menu | board), pause, settings, controls, code, confirm, records, credits, over, victory, initials, board.
- **Input:** keys, game pad (buttons + stick latch), mouse and touch on every screen (`_input`, `_gui_input`, a 150 ms de-duplicate so a touch is not also a mouse click).

## The 42 items (T's list, all built)
| | Item | Where |
|---|---|---|
| A1-6 | Boot splash ("METARIDLEY PRESENTS", 1.8 s), title with the logo, PRESS ANY KEY, menu (CONTINUE / FLY / START ZONE / RECORDS / SETTINGS / CREDITS), attract demos behind the title | `boot`, `open_title`, `_attract_next` |
| A5 | **Attract demos** (T: "High impact Demos should play on title screen"): dragon, bossko (KO replay), warp + prism, rings, mill, queen_attack, rainbow, volcano. 13 s each, silent, no HUD, no radio, no records. After every 2 demos the board shows for 7 s (BEST PILOTS) | `ATTRACT`, `DfGame.attract_run` |
| A4 | Placeholder logo from our pixel font (sunset bands, sheared). **T's art slot:** replace `art/ui/title_logo.png` (any size; drawn at whole-number scale) | `tools/ui/make_title_logo.py` |
| B7-12 | Pause: II button / Esc / P / pad Start. RESUME, SKIP TRAINING (only in training), SETTINGS, RESTART RUN (asks), QUIT TO TITLE (asks, keeps the save). Auto-pause on focus loss, phone lock, tab switch. The run panel: time, score, bases, portals, waves, KOs, cards, allies | `open_pause`, `_draw_pause` |
| C13-25 | Settings (2 columns): SOUND + MUSIC bars (0-10, real audio buses), ASSIST, KO REPLAYS, INVERT PITCH, SHOW FPS, VIBRATION, BUTTON SIZE (S/M/L), BUTTONS ON (left/right swap), SCREEN SHAKE (off/low/full), FLASHES (low/mid/full), PLAY TRAINING, CONTROLS (key / pad / touch table), SAVE CODE, RESET SAVE (asks), BACK | `SET_ROWS`, `Game.df_set` |
| D26-28 | First-run training (8 steps: steer, climb, boost, drift, spin, laser at a still drone, LOCK-ON (3 drones, one chain), GOAL (4 bases + 4 portals); skip in pause). SAFE since 2026-12-05 (T: "Tutorial has holes is broken and the ui is not aligned for the phone"): starts 150 m up, no damage, the ground = PULL UP!, quiet radio; its drones die to the laser only and respawn (T: "Make sure the drone respawns or doesn't die unless it's a laser"). The panel sits at the top, between the score and the map. "RUN N" card at the start. START ZONE choice after the first clear | `DfGame.tut_*`, `begin_run` |
| E29-34 | RUN OVER screen (stats, best ace down or the ace who shot you down, NEW BEST flags). Victory: RUN CLEAR! (rainbow) + a medal by time, then credits, then initials / board. Board: FLY AGAIN / TITLE | `_draw_over`, `_on_victory` |
| E (T) | **High score board, 3 initials, top 3 in gold / silver / bronze** (T's ask): 10 rows in the SCORE RANKING style (below); the top 3 plates are gold / silver / bronze with a medal; your new row blinks with an arrow. Initials: up / down per slot, or type, or tap the arrows. Last initials are remembered | `_draw_board`, `_draw_initials` |
| F35-37 | Records screen (board + runs, clears, best time / score / wave, aces beaten, medals, nemeses). **Mid-run checkpoint** + CONTINUE. **Save code** (copy / paste a text backup) | `DfRecords.snapshot / apply`, `export_code` |
| G38-42 | Dither wipe between screens, menu sounds (ui_move / ui_ok / ui_back), all inputs on all menus, a dark boot splash, the tycoon-cut measure (below) | |

## The score ranking (2026-12-04)
T (2026-12-04): "Score screen closer to this" (a screenshot of an arcade SCORE RANKING screen).
Its mechanics, our art (nothing copied):
- A full-width **red header band** in hard steps, slanted cut marks at both ends, the title (PILOT RANKING / RECORDS) in big slanted blue letters with a light + dark outline.
- **The backdrop (waving tiles).** T (2026-12-04): "Continue work make it look better diagonal blue tiles banner waving in background and seamless scrolling".
  T (2026-12-04), on the first try (a flag on a pole): "It should be one object just the checkered background waving like a banner not a literal banner, much more zoomed in" + "Waves in the background and it scrolls".
  - ONE object: big diagonal blue tiles (a 2-blue diamond checker, 56 art px diamonds, a 3 px light bevel on the top sides, a dark one on the lower sides, a small glint) fill the whole screen.
  - It scrolls along the diagonal with no seam (`TILE_SPEED`, the window wraps on the period) and waves like a flag: thin vertical strips (`STRIP` 4 art px) pull the tiles up / down by whole texels, and each strip takes a flat shade from the slope (`SHADES`: 4 bands, no smooth gradient). The light bands roll across.
  - Cost: the tile texture is built once per screen size (`tiles_tex`, with a 1-period margin for the scroll and the wave); a frame is 1 triangle-array draw (~190 strips on PC).
  - Knobs (`DfShell`): `TILE` 112, `TILE_SPEED` 10, `WAVE_LEN` 0.95 (x screen width), `WAVE_HZ` 0.3, `WAVE_AMP` 9 art px, `STRIP` 4, `SHADES`.
  - First try (cut): a separate flag on a pole with an emblem, over small tiles. T: not a literal banner.
- Per row: a big blue **rank** + a small raised ordinal (1ST, 2ND, ...), **speed lines** into a **slanted plate** with the initials, a big yellow **score**, a purple **grade pill** (+ a star for a clear), the run time, and the **medal** for the top 3.
- T's earlier ask stays: plates 1-3 are **gold / silver / bronze**; 4-10 are red; empty rows are dim.
- **Grade** (`DfRecords.grade`): a clear = S / A / B by its medal time; no clear = C (6+ of 8), D (3+), E.
- A phone shows **5 big rows per page**: your page, or the pages in turn (the page shows in the band).
- The letters: `DfPixText` (`scripts/dogfight/df_pix_text.gd`) builds text from our pixel font into a cached texture: s x s blocks, colour bands, a light top edge, a 1 px slant per font row, outlines, a hard shadow. Styles: title, rank, name, score, dim, pill. Letter size steps with the room: s 3 (PC), 2 (phone), 1.
- **Row sizes.** T (2026-12-04): "1st should be bigger and gold, 2nd should only be slightly bigger, 3rd same size".
  - 1st: a row 1.4x tall (`ROW_W1`), letters one size step up (s + 1), a GOLD rank number (`rank_gold`), a wider plate. The step up is used only if the row is wide enough (`room`: 700 / 1000 / 1450 units for s 2 / 3 / 4); else the 1st keeps the size and is only gold + taller (the PC RECORDS screen and the phone RECORDS screen).
  - 2nd: a row 1.15x tall (`ROW_W2`) and a 2nd dark outline on its letters (`rank_h`, `name_h`, `score_h`). Letter sizes step in whole font px only, so "slightly bigger" is a heavier outline + a taller row, not a bigger letter.
  - 3rd and lower: unchanged. The 2nd and 3rd rank numbers stay blue.
- Trap found: a slant of 1.5 or 2 px per font row breaks the strokes (a 3 px stem keeps 1 px of overlap). 1 px per row (1 per 2 rows at s 1) keeps every stroke joined.

## Knobs
- `DfShell`: `ATTRACT` (demo list), `ATTRACT_T` 13 s, `ATTRACT_BOARD` 2 (the board after every N demos), `BOARD_SHOW_T` 7 s, `MENU_IDLE_T` 30 s (menu falls back to the title), `SPLASH_T` 1.8, `WIPE_T` 0.42, `INPUT_DELAY` 0.18, `ROW_H` 66.
- `DfRecords`: `BOARD_N` 10, **`GOLD_T` 20:00, `SILVER_T` 35:00** (guesses; T tunes after real runs), `SNAP_V` 1.
- `DfGame`: `VICTORY_AT_HARD` = true (catching the prism wins the run **until the final boss exists**, 1.0 item 6), `SHAKE_K`, `FLASH_K`, `btn_k()`, `PAD_DEAD` 0.2, `ATTRACT_SEED` 5.
- Board order: score, then the win flag, then time.

## The checkpoint (mid-run save)
- Keeps: world seed, run number, bases, portals, cards, boss flags, score, kills, KOs, waves, time, HP, shield, allies, aces, position, heading.
- Saved on: a wave start, a base taken, a portal cleared, a card pick, pause, focus loss, web `visibilitychange` / `pagehide`.
- Cleared on: run over, victory. QUIT TO TITLE keeps it (CONTINUE on the menu).
- **It is progress only:** live enemies and a boss mid-fight are not saved. A reload starts the next wave.

## Save code
`"CDV1:" + base64(deflate(JSON of the save))`. The import checks the text (regex + length) before it decodes. Safari can delete web storage after 7 days away: the code is the backup.

## Tycoon cut (item 42, measured, not done)
- Tycoon-only files: scripts ~0.35 MB of source, gallery + card-table art ~0.1 MB imported. Total ~0.5 MB.
- The web download is mostly the engine (`index.wasm`, tens of MB). Cutting the tycoon saves ~1%. **Recommendation: do not cut it for size.** A bigger gain (not measured): a custom engine build without 3D.

## Debug flags
`--dogfight --shell=NAME` (menu, title, board_attract, pause, training, over, victory, initials, board, credits, settings, records, controls, code), `--dfboard` (a sample board), `--title` (boot the shell with `--dogfight`), `--nosplash`, `--nofocuspause`.
Do not combine `--shell=` with `--title`: the boot runs after `debug_open` and covers it.

## Fixes found on frames
- An empty board showed plain rows: the top 3 plates now always show (the style is the first thing you see).
- The board on the title covered the logo: wide screens put the logo left and the board right; a phone shows the board alone.
- Your own row was orange (read as bronze): now a yellow frame.
- Big initials lost their lower half (the bevel was as wide as the stroke): a 1 px bevel.
- Phone: the victory and controls screens overflowed (640 design units tall): compact spacing.
- An old renderer bug: two draw items shared the key "spark", so hit sparks went to the prism-sparkle draw (25 script errors in attract). The prism key is now "pspark".
- A real match never starts under a shell screen (`DfGame.start()` clears the quiet radio and closes the shell).

## Risks (hostile audit)
- No real phone test yet of the menus, touch sizes, Safari focus / pagehide events, or the iOS clipboard (the paste field is the fallback).
- The medal times are guesses. A run is long (4 bases + 4 portals + warp): real times may all be bronze.
- The checkpoint is progress only: quitting mid-boss gives the boss back at full HP. Players can see this as lost progress.
- `VICTORY_AT_HARD` makes the prism the ending. When the final boss is built, move `_win()` there.
- The board is local only (per device, per browser). No server, no cheating defence, no sync.
- Attract demos run the full renderer on the title: the same cost as play on a phone.

## ARCADE MONTAGE (2026-12-06)
T (2026-12-06): "More 3d and a title screen demo that shows 2-3 second demos in many scenes like an arcade screen".
- The title loop is now: the LOGO demo (`ATTRACT_T` 8 s, was 13) -> the MONTAGE (`MONTAGE_RUN` 8 clips, hard cuts) -> the board (`BOARD_SHOW_T` 7 s) -> a wipe -> the logo demo again. Each pass goes on down the clip list, so all 18 clips show in ~3 passes (~35 s a pass).
- `DfShell.MONTAGE`: 18 clips, each `{d | seg, at, t, cam, side, n}`: the demo (or a segment level 0-4), `at` = s run on to the action, `t` = s on screen (`CLIP_T` 2.5, some 2.2), the cinematic shot (see CINEMATIC SHOTS), the caption. All 5 levels, all 4 bosses, the rings, the volcano, lock-on, kamikaze, asteroid, koi, the sky isles.
- "More 3d": every clip now flies a cinematic shot (2026-12-07, below): the sprite stacks turn in 3D.
- A cut: `DfGame.attract_clip(c)` = `attract_run` + run on `at` s (sim ticks only, no frames drawn; it stops at a crash or a KO replay). A segment clip jumps in as `--dfseg=Z --dfrailat=AT`. The screen is black for `CUT_FLASH` 0.07 s (it hides the run-on frame).
- Caption: "DEMO" + the scene name, bottom left (gold metal type), "PRESS ANY KEY" / "TAP TO START" blinks bottom centre. No logo during the clips. Any key / tap = the menu (as before).
- MAP CACHE (`DfWorld._map_cache`): the cut used to cost 360-520 ms (desktop), almost all of it `world.build()`'s 2048 x 2048 ground-map loop, for the SAME attract seed every time. Now the attract world keeps its map bytes + texture (ONE entry); a cut costs 8-107 ms. A real run frees the cached texture (iPhone memory); an asteroid crater marks it dirty (the bytes stay clean).
- Picked by probe frames: rainbow + allies were dropped (the gate / the wingmen never read in 2.5 s); dragon 8 s in, rings 1.5, mill 10, gunship 19 (ends on BOSS DOWN), koi 1.5 (was 7: see below), asteroid 5 (was 3).
- Debug: `--dogfight --shell=montage` (straight into the clips).
- Tests: shell_test 131 -> 155 (logo -> clips -> board order, 8 clips then the board, a cut < 350 ms with the map cached, every clip 2-3 s and flies its time, all 5 levels on the rail, a key opens the menu, no records touched).

### Risks (hostile audit)
- A phone is ~3x slower: a cut may stall 100-300 ms. The black flash hides one frame, not 300 ms. Phone-check the title with `?prof`.
- Skip-in times are tuned to TODAY's demos. Change a demo's script and its clip can show empty sky. Re-run the probe (frames per clip) after demo changes.
- 2.5 s cuts with captions are busy over a calm title; arcade attract loops often hold each scene longer (5-8 s). If it reads as noise, raise `CLIP_T`.
- +16 MB of RAM held for the cached map bytes, all session.

## CINEMATIC SHOTS (2026-12-07)
T (2026-12-07): "Use cinematic shots for everything in the video also".
- Every montage clip AND the logo demo fly a live cine shot: `DfGame.cine_shot(kind, side)` + `_cine_camera(dt)` (called first in `_update_camera` when `attract and cine != ""`). The shots are a live version of the KO replay director's (`DfReplay`): `side`, `front`, `into_frame` (a fixed camera the jet flies past), `low`, `chase`, `orbit`, `overhead`, `two` (a two-shot: the jet in front, the subject behind).
- Two-shot subject (`cine_subject()`): the gunship / the Queen / the dragon head / the mill sails / the falling rock / the koi head. It holds the LAST subject spot when the subject dies, so the camera does not jump mid-shot. A far subject may not turn the jet out of frame: the jet stays inside 60 % of the half-frame.
- Each clip picks its shot in `DfShell.MONTAGE` (`cam`, `side` = +1 / -1 for the left / right side). The logo demo cycles `LOGO_SHOTS` (orbit, side, front, low) and looks ABOVE the jet (`LOGO_LIFT` 0.45 = `DfGame.cine_lift`): the jet flies under the logo and the PRESS ANY KEY line, not behind them.
- Knobs: `CINE_D` 32 m (open world), `CINE_D_RAIL` 24 m (segments), `CINE_MIN` 30 m, `CINE_TURN` 2.5 (how fast the shot heading follows the jet: loops do not whip it), `LOGO_LIFT`.
- Bugs found on frames (each now has a check in shell_test):
  - **The jet vanished in every segment shot but the overhead.** A camera nearer than ~28 m makes DfRender's sprite NEAR CLIP drop the jet (more than 6 screen px per sprite px). `CINE_MIN` 30 m pushes every shot out (not `into_frame`: there the jet flies past the lens on purpose). The rule is now one function, `DfRender.near_clipped()`, and the test calls the same function.
  - **The skip-in (`at`) never ran for 2 clips** (since the montage slice): the skip stopped when the state was not "wave". The asteroid demo starts in "intro", the koi demo drops to "break" in tick 1. Now it stops only on a crash, a run end or a KO replay.
  - **The ASTEROID clip had no asteroid:** the demo drops the rock only in wave 5 (`--dfwave=5`), the title runs wave 1. An attract run now drops it in the demo, faster (`ATTRACT_ROCK_T` 7 s, not 18 s), so the clip skips only 5 s (116 ms, not 221 ms at a 16 s skip) and shows the impact.
  - **SKY KOI was a white screen:** at 7 s the koi demo has climbed over the 300 m ceiling (white sky). It now starts at 1.5 s (the blast by the koi lands in the clip).
- Tests: shell_test 155 -> 159 (every clip is a cine shot with the jet on screen and not near-clipped, every demo clip skips to its `at`, the ASTEROID clip has the rock, `attract_run` clears the shot). Each check was run once against the old code: it fails there.
- Video: `build/cine_montage.mp4` (52 s: 8 clips, the board, the logo demo, 8 more clips).

### Skip camera fix (2026-12-09, T: "Optimize")
- The skip-ahead (`attract_clip`) no longer runs the camera each skipped tick while a cine shot is on; the shot is placed ONCE at the clip start (`_update_camera(0.0)` after the skip). Before, `into_frame` fixed its camera where the jet was at demo time 0 (RING COURSE: 73 m behind the jet), and the 2.5 s shot moves (side drift, overhead crane) were over before the clip showed.

### Wide shots (2026-12-07)
T (2026-12-07): "A few wider shots it's almost there".
- New shot `wide`: high and far (`CINE_WIDE` 110 m, `CINE_WIDE_RAIL` 64 m in a segment), a 70 deg lens, looking ahead of the jet (or between the jet and the boss). The jet sits small and low; the scene fills the frame. The jet stays inside 60 % of the half-frame.
- 5 of 18 clips are wide: THE VOLCANO WAKES, ISLANDS, CLOUD RIVER, IMMELMANN (the whole loop trail reads), SKY ISLES. Video `build/cine_montage_wide.mp4`.

### Risks (hostile audit)
- The near clip is a renderer rule, the cine distance is a camera rule. Change `m_per_px` of the jet (new art) and 30 m may again be too near. The test catches it (it calls `near_clipped`), but only at 1 s into each clip.
- Shots are checked at ONE moment per clip. A shot can still pass through a cloud or a wall later in the clip. The frame sheet is the real check: re-run it after demo or shot changes.
- A segment `side` / `low` shot at 30 m can sit OUTSIDE the tube walls (the lava tube, the warp track). It reads well today because the walls are see-through at that range; a solid wall pass would hide the jet.
- Cine shots are a fixed camera grammar: 18 clips with 8 shot kinds repeat. An arcade attract loop often uses ONE strong camera language; T may prefer fewer kinds.
- A cut still runs up to 19 s of sim (the gunship). On a phone that is the stall to measure first.
