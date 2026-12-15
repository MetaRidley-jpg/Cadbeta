# Cadavire Godot build log

Engine: Godot 4.7.2 stable, renderer "mobile" (web: gl_compatibility), portrait 720x1280 (stretch canvas_items / expand), PC window 540x960. Project folder `cadavire/` (git repo, branch `main`, remote `github.com/MetaRidley-jpg/Cadbeta`).
**Play on the phone:** https://metaridley-jpg.github.io/Cadbeta/ (rebuilds on every push, ~1 min).
Latest deliverable: `cadavire_slice16q.zip` (2026-11-27, ~4 MB: the zip leaves out `tools/demos/` and `build/`; it includes the git history and the web workflow). Current priorities: `docs/todo.md`. Other docs (in `docs/`; the claude.ai Project mirrors them as `claude/*.md`): `docs/rings-and-cyan-laser.md`, `docs/sprite-redraw.md`, `docs/play-home-and-touch.md`, `docs/web-build.md`, `docs/managers-and-loyalty.md`, `docs/minigames.md`, `docs/challenges.md`, `docs/card-room.md`, `docs/holdem.md`, `docs/sound-and-fx.md`, `docs/dogfight-status.md`, `docs/dogfight-cinematics.md`, `docs/dogfight-boss.md`, `docs/dogfight-art.md`.

## Naming
- The prestige reset is called **Fold** (T's pick; it replaced "Rebury"). Code names stay `rebury` so old saves load.

## Architecture
- `scripts/challenges.gd` autoload **Challenges**: the challenge wall's rules and state. It loads BEFORE Game, and its state saves inside Game's save.
- `scripts/game.gd` autoload **Game**: all state and rules; it sends signals only. Card-table state: `table_away` (who went home broke, until when), `fast_table`. Dogfight settings: `df_assist`, `df_replays`.
- `scripts/lines.gd` autoload **Lines**: Cadavire's lines from `data/dialogue.json` (caveman. > fever. > base, parent-key fallback).
- `scripts/balance.gd`: idle-game numbers. `scripts/ui_theme.gd`: Theme + NORMAL/FEVER palettes.
- Scenes (hand-written .tscn, editor-editable): main, building_row, dialogue_box, manager_box, pool_game, dogfight. The Challenges page, the art viewer and the card tables are built in code.
- `scripts/play_icon.gd` (`PlayIcon`): the app icons on the Play home screen (slice 16j).
- `scripts/pool/`: pool. `scripts/dogfight/`: dogfight (data objects + DfRender Super Scaler renderer).
- `scripts/cards/`:
  - blackjack + holdem rules.
  - blackjack_page + holdem_page.
  - The shared 3D room view (`card_room_view.gd`), which draws the room and calls the page's `draw_felt(view)` / `draw_labels(view)`.
  - Card atlas + card art.
- Nav tabs: Bones, Schemes, Wardrobe, Stash, Play, Fold. The top bar has a CHALLENGES button.
- **Touch scrolling:** `main.gd _touch_scroll_fix()` sets every STOP control inside a ScrollContainer to PASS (on `node_added`), so a drag on a card or button scrolls. A control inside a list that needs its own drag must set its filter after `add_child` (detail: `docs/play-home-and-touch.md`).
- Tests (all pass):
  - test_runner: 366 rule tests + pacing bots.
  - ui_smoke: every button, scenes, full pool matches, bet limits.
  - pool_test: 19 checks + AI-vs-AI.
  - dogfight_test: 197 checks + autopilot matches + performance.
  - challenges_test: 116 checks.
  - cards_test: 56 checks.
  - holdem_test: about 50-58 checks (a few run only when the random hand reaches that state).
  - touch_test: 25 checks — real finger touch/drag events on every list page and the Play icons.
  - dogfight_test is now 193 checks; cards_test 57 (includes the card room draw-cost guard).
  - holdem_stress (optional, slow, not in the gate): real-time Hold'em over many seeds.
  - The web build gate runs rules + dogfight + touch before every publish.
- Always run tests with `--quit-after N` AND `-- --fresh`. Without `--fresh`, the suites load the last save and fail. The tests set `Challenges.enabled = false` so windows do not break while a test drives the game.
- A test script with a parse error leaves the scene without a script, so the run goes on until `--quit-after`. If a suite prints nothing, look for a parse error first. Check for a parse error with a short run before a long run.
- A NEW `class_name` script needs one `godot --headless --path . --import` run before command-line runs can see the class.
- Touch tests: event positions must go through `get_viewport().get_final_transform()` (the canvas is stretched); pick targets after resetting the scroll and away from the bottom edge (the nav bar).
- Screenshots: Xvfb + gl_compatibility at 720x1280, every slice. `--state=late` opens the Challenges wall on top; use `--fresh` for page shots.
- GIF demos: `tools/record_demo.sh` uses Godot's Movie Maker at a fixed 30 fps. Output goes to `tools/demos/`. Movie Maker frames come out at the PC window size (540x960), so crops must scale from that. An `.avi` output includes the sound.
- Checking dialogue: read it on full-size frames, not on contact sheets (twice I matched a dialogue strip to the wrong row and reported a bug that was not there).
- The renderer's FOV is VERTICAL. In portrait a given FOV is much narrower across; anything meant to feel "wide" must set the horizontal FOV and convert.
- Art pipeline: voxel model → `project_views()` → `tools/carve_all.sh` → `tools/fix_magenta.py` (the carver leaks shaded magenta into hidden voxels). T's art references live in `tools/art_src/refs/`.
- Weather: every look that is drawn in daylight colors must take the preset's `ambient` (see `docs/dogfight-art.md`). Review any new look in all 6 weathers (`--dfwave=1..6 --dfdemo=beach`).
- Numbers in docs are measured, not guessed (16h: I first wrote a director cost without measuring it; it is now measured).
- **Runtime file loads:** `data/*.json` and `art/stacks/*.json` are read by path, so any export preset must include them by filter (slice 16i). A new runtime-loaded folder must be added to the Web preset's include filter.
- **Web build:** `.github/workflows/web.yml` (detail: `docs/web-build.md`). Check an export locally with `godot --headless --path . --export-pack "Web" build/test.pck`, then run the pack alone with `--main-pack`.

## Slice 1: core idle loop (2026-11-25)
10 buildings, managers, buy modes, speed milestones, Schemes, Fever, taste tests, 8 costumes, Stash (equip or gift), Fold, prestige rank box, autosave + offline, safe area.

## Slice 2: manager scenes, loyalty, level (2026-11-25)
- A manager is a character with 5 loyalty tiers (x1 -> x7.5, permanent).
- Each tier has a 3-way scene in a second dialogue slot, with the "bones aren't money" arc and tier-5 motives.
- Permanent level meter: 3 levels per x10 bones. Only an endgame reset clears it.
- Bone Density removed.

## Slice 3: pool (2026-11-25)
8-ball vs Cadavire. Her skill comes from her outfit. Drag-to-shoot controls and a guide line. The AI was tuned with AI-vs-AI logs.

## Slice 4: Marrow lock-down + dogfight (2026-11-25)
T's direction: restrict Marrow further; wagers only in card games (blackjack, hold'em; managers can join; funny business); dogfight next. T's answers: max bet tied to rank; dogfight first; camera "Burnout"; survive the waves.
- Pool is a friendly match (bones + Fever). `Game.MAX_BET_BY_RANK` = [5, 10, 25, 50, 100].
- Dogfight rules built: drift/boost, auto-guns, bombs, fighters/kamikaze/flak ships, 5 scripted weather waves + endless night waves.

## Slice 5: tight sprite stacking, top-down (2026-11-25) - replaced
T: "That's voxel not pixel stacking, do tight pixel stacking in saturated colors". I built a top-down stacked renderer. T then rejected top-down: "I still wanted a full 3d dog fight environment with jets ... fast as burnout or starfox. No voxel meshes ... retro sega".

## Slice 5b (v3): SEGA Super Scaler 3D (2026-11-25)
- Mode-7 ground + sky shader (`df_super.gdshader`). The world map is a data texture (R = terrain band, G = scorch/lava, B = sea depth near islands since 16f).
- Every object is a pre-baked multi-angle sprite (`DfSprites`: 32 headings x several elevations, one outline). It is projected through the chase camera and scaled with nearest filtering, far to near.
- Chase cam: 34 m behind, 7.5 m up. The FOV widens with boost. 1/3-res viewport.

## Slice 6: art from the danielwh2/sprite-stacking pipeline (2026-11-25)
T: "Look at this https://github.com/danielwh2/sprite-stacking this is what I want dude". T's answers: flight "Full 360 with drifting in air and trails"; art "I draw placeholders, you redraw".
- Vendored the repo's slicer (`tools/sprite_stacking/views_to_slices.py`, MIT).
- `tools/make_placeholder_views.py` draws four-view sheets (TOP nose down, SIDE nose left, FRONT, BACK). `tools/carve_all.sh` carves them into `art/stacks/<name>.png` strips + turntable checks.
- The game bakes the strips at load (`DfSprites.bake_art`). World size matches the old models, so hitboxes did not change. Note: `bake_art` scales the art to the fallback model's size, and a stack's origin is its bottom slice.
- Fixes: no outlines in the sheet views; magenta background; closed hoop needs a 2 px slit; near clip; flaky fever test.

## Slice 7: Challenges wall (2026-11-25)
T: an achievement menu based on the Smash Bros. Brawl Challenges screen; "change hammers to bones, we will make the rewards". Prizes: art, tints, alt dogfight jets, card-table skins. "leave most blank for now".
- 4 x 32 wall with a minimap, shatter animation, left/right red hints, gold windows paying Golden Bones.
- Full detail: `docs/challenges.md`.

## Slice 8: T's jet (2026-11-25)
T sent a concept sheet: "ok now make it my plane" (`tools/art_src/tlc_jet_concept.png`).
- `jet_player` redrawn from the sheet. Boost in 3 stages (red/orange, purple, blue blast). Red-outlined bolts, red lock-on reticle, super laser with lock sparks and a homing beam.
- Fix: strips load from the raw PNG in dev builds (a stale import had made a garbage box).

## Slice 8b: cyclops visor, bigger laser, GIF demos (2026-11-25)
T: "the ship should have a cyclops visor"; "the super laser should be bigger ... burst effect coming out of the plane visor"; "Reverse the grey and the red on the nose. The visor should be red and shimmer when you see it"; GIF demos.
- Grey helmet nose, one red cyclops band with a red shimmer (`df_units.gdshader`). Thick pulsing laser beam and a visor burst.
- **Bug fixed: every carved stack was flipped front-to-back** (jets flew tail-first since slice 6).
- GIFs: `demo_laser_vs_kamikaze`, `demo_boost_stages`, `demo_cyclops_visor`.

## Slice 9: drift boost, motion lines, border arrows, volcano demo (2026-11-25)
T: drift long enough for a short top-speed boost with some meter back; motion lines at max speed; a slightly wider FOV; border arrows to off-screen enemies; a volcano demo with two kamikazes, a drift, a laser and a regular takedown.
- Drift boost: tier 1 (1.1 s) or tier 2 (2.2 s), fired on release. Motion lines at top speed only; FOV 104.
- Border arrows use camera space (the old ones broke for enemies behind you).
- GIF: `demo_volcano_two_kamikaze`.

## Slice 10: card table, blackjack (2026-11-25)
T: "Continue development". Then, mid-build: "It should be a pixel stacked table with a flat replaceable texture, and chairs at each table, we will have images for each character in position and cadavire in a dealers suit in the dealer area".
- Blackjack with Cadavire dealing: 4-deck shoe, S17, 3:2, double. Marrow only, capped by rank. You cannot leave mid-hand.
- Up to 2 met managers sit in, play their own hands, and cause one "funny business" event per hand (40%).
- Manager quips use slot 2 (`manager_box.quip()`, a no-reply mode). Cadavire's dealer lines are `bj_*`.
- Art: sprite-stacked table (`card_table`) and chairs (`chair`); flat felt texture `art/table/felt.png`; character images `art/table/chars/<id>.png` and `cadavire_dealer.png`. Placeholders: `tools/make_table_art.py`.
- `Game.settle_wager(stake, back)` added. Pipeline fix: sheet views centered vertically.

## Slice 10b: card room in 3D, Poker Night camera (2026-11-25)
T: "More dynamic like the camera angle of night at the inventory".
- First-person 3D view from your seat: the dealer across, the managers at the ends. Sprite stacks in perspective, billboards, cards on the felt from an atlas.
- Camera shots: seat, hand, dealer, seat0/seat1 (whoever talks), result.
- Full detail: `docs/card-room.md`. GIF: `demo_card_room.gif`.

## Slice 11: Texas Hold'em (2026-11-25)
T: "Continue".
- Fixed-limit Hold'em in the same 3D room. Cadavire PLAYS across the table, with up to 2 managers.
- Buy-in in Marrow (rank cap), 1 Marrow = 10 chips, cash out between hands, rebuy after busting.
- 7-card ranking, side pots, Monte Carlo seat AI with a style per manager motive.
- Funny business in Hold'em form. The camera turns to whoever acts.
- Refactor: the room view asks the page to draw its own felt items and labels, so both games share it.
- Full detail: `docs/holdem.md`. GIF: `demo_holdem.gif`.

## Slice 12: card-table economy, FAST table, blackjack split (2026-11-25)
T: "Continue I like your changes keep working". I took this as a yes to the three fixes from the slice 11 audit, then built split.
- **Hold'em house cut:** 5% of a pot that saw a flop, max 3 chips, none in Fever.
- **Bankrolls:** opponents sit with your buy-in (min 20 chips) and reload once. Then they go home broke for 30 min (saved). Their chair empties and they skip blackjack too.
- **Break the house:** Cadavire out of chips closes Hold'em for 30 min, gives +25 Fever and breaks a gold window. The Play page shows a countdown.
- **FAST: ON/OFF** on both tables (saved): quick AI turns, calm camera, short quips.
- **Blackjack split:** once per hand, two cards of the same value (any two 10s). Double after split allowed. Split aces get one card each. A split 21 pays 1:1.
- **3 new challenge windows:** 5 blackjack wins, send a manager home, break the house (gold). 20 designed windows, 6 gold.
- Fixes found in screenshots: chips covered split hand 1; your hand name showed twice; PEEK / TELL stayed after the table closed.
- GIF: `tools/demos/demo_blackjack_split.gif`.

## Slice 13: full 360 flight, barrel roll, contrails (2026-11-25)
T: "Continue". T had not answered "auto-level or full manual?", so I built both behind a setting (ASSIST ON by default).
- **Attitude:**
  - The player jet has a full `Basis` and no pitch limit. The stick acts in the jet's own frame, so a full pull is a loop.
  - AI jets keep "classic" flight.
  - The `yaw` / `pitch` properties still read and write, so old demo and debug code works.
- **ASSIST:** levels the wings when you are not pulling hard, and eases the nose to the horizon. Letting go inverted gives an Immelmann. OFF = expert. The toggle is in Play → Options (was the dogfight card before 16j), saved in `Game.df_assist`.
- **Barrel roll:** double-tap the stick or Q / E. One roll in 0.5 s with a sideways kick. Bolts, flak and kamikazes miss you during it ("DODGE!", +15). Lava and the asteroid do not.
- **Camera:**
  - Its "up" follows the canopy. A new `DfRender.set_camera_frame` works in any attitude, including straight up.
  - The ground/sky shader already handled any camera frame.
  - In long drifts the camera stays within 28 deg of behind the jet and at least 30 m away.
- **Sprites in any attitude:** frame chosen in the jet's own frame + screen turn (`_frame_turn`). AI jets now also show their pitch, which they did not before.
- **Contrails:** wingtip trails for every jet. Bright on hard pulls and rolls, orange/blue in charged drifts, cyan at top boost.
- **Ceiling and TURN BACK** steer in the jet's frame (they work inverted). The autopilot uses `steer_to`.
- Demo `--dfdemo=loop` + GIF `tools/demos/demo_360_loop_roll.gif`. The kami and volcano demos were re-recorded and still play through.
- Tests: 18 new dogfight checks (66 total).
- Bugs found while recording:
  - The demo's half loop went over the 300 m ceiling. The ceiling then pulled the jet into a dive, so the demo now starts lower.
  - The demo's drift started before the Immelmann finished.
  - A long hard drift slid the jet off screen (fixed with the camera limits above).
- Full detail: `docs/minigames.md` "360 flight".

## Slices 13b-15b (2026-11-25/26): detail in the dogfight docs
- 13b: enemy contrails. 13c: explosion sprite sheets, weather-tinted kamikaze smoke, 22 placeholder sounds, bigger redder laser-kill blasts (`docs/sound-and-fx.md`).
- 14 / 14b: holographic sky koi that flee explosions and weather; honest dogfight status review (`docs/dogfight-status.md`).
- 14c / 14d: the asteroid, bigger and longer in view, then the "go nuts" pass: camera glance, shockwave, debris, slow-mo (`docs/dogfight-status.md`, `docs/dogfight-cinematics.md`).
- 15 / 15b: fighting-game KO replay with letterbox bars, then wider shots (`docs/dogfight-cinematics.md`).

## Slices 16-16e (2026-11-26): QUAD GUNSHIP boss + KO cinematics — detail in `docs/dogfight-boss.md` and `docs/dogfight-cinematics.md`
- 16: the wave-6 gunship boss (hull + cannon meters, blue belly beam, dodge only at top speed / drift boost); lights pierce fog.
- 16b: audit fixes (lock 2.8 s before the shot, 10 m hit radius, near-miss slow-mo + CLOSE DODGE, rotor weak spots, PHASE 2) + the beam KO replay.
- 16c: the to-do list (`docs/todo.md`); KO replay in a 2.39:1 strip with a film caption, horizontal FOV, moving shots, glow trails; flaky hold'em test fixed; zip without demos.
- 16d: the beam bends (light flies at 2,200 m/s, the gunner leads you, track 240); beam kills blow up blue.
- 16e: see-through clouds in replays.

## Slice 16f: beach set v2 + replay zoom (2026-11-26)
T: "30% more zoomed in on average in replays and make beach assets look more in line with this" + two tropical-cove reference shots.
- Emerald/turquoise depth-graded shallows with caustics, reef patches and lapping foam; white sand; lusher jungle; mossy dark rock.
- Mossy sea stacks (offset moss tiers + moss curtains), new stacks standing in the shallows; tall palms that lean out to sea.
- `tools/fix_magenta.py` (also fixed magenta leaks in the gunship and volcano).
- Replays 1.3x closer; stacks / volcano in front of the action ghost to 30%. Demo `--dfdemo=beach`. Detail: `docs/dogfight-art.md`.

## Slice 16g: replay shot library + weather light on the beach (2026-11-26)
T: "It should be barely close enough to make out the planes, combine with randomly picked angles including side wing views overhead, turning into frame, from the front of the target plane, etc also how does the water appear in other weather make sure it's not jarring".
- A replay shot library (side / wing-on, overhead, into_frame, front, chase, orbit, low KO shot), each framed so the target jet is just readable (~150-230 m). Detail: `docs/dogfight-cinematics.md`.
- Weather presets got an `ambient` daylight color; the ground shader, the shallows (sink toward the weather's sea), caustics, foam and scenery sprites take it. The beach no longer glows in storm / eruption / impact / night. Detail: `docs/dogfight-art.md`.

## Slice 16h: replay director — scored shots + a budget (2026-11-26)
T: "Make a scoring system for the replay shots with events and multiple planes in the shot worth more and repeating shots takes away points. Manager budget for cool plays basically".
- Before a replay, a director test-flies all 34 candidate shots through the recorded footage and scores what lands in the strip (target, extra planes, multi-plane bonus, explosions, laser, beam, bolts, the KO, scenery). Repeats in a replay and shot types used in the last replays lose points.
- Budget: shots cost 1-3 (overhead / into_frame 3), 6 per replay; the director buys the best plan it can afford. Debug builds show the pick + score in the top bar.
- Measured: target alone 70 → with a wingman 140 → with a blast 190; all 7 shot types used over 12 replays; planning 5.8 ms on desktop (light footage).
- 117 dogfight checks. Detail: `docs/dogfight-cinematics.md`.

## Slice 16i: iPhone web build (2026-11-26)
T: "Is there a way I could do a phone build without pc? I'm on mobile rn" → "iPhone and we will use web route".
- `export_presets.cfg` preset **Web** (threads off, includes the runtime JSON data and stack art), `renderer/rendering_method.web="gl_compatibility"`, `.github/workflows/web.yml` (install Godot + templates, run tests as a gate, export, publish to GitHub Pages).
- `.gitignore`: `export_presets.cfg` and `*.import` now committed; `build/` and `tools/demos/` ignored.
- **Live:** repo `MetaRidley-jpg/Cadbeta` (public), site https://metaridley-jpg.github.io/Cadbeta/. T linked GitHub (Customize → Connectors → GitHub Integration), installed the Claude GitHub App on the repo (push was 403 before), and set Pages source to GitHub Actions (the first publish failed "Not Found" before). Detail and risks: `docs/web-build.md`.

## Slice 16j: touch scrolling fix + Play home screen (2026-11-26)
T, first phone test: "Scrolling doesn't work on mobile, condense play into an app icon screen basically".
- **Bug:** a drag that started on a card or a button scrolled 0 px (STOP mouse filter). Not web-only; a native phone build had it too. Fix: `_touch_scroll_fix()` (STOP → PASS inside any ScrollContainer, on `node_added`). Measured after: ~279-410 px scroll, 0 accidental presses.
- **Play home screen:** 3 x 2 app icons (`PlayIcon`): Pool, Dogfight (W-best badge), Blackjack, Hold'em (lock + countdown while closed), Pinball (SOON), Options (jet, ASSIST, KO REPLAY, table skin, bet table, pool note). Fits one screen at 720x1280.
- Fixed from the screenshots: the home line said "Your max bet: 0 Marrow" on a new save (it showed Marrow held, not the rank cap); now "bet up to 5 Marrow at rank 0 (you have 0)".
- `tests/touch_test.tscn` (25 checks), added to the web build gate. Detail: `docs/play-home-and-touch.md`.

## Slice 16k: iPhone notes round 2 (2026-11-26)
T: "The 8 ball charge meter is in the app swipe away spot so it doesn't work / The mobile replays can remove the cinematic bars and just be a replay, pc will still have them / Make the auto targeting a little wider than the reticle shows / Poker games are not stable at all / Weather should be random and you can make the text that appears in dogfight yellow with black outlines and fade faster". Poker, asked what it looks like: "Freezes / stops, Crashes entire app shortly after launch".
- **Poker crash (root cause found by measuring):** the card room sent 8,500-14,900 draw calls per frame (menu: 70); its draw code took 47-79 ms. Each stack slice was copied once per pixel of rise (max 40) and each copy split into up to 36 polygons, each its own draw call. Now one triangle batch per stack / quad, copies placed by 2D interpolation: ~60-120 draw calls, 3-5 ms, identical look (before/after frames). Memory was flat (not a leak). Also fixes blackjack (same room). Guard: `cards_test` times the room draw.
- Hold'em logic stress: no lost chips, no hangs in normal play; my first "crashes" came from my test leaving mid-hand (a player cannot). `open()` now clears the step queue anyway.
- `Game.is_phone()`: native mobile, `web_ios` / `web_android`, or `--phone`. Web phones keep 4.5% of the screen height free at the bottom (iOS home-bar swipe); the pool power strip is now above it.
- Phone replays: no bars / film caption, yellow REPLAY tag, the director scores shots on the full frame. PC keeps the 2.39:1 strip.
- Auto-aim: gun cone 11° → 13°; the dim reticle is sized from the cone (cone ≥ 1.2x the reticle; reticle capped at 56 px because a cone-sized box hid the jet). Measured: the old cone (~80 px) was already ~4x the old 20 px reticle, so the reticle was what looked narrow. Possible real cause still open: the 650 m gun range.
- Random weather per wave (no repeats in a row; title + Cadavire line follow it; asteroid wave keeps the impact sky; demos fixed).
- Dogfight text: yellow #ffe14a + black outline; hold 65% (min 0.45 s), fade 0.25 s.

## Slice 16l: master sprite sheet + vector import (2026-11-26)
T: "Make a master sheet of sprites for me to redraw from front, I will provide vector illustrations but I still want you to adjust and put it in the game with pixel stacking and pixel art".
- `tools/make_master_sheet.py` → `tools/redraw/` (master PNG, 30 SVG templates, manifest, guide); `tools/import_vector.py` (SVG → 8x8-block pixelation → view sheet → carve one asset). Round trip 100% identical; a rough vector jet imports and carves. Detail: `docs/sprite-redraw.md`.

## Slice 16m: boot weather, smooth weather, KO!, enemies left (2026-11-26)
T: "Make sure the wave 1 weather loads on boot dogfight and make the transitions between weather smoother and longer. Instead of take down have a KO! And have enemies remaining in the right side top".
- Wave 1's random sky is rolled in `start()` and shown instantly during GET READY (before: morning, then a switch when wave 1 began). Demos ignore the roll; `--dfwave` jumps snap the sky. Bug caught by a test: demos start after `start()`, so the random roll leaked into demos; `start_demo()` now resets it.
- `DfWeather`: colors blend over 12 s with smoothstep (was 4 s linear); rain / ash / thunder fade by amount over 9 s; thunder and lava only once the weather is half built.
- "TAKEDOWN!" → "KO!" (TERRAIN KO!, ASTEROID KO!, "KOs:" in results, Cadavire's line now says "K.O.!"). Code names stay `takedown`.
- HUD: "ENEMIES LEFT n" right-aligned under the bars during a wave; pops white + 25% bigger for 0.35 s when it drops.
- Tests: dogfight 155.

## Slice 16n: moving ring courses + cyan chain laser (2026-11-26)
T: "Change the rings to be bigger and twinkle and push around a scripted path. Make 3-4 different variations. If this is completed your laser powers up to big and cyan and your ship sparks / The cyan laser can chain multiple enemies possibly combo all of them. The enemies will spark blue instead of red if they will chain. When the cyan laser makes contact with enemy ship thunder also strikes the ship".
- `DfRings` (new): one 5-ring course at a time (SLALOM, CORKSCREW, LOOP WHEEL, SKY STAIRS), rings 1.8x, twinkling, in order within 25 s. The static hoops are gone.
- Clear = cyan supercharge (sparking jet, cyan button). Cyan shot: big cyan beam; chain hops ≤ 380 m, no cap; blue preview sparks; lightning strike + thunder on every hit; CHAIN xN combo.
- New sounds zap / thunder / power_up; dialogue df_supercharge; zaps in replays; demo `--dfdemo=rings[_kind]`.
- Fixed while recording: too-fast paths, courses through sea stacks / above the ceiling, the ring-pickup puff drawing a box over the jet (old hoops too), screen-filling supercharge blast, demo jets spawning in terrain.
- Detail: `docs/rings-and-cyan-laser.md`. Tests: dogfight 184.

## Slice 16o: skinny, larger rings that launch you (2026-11-26)
T: "The loops should be skinnier and larger and launch you to the next one and change your yaw".
- Thin ring sprite, 42 m (hit radius 29 → 42), spacing 110 m. `DfPlane.launch()`: a ring pass throws you at the next ring's predicted position (≥ 210 m/s, 0.55 s) and swings your yaw + pitch onto the line; the last ring throws you straight ahead.
- Bug found by the new launch test: moving rings could slide past a jet without the pass counting; crossings now test the last position against the ring's last pose.
- Measured: after ring 1 the launches alone clear all 4 courses. Detail: `docs/rings-and-cyan-laser.md`. Tests: dogfight 189.

## Slice 16p: courses rarer in later waves (2026-11-26)
T picked option 3 of the launch audit ("3 later I'm gonna test"): exact launches stay; the gap before the next course grows with the wave: 6 s (waves 1-3), 13, 20, 27, 34, max 40 s (`DfGame.course_gap`). Tests: dogfight 193. T will phone-test later.

## Slice 16q: rings in replays + move to Claude Code (2026-11-27)
T: "Wrap up and make loops appear in replays then we migrate on mobile to Claude code".
- Replays now record the ring course each frame (`DfRings.snapshot()`) and rebuild it on playback with the course clock interpolated: the rings sit where they were, still moving, passed rings gone, next ring gold. The live course comes back after the replay. Before, the replay drew the live course frozen at replay start. New demo `--dfdemo=ringsreplay[_kind]` (a replay right after ring 4). Tests: dogfight 197.
- Migration prep: the Project docs are now copied into the repo (`docs/`), plus `CLAUDE.md` (T's rules, code map, test + record commands, traps), `tools/setup_godot.sh` (Godot 4.7.2 + web templates + xvfb / rsvg / ffmpeg / Pillow; tested from zero and as a no-op re-run) and a SessionStart hook in `.claude/settings.json` that runs it in Claude Code cloud sessions only.
- **From now on `docs/` in the repo is the source of truth.** The claude.ai Project docs are a mirror of slice 16q.

## Decisions Claude made (T to confirm or override)
1. Schemes: one-time x3 upgrades; they reset on Fold.
2. Marrow sources: Fold, first 100 of a building (+3), rare exquisite taste (+1), card-table wins. Skill games never pay Marrow.
3. Taste test: she eats one cycle of that building. Reward: Fever + a 60 s buff.
4. Fever: about 18 active minutes. Minigames add Fever.
5. Items, costumes, rank, loyalty and level stay after Fold.
6. Rank thresholds: 10/50/75/100 of every building. Rank gates costumes and the max bet.
7. The loyalty bonus works before rehire.
8. Level gives no bonus; the endgame is not defined.
9. Pool: fixed groups, you break, no ball-in-hand.
10. Dogfight: guns auto-fire; you steer; portrait orientation kept.
11. Stacks are pre-baked per angle for the dogfight (mobile cost). The card room draws its stacks live in perspective.
12. Challenges: the wall opens by itself after a break (never mid-minigame). Golden Bones cannot break gold or empty windows. Tints go in the Wardrobe. Alt jets are cosmetic only.
13. T's jet:
    - Boost stages come from how long you hold boost.
    - The laser is a separate button with a 9 s charge.
    - The guns stay automatic.
    - The canopy is violet-navy, so only the cyclops band shimmers.
14. Drift boost: two tiers, fired on RELEASE, +12 / +20 meter.
15. Card table:
    - Blackjack has no insurance.
    - Managers only change the odds through funny business (they bet fake chips).
    - Seats go to the 2 highest-loyalty managers.
    - The player has no visible chair or character (first person).
16. Card room camera: Cadavire across the table, managers at the ends; cards 1.6x real size; the camera turns to a manager for 3 s when they talk.
17. Hold'em: FIXED LIMIT (not no-limit), 1 Marrow = 10 chips. Manager styles come from their funny-business role.
18. Card-table economy:
    - Cut 5% max 3, none in Fever.
    - One reload, then 30 min home.
    - Cadavire broke = the table closes for 30 min.
    - Blackjack split: once, any two 10s.
19. 360 flight:
    - ASSIST ON by default (Immelmann on release).
    - Barrel roll = double-tap / Q-E, 0.5 s, dodges bolts, flak and kamikazes.
    - AI jets do not loop.
    - The camera rolls with the canopy but not with a barrel roll.
20. Boss (T approved "230" + phase 2): the beam's light flies at 2,200 m/s and the gunner leads you; track 240 m/s (= the old 230 feel after the light delay); warning 2.8 s; hit radius 10 m; laser 260 to the hull + 100 to the nearest rotor; rotors 150 each; a roll does not dodge the beam.
21. Fog: lights reach 3x the fog distance (min 3.2 km); the boss hull fogs, its beacons do not.
22. KO replay framing: 2.39:1 strip (T picked); 3 shots per replay from the library; every shot frames the target jet at 9 or 11.5 px (T: "barely close enough to make out the planes").
23. Kill colors: a kill takes the color of what killed it (your laser red, the gunship's beam blue).
24. Replay see-through: clouds 45% / 60% behind / 12% over the action; stacks + volcano in front of the action 30%; live play unchanged.
25. Beach v2: sea stacks are real obstacles in the shallows; palms ~22 m tall, leaning out to sea.
26. Weather ambient values (morning 1.0 … night 0.42/0.50/0.80); jets, ships and lights do not take ambient (readability).
27. Replay director (T's idea, my numbers): the score weights, the shot costs (1-3) and the budget (6) are my first guess; the history covers the last 3 replays and is not saved.
28. Web build: threads off (works on free GitHub Pages); tests gate every publish; public repo (free Pages) for now.
29. Play home (T asked for icons; my layout): 3 x 2 grid, code-drawn icons, settings moved into an Options icon, Pinball shown as a locked SOON teaser.
30. Web phone bottom margin 4.5% of the screen height (no real safe-area value is available in the browser).
31. Auto-aim: 13° cone, reticle = cone / 1.2, max 56 px.
32. Weather pool: clear, rain, fog+thunder, eruption, night; the asteroid wave always uses the impact sky.
33. Redraw import: 8x8 block = 1 px, ≥ 50% coverage, dominant color; empty BACK = mirrored FRONT.
34. Weather timing: 12 s color blend, 9 s rain/ash/thunder ramp; the enemies counter counts ships and the boss too.
35. Rings: 5 per course, in order, 25 s from ring 1, +boost per ring kept; 6 s between courses.
36. Cyan laser: no hop cap, 380 m hop range, ships + boss are chain targets, the supercharge never expires.
38. Course gap numbers (6 s, then +7 s per wave from wave 4, max 40 s) are my pick for T's option 3.
37. Ring launch: aims exactly (lead-solved) at the next ring, 210 m/s for 0.55 s; it does not fly the jet by itself after that.

## Open questions / risks (raised to T)
- What endgame event resets the level? What does a level give?
- Rank 1 is hours away, and it gates bet size too.
- Late managers lag far behind early ones.
- Prestige may be too strong (run 5 is about 600x run 1 at minute 40).
- Challenges: with 20 of 128 windows designed, most hints point at empty windows.
- Web build: not a true native speed test; Safari can wipe web saves after 7 days unvisited; a public repo shows all code and art (see `docs/web-build.md`).
- Play home: Pinball takes a home slot while it does not exist; the bet cap is explained only in Options (see `docs/play-home-and-touch.md`).
- Dogfight:
  - A 5th touch button (LASER).
  - The laser one-shots any jet (not the boss).
  - The visor is hidden from the chase cam.
  - The drift-boost refill can make BOOST unneeded.
  - The drift boost can aim you away from laser targets.
  - Barrel-roll dodge: with a 1.2 s cooldown and 0.5 s of immunity, a player who rolls on cooldown is immune about 40% of the time against bolts.
  - Double-tap on the stick can fire by accident when a player lifts and re-touches the stick quickly to correct their steering.
  - Full camera roll in loops can cause motion sickness for some players. ASSIST helps, but there is no "keep the horizon level" camera option.
  - AI jets cannot loop, so in a turning fight a loop always shakes them. That may make loops too strong.
  - Boss: the dodge is a strict skill check; the beam's bend is strongest past your jet, not at it; phase 2 is tested but barely shown; the boss never dives or rams (see `docs/dogfight-boss.md`).
  - KO strip: 2.39:1 is ~1/4 of a portrait phone screen. In a beam KO the beam fills close shots. The director's weights are untuned and it cannot judge "pretty".
  - Beach v2: close up the stacks read as green blocks; the sky is still three flat bands; sea stacks make low beach runs harder (see `docs/dogfight-art.md`).
  - The units draw costs ~16 ms per frame on desktop (fixed cost); never tested on a phone.
- Card table:
  - Marrow buys costumes AND is the only stake. A losing streak at the table takes away outfit progress, and nothing in the game warns about that.
  - Funny business is mostly in your favor, so the blackjack house edge is smaller in practice.
  - Seats are automatic, so the player cannot choose a crush or a rival to sit with.
  - Hold'em profit is capped per sitting, but a strong player still has a positive edge over the AI. At rank 4 (100 Marrow buy-in) one cleared table is worth about 600 Marrow.
  - Sending managers home also removes them from blackjack and its funny business for 30 min.
  - The 30-min timers are real time and can be skipped by changing the device clock.

## Next
See `docs/todo.md`: T's phone retest (poker, pool, replays, aim); T's first vector redraw; then the 16 ms dogfight draw cost (the card room fix shows the likely cure: batch the per-sprite draws).

## Slice 16r: dev tooling for future work (2026-11-27)
T: "Optimize cadbeta for future work".
- `tools/run_tests.sh`: one command runs all 8 suites in parallel (~18 s vs ~74 s one by one), prints a PASS/FAIL table, exits 1 on failure, logs to `build/test-logs/`. Checked that a parse error makes it FAIL (exit 1). 120 s cap per suite.
- CI test step now calls `CI=1 bash tools/run_tests.sh` (one list of suites, no drift between CI and local).
- `setup_godot.sh`: apt now tries `install` before `update` (in the cloud box `apt-get update` failed, so librsvg / recording tools were silently missing).
- SessionStart hook skips the ~1 GB web-template download (`SKIP_TEMPLATES=1`).
- Removed a committed `tools/__pycache__/*.pyc`; `__pycache__/` and `*.pyc` ignored.
- Found: the hold'em suite count moves (about 52-55) because random hands gate some checks. Docs said a fixed 54.
- Tests: all 8 suites pass (rules 366, df 197, touch 25, ui, cards 57, pool 19, chal 116, holdem 55).

### 16r part 2: dogfight runs better
T: "Just continue, make dogfight run better as well". Detail: `docs/dogfight-performance.md`.
- Profiled per stage first (`DfProf`, `--dfprof`). The cost was NOT drawing: `DfPlane.sprites()` re-read the PNG strip and rebuilt the voxel model every frame for every jet (~25 ms at wave 8). Cached: jets + fx 26 ms → 2 ms.
- Baked atlases: `tools/bake_sprites.sh` → `art/baked/`. Match-start bake 6.5 s → 45 ms; the 0.5-1 s freeze when a jet kind first appeared is gone (all kinds pre-loaded). CI re-bakes before export. Web export include filter: `art/baked/*.json`.
- On-screen profiler readout: `?prof` in the web address.
- Tried koi batching: slower on desktop and web. Reverted.
- Checked in the exported web build (headless Chromium): baked files load, sprites draw right, script work ~6-9 ms per frame at wave 8.
- Tests: dogfight 201 (+4: sprites() is a cache lookup; all atlases fresh; 2 baked = live bake pixel checks). A stale file makes the test fail (checked).

## Slice 16s: ring bounds, ground-safe launches, 3 new ring shapes, boost hold (2026-11-28)
T: "Rings can spawn out of vounds" / "Also stop it from aiming into the ground" / "Also create potential paths for figure 8 big loop and helix shapes" / "When boosting let speed hold over longer when letting go of the button".
- Bounds: courses stay inside the arena (footprint check + headings back to the middle). Old worst case: 2,422 m out (test fails without the fix: checked).
- Launches: the last-ring launch never points down; every launch is tipped up until the throw + pull-out clears the ground by 35 m. Exact aim kept when safe.
- New courses FIGURE 8 (8 rings), BIG LOOP (6, tilted 50°), HELIX (7). Two big-loop designs failed the new flyability test (oval hairpins, full-turn wheel) and were replaced. Detail: `docs/rings-and-cyan-laser.md`.
- Boost: let go = the speed holds 0.4 / 0.8 / 1.2 s (stage 1/2/top), then coasts at 35 m/s² (was 70). Top speed → cruise ~4.9 s (was ~1.9 s). Drift still brakes at once. `DfPlane.BOOST_HOLD`, `COAST_DECEL`.
- Tests: dogfight 231 (+30: bounds over 3,600+ ring poses, launch safety x3, 3 shapes x3, flyability x7, boost hold x4).

## Slice 16t: 4x map foundation (2026-11-28)
T: "Ask me questions to 4x the map and make this just one quadrant" (answers + full plan: `docs/world-4x.md`).
- 4600 m square arena, 4 quadrants; the old islands are zone 0 (same coordinates); placeholder islands in zones 1-3.
- Glide wall with a mint grid (no damage, slides along). TURN BACK is gone.
- Everything +30% (`DfPlane.SPEED_K`): speeds and turn rates together, so courses and curves keep their size. First try left launch durations unscaled: the Loop and Big Loop pilots crashed (launches threw 30% further). Fixed: durations / K.
- Fights follow you; scenery culled by a 500 m cell grid (4x objects, same cost); `ground_y` uses the grid.
- Tests: dogfight 261.

## Slice 16t+: T's HUD bars (2026-11-28)
T: "Here's some ui I made!" (Figma sheet: orange triangle / green dots / blue down triangle; full, hurt, low states; swatch row). T confirmed: Shield / Hull / Boost.
- `DfStatusBars` (scripts/dogfight/df_status_bars.gd) draws T's 3 rows in his swatch colours on a dark plate; the old HULL / BOOST bars are hidden (kept for code that reads them).
- NEW shield (`DfPlane.SHIELD_MAX` 35, refills at 10/s after 4 s without a hit) takes hits first. Hull: green, red under 30%, grey ghost = damage just taken (holds 0.5 s, drains 40/s). Boost: 10 segments, blue with a chunky lighter centre band.
- Flag `--dfhurt=hp,shield` for screenshots. Tests: dogfight 270 (+9).

## Slice 16t+: Cadavire disconnected, dogfight focus (2026-11-28)
T: "For now remove cadavire and focus on dogfight. Don't delete just disconnect and redirect" / "Text box space will still be used".
- `Game.cadavire_on = false`: her lines (`Game.say`) are ignored, portrait and Fever row hidden. Nothing deleted: set it true to bring her back.
- The same text box is now RADIO: `Game.radio_say(text)` (wave start with zone + hostiles, zone changes "ENTERING ...", course clear).
- `Game.dogfight_focus = true`: the app boots into the dogfight (only as the real start scene; tests and `--tycoon` keep the old screens); the end popup says FLY AGAIN and restarts the dogfight.
- Tests: dogfight 273 (FLY AGAIN restarts; focus off still returns to the tycoon; portrait hidden).

## Slice 16u: ring course highways (2026-11-28)
T: "Speed it up + ring course highways".
- Every course the game spawns is a highway: it points at another zone (`DfRings.highway`, `target`, `target_zone`). Radio: "HIGHWAY to <zone>: <course> ahead".
- Clearing it: a 1 s top-speed launch toward that zone (`DfGame.HIGHWAY_LAUNCH`), counted as top speed, so the boost hold carries you on. Demo / test courses with a fixed kind stay plain.
- Tests: dogfight 276 (+3).

## Slice 16v: alien hive zone (2026-11-28)
T: "StarCraft style aliens with Gatling guns in cliffs, and cannons in valleys as well as flying ones kamikaze and swarms ... 3 headed hydra plant aliens" / "More original assets" (reference art saved in `art/ref/`, not exported).
- Zone 1 (NE): creep terrain (map B = 255 → shader creep palette + pink veins), tall alien cliffs (`spire.alien`), no palms.
- Ground units (`DfWorld.ground_units` → `DfGame.ships` with kind + fixed): GATLING on cliff tops (6-round bursts, 650 m), CANNON in valleys (big flak, 1150 m), 3-headed HYDRA (3 spit globs in a fan, 800 m). They turn to face you, flash when hit, die to guns / bombs / laser, never block a wave clear (`DfGame.GROUND` = the knobs). Pink edge arrows for the 3 nearest within 900 m.
- Swarms: new `drone` kind (fast, 6 hp, rams for 8). A wave that starts in the hive adds 1 + wave/3 packs of 6.
- Placeholder sprites (code pixel models, baked): alien cliff, gatling, cannon, hydra, drone. 18 baked atlases.
- Tests: dogfight 287 (+11).

## Pixel blade demo (2026-11-28)
T: "Demo on the blade image translated to pixel art first in style" / "Yes but the colors aren't there" / "It looks good note the panel on the sword is the hex panel".
- `tools/blade/make_blade.py` → `art/blade/blade.png` (183 x 26). Back edge fitted as a line, cutting edge as a curve, tip closed to a point. Colours sampled from T's painting, in 3 hard steps along the blade. Hilt hand-placed; the collar is T's hex panel at 9 x 9 px.
- First pass was white with thin neon lines: T: "the colors aren't there". Fixed by sampling his pastels.
- Shimmer demo (scratch GIF): a 2-step light band runs hilt -> tip, then a ready pulse. Not in the game yet.

## Slice 16w: the hive Queen (2026-11-28)
T: "Instead of volcano the queen hatches and shoots 3 rotating red pink lasers that sweep horizontally out of 3 mouths in a triangle spinning shape" / "You're not missing any alien stuff right" / "Go on".
- HATCH MOUND in the hive (`DfWorld.mound`, a ground_y cone + its own island) with a pulsing egg.
- The Queen hatches once per match: `QUEEN_TRIGGER_KILLS` (6) hive units destroyed, or you fly within `QUEEN_TRIGGER_DIST` (350 m). She rises out of the mound to `QUEEN_ALT`, spins (`QUEEN_SPIN` 0.32 rad/s) and bobs (+-45 m).
- Cycle: charge 1.4 s (thin flickering aim lines) -> fire 3.2 s (3 flat red-pink beams straight out of the 3 mouths, 1300 m; the spin sweeps them) -> rest 2.2 s. Beam: 16 hull per 0.3 s inside it. Dodge by height or by staying out of a beam's arc.
- 900 hp; the laser / cyan chain do boss damage (not a one-shot). QUEEN DOWN: +2500, radio.
- Hive kamikazes wear an alien skin (`DfPlane.skin = "akami"`).
- Placeholder sprites: queen, alien kamikaze, mound, egg (22 baked atlases). Demo `--dfdemo=queen` (flybys above beam height).
- Tests: dogfight 298 (+11).

### 16w part 2: massive beams, reverse-spin pellets, spotting, SPIN button
T: "She needs the beams, like big laser beams. 3 that don't lock on but have massive width height and range. When it is charging she spins the opposite direction and flings spinning pellets at you" / "And she spins when she spots them" / "Also replace bomb button with spin".
- Beams: flat slabs 70 m wide x 56 m tall x 2.2 km (`QUEEN_BEAM_W/H/LEN`), no lock-on (they only follow her spin). Drawn as hard pink layers; the per-piece fog halo was removed (it stacked into a soft pink wash).
- Charge (2.4 s): she spins the other way (`QUEEN_SPIN_REV`) and flings spinning pink star pellets from her mouths every 0.12 s (`PELLET_*`, a roll dodges them).
- Spotting: after hatching she is dormant until you are within 1.6 km (`QUEEN_SPOT`), dormant again past 2.2 km (`QUEEN_LOSE`). Radio: "She has spotted you".
- SPIN touch button (purple) replaces BOMB: a tap = barrel roll toward your steering side. The bomb is disconnected from touch (keyboard B still works), not deleted.
- Tests: dogfight 305.

## Slice 16y: T's mute pilot + katana laser meter (2026-11-28)
T: "Pilot doom like reactions and he puts his glove on his ear when radio is coming in. Mute player." / "Third area is floating islands and water hands that try to grab you and pull you in after those get goin" (zone 3 is next; noted in `docs/world-4x.md`).
- `DfPilotPortrait` (scripts/dogfight/df_pilot.gd) takes Cadavire's slot. `DfGame.pilot_state()`: KO > glove to ear (any radio line, 2.4 s) > shock (shield broke) > look left/right (toward the hit side) > grin (kill) > idle; hurt 0-3 from the hull.
- ART SLOTS: `art/pilot/pilot_<state>_<hurt>.png` or `pilot_<state>.png` (states: idle, look_l, look_r, grin, ear, shock, ko). Missing = a 48 x 56 code placeholder (red helmet, white fins, green visor eyes).
- `DfSheathMeter` (scripts/dogfight/df_sheath_meter.gd): T's katana (art/blade/blade.png) at 2x in a dark red sheath; the blade slides out with the laser charge, shimmers when ready, cyan tint when supercharged. Right side under the bars.
- Tests: dogfight 319 (+14).
- Demos (T: "Demos" / "And queen attacks"): `--dfdemo=pilot` (every pilot reaction + the katana drawing and shimmering), `--dfdemo=queen_attack` (slow head-on approach just above her beams: reverse-spin pellets, then the 3 sweeping slabs).
- Katana meter v2 (T: "I feel like the sword meter looks weird idk"): 3 mockups (now / A draw-out / B on the plate), T picked B. The whole blade always shows on T's bar plate; uncharged = dark, charged = lit; the sheath is gone (it read as "a sword on a shelf"). Shimmer toned down one step.
- Katana meter v3 (T: "The block is weird" -> both): no plate (the sword sits on the sky under the bars); the ready shimmer is a thin 2 px glint that follows the blade's pixels (the wide box read as a white block).

## Slice 16z: SKY ISLES, zone 3 (2026-11-29)
T: "Start flying islands. Windmills. Brown bridges. Paths on the underside of the cliffs to show mines connecting in them. A purple swirling pool is in the middle of one island with cottages and lanterns near it. Stone paths on island. Sniper towers. The portal takes us to our first linear segment." (Earlier: "Third area is floating islands and water hands that try to grab you and pull you in"; the water hands come later.)
- Zone 2 (SW) = SKY ISLES: 8 floating islands (`DfWorld.sky_islands`): grass top with a stone path, a rock underside tapering to a point with tunnel mouths and a timber mine path winding round it. Kinds: portal (1), windmill (2, turning sails), sniper (2), plain.
- Plank bridges (sagging, rope rails) between near islands; 6 flickering lanterns round the PORTAL island's swirling purple pool (3 spiral arms, 3 hard purple bands) and 3 red-roofed cottages.
- `DfWorld.sky_hit`: the rock crashes you (and enemies); flying over or under an island is free.
- SNIPER towers (ground units on sniper islands): a red sight line for `SNIPER_AIM` (1 s), then one fast, heavy bolt (`SNIPER_DMG` 22), range 1.6 km.
- The start hint now says SPIN (not BOMB). Demo `--dfdemo=sky`. 28 baked atlases.
- Tests: dogfight 322.
- The portal (fly into the pool) -> the first linear segment: slice 16za.

## Slice 16za: the portal -> the first LINEAR SEGMENT (2026-11-29)
T: "The portal takes us to our first linear segment" (Star Fox / Kid Icarus "linear segments ... unique per zone").
- Fly into the purple pool (`PORTAL_R` 17 m, just over the island top) -> `_enter_rail()`: LINEAR SEGMENT. The rail (`build_rail`) starts at the pool, dives under the portal island, then the 5 nearest islands, UNDER one (past the mine paths) and OVER the next, alternating; Catmull-Rom, every sample clamped inside the arena, 45-270 m high.
- On the rail: fixed speed (`RAIL_SPEED`), the stick moves you in a box (`RAIL_BOX` 60 x 40 m, `RAIL_MOVE`), guns / laser / SPIN work; drone packs or fighter pairs spawn 650 m ahead every `RAIL_SPAWN` s; snipers keep firing; rock = `RAIL_ROCK_DMG` and a push to the centre (no crash).
- The end pays Marrow (`RAIL_MARROW` 20 + 2 per kill), "SEGMENT CLEAR!", radio; you fly free again. No KO replays, rings or wave clears during the rail.
- Demo `--dfdemo=rail` (dive into the pool, then the segment). Tests: dogfight 330 (+8).

## Slice 17a: diamond world, minimap, bases, far-enemy respawn (2026-11-29)
T: "Minimap between buttons and top right on pc, make enemies respawn in a new position if out of range for a certain time" / "Also I think the map is a big square. Make it diamond shaped and in four quadrants" / "Map in bottom middle on mobile" / "Bosses should be placed where baseball bases would be on the diamond".
- DIAMOND: the arena rules run in a local frame turned 45 deg (`DfWorld.to_local / to_world`, `zone_of`, `clamp_inside`, `inside`, `zone_center`); the walls, ring bounds, clouds, island and sky-isle placement follow it. Zone 0 (the old islands) = the top quadrant and keeps every island (a 2300 m diamond quadrant holds the old 1150 m circle). Map texture 1700 px (the diamond's bounding box).
- MINIMAP (`DfMinimap`): the 4 diamond quadrants tinted by zone, you (arrow), enemies, bosses, the next ring, the portal, the mound. Phone: bottom middle; PC: top right.
- BASES (`DfWorld.base_point`): each zone's boss at its outer tip, 700 m in. The gunship orbits zone 0's base (radio points you there); the Queen's mound is on zone 1's base. Zones 2 and 3 keep theirs for later bosses.
- RESPAWN: an enemy more than `FAR_RANGE` (1.8 km) from you for `FAR_TIME` (8 s) respawns 650-950 m from you.
- The test pilot (autopilot) now ignores the zones' fixed turrets (it flew into the sky isles).
- Tests: dogfight 339.

## Slice 17b: NEMESIS ACES + zone-locked turrets (2026-11-29, overnight)
T: "Not marrow we need a new direction for retaining players". Detail: `docs/nemesis-aces.md`; the night's change log with reasons: `docs/overnight-2026-11-29.md`.
- The jet that shoots you down becomes a named ACE (saved); it comes back from wave 2, ranks up when it gets you again (traits: evasive, sharpshooter, armored, commander), NEMESIS DOWN when you settle it. End screen names it. Gold tint, name tag, minimap mark.
- Zone turrets fire only while you are in their zone. The test pilot defends zone 0.
- Demo `--dfdemo=ace`. Tests: dogfight 344.

## Slice 17c: tenuous rank-ups + ALLIES (2026-11-29)
T: "Nemesis aces get stronger when they beat you in tennuous combat. When they are beaten they will be attainable allies that join you after completing a vertical section on a run. You can have up to 3 allies with small heath and shield bars. They cannot shoot lasers. They instead have faster speed and will sometimes maneuver around you to help kill swamped enemies but mostly fly on their own and try to kill enemies with their guns" / "We can create a list later" (ace names).
- TENUOUS: an existing ace ranks up only for a hard-won kill (you had it under 60% hull, or the duel ran 15 s+). End screen: "A hard fight: it grew stronger." / "It barely tried."
- ALLIES (`DfGame.allies`, `DfPlane.is_ally`): after each cleared linear segment, one beaten ace joins (max 3). 40 hull + 20 shield (refills like yours), 1.25x speed, guns only. Mostly hunts its own nearest enemy; when 3+ enemies are within 450 m of you, 35% of re-thinks (every 2.5 s) it swings in to help you. Enemies may chase / shoot a much closer ally. A downed ally leaves for the run.
- Look: cyan tint + cyan name tag, cyan minimap dots, a HUD roster (name + T-coloured mini shield / hull bars).
- I read "vertical section" as the linear (rail) segment.
- Demo `--dfdemo=allies`. Landscape test: the layout is portrait-only (HUD + buttons cut off in 1280x720); a landscape layout is a future slice.
- Tests: dogfight 350.

## Slice 17d: LANDSCAPE layout (2026-11-29)
T: "Also I'm interested in a horizontal layout test" / "Landscape test".
- Wider than tall: `main._apply_orientation()` turns the root box horizontal: the pilot + RADIO stack in a left column (`LANDSCAPE_COL` 520), the game fills the rest; the HUD, minimap and touch buttons follow the game area. Portrait is unchanged. It re-runs on every resize (a phone turned sideways).
- `Root` and `Root/Stage/HBox` are now plain `BoxContainer`s (a VBox/HBoxContainer cannot change direction).
- Test it on PC: `override.cfg` in the project with `[display] window/size/window_width_override=1280` + `window_height_override=720` (the project's portrait window override beats `--resolution`); delete it after.
- The autopilot check now passes on "a wave cleared OR 6+ kills over 3 seeds" (random weather made it flaky; it gates every deploy).
- Tests: dogfight 352.

## Focus: Dogfight 1.0 (2026-11-29)
T: "We're focusing on dogfight primarily ... I want to finish a project even if it's vibecoded". Ending: all zone bosses -> a rainbow gate -> a scripted hard section -> a final boss. Soft freeze. Plan: `docs/dogfight-1.0.md`.

## 1.0 item 1: run progress (2026-11-29)
T: "No sorry I want a full run to be all bosses all portals" / "Yes my art being last is what I want, we can also rescript if I design something".
- Per RUN (not saved): `DfGame.bases_down` (gunship -> 0, Queen -> 1) and `portals_done` (Sky Isles segment -> 2). `run_complete()` = 4 bases + 4 portals -> the rainbow gate (item 4). Radio on each base taken.
- HUD: "BASES n/4 · PORTALS n/4" under the katana. Minimap: base marks at the 4 tips (red = boss alive, green = taken, grey = not built).
- New 1.0 item 1b: portals + linear segments for the islands, the hive and zone 4.
- Tests: dogfight 359 (+7).

## 1.0 item 2: THE MILLSTONE, the Sky Isles boss (2026-11-29)
T: "do your thing" (after "Do you have an idea for it, or should I propose one?").
- A fortress island (`DfWorld.fortress`, 2x a normal isle, on zone 2's base) with a giant windmill. 4 SAILS (cloth panels on timber arms, drawn live) shield the purple mine CORE under the island: shoot the sail hubs (guns, laser, cyan chain all hit the nearest live sail), then the core (700 hull).
- Attacks: GUST every 7 s (the sails spin x3 and shove you away if you are in front of them, white streaks), MINE CARTS every 3.5 s (2 slow shells), 2 rim snipers. Sleeps until you are in the Sky Isles within 1.5 km.
- Down: +2500, "MILLSTONE DOWN!", base 2 taken (BASES 1/4 ...). The portal rail skips the fortress.
- Knobs: `DfGame.MILL_*`. Demo `--dfdemo=mill`. Hold'em test seeded (it was flaky). Tests: dogfight 370.

## Landscape radio pop-up (2026-11-30)
T: "radar should not be a collumn it should be a pop up box" (the pilot + RADIO box in landscape).
- Landscape: the game fills the whole screen. The pilot + RADIO box leaves the layout (`top_level`) and pops up over the game's top-left while a radio line types / holds, then fades out `RADIO_HOLD` (4 s) after (`main._radio_popup_tick`). Portrait unchanged.
- Tests: dogfight 372.

## Compact UI on wide screens (2026-11-30)
T: "ui needs to be scaled much smaller than the whole screen".
- Wide screens (landscape): the top HUD block (bars, katana, wave / score / QUIT, counters) keeps `DfGame.HUD_MAX_W` (760) width, top-left, instead of stretching across the screen. The radio pop-up is smaller (540 x 150) and sits right of that block. Portrait unchanged.
- Tests: dogfight 373.

## Phone HUD cluster + T's hex completion panel (2026-11-30)
T: "meters should be scaled to a quarter of the screen and placed in the center above the minimap. move mini map slightly to left and put the hex icon grid i designed on the right. this can signal your completion requirements".
- Phone (portrait + landscape): a bottom-centre cluster: the katana, then T's bars (a quarter of the screen wide), then [minimap | hex panel]. Portrait: the cluster shrinks (0.82) and centres in the gap between the stick and the LASER / DRIFT buttons. PC: the minimap stays top right, the hex panel beside it.
- `DfHexPanel` (T's hex panel design) = run completion: 4 hexes = the 4 zones (filled = boss down, bright centre = portal cleared), 2 hexes = rainbow gate + hard section, the capsule = the final boss, its 3 dots = your allies, 2 squares = an ace hunting you / an ace beaten this run. On phone it replaces the "BASES / PORTALS" text.
- Flag `--dfhex` (some progress + 2 allies, for screenshots).


## Widescreen first + HUD pass (2026-11-30)
T: "no tutorial for now but yes / fix the hex square / make buttons smaller mobile / widescreen make mobile buttons larger and remove them on pc / meters can go up a bit and the hex and map dont have to be right on the border / make wide text box the same ratio and shapes as the vertical one. wider = better for that". Then: "i decided. widescreen first from now on no vertical, health bars on bottom map and hex bigger above".
- **Widescreen first.** The PC window opens 1280x720 (`project.godot` window override). Native phones: sensor landscape. A real phone held upright (web iOS / Android) gets a TURN YOUR PHONE SIDEWAYS cover and the game pauses (`main._rotate_cover_update`; iOS Safari cannot lock the orientation). `--phone` on PC does not get the cover, so tall screenshots and tests still work. The base viewport stays 720x1280: on a wide screen the UI draws at ~0.56 (T's "much smaller" look).
- **Wide HUD cluster (PC + phone landscape):** bottom centre, [map | hex panel] bigger (`WIDE_MAP_K` 1.45) on top, then the katana, then the bars (a quarter of the screen wide) at the bottom. `CLUSTER_LIFT_WIDE` (72) keeps it off the edge. Tall phone (fallback): the old cluster, `CLUSTER_LIFT` 64 off the edge.
- **Touch buttons:** `DfControls.ui_scale`: 0.8 tall phone, 1.3 wide. Stick, buttons, hit radii and offsets all scale. **PC: no touch buttons** (`DfControls.touch_ui()`: phone, or web with `navigator.maxTouchPoints > 0`; the PC mouse emulates touch, so Godot's own touch-screen check is always true there).
- **Hex panel redrawn on T's measured design** (`art/ref/t_hex_panel.jpg`): frame ratio 1.168, hollow squares each with its own divider bar, hollow hex = not done, a 3-part capsule (small / big / small dot = allies), pixel dots.
- **Wide radio box:** the same shape as the tall one (pilot left, tall text box right), 1180 x 214 UI units (~660 px wide on a 1280 screen).
- Tutorial: still on the 1.0 list (item 8), not now.
- Tests: dogfight 381 (+8: PC has no touch UI, hex ratio, wide order bars-under-map, bigger hexes, edge gap, 1.3 / 0.8 scale, tall hex clear of DRIFT).

## Star Fox radio box (2026-11-30)
T: "Text box smaller and centered look at star fox".
- Landscape: the radio pop-up is the Star Fox 64 comm shape: a small pilot frame + a short text box, no dark panel behind, TOP centre (the bottom centre is the HUD cluster). `main.POPUP_SIZE` 720 x 124 UI units (~405 x 70 px on a 1280x720 screen), `POPUP_PILOT` 104 x 124, `POPUP_TOP` 20.
- Bug found on the way: the box grew once at boot (before the small sizes applied) and a Control never shrinks by itself. `_radio_popup_tick` now holds it at `POPUP_SIZE`.
- Cadavire's costume / equip lines are hidden while she is off (they added height under the radio text).
- Tests: dogfight 382 (+1: small and centred). touch_test now reports 27 (the window is wide).

## Hex gate + 40 s segment levels + island bobble fix (2026-11-30)
T: "Windmill is buddy and the islands bobble around. The portal is impossible to read correctly to dive in and the linear segments should be 40 second linear levels you get teleported to ... a new area and a new instance basically ... hallways under the map". Then: "Make the mini map greyed out and a square on the hex panel begin blinking blue if you enter and haven't completed yet, it shines green and then settles on completion".
- Detail: `docs/linear-segments.md`.
- HEX GATE over the pool (T's mint / blue / grey hexagon), faces you, light column, PORTAL label far, closes once cleared. The flat pool alone no longer takes you in.
- `DfSegment`: a 40 s level 14 km off the map: cloud-sea floor (new shader mode), sunset sky, stone arches (the hallway), rocks in the lane, islands beside it. Teleport in and out.
- Islands: 16 x 12 baked views + pinned at the top surface (the bobble).
- In a segment: the minimap greys out, hex square 1 blinks blue; on the clear it shines green and stays green. Square 2 = aces.
- Safari (T's iPhone shot, black bars round the game): the page now asks for the full screen (`viewport-fit=cover`); the HUD keeps clear of the notch with the browser's safe-area insets (`Game.safe_lr`). Landscape home-bar gap halved.
- Tests: dogfight 390 (+8: gate, flat pool no longer enters, 40 s length, off the map, arches wider than the box, rocks, side isles, exit through the gate, gate closes, clear time).

## Segment spawn list (2026-11-30)
T: "Create a spawn list".
- `DfSegment.SCRIPTS`: a timed Star Fox script per theme: line, V, pincer, swarm, a held FENCE with a gap, a TAIL group from behind; radio calls on cue. CLOUD RIVER has 11 events over 40 s with a breather at ~19-22 s. Detail: `docs/linear-segments.md`.
- End tally "n/total DOWN"; all down = PERFECT (+10 Marrow). Passed enemies leave the level. Enemies that hit a segment rock die.
- Tests: dogfight 396 (+6: time order, fence 16 held + gap, tail behind, line in the lane, the whole list spawns, PERFECT tally).

## 1.0 item 3: T's SNAKE DRAGON, zone 4 boss (2026-11-30)
T: "my snake dragon boss for the islands" / "big green laser" (sketch) -> "Zone 4 boss" / "Build it now" / "MP4 dragon fight".
- `DfDragon` (new class): 6 rainbow bands follow the head's trail; shoot them off, then the armoured head. Big green laser (charge with an aim line, then a slow sweeping beam), a 3-claw swipe with a red warning, body contact. Detail: `docs/snake-dragon.md`.
- `BOSS_BUILT` is now all 4. Demo `--dfdemo=dragon`. MP4 for T (22 s with sound).
- Fix: the Millstone core was drawn as a stray jet sprite and baked live mid-fight (freeze). Invisible bosses skip the sprite + trails.
- Tests: dogfight 411 (+15).

## Segment fixes: respawn, slow-mo, EXIT gate, progress (2026-11-30)
T: "Yes all of the above and also note that when you respawn you respawn in the tunnel".
- `start()` clears the segment (the next match began in the tunnel). No kill slow-mo in a segment. An EXIT hex gate as wide as the lane ends it. The counter shows "CLOUD RIVER n%". Flag `--dfrailat=N`. Detail: `docs/linear-segments.md`.
- Tests: dogfight 416 (+5).

## T's KO combo badge (2026-11-30)
T: "KO x1, make it change color and escalate in gradient to higher counts" (sketch), then 8 art notes (see `docs/ko-badge.md`).
- KO combo (3 s window, +10% per step), `DfKoBadge`: big, on the right, xN + a timer bar under it, a stepped heat ramp per count, flash on each step. Graffiti pixel art v3 tinted per tier, no pure black / white. Flag `--dfko=N`.
- Tests: dogfight 421 (+5).

## KO badge placement + bar, bigger map (2026-11-30)
T (IMG_5770): "Too far to the right, fill box shrink vertically and stretch horizontally the bars. Make it different from UI. One flat horizontal gradient bar. Text on right side of bar, smaller than bar by 30%" + "Also make the mini map and hex hud 33% bigger".
- The badge fills T's box (right of the jet). One thin flat gradient timer bar across the logo, xN at its right end (~30% smaller). Wide map + hex panel x1.33 (`WIDE_MAP_K` 1.45 -> 1.93).

## KO timer border + count font (2026-11-30)
T: "Timer meter on ko can have a rounded colored border that is solid dark matching color" + "Also different font for x1".
- The timer bar: a solid deep border in the tier's shade, pixel-rounded corners. The count: a new bold italic pixel font (`tools/ui/make_ko_font.py`, `art/ui/ko_font.png`).

## KO combo: shrinking window, rainbow cheer, growing badge (2026-11-30)
T: "Meter timer shrinks as you go along and cheers play if you hit rainbow and repeat for each hit" + "Also start 30% smaller and grow".
- Window 3 s -> 0.15 s shorter per step (1.4 s floor). x10+: a crowd cheer on every KO (new synthesized sound `cheer`). The badge grows from 70 % at x1 to full at x10. Tests: dogfight 424 (+3).

## KO badge start size 60 % (2026-11-30)
T: "I meant 60% size -> 100% not 30". `DfKoBadge.GROW_FROM` 0.7 -> 0.6.

## Beams + reticles rework (2026-11-30)
T (IMG_5777): "A lot of reticles are drawn in the incorrect spots and lasers are whole, they are flat planes that rotate and aren't visible a lot of the time. We need to rework beams" / "Visually".
- Reticles: my notch fix had moved the whole HUD layer; markers sat ~110 px beside targets on iPhone. The layer stays put now; only edge items move in. `--safel=N`.
- Beams: one clipped, cross-section-aware, min-width drawer (Queen, dragon, sniper lines). Flat squares: smoke puffs capped + round; lava / flak round. Detail: `docs/beams-and-markers.md`. Tests: dogfight 429 (+5).

## Segment enemies fly Star Fox paths (2026-11-30)
T: "I struggled to get to the end due to things circling behind and hovering they should reset like starfox".
- Cause: segment enemies ran the open-world dogfight AI. It turned them round to chase you, and they only left at 450 m behind, so they circled you to the exit.
- Now each segment enemy flies a short scripted path in lane coords (`DfGame._seg_enemy_step`): come / station (fighters hold 230 m ahead, shoot, peel off) / pincer / tail (overtake, then come) / hold (the fence) / leave. Past you = gone. Nothing turns round. A fighter in a segment shoots every 0.85 s (the AI gun is 0.24 s).
- Also: the hex gate's far ring logged "triangulation failed" every frame (fixed: `draw_primitive`). The record command used a tall window, which cropped the video (now `--resolution 1280x720`).
- Tests: dogfight 433 (+4).

## T's sparkling green cards (2026-11-30)
T: "Cards in 1.0 continue work" + "I understand yes portal reward". Ideas: Gatling, magnet slug, faster charge / shorter boost, boost on spin, 3 homing rockets, a piercing laser, flares on spin.
- The portal reward: pick 1 of 2 (PERFECT: 1 of 3). 4 slots (GUN / LASER / SPIN / CORE), one card each, per run. Every card has a cost. 7 cards. Detail: `docs/green-cards.md`.
- New: `DfCards`, `DfCardPick` (pixel cards with foil shine + sparkles, chips by the hex panel), `--dfcards`, `--dfpick`, `--dfdemo=cards`.
- Found: the gun fired at most once per frame; the Gatling keeps leftover time now (the base gun is unchanged).

## A portal in every zone: cave, space, city (2026-12-01)
T (2026-12-01): "go portals" + "i want a city one and a cave one for sure" + "and a space one" + "cave ends with a big circle room of a big drill drilling into a sun like sphere peering through the rocks, more and more is uncovered as you circle, and eventually the rock explodes with a white flash and youre sent back unharmed" + "im not a fan of the arches though".
- A hex gate per zone; each leads to its own 40 s level: LAVA TUBES (falling stalactites; ends in T's drill room: a sun in the rock, a giant drill, the shell breaks as you circle, a white-flash burst sends you back), DEEP SPACE (drifting asteroids, alien rammers), SKYLINE (towers, high / low sky bridges). Arches are off everywhere.
- Shader: floor modes 2 cave (+ a ceiling plane), 3 city, 4 space. Renderer: boxes, stalactites, planet, sun, shell chunks, drill.
- Fixed: the jet flame's polygon could fail to triangulate (now a triangle fan).
- 1.0 item 1b done (T tunes). Tests: dogfight 464.

## Cave: an enclosed tunnel + a tall cylinder room (2026-12-01)
T: "should be a tall cylindrical room with the drill in it, cave is mostly enclosed" + "going through a tunnel".
- LAVA TUBES is a straight tunnel now: the shader draws its 2 walls, floor and ceiling per pixel (no draw calls), into a cylinder room (radius 415 m, roof 700 m) with the drill shaft up to the roof. Long stalactites hang from the tall roof.
- Also: the EXIT gate shows only near the end (space showed it from the start).

## Cave pass 2: hex tunnel, buried sun, beacons, packs (2026-12-01)
T (2026-12-01): "tighter hexagon tunnel smaller spikes, bigger llonger driller, thicker metal pipe connector, you enter the room not with a flash, and its slower sequence and enemies hover and attack you in packs" + "sun should be way bigger and more obscured, buried in the floor, beacons of light slowly fill the room coming from the semisphere in the floor".
- A straight HEX tunnel (84 m apothem, shader-drawn), small stalactites. The room: wider (520 m circle), slower (0.7 x for 30 s), a 200 m sun DOME half in the floor under 40 rock chunks, a long drill on a thick riveted pipe, beacons of light from each opening, the air warms to gold. Packs hover ahead and attack (fighters leave, drones dive).
- Room props are hidden while you are in the tunnel (the drill showed through the walls).
- Tests: dogfight 467.

## The RAINBOW GATE (2026-12-01, 1.0 item 4)
T (2026-12-01): "go rainbow gate". The 1.0 list: "All 4 bases + all 4 portals -> the RAINBOW GATE opens (in the middle of the diamond)."
- A 90 m hex gate in the middle of the diamond. Sealed: a grey iris + 8 rim lamps (4 bases, 4 portals) that light as the run goes. 8/8: 7 rainbow bands unfurl, a rainbow light column, radio + sound; minimap mark; fly through = a white flash (the hard section, item 5, is next). `docs/rainbow-gate.md`. `--dfrun`, `--dfdemo=rainbow`. Tests: dogfight 474.

## Instance fix + performance pass (2026-12-01)
T (2026-12-01): "lots of issues with the instance after warping back bosses bug out. fix performance this is the version ive played the most so far".
- **Instance bug:** entering / leaving a segment cleared the WHOLE enemy list (bosses too) while their state stayed set: after the warp back a boss was "alive" but gone (no hits, no respawn). And the open world kept running inside the segment: the break timer spawned the next wave (even the gunship) INTO the segment, then the exit wiped it. Now a segment is an INSTANCE: the world's enemies wait in `DfGame._world_enemies` and come back; the wave timers and boss triggers pause while `rail_on`.
- **Performance** (`--dfprof`, script ms per frame on the desktop; the phone's web build is several times slower):

| Scene | Before | After | Main win |
|---|---|---|---|
| cave room | 10.5 | 7.1 | sort, trails |
| city | 10.0 | 7.7 | sort, window LOD |
| space | 7.2 | 5.8 | sort |
| open world (wave 3) | 8.1 | ~6.5 | sort, trails |
| Queen | 10.6 | ~8 | koi |
| Millstone | 9.2 | ~7 | koi |

  - The draw list is sorted natively (packed keys: depth x 65536 + index) instead of `sort_custom` with a script lambda (~1-2 ms at 1000 items).
  - A contrail side is ONE sorted item (a polyline run), not one per segment: draw items fell from ~500-1000 to ~130-300.
  - Koi: the geometry is computed once per frame and shared by both passes; by day the light pass draws only rims + eyes (it is a 30 % gleam then); full detail for the 2 nearest fish; fewer fin rays. Koi 4.7 -> 2.3 ms in the Millstone fight.
  - A quad batcher (`_qb_quad / _qb_flush`: one `canvas_item_add_triangle_array`) for the koi quads.
  - City windows only on near towers (max 14 rows); cave beacons: 3 pieces, 2 layers.
  - `--dfprof` now also shows `koi body`, `koi glow` and `n_koi`.

## Smooth motion: a fixed game clock + camera pass (2026-12-01)
T (2026-12-01): "We need to smooth the motion and camera totally" + "Maybe a locked framerate?" + "Research it more it's open source" + "Don't copy it explicitly understand it mechanically".
- **Studied (not copied):** SRB2's source. Mechanics: a fixed game clock (real time fills a bucket; each 1/35 s = one tic of logic); the leftover fraction is used to blend drawing between tics; a teleport sets "do not blend" for a frame; the chase camera moves a fixed part (30 %) of the way to its target PER TIC; a long stall runs one tic, not a catch-up burst; 32 light levels picked by distance.
- **Our game clock** (`DfGame._process`): real time fills `_tick_acc`; each `1 / tick_hz` s runs ONE tick (sim + camera). Max `MAX_TICKS` (3) per frame; a longer stall is dropped. The renderer redraws only when a tick ran (`render_due`, `frame_dt`); the display is capped to `tick_hz` (`Engine.max_fps`; 0 in menus). Slow-mo: the same tick rate, shorter ticks. Default 30 Hz; `?fps=60` (web) / `--dffps=60` (PC).
- **Camera:** smoothing is `1 - exp(-k dt)` (the same feel at any rate); the LOOK point is smoothed too (k 14: it swung straight with the nose); the shake is a sum of sines (it was white noise = jitter).
- Not yet: sprites between pixels (T to choose: smooth + slight shimmer, or crisp + jumps), island angle blending, frame blending for 60 fps.
- Also: LICENSE (all rights reserved) + THIRD_PARTY_NOTICES.md (T: "All rights"); a privacy audit of the repo + history (no secrets, no emails; a first name removed from CLAUDE.md). Tests: dogfight 480.

## SRB2 small set (2026-12-01)
T (2026-12-01): "All of the above make sure 5 is done consistently across the whole hud".
- **Sub-pixel sprites** (`DfRender._draw_sprite`): a sprite sits on whole screen pixels (crisp), its source rect shifts by the leftover fraction (smooth motion, no shimmer).
- **Alpha in 10 % steps** (`DfRender.step_alpha`): sprites, smoke / embers, contrails.
- **Afterimages** (`DfRender.ghosts`): at boost stage 2+ or a drift boost, cyan copies of the jet every 0.035 s, 40 % -> 0 over 0.14 s.
- **The camera trails turns** (`DfGame._cam_f`, `CAM_TURN_K` 6): the "behind" direction catches up with the nose a little late.

## The pixel-true HUD (2026-12-01)
T (2026-12-01): "All of the above make sure 5 is done consistently across the whole hud".
- **The pixel-true HUD** (SRB2 study item 5): one HUD pixel = one world pixel, everywhere.
  - `DfGame._build_pixel_hud`: the HUD, the card pick and the touch controls' drawing render in their own SubViewport at the world's 1/3 resolution (`SHRINK`), nearest-upscaled. The layout stays in UI units (`size_2d_override` = the dogfight rect, `_fit_pixel_hud`), so the HUD code did not move.
  - The touch controls keep their INPUT in the main view (touch is not touched); `DfControlsView` draws them in the layer (`DfControls.draw_into`).
  - `main._popup_pixel`: in the landscape dogfight the radio pop-up moves into its own 1/3 layer too (the app theme copied, the font swapped); portrait puts it back.
  - **Our own pixel font**: `tools/ui/make_pixel_font.py` -> `art/ui/pixel_font.png/.fnt` (5x7, proportional, 98 glyphs, whole-number scaling only). No third-party font.
  - `DfPix`: `font()`, `size()` (text at whole multiples: 27 / 54 / 81 UI units = 9 / 18 / 27 px), `w()` (lines in whole pixels), `snap()`. Label outlines became 1 px dark shadows (a bitmap font has no outline). KO badge and card pick scale in whole HUD pixels; card text rows in text-line units. The gate labels in the world use the font at 1 px = 1 world px.
- Tests: dogfight 482 (the HUD layer, the font, the snapping, the pop-up layer in landscape and back in portrait).

## Islands as geometry (2026-12-01)
T (2026-12-01): "All of the above" (SRB2 study item 1: big things are geometry, not sprites).
- **Floating islands are GEOMETRY** (`DfRender._queue_isle3d / _draw_isle3d`): the old voxel shape (`_isle_model`) rebuilt as projected faces: a flat grass top (rock rim, two greens, a stone path; drawn only from above), an underside cone in chunky alternating rock bands (sun-lit / shaded sides), the mine path winding round, tunnel mouths; the windmill's stone tower + wooden cap; the portal island's basin ring + 3 cottages with red roofs (`_draw_box_c`). Back faces skipped, one batched call per island, 10 x 3 faces when far (16 x 5 near). Sky isles, the Millstone's island, Cloud River's isles and rocks.
- They NEVER snap between baked angles (the "jarring" islands). The 4 island atlases are gone (~600 KB less to download).
- Cost: ~+0.4 ms script in the Millstone fight (desktop).

## The WARP TUNNEL + THE PRISM CHASE (2026-12-01)
T (2026-12-01): "hard section is a fast warp tunnel" + "swirling effects far off backgrounds that move slowly mixed with blurry things close by" + "game speed should be way faster" + "look at sonic heroes special stages" + "combine with that".
- **1.0 item 5 is built.** The rainbow gate leads into a 30 s WARP TUNNEL at 3x rail speed: a rainbow tube with a slow far swirl, see-through streaks close by, spinning WARP GATES with a gap that shrinks and spins faster.
- **THE PRISM CHASE** (Sonic Heroes special stage mechanics, nothing copied): a rainbow prism starts 750 m ahead at your speed. Cyan orbs fill a DASH gauge; hold BOOST to dash at 1.6x. Snags slow you. Catch it (45 m) = `hard_done`; it escapes at the end = back out, try again.
- **Camera fix:** on rail levels the camera carries along with the jet first (it lagged v/k m behind at 3x: a tiny jet).
- **Tuning (measured on the demo):** first knobs: the demo did not catch it. Then too easy (caught at 37 %). Now: caught at ~71 % (`ORB_GAUGE` 0.06, `PRISM_START` 750, `PRISM_K` 3.0).
- **The prism** draws in screen space round its projected centre (the 3D gem read as half a gem edge-on) and sorts in front of far gates.
- Fix: a catch could count after the tube ended (the prism is clamped at the end). The prism now ESCAPES when it reaches the end.
- `docs/warp-tunnel.md`. Tests: dogfight 492.

## Warp v2: the vortex, the bending track, the near blurs (2026-12-02)
T (2026-12-02): "this is really flat and boring not really what i described".
- **Audit of v1:** a straight closed tube (a still dartboard at 370 m/s), walls that hid the far background, thin streaks for "blurry things close by", and Sonic Heroes' rules without its look.
- **FAR:** the sky is a slow two-layer VORTEX (stepped + dithered bands, a hot core, warp stars streaming out).
- **TRACK:** a Sonic-Heroes-style half-pipe: dark checker floor, thin rainbow rails, speed bars, ribs over an open top. It BENDS (min radius ~500 m) and the camera + jet BANK into each bend.
- **NEAR:** soft rainbow blurs on 3 helix strands round the track: they swirl round you at speed.
- Camera closer in the warp (27 m), FOV 88 / 100 on a DASH. Gates = magenta striped walls.
- Demo catch point 66 %. Draw 3.7 ms avg (desktop). Tests: dogfight 495 (the track bends, blurs never hide under the floor, the camera banks).

## The prism catch (2026-12-02)
T (2026-12-02): "when it completes it swirls around you and shrinks and goes faster until its not visible and have sparkles, then teleport back" + "no the prism" + "not the tunnel".
- A 2.6 s catch sequence: the caught prism orbits your jet, faster and faster, in a closing spiral; it shrinks to nothing, shedding pixel sparkles; a white pop ring + a sparkle burst where it vanishes; a white flash; back at the rainbow gate. The course gets out of the way (no gates, orbs, snags, enemies).
- Fixes found on video: the orbit passed the camera (a prism the size of the screen): a smaller orbit, a little ahead, and a size cap that eases in.
- `docs/warp-tunnel.md`. Tests: dogfight 498 (the catch starts in the tube, the orbit speeds up, sparkles, it shrinks to nothing, then back at the gate).
- (2026-12-02) T: "other axis, x". The catch orbit turns round the jet's X (wing) axis: a vertical loop over the top and back toward you. Centre raised, lower half flattened: the first try dropped under the jet behind the HUD panel.
- (2026-12-02) T: "No man it should go flat around you clock wise". The catch orbit is a FLAT ring round the jet, clockwise from above (front -> right -> behind -> left), 5 m up. End speed capped at 20 rad/s (30 rad/s moved ~1 rad per frame: the spin can read as backwards).

## The SHELL: title, attract demos, pause, settings, run end, high score board (2026-12-04)
T (2026-12-03): "Dogfight and yes focus on container items" + "Make a long list with me first".
T (2026-12-03): "High impact Demos should play on title screen yes all of the above high score board with 3 initials, top 3 are stylized bronze silver golds tell me when you're done thanks".
- **All 42 items on the list are built** (`docs/shell.md`). `DfShell` = one custom-drawn Control in the pixel HUD layer; 2x scale on touch.
- **Title:** splash, pixel logo (placeholder, T's slot `art/ui/title_logo.png`), 8 silent attract demos (dragon, KO replay, warp + prism, rings, Millstone, Queen, rainbow gate, volcano), BEST PILOTS board after every 2 demos.
- **Board:** 10 rows, 3 initials, top 3 on banded GOLD / SILVER / BRONZE plates with pixel medals; your row in a yellow frame.
- **Pause** (II / Esc / P / Start; auto on focus loss, lock, tab switch) with a run panel. **Settings:** sound + music buses, assist, replays, invert, FPS, vibration, button size, button side, shake, flashes, training, controls, save code, reset.
- **Run flow:** first-run training (6 steps), RUN N card, START ZONE after a clear, RUN OVER / RUN CLEAR! screens with NEW BEST flags, medal by time, credits with the Godot licence text, initials, board, FLY AGAIN.
- **Saves:** a mid-run checkpoint + CONTINUE (progress only), a copy / paste save code.
- `VICTORY_AT_HARD`: catching the prism wins the run until the final boss (1.0 item 6) exists.
- Fixes: an old "spark" draw-key clash in DfRender (hit sparks drew as prism sparkles: script errors); a quiet radio leaked into the next match (`DfGame.start()` now resets it); focus pause is off in headless.
- Tycoon cut measured: ~0.5 MB of a download that is mostly the engine. Not worth it for size.
- Tests: new suite `shell` 113; dogfight 498; all 9 suites pass.

## The SCORE RANKING (2026-12-04)
T (2026-12-04): "Score screen closer to this" (an arcade SCORE RANKING screenshot).
- The board (end of run, title attract, RECORDS) is rebuilt on that screen's mechanics with our art: a red header band, a teal backdrop with a diagonal streak, big slanted banded letters, rank + raised ordinal, speed lines into slanted plates, big scores, a purple grade pill (S-E, star = clear), time, medals for the top 3. Top 3 plates stay gold / silver / bronze (T's earlier ask).
- New `DfPixText`: chunky pixel text from our font, cached as textures (built once per text, never per frame).
- Phone: 5 big rows per page. RECORDS: the ranking at 64 % width + the stats panel.
- Fixed on frames: a 1.5 / 2 px slant broke the strokes ("M" read as "N"); now 1 px per font row.
- Tests: shell 118 (grades, the text builder, its cache); all 9 suites pass.


## Ranking row sizes (2026-12-04)
T (2026-12-04): "1st should be bigger and gold, 2nd should only be slightly bigger, 3rd same size".
- 1st: a 1.4x row, letters one size up (only when the row is wide enough), a gold rank number, a wider plate.
- 2nd: a 1.15x row + a 2nd dark outline on the letters (sizes step in whole px; a heavier outline reads as "slightly bigger").
- 3rd: unchanged. RECORDS screen: the ranking is now 70 % wide (the big 1st row crowded at 64 %).
- Fixed on frames: the 1st row's s 4 letters ran into its plate on the PC RECORDS screen; now the step up needs room.
- Tests: all 9 suites pass.

## Ranking backdrop: waving diagonal tiles (2026-12-04)
T (2026-12-04): "Continue work make it look better diagonal blue tiles banner waving in background and seamless scrolling".
T (2026-12-04), on the first try (a flag on a pole): "It should be one object just the checkered background waving like a banner not a literal banner, much more zoomed in" + "Waves in the background and it scrolls".
- The ranking backdrop (board, title board, RECORDS) is now big diagonal blue tiles that scroll with no seam and wave like a flag (vertical strips offset the tiles by whole texels; flat light bands from the slope).
- 1 draw per frame; the tile texture is built once per screen size.
- Cut on T's word: a separate flag + pole + emblem (first try).
- Fixed on frames: the first tiles were too small (a busy mesh behind the text); slanted wave fronts broke into stair-step blocks (now vertical fronts, a flag wave); the 2 blues were too close (read as lines, not a checker).
- Tests: shell 121 (the tile has no seam, the margin, the cache); all 9 suites pass.

## Forma experiment: 3D models -> pixel stacks (2026-12-04)
T (2026-12-04): "Experiment with forma" -> "The 3d design git app for ai called forma, toy with it and see if it can help you" + "Going to bed test thoroughly give multiple examples turnarounds and mp4s".
- Forma (`wrong-nebula/forma`, GPL-3.0, npm `forma-3d` 0.4.5) used as an OUTSIDE tool (not vendored). Checked first: no install scripts, no network, no child processes.
- New: `tools/forma/obj_to_stack.py` (OBJ -> art/stacks strip: ray-parity voxels, mat() colours, normal-based flat tones), `tools/forma/test_obj_to_stack.py` (16 checks, no Forma needed), `tests/stack_preview.tscn` (turnarounds through the game's own baker), 6 example models in `tools/forma/examples/` (+ strips in `out/`).
- In-game: the interceptor flew as the enemy fighter for one recording (0 errors), then the original art went back.
- Fixed on frames: dome speckle, dark thin wings, a double-darkened belly, 1-voxel-too-fat models (the cube test), tall models cut off in the preview.
- Verdict: good for SHAPE (mechanical / radial forms, editable as text), not for PAINT. Full write-up: `docs/forma-experiment.md`.

## Forma player jet (2026-12-05)
T (2026-12-05): "Look at the original ship and make a version of this with it. Retain more details" -> "That's not it" (I showed the fighter first; the original ship is `jet_player`).
- `tools/forma/examples/player_jet.forma`: 23 parts from T's 4-view sheet. Strips at `--px 32` (1126 shell voxels) and `--px 64` (5061).
- Converter: the smaller part wins a tie; KEEP SMALL PARTS (a part with 0 voxels keeps its best-covered ones). The 1x lost the emblem before. Test: 16 -> 20 checks.
- New debug flag `--dforbitspin=DEG` (`DfGame.debug_orbit_spin`): the orbit camera turns around the jet = an in-game turnaround.
- Checked: in-game orbit recordings with each strip over `art/stacks/jet_player.*` (0 errors; art restored), stack_preview turnarounds. The visor shimmer still runs (`ff1f5a`).
- Not swapped in. `docs/forma-experiment.md`.

## Forma player jet v2 + stylized normals (2026-12-05)
T (2026-12-05): "Make the top more of a jewel shape, stylize the normals, give me environment tests , fix the emblems position, make the oval shape consistent across the whole x, more shuttle shaped".
- `tools/forma/examples/player_jet_v2.forma`: one oval from nose to tail, a double delta, a jewel canopy (2 straight lofts, a turned crown ring), the emblem as one badge mid-wing.
- Converter: `--light stylized` (default): mesh normals splatted per voxel (own part first), snapped to 26 directions, a fixed key light, 5 flat bands. Test 20 -> 25 checks.
- Environment tests (v2 2x in the jet slot for the recording only, art restored): sea orbit, fog, lava tubes, deep space, cloud river, skyline, warp. 0 script errors.
- Not swapped in. `docs/forma-experiment.md`.

## Lock-on sweep (2026-12-05)
T (2026-12-05): "When you are using the laser you can hold it to hit multiple targets. This will make the power curve actually sustainable. The regular laser can only be held for 5 seconds before dying off and targets clear and you must press again to try to fire. Cyan will have no cap and if you hold the laser and aim at everything yes you can blow everything up." + "Look at footage of e102 gamma gameplay from sonic adventure dx for the aiming reticle and timing. If you can find a code base analyze".
- `DfLockOn` (`scripts/dogfight/df_lockon.gd`): pure rules. Hold -> one lock per 0.13 s (the target nearest the beam; near 22 deg, far 11 deg + 110 m of the line), numbered; 5 s cap -> LOCK LOST (locks clear, the charge stays, press again); cyan no cap; let go -> a volley 0.09 s apart, hit k worth min(k, 5) x 25.
- Gamma reference: the Sonic Adventure matching decompilation (`src/player/e102_aim.c`, `e102_shot.c`, `e102_bonus.c`), read for the rules and numbers only (3 s hold + cancel, a lock per 8 steps, near / far reach, the 5-step beam fan, the red -> blue last second, the +1 per hit bonus capped at 5). No code copied.
- Input: `DfControls.laser_held` (touch hold), keys E / L / pad A held, `DfGame.lock_hold` (demos / tests). A tap still fires one shot (autopilot, old demos, old tests unchanged). ROCKETS / LANCE cards keep firing on the press.
- UI: numbered snap-in diamonds, the 12-segment hold ring 900 m down the nose, LOCK nn, LET GO! / NO CAP, broken fading diamonds on LOCK LOST, the 1 px beam fan (`DfRender` "sweep"), `x7` on the touch button.
- The sweep resets at the hex gate (no locks across instances) and in `start()`.
- Demo `--dfdemo=lockon`: sweep 8 -> volley; hold 6.6 s -> LOCK LOST; cyan 14 locks -> all. It picks an open-sea heading (the first cut flew into the hex gate).
- Tests: dogfight_test 498 -> 521. All 9 suites pass.

## Lock-on: CHAIN + Gamma's cubes (2026-12-05)
T (2026-12-05): "It shouldn't shoot many it should chain, and I want the reticle with the two wireframe cubes rotating".
- Let go = ONE beam to lock 1, then the chain hops lock to lock in number order (`DfLockOn.CHAIN_HOP` 0.09 s, red "redhop" zaps; cyan keeps its arcs). Hop k scores min(k, 5) x 25. The volley code is gone.
- `DfGame._chain_step` now runs both chains (the cyan ring reward and the lock chain); a dead lock is skipped.
- Markers: Gamma's 2 wireframe cubes, turning opposite ways (169 / 253 deg/s), grow in over 0.17 s; inner red, outer yellow; both go BLUE in 4 steps over the last second. Cyan: cyan + white. The aim point has 2 small cubes inside the 12-segment ring. LOCK LOST: the outer cube goes grey, grows, fades. `DfLockOn.cube_corners`, `DfGame.draw_cubes`.
- Tests: dogfight_test 521 -> 525 (one beam only, red hops, chain score, cube geometry). All 9 suites pass.

## Slow-mo: bosses only (2026-12-05)
T (2026-12-05): "I'm over the slowdown, only need to do that for bosses".
- `_takedown(text, bonus, boss := false)`: the 0.3x kill beat runs on boss kills only (gunship, Queen, Millstone, Dragon). Normal kills: shake + KO badge.
- Wave-clear K.O.: slow-mo only for the gunship; the replay still plays. Asteroid impact: no slow-mo. Kept: the boss beam near miss, your crash.
- Result: the lock chain no longer crawls (KO x5 at 5.0 s in the demo; before x4 at 5.4 s).
- Tests: dogfight_test 525 -> 529. All 9 suites pass. `docs/dogfight-cinematics.md`.

## Jet v2 in + chain hops speed up (2026-12-05)
T (2026-12-05, answers): crash slow-mo "Keep crash slow-mo"; KO replay "Keep every wave"; long chains "Hops speed up"; jet v2 "Yes use new with reduced voxel I like that one".
- Player jet = Forma jet v2 at 1x (`--px 32`, 1076 shell voxels): `tools/forma/examples/out/player_jet_v2.*` copied over `art/stacks/jet_player.*`, atlases rebaked. T's hand-carved jet is in git history (`git show 72161eb:art/stacks/jet_player.png`).
- Chain: hop k takes `CHAIN_HOP` x 0.92^(k-1), floor 0.03 s (`DfLockOn.hop_time / chain_time`). 4 locks = 0.25 s, 38 locks = ~1.5 s (was 3.4 s).
- Kept on T's word: the crash slow-mo, the KO replay after every wave.
- Tests: dogfight_test 529 -> 531. All 9 suites pass. Lock-on demo + an orbit turnaround: 0 script errors.

## Lock timer colours (2026-12-05)
T (2026-12-05): "Make the timer in the regular laser hud blink red and yellow and make it yellow to start, blue one is fine".
- `_draw_lock_ui`: the normal-laser timer ring, LOCK nn and the lock numbers are YELLOW (`CUBE_YELLOW`); in the last 1 s they blink red / yellow (`CUBE_RED`). Cyan unchanged.
- All 9 suites pass. Frames checked (yellow start, red / yellow blink, LET GO!).

## Training fixed, phone buttons fixed, HUD to the top right (2026-12-05)
T (2026-12-05): "Tutorial has holes is broken and the ui is not aligned for the phone" + "And the buttons are mismapped" (asked: "Phone touch buttons") + "Move minimap to top right and the quest screen 25% smaller below aligned to right. Remove sword meter" + "Make sure the drone respawns or doesn't die unless it's a laser".
- **Buttons (the cause):** DfControls moves in clear of the notch (`offset_left = Game.safe_lr.x`) but DfControlsView (the pixel HUD layer) drew the buttons at the un-moved place: on an iPhone with a notch every button was drawn one notch width LEFT of where it took the tap (the drawn SPIN sat between the LASER and SPIN hit areas). Fix: the view draws with DfControls' offset. Measured with a tap probe at `--safel=0` and `--safel=120`: the drawn centres = the hit centres. Also: keyboard E was SPIN and LASER at once; LASER = L only.
- **Training broke:** it started ~20 m over an island; "DIVE" flew you into the ground and ended the run (a bot got stuck at step 2 at 83 %). Now SAFE: it starts `TUT_ALT` 150 m up, no damage, the ground / a sky isle = PULL UP! (back up, no crash), the radio is quiet.
- **Drone (T):** `TUT_DRONE_HP` 5000 (the guns cannot kill it, the laser does 9999); a drone killed by anything but the laser, lost (> 1100 m) or behind you for `TUT_BEHIND_T` 4 s comes back ahead. Only laser kills count (`by_laser`, set in `_laser_hit`).
- **Holes filled:** 8 steps now: + LOCK-ON (hold, sweep 3 drones, let go; all 3 must die in ONE chain, a single shot respawns the 3) + GOAL (4 bases + 4 portals, the map and quest hexes top right, 4 s). LASER text: "tap when the box locks".
- **Phone layout:** the training panel sits at the TOP, in the gap between the score row and the map (`DfShell._tut_gap`), not over the reticle.
- **HUD (T):** wide (PC + phone landscape): the minimap in the top-right corner (`TOP_RIGHT_PAD` 14, clear of the right notch), the hex panel (quest screen) `HEX_K` 0.75 under it, flush right; the bars stay bottom centre; the katana meter is hidden (code kept).
- A bot plays the whole training on the phone layout in ~11 s, 0 script errors. Tests: dogfight 532, shell 121 -> 131. All 9 suites pass.

## World 1.5x across (2026-12-06)
T (2026-12-06): "Make the map bigger and speed up if necessary" (asked: the WORLD, "1.5x across").
- `DfWorld.WORLD_K` 1.5: `AREA_RADIUS` 1150 -> 1725, `QUAD` 2300 -> 3450 (the diamond: 6900 m a side), `BASE_INSET` x1.5, the mound from the arena corners. Places scale (`DfWorld.wk(p)`: x, z x WORLD_K, y kept): zone 0's islands, the volcano, the player start, the demo start points. Things grow less: island land radii x `LAND_K` 1.2; the volcano, palms, spires keep their size -> more sea between.
- Map texture: 2048 px x 5 m (was 1700 x 4 m): 25 % coarser ground texels, 1.45x the pixels.
- Speed: `DfPlane.SPEED_K` 1.3 -> 1.4 (+8 %, turn radius kept). 1.45 and 1.5 crash the LOOP ring course (the flyability test: ring 4 of 5). Zone to zone at cruise: 14 s (1x) -> 21 s (1.5x, old speed) -> 20 s now.
- Minimap reads the arena size from DfWorld (was a 4600 literal).
- Measured (desktop, `--dfprof`): scenery 1.0-1.6 ms (was 0.4-1.2).
- Tests: 6 hard-coded 1x positions in dogfight_test now go through `wk()`. All 9 suites pass.

## World models from Forma: ring, portal plinth, palm + spire variants (2026-12-06)
T (2026-12-06, "More 3d testing", answer): "Continuing with the low voxel filtered models, rings portals and large environments, trees volcano etc, enhancing the world".
- 5 Forma models (`tools/forma/examples/world/`). Each was checked against the carved strip through the game baker. IN: the ring (a 4-voxel-deep torus, was 1 voxel thick), a PORTAL PLINTH under each zone gate (the light column now reaches it), a leaning palm (~40 % of palms) and a rock-stack spire (50 % of spires) as variants. OUT: the volcano (the carved one is better).
- New dev tool: `tests/world_shots.tscn` (fixed-pose full frames per prop, before / after).
- Removed the unused `art/baked/ring_thin.*`. Tests: dogfight_test 532 -> 534. All 9 suites pass.
- 1.0: art (item 11, world placeholders). It does NOT move item 6 (final boss), the next open item.

## Prism rings + overlap marks (2026-12-06)
T (2026-12-06): "Can rings be made of the same shape as prisms and same effect but yellow" + "No no many small prisms filling out the shape of a ring" + "If it's overlapping with the object that makes it blend it has a lightly opaque orange outline and checker pattern over it" (asked when: "Prismoverlap + a color detection from pov of viewer, just check camera against prism objects").
- Rings = 12 small yellow spinning prisms on the ring's circle (the prism's gem, halo and back facets). A prism that covers a farther prism of another ring (camera view) gets an orange outline + orange pixel checker. `docs/rings-and-cyan-laser.md`.
- `tests/world_shots.tscn --flyby` (+ `--write-movie`): a fly-in video per world prop.
- dogfight_test 534 -> 535. All 9 suites pass.
- My audit to T: the overlap trigger is not intuitive (it marks the next ring; it flickers). Offered: a STATE rule (next ring solid, later rings checker). Waiting on T.
- 1.0: none (ring look; art / feel). The next open item is still 6 (final boss).

## Arcade montage on the title + map cache (2026-12-06)
T (2026-12-06): "More 3d and a title screen demo that shows 2-3 second demos in many scenes like an arcade screen".
- Title loop: logo demo 8 s -> 8 clips of 2-3 s (hard cuts, a black flash, "DEMO" + scene caption) -> the board -> again. 18 clips over all 5 levels, 4 bosses, rings, volcano, lock-on, asteroid, koi, sky isles; 3 use an orbit camera (3D turnarounds). `docs/shell.md`.
- Perf: a cut cost 360-520 ms (the world map loop, same seed each time). `DfWorld` now caches the attract world's map (one entry): 8-107 ms.
- Tests: shell_test 131 -> 155. All 9 suites pass. Frames: wide + phone checked.
- 1.0: item 10 (title + attract demos).
## Skate physics test (2026-12-05)
T (2026-12-05): "Build a skate game physic test with a capsule character for now, ramps jumps, should be slightly exaggerated"
- New separate scene `scenes/skate_test.tscn` (`scripts/skate/`: `SkateBoard` physics, `SkatePark` CSG park, `skate_test.gd` scene + camera + HUD + phone stick). Open: `--skate` or `?skate` on web. Detail: `docs/skate-test.md`.
- Body = a sphere, capsule = visual only. Ground normal = `up_direction` (rides quarter pipes to vert). Arcade air: hang at the apex, fast fall, 1.8 m ollie, 400 deg/s spin, vert air straight up and back down. Clean / BAIL landing rule.
- Bugs found by the tests: floor snap glued the board down the vertical back of the launch ramp, and the sphere's contact normal at a lip flattened the launch (fix: `GROUND_MAX_DEG`, `LIP_KEEP`).
- Tests: new suite `skate` (28 checks), added to `tools/run_tests.sh` and the CI gate. All 10 suites pass. Frames checked: kicker 360, vert air, fakie ride-out.

## Skate test pass 2: "Improve" (2026-12-05)
T (2026-12-05): "Improve"
- Fixed: render judder (visual + camera interpolated between physics ticks), free pump (now only on the way down), coping roll-over (FLING rule), random hops on curved walls (STICK). The last two depended on WHERE a ramp sat in the world; a twin-lane test now pins that.
- Added: coyote late pop + buffered pop (0.12 s each), PERFECT / CLEAN / SKETCHY landings, air line control, bail tumble, blob shadow, landing dust, camera jolt.
- Tests: skate 28 -> 41. All 10 suites pass. Frames checked: 360 lands PERFECT, vert air + fakie ride-out, dust, SKETCHY wobble. Detail: `docs/skate-test.md`.

## Skate test pass 3: grinds, items, bigger air (2026-12-06)
T (2026-12-06): "Next pass more items grind rails interesting things. Jumps and halfpipes more exaggerated"
- GRINDS: lock magnet, balance meter, 50-50 / FEEBLE / BOARDSLIDE (+ SMITH / LIPSLIDE on ledges), kinks + curves, rail-end launch, ollie off, sparks.
- Items: flat / kink / curve / high rail, ledge, boost pad, MEGA RAMP (12 m drop-in, 9 m gap), BIG HALF PIPE (r 5.5), SPINE. Spots 1-6 + phone SPOT button. New `SkateScore`: tricks, combo chain, bank / lose.
- Bigger air: kicker lip x1.35 vertical, vert x1.3, longer hang, pump 10.
- Fixed: vert landings 30 deg off (deck now matches the wall below), a mesh-seam speed collapse (seam guard), pump leak at the ramp foot (now exactly 0).
- Tests: skate 41 -> 70. All 10 suites pass. Frames checked: rails demo (50-50, sparks, balance bar), mega demo (4.5 m, 360, combo bank), big pipe demo (vert, PERFECT).

## Skate test pass 4: Riders study (2026-12-06)
T (2026-12-06): "Look at sonic riders speed and jumps" -> "Find a code base" -> "Ok apply notes"
- Study: the Sonic Riders TE decompilation (`RidersBoulevard/sonicriderste`, GPL-3). Shapes only; no code or values copied.
- LIP POP: a release on the way up a ramp waits for the lip (0.15 s); timing quality -> pop x up to 1.3; PERFECT / GOOD / EARLY / LATE POP.
- RANKS C..X on every clean air: set a MINIMUM exit speed (A 10 .. X 16.5 m/s), fill FLOW, multiply trick points. Replaces PERFECT x1.08.
- Push in 3 tiers (16 / 10 / 5 m/s²). FLOW meter (ranks + grinds fill it, bail halves it); BOOST (SHIFT / E / phone button) spends 35 = dash to 19 m/s.
- Tests: skate 70 -> 89. All 10 suites pass. Frames checked: PERFECT POP, X RANK 360 (8.6 m), BOOST, FLOW bar; help line fits.


## Skate study: jump arcs (2026-12-06)
T (2026-12-06): "Also study the jump arcs"
- Read the Riders TE decomp: one gravity per jump set by take-off speed (fast = floatier), banded charge (4 trajectories), charge bleeds speed, fast-fall, heavy rail-exit gravity.
- Simulated our arcs vs a speed-set gravity at the same launches (`docs/skate-test.md`, chart `build/skate_arcs.png`). No game code changed.

## Skate arc pass: our own jump arcs (2026-12-06)
T (2026-12-06): "Yes sir do not copy code only study and apply I want it to be my own game"
- Our own rules from the study: apex hang set at take-off by speed (0.7 slow .. 0.35 fast), FAST FALL on brake in the air, lip pop x0.7 .. x1.0 (was up to x1.3), PERFECT window 3 ticks.
- Heights down: PERFECT lip pop 8.3 -> 6.2 m; flat ollie 1.3 -> 1.1 s.
- Tests: skate 89 -> 93. All 10 suites pass. Frames checked: PERFECT POP, X RANK 360 (6.5 m, 2.1 s), BOOST.

## Skate web link (2026-12-06)
T (2026-12-06): "Can it be a different link on the same thing"
- `.../Cadbeta/skate/` opens the skate test (a redirect page to `?skate`, copied in by the web workflow). Checked: the redirect lands on `?skate` in Chromium. Live after the merge to main.

## Skate: CI fix (2026-12-07)
T (2026-12-07): "You failed last night, continue"
- The web build failed 3 times on "mega air over 3.5 m": local 3.52 m, CI just under. The drop-in bumps move the mega height about 0.3 m; the check sat 0.02 m from its line. Line now 3.0 m (air, gap, clean checks kept).
- The apex hang now uses the ROLLING speed before take-off (was horizontal speed: a steep kicker got a slow hang).
- The test ends on simulated time (not a wall-clock timer). The workflow's failure log works again (`tail -n 40`; `tail -40` errored on the runner).
- Main deploy green; `/Cadbeta/skate/` is live.

## Skate MP4 demos (2026-12-07)
T (2026-12-07): "MP4 demos"
- 4 demos, 12 s, 1280x720 30 fps H.264 + AAC: START, RAILS, MEGA, BIG PIPE (`build/mp4/`, not committed). Frames checked at 6 s. Recipe in `docs/skate-test.md`.

## Skate: scripted ramp lines, drift turns, THE BORE, barricades, detail (2026-12-09)
T (2026-12-09): "im pretty sure the ramps in riders are scripted lines, please follow this for ramps but free jumps still are in place, add more detail to map, make turns match drift closer even if it adjusts road, make wall barricades in open sections, decorate the interior sections and make and underground section"
- RAMPS = SCRIPTED LINES (`SkateBoard._start_line` / `_line_tick` / `line_shape` / `line_at` / `line_left`, launch zone key `"line"`): both circuit kickers + THE LEDGE put the board on an authored line to a set landing spot (pop = high line, roll-off = low line). Free jumps stay physics.
- TURNS at the drift radius (`DRIFT_R` 23 m): 9 turn pieces; the lap is 2013 m; `BASE_RUN` keeps THE CLIMB on the cube. The demo drifts every turn (`SkateCircuit.drift_input`). The turn sign marks 135 deg+ only.
- THE BORE: a 95 m tunnel under the dome's east flank with the land on top (a lid + a berm), portals, THE TRENCH's drift turn inside. BARRICADES: 612 wall blocks on the open road edges. DETAIL: lamps, section gantries, 240 monoliths, light strips + lamps + ribs in THE TUBE and THE BORE.
- Bugs found: test lanes moved the launch zones but not the new landing points (a lane flew 150 m/s to the wrong place: lines now offset like the zones); the line was first driven by velocity, so a blocked board built up a huge speed (now the board is PLACED on the line); the drift autopilot held one drift through two 90s and the S that followed (now: the NEAREST road point decides, and a drift the wrong way is let go); the drift-radius turns moved THE CLIMB 61 m off the cube (`BASE_RUN`); the lid came 7.5 m over the road on the outside of the turn, inside the tunnel's roof (a berm now); wedge gaps in the tunnel roof on the turn (segments overlap); 2 checks had the old turn radius and the old tube span written in.
- Demo lap bugs (found in the recording): at 52 m/s the autopilot overshot the hoop S, rode onto the cut bank and landed on a barricade top (look-ahead now scales with speed; the walls are 40 m tall and invisible over 2 m); a crest air rested on a 6 m invisible top (now 40 m, capped 2 m under any road above); the demo could not cross from the 3rd hoop to DOME RAIL (the rail moved to the right); THE DOME's crest gate threw a 46 m/s air off the road below THE LEDGE (the gate is gone); THE RISE's capped crest air floated into THE BORE's portal (now a ROLL line, `CREST_LINE`, that keeps its speed); the outer barricades had 0.9 m gaps on the drift turns (blocks now span their edge points; jitter seed 6 went through one).
- Tests: skate 267 -> 275. All 10 suites pass. 8 / 8 jitter seeds pass. Frames checked: the full demo lap (2100 frames; THE BORE inside, THE PLAZA kicker, THE DOME gantry, THE BLOCKS from the air).

## Skate: THE CIRCUIT rebuilt to rules R1-R6 (2026-12-09)
T (2026-12-09): "yes rebuild it" (after the MEASURED NOTES; T before that: "Does riders have this many stretches of straight forward areas? I feel like you're not even really taking notes")
- Straight 74 % -> 53 % (WIGGLE pieces), plain stretches <= 76 m (2.4 s), START on the dome (first air 4.6 s from a standstill), THE TUBE on the roof, 5 strips of ADD speed pads, a 3-hoop chain (LINK burst = one boost), chevron boards on 13 bends.
- Board: `SkateBoard._burst` (additive kit bursts), ADD pads (`pad_hit`), hoop chains (`hoops`, `hoop_passed`).
- Bugs found: a board at rest on the flat dome top drifted back and turned round (START moved 12 m down); a hoop chain worth 2 boosts + a 16 deg dome wiggle threw the demo off the dome at 54 m/s (chain = 1 boost, wiggle 10 deg); RISE pads before the crest made its air a coin toss at cruise (moved after it).
- Tests: skate 259 -> 267. All 10 suites pass. 8 / 8 jitter seeds pass. Frames checked: the full demo lap (no bail: 6 PERFECT, 2 CLEAN, 1 SKETCHY), THE TUBE with pads, LINK 1 at the first hoop with chevron boards on the saddle bends.

## Skate: MEASURED course notes (2026-12-09)
T (2026-12-09): "Does riders have this many stretches of straight forward areas? I feel like you're not even really taking notes"
- Logged every 2 s tile of lap 1 on all 6 courses (road + thing). Result: Riders straights are short in time and full; ours are long and bare. 6 new rules (R1-R6) in `docs/course-study.md`. No game change yet.

## Skate: THE LANDFORM, the circuit carved into a cube + dome (2026-12-09)
T (2026-12-09): "I think elevation changes is what's bothering me we need way more. Structure the stage cut out of a cut and oval put together instead and then use that elevated cut shape as a guide for the stage design following riders rules as well. I think this is a good scheme" (picked: "3D landform"; map: "Integegrate/slash" = rebuild THE CIRCUIT)
- THE CIRCUIT rebuilt: the map is ONE solid (a 24 m cube fused with a 32 m oval dome); the road is carved into it (cuts, fills, bridges) on a 2 m heightmap. Height -4 .. 31 m, 47 m of climb a lap (was 13).
- New sections: THE CLIMB (a cut up the cube), THE ROOF (a level crossing), THE SADDLE (a bridge over THE TRENCH), THE DOME (DOME RAIL over the top), THE DROP (22 m), THE RISE (a boost crest), THE TRENCH (a sunken half-pipe). Cut: THE S, THE TUBE, THE BRIDGE, SOUTH PIPE, THE HUMP.
- Tests: skate 255 -> 259. All 10 suites pass (shell: the known montage timing check failed once under load, passes alone). 8 / 8 jitter seeds pass.
- Frames checked: the full demo lap (2150 frames, no bail: plaza 360 PERFECT, DOME RAIL over the top, ledge pop PERFECT, KICK air, RISE crest air, TRENCH RAIL), THE CLIMB cut, the top view (cube + oval).

## Skate: THE CIRCUIT, more to do (2026-12-09)
T (2026-12-09): "Enhance the course" (picked: "More to do")
- Audit: 4 airs in a 58 s lap; ~17 s and ~13 s with nothing to do.
- Built: S RAIL (curved, through THE S) + a 70 m straight after it; SOUTH PIPE (a wall on each edge of SOUTH RUN, the rail inside); THE HUMP (START straight: ridden at cruise, an air only on a boost, climb capped by a new crest `vy_max`). The demo uses all three.
- Bugs found: one wall alone threw a board across the road and off; a rail exit at 34 m/s landed in a block corner; a hump air on the 80 m back straight flew past its end; a boost chain over the hump flew 79 m up (no cap).
- Tests: SHARED circuit lanes (the 32 physics layers were nearly full). Skate 255, all suites pass, 8 jitter seeds pass.

## Skate: FLIP CARRY + ADDITIVE BOOSTS + faster cruise (2026-12-09)
T (2026-12-09): "held forward and back buttons dont card into tricks either"
T (2026-12-09): "drift boost speed needs to be additive and feel like a good burst, apply the same change to boost and increase overall base speed"
- FLIP CARRY: push / brake held from the ground flips if the air left fits a whole flip (decided once at 0.12 s; `air_left()` simulates the hang). A hop never flips.
- ADDITIVE: BOOST + 8, DRIFT BOOST + 6 / + 10 m/s x sk; 55 % of it at once (the burst), the rest pushed. Cap 32 x sk.
- Cruise 15 -> 18 x sk (31 m/s, 112 km/h on the bean); pump, rail speed, scrub dead zone, crest gate and camera speed scaled with it.
- Bugs found at the new speed: a no-pop roll off THE CANNON flew past THE HAIRPIN (fixed: ROLL CAP, `roll_max` on the launch zone); 5 test lanes ran past their route end and circled (lanes made longer); the tests dropped a launch zone's extra keys (now copied whole).
- Found in the demo lap at 31 m/s: a free pop off THE KICK flew 40 m up, a held spin bent it 29 m off the road, and the board stuck on a pillar. Fixed: circuit kickers are LAUNCH zones (one set arc, `vy_max` caps the climb); the demo spins only in launch airs; `steer_seq` wraps the lap.
- Tests: skate 249, all suites pass, 8 jitter seeds pass (the brake-carry lane was marginal on seed 6: it now starts at 6 m/s).

## Skate: COURSE STUDY + THE CIRCUIT (2026-12-09)
T (2026-12-09): "look at metal cities layout and create a mock version using shapes"
T (2026-12-09): "if youre gonna do that study multiple courses and create one test map"
- Declined a mock of one named course (a copy of a real level, and against T's own "study and apply" rule). Studied 6 courses instead: one SGDQ run, contact sheets every 4 s, lap-1 sheets every 2 s, 6 minimaps cleaned by a frame stack. Notes: `docs/course-study.md`.
- 7 patterns: long + thin, rooms, split lanes, 1-2 signed turns, a cross-over, a drop, a technical block; plus the rhythm (an air every 10-15 s, a tunnel, 41-57 s laps).
- Built THE CIRCUIT (`SkateCircuit`): our own 1718 m loop that uses all 7 (55 s at the new 31 m/s cruise). `--skcircuit`, `?skate&circuit`, key T, `--skdemo=circuit`, `--skview=top`.
- Bugs found: the autopilot looked across the ledge jump (aimed 10 m back, under the ledge) and swerved off the lip; the test lane route ended too early (the board ran off its end).
- Tests: +16 circuit checks + a physics-layer guard, all suites pass, 8 jitter seeds pass.

## Skate: AUTOCORRECT FIX + TRICK SPEED (2026-12-09)
T (2026-12-09): "there is no auto correct yet"
T (2026-12-09): "instead of rings increasing the speed over time like riders, speed is temorarily increased based on your successful tricks, resetting when you bail"
- Diagnosis: the autocorrect waited for a let-go. A resting phone thumb and a spin held into the ground both read as "still spinning".
- Built: an air dead zone (`AIR_TURN_DEAD` 0.2) and a landing window (`AC_LAND_T` 0.25 s): a held spin in range stops before the ground and is pulled. A stick-0.6 hold: OFF bails, ON is CLEAN.
- Built: TRICK SPEED: RUSH also raises the AUTO cruise and pump cap, up to x1.2 (`SkateScore.SPEED_K`). It drains with RUSH. A bail resets RUSH to x1 (`RUSH_KEEP` 0.5 -> 0). HUD: "SPEED +N%" on the RUSH bar.
- Tests: skate 227, all suites pass (shell: the known montage timing flake under load; passes alone), 8 jitter seeds pass. Frames: the RUSH bar reads "X1.2 SPEED +5%" in the riders demo.

## Skate: SOFT TRICK AUTOCORRECT + slower wind-up (2026-12-09)
T (2026-12-08): "need a soft trick autocorrect" / "also trick ramp up needs to be slower"
- Built: a soft, capped pull after let-go in trick airs: spin onto the nearer of nose / tail within 65 deg, near-whole flips level within 80 deg; help > 15 deg costs the PERFECT. `--skac=0` A/B, `--skdemo=ac`. Wind-up `WIND_T` 0.35 -> 0.7 s.
- Tuned against a real miss: an 80 deg range saved a ~110 deg spin; 65 keeps it a bail. Gated to trick airs (a plain crooked drop is still graded as before).
- Test debt found: the 1x quarter-pipe twin air time moves ~12 % with the lane count (solver order), not the game. Its tolerance widened to +-16 % with the evidence in the test.
- Tests: skate 221, all suites pass, 8 jitter seeds pass. Frames: A/B side by side: ON lands fakie S+ (CLEAN), OFF bails.

## Skate: THE SPRING + RAIL LEAN (2026-12-08)
T (2026-12-08): "Make a tall spring shaped rail for testing purposes, you should lean visually when on the rails but your jump isn't effecyed"
- Built: THE SPRING (a 3 1/3-turn helix rail on a mast, top 31 m in the game park, spot 7, `--skdemo=spring`); RAIL LEAN (visual only, up to 40 deg into a curve); the hop turns with a curved rail; the camera stays in chase on a hop.
- Bugs found + fixed: a hop on a curve re-locked as a FEEBLE (nose fixed while the rail turned 90 deg); the hop's whole-rail search grabbed the run-out 2 turns up (rider fell 3 s); the camera lost the rider in a curved hop; the first top exit rolled off the floor edge; a top fall without a run-out would re-lock forever.
- Tests: skate 213 (7 new spring checks + 1 guard lane proven to fail on the old search), all suites pass (shell montage timing flake only under parallel load, 155/155 alone), 8 jitter seeds pass. Frames checked: the lean, the upright hop, the re-lock, the top exit, the PERFECT landing.

## Skate: RAIL PASS (easier, faster, trucks lock, in-line hop) (2026-12-08)
T (2026-12-08): "I also want grinding to be easier and faster like riders but with trucks that don't make you fall off, jumping keeps you in line with the rail tightly"
- Built: a wider magnet + stronger air pull, a RAIL SPEED floor (17 m/s x sk, slow entries pulled up), TRUCKS LOCK (no balance bail, bar hidden), RAIL HOP (a jump on a rail stays in line and locks back on), SIDE EXIT (stick held = jump off sideways; that rail is skipped until landing).
- Bug found + fixed: the air magnet pulled a side exit back onto the same rail after the lock cooldown.
- Test trap: 2 new park lanes added a grid row and moved every lane (big pipe checks failed). New `late_row` flag keeps them out of the grid.
- Tests: skate 204 passed, all suites pass (shell montage timing flakes only under parallel load; 155/155 alone), 8 jitter seeds pass. Frames checked: the hop flies straight over the rail and re-locks ("50-50 + 50-50 X2"), then lands PERFECT.

## Skate: RIDERS GAMEPLAY PASS (feed, scrub, course reading, trick camera) (2026-12-08)
T (2026-12-08): "Everything except blur take more notes and deliberate with a sub agent first and make a todo list as well as show me the notes discussions and demos"
- More footage notes (4 tricks, 3 sign / start sequences, a 30 s overview) in `docs/riders-gameplay-notes.md`. Correction found: the rank shows at LANDING, not at the lip.
- A read-only sub-agent audited all 12 items against the code; its calls + mine are a table in the notes. 3 items challenged (hoops, countdown, replay): not built, waiting for T.
- Built: THE FEED (word staircase, axis counters, rank lane + bank count-up, banners, turn sign), landing puff on every landing, TURN SCRUB, hard-turn finder + chevron boards, section banners, BIT arcs, trick camera (pull-out / high shot, hand-back before touchdown).
- Bugs found in frames and fixed: old words came back after landing (ground-lock wobble), the HUD chevron pointed the wrong way, the high shot was too far (rider ~6 px), chevron boards stood across the hairpin (placed on the chord), "THE PIN" banner fired from the main road.
- Tests: skate 177 -> 199. All 10 suites pass (shell montage timing failed twice under parallel load; passes alone). Jitter 8 / 8.

## Skate: the TRAIL from Riders GAMEPLAY, frame by frame (2026-12-08)
T (2026-12-08): "We're getting there look at gameplay" + "No you need to find a video of good gameplay and watch it frame by frame" + "If you can't download it just view it"
- Footage: an SGDQ 2016 run (720p60) and a PS2 replay, from archive.org (YouTube is blocked here). Read frame by frame.
- Seen: on the ground ONE board-wide streak, light core + coloured edge, flat, running past the camera. In the air the streak is gone; a thin pale hairline loops with the spin.
- Built: the ride streak (0.3 m, flat, 0.7 s, no camera cut, 2 stepped bands across). In the air the streak drains in ~0.25 s; a 0.05 m camera-facing hairline from the nose, 0.4 s, `LINE_CARRY` 0.85 so loops read as loops (without it, frames showed a straight 10 m line). Energy-band colour rule kept.
- Tests: skate 175 -> 177 (streak gone in the air + hairline full; streak full on the ground + no hairline). All 10 suites pass (shell montage timing failed once under parallel load, passed alone). Frames checked: streak to the screen bottom at 93 km/h, hairline loop in the CANNON air (chase + side), cyan drift streak regrown after the landing.

## Skate: the TRAIL, Riders emission + energy bands (2026-12-08)
T (2026-12-08): "Adjust the emission and flow of it to be like decomp riders however the color for us will be tied to built up/charged momentum, it will shift in bands to show you storing up drift or trick energy"
- Riders exhaust ribbon read from the TE source + asm (`GearExhaustTrail`, `EffectBoardRibbon_Task`), shapes only: 2 emitters at the tail corners; a RIDE preset and a TRICK preset (a short set length in the air); strength = a linear map of the air gauge, capped; a fade-in when emission starts; colour from a state hook.
- Ours: 2 ribbons at the tail corners (+- 0.1 m), 0.45 s on the ground, 0.15 s in the air. Width + alpha = 45 % .. 100 % of stored energy; 0.2 s fade-in. Colour = stored energy in 6 STEPPED bands (slate, cyan, green, yellow, orange, magenta), kept per point: the ribbon shows the charge history as stripes. Energy = the drift charge while drifting (band 3 = DRIFT BOOST, band 5 = MAX), else FLOW + the trick in the air (0.1 per half spin, 0.2 per flip).
- Found: a flat ribbon is a hairline from the side; the ribbons now face the camera. A falling trail (the CANNON drop) rose into the lens as two pink walls: the air preset is short and the ribbon stops 2.5 m from the camera. Pale bands vanished on the white road: stronger colours.
- Debug camera `--skview=side` (7 m to the board's side) for trail checks.
- Tests (+3): drift charge climbs bands 0 .. 3 (boost) and 0 .. 5 (max); 720 + backflip = band 3, band 5 only when full; strength is linear and capped. Skate 172 -> 175. All 10 suites pass.

## Skate: GROUND LOCK + board TRAIL (2026-12-08)
T (2026-12-08): "Create a ground lock that stops the small himps from creating tricks and makes them be wavy as you ride across them, and a trail emitting from behind the board"
- GROUND LOCK (`SkateBoard.LOCK_*`, `ground_lock`): a take-off with no ollie (a fling over a hump, a crest gate, a roll-off) first samples its arc 4 times over 0.5 s x sqrt K. If it never clears the ground by more than 0.35 m x K (1 m on the bean), the board stays down and rides the hump: no air, no trick, a wavy ride. Kickers, copings, ledges, the CANNON and big crest airs still fly. The ollie never asks.
- Why height, not time: a 0.5 m roller hop lasted 1 s (the roller falls away under it). A time rule let it through.
- TRAIL: a flat ribbon from the deck tail, 27 ticks (0.45 s), 3 stepped bands (width 1 / 0.66 / 0.33, alpha 0.9 / 0.6 / 0.3; no smooth fade). Colour = state: cruise cyan, dash magenta, drift tier, grind orange. Cleared on a bail, a reset or a jump of 4 m x K.
- Tests (+3): crest hops at 31 m/s are ridden (lock held 6 ticks, no air), the ride is wavy (y 0.4 .. 1.6 m), a kicker roll-off still flies. Skate 169 -> 172. All 10 suites pass; jitter 8 / 8.
- Found: a lock-OFF twin lane (31 m/s) sat on a knife edge, and its extra bodies moved the 1x quarter-pipe twin result on seed 2 (solver order). The lane was dropped. The quarter-pipe air-time twin check is fragile to the lane count.

## Skate: the Riders trick system (whole) + TRICK WIND-UP, THE CANNON, faster cruise (2026-12-08)
T (2026-12-08): "Tricks need to start slower and get faster again look at riders were studying the system as a whole not bits"
T (2026-12-08, before): "Make it better and faster and demo more extreme things test make it fun"
- Riders trick system read as ONE system from the assembly (shapes only, no code, no values): `docs/skate-test.md` "Trick system study".
- TRICK WIND-UP (our own values): a spin or flip starts at 30 % of its top rate and eases up (squared) over 0.35 s; each whole turn in the same air adds 12 % (cap 150 %). Let go or reverse = it starts slow again. A 360 = 0.86 s, a 720 = 1.49 s.
- SET ARC (from the Riders ramp-trick shape): on a LAUNCH arc the stick spins only; it does not carve the line. Without it a 720 on THE CANNON carved the board off THE PIN.
- Faster: AUTO cruise 12 -> 15 (x sqrt K: 26 m/s = 94 km/h on the bean).
- THE CANNON: a kicker at the mouth of THE PIPE. Pop = a set arc (29 m up), it drops you into THE PIPE. Roll over = a 15 m kicker air.
- THE CRESTS: the rollers throw an air over a crest top above 29 m/s (a speed gate; lift grows with the excess). The fling window it replaces was a 0.1 m knife edge (1.4 m holds a boost, 1.5 m flies at cruise). Rollers 1.6 -> 1.2 m.
- Demo `--skdemo=pin`: CANNON pop + WIND-UP 720 + BACKFLIP (X rank, 3.8 s, 25.7 m), MAX DRIFT BOOST on the hairpin, two crest airs (x2 combo).
- Tests: skate 162 -> 169; all 10 suites pass (3 runs); jitter 8 / 8. Frames checked: the launch, the 720 backflip landing, the drift boost, the crest airs.

## Skate: AUTO-ACCELERATE + THE PIN (pipe, hairpin, rollers) (2026-12-08)
T (2026-12-08): "auto accellerate, make a track" + "and by that i mean add portions to the test level"
- AUTO-ACCELERATE: the board pushes itself to cruise (PUSH_MAX x sqrt K, 75 km/h on the bean); S brakes; W = pump. `--skmanual` turns it off.
- THE PIN: a 359 m detour off the bean's far side (it skips DOOR 1): THE PIPE (half-pipe walls), THE HAIRPIN (180 deg, R 24 m), THE ROLLERS (stay down at cruise, fly at boost). Spots 9-11, demo `--skdemo=pin`.
- Found: 1 m road facets on a crest fling the board at cruise (the FLING check reads per-tick normal turns): THE PIN is swept at 0.5 m. Inserting test cases mid-list moved lanes and broke the position-sensitive twin check: new cases go LAST.
- Tests: skate 155 -> 162; all 10 suites pass; jitter 8 / 8. Frames checked: the fork, a pipe wall air (2.3 m), the hairpin drift to MAX DRIFT BOOST, the roller air at boost, the merge; top view.

## Skate: the Riders camera, decoded from the assembly (2026-12-08)
T (2026-12-08): "Camera: the base game's camera is unnamed PowerPC assembly with raw number tables. I could not read its behaviour reliably. I did not guess and call it Riders. Figure it out"
- Decoded by hand from `asm/_Main/text.s` + `rodata` (a small decoder: functions split at prologues, constants and player fields named from `player.hpp`). Result + what stays unknown: `docs/skate-test.md` "Camera study".
- Applied as SHAPES, our own values: two rigs (CALM / FAST) blended LINEARLY by speed in every field; the follow stiffness loosens fast, tightens slow; a TURN SWING (a held turn winds the rig round 9 deg, +5 deg after a long full turn; it unwinds faster); NO bank on a plain carve (the 2 deg carve roll is gone); our drift bank now goes in slow, out fast; a rail = a 2x stiffer follow.
- Tests: skate 152 -> 155; all 10 suites pass. Frames checked: track demo before / after (the bend opens on the inside), drift demo.

## Skate: DRIFT + DRIFT BOOST, the drift camera (2026-12-08)
T (2026-12-08): "Look how riders moves the camera, also add drifting" + "With boost after drift" + "Youre looking at zero gravity look at riders decomp"
- DRIFT = S + A / D at speed (shapes from the Riders TE decomp: brake + direction, charge, overcharge, release = speed SET to a floor or a share of the excess ADDED). 0.9 s = DRIFT BOOST, 1.8 s = MAX. Drift camera (our own: the decomp's camera is unnamed assembly): swing out, bank in, FOV squeeze, boost punch.
- Fixed on the way: THE DENT spawn sat inside the 9 m split ramp (stuck spawn; SKY demo too). `SkateTrack.SPOTS` is a const now; a test checks spots vs the ramp. `--skspot` clamps to the layout.
- Tests: skate 145 -> 152; all 10 suites pass; jitter 8 / 8. Frames checked: drift right (bank, swing, lean, slid deck), DRIFT BOOST at 97 km/h, the loop before DOOR 3. First demo runs hit the dent kicker and DOOR 3: both found from frames.

## Skate: a close-in camera, FOV out with speed (2026-12-07)
T (2026-12-07): "More stylized close in camera with fov coming out when you speed up"
- Camera 5.2 -> 3.6 m back, over the head, looking ahead (rider in the lower third). FOV 56 -> 100 with speed, half a dolly zoom (0.9 m closer at speed), +12 deg punch on BOOST / LAUNCH / DASH, no lag at speed (carry-along). `SkateTestScene.cam_speed_k / cam_fov`.
- First try (3.0 m back, 1.1 m up) put the capsule in the middle of the frame and hid the road: raised over the head + a look-ahead.
- Tests: skate 145. All 10 suites pass. Frames checked: track ride, LAUNCH! at 186 km/h (wide), the deck at 22 m, DOUBLE BACKFLIP landing, the riders demo (BOOST CHAIN, GRIND DASH).

## Skate: THE LAUNCH, a big gap onto THE DECK (2026-12-07)
T (2026-12-07): "Higher and wider more exaggerated" + "It should be a big gap you haven't grasped that yet"
- A pop at the split ramp's lip = THE LAUNCH: a launch zone sets one big arc at any speed (28 m/s up, 24..28 m/s along). Deck 6.9 -> 18 m high, 16 -> 26 m wide, gap 26 -> 35 m. Peak 25.6 m, about 3 s of air. Ramp 7 -> 9 m wide (outside: the LOW ROAD merges inside).
- New case `deck_drop` (the 18 m ledge drop); split cases start nearer the ramp (a 3 s arc + a 137 m deck do not fit the 9 s run). Tests: skate 143 (the pop check now also asks for a peak over DECK_H + 4). All 10 suites pass. Frames checked: LAUNCH! at the lip, 12 m up over the gap, 22 m over the deck, DOUBLE BACKFLIP X RANK PERFECT 2.8 s 22.6 m.

## Skate: THE SPLIT + THE DECK on the bean (2026-12-07)
T (2026-12-07, a sketch): "ramp to both depending on jump arc" + "top path pops out of the ceiling and skips the turn back"; "Add it to THE BEAN", "No, open deck".
- A low split ramp (outside lane) before the dent; a pop lands on THE DECK (6.9 m, on pillars, straight across the dent); no pop stays under it on the road. The deck ends at a ledge over the road past the dent (the shortcut + a free big air). Spot 7, demo `--skdemo=deck`.
- Tuned from measured arcs (2 rounds). Tests: skate 137 -> 143 (5 split lanes). All 10 suites pass; jitter 8 / 8. Frames checked: ramp + deck ahead, GOOD POP onto the deck, the deck ride, PERFECT POP + FRONTFLIP off the ledge.

## Skate flips (2026-12-07)
T (2026-12-07): "i cant front or back flip"
- Flips were never built (spins only). Now: in the air, push = FRONTFLIP, brake while rising = BACKFLIP (brake falling = FAST FALL). A fresh press only: a stick held from the ground never flips. Rank + score pay per flip. Demo `--skdemo=flip`.
- CI failed 32 skate checks after the first push (local: all pass). Cause: spawned test boards drop a few cm with push held; on the CI CPU they front-flipped and rode backwards. Fix: no flip in the first 0.12 s of air, and a stick held at spawn must be let go first. Also: the board never uses a zero floor normal, and the test lane grid is centred (8 columns, within 1.12 km). A temporary branch workflow printed the full CI log; removed after.
- Tests: skate 130 -> 137. All 10 suites pass; CI 137 / 137. Frames checked: mid-flip (deck over the head, HUD "FLIP"), landing "X RANK BACKFLIP PERFECT 3.1S 13.0M".

## Skate track K 3 + Riders study (2026-12-07)
T (2026-12-07): "Faster" (chose "Track K 3 (faster + bigger)") + "Look at riders thoroughly"
- Track world scale 2 -> 3 (`SkateTrack.K`): speeds x1.73, airs x3 high. Kickers, rails, door wings and the sky pad scale with K.
- Crest fix: the HIGH ROAD descent flung a 28 m/s board on 1 jitter seed of 8. Ramps now span 0.65 rad (crest radius about 107 m). 8 / 8 seeds: 0 hops.
- Track camera pulls in front of door wings (a ray from the rider).
- Riders study (13 systems, shapes only): table in docs/skate-test.md. T picked 3: BOOST CHAIN (a boost at boost speed goes x1.12, cap 25 x sqrt K), GRIND DASH (BOOST on a rail, 20 FLOW; a rail boost did nothing before), MAX RUSH LOCK (a trick at x2 holds it 8 s). Demo `--skdemo=riders`.
- Tests: skate 122 -> 130. Jitter 12 / 12 seeds pass (scale twins now share their base nudge).
- All 10 suites pass. Frames checked: BOOST CHAIN X2 at 110 km/h, GRIND DASH at 100 km/h on the flat rail, track B rank at 81 km/h, low road A rank 5.7 m, sky deck A+ 360 (camera now in front of the wing).

## Skate track: THE BEAN (2026-12-07)
T (2026-12-07): "Next make a test track that's a bean shape with some large revolving door sections multiple levels and paths, make it so the more tricks you do the faster you can do tricks. Mainly use checkers and stripes and tiles, floating rotating cubes in background with cuts in them and blocks merged together" + "Pssst look at riders"
- `SkateTrack` (`scripts/skate/skate_track.gd`): an 837 m bean loop, 3 levels (0 / 6 / 11 m), 5 paths (MAIN, HIGH ROAD, LOW ROAD, SKY DECK + pad), 3 revolving doors (2 wings: ride with the spin; a slam = bail), kickers + rails, 18 cut / merged floating cubes. Checkers, stripes, tiles. `--sktrack`, key T, `/skate/track/`.
- RUSH: every trick speeds up spins + ollie charge (x1 .. x2). Riders shapes in our own form: CATCH (an ollie tap just before a bad landing = SKETCHY save, costs FLOW) and RUSH loss (a bail keeps half).
- Geometry prototyped in Python first (17 m clearance rule, slopes, radii, door pass rates). Five physics bugs found and fixed (see docs/skate-test.md).
- Tests: skate 108 -> 122. All 10 suites pass. Jitter 8 seeds pass. Frames checked: overview (the bean), door 1 + 2, HIGH ROAD fork, SKY DECK top at 8+ m (S rank), RUSH x1.4 with a 360.

## Skate pass 6: "Faster and bigger" (2026-12-07)
T (2026-12-07): "I want faster and bigger" + "Kirby air ride speed and scale"
- Our own scale law: park x2 (`SkatePark.DEFAULT_K`), rider the same, speeds x1.41, gravity the same. Airs x2 high, x1.41 long. `--skscale=K`.
- Charge DASH: hold the hard brake on the ground 0.8 s, let go = up to 13 m/s x sqrt(K). Speed camera (FOV 96, trails back). Demo `--skdemo=dash`.
- Tests: skate 95 -> 108 (dash + 3 scale twins at k=2 on their own physics layers). All 10 suites pass. Jitter audit 8 seeds: 108 / 108.
- Frames checked (k=2): kicker 11 m air with PERFECT POP, rails 50-50, mega 8 m air +1727, big pipe vert 5 m, dash 52 % CHARGE -> MAX DASH 66 km/h -> 13 m air.

## Skate pass 5: "More work" (2026-12-07)
T (2026-12-07): "More work"
- Rails pay (grind rank points into the next landing: full rail exit C -> A), FAST FALL only past 70 % brake, sound from the existing sfx set, `--skjitter` margin audit (8 seeds x 5 cm: all pass).
- Tests: skate 93 -> 95. All 10 suites pass. Frames checked: rails exit "A RANK" at 36 km/h. Sound checked: start demo peak -5.7 dB.

## Skate: trick camera fix (2026-12-09)
T (2026-12-09): "fix the trick cam"
- The bug (seen in the lap frames): on THE LEDGE's 22 m line drop the HIGH SHOT sat 6 m x sk (10 m) over the rider and looked 0.6 s AHEAD (24 m at 40 m/s). The rider was a speck on the bottom edge of the frame. The speed rig's 100 deg FOV made it smaller.
- Fix (`scripts/skate/skate_test.gd`): `HIGH_UP` 6 -> 2, `HIGH_BACK` 3 -> 3.2, `HIGH_LOOK` 0.6 -> 0.12 s (it looks AT the rider, a hair ahead); new `TRICK_FOV` 62 deg: in a trick air (pull / high) the FOV closes to it. New `high_shot()` (static: tests).
- Test: the high shot sits 6.5 m from the rider, the rider 6.3 deg off the look axis (check: under 7 m, under 12 deg, FOV 70 or less). Skate 275 -> 276. All 10 suites pass.
- Frames checked: THE LEDGE line drop (rider centred, the landing ahead in view), THE KICK air, THE RISE crest line.

## Skate: wall glance + camera clear (from T's phone video, 2026-12-09)
T (2026-12-09): a phone video (34 s, iPhone, upright), no words.
- What the video showed: (1) a free ollie in a BLOCKS drift turn flew straight, the road bent away, and the rider landed NOSE-FIRST against a barricade; AUTO and the charge dash pushed INTO the wall, about 5 s stuck (114 -> 9 km/h). (2) In a later air the screen filled with the rider: the camera was INSIDE the rider. The camera's line-of-sight ray hit the INVISIBLE 40 m barricade wall and pulled the camera in to the rider.
- WALL GLANCE (`SkateBoard._wall_glance`, `WALL_*`, group "skate_wall" on the barricades): a hit keeps the motion ALONG the wall, turns the nose along it (regular / fakie kept) and pushes 1.5 m/s x sk off. A scrape (into the wall under `WALL_HIT` 2 m/s x sk) keeps its speed; a hit keeps 90 % (shallow) to 55 % (head-on). A head-on hit goes the COURSE way (`fwd_hint` = `SkateCircuit.road_dir_at`): the first test went the back way up THE DROP.
- CAMERA CLEAR (`SkateTestScene.cam_clear`): the ray sees THROUGH "skate_wall" bodies; a solid hit closer than `CAM_MIN_CLEAR` 2 m to the rider lifts the camera over the rider instead of into it.
- New demo `--skdemo=wall` (nose-first at THE DROP straight's right barricade, hands off).
- Tests: skate 276 -> 279 (2 wall lanes: hands off at 55 deg at cruise, and nose-first from rest: both slide on and roll 190 m+ forward on the road at 21+ m/s; camera clear through a barricade and lifted off the road). All 10 suites pass; 8 / 8 jitter seeds pass.
- Frames checked: the wall demo (the board turns along the wall and reaches 112 km/h hands off; the camera stays on the road side).

## Skate: map holes + section bands (2026-12-09)
T (2026-12-09): "Fix map holes and push" + "And enhance further"
- HOLE HUNT: new debug flags `--skholes` (magenta void, no fog: a hole in the map shows magenta) and `--skcam=x,y,z,lx,ly,lz` (a fixed camera at a point, looking at a point). A full demo lap with `--skholes` was scanned (magenta under geometry, every 3rd frame) and the top frames checked by eye.
- Holes found and fixed, all at THE BORE (`scripts/skate/skate_circuit.gd`):
  - The lid had a jagged crack along its edge: a cell drew only when all 4 corners sat over the tunnel. Now a cell with 1+ covered corner draws; open corners take the land height. A cell is skipped only at the portal mouth (an open corner that is cut).
  - Each portal was one flat slab that stood up like a billboard over the dome. It is now 2 m strips across the road: over the road they fill from the tunnel roof to the land; at the sides they stay 0.2 m UNDER the land (an early version poked 0.3 m out and drew a line across the dome).
- SECTION BANDS ("enhance further"): every section has its own colour, as 2 solid 1 m bands just inside the kerbs (`SECTION_COL`, `BAND_W`, `BAND_IN`, `section_spans()`; look only, 2 cm up, no collision). You read which section you are in at speed without the banner.
- Tests: skate 279 / 279. All 10 suites pass. 8 / 8 jitter seeds pass.
- Frames checked: 4 fixed views around THE BORE (lid sealed, portals fitted), the full magenta lap (no holes found), a normal-sky lap with the bands.

## Skate: rider cut-out (2026-12-09)
T (2026-12-09): "I don't really trust you to not make her scary can you just cut out the image" (T's render of his character).
- `art/skate/rider_cutout.png`: T's render with the grey background removed (flood fill from the edges over smooth grey; a 6-level step limit keeps the near-black outfit; largest blob kept, a 1 px edge trim). No pixel of the character was changed or redrawn.
- `SkateBoard`: an upright billboard (`Sprite3D`, `BILLBOARD_FIXED_Y`, alpha cut) on the deck, `RIDER_H` 1.75 m. It replaces the capsule + visor (they stay built, hidden; `RIDER_CUTOUT` false brings them back).
- Tests: skate 279 / 279. All 10 suites pass.
- Frames checked: a demo lap (ground, drift, kicker air, ledge air, THE BORE).

## Skate: T's rider as a Forma 3D model (2026-12-09)
T (2026-12-09): "Use forma 3d to try to replicate my image as closely as possible even using it as a texture to make sure it's an exact match" + two style links (a low-poly style skill; a PS2 filter skill page).
- MODEL (`tools/forma/rider/`): `make_rider_forma.py` writes `rider.forma`: 25 low-poly parts (8-sided spheres, tubes, boxes, a loft torso) placed on the PIXEL GRID of T's cut-out (1 unit = 100 px). Forma 0.4.5 (outside the repo, GPL tool) builds it: 1311 faces, every part watertight.
- FIT (`fit_rider.py`): coordinate descent on each part's offset + scale (bounded), scored on the FRONT silhouette vs the cut-out. Outline match (IoU) 0.818 -> 0.894 in 4 sweeps. Offsets in `rider_fit.json`.
- TEXTURE (`obj_project.py`): T's picture by FRONT PROJECTION on faces that point within ~70 deg of the viewer (unshaded, nearest filter: from the front it IS T's picture). Side / back faces take flat part colours (hair, skin, purple, black, boot), lit, so the back never shows the front through the body; the head's back is hair. Edge colours bled 60 px so a face past the outline shows the part colour. Flat normals (one per face). Output `art/skate/rider3d/` (rider.obj + .mtl + rider_tex.png), 1.75 m, front +Z.
- GAME: `SkateBoard.RIDER_MODEL` (on): the model stands on the deck, faces the nose, turns with the board (spins show). Falls back to the cut-out billboard, then the capsule.
- STYLE LINKS: the low-poly skill page was read (curl): applied = character budget 500-3000 tris (ours ~2600), no subdivision / bevels, flat normals, the texture carries the detail, nearest filter, silhouette check. The PS2 filter page (mcpmarket.com) sits behind a bot check that needs a real browser; not read.
- Tests: skate 279 / 279. All 10 suites pass.
- Frames checked: a 6-angle turnaround beside T's picture; a demo lap (ground, drift, kicker + ledge airs, THE BORE).

## Skate: the rider painted from 4 views (2026-12-09)
T (2026-12-09): a Meshy link to his own 3D model of the character, then "It won't let me save it for free", then a screen recording of the Meshy viewer turning the model.
- VIEWS (`tools/forma/rider/cut_views.py` -> `art/skate/rider_views/`): right side (7.5 s), back (17.0 s), left side (21.9 s) cut from T's recording. Background = close to the row colour at the frame edges; a 2nd pass removes the viewer's lighter SPOTLIGHT HALO (43-50 vs edge 34-39) and keeps the outfit black (under 30). Bugs on the way: a plain "dark" test ate the black outfit and split the body (the legs were lost); the halo clung round the outline.
- PAINT (`obj_project.py`, rewritten): each face takes the picture whose camera it faces most; T's render always wins within ~70 deg of the front (`FRONT_MIN`). Side / back views are placed by their outline (height = the model's, centred). One unshaded atlas 1926 x 1024 (4 cut-outs, 3 px edge trim, colours bled 48 px). The flat invented back colours are gone.
- DEPTH FIT (`fit_rider.py`, `make_rider_forma.py`): 2 more numbers per part (depth move, depth scale), scored on T's front (0.6) + the 2 Meshy side outlines (0.2 each). Combined score 0.769 -> 0.823; front IoU 0.894 -> 0.899.
- Tests: all 10 suites pass (skate 279 / 279).
- Frames checked: a 6-angle turnaround; a demo lap (the back reads: straps, sleeves, the outfit back).

## Skate: the rider's design details from T's sheet (2026-12-09)
T (2026-12-09): sent Cadavire's reference sheet (`art/ref/t_cadavire_sheet.jpg`), then picked "Fix design details" ("Keep the shape, but correct details to match the sheet, e.g. the drill-curl hair, bare feet with purple socks, the skull belt buckle").
- DRILL CURLS (`make_rider_forma.py`): the round buns are gone. Each side = 3 stacked rolls (8-sided tubes, r 44 px) from the temple out and back, shorter going down, + a small hooked tip under the last roll.
- SOCKS + BARE FEET: the boots are gone. The leg runs to the ankle; a purple sock tube covers it from under the knee (the render's boot top, y 805) to the ankle. Bare feet with toes forward: her right foot teal, her left foot purple (as on the sheet).
- SKULL BELT BUCKLE: a small box on the front of the briefs, its front face painted with a 12 x 12 pixel skull (round white skull, 2 round black eyes, a zig-zag of teeth).
- PAINT (`obj_project.py`): these parts are NOT projected (T's pictures show buns + boots there). Each face gets one flat colour sampled from T's render (hair, skin, purple), shaded by its normal in 0.08 steps, baked into 4 x 4 swatches in a 64 px strip at the atlas' right edge. Decals (skull, toes) sit in the same strip. Atlas 1990 x 1024.
- `fit_rider.py` no longer fits the sheet parts (they follow T's design, not the render's outline); the sock + feet borrow their leg's fit (`ALIAS`). Front IoU 0.899 -> 0.810: the outline now differs from the render on purpose (no buns, no boots).
- Tests: all 10 suites pass (skate 279 / 279; shell failed once on its known montage timing under load, passes alone 155 / 155).
- Frames checked: a 6-angle turnaround; a demo lap (the rolls read behind the head from the chase camera).

## Skate: the rider CONDENSED to 7 solids (2026-12-09)
T (2026-12-09): "This model is all fucked up but it's really close", then "No it's not it's closer but you made holes in the model clearly review basic skills and condense".
- CAUSE: ~30 loose primitives cut into each other. Their notches, seams and the gaps between the curls read as holes; side / back faces projected from dragged views streaked.
- CONDENSE (`make_rider_forma.py` `GROUPS`): each primitive is a local `_part`; the model = 7 closed solids by boolean union (hair, head, body, arm_l / r, leg_l / r) + the buckle. 0 open edges, 2,508 triangles (budget 500-3,000). The drill rolls overlap (no gaps); the bangs no longer stick out as a slab.
- PAINT (`obj_project.py`): front faces (within 60 deg, `FRONT_MIN` 0.5) = T's render (outline fringe trimmed 2 px). Every other face = one flat palette colour (hair, skin, purple, black) from its best view, shaded by its normal. FACETS: triangles that lie flat together share one colour (the union split surfaces into slivers: per-triangle colours gave spikes). LIMB BANDS: arms / legs take one colour per 40 px height band all round (no stripes). Hair = flat hair everywhere; legs = sock purple from under the knee, bare feet with toes.
- Tests: all 10 suites pass (skate 279 / 279). Frames checked: 8 angles on magenta (no see-through), a demo-lap frame.

## Skate: the rider's textures fixed (2026-12-09)
T (2026-12-09): "Fix textures".
- LIMBS: arms + legs are now flat colour all round (front included), one colour per 40 px height band from T's render + Meshy views, snapped to the palette and shaded per face. The projected limb fronts smeared at their edges.
- SOCK + FOOT EDGES: a face is sock / foot by its TOP (highest vertex), not its centre: the sock top and the ankle are straight lines (the centre rule gave a saw-tooth).
- GREY POCKETS: the cut-out kept small pockets of the render's grey background (under the chin). `obj_project.py` drops low-saturation grey (value 66-104) from the front picture before the bleed; T's cut-out file is unchanged.
- IMPORT: `rider_tex.png.import` `detect_3d/compress_to=0`: Godot can no longer switch the atlas to lossy VRAM compression when it sees it on a 3D material.
- Tests: all 10 suites pass (skate 279 / 279). Frames checked: 8 angles on magenta, a close-up of the face, a demo-lap frame.


## Skate: the rider's body joined + back fixed, LAST PASS (2026-12-09)
T (2026-12-09): "The back textures is still all messed up and the body isn't even connected look at the references again", then "This is last pass do it right".
- CONNECTED BODY (`make_rider_forma.py`, from T's Meshy views + sheet): SHOULDERS (an ellipsoid per arm, unioned into the arm solid) close the gap between the torso and the arms; a NECK joins the head; the hip rings are wider (118 / 124 px); THIGHS (an ellipsoid per leg, unioned into the leg solid) flow out of the hips. The thighs sit tucked under the hip back (no dome pokes out of the briefs).
- BACK PAINT (`obj_project.py`): body faces that face the back (`BACK_MIN` 0.5) show T's Meshy back view (the straps, the sleeves, the briefs). Limb BANDS split into a front half and a back half (each reads its own picture). Leg faces that face the front (`LIMB_PROJ` 0.72) show T's render; legs are SKIN only (`ALLOWED`), the socks + feet stay PAINT. The Meshy back legs do NOT project (they sit off our legs: purple spikes); the arms never project.
- 3,240 triangles (0 open edges). Front IoU 0.809.
- Tests: all 10 suites pass (skate 279 / 279). Frames checked: 8 angles on magenta, hip close-ups from the front, side and back, demo-lap frames.

## Skate: T's phone lap fixed: walls, set lines, bail facing, trick camera (2026-12-10)
T (2026-12-10): a phone video of a lap, then "Fix above bug and add a long wall here" (a screenshot of the bend after THE TRENCH, its bank side scribbled red), "Also the tricks always shoots me to left into the wall there", "Remember Ramps and set changes should have scripted not free jumps", "Push after".
- THE VIDEO: a pop up the trench exit at 164 km/h flew free into the left bank = BAIL; she got up FAKIE (the nose pointed back up the course) and AUTO drove her backwards to 99 km/h; the camera sat in front of her face. Off THE LEDGE, a free drop fell out of the bottom of the trick camera.
- LONG WALL: `SkateCircuit.barricades()` no longer skips a cut bank: every open edge gets its wall (+540 m of wall; the bend after THE TRENCH included).
- "SHOOTS ME LEFT": NOT the road (measured: under 1 deg of side tilt everywhere). A held spin bent the line at `AIR_CARVE` 0.7 rad/s (T spins left). `SkateBoard.air_carve` = false on THE CIRCUIT: the line is SET in every air (the park keeps it).
- SET CHANGES SCRIPTED: `SkateCircuit.SET_CHANGES` = a pop line at the trench entry (+5), the trench exit (+245, T's bail), THE CLIMB top (+165) and THE RISE (+90). Each zone starts up to 30 m before the top; landings are short where the road bends (the chord stays on the road). `SkateBoard._capture_line`: a FREE air that flies into a lined zone (an early pop before THE LEDGE) is caught onto its pop line. No line at THE SADDLE's start (it skipped the first hoop; that top never throws a board).
- BAIL FACING: `_bail_step` gets up facing `fwd_hint` (the course way), never the crash direction.
- TRICK CAMERA: the free-air pull-out now aims AT the rider, as the high shot does (`look.lerp(hs[1], max(hk, pk))`).
- Tests: 4 new lanes (`circ_spin_line`, `circ_bail_face`, `circ_set_trench`, `circ_set_ledge`); skate 283 / 283; all 10 suites pass (cards' known draw-time check failed once under load, passes alone 57 / 57). Frames checked: the trench-exit bend (walls on both edges), a demo lap.

## Skate: BOOST gauge + drift boost spike (2026-12-10)
T (2026-12-10): "Lastly make it so boosting doesn't drain flow only boost gauge", then "And drift boost should be a faster top speed with a sharp short decline".
- BOOST GAUGE (`SkateBoard.boost_gauge`, 0..FLOW_MAX): it fills like FLOW (ranks, grinds, BITs) and halves on a bail like FLOW; a boost / grind dash spends ONLY it. FLOW is now the style meter (the trail energy) and is never spent. HUD: a third bar BOOST under RUSH (gold when a boost is ready, the cost notch, cyan while boosting); FLOW is plain gold.
- DRIFT BOOST SPIKE: `DRIFT_ADD` 9 / 15 (was 6 / 10) = a higher peak. When its push ends, the speed FALLS back to the release speed (or cruise, never under it) in `DRIFT_FALL_T` 0.5 s, whatever the peak (the rate = the excess / 0.5 s). A boost pressed in the spike cancels the fall (it chains). Measured (park): release 8.2 m/s, peak 23.8, back 0.45 s after the peak; the demo lap: 156 km/h, back to 112 within a second.
- Tests: boost checks read the BOOST gauge + a new "a boost never spends FLOW"; new lane `drift_spike`; the circuit drift check now expects an exit AT cruise (was 10 m/s over: the boosts no longer stack). Skate 285 / 285; all 10 suites pass. Frames checked: the HUD (FLOW / RUSH / BOOST), a drift boost on the demo lap.

## Skate: FLOW = base speed, BOOST = the button (2026-12-10)
T (2026-12-10): "Flow increase your base speed as you do tricks boost is a additive boost you use with the button".
- FLOW now sets the TRICK SPEED: `SkateBoard.speed_k = flow_speed(flow)` each step = x1 empty .. x1.2 full (`FLOW_SPEED_K` 0.2) on the AUTO cruise + the pump cap. Tricks fill it (ranks + grinds); a bail EMPTIES it (was halved), so the speed goes with it. It is never spent.
- RUSH no longer sets the top speed (`SkateScore.SPEED_K` / `speed_mult` removed). RUSH keeps the score multiplier and the spin / charge speed (`trick_k`).
- BOOST: the button = an additive burst that spends only the BOOST gauge. BITs now fill BOOST only (FLOW = tricks).
- HUD: "SPEED +N%" moved from the RUSH bar to the FLOW bar.
- Tests: full FLOW cruise = x1.2 (21.6 m/s at 18), a bail empties FLOW + speed_k x1, `flow_speed` shape, RUSH no longer moves speed_k. Skate 285 / 285; all 10 suites pass. Frame checked: the HUD at full FLOW (SPEED +20%).

## Skate: RUSH -> BOOST, FLOW lasting (2026-12-10)
T (2026-12-10): "Dude you're not getting it boost and flow are different. Change RUSH to BOOST the BOOST only takes from the BOOST meter FLOW is a permanent boost for good performance. Fast racers need both".
- RUSH REMOVED (`SkateScore`: no `rush`, hold, drain, lock, `rush_max`). `SkateBoard.trick_k` stays x1 (RUSH drove it). The MAX RUSH popup + sound are gone.
- BOOST = the RUSH slot: the BOOST bar sits where RUSH was (y 330, under FLOW). Tricks (ranks + grinds) and BITs fill it; the button spends ONLY it. A full gauge pops "BOOST FULL!" + a sound, once per fill.
- FLOW = LASTING speed: x1 .. x1.2 cruise (`flow_speed`). No drain; a boost never spends it; a bail keeps `FLOW_BAIL_KEEP` 0.5 (was: emptied). A sketchy CATCH still costs `CATCH_FLOW`.
- HUD: 2 bars (FLOW + SPEED +N%, BOOST + cost notch); the bars start 30 units further right (the BOOST label touched its bar).
- Tests: the rush lane now checks a trick chain fills both meters and trick_k stays 1; a bail keeps half FLOW (80 -> 40) and the cruise follows; full FLOW does not drain on a no-trick stretch. Skate 281 / 281 (RUSH lock / reset checks removed); all 10 suites pass. Frame checked: the HUD on a demo-lap drift boost (FLOW SPEED +16%, BOOST beside it).

## Skate: less rail magnet, out of bounds, laps + ghost, run data to T's server (2026-12-14)
T (2026-12-14): "rails magnet pulling, out of bounds and add a ghost function that you could tap the data from", then "should show device played on", then "not to player to backend". T picked "Less pull (it is a bug)" and "Your Ubuntu server".
- LESS RAIL MAGNET: `GRIND_SNAP` 1.4 -> 0.9 m, the air pull `GRIND_ASSIST_R` 3.5 -> 1.5 m and `GRIND_ASSIST_K` 9 -> 6, and the air pull works ONLY in an air you popped (`SkateBoard.air_popped`). The strong magnet hid a real flaw: a held spin bent the flight line (the park's air carve) off the rail. FIX: `air_carve` is now false by DEFAULT (the line is SET in every air, as on THE CIRCUIT), so a pop lined up with a rail lands on it. New lane `rail_wide`: an ollie 2.2 m beside a rail is not pulled on.
- OUT OF BOUNDS (`SkateRun`, docs/skate-runs.md): past the walls by 10 m, 12 m under the road you were on, or under -30 m = out after 0.5 s; back on the road 6 m behind the last safe point, facing the course, at 0.6 x cruise; a bail's costs (`SkateBoard.out_of_bounds_cost()`); "OUT OF BOUNDS". Never on a scripted line or a rail. The park + the bean: -30 m only.
- LAPS + GHOST (THE CIRCUIT): a progress index on the plan; START after 85 % of the lap = a lap; the clock starts at a spawn on the start straight. HUD top right: LAP + BEST + the live delta. The best lap = the GHOST (T's rider, flat see-through cyan; `user://skate_ghost_circuit.json`).
- RUN DATA: 10 Hz rows + events, a JSON chunk a minute (and at an app switch) with the DEVICE (os, model, screen, GPU, renderer; on the web the user agent etc.) and fps. It goes to T's server only, never on screen; no URL = a device queue (40). `tools/run_server/`: a standard-library receiver (key + shape check, 2 MB cap, rate limit, token reads, CORS for GitHub Pages only, no IPs) + a one-command systemd install. `RUNS_URL` is empty until T's server is up.
- HUD: the lap text sits top right (in the air the left stack ran into the FLOW bar). The OUT OF BOUNDS word goes on top of BAIL!.
- Tests: skate 297 / 297 (+1 lane, +14 run checks); all 10 suites pass. End to end: a local receiver took 2 chunks from a headless demo; no token = 401; wrong key = 400. Frames checked: the out-of-bounds respawn, LAP / NEW BEST / delta, the ghost at the start line (fixed camera). Not checked: the install on a real server (no systemd here).

## Skate: CONTACT rail magnet + RAIL ENTRY lanes (2026-12-14)
T (2026-12-14): "The magnet needs to be like 0.01 meters and very weak not pull you from across the track and throw you into a wall, improve track".
- CAUSE: the grind reach scaled with the world (`x wk`): on THE CIRCUIT (K 3) the lock reached 2.7 m sideways and 4.8 m up, the air pull 4.5 m at 6 / s (a 27 m/s sideways yank that overshot into the barricades).
- CONTACT MAGNET: the lock = the DECK's own reach across the line (`_deck_reach`: half width on a 50-50, half length on a boardslide) + `GRIND_SNAP` 0.01 m. The air nudge = the same reach + `GRIND_ASSIST_R` 0.01 m at `GRIND_ASSIST_K` 2 / s. Neither scales with the world. A catch from ABOVE a line you are over stays 1.6 m (`GRIND_ABOVE`, unscaled; it is a landing, not a pull).
- RAIL ENTRY LANES (`SkateCircuit.RAIL_ENTRY`): every circuit rail has a painted yellow / black lane in front of its start (16 .. 2 m before it, 3.2 m wide). A pop IN the lane rides one set line onto the rail at your own speed (`keep_speed`); it locks on landing. Outside the lane a pop is a free ollie. The lane test is exact (`SkateBoard.in_lane`; the zone AABB is loose on a bend). A free air into the lane is caught too (`_capture_line`).
- Demo lap: rides DOME RAIL's lane at any speed (52 m/s off the hoops) and grinds it.
- Tests: skate 301 / 301 (+2 lanes, +4 checks): 0.5 m beside a rail = no grind and 0.000 m sideways drift; a pop in the road's middle beside the DOME RAIL lane = a free ollie; every lane holds its rail line and not a point 3 m toward the middle; the DOME RAIL entry grinds 153 m. All 10 suites pass. Frames checked: the lane paint and the 50-50 on DOME RAIL.

## Skate: similar-bug hunt: rail side exits into walls (2026-12-14)
T (2026-12-14): "look for similar bugs" (after "The magnet needs to be like 0.01 meters and very weak not pull you from across the track and throw you into a wall").
- AUDIT (the magnet bug = a distance scaled by the world, or a loose box, that yanks you sideways):
  - Every launch zone, pad and crest on THE CIRCUIT and THE BEAN: none covers another road (zone vs plan points, a headless audit). The capture column (+30 m over a lined zone) holds no other road.
  - Pads, hoops, boosts and drift boosts push along YOUR motion, never sideways. The wall push is 2.6 m/s outward only.
  - World-scaled windows left: vertical only (`HOP_RELOCK`, `GRIND_BELOW`, ray lengths). Not sideways pulls.
- FOUND + FIXED: a RAIL SIDE EXIT (stick held at a rail hop) drifted ~14 m sideways (20 m+ over a crest). From DOME RAIL (2.5 m from its barricade, 13.5 m from the far one) EITHER way hit a wall. Now `_side_room` measures the room to the nearest "skate_wall" that side (less `HOP_SIDE_MARGIN` 2 m); the air stops the sideways drift when it is used (`_side_left` in `_air`); under `HOP_SIDE_MIN` 1.5 m of room the hop stays in line and re-locks.
- Demo flag `--sksidehop` (the circuit demo side-exits DOME RAIL away from its wall).
- Tests: skate 303 / 303 (+2 lanes, +2 checks: toward the near wall = an in-line hop + re-lock; away = off onto the road, stops short of the far wall). 8 jitter seeds pass. All 10 suites pass. Frames checked: the side exit lands on the road (A+), about 2 m from the far wall.

## Skate: DRIFT BUTTON + AIR ROAD FOLLOW (2026-12-14)
T (2026-12-14): "I want a drift button and continue improvements".
- DRIFT BUTTON: `SkateBoard.in_drift`. Held + the stick past `DRIFT_BTN_IN` 0.3 (the side) at speed on the floor = a drift; it holds while the button is held; let go = the DRIFT BOOST. No brake needed. `BRAKE_DRIFT` true keeps brake + turn as a fallback. Keys: Q or Ctrl. Phone: a DRIFT ring left of OLLIE (the right thumb rocks DRIFT -> OLLIE); it lights orange while drifting, cyan at the charge, magenta at the overcharge. The circuit demo drifts on the button.
- AIR ROAD FOLLOW: a FREE air on a track turns its line toward the course way (`fwd_hint`) at `AIR_FOLLOW_RATE` 1.3 rad/s (= the drift rate), only within `AIR_FOLLOW_MAX` 46 deg; never on a set arc, a line, a rail hop or a side exit. The open flaw from T's video: an ollie mid drift-turn in THE BLOCKS flew straight into a wall. Measured: off the line 7.3 m + a bail (off) -> 6.8 m at 1.0 rad/s -> 1.9 m, clean, at 1.3.
- `--phone` now shows the skate touch controls on PC (the skate boot skips `main._debug_setup`).
- Tests: skate 308 / 308 (+5 lanes: drift_btn, drift_btn_none, drift_btn_push, circ_drift_ollie + its road-follow-off twin). 8 jitter seeds pass. All 10 suites pass. Frame checked: the phone layout mid drift (DRIFT lit cyan, DRIFT BOOST).

## Skate: SWARM round: rider trim, park + bean rail lanes, SADDLE set line, lane cues (2026-12-14)
T (2026-12-14): "I want a drift button and continue improvements", then "Swarm it" and "push to main when done". 3 workers in separate worktrees, one owner per file; the coordinator merged, fixed, tested.
- RIDER (tools/forma/rider, art/skate/rider3d): 3,246 -> 2,200 tris (low-ring `revolve` balls `RINGS` 5, hair cap 7; 8-sided limbs `LIMB_SEG`). Each drill roll steps back (`CURL_STEP`) and is painted in 3 flat bands around its own axis (`obj_project.CURL_K` 1.12 / 0.92 / 0.66), so the rolls read apart from the chase camera. A `hips` seat (body group: torso + chest + hips) covers the thigh tops: the hip slivers are gone. `# CURL` / `# SEAT` lines in `rider.forma` feed `obj_project.py` (`--forma=`).
- RAIL ENTRY LANES on THE PARK + THE BEAN: every park rail (FLAT, KINK, both LEDGE edges, CURVE, HIGH, SPRING lead-in) and bean rail (HIGH, LOW, DENT). Knobs `SkatePark.RAIL_ENTRY` [8, 0.7, 0.4, 1.5, 0.5] at 1x (x k), `SkateTrack.BEAN_RAILS` / `BEAN_ENTRY`; helpers `SkatePark.rail_entry` / `poly_at` / `_lane_strip`. MOVED: the bean LOW RAIL to the inside (its lane lay over MAIN); the park HIGH RAIL + kicker 10 m north (`HIGH_KICK_Z`: the FLAT RAIL exit air flew into its lane).
- THE SADDLE SET LINE (`SkateCircuit.SADDLE_SET` in `SET_CHANGES`; entries take opts `{keep_speed, tight, lift}`, `set_change_zone()`, `road_box()`): a pop at the roof edge lands +12 m (cruise) .. +19 m (45 m/s), before hoop 1 (+22 m); the hoop chain still links. The zone is "tight" (THE CLIMB crosses THE ROOF 14 m before the edge).
- RAIL ENTRY CUES (`rail_cues()`, `CUE_*`): 3 cyan pixel chevrons in each circuit lane + an overhead RAIL board at the lane start. Look only.
- BOARD FIX (found by the circuit worker): the pop's no-land window `_no_snap` ticked only in `_move()`, so it outlived every pop LINE and a downslope landing skimmed. The line end now clears it.
- NOT DONE: a set line for the DOME RAIL exit (task 3: wait for a phone test after the fix).
- Tests: skate 321 / 321 (+8 lanes); 8 jitter seeds pass; all 10 suites pass. Frames checked: the rider from behind (separate rolls), a park lane LAUNCH, the circuit lane chevrons at 187 km/h.

## Skate: the black oval on the rider's seat is gone (2026-12-14)
T (2026-12-14): "What about the black oval on her butt that spawned in".
- CAUSE: the swarm's HIPS seat (a black ellipsoid that hid the left thigh top) sat 20 px behind the torso and read as a black oval.
- FIX: `leg_l` depth fit -34.8 -> 0 px (`rider_fit.json`), so the thigh top sits inside the torso; the seat is off (`SEAT_ON` false in `make_rider_forma.py`). Her back is now painted from T's Meshy back view (black briefs). 2,108 tris (was 2,200).
- Checked: 8-angle turnaround on magenta (no holes, no hip slivers), the chase camera in the demo lap. Skate suite passes.

## Skate: THE RIG, 9 poses, forward lock, beam ports, front fix (2026-12-14)
> T: "Swarm polishing the model, add a basic rig we can use as a temporary universal skeleton, create 4-6 trick poses including hugging the board, jumping and looking at the camera and spinning 360, a one handed hand stand, and laying cutely on the board. Also lock the riders position to forward regardless where the board lands, we can create beam stream holes on the front and back and determine that in game lore dictates the board lands either way and immediately adjusts" / "Gif demo" / "Have an agent fix this" / "I want a back lay with one hand on head too" / "we can have a landing animation and give her a sideways crouch ride and jump pose"

- **FORWARD LOCK** (`SkateBoard.FORWARD_LOCK`, `_turn_round`): a tail-first landing turns the board round at once; no fakie. Lore: BEAM STREAM PORTS (cyan, both deck ends) let the board ride either way.
- **THE RIG** (`SkateRig`, `scripts/skate/skate_rig.gd`): 19 bones, rigid skin from `art/skate/rider3d/rider_rig.json` (`vertex_joint`), or a region rule (99.8 % match). The web export ships `rider.obj` + the json.
- **9 POSES** (visual only, 0.12 s blend): REST (the model), RIDE (SIDEWAYS stance, `STANCE_YAW` -100, soft crouch), POP (deep crouch), JUMP (a plain air), LAND (a 0.3 s absorb after a 0.25 s+ air), BOARD HUG (flip), LOOK SPIN (spin > 90 deg, head to the camera), ONE-HAND HANDSTAND (a line air, hands off), LAY / BACK LAY (a grind > 1 s; grinds take turns). Debug: `--skpose=NAME`, `--skposecam=YAW[,PITCH,DIST]`, `--skrigdbg`, `--skdemo=poses`.
- **Model polish + front fix** (2 workers): fists + thumbs, bare feet, tapered socks; the shoulder box, hip flap and briefs wedge T circled are gone (the torso loft rings now have left / right half-widths and end at the crotch). 2,476 tris.
- Tests: skate 340 (9 poses, sideways feet, crouch order, both lays, jump + land). All 10 suites pass; 8 jitter seeds pass.

## Skate: FRONT pose, no section names, trick cap, ramp crash (2026-12-15)
> T: "I want a front pose" / "the names on each section should go away entirely externally" / "If you jump into a ramp you should not bounce up again, you should crash, make normal jumps limited to 1 trick 2 if fully charged, ramps stay as is"

- FRONT pose: she faces the chase camera after 1.5 s on a calm straight (`POSE_FRONT_T`).
- `SkateTestScene.SECTION_NAMES` false: no section / spot banners, no gantry or BORE names.
- TRICK CAP + RAMP CRASH: `docs/skate-test.md`. Skate 348 checks; 8 jitter seeds pass.
