# Cadavire to-do list (updated 2026-11-27, after slice 16r — dev tooling + dogfight performance)

Order = what I do next, top first. **P0** blocks shipping or is T's direct ask. **P1** structure (parent classes, scene split). **P2** content. **P3** store and release. Done items stay here with ✅ so the history is clear.

## Audit numbers (measured 2026-11-26)
- Code: 12,671 lines of GDScript before 16j. `df_game.gd` = 2,267 lines / 83 functions (494 lines are demo scripts, 239 are the boss). `df_render.gd` 1,416. `main.gd` ~1,200 (62+ debug command-line flags).
- Dogfight sim: 0.4 ms per step (wave 8).
- **Dogfight units draw: ~16 ms per frame on a desktop CPU, the same with 80 or 600 items.** So a fixed cost (not the sprite count) is eating most of the frame. On a mid phone this can be 3-5x worse = under 30 fps. Koi layers: 0.3-2.4 ms.
- Web build live at https://metaridley-jpg.github.io/Cadbeta/ (slice 16i). No Android or iOS native presets yet.
- `tools/demos/` = ~110 MB of GIFs and videos inside the project folder (git-ignored and left out of zips).
- Save has a version field (`SAVE_VERSION = 1`), but no migration code yet.

## P0: now
0u. 🛹 **Skate physics test** (2026-12-05, `docs/skate-test.md`, `?skate` on the phone). Built OUTSIDE the dogfight 1.0 list (T asked directly). T: phone-test the feel (ollie height, hang, spin rate, grip); say if it stays a test or becomes a minigame (then it goes to the parking lot until 1.0).
    - 2026-12-05, T: "Improve". Pass 2 built (smooth render, timed pump, fling, coyote / buffer, landing grades, dust). Next candidates (T picks): rails + grinds, manuals, a trick score + combo chain, a real character in place of the capsule.
    - 2026-12-06, T: "Next pass more items grind rails interesting things. Jumps and halfpipes more exaggerated". Pass 3 built (grinds + balance, 9 new items, score + combo, bigger air, spots). T: phone-test grinds (is the magnet too strong? balance too hard?), the mega ramp, the big pipe. Next candidates: manuals (keep a combo across the ground), grab tricks, wallrides, a real character.
    - 2026-12-06, T: "Look at sonic riders speed and jumps" / "Ok apply notes". Pass 4 built (lip pop timing, ranks C..X set a min exit speed, 3-tier push, FLOW + BOOST). T: phone-test the lip window (0.15 s early / 0.12 s late: too tight on touch?), whether X-rank heights (8 m off a 1 m kicker) are too much, and the BOOST button place.
    - 2026-12-06, T: "Also study the jump arcs". Study done (`docs/skate-test.md`). Applied (our own rules): speed-set apex hang, FAST FALL, smaller lip pops. T: phone-test that slow airs do not feel too short, and that FAST FALL on the brake does not fire by accident (stick down while carving).
    - 2026-12-07, T: "More work". Pass 5: rails pay (grind ranks), FAST FALL threshold 70 %, sound, margin audit. T: listen on the phone (is the roll loop too loud?). Open: the mega drop-in bumps (+-0.3 m), no skate-only sounds yet.
    - 2026-12-07, T: "I want faster and bigger" + "Kirby air ride speed and scale". Pass 6: park x2 (our scale law), charge DASH, speed camera. T: phone-test K = 2 (too big? try `--skscale` 1.5 / 3 on PC), and whether the DASH makes pushing pointless.
    - 2026-12-07, T: "a test track that's a bean shape ..." + "look at riders". THE BEAN built (`/skate/track/`). T: phone-test the doors (ride with the spin: readable?), RUSH feel, CATCH timing (0.12 s), the load stall (CSG first frame). Parking lot: Riders-style FLY HOOPS up to the sky deck; a phone button for park <-> track.
    - 2026-12-09 THE LANDFORM built (T: "elevation changes ... we need way more" / cube + oval solid): T phone-tests THE CLIMB (a 24 m climb at cruise: too slow?), THE DROP (22 m), DOME RAIL line-up, THE TRENCH walls, the 68 s lap. Open: the RISE crest fires on every rank X exit (45 m/s); off-road land facets; land mesh size on the phone (~134k verts).
    - 2026-12-07, T: "Faster" -> track K 3 (built). "Look at riders thoroughly" -> study done (docs/skate-test.md). THE SPLIT + THE DECK built (T sketch), then THE LAUNCH (T: "Higher and wider more exaggerated", "a big gap"): 18 m deck, 35 m gap, one set arc. T phone-tests the pop window and the 3 s air. Close-in camera + speed FOV built (T): phone-test motion sickness at 100 deg. DRIFT + DRIFT BOOST built (T): phone-test stick down-diagonal = drift; CAMERA decoded from the Riders asm (T: "Figure it out"): rigs + turn swing + stiffness easing applied; T phone-tests the swing side (into the turn) and its size (9 + 5 deg). Unknown: the preset numbers (run-time data), the trick camera. THE CIRCUIT "more to do" built (T: "Enhance the course"): T phone-tests the S RAIL entry (an ollie from the left lane before THE S), the SOUTH PIPE (the walls cost speed: 36 -> 11 m/s on a hard wall ride), THE HUMP boost air. Open: the pipe walls end in a cliff (ride a wall past its end = a fall); THE TUBE calm stretch is now 10 s; the lap is 59.6 s (study 41-57 s); THE BLOCKS still have nothing but carving. FLIP CARRY + ADDITIVE BOOSTS + cruise 112 km/h built (T: "held forward and back buttons dont card into tricks either" / "drift boost speed needs to be additive and feel like a good burst, apply the same change to boost and increase overall base speed"): T phone-tests the burst size (+8 boost, +6 / +10 drift: enough punch?), the 31 m/s cruise (readable on a phone?), held-W flips off kickers (now ON: is it ever unwanted?). Open: a spin in a FREE air (not a launch) still bends the line (the air carve rule): on the high roads it can throw you off; Riders keeps the line. Open: a carried flip on a small kicker lands only ~30 deg off level (CLEAN / SKETCHY, rarely PERFECT); the circuit crest is near its fling limit at the boost cap (v2/R 15.1 vs g 16). THE CIRCUIT built (T: "look at metal cities layout and create a mock version using shapes" -> "if youre gonna do that study multiple courses and create one test map"; `docs/course-study.md`): T phone-tests the lap length (55 s at the new cruise, inside the study's 41-57 s), THE LEDGE drop (12 m, roll vs pop), the plaza lanes, the blocks at speed. Open: the elevated roads have no side walls (a fall = the floor, no bail rule); the floor is rideable everywhere (shortcuts across the infield). AUTOCORRECT FIX + TRICK SPEED built (T: "there is no auto correct yet" / "instead of rings increasing the speed over time like riders, speed is temorarily increased based on your successful tricks, resetting when you bail"): T phone-tests the autocorrect now that a resting thumb and a held spin get help; the x1.2 trick speed (enough to feel?); the full RUSH reset on a bail (too harsh with the 0.7 s wind-up?). Open: a held full stick lands a PERFECT (the landing-window stop is not counted as help). SOFT TRICK AUTOCORRECT + slower wind-up built (T: "need a soft trick autocorrect" / "also trick ramp up needs to be slower"): T phone-tests the help range (65 deg spin / 80 deg flip: too generous?), the pull speed (170 deg/s cap), the cost (no PERFECT), and the 0.7 s wind-up (180 = 0.67 s: too slow for short airs?). Open: the 1x quarter-pipe twin test is fragile to the lane count. THE SPRING + RAIL LEAN built (T: "Make a tall spring shaped rail for testing purposes, you should lean visually when on the rails but your jump isn't effecyed"): T phone-tests the lean (40 deg cap: too much?), the 31 m drop off the top (PERFECT every time = no risk?), and the hop length on the spring (1.8 s). The spring is a TEST item: no score rule for it yet. RAIL PASS built (T: "I also want grinding to be easier and faster like riders but with trucks that don't make you fall off, jumping keeps you in line with the rail tightly"): T phone-tests the rail speed (61 km/h park, 106 km/h bean: too fast?), the hop height (a full ollie, 3.4 m in the park: too big for a hop?), the side exit (stick 50 %+ at the jump). Not built: the Riders fast-fall after a rail. RIDERS GAMEPLAY PASS (T: "Everything except blur take more notes and deliberate with a sub agent first and make a todo list as well as show me the notes discussions and demos"; notes + deliberation: `docs/riders-gameplay-notes.md`). Build order (ALL BUILT 2026-12-08): [x] HUD LANES [x] landing puff [x] SPIN + FLIP counters [x] rank lane + count-up [x] trick-word staircase [x] TURN SCRUB + 8 jitter seeds [x] section banners [x] turn sign + chevron boards [x] BIT arcs [x] trick camera. T phone-tests: word size (s 2) on the phone, HUD pile-up (words + axes + rank + bars), the scrub feel (13 % on the hairpin; too soft?), the high shot (6 m up: does it hide the spin?), bit pickup radius 2.2 m. WAITING FOR T (challenged in the deliberation, not cut): fly hoops, countdown + running start, fixed-camera replay, water spray (no water yet). TRAIL from GAMEPLAY built (T: "look at gameplay" + "watch it frame by frame"): T phone-tests the streak width (0.3 m) and core (is it visible on the white road?), the 0.7 s length, the hairline (is 0.05 m visible on a phone?), LINE_CARRY 0.85 (coil vs wake). Follow-ups seen in the footage, not built: landing puff, low trick camera, degree counters, trick-word stack. TRAIL energy bands built (T: "Adjust the emission and flow ..."): T phone-tests the band colours on the white road and the yellow PIN, the width (0.2 m), and whether FLOW should drive the bands off the drift (FLOW is often full, so the trail sits at magenta). GROUND LOCK + TRAIL built (T: "Create a ground lock ..."): T phone-tests the lock height (1 m on the bean: too much? a 1 m hop is now ridden), the trail length / width / colours. TRICK WIND-UP + SET ARC + THE CANNON + crest gate + cruise 94 km/h built (T: "Tricks need to start slower and get faster ..."): T phone-tests the wind-up feel (30 % start, 0.35 s), whether "faster per turn" is wanted (Riders goes slower per turn), the CANNON arc (it skips most of THE PIPE), crest airs only at boost. Open: the pin demo bails at DOOR 1 after the merge (no door logic). AUTO-ACCELERATE + THE PIN built (T: "auto accellerate, make a track"): T phone-tests the cruise (75 km/h: too slow?), the pipe walls, the hairpin, the rollers; whether W = pump is enough on auto. Open: the left-lane-to-the-fork is not signed (no arrow); THE PIN has no doors or rails yet. the bean has no hairpin (a drift course would show it off). Open: the floor is rideable everywhere (any path can be cut across the tiles). FLIPS built (T: "i cant front or back flip"): T phone-tests the stick flick in the air. Built: BOOST CHAIN, GRIND DASH, MAX RUSH LOCK (T: phone-test the chain window, 0.5 s). Not picked: ADD-ON PADS. Parking: ghost slipstream, speed levels, boards (rider types), power-object chains, per-kicker distance knob.
0r. ✅ **Score ranking look** (2026-12-04, T: "Score screen closer to this"; `docs/shell.md`). T: judge it on the phone; the grade letters and the red plates for 4-10 are my picks. Row sizes (T: "1st should be bigger and gold, 2nd should only be slightly bigger, 3rd same size") built. Waving diagonal-tile backdrop built (T: "Waves in the background and it scrolls"). T: phone-check the wave speed and the tile size (knobs in `docs/shell.md`).
0u. 🌍 **WORLD 1.5x** (2026-12-06, `docs/world-4x.md`): built. Next: fill the extra sea (props / islands, Forma models), maybe rebuild the loop course to allow more speed.
0x. 🕹️ **Arcade montage** (2026-12-06, T: "More 3d and a title screen demo that shows 2-3 second demos in many scenes like an arcade screen"; `docs/shell.md`). Built: 18 clips of 2-3 s between the logo demo and the board, map cache for fast cuts. T: phone-check the title (cut stalls?), judge the clip length (2.5 s) and the caption size on the phone.
0w. 💎 **Prism rings** (2026-12-06, T: "Can rings be made of the same shape as prisms and same effect but yellow" + "No no many small prisms filling out the shape of a ring"; overlap marks: "If it's overlapping with the object that makes it blend it has a lightly opaque orange outline and checker pattern over it"). Built: 12 yellow prisms per ring + orange checker on overlap. T: decide overlap marks vs a STATE rule (next ring solid, later rings checker); phone-check `?prof` with a ring course.
0v. 🌴 **World models from Forma** (2026-12-06, T: "Continuing with the low voxel filtered models, rings portals and large environments, trees volcano etc, enhancing the world"; `docs/forma-experiment.md`). Built: torus ring, portal plinth, lean palm + rock spire variants (the volcano stays carved). T: judge the flat-band vs dithered mix on the phone; keep the mix or go one style. Open: the extra sea is still mostly empty (more islands / reefs / wrecks?).
0t. 🎯 **LOCK-ON SWEEP** (2026-12-05, `docs/lock-on.md`, demo `--dfdemo=lockon`). Built LIVE in the laser: hold = sweep + numbered locks, let go = ONE beam that CHAINS lock to lock (hops speed up), Gamma's 2-cube markers, 5 s cap (cyan none). T: phone-test the hold; decide a lock cap per charge (balance = 1.0 item 9); the tutorial (item 8) teaches HOLD now (LOCK-ON step, 2026-12-05).
0s. 🧪 **Forma experiment** (2026-12-04, T: "Experiment with forma"; `docs/forma-experiment.md`). Pipeline + 6 examples + tests built. T: pick if any model goes in the game (interceptor? turret? saw drone?), and if Forma shapes + your paint-over is a workflow you want.
    - 2026-12-05, T: "Look at the original ship and make a version of this with it. Retain more details". Built: the player jet in Forma at 1x and 2x (`tools/forma/examples/player_jet.forma`). T: keep your hand-carved jet, or swap in the 2x?
    - 2026-12-05, T: "Make the top more of a jewel shape, stylize the normals, give me environment tests ...". Built: `player_jet_v2.forma` (shuttle oval, jewel canopy, emblem badge) + stylized normals in the converter. T: swap v2 2x in, or more changes? (A swap = copy the strip over `art/stacks/jet_player.*` + `bash tools/bake_sprites.sh`.)
0q. ✅ **The SHELL** (2026-12-04, `docs/shell.md`): title + attract demos, pause, settings, training, run end, medals, credits, 3-initial board (gold / silver / bronze), records, checkpoint + CONTINUE, save code. T: phone-test the menus, touch sizes, pause on lock, CONTINUE after closing Safari, and judge the medal times. Next: 1.0 item 6, the final boss (then move `_win()` there).
0a. ✅ **Widescreen first + HUD pass** (2026-11-30): PC wide, rotate cover on upright phones, wide cluster (map + hexes above, bars below), touch buttons 1.3 / 0.8 / none on PC, hex panel on T's design. T: phone-test sideways.
0c. ✅ **Hex gate + 40 s segment levels + island bobble fix** (2026-11-30, `docs/linear-segments.md`). T: phone-test the gate, CLOUD RIVER, and the full-screen fix (or Add to Home Screen).
0o. ✅ **Islands as geometry** (no angle snaps). T: judge the low-poly look; T's tiles / colours can replace the bands.
0n. ✅ **SRB2 set + the pixel-true HUD** (`docs/srb2-study.md`). Next: islands as geometry.
0m. ✅ **Smooth motion: a fixed 30 Hz game clock + camera** (`docs/motion.md`). T: compare `?fps=60` on the phone; choose sprite smooth vs crisp.
0l. ✅ **Segment instance fix + performance pass** (bosses survive a segment; sort, trails, koi). T: replay with `?prof`.
0p. ✅ **The WARP TUNNEL + THE PRISM CHASE** (1.0 item 5; `docs/warp-tunnel.md`; v2 2026-12-02: vortex sky, bending half-pipe, near blurs). T: play it on the phone and judge the catch point. Next: item 6, the final boss.
0k. ✅ **The RAINBOW GATE** (1.0 item 4; `docs/rainbow-gate.md`). Next: item 5, the hard section behind it.
0j. ✅ **A portal in every zone** (1.0 item 1b; cave / space / city + the drill room; `docs/linear-segments.md`). T: play each level, judge the difficulty.
0i. ✅ **T's green cards** (1.0 item 1c; `docs/green-cards.md`). T: pick cards on the phone, judge the costs.
0h. ✅ **Segment enemies fly Star Fox paths** (no more circling behind you; `docs/linear-segments.md`). T: play Cloud River to the EXIT and judge the difficulty.
0g. ✅ **Beams + reticles rework** (`docs/beams-and-markers.md`). T: phone-test the markers and the Queen's slabs.
0f. ✅ **KO combo badge** (`docs/ko-badge.md`). T: phone-test the size and the 3 s window.
0e. ✅ **Segment fixes** (respawn in the tunnel, slow-mo, EXIT gate, progress counter).
0d. ✅ **Segment spawn list** (2026-11-30): `DfSegment.SCRIPTS`. T: phone-test the fence and the tail rammers.
0b. ✅ **T's snake dragon** = the zone 4 boss (`docs/snake-dragon.md`). T: phone-test the laser sweep and the claw.
0. **DOGFIGHT 1.0** is the goal (T, 2026-11-29): `docs/dogfight-1.0.md`. Its build order replaces the list below where they differ.

1. ✅ **KO replay: big cinematic wide shots** (slice 16c). Detail: `docs/dogfight-cinematics.md`.
2. ✅ **iPhone web build** (slice 16i). Detail: `docs/web-build.md`.
3. ✅ **Touch scrolling + Play app icons** (slice 16j, T's first phone notes). Detail: `docs/play-home-and-touch.md`.
3b. ✅ **iPhone notes round 2** (slice 16k): poker crash (card room 14,000 → ~100 draw calls), pool meter out of the swipe zone, phone replays without bars, wider auto-aim, random weather, yellow outlined text.
3f. ✅ **Skinny, larger rings that launch you** (slice 16o).
3e. ✅ **Ring courses + cyan chain laser** (slice 16n). Detail: `docs/rings-and-cyan-laser.md`. Needs T's phone test for course difficulty.
3d. ✅ **Dogfight polish** (slice 16m): wave 1 sky on boot, 12 s smooth weather, KO! text, enemies-left counter.
3h. ✅ **Rings in replays + Claude Code migration prep** (slice 16q): `CLAUDE.md`, `docs/`, `tools/setup_godot.sh`, SessionStart hook.
3g. ✅ **Courses rarer in later waves** (slice 16p). Waiting for T's phone test.
3c. ✅ **Redraw kit** (slice 16l): master sprite sheet, SVG templates, vector import. Detail: `docs/sprite-redraw.md`. Waiting for T's first SVG.
4. ✅ **First Claude Code session** (slice 16r): Godot downloads and all 8 suites pass in the cloud box. One test command: `bash tools/run_tests.sh`.
4c. **Hold'em test count is not fixed (about 52-55).** Seed the RNG in `holdem_test.gd` so each run checks the same hands.
4b. **More phone notes from T:** dogfight smoothness (boss wave, asteroid), touch controls in the dogfight and pool, text size, the replay strip. Add an on-screen fps counter to the web build for this.
5. ✅ **The 16 ms "draw cost"** (slice 16r): it was `sprites()` re-reading PNGs every frame, not drawing. Fixed + baked atlases. Detail: `docs/dogfight-performance.md`.
5a. ✅ **Ring bounds, ground-safe launches, figure 8 / big loop / helix, boost hold** (slice 16s). T: phone-test the 3 new shapes and the boost feel (`BOOST_HOLD`, `COAST_DECEL` are the knobs).
5d. **4x world** (`docs/world-4x.md`): ✅ 16t foundation. Next 16u highways, 16v alien hive, 16w Queen, 16x seed + portal + bonus stage. Needed soon: a minimap / zone name.
5l. ✅ **Tenuous rank-ups + allies** (17c). Next: T's ace name list; LANDSCAPE: first layout built (17d) — T phone-tests it sideways (safe areas left/right are not handled yet); linear segments in the other zones (allies only join after one).
5k. ✅ **Diamond world, minimap, bases, NEMESIS ACES** (17a, 17b). T: phone-test enemy fighter lethality (the test pilot lasts ~30 s).
5j. ✅ **Sky Isles + first linear segment** (16z, 16za). Next: water hands, the landing saucer, seeds (laser to open) -> portals in other zones, a Marrow sink (hex hangar).
5i. ✅ **Pilot portrait + katana laser meter** (16y). T: draw pilot frames into `art/pilot/` (see build-log 16y for names). Next: zone 3 (floating islands + water hands + saucer).
5h. **Pixel blade** done as a demo (`art/blade/blade.png`, `tools/blade/make_blade.py`, T: "It looks good"). Next: sheath laser meter + pilot portrait system (placeholder frames, T's PNG slots).
5g. **T's new reference art** (`art/ref/`): pilot with katana + sheath bar = the player's mute pilot (Doom-like portrait reactions, glove to ear on radio) and the laser meter; hex panel = the plate on the sword's hilt (T), domed saucer ship = **zone 3** (T): on landing a flat stairway shoots down out of it (not a ladder).
5f. ✅ **Cadavire disconnected** (`Game.cadavire_on`), app boots into the dogfight (`Game.dogfight_focus`), text box = RADIO.
5e. ✅ **T's HUD bars** (Shield / Hull / Boost, new shield mechanic). T: check feel of SHIELD_MAX / SHIELD_DELAY.
5b. **T: phone-test with `?prof`** (https://metaridley-jpg.github.io/Cadbeta/?prof). Send a screenshot of the readout in a busy wave and the boss.
5c. **Koi draw** is now the top cost (peaks 13 ms on web). Needs T's call: lower detail at mid range, or a shader koi.
6. ~~**Draw batching plan**~~ (not needed: draw calls were never the cost; koi batching measured slower) (only if 5 is not enough): move the sprite pass from per-item `draw_*` calls to one batched mesh (MultiMesh or one ArrayMesh per frame), or move sort + draw to GDExtension (C# does not export to the web in Godot 4).

## P1: structure (parent classes, scene split)
7. **Split `df_game.gd` into a parent + children:**
   - `DfGame` (parent): state machine, waves, score, input.
   - `DfBoss` (child node): the gunship, cannon, rotors, phase 2.
   - `DfDemo` (child node): all `--dfdemo` scripts. It is not loaded in a shipping build.
   - `DfHud`: meters, brackets, arrows, beam glow.
   - `DfCameraRig`: chase camera, glances, shake.
   - `DfReplay` already is its own class.
8. **A `Minigame` parent class** for pool, dogfight, blackjack and hold'em: start / stop / pause, rewards (bones, Fever, Marrow), Cadavire's dialogue slot, results screen, back button. Today each game does this its own way. The Play icons (`PlayIcon`) would read their badge / lock state from it.
9. **Data-driven content:** waves, boss numbers and weather presets in `data/*.json` (or `.tres` resources), so tuning does not need code edits.
10. **Debug flags out of `main.gd`:** move the flags into a `DebugBoot` script that only loads in debug builds.
11. **Save migration:** a `migrate(from_version)` path before the next save field is added.
12. **Demo videos out of the project:** git and the zip leave out `tools/demos/`. Still to do: a `.gdignore` in `tools/demos/` so the editor skips it.
13. Workflow upkeep: bump the GitHub Actions versions (Node 20 deprecation warning).

## P2: content and feel
14. Boss: a move that is not the cannon (a dive, a ram, or calling escorts); show phase 2 in a demo.
15. Enemy AI pass: fighters that break and loop, wingman pairs.
16. Dogfight rewards: dogfight-only prizes and a reason to come back (challenge windows, alt jets).
17. Cadavire in the dogfight: a cockpit cut-in on the laser / drift boost / KO.
18. Pinball (not started; its icon is a locked SOON teaser).
19. Music (none yet) and final sounds (all placeholders). Replays have no sound except the KO blast.
20. Undecided design: what does a level give, and what resets it (endgame)?
21. Balance: rank 1 is hours away; late managers lag; prestige may be too strong.
22. Play icons: T's real icon art (replace `PlayIcon._draw` glyphs per kind).

## P3: store and release
23. Native export presets (Android + iOS), app icons, splash screen, signing. Native iOS needs a Mac (or a cloud Mac build) and an Apple developer account.
24. **Age rating + parental gate:** Cadavire's tone is flirty and the card tables use a wager currency, so the store rating questionnaires matter. Any IAP needs a parental gate if the game is rated for kids.
25. IAP: the Flight attendant outfit + $2 permanent 2x Bones. Rewarded ads (2x for 10 min).
26. Privacy policy, store listing, screenshots (the demo recorder can make these).
27. Cheat guard: the 30-min table timers use the device clock.
28. Public repo risk: before T's final art goes in, decide private repo + paid Pages or another host (`docs/web-build.md`).

## Test hygiene
- ✅ Hold'em test "your actions finish the hand" was flaky: the test now accepts "closed" (slice 16c).
- ✅ The web workflow runs rules + dogfight + touch before every publish (slice 16i / 16j).
- ✅ `tests/touch_test.tscn`: real finger events; catches any future list that eats drags (slice 16j).

## What I need from T
- **Now:** retest poker / blackjack, pool, a KO replay and the aim on the iPhone. First vector redraw (FRONT first) from `tools/redraw/templates/`.
- Rings / cyan laser: T chose to keep exact launches + rarer courses later (slice 16p); T will phone-test. course difficulty on the phone; should the chain include ships; should the supercharge expire; should later waves get fewer courses (the chain can wipe a wave)?
- Aim: if targets still feel missed, is it range (650 m) rather than angle?
- Answers: keep Pinball as a SOON icon or hide it until built? Level/endgame (20); is the 2.39:1 strip too small on the phone; is the boss dodge too strict on the phone; director weights; sky next or more stone on the stacks; music direction.
- Art: T's real art to replace placeholders (jets, gunship, Cadavire portraits, table characters, Play icons).
