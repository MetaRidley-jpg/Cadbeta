# Dogfight performance

T (2026-11-27): "Just continue, make dogfight run better as well".

## Result (slice 16r)
| What | Before | After |
|---|---|---|
| Jets + fx queue, wave 8 (desktop) | 26 ms / frame | 2 ms |
| Bake at match start (desktop) | 6.5 s (boss alone 3.2 s) | 45 ms |
| Freeze when a jet kind first shows up | 0.45-1.0 s | none (pre-loaded) |
| Script work per frame, wave 8, **web build** (Chromium) | not measured | ~6-9 ms total |

Desktop numbers: this cloud box, software GL. Phones are slower; the ratios hold.

## The two causes
1. **`DfPlane.sprites()` ran every frame for every jet.** Before its cache check, it rebuilt the jet's voxel model and re-read the PNG strip from disk (decode every pixel, build the voxel shell). 17 jets = ~25 ms per frame. This was the "16 ms fixed draw cost" in the old to-do. Draw calls were never the problem. Fix: cache by art name (`DfPlane._spr_cache`, `DfSprites._art_cache`).
2. **Sprite atlases were baked in GDScript at run time.** Fix: bake once to `art/baked/<key>.png + .json`, load those.

## Baked atlases: how it works
- `bash tools/bake_sprites.sh` writes all 13 atlases (~1.1 MB of PNG) and imports them. Run it after you change `art/stacks/*` or a code model (`_palm_model`, `DfPlane.model`, `_rock_model`, ...).
- **Exported build (web):** trusts the baked files. No hashing, no model building.
- **Dev run:** each file stores a hash of its source (strip PNG + JSON, or the code model) and the bake settings. Stale or missing = bake live as before, and print `art/baked/<key> is stale`.
- **CI** re-bakes before tests and export, so the web build is never stale, even if nobody re-baked.
- **Test** (`dogfight_test`): zero live bakes in a full run (all files fresh), and a baked file = a live bake, pixel for pixel.
- The bake is deterministic (two bakes are byte-identical).

## Profiler (knobs)
- `--dfprof` (desktop) or **`?prof` in the web address** (phone: `https://metaridley-jpg.github.io/Cadbeta/?prof`).
- HUD readout: fps, total script ms per frame, the 3 costliest stages. Console: every stage, avg/max, every 120 frames.
- Stages: `sim`, `camera+hud`, `hud draw`, `trails`, `koi move`, `koi draw`, `shadows`, `scenery`, `jets+fx`, `sort`, `draw`, `weather`, plus `n_items` (sprites queued).
- Add a stage: `var t := DfProf.t0()` ... `DfProf.add("name", t)`. Off = one bool check.

## Tried and rejected
- **Batch the koi quads into one triangle array** (the card-room cure). Desktop 3.0 → 3.6 ms, web 3.4 → 4.0 ms: worse. The koi cost is GDScript math, not engine calls. Reverted.

## What costs the most now (web, wave 8)
- `koi draw` 0.2-5 ms (peaks 13 ms when a big koi fills the screen), `sim` ~1.7 ms, `jets+fx` ~1 ms, `scenery` ~1 ms.
- Real koi fix options (need T's eye, they change the look): fewer spine segments / fin rays at mid range, or draw the koi in a shader.

## Pass 2026-12-01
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

## Pass 2026-12-09 (title video + every tick)
T (2026-12-09): "Optimize". Measured first (desktop, best of 3; a phone is ~3-5x slower).
| Cost | Before | After |
|---|---|---|
| `replay.record` per tick (all play) | 0.14-0.15 ms | 0.03-0.06 ms |
| Title cuts, sum of 18 | 868 ms | 663 ms |
| Worst title cut | 195 ms (MILLSTONE) | 104 ms (GUNSHIP) |
| Koi glow pass per frame | 0.30 ms | 0.18 ms |
| Sim per frame (title avg) | 0.97 ms | 0.88 ms |
- **Replay record:** it deep-copied all 94 ground turrets every tick (80 % of its cost). Now it copies only turrets within `DfReplay.SHIP_REC_R` 4200 m of the player; the far ones stay live references. A replay camera stays near the player and the fog ends at <= 2600 m, so a far turret is never seen in a replay. (A packed-number record was tried first: a GDScript field loop cost almost as much as the native deep copy.)
- **Ground turrets:** `_ships_step` works out the player's zone ONCE per tick (it was once per turret); each turret caches its own zone (`s.zone`, it never moves).
- **Koi:** the visible-fish list (spines, projections, sort) is built once per frame (`_koi_items()`), shared by the body + glow passes.
- **Title skip:** the skip-ahead no longer runs the camera on each skipped tick when a cine shot is on; the shot is placed once at the clip start. This also FIXED `into_frame` (its fixed camera sat where the jet was at demo time 0: 73 m BEHIND the jet in RING COURSE) and shot moves that finished before the clip showed.
- Tried and dropped: recording only the skip's last 3.6 s (cheap record made it worth ~7 ms, and it cut 0.5 s off the GUNSHIP's KO replay).
- Not changed: total script per frame in the title stays ~5.3 ms (the draw stages are noise-level here). The rest of a cut is the demos' own sim (player, ships, projectiles): ~0.3-0.9 ms per skipped tick.
- Tests: shell_test 159 -> 161 (into_frame camera AHEAD of the jet after the skip; record copies near turrets and keeps far ones as references). Both checks fail on the old code.
