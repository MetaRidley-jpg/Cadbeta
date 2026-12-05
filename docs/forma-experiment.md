# Forma experiment (3D models -> pixel stacks)

T (2026-12-04): "Also clone forma" / "Experiment with forma" -> "The 3d design git app for ai called forma, toy with it and see if it can help you".
T (2026-12-04): "Going to bed test thoroughly give multiple examples turnarounds and mp4s".
T (2026-12-05): "Look at the original ship and make a version of this with it. Retain more details" -> (the fighter was wrong) "That's not it" -> the original ship = `jet_player`, T's player jet.

## What Forma is
- `github.com/wrong-nebula/forma` (npm `forma-3d` 0.4.5): a small Rust 3D modeling engine for AI agents. A script language (Forma-Pipe: `name = box(..) | bevel(..) | mat(..)`) builds watertight solids in ~10-40 ms. It has a CLI, an MCP server (4 tools) and a WASM build (0.8 MB). It exports OBJ / STL / GLB / STEP and renders 4-view PNG previews.
- **Licence: GPL-3.0-or-later.** It is NOT in this repo and must not be: the game is "All rights". We use it as an outside TOOL. Only its OUTPUT (an .obj) comes in. Our converter is our own code.
- It is days old (v0.4.5, 2026-12-03). Sources disagree on its size and licence history (MIT up to 0.4.1, then GPL).
- Checked before use: no install scripts, no network calls, no child processes in the CLI (`bin/forma.mjs`): it only loads its WASM file.

## The pipeline (built, tested)
```
model.forma --(Forma CLI)--> model.obj --(tools/forma/obj_to_stack.py)--> NAME.png + NAME.json (art/stacks format)
```
1. Forma: `npx -y forma-3d eval --scene --out model.obj --render quad.png model.forma` (installed OUTSIDE the repo).
2. Convert: `python3 tools/forma/obj_to_stack.py model.obj model.forma out/NAME --px 36 [--shade 0.1]`.
   - Solid voxels by vertical ray parity, 2x2x2 samples per voxel (thin barrels and wings stay).
   - Colours: each part's `mat(..., color=(r,g,b))` in the .forma file. `emissive=` = flat (no shade).
   - Light (default `--light stylized`, 2026-12-05): the mesh normal per voxel, snapped to 26 directions, a fixed key light on the model -> 5 flat bands. `--light up` = the first version: a normal from the blurred solid -> 3 flat tones (top / slope / side), no heading dependence. The GAME darkens the belly itself (`DfSprites._bake_frame`), so the converter does not.
   - Orientation as `DfSprites.strip_voxels` reads it: ground slice first, front (+X) DOWN, the pilot's right (-Y) on the image LEFT.
3. Look: `godot --path . res://tests/stack_preview.tscn -- --strips=/abs/a.png,/abs/b.png --turn=4` = turnarounds through the GAME'S OWN baker (`DfSprites._bake_now`: the same projection, voxel order and outline as in play). Add `--write-movie` to record.
4. Use in game: copy NAME.png + .json into `art/stacks/` with an art name (for example `jet_fighter`), then `bash tools/bake_sprites.sh`.

Self-test (no Forma needed): `python3 tools/forma/test_obj_to_stack.py` -> 20 checks: exact voxel count of a cube, slice count, top lighter than sides, the nose at the image bottom, the right-side fin left of the body, part colours, a small detail paints over a big part, a 1-unit dot between voxels is kept, a 1-voxel slab stays solid and lit, emissive stays flat.

Two converter rules (added for the player jet):
- **Tie-break: the smaller part wins.** A voxel inside 2 parts goes to the part with less volume. Details (a visor band, an emblem dot) paint over big bodies, whatever their names.
- **KEEP SMALL PARTS.** A part that gets 0 voxels (a 1-unit dot split over 4 voxels = 25 % each, under `--fill`) keeps its best-covered voxels (>= 80 % of its own max). Before this, the 1x jet lost the 4-colour emblem.

In-game turnaround: `--dogfight --nosplash --dfgod --dforbit=0 --dforbitspin=90` = the orbit camera turns 90 deg / s around your jet (`DfGame.debug_orbit_spin`).

## The examples (`tools/forma/examples/`, strips in `examples/out/`)
| Model | What it tests | Forma | Stack |
|---|---|---|---|
| turret | gear(), revolve dome, batch barrels, an emissive eye | 6 parts, 28 ms | 37x40x19 |
| interceptor | a jet: revolve fuselage, extrude2d swept wings, a fin, a glass canopy, a burner | 6 parts, 18 ms | 36x31x12 |
| saw_drone | a mini Millstone: torus, 6 rotated blades, a red eye | 4 parts, 26 ms | 37x40x11 |
| beacon_tower | a sky-isle prop: tapered tower, cut windows, a striped band, a lamp, a roof | 6 parts, 18 ms | 24x24x43 |
| hex_gate | the HEX GATE: an upright hexagon frame with a hole, pylons, a glow rim | 4 parts, 14 ms | 30x8x38 |
| bone | a Bones pickup: a shaft + 4 knuckles | 2 parts, 37 ms | 10x22x6 |

All are watertight (`WT=ok NM=0`). The converter takes 0.2-0.5 s per model. The game baker takes 60-830 ms per model (32 yaws x 2 views).

## The player jet (`examples/player_jet.forma`, 23 parts)
Built from T's 4-view sheet (`tools/art_src/jet_player_views.png`): the grey nose ball with the crimson visor band (`ff1f5a`, so the game's visor shimmer still works), yellow side pods, the white body in 3 tone layers, swept wings (top + under), the 4-colour emblem, the blue glass canopy, the white fin with the red tip, the dark nozzle and an orange burner cross.
| Version | Stack | Shell voxels | Bake (32 yaws x 2) |
|---|---|---|---|
| original (T, hand-carved) | art/stacks/jet_player | 1464 | - |
| Forma 1x (`--px 32`) | `out/player_jet` | 1126 | ~0.3 s |
| Forma 2x (`--px 64`) | `out/player_jet_2x` | 5061 | ~1.3 s |
- Checked in game: each strip replaced `art/stacks/jet_player.*` for one orbit recording (0 script errors), then `git checkout` put T's art back. The 2x keeps the most detail (emblem, canopy dome, pod edges, the burner). The visor shimmer runs on both.
- NOT swapped in. If T picks one: copy it over `art/stacks/jet_player.*`, then `bash tools/bake_sprites.sh`.

## The player jet v2 (`examples/player_jet_v2.forma`, 20 parts)
T (2026-12-05): "Make the top more of a jewel shape, stylize the normals, give me environment tests , fix the emblems position, make the oval shape consistent across the whole x, more shuttle shaped".
| T asked | Built |
|---|---|
| jewel top | the canopy is an 8-sided CUT: girdle -> a crown ring turned 22.5 deg (triangle facets) -> a flat lavender table. 2 straight lofts (one smooth loft rounds the facets off). It stands 3 units above the body. |
| stylized normals | converter `--light stylized` (now the default): mesh normals per voxel, SNAPPED to the 26 cube directions, then a fixed KEY LIGHT on the model (front-left-top) picks 1 of 5 flat tones. A curve becomes a few chunky bands; each facet of the jewel gets its own tone. `--light up` = the old 3 tones. |
| oval consistent along x | ONE oval section (half-width 5.2, half-height 2.5) for the tail cap, the body and the nose cap (a half ellipsoid with the same section). |
| more shuttle | a double delta wing (T's delta + a strake to the nose), low on the body; the oval nozzle cap with the burner cross. |
| emblem position | ONE tight 2x2 badge (no gaps) on top of the pilot's right wing, in the middle of the open wing. Before, it sat on the wing's edge and read as dots on the body's side. |
| environment tests | v2 2x in the jet slot (not committed): open sea orbit, fog, and the 5 segment levels (lava tubes, deep space, cloud river, skyline, warp). 0 script errors. |
- Stacks: `out/player_jet_v2` (px 32, 1076 shell voxels, bake 0.19 s) and `out/player_jet_v2_2x` (px 64, 4741 shell voxels, bake 0.85 s).
- The 1x splits the badge into 2 bars (1.5-unit cells on a 1.03-unit grid). The 2x keeps it whole.
- Self-test: 25 checks (+ the key light makes the front side lighter than the back, at most 5 tones on a cube, `--light up` unchanged).

## In-game test (not committed)
The interceptor strip replaced `art/stacks/jet_fighter.*` for one recording (`--dfdemo=allies`, 0 script errors), then `git checkout` put the original art back. It flew as the enemy fighter at the right size, with the right heading and the right silhouette.

## Fixed on frames / by the test
- The dome was speckled (lit tops and dark sides alternated on each step): now a normal-based tone.
- Thin wings read as a dark side (no clear normal on a 1-voxel slab): anything with nothing above is a top.
- From below the plane went near black: the converter darkened the belly and the game darkened it again. The converter no longer does.
- Dark material colours (0.3 grey) go black in our bright palette: use mid tones; the game adds the shade.
- A +1 grid cell made every model 1 voxel too fat (the cube test caught it: 1170 voxels, not 1000).
- The preview cut off tall models (placed by the ground point): now centred on the average frame centre.

## Verdict: can it help?
YES, for SHAPE: hard-surface and mechanical forms (gears, turrets, rings, towers, gates, symmetrical ships) in minutes, exact and editable as text (change a number, rebuild). It beats hand-carving 4-view sheets for anything round or radial.
NO, for PAINT: the output is flat colour blocks. T's hand-made fighter (panel lines, coloured highlights) reads much richer than the Forma interceptor. Best split: Forma blocks out the 3D shape -> converter -> T paints over the strip slices (Photoshop) -> bake.

## Risks (hostile audit)
- GPL: if anyone vendors Forma (or its WASM) into this repo or the web build, the GPL applies to the build. Keep it an outside tool. Its outputs are ours.
- A brand-new project (days old) by an unknown author: the API, the licence and the language can change or vanish. The .forma files may stop building. The OBJ path stays (any 3D tool exports OBJ).
- Voxels at 30-40 px lose detail below ~1 voxel (gear teeth blur; window holes close). Small props need a bigger `--px`, and the cost of the bake grows with the voxel count (the turret has 3.3k shell voxels: 0.8 s per bake).
- Baked lighting is "up only" on purpose (the sprite spins). There is no light direction, so forms read flatter than hand shading.
- The in-game test changed one enemy only, for one recording. Nothing here is in the game yet: T picks what (if anything) goes in.

## SWAPPED IN (2026-12-05)
T (2026-12-05, answers): crash slow-mo "Keep crash slow-mo"; KO replay "Keep every wave"; long chains "Hops speed up"; jet v2 "Yes use new with reduced voxel I like that one".
- The 1x v2 (`out/player_jet_v2`, px 32) is now `art/stacks/jet_player.*`; `bash tools/bake_sprites.sh` rebaked the atlas. T's hand-carved original: `git show 72161eb:art/stacks/jet_player.png`.
- Known: at 1x the emblem badge splits into 2 bars (1.5-unit cells on a 1.03-unit grid). Fix in the .forma (2-unit cells) if T sees it.
