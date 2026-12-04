# Forma experiment (3D models -> pixel stacks)

T (2026-12-04): "Also clone forma" / "Experiment with forma" -> "The 3d design git app for ai called forma, toy with it and see if it can help you".
T (2026-12-04): "Going to bed test thoroughly give multiple examples turnarounds and mp4s".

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
   - Light: a normal per voxel (blurred solid) -> 3 flat tones (top / slope / side). No gradient, no heading dependence. The GAME darkens the belly itself (`DfSprites._bake_frame`), so the converter does not.
   - Orientation as `DfSprites.strip_voxels` reads it: ground slice first, front (+X) DOWN, the pilot's right (-Y) on the image LEFT.
3. Look: `godot --path . res://tests/stack_preview.tscn -- --strips=/abs/a.png,/abs/b.png --turn=4` = turnarounds through the GAME'S OWN baker (`DfSprites._bake_now`: the same projection, voxel order and outline as in play). Add `--write-movie` to record.
4. Use in game: copy NAME.png + .json into `art/stacks/` with an art name (for example `jet_fighter`), then `bash tools/bake_sprites.sh`.

Self-test (no Forma needed): `python3 tools/forma/test_obj_to_stack.py` -> 16 checks: exact voxel count of a cube, slice count, top lighter than sides, the nose at the image bottom, the right-side fin left of the body, part colours, a 1-voxel slab stays solid and lit, emissive stays flat.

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
