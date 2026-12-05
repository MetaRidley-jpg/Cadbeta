#!/usr/bin/env python3
"""Forma (or any) OBJ -> a sprite-stack strip for the dogfight (art/stacks format).

T (2026-12-04): "Experiment with forma" / "The 3d design git app for ai called forma, toy with it
and see if it can help you". Docs: docs/forma-experiment.md.

Forma (github.com/wrong-nebula/forma, GPL-3.0) is NOT vendored here. Install it outside the repo
(`npm pack forma-3d` or `npx -y forma-3d`). Only its OUTPUT (an .obj) comes in. This script is ours.

In:  model.obj (Z up, X forward; one `o name` per part) + model.forma (the colours: each part's
     mat(..., color=(r,g,b)) / color(r,g,b); emissive=... marks a part as unshaded).
Out: NAME.png (a horizontal strip of top-down slices, ground first, front pointing DOWN, the
     pilot's right on the image LEFT) + NAME.json {"slices": N}: what DfSprites.strip_voxels reads.

How: solid voxels by vertical ray parity (super-sampled 2x2x2 per voxel, so thin barrels stay),
each voxel takes the part that covers it most. Light: a normal per voxel (blurred solid), then
3 flat tones per part by how much the surface faces UP (top / slope / side; the game darkens the
belly itself; no gradient,
no heading dependence: the sprite spins). Sides darken near the ground (as tools/sprite_stacking
does). Emissive parts stay flat.

Usage: python3 tools/forma/obj_to_stack.py model.obj model.forma out/NAME --px 40 [--fill 0.3]
"""
import argparse
import json
import re
import sys

import numpy as np
from PIL import Image


def load_obj(path):
    verts, parts, cur = [], {}, "default"
    for line in open(path):
        if line.startswith("v "):
            verts.append([float(t) for t in line.split()[1:4]])
        elif line.startswith("o ") or line.startswith("g "):
            cur = line.split(maxsplit=1)[1].strip()
        elif line.startswith("f "):
            idx = [int(t.split("/")[0]) for t in line.split()[1:]]
            idx = [i - 1 if i > 0 else len(verts) + i for i in idx]
            for k in range(1, len(idx) - 1):      # fan-triangulate
                parts.setdefault(cur, []).append((idx[0], idx[k], idx[k + 1]))
    V = np.array(verts, float)
    return V, {n: np.array(t, int) for n, t in parts.items()}


def part_colours(forma_path):
    """name -> (rgb 0..255, emissive). Reads `name = ...` blocks (continuation lines start with
    space or |) and takes the first color=(r,g,b) or color(r,g,b) in the block."""
    out = {}
    if not forma_path:
        return out
    src = open(forma_path).read().splitlines()
    blocks, name, buf = [], None, []
    for ln in src:
        m = re.match(r"^([A-Za-z]\w*)\s*=", ln)
        if m:
            if name:
                blocks.append((name, " ".join(buf)))
            name, buf = m.group(1), [ln]
        elif name and (ln.startswith(" ") or ln.startswith("\t") or ln.lstrip().startswith("|")):
            buf.append(ln)
        else:
            if name:
                blocks.append((name, " ".join(buf)))
            name, buf = None, []
    if name:
        blocks.append((name, " ".join(buf)))
    for n, b in blocks:
        m = re.search(r"color\s*=?\s*\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)", b)
        if m:
            rgb = tuple(int(round(float(g) * 255)) for g in m.groups())
            out[n] = (rgb, "emissive" in b)
    return out


def column_hits(V, T, xs, ys):
    """For every (x, y) column point: the sorted z values where a vertical ray meets the triangles."""
    P = np.stack(np.meshgrid(xs, ys, indexing="ij"), -1).reshape(-1, 2)
    hits = [[] for _ in range(len(P))]
    A, B, C = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    lo = np.minimum(np.minimum(A, B), C)
    hi = np.maximum(np.maximum(A, B), C)
    for t in range(len(T)):
        sel = np.where((P[:, 0] >= lo[t, 0]) & (P[:, 0] <= hi[t, 0]) & (P[:, 1] >= lo[t, 1]) & (P[:, 1] <= hi[t, 1]))[0]
        if len(sel) == 0:
            continue
        a, b, c = A[t], B[t], C[t]
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue                                   # a vertical triangle: no vertical hit
        px, py = P[sel, 0], P[sel, 1]
        l1 = ((b[1] - c[1]) * (px - c[0]) + (c[0] - b[0]) * (py - c[1])) / d
        l2 = ((c[1] - a[1]) * (px - c[0]) + (a[0] - c[0]) * (py - c[1])) / d
        l3 = 1.0 - l1 - l2
        ok = (l1 >= 0) & (l2 >= 0) & (l3 >= 0)
        z = l1 * a[2] + l2 * b[2] + l3 * c[2]
        for i, zz in zip(sel[ok], z[ok]):
            hits[i].append(zz)
    return [sorted(h) for h in hits], len(xs), len(ys)


def voxelize(V, T, x0, y0, z0, nx, ny, nz, vs, ss=2):
    """Coverage 0..1 per voxel (ss^3 samples per voxel)."""
    off = (np.arange(ss) + 0.5) / ss
    # a tiny irrational jitter: rays never run exactly along a mesh edge
    xs = (x0 + (np.arange(nx)[:, None] + off[None, :]).reshape(-1) * vs) + 1.234e-5
    ys = (y0 + (np.arange(ny)[:, None] + off[None, :]).reshape(-1) * vs) + 2.345e-5
    zs = z0 + (np.arange(nz)[:, None] + off[None, :]).reshape(-1) * vs
    hits, cx, cy = column_hits(V, T, xs, ys)
    inside = np.zeros((cx, cy, len(zs)), bool)
    for i, h in enumerate(hits):
        if len(h) < 2:
            continue
        # merge near-duplicate hits (a ray through a shared edge counts it twice)
        hh = [h[0]]
        for z in h[1:]:
            if z - hh[-1] > 1e-7:
                hh.append(z)
        if len(hh) % 2 == 1:
            hh = hh[:-1]
        col = np.zeros(len(zs), bool)
        for k in range(0, len(hh), 2):
            col |= (zs >= hh[k]) & (zs <= hh[k + 1])
        inside[i // cy, i % cy] = col
    cov = inside.reshape(nx, ss, ny, ss, nz, ss).mean(axis=(1, 3, 5))
    return cov


def mesh_normals(V, T, x0, y0, z0, nx, ny, nz, vs):
    """The area-weighted mesh normal per voxel (nx, ny, nz, 3): each triangle splats its face
    normal into the voxels its surface passes through (sample points < vs / 2 apart)."""
    acc = np.zeros((nx, ny, nz, 3))
    A, B, C = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    N = np.cross(B - A, C - A)                     # length = 2 x area
    for t in range(len(T)):
        e = max(np.linalg.norm(B[t] - A[t]), np.linalg.norm(C[t] - A[t]), np.linalg.norm(C[t] - B[t]))
        k = max(1, int(np.ceil(e / (vs * 0.5))))
        u, v = np.meshgrid(np.arange(k + 1), np.arange(k + 1), indexing="ij")
        m = (u + v) <= k
        u, v = u[m] / k, v[m] / k
        P = A[t] + u[:, None] * (B[t] - A[t]) + v[:, None] * (C[t] - A[t])
        ix = np.clip(((P[:, 0] - x0) / vs).astype(int), 0, nx - 1)
        iy = np.clip(((P[:, 1] - y0) / vs).astype(int), 0, ny - 1)
        iz = np.clip(((P[:, 2] - z0) / vs).astype(int), 0, nz - 1)
        np.add.at(acc, (ix, iy, iz), N[t] / len(P))
    return acc


# STYLIZED NORMALS (T 2026-12-05: "stylize the normals"): a normal snaps to the nearest of the 26
# cube directions (components -1 / 0 / 1), so a curve becomes a few flat facets (chunky bands,
# no gradient), then a fixed KEY LIGHT on the model (front-left-top, like a painted sprite: it turns
# with the ship) picks one of 5 flat tones.
SNAP = np.array([(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if (x, y, z) != (0, 0, 0)], float)
SNAP /= np.linalg.norm(SNAP, axis=1)[:, None]
KEY = np.array([0.42, 0.34, 0.84])
KEY /= np.linalg.norm(KEY)
BANDS = [(0.9, 1.2), (0.62, 1.05), (0.3, 0.9), (0.0, 0.78), (-9.0, 0.66)]


def snap_normal(n):
    return SNAP[int(np.argmax(SNAP @ n))]


def band(n):
    d = float(n @ KEY)
    for lo, k in BANDS:
        if d >= lo:
            return k
    return BANDS[-1][1]


def ramp(rgb, k):
    return tuple(int(np.clip(c * k, 0, 255)) for c in rgb)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("obj")
    ap.add_argument("forma", nargs="?", default="")
    ap.add_argument("out", help="out path without extension (writes .png + .json)")
    ap.add_argument("--px", type=int, default=40, help="the longest side (x or y) in voxels")
    ap.add_argument("--fill", type=float, default=0.3, help="coverage that makes a voxel solid")
    ap.add_argument("--shade", type=float, default=0.25, help="side darkening near the ground (0.1 for flying things: no ground)")
    ap.add_argument("--light", choices=["stylized", "up"], default="stylized",
                    help="stylized = snapped mesh normals + a key light in 5 flat bands; up = the old 3 tones by how much a voxel faces up")
    a = ap.parse_args()

    V, parts = load_obj(a.obj)
    cols = part_colours(a.forma)
    lo, hi = V.min(0), V.max(0)
    vs = max(hi[0] - lo[0], hi[1] - lo[1]) / a.px
    # exactly enough cells (a +1 cell made every model 1 voxel too fat: the test caught it)
    nx = max(1, int(np.ceil((hi[0] - lo[0]) / vs - 1e-6)))
    ny = max(1, int(np.ceil((hi[1] - lo[1]) / vs - 1e-6)))
    nz = max(1, int(np.ceil((hi[2] - lo[2]) / vs - 1e-6)))
    x0 = lo[0] - ((nx * vs) - (hi[0] - lo[0])) * 0.5
    y0 = lo[1] - ((ny * vs) - (hi[1] - lo[1])) * 0.5
    z0 = lo[2]
    names = list(parts)
    covs = np.stack([voxelize(V, parts[n], x0, y0, z0, nx, ny, nz, vs) for n in names])
    # a tie (a voxel deep inside 2 parts) goes to the SMALLER part: details (a visor band, an
    # emblem dot) paint over big bodies, whatever their names (name order picked before)
    vol = covs.reshape(len(names), -1).sum(1)
    small_first = np.argsort(np.argsort(-vol))          # 0 = the biggest part
    best = (covs + 1e-3 * small_first[:, None, None, None]).argmax(0)
    solid = covs.max(0) >= a.fill
    # KEEP SMALL PARTS: a 1-unit detail (an emblem dot, a rivet) split over 4 voxels gets 25 % in
    # each and fell under --fill: it vanished. A part that would vanish keeps its best-covered
    # voxel(s) (>= 80 % of its own max coverage).
    kept = 0
    for k in range(len(names)):
        mine = solid & (best == k)
        mx = covs[k].max()
        if mx > 0.1 and not mine.any():
            pick = covs[k] >= mx * 0.8
            solid |= pick
            best[pick] = k
            kept += 1
    # trim empty top slices
    zmax = np.where(solid.any(axis=(0, 1)))[0].max() + 1
    solid, best = solid[:, :, :zmax], best[:, :, :zmax]
    nz_full, nz = nz, int(zmax)
    palette = [(cols.get(n, ((170, 170, 180), False))) for n in names]

    # the light: a surface normal per voxel from the blurred solid (3x3x3), then 4 flat tones by how
    # much the surface faces UP (top / slope / side / under). It does not depend on the heading, so
    # the baked sprite can spin. Sides also darken near the ground (as tools/sprite_stacking does).
    occ = np.pad(solid.astype(float), 1)
    blur = np.zeros_like(occ)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                blur += np.roll(np.roll(np.roll(occ, dx, 0), dy, 1), dz, 2)
    gx = np.roll(blur, 1, 0) - np.roll(blur, -1, 0)
    gy = np.roll(blur, 1, 1) - np.roll(blur, -1, 1)
    gz = np.roll(blur, 1, 2) - np.roll(blur, -1, 2)
    up = (gz / np.maximum(1e-6, np.sqrt(gx * gx + gy * gy + gz * gz)))[1:-1, 1:-1, 1:-1]
    gvec = np.stack([gx, gy, gz], -1)[1:-1, 1:-1, 1:-1]
    if a.light == "stylized":
        # each voxel takes the normals of ITS OWN part's surface (an emblem on a wing faces up
        # even where the wing's edge turns down); no surface of its own -> all parts; none -> blur
        own = np.zeros(solid.shape + (3,))
        allp = np.zeros(solid.shape + (3,))
        for k, n in enumerate(names):
            mn = mesh_normals(V, parts[n], x0, y0, z0, nx, ny, nz_full, vs)[:, :, :nz]
            allp += mn
            own += mn * (best == k)[..., None]

    W, H = ny, nx                                  # image col = +y (pilot's left), row = +x (front)
    strip = Image.new("RGBA", (W * nz, H), (0, 0, 0, 0))
    px = strip.load()
    for z in range(nz):
        above = solid[:, :, z + 1] if z + 1 < nz else np.zeros((nx, ny), bool)
        hk = 1.0 - a.shade * (1.0 - z / max(nz - 1, 1))
        for x in range(nx):
            for y in range(ny):
                if not solid[x, y, z]:
                    continue
                rgb, emi = palette[best[x, y, z]]
                u = up[x, y, z]
                if emi:
                    c = rgb
                elif a.light == "stylized":
                    n = own[x, y, z]
                    if np.linalg.norm(n) < 1e-9:
                        n = allp[x, y, z]
                    g = gvec[x, y, z]
                    if np.linalg.norm(n) > 1e-9 and np.linalg.norm(g) > 1e-9 and n @ g < 0:
                        n = -n                         # a flipped mesh face: trust the solid's side
                    if np.linalg.norm(n) < 1e-9:
                        n = g if np.linalg.norm(g) > 1e-9 else np.array([0.0, 0.0, 1.0])
                    if not above[x, y] and np.linalg.norm(n) > 1e-9 and n[2] / np.linalg.norm(n) < -0.5:
                        n = np.array([0.0, 0.0, 1.0])  # a 1-voxel slab: top + bottom cancel / point down
                    sn = snap_normal(n / np.linalg.norm(n))
                    kk = band(sn)
                    if sn[2] < 0.3:
                        kk *= hk                       # sides darken near the ground
                    c = ramp(rgb, kk)
                elif not above[x, y]:
                    # nothing above = a top face. A thin slab (a wing, a blade: 1 voxel thick) has no
                    # clear normal, so it counts as a top too (it read as a dark side before).
                    c = ramp(rgb, 1.12 if u > 0.75 else 1.0)
                elif u > 0.3:
                    c = ramp(rgb, 1.0)                 # a slope that faces up
                else:
                    # a side (or an underside: the GAME darkens the belly itself, DfSprites
                    # _bake_frame, x0.65 from below; darkening it here too went near black)
                    c = ramp(rgb, 0.82 * hk)
                # row = x: back (-x) at the top, front (+x) at the bottom; col = y: right (-y) at the left
                px[z * W + y, x] = c + (255,)
    strip.save(a.out + ".png")
    json.dump({"slices": nz}, open(a.out + ".json", "w"))
    print("%s: %d x %d x %d voxels (%.3f units each), %d solid, %d small parts kept, parts %s" % (
        a.out, ny, nx, nz, vs, int(solid.sum()), kept, ",".join(names)))


if __name__ == "__main__":
    sys.exit(main())
